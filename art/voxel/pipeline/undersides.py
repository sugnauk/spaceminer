"""The undersides of ships: gear doors where the legs come out, holds, vents,
pipes, lift thrusters and markings, a design for each hull in its maker's
style. Seen when a ship rolls over (flight/ship_roll.gd).

It works on finished hulls, so it is the last script to run on one, after
fine_hulls, hull_fittings --mounts, ship_parts, wings and rcs --mounts:

    python3 art/voxel/pipeline/undersides.py [names without vx_ship_...]
    python3 art/voxel/pipeline/undersides.py --undo [names]

Only voxels that are already in the model change, so a ship takes no more
graphics memory and its outline, mounts and legs stay as they were. The same
design goes on the whole hull, on its _bare body and, as paint, on parts cut
from it (folding wings). What stood there before is kept in
art/voxel/source/bellies/<name>.npz, so it can be run again after a change.
Kit: belly_kit.py. A sheet of them: godot/tools/belly_sheet.gd.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import voxlib as V  # noqa: E402
import belly_plan  # noqa: E402
from belly_kit import REACH, Belly  # noqa: E402
from belly_ships import SHIPS  # noqa: E402
from lots import LOTS  # noqa: E402

GEAR = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "belly_gear.json")))
KEPT = os.path.join(V.SOURCE, "bellies")


# ------------------------------------------------------------- WarTech

def kestrel(b):
    """Four armour plates round a closed missile bay, ammunition feeds out to
    the wing guns, a chin sensor in the red beak."""
    D, P, G, R = "war_gun2", "steel", "steel2", "war_red"
    b.ink(b.top() > 0, D, only=("steel", "steel2", "war_gun"))
    # wing plates, the red slash and the flaps, as on top
    inner = b.dist([(7, 10.8), (1, 13.2), (-9, 18.4), (-22, 18.4), (-22, 14.4), (-13, 11.4)])
    outer = b.dist([(-10, 20.4), (-16, 24), (-25, 24.8), (-23.4, 20.4)])
    b.plate(inner, P, G, 0.8)
    b.plate(outer, P, G, 0.8)
    b.ink((np.abs(b.x2 + b.a2 * 0.9 - 6.5) < 1.5) & (inner > 0.8), R)
    # the beak: red over the chin, a sensor behind glass
    beak = b.dist([(43, 0), (41, 1.6), (30, 4.2), (25, 4.8), (22, 0)])
    b.plate(beak, R, "war_red2", 0.6, gap=0.6)
    s = b.box(30, 35, -1, 1.6)
    b.dig(s > 0, 1, "dark")
    b.ink(s > 0.5, "glass")
    b.ink((s > 0.5) & (np.abs(b.x2 - b.y2 - 32.5) < 0.6), "engine_dim")
    # keel plates either side of the bay
    b.plate(b.dist([(20, 0), (19, 4.6), (4.6, 5.2), (4.6, 0)]), P, G, 0.8)
    b.ink(b.box(8, 16, -1, 0.6) > 0, R)
    b.lens(0, 0, 2.8, "tractor_dim", "tractor")
    bay = b.box(-23, -5, -1, 5.0)
    b.doors(bay, G, b.a2 < 0.3, rib=b.every(3.0, 0.6, at=-5), frame="war_red2")
    b.chevrons((bay > 0.6) & ((b.x2 > -7.2) | (b.x2 < -20.8)), w=1.2)
    for x in (-10, -17):
        b.dot(x, 5.8, "lamp_amber", 0.3)
    # gun feeds: an armoured duct from the magazine to each cannon
    b.run([(1.5, 5.6), (1.5, 13.6)], 1.1, "gunmetal", clamp="steel", step=2.0)
    b.grille(b.box(-9, 6, 14.7, 16.3), P, step=0.5, n=2)
    b.gear(11.3, 7.5, 8.0, 2.0, G, "radiator", mark=R)
    b.gear(-22.2, 18.5, 7.2, 2.2, G, "radiator", mark=R)
    # engine block: a heat grille and two bolts of red
    heat = b.box(-39, -32, 1.6, 8.6)
    b.grille(heat, P, "dark", step=0.75, frame=G)
    b.ink((heat > 1.6) & ~b.every(1.5, 0.75), "ember")
    b.nozzle(-27.5, 7.6, 2.6)
    b.hatch(-13, 8.4, 2.2, 1.3, G)
    # wingtips
    b.ink((b.a2 > 25.4) & (b.x2 < 10) & (b.x2 > -12), R)
    b.text("27", -17.0, 22.4, 0.62, "stencil")
    b.age(27, 0.8, 0.5, 0.6)


# --------------------------------------------------------------- Helix

def nomad(b):
    """A white shell with dark seams, a steel keel carrying the survey gear:
    three scanner eyes, probe tubes, a cargo lift and the tractor."""
    W, W2, C, D = "helix_white", "helix_white2", "helix_cyan", "corv_navy"
    hull = [(42, 0), (42.5, 4.5), (51.5, 8.4), (51.5, 11), (42, 17.5), (28, 22.5), (12, 26.6), (-10, 30.4), (-26, 31.8), (-42, 30),
            (-37, 25), (-45, 14), (-46.5, 0)]
    d = b.dist(hull)
    for p in ([(39, 6.4), (47.5, 9.8), (47, 10.6), (40, 14.4), (23, 20.4), (21.5, 13.4)],
              [(20, 14), (21.6, 20.8), (3, 25.6), (-1, 16.4)],
              [(-2.6, 16.6), (1.4, 26), (-20, 28.4), (-20, 16)],
              [(-21.6, 15.8), (-21.6, 28.6), (-36, 27), (-33.6, 24.4), (-41.6, 13.6), (-40, 12.2)]):
        e = b.dist(p)
        b.plate(e, W2, W, 0.8, gap=0.8, base=D)
    b.ink((d > 2.4) & (d < 3.4) & (b.x2 < 46), C, only=(W, W2, D))
    # steel keel, edged in cyan
    keel = b.dist([(36, 0), (35, 5.6), (20, 11.4), (0, 14), (-20, 13.4), (-41, 9), (-42, 0)])
    b.plate(keel, "radiator", "steel", 1.0, gap=1.0, base=C)
    # survey bay: three eyes in a dark bed
    bed = b.dist([(33, 0), (32, 4.4), (17, 8.6), (15, 8.6), (15, 0)])
    b.dig(bed > 0, 2, D)
    b.ink((bed > 0) & (bed < 0.6), W2)
    b.lens(27, 0, 2.9, "glass", "helix_glow", ring=W, rim="steel2", n=2)
    b.lens(19.6, 4.0, 2.7, "glass", "helix_glow", ring=W, rim="steel2", n=2)
    # tractor, then the cargo lift with its rails
    b.lens(-4, 0, 4.6, "tractor_dim", "tractor", ring=W2)
    ring = b.disc(-4, 0, 6.6)
    b.ink((ring > 0) & (ring < 0.7), C)
    # docking collar: a round door in three leaves
    col = b.disc(8.4, 0, 4.4)
    b.ink((col > 0) & (col < 1.1), "steel2")
    b.dig((col > 1.1) & (col < 1.7), 2, "dark")
    way = np.mod(np.arctan2(b.y2, b.x2 - 8.4) + 0.5, np.pi * 2 / 3) * (4.4 - col)
    b.dig((col > 1.7) & (way < 0.7), 2, "dark")
    b.ink((np.abs(col - 0.6) < 0.4) & (np.mod(np.arctan2(b.y2, b.x2 - 8.4), np.pi / 2) < 0.2), "lamp_amber")
    lift = b.box(-29, -12.5, -1, 6.6)
    b.doors(lift, W2, (b.a2 < 0.3) | (np.abs(b.x2 + 20.7) < 0.3), rib=b.every(2.75, 0.6, at=-29), frame="steel2")
    b.chevrons((lift > 0.8) & ((b.x2 > -14.6) | (b.x2 < -27)), a="stencil", b=C, w=1.4)
    # probe tubes either side
    for x in (9, 3.4, -13.4, -19):
        b.lens(x, 10.4, 1.5, "dark", "lamp_white" if x == 9 else "window_dim", ring="steel2", n=3)
    b.run([(-24, 9.6), (-37, 7.4)], 0.8, "pipe", clamp=C, step=3.4)
    b.grille(b.box(-39.6, -32, -1, 5.0), "steel", D, step=0.75, frame="steel2")
    # gear, vents, lift jets
    b.gear(12.8, 23.0, 7.2, 2.4, "radiator", "steel2", mark=C)
    b.gear(-29.0, 27.0, 7.0, 2.4, "radiator", "steel2", mark=C)
    b.grille(b.box(-18, -6, 18.6, 21.4), W2, D, step=0.75, frame="steel")
    b.nozzle(30, 13.0, 2.7)
    b.nozzle(-32, 18.6, 3.2)
    b.hatch(-11, 25, 2.6, 1.3, W2)
    b.text("HX-104", 9.6, -18.0, 0.5, "blue2", along=True)
    for x in (22, -2.4, -21):
        b.dot(x, 14.6 if x < 20 else 12.0, "helix_glow", 0.4)
    b.age(104, 0.45, 0.3, 0.2)


# ------------------------------------------------------------- Optimus

def dreadminer(b):
    """The ore goes in at the maw and leaves here: four hopper doors under
    the bins, slag chutes under the smelter, coolant lines down both sides."""
    Y, Y2, I, I2 = "opt_yellow", "opt_yellow2", "opt_iron", "opt_iron2"
    # jaws: a yellow knuckle plate and hazard toes
    jaw = b.dist([(30, 20.5), (30, 26), (35, 29.6), (45, 30.4), (52, 26), (53, 21), (53, 14), (49, 14), (45, 18), (37, 20.5)])
    b.plate(jaw, Y, Y2, 1.1)
    b.chevrons((jaw > 1.1) & (b.x2 > 47), w=2.0)
    # flanks: slabs with iron ribs between
    for x0, x1 in ((3.5, 21.5), (-19.5, 1.5), (-42.5, -21.5)):
        e = b.box(x0, x1, 25.4, 31.4)
        b.plate(e, Y, Y2, 1.1, base="dark")
    # keel: heavy frames, everything else hangs between them
    keel = b.dist([(36, 0), (36, 15), (29, 21), (-45, 21), (-55, 17.4), (-59, 12.4), (-59, 0)])
    b.plate(keel, I, "steel2", 1.1, gap=1.1)
    for x in (24.6, 3.6, -14.4, -32.4):
        b.ink((np.abs(b.x2 - x) < 1.3) & (keel > 0), "steel2")
        b.dig((np.abs(np.abs(b.x2 - x) - 1.7) < 0.4) & (keel > 1.1), 2, "dark")
        b.ink((np.abs(b.x2 - x) < 0.4) & (keel > 1) & b.every(2.2, 0.8, "a"), "gunmetal2")
    # hopper doors under the ore bins: two rows, each a pair of leaves
    for x0, x1 in ((-12.2, 1.4), (-30.2, -16.6)):
        d = b.box(x0, x1, 1.4, 13.0)
        b.doors(d, Y, np.abs(b.a2 - 7.2) < 0.4, frame="steel2", n=1)
        b.ink((d > 0.6) & (np.abs(b.a2 - 7.2) > 0.4) & (np.abs(b.a2 - 7.2) < 1.4), "hazard_k")
        for x in (x0 + 2.4, x1 - 2.4):                    # a strap across each leaf, in line with its ram
            b.ink((d > 0.6) & (np.abs(b.x2 - x) < 0.8) & (np.abs(b.a2 - 7.2) > 0.4), I2)
        for x in (x0 + 2.4, x1 - 2.4):                    # rams that shut them
            b.run([(x, 13.6), (x, 18.6)], 0.8, "bare_metal", clamp=I2, step=2.6)
    # the belt from the maw, seen through a slot
    slot = b.box(12.4, 34, -1, 3.4)
    b.dig(slot > 0, 4, "dark")
    b.ink((slot > 0.5) & b.every(1.66, 0.9), "steel2")
    b.ink((slot > 1.4) & b.every(8.3, 1.2), "ore_grey")
    b.ink((slot <= 0) & (slot > -1.1), Y)
    b.lens(7.4, 0, 3.6, "tractor_dim", "tractor", ring="steel2")
    # crusher plant either side of the belt: bolted covers and a drive
    for x0, x1 in ((6.4, 13.4), (15, 22.4)):
        e = b.box(x0, x1, 6.4, 14.6)
        b.plate(e, "steel2", "steel", 0.8, gap=0.8)
        b.ink((e > 1.2) & (e < 1.8) & b.every(1.66, 0.56) & b.every(1.66, 0.56, "a"), "gunmetal2")
    b.grille(b.box(16.6, 20.8, 8.4, 12.6), "steel", "dark", step=0.56)
    b.lens(9.9, 10.5, 2.4, "gunmetal", "steel", ring="gunmetal2")
    # smelter: slag chutes, still hot
    for x in (-37.4, -42.6, -47.8):
        s = b.box(x - 1.7, x + 1.7, 2.2, 10.4)
        b.dig(s > 0, 4, "ember")
        b.ink((s > 0.9) & (b.a2 > 4) & (b.a2 < 8.6), "furnace")
        b.sheet((s > 0) & b.every(1.66, 0.56, "a", 0.5), I2, 2)
        b.ink((s <= 0) & (s > -0.8), "soot")
    b.ink(b.box(-51, -34.4, -1, 1.2) > 0, I2)
    b.grille(b.box(-57.4, -52.6, -1, 10), "steel2", "ember", step=0.9, axis="a", frame=I2)
    # coolant mains
    b.run([(28, 17.6), (-30, 17.6), (-34, 14.6), (-50, 14.6)], 1.0, "copper", clamp="steel", step=5.4)
    # crawler gear
    b.gear(36.2, 26.0, 6.6, 3.4, I, I2, mark="hazard")
    b.gear(-9.0, 28.4, 7.4, 3.0, I, I2, mark="hazard")
    b.gear(-32, 28.4, 7.4, 3.0, I, I2, mark="hazard")
    b.nozzle(12.5, 28.4, 2.7)
    b.nozzle(-49, 24.6, 3.6)
    b.text("31", 29.6, 12.0, 1.1, "stencil")
    for x in (21.6, 0.4, -34.6):
        b.dot(x, 20.0, "lamp_amber", 0.55)
    b.age(31, 0.5, 0.5, 0.7, 9.0)


# ------------------------------------------------------------- Corvane

def monarch(b):
    """Ten drone wells either side of a gold keel, the way they leave when the
    decks are full, a cargo lift amidships and lift engines at the corners."""
    N, N2, AU, AU2 = "corv_navy", "corv_navy2", "corv_gold", "corv_gold2"
    hull = [(68, 5), (62, 14), (48, 25), (28, 33), (0, 35.4), (-52, 35.4), (-62, 30), (-65, 22), (-65, 0), (68, 0)]
    d = b.dist(hull)
    b.dig((d > 6.4) & (d < 7.4), 2, "teal_glow_dim")
    b.ink((d > 5.2) & (d < 6.4), AU2)
    # long armour strakes outside the wells
    for x0, x1 in ((24, 43), (2, 22), (-20, 0), (-42, -22), (-58, -44)):
        e = np.minimum(b.box(x0, x1, 23.4, 40), d - 8.0)
        b.plate(e, N, "blue2", 0.8, gap=1.0)
    # the gold keel: stepped, with the queen's stripe
    keel = b.dist([(61, 0), (57, 3.6), (46, 6.2), (-52, 6.2), (-56, 4), (-56, 0)])
    b.plate(keel, N, AU, 1.2, gap=1.3, n=3)
    b.ink((np.abs(b.a2 - 3.2) < 0.4) & (keel > 1.2), AU2)
    for x in (52, 48, 44):
        b.ink((np.abs(b.x2 + b.a2 * 0.8 - x) < 0.7) & (keel > 1.2), AU)
    b.lens(0, 0, 3.6, "tractor_dim", "tractor", ring=AU2)
    # lift down the keel
    lift = b.box(-34, -12, -1, 5.0)
    b.doors(lift, "steel2", (b.a2 < 0.35) | (np.abs(b.x2 + 23) < 0.35), rib=b.every(2.75, 0.7, at=-34), frame=AU2)
    b.chevrons((lift > 0.8) & ((b.x2 > -14.4) | (b.x2 < -31.6)), w=1.6)
    # drone wells
    for i, x in enumerate((35, 19.5, 4, -11.5, -27, -42.5)):
        w = b.dist([(x + 5.4, 9.6), (x + 6.4, 11), (x + 6.4, 19.4), (x + 5.0, 20.8), (x - 5.0, 20.8), (x - 6.4, 19.4), (x - 6.4, 11), (x - 5.4, 9.6)])
        b.ink((w > -1.3) & (w <= 0), AU)
        if i in (1, 4):                                    # shut: iris leaves
            b.dig(w > 0, 1, "gunmetal")
            b.ink((w > 0.6) & b.every(2.4, 0.6, "a", 0.2), "steel2")
            b.dig((w > 0) & ((np.abs(b.a2 - 15.2) < 0.4) | (w < 0.7)), 2, "dark")
            continue
        b.dig(w > 0, 6, "dark")
        b.ink((w > 0) & (w < 0.9), "teal_glow")
        b.ink((w > 2.0) & (np.abs(b.a2 - 15.2) > 4.2), "gunmetal")
        # its drone on the cradle, nose aft
        X, Yy = b.x2 - x, b.a2 - 15.2
        body = (np.abs(Yy) < 2.0 - np.clip(X - 1.4, 0, 4) * 0.45) & (np.abs(X) < 3.8)
        arm = (np.abs(Yy) < 3.6) & (np.abs(X + 1.2 + np.abs(Yy) * 0.3) < 0.9)
        b.sheet(arm, "steel2", 2)
        b.sheet(body, "white2", 3)
        b.ink(body & (np.abs(X - 1.0) < 0.5), "teal")
        b.ink(body & (np.abs(Yy) < 0.7) & (X > 2.0), "teal_glow")
    # fuel mains between the wells and the strakes
    b.run([(44, 22.2), (-50, 22.2)], 0.7, "steel", clamp=AU2, step=7.75)
    # skids, lift engines, heat
    b.gear(20.2, 28.0, 9.0, 2.4, "steel2", AU2)
    b.gear(-10.2, 29.6, 9.0, 2.4, "steel2", AU2)
    b.gear(-49.3, 29.0, 6.0, 2.4, "steel2", AU2)
    b.nozzle(50, 12.4, 4.4)
    b.nozzle(-54.6, 14.8, 5.0)
    b.grille(b.box(-52, -38, -1, 2.4), AU2, "dark", step=0.93)
    b.text("10", 34.5, 25.6, 0.93, "stencil")
    b.text("CORVANE", 25, 0, 0.62, AU, along=True)
    for x in (58, 23, 1, -21, -43):
        b.ink((np.abs(b.x2 - x) < 0.7) & (d > 2.6) & (d < 4.0), "lamp_white")
    b.age(10, 0.5, 0.35, 0.2, 9.0)


BELLIES = {"kestrel": kestrel, "nomad": nomad, "dreadminer": dreadminer, "monarch": monarch}


EVERY = list(BELLIES) + list(SHIPS) + ["cruiser_%d" % i for i in range(5)] + ["lot_" + k for k in LOTS]


def draw(b, key):
    """The design of a hull: its own function above, or its row in belly_ships.py."""
    own = LOTS[key[4:]][0] if key.startswith("lot_") else key.split("_")[0]     # an auction ship, or a step of the first ship
    if own in BELLIES:
        BELLIES[own](b)
        return
    missed = belly_plan.lay(b, SHIPS[own], GEAR[own], sum(map(ord, own)))
    if missed:
        print("   %s: no room for %s" % (key, ", ".join("%s at %g, %g" % m for m in missed)))


# --------------------------------------------------------------- files

class Sheet:
    """A model's file: its manifest and its layers as a grid (x, y, z)."""

    def __init__(self, name):
        self.name = name
        self.man = json.load(open(os.path.join(V.OUT, name + ".json")))
        self.img = np.asarray(Image.open(os.path.join(V.OUT, name + ".png"))).copy()
        w, h, d = (int(self.man[k]) for k in ("w", "h", "depth"))
        self.shape = (w, h, d)
        s = self.img[:h, w:w * (d + 1)]
        self.g = np.where(s[..., 3] > 127, s[..., 0], 0).reshape(h, d, w).transpose(2, 0, 1)[:, ::-1].copy()

    def save(self):
        w, h, d = self.shape
        r = self.g[:, ::-1].transpose(1, 2, 0).reshape(h, d * w)
        s = self.img[:h, w:w * (d + 1)]
        s[..., 0] = r
        s[..., 3] = np.where(r > 0, 255, 0)
        Image.fromarray(self.img, "RGBA").save(os.path.join(V.OUT, self.name + ".png"))
        with open(os.path.join(V.OUT, self.name + ".json"), "w") as f:
            json.dump(self.man, f, indent=1)


