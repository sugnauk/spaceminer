"""Galaxy at Large: THE THESSIL, the second peaceful people who live among
humans: green, broad-headed, gold eyes set high, and leaves where humans have
hair. They grow what others build.

Run from the repo root:
    python3 art/voxel/pipeline/thessil_people.py [names...] [--fast]

  vx_chr_thessil_head_<key>          head, fronds and what is worn on it (0.25)
  vx_chr_thessil_hands_<tone>_<pose> bare hands over the clothes of looks.py,
                                     folk.py and suits.py, as with the Oruun
  vx_chr_thessil_<role>_<pose>       their own dress, body and all (0.5)

Roles: healer (elder or envoy, robe and shawl), kin (townsfolk, a wrapped
tunic), grower (engineer or shopkeeper, apron and a basket of seedlings),
barkguard (escort, grown armour). Any head fits any body. The colours are the
"thessil" book in voxlib.py. Drawn by godot/src/stations/thessil.gd.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import folk  # noqa: E402
import heads as H  # noqa: E402
import oruun_people as O  # noqa: E402  (robes, limbs and the list of poses)
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

X, Y, Z = F.X, F.Y, F.Z
AY = np.abs(Y)
put, ball, limbs = O.put, O.ball, O.limbs
ROLES = ("healer", "kin", "grower", "barkguard")


# ------------------------------------------------------------------ bodies


def leaves(m, f, z1, drop, n, cloth, rib, tip, x0=5.4, y0=7.6, turn=0.0):
    """A collar of overlapping leaves round the shoulders, points down."""
    z = Z + f.drop
    a = np.arctan2(Y / y0, X / x0) + turn
    u = np.abs(np.mod(a / (2 * np.pi) * n, 1.0) - 0.5) * 2      # 0 on a leaf's rib .. 1 between two
    t = np.clip(z1 - z, 0, 12)
    s = ((np.abs(X) / (x0 + t * 0.17)) ** 3 + (AY / (y0 + t * 0.2)) ** 3 < 1) & (z < z1) & (z > z1 - drop * (1.0 - 0.75 * u ** 1.6))
    put(m, s, cloth)
    put(m, s & (u < 0.16), rib)
    put(m, s & (u > 0.86), rib)
    put(m, s & (z < z1 - drop + 1.6) & (u < 0.5), tip)


def flower(m, c, r=1.7):
    """A small open flower with a lit heart."""
    x, y, z = c
    for a in np.arange(5) * 2 * np.pi / 5 + 0.3:
        put(m, ball((x, y + np.cos(a) * r, z + np.sin(a) * r), r * 0.62), "th_petal")
    put(m, ball((x + 0.6, y, z), r * 0.6), "th_bloom")


def body(role, pose):
    m = F.model()
    m.book = "thessil"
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
    limbs(m, f.legs, 0, 14.5, "th_terra2", 0, gap)
    put(m, T(13, 27) | f.neck(), "th_oat")
    if role == "healer":
        boots("th_bark", "th_bark2")
        O.robe(m, f, 1, 26, "th_oat", "th_oat2", "th_terra", 0.12)
        O.robe(m, f, 7, 26, "th_cream", "th_cream2", "th_copper", 0.15, split=3.5, x0=4.9, y0=6.9)
        arms("th_oat", "th_terra", "th_deep", 15)
        limbs(m, f.arms, 13, 18, "th_oat", 2)
        limbs(m, f.arms, 13, 14, "th_terra", 2)
        put(m, T(15.5, 17.5, 2), "th_bark")
        put(m, T(16, 17, 3, x0=2, y0=-1.1, y1=1.1), "th_copper")
        O.mantle(m, f, 27.6, 8.5, "th_terra", "th_cream", x0=5.5, y0=7.7)
        O.mantle(m, f, 27.6, 5.0, "th_terra2", "th_copper", x0=5.8, y0=8.0)
        put(m, T(25.9, 28.2, 2), "th_cream")
        flower(m, (6.9, -3.4, 23.4 + dz))
        if not f.sit:                                         # the satchel of cuttings, slung
            S.seg(m, (5.6, 6, 25 + dz), (6.4, -5, 15 + dz), 0.75, "th_bark")
            s = (X > 3.4) & (X < 7.6) & (Y > -8.6) & (Y < -3.4) & (Z > 10) & (Z < 15.6)
            put(m, s, "th_bark")
            put(m, s & (Z > 13.6), "th_terra2")
            for y, h, c in ((-7.4, 18.4, "th_deep"), (-6, 19.4, "th_lime"), (-4.6, 17.6, "th_deep")):
                put(m, (np.abs(X - 5.4) < 1.1) & (np.abs(Y - y) < 0.8) & (Z > 15) & (Z < h), c)
                put(m, (np.abs(X - 5.4) < 1.1) & (np.abs(Y - y) < 0.8) & (Z > h - 1) & (Z < h), "th_petal")
    elif role == "kin":
        boots("th_bark", "th_bark2")
        limbs(m, f.legs, 8, 14, "th_bark", 1, gap)
        O.robe(m, f, 5, 26, "th_deep2", "th_dark", "th_copper", 0.12, split=2.6)
        put(m, T(12.5, 27, 1) & (Y > (Z + f.drop - 20) * 0.7 - 1), "th_deep")        # wrapped over, left on right
        put(m, T(12.5, 27, 2) & (np.abs(Y - (Z + f.drop - 20) * 0.7) < 0.9) & (X > 0), "th_cream")
        put(m, T(15, 18, 2), "th_terra")                      # the sash and its two ends
        put(m, T(16, 17, 2), "th_copper")
        if not f.sit:
            for y, h in ((3.2, 7.0), (4.8, 9.0)):
                q = (X > 4.4) & (X < 7.4) & (np.abs(Y - y) < 0.9) & (Z > h) & (Z < 16) & (m.g != 0)
                put(m, q, "th_terra")
                put(m, q & (Z < h + 1.2), "th_petal")
        arms("th_deep2", "th_copper", "th_lime", 14)
        limbs(m, f.arms, 14, 19, "th_deep2", 1)
        leaves(m, f, 27.4, 5.0, 9, "th_lime2", "th_dark", "th_petal2")
        put(m, T(25.6, 28.4, 1), "th_cream")
        put(m, ball((6.4, 0, 25 + dz), 1.2), "th_copper")
    elif role == "grower":
        boots("th_bark", "th_bark2")
        put(m, T(12, 27, 1), "th_cream")
        limbs(m, f.legs, 8, 14.5, "th_terra2", 1, gap)
        O.robe(m, f, 8, 17, "th_terra", "th_terra2", "th_copper", 0.1, split=1.6, x0=4.4, y0=6.2)
        put(m, T(17, 25, 2, x0=0, y0=-3.6, y1=3.6), "th_terra")
        put(m, T(24, 25, 2, x0=0, y0=-3.6, y1=3.6), "th_copper")
        put(m, T(18.5, 22, 3, x0=2, y0=-2.6, y1=2.6), "th_terra2")            # the bib pocket, with snips and a label in it
        put(m, T(21, 24, 3, x0=2, y0=-1.9, y1=-1), "steel")
        put(m, T(21, 23.4, 3, x0=2, y0=0.6, y1=2), "th_cream")
        for y in (-4.4, 4.4):
            put(m, T(18, 27.6, 2) & (np.abs(Y - y) < 0.9), "th_bark")          # braces
        put(m, T(15, 17, 2), "th_bark")
        put(m, T(15, 17, 3, x0=2, y0=-1.1, y1=1.1), "th_copper")
        for y in (-4.6, 4.6):
            put(m, (X > 3.4) & (X < 7) & (np.abs(Y - y) < 1.7) & (Z > 11.5 + dz) & (Z < 16 + dz), "th_bark")
        arms("th_cream", "th_terra", "th_lime", 18)
        limbs(m, f.arms, 10, 13.5, "th_bark", 1)              # work gauntlets, open at the fingers
        put(m, T(25.6, 28.2, 1), "th_oat")
        s = (X > -9.6) & (X < -4.4) & (AY < 4.8) & (Z > 15 + dz) & (Z < 24.6 + dz)      # the basket on their back
        weave = np.mod(np.floor(Z) + np.floor((Y + 20) / 2), 2) == 0
        put(m, s, "th_oat2")
        put(m, s & weave, "th_bark")
        put(m, s & ((Z > 23.4 + dz) | (Z < 16.2 + dz)), "th_copper2")
        r = np.random.RandomState(4)
        for i in range(9):
            y, x = r.uniform(-4, 4), r.uniform(-8.4, -5.6)
            S.seg(m, (x, y, 24 + dz), (x + r.uniform(-1.6, 0.6), y * 1.3, r.uniform(27, 31.5) + dz), 0.85, ("th_deep", "th_lime", "th_deep2")[i % 3])
        for y in (-3.4, 0.4, 3.6):
            put(m, ball((-7.4, y * 1.2, 30.8 + dz + (y < 1)), 1.15), "th_petal")
    else:
        boots("th_bark2", "dark")
        for q0, q1 in ((3, 6.2), (6.4, 9.6)):                 # greaves like husks, one over the other
            limbs(m, f.legs, q0, q1, "th_deep2", 2, gap, u0=-1)
            limbs(m, f.legs, q0, q0 + 0.9, "th_copper", 2, gap, u0=-1)
        put(m, T(12, 20, 1), "th_terra2")
        O.robe(m, f, 7, 16, "th_terra", "th_terra2", "th_copper", 0.1, split=4.0, x0=4.3, y0=6.3)
        put(m, T(16, 27, 2), "th_bark")
        for z in (18.4, 21.4, 24.4):                          # a cuirass of bark, bound with copper
            put(m, T(z, z + 0.9, 2), "th_copper2")
        put(m, T(17, 27, 2) & (np.mod(np.floor(Y * 1.5 + np.sin(Z * 0.8) * 1.4), 4) == 0), "th_bark2")
        put(m, T(17, 26, 3, x0=2, y0=-3.8, y1=3.8) & (np.abs(Z + f.drop - 25 + AY * 1.5) < 2.2), "th_deep")
        put(m, T(17, 26, 3, x0=2, y0=-0.6, y1=0.6), "th_lime2")
        flower(m, (6.6, 0, 22.6 + dz), 1.5)
        put(m, T(14.5, 16.5, 2), "th_bark2")
        put(m, T(14.5, 16.5, 3, x0=2, y0=-1.1, y1=1.1), "th_copper")
        arms("th_terra2", "th_copper", "th_bark2", 12)
        limbs(m, f.arms, 11, 17, "th_deep2", 1)
        limbs(m, f.arms, 16, 17, "th_copper", 1)
        for sg in (1, -1):                                    # shoulders of three leaves, each under the last
            for i, c in ((2, "th_dark"), (1, "th_deep2"), (0, "th_deep")):
                y, z = Y * sg - 8.6 - i * 0.9, Z + f.drop - 27.4 + i * 2.6
                s = (np.abs(X) / (5.4 - i * 0.6)) ** 2 + (y / 3.6) ** 2 + (z / 2.3) ** 2 < 1
                put(m, s, c)
                put(m, s & (np.abs(X) < 0.6), "th_lime2")
                put(m, s & (y > 3.0) & (np.abs(X) < 3), "th_copper")
        put(m, T(25.6, 28.2, 1), "th_oat2")
        for y in (-3, 0, 3):                                  # a quiver of seed pods behind
            s = (np.abs(X + 6.2) < 1.3) & (np.abs(Y - y) < 1.2) & (Z > 16 + dz) & (Z < 27 + dz)
            put(m, s, "th_bark2")
            put(m, ball((-6.2, y, 28 + dz), 1.6), "th_lime2")
            put(m, ball((-6.2, y, 29.2 + dz), 1.0), "th_petal")
    m.g[held.g != 0] = held.g[held.g != 0]
    return m


# ------------------------------------------------------------------- heads
# On the grid of heads.py, so collars sit the same: a broad low head, eyes in
# domes on top of it, a wide mouth over a pale jaw, and fronds for hair.


def vol(g=0.0):
    x, y, z = H.X, H.Y, H.Z
    p = 2.5
    a = np.abs((x + 0.6) / (8.4 + g)) ** p + np.abs(y / (9.8 + g)) ** p + np.abs((z - 65.0) / (8.8 + g)) ** p < 1
    b = np.abs((x - 3.4) / (8.0 + g)) ** p + np.abs(y / (8.8 + g)) ** p + np.abs((z - 61.4) / (5.4 + g)) ** p < 1
    return a | b


EYE = (3.4, 6.8, 72.0)

EYE_R = 5.0


def domes(g=0.0):
    return H.ball(EYE, EYE_R + g) | H.ball((EYE[0], -EYE[1], EYE[2]), EYE_R + g)


def frond(m, pts, w, c, vein, tip, lift=(0, 0, 1)):
    """A leaf along a bent line of points, w half wide in the middle, with a
    rib, side veins and a coloured tip."""
    x, y, z = H.X, H.Y, H.Z
    pts = [np.array(p, float) for p in pts]
    total = sum(np.linalg.norm(b - a) for a, b in zip(pts[:-1], pts[1:]))
    run = 0.0
    s = np.cross(pts[1] - pts[0], lift)                       # it bends along its rib and never twists
    for i, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
        d = b - a
        n = np.linalg.norm(d)
        d = d / n
        s = s - d * (s @ d)
        s = s / np.linalg.norm(s)
        up = np.cross(s, d)
        q = (x - a[0], y - a[1], z - a[2])
        along = q[0] * d[0] + q[1] * d[1] + q[2] * d[2]
        t = np.clip((run + along) / total, 0, 1)
        u = np.abs(q[0] * s[0] + q[1] * s[1] + q[2] * s[2])
        h = q[0] * up[0] + q[1] * up[1] + q[2] * up[2]
        ww = w * np.sin(np.clip(t * 0.9 + 0.1, 0, 1) ** 0.8 * np.pi) + 0.7
        cup = h - u * u / (w * 5.0)                            # the edges curl up a little
        leaf = (along > (-0.01 if i == 0 else -1.4)) & (along < n + (0 if i == len(pts) - 2 else 1.4)) & (u < ww) & (np.abs(cup) < 1.05)
        H.put(m, leaf, c)
        H.put(m, leaf & (np.mod(t * total - u * 0.9, 4.6) < 0.9), vein)
        H.put(m, leaf & (t > 0.76), tip)
        H.put(m, leaf & (u < 0.75) & (t < 0.9), vein)
        run += n


def _fronds(style):
    """[(points, half width, which way is up)] for one head."""
    def two(pts, w, up=(0, 0, 1)):
        return [(pts, w, up), ([(x, -y, z) for x, y, z in pts], w, (up[0], -up[1], up[2]))]

    mid = (-1.0, 0, 0.35)
    if style == "laid":           # swept back, the common way
        return two([(-3, 4, 72), (-11, 9, 76), (-19, 14, 75)], 4.2) + [([(-1, 0, 73), (-10, 0, 79), (-20, 0, 80)], 5.0, (0, 0, 1))]
    if style == "tall":           # carried upright
        return two([(-2, 2.6, 72), (-5, 5, 82), (-9, 8.4, 92)], 3.9, (1, 0, 0.3))
    if style == "crown":          # an elder's, all of them up and out
        return [([(-5, 0, 72), (-13, 0, 80), (-19, 0, 88)], 4.4, mid)] + two([(-3, 3, 72), (-9, 9, 81), (-13, 13, 90)], 4.2, mid) + two([(-3, 7, 69), (-9, 14, 74), (-15, 18.6, 77)], 3.4)
    if style == "long":           # let down over the neck
        return two([(-3, 4, 72), (-10, 7.4, 73), (-13, 8.4, 64), (-13, 8.6, 55)], 3.8) + [([(-2, 0, 73), (-11, 0, 76), (-15, 0, 66), (-15, 0, 53)], 4.8, (0, 0, 1))]
    if style == "short":          # young, or trimmed for a helmet
        return two([(-3, 3, 72), (-9, 6.4, 76), (-13, 8.6, 77)], 2.9) + [([(-2, 0, 73), (-9, 0, 79), (-13, 0, 82)], 3.0, (0, 0, 1))]
    if style == "tied":           # gathered behind and bound with copper
        return [([(-3, 0, 73), (-10, 0, 76), (-15, 0, 75)], 3.2, (0, 0, 1)), ([(-13, 0, 76), (-19, 3, 82), (-22, 5, 88)], 3.2, mid),
                ([(-13, 0, 76), (-19, -4, 80), (-24, -8, 83)], 3.2, mid), ([(-13, 0, 75), (-20, 0, 72), (-24, 0, 65)], 3.4, (0, 0, 1))]
    return two([(-2, 6, 71), (-6, 13, 74), (-10, 18.4, 71)], 3.4) + two([(-3, 2.6, 73), (-10, 6, 80), (-16, 9, 84)], 3.8, mid)      # "fan"


TONES = {"deep": ("th_deep", "th_deep2"), "lime": ("th_lime", "th_lime2"), "dark": ("th_dark", "th_dark2"), "sage": ("th_sage", "th_sage2"), "teal": ("th_teal", "th_teal2")}
# key: tone, the fronds' colour and vein, tips, style, lids, spots' seed, extras worn
HEADS = {
    "elder": ("sage", "th_deep", "th_deep2", "th_petal", "crown", "calm", 2, ("flower", "beads")),
    "fern": ("deep", "th_deep", "th_deep2", "th_petal", "laid", "open", 3, ("beads",)),
    "lime": ("lime", "th_lime", "th_lime2", "th_petal", "tall", "open", 4, ()),
    "pine": ("dark", "th_deep2", "th_dark2", "th_petal2", "fan", "open", 5, ("stud",)),
    "reed": ("sage", "th_sage2", "th_deep2", "th_cream", "long", "calm", 6, ("beads",)),
    "moss": ("deep", "th_lime2", "th_dark", "th_eye", "long", "open", 7, ()),
    "pool": ("teal", "th_teal", "th_teal2", "th_petal", "laid", "calm", 8, ("stud",)),
    "sprout": ("lime", "th_deep", "th_deep2", "th_petal", "short", "open", 9, ()),
    "heron": ("teal", "th_deep2", "th_dark2", "th_cream", "tied", "open", 10, ("stud",)),
    "ember": ("dark", "th_terra", "th_terra2", "th_eye", "fan", "calm", 11, ("beads",)),        # leaves that have turned
    # dressed for work
    "grower": ("lime", "th_lime", "th_lime2", "th_petal", "tied", "open", 12, ("goggles",)),
    "grower2": ("deep", "th_deep", "th_deep2", "th_petal", "short", "calm", 13, ("goggles", "stud")),
    "deck": ("deep", "th_deep", "th_deep2", "th_petal", "long", "open", 14, ("hardhat",)),
    "deck2": ("sage", "th_sage2", "th_deep2", "th_petal2", "short", "calm", 15, ("hardhat",)),
    "comms": ("teal", "th_teal", "th_teal2", "th_petal", "tall", "open", 16, ("headset",)),
    "comms2": ("lime", "th_deep", "th_deep2", "th_cream", "short", "open", 17, ("headset", "stud")),
    "guard": ("dark", "th_deep2", "th_dark2", "th_petal2", "laid", "calm", 18, ("helm",)),
    "guard2": ("deep", "th_deep", "th_deep2", "th_petal", "short", "calm", 19, ("helm",)),
    "bark": ("dark", "th_deep", "th_dark2", "th_petal", "laid", "calm", 20, ("band",)),
    "chef": ("lime", "th_deep", "th_deep2", "th_petal", "tied", "open", 21, ("wrap",)),
    "medic": ("sage", "th_deep", "th_deep2", "th_petal", "tied", "open", 22, ("flower",)),
}


def head(key):
    tone, leaf, vein, tip, style, lids, seed, worn = HEADS[key]
    skin, shade = TONES[tone]
    m = H.model()
    m.book = "thessil"
    x, y, z, ay = H.X, H.Y, H.Z, H.AY
    s = vol()
    H.put(m, (np.hypot(x + 1, y) < 3.8) & (z > 52) & (z < 60), shade)
    for pts, w, up in _fronds(style):
        frond(m, pts, w, leaf, vein, tip, up)
    if style == "tied":
        H.put(m, H.ball((-12.6, 0, 75.6), (1.6, 3.4, 3.0)), "th_copper")
    H.put(m, s | domes(), skin)
    r = np.random.RandomState(seed)
    for _ in range(15):                                        # mottling over the crown and the cheeks, never the same twice
        c = (r.uniform(-8, 2), r.uniform(-10, 10), r.uniform(63, 74))
        H.put(m, s & H.ball(c, r.uniform(1.0, 2.2)), shade)
    fr = (m.g != 0) & ~np.roll(m.g != 0, -1, 0) & (x > 2)
    lip = 61.4 + (ay / 8.0) ** 2 * 2.4                         # a wide mouth, up at the ends
    jaw = s & (z < lip) & (x > -4)
    H.put(m, jaw, "th_cream")
    H.put(m, s & (z < 57) & (x > -4), "th_cream2")
    H.put(m, s & (x > 0) & (ay < 8.4) & (np.abs(z - lip) < 0.62) & (fr | (ay > 5.5)), "th_dark2")
    H.put(m, (fr | (s & ~np.roll(s, -1, 2))) & (x > 8) & (ay > 1) & (ay < 2.1) & (np.abs(z - 64.6) < 0.6), "th_dark2")       # nostrils
    # the eyes look out and a little forward: gold round a wide dark bar, a catch of light
    for sg in (1, -1):
        yy = y * sg
        d = np.array((0.80, 0.46, 0.38))
        d = d / np.linalg.norm(d)
        ex, ey, ez = x - EYE[0], yy - EYE[1], z - EYE[2]
        rad = np.sqrt(ex ** 2 + ey ** 2 + ez ** 2)
        dome = rad < EYE_R
        c = (ex * d[0] + ey * d[1] + ez * d[2]) / np.maximum(rad, 0.1)
        e1 = (-ex * d[1] + ey * d[0]) / np.hypot(d[0], d[1])   # across the eye, and up it
        e2 = ez * np.hypot(d[0], d[1]) - (ex * d[0] + ey * d[1]) / np.hypot(d[0], d[1]) * d[2]
        H.put(m, dome & (c > 0.60), shade)
        H.put(m, dome & (c > 0.68), "th_eye")
        H.put(m, dome & (c > 0.68) & (e2 < -1.5), "th_eye2")
        H.put(m, dome & (c > 0.6) & ((e1 / 2.5) ** 2 + (e2 / 1.75) ** 2 < 1), "umbra_black")
        H.put(m, dome & (c > 0.6) & (np.abs(e1 * sg + 1.0) < 0.62) & (np.abs(e2 - 1.0) < 0.62), "white")
        if lids == "calm":
            H.put(m, dome & (e2 > 1.9), skin)
            H.put(m, dome & (e2 > 1.9) & (e2 < 2.8) & (c > 0.55), shade)
    if "stud" in worn:
        H.put(m, (np.abs(x + 3) < 1) & (ay > 8.6) & (ay < 10.6) & (np.abs(z - 65) < 1) , "th_copper")
    if "beads" in worn:                                        # a string of seeds across the brow
        line = vol(0.8) & ~vol(-0.2) & (np.abs(z - 71.4 + ay * 0.12) < 0.75) & (x > -2) & ~domes(0.3)
        H.put(m, line, "th_bark")
        H.put(m, line & (np.mod(np.floor(y + 40), 3) == 0), "th_copper")
        H.put(m, H.ball((6.6, 0, 73.2), 1.2), "th_copper")
    if "flower" in worn:
        c = (-1.5, 6.6, 77.0)
        for a in np.arange(5) * 2 * np.pi / 5:
            H.put(m, H.ball((c[0] + np.cos(a) * 2.3, c[1] + np.sin(a) * 2.3, c[2] + 0.4), (1.7, 1.7, 1.2)), "th_petal")
        H.put(m, H.ball((c[0], c[1], c[2] + 1.0), 1.2), "th_eye")
    if "goggles" in worn:                                      # pushed up between the eyes and the leaves
        H.put(m, vol(0.9) & (np.abs(z - 68.5) < 1.1) & (x < 2), "th_bark")
        H.put(m, H.both(-3.4, 1.6, .5, 5.2, 73.0, 77.2), "th_copper")
        H.put(m, H.both(-2.2, 0.6, 1.3, 4.4, 76.4, 78.0), "cyan_dim")
    if "headset" in worn:
        H.put(m, vol(1.3) & (np.abs(x + 3.6) < 1.1) & (z > 66), "gunmetal")
        H.put(m, H.both(-6, -1, 9, 11.4, 62, 68), "gunmetal2")
        H.put(m, H.both(-4.4, -2.6, 11, 12, 64, 66), "th_bloom")
        H.put(m, H.rod([(-2, 10.6, 62), (6, 9.6, 58.6), (10.4, 4, 58)], .8), "gunmetal")
        H.put(m, H.ball((10.6, 3.4, 58), 1.3), "dark")
    clear = ~domes(0.9)
    rim = (m.g != 0) & ~vol(1.0)                               # leaves come out over a hat's edge
    if "hardhat" in worn:
        hat = (((x + 2.2) / 9.8) ** 2 + (y / 9.6) ** 2 + ((z - 70) / 9.4) ** 2 < 1) & (z > 70.4) & clear
        H.put(m, hat, "opt_yellow")
        H.put(m, hat & (ay < 1.4) & (z > 77.6), "opt_yellow2")
        H.put(m, (((x + 1) / 12) ** 2 + (y / 10.6) ** 2 < 1) & (z > 70) & (z < 71.4) & clear & (x > 2), "opt_yellow2")
        H.put(m, H.box(6.4, 9.4, -2, 2, 72, 75.6), "gunmetal")
        H.put(m, H.box(9, 10, -1, 1, 73, 74.8), "lamp_white")
    if "helm" in worn:                                         # station security, cut round the eyes, open at the face
        g = vol(1.6) & clear & ~((x > 3) & (ay < 8.4) & (z < 69)) & (z > 60)
        H.put(m, g & ~rim, "white")
        H.put(m, g & ~rim & (z < 62), "teal")
        H.put(m, vol(2.1) & (ay < 1.6) & (z > 72) & clear, "teal")
        H.put(m, vol(2.0) & (x > 3) & (z > 69) & (z < 71) & (ay < 5) & clear, "gunmetal2")
        H.put(m, H.both(-5, -1, 10, 12, 63, 67), "gunmetal2")
    if "band" in worn:                                         # a guard's brow of bark
        g = vol(1.0) & (z > 67.6) & (z < 70.6) & clear
        H.put(m, g & (x > -9), "th_bark")
        H.put(m, g & (z > 69.7), "th_copper")
        H.put(m, H.ball((9, 0, 69.4), (1.4, 1.8, 2.2)), "th_lime2")
    if "wrap" in worn:
        g = vol(0.9) & (z > 67) & (z < 71.4) & clear & (x < 6.4)
        H.put(m, g, "fabric_oat")
        H.put(m, g & (np.abs(z - 69) < 0.7), "fabric_rust")
        H.put(m, H.box(-6, -2, 9, 12, 66, 70) | H.box(-8, -5, 9.6, 11.4, 61, 67), "fabric_oat")
    m.g[folk.collar() & (m.g == 0)] = folk.MASK
    return H.crop(m, body=True)


def hands(tone, pose):
    """Bare hands over the gloves a jacket or suit comes with (as the Oruun's)."""
    m = F.model()
    m.book = "thessil"
    f = F.figure(pose)
    for l in f.arms:
        put(m, l.band(9.9, 12.5, corner=pose not in F.FOLK_ARMS), TONES[tone][0])
    held = F.model()
    folk._held(held, pose)
    for l in f.arms:
        held.g[l.band(12.5, 26.1, g=1)] = folk.MASK
    m.g[held.g != 0] = folk.MASK
    return S.mask_body(m, pose)


MODELS = {"vx_chr_thessil_head_" + _k: (lambda k=_k: head(k)) for _k in HEADS}
for _t in TONES:
    for _p in O.SHOWN + folk.CHAT + folk.SERVE + ("type0", "type1") + folk.CHORES:
        MODELS["vx_chr_thessil_hands_%s_%s" % (_t, _p)] = lambda t=_t, p=_p: hands(t, p)
for _r in ROLES:
    for _p in O.BODY_POSES + O.GESTURES:
        MODELS["vx_chr_thessil_%s_%s" % (_r, _p)] = lambda r=_r, p=_p: body(r, p)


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
