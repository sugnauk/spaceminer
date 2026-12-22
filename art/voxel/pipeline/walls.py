"""Interior walls in fine voxels: the station, hangar and ship hull walls
everybody shares, and the home base's own wall kit.

The first walls were 16 voxels to a tile with their fittings painted on the
face, one voxel deep, so a vent or a sign read as a pixel drawing. These are
built at twice that (manifest "fine": 0.5) with real depth: panels are sunk
behind their frames, and a fitting stands in a recess and sticks out of it.

    python3 art/voxel/pipeline/walls.py [names...] [--fast]

Coordinates are fine voxels, x = east, +y = north, z = up. The camera sees
the SOUTH (-y) face and the top, so every wall has a dressed cap as well.
orange / orange2 is the owner's livery slot. No per-voxel colour noise.

Shared, at the old names, sizes and places (every caller carries over):
vx_int_wall_back (+_v2.._v8 fittings, _window, _door)   back wall, 24 high
vx_int_deck_front (+_v2.._v8)                           a mezzanine's front
    both also in _white and the region kits (_clan, _hive, _gilt)
vx_int_hull_ew (+_v2.._v8), vx_int_hull_ns              ship hull, 13 high
vx_int_wall_low, _low_side                              cut-away wall, 7 high

The home base (stations/home_base.gd add_wall(), deck_depth.gd):
vx_bw_wall (+_v2.._v9)     panelled wall: a shelf niche, wall screen,
                           planted wall, painting, slatted wood and a lamp,
                           controls, a service hatch, a round porthole
vx_bw_ice_*, vx_bw_forge_*, vx_bw_den_*   the same set in another base's
                           character (LOOKS, LOOK_KINDS; stations/base_look.gd)
vx_bw_window               a wide window onto space
vx_bw_low (+_v2, _v3)      the cut-away south wall: a lit handrail; planted;
                           a ledge with somebody's things on it
vx_bw_side (+_v2)          the same along the east and west sides
vx_bw_flank (+_v2, _v3)    the base's outer hull stepping down from its side
vx_at_wall_wood (+_v2.._v4, _window), _low, _low_side   the timber wing
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import interior as I  # noqa: E402
import kit_lm as KL  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import leaves, model  # noqa: E402

M = V.M
line3 = KL.line3
FITTINGS = ("vent", "lamp", "cables", "sign", "pipes", "screen", "panel")


# ================================================================ helpers


def lights(m, *pts):
    """Light anchors at fine coordinates (stored in game units)."""
    for (x, y) in pts:
        m.anchor("lights", x / 2.0, y / 2.0)
    return m


def rod(m, x, y, z0, z1, r, mat):
    X, Y, Z = m._grid()
    m.fill((np.hypot(X - x, Y - y) <= r) & (Z >= z0) & (Z < z1), mat)


def bar(m, x0, x1, y, z, r, mat):
    X, Y, Z = m._grid()
    m.fill((X >= x0) & (X <= x1) & (np.hypot(Y - y, Z - z) <= r), mat)


def bar_ns(m, x, z, r, mat):
    X, Y, Z = m._grid()
    m.fill((np.hypot(X - x, Z - z) <= r) & (np.abs(Y) < 99), mat)


def ring(m, cx, cz, r0, r1, y0, y1, mat):
    X, Y, Z = m._grid()
    q = np.hypot(X - cx, Z - cz)
    m.fill((q >= r0) & (q < r1) & (Y >= y0) & (Y <= y1), mat)


def panel(m, x0, x1, z0, z1, y, mat="white", rim="white2", depth=1):
    """A panel sunk `depth` behind the face row at y, with a raised rim."""
    m.box(x0, y, z0, x1, y + 1, z1, rim)
    m.box(x0 + 1, y, z0 + 1, x1 - 1, y + depth, z1 - 1, 0)
    m.box(x0 + 1, y + depth, z0 + 1, x1 - 1, y + depth + 1, z1 - 1, mat)


def niche(m, x0, x1, z0, z1, y, back, depth=4):
    m.box(x0, y, z0, x1, y + depth, z1, 0)
    m.box(x0, y + depth, z0, x1, y + depth + 1, z1, back)


def rows(m, x0, z_top, y, art, cmap):
    """Lettering or a picture, one voxel a cell, on the row at y."""
    for r, row in enumerate(art):
        for c, ch in enumerate(row):
            if ch in cmap:
                z = z_top - r
                m.box(x0 + c, y, z, x0 + c + 1, y + 1, z + 1, cmap[ch])


def fitting(m, kind, z0, h, y, rnd):
    """A wall fitting in the 24 x h space above z0; y is the face row."""
    z1 = z0 + h
    mid = z0 + h / 2.0
    if kind == "vent":
        niche(m, -10, 10, z0 + 1, z1 - 1, y, "dark")
        for (a, b, c, d) in ((-11, 11, z0, z0 + 1), (-11, 11, z1 - 1, z1), (-11, -10, z0, z1), (10, 11, z0, z1)):
            m.box(a, y - 1, c, b, y + 2, d, "steel")
        for z in range(z0 + 2, z1 - 2, 3):                 # louvres, tipped out
            m.box(-10, y, z, 10, y + 1, z + 1, "steel2")
            m.box(-10, y + 1, z + 1, 10, y + 3, z + 2, "gunmetal")
        m.box(-0.9, y - 1, z0, 0.9, y, z1, "steel")
    elif kind == "lamp":
        niche(m, -6, 6, z0, z1, y, "gunmetal2", 3)
        m.box(-4, y + 1, z0 + 2, 4, y + 3, z1 - 2, "gunmetal")
        m.box(-2, y, z0 + 3, 2, y + 1, z1 - 3, "lamp_amber")
        for z in range(z0 + 3, z1 - 2, 4):                 # the cage
            m.box(-4, y - 1, z, 4, y, z + 1, "steel")
        for x in (-4, 3):
            m.box(x, y - 1, z0 + 2, x + 1, y + 1, z1 - 2, "steel")
        m.box(-5, y - 1, z1 - 2, 5, y + 2, z1, "steel2")
        lights(m, (0, y))
    elif kind == "cables":
        niche(m, -12, 12, z0, z1, y, "gunmetal2")
        for x, mat in ((-10, "steel2"), (-7, "teal2"), (7, "war_red2"), (10, "corv_gold2")):
            rod(m, x, y + 2, z0 - 4, z1 + 2, 1.2, mat)
        for z in (z0 + 1, z1 - 3):
            m.box(-12, y, z, -5, y + 1, z + 2, "steel")
            m.box(5, y, z, 12, y + 1, z + 2, "steel")
        m.box(-4, y - 1, mid - 5, 4, y + 4, mid + 5, "gunmetal")
        m.box(-3, y - 1, mid - 4, 3, y, mid + 4, "steel2")
        m.box(-2, y - 1, mid + 1, 2, y, mid + 3, "hazard")
        m.box(-2, y - 1, mid - 3, -1, y, mid - 2, "lamp_green")
        m.box(1, y - 1, mid - 3, 2, y, mid - 2, "lamp_red")
        bar(m, -7, -4, y + 1.5, mid, 0.9, "teal2")
        bar(m, 4, 7, y + 1.5, mid - 2, 0.9, "war_red2")
        lights(m, (0, y))
    elif kind == "sign":
        t = min(z1, z0 + 15)
        b = t - 12
        for x in (-8, 7):
            m.box(x, y - 1, b - 1, x + 1, y + 1, t + 1, "steel2")
        m.box(-11, y - 2, b, 11, y, t, "steel")
        m.box(-10, y - 2, b + 1, 10, y - 1, t - 1, "dark")
        glow = rnd.choice(("cyan_dim", "window_dim", "teal_glow_dim"))
        rows(m, -9, t - 3, y - 2, ["..a...", ".aa...", "aaaaaa", "aaaaaa", ".aa...", "..a..."], {"a": glow})
        rows(m, 0, t - 3, y - 2, [".w...w.w.", "w.w..w.w.", "www..www.", "w.w....w.", ".........", "ggggggg.."],
             {"w": "stencil", "g": "steel2"})
        lights(m, (-6, y))
    elif kind == "pipes":
        niche(m, -12, 12, z0, z1, y, "gunmetal2")
        for x, mat in ((-7, "copper"), (6, "pipe")):
            rod(m, x, y + 2, z0 - 4, z1 + 2, 2.3, mat)
            for z in (z0 + 1, z1 - 3):
                rod(m, x, y + 2, z, z + 2, 3.2, "steel2")
        bar(m, -7, 6, y + 2, mid, 1.6, "copper")
        ring(m, -0.5, mid, 2.6, 4.2, y - 2, y - 1, "war_red")
        m.box(-3.5, y - 2, mid - 0.5, 3, y - 1, mid + 0.5, "war_red")
        m.box(-1, y - 2, mid - 3.5, 0, y - 1, mid + 3.5, "war_red")
        m.box(-1, y - 1, mid - 0.5, 0, y + 1, mid + 0.5, "steel")
        ring(m, 9.5, z1 - 4, 0, 2.4, y - 1, y + 1, "ivory")
        m.box(9, y - 1, z1 - 4, 10, y, z1 - 2, "war_red")
    elif kind == "screen":
        m.box(-11, y - 2, z0, 11, y + 1, z1, "gunmetal")
        m.box(-10, y - 2, z0 + 2, 10, y - 1, z1 - 1, 0)
        m.box(-10, y - 1, z0 + 2, 10, y, z1 - 1, "corv_navy2")
        # a bar chart, a trend line and two rows of figures
        for k in range(5):
            m.box(-9 + k * 2, y - 1, z0 + 3, -8 + k * 2, y, z0 + 4 + rnd.randint(1, max(2, h - 9)), "cyan_dim")
        for k in range(8):
            z = z0 + 5 + int((h - 9) * (0.5 + 0.45 * math.sin(k * 0.9)))
            m.box(1 + k, y - 1, z, 2 + k, y, z + 1, "window_dim")
        m.box(-9, y - 1, z1 - 3, -2, y, z1 - 2, "cyan")
        m.box(1, y - 1, z1 - 3, 9, y, z1 - 2, "solar_line")
        m.box(8, y - 2, z0 + 0.4, 9, y - 1, z0 + 1, "lamp_green")
        m.box(-11, y - 3, z1 - 1, 11, y - 1, z1, "steel2")
        lights(m, (0, y))
    elif kind == "panel":
        niche(m, -10, 10, z0, z1, y, "dark")
        for x, mat in ((3, "war_red2"), (5, "corv_gold2"), (7, "teal2")):
            rod(m, x, y + 2.5, z0, z1, 0.9, mat)
        m.box(1, y + 3, mid - 2, 9, y + 4, mid + 2, "gunmetal")
        m.box(-9, y, z0 + 1, 1, y + 1, z1 - 1, "white2")               # the half still shut
        m.box(-8, y - 1, z0 + 2, 0, y, z1 - 2, "white")
        for k in range(4):
            m.box(-8 + k * 2, y - 1, z0 + 3, -7 + k * 2, y, z0 + 5, "hazard" if k % 2 == 0 else "hazard_k")
        m.box(-2, y - 2, mid - 1, -1, y - 1, mid + 2, "steel")
        m.box(9, y - 3, z0 + 1, 10, y + 1, z1 - 1, "white2")             # the half swung open
        for (a, b, c, d) in ((-11, 11, z0 - 1, z0), (-11, 11, z1, z1 + 1), (-11, -10, z0, z1), (10, 11, z0, z1)):
            m.box(a, y - 1, c, b, y + 1, d, "steel2")


def cap(m, z, y0, y1, lip="steel", core="gunmetal2", line="orange", pipes=("steel", "copper")):
    """A dressed wall top: a lip each side, a channel with two pipes in it."""
    m.box(-16, y0, z - 2, 16, y1, z, core)
    m.box(-16, y0, z - 1, 16, y0 + 1, z, lip)
    m.box(-16, y0 + 1, z - 1, 16, y0 + 2, z, line)
    m.box(-16, y1 - 1, z - 1, 16, y1, z, "gunmetal")
    if pipes:
        m.box(-16, y0 + 3, z - 2, 16, y1 - 1, z, 0)
        m.box(-16, y0 + 3, z - 3, 16, y1 - 1, z - 2, "dark")
        n = len(pipes)
        w = (y1 - y0 - 4) / float(n)
        for k, mat in enumerate(pipes):
            yy = y0 + 3 + w * (k + 0.5)
            m.box(-16, yy - w * 0.32, z - 2, 16, yy + w * 0.32, z - 1, mat)
        for x in (-9, 7):
            m.box(x, y0 + 3, z - 2, x + 2, y1 - 1, z, "gunmetal")


# ================================================================ stations


def _wall_back(kind=None, seed=0):
    m = model(32, 14, 48)
    m.box(-16, -1, 0, 16, 4, 48, "gunmetal2")
    m.box(-16, -3, 0, 16, 0, 46, "white2")
    # foot: a kick board with a light line sunk over it
    m.box(-16, -4, 0, 16, -1, 7, "gunmetal")
    m.box(-12, -4, 2, 12, -3, 5, 0)
    m.box(-12, -3, 2, 12, -2, 4, "cyan_dim")
    # livery rail
    m.box(-16, -4, 8, 16, -2, 11, "orange")
    m.box(-16, -4, 8, 16, -3, 9, "orange2")
    if kind is None:
        panel(m, -12, -0.5, 13, 34, -4, "white", "white2", 2)
        panel(m, 0.5, 12, 13, 34, -4, "white", "white2", 2)
        for x in (-10, 7):
            m.box(x, -3, 15, x + 3, -2, 16, "steel2")
        m.box(-1, -4, 22, 1, -3, 25, "cyan_dim")
    else:
        m.box(-12, -4, 13, 12, -3, 34, "white")
        fitting(m, kind, 14, 19, -4, random.Random(seed))
    # light cove under the header
    m.box(-12, -4, 36, 12, -3, 40, 0)
    m.box(-12, -3, 35, 12, -2, 40, "gunmetal")
    m.box(-11, -3, 36, 11, -2, 38, "window_dim")
    for x in (-9, -3, 3, 9):
        m.box(x - 1, -3, 36, x + 1, -2, 38, "lamp_amber")
    m.box(-16, -4, 40, 16, 0, 44, "gunmetal")
    # half pilasters at the joints, proud of everything
    for x0, x1, xi in ((-16, -13, -14), (13, 16, 13)):
        m.box(x0, -4, 0, x1, 4, 46, "gunmetal")
        m.box(xi, -4, 7, xi + 1, -3, 40, "gunmetal2")
        m.box(x0, -4, 8, x1, -3, 11, "orange2")
        for z in (14, 24, 34):
            m.box(x0 if x0 < 0 else x1 - 1, -4, z, (x0 if x0 < 0 else x1 - 1) + 1, -3, z + 1, "steel")
    cap(m, 48, -4, 4)
    return lights(m, (-9, -3), (-3, -3), (3, -3), (9, -3))


def wall_back_window():
    m = _wall_back()
    m.box(-13, -4, 12, 13, 1, 36, 0)
    m.box(-13, 1, 12, 13, 2, 36, "dark")
    X, Y, Z = m._grid()
    pane = (Y > 1) & (Y < 2) & (np.abs(X) < 13) & (Z > 12) & (Z < 36)
    m.fill(pane & (Z < 23), "corv_navy2")
    q = np.hypot(X + 17, Z - 2)
    m.fill(pane & (q < 21), "blue2")
    m.fill(pane & (q < 21) & (q > 19.4), "blue")
    m.fill(pane & (q < 18) & (np.sin(Z * 0.9 + X * 0.2) > 0.75), "solar_line")
    rnd = random.Random(4)
    for _ in range(16):
        x, z = rnd.randint(-12, 11), rnd.randint(13, 34)
        if math.hypot(x + 17, z - 2) > 22:
            m.box(x, 1, z, x + 1, 2, z + 1, rnd.choice(("lamp_white", "solar_line", "solar_line")))
    # reveal, mullion and a sill you could lean on
    for (a, b, c, d) in ((-14, -12, 11, 37), (12, 14, 11, 37), (-14, 14, 35, 37)):
        m.box(a, -4, c, b, 1, d, "white2")
    m.box(-1, -1, 12, 1, 1, 36, "gunmetal")
    m.box(-14, -4, 11, 14, 1, 13, "steel")
    return m


def wall_back_door():
    m = _wall_back()
    m.box(-12, -4, 0, 12, 1, 34, 0)
    for s in (-1, 1):                                       # two leaves, sunk
        a, b = sorted((s * 0.5, s * 10))
        m.box(a, 0, 1, b, 2, 31, "white2")
        m.box(a + 1, 0, 4, b - 1, 1, 12, 0)
        m.box(a + 1, 1, 4, b - 1, 2, 12, "white")
        m.box(a, 0, 13, b, 1, 16, "orange")
        a2, b2 = sorted((s * 3, s * 8))
        m.box(a2, 0, 19, b2, 1, 27, 0)
        m.box(a2, 1, 19, b2, 2, 27, "window_dim")
        m.box(s * 1.5 - 0.5, -1, 15, s * 1.5 + 0.5, 0, 21, "steel")
    m.box(-0.5, 1, 0, 0.5, 2, 31, "dark")
    m.box(-12, -4, 0, 12, 2, 1, "steel2")
    for s in (-1, 1):                                       # the frame and its light line
        a, b = sorted((s * 10, s * 13))
        m.box(a, -4, 0, b, 2, 34, "gunmetal")
        m.box(s * 10.5 - 0.5, -4, 1, s * 10.5 + 0.5, -3, 32, "cyan_dim")
    m.box(-13, -4, 31, 13, 2, 35, "gunmetal")
    for k in range(6):
        m.box(-12 + k * 4, -4, 32, -10 + k * 4, -3, 34, "hazard")
    m.box(-2, -4, 32, 2, -3, 34, "lamp_green")
    m.anchor("door", 0, -4)
    return lights(m, (0, -4))


def deck_front(kind=None, seed=0):
    m = model(32, 14, 48)
    m.box(-16, 0, 0, 16, 4, 48, "gunmetal2")
    m.box(-13, -2, 3, 13, 0, 21, "white2")
    if kind is None:
        panel(m, -12, -0.5, 4, 20, -3, "white", "white2", 2)
        panel(m, 0.5, 12, 4, 20, -3, "white", "white2", 2)
    else:
        m.box(-12, -3, 4, 12, -1, 20, "white")
        fitting(m, kind, 5, 14, -3, random.Random(seed))
    # the lit gallery line
    m.box(-13, 1, 22, 13, 2, 28, "gunmetal")
    m.box(-12, 0, 24, 12, 1, 26, "window_dim")
    for x in (-9, -3, 3, 9):
        m.box(x - 1, 0, 24, x + 1, 1, 26, "lamp_amber")
    m.box(-13, -2, 28, 13, 0, 38, "white2")
    for x0 in (-12, -4, 4):
        panel(m, x0, x0 + 8, 29, 36, -3, "white", "white2", 1)
    m.box(-13, -3, 36, 13, -1, 38, "orange")
    # columns
    for x0, x1, xb in ((-16, -12, -16), (12, 16, 15)):
        m.box(x0, -4, 0, x1, 4, 40, "gunmetal")
        m.box(x0, -4, 0, x1, -3, 4, "gunmetal2")
        m.box(x0, -4, 22, x1, -3, 24, "orange2")
        for z in (8, 16, 30):
            m.box(xb, -4, z, xb + 1, -3, z + 2, "steel")
        xl = x1 - 1 if x0 < 0 else x0
        m.box(xl, -4, 16, xl + 1, -3, 20, "cyan_dim")
    # fascia with downlights under its lip
    m.box(-16, -4, 40, 16, 0, 46, "white")
    m.box(-16, -4, 40, 16, -1, 41, "gunmetal")
    m.box(-16, -4, 43, 16, -3, 45, "orange")
    for x in (-11, -5, 1, 7):
        m.box(x, -3, 39, x + 3, -1, 40, "lamp_white")
    cap(m, 48, -4, 4, pipes=None)
    return lights(m, (-9.5, -3), (-3.5, -3), (2.5, -3), (8.5, -3))


# ================================================================ hulls


def hull_ew(kind=None, seed=0):
    """16 x 6 x 13 of a ship's hull wall: painted skin south, dressed cap."""
    m = model(32, 18, 26)
    m.box(-16, -4, 0, 16, 6, 26, "gunmetal2")
    m.box(-16, -5, 0, 16, -4, 24, "white2")
    m.box(-16, -6, 0, 16, -4, 3, "dark")
    m.box(-16, -6, 5, 16, -4, 9, "orange")
    m.box(-16, -6, 5, 16, -5, 6, "orange2")
    if kind is None:
        panel(m, -15.5, -0.5, 10, 22, -6, "white", "white2", 1)
        panel(m, 0.5, 15.5, 10, 22, -6, "white", "white2", 1)
        for x in (-14, -3, 2, 13):
            for z in (11, 20):
                m.box(x, -6, z, x + 1, -5, z + 1, "steel2")
    else:
        m.box(-15.5, -6, 10, 15.5, -4, 22, "white")
        fitting(m, kind, 11, 11, -6, random.Random(seed))
    m.box(-16, -6, 22, 16, -4, 26, "white")
    # the cut top: skin, a cable channel, the inner lining with its trim
    m.box(-16, -6, 25, 16, -4, 26, "white")
    m.box(-16, -4, 24, 16, 1, 26, 0)
    m.box(-16, -4, 23, 16, 1, 24, "dark")
    m.box(-16, -3, 24, 16, -1.5, 25, "steel2")
    m.box(-16, -0.9, 24, 16, 0, 25, "copper")
    for x in (-13, 3):                                       # ribs across it
        m.box(x, -4, 24, x + 2, 1, 26, "gunmetal")
    m.box(-16, 1, 24, 16, 2, 26, "orange")
    m.box(-16, 2, 24, 16, 6, 26, "gunmetal")
    # inside: lining and lamps (seen where a wall is turned)
    m.box(-16, 5, 4, 16, 6, 25, "gunmetal")
    for x in (-7, 9):
        m.box(x - 1, 5, 12, x + 1, 6, 14, "cyan")
    return lights(m, (-7, 5), (9, 5))


