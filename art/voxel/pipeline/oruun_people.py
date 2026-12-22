"""Galaxy at Large: THE ORUUN, a peaceful people who live among humans. Tall
and calm, purple and gold, with a three-part crest swept back from a long
skull and four golden eyes.

Run from the repo root:
    python3 art/voxel/pipeline/oruun_people.py [names...] [--fast]

A person is two models, drawn like everyone else (station_crowd.gd):
  vx_chr_oruun_<role>_<pose>   the clothed body, figure.py's body in fine
                               voxels (0.5); poses BODY_POSES
  vx_chr_oruun_head_<key>      head and crest at the heads' resolution
                               (0.25, heads.py), cropped with a "base"

Roles: singer (elder or envoy, layered robes), kin (townsfolk, one long
robe), tuner (engineer or shopkeeper, tools and apron), warden (pilot or
escort, light armour). Any head fits any body.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import heads as H  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
X, Y, Z = F.X, F.Y, F.Z
AY = np.abs(Y)
BODY_POSES = ("idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "aim")
ROLES = ("singer", "kin", "tuner", "warden")
# key: skin, its shade, crest tips, crest shape
HEADS = {
    "elder": ("oru_lilac", "oru_lilac2", "oru_pale", 0),
    "tuner": ("oru_plum", "oru_plum2", "oru_orchid", 1),
    "warden": ("oru_lilac2", "oru_plum", "gold", 2),
    "dusk": ("oru_plum", "oru_plum2", "gold", 0),
    "orchid": ("oru_lilac2", "oru_plum", "oru_orchid", 2),
    "pale": ("oru_lilac", "oru_lilac2", "oru_orchid", 1),
}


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
    elif role == "kin":
        boots("oru_plum3", "dark")
        robe(m, f, 2, 26, "oru_plum", "oru_plum2", "gold", 0.13)
        put(m, T(17, 20, 2), "oru_orchid")                    # a sash, and its tail
        put(m, (X > 4) & (X < 8) & (Y > 1) & (Y < 4) & (Z > 8 + dz) & (Z < 18 + dz) & (m.g != 0), "oru_orchid")
        arms("oru_plum", "gold", "oru_lilac2", 13)
        put(m, T(25, 28, 1), "oru_pale")
        put(m, T(21, 25, 1, x0=0, y0=-1.0, y1=1.0), "gold")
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
        if pose != "aim":
            limbs(m, f.arms, 23, 27, "oru_plum2", 2)
            limbs(m, f.arms, 23, 24, "gold", 2)
    return m


# ------------------------------------------------------------------- heads


def head(key):
    skin, shade, tip, crest = HEADS[key]
    m = H.model()
    hx, hy, hz = H.X, H.Y, H.Z
    ay = H.AY
    k = np.clip((hz - 54) / 14, 0, 1)
    hw = 3.2 + 5.0 * np.sin(k * np.pi / 2)
    hw = np.where(hz > 70, 8.2 * np.sqrt(np.clip(1 - ((hz - 70) / 9) ** 2, 0, 1)), hw)
    s = (np.abs((hx + .5) / (hw * 1.02 + .01)) ** 2.5 + np.abs(hy / (hw + .01)) ** 2.5 < 1) & (hz > 54) & (hz < 79)
    H.put(m, (np.hypot(hx + 1, hy) < 3.4) & (hz > 53) & (hz < 60), shade)
    mid = ([(-1, 0, 73), (-9, 0, 81), (-19, 0, 86), (-26, 0, 85)],
           [(-1, 0, 74), (-7, 0, 86), (-11, 0, 97)],
           [(-1, 0, 73), (-9, 0, 83), (-19, 0, 91), (-28, 0, 93)])[crest]
    side = ([(0, 5, 72), (-9, 8, 77), (-18, 10, 78)],
            [(0, 5, 72), (-6, 9, 82), (-8, 11, 90)],
            [(0, 6, 71), (-10, 10, 74), (-20, 14, 75)])[crest]
    for path, r in ((mid, 6.6), (side, 4.2), ([(x, -y, z) for x, y, z in side], 4.2)):
        c = H.rod(path, r, 2.0 if r > 5 else 1.4)
        H.put(m, c, skin)
        e = path[-1]
        d = np.sqrt((hx - e[0]) ** 2 + (hy - e[1]) ** 2 + (hz - e[2]) ** 2)
        H.put(m, c & (d < 9), tip)
        H.put(m, c & ((np.abs(d - 11) < 1) | (np.abs(d - 15) < 0.8)), shade)
    H.put(m, s, skin)
    fr = s & ~np.roll(s, -1, 0) & (hx > 0)
    H.put(m, fr & (hz < 60) & (ay > 1.5), shade)

    def eye(a, b):
        return fr & (((ay - 4.3) / a) ** 2 + ((hz - 65.8 + (ay - 4.3) * .3) / b) ** 2 < 1)

    H.put(m, eye(3.6, 3.1), "oru_plum3")
    H.put(m, eye(2.9, 2.2) & (hz < 67.6), "oru_glow")
    H.put(m, eye(1.4, 1.2), "fire_white")
    H.put(m, fr & (ay > 1.6) & (ay < 4) & (hz > 71.5) & (hz < 73.6), "oru_glow")          # the second pair
    H.put(m, fr & (ay < .9) & (hz > 69) & (hz < 78), tip)
    H.put(m, fr & (ay < 2.6) & (hz > 57.5) & (hz < 58.6), "oru_plum3")
    H.put(m, fr & (ay > 5) & (ay < 7) & (hz > 60) & (hz < 61.5), tip)
    return H.crop(m)


MODELS = {"vx_chr_oruun_head_" + _k: (lambda k=_k: head(k)) for _k in HEADS}
for _r in ROLES:
    for _p in BODY_POSES:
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
