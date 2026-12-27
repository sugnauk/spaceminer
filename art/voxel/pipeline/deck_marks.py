"""Galaxy at Large: the LANDMARKS on the stations' decks, in half-size blocks
(stations/station_marks.gd lays them out): the dry dock's crane and staging,
the clans' breaker's yard and the hive's brewing vats. The same pieces, sizes
and places as the coarse ones station_marks.py used to draw, with their real
parts: lattice, plates, chain links, planks, hoses.

Run from the repo root:
    python3 art/voxel/pipeline/deck_marks.py [names...] [--fast]

World voxels as in interior.py (16 to a floor tile, x = east, +y = NORTH,
z = up; the camera sees top and SOUTH faces), kept in cells of half a voxel
(finer.py). Clean tones, worn in patches (wear) and never speckled.

| Model | Size | What |
|---|---|---|
| vx_sm_pit | 16x4x18 | wall of a sunken floor, faces south |
| vx_sm_block | 22x34x12 | keel block a hull rests on |
| vx_sm_leg, vx_sm_leg_top | 34x48x75 each | portal crane leg, its lower and upper half |
| vx_sm_girder | 117x22x33 | portal crane beam |
| vx_sm_hoist | 34x30x70 | its trolley, ropes and hook |
| vx_sm_scaffold_l, _r | 32x22x104 | staging along a hull, its two halves |
| vx_sm_scrap, _v2 | 56x42x28 | scrap heap |
| vx_sm_claw | 56x26x68 | the yard's grab crane |
| vx_sm_vat_l, _r, vx_sm_vat_v2_l, _r | 43 and 42 x84x94 | brewing vat, red and green, its two halves |

A sheet is at most 16384 wide, (2 x width + 2) x (2 x height + 2): hence the
halves. The shader reads at most 256 layers, 128 voxels: the crane's leg is
cut across as well.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
from wonder_kit import Fine  # noqa: E402

M = finer.M
TAU = math.tau


def model(sx, sy, sz):
    return Fine(sx, sy, sz, None)


def wear(m, a, b, share=0.3, scale=9.0, seed=1, zmax=None):
    """Patches of a gone over to b: rust, sun, dirt. share: how much of it."""
    n = finer.noise3(m.g.shape, scale * 2, seed) * 0.7 + finer.noise3(m.g.shape, scale * 0.6, seed + 1) * 0.3
    on = (m.g == M[a]) & (n < 0.28 + share * 0.44)
    if zmax is not None:
        on[:, :, int(zmax * 2):] = False
    m.g[on] = M[b]


def hazard(m, x0, y0, z0, x1, y1, z1, a="ter_paint", b="hazard_k", w=3.0, up=True):
    """Slanting stripes on whatever stands in the box."""
    X, Y, Z = m._grid()
    on = (m.g > 0) & (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1)
    s = np.floor((X + (Z if up else Y)) / w) % 2 == 0
    m.g[on & s] = M[a]
    m.g[on & ~s] = M[b]


def cyl_x(m, x0, x1, y, z, r, mat):
    X, Y, Z = m._grid()
    m.fill((X > x0) & (X < x1) & (np.hypot(Y - y, Z - z) < r), mat)


def cyl_y(m, x, y0, y1, z, r, mat, r0=0.0):
    X, Y, Z = m._grid()
    d = np.hypot(X - x, Z - z)
    m.fill((Y > y0) & (Y < y1) & (d < r) & (d >= r0), mat)


def drum(m, x, y, z0, z1, r, mat, r0=0.0):
    X, Y, Z = m._grid()
    d = np.hypot(X - x, Y - y)
    m.fill((Z > z0) & (Z < z1) & (d < r) & (d >= r0), mat)


def rail(m, x0, x1, y, z, mat, step=8.0, tall=9.0):
    """A handrail along x: two bars and its posts."""
    for q in (tall * 0.55, tall):
        m.bar((x0, y, z + q), (x1, y, z + q), 0.4, mat)
    n = max(1, int(round((x1 - x0) / step)))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        m.bar((x, y, z), (x, y, z + tall), 0.4, mat)


def ladder(m, x, y, z0, z1, mat, w=2.6):
    for s in (-1, 1):
        m.bar((x + s * w, y, z0), (x + s * w, y, z1), 0.45, mat)
    z = z0 + 1.5
    while z < z1:
        m.box(x - w, y - 0.3, z, x + w, y + 0.3, z + 0.5, mat)
        z += 2.5


# ================================================================ dry docks


def build_pit():
    """Sheet piling under a kerb, a tile of it: a channel, a pipe, a lamp."""
    m = model(16, 4, 18)
    m.soft = False
    m.box(-8, 0, 0, 8, 2, 17, "gunmetal2")
    for x in (-8, 0):                                        # two folds of piling
        m.box(x + 1.5, -0.5, 1.5, x + 6.5, 1, 13.5, "gunmetal")
        m.box(x + 1.5, -0.5, 1.5, x + 2, 1, 13.5, "opt_iron")
        m.box(x + 6, -0.5, 1.5, x + 6.5, 1, 13.5, "gunmetal2")
    m.box(-8, -1, 0, 8, 2, 1.5, "opt_iron2")
    m.box(-8, -1.5, 14, 8, 2, 17, "steel2")
    m.box(-8, -1.5, 13.5, 8, 2, 14, "opt_iron2")
    hazard(m, -8, -2, 14.5, 8, -0.9, 16.5, w=4.0)
    m.box(-8, -1.4, 5, 8, -0.4, 6.4, "copper")
    for x in (-4, 4):
        m.box(x - 0.8, -1.6, 4.5, x + 0.8, 0, 7, "opt_iron")
    m.box(-2, -1.5, 9, 2, 0, 11.5, "opt_iron2")
    m.box(-1.5, -2, 9.5, 1.5, -1, 11, "lamp_amber")
    return m


def build_block():
    """Baulks of timber crossed on a steel shoe, a rubber cap where the hull sits."""
    m = model(22, 34, 13)
    m.block(-10, -16, 0, 10, 16, 2.5, "opt_iron", r=1.5)
    m.box(-9, -15, 2.5, 9, 15, 3, "opt_iron2")
    for y in (-15.5, 15):
        hazard(m, -9, y - 0.6, 0.5, 9, y + 1.1, 2.2, w=2.5)
    woods = ("wood_warm2", "wood_warm", "wood_warm2", "bark")
    for i, y in enumerate((-13, -4.5, 4, 12.5)):             # the lower course lies along x
        m.box(-8.5, y - 3, 3, 8.5, y + 3, 6, woods[i % 3])
        m.box(-8.5, y - 3, 5.5, 8.5, y - 2.5, 6, "bark")
        for x in (-8.5, 8):
            m.box(x, y - 1.5, 4, x + 0.5, y + 1.5, 5, "bark")
    for i, x in enumerate((-5.4, 0, 5.4)):                   # the upper one along y
        m.box(x - 2.4, -15.5, 6, x + 2.4, 15.5, 9.5, woods[(i + 1) % 3])
        m.box(x + 1.9, -15.5, 9, x + 2.4, 15.5, 9.5, "bark")
        for k in range(3):
            m.box(x - 1.6 + k * 1.3, -15.5, 7 + (k % 2), x - 1.1 + k * 1.3, -15, 8.5, "bark")
    for y in (-9, 9):                                        # straps
        m.box(-8.3, y - 0.7, 6, 8.3, y + 0.7, 10, "steel2")
    m.block(-6.5, -13, 9.5, 6.5, 13, 12, "war_gun2", r=1.5)
    for y in range(-11, 12, 3):
        m.box(-6, y, 11.5, 6, y + 0.8, 12, 0)
    return m


def build_leg():
    """A leg of the portal crane: two box columns on bogies, laced together,
    a caged ladder, the driver's cab under the beam."""
    m = model(34, 48, 151)
    X, Y, Z = m._grid()
    for s in (-1, 1):                                        # a bogie: two wheels in a cradle
        y = s * 16
        m.block(-6, y - 6.5, 6, 6, y + 6.5, 13, "opt_yellow2", r=1.0, top="ter_paint")
        for q in (-3.4, 3.4):
            cyl_x(m, -4, 4, y + q, 3.6, 3.4, "war_gun")
            cyl_x(m, -4.5, 4.5, y + q, 3.6, 1.3, "steel")
        m.box(-7, y - 2.4, 7.5, 7, y + 2.4, 11.5, "opt_iron")
        m.box(-9, y - 1.8, 1, -6, y + 1.8, 10, "opt_iron2")
        hazard(m, -7, s * 22.4 - 1, 6.5, 7, s * 22.4 + 1, 12.5, w=3.0)
    m.box(-5, -21, 13, 5, 21, 18, "opt_yellow2")             # the sill between them
    m.box(-5, -21, 17.5, 5, 21, 18, "ter_paint")
    for y in range(-18, 19, 6):
        m.box(-5.5, y - 0.5, 13.5, 5.5, y + 0.5, 17, "opt_iron")
    for s in (-1, 1):                                        # the columns lean in as they rise
        c = s * (17.5 - 8.0 * (Z - 18) / 118.0)
        on = (np.abs(X) < 6) & (np.abs(Y - c) < 3.5) & (Z > 18) & (Z < 136)
        m.fill(on, "ter_paint")
        seam = (Z - 18) % 19.7 < 0.8
        panel = on & (np.abs(X) < 4.4) & (np.abs(Y - c) > 3.0) & ((Z - 18) % 19.7 > 2.6) & ((Z - 18) % 19.7 < 17.8)
        m.fill(panel, "opt_yellow2")
        flank = on & (np.abs(X) > 5.5) & (np.abs(Y - c) < 2.2) & ((Z - 18) % 19.7 > 2.6) & ((Z - 18) % 19.7 < 17.8)
        m.fill(flank, "opt_yellow2")
        m.fill((np.abs(X) < 6.5) & (np.abs(Y - c) < 4) & seam & (Z > 18) & (Z < 136), "opt_iron")

    def at(z):
        return 17.5 - 8.0 * (z - 18) / 118.0
    zs = [18 + 19.7 * k for k in range(7)]
    for z, z2 in zip(zs, zs[1:]):                            # lacing: a strut and a cross a panel
        a, b = at(z) - 3, at(z2) - 3
        for x in (-4.2, 4.2):
            m.bar((x, -a, z + 1), (x, b, z2 - 1), 0.75, "opt_iron")
            m.bar((x, a, z + 1), (x, -b, z2 - 1), 0.75, "opt_iron")
        m.box(-4.8, -b, z2 - 1, 4.8, b, z2 + 1, "opt_iron2")
        m.box(-4.8, -b, z2 + 0.5, 4.8, b, z2 + 1, "steel2")
    m.block(-9, -16, 135, 9, 16, 145, "opt_iron", r=1.0, top="steel2")     # the head the beam lies on
    for y in (-10, 0, 10):
        m.sink(-8, 8, 137, 143, -16, 0.5, "opt_iron2")
        m.box(-9.5, y - 1, 136, 9.5, y + 1, 144, "steel2")
    ladder(m, -9.5, -20.5, 18, 104, "steel")                 # a caged ladder to the cab
    for z in range(28, 104, 7):
        for k in range(9):
            a = math.pi + k * math.pi / 8
            m.dot(-9.5 + math.cos(a) * 3.2, -20.5 + math.sin(a) * 2.8, z, "steel2", 0.5)
    for z in (30, 56, 82):
        m.bar((-9.5, -20.5, z), (-5, -at(z), z), 0.5, "steel2")
    m.box(-12, -23, 103, 12, -9, 104.5, "opt_iron")          # the cab on its landing
    rail(m, -12, -3.5, -22.5, 104.5, "steel2", 4.0, 8.0)
    m.block(-2.5, -23, 104.5, 11.5, -10, 124, "opt_yellow2", r=1.0)
    m.box(-3, -23.5, 123, 12, -9.5, 125, "opt_iron")
    m.box(-1.5, -23.4, 111, 10.5, -21, 121, "war_gun2")
    m.box(-1, -23.9, 111.5, 4, -21, 120.5, "window_dim")
    m.box(5, -23.9, 111.5, 10, -21, 120.5, "window_dim")
    m.box(6.2, -24, 111.5, 8.6, -21, 116.5, "war_gun2")    # who sits there
    m.box(6.5, -24, 116.5, 8.3, -21, 118.8, "war_gun2")
    m.box(10.8, -20, 111, 12, -12, 121, "window_dim")
    m.box(-2, -23.4, 106, 11, -22, 108.5, "ter_paint")
    for x in (0, 8):
        m.box(x, -23.9, 125, x + 2.5, -21, 127, "opt_iron2")
        m.box(x + 0.3, -24, 125.3, x + 2.2, -22.5, 126.7, "lamp_white")
    m.bar((-6.3, at(20) + 2, 20), (-6.3, at(134) + 2, 134), 0.7, "war_gun2")            # its power cable
    m.box(-1.5, -1.5, 145, 1.5, 1.5, 147, "opt_iron2")
    m.dot(0, 0, 148, "lamp_red", 1.2)
    wear(m, "ter_paint", "opt_yellow2", 0.22, 14, 7)
    wear(m, "opt_yellow2", "rust_streak", 0.10, 8, 9, 40)
    return m


