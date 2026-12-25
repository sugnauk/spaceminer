"""The refinery (godot/src/stations/refinery.gd): four steel islands over a sea
of molten ore, channels of it running through them, and a crucible that pours.

Run from the repo root:
    python3 art/voxel/pipeline/refinery_site.py [names...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces. Fine voxels (finer.py). The melt is liq_lava, which runs by
itself (godot/src/art/liquid.gd).

| Model | What |
|---|---|
| vx_rn_floor, _grate, _walk, _pipe, _ctrl, _v2.. | floors: islands, gratings, catwalks, the top of a pipe, the control room |
| vx_rn_chan, vx_rn_crust, _v2.. | a channel of melt, and the skin on it once it has cooled |
| vx_rn_melt, _v2.. | the sea of it below, four tiles square |
| vx_rn_face, _face_hi, _v2.. | the side of an island, low and high |
| vx_rn_rail_n, _s, _w | its railings |
| vx_rn_side_walk, _pipe, _pylon, _rim | under a catwalk, under the pipe, a leg down to the melt, the bowl's lip |
| vx_rn_valve, _on, vx_rn_steam, vx_rn_vent | cooling wheel, steam wheel, steam vent |
| vx_rn_tank, _burst | a red tank, and what is left |
| vx_rn_fuel, _silo, _pump, _pump_x, _rack, _ingots, _hopper, _lamp | machinery |
| vx_rn_console, _wall | the control room |
| vx_rn_dais, vx_rn_crucible_0a.._3c | the crucible's stand, and the pot tipping towards +x (three slabs each) |
| vx_rn_stream, _spill, _v2.. | what comes out of it |
| vx_rn_puff, _v2, _v3 | steam |
| vx_rn_arm | the landing arm |
| vx_rn_works, vx_rn_falls | all of it from space: the islands, and the terraces |
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402
from prison_ship import coarse, cyl, flat, grid  # noqa: E402

MODELS = {}


def model(name):
    def put(fn):
        MODELS["vx_rn_" + name] = fn
        return fn
    return put


def also(name, fn, n):
    for k in range(n):
        MODELS["vx_rn_" + name + ("" if k == 0 else "_v%d" % (k + 1))] = (lambda k=k: fn(k))


# ------------------------------------------------------------------- floors


def floor(k):
    """Big worn plates. The plain one is quiet: what catches the eye is in the
    variants, and those are few."""
    m = flat()
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 9, 17 + k)
    m.fill(Z < 1, "opt_iron")
    m.fill((Z > 0.4) & (Z < 1) & ((X < -7.4) | (Y > 7.4)), "opt_iron2")
    if k == 1:                                                   # rust, creeping in from one side
        m.fill((Z < 1) & (Z > 0.4) & (n + (X + Y) * 0.02 > 0.62), "rust_streak")
        m.fill((Z < 1) & (Z > 0.4) & (n + (X + Y) * 0.02 > 0.74), "rusty")
    if k == 2:                                                   # slag, spilt and set
        m.fill((Z < 2) & ((X / 5) ** 2 + ((Y + 1) / 4) ** 2 + (n - 0.5) * 2 < 0.6), "ter_basalt")
    if k == 3:                                                   # a patch, bolted on
        m.block(-6, -5, 0.6, 5, 6, 1.4, "gunmetal", 1)
        for x in (-4.8, 3.8):
            for y in (-3.8, 4.8):
                m.dot(x, y, 1.6, "steel2", 0.6)
    if k == 4:                                                   # scorched
        m.fill((Z < 1) & (Z > 0.4) & ((X / 7) ** 2 + (Y / 6) ** 2 + (n - 0.5) * 2.2 < 0.8), "soot")
    if k == 5:                                                   # tread
        for x in np.arange(-6, 7, 3):
            for y in np.arange(-6, 7, 3):
                m.bar((x - 0.8, y - 0.8, 1), (x + 0.8, y + 0.8, 1), 0.4, "gunmetal2")
    return m


def grate(k):
    m = flat()
    for x in np.arange(-8, 8, 2):
        m.box(x, -8, 0.4, x + 1.3, 8, 1.2, "steel2")
    for y in np.arange(-8, 8, 4):
        m.box(-8, y, 0, 8, y + 0.8, 1.2, "gunmetal2")
    m.box(-8, -8, 0, 8, 8, 0.4, "fire_deep" if k == 0 else "ember")
    return m


def walk(k):
    m = flat()
    for y in np.arange(-8, 8, 2):
        m.box(-8, y, 0.4, 8, y + 1.1, 1.3, "gunmetal")
    for x in (-8, -0.4, 7.2):
        m.box(x, -8, 0, x + 0.8, 8, 1.4, "steel2")
    m.box(-8, -8, 0, 8, 8, 0.4, "dark")
    if k == 1:
        m.block(-5, -5, 1, 5, 5, 1.8, "opt_iron", 0.5)
    return m


def pipe(k):
    """The flat top of a very big pipe: ribs, clamps, a worn line to walk on."""
    m = flat(4)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 7, 57 + k)
    m.fill(Z < 1.4, "ochre2")
    m.fill((Z < 1.4) & (n > 0.62), "rusty")
    m.box(-8, -2.4, 1, 8, 2.4, 2, "gunmetal2")
    for x in np.arange(-8, 8, 2):
        m.box(x, -2.4, 1.6, x + 0.8, 2.4, 2.4, "steel2")
    if k == 1:
        m.box(-2, -8, 1, 2, 8, 2.8, "opt_iron")
        for y in (-6, -3.6, 3.6, 6):
            m.dot(0, y, 2.8, "steel", 0.7)
    return m


def ctrl(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "st_slate")
    m.block(-7.7, -7.7, 0.5, 7.7, 7.7, 1.2, "war_gun2", 0.8)
    if k == 1:
        m.box(-7, -7, 1, 7, -6, 1.6, "opt_yellow2")
    return m


def chan(k):
    """Melt in a trough; it lies lower than the floor beside it."""
    m = flat(3)
    X, Y, Z = grid(m)
    m.fill(Z < 1, "liq_lava")
    n = V.noise3(m.g.shape, 6, 5 + k)
    m.fill((Z < 1.6) & (n > 0.74), "ter_basalt")
    return m


def crust(k):
    """The same with a skin on it that holds a man."""
    m = flat(4)
    X, Y, Z = grid(m)
    rnd = random.Random(40 + k)
    pts = [(rnd.uniform(-9, 9), rnd.uniform(-9, 9), rnd.uniform(1.4, 2.6)) for _ in range(9)]
    d = np.stack([np.hypot(X - a, Y - b) for a, b, _ in pts])
    o = np.sort(d, axis=0)
    top = np.array([c for _, _, c in pts])[np.argmin(d, axis=0)]
    crack = o[1] - o[0] < 0.7
    m.fill(Z < top, "ter_basalt")
    m.fill((Z < top) & (np.argmin(d, axis=0) % 3 == 0), "rock3")
    m.fill((Z < 4) & crack, 0)
    m.fill((Z < 1) & crack, "ember")
    return m


def melt(k):
    """The sea: slow, bright, with islands of slag."""
    m = V.Model(64, 70, 4)                                       # a little of it under the next one: no seam
    m.soft = False
    X, Y, Z = grid(m)
    m.fill(Z < 1, "liq_lava")
    rnd = random.Random(70 + k)
    n = V.noise3(m.g.shape, 10, 90 + k)
    for _ in range(5 if k != 2 else 2):
        a, b, r = rnd.uniform(-20, 20), rnd.uniform(-20, 20), rnd.uniform(5, 11)
        f = ((X - a) / r) ** 2 + ((Y - b) / (r * 0.7)) ** 2 + (n - 0.5) * 2.2
        m.fill((Z < 1.6) & (f < 0.9), "ter_basalt")
        m.fill((Z < 2.4) & (f < 0.4), "rock3")
    return m


also("floor", floor, 6)
also("grate", grate, 2)
also("walk", walk, 2)
also("pipe", pipe, 2)
also("ctrl", ctrl, 2)
also("chan", chan, 3)
also("crust", crust, 3)
also("melt", melt, 3)


def face(k, hi):
    """An island's side: girders over a hollow, hot at the foot."""
    H = 82 if hi else 58
    m = V.Model(16, 14, H)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 9, 30 + k)
    m.fill((Y > -3) & (Y < 1), "opt_iron2")
    m.fill((Y > -3.4) & (Y < 0) & (n > 0.68), "rusty")
    m.box(-8, -6, H - 8, 8, 0, H, "opt_iron")
    m.box(-8, -6.6, H - 3, 8, -5, H - 1, "steel2")
    m.box(-8, -5, 22, 8, 0, 26, "gunmetal")
    for x in (-8, 6):
        m.box(x, -5.4, 0, x + 2, 0, H - 8, "gunmetal")
    m.bar((-7, -4, 26), (7, -4, H - 9), 1, "steel2")
    m.bar((7, -4, 26), (-7, -4, H - 9), 1, "steel2")
    if k == 1:
        m.bar((0, -6, 0), (0, -6, H - 6), 2, "pipe")
        for z in (14, 34, 50):
            cyl(m, (0, -6, z), 2.8, 2, "z", "steel2")
    if k == 2:
        m.block(-4, -6, 34, 4, -2, 44, "gunmetal2", 0.6)
        m.box(-2.6, -6.6, 36, 2.6, -5.6, 42, "furnace")
    m.fill((m.g > 0) & (Z < 12) & (n > 0.4 + Z * 0.02), "ember")
    m.fill((m.g > 0) & (Z < 5), "fire_deep")
    m.soft = False
    return m


