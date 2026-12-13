"""Beltbreaker v0.35 MODULAR SPACE SUITS: helmet, torso and legs pieces in
light, medium and heavy classes (18 sets, three tiers of each class, two
makers per tier), backpacks, and the on-foot loot props (body box, loot
drop on a downed enemy).

Run from the repo root:
    python3 art/voxel/pipeline/suits.py [names...] [--fast]

Every piece shares the character body's pivot (characters.py: model centre,
feet at z=0, facing +x) in a slightly bigger box (SX x SY x SZ, all even so
the centres line up), so the game draws them over the body like the older
torso and helmet layers. Legs follow the body's pose: they are built as a
shell around the body's own leg voxels for each pose (idle, walk0, walk1,
climb0, climb1, sit), so they can never drift off the legs.

"orange" / "orange2" take the layer's colour slot (helmet paint on helmets,
armour colour on torso, legs and packs), so the player's colours still show
as a stripe or panel on every set. Everything else is the maker's own
palette. Pieces get the same small-voxel rough finish as the people and
props (kit_rough), so plates read as solid, uneven 3D voxels.

The set list matches godot/src/onfoot/suits.gd (SETS): keep them in step.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import characters as C  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
SX, SY, SZ = 18, 16, 26          # suit layer box (body box is 14 x 12 x 22)
LEG_POSES = ("idle", "walk0", "walk0h", "walk1", "walk1h", "climb0", "climb1", "sit")

# key: (class 0 light / 1 medium / 2 heavy, tier, main, main2, trim, glow,
#       visor style, extras)
SETS = {
    # light
    "dockhand": (0, 1, "opt_yellow", "opt_yellow2", "opt_iron", "lamp_amber", "band", ("hazard",)),
    "scav": (0, 1, "olive", "olive2", "rust", "green_glow", "goggles", ("patches", "wrap")),
    "wisp": (0, 2, "helix_white", "helix_white2", "steel2", "helix_glow", "dome", ("fins",)),
    "courier": (0, 2, "white", "white2", "gold2", "teal_glow", "band", ("gold",)),
    "shade": (0, 3, "umbra_black", "umbra_black2", "umbra_seam", "umbra_violet", "slit", ("seams",)),
    "kestrel": (0, 3, "corv_navy", "corv_navy2", "corv_gold", "cyan", "twin", ("antenna",)),
    # medium
    "brace": (1, 1, "atlas_cream", "atlas_cream2", "atlas_green", "lamp_green", "band", ("vents",)),
    "scrapmail": (1, 1, "rust", "rust2", "gunmetal2", "green_glow", "grille", ("patches",)),
    "marine": (1, 2, "war_gun", "war_gun2", "war_red", "red_glow", "tee", ("vents",)),
    "warden": (1, 2, "ivory", "ivory2", "teal", "teal_glow", "twin", ("gold",)),
    "talon": (1, 3, "red_dark", "red2", "dark", "red_glow", "mono", ("spikes",)),
    "vector": (1, 3, "helix_white2", "steel", "helix_cyan", "helix_glow", "slit", ("fins", "seams")),
    # heavy
    "bulwark": (2, 1, "atlas_green", "atlas_green2", "atlas_cream", "lamp_amber", "grille", ("vents",)),
    "slagplate": (2, 1, "rusty", "rust2", "olive2", "ember", "slit", ("patches", "rivets")),
    "bastion": (2, 2, "war_gun2", "war_gun", "war_red2", "red_glow", "tee", ("vents", "rivets")),
    "aegis": (2, 2, "white", "ivory2", "gold", "teal_glow", "cross", ("gold",)),
    "colossus": (2, 3, "opt_iron", "opt_iron2", "opt_yellow", "lamp_amber", "mono", ("hazard", "rivets")),
    "carapace": (2, 3, "red_dark", "dark", "red2", "red_glow", "twin", ("spikes", "seams")),
}

# backpacks: key -> (class, main, main2, trim)
PACKS = {
    "satchel": (0, "olive", "olive2", "gunmetal"),
    "sling": (0, "corv_navy", "corv_navy2", "corv_gold"),
    "fieldpack": (1, "ochre2", "rust2", "gunmetal"),
    "mule": (2, "steel2", "gunmetal", "hazard"),
}


def _model():
    return V.Model(SX, SY, SZ)


def _seed(name):
    return sum(ord(c) * (i + 3) for i, c in enumerate(name)) % 9973


def _finish(m, name):
    """The people's rough finish: kit_rough.finish when it exists (the
    v0.33+ character pass), else a gentle roughen with tone dapple and a
    few chips, so plates read as uneven 3D voxels."""
    fin = getattr(KR, "finish", None)
    if fin is not None:
        try:
            # same surface as characters._finish_person (the v0.35 people pass)
            return fin(m, seed=_seed(name), dapple=0.28, light=0.35, livery=0.34, shade=0.7,
                       keep=("dark", "ivory", "ivory2"), bump=0.08)
        except TypeError:
            pass
    return KR.roughen(m, seed=_seed(name), chip=0.03, bump=0.0, dapple=0.2, south=0.25, light=0.4)


def _embed(src):
    """A characters.py body-box grid centred in the bigger suit box."""
    g = np.zeros((SX, SY, SZ), np.uint8)
    oi, oj = (SX - src.sx) // 2, (SY - src.sy) // 2
    g[oi:oi + src.sx, oj:oj + src.sy, :src.sz] = src.g
    return g


def _dilate(mask, dx=(1, 1), dy=(1, 1), dz=(0, 0)):
    """Grow a 3D mask by up to dx[0] voxels toward -x, dx[1] toward +x and
    so on (each a separate shift, so the shell follows the shape)."""
    out = mask.copy()
    for axis, (neg, pos) in ((0, dx), (1, dy), (2, dz)):
        base = out.copy()
        for s in range(1, neg + 1):
            out |= np.roll(base, -s, axis=axis) & _no_wrap(base.shape, axis, -s)
        for s in range(1, pos + 1):
            out |= np.roll(base, s, axis=axis) & _no_wrap(base.shape, axis, s)
    return out


def _no_wrap(shape, axis, s):
    k = np.ones(shape, bool)
    sl = [slice(None)] * 3
    if s > 0:
        sl[axis] = slice(0, s)
    else:
        sl[axis] = slice(shape[axis] + s, shape[axis])
    k[tuple(sl)] = False
    return k


def _grid(m):
    x, y, z = m._grid()
    return np.broadcast_to(x, m.g.shape), np.broadcast_to(y, m.g.shape), np.broadcast_to(z, m.g.shape)


# ------------------------------------------------------------------ legs


def _leg_mask(pose):
    """The body's leg voxels (boots, shins, thighs) for a pose, in suit-box
    coordinates, plus the pose's hip height."""
    if pose == "sit":
        import station_hall as SH
        src = SH.build_body_sit()
        hip = 4
    else:
        src = C.body(pose)
        hip = 7
    g = _embed(src)
    occ = g != 0
    z = np.arange(SZ)[None, None, :]
    return occ & (z < hip), hip


