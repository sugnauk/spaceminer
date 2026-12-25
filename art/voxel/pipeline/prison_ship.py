"""The prison ship (godot/src/stations/prison_ship.gd): a long spine, six
curved cell wings, a watch post that sees all of them and the warden's bridge.

Run from the repo root:
    python3 art/voxel/pipeline/prison_ship.py [names...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces. Fine voxels (finer.py).

| Model | What |
|---|---|
| vx_ph_deck, _block, _plate, _post, _bridge, _cell, _duct, _v2.. | floors: spine, wings, engine room, watch post, bridge, cells, the walks behind the walls |
| vx_ph_wall_<block,steel,post>, _v2.., _low | inner walls, cut low where they would hide a floor |
| vx_ph_hull, _v2.. , _side | the hull from above, and its flank falling away |
| vx_ph_bars, _open | the front of a cell, three tiles wide |
| vx_ph_gate, _slot, _crank | a gate across the spine: one tile of bars, its slot, its wheel |
| vx_ph_bunk, _pan | what a cell has in it |
| vx_ph_tower, _eye | the watch post's column and the lamp that turns on it |
| vx_ph_breaker, _off | the watch post's power |
| vx_ph_console | the warden's desk: locks, lights, air |
| vx_ph_screens, _desk, _rack, _mess, _trolley, _laundry, _engine, _tank | furniture |
| vx_ph_barricade, _drumfire, _sheet | what a riot leaves in the way |
| vx_ph_hatch | the hole you cut to get in |
| vx_ph_ship, vx_ph_wheel | all of it from space: the spine, and the wheel |
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402

MODELS = {}
H = 23                           # a wall (34.5 world units)


def model(name):
    def put(fn):
        MODELS["vx_ph_" + name] = fn
        return fn
    return put


def grid(m):
    return np.broadcast_arrays(*m._grid())


def cyl(m, c, r, length, axis, mat, **kw):
    c = list(c)
    c["xyz".index(axis)] -= length / 2.0
    return m.cylinder(tuple(c), r, length, axis, mat, **kw)


def flat(h=3):
    m = V.Model(16, 16, h)
    m.soft = False
    return m


def coarse(m):
    """One voxel for every eight: for a whole ship or station from space, whose
    sheet would be too wide otherwise."""
    out = V.voxlib.Model(*[n // 2 for n in m.g.shape])
    g = m.g[: out.g.shape[0] * 2, : out.g.shape[1] * 2, : out.g.shape[2] * 2]
    best = np.zeros(out.g.shape, g.dtype)
    for i in range(2):
        for j in range(2):
            for k in (0, 1):
                c = g[i::2, j::2, k::2]
                best = np.where(c != 0, c, best)
    out.g[:] = best
    return out


def also(name, fn, n):
    for k in range(n):
        MODELS["vx_ph_" + name + ("" if k == 0 else "_v%d" % (k + 1))] = (lambda k=k: fn(k))


# ------------------------------------------------------------------- floors


def deck(k):
    """The spine: heavy plates, bolted, a worn lane down some of them."""
    m = flat()
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 8, 11 + k)
    m.fill(Z < 1, "hdeck2")
    m.fill((Z < 1) & (Z > 0.5) & (n > 0.62), "deck2")
    m.fill((Z < 1) & (Z > 0.5) & ((np.abs(X + 7.75) < 0.3) | (np.abs(Y + 7.75) < 0.3)), "floor2")
    for x in (-6.4, 6.6):
        for y in (-6.4, 6.6):
            m.dot(x, y, 1, "steel2", 0.55)
    if k == 1:
        m.box(-8, -2, 0.5, 8, -0.6, 1, "ter_paint")
        m.fill((Z < 1) & (Z > 0.4) & (np.abs(Y + 1.3) < 0.8) & (n > 0.55), "ochre2")
    if k == 2:                                                   # a grating over pipes
        m.box(-6, -6, 0.5, 6, 6, 1, "dark")
        m.bar((-6, 1.8, 0.7), (6, 1.8, 0.7), 0.8, "copper")
        for x in np.arange(-6, 6, 1.5):
            m.box(x, -6, 1, x + 0.5, 6, 1.5, "steel2")
    if k == 3:
        m.fill((Z < 1) & (Z > 0.4) & ((X / 5) ** 2 + ((Y - 1) / 3.4) ** 2 + (n - 0.5) * 1.6 < 0.8), "grime")
    return m


def block(k):
    """The wings: painted concrete, scuffed through where men walk."""
    m = flat()
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 6, 31 + k)
    m.fill(Z < 1, "ter_conc2")
    m.fill((Z < 1) & (Z > 0.5) & (n > (0.82 if k == 0 else 0.7)), "hdeck3")
    if k:
        m.fill((Z < 1) & (Z > 0.5) & (n < 0.24), "rock4")
    m.fill((Z < 1) & (Z > 0.5) & ((np.abs(X + 7.75) < 0.3) | (np.abs(Y + 7.75) < 0.3)), "hdeck2")
    if k == 1:
        cyl(m, (1, 1, 0.8), 2.6, 1, "z", "steel2")
        for a in (-1, 0, 1):
            m.box(a + 0.7, -0.8, 1, a + 1.2, 2.8, 1.5, "dark")
    if k == 2:                                                   # tally marks and a stain
        for i in range(5):
            m.box(-5 + i * 1.3, -1, 0.9, -4.6 + i * 1.3, 3, 1.4, "stencil")
        m.fill((Z < 1) & (Z > 0.4) & (((X - 3) / 4) ** 2 + ((Y + 4) / 2.4) ** 2 + (n - 0.5) < 0.8), "grime")
    if k == 3:
        m.box(-8, -7.6, 0.5, 8, -6.2, 1, "war_red2")
    return m


def plate(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "gunmetal2")
    a = (np.floor(X + 8) + np.floor(Y + 8)) % 4
    m.fill((Z >= 1) & (Z < 1.5) & (np.mod(X + 8, 2) < 1.1) & (np.mod(Y + 8, 2) < 0.6) & (a < 2), "gunmetal")
    n = V.noise3(m.g.shape, 7, 71 + k)
    if k:
        m.fill((Z < 1) & (Z > 0.4) & ((X / 7) ** 2 + (Y / 6) ** 2 + (n - 0.5) * 2.6 < 0.62), ("rusty", "grime")[k - 1])
    if k == 2:
        m.fill((Z < 1) & (Z > 0.4) & ((X / 6) ** 2 + (Y / 4) ** 2 + (n - 0.5) * 1.4 < 0.7), "liq_puddle")
    return m


def post(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "st_slate")
    m.block(-7.5, -7.5, 0.5, 7.5, 7.5, 1.0, "war_gun", 1.2)
    if k == 1:
        m.box(-7, -0.4, 1, 7, 0.4, 1.4, "neon_cyan2")
    if k == 2:
        m.block(-4, -4, 1, 4, 4, 1.5, "war_gun2", 1)
        for x in (-2.4, 0, 2.4):
            m.box(x - 0.4, -3, 1.5, x + 0.4, 3, 1.9, "steel2")
    return m


def bridge(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "hdeck")
    m.block(-7.7, -7.7, 0.5, 7.7, 7.7, 1.2, "deck" if k == 0 else "hdeck3", 0.8)
    if k == 1:
        m.block(-5, -5, 1, 5, 5, 1.4, "corv_navy2", 1)
    return m


def cellfloor(k):
    m = flat()
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 5, 131 + k)
    m.fill(Z < 1, "rock3")
    m.fill((Z < 1) & (Z > 0.5) & (n > 0.6), "ter_basalt")
    m.fill((Z < 1) & (Z > 0.5) & (n < 0.2), "grime")
    if k == 1:
        for _ in range(3):
            m.box(-3, -2, 1, 1, 0.6, 1.4, "fabric_oat2")
    return m


def duct(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 0.5, "dark")
    for y in (-5.5, -1, 4):
        m.bar((-8, y, 0.4), (8, y, 0.4), 0.7, ("pipe", "copper", "teal2")[int(y) % 3])
    for x in np.arange(-8, 8, 2):
        m.box(x, -8, 0.9, x + 0.6, 8, 1.5, "steel2")
    for y in (-8, 0):
        m.box(-8, y, 0.9, 8, y + 0.7, 1.6, "gunmetal")
    if k == 1:
        m.block(-3, -5, 1, 4, 3, 1.8, "hdeck2", 0.6)
    return m


also("deck", deck, 4)
also("block", block, 4)
also("plate", plate, 3)
also("post", post, 3)
also("bridge", bridge, 2)
also("cell", cellfloor, 2)
also("duct", duct, 2)

# -------------------------------------------------------------------- walls


def wall(kind, k, low):
    """A whole tile of wall: its south face is what you see."""
    h = 7 if low else H
    m = V.Model(16, 18, h + 3)
    X, Y, Z = grid(m)
    body, dado, cap, trim = {"block": ("atlas_cream2", "atlas_green2", "hdeck3", "stencil"), "steel": ("gunmetal", "opt_iron2", "gunmetal", "opt_yellow2"),
                             "post": ("war_gun", "corv_navy2", "war_gun2", "neon_cyan2")}[kind]
    m.box(-8, -7, 0, 8, 8, h, body)
    m.box(-8, -7.5, h - 1.4, 8, 8, h, cap)
    n = V.noise3(m.g.shape, 7, 7 * k + len(kind))
    m.fill((Z > h - 1) & (Z < h) & (n > 0.64), "grime")
    m.box(-8, -7.5, h - 1, 8, -6.7, h, "steel2")
    if low:
        if k == 0:
            m.g[m.g == V.M["grime"]] = V.M[cap]
        m.box(-8, -7.5, 0, 8, -7, h - 1.4, dado)
        m.soft = False
        return m
    m.box(-8, -7.5, 0, 8, -6.9, 9.4, dado)
    m.box(-8, -7.8, 9.4, 8, -6.9, 10.2, trim)
    m.box(-8, -8, 0, 8, -7, 1.6, "dark")
    m.fill((Y < -6.8) & (Z > 1.6) & (Z < 9) & (n > 0.7) & (m.g > 0), "grime")
    m.fill((Y < -6.4) & (Z > 11) & (Z < h - 2) & (n > 0.74) & (m.g > 0), "ivory2" if kind == "block" else "rust_streak" if kind == "steel" else "war_gun2")
    m.box(-8, -7.4, 0, -7.5, -6.6, h - 1.4, "gunmetal2")
    if k == 1:                                                   # pipes and a valve
        for z, c in ((13, "copper"), (15.6, "pipe")):
            m.bar((-8, -8, z), (8, -8, z), 0.9, c)
        for x in (-4, 5):
            m.box(x, -8.8, 11.6, x + 1, -7, 17, "steel2")
    if k == 2:                                                   # a caged lamp
        m.block(-2.6, -8.6, 13, 2.6, -7, 17.4, "gunmetal2", 0.6)
        m.box(-1.9, -9, 13.8, 1.9, -8.2, 16.6, "lamp_amber" if kind != "post" else "lamp_blue")
        for x in (-1.2, 0.2, 1.6):
            m.box(x, -9, 13.4, x + 0.4, -8.8, 17, "steel2")
    if k == 3:                                                   # a speaker and a camera
        m.block(-5, -8.8, 14, -0.6, -7, 19, "ivory2", 0.8)
        for z in np.arange(15, 18.5, 1.2):
            m.box(-4.2, -9, z, -1.4, -8.8, z + 0.6, "dark")
        m.bar((4, -7, 18), (4, -9, 17), 0.6, "steel2")
        m.block(3, -9, 15.4, 5.4, -7.6, 17.2, "white2", 0.4)
        m.dot(4.2, -9, 16.2, "lamp_red", 0.6)
    if k == 4:                                                   # a stencilled board
        m.box(-6, -7.9, 12, 6, -7.2, 19, "steel2")
        m.box(-5.4, -8.2, 12.6, 5.4, -7.8, 18.4, "dark")
        for z, w in ((17, 8), (15.4, 9), (13.8, 6)):
            m.box(-4.6, -8.5, z, -4.6 + w, -8.2, z + 0.7, "stencil")
    m.soft = False
    return m


for _w in ("block", "steel", "post"):
    also("wall_" + _w, lambda k, w=_w: wall(w, k, False), 5)
    also("wall_%s_low" % _w, lambda k, w=_w: wall(w, k, True), 3)


def hull(k):
    """The hull from above: welded plates, patched and patched again."""
    m = flat(8)
    X, Y, Z = grid(m)
    rnd = random.Random(400 + k)
    n = V.noise3(m.g.shape, 9, 200 + k)
    m.fill(Z < 1, "opt_iron2")
    x = -8.0
    while x < 8:
        w = rnd.choice((4, 5.5, 8))
        y = -8.0
        while y < 8:
            d = rnd.choice((4, 8, 5))
            m.box(x + 0.3, y + 0.3, 1, min(8, x + w), min(8, y + d), 1 + rnd.choice((0.5, 0.5, 1)), rnd.choice(("opt_iron", "gunmetal2", "opt_iron", "war_gun")))
            y += d
        x += w
    m.fill((Z > 0.5) & (Z < 2) & (m.g > 0) & (n > 0.68), "rusty")
    m.fill((Z > 0.5) & (Z < 2) & (m.g > 0) & (n < 0.2), "soot")
    if k == 1:
        m.block(-5, -4, 1, 5, 4, 3.4, "gunmetal", 0.8)
        for a in np.arange(-4, 4, 1.4):
            m.box(a, -3.2, 3.4, a + 0.7, 3.2, 4, "dark")
    if k == 2:
        m.bar((-8, 2, 2.4), (8, 2, 2.4), 1.2, "pipe")
        m.bar((-8, -1.4, 2), (8, -1.4, 2), 0.8, "copper")
        m.box(-1, -3, 1, 0.4, 4, 4.2, "steel2")
    if k == 3:
        m.block(-6, -6, 1, 6, 6, 2.2, "ochre2", 1)
        for a in (-5, 0, 5):
            for b in (-5, 5):
                m.dot(a, b, 2.4, "steel", 0.6)
    if k == 4:
        cyl(m, (0, 0, 2.4), 3, 3, "z", "gunmetal")
        cyl(m, (0, 0, 4), 1.6, 1, "z", "lamp_red_dim")
    return m


also("hull", hull, 5)


def side(k):
    """The flank: ribs and plates bending in under the ship."""
    Hh = 56
    m = V.Model(16, 14, Hh)
    X, Y, Z = grid(m)
    curve = np.clip((30 - Z) / 30.0, 0, 1) ** 2 * 9              # it tucks under
    n = V.noise3(m.g.shape, 9, 90 + k)
    m.fill((Y > -6 + curve) & (Y < -1 + curve), "opt_iron")
    m.fill((Y > -6 + curve) & (Y < -1 + curve) & (np.mod(Z, 14) < 0.8), "dark")
    m.fill((Y > -6.8 + curve) & (Y < -4 + curve) & (np.abs(X + 7) < 1), "gunmetal")
    m.fill((Y > -6.2 + curve) & (Y < -5 + curve) & (n > 0.66) & (m.g > 0), "rusty")
    m.fill((Y > -6.2 + curve) & (Y < -5 + curve) & (n < 0.24) & (m.g > 0), "opt_iron2")
    if k == 1:
        for x in (-4, 2.4):
            m.box(x, -6.6, 40, x + 3.4, -5, 44, "gunmetal2")
            m.box(x + 0.5, -6.9, 40.8, x + 2.9, -6.2, 43.2, "window")
    if k == 2:
        m.box(-8, -6.5, 46, 8, -5.6, 49, "opt_yellow2")
        for x in np.arange(-8, 8, 4):
            m.box(x, -6.8, 46, x + 2, -6.2, 49, "hazard_k")
    m.soft = False
    return m


also("side", side, 3)

# ------------------------------------------------------------ bars and gates


@model("bars")
def bars():
    return cell_front(False)


@model("bars_open")
def bars_open():
    return cell_front(True)


def cell_front(opened):
    """Three tiles of bars, a sliding door in the middle, its lock beside it."""
    m = V.Model(50, 6, 24)
    m.box(-24, -1.4, 0, 24, 1.4, 1.2, "gunmetal2")
    m.box(-24, -1.6, 19, 24, 1.6, 21, "steel2")
    m.box(-24, -2, 21, 24, 0.4, 22, "opt_yellow2")
    for x in (-24, 22):
        m.box(x, -2, 0, x + 2, 2, 22, "gunmetal")
    door = (-7.5, 7.5)
    for x in np.arange(-21, 21.5, 2.3):
        if not (door[0] - 0.4 < x < door[1] + 0.4):
            m.bar((x, 0, 1), (x, 0, 19), 0.55, "bare_metal")
    s = 14.0 if opened else 0.0
    for x in np.arange(door[0], door[1] + 0.1, 2.5):
        m.bar((x + s, -0.9, 1), (x + s, -0.9, 19), 0.6, "steel")
    for z in (6, 13):
        m.box(door[0] + s, -1.6, z, door[1] + s, -0.4, z + 0.9, "steel2")
    for x in door:
        m.box(x + s - 0.6, -1.7, 1, x + s + 0.6, -0.2, 19, "ochre2" if not opened else "gunmetal")
    m.block(9.4 if not opened else -12.4, -2.6, 8, 12.4 if not opened else -9.4, -0.4, 13, "war_gun2", 0.5)
    m.box(10.2 if not opened else -11.6, -2.9, 10.2, 11.6 if not opened else -10.2, -2.5, 11.8, "lamp_red" if not opened else "lamp_green")
    m.soft = False
    return m


@model("gate")
def gate():
    """One tile (running north to south) of the gate that drops across the spine."""
    m = V.Model(6, 16, 30)
    for y in np.arange(-7, 8, 2.0):
        m.bar((0, y, 1.4), (0, y, 27), 0.75, "steel")
        m.bar((0, y, 0), (0, y, 1.6), 0.2, "steel", r2=0.75)
    for z in (5, 14, 23):
        m.box(-1.2, -8, z, 1.2, 8, z + 1.6, "gunmetal")
    m.box(-1.5, -8, 25.4, 1.5, 8, 28, "opt_yellow2")
    for y in np.arange(-8, 8, 4):
        m.box(-1.7, y, 25.4, 1.7, y + 2, 28, "hazard_k")
    m.soft = False
    m.extra["true_shade"] = True
    return m


@model("slot")
def slot():
    m = flat()
    m.box(-8, -8, 0, 8, 8, 1, "hdeck2")
    for y in np.arange(-8, 8, 4):
        for x in (-5, 2.6):
            m.box(x, y, 0.5, x + 2.4, y + 2, 1.2, "opt_yellow")
            m.box(x, y + 2, 0.5, x + 2.4, y + 4, 1.2, "hazard_k")
    m.box(-1.6, -8, 0.5, 1.6, 8, 1.2, 0)
    m.box(-1.6, -8, 0, 1.6, 8, 0.6, "dark")
    return m


@model("crank")
def crank():
    """The wheel that winds a gate back up, on its box against the wall."""
    m = V.Model(20, 12, 28)
    m.block(-6, -1, 0, 6, 5, 20, "gunmetal2", 0.8)
    m.block(-5, -1.6, 2, 5, 0, 18, "opt_yellow2", 0.6)
    X, Y, Z = grid(m)
    r = np.hypot(X, Z - 11)
    m.fill((np.abs(Y + 3.2) < 0.8) & (np.abs(r - 5.4) < 0.9), "war_red")
    for a in range(3):
        c, s = np.cos(a * np.pi / 3), np.sin(a * np.pi / 3)
        m.bar((-5.4 * c, -3.2, 11 - 5.4 * s), (5.4 * c, -3.2, 11 + 5.4 * s), 0.6, "war_red2")
    m.bar((0, -4, 11), (0, 0, 11), 1.2, "steel")
    m.bar((-3, 2, 20), (-3, 2, 27), 0.7, "steel2")
    m.bar((3, 2, 20), (3, 2, 27), 0.7, "steel2")
    return m


# --------------------------------------------------------- what is in a cell


@model("bunk")
def bunk():
    m = V.Model(14, 34, 22)
    for z, c in ((4, "fabric_oat2"), (14, "steel2")):
        m.box(-5, -14, z, 5, 14, z + 1, "gunmetal")
        m.block(-4.5, -13.4, z + 1, 4.5, 13.4, z + 2.6, "st_belly2" if z == 4 else "ter_conc2", 1.4)
        m.block(-3.8, 8.6, z + 2.4, 3.8, 12.8, z + 3.8, "white2", 1.2)
        m.block(-4.6, -13.2, z + 2, 4.6, 1, z + 3.2, c if z == 4 else "ochre2", 1)
    for x in (-5, 4.4):
        for y in (-14, 13.4):
            m.box(x, y, 0, x + 0.8, y + 0.8, 20, "steel2")
    m.soft = False
    return m


@model("pan")
def pan():
    """Steel pan and basin in one."""
    m = V.Model(14, 12, 16)
    m.block(-4, 1, 0, 4, 5, 14, "bare_metal", 0.8)
    m.block(-3, -4, 0, 3, 2, 5, "steel", 1.8)
    X, Y, Z = grid(m)
    m.fill((X ** 2 + (Y + 1.2) ** 2 < 3.6) & (Z > 4), "liq_puddle")
    m.block(-3, -0.6, 8, 3, 2, 10.6, "steel", 1)
    m.box(-2, 0, 9.8, 2, 1.4, 10.8, "dark")
    m.box(-3, 0.6, 11.4, 3, 1.2, 13.6, "glass")
    return m


# ------------------------------------------------------------ the watch post


@model("tower")
def tower():
    """The column in the middle: a round glass room on a ribbed trunk."""
    m = V.Model(64, 64, 64)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    ang = np.arctan2(Y, X)
    m.fill((r < 20) & (Z < 2), "war_gun2")
    m.fill((np.abs(r - 19) < 0.8) & (Z >= 2) & (Z < 2.6), "neon_cyan2")
    trunk = 9 + 5 * np.clip((10 - Z) / 10, 0, 1) ** 2 + 8 * np.clip((Z - 22) / 14, 0, 1) ** 2
    m.fill((r < trunk) & (Z < 37), "war_gun")
    m.fill((r < trunk + 1) & (r > trunk - 2) & (Z < 37) & (np.mod(ang * 12 / (2 * np.pi), 1) < 0.24), "steel2")
    m.fill((r < trunk + 0.4) & (np.abs(Z - 13) < 0.6), "neon_cyan")
    m.fill((r < 20) & (Z >= 36) & (Z < 39), "gunmetal2")
    m.fill((r < 20.6) & (np.abs(Z - 37.5) < 0.8), "steel2")
    m.fill((r < 18.4) & (Z >= 39) & (Z < 50), "glass")
    m.fill((r < 16.6) & (Z >= 39) & (Z < 50), "neon_cyan2")
    m.fill((np.abs(r - 18.4) < 0.9) & (Z >= 39) & (Z < 50) & (np.mod(ang * 12 / (2 * np.pi), 1) < 0.12), "steel2")
    m.fill((r < 20) & (Z >= 50) & (Z < 53), "war_gun2")
    m.fill((r < 20 - (Z - 53) * 2.4) & (Z >= 53) & (Z < 57), "gunmetal")
    m.fill((r < 5) & (Z >= 56) & (Z < 59), "steel2")
    for a in range(6):
        c, s = np.cos(a * np.pi / 3 + 0.3), np.sin(a * np.pi / 3 + 0.3)
        m.bar((12 * c, 12 * s, 53), (8 * c, 8 * s, 57), 0.6, "pipe")
    # the door at its foot
    m.box(-5, -15, 0, 5, -8, 14, "gunmetal2")
    m.box(-3.6, -15.5, 1, 3.6, -14.6, 12.4, "opt_iron")
    m.box(1.6, -15.8, 6, 2.6, -15.3, 7.4, "lamp_red")
    return m


@model("eye")
def eye():
    """The lamp: faces +x and turns."""
    m = V.Model(30, 22, 18)
    m.block(-6, -7, 2, 3, 7, 13, "gunmetal2", 2)
    cyl(m, (5, 0, 8), 6.4, 6, "x", "steel2")
    cyl(m, (8.2, 0, 8), 5.4, 1, "x", "lamp_white")
    cyl(m, (-1, 0, 1), 4, 2, "z", "gunmetal")
    for z in np.arange(3.5, 12, 1.8):
        m.box(-6.6, -5, z, -5.6, 5, z + 0.9, "dark")
    for y in (-7.6, 7):
        m.box(-3, y, 1, 1, y + 0.8, 9, "opt_yellow2")
    return m


def breaker(on):
    m = V.Model(34, 14, 32)
    m.block(-14, -1, 0, 14, 5, 27, "gunmetal2", 1)
    m.box(-13, -1.6, 1, 13, -0.6, 26, "opt_iron")
    for x in (-10.4, -2.6, 5.2):
        m.sink(x, x + 5.6, 5, 23, -1.6, 1.4, "dark")
        z = 17 if on else 8
        m.bar((x + 2.8, -0.4, 14), (x + 2.8, -4.4, z), 0.9, "steel")
        m.dot(x + 2.8, -4.6, z, "war_red", 1.7)
        m.box(x + 1.6, -1.4, 24, x + 4, -1.9, 25, "lamp_green" if on else "lamp_red_dim")
        m.box(x + 1.6, -2.1, 23.8, x + 4, -1.5, 25.2, "lamp_green" if on else "lamp_red_dim")
    for x in (-11, -4, 4, 11):
        m.bar((x, 2, 26), (x, 2, 31), 1.1, ("copper", "pipe", "pipe", "copper")[int(abs(x)) % 4])
    m.box(-13, -1.9, 1.6, 13, -1.4, 3.8, "hazard")
    for x in np.arange(-13, 13, 4):
        m.box(x, -2.1, 1.6, x + 2, -1.4, 3.8, "hazard_k")
    return m


model("breaker")(lambda: breaker(True))
model("breaker_off")(lambda: breaker(False))


# --------------------------------------------------------- the warden's side


@model("console")
def console():
    """The warden's desk: a horseshoe of screens and three great levers."""
    m = V.Model(74, 36, 30)
    X, Y, Z = grid(m)
    r = np.hypot(X / 34.0, (Y + 6) / 20.0)
    ring = (r < 1) & (r > 0.62) & (Y > -8)
    m.col(ring[:, :, 0], 0, 13, "war_gun")
    m.col(ring[:, :, 0], 13, 14.4, "steel2")
    lip = (r < 0.99) & (r > 0.92) & (Y > -8)
    m.col(lip[:, :, 0], 14, 16, "gunmetal2")
    for a in np.linspace(0.16, 0.84, 6):
        c, s = np.cos(a * np.pi), np.sin(a * np.pi)
        x, y = 28 * c, -6 + 15.6 * s
        m.box(x - 5, y, 14.4, x + 5, y + 1.6, 24, "gunmetal2")
        m.box(x - 4.3, y - 0.5, 15.4, x + 4.3, y + 0.2, 23.2, "cyan_dim" if int(a * 100) % 2 else "neon_cyan2")
        for k in range(3):
            m.box(x - 3.6, y - 0.9, 16.6 + k * 2, x - 3.6 + 2.4 + (k * 37 + int(a * 50)) % 5, y - 0.4, 17.4 + k * 2, "neon_cyan" if k != 1 else "neon_amber")
    for i, col in enumerate(("neon_amber", "neon_cyan", "neon_red")):
        x = (i - 1) * 12.0
        m.block(x - 3.4, -7.6 + 12.6, 0, x + 3.4, 11.6, 15, "opt_iron2", 0.6) if i == 1 else None
        m.bar((x, 9.5 if i == 1 else 6.0, 13), (x, 5.5 if i == 1 else 2.4, 20), 0.9, "steel")
        m.dot(x, 5.3 if i == 1 else 2.2, 20.4, "war_red", 1.8)
        m.dot(x + 3, 8 if i == 1 else 4.4, 14.6, col, 1.1)
    return m