def build_girder():
    """The crane's beam: two trusses, a walk between them, floodlights."""
    m = model(117, 22, 34)
    m.soft = False
    e = 58.5
    for y in (-8, 8):
        for z in (0.5, 27.5):                                # I-section chords
            m.box(-e, y - 1.2, z + 1, e, y + 1.2, z + 4, "opt_yellow2")
            m.box(-e, y - 2.5, z, e, y + 2.5, z + 1, "ter_paint")
            m.box(-e, y - 2.5, z + 4, e, y + 2.5, z + 5, "opt_yellow2")
        n = 10
        w = 2 * e / n
        for k in range(n):
            x = -e + k * w
            up = k % 2 == 0
            m.bar((x, y, 5 if up else 28), (x + w, y, 28 if up else 5), 1.0, "opt_iron")
            m.box(x - 0.7, y - 0.9, 5, x + 0.7, y + 0.9, 28, "opt_iron2")
        for k in range(n + 1):                               # gussets where they meet
            x, z = -e + k * w, 5.0 if k % 2 == 0 else 25.0
            m.box(x - 3, y - 1.5, z, x + 3, y + 1.5, z + 3, "opt_yellow2")
            for q in (-2, 1.5):
                m.box(x + q, y - 1.9, z + 1.2, x + q + 0.5, y + 1.9, z + 1.7, "steel")
    m.box(-e, -5.5, 27.5, e, 5.5, 28.5, "war_gun")           # grating
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 5) & (Z > 28) & (Z < 28.5) & (np.floor(X * 2) % 3 == 0), "opt_iron2")
    for k in range(5):                                       # cross frames under the walk
        x = -46.8 + k * 23.4
        m.box(x - 0.8, -8, 24, x + 0.8, 8, 27.5, "opt_iron")
    for y in (-5, 5):
        m.box(-e, y - 0.6, 28.5, e, y + 0.6, 29.5, "steel")
    m.bar((-e, 3, 29.2), (e, 3, 29.2), 0.6, "war_gun2")      # cable lying on it
    for x in range(-52, 58, 26):                             # hooded floodlights
        m.box(x - 0.5, -10, 0, x + 0.5, -9, 5, "opt_iron")
        m.block(x - 3, -11, 0.5, x + 3, -8, 3, "opt_iron2", r=0.5)
        m.box(x - 2.4, -10.8, 0, x + 2.4, -8.4, 1, "lamp_amber")
    for x in (-35.1,):                                       # its number
        m.box(x - 8, -10.9, 10, x + 8, -10, 22, "war_gun2")
        m.box(x - 7, -11, 11, x + 7, -10.5, 21, "ter_paint")
        m.box(x - 6.4, -11, 11.6, x + 6.4, -10.5, 20.4, "war_gun2")
        m.box(x - 4, -11, 13, x - 2.6, -10.5, 19, "ter_paint")
        for q in ((0.4, 13, 4, 14), (0.4, 15.5, 4, 16.5), (0.4, 18, 4, 19), (3, 13, 4, 19)):
            m.box(x + q[0], -11, q[1], x + q[2], -10.5, q[3], "ter_paint")
        for q in (-6, 6):
            m.box(x + q - 0.5, -10, 21, x + q + 0.5, -9, 27.5, "opt_iron")
    wear(m, "opt_yellow2", "ochre2", 0.2, 14, 8)
    return m


