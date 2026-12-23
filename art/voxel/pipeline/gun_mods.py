"""Attachments for personal guns: sights, muzzles and what hangs under the
barrel. Each is a small model of its own in the guns' voxels (guns.py draw());
the game sets it onto a gun's own model (godot/src/onfoot/gun_mods.gd), so any
of them fits any gun, in the hands, on the back, on a wall and in a shop.

    python3 art/voxel/pipeline/gun_mods.py            rewrites gun_mods.json

The two "orange" materials and the ivory are stand-ins: they turn into the
colours of the gun it is fitted to (livery()), so nothing clashes with it.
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
A, A2, BONE = "orange", "orange2", "ivory"
INK = {"A": (A, 5), "a": (A, 3), "B": (A2, 5), "b": (A2, 3), "O": (A, 7), "P": (A2, 7), "f": ("gunmetal2", 5), "F": ("gunmetal2", 7), "h": ("gunmetal", 3),
       "H": ("gunmetal", 5), "J": ("gunmetal", 7), "s": ("steel", 3), "S": ("steel", 5), "T": ("steel2", 7), "t": ("steel2", 5), "u": ("steel2", 3),
       "k": ("dark", 3), "K": ("dark", 5), "i": ("ivory", 3), "I": ("ivory", 7), "v": ("ivory2", 5), "w": ("bare_metal", 1)}


def art(rows, at, **ink):
    """at: the cell (x, z from the bottom) that sits on the gun's mount."""
    s = G.draw(rows, "", (0, 0), 0, **dict(INK, **ink))
    s.at = at
    return s


def turned(s, x0, z, rings, y=0):
    """Something round, as if turned on a lathe: a disc a cell, along x from
    x0, about the line through (y, z). rings: (cells, radius, material), and
    a (radius, material) after it for what fills the middle (a bore, a lens);
    material None hollows it out."""
    yy, zz = np.mgrid[0:s.g.shape[1], 0:s.g.shape[2]]
    far = (yy - G.GC - y) ** 2 + (zz - z) ** 2
    for n, r, mat, *core in rings:
        for x in range(x0, x0 + n):
            s.g[x][far <= (r + 0.5) ** 2] = M[mat]
            for cr, cm in core:
                s.g[x][far <= (cr + 0.5) ** 2] = M[cm] if cm else 0
        x0 += n
    return s


def blank(length, height, at):
    s = G.Gun(length, height)
    s.at = at
    return s


# Sizes follow the guns: a tube is thinner than the receiver it sits on, a
# bell or a can about as thick as it, and nothing is longer than half the gun.
# Each comes in two sizes: small ones go on guns up to SMALL cells long.

SMALL = 22

# ------------------------------------------------------------------- sights
# at: the middle of the foot, which stands on top of the receiver


def spark(small=False):
    """Spark sight: a hooded pane with one red dot hanging in it."""
    if small:
        s = art("""
..AAA
.A..A
KKKKK
""", (2, 0))
        s.box(3, 5, 1, 2, 3, "glass").box(3, 5, 1, 2, 1, "neon_red")
        return s
    s = art("""
...AAA
..A..A
.A...A
KKKKKK
""", (3, 0))
    s.box(3, 5, 1, 3, 5, None)                                # open at the sides
    s.box(4, 5, 1, 3, 3, "glass").box(4, 5, 1, 2, 1, "neon_red")
    return s


