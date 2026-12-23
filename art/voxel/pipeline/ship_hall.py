"""Galaxy at Large: SHIP HALL kit (stations/hall_dress.gd). What stands round
the ships in the grand ship hall: the crew's service gear, a big working
piece for each kind of ship, light rigs over the aisles and small clutter.

Run from the repo root:
    python3 art/voxel/pipeline/ship_hall.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. "orange" and
"orange2" take the draw's tint slot. Fine voxels (finer.py).

| Model | What |
|---|---|
| vx_gh_steps | rolling steps up to a hull |
| vx_gh_chest | red tool chest, a drawer open |
| vx_gh_power | ground power cart with its cable drum |
| vx_gh_hose | a hose coiled on the floor |
| vx_gh_rope | barrier: two posts and a rope |
| vx_gh_worklight | tripod lamp |
| vx_gh_jack | axle stand |
| vx_gh_cone | cone |
| vx_gh_mop | floor cleaning robot |
| vx_gh_cart | drinks cart |
| vx_gh_swatch | rack of hull paint samples |
| vx_gh_totem | lit screen on a post |
| vx_gh_vent | fan under a floor grate |
| vx_gh_reactor | a reactor core in its cage |
| vx_gh_drill | mining head on a cradle |
| vx_gh_ore | ore cart, crystals in it |
| vx_gh_cannon | ship cannon on its mount |
| vx_gh_net | freight under a net |
| vx_gh_lift | fork lift with a crate |
| vx_gh_probe | survey probe on a stand |
| vx_gh_pod | rescue pod, its lid up |
| vx_gh_wing | a fighter's wing on trestles, half skinned |
| vx_gh_leg, _beam | light rig: a truss with spots, hung over an aisle on two legs |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import finer as F  # noqa: E402


def drum(m, x, y, z0, z1, r, mat, r2=None):
    """A flat-ended upright cylinder (a bar's ends are round)."""
    m.cylinder((x, y, z0), r, z1 - z0, "z", mat, r2=r2)


def wheels(m, xs, ys, r=2.2, w=2):
    for x in xs:
        for y in ys:
            m.cylinder((x, y, r), r, w, "y", "dark")
            m.bar((x, y - 0.3, r), (x, y + w + 0.3, r), r * 0.45, "bare_metal")


def build_steps():
    m = F.Model(26, 44, 42)
    wheels(m, (-9, 9), (-17, 14), 2)
    n = 9
    for i in range(n):                                   # treads rise to the north
        y, z = -18 + i * 3.6, 3 + i * 2.8
        m.block(-9, y, z, 9, y + 4, z + 1, "steel2", 0.5)
        m.box(-9, y - 0.2, z, 9, y + 0.5, z + 1.2, "hazard")
    m.block(-10, 14, 25, 10, 20, 27, "steel2", 0.5)
    for x in (-10, 10):
        m.bar((x, -18, 3), (x, 15, 26), 0.9, "opt_yellow")
        m.bar((x, -18, 12), (x, 14, 36), 0.6, "opt_yellow2")
        m.bar((x, 14, 36), (x, 20, 36), 0.6, "opt_yellow2")
        for y, z0 in ((-18, 3), (-7, 11), (4, 19), (14, 26), (20, 3)):
            m.bar((x, y, z0), (x, y, 12 + (y + 18) * 0.75 if y < 14 else 36), 0.5, "opt_yellow2")
        m.bar((x, -16, 3), (x, 20, 3), 0.7, "gunmetal")
        m.bar((x, -4, 3), (x, 20, 24), 0.5, "gunmetal")
    return m


def build_chest():
    m = F.Model(24, 18, 22)
    wheels(m, (-8, 8), (-4, 3), 1.5, 1.2)
    m.block(-10, -5, 3, 10, 5, 15, "war_red", 1)
    for z in (4, 7.5, 11):
        m.box(-9, -5.4, z, 9, -5, z + 2.8, "war_red2")
        m.box(-6, -5.9, z + 1.7, 6, -5.3, z + 2.2, "bare_metal")
    m.block(-9, -8.5, 11, 2, -5, 13.5, "war_red2", 0.5)           # one left open
    m.box(-8, -8, 13, 1, -5, 13.3, "dark")
    for x, c in ((-7, "bare_metal"), (-5, "opt_yellow"), (-3, "bare_metal"), (-1, "copper")):
        m.bar((x, -7.5, 13.5), (x, -5.5, 13.5), 0.4, c)
    m.box(-10, -5, 15, 10, 5, 15.6, "gunmetal2")
    m.bar((-7, 1, 16.4), (2, 3, 16.4), 0.7, "bare_metal")
    m.block(3, -3, 15.6, 8, 1, 18, "opt_yellow", 0.5)
    m.dot(6, -3, 17, "lamp_green", 0.5)
    m.bar((-2, -3, 16.2), (-6, -2, 16.2), 0.6, "blue2")
    return m


def build_power():
    m = F.Model(38, 20, 24)
    wheels(m, (-12, 10), (-7, 5), 2.4)
    m.block(-15, -7, 3.5, 6, 7, 16, "orange", 1.5)
    m.box(-15.2, -7.2, 5, 6.2, -6.9, 6.5, "hazard")
    for x in (-13, -11.5, -10, -8.5):
        m.box(x, -7.4, 8, x + 0.8, -6.9, 13, "dark")
    m.box(-5, -7.4, 9, 4, -7, 14, "dark")
    m.box(-4.5, -7.6, 10, 0, -7.2, 13.4, "cyan")
    for i, c in enumerate(("lamp_green", "lamp_green", "lamp_amber")):
        m.dot(2.5, -7.4, 10 + i * 1.6, c, 0.5)
    m.block(-12, -4, 16, -2, 4, 17.5, "gunmetal2", 0.5)
    m.bar((2, 3, 16), (2, 3, 21), 1.2, "gunmetal")
    m.dot(2, 3, 21.5, "lamp_amber", 1)
    m.cylinder((12, -5, 9.5), 5.5, 10, "y", "dark")              # the drum
    for y in (-6, 5):
        m.cylinder((12, y, 9.5), 6.8, 1, "y", "opt_yellow")
    m.box(6, -5, 3.5, 15, 5, 5, "gunmetal2")
    m.sag((16, -4, 6), (18, -8, 1), 0.5, 0.8, "dark")
    return m


def build_hose():
    m = F.Model(32, 28, 6)
    for k in range(4):
        r = 10.5 - k * 2.1
        prev = None
        for i in range(37):
            a = math.tau * i / 36
            p = (math.cos(a) * r - 2, math.sin(a) * r * 0.95 + 1, 1.1 + k * 0.25)
            if prev:
                m.bar(prev, p, 1.0, ("blue2", "teal2")[k % 2])
            prev = p
    m.sag((8.5, 0, 1.1), (13, -9, 1.1), 0, 1.0, "blue2")
    m.bar((12.5, -8, 1.3), (14, -12, 1.3), 1.3, "brass")
    return m


def build_rope():
    m = F.Model(36, 8, 16)
    for x in (-15, 15):
        drum(m, x, 0, 0, 1.2, 2.8, "gunmetal2")
        m.bar((x, 0, 1), (x, 0, 12), 0.8, "brass")
        m.dot(x, 0, 12.6, "brass", 1.3)
    m.sag((-15, 0, 10.5), (15, 0, 10.5), 4, 0.9, "orange", n=24)
    return m


def build_worklight():
    m = F.Model(22, 18, 34)
    for x, y in ((-8, -5), (8, -5), (0, 7)):
        m.bar((0, 0, 14), (x, y, 0.6), 0.6, "opt_yellow")
    m.bar((0, 0, 12), (0, 0, 25), 0.8, "gunmetal")
    m.bar((-7, 0, 25), (7, 0, 25), 0.6, "gunmetal")
    for x in (-5, 5):
        m.block(x - 4, -1.5, 24.5, x + 4, 2, 30.5, "opt_yellow", 0.8)
        m.box(x - 3.2, -2, 25.3, x + 3.2, -1.4, 29.7, "lamp_white")
    m.sag((0, 1, 24), (4, 6, 1), 2, 0.4, "dark")
    return m


def build_jack():
    m = F.Model(18, 16, 18)
    for x, y in ((-6, -5), (6, -5), (-6, 5), (6, 5)):
        m.bar((x, y, 0.6), (0, 0, 9), 0.9, "war_red")
        m.bar((x, y, 0), (x, y, 1), 1.6, "gunmetal2")
    m.bar((0, 0, 7), (0, 0, 14), 1.6, "bare_metal")
    drum(m, 0, 0, 14, 15.4, 3.2, "gunmetal2")
    m.bar((2, -3, 7), (8, -7, 5), 0.5, "steel2")
    return m


def build_cone():
    m = F.Model(10, 10, 12)
    m.block(-3.6, -3.6, 0, 3.6, 3.6, 1, "dark", 0.5)
    drum(m, 0, 0, 1, 10, 2.8, "red", r2=0.8)
    m.bar((0, 0, 4), (0, 0, 6), 2.1, "stencil", r2=1.7)
    return m


def build_mop():
    m = F.Model(20, 20, 15)
    drum(m, 0, 0, 0.5, 2, 8, "dark")
    drum(m, 0, 0, 2, 6, 7.2, "helix_white2")
    drum(m, 0, 0, 6, 7.5, 6, "steel2", r2=4.6)
    drum(m, 0, 0, 7.5, 9, 2.4, "gunmetal2")
    m.dot(0, 0, 10, "lamp_amber", 1.2)
    m.box(-3.5, -7.6, 3.4, 3.5, -6.4, 5, "dark")
    for x in (-2, 2):
        m.box(x - 0.8, -7.9, 3.7, x + 0.8, -7.4, 4.7, "cyan")
    for i in range(18):
        a = math.tau * i / 18
        m.dot(math.cos(a) * 8.4, math.sin(a) * 8.4, 0.6, "blue2", 0.6)
    return m


def build_cart():
    m = F.Model(38, 26, 42)
    wheels(m, (-11, 11), (-7, 5), 2.4)
    m.block(-15, -7, 3.5, 15, 7, 15, "wood_warm", 1)
    m.box(-15.3, -7.4, 12.5, 15.3, 7.4, 13.5, "brass")
    m.box(-13, -7.4, 5, 13, -6.9, 11.5, "wood_warm2")
    for x in (-9, 0, 9):
        m.box(x - 3, -7.8, 6, x + 3, -7.2, 10.5, "window")
    m.block(-15.5, -7.5, 15, 15.5, 7.5, 16, "ivory2", 0.5)
    m.block(4, -1, 16, 13, 5, 25, "bare_metal", 1)               # the machine
    m.box(5, -1.5, 18, 12, -0.9, 20.5, "dark")
    m.box(6, -1.6, 22, 11, -1, 23.4, "lamp_amber")
    rnd = random.Random(3)
    for i in range(7):
        x = -13 + i * 2.2
        c = ("ivory", "red", "teal2", "ochre")[rnd.randrange(4)]
        m.bar((x, -4 + (i % 2) * 3, 16), (x, -4 + (i % 2) * 3, 18.4), 0.9, c)
    for x in (-14, 14):
        m.bar((x, 5, 16), (x, 5, 35), 0.6, "brass")
    for i in range(10):                                          # striped awning
        x = -16.5 + i * 3.3
        m.box(x, -11, 33 , x + 3.3, -5, 34.2, "orange" if i % 2 else "ivory")
        m.box(x, -5, 34, x + 3.3, 2, 35.4, "orange" if i % 2 else "ivory")
        m.box(x, 2, 35, x + 3.3, 8, 36.4, "orange" if i % 2 else "ivory")
        m.box(x, -11.5, 31, x + 3.3, -10.7, 34, "orange2" if i % 2 else "ivory2")
    for i in range(6):
        m.dot(-13.5 + i * 5.4, -11, 30.4, "lamp_amber", 0.7)
    return m


def build_swatch():
    m = F.Model(46, 18, 38)
    for x in (-20, 20):
        m.bar((x, -5, 0.8), (x, 6, 0.8), 0.9, "gunmetal2")
        m.bar((x, 5, 1), (x, 2, 34), 0.8, "gunmetal")
    cols = ("opt_yellow", "atlas_green", "corv_navy", "war_red", "helix_white", "umbra_violet", "teal2", "red2", "brass", "copper", "blue2", "olive2")
    for j in range(3):
        y = 3.4 - j * 1.1
        m.box(-20, y, 7 + j * 9, 20, y + 1, 8 + j * 9, "gunmetal2")
        for i in range(4):
            x = -18 + i * 9.4
            c = cols[(j * 4 + i) % 12]
            m.block(x, y - 1.4, 8 + j * 9, x + 8, y - 0.2, 15 + j * 9, c, 0.8)
            m.box(x + 1, y - 1.7, 13.4 + j * 9, x + 3.5, y - 1.3, 14 + j * 9, "jet_white")
    m.box(-20, 1, 33.5, 20, 3, 35, "gunmetal2")
    m.box(-18, 0.4, 33.6, 18, 1, 34.4, "lamp_white")
    return m


def build_totem():
    m = F.Model(20, 12, 46)
    drum(m, 0, 0, 0, 2, 5.5, "gunmetal2")
    drum(m, 0, 0, 2, 3, 4.5, "cyan_dim")
    m.block(-6.5, -1.8, 3, 6.5, 2.2, 42, "gunmetal2", 1.5)
    m.box(-5.4, -2.3, 14, 5.4, -1.7, 40, "dark")
    m.box(-4.8, -2.6, 31, 4.8, -2, 39, "orange")
    m.bar((-3.4, -2.6, 35), (3.6, -2.6, 35), 0.9, "jet_white", r2=0.4)      # a ship on it
    m.box(-2, -2.9, 33, 0.4, -2.3, 37, "jet_white")
    for i, w in enumerate((8, 6, 7, 4, 7.5, 5)):
        m.box(-4.4, -2.6, 28 - i * 2.2, -4.4 + w, -2, 28.9 - i * 2.2, "cyan" if i % 3 == 0 else "cyan_dim")
    m.box(-6.6, -1, 6, -6.2, 1.4, 40, "cyan")
    m.box(6.2, -1, 6, 6.6, 1.4, 40, "cyan")
    return m


def build_vent():
    m = F.Model(38, 38, 4)
    m.soft = False
    drum(m, 0, 0, 0, 2.6, 18, "gunmetal2")
    drum(m, 0, 0, 0.6, 3, 15.5, "dark")
    for i in range(5):
        a = math.tau * i / 5 + 0.3
        m.bar((math.cos(a) * 3, math.sin(a) * 3, 1.5), (math.cos(a + 0.5) * 13, math.sin(a + 0.5) * 13, 1.5), 1.8, "steel2", r2=2.6)
    drum(m, 0, 0, 1, 2.6, 3.4, "steel2")
    for k in range(-14, 15, 4):
        w = math.sqrt(15.5 ** 2 - k * k)
        m.box(-w, k - 0.25, 2.8, w, k + 0.25, 3.4, "gunmetal")
    for i in range(16):
        a = math.tau * i / 16
        m.dot(math.cos(a) * 16.8, math.sin(a) * 16.8, 2.8, "cyan" if i % 2 else "hazard", 0.7)
    return m


def build_reactor():
    m = F.Model(50, 52, 66)
    drum(m, 0, 0, 0, 3, 24, "gunmetal2")
    drum(m, 0, 0, 3, 7, 21, "steel2")
    drum(m, 0, 0, 7, 10, 16, "gunmetal2")
    for i in range(24):
        a = math.tau * i / 24
        m.dot(math.cos(a) * 22.4, math.sin(a) * 22.4, 3.2, "cyan" if i % 3 == 0 else "hazard", 0.9)
    drum(m, 0, 0, 10, 52, 5.5, "tractor")                # what it holds
    drum(m, 0, 0, 10, 52, 3.2, "jet_white")
    for z, r in ((16, 9), (24, 11), (32, 12), (40, 11), (47, 9)):
        for i in range(28):
            a = math.tau * i / 28
            b = math.tau * (i + 1) / 28
            m.bar((math.cos(a) * r, math.sin(a) * r, z), (math.cos(b) * r, math.sin(b) * r, z), 1.5, "copper" if z != 32 else "brass")
        drum(m, 0, 0, z - 0.4, z + 0.4, 7, "cyan")
    for i in range(6):
        a = math.tau * i / 6 + 0.25
        c, s = math.cos(a), math.sin(a)
        m.bar((c * 17, s * 17, 7), (c * 14, s * 14, 52), 1.5, "bare_metal")
        m.bar((c * 14.5, s * 14.5, 32), (c * 12, s * 12, 32), 1.2, "gunmetal2")
        m.sag((c * 20, s * 20, 6), (c * 14.5, s * 14.5, 30), 2, 0.9, ("war_red", "opt_yellow", "blue2")[i % 3])
    drum(m, 0, 0, 51, 55, 16, "gunmetal2")
    drum(m, 0, 0, 55, 59, 11, "orange", r2=8)
    drum(m, 0, 0, 59, 62, 4, "gunmetal")
    m.dot(0, 0, 63, "lamp_white", 1.4)
    m.block(-6, -25, 3, 6, -19, 13, "gunmetal2", 1)             # its desk
    m.box(-5, -25.4, 8, 5, -24.8, 12, "cyan_dim")
    return m


def cradle(m, xs, w, z, mat="orange"):
    for x in xs:
        m.block(x - 2, -w, 0, x + 2, w, 3, "gunmetal2", 0.5)
        m.bar((x, -w + 1, 2), (x, -w * 0.45, z), 1.4, mat)
        m.bar((x, w - 1, 2), (x, w * 0.45, z), 1.4, mat)
    m.bar((xs[0], 0, 1.5), (xs[-1], 0, 1.5), 1.2, "gunmetal")


def build_drill():
    m = F.Model(68, 36, 42)
    cradle(m, (-18, 4), 14, 13)
    m.cylinder((-28, 0, 21), 12, 30, "x", "opt_yellow")
    for x in (-24, -14, -4):
        m.cylinder((x, 0, 21), 12.8, 2.5, "x", "opt_iron2")
    m.cylinder((-31, 0, 21), 8, 3, "x", "opt_iron")
    m.cylinder((2, 0, 21), 13.4, 6, "x", "opt_iron2")
    m.cylinder((8, 0, 21), 13, 22, "x", "bare_metal", r2=2)
    rnd = random.Random(8)
    for k in range(4):                                           # cutting teeth wind to the tip
        for i in range(15):
            u = i / 15
            a = math.tau * k / 4 + u * 4.6
            r = 13 - u * 11
            x = 9 + u * 21
            m.dot(x, math.cos(a) * (r + 0.6), 21 + math.sin(a) * (r + 0.6), "opt_yellow" if rnd.random() < 0.2 else "gunmetal2", 1.4)
    for i in range(5):
        a = i * 0.7
        m.bar((-26, 13 * math.cos(a), 21 + 13 * math.sin(a)), (1, 13 * math.cos(a), 21 + 13 * math.sin(a)), 1.0, ("copper", "dark", "war_red")[i % 3])
    m.box(-22, -12.9, 17, -8, -12, 23, "hazard")
    return m


def build_ore():
    m = F.Model(42, 26, 28)
    wheels(m, (-11, 11), (-9, 6), 3, 3)
    m.block(-17, -9, 5, 17, 9, 17, "rusty", 1)
    m.box(-17.4, -9.4, 15.5, 17.4, 9.4, 17, "opt_yellow")
    m.box(-15.5, -7.5, 13, 15.5, 7.5, 17.2, "rock2")
    for x in (-12, -4, 4, 12):
        m.box(x - 0.6, -9.6, 5, x + 0.6, -9, 16, "opt_iron2")
    rnd = random.Random(5)
    for _ in range(26):
        x, y = rnd.uniform(-13, 13), rnd.uniform(-6, 6)
        m.dot(x, y, 17 + rnd.uniform(0, 1.5), ("rock2", "rock3", "ore_grey", "rock_metal")[rnd.randrange(4)], rnd.uniform(1.6, 3))
    for _ in range(9):
        x, y = rnd.uniform(-11, 11), rnd.uniform(-5, 5)
        m.bar((x, y, 17), (x + rnd.uniform(-2.5, 2.5), y + rnd.uniform(-2, 2), 24 + rnd.uniform(-2, 2)), 1.5, ("crystal", "vein", "cyan")[rnd.randrange(3)], r2=0.4)
    m.bar((17, 0, 6), (20, 0, 6), 1, "gunmetal")
    return m


def build_cannon():
    m = F.Model(76, 34, 40)
    m.block(-26, -14, 0, 4, 14, 3, "gunmetal2", 2)
    m.box(-26, -14.3, 0.8, 4, -13.8, 2.4, "hazard")
    drum(m, -11, 0, 3, 9, 11, "war_gun2")
    drum(m, -11, 0, 9, 11, 9, "war_red")
    for y in (-9, 7):
        m.block(-18, y, 10, -3, y + 2.5, 28, "war_gun", 1.5)
        m.bar((-11, y - 0.4, 23), (-11, y + 3, 23), 3, "bare_metal")
    m.block(-28, -6.5, 15, 0, 6.5, 30, "war_gun2", 3)
    m.block(-25, -5, 30, -4, 5, 32, "war_red", 1)
    for y in (-3, 3):
        m.bar((0, y, 23), (30, y, 25), 2.6, "gunmetal")
        for x in (4, 9, 14):
            m.bar((x, y, 23.2 + x * 0.06), (x + 1.6, y, 23.3 + x * 0.06), 3.3, "gunmetal2")
        m.bar((29, y, 25), (34, y, 25.3), 3.4, "war_gun")
        m.bar((33, y, 25.2), (34.6, y, 25.3), 1.6, "ember")
    m.box(-24, -7, 19, -8, -6.4, 25, "dark")
    for i in range(5):                                            # rounds in the feed
        m.bar((-22 + i * 3, -7.6, 20), (-22 + i * 3, -7.6, 24.4), 1, "brass", r2=0.5)
    m.dot(-2, -6.8, 28, "lamp_red", 0.8)
    return m


def build_net():
    m = F.Model(40, 34, 36)
    for y in (-12, -1, 10):
        m.box(-17, y, 0, 17, y + 3, 2, "wood_warm2")
    m.box(-17, -13, 2, 17, 13, 3.2, "wood_warm")
    rnd = random.Random(4)
    spots = [(-16, -12, 3, 0, 0, 16), (1, -12, 3, 16, 1, 19), (-16, 1, 3, -2, 12, 22), (-1, 2, 3, 16, 12, 14), (-13, -9, 16, -2, 3, 25), (3, -8, 19, 13, 2, 27), (2, 4, 14, 14, 11, 23)]
    for i, (x0, y0, z0, x1, y1, z1) in enumerate(spots):
        c = ("atlas_green2", "ochre2", "steel2", "atlas_cream2", "olive2", "orange2", "blue2")[i]
        m.block(x0, y0, z0, x1, y1, z1, c, 1)
        m.box(x0 + 2, y0 - 0.4, z0 + 2, x0 + 6, y0 + 0.1, z0 + 5, "stencil")
        m.box(x0, y0 - 0.2, (z0 + z1) / 2, x1, y0 + 0.2, (z0 + z1) / 2 + 0.8, "gunmetal2")
    m.sag((-16, -13, 4), (-8, -4, 26), -3, 0.6, "opt_yellow")
    m.sag((-8, -4, 26), (8, -3, 28), 0.6, 0.6, "opt_yellow")
    m.sag((8, -3, 28), (16, -13, 4), -3, 0.6, "opt_yellow")
    m.sag((-4, -13, 4), (-6, -2, 26), -3, 0.6, "opt_yellow")
    m.sag((7, -13, 4), (8, -2, 28), -3, 0.6, "opt_yellow")
    return m


def build_lift():
    m = F.Model(52, 26, 40)
    wheels(m, (-13, 4), (-9, 6), 3.4, 3)
    m.block(-19, -8, 4, 7, 8, 13, "orange", 2)
    m.block(-20, -7, 6, -14, 7, 18, "gunmetal2", 1.5)
    m.block(-13, -5, 13, -7, 5, 15, "dark", 1)
    m.block(-14, -5, 14, -12, 5, 22, "dark", 1)
    for x, y in ((-13, -7), (-13, 7), (4, -7), (4, 7)):
        m.bar((x, y, 12), (x, y, 30), 0.8, "gunmetal")
    m.block(-15, -8, 30, 6, 8, 31.4, "orange2", 1)
    m.dot(-10, 0, 32.4, "lamp_amber", 1.2)
    m.bar((0, 0, 13), (-2, 0, 20), 0.6, "gunmetal")
    m.bar((-3, -2, 20), (-1, 2, 20), 1.0, "dark")
    for y in (-6, 6):
        m.bar((9, y, 2), (9, y, 33), 1.1, "steel2")
        m.box(9, y - 1, 5.5, 24, y + 1, 6.5, "bare_metal")
    for z in (12, 22, 32):
        m.box(8.4, -6, z, 9.6, 6, z + 1, "steel2")
    m.block(11, -8, 6.5, 24, 8, 19, "ochre2", 1)
    m.box(11, -8.3, 11, 24, -7.9, 12.5, "gunmetal2")
    m.dot(7, -5, 11, "lamp_white", 1)
    return m


def build_probe():
    m = F.Model(66, 36, 48)
    drum(m, 0, 0, 0, 2, 10, "gunmetal2")
    m.bar((0, 0, 2), (0, 0, 16), 1.6, "bare_metal")
    m.block(-7, -6, 16, 7, 6, 30, "heat_gold", 2)
    m.box(-5, -6.5, 19, 5, -5.8, 27, "gunmetal2")
    m.bar((0, -6, 23), (0, -9, 23), 3, "helix_white2")
    m.bar((0, -8.6, 23), (0, -9.4, 23), 2, "cyan")
    for s in (-1, 1):
        m.bar((s * 7, 0, 23), (s * 11, 0, 23), 0.8, "bare_metal")
        for k in range(2):
            x = s * (11 + k * 10)
            m.block(min(x, x + s * 9), -5 , 22.4, max(x, x + s * 9), 7, 23.6, "solar", 0.5)
            for q in (2, 4.5, 7):
                m.box(x + s * q - 0.2, -5, 23.4, x + s * q + 0.2, 7, 23.9, "solar_line")
    m.bar((0, 0, 30), (0, 0, 34), 1.2, "bare_metal")
    drum(m, 0, 0, 34, 39, 2.5, "helix_white2", r2=11)
    drum(m, 0, 0, 36.5, 39.5, 0.5, "steel2", r2=9.5)
    m.bar((0, -1.2, 37), (0, -1, 44), 0.7, "bare_metal")
    m.dot(0, -1, 44.6, "lamp_red", 1)
    return m


def build_pod():
    m = F.Model(52, 30, 36)
    cradle(m, (-13, 11), 11, 7)
    m.bar((-16, 0, 14), (16, 0, 14), 9.5, "helix_white")
    m.dot(-16, 0, 14, "helix_white", 9.5)
    m.dot(16, 0, 14, "red2", 9.5)
    m.bar((12, 0, 14), (14, 0, 14), 10, "red")
    m.box(-12, -6.5, 21.5, 8, 6.5, 23.8, "dark")               # the couch inside
    m.block(-11, -5, 21, 7, 5, 23.2, "teal", 1)
    m.block(-11, -4, 23, -6, 4, 24.4, "fabric_oat", 1)
    m.box(-12.6, -7, 23.2, 8.6, -6.3, 24.2, "cyan")
    m.block(-13, 7, 22, 9, 9, 34, "glass", 1)                    # the lid, up
    m.box(-13, 6.6, 33, 9, 9.4, 34.4, "red")
    m.box(-4, -9.9, 10, -2, -8.6, 17, "red")
    m.box(-6.5, -9.9, 12.5, 0.5, -8.6, 14.5, "red")
    m.dot(16, -8, 19, "lamp_green", 0.9)
    return m


def build_wing():
    m = F.Model(74, 40, 28)
    for x in (-20, 14):
        for y in (-9, 9):
            m.bar((x - 3, y, 0), (x, y, 13), 0.9, "wood_warm")
            m.bar((x + 3, y, 0), (x, y, 13), 0.9, "wood_warm")
        m.bar((x, -11, 13), (x, 11, 13), 1.2, "wood_warm2")
    m.polygon([(-32, -13), (30, -4), (33, 4), (28, 9), (-32, 13)], 14.5, 17.5, "gunmetal2")
    m.polygon([(-32, -13), (-6, -9.2), (-6, 11.4), (-32, 13)], 17.5, 18.5, "orange")
    m.polygon([(14, -6.4), (30, -4), (33, 4), (28, 9), (14, 10)], 17.5, 18.5, "umbra_violet")
    for x in (-2, 2.5, 7, 11.5):                                 # bare ribs
        m.box(x, -8, 17.4, x + 1, 9.8, 18.6, "bare_metal")
    for y in (-3, 4):
        m.bar((-6, y, 18.6), (14, y, 18.4), 0.8, ("copper", "war_red")[y > 0])
    m.bar((-32, 0, 16), (-35, 0, 16), 3, "bare_metal")
    m.bar((28, 7, 18), (36, 7, 18), 1, "lamp_red")
    m.box(-28, -8, 18.4, -16, -5, 18.8, "stencil")
    m.bar((9, -5, 19.4), (17, -8, 20), 0.9, "opt_yellow")
    return m


def build_leg():
    m = F.Model(24, 22, 100)
    m.block(-7, -8, 0, 7, 8, 5, "gunmetal2", 1.5)
    m.box(-7, -8.4, 1.2, 7, -7.9, 3.4, "hazard")
    for dx in (-3.5, 3.5):
        for y in (-3.5, 3.5):
            m.bar((dx, y, 4), (dx, y, 98), 0.9, "steel2")
    for k in range(11):
        z = 6 + k * 8
        s = 1 if k % 2 else -1
        for y in (-3.5, 3.5):
            m.bar((-3.5 * s, y, z), (3.5 * s, y, z + 8), 0.6, "steel")
    m.box(-1.6, -4.4, 16, 1.6, -3.8, 82, "gunmetal2")
    m.box(-0.9, -4.8, 18, 0.9, -4.2, 80, "orange")
    m.block(-6, 4, 8, 4, 8, 20, "opt_yellow", 0.5)
    m.dot(-1, -8, 6, "lamp_amber", 0.8)
    return m


def build_beam():
    m = F.Model(184, 18, 22)
    for y in (-3.5, 3.5):
        for z in (12, 19):
            m.bar((-88, y, z), (88, y, z), 0.9, "steel2")
        for k in range(22):
            x = -88 + k * 8
            s = 1 if k % 2 else 0
            m.bar((x, y, 12 + 7 * s), (x + 8, y, 12 + 7 * (1 - s)), 0.6, "steel")
    for x in range(-66, 67, 22):
        m.bar((x, 0, 12), (x, 0, 9), 0.9, "dark")
        m.bar((x, 1, 9), (x, -3, 3.5), 3.2, "gunmetal2", r2=4)
        m.bar((x, -2.8, 4), (x, -3.4, 3), 3.2, "lamp_white")
    for i in range(3):
        m.sag((-82 + i * 55, -4, 12), (-27 + i * 55, -4, 12), 5, 0.6, "dark", n=24)
    return m


MODELS = {"vx_gh_" + k[6:]: f for k, f in list(globals().items()) if k.startswith("build_")}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or n[6:] in want]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        man = MODELS[n]().export(n, blend=not fast, preview=not fast)
        print(n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
