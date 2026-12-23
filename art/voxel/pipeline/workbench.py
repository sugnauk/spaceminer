"""Galaxy at Large: the crafting bench in your workshop (stations/craft_bench.gd):
up to three robot arms over a steel bench, tools and a schematic behind, bins of ore
on the left, a tray for finished pieces on the right. The arms are frames; the
piece they build is the item's own model, drawn by the game.

Run from the repo root:
    python3 art/voxel/pipeline/workbench.py [names...] [--fast]

vx_wb_bench        the bench without its arms, 76 x 30 world voxels. BED is
                   where the piece stands, TRAY where finished ones do
vx_wb_arm_l_*      left arm: 0..FOLD-1 unfolds from rest, then LOOP frames of
vx_wb_arm_r_*      work, over and over (r: the same, mirrored)
vx_wb_arm_t_*      the third arm, hung from the tool wall's top rail

vx_wb_medpens      two medpens in a case, for the bench's screen

Keep BED, TRAY, ARM_AT, TOP_AT, FOLD and LOOP in step with craft_bench.gd.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V as F  # noqa: E402

W, D, H = 76, 30, 40
TOP = 11
BED = 12.5                      # up from the floor, at x 0, y 1
TRAY = (27, -4)                 # its middle; the plate is TOP + 0.5 up
ARM_AT = (13, 2)                # centre of an arm's model: 13 out from the middle, 2 back
TOP_AT = (0, 5)                 # the same for the hanging arm
FOLD, LOOP = 4, 12
ORES = ("copper", "steel", "rock_metal", "gold", "crystal", "neon_violet", "rust", "blue")


def cabinet(m):
    m.block(-35, -8, 0, 35, 13, 1.5, "umbra_black")
    m.block(-36, -9, 1.5, 36, 14, TOP - 1, "gunmetal", r=2)
    for k in range(6):
        a = -34.5 + k * 11.5
        m.box(a + .5, -9.01, 3, a + 11, -8.5, TOP - 2, "gunmetal2")
        m.box(a + .5, -9.01, TOP - 4.5, a + 11, -8.5, TOP - 4, "umbra_black")
        m.box(a + 3.75, -9.5, TOP - 3.5, a + 7.75, -9, TOP - 3, "steel")
    m.block(-36.5, -9.5, TOP - 1, 36.5, 14.5, TOP, "steel2", r=2)
    m.box(-34, -9.5, 1.5, 34, -9, 2, "cyan_dim")
    for x in range(-34, 36, 4):
        m.box(x, -9.5, TOP - .5, x + 2, -8.5, TOP, "hazard" if (x // 4) % 2 else "hazard_k")


def tool_wall(m, rnd):
    m.box(-35, 12, TOP, 35, 14, 36, "umbra_black")
    m.box(-36, 11, 36, 36, 14.5, 38, "gunmetal")
    m.box(-33, 10.9, 36.5, 33, 11.2, 37.3, "lamp_amber")
    for k in range(17):
        x = -33 + k * 4.1
        if -14 < x < 13:
            continue
        t = 33 - rnd.randint(0, 3)
        kind = k % 4
        if kind == 0:           # spanner
            m.box(x, 11, t - 10, x + 1, 12, t, "steel")
            m.box(x - .8, 11, t - 2, x + 1.8, 12, t, "steel")
            m.box(x, 10.9, t - 1, x + 1, 12, t, "umbra_black")
        elif kind == 1:         # driver
            m.box(x, 11, t - 4, x + 1.5, 12, t, "red2")
            m.box(x + .5, 11, t - 10, x + 1, 12, t - 4, "steel")
        elif kind == 2:         # hammer
            m.box(x + .3, 11, t - 9, x + 1.2, 12, t, "wood_warm")
            m.box(x - 1, 11, t - 2, x + 2.5, 12, t, "steel2")
        else:                   # drill
            m.box(x - .5, 10.5, t - 4, x + 2.5, 12, t, "opt_yellow")
            m.box(x, 10.5, t - 8, x + 1, 12, t - 4, "umbra_black")
            m.box(x + 2, 10.4, t - 3, x + 4, 12, t - 1.5, "steel")
    # the schematic
    m.box(-12.5, 11.4, 16.5, 12.5, 12.4, 34.5, "umbra_black")
    m.box(-12, 10.9, 17, 12, 11.4, 34, "cyan_dim")
    for i in range(7):
        z = 32.5 - i * 2
        m.box(-11, 10.89, z, -11 + rnd.uniform(3, 8), 11.4, z + .5, "cyan")
    for a in range(0, 360, 6):          # a drawing of a round part, with its axes
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        for r in (6.2, 3):
            m.box(5 + r * c - .25, 10.89, 25.5 + r * s - .25, 5 + r * c + .25, 11.4, 25.5 + r * s + .25, "cyan")
    m.box(-2.5, 10.89, 25.25, 12, 11.4, 25.75, "cyan")
    m.box(4.75, 10.89, 18.5, 5.25, 11.4, 33, "cyan")
    # shelves of ingots either side
    for x0 in (-34, 16):
        m.box(x0, 10.5, 16, x0 + 18, 12, 16.5, "wood_warm")
        for i in range(7):
            x = x0 + 1 + i * 2.4
            m.block(x, 9.5, 16.5, x + 1.8, 11.8, 19 if x0 < 0 else 18.5, ORES[(i + (0 if x0 < 0 else 3)) % 8])


def bench():
    m = F.Model(W, D, H)
    rnd = random.Random(3)
    cabinet(m)
    tool_wall(m, rnd)
    # the bed the piece is built on
    m.block(-13, -6, TOP, 13, 8, TOP + 1, "umbra_black", r=2)
    m.block(-11, -4.5, TOP + 1, 11, 6.5, BED, "gunmetal2", r=1.5)
    for x in (-10, 8):
        m.box(x, -4.5, TOP + 1, x + 2, 6.5, BED, "opt_yellow")
    # the arms' feet
    for x in (-21, 21):
        m.bar((x, 3, TOP), (x, 3, TOP + 2), 4, "umbra_black")
        for a in range(4):
            m.dot(x + 3 * math.cos(a * 1.57 + .8), 3 + 3 * math.sin(a * 1.57 + .8), TOP + 2, "steel", .5)
    # bins of ore
    for i in range(3):
        x = -31 + i * 6
        m.block(x - 2.6, -7.5, TOP, x + 2.6, -1.5, TOP + 3, "helix_white2" if i % 2 else "teal2", r=.5)
        m.box(x - 2, -7, TOP + 1, x + 2, -2, TOP + 3.1, "dark")
        for _ in range(12):
            m.dot(x + rnd.uniform(-1.5, 1.5), rnd.uniform(-6.3, -2.7), TOP + 2.2 + rnd.random(), ORES[i * 2], .9)
    # the tray, with a lamp for each job the bench can hold
    x, y = TRAY
    m.block(x - 7, y - 4.5, TOP, x + 7, y + 4.5, TOP + .5, "gunmetal")
    m.box(x - 6, y - 3.5, TOP + .4, x + 6, y + 3.5, TOP + .6, "umbra_black2")
    return m


def reach(s, w, l1, l2):
    """The elbow of an arm from s to wrist w: links l1 and l2, bent upward."""
    s, w = np.array(s, float), np.array(w, float)
    v = w - s
    d = min(float(np.linalg.norm(v)), l1 + l2 - .01)
    u = v / np.linalg.norm(v)
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = math.sqrt(max(0.0, l1 * l1 - a * a))
    up = np.array([0, 0, 1.0]) - u * u[2]
    return s + u * a + up / np.linalg.norm(up) * h


def tip_at(k):
    """Where the left arm's torch is in frame k (from the middle of the bench)."""
    a = k * math.tau / LOOP
    return np.array([-4.5 + 4.5 * math.sin(a), 1 + 2.5 * math.sin(2 * a), 24.5 + 1.2 * math.cos(3 * a)])


