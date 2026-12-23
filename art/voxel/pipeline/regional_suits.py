"""Five suits of armour, each sold in one region of the galaxy only.

Drover (frontier), Praetor (Concord), Warbrand (Rustbanner), Broodsworn
(Vharr) and Corsair (free ports). They follow the human fighters in
stealth_fighters.py: people, not animals; dark and worn, one accent each, the
detail in lapped layers, straps and gear a shade apart from what they lie on.

Functions as in stealth_gear.py, which adds these to its tables. Room for guns:
nothing on the back past 9 from the middle, the right thigh (l.side < 0) clear.
"""
import numpy as np

from figure import X, Y, Z, put
from stealth import AY, art, belt, cloak, mirror, skirt, sym
from stealth_fighters import ball, cap, ring, straight


def shell(x, y, z0, z1, c=1.0):
    """An upright round-cornered tube x by y, hollow by 1.4 inside."""
    a, b = np.abs(X) - x, AY - y
    s = (a < 0) & (b < 0) & ~((a > -c) & (b > -c)) & (Z > z0) & (Z < z1)
    return s & ~((a < -1.4) & (b < -1.4))


def speck(mod, seed=0):
    """A steady scatter of single voxels, one in mod: wear, rust, fur."""
    n = np.floor(X) * 7 + np.floor(Y) * 13 + np.floor(Z) * 5 + seed
    return (n * n + 3 * n) % mod == 0


# ----------------------------------------------------------------- drover
# The frontier: a rider in oilskins. A hat worn to rags over a dust mask with
# two amber lenses, a caped duster, shells across the chest, a lamp at the hip.

HIDE, HIDE2, OIL, OIL2 = "bark2", "grime", "soot", "smoke_dark"


def drover_helm(m, d):
    put(m, ring(-5, 5, 5, 28, 37, 1.2), OIL)
    m.box(4, -4, 28, 6, 4, 33, HIDE)                              # the mask, stitched leather
    m.box(6, -2, 28, 7, 2, 31, HIDE2)
    for z in (28.5, 30):
        m.box(7, -1, z, 8, 1, z + 1, OIL)
    straight(m, (6, 3, 30), (8, 4.4, 28.6), 1.7, HIDE2)           # one filter can, on the left
    straight(m, (8, 4.4, 28.6), (8.8, 5, 28), 1.6, "hdeck2")
    for sg in (1, -1):
        r = np.hypot(Y - 2.5 * sg, Z - 34)
        put(m, (X > 4) & (X < 7) & (r < 2.2), "hdeck2")
        put(m, (X > 5) & (X < 7) & (r < 1.4), "neon_amber")
        straight(m, (4, 5 * sg, 34), (-5, 5 * sg, 34), 0.8, HIDE2)
    ruff = shell(6.4, 6.2, 27, 31.5 + 0)                          # a wound neckcloth, faded red
    put(m, ruff & (Z < 30 + np.floor(X + Y) % 2), "fabric_rust")
    put(m, ruff & (np.floor(Z + X * 0.4) % 2 == 0), "rusty", only_solid=True)
    rad = np.hypot(X * 0.94, Y)
    curl = np.clip(AY - 5, 0, 9) * 0.55 - np.clip(X - 5, 0, 9) * 0.3   # brim: up at the sides, down in front
    chew = ((np.floor(np.arctan2(Y, X) * 7) % 5) == 0) * 0.9
    brim = (rad < 10.2 - chew) & (Z > 36 + curl) & (Z < 37.6 + curl)
    put(m, brim, HIDE)
    put(m, brim & (rad > 9 - chew), HIDE2)
    crown = (np.abs(X) < 5.6 - np.clip(Z - 39, 0, 9) * 0.3) & (AY < 5.2 - np.clip(Z - 39, 0, 9) * 0.5) & (Z > 36) & (Z < 43 + X * 0.12)
    crown &= ~((np.abs(X) > 4) & (AY > 4)) & ~((AY < 1) & (Z > 41.6 + X * 0.12))
    put(m, crown, HIDE)
    put(m, crown & (Z < 39) & (Z > 37), OIL)                       # band, with three shells in it
    for y in (-3, -1, 1):
        m.box(5, y, 37, 6, y + 1, 39, "brass")
    m.box(-3, 5, 37, -1, 6, 38, "orange")


def drover_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), OIL2)
    art(m, "front", 27, mirror(("HH....", "HHH...", "HHHSSS", "GHHSKS", "GHHSSS", "GHHSKS", "GHHSSS", "GHHSKS", "GHHSSS", "GHH...", "GHH...")),
        {"H": HIDE, "G": HIDE2, "S": "gunmetal2", "K": OIL}, out=1)      # coat fronts open on a plate vest
    straight(m, (6, 5, 26), (6, -5, 17), 1.15, "bark")             # bandolier, a row of brass
    for i in range(6):
        y = 4.3 - i * 1.75
        m.box(6, int(np.floor(y)), int(24 - i * 1.6), 8, int(np.floor(y)) + 1, int(26 - i * 1.6), "brass")
    belt(m, f, "bark2", "brass")
    m.box(4, 2, 13, 7, 5, 17, HIDE2)
    m.box(4, 2, 16, 7, 5, 17, "bark")
    straight(m, (1, 7.6, 15), (1, 8, 13), 0.8, "hdeck2")            # the lamp
    m.box(-1, 7, 8, 2, 10, 13, "gunmetal2")
    m.box(-1, 7, 9, 2, 10, 11, "neon_amber2")
    m.box(0, 8, 9, 1, 10, 11, "neon_amber")
    m.box(0, 9, 9, 1, 10, 12, "gunmetal2")
    if hang("tails"):
        skirt(m, HIDE, HIDE2, 2)
        put(m, (Z < 14) & (m.g != 0) & (X < -3) & (np.floor(AY) % 3 == 1) & (Z > 4), OIL, only_solid=True)
        put(m, (Z < 6) & speck(6, 1) & ((X < -3) | (AY > 6)), "ter_soil", only_solid=True)
    # the oilskin cape on the shoulders, two lengths, notched by the weather
    for i, (z0, w, x1) in enumerate(((19.5, 9.4, 6.2), (23.4, 8.2, 5.4))):
        along = np.floor(np.where(AY < 6, Y, X))
        low = z0 + (along * along % 3) * 0.8 + np.clip(X, 0, 9) * 0.6
        s = (X < 3 + i) & (X > -x1 - (27 - Z) * 0.18) & (AY < w - np.clip(Z - 25, 0, 9) * 0.9) & (Z > low) & (Z < 28) & ~((X > -4.4) & (AY < w - 2.4 - np.clip(Z - 25, 0, 9)))
        s &= ~((X < -x1 + 0.6) & (AY > w - 1.4))
        put(m, s, HIDE2 if i == 0 else HIDE)
        put(m, s & (Z < low + 1), OIL)
    a, b = np.abs(X) - 5.6, AY - 5.8                               # collar turned up
    c = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & ~((a < -1.2) & (b < -1.2)) & (Z > 26) & (Z < 32 - np.clip(X + 1, 0, 9) * 0.8) & ~((X > 2) & (AY < 3))
    put(m, c, HIDE)
    put(m, c & (Z > 31 - np.clip(X + 1, 0, 9) * 0.8), "bark")


