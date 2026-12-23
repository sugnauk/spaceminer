"""Galaxy at Large ON-FOOT ENEMIES: the four crews you fight (bandit: pirates,
rust: the scrap clans, guard: Concord security, husk: the Vharr brood), each
with two troopers and its own shield heavy, sniper and boss, plus the
machines that fight for them (combat drone, sentry turret, bunker nest gun) and the heavy's riot shield.

Run from the repo root:
    python3 art/voxel/pipeline/enemies.py [names or prefixes...] [--fast]

Everyone is dressed from the armour's wardrobe (suits.py) on the shared
figure (figure.py), then gets a head and trophies of their own here. One
model per pose holds the whole body; the gun is its own layer (guns.py
vx_chr_gun_*), drawn at the hands by derelict.gd draw_enemy().

  vx_chr_<crew>_<pose>          the plain trooper (also station guards)
  vx_foe_<crew>_<look>_<pose>   look: b (second trooper), heavy, sniper, boss

LOOKS here and derelict.gd FOE_LOOKS list the same looks: keep them in step.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import kit_rough as KR  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402
from figure import X, Y, Z, put  # noqa: E402

M = V.M

WALKS = ("walk0", "walk0h", "walk1", "walk1h")
UNARMED = ("idle",) + WALKS + ("aim",)


def armed(hold):
    return ("idle",) + WALKS + (hold,) + tuple("%s_%s" % (hold, w) for w in WALKS)


# The wardrobe keys are suits.py SETS' own (cls, chest, wear, pads, legs,
# boots, palette); sash: its two cloths, or None. hold: the gun arms.
LOOKS = {
    # pirates: blood red, bone and brass over black
    "bandit": dict(cls=0, tier=1, main="war_red2", main2="wood_warm2", trim="brass", glow="lamp_red_dim", cloth="gunmetal2", coat="umbra_black",
                   chest="rig", wear=("tails", "cross"), pads=("plate", ""), legs="trousers", boots="cuff", sash=("war_red", "war_red2"), hold="rifle"),
    "bandit_b": dict(cls=1, tier=1, main="wood_warm2", main2="bark2", trim="ivory2", glow="lamp_red_dim", cloth="gunmetal2", coat="war_red2",
                     chest="ribs", wear=("belt2", "scarf"), pads=("fur", "spike"), legs="trousers", boots="cuff", sash=("war_red2", "red_dark"), hold="rifle"),
    "bandit_heavy": dict(cls=2, tier=2, main="war_red2", main2="gunmetal2", trim="ivory2", glow="lamp_amber", cloth="dark", coat="umbra_black",
                         chest="ribs", wear=("ring", "belt2"), pads=("spike", "spike"), legs="heavy", boots="cuff", sash=("umbra_black", "dark"), hold="aim"),
    "bandit_sniper": dict(cls=0, tier=2, main="gunmetal2", main2="dark", trim="war_red", glow="red_glow", cloth="umbra_black", coat="war_red2",
                          chest="rig", wear=("tails", "belt2", "half"), pads=("", "cap"), legs="trousers", boots="cuff", sash=("ivory2", "ivory"), hold="rifle"),
    "bandit_boss": dict(cls=1, tier=3, main="umbra_black", main2="war_red2", trim="gold", glow="red_glow", cloth="gunmetal2", coat="war_red2",
                        chest="plate", wear=("skull", "tails", "collar", "cape"), pads=("gold", "gold"), legs="plated", boots="cuff", sash=("gold", "gold2"), hold="rifle"),
    # scrap clans: rust, ochre and raw iron, lit green
    "rust": dict(cls=1, tier=1, main="rust2", main2="gunmetal", trim="ochre", glow="green_glow_dim", cloth="olive2", coat="olive",
                 chest="ribs", wear=("belt2",), pads=("spike", "cap"), legs="plated", boots="cuff", sash=("ochre2", "ochre2"), hold="rifle"),
    "rust_b": dict(cls=1, tier=1, main="olive", main2="olive2", trim="rust", glow="ember", cloth="gunmetal2", coat="rusty",
                   chest="slab", wear=("tank",), pads=("saw", ""), legs="plated", boots="tall", sash=("rust2", "rusty"), hold="rifle"),
    "rust_heavy": dict(cls=2, tier=2, main="gunmetal", main2="rusty", trim="rust", glow="ember", cloth="dark", coat="rust2",
                       chest="ribs", wear=("ring", "power"), pads=("saw", "saw"), legs="heavy", boots="tall", sash=("rust2", "rusty"), hold="aim"),
    "rust_sniper": dict(cls=0, tier=2, main="ochre2", main2="gunmetal2", trim="ochre", glow="green_glow", cloth="olive2", coat="olive2",
                        chest="rig", wear=("tails", "cross"), pads=("plate", ""), legs="trousers", boots="cuff", sash=("rust2", "rusty"), hold="rifle"),
    "rust_boss": dict(cls=2, tier=3, main="rust2", main2="gunmetal2", trim="hazard", glow="molten", cloth="dark", coat="olive2",
                      chest="slab", wear=("ring", "power", "belt2"), pads=("saw", "spike"), legs="heavy", boots="cuff", sash=("hazard", "ochre2"), hold="rifle"),
    # the Wreckers: tar black and hazard yellow, sea gear and salvage tools
    "wrecker": dict(cls=0, tier=1, main="umbra_black", main2="gunmetal2", trim="hazard", glow="neon_amber", cloth="gunmetal2", coat="dark",
                    chest="rig", wear=("belt2", "half"), pads=("spike", ""), legs="trousers", boots="cuff", sash=("hazard", "opt_yellow2"), hold="rifle"),
    "wrecker_b": dict(cls=1, tier=1, main="gunmetal2", main2="umbra_black", trim="hazard", glow="neon_amber", cloth="bark2", coat="dark",
                      chest="slab", wear=("cross",), pads=("cap", "plate"), legs="plated", boots="cuff", sash=None, hold="rifle"),
    "wrecker_heavy": dict(cls=2, tier=2, main="umbra_black", main2="opt_iron2", trim="hazard", glow="neon_amber", cloth="dark", coat="dark",
                          chest="slab", wear=("ring", "belt2"), pads=("plate", "spike"), legs="heavy", boots="tall", sash=None, hold="aim"),
    "wrecker_boss": dict(cls=2, tier=3, main="umbra_black", main2="gunmetal2", trim="brass", glow="neon_amber", cloth="gunmetal2", coat="hazard",
                         chest="ribs", wear=("ring", "power"), pads=("plate", "plate"), legs="heavy", boots="cuff", sash=("hazard", "opt_yellow2"), hold="rifle"),
    # Concord security: ivory and teal, clean plate
    "guard": dict(cls=1, tier=2, main="ivory", main2="steel2", trim="teal", glow="teal_glow_dim", cloth="gunmetal2", coat="teal2",
                  chest="plate", wear=("ring",), pads=("plate", "plate"), legs="plated", boots="tall", sash=("teal2", "teal2"), hold="rifle"),
    "guard_b": dict(cls=1, tier=2, main="steel2", main2="gunmetal", trim="teal", glow="teal_glow", cloth="dark", coat="teal2",
                    chest="slab", wear=("ring", "belt2"), pads=("plate", "cap"), legs="plated", boots="tall", sash=("ivory", "ivory2"), hold="rifle"),
    "guard_heavy": dict(cls=2, tier=2, main="ivory", main2="gunmetal", trim="teal", glow="teal_glow", cloth="dark", coat="teal2",
                        chest="slab", wear=("ring", "power"), pads=("plate", "plate"), legs="heavy", boots="tall", sash=("teal2", "teal2"), hold="aim"),
    "guard_sniper": dict(cls=0, tier=2, main="gunmetal", main2="gunmetal2", trim="teal", glow="teal_glow", cloth="dark", coat="corv_navy2",
                         chest="plate", wear=("half", "fins"), pads=("cap", "plate"), legs="plated", boots="tall", sash=("teal2", "teal2"), hold="rifle"),
    "guard_boss": dict(cls=1, tier=3, main="ivory", main2="ivory2", trim="gold", glow="teal_glow", cloth="corv_navy2", coat="teal2",
                       chest="plate", wear=("collar", "cape"), pads=("gold", "gold"), legs="plated", boots="cuff", sash=("teal", "teal2"), hold="rifle"),
    # the Vharr brood: wet red chitin, bone and eyes that glow
    "husk": dict(cls=1, tier=3, main="red2", main2="red_dark", trim="ivory2", glow="red_glow", cloth="umbra_black", coat="red_dark",
                 chest="shell", wear=(), pads=("spike", "spike"), legs="plated", boots="claw", sash=None, hold=""),
    "husk_b": dict(cls=1, tier=3, main="umbra_black", main2="red_dark", trim="red2", glow="red_glow", cloth="red_dark", coat="red2",
                   chest="shell", wear=("ichor",), pads=("spike", ""), legs="plated", boots="claw", sash=None, hold=""),
    "husk_heavy": dict(cls=2, tier=3, main="red_dark", main2="red2", trim="ivory2", glow="red_glow", cloth="umbra_black", coat="red_dark",
                       chest="shell", wear=("dome",), pads=("spike", "spike"), legs="heavy", boots="claw", sash=None, hold=""),
    "husk_boss": dict(cls=2, tier=3, main="red2", main2="umbra_black", trim="ivory", glow="red_glow", cloth="red_dark", coat="red_dark",
                      chest="shell", wear=("cape", "ichor"), pads=("spike", "spike"), legs="heavy", boots="claw", sash=None, hold=""),
}


# ------------------------------------------------------------------- heads


def _teeth(m, x, z, y0, y1, mat="ivory", back="dark"):
    m.box(x, y0, z, x + 1, y1, z + 2, back)
    for y in range(y0, y1, 2):
        m.box(x, y, z, x + 1, y + 1, z + 2, mat)


def _hood(m, mat, edge, deep=5):
    a, b = X, np.abs(Y)
    h = (a > -7) & (a < deep) & (b < 6) & (Z > 27) & (Z < 41) & ~((b > 5) & ((a < -6) | (a > deep - 1))) & ~((Z > 40) & ((b > 4) | (a < -5))) & ~((Z > 39) & (b > 5))
    h &= ~((a > -4) & (b < 4) & (Z < 38 + (a < 3)))
    put(m, h, mat)
    put(m, h & (a > deep - 1), edge)
    m.box(-8, -2, 28, -6, 2, 37, mat)
    put(m, (X > 3) & (X < 4) & (b < 4) & (Z > 28) & (Z < 38), "umbra_black")


def _horns(m, pts, mat, tip=None):
    """A pair of horns through pts [(x, y, z, r)], the last stretch in tip."""
    for sg in (1, -1):
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            S.seg(m, (a[0], a[1] * sg, a[2]), (b[0], b[1] * sg, b[2]), a[3], tip if tip and i == len(pts) - 2 else mat)


def head_bandit(m):
    # a skull cloth over the jaw, a knotted red bandana, one good eye
    S.shell(m, "fabric_oat2", jaw="umbra_black", top=38)
    m.box(-5, -5, 35, 5, 5, 38, "war_red2", only_solid=True)
    S.rbox(m, -5, -5, 36, 5, 5, 40, "war_red2")
    put(m, (Z > 36) & (Z < 37), "war_red", only_solid=True)
    m.box(-7, -1, 34, -5, 2, 37, "war_red2")
    m.box(-8, 0, 28, -6, 2, 35, "war_red")
    m.box(-7, -3, 30, -6, -1, 35, "war_red2")
    m.box(4, -4, 27, 6, 4, 32, "umbra_black")
    _teeth(m, 5, 28, -3, 4)
    m.box(5, -1, 31, 6, 1, 32, "dark")
    m.box(4, -3, 33, 5, -1, 35, "white")
    m.box(4, -2, 33, 5, -1, 35, "dark")
    m.box(4, 1, 32, 6, 4, 36, "dark")
    m.box(5, -5, 35, 6, 5, 36, "dark")
    m.box(5, -2, 37, 6, 2, 39, "ivory")
    m.box(5, -1, 37, 6, 0, 38, "dark")


def head_bandit_b(m):
    # a gas mask under a boar-tusked fur hood
    S.shell(m, "bark2", jaw="gunmetal2")
    put(m, (Z > 36) & (np.floor(X + Y * 2) % 3 == 0), "bark", only_solid=True)
    m.box(4, -4, 29, 6, 4, 36, "gunmetal2")
    S.sym(m, 5, 1, 32, 7, 4, 35, "brass")
    S.sym(m, 6, 1, 33, 7, 3, 34, "lamp_red")
    m.box(5, -2, 27, 8, 2, 31, "steel2")
    m.box(8, -1, 28, 9, 1, 30, "dark")
    S.sym(m, 4, 3, 27, 7, 5, 30, "gunmetal")
    _horns(m, [(2, 5, 36, 1.2), (4, 7.5, 38, 1.0), (6, 7.5, 42, 0.7)], "ivory2", "ivory")


def head_bandit_heavy(m):
    # an iron pot with a skull painted across the whole face
    S.shell(m, "gunmetal2")
    m.box(5, -5, 27, 7, 5, 38, "war_red2")
    m.box(6, -4, 31, 7, 4, 37, "ivory")
    m.box(6, -3, 28, 7, 3, 31, "ivory2")
    S.sym(m, 6, 1, 33, 7, 4, 35, "dark")
    S.sym(m, 6, 2, 33, 7, 3, 34, "lamp_amber")
    m.box(6, -1, 31, 7, 1, 32, "dark")
    for y in (-2, 0, 2):
        m.box(6, y, 28, 7, y + 1, 30, "dark")
    m.box(-5, -5, 37, 5, 5, 38, "ivory2", only_solid=True)
    _horns(m, [(0, 5, 35, 1.6), (0, 8.5, 37, 1.3), (1, 10, 41, 1.0), (2, 9, 44, 0.7)], "ivory2", "ivory")


def head_bandit_sniper(m):
    # a broad hat over a wrapped face, one long scope eye
    S.shell(m, "umbra_black", top=38)
    m.box(4, -4, 27, 6, 4, 32, "war_red2")
    m.box(-6, -5, 27, 5, 5, 29, "war_red2", only_empty=True)
    r = np.hypot(X, Y)
    put(m, (r < 9.2) & (Z > 37) & (Z < 38), "wood_warm2")
    put(m, (r < 9.2) & (r > 8.0) & (np.abs(Y) > 5) & (Z > 38) & (Z < 39.1), "wood_warm2")
    S.rbox(m, -4, -4, 38, 4, 4, 42, "wood_warm2")
    m.box(-4, -4, 38, 4, 4, 39, "war_red", only_solid=True)
    m.box(4, -4, 33, 6, 4, 35, "gunmetal2")
    m.box(5, 0, 32, 9, 4, 36, "steel2")
    m.box(9, 1, 33, 10, 3, 35, "red_glow")
    m.box(5, -3, 33, 6, -1, 34, "lamp_red_dim")
    if "plume" not in S.LEFT_OFF:
        m.box(-3, 4, 38, -2, 5, 46, "ivory")                       # a feather in the band
        m.box(-4, 4, 40, -3, 5, 45, "war_red")


def head_bandit_boss(m):
    # the captain: a bone mask, a braided beard, a great black tricorn
    S.shell(m, "umbra_black", jaw="ivory2")
    m.box(4, -4, 31, 6, 4, 38, "ivory")
    m.box(4, -3, 28, 6, 3, 31, "ivory2")
    S.sym(m, 5, 1, 33, 6, 4, 36, "dark")
    S.sym(m, 5, 2, 33, 6, 3, 34, "red_glow")
    m.box(5, -1, 31, 6, 1, 33, "dark")
    _teeth(m, 5, 28, -3, 3)
    for y in (-3, -1, 1):                                          # beard, ringed with gold
        m.box(5, y + (y > 0), 21 + abs(y), 7, y + 1 + (y > 0), 28, "bark2")
        m.box(5, y + (y > 0), 23, 7, y + 1 + (y > 0), 24, "gold")
    S.tricorn(m, "umbra_black", "gold", z=37, badge=False)
    F.put(m, (np.abs(Y) < 2) & (X > 5) & (X < 6) & (Z > 39) & (Z < 42), "ivory")
    S.sym(m, 5, 0, 40, 6, 1, 41, "red_glow_dim")
    if "plume" not in S.LEFT_OFF:
        S.seg(m, (-3, 5, 40), (-7, 7, 46), 1.1, "war_red")
        S.seg(m, (-7, 7, 46), (-10, 6, 43), 0.9, "war_red2")


def head_rust(m):
    # welded goggles, a grille jaw, a mohawk of nails
    S.shell(m, "rust2", jaw="gunmetal2")
    put(m, (Z > 36) & (Z < 37), "gunmetal", only_solid=True)
    m.box(4, -4, 31, 6, 4, 36, "gunmetal")
    S.sym(m, 5, 1, 31, 7, 4, 35, "ochre")
    S.sym(m, 6, 1, 32, 7, 3, 34, "green_glow")
    m.box(5, -3, 27, 7, 3, 31, "steel2")
    for y in (-2, 0, 2):
        m.box(6, y, 28, 7, y + 1, 30, "dark")
    for i, x in enumerate(range(-6, 5, 2)):
        m.box(x, -1, 36, x + 1, 1, 42 + (i in (1, 2, 3)) * 2 + (i == 2), "ochre" if i % 2 else "steel2")


def head_rust_b(m):
    # a drop-down welding plate, burnt round the slit
    S.shell(m, "olive2", jaw="gunmetal2")
    m.box(5, -5, 28, 7, 5, 39, "gunmetal")
    m.box(5, -5, 38, 7, 5, 39, "rust")
    m.box(6, -4, 32, 7, 4, 36, "rusty")
    m.box(6, -3, 33, 7, 3, 35, "molten")
    m.box(6, -1, 33, 7, 0, 35, "dark")
    m.box(6, -4, 29, 7, -2, 31, "hazard")
    S.sym(m, 0, 5, 32, 4, 7, 36, "rust")
    m.box(-4, -5, 37, -2, -3, 44, "gunmetal2")
    m.box(-4, -5, 43, -2, -3, 44, "ember")


def head_rust_heavy(m):
    # a boiler: a round furnace door with the fire showing, two stacks
    S.shell(m, "gunmetal")
    m.box(5, -5, 27, 7, 5, 38, "rusty")
    m.box(5, -5, 27, 7, 5, 28, "rust")
    m.box(6, -4, 29, 8, 4, 36, "gunmetal2")
    for z in (30, 32, 34):
        m.box(7, -3, z, 8, 3, z + 1, "molten" if z == 32 else "furnace")
    S.sym(m, 6, 4, 36, 7, 5, 37, "steel")
    S.sym(m, -4, 2, 37, -1, 5, 45, "rusty")
    S.sym(m, -4, 2, 44, -1, 5, 45, "dark")
    S.sym(m, -4, 2, 41, -1, 5, 42, "rust", only_solid=True)


def head_rust_sniper(m):
    # rag wraps round a lashed-on telescope, a whip aerial with a flag
    S.shell(m, "fabric_rust", jaw="olive2", top=38)
    put(m, (np.floor(Z + X * 0.4) % 3 == 0), "rusty", only_solid=True)
    m.box(4, -4, 32, 6, 4, 36, "gunmetal2")
    m.box(5, -4, 31, 10, 0, 36, "ochre2")
    m.box(8, -4, 31, 9, 0, 36, "steel2")
    m.box(10, -3, 32, 11, -1, 35, "green_glow")
    m.box(5, 1, 33, 6, 3, 34, "green_glow_dim")
    m.box(-5, 4, 32, -4, 5, 49, "steel2")
    m.box(-9, 4, 45, -5, 5, 48, "rust")


def head_rust_boss(m):
    # the warlord: an iron jaw trap, burning eyes, a crest of saw blades
    S.shell(m, "gunmetal2", jaw="rust2")
    m.box(4, -5, 32, 6, 5, 38, "rust2")
    S.sym(m, 5, 1, 33, 6, 4, 35, "molten")
    m.box(5, -5, 35, 7, 5, 37, "gunmetal")
    m.box(4, -5, 26, 8, 5, 31, "steel2")
    m.box(5, -4, 28, 8, 4, 30, "dark")
    for y in range(-4, 4, 2):
        m.box(7, y, 29, 8, y + 1, 31, "ivory")
        m.box(7, y + 1, 27, 8, y + 2, 29, "ivory")
    for cx, r in ((-4.0, 3.6), (0.5, 4.8)):                        # blades on edge
        d = np.hypot(X - cx, Z - 39.5)
        a = np.arctan2(Z - 39.5, X - cx)
        put(m, (np.abs(Y) < 1) & (d < r + 1.1 * (np.floor(a * 8 / math.pi) % 2)) & (Z > 37), "bare_metal")
        put(m, (np.abs(Y) < 1) & (d < r - 2.2) & (Z > 37), "hazard")
    _horns(m, [(-1, 5, 34, 1.5), (-1, 8.5, 34, 1.2), (3, 10, 37, 0.9), (6, 9, 39, 0.7)], "hazard", "steel2")


def head_wrecker(m):
    # a black bandana over a bone jaw, amber goggles, tails knotted behind
    S.shell(m, "umbra_black")
    S.rbox(m, -6, -5, 34, 5, 5, 40, "umbra_black")
    m.box(-5, -5, 37, 5, 5, 38, "hazard", only_solid=True)
    m.box(4, -5, 32, 7, 5, 36, "gunmetal2")
    S.sym(m, 5, 1, 33, 7.2, 4, 35, "neon_amber")
    m.box(4, -4, 27, 6, 4, 32, "ivory")
    for y in (-3, -1, 1):
        m.box(5, y, 28, 6.5, y + 1, 31, "dark")
    S.seg(m, (-5, 0, 34), (-10, 1, 31), 1.5, "gunmetal2")
    S.seg(m, (-5, 0, 34), (-9, -2, 28), 1.2, "umbra_black")


def head_wrecker_b(m):
    # an oilskin hood pulled over a two-can mask
    S.shell(m, "umbra_black")
    _hood(m, "gunmetal2", "hazard")
    m.box(4, -4, 28, 6, 4, 37, "gunmetal2")
    S.sym(m, 6, 1.5, 33.5, 7.2, 3.5, 35.5, "neon_amber")
    m.box(5, -2, 28, 8, 2, 31, "dark")
    S.sym(m, 5, 2, 28, 7, 4, 31, "steel2")


def head_wrecker_heavy(m):
    # a welder's box with striped cheeks and one slot
    S.shell(m, "opt_iron2")
    S.rbox(m, 0, -6, 27, 7, 6, 40, "gunmetal2")
    s = (X > 6) & (Z < 32) & (m.g[:] != 0)
    put(m, s & (np.floor((Y + Z) / 2.0) % 2 == 0), "hazard", only_solid=True)
    m.box(7, -5, 34, 8.5, 5, 37, "dark")
    m.box(7, -4, 35, 8.6, 4, 36, "neon_amber")
    S.sym(m, -4, 5, 36, 2, 7, 39, "hazard")


def head_wrecker_boss(m):
    # the skipper: a brass diving helmet, one lamp, a grille for a mouth
    S.shell(m, "opt_iron2")
    m.ellipsoid((0, 0, 33.5), (8, 7.5, 7.5), "brass")
    put(m, (Z > 26) & (Z < 28) & (np.hypot(X, Y) < 9), "gunmetal2")
    put(m, (np.abs(Y) < 1) & (np.hypot(X, Z - 33.5) < 8.8) & (Z > 35), "rusty")
    m.box(6, -4, 32, 9, 4, 37, "gunmetal2")
    m.box(8, -3, 33, 9.6, 3, 36, "neon_amber")
    m.box(6, -3, 28, 9, 3, 31, "gunmetal2")
    for y in (-2, 0, 2):
        m.box(8, y, 28, 9.4, y + 1, 31, "dark")
    S.sym(m, -2, 6, 31, 3, 9, 36, "hazard")
    m.box(1, 5, 39, 5, 9, 43, "gunmetal2")
    m.box(5, 6, 40, 6, 8, 42, "neon_amber")


def head_guard(m):
    # Concord line trooper: a clean shell, a wide lit visor, ear housings
    S.shell(m, "ivory", jaw="steel2")
    m.box(5, -4, 32, 6, 4, 36, "dark")
    m.box(4, -5, 32, 5, 5, 36, "dark", only_solid=True)
    m.box(5, -4, 34, 6, 4, 35, "teal_glow")
    m.box(5, -4, 36, 7, 4, 37, "teal")
    m.box(5, -2, 28, 6, 2, 31, "gunmetal2")
    m.box(-5, -1, 38, 4, 1, 40, "teal")
    S.sym(m, -2, 5, 31, 2, 6, 36, "steel2")
    S.sym(m, -1, 6, 33, 1, 7, 34, "teal_glow_dim")
    m.box(-3, 5, 36, -2, 6, 43, "steel2")


def head_guard_b(m):
    # breacher: a full T visor in dark steel, a filter either side
    S.shell(m, "steel2", jaw="gunmetal")
    m.box(5, -4, 28, 6, 4, 38, "steel2")
    m.box(5, -4, 33, 6, 4, 36, "dark")
    m.box(5, -1, 28, 6, 1, 36, "dark")
    S.sym(m, 5, 1, 34, 6, 4, 35, "teal_glow")
    m.box(5, -5, 36, 7, 5, 38, "ivory")
    S.sym(m, 4, 3, 27, 7, 5, 31, "gunmetal2")
    S.sym(m, 6, 3, 28, 7, 5, 30, "teal")
    m.box(-5, -5, 36, 5, 5, 37, "ivory", only_solid=True)
    S.sym(m, -3, 2, 38, 3, 3, 40, "teal")


def head_guard_heavy(m):
    # riot: a sealed bell of plate sunk in a collar, one slit
    S.shell(m, "ivory")
    m.box(5, -5, 27, 7, 5, 38, "ivory")
    m.box(6, -5, 33, 7, 5, 35, "dark")
    m.box(6, -4, 33, 7, 4, 34, "teal_glow")
    for z in (28, 30):
        m.box(6, -3, z, 7, 3, z + 1, "gunmetal2")
    m.box(5, -5, 37, 8, 5, 38, "teal")
    put(m, (np.abs(X) < 6) & (np.abs(Y) < 7) & ~((np.abs(X) < 5) & (np.abs(Y) < 6)) & (Z > 26) & (Z < 31) & (X < 5), "gunmetal")
    put(m, (np.abs(X) < 6) & (np.abs(Y) < 7) & ~((np.abs(X) < 5) & (np.abs(Y) < 6)) & (Z > 30) & (Z < 31) & (X < 5), "teal")
    m.box(-4, -2, 38, 3, 2, 41, "gunmetal")
    m.box(2, -1, 39, 4, 1, 40, "lamp_blue")


def head_guard_sniper(m):
    # a navy hood over a three-lens optic
    S.shell(m, "gunmetal2", top=38)
    _hood(m, "corv_navy2", "teal")
    m.box(3, -3, 28, 5, 3, 32, "gunmetal")
    m.box(4, -3, 33, 7, 1, 37, "gunmetal")
    m.box(7, -2, 34, 8, 0, 36, "teal_glow")
    m.box(4, 1, 35, 6, 3, 37, "steel2")
    m.box(6, 1, 35, 7, 2, 36, "teal_glow")
    m.box(4, 1, 32, 6, 3, 34, "steel2")
    m.box(6, 1, 33, 7, 2, 34, "teal_glow_dim")


def head_guard_boss(m):
    # the commander: a gold-browed helm and a tall teal crest
    S.shell(m, "ivory", jaw="ivory2")
    m.box(5, -4, 28, 6, 4, 37, "ivory")
    m.box(5, -4, 32, 6, 4, 35, "dark")
    m.box(5, -4, 33, 6, 4, 34, "teal_glow")
    m.box(5, -1, 28, 7, 1, 38, "gold")
    m.box(5, -5, 35, 7, 5, 37, "gold")
    S.sym(m, -2, 5, 32, 3, 6, 38, "gold")
    S.sym(m, -5, 5, 35, -1, 7, 42, "gold2")                         # wings swept back
    S.sym(m, -7, 5, 38, -4, 7, 45, "gold")
    r = np.hypot(X + 1, Z - 35)
    put(m, (np.abs(Y) < 1) & (r < 10) & (r > 4) & (Z > 37) & (X < 5), "teal")
    put(m, (np.abs(Y) < 1) & (r < 10) & (r > 8.8) & (Z > 37) & (X < 5), "teal2")
    m.box(-10, -1, 24, -7, 1, 37, "teal2")


def head_husk(m):
    # brood warrior: four eyes, tusked mandibles, swept horns
    S.shell(m, "red_dark", jaw="umbra_black")
    m.box(4, -4, 34, 6, 4, 38, "red2")
    m.box(5, -1, 31, 7, 1, 38, "red2")
    S.sym(m, 5, 1, 33, 6, 4, 35, "red_glow")
    S.sym(m, 5, 2, 36, 6, 3, 37, "red_glow")
    m.box(5, -3, 28, 6, 3, 31, "red_dark")
    _teeth(m, 5, 29, -2, 3, "ivory2")
    for sg in (1, -1):
        S.seg(m, (4, 4.5 * sg, 31), (8, 3.5 * sg, 28), 1.0, "ivory2")
        S.seg(m, (8, 3.5 * sg, 28), (9.5, 1.5 * sg, 26), 0.7, "ivory")
    _horns(m, [(0, 4.5, 37, 1.5), (-3, 8, 40, 1.2), (-7, 8.5, 43, 0.9), (-10, 7, 46, 0.7)], "ivory2", "ivory")
    for x, z in ((-5, 41), (-2, 42), (1, 41)):
        m.box(x, -1, 37, x + 1, 1, z, "red2")


def head_husk_b(m):
    # stalker: a long smooth skull swept back, no eyes, a split grin
    m.ellipsoid((-3.0, 0.0, 35.0), (9.5, 4.6, 5.0), "umbra_black")
    m.ellipsoid((-6.0, 0.0, 37.5), (7.0, 3.4, 4.0), "red_dark")
    S.shell(m, "umbra_black", jaw="red_dark", top=37)
    m.ellipsoid((-6.0, 0.0, 38.0), (6.5, 2.0, 4.4), "red2")
    m.box(4, -4, 28, 6, 4, 33, "red_dark")
    _teeth(m, 5, 30, -4, 4)
    _teeth(m, 5, 27, -3, 3, "ivory2")
    m.box(5, -4, 29, 6, 4, 30, "red_glow")
    S.sym(m, 1, 4, 32, 5, 5, 33, "red_glow")
    S.sym(m, -3, 4, 33, 0, 5, 34, "red_glow_dim")


def head_husk_heavy(m):
    # carapace: the head tucked under a bone ram with a spiked brow
    S.shell(m, "umbra_black", jaw="red_dark")
    m.ellipsoid((1.0, 0.0, 37.0), (7.5, 7.0, 4.6), "red2")
    m.box(5, -5, 34, 8, 5, 37, "ivory2")
    S.sym(m, 5, 1, 32, 7, 4, 34, "red_glow")
    m.box(5, -3, 27, 7, 3, 31, "red_dark")
    _teeth(m, 6, 28, -3, 3)
    _horns(m, [(5, 3, 37, 1.6), (10, 4, 39, 1.2), (13, 4, 43, 0.8)], "ivory2", "ivory")
    m.box(4, -1, 38, 7, 1, 45, "ivory2")
    m.box(5, -1, 44, 7, 1, 48, "ivory")


def head_husk_boss(m):
    # broodlord: a great antler crown over a bone face with six eyes
    S.shell(m, "red2", jaw="umbra_black")
    m.box(4, -4, 31, 6, 4, 39, "ivory")
    m.box(5, -4, 32, 6, 4, 38, "ivory2")
    S.sym(m, 5, 1, 33, 6, 4, 35, "dark")
    S.sym(m, 5, 2, 33, 6, 4, 34, "red_glow")
    S.sym(m, 5, 1, 36, 6, 2, 37, "red_glow")
    S.sym(m, 5, 3, 36, 6, 4, 37, "red_glow")
    m.box(5, -3, 27, 7, 3, 31, "red_dark")
    _teeth(m, 6, 28, -3, 4)
    for sg in (1, -1):
        S.seg(m, (4, 4.5 * sg, 32), (9, 4.5 * sg, 28), 1.2, "ivory2")
        S.seg(m, (9, 4.5 * sg, 28), (11, 1.5 * sg, 25), 0.8, "ivory")
    _horns(m, [(0, 4, 37, 1.8), (-1, 9, 39, 1.5), (0, 12.5, 43, 1.2), (2, 12, 50, 0.8)], "ivory2", "ivory")
    _horns(m, [(-1, 9, 40, 1.0), (4, 9, 43, 0.9), (7, 8, 47, 0.7)], "ivory2", "ivory")
    _horns(m, [(-4, 3, 38, 1.4), (-8, 4, 43, 1.1), (-11, 5, 49, 0.7)], "ivory2", "ivory")


# ---------------------------------------------------------------- trophies


def _shoulder_extra(m, f, d):
    """Pads the armour doesn't have: a saw blade, a fur mantle."""
    for side, kind in zip((1, -1), d["pads"]):
        y = Y * side
        big = d["cls"] == 2
        if kind == "saw":
            r, a = np.hypot(X, Z - 26), np.arctan2(Z - 26, X)
            put(m, (np.abs(X) < 4) & (y > 5) & (y < 10) & (Z > 22) & (Z < 28 + big), d["main"])
            rad = 4.6 + big + 1.2 * (np.floor(a * 8 / math.pi) % 2)
            put(m, (r < rad) & (y > 9) & (y < 11), "bare_metal")
            put(m, (r < 2) & (y > 10) & (y < 12), d["trim"])
        elif kind == "fur":
            s = (np.abs(X) < 5) & (y > 3) & (y < 11) & (Z > 22 + (np.floor(X + y) % 2)) & (Z < 29 - (y > 9))
            put(m, s, "bark2")
            put(m, s & (np.floor(X * 2 + y + Z * 2) % 3 == 0), "fabric_oat2")