also("face", lambda k: face(k, False), 3)
also("face_hi", lambda k: face(k, True), 3)


@model("side_walk")
def side_walk():
    """The truss a catwalk hangs in, seen from the south."""
    m = V.Model(16, 8, 14)
    m.box(-8, -2, 11, 8, 2, 14, "gunmetal")
    m.box(-8, -2, 0, 8, 1, 2, "gunmetal")
    for a, b in (((-8, 0, 1), (0, 0, 12)), ((0, 0, 12), (8, 0, 1))):
        m.bar(a, b, 1, "steel2")
    return m


@model("side_pipe")
def side_pipe():
    """The round belly of the big pipe."""
    m = V.Model(16, 14, 20)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 8, 44)
    r = np.hypot((Y - 7) * 0.8, Z - 20)
    m.fill(r < 11, "ochre2")
    m.fill((r < 11) & (n > 0.6), "rusty")
    m.fill((r < 12) & (np.abs(X) < 2), "opt_iron")
    return m


@model("pylon")
def pylon():
    """What holds the walks up, down to the melt."""
    m = V.Model(20, 16, 78)
    X, Y, Z = grid(m)
    for x in (-6, 6):
        m.bar((x, 0, 0), (x * 0.7, 0, 78), 2, "gunmetal")
    for z in range(8, 74, 16):
        m.bar((-5.6, 0, z), (5.4, 0, z + 12), 0.9, "steel2")
        m.bar((5.6, 0, z), (-5.4, 0, z + 12), 0.9, "steel2")
    m.fill((m.g > 0) & (Z < 14), "ember")
    m.fill((m.g > 0) & (Z < 5), "fire_deep")
    return m


