"""Attachments for personal guns: sights, muzzles and what hangs under the
barrel. Each is a small model of its own in the guns' voxels (guns.py draw());
the game sets it onto a gun's own model (godot/src/onfoot/gun_mods.gd), so any
of them fits any gun, in the hands, on the back, on a wall and in a shop.

    python3 art/voxel/pipeline/gun_mods.py            rewrites gun_mods.json

The two "orange" materials are the house colours: they turn into the livery of
the gun it is fitted to (LIVERY).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import armoury as AR  # noqa: E402
import gun_houses as H  # noqa: E402
import guns as G  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
A, A2 = "orange", "orange2"
INK = {"A": (A, 5), "a": (A, 3), "B": (A2, 5), "b": (A2, 3), "O": (A, 7), "P": (A2, 7), "f": ("gunmetal2", 5), "F": ("gunmetal2", 7), "h": ("gunmetal", 3),
       "H": ("gunmetal", 5), "J": ("gunmetal", 7), "s": ("steel", 3), "S": ("steel", 5), "T": ("steel2", 7), "t": ("steel2", 5), "u": ("steel2", 3),
       "k": ("dark", 3), "K": ("dark", 5), "i": ("ivory", 3), "I": ("ivory", 7), "v": ("ivory2", 5), "w": ("bare_metal", 1)}


def art(rows, at, **ink):
    """at: the cell (x, z from the bottom) that sits on the gun's mount."""
    s = G.draw(rows, "", (0, 0), 0, **dict(INK, **ink))
    s.at = at
    return s


# ------------------------------------------------------------------- sights
# at: the middle of the foot, which stands on top of the receiver


def spark():
    """Spark sight: a hooded pane with one red dot hanging in it."""
    s = art("""
....AAAA
...AA..A
..A....A
KKKKKKKK
.kk..kk.
""", (4, 0))
    s.box(5, 6, 2, 5, 3, "glass").box(5, 6, 3, 4, 1, "neon_red")
    s.box(3, 7, 2, 4, 5, None)                                # open at the sides
    s.box(6, 7, 2, 5, 5, A).box(6, 7, 2, 4, 3, "glass").box(6, 7, 3, 4, 1, "neon_red")
    s.box(1, 3, 2, 3, 3, "gunmetal")
    return s


def hunter():
    """Hunter scope: short and fat, a tall dial, shell loops on the side."""
    return art("""
.....hh.....
....KAAK....
ffHHHHHHHAAF
qfHkHHHkHAAx
ffHHHHHHHAAF
...hh..hh...
...kk..kk...
""", (5, 0), x=("gunmetal2", 7, "neon_cyan", 3), q=("gunmetal2", 5, "glass", 3))


def farglass():
    """Farglass: a scope as long as a forearm, two banded bells and three
    dials, the front lens hooded."""
    s = art("""
........ss..........
ff.....hAAh.....FFFF
fffAhhhhHHhhhhAFFFFF
qfqAhkhhHHhhkhAFFFFx
fffAhhhhHHhhhhAFFFF.
ff...h.hAAh.h...FF..
.....hh....hh.......
.....kk....kk.......
""", (9, 0), x=("gunmetal2", 7, "neon_cyan2", 5), q=("gunmetal2", 5, "neon_cyan2", 3))
    s.box(8, 10, 3, 5, 9, "steel")                            # the side dials
    return s


def owl():
    """Owl eye: a night sight with an owl's brow and lit eyes all round."""
    s = art("""
.A......A.
.AA....AA.
.JAAAAAAJ.
.JaaJaaJJJ
.JaxaaxaJi
.JaaJaaJJ.
..JJJJJJ..
..kk..kk..
""", (5, 0), a=(A2, 9), x=("neon_amber", 9), i=("ivory", 3))
    s.box(0, 10, 6, 8, 3, None)                               # the ears stand apart
    for y in (2, -2):
        s.box(8, 10, 3, 6, 3, A2, y).box(9, 11, 4, 5, 1, "neon_amber", y)
    return s


