"""Galaxy at Large MODULAR SPACE SUITS: helmet, torso, arms and legs pieces in
light, medium and heavy classes (24 sets, eight a class in three
tiers) and the older loose pieces; backpacks; and the on-foot loot
props (body box, loot drop on a downed enemy).

Run from the repo root:
    python3 art/voxel/pipeline/suits.py [names...] [--fast]

v0.224, the space pirate rebuild: every piece is drawn on the shared figure
(figure.py), so all sets have the same shoulders, waist, gauntlets and boots
and differ in what is worn on them. The common wardrobe is a fitted
undersuit, a breastplate, a belt with a buckle, a sash, bandoliers, coat
tails, capes, shoulder pads, gauntlets and tall cuffed boots; a set picks
from it (SETS) and brings its own helmet, palette and marks. Class shows as
bulk: light sets are cloth and straps, medium a voxel of plate, heavy two.

Each layer paints the whole part of the body it covers, so the flight suit
never shows through. Arms are their own layer (vx_chr_arms_<set>_<pose>):
they follow the arm pose, and carry the torso and its armour as an invisible
MASK (material 239, dropped by the voxel shader), so the far arm goes behind
the chest from any side. personal.gd arm_sprite() names the one to draw.

"orange" / "orange2" take the layer's colour slot (helmet paint on helmets,
armour colour on the rest), so the player's colours fly on every set: the
sash, a shoulder stripe and a stripe on the helmet. Surfaces are kept clean
(very little dapple): shapes and trims carry the design.

The set list matches godot/src/onfoot/suits.gd (SETS): keep them in step.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402
from figure import SX, SY, SZ, X, Y, Z, figure, put  # noqa: E402,F401

M = V.M
MASK = 239                       # kept in step with voxel.gdshader MASK
LEG_POSES = F.LEG_POSES
ARM_POSES = F.ARM_POSES

# key: cls 0 light / 1 medium / 2 heavy, tier, palette:
#   main, main2 (plates and their shade), trim (edges, buckles), glow (small
#   lights only), cloth (undersuit), coat (cape, tails, wraps)
# chest: rig (webbing over cloth), plate (breastplate), ribs (riveted
#   lames), slab (a boxed plate with vents), shell (Vharr chitin)
# wear: sash, belt2 (bandolier), cross (two), tails (coat skirts), cape,
#   half (a cape off one shoulder), scarf, collar (stood-up coat collar),
#   mane (a fur ruff), ring (neck ring), skull / skull_back (the mark), hivis, tank, power, fins,
#   chevron, wing (a gold bird across the chest), core (a furnace behind bars),
#   folded (leather wings), vault (a hatch wheel), junk (welded panels and a crane), salvor (a diver's corselet)
# pads: left and right shoulder: "", cap, plate, spike, horn, fur, gold (epaulette),
#   loader (hazard-striped frame), hull (three red-edged lames), wing (feathers), panel, tyre, bucket, chain (salvage),
#   dome (a riveted boiler end)
# legs: trousers, plated, heavy; boots: cuff (turned-down tops), tall, claw
SETS = {
    # light
    "dockhand": dict(cls=0, tier=1, main="opt_yellow", main2="opt_iron", trim="gunmetal", glow="lamp_white", cloth="opt_iron2", coat="opt_yellow",
                     helm="hardhat", chest="rig", wear=("hivis",), pads=("loader", "loader"), legs="trousers", boots="cuff"),
    "scav": dict(cls=0, tier=1, main="rust2", main2="steel2", trim="steel", glow="green_glow_dim", cloth="gunmetal2", coat="teal",
                 helm="welded", chest="rig", wear=("junk",), pads=("panel", "tyre"), legs="plated", boots="cuff"),
    "wisp": dict(cls=0, tier=2, main="helix_white", main2="helix_white2", trim="steel", glow="cyan_dim", cloth="gunmetal2", coat="helix_cyan",
                 helm="dome", chest="plate", wear=("ring", "fins"), pads=("cap", "cap"), legs="plated", boots="tall"),
    "courier": dict(cls=0, tier=2, main="ivory", main2="ivory2", trim="gold", glow="teal_glow_dim", cloth="corv_navy2", coat="teal2",
                    helm="visor", chest="plate", wear=("tails", "belt2", "collar"), pads=("gold", "gold"), legs="trousers", boots="cuff"),
    "shade": dict(cls=0, tier=3, main="steel2", main2="gunmetal2", trim="umbra_violet", glow="umbra_seam", cloth="dark", coat="gunmetal2",
                  helm="hood", chest="rig", wear=("cross", "tails", "half"), pads=("plate", ""), legs="plated", boots="tall"),
    "kestrel": dict(cls=0, tier=3, main="corv_navy", main2="corv_navy2", trim="corv_gold", glow="cyan_dim", cloth="gunmetal2", coat="corv_navy",
                    helm="beak", chest="plate", wear=("wing", "cape"), pads=("wing", "wing"), legs="plated", boots="cuff"),
    "imp": dict(cls=0, tier=2, main="red2", main2="dark", trim="rust", glow="furnace", cloth="dark", coat="red_dark",
                helm="imp", chest="rig", wear=("core", "folded", "tails"), pads=("horn", "horn"), legs="plated", boots="cuff"),
    "stag": dict(cls=0, tier=3, main="atlas_green2", main2="olive2", trim="ivory2", glow="green_glow_dim", cloth="gunmetal2", coat="olive2",
                 helm="stag", chest="plate", wear=("cape", "belt2", "mane"), pads=("fur", "fur"), legs="trousers", boots="cuff"),
    # medium
    "brace": dict(cls=1, tier=1, main="atlas_cream", main2="atlas_cream2", trim="atlas_green", glow="lamp_amber", cloth="gunmetal2", coat="atlas_green2",
                  helm="welder", chest="slab", wear=("ring",), pads=("plate", "cap"), legs="plated", boots="cuff"),
    "scrapmail": dict(cls=1, tier=1, main="rust2", main2="gunmetal", trim="brass", glow="lamp_amber", cloth="olive2", coat="wood_warm2",
                      helm="bucket", chest="ribs", wear=(), pads=("spike", "spike"), legs="plated", boots="cuff"),
    "marine": dict(cls=1, tier=2, main="gunmetal", main2="war_gun2", trim="war_red", glow="red_glow_dim", cloth="dark", coat="war_red2",
                   helm="tee", chest="plate", wear=("ring", "chevron", "tank"), pads=("hull", "hull"), legs="plated", boots="cuff"),
    "warden": dict(cls=1, tier=2, main="ivory", main2="ivory2", trim="teal", glow="teal_glow_dim", cloth="gunmetal2", coat="teal2",
                   helm="visor", chest="plate", wear=("collar", "cape"), pads=("plate", "plate"), legs="plated", boots="tall"),
    "talon": dict(cls=1, tier=3, main="red2", main2="red_dark", trim="ivory2", glow="red_glow_dim", cloth="dark", coat="red_dark",
                  helm="skull", chest="shell", wear=("tails", "belt2"), pads=("spike", "spike"), legs="plated", boots="claw"),
    "vector": dict(cls=1, tier=3, main="helix_white2", main2="steel2", trim="helix_cyan", glow="cyan_dim", cloth="corv_navy2", coat="steel",
                   helm="crest", chest="plate", wear=("ring", "fins", "belt2"), pads=("plate", "cap"), legs="plated", boots="tall"),
    "ram": dict(cls=1, tier=2, main="gunmetal", main2="gunmetal2", trim="gold2", glow="lamp_amber", cloth="dark", coat="wood_warm2",
                helm="ram", chest="ribs", wear=("mane", "belt2"), pads=("fur", "plate"), legs="plated", boots="cuff"),
    "oni": dict(cls=1, tier=3, main="corv_navy2", main2="umbra_black", trim="gold", glow="red_glow_dim", cloth="dark", coat="corv_navy2",
                helm="oni", chest="shell", wear=("cape", "mane"), pads=("horn", "horn"), legs="plated", boots="tall"),
    # heavy
    "bulwark": dict(cls=2, tier=1, main="atlas_green", main2="atlas_green2", trim="atlas_cream", glow="lamp_amber", cloth="gunmetal2", coat="wood_warm2",
                    helm="bucket", chest="slab", wear=("ring", "belt2"), pads=("plate", "plate"), legs="heavy", boots="cuff"),
    "slagplate": dict(cls=2, tier=1, main="gunmetal", main2="gunmetal2", trim="rust", glow="ember", cloth="dark", coat="rust2",
                      helm="furnace", chest="ribs", wear=("ring",), pads=("spike", "spike"), legs="heavy", boots="tall"),
    "bastion": dict(cls=2, tier=2, main="steel2", main2="war_gun", trim="war_red", glow="red_glow_dim", cloth="dark", coat="war_gun2",
                    helm="rebreather", chest="slab", wear=("ring", "power", "vault"), pads=("dome", "dome"), legs="heavy", boots="tall"),
    "aegis": dict(cls=2, tier=2, main="ivory", main2="ivory2", trim="gold", glow="teal_glow_dim", cloth="gunmetal2", coat="corv_navy",
                  helm="knight", chest="plate", wear=("skull", "cape", "collar"), pads=("gold", "gold"), legs="heavy", boots="cuff"),
    "colossus": dict(cls=2, tier=3, main="opt_iron", main2="opt_iron2", trim="opt_yellow", glow="lamp_amber", cloth="dark", coat="opt_iron2",
                     helm="hazard", chest="slab", wear=("ring", "power"), pads=("plate", "plate"), legs="heavy", boots="tall"),
    "carapace": dict(cls=2, tier=3, main="red2", main2="red_dark", trim="ivory2", glow="red_glow_dim", cloth="umbra_black", coat="red_dark",
                     helm="horned", chest="shell", wear=("cape", "skull_back"), pads=("spike", "spike"), legs="heavy", boots="claw"),
    "bull": dict(cls=2, tier=2, main="wood_warm2", main2="gunmetal2", trim="brass", glow="ember", cloth="dark", coat="wood_warm",
                 helm="bull", chest="ribs", wear=("mane",), pads=("horn", "horn"), legs="heavy", boots="cuff"),
    "dread": dict(cls=2, tier=3, main="gunmetal2", main2="dark", trim="ember", glow="furnace", cloth="umbra_black", coat="red_dark",
                  helm="dread", chest="shell", wear=("cape", "skull"), pads=("horn", "horn"), legs="heavy", boots="claw"),
}
if os.environ.get("SCAV") == "b":        # the other design on offer
    SETS["scav"] = dict(cls=0, tier=1, main="rusty", main2="brass", trim="opt_yellow", glow="window", cloth="gunmetal2", coat="wood_warm2",
                        helm="bell", chest="rig", wear=("salvor",), pads=("bucket", "chain"), legs="plated", boots="cuff")
# Older loose pieces (before v0.35), torso and helmet only; their plates are
# in the player's colour.
LOOSE = {
    "light": dict(cls=0, tier=1, main="orange", main2="orange2", trim="gunmetal", glow="lamp_amber", cloth="gunmetal2", coat="gunmetal2",
                  chest="rig", wear=("belt2",), pads=("cap", "")),
    "medium": dict(cls=1, tier=2, main="orange", main2="orange2", trim="gunmetal", glow="lamp_amber", cloth="gunmetal2", coat="gunmetal2",
                   chest="plate", wear=("ring", "skull"), pads=("plate", "plate")),
    "heavy": dict(cls=2, tier=3, main="orange", main2="orange2", trim="steel", glow="red_glow_dim", cloth="dark", coat="gunmetal2",
                  chest="slab", wear=("ring", "belt2"), pads=("spike", "plate")),
    "stealth": dict(cls=0, tier=3, main="gunmetal2", main2="dark", trim="orange", glow="cyan_dim", cloth="umbra_black", coat="dark",
                    chest="plate", wear=("tails", "collar"), pads=("cap", "cap")),
}

# backpacks: key -> (class, main, main2, trim)
PACKS = {
    "satchel": (0, "wood_warm2", "wood_warm", "gold2"),
    "harness": (0, "gunmetal", "gunmetal2", "orange"),
    "sling": (0, "corv_navy", "corv_navy2", "corv_gold"),
    "fieldpack": (1, "atlas_green", "atlas_green2", "wood_warm2"),
    "mule": (2, "steel2", "gunmetal", "hazard"),
}


def _model():
    return F.model()


def spec(key):
    return SETS.get(key) or LOOSE[key]


def _seed(name):
    return sum(ord(c) * (i + 3) for i, c in enumerate(name)) % 9973


CLEAN = ("dark", "ivory", "ivory2", "glass", "window", "white", "gold", "umbra_black")


def _finish(m, name=""):
    """Clean plates: every colour is where the design puts it, no random wear."""
    return m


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


def boots(m, f, kind, main, cuff, sole="dark", g=1, knee=8):
    """Tall boots: a shaft up to the knee, a cuff turned down over it and a
    heeled foot."""
    for l in f.legs:
        put(m, l.band(1, knee, g=g) & f.gap(), main)
        put(m, f.boot(l, g=g - 1 if g > 1 else 0, toe=2), main)
        x, y, z = l.foot
        put(m, f.boot(l, g=g - 1 if g > 1 else 0) & (Z < z + 1), sole)
        if kind == "cuff":
            put(m, l.band(knee - 2, knee + 0.1, g=g + 1) & f.gap(), cuff)
        elif kind == "flat":                                         # the bare suit's: never wider than what goes over it
            put(m, l.band(knee - 2, knee, g=g) & f.gap(), cuff)
        elif kind == "tall":
            put(m, l.band(knee - 1, knee + 1.1, g=g) & f.gap(), cuff)
            put(m, l.band(2.2, 3.4, g=g) & f.gap(), cuff)            # ankle strap
        elif kind == "claw":
            put(m, l.band(knee - 1, knee + 0.1, g=g) & f.gap(), cuff)
            toe = (X > x + 3) & (X < x + 6) & (Z > z) & (Z < z + 1.5) & (np.abs(Y - y) < 2.5) & (np.floor(np.abs(Y - y) + 0.5) % 2 == 0)
            put(m, toe, cuff)


def legs(key, pose):
    d = spec(key)
    f = figure(pose)
    m = _model()
    main, main2, trim, cls = d["main"], d["main2"], d["trim"], d["cls"]
    gap = f.gap()
    for l in f.legs:
        put(m, l.band(0, 14.5) & gap, d["cloth"])
        put(m, l.band(8, 14, g=0, w0=1.4), d["coat"] if d["legs"] == "trousers" else d["cloth"], only_solid=True)
        if d["legs"] == "trousers":
            put(m, l.band(8, 11, g=1) & gap, d["cloth"])            # bloused over the boot
        else:
            put(m, l.band(10.5, 13.6, g=1, u0=-1) & gap, main)       # thigh plate
            put(m, l.band(10.5, 11.5, g=1, u0=-1) & gap, main2, only_solid=True)
        if d["legs"] == "heavy":
            put(m, l.band(10.5, 13.6, g=1) & gap, main)
            put(m, l.band(12, 13.6, g=2, w0=0) & gap, main2)         # a fauld over each hip
    boots(m, f, d["boots"], main2 if d["legs"] != "trousers" else "wood_warm2", trim if d["legs"] != "trousers" else "wood_warm",
          g=1 if cls < 2 else 2)
    for l in f.legs:
        if d["legs"] != "trousers":
            put(m, l.band(2.5, 7, g=1 + (cls == 2), u0=1.4) & gap, main)              # shin guard
            put(m, l.band(7.6, 10.4, g=1 + (cls == 2), u0=1.0) & gap, trim if d["boots"] != "tall" else main)   # knee cap
            if d["boots"] == "claw":
                put(m, l.band(8.4, 9.6, g=4, u0=2, w0=-1, w1=1), trim)
        put(m, l.band(11.5, 12.5, g=1, w0=2.4) & gap, "orange", only_solid=True)
    _hips(m, f, d["cloth"])
    return _finish(m, "legs_" + key)


def _hips(m, f, mat):
    put(m, f.torso(12.9, 15), mat, only_empty=True)


# ------------------------------------------------------------------ arms


def _pad(m, f, side, kind, d):
    """One shoulder's armour. Every kind sits in the same place, so left and
    right (and every set) line up."""
    if not kind:
        return
    main, main2, trim, cls = d["main"], d["main2"], d["trim"], d["cls"]
    z = Z + f.drop
    y = Y * side
    big = 1 if cls == 2 else 0

    def dome(z0, z1, x1, y0, y1, r=1):
        a = np.abs(X) - x1
        s = (a < 0) & (y > y0) & (y < y1) & (z > z0) & (z < z1)
        s &= ~((a > -1) & (y > y1 - 1))                    # round the outer corners
        s &= ~((z > z1 - 1) & ((a > -1) | (y > y1 - 1)))   # and the top edge
        return s
    if kind == "cap":
        put(m, dome(22, 28 + big, 3 + big, 5, 10 + big), main)
        put(m, dome(22, 28, 3 + big, 5, 10 + big) & (z < 23), trim)
    elif kind == "plate":
        put(m, dome(20, 23, 3 + big, 6, 10 + big) | dome(20, 23, 3 + big, 6, 10 + big), main2)
        put(m, dome(22, 28 + big, 4 + big, 5, 11 + big), main)
        put(m, dome(22, 28 + big, 4 + big, 5, 11 + big) & (z < 23), trim)
    elif kind == "spike":
        put(m, dome(22, 28 + big, 4, 5, 10 + big), main)
        put(m, dome(22, 28 + big, 4, 5, 10 + big) & (z < 23), main2)
        top = 28 + big
        for x0 in (-3, 1):                                  # two clean spikes, a stud's base under each
            put(m, (X > x0) & (X < x0 + 2) & (y > 7) & (y < 9) & (z > top - 1) & (z < top + 1 + big), trim)
            put(m, (X > x0 + (x0 < 0)) & (X < x0 + 1 + (x0 < 0)) & (y > 8) & (y < 9) & (z > top) & (z < top + 3 + big), trim)
    elif kind == "horn":                                    # a plate with one great curved horn
        put(m, dome(22, 28 + big, 4, 5, 10 + big), main)
        put(m, dome(22, 28 + big, 4, 5, 10 + big) & (z < 23), trim)
        dz = -f.drop
        horn(m, side, ((0, 8, 27 + big + dz), (0, 9.5, 30 + big + dz), (0, 10, 32 + big + dz), (0, 9.5, 35 + big + dz)), (1.9, 1.5, 1.0))
        put(m, (np.abs(X) < 3) & (y > 6) & (y < 10) & (z > 27 + big) & (z < 29 + big), trim, only_solid=True)   # its socket
    elif kind == "fur":                                     # a pelt over the shoulder
        lock = np.floor((X + y) / 2) % 3                    # combed into locks, pale at the tips
        s = dome(21, 29 + big, 4, 5, 10 + big) & (z > 21 + lock)
        put(m, s, "wood_warm")
        put(m, s & (lock == 1), "wood_warm2")
        put(m, s & (z < 22.9 + lock), "fabric_oat2")
    elif kind == "gold":                                    # an epaulette with a fringe
        put(m, dome(25, 28 + big, 4, 5, 10 + big), main)
        put(m, dome(24, 28 + big, 4, 5, 11 + big) & (z > 26 + big), trim)
        fr = (np.abs(X) < 4) & (y > 9 + big) & (y < 10 + big) & (z > 23) & (z < 27 + big) & ((np.floor(X) % 2 == 0) | (z > 25))
        put(m, fr, trim)
        fr2 = (np.abs(np.abs(X) - 3.5) < 0.6) & (y > 6) & (y < 10 + big) & (z > 23) & (z < 27 + big) & ((np.floor(y) % 2 == 0) | (z > 25))
        put(m, fr2, trim)
    elif kind == "loader":                                  # a lifting frame: hazard stripes, a ram down the arm
        put(m, dome(23, 28, 3, 5, 10), main)
        put(m, dome(23, 28, 3, 5, 10) & (z < 25) & (y > 6), "hazard_k")
        put(m, dome(23, 28, 3, 5, 10) & (z < 25) & (y > 6) & ((np.floor(X) + np.floor(z)) % 4 < 2), "hazard")
        put(m, (np.abs(X) < 1) & (y > 9) & (y < 11) & (z > 20) & (z < 27), "steel")
        put(m, (np.abs(X) < 2) & (y > 9) & (y < 11) & (z > 25) & (z < 27), "gunmetal")
    elif kind == "hull":                                    # three lames, each edged in the trim
        for i in range(3):
            z0, y1 = 25 - i * 2.5, 9.2 + i
            q = dome(z0, 28.5 - i * 2.5, 4, 5, y1)
            put(m, q, main)
            put(m, q & (z < z0 + 1), trim)
        put(m, dome(25, 28.5, 4, 5, 10) & (z > 27) & (np.abs(X) < 2), "ivory")
    elif kind == "dome":                                    # half a boiler, rimmed and riveted, a white number
        r = np.sqrt((X / 5.6) ** 2 + ((y - 7.5) / 5.0) ** 2 + ((z - 23.5) / 6.8) ** 2)
        q = (r < 1) & (y > 5) & (z > 21)
        put(m, q, main)
        put(m, q & (z < 23), trim)
        put(m, q & (z > 23) & (z < 24) & (np.floor(X) % 2 == 0), "steel")
        out = q & (y > 10.4) & (z > 24) & (z < 28)
        put(m, out & ((np.abs(X + 1.5) < 0.6) | (np.abs(X - 0.5) < 0.6)), "ivory")
        put(m, (np.abs(X) < 1) & q & (z > 28), "orange")
    elif kind == "panel":                                   # a slab cut from a ship's hull, paint and all
        q = (X > -6) & (X < 6) & (y > 5) & (y < 12) & (z > 20) & (z < 31) & ~((np.abs(X) > 5) & (y > 11)) & (z < 33.5 - 0.5 * np.abs(X))
        q &= (y > 9) | (z > 27)
        put(m, q, "steel2")
        put(m, q & (z > 23), d["coat"])
        put(m, q & (z > 25) & (z < 27) & (y > 11), "stencil")
        put(m, q & (y > 11) & (z > 28) & (X < 3) & (X > -2), "stencil")
        put(m, q & (z < 21.5) & (np.floor(X) % 3 == 0), 0)          # a torn edge
        put(m, q & (y > 11) & (X > 2) & (z < 25), "rusty")
        put(m, q & (y > 11) & (np.abs(np.abs(X) - 4.5) < 0.6) & (z > 28) & (z < 29), "steel")
    elif kind == "tyre":                                    # an old tyre, cut to fit
        r = np.hypot(X, z - 24.5)
        q = (r < 5.2) & (y > 6) & (y < 10) & (z > 20.5)
        put(m, q, "hazard_k")
        put(m, q & (r > 4.2) & (np.floor(np.arctan2(z - 24.5, X) * 4) % 2 == 0) & ((y < 7) | (y > 9)), 0)
        put(m, (r < 2.6) & (y > 7) & (y < 11), "steel")
        put(m, (r < 1.2) & (y > 10) & (y < 12), "rust2")
        put(m, (np.abs(X) < 4) & (y > 5) & (y < 8) & (z > 21) & (z < 28), "gunmetal", only_empty=True)
    elif kind == "bucket":                                  # the jaw of a digger, teeth down
        q = (np.hypot(X, z - 24) < 6.2) & (y > 5) & (y < 12) & (z > 22)
        q &= (y > 10) | (np.hypot(X, z - 24) > 4.4)
        put(m, q, trim)
        put(m, q & ((y > 11) | (y < 6)) & (np.hypot(X, z - 24) > 5), "opt_yellow2")
        put(m, (np.abs(X) < 6) & (np.floor(X) % 3 != 0) & (y > 10) & (y < 12) & (z > 19) & (z < 22.1), "steel")
        put(m, (np.hypot(X, z - 25) < 1.6) & (y > 11) & (y < 13), "gunmetal")
        put(m, dome(21, 28, 4, 5, 10), "gunmetal", only_empty=True)
    elif kind == "chain":                                   # rust plate wrapped in chain
        q = dome(21, 28, 4, 5, 10)
        put(m, q, main)
        put(m, q & (np.abs(z - 24.5 - X * 0.5) < 1), "steel")
        put(m, q & (np.abs(z - 24.5 - X * 0.5) < 1) & (np.floor(X + y) % 2 == 0), "gunmetal2")
        put(m, q & (z < 22), main2)
    elif kind == "wing":                                    # three rows of feathers, gold at the quill ends
        put(m, dome(25, 29, 4, 5, 9), main)
        put(m, dome(25, 29, 4, 5, 9) & (z > 27) & (X > 2), trim)
        for i in range(3):
            y0 = 7 + i
            tip = 24.5 - i * 2.5 + (np.floor(X / 2) % 2) + np.where(X > 0, 1.0, 0.0)
            q = (X > -5 - (i == 1)) & (X < 4) & (y > y0) & (y < y0 + 2) & (z > tip) & (z < 28 - i)
            put(m, q, "corv_navy" if i % 2 else "blue2")
            put(m, q & (z < tip + 1.1), trim if i == 2 else "corv_navy2")
    if kind in ("cap", "plate", "spike") and side > 0:
        put(m, (np.abs(X) < 1) & (y > 5) & (z > 23) & (z < 29 + big), "orange", only_solid=True)


def horn(m, side, pts, radii, mats=("ivory2", "ivory")):
    """A horn through pts (x, y outward, z), thinner each segment, its tip
    in the second material."""
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        seg(m, (a[0], a[1] * side, a[2]), (b[0], b[1] * side, b[2]), radii[i], mats[1 if i == len(pts) - 2 else 0])


def glove(m, l, mat):
    put(m, l.band(9.9, 13), mat)


def arms(key, pose):
    d = spec(key)
    f = figure(pose)
    m = _model()
    main, main2, trim, cls = d["main"], d["main2"], d["trim"], d["cls"]
    coat = "tails" in d["wear"] and d["chest"] == "rig"
    for l in f.arms:
        put(m, l.band(9.9, 26.1), d["coat"] if coat else d["cloth"])
        glove(m, l, "dark" if main2 != "dark" else "gunmetal2")
        if d["chest"] == "rig" and not d["cls"]:
            put(m, l.band(12, 14, g=1), "wood_warm2")                       # a leather bracer
            put(m, l.band(14, 17, g=1, w0=0), main)
        else:
            put(m, l.band(12.4, 16.5, g=1), main)                           # gauntlet
            put(m, l.band(12.4, 13.4, g=1), main2)
            put(m, l.band(16, 17.4, g=1 + (cls == 2)), trim)                # its flared cuff
        if cls == 2:
            put(m, l.band(19, 23, g=1, w0=-1), main2)
    for side in (1, -1):
        _pad(m, f, side, d["pads"][0 if side > 0 else 1], d)
    m = _finish(m, "arms_" + key)
    return mask_body(m, pose, torso_grid(key))


def mask_body(m, pose, over=None):
    """Fill the empty cells the trunk (and what is worn on it) takes up with
    the invisible stand-in. The armour's own bulk only counts between the
    arms, so a cape never hides one."""
    f = figure(pose)
    s = f.torso(13, 27) | f.neck()
    if over is not None:
        g = over != 0
        if f.drop:
            g = np.concatenate([g[:, :, f.drop:], np.zeros((SX, SY, f.drop), bool)], 2)
        s |= g & ((np.abs(Y) < 6) | ((np.abs(Y) < 7) & (X > 4))) & (Z + f.drop > 13)
    for l in f.legs:
        s |= l.band(8, 14.5)
    m.g[s & (m.g == 0)] = MASK
    return m


_torsos = {}


def torso_grid(key):
    if key not in _torsos:
        _torsos[key] = torso(key).g
    return _torsos[key]


# ------------------------------------------------------------------ torso


def belt(m, f, mat="wood_warm2", buckle="gold", g=1, z0=14, z1=16, pouches=True):
    put(m, f.torso(z0, z1, g=g), mat)
    m.box(3 + g - 1, -1, z0, 3 + g, 1, z1, buckle)
    if pouches:
        sym(m, 0, 5 + g - 1, z0 - 1, 3, 5 + g + 1, z1, mat)
        sym(m, 0, 5 + g - 1, z1 - 1, 3, 5 + g + 1, z1, "gunmetal2" if mat != "gunmetal2" else "steel2")


def sash(m, f, g=1, mat="orange", mat2="orange2", z0=16, z1=18):
    """A cloth sash round the waist, knotted on the right hip, its ends
    hanging over the thigh."""
    put(m, f.torso(z0, z1, g=g), mat)
    put(m, f.torso(z0, z0 + 1, g=g, corner=True), mat2)
    x1 = 3 + g
    m.box(x1, -6, z0 - 1, x1 + 1, -3, z1, mat)                      # knot
    m.box(x1 - 1, -6, 9, x1 + 1, -4, z0, mat)                       # two ends, a fold between
    m.box(x1 - 1, -4, 11, x1 + 1, -2, z0, mat2)
    m.box(x1 - 1, -6, 10, x1 + 1, -4, 11, mat2)


def bandolier(m, f, g, mat="wood_warm2", shot="brass", flip=1, over=None):
    """A strap from one shoulder to the other hip, with rounds in it. over:
    how far the breastplate it crosses stands out."""
    k = Y * flip * 1.0 + 21.5 - Z
    strap = np.abs(k) < 1.6
    zone = f.torso(16, 27, g=g + 1, gy=g) & ~f.torso(16, 27, g=g, gy=g + 5, corner=False)
    s = strap & zone & (np.abs(X) > 3)
    if over is not None:                  # up and over the breastplate
        s |= strap & (X > 3 + g) & (X < 5 + over) & (np.abs(Y) < 6) & (Z > 19) & (Z < 26)
    put(m, s, mat)
    put(m, s & (X > 0) & (np.floor(Z) % 2 == 0) & (np.abs(k) < 1.1), shot)


def tails(m, mat, trim, z0=5, z1=15, split=2.5):
    """Coat skirts: a flared shell open down the front, split behind."""
    if "tails" in LEFT_OFF:
        return
    fl = np.clip((z1 - Z) / (z1 - z0), 0, 1)
    ox, oy = 4.5 + 1.6 * fl, 6.0 + 1.2 * fl
    a, b = np.abs(X) - ox, np.abs(Y) - oy
    s = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & ~((a < -1.1) & (b < -1.1)) & (Z > z0) & (Z < z1)
    s &= ~((X > 0) & (np.abs(Y) < split + 1.5 * fl)) & ~((X < 0) & (np.abs(Y) < 1.0) & (Z < z1 - 4))
    put(m, s, mat)
    put(m, s & (Z < z0 + 1), trim)


# What hangs from a torso is a model of its own (vx_chr_cape_<key>,
# vx_chr_tails_<key>; suits.gd HANGING, put_torso()). On people who move, the
# pieces cloth.py makes of the same shapes swing instead (onfoot/cloth.gd).
LEFT_OFF = set()


def without(parts, build):
    """build() with these hanging pieces ("cape", "tails") left off."""
    LEFT_OFF.update(parts)
    try:
        return build()
    finally:
        LEFT_OFF.clear()


def hanging(part, build):
    """One hanging piece alone: whatever it adds to the torso, with the rest
    of the torso as the invisible stand-in it hangs behind."""
    whole = without({"cape", "tails"} - {part}, build)
    rest = without({"cape", "tails"}, build).g
    m = F.model()
    m.extra = dict(whole.extra)
    m.g = np.where(whole.g != rest, whole.g, np.where(rest != 0, MASK, 0)).astype(np.uint8)
    return m


def cape(m, f, mat, trim, y0=-7, y1=7, z0=5, g=1):
    if "cape" in LEFT_OFF:
        return
    fl = np.clip((26 - Z) / 21.0, 0, 1)
    x = -5.0 - g - 2.2 * fl
    fold = (np.floor(Y) % 4 == 0) * (Z < 18) * 1.0
    s = (X < x + fold * (fl > 0.25)) & (X > x - 1.6 + fold * (fl > 0.25)) & (Y > y0 - fl) & (Y < y1 + fl) & (Z > z0) & (Z < 27)
    put(m, s, mat)
    put(m, s & (Z < z0 + 1), trim)
    # over the shoulders
    put(m, (np.abs(X + 2.5) < 3 + g * 0.5) & (Y > y0 + 1) & (Y < y1 - 1) & (Z > 26) & (Z < 28), mat, only_empty=True)


def collar(m, mat, inner, z1=31):
    """A stood-up coat collar, open at the throat."""
    a, b = np.abs(X) - 5, np.abs(Y) - 6
    s = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & ~((a < -1) & (b < -1)) & (Z > 26) & (Z < z1) & (X < 3)
    s &= ~((X > 0) & (Z > z1 - 2 + 0 * X))
    put(m, s, mat)
    put(m, (np.abs(X + 0.5) < 4.5) & (np.abs(Y) < 5) & (Z > 26) & (Z < 27), inner, only_empty=True)


def scarf(m, mat, mat2):
    a, b = np.abs(X) - 5, np.abs(Y) - 5
    s = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & (Z > 26) & (Z < 29)
    put(m, s, mat)
    put(m, s & (np.floor(X + Y + Z) % 4 == 0), mat2)
    if "scarf" not in LEFT_OFF:
        m.box(-7, 1, 17, -5, 4, 28, mat)                           # the end flying behind
        m.box(-7, 1, 17, -5, 4, 18, mat2)


def cuirass(m, kind, d, g):
    """The breastplate proper, standing proud of the chest it is worn on:
    wider than the ribs, two voxels deep, framed in the trim and riveted.
    kind is the set's chest; g how far the plating under it stands out."""
    main, main2, trim = d["main"], d["main2"], d["trim"]
    ay = np.abs(Y)
    x0, x1 = 3 + g, 5 + g + (d["cls"] == 2)         # sunk into the chest, and its face
    front = (X > x0) & (X < x1)
    face = front & (X > x1 - 1)
    if kind == "rig":                               # a scout's half plate, strapped on
        s = front & (X < x1) & (ay < 4) & (Z > 21) & (Z < 26) & ~((ay > 3) & (Z < 22))
        put(m, s, main2 if main2 != "dark" else "gunmetal")
        put(m, s & (Z > 25), trim)
        put(m, face & s & (ay > 3) & (Z < 23), trim)
        return
    low = {"plate": 19.0, "ribs": 20.0, "slab": 18.0}.get(kind, 19.0)
    point = np.where(ay < 2, 0.0, np.where(ay < 4, 1.0, 2.0)) if kind != "slab" else 0.0
    s = front & (ay < 7) & (Z > low + point) & (Z < 27) & ~((ay > 6) & ((Z > 26) | (Z < 22)))
    s &= ~(face & ((ay > 6) | (Z > 26)))            # bevelled at the sides and the neck
    put(m, s, main)
    if "skull" not in d["wear"]:                    # its lower edge; a painted skull fills the plate instead
        put(m, s & (Z < low + point + 1), trim)
    else:
        put(m, s & ((ay > 5) | (Z < low + point + 1)), main2)
    put(m, face & s & (Z > 25) & (ay < 5), trim)    # and the lip at the neck
    put(m, face & s & (ay < 5) & (Z < 25) & (Z > 24) & (ay > 3), "steel" if "skull" not in d["wear"] else main)   # rivets
    if kind == "plate":
        put(m, face & s & (ay < 1) & (Z < 25), main2)
        put(m, face & s & (ay > 5), main2)
    elif kind == "ribs":
        put(m, face & s & (np.floor(Z) % 2 == 0) & (Z < 25) & (Z > low + point + 1), main2)
    elif kind == "slab":
        put(m, face & s & (ay > 5), main2)
        put(m, face & s & (ay > 3) & (ay < 5) & (Z < low + 2), "steel")
    else:                                           # shell: a ridged carapace
        put(m, face & s & (np.abs(Z - 22 - ay * 0.5) < 0.6), main2)