def across(m):
    """The same piece running north-south."""
    t = model(m.sy, m.sx, m.sz)
    t.g = np.ascontiguousarray(m.g.transpose(1, 0, 2))
    t.anchors = {k: [[-p[1], -p[0]] for p in v] for k, v in m.anchors.items()}
    return t


def wall_low():
    m = model(32, 8, 14)
    m.box(-16, -3, 0, 16, 3, 12, "white2")
    for s in (-1, 1):
        a, b = sorted((s * 3, s * 4))
        m.box(-16, a, 0, 16, b, 3, "gunmetal2")
        m.box(-16, a, 9, 16, b, 12, "white")
        for x in (-14, 1):
            m.box(x, a, 3, x + 13, b, 9, 0)
        for x in (-8, 8):
            m.box(x - 2, a, 1, x + 2, b, 2, "cyan_dim")
        for x in (-16, -1, 14):
            m.box(x, a, 3, x + 2, b, 9, "white")
    m.box(-16, -4, 12, 16, 4, 13, "gunmetal")
    m.box(-16, -3, 13, 16, 3, 14, "gunmetal")
    m.box(-16, -2, 13, 16, 2, 14, "orange")
    m.box(-16, -0.9, 13, 16, 0.9, 14, "orange2")
    for x0 in (-16, 14):
        m.box(x0, -4, 0, x0 + 2, 4, 14, "gunmetal")
        m.box(x0, -3, 13, x0 + 2, 3, 14, "steel")
    return m