@model("screens")
def screens():
    """A wall of screens: one for every wing."""
    m = V.Model(62, 9, 34)
    m.box(-29, -1, 3, 29, 3, 32, "gunmetal2")
    rnd = random.Random(6)
    for i in range(3):
        for j in range(2):
            x, z = -27.6 + i * 18.8, 5 + j * 13.4
            m.box(x, -1.8, z, x + 17.2, -0.8, z + 12, "dark")
            m.box(x + 0.8, -2.1, z + 0.8, x + 16.4, -1.7, z + 11.2, "cyan_dim")
            for q in range(5):                                   # a wing on camera: a curve of cells
                m.box(x + 2 + q * 2.8, -2.4, z + 2 + q * 1.3, x + 4 + q * 2.8, -2, z + 3.6 + q * 1.3, rnd.choice(("neon_cyan", "neon_cyan", "neon_amber")))
            m.box(x + 13.6, -2.4, z + 9.4, x + 15, -2, z + 10.6, "neon_red")
    m.soft = False
    return m


@model("desk")
def desk():
    m = V.Model(46, 22, 22)
    m.block(-20, -7, 0, 20, 7, 10, "war_gun", 1)
    m.block(-21, -8, 10, 21, 8, 11.4, "steel2", 1.4)
    m.box(-18, -7.4, 2, -8, -6.8, 8, "gunmetal2")
    m.box(6, -7.4, 2, 18, -6.8, 8, "gunmetal2")
    for x in (-13, 4):
        m.box(x, 2, 11.4, x + 9, 3.4, 19, "gunmetal2")
        m.box(x + 0.7, 1.6, 12.4, x + 8.3, 2.1, 18.2, "neon_cyan2")
        m.box(x + 1.6, 1.3, 14, x + 5, 1.7, 14.8, "neon_cyan")
    cyl(m, (16.4, -2, 12.6), 1.5, 2.6, "z", "white2")
    m.box(-4, -5, 11.4, 2, -1, 11.9, "stencil")
    m.bar((-17, 4, 11), (-17, 4, 17), 0.5, "steel")
    m.dot(-17, 3, 17.4, "lamp_amber", 1.2)
    return m


