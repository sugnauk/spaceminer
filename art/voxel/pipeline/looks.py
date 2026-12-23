"""Galaxy at Large: LOOKS kit, the clothes and trousers the character
creator (godot/src/stations/creator.gd) puts on you. Faces, hair and hats
are in faces.py.

Run from the repo root:
    python3 art/voxel/pipeline/looks.py [names...] [--fast]

Layers on the body, like suits.py: same pivot (feet at z = 0, facing +x),
built at twice the body's voxel resolution (manifest "fine": 0.5).
"orange" / "orange2" is the clothes colour slot and its shade.

MASK: a layer drawn over the body also carries the part of the body it
wraps as an invisible stand-in (material id 239; the voxel shader stops a
ray there and draws nothing). So a hood behind you is
hidden by your face when you face the camera, whichever way you turn.

vx_chr_torso_<key>       CLOTHES over the torso
vx_chr_arms_<key>_<pose> the sleeves that go with them (every arm pose)
vx_chr_legs_<key>_<pose> TROUSERS
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402
from figure import X, Y, Z, figure  # noqa: E402

M = V.M
MASK = 239                       # kept in step with voxel.gdshader MASK
SX, SY, SZ = S.SX, S.SY, S.SZ
sym, seg, rbox = S.sym, S.seg, S.rbox

LONG_COATS = ("coat", "blazer", "officer", "silks")   # their tails are a model of their own (S.hanging)
CLOTHES = ("jacket", "coat", "hoodie", "bomber", "puffer", "flannel", "overalls", "blazer", "racer", "poncho",
           "docker", "officer", "patched", "weave", "silks")          # the last five: sold in one region each (shop_items.gd)
TROUSERS = ("jeans", "cargos", "track", "slacks")


def _model():
    return S._model()


# ------------------------------------------------------------------ masks


def _skull(m, mat):
    """The head's bare volume (faces.py draws the real one, finer)."""
    rbox(m, -4, -4, 32, 4, 4, 38, mat)
    m.box(-4, -4, 29, 4, 4, 32, mat)
    m.box(-3, -3, 28, 4, 3, 29, mat)
    m.box(-2, -2, 26, 2, 2, 28, mat)                                # neck


def _mask(m, head=True, torso=False):
    """Fill the empty cells the body takes up with the invisible stand-in."""
    t = _model()
    if head:
        _skull(t, "orange")
    if torso:
        F.put(t, figure("idle").torso(13, 27), "orange")
    m.g[(t.g != 0) & (m.g == 0)] = MASK
    return m


# ---------------------------------------------------------------- clothes
# Clothes are drawn on the shared figure (figure.py), one voxel over the
# body, in the same wardrobe as the armour (suits.py): belts, sashes,
# bandoliers, coat tails, collars. SLEEVE says what the arms wear with each.

# key: (sleeve, cuff, cuff length in voxels, epaulettes, glove)
SLEEVE = {
    "jacket": ("orange", "orange2", 2, False, "gunmetal2"),
    "coat": ("orange", "gold", 4, True, "wood_warm2"),
    "hoodie": ("orange", "orange2", 2, False, "gunmetal2"),
    "bomber": ("orange", "gunmetal2", 2, False, "gunmetal2"),
    "flannel": ("ivory", "orange", 5, False, "wood_warm2"),
    "overalls": ("ivory2", "wood_warm2", 4, False, "wood_warm2"),
    "puffer": ("ivory2", "wood_warm2", 4, False, "gunmetal2"),
    "racer": ("orange", "white", 2, False, "gunmetal2"),
    "poncho": ("orange2", "wood_warm2", 4, False, "wood_warm2"),
    "blazer": ("orange", "gold", 3, True, "white"),
    "docker": ("orange", "orange2", 3, False, "wood_warm"),
    "officer": ("orange", "white", 4, True, "white"),
    "patched": ("wood_warm", "fabric_oat", 3, False, "wood_warm"),
    "weave": ("orange", "umbra_black2", 2, False, "umbra_black2"),
    "silks": ("orange", "ivory", 3, True, "gunmetal2"),
}