def hunter(small=False):
    """Hunter scope: short and round, a dial, two rings to hold it."""
    if small:
        s = blank(7, 5, (3, 0))
        s.box(2, 5, 0, 1, 3, "dark")
        turned(s, 0, 2, [(1, 1, "gunmetal2", (0, "neon_cyan")), (1, 1, "gunmetal2"), (1, 1, A), (1, 1, "gunmetal"), (1, 1, A), (1, 1, "gunmetal2"), (1, 1, "gunmetal2", (0, "neon_cyan"))])
        return s.box(3, 4, 4, 5, 1, "gunmetal")
    s = blank(10, 6, (4, 0))
    for x in (3, 6):
        s.box(x, x + 1, 0, 1, 3, "dark")
    turned(s, 0, 2, [(1, 2, "gunmetal2", (1, "glass")), (1, 2, "gunmetal2"), (1, 1, "gunmetal"), (1, 1, "dark"), (2, 1, "gunmetal"), (1, 1, "dark"),
                     (1, 2, A), (1, 2, "gunmetal2"), (1, 2, "gunmetal2", (1, "neon_cyan"))])
    return s.box(4, 6, 4, 5, 3, A).box(4, 6, 5, 6, 1, "gunmetal")


def farglass(small=False):
    """Farglass: a long slim tube between two bells, with dials."""
    if small:
        s = blank(10, 5, (4, 0))
        for x in (2, 5):
            s.box(x, x + 1, 0, 1, 1, "dark")
        turned(s, 0, 2, [(1, 1, "gunmetal2", (0, "neon_cyan2")), (1, 1, A), (1, 1, "dark"), (2, 1, "gunmetal"), (1, 1, "dark"), (1, 1, A),
                         (2, 2, "gunmetal2"), (1, 2, "gunmetal2", (1, "neon_cyan2"))])
        return s.box(3, 5, 4, 5, 1, "steel")
    s = blank(16, 6, (6, 0))
    for x in (3, 8):
        s.box(x, x + 1, 0, 1, 3, "dark")
    turned(s, 0, 2, [(1, 2, "gunmetal2", (1, "neon_cyan2")), (1, 2, "gunmetal2"), (1, 1, A), (1, 1, "dark"), (4, 1, "gunmetal"), (1, 1, "dark"), (2, 1, "gunmetal"),
                     (1, 1, A), (3, 2, "gunmetal2"), (1, 2, "gunmetal2", (1, "neon_cyan2"))])
    return s.box(5, 7, 2, 3, 5, "steel").box(5, 7, 4, 5, 3, "steel").box(5, 7, 5, 6, 1, "steel")    # the dials


def owl(small=False):
    """Owl eye: a night sight with an owl's brow and lit eyes all round."""
    if small:
        s = art("""
A...A
AAAAA
JaxaJ
.KKK.
""", (2, 0), a=(A2, 5), x=("neon_amber", 5))
        s.box(0, 5, 3, 4, 1, None)
        return s.box(4, 5, 1, 2, 5, "neon_amber").box(4, 5, 1, 2, 1, A2)
    s = art("""
A.....A
AA...AA
JAAAAAJ
JaxaxaJ
JaaaaaJ
.kk.kk.
""", (3, 0), a=(A2, 7), x=("neon_amber", 7))
    s.box(0, 7, 4, 6, 3, None)                                # the ears stand apart
    for y in (2, -2):
        s.box(6, 7, 2, 3, 1, "neon_amber", y)
    return s


# ------------------------------------------------------------------ muzzles
# at: the back of the bore, which goes onto the front of the barrel


def hush(small=False):
    """Hush silencer: a long round can, vented, with the maker's band."""
    s = blank(7 if small else 11, 5, (0, 2))
    if small:
        return turned(s, 0, 2, [(1, 1, "steel2"), (2, 2, "gunmetal2"), (1, 2, A), (2, 2, "gunmetal2"), (1, 1, "gunmetal2", (0, "dark"))])
    return turned(s, 0, 2, [(1, 1, "steel2"), (2, 2, "gunmetal2"), (1, 2, "dark"), (1, 2, "gunmetal2"), (1, 2, "dark"), (1, 2, "gunmetal2"), (1, 2, A),
                            (2, 2, "gunmetal2"), (1, 1, "gunmetal2", (0, "dark"))])


