"""The storage deck of a lawful station, as you see it when you rob one
(stations/store_deck.gd, Dec 2026). A working freight store: worn floors, tall
racks, containers under a crane, a fenced cage, an office that looks over it.
"orange" and "orange2" are the owner's colour (the game tints them), so one kit
serves every station.

| Models | What |
|---|---|
| vx_sto_floor, _v2.._v6 | painted concrete: plain, worn, patched, drain, tyre marks, stencil |
| vx_sto_lane, _v2 | the same with the edge line of a truck lane along x |
| vx_sto_grate, vx_sto_cold, vx_sto_office, vx_sto_bay (_v2) | service way, cold store, office, loading bay |
| vx_sto_wall, _v2.._v6, vx_sto_wall_low, _v2, _v3 | a tile of wall |
| vx_sto_under, _v2, vx_sto_roof, _v2.._v4 | the face under the office, the station past the walls |
| vx_sto_rack_0.._3 | four tiles of racking, from nearly empty to full |
| vx_sto_chill_0, _1 | a cold rack, empty and full |
| vx_sto_box, vx_sto_box_open | a container, livery all over |
| vx_sto_beam, _trolley, _hook, _leg | the crane, two tiles of beam at a time |
| vx_sto_shutter_0.._3 | two tiles of the loading lock's shutter, shut to open |
| vx_sto_collar | the far side of the lock, with your ship's ramp in it |
| vx_sto_fence, vx_sto_fence_post, vx_sto_gate | the bonded cage |
| vx_sto_strong | shelves of sealed boxes in the cage |
| vx_sto_desk, vx_sto_board | the dock office |
| vx_sto_lift, vx_sto_lift_on | the goods lift |
| vx_sto_truck, _jack, _pallets, _drums, _sacks, _bench, _tea, _scale, _fan, _lamp | what stands about |
| vx_sto_call, vx_sto_call_on | an alarm post |
| vx_sto_hatch | the maintenance hatch, from inside |
| vx_sto_out_hatch, vx_sto_out_lock | both ways in, from space |

    python3 art/voxel/pipeline/store_deck.py [names] [--fast]
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402
from prison_ship import cyl, flat, grid  # noqa: E402

MODELS = {}
H = 23                           # a wall (34.5 world units), as on the prison ship


def model(name):
    def put(fn):
        MODELS["vx_sto_" + name] = fn
        return fn
    return put


def also(name, fn, n):
    for k in range(n):
        MODELS["vx_sto_" + name + ("" if k == 0 else "_v%d" % (k + 1))] = (lambda k=k: fn(k))


# ------------------------------------------------------------------- floors


def floor(k, lane=False):
    m = flat()
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 8, 11 + k)
    top = (Z < 1) & (Z > 0.4)
    m.fill(Z < 1, "hdeck2")
    fine = V.noise3(m.g.shape, 2.2, 90 + k)
    m.fill(top & (fine > 0.86), "deck")                          # quiet: the wear is in the variants
    m.fill(top & ((X < -7.5) | (Y < -7.5)), "deck2")
    if k == 1:                                                   # worn through to the primer
        m.fill(top & ((X / 7) ** 2 + (Y / 4.4) ** 2 + (n - 0.5) * 2.4 < 0.7), "hdeck3")
        m.fill(top & ((X / 5) ** 2 + (Y / 3) ** 2 + (n - 0.5) * 2.6 < 0.4), "grime")
    if k == 2:                                                   # a steel patch
        m.block(-6, -5, 0.6, 5, 6, 1.4, "gunmetal", 1)
        for x in (-4.8, 3.8):
            for y in (-3.8, 4.8):
                m.dot(x, y, 1.5, "steel2", 0.6)
    if k == 3:                                                   # a drain
        m.box(-8, -1.6, 0.4, 8, 1.6, 1, "dark")
        for x in np.arange(-8, 8, 1.5):
            m.box(x, -1.6, 0.8, x + 0.7, 1.6, 1.3, "steel2")
    if k == 4:                                                   # tyre marks
        for y in (-4, 3):
            m.fill(top & (np.abs(Y - y - 0.6 * np.sin(X * 0.3)) < 1.1) & (n > 0.36), "floor")
    if k == 5:                                                   # where a load stands
        for x, y in ((-6, -6), (6, -6), (-6, 6), (6, 6)):
            sx, sy = np.sign(x), np.sign(y)
            m.box(min(x, x - 4 * sx), y - 0.6, 0.5, max(x, x - 4 * sx), y + 0.6, 1, "ivory2")
            m.box(x - 0.6, min(y, y - 4 * sy), 0.5, x + 0.6, max(y, y - 4 * sy), 1, "ivory2")
    if lane:
        m.fill(top & (np.abs(Y) < 1.1) & (n < (0.8 if k == 0 else 0.6)), "ter_paint")
    return m


def grate(k):
    m = flat()
    m.box(-8, -8, 0, 8, 8, 0.5, "dark")
    for y, c in ((-5, "copper"), (0, "pipe"), (4.6, "orange2")):
        m.bar((-8, y, 0.5), (8, y, 0.5), 0.8, c)
    for x in np.arange(-8, 8, 2):
        m.box(x, -8, 0.9, x + 0.7, 8, 1.5, "steel2")
    for y in (-8, 0):
        m.box(-8, y, 0.9, 8, y + 0.8, 1.6, "gunmetal")
    if k:
        m.block(-5, -4, 1, 4, 5, 1.8, "opt_iron", 0.6)
    return m


def cold(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "ter_conc2")
    m.fill((Z < 1) & (Z > 0.4) & ((np.mod(X + 8, 8) < 0.5) | (np.mod(Y + 8, 8) < 0.5)), "hdeck3")
    # frost gathers along the joints
    n = V.noise3(m.g.shape, 3, 61 + k)
    edge = (np.minimum(np.mod(X + 8, 16), 16 - np.mod(X + 8, 16)) < 1.6) | (np.minimum(np.mod(Y + 8, 16), 16 - np.mod(Y + 8, 16)) < 1.6)
    m.fill((Z < 1) & (Z > 0.4) & edge & (n > (0.74 if k == 0 else 0.62)), "white2")
    return m


def office(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "hdeck3")
    m.box(-8, -8, 0.5, 8, -7.5, 1, "hdeck2")
    m.box(-8, -8, 0.5, -7.5, 8, 1, "hdeck2")
    m.fill((Z < 1) & (Z > 0.4) & (V.noise3(m.g.shape, 2, 5 + k) > 0.8), "hdeck2")
    if k:                                                        # a rubber mat
        m.block(-6.5, -6.5, 0.6, 6.5, 6.5, 1.3, "floor3", 1)
        for x in np.arange(-5.6, 6, 1.6):
            m.box(x, -6, 1, x + 0.6, 6, 1.6, "floor2")
    return m


def bay(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "opt_iron2")
    m.fill((Z >= 1) & (Z < 1.4) & (np.mod(X + 8, 2) < 1.1) & (np.mod(Y + 8, 2) < 0.6), "gunmetal")
    if k:
        m.fill((Z < 1.4) & (np.mod(X + Y + 16, 8) < 4) & (np.abs(Y) < 4), "opt_yellow2")
    return m


also("floor", floor, 6)
also("lane", lambda k: floor(k, True), 2)
also("grate", grate, 2)
also("cold", cold, 2)
also("office", office, 2)
also("bay", bay, 2)

# -------------------------------------------------------------------- walls


def wall(k, low):
    h = 7 if low else H
    m = V.Model(16, 18, h + 3)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 7, 7 * k + 3)
    m.box(-8, -7, 0, 8, 8, h, "atlas_cream2")
    m.box(-8, -7.5, h - 1.4, 8, 8, h, "gunmetal")
    m.box(-8, -7.5, h - 1, 8, -6.7, h, "steel2")
    m.box(-8, -6, h - 1, 8, 8, h, "gunmetal2")
    m.soft = False
    if low:
        m.box(-8, -7.5, 0, 8, -7, h - 1.4, "orange2")
        return m
    m.box(-8, -7.5, 0, 8, -6.9, 8.4, "orange2")
    m.box(-8, -7.7, 8.4, 8, -6.9, 9.2, "ivory2")
    m.box(-8, -8, 0, 8, -7, 1.8, "gunmetal2")
    for x in (-8, 0):                                            # pressed panels
        m.box(x, -7.3, 9.2, x + 0.5, -6.8, h - 1.4, "ivory2")
    m.fill((Y < -6.8) & (Z > 1.8) & (Z < 7) & (n > 0.68) & (m.g > 0), "grime")
    m.fill((Y < -6.4) & (Z > 9.4) & (Z < h - 2) & (n > 0.76) & (m.g > 0), "rust_streak")
    if k == 1:                                                   # a pillar with a bumper
        m.box(-3, -8.4, 0, 3, -7, h, "gunmetal")
        for z in range(0, 9, 3):
            m.box(-3.2, -8.8, z, 3.2, -7, z + 1.5, "ter_paint")
            m.box(-3.2, -8.8, z + 1.5, 3.2, -7, z + 3, "hazard_k")
    if k == 2:                                                   # pipes
        for z, c in ((12, "copper"), (15, "orange2"), (18, "pipe")):
            m.bar((-8, -8, z), (8, -8, z), 0.9, c)
        m.box(2, -8.9, 10.8, 3.2, -7, 19.4, "steel2")
    if k == 3:                                                   # a warm lamp
        m.block(-3.4, -8.8, 14, 3.4, -7, 17.6, "gunmetal2", 0.6)
        m.box(-2.7, -9, 14.6, 2.7, -8.2, 17, "lamp_amber")
    if k == 4:                                                   # hose reel and a sign
        cyl(m, (-2, -8.2, 14), 4, 1.4, "y", "war_red2")
        cyl(m, (-2, -8.6, 14), 2.4, 1, "y", "dark")
        m.box(3.4, -8, 12.6, 7, -7, 18, "ter_paint")
        m.box(4.4, -8.3, 13.6, 6, -7.6, 15.6, "hazard_k")
    if k == 5:                                                   # an air vent
        m.box(-6, -7.9, 11, 6, -7, 19, "steel2")
        for z in np.arange(11.8, 18.6, 1.4):
            m.box(-5.4, -8.3, z, 5.4, -7.6, z + 0.6, "gunmetal2")
    return m


also("wall", lambda k: wall(k, False), 6)
also("wall_low", lambda k: wall(k, True), 3)

def under(k):
    """What the office stands on, seen from the yard: beams, a bricked-in face."""
    m = V.Model(16, 6, 22)
    m.box(-8, -1, 0, 8, 2, 20, "atlas_cream2")
    m.box(-8, -1.6, 0, 8, 0, 8.4, "orange2")
    m.box(-8, -1.8, 8.4, 8, 0, 9.2, "ivory2")
    m.box(-8, -2.4, 16, 8, 2, 20, "gunmetal")
    for x in range(-8, 8, 4):
        m.box(x, -2.7, 16.6, x + 2, -2, 19.4, "ter_paint")
    m.box(-1.4, -2.6, 0, 1.4, 0, 16, "gunmetal2")
    if k:
        m.box(-7, -1.8, 10, -2.4, -0.6, 15, "gunmetal2")
        m.box(-6.4, -2.1, 10.8, -3, -1.2, 14.2, "window")
    m.soft = False
    return m


also("under", under, 2)


def roof(k):
    """The station past the walls, from above: plain dark plates, now and then
    a duct. Nothing here should catch the eye."""
    m = flat(6)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 9, 200 + k)
    m.fill(Z < 1, "gunmetal2")
    m.fill((Z < 1) & (Z > 0.4) & (n > 0.7), "floor3")
    m.fill((Z < 1) & (Z > 0.4) & ((X < -7.4) | (Y < -7.4)), "dark")
    if k == 1:
        m.block(-8, -4, 1, 8, 3, 3.4, "opt_iron2", 0)
        for x in (-6, 2):
            m.box(x, -4.4, 1, x + 1.4, 3.4, 4, "gunmetal")
    if k == 2:
        for y, c in ((-3, "pipe"), (1, "orange2")):
            m.bar((-8, y, 2), (8, y, 2), 1, c)
        m.box(-1, -4.4, 1, 0.6, 2.6, 3.4, "gunmetal")
    if k == 3:
        m.block(-5, -5, 1, 5, 5, 2.4, "gunmetal", 1)
        for x in np.arange(-4, 4, 1.6):
            m.box(x, -4, 2.4, x + 0.8, 4, 2.9, "dark")
    return m


also("roof", roof, 4)

# -------------------------------------------------------------------- racks

WRAPS = ("ivory2", "fabric_oat", "wood_warm", "fabric_sage", "orange2", "fabric_rust", "ter_conc2", "steel2", "olive")


def load(m, x, y0, y1, z, w, top, rnd):
    """One wrapped load on its pallet."""
    m.box(x, y0, z, x + w, y1, z + 1, "wood_warm2")
    c = rnd.choice(WRAPS)
    h = rnd.uniform(top * 0.55, top)
    kind = rnd.randrange(3)
    if kind == 0:                                                # cartons
        m.block(x + 0.5, y0 + 0.4, z + 1, x + w - 0.5, y1 - 0.4, z + h, c, 0.5)
        for a in np.arange(x + w / 3, x + w - 1, w / 3):
            m.box(a, y0 + 0.2, z + 1, a + 0.4, y1, z + h - 0.5, "grime", only_solid=True)
        m.box(x + 0.5, y0 + 0.2, z + h * 0.5, x + w - 0.5, y0 + 0.7, z + h * 0.5 + 0.5, "grime", only_solid=True)
    elif kind == 1:                                              # cans
        r = min(2.4, w / 5.0)
        for a in np.arange(x + r + 0.4, x + w - r, r * 2 + 0.3):
            for b in np.arange(y0 + r + 0.4, y1 - r + 0.3, r * 2 + 0.3):
                cyl(m, (a, b, z + 1 + h * 0.4), r, h * 0.8, "z", c)
                cyl(m, (a, b, z + 1 + h * 0.8), r * 0.6, 0.6, "z", "steel2")
    else:                                                        # a strapped case
        m.block(x + 0.4, y0 + 0.3, z + 1, x + w - 0.4, y1 - 0.3, z + h, c, 0.6)
        for a in (x + w * 0.25, x + w * 0.7):
            m.box(a, y0 + 0.1, z + 1, a + 0.9, y1 - 0.1, z + h + 0.3, "gunmetal2")
        m.box(x + w * 0.42, y0, z + h * 0.45, x + w * 0.6, y0 + 0.5, z + h * 0.75, "stencil")


def rack(fill):
    m = V.Model(66, 18, 36)
    rnd = random.Random(20 + fill)
    for x in (-32, -10.7, 10.7, 32):
        for y in (-6.4, 6.4):
            m.box(x - 0.9, y - 0.9, 0, x + 0.9, y + 0.9, 33, "orange2")
        for z in (4, 15, 26):
            m.bar((x, -6, z), (x, 6, z + 6), 0.5, "steel2")
    for x in (-32, 32):                                          # a bumper at either end
        m.box(x - 1.6, -8, 0, x + 1.6, -6, 5, "ter_paint")
    for z in (1.4, 12, 22.6):
        for y in (-7, 6):
            m.box(-32, y, z, 32, y + 1, z + 1.8, "orange")
        for x in np.arange(-31, 31, 3):
            m.box(x, -6, z + 0.6, x + 1.6, 6, z + 1.4, "gunmetal2")
    share = (0.12, 0.45, 0.75, 1.0)[fill]
    for z, top in ((2.8, 8), (13.8, 7.4), (24.4, 9)):
        for b in range(3):
            x = -31 + b * 21.3
            for h in range(2):
                if rnd.random() < share:
                    load(m, x + 0.6 + h * 9.9, -6, 5.6, z, 9.2, top, rnd)
        m.box(-27 + 21.3 * rnd.randrange(3), -7.4, z - 1.2, -23 + 21.3 * rnd.randrange(2), -7, z + 0.2, "stencil")
    return m


for _k in range(4):
    model("rack_%d" % _k)(lambda k=_k: rack(k))


def chill(full):
    """White racks, frost on the edges, boxes with blue lids."""
    m = V.Model(48, 16, 32)
    rnd = random.Random(5 + full)
    for x in (-22, 22):
        m.box(x - 1, -5.6, 0, x + 1, 5.6, 29, "white2")
    m.box(-22, 4.8, 0, 22, 5.8, 29, "steel2")
    for z in (1.4, 10.6, 19.8, 28):
        m.box(-22, -5.6, z, 22, 5.6, z + 1, "white2")
        m.box(-22, -6, z + 0.2, 22, -5.4, z + 0.8, "neon_cyan2" if z == 28 else "steel2")
    for z in (2.4, 11.6, 20.8):
        for i in range(5):
            if rnd.random() < (0.95 if full else 0.3):
                x = -20.6 + i * 8.4
                h = rnd.uniform(4.6, 6.8)
                m.block(x, -4.8, z, x + 7.2, 4, z + h, rnd.choice(("white", "ivory", "white2")), 0.5)
                m.box(x, -4.9, z + h - 1.4, x + 7.2, 4, z + h, rnd.choice(("blue2", "teal", "orange2")))
                m.box(x + 2, -5.2, z + 1.4, x + 4.8, -4.7, z + 2.8, "war_red2" if rnd.random() < 0.4 else "stencil")
    return m


model("chill_0")(lambda: chill(0))
model("chill_1")(lambda: chill(1))


def box(opened):
    """A container four tiles long. The ribs and the doors are the owner's."""
    m = V.Model(66, 30, 28)
    X, Y, Z = grid(m)
    n = V.noise3(m.g.shape, 11, 4)
    m.box(-31, -12, 1, 31, 12, 25, "orange2")
    ribs = np.mod(X + 31, 4) < 2
    m.box(-30, -12.8, 3, 30, 12.8, 23, "orange2")
    m.fill(ribs & (np.abs(Y) > 12.2) & (np.abs(Y) < 13.4) & (np.abs(X) < 29) & (Z > 3) & (Z < 23), "orange")
    m.fill(ribs & (np.abs(Y) < 11) & (np.abs(X) < 29) & (Z > 24.6) & (Z < 25.6), "orange")
    for z in (0.6, 24):
        for y in (-12.6, 12.6):
            m.box(-32, y - 1, z, 32, y + 1, z + 2, "gunmetal")
        for x in (-31.2, 31.2):
            m.box(x - 1, -13, z, x + 1, 13, z + 2, "gunmetal")
    for x in (-31.2, 31.2):
        for y in (-12.6, 12.6):
            m.box(x - 1.3, y - 1.3, 0, x + 1.3, y + 1.3, 27, "steel2")
    m.box(-14, -13.8, 10, 4, -12.8, 18, "ivory2")                # its number
    rnd = random.Random(9)
    for i in range(5):
        x = -12.6 + i * 3.4
        for z in (11.4, 13.4, 15.4):
            if rnd.random() < 0.7:
                m.box(x, -14.1, z, x + 2, -13.6, z + 1.4, "hazard_k")
    m.fill((m.g == V.M["orange2"]) & (n > 0.7) & (Z < 14), "rust_streak")
    m.fill((m.g == V.M["orange"]) & (n > 0.78), "rusty")
    if opened:
        m.box(4, -14, 2.6, 30, 10, 24, 0)
        m.box(4, 9, 2.6, 30, 10, 24, "grime")
        m.box(4, -12, 1.8, 30, 10, 2.6, "wood_warm2")
        for i in range(3):
            load(m, 5 + i * 8.2, -7, 8, 2.6, 7.6, 14 - i * 3, rnd)
        for x in (3, 31):
            m.box(x - 1, -14.4, 1, x + 1, -12, 25, "gunmetal")
    return m