def rim(k):
    """A piece of the lip of the bowl the melt lies in; outside is +y."""
    m = V.Model(40, 36, 34)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 10, 71 + k)
    m.fill((Z < 24 + Y * 0.3) & (np.abs(Y) < 16), "opt_iron2")
    m.block(-20, -4, 20, 20, 12, 30, "opt_iron", 1)
    m.box(-2, -6, 0, 2, 14, 32, "gunmetal2")
    m.bar((-20, 6, 31), (20, 6, 31), 1.6, "pipe")
    if k:
        m.block(6, -2, 28, 16, 8, 33, "gunmetal", 0.6)
        m.dot(11, 3, 33.4, "lamp_amber", 1.2)
    m.fill((m.g > 0) & (n > 0.68), "rusty")
    m.fill((m.g > 0) & (Y < -8) & (Z < 24) & (n > 0.4), "ember")
    return m


also("rim", rim, 2)


def rail(d):
    m = V.Model(18, 6, 13) if d != "w" else V.Model(6, 18, 13)
    if d == "w":
        for z in (5, 10):
            m.bar((0, -8, z), (0, 8, z), 0.6, "opt_yellow2" if z == 10 else "steel2")
        for y in (-7.4, 0, 7.4):
            m.bar((0, y, 0), (0, y, 10), 0.7, "gunmetal2")
        m.box(-0.8, -8, 0, 0.8, 8, 1.8, "gunmetal")
        return m
    for z in (5, 10):
        m.bar((-8, 0, z), (8, 0, z), 0.6, "opt_yellow2" if z == 10 else "steel2")
    for x in (-7.4, 0, 7.4):
        m.bar((x, 0, 0), (x, 0, 10), 0.7, "gunmetal2")
    m.box(-8, -0.8, 0, 8, 0.8, 1.8 if d == "n" else 2.4, "gunmetal")
    return m


for _d in "nsw":
    model("rail_" + _d)(lambda d=_d: rail(d))

# ------------------------------------------------------------------- valves


def wheel(m, c, r, mat, spoke, a0=0.0):
    X, Y, Z = grid(m)
    d = np.hypot(X - c[0], Z - c[2])
    m.fill((np.abs(Y - c[1]) < 0.9) & (np.abs(d - r) < 1.0), mat)
    for a in range(3):
        q = a0 + a * np.pi / 3
        m.bar((c[0] - r * np.cos(q), c[1], c[2] - r * np.sin(q)), (c[0] + r * np.cos(q), c[1], c[2] + r * np.sin(q)), 0.8, spoke)
    m.bar((c[0], c[1] - 1, c[2]), (c[0], c[1] + 5, c[2]), 1.5, "steel")


def valve(on):
    """A cooling wheel: blue pipes, frost when it is open."""
    m = V.Model(40, 22, 36)
    for x in (-9, 9):
        m.bar((x, 3, 0), (x, 3, 30), 3, "corv_navy2")
        for z in (6, 24):
            cyl(m, (x, 3, z), 4, 2.4, "z", "steel2")
    m.bar((-9, 3, 15), (9, 3, 15), 3.4, "corv_navy2")
    m.block(-5, -1, 9, 5, 7, 21, "gunmetal", 1)
    wheel(m, (0, -4, 15), 7.4, "neon_cyan2" if on else "helix_cyan", "steel2", 0.5 if on else 0.0)
    m.box(-3.4, -1.8, 23, 3.4, 1, 28, "gunmetal2")
    m.box(-2.4, -2.4, 24, 2.4, -1.4, 27, "neon_cyan" if on else "lamp_red_dim")
    if on:
        rnd = random.Random(3)
        X, Y, Z = grid(m)
        n = V.noise3(m.g.shape, 5, 8)
        m.fill((m.g == V.M["corv_navy2"]) & (n > 0.45), "liq_ice")
        for _ in range(8):
            x = rnd.choice((-9, 9)) + rnd.uniform(-2, 2)
            m.bar((x, 0, rnd.uniform(5, 26)), (x, -0.4, rnd.uniform(1, 5)), 0.5, "white2")
    return m


model("valve")(lambda: valve(False))
model("valve_on")(lambda: valve(True))


@model("steam")
def steam():
    """A steam wheel: lagged pipes and a gauge."""
    m = V.Model(34, 20, 40)
    m.bar((-7, 4, 0), (-7, 4, 34), 3.6, "atlas_cream2")
    for z in np.arange(3, 34, 5):
        cyl(m, (-7, 4, z), 4.2, 1.2, "z", "steel2")
    m.bar((-7, 4, 32), (9, 4, 32), 3, "atlas_cream2")
    m.bar((9, 4, 0), (9, 4, 32), 2.4, "pipe")
    m.block(-2, 0, 10, 8, 6, 22, "gunmetal", 1)
    wheel(m, (3, -3, 16), 6.4, "war_red", "steel2")
    cyl(m, (3, 0, 28), 3.4, 2, "y", "white2")
    m.bar((3, -1.6, 28), (5, -1.6, 30), 0.5, "war_red")
    return m


@model("vent")
def vent():
    m = V.Model(34, 34, 5)
    m.block(-15, -15, 0, 15, 15, 2, "gunmetal2", 3)
    m.block(-12, -12, 1, 12, 12, 2.2, "dark", 2)
    for a in np.arange(-11, 11, 3.2):
        m.box(a, -12, 1.4, a + 1.6, 12, 2.8, "steel2")
    for s in (-1, 1):
        for a in np.arange(-13, 13, 5):
            m.box(a, s * 13.6 - 1, 1.6, a + 2.6, s * 13.6 + 1, 2.4, "opt_yellow")
    m.soft = False
    return m