# ================================================================ home base


BW_H = 34            # 17 voxels: hides the gap to the hangar, not its floor


# What each base location's walls are trimmed with (base_look.gd picks one).
LOOKS = {
    "": {"trim": "brass", "foot": "window_dim", "a": "steel", "b": "copper"},                # the Yard: warm and planted
    "ice": {"trim": "steel", "foot": "cyan_dim", "a": "copper", "b": "copper"},              # heat pipes, frost, skis
    "forge": {"trim": "copper", "foot": "ember", "a": "rusty", "b": "gunmetal"},             # riveted iron, gears, fire
    "den": {"trim": "rusty", "foot": "red_glow_dim", "a": "gunmetal", "b": "war_red2"},      # salvage, neon, bottles
}


def _ice(m, kind, rnd):
    X, Y, Z = m._grid()
    if kind == "plain":                                      # a finned heater under a frosted panel
        panel(m, -14, 14, 15, 26, -8, "helix_white", "white", 1)
        for x in range(-13, 13, 2):
            m.box(x, -9, 8, x + 1.1, -6, 14, "steel")
        bar(m, -14, 14, -7.5, 9, 0.9, "copper")
        bar(m, -14, 14, -7.5, 13, 0.9, "copper")
    elif kind == "frost":                                    # icicles off a cold pipe, snow on the sill
        niche(m, -13, 13, 8, 27, -7, "blue2", 3)
        bar(m, -13, 13, -6, 24, 1.6, "steel")
        for x in range(-12, 13, 2):
            m.box(x, -7, 23 - rnd.randint(3, 9), x + 1, -5, 24, "helix_white" if x % 4 else "rock_ice")
        for x in range(-12, 13, 4):
            m.ellipsoid((x, -6, 8.5), (3.4, 2.2, rnd.uniform(1.4, 3)), "helix_white")
    elif kind == "skis":
        m.box(-14, -7, 8, 14, -6, 27, "bark2")
        for x in range(-14, 14, 4):
            m.box(x, -8, 8, x + 3, -6, 27, "wood_warm2")
        for (x0, x1, c) in ((-10, 4, "war_red"), (4, -10, "war_red"), (7, 7, "blue"), (11, 11, "blue")):
            line3(m, (x0, -9, 9), (x1, -9, 26), c, r=0.9)
        m.box(-5, -10, 15, -1, -8, 19, "ivory")
    elif kind == "aurora":                                   # a window onto the ice, lights in the sky
        m.box(-14, -8, 8, 14, -1, 27, 0)
        m.box(-14, -1, 8, 14, 0, 27, "corv_navy2")
        pane = (Y > -1) & (Y < 0) & (np.abs(X) < 14) & (Z > 8) & (Z < 27)
        m.fill(pane & (np.abs(Z - 21 - 2.6 * np.sin(X * 0.35)) < 1.6), "teal_glow_dim")
        m.fill(pane & (np.abs(Z - 24 - 1.6 * np.sin(X * 0.3 + 1.4)) < 0.8), "cyan_dim")
        m.fill(pane & (Z < 13 + 3 * np.abs(np.sin(X * 0.24 + 0.6))), "solar_line")
        m.fill(pane & (Z < 10.5 + 1.4 * np.sin(X * 0.5)), "helix_white")
        for (a, b, c, d) in ((-15, 15, 7, 9), (-15, 15, 26, 27), (-15, -13, 7, 27), (13, 15, 7, 27), (-1, 1, 8, 27)):
            m.box(a, -8, c, b, -2, d, "wood_warm")
    else:
        return False
    return True