model("box")(lambda: box(False))
model("box_open")(lambda: box(True))

# -------------------------------------------------------------------- crane


@model("beam")
def beam():
    m = V.Model(32, 14, 14)
    for y in (-5, 5):
        m.box(-16, y - 1.2, 10, 16, y + 1.2, 12.4, "opt_yellow2")
        m.box(-16, y - 0.9, 1, 16, y + 0.9, 3, "opt_yellow2")
        for x in range(-16, 16, 8):
            m.bar((x, y, 2), (x + 4, y, 11), 0.8, "orange2")
            m.bar((x + 4, y, 11), (x + 8, y, 2), 0.8, "orange2")
    for x in (-12, 4):
        m.box(x, -5, 10.4, x + 1.6, 5, 11.6, "gunmetal")
    return m


@model("trolley")
def trolley():
    m = V.Model(28, 24, 16)
    m.block(-11, -8, 3, 11, 8, 9, "gunmetal", 1)
    m.block(-7, -5, 9, 5, 5, 13, "orange", 1)
    cyl(m, (0, 0, 4), 4, 12, "y", "steel2")
    for x in (-9, 9):
        for y in (-7.4, 7.4):
            cyl(m, (x, y, 3), 2.4, 2, "y", "steel")
    m.block(6, -10, 0, 11, -6, 6, "opt_iron2", 0.6)
    m.box(6.6, -10.6, 2, 10.4, -9.6, 4.8, "lamp_amber")
    m.dot(-9, -8, 9.6, "lamp_red", 1.2)
    return m