def arm(k):
    m = F.Model(42, 18, H)
    rest = np.array([-13.0, 3.0, 29.0])
    if k < FOLD:
        q = k / FOLD
        q = q * q * (3 - 2 * q)
        t = rest * (1 - q) + tip_at(0) * q
    else:
        t = tip_at(k - FOLD)
    off = np.array([ARM_AT[0], -ARM_AT[1], 0])           # into this model's own frame
    s, t = np.array([-21, 3, 16.5]) + off, t + off
    w = t + np.array([-3.5, .5, 6])
    e = reach(s, w, 15, 13)
    foot = np.array([-21, 3, TOP + 2]) + off
    m.bar(foot, foot + [0, 0, 2.5], 3.4, "orange")
    m.bar(foot + [0, 0, .5], foot + [0, 0, 1], 3.6, "umbra_black")
    m.bar(s, e, 2, "orange", r2=1.5)
    m.bar(s + [-1.2, -1.2, 1], e + [-1.2, -1.2, -1], .5, "umbra_black")
    m.dot(*s, "umbra_black", 2.7)
    m.dot(s[0], s[1] - 2.5, s[2], "steel", 1.1)
    m.dot(*e, "umbra_black", 2.4)
    m.dot(e[0], e[1] - 2.2, e[2], "steel", 1.1)
    m.bar(e, w, 1.5, "orange", r2=1.1)
    m.dot(*w, "umbra_black", 1.7)
    m.bar(w, t + (w - t) * .25, .9, "steel", r2=.6)
    m.bar(t + (w - t) * .25, t, .6, "copper", r2=.4)
    return m


