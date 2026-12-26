"""Galaxy at Large: THE ORUUN, a peaceful people who live among humans:
purple and gold, with a crest where humans have hair and four golden eyes.

Run from the repo root:
    python3 art/voxel/pipeline/oruun_people.py [names...] [--fast]

  vx_chr_oruun_head_<key>          head, crest and what is worn on it, on the
                                   skull heads.py uses (0.25, cropped)
  vx_chr_oruun_hands_<tone>_<pose> bare hands. Most Oruun wear the clothes of
                                   looks.py and the armour of suits.py over
                                   the shared body; these go over the gloves
  vx_chr_oruun_<role>_<pose>       robes and work dress of their own, body
                                   and all (figure.py, 0.5)

Roles: singer (elder or envoy, layered robes), kin (townsfolk, one long
robe), tuner (engineer or shopkeeper, tools and apron), warden (escort,
light armour). Any head fits any body. Drawn by godot/src/stations/oruun.gd.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import folk  # noqa: E402  (its poses, what hands hold, the common collar)
import heads as H  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
X, Y, Z = F.X, F.Y, F.Z
AY = np.abs(Y)
BODY_POSES = ("idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "aim")
# they talk, wait and serve with the same gestures as everyone (folk.gd doing())
GESTURES = folk.CHAT + folk.SERVE + ("type0", "type1")
ROLES = ("singer", "kin", "tuner", "warden")


# ------------------------------------------------------------------ bodies


def put(m, sel, mat):
    m.g[sel] = M[mat] if mat else 0


def ball(c, r):
    return ((X - c[0]) / r) ** 2 + ((Y - c[1]) / r) ** 2 + ((Z - c[2]) / r) ** 2 <= 1.0


def limbs(m, parts, q0, q1, mat, g=0, gap=None, **k):
    for l in parts:
        s = l.band(q0, q1, g=g, **k)
        put(m, s if gap is None else s & gap, mat)


def robe(m, f, z0, z1, cloth, fold, trim, flare, split=0.0, x0=4.5, y0=6.5):
    """Cloth hanging from height z1 down to z0, wider towards the hem. It
    leans with the stride, and falls over the knees when seated."""
    z = Z + f.drop
    t = np.clip(z1 - z, 0, 99)
    lead = max((l.foot[0] for l in f.legs), default=0.0)
    lean = 0.0 if f.sit else np.clip((13 - z) / 13.0, 0, 1) * 0.5
    reach = 0.0 if f.sit else max(lead, 0.0) * 0.3
    hx, hy = x0 + t * flare + reach * np.clip((13 - z) / 13.0, 0, 1), y0 + t * flare * 0.7
    cx = lean * (1 if lead > 0 else 0)
    s = (np.abs((X - cx) / hx) ** 3 + (AY / hy) ** 3 < 1) & (z > max(z0, 13) if f.sit else z > z0) & (z < z1)
    if f.sit:                     # a lap, then the fall from the knees to the hem
        lap = (X > 0) & (X < 11.5) & (AY < 6.5) & (Z > 5) & (Z < 11)
        fall = (X > 8) & (X < 12.5) & (AY < 6.5 + (11 - Z) * 0.12) & (Z > z0) & (Z < 10)
        s |= (lap | fall) if z0 < 8 else (lap & (X < 6))
    if split:
        s &= ~((X > 0) & (AY < split * np.clip((z1 - 2 - z) / 10.0, 0, 1)))
    put(m, s, cloth)
    put(m, s & (np.mod(np.floor(np.arctan2(Y, X) * 7), 4) == 0) & (z < z1 - 5), fold)
    put(m, s & (Z < z0 + 1.1 if (z0 < 8 or not f.sit) else z < z0 + 1.1), trim)
    if z1 - z0 > 15:              # a worked band above the hem: a wave, as on their instruments
        a = np.floor(np.arctan2(Y, X) * 9)
        put(m, s & (np.floor(Z - z0) == 2 + (np.mod(a, 4) < 2)), trim)


def mantle(m, f, z1, drop, cloth, edge, x0=5.2, y0=7.4):
    """A short cape round the shoulders, longest front and back, its hem worked in the edge colour."""
    z = Z + f.drop
    a = np.arctan2(Y, X)
    hem = z1 - drop + 2.2 * np.abs(np.sin(a)) - 0.9 * np.abs(np.sin(a * 5))
    t = np.clip(z1 - z, 0, 9)
    s = ((np.abs(X) / (x0 + t * 0.16)) ** 3 + (AY / (y0 + t * 0.2)) ** 3 < 1) & (z > hem) & (z < z1)
    put(m, s, cloth)
    put(m, s & (z < hem + 1), edge)


def crescent(m, f, sg, plate, edge):
    """A shoulder plate that sweeps up and out to a point, like the crest."""
    z, y = Z + f.drop, Y * sg
    s = (np.abs(X) < 4.4 - np.clip(z - 27, 0, 9) * 0.55) & (y > 5) & (y < 10.6 + np.clip(z - 25, 0, 9) * 0.42) & (z > 22.5) & (z < 33)
    s &= z < 27.5 + np.clip(y - 7, 0, 9) * 1.35
    s &= ~((np.abs(X) > 3.2) & (y > 9.6) & (z < 25))
    put(m, s, plate)
    top = s & ~np.roll(s, -1, 2)
    put(m, top | (s & (z < 23.6)), edge)


def chimes(m, x, ys, z0, lens):
    """Small gold tubes on threads, which every Oruun wears somewhere."""
    for y, n in zip(ys, lens):
        put(m, (np.abs(X - x) < 0.6) & (np.abs(Y - y) < 0.6) & (Z > z0 - n) & (Z < z0), "gold")
        put(m, (np.abs(X - x) < 0.6) & (np.abs(Y - y) < 0.6) & (Z > z0 - n) & (Z < z0 - n + 1), "oru_glow2")


def body(role, pose):
    m = F.model()
    f = F.figure(pose)
    T = lambda z0, z1, g=0, **k: f.torso(z0, z1, g=g, **k)  # noqa: E731
    gap = f.gap()
    dz = -float(f.drop)

    def arms(sleeve, cuff, hand, q=13, g=1):
        limbs(m, f.arms, 9.9, 26.1, hand)
        limbs(m, f.arms, q, 26.1, sleeve, g)
        limbs(m, f.arms, q, q + 1, cuff, g)

    def boots(mat, sole, g=0):
        limbs(m, f.legs, 2, 8, mat, 1, gap)
        for l in f.legs:
            s = f.boot(l, g=g)
            put(m, s, mat)
            put(m, s & (Z < l.foot[2] + 1), sole)

    held = F.model()
    folk._held(held, pose)
    limbs(m, f.legs, 0, 14.5, "oru_indigo2", 0, gap)
    put(m, T(13, 27) | f.neck(), "oru_indigo")
    if role == "singer":
        boots("oru_indigo2", "oru_plum3")
        robe(m, f, 1, 26, "oru_indigo", "oru_indigo2", "gold", 0.12)
        robe(m, f, 9, 26, "fabric_oat", "fabric_oat2", "gold", 0.16, split=3.5, x0=4.9, y0=6.9)
        arms("fabric_oat", "gold", "oru_lilac", 15)
        limbs(m, f.arms, 14, 18, "fabric_oat", 2)             # wide sleeves
        limbs(m, f.arms, 14, 15, "gold", 2)
        put(m, T(25.9, 28, 2), "gold")
        put(m, (np.abs(X - 5.6) < 0.8) & (AY < 0.8) & (Z > 20 + dz) & (Z < 26 + dz), "gold")
        put(m, ball((6.2, 0, 19 + dz), 1.7), "oru_glow")
        mantle(m, f, 27.4, 6.5, "oru_indigo", "gold")
        put(m, T(25.9, 28, 2), "gold")
        fan = (X > -6.4) & (X < -4.6) & (np.hypot(Y, Z - 25 - dz) < 9.4) & (Z > 25 + dz)      # a collar like an open shell behind the head
        put(m, fan, "oru_indigo2")
        put(m, fan & (np.floor(np.arctan2(Z - 25 - dz, Y) * 7) % 3 == 0), "oru_plum")
        put(m, fan & (np.hypot(Y, Z - 25 - dz) > 8.4), "gold")
        put(m, (np.abs(X - 6.6) < 0.9) & (np.abs(AY - 1.8) < 0.6) & (Z > 19 + dz) & (Z < 27 + dz), "gold")       # the chain it hangs from
        put(m, ball((6.9, 0, 19 + dz), 1.7), "oru_glow")
    elif role == "kin":
        boots("oru_plum3", "dark")
        robe(m, f, 2, 26, "oru_plum", "oru_plum2", "gold", 0.13)
        put(m, T(17, 20, 2), "oru_orchid")                    # a sash, and its tail
        put(m, (X > 4) & (X < 8) & (Y > 1) & (Y < 4) & (Z > 8 + dz) & (Z < 18 + dz) & (m.g != 0), "oru_orchid")
        arms("oru_plum", "gold", "oru_lilac2", 13)
        mantle(m, f, 27.4, 7.5, "oru_indigo", "gold")
        mantle(m, f, 27.4, 4.0, "oru_orchid", "oru_pale", x0=5.6, y0=7.8)
        put(m, T(25, 28.4, 1), "oru_pale")
        put(m, ball((6.2, 0, 24.5 + dz), 1.3), "gold")          # the clasp
        if not f.sit:
            chimes(m, 6.6, (-3.5, -2.5, -4.5), 17, (4, 6, 3))
    elif role == "tuner":
        boots("rust2", "dark")
        put(m, T(12, 27, 1), "oru_indigo")
        robe(m, f, 10, 17, "oru_indigo", "oru_indigo2", "oru_lilac2", 0.2, split=2.0, x0=4.4, y0=6.2)
        put(m, T(20, 26, 2, x0=0, y0=-4, y1=4), "fabric_rust")
        put(m, T(21, 25, 3, x0=2, y0=-2, y1=-1) | T(21, 25, 3, x0=2, y0=1, y1=2), "steel")
        put(m, T(16, 18, 2), "rust2")
        put(m, T(16, 18, 3, x0=2, y0=-1.1, y1=1.1), "gold")
        for y in (-4.5, 4.5):
            put(m, (X > 3) & (X < 6.5) & (np.abs(Y - y) < 1.6) & (Z > 14 + dz) & (Z < 18 + dz), "fabric_rust")
        arms("oru_indigo", "fabric_rust", "oru_plum2", 17)
        limbs(m, f.arms, 10, 15, "fabric_rust", 1)
        put(m, (X > -8) & (X < -4) & (AY < 4) & (Z > 16 + dz) & (Z < 26 + dz), "steel2")      # tuning pack
        put(m, (X > -9) & (X < -7) & (AY < 3) & (Z > 18 + dz) & (Z < 24 + dz), "gold2")
        for y in (-2.5, 2.5):
            put(m, (np.abs(X + 6) < 1) & (np.abs(Y - y) < 1) & (Z > 26 + dz) & (Z < 31 + dz), "gold")
            put(m, ball((-6, y, 31.6 + dz), 1.5), "oru_glow")
        for sg, d in ((1, dict(main="fabric_rust", main2="rust2", trim="gold", cls=0)), (-1, dict(main="steel2", main2="gunmetal2", trim="gold", cls=0))):
            S._pad(m, f, sg, "plate" if sg < 0 else "cap", d)   # a leather shoulder and a steel one
        put(m, T(25.6, 28.4, 1), "oru_lilac2")
        S.seg(m, (5, -4.5, 26 + dz), (6, 3, 18 + dz), 0.7, "rust2")
        if not f.sit:                                         # a tuning fork on the belt
            put(m, (np.abs(X - 1) < 0.6) & (np.abs(Y - 7) < 0.6) & (Z > 7) & (Z < 11), "gold")
            put(m, (np.abs(np.abs(X - 1) - 1.4) < 0.6) & (np.abs(Y - 7) < 0.6) & (Z > 10) & (Z < 16), "gold")
    else:
        boots("oru_plum3", "dark")
        limbs(m, f.legs, 3, 8, "oru_plum", 2, gap, u0=0)
        limbs(m, f.legs, 8, 11, "gold", 1, gap, u0=1)
        put(m, T(12, 20, 1), "oru_indigo2")
        robe(m, f, 7, 16, "oru_indigo", "oru_indigo2", "gold", 0.1, split=4.0, x0=4.3, y0=6.3)
        put(m, T(19, 27, 2), "oru_plum2")
        put(m, T(19, 20, 2) | T(25.9, 28, 2), "gold")
        put(m, T(15, 17, 2), "oru_plum3")
        put(m, ball((5.8, 0, 23 + dz), 1.7), "gold")
        put(m, ball((6.4, 0, 23 + dz), 1.2), "oru_glow")
        arms("oru_indigo2", "gold", "oru_plum3", 12)
        limbs(m, f.arms, 11, 17, "oru_plum2", 1)
        limbs(m, f.arms, 16, 17, "gold", 1)
        for sg in (1, -1):
            crescent(m, f, sg, "oru_plum2", "gold")
        put(m, T(20, 25, 3, x0=4, y0=-4.5, y1=4.5) & (np.abs(Z + f.drop - 25 + AY * 0.7) < 1), "gold")          # the plate's edge, a chevron
        put(m, (X > -7) & (X < -4.6) & (AY < 3.4) & (Z > 17 + dz) & (Z < 27 + dz), "oru_indigo2")            # a resonator behind, humming
        for z in (18, 21, 24):
            put(m, (X > -8) & (X < -6.6) & (AY < 2.4) & (Z > z + dz) & (Z < z + 1.6 + dz), "oru_glow2")
        for y in (-3.5, 3.5):
            put(m, (np.abs(X + 6) < 1) & (np.abs(Y - y) < 0.9) & (Z > 16 + dz) & (Z < 31 + dz), "gold")
        if not f.sit:                                         # hanging plates over the thighs
            for y in (-4.6, 4.6):
                q = (X > 3) & (X < 5.4) & (np.abs(Y - y) < 2) & (Z > 8) & (Z < 15)
                put(m, q, "oru_plum2")
                put(m, q & (Z < 9), "gold")
    m.g[held.g != 0] = held.g[held.g != 0]
    return m


# ------------------------------------------------------------------- heads
# Built on skull() in heads.py, so hats, collars and
# armour sit the same on both: a smooth brow, wide gold eyes under soft lids,
# a small second pair above them, and a crest where humans have hair.


def _crest(style):
    """The crest's lobes: [(points, radius at the root, radius at the tip)]."""
    def sides(pts, r0, r1):
        return [(pts, r0, r1), ([(x, -y, z) for x, y, z in pts], r0, r1)]

    if style == "swept":          # three lobes laid back, the common cut
        return [([(1, 0, 73), (-6, 0, 78), (-13, 0, 80.5), (-19, 0, 80)], 5.6, 2.0)] + sides([(1, 5, 71), (-6, 7.6, 74), (-14, 9, 73.5)], 3.8, 1.5)
    if style == "crown":          # carried upright, an elder's
        return [([(1, 0, 73), (-4, 0, 81), (-9, 0, 89)], 5.6, 1.8)] + sides([(1, 5, 72), (-4, 8, 79), (-7, 10, 85)], 3.8, 1.4)
    if style == "long":           # let down over the neck
        return [([(1, 0, 73), (-7, 0, 77), (-12.5, 0, 72), (-13.5, 0, 62), (-12, 0, 53)], 5.4, 2.2)] + sides([(1, 5, 71), (-6, 8.6, 72), (-10, 9, 64), (-10.5, 8, 56)], 3.7, 1.6)
    if style == "bound":          # gathered in rings behind the head
        return [([(1, 0, 73), (-7, 0, 77), (-13, 0, 76), (-18, 0, 70), (-19, 0, 63)], 5.6, 1.9)] + sides([(1, 5, 71), (-6, 7, 73), (-12, 3.6, 74)], 3.7, 2.6)
    if style == "short":          # young, or trimmed for a helmet
        return [([(1, 0, 73), (-5, 0, 77), (-10, 0, 78)], 5.6, 3.0)] + sides([(1, 5, 71), (-4, 7.4, 73.5), (-8, 8.6, 74)], 3.8, 2.2)
    return [([(3, 0, 74), (-2, 0, 79), (-9, 0, 82), (-15, 0, 80)], 4.4, 1.6)] + sides([(2, 5.4, 70), (-4, 8, 70), (-9, 9.4, 67)], 3.0, 1.4)     # "fan"