def drover_pad(m, f, y, z, sg, d):
    if sg > 0:                                                    # one iron shoulder, dented, tied on
        for i in range(2):
            s = cap(y, z, 24 - i * 2.6, 29 - i * 2.6, 4.2, 10 + i * 0.6)
            put(m, s, "gunmetal2" if i else "gunmetal")
            put(m, s & (z < 25 - i * 2.6), "rust_streak")
        put(m, cap(y, z, 24, 29, 4.2, 10) & (np.abs(X) < 1) & (z > 27), "orange", only_solid=True)
    else:
        s = cap(y, z, 23.5, 28.6, 4, 9.6)
        put(m, s, HIDE)
        put(m, s & (z < 24.6), OIL)
        put(m, s & (np.floor(X) % 3 == 0) & (z < 26), "bark", only_solid=True)


def drover_arm(m, l):
    put(m, l.band(17, 26, g=0), OIL2)
    put(m, l.band(12, 19.4, g=1), HIDE)
    put(m, l.band(12, 13.2, g=1) | l.band(15.4, 16.4, g=1), "bark")
    put(m, l.band(13.4, 18, g=2, u0=0) & (np.abs(l.W) < 1.6), "gunmetal2")
    put(m, l.band(14, 15, g=2, u0=0) & (np.abs(l.W) < 1.6), "rust_streak")
    put(m, l.band(9.9, 12), OIL)


def drover_leg(m, f, l, gap):
    put(m, l.band(8, 14.4) & gap, OIL2)
    put(m, f.boot(l, toe=2), "bark2")
    put(m, l.band(1, 9.6, g=1) & gap, HIDE)                       # riding boots, buckled up the side
    put(m, l.band(8.4, 9.8, g=2) & gap & (l.U > -1), "bark")
    for q in (2.4, 4.6, 6.8):
        put(m, l.band(q, q + 1, g=1) & gap, OIL)
        put(m, l.band(q, q + 1, g=2, w0=1) & (np.abs(l.U) < 1), "brass")
    put(m, l.band(9.6, 12.4, g=2, u0=1) & (np.abs(l.W) < 1.8) & gap, "gunmetal2")
    put(m, l.band(9.6, 10.6, g=2, u0=1) & (np.abs(l.W) < 1.8) & gap, "rust_streak")


# ---------------------------------------------------------------- praetor
# The Concord: a guard of honour who has been to war. Midnight plate edged in
# old ivory, one line of teal light for eyes, a full cloak.


def praetor_helm(m, d):
    q = ring(-5.8, 5.4, 5.4, 28, 40, 1.4) & ~((Z > 38.6) & (np.hypot(X, Y) > 5)) & ~((X < -3) & (Z < 30))
    put(m, q, "st_slate")
    put(m, (X > 3) & (X < 7 - AY * 0.42) & (AY < 5) & (Z > 28 + AY * 0.2) & (Z < 36), "st_ash")     # a keeled face plate
    put(m, (X > 4) & (AY < 1) & (Z > 28) & (Z < 33), "ivory2", only_solid=True)
    art(m, "front", 35, mirror((".KKKKK", ".GGGGG", ".KKKGG", "...KKG", "....KK")), {"K": "st_ink2", "G": "teal_glow"})
    for sg in (1, -1):                                            # cheek guards and breaths cut in them
        straight(m, (4.6, 4.6 * sg, 34), (5.4, 3.4 * sg, 28.4), 1.0, "st_slate")
        for z in (29, 31):
            put(m, (np.abs(Y - 2.8 * sg) < 1) & (np.abs(Z - z - 0.5) < 0.6) & (X > 5), "st_ink2", only_solid=True)
        straight(m, (3, 5.8 * sg, 36), (-4, 5.8 * sg, 38.5), 0.9, "ivory2")
        put(m, (np.hypot(X, Z - 34) < 2) & (np.abs(Y - 5.6 * sg) < 1), "st_ash")
        put(m, (np.hypot(X, Z - 34) < 1) & (np.abs(Y - 5.9 * sg) < 1), "brass")
    m.box(4, -5, 36, 7, 5, 37, "st_ash")                          # brow band
    m.box(6, -4, 36, 7, 4, 37, "ivory2")
    m.box(6, -1, 36, 8, 1, 39, "brass")
    top = 43.4 - np.clip(np.abs(X + 0.5) - 3, 0, 9) ** 1.4 * 0.7        # a low crest of plate, front to back
    c = (AY < 1.1) & (X < 6) & (X > -8) & (Z > 37) & (Z < top)
    put(m, c, "st_ash")
    put(m, c & (Z > top - 1.2), "ivory2")
    for i in range(3):                                             # neck lames
        z = 33 - i * 2
        s = shell(6.2 + i * 0.7, 5.6 + i * 0.5, z - 1.8, z) & (X < 0.5)
        put(m, s, "st_slate" if i % 2 else "st_ash")
        put(m, s & (Z < z - 0.9), "ivory2" if i == 2 else "st_ink")