def place(part, hull, at, u):
    """Where a part cut from the hull sits in its grid, or None if it wasn't."""
    p = np.argwhere(part > 0)
    if not len(p):
        return None
    mats = part[tuple(p.T)]
    n = np.array(hull.shape)
    guess = np.array([at[0] / u + n[0] / 2, -at[1] / u + n[1] / 2, (at[2] if len(at) > 2 else 0) / u]) - np.array(part.shape) / 2
    best = (0.0, None)
    for dx in range(-3, 4):
        for dy in range(-3, 4):
            for dz in range(-3, 4):
                o = np.round(guess).astype(int) + (dx, dy, dz)
                q = p + o
                if (q < 0).any() or (q >= n).any():
                    continue
                k = float((hull[tuple(q.T)] == mats).mean())
                if k > best[0]:
                    best = (k, o)
    return best[1] if best[0] > 0.9 else None


def files(key):
    """The hull, and every other model that shows a piece of it: [(sheet, offset)]."""
    full = Sheet("vx_ship_" + key)
    out = [(full, np.zeros(3, int))]
    if full.man.get("bare"):
        bare = Sheet("vx_ship_%s_bare" % key)
        off = (np.array(full.shape) - np.array(bare.shape)) // 2
        off[2] = 0
        out.append((bare, off))
        u = V.VOXEL * float(full.man.get("fine", 1.0))
        for p in full.man.get("works", []):
            if p.get("move") == "wing" and os.path.exists(os.path.join(V.OUT, str(p["model"]) + ".json")):
                s = Sheet(p["model"])
                if "from" in p:                          # wings.py says where it cut it
                    a = p["from"]
                    o = np.array([a[0], full.shape[1] - a[1] - s.shape[1], a[2]])
                else:
                    o = place(s.g, full.g, p["at"], u)
                if o is None:
                    print("   %s: not found in the hull, left as it is" % p["model"])
                else:
                    out.append((s, o))
    return out