@model("hook")
def hook():
    """The spreader that takes a container by its corners."""
    m = V.Model(66, 30, 8)
    m.box(-31, -2, 2, 31, 2, 5, "opt_yellow2")
    for x in (-30, 30):
        m.box(x - 1.6, -13, 1.6, x + 1.6, 13, 4.6, "opt_yellow2")
        for y in (-12.6, 12.6):
            m.box(x - 1.4, y - 1.4, 0, x + 1.4, y + 1.4, 3, "steel")
    for x in np.arange(-26, 26, 8):
        m.box(x, -2.4, 1.6, x + 4, 2.4, 5.2, "hazard_k")
    m.block(-6, -5, 3, 6, 5, 7, "gunmetal", 1)
    return m


@model("leg")
def leg():
    """What the beam runs on, against the wall."""
    m = V.Model(12, 14, 74)
    for y in (-4, 4):
        m.box(-2.4, y - 1.6, 0, 2.4, y + 1.6, 70, "orange2")
    for z in range(4, 66, 10):
        m.bar((0, -4, z), (0, 4, z + 9), 0.9, "steel2")
    m.block(-4, -6, 0, 4, 6, 4, "gunmetal", 1)
    for z in range(4, 14, 4):
        m.box(-2.6, -5.8, z, 2.6, -2.4, z + 2, "ter_paint")
    m.block(-4.6, -6.4, 69, 4.6, 6.4, 73, "gunmetal", 0.8)
    return m