def _claws(m, f, long=5.0, mat="ivory2"):
    """Three bone talons past each hand and a blade along the forearm."""
    for l in f.arms:
        def mid(q0, q1):
            s = l.band(q0, q1, corner=False)
            return np.array([X[s].mean(), Y[s].mean(), Z[s].mean()])
        hand, wrist, elbow = mid(9.9, 11.2), mid(13, 15), mid(17, 19)
        way = (hand - wrist) / max(np.linalg.norm(hand - wrist), 1e-6)
        side = np.array([0.0, 1.0, 0.0])
        up = np.cross(way, side)
        for k in (-1.0, 0.0, 1.0):                                  # splayed, a gap between each
            a = hand + side * k * 1.6
            b = a + way * long + side * k * 1.4 + up * (1.0 if k else -1.0)
            S.seg(m, a, b, 0.56, mat)
        out = -way * 6 + np.array([-3.0, 0, 0]) if not l.up else np.array([-3.0, 0, 4.0])
        S.seg(m, elbow, elbow + out * 0.8, 0.9, mat)


def _wear_extra(m, d):
    if "ichor" in d["wear"]:                                       # glowing sacs down the back and flanks
        for (x, y, z, r) in ((-6, 3, 24, 2.2), (-7, -2, 22, 2.6), (-6, 2, 18, 1.8)):
            m.ellipsoid((x, y, z), (r, r, r), "red_glow_dim")
            m.ellipsoid((x - 1.2, y, z), (r * 0.6, r * 0.6, r * 0.6), "red_glow")
    if "dome" in d["wear"]:                                        # a humped shell with a ridge of spikes
        m.ellipsoid((-6.0, 0.0, 24.0), (6.0, 9.0, 9.0), "red_dark")
        s = (((X + 6) / 6.0) ** 2 + (Y / 9.0) ** 2 + ((Z - 24) / 9.0) ** 2 < 1) & (X < -4)
        put(m, s & (np.floor(Z - np.abs(Y) * 0.5) % 4 == 0), "red2")
        for z, y in ((31, 0), (27, 4), (27, -4), (22, 0), (21, 6), (21, -6)):
            S.seg(m, (-10, y, z), (-14, y * 1.3, z + 3), 1.0, "ivory2")


