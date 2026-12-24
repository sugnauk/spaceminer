"""One landmark per planet outpost (`vx_om_*`), made for the ground it stands on.

    python3 outpost_marks.py [name ...]     then import in Godot

Each is drawn once and stands in one outpost only (`godot/src/planets/towns/`).
Those that turn are drawn frame by frame (`_0`, `_1`, `_2`), one step apart,
so that the last frame runs into the first. y is north, so -y faces you.
"""
import math
import random
import sys

import numpy as np

from finer import V, noise3
from flora import prism
from settlement import door, pane, patch, shell

Model = V.Model


def ring(m, c, r0, r1, y0, y1, mat):
    """A wheel's rim: an upright ring that faces south."""
    X, Y, Z = m._grid()
    d = np.hypot(X - c[0], Z - c[1])
    return m.fill((d >= r0) & (d <= r1) & (Y >= y0) & (Y <= y1), mat)


def lattice(m, x, y, w0, w1, z0, z1, mat="steel2", n=4, r=0.7):
    """A square tower of bars, drawing in as it goes up."""
    def at(sx, sy, k):
        w = w0 + (w1 - w0) * k
        return (x + sx * w, y + sy * w, z0 + (z1 - z0) * k)
    cs = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for a in cs:
        m.bar(at(*a, 0), at(*a, 1), r + 0.3, mat)
    for i in range(n):
        for j in range(4):
            a, b = cs[j], cs[(j + 1) % 4]
            m.bar(at(*a, i / n), at(*b, (i + 1) / n), r * 0.7, mat)
            m.bar(at(*a, (i + 1) / n), at(*b, (i + 1) / n), r * 0.7, mat)


# ------------------------------------------------------------ Fort Vulcan


def lavawheel(step=0):
    """A wheel the lava river turns (its smithy is a model of its own)."""
    m = Model(62, 30, 54)
    c = (0.0, 25.0)
    for y in (-9.0, 9.0):                                     # iron trestles before and behind
        for s in (-1, 1):
            m.bar((c[0] + s * 17, y, 0), (c[0], y, c[1]), 1.8, "opt_iron2")
            m.block(c[0] + s * 17 - 4, y - 4, 0, c[0] + s * 17 + 4, y + 4, 4, "rock3", 1)
        m.bar((c[0] - 10, y, 11), (c[0] + 10, y, 11), 1.1, "opt_iron")
    a0 = step * math.tau / 36
    ring(m, c, 17.5, 21.0, -5.5, -3.5, "opt_iron")
    ring(m, c, 17.5, 21.0, 3.5, 5.5, "opt_iron")
    ring(m, c, 20.0, 21.0, -5.5, 5.5, "opt_iron2")
    ring(m, c, 9.0, 10.2, -5.0, 5.0, "rusty")
    for i in range(12):
        a = a0 + i * math.tau / 12
        d = (math.cos(a), math.sin(a))
        for y in (-4.5, 4.5):
            m.bar((c[0], y, c[1]), (c[0] + d[0] * 19, y, c[1] + d[1] * 19), 0.8, "opt_iron2")
        b = (c[0] + d[0] * 22.5, 0, c[1] + d[1] * 22.5)
        m.box(b[0] - 2.4, -5.0, b[2] - 2.4, b[0] + 2.4, 5.0, b[2] + 2.4, "opt_iron2")
        if d[0] > -0.35:                                      # full on the way up
            m.box(b[0] - 1.6, -4.2, b[2] - 0.4, b[0] + 1.6, 4.2, b[2] + 2.4, "furnace")
            m.box(b[0] - 1.6, -5.4, b[2] - 0.8, b[0] + 1.6, -5.0, b[2] + 0.8, "molten")
    m.cylinder((c[0], 0, c[1]), 3.4, 24, "y", "brass")
    m.cylinder((c[0], 0, c[1]), 1.6, 26, "y", "dark")
    m.bar((c[0] - 19, -8, 1), (c[0] + 19, -8, 1), 1.0, "ember")
    return m


