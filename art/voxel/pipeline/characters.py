"""Beltbreaker v0.23 CHARACTERS: the customisable player's flight suit (the
body every other layer goes over: armour in suits.py, faces, hair and clothes
in heads.py and looks.py), drawn on the shared figure (figure.py), and a few interior
props. The on-foot enemies are in enemies.py.

Run from the repo root:
    python3 art/voxel/pipeline/characters.py [names...] [--fast]

Every layer shares the body's pivot (model centre, feet at z=0) and faces
+x like the other characters, so the game draws them at the same spot in
the same order. Anything painted "orange"/"orange2" takes the layer's
colour slot (voxel shader livery swap): suit colour on the body, skin tone
on the head, hair colour, helmet paint and clothes/armour colour.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import interior as I  # noqa: E402
import finer  # noqa: E402
import hall_bits as HB  # noqa: E402
import kit_station as K  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M

# Leg poses, and the weapon-up arm poses with each leg pose so you can walk
# with your gun raised: "aim" (a pistol out in both hands), "rifle" (a long
# gun at the right shoulder, left hand on the handguard), "lowp" and "low"
# (the same two with the muzzle down). The gun itself is
# its own layer (guns.py vx_chr_gun_*), drawn at the spot these hands make.
POSES = F.LEG_POSES + F.DOWN_POSES
GUN_ARMS = F.GUN_ARMS
GUN_LEGS = ("", "walk0", "walk0h", "walk1", "walk1h")


def split_pose(pose):
    """A body pose as (arm pose, leg pose): "rifle_walk0" -> rifle, walk0."""
    a, _, l = pose.partition("_")
    return (a, l or "idle") if a in GUN_ARMS + F.ACT_ARMS or l in F.ACT_LEGS else (pose, pose)


def body(pose):
    """The flight suit without a head: a fitted suit in your colour, crossed
    straps, a gold-buckled belt, gloves and tall cuffed boots."""
    ap, lp = split_pose(pose)
    m = F.model()
    f, fa = F.figure(lp), F.figure(ap)
    for l in f.legs:
        F.put(m, l.band(0, 14.5) & f.gap(), "gunmetal2")
        F.put(m, l.band(8, 14.5, w0=1.4) & f.gap(), "orange2")
    S.boots(m, f, "flat", "wood_warm2", "wood_warm")
    F.put(m, f.torso(13, 27), "orange")
    F.put(m, f.neck(), "gunmetal2")
    F.put(m, f.torso(16, 20), "orange2")
    F.put(m, f.torso(15, 27, x0=2, y0=-1, y1=1), "gunmetal2")       # the front seam
    F.put(m, f.torso(14, 16, g=1), "wood_warm2")
    dz = f.drop
    m.box(3, -1, 14 - dz, 4, 1, 16 - dz, "gold")
    if not f.sit:
        S.bandolier(m, f, 0)
    F.put(m, f.torso(26, 27, g=0), "gunmetal")
    sink = f.drop - fa.drop if lp == "sit" or lp in F.ACT_LEGS else 0   # arms posed for standing, on a seat or the floor
    for l in fa.arms:
        for q0, q1, g, mat in ((9.9, 26.1, 0, "orange"), (17, 18.2, 0, "orange2"), (9.9, 13, 0, "gunmetal2"),
                               (12.5, 14.4, 1, "wood_warm2"),         # cuffed gloves
                               (24.8, 26.1, 0, "gunmetal")):
            F.put(m, np.roll(l.band(q0, q1, g=g), -sink, axis=2), mat)
    return S._finish(m, "body")


def build_lift():
    """The hangar lift: an open glass shaft on a lit pad, a big header sign
    with an up/down chevron, cyan chase lights round the pad. 32 x 24 x 60."""
    m = V.Model(32, 24, 60)
    L = I.KL.Lights()
    m.box(-16, -12, 0, 16, 12, 2, "gunmetal")
    m.paint_top(K.rect_mask(m, -14, -10, 14, 10), "deck2")
    for x0 in (-16, 13):
        for y0 in (-12, 9):
            m.box(x0, y0, 2, x0 + 3, y0 + 3, 52, "white")
            m.box(x0 + 1, y0 + 1, 2, x0 + 2, y0 + 2, 50, "cyan_dim")
    m.box(-13, 11, 2, 13, 12, 50, "glass")              # back glass
    m.box(-16, -12, 50, 16, 12, 54, "white")            # header
    m.box(-15, -12, 54, 15, -11, 60, "dark")            # sign face (south)
    sign = [
        "......CC......",
        ".....CCCC.....",
        "....CC..CC....",
        "...CC....CC...",
        "..............",
        "...CC....CC...",
        "....CC..CC....",
        ".....CCCC.....",
        "......CC......",
    ]
    for r, row in enumerate(sign):
        for c, ch in enumerate(row):
            if ch == "C":
                i, j = K.idx(m, -7 + c + 0.5, -11.5)
                if 0 <= i < m.sx:
                    m.g[i, j, 59 - r // 2 * 1 - (r % 2)] = M["cyan"]
    # pad chase lights
    for k in range(12):
        a = k * np.pi * 2 / 12
        L.add(m, np.cos(a) * 13.0, np.sin(a) * 9.0, 2, "lamp_blue")
    m.box(-12, -9, 2, 12, 9, 3, "cyan_dim", only_empty=True)
    L.finish(m, beacon=False)
    return m


def build_shopfront(style):
    """Open shopfront, 112 wide x 12 deep: no walls, just a header sign
    band on two posts (or an arch / awning) painted in the shop's livery
    (orange slot), with a lit sill. Stands across a shop's street edge."""
    m = finer.Model(112, 12, 46)
    m.soft = False
    X, Y, Z = m._grid()
    if style == "arch":
        for x0 in (-56, 50):
            m.block(x0, -2, 0, x0 + 6, 2, 40, "orange", r=0.5)
            m.box(x0 + 1, -2, 1.5, x0 + 5, -1.5, 38, "orange2")
            m.box(x0 + 1.5, -2, 2, x0 + 4.5, -1.5, 37.5, "gunmetal2")
            m.box(x0 + 2, -2, 2.5, x0 + 4, -1.5, 37, "lamp_amber")
            for z in (13, 25):
                m.box(x0 + 1.5, -2, z, x0 + 4.5, -1.5, z + 0.5, "gunmetal2")
            m.block(x0, -2.5, 0, x0 + 6, 2.5, 1.5, "gunmetal2", r=0.5)
        for s in (-1, 1):                                    # braces that round the corner of the arch
            m.fill((Y > -1.5) & (Y < 1.5) & (Z < 38) & (Z > 30) & (s * X < 50) & (s * X > 42)
                   & (np.hypot(s * X - 42, Z - 30) > 8), "orange2")
        m.box(-56, -2, 38, 56, 2, 46, "orange")
        m.box(-56, -2.5, 38, 56, -2, 38.5, "orange2")
        m.box(-56, -2.5, 45.5, 56, -2, 46, "orange2")
        m.box(-50.5, -2.5, 39.5, 50.5, -2, 44.5, "steel2")
        m.box(-50, -2.5, 40, 50, -2, 44, "dark")
        m.box(-48, -2.5, 41, 48, -2, 43, "window")
        m.fill((np.abs(X) < 48) & (np.mod(X, 12) < 0.5) & (Y < -2) & (Y > -2.5) & (Z > 41) & (Z < 43), "window_dim")
    elif style == "awning":
        for x0 in (-54, 50):
            m.block(x0, -1, 0, x0 + 4, 1, 34, "gunmetal", r=0.5)
            m.block(x0 - 0.5, -1.5, 0, x0 + 4.5, 1.5, 1.5, "gunmetal2", r=0.5)
            m.box(x0 + 1.5, -1, 3, x0 + 2.5, -0.5, 30, "gunmetal2")
            m.bar((x0 + 2, -1, 27), (x0 + 2, -5, 33.5), 0.5, "steel2")
        top = 36 + (Y + 6) / 12 * 2                           # the cloth runs down to the street
        cloth = (Z < top) & (Z > top - 1.0)
        odd = np.mod(np.floor((X + 56) / 4), 2) == 0
        m.fill(cloth & odd, "orange")
        m.fill(cloth & ~odd, "white")
        m.fill(cloth & odd & (np.mod(X, 4) < 0.5), "orange2")
        m.fill(cloth & ~odd & (np.mod(X, 4) < 0.5), "white2")
        hem = (Y > -6) & (Y < -5.5) & (Z < 36.5) & (Z > 32.6 + 2.2 * np.abs(np.mod(X / 4, 1) - 0.5) * 1.4)
        m.fill(hem & odd, "orange2")
        m.fill(hem & ~odd, "white2")
        m.box(-56, 5, 33, 56, 6, 37, "gunmetal")
        m.box(-40, 4, 38, 40, 5, 46, "steel2")
        m.box(-39.5, 4, 38.5, 39.5, 4.5, 45.5, "dark")
        m.box(-38, 4, 40, 38, 4.5, 44, "orange")
        m.box(-38, 4, 40, 38, 4.5, 40.5, "orange2")
    elif style == "neon":
        for x0 in (-56, 53):
            m.box(x0, -1, 0, x0 + 3, 1, 44, "dark")
            m.box(x0 - 0.0, -1.5, 0, x0 + 3, 1, 1.5, "gunmetal2")
            m.box(x0 + 1, -1.5, 2, x0 + 2, -1, 42, "orange")
            for z in (8, 20, 32):
                m.box(x0 + 0.5, -1.5, z, x0 + 2.5, -1, z + 0.5, "steel2")      # clips on the tube
        m.box(-56, -1, 40, 56, 1, 46, "dark")
        m.box(-56, -1.5, 39.5, 56, 1, 40, "gunmetal2")
        m.box(-56, -1.5, 45.5, 56, 1, 46, "gunmetal2")
        for z in (41, 44):
            m.box(-52, -2, z, 52, -1.5, z + 1, "orange")
            m.fill((np.abs(X) < 52) & (np.mod(X, 13) < 0.5) & (Y < -1) & (Y > -2) & (Z > z) & (Z < z + 1), "steel2")
        for x in range(-48, 48, 12):
            m.box(x, -2, 42.5, x + 6, -1.5, 43.5, "lamp_white")
            m.box(x - 0.5, -1.5, 42, x + 6.5, -1, 44, "gunmetal")
    else:  # pillars
        for x0 in (-56, -20, 16, 50):
            m.block(x0, -2, 0, x0 + 6, 2, 38, "white", r=1)
            for x in (1.5, 2.75, 4):                         # fluting
                m.box(x0 + x, -2, 4, x0 + x + 0.5, -1.5, 28, "white2")
            m.block(x0, -2.5, 0, x0 + 6, 2.5, 2, "white2", r=0.5)
            m.block(x0, -2.5, 30, x0 + 6, 2, 32, "orange", r=0.5)
            m.box(x0, -2.5, 29.5, x0 + 6, -2, 30, "orange2")
            m.block(x0, -2.5, 36, x0 + 6, 2.5, 38, "white2", r=0.5)
        m.box(-56, -2, 38, 56, 2, 44, "white2")
        m.box(-56, -2.5, 43.5, 56, 2.5, 44.5, "white")
        m.box(-56, -2.5, 38, 56, 2, 38.5, "white")
        m.box(-50, -2.5, 39, 50, -2, 43, "orange")
        m.box(-49, -2.5, 39.5, 49, -2, 40, "orange2")
    # lit sill line in the livery along the shop's edge
    m.box(-52, -1, 0, 52, 1, 0.5, "gunmetal2")
    m.box(-52, -1, 0.5, 52, 1, 1, "orange2")
    for x in (-40.5, 0.5, 40.5):                             # its three down lights
        z = {"arch": 38, "awning": 33, "neon": 39.5}.get(style, 38)
        m.box(x - 1, -1, z - 1, x + 1, 1, z, "gunmetal2")
        m.box(x - 0.5, -0.5, z - 1.5, x + 0.5, 0.5, z - 1, "lamp_amber")
        m.anchor("lights", x, -1.5)
    return m