# What is on the back of each set: seen from behind, rows from height `top`
# down, ten letters across (y 5 to -5; over a half cape, moved to its middle).
# M main, D its darker shade, T trim, G glow, K dark, I ivory, O gold, C coat.
BACK_ART = {
    "dockhand": (26, ("KKMMKKMMKK", "MKKMMKKMMK", "MMKKMMKKMM", "KMMKKMMKKM", "KKMMKKMMKK")),
    "courier": (25, ("T...TT...T", "TT.TTTT.TT", "TTTTGGTTTT", ".TTTTTTTT.", "..TTTTTT..", "...TTTT...", "....TT....")),
    "stag": (22, ("I.I....I.I", "III....III", ".II....II.", "..II..II..", "...IIII...", "...IIII...", "....II....", "....II....")),
    "brace": (25, ("TT......TT", "MTT....TTM", "MMTT..TTMM", "MMMTKKTMMM", "MMTT..TTMM", "MTT....TTM", "TT......TT")),
    "scrapmail": (25, ("SDDDDTMMMS", "DDDDDTMMMM", "DDDDDTMMMM", "TTTTTTTTTT", "MMMMTDDDDD", "MMMMTDDDDD", "SMMMTDDDDS")),
    "talon": (25, ("IIII..IIII", "D...I....D", ".III..III.", "D........D", ".III..III.", "D........D", "..II..II..")),
    "bulwark": (25, ("TTTTTTTTTT", "TMMMMMMMMT", "TMMTTTTMMT", "TMMMTTMMMT", "TMMMTTMMMT", ".TMMMMMMT.", "..TTTTTT..")),
    "slagplate": (25, ("TTTTTTTTTT", "T.GG..GG.T", "T.GG..GG.T", "T.GG..GG.T", "T.GG..GG.T", "T.KK..KK.T", "TTTTTTTTTT")),
    "aegis": (24, ("....OO....", "O..OOOO..O", "OO..OO..OO", ".OOOOOOOO.", "..OOOOOO..", "...OOOO...", "..OO..OO..", ".OO....OO.")),
    "dread": (24, ("T..T..T..T", "TT.T..T.TT", "TTTTTTTTTT", ".TTTTTTTT.", ".TKKTTKKT.", ".TKKTTKKT.", "..TTKKTT..", "..TTTTTT..", "..T.TT.T..")),
    "kestrel": (23, ("..T....T..", "..TT..TT..", "...TTTT...", "..T.TT.T..", "..TT..TT..", "...TTTT...", "....TT....")),
    "shade": (23, ("....TT....", "...TTTT...", "..TT..TT..", "..T.GG.T..", "..TT..TT..", "...TTTT...", "....TT....", "....TT....")),
    "warden": (23, ("..IIIIII..", "..I....I..", "..I.II.I..", "..I.II.I..", "...I..I...", "....II....")),
    "oni": (24, ("...OOOO...", "..OO..OO..", ".OO.OO.OO.", ".OO.OO.OO.", "..OO..OO..", "...OOOO...")),
}