# what sits on the shoulders (suits.py _pad): (left, right, main, trim)
SHOULDER = {
    "jacket": ("spike", "", "gunmetal", "steel"),
    "coat": ("gold", "gold", "orange", "gold"),
    "blazer": ("gold", "gold", "orange", "gold"),
    "hoodie": ("plate", "", "wood_warm2", "brass"),
    "bomber": ("fur", "fur", "orange", "gold"),
    "flannel": ("", "cap", "wood_warm2", "brass"),
    "overalls": ("plate", "", "gunmetal", "brass"),
    "racer": ("cap", "cap", "orange", "white"),
    "officer": ("gold", "gold", "corv_navy", "gold"),
    "patched": ("fur", "plate", "gunmetal", "rust"),
}


def _front(m, f, z0, z1, w, shirt, w1=None):
    """An open front showing the shirt, wider at the top (w1) than below."""
    w1 = w if w1 is None else w1
    half = w + (w1 - w) * np.clip((Z - z0) / max(z1 - z0, 1), 0, 1)
    F.put(m, f.torso(z0, z1, g=3, x0=2.9) & (np.abs(Y) < half) & (X > 3), 0)
    F.put(m, f.torso(z0, z1, x0=0) & (np.abs(Y) < half), shirt)


def clothes(k):
    f = figure("idle")
    m = _model()
    body = f.torso(13, 27)
    F.put(m, body, "orange")
    F.put(m, f.neck(), "ivory2")
    if k not in ("poncho",):
        F.put(m, f.torso(14, 27, g=1), "orange")
        F.put(m, f.torso(14, 15, g=1), "orange2")
    if k == "jacket":                 # raider: cropped leather, wide lapels, a bandolier
        F.put(m, f.torso(13, 17, g=1), 0)
        F.put(m, f.torso(13, 17), "ivory2")
        _front(m, f, 15, 28, 1.6, "ivory", 3)
        sym(m, 4, 3, 21, 5.9, 4, 27, "orange2")
        sym(m, 4, 2, 18, 5.9, 3, 22, "orange2")
        F.put(m, f.torso(17, 18, g=1), "orange2", only_solid=True)
        S.collar(m, "orange2", "orange2", z1=30)
        F.put(m, (m.g == M["orange2"]) & (Z > 29) & (np.floor(X + Y) % 2 == 0), "steel")          # studs
        S.bandolier(m, f, 1)
        S.belt(m, f)
    elif k == "coat":                 # captain: gold-edged greatcoat, sash, high collar
        _front(m, f, 14, 28, 1.6, "ivory", 2.6)
        F.put(m, (np.abs(np.abs(Y) - 2.5) < 0.6) & (X > 4) & (Z > 17) & (Z < 27), "gold", only_solid=True)
        for z in (18, 21, 24):
            sym(m, 5, 3, z, 5.9, 5, z + 1, "gold")
        m.box(3, -1, 23, 5, 1, 27, "white")                         # cravat
        m.box(4, -1, 22, 5, 1, 23, "white")
        S.tails(m, "orange", "gold", z0=4)
        S.belt(m, f, pouches=False)
        S.bandolier(m, f, 1, mat="wood_warm2", shot="gold")          # a sword belt, across the chest
        S.collar(m, "orange", "gold", z1=32)
        F.put(m, (Z > 31) & (Z < 32), "gold", only_solid=True)
    elif k == "hoodie":               # smuggler: hood down, pouch, one strap
        F.put(m, f.torso(16, 19, g=2, gy=1, x0=0, y0=-4, y1=4), "orange2")
        a, b = np.abs(X + 1) - 5, np.abs(Y) - 5
        s = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & (Z > 26) & (Z < 30 - (X > 0) * 1.5)
        F.put(m, s & ((a > -2) | (b > -2) | (Z < 27)), "orange")
        F.put(m, s & (Z > 28) & (X < 3), "orange2")
        rbox(m, -8, -4, 23, -4, 4, 29, "orange")                    # the hood behind
        sym(m, 5, 1, 22, 5.9, 2, 26, "ivory")
        m.box(-7, -3, 27, -4, 3, 29, "gunmetal2", only_solid=True)  # its dark lining
        S.sash(m, f, mat="wood_warm2", mat2="wood_warm")
        S.bandolier(m, f, 1, shot="wood_warm2")
        F.put(m, f.torso(14, 15, g=1), "orange2", only_solid=True)
        m.box(4, -5, 16, 6.9, -3, 19, "gunmetal")                   # a data slate on the belt
        m.box(6, -5, 17, 6.9, -3, 18, "cyan_dim")
    elif k == "bomber":               # void-runner: fleece collar, a skull on the back
        F.put(m, f.torso(14, 16, g=1), "gunmetal2")
        F.put(m, f.torso(16, 27, g=1, x0=4, y0=-1, y1=1), "gunmetal2")
        F.put(m, f.torso(16, 27, g=1, x0=4, y0=-1, y1=0), "gold2")
        sym(m, 4, 3, 22, 5.9, 5, 24, "orange2")
        m.box(4, 3, 23, 5.9, 5, 25, "gold")                         # squadron patch
        S.collar(m, "fabric_oat", "fabric_oat2", z1=30)
        F.put(m, (m.g == M["fabric_oat"]) & (np.floor(X + 2 * Y + Z) % 3 == 0), "fabric_oat2")
        F.emblem(m, 25, "ivory", face="back")
    elif k == "puffer":               # corsair's quilted vest over a loose shirt
        for z in range(15, 27, 3):
            F.put(m, f.torso(z, z + 1, g=1), "orange2")
        _front(m, f, 16, 28, 1, "ivory2", 2.4)
        F.put(m, (np.abs(np.abs(Y) - 2.5) < 0.6) & (X > 4) & (Z > 16) & (Z < 27), "wood_warm2", only_solid=True)
        S.belt(m, f)
        S.bandolier(m, f, 1, flip=-1)
        F.emblem(m, 25, "ivory", face="back")
    elif k == "flannel":              # deckhand: a striped jersey under an open shirt
        _front(m, f, 14, 28, 2.4, "ivory", 3.4)
        st = f.torso(14, 27, x0=0) & (np.floor(Z) % 2 == 0) & (np.abs(Y) < 4)
        F.put(m, st & (m.g == M["ivory"]), "corv_navy")
        S.scarf(m, "war_red2", "war_red2")
        m.box(-7, 1, 17, -5, 4, 26, 0)
        S.belt(m, f, pouches=False)
        S.sash(m, f, mat="orange", mat2="orange2")
    elif k == "overalls":             # gunner: a leather apron and tool belt
        F.put(m, f.torso(13, 27, g=1), "ivory2")
        F.put(m, f.torso(13, 18, g=1), "orange")
        F.put(m, f.torso(16, 24, g=1, x0=2, y0=-4, y1=4), "orange")
        F.put(m, f.torso(16, 22, g=1, x1=-2, y0=-3, y1=3), "orange")
        F.put(m, f.torso(22, 27, g=1) & (np.abs(np.abs(Y) - 3) < 1), "wood_warm2")
        sym(m, 4, 2, 22, 5.9, 4, 23.9, "gold2")
        m.box(4, -2, 19, 5.9, 2, 21, "orange2")
        m.box(5, 0, 19, 6.9, 1, 24, "steel")                        # a spanner in the bib
        S.belt(m, f)
    elif k == "blazer":               # senate frock: gold frogging, cravat, short tails
        _front(m, f, 20, 28, 1.6, "white", 2.6)
        for z in (17, 19, 21):
            m.box(5, -3, z, 5.9, 3, z + 1, "gold") if z < 20 else sym(m, 4, 2, z, 5.9, 4, z + 1, "gold")
        m.box(3, -1, 22, 5, 1, 27, "white")
        S.tails(m, "orange", "orange2", z0=9)
        S.collar(m, "orange2", "gold", z1=30)
        S.belt(m, f, pouches=False)
    elif k == "racer":                # circuit top: chest bands, a number on the back
        F.put(m, f.torso(20, 24, g=1), "white", only_solid=True)
        F.put(m, f.torso(21, 23, g=1), "dark", only_solid=True)
        F.put(m, f.torso(15, 27, g=1, x0=4, y0=-1, y1=1), "gunmetal")
        for side in (1, -1):                                         # cooling hoses from collar to hip
            seg(m, (5.0, side * 2.4, 27), (5.6, side * 3.6, 22), 0.7, "gunmetal")
            seg(m, (5.6, side * 3.6, 22), (4.6, side * 5.0, 16), 0.7, "gunmetal")
        m.box(5, -1, 23, 6.9, 1, 25, "steel")
        m.box(6, 0, 24, 6.9, 1, 25, "cyan_dim")
        a, b = np.abs(X) - 4, np.abs(Y) - 5
        F.put(m, (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & (Z > 26) & (Z < 28), "white")
        F.emblem(m, 25, "ivory", face="back")
        S.belt(m, f, mat="gunmetal2", buckle="steel", pouches=False)
    elif k == "poncho":               # drifter: a striped blanket off the shoulders
        for z in range(11, 27):
            t = (26 - z) / 15.0
            hx, hy = 4.8 + 2.6 * t, 8.6 + 2.0 * min(1.0, t * 2.4)
            zb = 11 + np.maximum(0, np.abs(Y) - 3) * 0.8
            r = (np.abs(X) / hx) ** 3 + (np.abs(Y) / hy) ** 3
            band = "ivory2" if z in (15, 16) else ("orange2" if z in (13, 18) else "orange")
            F.put(m, (r < 1) & (Z > z) & (Z < z + 1) & (Z > zb), band)
        F.put(m, (np.abs(X) < 3) & (np.abs(Y) < 5) & (Z < 14), 0)
        hem = (m.g != 0) & (Z < 13.5) & (np.abs(Y) > 0)
        F.put(m, hem & ~np.roll(m.g != 0, 1, 2) & (np.floor(X + Y) % 2 == 0), "ivory2")          # tassels
        S.scarf(m, "orange2", "orange")
        S.bandolier(m, f, 2)
        F.emblem(m, 24, "ivory", face="back")
        F.put(m, (np.abs(Y - 4) < 1) & (np.abs(Z - 26) < 1) & (X > 3) & (X < 6.9), "gold")       # clasp
    elif k == "docker":               # Frontier: a canvas work jacket, bright bands, a cord collar
        _front(m, f, 14, 28, 1.2, "ivory", 2.6)
        F.put(m, f.torso(17, 20, g=1) & (np.abs(Y) > 1.2), "hazard", only_solid=True)
        F.put(m, f.torso(18, 19, g=1) & (np.abs(Y) > 1.2), "white", only_solid=True)
        F.put(m, f.torso(20, 27, g=1, x1=-3) & (np.abs(np.abs(Y) - 3) < 1), "hazard", only_solid=True)
        sym(m, 4, 2, 21, 5.9, 5, 24, "orange2")                      # chest pockets, buttoned flaps
        sym(m, 5, 2, 23, 5.9, 5, 24, "orange")
        sym(m, 5, 3, 23, 5.9, 4, 23.9, "brass")
        m.box(5, 2, 24, 6.9, 3, 26, "steel")                        # a pen torch in one
        m.box(5, 2, 25, 6.9, 3, 26, "window")
        S.collar(m, "fabric_oat", "fabric_oat2", z1=30)
        S.belt(m, f, mat="wood_warm2", buckle="steel")
        m.box(-2, 6, 9, 1, 7.9, 14, "wood_warm")                    # work gloves tucked in the belt
        m.box(-2, 6, 9, -1, 7.9, 11, 0)
        m.box(0, -7.9, 9, 1, -6, 15, "steel")                       # and a wrench on the other hip
        m.box(-1, -7.9, 13, 2, -6, 15, "steel2")
    elif k == "officer":              # Concord: a pressed coat, white breast panel, two rows of buttons
        F.put(m, f.torso(14, 27, g=1, x0=3, y0=-4, y1=4), "white")
        F.put(m, f.torso(14, 27, g=1, x0=3) & (np.abs(np.abs(Y) - 4.5) < 0.6), "gold", only_solid=True)
        for z in (17, 20, 23):
            sym(m, 5, 2, z, 5.9, 3, z + 0.9, "gold")
        F.put(m, f.torso(24, 27, g=1, x0=3) & (np.abs(Y) < 1), "corv_navy", only_solid=True)          # tie
        S.tails(m, "orange", "gold", z0=6)
        S.belt(m, f, mat="white", buckle="gold", pouches=False)
        S.collar(m, "orange", "corv_navy", z1=30)
        F.put(m, (Z > 28) & (Z < 29) & (np.abs(X) < 5.5) & (np.abs(Y) > 5), "gold", only_solid=True)
        for i, c in enumerate(("blue", "teal", "gold2")):            # ribbons over a medal
            m.box(5, 5 - i, 23, 5.9, 6 - i, 24, c)
        seg(m, (5.4, -5.5, 26), (6.0, -3.5, 21.5), 0.7, "gold")       # the cord from the right shoulder
        seg(m, (6.0, -3.5, 21.5), (5.4, -5.8, 20), 0.7, "gold")
        F.put(m, f.torso(17, 26, g=1, x1=-3) & (np.abs(Y) < 0.6), "gold", only_solid=True)
    elif k == "patched":              # Rustbanner: hides and hull scrap sewn into one coat, a clan scarf
        F.put(m, f.torso(13, 27, g=1), "wood_warm")
        _front(m, f, 15, 28, 1.2, "ivory2", 2.6)
        t = f.torso(14, 27, g=1)
        for x0, y0, y1, z0, z1, c in ((2, 2, 7, 15, 19, "ochre"), (2, -7, -2, 20, 24, "fabric_oat"), (2, 3, 7, 21, 24, "olive"), (2, -7, -3, 15, 18, "gunmetal"),
                                      (-9, -5, 0, 20, 26, "ochre"), (-9, 0, 5, 17, 22, "olive"), (-9, -6, -2, 14, 18, "fabric_oat2"), (-9, 1, 6, 23, 26, "gunmetal")):
            q = t & ((X > x0) if x0 > 0 else (X < -2)) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1) & (np.abs(Y) > (1.6 if x0 > 0 else 0))
            F.put(m, q, c, only_solid=True)
            e = q & ((Y < y0 + 1) | (Y > y1 - 1) | (Z < z0 + 1) | (Z > z1 - 1)) & (np.floor(Y + Z) % 2 == 0)
            F.put(m, e, "ivory2" if c != "gunmetal" else "brass", only_solid=True)                    # stitches, or rivets
        S.belt(m, f, mat="gunmetal2", buckle="brass")
        S.scarf(m, "orange", "orange2")
        rbox(m, 2, -4, 22, 6.9, 0, 28, "orange")                    # its front end, tucked in
        m.box(5, -3, 19, 6.9, -1, 23, "orange")
        m.box(5, -3, 20, 6.9, -1, 21, "orange2")
    elif k == "weave":                # Vharr: strips of resin cloth wound round you, amber where they cross
        F.put(m, f.torso(13, 27, g=1), "orange")
        q = Z + Y * np.where(X > 0, 0.55, -0.55)
        t = f.torso(13, 27, g=1)
        F.put(m, t & (np.floor(q) % 4 == 0), "orange2", only_solid=True)
        F.put(m, t & (np.floor(q) % 4 == 0) & (np.floor(Y * 1.0 + Z) % 5 == 0), "lamp_amber", only_solid=True)
        for z in (15, 18, 21):                                       # a ribbed shell plate down the breast
            F.put(m, f.torso(z, z + 2.5, g=2, x0=3, y0=-2.6 - (z - 15) * 0.25, y1=2.6 + (z - 15) * 0.25, gy=1), "oru_plum2")
            F.put(m, f.torso(z, z + 1, g=2, x0=3, y0=-2.6 - (z - 15) * 0.25, y1=2.6 + (z - 15) * 0.25, gy=1), "umbra_black")
        m.box(6, -1, 22, 6.9, 1, 24, "lamp_amber")
        rbox(m, -6, -6, 26, 4, 6, 29, "umbra_black2")               # loose turns at the neck
        F.put(m, (np.abs(X + 1) < 5) & (np.abs(Y) < 6) & (Z > 27) & (Z < 28) & (m.g != 0), "orange2")
        F.put(m, (np.abs(X) < 3) & (np.abs(Y) < 3) & (Z > 27) & (Z < 30), 0)
        S.belt(m, f, mat="umbra_black2", buckle="lamp_amber", pouches=False)
        for y, z in ((3.5, 8), (5, 10), (-4.5, 9)):                  # ends hanging from the belt
            m.box(3, y - 1, z, 4.9, y + 1, 15, "orange2" if y > 4 else "fabric_oat2")
            m.box(3, y - 1, z, 4.9, y + 1, z + 1, "umbra_black2")
    elif k == "silks":                # free ports: a merchant's robe, crossed and edged in gold
        t = f.torso(13, 27, g=1)
        cross = 21.5 + Y * 1.3                                       # the left side laps over the right
        F.put(m, t & (X > 3) & (np.abs(Z - cross) < 1.6) & (Z > 17), "ivory", only_solid=True)
        F.put(m, t & (X > 3) & (np.abs(Z - cross + 1.9) < 0.7) & (Z > 17), "gold", only_solid=True)
        F.put(m, t & (X > 3) & (Z > 27.5 - np.abs(Y - 0.5) * 0) , "ivory", only_solid=True)
        F.put(m, t & (np.floor(Y) % 4 == 1) & (np.floor(Z) % 4 == 2) & ((X < 0) | (Z < cross - 3) | (Z > cross + 2)), "gold", only_solid=True)
        S.tails(m, "orange", "gold", z0=3, split=0.6)
        hem = (m.g == M["orange"]) & (Z < 13)
        F.put(m, hem & (np.floor(Y + X) % 4 == 1) & (np.floor(Z) % 4 == 2), "gold")
        F.put(m, f.torso(15, 19, g=2), "ivory")                      # a broad belt, a jewel in its knot
        F.put(m, f.torso(16, 18, g=2), "gold", only_solid=True)
        m.box(5, -1.9, 15, 6.9, 1.9, 19, "gold2")
        m.box(6, -1, 16, 6.9, 1, 18, "teal_glow")
        rbox(m, -8, -3, 15, -4, 3, 20, "ivory")                     # tied behind
        m.box(-8, -1, 15, -6, 1, 20, "gold")
        S.collar(m, "ivory", "gold", z1=29)
    m = S._finish(m, k)
    return _mask(m, torso=True)


