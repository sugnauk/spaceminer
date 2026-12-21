"""Galaxy at Large MODULAR SPACE SUITS (armour overhaul, v0.165): helmet,
torso and legs pieces in light, medium and heavy classes (18 sets, three
tiers of each class, two makers per tier), each set its own design, built
at twice the body's voxel resolution; backpacks; and the on-foot loot props
(body box, loot drop on a downed enemy).

Run from the repo root:
    python3 art/voxel/pipeline/suits.py [names...] [--fast]

Every piece shares the character body's pivot (characters.py: model centre,
feet at z=0, facing +x) in a slightly bigger box (SX x SY x SZ fine voxels,
all even so the centres line up), so the game draws them over the body like
the older torso and helmet layers (at half scale, from the manifest's
"fine": 0.5). Legs follow the body's pose: they are built as a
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
F = 2                            # fine voxels per body voxel
SX, SY, SZ = 36, 32, 52          # suit layer box at fine scale (body box 14 x 12 x 22 is 28 x 24 x 44)
LEG_POSES = ("idle", "walk0", "walk0h", "walk1", "walk1h", "climb0", "climb1", "sit")

# Armour overhaul: every set has its own design, not three class templates
# in different colours. Built at twice the body's voxel resolution (FINE
# voxels; the manifest's "fine": 0.5 makes the game draw them at half
# scale), so plates are half a body voxel thick: an armoured pilot stays
# the size of an unarmoured one (heavy sets only add a voxel or so at the
# shoulders and boots) and there is room for visors, rivets, straps and
# seams.
#
# Fine-scale body landmarks (x forward, y left, z up; centred):
#   torso  x -4..4, y -6..6, z 14..28 (belt 14..16, neck 26..28)
#   arms   y +-6..8 hanging from the shoulders at z 24..26
#   head   x -4..4, y -4..4, z 28..38
#   legs   y +-2..6, z 0..14 (from characters.body for each pose)
#
# key: cls 0 light / 1 medium / 2 heavy, tier, palette (main, main2, trim,
# glow, cloth), helm, chest, pads, collar, back, legs, boots.
SETS = {
    # light
    "dockhand": dict(cls=0, tier=1, main="opt_yellow", main2="opt_yellow2", trim="opt_iron", glow="lamp_amber", cloth="opt_iron2",
                     helm="hardhat", chest="hivis", pads="none", collar="none", back="none", legs="wrap", boots="work"),
    "scav": dict(cls=0, tier=1, main="olive", main2="olive2", trim="rust", glow="green_glow", cloth="ochre2",
                 helm="goggle", chest="poncho", pads="asym", collar="scarf", back="none", legs="wrap", boots="plain"),
    "wisp": dict(cls=0, tier=2, main="helix_white", main2="helix_white2", trim="steel2", glow="helix_glow", cloth="steel",
                 helm="dome", chest="ribbed", pads="round", collar="ring", back="fins", legs="sleek", boots="plain"),
    "courier": dict(cls=0, tier=2, main="white", main2="white2", trim="gold2", glow="teal_glow", cloth="ivory2",
                    helm="visor", chest="vest", pads="none", collar="ring", back="tank", legs="sleek", boots="plain"),
    "shade": dict(cls=0, tier=3, main="umbra_black", main2="umbra_black2", trim="umbra_seam", glow="umbra_violet", cloth="umbra_black2",
                  helm="hood", chest="cloak", pads="none", collar="none", back="none", legs="wrap", boots="plain"),
    "kestrel": dict(cls=0, tier=3, main="corv_navy", main2="corv_navy2", trim="corv_gold", glow="cyan", cloth="corv_navy2",
                    helm="beak", chest="harness", pads="round", collar="none", back="cape", legs="sleek", boots="plain"),
    # medium
    "brace": dict(cls=1, tier=1, main="atlas_cream", main2="atlas_cream2", trim="atlas_green", glow="lamp_green", cloth="gunmetal",
                  helm="welder", chest="slab", pads="angular", collar="none", back="vents", legs="plated", boots="work"),
    "scrapmail": dict(cls=1, tier=1, main="rust", main2="rust2", trim="gunmetal2", glow="green_glow", cloth="olive2",
                      helm="bucket", chest="segmented", pads="layered", collar="none", back="none", legs="plated", boots="plain"),
    "marine": dict(cls=1, tier=2, main="war_gun", main2="war_gun2", trim="war_red", glow="red_glow", cloth="gunmetal2",
                   helm="tee", chest="cuirass", pads="round", collar="ring", back="tank", legs="plated", boots="plain"),
    "warden": dict(cls=1, tier=2, main="ivory", main2="ivory2", trim="teal", glow="teal_glow", cloth="gunmetal",
                   helm="visor", chest="cuirass", pads="high", collar="high", back="none", legs="plated", boots="plain"),
    "talon": dict(cls=1, tier=3, main="red_dark", main2="red2", trim="dark", glow="red_glow", cloth="dark",
                  helm="skull", chest="carapace", pads="spiked", collar="none", back="spine", legs="greaves", boots="claw"),
    "vector": dict(cls=1, tier=3, main="helix_white2", main2="steel", trim="helix_cyan", glow="helix_glow", cloth="steel2",
                   helm="crest", chest="ribbed", pads="angular", collar="none", back="spine", legs="sleek", boots="plain"),
    # heavy
    "bulwark": dict(cls=2, tier=1, main="atlas_green", main2="atlas_green2", trim="atlas_cream", glow="lamp_amber", cloth="gunmetal",
                    helm="bucket", chest="slab", pads="layered", collar="high", back="vents", legs="armored", boots="work"),
    "slagplate": dict(cls=2, tier=1, main="rusty", main2="rust2", trim="olive2", glow="ember", cloth="gunmetal2",
                      helm="furnace", chest="segmented", pads="asym", collar="ring", back="none", legs="armored", boots="plain"),
    "bastion": dict(cls=2, tier=2, main="war_gun2", main2="war_gun", trim="war_red2", glow="red_glow", cloth="gunmetal",
                    helm="rebreather", chest="slab", pads="round", collar="ring", back="power", legs="armored", boots="plain"),
    "aegis": dict(cls=2, tier=2, main="white", main2="ivory2", trim="gold", glow="teal_glow", cloth="ivory",
                  helm="knight", chest="cuirass", pads="layered", collar="high", back="cape", legs="armored", boots="plain"),
    "colossus": dict(cls=2, tier=3, main="opt_iron", main2="opt_iron2", trim="opt_yellow", glow="lamp_amber", cloth="gunmetal2",
                     helm="hazard", chest="slab", pads="angular", collar="high", back="power", legs="armored", boots="work"),
    "carapace": dict(cls=2, tier=3, main="red_dark", main2="dark", trim="red2", glow="red_glow", cloth="dark",
                     helm="horned", chest="carapace", pads="spiked", collar="none", back="spine", legs="greaves", boots="claw"),
}

# backpacks: key -> (class, main, main2, trim)
PACKS = {
    "satchel": (0, "olive", "olive2", "gunmetal"),
    "harness": (0, "gunmetal", "gunmetal2", "orange"),
    "sling": (0, "corv_navy", "corv_navy2", "corv_gold"),
    "fieldpack": (1, "ochre2", "rust2", "gunmetal"),
    "mule": (2, "steel2", "gunmetal", "hazard"),
}


def _model():
    m = V.Model(SX, SY, SZ)
    m.extra["facing"] = "+x"
    m.extra["fine"] = 0.5
    return m


def _seed(name):
    return sum(ord(c) * (i + 3) for i, c in enumerate(name)) % 9973


def _finish(m, name):
    """The people's rough finish at fine scale: tone dapple, the colour slot
    dappled with its own shade, form shading under every plate."""
    return KR.finish(m, seed=_seed(name), dapple=0.22, light=0.35, livery=0.3, shade=0.6,
                     keep=("dark", "ivory", "ivory2", "glass", "window"), bump=0.0)


def _grid(m):
    x, y, z = m._grid()
    return np.broadcast_arrays(x, y, z)


def sym(m, x0, y0, z0, x1, y1, z1, mat, **kw):
    """A box and its mirror across y = 0 (y0..y1 on the left, -y1..-y0 on
    the right)."""
    m.box(x0, y0, z0, x1, y1, z1, mat, **kw)
    m.box(x0, -y1, z0, x1, -y0, z1, mat, **kw)


def seg(m, a, b, r, mat, mirror=False, **kw):
    """Every cell within r of the segment a-b (straps, horns, spikes)."""
    x, y, z = _grid(m)
    for sg in ((1.0,), (1.0, -1.0))[int(mirror)]:
        pa = np.array([a[0], a[1] * sg, a[2]], float)
        pb = np.array([b[0], b[1] * sg, b[2]], float)
        ab = pb - pa
        p = np.stack([x, y, z], -1) - pa
        t = np.clip((p @ ab) / max(ab @ ab, 1e-6), 0.0, 1.0)
        d = p - t[..., None] * ab
        m.fill((d ** 2).sum(-1) <= r * r, mat, **kw)


def rbox(m, x0, y0, z0, x1, y1, z1, mat):
    KI.round_box(m, x0, y0, z0, x1, y1, z1, mat)


# ------------------------------------------------------------------ legs


def _no_wrap(shape, axis, s):
    k = np.ones(shape, bool)
    sl = [slice(None)] * 3
    if s > 0:
        sl[axis] = slice(0, s)
    else:
        sl[axis] = slice(shape[axis] + s, shape[axis])
    k[tuple(sl)] = False
    return k


def _dilate(mask, dx=(1, 1), dy=(1, 1), dz=(0, 0)):
    """Grow a 3D mask by up to dx[0] cells toward -x, dx[1] toward +x and so
    on (each a separate shift, so the shell follows the shape)."""
    out = mask.copy()
    for axis, (neg, pos) in ((0, dx), (1, dy), (2, dz)):
        base = out.copy()
        for s in range(1, neg + 1):
            out |= np.roll(base, -s, axis=axis) & _no_wrap(base.shape, axis, -s)
        for s in range(1, pos + 1):
            out |= np.roll(base, s, axis=axis) & _no_wrap(base.shape, axis, s)
    return out


def _leg_mask(pose):
    """The body's leg voxels (boots, shins, thighs) for a pose at fine
    scale, centred in the suit box, and the pose's hip height (fine)."""
    if pose == "sit":
        import station_hall as SH
        src = SH.build_body_sit()
        hip = 4
    else:
        src = C.body(pose)
        hip = 7
    up = src.g.repeat(F, 0).repeat(F, 1).repeat(F, 2)
    g = np.zeros((SX, SY, SZ), np.uint8)
    oi, oj = (SX - up.shape[0]) // 2, (SY - up.shape[1]) // 2
    g[oi:oi + up.shape[0], oj:oj + up.shape[1], :up.shape[2]] = up
    z = np.arange(SZ)[None, None, :]
    return (g != 0) & (z < hip * F), hip * F


