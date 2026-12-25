"""Galaxy at Large: THE CAST, the named people of the stories. Each has one
look of their own, so you know them at a glance on a deck, on the radio and on
a card. Run from the repo root:

    python3 art/voxel/pipeline/cast.py [names or prefixes...]

They are people of folk.py with clothes and a head nobody else wears, so
godot/src/onfoot/folk.gd draws them like anyone: job "c_<key>", head
"c_<key>". The models:
  vx_folk_c_<key>_<legs>, vx_folk_c_<key>_a_<arms>, vx_folk_head_c_<key>
The Oruun of the story are drawn on oruun_people.py (a role and a head named
after them), and Sketh on vharr_foot.py's officer.

A look has to work from above and small, so everyone gets three things nobody
else has: a colour (two at most), a shape round the head or shoulders, and one
object that says what they do. Skin is the head's live colour (cast.gd WHO
says which); everything else is in their own colours.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import actions as A  # noqa: E402
import faces as P  # noqa: E402
import figure as F  # noqa: E402
import folk as K  # noqa: E402
import heads as H  # noqa: E402
import oruun_people as O  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402
from figure import X, Y, Z, put  # noqa: E402

M = V.M
AY = np.abs(Y)
STAND = ("idle",)
WALK = ("walk0", "walk0h", "walk1", "walk1h")
LAST = ("kneel",)
# who you fight or walk with on foot (cast.gd): they walk, shoot, give up and fall
MOVERS = ("roake", "corran", "halloran", "fenn", "marr", "shaw", "teague", "sorrel", "brack", "voll", "quayle", "pip")
ARMS = ("idle", "talk0", "talk1", "fold", "hips")
seg, rbox = S.seg, S.rbox


def tube(m, x, y, r, z0, z1, mat, cap=None):
    q = np.hypot(X - x, Y - y) < r
    put(m, q & (Z > z0) & (Z < z1), mat)
    if cap:
        put(m, q & (Z > z1 - 1.1) & (Z < z1), cap)


def coat(m, f, main, shade, edge, half=1.4, shirt="ivory", hem=4):
    """A long coat, open down the front."""
    put(m, f.torso(14, 27, g=1), main)
    S.tails(m, main, edge, z0=hem)
    K._open(m, f, half, shirt)
    put(m, f.torso(14, 27, g=1, x0=4) & (AY > half) & (AY < half + 1), edge)
    put(m, f.torso(14, 27, g=1, x1=-4) & (AY < 0.6), shade)


def mantle(m, mat, edge, z0=5, wide=8.0, back=0.0):
    """A full cape hung square across the back, folds in its shade."""
    fl = np.clip((27 - Z) / 22.0, 0, 1)
    x = -6.2 - back - 2.4 * fl
    fold = (np.floor(Y + 40) % 4 == 0) * (Z < 20)
    s = (X < x + fold) & (X > x - 1.6 + fold) & (AY < wide - 1 + 1.6 * fl) & (Z > z0) & (Z < 27.6)
    put(m, s, mat)
    put(m, s & (Z < z0 + 1.1), edge)
    put(m, s & (AY > wide - 2 + 1.6 * fl), edge)
    put(m, (X > -7) & (X < 1) & (AY > 3.6) & (AY < wide - 1) & (Z > 26) & (Z < 28), mat, only_empty=True)


# ------------------------------------------------------ what each one wears


def talbot(m, f):
    """Listens for a living: a dish and mast on the back, a tape recorder on the chest."""
    coat(m, f, "fabric_oat", "fabric_oat2", "teal", shirt="teal2", hem=4)
    S.belt(m, f, mat="wood_warm2", buckle="brass", g=2)
    rbox(m, 5, -4, 17, 7.4, 4, 23, "gunmetal2")                     # the recorder: two reels and a lit dial
    for y in (-2, 2):
        r = np.hypot(Y - y, Z - 20.6)
        put(m, (X > 7) & (X < 8.2) & (r < 1.8), "brass")
        put(m, (X > 7) & (X < 8.4) & (r < 0.8), "dark")
    m.box(7, -3, 17, 8, 3, 18, "lamp_amber")
    put(m, f.torso(22, 28, g=2, gy=1) & (np.abs(AY - 3.6) < 0.6), "wood_warm2")
    rbox(m, -10, -4, 14, -5.4, 4, 25, "teal2")                      # the set on the back
    m.box(-10.6, -3, 16, -10, 3, 18, "gunmetal2")
    m.box(-10.8, -2, 20, -10, 2, 22, "lamp_green")
    tube(m, -7.5, 3.2, 1.0, 24, 40, "brass")
    d = np.array((0.55, -0.15, 0.82))                               # a dish, tipped up at the sky
    at = (X + 7) * d[0] + (Y - 3.2) * d[1] + (Z - 40) * d[2]
    off = np.sqrt(np.maximum((X + 7) ** 2 + (Y - 3.2) ** 2 + (Z - 40) ** 2 - at ** 2, 0))
    bowl = (off < 7.6) & (np.abs(at - off ** 2 * 0.075) < 0.95)
    put(m, bowl, "ivory")
    put(m, bowl & (off > 6.3), "teal")
    put(m, (off < 0.8) & (at > 0) & (at < 6), "brass")
    put(m, (off < 1.5) & (at > 5) & (at < 7), "lamp_red")
    S.collar(m, "teal", "teal2", z1=30)


def holt(m, f):
    """The Concord's fleet admiral: white, navy and more gold than anyone."""
    put(m, f.torso(14, 27, g=1), "white")
    S.tails(m, "white", "gold", z0=6, split=2.0)
    put(m, f.torso(14, 27, g=1, x0=4, y0=-1, y1=1), "corv_navy")
    for z in (18, 20.5, 23):
        S.sym(m, 5, 1, int(z), 6, 3, int(z) + 1, "gold")
    put(m, f.torso(14, 16, g=2), "corv_navy")
    m.box(5, -1, 14, 7, 1, 16, "gold")
    m.box(5, 3, 21, 6.4, 6, 24, "corv_navy")                        # ribbons
    for y, c in ((3, "gold"), (4, "blue"), (5, "war_red")):
        m.box(6, y, 22, 7, y + 1, 24, c)
    seg(m, (5.6, -6, 25), (6.2, -2, 20.5), 0.7, "gold")             # an aiguillette
    seg(m, (5.6, -5, 26), (6.4, -1, 22), 0.6, "gold")
    mantle(m, "corv_navy", "gold", z0=3, wide=9)
    S.collar(m, "corv_navy", "gold", z1=30)


def haldane(m, f):
    """Warmaster: a wall of a woman in war red, a pelt round her neck, two horns."""
    put(m, f.torso(14, 27, g=2), "war_red2")
    put(m, f.torso(20, 26, g=3, x0=2, y0=-5, y1=5), "war_red")
    put(m, f.torso(20, 21, g=3, x0=2, y0=-5, y1=5), "brass")
    F.emblem(m, 21, mat="ivory")
    S.belt(m, f, mat="bark2", buckle="brass", g=3)
    for y in (-4.6, 0, 4.6):                                        # hanging plates
        q = (X > 3) & (X < 6.6) & (np.abs(Y - y) < 2) & (Z > 7) & (Z < 14)
        put(m, q, "war_red2")
        put(m, q & (Z < 8.1), "brass")
    fl = np.clip((27 - Z) / 22.0, 0, 1)                             # a whole hide down the back, ragged at the hem
    s = (X < -5.6 - 2.4 * fl) & (X > -7.8 - 2.4 * fl) & (AY < 7.6 + fl) & (Z > 4 + (np.floor(Y / 2) % 2) * 1.6) & (Z < 28)
    lock = np.floor((Y + 40) / 2 + np.floor(Z / 4)) % 3
    put(m, s, "wood_warm")
    put(m, s & (lock == 1), "wood_warm2")
    r = ((np.abs(X + 0.5) / 7.2) ** 3 + (AY / 9.4) ** 3 < 1) & (Z > 25 + (np.floor((X + Y) / 2) % 2)) & (Z < 30) & ((np.abs(X + 0.5) / 4.2) ** 3 + (AY / 4.6) ** 3 > 1)
    put(m, r, "wood_warm")
    put(m, r & (np.floor((X + Y + 40) / 2) % 3 == 1), "fabric_oat2")


def haldane_arm(m, f):
    """Two war horns, one off each shoulder."""
    dz = -float(f.drop)
    for sg in (1, -1):
        S.horn(m, sg, ((0, 8, 27 + dz), (0, 12, 29 + dz), (0.6, 14.4, 33.4 + dz), (1.6, 14, 38.4 + dz), (2.6, 12.4, 41.6 + dz)), (2.5, 2.3, 1.8, 1.2, 0.6))


def kell(m, f):
    """Forgemistress: hide apron, furnace at her back, a hammer as long as she is."""
    put(m, f.torso(14, 27, g=1), "gunmetal2")
    K._apron(m, f, "wood_warm2", "brass", z0=3, top=25, w=5)
    for z in (17, 21):
        S.sym(m, 6, 3, z, 7, 4, z + 1, "brass")
    S.belt(m, f, mat="bark2", buckle="brass", g=2)
    rbox(m, -11, -5, 13, -5.4, 5, 26, "gunmetal")                   # the furnace: a lit mouth, two stacks
    m.box(-11.9, -3, 15, -10.8, 3, 21, "dark")
    m.box(-11.9, -2, 16, -11, 2, 20, "furnace")
    m.box(-11.9, -2, 16, -11, 2, 18, "molten")
    for y in (-3.4, 3.4):
        tube(m, -8, y, 1.5, 25, 33, "gunmetal2", "ember")
    seg(m, (-12.6, 8, 8), (-12.6, -7, 34), 0.9, "wood_warm")        # the hammer across it all
    d = np.array((0, -15, 26.0)) / np.hypot(15, 26)
    a = (Y + 7) * d[1] + (Z - 34) * d[2]
    c = (Y + 7) * d[2] - (Z - 34) * d[1]
    head = (np.abs(X + 12.6) < 2.4) & (np.abs(a) < 2.6) & (np.abs(c) < 5.4)
    put(m, head, "steel2")
    put(m, head & (np.abs(c) > 4.2), "steel")
    put(m, head & (np.abs(c) < 1), "brass")


def kell_arm(m, f):
    """Bare arms, and one that isn't hers any more."""
    for l, side in zip(f.arms, (1, -1)):
        own = l.band(12.9, 26.1)
        if (own & (Y * 1.0 > 0)).sum() > (own & (Y < 0)).sum():
            put(m, l.band(9.9, 26.1, g=1), "brass")
            for q in (13.5, 17, 20.5, 24):
                put(m, l.band(q, q + 1, g=1), "gunmetal2")
            put(m, l.band(18, 20, g=1), "ember")
        else:
            put(m, l.band(17.4, 25, g=0), "ter_path")


