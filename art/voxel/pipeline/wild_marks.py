"""Landmarks of the wild sites (godot/src/planets/wildsites/): one great thing
each for the camps, ore fields, caves and forts drawn there.

    python3 wild_marks.py [name ...]     then import in Godot

    vx_wm_crawler_<0|1>     a land hauler on tracks, parked: a raiders' home
    vx_wm_stilt_<0|1>       a hut on legs over the water
    vx_wm_wheel             a bucket wheel digger
    vx_wm_headframe         the winding tower over a shaft
    vx_wm_falls_<what>_<0..2>  what runs in this land (FALLS) coming over a cliff
    vx_wm_stack_<0..2>      a stack of layered rock, in the planet's colours
    vx_wm_dish              a listening dish
    vx_wm_silo              a launch shaft with its doors half open
    vx_wm_battery           a two-gun turret in a concrete ring
"""
import math
import random
import sys

import numpy as np

import finer as V
from crashed_ship import soot
from outpost_marks import lattice
from settlement import door, pane, patch
from wild_wrecks import bank, export


def crawler(k):
    m = V.Model(98, 48, 48)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    for y in (-15, 15):                                               # two belts of plates round their rollers
        q = (np.maximum(np.abs(X) - 32, 0) / 8) ** 2 + ((Z - 8) / 8) ** 2
        on = (q < 1) & (np.abs(Y - y) < 5.5)
        m.fill(on, "opt_iron2")
        m.fill(on & (q > 0.72) & (np.mod(X + Z, 4) < 1.4), "opt_iron")
        m.fill(on & (q < 0.55), 0)
        for x in (-32, -16, 0, 16, 32):
            r = np.hypot(X - x, Z - 8)
            m.fill((r < 5.4) & (np.abs(Y - y) < 4.6), "rusty")
            m.fill((r < 2) & (np.abs(Y - y) < 5.2), "opt_iron")
    m.box(-38, -11, 8, 38, 11, 14, "opt_iron")
    if k == 0:                                                        # a hauler with a hut of sheet on her deck
        m.block(-44, -14, 14, 20, 14, 18, "gunmetal", 1)
        m.block(20, -12, 14, 43, 12, 31, "rust2", 1.5)
        m.box(42, -9, 22, 43.6, 9, 28, "window_dim")
        m.box(25, -12.6, 22, 37, -11.6, 28, "window_dim")
        m.block(-40, -11, 18, -4, 12, 33, "ochre2", 0.5)
        for x in np.arange(-39, -4, 3.0):
            m.box(x, -11.5, 18, x + 1, -10.8, 33, "ochre")
        m.block(-42, -13, 33, -2, 14, 35, "rusty", 0.5)
        door(m, -20, -11, 8, 11, "teal2")
        pane(m, -33, -11, 23, 6, 5)
        for i in range(3):
            m.block(0, -11 + i * 8, 18, 15, -4 + i * 8, 24 + i % 2 * 3, ("wood_warm2", "opt_iron", "teal2")[i], 0.5)
        m.bar((24, 9, 31), (24, 9, 44), 1.7, "opt_iron")
        m.dot(24, 9, 45, "soot", 2.2)
        m.sag((-41, -13, 34), (-46, -22, 1), 4, 0.5, "fabric_oat2")
    else:                                                             # a tanker, two drums on her back
        for y in (-7, 7):
            r = np.hypot(Y - y, Z - 23)
            m.fill((r < 8.6) & (np.abs(X + 14) < 29), "steel2")
            m.fill((r < 9.2) & (np.abs(X + 14) < 29) & (np.mod(X, 14) < 2), "rusty")
            m.fill((r < 8.6) & (np.abs(X + 14) < 29) & (np.abs(Z - 23) < 1.4) & (r > 8), "war_red2")
        m.block(20, -13, 14, 40, 13, 27, "war_red2", 1.5)
        m.block(23, -9, 27, 38, 9, 36, "war_red2", 1.5)
        m.box(37.4, -7, 29, 38.8, 7, 34, "window_dim")
        m.box(25, -9.6, 29, 35, -8.6, 34, "window_dim")
        m.box(-40, -2, 32, 14, 2, 33, "opt_yellow2")
        for x in (-38, 12):
            m.bar((x, -2, 33), (x, -2, 38), 0.6, "opt_yellow")
        m.bar((-38, -2, 38), (12, -2, 38), 0.6, "opt_yellow")
        V.antenna(m, 32, 5, 36, 46)
    n = V.noise3(m.g.shape, 8.0, 800 + k)
    m.fill((m.g > 0) & (n > 0.76) & ~np.isin(m.g, V.KEEP), "grime")
    m.fill((m.g > 0) & (n < 0.16) & (Z > 12), "rust_streak")
    bank(m, 805 + k, 3.0, 6.0)
    return m