@model("rack")
def rack():
    """Riot shields, batons and helmets behind a grille."""
    m = V.Model(44, 12, 32)
    m.block(-20, 1, 0, 20, 5, 29, "gunmetal2", 0.6)
    m.box(-20, -4, 0, 20, 2, 2, "gunmetal")
    m.box(-20, -3, 28, 20, 5, 30, "steel2")
    for x in (-15, -5.4, 4.2):
        m.block(x - 4, -1.4, 3, x + 4, 0, 21, "st_slate", 1.6)
        m.block(x - 3, -1.8, 13, x + 3, -1, 18.4, "glass", 0.8)
        m.box(x - 3, -1.9, 7.4, x + 3, -1.3, 9.6, "stencil")
    for i in range(4):
        m.bar((11 + i * 2.2, -0.6, 4), (11 + i * 2.2, -0.6, 17), 0.6, "dark")
    for x in (-15, -5.4, 4.2, 14):
        m.dot(x, 0, 24.6, "war_gun", 2.7)
        m.box(x - 1.8, -2.8, 23.6, x + 1.8, -1.6, 25.4, "glass")
    return m


@model("mess")
def mess():
    """A steel table with its stools welded on."""
    m = V.Model(56, 34, 14)
    m.block(-22, -5, 9.6, 22, 5, 11, "bare_metal", 1.6)
    m.bar((-14, 0, 0), (-14, 0, 10), 1.4, "steel2")
    m.bar((14, 0, 0), (14, 0, 10), 1.4, "steel2")
    for x in (-15, 0, 15):
        for y in (-12, 12):
            m.bar((x, 0, 3), (x, y, 3), 0.8, "gunmetal")
            m.bar((x, y, 0), (x, y, 5.4), 0.9, "gunmetal")
            cyl(m, (x, y, 6), 3.4, 1.4, "z", "ochre2")
    m.block(-9, -3, 11, -3, 2, 11.8, "steel", 0.8)
    m.dot(-7, 0, 12, "fabric_oat", 1.3)
    m.dot(8, 1, 12, "white2", 1.1)
    m.block(11, -3, 11, 17, 2, 11.8, "steel", 0.8)
    return m


