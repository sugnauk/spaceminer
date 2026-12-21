"""Beltbreaker v0.23 CHARACTERS: the customisable player (body, head,
hair, helmet, clothes and armour as separate layers drawn on top of each
other) and the on-foot enemies (bandits, rust clans, alien husks).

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

import interior as I  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
SX, SY, SZ = 14, 12, 22        # shared layer box (even, so pivots match)

POSES = {
    "idle": (0.0, 0.0, 0.0, 0.0),
    "walk0": (2.0, -2.0, -1.5, 1.5),
    "walk1": (-2.0, 2.0, 1.5, -1.5),
    # v0.57 in-betweens: half strides between a contact pose and the
    # passing (idle) pose, so the walk cycle runs 8 frames instead of 2
    "walk0h": (1.0, -1.0, -0.75, 0.75),
    "walk1h": (-1.0, 1.0, 0.75, -0.75),
    "climb0": (0.0, 0.0, -1.5, 1.5),
    "climb1": (0.0, 0.0, 1.5, -1.5),
    "aim": (0.0, 0.0, 3.5, 3.5),
}


def _model():
    return V.Model(SX, SY, SZ)


# Weapon-up arm poses, each with every leg pose so you can walk with your
# gun raised: "aim" (a pistol out in both hands), "rifle" (a long gun at
# the right shoulder, left hand on the handguard). The gun itself is its
# own layer (guns.py vx_chr_gun_*), drawn at the spot these hands make.
ARM_POSES = ("aim", "rifle")
ARM_LEGS = ("walk0", "walk0h", "walk1", "walk1h")


def _segment(m, a, b, r, mat):
    """A limb from point a to point b (body voxels, centred x/y, z up):
    every cell whose centre lies within r of the segment."""
    x, y, z = m._grid()
    x, y, z = np.broadcast_arrays(x, y, z)
    a = np.array(a, float)
    b = np.array(b, float)
    ab = b - a
    p = np.stack([x, y, z], -1) - a
    t = np.clip((p @ ab) / max(ab @ ab, 1e-6), 0.0, 1.0)
    d = p - t[..., None] * ab
    m.fill((d ** 2).sum(-1) <= r * r, mat)


def _arms(m, kind, s):
    """Both arms for a weapon-up pose, with gloved hands at the grip."""
    if kind == "aim":
        # both arms forward, a pistol out in front (hands at x 5..7)
        for (y0, y1) in ((2, 3), (-3, -2)):
            m.box(0, y0, 10, 5, y1, 12, s["arm"])
        m.box(5, -2, 10, 7, 2, 12, s["hand"])
        return
    # rifle: the right hand on the grip under the right shoulder, the left
    # reaching across to the handguard
    _segment(m, (0.0, -3.5, 11.5), (0.8, -4.0, 9.6), 0.8, s["arm"])
    _segment(m, (0.8, -4.0, 9.6), (3.0, -2.2, 10.4), 0.8, s["arm"])
    m.box(2.5, -3, 9.5, 4.5, -1, 11.5, s["hand"])
    _segment(m, (0.0, 3.5, 11.5), (3.6, 2.6, 10.4), 0.8, s["arm"])
    _segment(m, (3.6, 2.6, 10.4), (7.2, -0.5, 11.0), 0.8, s["arm"])
    m.box(6.5, -1.5, 10, 8.5, 0.5, 12, s["hand"])


def body(pose, s=None):
    """Flight-suit body without a head: legs, torso, arms. The suit's
    panels are orange (suit colour slot); boots, belt and gloves gunmetal.
    A weapon-up pose is "aim" / "rifle", optionally with a walk frame
    ("rifle_walk0"): those arms over that pose's legs."""
    s = s or dict(boot="gunmetal", shin="white2", thigh="orange", belt="gunmetal", torso="orange",
                  arm="orange", hand="gunmetal", pad="white")
    m = _model()
    arms = ""
    if pose.split("_")[0] in ARM_POSES:
        arms, _, legs = pose.partition("_")
        pose = legs or "idle"
    fa, fb, aa, ab = POSES[pose]
    climb = pose.startswith("climb")
    if not climb:
        for (y0, y1, f) in ((1, 3, fa), (-3, -1, fb)):
            KI.limb(m, y0, y1, 2, 5, f, f * 0.5, 2, s["shin"])
            KI.limb(m, y0, y1, 5, 8, f * 0.5, 0, 2, s["thigh"])
            bx = int(round(f))
            lift = 1 if f < -0.5 else 0
            m.box(bx - 1, y0, lift, bx + 2, y1, 2, s["boot"])
            if lift:
                m.box(bx - 1, y0, 0, bx + 1, y1, 1, s["boot"])
    else:
        I._climb_legs(m, s, raised_a=(pose == "climb0"))
    m.box(-2, -3, 7, 2, 3, 8, s["belt"])
    m.box(-2, -3, 8, 2, 3, 13, s["torso"])
    m.box(1, -1, 9, 2, 1, 12, "white2")                 # chest seam
    m.box(-1, -1, 13, 1, 1, 14, "ivory2")              # neck
    if arms:
        _arms(m, arms, s)
    else:
        for (y0, y1, a) in ((3, 4, aa), (-4, -3, ab)):
            KI.limb(m, y0, y1, 7, 12, a, 0, 2, s["arm"])
            bx = int(round(a))
            m.box(bx - 1, y0, 5, bx + 1, y1, 7, s["hand"])
    for yy in ((-4, -3), (3, 4)):
        m.box(-1, yy[0], 12, 1, yy[1], 13, s["pad"])
    m.extra["facing"] = "+x"
    return m