def smithy(_s=0):
    """Basalt walls, an iron roof, the hearth open to the south, and the shaft from the wheel."""
    m = Model(68, 44, 52)
    m.block(-14, -13, 0, 24, 16, 19, "ter_basalt", 1)
    X, Y, Z = m._grid()
    body = (m.g > 0) & (X > -14) & (Z < 19) & (Y > -13.1) & (np.mod(Z, 5) < 0.6)
    m.fill(body, "rock2", only_solid=True)
    shell(m, -16, 26, 1.5, 16, 11, ("opt_iron", "opt_iron2", "rusty"), 5, 8.0, 19)
    m.sink(-9, 3, 0, 12, -13, 5, "ember")
    m.box(-7.5, -9, 0, 1.5, -8, 6, "furnace")
    m.box(-5.5, -9.5, 0, -0.5, -8.4, 3.5, "molten")
    door(m, 15, -13, 8, 13, "opt_iron")
    pane(m, 7.5, -13, 7)
    m.block(17, 6, 22, 23.5, 12.5, 49, "rock2", 1)            # the stack
    m.block(16, 5, 47, 24.5, 13.5, 50, "rock3", 0.5)
    m.box(18.5, 7.5, 49, 22, 11, 50.4, "ember")
    m.cylinder((-20, 0, 15), 1.8, 26, "x", "steel2")            # the drive shaft
    m.cylinder((-25, 0, 15), 6, 2.4, "x", "brass")
    return m


# ---------------------------------------------------------- Camp Hoarfrost


def gantry(_s=0):
    """The frame of the ice saw, and the blocks it has cut."""
    m = Model(84, 40, 48)
    for x in (-29, 29):
        lattice(m, x, 0, 9, 4, 3, 38, "opt_yellow2", 4, 0.9)
        m.block(x - 10, -12, 0, x + 10, 12, 3, "deck2", 1)
    m.block(-38, -4, 37, 38, 4, 43, "opt_yellow", 1)
    for x in range(-36, 36, 8):
        m.box(x, -4.2, 38, x + 3.5, -3.6, 42, "hazard_k")
    rnd = random.Random(4)
    for x, y, z in [(-22, -9, 0), (-12, -11, 0), (-17, -10, 8), (18, -10, 0), (22, 8, 0), (-20, 9, 0), (12, 10, 0)]:
        s = rnd.uniform(4.2, 5.0)
        m.block(x - s, y - s * 0.8, z, x + s, y + s * 0.8, z + 8, "rock_ice", 1)
        m.box(x - s + 1, y - s * 0.8 - 0.1, z + 1.5, x + s - 1.5, y - s * 0.8 + 0.4, z + 3.0, "white")
        m.box(x - s + 1, y - s * 0.6, z + 7.6, x + s - 1, y + s * 0.5, z + 8, "helix_white2")
    for i in range(9):                                        # icicles off the beam
        x = rnd.uniform(-30, 30)
        if abs(x) > 11:
            m.bar((x, -3, 37), (x, -3, 37 - rnd.uniform(3, 7)), 0.9, "rock_ice", 0.3)
    return m


def icesaw(step=0):
    """The saw itself, on its carriage."""
    m = Model(34, 18, 50)
    m.block(-9, -7, 34, 9, 7, 46, "opt_iron", 1)              # the carriage
    m.box(-6, -7.4, 38, 6, -6.6, 43, "window")
    m.dot(0, -7, 47, "lamp_amber", 1.3)
    c = (0.0, 17.0)
    for s in (-1, 1):
        m.bar((s * 5, 3.2, 36), (0, 3.2, c[1]), 1.3, "steel2")
    ring(m, c, 0, 14.5, -1.2, 1.2, "steel")
    ring(m, c, 11.6, 12.4, -1.5, 1.5, "steel2")
    ring(m, c, 0, 5, -2.2, 2.2, "opt_iron2")
    ring(m, c, 0, 2, -3, 3, "brass")
    for i in range(24):
        a = math.tau * (i + step / 3.0) / 24
        x, z = c[0] + math.cos(a) * 15, c[1] + math.sin(a) * 15
        m.box(x - 0.9, -1.2, z - 0.9, x + 0.9, 1.2, z + 0.9, "white")
    for i in range(6):                                        # slots, so you see it turn
        a = math.tau * (i / 6.0 + step / 72.0)
        m.bar((c[0] + math.cos(a) * 6.5, -1.4, c[1] + math.sin(a) * 6.5), (c[0] + math.cos(a) * 10, -1.4, c[1] + math.sin(a) * 10), 0.8, "dark")
    return m


# ----------------------------------------------------------- Tradewind Rest


