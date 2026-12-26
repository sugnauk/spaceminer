"""The fortified base of the "Break the base" contract (planets/big_gen.gd lays
it out, base_assault.gd plays it).

    vx_fo_wall_<0..2>       a piece of the outer wall, 48 units long
    vx_fo_end               a buttress where the wall stops, and beside the gate
    vx_fo_breach            where the cliff came down on it
    vx_fo_tower             a lookout's post on legs
    vx_fo_shield, _guns, _radio, + _dead     the three things you shut down
    vx_fo_command, _dead    the command post; vx_fo_barracks, _stores
    vx_fo_cells, _open      the lock-up
    vx_fo_deadgun           a big gun that has fallen across a door
    vx_fo_rubble_<0..2>     the mine tunnel's rubble: whole, half, dug through
    vx_fo_frame, _mouth     timbers of the tunnel; its mouth
    vx_fo_cart, _tanks, _desk
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402
import settlement as S  # noqa: E402

CONC = ("ter_conc", "ter_conc2", "ter_gravel")
PLATE = ("olive2", "steel2", "rusty", "gunmetal", "olive", "bare_metal")


def rust(m, on, seed, k=0.66, mat="rust_streak", scale=5.0):
    m.fill(on & (m.g > 0) & (V.noise3(m.g.shape, scale, seed) > k), mat)


def slab(m, x0, y0, x1, y1, h, seed, lean=0.0, r=2.0):
    """Poured concrete: rounded in plan, leaning in, stained, chipped at the rim."""
    X, Y, Z = m._grid()
    q = lean * Z
    d = np.hypot(X - np.clip(X, x0 + r + q, x1 - r - q), Y - np.clip(Y, y0 + r + q, y1 - r - q))
    n = V.noise3(m.g.shape, 3.5, seed)
    on = (d <= r) & (Z < h - 1.6 * np.maximum(0, n - 0.55) * 2)
    S.patch(m, on, CONC, seed, 7.0, (0.34, 0.74))
    m.fill(on & (np.abs(np.mod(Z, 8.0) - 7.7) < 0.3), "grime")
    m.fill(on & (n > 0.72) & (Z < 5), "ter_moss")
    return on


def wall(k):
    m = V.Model(37, 15, 34)
    rnd = random.Random(20 + k)
    slab(m, -17, -5, 17, 5, 15, 31 + k, 0.09, 1.5)
    x = -17.0
    while x < 16:                                          # mismatched armour bolted over it
        w = rnd.uniform(5, 10)
        x1 = min(17.2, x + w)
        h = rnd.uniform(21, 26)
        c = rnd.choice(PLATE)
        y = rnd.uniform(-0.6, 0.6)
        m.block(x, y - 2.0, 9, x1 - 0.4, y + 1.4, h, c, 0.7, top="grime")
        rust(m, m.g == V.M[c], 60 + k * 7 + int(x + 20))
        for q in (x + 0.9, x1 - 1.3):
            for z in (11, h - 1.8):
                m.dot(q, y - 2.1, z, "dark", 0.5)
        x = x1
    for q in (-12, 0, 12):                                 # struts behind and before
        m.bar((q, -4.6, 7), (q, -2.0, 20), 0.8, "gunmetal2")
    pts = [(-18 + i * 0.75, 1.7 * math.sin(i * 1.15), 28 + 1.7 * math.cos(i * 1.15)) for i in range(49)]
    for a, b in zip(pts, pts[1:]):                         # coils of wire
        m.bar(a, b, 0.32, "steel2")
    if k == 1:
        m.bar((4, -5, 14), (4, -7, 17), 0.5, "gunmetal")
        m.dot(4, -7, 16, "lamp_amber", 1.2)
    if k == 2:
        m.box(-9, -2.8, 13, -3, -1.6, 19, "dark")          # a firing slit in a patch
        m.box(-9.5, -3, 12.4, -2.5, -1.6, 13, "hazard")
    m.soft = False
    return m


def end():
    m = V.Model(24, 24, 44)
    slab(m, -10, -10, 10, 10, 31, 5, 0.1, 3)
    m.block(-7.6, -7.6, 29, 7.6, 7.6, 33, "olive2", 2, top="steel2")
    for s in (-1, 1):
        m.block(-5.5, s * 7.2 - 0.8, 8, 5.5, s * 7.2 + 0.8, 24, "rusty", 1)
    for i in range(6):
        m.box(-8 + i * 2.8, -9.6, 4, -6.6 + i * 2.8, -7, 6.5, "hazard" if i % 2 else "hazard_k", only_solid=True)
    m.bar((0, 0, 33), (0, 0, 41), 0.8, "gunmetal")
    m.dot(0, 0, 42, "lamp_red", 1.2)
    m.bar((0, -7, 30), (0, -10.5, 31), 0.7, "gunmetal")
    m.dot(0, -10.5, 29.8, "lamp_amber", 1.4)
    rust(m, np.ones(m.g.shape, bool), 8, 0.76)
    return m


def breach():
    m = V.Model(40, 22, 20)
    rnd = random.Random(4)
    for i in range(46):
        x, y = rnd.gauss(0, 8), rnd.gauss(0, 4)
        h = max(0, 11 - abs(x) * 0.6 - abs(y) * 0.8)
        m.dot(np.clip(x, -17, 17), np.clip(y, -8, 8), rnd.uniform(0.5, h + 1), rnd.choice(("rock1", "rock2", "rock4", "ter_conc", "ter_conc2")), rnd.uniform(1.6, 3.4))
    for i in range(5):
        x = rnd.uniform(-13, 11)
        m.bar((x, rnd.uniform(-4, 4), 5), (x + rnd.uniform(-4, 4), rnd.uniform(-4, 4), rnd.uniform(12, 18)), 0.45, "rusty")
    m.bar((-15, 2, 3), (5, -5, 10), 1.3, "olive2")
    return m


def tower():
    m = V.Model(40, 40, 62)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.bar((sx * 14, sy * 13, 0), (sx * 9, sy * 8, 32), 1.4, "gunmetal")
            m.dot(sx * 14, sy * 13, 0.6, "ter_conc", 3)
    for z0, z1 in ((4, 17), (17, 31)):
        a, b = 13.4 - z0 * 0.15, 13.4 - z1 * 0.15
        for s in (-1, 1):
            m.bar((-a, s * a * 0.93, z0), (b, s * b * 0.93, z1), 0.7, "steel2")
            m.bar((s * a, -a * 0.93, z0), (s * b, b * 0.93, z1), 0.7, "steel2")
    m.block(-13, -12, 32, 13, 12, 34, "bark", 3, top="wood_warm2")
    X, Y, Z = m._grid()
    d = np.hypot(X / 13, Y / 12)
    for i in range(16):                                    # sheet round the platform, no two alike
        a = i * math.tau / 16
        on = (np.abs(np.mod(np.arctan2(Y, X) - a + math.pi, math.tau) - math.pi) < math.pi / 16.5) & (d > 0.9) & (d < 1.0) & (Z > 34)
        m.fill(on & (Z < 41 + (i * 7 % 5) * 0.6), PLATE[i * 5 % 6])
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.bar((sx * 8.5, sy * 8, 34), (sx * 8.5, sy * 8, 52), 0.8, "gunmetal2")
    r = np.hypot(X / 14.5, Y / 13.5)
    m.fill((r < 1) & (Z > 57 - r * 6.5) & (Z < 58.4 - r * 6.5), "rusty")
    m.fill((r < 1) & (np.mod(np.arctan2(Y, X), math.pi / 7) < 0.12) & (Z > 57.4 - r * 6.5) & (Z < 59 - r * 6.5), "gunmetal")
    for z in np.arange(1, 33, 2.4):
        m.bar((-2.4, -13.2 + z * 0.13, z), (2.4, -13.2 + z * 0.13, z), 0.5, "steel2")
    rust(m, Z < 40, 3, 0.7)
    m.soft = False
    return m


def shield():
    """Coils round a glowing core, under a ribbed cage."""
    m = V.Model(66, 50, 52)
    slab(m, -30, -22, 30, 22, 7, 12, 0.1, 9)
    X, Y, Z = m._grid()
    d = np.hypot(X, Y)
    m.fill((d < 14) & (Z > 6) & (Z < 11), "olive2")
    m.fill((d < 7 + 1.2 * np.sin(Z * 0.9)) & (Z > 10) & (Z < 41), "gunmetal")
    m.fill((d < 5.4) & (Z > 12) & (Z < 39), "cyan")
    for i, z in enumerate((13, 18.5, 24, 29.5, 35)):       # copper coils, tapering
        r = 11.5 - i * 0.9
        m.fill((np.hypot(d - r, Z - z) < 1.8), "copper")
        m.fill((np.hypot(d - r, Z - z) < 1.8) & (np.mod(np.arctan2(Y, X), math.pi / 10) < 0.09), "tn_cop2")
    for i in range(6):
        a = i * math.tau / 6 + 0.3
        c, s = math.cos(a), math.sin(a)
        m.bar((c * 18, s * 15, 6), (c * 16, s * 13, 28), 1.4, "olive2")
        m.bar((c * 16, s * 13, 28), (c * 3, s * 3, 43), 1.2, "olive2")
    m.fill((d < 4.5) & (Z > 41) & (Z < 45), "steel2")
    m.dot(0, 0, 47, "cyan", 2.4)
    for s in (-1, 1):                                      # transformers either side, cables to the core
        m.block(s * 23 - 5, -9, 6, s * 23 + 5, 7, 20, "steel2", 2, top="gunmetal")
        for q in np.arange(-6, 6, 2.0):
            m.box(s * 23 - 5.6, q, 8, s * 23 + 5.6, q + 0.8, 17, "radiator")
        for q in (-5, 0, 5):
            m.bar((s * 23, q, 20), (s * 23, q, 23), 1, "ivory2")
            m.sag((s * 23, q, 23), (s * 9, q * 0.6, 30), 3, 0.5, "dark")
    m.block(-6, -21, 6, 6, -17, 15, "olive", 1, top="hazard")          # the switch box you work at
    m.box(-4, -21.6, 9, 4, -20.8, 13, "teal_glow")
    m.dot(4.6, -21.4, 7.6, "lamp_red", 0.8)
    rust(m, (Z > 7) & (Z < 24), 6, 0.74)
    return m


def guns():
    """A squat block with a hoist, shells on a rack, a dish that aims them."""
    m = V.Model(70, 50, 46)
    slab(m, -32, -18, 32, 21, 21, 44, 0.12, 6)
    X, Y, Z = m._grid()
    m.block(-24, -12, 20, 10, 15, 25, "olive2", 4, top="olive")
    for q in np.arange(-20, 8, 4.0):
        m.box(q, -10, 24.6, q + 1.4, 13, 25.6, "gunmetal")
    S.door(m, -8, -16.4, 11, 14, "rusty")
    d = np.hypot(X - 20, Y - 3)                            # the aiming dish on its drum
    m.fill((d < 8) & (Z > 20) & (Z < 27), "gunmetal")
    r = np.hypot(X - 20, Z - 35)
    m.fill((np.abs(Y + 1 + (r / 9) ** 2 * -4) < 0.8) & (r < 9), "steel2")
    m.bar((20, 4, 26), (20, 0, 35), 1.5, "olive2")
    m.bar((20, 0, 35), (20, -8, 35), 0.6, "gunmetal")
    m.dot(20, -8.6, 35, "lamp_red", 1.1)
    for i in range(6):                                     # shells waiting on a rack
        x = 9 + i * 3.6
        m.bar((x, -20, 1), (x, -20, 9), 1.4, "brass")
        m.bar((x, -20, 9), (x, -20, 12), 1.4, "red_dark", 0.4)
    m.box(6, -22, 5, 30, -21.2, 6, "gunmetal2")
    m.box(-28, -18.4, 10, -18, -16, 15, 0)
    m.box(-28, -16.8, 10, -18, -15.6, 15, "neon_red2")
    rust(m, Z < 24, 16, 0.76)
    return m


def radio():
    m = V.Model(52, 44, 78)
    slab(m, -20, -14, 20, 16, 13, 71, 0.08, 6)
    X, Y, Z = m._grid()
    S.door(m, 9, -12.4, 8, 10, "olive")
    m.block(-14, -13.8, 3, -1, -11, 10.5, "gunmetal", 1)
    for i in range(3):
        m.box(-13 + i * 4, -14.2, 5, -10.2 + i * 4, -13.4, 9, ("teal_glow", "neon_amber2", "teal_glow")[i])
    rnd = random.Random(2)
    for z0 in range(12, 66, 9):                             # the mast, three legs laced together
        a, b = 6.4 - z0 * 0.07, 6.4 - (z0 + 9) * 0.07
        for i in range(3):
            t, u = i * math.tau / 3 + 0.5, (i + 1) * math.tau / 3 + 0.5
            m.bar((a * math.cos(t), 2 + a * math.sin(t), z0), (b * math.cos(t), 2 + b * math.sin(t), z0 + 9), 0.8, "rusty" if z0 % 2 else "red_dark")
            m.bar((a * math.cos(t), 2 + a * math.sin(t), z0), (b * math.cos(u), 2 + b * math.sin(u), z0 + 9), 0.45, "steel2")
    for z, w in ((44, 13), (54, 10), (62, 7)):
        m.bar((-w, 2, z), (w, 2, z), 0.6, "steel2")
        for q in np.linspace(-w, w, 6):
            m.bar((q, -1, z), (q, 5, z), 0.35, "steel2")
    m.dot(0, 2, 74, "lamp_red", 1.6)
    r = np.hypot(X + 8, Z - 30)
    m.fill((np.abs(Y + 5 - (r / 7) ** 2 * 3) < 0.7) & (r < 7), "ivory2")
    m.bar((-8, 0, 30), (0, 2, 30), 0.8, "gunmetal")
    for s in (-1, 1):
        m.sag((0, 2, 52), (s * 22, 8 * s, 1), 2, 0.3, "dark")
    m.soft = False
    return m


def command():
    """The command post: a low dome on a stepped block, slit windows, a balcony."""
    m = V.Model(100, 66, 40)
    slab(m, -49, -25, 49, 30, 15, 90, 0.1, 12)
    X, Y, Z = m._grid()
    q = ((X + 6) / 34) ** 2 + ((Y - 4) / 23) ** 2 + (np.maximum(0, Z - 12) / 24) ** 2
    S.patch(m, (q < 1) & (Z > 11), ("olive2", "olive", "steel2"), 9, 10.0, (0.4, 0.72))
    a = np.arctan2(Y - 4, X + 6)
    m.fill((q < 1.02) & (q > 0.93) & (Z > 12) & (np.abs(np.mod(a, math.pi / 7)) < 0.035), "gunmetal2")
    band = (Z > 19) & (Z < 23)                             # a long slit window looks over the yard
    m.fill((q < 1.02) & (q > 0.9) & band & (Y < 0), "window")
    m.fill((q < 1.06) & (q > 0.88) & ((np.abs(Z - 18.4) < 0.7) | (np.abs(Z - 23.6) < 0.7)) & (Y < 2), "gunmetal")
    S.door(m, -6, -23.4, 15, 14, "olive")
    m.box(-13, -24.4, 5, 1, -22.6, 7, "hazard")
    for s in (-1, 1):
        m.bar((-6 + s * 11, -25, 0), (-6 + s * 11, -24, 17), 1.4, "gunmetal")
        m.dot(-6 + s * 11, -26, 16, "lamp_amber", 1.6)
    m.block(24, -15, 14, 45, 16, 24, "ter_conc2", 4, top="ter_conc")
    m.block(28, -8, 23, 41, 9, 31, "steel2", 2, top="gunmetal")
    m.box(29, -8.8, 25, 40, -7.6, 29, "window")
    for z, x in ((35, 31), (38, 36)):
        V.antenna(m, x, 2, 30, z)
    m.bar((44, 10, 23), (44, 10, 38), 0.7, "gunmetal")      # their flag, faded
    wave = np.sin(X * 0.5) * 0.7
    m.fill((X > 38) & (X < 44) & (np.abs(Y - 10 - wave) < 0.5) & (Z > 31) & (Z < 37), "red_dark")
    for i in range(7):
        m.dot(-44 + i * 2.7, -27 + (i % 2) * 2.4, 1.6, "fabric_oat2", 2.3)
        m.dot(-43 + i * 2.7, -26, 4.4, "fabric_oat2" if i % 3 else "ochre2", 2.0)
    V.greebles(m, (np.abs(X[:, :, 0] - 34) < 9) & (np.abs(Y[:, :, 0]) < 12), 24, 6)
    rust(m, Z < 16, 26, 0.78, "ter_moss")
    return m


def barracks():
    m = V.Model(78, 40, 26)
    S.shell(m, -36, 36, 2, 16, 20, ("steel2", "olive2", "steel2", "rusty", "olive"), 13, 9.0)
    for x in (-37.0, 36.0):
        X, Y, Z = m._grid()
        m.fill((np.abs(X - x) < 1.0) & (np.abs((Y - 2) / 15) ** 2.3 + (Z / 19) ** 2.3 < 1), "ter_conc2")
    m.block(-8, -19, 0, 8, -8, 16, "ter_conc", 2, top="ter_conc2")
    S.door(m, 0, -17.4, 8, 12, "olive")
    for x in (-26, -16, 17, 27):
        m.block(x - 3.4, -15.5, 7, x + 3.4, -9, 12.5, "gunmetal", 1)
        m.box(x - 2.6, -16, 8, x + 2.6, -15, 11.6, "window")
    m.bar((22, 6, 18), (22, 6, 25), 1.2, "rusty")
    m.sag((-34, -15, 13), (-8, -18, 14), 3, 0.35, "bark2")
    return m


def stores():
    m = V.Model(62, 40, 30)
    slab(m, -28, -14, 28, 17, 17, 61, 0.03, 3)
    m.block(-29.5, -15.5, 16, 29.5, 18, 19, "rusty", 2, top="steel2")
    for x in np.arange(-27, 28, 3.0):
        m.box(x, -15, 18.6, x + 1, 17.6, 19.8, "gunmetal")
    for x in (-15, 13):
        m.box(x - 9, -14.8, 0, x + 9, -11, 14, 0)
        m.box(x - 9, -11.6, 0, x + 9, -10.6, 14, "olive2")
        for z in range(1, 14, 2):
            m.box(x - 9, -12, z, x + 9, -11.2, z + 0.7, "gunmetal")
    m.box(4, -15.4, 0, 22, -10.4, 6, 0)                     # one shutter left half up
    m.box(4, -11, 0, 22, -10, 6, "dark")
    for i, c in enumerate(("fabric_oat2", "ochre2", "olive")):
        m.block(-4 + i * 1.4, -18 + i, i * 4, 3, -13, 4 + i * 4, c, 0.6)
    rust(m, np.ones(m.g.shape, bool), 33, 0.74)
    return m


def cells(open_=False):
    m = V.Model(64, 38, 38)                                         # tall enough to stand in: people do
    slab(m, -29, -10, 29, 16, 32, 81, 0.02, 3)
    m.block(-30, -13, 31, 30, 17, 34, "steel2", 2, top="gunmetal")
    for c in (-19, 0, 19):
        m.box(c - 7.5, -13, 1, c + 7.5, 6, 29, 0)
        m.box(c - 7.5, 5.4, 1, c + 7.5, 6.4, 29, "ter_conc2")
        m.block(c - 6, 0, 1, c + 5, 5, 4, "bark", 0.6, top="fabric_oat2")
        swung = open_
        for i in range(5):
            x = c - 7 + i * 3.5
            if swung and 1 <= i <= 3:
                m.bar((c - 3, -10 - i * 2.4, 1), (c - 3, -10 - i * 2.4, 28.5), 0.55, "steel2")
            else:
                m.bar((x, -10, 1), (x, -10, 29), 0.55, "steel2")
        for z in (4, 24):
            m.box(c - 7.5, -10.4, z, c - (3 if swung else -7.5), -9.6, z + 0.8, "gunmetal")
        m.dot(c + 8.8, -11, 12, "lamp_green" if open_ else "lamp_red", 1.0)
    rust(m, np.ones(m.g.shape, bool), 83, 0.76)
    return m


def deadgun():
    """A heavy emplacement, shot off its ring, lying on its side."""
    m = V.Model(62, 34, 24)
    X, Y, Z = m._grid()
    u, w = (X + 12) * 0.94 - (Z - 7) * 0.34, (X + 12) * 0.34 + (Z - 7) * 0.94
    q = (u / 13) ** 2 + (Y / 12) ** 2
    m.fill((q < 1) & (w > -5) & (w < 6), "olive2")
    m.fill((q < 1.12) & (w > -8) & (w < -4), "gunmetal2")
    m.fill((q < 0.75) & (w > 5) & (w < 8), "steel2")
    for s in (-1, 1):
        m.bar((-4, s * 4.4, 8), (27, s * 5.2 - 1, 2.6 + (s > 0) * 2), 1.9, "gunmetal")
        m.bar((21, s * 5.1 - 1, 3.6 + (s > 0) * 2), (28, s * 5.3 - 1, 2.6 + (s > 0) * 2), 2.5, "steel2")
    m.box(-22, -9, 4, -19, 9, 12, "hazard_k", only_solid=True)
    n = V.noise3(m.g.shape, 6, 7)
    m.fill((m.g > 0) & (n > 0.64), "soot")
    rust(m, n < 0.4, 9, 0.6, "rusty")
    rnd = random.Random(1)
    for i in range(12):
        m.dot(rnd.uniform(-26, 6), rnd.choice((-1, 1)) * rnd.uniform(9, 14), rnd.uniform(0.4, 1.6), rnd.choice(("gunmetal", "soot", "rock4")), rnd.uniform(0.8, 1.8))
    m.soft = False
    return m


def rubble(k):
    m = V.Model(66, 34, 30)
    rnd = random.Random(50)
    X, Y, _Z = m._grid()
    n = (130, 78, 40)[k]
    top = (22, 13, 5)[k]
    for i in range(n):
        x, y = rnd.uniform(-29, 29), rnd.uniform(-12, 12)
        if k == 2 and abs(x) < 17:
            x = math.copysign(rnd.uniform(18, 29), x)
        h = max(1.0, top * (1 - (abs(y) / 15) ** 2) * rnd.uniform(0.3, 1))
        m.dot(x, y, h * rnd.uniform(0.2, 1), rnd.choice(("rock1", "rock2", "rock4", "ter_soil", "rock2", "ter_gravel")), rnd.uniform(1.8, 4.6) * (1 if k < 2 else 0.7))
    if k < 2:
        m.bar((-24, -9, 3), (16, 6, top * 0.85), 1.7, "bark")
        m.bar((22, -8, 2), (4, 5, top * 0.7), 1.5, "wood_warm2")
        for i in range(7):
            m.dot(rnd.uniform(-20, 20), rnd.uniform(-11, -4), rnd.uniform(2, top * 0.5), "ore_grey", 1.5)
    return m


def frame():
    """Two props and a lintel over the old cutting."""
    m = V.Model(84, 16, 47)
    for s in (-1, 1):
        m.bar((s * 38, 0, 0), (s * 35, 0, 37), 2.6, "bark")
        m.bar((s * 38, 0, 24), (s * 22, 0, 39), 1.5, "bark2")
        m.dot(s * 38, 0, 1, "rock2", 4)
        m.dot(s * 39, -2, 2, "rock4", 3)
    m.bar((-41, 0, 40), (41, 0.6, 41), 2.9, "wood_warm2")
    m.bar((-39, 3.4, 43.6), (39, 2.0, 43), 1.8, "bark")
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (V.noise3(m.g.shape, 4, 3) > 0.7), "bark2")
    m.bar((-12, -3, 39), (-12, -3, 32), 0.3, "dark")
    m.dot(-12, -3, 30, "lamp_amber", 1.8)
    m.fill((np.hypot(X + 12, Y + 3) < 2.6) & (Z > 31.6) & (Z < 32.6), "rusty")
    m.sag((-34, -2, 38), (34, -2, 39), 4, 0.35, "dark")
    m.soft = False
    return m


def mouth():
    m = V.Model(84, 34, 46)
    rnd = random.Random(9)
    for s in (-1, 1):
        for i in range(34):
            x = s * rnd.uniform(31, 39)
            m.dot(x, rnd.uniform(-9, 10), rnd.uniform(1, 32 - abs(abs(x) - 35)), rnd.choice(("rock1", "rock2", "rock1", "rock4")), rnd.uniform(3, 6))
        m.bar((s * 30, -10, 0), (s * 27, -8, 37), 2.6, "bark")
        m.bar((s * 29, -10, 23), (s * 14, -10, 38), 1.8, "bark2")
    m.bar((-39, -8, 39), (39, -8, 38), 2.9, "wood_warm2")
    for x in np.arange(-36, 37, 5.0):                       # planks of the roof over the first yards
        m.bar((x, -9, 42.6), (x + rnd.uniform(-1.5, 1.5), 13, 41 + rnd.uniform(-1, 1)), 1.8, rnd.choice(("bark", "wood_warm2", "bark2")))
    m.block(-13, -13.2, 34, 13, -11.4, 43, "wood_warm", 1)
    for i, w in enumerate((9, 6)):
        m.box(-w, -13.8, 39.6 - i * 3, w, -13, 40.8 - i * 3, "bark2")
    m.bar((20, -12, 38), (20, -12, 31), 0.3, "dark")
    m.dot(20, -12, 29, "lamp_amber", 2)
    m.soft = False
    return m


def cart():
    m = V.Model(34, 22, 18)
    for y in (-6, 6):
        m.bar((-16, y, 0.8), (16, y, 0.8), 0.6, "rusty")
        for x in (-7, 7):
            m.bar((x, y - 1, 3), (x, y + 1, 3), 2.4, "gunmetal")
    m.block(-11, -7, 4, 11, 7, 13, "rusty", 2)
    m.block(-9.6, -5.6, 7, 9.6, 5.6, 14, "empty", 2)
    m.block(-9.6, -5.6, 7, 9.6, 5.6, 10, "ore_grey", 2)
    rnd = random.Random(3)
    for i in range(20):
        m.dot(rnd.uniform(-8, 8), rnd.uniform(-4, 4), rnd.uniform(10, 13), rnd.choice(("ore_grey", "rock2", "copper")), rnd.uniform(1, 2.2))
    return m


def tanks():
    m = V.Model(56, 36, 32)
    X, Y, Z = m._grid()
    for i, (x, y, r, h, c) in enumerate(((-15, 3, 10, 24, "ochre2"), (6, 5, 8, 19, "rusty"), (20, -2, 6, 15, "ochre2"))):
        d = np.hypot(X - x, Y - y)
        cap = np.sqrt(np.maximum(0, 1 - (d / r) ** 2)) * 4
        m.fill((d < r) & (Z < h + cap), c)
        m.fill((d < r + 0.5) & (d > r - 1) & (np.mod(Z, 8) < 0.8) & (Z < h), "gunmetal")
        m.box(x - 4, y - r - 0.6, h * 0.45, x + 4, y - r + 2, h * 0.45 + 5, "hazard", only_solid=True)
        m.bar((x, y, h + 3), (x, y, h + 5.5), 1, "gunmetal")
    m.bar((-6, -7, 3), (22, -9, 3), 1, "pipe")
    m.bar((-15, -7, 3), (-6, -7, 3), 1, "pipe")
    m.dot(4, -8, 5, "red", 1.6)
    rust(m, np.ones(m.g.shape, bool), 14, 0.68)
    return m


def desk():
    """Where they keep the plans."""
    m = V.Model(34, 20, 22)
    m.block(-14, -6, 0, 14, 6, 9, "olive", 1.5, top="steel2")
    m.box(-10, -5, 9, 5, 4, 9.6, "ivory")
    m.box(-9, -4, 9.6, 4, 3, 10, "blue2")
    m.bar((-7, -2, 10), (0, 2, 10), 0.35, "white")
    m.bar((-5, 2, 10), (2, -3, 10), 0.35, "white")
    m.block(7, 0, 9, 13, 5, 16, "gunmetal", 0.8)
    m.box(7.8, -0.6, 10.5, 12.2, 0.6, 15, "teal_glow")
    m.bar((-12, 4, 9), (-12, 3, 17), 0.5, "brass")
    m.dot(-10, 1.6, 17, "lamp_amber", 1.6)
    return m


MODELS = {"vx_fo_end": end, "vx_fo_breach": breach, "vx_fo_tower": tower, "vx_fo_shield": shield, "vx_fo_guns": guns, "vx_fo_radio": radio,
          "vx_fo_command": command, "vx_fo_barracks": barracks, "vx_fo_stores": stores, "vx_fo_cells": cells, "vx_fo_cells_open": lambda: cells(True),
          "vx_fo_deadgun": deadgun, "vx_fo_frame": frame, "vx_fo_mouth": mouth, "vx_fo_cart": cart, "vx_fo_tanks": tanks, "vx_fo_desk": desk}
for _k in range(3):
    MODELS["vx_fo_wall_%d" % _k] = lambda k=_k: wall(k)
    MODELS["vx_fo_rubble_%d" % _k] = lambda k=_k: rubble(k)
for _n, _f in (("shield", shield), ("guns", guns), ("radio", radio), ("command", command)):
    MODELS["vx_fo_%s_dead" % _n] = lambda f=_f, s=len(_n): S.burn(f(), 40 + s)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith(w) for w in want):
            MODELS[n]().export(n, blend=False, preview=False)
            print("built", n, flush=True)


if __name__ == "__main__":
    main()