def _trophies(m, name, f):
    """The marks of rank: skulls, chains, plates of honour."""
    if name in ("bandit_heavy", "rust_boss"):                      # a belt of skulls
        for y in (-5, 0, 5):
            m.box(5, y - 1, 11, 7, y + 2, 14, "ivory")
            m.box(6, y - 1, 12, 7, y, 13, "dark")
            m.box(6, y + 1, 12, 7, y + 2, 13, "dark")
    if name == "rust_heavy":                                       # chains across the furnace plate
        s = (X > 5) & (X < 7) & (np.abs(np.abs(Y) - (Z - 17) * 0.6) < 0.9) & (Z > 17) & (Z < 26)
        put(m, s & (np.floor(Z) % 2 == 0), "bare_metal")
        put(m, s & (np.floor(Z) % 2 == 1), "steel2")
    if name == "guard_boss":                                       # medals and a gold aiguillette
        for i, c in enumerate(("gold", "lamp_red_dim", "gold")):
            m.box(5, 2 + i, 23, 6, 3 + i, 25, c)
        S.seg(m, (5.5, -5, 26), (5.5, 0, 21), 0.7, "gold")
    if name == "guard_heavy":
        m.box(6, -2, 20, 8, 2, 23, "gunmetal2")
        m.box(8, -1, 21, 9, 1, 22, "teal_glow")