def _forge(m, kind, rnd):
    X, Y, Z = m._grid()
    if kind == "plain":                                      # riveted iron with a brace
        m.box(-14, -8, 8, 14, -6, 27, "opt_iron")
        for x in (-14, -0.5, 12.9):
            m.box(x, -9, 8, x + 1.1, -7, 27, "rusty")
            for z in range(10, 27, 4):
                m.box(x, -10, z, x + 1.1, -8, z + 1, "copper")
        line3(m, (-12, -8.6, 9), (-2, -8.6, 25), "rusty", r=0.7)
        line3(m, (2, -8.6, 25), (12, -8.6, 9), "rusty", r=0.7)
    elif kind == "gears":
        niche(m, -14, 14, 8, 27, -7, "dark", 5)
        for (cx, cz, r, n, mat, y) in ((-6, 17, 6.4, 10, "copper", -5), (5, 20.5, 4.6, 8, "opt_iron", -5), (7.5, 11.5, 3.6, 7, "ochre2", -6)):
            q, a = np.hypot(X - cx, Z - cz), np.arctan2(Z - cz, X - cx)
            m.fill((q < r + 1.4 * (np.cos(a * n) > 0)) & (Y > y) & (Y < y + 2), mat)
            m.fill((q < r * 0.65) & (Y > y) & (Y < y + 1), "gunmetal2")
            m.fill((q < 1.4) & (Y > y - 1) & (Y < y + 1), "brass")
        for (a, b, c, d) in ((-15, 15, 7, 8), (-15, 15, 26, 27), (-15, -14, 7, 27), (14, 15, 7, 27)):
            m.box(a, -9, c, b, -6, d, "rusty")
    elif kind == "furnace":
        m.box(-14, -8, 8, 14, -6, 27, "rust2")
        for z in range(8, 27, 3):                            # brick courses
            for x in range(-14 + (z % 2) * 2, 14, 5):
                m.box(x, -9, z, x + 4, -7, z + 2, "fabric_rust" if rnd.random() < 0.7 else "rusty")
        m.box(-7, -9, 9, 7, -5, 21, 0)
        m.box(-7, -5, 9, 7, -4, 21, "ember")
        for x in range(-6, 7, 2):
            m.box(x, -6, 9, x + 1.4, -5, 12 + rnd.randint(0, 5), rnd.choice(("fire_orange", "fire_yellow", "fire_deep")))
        for x in range(-6, 7, 3):
            m.box(x, -9, 9, x + 1, -8, 21, "gunmetal2")
        m.box(-8, -10, 21, 8, -6, 23, "opt_iron")
        lights(m, (0, -8))
    elif kind == "tools":
        m.box(-14, -7, 8, 14, -6, 27, "bark2")
        m.box(-14, -9, 23, 14, -6, 25, "rusty")
        for x, head, w in ((-11, "steel", 3), (-5, "opt_iron", 4), (1, "copper", 3)):
            m.box(x - 0.5, -9, 11, x + 0.6, -8, 24, "wood_warm")
            m.box(x - w / 2.0, -10, 20, x + w / 2.0, -7, 23, head)
        for s in (-1, 1):                                    # tongs
            line3(m, (8 + s * 2.4, -8.5, 10), (8 - s * 1.6, -8.5, 23), "gunmetal", r=0.5)
        for z in range(9, 23, 3):
            m.box(12, -9, z, 13.6, -7, z + 2, "steel2")
    elif kind == "banner":
        m.box(-14, -8, 8, 14, -6, 27, "opt_iron")
        bar(m, -10, 10, -9, 26, 0.8, "brass")
        m.box(-9, -9, 11, 9, -8, 26, "banner")
        for x in range(-9, 9, 3):
            m.box(x, -9, 9 + (x % 2), x + 2, -8, 12, "banner")
        m.fill((Y > -10) & (Y < -8) & (np.hypot(X, Z - 19) < 5) & (np.hypot(X, Z - 19) > 3.4), "ochre")
        m.box(-0.9, -10, 14, 0.9, -8, 24, "ochre")
        m.box(-5, -10, 18, 5, -8, 20, "ochre")
        m.box(-9, -9, 23, 9, -8, 24, "olive2")
    else:
        return False
    return True