def back_art(m, key, d):
    """Paint the outermost voxel behind, plate or cape alike."""
    if key not in BACK_ART:
        return
    top, rows = BACK_ART[key]
    mats = {"M": d["main"], "D": d["main2"], "T": d["trim"], "G": d["glow"], "K": "dark", "I": "ivory", "O": "gold", "C": d["coat"], "S": "steel", "W": "white"}
    mid = 4 if "half" in d["wear"] else 0
    for r, row in enumerate(rows):
        for c, ch in enumerate(row):
            if ch == ".":
                continue
            j, k = 4 - c + mid + SY // 2, top - r - 1
            col = np.nonzero(m.g[:, j, k])[0]
            if len(col) and col[0] < SX / 2 - 3:
                m.g[col[0], j, k] = M[mats[ch]]


def backplate(m, d, g):
    """The breastplate's other half: a framed plate over the shoulder blades."""
    s = (X > -6 - g) & (X < -3 - g) & (np.abs(Y) < 6) & (Z > 18) & (Z < 27)
    s &= ~((np.abs(Y) > 5) & ((Z > 26) | (Z < 20)))
    s &= ~((X < -5 - g) & ((np.abs(Y) > 5) | (Z > 26)))
    put(m, s, d["main"])
    put(m, s & (Z < 19), d["trim"])


def engine(m, d, g):
    """A mining rig's engine on the back: louvres, twin exhausts, hazard sill."""
    x = -4 - g
    rbox(m, x - 5, -5, 15, x + 1, 5, 26, d["main2"])
    m.box(x - 6, -5, 15, x - 1, 5, 17, "hazard_k")
    put(m, (X > x - 6) & (X < x - 5) & (np.abs(Y) < 5) & (Z > 15) & (Z < 17) & ((np.floor(Y) + np.floor(Z)) % 4 < 2), "hazard")
    m.box(x - 6, -3, 18, x - 4, 3, 25, "dark")
    for z0 in (18, 20, 22, 24):
        m.box(x - 6, -3, z0, x - 4, 3, z0 + 1, "steel2")
    for sg in (1, -1):
        r = np.hypot(X - (x - 3), Y - 5 * sg)
        put(m, (r < 1.9) & (Z > 17) & (Z < 32), "gunmetal")
        put(m, (r < 1.9) & (((Z > 20) & (Z < 21)) | ((Z > 30) & (Z < 32))), d["trim"])
        put(m, (r < 0.9) & (Z > 31) & (Z < 32), "dark")