def legs(key, pose):
    """Leg armour as a shell round the body's legs for this pose (so it
    can never drift off them), in the set's leg style:
      wrap     cloth wraps in bands, a shin guard and knee pad
      sleek    a fitted skin with a plated shin and a glowing knee seam
      plated   thigh and shin plates, a knee cap, a hip belt with tassets
      greaves  segmented thighs, ridged greaves with a forward knee spike
      armored  thick plate all round, a skirt of faulds, wide boots"""
    d = SETS[key]
    m = _model()
    legm, hip = _leg_mask(pose)
    X, Y, Z = _grid(m)
    style = d["legs"]
    sit = pose == "sit"
    shell = _dilate(legm, dx=(1, 1), dy=(1, 1)) & ~legm
    shell &= ~((np.abs(Y) < 1.0) & (Z > 2.0))          # keep the legs apart
    zb = Z
    if sit:
        boot = zb < 2.5
        knee = (X > 4.0) & (zb >= 5.0)
        thigh = (zb >= 5.0) & ~knee
        shin = ~boot & ~thigh & ~knee
    else:
        boot = zb < 4.0
        knee = (zb >= 7.5) & (zb < 10.5)
        thigh = zb >= 10.5
        shin = ~boot & ~knee & ~thigh
    front = X > 0.5 if not sit else X > 2.0
    mats = np.zeros(m.g.shape, np.uint8)
    if style == "wrap":
        band = (np.floor(Z) % 3 != 0)
        mats[(thigh | shin) & band] = M[d["cloth"]]
        mats[shin & front] = M[d["main"]]
        mats[knee & front] = M[d["trim"]]
        mats[knee & ~front] = M[d["cloth"]]
    elif style == "sleek":
        mats[thigh | shin | knee] = M[d["main2"]]
        mats[shin & front] = M[d["main"]]
        mats[knee & front] = M[d["glow"]] if d["tier"] >= 2 else M[d["trim"]]
        mats[thigh & front] = M[d["main"]]
    elif style == "plated":
        mats[thigh | shin] = M[d["main"]]
        mats[knee] = M[d["main2"]]
        mats[knee & front] = M[d["trim"]]
    elif style == "greaves":
        mats[thigh] = np.where(np.floor(Z[thigh]) % 2 == 0, M[d["main"]], M[d["main2"]])
        mats[shin | knee] = M[d["main"]]
        mats[knee & front] = M[d["trim"]]
    else:  # armored
        mats[thigh | shin | knee] = M[d["main"]]
        mats[knee & front] = M[d["trim"]]
    if d["boots"] == "plain":
        mats[boot] = M["gunmetal2"] if d["cls"] == 0 else M[d["main2"]]
    elif d["boots"] == "work":
        mats[boot] = M["gunmetal2"]
        mats[boot & front & (zb < 2.0)] = M["hazard"]
    else:  # claw
        mats[boot] = M[d["main2"]]
    sel = shell & (mats != 0)
    m.g[sel] = mats[sel]
    if style == "armored":
        # thicker plate round the shins and boots, and a wide sole
        outer = _dilate(legm & (Z < 9.0), dx=(2, 2), dy=(2, 2)) & (m.g == 0) & ~legm
        outer &= ~((np.abs(Y) < 1.0) & (Z > 2.0))
        m.g[outer & (Z < 4.0)] = M[d["main2"]]
        m.g[outer & (Z >= 4.0) & (np.abs(Y) > 3.0)] = M[d["main"]]
    if style == "greaves" and not sit:
        # a forward knee spike on each leg
        for sg in (1, -1):
            cells = legm & (Z >= 8.0) & (Z < 10.0) & (Y * sg > 0)
            if cells.any():
                xs = X[cells].max()
                ys = Y[cells].mean()
                seg(m, (xs + 1.0, ys, 9.0), (xs + 3.0, ys, 11.0), 0.8, d["trim"])
    if d["boots"] == "claw" and not sit:
        toe = _dilate(legm & (Z < 1.0), dx=(0, 2), dy=(0, 0)) & (m.g == 0) & ~legm
        m.g[toe & (Z < 1.0)] = M[d["trim"]]
    # hips: belt and, by style, tassets or a skirt of faulds
    hz = hip
    if style in ("plated", "armored", "greaves"):
        m.box(-5, -6, hz - 2, 5, 6, hz + 1, d["cloth"], only_empty=True)
        if style == "armored":
            for (x0, x1) in ((4, 6), (-6, -4)):
                m.box(x0, -5, hz - 5, x1, 5, hz, d["main2"], only_empty=True)
            sym(m, -3, 6, hz - 5, 3, 7, hz, d["main2"], only_empty=True)
        else:
            m.box(4, -5, hz - 4, 5, -1, hz - 1, d["main2"], only_empty=True)
            m.box(4, 1, hz - 4, 5, 5, hz - 1, d["main2"], only_empty=True)
    else:
        m.box(-5, -6, hz - 1, 5, 6, hz + 1, d["cloth"], only_empty=True)
    # livery stripe down the outside of each thigh
    stripe = (np.abs(Y) > 5.0) & thigh & (np.abs(X - (2.0 if sit else 0.0)) < 1.0) & (m.g != 0)
    m.g[stripe] = M["orange"]
    return _finish(m, "legs_%s_%s" % (key, pose.rstrip("h")))   # in-betweens share the contact seed