def build_hoist():
    """Trolley, winch drum, four falls of rope and the hook."""
    m = model(34, 30, 71)
    m.block(-15, -13, 56, 15, 13, 61, "opt_iron", r=1.5, top="steel2")
    for x in (-11, 11):
        for y in (-12.5, 12.5):
            cyl_y(m, x, y - 1.5, y + 1.5, 57, 2.8, "war_gun")
            cyl_y(m, x, y - 2, y + 2, 57, 1.0, "steel")
    cyl_x(m, -8, 8, 3, 64.5, 5, "war_gun")                   # the drum, rope laid on it
    X, Y, Z = m._grid()
    on = (m.g == M["war_gun"]) & (np.abs(X) < 7) & (Z > 60)
    m.g[on & (np.floor(X * 2) % 3 > 0)] = M["bare_metal"]
    for x in (-9, 8):
        cyl_x(m, x, x + 1, 3, 64.5, 6, "opt_yellow2")
    m.block(10, -4, 61, 15, 9, 67, "blue2", r=0.5)           # its motor
    for z in (62, 63.5, 65):
        m.box(10, -4.5, z, 15, 9.5, z + 0.5, "corv_navy2")
    m.block(-9, -13.5, 57, 9, -6, 66, "opt_yellow2", r=1.0, top="ochre2")
    m.box(-7.5, -14, 59, 7.5, -12, 64.5, "war_gun2")
    m.box(-7, -14.4, 59.5, 7, -12, 64, "window_dim")
    m.box(-0.5, -14.4, 59, 0.5, -12, 64.5, "war_gun2")
    for x in (-5, 5):                                        # ropes
        for y in (-2, 2):
            m.bar((x, y, 22), (x, y, 57), 0.45, "bare_metal")
    m.block(-9, -4.5, 15, 9, 4.5, 23, "opt_yellow2", r=1.5, top="ochre2")
    hazard(m, -9, -5, 17.5, 9, -3.9, 20.5, w=3.0)
    for x in (-5, 5):
        cyl_y(m, x, -5, 5, 22, 3.2, "opt_iron2")
        cyl_y(m, x, -5.2, 5.2, 22, 1.1, "steel")
    m.box(-2, -2, 12, 2, 2, 15, "steel2")
    pts = [(0, 12.5)] + [(math.cos(a) * 4.6, 6.3 + math.sin(a) * 4.8) for a in np.linspace(1.35, -3.5, 22)]
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        m.bar((x0, 0, z0), (x1, 0, z1), 1.5, "steel", 1.4)
    m.bar((-2.5, -1.6, 11.5), (-4.2, -1.6, 7.5), 0.5, "war_red2")
    for x in (-13, 13):
        m.box(x - 1, -14, 55, x + 1, -12, 56.5, "lamp_red")
    wear(m, "opt_yellow2", "ochre2", 0.25, 10, 9)
    return m