@model("trolley")
def trolley():
    m = V.Model(26, 16, 24)
    for z in (4, 11, 18):
        m.block(-10, -5, z, 10, 5, z + 1, "steel", 1)
        for x in (-7, -1, 5):
            if (z, x) != (18, -1):
                m.block(x - 2, -3.6, z + 1, x + 2, 3.6, z + 2.4, "bare_metal" if z != 18 else "atlas_cream2", 0.8)
    for x in (-10, 9.4):
        for y in (-5, 4.4):
            m.box(x, y, 2, x + 0.7, y + 0.7, 21, "steel2")
            m.dot(x, y, 1.2, "dark", 1.3)
    m.bar((-10, -5, 21), (-10, 5, 21), 0.6, "steel2")
    return m


@model("laundry")
def laundry():
    m = V.Model(26, 20, 20)
    m.block(-10, -7, 3, 10, 7, 13, "fabric_oat2", 1.6)
    m.block(-9, -6, 8, 9, 6, 13.5, 0, 1.4)
    rnd = random.Random(8)
    for _ in range(15):
        m.dot(rnd.uniform(-7, 7), rnd.uniform(-4, 4), rnd.uniform(9, 13), rnd.choice(("orange", "orange", "orange2", "white2")), rnd.uniform(2, 3))
    for x in (-10.4, 9.8):
        m.bar((x, -7, 13), (x, 7, 13), 0.7, "steel2")
    for x in (-8, 8):
        for y in (-5, 5):
            m.dot(x, y, 1.4, "dark", 1.5)
    return m