def brack(m, f):
    """Scrapper: hazard yellow, gas bottles, a cutting torch and a cable of hooks."""
    put(m, f.torso(14, 27, g=1), "opt_yellow2")
    put(m, f.torso(20, 26, g=2, x0=2, y0=-5, y1=5), "opt_yellow")
    put(m, f.torso(20, 22, g=2, x0=2, y0=-5, y1=5) & (np.floor(Y + Z + 40) % 4 < 2), "hazard_k")
    put(m, f.torso(14, 26, g=2, gy=1) & (np.abs(AY - 4) < 0.7), "wood_warm2")
    S.belt(m, f, mat="wood_warm2", buckle="steel", g=2)
    for y, c in ((-3, "rust"), (3, "teal")):                        # oxygen and fuel
        q = np.sqrt((X + 9) ** 2 + (Y - y) ** 2)
        put(m, (q < 3.1) & (Z > 11) & (Z < 30), c)
        put(m, (q < 3.1) & (Z > 25) & (Z < 26.6), "ivory")
        put(m, (q < 1.4) & (Z > 30) & (Z < 32.4), "brass")
    m.box(-7, -5, 18, -5, 5, 20, "gunmetal2")
    seg(m, (-8, 3, 32), (-2, 8.4, 28.6), 0.8, "umbra_black")
    seg(m, (-2, 8.4, 28.6), (3, 9, 16), 0.8, "umbra_black")
    seg(m, (3, 8.4, 16), (4.4, 8.4, 6), 1.0, "copper")              # the torch at her hip
    seg(m, (4.4, 8.4, 6), (6.6, 8.4, 5), 0.8, "neon_cyan2")
    for i in range(7):                                              # chain over the shoulder
        t = i / 6.0
        c = (5.6 + 0.8 * np.sin(t * 3), -5 + 9 * t, 26 - 10 * t)
        put(m, (np.abs(X - c[0] - 0.6) < 1) & (np.abs(Y - c[1]) < 0.9) & (np.abs(Z - c[2]) < 0.9), "steel" if i % 2 else "gunmetal2")
    S.scarf(m, "rust", "rust2")


def brandt(m, f):
    """Marine sergeant: slab-sided olive plate, a white stripe, breaching charges."""
    put(m, f.torso(13, 27, g=2), "olive2")
    put(m, f.torso(18, 27, g=3, gy=2), "olive")
    put(m, f.torso(18, 19, g=3, gy=2), "gunmetal2")
    put(m, f.torso(19, 27, g=3, gy=2) & (np.abs(Y + 3) < 1), "white")
    for y in (0, 2.4):
        m.box(7, int(y), 14, 9, int(y) + 2, 19, "gunmetal2")
    m.box(7, 3, 22, 8, 6, 25, "gold")                               # three stripes
    m.box(7, 3, 23, 8, 6, 24, "olive2")
    put(m, f.torso(13, 15, g=3), "gunmetal2")
    rbox(m, -11, -6, 14, -6, 6, 27, "olive2")                       # pack, two charges, a rolled mat over it
    for y in (-3.4, 0, 3.4):
        m.box(-12, int(y - 1.4), 15, -10.8, int(y + 1.6), 21, "war_red2")
        m.box(-12.6, int(y - 0.4), 19, -11.8, int(y + 0.6), 20, "lamp_red")
    put(m, (np.hypot(X + 8.5, Z - 29) < 2.4) & (AY < 7), "olive")
    put(m, (np.hypot(X + 8.5, Z - 29) < 2.4) & (np.abs(AY - 4) < 0.7), "gunmetal2")
    a, b = np.abs(X) - 6, AY - 6.6
    put(m, (a < 0) & (b < 0) & ~((a < -1.6) & (b < -1.6)) & (Z > 26) & (Z < 28.6) & (X < 5), "olive2")       # a gorget to the jaw
    put(m, (a < 0) & (b < 0) & ~((a < -1.6) & (b < -1.6)) & (Z > 27.6) & (Z < 28.6) & (X < 5), "white")


def okafor(m, f):
    """Customs Commissioner: teal to the ankles, a chain of office, the seal."""
    coat(m, f, "teal", "teal2", "gold", half=2.0, shirt="white", hem=2)
    m.box(5, 0, 14, 6, 1, 26, "corv_navy")
    S.belt(m, f, mat="corv_navy", buckle="gold", g=2, pouches=False)
    for i in range(11):                                             # the chain
        a = np.pi * i / 10.0
        c = (6.2, -5 * np.cos(a), 26 - 6 * np.sin(a))
        put(m, (X > 5) & (X < 7.4) & (np.abs(Y - c[1]) < 0.9) & (np.abs(Z - c[2]) < 0.9), "gold")
    r = np.hypot(Y, Z - 18.4)
    put(m, (X > 5) & (X < 8) & (r < 2.6), "gold")
    put(m, (X > 7) & (X < 8.6) & (r < 1.4), "helix_glow")
    put(m, f.torso(24, 28, g=2, gy=1), "teal")                      # a stiff yoke, wide at the shoulders
    put(m, f.torso(24, 25, g=2, gy=1), "gold")
    fan = (X > -7.4) & (X < -5) & (np.hypot(Y, Z - 24) < 10.6) & (Z > 26)      # a tall collar behind the head
    put(m, fan, "teal2")
    put(m, fan & (np.hypot(Y, Z - 24) > 9.4), "gold")


def roake(m, f):
    """Pirate who collects songs: black leather, magenta, a rig of speakers."""
    coat(m, f, "umbra_black", "umbra_black2", "neon_pink2", half=2.2, shirt="umbra_violet", hem=5)
    S.bandolier(m, f, 2, mat="wood_warm2", shot="brass")
    S.belt(m, f, mat="gunmetal2", buckle="neon_pink2", g=2)
    rbox(m, -10.6, -7, 15, -5.6, 7, 27, "gunmetal2")                # two speakers and a deck between them
    for y in (-3.8, 3.8):
        r = np.hypot(Y - y, Z - 20.6)
        put(m, (X > -11.6) & (X < -10) & (r < 3.1), "gunmetal")
        put(m, (X > -11.8) & (X < -10) & (r < 2.4), "umbra_black")
        put(m, (X > -12.2) & (X < -10) & (r < 1.1), "neon_pink")
    for i, h in enumerate((2, 4, 3, 5, 2, 4)):
        m.box(-9, -6 + i * 2, 27, -7, -5 + i * 2, 27 + h, "neon_pink2" if i % 2 else "neon_violet")
    S.collar(m, "umbra_black", "neon_pink2", z1=32)


def teague(m, f):
    """Outcast Warmaster: soot-black clan plate, a torn banner he still carries."""
    put(m, f.torso(14, 27, g=2), "gunmetal")
    put(m, f.torso(19, 26, g=3, x0=2, y0=-5, y1=5), "steel2")
    put(m, f.torso(19, 20, g=3, x0=2, y0=-5, y1=5), "rust")
    for k in (-1, 1):                                               # his clan's mark, struck through
        put(m, (X > 6) & (X < 8.2) & (np.abs(Y + k * (Z - 22.6)) < 0.8) & (np.abs(Z - 22.6) < 3), "war_red")
    S.tails(m, "gunmetal2", "war_red2", z0=5)
    S.belt(m, f, mat="bark2", buckle="steel", g=3)
    tube(m, -9, -5, 1.0, 6, 50, "bark", "steel")                    # the pole, and what is left on it
    s = (np.abs(X + 9) < 0.8) & (Y > -4) & (Y < 9) & (Z > 34 + np.abs(np.floor((Y + 40) / 2) % 3) * 1.8 + (Y + 4) * 0.35) & (Z < 49)
    put(m, s, "war_red2")
    put(m, s & (Z > 47.8), "war_red")
    put(m, s & (np.hypot(Y - 1.6, Z - 43) < 2.4), "soot")
    put(m, s & (np.hypot(Y - 6, Z - 41) < 1.3), None)
    rbox(m, -8, -4, 14, -6, 4, 24, "gunmetal")


def sleeve(main, dark, cuff, hand="dark", **k):
    return dict(sleeve=(main, dark), cuff=cuff, hand=hand, **k)


G = K.GARB
G["c_talbot"] = dict(shirt="teal2", legs=("wood_warm2", "bark2"), boots=("cuff", "bark2", "teal2"), top=talbot, **sleeve("fabric_oat", "fabric_oat2", "teal", "wood_warm2"))
G["c_holt"] = dict(shirt="white", legs=("corv_navy", "corv_navy2"), boots=("tall", "dark", "gold"), top=holt, **sleeve("white", "white2", "gold", "corv_navy2"))
G["c_haldane"] = dict(shirt="war_red2", legs=("bark2", "dark"), boots=("cuff", "bark2", "wood_warm"), top=haldane, arm=haldane_arm, **sleeve("bark2", "dark", "brass", "wood_warm2"))
G["c_kell"] = dict(shirt="gunmetal2", legs=("gunmetal2", "dark"), boots=("tall", "bark2", "brass"), top=kell, arm=kell_arm, **sleeve("gunmetal2", "dark", "wood_warm2", "wood_warm2"))
G["c_brack"] = dict(shirt="opt_yellow2", legs=("opt_iron2", "dark"), boots=("cuff", "wood_warm2", "opt_yellow"), top=brack, **sleeve("fabric_rust", "rust2", "opt_yellow", "wood_warm2"))
G["c_brandt"] = dict(shirt="olive2", legs=("olive2", "gunmetal2"), boots=("tall", "gunmetal2", "white"), top=brandt, **sleeve("olive2", "gunmetal2", "white", "dark"))
G["c_okafor"] = dict(shirt="white", legs=("corv_navy", "corv_navy2"), boots=("tall", "corv_navy2", "gold"), top=okafor, **sleeve("teal", "teal2", "gold", "white"))
G["c_roake"] = dict(shirt="umbra_violet", legs=("umbra_black", "dark"), boots=("tall", "umbra_black2", "neon_pink2"), top=roake, **sleeve("umbra_black", "umbra_black2", "neon_pink2", "gunmetal2"))
G["c_teague"] = dict(shirt="gunmetal2", legs=("gunmetal2", "dark"), boots=("cuff", "bark2", "soot"), top=teague, **sleeve("bark2", "dark", "rust", "bark2"))

K.PADS.update({
    "c_holt": ("gold", "gold", "corv_navy", "corv_navy2", "gold"),
    "c_haldane": ("plate", "plate", "war_red2", "red_dark", "brass"),
    "c_kell": ("dome", None, "brass", "copper", "gunmetal2"),
    "c_brack": ("loader", "plate", "opt_yellow", "opt_yellow2", "gunmetal2"),
    "c_brandt": ("hull", "hull", "olive", "olive2", "white"),
    "c_okafor": ("cap", "cap", "teal", "teal2", "gold"),
    "c_roake": ("spike", None, "umbra_black2", "dark", "neon_pink2"),
    "c_teague": ("spike", "horn", "steel2", "gunmetal", "war_red2"),
})
K.BRACERS.update({"c_haldane": ("war_red2", "brass"), "c_brack": ("opt_iron", "opt_yellow"), "c_brandt": ("olive", "white"), "c_teague": ("steel2", "war_red2")})
K.GREAVES.update({"c_haldane": ("war_red2", "brass"), "c_brack": ("opt_iron", "opt_yellow"), "c_brandt": ("olive", "white"), "c_teague": ("steel2", "war_red2")})