# --------------------------------------------------------- the loading lock


def shutter(k):
    """Two tiles of it. The slats roll up into the drum over the door."""
    m = V.Model(32, 12, 34)
    m.block(-16, -5, 25, 16, 5, 32, "gunmetal", 0)
    m.box(-16, -5.6, 26, 16, -4.6, 31, "opt_yellow2")
    for x in np.arange(-16, 16, 5.34):
        for z in range(10):
            m.box(x + z * 0.27, -5.9, 26 + z * 0.5, x + 2.6 + z * 0.27, -5.2, 26.5 + z * 0.5, "hazard_k")
    z0 = (0, 9, 18, 25)[k]
    if k < 3:
        m.box(-16, -2, z0, 16, 2, 25, "steel2")
        for z in np.arange(z0, 25, 2.5):
            m.box(-16, -2.8, z, 16, -1.6, z + 1.3, "steel")
        m.box(-16, -3.2, z0, 16, 2.4, z0 + 2.2, "war_red2")
        if k == 0:
            m.box(-16, -3.1, 11, 16, -2.6, 16, "orange2")
    m.box(-2, -6.2, 23.4, 2, -4.6, 25.4, "lamp_red" if k == 0 else "lamp_green")
    m.soft = False
    return m


for _k in range(4):
    model("shutter_%d" % _k)(lambda k=_k: shutter(k))