@model("engine")
def engine():
    """The hulk's own drive, most of it cold: a barrel, coils, one lit throat."""
    m = V.Model(84, 46, 44)
    X, Y, Z = grid(m)
    m.block(-36, -15, 0, 36, 15, 5, "opt_iron2", 2)
    r = np.hypot(Y, Z - 20)
    m.fill((r < 14) & (np.abs(X) < 34), "opt_iron")
    m.fill((r < 15.6) & (np.abs(X) < 34) & (np.mod(X + 34, 11) < 3), "gunmetal2")
    m.fill((r < 16.2) & (np.abs(X + 6) < 5), "copper")
    m.fill((r < 16.8) & (np.abs(X + 6) < 5) & (np.mod(X, 1.5) < 0.7), "brass")
    m.fill((r < 11) & (X < -33) & (X > -36), "steel2")
    n = V.noise3(m.g.shape, 9, 5)
    m.fill((m.g == V.M["opt_iron"]) & (n > 0.66), "rusty")
    m.box(9, -16.4, 14, 29, -12, 25, "gunmetal2")                # the inspection window
    m.box(11, -17, 16, 27, -15, 23, "furnace")
    for x in (14, 19, 24):
        m.box(x, -17.6, 15.6, x + 0.8, -16.6, 23.4, "steel2")
    for x in (-26, 25):
        m.bar((x, 3, 32), (x, 3, 42), 2.6, "pipe")
        m.bar((x, 3, 40), (x, 16, 42), 2.2, "pipe")
    m.box(-30, -16, 6, -18, -13, 13, "opt_yellow2")
    m.dot(-27, -16.4, 10, "lamp_green", 1.1)
    m.dot(-23, -16.4, 10, "lamp_red", 1.1)
    return m