# -------------------------------------------------------------- red tanks


def tank(burst):
    m = V.Model(26, 24, 42)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    if burst:
        rag = 9 + 5 * np.sin(np.arctan2(Y, X) * 5) + 3 * np.sin(np.arctan2(Y, X) * 9 + 1)
        m.fill((np.abs(r - 9) < 1.2) & (Z < rag), "soot")
        m.fill((np.abs(r - 9) < 1.2) & (Z < rag) & (Z > rag - 2), "ember")
        m.fill((r < 9) & (Z < 2), "dark")
        m.fill((r < 11.4) & (Z < 1), "soot")
        return m
    m.fill((r < 9) & (Z > 3) & (Z < 31), "war_red")
    m.fill((r ** 2 + ((Z - 31) * 1.5) ** 2 < 81) & (Z >= 31), "war_red")
    for z in (6, 27):
        m.fill((r < 9.7) & (np.abs(Z - z) < 1), "steel2")
    m.fill((r < 9.3) & (np.abs(Z - 17) < 3.4), "opt_yellow")
    m.fill((r < 9.3) & (np.abs(Z - 17) < 3.4) & (np.mod(X + Z, 6) < 3), "hazard_k")
    for a in (0.8, 2.4, 3.9, 5.5):
        m.box(9 * np.cos(a) - 1.2, 9 * np.sin(a) - 1.2, 0, 9 * np.cos(a) + 1.2, 9 * np.sin(a) + 1.2, 5, "gunmetal2")
    cyl(m, (0, 0, 38), 2.4, 4, "z", "steel2")
    m.bar((0, 0, 39), (6, -3, 39), 0.9, "steel2")
    m.dot(-4, -8.6, 24, "lamp_red", 1.1)
    return m


model("tank")(lambda: tank(False))
model("tank_burst")(lambda: tank(True))

# ---------------------------------------------------------------- machinery


@model("fuel")
def fuel():
    """A fuel tank by the landing arm: big, ribbed, a ladder up it."""
    m = V.Model(62, 56, 62)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    m.fill((r < 24) & (Z < 46), "steel2")
    m.fill((r < 24.8) & (Z < 46) & (np.mod(Z, 11) < 1.6), "gunmetal")
    m.fill((r ** 2 + ((Z - 46) * 2.4) ** 2 < 576) & (Z >= 46), "gunmetal2")
    n = V.noise3(m.g.shape, 9, 4)
    m.fill((m.g == V.M["steel2"]) & (n > 0.66), "rust_streak")
    m.fill((r < 24.4) & (r > 23) & (np.abs(Z - 30) < 4) & (Y < 0), "opt_yellow2")
    for x in (-4, 4):
        m.bar((x, -25.6, 0), (x, -25.6, 50), 0.7, "steel")
    for z in np.arange(3, 50, 4):
        m.bar((-4, -25.6, z), (4, -25.6, z), 0.6, "steel")
    m.bar((14, -20, 0), (14, -24, 12), 2, "pipe")
    return m


@model("silo")
def silo():
    m = V.Model(56, 50, 74)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    cone = np.clip(4 + (Z - 10) * 1.2, 4, 21)
    m.fill((r < cone) & (Z > 9) & (Z < 60), "ochre2")
    m.fill((r < 21.8) & (Z > 26) & (Z < 60) & (np.mod(Z, 9) < 1.4), "opt_iron")
    m.fill((r < 22 - (Z - 60) * 1.6) & (Z >= 60) & (Z < 68), "gunmetal2")
    n = V.noise3(m.g.shape, 9, 14)
    m.fill((m.g == V.M["ochre2"]) & (n > 0.6), "rusty")
    for a in (0.6, 2.2, 3.9, 5.5):
        m.bar((19 * np.cos(a), 17 * np.sin(a), 0), (18 * np.cos(a), 16 * np.sin(a), 34), 1.8, "gunmetal")
    cyl(m, (0, 0, 6), 5, 8, "z", "gunmetal2")
    m.fill((r < 4) & (Z > 8) & (Z < 11), "furnace")
    return m


def pump(broken):
    m = V.Model(66, 40, 40)
    X, Y, Z = grid(m)
    m.block(-29, -13, 0, 29, 13, 5, "opt_iron2", 2)
    r = np.hypot(X + 10, Z - 17)
    m.fill((r < 13) & (np.abs(Y) < 9), "opt_iron" if not broken else "soot")
    m.fill((np.abs(r - 12) < 1.6) & (np.abs(Y) < 10), "steel2")
    m.fill((r < 5) & (Y < -8) & (Y > -12), "brass")
    m.bar((2, 0, 17), (26, 0, 17), 6, "atlas_green2" if not broken else "soot")
    for x in (7, 13, 19):
        cyl(m, (x, 0, 17), 7, 1.6, "x", "gunmetal2")
    m.bar((-10, 2, 28), (-10, 2, 39), 4, "pipe")
    m.block(16, -12, 5, 27, -8, 16, "gunmetal2", 0.6)
    m.box(17.4, -12.8, 8, 25.6, -11.6, 14, "neon_cyan2" if not broken else "dark")
    m.dot(-10, -12.6, 17, "steel", 1.8)
    if broken:
        rnd = random.Random(5)
        m.sphere((-5, -8, 22), 8, 0) if hasattr(m, "sphere") else m.block(-12, -14, 16, 2, 0, 32, 0, 3)
        for _ in range(9):
            a = rnd.uniform(-12, 4)
            m.bar((a, -4, 18), (a + rnd.uniform(-6, 6), -8, rnd.uniform(18, 30)), 0.8, rnd.choice(("ember", "copper", "soot")))
    return m