# key: skin, its shade, tips and freckles, crest, lids, extras worn
HEADS = {
    "elder": ("oru_lilac", "oru_lilac2", "oru_pale", "crown", "calm", ("rings", "chain", "brow")),
    "dusk": ("oru_plum", "oru_plum2", "oru_orchid", "swept", "open", ("rings",)),
    "orchid": ("oru_orchid", "oru_plum", "oru_pale", "long", "open", ("rings", "stud")),
    "pale": ("oru_pale", "oru_lilac", "oru_orchid", "bound", "open", ("rings", "chain")),
    "violet": ("oru_lilac2", "oru_plum", "oru_pale", "short", "open", ("stud",)),
    "ember": ("oru_plum", "oru_plum2", "gold", "fan", "calm", ("brow", "stud")),
    "mauve": ("oru_lilac", "oru_lilac2", "oru_orchid", "swept", "calm", ("stud", "freckles")),
    "young": ("oru_orchid", "oru_plum", "oru_lilac", "short", "open", ("freckles",)),
    "deep": ("oru_plum", "oru_plum2", "oru_lilac", "long", "calm", ("rings", "freckles")),
    "lilac": ("oru_lilac2", "oru_plum", "oru_orchid", "bound", "open", ("rings", "freckles")),
    # dressed for work: the same people in what the job puts on their heads
    "tuner": ("oru_plum", "oru_plum2", "oru_orchid", "bound", "open", ("goggles", "rings")),
    "tuner2": ("oru_lilac", "oru_lilac2", "oru_pale", "short", "calm", ("goggles", "freckles")),
    "deck": ("oru_lilac2", "oru_plum", "oru_pale", "long", "open", ("hardhat",)),
    "deck2": ("oru_orchid", "oru_plum", "oru_pale", "short", "calm", ("hardhat",)),
    "comms": ("oru_plum", "oru_plum2", "oru_lilac", "swept", "open", ("headset",)),
    "comms2": ("oru_pale", "oru_lilac", "oru_orchid", "short", "open", ("headset", "stud")),
    "guard": ("oru_lilac2", "oru_plum", "oru_pale", "swept", "calm", ("helm",)),
    "guard2": ("oru_plum", "oru_plum2", "oru_orchid", "long", "calm", ("helm",)),
    "warden": ("oru_lilac", "oru_lilac2", "gold", "swept", "calm", ("circlet", "rings")),
    "chef": ("oru_orchid", "oru_plum", "oru_pale", "bound", "open", ("wrap",)),
}