def stilt(k):
    m = V.Model(66, 50, 50)
    rnd = random.Random(810 + k)
    for x in (-25, -8, 9, 25):
        for y in (-15, 14):
            m.bar((x + rnd.uniform(-1.5, 1.5), y - 1, 0), (x, y, 16), 1.5, "bark")
    for s in (-25, 9):
        m.bar((s, -15, 3), (s + 16, -15, 14), 0.8, "bark2")
    for i, y in enumerate(np.arange(-19, 18, 3.0)):                   # boards of the deck
        m.box(-29 + rnd.uniform(-1, 1.6), y, 15, 29 + rnd.uniform(-1.6, 1), y + 2.7, 16.6, ("wood_warm2", "wood_warm", "bark")[(i + k) % 3])
    X, Y, Z = np.broadcast_arrays(*m._grid())
    if k == 0:
        m.block(-20, -7, 16, 15, 13, 28, "bark2", 0.5)
        for x in np.arange(-19, 15, 3.4):
            m.box(x, -7.6, 16, x + 1, -6.8, 28, "bark")
        for i in range(12):                                           # reed roof in two falls
            z = 38 - i
            m.box(-23, 3 - i * 1.1 - 1, z, 18, 3 + i * 1.1 + 1, z + 1.6, ("fabric_oat2", "ter_path", "fabric_oat2")[i % 3])
        door(m, -4, -7.6, 8, 10, "rust2")
        pane(m, -14, -7.6, 21, 6, 5)
        pane(m, 9, -7.6, 21, 5, 5)
    else:
        m.block(-13, -6, 16, 21, 13, 29, "teal2", 0.5)
        for x in np.arange(-12, 21, 2.6):
            m.box(x, -6.4, 16, x + 1, -5.7, 29, "teal")
        for i in range(10):                                           # one long fall of sheet
            m.box(-17, -11 + i * 2.8, 29 + i * 0.6, 25, -8 + i * 2.8, 30.4 + i * 0.6, "rusty" if i % 4 == 1 else "steel2")
        door(m, 2, -6.4, 8, 10, "ochre2")
        pane(m, 13, -6.4, 20, 6, 5)
        m.block(-26, -4, 16, -17, 6, 25, "opt_iron", 0.5)
        m.bar((-21, 4, 25), (-21, 4, 40), 1.3, "opt_iron2")
    for x in (-28, 28):
        m.bar((x, -18, 16), (x, -18, 23), 0.8, "bark")
    m.sag((-28, -18, 23), (28, -18, 23), 3, 0.5, "fabric_oat2")
    for x in (-14, 14):
        m.dot(x, -18, 19.4, "lamp_amber", 1.2)
    m.box(-1.5, -24, 0, 0, -19, 16, "bark")
    m.box(6, -24, 0, 7.5, -19, 16, "bark")
    for z in range(2, 16, 3):
        m.box(-1, -23 + z * 0.2, z, 7, -22 + z * 0.2, z + 1, "wood_warm")
    return m


