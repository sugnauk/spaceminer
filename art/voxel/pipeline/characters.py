"""Beltbreaker v0.23 CHARACTERS: the customisable player's flight suit (the
body every other layer goes over: armour in suits.py, faces, hair and clothes
in heads.py and looks.py) and the on-foot enemies (bandits, rust clans, alien husks,
Concord guards), all drawn on the shared figure (figure.py).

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
import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M

# Leg poses, and the weapon-up arm poses with each leg pose so you can walk
# with your gun raised: "aim" (a pistol out in both hands), "rifle" (a long
# gun at the right shoulder, left hand on the handguard). The gun itself is
# its own layer (guns.py vx_chr_gun_*), drawn at the spot these hands make.
POSES = F.LEG_POSES
GUN_ARMS = ("aim", "rifle")
GUN_LEGS = ("", "walk0", "walk0h", "walk1", "walk1h")


def split_pose(pose):
    """A body pose as (arm pose, leg pose): "rifle_walk0" -> rifle, walk0."""
    a, _, l = pose.partition("_")
    return (a, l or "idle") if a in GUN_ARMS else (pose, pose)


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
    for l in fa.arms:
        F.put(m, l.band(9.9, 26.1), "orange")
        F.put(m, l.band(17, 18.2), "orange2")
        F.put(m, l.band(9.9, 13), "gunmetal2")
        F.put(m, l.band(12.5, 14.4, g=1), "wood_warm2")               # cuffed gloves
        F.put(m, l.band(24.8, 26.1), "gunmetal")
    return S._finish(m, "body")


# On-foot enemies: outfits from the same wardrobe as yours (suits.py), so
# they share its shapes. bandit: pirates in a coat and bandana; rust: the
# scrap clans; guard: Concord security; husk: the Vharr brood.
ENEMY = {
    "bandit": dict(cls=0, tier=1, main="war_red2", main2="wood_warm2", trim="brass", glow="lamp_red_dim", cloth="gunmetal2", coat="umbra_black",
                   chest="rig", wear=("tails", "cross"), pads=("plate", ""), legs="trousers", boots="cuff", sash="war_red"),
    "rust": dict(cls=1, tier=1, main="rust2", main2="gunmetal", trim="ochre", glow="green_glow_dim", cloth="olive2", coat="olive",
                 chest="ribs", wear=("belt2",), pads=("spike", "cap"), legs="plated", boots="cuff", sash="ochre2"),
    "husk": dict(cls=1, tier=3, main="red2", main2="red_dark", trim="ivory2", glow="red_glow", cloth="umbra_black", coat="red_dark",
                 chest="shell", wear=(), pads=("spike", "spike"), legs="plated", boots="claw", sash="red_dark"),
    "guard": dict(cls=1, tier=2, main="ivory", main2="steel2", trim="teal", glow="teal_glow_dim", cloth="gunmetal2", coat="teal2",
                  chest="plate", wear=("ring",), pads=("plate", "plate"), legs="plated", boots="tall", sash="teal2"),
}


def _enemy_head(m, kind):
    if kind == "bandit":                 # skin, a skull bandana, a cloth over the face
        S.shell(m, "fabric_oat2", jaw="gunmetal2", top=38)
        m.box(-5, -5, 35, 5, 5, 38, "war_red2", only_solid=True)
        S.rbox(m, -5, -5, 36, 5, 5, 40, "war_red2")
        m.box(-7, -1, 34, -5, 2, 37, "war_red2")
        m.box(-7, 0, 28, -6, 2, 35, "war_red")
        m.box(4, -4, 28, 6, 4, 32, "gunmetal2")
        S.sym(m, 4, 1, 33, 5, 3, 35, "white")
        S.sym(m, 4, 1, 33, 5, 2, 35, "dark")
        m.box(4, 1, 32, 6, 4, 36, "dark")                            # an eye patch
        m.box(5, -1, 36, 6, 1, 38, "ivory")
    elif kind == "rust":
        S.shell(m, "rust2", jaw="gunmetal2")
        m.box(4, -4, 31, 6, 4, 36, "gunmetal")
        S.sym(m, 5, 1, 32, 7, 4, 35, "gunmetal2")
        S.sym(m, 6, 1, 33, 7, 3, 34, "green_glow")
        m.box(5, -2, 28, 8, 2, 31, "steel2")
        for x in range(-5, 4, 2):
            m.box(x, -1, 38, x + 1, 1, 42, "ochre")
    elif kind == "husk":
        S.shell(m, "red_dark", jaw="red2")
        m.box(4, -4, 34, 6, 4, 38, "red2")
        S.sym(m, 5, 1, 33, 6, 4, 34, "red_glow")
        S.sym(m, 4, 2, 27, 7, 4, 30, "ivory2")
        for sg in (1, -1):
            S.seg(m, (0.0, 4.5 * sg, 37.0), (-3.0, 8.0 * sg, 41.0), 1.2, "ivory2")
            S.seg(m, (-3.0, 8.0 * sg, 41.0), (-6.0, 8.0 * sg, 44.0), 0.8, "ivory2")
    else:
        S.shell(m, "ivory", jaw="steel2")
        m.box(5, -4, 32, 6, 4, 36, "dark")
        m.box(5, -4, 34, 6, 4, 35, "teal_glow")
        m.box(5, -4, 36, 7, 4, 37, "teal")
        S.sym(m, -1, 5, 31, 2, 6, 35, "teal")


def enemy(kind, pose):
    """One model per pose: legs, torso, arms and head in one."""
    S.LOOSE[kind] = d = ENEMY[kind]
    ap, lp = split_pose(pose)
    m = S.legs(kind, lp)
    for part in (S.torso(kind), S.arms(kind, ap)):
        sel = (part.g != 0) & (part.g != S.MASK)
        m.g[sel] = part.g[sel]
    S.sash(m, F.figure("idle"), mat=d["sash"], mat2=d["sash"])
    m.g[m.g == M["orange"]] = M[d["trim"]]
    m.g[m.g == M["orange2"]] = M[d["trim"]]
    _enemy_head(m, kind)
    del S.LOOSE[kind]
    return m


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
    m = V.Model(112, 12, 46)
    L = I.KL.Lights()
    if style == "arch":
        for x0 in (-56, 50):
            m.box(x0, -2, 0, x0 + 6, 2, 40, "orange")
            m.box(x0 + 2, -2, 0, x0 + 4, -1, 38, "lamp_amber")
        m.box(-56, -2, 38, 56, 2, 46, "orange")
        m.box(-50, -2, 40, 50, -1, 44, "dark")
        m.box(-48, -2, 41, 48, -1, 43, "window")
    elif style == "awning":
        for x0 in (-54, 50):
            m.box(x0, -1, 0, x0 + 4, 1, 34, "gunmetal")
        for x in range(-56, 56, 8):
            m.box(x, -6, 34, x + 4, 6, 38, "orange")
            m.box(x + 4, -6, 34, x + 8, 6, 38, "white")
        m.box(-56, -6, 33, 56, -5, 34, "orange2")
        m.box(-40, 4, 38, 40, 5, 46, "dark")
        m.box(-38, 4, 40, 38, 5, 44, "orange")
    elif style == "neon":
        for x0 in (-56, 53):
            m.box(x0, -1, 0, x0 + 3, 1, 44, "dark")
            m.box(x0 + 1, -2, 2, x0 + 2, -1, 42, "orange")
        m.box(-56, -1, 40, 56, 1, 46, "dark")
        m.box(-52, -2, 41, 52, -1, 42, "orange")
        m.box(-52, -2, 44, 52, -1, 45, "orange")
        for x in range(-48, 48, 12):
            m.box(x, -2, 42, x + 6, -1, 44, "lamp_white")
    else:  # pillars
        for x0 in (-56, -20, 16, 50):
            m.box(x0, -2, 0, x0 + 6, 2, 38, "white")
            m.box(x0, -2, 30, x0 + 6, 2, 32, "orange")
        m.box(-56, -2, 38, 56, 2, 44, "white2")
        m.box(-50, -2, 39, 50, -1, 43, "orange")
    # lit sill line in the livery along the shop's edge
    m.box(-52, -1, 0, 52, 1, 1, "orange2")
    for x in (-40.5, 0.5, 40.5):
        L.add(m, x, -1.5, 45, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_mirror():
    """Wardrobe mirror: a tall framed glass with a lit top, 14 x 4 x 30."""
    m = V.Model(14, 4, 30)
    m.box(-7, -2, 0, 7, 2, 2, "gunmetal")
    m.box(-6, -1, 2, 6, 1, 30, "white")
    m.box(-5, -1, 3, 5, 0, 28, "glass")
    m.box(-5, -1, 28, 5, 0, 29, "lamp_white")
    return m


def build_loot_crate(rare=False):
    """Loot crate: a locked case with a glow strip; the rare one is gold."""
    m = V.Model(14, 10, 10)
    m.box(-7, -5, 0, 7, 5, 8, "gold2" if rare else "gunmetal")
    m.box(-7, -5, 8, 7, 5, 10, "gold" if rare else "steel2")
    m.box(-6, -5, 4, 6, -4, 5, "teal_glow" if rare else "cyan_dim")
    m.box(-1, -5, 5, 1, -4, 8, "lamp_amber")
    return m


def build_cover(kind):
    """Waist-high cover: a barricade or a stack of cargo cases."""
    if kind == "barricade":
        m = V.Model(24, 6, 14)
        m.box(-12, -3, 0, 12, 3, 12, "steel2")
        m.box(-12, -3, 12, 12, 3, 14, "hazard")
        K.hazard(m, K.rect_mask(m, -12, -3, 12, 3))
        return m
    m = V.Model(20, 14, 16)
    m.box(-10, -7, 0, 0, 7, 12, "olive2")
    m.box(0, -6, 0, 10, 6, 16, "gunmetal")
    m.box(1, -6, 6, 9, -5, 7, "lamp_amber")
    return m


def build_floor_shop():
    """A shop's floor tile, 16 x 16 x 1: carpet in the shop's sector colour
    (orange slot). v0.55: plain, with one soft seam on the west and south
    edges (one per joint when tiled) instead of a dark border and inlay on
    every tile, which tiled into a heavy grid."""
    m = V.Model(16, 16, 1)
    m.box(-8, -8, 0, 8, 8, 1, "orange")
    m.box(-8, -8, 0, -7, 8, 1, "orange2")
    m.box(-8, -8, 0, 8, -7, 1, "orange2")
    return m


MODELS = {}
MODELS["vx_int_floor_shop"] = build_floor_shop
for _p in POSES + tuple(a + ("_" + l if l else "") for a in GUN_ARMS for l in GUN_LEGS):
    MODELS["vx_chr_body_" + _p] = (lambda p=_p: body(p))
for _e in ENEMY:
    for _p in ("idle", "walk0", "walk0h", "walk1", "walk1h", "aim"):
        MODELS["vx_chr_%s_%s" % (_e, _p)] = (lambda e=_e, p=_p: enemy(e, p))
MODELS["vx_int_lift"] = build_lift
for _s in ("arch", "awning", "neon", "pillars"):
    MODELS["vx_int_shopfront_" + _s] = (lambda s=_s: build_shopfront(s))
MODELS["vx_int_mirror"] = build_mirror
MODELS["vx_int_loot_crate"] = lambda: build_loot_crate(False)
MODELS["vx_int_loot_crate_rare"] = lambda: build_loot_crate(True)
MODELS["vx_int_cover_barricade"] = lambda: build_cover("barricade")
MODELS["vx_int_cover_cases"] = lambda: build_cover("cases")


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