def head(key):
    skin, shade, tip, style, lids, worn = HEADS[key]
    m = H.model()
    x, y, z, ay = H.X, H.Y, H.Z, H.AY
    s = H.skull(0.0, "oval")
    H.put(m, (np.hypot(x + 1, y) < 3.6) & (z > 52) & (z < 58), shade)
    # the crest, ribbed, with paler tips and a ridge along the middle lobe
    for i, (pts, r0, r1) in enumerate(_crest(style)):
        c = H.rod(pts, r0, r1)
        p = np.array(pts, float)
        along = np.zeros(x.shape)
        best = np.full(x.shape, 1e9)
        run = 0.0
        for a, b in zip(p[:-1], p[1:]):
            d = b - a
            n = np.linalg.norm(d)
            t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / (n * n), 0, 1)
            q = (x - a[0] - d[0] * t) ** 2 + (y - a[1] - d[1] * t) ** 2 + (z - a[2] - d[2] * t) ** 2
            near = q < best
            best[near] = q[near]
            along[near] = (run + t * n)[near]
            run += n
        H.put(m, c, skin)
        H.put(m, c & (along > 6) & (along < run * .72) & (np.mod(along, 3.5) < 1.0), shade)
        H.put(m, c & (along > run * .72), tip)
        if "rings" in worn:
            H.put(m, H.rod(pts, r0 + .5, r1 + .5) & (np.abs(along - run * .7) < .9), "gold")
    H.put(m, s, skin)
    fr = s & ~np.roll(s, -1, 0) & (x > 0)                # the outermost cells of the face
    skinned = s & (z < 74)
    H.put(m, s & (z < 57) & (x < 6), shade)              # under the jaw
    H.put(m, fr & (ay > 4.6) & (z > 57) & (z < 61.5), shade)        # hollow of the cheek
    H.put(m, s & (np.abs(x + 1) < 1.6) & (ay > 6.4) & (z > 63) & (z < 67), shade)      # a small flat ear
    # eyes: wide, gold, dark-rimmed, a round pupil and a catch of light
    hi = 68.0 if lids == "calm" else 69.0
    H.put(m, fr & (ay > 1) & (ay < 7) & (z > 63) & (z < hi + 1) & ~((ay > 6) & (z > hi - 1)) & ~((ay < 2) & (z > hi)), "oru_plum3")
    H.put(m, fr & (ay > 2) & (ay < 6) & (z > 64) & (z < hi), "gold")
    H.put(m, fr & (ay > 3) & (ay < 5) & (z > 65) & (z < 67), "umbra_black")
    H.put(m, fr & (ay > 2) & (ay < 6) & (z > 64) & (z < 65), "oru_glow")
    H.put(m, fr & (((y > 4) & (y < 5)) | ((y > -4) & (y < -3))) & (z > 66) & (z < 67), "white")
    H.put(m, fr & (ay > 1) & (ay < 3) & (z > 71) & (z < 72.4), "oru_glow2")             # the second pair
    H.put(m, fr & (ay > 1) & (ay < 3) & (z > 70) & (z < 71), shade)
    # a low nose, and a mouth that turns up at the ends
    H.put(m, H.box(7, 9, -1, 1, 61, 64), skin)
    H.put(m, H.box(7, 8.6, -1, 1, 60.4, 61), shade)
    H.put(m, fr & (ay < 2) & (z > 58) & (z < 59), "oru_plum3")
    H.put(m, fr & (ay > 2) & (ay < 3.2) & (z > 59) & (z < 60), "oru_plum3")
    H.put(m, fr & (ay < 2) & (z > 57) & (z < 58), tip if tip != "gold" else shade)
    if "freckles" in worn:
        for a, b in ((5.5, 62.5), (6.5, 61.5), (4.5, 61.5), (5.5, 70.5), (6.5, 71.5)):
            H.put(m, s & (x > 1) & (np.abs(ay - a) < .6) & (np.abs(z - b) < .6), tip)
        H.put(m, skinned & (ay > 7) & (np.abs(x - 3) < 3) & (np.mod(np.floor(x) + np.floor(z), 3) == 0) & (z > 66), tip)
    if "brow" in worn:
        H.put(m, fr & (ay < 1) & (z > 69) & (z < 74), "gold")
    if "stud" in worn:
        H.put(m, H.both(-2, 0, 7, 9, 61, 63), "gold")
    if "chain" in worn:                                   # ear to crest
        for t in np.linspace(0, 1, 9):
            H.put(m, H.both(-2 - 6 * t - .6, -2 - 6 * t + .6, 7.4, 9.4, 62 + 8 * t ** 2, 63.3 + 8 * t ** 2), "gold")
    if "circlet" in worn:
        H.put(m, H.skull(0.9, "oval") & (z > 72) & (z < 74) & (x > -4), "gold")
        H.put(m, H.box(8, 10, -1, 1, 71.5, 74.5), "oru_glow")
    if "goggles" in worn:                                 # pushed up on the brow
        g = H.skull(1.0, "oval")
        H.put(m, g & (z > 71.5) & (z < 74) & (x < 6), "wood_warm2")
        H.put(m, H.both(5.5, 10, .6, 6.4, 70.5, 75.5), "brass")
        H.put(m, H.both(9, 10.6, 1.6, 5.4, 71.5, 74.5), "cyan_dim")
    if "headset" in worn:
        H.put(m, H.skull(1.4, "oval") & (np.abs(x + 1) < 1.2) & (z > 66), "gunmetal")
        H.put(m, H.both(-4, 2, 7, 10, 62, 68), "gunmetal2")
        H.put(m, H.both(-2, 0, 10, 10.8, 64, 66), "oru_glow2")
        H.put(m, H.rod([(0, 9, 62), (6, 8.6, 59), (9.4, 4, 58.4)], .8), "gunmetal")
        H.put(m, H.ball((9.6, 3.4, 58.4), 1.3), "dark")
    if "hardhat" in worn:                                 # split at the back for the crest
        cut = ~((x < -2) & (ay < 5.5) & (z > 72))
        H.put(m, H.skull(1.9, "oval") & (z > 70) & (x > -7) & cut, "opt_yellow")
        H.put(m, H.skull(2.3, "oval") & (z > 72) & (ay < 1.5) & (x > -3), "opt_yellow2")
        H.put(m, (((x - 1) / 12) ** 2 + (ay / 10.6) ** 2 < 1) & (z > 70) & (z < 71.2) & (x > 3), "opt_yellow2")
        H.put(m, H.box(9, 11.6, -2, 2, 72.5, 76), "gunmetal")
        H.put(m, H.box(11, 12.2, -1, 1, 73.4, 75.2), "lamp_white")
    if "helm" in worn:                                    # station security, open at the face and the crest
        cut = ~((x < -3) & (ay < 5.5) & (z > 73))
        g = H.skull(1.8, "oval") & cut & (x > -9) & ~((x > 3) & (ay < 7.2) & (z < 70.4))
        H.put(m, g & (z > 59), "white")
        H.put(m, g & (z > 59) & (z < 61), "teal")
        H.put(m, H.skull(2.4, "oval") & cut & (ay < 1.6) & (z > 72) & (x > -4), "teal")
        H.put(m, H.skull(2.4, "oval") & (x > 3) & (z > 70) & (z < 73), "gunmetal2")
        H.put(m, H.both(-3, 1, 9, 11, 63, 67), "gunmetal2")
    if "wrap" in worn:                                    # a cook's headband, knotted at the side
        H.put(m, H.skull(1.0, "oval") & (z > 70) & (z < 74.5), "fabric_oat")
        H.put(m, H.skull(1.1, "oval") & (z > 71.6) & (z < 72.8), "fabric_rust")
        H.put(m, H.box(-4, 0, 8, 11, 69, 73) | H.box(-6, -3, 9, 10.6, 64, 70), "fabric_oat")
    m.g[folk.collar() & (m.g == 0)] = folk.MASK           # the neck goes down inside whatever they wear
    return H.crop(m, body=True)