def undo(key):
    path = os.path.join(KEPT, key + ".npz")
    man = json.load(open(os.path.join(V.OUT, "vx_ship_%s.json" % key)))
    if not man.get("belly"):
        return
    with np.load(path) as z:
        for name in {k.rsplit(":", 1)[0] for k in z.files}:
            s = Sheet(name)
            i, old = z[name + ":at"], z[name + ":was"]
            s.g.reshape(-1)[i] = old
            s.man.pop("belly", None)
            s.save()


def paint(key):
    undo(key)
    made = files(key)
    full = made[0][0]
    f = float(full.man.get("fine", 1.0))
    plain = full.g.copy()
    b = Belly(plain, f)
    draw(b, key)
    new = b.back()
    # only what shows from below, and never through to the deck
    k = np.arange(plain.shape[2])[None, None, :]
    low = np.where((plain > 0).any(axis=2), (plain > 0).argmax(axis=2), 9999)
    band = (k >= low[:, :, None]) & (k < low[:, :, None] + int(REACH / f))
    new = np.where(band & (plain > 0), new, plain)
    cut = np.zeros(plain.shape, bool)                    # where parts were taken out of the bare hull
    if len(made) > 1:
        bare, off = made[1]
        q = np.zeros(plain.shape, np.uint8)
        q[tuple(slice(o, o + n) for o, n in zip(off, bare.shape))] = bare.g
        cut = (plain > 0) & (q == 0)
    new = np.where(cut & (new == 0), plain, new)
    kept = {}
    for s, o in made:
        i = np.argwhere(s.g > 0)
        j = i + o
        a, w = plain[tuple(j.T)], new[tuple(j.T)]
        roof = s.shape[2] - 1 - (s.g[:, :, ::-1] > 0).argmax(axis=2)
        hit = (a == s.g[tuple(i.T)]) & (a != w) & (i[:, 2] < roof[i[:, 0], i[:, 1]])      # the top is never touched
        i, w = i[hit], w[hit]
        kept[s.name + ":at"] = np.ravel_multi_index(tuple(i.T), s.g.shape).astype(np.uint32)
        kept[s.name + ":was"] = s.g[tuple(i.T)].astype(np.uint8)
        s.g[tuple(i.T)] = w
        s.man["belly"] = True
        s.save()
    os.makedirs(KEPT, exist_ok=True)
    np.savez_compressed(os.path.join(KEPT, key + ".npz"), **kept)
    print("%-14s %d voxels, on %s" % (key, len(kept[full.name + ":at"]), ", ".join(s.name for s, _ in made)))


def main(args):
    names = [a for a in args if not a.startswith("--")] or EVERY
    for n in names:
        undo(n) if "--undo" in args else paint(n)


if __name__ == "__main__":
    main(sys.argv[1:])