def _den(m, kind, rnd):
    if kind == "plain":                                      # patched together out of other people's hulls
        cuts = ((-14, -4, 8, 19, "olive2"), (-4, 14, 8, 15, "steel2"), (-14, 0, 19, 27, "rust2"), (0, 14, 15, 27, "corv_navy"))
        for (a, b, c, d, mat) in cuts:
            m.box(a, -7 - rnd.randint(0, 1), c, b, -5, d, mat)
            for (x, z) in ((a + 1, c + 1), (b - 2, d - 2)):
                m.box(x, -9, z, x + 1, -6, z + 1, "steel")
        m.box(-14, -9, 18.6, 1, -7, 19.6, "gunmetal")
        m.box(-0.4, -9, 15, 0.6, -7, 27, "gunmetal")
        for x in range(4, 13, 3):
            m.box(x, -9, 21, x + 2, -7, 23, "hazard")
    elif kind == "posters":
        m.box(-14, -7, 8, 14, -6, 27, "gunmetal")
        for (x, z, w, h, c) in ((-13, 11, 9, 13, "ivory2"), (-3, 9, 8, 12, "ochre"), (6, 13, 8, 12, "ivory2"), (-6, 20, 7, 6, "war_red2")):
            m.box(x, -8 - (x % 2), z, x + w, -7, z + h, c)
            m.ellipsoid((x + w / 2.0, -8.6, z + h * 0.6), (w * 0.27, 1.2, h * 0.2), "bark2")
            m.box(x + 1, -9, z + 1, x + w - 1, -7, z + 2, "dark")
            m.box(x + w / 2.0 - 0.5, -10, z + h - 1, x + w / 2.0 + 0.5, -7, z + h, "war_red")
    elif kind == "neon":                                     # dice, in salvaged tube
        m.box(-14, -7, 8, 14, -6, 27, "umbra_black")
        for (cx, cz, mat, pips) in ((-6, 16, "red_glow_dim", ((-2, 2), (0, 0), (2, -2))), (6, 19, "teal_glow_dim", ((-2, -2), (-2, 2), (2, -2), (2, 2)))):
            for (a, b, c, d) in ((-5, 5, -5, -4), (-5, 5, 4, 5), (-5, -4, -5, 5), (4, 5, -5, 5)):
                m.box(cx + a, -9, cz + c, cx + b, -8, cz + d, mat)
            for (x, z) in pips:
                m.box(cx + x - 0.9, -9, cz + z - 0.9, cx + x + 0.9, -8, cz + z + 0.9, mat)
        line3(m, (-1, -8, 20), (1, -8, 24), "dark", r=0.4)
        lights(m, (-6, -8))
    elif kind == "bottles":
        niche(m, -13, 13, 8, 27, -7, "ember", 5)
        for z in (8, 17):
            m.box(-13, -7, z, 13, -2, z + 1, "wood_warm2")
            x = -12
            while x < 12:
                c = rnd.choice(("atlas_green", "ochre", "war_red2", "teal2", "glass", "ivory2"))
                h = rnd.randint(4, 5)
                rod(m, x + 0.9, -5, z + 1, z + 1 + h, 1.2, c)
                rod(m, x + 0.9, -5, z + 1 + h, z + 3 + h, 0.6, c)
                x += rnd.choice((3, 3, 4))
        for (a, b, c, d) in ((-14, 14, 7, 8), (-14, 14, 26, 27), (-14, -13, 7, 27), (13, 14, 7, 27)):
            m.box(a, -9, c, b, -4, d, "rusty")
        lights(m, (0, -7))
    elif kind == "stash":                                    # a panel off its hooks, and what was behind it
        m.box(-14, -8, 8, 14, -6, 27, "steel2")
        niche(m, -10, 6, 10, 25, -8, "dark", 6)
        for (x, z, c) in ((-9, 10, "gold"), (-4, 10, "gold2"), (-6.5, 13, "gold"), (1, 10, "war_red2")):
            m.box(x, -7, z, x + 4, -3, z + 2.6, c)
        m.box(0, -6, 17, 5, -3, 18, "gunmetal")
        m.box(-9, -6, 17, -2, -3, 21, "olive")
        line3(m, (4, -9.4, 9), (13, -9.4, 24), "gunmetal", r=0.6)
        line3(m, (6, -9.4, 8.4), (14, -9.4, 21), "steel", r=0.9)
    else:
        return False
    return True