@model("collar")
def collar():
    """The mating collar, and the ramp of the ship in it."""
    m = V.Model(124, 30, 28)
    X, Y, Z = grid(m)
    m.box(-60, 6, 0, 60, 14, 26, "opt_iron2")
    m.box(-50, 4, 0, 50, 14.5, 22, 0)
    m.box(-50, 11, 0, 50, 14, 22, "dark")
    for s in (-1, 1):
        m.box(min(s * 50, s * 58), 2, 0, max(s * 50, s * 58), 8, 25, "gunmetal")
        for z in range(0, 24, 6):
            m.box(min(s * 49, s * 52), 1.4, z, max(s * 49, s * 52), 4, z + 3, "ter_paint")
    m.box(-58, 2, 22, 58, 8, 26, "gunmetal")
    for x in range(-48, 49, 12):
        m.box(x - 3, 1.4, 23, x + 3, 2.6, 25, "lamp_amber" if x % 24 else "neon_cyan2")
    m.fill((np.abs(X) < 44) & (Y > -14) & (Y < 12) & (Z < 1.4 + np.clip((Y + 4) * 0.3, 0, 5)), "steel2")
    m.fill((np.abs(X) < 42) & (Y > -13) & (Y < 12) & (np.mod(Y, 3) < 1.2) & (Z < 2 + np.clip((Y + 4) * 0.3, 0, 5)), "gunmetal2")
    m.fill((np.abs(np.abs(X) - 43.4) < 1) & (Y > -14) & (Y < 12) & (Z < 3 + np.clip((Y + 4) * 0.3, 0, 5)), "opt_yellow2")
    for x in (-30, -10, 10, 30):                                 # the light of your hold
        m.box(x - 6, 10.6, 15, x + 6, 11.4, 18, "window")
    m.soft = False
    return m


# ------------------------------------------------------------- bonded cage


def mesh(m, x0, x1, z0, z1, y=0.0):
    for x in np.arange(x0, x1, 2):
        m.box(x, y - 0.25, z0, x + 0.5, y + 0.25, z1, "steel2")
    for z in np.arange(z0, z1, 2.5):
        m.box(x0, y - 0.25, z, x1, y + 0.25, z + 0.5, "steel2")


@model("fence")
def fence():
    m = V.Model(16, 4, 25)
    mesh(m, -8, 8, 1, 22)
    for z in (0, 11, 22):
        m.box(-8, -0.8, z, 8, 0.8, z + 1.2, "opt_yellow2" if z == 11 else "gunmetal")
    m.soft = False
    return m


@model("fence_post")
def fence_post():
    m = V.Model(6, 6, 26)
    m.box(-1.2, -1.2, 0, 1.2, 1.2, 24, "gunmetal")
    m.box(-1.6, -1.6, 23, 1.6, 1.6, 24.6, "opt_yellow2")
    return m


@model("gate")
def gate():
    """Two tiles, with a lock box and a lamp."""
    m = V.Model(34, 6, 25)
    mesh(m, -15, 15, 2, 21)
    for z in (0.6, 21):
        m.box(-16, -1, z, 16, 1, z + 1.6, "orange2")
    for x in (-15.4, 14):
        m.box(x, -1, 0, x + 1.6, 1, 22.6, "orange2")
    m.bar((-14, 0, 2), (14, 0, 21), 0.7, "orange2")
    m.block(7, -2.4, 9, 14, 1.4, 16, "gunmetal2", 0.6)
    m.box(8, -2.8, 12, 11, -2.2, 14.6, "lamp_red")
    m.soft = False
    return m


@model("strong")
def strong():
    """Sealed cases on low shelves."""
    m = V.Model(48, 16, 26)
    rnd = random.Random(12)
    for x in (-22, 0, 22):
        m.box(x - 0.8, -6, 0, x + 0.8, 6, 23, "gunmetal")
    for z in (1, 9, 17):
        m.box(-22, -6, z, 22, 6, z + 1, "gunmetal2")
        for i in range(4):
            x = -20.4 + i * 10.6 + (1 if i > 1 else 0)
            if rnd.random() < 0.8:
                c = rnd.choice(("corv_navy2", "war_gun", "olive", "war_red2"))
                m.block(x, -5, z + 1, x + 8.4, 4, z + 6, c, 0.8)
                for a in (x + 1.2, x + 6):
                    m.box(a, -5.4, z + 1.4, a + 1, -4.8, z + 6.3, "brass")
                m.dot(x + 4.2, -5.2, z + 3.6, rnd.choice(("lamp_green", "lamp_amber")), 0.8)
    return m


# ------------------------------------------------------------------- office