def enemy(name, pose):
    """One look in one pose: legs, torso, arms and head in one model."""
    d = dict(LOOKS[name])
    S.LOOSE[name] = d
    try:
        ap, _, lp = pose.partition("_") if pose.startswith(("rifle", "aim")) else (pose, "", pose)
        lp = lp or "idle"
        m = S.legs(name, lp)
        for part in (S.torso(name), S.arms(name, ap)):
            sel = (part.g != 0) & (part.g != S.MASK)
            m.g[sel] = part.g[sel]
    finally:
        del S.LOOSE[name]
    fa = F.figure(ap)
    if d["sash"]:
        S.sash(m, F.figure("idle"), mat=d["sash"][0], mat2=d["sash"][1])
    for slot in ("orange", "orange2"):                              # the player's paint slots
        m.g[m.g == M[slot]] = M[d["trim"]]
    if not d["hold"]:                                              # no leather or buckles on the brood
        m.g[m.g == M["wood_warm2"]] = M[d["main2"]]
        m.g[m.g == M["gold"]] = M[d["glow"]]
    _shoulder_extra(m, fa, d)
    _wear_extra(m, d)
    _trophies(m, name, fa)
    globals()["head_" + name](m)
    if not d["hold"]:
        _claws(m, fa, 6.5 if name in ("husk_boss", "husk_b") else 5.0)
    return m


