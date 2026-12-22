"""Galaxy at Large STEALTH SUITS: the sneaking sets, drawn on the shared
figure like every other set but slimmer: an undersuit cut close, blades of
plate laid over it, and a helmet with a face of its own.

suits.py imports this file: SETS joins its set list, and its torso(), arms(),
legs() and helmet() hand a set listed here to dress(), sleeves(), hose() and
helm(). Build them with suits.py (python3 art/voxel/pipeline/suits.py
vx_chr_torso_shade --fast); a name also builds every model it starts.

Slung guns start 10 fine voxels behind the middle and packs 6: keep a back
within 7 so both sit on it (suit_turn.gd "carry" shows them all).

Shapes are mostly drawn as pictures (art()): rows from a height down, one
letter a voxel, laid on whatever is outermost from that side, `out` voxels
proud. Front and back are drawn as you see them; sides with the front on the
left, and both sides get the same picture.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import voxlib as V  # noqa: E402
from figure import SX, SY, SZ, X, Y, Z, put  # noqa: E402

M = V.M
AY = np.abs(Y)

# main, main2 (plates and their shade), trim (edges), glow, cloth (undersuit),
# coat (cloak). wear only names what hangs loose (suits.gd HANGING).
SETS = {
    "shade": dict(cls=0, tier=3, main="st_ash", main2="st_ink", trim="umbra_violet", glow="st_violet", cloth="st_ink2", coat="st_ink", wear=("cape",)),
    "nightblade": dict(cls=0, tier=2, main="oru_indigo", main2="oru_indigo2", trim="steel", glow="jet_white", cloth="st_ink2", coat="oru_indigo2", wear=("tails",)),
    "nightjar": dict(cls=0, tier=2, main="st_ash", main2="st_ink", trim="olive", glow="green_glow_dim", cloth="st_ink2", coat="olive2", wear=()),
    "mirage": dict(cls=1, tier=3, main="st_haze", main2="st_ash", trim="helix_cyan", glow="neon_cyan", cloth="glass", coat="steel2", wear=()),
    "mantis": dict(cls=1, tier=3, main="st_beetle", main2="st_ink", trim="st_beetle2", glow="neon_pink2", cloth="st_ink2", coat="st_beetle2", wear=()),
    "revenant": dict(cls=1, tier=3, main="st_ink", main2="st_ink2", trim="ivory2", glow="neon_cyan", cloth="st_ink2", coat="st_ink", wear=("cape",)),
}
# Drawn and shown to Angus, waiting for a pick: only built with STEALTH_IDEAS=1.
IDEAS = {
    "corvid": dict(cls=0, tier=2, main="st_ash", main2="st_ink", trim="brass", glow="window_dim", cloth="st_ink2", coat="st_ink", wear=("cape",)),
    "foxfire": dict(cls=0, tier=3, main="ivory", main2="ivory2", trim="teal2", glow="neon_cyan", cloth="st_ink2", coat="st_ash", wear=("tails",)),
    "static": dict(cls=0, tier=3, main="st_ink", main2="st_ash", trim="neon_pink2", glow="neon_cyan", cloth="st_ink2", coat="st_ink", wear=()),
    "cobra": dict(cls=1, tier=2, main="st_ink", main2="st_ash", trim="gold2", glow="neon_amber", cloth="st_ink2", coat="st_ink", wear=()),
    "mako": dict(cls=1, tier=2, main="st_ash", main2="st_ink", trim="st_haze2", glow="neon_red", cloth="st_ink2", coat="st_ash", wear=()),
    "widow": dict(cls=1, tier=3, main="st_ink", main2="st_ink2", trim="war_red2", glow="neon_red", cloth="st_ink2", coat="st_ink", wear=()),
}
if os.environ.get("STEALTH_IDEAS"):
    SETS.update(IDEAS)
for _d in SETS.values():
    _d.update(chest="stealth", pads=("", ""), legs="stealth", boots="stealth", helm="stealth")


def gear():
    """The big pieces of each set (stealth_gear.py, which draws with this file's tools)."""
    import stealth_gear
    return stealth_gear


def sym(m, x0, y0, z0, x1, y1, z1, mat, **kw):
    m.box(x0, y0, z0, x1, y1, z1, mat, **kw)
    m.box(x0, -y1, z0, x1, -y0, z1, mat, **kw)


def seg(m, a, b, r, mat, mirror=True):
    """Every cell within r of the line a-b, and of its mirror image."""
    for sg in ((1.0, -1.0) if mirror else (1.0,)):
        pa, pb = np.array([a[0], a[1] * sg, a[2]], float), np.array([b[0], b[1] * sg, b[2]], float)
        ab = pb - pa
        p = np.stack([X, Y, Z], -1) - pa
        t = np.clip((p @ ab) / max(ab @ ab, 1e-6), 0.0, 1.0)
        put(m, ((p - t[..., None] * ab) ** 2).sum(-1) <= r * r, mat)


def art(m, side, top, rows, mats, out=0, mid=0):
    """Lay a picture on the model from one side ("front", "back", "side")."""
    if side == "side":
        art(m, "left", top, rows, mats, out, mid)
        side = "right"
    solid = (m.g != 0) & (m.g != 239)
    for r, row in enumerate(rows):
        k = int(top) - r - 1
        n = len(row)
        for c, ch in enumerate(row):
            if ch in ". ":
                continue
            if side in ("front", "back"):
                j = SY // 2 + mid + (c - n // 2 if side == "front" else n // 2 - 1 - c)
                col, at = solid[:, j, k], (lambda i, j=j: (i, j, k))
            else:
                i0 = SX // 2 + mid + n // 2 - 1 - c
                col, at = solid[i0, :, k], (lambda j, i0=i0: (i0, j, k))
            hit = np.nonzero(col)[0]
            if not len(hit):
                continue
            up = side in ("front", "left")
            e = hit[-1] if up else hit[0]
            mat = M[mats[ch]]
            if out == 0:
                m.g[at(e)] = mat
            for o in range(1, out + 1):
                m.g[at(e + (o if up else -o))] = mat


def pal(d, **more):
    p = {"M": d["main"], "D": d["main2"], "T": d["trim"], "G": d["glow"], "C": d["coat"], "K": "st_ink2", "B": "st_ink2",
         "S": "steel", "s": "hdeck2", "I": "ivory", "i": "ivory2", "g": "st_ash", "h": "st_ink", "W": "st_haze2"}
    p.update(more)
    return p


def mirror(rows):
    """Half pictures: each row's middle is on its right."""
    return [r + r[::-1] for r in rows]


# ------------------------------------------------------------------ torso


def cloak(m, mat, trim, hem, y1=7.0, x0=-6.0, sweep=2.6, folds=3):
    """A cloak off the shoulders. hem(ay) is the height it is cut to."""
    fl = np.clip((26 - Z) / 21.0, 0, 1)
    x = x0 - sweep * fl
    fold = (np.floor(AY) % folds == 0) * (Z < 20) * 1.0
    low = hem(AY)
    s = (X < x + fold) & (X > x - 1.7 + fold) & (AY < y1 + fl) & (Z > low) & (Z < 27)
    put(m, s, mat)
    put(m, s & (Z < low + 1.1), trim)
    put(m, (X > x0 - 1) & (X < 1) & (AY < y1 - 1) & (AY > 2) & (Z > 26) & (Z < 28), mat, only_empty=True)


def belt(m, f, mat, buckle, z0=14):
    put(m, f.torso(z0, z0 + 2, g=1), mat)
    m.box(3, -1, z0, 5, 1, z0 + 2, buckle)


def dress(m, f, key, d, left_off):
    """The trunk of a stealth set."""
    p = pal(d)
    main, main2, trim, glow, cloth, coat = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["coat"]
    hang = lambda part: part not in left_off
    put(m, f.torso(13, 27) | f.neck(), cloth)
    put(m, (np.abs(X) < 4) & (AY < 5) & ~((np.abs(X) > 3) & (AY > 4)) & (Z > 26) & (Z < 28), cloth)      # a high collar
    if key == "shade":
        put(m, f.torso(20, 27, g=1), main2)
        put(m, f.torso(26, 27, g=1) & (AY < 4), trim)
        # blades of plate folded down to a point, a lit seam between them
        art(m, "front", 27, mirror(("MMMMMM", "MMMMMM", "MMMMMM", "TMMMMM", ".TMMMM", "..TMMM", "...TMM", "....TT")), p, out=1)
        art(m, "front", 26, mirror(("MMM...", ".MMM..", "..MMM.", "...MMM", "....MM")), p, out=1)
        art(m, "front", 25, mirror((".....G", ".....G", "......")), p)
        art(m, "front", 20, mirror(("DMMD.", ".DMMD", "..DMM", "DM.DM", "MMM..")), p, out=1)
        belt(m, f, main2, trim)
        sym(m, 0, 5, 12, 3, 7, 16, main)
        sym(m, 0, 5, 15, 3, 7, 16, trim)
        art(m, "back", 26, mirror(("MMMMM", "TMMMM", ".TMMM", "..TMM", "...TG", "....G", "....G", "....G")), p, out=1)
        if hang("cape"):                                          # two swallow tails, each cut to a point
            cloak(m, coat, trim, lambda a: 4 + np.abs(a - 5.0) * 2.0 + np.where(a < 1, 4, 0))
            art(m, "back", 26, mirror(("....T", "...TT", "..TT.", ".TT.G", "..TT.", "...TT", "....T")), p)
        rng = (np.abs(X) < 5) & (AY < 6) & ~((np.abs(X) > 4) & (AY > 5)) & (Z > 26) & (Z < 29)      # the cowl's skirt
        put(m, rng & ~((np.abs(X) < 3) & (AY < 3)), coat)
        put(m, rng & (Z > 28), trim, only_solid=True)
    elif key == "nightblade":
        put(m, f.torso(16, 27, g=1), main)
        # a jacket wrapped left over right, steel along its edge
        for k in range(11):
            z = 26 - k
            put(m, (X > 3) & (X < 6) & (Y > -5 + k) & (Y < -3 + k) & (Z > z) & (Z < z + 1) & (Y < 5.5), trim)
            put(m, (X > 3) & (X < 5) & (Y < 5 - k) & (Y > 3 - k) & (Z > z) & (Z < z + 1) & (Y > 1.5), "hdeck2")
        art(m, "front", 23, ("MDMDM.......", "DMDMD.......", "MDMDM.......", "DMDMD......."), p, out=0)
        for z in (16, 17, 18):                                    # a wound sash, tied behind
            put(m, f.torso(z, z + 1, g=1 + (z == 17)), "st_ash" if z != 17 else "st_ink")
        belt(m, f, main2, trim)
        art(m, "back", 26, ("....SSSS....", "..SS....SS..", ".SS......SS.", ".SS......SS.", "..SS....SS..", "....SSSS...."), p)
        # a short sword level across the small of the back, grip to the right:
        # slung guns and packs sit above it, the holster in front of it
        # (within 9 of the middle, so guns stood at the sides of a pack clear it)
        seg(m, (-6.5, 8, 14.5), (-6.5, -2, 15.2), 1.15, "st_ink2", mirror=False)
        for y in (7, 3, -2):
            put(m, (np.hypot(X + 6.5, Z - 15) < 1.7) & (np.abs(Y - y - 0.5) < 0.6), trim)
        put(m, (np.hypot(X + 6.5, Z - 15.5) < 2.3) & (Y > -4) & (Y < -3), "gold")
        seg(m, (-6.5, -4.5, 15.5), (-6.5, -7.5, 16), 1.1, "st_ash", mirror=False)
        put(m, (np.hypot(X + 6.5, Z - 15.7) < 1.4) & (Y > -7) & (Y < -6), "fabric_oat2", only_solid=True)
        put(m, (np.hypot(X + 6.5, Z - 16) < 1.4) & (Y > -9) & (Y < -8), "gold")
        if hang("tails"):
            skirt(m, main2, trim, 6)
    elif key == "nightjar":
        put(m, f.torso(16, 27, g=1), cloth)
        art(m, "front", 27, mirror((".MM...", ".MM...", ".MMMMM", ".MMMMM", ".MMMMM", ".MMMMM", ".DDDDD", ".DDDDD")), p, out=1)
        art(m, "front", 23, ("CCC.CCC.CCC.",) * 5, p, out=1)      # magazines
        art(m, "front", 23, ("TTT.TTT.TTT.", "............", "............", "KKK.KKK.KKK."), p)
        m.box(5, 3, 20, 7, 5, 26, "st_ash")                     # a radio, a short aerial, a lit key
        m.box(5, 4, 26, 6, 5, 30, "st_ink2")
        m.box(7, 3, 24, 8, 4, 25, glow)
        m.box(5, -5, 23, 7, -3, 25, "olive")                      # a tape patch
        seg(m, (6, -4.5, 26), (6, -3.5, 22), 0.6, "steel", mirror=False)     # a knife, grip down
        belt(m, f, "st_ink", "hdeck2")
        sym(m, -2, 5, 12, 2, 8, 16, main)
        sym(m, -2, 7, 14, 2, 8, 15, trim)
        m.box(-6, -4, 17, -4, 4, 26, main)                        # electronics let flat into the plate, so packs and guns fit
        art(m, "back", 26, ("TTTTTTTT", "MMMMMMMM", "MMDDDDGM", "MMDDDDMM", "MMDDDDGM", "MMMMMMMM", "TTTTTTTT", "MKMKMKMM", "MKMKMKMM"), p)
        sym(m, -6, 4, 18, -4, 5, 24, "st_ink")
        m.box(-6, 4, 24, -5, 5, 31, "st_ink2")
        put(m, (np.abs(X) < 4) & (AY < 5) & (Z > 26) & (Z < 28.9) & ~((np.abs(X) > 3) & (AY > 4)), "olive")   # a shemagh, wound low
        put(m, (np.abs(X) < 4) & (AY < 5) & (Z > 27) & (Z < 28) & (np.floor(X + Y) % 3 == 0), "olive2", only_solid=True)
    elif key == "mirage":
        put(m, f.torso(19, 27, g=1), main)
        art(m, "front", 27, mirror((".WWWWM", "WWWWWM", "MWWWWM", "MMWWMM", ".MMMMM", "..sMMM", "...sMM", "....ss")), p, out=1)
        art(m, "front", 25, mirror(("..GGG.", ".....G", "......")), p)
        m.box(6, -1, 21, 7, 1, 25, glow)
        art(m, "back", 27, mirror((".MWWWM", "MWWWWM", "MMWWMM", ".MMMMM", "..MMMM", "...sMM", "....sM")), p, out=1)
        art(m, "back", 25, mirror((".....G", "..GG.G", "....GG", ".....G", ".....G", ".....G")), p)
        fade(m, 21, 13, 7)
        put(m, f.torso(14, 16, g=1), "hdeck2")
        m.box(3, -1, 14, 5, 1, 16, glow)
        a, b = np.abs(X) - 4, AY - 5
        put(m, (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & (Z > 26) & (Z < 28), trim)
    elif key == "mantis":
        put(m, f.torso(21, 27, g=1), main)
        art(m, "front", 27, mirror(("MMMMMM", "MMMMMM", "TMMMMM", ".TMMMM", "..TMMM", "...TTM")), p, out=1)
        art(m, "front", 26, mirror((".TT..D", "..TT.D", "...TTD", "....TD")), p)
        for z, w in ((20, 5), (18, 4), (16, 4)):                  # a jointed belly
            put(m, (X > 0) & (X < 5) & (AY < w) & (Z > z - 1) & (Z < z + 1), main)
            put(m, (X > 0) & (X < 5) & (AY < w) & (Z > z - 1) & (Z < z), trim)
        belt(m, f, main2, trim)
        for sg in (1, -1):                                        # wing cases, closed over the back, wing tips below
            y = Y * sg
            w = np.interp(Z, (6, 10, 18, 25, 28), (1.5, 4, 6.4, 6, 3))
            x = -5.0 - np.interp(Z, (6, 14, 20, 28), (2.0, 2.0, 1.4, 0.3)) + np.clip(y - 3, 0, 9) * 0.5
            q = (y > 0) & (y < w) & (Z > 9 + y * 0.4) & (Z < 28) & (X < -3) & (X > x - 0.5)
            put(m, q, main)
            put(m, q & (y > w - 1.1), trim)
            put(m, q & (np.abs(y - 3 - (Z - 18) * 0.12) < 0.6) & (X < x + 1), trim)
            tip = (y > 0.5) & (y < 4) & (Z > 4 + y) & (Z <= 10 + y * 0.4) & (np.abs(X + 7) < 1)
            put(m, tip, "st_acid")
        put(m, (X < -4) & (AY < 1) & (Z > 11) & (Z < 27), main2, only_solid=True)
        art(m, "back", 25, mirror((".GG..", ".PG..")), pal(d, P="neon_pink"))
    elif key == "revenant":
        put(m, f.torso(16, 27, g=1), main2)
        art(m, "front", 27, mirror(("IIII.i", "....Ii", "IIIII.", "I....i", ".IIII.", "I....i", ".III..", "I....i", ".II...", ".....i")), p, out=1)    # a rib cage
        m.box(5, -1, 22, 6, 1, 24, glow)
        belt(m, f, "war_gun2", "ivory2")
        for y in (-5, -3, 2, 4):                                  # finger bones on the belt
            m.box(4, y, 11, 5, y + 1, 14, "ivory2")
        for z in range(14, 27, 2):                                # a spine down the back
            m.box(-7, -1, z, -4, 1, z + 1, "ivory")
            sym(m, -6, 1, z, -4, 2 + (z > 18), z + 1, "ivory2")
        if hang("cape"):                                          # a shroud, worn to rags
            rag = np.array([5, 9, 4, 7, 11, 6, 3, 8, 6])
            cloak(m, coat, "st_ash", lambda a: rag[np.clip(np.floor(a).astype(int), 0, 8)] + 1.0 + 2 * (Y > 0), y1=7.4)
            F.emblem(m, 26, "ivory2", face="back", eyes="st_ink2")
            for (y, z) in ((-4, 13), (3, 15), (5, 11), (-3, 17)):
                put(m, (X < -4) & (np.abs(Y - y) < 1) & (np.abs(Z - z) < 1), 0)
        rag2 = np.floor(np.where(AY < 4, Y, X) / 2) % 2
        q = (np.abs(X) < 6) & (AY < 8) & ~((np.abs(X) > 5) & (AY > 7)) & (Z > 24 + rag2 * 1.5) & (Z < 28) & ~((X > 2) & (AY < 5 - (Z - 24)))
        put(m, q & ~((Z > 27) & ((np.abs(X) > 4) | (AY > 6))), coat)
    elif key == "corvid":
        put(m, f.torso(14, 27, g=1), main2)
        put(m, f.torso(14, 21, g=1) & (X > 3) & (AY < 3), main)
        sym(m, 5, 2, 16, 6, 3, 23, trim, only_solid=True)
        for z in (15, 17, 19):                                    # two rows of buttons
            sym(m, 5, 2, z, 6, 3, z + 1, trim)
        belt(m, f, "bark2", trim)
        for y, c in ((-5, "green_glow_dim"), (-2, "st_violet"), (3, "window_dim")):      # vials on the belt
            m.box(4, y, 12, 6, y + 2, 16, "steel")
            m.box(4, y, 12, 6, y + 2, 14, c)
        if hang("cape"):                                          # a cloak of long feathers
            cloak(m, coat, main, lambda a: 5 + (np.floor(a) % 3) * 1.5 + a * 0.4, y1=7.4, x0=-5.4, sweep=2.2)
            for i, z in enumerate((23, 18, 13)):
                tip = z - (np.floor(Y + i) % 3)
                put(m, (X < -4) & (Z < tip) & (Z > tip - 1.1) & (AY < 8), main, only_solid=True)
        for i, (z0, w) in enumerate(((21.5, 8.6), (24, 7.4))):    # a mantle, two rows of feathers deep
            along = np.floor(np.where(AY < 5, Y, X)) % 3
            q = (np.abs(X) < 6 - i * 0.6) & (AY < w) & (Z > z0 + along) & (Z < 28) & ~((np.abs(X) > 5 - i) & (AY > w - 1))
            put(m, q, main2 if i == 0 else main)
            put(m, q & (Z < z0 + along + 1), "heat_blue")
    elif key == "foxfire":
        put(m, f.torso(14, 27, g=1), coat)
        for k in range(9):                                        # a wrapped collar, white
            z = 26 - k
            put(m, (X > 3) & (X < 6) & (np.abs(AY - 4.5 + k * 0.5) < 1) & (Z > z) & (Z < z + 1), main)
        put(m, f.torso(14, 18, g=1), "teal2")                     # a broad sash and its cord
        put(m, f.torso(15.9, 17, g=2), main)
        m.box(5, -1, 15, 7, 1, 18, glow)
        art(m, "back", 25, mirror(("....I", "..I.I", ".II.I", ".I..G", ".II.G", "..III")), p)
        for a, b, rad, c in (((-5, 0, 13), (-8, 0, 9), 1.7, main), ((-8, 0, 9), (-12, 0, 7), 2.7, main), ((-12, 0, 7), (-15, 0, 10), 2.3, main2),
                             ((-15, 0, 10), (-16, 0, 13.5), 1.3, glow)):                   # a brush low enough to clear a pack
            seg(m, a, b, rad, c, mirror=False)
        if hang("tails"):
            skirt(m, coat, main, 7)
    elif key == "static":
        put(m, f.torso(15, 27, g=1), main)
        for z in range(15, 27):                                   # a biker's slanted zip, lit
            put(m, (X > 3) & (X < 6) & (np.abs(Y - (z - 19) * 0.45) < 0.6) & (Z > z) & (Z < z + 1), glow, only_solid=True)
        art(m, "front", 27, ("MMMMM...", "MMMMM...", ".MMMM..."), pal(d, M=main2), out=1, mid=-2)      # lapels
        art(m, "front", 27, ("..MMM", "..MMM", "..MM."), pal(d, M=main2), out=1, mid=4)
        art(m, "front", 20, ("TTT......TTT", "............", "............"), p)
        put(m, f.torso(15, 16, g=1), "neon_pink2")
        belt(m, f, main2, "steel")
        art(m, "back", 27, ("......PP..", ".....PPP..", "....PPP...", "...PPP....", "..PPPPPP..", ".....GGG..", "....GGG...", "...GGG....", "..GGG.....", "..GG......"), pal(d, P="neon_pink"))
        a, b = np.abs(X) - 5, AY - 6                              # a collar stood up round the jaw
        s = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & ~((a < -1) & (b < -1)) & (Z > 26) & (Z < 32 - np.clip(X, 0, 9) * 0.6) & ~((X > 3) & (AY < 3))
        put(m, s, main)
        put(m, s & (Z > 31 - np.clip(X, 0, 9) * 0.6), "neon_pink2")
    elif key == "cobra":
        put(m, f.torso(16, 27, g=1), main)
        sc = f.torso(16, 27, g=1) & ((np.floor(np.where(np.abs(X) > 3, Y, X) + np.floor(Z / 2)) % 2 == 0) & (np.floor(Z) % 2 == 0))
        put(m, sc, main2)                                         # scales
        for z in range(15, 27, 2):                                # the belly: gold bars, widest at the chest
            w = 2 + (z > 18) + (z > 21) + (z > 23)
            m.box(4, -w, z, 6, w, z + 2, "ochre2")
            m.box(4, -w, z + 1, 6 + (z > 20), w, z + 2, trim)
        belt(m, f, main2, trim)
        m.box(5, -1, 13, 6, 1, 17, "gold")
        art(m, "back", 26, mirror(("...TT", "..T..", ".T..G", ".T..G", "..T..", "...TT", "....T", "...T.", "....T")), p)
    elif key == "mako":
        put(m, f.torso(16, 27, g=1), main)
        art(m, "front", 27, mirror(("MMTTTT", "MMTTTT", "MTTTTT", "MMTTTT", ".MTTTT", ".MMTTT", "..MTTT", "..MMTT")), p, out=1)      # a pale belly
        art(m, "front", 24, mirror(("G..... ", ".G.... ", "G..... ", ".G.... ")), p)
        belt(m, f, main2, "steel")
        for sg in (1, -1):                                        # gills down the ribs
            for z in (18, 20, 22):
                put(m, (Y * sg > 5) & (np.abs(X + 1 - (z - 20) * 0.3) < 2.2) & (Z > z) & (Z < z + 1), "war_red2", only_solid=True)
        m.box(-6, -3, 17, -4, 3, 26, main2)                       # a rebreather let into the back
        art(m, "back", 26, mirror((".TT", ".T.", ".T.", ".TT", "...", ".KK", ".KK", ".KK")), p)
        sym(m, -6, 3, 18, -4, 5, 25, "steel")
        sym(m, -6, 3, 24, -4, 5, 25, main2)
    elif key == "widow":
        put(m, f.torso(16, 27, g=1), main)
        art(m, "front", 27, mirror(("MMMM..", "MMMMM.", ".MMMMM", "..MMMM", "...MMM", "....MM")), pal(d, M="st_ash"), out=1)
        art(m, "front", 25, mirror(("...GGG", "....GG", ".....G", "....GG", "...GGG")), p)       # the hourglass
        belt(m, f, main2, trim)
        put(m, f.torso(17, 18, g=1), trim)
        put(m, (X < -3) & (AY < 5) & (Z > 16) & (Z < 27) & (X > -6.1 - (AY < 4)), main)           # a round abdomen
        art(m, "back", 26, mirror((".GGG", "..GG", "...G", "...G", "..GG", ".GGG")), p)
        for pts in (((-4, 4, 26), (-5, 9, 37), (-3, 14, 43), (0, 15, 40)), ((-4, 5, 23), (-5, 12, 30), (-2, 15, 23), (1, 14.5, 18))):      # four legs folded up behind the shoulders
            for i in range(3):
                seg(m, pts[i], pts[i + 1], (1.2, 1.0, 0.75)[i], ("st_ash", "st_ink", trim)[i])
            for q in pts[1:3]:
                seg(m, q, q, 1.4, trim)


    if key in gear().BODY:
        gear().BODY[key](m, f, d, hang)


def skirt(m, mat, trim, z0):
    """Split panels at each hip and behind, open down the front."""
    fl = np.clip((15 - Z) / 9.0, 0, 1)
    a, b = np.abs(X) - (4.3 + 1.2 * fl), AY - (6.0 + 1.0 * fl)
    s = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & ~((a < -1.1) & (b < -1.1)) & (Z < 15)
    low = z0 + np.where(X > 0, X * 1.2, 0)
    s &= (Z > low) & ~((X > 0) & (AY < 4)) & ~((X < 0) & (AY < 1))
    put(m, s, mat)
    put(m, s & (Z < low + 1.1), trim)


def fade(m, z1, z0, seed=0):
    """The Mirage's cloth going invisible: pale plate breaking up into dark
    glass on the way down from z1 to z0."""
    n = (np.floor(X) * 7 + np.floor(Y) * 13 + np.floor(Z) * 5 + seed) % 8 / 8.0
    k = np.clip((Z - z0) / (z1 - z0), 0, 1)
    s = (m.g != 0) & (Z < z1) & (Z > z0) & (n < k)
    put(m, s, "st_haze")
    put(m, s & (n > k - 0.13) & (k < 0.8), "helix_cyan")


# ------------------------------------------------------------------- arms


def sleeves(m, f, key, d):
    main, main2, trim, glow, cloth, coat = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["coat"]
    for l in f.arms:
        put(m, l.band(9.9, 26.1), cloth)
        put(m, l.band(9.9, 12.5), "st_ink2")
        if key == "shade":
            put(m, l.band(12.4, 17, g=1), main)
            put(m, l.band(12.4, 17, g=1, w0=0) & (np.abs(l.U) < 1), trim)
            put(m, l.band(13, 20, g=3, w0=0) & (np.abs(l.U + 0.5) < 1) & (l.W < l.hw + 1 + (l.Q - 13) * 0.35), trim)      # a blade up the forearm
        elif key == "nightblade":
            for q in range(12, 19):
                put(m, l.band(q, q + 1, g=1 if q < 17 else 0), "st_ash" if q % 2 else "st_ink")        # bound wrists
            put(m, l.band(13, 16, g=2, w0=0) & (np.abs(l.U) < 1), trim)
        elif key == "nightjar":
            put(m, l.band(12, 20, g=0), main)
            put(m, l.band(12.4, 14, g=1), main2)
            put(m, l.band(17.5, 20, g=1, u1=1), main2)            # elbow pad
            if l.side > 0:                                        # a wrist screen
                put(m, l.band(14, 17, g=1, w0=0), "st_ash")
                put(m, l.band(14.4, 16.6, g=2, w0=0) & (np.abs(l.U) < 1), glow)
        elif key == "mirage":
            n = (np.floor(X) * 7 + np.floor(Y) * 13 + np.floor(Z) * 5) % 8 / 8.0
            up = l.band(9.9, 26)
            k = np.clip((l.Q - 12) / 11.0, 0, 1)
            put(m, up & (n < k), "st_haze")
            put(m, up & (n < k) & (n > k - 0.13), "helix_cyan")
            put(m, l.band(13, 17, g=1, w0=0), "hdeck2")
            put(m, l.band(13, 17, g=1, w0=0) & (np.abs(l.U) < 1), glow)
        elif key == "mantis":
            put(m, l.band(12.4, 18, g=1), main)
            put(m, l.band(12.4, 13.4, g=1), trim)
            # a scythe folded along the forearm, its point past the elbow
            e = l.band(9, 26, g=5, u1=0, corner=False) & (np.abs(l.W - 0.5) < 1)
            r = -l.U - l.hu
            blade = e & (r > 0) & (r < 1 + (l.Q - 11) * 0.42) & (l.Q > 11) & (l.Q < 20) & (r > (l.Q - 16) * 0.9)
            put(m, blade, main2)
            put(m, blade & (r > (l.Q - 11) * 0.42), "st_acid")
        elif key == "revenant":
            put(m, l.band(12.4, 18, g=1), main)
            put(m, l.band(12.4, 18, g=1, w0=0) & (np.abs(l.U) < 1), "ivory")         # the long bones, laid on
            put(m, l.band(17, 19, g=1, w0=0), "ivory2")
            put(m, l.band(19, 24, g=0, w0=0.4) & (np.abs(l.U) < 1), "ivory")
            put(m, l.band(9.9, 11, u0=0) & (np.floor(l.W) % 2 == 0), "ivory2")
        elif key == "corvid":
            put(m, l.band(11, 26, g=0), main2)
            put(m, l.band(12, 17, g=1), "bark2")             # long leather gloves
            put(m, l.band(16, 17.4, g=1), trim)
        elif key == "foxfire":
            put(m, l.band(17, 26), coat)
            put(m, l.band(14, 20, g=1), coat)                     # wide sleeves, edged white
            put(m, l.band(13, 15, g=2, u1=1), coat)
            put(m, l.band(12.4, 13.6, g=2, u1=1), main)
            put(m, l.band(10, 12.4) & (l.U > 0), main2)
        elif key == "static":
            put(m, l.band(13, 26, g=0), main)
            if l.side > 0:                                        # one arm is a machine's
                put(m, l.band(9.9, 20), "steel")
                for q in (11, 14, 17):
                    put(m, l.band(q, q + 1), main)
                put(m, l.band(12, 19, g=1, w0=0) & (np.abs(l.U) < 1), glow)
            else:
                put(m, l.band(12.4, 16, g=1), main2)
                put(m, l.band(15, 16, g=1), trim)
                put(m, l.band(16, 25, w0=0.4) & (np.abs(l.U) < 1), "neon_pink2")
        elif key == "cobra":                                      # a gold snake wound round each arm
            ang = np.arctan2(l.W, l.U) / (2 * np.pi)
            put(m, l.band(9.9, 26), main)
            coil = l.band(11, 24, g=1) & (((l.Q / 4.5 + ang) % 1.0) < 0.34)
            put(m, coil, trim)
            put(m, l.band(11, 13.4, g=2, w0=0) & (np.abs(l.U) < 2), "gold")
        elif key == "mako":
            put(m, l.band(12, 18, g=1), main)
            put(m, l.band(12, 18, g=1, w1=0), trim)
            put(m, l.band(12, 13, g=1), main2)
            back = -l.U - l.hu                                    # a fin off each forearm
            fin = l.band(9, 24, g=6, u1=0, corner=False) & (np.abs(l.W - 0.5) < 1) & (l.Q > 13) & (l.Q < 21) & (back > 0) & (back < (l.Q - 12) * 0.62) & (back > (l.Q - 18.5) * 1.6)
            put(m, fin, main)
        elif key == "widow":
            put(m, l.band(12.4, 18, g=1), main)
            for q in (13, 15, 17):
                put(m, l.band(q, q + 1, g=1) & (l.W > 0), trim)
            put(m, l.band(19, 24, w0=0.4) & (np.abs(l.U) < 1), "st_ash")
        if key in gear().ARM:
            gear().ARM[key](m, l)
    for sg in (1, -1):
        if key in gear().PAD:
            gear().PAD[key](m, f, Y * sg, Z + f.drop, sg, d)
        else:
            shoulder(m, f, key, d, sg)


def shoulder(m, f, key, d, sg):
    main, main2, trim, glow, coat = d["main"], d["main2"], d["trim"], d["glow"], d["coat"]
    z, y, ax = Z + f.drop, Y * sg, np.abs(X)

    def cap(z0, z1, x1, y1, y0=5):
        s = (ax < x1) & (y > y0) & (y < y1) & (z > z0) & (z < z1)
        return s & ~((ax > x1 - 1) & (y > y1 - 1)) & ~((z > z1 - 1) & ((ax > x1 - 1) | (y > y1 - 1)))
    if key == "shade":                                            # three blades, each swept up and back past the last
        for i in range(3):
            top = 29 - i * 2.4
            s = (X < 3.2 - i * 0.3) & (X > -4 - (y - 5) * 0.6) & (y > 5) & (y < 9.4 + i) & (z < top + (y - 8) * 0.8 - X * 0.15) & (z > top - 3.2 + (y - 8) * 0.8 - X * 0.15)
            put(m, s, main if i != 1 else main2)
            put(m, s & (z < top - 2.1 + (y - 8) * 0.8 - X * 0.15), trim)
    elif key == "nightblade":                                     # hung lames, laced
        for i in range(3):
            s = cap(24.5 - i * 2.2, 28 - i * 2.2, 3, 10 + (i > 0))
            put(m, s, main if i % 2 == 0 else main2)
            put(m, s & (z < 25.5 - i * 2.2), trim)
        if sg > 0:
            put(m, cap(25, 28, 3, 10) & (ax < 1), "orange", only_solid=True)
    elif key == "nightjar":
        put(m, cap(23, 28, 3, 10), main)
        put(m, cap(23, 28, 3, 10) & (z < 24), main2)
        if sg > 0:
            put(m, cap(24, 27, 3, 10) & (y > 9) & (ax < 1.5), "orange", only_solid=True)
        else:
            put(m, cap(24, 27, 3, 10) & (y > 9) & (ax < 1), glow, only_solid=True)
    elif key == "mirage":                                         # one smooth shell with a lit seam
        s = cap(21, 28.5, 4, 10)
        s &= z > 21 + ax * 0.9
        put(m, s, "st_haze2")
        put(m, s & (z < 22.2 + ax * 0.9), "helix_cyan")
        put(m, s & (ax < 1) & (z > 24), glow if sg < 0 else "orange", only_solid=True)
    elif key == "mantis":                                         # a hooked shell, thorns along the ridge
        s = cap(22, 28.5, 4, 10)
        put(m, s, main)
        put(m, s & (z < 23), trim)
        for x0, h in ((-3, 2), (0, 3)):
            put(m, (X > x0) & (X < x0 + 1) & (y > 8) & (y < 9) & (z > 27) & (z < 28 + h), "st_acid")
            put(m, (X > x0) & (X < x0 + 1) & (y > 9) & (y < 10) & (z > 27) & (z < 27 + h), main2)
    elif key == "revenant":                                       # a jawless skull on each shoulder, in rags
        s = cap(20, 27, 4, 9.6) & (z > 20.5 + (np.floor(X) % 3))
        put(m, s, coat)
        c = cap(23, 28.6, 3, 11)
        put(m, c, "ivory")
        put(m, c & (z < 24) & (np.floor(X) % 2 == 0), 0)
        put(m, c & (y > 10 - (z > 27)) & (np.abs(ax - 1.5) < 0.6) & (z > 25) & (z < 27), "st_ink2")
        put(m, c & (X > 2) & (np.abs(y - 8) < 1) & (z > 25) & (z < 27), "st_ink2")
    elif key == "corvid":                                         # wings folded over the shoulder
        for i in range(3):
            tip = 25 - i * 2.4 + (np.floor(X + i) % 3) * 0.9
            s = (ax < 4) & (y > 5) & (y < 9.2 + i * 0.7) & (z > tip) & (z < 28.4 - i * 2.2)
            put(m, s, main if i % 2 else main2)
            put(m, s & (z < tip + 1), "heat_blue")
        if sg > 0:
            put(m, (np.abs(X) < 1) & (y > 8) & (z > 26), "orange", only_solid=True)
    elif key == "foxfire":
        s = cap(23, 28, 3, 10)
        put(m, s, main)
        put(m, s & (z < 24), trim)
        for dx, h in ((-2, 2), (0, 3)):                   # a lick of cold flame
            put(m, (X > dx) & (X < dx + 1) & (y > 7) & (y < 8) & (z > 27) & (z < 28 + h), "helix_cyan" if h < 3 else glow)
        if sg > 0:
            put(m, s & (y > 9) & (ax < 1), "orange", only_solid=True)
    elif key == "static":
        s = cap(24, 28, 3, 10)
        put(m, s, main2)
        put(m, s & (z < 25), "neon_pink2" if sg < 0 else "neon_cyan2")
        for x0 in (-2, 1):
            put(m, (X > x0) & (X < x0 + 1) & (y > 7) & (y < 8) & (z > 27) & (z < 30), "steel")
        if sg > 0:
            put(m, s & (y > 9) & (z > 25), "orange", only_solid=True)
    elif key == "cobra":
        for i in range(2):
            s = cap(25 - i * 2.6, 28.5 - i * 2.6, 4, 9.6 + i)
            put(m, s, main if i else main2)
            put(m, s & (z < 26 - i * 2.6), trim)
        if sg > 0:
            put(m, cap(25, 28.5, 4, 9.6) & (ax < 1) & (z > 26), "orange", only_solid=True)
    elif key == "mako":                                           # smooth, drawn back to a point
        s = (X < 4) & (X > -8 + (28 - z) * 0.9) & (y > 5) & (y < 10.4 - np.clip(-X - 1, 0, 9) * 0.45) & (z > 22 + np.clip(-X, 0, 9) * 0.5) & (z < 28.4) & ~((X > 3) & (y > 9)) & ~((z > 27.4) & (y > 9))
        put(m, s, main)
        put(m, s & (z < 23 + np.clip(-X, 0, 9) * 0.5), trim)
        if sg > 0:
            put(m, s & (ax < 1) & (z > 25), "orange", only_solid=True)
    elif key == "widow":
        s = cap(22, 28.4, 3.6, 10) & (np.hypot(X, z - 25) < 4)
        put(m, s, "st_ash")
        put(m, s & (np.abs(X) < 1) & (z > 25), trim if sg < 0 else "orange", only_solid=True)
        put(m, s & (z < 23), trim)


# ------------------------------------------------------------------- legs


def hose(m, f, key, d):
    main, main2, trim, glow, cloth, coat = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["coat"]
    gap = f.gap()
    for l in f.legs:
        x, y, z = l.foot
        put(m, l.band(0, 14.5) & gap, cloth)
        put(m, (l.band(0.5, 8.2, g=1) & gap) | f.boot(l, g=0, toe=2), cloth)      # over the bare suit's boots
        shin = d["main"] if key != "mirage" else "glass"
        put(m, f.boot(l, toe=2), main2 if key != "mirage" else "st_ash")
        put(m, f.boot(l) & (Z < z + 1), "st_ink2")
        front = l.band(1.5, 9, g=1, u0=1.0) & gap
        if key == "shade":
            put(m, front & (np.abs(l.W) < 0.5 + (l.Q - 1) * 0.35), shin)
            put(m, l.band(8, 11, g=2, u0=1.4) & (np.abs(l.W) < 1.6) & gap, main)
            put(m, l.band(8, 9, g=2, u0=1.4) & (np.abs(l.W) < 1.6) & gap, trim)
            put(m, l.band(10.5, 13.8, g=1, w0=0) & (l.Q > 11 + np.abs(l.U) * 0.8) & gap, main)
            put(m, l.band(10.5, 13.8, g=1, w0=0) & (np.abs(l.Q - 11.8 - np.abs(l.U) * 0.8) < 0.6) & gap, trim)
            put(m, l.band(3, 4, g=1) & gap, trim)
        elif key == "nightblade":
            put(m, l.band(8, 14, g=1, w0=-1) & gap, main)
            for q in range(2, 8):
                put(m, l.band(q, q + 1, g=q % 2) & gap, "st_ash" if q % 2 else "st_ink")
            put(m, l.band(7.6, 9, g=1) & gap, main2)
            put(m, l.band(4, 9, g=2, u0=1.4) & (np.abs(l.W) < 1.6) & gap, trim)
            if l.side < 0:                                        # throwing knives on the thigh
                put(m, l.band(10, 13, g=2, w0=0) & (np.floor(l.U) % 2 == 0), "steel")
                put(m, l.band(12, 13, g=2, w0=0), "st_ink")
        elif key == "nightjar":
            put(m, l.band(7, 14, g=0) & gap, main)
            put(m, l.band(1, 7, g=1) & gap, main2)
            put(m, l.band(6, 7, g=1) & gap, trim)
            put(m, l.band(7.6, 10.6, g=1, u0=1.0) & gap, "st_ash")
            put(m, l.band(10, 13.4, g=2, w0=0) & (np.abs(l.U) < 2) & gap, "st_ink" if l.side < 0 else "olive")
            put(m, l.band(11, 12, g=1) & gap, "st_ink2")
        elif key == "mirage":
            put(m, front, "st_ash")
            put(m, front & (np.abs(l.W) < 1), "helix_cyan")
            put(m, l.band(7.6, 10.4, g=1, u0=1.0) & gap, "st_haze")
            n = (np.floor(X) * 7 + np.floor(Y) * 13 + np.floor(Z) * 5) % 8 / 8.0
            low = l.band(1, 8.2, g=1) & gap & (l.U < 1)
            thigh = l.band(8, 14.5) & gap & (l.U < 1)
            put(m, (low | thigh) & (n < 0.3), "st_ash")
            put(m, (low | thigh) & (n < 0.1), "helix_cyan")
        elif key == "mantis":
            put(m, l.band(2, 7.6, g=1) & gap, main)
            put(m, l.band(2, 3, g=1) & gap, trim)
            put(m, l.band(7.6, 10, g=1, u0=1.0) & gap, trim)
            put(m, l.band(8, 11.5, g=4, u0=1.4) & (np.abs(l.W) < 1) & (l.U < l.hu + 1 + (l.Q - 8)) & gap, main2)      # a knee thorn, up
            put(m, l.band(10.5, 14, g=1, w0=0) & gap, main)
            put(m, l.band(3, 7, g=3, u1=-1) & (np.abs(l.W) < 1) & (np.floor(l.Q) % 2 == 1) & gap, trim)
        elif key == "revenant":
            put(m, l.band(1, 8, g=1) & gap, main)
            put(m, l.band(1, 8, g=2, u0=1.4) & (np.abs(l.W) < 1) & gap, "ivory")
            put(m, l.band(7.6, 10, g=2, u0=1.4) & (np.abs(l.W) < 2) & gap, "ivory2")
            put(m, l.band(10, 13.6, g=1, u0=1.4) & (np.abs(l.W) < 1) & gap, "ivory")
            put(m, f.boot(l, toe=2) & (X > x + 3) & (np.floor(Y) % 2 == 0), "ivory2")
        elif key == "corvid":
            put(m, l.band(1, 8.4, g=1) & gap, "bark2")
            put(m, l.band(7.4, 8.4, g=1) & gap, "bark")
            for q in (3, 5):
                put(m, l.band(q, q + 1, g=1) & gap & (l.U > 0), trim)
            put(m, l.band(8, 14.4) & gap, main)
        elif key == "foxfire":
            put(m, l.band(7, 14, g=1) & gap, coat)                # loose trousers, bound shins
            for q in range(1, 7):
                put(m, l.band(q, q + 1, g=q % 2 if q < 6 else 1) & gap, main if q % 2 else main2)
            put(m, l.band(6.6, 7.6, g=1) & gap, trim)
        elif key == "static":
            put(m, l.band(1, 8, g=1) & gap, main2)
            put(m, l.band(7, 8, g=1) & gap, "neon_pink2" if l.side < 0 else "neon_cyan2")
            put(m, l.band(1, 2, g=1) & gap, "neon_pink2" if l.side < 0 else "neon_cyan2")
            put(m, l.band(8, 14, w0=0.8) & (np.abs(l.U) < 1) & gap, glow if l.side > 0 else "neon_pink")
            put(m, l.band(8, 10.5, g=1, u0=1.0) & gap, "steel")
        elif key == "cobra":
            put(m, l.band(1, 8.4, g=1) & gap, main)
            for q in (2, 4, 6, 8, 10, 12):                        # belly bars down the front
                put(m, l.band(q, q + 1, g=1 + (q == 8), u0=1.0) & (np.abs(l.W) < 1.6) & gap, trim)
            put(m, l.band(9, 13.6, g=1, w0=0) & gap & (np.floor(l.Q) % 2 == 0), main2)
        elif key == "mako":
            put(m, l.band(1, 9, g=1) & gap, main)
            put(m, l.band(1, 9, g=1, u0=1.0) & (np.abs(l.W) < 1.6) & gap, trim)
            b2 = -l.U - l.hu
            put(m, l.band(1, 9, g=5, u1=0, corner=False) & (np.abs(l.W) < 1) & (b2 > 0) & (b2 < 1 + (l.Q - 2) * 0.55) & (l.Q > 3) & (l.Q < 8) & gap, main)
            put(m, l.band(10, 13.6, g=1, w0=0) & gap, main2)
        elif key == "widow":
            put(m, l.band(1, 8.4, g=1) & gap, main)
            for q in (2, 4.5, 7.2):
                put(m, l.band(q, q + 1, g=1) & gap, trim)
            put(m, l.band(7.4, 11, g=2, u0=1.4) & (np.abs(l.W) < 1.6) & gap, "st_ash")
            put(m, l.band(10.4, 13.6, g=1, w0=0) & gap, "st_ash")
        if key in gear().LEG:
            gear().LEG[key](m, f, l, gap)
    put(m, f.torso(12.9, 15), cloth, only_empty=True)


# ----------------------------------------------------------------- helmets


def skull(m, mat, top=38, hy=5):
    """A closed head, a little narrower than a battle helmet."""
    s = (X > -5) & (X < 5) & (AY < hy) & (Z > 28) & (Z < top)
    s &= ~((np.abs(X) > 4) & (AY > hy - 1)) & ~((Z > top - 1) & ((np.abs(X) > 4) | (AY > hy - 1)))
    s &= ~((Z < 31) & ((X < -4) | (AY > hy - 1)))
    put(m, s, mat)


def helm(m, key, d):
    main, main2, trim, glow, cloth, coat = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["coat"]
    p = pal(d)
    if key == "shade":                    # a cowl drawn out to a beak, and nothing under it but two eyes
        skull(m, "st_ink2", hy=4)
        lip = 5.6 + np.clip(3 - AY, 0, 3) * 1.0                    # how far the brow juts out
        top = 41.6 - np.clip(AY - 1, 0, 9) * 0.8 - np.clip(-X - 1, 0, 9) * 0.35 - np.clip(X - 2, 0, 9) * 0.55
        hood = (X > -7) & (X < lip) & (AY < 6) & (Z > 27) & (Z < top) & ~((AY > 5) & (X < -6))
        face = (X > -2) & (AY < 4.0 - np.clip(31 - Z, 0, 3) * 0.5) & (Z < 37.2 - AY * 0.3)
        hood &= ~face & ~((X > 4.5 - np.clip(34 - Z, 0, 9) * 0.45) & (Z < 36))
        put(m, hood, coat)
        fr = hood & ~np.roll(hood, -1, 0)                          # the lining shows only along the very edge
        put(m, fr & (X > 0) & (AY < 5.1) & (Z < 38.6) & (Z > 28), trim)
        seg(m, (-6, 0, 38.5), (-8.5, 0, 36.5), 1.3, coat)           # the hood's point, fallen back
        seg(m, (-8.5, 0, 36.5), (-9, 0, 34), 1.0, coat)
        seg(m, (-9, 0, 34), (-9, 0, 33), 0.9, "orange")
        m.box(3, -3, 28, 5, 3, 33, main)                           # the mask, a keel down the middle
        m.box(5, -1, 28, 6, 1, 33, main)
        art(m, "front", 36, mirror(("G...", ".GG.", "....")), p)
        art(m, "front", 32, mirror(("...M", "...M")), p)
        art(m, "back", 38, mirror(("....", "..TT", "...T", "...T", ".TTT", "...T", "..TT", "...T")), p)
    elif key == "nightblade":             # a wrapped head, a steel brow and a crescent on it
        skull(m, main)
        put(m, (np.floor(Z + X * 0.25 + Y * 0.15) % 2 == 0) & (Z < 38), main2, only_solid=True)
        art(m, "front", 35, mirror((".KKKK", ".KGGK")), p)
        put(m, (X < 5) & (X > 4) & (AY > 1) & (AY < 3) & (Z > 33) & (Z < 34), glow)
        m.box(4, -4, 28, 6, 4, 32, main2)                          # cloth over nose and mouth
        m.box(5, -1, 29, 7, 1, 33, main)
        m.box(4, -5, 35, 6, 5, 37, trim)                           # brow plate
        sym(m, 2, 5, 33, 5, 6, 37, "st_ash")
        m.box(6, -1, 35, 7, 1, 37, "gold")
        for a, b, r in (((6, 1, 37), (6, 5, 38.5), 1.0), ((6, 5, 38.5), (5, 7.5, 41), 0.95), ((5, 7.5, 41), (3.5, 7.5, 44), 0.75)):
            seg(m, a, b, r, "bare_metal")
        put(m, (X < -4) & (Z > 34) & (Z < 36), trim, only_solid=True)            # the knot, two ends down
        m.box(-7, -2, 33, -5, 2, 36, main)
        m.box(-8, -1, 34, -6, 1, 35, trim)
        for sg, z in ((1, 25), (-1, 28)):
            seg(m, (-6.5, sg * 1.5, 34), (-8, sg * 2.5, z), 0.9, main2 if sg > 0 else main, mirror=False)
        art(m, "back", 32, mirror((".DDDD", ".....", ".DDDD")), p)
        m.box(-3, -1, 37, 3, 1, 39, "orange", only_solid=True)
    elif key == "nightjar":               # four green tubes on a high-cut helmet
        skull(m, "st_ink2")
        q = (np.abs(X + 0.5) < 5.6) & (AY < 6) & (Z > 34) & (Z < 40) & ~((np.abs(X + 0.5) > 4.5) & (AY > 5)) & ~((Z > 39) & ((np.abs(X + 0.5) > 4) | (AY > 4))) & ~((Z > 38) & ((np.abs(X + 0.5) > 5) | (AY > 5)))
        put(m, q, coat)
        put(m, q & (Z < 35), main2)
        put(m, q & (AY > 5) & (np.abs(X) < 3) & (Z > 35) & (Z < 37), "st_ash")      # side rails
        m.box(-1, -1, 40, 2, 1, 41, "st_ink")
        m.box(4, -2, 36, 7, 2, 39, "st_ink")                    # the arm it swings on
        for y, x1 in ((0, 9), (3, 8)):                             # each a square barrel with a lens let into it
            sym(m, 4, y, 32, x1, y + 4, 36, "st_ink2")
            sym(m, x1 - 1, y + 1, 33, x1, y + 3, 35, glow)
            sym(m, x1 - 1, y + 1, 35, x1, y + 3, 36, "st_ash")
        m.box(4, -1, 32, 9, 1, 36, 0)
        m.box(4, -1, 33, 6, 1, 37, "st_ink")
        m.box(4, -5, 35, 6, 5, 37, "st_ink")
        m.box(4, -3, 28, 7, 3, 32, main2)                          # breather
        sym(m, 6, 0, 29, 8, 2, 31, "st_ash")
        m.box(7, -1, 29, 8, 1, 30, "st_ink2")
        sym(m, -2, 4, 29, 2, 7, 34, "st_ash")                    # headset
        sym(m, -1, 6, 30, 1, 7, 33, trim)
        m.box(2, 6, 29, 6, 7, 30, "st_ink2")
        m.box(-7, -3, 34, -5, 3, 38, "st_ink")                  # battery behind
        art(m, "back", 38, mirror(("ggg", "gKK", "gKG", "ggg")), p)
        sym(m, -6, 3, 29, -3, 4, 34, "st_ink")
        m.box(-4, -1, 39, -1, 1, 40, "orange", only_solid=True)
    elif key == "mirage":                 # a blank wedge of mirror glass, one lit line
        skull(m, "st_haze", top=39)
        w = np.interp(Z, (28, 32, 36, 39), (2, 4, 4.6, 4))
        x1 = np.interp(Z, (28, 31, 35, 39), (5, 7.5, 6.6, 4)) - np.clip(AY - 1, 0, 9) * 0.55
        g = (X > 2) & (X < x1) & (AY < w) & (Z > 28) & (Z < 38.5)
        put(m, g, "glass")
        art(m, "front", 36, mirror(("G...", "GGG.", ".GG.")), p)
        sym(m, 5, 1, 36, 6, 3, 37, "helix_cyan", only_solid=True)
        for sg in (1, -1):                                         # fins swept back off the temples
            y = Y * sg
            s = (y > 4) & (y < 6) & (X < 2) & (X > -9) & (Z > 33 - X * 0.25) & (Z < 37 - X * 0.45) & (Z < 41.5)
            s &= ~((y > 5) & (X < -6))
            put(m, s, "st_haze2")
            put(m, s & (Z < 34.1 - X * 0.25), "helix_cyan")
        put(m, (X < 0) & (AY < 4) & (Z < 31), "st_ash", only_solid=True)
        art(m, "back", 38, mirror(("..WW", ".WWG", ".WWG", "WWWG", "WWWG", ".MMG", "..sG")), p, out=1)
        art(m, "side", 32, ("..sMMM....", "...ssM....", "....ss...."), p)
        m.box(-4, -1, 38, 3, 1, 40, "orange", only_solid=True)
    elif key == "mantis":                 # a three-cornered insect head: great slanted eyes, jaws, feelers
        w = np.interp(Z, (27, 30, 34, 37, 39), (2, 3.4, 5.4, 6, 4.6))
        s = (X > -5 + np.clip(Z - 36, 0, 9) * 0.6) & (X < 5.6 - np.abs(Z - 33) * 0.18) & (AY < w) & (Z > 27) & (Z < 39.5) & ~((X < -4) & (AY > w - 1.5))
        put(m, s, main)
        put(m, s & (AY < 1) & (Z > 34), main2)
        for sg in (1, -1):                                         # eyes
            c = ((X - 3.0) / 3.0) ** 2 + ((Y * sg - 4.6 - (Z - 35.5) * 0.35) / 1.9) ** 2 + ((Z - 35.5) / 3.3) ** 2
            put(m, c < 1, "neon_pink2")
            put(m, (c < 1) & (Z > 36.9), "neon_pink")
            put(m, (c < 1) & (Z < 34), "st_ink2")
        art(m, "front", 33, mirror(("..TT", "...T")), p)
        for a, b, r, c in (((4, 2.5, 31), (7, 3, 28.5), 1.0, main2), ((7, 3, 28.5), (8, 1.2, 27), 0.7, "st_acid"),
                           ((3, 1.6, 39), (0, 4, 43), 0.7, main2), ((0, 4, 43), (-6, 6, 45), 0.7, main2), ((-6, 6, 45), (-9, 6.5, 44), 0.7, "st_acid")):
            seg(m, a, b, r, c)
        for i, z in enumerate((37, 35, 33, 31, 29)):               # plates down the back of the neck
            put(m, (X > -7 + (i == 0)) & (X < -3) & (AY < 3.2 - i * 0.2) & (Z > z - 1) & (Z < z + 1), main if i % 2 else trim)
            put(m, (X > -8 + (i == 0)) & (X < -4) & (AY < 1) & (Z > z) & (Z < z + 1), trim)
        m.box(-3, -1, 38, 2, 1, 40, "orange", only_solid=True)
    elif key == "revenant":               # a dead man's face in a ragged hood
        skull(m, "st_ink2", hy=4)
        lip = 5.5 + (AY < 2) * 1.0
        top = 41 - np.clip(AY - 2, 0, 9) * 0.7 - np.clip(-X - 2, 0, 9) * 0.3
        hood = (X > -7) & (X < lip) & (AY < 6) & (Z > 27 + (np.floor(np.where(AY < 4, Y, X)) % 3) * 0.7) & (Z < top) & ~((AY > 5) & (X < -6))
        hood &= ~((X > -2) & (AY < 4) & (Z < 38)) & ~((X > 3.5) & (Z < 34)) & ~((X > 4.5) & (Z < 36))
        put(m, hood, coat)
        put(m, hood & (X > 1) & (AY < 5.1) & (Z < 39.1), "st_ash")
        m.box(3, -4, 32, 5, 4, 38, "ivory")
        m.box(3, -3, 28, 5, 3, 32, "ivory2")
        art(m, "front", 38, mirror(("iIII", "IIII", "KKKI", "KGGI", "KKKI", "iIIK", ".iII", ".IKI", ".KKK", ".IKI")), pal(d, K="st_ink2"))
        m.box(5, -4, 36, 6, 4, 37, "ivory")                        # a heavy brow
        m.box(5, -3, 31, 6, -2, 33, "ivory")
        m.box(5, 2, 31, 6, 3, 33, "ivory")
        put(m, (X > 5) & (AY < 1) & (Z > 36) & (Z < 37), "ivory2", only_solid=True)
        art(m, "back", 38, mirror((".....", "....i", "...ii", "....i", "...ii", "....i", "...ii")), p)
        seg(m, (-6, 0, 37), (-9, 0, 33), 1.2, coat)
        seg(m, (-9, 0, 33), (-9.5, 0, 29), 0.9, "st_ink")
        art(m, "front", 38, ("..O.....", "..O.....", "........", "........", "........", "..O.....", "..O....."), {"O": "orange"})
    elif key == "corvid":                 # a plague doctor: a bone beak under a wide black hat
        skull(m, main2, hy=4.6)
        for a, b, r in (((4, 0, 33), (8, 0, 32.4), 2.5), ((8, 0, 32.4), (11.5, 0, 30.5), 1.7), ((11.5, 0, 30.5), (13.5, 0, 28), 1.0)):
            seg(m, a, b, r, "ivory2", mirror=False)
        put(m, (X > 5) & (AY < 1) & (Z > 33.4), "ivory", only_solid=True)
        put(m, (X > 6) & (np.abs(Z - 31.8 + (X - 8) * 0.35) < 0.6) & (m.g != 0) & (AY > 1.4), "fabric_oat2")
        for sg in (1, -1):                                        # round lenses in brass
            q = np.hypot(Y - 2.6 * sg, Z - 35.8)
            put(m, (X > 3) & (X < 6) & (q < 2.1), trim)
            put(m, (X > 4) & (X < 6) & (q < 1.2), glow)
        rad = np.hypot(X + 0.5, Y)
        brim = (rad < 8.8) & (Z > 38 - (rad > 7.6) * (X < 4)) & (Z < 39.2 - (rad > 7.6) * (X < 4))
        put(m, brim, main2)
        put(m, brim & (rad > 7.8), main)
        put(m, (rad < 5.4) & (Z > 37) & (Z < 43), main2)
        put(m, (rad < 5.4) & (Z > 39) & (Z < 40.2), "orange")
        put(m, (rad < 4.2) & (Z > 42) & (Z < 44), main2)
        for i, z in enumerate((36, 33.5, 31)):                    # feathers down the nape
            q = (X < -3) & (X > -6.5 - (i == 2) * 0.6) & (AY < 4.6) & (Z < z) & (Z > z - 3 + (np.floor(Y + i) % 2))
            put(m, q, main if i % 2 else main2)
            put(m, q & (Z < z - 2 + (np.floor(Y + i) % 2)), "heat_blue")
    elif key == "foxfire":                # a white fox mask, tall ears
        skull(m, coat)
        x1 = np.interp(Z, (28, 30, 32, 34, 38), (6, 8.6, 8.6, 6.4, 5.4)) - np.clip(AY - 1, 0, 9) * 0.9
        w = np.interp(Z, (28, 31, 35, 38), (1.6, 3.4, 5.1, 5.1))
        mask = (X > 2) & (X < np.maximum(x1, 4.6 * (Z > 33))) & (AY < w) & (Z > 28) & (Z < 38.4)
        put(m, mask, main)
        put(m, (X > 7) & (AY < 1) & (Z > 31) & (Z < 33), "st_ink2", only_solid=True)
        art(m, "front", 37, mirror((".....", ".....", "KKK..", ".KGG.", "...K.")), pal(d, K="st_ink2"))
        art(m, "front", 32, mirror(("TT...", ".TT..")), p)        # whisker marks
        for sg in (1, -1):
            y = Y * sg - 3.4
            h = 38 + (3.0 - np.abs(y - 0.6) * 1.0) * 3.0
            ear = (X > -2) & (X < 2) & (np.abs(y - 0.4) < 2.6) & (Z > 36) & (Z < h)
            put(m, ear, main)
            put(m, ear & (Z > 43.4), "st_ink2")
            put(m, ear & (X > 1) & (np.abs(y - 0.5) < 1.1) & (Z < 43) & (Z > 38), trim)
        art(m, "back", 38, mirror((".....", "...II", "..II.", "...II", "....I", "...II", "..I..")), p)
        put(m, (X < -4) & (X > -7) & (AY < 2) & (Z > 34) & (Z < 36.5), "orange")          # the cord that ties it on
        for sg in (1, -1):
            seg(m, (-6.5, sg * 1, 34.5), (-7, sg * 2.6, 28), 0.8, "orange", mirror=False)
    elif key == "static":                 # a rider's helmet, a sound wave for a face, a crest of light
        skull(m, main, top=39)
        g = (X > 2) & (X < 6.6 - np.clip(AY - 2, 0, 9) * 0.6) & (AY < 5) & (Z > 31) & (Z < 37)
        put(m, g, "st_ink2")
        art(m, "front", 37, ("..........", "...P...G..", ".P.PP.PG.G", "PPPPPGGGGG", ".P.PP.PG.G", "...P...G.."), pal(d, P="neon_pink"))
        m.box(4, -3, 28, 7, 3, 31, main2)
        for y in (-2, 0, 2):
            m.box(6, y - 0.5, 28, 7, y + 0.5, 30, "st_ink2")
        sym(m, -2, 5, 32, 2, 6, 36, main2)
        sym(m, -1, 5, 33, 1, 6, 35, "neon_cyan2")
        for i, x in enumerate(range(-7, 5, 2)):                   # blades of light, pink to cyan
            h = (3.0, 5.0, 6.5, 7.5, 6.5, 4.5)[i]
            lean = (Z - 38) * 0.45
            q = (X + lean > x) & (X + lean < x + 2) & (AY < 1) & (Z > 36 - (i == 0) * 3) & (Z < 38.5 + h)
            put(m, q, ("neon_cyan2", "neon_cyan2", "neon_violet", "neon_violet", "neon_pink", "neon_pink")[i])
        put(m, (AY > 1) & (AY < 2) & (Z > 38) & (np.abs(X) < 4), "orange", only_solid=True)
        art(m, "back", 36, mirror(("..KK", ".KPP", ".KGG", ".KPP", "..KK")), pal(d, P="neon_pink2", G="neon_cyan2", K="st_ash"))
    elif key == "cobra":                  # a cobra reared to strike: a wide hood behind a snake's head
        skull(m, main, hy=4)
        w = np.interp(Z, (25, 28, 32, 36, 40, 42), (4.5, 7, 10, 10.4, 7.5, 4))
        hood = (X > -5) & (X < -1) & (AY < w) & (Z > 25.5) & (Z < 42) & ~((X < -4) & (AY > w - 2))
        put(m, hood, main)
        front = hood & (X > -2)
        put(m, front & (AY < w - 1.3) & (np.floor(Z) % 3 != 0), "ochre2")
        put(m, front & (AY < w - 1.3) & (np.floor(Z) % 3 == 1), trim)
        rim = hood & (AY > w - 1.3)
        put(m, rim, main2)
        x1 = np.interp(Z, (32, 34, 36, 38, 40), (6.5, 9.4, 8.6, 6, 2))
        head = (X > -4) & (X < x1) & (AY < 4.6 - np.clip(X - 3, 0, 9) * 0.32) & (Z > 32.6) & (Z < 40)
        put(m, head, main)
        put(m, head & (Z > 39) & (AY < 2), main2)
        put(m, head & ((np.floor(X) + np.floor(Y)) % 3 == 0) & (Z > 36), main2)
        for sg in (1, -1):                                        # eyes under a ridge, fangs
            y = Y * sg
            put(m, (X > 3) & (X < 7.4) & (y > 2.0) & (y < 5) & (np.abs(Z - 36 - (6 - X) * 0.3) < 1.0), glow, only_solid=True)
            put(m, (X > 2) & (X < 7.6) & (y > 2) & (y < 5) & (Z > 37) & (Z < 38.4), "gold")
            put(m, (X > 6) & (X < 8) & (y > 1) & (y < 2) & (Z > 29.5) & (Z < 33), "ivory")
        put(m, (X > 3) & (X < 5) & (AY < 3.4) & (Z > 28) & (Z < 33), "st_ink2")
        m.box(4, -3, 28, 7, 3, 30, main2)                         # the lower jaw
        m.box(6, -3, 29, 7, 3, 30, trim)
        art(m, "back", 40, mirror(("...TTTT..", "..T....T.", ".T..GG..T", ".T..GG..T", "..T....T.", "...TTTT..", "........T", ".......T.", "........T")), p)
        put(m, (X > -3) & (X < 3) & (AY < 1) & (Z > 39), "orange", only_solid=True)
    elif key == "mako":                   # a shark, its jaws open round the visor
        skull(m, main, hy=5)
        x1 = np.interp(Z, (34, 35.5, 38, 40), (7.6, 10.4, 7.5, 2))
        snout = (X > -4) & (X < x1) & (AY < 5 - np.clip(X - 4, 0, 9) * 0.45) & (Z > 34.4) & (Z < 40)
        put(m, snout, main)
        put(m, snout & (Z < 35.5), trim)
        put(m, (X > 3) & (X < 5) & (AY < 4) & (Z > 29) & (Z < 34.4), "st_ink2")
        put(m, (X > 4) & (X < 5) & (AY < 4) & (AY > 0.9) & (Z > 32) & (Z < 33), glow)
        jaw = (X > 1) & (X < 7.4 - np.clip(AY - 2, 0, 9) * 0.6) & (AY < 5) & (Z > 27.6) & (Z < 30)
        put(m, jaw, trim)
        for zlo, zhi, fx in ((33, 34.5, 7.6), (30, 31.3, 7.0)):   # teeth, above and below
            ring = (X > 2) & (X < fx - np.clip(AY - 2, 0, 9) * 0.6) & (AY < 5) & ((X > fx - 1.4 - np.clip(AY - 2, 0, 9) * 0.6) | (AY > 4)) & (Z > zlo) & (Z < zhi)
            put(m, ring & (np.floor(np.where(AY > 4, X, Y)) % 2 == 0), "ivory")
        for sg in (1, -1):
            put(m, (X > 3) & (X < 5) & (Y * sg > 3) & (Y * sg < 6) & (Z > 36.6) & (Z < 38), "st_ink2", only_solid=True)
            for x0 in (-4, -2, 0):
                put(m, (X > x0) & (X < x0 + 1) & (Y * sg > 4) & (Z > 30) & (Z < 34), "war_red2", only_solid=True)
        fin = (AY < 1) & (Z > 38) & (Z < 39.5 + (3 - X) * 1.05) & (Z < 48) & (X > -7 + np.clip(Z - 40, 0, 9) * 0.1) & (X < 3)
        put(m, fin, main)
        put(m, fin & (Z > 45), main2)
        put(m, fin & (Z > 40) & (Z < 41.2), "orange")
        art(m, "back", 37, mirror(("..TT", ".T..", "..TT", ".T..", "..TT")), p)
    elif key == "widow":                  # a spider: a smooth head and eight red eyes
        c = ((X + 0.2) / 6.4) ** 2 + (Y / 5.7) ** 2 + ((Z - 34.2) / 6.2) ** 2
        put(m, (c < 1) & (Z > 28), main)
        put(m, (X > -4) & (X < 4) & (AY < 4) & (Z > 27) & (Z < 30), main2)
        art(m, "front", 39, mirror(("..G..", ".....", "G.GG.", "..GG.", ".....", ".G...")), p)
        for a, b, r, col in (((4.5, 1.6, 31), (7.5, 2.4, 29.5), 1.1, "st_ash"), ((7.5, 2.4, 29.5), (7.5, 1.2, 26.8), 0.8, "ivory2")):
            seg(m, a, b, r, col)
        art(m, "back", 39, mirror(("....G", "...GG", "....G", "....G", "...GG", "..GGG")), pal(d, G="war_red2"))
        put(m, (X > -3) & (X < 3) & (AY < 1) & (Z > 39), "orange", only_solid=True)
    if key in gear().HELM:
        gear().HELM[key](m, d)