def build_mirror():
    """Wardrobe mirror: a tall framed glass with a lit top, 14 x 4 x 30."""
    m = finer.Model(14, 4, 30)
    m.block(-7, -2, 0, 7, 2, 1.5, "gunmetal", r=0.5)
    m.box(-6, -1.5, 1.5, 6, 1.5, 2, "gunmetal2")
    m.box(-6, -1, 2, 6, 1, 30, "white")
    m.box(-5.5, -1, 2.5, 5.5, -0.5, 29.5, "white2")
    m.box(-5, -1, 3, 5, -0.5, 28, 0)
    m.box(-5, -0.5, 3, 5, 0, 28, "glass")
    X, Y, Z = m._grid()
    for a, w in ((2, 1.5), (4.5, 0.5)):                      # two streaks of light across it
        m.fill((np.abs(X) < 4.5) & (Y > -0.5) & (Y < 0) & (Z > 4) & (Z < 27) & (np.abs(Z - 14 - X * 1.4 - a * 2) < w), "solar_line", only_solid=True)
    m.box(-5, -1, 28, 5, -0.5, 29, "lamp_white")
    for s in (-6.5, 6):                                      # hinges
        m.box(s, -0.5, 12, s + 0.5, 0.5, 15, "steel2")
    return m


def build_floor_shop():
    """A shop's floor tile, 16 x 16 x 1: carpet in the shop's sector colour
    (orange slot), plain, one fine seam on the west and south edges (one per
    joint when tiled) and a stitch here and there along it."""
    m = HB.tile(16, 16, 1)
    m.box(-8, -8, 0, 8, 8, 1, "orange")
    m.box(-8, -8, 0, -7.5, 8, 1, "orange2")
    m.box(-8, -8, 0, 8, -7.5, 1, "orange2")
    for k in range(-6, 8, 4):
        m.box(-7, k, 0, -6.5, k + 1, 1, "orange2")
        m.box(k, -7, 0, k + 1, -6.5, 1, "orange2")
    return m


MODELS = {}
MODELS["vx_int_floor_shop"] = build_floor_shop
for _p in POSES + tuple(a + ("_" + l if l else "") for a in GUN_ARMS for l in GUN_LEGS):
    MODELS["vx_chr_body_" + _p] = (lambda p=_p: body(p))
MODELS["vx_int_lift"] = build_lift
for _s in ("arch", "awning", "neon", "pillars"):
    MODELS["vx_int_shopfront_" + _s] = (lambda s=_s: build_shopfront(s))
MODELS["vx_int_mirror"] = build_mirror


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", *finer.save(m, n, fast))


if __name__ == "__main__":
    main()
