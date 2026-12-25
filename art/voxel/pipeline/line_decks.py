"""Galaxy at Large: inside the old freight line's stations (stations/
line_deck.gd). Clean company work: grey plate, white panels, the blue stripe,
yellow on what moves. Everything was hung up where it belongs thirty years ago.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/line_decks.py [piece ...] [--fast]

Out: vx_lw_<piece>.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from lair_decks import chain  # noqa: E402
from mother_decks import crate, done, line3, tube  # noqa: E402

M = V.M
BODY, BODY2, TRIM, PIPE, MOVES = "ter_conc", "ter_conc2", "blue", "copper", "ochre2"


def bolts(m, x0, x1, y, z, step=8, mat="bare_metal"):
    for x in range(int(x0), int(x1), step):
        K.vox(m, x, y, z, mat)


def forge():
    """The plate forge: a pot three men deep, sunk in the deck behind a rail.
    You look down into it."""
    m = V.Model(168, 148, 30)
    X, Y = K.xy(m)
    d = np.hypot(X, Y * 1.14)
    a = np.arctan2(Y, X)
    m.g[d < 80, 0] = M["gunmetal"]
    m.g[(d < 80) & (np.mod(a * 24 / math.pi, 2) < 0.2), 0] = M["dark"]
    for z in range(1, 9):
        m.g[(d < 74 - z * 0.7) & (d > 44), z] = M["gunmetal2" if z < 4 else BODY2]
    m.g[(d < 68) & (d > 65), 8] = M[TRIM]
    m.g[(d < 74) & (d > 71), 3] = M["hazard"]
    m.g[(d < 74) & (d > 71) & (np.mod(a * 20 / math.pi, 2) < 1), 3] = M["hazard_k"]
    for z in range(4, 17):                                     # the lip, scorched
        r = 54 - abs(z - 10) * 0.5
        m.g[(d < r) & (d > 43), z] = M["opt_iron2" if z % 5 else "soot"]
    m.g[(d < 53) & (d > 43), 16] = M["opt_iron"]
    m.g[(d < 46) & (d > 43), 16] = M["ter_scorch"]
    # the melt: crust floating on it, brighter to the middle
    rnd = random.Random(4)
    m.g[d <= 43, :] = 0
    m.g[d <= 43, 1] = M["liq_lava"]
    m.g[d <= 43, 2] = M["furnace"]
    n = np.zeros_like(X, dtype=float)
    for _ in range(26):
        q, r = rnd.uniform(0, math.tau), rnd.uniform(10, 40)
        n += 1.5 * np.exp(-(((X - r * math.cos(q)) / rnd.uniform(3, 9)) ** 2 + ((Y - r * math.sin(q) / 1.14) / rnd.uniform(3, 6)) ** 2))
    m.g[(d <= 43) & (n < 0.1), 2] = M["molten"]
    m.g[(d <= 43) & (n > 0.62), 3] = M["ember"]
    m.g[(d <= 43) & (n > 1.1), 3] = M["red_dark"]
    m.g[(d <= 43) & (d > 39 + 1.6 * np.sin(a * 9)), 3] = M["ember"]
    m.g[(d <= 43) & (d > 41), 3] = M["red_dark"]
    for i in range(8):                                         # burners, each with its own feed
        q = i * math.tau / 8 + 0.2
        x, y = 60 * math.cos(q), 60 * math.sin(q) / 1.14
        KI.disc_slab(m, x, y, 6, 9, 19, "steel2")
        KI.disc_slab(m, x, y, 6, 17, 19, "copper")
        KI.disc_slab(m, x, y, 3, 19, 21, "ember")
        tube(m, [(x, y, 13), (x * 0.86, y * 0.86, 21), (x * 0.76, y * 0.76, 17)], "copper", r=1.6)
        tube(m, [(x, y, 11), (x * 1.16, y * 1.16, 9), (x * 1.2, y * 1.2, 2)], "soot", r=1.2)
    return done(m, 201, dapple=0.14)


def crane_n():
    """A portal crane's foot on the far rail."""
    m = V.Model(44, 24, 104)
    m.box(-20, -8, 0, 20, 8, 5, "gunmetal")
    m.box(-18, -7, 5, 18, 7, 12, MOVES)
    for x in (-13, 9):
        KI.disc_slab(m, x + 2, -9, 4, 1, 6, "bare_metal")
    for x in (-15, 9):
        m.box(x, -4, 12, x + 6, 4, 104, MOVES)
        m.box(x + 2, -5, 12, x + 4, -4, 104, "opt_yellow")
    for z in range(16, 98, 14):
        tube(m, [(-10, 0, z), (10, 0, z + 11)], "ochre2", r=1.3)
        m.box(-10, -2, z, 10, 2, z + 2, "gunmetal2")
    m.box(-15, -6, 14, 15, -5, 22, "hazard")
    for x in range(-15, 15, 6):
        m.box(x, -7, 14, x + 3, -6, 22, "hazard_k")
    return done(m, 202, dapple=0.1)