@model("tank")
def tank():
    m = V.Model(30, 26, 44)
    cyl(m, (0, 0, 21), 11, 34, "z", "atlas_green2")
    X, Y, Z = grid(m)
    m.fill((X ** 2 + Y ** 2 + ((Z - 38) * 1.8) ** 2 < 121) & (Z > 37), "atlas_green")
    for z in (8, 20, 32):
        cyl(m, (0, 0, z), 11.6, 1.6, "z", "steel2")
    m.box(-4, -12, 22, 4, -10.6, 30, "stencil")
    m.box(-3, -12.4, 24, 3, -11.8, 25.2, "dark")
    m.box(-3, -12.4, 27, 1.4, -11.8, 28.2, "dark")
    m.bar((9, -7, 2), (9, -7, 40), 0.9, "pipe")
    for a in (-8, 8):
        m.box(a - 1, -9, 0, a + 1, 9, 5, "gunmetal2")
    return m


# ------------------------------------------------------------------- a riot


@model("barricade")
def barricade():
    """Bunks, mattresses and a door, thrown down in a heap."""
    m = V.Model(62, 28, 26)
    m.bar((-26, 4, 2), (-8, -2, 18), 1, "steel2")
    m.bar((-24, -5, 2), (4, 3, 20), 1, "steel2")
    X, Y, Z = grid(m)
    for (cx, cy, tilt, c) in ((-13, 0, 0.42, "st_belly2"), (6, 3, -0.5, "ter_conc2"), (17, -3, 0.3, "fabric_oat2")):
        u = X - cx
        w = Z - 8 - u * tilt
        m.fill((np.abs(u) < 11) & (np.abs(Y - cy) < 6) & (np.abs(w) < 1.8) & (Z > 0.4), c)
        m.fill((np.abs(u) < 11) & (np.abs(Y - cy) < 6) & (np.abs(w) < 1.8) & (Z > 0.4) & (np.mod(u + 40, 5) < 0.6), "gunmetal")
    for i, x in enumerate(np.arange(-27, 27, 7.4)):
        m.block(x, -10 + (i % 3) * 2, 0, x + 6.6, -2, 5 + (i * 5) % 7, ("ochre2", "opt_iron", "bark", "gunmetal2")[i % 4], 0.8)
    m.box(18, 3, 0, 27, 5, 21, "atlas_green2")
    m.box(19, 2.4, 13, 26, 3.2, 18, "bare_metal")
    m.bar((-2, -8, 1), (10, 2, 21), 0.9, "bare_metal")
    return m


@model("drumfire")
def drumfire():
    m = V.Model(16, 16, 22)
    cyl(m, (0, 0, 7), 5, 14, "z", "rusty")
    cyl(m, (0, 0, 12), 4, 6, "z", 0)
    cyl(m, (0, 0, 9), 4, 1, "z", "fire_deep")
    for z in (3, 10):
        cyl(m, (0, 0, z), 5.5, 1, "z", "opt_iron2")
    cyl(m, (0, 0, 12), 4, 8, "z", 0)
    rnd = random.Random(2)
    for _ in range(16):
        x, y = rnd.uniform(-3, 3), rnd.uniform(-3, 3)
        z = 20.5 - (abs(x) + abs(y)) * 1.3 - rnd.uniform(0, 3)
        m.bar((x, y, 9), (x * 0.5, y * 0.5, z), 1.1, rnd.choice(("fire_orange", "fire_yellow", "fire_deep")), r2=0.4)
    return m