def praetor_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), "st_ink")
    s = f.torso(19, 27, g=2) & (X > 0)
    put(m, s, "st_slate")
    art(m, "front", 27, mirror(("IIIIII", "ASSSSS", "ASSSSS", "ISSSSA", ".ISSSA", "..IIAA", "....II")),
        {"I": "ivory2", "A": "st_ash", "S": "st_slate"}, out=1)
    art(m, "front", 25, mirror(("....BB", "...B.G", "...B.G", "....BG", ".....B")), {"B": "brass", "G": "teal_glow"})
    for i, z in enumerate((19, 17)):                               # belly lames
        put(m, f.torso(z - 2, z, g=2) & (X > 0) & (AY < 5), "st_ash" if i else "st_slate")
        put(m, f.torso(z - 2, z - 1, g=2) & (X > 0) & (AY < 5), "st_ink")
    belt(m, f, "st_ink2", "brass")
    put(m, f.torso(15, 16, g=2), "ivory2")
    for y in (4, 2.4):                                            # campaign ribbons
        m.box(7, int(y), 23, 8, int(y) + 1, 24, "teal2" if y > 3 else "brass")
    for i in range(5):                                             # a kilt of plated straps
        y = -5 + i * 2.2
        s = (np.abs(Y - y - 0.6) < 0.95) & (X > 3) & (X < 5.4) & (Z > 8 + abs(i - 2) * 0.7) & (Z < 14)
        put(m, s, "st_ash" if i % 2 else "st_slate")
        put(m, s & (Z < 9 + abs(i - 2) * 0.7), "ivory2")
    c = shell(6.2, 6.4, 26, 30.5 + 0) & (Z < 31 - np.clip(X, 0, 9) * 0.6)                # gorget
    put(m, c, "st_slate")
    put(m, c & (Z > 30 - np.clip(X, 0, 9) * 0.6), "ivory2")
    art(m, "back", 26, mirror(("IIIII", "ASSSS", "ASSBB", ".ASBG", "..ABB", "...AS", "....A", "....I", "....I", "....I")),
        {"I": "ivory2", "A": "st_ash", "S": "st_slate", "B": "brass", "G": "teal_glow"}, out=1)
    if hang("cape"):
        cloak(m, "corv_navy2", "ivory2", lambda a: 4 + 0 * a, y1=7.4)
        back = (X < -5) & (m.g != 0)
        put(m, back & (np.abs(Z - 7.5) < 0.6), "teal2", only_solid=True)
        put(m, back & (AY > 6.6) & (Z < 26) & (Z > 5), "ivory2", only_solid=True)
        art(m, "back", 23, mirror(("....BB", "...B..", "..B..B", "..B.BB", "..B..B", "...B..", "....BB")), {"B": "brass"})
        for sg in (1, -1):
            put(m, ball(4.6, 6.2 * sg, 26.6, 1.8), "brass")


def praetor_pad(m, f, y, z, sg, d):
    for i in range(3):                                            # great lapped shoulders, ivory at each lip
        s = cap(y, z, 25 - i * 2.6, 30 - i * 2.8, 4.8 - i * 0.3, 10 + i * 0.7)
        put(m, s, ("st_slate", "st_ash", "st_slate")[i])
        put(m, s & (z < 26 - i * 2.6), "ivory2")
    r = np.hypot(X, z - 27.4)
    put(m, (y > 8.6) & (y < 11) & (r < 1.9), "brass")
    put(m, (y > 9.8) & (y < 11) & (r < 1), "teal_glow" if sg < 0 else "orange")


def praetor_arm(m, l):
    put(m, l.band(11.6, 19, g=1), "st_slate")
    put(m, l.band(13, 18, g=2, w0=0) & (np.abs(l.U) < 1.6), "st_ash")
    put(m, l.band(17.6, 19, g=2, w0=-1), "ivory2")
    put(m, l.band(14, 17, g=2, w0=0) & (np.abs(l.U) < 0.8), "teal2")
    put(m, l.band(11.6, 12.6, g=1), "ivory2")
    put(m, l.band(9.9, 11.6), "st_ink2")


def praetor_leg(m, f, l, gap):
    put(m, l.band(1, 8, g=1) & gap, "st_slate")
    put(m, l.band(1.6, 8, g=2, u0=1) & (np.abs(l.W) < 1.8) & gap, "st_ash")
    put(m, l.band(1.6, 8, g=2, u0=1) & (np.abs(l.W) < 0.8) & gap, "ivory2")
    put(m, l.band(7.6, 10.6, g=2, u0=1) & (np.abs(l.W) < 2.2) & gap, "st_slate")
    put(m, l.band(8.4, 9.8, g=3, u0=1) & (np.abs(l.W) < 1) & gap, "brass")
    put(m, l.band(10.6, 14, g=1, w0=0) & gap, "st_ash")
    put(m, l.band(10.6, 11.6, g=1, w0=0) & gap, "ivory2")
    put(m, l.band(2.4, 3.4, g=1) & gap, "st_ink2")


# --------------------------------------------------------------- warbrand
# The Rustbanner clans: hull iron over hides, a mantle of shaggy fur, a welded
# face with the forge still lit behind it, the clan's burnt flag down the back.

IRON, IRON2, FUR, FUR2 = "war_gun", "war_gun2", "smoke_dark", "grime"


def fur(m, s, low, seed=0):
    """A pelt: tufts of uneven length, streaked."""
    along = np.floor(np.where(AY < 6, Y, X))
    n = (along * 5 + seed) % 7
    s = s & (Z > low + (n % 4) * 0.9)
    put(m, s, FUR)
    put(m, s & ((along * 3 + np.floor(Z / 2) + seed) % 4 == 0), FUR2)
    put(m, s & ((along * 5 + np.floor(Z / 2) + seed) % 7 == 0), "bark")
    return s