def legs(key, pose):
    """Leg armour: plates on the thighs and shins, knee guards and armoured
    boots, as a shell around the body's legs for this pose. Light sets
    plate the front only; medium sets wrap the outside too; heavy sets
    enclose the leg, thicken the boots and add a hip skirt."""
    cls, tier, main, main2, trim, glow, _vis, ex = SETS[key]
    m = _model()
    legm, hip = _leg_mask(pose)
    X, Y, Z = _grid(m)
    outer = np.abs(Y) > 1.0               # the two legs' outer sides
    if cls == 0:
        shell = _dilate(legm, dx=(0, 1), dy=(0, 0)) & ~legm
        shell &= (Z >= 2.0) | (X > 0)     # shin guards and boot caps
    elif cls == 1:
        shell = _dilate(legm, dx=(1, 1), dy=(1, 1)) & ~legm
        shell &= (X > -1.5) | (Z < 2.0) | outer
    else:
        shell = _dilate(legm, dx=(1, 1), dy=(1, 1), dz=(0, 1)) & ~legm
    # the gap between the legs stays open
    shell &= ~((np.abs(Y) < 1.0) & (Z > 1.0))
    zb = Z - 0.5
    # boots, shins, knees and thighs (sitting: thighs are level, shins drop)
    if pose == "sit":
        boot = zb < 1
        knee = (X > 2.0) & (zb >= 3)
        thigh = (zb >= 3) & ~knee
    else:
        boot = zb < 2
        knee = (zb >= 4) & (zb < 6) & (X > 0.0)
        thigh = zb >= 5
    mats = np.full(m.g.shape, M[main], np.uint8)
    mats[thigh] = M[main2] if cls == 0 else M[main]
    mats[knee] = M[trim]
    mats[boot] = M["gunmetal2"] if cls == 0 else M[main2]
    m.g[shell] = mats[shell]
    if cls == 2:
        # heavy boots: a wider sole and a toe cap
        sole = _dilate(legm & (Z < 1.0), dx=(1, 2), dy=(1, 1)) & (m.g == 0) & ~legm
        m.g[sole] = M["gunmetal2"]
    # hip skirt / belt plates over the hips
    if cls >= 1:
        hz = hip
        w = 4 if cls == 2 else 3
        m.box(-3, -w, hz - (2 if cls == 2 else 1), 3, w, hz + 1, main2, only_empty=True)
        m.box(2, -2, hz - 1, 3, 2, hz + 1, trim, only_solid=True)
    # livery stripe down the outside of each thigh
    stripe = (np.abs(Y) > 2.0) & thigh & (np.abs(X) < 1.0) & (m.g != 0)
    m.g[stripe] = M["orange"]
    if "hazard" in ex:
        hz_mask = boot & (m.g != 0) & ((np.floor(X) + np.floor(Z)) % 2 == 0)
        m.g[hz_mask & (X > 1.0)] = M["hazard_k"]
    if "seams" in ex:
        sm = knee & (m.g != 0) & (X > 1.5)
        m.g[sm] = M[glow]
    if "patches" in ex:
        rnd = np.random.RandomState(_seed(key) + 7)
        pm = (m.g != 0) & (rnd.rand(*m.g.shape) < 0.12) & ~boot
        m.g[pm] = M["rusty"] if main != "rusty" else M["olive2"]
    if "rivets" in ex:
        rv = (m.g != 0) & thigh & ((np.floor(Z) % 2 == 0) & (np.floor(Y) % 2 == 0)) & (X > 1.5)
        m.g[rv] = M["steel"]
    m.extra["facing"] = "+x"
    return _finish(m, "legs_%s_%s" % (key, pose.rstrip("h")))   # in-betweens share the contact seed