def wheel():
    """The boom to the west, the wheel at its end, tail and weights to the east."""
    m = V.Model(196, 62, 92)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    for y in (-19, 19):
        for x0 in (6, 52):
            q = (np.maximum(np.abs(X - x0) - 14, 0) / 6) ** 2 + ((Z - 6) / 6) ** 2
            on = (q < 1) & (np.abs(Y - y) < 6)
            m.fill(on, "opt_iron2")
            m.fill(on & (q > 0.7) & (np.mod(X + Z, 4) < 1.4), "opt_iron")
    m.block(-8, -20, 11, 66, 20, 17, "opt_iron", 1)
    m.col(np.hypot(X[:, :, 0] - 28, Y[:, :, 0]) < 19, 17, 21, "gunmetal2")
    m.block(8, -15, 21, 56, 15, 33, "opt_yellow2", 1)
    m.fill((m.g > 0) & (Y < -14.4) & (Z > 22) & (Z < 32) & (np.mod(X, 9) < 1.2) & (X > 8) & (X < 56), "opt_iron")
    m.block(40, -12, 33, 56, 12, 46, "gunmetal", 1)
    m.fill((m.g > 0) & (Y < -11.4) & (Z > 36) & (Z < 43) & (np.mod(X, 3) < 1.2) & (X > 41) & (X < 55), "dark")
    m.block(10, -16, 33, 24, -4, 45, "ivory2", 1)                       # the driver's cab
    m.box(9.4, -14, 37, 10.6, -6, 43, "window_dim")
    m.box(12, -16.6, 37, 22, -15.6, 43, "window_dim")
    lattice(m, 30, 2, 7, 5, 33, 82, "opt_yellow", 6, 1.0)
    for y in (-6, 6):                                                 # the boom, a lattice too
        m.bar((14, y, 30), (-70, y, 40), 1.4, "opt_yellow")
        m.bar((14, y, 40), (-70, y, 46), 1.2, "opt_yellow2")
        for i in range(9):
            a, b = i / 9, (i + 1) / 9
            m.bar((14 - 84 * a, y, 30 + 10 * a), (14 - 84 * b, y, 40 + 6 * b), 0.8, "opt_yellow2")
    for i in range(10):
        x = 14 - 84 * i / 9
        m.bar((x, -6, 40 + 6 * i / 9), (x, 6, 40 + 6 * i / 9), 0.9, "opt_yellow2")
    m.box(-68, -3, 36, 14, 3, 37.4, "dark")
    for y in (-4, 4):                                                 # what holds it up
        m.bar((30, y, 82), (-60, y, 47), 0.8, "steel2")
        m.bar((30, y, 82), (84, y, 42), 0.8, "steel2")
        m.bar((56, y * 1.5, 30), (88, y * 1.5, 36), 1.4, "opt_yellow")
    m.block(76, -11, 30, 94, 11, 44, "ter_conc2", 1)
    m.fill((m.g > 0) & (X > 76) & (Y < -10.4) & (Z > 36) & (Z < 39), "war_red2")
    r = np.hypot(X + 74, Z - 28)
    m.fill((r < 21) & (r > 17) & (np.abs(Y) < 4), "opt_iron")
    m.fill((r < 4) & (np.abs(Y) < 7), "steel2")
    for i in range(12):
        a = i * math.tau / 12
        c, s = math.cos(a), math.sin(a)
        m.bar((-74, 0, 28), (-74 + 18 * c, 0, 28 + 18 * s), 1.0, "opt_yellow2")
        u, w = (X + 74) * c + (Z - 28) * s, (Z - 28) * c - (X + 74) * s
        on = (u > 19) & (u < 27) & (np.abs(w) < 4) & (np.abs(Y) < 6)
        m.fill(on, "opt_yellow2" if i % 2 else "rusty")
        m.fill(on & (w > 0) & (np.abs(Y) < 4.6) & (u > 21), "ter_scorch")
    for x, y, z in ((30, 2, 84), (-66, 0, 50), (88, 0, 46)):
        m.dot(x, y, z, "lamp_red", 1.2)
    m.dot(-30, -7, 34, "lamp_amber", 1.2)
    n = V.noise3(m.g.shape, 8.0, 820)
    m.fill((m.g > 0) & (n > 0.78) & ~np.isin(m.g, V.KEEP), "rust_streak")
    return m