def sorrel(m, f):
    """The Archivist who robs graves: a scholar's ivory robe, three relic slabs lit at his back."""
    coat(m, f, "ivory", "ivory2", "umbra_violet", half=1.6, shirt="corv_navy2", hem=1)
    put(m, f.torso(15, 27, g=2, x0=3) & (AY > 1.8) & (AY < 3.8), "umbra_violet")      # a stole down the front
    put(m, f.torso(15, 27, g=2, x0=3) & (AY > 1.8) & (AY < 3.8) & (np.floor(Z) % 4 == 0), "gold")
    S.belt(m, f, mat="wood_warm2", buckle="gold", g=2)
    for y, a, z in ((-7.5, 0.22, 40), (0, 0.0, 46), (7.5, -0.22, 40)):
        c = Y - y + (Z - 30) * a
        q = (np.abs(X + 9) < 1.1) & (np.abs(c) < 3) & (Z > 17) & (Z < z)
        put(m, q, "ter_basalt")
        put(m, q & (np.abs(c) > 2), "gold2")
        put(m, (np.abs(X + 9) < 1.5) & (np.abs(c) < 1.4) & (Z > 20) & (Z < z - 2) & (np.floor(Z / 1.5) % 2 == 0), "neon_violet")
    S.collar(m, "ivory2", "umbra_violet", z1=30)


def vosk(m, f):
    """High Banner: scarlet and gold, and the clans' banner whole over her head."""
    put(m, f.torso(14, 27, g=2), "war_red")
    put(m, f.torso(19, 27, g=3, gy=2), "gold2")
    put(m, f.torso(19, 20, g=3, gy=2) | f.torso(26, 27, g=3, gy=2), "gold")
    F.emblem(m, 20, mat="ivory", eyes="war_red2")
    S.tails(m, "war_red", "gold", z0=3)
    S.belt(m, f, mat="dark", buckle="gold", g=3)
    tube(m, -8.6, 0, 1.1, 5, 51, "gold2", "gold")
    m.box(-9.4, -10, 48, -7.8, 10, 49.6, "gold")
    s = (np.abs(X + 8.6) < 1.0) & (AY < 8.6) & (Z < 48) & (Z > 30 + AY * 0.9)
    put(m, s, "war_red")
    put(m, s & ((AY > 7.4) | (Z < 32 + AY * 0.9)), "gold")
    for x0 in (-9.6, -8):                                           # a fist of white on both faces
        put(m, (X > x0 - 0.2) & (X < x0 + 1) & (np.hypot(Y, Z - 41.6) < 3.6), "ivory")
        put(m, (X > x0 - 0.2) & (X < x0 + 1) & (np.abs(AY - 1.4) < 0.7) & (np.abs(Z - 42) < 0.8), "war_red2")


def marr(m, f):
    """The best hunter on the lanes: a charcoal duster, bone lapels, a long rifle, a book of warrants."""
    coat(m, f, "umbra_black2", "dark", "ivory2", half=1.8, shirt="gunmetal", hem=2)
    S.belt(m, f, mat="wood_warm2", buckle="ivory", g=2)
    for i, y in enumerate((-4, -1, 2)):                             # warrants, wax on them
        m.box(6, y, 7 + i % 2, 7, y + 2, 14, "ivory")
        m.box(6.4, y, 8 + i % 2, 7.4, y + 1, 9 + i % 2, "war_red")
    seg(m, (-8, -9, 11), (-8, 7, 38), 1.0, "gunmetal")               # the rifle across her back
    seg(m, (-8, -10, 9), (-8, -5, 17.6), 1.8, "wood_warm2")
    seg(m, (-9.8, -2, 23), (-9.8, 2.6, 30.8), 1.0, "ivory2")
    seg(m, (5.4, 5, 26), (5.4, -5, 16), 0.9, "wood_warm")
    S.collar(m, "umbra_black2", "ivory2", z1=32)


def crowe(m, f):
    """Fixer: an emerald coat with a black fur collar, and the stall hung inside it."""
    coat(m, f, "atlas_green2", "pine2", "gold", half=2.8, shirt="umbra_black", hem=3)
    for sg in (1, -1):                                              # what she sells, on the lining
        for i, c in enumerate(("gold", "neon_cyan2", "copper", "neon_pink2")):
            z = 25 - i * 4.4
            put(m, (X > 5) & (X < 7.2) & (np.abs(Y - sg * 3.6) < 1.0) & (np.abs(Z - z) < 1.3), c)
    r = ((np.abs(X + 0.5) / 7.0) ** 3 + (AY / 9.0) ** 3 < 1) & (Z > 24.4 + (np.floor(X + Y) % 2) * 0.8) & (Z < 28.4 + (X < -3) * 1.6) & ((np.abs(X + 0.5) / 4.2) ** 3 + (AY / 4.8) ** 3 > 1) & ~((X > 2) & (AY < 1.6))
    put(m, r, "umbra_black")
    put(m, r & (np.floor((X + Y + 40) / 2) % 3 == 0), "umbra_black2")
    S.belt(m, f, mat="gold2", buckle="gold", g=2, pouches=False)


def lamplighter(m, f):
    """Nobody has seen a face: soot-black robes and one lamp on a crook."""
    fl = np.clip((27 - Z) / 27.0, 0, 1)
    s = ((np.abs(X) / (4.8 + 3.4 * fl)) ** 3 + (AY / (6.8 + 2.8 * fl)) ** 3 < 1) & (Z > 0.5) & (Z < 27)
    put(m, s, "umbra_black")
    put(m, s & (np.floor(np.arctan2(Y, X) * 6) % 3 == 0), "umbra_black2")
    put(m, s & (Z < 2), "opt_yellow2")
    put(m, s & (X > 0) & (AY < 0.8), "opt_yellow2")
    tube(m, -5, -10, 0.9, 1, 46, "bark2")                            # the crook, bent forward over the hood
    seg(m, (-5, -10, 46), (-1, -10, 50), 0.9, "bark2")
    seg(m, (-1, -10, 50), (5, -10, 48.6), 0.9, "bark2")
    m.box(2.6, -12.4, 38, 7.4, -7.6, 46, "gunmetal2")
    m.box(2, -11.6, 39.4, 8, -8.4, 45, "lamp_amber")
    m.box(3.4, -13, 39.4, 6.6, -7, 45, "lamp_amber")
    m.box(2.6, -12.4, 46, 7.4, -7.6, 47.4, "brass")


def merriweather(m, f):
    """Elder past the Gulf: an ice-blue parka with a white ruff, a fuel can and a lit staff."""
    put(m, f.torso(12, 27, g=2), "rock_ice")
    S.tails(m, "rock_ice", "white", z0=4, split=1.0)
    for z in (15, 19, 23):
        put(m, f.torso(z, z + 1, g=2), "blue")
    put(m, f.torso(13, 27, g=3, x0=3, y0=-0.7, y1=0.7), "wood_warm")
    r = ((np.abs(X + 1) / 7.8) ** 2.4 + (AY / 9.2) ** 2.4 < 1) & (Z > 25) & (Z < 30 + (X < -2) * 2.6) & ((np.abs(X - 0.4) / 4.8) ** 3 + (AY / 5) ** 3 > 1)
    put(m, r, "white")
    put(m, r & (np.floor((X + Y + 40) / 2) % 3 == 1), "ter_rego1")
    rbox(m, -10.6, -4, 13, -6.4, 4, 24, "war_red2")                 # the can, stencilled
    m.box(-11.4, -2.4, 16, -10.4, 2.4, 21, "ivory")
    m.box(-9.6, -1.4, 24, -7.6, 1.4, 26, "gunmetal2")
    tube(m, 3, -10.6, 0.9, 0, 40, "wood_warm")
    put(m, np.sqrt((X - 3) ** 2 + (Y + 10.6) ** 2 + (Z - 42) ** 2) < 2.6, "lamp_blue")


def tarrant(m, f):
    """Guildmaster of the breakers: rust and brass, and a crane arm of his own."""
    put(m, f.torso(13, 27, g=3), "rust2")
    put(m, f.torso(13, 25, g=4, x0=0, gy=2), "rust")                 # there is a good deal of him
    S.tails(m, "rust2", "brass", z0=5)
    put(m, f.torso(15, 17, g=5, x0=-9, gy=3), "bark2")
    m.box(8, -2, 14, 10, 2, 18, "brass")
    for z in (19, 22):
        S.sym(m, 7, 2, z, 8.4, 3, z + 1, "brass")
    rbox(m, -11, -5, 14, -6.4, 5, 26, "gunmetal")                   # a winch, a jib and a magnet
    seg(m, (-9, 4, 25), (-9, 9, 40), 1.7, "opt_yellow2")
    seg(m, (-9, 9, 40), (3, 13, 45), 1.4, "opt_yellow")
    seg(m, (3, 13, 45), (3, 13, 38), 0.6, "steel2")
    put(m, (np.hypot(X - 3, Y - 13) < 3) & (Z > 34.6) & (Z < 38), "war_red")
    put(m, (np.hypot(X - 3, Y - 13) < 3) & (Z > 34) & (Z < 35.4), "steel")


def tobin(m, f):
    """Smuggles fever medicine: a patched green jacket, a white crate with a cross."""
    put(m, f.torso(14, 27, g=1), "fabric_sage")
    m.box(5, 1, 16, 6.4, 4, 19, "fabric_rust")
    put(m, f.torso(14, 27, g=1, x0=4, y0=-0.6, y1=0.6), "fabric_oat")
    put(m, f.torso(14, 15.2, g=2), "pine2")
    rbox(m, -13, -6.4, 11, -5.6, 6.4, 28, "helix_white")
    m.box(-13.4, -6.6, 18.4, -5.4, 6.6, 19.6, "helix_white2")
    m.box(-13.9, -1.2, 14.6, -12.8, 1.2, 25, "war_red")
    m.box(-13.9, -4, 18.6, -12.8, 4, 21, "war_red")
    m.box(-11, -1.2, 27.6, -7, 1.2, 28.8, "war_red")
    m.box(-12.6, -3.6, 27.6, -5.6, 3.6, 28.4, "war_red")
    put(m, f.torso(16, 28, g=2, gy=1) & (np.abs(AY - 3.6) < 0.7), "wood_warm2")
    S.scarf(m, "fabric_oat", "fabric_oat2")


def corran(m, f):
    """The polite pirate: a plum frock coat, lace, and a kettle at his hip."""
    coat(m, f, "umbra_violet", "corv_navy2", "gold", half=1.6, shirt="white", hem=3)
    m.box(5, -2, 21, 7.6, 2, 27, "white")                            # lace at the throat
    m.box(5.6, -1.4, 19.6, 7.4, 1.4, 21, "white2")
    for z in (15, 18, 21):
        S.sym(m, 5, 3, z, 6.6, 4, z + 1, "gold")
    S.belt(m, f, mat="dark", buckle="gold", g=2, pouches=False)
    if not f.drop and f.pose not in ("up", "bound"):                # (on their knees it is under the leg)
        q = np.sqrt((X - 2) ** 2 + (Y - 10.4) ** 2 + ((Z - 10.6) * 1.15) ** 2)
        put(m, q < 3.4, "copper")
        seg(m, (4.6, 10.4, 10.6), (7.4, 10.4, 13), 0.8, "copper")
        put(m, (np.abs(np.hypot(X - 2, Z - 14) - 2.4) < 0.7) & (np.abs(Y - 10.4) < 0.7) & (Z > 14), "brass")
    seg(m, (2, -9.4, 15), (-6, -11.6, 3), 0.9, "steel")              # a cutlass on the other
    put(m, np.sqrt((X - 2.6) ** 2 + (Y + 9.4) ** 2 + (Z - 15.6) ** 2) < 2, "gold")