def head(shape):
    """Head with the skin painted orange (skin tone slot), eyes dark.
    v0.28: a size smaller (4 x 4 x 5) so head plus hair fills the same
    6 x 6 x 6 space as the original spacer's helmet."""
    m = _model()
    if shape == "round":
        KI.round_box(m, -2, -2, 14, 2, 2, 19, "orange")
    elif shape == "square":
        m.box(-2, -2, 14, 2, 2, 19, "orange")
    else:  # long
        KI.round_box(m, -2, -2, 14, 2, 2, 20, "orange")
        m.box(-2, -1, 14, 2, 1, 20, "orange")
    for yy in (-1.5, 1.5):
        i, j = K.idx(m, 1.5, yy)
        m.g[i, j, 17] = M["dark"]
    for yy in (0.5, -0.5):
        i, j = K.idx(m, 1.5, yy)
        m.g[i, j, 15] = M["orange2"]
    # v0.35 depth: a nose one voxel proud, ears, a brow shadow over the eyes
    K.vox(m, 2.5, 0.5, 16, "orange")
    for yy in (-2.5, 2.5):
        K.vox(m, -0.5, yy, 16, "orange2")
    for yy in (-1.5, 1.5):
        i, j = K.idx(m, 1.5, yy)
        if m.g[i, j, 18]:
            m.g[i, j, 18] = M["orange2"]
    m.extra["facing"] = "+x"
    return m


def hair(style):
    """Hair as a thin shell over the (v0.28 smaller) head, orange (hair
    colour slot). Head plus hair stays inside the original helmet's
    6 x 6 x 6 box, apart from the long styles down the back."""
    m = _model()
    if style == "buzz":
        m.box(-2, -2, 19, 2, 2, 20, "orange")
        m.box(-3, -2, 16, -2, 2, 19, "orange")
    elif style == "crop":
        m.box(-2, -3, 19, 2, 3, 20, "orange")
        m.box(-3, -3, 16, -2, 3, 20, "orange")
        m.box(-2, -3, 17, 1, -2, 19, "orange")
        m.box(-2, 2, 17, 1, 3, 19, "orange")
        m.box(1, -2, 19, 3, 2, 20, "orange")            # fringe
    elif style == "mohawk":
        m.box(-3, -1, 19, 2, 1, 21, "orange")
        m.box(-3, -1, 15, -2, 1, 19, "orange")
    elif style == "long":
        m.box(-2, -3, 19, 2, 3, 20, "orange")
        m.box(-4, -3, 11, -2, 3, 20, "orange")          # down the back
        m.box(-2, -3, 14, 1, -2, 19, "orange")
        m.box(-2, 2, 14, 1, 3, 19, "orange")
    elif style == "bun":
        m.box(-2, -2, 19, 2, 2, 20, "orange")
        m.box(-3, -2, 16, -2, 2, 19, "orange")
        KI.round_box(m, -5, -1, 17, -2, 1, 20, "orange")
    elif style == "braids":
        m.box(-2, -3, 19, 2, 3, 20, "orange")
        for yy in (-3, 2):
            m.box(-3, yy, 10, -1, yy + 1, 19, "orange")
            for zz in range(11, 19, 3):
                m.box(-3, yy, zz, -1, yy + 1, zz + 1, "orange2")
    _strands(m, seed=sum(map(ord, style)))
    m.extra["facing"] = "+x"
    return m