def build_scaffold(side):
    """Half of the staging: steel tube, plank decks at a person's height, and
    what the shift left on them."""
    m = model(32, 22, 105)
    rnd = random.Random(20 + side)
    xs = (-14.5, 0, 14.5)
    for x in xs:
        for y in (-9, 9):
            m.bar((x, y, 1), (x, y, 102), 0.7, "bare_metal")
            drum(m, x, y, 0, 1, 2, "opt_iron")
            for z in (16, 47, 79):                           # couplers
                m.box(x - 1.2, y - 1.2, z, x + 1.2, y + 1.2, z + 1.5, "opt_iron")
    for lift, z in enumerate((32, 64, 96)):
        for y in (-9, 9):
            m.bar((-16, y, z - 1), (16, y, z - 1), 0.6, "steel2")
        for x in xs:
            m.bar((x, -10, z - 1), (x, 10, z - 1), 0.6, "steel2")
        for k in range(7):                                   # boards, no two the same
            y = -9.8 + k * 2.8
            a, b = -16 + rnd.choice((0, 0, 0.5)), 16 - rnd.choice((0, 0, 0.5))
            m.box(a, y, z, b, y + 2.3, z + 1.2, ("ter_path", "wood_warm", "ter_path", "wood_warm2")[rnd.randrange(4)])
            j = rnd.uniform(-9, 9)
            m.box(j, y, z, j + 0.5, y + 2.3, z + 1.2, "bark")
        m.box(-16, -10.4, z + 1, 16, -9.9, z + 3, "wood_warm2")       # toe board
        if lift < 2:
            rail(m, -16, 16, -9, z + 1, "steel2", 32, 11)
    for k, z in enumerate((1, 33, 65)):                      # braces
        s = 1 if (k + (side > 0)) % 2 else -1
        m.bar((-14.5 * s, -9.8, z + 1), (14.5 * s, -9.8, z + 28), 0.5, "steel2")
        m.bar((14.5 * s, 9.8, z + 1), (-14.5 * s, 9.8, z + 28), 0.5, "steel2")
        ladder(m, side * 9, 7, z, z + 35, "ochre")
    if side < 0:
        m.block(-12, -5, 33, -2, 3, 40, "blue2", r=0.5, top="corv_navy2")       # tool chest
        for z in (35, 37.5):
            m.box(-11.5, -5.4, z, -2.5, -4.5, z + 0.5, "bare_metal")
        for x, c in ((-9, "war_red2"), (-3.5, "fabric_sage")):                  # paint
            drum(m, x, -3, 65, 70, 2.3, "bare_metal")
            drum(m, x, -3, 69.5, 70, 1.8, c)
        m.sag((-14.5, -9, 95), (14.5, -9, 95), 5, 0.45, "war_gun2")
        for x in (-7, 0, 7):                                 # work lights on a wire
            m.bar((x, -9.2, 88), (x, -9.2, 91), 0.4, "war_gun2")
            m.dot(x, -9.3, 87.4, "lamp_amber", 1.1)
        cloth, x0, x1, z0, z1 = "fabric_rust", -15, 3, 66, 95
    else:
        drum(m, 6, -2, 65, 75, 3.6, "blue2")                 # a gas bottle pair, a crate
        drum(m, 6, -2, 75, 76.5, 1.4, "steel")
        m.block(-9, -6, 65, 1, 2, 72, "wood_warm", r=0.5)
        for z in (66.5, 69):
            m.box(-9, -6.3, z, 1, -5.5, z + 0.5, "bark")
        m.block(-6, -4, 33, 4, 3, 41, "opt_yellow2", r=1.0, top="ter_paint")     # welding set
        m.box(-5, -4.4, 35, 0, -3, 39, "war_gun2")
        m.dot(2, -4.2, 37.5, "lamp_green_dim", 0.8)
        m.sag((4, -4, 36), (13, -9.5, 34), 2, 0.5, "war_gun2")
        cloth, x0, x1, z0, z1 = "fabric_oat2", -1, 15, 34, 63
    X, Y, Z = m._grid()                                      # a dust sheet, hanging in folds
    f = -10.0 + 0.55 * np.sin(X * 1.1 + Z * 0.05) * (0.5 + (z1 - Z) / 40.0)
    low = z0 + 1.6 * np.sin(X * 0.55 + side)
    on = (X > x0) & (X < x1) & (np.abs(Y - f) < 0.5) & (Z > low) & (Z < z1)
    m.fill(on, cloth)
    m.fill(on & (np.sin(X * 1.1 + Z * 0.05) > 0.45), {"fabric_rust": "rust_streak", "fabric_oat2": "ter_path"}[cloth])
    for x in (x0 + 1, (x0 + x1) / 2, x1 - 1):
        m.dot(x, -9.8, z1, "bare_metal", 0.7)
    return m