_garment = {}


def sleeves(k, pose):
    """The arms in this garment's sleeves, for one arm pose."""
    if k not in _garment:
        g = clothes(k).g.copy()
        g[g == MASK] = 0
        _garment[k] = g
    sl, cuff, n, gold, hand = SLEEVE[k]
    f = figure(pose)
    m = _model()
    for l in f.arms:
        F.put(m, l.band(9.9, 26.1), sl)
        F.put(m, l.band(18.6, 19.6), "orange2" if sl == "orange" else sl)
        F.put(m, l.band(9.9, 13), hand)
        F.put(m, l.band(12.5, 12.5 + n, g=1), cuff if not gold else sl)
        if gold:
            F.put(m, l.band(12.5 + n - 1, 12.5 + n, g=1), cuff)
        if k != "poncho":
            F.put(m, l.band(23.6, 26.1, g=1, w0=0), sl if sl != "ivory2" else "ivory2")
    if k in SHOULDER:
        left, right, main, trim = SHOULDER[k]
        d = dict(main=main, main2="orange2" if main == "orange" else "gunmetal2", trim=trim, cls=0)
        S._pad(m, f, 1, left, d)
        S._pad(m, f, -1, right, d)
    for l in f.arms:                  # something worn at the wrist and elbow
        if k in ("jacket", "hoodie", "overalls"):
            F.put(m, l.band(13.5, 17.5, g=1, u0=0), "wood_warm2")    # laced bracers
            F.put(m, l.band(14.5, 15.5, g=1, u0=0) | l.band(16.5, 17.5, g=1, u0=0), "brass" if k == "overalls" else "wood_warm")
        elif k == "bomber":           # rank stripes
            F.put(m, l.band(16, 17, g=1, corner=False) | l.band(18, 19, g=1, corner=False), "gold")
        elif k == "racer":
            F.put(m, l.band(13, 26, g=1, w0=0) & (np.abs(l.U) < 1), "white")
            F.put(m, l.band(18, 20, g=1, u1=0), "gunmetal")
        elif k == "flannel":          # rolled sleeves over inked arms
            F.put(m, l.band(18, 20.5, g=1), "orange")
            F.put(m, l.band(18, 19, g=1), "orange2")
        elif k == "docker":           # bright bands, elbow patches
            F.put(m, l.band(15, 18, g=1), "hazard")
            F.put(m, l.band(16, 17, g=1), "white")
            F.put(m, l.band(18.6, 21.5, g=1, u1=0) & (np.abs(l.W) < 1.2), "wood_warm2")
        elif k == "officer":
            F.put(m, l.band(13, 16.5, g=1), "white")
            F.put(m, l.band(15.5, 16.5, g=1), "gold")
        elif k == "patched":          # one sleeve strapped, one patched
            if l.side > 0:
                F.put(m, l.band(13, 19, g=1) & (np.floor(l.Q) % 3 != 0), "gunmetal2")
                F.put(m, l.band(20, 21, g=1), "rusty")
            else:
                F.put(m, l.band(18, 22, g=1), "rusty")
                F.put(m, l.band(18, 22, g=1) & (np.floor(l.Q + l.W) % 2 == 0) & ((l.Q < 19) | (l.Q > 21)), "ivory2")
        elif k == "weave":            # wound to the wrist
            q = l.Q + l.W * 0.5
            F.put(m, l.band(12.5, 26, g=1, w0=0), "orange")
            F.put(m, l.band(12.5, 26, g=1, w0=0) & (np.floor(q) % 4 == 0), "orange2")
            F.put(m, l.band(12.5, 15.5, g=1), "oru_plum2")
            F.put(m, l.band(14, 15, g=1, u0=0) & (np.abs(l.W) < 1), "lamp_amber")
        elif k == "silks":            # wide sleeves, wider at the hand
            F.put(m, l.band(13.5, 19.5, g=1), "orange")
            F.put(m, l.band(13.5, 16.5, g=2), "orange")
            F.put(m, l.band(13.5, 14.5, g=2), "gold")
        elif k == "puffer":           # sailor's wraps
            F.put(m, l.band(12.5, 17, g=1) & (np.floor(l.Q) % 2 == 0), "wood_warm2")
    m = S._finish(m, "sleeve_" + k)
    over = _garment[k]
    m = S.mask_body(m, pose, over)
    if k == "poncho":                 # the blanket hides all but raised arms
        g = over != 0
        if f.drop:
            g = np.concatenate([g[:, :, f.drop:], np.zeros((SX, SY, f.drop), bool)], 2)
        m.g[g] = MASK
    return m