# ------------------------------------------------------------------ torso


def _pads(m, d):
    """Shoulder armour over the tops of the arms (arms at y +-6..8)."""
    st, main, main2, trim, cls = d["pads"], d["main"], d["main2"], d["trim"], d["cls"]
    w = 9 + (1 if cls == 2 else 0)
    if st == "round":
        for sg in (1, -1):
            y0, y1 = (5, w) if sg > 0 else (-w, -5)
            rbox(m, -3, y0, 23, 3, y1, 27 + (cls == 2), main)
            m.box(-3, y0, 23, 3, y1, 24, main2)
    elif st == "angular":
        sym(m, -3, 5, 25, 3, 8, 27, main)
        sym(m, -3, 6, 23, 3, w, 25, main)
        sym(m, -3, 7, 21, 3, w, 23, main2)
        sym(m, 2, 6, 23, 3, w, 25, trim, only_solid=True)
    elif st == "layered":
        sym(m, -3, 5, 25, 3, 9, 27, main)
        sym(m, -3, 6, 23, 3, w, 25, main2)
        sym(m, -3, 7, 21, 3, w, 23, main)
        sym(m, -3, 8, 24, 3, w, 25, trim, only_solid=True)
    elif st == "spiked":
        sym(m, -3, 5, 23, 3, w, 27, main)
        sym(m, -3, 5, 23, 3, w, 24, main2)
        seg(m, (0.0, 7.5, 27.0), (-1.0, 8.5, 31.0), 0.8, trim, mirror=True)
    elif st == "high":
        sym(m, -3, 5, 23, 3, 9, 27, main)
        sym(m, -2, 4, 27, 2, 6, 31, main2)              # neck guards
        sym(m, 2, 5, 23, 3, 9, 24, trim)
    elif st == "asym":
        # one big pad on the left shoulder, a strap across to the right
        m.box(-4, 5, 21, 4, w + 1, 28, main)
        m.box(-4, 5, 26, 4, w + 1, 28, main2)
        m.box(3, 6, 21, 4, w + 1, 23, trim)
        seg(m, (4.5, 5.0, 26.0), (4.5, -5.0, 17.0), 0.7, d["cloth"])