def lighthouse(_s=0):
    """White and red, on its rock at the end of the causeway."""
    m = Model(64, 48, 61)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 9.0, 3)
    on = ((X / 27) ** 2 + (Y / 20) ** 2 + (Z / 8.0) ** 2) < 0.75 + 0.5 * n
    patch(m, on & (Z < 8), ("rock1", "rock2", "rock4"), 8, 7.0)
    x0 = -8.0
    d = np.hypot(X - x0, Y)
    r = 9.5 - (Z - 5) * 0.085
    t = (d <= r) & (Z >= 3) & (Z < 45)
    m.fill(t, "ivory")
    m.fill(t & (np.floor((Z - 3) / 8.4) % 2 == 1), "war_red")
    m.fill(t & (np.mod(Z - 3, 8.4) < 0.5) & (d > r - 0.6), "white2")
    m.fill((d <= 11) & (Z >= 5) & (Z < 7.5), "rock4")
    for z, q in ((16, -2.0), (26, 2.0), (36, -1.0)):
        pane(m, x0 + q, -(9.5 - (z - 5) * 0.085) + 0.4, z, 3, 5)
    door(m, x0, -9.4, 5, 10, "atlas_green")
    m.fill((d <= 9.5) & (Z >= 45) & (Z < 46.5), "gunmetal")    # the gallery
    m.fill((np.abs(d - 9.0) < 0.5) & (Z >= 49.5) & (Z < 50.2), "gunmetal")
    for i in range(14):
        a = math.tau * i / 14
        m.bar((x0 + math.cos(a) * 9, math.sin(a) * 9, 46), (x0 + math.cos(a) * 9, math.sin(a) * 9, 50), 0.35, "gunmetal")
    m.fill((d <= 5) & (Z >= 46) & (Z < 54), "lamp_amber")
    m.fill((np.abs(d - 5) < 0.6) & (Z >= 46) & (Z < 54) & (np.mod(np.arctan2(Y, X - x0) * 4 / math.pi, 1) < 0.22), "gunmetal")
    m.fill((d <= 6.8 - np.maximum(Z - 54, 0) * 1.05) & (Z >= 54) & (Z < 61), "war_red2")
    m.dot(x0, 0, 60.5, "brass", 0.9)
    m.block(5, -8, 4, 26, 8, 16, "white2", 1)                  # the keeper's house
    for i in range(9):
        m.box(4, -9.5 + i, 16 + i, 27, 9.5 - i, 17 + i, "corv_navy" if i % 2 else "blue2")
    door(m, 12, -8, 5, 10, "war_red")
    m.box(7, -9, 0, 17, -7, 4.4, "rock4")
    pane(m, 20, -8, 8, 6, 5)
    m.block(20, 1, 20, 23.5, 4.5, 28, "rusty", 0.5)
    return m


# ---------------------------------------------------------------- Nyx Rest


def dish(_s=0):
    """The great ear on the crater wall."""
    m = Model(69, 66, 58)
    m.block(-20, -14, 0, 20, 16, 4, "deck2", 2)
    m.block(-13, -8, 4, 13, 12, 14, "white2", 2, )
    for x in (-8, 0, 8):
        pane(m, x, -8, 7, 4, 4)
    X, Y, Z = m._grid()
    ax = np.array((0.0, -math.sin(math.radians(38)), math.cos(math.radians(38))))
    o = np.array((0.0, 3.0, 24.0))
    dx, dy, dz = X - o[0], Y - o[1], Z - o[2]
    w = dy * ax[1] + dz * ax[2]
    u = dy * ax[2] - dz * ax[1]
    rho = np.hypot(dx, u)
    h = rho ** 2 / 78.0
    bowl = (np.abs(w - h) < 1.0) & (rho < 33.6)
    m.fill(bowl, "white")
    a = np.mod(np.arctan2(u, dx) * 12 / math.pi, 1)
    m.fill(bowl & ((a * rho < 1.6) & (rho > 6) | (np.mod(rho, 11.0) < 1.0)), "steel2")
    m.fill(bowl & (rho > 32.6), "opt_iron")
    m.fill(bowl & (w < h - 0.4), "steel2")
    m.fill((np.abs(w - h + 2.4) < 1.4) & (rho < 30) & ((np.mod(np.arctan2(u, dx) * 6 / math.pi, 1) * rho < 1.6) | (np.abs(rho - 18) < 0.8)), "gunmetal")

    def P(dxx, uu, ww):
        return (o[0] + dxx, o[1] + uu * ax[2] + ww * ax[1], o[2] - uu * ax[1] + ww * ax[2])
    tip = P(0, 0, 27)
    for q in (90, 210, 330):
        m.bar(P(31 * math.cos(math.radians(q)), 31 * math.sin(math.radians(q)), 14), tip, 0.8, "opt_yellow2")
    m.bar(P(0, 0, 24), P(0, 0, 29), 3.2, "opt_iron")
    m.dot(*P(0, 0, 30.5), "lamp_red", 1.2)
    for s in (-1, 1):
        m.bar((s * 12, 4, 10), P(s * 12, 0, 0), 2.4, "opt_yellow")
        m.dot(s * 18, -12, 5, "lamp_amber", 1.0)
    return m