def warbrand_helm(m, d):
    q = ring(-5.6, 5.4, 5.4, 28, 39, 1.2) & ~((Z > 38) & (np.hypot(X, Y) > 5))
    put(m, q, IRON2)
    m.box(4, -5, 28, 6, 5, 37, IRON)                              # the face, one slab cut and welded
    m.box(6, -3, 28, 7, 3, 32, IRON)
    m.box(6, -1, 32, 7, 1, 37, IRON)
    m.box(4, -5, 33, 6, 5, 35, "soot")
    put(m, (X > 4) & (AY > 1) & (AY < 3.4) & (Z < 34.4) & (Z > 33) & (Z < 35) & (X > 4), "furnace", only_solid=True)
    for y in (-3, -1, 1):                                           # breathing slots, one with the fire behind it
        m.box(6, y, 28, 7, y + 1, 31, "ember" if y == 1 else "soot")
    m.box(5, -5, 35, 7, 5, 36, IRON2)                             # a heavy brow over the eyes
    straight(m, (6.4, 4.6, 37), (6.4, 2.6, 28), 0.6, "rust_streak")   # a weld down the left cheek
    art(m, "front", 37, mirror(("RRRRR",)), {"R": "rust_streak"})
    for sg in (1, -1):
        for x, z in ((3, 36), (-1, 36), (-4, 36), (3, 30)):
            put(m, (np.abs(X - x) < 0.6) & (np.abs(Z - z) < 0.6) & (np.abs(Y - 5.4 * sg) < 1), "hdeck2")
        m.box(-2, 5 if sg > 0 else -7, 30, 3, 7 if sg > 0 else -5, 35, IRON)       # ear plates
        put(m, (AY > 6) & (X > -2) & (X < 3) & (Z < 31) & (Z > 30), "rust_streak", only_solid=True)
    ridge = (AY < 1.4) & (X > -7) & (X < 6.4) & (Z > 37) & (Z < 41.6 - np.clip(np.abs(X) - 3, 0, 9) * 0.6)      # a saw-cut ridge
    ridge &= ~((np.floor(X) % 3 == 0) & (Z > 40))
    put(m, ridge, IRON)
    put(m, ridge & (Z > 39.8), "rusty")
    mane = (X < -3) & (X > -7.6) & (AY < 5.6) & (Z < 37.5 - AY * 0.3) & ~((X < -6.4) & (AY > 4))       # a pelt down the neck
    fur(m, mane, 27, 3)


def warbrand_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), "soot")
    mail = f.torso(13, 21, g=1) & ((np.floor(np.where(np.abs(X) > 3, Y, X)) + np.floor(Z)) % 2 == 0)
    put(m, mail, "gunmetal2")
    art(m, "front", 27, ("III.IIIIIIII", "IIR.IIIIIIIR", "IIIRIIIIIRII", "IIIRIIEEIIII", "JJJRIEEEEIIJ", "JJJRIIEEIIJJ", "RJJRJJJJJJR.", ".RRRRRRRRR..", "..JJJJJJJ..."),
        {"I": IRON, "J": IRON2, "R": "rust_streak", "E": "ember"}, out=2)      # three plates off three hulls, the vent of a forge
    art(m, "front", 24, (".....F......", "............"), {"F": "furnace"})
    for y, z in ((-5, 25), (4, 25), (-4, 21), (3, 21)):
        m.box(7, y, z, 8, y + 1, z + 1, "hdeck2")
    put(m, f.torso(14, 17, g=2), "bark2")
    put(m, f.torso(15, 16, g=2), "bark")
    m.box(4, -2, 13, 7, 2, 18, IRON)                             # a hatch lid for a buckle
    m.box(6, -1, 14, 7, 1, 17, "rusty")
    for i in range(5):                                             # chain across the belt
        z = 13.4 - np.sin(i / 4 * np.pi) * 2.6
        put(m, ball(5.6, 2 + i * 1.1, z, 0.9), "hdeck2" if i % 2 else IRON)
    for y0, y1, z0, c in ((-5, -3, 8, "bark2"), (-3, 0, 6, FUR), (0, 3, 7, "bark2"), (3, 5, 9, FUR2)):      # hides hung in front
        s = (X > 3) & (X < 5) & (Y > y0) & (Y < y1) & (Z < 14) & (Z > z0 + np.floor(Y) % 2)
        put(m, s, c)
    if hang("cape"):                                              # the flag: holes burnt in it, its edge charred
        rag = np.array([5, 7, 4, 8, 6, 9, 5, 7, 6])
        low = lambda a: rag[np.clip(np.floor(Y + 5).astype(int) % 9, 0, 8)] + 0.0
        cloak(m, "rust_streak", "soot", low, y1=7.6)
        back = (X < -5) & (m.g != 0) & (Z < 24)
        put(m, back & (np.abs(Z - 21 + AY * 0.9) < 1.1), "soot", only_solid=True)
        put(m, back & (np.abs(Z - 17.6 + AY * 0.9) < 1.1), "soot", only_solid=True)
        for y, z in ((-4, 9), (4, 15), (-5, 18)):
            r = np.hypot(Y - y, Z - z)
            put(m, back & (r < 2), "soot", only_solid=True)
            put(m, back & (r < 1), 0)
    pelt = (np.abs(X) < 7) & (AY < 9.4) & ~((np.abs(X) > 5.6) & (AY > 8)) & (Z < 29.6 - np.clip(AY - 5, 0, 9) * 0.55) & ~((X > 1) & (AY < 4 + (X - 1) * 0.4))
    pelt &= ~((np.abs(X) < 4) & (AY < 6) & (Z < 27)) & (X < 5)
    fur(m, pelt, 21.5 + np.clip(X, 0, 9) * 0.5, 1)