def headframe():
    m = V.Model(92, 62, 100)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.block(-22, -17, 0, 16, 17, 5, "ter_conc2", 1)
    m.box(-15, -9, 4, 8, 10, 5.4, "dark")
    V_ = [(-16, -11), (-16, 12), (9, -11), (9, 12)]
    for x, y in V_:                                                   # four legs drawn together at the top
        m.bar((x, y, 5), (-3.5 + (x + 3.5) * 0.45, y * 0.45, 78), 1.7, "wood_warm2")
    for i in range(6):
        z0, z1 = 8 + i * 11.6, 8 + (i + 1) * 11.6
        f0, f1 = 1 - 0.55 * z0 / 78, 1 - 0.55 * z1 / 78
        for y in (-11, 12):
            t = 1 if i % 2 else -1
            m.bar((-3.5 - 12.5 * f0 * t, y * f0, z0), (-3.5 + 12.5 * f1 * t, y * f1, z1), 0.9, "bark")
            m.bar((-3.5 - 12.5 * f0, y * f0, z0), (-3.5 + 12.5 * f0, y * f0, z0), 1.0, "wood_warm")
        for x in (-12.5, 12.5):
            m.bar((-3.5 + x * f0, -11 * f0, z0), (-3.5 + x * f0, 12 * f0, z0), 1.0, "wood_warm")
    m.block(-14, -8, 77, 8, 9, 80, "wood_warm2", 0.5)
    for y in (-4, 4):                                                 # the two winding wheels
        r = np.hypot(X + 3, Z - 87)
        m.fill((r < 10) & (r > 7.8) & (np.abs(Y - y) < 1.2), "opt_iron")
        for i in range(4):
            a = i * math.pi / 4
            m.bar((-3 - 8 * math.cos(a), y, 87 - 8 * math.sin(a)), (-3 + 8 * math.cos(a), y, 87 + 8 * math.sin(a)), 0.7, "rusty")
        m.bar((7, y, 87), (37, y, 14), 0.5, "dark")
        m.bar((-13, y, 87), (-6, y, 6), 0.5, "dark")
    for y in (-9, 10):                                                # the long back leg against the pull
        m.bar((4, y * 0.5, 77), (30, y, 5), 1.6, "wood_warm2")
    m.block(26, -13, 0, 45, 14, 17, "rust2", 0.5)                       # the winder's shed
    for x in np.arange(27, 45, 3.0):
        m.box(x, -13.6, 0, x + 1, -12.8, 17, "rust")
    for i in range(8):
        m.box(24, 0.5 - (8 - i) * 2, 17 + i, 46.5, 0.5 + (8 - i) * 2, 18.4 + i, "steel2" if i % 3 else "rusty")
    door(m, 34, -13.6, 8, 11, "opt_yellow2")
    m.block(-40, -11, 0, -24, 8, 9, "opt_iron", 1)                      # a skip of ore
    m.box(-39, -10, 8, -25, 7, 9.6, "ter_scorch")
    rnd = random.Random(830)
    for _ in range(16):
        m.dot(rnd.uniform(-37, -27), rnd.uniform(-8, 5), 9.4, rnd.choice(("rock4", "copper", "rock2")), rnd.uniform(1, 2.2))
    m.dot(-17, -14, 26, "lamp_amber", 1.3)
    m.dot(12, -13, 26, "lamp_amber", 1.3)
    bank(m, 831, 4.0, 7.0)
    return m


FALLS = {"water": ("liq_water", "rock_ice", "white"), "lit": ("liq_lit", "rock_ice", "white"), "lava": ("liq_lava", "ember", "fire_yellow"),
         "acid": ("liq_acid", "ter_tip", "ivory"), "violet": ("liq_violet", "liq_violet", "white2"), "ice": ("liq_ice", "rock_ice", "white")}