# --------------------------------------------------------- Helios Waypoint


def digger(step=0):
    """A bucket wheel digger at the bottom of the mine."""
    m = Model(108, 42, 37)
    for y in (-10, 10):                                       # crawlers
        m.block(-10, y - 5, 0, 32, y + 5, 7, "opt_iron2", 2)
        for x in range(-9, 32, 3):
            m.box(x, y - 5.3, 0.5, x + 1.4, y + 5.3, 7.4, "dark")
        for x in range(-5, 30, 8):
            m.cylinder((x, y - 5, 3.5), 2.4, 1.2, "y", "steel2")
    m.block(-4, -10, 7, 26, 10, 11, "opt_yellow2", 1)
    m.cylinder((11, 0, 12), 11, 3, "z", "opt_iron")
    m.block(-2, -8, 13, 27, 8, 23, "opt_yellow", 1.5)          # the house
    m.box(-2.3, -6, 16, -1.5, 6, 21, "glass")
    m.box(1, -8.3, 16, 11, -7.6, 20.5, "window")
    for x in range(14, 26, 3):
        m.box(x, -8.3, 15, x + 1.4, -7.6, 21, "hazard_k")
    m.block(8, -2, 23, 12, 2, 34, "opt_iron", 0.5)             # mast and stays
    m.dot(10, 0, 35, "lamp_red", 1.0)
    for y in (-5, 5):
        m.bar((-2, y, 17), (-42, y * 0.6, 14), 1.4, "opt_yellow")
        m.bar((-2, y, 22), (-42, y * 0.6, 17), 1.0, "opt_yellow2")
        for i in range(6):
            k0, k1 = i / 6.0, (i + 1) / 6.0
            m.bar((-2 - 40 * k0, y * (1 - 0.4 * k0), 17 - 3 * k0), (-2 - 40 * k1, y * (1 - 0.4 * k1), 22 - 5 * k1), 0.6, "opt_yellow2")
        m.bar((10, y * 0.3, 33), (-34, y * 0.6, 17), 0.5, "steel")
        m.bar((10, y * 0.3, 33), (44, y * 0.8, 21), 0.5, "steel")
        m.bar((26, y, 19), (46, y * 0.8, 19), 1.4, "opt_yellow2")
    m.bar((-2, 0, 21), (-42, 0, 18), 1.6, "ore_grey")          # the belt, loaded
    m.block(40, -8, 13, 50, 8, 24, "opt_iron", 1.5)            # the counterweight
    m.box(41, -8.3, 15, 49, -7.8, 17, "hazard")
    c = (-43.0, 14.0)
    ring(m, c, 8.0, 10.5, -3, 3, "opt_iron")
    ring(m, c, 0, 3.0, -5, 5, "brass")
    for i in range(9):
        a = math.tau * (i + step / 3.0) / 9
        d = (math.cos(a), math.sin(a))
        m.bar((c[0], -2.5, c[1]), (c[0] + d[0] * 9, -2.5, c[1] + d[1] * 9), 0.9, "opt_iron2")
        x, z = c[0] + d[0] * 11.6, c[1] + d[1] * 11.6
        m.box(x - 1.9, -4, max(0, z - 1.9), x + 1.9, 4, z + 1.9, "rusty")
        m.box(x - 1.0, -4.3, max(0, z - 1.0), x + 1.0, -3.8, z + 1.0, "ore_grey")
    return m


# --------------------------------------------------------- Amethyst Outpost


AMETHYST = ("umbra_violet", "liq_violet", "blue2", "heat_blue")