def halloran(m, f):
    """Superintendent of the police: black, silver, and blue lamps on his shoulders."""
    put(m, f.torso(14, 27, g=1), "umbra_black")
    S.tails(m, "umbra_black", "steel", z0=3, split=1.0)
    for z in range(15, 27, 3):
        S.sym(m, 5, 2, z, 6.2, 3, z + 1, "steel")
    put(m, f.torso(14, 16, g=2), "white")
    seg(m, (6, 5, 26.6), (6, -5, 15), 0.9, "white")                  # a white cross-belt
    seg(m, (-6, 5, 26.6), (-6, -5, 15), 0.9, "white")
    m.box(6, 2, 21, 7.6, 5, 25, "steel")
    m.box(7, 3, 22, 8, 4, 24, "lamp_blue")
    S.collar(m, "umbra_black", "steel", z1=30)


def halloran_arm(m, f):
    dz = -float(f.drop)
    for sg in (1, -1):
        put(m, (np.abs(X) < 4.4) & (Y * sg > 5.4) & (Y * sg < 10.4) & (Z > 28 + dz) & (Z < 29.2 + dz), "steel")
        put(m, (np.abs(X) < 3.6) & (Y * sg > 6) & (Y * sg < 9.8) & (Z > 29 + dz) & (Z < 32 + dz), "lamp_blue")


def fenn(m, f):
    """A prospector with proof: dust-brown suit, a drill, and a roll of readings trailing behind."""
    put(m, f.torso(14, 27, g=1), "ter_path")
    put(m, f.torso(14, 26, g=2, gy=1) & (np.abs(AY - 3.6) < 0.9), "bark2")
    S.belt(m, f, mat="bark2", buckle="copper", g=2)
    m.box(5, -2, 19, 8, 2, 24, "copper")                            # the meter, needle over
    m.box(7.4, -1.4, 20.4, 8.6, 1.4, 23, "lamp_green")
    rbox(m, -9.4, -5, 14, -5.4, 5, 25, "ter_dirt2")
    put(m, (np.hypot(X + 9.6, Z - 26) < 2.6) & (AY < 5), "white")    # the roll, and the paper off it
    s = (np.abs(X + 11.6 + np.sin(Z * 0.6) * 0.9) < 0.9) & (AY < 4.4) & (Z > 2) & (Z < 26)
    put(m, s, "white")
    put(m, s & (np.abs(Y - 2.8 * np.sin(Z * 0.9)) < 0.8), "war_red")
    seg(m, (2, 9.6, 17), (6.4, 9.6, 3), 1.7, "copper")               # the drill
    seg(m, (6.4, 9.6, 3), (7.6, 9.6, 0.6), 0.9, "steel")


def shaw(m, f):
    """The one in the good coat: cream wool, a fox collar, gold he burned farms for."""
    coat(m, f, "fabric_oat", "fabric_oat2", "gold", half=1.6, shirt="war_red2", hem=1)
    mantle(m, "fabric_oat", "gold", z0=2, wide=8.6)
    r = ((np.abs(X + 0.5) / 7.2) ** 3 + (AY / 9.6) ** 3 < 1) & (Z > 25.4) & (Z < 30.4) & ((np.abs(X + 0.5) / 4.2) ** 3 + (AY / 4.8) ** 3 > 1)
    put(m, r, "rusty")
    put(m, r & (np.floor((X + Y + 40) / 2) % 3 == 1), "rust2")
    put(m, r & (np.floor((X + Y + 40) / 2) % 6 == 2), "ivory")
    S.belt(m, f, mat="gold2", buckle="gold", g=2, pouches=False)
    for i in range(7):
        a = np.pi * i / 6.0
        put(m, (X > 5) & (X < 7) & (np.abs(Y + 3.4 * np.cos(a)) < 0.8) & (np.abs(Z - 19.6 + 2 * np.sin(a)) < 0.8), "gold")


def voll(m, f):
    """Hunter brought back off Whitewake: a torn white pelt, one arm strapped up, a harpoon."""
    put(m, f.torso(14, 27, g=2), "ter_rego1")
    lock = np.floor((X + Y + 40) / 2 + np.floor(Z / 3)) % 3
    put(m, f.torso(14, 27, g=2) & (lock == 1), "white")
    put(m, f.torso(14, 27, g=2) & (lock == 2) & (Z < 18), "ter_rego2")
    S.belt(m, f, mat="bark2", buckle="ivory", g=2)
    seg(m, (5.6, -5, 27), (8, 3, 17), 1.0, "war_red2")               # the sling
    seg(m, (-5.6, -5, 27), (-5.6, 5, 18), 0.8, "war_red2")
    seg(m, (-8, 8, 5), (-8, -6, 44), 0.9, "bark")
    seg(m, (-8, -6, 44), (-8, -8, 50), 1.5, "steel", )
    seg(m, (-8, -5.4, 45), (-8, -9.6, 43.6), 0.9, "steel")
    for i in range(4):
        put(m, (np.abs(np.hypot(X + 8, Z - 17) - 3.4) < 0.8) & (np.abs(Y - 2 - i) < 0.6), "fabric_oat" if i % 2 else "fabric_oat2")
    S.collar(m, "ter_rego1", "war_red2", z1=31)


def lund(m, f):
    """Woke a dead satellite network: pink overalls and a pair of solar wings."""
    put(m, f.torso(20, 27, g=1), "white")
    put(m, f.torso(13, 21, g=1), "neon_pink2")
    put(m, f.torso(20, 25, g=2, x0=4, y0=-3.4, y1=3.4), "neon_pink2")
    put(m, f.torso(20, 28, g=2, gy=0) & (np.abs(AY - 3) < 0.8), "neon_pink2")
    m.box(6, -2, 20, 7.4, 2, 23, "white")
    m.box(7, -1, 21, 7.8, 1, 22, "lamp_green")
    S.belt(m, f, mat="teal", buckle="white", g=2)
    rbox(m, -9, -3, 16, -5.4, 3, 26, "white")
    for sg in (1, -1):                                              # two panels, one a bit bent
        for i in range(2):
            y0 = 4 + i * 5.6
            q = (np.abs(X + 7.4) < 0.9) & (Y * sg > y0) & (Y * sg < y0 + 5) & (Z > 21 + i * (1.6 + sg)) & (Z < 35 + i * (1.6 + sg))
            put(m, q, "solar")
            put(m, q & ((np.floor(Y * sg - y0) % 2.5 < 0.9) & (np.floor(Z) % 4 == 0)), "solar_line")
            put(m, q & ((Y * sg < y0 + 0.9) | (Y * sg > y0 + 4.1) | (Z < 22 + i * (1.6 + sg)) | (Z > 34 + i * (1.6 + sg))), "white")
        seg(m, (-7.4, 0, 24), (-7.4, sg * 14, 25), 0.8, "steel")


def penrose(m, f):
    """The line's last clerk: its blue waistcoat, a ledger as big as she can carry, every pencil she owns."""
    put(m, f.torso(14, 27, g=1), "ivory")
    put(m, f.torso(12, 26, g=1.4) & ~((X > 3) & (AY < 1.6) & (Z > 20)), "blue2")
    put(m, f.torso(12, 13.4, g=1.6), "corv_navy2")
    for z in (15, 18, 21):
        put(m, (X > 5) & (X < 7.8) & (np.abs(Y + 1.8) < 0.7) & (np.abs(Z - z) < 0.7), "gold")
    put(m, f.torso(22, 24, g=1.8, x0=3) & (Y > 2.6) & (Y < 6.4), "white")        # the badge she never handed in
    seg(m, (6.4, -2, 17), (6.8, -6, 19), 0.6, "gold")                             # a watch on its chain
    put(m, f.torso(24, 27, g=2, x0=3) & (AY < 2.2), "corv_navy")                  # a bow at the neck
    rbox(m, -4, 8.6, 9, 5, 12.4, 22, "blue")                                      # the ledger, under one arm
    rbox(m, -3.4, 9.2, 9.6, 5.6, 11.8, 21.4, "ivory2")
    put(m, (X > -4.2) & (X < 5.2) & (Y > 12) & (Y < 13) & (Z > 9) & (Z < 22) & ((np.abs(Z - 12) < 0.8) | (np.abs(Z - 19) < 0.8)), "gold")
    for i, c in enumerate(("opt_yellow", "war_red2", "teal")):
        tube(m, 6.4, 3.4 + i, 0.6, 20, 25.4, c)


def sloane(m, f):
    """The surgeon at the Gatehouse: a white coat gone grey at the hem, sleeves up, her instruments in a roll at the belt."""
    coat(m, f, "white2", "ivory2", "steel2", half=1.8, shirt="teal2", hem=5)
    S.belt(m, f, mat="bark2", buckle="steel", g=2)
    for i in range(4):                                              # the roll
        put(m, (X > 5) & (X < 8) & (np.abs(Y + 5.4 - i * 1.3) < 0.5) & (Z > 8.4) & (Z < 13.4 + i % 2), "steel" if i % 2 else "teal")
    put(m, (X > 4.6) & (X < 7.4) & (Y > -7) & (Y < -1) & (Z > 7.6) & (Z < 11), "bark")
    seg(m, (5.6, -3.4, 27), (7, -2.6, 20), 0.7, "dark")             # what she listens with
    seg(m, (5.6, 3.4, 27), (7, 1.2, 20), 0.7, "dark")
    seg(m, (7, -2.6, 20), (7.4, 1.2, 18), 0.7, "dark")
    m.box(7, 0, 15, 8.6, 3, 18, "bare_metal")
    m.box(6, 4, 21, 7.6, 7, 24, "atlas_green")                      # her badge
    S.collar(m, "white2", "ivory2", z1=30)


def morrow(m, f):
    """Lane warden on the take: a grey-blue slicker, lane lamps, a fat envelope."""
    coat(m, f, "steel2", "gunmetal", "hazard", half=1.4, shirt="gunmetal2", hem=3)
    put(m, f.torso(20, 23, g=2), "hazard")
    put(m, f.torso(21, 22, g=2), "white")
    m.box(6, 2, 23, 7.6, 6, 27, "ivory")                            # the envelope, not quite hidden
    m.box(7, 3, 24, 8, 5, 26, "gold")
    S.belt(m, f, mat="dark", buckle="steel", g=2)
    for y in (-9.4, 9.4):                                           # two wands on the belt
        tube(m, 1, y, 1.0, 9, 15, "gunmetal2")
        tube(m, 1, y, 1.2, 2, 9, "lamp_red" if y < 0 else "lamp_green")
    S.collar(m, "steel2", "hazard", z1=30)