def torso(key):
    """Torso armour over the body's torso (fine: x -4..4, y -6..6, z
    14..28) in the set's chest style, with its shoulders, collar and back."""
    d = SETS[key]
    main, main2, trim, glow, cloth, cls = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["cls"]
    m = _model()
    t = 1 + cls                     # plate thickness (fine voxels)
    ch = d["chest"]
    # base shell: front and back plates; medium and heavy wrap the sides
    # under the arms too
    m.box(4, -6, 16, 4 + t, 6, 27, main)
    m.box(-4 - t, -6, 16, -4, 6, 27, main2)
    if cls >= 1:
        sym(m, -4, 6, 15, 4, 7, 21, main2)
    m.box(-5, -7, 14, 5, 7, 16, cloth)                     # belt
    sym(m, 4, 3, 13, 6, 6, 16, cloth)                      # belt pouches
    if ch == "hivis":
        m.box(4, -6, 16, 5, 6, 27, main)
        for z0 in (18, 23):
            m.box(4, -6, z0, 5, 6, z0 + 1, "white")
            m.box(-5, -6, z0, -4, 6, z0 + 1, "white")
        m.box(4, -1, 16, 5, 1, 27, trim)                  # zip
        m.box(4, 3, 19, 6, 5, 22, main2)                  # radio pouch
    elif ch == "poncho":
        m.box(-5, -7, 15, 5, 7, 27, cloth)
        m.box(-6, -7, 12, 6, 7, 15, cloth, only_empty=True)
        seg(m, (5.0, 6.0, 26.0), (5.0, -6.0, 15.0), 0.8, trim)   # bandolier
        for zz in range(16, 26, 3):
            m.box(5, -6 + (26 - zz) - 1, zz, 6, -6 + (26 - zz) + 1, zz + 1, "brass")
        rnd = np.random.RandomState(_seed(key))
        pm = (m.g == M[cloth]) & (rnd.rand(*m.g.shape) < 0.08)
        m.g[pm] = M[main]
    elif ch == "ribbed":
        for y in range(-5, 6, 3):
            m.box(4, y, 16, 6, y + 1, 27, main2)
            m.box(5, y + 1, 17, 6, y + 2, 26, glow)
        m.box(-5, -1, 15, -4, 1, 27, glow)
    elif ch == "vest":
        m.box(4, -6, 16, 5, 6, 26, main)
        sym(m, 5, 1, 17, 6, 4, 21, main2)                 # pockets
        sym(m, -4, 2, 26, 4, 4, 27, trim)                 # straps
        m.box(5, -6, 22, 6, 6, 23, trim)                  # trim band
    elif ch == "cloak":
        m.box(-6, -7, 15, 5, 7, 28, cloth)
        m.box(-7, -7, 9, -5, 7, 15, cloth, only_empty=True)   # tails behind
        m.box(4, -5, 10, 5, 5, 15, cloth, only_empty=True)    # and in front
        for y in (-3, 2):
            m.box(5, y, 15, 6, y + 1, 27, trim)          # seams
        m.box(-6, -1, 15, -5, 1, 28, glow)
    elif ch == "harness":
        m.box(4, -6, 16, 5, 6, 26, main2)
        seg(m, (5.5, 6.0, 26.0), (5.5, -5.0, 16.0), 0.7, trim)
        seg(m, (5.5, -6.0, 26.0), (5.5, 5.0, 16.0), 0.7, trim)
        sym(m, 5, 2, 15, 7, 5, 18, main)                  # chest pouches
        m.box(5, -1, 20, 6, 1, 22, glow)
    elif ch == "slab":
        rbox(m, 4, -6, 15, 4 + t + 2, 6, 28, main)
        for z0 in range(17, 23, 2):
            m.box(4 + t + 1, -4, z0, 4 + t + 2, 4, z0 + 1, "dark")    # vents
        m.box(4 + t + 1, -1, 24, 4 + t + 2, 1, 26, glow)               # chest light
        m.box(4 + t + 1, -6, 27, 4 + t + 2, 6, 28, trim)
    elif ch == "cuirass":
        rbox(m, 4, -6, 15, 4 + t + 1, 6, 28, main)
        m.box(4 + t + 1, -1, 17, 4 + t + 2, 1, 26, main2)              # centre ridge
        for z0 in (17, 20):
            m.box(4 + t, -5, z0, 4 + t + 1, 5, z0 + 1, main2)          # ab lines
        m.box(4, -6, 26, 4 + t + 1, 6, 28, trim)
        m.box(4 + t + 1, 2, 23, 4 + t + 2, 4, 25, glow)
    elif ch == "segmented":
        for i, z0 in enumerate(range(15, 28, 3)):
            mat = main if i % 2 == 0 else main2
            m.box(4, -6, z0, 4 + t + (i % 2), 6, z0 + 2, mat)
            m.box(-4 - t - (i % 2), -6, z0, -4, 6, z0 + 2, mat)
        X, Y, Z = _grid(m)
        rv = (m.g != 0) & (np.floor(Z) % 3 == 1) & (np.floor(Y) % 3 == 0) & (np.abs(X) > 4.0)
        m.g[rv] = M["steel"]
    elif ch == "carapace":
        for i, (z0, z1, dx) in enumerate(((23, 28, 1), (19, 24, 2), (15, 20, 1))):
            rbox(m, 4, -6 + i, z0, 4 + t + dx, 6 - i, z1, main if i != 1 else main2)
            m.box(4 + t + dx - 1, -1, z0, 4 + t + dx, 1, z1, trim)
        for z0 in (17, 21, 25):
            m.box(-4 - t - 1, -1, z0, -4 - t, 1, z0 + 2, trim)          # dorsal spines
    _pads(m, d)
    # collar
    col = d["collar"]
    if col == "ring":
        m.box(-4, -5, 27, 4, 5, 29, trim)
        m.box(-3, -4, 27, 3, 4, 29, 0)
    elif col == "high":
        m.box(-6, -6, 27, -3, 6, 32, main2)
        m.box(-6, -6, 31, -3, 6, 32, trim)
    elif col == "scarf":
        m.box(-4, -5, 26, 5, 5, 29, cloth)
        m.box(-3, -4, 27, 3, 4, 29, 0)
        m.box(-6, 1, 20, -4, 3, 27, cloth, only_empty=True)            # tail
    # back
    bk = d["back"]
    if bk == "tank":
        for y in (-4, 1):
            rbox(m, -9, y, 17, -5, y + 3, 26, "steel")
            m.box(-9, y, 25, -5, y + 3, 26, glow)
    elif bk == "spine":
        m.box(-6 - cls, -1, 15, -5 - cls, 1, 28, glow)
    elif bk == "vents":
        for z0 in range(18, 26, 2):
            m.box(-5 - t, -4, z0, -4 - t, 4, z0 + 1, "dark")
    elif bk == "cape":
        m.box(-6 - t, -6, 10, -5 - t, 6, 27, cloth, only_empty=True)
        m.box(-6 - t, -6, 10, -5 - t, 6, 11, trim)
    elif bk == "fins":
        m.box(-9, -1, 20, -5, 1, 30, trim)
    elif bk == "power":
        rbox(m, -11, -5, 15, -5 - t + 1, 5, 28, "gunmetal")
        m.box(-11, -3, 19, -10, 3, 24, glow)
        m.box(-11, -5, 27, -5 - t + 1, 5, 28, trim)
    # livery: a panel of your armour colour on every set
    if ch in ("cuirass", "slab"):
        m.box(4 + t + 1, -4, 18, 4 + t + 2, -2, 22, "orange", only_solid=True)
    elif ch in ("poncho", "cloak"):
        m.box(-6, -6, 24, -5, 6, 25, "orange", only_solid=True)
    else:
        m.box(4, -6, 25, 4 + t + 2, -4, 27, "orange", only_solid=True)
    return _finish(m, "torso_" + key)