# =========================================================== breaker's yard


def ibeam(m, a, b, mat, edge, h=2.2):
    """A length of girder lying anyhow."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    up = np.array([0, 0, h])
    m.bar(a, b, 0.6, mat)
    n = 5
    for k in range(1, n):
        m.bar(a + up * k / n, b + up * k / n, 0.45, mat)
    for q in (a - a, up):
        v = np.array([-(b - a)[1], (b - a)[0], 0.0])
        v = v / max(np.linalg.norm(v), 1e-6) * 0.9
        for s in (-1, 1):
            m.bar(a + q + v * s, b + q + v * s, 0.5, edge)


def plate(m, c, w, d, tilt, turn, mat, edge, thick=0.8, bend=0.0):
    """A hull plate, leaning: tilt up from flat, turned about z, maybe bent."""
    X, Y, Z = m._grid()
    x, y, z = X - c[0], Y - c[1], Z - c[2]
    u = x * math.cos(turn) + y * math.sin(turn)
    v = -x * math.sin(turn) + y * math.cos(turn)
    p = v * math.cos(tilt) + z * math.sin(tilt)
    q = -v * math.sin(tilt) + z * math.cos(tilt) - bend * u * u
    on = (np.abs(u) < w) & (np.abs(p) < d) & (np.abs(q) < thick)
    m.fill(on, mat)
    m.fill(on & ((np.abs(u) > w - 0.8) | (np.abs(p) > d - 0.8)), edge)
    m.fill(on & (np.abs(u) < 0.35), edge)
    m.fill(on & (np.abs(np.abs(u) - w * 0.55) < 0.45) & (np.abs(np.abs(p) - d * 0.6) < 0.45), "bare_metal")


def build_scrap(v):
    m = model(56, 42, 29)
    rnd = random.Random(30 + v)
    X, Y, Z = m._grid()
    n = finer.noise3(m.g.shape, 9, 5 + v)
    A = np.arctan2(Y / 19.5, X / 26.5)
    r = np.hypot(X / 26.5, Y / 19.5) * (1.06 + 0.07 * np.sin(A * 3 + v) + 0.06 * np.sin(A * 7 + 2 * v))
    m.fill(Z < (1 - r * r) * 12 * (0.75 + 0.5 * n) - 0.4, "soot")
    m.fill((m.g == M["soot"]) & (n > 0.62), "grime")
    paints = (("olive2", "opt_iron2"), ("rusty", "rust_streak"), ("opt_iron", "steel2"), ("rust2", "rust_streak"), ("gunmetal", "opt_iron2"), ("ochre2", "rust_streak"))
    for k in range(17):                                      # torn plates, the big ones low
        a, q = k * 2.4 + v, math.sqrt((k + 0.7) / 17.0)
        x, y = math.cos(a) * 20 * q, math.sin(a) * 13.5 * q
        z = 12.5 * (1 - q * q) + 1.2
        c, e = paints[(k + v * 2) % len(paints)]
        plate(m, (x, y, z), rnd.uniform(4, 7), rnd.uniform(2.6, 4.4), rnd.uniform(-0.9, 0.5), rnd.uniform(-0.7, 0.7), c, e, bend=rnd.choice((0, 0, 0.02, -0.02)))
    for k in range(5):                                       # beams and pipes
        a = rnd.uniform(0, TAU)
        x, y = math.cos(a) * 11, math.sin(a) * 7
        w = rnd.uniform(6, 11)
        z = 8 + rnd.uniform(0, 3)
        if k % 2:
            ibeam(m, (x - w, y - 3, z - 3), (x + w, y + 2, z + rnd.uniform(0, 6)), "rusty", "ochre2")
        else:
            m.bar((x - w, y + 2, z), (x + w, y - 4, z + 3), 1.2, "copper" if k else "pipe")
            m.dot(x + w, y - 4, z + 3, "soot", 0.9)
    for x, y, z, r1 in ((-20, -12, 4, 4.2), (20, 7, 6, 3.6)):                    # a wheel, a cog
        cyl_y(m, x, y - 1.4, y + 1.4, z, r1, "opt_iron", r1 * 0.55)
        cyl_y(m, x, y - 0.9, y + 0.9, z, r1 * 0.3, "steel2")
        for q in range(6):
            aa = q * TAU / 6
            m.bar((x, y, z), (x + math.cos(aa) * r1 * 0.8, y, z + math.sin(aa) * r1 * 0.8), 0.5, "steel2")
    p = None
    for k in range(60):                                      # a coil of cable run out down the front
        a = k * 0.42
        q = (10 + a * 0.25 + 3.2 * math.cos(a), -15 + 1.6 * math.sin(a), 2.5 + 1.5 * math.sin(a * 0.5) ** 2)
        if p:
            m.bar(p, q, 0.55, "war_gun2" if k % 20 > 2 else "ochre")
        p = q
    if v == 0:                                               # an engine bell and a cockpit
        for k in range(22):
            t = k / 21.0
            drum(m, -10, -7, 11 + t * 11, 11.6 + t * 11, 7.4 - 3.2 * t ** 0.7, "opt_iron" if k % 7 else "steel2", 5.6 - 3.2 * t ** 0.7)
        drum(m, -10, -7, 21.5, 25, 3.2, "gunmetal")
        drum(m, -10, -7, 24, 25, 4.0, "steel2")
        for k in range(8):
            a = k * TAU / 8
            m.bar((-10 + math.cos(a) * 7, -7 + math.sin(a) * 7, 12), (-10 + math.cos(a) * 4.2, -7 + math.sin(a) * 4.2, 20), 0.45, "copper")
        m.ellipsoid((12, -5, 11.5), (9, 5.6, 5.6), "opt_iron")
        m.ellipsoid((12, -5.6, 12.2), (7.8, 5.2, 5.4), "blue2")
        for x in (7.5, 12, 16.5):                            # its frame, two panes gone
            X2 = np.abs(X - x) < 0.5
            m.fill(X2 & (((X - 12) / 8.4) ** 2 + ((Y + 5.4) / 5.7) ** 2 + ((Z - 12) / 5.9) ** 2 < 1), "steel2", only_solid=True)
        m.ellipsoid((14.3, -9.6, 13.4), (1.7, 2.2, 2.0), "soot", only_solid=True)
        m.box(4, -10.8, 10.4, 20, -9.8, 11.4, "ochre2")
    else:                                                    # a ship's ribs and a clan's shield
        for q in range(4):
            x = -18 + q * 5.2
            p0 = None
            for k in range(13):
                t = k / 12.0
                p1 = (x - 2 * t, 5 - 13 * math.sin(t * 1.9) * 0.8, 5 + (21 - q * 2.4) * math.sin(t * 1.57))
                if p0:
                    m.bar(p0, p1, 1.25 - 0.5 * t, "red_dark" if q % 2 else "red2")
                p0 = p1
        m.bar((-19, 1, 14), (-3, 1, 11), 0.8, "opt_iron")
        cyl_y(m, 11, -13, -11, 12, 7.6, "olive2")
        cyl_y(m, 11, -13.6, -11, 12, 7.6, "ochre2", 6.4)
        cyl_y(m, 11, -13.6, -11, 12, 2.0, "ochre2")
        for q in range(8):
            a = q * TAU / 8 + 0.2
            m.dot(11 + math.cos(a) * 7, -13.4, 12 + math.sin(a) * 7, "steel2", 0.6)
        for q in range(3):
            a = q * TAU / 3 + 0.5
            m.bar((11 + math.cos(a) * 2, -13.2, 12 + math.sin(a) * 2), (11 + math.cos(a) * 6, -13.2, 12 + math.sin(a) * 6), 0.7, "ochre2")
    wear(m, "olive2", "rust_streak", 0.25, 7, 3 + v)
    wear(m, "opt_iron", "grime", 0.25, 7, 6 + v)
    m.soft = False
    return m


def build_claw():
    """A grab crane on tracks: engine house, cab, lattice jib, five-tined grab."""
    m = model(56, 26, 69)
    X, Y, Z = m._grid()
    for s in (-1, 1):                                        # tracks
        y = s * 9.5
        d = np.hypot(X - np.clip(X, -23, -1), Z - 3.6)
        m.fill((np.abs(Y - y) < 3) & (d < 3.6), "war_gun")
        m.fill((np.abs(Y - y) < 3) & (d < 3.6) & (d > 2.9) & (np.floor(X / 1.5) % 2 == 0), "opt_iron")
        m.fill((np.abs(Y - y) < 3.1) & (d < 2.4) & (np.abs(Y - y) > 2.4), "rust_streak")
        for x in range(-22, 0, 5):
            cyl_y(m, x, y - 3.2, y + 3.2, 3.6, 1.8, "opt_iron")
            cyl_y(m, x, y - 3.4, y + 3.4, 3.6, 0.7, "steel2")
    drum(m, -12, 0, 5, 8, 8, "opt_iron2")
    m.block(-26, -9, 8, 1, 9, 20, "ochre2", r=1.5)
    m.block(-27, -9.5, 8, -20, 9.5, 17, "rust_streak", r=1.5)                   # counterweight
    m.box(-25.5, -9.2, 19, 0.5, 9.2, 20.5, "rust2")
    m.box(-19, -9.4, 10, -11.5, -8, 17.5, "war_gun2")         # grille
    for z in np.arange(10.5, 17.5, 1.5):
        m.box(-18.5, -9.5, z, -12, -8.5, z + 0.5, "steel2")
    m.box(-10, -9.4, 9.5, -1, -8.5, 10.5, "ochre")
    m.block(-9, -10.5, 11, 1.5, 0, 26, "ochre2", r=1.0)      # cab
    m.box(-9.5, -11, 25.5, 2, 0.5, 27, "rust2")
    m.box(-7.8, -11, 15, 0.4, -9, 24, "war_gun2")
    m.box(-7.3, -10.8, 15.5, -4, -9, 23.5, "window_dim")
    m.box(-3.4, -10.8, 15.5, 0, -9, 23.5, "window_dim")
    m.box(1, -9, 15, 1.8, -1.5, 24, "window_dim")
    m.box(-2.6, -10.9, 15.5, -0.6, -9, 19.5, "war_gun2")
    m.dot(-1.6, -10.3, 20.5, "war_gun2", 1.1)
    m.bar((-16, 4, 20), (-16, 4, 28), 1.4, "opt_iron")       # stack
    m.bar((-16, 4, 28), (-17.5, 4, 30), 1.4, "soot")
    m.ellipsoid((-22, -9.6, 13), (2.4, 0.8, 2.4), "olive2")  # the clan's mark
    m.dot(-22, -10.2, 13, "ochre", 0.9)

    def lattice(a, b, w0, w1, mat, lace, n):
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        up = np.array([-d[2], 0, d[0]])
        old = None
        for k in range(n + 1):
            t = k / n
            c, w = a + (b - a) * t, w0 + (w1 - w0) * t
            q = [c + up * w * i + np.array([0, w * j, 0]) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            if old:
                for i in range(4):
                    m.bar(old[i], q[i], 0.75, mat)
                    m.bar(old[i], q[(i + 1) % 4], 0.45, lace)
            old = q
    lattice((-8, 3, 20), (3, 3, 63), 2.9, 1.9, "ochre2", "opt_iron", 9)
    lattice((3, 3, 63), (20, 3, 47), 1.9, 1.4, "ochre2", "opt_iron", 5)
    cyl_y(m, 3, 0, 6, 63, 2.6, "opt_iron")
    cyl_y(m, 20, 1, 5, 46.5, 2.0, "opt_iron")
    m.bar((-15, 3, 20), (-4, 3, 42), 1.5, "opt_iron2")       # rams
    m.bar((-4, 3, 42), (0, 3, 49), 0.9, "bare_metal")
    m.bar((6, 3, 51), (12, 3, 55), 0.9, "bare_metal")
    m.sag((-3, 0.2, 40), (12, 0.6, 52), -5, 0.5, "war_gun2") # hose
    for y in (2, 4):
        m.bar((20, y, 31), (20, y, 46), 0.4, "bare_metal")
    m.block(17, 0, 27, 23, 6, 32, "ochre2", r=1.0, top="ochre")
    drum(m, 20, 3, 25, 27, 3.4, "opt_iron")
    for k in range(5):                                       # tines, bowed like a hand
        a = k * TAU / 5 - 0.3
        old = None
        for q in range(9):
            t = q / 8.0
            r = 2.6 + 6.0 * math.sin(t * 2.75) ** 0.8 if t < 1 else 2.8
            p = (20 + math.cos(a) * r, 3 + math.sin(a) * r, 26 - 15.5 * t)
            if old:
                m.bar(old, p, 1.35 - 0.7 * t, "steel2" if q < 7 else "bare_metal")
            old = p
        m.bar((20, 3, 24), (20 + math.cos(a) * 6.5, 3 + math.sin(a) * 6.5, 21), 0.6, "bare_metal")
    m.dot(3, 3, 67, "lamp_red", 1.1)
    m.box(1.6, -8, 24, 3, -6, 25.5, "lamp_white")
    wear(m, "ochre2", "rusty", 0.3, 8, 14)
    m.soft = False
    return m


# ================================================================ the hive


def build_vat(v):
    """A vat the hive grew: swollen between its hoops, gripped by roots, a slit
    that shows the brew, more of it seething in the lip."""
    m = model(84, 84, 94)
    X, Y = (np.squeeze(q) for q in m._grid()[:2])
    X, Y = np.broadcast_arrays(X[:, None] if X.ndim == 1 else X, Y[None, :] if Y.ndim == 1 else Y)
    A, R = np.arctan2(Y, X), np.hypot(X, Y)
    glow, dim = (("red_glow", "red_glow_dim"), ("green_glow", "green_glow_dim"))[v]
    top = 82.0
    waves = 0.6 * np.sin(A * 9 + 1) + 0.4 * np.sin(A * 17)
    m.col(R < 39 + 1.2 * np.sin(A * 7), 0, 3, "umbra_black2")
    m.col((R < 36.5 + 1.2 * np.sin(A * 7)), 3, 5, "umbra_black")

    def body(z):
        t = (z - 5) / (top - 5)
        return 25 + 10.5 * math.sin(t * math.pi * (0.9 if v else 0.75) + 0.2)
    for k in range(10, int(top * 2)):
        z = k / 2.0 + 0.25
        h = (z - 5) % 14.0                                   # hoops of violet, skin swelling between
        r = body(z) + 1.6 * math.sin(h / 14.0 * math.pi) + waves * 0.5
        hoop = h < 2.0
        if hoop:
            r = r + 1.8 * math.sin((h + 0.2) / 2.2 * math.pi) + 0.6
        lay = m.g[:, :, k]
        wall = (R < r) & (R > r - 7)
        lay[R <= r - 7] = M["umbra_black2"]
        lay[wall] = M["umbra_black"]
        if hoop:
            lay[(R < r) & (R > r - 2)] = M["umbra_violet"]
        else:                                                # long veins under the skin
            vein = np.abs((A * 10 / TAU + 0.12 * math.sin(z * 0.23)) % 1.0 - 0.5) < 0.022
            lay[(R < r) & (R > r - 1) & vein] = M["red_dark" if v == 0 else "st_beetle"]
        if 20 < z < 64:                                      # the slit
            w = 9.5 * math.sin((z - 20) / 44.0 * math.pi) ** 0.8
            slot = (Y < 0) & (np.abs(X) < w) & wall
            lip = (Y < 0) & (np.abs(X) < w + 2) & ~(np.abs(X) < w)
            lay[(R < r + 1.0) & (R > r - 3) & lip] = M["umbra_violet"]
            if not hoop:
                lay[slot & (R > r - 2)] = 0
                f = np.sin(X * 0.8 + z * 0.5) + np.sin(z * 0.9 - X * 0.35)
                lay[slot & (R <= r - 2)] = M[("st_wine", "st_beetle2")[v]]
                lay[slot & (R <= r - 2) & (f > 0.5)] = M[dim]
                lay[slot & (R <= r - 2) & (f > 1.6)] = M[glow]
    z0, z1 = top, top + 5                                    # the mouth, an uneven lip of teeth
    rim = body(top) + 1
    m.col((R < rim + 2.0 + waves * 0.6) & (R > rim - 5), z0 - 2, z1 - 1, "umbra_violet")
    m.col((R < rim + 0.8 + waves * 0.6) & (R > rim - 4), z1 - 1, z1, "umbra_black")
    m.col(R <= rim - 5, z0 - 6, z1 + 6, 0)
    m.col(R <= rim - 5, z0 - 7, z0 - 5, ("st_wine", "st_beetle2")[v])
    turn = np.sin(A * 3 + R * 0.32) + 0.5 * np.sin(A * 5 - R * 0.21 + v)          # a dark brew that glows only where it is stirred
    m.col((R <= rim - 5) & (turn > 0.62), z0 - 5.5, z0 - 5, dim)
    rnd = random.Random(70 + v)
    for _ in range(26):                                      # froth
        a, q = rnd.uniform(0, TAU), (rim - 8) * math.sqrt(rnd.random())
        s = rnd.uniform(1.0, 3.0)
        m.ellipsoid((math.cos(a) * q, math.sin(a) * q, z0 - 5), (s, s, s * 0.75), ("st_wine", "st_beetle2")[v] if rnd.random() < 0.7 else dim)
    for k in range(18):
        a = k * TAU / 18 + 0.1
        q = rim - 1.5
        m.bar((math.cos(a) * q, math.sin(a) * q, z1 - 1), (math.cos(a) * (q - 2.4), math.sin(a) * (q - 2.4), z1 + 3.2 + (k * 7 % 3) * 0.8), 1.2, "umbra_violet", 0.45)
    for k in range(7):                                       # roots that climb it
        a = math.pi * 1.5 + (k + 0.5) * TAU / 7
        old = None
        for q in range(19):
            t = q / 18.0
            z = 1.5 + 66 * t
            aa = a + 0.16 * math.sin(t * 5 + k)
            r = max(39.5 - 26 * t, 0) if t < 0.12 else body(z) + 2.6
            r = min(r, 40.0)
            p = (math.cos(aa) * r, math.sin(aa) * r, z)
            if old:
                m.bar(old, p, 2.4 - 1.6 * t, "red_dark" if v == 0 else "st_beetle")
            old = p
        for s in (-1, 1):                                    # toes
            m.bar((math.cos(a) * 37, math.sin(a) * 37, 2.5), (math.cos(a + s * 0.12) * 40.5, math.sin(a + s * 0.12) * 40.5, 0.8), 1.6, "red_dark" if v == 0 else "st_beetle", 0.8)
    for s in (-1, 1):                                        # a feeding hose each side
        old = None
        for q in range(15):
            t = q / 14.0
            a = -math.pi / 2 + s * (0.95 + 0.25 * math.sin(t * math.pi))
            r = body(6 + 70 * t) + 3.4 + 2.0 * math.sin(t * math.pi)
            p = (math.cos(a) * min(r, 40), math.sin(a) * min(r, 40), 4 + 76 * t)
            if old:
                m.bar(old, p, 1.7, "umbra_violet" if q % 2 else "umbra_black2")
            old = p
    m.soft = False
    return m


MODELS = {"vx_sm_pit": build_pit, "vx_sm_block": build_block, "vx_sm_leg": build_leg, "vx_sm_girder": build_girder, "vx_sm_hoist": build_hoist,
          "vx_sm_scaffold_l": lambda: build_scaffold(-1), "vx_sm_scaffold_r": lambda: build_scaffold(1),
          "vx_sm_scrap": lambda: build_scrap(0), "vx_sm_scrap_v2": lambda: build_scrap(1), "vx_sm_claw": build_claw,
          "vx_sm_vat": lambda: build_vat(0), "vx_sm_vat_v2": lambda: build_vat(1)}
TALL = ("vx_sm_leg",)
HALVES = ("vx_sm_vat", "vx_sm_vat_v2")
FLAT = ("vx_sm_pit", "vx_sm_block")


def halves(m, name):
    """Cut down the middle, west and east: too wide for one sheet. The west
    half runs one world voxel on under the east one, or its shaded edge shows."""
    w = m.sx // 2
    for e, g in (("l", m.g[:w + 2]), ("r", m.g[w:])):
        q = model(g.shape[0] / 2.0, m.sy / 2.0, m.sz / 2.0)
        q.g[:] = g
        q.soft = False
        yield "%s_%s" % (name, e), q


def storeys(m, name):
    """Cut across at half its height, the upper one stood on the lower."""
    cut = 150
    for nm, g in ((name, m.g[:, :, :cut]), (name + "_top", m.g[:, :, cut:])):
        q = model(m.sx / 2.0, m.sy / 2.0, g.shape[2] / 2.0)
        q.g[:] = g
        q.soft = False
        yield nm, q


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or any(n.startswith("vx_sm_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        for nm, q in (halves(m, n) if n in HALVES else storeys(m, n) if n in TALL else ((n, m),)):
            if n not in FLAT:
                q.extra["true_shade"] = True                 # light passes under arms and beams
            man = q.export(nm, blend=not fast, preview=not fast)
            print(nm, "%dx%dx%d" % (q.sx, q.sy, q.sz), "sheet %dx%d" % (man["w"] * (man["depth"] + 1), man["h"]))


if __name__ == "__main__":
    main()
