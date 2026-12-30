"""Galaxy at Large: FOLK, everyone on foot who isn't you or an enemy: crowds,
shopkeepers, dock crew, engineers, medics, officers, prisoners. Run from the
repo root:

    python3 art/voxel/pipeline/folk.py [names or prefixes...]

A person is three models, put together by godot/src/onfoot/folk.gd:
  vx_folk_<job>_<legs>       boots to collar in one piece, no arms: idle, the
                             four walk frames, sit, kneel
  vx_folk_<job>_a_<arms>     the sleeves in one arm pose, with whatever the
                             hands hold (mug, slate, box)
  vx_folk_<job>_<fall1|down>  FALLERS, hurt: the whole person on the floor
  vx_folk_head_<n>           a whole head: face, hair, beard, jewellery, hat

So any arm pose goes with any legs, and heads turn on their own. Arms and
heads are made standing; on a seat or a knee folk.gd lowers them.

Colours: "orange" / "orange2" is each model's one live colour. On a body and
its arms that is the cloth, on a head it is the skin, both picked from the
wardrobe in folk.gd CLOTH and SKIN (voxel.gd cloth()), so one model does for
many people.

Dressing somebody else (another people, a new job): add a GARB entry, or call
dress(job, legs) and sleeves(job, arms, hand="<material>") for the grids.
The lists GARB, GROUPS and HEADS match folk.gd: test_folk checks them.
"""
import functools
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import faces as P  # noqa: E402
import heads as H  # noqa: E402
import looks as L  # noqa: E402
import suits as S  # noqa: E402
import actions as A  # noqa: E402
import voxlib as V  # noqa: E402
from faces import dome  # noqa: E402
from figure import X, Y, Z, figure, put  # noqa: E402