def abara(m, f):
    """Speaker of the settlers: a burnt-orange wrap over cream, and the brass speaking horn she is named for."""
    put(m, f.torso(13, 27, g=1), "ivory")
    S.tails(m, "ivory", "fabric_rust", z0=3)
    wrap = f.torso(13, 28, g=2, gy=1) & (Y * 0.9 + (Z - 20) * 0.8 > -3.4)       # over one shoulder, across the front
    put(m, wrap, "fabric_rust")
    put(m, wrap & (Y * 0.9 + (Z - 20) * 0.8 < -1.6), "gold")
    put(m, wrap & (np.floor((Y + Z + 60) / 3) % 3 == 0) & (Y * 0.9 + (Z - 20) * 0.8 > 0), "rust2")
    S.belt(m, f, mat="wood_warm2", buckle="gold", g=2, pouches=False)
    for i in range(12):                                             # the horn, slung across her back
        t = i / 11.0
        seg(m, (-8.6, 8 - 15 * t, 14 + 15 * t), (-8.6, 8 - 15 * min(1, t + 0.1), 14 + 15 * min(1, t + 0.1)), 1.0 + 3.4 * t ** 2.2, "brass")
    put(m, np.sqrt((X + 8.6) ** 2 + (Y + 8.6) ** 2 + (Z - 30.6) ** 2) < 3.0, "bark2")


def quayle(m, f):
    """Reeve of Barrow Hill: a green apron, a spade on her back and the village handbell at her hip."""
    put(m, f.torso(13, 27, g=1), "ivory2")
    put(m, f.torso(12, 25, g=2, x0=1, y0=-5, y1=5), "atlas_green2")
    S.tails(m, "atlas_green2", "ivory", z0=4)
    put(m, f.torso(20, 28, g=2, gy=0) & (np.abs(AY - 3.4) < 0.8), "atlas_green2")
    m.box(6, -3, 15, 8, 3, 19, "pine2")
    for y in (-2, 0, 2):                                            # seedlings in the pocket
        m.box(6, y, 19, 8, y + 1, 21 + (y == 0), "leaf3")
    S.belt(m, f, mat="wood_warm2", buckle="brass", g=2, pouches=False)
    q = np.hypot(X - 2, Y - 10.4)                                   # the bell
    put(m, (q < 1.6 + (15 - Z) * 0.42) & (Z > 9) & (Z < 15), "gold")
    put(m, (q < 0.9) & (Z >= 15) & (Z < 19), "wood_warm")
    seg(m, (-8, 7, 8), (-8, -5, 38), 0.9, "wood_warm")
    put(m, (np.abs(X + 8) < 0.9) & (np.abs(Y + 6.8) < 3.4) & (Z > 36) & (Z < 45), "steel")
    put(m, (np.abs(X + 8) < 0.9) & (np.abs(Y + 6.8) < 3.4) & (Z > 43.4) & (Z < 45), "ter_dirt")


def pip(m, f):
    """Ten years old and on top of the hill: a striped jumper and a red kite."""
    t = f.torso(13, 27, g=1)
    put(m, t, "opt_yellow2")
    put(m, t & (np.floor(Z / 2) % 2 == 0), "teal")
    S.collar(m, "teal", "opt_yellow2", z1=30)
    k = (np.abs(X + 7.6) < 0.8) & (np.abs(Y) / 9.0 + np.abs(Z - 28) / np.where(Z > 28, 9.0, 15.0) < 1)
    put(m, k, "war_red")
    put(m, k & ((AY < 0.7) | (np.abs(Z - 28) < 0.7)), "ivory")
    for i in range(3):
        m.box(-9, -2 + i, 9 - i * 3, -7, i, 11 - i * 3, "gold" if i % 2 else "ivory")


def averill(m, f):
    """The old hunter of giants: a long rust-dark hide, a great grey ruff, a tusk for a horn and a harpoon gun as tall as she is."""
    coat(m, f, "rust2", "bark2", "ivory2", half=1.8, shirt="fabric_oat2", hem=3)
    for i, z in enumerate((14, 17, 20, 23)):                        # bone toggles down the front
        put(m, (X > 5) & (X < 7.4) & (np.abs(Y + 2.4 - 0.2 * i) < 1.5) & (np.abs(Z - z) < 0.7), "ivory")
    r = ((np.abs(X + 1.0) / 8.0) ** 3 + (AY / 10.0) ** 3 < 1) & (Z > 23.6 + (np.floor(X + Y + 40) % 2) * 1.0) & (Z < 29.6 + (X < -3) * 2.0) & ((np.abs(X + 0.5) / 4.2) ** 3 + (AY / 4.8) ** 3 > 1) & ~((X > 2) & (AY < 1.8))
    put(m, r, "ter_rego2")
    lock = np.floor((X + Y + 40) / 2) % 4
    put(m, r & (lock == 1), "ter_rego1")
    put(m, r & (lock == 3) & (Z < 26), "steel2")
    S.belt(m, f, mat="bark2", buckle="ivory", g=2)
    for i in range(10):                                             # the tusk she blows, at her hip
        t = i / 9.0
        seg(m, (6 - 11 * t, 9.4 + 1.6 * np.sin(t * 3), 13 - 5 * t + 6 * t * t), (6 - 11 * min(1, t + 0.12), 9.4 + 1.6 * np.sin(min(1, t + 0.12) * 3), 13 - 5 * t + 6 * t * t), 0.7 + 1.7 * t, "ivory" if i < 8 else "gold")
    seg(m, (-9.4, 7, 5), (-9.4, -1, 24), 1.5, "wood_warm2")          # the harpoon gun: stock, barrel, barb
    seg(m, (-9.4, -1, 24), (-9.4, -7.4, 39), 1.3, "gunmetal2")
    seg(m, (-9.4, -0.4, 22.6), (-9.4, -2, 26.6), 2.0, "brass")
    seg(m, (-9.4, -7.4, 39), (-9.4, -10, 45), 0.7, "steel")
    seg(m, (-9.4, -8.6, 44), (-9.4, -12.4, 42.6), 0.8, "steel")
    seg(m, (-9.4, -10, 45), (-9.4, -7, 44.6), 0.8, "steel")
    q = np.abs(np.hypot(Y - 2, Z - 15) - 3.6) < 0.9                   # its line, coiled
    put(m, q & (X < -9.6) & (X > -12), "fabric_oat")


G["c_sorrel"] = dict(shirt="corv_navy2", legs=("corv_navy2", "dark"), boots=("flat", "wood_warm2", "gold"), top=sorrel, **sleeve("ivory", "ivory2", "umbra_violet", "wood_warm2"))
G["c_vosk"] = dict(shirt="war_red", legs=("dark", "umbra_black"), boots=("tall", "war_red2", "gold"), top=vosk, **sleeve("war_red", "war_red2", "gold", "dark"))
G["c_marr"] = dict(shirt="gunmetal", legs=("dark", "umbra_black"), boots=("cuff", "bark2", "ivory2"), top=marr, **sleeve("umbra_black2", "dark", "ivory2", "wood_warm2"))
G["c_crowe"] = dict(shirt="umbra_black", legs=("umbra_black", "dark"), boots=("tall", "umbra_black2", "gold"), top=crowe, **sleeve("atlas_green2", "pine2", "gold", "umbra_black2"))
G["c_lamplighter"] = dict(shirt="umbra_black", legs=("umbra_black", "dark"), boots=("flat", "umbra_black", "dark"), top=lamplighter, **sleeve("umbra_black", "umbra_black2", "opt_yellow2", "dark"))
G["c_merriweather"] = dict(shirt="rock_ice", legs=("wood_warm2", "bark2"), boots=("cuff", "wood_warm2", "white"), top=merriweather, **sleeve("rock_ice", "blue", "white", "wood_warm2"))
G["c_tarrant"] = dict(shirt="rust2", legs=("bark2", "dark"), boots=("cuff", "bark2", "brass"), top=tarrant, **sleeve("ivory2", "fabric_oat2", "brass", "bark2", roll=True))
G["c_tobin"] = dict(shirt="fabric_sage", legs=("wood_warm2", "bark2"), boots=("cuff", "bark2", "fabric_oat2"), top=tobin, **sleeve("fabric_sage", "pine2", "fabric_oat", "wood_warm2"))
G["c_corran"] = dict(shirt="white", legs=("ivory2", "fabric_oat2"), boots=("cuff", "dark", "bark2"), top=corran, **sleeve("umbra_violet", "corv_navy2", "white", "ivory2"))
G["c_halloran"] = dict(shirt="umbra_black", legs=("umbra_black", "dark"), boots=("tall", "umbra_black2", "steel"), top=halloran, arm=halloran_arm, **sleeve("umbra_black", "umbra_black2", "steel", "white"))
G["c_fenn"] = dict(shirt="ter_path", legs=("ter_dirt2", "bark2"), boots=("cuff", "bark2", "copper"), top=fenn, **sleeve("ter_path", "ter_dirt2", "copper", "bark2"))
G["c_shaw"] = dict(shirt="war_red2", legs=("bark2", "dark"), boots=("tall", "bark", "gold"), top=shaw, **sleeve("fabric_oat", "fabric_oat2", "gold", "dark"))
G["c_voll"] = dict(shirt="ter_rego1", legs=("wood_warm2", "bark2"), boots=("cuff", "bark2", "white"), top=voll, **sleeve("ter_rego1", "ter_rego2", "war_red2", "wood_warm2"))
G["c_penrose"] = dict(shirt="ivory", legs=("corv_navy", "corv_navy2"), boots=("flat", "bark2", "gold"), top=penrose, **sleeve("ivory", "ivory2", "corv_navy", "ivory"))
G["c_sloane"] = dict(shirt="white2", legs=("steel2", "gunmetal2"), boots=("tall", "bark2", "steel"), top=sloane, **sleeve("white2", "teal2", "steel2", "teal2", roll=True))
G["c_lund"] = dict(shirt="white", legs=("neon_pink2", "umbra_violet"), boots=("cuff", "white2", "teal"), top=lund, **sleeve("white", "white2", "teal", "teal", roll=True))
G["c_morrow"] = dict(shirt="gunmetal2", legs=("gunmetal2", "dark"), boots=("tall", "dark", "hazard"), top=morrow, **sleeve("steel2", "gunmetal", "hazard", "dark"))
G["c_abara"] = dict(shirt="ivory", legs=("ivory2", "fabric_oat2"), boots=("flat", "wood_warm2", "gold"), top=abara, **sleeve("ivory", "ivory2", "gold", "bark"))
G["c_quayle"] = dict(shirt="ivory2", legs=("wood_warm2", "bark2"), boots=("cuff", "olive2", "ter_dirt"), top=quayle, **sleeve("ivory2", "fabric_oat", "atlas_green2", "wood_warm2", roll=True))
G["c_pip"] = dict(shirt="opt_yellow2", legs=("blue2", "corv_navy2"), boots=("cuff", "bark2", "war_red"), top=pip, **sleeve("opt_yellow2", "teal", "teal", "opt_yellow2"))
G["c_averill"] = dict(shirt="fabric_oat2", legs=("bark2", "dark"), boots=("cuff", "bark2", "ter_rego2"), top=averill, **sleeve("rust2", "bark2", "ter_rego2", "wood_warm2"))
K.PADS.update({
    "c_averill": ("fur", None, "ter_rego2", "ter_rego1", "ivory2"),
    "c_vosk": ("gold", "gold", "war_red", "war_red2", "gold"),
    "c_marr": ("plate", None, "ivory2", "gunmetal2", "war_red2"),
    "c_tarrant": ("dome", "plate", "rust", "rust2", "brass"),
    "c_halloran": ("plate", "plate", "umbra_black2", "dark", "steel"),
    "c_fenn": (None, "loader", "copper", "rust2", "gunmetal2"),
    "c_corran": ("gold", "gold", "umbra_violet", "corv_navy2", "gold"),
    "c_voll": ("fur", "fur", "white", "ter_rego1", "war_red2"),
    "c_morrow": ("cap", "cap", "steel2", "gunmetal", "hazard"),
})
K.BRACERS.update({"c_vosk": ("gold2", "gold"), "c_marr": ("wood_warm2", "ivory2"), "c_fenn": ("copper", "gunmetal2")})
K.GREAVES.update({"c_vosk": ("gold2", "gold"), "c_halloran": ("umbra_black2", "steel"), "c_fenn": ("copper", "gunmetal2")})