# ----------------------------------------------------------------- helmet


def helmet(key):
    """Helmets over the head (fine: x -4..4, y -4..4, z 28..38), each set
    its own shape."""
    d = SETS[key]
    main, main2, trim, glow, cloth, cls = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["cls"]
    m = _model()
    h = d["helm"]
    if h == "hardhat":
        rbox(m, -5, -5, 35, 5, 5, 40, main)
        m.box(-6, -6, 35, 7, 6, 36, main)                          # brim
        m.box(-4, -1, 39, 4, 1, 40, main2)                         # ridge
        m.box(6, -1, 36, 7, 1, 38, "lamp_white")                   # headlamp
        sym(m, -1, 4, 29, 1, 5, 35, cloth)                         # chin strap
        m.box(4, -4, 29, 5, 4, 31, cloth)
    elif h == "goggle":
        rbox(m, -5, -5, 35, 4, 5, 39, main)
        m.box(-5, -5, 33, 5, 5, 35, cloth)                         # goggle strap
        sym(m, 4, 1, 33, 6, 3, 36, glow)                           # lenses
        m.box(4, -4, 28, 6, 4, 32, cloth)                          # scarf mask
        m.box(-5, -5, 28, -3, 5, 33, cloth)
    elif h == "dome":
        m.ellipsoid((0.5, 0.0, 33.5), (6.0, 6.0, 6.5), "glass")
        m.ellipsoid((0.5, 0.0, 33.5), (4.6, 4.6, 5.2), 0)
        m.box(-5, -5, 27, 5, 5, 29, main)                          # neck ring
        m.box(-5, -1, 38, -2, 1, 41, trim)                         # rear fin
        m.box(4, -3, 30, 6, 3, 31, glow)                           # chin light
    elif h == "visor":
        rbox(m, -5, -5, 28, 5, 5, 39, main)
        m.box(4, -5, 32, 6, 5, 35, "window")
        m.box(5, -4, 33, 6, 4, 34, glow)
        m.box(-5, -5, 30, 5, 5, 31, trim, only_solid=True)        # side band
        m.box(-5, -1, 38, 3, 1, 39, main2)
    elif h == "hood":
        rbox(m, -6, -5, 28, 4, 5, 41, cloth)
        m.box(3, -3, 29, 5, 3, 37, "dark")                         # shadowed face
        sym(m, 4, 1, 33, 5, 3, 34, glow)                           # eyes
        m.box(-7, -3, 29, -5, 3, 39, cloth, only_empty=True)       # hood drape
        m.box(-6, -1, 36, 4, 1, 37, trim, only_solid=True)
    elif h == "beak":
        rbox(m, -5, -5, 28, 5, 5, 39, main)
        m.box(5, -3, 30, 7, 3, 34, main2)                          # beak
        m.box(7, -1, 30, 9, 1, 33, trim)
        sym(m, 4, 2, 34, 6, 4, 36, glow)                           # twin optics
        m.box(-3, 3, 39, -2, 4, 45, "gunmetal")                    # relay mast
        m.box(-3, 3, 45, -2, 4, 46, glow)
    elif h == "welder":
        m.box(-5, -5, 28, 6, 5, 39, main)
        m.box(6, -5, 28, 7, 5, 38, main2)                          # face plate
        m.box(7, -4, 33, 8, 4, 35, glow)                           # slit
        for z0 in (29, 31):
            m.box(7, -3, z0, 8, 3, z0 + 1, "dark")                 # grille
        m.box(-5, -5, 38, 6, 5, 39, trim)
    elif h in ("bucket", "tee", "hazard"):
        rbox(m, -5, -6, 28, 6, 6, 40, main)
        m.box(6, -5, 36, 7, 5, 37, main2)                          # brow
        if h == "tee":
            m.box(6, -4, 34, 7, 4, 36, glow)
            m.box(6, -1, 30, 7, 1, 36, glow)
        elif h == "hazard":
            m.box(6, -1, 33, 7, 1, 35, glow)                       # mono eye
            X, Y, Z = _grid(m)
            st = ((np.floor(X) + np.floor(Y)) % 4 < 2) & (np.abs(Y) < 3.0)
            m.paint_top(st[:, :, 0], "hazard_k")
        else:
            m.box(6, -4, 33, 7, 4, 35, glow)
            for z0 in (29, 31):
                m.box(6, -3, z0, 7, 3, z0 + 1, "dark")
        sym(m, -2, 6, 31, 2, 7, 36, trim)                          # ear plates
    elif h == "skull":
        rbox(m, -5, -4, 28, 5, 4, 39, main)
        sym(m, 3, 3, 28, 6, 5, 33, main2)                          # cheek plates
        m.box(5, -1, 34, 6, 1, 36, glow)                           # mono eye
        for x0, zt in ((-3, 43), (-1, 44), (1, 42)):
            m.box(x0, -1, 39, x0 + 1, 1, zt, trim)                 # spines
    elif h == "crest":
        rbox(m, -5, -5, 28, 5, 5, 39, main)
        m.box(-6, -1, 39, 4, 1, 43, trim)                          # fin
        m.box(-6, -1, 41, 2, 1, 43, glow, only_solid=True)
        m.box(5, -4, 33, 6, 4, 35, glow)                           # slit
        sym(m, 3, 4, 29, 5, 6, 33, main2)                          # jaw
    elif h == "furnace":
        m.box(-5, -5, 28, 6, 5, 40, main)
        m.box(6, -5, 28, 7, 5, 39, main2)
        m.box(7, -4, 33, 8, 4, 34, glow)                           # ember slit
        X, Y, Z = _grid(m)
        rv = (m.g != 0) & (np.floor(Z) % 3 == 0) & (np.floor(Y) % 3 == 0)
        m.g[rv] = M["steel"]
        m.box(-5, -5, 39, 6, 5, 40, trim)
    elif h == "rebreather":
        rbox(m, -5, -6, 28, 6, 6, 40, main)
        m.box(6, -4, 34, 7, 4, 36, "window")                       # visor band
        m.box(6, -2, 29, 8, 2, 32, "dark")                         # mouth grille
        for sg in (1, -1):
            m.cylinder((0.0, 7.0 * sg, 28.0), 1.6, 7.0, "z", "steel")
            m.box(-1, 6 * sg - (1 if sg < 0 else 0), 34, 1, 7 * sg + (1 if sg > 0 else 0), 35, trim)
    elif h == "knight":
        m.box(-6, -6, 27, 6, 6, 40, main)
        m.box(6, -4, 34, 7, 4, 35, "window")
        m.box(6, -1, 30, 7, 1, 37, "window")
        m.box(-4, -1, 40, 4, 1, 42, trim)                          # crest
        m.box(-6, -6, 27, 6, 6, 28, trim)
    elif h == "horned":
        rbox(m, -5, -5, 28, 5, 5, 39, main)
        sym(m, 4, 1, 34, 6, 3, 35, glow)
        seg(m, (0.0, 5.0, 37.0), (-2.0, 8.0, 40.0), 1.0, trim, mirror=True)
        seg(m, (-2.0, 8.0, 40.0), (-5.0, 8.0, 45.0), 0.8, trim, mirror=True)
        m.box(4, -3, 28, 6, 3, 31, main2)                          # mandible guard
    # livery: a stripe of your helmet colour
    if h not in ("hood", "dome", "goggle", "hardhat"):
        m.box(-5, -1, 39, 1, 1, 40, "orange", only_solid=True)
    elif h == "hardhat":
        m.box(-5, -6, 35, 7, -5, 36, "orange", only_solid=True)
    elif h == "goggle":
        m.box(-5, -5, 38, 3, -4, 39, "orange", only_solid=True)
    elif h == "dome":
        m.box(-5, -5, 27, 5, 5, 28, "orange", only_solid=True)
    else:
        m.box(-6, -1, 37, 4, 1, 38, "orange", only_solid=True)
    return _finish(m, "helmet_" + key)