@model("desk")
def desk():
    """The dock master's: levers for the lock and the cage, a kettle, papers."""
    m = V.Model(72, 24, 26)
    m.block(-33, -5, 0, 33, 8, 11, "wood_warm2", 1)
    m.block(-34, -7, 11, 34, 9, 12.6, "wood_warm", 1)
    for x in (-24, -8, 8):
        m.sink(x, x + 13, 2, 9.6, -5, 1, "grime")
    for i, x in enumerate((-24, -9, 6)):
        m.block(x - 6.4, 3, 12.6, x + 6.4, 6.6, 22.6, "gunmetal2", 0.6)
        m.box(x - 5.4, 2.4, 14, x + 5.4, 3.2, 21.6, "cyan_dim")
        for k in range(3):
            m.box(x - 4.4, 2, 15.2 + k * 2.1, x - 1 + (k * 5 + i * 3) % 6, 2.6, 16.2 + k * 2.1, "neon_amber" if (i + k) % 3 else "neon_cyan")
    m.block(16, -3, 12.6, 31, 6, 15, "opt_iron", 0.8)
    for x, c in ((19, "war_red"), (24, "ter_paint"), (29, "neon_cyan2")):
        m.bar((x, 0, 15), (x, -3, 21), 0.9, "steel")
        m.dot(x, -3.2, 21.4, c, 1.7)
    m.block(-32, -5, 12.6, -29, -2, 15.4, "ivory", 1)             # a mug
    for x, y in ((-20, -5), (-13, -4.4), (0, -5)):
        m.box(x, y, 12.6, x + 5, y + 3.6, 13.1, "ivory")
    return m


@model("board")
def board():
    """What is due, what is here, what has gone."""
    m = V.Model(52, 7, 32)
    m.box(-24, -1, 6, 24, 2, 30, "gunmetal2")
    m.box(-23, -1.6, 7, 23, -0.6, 29, "dark")
    m.box(-23, -2, 26, 23, -1.4, 28.4, "orange2")
    rnd = random.Random(31)
    for r in range(6):
        z = 8 + r * 3
        for x, w in ((-22, 9), (-11, 16), (7, 6), (15, 6)):
            m.box(x, -2.1, z, x + w * rnd.uniform(0.5, 1), -1.5, z + 1.3, rnd.choice(("neon_amber", "neon_amber", "window", "neon_cyan2")))
    m.soft = False
    return m


def lift(on):
    """The goods lift: a gate of bars five tiles wide, and what it says over it."""
    m = V.Model(82, 14, 40)
    for x in (-40, 36):
        m.box(x, -5, 0, x + 4, 6, 34, "gunmetal")
        for z in range(0, 12, 4):
            m.box(x - 0.2, -5.6, z, x + 4.2, -4.6, z + 2, "ter_paint")
    m.box(-40, -5, 28, 40, 6, 36, "gunmetal")
    m.box(-38, -5.8, 29.6, 38, -4.8, 34.6, "orange2")
    m.box(-9, -6.2, 30, 9, -5.4, 34.2, "dark")
    for i in range(3):                                           # going up
        x = -5 + i * 5
        c = "lamp_red" if on else "lamp_amber" if i == 0 else "window_dim"
        for k in range(3):
            m.box(x - 1.6 + k * 0.6, -6.6, 30.8 + k, x + 1.6 - k * 0.6, -6, 31.8 + k, c)
    m.box(-36, 4, 0, 36, 6, 28, "opt_iron2" if not on else "ivory2")
    if on:
        for x in (-24, 0, 24):
            m.box(x - 6, 3.4, 22, x + 6, 4.4, 25, "lamp_amber")
        m.box(-36, -1, 21, 36, 1, 28, "steel2")
        z0 = 21
    else:
        z0 = 0
    for x in np.arange(-36, 36, 3):
        m.box(x, -0.6, z0, x + 1, 0.6, 28, "steel2")
    for z in (2, 13, 24):
        if z >= z0:
            m.box(-36, -1, z, 36, 1, z + 1.4, "opt_yellow2")
    return m


model("lift")(lambda: lift(False))
model("lift_on")(lambda: lift(True))

# --------------------------------------------------------- what stands about


@model("truck")
def truck():
    """A forklift, parked where somebody left it."""
    m = V.Model(52, 28, 34)
    m.block(-14, -9, 3, 10, 9, 13, "orange", 2)
    m.block(-15, -8, 4, -9, 8, 17, "gunmetal", 2)                # its counterweight
    m.block(-9, -7, 13, 0, 7, 16, "grime", 1)
    m.box(-9, -6, 16, -6.4, 6, 23, "dark")
    for x, y in ((-10, -8), (-10, 7), (6, -8), (6, 7)):
        m.bar((x, y, 12), (x + (1 if x < 0 else -1), y, 31), 0.8, "gunmetal")
    m.block(-11, -9, 30, 7, 9, 31.6, "orange2", 1)
    for x in range(-9, 6, 3):
        m.box(x, -7.4, 30, x + 1.4, 7.4, 32, 0)
    for y in (-6, 5):
        m.box(11, y - 0.8, 1, 13, y + 1.6, 32, "steel2")
        m.box(13, y - 1, 1, 24, y + 1.4, 2.2, "steel")
    for z in (3, 10):
        m.box(12.6, -8, z, 14, 8, z + 1.6, "gunmetal2")
    for x, r in ((-9, 3.6), (6, 4.4)):
        for y in (-8.6, 8.6):
            cyl(m, (x, y, r), r, 3, "y", "hazard_k")
            cyl(m, (x, y, r), r * 0.45, 3.6, "y", "steel2")
    m.bar((3, 0, 13), (1, 0, 19), 0.6, "steel2")
    cyl(m, (0.6, 0, 19.4), 2.4, 0.8, "z", "dark")
    m.dot(-4, 0, 32.4, "lamp_amber", 1.4)
    m.box(9.6, -7, 9, 10.6, -4, 11, "lamp_white")
    m.box(9.6, 4, 9, 10.6, 7, 11, "lamp_white")
    return m