# ------------------------------------------------------------------- heads
# In blocks, as faces.py measures: x forward, the skull x, y -4.5..4.5, z 28.5..39

hx, hy, hz, hay = P.X, P.Y, P.Z, P.AY


def phones(shell, light, band="gunmetal2", pad="umbra_black"):
    """Headphones worn: the band sits down on the hair and the cups close over
    the ears, cushion against the head."""
    def on(m):
        out = P.rb(-20, 20, -6.1, 6.1, 20, 41.6, 3.4)
        strip = (np.abs(hx) < 1.0) & (hz > 34)
        H.put(m, strip & ~out, None)                                # the hair goes flat under it
        H.put(m, strip & out & ~P.rb(-20, 20, -5.1, 5.1, 20, 40.5, 2.8), band)
        r = np.hypot(hx, (hz - 33.4) / 1.2)
        H.put(m, (r < 3) & (hay > 4.6), None)
        H.put(m, (r < 2.7) & (hay > 4.3) & (hay < 5.7), pad)
        H.put(m, (r < 2.4) & (hay > 5.6) & (hay < 6.8), shell)
        H.put(m, (r < 1.7) & (hay > 6.7) & (hay < 7.3), shell)
        H.put(m, (r < 0.8) & (hay > 7) & (hay < 7.4), light)
        H.put(m, (np.abs(hx) < 0.7) & (hay > 5.6) & (hay < 6.6) & (hz > 35) & (hz < 38), band)
    return on


def peaked(m, crown, band, trim, peak, badge):
    """An officer's cap: a stiff band, a wide crown that rises to the front."""
    H.put(m, (hz > 37) & (m.g != 0), None)
    H.put(m, P.rb(-5.8, 5.8, -5.8, 5.8, 30, 46, 2.6) & (hz > 36.4) & (hz < 39.4), band)
    r = np.hypot((hx + 0.6) / 6.9, hy / 7.0)
    flare = 0.84 + np.clip(hz - 39, 0, 2) * 0.08
    H.put(m, (r < flare) & (hz > 39) & (hz < 42), crown)
    H.put(m, (r < 0.86) & (hz > 41.6) & (hz < 42.6), crown)
    H.put(m, (r < flare + 0.03) & (hz > 40.4) & (hz < 41), trim)
    H.put(m, (hx > 0) & (hx < 6.8) & (hay < 5.2) & (hz > 40.8) & (hz < 42.8 - (6.8 - hx) * 0.5) & (r < 1.04), crown)
    shade = (np.hypot(hx / 7.8, hy / 5.6) < 1) & (hx > 4.8) & (np.abs(hz - 37) < 0.55)
    H.put(m, shade, peak)
    H.put(m, shade & (np.hypot(hx / 7.2, hy / 5) > 1), trim)
    H.put(m, P.b(5, 7.4, -1.4, 1.4, 38, 41.8), badge)


def bicorne(m):
    """An admiral's cap: high white crown, navy band, gold on the peak."""
    peaked(m, "white", "corv_navy", "gold", "dark", "gold")


def raider(m):
    """Brass rings down the plait and a stripe of red across the eyes."""
    face = P.FLAT & (hz > 33) & (hz < 35) & (m.g == M["orange"])
    H.put(m, face, "war_red")


def visor_up(m):
    """A welding mask swung right up: it lies over her head on its two
    hinges, chin out in front, its dark glass to the ceiling."""
    a = np.radians(76)
    dx, dz = hx + 0.2, hz - 35.4                                    # turned back down to where she wears it
    u = dx * np.cos(a) + dz * np.sin(a)
    w = -dx * np.sin(a) + dz * np.cos(a)
    out = (u > 0) & (np.hypot(np.maximum(u - 2.4, 0), np.maximum(hay - 2.6, 0)) < 3.7) & (hay < 6.2) & (w > -7.6 + np.maximum(hay - 3, 0) * 0.6) & (w < 4.6)
    inn = (np.hypot(np.maximum(u - 2.4, 0), np.maximum(hay - 2.6, 0)) < 2.7) & (hay < 5.3)
    H.put(m, out & ~inn & (u > 1.2), "gunmetal2")
    H.put(m, out & ~inn & (u > 1.2) & ((w < -6.6) | (w > 3.8)), "gunmetal")
    H.put(m, out & (u > 5.2) & (hay < 3) & (w > -1.4) & (w < 1.6), "brass")
    H.put(m, out & (u > 5.2) & (hay < 2.4) & (w > -0.9) & (w < 1.1), "umbra_black")
    band = P.rb(-5.6, 5.6, -5.6, 5.6, 28, 44, 2.4) & (np.abs(hz - 37.4) < 0.7)
    H.put(m, band, "bark2")
    for sg in (1, -1):
        H.put(m, (np.hypot(hx + 0.2, hz - 36.4) < 1.7) & (hy * sg > 5) & (hy * sg < 6.9), "brass")


def scrap_goggles(m):
    """Cutting goggles, on: round brass cups over both eyes, a strap round the back."""
    H.put(m, P.rb(-5.8, 5.8, -5.8, 5.8, 28, 44, 2) & (np.abs(hz - 33.8) < 0.7), "wood_warm2")
    H.put(m, (np.abs(hx - 5.2) < 0.7) & (hay < 1) & (np.abs(hz - 33.8) < 0.6), "brass")
    for sg in (1, -1):
        q = np.hypot(hy - 2.4 * sg, hz - 33.8)
        H.put(m, (q < 2.2) & (hx > 4.2) & (hx < 6.8), "brass")
        H.put(m, (q < 1.5) & (hx > 6) & (hx < 7), "neon_cyan2")


def beret(m):
    """A marine's red beret: a tight black band, the badge standing up over
    one eye, and the rest of it pulled down over the other ear."""
    H.put(m, (hz > 37) & (m.g != 0), None)                          # his hair stays under it
    H.put(m, P.rb(-5.4, 5.4, -5.4, 5.4, 28, 46, 2.4) & (hz > 36.4) & (hz < 37.8), "umbra_black")
    mid = 39.7 + hy * 0.4
    q = ((hx + 0.6) / 6.9) ** 2 + ((hy + 1.6) / 7.6) ** 2 + ((hz - mid) / 2.1) ** 2 < 1
    H.put(m, P.rb(-5.4, 5.4, -5.4, 5.4, 28, 46, 2.4) & (hz > 37.7) & (hz < mid), "war_red2")
    H.put(m, q & (hz > 35.4 + np.maximum(hy + 5.6, 0)), "war_red2")
    H.put(m, q & (hz > mid + 1) & (np.hypot(hx + 0.6, hy + 1.6) < 4.6), "war_red")
    H.put(m, (np.hypot(hx + 0.6, hy + 1.6) < 0.7) & (hz > mid) & (hz < mid + 3), "umbra_black")
    H.put(m, P.b(4.6, 6.8, 1.4, 3.8, 38, 41.2), "umbra_black")
    H.put(m, P.b(5.4, 7.2, 1.8, 3.4, 38.6, 40.8), "gold")
    for y in (-1.6, -0.6):                                          # the two tails of the band, behind
        H.put(m, P.b(-6.8, -5, y - 0.4, y + 0.4, 33.4, 37), "umbra_black")


def crest(m):
    """A band of gold through the hair."""
    q = (P.rb(-8, 8, -8, 8, 28, 46, 3)) & (np.abs(hz - 37.4 - hx * 0.1) < 0.7) & (m.g != 0)
    H.put(m, q, "gold")
    H.put(m, P.b(4.8, 6, -0.9, 0.9, 36.4, 38.6), "helix_glow")


def songs(m):
    phones("neon_pink2", "neon_pink", "gunmetal2")(m)


K.HAIRS.update({"magenta": ("neon_pink2", "umbra_violet"), "iron": ("ter_rego2", "ter_basalt"), "snow": ("white", "ter_rego1")})
FACES = {
    "talbot": (dict(skin="slim", lid="", eyes="teal", nose="straight", mouth="smile", ear="round", brow="straight", hair="captain", colour="snow", detail="lines", extra="glasses"), phones("teal", "lamp_amber", "brass")),
    "holt": (dict(skin="slim", lid="narrow", eyes="ice", nose="straight", mouth="level", ear="round", brow="stern", hair="bob", colour="iron", detail="lines"), bicorne),
    "haldane": (dict(skin="broad", lid="", eyes="green", nose="broad", mouth="grin", ear="round", brow="heavy", hair="viking", colour="ginger", jewel="hoops"), raider),
    "kell": (dict(skin="round", lid="narrow", eyes="amber", nose="straight", mouth="level", ear="round", brow="heavy", hair="buzz", colour="black", detail="hollow", mark="scar"), visor_up),
    "brack": (dict(skin="round", lid="lashes", eyes="blue", nose="button", mouth="smirk", ear="round", brow="heavy", hair="braids", colour="straw", detail="lines", mark="freckles"), scrap_goggles),
    "brandt": (dict(skin="broad", lid="narrow", eyes="dark", nose="broad", mouth="level", ear="round", brow="heavy", hair="crop", colour="ginger", beard="chops", mark="scar"), beret),
    "okafor": (dict(skin="slim", lid="lashes", eyes="honey", nose="broad", mouth="level", ear="round", brow="straight", hair="afro", colour="black", jewel="hoops", paint="gilt"), crest),
    "roake": (dict(skin="slim", lid="lashes", eyes="violet", nose="button", mouth="smirk", ear="round", brow="stern", hair="mohawk", colour="magenta", paint="liner", mark="tattoo", jewel="nosering"), songs),
    "teague": (dict(skin="broad", lid="narrow", eyes="grey", nose="broad", mouth="frown", ear="round", brow="stern", hair="slick", colour="iron", beard="forked", extra="patch"), None),
}


def hood(cloth, shade, glow):
    """A deep hood with nothing in it but two lights."""
    def on(m):
        lean = np.clip(hz - 30, 0, 12) * 0.06                       # the edge hangs forward over the face
        q = P.rb(-6.6, 9, -6.2, 6.2, 24, 42.8, 5) & (hx < 5.6 + lean)
        hole = (np.hypot(hy / 4.4, (hz - 33.6) / 5.4) < 1) & (hx > 0)
        rim = (np.hypot(hy / 5.2, (hz - 33.6) / 6.3) < 1) & (hx > 4.4 + lean)
        m.g[(m.g != 0) & (hx > -9)] = 0
        H.put(m, q, cloth)
        H.put(m, q & rim, shade)
        H.put(m, q & hole, None)
        H.put(m, (np.hypot(hy / 4.6, (hz - 33.6) / 5.6) < 1) & (hx > -1) & (hx < 2.6), "umbra_black")
        for y in (-1.8, 1.8):
            H.put(m, (np.hypot(hy - y, (hz - 32.8) * 1.4) < 1.3) & (hx > 2) & (hx < 4.6), glow)
        H.put(m, P.rod([(-4, 0, 39), (-8, 0, 37), (-9.6, 0, 32)], 2.6, 0.8), cloth)
    return on