# ---------------------------------------------------------------- machines


def _fine(sx, sy, sz):
    m = V.Model(sx, sy, sz)
    m.extra["fine"] = 0.5
    return m


def _done(m, seed):
    return KR.finish(m, seed=seed, dapple=0.05, light=0.5, livery=0.0, shade=0.25, keep=S.CLEAN, bump=0.0)


EAGLE = ("...##...", "#..##..#", "##.##.##", "########", ".######.", "..####..", "...##...")

# crew: plate, its strips, rim, slit light, kick plate stripes, mark, rows
SHIELDS = {
    "bandit": ("gunmetal", "steel2", "bare_metal", "lamp_red", ("hazard", "hazard_k"), "ivory", F.SKULL),
    "rust": ("rust2", "rusty", "steel2", "molten", ("ochre", "gunmetal2"), None, ()),
    "wrecker": ("umbra_black", "gunmetal2", "steel2", "neon_amber", ("hazard", "hazard_k"), "hazard", F.SKULL),
    "guard": ("ivory", "ivory2", "teal", "teal_glow", ("teal2", "gunmetal2"), "teal", EAGLE),
}


def build_riot_shield(crew):
    """The heavy's shield, face to +x: a curved slab with a lit slit, a
    striped kick plate and the crew's mark (the scrap clans' is a patchwork
    with a saw blade bolted on)."""
    plate, strip, rim, slit, kick, mark, rows = SHIELDS[crew]
    m = _fine(12, 30, 38)
    x, y, z = np.broadcast_arrays(*m._grid())
    bow = 3.0 - (np.abs(y) / 13.0) ** 2 * 4.0
    slab = (x < bow) & (x > bow - 2.2) & (np.abs(y) < 12) & (z > 2) & (z < 35) & ~((np.abs(y) > 10) & ((z > 33) | (z < 4)))
    m.fill(slab, plate)
    front = slab & (x > bow - 1.1)
    edge = (np.abs(y) > 10.6) | (z > 33.4) | (z < 3.6)
    m.fill(front & edge, rim)
    m.fill(front & (np.abs(np.abs(y) - 7.5) < 0.6) & (z > 11) & (z < 26), strip)
    m.fill(front & (z > 28) & (z < 31) & (np.abs(y) < 7), "dark")
    m.fill(front & (z > 29) & (z < 30) & (np.abs(y) < 6), slit)
    m.fill(front & ~edge & (z < 10), kick[1])
    m.fill(front & ~edge & (z < 10) & (np.floor((y + z) / 3.0) % 2 == 0), kick[0])
    m.fill(front & (z > 10) & (z < 11), rim)
    for r, row in enumerate(rows):
        for c, ch in enumerate(row):
            if ch != ".":
                m.fill(front & (np.abs(y - (c - 3.5)) < 0.6) & (np.abs(z - (23.5 - r)) < 0.6), mark if ch == "#" else "dark")
    if crew == "rust":
        m.fill(front & ~edge & (y > 1) & (z > 18) & (z < 27), "olive2")          # patches
        m.fill(front & ~edge & (y < -3) & (z > 11) & (z < 17), "gunmetal")
        d, a = np.hypot(y, z - 19), np.arctan2(z - 19, y)
        m.fill((x > bow - 1) & (x < bow + 0.9) & (d < 5.4 + 1.2 * (np.floor(a * 8 / math.pi) % 2)), "bare_metal")
        m.fill((x > bow - 1) & (x < bow + 1.9) & (d < 1.8), "hazard")
    for yy, zz in ((-9.5, 25), (9.5, 25), (-9.5, 12.5), (9.5, 12.5)):
        m.fill((x > bow - 1) & (x < bow + 0.9) & (np.abs(y - yy) < 0.9) & (np.abs(z - zz) < 0.9), "brass")
    m.box(-3, -3, 17, -1, 3, 19, "gunmetal2")                      # grip and arm strap
    m.box(-3, -3, 23, -1, 3, 24, "wood_warm2")
    return _done(m, 71)