# ------------------------------------------------------------------ torso


def torso(key):
    """Torso armour over the body's torso (body torso: x -2..2, y -3..3,
    z 8..13; arms at y +-3..4; neck z 13..14)."""
    cls, tier, main, main2, trim, glow, _vis, ex = SETS[key]
    m = _model()
    if cls == 0:
        # light: chest and back plates, side straps, small shoulder pads
        m.box(1, -3, 8, 3, 3, 13, main)
        m.box(-3, -3, 9, -2, 3, 13, main2)
        m.box(-2, -3, 7, 2, 3, 8, "gunmetal2")                   # utility belt
        for yy in (-3, 2):
            m.box(-2, yy, 9, 2, yy + 1, 12, trim, only_empty=True)
        for yy in ((-5, -3), (3, 5)):
            KI.round_box(m, -2, yy[0], 11, 2, yy[1], 14, main)
        m.box(2, -1, 9, 4, 1, 12, trim)                          # chest rig
        m.box(3, -1, 10, 4, 1, 11, "orange")
        m.box(2, -3, 7, 3, -2, 9, main2)                          # belt pouches
        m.box(2, 2, 7, 3, 3, 9, main2)
    elif cls == 1:
        # medium: full shell, plated chest, pauldrons, collar
        m.box(-3, -3, 7, 3, 3, 14, main)
        m.box(2, -2, 8, 4, 2, 13, main2)                          # chest plate
        m.box(3, -1, 9, 4, 1, 12, "orange")
        m.box(3, -2, 12, 4, 2, 13, trim)
        m.box(-4, -2, 8, -3, 2, 13, main2)                        # back plate
        for yy in ((-6, -3), (3, 6)):
            KI.round_box(m, -3, yy[0], 11, 3, yy[1], 15, main)
            m.box(-3, yy[0], 14, 3, yy[1], 15, main2)
            m.box(2, yy[0], 11, 3, yy[1], 14, trim, only_solid=True)
        m.box(-3, -3, 14, 3, 3, 15, main2)                        # collar
        m.box(-3, -3, 6, 3, 3, 7, "gunmetal2")                    # belt
        K.vox(m, 3.5, 0.5, 11, glow)
    else:
        # heavy: deep shell, big rounded pauldrons, collar ring, power pack
        m.box(-4, -3, 6, 4, 3, 15, main)
        m.box(3, -3, 7, 5, 3, 14, main2)                          # chest slab
        m.box(4, -1, 9, 5, 1, 13, "orange")
        m.box(4, -3, 13, 5, 3, 14, trim)
        for yy in ((-7, -3), (3, 7)):
            KI.round_box(m, -4, yy[0], 10, 4, yy[1], 17, main)
            m.box(-4, yy[0], 16, 4, yy[1], 17, main2)
            m.box(3, yy[0], 10, 4, yy[1], 16, trim, only_solid=True)
            m.box(-4, yy[0], 10, 4, yy[1], 11, main2, only_solid=True)
        m.box(-4, -3, 15, 4, 3, 17, "gunmetal2")                  # collar ring
        m.box(-3, -2, 15, 3, 2, 17, 0)                            # neck hole
        m.box(-7, -3, 8, -4, 3, 15, "gunmetal")                   # power unit
        m.box(-7, -2, 10, -6, 2, 13, glow)
        m.box(-4, -4, 5, 4, 4, 7, main2)                          # waist skirt
        K.vox(m, 4.5, 0.5, 11, glow)
        K.vox(m, 4.5, -1.5, 11, glow)
    # maker extras
    if "hazard" in ex:
        X, Y = K.xy(m)
        st = ((np.floor(X) + np.floor(Y)) % 2 == 0) & (np.abs(Y) > 3.5)
        m.paint_top(st, "hazard_k")
    if "gold" in ex:
        m.box(-3, -3, 13 + cls, 3, 3, 14 + cls, "gold", only_solid=True)
    if "vents" in ex:
        for yy in (-2, 1):
            m.box(1 + cls, yy, 8, 2 + cls, yy + 1, 10, "gunmetal2", only_solid=True)
    if "seams" in ex:
        for yy in (-3, 2):
            m.box(-3, yy, 7, 3, yy + 1, 13, glow, only_solid=True)
    if "patches" in ex:
        rnd = np.random.RandomState(_seed(key))
        pm = (m.g != 0) & (rnd.rand(*m.g.shape) < 0.14) & (m.g != M["orange"])
        m.g[pm] = M["rusty"] if main != "rusty" else M["olive2"]
    if "wrap" in ex:
        m.box(-3, -4, 13, 3, 4, 15, "ochre2", only_empty=True)   # scarf
    if "spikes" in ex:
        for yy in ((-6, -5), (5, 6)) if cls < 2 else ((-7, -6), (6, 7)):
            m.box(-1, yy[0], 15 + cls, 1, yy[1], 18 + cls, trim)
    if "fins" in ex:
        m.box(-5, -1, 10, -3, 1, 15, trim, only_empty=True)
    if "rivets" in ex:
        X, Y, Z = _grid(m)
        rv = (m.g != 0) & (np.floor(Z) % 3 == 0) & (np.floor(Y) % 2 == 0) & (X > 2.5)
        m.g[rv & (m.g != M["orange"])] = M["steel"]
    if "antenna" in ex:
        m.box(-3, 2, 14, -2, 3, 19, "gunmetal")
        K.vox(m, -2.5, 2.5, 19, glow)
    m.extra["facing"] = "+x"
    return _finish(m, "torso_" + key)