# ------------------------------------------------------------------ muzzles
# at: the back of the bore, which goes onto the front of the barrel


def hush():
    """Hush silencer: a long ribbed can with the maker's band round it."""
    return art("""
.fffffffffff.
fFFfFfFfAAFFf
uFFfFfFfAAFFk
fFFfFfFfAAFFf
.fffffffffff.
""", (0, 2), k=("gunmetal2", 5, "dark", 3))


def longbarrel():
    """Long barrel: a fluted sleeve and a bright new length of steel."""
    return art("""
............h..
.AA........hh..
AAAsSsSsSsSsHH.
BBBSSSSSSSSSHHk
AAAsSsSsSsSsHH.
.AA.........h..
""", (0, 2), k=("gunmetal", 3, "dark", 1))


def howler():
    """Howler brake: an iron skull that screams the gas out sideways, so the
    gun stays down."""
    s = art("""
.IIIII...
IIIIIII..
IIKKIII..
uIKKIIKi.
IIIIIIKi.
.vIvIv...
.i.i.i...
""", (0, 3), K=("dark", 9), i=("ivory", 5))
    s.box(6, 9, 2, 5, 3, "gunmetal2").box(7, 9, 3, 4, 1, "dark")
    s.box(0, 1, 1, 6, 7, A)
    return s


def bell():
    """Bell mouth: a flared horn, wide as a fist."""
    return art("""
.......OO
.....SOOO
...sSSTTk
AAuSSTTkk
AAuSSTTkk
AAuSSTTkk
...sSSTTk
.....SOOO
.......OO
""", (0, 4), k=("steel2", 9, "dark", 7), O=(A, 9), T=("steel2", 7))


# ------------------------------------------------------------- under the barrel
# at: the middle of the top, which hangs from the handguard


def post():
    """Post grip: a wrapped wooden handle with a bone cap."""
    return art("""
.KKKK.
..WW..
..aa..
..WW..
..aa..
..WW..
..II..
""", (2, 6), W=("wood_warm2", 3), I=("ivory", 5))


def claw():
    """Talon grip: a raked claw your fingers hook round."""
    return art("""
KKKKKKKK
.HHAAAHH
..HAAAH.
.HAAAH..
.HAAH...
.ii.....
.i......
""", (4, 6), i=("ivory", 3))