def build_drone():
    """The combat drone, nose to +x: an armoured skull of a hull between four
    ducted rotors, one red eye, a chin gun and a tail fin. Hovers."""
    m = _fine(34, 34, 20)
    x, y, z = np.broadcast_arrays(*m._grid())
    for sx in (1, -1):
        for sy in (1, -1):
            cx, cy = 8.5 * sx, 9.0 * sy
            S.seg(m, (2 * sx, 3 * sy, 9), (cx, cy, 9), 1.3, "steel2")
            r = np.hypot(x - cx, y - cy)
            m.fill((r < 6.4) & (r > 5.0) & (z > 7) & (z < 11), "war_red2")
            m.fill((r < 6.4) & (r > 5.0) & (z > 10) & (z < 11), "ivory2" if sx > 0 else "gunmetal")
            a = np.arctan2(y - cy, x - cx) + 0.4 * sx * sy
            m.fill((r < 5.0) & (np.abs(np.sin(a * 1.5)) < 0.32) & (z > 8) & (z < 9), "steel")
            m.fill((r < 1.3) & (z > 7) & (z < 11), "gunmetal2")
            m.fill((r < 0.9) & (z > 11) & (z < 12), "lamp_red")
    m.ellipsoid((0.0, 0.0, 9.5), (8.0, 5.0, 4.8), "gunmetal")
    m.ellipsoid((1.0, 0.0, 11.0), (6.5, 4.0, 4.6), "war_red2")
    m.box(-6, -1, 13, 5, 1, 16, "gunmetal2")
    m.box(-9, -1, 10, -5, 1, 18, "war_red2")                       # tail fin
    m.box(-9, -1, 17, -5, 1, 18, "ivory2")
    m.box(5, -4, 7, 8, 4, 12, "ivory")                             # a bone face
    m.box(7, -3, 9, 9, 3, 12, "dark")
    m.ellipsoid((8.0, 0.0, 10.5), (1.8, 1.8, 1.8), "red_glow")
    for yy in (-3, -1, 1):
        m.box(7, yy, 6, 8, yy + 1, 8, "ivory")
    m.box(2, -2, 2, 7, 2, 5, "gunmetal2")                          # chin gun
    for yy in (-2, 1):
        m.box(7, yy, 3, 14, yy + 1, 4, "bare_metal")
        m.box(12, yy, 3, 14, yy + 1, 4, "dark")
    m.box(-3, -2, 3, 1, 2, 5, "red_glow_dim")
    m.extra["hover"] = True
    return _done(m, 72)