# ----------------------------------------------------------------- helmet


def _visor(m, style, x, z0, w, glow):
    """Visor on the helmet's front face at x (x..x+1), centred on y."""
    if style == "band":
        m.box(x, -w, z0, x + 1, w, z0 + 2, "window")
        m.box(x, -w, z0 + 1, x + 1, w, z0 + 2, "window_dim")
    elif style == "dome":
        m.box(x - 1, -w, z0 - 1, x + 1, w, z0 + 3, "glass")
        m.box(x, -w + 1, z0, x + 1, w - 1, z0 + 2, "window")
    elif style == "goggles":
        for yy in (-2, 1):
            m.box(x, yy, z0, x + 1, yy + 1, z0 + 2, glow)
        m.box(x, -w, z0 - 1, x + 1, w, z0, "ochre2")
    elif style == "slit":
        m.box(x, -w, z0 + 1, x + 1, w, z0 + 2, glow)
    elif style == "twin":
        for yy in (-2, 1):
            m.box(x, yy, z0, x + 1, yy + 1, z0 + 2, glow)
    elif style == "tee":
        m.box(x, -w, z0 + 1, x + 1, w, z0 + 2, glow)
        m.box(x, -1, z0 - 1, x + 1, 1, z0 + 2, glow)
    elif style == "mono":
        m.box(x, -1, z0, x + 1, 1, z0 + 2, glow)
    elif style == "cross":
        m.box(x, -w, z0 + 1, x + 1, w, z0 + 2, "window")
        m.box(x, -1, z0 - 1, x + 1, 1, z0 + 3, "window")
    elif style == "grille":
        m.box(x, -w, z0 + 1, x + 1, w, z0 + 2, glow)
        for yy in range(-w, w, 2):
            m.box(x, yy, z0 - 2, x + 1, yy + 1, z0, "gunmetal2")