def longbarrel(small=False):
    """Long barrel: a collar and a bright new length of steel, ringed, with a
    crown at the end."""
    s = blank(7 if small else 13, 6, (0, 2))
    if small:
        return turned(s, 0, 2, [(1, 2, A), (1, 1, A2), (3, 1, "steel2"), (1, 1, "gunmetal"), (1, 1, "gunmetal", (0, "dark"))])
    turned(s, 0, 2, [(2, 2, A), (1, 1, A2)] + [(1, 1, "steel2"), (1, 1, "steel")] * 3 + [(2, 1, "steel2"), (1, 2, "gunmetal"), (1, 1, "gunmetal", (0, "dark"))])
    return s.box(11, 12, 5, 6, 1, "gunmetal")


def howler(small=False):
    """Howler brake: a round pale muzzle, slotted all round, that screams the
    gas out sideways, so the gun stays down."""
    s = blank(5 if small else 8, 5, (0, 2))
    if small:
        return turned(s, 0, 2, [(1, 2, A), (1, 1, "dark"), (1, 2, BONE), (1, 1, "dark"), (1, 2, BONE, (0, "dark"))])
    return turned(s, 0, 2, [(1, 2, A), (1, 2, BONE), (1, 1, "dark"), (1, 2, BONE), (1, 1, "dark"), (1, 2, BONE), (1, 2, A), (1, 1, "gunmetal2", (0, "dark"))])


def bell(small=False):
    """Bell mouth: a round flared horn, hollow."""
    s = blank(5 if small else 7, 7, (0, 3))
    if small:
        return turned(s, 0, 3, [(1, 1, A), (1, 1, "steel2"), (2, 2, "steel2"), (1, 2, A, (1, "dark"))])
    return turned(s, 0, 3, [(1, 2, A), (2, 1, "steel2"), (2, 2, "steel2"), (1, 3, A), (1, 3, A, (2, "dark"))])


# ------------------------------------------------------------- under the barrel
# at: the middle of the top, which hangs from the handguard


def post(small=False):
    """Post grip: a round ribbed handle with the maker's band."""
    tall = 4 if small else 6
    s = blank(3 if small else 4, tall, (1, tall - 1))
    s.box(0, s.g.shape[0], tall - 1, tall, 3, "dark")
    for z, mat in enumerate((BONE, "gunmetal2", A, "gunmetal2", "dark")[-(tall - 1):] if not small else (BONE, "gunmetal2", A)):
        s.box(0, 3, z, z + 1, 3, mat)
    return s


def claw(small=False):
    """Talon grip: a raked claw your fingers hook round."""
    if small:
        return art("""
KKKKK
.HAAH
.HAH.
.ii..
""", (2, 3), i=(BONE, 3))
    return art("""
KKKKKKK
.HAAAH.
.HAAH..
HAAH...
.ii....
.i.....
""", (3, 5), i=(BONE, 3))