@model("sheet")
def sheet():
    """A bedsheet over the rail, painted by hand."""
    m = V.Model(46, 5, 26)
    X, Y, Z = grid(m)
    wave = 0.7 * np.sin(X * 0.5)
    m.fill((np.abs(X) < 20) & (np.abs(Y - wave) < 0.5) & (Z > 4 + np.abs(np.sin(X * 0.4)) * 1.5) & (Z < 23), "fabric_oat")
    m.box(-22, -0.6, 23, 22, 0.8, 24, "steel2")
    s = {"N": ["10001", "11001", "10101", "10011", "10001"], "O": ["01110", "10001", "10001", "10001", "01110"], "M": ["10001", "11011", "10101", "10001", "10001"],
         "R": ["11110", "10001", "11110", "10010", "10001"], "E": ["11111", "10000", "11110", "10000", "11111"]}
    for i, c in enumerate("NOMORE"):
        x0 = -19.4 + i * 6.0 + (3.4 if i > 1 else 0)
        for r, row in enumerate(s[c]):
            for q, b in enumerate(row):
                if b == "1":
                    x, z = x0 + q, 17.6 - r * 1.5
                    m.box(x, 0.7 * np.sin(x * 0.5) - 1.2, z, x + 1, 0.7 * np.sin(x * 0.5) - 0.2, z + 1.5, "war_red")
    m.soft = False
    return m


@model("hatch")
def hatch():
    """The hole you cut in the hull: hot at the rim, your ladder in it."""
    m = V.Model(40, 40, 8)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y) + V.noise3(m.g.shape, 7, 3) * 2.4
    m.fill((r < 18) & (Z < 1.6), "opt_iron2")
    m.fill((r < 16) & (Z < 2.4), "gunmetal2")
    m.fill((r < 14.4) & (Z > 1) & (Z < 3), "ember")
    m.fill((r < 13.4), 0)
    m.fill((r < 13.6) & (Z < 0.6), "dark")
    for x in (-4, 4):
        m.bar((x, 6, 0.6), (x, 6, 7.4), 0.8, "opt_yellow")
        m.bar((x, 6, 7.4), (x, 11, 7.4), 0.8, "opt_yellow")
    for y in (-6, -2, 2, 6):
        m.bar((-4, y, 0.8), (4, y, 0.8), 0.7, "steel")
    m.dot(-10, -9, 1.6, "lamp_green", 1.2)
    m.dot(10, -9, 1.6, "lamp_green", 1.2)
    return m


# -------------------------------------------------------------- from space