def falls(what, f):
    """Its face looks south; its foot is in the pool. Ice hangs still."""
    base, light, foam_ = FALLS[what]
    f = 0 if what == "ice" else f
    m = V.Model(72, 36, 56)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n1 = V.noise3((m.g.shape[0], m.g.shape[1], m.g.shape[2] * 2), 5.0, 840)
    top = 44
    half = 17 + 5 * (1 - Z / top) + 2.4 * np.sin(Z * 0.35 + 1)
    out = 9 - 13 * np.sqrt(np.clip(1 - (Z / top) ** 1.6, 0, 1))         # it leaps out from the lip
    for s in (-1, 1):                                                 # wet rock to both sides
        rk = V.noise3(m.g.shape, 8.0, 842 + s)
        on = (s * X > half - 2) & (s * X < half + 8 + rk * 8 - Z * 0.08) & (Y > out + 1 + rk * 6) & (Y < 16) & (Z < top - 3 + rk * 8)
        patch(m, on, ("rock2", "rock3", "rock1"), 844 + s, 8.0)
    m.fill((np.abs(X) < half) & (Y > out + 3) & (Y < 16) & (Z < top - 1), "rock3")
    sheet = (np.abs(X) < half) & (np.abs(Y - out - 2.6) < 4) & (Z < top) & (Z >= 0)
    lip = (np.abs(X) < half) & (Y > 7) & (Y < 17) & (Z > top - 3) & (Z < top)
    m.fill(sheet | lip, base)
    w, h = m.g.shape[0], m.g.shape[2]
    fall = V.noise3((w, 4, h), 2.6, 847)[:, :1, :1] * 0.7                # threads the length of it
    beat = V.noise3((w, 4, h + 24), 11.0, 846)[:, :1]                     # and what comes down them, frame by frame
    streak = fall + beat[:, :, np.arange(h) % 24 + f * 8] * 0.3
    m.fill(sheet & (streak > 0.52), light)
    m.fill(sheet & (streak > 0.68), foam_)
    foam = np.hypot(X / 25, (Y + 5) / 9)
    fn = V.noise3(m.g.shape, 4.0, 850 + f)
    m.fill((foam < 0.75 + fn * 0.5) & (Z < 1 + 5 * fn * np.clip(1.2 - foam, 0, 1)), foam_)
    m.fill((foam < 1.25) & (fn > 0.6) & (Z < 1.2), light)
    return m


def stack(k):
    """Layers of hard and soft, eaten in under the hard ones."""
    w, d, h = ((60, 44, 84), (78, 46, 58), (48, 40, 70))[k]
    m = V.Model(w, d, h)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = V.noise3(m.g.shape, 14.0, 860 + k) * 0.7 + V.noise3(m.g.shape, 4.0, 870 + k) * 0.3
    bed = np.sin(Z * 0.42 + np.sin(Z * 0.13 + k) * 2 + X * 0.05)       # beds dip a little
    t = Z / h
    if k == 0:
        r = np.hypot(X / (w / 2 - 3), Y / (d / 2 - 3)) / (0.98 - 0.45 * t)
    elif k == 1:                                                      # two heads on one foot
        a = np.hypot((X + 14) / 23, Y / 19) / (1.02 - 0.42 * t)
        b = np.hypot((X - 19) / 17, (Y + 2) / 16) / np.clip(1.05 - 0.85 * t, 0.05, 2)
        r = np.minimum(a, b)
    else:                                                             # a balanced cap
        r = np.hypot(X / 20, Y / 17) / np.where(t < 0.7, 1.02 - 0.8 * t, 0.92 - np.abs(t - 0.82) * 2.6)
    on = r + (n - 0.5) * 0.55 - bed * 0.055 < 0.92
    on &= Z < h - 3 - n * 8
    patch(m, on, ("rock1", "rock2", "rock4"), 880 + k, 13.0, (0.3, 0.72))
    m.fill(on & (bed < -0.55), "rock2")
    m.fill(on & (bed > 0.93), "rock4")
    bank(m, 890 + k, 5.0, 6.0)
    return m


