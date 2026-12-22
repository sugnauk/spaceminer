"""Beltbreaker planet-surface kit (voxel), v0.29 planet landings. Run from the
repo root:

    python3 art/voxel/pipeline/terrain.py [--fast]

The ground itself is not a model: each site's terrain is generated on the GPU
as a voxel column map (godot/shaders/terrain_gen.gdshader) from the terrain
materials this kit adds to the palette (voxlib.MATERIALS, ter_grass1 ..
ter_sand: meadow grass, soil, scree, poured concrete, Selka regolith, basalt,
dust and scorch). Cliffs show rock strata from rock1-4 below a lip of the top
material (voxel.gdshader strata_lo / strata_hi).

These are the buildings that stand on it, in fine voxels (finer.py). Trees,
grass, stone, ore and crash debris are in nature.py:

vx_ter_shop        landing-zone shop: glass front, canopy, rooftop plant and sign band
vx_ter_hab         ground hab: a rounded module on a plinth, airlock door, roof solar
vx_ter_lamp        lamp post for plazas and pads
vx_ter_mast        lattice comms mast with a dish and a red beacon
vx_ter_solar       solar array on legs
vx_ter_tanks       pair of storage tanks with pipework
vx_ter_scrapwall   Rustbanner barricade of welded scrap with a rag banner
vx_ter_scrap_crate Rustbanner supply crate (cover)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import K, KL, V, noise3  # noqa: E402  (noise3: wild_depth.py takes it from here)
from nature import foliage  # noqa: E402
from street import foot, text  # noqa: E402

TAU = math.tau


def grid(m):
    x, y, z = m._grid()
    return np.broadcast_arrays(x, y, z)


# ------------------------------------------------------------- buildings


def _door(m, x0, x1, z0, z1, y):
    """A sliding pair of doors in a lit frame, sunk into the face at y."""
    m.box(x0 - 0.8, y - 0.6, z0, x1 + 0.8, y + 0.5, z1 + 0.8, "steel2")
    m.box(x0, y - 0.7, z0, x1, y + 0.6, z1, 0)
    m.box(x0, y + 0.4, z0, x1, y + 1, z1, "gunmetal")
    mx = (x0 + x1) / 2
    for a, b in ((x0 + 0.5, mx - 0.4), (mx + 0.4, x1 - 0.5)):
        m.box(a, y + 0.2, z0 + 2.5, b, y + 0.8, z1 - 0.7, "window_dim")
        m.box(a, y, z0 + (z1 - z0) * 0.55, b, y + 0.8, z0 + (z1 - z0) * 0.55 + 0.4, "gunmetal")
    m.box(mx - 0.2, y, z0, mx + 0.2, y + 0.8, z1, "dark")
    m.box(x0, y - 0.7, z1, x1, y, z1 + 0.5, "lamp_amber")


def shop():
    m = V.Model(80, 42, 29)
    L = KL.Lights()
    m.block(-39.5, -19.5, 0, 39.5, 19.5, 1.5, "ter_conc2", 1.0)
    for x in np.arange(-36, 38, 8):
        m.box(x, -19.4, 1, x + 0.4, -16, 1.5, "ter_conc", only_solid=True)
    m.box(-38, -16, 1.5, 38, 18, 18, "white")
    m.box(-38, -16.5, 1.5, 38, -15.5, 3.4, "gunmetal")
    for px in (-38, -13.3, 11.8, 36.5):                                      # fluted pillars
        m.block(px, -17.2, 1.5, px + 1.5, -15, 18, "white2", 0.4)
        m.box(px + 0.5, -17.3, 3, px + 1, -16.6, 14, "steel", only_solid=True)
        m.box(px - 0.3, -17.4, 1.5, px + 1.8, -15, 2.4, "gunmetal2")
    rnd = random.Random(5)
    goods = ("war_red", "teal", "ochre", "corv_navy", "leaf2", "ivory", "fabric_rust")
    for x0, x1 in ((-36, -14), (14, 36), (-11, -6), (6, 11)):                 # windows with a lit display behind
        m.box(x0, -16.6, 3.8, x1, -13, 14, 0)
        m.box(x0, -13.4, 3.8, x1, -12.6, 14, "ochre2")
        m.box(x0, -14, 13, x1, -13, 13.6, "lamp_amber")
        m.box(x0, -16, 3.4, x1, -13, 4.4, "wood_warm")
        x = x0 + 0.8
        while x < x1 - 1.4:
            w, h = rnd.uniform(1.4, 3), rnd.uniform(2, 5.6)
            m.box(x, -15, 4.4, min(x + w, x1 - 0.4), -13.6, 4.4 + h, rnd.choice(goods))
            x += w + 0.7
        m.box(x0, -13.6, 9.6, x1, -13, 10.1, "wood_warm2")
        n = max(1, int((x1 - x0) / 7))
        for k in range(n + 1):
            x = x0 + (x1 - x0) * k / n
            m.box(x - 0.3, -16.4, 3.8, x + 0.3, -15.6, 14, "steel2")
        m.box(x0, -16.4, 3.6, x1, -15.6, 4.1, "steel")
        m.box(x0, -16.4, 13.8, x1, -15.6, 14.5, "steel")
        for k in range(8):                                                   # one slant of glare
            m.box(x0 + 1 + k * 0.4, -16.2, 6 + k * 0.8, x0 + 1.5 + k * 0.4, -15.8, 7 + k * 0.8, "helix_white2")
    _door(m, -4, 4, 1.5, 12, -16)
    m.box(-4.6, -19, 1.5, 4.6, -16.4, 1.9, "rusty")                             # a mat, two planters
    for s in (-1, 1):
        x = s * 9
        m.block(x - 3, -19.4, 1.5, x + 3, -17.4, 3.6, "gunmetal2", 0.4)
        foliage(m, [((x - 1.6, -18.4, 4.4), 1.5), ((x + 0.2, -18.4, 4.8), 1.7), ((x + 1.8, -18.4, 4.3), 1.4)], ("pine2", "leaf2", "leaf1", "leaf3"), 7 + s)
    m.block(-39, -20.6, 15, 39, -15, 16.4, "white2", 0.6)                       # canopy on struts, lit under
    m.box(-39, -21, 15, 39, -20.2, 16.8, "orange")
    m.box(-39, -21.2, 16.2, 39, -20.6, 16.8, "orange2")
    m.box(-38.5, -21.2, 14.8, 38.5, -20.8, 15.2, "lamp_amber")
    for x in np.arange(-37, 38, 4):
        m.box(x, -20, 16.2, x + 0.5, -15.5, 16.7, "steel")
    for x in (-30, -12.5, 12.5, 30):
        m.bar((x, -20, 16.4), (x, -15.6, 19.6), 0.4, "steel2")
    m.box(-38, -16, 17.6, 38, 18, 18.5, "white2")                                # roof deck, parapet
    X, Y = K.xy(m)
    m.col((np.abs(X) < 37) & (Y > -15) & (Y < 17) & ((np.mod(X + 40, 6) < 0.5) | (np.mod(Y + 40, 8) < 0.5)), 18, 18.5, "steel", only_solid=True)
    for (x0, y0, x1, y1) in ((-38, -16, 38, -14.8), (-38, 16.8, 38, 18), (-38, -16, -36.8, 18), (36.8, -16, 38, 18)):
        m.box(x0, y0, 18, x1, y1, 20, "white")
        m.box(x0, y0, 19.6, x1, y1, 20.2, "steel2")
    for cx in (-26, 4, 24):                                                      # plant units with fans
        m.block(cx - 5, 2, 18.5, cx + 5, 12, 22.6, "steel", 0.6)
        for k in range(6):
            m.sink(cx - 4.4 + k * 1.5, cx - 3.4 + k * 1.5, 19.3, 21.8, 2, 0.5, "dark")
        q, a = np.hypot(X - cx, Y - 7), np.mod(np.arctan2(Y - 7, X - cx) / TAU * 5, 1)
        m.col((q < 4) & (q > 3.3), 22.4, 23.4, "gunmetal")
        m.col(q < 3.3, 21.6, 22.8, 0)
        m.col(q < 3.3, 21, 21.8, "dark")
        m.col((q < 3.1) & (a < 0.45), 21.8, 22.4, "steel2")
        m.col(q < 0.8, 21.8, 22.9, "gunmetal")
        m.box(cx - 5, 11.6, 19, cx - 4, 16, 20, "pipe")
    for x in np.arange(-34, 34, 9):
        m.bar((x, -11, 18.5), (x, -11, 20.6), 0.9, "pipe")
        m.cylinder((x, -11, 20.4), 1.5, 0.6, "z", "gunmetal2")
    m.sag((-20, 14, 19), (18, 14, 19), 0, 0.5, "copper")
    m.block(30, -12, 18.5, 35, -6, 20.4, "gunmetal2", 0.5)
    m.box(31, -11, 20, 34, -7, 20.6, "window_dim")                               # skylight
    for s in (-1, 1):
        for x in (-15, 15):
            m.bar((x, -14.4, 18), (x, -15.6, 24), 0.5, "steel2")
    m.block(-20, -16.8, 20.6, 20, -15, 26.6, "gunmetal2", 0.6)                    # the sign
    m.box(-19.2, -17.2, 21.4, 19.2, -16.6, 25.8, "teal2")
    for (x0, z0, x1, z1) in ((-19.2, 21.4, 19.2, 21.8), (-19.2, 25.4, 19.2, 25.8), (-19.2, 21.4, -18.8, 25.8), (18.8, 21.4, 19.2, 25.8)):
        m.box(x0, -17.6, z0, x1, -17, z1, "teal_glow_dim")
    text(m, -12, 16, 22.6, -17.6, "ivory", 12, 2.0)
    q = np.hypot(m._grid()[0] + 15.4, m._grid()[2] - 23.6)
    m.fill((q < 1.5) & (q > 0.8) & (m._grid()[1] < -17) & (m._grid()[1] > -17.7), "teal_glow_dim")
    m.anchor("door", 0, -17, 0)
    m.anchor("lights", 0, -19, 15)
    return m


def hab():
    m = V.Model(84, 38, 26)
    x, y, z = grid(m)
    m.block(-41.5, -17.5, 0, 41.5, 17.5, 1.5, "ter_conc2", 1.5)
    for px in np.arange(-34, 36, 11.3):                                       # saddles under the shell
        for s in (-1, 1):
            m.block(px - 1, s * 11 - 2.4, 1.5, px + 1, s * 11 + 2.4, 5.4, "gunmetal2", 0.4)
    e = (y / 15.5) ** 2 + ((z - 2) / 17.0) ** 2
    body = (e <= 1.0) & (np.abs(x) <= 36) & (z >= 2)
    m.fill(body, "white")
    skin = body & ((y / 14.8) ** 2 + ((z - 2) / 16.3) ** 2 > 1.0)
    m.fill(skin & (np.mod(x + 40.2, 9) < 0.4), "steel2")                         # plate joints
    m.fill(skin & (np.abs(np.mod(np.arctan2(z - 2, y) / math.pi * 8 + 0.5, 1) - 0.5) < 0.035), "white2")
    rib = (e <= 1.12) & (e > 0.8) & (z >= 1.5) & (np.abs(np.mod(x + 45, 18) - 9) < 0.8) & (np.abs(x) < 37)
    m.fill(rib, "white2")
    m.fill(rib & (np.abs(np.mod(z, 3) - 1.5) < 0.3), "steel2")
    m.fill(skin & (np.abs(z - 8.4) < 0.7) & (y < 0), "orange")
    m.fill(skin & (np.abs(z - 7.4) < 0.3) & (y < 0), "orange2")
    for sx in (-1, 1):                                                         # domed end caps with a hatch
        cap = ((y / 14.5) ** 2 + ((z - 2) / 16) ** 2 + ((x - sx * 36) / 4.6) ** 2 <= 1.0) & (np.abs(x) >= 36) & (z >= 2)
        m.fill(cap, "gunmetal")
        m.fill(cap & (np.abs(np.mod(np.arctan2(z - 2, y) / math.pi * 6 + 0.5, 1) - 0.5) < 0.05), "steel2")
    for wx in (-30, -22, -14, 11.5, 19.5, 27.5):                                  # portholes in steel surrounds
        q = np.maximum(np.abs(x - wx - 1.5) / 2.6, np.abs(z - 12.4) / 1.9)
        m.fill(skin & (q < 1.1) & (y < 0), "steel2")
        m.fill(skin & (q < 0.7) & (y < 0), "window_dim")
        m.fill(skin & (q < 0.7) & (np.abs(x - wx - 1.5) < 0.25) & (y < 0), "gunmetal")
    m.block(-6.5, -17.4, 1.5, 6.5, -9, 13, "white2", 1.0)                         # the airlock porch
    _door(m, -3.6, 3.6, 1.5, 9.8, -17.4)
    m.block(-7, -18, 12, 7, -9, 13.4, "orange", 1.0)
    m.box(-5, -18.3, 12.3, 5, -17.8, 12.8, "lamp_amber")
    m.box(4.8, -17.9, 5, 5.8, -17.2, 7, "gunmetal")
    m.box(5, -18.1, 6, 5.6, -17.7, 6.5, "lamp_green")
    for k, w in enumerate((6, 5.4)):
        m.box(-w, -18.8 + k * 0.7, 1.5, w, -17.4, 1.9 + k * 0.4, "steel")
    for s in (-1, 1):
        m.bar((s * 6, -18.4, 1.5), (s * 6, -18.4, 5), 0.35, "opt_yellow")
        m.bar((s * 6, -18.4, 5), (s * 6.4, -17, 5), 0.35, "opt_yellow")
    for sx in (-29, -14, 1.5):                                                    # roof solar on frames
        panel = (np.abs(x - sx - 6) < 6) & (np.abs(y) < 5.4) & (np.abs(z - 20.2 - y * 0.12) < 0.5)
        m.fill(panel, "solar")
        m.fill(panel & ((np.mod(x + 60, 2) < 0.4) | (np.mod(y + 60, 2.7) < 0.4)), "solar_line")
        m.fill(panel & ((np.abs(x - sx - 6) > 5.5) | (np.abs(y) > 4.9)), "steel")
        for px in (sx + 1.5, sx + 10.5):
            m.bar((px, -3.4, 17.6), (px, -3.4, 19.6), 0.4, "steel2")
            m.bar((px, 3.4, 17.6), (px, 3.4, 20.4), 0.4, "steel2")
    m.block(18, -4, 17, 24, 4, 20.6, "steel", 0.8)                                 # air plant and a dish
    for k in range(5):
        m.box(18.6 + k * 1.05, -3.4, 20.1, 19.1 + k * 1.05, 3.4, 20.7, "dark")
    m.bar((29, 1, 15), (29, 1, 20), 0.5, "steel2")
    KL.tilted_dish(m, (29, 0.6, 19.6), 3.6, 2.4, 0.7, -np.pi / 2, mat="white", back="steel2")
    m.bar((33.4, 3, 12), (33.4, 3, 24), 0.35, "steel")
    m.dot(33.4, 3, 24.4, "lamp_red", 0.7)
    for (px, r, c) in ((-39, 1.8, "white2"), (-39, 1.8, "white2"), (39, 1.8, "orange")):   # gas bottles at the ends
        m.cylinder((px, -8, 1.5), r, 6, "z", c)
        m.ellipsoid((px, -8, 7.5), (r, r, 1.2), c)
        m.cylinder((px, -8, 8.4), 0.6, 0.8, "z", "brass")
    m.anchor("door", 0, -18, 0)
    return m


def lamp():
    m = V.Model(9, 9, 32)
    foot(m, 6, 6, 1.6)
    m.cylinder((0, 0, 1.5), 1.5, 2.6, "z", "gunmetal", r2=0.9)
    m.bar((0, 0, 2), (0, 0, 26.5), 0.7, "steel2", r2=0.55)
    for z in (6, 16.5):
        m.cylinder((0, 0, z), 1.1, 0.7, "z", "gunmetal")
    m.box(0.5, -1.2, 8, 1.6, 0.4, 10.6, "gunmetal2")
    m.box(0.8, -1.4, 9.6, 1.3, -1, 10, "lamp_green_dim")
    m.block(-3, -1.6, 26.8, 3, 1.6, 28.2, "gunmetal", 0.6)
    m.box(-2.4, -1.1, 26.2, 2.4, 1.1, 27, "lamp_white")
    for x in np.arange(-2.2, 2.4, 1):
        m.box(x, -1.2, 28, x + 0.5, 1.2, 28.6, "steel2")
    m.bar((0, 0, 28), (0, 0, 30.4), 0.35, "steel")
    m.soft = False
    m.anchor("lamp", 0, 0, 26)
    return m


def mast():
    m = V.Model(24, 24, 57)
    m.block(-10, -10, 0, 10, 10, 1.6, "ter_conc2", 1.0)
    K.hazard(m, K.ring_of_rect(m, -10, -10, 10, 10, 1))

    def at(z):
        return 7.0 * (1.0 - (z - 2) / 60.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.block(sx * 7 - 1.4, sy * 7 - 1.4, 1.5, sx * 7 + 1.4, sy * 7 + 1.4, 3, "steel2", 0.4)
            for z in np.arange(2, 46, 5.5):                                     # legs in warning bands
                c = "orange" if int(z / 5.5) % 2 else "white"
                m.bar((sx * at(z), sy * at(z), z), (sx * at(z + 5.5), sy * at(z + 5.5), z + 5.5), 0.62, c)
    zs = np.arange(3, 47, 7.2)
    for k, (z0, z1) in enumerate(zip(zs, zs[1:])):
        a, b = at(z0), at(z1)
        s = 1 if k % 2 else -1
        for q in (-1, 1):
            m.bar((-s * a, q * a, z0), (s * b, q * b, z1), 0.36, "steel")
            m.bar((q * a, -s * a, z0), (q * b, s * b, z1), 0.36, "steel")
            m.bar((-b, q * b, z1), (b, q * b, z1), 0.36, "steel2")
            m.bar((q * b, -b, z1), (q * b, b, z1), 0.36, "steel2")
    for z in np.arange(4, 46, 1.5):
        m.bar((-1, -at(z) - 0.5, z), (1, -at(z) - 0.5, z), 0.28, "steel2")
    t = at(45)
    m.block(-t - 1.4, -t - 1.4, 45, t + 1.4, t + 1.4, 46.2, "gunmetal2", 0.6)
    m.bar((0, 0, 45), (0, 0, 54), 0.7, "steel2")
    KL.tilted_dish(m, (1.5, -2.4, 41), 4.6, 2.8, 0.9, -np.pi / 3, mat="white2", back="steel2")
    KL.tilted_dish(m, (-2, -1.6, 33), 3.0, 2.0, 1.0, -np.pi * 0.7, mat="white2", back="steel2")
    for k, z in enumerate((48, 50)):                                             # aerial panels
        for a in range(3):
            q = a * TAU / 3 + k * 0.5
            m.block(math.cos(q) * 1.8 - 0.4, math.sin(q) * 1.8 - 0.4, z, math.cos(q) * 1.8 + 0.4, math.sin(q) * 1.8 + 0.4, z + 1.7, "white", 0.2)
    m.block(3, 5, 1.6, 8, 9, 8, "gunmetal", 0.5)
    m.box(4, 4.7, 6, 7, 5.2, 7, "lamp_green_dim")
    m.dot(0, 0, 54.6, "lamp_red", 1.0)
    m.soft = False
    m.anchor("lamp", 0, 0, 55)
    return m


def solar():
    m = V.Model(54, 23, 13)
    x, y, z = grid(m)
    for lx in (-20, 0, 20):
        m.block(lx - 1.6, -2, 0, lx + 1.6, 2, 0.8, "gunmetal2", 0.4)
        m.bar((lx, 0, 0.5), (lx, 0, 6.6), 0.7, "steel2")
        m.bar((lx, 0.6, 2.4), (lx, 6, 8.2), 0.4, "steel2")
        m.bar((lx, -0.6, 2.4), (lx, -5.4, 4.8), 0.4, "steel2")
    m.bar((-24, 0, 6.6), (24, 0, 6.6), 0.55, "gunmetal")
    d = z - (7.2 + y * 0.34)
    for k in range(4):                                                          # four framed panels, not quite in line
        cx = -19.5 + k * 13
        on = (np.abs(x - cx) < 6.1) & (np.abs(y) < 8.8) & (np.abs(d - (0.25 if k == 2 else 0)) < 0.55)
        m.fill(on, "solar")
        m.fill(on & ((np.mod(x - cx + 30, 2) < 0.4) | (np.mod(y + 30, 2.2) < 0.4)), "solar_line")
        m.fill(on & ((np.abs(x - cx) > 5.6) | (np.abs(y) > 8.3)), "steel")
        m.fill(on & (np.abs(x - cx - y * 0.5 + 2) < 0.6) & (np.abs(y) < 8.2), "blue")             # a streak of sky
    m.block(21.6, 1.4, 0.8, 24, 3.6, 4.6, "gunmetal", 0.3)
    m.box(22.2, 1.1, 3.2, 23.2, 1.6, 3.8, "lamp_green_dim")
    m.sag((21, 0, 6.4), (22.6, 2, 4.4), 0, 0.3, "dark")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def tanks():
    m = V.Model(43, 29, 29)
    X, Y, Z = m._grid()
    m.block(-20.5, -13.5, 0, 20.5, 13.5, 1.4, "ter_conc2", 1.0)
    for cx, mat in ((-10, "white"), (10, "white2")):
        r = np.hypot(X - cx, Y - 2)
        a = np.mod(np.arctan2(Y - 2, X - cx) / TAU, 1)
        m.cylinder((cx, 2, 1.4), 9.2, 1, "z", "gunmetal2")
        m.cylinder((cx, 2, 2.4), 8.5, 18.6, "z", mat)
        m.ellipsoid((cx, 2, 20.8), (8.5, 8.5, 3.8), "steel")
        for z in (6, 12, 18):
            m.fill((r < 8.55) & (r > 7.8) & (np.abs(Z - z) < 0.25), "steel2")
        m.fill((r < 8.55) & (r > 7.8) & (np.mod(a * 10 + np.floor(Z / 6) * 0.5, 1) < 0.05) & (Z < 20) & (Z > 2.4), "steel2")
        m.cylinder((cx, 2, 8.6), 8.8, 1.7, "z", "orange")
        m.cylinder((cx, 2, 20), 9.0, 0.8, "z", "gunmetal")
        for k in range(16):                                                      # a handrail round the crown
            t = k * TAU / 16
            m.bar((cx + math.cos(t) * 8, 2 + math.sin(t) * 8, 20.6), (cx + math.cos(t) * 8, 2 + math.sin(t) * 8, 23), 0.28, "opt_yellow")
        m.fill((np.abs(r - 8) < 0.35) & (np.abs(Z - 23) < 0.35), "opt_yellow")
        m.cylinder((cx, 2, 24), 1.6, 1.2, "z", "gunmetal")
        m.cylinder((cx, 2, 25.2), 0.6, 1.2, "z", "war_red")
        for x in (cx + 3.2, cx + 5.4):                                             # ladder
            m.bar((x, -6.6, 1.4), (x, -6.6, 22.4), 0.35, "steel2")
        for z in np.arange(2.6, 22, 1.5):
            m.bar((cx + 3.2, -6.6, z), (cx + 5.4, -6.6, z), 0.28, "steel2")
        m.box(cx - 5, -6.6, 12.8, cx + 0.6, -5.2, 17.4, "stencil", only_solid=True)
        text(m, cx - 4, cx + 0.2, 14.4, -6.9, "dark", int(cx) + 31, 1.6)
    m.bar((-14, -10, 3), (14, -10, 3), 1.0, "pipe")
    for x in (-10, 10):
        m.bar((x, -10, 3), (x, -5.6, 3), 1.0, "pipe")
        m.cylinder((x, -10.4, 3), 1.6, 0.8, "y", "steel2")
        m.box(x - 2.6, -10.8, 1.4, x - 1.8, -9.2, 2.6, "gunmetal2")
        m.box(x + 1.8, -10.8, 1.4, x + 2.6, -9.2, 2.6, "gunmetal2")
    m.bar((0, -10, 3), (0, -10, 10), 0.9, "pipe")
    m.block(-2.6, -12, 9.4, 2.6, -9, 13.4, "copper", 0.5)
    m.sink(-2, 2, 10, 12.8, -12, 0.5, "gunmetal2")
    for x in (-1, 1):
        m.cylinder((x, -12.2, 11.6), 0.75, 0.6, "y", "ivory")
        m.bar((x, -12.4, 11.6), (x + 0.5, -12.4, 12), 0.2, "war_red")
    m.cylinder((0, -10, 6), 1.4, 0.7, "z", "steel2")
    q = np.hypot(X + 5, Z - 6)
    m.bar((-5, -10, 3), (-5, -10, 5), 0.5, "brass")
    m.fill((np.abs(Y + 10) < 0.4) & (((q < 1.8) & (q > 1.2)) | ((q < 1.5) & (np.abs(X + 5) < 0.3))), "war_red")
    for x in np.arange(-20, 20, 2):
        m.box(x, -13.6, 0.6, x + 1, -13.2, 1.4, "hazard")
    m.soft = False
    m.anchor("lights", 0, -10, 13)
    return m


def scrapwall(seed=51):
    """Rustbanner barricade: hull plates, a hatch and mesh welded edge to
    edge, propped from behind, razor wire on top, a rag banner."""
    m = V.Model(36, 14, 19)
    x, y, z = grid(m)
    rnd = random.Random(seed)
    n = noise3(m.g.shape, 5.0, seed)
    pal = (("olive", "olive2"), ("rust", "rust2"), ("ochre2", "bark"), ("opt_iron", "gunmetal2"), ("war_red2", "red_dark"))
    for i in range(5):
        x0, w = -17.5 + i * 7, 7.4
        h, lean, tilt = rnd.uniform(9.5, 13), rnd.uniform(-0.1, 0.1), rnd.uniform(-0.1, 0.1)
        c, c2 = pal[i]
        yy = y - z * lean - (0.8 if i % 2 else 0)
        on = (x >= x0) & (x <= x0 + w) & (np.abs(yy) <= 0.8) & (z < h + (x - x0) * tilt)
        on &= ~((n > 0.72) & (z > h - 4))                                      # bitten edges
        m.fill(on, c)
        front = on & (yy < -0.3)
        if i % 3 == 0:
            m.fill(front & (np.mod(x - x0, 1.4) < 0.6), c2)                       # corrugated
        elif i % 3 == 1:
            m.fill(front & ((np.abs(x - x0 - 3.7) < 0.3) | (np.abs(z - 5.5) < 0.3)), c2)
        else:
            q = np.hypot(x - x0 - 3.7, z - 6)
            m.fill(front & (q < 2.6) & (q > 1.9), "steel2")
            m.fill(front & (q < 1.9), c2)
        m.fill(front & (n > 0.62) & (n < 0.68), "rusty")
        for q in range(3):                                                     # weld beads along the joint
            m.dot(x0 + 0.2, -1 + 5 * lean, 2 + q * 3 + rnd.random(), "steel", 0.6)
        for (dx, dz) in ((0.9, 1.2), (w - 1, 1.2), (0.9, h - 1.8), (w - 1, h - 1.8)):
            m.dot(x0 + dx, -1.1 + dz * lean + (0.8 if i % 2 else 0), dz, "bare_metal", 0.45)
    m.bar((-17.5, -1.6, 9.6), (17.5, -1.2, 10.2), 0.6, "steel2")
    m.bar((-17, -1.6, 3.4), (17, -1.6, 2.8), 0.55, "rusty")
    for sx in (-13, 1, 13.5):
        m.bar((sx, 0.6, 9), (sx, 5.6, 0.4), 0.6, "opt_iron")
        m.bar((sx, 0.4, 0), (sx, 0.4, 15), 0.5, "steel")
    for k in range(70):                                                        # coiled wire
        t = k / 69.0
        a = k * 0.95
        m.dot(-13 + t * 26.5, 0.4 + math.cos(a) * 1.4, 14.6 + math.sin(a) * 1.4, "steel" if k % 6 else "bare_metal", 0.4)
    fold = -2.6 + 0.4 * np.sin(x * 1.7)
    rag = (x > -7.6) & (x < -0.6) & (np.abs(y - fold) < 0.5) & (z < 10) & (z > 3.4 + 1.2 * np.abs(np.sin(x * 1.3)))
    m.fill(rag, "banner")
    e = np.hypot(x + 4.1, z - 7)
    m.fill(rag & (e < 2) & (e > 1.3), "green_glow_dim")
    m.fill(rag & (np.abs(x + 4.1) < 0.4) & (z > 5) & (z < 9), "green_glow_dim")
    m.fill((m.g == 0) & (z < 1.4 * (1 - np.abs(y) / 5.5)) & (n > 0.4), "ter_dirt2")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def scrap_crate(seed=53):
    """Rustbanner supply crate: a welded box in angle iron, a stencil, a
    tarp and a jerrycan lashed on top."""
    m = V.Model(21, 17, 16)
    m.box(-9, -7, 0.5, 9, 7, 10.6, "olive2")
    for x in np.arange(-8, 8, 2):
        m.box(x, -7.3, 1.5, x + 1, 7.3, 9.4, "olive")
    for z in (0, 9.6):
        for y in (-7.6, 6.4):
            m.box(-9.6, y, z, 9.6, y + 1.2, z + 1.4, "rusty")
        for x in (-9.6, 8.4):
            m.box(x, -7.6, z, x + 1.2, 7.6, z + 1.4, "rusty")
    for x in (-9.6, 8.4):
        for y in (-7.6, 6.4):
            m.box(x, y, 0, x + 1.2, y + 1.2, 11, "ochre2")
            m.dot(x + 0.6, y - 0.1 if y < 0 else y + 1.3, 10.2, "bare_metal", 0.5)
    m.box(-3.6, -8, 3, 3.6, -7.2, 7.6, "ochre")
    m.box(-3.6, -8.2, 3, 3.6, -7.8, 3.4, "bark")
    X, Y, Z = m._grid()
    e = np.hypot(X, Z - 5.4)
    m.fill((e < 1.7) & (e > 1.0) & (Y < -7.6) & (Y > -8.4), "green_glow_dim")
    m.fill((np.abs(X) < 0.35) & (np.abs(Z - 5.4) < 1.9) & (Y < -7.6) & (Y > -8.4), "green_glow_dim")
    m.box(-7.4, -6, 10.6, 1.6, 5, 12.2, "fabric_rust")                            # rolled tarp and straps
    m.bar((-6.8, -4, 12.4), (1.2, -4, 12.4), 1.1, "fabric_rust")
    m.bar((-6.8, 3, 12.6), (1.2, 3, 12.6), 1.3, "fabric_rust")
    for x in (-5.4, -0.4):
        m.box(x, -6.4, 10.4, x + 0.6, 5.4, 13.9, "bark2", only_solid=True)
        m.box(x, -7.9, 8, x + 0.6, -7.4, 11, "bark2")
    m.block(3.4, -3, 10.8, 7.4, 0, 14.4, "war_red2", 0.4)                           # jerrycan
    m.box(4, -3.2, 11.6, 6.8, -2.8, 13.4, "red_dark")
    m.bar((4.2, -1.5, 14.6), (6.4, -1.5, 14.6), 0.4, "gunmetal2")
    m.dot(7, -1.5, 14.6, "brass", 0.6)
    m.cylinder((5.4, 3, 11), 1.6, 1.8, "z", "steel")
    return m


def main():
    fast = "--fast" in sys.argv
    kw = dict(blend=not fast, preview=not fast)
    shop().export("vx_ter_shop", **kw)
    hab().export("vx_ter_hab", **kw)
    lamp().export("vx_ter_lamp", **kw)
    mast().export("vx_ter_mast", **kw)
    solar().export("vx_ter_solar", **kw)
    tanks().export("vx_ter_tanks", **kw)
    scrapwall().export("vx_ter_scrapwall", **kw)
    scrap_crate().export("vx_ter_scrap_crate", **kw)


if __name__ == "__main__":
    main()