def top_arm(k):
    """The third arm: hangs from the rail and works on the back of the piece."""
    m = F.Model(20, 20, 46)
    off = np.array([-TOP_AT[0], -TOP_AT[1], 0])

    def at(i):
        a = i * math.tau / LOOP
        return np.array([5 * math.sin(a + 1), 3.5 + 1.2 * math.cos(2 * a), 26 + 1.0 * math.sin(3 * a)])
    rest = np.array([3.0, 7.0, 31.0])
    if k < FOLD:
        q = k / FOLD
        q = q * q * (3 - 2 * q)
        t = rest * (1 - q) + at(0) * q
    else:
        t = at(k - FOLD)
    s, t = np.array([0, 9.5, 37.0]) + off, t + off
    w = t + np.array([0, 1.5, 5])
    e = reach(s, w, 7, 7)
    m.block(s[0] - 3.5, s[1] - 1.5, 35.5, s[0] + 3.5, s[1] + 3, 39, "umbra_black", r=1)
    m.box(s[0] - 3, s[1] - 1.7, 36.5, s[0] + 3, s[1] - 1.4, 37.5, "opt_yellow")
    m.bar(s, e, 1.7, "orange", r2=1.4)
    m.dot(*s, "umbra_black", 2.2)
    m.dot(*e, "umbra_black", 2.0)
    m.dot(e[0] - 1.8, e[1], e[2], "steel", 1.0)
    m.bar(e, w, 1.3, "orange", r2=1.0)
    m.dot(*w, "umbra_black", 1.5)
    m.bar(w, t + (w - t) * .25, .8, "steel", r2=.6)
    m.bar(t + (w - t) * .25, t, .6, "copper", r2=.4)
    return m


def right(m):
    m.g = m.g[::-1].copy()
    return m


def medpens():
    """Two medpens in their case: what a bio gland makes."""
    m = F.Model(20, 16, 8)
    m.block(-8, -5.5, 0, 8, 5.5, 3, "white", r=1.5)
    m.box(-7, -4.5, 2, 7, 4.5, 3.5, "umbra_black")
    m.box(-7, -4.5, 1.5, 7, 4.5, 2, "gunmetal2")
    for y in (-2.2, 2.2):
        m.bar((-5.5, y, 3), (1, y, 3), 1.5, "white", r2=1.5)
        m.bar((1, y, 3), (3, y, 3), 1.5, "cyan_dim", r2=1.5)
        m.bar((3, y, 3), (5.5, y, 3), 1.5, "red2", r2=1.1)
        m.box(-6.5, y - .8, 2, -5.5, y + .8, 4, "steel")
    m.box(-1, -6, .5, 1, -5.5, 2.5, "red2")
    return m


MODELS = {"vx_wb_bench": bench, "vx_wb_medpens": medpens}
for _k in range(FOLD + LOOP):
    MODELS["vx_wb_arm_l_%d" % _k] = lambda k=_k: arm(k)
    MODELS["vx_wb_arm_r_%d" % _k] = lambda k=_k: right(arm(k))
    MODELS["vx_wb_arm_t_%d" % _k] = lambda k=_k: top_arm(k)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        mdl = MODELS[n]()
        man = mdl.export(n, blend=not fast, preview=not fast and n == "vx_wb_bench")
        print(n, "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