def crane(m, paint):
    """A loading crane bolted to the back, its hook swinging behind."""
    rbox(m, -8, -5, 14, -4, 5, 20, "gunmetal")                      # the bin it stands in
    m.box(-9, -5, 14, -8, 5, 15, "hazard")
    for y in (-4, -1, 2):
        m.box(-9, y, 15, -8, y + 2, 19, "rusty")
    m.box(-9, -8, 14, -6, -5, 40, paint)                            # mast, clear of the head
    for z in range(16, 40, 3):
        m.box(-10, -8, z, -9, -5, z + 1, "gunmetal2")
        m.box(-9, -9, z, -6, -8, z + 1, "gunmetal2")
    seg(m, (-7.5, -6.5, 39), (-13, 1, 42), 1.3, paint)              # boom, out over the back
    seg(m, (-8.5, -6, 31), (-11, -2, 39), 0.7, "steel")             # its ram
    m.box(-14, 0, 29, -13, 1, 42, "dark")                           # cable and hook
    m.box(-15, -1, 27, -12, 2, 29, "hazard")
    for x, z in ((-14, 26), (-14, 25), (-13, 24), (-12, 24), (-11, 25), (-11, 26)):
        m.box(x, 0, z, x + 1, 2, z + 1, "steel")
    seg(m, (-7, -3.5, 19), (-7.5, -4, 27), 1.0, "copper")            # a pipe and a spanner in the bin
    seg(m, (-7, -1, 19), (-7, -0.5, 24), 0.8, "steel")
    m.box(-8, -2, 24, -6, 1, 26, "steel")
    m.box(-8, -1, 25, -6, 0, 26, 0)


def anchor(m, paint):
    """Two gas bottles, and an anchor slung between them."""
    for sg in (1, -1):
        r = np.hypot(X + 7, Y - 4 * sg)
        put(m, (r < 2.4) & (Z > 13) & (Z < 25), "atlas_green2" if sg > 0 else "war_red2")
        put(m, (r < 2.4) & (((Z > 16) & (Z < 17)) | ((Z > 22) & (Z < 23))), "steel")
        put(m, (r < 1.3) & (Z > 24) & (Z < 27), "brass")
    m.box(-10, -1, 9, -8, 1, 25, "steel")                           # shank, stock, ring
    m.box(-10, -4, 21, -8, 4, 23, paint)
    q = np.hypot(Y, Z - 26)
    put(m, (q < 2.2) & (q > 1) & (X > -10) & (X < -8), "steel2")
    q = np.hypot(Y, Z - 14)                                         # arms and flukes
    put(m, (q < 6.2) & (q > 4.4) & (Z < 13) & (X > -10) & (X < -8), "steel")
    for sg in (1, -1):
        m.box(-11, min(4 * sg, 7 * sg), 12, -8, max(4 * sg, 7 * sg), 14, "steel2")


def turbine(m, d, g):
    """A great fan in an armoured ring, breathing for the whole suit."""
    x = -4 - g
    r = np.hypot(Y, Z - 21.5)
    th = np.arctan2(Z - 21.5, Y)
    put(m, (r < 6.6) & (X > x - 4) & (X < x + 1), d["main2"])
    put(m, (r < 6.6) & (r > 4.7) & (X > x - 5) & (X < x), d["main"])
    put(m, (r < 6.6) & (r > 5.6) & (X > x - 5) & (X < x - 4), d["trim"])
    face = (X > x - 4) & (X < x - 3)
    put(m, face & (r < 4.7), "dark")
    put(m, face & (r < 4.7) & (np.floor((th + r * 0.12) / (np.pi / 6)) % 2 == 0), "steel")
    put(m, (r < 1.7) & (X > x - 6) & (X < x - 3), d["trim"])
    put(m, (r < 0.9) & (X > x - 6) & (X < x - 5), d["glow"])
    for sg in (1, -1):                    # exhausts under it
        m.box(x - 4, 3 * sg - 1, 12, x - 1, 3 * sg + 1, 16, "gunmetal")
        m.box(x - 4, 3 * sg - 1, 12, x - 1, 3 * sg + 1, 13, d["glow"])