M = V.M
MASK = S.MASK
AY = np.abs(Y)
LEGS = ("idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "kneel")
BASE = ("idle", "walk0", "walk0h", "walk1", "walk1h", "sit")
CHAT = ("talk0", "talk1", "fold", "hips", "drink0", "drink1", "slate0", "slate1", "lean", "eat0", "eat1")
SERVE = ("wave0", "wave1", "point", "clasp")
MOOD = ("cheer", "hup", "clap0", "clap1", "pump0", "pump1", "thump", "shrug", "salute")     # whoever keeps a shop (stations/shopkeep.gd)
# what they do at the counter while nobody needs them: folk.gd CRAFTS
CRAFT = {"armourer": ("clean0", "clean1", "polish0", "polish1"), "chef": ("stir0", "stir1"), "barkeep": ("wipe0", "wipe1"),
         "engineer": ("tinker0", "tinker1"), "medic": ("mix0", "mix1")}
KEEPERS = ("chef", "barkeep", "vendor", "armourer", "clerk", "medic", "officer", "engineer", "coat")
WORK = ("work0", "work1", "type0", "type1", "carry", "bound")
LABOUR = ("dig0", "dig1", "hammer0", "hammer1", "reach0", "reach1")      # an outpost's trades (planets/town_day.gd)
# what your crew do about the ship (godot/src/stations/crew_chores.gd), in anything
# they wear (crew_gen.gd JOBS and SPECIAL)
CHORES = ("sweep0", "sweep1", "rub0", "rub1", "water", "carry", "cards0", "cards1", "work0", "work1")
CREW = ("pilot", "bomber", "racer", "jacket", "dockhand", "engineer", "overalls", "medic", "coat", "chef", "flannel", "barkeep", "hoodie", "vendor", "blazer", "clerk", "poncho")
# what people do for pleasure (godot/src/onfoot/pastimes.gd CAST), by who does it
_CLAP = ("clap0", "clap1", "cheer", "hup")
PASTIMES = {"hoodie": ("strum0", "strum1") + _CLAP, "poncho": ("strum0", "strum1", "brush0", "brush1"), "racer": ("ease0", "ease1", "ease2") + _CLAP,
            "bomber": ("ease0", "ease1", "ease2", "photo"), "flannel": _CLAP, "jacket": ("photo", "wave0", "wave1") + _CLAP, "coat": ("brush0", "brush1")}
# a dart drawn back and thrown (godot/src/arcade/darts.gd WEAR): the regulars who play
BAR = ("swing0", "swing1")
PLAYERS = ("dockhand", "flannel", "jacket", "pilot")
TOWN = ("jacket", "coat", "hoodie", "bomber", "puffer", "flannel", "blazer", "racer", "poncho", "overalls", "kaftan")

# ----------------------------------------------------------------- the jobs
# look: a garment and trousers from looks.py; else a garment of its own:
#   shirt, sleeve (and its shade), cuff, hand: materials; legs: (main, shade);
#   boots: (kind, main, cuff); roll: sleeves rolled to the elbow
GARB = {
    # townsfolk and travellers
    "jacket": dict(look=("jacket", "jeans")),
    "coat": dict(look=("coat", "slacks")),
    "hoodie": dict(look=("hoodie", "cargos")),
    "bomber": dict(look=("bomber", "track")),
    "puffer": dict(look=("puffer", "jeans")),
    "flannel": dict(look=("flannel", "cargos")),
    "blazer": dict(look=("blazer", "slacks")),
    "racer": dict(look=("racer", "track")),
    "poncho": dict(look=("poncho", "cargos")),
    "overalls": dict(look=("overalls", "jeans")),
    "kaftan": dict(shirt="orange", sleeve=("orange", "orange2"), cuff="gold", hand="wood_warm2", legs=("gunmetal2", "dark"), boots=("cuff", "wood_warm2", "wood_warm")),
    # people at work
    "dockhand": dict(shirt="gunmetal", sleeve=("gunmetal", "gunmetal2"), cuff="hazard", hand="wood_warm2", legs=("opt_iron2", "dark"), boots=("cuff", "wood_warm2", "wood_warm")),
    "engineer": dict(shirt="orange", sleeve=("orange", "orange2"), cuff="gunmetal2", hand="gunmetal2", legs=("orange", "orange2"), boots=("tall", "gunmetal2", "steel2")),
    "medic": dict(shirt="helix_white", sleeve=("helix_white", "helix_white2"), cuff="helix_cyan", hand="helix_cyan", legs=("teal2", "gunmetal2"), boots=("tall", "helix_white2", "steel2")),
    "chef": dict(shirt="white", sleeve=("white", "white2"), cuff="orange", hand="ivory2", legs=("gunmetal", "gunmetal2"), boots=("tall", "dark", "gunmetal")),
    "barkeep": dict(shirt="ivory", sleeve=("ivory", "ivory2"), cuff="ivory2", hand="wood_warm2", legs=("gunmetal2", "dark"), boots=("cuff", "wood_warm2", "wood_warm"), roll=True),
    "vendor": dict(shirt="fabric_oat", sleeve=("fabric_oat", "fabric_oat2"), cuff="fabric_oat2", hand="wood_warm2", legs=("bark", "bark2"), boots=("cuff", "wood_warm2", "wood_warm"), roll=True),
    "armourer": dict(shirt="gunmetal", sleeve=("gunmetal", "gunmetal2"), cuff="wood_warm", hand="wood_warm2", legs=("gunmetal2", "dark"), boots=("tall", "gunmetal2", "brass")),
    "clerk": dict(shirt="gunmetal2", sleeve=("gunmetal2", "dark"), cuff="orange", hand="white2", legs=("gunmetal2", "dark"), boots=("tall", "dark", "orange")),
    "officer": dict(shirt="corv_navy", sleeve=("corv_navy", "corv_navy2"), cuff="teal", hand="dark", legs=("corv_navy2", "dark"), boots=("tall", "dark", "gunmetal")),
    "pilot": dict(shirt="orange", sleeve=("orange", "orange2"), cuff="gunmetal2", hand="dark", legs=("orange", "orange2"), boots=("tall", "dark", "gunmetal")),
    "inmate": dict(shirt="orange", sleeve=("orange", "orange2"), cuff="orange2", hand="bark", legs=("orange", "orange2"), boots=("flat", "gunmetal2", "gunmetal")),
    "cleaner": dict(shirt="orange", sleeve=("orange", "orange2"), cuff="opt_yellow2", hand="opt_yellow", legs=("gunmetal", "gunmetal2"), boots=("tall", "opt_yellow", "opt_yellow2"), roll=True),
    "attendant": dict(shirt="gunmetal", sleeve=("gunmetal", "gunmetal2"), cuff="orange", hand="white2", legs=("gunmetal2", "dark"), boots=("tall", "dark", "orange")),
}
JOBS = tuple(GARB)                # cast.py adds the story's people to GARB later
# the hard pieces of a job, in the shapes the armour uses (suits.py _pad): the
# left and right shoulder, their colour, its shade and the edge
PADS = {
    "dockhand": ("loader", "loader", "opt_yellow", "opt_yellow2", "gunmetal2"),
    "engineer": ("plate", "cap", "gunmetal", "gunmetal2", "hazard"),
    "medic": ("cap", "cap", "helix_white", "helix_white2", "war_red"),
    "armourer": ("plate", "spike", "steel2", "gunmetal2", "brass"),
    "officer": ("plate", "plate", "corv_navy", "gunmetal2", "teal"),
    "pilot": ("cap", "cap", "gunmetal", "gunmetal2", "orange"),
}
# plate down the back of the forearm: (colour, edge)
BRACERS = {"dockhand": ("opt_iron", "hazard"), "engineer": ("gunmetal", "hazard"), "medic": ("helix_white", "helix_cyan"), "officer": ("gunmetal", "teal"),
           "pilot": ("gunmetal", "steel2"), "armourer": ("wood_warm2", "brass")}
# plate on the shin and knee: (colour, edge)
GREAVES = {"dockhand": ("opt_iron", "opt_yellow"), "engineer": ("gunmetal", "hazard"), "officer": ("gunmetal", "teal"), "pilot": ("gunmetal", "steel2"),
           "medic": ("helix_white", "helix_cyan")}
# who can be hurt (your crew, marines, people you rescue), and who carries a gun
# (the town clothes in both lists are what a city's gangs wear: street_jobs.gd)
FALLERS = ("dockhand", "engineer", "medic", "officer", "pilot", "jacket", "hoodie", "coat", "bomber", "racer", "inmate")
ARMED = ("officer", "pilot", "dockhand", "jacket", "hoodie", "coat", "bomber", "racer", "inmate")
# which arm poses each job is made in, on top of BASE and CHAT
GROUPS = {
    "dockhand": WORK + LABOUR, "engineer": WORK + SERVE + LABOUR, "medic": WORK + SERVE, "officer": WORK + SERVE, "pilot": WORK, "inmate": WORK,
    "chef": SERVE + ("work0", "work1", "type0", "type1"), "barkeep": SERVE + ("type0", "type1"), "vendor": SERVE + ("type0", "type1", "carry"),
    "armourer": SERVE + ("type0", "type1"), "clerk": SERVE + ("type0", "type1"),
    "jacket": ("bound", "work1"), "hoodie": ("bound", "work1"), "flannel": WORK + LABOUR, "overalls": WORK + LABOUR,
    "cleaner": ("sweep0", "sweep1", "wave0", "wave1", "carry"), "attendant": SERVE + ("sign0", "sign1", "type0", "type1", "carry"),
    "coat": SERVE + ("type0", "type1"),             # keeps the shop nobody mentions
}


def poses(job):
    return BASE + CHAT + GROUPS.get(job, ()) + (("rifle",) if job in ARMED else ()) \
        + (MOOD + CRAFT.get(job, ()) if job in KEEPERS else ()) + (CHORES if job in CREW else ()) \
        + (BAR if job in PLAYERS else ()) + PASTIMES.get(job, ()) + (("bag",) if job in TOWN else ()) + (("torch",) if job == "officer" else ())


# ----------------------------------------------------------------- garments


def _open(m, f, half, shirt, z0=15, z1=28):
    """Open the top layer down the front to show a shirt."""
    put(m, f.torso(z0, z1, g=2, x0=3) & (AY < half) & (X > 4), 0)
    put(m, f.torso(z0, z1, g=1, x0=0) & (AY < half) & (X > 3) & (X < 4), shirt)


def _apron(m, f, mat, edge, z0=4, top=24, w=4.5):
    """An apron: a bib on straps, a skirt that hangs clear of the knees."""
    fl = np.clip((15 - Z) / 11.0, 0, 1)
    skirt = (X > 3.4 + 1.6 * fl) & (X < 4.6 + 1.6 * fl) & (AY < w + 1 + fl) & (Z > z0) & (Z < 15)
    put(m, skirt, mat)
    put(m, skirt & (Z < z0 + 1), edge)
    put(m, f.torso(13, 17, g=1.99, x0=2.5) & (AY < w + 1.5), mat)
    put(m, f.torso(16, top, g=2, x0=4, y0=-w, y1=w), mat)
    put(m, f.torso(top - 1, top, g=2, x0=4, y0=-w, y1=w), edge)
    put(m, f.torso(top, 28, g=1) & (np.abs(AY - 3.5) < 0.6), edge)
    put(m, f.torso(15, 16, g=1), edge)
    m.box(-6, -1, 14, -4, 2, 17, edge)                              # tied behind


def _rope(m, f, mat):
    put(m, f.torso(26, 28, g=1), mat)


def _top(job, m, f):
    """What goes over the shirt."""
    if "top" in GARB[job]:                       # someone with clothes of their own (cast.py)
        GARB[job]["top"](m, f)
        return
    T = f.torso
    sym, box = S.sym, m.box
    if job == "kaftan":
        fl = np.clip((22 - Z) / 19.0, 0, 1)
        hem = ((np.abs(X) / (4.4 + 2.4 * fl)) ** 3 + (AY / (6.0 + 1.8 * fl)) ** 3 < 1) & (Z > 3) & (Z < 22)
        put(m, hem, "orange")
        put(m, hem & (np.floor(np.arctan2(Y, X) * 6) % 3 == 0) & (Z < 14), "orange2")
        put(m, hem & (Z < 5), "gold")
        put(m, hem & (X > 2) & (AY < 1), "ivory")
        put(m, T(20, 27, g=1), "orange")
        S.sash(m, f, g=2, mat="ivory", mat2="ivory2")
        shawl = ((np.abs(X) / 5.6) ** 3 + (AY / 7.6) ** 3 < 1) & (Z > 22 + AY * 0.35) & (Z < 28)
        put(m, shawl, "ivory2")
        put(m, shawl & (Z < 23.4 + AY * 0.35), "gold")
        box(5, -1, 24, 7, 1, 26, "gold")
        box(6, 0, 25, 7, 1, 26, "cyan_dim")
    elif job == "dockhand":                      # hi-vis vest, radio, lashing straps
        put(m, T(15, 27, g=1), "opt_yellow")
        _open(m, f, 1.2, "gunmetal")
        for z in (17, 22):
            put(m, T(z, z + 1, g=1), "stencil", only_solid=True)
        put(m, T(17, 27, g=1) & (np.abs(AY - 3.5) < 0.6), "stencil", only_solid=True)
        S.belt(m, f, mat="wood_warm2", buckle="steel")
        put(m, T(13, 14, g=1), "orange")
        for y in (-3, 3):                                           # a lifting frame: two rams up the back, a crossbar
            put(m, (np.abs(X + 6.5) < 1) & (np.abs(Y - y) < 1) & (Z > 14) & (Z < 28), "opt_iron")
            put(m, (np.abs(X + 6.5) < 1) & (np.abs(Y - y) < 1) & (Z > 20) & (Z < 25), "steel")
        box(-8, -5, 25, -5, 5, 27, "opt_yellow2")
        box(-8, -2, 16, -5, 2, 22, "gunmetal")
        box(-8.9, -1, 18, -8, 1, 20, "lamp_amber")
        box(4, 3, 23, 6, 5, 26, "gunmetal2")
        box(5, 4, 26, 6, 5, 29, "dark")
        box(5, 3, 24, 7, 4, 25, "lamp_green")
        S.seg(m, (5, -6, 13), (6, -7, 9), 1.0, "opt_iron")          # a cargo hook
        S.seg(m, (6, -7, 9), (8, -7, 9), 0.9, "steel")
    elif job == "engineer":                      # coveralls, harness, tools, a cable coil
        put(m, T(14, 27, g=1), "orange")
        put(m, T(16, 27, g=1, x0=4, y0=-0.6, y1=0.6), "gunmetal2")
        put(m, T(17, 27, g=1) & (np.abs(AY - 4) < 1), "gunmetal")
        put(m, T(21, 22, g=1), "stencil")
        S.belt(m, f, mat="wood_warm2", buckle="steel")
        box(5, 2, 9, 6, 3, 15, "steel")                             # spanner
        box(5, 1, 8, 6, 4, 9, "steel")
        box(5, -4, 10, 6, -3, 14, "hazard")                         # driver
        S.rbox(m, -8, -4, 16, -5, 4, 26, "gunmetal")                # pack
        box(-9, -3, 18, -8, 3, 24, "steel2")
        r = np.hypot(Y, Z - 21)
        put(m, (X < -8) & (X > -10) & (r < 3.4) & (r > 1.6), "copper")
        box(-7, 3, 26, -6, 4, 32, "dark")
        box(-7, 3, 32, -6, 4, 33, "lamp_amber")
        box(5, 3, 23, 6, 5, 25, "cyan_dim")
        box(-7, -4, 27, -5, -2, 30, "steel2")                       # a second bottle, a welder's tip on its hook
        box(-7, -4, 30, -5, -2, 31, "hazard")
        S.seg(m, (1, 6, 15), (1, 6.6, 9), 0.9, "gunmetal2")
        S.seg(m, (1, 6.6, 9), (2.6, 6.6, 7), 0.7, "copper")
        put(m, T(24, 27, g=2, x0=2, gy=1) & (AY > 1.6) & (AY < 5), "gunmetal")
        put(m, T(24, 25, g=2, x0=2, gy=1) & (AY > 1.6) & (AY < 5), "hazard")
        S.collar(m, "orange2", "gunmetal2", z1=29)
    elif job == "medic":                         # white coat, red cross, bag, scanner
        put(m, T(14, 27, g=1), "helix_white")
        S.tails(m, "helix_white", "helix_white2", z0=6)
        _open(m, f, 1.6, "teal")
        sym(m, 5, 1, 19, 5.9, 3, 27, "helix_white2")
        for x0, x1 in ((5, 6), (-6, -5)):
            c = 3.5 if x0 > 0 else 0.0
            a = 1.6 if x0 > 0 else 3.0
            put(m, (X > x0) & (X < x1) & (((np.abs(Y - c) < a) & (np.abs(Z - 23) < a / 3)) | ((np.abs(Y - c) < a / 3) & (np.abs(Z - 23) < a))), "war_red")
        S.belt(m, f, mat="steel2", buckle="helix_cyan", pouches=False)
        S.rbox(m, -2, -10, 10, 3, -7, 16, "helix_white2")           # the bag on their hip
        box(0, -11, 12, 1, -10, 15, "war_red")
        box(-1, -11, 13, 2, -10, 14, "war_red")
        S.seg(m, (0, -7, 16), (0, 5, 28), 0.7, "steel2")
        S.rbox(m, -9, -4, 16, -5.9, 4, 26, "helix_white2")          # a field kit: vials in a row, the cross above
        for y in (-3, -1, 1):
            box(-10, y, 17, -9, y + 1.6, 20, "helix_glow" if y != -1 else "lamp_green")
        box(-9.9, -0.9, 21, -9, 0.9, 25.6, "war_red")
        box(-9.9, -2.4, 22.4, -9, 2.4, 24.2, "war_red")
        S.collar(m, "helix_white2", "teal", z1=29)
        box(5, -5, 23, 6, -3, 25, "helix_glow")
    elif job == "chef":                          # double-breasted whites, neckerchief, apron
        put(m, T(14, 27, g=1), "white")
        put(m, T(17, 27, g=1, x0=4, y0=-3.5, y1=-2.6), "white2")
        _apron(m, f, "ivory", "orange", top=18, w=4.5)
        for z in (20, 22, 24):
            sym(m, 5, 1, z, 5.9, 2, z + 1, "gold")
        _rope(m, f, "orange")
        box(5, -1, 24, 6, 1, 27, "orange")
        box(5, 3, 13, 7, 4, 18, "fabric_oat2")                      # a cloth over the string
        S.seg(m, (3, -6.5, 15), (3, -7, 9), 0.8, "wood_warm")       # a spoon
        box(-7, -5, 15, -5, 5, 18, "wood_warm2")                    # the knife roll, handles up
        for y, c in ((-4, "dark"), (-2, "wood_warm"), (0, "dark"), (2, "orange2"), (4, "dark")):
            box(-6.9, y - 0.5, 18, -5.9, y + 0.5, 21, c)
    elif job == "barkeep":                       # waistcoat, bow tie, bar apron
        put(m, T(14, 25, g=1), "orange")
        put(m, T(24, 27, g=1) & (AY > 2), "orange")
        _open(m, f, 1.4, "ivory", z0=20)
        put(m, T(15, 25, g=1, x1=-3), "gunmetal2")
        for z in (16, 18):
            box(5, 0, z, 5.9, 1, z + 1, "gold")
        sym(m, 4, 0, 25, 6, 2, 27, "war_red2")
        put(m, (X > 4.6) & (X < 5.8) & (np.abs(Y - 3 + (Z - 17) * 0.2) < 2) & (Z > 17) & (Z < 18), "gold")
        fl = np.clip((14 - Z) / 9.0, 0, 1)
        put(m, (X > 3.4 + fl) & (X < 4.6 + fl) & (AY < 6) & (Z > 5) & (Z < 15), "dark")
        put(m, T(13, 15, g=1), "wood_warm2")
        box(-6, 2, 10, -5, 5, 15, "ivory2")
        for y, c in ((-4, "ochre2"), (-2, "teal2"), (0, "rust2")):      # bottles in the back of the belt
            box(-7, y - 0.9, 13, -5, y + 0.9, 17, c)
            box(-6.6, y - 0.4, 17, -5.6, y + 0.4, 19, "steel2")
    elif job == "vendor":                        # shop apron with a full pocket
        put(m, T(24, 27, g=1), "fabric_oat2")
        _apron(m, f, "orange", "orange2")
        put(m, T(17, 21, g=3, x0=4, y0=-3, y1=3), "orange2")
        box(6, -2, 20, 7, -1, 23, "steel")
        box(6, 0, 20, 7, 1, 24, "wood_warm")
        box(6, 1, 20, 7, 2, 22, "lamp_amber")
        S.rbox(m, -9, -5, 15, -5, 5, 25, "bark")                    # stock on the back: a frame pack and a bedroll of cloth
        box(-9.9, -3, 16, -9, 3, 21, "orange2")
        put(m, (np.hypot(X + 7, Z - 27) < 2.2) & (AY < 6.5), "orange")
        put(m, (np.hypot(X + 7, Z - 27) < 2.2) & (np.abs(AY - 3.5) < 0.6), "wood_warm2")
        box(-8, 5, 17, -6, 6.6, 22, "copper")
        S.collar(m, "fabric_oat", "fabric_oat2", z1=29)
    elif job == "armourer":                      # hide apron, a plate shoulder, tools
        put(m, T(22, 27, g=1), "gunmetal2")
        _apron(m, f, "wood_warm2", "brass", z0=3, top=25, w=5)
        for z in (18, 22):
            sym(m, 6, 3, z, 6.9, 4, z + 1, "brass")
        S.belt(m, f, mat="bark2", buckle="brass", g=2)
        S.seg(m, (6, 5, 14), (6, 5.5, 8), 0.8, "wood_warm")         # hammer
        box(5, 4, 14, 8, 8, 17, "steel2")
        for y, h in ((-3, 27), (-1, 30), (1, 28), (3, 31)):         # barrels waiting for a stock, slung behind
            put(m, (np.hypot(X + 6.6, Y - y) < 0.9) & (Z > 15) & (Z < h), "gunmetal" if y in (-3, 1) else "steel2")
        box(-8, -4, 18, -5, 4, 20, "orange")
        box(-8, -4, 24, -5, 4, 25, "wood_warm2")
    elif job == "clerk":                         # a rep's tunic, bright lapels, a badge
        put(m, T(14, 27, g=1), "gunmetal2")
        put(m, T(14, 27, g=1, x0=4, y0=-3, y1=-2), "orange")
        put(m, T(13, 14, g=1), "orange")
        S.tails(m, "gunmetal2", "orange", z0=10, z1=15, split=3)
        _open(m, f, 1.2, "white", z0=22)
        box(5, 0, 20, 5.9, 1, 26, "orange2")
        sym(m, 4, 2, 24, 5.9, 4, 27, "orange")
        S.collar(m, "gunmetal2", "orange", z1=30)
        box(5, 3, 20, 6, 5, 23, "white")
        box(5, 3, 22, 7, 5, 23, "helix_glow")
        put(m, T(16, 17, g=1), "dark")
        box(4, -1, 16, 5.9, 1, 17, "gold")
        for sg in (1, -1):                                          # stiff shoulders, lit at the edge
            y0, y1 = sorted((4 * sg, 7 * sg))
            box(-3, y0, 26, 3, y1, 28, "gunmetal")
            y0, y1 = sorted((6 * sg, 7 * sg))
            box(-3, y0, 27, 3, y1, 28, "orange")
        put(m, T(15, 26, g=1, x1=-4, y0=-1, y1=1), "orange")
    elif job == "officer":                       # station security, off the front line
        put(m, T(14, 27, g=1), "corv_navy")
        put(m, T(17, 26, g=2, x0=-9, gy=1), "gunmetal")
        put(m, T(17, 26, g=2, gy=1) & (np.floor(Z) == 21), "gunmetal2")
        put(m, T(25, 26, g=2, gy=1), "teal")
        put(m, T(17, 26, g=2, x1=-4, y0=-4, y1=4) & (Z > 22) & (Z < 24), "ivory")
        box(6, 2, 22, 7, 4, 25, "gold")
        for y in (-4, -2):
            box(6, y, 17, 8, y + 1.9, 20, "gunmetal2")
        put(m, T(25, 28.5, g=2, gy=1) & (np.hypot(X, Y) > 3.4), "gunmetal")          # a gorget
        put(m, T(27.5, 28.5, g=2, gy=1) & (np.hypot(X, Y) > 3.4), "teal")
        put(m, T(22, 24, g=3, x0=4, y0=-4, y1=1), "corv_navy2")     # a second plate over the heart, a camera on it
        box(7, -4, 23, 8, -3, 24, "lamp_blue")
        S.rbox(m, -9, -3, 15, -5.9, 3, 21.6, "gunmetal2")           # the radio on their back
        box(-9.9, -2, 19, -9, 2, 20, "lamp_blue")
        box(-8, 2, 21, -7, 3, 32, "dark")
        S.belt(m, f, mat="dark", buckle="steel")
        for y in (4, -5):
            put(m, (X > 2.6) & (X < 5) & (np.abs(Y - y - 0.5) < 1.6) & (Z > 9) & (Z < 14), "gunmetal")      # tassets
            put(m, (X > 2.6) & (X < 5) & (np.abs(Y - y - 0.5) < 1.6) & (Z > 9) & (Z < 10), "teal")
        box(-1, -9, 9, 3, -7, 16, "dark")                           # holster
        box(-1, -9, 15, 1, -7, 18, "steel2")
        box(3, 5, 25, 5, 7, 28, "dark")                             # shoulder mic
        box(5, 5, 26, 6, 6, 27, "lamp_blue")
        S.collar(m, "corv_navy2", "teal", z1=29)
    elif job == "pilot":                         # flight suit, harness, hoses, neck ring
        put(m, T(14, 27, g=1), "orange")
        put(m, T(15, 27, g=1, x0=4, y0=-0.6, y1=0.6), "steel")
        for z in range(15, 27):                                     # straps meeting at a round buckle
            w = 1.0 + abs(z - 19) * 0.45
            put(m, T(z, z + 1, g=2, gy=1) & (np.abs(AY - w) < 0.8) & (np.abs(X) > 4), "gunmetal2")
        put(m, (X > 5) & (X < 7) & (np.hypot(Y, Z - 19.5) < 1.8), "brass")
        put(m, T(26, 28, g=2), "steel2")
        put(m, T(26, 27, g=2), "gunmetal")
        S.seg(m, (5, 3, 26), (6.5, 4.5, 20), 0.8, "steel2")
        S.seg(m, (6.5, 4.5, 20), (3, 6.5, 16), 0.8, "steel2")
        box(5, -5, 22, 6, -3, 25, "ivory")
        box(5, -5, 23, 6.4, -3, 24, "war_red")
        S.rbox(m, -9, -4, 15, -5, 4, 25, "gunmetal")                # air on the back, two bottles and a hose over
        for y in (-2, 2):
            put(m, (np.hypot(X + 9, Y - y) < 1.7) & (Z > 16) & (Z < 24), "steel2")
            put(m, (np.hypot(X + 9, Y - y) < 1.7) & (Z > 22) & (Z < 23), "orange")
        S.seg(m, (-7, 3, 25), (-3, 5, 28.6), 0.8, "gunmetal2")
        box(5.6, -3, 14, 8, 3, 17, "gunmetal")                      # the box it all plugs into
        box(7.6, -2, 15, 8.9, 0, 16, "lamp_green")
        box(7.6, 1, 15, 8.9, 2, 16, "lamp_amber")
        S.belt(m, f, mat="gunmetal2", buckle="steel")
    elif job == "cleaner":                       # tunic with a reflective band, a tank of cleaner, cloth and spray
        put(m, T(13, 27, g=1), "orange")
        put(m, T(17, 19, g=1), "stencil")
        put(m, T(17.9, 18.4, g=1), "opt_yellow")
        put(m, T(19, 27, g=1, x0=4, y0=-0.6, y1=0.6), "orange2")
        S.belt(m, f, mat="opt_yellow2", buckle="steel")
        _apron(m, f, "gunmetal", "opt_yellow", z0=6, top=15, w=4.5)
        S.rbox(m, -10, -4, 15, -5.5, 4, 26, "helix_white")
        box(-10, -4, 16, -5.5, 4, 21, "helix_glow", only_solid=True)
        box(-9, -1, 26, -7, 1, 28, "opt_yellow")
        S.seg(m, (-7, -4, 17), (1, -7, 14), 0.7, "dark")
        box(5, 3, 9, 7, 6, 14, "ivory")
        box(1, -8, 10, 4, -6, 15, "helix_cyan")
        box(2, -8, 15, 5, -7, 17, "war_red")
        S.collar(m, "orange2", "orange2", z1=29)
    elif job == "attendant":                     # flight deck vest: lit bands, a number on the back, a radio
        put(m, T(14, 27, g=1), "orange")
        _open(m, f, 1.0, "gunmetal", z0=22)
        for z in (16, 20):
            put(m, T(z, z + 1.4, g=1), "lamp_white", only_solid=True)
        put(m, T(20, 27, g=1) & (np.abs(AY - 3.5) < 0.7), "stencil", only_solid=True)
        S.rbox(m, -8, -3.5, 17, -5, 3.5, 26, "gunmetal2")
        box(-8.9, -2, 19, -8, 2, 24, "lamp_amber")
        box(-7, 2, 26, -6, 3, 33, "dark")
        S.belt(m, f, mat="dark", buckle="orange")
        box(5, 2, 23, 7, 5, 26, "dark")
        box(6, 3, 24, 7.5, 4, 25, "lamp_green")
        box(-1, -8, 8, 1.5, -6.4, 15, "orange2")
        S.collar(m, "gunmetal", "orange", z1=29)
    elif job == "inmate":
        put(m, T(14, 27, g=1), "orange")
        put(m, T(16, 27, g=1, x0=4, y0=-0.6, y1=0.6), "orange2")
        put(m, T(14, 15, g=1), "orange2")
        put(m, T(21, 24, g=1, x0=4, y0=1.4, y1=5), "stencil")
        for y in (2, 4):
            box(5, y, 21.5, 5.9, y + 0.9, 23, "dark")
        put(m, T(19, 25, g=1, x1=-4, y0=-4, y1=4), "stencil")
        for y in (-3, -1, 1, 2):
            box(-6, y, 20, -5, y + 0.9, 24, "dark")
        S.collar(m, "orange2", "orange2", z1=28)
        put(m, T(27, 29, g=1) & (np.hypot(X, Y) > 2.6), "steel2")   # the collar they can't take off
        box(3, -1, 27, 5, 1, 29, "gunmetal2")
        box(4, -0.6, 27.6, 5.9, 0.6, 28.4, "red_glow_dim")


_tops = {}


def _solid(g):
    return np.where(g == MASK, 0, g)


def top(job):
    """The trunk, dressed, standing."""
    if job not in _tops:
        d = GARB[job]
        if "look" in d:
            g = _solid(L.clothes(d["look"][0]).g)
        else:
            f, m = figure("idle"), F.model()
            put(m, f.torso(13, 27), d["shirt"])
            put(m, f.neck(), "ivory2" if d["shirt"] != "ivory" else "ivory")
            _top(job, m, f)
            g = S._finish(m, "folk_" + job).g
        _tops[job] = g
    return _tops[job]


def dress(job, legs):
    """Everything but the arms and the head."""
    d = GARB[job]
    f = figure(legs)
    if "look" in d:
        m = F.model()
        m.g[:] = _solid(L.trousers(d["look"][1], legs).g)
    else:
        m, gap = F.model(), f.gap()
        main, dark = d["legs"]
        for l in f.legs:
            put(m, l.band(0, 14.5) & gap, main)
            put(m, l.band(8, 11, g=1) & gap, main)
            put(m, l.band(8, 9, g=1) & gap, dark)
            if job in ("engineer", "dockhand"):                     # knee pads
                put(m, l.band(8, 10.6, g=1, u0=0) & gap, "gunmetal2" if job == "engineer" else "opt_iron")
            elif job == "officer":
                put(m, l.band(8, 14, g=1, w0=1) & gap & (np.abs(l.U) < 1), "teal2", only_solid=True)
            elif job in ("clerk", "pilot", "inmate"):
                put(m, l.band(8, 14, g=1, w0=1) & gap & (np.abs(l.U) < 1), "orange2", only_solid=True)
        kind, boot, cuff = d["boots"]
        S.boots(m, f, kind, boot, cuff)
        if "leg" in d:
            d["leg"](m, f)
        if job in GREAVES:
            a, b = GREAVES[job]
            for l in f.legs:
                put(m, l.band(3, 7.4, g=2, u0=0, corner=True) & gap, a)
                put(m, l.band(6.4, 7.4, g=2, u0=0, corner=True) & gap, b)
                put(m, l.band(8, 10.8, g=2, u0=1) & (np.abs(l.W) < 1.6) & gap, a)
        put(m, f.torso(12.9, 15), main, only_empty=True)
        m = S._finish(m, "folk_legs_" + job)
    t = top(job)
    if f.drop:                                                      # seated: the hips sit lower, long hems stay off the seat
        low = np.zeros(t.shape, np.uint8)
        low[:, :, :-f.drop] = t[:, :, f.drop:]
        low[:, :, :13 - f.drop] = 0
        t = low
    m.g[t != 0] = t[t != 0]
    return m


# ------------------------------------------------------------- arms, hands


def _held(m, pose):
    """What the hands of a pose hold."""
    up = F.CRAFT_UP if pose[:-1] in F.CRAFT_ARMS else 0
    hand = lambda side: tuple(np.subtract(F.Figure._act_arm(pose, side)[-1][1:4], (0, 0, up)))  # noqa: E731
    if pose.startswith("drink"):
        x, y, z = hand(-1)
        z = z + (1 if pose == "drink0" else 0)
        m.box(int(x) + 1, int(y) - 2, int(z) - 2, int(x) + 4, int(y) + 1, int(z) + 2, "ivory")
        m.box(int(x) + 1, int(y) - 2, int(z) - 1, int(x) + 4, int(y) + 1, int(z), "teal")
        m.box(int(x) + 2, int(y) - 1, int(z) + 1, int(x) + 3, int(y), int(z) + 2, "bark2")
    elif pose.startswith("slate"):
        for i in range(9):                                          # tilted towards the face
            z = 16 + i * 0.55
            m.box(8 + i, -2, int(z), 9 + i, 5, int(z) + 1, "gunmetal2")
            if 0 < i < 8:
                m.box(8 + i, -1, int(z) + 1, 9 + i, 4, int(z) + 2, "engine_dim" if i % 3 else "cyan_dim")
    elif pose.startswith("eat"):                                    # a box of noodles and two sticks
        x, y, z = hand(1)
        m.box(int(x) + 1, int(y) - 3, int(z) - 1, int(x) + 5, int(y) + 1, int(z) + 4, "ivory")
        m.box(int(x) + 1, int(y) - 3, int(z) + 1, int(x) + 5, int(y) + 1, int(z) + 2, "war_red")
        m.box(int(x) + 2, int(y) - 2, int(z) + 4, int(x) + 4, int(y), int(z) + 5, "ochre2")
        x, y, z = hand(-1)
        S.seg(m, (x + 1, y, z + 1), (9.5, 0.5, 23.5) if pose == "eat0" else (8, 0.5, 30), 0.6, "wood_warm")
    elif pose == "bag":                                             # carrier bag, a lit print on its sides
        x, y, z = hand(-1)
        y0 = int(y) - 1
        for dx in (-2, 2):
            m.box(int(x) + dx, y0, 7, int(x) + dx + 1, y0 + 1, int(z) + 1, "dark")
        m.box(int(x) - 4, y0 - 2, 0, int(x) + 5, y0 + 2, 8, "ivory")
        m.box(int(x) - 4, y0 - 2, 6, int(x) + 5, y0 + 2, 7, "orange")
        m.box(int(x) - 2, y0 - 2, 2, int(x) + 3, y0 + 2, 5, "neon_pink" if "neon_pink" in M else "cyan_dim")
        m.box(int(x) - 2, y0 - 1, 8, int(x) + 2, y0 + 1, 10, "teal")   # something sticking out
    elif pose.startswith("sweep"):
        (x0, y0, z0), (x1, y1, z1) = hand(1), hand(-1)
        k = z0 / (z0 - z1)                                          # on through both hands, to the floor
        fx, fy = x0 + (x1 - x0) * k * 0.86, y0 + (y1 - y0) * k * 0.86
        S.seg(m, (x0 - (fx - x0) * 0.25, y0 - (fy - y0) * 0.25, z0 + 5), (fx, fy, 3), 0.8, "steel2")
        m.box(int(fx) - 1, int(fy) - 6, 2, int(fx) + 2, int(fy) + 6, 4, "opt_yellow")
        m.box(int(fx) - 1, int(fy) - 6, 0, int(fx) + 2, int(fy) + 6, 2, "teal")
    elif pose.startswith("dig"):                                    # through both hands to the blade
        a, b = np.array(hand(1), float), np.array(hand(-1), float)
        u = (b - a) / np.linalg.norm(b - a)
        end = b + u * (9 if pose == "dig0" else b[2] / -u[2] - 5)
        S.seg(m, a - u * 2, end, 0.8, "wood_warm")
        x, y, z = (int(round(c)) for c in end)
        if pose == "dig0":
            m.box(x - 1, y - 3, z - 2, x + 6, y + 3, z, "steel2")
            m.box(x, y - 2, z, x + 5, y + 2, z + 2, "wood_warm2")
        else:
            m.box(x - 1, y - 3, 0, x + 1, y + 3, z + 1, "steel2")
    elif pose.startswith("hammer"):
        x, y, z = hand(-1)
        end = (x + 1, y, z + 9) if pose == "hammer0" else (x + 8, y, z + 1)
        S.seg(m, (x, y, z), end, 0.7, "wood_warm")
        ex, ey, ez = (int(round(c)) for c in end)
        if pose == "hammer0":
            m.box(ex - 3, ey - 2, ez - 1, ex + 4, ey + 2, ez + 3, "gunmetal2")
        else:
            m.box(ex - 1, ey - 2, ez - 3, ex + 3, ey + 2, ez + 4, "gunmetal2")
    elif pose.startswith("rub"):
        x, y, z = hand(-1)
        m.box(int(x) - 1, int(y) - 3, int(z) - 3, int(x) + 5, int(y) + 4, int(z) - 1, "ivory")
        m.box(int(x) - 1, int(y) - 3, int(z) - 3, int(x), int(y) + 4, int(z) - 1, "teal")
        m.box(int(x) + 4, int(y) - 3, int(z) - 3, int(x) + 5, int(y) + 4, int(z) - 1, "teal")
    elif pose == "water":
        x, y, z = hand(-1)
        x, y, z = int(x), int(y), int(z)
        m.box(x - 1, y - 3, z - 9, x + 5, y + 3, z - 3, "teal")
        m.box(x - 1, y - 3, z - 4, x + 5, y + 3, z - 3, "brass")
        m.box(x, y - 1, z - 3, x + 1, y + 1, z + 1, "brass")
        m.box(x + 4, y - 1, z - 3, x + 5, y + 1, z + 1, "brass")
        m.box(x, y - 1, z, x + 5, y + 1, z + 1, "brass")
        S.seg(m, (x + 4, y, z - 8), (x + 11, y, z - 4), 0.8, "teal")
        m.box(x + 10, y - 2, z - 5, x + 12, y + 2, z - 3, "brass")
    elif pose.startswith("cards"):
        x, y, z = hand(1)
        x = int(x) + 2
        for i in range(4 if pose == "cards1" else 5):               # a fan: faces to them, backs to the rest
            a, b = int(y) - 6 + i * 2, int(z) + 1 + (0, 1, 2, 1, 0)[i]
            m.box(x, a, b, x + 1, a + 3, b + 6, "ivory")
            m.box(x + 1, a, b, x + 2, a + 3, b + 6, "gold" if i % 2 else "corv_navy")
            m.box(x + 1, a + 1, b + 1, x + 2, a + 2, b + 5, "corv_navy")
        if pose == "cards1":
            x, y, z = hand(-1)
            m.box(int(x), int(y) - 2, int(z) - 2, int(x) + 6, int(y) + 2, int(z) - 1, "ivory")
            m.box(int(x) + 3, int(y) - 1, int(z) - 1, int(x) + 5, int(y) + 1, int(z), "war_red")
    elif pose.startswith("strum"):                                  # a round-backed lute, its strings lit
        r = np.hypot(Y + 3.5, (Z - 17.5) * 1.1)
        put(m, (r < 5.6) & (X > 5) & (X < 8), "wood_warm")
        put(m, (r < 5.6) & (r > 4.4) & (X > 7) & (X < 8), "bark2")
        put(m, (r < 1.7) & (X > 7) & (X < 8), "umbra_black")
        S.seg(m, (7, 1, 19), (7, 14, 25), 1.1, "bark2")
        S.seg(m, (8.4, -6, 16.5), (8.4, 13, 24.6), 0.5, "engine_dim")
        m.box(6, 13, 24, 9, 16, 27, "wood_warm")
        m.box(6, 13, 27, 7, 14, 28, "brass")
        m.box(6, 15, 27, 7, 16, 28, "brass")
    elif pose == "photo":                                           # the slate, its eye towards what they look at
        m.box(11, -5, 27, 12, 5, 33, "gunmetal2")
        m.box(10, -4, 28, 11, 4, 32, "engine_dim")
        m.box(12, 2, 30, 13, 4, 32, "cyan_dim")
    elif pose.startswith("brush"):
        x, y, z = hand(-1)
        S.seg(m, (x, y, z - 1), (x + 5, y, z + 2), 0.6, "wood_warm")
        m.box(int(x) + 5, int(y) - 1, int(z) + 1, int(x) + 7, int(y) + 1, int(z) + 3, "teal")
        x, y, z = hand(1)
        m.box(int(x) - 1, int(y) - 5, int(z) + 1, int(x) + 6, int(y) + 3, int(z) + 2, "wood_warm2")
        for dx, dy, c in ((0, -4, "war_red"), (3, -4, "ochre2"), (4, -1, "teal"), (3, 1, "corv_navy"), (0, 1, "ivory")):
            m.box(int(x) + dx, int(y) + dy, int(z) + 2, int(x) + dx + 1, int(y) + dy + 1, int(z) + 3, c)
    elif pose == "torch":
        x, y, z = hand(-1)
        m.box(int(x) - 1, int(y) - 1, int(z) - 1, int(x) + 5, int(y) + 1, int(z) + 1, "gunmetal2")
        m.box(int(x) + 4, int(y) - 2, int(z) - 2, int(x) + 6, int(y) + 2, int(z) + 2, "steel2")
        m.box(int(x) + 6, int(y) - 1, int(z) - 1, int(x) + 7, int(y) + 1, int(z) + 1, "lamp_white")
    elif pose.startswith("sign"):
        for side in (1, -1):
            x, y, z = hand(side)
            up = (x + 1, y + 2 * side, z + 12) if pose == "sign0" else (x + 3, y - 9 * side, z + 9)
            S.seg(m, (x, y, z), up, 1.3, "lamp_amber")
            S.seg(m, (x, y, z - 2), (x, y, z + 1.5), 1.2, "dark")
    elif pose.startswith("clean"):                                  # a rifle across the counter, a cloth on its barrel
        m.box(10, -9, 17, 12, 8, 19, "gunmetal")
        m.box(10, -13, 18, 11, -9, 19, "steel2")
        m.box(10, 1, 14, 12, 3, 17, "gunmetal2")
        m.box(10, -3, 14, 12, 0, 17, "gunmetal2")
        m.box(10, 8, 15, 12, 13, 19, "wood_warm")
        m.box(10, -2, 19, 12, 3, 20, "steel2")
        x, y, z = hand(-1)
        m.box(9, int(y) - 2, 18, 13, int(y) + 2, 21, "ivory")
    elif pose.startswith("polish"):                                 # a helmet, its visor to the room
        c = np.sqrt((X - 11.5) ** 2 + Y ** 2 + ((Z - 20) * 0.95) ** 2)
        put(m, (c < 5) & (Z > 16), "steel2")
        put(m, (c < 5) & (Z > 16) & (Z < 17.5), "gunmetal2")
        put(m, (c < 5) & (X > 13) & (Z > 18) & (Z < 21) & (AY < 4), "cyan_dim")
        put(m, (c < 5.4) & (AY < 1) & (Z > 22), "brass")
        x, y, z = hand(-1)
        m.box(int(x) - 1, int(y) - 2, int(z) - 2, int(x) + 3, int(y) + 2, int(z), "ivory")
    elif pose.startswith("stir"):                                   # a pot and a long spoon
        r = np.hypot(X - 12, Y)
        put(m, (r < 5) & (Z > 14) & (Z < 20), "steel2")
        put(m, (r < 5) & (Z > 18) & (Z < 20), "steel")
        put(m, (r < 4) & (Z > 18) & (Z < 20), "ochre2")
        put(m, (r < 4) & (Z > 18) & (Z < 20) & (np.floor(X + Y * 2) % 5 == 0), "war_red2")
        m.box(9, 5, 17, 14, 7, 18, "wood_warm2")
        x, y, z = hand(-1)
        S.seg(m, (x, y, z + 3), (12, -y * 0.6, 19), 0.8, "wood_warm")
    elif pose.startswith("wipe"):                                   # a glass and a bar cloth
        r = np.hypot(X - 11, Y)
        put(m, (r < 2.6) & (Z > 17) & (Z < 24), "cyan_dim")
        put(m, (r < 2.6) & (Z > 22) & (Z < 24), "white2")
        x, y, z = hand(-1)
        m.box(9, -3, int(z) - 2, 14, 2, int(z) + 1, "ivory")
        m.box(12, -3, int(z) - 5, 14, 0, int(z) - 2, "ivory2")
    elif pose.startswith("tinker"):                                 # a valve block and a spanner on its nut
        S.rbox(m, 8, -3, 16, 15, 4, 21, "gunmetal")
        m.box(8, -3, 18, 15, 4, 19, "hazard", only_solid=True)
        put(m, (np.hypot(X - 11.5, Y) < 2) & (Z > 20) & (Z < 23), "brass")
        x, y, z = hand(-1)
        S.seg(m, (x, y, z), (11.5, 0, 22), 0.9, "steel")
    elif pose.startswith("mix"):                                    # a vial shaken up, its rack in the other hand
        x, y, z = hand(-1)
        m.box(int(x), int(y) - 1, int(z) - 1, int(x) + 3, int(y) + 2, int(z) + 5, "helix_glow")
        m.box(int(x), int(y) - 1, int(z) + 4, int(x) + 3, int(y) + 2, int(z) + 5, "steel2")
        m.box(9, -2, 17, 13, 5, 19, "helix_white2")
        for y0, c in ((-1, "lamp_green"), (1, "war_red"), (3, "helix_glow")):
            m.box(10, y0, 19, 12, y0 + 1, 21, c)
    elif pose == "carry":
        S.rbox(m, 6, -6, 15, 15, 6, 23, "fabric_oat2")
        m.box(6, -6, 18, 15, 6, 19, "orange", only_solid=True)
        m.box(10, -6, 15, 11, 6, 23, "wood_warm", only_solid=True)
        m.box(14, -3, 20, 15, 1, 22, "white", only_solid=True)
    if up:
        m.g[:, :, up:] = m.g[:, :, :-up].copy()


def sleeves(job, pose, hand=None):
    """The arms in this job's sleeves. hand: glove or skin material."""
    d = GARB[job]
    f = figure(pose)
    if "look" in d:
        m = L.sleeves(d["look"][0], pose)
        if hand:
            for l in f.arms:
                put(m, l.band(9.9, 12.5) & (m.g != MASK), hand, only_solid=True)
    else:
        m = F.model()
        main, dark = d["sleeve"]
        g = hand or d["hand"]
        for l in f.arms:
            put(m, l.band(9.9, 26.1), main)
            put(m, l.band(18.6, 19.6), dark)
            put(m, l.band(9.9, 13), g)
            if d.get("roll"):                                       # sleeves rolled over long gloves
                put(m, l.band(12.9, 18), g)
                put(m, l.band(17, 19.5, g=1), d["cuff"])
            else:
                put(m, l.band(12.5, 14.5, g=1), d["cuff"])
            put(m, l.band(23.6, 26.1, g=1, w0=0), main)
            if job == "medic":
                put(m, l.band(20, 23, g=1), "helix_white2")
                put(m, l.band(21, 22, g=1, w0=1), "war_red", only_solid=True)
            elif job == "officer":
                put(m, l.band(20, 23.5, g=1, w0=1) & (np.abs(l.U) < 1.6), "teal")
                put(m, l.band(21, 22.5, g=1, w0=1) & (np.abs(l.U) < 1), "gold", only_solid=True)
            elif job in ("engineer", "dockhand"):
                put(m, l.band(20.5, 21.5, g=1, corner=False), "stencil")
                put(m, l.band(17.5, 20, g=1, u1=0), "gunmetal2")
            elif job == "pilot":
                put(m, l.band(20, 23, g=1, w0=1) & (np.abs(l.U) < 1.6), "corv_navy")
                put(m, l.band(21, 22, g=1, w0=1) & (np.abs(l.U) < 1), "white", only_solid=True)
            elif job == "clerk":
                put(m, l.band(24.8, 26.1, g=1, w0=0), "orange")
            elif job == "kaftan":                                   # wide sleeves
                put(m, l.band(14, 18.5, g=1), main)
                put(m, l.band(14, 15.2, g=2, corner=True), "gold")
            elif job == "barkeep":
                put(m, l.band(21, 22, g=1), "orange2")
            elif job == "inmate":
                put(m, l.band(20, 21, g=1), "stencil")
        if job in BRACERS:
            a, b = BRACERS[job]
            for l in f.arms:
                put(m, l.band(13, 18.4, g=1, w0=0), a)
                put(m, (l.band(13, 14, g=1, w0=0) | l.band(17.4, 18.4, g=1, w0=0)), b)
        if job in PADS:
            left, right, main, main2, trim = PADS[job]
            for side, kind in ((1, left), (-1, right)):
                S._pad(m, f, side, kind, dict(main=main, main2=main2, trim=trim, cls=0))
            for l in f.arms:                                        # whose they are, on the outside of the shoulder
                if job == "medic":
                    c = l.band(23.4, 27.6, g=2.6, w0=1)
                    put(m, c & ((np.abs(l.U) < 0.6) | (np.abs(l.Q - 25.5) < 0.6)) & (np.abs(l.U) < 1.6), "war_red", only_solid=True)
        if "arm" in d:
            d["arm"](m, f)
        m = S._finish(m, "folk_arm_" + job)
        m = S.mask_body(m, pose, top(job))
    if pose in F.FOLK_ARMS + BAR:                                   # a square fist: seen end on, a rounded one is a plus sign
        mat = hand or (L.SLEEVE[d["look"][0]][4] if "look" in d else d["hand"])
        for l in f.arms:
            put(m, l.band(9.9, 12.4, corner=False), mat)
    if pose == "bound":
        for l in f.arms:
            put(m, l.band(11.5, 13.5, g=1), "steel")
            put(m, l.band(12, 13, g=1.6), "cyan")
    held = F.model()
    _held(held, pose)
    m.g[held.g != 0] = held.g[held.g != 0]
    return m


def crop(m):
    """Cut the empty rim off a figure model (less to draw), feet and middle
    kept where they were: "base" is the height of its lowest slice."""
    ii, jj, kk = np.nonzero(m.g)
    hx = int(max(F.SX // 2 - ii.min(), ii.max() + 1 - F.SX // 2))
    hy = int(max(F.SY // 2 - jj.min(), jj.max() + 1 - F.SY // 2))
    z0, z1 = int(kk.min()), int(kk.max()) + 1
    out = V.Model(hx * 2, hy * 2, z1 - z0)
    cx, cy = F.SX // 2, F.SY // 2
    out.g = m.g[cx - hx:cx + hx, cy - hy:cy + hy, z0:z1].copy()
    out.extra = dict(m.extra, base=z0)
    return out


# ------------------------------------------------------------------- heads

HAIRS = {                         # a head's own hair colour and its shade
    "black": ("umbra_black", "dark"), "dark": ("bark2", "umbra_black"), "brown": ("bark", "bark2"), "chestnut": ("wood_warm2", "bark"),
    "ginger": ("rust2", "rusty"), "blond": ("ter_sand", "ter_path"), "straw": ("fabric_oat", "fabric_oat2"), "grey": ("ter_rego2", "ter_basalt"),
    "white": ("ter_dust", "ter_rego1"), "teal": ("teal", "teal2"), "violet": ("umbra_violet", "corv_navy2"), "red": ("war_red2", "red_dark"),
    "blue": ("blue2", "corv_navy"),
}
BARE = 40                         # heads without a hat: vx_folk_head_0 ..
# job headgear, each on some faces of its own: vx_folk_head_<hat><n>
HATS = {"hardhat": 6, "toque": 4, "peak": 5, "scrub": 4, "goggle": 5, "headset": 5, "cap": 4, "beanie": 3, "bandana": 3, "stetson": 2}
# the hair cut in tufts (faces.py clumps()), and the few others that hold up beside it
HIS = ("buzz", "crop", "fade", "slick", "shag", "spikes", "pomp", "fauxhawk", "curls", "afro", "cornrows", "dreads", "long", "viking", "")
HERS = ("bob", "long", "pixie", "shag", "pigtails", "bob", "long", "slick", "fauxhawk", "afro", "curls", "braids", "spikes", "cornrows", "mohawk")
SHORT = ("buzz", "crop", "bob", "long", "slick", "pixie", "")


def person(seed, hat=""):
    """One made-up face: the parts faces.py has, in likely combinations."""
    r = random.Random("folk%s%d" % (hat, seed))
    she = seed % 2 == 1
    old = r.random() < 0.2
    d = dict(
        skin="slim" if she else r.choice(("round", "round", "broad")),
        lid="lashes" if she else r.choice(("", "", "narrow")),
        eyes=r.choice(("dark", "dark", "dark", "brown", "green", "blue", "grey")),
        nose=r.choice(("button", "button", "straight") if she else ("straight", "straight", "broad")),
        mouth=r.choice(("smile", "level", "level", "smirk") if she else ("level", "level", "smile", "smirk", "frown")),
        ear="round",
        brow=r.choice(("straight", "straight", "heavy") if she else ("heavy", "heavy", "stern")),
        hair=r.choice((SHORT if hat else HERS) if she else (SHORT if hat else HIS)),
        colour=r.choice(("grey", "white")) if old else r.choice(("teal", "violet", "red", "blue") if r.random() < 0.14 else ("black", "black", "dark", "dark", "brown", "brown", "chestnut", "ginger", "blond", "straw")),
    )
    if she and d["hair"] in ("", "buzz"):
        d["hair"] = "bob"
    if not she and r.random() < 0.55:
        d["beard"] = r.choice(("stubble", "stubble", "tash", "goatee", "short", "full", "chops", "forked"))
    if old:
        d["detail"] = "lines"
    if she and r.random() < 0.2:
        d["paint"] = r.choice(("redlip", "azure"))
    if r.random() < 0.2:
        d["mark"] = r.choice(("scar", "freckles", "circuit", "tattoo", "stripes") + (("plate", "cyborg") if not hat else ("scar", "claw")))
    if r.random() < 0.25:
        d["jewel"] = r.choice(("hoops", "stud", "nosering"))
    if hat == "headset":
        d["extra"] = "headset"
    elif not hat and r.random() < 0.2:
        d["extra"] = r.choice(("glasses", "shades", "optic", "goggles", "patch"))
    return d


def _layer(m, part, to=None, keep=None):
    g = np.where(part.g == MASK, 0, part.g)
    if g.shape != m.g.shape:                                        # already cropped: back onto the full grid
        full = np.zeros(m.g.shape, np.uint8)
        ox, oy, oz = (H.SX - g.shape[0]) // 2, (H.SY - g.shape[1]) // 2, int(part.extra.get("base", 0))
        full[ox:ox + g.shape[0], oy:oy + g.shape[1], oz:oz + g.shape[2]] = g
        g = full
    g = g.copy()
    if to:
        a, b = g == M["orange"], g == M["orange2"]
        g[a], g[b] = M[to[0]], M[to[1]]
    if keep is not None:
        g[~keep] = 0
    m.g[g != 0] = g[g != 0]


def _hat(m, k):
    """Work hats at the heads' own resolution. Returns where hair may show."""
    P, box, crown = H.put, H.box, lambda g, z0, k=2.6, top=None: H.crown(g + 2.4, z0 + 1, k, None if top is None else top + 1.5)
    r = np.hypot(H.X, H.Y)
    if k == "hardhat":
        s = crown(2.6, 71, 2.8)
        P(m, s, "opt_yellow")
        P(m, (((H.X - 1.5) / 13.0) ** 2 + (H.Y / 11.0) ** 2 < 1) & (H.Z > 70.4) & (H.Z < 72), "opt_yellow2")
        P(m, crown(3.4, 72, 2.8) & (H.AY < 1.6), "stencil")
        P(m, box(10, 15, -2, 2, 74, 78), "gunmetal2")
        P(m, box(14, 16, -1, 1, 75, 77), "lamp_white")
    elif k == "toque":                                              # a tall band, the top blown up in folds over it
        P(m, dome(0.1, 36.6, 40, 2.6), "white2")
        fold = 0.5 * np.sin(np.arctan2(H.Y, H.X) * 9)
        puff = (r < 13.6 + fold * 1.6 - np.abs(H.Z - 83.5) * 0.4) & (H.Z > 78) & (H.Z < 89)
        P(m, puff, "white")
        P(m, puff & (fold < -0.28), "white2")
        P(m, dome(0.35, 36.6, 40, 2.6) & (H.Z < 75), "white")
    elif k == "peak":
        s = crown(2.0, 71, 3.0, top=77)
        P(m, s, "corv_navy")
        P(m, (((H.X + 0.8) / 9.8) ** 2 + (H.Y / 9.8) ** 2 < 1) & (H.Z > 76) & (H.Z < 78.6), "corv_navy")
        P(m, crown(2.4, 71, 3.0, top=73.4), "teal")
        P(m, ((H.X / 12.4) ** 2 + (H.Y / 8.4) ** 2 < 1) & (H.X > 7) & (H.Z > 70) & (H.Z < 71.4), "dark")
        P(m, box(9, 14, -1.6, 1.6, 75, 79), "gold")
    elif k == "scrub":
        s = crown(1.7, 70.5, 3.0)
        P(m, s, "teal")
        P(m, s & (H.Z < 72), "teal2")
        P(m, box(9, 13, -1, 1, 74, 77) | box(9, 13, -2, 2, 75, 76), "white")
    elif k == "goggle":                                             # pushed up on the brow
        band = H.skull(3.8) & ~H.skull(2.0) & (H.Z > 72) & (H.Z < 75)
        P(m, band, "wood_warm2")
        for y in (-3.4, 3.4):
            q = np.hypot(H.Y - y, H.Z - 74)
            P(m, (H.X > 8) & (H.X < 13.4) & (q < 3.3), "brass")
            P(m, (H.X > 12) & (H.X < 13.4) & (q < 2.2), "cyan_dim")
        P(m, box(8, 12.6, -1, 1, 73, 75), "gunmetal")
        return None
    return H.Z < 71


HAT_CLOTH = {"cap": ("gunmetal", "gunmetal2"), "beanie": ("war_red2", "red_dark"), "bandana": ("teal2", "corv_navy"), "stetson": ("wood_warm2", "bark2")}


@functools.lru_cache(maxsize=None)
def collar():
    """The shoulders and collar most outfits share, on the heads' grid: an
    invisible stand-in in every head, so the neck goes down inside the collar
    from any side. Kept near the neck, since heads turn on their own."""
    n = sum(((g != 0) & (g != MASK)).astype(int) for g in (_worn(j) for j in JOBS))
    keep = n * 5 >= len(JOBS) * 2
    return (keep & (F.Z > 22) & (np.hypot(F.X, F.Y) < 8.5)).repeat(2, 0).repeat(2, 1).repeat(2, 2)


def _worn(job):
    g, s = dress(job, "idle").g.copy(), _solid(sleeves(job, "idle").g)
    g[s != 0] = s[s != 0]
    return g


def head(seed, hat=""):
    return made(person(seed, hat), hat)


def made(d, hat="", over=None):
    """A head from a person's parts. over(m) adds what only they wear."""
    m = H.model()
    skin, hair = None, HAIRS[d["colour"]]
    _layer(m, P.skin(d["skin"]), skin)
    for key, fn, col in (("ear", P.ear, skin), ("nose", P.nose_part, skin), ("mouth", P.mouth, skin), ("detail", P.skin_detail, skin), ("paint", P.paint, skin),
                         ("mark", P.mark, skin), ("eyes", P.eyes, skin), ("lid", P.lid, skin), ("brow", P.brow, hair), ("beard", P.beard, hair)):
        if d.get(key):
            _layer(m, fn(d[key]), col)
    show = None
    if hat in ("hardhat", "toque", "peak", "scrub"):
        show = H.Z < 71
    elif hat in HAT_CLOTH:
        show = H.Z < 72
    if d["hair"]:
        _layer(m, P.hair(d["hair"]), hair, show)
    if d.get("jewel"):
        _layer(m, P.jewel(d["jewel"]))
    if d.get("extra") and not (hat and d["extra"] != "headset"):
        _layer(m, P.extra(d["extra"]), ("gunmetal", "gunmetal2"))
    if hat in HAT_CLOTH:
        _layer(m, P.hat(hat), HAT_CLOTH[hat])
    elif hat and hat != "headset":
        _hat(m, hat)
    if over:
        over(m)
    hide = collar()
    if d["hair"] and (m.g[:, :, :52] != 0).any():                    # long hair: the back hides it from the front
        hide = hide | H.trunk()
    m.g[hide & (m.g == 0)] = MASK
    return H.crop(m, body=True)


def fallen(job, how):
    """Somebody down, in one piece: the skin is baked, the cloth is not."""
    pose, deg, sag = A.FALLS[how]
    g = dress(job, pose).g.copy()
    h = A._half(head(FALLERS.index(job)))
    h = np.where(h == M["orange"], M["ter_path"], np.where(h == M["orange2"], M["wood_warm"], h))
    for part in (_solid(sleeves(job, pose).g), h):
        g[part != 0] = part[part != 0]
    return A.tip(g, deg, sag)


MODELS = {}
for _j in GARB:
    for _p in LEGS:
        MODELS["vx_folk_%s_%s" % (_j, _p)] = (lambda j=_j, p=_p: crop(dress(j, p)))
    for _p in poses(_j):
        MODELS["vx_folk_%s_a_%s" % (_j, _p)] = (lambda j=_j, p=_p: crop(sleeves(j, p)))
for _j in FALLERS:
    for _p in ("fall1", "down"):
        MODELS["vx_folk_%s_%s" % (_j, _p)] = (lambda j=_j, p=_p: fallen(j, p))
for _i in range(BARE):
    MODELS["vx_folk_head_%d" % _i] = (lambda i=_i: head(i))
for _h, _n in HATS.items():
    for _i in range(_n):
        MODELS["vx_folk_head_%s%d" % (_h, _i)] = (lambda h=_h, i=_i: head(i, h))


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = [n for n in MODELS if not want or any(n.startswith(w) for w in want)]
    for n in todo:
        MODELS[n]().export(n, blend=False, preview=False)
    print("built", len(todo))


if __name__ == "__main__":
    main()