def warbrand_pad(m, f, y, z, sg, d):
    if sg > 0:                                                     # a slab of hull with its number half gone
        s = (X > -5) & (X < 5) & (y > 6) & (y < 11.6 - np.clip(z - 27, 0, 9) * 0.9) & (z > 19) & (z < 30) & ~((np.abs(X) > 4) & (y > 10.4))
        put(m, s, IRON)
        put(m, s & (z < 20.4), "rust_streak")
        put(m, s & (np.abs(z - 25.6) < 0.6), IRON2)
        put(m, s & (y > 10) & (np.abs(X) < 3) & (z > 21) & (z < 24) & (np.floor(X + z) % 3 == 0), "orange", only_solid=True)
        for x in (-4, 3):
            put(m, s & (X > x) & (X < x + 1) & (z > 28) & (z < 29), "hdeck2")
    else:                                                          # three ribs of pipe, still warm
        for i in range(3):
            s = cap(y, z, 25 - i * 2.8, 29.4 - i * 3, 4.4, 10.4 + i * 0.5)
            put(m, s, IRON if i % 2 else IRON2)
            put(m, s & (z < 26 - i * 2.8), "rusty" if i < 2 else "ember")


def warbrand_arm(m, l):
    put(m, l.band(17.6, 25, g=0), "bark2")
    put(m, l.band(19, 22, g=1) & ((np.floor(l.U) + np.floor(l.Q)) % 2 == 0), "gunmetal2")
    put(m, l.band(11.6, 18, g=1), "bark2")
    for q in (12, 14, 16):
        put(m, l.band(q, q + 1, g=1), "grime")
    if l.side > 0:
        put(m, l.band(12, 18.4, g=2, w0=-1), IRON)
        put(m, l.band(17.4, 18.4, g=2, w0=-1) | l.band(12, 13, g=2, w0=-1), "rust_streak")
        put(m, l.band(14, 16, g=2, w0=0) & (np.abs(l.U) < 1.4), "ember")
    put(m, l.band(9.9, 11.8, g=0), "soot")
    put(m, l.band(10, 12, g=1, u0=0), IRON)


def warbrand_leg(m, f, l, gap):
    put(m, l.band(8, 14.4) & gap, "soot")
    put(m, f.boot(l, toe=2), "soot")
    put(m, f.boot(l, toe=2) & (X > l.foot[0] + 2), IRON)
    tuft = l.band(5, 8.6, g=2) & gap & (l.Q > 5 + np.floor(l.U + l.W) % 3)
    put(m, l.band(1, 7, g=1) & gap, "bark2")
    put(m, tuft, FUR)
    put(m, tuft & (np.floor(l.U * 2 + l.W) % 3 == 0), FUR2)
    put(m, l.band(1.4, 6, g=2, u0=1) & (np.abs(l.W) < 1.8) & gap, IRON)
    put(m, l.band(2.6, 3.6, g=2, u0=1) & (np.abs(l.W) < 1.8) & gap, "rust_streak")
    put(m, l.band(8.4, 11.6, g=2, u0=1) & (np.abs(l.W) < 2.2) & gap, IRON if l.side > 0 else IRON2)
    put(m, l.band(9.4, 10.4, g=3, u0=1) & (np.abs(l.W) < 1) & gap, "hdeck2")


# ------------------------------------------------------------- broodsworn
# People who fight beside the Vharr, in what the brood sheds: the soldiers'
# black shell over red flesh, bone along the edges, their long crest, jaws and
# folded wing cases (vharr_foot.py, vharr_brood.py: the same five colours).

SHELL, SHELL2, FLESH, EDGE, BONE, TIP, EYE = "umbra_black", "smoke_dark", "red_dark", "red2", "fabric_oat2", "ivory2", "neon_red"


def spike(m, pts, r0, r1, mat=BONE, tip=TIP):
    """A bone spine through points, thinning to a pale tip."""
    n = len(pts) - 1
    for i in range(n):
        ra = r0 + (r1 - r0) * i / n
        straight(m, pts[i], pts[i + 1], ra, tip if i == n - 1 else mat)


def broodsworn_helm(m, d):
    put(m, ring(-5, 4.6, 4.8, 28, 38, 1.2), SHELL2)
    for i in range(4):                                              # a throat of ringed flesh
        s = shell(5.2 + (i % 2) * 0.5, 5.0 + (i % 2) * 0.5, 27 + i * 1.5, 28.5 + i * 1.5) & (X < 2)
        put(m, s, FLESH if i % 2 else SHELL2)
    # the crest: from the brow up and back, long and narrow, flesh under it
    t = np.clip((6.4 - X) / 19.4, 0, 1)
    wide = 5.4 - 4.1 * t ** 1.05
    top = 38.4 + 8.4 * np.sin(np.clip(t * 1.5, 0, 1.45)) - np.clip(AY - 0.6, 0, 9) ** 1.4 * 0.5
    thick = np.interp(t, (0, 0.3, 1), (3.0, 4.6, 2.0))
    c = (X < 6.4) & (X > -13.0) & (AY < wide) & (Z < top) & (Z > top - thick - 1.0)
    put(m, c, SHELL)
    put(m, c & (Z < top - thick + 0.4), FLESH)
    put(m, c & (AY > wide - 1.1) & (Z > top - 2.2), EDGE)
    for k in range(6):                                              # bone plates down the middle of it
        x = 3.6 - k * 3.2
        put(m, c & (AY < 1.4 - k * 0.1) & (X < x) & (X > x - 1.9) & (Z > top - 1.2), BONE if k % 2 else TIP)
    for sg in (1, -1):
        spike(m, ((-3, 4.6 * sg, 38), (-6.5, 6.2 * sg, 40.4), (-9.6, 6.0 * sg, 43.6)), 1.1, 0.7)       # a spine each side, swept back
        for k, z in enumerate((35.4, 33.2)):                       # cheek shell, lapped
            straight(m, (-1, 5.3 * sg, z + 1), (4.4, 4.2 * sg, z - 0.8), 1.15, SHELL)
            straight(m, (-1, 5.9 * sg, z), (4.2, 4.8 * sg, z - 1.8), 0.6, EDGE)
        spike(m, ((2.6, 5.2 * sg, 31), (6.4, 4.4 * sg, 29.8), (8.2, 2.2 * sg, 28.6)), 1.2, 0.75)          # tusks closing on the jaw
    m.box(4, -4, 33, 6, 4, 36, SHELL2)
    brow = (X > 3) & (X < 8 - AY * 0.55) & (AY < 5.2) & (Z > 35.2 + AY * 0.34) & (Z < 37.6 + AY * 0.2)
    put(m, brow, SHELL)
    put(m, brow & (Z > 36.4 + AY * 0.25), EDGE)
    art(m, "front", 36, mirror((".G...", ".GGG.", "..GG.")), {"G": EYE})
    m.box(4, -3, 29, 6, 3, 33, FLESH)
    for y in (-3, -1, 0, 2):                                        # teeth
        m.box(6, y, 31, 7, y + 1, 33, TIP if y in (-1, 0) else BONE)
        m.box(5, y, 28, 7, y + 1, 29, BONE)


