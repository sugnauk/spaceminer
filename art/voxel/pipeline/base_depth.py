"""Galaxy at Large: DEPTH kit for bases and hangars (vx_bd_*). What gives the
home base, the hangars and your outposts height and layers, on top of the
station halls' terraces and channels (depth.py): the hub's dais, arches you
walk under, roof beams with hanging lamps, bay trusses and pillars, the hull
that drops away below the walls, and an outpost's pipe racks, masts and tanks.
Placed by godot/src/stations/deck_depth.gd and planets/claim_depth.gd.

Run from the repo root:
    python3 art/voxel/pipeline/base_depth.py [names...] [--fast]

A floor tile is 16 x 16 voxels, x = east, +y voxel = NORTH, z = up; the camera
sees top and SOUTH (-y) faces. Built on finer.py, so sizes
are world voxels and every cell is half of one.

| Model | Size | What |
|---|---|---|
| vx_bd_dais | 102x102x6 | the round dais under the hub's holo table |
| vx_bd_arch | 74x9x46 | a white portal over a four-tile passage |
| vx_bd_beam | 158x9x50 | timber roof beam on two posts, three lamps hung from it |
| vx_bd_pilaster | 12x7x34 | wall rib with a light slot |
| vx_bd_skirt, _v2.._v4 | 16x7x42 | the hull below a south wall |
| vx_bd_pillar | 18x18x64 | hangar column |
| vx_bd_truss, _v2, _v3 | 32x9x14 | bay truss: plain, with a lamp, with looped cable |
| vx_bd_hoist | 26x20x40 | crane trolley with its hook block |
| vx_bd_curb | 16x4x5 | lit coaming along a bay's trench |
| vx_bd_rack, _v2 | 48x12x26 | outpost pipe rack on legs |
| vx_bd_mast | 16x16x58 | outpost floodlight mast |
| vx_bd_tanks | 40x22x24 | outpost storage tanks |
| vx_bd_berm, _v2 | 46x18x16 | rock and spoil heaped at the plot's edge |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
from finer import K, KI, KL, V, noise3  # noqa: E402

line3 = KL.line3


def model(x, y, z, soft=True):
    """In half-size blocks; soft False for a piece that stands end to end with the next."""
    m = V.Model(x, y, z)
    m.soft = soft
    return m


def face(m, x0, x1, z0, z1, mat, depth=0.5):
    """Paints the south face (whatever stands foremost) over x0..x1, z0..z1."""
    X, Y, Z = np.broadcast_arrays(*m._grid())
    on = m.g != 0
    first = np.where(on.any(axis=1), np.argmax(on, axis=1), 10 ** 6)[:, None, :]
    j = np.arange(m.sy)[None, :, None]
    m.fill(on & (j >= first) & (j < first + int(depth * 2)) & (X > x0) & (X < x1) & (Z > z0) & (Z < z1), mat)


def studs(m, pts, y, mat, r=0.55):
    """Bolt heads on a south face that stands at y."""
    for x, z in pts:
        m.dot(x, y, z, mat, r)


def annulus(m, r0, r1, z0, z1, mat, more=None):
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    on = (r >= r0) & (r < r1)
    m.col(on if more is None else on & more, z0, z1, mat)


# ============================================================ the home base


def dais():
    m = model(102, 102, 6, False)
    X, Y = K.xy(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)

    def joint(n, rr, off=0.0):                               # radial joints between n slabs, as wide all the way in
        q = ((a / math.tau + 0.5) * n + off) % 1.0
        return np.minimum(q, 1 - q) * math.tau / n * rr < 0.3
    annulus(m, 0, 49.5, 0, 0.5, "rock4")
    annulus(m, 0, 50, 0.5, 1.5, "rock4")
    annulus(m, 48.4, 49.6, 1.5, 2, "ivory2")                 # the lower step's nosing
    annulus(m, 0, 48.4, 1.5, 2, "ivory2", ~joint(36, 48))
    annulus(m, 0, 46.4, 2, 3, "cyan_dim")                    # the light under the top step
    annulus(m, 0, 45.4, 2, 3, "rock3")
    annulus(m, 0, 46.6, 3, 3.5, "rock4")
    annulus(m, 0, 47, 3, 3.5, "ivory2", r > 45.2)
    annulus(m, 45.6, 46.6, 3.5, 4, "gold2")
    annulus(m, 0, 44.9, 3.5, 4, "ivory2")
    for r0, r1, n, mat in ((33, 45, 24, "rock4"), (20, 32, 16, "ore_grey")):
        ring = (r > r0) & (r < r1)
        m.col(ring & (np.floor((a + math.pi) / math.tau * n) % 2 == 0), 3.5, 4, mat)
        edge = ring & (joint(n, r) | (r < r0 + 0.5) | (r > r1 - 0.5))
        m.col(edge, 3.5, 4, 0)                               # each slab stands in its own joint
        m.col(edge, 3, 3.5, "rock2")
    for rr in (32.5, 19.6):
        m.col(np.abs(r - rr) < 0.5, 3.5, 4, "rock2")
    m.col(np.abs(r - 38.5) < 0.9, 3.5, 4, 0)                 # a thread of light let into the stone
    m.col(np.abs(r - 38.5) < 0.9, 3, 3.5, "rock2")
    m.col(np.abs(r - 38.5) < 0.4, 3, 3.5, "cyan_dim")
    for k in range(24):                                      # a gold pin in every other slab's foot
        if k % 2:
            t = (k + 0.5) / 24 * math.tau - math.pi
            m.col(np.hypot(X - math.cos(t) * 42.5, Y - math.sin(t) * 42.5) < 0.8, 3.5, 4, "gold2")
    return m


def arch():
    m = model(74, 9, 46)
    for s in (-1, 1):
        c = 34.0 * s
        m.block(c - 3, -4, 0, c + 3, 4, 3.5, "rock3", r=1)
        m.block(c - 2.7, -3.5, 3.5, c + 2.7, 3.5, 4.5, "gold2", r=1)
        m.block(c - 2.5, -3, 4, c + 2.5, 3, 40, "ivory2", r=1)
        m.box(c - 1.5, -3.5, 5.5, c + 1.5, -2.5, 34.5, "rock4")    # the light slot in its own frame
        m.box(c - 0.5, -4, 6.5, c + 0.5, -3, 33.5, "window_dim")
        for z in (12, 24):
            m.block(c - 3, -4, z, c + 3, 4, z + 1.5, "rock4", r=1)
            m.block(c - 2.7, -3.7, z + 1.5, c + 2.7, 3.7, z + 2, "gold2", r=1)
        line3(m, (31.5 * s, 0, 31), (23.0 * s, 0, 38.5), "ivory2", r=1.5)
        line3(m, (31.5 * s, -1.6, 30.4), (23.0 * s, -1.6, 37.9), "gold2", r=0.55)
    m.box(-37, -3, 38, 37, 3, 41, "ivory2")
    m.box(-37, -3.5, 40.5, 37, 3.5, 41.5, "rock4")
    m.box(-37, -4, 41.5, 37, 4, 43.5, "ivory2")
    m.paint_top(K.ring_of_rect(m, -36, -3, 36, 3, w=0.5), "gold2", depth=0.5)
    for x in range(-30, 31, 10):                             # joints across the lintel
        m.box(x - 0.25, -4, 41.5, x + 0.25, 4, 43.5, "rock4", only_solid=True)
    m.box(-30.5, -1.5, 42.5, 30.5, 1.5, 43.5, "rock3")       # the dark inlay along its top
    m.box(-28, -3.5, 38.8, 28, -2.5, 39.6, "window_dim")
    for x in range(-24, 25, 12):                             # downlights
        m.cylinder((x, 0, 36.5), 1.9, 1.5, "z", "gunmetal")
        m.cylinder((x, 0, 36), 1.3, 0.5, "z", "lamp_amber")
        m.box(x - 1, -2, 36.5, x + 1, -1.5, 37.5, "lamp_amber")
    rnd = random.Random(5)
    for x in (-33, 33):                                      # a trailing plant on each shoulder
        m.block(x - 3, -4, 40.5, x + 3, -2, 43, "bark2", r=0.5)
        for k in range(4):                                   # tails of leaf, each to its own length
            sx = x - 2.4 + k * 1.6
            z, end = 42.5, rnd.uniform(27, 38)
            while z > end:
                m.dot(sx, -4.0, z, "leaf3", 0.45)
                for side in (-1, 1):
                    m.bar((sx, -4.0, z), (sx + side * 1.1, -4.2, z - 0.8), 0.5, ("leaf1", "leaf2")[side > 0], 0.35)
                sx += rnd.uniform(-0.3, 0.3)
                z -= rnd.uniform(1.0, 1.5)
        for k in range(6):
            m.ellipsoid((x - 2.5 + k, -2.8 + 0.4 * (k % 2), 43), (1.2, 1.0, 1.1), ("leaf1", "leaf2", "leaf3")[k % 3])
    return m


def beam():
    m = model(158, 9, 50)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    for s in (-1, 1):
        c = 76.0 * s
        m.block(c - 2.5, -3, 0, c + 2.5, 3, 44, "wood_warm2", r=0.7)
        m.block(c - 3, -4, 0, c + 3, 4, 2.5, "bark2", r=0.7)
        m.block(c - 2.8, -3.5, 2.5, c + 2.8, 3.5, 3, "brass", r=0.7)
        for x in (-1.2, 0.4):                                # long grain down the post
            m.box(c + x, -3.2, 5, c + x + 0.5, -2.5, 40, "bark", only_solid=True)
        line3(m, (74.0 * s, 0, 31), (62.0 * s, 0, 42), "bark", r=1.5)
        for x, z in ((74.0, 31.5), (62.5, 41.5)):            # pegs at both ends of the brace
            m.cylinder((x * s, -2.0, z), 0.7, 1.2, "y", "brass")
    m.box(-79, -3, 42, 79, 3, 48, "wood_warm2")
    for y in (-1, 1):                                        # three boards side by side, a groove between
        m.box(-79, y - 0.25, 47.5, 79, y + 0.25, 48, 0)
    grain = noise3((m.sx, m.sy, 1), 1.0, 4)[:, :, 0]
    long = np.repeat(noise3((m.sx // 14 + 1, m.sy, 1), 2.0, 9), 14, axis=0)[:m.sx, :, 0]
    top = (long > 0.62) & (grain > 0.2)
    m.fill(top[:, :, None] & (Z > 47) & (Z < 48), "wood_warm", only_solid=True)
    face(m, -79, 79, 42, 43, "bark")
    face(m, -79, 79, 45, 45.5, "bark")                       # a grain line along its face
    for x in (-60, -20, 20, 60):                             # brass straps, bolted
        m.box(x - 1, -3.5, 41.5, x + 1, 3.5, 48.5, "brass")
        studs(m, ((x, 43.5), (x, 46.5)), -3.6, "gold2", 0.5)
    for i, x in enumerate((-40.0, 0.0, 40.0)):               # lamps on cords
        z = (29, 25, 29)[i]
        m.bar((x + 0.5, 0.5, z + 2), (x + 0.5, 0.5, 42), 0.4, "bark2")
        m.ellipsoid((x + 0.5, 0.5, z), (4.2, 4.0, 3.4), "fabric_oat")
        m.fill((Z < z - 1.5) & (Z > z - 6) & (np.abs(X - x) < 6) & (np.abs(Y) < 6), 0)
        m.cylinder((x + 0.5, 0.5, z - 2), 3.9, 0.5, "z", "brass")
        m.cylinder((x + 0.5, 0.5, z - 3), 2.6, 1, "z", "lamp_amber")
        m.cylinder((x + 0.5, 0.5, z + 3), 1.2, 1, "z", "brass")
    return m


def pilaster():
    m = model(12, 7, 34)
    m.block(-5, -2, 0, 5, 3, 3.5, "rock3", r=0.7)
    m.box(-4.5, -1.5, 3.5, 4.5, 3, 4, "gold2")
    m.box(-4, -1, 4, 4, 3, 30, "ivory2")
    m.box(-1.5, -1.5, 5.5, 1.5, -1, 27.5, "rock4")
    m.box(-0.75, -2, 6, 0.75, -1, 27, "window_dim")
    for s in (-1, 1):
        m.box(2.5 * s - 0.4, -1.5, 5, 2.5 * s + 0.4, -1, 28, "gold2")
    m.box(-5, -2, 28.5, 5, 3, 29, "rock4")
    m.box(-6, -3, 29, 6, 3, 31.5, "ivory2")
    m.paint_top(K.ring_of_rect(m, -5.5, -2.5, 5.5, 3, w=0.5), "gold2", depth=0.5)
    return m


def skirt(v):
    """The hull under a south wall: a lip, a deck's worth of plating, then
    ribs and tanks fading out below."""
    m = model(16, 7, 42, False)
    m.box(-8, 0, 0, 8, 3, 41, "gunmetal2")
    m.box(-8, -3, 36, 8, 3, 41, "gunmetal")
    m.box(-8, -3, 40, 8, -2.5, 41, 0)                        # the lip's rolled edge
    m.box(-8, -3, 36, 8, -2.5, 36.5, 0)
    face(m, -8, 8, 37, 39, "gunmetal2")
    face(m, -7, 7, 37.5, 38.5, "window_dim")
    m.box(-8, -1, 17, 8, 0, 34, "opt_iron")
    m.box(-8, -1, 25, 8, -0.5, 25.5, "gunmetal2")            # seams between the plates
    m.box(-8, -1.5, 33.5, 8, 0, 34.5, "steel2")
    m.box(-8, -2, 14, 8, 0, 16.5, "steel2")
    m.box(-8, -2, 15, 8, -1.5, 15.5, "gunmetal")
    studs(m, [(x, z) for x in (-6, -2, 2, 6) for z in (18.2, 32.2)], -1.1, "steel2", 0.45)
    if v == 0:
        m.box(-8, -2, 17, -6, 0, 36, "steel2")
        m.box(-7.25, -2.5, 18, -6.75, -1.5, 35, "gunmetal")
        m.box(0.25, -1, 17, 0.75, -0.5, 33.5, "gunmetal2")
        m.box(3, -1.5, 27, 7, -0.5, 31, "gunmetal")          # a hatch
        m.box(3.5, -1.5, 27.5, 6.5, -1, 30.5, "opt_iron")
        m.dot(6, -1.7, 29, "steel2", 0.5)
    elif v == 1:                                             # two cabins' windows
        for x in (-6, 1):
            m.box(x, -2, 27, x + 5, 0, 33, "gunmetal")
            m.box(x + 0.75, -2, 27.75, x + 4.25, -1.5, 32.25, 0)
            m.box(x + 0.75, -1.5, 27.75, x + 4.25, -1, 32.25, "window_dim")
            m.box(x + 2, -1.5, 29, x + 3, -1, 31, "window")
            m.box(x + 2.25, -2, 27.75, x + 2.75, -1.5, 32.25, "gunmetal")
            m.box(x - 0.3, -2.5, 26.5, x + 5.3, 0, 27, "steel2")   # its sill
    elif v == 2:                                             # pipes down the side
        for x, mat in ((-4, "copper"), (0, "pipe"), (4, "steel2")):
            m.cylinder((x, -1.5, 3), 1.4, 32, "z", mat)
            for z in (16.5, 29):
                m.cylinder((x, -1.5, z), 1.9, 1, "z", "gunmetal")
        for z in (9, 22):
            m.box(-6, -3, z, 6, 0, z + 1.5, "gunmetal")
            studs(m, ((-5.2, z + 0.75), (-2, z + 0.75), (2, z + 0.75), (5.2, z + 0.75)), -3, "steel2", 0.45)
    else:                                                    # a vent
        m.box(-6, -2, 19, 6, 0, 33, "gunmetal")
        m.box(-5, -2, 20.5, 5, -1, 31.5, 0)
        m.box(-5, -1.5, 20.5, 5, -0.5, 31.5, "ember")
        for z in np.arange(21, 31.5, 1.5):                   # slats over the glow
            m.box(-5, -2, z, 5, -1.5, z + 0.5, "gunmetal2")
        studs(m, ((-5.5, 19.7), (5.5, 19.7), (-5.5, 32.3), (5.5, 32.3)), -2, "steel2", 0.45)
    for x in (-6, 2):                                        # lower ribs
        m.box(x, -2, 0, x + 3, 0, 14, "gunmetal")
        m.box(x + 1.25, -2, 1, x + 1.75, -1.5, 13, "gunmetal2")
    if v in (0, 3):
        m.cylinder((-8, -1.5, 6), 2.4, 16, "x", "opt_iron")
        for x in (-5, 4.5):
            m.cylinder((x, -1.5, 6), 2.8, 1, "x", "gunmetal")
    m.dot(6.5, -2.4, 15.5, "lamp_red_dim" if v % 2 else "cyan_dim", 0.8)
    return m


# ============================================================== the hangars


def pillar():
    m = model(18, 18, 64)
    X, Y = K.xy(m)
    m.block(-9, -9, 0, 9, 9, 3.5, "gunmetal", r=1.5)
    ring = K.ring_of_rect(m, -8, -8, 8, 8, w=1.5)
    m.col(ring, 3.5, 4, "hazard")
    m.col(ring & ((X + Y) % 4 < 2), 3.5, 4, "hazard_k")
    for x in (-7.5, 7.5):                                    # holding-down bolts
        for y in (-7.5, 7.5):
            m.cylinder((x, y, 3.5), 0.9, 1.2, "z", "steel2")
    m.block(-6, -6, 4, 6, 6, 7.5, "gunmetal2", r=0.7)
    m.box(-6, -5, 7.5, -3, 5, 60, "opt_iron")                # an H section
    m.box(3, -5, 7.5, 6, 5, 60, "opt_iron")
    m.box(-3, -1, 7.5, 3, 1, 60, "gunmetal2")
    for k, z in enumerate(range(10, 56, 7)):                 # lacing in the web
        s = 1 if k % 2 else -1
        line3(m, (-3 * s, -2, z), (3 * s, -2, z + 6), "steel2", r=0.7)
    for x in (-6, 5):
        m.box(x, -5.5, 7.5, x + 1, -5, 60, "steel2")
        studs(m, [(x + 0.5, z) for z in range(10, 58, 4)], -5.6, "gunmetal", 0.4)
    m.block(-7, -7, 20, 7, 6, 23, "orange2", r=0.7)
    m.box(-7, -7, 21.25, 7, -6.5, 21.75, "gunmetal")
    m.block(-4, -7, 26, 4, -5, 37, "gunmetal", r=0.5)        # the bay's panel
    m.box(-3, -7.5, 29, 3, -6.5, 35.5, "steel2")
    m.box(-2.5, -8, 29.5, 2.5, -7, 35, "cyan_dim")
    for z, w in ((33.7, 3.6), (32.4, 2.2), (31.1, 3.0)):     # lines of text on it
        m.box(-2, -8, z, -2 + w, -7.5, z + 0.5, "cyan")
    for x, c in ((-2.5, "lamp_green"), (-0.8, "steel2"), (0.8, "steel2"), (2.5, "lamp_red_dim")):
        m.dot(x, -7.1, 27.5, c, 0.6)
    m.cylinder((7.3, 2, 4), 1.2, 54, "z", "copper")
    m.cylinder((7.3, -0.8, 4), 0.7, 54, "z", "steel2")
    for z in (14, 32, 48):
        m.box(5, -2, z, 9, 4, z + 1, "steel2")
    m.block(-8, -8, 56, 8, 8, 62, "gunmetal", r=1.5)
    m.box(-6.5, -8, 57.5, 6.5, -7.5, 60.5, 0)
    m.box(-6.5, -7.5, 57.5, 6.5, -7, 60.5, "gunmetal2")
    m.box(-6, -7.5, 58, 6, -7, 60, "lamp_amber")
    m.paint_top(K.ring_of_rect(m, -7, -7, 7, 7), "steel2", depth=0.5)
    return m


def truss(v):
    m = model(32, 9, 14, False)
    for y in (-4, 2):                                        # each chord an I: two flanges and a web
        for z, mat in ((11, "steel2"), (4, "opt_iron")):
            m.box(-16, y, z, 16, y + 2, z + 0.5, mat)
            m.box(-16, y, z + 1.5, 16, y + 2, z + 2, mat)
            m.box(-16, y + 0.5, z, 16, y + 1.5, z + 2, mat)
    for k in range(4):
        x = -16 + k * 8
        for y in (-3.0, 3.0):
            line3(m, (x + 0.6, y, 6), (x + 4, y, 10.5), "steel2", r=0.6)
            line3(m, (x + 4, y, 10.5), (x + 7.4, y, 6), "steel2", r=0.6)
        m.box(x, -2, 11, x + 1, 2, 12, "steel2")
        m.box(x + 2.75, -3.75, 9.5, x + 5.25, -3, 11.5, "opt_iron")   # gusset plates with their bolts
        m.box(x, -3.75, 5, x + 1.5, -3, 7, "opt_iron")
        studs(m, ((x + 3.5, 10.5), (x + 4.5, 10.5), (x + 0.75, 6.2)), -3.9, "gunmetal", 0.4)
    if v == 1:                                               # a work light
        for x in (-5, 5):
            m.box(x - 0.5, -0.5, 3, x + 0.5, 0.5, 11, "gunmetal")
        m.block(-7, -3, 1, 7, 3, 4, "gunmetal", r=1)
        for x in np.arange(-5.5, 6, 1.5):                    # cooling fins along its back
            m.box(x, -2.5, 4, x + 0.5, 2.5, 4.5, "gunmetal")
        m.box(-6, -3, 1.5, 6, -2.5, 3, "lamp_amber")
        m.box(-0.25, -3, 1.5, 0.25, -2.5, 3, "gunmetal")
        m.box(-6, -2, 0.5, 6, 2, 1, "lamp_amber")
    elif v == 2:                                             # cable in loops
        for x0, mat, d in ((-13, "orange2", 3.5), (-3, "dark", 4.5), (6, "copper", 3.0)):
            m.sag((x0, -3.8, 5), (x0 + 8, -3.8, 5), d, 0.65, mat)
            for x in (x0, x0 + 8):                           # its clips
                m.box(x - 0.5, -4.5, 4, x + 0.5, -3, 6, "gunmetal")
    return m


def hoist():
    m = model(26, 20, 40)
    X, Y = K.xy(m)
    m.block(-12, -8, 33, 12, 8, 37.5, "opt_yellow2", r=1)
    ring = K.ring_of_rect(m, -11.5, -7.5, 11.5, 7.5, w=1.5)
    m.col(ring, 37, 37.5, "hazard")
    m.col(ring & ((X + Y) % 4 < 2), 37, 37.5, "hazard_k")
    m.block(-5, -5, 37, 5, 5, 39, "gunmetal", r=1)           # the motor, finned
    for y in np.arange(-4, 4.5, 1.5):
        m.box(-4, y, 39, 4, y + 0.5, 39.5, "steel2")
    m.box(-9, -8.5, 34.5, 9, -7.5, 36, "gunmetal2")          # its plate
    studs(m, ((-8, 35.25), (8, 35.25)), -8.5, "steel2", 0.45)
    for x in (-10, 7):
        m.box(x, -9, 31, x + 3, 9, 35, "gunmetal2")
        for y in (-6.5, 6.5):                                # wheels on the rail
            m.cylinder((x - 0.5, y, 32), 2, 4, "x", "steel2")
            m.cylinder((x - 1, y, 32), 0.8, 5, "x", "gunmetal")
    m.cylinder((-6, 0, 31), 3.2, 12, "x", "steel2")          # the drum, cable laid round it
    for x in np.arange(-5, 5.5, 1):
        m.cylinder((x, 0, 31), 3.6, 0.5, "x", "steel")
    for x in (-6.5, 5.5):
        m.cylinder((x, 0, 31), 4.2, 1, "x", "gunmetal")
    for x in (-1.75, 1.75):
        m.bar((x, -0.5, 13), (x, -0.5, 30), 0.45, "steel")
    m.block(-4, -3, 8, 4, 3, 14, "opt_yellow2", r=1)
    m.block(-4, -3, 10, 4, 3, 12, "hazard_k", r=1)
    m.cylinder((0, -3.5, 11), 1.6, 7, "y", "steel2")         # the sheave's pin
    KI.ring_xz(m, 0, 4, 1.9, 3.7, -1, 1, "steel2")
    m.box(-4, -1, 4.5, -1.5, 1, 6.5, 0)                      # the hook's mouth
    m.bar((-1.6, 0, 7.4), (-3.4, 0, 5.4), 0.45, "orange2")   # and its latch
    m.cylinder((0, 0, 6.5), 1.1, 2, "z", "steel2")
    for x in (-9.5, 9.5):
        m.cylinder((x, -6, 37.5), 1.2, 0.5, "z", "gunmetal")
        m.dot(x, -6, 38.3, "lamp_amber", 0.9)
    return m


def curb():
    m = model(16, 4, 5, False)
    X, Y = K.xy(m)
    m.box(-8, -2, 0, 8, 2, 3.5, "gunmetal")
    m.box(-8, -1.5, 3.5, 8, 1.5, 4, "hazard")
    m.col((np.abs(Y) < 1.5) & ((X + Y) % 8 < 4), 3.5, 4, "hazard_k")
    m.box(-7, -2, 1, 7, -1.5, 2.5, "gunmetal2")
    m.box(-6.5, -2, 1.5, 6.5, -1.5, 2, "window_dim")
    return m


# ============================================================= the outposts


def rack(v):
    m = model(48, 12, 26)
    for x in (-20, 19):
        for y in (-5, 4):
            m.box(x, y, 0, x + 2, y + 2, 21, "opt_iron")
            m.box(x + 0.75, y - 0.1, 2, x + 1.25, y + 0.5, 20, "gunmetal")
        m.box(x, -5, 13, x + 2, 6, 14.5, "steel2")
        m.block(x - 1, -6, 0, x + 3, 6, 1, "gunmetal", r=0.5)
        for y in (-5.5, 5.5):
            m.dot(x - 0.5, y, 1.1, "steel2", 0.5)
            m.dot(x + 2.5, y, 1.1, "steel2", 0.5)
        line3(m, (x + 1, -4, 2), (x + 1, 4, 12), "steel2", r=0.6)
        line3(m, (x + 1, 4, 2), (x + 1, -4, 12), "steel2", r=0.6)
    for y in (-5, 5):                                        # two long rails and cross ties, not a slab
        m.box(-24, y, 19.5, 24, y + 1, 21, "opt_iron")
    for x in range(-22, 23, 6):
        m.box(x, -5, 20, x + 1, 6, 21, "opt_iron")
    runs = ((-3, 23, 1.9, "white2"), (1.5, 23, 1.5, "copper"), (4.6, 22.5, 1.1, "orange2")) if v == 0 \
        else ((-2.6, 23, 2.3, "teal2"), (3, 23, 2.0, "steel2"))
    for y, z, r, mat in runs:
        m.cylinder((-24, y, z), r, 48, "x", mat)
        for x in (-14, 6):                                   # flanged joints
            m.cylinder((x, y, z), r + 0.8, 0.6, "x", "gunmetal")
            m.cylinder((x + 0.9, y, z), r + 0.8, 0.6, "x", "gunmetal")
        for x in (-20, 0, 20):                               # saddles that hold it down
            m.box(x - 0.5, y - r - 0.3, 20.5, x + 0.5, y + r + 0.3, z, "steel2", only_empty=True)
        m.cylinder((-6, y, z), r + 0.15, 1.5, "x", "hazard" if r > 1.8 else "white2")   # what is in it
    m.cylinder((-24, 0, 16), 1.4, 48, "x", "rusty")
    for x in (-10, 8):
        m.cylinder((x, 0, 16), 2.0, 1, "x", "gunmetal")
    if v:                                                    # a valve and a cabinet
        KI.ring_xz(m, 4, 16, 2.4, 3.2, -5, -4.2, "red")
        for q in range(3):
            t = q / 3 * math.tau + 0.5
            m.bar((4, -4.6, 16), (4 + math.cos(t) * 2.8, -4.6, 16 + math.sin(t) * 2.8), 0.4, "red")
        m.cylinder((4, -4.6, 16), 0.7, 4, "y", "steel2")
        m.block(-12, -4, 0, -3, 2, 11, "olive", r=0.5)
        m.box(-11.5, -4.5, 1, -3.5, -4, 10.5, "olive2")
        m.box(-7.75, -4.5, 1, -7.25, -4, 10.5, "gunmetal")
        m.box(-11, -5, 6, -8.25, -4, 9, "gunmetal")
        m.box(-10.5, -5, 6.5, -8.75, -4.5, 8.5, "green_glow_dim")
        for z in (3, 4.5):
            m.box(-6.5, -5, z, -4.25, -4, z + 0.5, "gunmetal")
        m.dot(-6.6, -4.7, 8, "steel2", 0.6)
    return m


def mast():
    m = model(16, 16, 58)
    X, Y = K.xy(m)
    m.block(-7, -7, 0, 7, 7, 3.5, "ter_conc2", r=1.5)
    ring = K.ring_of_rect(m, -5.5, -5.5, 5.5, 5.5, w=1)
    m.col(ring, 3, 3.5, "hazard")
    m.col(ring & ((X + Y) % 4 < 2), 3, 3.5, "hazard_k")
    m.block(-4, -4, 3.5, 4, 4, 4.5, "gunmetal", r=0.5)
    for x in (-2.5, 2.5):
        for y in (-2.5, 2.5):
            m.bar((x, y, 4), (x, y, 50), 0.6, "steel2")
    for k, z in enumerate(range(5, 48, 6)):
        s = 1 if k % 2 else -1
        for a, b in (((-2.5 * s, -2.5), (2.5 * s, -2.5)), ((-2.5, 2.5 * s), (-2.5, -2.5 * s)), ((2.5, -2.5 * s), (2.5, 2.5 * s))):
            m.bar((*a, z), (*b, z + 6), 0.45, "opt_iron")
        m.col(K.ring_of_rect(m, -3, -3, 3, 3), z, z + 0.7, "opt_iron")
    m.box(3, -3.5, 8, 6, 0, 14, "gunmetal")                  # its switch box, a cable up the leg
    m.dot(4.5, -3.6, 12.5, "lamp_green", 0.6)
    m.bar((3.6, -1.5, 14), (3.4, -1.5, 49), 0.45, "dark")
    m.box(-8, -4, 49, 8, 4, 50.5, "gunmetal")
    m.box(-8, -4, 50.5, 8, -3.5, 51.5, "steel2")
    for x in (-7, -2, 3):                                    # floodlights in their yokes
        m.block(x, -6, 50.5, x + 4, -2, 55, "gunmetal2", r=0.5)
        m.box(x + 0.5, -6.5, 51, x + 3.5, -5.5, 54.5, "steel2")
        m.box(x + 0.9, -7, 51.5, x + 3.1, -6, 54, "lamp_amber")
        for y in (-5, -4, -3):
            m.box(x + 0.5, y, 55, x + 3.5, y + 0.5, 55.5, "gunmetal")
    m.bar((0, 0.5, 50), (0, 0.5, 56), 0.45, "steel2")
    m.dot(0, 0.5, 56.5, "lamp_red", 0.8)
    return m


def tanks():
    m = model(40, 22, 24)
    X, Y = K.xy(m)
    m.block(-20, -11, 0, 20, 11, 2, "ter_conc2", r=1)
    ring = K.ring_of_rect(m, -19.5, -10.5, 19.5, 10.5)
    m.col(ring, 1.5, 2, "hazard")
    m.col(ring & ((X + Y) % 4 < 2), 1.5, 2, "hazard_k")
    for i, x in enumerate((-12.0, 1.0)):
        c = "white2" if i else "ochre2"
        m.cylinder((x, 1, 2), 6.3, 16, "z", c)
        m.ellipsoid((x, 1, 18), (6.3, 6.3, 3.4), c)
        m.cylinder((x, 1, 2), 6.7, 1, "z", "gunmetal2")
        for z in (5, 14):
            m.cylinder((x, 1, z), 6.7, 1, "z", "gunmetal")
        m.cylinder((x, 1, 9.5), 6.4, 1.5, "z", "orange2" if i else "white2")   # what is in it
        for s in (-1, 1):                                    # a ladder up the front
            m.box(x + 0.5 + s * 1.5 - 0.25, -6.5, 2, x + 0.5 + s * 1.5 + 0.25, -6, 20, "steel2")
        for z in np.arange(3, 20, 1.5):
            m.box(x - 1, -6.5, z, x + 2, -6, z + 0.5, "steel2")
        for z in (6, 15):
            m.box(x - 1, -6, z, x + 2, -4.5, z + 0.5, "gunmetal")
        m.cylinder((x, 1, 21), 1.8, 0.7, "z", "gunmetal")    # hatch and vent on the crown
        m.dot(x, 1, 21.9, "steel2", 0.8)
        m.bar((x + 3, 3, 19), (x + 3, 3, 22.5), 0.6, "steel2")
    line3(m, (-12, -7.6, 4), (10, -7.6, 4), "copper", r=0.9)
    for x in (-15.5, -5.5, 5):
        m.box(x, -8.5, 2, x + 1, -6.7, 3.5, "gunmetal")
    m.cylinder((-6, -7.6, 5), 0.5, 1.5, "z", "steel2")       # a valve wheel on the line
    m.cylinder((-6, -7.6, 6.5), 1.6, 0.5, "z", "red")
    m.block(10, -6, 2, 18, 6, 12, "opt_iron", r=0.7)         # the pump house
    m.box(11, -6.5, 5.5, 17, -5.5, 10.5, "gunmetal")
    m.box(11.5, -7, 6, 16.5, -6, 10, "dark")
    m.box(12, -7, 7, 14, -6.5, 9, "green_glow_dim")
    m.dot(15.5, -7, 8.6, "lamp_amber", 0.5)
    m.dot(15.5, -7, 7.2, "steel2", 0.5)
    for z in (2.75, 3.75):
        m.box(11.5, -6.5, z, 16.5, -5.5, z + 0.5, "gunmetal2")
    m.cylinder((14, 0, 12), 2.6, 2.5, "z", "gunmetal2")      # its fan
    m.cylinder((14, 0, 14), 2.0, 0.5, "z", "dark")
    for q in range(4):
        t = q * math.pi / 2 + 0.4
        m.bar((14, 0, 14.2), (14 + math.cos(t) * 1.8, math.sin(t) * 1.8, 14.2), 0.4, "steel2")
    return m


def berm(v):
    m = model(46, 18, 16, False)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    rnd = random.Random(60 + v)
    rough = noise3(m.g.shape, 9.0, 60 + v)
    fine = noise3(m.g.shape, 3.5, 80 + v)
    heap = []
    for _ in range(9):
        x = rnd.uniform(-17, 17)
        h = rnd.uniform(5, 13) * (1 - abs(x) / 34)
        heap.append((x, rnd.uniform(-2, 3), h, (rnd.uniform(4, 8), rnd.uniform(4, 6), h), rnd.choice(("rock2", "rock3", "rock3", "rock4"))))
    light = {"rock2": "rock1", "rock3": "rock2", "rock4": "rock3"}
    dark = {"rock2": "rock3", "rock3": "rock4", "rock4": "rock4"}
    for x, y, h, r, mat in heap:                             # boulders: broken faces, a pale cap, a dark foot
        d = np.sqrt(((X - x) / r[0]) ** 2 + ((Y - y) / r[1]) ** 2 + (Z / r[2]) ** 2) + 0.42 * (rough - 0.5) + 0.12 * (fine - 0.5)
        on = d < 1
        m.fill(on, mat)
        m.fill(on & (Z > h * 0.62) & (rough < 0.55), light[mat])
        m.fill(on & (np.abs(rough - 0.5) < 0.022), dark[mat])         # cracks
    for _ in range(26):                                      # stones rolled to its foot
        x = rnd.uniform(-21, 21)
        r = rnd.uniform(0.7, 1.7)
        m.ellipsoid((x, rnd.uniform(-7, 6), r * 0.4), (r * 1.2, r, r * 0.9), rnd.choice(("rock2", "rock3", "rock4")), only_empty=True)
    return m


MODELS = {"vx_bd_dais": dais, "vx_bd_arch": arch, "vx_bd_beam": beam, "vx_bd_pilaster": pilaster, "vx_bd_pillar": pillar,
          "vx_bd_hoist": hoist, "vx_bd_curb": curb, "vx_bd_mast": mast, "vx_bd_tanks": tanks}
for _v in range(4):
    MODELS["vx_bd_skirt" + ("_v%d" % (_v + 1) if _v else "")] = lambda v=_v: skirt(v)
for _v in range(3):
    MODELS["vx_bd_truss" + ("_v%d" % (_v + 1) if _v else "")] = lambda v=_v: truss(v)
for _v in range(2):
    MODELS["vx_bd_rack" + ("_v2" if _v else "")] = lambda v=_v: rack(v)
    MODELS["vx_bd_berm" + ("_v2" if _v else "")] = lambda v=_v: berm(v)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_bd_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        if n == "vx_bd_beam":                                # its posts, the lamps and the timber
            finer.export_cut(m, n, boxes=[(None, -58, None, None, None, 43), (58, None, None, None, None, 43), (-46, 46, None, None, 20, 43), (None, None, None, None, 41, None)])
            continue
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