def build_turret_base():
    """Sentry pedestal: a hexagonal armoured foot on three splayed claws, a
    ribbed column, a hazard ring and power cables."""
    m = _fine(28, 28, 20)
    x, y, z = np.broadcast_arrays(*m._grid())
    r, a = np.hypot(x, y), np.arctan2(y, x)
    for k in range(3):                                             # claws
        t = math.pi * (0.5 + 2 * k / 3.0)
        S.seg(m, (4 * math.cos(t), 4 * math.sin(t), 4), (11 * math.cos(t), 11 * math.sin(t), 2), 2.0, "gunmetal")
        S.seg(m, (11 * math.cos(t), 11 * math.sin(t), 3), (12 * math.cos(t), 12 * math.sin(t), 0), 1.4, "bare_metal")
    m.fill((r < 9.5) & (z < 3), "gunmetal2")
    m.fill((r < 9.5) & (r > 7) & (z > 2) & (z < 4), "hazard_k")
    m.fill((r < 9.5) & (r > 7) & (z > 2) & (z < 4) & (np.floor((a + math.pi) * 8 / math.pi) % 2 == 0), "hazard")
    m.fill((r < 6.5) & (z > 3) & (z < 11), "steel2")
    m.fill((r < 6.5) & (r > 5.4) & (z > 4) & (z < 10) & (np.floor((a + math.pi) * 8 / math.pi) % 2 == 0), "gunmetal")
    m.fill((r < 7) & (z > 10) & (z < 13), "war_red2")
    m.fill((r < 7) & (z > 12) & (z < 13), "ivory2")
    m.fill((r < 5) & (z > 12) & (z < 19), "gunmetal2")
    m.fill((r < 5) & (r > 4) & (z > 14) & (z < 16), "lamp_red_dim")
    S.seg(m, (-5, 3, 14), (-9, 4, 3), 0.9, "dark")
    S.seg(m, (-5, -2, 14), (-9, -3, 3), 0.9, "rust")
    return _done(m, 73)