def wide_hat(main, band, pin, r=9.8, dent=True):
    """A brimmed hat worn level on the brow, turned up at the sides, the crown pinched."""
    def on(m):
        H.put(m, (hz > 37) & (m.g != 0), None)
        lift = np.clip(hay - 5, 0, 9) ** 1.5 * 0.42
        H.put(m, (np.hypot(hx / r, hy / (r * 0.92)) < 1) & (np.abs(hz - 37.6 - lift) < 0.7), main)
        crown = P.rb(-5.8, 5.8, -5.3, 5.3, 32, 44, 2.2) & (hz > 37)
        if dent:
            crown = crown & ~((hay < 1.3) & (hz > 42.4)) & ~((hx > 3.4) & (hay > 2.6) & (hz > 41.6))
        H.put(m, crown, main)
        H.put(m, P.rb(-6.1, 6.1, -5.6, 5.6, 32, 44, 2.2) & (hz > 38) & (hz < 39.6), band)
        H.put(m, P.b(5.4, 6.8, -1, 1, 37.9, 40), pin)
    return on


def hunter(m):
    wide_hat("umbra_black2", "war_red", "ivory", 10.2)(m)
    H.put(m, P.rb(3, 6, -4.9, 4.9, 32.4, 35.4, 0.6), "umbra_black")
    H.put(m, P.b(5, 6.6, -4.4, 4.4, 33.4, 34.5), "red_glow_dim")


def plumed(m):
    wide_hat("umbra_violet", "gold", "helix_glow", 10.4, False)(m)
    for k in range(3):                                              # three white plumes swept back
        p = [(2, 6 + k * 0.6, 39), (-3, 7.4 + k, 45 + k), (-9 - k, 7 + k * 0.4, 45 - k), (-13 - k, 5.6, 40 - k * 2)]
        H.put(m, P.rod(p, 1.7, 0.8), "white" if k != 1 else "ter_rego1")


def monocle(m):
    """A lit reading glass over one eye, on an arm from behind the ear."""
    r = np.hypot(hy - 2.4, hz - 33.6)
    H.put(m, (r < 2.4) & (hx > 4.4) & (hx < 6), "gold")
    H.put(m, (r < 1.6) & (hx > 5) & (hx < 6.6), "neon_violet")
    H.put(m, (np.abs(hy - 5.4) < 0.6) & (np.abs(hz - 33.8) < 0.6) & (hx > -1) & (hx < 5.4), "gold")


def circle(m):
    """A gold circlet on the brow with seven short points."""
    for i in range(7):
        a = 2 * np.pi * i / 7.0
        x, y = 5.7 * np.cos(a), 5.7 * np.sin(a)
        h = 43.6 if i == 0 else 41.4
        H.put(m, (np.hypot(hx - x, hy - y) < 1.5 - np.clip(hz - 38, 0, 9) * 0.2) & (hz > 37) & (hz < h), "gold")
    H.put(m, P.rb(-6, 6, -6, 6, 28, 46, 2.4) & (hz > 36.8) & (hz < 38.4), "gold")
    H.put(m, P.b(5.6, 7, -0.9, 0.9, 37, 39.4), "war_red")


def shades(m):
    for sg in (1, -1):
        H.put(m, (np.hypot(hy - 2.4 * sg, hz - 33.7) < 2) & (hx > 4.5) & (hx < 5.8), "gold")
        H.put(m, (np.hypot(hy - 2.4 * sg, hz - 33.7) < 1.5) & (hx > 4.9) & (hx < 6.2), "atlas_green")
    H.put(m, P.b(4.5, 5.6, -0.8, 0.8, 33.8, 34.6), "gold")


def headwrap(m):
    """A tall wrap in her own orange, a gold band at the brow, all the hair up in it."""
    H.put(m, (hz > 36.4) & (m.g != 0), None)
    lean = -(hz - 37) * 0.22                                        # it leans back
    r = np.hypot((hx - lean) / 1.05, hy)
    H.put(m, (hz > 36) & (hz < 47) & (r < 6.4 + 0.9 * np.sin((hz - 36) * 0.55) - np.clip(hz - 43, 0, 9) * 0.9), "fabric_rust")
    H.put(m, (m.g == M["fabric_rust"]) & (np.floor((hz + hy * 0.7 + 40) / 2) % 3 == 0), "rust2")
    H.put(m, (hz > 36) & (hz < 37.6) & (r < 6.6), "gold")


def straw_hat(m):
    wide_hat("ter_sand", "atlas_green2", "ter_flower", r=9.4, dent=False)(m)
    for i in range(3):                                              # what grows in the garden, in the band
        H.put(m, np.sqrt((hx - 4.6) ** 2 + (hy - 3 + i * 2.2) ** 2 + (hz - 39.8) ** 2) < 1.3, ("ter_flower", "white", "ter_flower")[i])


def lamp_hat(shell, brim, lamp="lamp_white"):
    def on(m):
        H.put(m, P.dome(0.2, 37, 41.4, 3), shell)
        H.put(m, (((hx - 0.6) / 8.4) ** 2 + (hy / 7.4) ** 2 < 1) & (hz > 36.6) & (hz < 37.8), brim)
        H.put(m, P.dome(0.7, 37.6, 41.4, 3) & (hay < 0.9), brim)
        H.put(m, (np.hypot(hy, hz - 39.8) < 2) & (hx > 5) & (hx < 8.6), "gunmetal2")
        H.put(m, (np.hypot(hy, hz - 39.8) < 1.4) & (hx > 7) & (hx < 9), lamp)
    return on


def police_cap(m):
    peaked(m, "umbra_black2", "umbra_black", "steel", "dark", "steel")
    sq = (np.floor(np.arctan2(hy, hx) * 7) + np.floor(hz)) % 2 == 0
    H.put(m, sq & (hz > 38) & (hz < 39.4) & (m.g == M["umbra_black"]), "white")


def ear_hat(m):
    """A trapper's hat: fur turned up at the front, the flaps down over both ears."""
    H.put(m, (hz > 37) & (m.g != 0), None)
    H.put(m, P.rb(-5.9, 5.9, -5.9, 5.9, 30, 43, 4) & (hz > 36.6), "wood_warm2")
    tuft = np.floor((hx + hy + hz + 60) / 1.6) % 3 == 1
    fur = (P.rb(-6.8, 6.8, -6.8, 6.8, 30, 46, 2.8) & (hz > 36.4) & (hz < 40)) | ((hay > 4.6) & (hay < 6.8) & (np.abs(hx + 0.6) < 2.8) & (hz > 30.4) & (hz < 38))
    H.put(m, fur, "white")
    H.put(m, fur & tuft, "ter_rego1")
    H.put(m, P.b(6, 7.4, -1, 1, 37.2, 39.4), "brass")


def bandage(m):
    """Wound round the brow under the fringe, stained over one eye."""
    H.put(m, P.rb(-6.6, 6.6, -6.6, 6.6, 28, 46, 2.4) & (np.abs(hz - 36.6 - hy * 0.16) < 1.2) & ((m.g != 0) | P.rb(-5.2, 5.2, -5.2, 5.2, 28, 46, 2)), "white")
    H.put(m, P.rb(-6.8, 6.8, -6.6, 6.6, 28, 46, 2.4) & (np.hypot(hy - 2.6, hz - 37) < 1.2) & (hx > 3.8) & (m.g != 0), "war_red2")


def pencil(m):
    phones("white", "teal", "teal")(m)


def beanie(m):
    """A knitted hat, turned up, pulled over his ears."""
    H.put(m, (hz > 36.6) & (m.g != 0), None)
    H.put(m, P.rb(-5.7, 5.7, -5.7, 5.7, 28, 42.6, 3.4) & (hz > 36), "war_red2")
    turn = P.rb(-6.3, 6.3, -6.3, 6.3, 28, 46, 2.8) & (hz > 36) & (hz < 38.8)
    H.put(m, turn, "war_red")
    H.put(m, turn & (np.floor(np.arctan2(hy, hx) * 7) % 2 == 0), "war_red2")
    H.put(m, np.hypot(np.hypot(hx, hy), hz - 43) < 1.7, "fabric_oat")


def eyeshade(m):
    """A clerk's green visor on its band."""
    H.put(m, P.rb(-5.9, 5.9, -5.9, 5.9, 28, 46, 2.6) & (hz > 36.6) & (hz < 38.4), "corv_navy")
    r = np.hypot(hx / 9.4, hy / 6.8)
    H.put(m, (hx > 4) & (r < 1) & (np.abs(hz - 37.4 + (hx - 4) * 0.22) < 0.7), "atlas_green")
    H.put(m, (hx > 4) & (r < 1) & (r > 0.88) & (np.abs(hz - 37.4 + (hx - 4) * 0.22) < 0.8), "atlas_green2")
    H.put(m, (np.hypot(hx - 1, hz - 34.5) < 0.9) & (hy > 5) & (hy < 6.6), "opt_yellow")


def mirror(m):
    """A surgeon's lamp on its band, pushed up on her forehead."""
    H.put(m, P.rb(-5.4, 5.4, -5.4, 5.4, 28, 46, 2.6) & (hz > 37.6) & (hz < 38.8), "gunmetal")
    H.put(m, (hx > 4.4) & (hx < 7.4) & (np.hypot(hy, hz - 39.4) < 2.5), "steel")
    H.put(m, (hx > 6.4) & (hx < 7.8) & (np.hypot(hy, hz - 39.4) < 1.6), "lamp_white")


def warden_cap(m):
    peaked(m, "gunmetal", "hazard", "white", "dark", "lamp_amber")