def heartstone(_s=0):
    """The stone's heart: crystals as tall as houses, with a walk round them."""
    m = Model(72, 56, 55)
    rnd = random.Random(11)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 8.0, 6)
    patch(m, ((X / 34) ** 2 + (Y / 22) ** 2 + (Z / 9) ** 2) < 0.65 + 0.5 * n, ("rock3", "rock2", "rock1"), 4)
    main = [(0, 2, 8, 4, 0, 53), (-13, 0, 6.5, -20, -2, 42), (12, -2, 6, 20, -4, 40), (-5, -9, 5, -9, -14, 30), (8, -10, 4.5, 14, -17, 24), (-22, 5, 4.5, -30, 5, 27),
            (23, 4, 4.5, 31, 6, 26), (4, 12, 5, 8, 17, 36), (-20, -9, 3.2, -28, -14, 17), (20, -11, 3.0, 28, -16, 15)]
    for x, y, r, tx, ty, h in main:
        v = np.array((tx - x, ty - y, h - 2.0))
        prism(m, (x, y, 2.0), v, np.linalg.norm(v), r, AMETHYST)
    for i in range(16):                                       # the walk, on posts, lamps along it
        a, b = math.pi * (0.96 + i / 14.0), math.pi * (0.96 + (i + 1) / 14.0)
        p, q = (math.cos(a) * 35, math.sin(a) * 25), (math.cos(b) * 35, math.sin(b) * 25)
        m.bar((*p, 6), (*q, 6), 1.5, "wood_warm2")
        m.bar((*p, 0), (*p, 10), 0.6, "opt_iron2")
        m.bar((*p, 10), (*q, 10), 0.4, "brass")
        if i % 3 == 0:
            m.dot(*p, 11, "lamp_amber", 1.1)
    return m


# ------------------------------------------------------------ Ashfall Rest


def windpump(step=0):
    """Lifts the oasis water into the tank everybody drinks from."""
    m = Model(68, 44, 60)
    lattice(m, -8, 2, 9, 3, 0, 42, "wood_warm2", 5, 0.9)
    c = (-8.0, 44.0)
    ring(m, c, 0, 2.4, -6, 3, "brass")
    ring(m, c, 12.4, 13.2, -5, -4.2, "steel2")
    ring(m, c, 6.4, 7.0, -5, -4.2, "steel2")
    X, Y, Z = m._grid()
    d = np.hypot(X - c[0], Z - c[1])
    a = np.mod(np.arctan2(Z - c[1], X - c[0]) / math.tau * 12 + step / 3.0, 1)
    m.fill((d > 3) & (d < 13.8) & (a < 0.62) & (np.abs(Y + 4.6 - (a - 0.3) * 3) < 0.6), "ivory")
    m.fill((d > 11) & (d < 13.8) & (a < 0.62) & (np.abs(Y + 4.6 - (a - 0.3) * 3) < 0.6), "war_red")
    m.bar((c[0], 3, c[1]), (c[0], 14, c[1] + 2), 0.8, "steel2")
    m.box(c[0] - 0.7, 12, c[1] - 3, c[0] + 0.7, 20, c[1] + 7, "war_red")
    for x in (10, 26):                                        # the tank on its legs
        for y in (-7, 9):
            m.bar((x, y, 0), (x, y, 14), 1.3, "bark2")
    m.box(6, -10, 13, 30, 12, 14.5, "wood_warm2")
    m.cylinder((18, 1, 22), 11, 15, "z", "copper")
    for z in (17, 22, 27):
        m.fill((np.abs(np.hypot(X - 18, Y - 1) - 11) < 0.7) & (np.abs(Z - z) < 0.6), "gunmetal2")
    for i in range(6):
        m.cylinder((18, 1, 30 + i * 0.9), 12 - i * 2, 1, "z", "rusty")
    m.bar((c[0], 2, 18), (8, 2, 24), 0.9, "copper")
    m.bar((18, -10, 16), (18, -14, 12), 0.9, "copper")
    m.block(11, -19, 0, 25, -11, 5, "rock4", 1)                # a trough under the tap
    m.box(12.5, -17.5, 3.6, 23.5, -12.5, 5, "liq_water")
    for i, x in enumerate(range(-34, -18, 4)):                # an awning for the queue
        for y in range(-12, 10):
            m.box(x, y, 17 + math.sin(y * 0.15) * 2, x + 4, y + 1, 18.2 + math.sin(y * 0.15) * 2, "war_red" if i % 2 else "ivory")
    for x, y in ((-33, -11), (-20, -11), (-33, 8), (-20, 8)):
        m.bar((x, y, 0), (x, y, 17), 0.8, "bark2")
    m.box(-31, -2, 0, -22, 3, 5, "wood_warm2")
    m.dot(-29, -11, 14, "lamp_amber", 1.3)
    m.bar((-29, -11, 16), (-29, -11, 18), 0.4, "gunmetal")
    return m


