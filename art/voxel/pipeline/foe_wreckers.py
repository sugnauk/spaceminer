"""The Wreckers' specialists on foot (vx_wr_<kind><pose>): a pirate crew in tar
black and hazard yellow who break ships up for a living. The plain crew
(trooper, hooded one, heavy, skipper) are enemies.py's "wrecker" looks.

Run from the repo root:
    python3 art/voxel/pipeline/foe_wreckers.py [names...] [--fast]

| Model | What |
|---|---|
| harpooner | a line gun with a reel, spare irons on the back; "iron" flies on a line of "link" |
| sapper | a pack of charges, one in hand; "charge", "charge_on" on the floor |
| burner | two tanks and a lance |
| mortar | a tube on the back, set up to fire; "shell" flies |
| bike | a rider on a jet sled with twin guns |

Everyone faces +x and carries their own weapon. foe_wreckers.gd MOVES plays the
frames. On foot: "" standing, "_w0".."_w3" walking, "_b0", "_b1" a blow up
close. All: "_fall0", "_fall1", "_down".

| | Moves |
|---|---|
| harpooner | "_c" braced, "_a" fired, the line out, "_r" a new iron in |
| sapper | "_p" kneeling to set a charge |
| burner | "_c" pilot lit, "_a" the jet leaving the lance |
| mortar | "_k" kneeling at the tube, "_c" a shell over it, "_a" fired |
| bike | "_a" guns firing, "_l", "_r" leaning over, "_s0".."_s3" spinning out |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import enemies as E  # noqa: E402
import figure as F  # noqa: E402
import suits as S  # noqa: E402
from finer import V, noise3  # noqa: E402
from foe_robots import plate, shell  # noqa: E402
from vharr_brood import trim  # noqa: E402
from vharr_foot import model, ring, topple, unit  # noqa: E402

M = V.M
WALK = {"_w0": "walk0", "_w1": "walk0h", "_w2": "walk1", "_w3": "walk1h"}
FALL = ("_fall0", "_fall1", "_down")
BLK = dict(tier=2, main="umbra_black", main2="gunmetal2", trim="hazard", glow="neon_amber", cloth="soot", coat="dark", sash=None, hold="rifle")
LOOKS = {                                                      # suits.py SETS' own keys
    "harpooner": dict(BLK, cls=1, chest="ribs", wear=("belt2",), pads=("plate", "spike"), legs="plated", boots="cuff", trim="ivory2"),
    "sapper": dict(BLK, cls=0, chest="rig", wear=("cross",), pads=("", "cap"), legs="trousers", boots="cuff", sash=("hazard", "opt_yellow2"), main="gunmetal2"),
    "burner": dict(BLK, cls=2, chest="slab", wear=("ring",), pads=("plate", "plate"), legs="heavy", boots="tall", trim="copper", main="opt_iron2", main2="bark2"),
    "mortar": dict(BLK, cls=1, chest="slab", wear=("belt2",), pads=("cap", "cap"), legs="plated", boots="cuff", sash=("hazard", "opt_yellow2"), main="gunmetal2", main2="bark2"),
    "bike": dict(BLK, cls=0, chest="rig", wear=("half",), pads=("spike", ""), legs="trousers", boots="cuff", trim="ivory2"),
}


# ------------------------------------------------------------------- heads


def head_harpooner(m):
    # a sou'wester over a bone jaw
    S.shell(m, "gunmetal2", jaw="dark")
    S.rbox(m, -5, -5, 36, 5, 5, 40, "umbra_black")
    m.box(-7, -6, 27, -4, 6, 38, "umbra_black")
    m.box(4, -5, 38, 7, 5, 39, "umbra_black")
    m.box(4, -4, 28, 6, 4, 33, "ivory2")
    for y in (-3, -1, 1, 3):
        m.box(5, y, 28, 6.5, y + 1, 31, "dark")
    S.sym(m, 5, 1, 34, 6, 4, 36, "neon_amber")


def head_sapper(m):
    E.head_wrecker_b(m)


def head_burner(m):
    # a copper blast mask with one hot slot
    S.shell(m, "opt_iron2")
    S.rbox(m, 0, -6, 27, 7, 6, 40, "copper")
    m.box(6, -5, 28, 8, 5, 39, "rusty")
    m.box(7, -4, 34, 8.5, 4, 36, "dark")
    m.box(7, -3.5, 34.5, 8.6, 3.5, 35.5, "fire_orange")
    for y in (-3, -1, 1, 3):
        m.box(7, y - 0.5, 29, 8.6, y + 0.5, 32, "dark")


def head_mortar(m):
    # a tin hat, ear cups, a rag over the mouth
    S.shell(m, "bark2", jaw="dark", top=38)
    S.rbox(m, -6, -6, 35, 6, 6, 39, "gunmetal2")
    m.box(-6, -6, 35, 6, 6, 36, "hazard", only_solid=True)
    S.sym(m, -2, 5, 30, 2, 8, 35, "hazard")
    m.box(4, -4, 27, 6, 4, 32, "ivory2")
    S.sym(m, 5, 1, 33, 6, 4, 35, "neon_amber")


def head_bike(m):
    # flying goggles, a bone jaw, a long red scarf
    S.shell(m, "umbra_black")
    S.rbox(m, -6, -5, 34, 5, 5, 40, "umbra_black")
    m.box(4, -5, 32, 7, 5, 36, "neon_amber2")
    m.box(5, -4, 33, 7.2, 4, 35, "neon_amber")
    m.box(4, -4, 27, 6, 4, 32, "ivory")
    for y in (-3, -1, 1):
        m.box(5, y, 28, 6.5, y + 1, 31, "dark")
    S.seg(m, (-5, 0, 33), (-11, 1, 31), 1.6, "war_red2")
    S.seg(m, (-11, 1, 31), (-17, -1, 33), 1.3, "war_red")


def person(name, arm="idle", leg=None, size=(60, 44, 44), dx=0, up=0):
    """Legs, arms, torso and head on the shared figure, set in a bigger block."""
    d = dict(LOOKS[name])
    S.LOOSE[name] = d
    leg = leg or ("idle" if arm in F.GUN_ARMS else arm)
    try:
        lg, ar, to = S.legs(name, leg), S.arms(name, arm), S.torso(name)
    finally:
        del S.LOOSE[name]
    if d["sash"]:
        S.sash(to, F.figure("idle"), mat=d["sash"][0], mat2=d["sash"][1])
    globals()["head_" + name](to)
    drop = F.SIT_DROP if leg in F.LOW else 0

    def lowered(p, n):
        if n > 0:
            p.g = np.concatenate([p.g[:, :, n:], np.zeros_like(p.g[:, :, :n])], 2)
    lowered(to, drop)
    lowered(ar, drop - F.figure(arm).drop)
    g = lg.g.copy()
    for p in (to, ar):
        s = (p.g != 0) & (p.g != S.MASK)
        g[s] = p.g[s]
    for o in ("orange", "orange2"):
        g[g == M[o]] = M[d["trim"]]
    g[g == S.MASK] = 0
    m = model(*size)
    i, j, k = int(m.sx / 2 - 18 + dx * 2), int(m.sy / 2 - 16), int(up * 2)
    kk = min(52, m.sz - k)
    b = m.g[i:i + 36, j:j + 32, k:k + kk]
    s = g[:, :, :kk] != 0
    b[s] = g[:, :, :kk][s]
    return m


def stance(pose):
    """(arms, legs) for the walk and the blow."""
    if pose in WALK:
        return "rifle", WALK[pose]
    return {"_b0": ("swing0", "walk0"), "_b1": ("swing1", "walk1")}.get(pose, ("rifle", "idle"))


# ------------------------------------------------------------- the crew's gear


def spear(m, p, n, d=(1, 0, 0)):
    """A barbed iron n long from p along d, steel behind a bone head."""
    p, d = np.array(p, float), unit(d)
    side = unit(np.cross(d, (0, 0.1, 1)))
    up = np.cross(side, d)
    m.bar(p, p + d * (n - 3), 0.6, "bare_metal")
    m.bar(p + d * (n - 3.4), p + d * (n + 1.4), 1.3, "ivory", r2=0.3)
    for a in range(3):
        c, s = math.cos(a * math.tau / 3 + 0.5), math.sin(a * math.tau / 3 + 0.5)
        m.bar(p + d * (n - 2), p + d * (n - 5) + side * c * 2.6 + up * s * 2.6, 0.65, "ivory2", r2=0.35)


def charge(m, p, live, r=3.0):
    x, y, z = p
    m.bar((x - 3, y, z), (x + 3, y, z), r, "hazard")
    X, Y, Z = m._grid()
    m.fill((np.hypot(Y - y, Z - z) <= r + 0.3) & (np.abs(np.abs(X - x) - 1.6) < 0.55), "dark")
    for e in (-1, 1):
        m.bar((x + e * 3, y, z), (x + e * 4.6, y, z), r * 0.8, "gunmetal2")
    m.dot(x, y, z + r, "gunmetal2", 1.4)
    m.dot(x, y, z + r + 1.2, "neon_red" if live else "lamp_red_dim", 1.0)


def tube(m, a, b, r=2.0):
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    m.bar(a, b, r, "olive2")
    for t in (0.12, 0.55, 0.95):
        m.bar(a + d * (t - 0.03), a + d * (t + 0.03), r + 0.45, "gunmetal2")
    m.bar(b, b + unit(d) * 0.6, r - 0.7, "dark")


def bomb(m, p, d):
    p, d = np.array(p, float), unit(d)
    m.bar(p, p + d * 4.5, 1.7, "hazard")
    m.bar(p + d * 1.8, p + d * 2.4, 1.9, "dark")
    m.bar(p + d * 4.5, p + d * 7, 1.5, "gunmetal2", r2=0.4)
    m.bar(p - d * 2.6, p, 0.9, "gunmetal2")
    s = unit(np.cross(d, (0, 1, 0.1)))
    for q in (s, np.cross(s, d)):
        m.bar(p - d * 2.4 - q * 1.8, p - d * 2.4 + q * 1.8, 0.4, "bare_metal")


# ------------------------------------------------------------------ the crew


def harpooner(pose):
    arm, leg = stance(pose)
    m = person("harpooner", arm, leg, (64, 44, 44))
    if pose in ("_b0", "_b1"):                                 # it stabs with a spare iron
        spear(m, (-4, -5, 25) if pose == "_b0" else (3, -4, 14), 15, (1, 0.05, 0.1 if pose == "_b0" else -0.2))
        ring(m, (-5, 3.6, 9), 3.2, "y", 2.4, "ter_path")
        m.bar((-7, 3.4, 5), (-3, 3.4, 15), 1.6, "gunmetal2")
    else:
        y, z = -2.6, 10.6
        m.bar((-3, y, z), (9, y, z), 1.7, "gunmetal2")
        m.bar((9, y, z), (14, y, z), 1.25, "bare_metal")
        for x in (2, 8.6, 13.6):
            ring(m, (x, y, z), 2.1 if x < 9 else 1.7, "x", 1.0, "hazard" if x == 8.6 else "gunmetal")
        w = 2.5 if pose == "_a" else 3.2                       # the reel, thinner with the line out
        ring(m, (4.6, y - 2.6, z - 0.8), w, "y", 2.4, "ter_path")
        for k in (2.6, 4.0):
            ring(m, (4.6, y - k, z - 0.8), 3.6, "y", 0.5, "gunmetal")
        ring(m, (4.6, y - 2.6, z - 0.8), 1, "y", 4.4, "brass")
        if pose == "_r":
            spear(m, (17, y - 0.6, z + 2.2), 8, (1, 0, -0.1))
        elif pose != "_a":
            spear(m, (12, y, z), 8)
        if pose == "_c":
            m.dot(8.6, y, z + 2.4, "neon_amber", 1.0)
    for k in range(3):                                         # spare irons and a coil on the back
        m.bar((-6.0, -2.5 + k * 2.4, 6), (-7.4, -3.4 + k * 3.2, 22), 0.55, "bare_metal")
        m.bar((-7.4, -3.4 + k * 3.2, 22), (-7.7, -3.6 + k * 3.4, 25), 1.0, "ivory2", r2=0.3)
    X, Y, Z = m._grid()
    R = np.hypot(Y, Z - 11.4)
    m.fill(np.hypot(R - 3.6, X + 6.2) < 1.2, "ter_path")
    m.fill((np.hypot(R - 3.6, X + 6.2) < 1.3) & (np.mod(np.arctan2(Z - 11.4, Y) * 6, 2) < 0.7), "bark2")
    return m


def sapper(pose):
    arm, leg = stance(pose)
    size = (52, 44, 44)
    if pose in WALK:
        m = person("sapper", "swing0", leg, size)              # at a run, a live one over its head
        charge(m, (1.5, -4.6, 24.6), True)
    elif pose == "_p":
        m = person("sapper", "work0", "kneel", size)
        charge(m, (11, 0, 3.0), True)
    elif pose in ("_b0", "_b1"):                               # a wrecking bar
        m = person("sapper", arm, leg, size)
        a, b = ((-1, -4.6, 21), (-9, -5.4, 29)) if pose == "_b0" else ((7, -3.6, 14), (18, -1.6, 8.6))
        m.bar(a, b, 0.8, "bare_metal")
        m.bar(b, (b[0] + 1.6, b[1] + 0.6, b[2] - 2.4), 0.8, "hazard")
    else:
        m = person("sapper", "carry", "idle", size)
        charge(m, (6.4, 0, 9.6), False)
    dz = -3 if pose == "_p" else 0
    hot = pose in WALK or pose == "_p"
    for yy, zz in ((-2.4, 13), (2.4, 13), (-2.4, 8.6), (2.4, 8.6)):
        zz += dz
        m.bar((-5.6, yy, zz - 1.4), (-5.6, yy, zz + 1.8), 1.9, "hazard")
        m.bar((-5.6, yy, zz - 0.4), (-5.6, yy, zz + 0.4), 2.1, "dark")
        m.dot(-7.4, yy, zz + 0.4, "neon_red" if hot else "lamp_red_dim", 0.7)
    for s in (-4.6, 4.6):
        m.bar((-4, s, 10.8 + dz), (-7.0, s, 10.8 + dz), 0.6, "bark2")
    return m


def burner(pose):
    arm, leg = stance(pose)
    m = person("burner", arm, leg, (56, 44, 44))
    y, z = -2.6, 10.4
    for s in (-1, 1):
        m.bar((-7.2, s * 2.9, 6), (-7.2, s * 2.9, 16.5), 2.7, "war_red2")
        m.dot(-7.2, s * 2.9, 17.2, "gunmetal2", 2.0)
        m.bar((-7.2, s * 2.9, 11), (-7.2, s * 2.9, 12.2), 2.95, "ivory2")
        m.bar((-7.2, s * 2.9, 18), (-7.2, s * 2.9, 20), 0.7, "brass")
    m.bar((-7.2, -2.9, 20), (-7.2, 2.9, 20), 0.6, "brass")
    if pose in ("_b0", "_b1"):                                 # it clubs you with the lance
        a, b = ((-3, -5, 25), (-13, -5, 28)) if pose == "_b0" else ((6, -4, 14), (18, -1.5, 9))
        d = unit(np.array(b) - np.array(a))
        m.bar(a, np.array(a) + d * 6, 1.4, "gunmetal2")
        m.bar(np.array(a) + d * 6, b, 0.8, "bare_metal")
        m.bar(b, np.array(b) + d * 3, 1.1, "copper", r2=1.9)
        m.sag((-7, -4.5, 8), a, 2.0, 0.7, "dark")
    else:
        m.sag((-7, -4.5, 8), (1, y - 0.8, z - 1.2), 2.5, 0.7, "dark")
        m.bar((0, y, z), (8, y, z), 1.5, "gunmetal2")
        m.bar((8, y, z), (15, y, z), 0.8, "bare_metal")
        m.bar((14, y, z), (17.5, y, z), 1.1, "copper", r2=1.9)
        m.bar((5, y, z - 1.5), (13, y, z - 1.8), 0.6, "brass")
        m.dot(17.6, y, z - 2.2, "fire_yellow", 1.5 if pose == "_c" else 0.9)
        if pose == "_c":
            m.dot(19, y, z - 0.8, "fire_orange", 1.6)
        if pose == "_a":
            m.dot(19.4, y, z, "fire_white", 2.0)
            m.bar((19, y, z), (25, y, z), 1.6, "fire_yellow", r2=2.6)
    n = noise3(m.g.shape, 2, 3)
    m.g[(m.g == M["copper"]) & (n > 0.7)] = M["rusty"]
    m.g[(m.g == M["war_red2"]) & (n < 0.2)] = M["rusty"]
    return m


def mortar(pose):
    if pose not in ("_k", "_c", "_a"):
        arm, leg = stance(pose)
        m = person("mortar", arm if pose in ("_b0", "_b1") else "idle", leg, (56, 44, 44))
        tube(m, (-6.4, -3.4, 5), (-7.4, 4.4, 26), 2.1)
        ring(m, (-8.6, -1.5, 12), 4.2, "x", 1.2, "gunmetal")
        if pose == "_b0":
            bomb(m, (-3, -5, 26), (0.3, 0, 1))
        elif pose == "_b1":
            bomb(m, (7, -4, 13), (1, 0.2, -0.4))
        return m
    m = person("mortar", "work1" if pose == "_c" else "work0", "kneel", (64, 40, 50), dx=-10)
    tube(m, (4.6, 0, 2), (11.4, 0, 17.5), 2.4)
    for s in (-1, 1):
        m.bar((9.5, 0, 12), (14, s * 4.4, 0.6), 0.6, "bare_metal")
    m.cylinder((4, 0, 0.8), 4.2, 1.2, "z", "gunmetal")
    if pose == "_c":
        bomb(m, (12.6, 0, 20.4), (0.4, 0, 1))
    if pose == "_a":
        m.dot(12.8, 0, 20.5, "fire_white", 2.2)
        m.dot(13.8, 0, 23.4, "fire_yellow", 2.6)
        m.dot(14.8, 0, 26.4, "smoke", 2.4)
        m.dot(13.2, 1.8, 26, "smoke", 1.8)
    for k in (-1, 1):
        m.bar((-5 + k * 1.5, 10, 1.5), (-5 + k * 1.5, 10, 5.5), 1.4, "hazard")
        m.dot(-5 + k * 1.5, 10, 6, "gunmetal2", 1.2)
    return m


def bike(pose):
    """A rider on a jet sled, low over the ground on two skids."""
    fire, out = pose == "_a", pose[:2] == "_s"
    m = person("bike", "aim", "sit", (88, 48, 48), dx=-5, up=8.5)
    N, D = "umbra_black", "gunmetal2"
    m.bar((-15, 0, 10), (12, 0, 9), 3.0, D, r2=2.2)
    plate(m, (4, 0, 9.4), (15, 4.4, 5.6), (0.4, 0, 1), 0.2, N, "ivory2", w=0.1)
    plate(m, (-13, 0, 10), (9, 5.4, 5.6), (-0.6, 0, 1), 0.0, N, "hazard", w=0.1)
    m.bar((-9, 0, 12.6), (-1, 0, 12.4), 2.0, "bark2")
    m.bar((10, 0, 9.6), (22, 0, 7.4), 2.4, N, r2=1.0)
    m.bar((21, 0, 7.6), (26, 0, 6.6), 0.9, "ivory2", r2=0.3)
    for sd in (-1, 1):
        dead = out and sd > 0                                  # one engine gone: that is why it spins
        m.bar((12, sd * 1.4, 8), (17, sd * 6.0, 5), 1.1, D)
        m.bar((9, sd * 6.4, 4.4), (24, sd * 6.4, 4.8), 1.5, D, r2=0.8)
        m.bar((10, sd * 6.4, 3.0), (20, sd * 6.4, 3.2), 0.8, "neon_amber")
        m.bar((-20, sd * 5.4, 10), (-7, sd * 5.0, 9), 2.7, D, r2=2.1)
        a, b, r, n = np.array((-7, sd * 5, 9.0)), np.array((-19, sd * 5.4, 10.0)), 3.6, (0, sd, 0.5)
        shell(m, a, b, r, n)
        m.bar((-21.6, sd * 5.4, 10), (-20, sd * 5.4, 10), 2.0, "dark" if dead else "fire_yellow")
        if dead:
            for k, c in enumerate(("fire_orange", "smoke", "soot")):
                m.dot(-20 - k * 3, sd * 6, 12 + k * 3.2, c, 2.2 + k * 0.5)
        else:
            m.bar((-27 - 5 * fire, sd * 5.4, 10), (-21.6, sd * 5.4, 10), 0.5, "fire_orange", r2=1.7)
        m.bar((-16, sd * 5.2, 5), (-8, sd * 5, 5), 1.0, "neon_amber2")
        m.bar((4, sd * 4.4, 7.6), (15, sd * 3.6, 8), 0.9, "bare_metal")
        m.bar((15, sd * 3.6, 8), (17, sd * 3.6, 8), 1.2, "dark")
        if fire:
            m.dot(18.6, sd * 3.6, 8, "fire_white", 1.2)
            m.bar((18, sd * 3.6, 8), (23.5, sd * 3.6, 8.2), 1.2, "fire_yellow", r2=0.4)
    m.bar((2, -4, 21), (2, 4, 21), 0.6, "bare_metal")
    m.bar((3.6, 0, 13), (2, 0, 21), 0.9, D)
    m.dot(13, 0, 12, "neon_amber", 1.2)
    m.bar((-17, 3, 14), (-20, 4, 27), 0.4, "bare_metal")
    X, Y, Z = m._grid()                                        # its colours on a whip
    m.fill((np.abs(Y - 4 - 0.6 * np.sin(X * 0.7)) < 0.5) & (X > -29) & (X < -19.6) & (Z > 20.5 + (-19.6 - X) * 0.25) & (Z < 26.6 - (-19.6 - X) * 0.1), "war_red2")
    m.g[m.g == M["ter_conc2"]] = M[N]                          # shell() paints in robot pale
    lean = {"_l": 20, "_r": -20, "_s0": 14, "_s1": -10, "_s2": 18, "_s3": -16}.get(pose, 0)
    return topple(m, lean, "x") if lean else m


# --------------------------------------------------------------------- export

CREW = {"harpooner": harpooner, "sapper": sapper, "burner": burner, "mortar": mortar, "bike": bike}
OWN = {"harpooner": ("_c", "_a", "_r"), "sapper": ("_p",), "burner": ("_c", "_a"), "mortar": ("_k", "_c", "_a"), "bike": ("_a", "_l", "_r", "_s0", "_s1", "_s2", "_s3")}
BITS = ("iron", "charge", "charge_on", "shell", "link")


def poses(n):
    return ("",) + (() if n == "bike" else tuple(WALK) + ("_b0", "_b1")) + OWN[n] + FALL


def make(n, pose=""):
    if n in BITS:
        m = model(24, 12, 14)
        if n == "iron":
            spear(m, (-8, 0, 5), 14)
        elif n == "link":                                      # one link of a harpoon's line
            m.bar((-2.2, 0, 4), (2.2, 0, 4), 0.9, "bare_metal")
            m.bar((-1.0, 0, 4), (1.0, 0, 4), 1.2, "gunmetal2")
        elif n == "shell":
            bomb(m, (-2, 0, 5), (1, 0, 0))
        else:
            charge(m, (0, 0, 3), n == "charge_on")
        return m
    if pose not in FALL:
        return CREW[n](pose)
    k = FALL.index(pose)
    if n == "bike":                                            # over on its side
        return topple(bike("_s0" if k < 2 else "_s1"), (30, 65, 96)[k], "x", (0, 0, 0.8)[k])
    return topple(CREW[n]({"harpooner": "_a"}.get(n, "_w0" if n != "sapper" else "_b1")), (-26, -58, -88)[k], "y")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n in args or tuple(CREW) + BITS:
        for pose in ("",) if n in BITS else poses(n):
            m = make(n, pose)
            if n not in BITS:
                m = trim(m)
            m.soft = False
            m.extra["true_shade"] = True
            m.export("vx_wr_" + n + pose, blend=slow, preview=slow)
            print(n + pose, m.g.shape)


if __name__ == "__main__":
    main()