def bipod():
    """Bipod: two sprung legs, spread and shod."""
    s = art("""
KKKKK
.hAh.
""", (2, 6))
    big = G.Gun(7, 7)
    big.at = (2, 6)
    big.g[:5, :, 5:7] = s.g[:5, :, :2]
    for n in range(6):
        y = 1 + n * 4 // 5
        for sg in (1, -1):
            for w in (0, 1):                                  # two wide, so each step holds the last
                big.box(1 + n // 3, 4 + n // 3, 5 - n, 6 - n, 1, "steel" if n < 4 else A, max(1, y - w) * sg)
    return big


def lamp():
    """Lamp and laser: a stubby torch with a red eye beside it."""
    s = art("""
.KKKKKK..
fHHHHAAF.
fHkHHAAFx
fHHHHAAF.
""", (3, 3), x=("lamp_white", 3))
    s.box(5, 9, 0, 1, 1, "gunmetal2").box(9, 10, 0, 1, 1, "neon_red")
    return s


MODS = {"spark": ("sight", spark), "hunter": ("sight", hunter), "farglass": ("sight", farglass), "owl": ("sight", owl),
        "hush": ("muzzle", hush), "longbarrel": ("muzzle", longbarrel), "howler": ("muzzle", howler), "bell": ("muzzle", bell),
        "post": ("under", post), "claw": ("under", claw), "bipod": ("under", bipod), "lamp": ("under", lamp)}


# ----------------------------------------------------------- where they go
# For each gun, in its own cells: "sight": (x, z) the foot stands on; "muzzle":
# (x, z of the bore), everything in front of it at that height comes off;
# "under": (x, z) of the row it hangs from. The fourth part is what comes off
# the gun first, boxes of (x0, x1, z0, z1) (its own sight, a rag, a bipod).
# A place a gun hasn't got is left out: a grown gun takes nothing, one with an
# open or silenced muzzle keeps it.

MOUNTS = {
    "pistol": dict(sight=(6, 9, (2, 3, 9, 10), (11, 12, 9, 10)), muzzle=(12, 7), under=(8, 5)),
    "revolver": dict(sight=(10, 12, (17, 18, 12, 13)), muzzle=(17, 9), under=(13, 8)),
    "machpistol": dict(sight=(6, 12, (6, 7, 12, 13)), muzzle=(14, 10)),
    "caromel": dict(sight=(6, 9, (5, 10, 9, 11)), muzzle=(14, 7), under=(9, 5)),
    "smg": dict(sight=(11, 11, (9, 13, 11, 13)), muzzle=(20, 8), under=(17, 6, (16, 19, 5, 6))),
    "rifle": dict(sight=(15, 8, (11, 20, 8, 11)), muzzle=(31, 6), under=(22, 4, (18, 22, 0, 4), (25, 26, 3, 5))),
    "gravedigger": dict(sight=(17, 10, (14, 17, 10, 12)), muzzle=(37, 7), under=(24, 5)),
    "oathkeeper": dict(sight=(7, 10, (0, 3, 10, 11), (11, 15, 10, 11)), muzzle=(16, 7), under=(12, 5)),
    "rampart": dict(sight=(17, 11, (13, 23, 11, 14)), muzzle=(34, 7), under=(21, 5, (20, 22, 0, 5))),
    "avalanche": dict(sight=(15, 13, (11, 20, 13, 15)), muzzle=(28, 9), under=(22, 6)),
    "longbow": dict(sight=(16, 10, (12, 20, 10, 13)), under=(22, 4, (21, 26, 3, 4))),
    "goliath": dict(sight=(16, 12), under=(24, 4, (23, 25, 0, 4))),
    "stubhorn": dict(sight=(10, 9, (6, 9, 9, 10), (14, 15, 9, 10)), muzzle=(15, 6), under=(12, 4, (9, 15, 3, 4))),
    "rivetdog": dict(sight=(10, 14), under=(18, 5, (17, 23, 1, 5))),
    "shotgun": dict(sight=(11, 9, (22, 29, 9, 10)), muzzle=(27, 5), under=(19, 2)),
    "cinderjaw": dict(sight=(13, 12)),
    "flywheel": dict(sight=(10, 10, (7, 12, 10, 13)), under=(17, 5, (15, 21, 0, 5))),
    "highroller": dict(sight=(10, 11, (17, 19, 11, 12)), muzzle=(18, 8), under=(13, 6)),
    "sixkings": dict(sight=(8, 11)),
    "jadefang": dict(sight=(10, 10, (5, 16, 10, 12)), muzzle=(29, 9), under=(19, 6, (22, 24, 5, 8))),
    "dragonmouth": dict(sight=(12, 10, (10, 16, 10, 11)), under=(17, 5, (16, 19, 3, 5))),
    "longodds": dict(sight=(16, 9, (14, 20, 9, 12)), muzzle=(37, 7), under=(19, 4)),
    "whisper": dict(sight=(6, 10, (1, 2, 10, 11)), under=(14, 6)),
    "shroud": dict(sight=(9, 12, (4, 17, 12, 14)), muzzle=(20, 9), under=(17, 7, (16, 21, 3, 7))),
    "harrow": dict(sight=(13, 9, (9, 17, 9, 13)), under=(19, 5)),
    "hex": dict(sight=(9, 14)),
    "nightfall": dict(sight=(13, 11, (5, 17, 11, 14)), under=(23, 5)),
    "knuckle": dict(sight=(5, 10), muzzle=(17, 7)),
    "warhound": dict(sight=(14, 11, (10, 20, 11, 14)), muzzle=(35, 7), under=(23, 6, (21, 29, 2, 6))),
    "ironclad": dict(sight=(11, 10), muzzle=(34, 6)),
    "lmg": dict(sight=(13, 12, (11, 18, 12, 14)), muzzle=(31, 9), under=(23, 7, (19, 30, 2, 7))),
    "cerberus": dict(sight=(13, 11, (9, 18, 11, 14)), under=(16, 5)),
    "arcwelder": dict(sight=(14, 11, (12, 20, 11, 13))),
    "piledriver": dict(sight=(14, 11, (9, 21, 11, 13)), under=(18, 4, (18, 20, 1, 4))),
    "launcher": dict(sight=(18, 11, (17, 21, 11, 12)), under=(18, 5, (16, 20, 0, 5))),
    "sapper": dict(sight=(13, 11, (9, 18, 11, 14)), under=(25, 5, (24, 25, 2, 5))),
    "volt": dict(sight=(5, 10, (3, 4, 10, 11)), under=(9, 5, (7, 12, 4, 5))),
    "echo": dict(sight=(12, 9, (9, 17, 9, 12)), under=(18, 4)),
    "frostline": dict(sight=(11, 13), under=(20, 4, (21, 23, 1, 4))),
    "prism": dict(sight=(16, 9, (12, 21, 9, 12)), under=(22, 4, (21, 23, 3, 4))),
    "coilstorm": dict(sight=(16, 11, (13, 20, 11, 13)), under=(17, 4, (13, 20, 2, 4))),
    "magistrate": dict(sight=(8, 10, (2, 3, 10, 11)), muzzle=(19, 7), under=(11, 6)),
    "verdict": dict(sight=(15, 10, (12, 20, 10, 13)), muzzle=(32, 7), under=(22, 5, (21, 23, 3, 5))),
    "gavel": dict(sight=(15, 10), under=(20, 3)),
    "nightjar": dict(sight=(21, 12), under=(20, 4, (19, 21, 3, 4))),
    "dmr": dict(sight=(15, 8, (10, 23, 8, 12)), muzzle=(36, 5), under=(20, 2)),
    # nobody sells these
    "energy": dict(sight=(11, 9, (4, 15, 9, 10))),
    "arc9": dict(sight=(14, 11), under=(22, 3, (21, 23, 2, 3))),
    "scatterhawk": dict(sight=(10, 13), under=(17, 7)),
    "leech": dict(sight=(9, 10, (5, 16, 10, 12))),
    "maul": dict(sight=(12, 13, (9, 18, 13, 15))),
    "reliquary": dict(sight=(14, 11)),
}
for _k, _v in H.NAMED.items():
    if _v[0] in MOUNTS:
        MOUNTS[_k] = MOUNTS[_v[0]]

# a house's colours on what is fitted to its guns: (light, dark)
LIVERY = {"kessler": ("war_red", "war_red2"), "atlas": ("atlas_green", "atlas_green2"), "rust": ("rust", "rust2"), "gilded": ("gold", "gold2"),
          "umbra": ("umbra_violet", "umbra_black"), "wartech": ("war_red", "war_red2"), "optimus": ("opt_yellow", "opt_yellow2"),
          "helix": ("helix_cyan", "helix_white2"), "corvane": ("corv_gold", "corv_navy"), "relic": ("umbra_violet", "umbra_black")}
OF = {"kessler": "pistol revolver smg gravedigger rifle", "atlas": "oathkeeper rampart longbow avalanche goliath",
      "rust": "stubhorn rivetdog shotgun cinderjaw flywheel turncoat", "gilded": "highroller sixkings jadefang dragonmouth longodds lastrites hushmoney",
      "umbra": "whisper shroud harrow hex nightfall leech", "wartech": "knuckle warhound ironclad lmg cerberus scatterhawk maul",
      "optimus": "machpistol arcwelder piledriver launcher sapper", "helix": "volt echo frostline prism coilstorm arc9 clearday",
      "corvane": "magistrate verdict gavel nightjar dmr caromel", "relic": "energy reliquary"}
HOUSE = {k: h for h, ks in OF.items() for k in ks.split()}


def cells(mod):
    """[(x, y, z, material)] of an attachment, measured from its place."""
    s = MODS[mod][1]()
    return [(int(x) - s.at[0], int(y) - G.GC, int(z) - s.at[1], int(s.g[x, y, z])) for x, y, z in zip(*np.nonzero(s.g))]


def fitted(key, mods):
    """The gun with these on it, as the game puts them together (for
    pictures); the grid is PAD cells bigger all round."""
    s = G.GUNS[key]()
    g = np.pad(s.g, ((PAD, PAD), (0, 0), (PAD, PAD)))
    light, dark = (M[c] for c in LIVERY[HOUSE[key]])
    for m in mods:
        slot = MODS[m][0]
        x, z, *off = MOUNTS[key][slot]
        for x0, x1, z0, z1 in off:
            g[x0 + PAD:x1 + PAD, :, z0 + PAD:z1 + PAD] = 0
        if slot == "muzzle":
            g[x + PAD:, :, z - 2 + PAD:] = 0
    for m in mods:
        slot = MODS[m][0]
        x, z = MOUNTS[key][slot][:2]
        if slot == "under":
            z -= 1
        for a, b, c, mat in cells(m):
            g[x + a + PAD, b + G.GC, z + c + PAD] = {M[A]: light, M[A2]: dark}.get(mat, mat)
    return g


PAD = 16


# ----------------------------------------------------------- for the game


def poses(key):
    """Where each of the gun's models puts its cells (guns.py _place()):
    {model prefix: [origin, ax, ay, az]}."""
    s = G.GUNS[key]()
    out = {"gun": [(-s.L / 2.0, -s.H / 2.0, G.GC + 1), (1, 0, 0), (0, 0, 1), (0, 1, 0)],
           "int_gun": [(s.H / 2.0, 0, 0), (0, 0, 1), (0, 1, 0), (-1, 0, 0)]}
    seen = []
    place, finish, stand = G._place, G._finish, G._stand_in
    G._place = lambda gun, box, origin, ax, ay, az: seen.append([origin, ax, ay, az])
    G._finish = G._stand_in = lambda m, *_: m
    try:
        for name, f in (("chr_gun", lambda: G.held(key)), ("chr_gunlow", lambda: G.held(key, low=True)), ("chr_gunload", lambda: G.held(key, load=True))) + (
                (("chr_gunhip", lambda: G.hip(key)),) if s.hold == "pistol" else
                (("chr_gunback", lambda: G.back(key)), ("chr_gunback2", lambda: G.back(key, True)))):
            f()
            out[name] = seen.pop()
    finally:
        G._place, G._finish, G._stand_in = place, finish, stand
    if key in AR.NAMED:                      # over its name in your armoury
        w = max(s.L, len(AR.NAMED[key]) * 4 + 3) + 2
        w += w % 2
        out["arm_named"] = [((w - s.L) // 2 - w / 2.0, -0.5, 11), (1, 0, 0), (0, -1, 0), (0, 0, 1)]
    return {n: [[round(float(v), 4) for v in vec] for vec in p] for n, p in out.items()}


def main():
    mods = {k: {"slot": slot, "long": max(c[0] for c in cells(k)) + 1, "cells": [v for c in cells(k) for v in c]} for k, (slot, _) in MODS.items()}
    guns = {k: {"size": [G.GUNS[k]().L, G.GUNS[k]().H], "livery": [M[c] for c in LIVERY[HOUSE[k]]],
                "mounts": {s: [v[0], v[1], [list(b) for b in v[2:]]] for s, v in m.items()}, "poses": poses(k)} for k, m in MOUNTS.items()}
    out = {"mid": G.GC, "thick": G.GW, "house": [M[A], M[A2]], "skip": G.MASK, "mods": mods, "guns": guns}
    path = os.path.join(V.OUT, "gun_mods.json")
    with open(path, "w") as f:
        json.dump(out, f, separators=(",", ":"), sort_keys=True)
        f.write("\n")
    print(path, os.path.getsize(path))


if __name__ == "__main__":
    main()