K.HAIRS.update({"rose": ("neon_pink2", "umbra_violet"), "platinum": ("ter_dust", "fabric_oat2")})
FACES.update({
    "averill": (dict(skin="slim", lid="narrow", eyes="ice", nose="straight", mouth="smirk", ear="round", brow="heavy", hair="sidebraid", colour="white", detail="lines", extra="patch"), None),
    "abara": (dict(skin="slim", lid="lashes", eyes="brown", nose="broad", mouth="smile", ear="round", brow="straight", hair="buzz", colour="black", detail="lines", jewel="hoops"), headwrap),
    "quayle": (dict(skin="round", lid="", eyes="moss", nose="button", mouth="level", ear="round", brow="heavy", hair="sidebraid", colour="ginger", detail="tired", mark="freckles"), straw_hat),
    "pip": (dict(skin="round", lid="", eyes="moss", nose="button", mouth="grin", ear="round", brow="straight", hair="shag", colour="ginger", mark="freckles"), None),
    "sorrel": (dict(skin="slim", lid="narrow", eyes="violet", nose="straight", mouth="frown", ear="round", brow="straight", hair="tonsure", colour="white", beard="long", detail="lines"), monocle),
    "vosk": (dict(skin="broad", lid="narrow", eyes="amber", nose="straight", mouth="smirk", ear="round", brow="stern", hair="slick", colour="white", mark="claw", detail="lines"), circle),
    "marr": (dict(skin="slim", lid="", eyes="grey", nose="straight", mouth="level", ear="round", brow="stern", hair="sidebraid", colour="platinum"), hunter),
    "crowe": (dict(skin="slim", lid="lashes", eyes="green", nose="button", mouth="goldtooth", ear="round", brow="straight", hair="undercut", colour="black", jewel="hoops", paint="redlip"), shades),
    "lamplighter": (dict(skin="round", lid="", eyes="dark", nose="straight", mouth="level", hair="", colour="black"), hood("umbra_black", "opt_yellow2", "lamp_amber")),
    "merriweather": (dict(skin="round", lid="", eyes="ice", nose="broad", mouth="smile", ear="round", brow="heavy", hair="braids", colour="white", detail="lines"), ear_hat),
    "tarrant": (dict(skin="broad", lid="", eyes="brown", nose="broad", mouth="level", ear="round", brow="heavy", hair="", colour="ginger", beard="long", detail="lines"), lamp_hat("brass", "rust2", "lamp_amber")),
    "tobin": (dict(skin="round", lid="", eyes="brown", nose="button", mouth="frown", ear="round", brow="straight", hair="shag", colour="chestnut", beard="stubble", detail="tired", mark="freckles"), beanie),
    "corran": (dict(skin="slim", lid="", eyes="blue", nose="straight", mouth="smile", ear="round", brow="straight", hair="long", colour="dark", beard="tash", jewel="stud"), plumed),
    "halloran": (dict(skin="broad", lid="narrow", eyes="ice", nose="broad", mouth="frown", ear="round", brow="stern", hair="crop", colour="grey", beard="tash", detail="lines"), police_cap),
    "fenn": (dict(skin="round", lid="", eyes="hazel", nose="straight", mouth="level", ear="round", brow="straight", hair="", colour="dark", beard="short", detail="hollow"), lamp_hat("copper", "gunmetal2")),
    "shaw": (dict(skin="broad", lid="narrow", eyes="dark", nose="broad", mouth="smirk", ear="round", brow="heavy", hair="slick", colour="dark", beard="goatee"), wide_hat("fabric_oat", "war_red2", "gold")),
    "voll": (dict(skin="slim", lid="", eyes="moss", nose="button", mouth="level", ear="round", brow="straight", hair="shag", colour="blond", detail="tired", mark="kohl"), bandage),
    "lund": (dict(skin="round", lid="lashes", eyes="teal", nose="button", mouth="grin", ear="round", brow="straight", hair="spacebuns", colour="rose", mark="freckles"), pencil),
    "penrose": (dict(skin="slim", lid="", eyes="blue", nose="straight", mouth="smile", ear="round", brow="straight", hair="bun", colour="white", detail="lines", extra="glasses", paint="redlip"), eyeshade),
    "sloane": (dict(skin="slim", lid="narrow", eyes="grey", nose="straight", mouth="level", ear="round", brow="stern", hair="crop", colour="iron", detail="lines", mark="scar"), mirror),
    "morrow": (dict(skin="slim", lid="narrow", eyes="hazel", nose="straight", mouth="smirk", ear="round", brow="slit", hair="slick", colour="black", beard="goatee"), warden_cap),
})


# --------------------------------------------------------------- the Oruun


def solune(pose):
    """The envoy: ivory and gold where other singers wear indigo, and a ring
    of light carried upright behind her head."""
    m = O.body("singer", pose)
    f = F.figure(pose)
    dz = -float(f.drop)
    for a, b in (("oru_indigo", "ivory"), ("oru_indigo2", "ivory2"), ("fabric_oat", "white"), ("fabric_oat2", "ivory2"), ("oru_plum", "gold2")):
        m.g[m.g == M[a]] = M[b]
    r = np.hypot(Y, Z - 37 - dz)
    put(m, (X > -9) & (X < -7.4) & (r < 12.4) & (r > 10.6), "gold")
    put(m, (X > -9.6) & (X < -7) & (np.abs(r - 11.5) < 1.7) & (np.floor(np.arctan2(Z - 37 - dz, Y) / (np.pi / 4) + 0.5) * (np.pi / 4) - np.arctan2(Z - 37 - dz, Y) < 0.12) & (np.floor(np.arctan2(Z - 37 - dz, Y) / (np.pi / 4) + 0.5) * (np.pi / 4) - np.arctan2(Z - 37 - dz, Y) > -0.12), "oru_glow")
    put(m, (X > -9) & (X < -6) & (AY < 1) & (Z > 18 + dz) & (Z < 26 + dz), "gold")
    return m


def ilu(pose):
    """Eleven years old, in a grown-up's yellow raincoat, with Talbot's recorder."""
    m = O.body("kin", pose)
    f = F.figure(pose)
    dz = -float(f.drop)
    for a, b in (("oru_plum", "opt_yellow"), ("oru_plum2", "opt_yellow2"), ("oru_indigo", "opt_yellow"), ("oru_orchid", "opt_yellow2"), ("oru_pale", "teal"), ("gold", "teal")):
        m.g[m.g == M[a]] = M[b]
    S.rbox(m, 6, -4, 16 + dz, 10, 4, 22 + dz, "gunmetal")
    for y in (-2, 2):
        put(m, (X > 9) & (X < 10.6) & (np.hypot(Y - y, Z - 19.4 - dz) < 1.6), "oru_glow")
    seg(m, (6.6, 4, 22 + dz), (4, 6, 27 + dz), 0.6, "teal")
    seg(m, (6.6, -4, 22 + dz), (4, -6, 27 + dz), 0.6, "teal")
    q = (((X + 7) / 4.4) ** 2 + (Y / 6.4) ** 2 + ((Z - 26 - dz) / 4) ** 2 < 1) & (X < -4)      # the hood, down
    put(m, q, "opt_yellow2")
    return m


O.HEADS["solune"] = ("oru_pale", "oru_lilac", "gold", "crown", "calm", ("rings", "chain", "brow", "circlet"))
O.HEADS["ilu"] = ("oru_orchid", "oru_plum", "oru_pale", "short", "open", ("freckles",))
def auren(pose):
    """The singer of the Listening Room: plum robes, and a harp of gold pipes on the back."""
    m = O.body("singer", pose)
    f = F.figure(pose)
    dz = -float(f.drop)
    for a, b in (("oru_indigo", "oru_plum"), ("oru_indigo2", "oru_plum2"), ("fabric_oat", "oru_orchid"), ("fabric_oat2", "oru_plum")):
        m.g[m.g == M[a]] = M[b]
    for i in range(7):                                              # pipes, longest in the middle
        y = (i - 3) * 2.9
        top = 45 - abs(i - 3) * 3.4 + dz
        put(m, (np.hypot(X + 8.4, Y - y) < 1.15) & (Z > 16 + dz) & (Z < top), "gold")
        put(m, (np.hypot(X + 8.4, Y - y) < 1.15) & (Z > top - 1.6) & (Z < top), "oru_glow")
    put(m, (np.abs(X + 7.4) < 1) & (AY < 10) & (np.abs(Z - 21 - dz) < 1), "gold2")
    return m


def marune(pose):
    """Held one note for thirty years: pale rags, and the ship's red roots still on her."""
    m = O.body("singer", pose)
    f = F.figure(pose)
    dz = -float(f.drop)
    for a, b in (("oru_indigo", "ter_rego2"), ("oru_indigo2", "ter_basalt"), ("fabric_oat", "ter_rego1"), ("fabric_oat2", "ter_rego2"), ("gold", "oru_pale"), ("oru_plum", "ter_rego2")):
        m.g[m.g == M[a]] = M[b]
    ragged = (Z < 5 + np.floor(np.arctan2(Y, X) * 4) % 3 * 1.8) & (np.hypot(X, Y) > 5.4)
    m.g[ragged] = 0
    for i in range(6):                                              # roots, over the shoulders and down
        a = -2.2 + i * 0.88
        x, y = 7.2 * np.cos(a), 8.8 * np.sin(a)
        seg(m, (x * 0.6, y * 0.7, 28 + dz), (x, y, 21 + dz), 0.9, "war_red2")
        seg(m, (x, y, 21 + dz), (x * 1.12, y * 1.05, 9 + (i % 3) * 3 + dz), 0.7, "red_dark")
        put(m, np.sqrt((X - x) ** 2 + (Y - y) ** 2 + (Z - 21 - dz) ** 2) < 1.2, "red_glow_dim")
    return m


O.HEADS["auren"] = ("oru_lilac", "oru_lilac2", "gold", "long", "calm", ("rings", "chain", "stud"))
O.HEADS["marune"] = ("oru_pale", "oru_lilac", "white", "bound", "calm", ("brow",))
ORUUN = {"solune": solune, "ilu": ilu, "auren": auren, "marune": marune}


def ilu_head():
    m = O.head("ilu")
    full = H.model()
    K._layer(full, m)
    phones("teal", "oru_glow", "gunmetal2")(full)
    full.g[K.collar() & (full.g == 0)] = K.MASK
    return H.crop(full, body=True)


# ------------------------------------------------------------------ models

MODELS = {}
for _k in FACES:
    for _p in STAND + (WALK + LAST if _k in MOVERS else ()):
        MODELS["vx_folk_c_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: K.crop(own(K.dress("c_" + k, p), k)))
    for _p in ARMS + (WALK + ("rifle", "up", "bound") if _k in MOVERS else ()):
        MODELS["vx_folk_c_%s_a_%s" % (_k, _p)] = (lambda k=_k, p=_p: K.crop(own(K.sleeves("c_" + k, p), k)))
    for _p in ("fall1", "down") if _k in MOVERS else ():
        MODELS["vx_folk_c_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: fallen(k, p))
    MODELS["vx_folk_head_c_" + _k] = (lambda k=_k: K.made(FACES[k][0], over=FACES[k][1]))
for _k in ORUUN:
    for _p in ARMS + (("sit",) if _k == "auren" else ()):
        MODELS["vx_chr_oruun_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: ORUUN[k](p))
for _k in ("solune", "auren", "marune"):
    MODELS["vx_chr_oruun_head_" + _k] = (lambda k=_k: O.head(k))
MODELS["vx_chr_oruun_head_ilu"] = ilu_head


def own(m, k):
    """No live colour on their clothes: a shoulder's stripe takes its trim."""
    trim = K.PADS.get("c_" + k, (0, 0, "gunmetal", "gunmetal2", "steel2"))[4]
    m.g[(m.g == M["orange"]) | (m.g == M["orange2"])] = M[trim]
    return m


def fallen(k, how):
    """Down on the floor, in one piece, skin and all."""
    pose, deg, sag = A.FALLS[how]
    g = own(K.dress("c_" + k, pose), k).g.copy()
    h = K.made(FACES[k][0], over=FACES[k][1])
    h = A._half(h)
    h = np.where(h == M["orange"], M["ter_path"], np.where(h == M["orange2"], M["wood_warm"], h))
    for part in (K._solid(own(K.sleeves("c_" + k, pose), k).g), h):
        g[part != 0] = part[part != 0]
    return A.tip(g, deg, sag)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = [n for n in MODELS if not want or any(n.startswith(w) for w in want)]
    for n in todo:
        MODELS[n]().export(n, blend=False, preview=False)
    print("built", len(todo))


if __name__ == "__main__":
    main()