def dish():
    m = V.Model(92, 78, 88)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.block(-19, -13, 0, 19, 17, 15, "ter_conc2", 1.5)
    m.box(-19.4, -13.6, 11, 19.4, 17.4, 13, "war_red2")
    door(m, -9, -13, 9, 11, "opt_iron")
    pane(m, 9, -13, 4, 7, 5)
    m.col(np.hypot(X[:, :, 0], Y[:, :, 0] - 2) < 11, 15, 25, "gunmetal")
    for s in (-1, 1):
        m.bar((s * 12, 3, 22), (s * 13, 3, 44), 2.4, "gunmetal2")
    a = 0.75                                                          # looking up and south
    c, s_ = math.cos(a), math.sin(a)
    u = -(Y - 3) * c + (Z - 45) * s_
    v = (Y - 3) * s_ + (Z - 45) * c
    r = np.hypot(X, v)
    bowl = np.abs(u - r * r / 95 + 3) < 1.3
    m.fill(bowl & (r < 39), "white2")
    m.fill(bowl & (r < 39) & ((np.mod(np.arctan2(v, X), math.pi / 7) < 0.045) | (np.abs(np.mod(r, 13) - 6) < 0.5)), "steel2")
    m.fill(bowl & (r < 39) & (r > 37), "war_red2")
    n = V.noise3(m.g.shape, 8.0, 900)
    m.fill(bowl & (r < 39) & (n > 0.8), "rust_streak")
    hole = np.hypot(X - 23, v - 13) + n * 9 < 11                       # shot through once
    m.fill(bowl & hole, 0)
    m.fill((r < 8) & (u < -2) & (u > -11), "gunmetal")
    for i in range(3):
        t = i * math.tau / 3 + 0.5
        p = np.array((30 * math.cos(t), 30 * math.sin(t)))
        q0 = (p[0], 3 - 7 * c + p[1] * s_, 45 + 7 * s_ + p[1] * c)
        q1 = (0, 3 - 27 * c, 45 + 27 * s_)
        m.bar(q0, q1, 0.8, "steel2")
    m.dot(0, 3 - 27 * c, 45 + 27 * s_, "gunmetal", 3)
    m.dot(0, 3 - 30 * c, 45 + 30 * s_, "lamp_red", 1.2)
    bank(m, 901, 3.5, 6.0)
    return m


def silo():
    m = V.Model(92, 82, 24)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    m.fill((r < 36) & (Z < 5), "ter_conc2")
    m.fill((r < 36) & (Z < 5) & (np.mod(a, math.pi / 6) < 0.035), "gunmetal2")
    m.fill((r < 29) & (r > 25) & (Z < 7), "hazard")
    m.fill((r < 29) & (r > 25) & (Z < 7) & (np.mod(a, math.pi / 8) < math.pi / 16), "hazard_k")
    m.fill((r < 25), 0)
    m.fill((r < 25) & (Z < 1), "dark")
    m.fill((r < 25) & (r > 23) & (Z < 4) & (np.mod(a, math.pi / 5) < 0.2), "lamp_red_dim")
    r2 = np.hypot(X, Y * 1.0)
    m.fill((r2 < 11) & (Z < 9 - r2 * 0.75), "ivory2")                   # the nose of what is still in there
    m.fill((r2 < 4) & (Z < 9 - r2 * 0.75) & (Z > 4), "war_red2")
    for s, off in ((-1, 25), (1, 11)):                                 # two doors on rails, one stuck
        d = np.hypot(X - s * off, Y)
        leaf = (d < 26) & (s * (X - s * off) > 0) & (Z > 5) & (Z < 12) & (s * X < 45)
        m.fill(leaf, "opt_iron")
        m.fill(leaf & (Z > 10.6) & (np.abs(np.mod(d, 9) - 4) < 0.6), "gunmetal2")
        m.fill(leaf & (Z > 10.6) & (np.abs(Y) < 3) & (s * (X - s * off) > 5), "opt_yellow2")
        m.fill(leaf & (s * (X - s * off) < 2.4), "hazard")
    for y in (-30, 30):
        m.box(-44, y - 1.2, 0, 44, y + 1.2, 6, "steel2")
    m.block(-9, 33, 0, 9, 40, 12, "ter_conc", 1)
    m.dot(-7, -35, 6, "lamp_red", 1.2)
    m.dot(7, -35, 6, "lamp_red", 1.2)
    n = V.noise3(m.g.shape, 8.0, 910)
    m.fill((m.g > 0) & (n > 0.75) & ~np.isin(m.g, V.KEEP), "grime")
    bank(m, 911, 3.0, 6.0)
    m.fill((r < 22) & np.isin(m.g, [V.mat_id(c) for c in ("ter_rego1", "ter_rego2", "rock4", "rock2")]), 0)
    m.fill((r < 25) & (Z < 1), "dark")
    return m