# --------------------------------------------------------------- backpacks


def pack(key):
    """Backpacks on the back, behind the torso armour (fine x -18..-6).
    The gunrunner harness carries a second big gun instead of much kit:
    a slim frame with two rifle clamps at the shoulders."""
    cls, main, main2, trim = PACKS[key]
    m = _model()
    if key == "satchel":
        rbox(m, -12, -4, 16, -6, 4, 26, main)
        m.box(-12, -4, 24, -6, 4, 26, main2)                       # flap
        m.box(-12, -1, 20, -11, 1, 22, trim)                       # buckle
    elif key == "harness":
        seg(m, (-6.0, 6.0, 27.0), (-6.0, -5.0, 15.0), 0.8, main)   # crossed straps
        seg(m, (-6.0, -6.0, 27.0), (-6.0, 5.0, 15.0), 0.8, main)
        m.box(-9, -3, 17, -6, 3, 23, main2)                        # pouch
        for sg in (1, -1):
            m.box(-10, 4 * sg - (2 if sg < 0 else 0), 24, -7, 4 * sg + (2 if sg > 0 else 0), 27, "gunmetal2")   # clamps
            m.box(-10, 4 * sg - (2 if sg < 0 else 0), 26, -9, 4 * sg + (2 if sg > 0 else 0), 27, trim)
    elif key == "sling":
        rbox(m, -12, -6, 18, -6, 2, 28, main)
        m.box(-12, -6, 26, -6, 2, 28, trim)
        m.box(-8, 2, 18, -6, 6, 26, main2)                         # strap
    elif key == "fieldpack":
        rbox(m, -14, -6, 14, -6, 6, 28, main)
        m.box(-14, -6, 26, -6, 6, 28, main2)
        sym(m, -14, 5, 16, -10, 7, 24, main2)                      # side pouches
        m.box(-14, -2, 14, -12, 2, 18, "orange")                   # bedroll tag
        m.box(-12, -6, 28, -8, 6, 31, "olive2")                    # bedroll
    else:  # mule: an open frame with a cargo case strapped on
        for y in (-6, 4):
            m.box(-16, y, 10, -14, y + 2, 34, trim)
            m.box(-8, y, 10, -6, y + 2, 34, "gunmetal")
        m.box(-16, -6, 32, -6, 6, 34, "gunmetal")
        m.box(-14, -6, 14, -8, 6, 30, main)                        # case
        m.box(-14, -4, 20, -8, 4, 22, "orange")
        m.box(-16, -2, 24, -14, 2, 28, "lamp_amber")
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