model("pump")(lambda: pump(False))
model("pump_x")(lambda: pump(True))


@model("rack")
def rack():
    """Pipes on a frame: nothing gets past or sees past."""
    m = V.Model(70, 18, 42)
    for x in (-31, 0, 31):
        m.box(x - 1.6, -5, 0, x + 1.6, 5, 40, "gunmetal")
    for i, (z, r, c) in enumerate(((7, 4.6, "ochre2"), (17, 3.8, "pipe"), (26, 4.4, "corv_navy2"), (35, 3.4, "atlas_cream2"))):
        m.bar((-33, 0, z), (33, 0, z), r, c)
        for x in (-20 + i * 3, 12 + i * 3):
            cyl(m, (x, 0, z), r + 0.9, 2, "x", "steel2")
    m.dot(12, -5, 26, "war_red", 2.4)
    return m


@model("ingots")
def ingots():
    m = V.Model(40, 26, 18)
    m.block(-17, -10, 0, 17, 10, 2.4, "opt_iron2", 1)
    for z in range(3):
        for i in range(4 - z):
            for j in range(3):
                x, y = -13 + z * 3.6 + i * 7.4, -7.6 + j * 5.2
                hot = (i * 3 + j + z) % 5 == 0
                m.block(x, y, 2.4 + z * 4, x + 6.6, y + 4.4, 6 + z * 4, "ember" if hot else ("copper" if (i + j) % 2 else "brass"), 0.8)
    return m


@model("hopper")
def hopper():
    """A waist-high ore cart on its bit of rail."""
    m = V.Model(44, 28, 22)
    for y in (-7, 7):
        m.box(-20, y - 0.8, 0, 20, y + 0.8, 1.6, "steel2")
    X, Y, Z = grid(m)
    k = 10 + (Z - 5) * 0.34
    m.fill((np.abs(X) < k + 4) & (np.abs(Y) < k - 2) & (Z > 4) & (Z < 17), "opt_iron")
    m.fill((np.abs(X) < k + 2.8) & (np.abs(Y) < k - 3.2) & (Z > 8) & (Z < 17), 0)
    rnd = random.Random(9)
    for _ in range(26):
        m.dot(rnd.uniform(-11, 11), rnd.uniform(-7, 7), rnd.uniform(11, 16.6), rnd.choice(("rock3", "ter_basalt", "copper", "rusty")), rnd.uniform(2, 3.4))
    for x in (-9, 9):
        for y in (-7, 7):
            cyl(m, (x, y, 3.4), 3, 1.6, "y", "gunmetal2")
    m.fill((np.abs(Z - 16) < 0.8) & (np.abs(X) < k + 4.6) & (np.abs(Y) < k - 1.4) & ((np.abs(X) > k + 2.6) | (np.abs(Y) > k - 3.4)), "opt_yellow2")
    return m


@model("lamp")
def lamp():
    m = V.Model(12, 12, 52)
    m.block(-3, -3, 0, 3, 3, 3, "gunmetal2", 0.8)
    m.bar((0, 0, 3), (0, 0, 44), 1.1, "steel2")
    m.block(-4, -4, 43, 4, 4, 49, "opt_yellow2", 1)
    m.box(-3, -4.4, 44, 3, -3.6, 48, "lamp_amber")
    m.box(-3, -3, 42.4, 3, 3, 43.2, "lamp_amber")
    return m


# ------------------------------------------------------------ control room


@model("console")
def console():
    m = V.Model(74, 24, 26)
    m.block(-34, -4, 0, 34, 8, 12, "war_gun", 1)
    m.block(-35, -7, 12, 35, 8, 13.6, "steel2", 1)
    for i, c in enumerate(("neon_cyan2", "neon_amber", "neon_cyan2", "neon_red")):
        x = -26 + i * 17.4
        m.box(x - 6.6, 4, 13.6, x + 6.6, 6, 23, "gunmetal2")
        m.box(x - 5.8, 3.4, 14.6, x + 5.8, 4.2, 22, c if i != 3 else "cyan_dim")
        for k in range(3):
            m.box(x - 4.6, 3, 15.6 + k * 2, x - 1 + (k * 5 + i * 3) % 5, 3.6, 16.6 + k * 2, "neon_cyan" if i != 1 else "white2")
    for i, c in enumerate(("white2", "helix_cyan", "war_red")):
        x = (i - 1) * 14.0
        m.bar((x, -3, 13), (x, -6, 20), 0.9, "steel")
        m.dot(x, -6.2, 20.4, c, 1.9)
    return m


@model("wall")
def ctrl_wall():
    """The board behind it: the four islands and their channels, drawn in light."""
    m = V.Model(82, 12, 44)
    m.box(-39, -1, 2, 39, 4, 42, "gunmetal2")
    for x in (-39, 37):
        m.box(x, -3, 0, x + 2, 5, 43, "steel2")
    m.box(-37, -1.8, 5, 37, -0.8, 40, "dark")
    X, Y, Z = grid(m)
    for cx, cz in ((-22, 31), (20, 31), (-22, 16), (20, 16)):
        d = ((X - cx) / 12.4) ** 2 + ((Z - cz) / 6.4) ** 2
        m.fill((Y > -2.2) & (Y < -1.7) & (d < 1), "cyan_dim")
        m.fill((Y > -2.4) & (Y < -1.7) & (np.abs(d - 1) < 0.16), "neon_cyan")
        m.box(cx + (4 if cx > 0 else -6), -2.6, cz - 5, cx + (6 if cx > 0 else -4), -1.7, cz + 5, "neon_amber")
    m.box(-9, -2.4, 30, 7, -1.7, 31.6, "neon_cyan2")
    m.box(-9, -2.4, 15, 7, -1.7, 16.6, "neon_cyan2")
    cyl(m, (20, -2.2, 16), 3, 1, "y", "neon_red")
    m.soft = False
    return m