def bw_trough(look):
    """What stands along a tall back wall in place of the Yard's planting."""
    rnd = random.Random(look)
    m = model(64, 20, 34)
    if look == "ice":                                        # a snow bed with small pines and a lantern
        m.box(-30, -8, 0, 30, 8, 7, "wood_warm2")
        for z in (2, 5):
            m.box(-31, -9, z, 31, 9, z + 1, "steel")
        for x in range(-28, 29, 5):
            m.ellipsoid((x, 0, 7), (5, 7, 2 + (x % 3)), "helix_white")
        for x, h in ((-23, 17), (-13, 11), (7, 20), (22, 13)):
            rod(m, x, 1, 7, 10, 1.1, "bark")
            for z in range(h):
                r = (1 - z / float(h)) * (h * 0.36) + 0.7
                rod(m, x, 1, 9 + z, 10 + z, r * (0.72 if z % 4 == 3 else 1), "helix_white" if z % 4 == 3 else ("pine1" if z % 2 else "pine2"))
        m.box(-5, -3, 8, -1, 1, 9, "gunmetal")
        m.box(-4.4, -2.4, 9, -1.6, 0.4, 13, "lamp_amber")
        m.box(-5, -3, 13, -1, 1, 14, "gunmetal")
    elif look == "forge":                                    # a stock rack: bar, ingots, a glowing billet
        for x in (-30, -1.5, 27):
            m.box(x, -7, 0, x + 3, 8, 24, "opt_iron")
        for z in (3, 13):
            m.box(-30, -8, z, 30, 8, z + 1.6, "rusty")
        for k in range(6):                                   # ingots below, stacked
            m.box(-26 + k * 4, -6, 5, -23 + k * 4, 5, 8, ("copper", "steel", "copper", "brass", "copper", "steel")[k])
        for k in range(5):
            m.box(-24 + k * 4, -5, 8, -21 + k * 4, 4, 11, ("steel", "copper", "brass", "copper", "copper")[k])
        for k in range(3):
            m.box(4 + k * 8, -6, 5, 10 + k * 8, 5, 10 - k, ("dark", "gunmetal2", "ochre2")[k])
        for k in range(4):                                   # bar stock above
            bar(m, -29, 25 - k * 5, -5 + k * 3.4, 16, 1.5, ("steel2", "copper", "gunmetal", "steel")[k])
        bar(m, -20, 12, -2, 19, 1.4, "fire_orange")
    else:                                                    # den: crates of bottles, a barrel, a hidden cat bed
        for x, w, h, c in ((-30, 15, 9, "wood_warm2"), (-13, 13, 9, "olive2"), (16, 14, 11, "wood_warm")):
            m.box(x, -7, 0, x + w, 7, h, c)
            m.box(x + 1, -6, 3, x + w - 1, 6, h, 0)
            for z in (2, 6):
                m.box(x, -8, z, x + w, 8, z + 1, "rusty", only_solid=True)
            for i in range(int(w - 3) // 4):
                for y in (-3, 3):
                    b = rnd.choice(("atlas_green", "ochre", "glass", "war_red2"))
                    rod(m, x + 3.4 + i * 4, y, 3, h + 1, 1.4, b)
                    rod(m, x + 3.4 + i * 4, y, h + 1, h + 4, 0.7, b)
        rod(m, 7, 0, 0, 17, 6.4, "wood_warm")
        for z in (3, 12):
            rod(m, 7, 0, z, z + 1.5, 6.9, "steel2")
        rod(m, 7, 0, 17, 20, 1.2, "ivory")                   # a candle on the barrel
        rod(m, 7, 0, 20, 22, 0.8, "lamp_amber")
        m.box(-26, -6, 14, -18, 5, 15, "wood_warm")
        m.box(-24, -4, 15, -20, 3, 18, "war_red2")
    return m


OWN = {"ice": _ice, "forge": _forge, "den": _den}


def _bw(kind="plain", look=""):
    """One tile of the base's wall, facing south: a lit skirting, a panelled
    field between slim ribs, a light cove, and a deep top with services."""
    lk = LOOKS[look]
    m = model(32, 24, BW_H)
    m.box(-16, -5, 0, 16, 8, BW_H, "gunmetal2")
    m.box(-16, -7, 0, 16, -4, 30, "white2")
    # skirting: a shadow gap, then a warm line
    m.box(-16, -8, 0, 16, -6, 5, "white")
    m.box(-16, -8, 5, 16, -7, 7, 0)
    m.box(-16, -7, 5, 16, -6, 6, lk["foot"])
    X, Y, Z = m._grid()
    rnd = random.Random(sum(map(ord, kind)))
    if look and OWN[look](m, kind, rnd):
        pass
    elif kind in ("plain", "porthole"):
        panel(m, -14, 14, 8, 25, -8, "white", "white", 2)
        if kind == "plain":
            m.box(-0.9, -7, 9, 0.9, -5, 24, "white2")
            for x in (-12, 10):
                m.box(x, -7, 22, x + 2, -6, 23, "brass")
        else:
            q = np.hypot(X, Z - 16.5)
            m.fill((q < 7.6) & (Y < -1), 0)
            m.fill((q < 7.6) & (Y > -1) & (Y < 0), "corv_navy2")
            m.fill((np.hypot(X + 6, Z - 9) < 8) & (q < 7.6) & (Y > -1) & (Y < 0), "blue2")
            for (x, z) in ((2, 20), (4, 17), (-2, 21), (0, 18), (5, 13)):
                m.box(x, -1, z, x + 1, 0, z + 1, "lamp_white")
            ring(m, 0, 16.5, 7.2, 9.2, -8, -5, "brass")
            for k in range(8):
                a = k * math.tau / 8
                m.box(8.2 * math.cos(a) - 0.6, -9, 16.5 + 8.2 * math.sin(a) - 0.6, 8.2 * math.cos(a) + 0.6, -7, 16.5 + 8.2 * math.sin(a) + 0.6, "gold2")
    elif kind == "shelf":
        niche(m, -13, 13, 8, 26, -7, "wood_warm2", 6)
        for (a, b, c, d) in ((-14, 14, 7, 8), (-14, 14, 25, 26), (-14, -13, 7, 26), (13, 14, 7, 26)):
            m.box(a, -8, c, b, -1, d, "wood_warm")
        m.box(-13, -7, 16, 13, -1, 17, "wood_warm")
        m.box(-12, -3, 24, 12, -2, 25, "lamp_amber")
        x = -12
        for w, h, mat in ((2, 6, "corv_navy"), (2, 7, "fabric_rust"), (1, 5, "ivory2"), (2, 6, "teal2"), (2, 7, "ochre2")):
            m.box(x, -6, 17, x + w, -2, 17 + h, mat)
            x += w
        m.ellipsoid((5, -4, 19.5), (3, 2, 2.5), "helix_white")          # a helmet
        m.box(3, -7, 19, 7, -6, 21, "orange")
        m.box(9, -6, 17, 12, -3, 20, "fabric_oat")
        leaves(m, [((10.5, -4.5, 22), (2.4, 2, 2.4))], 5)
        m.box(-11, -6, 8, -5, -2, 13, "steel2")                          # a box, a jar, a model rock
        m.box(-10, -7, 10, -6, -6, 12, "hazard")
        rod(m, 0, -4, 8, 13, 2, "glass")
        rod(m, 0, -4, 13, 14, 2.2, "brass")
        m.ellipsoid((8, -4, 10), (3.4, 2, 2.6), "rock4")
        m.box(7, -6, 10, 9, -5, 12, "teal_glow_dim")
        lights(m, (0, -6))
    elif kind == "screen":
        panel(m, -14, 14, 8, 26, -8, "white2", "white", 1)
        m.box(-12, -9, 9, 12, -6, 25, "umbra_black")
        m.box(-11, -9, 10, 11, -8, 24, "corv_navy2")
        for k in range(26):                                             # a ringed orbit chart
            a = k * math.tau / 26
            for r, mat in ((6, "cyan_dim"), (3.4, "engine_dim")):
                x, z = -3 + r * math.cos(a), 17 + r * 0.95 * math.sin(a)
                m.box(math.floor(x), -9, math.floor(z), math.floor(x) + 1, -8, math.floor(z) + 1, mat)
        m.box(-4, -9, 16, -2, -8, 18, "lamp_amber")
        m.box(1, -9, 20, 3, -8, 22, "cyan")
        for k, w in enumerate((5, 3, 6, 4)):
            m.box(5, -9, 21 - k * 3, 5 + w, -8, 22 - k * 3, "cyan" if k == 0 else "solar_line")
        lights(m, (0, -8))
    elif kind == "green":
        niche(m, -13, 13, 8, 27, -7, "leaf2", 4)
        for (a, b, c, d) in ((-14, 14, 7, 9), (-14, 14, 26, 27), (-14, -13, 7, 27), (13, 14, 7, 27)):
            m.box(a, -8, c, b, -3, d, "wood_warm")
        for k in range(30):
            x, z = rnd.uniform(-11, 11), rnd.uniform(11, 24)
            r = rnd.uniform(1.6, 2.8)
            m.ellipsoid((x, -4.5, z), (r, 1.6, r), rnd.choice(("leaf1", "leaf1", "leaf2", "leaf3", "leaf3", "ter_tip")))
        for k in range(6):                                              # trailing over the frame
            x = rnd.uniform(-11, 11)
            m.box(x, -8, 5 + rnd.randint(0, 3), x + 1, -7, 12, "leaf1")
        for k in range(6):
            x, z = rnd.uniform(-11, 11), rnd.uniform(12, 23)
            m.box(x, -7, z, x + 1.5, -6, z + 1.5, rnd.choice(("white", "ter_flower", "fabric_rust")))
        m.box(-12, -8, 25, 12, -7, 26, "lamp_white")
        lights(m, (0, -7))
    elif kind == "art":
        panel(m, -14, 14, 8, 26, -8, "white", "white", 1)
        m.box(-11, -9, 10, 11, -6, 24, "wood_warm2")
        m.box(-10, -9, 11, 10, -8, 23, 0)
        m.box(-10, -8, 11, 10, -7, 23, "corv_navy")
        face = (Y > -8) & (Y < -7) & (np.abs(X) < 10) & (Z > 11) & (Z < 23)
        m.fill(face & (Z < 14 + 2.0 * np.sin(X * 0.45)), "fabric_rust")   # dunes under two moons
        m.fill(face & (Z < 12.4 + 1.6 * np.sin(X * 0.4 + 2)), "ochre2")
        m.fill(face & (np.hypot(X - 4, Z - 19) < 2.6), "ivory")
        m.fill(face & (np.hypot(X + 5, Z - 20.5) < 1.4), "orange")
        m.box(-5, -10, 25, 5, -8, 26, "brass")
        m.box(-4, -10, 24, 4, -9, 25, "lamp_amber")
        lights(m, (0, -9))
    elif kind == "slats":
        m.box(-14, -7, 8, 14, -6, 27, "bark2")
        for x in range(-14, 14, 3):
            m.box(x, -8, 8, x + 2, -6, 27, "wood_warm" if (x // 3) % 3 else "ochre2")
        m.box(-3, -9, 13, 3, -7, 23, "umbra_black")
        m.box(-2, -10, 14, 2, -8, 22, "brass")
        m.box(-1, -11, 15, 1, -9, 21, "lamp_amber")
        lights(m, (0, -9))
    elif kind == "controls":
        panel(m, -14, 14, 8, 26, -8, "white2", "white", 1)
        m.box(-12, -9, 10, -1, -6, 24, "gunmetal")
        m.box(-11, -9, 17, -2, -8, 23, "cyan_dim")
        for k in range(3):
            m.box(-10, -9, 18 + k * 2, -9 + rnd.randint(2, 6), -8, 19 + k * 2, "cyan")
        for k in range(8):                                              # keys
            m.box(-11 + (k % 4) * 2.4, -10, 11 + (k // 4) * 3, -9.5 + (k % 4) * 2.4, -9, 13 + (k // 4) * 3,
                  ("white", "white", "lamp_amber", "war_red")[k % 4])
        m.box(2, -9, 10, 12, -6, 24, "steel2")                            # a breaker cabinet
        for k in range(4):
            m.box(3.5 + k * 2, -10, 17 - (k % 2) * 2, 5 + k * 2, -9, 20 - (k % 2) * 2, "white")
        m.box(3, -10, 22, 11, -9, 23, "hazard")
        m.box(4, -10, 11, 5, -9, 12, "lamp_green")
        m.box(7, -10, 11, 8, -9, 12, "lamp_green")
        lights(m, (-6, -8))
    elif kind == "hatch":
        fitting(m, "vent", 8, 18, -7, rnd)
    # the cove and the header
    m.box(-16, -8, 30, 16, -4, BW_H, "white")
    m.box(-15, -7, 27, 15, -6, 29, "lamp_amber")
    # slim ribs at the joints
    for x0, x1 in ((-16, -14.9), (14.9, 16)):
        m.box(x0, -8, 0, x1, -4, BW_H, "white")
        m.box(x0, -8, 5, x1, -7, 7, lk["trim"])
    # the top: a pale lip, a lit line, then the service void and its pipes
    m.box(-16, -5, BW_H - 1, 16, -4, BW_H, lk["trim"])
    m.box(-16, -4, BW_H - 4, 16, 7, BW_H, 0)
    m.box(-16, -4, BW_H - 5, 16, 7, BW_H - 4, "dark")
    bar(m, -16, 16, -1.5, BW_H - 2.6, 1.5, lk["a"])
    bar(m, -16, 16, 2, BW_H - 3, 1.1, lk["b"])
    m.box(-16, 4, BW_H - 4, 16, 6, BW_H - 2, "gunmetal")
    for x in (-15, 13):
        m.box(x, -4, BW_H - 4, x + 2, 7, BW_H - 1, "gunmetal")
    if kind in ("screen", "controls", "hatch"):
        m.box(-6, -4, BW_H - 4, 5, 6, BW_H - 1, "steel2")
        for x in range(-5, 4, 2):
            m.box(x, -3, BW_H - 2, x + 1, 5, BW_H - 1, "dark")
    m.box(-16, 7, 0, 16, 8, BW_H, "gunmetal")
    return m


def bw_window():
    m = _bw()
    m.box(-15, -8, 9, 15, 0, 27, 0)
    m.box(-15, 0, 9, 15, 1, 27, "corv_navy2")
    X, Y, Z = m._grid()
    pane = (Y > 0) & (Y < 1) & (np.abs(X) < 15) & (Z > 9) & (Z < 27)
    q = np.hypot(X - 14, Z + 4)
    m.fill(pane & (q < 21), "blue2")
    m.fill(pane & (q < 21) & (q > 19.2), "engine_ring")
    rnd = random.Random(12)
    for _ in range(18):
        x, z = rnd.randint(-15, 13), rnd.randint(10, 25)
        if math.hypot(x - 14, z + 4) > 22:
            m.box(x, 0, z, x + 1, 1, z + 1, rnd.choice(("lamp_white", "solar_line")))
    m.box(-15, -9, 7, 15, 0, 9, "wood_warm")
    m.box(-0.9, -3, 9, 0.9, 0, 27, "white2")
    m.box(-15, -8, 26, 15, 0, 27, "white")
    return lights(m, (0, -6))


def bw_low(kind="rail", look=""):
    """The cut-away wall in front of a room: what shows is its top and the
    hull side below."""
    m = model(32, 12, 18)
    lk = LOOKS[look]
    m.box(-16, -4, 0, 16, 6, 12, "white2")
    m.box(-16, -6, 0, 16, -3, 3, "gunmetal2")
    for x in (-15, 0.5):
        panel(m, x, x + 14.5, 3, 11, -5, "white", "white", 1)
    m.box(-16, -6, 11, 16, 6, 13, "white")
    m.box(-16, -6, 11, 16, -5, 12, lk["trim"])
    if kind == "rail":
        m.box(-16, -2, 12, 16, 1, 13, "gunmetal")
        m.box(-16, -1, 12, 16, 0, 13, "window")
        for x in (-10, 6):
            m.box(x, 2, 13, x + 2, 4, 16, lk["trim"])
        bar(m, -16, 16, 3, 16.5, 1.1, {"forge": "opt_iron", "den": "gunmetal"}.get(look, "wood_warm"))
    elif kind == "green" and look == "ice":                   # drifted snow and little pines
        for x in range(-14, 15, 4):
            m.ellipsoid((x, 0.5, 12.6), (4, 4.6, 1.5 + (x % 3) * 0.5), "helix_white")
        for x, h in ((-10, 5), (-2, 4), (8, 5)):
            for z in range(int(h)):
                rod(m, x, 0.5, 13 + z, 14 + z, 3 - z * 0.55, "pine1" if z % 2 else "pine2")
    elif kind == "green" and look == "forge":                 # ingots and a length of chain
        m.box(-15, -4, 11, 15, 5, 13, "opt_iron2")
        for k in range(5):
            m.box(-14 + k * 4, -2, 12, -11 + k * 4, 4, 14, ("copper", "steel", "copper", "brass", "steel")[k])
        for k in range(3):
            m.box(-12 + k * 4, -1, 14, -9 + k * 4, 3, 16, ("brass", "copper", "steel")[k])
        for k in range(4):
            m.box(8 + k * 1.8, -2 + k, 13, 9.4 + k * 1.8, 1 + k, 14 + k % 2, "steel2")
    elif kind == "green" and look == "den":                   # empties, a candle, somebody's cap
        m.box(-15, -4, 12, 15, 5, 13, "rusty")
        for x, y, c in ((-12, 1, "atlas_green"), (-9, 2, "ochre"), (-7, -1, "atlas_green"), (11, 1, "glass")):
            rod(m, x, y, 13, 16, 1.2, c)
            rod(m, x, y, 16, 17.6, 0.6, c)
        rod(m, -1, 0, 13, 15, 1.4, "ivory")
        rod(m, -1, 0, 15, 16, 0.8, "lamp_amber")
        m.ellipsoid((5, 1, 13.5), (3, 2.6, 2), "war_red2")
        m.box(3, -3, 13, 7, 0, 14, "war_red2")
    elif kind == "green":
        m.box(-15, -4, 11, 15, 5, 13, "ter_soil")
        rnd = random.Random(6)
        for k in range(16):
            x, y = rnd.uniform(-13, 13), rnd.uniform(-2.5, 3.5)
            m.ellipsoid((x, y, 13.5), (rnd.uniform(1.8, 3), 2, rnd.uniform(1.8, 3.4)), rnd.choice(("leaf1", "leaf2", "leaf3", "leaf1")))
        for k in range(5):
            x, y = rnd.uniform(-12, 12), rnd.uniform(-2, 3)
            m.box(x, y, 16, x + 1.5, y + 1.5, 17, rnd.choice(("white", "ter_flower", "fabric_rust")))
        for x in (-11, -3, 6, 12):
            m.box(x, -6, 13 - 5, x + 1.5, -5, 13, "leaf1")
    elif kind == "ledge":
        m.box(-15, -4, 12, 15, 5, 13, "wood_warm")
        m.box(-12, -2, 13, -5, 3, 14, "corv_navy")
        m.box(-11, -1, 14, -4, 3, 15, "ochre2")
        rod(m, 1, 0.5, 13, 16, 1.6, "ivory")
        rod(m, 1, 0.5, 15, 16, 0.9, "bark")
        rod(m, 10, 0.5, 13, 16, 2.4, "fabric_oat")
        leaves(m, [((10, 0.5, 16.5), (3, 2.8, 2))], 8)
    for x0 in (-16, 15):
        m.box(x0, -5, 0, x0 + 1, 6, 13, "white2")
    return m


def bw_flank(kind=0):
    """A tile of the base's outer side, running north-south and stepping down
    to the EAST: plating with running lights, a pipe shelf, the dark hull."""
    m = model(48, 32, 48)
    X, Y, Z = m._grid()
    m.box(-24, -16, 0, -8, 16, 42, "gunmetal")
    m.box(-8, -16, 0, 8, 16, 26, "gunmetal2")
    m.box(8, -16, 0, 24, 16, 10, "dark")
    # first step: two plates, a gutter and a light at its edge
    for y in (-15, 0.5):
        m.box(-23, y, 42, -10, y + 14.5, 43, "steel2")
        m.box(-22, y + 1, 43, -11, y + 13.5, 44, "gunmetal")
    m.box(-9, -16, 40, -8, 16, 43, "steel")
    m.box(-9, -4, 42, -8, 4, 43, "window_dim")
    # second step: pipes on brackets
    for x, r, mat in ((-5, 2.2, "steel2"), (0, 1.6, "copper"), (4, 1.2, "gunmetal")):
        bar_ns(m, x, 26 + r, r, mat)
    for y in (-12, 4):
        m.box(-8, y, 26, 7, y + 2, 31, "gunmetal")
    m.box(6, -16, 24, 8, 16, 28, "steel2")
    # third: the hull itself
    m.box(8, -16, 9, 23, 16, 10, "gunmetal2")
    m.box(15, -16, 9, 16, 16, 10, "dark")
    m.box(8, -1, 9, 23, 0, 10, "dark")
    if kind == 1:                                           # a vent stack and a lit hatch
        m.box(-21, -10, 44, -12, 4, 47, "steel2")
        for y in range(-9, 3, 2):
            m.box(-20, y, 46, -13, y + 1, 47, "dark")
        m.box(10, 4, 10, 18, 12, 12, "gunmetal")
        m.box(11, 5, 11, 17, 11, 12, "window_dim")
    elif kind == 2:                                         # tanks and a red beacon
        for y in (-9, 3):
            m.fill((np.hypot(X - 1, Y - y) <= 5.4) & (Z >= 26) & (Z < 36), "white2")
            m.fill((np.hypot(X - 1, Y - y) <= 4) & (Z >= 36) & (Z < 37), "steel")
            m.fill((np.hypot(X - 1, Y - y) <= 5.4) & (np.hypot(X - 1, Y - y) > 4.6) & (Z >= 31) & (Z < 33), "hazard")
        rod(m, -16, 10, 44, 47, 1.6, "steel")
        rod(m, -16, 10, 46, 48, 1.1, "lamp_red_dim")
    return m


# ---------------------------------------------------------------- timber


def _wood(kind="plain"):
    m = model(32, 24, BW_H)
    m.box(-16, -5, 0, 16, 8, BW_H, "bark2")
    m.box(-16, -8, 0, 16, -5, 4, "bark")
    # wainscot: framed panels under a rail
    m.box(-16, -7, 4, 16, -5, 12, "wood_warm2")
    for x in (-15, 0.5):
        panel(m, x, x + 14.5, 4, 12, -8, "wood_warm2", "wood_warm", 1)
    m.box(-16, -9, 12, 16, -5, 14, "ochre2")
    # boards with real gaps between them
    for k, x in enumerate(range(-16, 16, 4)):
        m.box(x, -7, 14, x + 3.2, -5, 30, ("wood_warm", "wood_warm", "wood_warm2", "wood_warm")[k % 4])
    rnd = random.Random(sum(map(ord, kind)) + 3)
    if kind == "plain":
        m.box(-2, -8, 17, 2, -7, 25, "brass")                             # a sconce
        m.box(-1, -10, 17, 1, -7, 19, "brass")
        m.box(-2, -11, 19, 2, -7, 24, "lamp_amber")
        lights(m, (0, -9))
    elif kind == "shelf":
        for z in (16, 23):
            m.box(-13, -11, z, 13, -6, z + 1, "wood_warm2")
        x = -12
        while x < 2:
            w = rnd.choice((2, 2, 3))
            m.box(x, -10, 24, x + w, -7, 24 + rnd.randint(4, 6), rnd.choice(("corv_navy", "fabric_rust", "fabric_sage", "ivory2", "ochre2", "teal2")))
            x += w
        rod(m, 8, -8.5, 24, 27, 2, "ivory")
        leaves(m, [((8, -8.5, 28.5), (3.2, 2.4, 2.4)), ((11, -9.5, 24), (1.4, 1.2, 4))], 9)
        for x, mat in ((-10, "fabric_rust"), (-5, "teal2"), (0, "ivory")):
            rod(m, x, -8.5, 17, 20, 1.8, mat)
        m.box(5, -10, 17, 11, -7, 21, "brass")
        m.box(6, -11, 18, 10, -10, 20, "ivory")
    elif kind == "frames":
        for (x, z, w, h, sky, land) in ((-12, 17, 11, 10, "blue2", "leaf2"), (2, 21, 8, 7, "fabric_rust", "bark2"), (3, 15, 6, 5, "ivory2", "corv_navy")):
            m.box(x, -9, z, x + w, -7, z + h, "brass" if w == 8 else "bark2")
            m.box(x + 1, -9, z + 1, x + w - 1, -8, z + h - 1, sky)
            m.box(x + 1, -9, z + 1, x + w - 1, -8, z + 1 + h * 0.35, land)
        m.box(-8, -9, 23, -6, -8, 25, "ivory")
    elif kind == "window":
        m.box(-13, -9, 15, 13, 0, 29, 0)
        m.box(-13, 0, 15, 13, 1, 29, "corv_navy2")
        for _ in range(12):
            x, z = rnd.randint(-13, 11), rnd.randint(18, 27)
            m.box(x, 0, z, x + 1, 1, z + 1, rnd.choice(("lamp_white", "solar_line")))
        for (a, b, c, d) in ((-14, -12, 14, 30), (12, 14, 14, 30), (-14, 14, 28, 30), (-1, 1, 15, 29)):
            m.box(a, -8, c, b, 0, d, "wood_warm")
        m.box(-14, -11, 13, 14, 0, 15, "wood_warm")
        for x in (-9, -3, 4, 9):
            rod(m, x, -7, 15, 17, 1.8, "fabric_rust")
            m.ellipsoid((x, -7, 19), (2.4, 2, 2.4), "leaf1" if x % 2 else "leaf3")
        lights(m, (0, -6))
    # a beam along the head, brass-strapped, and a plank top
    m.box(-16, -9, 30, 16, 8, BW_H, "wood_warm2")
    m.box(-16, -9, 30, 16, -8, 31, "bark")
    for y in (-4, 1, 5):
        m.box(-16, y, BW_H - 1, 16, y + 1, BW_H, "bark")
    m.box(-9, -9, 30, -7, 8, BW_H, "brass")
    return m


def wood_low():
    m = model(32, 12, 18)
    m.box(-16, -5, 0, 16, 6, 12, "wood_warm2")
    m.box(-16, -6, 0, 16, 6, 3, "bark2")
    for k, x in enumerate(range(-16, 16, 4)):
        m.box(x, -6, 3, x + 3.2, -4, 12, "wood_warm")
    m.box(-16, -6, 12, 16, 6, 14, "bark")
    m.box(-16, -5, 13, 16, 5, 14, "wood_warm")
    m.box(-16, 0, 13, 16, 0.9, 14, "wood_warm2")
    for x in (-15, 13):
        m.box(x, -6, 3, x + 2, 6, 15, "wood_warm2")
        m.box(x, -3, 14, x + 2, 3, 16, "brass")
    return m


# ================================================================ registry


def _numbered(base, kinds, build):
    return {"%s_v%d" % (base, k + 2): (lambda f=f, k=k: build(f, 70 + k)) for k, f in enumerate(kinds)}


BW_KINDS = ("shelf", "screen", "green", "art", "slats", "controls", "hatch", "porthole")
MODELS = {"vx_int_wall_back": _wall_back, "vx_int_wall_back_window": wall_back_window, "vx_int_wall_back_door": wall_back_door,
          "vx_int_deck_front": deck_front}
MODELS.update(_numbered("vx_int_wall_back", FITTINGS, _wall_back))
MODELS.update(_numbered("vx_int_deck_front", FITTINGS, deck_front))
for _n in list(MODELS):
    MODELS[_n + "_white"] = I.whiten(MODELS[_n], {"umbra_black": "ivory2"})
    for _kit, _swap in I.REGION_KITS.items():
        MODELS["%s_%s" % (_n, _kit)] = I.recolour(MODELS[_n], _swap)
MODELS.update({"vx_int_hull_ew": hull_ew, "vx_int_hull_ns": lambda: across(hull_ew()),
               "vx_int_wall_low": wall_low, "vx_int_wall_low_side": lambda: across(wall_low())})
MODELS.update(_numbered("vx_int_hull_ew", FITTINGS, hull_ew))
MODELS.update({"vx_bw_wall": _bw, "vx_bw_window": bw_window,
               "vx_bw_low": bw_low, "vx_bw_low_v2": lambda: bw_low("green"), "vx_bw_low_v3": lambda: bw_low("ledge"),
               "vx_bw_side": lambda: across(bw_low()), "vx_bw_side_v2": lambda: across(bw_low("green")),
               "vx_bw_flank": bw_flank, "vx_bw_flank_v2": lambda: bw_flank(1), "vx_bw_flank_v3": lambda: bw_flank(2),
               "vx_at_wall_wood": _wood, "vx_at_wall_wood_window": lambda: _wood("window"),
               "vx_at_wall_wood_v2": lambda: _wood("shelf"), "vx_at_wall_wood_v3": lambda: _wood("frames"),
               "vx_at_wall_wood_low": wood_low, "vx_at_wall_wood_low_side": lambda: across(wood_low())})
MODELS.update({"vx_bw_wall_v%d" % (_k + 2): (lambda f=_f: _bw(f)) for _k, _f in enumerate(BW_KINDS)})
LOOK_KINDS = {"ice": ("frost", "aurora", "skis", "shelf", "screen", "controls", "porthole"),
              "forge": ("gears", "furnace", "tools", "banner", "controls", "hatch", "screen"),
              "den": ("posters", "neon", "bottles", "stash", "hatch", "controls", "screen")}
for _l, _kinds in LOOK_KINDS.items():
    MODELS["vx_bw_%s_trough" % _l] = lambda l=_l: bw_trough(l)
    MODELS["vx_bw_%s_wall" % _l] = lambda l=_l: _bw("plain", l)
    for _k, _f in enumerate(_kinds):
        MODELS["vx_bw_%s_wall_v%d" % (_l, _k + 2)] = lambda f=_f, l=_l: _bw(f, l)
    for _k, _f in enumerate(("rail", "green", "ledge")):
        _s = "_v%d" % (_k + 1) if _k else ""
        MODELS["vx_bw_%s_low%s" % (_l, _s)] = lambda f=_f, l=_l: bw_low(f, l)
        if _k < 2:
            MODELS["vx_bw_%s_side%s" % (_l, _s)] = lambda f=_f, l=_l: across(bw_low(f, l))


def roomy(build):
    """One empty layer above: a top at the volume's own ceiling shades dark."""
    def b():
        m = build()
        m.g = np.pad(m.g, ((0, 0), (0, 0), (0, 1)))
        m.sz += 1
        return m
    return b


MODELS = {_n: roomy(_b) for _n, _b in MODELS.items()}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