def broodsworn_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), FLESH)
    put(m, f.torso(13, 21, g=1) & (np.floor(Z) % 2 == 0), EDGE)         # ribbed flesh at the waist
    art(m, "front", 27, mirror(("EEEEEE", "SSSSSE", "SSSSSE", "DSSSSE", "EDSSSE", ".EEDDE", "...BBB")), {"S": SHELL, "D": SHELL2, "E": EDGE, "B": BONE}, out=2)
    art(m, "front", 25, mirror((".SSSE.", "..SSE.", "...SE.", "....E.")), {"S": SHELL, "E": EDGE}, out=1)        # a second plate standing off the first, the glow between
    art(m, "front", 25, mirror((".....G",) * 4), {"G": EYE})
    for i, z in enumerate((20, 17.6, 15.2)):                        # belly shell, narrowing
        w = 4.2 - i * 0.7
        q = f.torso(z - 1.6, z, g=2) & (X > 0) & (AY < w)
        put(m, q, SHELL)
        put(m, q & (AY > w - 1.1), BONE)
    for sg in (1, -1):                                              # ribs round the sides, bone at their ends
        for k, z in enumerate((21.4, 18.8, 16.2)):
            straight(m, (-3, 6.2 * sg, z + 1.2), (3.6, 5.6 * sg, z - 0.6), 0.85, SHELL)
            straight(m, (3.8, 5.4 * sg, z - 0.6), (5.2, 4.2 * sg, z - 1.2), 0.65, TIP)
    put(m, f.torso(13, 15, g=2), SHELL2)
    for sg in (1, -1):                                              # hip shell, long and pointed
        for i in range(2):
            y0 = 1.6 + i * 2.6
            y = np.abs(Y * sg - y0 - 0.9)
            q = (y < 1.5) & (X > 2.6 - i) & (X < 5.6 - i * 0.8) & (Z < 14.6) & (Z > 6.6 + i * 1.6 + y * 1.8)
            put(m, q, SHELL if i == 0 else SHELL2)
            put(m, q & (Z < 8.0 + i * 1.6 + y * 1.8), BONE)
    m.box(5, -1, 12, 7, 1, 15, BONE)
    m.box(6, -1, 13, 7, 1, 14, EYE)
    for i in range(5):                                              # the back: scutes lapping down, flesh between, a spur on each
        z, w = 27.4 - i * 2.7, 6 - i * 0.6
        q = (X < -4) & (X > -7.0 + np.clip(AY - 3, 0, 9) * 0.35) & (AY < w) & (Z < z) & (Z > z - 2.7)
        put(m, q, SHELL)
        put(m, q & (Z < z - 1.8), FLESH)
        if i < 4:
            spike(m, ((-6.6, 0, z - 1.4), (-8.6, 0, z - 0.2)), 0.95, 0.7)
    if hang("cape"):                                              # wing cases folded down the back, in rows
        for sg in (1, -1):
            y = Y * sg
            for i in range(5, -1, -1):
                z1 = 25.5 - i * 3.5
                x = -6.8 - i * 0.55
                w0, w1 = 0.5 + max(0, i - 3) * 0.7, (6.6, 7.4, 7.8, 7.4, 6.2, 4.6)[i]
                low = z1 - 4.6 - np.where(i == 5, (3 - np.abs(y - 2.8)) * 0.8, np.sin(np.clip(y / w1, 0, 1) * np.pi) * 0.9)
                q = (X < x + 0.6) & (X > x - 1.2) & (y > w0) & (y < w1) & (Z < z1) & (Z > low)
                put(m, q, SHELL)
                put(m, q & (np.abs(y - w1 * 0.5) < 0.6), SHELL2)
                put(m, q & (Z < low + 1.1), EDGE)
                put(m, q & (y > w1 - 1.05), BONE if i in (1, 3) else EDGE)
            put(m, (np.abs(X + 9.8) < 1.1) & (np.abs(y - 3) < 0.9) & (Z > 1.8) & (Z < 4.4), TIP)
    c = shell(6, 6.2, 26, 30) & (X < 3)
    put(m, c, SHELL)
    put(m, c & (Z > 29), EDGE)


def broodsworn_pad(m, f, y, z, sg, d):
    r = ((X / 5.2) ** 2 + ((y - 7.4) / 4.4) ** 2 + ((z - 24.6) / 5.4) ** 2)
    dome = (r < 1) & (y > 4.6) & (z > 21.4)                         # a dome of shell over the flesh of the arm
    put(m, dome, SHELL)
    put(m, dome & (z < 22.6), BONE)
    put(m, dome & (np.abs(z - 25.4 - np.abs(X) * 0.3) < 0.55), EDGE)
    q = cap(y, z, 18.6, 21.4, 3.6, 10)
    put(m, q, SHELL2)
    put(m, q & (z < 19.6), EDGE)
    at = f.drop
    for x, h in ((-2.4, 4.4), (1.4, 3.4)):                          # spines, up and out
        spike(m, ((x, 8.6 * sg, 28.4 - at), (x - 0.8, 10.4 * sg, 29.6 + h * 0.4 - at), (x - 1.8, 11.4 * sg, 28.8 + h - at)), 1.1, 0.7)
    if sg > 0:
        put(m, dome & (np.abs(X) < 1) & (y > 10) & (z > 23) & (z < 25), "orange", only_solid=True)