def _strands(m, seed=1, tuft=0.3):
    """v0.35: hair reads as strands and tufts, not a painted cap: loose
    voxels proud of the top, and the slot colour dappled with its shade."""
    rnd = np.random.RandomState(seed)
    h = m.heights()
    for (i, j) in zip(*np.nonzero(h > 0)):
        k = h[i, j]
        if k < m.sz and m.g[i, j, k - 1] == M["orange"] and rnd.rand() < tuft:
            m.g[i, j, k] = M["orange"] if rnd.rand() < 0.6 else M["orange2"]
    KR.finish(m, seed=seed, dapple=0.0, livery=0.35, bump=0.12, zmin=12)


def helmet(style):
    """Helmets cover the head; orange is the helmet paint slot."""
    m = _model()
    if style == "classic":              # the original spacer's helmet and pack
        KI.round_box(m, -3, -3, 14, 3, 3, 20, "white")
        x, y, z = m._grid()
        m.fill((z < 15) & (m.g == M["white"]), "gunmetal")
        m.box(2, -2, 15, 3, 2, 18, "window")
        m.box(2, -2, 17, 3, 2, 18, "lamp_amber")
        m.box(1, -3, 15, 3, -2, 18, "window_dim", only_solid=True)
        m.box(1, 2, 15, 3, 3, 18, "window_dim", only_solid=True)
        m.paint_top(K.rect_mask(m, -3, -1, 3, 1), "orange")
        m.box(-3, -1, 16, -2, 1, 18, "cyan_dim", only_solid=True)
        # shoulder pads in the helmet's paint, the outer row one higher
        for yy in ((-4, -2), (2, 4)):
            m.box(-2, yy[0], 11, 2, yy[1], 14, "orange")
            oy = yy[0] if yy[0] < 0 else yy[1] - 1
            m.box(-2, oy, 14, 2, oy + 1, 15, "orange")
        # life-support pack on the back
        m.box(-3, -2, 8, -2, 2, 13, "gunmetal")
        m.box(-3, -1, 10, -2, 1, 12, "cyan_dim")
    elif style == "visor":                # open pilot's cap and visor band
        m.box(-3, -4, 19, 3, 4, 21, "orange")
        m.box(-4, -4, 17, -3, 4, 21, "orange")
        m.box(2, -3, 17, 4, 3, 18, "window")
        m.box(3, -3, 18, 4, 3, 19, "gunmetal")
    elif style == "dome":               # sealed EVA dome (the classic look)
        KI.round_box(m, -4, -4, 13, 4, 4, 21, "white")
        x, y, z = m._grid()
        m.fill((z < 14.5) & (m.g == M["white"]), "gunmetal")
        m.box(3, -3, 15, 4, 3, 19, "window")
        m.box(-4, -1, 16, -3, 1, 19, "cyan_dim", only_solid=True)
        m.paint_top(K.rect_mask(m, -4, -1, 4, 1), "orange")
    elif style == "combat":             # angular marine helmet, armoured jaw
        m.box(-4, -4, 14, 4, 4, 21, "orange")
        m.box(-4, -4, 20, 4, 4, 21, "orange2")
        m.box(3, -3, 16, 5, 3, 18, "red_glow")
        m.box(4, -2, 14, 5, 2, 16, "gunmetal")
        m.box(-5, -2, 15, -4, 2, 20, "gunmetal")
    elif style == "bounty":             # rare: T-visor hunter's helm with a fin
        m.box(-4, -4, 14, 4, 4, 21, "orange")
        m.box(3, -3, 17, 5, 3, 18, "dark")
        m.box(3, -1, 14, 5, 1, 18, "dark")
        m.box(-3, -1, 21, 3, 1, 23, "orange2")
        m.box(-4, -4, 15, 4, -3, 20, "gunmetal")
        m.box(-4, 3, 15, 4, 4, 20, "gunmetal")
    elif style == "relic":              # relic: an alien crown-helm, glowing seams
        KI.round_box(m, -4, -4, 14, 4, 4, 21, "orange")
        for yy in (-4, 0, 3):
            m.box(-1, yy, 21, 1, yy + 1, 23, "teal_glow")
        m.box(3, -3, 16, 5, 3, 17, "teal_glow")
        m.box(-4, -4, 18, 4, 4, 19, "teal_glow_dim", only_solid=True)
    m.extra["facing"] = "+x"
    return m