# ----------------------------------------------------------- Fort Oblivion


def treehouse(_s=0):
    """The oldest tree in the forest, and the houses hung round its trunk."""
    m = Model(68, 66, 57)
    X, Y, Z = m._grid()
    rnd = random.Random(21)
    a = np.arctan2(Y, X)
    d = np.hypot(X, Y)
    r = 9 + 9 * np.exp(-Z / 5.0) * (0.75 + 0.35 * np.sin(a * 7 + 1)) + np.sin(a * 9 + Z * 0.12) * 0.7 - Z * 0.05
    on = (d < r) & (Z < 50)
    patch(m, on, ("bark", "bark2", "bark"), 5, 6.0)
    m.fill(on & (np.sin(a * 13 + Z * 0.15) > 0.86) & (d > r - 1), "leaf3")
    for i in range(9):                                        # crown: caps of leaves on boughs
        q = math.tau * i / 9 + rnd.uniform(-0.2, 0.2)
        k = rnd.uniform(16, 21)
        c = (math.cos(q) * k, math.sin(q) * k * 0.8 + 4, rnd.uniform(41, 47))
        m.bar((0, 0, 36), (c[0], c[1], c[2] - 3), 2.6, "bark2", 1.2)
        if math.sin(q) < -0.55:
            continue                                          # open to the south, so you see in
        e = ((X - c[0]) / 13) ** 2 + ((Y - c[1]) / 11) ** 2 + ((Z - c[2]) / 6.5) ** 2 + noise3(m.g.shape, 5.0, 30 + i) * 0.5
        patch(m, (e < 1.1) & (Z > c[2] - 3), ("leaf1", "leaf2", "leaf3"), 60 + i, 4.5)
    e = (X / 17) ** 2 + ((Y - 6) / 14) ** 2 + ((Z - 51) / 7) ** 2 + noise3(m.g.shape, 5.0, 50) * 0.5
    patch(m, (e < 1.1) & (Z > 48), ("leaf1", "leaf2", "leaf3"), 70, 4.5)
    for z, r1, a0, a1 in ((15, 21, -2.9, 0.1), (29, 18, -2.2, 0.9)):       # two decks
        deck = (d < r1) & (d > 7) & (a > a0) & (a < a1) & (Z >= z) & (Z < z + 1.5)
        m.fill(deck, "wood_warm2")
        m.fill(deck & (np.mod(a * r1 / 3, 1) < 0.12), "bark2")
        for i in range(12):
            q = a0 + (a1 - a0) * i / 11.0
            p = (math.cos(q) * (r1 - 0.8), math.sin(q) * (r1 - 0.8))
            m.bar((*p, z + 1), (*p, z + 5.5), 0.4, "bark2")
            m.bar((math.cos(q) * 9, math.sin(q) * 9, z - 6), (*p, z), 0.6, "bark2")
            if i < 11:
                s = a0 + (a1 - a0) * (i + 1) / 11.0
                m.bar((*p, z + 5.3), (math.cos(s) * (r1 - 0.8), math.sin(s) * (r1 - 0.8), z + 5.3), 0.4, "brass")
            if i % 3 == 1:
                m.dot(*p, z + 6.5, "lamp_amber", 1.1)
    for x, y, z in ((-9, -13, 16.5), (3, -11, 30.5), (10, -11, 16.5)):
        m.block(x - 6, y - 4, z, x + 6, y + 5, z + 9, "wood_warm2", 1)
        for i in range(3):
            m.box(x - 7, y - 4.8 + i * 1.8, z + 9 + i, x + 7, y + 5.8 - i * 1.8, z + 10 + i, "ter_moss" if i % 2 else "leaf2")
        m.box(x - 6.2, y - 4.6, z, x - 5.2, y - 3.6, z + 9, "bark2")
        m.box(x + 5.2, y - 4.6, z, x + 6.2, y - 3.6, z + 9, "bark2")
        m.box(x - 4, y - 4.2, z + 3, x - 1, y - 3.6, z + 7, "window")
        m.box(x + 1.2, y - 4.2, z, x + 4.2, y - 3.6, z + 7, "bark2")
    for i in range(14):                                       # the stair up
        k = i / 13.0
        x, y = 30 - 11 * k, -20 + 8 * k
        m.box(x - 1.6, y - 3, 0.6 + 15 * k, x + 1.6, y + 3, 1.8 + 15 * k, "wood_warm2")
        if i % 4 == 0:
            m.bar((x, y - 2.5, 0), (x, y - 2.5, 15 * k + 1), 0.6, "bark2")
    return m