def crane():
    """The rest of it: two lattice beams overhead, the crab, the hook, the near foot."""
    m = V.Model(56, 182, 122)
    for x in (-15, 9):
        m.box(x, -88, 102, x + 6, 88, 105, MOVES)
        m.box(x, -88, 114, x + 6, 88, 117, MOVES)
        m.box(x + 2, -88, 117, x + 4, 88, 118, "opt_yellow")
        for y in range(-84, 84, 14):
            tube(m, [(x + 3, y, 105), (x + 3, y + 7, 114)], "ochre2", r=1.2)
            tube(m, [(x + 3, y + 7, 114), (x + 3, y + 14, 105)], "ochre2", r=1.2)
    for y in (-88, 82):
        m.box(-15, y, 100, 15, y + 6, 118, "gunmetal2")
    # the crab, with its winch, and the block hanging from it
    m.box(-20, 4, 116, 20, 34, 120, "steel2")
    m.box(-14, 8, 120, 14, 30, 122, BODY)
    m.box(-20, 4, 118, 20, 6, 120, "hazard")
    for x in (-4, 4):
        tube(m, [(x, 19, 116), (x, 19, 72)], "opt_iron", r=0.8)
    m.box(-8, 14, 62, 8, 24, 73, MOVES)
    m.box(-8, 13, 65, 8, 14, 69, "hazard_k")
    for q in range(9):
        t = q / 8 * math.pi * 1.3 - 0.5
        m.ellipsoid((6 * math.sin(t), 19, 55 - 6 * math.cos(t) + 1), (2, 2, 2), "bare_metal")
    # the cab under the beam
    m.box(-12, -70, 84, 12, -50, 101, BODY)
    m.box(-13, -71, 88, 13, -49, 96, "window")
    for x in (-13, -5, 4, 12):
        m.box(x, -72, 86, x + 1, -71, 98, "gunmetal")
    m.box(-12, -71, 84, 12, -70, 87, TRIM)
    # lamps under the beams
    for y in (-74, -40, -10, 46, 72):
        for x in (-13, 11):
            m.box(x, y, 100, x + 3, y + 6, 102, "lamp_white")
    # the near foot
    m.box(-20, -91, 0, 20, -76, 5, "gunmetal")
    m.box(-18, -90, 5, 18, -77, 12, MOVES)
    for x in (-15, 9):
        m.box(x, -87, 12, x + 6, -79, 102, MOVES)
        m.box(x + 2, -88, 12, x + 4, -87, 102, "opt_yellow")
    for z in range(16, 98, 14):
        tube(m, [(-10, -83, z), (10, -83, z + 11)], "ochre2", r=1.3)
    m.box(-15, -89, 14, 15, -88, 22, "hazard")
    for x in range(-15, 15, 6):
        m.box(x, -90, 14, x + 3, -89, 22, "hazard_k")
    return done(m, 203, dapple=0.1)