def torso(style):
    """Clothes and armour over the suit's torso and shoulders. Orange is the
    garment's colour slot."""
    m = _model()
    if style == "jacket":
        m.box(-3, -4, 7, 3, 4, 13, "orange")
        m.box(2, -1, 8, 3, 1, 13, "white2")              # open front
        m.box(-3, -4, 12, 3, 4, 13, "orange2")           # collar
    elif style == "coat":
        m.box(-3, -4, 3, 3, 4, 13, "orange")
        m.box(2, -1, 3, 3, 1, 13, "orange2")
        m.box(-4, -4, 11, -3, 4, 14, "orange2")          # high collar
    elif style == "hoodie":
        m.box(-3, -4, 7, 3, 4, 13, "orange")
        KI.round_box(m, -5, -3, 13, -2, 3, 18, "orange")  # hood down the back
        m.box(2, -2, 9, 3, 2, 10, "orange2")             # pocket
    elif style == "light":             # light rig: chest plate and pads
        m.box(1, -3, 8, 3, 3, 13, "orange")
        m.box(-3, -3, 9, -2, 3, 13, "gunmetal")
        for yy in ((-5, -3), (3, 5)):
            m.box(-2, yy[0], 11, 2, yy[1], 14, "orange2")
    elif style == "medium":            # marine plate
        m.box(-3, -4, 7, 3, 4, 14, "orange")
        m.box(2, -2, 9, 4, 2, 13, "gunmetal")
        for yy in ((-6, -4), (4, 6)):
            m.box(-3, yy[0], 10, 3, yy[1], 15, "orange")
            m.box(-3, yy[0], 14, 3, yy[1], 15, "orange2")
        K.vox(m, 3.5, 0.5, 12, "cyan")
    elif style == "heavy":             # juggernaut: big pauldrons, collar ring
        m.box(-4, -5, 5, 4, 5, 15, "orange")
        m.box(3, -3, 7, 5, 3, 14, "gunmetal")
        for yy in ((-7, -5), (5, 7)):
            KI.round_box(m, -4, yy[0], 10, 4, yy[1], 17, "orange")
            m.box(-4, yy[0], 16, 4, yy[1], 17, "orange2")
        m.box(-4, -3, 14, 4, 3, 16, "gunmetal2")
        m.box(4, -2, 11, 5, 2, 12, "red_glow")
    elif style == "stealth":           # shade weave: dark, close fitting, dim seams
        m.box(-3, -4, 5, 3, 4, 14, "dark")
        m.box(2, -3, 8, 3, 3, 13, "orange")
        for yy in (-4, 3):
            m.box(-3, yy, 6, 3, yy + 1, 13, "cyan_dim", only_solid=True)
    m.extra["facing"] = "+x"
    return m


ENEMY = {
    "bandit": dict(boot="gunmetal2", shin="rust2", thigh="rusty", belt="gunmetal2", torso="rust",
                   arm="rusty", hand="gunmetal2", pad="gunmetal", head="bandana", glow="lamp_red"),
    "rust": dict(boot="olive2", shin="olive", thigh="olive2", belt="ochre2", torso="olive",
                 arm="olive", hand="gunmetal2", pad="ochre", head="rust", glow="green_glow"),
    "husk": dict(boot="red_dark", shin="red2", thigh="red_dark", belt="red2", torso="red",
                 arm="red2", hand="red_dark", pad="red_dark", head="husk", glow="red_glow"),
    "guard": dict(boot="gunmetal2", shin="steel2", thigh="steel", belt="gunmetal2", torso="steel",
                  arm="steel", hand="gunmetal2", pad="ivory", head="guard", glow="teal_glow"),
}