def broodsworn_arm(m, l):
    put(m, l.band(11, 26, g=0), FLESH)
    put(m, l.band(11, 19, g=0) & (np.floor(l.Q) % 2 == 0), EDGE)
    for q in (11.8, 14.2, 16.6):
        put(m, l.band(q, q + 1.8, g=1), SHELL)
    put(m, l.band(17.4, 18.4, g=1, w0=-1), BONE)
    k = l.Q - 11.6
    put(m, l.band(12, 18.6, g=3, w0=0, corner=False) & (np.abs(l.U + 0.4) < 0.9) & (l.W - l.hw < 0.6 + k * 0.32), BONE)      # a blade grown along the forearm
    put(m, l.band(17.2, 18.6, g=3, w0=0, corner=False) & (np.abs(l.U + 0.4) < 0.9), TIP)
    put(m, l.band(9.9, 11.4), SHELL2)
    put(m, l.band(9.9, 11, g=1, u0=0) & (np.floor(l.W) % 2 == 0), TIP)     # claws over the fingers


def broodsworn_leg(m, f, l, gap):
    put(m, l.band(0.6, 14.4) & gap, FLESH)
    put(m, l.band(7, 14.4) & gap & (np.floor(l.Q) % 2 == 0), EDGE)
    put(m, l.band(10.4, 14, g=1, w0=-1) & gap & (l.U > -2.4), SHELL)     # thigh shell
    put(m, l.band(10.4, 11.4, g=1, w0=-1) & gap & (l.U > -2.4), BONE)
    for i, q in enumerate((1.2, 3.6, 6)):
        put(m, l.band(q, q + 1.9, g=1) & gap, SHELL)
        put(m, l.band(q, q + 1, g=1, u0=-1) & gap & (np.abs(l.W) > 1.6), EDGE if i == 2 else SHELL2)
    put(m, l.band(1.2, 8, g=2, u0=1) & (np.abs(l.W) < 1.6) & gap, SHELL)
    put(m, l.band(1.2, 7, g=2, u0=1) & (np.abs(l.W) < 0.8) & gap, BONE)
    put(m, l.band(8, 10.8, g=2, u0=1) & (np.abs(l.W) < 2.2) & gap, SHELL2)
    put(m, l.band(8.8, 10.4, g=4, u0=1, corner=False) & (np.abs(l.W) < 0.9) & gap, TIP)       # a spur at the knee
    b = f.boot(l, toe=2)
    put(m, b, SHELL2)
    x, y, z = l.foot
    put(m, b & (X > x + 1.6) & (Z < z + 2) & (np.floor(np.abs(Y - y)) % 2 == 0), TIP)                 # toe claws


# ---------------------------------------------------------------- corsair
# The free ports: money and nerve. A gilded mask in a deep plum hood, scale
# mail of old coins, a silk cloak, two short blades at the belt.

SILK, SILK2, SILK3 = "oru_plum3", "oru_plum2", "umbra_black"


def corsair_helm(m, d):
    put(m, ring(-5, 4.6, 4.8, 28, 38, 1.2), "umbra_black2")
    x1 = 6.6 - AY * 0.32 - np.clip(30 - Z, 0, 9) * 0.5               # the mask, a calm gilt face, a scar across it
    s = (X > 2) & (X < x1) & (AY < 4.2 - np.clip(31 - Z, 0, 9) * 0.55) & (Z > 28) & (Z < 37.4)
    put(m, s, "rusty")
    put(m, s & (X > x1 - 2.2), "heat_gold")
    face = s & (X > x1 - 1.3)
    put(m, face & (Y < 0.99) & (Y > 0), "gold")
    put(m, face & (AY < 0.99) & (Z > 32) & (Z < 35), "gold")
    put(m, face & (Z > 35.4), "gold")
    art(m, "front", 35, mirror((".KKK.", ".KKK.")), {"K": "umbra_black2"})
    art(m, "front", 35, mirror((".....", "..GG.")), {"G": "neon_violet"})
    straight(m, (6, 3.4, 37), (6.4, 1.2, 30), 0.55, "umbra_black2")
    top = 42 - np.clip(AY - 1, 0, 9) ** 1.35 * 0.55 - np.clip(-X - 1, 0, 9) ** 1.3 * 0.4 - np.clip(X - 3, 0, 9) * 0.8
    hood = (X > -6.8) & (X < 5.8 - np.clip(34 - Z, 0, 9) * 0.5) & (AY < 6.4) & (Z < top) & (Z > 26.6)
    hood &= ~((X > -3) & (AY < 4.6) & (Z < 38.4)) & ~((AY > 5) & (X < -5))
    put(m, hood, SILK)
    put(m, hood & ((np.floor(np.where(AY > 4.6, X, Y)) % 3) == 0) & (Z < 37), SILK3)
    rim = hood & ~np.roll(hood, -1, 0) & (X > 0.6)
    put(m, rim, SILK2)
    for sg in (1, -1):                                             # chains from temple to temple
        for k in range(3):
            put(m, ball(6.2 - k * 0.6, (1.4 + k * 1.5) * sg, 38.6 + k * 0.4, 0.7), "gold2")
    put(m, ball(6.4, 0, 37.8, 0.9), "neon_violet")
    art(m, "back", 38, mirror(("....G", "...G.", "..G.G", "...G.", "....G")), {"G": "gold2"})