def rib():
    """A foot of one of the great arches outside, coming down through the deck."""
    m = V.Model(40, 30, 112)
    m.box(-18, -12, 0, 18, 12, 4, "gunmetal")
    m.box(-16, -10, 4, 16, 10, 16, BODY2)
    m.box(-16, -11, 9, 16, -10, 13, TRIM)
    for z in range(16, 112):
        k = 12 - (z - 16) * 0.03
        for s in (-1, 1):
            m.box(s * k - 2.6, -6, z, s * k + 2.6, 6, z + 1, BODY)
            m.box(s * k - 0.8, -7, z, s * k + 0.8, -6, z + 1, TRIM if (z // 12) % 2 else "white2")
    for z in range(18, 106, 16):
        tube(m, [(-10, 0, z), (10, 0, z + 13)], "steel2", r=1.7)
        m.box(-10, -3, z - 1, 10, 3, z + 1, "gunmetal2")
    m.box(-5, -13, 18, 5, -10, 22, "gunmetal2")
    m.box(-4, -14, 19, 4, -13, 20.5, "lamp_amber")
    bolts(m, -14, 16, -11, 6, 5)
    return done(m, 204, dapple=0.1)


def rollers():
    """Where a plate comes out of the forge, still red, on its way to the slip."""
    m = V.Model(150, 48, 24)
    for y in (-19, 16):
        m.box(-72, y, 0, 72, y + 4, 12, BODY2)
        m.box(-72, y, 12, 72, y + 4, 14, MOVES)
        for x in range(-70, 72, 20):
            m.box(x, y - 1, 0, x + 5, y + 5, 12, "gunmetal")
    for x in range(-68, 72, 8):
        m.cylinder((x, -1, 10), 3, 32, "y", "bare_metal" if (x // 8) % 2 else "steel2")
    m.box(-66, -14, 13, 4, 13, 16, "ember")
    m.box(-66, -14, 14, -34, 13, 16, "furnace")
    for i in range(5):                                         # scale cracking as it cools
        tube(m, [(-62 + i * 13, -13, 16), (-57 + i * 13, -3 + i % 3 * 3, 16), (-61 + i * 13, 12, 16)], "red_dark" if i > 1 else "ember", r=0.8)
    m.box(-6, -14, 14, 4, 13, 16, "red_dark")
    m.box(22, -14, 13, 66, 13, 16, "steel")
    m.box(22, -14, 16, 66, 13, 17, "bare_metal")
    m.box(30, -6, 17, 38, 2, 18, "ivory2")
    m.box(4, -22, 0, 18, 22, 6, "gunmetal")                    # rolls that press it flat
    for y in (-22, 16):
        m.box(5, y, 6, 17, y + 6, 24, BODY)
        m.box(5, y - 0.5, 18, 17, y + 6.5, 21, TRIM)
    m.cylinder((11, 0, 20), 3.4, 32, "y", "heat_blue")
    return done(m, 205, dapple=0.12)


def press():
    """A drop press taller than two men, its ram up."""
    m = V.Model(64, 44, 92)
    m.box(-28, -16, 0, 28, 18, 8, "gunmetal")
    m.box(-24, -13, 8, 24, 15, 24, BODY2)
    m.box(-14, -14, 24, 14, 13, 28, "bare_metal")
    m.box(-10, -10, 28, 10, 9, 30, "ember")
    for x in (-26, 18):
        m.box(x, -6, 8, x + 8, 14, 74, BODY)
        m.box(x + 1, -7, 14, x + 7, -6, 70, "white2")
        m.box(x + 3, -8, 14, x + 5, -7, 70, TRIM)
    m.box(-28, -12, 68, 28, 16, 84, BODY)
    m.box(-28, -13, 78, 28, -12, 81, TRIM)
    m.box(-9, -13, 44, 9, 11, 56, MOVES)
    m.cylinder((0, 0, 62), 6, 14, "z", "bare_metal")
    for x in range(-9, 9, 6):
        m.box(x, -14, 45, x + 3, -13, 49, "hazard_k")
    KI.disc_slab(m, 0, 2, 9, 84, 90, "copper")
    tube(m, [(20, 8, 84), (24, 10, 90), (30, 10, 70), (30, 10, 8)], PIPE, r=1.5)
    m.box(-30, -18, 8, -24, -12, 34, "gunmetal2")
    m.box(-29, -19, 26, -25, -18, 32, "lamp_green")
    K.vox(m, -27, -18.5, 22, "lamp_red")
    return done(m, 206, dapple=0.12)


def lathe():
    """A turning bench with an engine shaft in its jaws."""
    m = V.Model(108, 36, 40)
    m.box(-50, -11, 0, 50, 13, 6, "gunmetal")
    m.box(-48, -9, 6, 48, 11, 14, BODY2)
    m.box(-48, -10, 10, 48, -9, 12, TRIM)
    m.box(-50, -11, 14, -26, 13, 36, BODY)
    m.box(-49, -12, 28, -27, -11, 33, "white2")
    for i, c in enumerate(("lamp_green", "lamp_amber", "gunmetal")):
        m.box(-46 + i * 6, -13, 29, -43 + i * 6, -12, 32, c)
    m.cylinder((-22, 1, 25), 9, 7, "x", "bare_metal")
    m.cylinder((10, 1, 25), 5, 60, "x", "steel")
    for x in (-10, 6, 24):
        m.cylinder((x, 1, 25), 7, 5, "x", "copper" if x == 6 else "bare_metal")
    m.box(36, -8, 14, 48, 10, 32, BODY)
    m.box(0, -14, 14, 14, -4, 24, MOVES)
    m.box(5, -6, 20, 9, -3, 25, "heat_gold")
    rnd = random.Random(5)
    for _ in range(26):                                        # swarf
        x, y = rnd.uniform(-20, 34), rnd.uniform(-12, -8)
        m.box(x, y, 14, x + 2, y + 1, 15, rnd.choice(["bare_metal", "heat_blue", "heat_gold"]))
    return done(m, 207, dapple=0.12)


def tools():
    """The tool wall: every spanner on its hook, its shape painted behind it."""
    m = V.Model(108, 18, 56)
    m.box(-52, 4, 10, 52, 7, 54, BODY)
    m.box(-52, 3, 50, 52, 4, 53, TRIM)
    m.box(-52, 0, 8, 52, 7, 12, "gunmetal2")
    rnd = random.Random(9)
    for i in range(13):
        x, h = -47 + i * 7.6, rnd.randint(14, 30)
        z1 = 47
        c = rnd.choice(["bare_metal", "steel2", "bare_metal", MOVES])
        m.box(x - 1.5, 3, z1 - h, x + 2.5, 4, z1 + 1, "blue2")
        if i == 8:                                             # one is missing. Only its shape is left
            continue
        m.box(x - 1, 1, z1 - h + 4, x + 1.5, 3, z1 - 3, c)
        k = i % 4
        if k == 0:
            KI.disc_slab(m, x, 2, 2, z1 - 5, z1, c)
        elif k == 1:
            m.box(x - 3, 1, z1 - 5, x + 3.5, 3, z1 - 2, "gunmetal")
        elif k == 2:
            m.box(x - 1.5, 0, z1 - h, x + 2, 3, z1 - h + 7, "red2")
        else:
            m.box(x - 2.5, 1, z1 - 4, x - 1, 3, z1 + 1, c)
            m.box(x + 1.5, 1, z1 - 4, x + 3, 3, z1 + 1, c)
    for i in range(6):
        crate(m, -48 + i * 17, -4, 0, 13, 9, 8, ["blue2", "gunmetal2", "ochre2"][i % 3], "steel2")
    return done(m, 208, dapple=0.08)


def board():
    """The line's board: eight stations on one blue line, a lamp for each.
    The first is green."""
    m = V.Model(124, 16, 64)
    m.box(-60, 2, 6, 60, 7, 62, "gunmetal2")
    m.box(-58, 1, 8, 58, 2, 60, "corv_navy")
    m.box(-60, 0, 58, 60, 2, 62, BODY)
    m.box(-60, 0, 6, 60, 2, 9, BODY)
    for x in range(-24, 24, 6):                                # its name, too worn to read
        m.box(x, -0.5, 59, x + 4, 0, 61, "blue")
    pts = [(-48, 30), (-34, 40), (-20, 33), (-4, 44), (10, 34), (24, 22), (38, 30), (50, 42)]
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        line3(m, (x0, 0.8, z0), (x1, 0.8, z1), "blue", r=1.0)
    for i, (x, z) in enumerate(pts):
        m.box(x - 4, -1, z - 4, x + 4, 1, z + 4, "bare_metal")
        m.box(x - 3, -2, z - 3, x + 3, -1, z + 3, "lamp_green" if i == 0 else "red_dark")
        m.box(x - 5, 0, z - 9, x + 5, 1, z - 6, "ivory2")
    line3(m, (-48, 0.8, 30), (-48, 0.8, 14), "lamp_green_dim", r=0.8)      # the lane home
    line3(m, (-48, 0.8, 14), (0, 0.8, 14), "lamp_green_dim", r=0.8)
    m.box(-3, -1, 11, 5, 1, 17, "gold")
    return done(m, 209, dapple=0.05)


def desk():
    """Posy's desk: a workbench door on trestles, plans, a kettle, one very big spanner."""
    m = V.Model(88, 38, 36)
    for x in (-34, 26):
        for y in (-10, 7):
            tube(m, [(x, y, 0), (x + 4, 0, 13)], "bark2", r=1.6)
            tube(m, [(x + 8, y, 0), (x + 4, 0, 13)], "bark2", r=1.6)
    m.box(-40, -14, 13, 40, 14, 16, BODY)
    m.box(-40, -15, 13, 40, -14, 16, TRIM)
    m.box(-22, -10, 16, 6, 8, 17, "corv_navy")                 # plans of the yard
    for x in range(-20, 4, 4):
        m.box(x, -7, 17, x + 1, 5 - (x % 3) * 2, 17.6, "white2")
    m.box(-20, -2, 17, 4, -1, 17.6, "white2")
    KI.disc_slab(m, 24, 4, 6, 16, 18, "gunmetal")              # the kettle, on its ring
    KI.disc_slab(m, 24, 4, 5, 18, 26, "red2")
    KI.disc_slab(m, 24, 4, 3, 26, 28, "red2")
    KI.disc_slab(m, 24, 4, 1, 28, 30, "dark")
    tube(m, [(28, 2, 20), (33, 0, 26)], "red2", r=1.1)
    tube(m, [(20, 5, 26), (24, 5, 32), (28, 5, 26)], "dark", r=0.8)
    for i, c in enumerate(("white2", "red2", "teal2")):
        KI.disc_slab(m, 12 + i * 6, -8 + i, 2, 16, 20, c)
    line3(m, (-36, -10, 17.5), (-26, 8, 17.5), "bare_metal", r=2.0)     # the spanner
    KI.disc_slab(m, -26, 9, 4.6, 16, 20, "bare_metal", r0=2)
    KI.disc_slab(m, -36, -11, 3.6, 16, 20, "bare_metal", r0=1)
    tube(m, [(-34, 10, 16), (-34, 11, 30), (-26, 6, 34)], "steel2", r=0.9)
    m.box(-29, 2, 31, -22, 8, 34, MOVES)
    m.box(-28, 3, 30, -23, 7, 31, "lamp_white")
    return done(m, 210, dapple=0.1)


def lockers():
    """Eight lockers, one left open: a coat, a mug, a shift that never ended."""
    m = V.Model(92, 24, 50)
    for i in range(8):
        x = -44 + i * 11
        open_ = i == 5
        m.box(x, -5, 0, x + 10, 9, 46, BODY2 if not open_ else "gunmetal2")
        if open_:
            m.box(x + 1, -6, 3, x + 9, 4, 43, "dark")
            m.box(x + 2, 1, 14, x + 8, 4, 38, "blue2")
            m.box(x + 3, 0, 36, x + 7, 3, 40, "opt_yellow2")
            m.box(x + 2, -4, 3, x + 5, 2, 7, "bark2")
            m.box(x + 6, -4, 3, x + 9, 2, 7, "bark2")
            m.box(x + 9, -12, 1, x + 10.5, -5, 45, BODY)
        else:
            m.box(x + 0.5, -6, 2, x + 9.5, -5, 44, BODY if i % 2 else "white2")
            for z in (36, 38, 40):
                m.box(x + 2, -6.5, z, x + 8, -6, z + 1, "gunmetal")
            m.box(x + 7, -7, 21, x + 8.5, -6, 25, "bare_metal")
            m.box(x + 2, -6.5, 29, x + 6, -6, 32, "ivory2")
    m.box(-45, -5, 46, 45, 9, 48, TRIM)
    for x in (-38, -12, 24):
        KI.disc_slab(m, x, 2, 4, 48, 50, MOVES)                # hard hats
    return done(m, 211, dapple=0.1)


def engine():
    """A main engine on a stand, its covers off, taller than you."""
    m = V.Model(96, 52, 60)
    for x in (-30, 14):
        m.box(x, -18, 0, x + 6, 18, 4, "gunmetal")
        for s in (-1, 1):
            tube(m, [(x + 3, s * 16, 3), (x + 3, s * 10, 18)], MOVES, r=2.0)
    x, y, z = m._grid()
    r = np.sqrt(y ** 2 + (z - 31) ** 2)
    q = np.where(x < 10, 17 - 0.004 * (x + 14) ** 2, 9 + 0.32 * np.maximum(x - 10, 0) ** 1.08)
    xx = np.broadcast_to(np.floor(x), m.g.shape)
    body = np.broadcast_to((np.abs(x) < 42) & (r < q), m.g.shape)
    bell = np.broadcast_to((x > 14) & (r < q - 2.4), m.g.shape)
    m.fill(body, "steel2")
    m.fill(body & (np.mod(xx, 9) < 2), "copper")
    m.fill(body & (xx < -34), BODY)
    m.fill(body & (xx > 14), "opt_iron")
    m.fill(body & (xx > 38), "heat_blue")
    m.g[bell] = 0
    for i in range(10):
        a = i * math.tau / 10
        c, s = math.cos(a), math.sin(a)
        tube(m, [(-34, 15 * c, 31 + 15 * s), (-12, 19 * c, 31 + 19 * s), (8, 14 * c, 31 + 14 * s), (20, 13 * c, 31 + 13 * s)], ["copper", "soot", "red_dark"][i % 3], r=1.0)
    m.box(-10, -21, 24, 4, -16, 36, "white2")
    m.box(-8, -22, 30, 2, -21, 33, TRIM)
    return done(m, 212, dapple=0.14)


def slip():
    """A stretch of the slip's open floor: bars, and the dark under them."""
    m = V.Model(16, 16, 3)
    X, Y = K.xy(m)
    fx, fy = np.floor(X), np.floor(Y)
    m.g[(np.mod(fx + fy, 8) < 1) | (np.mod(fx - fy, 8) < 1), 0] = M["gunmetal2"]
    m.g[(np.mod(fx, 8) < 1) | (np.mod(fy, 8) < 1), 1] = M["steel2"]
    m.g[(np.mod(fy, 16) < 1), 2] = M[BODY2]
    return done(m, 213, dapple=0.1)


def cradle():
    """A blue block that holds a ship by its belly."""
    m = V.Model(40, 26, 18)
    m.box(-18, -10, 0, 18, 10, 4, "gunmetal")
    m.box(-15, -8, 4, 15, 8, 10, "blue2")
    m.box(-15, -9, 6, 15, -8, 8, "white2")
    m.box(-12, -7, 10, 12, 7, 14, "soot")
    m.box(-17, -11, 1, 17, -10, 3, "hazard")
    for x in range(-17, 17, 6):
        m.box(x, -11.5, 1, x + 3, -10.5, 3, "hazard_k")
    return done(m, 214, dapple=0.12)


PIECES = {f.__name__: f for f in (forge, crane_n, crane, rib, rollers, press, lathe, tools, board, desk, lockers, engine, slip, cradle)}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n, fn in PIECES.items():
        if want and n not in want:
            continue
        m = fn()
        man = m.export("vx_lw_" + n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), man["w"], man["h"])


if __name__ == "__main__":
    main()