def torso(key):
    d = spec(key)
    main, main2, trim, glow, cloth, cls, coat = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["cls"], d["coat"]
    wear, ch = d["wear"], d["chest"]
    f = figure("idle")
    m = _model()
    put(m, f.torso(13, 27) | f.neck(), cloth)
    g = 1 + (cls == 2)                    # how far the front of the chest stands out
    if ch == "rig":                       # a jacket with a harness over it
        put(m, f.torso(15, 27, g=1), coat if "tails" in wear else main)
        put(m, f.torso(15, 27, g=1, x0=2, y0=-1.5, y1=1.5), cloth)   # open at the front
        sym(m, 4, 2, 21, 6, 5, 24, main2)                           # chest pockets
        sym(m, 5, 2, 23, 6, 5, 24, trim)
        g = 1
    elif ch == "plate":
        put(m, f.torso(20, 27, g=g), main)                          # breast and back
        put(m, f.torso(26, 27, g=g), trim)
        put(m, f.torso(20, 21, g=g), main2)
        m.box(3 + g, -0.5, 20, 5 + g, 0.5, 20, main)
        for z0 in (16, 18):
            put(m, f.torso(z0, z0 + 2, g=1, x0=1), main2)           # stomach lames
            put(m, f.torso(z0, z0 + 1, g=1, x0=1), cloth)
        sym(m, 4 + g - 1, 0, 21, 4 + g, 1, 26, main2)               # the keel down the middle
        if "skull" not in wear:
            m.box(4 + g - 1, 3, 23, 4 + g, 5, 24, glow)
    elif ch == "ribs":
        for i, z0 in enumerate(range(16, 26, 2)):
            put(m, f.torso(z0, z0 + 2, g=g), main if i % 2 else main2)
            put(m, f.torso(z0, z0 + 1, g=g) & (np.abs(np.abs(Y) - 3.5) < 0.6) & (np.abs(X) > 3), trim)
        put(m, f.torso(26, 27, g=1), main)
    elif ch == "slab":
        put(m, f.torso(19, 27, g=g), main)
        rbox(m, 3, -5, 19, 5 + g, 5, 27, main)
        put(m, f.torso(16, 19, g=1), main2)
        for z0 in (20, 22):
            m.box(4 + g, -3, z0, 5 + g, 3, z0 + 1, "dark")          # vents
        m.box(4 + g, -4, 25, 5 + g, 4, 26, trim)
        m.box(4 + g, 2, 24, 5 + g, 4, 25, glow)
    else:                                 # shell: overlapping chitin
        for i, (z0, z1) in enumerate(((16, 19), (18, 23), (22, 27))):
            put(m, f.torso(z0, z1, g=g - (i == 0) * (g - 1)), main if i != 1 else main2)
            put(m, f.torso(z0, z0 + 1, g=g - (i == 0) * (g - 1), x0=3), trim if i == 2 else "dark")
        m.box(4 + g - 1, -1, 23, 4 + g, 1, 26, glow)
        for z0 in (18, 21, 24):
            m.box(-6 - g, -1, z0, -3 - g, 1, z0 + 1, trim)          # spines down the back
    if not {"hivis", "core", "junk", "salvor"} & set(wear):
        cuirass(m, ch, d, g)
    gf = g + 1 + (cls == 2)               # the plate's own face: what is worn over it starts here
    if ch == "slab":
        for z0 in (20, 22):
            m.box(3 + gf, -3, z0, 4 + gf, 3, z0 + 1, "dark")
    if ch in ("slab", "plate", "shell") and "skull" not in wear:
        m.box(3 + gf, 2, 23, 4 + gf, 4, 24, glow)
    if "hivis" in wear:                   # a yellow vest: reflective braces over a dark coverall
        put(m, f.torso(15, 18, g=1), cloth)
        q = f.torso(18, 27, g=1)
        put(m, q & (X > 0) & (np.abs(Y) < 1), "gunmetal")             # the zip
        put(m, q & (Z > 19) & (Z < 20.9), "helix_white")
        put(m, q & (np.abs(np.abs(Y) - 3.5) < 1) & (Z > 20) & (np.abs(X) > 3), "helix_white")
        m.box(4, 2, 21, 6, 5, 25, "gunmetal")                       # a radio, its aerial up past the shoulder
        m.box(6, 3, 23, 7, 4, 24, "lamp_green")
        m.box(4, 4, 25, 5, 5, 30, "dark")
        m.box(4, -5, 21, 6, -2, 23, "wood_warm2")                   # gloves tucked in a pocket
        m.box(5, -4, 23, 6, -3, 25, "wood_warm")
        for z0, y0 in ((13, 7), (12, 6), (10, 6), (10, 7), (11, 8)):  # a cargo hook on the belt
            m.box(0, y0, z0, 1, y0 + 1, z0 + 1, "steel")
    if "chevron" in wear:                 # a red chevron over a lit core
        q = (X > 3 + g) & (X < 4 + gf) & (np.abs(Y) < 6)
        k = Z - 20.5 - np.abs(Y) * 0.8
        put(m, q & (k > 0) & (k < 2) & (Z < 26), trim, only_solid=True)
        m.box(3 + gf, -1, 23, 4 + gf, 1, 25, glow)
        m.box(3 + gf, 3, 21, 4 + gf, 5, 22, "ivory")                 # a unit bar
        sym(m, 2, 6, 13, 4, 8, 16, "gunmetal")                      # grenades on the belt
        sym(m, 2, 6, 16, 4, 8, 17, trim)
    if "wing" in wear:                    # a gold bird, wings up
        for r, row in enumerate(("T..TT..T", "TT.TT.TT", "TTTTTTTT", ".TTGGTT.", "..TTTT..", "...TT...")):
            for c, ch in enumerate(row):
                if ch != ".":
                    m.box(3 + gf, 3 - c, 25 - r, 4 + gf, 4 - c, 26 - r, trim if ch == "T" else glow)
    if "vault" in wear:                   # a hatch wheel in the middle of the plate
        r = np.hypot(Y, Z - 22)
        q = (X > 2 + gf) & (X < 4 + gf)
        put(m, q & (r < 4.4), main2)
        put(m, (X > 3 + gf) & (X < 5 + gf) & (r < 4.2) & (r > 2.9), trim)
        put(m, (X > 3 + gf) & (X < 5 + gf) & (r < 3) & ((np.abs(Y) < 0.9) | (np.abs(Z - 22) < 0.6)), "steel")
        put(m, (X > 4 + gf) & (X < 5 + gf) & (r < 1.2), glow)
    if "folded" in wear:                  # leather wings, folded
        for sg in (1, -1):
            y = Y * sg
            top = np.interp(y, (1, 4, 7, 9), (25, 31, 34, 30))
            low = 13 + 1.6 * (np.floor(y) % 3) + np.clip(y - 6, 0, 9) * 1.5
            x0 = -6.0 - np.floor((y - 1) / 3).clip(0, 9)
            q = (y > 1) & (y < 9) & (Z < top) & (Z > low) & (X < x0 + (y < 4)) & (X > x0 - 1)
            put(m, q, "red_dark")
            put(m, q & (np.floor(y) % 3 == 1), "red2")             # finger bones
            put(m, (y > 1) & (y < 9) & (np.abs(Z - top) < 1.1) & (X < x0 + 1) & (X > x0 - 1), trim)
            seg(m, (-8, 7.5 * sg, 33), (-7, 8 * sg, 36), 0.8, "ivory")   # a hooked thumb
    if "core" in wear:                    # a fire behind bars, set in black iron
        m.box(4, -4, 19, 6, 4, 26, "gunmetal2")
        m.box(4, -3, 20, 7, 3, 25, "gunmetal")
        m.box(6, -2, 21, 7, 2, 24, glow)
        for y in (-1, 0):
            m.box(6, y * 2, 21, 7, y * 2 + 1, 24, "dark")
        sym(m, 6, 2, 24, 7, 4, 25, trim)
    if "junk" in wear:                    # a breastplate of two hull panels, a gauge, pipes, a crane behind
        rbox(m, 3, -6, 18, 6, 6, 27, main)
        m.box(3, 0, 18, 6, 6, 26, main2, only_solid=True)
        for z0 in range(18, 27, 2):
            m.box(5, 0, z0, 6, 1, z0 + 1, "copper")                 # the weld
        m.box(5, 1, 23, 6, 5, 25, coat)                             # old paint, half a stencil
        m.box(5, 2, 23, 6, 3, 25, "stencil")
        q = np.hypot(Y + 3, Z - 23)
        put(m, (q < 2.1) & (X > 5) & (X < 7), "brass")
        put(m, (q < 1.3) & (X > 6) & (X < 7), "stencil")
        m.box(6, -3, 23, 7.5, -2, 24, "war_red")
        for y in (2, 4):                                            # pipes off the belt, up over the shoulder
            seg(m, (6, y, 16), (6, y, 20), 0.8, "copper")
        crane(m, coat)
    if "salvor" in wear:                  # a diver's corselet: bolted collar, chain, a lamp
        rbox(m, 3, -6, 20, 6, 6, 27, main)
        m.box(3, -6, 20, 6, 6, 21, main2, only_solid=True)
        for y in (-5, -2, 1, 4):
            m.box(5, y, 25, 7, y + 1, 26, main2)
        q = np.hypot(Y, Z - 22.5)
        put(m, (q < 2.6) & (X > 5) & (X < 7), "gunmetal")
        put(m, (q < 1.8) & (X > 6) & (X < 8), glow)
        put(m, (q < 1.8) & (X > 7) & (X < 8) & ((np.abs(Y) < 0.6)), "gunmetal")
        for i in range(12):                                         # chain across the hips
            y = i - 6 + 0.5
            put(m, (X > 4) & (X < 6) & (np.abs(Y - y) < 0.6) & (np.abs(Z - (17.5 + 0.09 * y * y - (i % 2))) < 0.8), "steel" if i % 2 else "steel2")
        anchor(m, trim)
    if "skull" in wear:
        F.emblem(m, 27, "ivory" if main != "ivory" else "gold", eyes="dark" if main != "ivory" else "corv_navy2")
    if not {"cape", "half", "tank", "power", "fins", "mane", "tails"} & set(wear) and ch != "rig":
        backplate(m, d, g)
    if not {"cape", "half", "power"} & set(wear):
        back_art(m, key, d)
    # straps, belt and sash
    if "belt2" in wear or "cross" in wear:
        bandolier(m, f, g, "wood_warm2", "brass" if trim != "umbra_violet" else "umbra_violet", over=gf)
    if "cross" in wear:
        bandolier(m, f, g, "wood_warm2", "brass" if trim != "umbra_violet" else "umbra_violet", flip=-1, over=gf)
        m.box(4 + gf, -1, 21, 5 + gf, 1, 23, trim)
    if "tails" in wear:
        tails(m, coat, trim)
    belt(m, f, "wood_warm2" if cls < 2 else "gunmetal2", "gold" if trim not in ("steel", "teal") else trim, g=1 if cls < 2 else 2)
    if "sash" in wear:
        sash(m, f, g=1)
    # neck
    if "collar" in wear:
        collar(m, coat, trim)
        put(m, (Z > 30) & (Z < 31) & (X < 3), trim, only_solid=True)
    if "ring" in wear:
        a, b = np.abs(X) - 4, np.abs(Y) - 5
        put(m, (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & (Z > 26) & (Z < 28), trim if ch != "slab" else main2)
    if "scarf" in wear:
        scarf(m, "war_red2", "war_red")
    if "mane" in wear:                    # a shaggy ruff, longer down the back
        rag = np.floor(np.where(np.abs(Y) < 5, Y, X) / 2) % 3
        low = np.where((X < -3 - g) & (key != "oni"), 20, 25)
        a, b = np.abs(X + 0.5) - 6.5, np.abs(Y) - 6
        s = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & (Z < 29) & (Z > low + rag)
        s &= ~((np.abs(X) < 3) & (np.abs(Y) < 4))
        put(m, s, "wood_warm" if key != "oni" else "ivory2")
        put(m, s & (rag == 1), "wood_warm2" if key != "oni" else "ivory")
        put(m, s & (Z < low + rag + 1), "fabric_oat2" if key != "oni" else "ivory")
    # back
    if "cape" in wear:
        cape(m, f, coat, trim, g=g)
    if "half" in wear:
        cape(m, f, coat, trim, y0=0, y1=8, z0=8, g=g)
    if {"cape", "half"} & set(wear) and "cape" not in LEFT_OFF:
        back_art(m, key, d)
    if "skull_back" in wear:
        F.emblem(m, 26, "ivory2", face="back")
    if "tank" in wear:
        for y in (-4, 1):
            rbox(m, -8 - g, y, 17, -4 - g, y + 3, 26, "steel2")
            m.box(-8 - g, y, 23, -4 - g, y + 3, 24, trim, only_solid=True)
    if "power" in wear:
        (turbine if key == "bastion" else engine)(m, d, g)
    if "fins" in wear:
        sym(m, -7 - g, 1, 18, -4 - g + 1, 3, 26, main2)
        sym(m, -8 - g, 1, 23, -6 - g, 3, 27, trim)
    return _finish(m, "torso_" + key)


# ----------------------------------------------------------------- helmet


def shell(m, mat, jaw=None, top=39):
    """The one helmet shape: a rounded crown over the skull, a narrower jaw.
    Every closed helmet starts from it."""
    def slab(z0, z1, hx0, hx1, hy, cut, mt):
        s = (X > -hx0) & (X < hx1) & (np.abs(Y) < hy) & (Z > z0) & (Z < z1)
        if cut:
            s &= ~(((X > hx1 - cut) | (X < -hx0 + cut)) & (np.abs(Y) > hy - 1))
            if cut > 1:
                s &= ~(((X > hx1 - 1) | (X < -hx0 + 1)) & (np.abs(Y) > hy - 2))
        put(m, s, mt)
    slab(28, 31, 4, 5, 4, 0, jaw or mat)
    slab(27, 31, 4, 4, 4, 1, jaw or mat)
    slab(31, top - 2, 5, 5, 5, 1, mat)
    slab(top - 2, top - 1, 5, 5, 5, 2, mat)
    slab(top - 1, top, 4, 4, 4, 2, mat)


def tricorn(m, mat, trim, z=37, badge=True):
    """A three-cornered hat: a brim turned up in three sides, low crown."""
    r = np.hypot(X + 0.5, Y)
    th = np.arctan2(Y, X + 0.5)
    # corners at the front and the two back quarters
    c = np.cos(3 * th)
    rad = 8.3 + 3.0 * c
    brim = (r < rad) & (Z > z) & (Z < z + 1)
    put(m, brim, mat)
    lift = np.round(1.5 + 2.6 * (1 - c) / 2.0)
    wall = (r < rad) & (r > rad - 1.5) & (Z > z) & (Z < z + 1 + lift)
    put(m, wall, mat)
    edge = wall & (Z > z + lift)
    put(m, edge, trim)
    rbox(m, -5, -5, z, 5, 5, z + 5, mat)
    if badge:
        m.box(5, 1, z + 1, 6, 3, z + 3, trim)


# The back of each helmet: (what the plate at the back of the skull carries,
# what guards the nape, what hangs or stands out behind).
BACKS = {
    "dockhand": ("ratchet", "flap", ""), "scav": ("", "", ""), "wisp": ("cells", "collar", ""),
    "courier": ("lames", "flare", "plume"), "shade": ("seam", "", ""), "kestrel": ("feathers", "flare", ""),
    "imp": ("spine", "flare", ""), "stag": ("buckle", "fur", ""), "brace": ("vents", "flare", ""),
    "scrapmail": ("cross", "mail", ""), "marine": ("cells", "flare", ""), "warden": ("bar", "flare", "ears"),
    "talon": ("spine", "flare", ""), "vector": ("bar", "collar", "fin"), "ram": ("cross", "fur", ""),
    "oni": ("lames", "flare", "cord"), "bulwark": ("cross", "flare", ""), "slagplate": ("vents", "collar", ""),
    "bastion": ("rivets", "", ""), "aegis": ("lames", "flare", "queue"), "colossus": ("keel", "flare", ""),
    "carapace": ("spine", "flare", ""), "bull": ("buckle", "fur", ""), "dread": ("cracks", "flare", ""),
}


def helmet_back(m, key):
    """As much to look at behind as in front: a plate over the back of the
    skull and a guard over the nape, which was bare neck."""
    d = SETS[key]
    main, main2, trim, glow, cloth, coat = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["coat"]
    dark2 = main2 if main2 != "dark" else "gunmetal"
    plate, nape, extra = BACKS[key]
    ay = np.abs(Y)
    back = lambda x0, x1, w, z0, z1: (X > x0) & (X < x1) & (ay < w) & (Z > z0) & (Z < z1)
    if nape == "flare":                   # three lames, each standing out further
        for i in range(3):
            z1 = 32 - i * 2
            s = back(-6 - i, -3, 5, z1 - 2, z1) & ~((X < -5 - i) & (ay > 4))
            put(m, s, main if i % 2 == 0 else dark2)
            put(m, s & (Z < z1 - 1) & (X < -5 - i + 1), trim)
        put(m, (X > -4) & (X < -1) & (ay > 3) & (ay < 5) & (Z > 27) & (Z < 32), dark2)
    elif nape == "collar":                # a sealed ring with a hose joint
        s = back(-6, -2, 5, 27, 32) & ~((X < -5) & (ay > 4))
        put(m, s, dark2)
        put(m, s & (Z > 31), trim)
        put(m, s & (Z > 28) & (Z < 29) & (np.floor(Y) % 2 == 0), "dark")
        put(m, back(-7, -5, 1, 27, 31), "gunmetal")
        put(m, back(-7, -6, 1, 29, 30), glow)
    elif nape == "flap":                  # a cloth hung from the rim
        fold = (np.floor(Y) % 3 == 0)
        c0, c1 = main, "opt_yellow2"
        s = back(-6, -4, 5, 26, 35) & ~((Z < 27) & fold)
        put(m, s, c0)
        put(m, s & fold, c1)
        put(m, s & (Z < 28), trim)
    elif nape == "mail":                  # links on a leather edge
        s = back(-6, -3, 5, 26, 32) & ~((X < -5) & (ay > 4))
        put(m, s, "gunmetal")
        put(m, s & ((np.floor(X) + np.floor(Y) + np.floor(Z)) % 2 == 0), "steel2")
        put(m, s & (Z < 27) & (np.floor(Y) % 2 == 0), trim)
        put(m, s & (Z > 31), "wood_warm2")
    elif nape == "fur":
        tip = np.floor(Y / 2) % 3
        s = back(-7, -3, 5, 26, 34) & (Z > 26 + tip * 0.9) & ~((X < -6) & ((Z > 32) | (ay > 4)))
        put(m, s, "wood_warm")
        put(m, s & (tip == 1), "wood_warm2")
        put(m, s & (Z < 27.5 + tip), "fabric_oat2")
    p = back(-6, -5, 3, 32, 37) & ~((ay > 2) & (Z > 36))          # the plate
    if plate in ("vents", "bar", "cells", "hazard", "cracks"):
        put(m, p, dark2 if dark2 != main else trim)
        put(m, p & ((ay > 2) | (Z > 36) | (Z < 33)), trim)
    if plate == "vents":
        put(m, p & (ay < 2) & ((np.abs(Z - 33.5) < 0.6) | (np.abs(Z - 35.5) < 0.6)), glow if glow == "ember" else "dark")
    elif plate == "bar":
        put(m, p & (ay < 1) & (Z > 33) & (Z < 36), glow)
    elif plate == "cells":                # two air bottles strapped on
        for sg in (1, -1):
            q = (X > -7) & (X < -5) & (Y * sg > 0.9) & (Y * sg < 3) & (Z > 31) & (Z < 37)
            put(m, q, "steel" if main != "helix_white" else "helix_cyan")
            put(m, q & (Z > 36), trim)
            put(m, q & (Z > 33) & (Z < 34), "gunmetal2")
        put(m, back(-6, -5, 1, 32, 37), "dark")
        put(m, back(-6, -5, 1, 34, 35), glow)
    elif plate == "keel":                 # a yellow spine bolted down the back, louvres either side
        put(m, back(-6, -5, 4, 32, 38), dark2)
        put(m, back(-6, -5, 4, 32, 37) & (np.floor(Z) % 2 == 0), "dark")
        put(m, back(-7, -4, 1, 31, 39), trim)
        for z in (32, 35):
            put(m, back(-8, -6, 1, z, z + 1), "steel")
    elif plate == "rivets":               # one thick plate, a row of rivets round it
        q = back(-7, -5, 4, 32, 38) & ~((ay > 3) & ((Z > 37) | (Z < 33)))
        put(m, q, main)
        put(m, q & (X < -6) & (ay > 2) & (np.floor(Z) % 2 == 0), main2)
        put(m, back(-8, -6, 1, 32, 38), trim)
    elif plate == "cracks":               # fire showing through split iron
        for (y, z) in ((0, 36), (0, 35), (-1, 34), (-1, 33), (0, 32), (1, 34), (2, 35), (-2, 35)):
            put(m, (X > -6) & (X < -5) & (Y > y) & (Y < y + 1) & (Z > z) & (Z < z + 1), glow)
    elif plate == "lames":                # overlapping bands over the skull
        for i, z in enumerate((32, 34, 36)):
            q = back(-6, -4, 4, z, z + 2)
            put(m, q, main if i % 2 else dark2)
            put(m, q & (Z < z + 1), trim)
    elif plate == "spine":                # bone knuckles from the crown to the nape
        bone = {"imp": ("rust", "ivory"), "carapace": ("ivory2", "ivory")}.get(key, ("ivory2", "ivory"))
        for i, z in enumerate((37, 35, 33, 31, 29)):
            o = max(0, i - 2)
            put(m, back(-7 - o, -5, 1, z, z + 1.5), bone[1])
            put(m, back(-6 - o, -4, 2, z, z + 1), bone[0])
        if key == "carapace":
            put(m, (X > -7) & (X < -5) & (ay > 3) & (ay < 4) & ((np.abs(Z - 35.5) < 0.6) | (np.abs(Z - 33.5) < 0.6)), "ivory")
    elif plate == "cross":                # riveted straps over the pot
        q = back(-6, -5, 4, 32, 37) & ((ay < 1) | ((Z > 34) & (Z < 35)))
        put(m, q, trim)
        put(m, back(-7, -5, 1, 34, 35), "steel")
        put(m, back(-6, -5, 5, 34, 35) & (ay > 2) & (ay < 3), "steel")
    elif plate == "buckle":               # the strap that holds the mask on
        q = (X > -6) & (X < -4) & (ay < 4.9) & (Z > 33) & (Z < 35)
        put(m, q, "wood_warm2")
        put(m, back(-7, -5, 2, 32, 36), "brass")
        put(m, back(-7, -5, 1, 33, 35), "wood_warm")
    elif plate == "ratchet":              # a hard hat's size dial
        put(m, back(-6, -4, 5, 34, 36), "gunmetal")
        put(m, back(-7, -5, 2, 33, 37), "gunmetal2")
        put(m, back(-7, -6, 1, 34, 36), "steel")
    elif plate == "feathers":             # three rows of swept feathers
        for i, z in enumerate((36, 34, 32)):
            for y in range(-4 + i % 2, 4, 2):
                q = (X > -7 - i % 2) & (X < -5) & (Y > y) & (Y < y + 1.9) & (Z > z - 1) & (Z < z + 1)
                put(m, q, main if (y + i) % 4 < 2 else main2)
                put(m, q & (Z < z), trim if i != 1 else main2)
    elif plate == "seam":                 # a stitched hood, laced in the trim
        put(m, (X < -6) & (X > -9) & (ay < 1) & (Z > 28) & (Z < 38), trim, only_solid=True)
        for z in (30, 33, 36):
            put(m, (X < -5) & (ay < 3) & (Z > z) & (Z < z + 1), trim, only_solid=True)
        put(m, back(-9, -7, 1, 27, 30), trim)
    if extra == "plume":                  # horsehair from a gold socket
        put(m, back(-7, -4, 1, 37, 40), "gold")
        for i, z in enumerate(range(38, 26, -1)):
            put(m, back(-9 + (i < 2), -7 + (i < 2), 1 + (2 < i < 9), z, z + 1), coat if i % 3 else "teal")
    elif extra == "queue":                # an admiral's powdered tail in a bow
        put(m, back(-8, -5, 1, 25, 37), "ivory")
        put(m, back(-8, -7, 1, 25, 37) & (np.floor(Z) % 3 == 0), "ivory2")
        put(m, back(-9, -6, 3, 33, 35), trim)
        put(m, back(-9, -6, 1, 32, 36), "gold2")
    elif extra == "fin":                  # the crest runs right down the back
        put(m, back(-8, -5, 1, 32, 39), trim)
        put(m, back(-8, -7, 1, 33, 38), glow)
    elif extra == "ears":                 # aerial blades
        for sg in (1, -1):
            put(m, (X > -7) & (X < -4) & (Y * sg > 3) & (Y * sg < 4) & (Z > 33) & (Z < 41 + X), trim)
    elif extra == "cord":                 # a gold ring at the back, a red cord tied through it
        put(m, back(-7, -5, 2, 34, 38), trim)
        put(m, back(-7, -6, 1, 35, 37), "war_red")
        for sg in (1, -1):                # the bow's loops, then its two ends
            put(m, (X > -8) & (X < -6) & (Y * sg > 0) & (Y * sg < 3) & (Z > 33) & (Z < 35), "war_red")
            put(m, (X > -8) & (X < -7) & (Y * sg > 1) & (Y * sg < 2) & (Z > 28) & (Z < 34), "war_red")
            put(m, (X > -9) & (X < -7) & (Y * sg > 1) & (Y * sg < 2) & (Z > 27) & (Z < 29), trim)


def helmet(key):
    d = SETS[key]
    main, main2, trim, glow, cloth, coat = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"], d["coat"]
    m = _model()
    h = d["helm"]
    stripe = True
    if h == "hardhat":                     # a loader's hard hat: lamps, ear cups, a cage bar
        rbox(m, -5, -5, 35, 5, 5, 40, main)
        put(m, (np.abs(X) < 6) & (np.abs(Y) < 6) & (Z > 35) & (Z < 36) & ~((np.abs(X) > 5) & (np.abs(Y) > 5)), main)
        m.box(5, -5, 35, 8, 5, 36, main)                            # brim
        m.box(7, -4, 35, 8, 4, 36, "opt_yellow2")
        m.box(-5, -1, 39, 5, 1, 41, "orange")                       # ridge
        sym(m, -4, 2, 39, 4, 3, 41, "opt_yellow2")
        m.box(5, -3, 36, 6, 3, 39, "gunmetal")                      # twin lamps on a bracket
        sym(m, 6, 1, 36, 7, 3, 39, "steel")
        sym(m, 6, 1, 37, 8, 2, 39, "steel")
        sym(m, 7, 1, 37, 8, 3, 38, "lamp_amber")
        sym(m, -2, 5, 30, 2, 7, 35, "gunmetal")                     # ear cups
        sym(m, -1, 6, 31, 1, 8, 34, "hazard")
        sym(m, 2, 5, 30, 5, 6, 31, "gunmetal2")                     # the bar round the jaw
        m.box(5, -6, 29, 6, 6, 30, "gunmetal2")
        m.box(5, -2, 28, 6, 2, 30, "steel2")
        stripe = False
    elif h == "welded":                    # a mask of welded plates with one great eye
        shell(m, main2, jaw="gunmetal")
        put(m, (Y < 0) & (Z > 34), main, only_solid=True)           # patched in quarters
        put(m, (Y > 0) & (X < 0) & (Z > 35), coat, only_solid=True)
        m.box(4, -5, 28, 6, 5, 38, main2)
        m.box(4, -5, 33, 7, 0, 38, main)
        m.box(6, -4, 35, 7, -1, 36, "dark")                         # a slit for the other eye
        for z0 in range(28, 38, 2):
            m.box(6, 0, z0, 7, 1, z0 + 1, "copper")
        q = np.hypot(Y - 2.2, Z - 34)
        put(m, (q < 3.1) & (X > 5) & (X < 8), "gunmetal2")
        put(m, (q < 2.3) & (X > 7) & (X < 9), "brass")
        put(m, (q < 1.6) & (X > 7) & (X < 9), glow)
        put(m, (q < 3.3) & (Z > 36) & (X > 6) & (X < 10), coat)     # a lid over it
        m.box(5, -4, 28, 7, 3, 32, "gunmetal")                      # a grille cut from a radiator
        for y in (-4, -2, 0, 2):
            m.box(6, y, 28, 7, y + 1, 32, "steel")
        seg(m, (6, -4.5, 29.5), (1, -6.5, 30), 1.1, "copper")        # an air pipe round to the back
        seg(m, (1, -6.5, 30), (-4, -6, 34), 1.1, "copper")
        m.box(-3, -7, 33, 0, -5, 42, "steel2")                      # a stack
        m.box(-3, -7, 41, 0, -5, 42, "rusty")
        m.box(-2, -6, 41, -1, -5.5, 42, "dark")
        stripe = False
        m.box(-4, -1, 38, 4, 1, 40, "orange")
    elif h == "bell":                      # a diver's bell with a glowing port
        r = np.sqrt((X / 6.6) ** 2 + (Y / 6.6) ** 2 + ((Z - 34) / 6.8) ** 2)
        put(m, (r < 1) & (Z > 27), main)
        put(m, (np.maximum(np.abs(X), np.abs(Y)) < 6) & (Z > 26) & (Z < 29) & ~((np.abs(X) > 5) & (np.abs(Y) > 5)), main2)
        put(m, (r < 1) & (np.abs(Z - 38.5) < 0.6), main2)
        q = np.hypot(Y, Z - 33.5)
        put(m, (q < 4.4) & (X > 3) & (X < 7), main2)
        put(m, (q < 3.3) & (X > 5) & (X < 7), glow)
        put(m, (q < 3.3) & (X > 6) & (X < 8) & ((np.abs(Y) < 0.6) | (np.abs(Z - 33.5) < 0.6)), "gunmetal2")   # bars
        for t in range(8):
            y, z = 3.9 * np.cos(t * np.pi / 4 + 0.4), 33.5 + 3.9 * np.sin(t * np.pi / 4 + 0.4)
            put(m, (np.abs(Y - y) < 0.7) & (np.abs(Z - z) < 0.7) & (X > 6) & (X < 8), "steel")
        for sg in (1, -1):                                          # side ports
            q = np.hypot(X, Z - 34)
            put(m, (q < 2.7) & (Y * sg > 5) & (Y * sg < 7.5), main2)
            put(m, (q < 1.7) & (Y * sg > 6) & (Y * sg < 7.5), "glass")
            seg(m, (4, 5 * sg, 29), (-3, 7 * sg, 29), 1.1, trim if sg > 0 else "gunmetal")
            seg(m, (-3, 7 * sg, 29), (-6, 4 * sg, 27), 1.1, trim if sg > 0 else "gunmetal")
        put(m, (np.hypot(X, Y) < 2) & (Z > 40) & (Z < 42), "steel2")
        stripe = False
        put(m, (r < 1) & (np.abs(Y) < 1) & (Z > 39), "orange", only_solid=True)
    elif h == "dome":                      # a glass bowl in a white hood
        shell(m, main, jaw=main2)
        put(m, (X > 2) & (np.abs(Y) < 4) & (Z > 30) & (Z < 37), "glass", only_solid=True)
        put(m, (X > 0) & (X < 4) & (np.abs(Y) > 4) & (Z > 31) & (Z < 36), "glass", only_solid=True)
        m.box(5, -3, 31, 6, 3, 36, "glass")
        m.box(5, 1, 34, 6, 3, 35, "helix_cyan")                     # a glint
        m.box(4, -3, 28, 6, 3, 30, main2)
        m.box(5, -1, 28, 6, 1, 29, glow)
        m.box(-6, -1, 34, -4, 1, 41, trim)
    elif h == "visor":                     # an open-browed officer's helm
        shell(m, main, jaw=main2)
        m.box(4, -5, 32, 6, 5, 36, "dark", only_solid=True)
        m.box(5, -4, 32, 6, 4, 36, "dark")
        m.box(5, -4, 33, 6, 4, 34, glow)
        m.box(5, -4, 36, 7, 4, 37, trim)                            # peak
        sym(m, -1, 5, 31, 2, 6, 35, trim)
    elif h == "hood":                      # a deep hood over a violet-eyed mask
        shell(m, cloth, top=38)
        a, b = X, np.abs(Y)
        hood = (a > -7) & (a < 5) & (b < 6) & (Z > 27) & (Z < 41) & ~((b > 5) & ((a < -6) | (a > 4))) & ~((Z > 40) & ((b > 4) | (a < -5)))
        hood &= ~((Z > 39) & (b > 5))
        hood &= ~((a > -4) & (b < 4) & (Z < 38 + (a < 3)))          # hollow round the face
        put(m, hood, coat)
        put(m, hood & (a > 4), main)                                # its lined edge
        put(m, (X > 3) & (X < 4) & (np.abs(Y) < 4) & (Z > 28) & (Z < 38), "umbra_black")
        sym(m, 4, 1, 33, 5, 3, 34, glow)
        m.box(3, -3, 28, 5, 3, 31, main)                            # half mask
        m.box(-8, -2, 28, -6, 2, 37, coat)
        stripe = False
        m.box(4, -1, 39, 5, 1, 40, "orange")
    elif h == "beak":                      # a falcon: pale cheeks, hooked beak, a crest swept back
        shell(m, main, jaw="ivory")
        m.box(4, -5, 29, 5, 5, 34, "ivory")
        m.box(4, -4, 28, 6, 4, 33, "ivory")
        sym(m, 5, 2, 28, 6, 3, 33, "corv_navy2")                    # the moustache stripe
        sym(m, 3, 4, 29, 5, 5, 33, "ivory2")
        m.box(5, -4, 33, 6, 4, 36, "dark")
        sym(m, 5, 1, 33, 6, 4, 35, "cyan_dim")                          # fierce eyes under a slanted brow
        sym(m, 5, 1, 34, 6, 2, 35, "dark")
        for k in range(5):
            sym(m, 5, k, 34.6 + k * 0.6, 7, k + 1, 36.2 + k * 0.6, trim)
        m.box(5, -1, 32, 8, 1, 36, trim)                            # beak
        m.box(7, -1, 30, 9, 1, 34, trim)
        m.box(8, -1, 29, 9, 1, 31, "dark")
        m.box(5, -2, 31, 7, 2, 33, "corv_gold2")
        for y, z0, x1, c in ((3.0, 38.4, -8, "blue2"), (0, 39.6, -10, main)):   # three long feathers off the crown
            for sg in ((1,) if not y else (1, -1)):
                m.box(-6, -1, 38, 3, 1, 40, main)
                seg(m, (1, y * sg, z0), (x1, y * sg * 1.3, z0 + 3.5), 1.2, c)
                seg(m, (x1 + 1.5, y * sg * 1.3, z0 + 3.1), (x1 - 1, y * sg * 1.35, z0 + 4), 0.8, trim)
    elif h == "welder":
        shell(m, main, jaw=main2)
        m.box(4, -4, 28, 6, 4, 38, main2)                           # the drop-down plate
        m.box(5, -5, 30, 6, 5, 37, main2)
        m.box(6, -3, 33, 7, 3, 36, trim)
        m.box(6, -2, 34, 7, 2, 35, glow)
        for z0 in (29, 31):
            m.box(5, -2, z0, 6, 2, z0 + 1, "dark")
        sym(m, 1, 5, 33, 4, 6, 36, "gunmetal")                      # hinges
    elif h == "bucket":                    # a slit-eyed pot helm
        shell(m, main)
        m.box(5, -4, 28, 6, 4, 37, main)
        m.box(5, -4, 33, 6, 4, 35, "dark")
        sym(m, 5, 1, 33, 6, 3, 34, glow)
        m.box(5, -1, 28, 6, 1, 36, trim)                            # nose guard
        put(m, (Z > 36) & (Z < 37), trim, only_solid=True)
        for z0 in (29, 31):
            sym(m, 5, 2, z0, 6, 4, z0 + 1, "dark")
    elif h == "tee":                       # the boarding marine: a burning T under an armoured brow
        shell(m, main, jaw=main2)
        m.box(5, -4, 28, 6, 4, 37, "dark")
        sym(m, 4, 1, 28, 7, 5, 32, main)                            # cheek plates
        sym(m, 6, 1, 28, 7, 5, 29, trim)
        sym(m, 6, 2, 30, 7, 4, 31, "dark")
        m.box(5, -4, 33, 6, 4, 35, "red_glow_dim")                      # the T
        m.box(5, -1, 29, 6, 1, 35, "red_glow_dim")
        m.box(4, -5, 35, 7, 5, 37, main)                            # brow
        m.box(6, -5, 36, 8, 5, 37, trim)
        m.box(6, -1, 36, 8, 1, 39, trim)
        m.box(4, -4, 37, 6, 4, 38, main)
        sym(m, -3, 5, 31, 2, 6, 36, main2)                          # ear plates, a lamp and an aerial
        sym(m, -2, 5, 32, 1, 7, 35, trim)
        m.box(-2, 5, 35, -1, 6, 43, "steel")
        m.box(-2, 5, 42, -1, 6, 43, "red_glow_dim")
        for x0, zt in ((-5, 40), (-3, 41), (0, 41), (2, 40)):        # a low armoured keel
            m.box(x0, -1, 37, x0 + 3, 1, zt, "orange")
        stripe = False
    elif h == "hazard":                    # one-eyed deep-mine helm
        shell(m, main)
        m.box(5, -4, 28, 7, 4, 37, main2)
        m.ellipsoid((6.5, 0.0, 33.0), (1.6, 2.6, 2.6), "gunmetal2")
        m.box(7, -1, 32, 8.5, 1, 34, glow)
        for y0 in (-4, 0):
            m.box(5, y0, 36, 7, y0 + 2, 38, "hazard")
        for y0 in (-2, 2):
            m.box(5, y0, 36, 7, y0 + 2, 38, "hazard_k")
        sym(m, -2, 5, 30, 2, 6, 36, trim)
    elif h == "skull":                     # a bone face plate
        shell(m, main, jaw=main2)
        m.box(4, -4, 31, 6, 4, 38, "ivory")
        m.box(4, -3, 27, 6, 3, 31, "ivory2")
        sym(m, 5, 1, 33, 6, 4, 35, "dark")                          # sockets under a heavy brow
        sym(m, 5, 3, 35, 6, 4, 36, "dark")
        sym(m, 5, 1, 33, 6, 2, 34, glow)
        m.box(5, -1, 31, 6, 1, 33, "dark")                          # nose
        m.box(5, -3, 29, 6, 3, 30, "dark")                          # a row of teeth, top and bottom
        for y in (-3, -1, 0, 2):
            m.box(5, y, 27 if y in (-1, 0) else 28, 6, y + 1, 31, "ivory")
        sym(m, 5, 3, 31, 6, 4, 32, main2)                           # hollow cheeks
        for x0, zt in ((-5, 41), (-3, 42), (-1, 42), (1, 41)):
            m.box(x0, -1, 38, x0 + 1, 1, zt, trim)                  # a spined crest
        stripe = False
        sym(m, -5, 4, 35, 3, 5, 36, "orange", only_solid=True)
    elif h == "crest":
        shell(m, main, jaw=main2)
        m.box(5, -4, 32, 6, 4, 36, "dark")
        m.box(5, -4, 34, 6, 4, 35, glow)
        m.box(-7, -1, 36, -3, 1, 41, trim)                          # a swept fin
        m.box(-5, -1, 38, 2, 1, 41, trim)
        m.box(2, -1, 38, 4, 1, 40, trim)
        sym(m, 2, 4, 28, 5, 5, 32, trim)
        stripe = False
        sym(m, -5, 4, 36, 4, 5, 37, "orange", only_solid=True)
    elif h == "furnace":                   # a stove front, embers behind the grille
        shell(m, main)
        m.box(5, -4, 28, 7, 4, 38, main2)
        for y in (-3, -1, 1):
            m.box(6, y, 29, 7, y + 1, 34, glow)
            m.box(6, y + 1, 29, 7, y + 2, 34, "dark")
        m.box(6, -3, 35, 7, 3, 36, glow)
        m.box(6, -4, 36, 7, 4, 37, trim)
        m.box(-4, 2, 38, -1, 5, 43, "gunmetal2")                    # a stub chimney
        m.box(-4, 2, 42, -1, 5, 43, trim)
    elif h == "rebreather":                # a low iron pot behind a tall gorget, one burning slit
        shell(m, main, jaw=main2, top=38)
        m.box(4, -5, 32, 6, 5, 37, main)
        m.box(5, -4, 32, 6, 4, 36, "dark")
        m.box(5, -4, 33, 6, 4, 35, glow)
        m.box(5, -5, 36, 7, 5, 37, main)                            # brow
        m.box(6, -5, 36, 7, 5, 37, trim)
        a, b = np.abs(X + 0.5) - 6.5, np.abs(Y) - 7                 # the gorget
        q = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & ~((a < -1.5) & (b < -1.5)) & (Z > 26) & (Z < 31 + (X < 0))
        q &= ~((X > 0) & (np.abs(Y) < 3))
        put(m, q, main2)
        put(m, q & (Z > 30 + (X < 0)), trim)
        r = np.hypot(Y, Z - 30)                                     # the breather and its hoses
        put(m, (r < 2.9) & (X > 4) & (X < 7), "gunmetal")
        put(m, (r < 2.0) & (X > 6) & (X < 8), "steel")
        put(m, (r < 2.0) & (X > 7) & (X < 8) & (np.floor(Z) % 2 == 0), "dark")
        for sg in (1, -1):
            for i, (y, z) in enumerate(((3, 29), (4, 28), (5, 27), (5.5, 26))):
                put(m, (X > 5) & (X < 7.5) & (np.hypot(Y - y * sg, Z - z) < 1.2), "dark" if i % 2 else "steel2")
        sym(m, -2, 5, 32, 2, 6, 36, main2)
        sym(m, -1, 5, 33, 1, 7, 35, trim)
    elif h == "knight":                    # an admiral's helm under a tricorn
        shell(m, main, jaw=main2)
        m.box(5, -4, 28, 6, 4, 37, main)
        m.box(5, -4, 33, 6, 4, 35, "dark")
        m.box(5, -4, 34, 6, 4, 35, glow)
        m.box(5, -1, 28, 7, 1, 36, trim)
        tricorn(m, coat, trim, z=37)
        stripe = False
        m.box(5, 1, 38, 7, 3, 41, "orange")                         # cockade
    elif h == "horned":
        shell(m, main, jaw=main2)
        m.box(4, -4, 31, 6, 4, 38, main2)
        sym(m, 5, 1, 33, 6, 4, 35, glow)
        m.box(5, -1, 33, 6, 1, 38, main)
        sym(m, 4, 2, 27, 7, 4, 31, trim)                            # tusks
        for sg in (1, -1):
            for (a, b, r) in (((0.0, 5.0, 36.5), (-0.5, 8.0, 38.5), 1.5), ((-0.5, 8.0, 38.5), (0.5, 9.0, 43.0), 1.1), ((0.5, 9.0, 43.0), (2.0, 8.0, 46.0), 0.7)):
                seg(m, (a[0], a[1] * sg, a[2]), (b[0], b[1] * sg, b[2]), r, trim)
    elif h == "imp":                       # a red devil: great curled horns, swept ears, fangs
        shell(m, main, jaw=main)
        m.box(4, -4, 29, 6, 4, 38, main)
        m.box(4, -3, 27, 6, 3, 29, main)
        m.box(5, -2, 26, 7, 2, 28, "red_dark")                      # a pointed chin
        m.box(6, -1, 25, 7, 1, 27, "red_dark")
        sym(m, 5, 1, 33, 6, 4, 36, "dark")                          # deep sockets, burning slits
        sym(m, 5, 1, 33, 6, 3, 34, glow)
        sym(m, 5, 2, 34, 6, 4, 35, glow)
        for k in range(4):                                          # brows meeting over the nose
            sym(m, 5, k, 35 + k * 0.7, 7, k + 1, 36.4 + k * 0.7, "red_dark")
        m.box(5, -1, 32, 8, 1, 35, main)                            # hooked nose
        m.box(7, -1, 31, 8, 1, 33, "red_dark")
        m.box(5, -4, 29, 6, 4, 32, "dark")                          # jaws, lit from inside
        m.box(5, -3, 30, 6, 3, 31, "ember")
        for y in (-4, -2, 1, 3):
            m.box(5, y, 30, 7, y + 1, 32, "ivory")
        sym(m, 5, 2, 29, 7, 3, 30, "ivory")
        for sg in (1, -1):
            seg(m, (0, 5 * sg, 33), (-3, 8.5 * sg, 36), 1.4, main)   # ears
            seg(m, (-3, 8.5 * sg, 36), (-5, 10.5 * sg, 38.5), 0.8, "red_dark")
            horn(m, sg, ((2, 3, 38), (1, 5.5, 41), (-2, 7, 43.5), (-1, 7.5, 46.5), (2, 7, 48)), (1.7, 1.5, 1.2, 0.8), ("gunmetal", trim))
    elif h == "stag":                      # a deer skull under branching antlers
        shell(m, main, jaw=main2)
        m.box(4, -4, 33, 6, 4, 38, "ivory2")
        m.box(4, -3, 30, 7, 3, 34, "ivory2")
        m.box(4, -2, 27, 8, 2, 31, "ivory2")                        # the long muzzle
        sym(m, 5, 1, 34, 6, 4, 36, "dark")
        sym(m, 5, 2, 34, 6, 3, 35, glow)
        sym(m, 7, 0, 28, 8, 1, 30, "dark")
        wood = ("wood_warm", "ivory")
        for sg in (1, -1):
            horn(m, sg, ((-1, 3.5, 38), (-2, 7, 42), (-1, 10, 46), (0, 10, 50)), (1.1, 1.0, 0.8), wood)
            horn(m, sg, ((-2, 7, 42), (3, 8, 45)), (0.8,), wood)
            horn(m, sg, ((-1, 9.5, 45), (-3, 13, 48)), (0.8,), wood)
            horn(m, sg, ((-2, 7, 42), (-2, 5, 47)), (0.8,), wood)
    elif h == "ram":                       # great horns curled round the ears
        shell(m, main, jaw=main2)
        m.box(4, -4, 28, 6, 4, 37, main)
        m.box(5, -4, 33, 6, 4, 35, "dark")
        sym(m, 5, 1, 33, 6, 4, 34, glow)
        m.box(5, -1, 29, 7, 1, 38, trim)
        for z0 in (29, 31):
            sym(m, 5, 2, z0, 6, 3, z0 + 1, "dark")
        for sg in (1, -1):
            horn(m, sg, ((1, 4.5, 38), (-3, 7, 39.5), (-6, 8.5, 36), (-4, 9, 31.5), (0, 9.5, 30), (3, 10, 32.5)), (1.9, 1.8, 1.6, 1.3, 0.9))
            for (x, z0) in ((-3, 39.5), (-6, 36), (-4, 31.5)):      # growth rings
                c = (np.abs(X - x) < 1) & (Y * sg > 5) & (np.abs(Z - z0) < 3)
                put(m, c & (m.g == M["ivory2"]), "fabric_oat2")
    elif h == "oni":                       # a red lacquer demon
        shell(m, main, jaw=main2)
        m.box(4, -4, 29, 6, 4, 37, "war_red")
        m.box(4, -3, 28, 6, 3, 29, "war_red2")
        sym(m, 5, 1, 33, 6, 4, 35, "umbra_black")
        sym(m, 5, 1, 33, 6, 3, 34, "window")                        # gold eyes under a scowl
        sym(m, 5, 2, 36, 6, 4, 37, "umbra_black")
        m.box(5, -1, 32, 7, 1, 34, "war_red2")
        m.box(5, -3, 30, 6, 3, 31, "umbra_black")
        sym(m, 5, 2, 29, 7, 3, 33, "ivory")                         # tusks
        put(m, (Z > 37) & (Z < 38), trim, only_solid=True)
        for sg in (1, -1):
            horn(m, sg, ((4, 2.5, 37), (6, 3, 41), (5, 3.5, 46)), (1.4, 0.9), ("gold", "ivory"))
    elif h == "bull":                      # wide horns, a ring through the snout
        shell(m, main, jaw=main2)
        m.box(4, -4, 32, 6, 4, 38, main)
        m.box(4, -3, 28, 8, 3, 32, main2)                           # snout
        sym(m, 7, 1, 30, 8, 2, 31, "dark")
        m.box(8, -2, 27, 9, 2, 30, "gold")
        m.box(8, -1, 28, 9, 1, 30, 0)
        sym(m, 5, 2, 34, 6, 4, 35, glow)
        m.box(5, -1, 32, 6, 1, 38, trim)
        for sg in (1, -1):
            horn(m, sg, ((0, 4, 37), (0, 9, 37.5), (2, 13, 40), (4, 14, 45)), (2.0, 1.7, 1.1))
            put(m, (Y * sg > 6) & (Y * sg < 7) & (np.abs(X) < 3) & (Z > 34) & (Z < 41), trim, only_solid=True)
    elif h == "dread":                     # a crown of six horns over a burning skull
        shell(m, main, jaw=main2)
        m.box(4, -4, 31, 6, 4, 38, "steel2")
        m.box(4, -3, 27, 6, 3, 31, "steel2")
        sym(m, 5, 1, 33, 6, 4, 35, glow)
        sym(m, 5, 3, 35, 6, 4, 36, glow)
        m.box(5, -1, 31, 6, 1, 33, "dark")
        m.box(5, -3, 29, 6, 3, 30, glow)
        for y in (-3, -1, 0, 2):
            m.box(5, y, 27 if y in (-1, 0) else 28, 6, y + 1, 31, "steel2")
        iron = ("dark", "ember")
        for sg in (1, -1):
            horn(m, sg, ((0, 4.5, 37), (-1, 9, 39), (0, 11.5, 44), (2, 10, 50)), (2.0, 1.5, 0.9), iron)
            horn(m, sg, ((3, 2, 38), (4, 2.5, 42), (3, 3, 45)), (1.2, 0.8), iron)
            horn(m, sg, ((-3, 4.5, 36), (-7, 7, 38), (-9, 7, 43)), (1.4, 0.9), iron)
    if stripe:
        m.box(-5, -1, 37, 4, 1, 40, "orange", only_solid=True)
    helmet_back(m, key)
    if h == "hardhat":                    # an open helmet: your head hides what is behind it (heads.py MASK)
        m.g[(m.g == 0) & (np.abs(X) < 4) & (np.abs(Y) < 4) & (Z > 27) & (Z < 38)] = 239
    if {"junk", "salvor"} & set(d["wear"]):    # what stands up behind the head goes over it from behind
        m.g[(m.g == 0) & (torso_grid(key) != 0) & (X < -5) & (Z > 24)] = 239
    return _finish(m, "helmet_" + key)


def loose_helmet(style):
    """The older helmets, on the same shell; orange is the helmet paint."""
    m = _model()
    if style == "classic":                 # the spacer's helmet and life-support pack
        shell(m, "white", jaw="gunmetal")
        m.box(4, -4, 31, 6, 4, 36, "gunmetal2")
        m.box(5, -3, 32, 6, 3, 35, "glass")
        m.box(5, 1, 34, 6, 3, 35, "lamp_amber")
        m.box(-5, -1, 37, 4, 1, 40, "orange", only_solid=True)
        sym(m, -1, 5, 31, 2, 6, 35, "orange")
        rbox(m, -9, -4, 16, -5, 4, 26, "white2")
        m.box(-9, -4, 20, -5, 4, 21, "orange", only_solid=True)
        m.box(-10, -2, 17, -9, 2, 19, "gunmetal")
    elif style == "visor":                 # a pilot's cap with a drop visor
        rbox(m, -5, -5, 35, 5, 5, 40, "orange")
        m.box(-5, -5, 35, 5, 5, 36, "orange2", only_solid=True)
        m.box(4, -5, 36, 6, 5, 37, "gunmetal")
        m.box(5, -4, 34, 6, 4, 36, "glass")
        sym(m, -2, 4, 31, 2, 6, 36, "gunmetal")
    elif style == "dome":
        shell(m, "orange", jaw="gunmetal")
        put(m, (X > 1) & (np.abs(Y) < 4) & (Z > 30) & (Z < 38), "glass", only_solid=True)
        m.box(5, -3, 31, 6, 3, 37, "glass")
        m.box(5, 1, 35, 6, 3, 36, "steel")
    elif style == "combat":
        shell(m, "orange", jaw="gunmetal2")
        m.box(5, -4, 28, 6, 4, 37, "orange")
        m.box(5, -4, 32, 6, 4, 35, "dark")
        m.box(5, -4, 33, 6, 4, 34, "lamp_amber")
        m.box(5, -2, 28, 7, 2, 31, "gunmetal")
    elif style == "bounty":                # the hunter: a dark T under a hat brim
        shell(m, "orange", jaw="orange2")
        m.box(5, -4, 29, 6, 4, 37, "orange")
        m.box(5, -4, 33, 6, 4, 35, "dark")
        m.box(5, -1, 28, 6, 1, 35, "dark")
        put(m, (np.hypot(X / 1.1, Y) < 8.4) & (Z > 37) & (Z < 38), "wood_warm2")
        rbox(m, -5, -5, 38, 5, 5, 42, "wood_warm2")
        m.box(-5, -5, 38, 5, 5, 39, "dark", only_solid=True)
    else:                                  # relic: a crowned bone mask
        shell(m, "gunmetal2", jaw="dark")
        m.box(4, -4, 30, 6, 4, 37, "gold")
        sym(m, 5, 1, 33, 6, 4, 35, "umbra_seam")
        m.box(5, -1, 28, 6, 1, 33, "gold")
        for (x, y) in ((4, -4), (4, -1), (4, 2), (0, 4), (0, -5), (-4, 4), (-4, -5), (-5, -1)):
            m.box(x, y, 37, x + 1, y + 1 + (x == 4), 42 if (x + y) % 2 else 41, "gold")
        m.box(-5, -5, 37, 5, 5, 38, "gold2", only_solid=True)
        m.box(-5, -1, 38, 3, 1, 39, "orange", only_solid=True)
    return _finish(m, "helmet_" + style)


# --------------------------------------------------------------- backpacks


def roll(m, x, z, r, y0, y1, mat, end, strap):
    """A blanket or tarp rolled up across the back: straps round it and the
    spiral showing at each end."""
    c = np.hypot(X - x, Z - z)
    s = (c < r) & (Y > y0) & (Y < y1)
    put(m, s, mat)
    cap = s & ((Y < y0 + 1) | (Y > y1 - 1))
    put(m, cap & (c < r - 1), end)
    put(m, cap & (c < r - 2), mat)
    for y in (y0 + 3, y1 - 4):
        put(m, (c < r + 0.6) & (Y > y) & (Y < y + 1), strap)


def buckle(m, x, y, z, mat="gold"):
    m.box(x - 1, y - 1, z, x, y + 1, z + 2, mat)


def lantern(m, x, y, z, glow="window"):
    """A little storm lantern on a hook."""
    m.box(x - 1.5, y - 1.5, z, x + 1.5, y + 1.5, z + 5, "gunmetal2")
    m.box(x - 1.5, y - 0.5, z + 1, x + 1.5, y + 0.5, z + 4, glow)
    m.box(x - 0.5, y - 1.5, z + 1, x + 0.5, y + 1.5, z + 4, glow)
    m.box(x - 0.5, y - 0.5, z + 5, x + 0.5, y + 0.5, z + 7, "brass")


def pack(key):
    """Backpacks on the back, behind the torso armour (fine x -18..-6), the
    outside facing -x. Each is a kit bag somebody lives out of: the bag
    itself, its straps and buckles, then what is tied on. The gunrunner
    harness carries a second big gun instead of much kit: a slim frame with
    two rifle clamps at the shoulders."""
    cls, main, main2, trim = PACKS[key]
    m = _model()
    if key == "satchel":                   # a leather bag, a skull on the flap, a red blanket on top
        rbox(m, -12, -5, 14, -6, 5, 25, main)
        m.box(-12, -5, 14, -6, 5, 15, "bark2", only_solid=True)
        rbox(m, -13, -5, 18, -6, 5, 26, main2)                      # the flap, hanging over the front
        m.box(-13, -5, 18, -12, 5, 19, trim, only_solid=True)
        m.g[(X < -12) & (np.abs(Y) > 3) & (Z < 20) & (Z > 17)] = 0  # its cut corners
        F.emblem(m, 26, "ivory", face="back")
        for y in (-4, 4):
            m.box(-13, y - 0.5, 15, -12, y + 0.5, 18, "bark2")
            buckle(m, -12, y, 16, trim)
        roll(m, -9, 28, 2.6, -7, 7, "war_red", "war_red2", "bark2")
        rbox(m, -11, 5, 14, -7, 8, 20, main)                        # a tin cup and a side pocket
        m.box(-11, 5, 19, -7, 8, 20, trim, only_solid=True)
        rbox(m, -11, -8, 14, -8, -5, 18, "steel")
        m.box(-10, -7, 17, -9, -6, 18, "dark")
    elif key == "harness":                 # a gun frame: crossed straps, a skull plate, a rack of shells
        seg(m, (-7.0, 7.0, 28.0), (-7.0, -6.0, 13.0), 1.1, "wood_warm2")
        seg(m, (-7.0, -7.0, 28.0), (-7.0, 6.0, 13.0), 1.1, "wood_warm2")
        m.box(-8, -7, 24, -6, 7, 26, main)
        rbox(m, -10, -4, 16, -6, 4, 25, main2)
        put(m, (X < -9) & (np.abs(Y) < 4) & (Z > 16) & (Z < 17), trim, only_solid=True)
        F.emblem(m, 25, "ivory", face="back")
        for y in range(-7, 7, 2):                                   # shells along the bottom strap
            m.box(-9, y, 11, -7, y + 1, 16, "war_red")
            m.box(-9, y, 11, -7, y + 1, 12, "brass")
        m.box(-8, -7, 13, -7, 7, 14, "wood_warm2")
        for sg in (1, -1):                                          # clamps: a jaw each side with a sprung lip
            y0, y1 = sorted((5 * sg, 9 * sg))
            rbox(m, -11, y0, 23, -7, y1, 28, main)
            m.box(-11, y0 + 1, 25, -9, y1 - 1, 28, "dark")
            m.box(-12, y0, 23, -11, y1, 24, trim)
            m.box(-11, y0, 27, -10, y0 + 1, 29, trim)
            m.box(-11, y1 - 1, 27, -10, y1, 29, trim)
    elif key == "sling":                   # a courier's case with gold wings and its map tubes
        for y, z, c, cap in ((3, 34, "ivory", "corv_gold"), (6, 31, "fabric_rust", "corv_gold")):
            seg(m, (-9.0, y - 7.0, 15.0), (-9.0, y, z), 1.5, c)
            seg(m, (-9.0, y - 0.3, z - 1.0), (-9.0, y, z), 1.55, cap)
        rbox(m, -13, -7, 14, -6, 4, 27, main)
        put(m, (X < -12) & (m.g != 0) & ((Z < 15) | (Z > 26) | (Y < -6) | (Y > 3)) & (Y < 4) & (Z < 27) & (Z > 14), trim)
        m.box(-14, -7, 22, -12, 4, 27, main2, only_solid=True)
        m.box(-14, -6, 21, -13, 3, 27, main2)                       # flap
        m.box(-14, -6, 21, -13, 3, 22, trim)
        for sg in (1, -1):                                          # a winged badge
            for i in range(4):
                y = -1.5 + sg * (1.5 + i)
                m.box(-15, y - 0.5, 22 + i * 0.7, -13, y + 0.5, 24 + i * 0.7, trim)
        m.box(-15, -2.5, 21, -13, -0.5, 25, "ivory")
        m.box(-15, -2, 23, -14.5, -1, 24, "war_red")
        for y in (-5, 2):
            m.box(-14, y - 0.5, 16, -13, y + 0.5, 20, "wood_warm2")
            buckle(m, -13, y, 17, trim)
        rbox(m, -11, 4, 14, -7, 8, 20, main2)
        m.box(-11, 4, 19, -7, 8, 20, trim, only_solid=True)
    elif key == "fieldpack":               # canvas and leather, a bedroll, a lantern, a pick
        rbox(m, -14, -6, 12, -6, 6, 27, main)
        m.box(-14, -6, 12, -6, 6, 14, trim, only_solid=True)        # leather base
        rbox(m, -15, -6, 21, -6, 6, 28, main2)                      # lid
        m.box(-15, -6, 21, -14, 6, 22, "atlas_cream2", only_solid=True)
        rbox(m, -16, -4, 14, -13, 4, 20, main2)                     # front pocket
        m.box(-16, -4, 18, -13, 4, 20, main, only_solid=True)
        m.box(-17, -1, 17, -16, 1, 19, "gold")
        for y in (-5, 5):                                           # straps down the front
            m.box(-16, y - 0.5, 13, -14, y + 0.5, 26, trim)
            buckle(m, -16, y, 19, "brass")
        star = ("..#..", "#####", ".###.", ".#.#.")   # a painted star on the lid
        F.emblem(m, 27, "atlas_cream", face="back", rows=star, y=1)
        roll(m, -10, 30.5, 2.9, -8, 8, "war_red2", "war_red", trim)
        rbox(m, -12, 6, 13, -7, 9, 21, main2)                       # side pouch
        m.box(-12, 6, 19, -7, 9, 21, trim, only_solid=True)
        rbox(m, -11, -9, 13, -8, -6, 19, "steel2")                  # canteen
        m.box(-10, -8, 19, -9, -7, 20, "steel")
        seg(m, (-15.5, 8.5, 12.0), (-15.5, 8.5, 29.0), 0.7, "wood_warm")
        for q, z in ((-3, 27), (-2, 28), (-1, 29), (0, 29), (1, 29), (2, 28), (3, 27)):
            m.box(-16.5, 8 + q, z, -15, 9 + q, z + 1.4, "steel")
        lantern(m, -13, -8.5, 21)
    else:  # mule: a hazard-striped frame, a sea chest, gas bottles, a flag
        for y in (-7, 5):
            m.box(-17, y, 8, -15, y + 2, 35, trim)
            put(m, (X < -15) & (X > -17) & (Y > y) & (Y < y + 2) & (Z > 8) & (Z < 35) & (np.floor(Z / 2) % 3 == 0), "hazard_k")
            m.box(-8, y, 8, -6, y + 2, 35, main2)
            for z in (8, 33):
                m.box(-17, y, z, -6, y + 2, z + 2, main2)
        m.box(-17, -7, 8, -6, 7, 10, main2)                         # the shelf
        m.box(-17, -5, 33, -15, 5, 35, main2)
        rbox(m, -16, -5, 10, -7, 5, 23, "wood_warm2")               # the chest: iron-bound, a skull for a lock
        for z in (12, 15, 18):
            m.box(-16, -5, z, -7, 5, z + 1, "wood_warm", only_solid=True)
        m.box(-17, -5, 19, -7, 5, 20, "brass")
        for y in (-5, 4):
            m.box(-17, y, 10, -7, y + 1, 23, "brass")
        m.box(-17, -4, 12, -16, 4, 19, "wood_warm2")
        F.emblem(m, 20, "ivory", face="back")
        roll(m, -11.5, 26, 3.4, -7, 7, "teal2", "teal", "wood_warm2")   # tarp
        for y, c in ((-2.6, "war_red"), (2.6, "steel")):            # two gas bottles lying on top
            s = np.hypot(X + 11.5, Z - 31) < 2.1
            put(m, s & (np.abs(Y - y) < 2.4), c)
            put(m, s & (np.abs(Y - y) < 0.5), "ivory")
        for y in (-9, 7):                                           # side cans
            rbox(m, -14, y, 10, -9, y + 2, 19, "orange")
            m.box(-13, y, 13, -10, y + 2, 14, "orange2", only_solid=True)
            m.box(-12, y, 19, -11, y + 2, 21, "gunmetal2")
        lantern(m, -16, -9, 24)
        m.box(-8, 6, 35, -7, 7, 50, "steel2")                       # the flag
        flag = ("#########", "###iii###", "##iiiii##", "##ioioi##", "##iiiii#.", "###ioi##.", "#######..")
        for r, row in enumerate(flag):
            for c, ch in enumerate(row):
                if ch != ".":
                    m.box(-8, 7 + c, 49 - r, -7, 8 + c, 50 - r, "ivory" if ch == "i" else "umbra_black")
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
for _k in list(SETS) + list(LOOSE):
    MODELS["vx_chr_torso_" + _k] = (lambda k=_k: without({"cape", "tails"}, lambda: torso(k)))
    for _w, _n in (("tails", "tails"), ("cape", "cape"), ("half", "cape")):
        if _w in spec(_k)["wear"]:
            MODELS["vx_chr_%s_%s" % (_n, _k)] = (lambda k=_k, n=_n: hanging(n, lambda: torso(k)))
    for _p in ARM_POSES:
        MODELS["vx_chr_arms_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: arms(k, p))
for _k in ("classic", "visor", "dome", "combat", "bounty", "relic"):
    MODELS["vx_chr_helmet_" + _k] = (lambda k=_k: loose_helmet(k))
for _k in SETS:
    MODELS["vx_chr_helmet_" + _k] = (lambda k=_k: helmet(k))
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