HANDS = {"lilac": "oru_lilac", "violet": "oru_lilac2", "plum": "oru_plum", "orchid": "oru_orchid", "pale": "oru_pale"}
SHOWN = ("idle", "walk0", "walk0h", "walk1", "walk1h", "sit")


def hands(tone, pose):
    """Bare hands over the gloves a jacket or suit comes with. The sleeves
    and what the hands hold are along as the stand-in, so they stay in front."""
    m = F.model()
    f = F.figure(pose)
    for l in f.arms:
        put(m, l.band(9.9, 12.5, corner=pose not in F.FOLK_ARMS), HANDS[tone])
    held = F.model()
    folk._held(held, pose)
    for l in f.arms:
        held.g[l.band(12.5, 26.1, g=1)] = folk.MASK
    m.g[held.g != 0] = folk.MASK
    return S.mask_body(m, pose)


MODELS = {"vx_chr_oruun_head_" + _k: (lambda k=_k: head(k)) for _k in HEADS}
for _t in HANDS:
    for _p in SHOWN + folk.CHAT + folk.SERVE + ("type0", "type1") + folk.CHORES:
        MODELS["vx_chr_oruun_hands_%s_%s" % (_t, _p)] = lambda t=_t, p=_p: hands(t, p)
for _r in ROLES:
    for _p in BODY_POSES + GESTURES:
        MODELS["vx_chr_oruun_%s_%s" % (_r, _p)] = lambda r=_r, p=_p: body(r, p)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    todo = [k for k in MODELS if not names or any(k.startswith(n) for n in names)]
    for n in todo:
        MODELS[n]().export(n, blend=not fast, preview=not fast)
    print("built", len(todo))


if __name__ == "__main__":
    main()