@model("ship")
def ship():
    """The whole hulk, nose to +x: the outline is the plan inside it."""
    m = V.Model(260, 124, 56)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 11, 9)
    z0 = 26.0

    def blob(cx, cy, rx, ry, rz, mat):
        m.fill(((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2 + ((Z - z0) / rz) ** 2 < 1, mat)

    blob(-98, 0, 25, 24, 19, "opt_iron2")
    # fins, swept back
    for s in (-1, 1):
        for zz, t in ((0, 2.6),):
            f = (Y * s > 12) & (Y * s < 50) & (X > -124 + (Y * s - 12) * 0.1) & (X < -88 - (Y * s - 12) * 0.62) & (np.abs(Z - z0) < t)
            m.fill(f, "opt_iron")
            m.fill(f & (X > -92 - (Y * s - 12) * 0.62), "opt_yellow2")
    # the spine
    m.fill((np.abs(X + 14) < 78) & (np.abs(Y) < 10) & (np.abs(Z - z0) < 11), "opt_iron")
    m.fill((np.abs(X + 14) < 78) & (np.abs(Y) < 6) & (Z > z0 + 10) & (Z < z0 + 14), "gunmetal2")
    m.fill((np.abs(X + 14) < 78) & (np.abs(Y) < 6.6) & (Z > z0 + 10) & (Z < z0 + 14.6) & (np.mod(X, 13) < 2), "steel2")
    # six wings: a quarter circle each, with the cells standing up along the outside
    for x0 in (-68, -34, 0):
        for s in (-1, 1):
            u = np.clip((X - x0) / 32.0, 0, 1)
            mid = 10 + 26 * np.sqrt(u)
            on = (X >= x0) & (X <= x0 + 31)
            m.fill(on & (np.abs(Y * s - mid) < 6.4) & (np.abs(Z - z0) < 8), "opt_iron2")
            m.fill(on & (Y * s - mid > 3) & (Y * s - mid < 10) & (np.abs(Z - z0 - 1) < 10), "gunmetal")
            m.fill(on & (Y * s - mid > 4) & (Y * s - mid < 10.6) & (Z > z0 + 1) & (Z < z0 + 4) & (np.mod(X - x0, 8) < 4), "window")
            m.fill(on & (Y * s < mid) & (Y * s > 8) & (np.abs(Z - z0) < 5), "opt_iron2")
            m.fill(on & (np.abs(Y * s - mid) < 1.2) & (Z > z0 + 7) & (Z < z0 + 9), "opt_yellow2")
    # the two walks round the gates
    m.bar((-90, -18, z0), (-66, -46, z0), 3, "pipe")
    m.bar((-66, -47, z0), (-4, -48, z0), 3, "pipe")
    m.bar((-2, 44, z0), (32, 48, z0), 3, "pipe")
    m.bar((32, 48, z0), (58, 18, z0), 3, "pipe")
    # the watch post and its glass
    blob(64, 0, 25, 24, 17, "opt_iron")
    cyl(m, (64, 0, z0 + 15), 14, 6, "z", "gunmetal2")
    cyl(m, (64, 0, z0 + 20), 11, 6, "z", "neon_cyan2")
    cyl(m, (64, 0, z0 + 24.5), 12, 3, "z", "gunmetal")
    m.fill((np.abs(X - 92) < 8) & (np.abs(Y) < 6) & (np.abs(Z - z0) < 7), "gunmetal2")
    blob(106, 0, 18, 19, 14, "opt_iron")
    m.fill((((X - 106) / 18.6) ** 2 + (Y / 19.6) ** 2 + ((Z - z0) / 14.6) ** 2 < 1) & (X > 112) & (np.abs(Z - z0 - 4) < 2.4), "window")
    # engines, mostly cold
    for y in (-13, 0, 13):
        cyl(m, (-122, y, z0), 6, 12, "x", "gunmetal")
        cyl(m, (-127, y, z0), 4.4, 4, "x", "furnace" if y == 13 else "soot")
    g = m.g
    m.fill((g == V.M["opt_iron"]) & (n > 0.62), "rusty")
    m.fill((g == V.M["opt_iron2"]) & (n > 0.66), "rust_streak")
    m.fill((g == V.M["opt_iron"]) & (n < 0.3), "gunmetal2")
    m.fill((g == V.M["opt_iron2"]) & (np.mod(X, 17) < 0.8), "dark")
    for x, y in ((-98, 0), (-52, 40), (-18, -40), (16, 42), (64, 24), (118, 0)):
        k = np.where((np.abs(X[:, 0, 0] - x) < 0.6))[0]
        col = m.g[min(int(x + 130), 259), int(y + 62), :]
        top = np.max(np.nonzero(col)[0]) if np.any(col) else 0
        if top:
            m.dot(x, y, top + 1, "lamp_red", 1.5)
    return coarse(m)


@model("wheel")
def wheel():
    """The second ship, nose to +x: a ring of cells round an open well, with the
    watch post in the middle. Two units to a tile of the plan inside it."""
    m = V.Model(244, 136, 56)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 11, 19)
    z0 = 26.0
    cx = 4.0

    def blob(x, y, rx, ry, rz, mat):
        m.fill(((X - x) / rx) ** 2 + ((Y - y) / ry) ** 2 + ((Z - z0) / rz) ** 2 < 1, mat)

    blob(-93, 0, 23, 24, 18, "opt_iron2")
    for s in (-1, 1):                                             # fins, swept back
        f = (Y * s > 12) & (Y * s < 46) & (X > -118 + (Y * s - 12) * 0.1) & (X < -84 - (Y * s - 12) * 0.62) & (np.abs(Z - z0) < 2.6)
        m.fill(f, "opt_iron")
        m.fill(f & (X > -88 - (Y * s - 12) * 0.62), "opt_yellow2")
    m.fill((np.abs(X + 66) < 16) & (np.abs(Y) < 7) & (np.abs(Z - z0) < 9), "opt_iron")
    d = (X - cx) / 2.0
    h = 2 * (10 + 12 * np.sqrt(np.clip(1 - (d / 29.0) ** 2, 0, 1)))
    ring = np.abs(d) < 27
    lens = (((X - cx) / 72.0) ** 2 + (Y / 49.0) ** 2 < 1) & ~ring
    # the yard at the bottom of the well, lit from below
    m.fill(ring & (np.abs(Y) < h - 9) & (Z > 11) & (Z < 14), "dark")
    m.fill(ring & (np.abs(Y) < h - 9) & (Z >= 13) & (Z < 14) & (np.mod(X, 12) < 2) & (np.mod(Y, 12) < 2), "window")
    m.fill(lens & (np.abs(Z - z0) < 10), "opt_iron")
    m.fill(lens & (np.abs(Y) < 16) & (np.abs(Z - z0) < 13) & (np.abs(d) < 33), "gunmetal2")
    ay = np.abs(Y)
    m.fill(ring & (ay > h - 11) & (ay < h + 1) & (np.abs(Z - z0) < 9), "opt_iron2")
    m.fill(ring & (ay >= h) & (ay < h + 7) & (np.abs(Z - z0 - 1) < 12), "gunmetal")
    m.fill(ring & (ay >= h + 1) & (ay < h + 7.6) & (Z > z0 + 1) & (Z < z0 + 5) & (np.mod(X - cx, 8) < 4) & (np.abs(d) > 2.5), "window")
    m.fill(ring & (np.abs(ay - h + 5) < 1.2) & (Z > z0 + 8) & (Z < z0 + 10), "opt_yellow2")
    for x in (-54, -30, 30, 54):                                  # frames over the ring
        m.fill((np.abs(X - cx - x) < 1.6) & ring & (ay > h - 12) & (ay < h + 8.5) & (Z > z0) & (Z < z0 + 15), "steel2")
    m.fill((np.abs(X - cx) < 5) & (ay > h - 11) & (ay < h + 8) & (np.abs(Z - z0) < 12) , "gunmetal2")
    # bridges and catwalks over the well
    m.fill(ring & (ay < 3.4) & (np.abs(Z - z0) < 3), "steel2")
    m.fill((np.abs(X - cx) < 3) & (ay < h - 8) & (np.abs(Z - z0) < 3), "steel2")
    # the watch post and its glass
    cyl(m, (cx, 0, z0 - 6), 15, 22, "z", "opt_iron")
    cyl(m, (cx, 0, z0 + 7), 11, 7, "z", "gunmetal2")
    cyl(m, (cx, 0, z0 + 14), 9, 8, "z", "neon_cyan2")
    cyl(m, (cx, 0, z0 + 19.5), 10, 3, "z", "gunmetal")
    # the walks round the gates, outside the hull
    m.bar((-88, -18, z0), (-62, -40, z0), 3, "pipe")
    m.bar((-62, -40, z0), (-32, -57, z0), 3, "pipe")
    m.bar((-32, -57, z0), (2, -57, z0), 3, "pipe")
    m.bar((62, 26, z0), (76, 30, z0), 3, "pipe")
    m.bar((76, 30, z0), (92, 16, z0), 3, "pipe")
    # the bridge
    m.fill((np.abs(X - 78) < 9) & (np.abs(Y) < 6) & (np.abs(Z - z0) < 7), "gunmetal2")
    blob(95, 0, 18, 19, 14, "opt_iron")
    m.fill((((X - 95) / 18.6) ** 2 + (Y / 19.6) ** 2 + ((Z - z0) / 14.6) ** 2 < 1) & (X > 101) & (np.abs(Z - z0 - 4) < 2.4), "window")
    for y in (-13, 0, 13):                                        # engines, mostly cold
        cyl(m, (-113, y, z0), 6, 12, "x", "gunmetal")
        cyl(m, (-118, y, z0), 4.4, 4, "x", "furnace" if y == -13 else "soot")
    g = m.g
    m.fill((g == V.M["opt_iron"]) & (n > 0.62), "rusty")
    m.fill((g == V.M["opt_iron2"]) & (n > 0.66), "rust_streak")
    m.fill((g == V.M["opt_iron"]) & (n < 0.3), "gunmetal2")
    m.fill((g == V.M["opt_iron2"]) & (np.mod(X, 17) < 0.8), "dark")
    for x, y in ((-93, 0), (cx, 0), (cx, 46), (cx, -46), (cx - 58, 26), (cx + 58, -26), (107, 0)):
        col = m.g[min(int((x + 122) * 2), m.g.shape[0] - 1), int((y + 68) * 2), :]
        if np.any(col):
            m.dot(x, y, np.max(np.nonzero(col)[0]) / 2.0 + 1, "lamp_red", 1.5)
    return coarse(m)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith("vx_ph_" + w) or n.startswith(w) for w in want):
            MODELS[n]().export(n, **({} if n.endswith(("_ship", "_wheel")) else {"blend": False, "preview": not fast}))
            print("built", n)


if __name__ == "__main__":
    main()