def bipod(small=False):
    """Bipod: two sprung legs, spread and shod."""
    down = 4 if small else 6
    s = blank(5, down + 1, (2, down))
    s.box(0, 4, down, down + 1, 3, "dark").box(1, 3, down - 1, down, 3, A)
    for n in range(down):
        y = 1 + n // 2
        for sg in (1, -1):
            s.box(1 + n // 3, 3 + n // 3, down - 1 - n, down - n, 1, "steel" if n < down - 1 else A, y * sg)
            if n % 2 == 0 and n:                              # each step holds the last
                s.box(1 + n // 3, 3 + n // 3, down - 1 - n, down - n, 1, "steel", (y - 1) * sg)
    return s


def lamp(small=False):
    """Lamp and laser: a stubby round torch with a red eye beneath it."""
    if small:
        s = blank(6, 5, (2, 4))
        s.box(1, 4, 3, 5, 1, "dark")
        turned(s, 0, 2, [(1, 1, "gunmetal2"), (2, 1, "gunmetal"), (1, 1, A), (1, 1, "gunmetal2"), (1, 1, "gunmetal2", (0, "lamp_white"))])
        return s.box(4, 5, 0, 1, 1, "neon_red")
    s = blank(8, 6, (3, 5))
    s.box(1, 5, 4, 6, 3, "dark")
    turned(s, 0, 3, [(1, 1, "gunmetal2"), (1, 1, "gunmetal"), (1, 1, "dark"), (2, 1, "gunmetal"), (1, 2, A), (1, 2, "gunmetal2"), (1, 2, "gunmetal2", (1, "lamp_white"))])
    return s.box(3, 6, 0, 2, 1, "gunmetal2").box(6, 7, 0, 1, 1, "neon_red")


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
# guns that don't wear their house's colours: (light, dark) off the gun itself
OWN = {"rifle": ("atlas_green", "atlas_green2"), "revolver": ("brass", "copper"), "gravedigger": ("wood_warm2", "wood_warm"), "shotgun": ("rusty", "brass"),
       "stubhorn": ("rust2", "rusty"), "rivetdog": ("rust2", "rusty"), "flywheel": ("rust2", "rusty"), "turncoat": ("rust2", "rusty"),
       "caromel": ("copper", "corv_gold"), "highroller": ("gold", "teal2"), "jadefang": ("teal", "teal2"), "lastrites": ("gold2", "umbra_black"),
       "hushmoney": ("gold2", "umbra_black"), "longodds": ("gold", "umbra_black"), "clearday": ("helix_white", "helix_white2"), "reliquary": ("corv_gold", "umbra_violet")}
PALE = ("ivory", "atlas_cream", "ivory2", "helix_white")


def livery(key):
    """What A, A2 and BONE turn into on this gun. Bone is the pale trim it has
    already; a gun without any gets steel."""
    g = G.GUNS[key]().g
    pale = max(PALE, key=lambda c: int((g == M[c]).sum()))
    return [M[c] for c in OWN.get(key, LIVERY[HOUSE[key]])] + [M[pale] if (g == M[pale]).sum() > 8 else M["steel"]]


def small(key):
    """Whether a gun takes the small size of everything."""
    return G.GUNS[key]().L <= SMALL


def cells(mod, little=False):
    """[(x, y, z, material)] of an attachment, measured from its place."""
    s = MODS[mod][1](little)
    return [(int(x) - s.at[0], int(y) - G.GC, int(z) - s.at[1], int(s.g[x, y, z])) for x, y, z in zip(*np.nonzero(s.g))]


def fitted(key, mods):
    """The gun with these on it, as the game puts them together (for
    pictures); the grid is PAD cells bigger all round."""
    s = G.GUNS[key]()
    g = np.pad(s.g, ((PAD, PAD), (0, 0), (PAD, PAD)))
    own = dict(zip((M[A], M[A2], M[BONE]), livery(key)))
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
        for a, b, c, mat in cells(m, small(key)):
            g[x + a + PAD, b + G.GC, z + c + PAD] = own.get(mat, mat)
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
    mods = {k: {"slot": slot, "long": max(c[0] for c in cells(k)) + 1, "cells": [v for c in cells(k) for v in c],
                "small": [v for c in cells(k, True) for v in c], "small_long": max(c[0] for c in cells(k, True)) + 1} for k, (slot, _) in MODS.items()}
    guns = {k: {"size": [G.GUNS[k]().L, G.GUNS[k]().H], "livery": livery(k), "small": small(k),
                "mounts": {s: [v[0], v[1], [list(b) for b in v[2:]]] for s, v in m.items()}, "poses": poses(k)} for k, m in MOUNTS.items()}
    out = {"mid": G.GC, "thick": G.GW, "house": [M[A], M[A2], M[BONE]], "skip": G.MASK, "mods": mods, "guns": guns}
    path = os.path.join(V.OUT, "gun_mods.json")
    with open(path, "w") as f:
        json.dump(out, f, separators=(",", ":"), sort_keys=True)
        f.write("\n")
    print(path, os.path.getsize(path))


if __name__ == "__main__":
    main()