# ------------------------------------------------------------ Oathstone Rest


def oathstone(_s=0):
    """Clan crews swear on it before a long haul: the stone, chained to the ground."""
    m = Model(71, 50, 56)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7.0, 14)
    m.fill((np.hypot(X, Y * 1.5) < 33) & (Z < 2.5), "rock2")
    m.fill((np.hypot(X, Y * 1.5) < 27) & (Z < 5), "rock4")
    lean = X - Z * 0.07
    on = (np.abs(lean) < 14.5 - Z * 0.09 + (n - 0.5) * 3) & (np.abs(Y - 2) < 7 - Z * 0.04 + (n - 0.5) * 2) & (Z >= 4) & (Z < 49.5 - np.abs(lean - 3) * 0.5 + n * 5)
    patch(m, on, ("rock1", "rock2", "rock4"), 15, 8.0)
    face = on & ~np.roll(on, 1, axis=1)
    grow = face | np.roll(face, 1, axis=1)
    q = np.hypot(lean, Z - 32)
    ang = np.mod(np.arctan2(Z - 32, lean) * 8 / math.tau, 1)
    m.fill(grow & (np.abs(q - 9) < 0.8), "lamp_amber")
    m.fill(grow & (q > 3) & (q < 9) & (ang * q < 0.9), "window")
    m.fill(grow & (q < 2.4), "lamp_amber")
    for row in range(3):
        for i in range(5):
            x, z = -7 + i * 3.4, 17 - row * 4.2
            m.fill(grow & (np.abs(lean - x) < 0.5) & (np.abs(Z - z) < 1.3), "window_dim")
            m.fill(grow & (np.abs(lean - x - 0.8) < 1.2) & (np.abs(Z - z - (row + i) % 2) < 0.4), "window_dim")
    for s in (-1, 1):                                         # chains, posts, banners, fire
        for y, z in ((-14, 30), (12, 38)):
            a, b = (s * 12.0, 0.0, z), (s * 32.0, float(y), 5.0)
            for i in range(26):
                k = i / 25.0
                p = [a[j] + (b[j] - a[j]) * k for j in range(3)]
                m.dot(p[0], p[1], p[2] - math.sin(k * math.pi) * 5, "steel2" if i % 2 else "opt_iron2", 1.1)
            m.block(b[0] - 3, b[1] - 3, 0, b[0] + 3, b[1] + 3, 7, "opt_iron", 1)
        m.bar((s * 24, 8, 0), (s * 24, 8, 44), 0.9, "bark2")
        m.bar((s * 24 - 5, 8, 42), (s * 24 + 5, 8, 42), 0.6, "brass")
        for z in range(18, 42):
            m.box(s * 24 - 4.5, 7.2 + math.sin(z * 0.4) * 0.8, z, s * 24 + 4.5, 8 + math.sin(z * 0.4) * 0.8, z + 1, "ochre" if 26 < z < 31 else "banner")
        m.cylinder((s * 17, -16, 5), 3.4, 5, "z", "opt_iron2", 2.2)
        m.dot(s * 17, -16, 8.4, "furnace", 2.4)
        m.dot(s * 17, -16, 10.6, "lamp_amber", 1.3)
    return m


MODELS = {"lavawheel": (lavawheel, 3), "smithy": (smithy, 1), "gantry": (gantry, 1), "icesaw": (icesaw, 3), "lighthouse": (lighthouse, 1), "dish": (dish, 1), "digger": (digger, 3),
          "heartstone": (heartstone, 1), "windpump": (windpump, 3), "treehouse": (treehouse, 1), "oathstone": (oathstone, 1)}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, (fn, frames) in MODELS.items():
        if want and n not in want:
            continue
        for i in range(frames):
            fn(i).export("vx_om_" + n + ("_%d" % i if frames > 1 else ""), blend=False, preview=False)
        print("built", n, flush=True)


if __name__ == "__main__":
    main()