def build_turret_head(lit=True):
    """The sentry's gun head, facing +x: an armoured skull of a housing with
    cheek plates and one big eye, twin finned barrels under it, ammo drums at
    the sides. Asleep, the eye is dark and the guns droop."""
    m = _fine(42, 28, 18)
    S.rbox(m, -10, -7, 2, 8, 7, 12, "gunmetal")
    S.rbox(m, -9, -6, 10, 6, 6, 15, "war_red2")
    m.box(-9, -1, 14, 5, 1, 16, "ivory2")                          # a stripe over the crown
    S.sym(m, -4, 6, 3, 9, 9, 13, "war_red2")                       # cheek plates
    S.sym(m, -4, 6, 3, 9, 9, 4, "ivory2")
    S.sym(m, 5, 8, 5, 8, 9, 11, "ivory2")
    S.sym(m, -9, 7, 4, -5, 11, 11, "olive2")                       # drums
    S.sym(m, -9, 10, 6, -5, 11, 9, "brass")
    m.box(-12, -4, 4, -10, 4, 11, "gunmetal2")                     # a vent at the back
    for z in (5, 7, 9):
        m.box(-13, -3, z, -12, 3, z + 1, "dark")
    m.box(7, -5, 7, 9, 5, 14, "ivory")                             # the bone face
    m.box(8, -4, 8, 10, 4, 13, "dark")
    if lit:
        m.ellipsoid((9.0, 0.0, 10.5), (2.0, 2.4, 2.2), "red_glow")
        S.sym(m, 9, 3, 11, 10, 4, 12, "lamp_red")
    else:
        m.ellipsoid((9.0, 0.0, 10.5), (2.0, 2.4, 2.2), "gunmetal2")
    for y in (-4, 1):
        z = 3 if lit else 1
        m.box(7, y, z, 15, y + 3, z + 3, "gunmetal2")
        for x in range(8, 15, 2):
            m.box(x, y, z, x + 1, y + 3, z + 4, "steel2")
        m.box(15, y + 1, z + 1, 19, y + 2, z + 2, "bare_metal")
        m.box(18, y, z, 20, y + 3, z + 3, "dark")
    S.seg(m, (-7, -4, 14), (-10, -4, 17.5), 0.6, "steel2")
    return _done(m, 74)


def build_nest_gun(dead=False):
    """The bunker nest's heavy gun, facing +x: a rotary cannon behind a
    skull-daubed shield, a belt feeding from its drum. dead: burnt out, the
    barrels bent, the shield torn half away."""
    m = _fine(54, 34, 24)
    x, y, z = np.broadcast_arrays(*m._grid())
    body, body2 = ("soot", "soot") if dead else ("gunmetal", "gunmetal2")
    S.rbox(m, -11, -4, 0, 8, 4, 9, body)
    m.box(-10, -3, 8, 6, 3, 11, body2 if dead else "war_red2")
    m.box(-6, -1, 11, 2, 1, 13, body2)                             # top sight
    S.sym(m, -16, 2, 3, -11, 4, 5, "gunmetal2")                    # grips
    S.sym(m, -17, 2, 2, -15, 4, 9, "wood_warm2" if not dead else "soot")
    r = np.hypot(x + 1, z - 5)
    m.fill((r < 5.2) & (y > 5) & (y < 13), "olive2" if not dead else "soot")
    m.fill((r < 5.2) & ((np.abs(y - 6) < 0.6) | (np.abs(y - 12) < 0.6)), "brass" if not dead else "rusty")
    S.seg(m, (0, 6, 10), (2, 2, 11), 1.0, "brass" if not dead else "soot")
    if dead:
        S.seg(m, (8, 0, 4), (18, 1, 3), 1.6, "soot")
        S.seg(m, (18, 1, 3), (25, 4, 0.5), 1.2, "heat_blue")
    else:
        for k in range(6):                                         # six barrels in two clamps
            a = k * math.pi / 3
            S.seg(m, (8, 2.0 * math.cos(a), 5 + 2.0 * math.sin(a)), (25, 2.0 * math.cos(a), 5 + 2.0 * math.sin(a)), 0.75, "bare_metal" if k % 2 else "steel2")
        rr = np.hypot(y, z - 5)
        for x0, x1 in ((12, 14), (21, 23)):
            m.fill((rr < 3.6) & (x > x0) & (x < x1), "gunmetal2")
        m.fill((rr < 3.6) & (rr > 2.4) & (x > 21) & (x < 22), "lamp_red_dim")
    # the shield: three plates, the wings raked back
    bow = 11.0 - np.maximum(np.abs(y) - 6.0, 0) * 0.45
    sh = (x < bow) & (x > bow - 2) & (np.abs(y) < 15) & (z < 18 - (np.abs(y) > 13)) & ~((np.abs(y) < 4) & (z > 1) & (z < 9))
    if dead:
        sh &= (y < 1) & (z < 15 + y * 0.6 + (np.floor(y) % 3))
    m.fill(sh, "soot" if dead else "olive2")
    f = sh & (x > bow - 1)
    if dead:
        m.fill(f & (np.floor(y * 0.7 + z) % 5 == 0), "rusty")
    else:
        m.fill(f & ((z > 15.4) | (np.abs(y) > 13.4)), "bare_metal")
        m.fill(f & (z < 3), "hazard_k")
        m.fill(f & (z < 3) & (np.floor((y + z) / 3.0) % 2 == 0), "hazard")
        for r_, row in enumerate(F.SKULL):
            for c, ch in enumerate(row):
                if ch != "." and r_ < 6:
                    m.fill(f & (np.abs(y - (c - 3.5)) < 0.6) & (np.abs(z - (15.5 - r_)) < 0.6), "ivory" if ch == "#" else "dark")
    return _done(m, 75)


def _all():
    out = {}
    for name, d in LOOKS.items():
        base = "vx_foe_" + name if "_" in name else "vx_chr_" + name
        for p in armed(d["hold"]) if d["hold"] else UNARMED:
            out["%s_%s" % (base, p)] = (lambda n=name, q=p: enemy(n, q))
    for c in SHIELDS:
        out["vx_foot_shield_" + c] = (lambda k=c: build_riot_shield(k))
    out["vx_foot_drone"] = build_drone
    out["vx_ds_turret_base"] = build_turret_base
    out["vx_ds_turret_head"] = build_turret_head
    out["vx_ds_turret_off"] = lambda: build_turret_head(False)
    out["vx_bk_gun"] = build_nest_gun
    out["vx_bk_gun_dead"] = lambda: build_nest_gun(True)
    return out


MODELS = _all()


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in MODELS:
        if want and not any(n.startswith(w) for w in want):
            continue
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