def enemy(kind, pose):
    """On-foot enemies: one model with its own head and gear per pose."""
    s = ENEMY[kind]
    m = body(pose, s)
    if s["head"] == "bandana":
        KI.round_box(m, -3, -3, 14, 3, 3, 20, "ivory2")
        m.box(-3, -3, 15, 3, 3, 17, "red")               # face wrap
        m.box(-3, -3, 19, 3, 3, 20, "gunmetal2")
        m.box(2, -2, 17, 3, 2, 18, "lamp_red")           # goggles
    elif s["head"] == "rust":
        m.box(-3, -3, 14, 3, 3, 20, "olive2")
        m.box(2, -2, 16, 4, 2, 18, "green_glow")         # rebreather eyes
        m.box(2, -1, 14, 4, 1, 16, "gunmetal")           # filter
        m.box(-1, -1, 20, 1, 1, 22, "ochre")              # crest
    elif s["head"] == "husk":
        KI.round_box(m, -3, -3, 13, 4, 3, 21, "red_dark")
        m.box(3, -2, 16, 4, 2, 17, "red_glow")
        for yy in (-3, 2):
            m.box(-2, yy, 20, 0, yy + 1, 23, "red2")      # horns
    else:  # guard
        KI.round_box(m, -3, -3, 14, 3, 3, 20, "ivory")
        m.box(2, -3, 16, 3, 3, 18, "teal_glow")
    # chest light in the faction's glow
    K.vox(m, 2.5, 0.5, 11, s["glow"])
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
for _p in POSES:
    if _p != "aim":
        MODELS["vx_chr_body_" + _p] = (lambda p=_p: body(p))
for _a in ARM_POSES:
    for _l in ("",) + ARM_LEGS:
        _n = _a + ("_" + _l if _l else "")
        MODELS["vx_chr_body_" + _n] = (lambda p=_n: body(p))
for _h in ("round", "square", "long"):
    MODELS["vx_chr_head_" + _h] = (lambda h=_h: head(h))
for _h in ("buzz", "crop", "mohawk", "long", "bun", "braids"):
    MODELS["vx_chr_hair_" + _h] = (lambda h=_h: hair(h))
for _h in ("classic", "visor", "dome", "combat", "bounty", "relic"):
    MODELS["vx_chr_helmet_" + _h] = (lambda h=_h: helmet(h))
for _t in ("jacket", "coat", "hoodie", "light", "medium", "heavy", "stealth"):
    MODELS["vx_chr_torso_" + _t] = (lambda t=_t: torso(t))
for _e in ENEMY:
    for _p in ("idle", "walk0", "walk0h", "walk1", "walk1h", "aim"):
        MODELS["vx_chr_%s_%s" % (_e, _p)] = (lambda e=_e, p=_p: enemy(e, p))


def _finish_person(build, seed, livery=0.34, dapple=0.28, bump=0.08):
    """v0.35: suits, clothes, armour and enemies get the plants' surface:
    the colour slot dappled with its own shade, two-tone metal and cloth,
    the underside of every panel and fold a shade darker. Shapes and
    colour schemes stay as designed."""
    def b():
        return KR.finish(build(), seed=seed, dapple=dapple, light=0.35, livery=livery, shade=0.7,
                         keep=("dark", "ivory", "ivory2"), bump=bump)
    return b


for _n in list(MODELS):
    if _n.startswith(("vx_chr_body_", "vx_chr_torso_", "vx_chr_helmet_")) or \
            any(_n.startswith("vx_chr_%s_" % _e) for _e in ENEMY):
        # an in-between shares its contact pose's seed, so the surface
        # dapple doesn't shimmer from frame to frame
        MODELS[_n] = _finish_person(MODELS[_n], seed=sum(map(ord, _n[:-1] if _n.endswith("h") else _n)))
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