def battery():
    m = V.Model(118, 84, 44)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    x0 = X - 16
    r = np.hypot(x0, Y)
    n = V.noise3(m.g.shape, 8.0, 920)
    m.fill((r < 38) & (r > 28 + Z * 0.5) & (Z < 13), "ter_conc2")
    m.fill((r < 38) & (r > 28 + Z * 0.5) & (Z > 11.6) & (Z < 13), "ter_conc")
    m.fill((r > 27) & (r < 38) & (np.abs(Y) < 6) & (x0 > 0), 0)         # the way in
    m.fill((r < 30) & (Z < 2), "ter_conc")
    m.fill((r < 23) & (Z < 7), "gunmetal2")
    m.fill((r < 23) & (r > 21) & (Z < 7) & (np.mod(np.arctan2(Y, x0), 0.4) < 0.2), "steel2")
    body = (np.abs(Y) < 17 - np.clip(-x0 - 4, 0, 30) * 0.28) & (x0 > -23 + Z * 0.35) & (x0 < 20) & (Z > 7) & (Z < 27)
    patch(m, body, ("war_gun2", "war_gun", "war_gun2"), 921, 9.0)
    m.fill(body & (np.abs(np.abs(Y) - 9) < 1.5) & (Z > 25), "war_red2")
    m.fill(body & (np.mod(x0, 11) < 0.7), "gunmetal2")
    m.block(24, -6, 27, 34, 6, 32, "gunmetal", 1)
    m.box(23.4, -4, 28.4, 24.4, 4, 31, "window_dim")
    for y in (-7, 7):
        m.bar((-2, y, 18), (-55, y, 27), 2.7, "gunmetal")
        m.bar((-8, y, 19), (-24, y, 21.8), 3.8, "war_gun")
        m.bar((-49, y, 26), (-56, y, 27.2), 3.6, "steel2")
        m.fill((np.hypot(Y - y, Z - 27) < 1.6) & (X < -54), "dark")
    V.antenna(m, 30, 9, 27, 38)
    m.fill((m.g > 0) & (n > 0.74) & ~np.isin(m.g, V.KEEP), "grime")
    m.fill((m.g > 0) & (n < 0.22) & (Z < 13), "rust_streak")
    bank(m, 922, 4.0, 6.0)
    return m


PARTS = {"crawler": (crawler, 2), "stilt": (stilt, 2), "wheel": (wheel, 0), "headframe": (headframe, 0),
         "stack": (stack, 3), "dish": (dish, 0), "silo": (silo, 0), "battery": (battery, 0)}
PARTS.update({"falls_" + k: (lambda i, w=k: falls(w, i), 3) for k in FALLS})


def todo(want=()):
    for k, (fn, n) in PARTS.items():
        for i in range(max(1, n)):
            if not want or k in want or k.split("_")[0] in want:
                yield "vx_wm_" + k + ("_%d" % i if n else ""), (lambda f=fn, j=i, a=n: f(j) if a else f())


if __name__ == "__main__":
    for name, make in todo(sys.argv[1:]):
        export(make(), name)