def corsair_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), SILK3)
    sc = f.torso(13, 23, g=1)                                      # coins sewn like scales, every other row shifted
    row = np.floor(Z / 2)
    al = np.floor(np.where(np.abs(X) > 3, Y, X) + row)
    put(m, sc, "wood_warm2")
    put(m, sc & (np.floor(Z) % 2 == 0) & (al % 2 == 0), "umbra_black2")
    put(m, sc & (np.floor(Z) % 2 == 1) & (al % 5 == 0), "heat_gold")
    art(m, "front", 27, mirror(("PPPPPP", "PPPPPP", "GPPPPP", ".GPPPP", "..GPPP", "...GPP", "....GP", ".....G")), {"P": "umbra_black", "G": "gold2"}, out=2)      # lacquer breastplate
    art(m, "front", 26, mirror(("SSS...", ".SSS..", "..SSS.", "...SSS", "....SS")), {"S": SILK2})
    put(m, ball(7, 0, 23, 1.0), "neon_violet")
    for z, c in ((14, SILK3), (15, SILK2), (16, SILK3)):              # a wide wound belt
        put(m, f.torso(z, z + 1, g=2), c)
    m.box(5, -2, 14, 7, 2, 17, "heat_gold")
    m.box(6, -1, 15, 7, 1, 16, "umbra_black2")
    for y, h in ((-4, 4), (3, 3), (5, 4)):                           # purses, keys
        m.box(4, y - 1, 14 - h, 6, y + 1, 14, "bark2")
        m.box(4, y - 1, 13, 6, y + 1, 14, "gold2")
    for dz in (0, 3):                                              # two short curved blades, left hip
        straight(m, (3, 7.4, 15.6 - dz * 0.4), (-4, 8.4, 11.6 - dz), 1.0, "umbra_black")
        straight(m, (-4, 8.4, 11.6 - dz), (-8, 8.6, 11 - dz), 0.8, "umbra_black")
        put(m, ball(-8, 8.6, 11 - dz, 1.1), "gold2")
        put(m, ball(3.4, 7.4, 15.8 - dz * 0.4, 1.5), "gold")
        straight(m, (4, 7.3, 16.4 - dz * 0.4), (7, 6.8, 18 - dz * 0.3), 0.8, "bark2")
    art(m, "back", 27, mirror(("PPPPP", "GPPPP", ".GPPP", "..GPP", "...GP", "....G")), {"P": "umbra_black", "G": "gold2"}, out=1)
    if hang("cape"):                                               # silk to the calf, a broad gilt border
        cloak(m, SILK, "gold2", lambda a: 4 + np.abs(a - 3.5) * 0.35, y1=7.6, sweep=3.0)
        back = (X < -5) & (m.g != 0) & (Z < 25)
        put(m, back & (np.floor(AY) % 3 == 0) & (Z > 6) & (Z < 20), SILK2, only_solid=True)
        put(m, back & (np.abs(Z - 7.6 - np.abs(AY - 3.5) * 0.35) < 0.6), "gold2", only_solid=True)
        art(m, "back", 22, mirror(("....G", "...GG", "..G.G", ".G.GG", "..G.G", "...GG", "....G")), {"G": "gold2"})
    q = (np.abs(X) < 6.4) & (AY < 8) & ~((np.abs(X) > 5) & (AY > 6.8)) & (Z > 24.4 - (AY < 3) * (X > 0) * 1.4) & (Z < 28.4) & ~((X > 2) & (AY < 5.6 - (Z - 24)))
    put(m, q & ~((Z > 27.4) & ((np.abs(X) > 5) | (AY > 6.6))), SILK)      # the hood's folds on the shoulders
    put(m, q & (np.floor(X + Z) % 3 == 0) & (Z < 28), SILK2, only_solid=True)
    for sg in (1, -1):
        put(m, ball(5.4, 5.4 * sg, 25.6, 1.4), "gold")
    for k in range(7):
        put(m, ball(6.8, -4.5 + k * 1.5, 25 - np.sin(k / 6 * np.pi) * 2, 0.75), "gold2")


def corsair_pad(m, f, y, z, sg, d):
    for i in range(3):
        s = cap(y, z, 25 - i * 2.4, 29.4 - i * 2.4, 4.4 - i * 0.3, 10 + i * 0.5)
        put(m, s, "umbra_black" if i != 1 else SILK)
        put(m, s & (z < 26 - i * 2.4), "gold2")
    if sg > 0:
        put(m, cap(y, z, 25, 29.4, 4.4, 10) & (np.abs(X) < 1) & (z > 27), "orange", only_solid=True)
    else:
        put(m, (np.hypot(X, z - 27.6) < 1.6) & (y > 9) & (y < 10.8), "gold")


def corsair_arm(m, l):
    put(m, l.band(17, 26, g=0), SILK)
    put(m, l.band(17, 20.4, g=1), SILK)                             # a full sleeve gathered into the gauntlet
    put(m, l.band(17, 20.4, g=1) & (np.floor(l.U + l.W) % 3 == 0), SILK2)
    put(m, l.band(11.4, 17.4, g=1), "umbra_black")
    put(m, l.band(16.6, 17.6, g=2, w0=-1), "gold2")
    put(m, l.band(12.6, 16, g=2, w0=0) & (np.abs(l.U) < (l.Q - 11) * 0.45), "umbra_black")
    put(m, l.band(12.6, 16.4, g=2, w0=0) & (np.abs(l.U) < 0.99), "gold2")
    put(m, l.band(11.4, 12.4, g=1), "gold2")
    put(m, l.band(9.9, 11.4), "bark2")


def corsair_leg(m, f, l, gap):
    put(m, l.band(8, 14.4, g=1) & gap & (l.U > -3), SILK3)
    put(m, l.band(8, 14, g=1) & gap & (np.floor(l.U + l.W) % 3 == 0), SILK)
    put(m, l.band(1, 8.6, g=1) & gap, "umbra_black2")
    put(m, l.band(1.6, 8.4, g=2, u0=1) & (np.abs(l.W) < 1.8) & gap, "umbra_black")
    put(m, l.band(1.6, 8.4, g=2, u0=1) & (np.abs(l.W) < 0.8) & gap, "heat_gold")
    put(m, l.band(7.8, 9.6, g=2) & gap & (l.Q > 8.6 - l.U * 0.2), "bark2")
    put(m, l.band(7.8, 10.4, g=3, u0=1) & (np.abs(l.W) < 1.6) & gap, "gold2")
    for q in (2.6, 5.2):
        put(m, l.band(q, q + 1, g=1) & gap, SILK3)