# --------------------------------------------------------------- crucible


@model("dais")
def dais():
    m = V.Model(150, 130, 12)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y * 1.08)
    m.fill((r < 62) & (Z < 6), "opt_iron2")
    m.fill((r < 62) & (r > 57) & (Z < 9), "gunmetal")
    a = np.arctan2(Y, X)
    m.fill((r < 62) & (r > 57) & (Z >= 8) & (Z < 9) & (np.mod(a * 24 / np.pi, 2) < 1), "opt_yellow")
    m.fill((r < 54) & (Z >= 4), 0)
    m.fill((r < 54) & (Z < 4), "liq_lava")
    n = V.noise3(m.g.shape, 9, 77)
    m.fill((r < 54) & (Z < 4.6) & (n > 0.72), "ter_basalt")
    m.fill((r < 20) & (Z < 9), "gunmetal2")
    return m


def crucible(k):
    """The pot on its trunnions, tipping towards +x."""
    tilt = (0.0, 0.42, 0.86, 1.25)[k]
    m = V.Model(110, 84, 96)
    X, Y, Z = grid(m)
    c, s = np.cos(tilt), np.sin(tilt)
    z0 = 46.0
    U = X * c - (Z - z0) * s                                     # the pot's own frame
    W = X * s + (Z - z0) * c
    r = np.hypot(U, Y)
    out = np.where(W < -14, 26 - (-14 - W) ** 2 * 0.09, 26 + (W + 14) * 0.13)
    body = (r < out) & (W > -29) & (W < 22)
    lip = (U > 18) & (U < 42 - (np.abs(Y) * 1.2)) & (W > 12) & (W < 22) & (np.abs(Y) < 11)
    m.fill(body | lip, "opt_iron")
    n = V.noise3(m.g.shape, 9, 21)
    m.fill((body | lip) & (n > 0.64), "rusty")
    for w in (-16, 2, 18):
        m.fill((r < out + 1.6) & (r > out - 2) & (np.abs(W - w) < 1.6), "gunmetal2")
    inner = (r < out - 4) & (W > -22) & (W < 23)
    spout = (U > 0) & (U < 43) & (np.abs(Y) < 6.4) & (W > 15.6) & (W < 23)
    m.fill(inner | spout, 0)
    # what is in it lies level, whatever the pot does; it can't be higher than the lip
    level = min(z0 + 13, z0 - 30 * s + 16 * c) if k else z0 + 13
    m.fill((inner | spout) & (Z < level) & (W < 21), "liq_lava")
    m.fill((body | lip) & (m.g == V.M["opt_iron"]) & (W < -12) & (n < 0.44), "ember")
    for y in (-34, 34):                                          # posts and pins
        m.box(-7, y - 4, 0, 7, y + 4, 40, "gunmetal")
        m.block(-10, y - 5, 38, 10, y + 5, 54, "gunmetal2", 2)
        m.bar((0, y * 0.72, z0), (0, y * 1.14, z0), 4.6, "steel")
    cyl(m, (0, -41, z0), 9, 2.4, "y", "opt_yellow2")
    return m


def slab(m, i):
    """The pot is too tall for one sheet: three slabs, 32 high, one on another."""
    out = V.Model(110, 84, 32)
    out.soft = False
    out.g[:] = m.g[:, :, i * 64:i * 64 + 64]
    return out


for _k in range(4):
    for _i in range(3):
        model("crucible_%d%s" % (_k, "abc"[_i]))(lambda k=_k, i=_i: slab(crucible(k), i))


@model("stream")
def stream():
    """The melt on its way down."""
    m = V.Model(16, 16, 44)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    m.fill(r < 3 + 1.2 * np.sin(Z * 0.4) + np.clip(8 - Z, 0, 8) * 0.4, "liq_lava")
    m.fill((r < 2) & (Z > 2), "fire_yellow")
    return m


def spill(k):
    m = V.Model(36, 34, 4)
    m.soft = False
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 8, 60 + k)
    f = (X / 15) ** 2 + (Y / 13) ** 2 + (n - 0.5) * 1.5
    m.fill((Z < 2) & (f < 0.95), "ember")
    m.fill((Z < 2.4) & (f < 0.75), "liq_lava")
    return m


also("spill", spill, 3)