def helmet(key):
    """Helmets cover the (small, v0.28) head: x -2..2, y -2..2, z 14..19."""
    cls, tier, main, main2, trim, glow, vis, ex = SETS[key]
    m = _model()
    if cls == 0:
        KI.round_box(m, -3, -3, 14, 3, 3, 20, main)
        m.box(-3, -3, 14, 3, 3, 15, main2)                         # neck seal
        _visor(m, vis, 2, 16, 2, glow)
        m.box(-3, 0, 19, 1, 1, 20, "orange", only_solid=True)      # crest stripe
    elif cls == 1:
        m.box(-3, -3, 14, 4, 3, 21, main)
        m.box(-3, -3, 20, 3, 3, 21, main2)
        m.box(3, -3, 14, 5, 3, 16, main2)                          # jaw guard
        m.box(-4, -2, 15, -3, 2, 20, "gunmetal2")                  # rebreather
        for yy in ((-4, -3), (3, 4)):
            m.box(-2, yy[0], 15, 2, yy[1], 19, trim)               # ear plates
        _visor(m, vis, 3, 16, 2, glow)
        m.box(-3, 0, 20, 2, 1, 21, "orange", only_solid=True)
    else:
        KI.round_box(m, -4, -4, 13, 4, 4, 22, main)
        m.box(-4, -4, 13, 4, 4, 15, main2)                         # gorget
        m.box(3, -3, 13, 5, 3, 16, main2)                          # jaw
        m.box(-5, -2, 14, -4, 2, 20, "gunmetal")                   # back plate
        for yy in ((-5, -4), (4, 5)):
            m.box(-2, yy[0], 15, 2, yy[1], 20, trim)
        _visor(m, vis, 4, 17, 3, glow)
        m.box(-3, 0, 22, 2, 1, 23, "orange")                       # crest
    if "fins" in ex:
        m.box(-4, -1, 20 + cls, 0, 1, 22 + cls, trim)
    if "antenna" in ex:
        m.box(-2, 2, 19, -1, 3, 23, "gunmetal")
        K.vox(m, -1.5, 2.5, 23, glow)
    if "spikes" in ex:
        for yy in (-3, 2):
            m.box(-2, yy, 20 + cls, 0, yy + 1, 23 + cls, trim)
    if "gold" in ex:
        m.box(-3 - (cls == 2), -3 - (cls == 2), 14 + (cls == 2), 3 + cls // 2, 3 + (cls == 2), 15 + (cls == 2), "gold",
              only_solid=True)
    if "hazard" in ex:
        X, Y = K.xy(m)
        st = ((np.floor(X) + np.floor(Y)) % 2 == 0) & (np.abs(Y) < 1.0)
        m.paint_top(st, "hazard_k")
    if "patches" in ex:
        rnd = np.random.RandomState(_seed(key) + 3)
        pm = (m.g == M[main]) & (rnd.rand(*m.g.shape) < 0.15)
        m.g[pm] = M["rusty"] if main != "rusty" else M["olive2"]
    if "seams" in ex:
        m.box(-3, -3, 18, 3, 3, 19, glow, only_solid=True)
    if "vents" in ex:
        m.box(-3 - cls // 2, -3, 16, -2 - cls // 2, 3, 17, "gunmetal2", only_solid=True)
    m.extra["facing"] = "+x"
    return _finish(m, "helmet_" + key)


# --------------------------------------------------------------- backpacks


def pack(key):
    """Backpack on the back (behind the torso armour: x -8..-3)."""
    cls, main, main2, trim = PACKS[key]
    m = _model()
    if key == "satchel":
        KI.round_box(m, -6, -2, 8, -3, 2, 13, main)
        m.box(-6, -2, 12, -3, 2, 13, main2)                        # flap
        m.box(-6, -1, 10, -5, 1, 11, trim)                         # buckle
    elif key == "sling":
        KI.round_box(m, -6, -3, 9, -3, 1, 14, main)
        m.box(-6, -3, 13, -3, 1, 14, trim)
        m.box(-4, 1, 9, -3, 3, 13, main2)                          # strap
    elif key == "fieldpack":
        KI.round_box(m, -7, -3, 7, -3, 3, 14, main)
        m.box(-7, -3, 13, -3, 3, 14, main2)
        for yy in ((-3, -2), (2, 3)):
            m.box(-7, yy[0], 8, -5, yy[1], 12, main2)              # side pouches
        m.box(-7, -1, 7, -6, 1, 9, "orange")                       # bedroll tag
        m.box(-6, -3, 14, -4, 3, 15, "olive2")                     # bedroll
    else:  # mule: an open frame with a cargo case strapped on
        for yy in (-3, 2):
            m.box(-8, yy, 5, -7, yy + 1, 17, trim)
            m.box(-4, yy, 5, -3, yy + 1, 17, "gunmetal")
        m.box(-8, -3, 16, -3, 3, 17, "gunmetal")
        m.box(-7, -3, 7, -4, 3, 15, main)                          # case
        m.box(-7, -2, 10, -4, 2, 11, "orange")
        m.box(-8, -1, 12, -7, 1, 14, "lamp_amber")
    m.extra["facing"] = "+x"
    return _finish(m, "pack_" + key)


# --------------------------------------------------------------- loot props


def body_box():
    """Body box: the armoured locker your gear is sealed in where you fell,
    with an ID strip that glows so you can find it. 16 x 10 x 9."""
    m = V.Model(16, 10, 9)
    KI.round_box(m, -8, -5, 0, 8, 5, 7, "gunmetal")
    m.box(-8, -5, 6, 8, 5, 8, "steel2")
    m.box(-7, -4, 8, 7, 4, 9, "gunmetal2")                         # lid
    m.box(-6, -5, 3, 6, -4, 5, "teal_glow")                        # ID strip
    m.box(-1, -5, 5, 1, -4, 7, "lamp_amber")                       # latch
    for x0 in (-8, 6):
        m.box(x0, -5, 0, x0 + 2, 5, 2, "hazard_k")
    return KR.roughen(m, seed=41, chip=0.04, bump=0.0, dapple=0.2, south=0.3)


def loot_drop():
    """What a downed enemy leaves: a slumped kit bag with a dropped rifle
    across it and a blinking tag. 16 x 12 x 6."""
    m = V.Model(16, 12, 7)
    KI.round_box(m, -6, -4, 0, 4, 4, 4, "olive2")
    m.box(-6, -4, 3, 4, 4, 5, "olive")
    m.box(-2, -4, 1, 0, 4, 4, "gunmetal2")                         # strap
    m.box(-7, 1, 4, 7, 3, 6, "gunmetal")                           # rifle
    m.box(4, 1, 4, 7, 2, 5, "dark")
    m.box(5, -5, 0, 7, -3, 2, "lamp_amber")                        # beacon tag
    return KR.roughen(m, seed=43, chip=0.03, bump=0.0, dapple=0.25, south=0.3)


MODELS = {}
for _k in SETS:
    MODELS["vx_chr_helmet_" + _k] = (lambda k=_k: helmet(k))
    MODELS["vx_chr_torso_" + _k] = (lambda k=_k: torso(k))
    for _p in LEG_POSES:
        MODELS["vx_chr_legs_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: legs(k, p))
for _k in PACKS:
    MODELS["vx_chr_pack_" + _k] = (lambda k=_k: pack(k))
MODELS["vx_int_body_box"] = body_box
MODELS["vx_int_loot_drop"] = loot_drop


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        if n not in MODELS:
            names2 = [k for k in MODELS if k.startswith(n)]
        else:
            names2 = [n]
        for nn in names2:
            m = MODELS[nn]()
            man = m.export(nn, blend=not fast, preview=not fast)
            print(nn, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