@model("jack")
def jack():
    m = V.Model(34, 16, 18)
    for y in (-5, 3):
        m.box(-6, y, 1, 14, y + 2.6, 2.4, "orange2")
        cyl(m, (12, y + 1.3, 1.2), 1.2, 2.4, "y", "dark")
    m.block(-10, -5, 1, -5, 5.6, 8, "orange", 1)
    cyl(m, (-9, 0, 1.8), 1.8, 5, "y", "dark")
    m.bar((-9, 0, 6), (-14, 0, 15), 0.8, "steel2")
    m.bar((-14, -3, 15), (-14, 3, 15), 0.8, "dark")
    return m


@model("pallets")
def pallets():
    m = V.Model(28, 26, 18)
    for k in range(5):
        z, dx = k * 2.9, (0, 0.8, -0.6, 0.4, 1.2)[k]
        for y in (-9, -0.8, 7.4):
            m.box(-10 + dx, y, z, 10 + dx, y + 1.8, z + 1.5, "wood_warm2")
        for x in np.arange(-10, 10, 3.4):
            m.box(x + dx, -9, z + 1.5, x + dx + 2.5, 9.2, z + 2.5, "wood_warm" if (int(x) + k) % 3 else "fabric_oat")
    return m


@model("drums")
def drums():
    m = V.Model(30, 26, 20)
    for i, (x, y, c) in enumerate(((-7, 5, "blue2"), (3, 6, "orange2"), (-3, -4, "orange2"), (8, -3, "olive"))):
        cyl(m, (x, y, 7), 4.4, 14, "z", c)
        for z in (4.4, 9.4):
            cyl(m, (x, y, z), 4.8, 0.8, "z", c)
        cyl(m, (x, y, 14.2), 4.6, 0.8, "z", "steel2")
        m.dot(x + 1.8, y - 1, 14.8, "dark", 0.8)
    return m


@model("sacks")
def sacks():
    """Bales under a net."""
    m = V.Model(32, 24, 20)
    X, Y, Z = grid(m)
    m.box(-13, -9, 0, 13, 9, 1.6, "wood_warm2")
    rnd = random.Random(4)
    for z, n in ((4.4, 3), (9.4, 3), (14, 2)):
        for i in range(n):
            for y in (-4.4, 4.4):
                x = (i - (n - 1) / 2.0) * 8.4
                q = ((X - x) / 4.6) ** 2 + ((Y - y) / 4.7) ** 2 + ((Z - z) / 3.2) ** 2
                m.fill(q < 1, rnd.choice(("fabric_oat", "fabric_oat2", "ivory2", "fabric_sage")))
    m.fill((m.g > 0) & (Z > 2) & (np.mod(X + Z, 5) < 0.6), "orange2")
    m.fill((m.g > 0) & (Z > 2) & (np.mod(X - Z + 40, 5) < 0.6), "orange2")
    return m


@model("bench")
def bench():
    """Where loads are strapped: tape, tools, a roll of film."""
    m = V.Model(50, 20, 24)
    m.box(-23, -7, 11, 23, 7, 13, "wood_warm")
    for x in (-21, 19):
        for y in (-6, 4):
            m.box(x, y, 0, x + 2, y + 2, 11, "gunmetal")
    m.box(-21, -5, 3, 21, 6, 4, "gunmetal2")
    cyl(m, (-14, 0, 16), 3, 10, "y", "ivory")
    cyl(m, (-14, 0, 16), 1, 13, "y", "steel2")
    m.block(-4, -4, 13, 5, 4, 18, "wood_warm2", 0.5)
    m.box(-4, -0.6, 13, 5, 0.6, 18.4, "ter_paint")
    m.bar((9, -4, 13.6), (17, -1, 13.6), 0.7, "steel")
    m.block(10, 1, 13, 18, 5, 17, "war_red2", 0.8)
    for x in (-18, -4, 9):
        m.block(x, -3, 4, x + 9, 4, 8, "gunmetal", 0.6)
    return m


@model("tea")
def tea():
    """The dock hands' corner."""
    m = V.Model(40, 28, 26)
    cyl(m, (0, 0, 9), 7, 1.4, "z", "wood_warm")
    m.bar((0, 0, 0), (0, 0, 9), 1.2, "gunmetal")
    for x, y in ((-13, 1), (13, -2), (2, 10)):
        cyl(m, (x, y, 5.6), 3.4, 1.4, "z", "orange2")
        m.bar((x, y, 0), (x, y, 5), 0.9, "steel2")
    m.block(-3, -2, 9.6, 1, 2, 14, "steel", 1.6)
    m.bar((1, 0, 12.6), (3.4, 0, 13.4), 0.6, "steel")
    m.dot(3, -4, 10.8, "ivory", 1.4)
    m.dot(-4.6, 3, 10.8, "war_red2", 1.4)
    m.box(1, 2, 9.7, 5, 5, 10.2, "ivory")
    return m


@model("scale")
def scale():
    m = V.Model(34, 30, 24)
    m.block(-14, -10, 0, 14, 12, 2.4, "gunmetal", 1)
    m.box(-12, -8, 2.4, 12, 10, 3, "steel2")
    for x in np.arange(-14, 14, 4):
        m.box(x, -10.4, 0.4, x + 2, -9.6, 2.2, "ter_paint")
    m.bar((12, 11, 2), (12, 11, 17), 1, "gunmetal2")
    m.block(7, 9.6, 16, 16, 12.6, 22, "gunmetal2", 0.6)
    m.box(8, 9.2, 17.4, 15, 9.8, 21, "neon_amber")
    return m


@model("fan")
def fan():
    """The cold store's own weather."""
    m = V.Model(46, 18, 34)
    m.block(-21, -5, 2, 21, 7, 31, "white2", 1)
    m.box(-21, -5.4, 27, 21, -4.6, 29.4, "orange2")
    for x in (-10, 10):
        cyl(m, (x, -5, 15), 8.4, 1.6, "y", "steel2")
        cyl(m, (x, -5.4, 15), 7.2, 1.6, "y", "dark")
        for a in range(3):
            c, s = np.cos(a * np.pi / 3 + 0.3), np.sin(a * np.pi / 3 + 0.3)
            m.bar((x - 6.6 * c, -6, 15 - 6.6 * s), (x + 6.6 * c, -6, 15 + 6.6 * s), 0.9, "steel")
        m.dot(x, -6.6, 15, "neon_cyan2", 1.3)
    for x in np.arange(-19, 19, 3):
        m.box(x, -5.6, 0, x + 0.6, -5, 3.4, "white")
    return m