TROUSER = {                           # main, shade, boot, cuff, boot style
    "jeans": ("blue2", "corv_navy", "wood_warm2", "wood_warm", "cuff"),
    "cargos": ("olive", "olive2", "gunmetal2", "wood_warm2", "tall"),
    "track": ("umbra_black2", "dark", "gunmetal2", "orange", "tall"),
    "slacks": ("gunmetal", "gunmetal2", "dark", "gold2", "cuff"),
}


def trousers(k, pose):
    """Trousers tucked into tall boots."""
    main, dark, boot, cuff, kind = TROUSER[k]
    f = figure(pose)
    m = _model()
    for l in f.legs:
        F.put(m, l.band(0, 14.5) & f.gap(), main)
        F.put(m, l.band(8, 11, g=1) & f.gap(), main)                # bloused over the boot
        F.put(m, l.band(8, 9, g=1) & f.gap(), dark)
        if k == "jeans":
            F.put(m, l.band(9.5, 11, g=1, u0=1) & f.gap(), dark)     # worn knees
        elif k == "cargos":
            F.put(m, l.band(9.5, 12.5, g=1, w0=1) & f.gap(), dark)
            F.put(m, l.band(11.5, 12.5, g=1, w0=1) & f.gap(), "gunmetal")
        elif k == "track":
            F.put(m, l.band(8, 14, g=1, w0=1) & f.gap() & (np.abs(l.U) < 1), "orange", only_solid=True)
        elif k == "slacks":
            F.put(m, l.band(8, 14, g=1, w0=1) & f.gap() & (np.abs(l.U) < 1), "gold2", only_solid=True)
    S.boots(m, f, kind, boot, cuff)
    for l in f.legs:
        near = l.side > 0
        if k == "jeans" and near:     # a plate strapped over one knee
            F.put(m, l.band(8, 11, g=1, u0=0) & f.gap(), "gunmetal")
            F.put(m, l.band(9, 10, g=1, u0=0) & f.gap() & (np.abs(l.W) < 1), "brass")
        elif k == "cargos":           # knee pads and a thigh strap
            F.put(m, l.band(8, 10, g=1, u0=0) & f.gap(), "gunmetal")
            if near:
                F.put(m, l.band(11.5, 12.5, g=1) & f.gap(), "wood_warm2")
        elif k == "track":            # flight braces, glowing tabs
            F.put(m, l.band(8, 10, g=1, u0=0) & f.gap(), "steel2")
            F.put(m, l.band(8, 9, g=1, u0=0) & f.gap() & (np.abs(l.W) < 1), "cyan_dim")
        elif k == "slacks":
            F.put(m, l.band(6, 7, g=1, corner=False) & f.gap(), "gold2", only_solid=True)
    F.put(m, f.torso(12.9, 15), main, only_empty=True)
    F.put(m, f.torso(14, 15, g=1), "wood_warm2")
    dz = f.drop
    m.box(3, -1, 14 - dz, 4, 1, 15 - dz, "gold")
    m = S._finish(m, k)
    t = f.torso(15, 27)                                              # the torso stands on them
    m.g[t & (m.g == 0)] = MASK
    return m


MODELS = {}
for _k in CLOTHES:
    MODELS["vx_chr_torso_" + _k] = (lambda k=_k: S.without({"tails"}, lambda: clothes(k)))
    if _k in LONG_COATS:
        MODELS["vx_chr_tails_" + _k] = (lambda k=_k: S.hanging("tails", lambda: clothes(k)))
    for _p in F.ARM_POSES:
        MODELS["vx_chr_arms_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: sleeves(k, p))
for _k in TROUSERS:
    for _p in S.LEG_POSES + F.DOWN_POSES:
        MODELS["vx_chr_legs_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: trousers(k, p))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    todo = [k for k in MODELS if not names or any(k.startswith(n) for n in names)]
    for n in todo:
        m = MODELS[n]()
        m.export(n, blend=not fast, preview=not fast)
    print("built", len(todo))


if __name__ == "__main__":
    main()