def puff(k):
    """Steam: a white knot of it, looser each time."""
    m = V.Model(28, 28, 24)
    X, Y, Z = grid(m)
    rnd = random.Random(80 + k)
    n = V.noise3(m.g.shape, 5, 80 + k)
    for i in range(6 + k * 2):
        a, r = rnd.uniform(0, 6.3), rnd.uniform(1, 6 + k * 1.4)
        c = (r * np.cos(a), r * np.sin(a), 11 + rnd.uniform(-4, 5))
        R = rnd.uniform(3.6, 5.6) - k * 0.6
        m.fill((X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2 < R * R, "white2" if i % 3 else "ivory" if "ivory" in V.M else "white2")
    m.fill((m.g > 0) & (n > 0.72 - 0.12 * k), 0)
    return m


also("puff", puff, 3)


@model("arm")
def arm():
    """The landing arm: a collared tube out to where your ship is, lit inside."""
    m = V.Model(74, 60, 48)
    X, Y, Z = grid(m)
    d = np.maximum(np.abs(Y) * 0.92, np.abs(Z - 20))
    m.fill((np.hypot(Y, Z - 20) < 24) & (Z > 0) & (X < 22), "opt_iron")
    m.fill((np.hypot(Y, Z - 20) < 25.4) & (Z > 0) & (X < 22) & (np.mod(X + 50, 16) < 4), "gunmetal2")
    m.fill((np.hypot(Y, Z - 20) < 27) & (Z > 0) & (X > 18) & (X < 32), "gunmetal")
    m.fill((np.hypot(Y, Z - 20) < 27.4) & (Z > 0) & (X > 23) & (X < 27), "opt_yellow2")
    m.fill((np.hypot(Y, Z - 20) < 20) & (Z > 3) & (X > 12), 0)
    m.fill((np.hypot(Y, Z - 20) < 20) & (Z > 3) & (X > 10) & (X < 13), "war_gun")
    m.box(10, -9, 3, 13.6, 9, 30, "teal2")
    m.box(10, -0.8, 3, 14, 0.8, 30, "neon_cyan2")
    m.dot(13, 0, 34, "lamp_green", 1.6)
    return m


# -------------------------------------------------------------- from space


@model("works")
def works():
    """Four islands on a cradle over a bowl of melt, as the plan inside has them."""
    m = V.Model(214, 180, 74)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 11, 3)
    e = (X / 104) ** 2 + (Y / 84) ** 2
    bowl = 24 - 24 * np.clip(e, 0, 1.2)                           # a dish, deeper in the middle
    m.fill((e < 1) & (Z < 26) & (Z > 24 - bowl - 0) & (Z > 26 * e ** 2 - 2), "opt_iron2")
    m.fill((e < 0.9) & (Z >= 22) & (Z < 26), "liq_lava")
    m.fill((e < 0.9) & (Z >= 22) & (Z < 26.6) & (n > 0.7), "ter_basalt")
    m.fill((e < 1.02) & (e > 0.9) & (Z >= 22) & (Z < 32), "gunmetal")
    a = np.arctan2(Y, X)
    m.fill((e < 1.04) & (e > 0.9) & (Z >= 30) & (Z < 33) & (np.mod(a * 14 / np.pi, 1) < 0.3), "opt_yellow2")
    for cx, cy, rx, ry, z in ((-47, 34, 31, 21, 46), (47, 34, 31, 21, 46), (-47, -34, 31, 23, 38), (45, -34, 38, 26, 38)):
        q = ((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2
        m.fill((q < 0.7) & (Z > 24) & (Z < z), "gunmetal2")
        m.fill((q < 1) & (Z >= z - 5) & (Z < z), "opt_iron")
        m.fill((q < 1.04) & (q > 0.9) & (Z >= z - 1) & (Z < z + 2), "steel2")
        m.fill((q < 0.9) & (np.abs(X - cx - (8 if cx > 0 else -8)) < 2.4) & (Z >= z - 1) & (Z < z + 0.6), "liq_lava")
    for y, z, w, c in ((44, 46, 3, "ochre2"), (-46, 38, 3, "ochre2"), (-30, 38, 3, "gunmetal")):
        m.bar((-26, y, z - 2), (22, y, z - 2), w, c)
    for x in (-52, 30):
        m.bar((x, 16, 45), (x, -14, 38), 3, "gunmetal")
    # what stands on them
    for x, y in ((-74, -28), (-66, -44), (-60, -30), (-52, -46)):
        cyl(m, (x, y, 46), 5.4, 16, "z", "steel2")
    for x, y in ((60, 40), (68, 32), (58, 28), (70, 42)):
        cyl(m, (x, y, 52), 3.4, 12, "z", "war_red")
    for x, y, h in ((-34, 30, 26), (-40, 42, 20), (30, 42, 22)):
        cyl(m, (x, y, 46 + h / 2), 5, h, "z", "ochre2")
        cyl(m, (x, y, 46 + h), 3.4, 3, "z", "gunmetal2")
    m.block(66, -46, 38, 80, -24, 52, "war_gun2", 2)
    m.box(65.4, -44, 44, 66.4, -26, 49, "window_warm" if "window_warm" in V.M else "lamp_amber")
    m.box(67, -46.6, 44, 79, -45.6, 49, "lamp_amber")
    cyl(m, (42, -34, 40), 14, 4, "z", "gunmetal")
    cyl(m, (42, -34, 50), 9, 18, "z", "opt_iron")
    cyl(m, (42, -34, 60), 7.4, 3, "z", "liq_lava")
    for y in (-46, -22):
        m.box(40, y - 1.5, 38, 44, y + 1.5, 56, "steel2")
    # the landing arm, and lamps round the rim
    m.bar((-78, -36, 40), (-105, -36, 40), 5, "opt_iron")
    cyl(m, (-101, -36, 40), 6.4, 5, "x", "opt_yellow2")
    for k in range(18):
        q = k * np.pi / 9
        m.dot(103 * np.cos(q), 83 * np.sin(q), 34, "lamp_amber" if k % 3 else "lamp_red", 1.4)
    m.fill((m.g == V.M["opt_iron2"]) & (n > 0.62), "rusty")
    return coarse(m)


@model("falls")
def falls():
    """Three terraces over a round bowl, and one river of melt down through all
    of them, as the second plan inside has them."""
    m = V.Model(200, 200, 80)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 11, 5)
    K = 1.62                                                      # units to a tile

    def px(x):
        return (x - 49) * K

    def py(y):
        return (49 - y) * K

    e = (X / 98) ** 2 + (Y / 98) ** 2
    bowl = 24 - 24 * np.clip(e, 0, 1.2)
    m.fill((e < 1) & (Z < 26) & (Z > 24 - bowl) & (Z > 26 * e ** 2 - 2), "opt_iron2")
    m.fill((e < 0.9) & (Z >= 22) & (Z < 26), "liq_lava")
    m.fill((e < 0.9) & (Z >= 22) & (Z < 26.6) & (n > 0.7), "ter_basalt")
    m.fill((e < 1.0) & (e > 0.9) & (Z >= 22) & (Z < 32), "gunmetal")
    a = np.arctan2(Y, X)
    m.fill((e < 1.0) & (e > 0.9) & (Z >= 30) & (Z < 33) & (np.mod(a * 16 / np.pi, 1) < 0.3), "opt_yellow2")
    tops = ((42, 80, 30, 12, 35, (42.5,)), (42, 48, 32, 12, 45, (37.5,)), (42, 19, 34, 12, 56, (32.5, 59.5)), (86, 50, 9, 9, 45, ()))
    for cx, cy, rx, ry, z, cuts in tops:
        q = ((X - px(cx)) / (rx * K)) ** 2 + ((Y - py(cy)) / (ry * K)) ** 2
        m.fill((q < 0.75) & (Z > 24) & (Z < z), "gunmetal2")
        m.fill((q < 0.86) & (Z > 24) & (Z < z) & (np.mod(X, 13) < 2.4), "steel2")
        m.fill((q < 1) & (Z >= z - 5) & (Z < z), "opt_iron")
        m.fill((q < 1.04) & (q > 0.9) & (Z >= z - 1) & (Z < z + 2), "steel2")
        for c in cuts:
            m.fill((q < 1.06) & (np.abs(X - px(c)) < 2.8) & (Z >= z - 1) & (Z < z + 2.4), "liq_lava")
            m.fill((q > 0.98) & (q < 1.1) & (Y < py(cy)) & (np.abs(X - px(c)) < 2.8) & (Z > 24) & (Z < z), "liq_lava")
    # the troughs between them, and the catwalks beside those
    for x0, y0, z0, x1, y1, z1 in ((32.5, 31, 52, 37.5, 37, 45), (37.5, 60, 41, 42.5, 69, 35)):
        m.bar((px(x0), py(y0), z0), (px(x1), py(y1), z1), 4.4, "gunmetal")
        m.bar((px(x0), py(y0), z0 + 2.4), (px(x1), py(y1), z1 + 2.4), 2.8, "liq_lava")
    for x0, x1, y, z in ((29, 54, 64.5, 35), (28, 44, 34, 45), (72, 80, 50, 44)):
        m.bar((px(x0), py(y), z), (px(x1), py(y), z), 2.4, "ochre2")
    for x, y0, y1, z0, z1 in ((25, 57, 71, 44, 35), (59, 57, 71, 44, 35), (51, 30, 37, 55, 45)):
        m.bar((px(x), py(y0), z0), (px(x), py(y1), z1), 2.6, "steel2")
    # what stands on them
    for x, y in ((20, 74), (21, 86), (28, 88), (33, 73)):
        cyl(m, (px(x), py(y), 42), 4.6, 14, "z", "steel2")
    for x, y in ((82, 46), (90, 47), (84, 54), (91, 54)):
        cyl(m, (px(x), py(y), 51), 3.2, 12, "z", "war_red")
    for x, y, z, h in ((15.5, 47, 45, 22), (28, 55, 45, 17), (68.5, 43.5, 45, 20), (15.5, 15.5, 56, 16), (20, 25, 56, 12), (41, 24.5, 56, 15), (54, 87, 35, 18)):
        cyl(m, (px(x), py(y), z + h / 2), 4.4, h, "z", "ochre2")
        cyl(m, (px(x), py(y), z + h), 3, 3, "z", "gunmetal2")
    x, y = px(68.6), py(17)
    m.block(x - 9, y - 8, 55, x + 6, y + 8, 68, "war_gun2", 2)
    m.box(x - 7, y - 8.6, 61, x + 4, y - 7.6, 66, "lamp_amber")
    x, y = px(56.5), py(48)
    cyl(m, (x, y, 47), 12, 4, "z", "gunmetal")
    cyl(m, (x, y, 56), 8, 16, "z", "opt_iron")
    cyl(m, (x, y, 65), 6.4, 3, "z", "liq_lava")
    for s in (-11, 11):
        m.box(x - 2, y + s - 1.5, 45, x + 2, y + s + 1.5, 62, "steel2")
    m.bar((px(14), py(80), 37), (-97, py(80), 37), 4.6, "opt_iron")
    cyl(m, (-92, py(80), 37), 6, 5, "x", "opt_yellow2")
    for k in range(20):
        q = k * np.pi / 10
        m.dot(95 * np.cos(q), 95 * np.sin(q), 34, "lamp_amber" if k % 3 else "lamp_red", 1.4)
    m.fill((m.g == V.M["opt_iron2"]) & (n > 0.62), "rusty")
    return coarse(m)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith("vx_rn_" + w) or n.startswith(w) for w in want):
            MODELS[n]().export(n, **({} if n.endswith(("_works", "_falls")) else {"blend": False, "preview": not fast}))
            print("built", n)


if __name__ == "__main__":
    main()