@model("lamp")
def lamp():
    """A work light on a stand."""
    m = V.Model(16, 16, 46)
    for a in range(3):
        q = a * 2 * np.pi / 3 + 0.5
        m.bar((0, 0, 9), (6 * np.cos(q), 6 * np.sin(q), 0), 0.7, "steel2")
    m.bar((0, 0, 8), (0, 0, 38), 0.8, "steel2")
    m.block(-5, -3, 37, 5, 2, 43, "opt_yellow2", 0.8)
    m.box(-4.2, -3.6, 38, 4.2, -2.6, 42, "lamp_amber")
    return m


def call(on):
    m = V.Model(12, 10, 28)
    m.box(-1.2, -1, 0, 1.2, 1.2, 14, "gunmetal")
    m.block(-4, -2.4, 13, 4, 2.4, 23, "ter_paint", 0.8)
    m.box(-3.2, -2.8, 14, 3.2, -2, 22, "hazard_k")
    cyl(m, (0, -3, 18), 2.4, 1.6, "y", "lamp_red" if on else "war_red")
    m.block(-1.6, -1.6, 23, 1.6, 1.6, 26, "lamp_red" if on else "lamp_red_dim", 1)
    return m


model("call")(lambda: call(False))
model("call_on")(lambda: call(True))


@model("hatch")
def hatch():
    """The maintenance hatch: a round lid thrown back, the ladder down to your ship."""
    m = V.Model(44, 46, 20)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y + 4)
    m.fill((r < 17) & (Z < 1.6), "gunmetal")
    m.fill((r < 15) & (r > 12.6) & (Z < 2.6), "opt_yellow2")
    a = np.arctan2(Y + 4, X)
    m.fill((r < 15) & (r > 12.6) & (Z < 2.6) & (np.mod(a * 8 / np.pi, 1) < 0.5), "hazard_k")
    m.fill(r < 12.4, 0)
    m.fill((r < 12.6) & (Z < 0.6), "dark")
    d = np.hypot(X, Z - 2)
    m.fill((Y > 12.4) & (Y < 15) & (d < 15) & (Z > 0), "steel2")
    m.fill((Y > 12) & (Y < 12.6) & (d < 11) & (d > 9) & (Z > 0), "orange2")
    m.fill((Y > 11.6) & (Y < 12.6) & (d < 4) & (d > 2.6) & (Z > 0), "steel")
    for x in (-3.6, 3.6):
        m.bar((x, 5, 0.6), (x, 5, 7), 0.8, "opt_yellow")
        m.bar((x, 5, 7), (x, 9, 7), 0.8, "opt_yellow")
    for y in (-10, -6, -2, 2):
        m.bar((-3.6, y, 0.8), (3.6, y, 0.8), 0.7, "steel")
    m.dot(-15, -4, 2, "lamp_green", 1.2)
    return m


# ------------------------------------------------------------ from outside


@model("out_hatch")
def out_hatch():
    m = V.Model(46, 40, 14)
    m.block(-20, -16, 0, 20, 16, 5, "gunmetal", 3)
    m.block(-18, -14, 5, 18, 14, 7, "white2", 3)
    cyl(m, (0, 0, 8), 11, 3, "z", "steel2")
    cyl(m, (0, 0, 9.4), 9, 2, "z", "orange2")
    for a in range(4):
        c, s = np.cos(a * np.pi / 4), np.sin(a * np.pi / 4)
        m.bar((-6 * c, -6 * s, 11), (6 * c, 6 * s, 11), 0.8, "steel")
    for x in (-15, 15):
        m.dot(x, 10, 7.4, "lamp_amber", 1.3)
        m.dot(x, -10, 7.4, "lamp_green", 1.3)
        m.bar((x, -7, 7), (x, 7, 9), 0.9, "opt_yellow2")
    return m


@model("out_lock")
def out_lock():
    """A freight lock: doors on a stub of deck, arms to hold a hauler still. It
    opens towards +x."""
    m = V.Model(96, 92, 24)
    m.block(-44, -36, 0, 22, 36, 14, "gunmetal", 5)
    m.block(-42, -34, 14, 18, 34, 17, "white2", 4)
    m.block(-34, -26, 17, 4, 26, 19, "orange2", 3)
    for y in range(-24, 24, 8):
        m.box(-32, y, 19, 2, y + 3, 19.8, "orange")
    m.box(18, -28, 1, 25, 28, 13, "gunmetal2")
    for y in np.arange(-28, 28, 6):
        m.box(24.4, y, 2, 25.6, y + 3, 12, "opt_yellow2")
    for s in (-1, 1):
        m.block(14, min(s * 28, s * 38), 2, 42, max(s * 28, s * 38), 10, "steel2", 3)
        m.block(36, min(s * 22, s * 38), 3, 44, max(s * 22, s * 38), 9, "gunmetal", 2)
        m.dot(40, s * 24, 9.6, "lamp_amber", 1.6)
        for x in (18, 26):
            m.box(x, min(s * 28, s * 38), 10, x + 3, max(s * 28, s * 38), 10.8, "ter_paint")
    for y in (-20, 0, 20):
        m.dot(10, y, 17.6, "lamp_amber", 1.6)
    m.block(-40, -12, 17, -34, 12, 21, "gunmetal", 1)
    return m


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith("vx_sto_" + w) or n.startswith(w) for w in want):
            MODELS[n]().export(n, blend=False, preview=not fast)
            print("built", n)


if __name__ == "__main__":
    main()
