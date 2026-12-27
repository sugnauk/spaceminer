"""Galaxy at Large: inside the old freight line's stations (stations/
line_deck.gd). Clean company work: grey plate, white panels, the blue stripe,
yellow on what moves. Everything was hung up where it belongs thirty years ago.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/line_decks.py [piece ...]

Out: vx_lw_<piece>. Fine voxels (finer.py), written in world voxels: a floor
tile is 16 x 16, x = east, +y = NORTH, z = up; the camera sees tops and SOUTH
faces. A piece too big for one sheet comes in lengths (finer.export_cut): the
first is the piece's own name, the rest <piece>_c1, _c2..., and voxel.gd put()
draws them as one, so nothing in the game has to know.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
from finer import K, V  # noqa: E402
from mother_decks import bolts, crate, dial, disc, ell, fit, grid, lamp, pipe, wheel  # noqa: E402

M = V.M
BODY, BODY2, TRIM, PIPE, MOVES, MOVES2 = "ter_conc", "ter_conc2", "blue", "copper", "opt_yellow2", "ochre2"
TAU = math.tau


def done(m, soft=True):
    m.soft = soft
    return fit(m)


def ring(d, r0, r1):
    return (d >= r0) & (d <= r1)


def ticks(a, n, w=0.12, at=0.0):
    """Every n-th part of the round: a joint `w` of a part wide."""
    return np.mod(a * n / TAU + at, 1) < w


def plate(m, x0, x1, z0, z1, y, mat, seam="steel2", bolt=None):
    """A panel on the south face that stands at y: a joint round it, a bolt in each corner."""
    m.box(x0, y - 0.5, z0, x1, y, z1, seam)
    m.box(x0 + 0.5, y - 0.5, z0 + 0.5, x1 - 0.5, y, z1 - 0.5, mat)
    if bolt:
        for x in (x0 + 1, x1 - 1.5):
            for z in (z0 + 1, z1 - 1.5):
                m.box(x, y - 0.5, z, x + 0.5, y, z + 0.5, bolt)


def louvre(m, x0, x1, z0, z1, y, mat="gunmetal2"):
    """Slats let into the south face at y."""
    m.box(x0, y - 0.5, z0, x1, y, z1, mat)
    z = z0 + 0.5
    while z < z1 - 0.4:
        m.box(x0 + 0.5, y - 0.5, z, x1 - 0.5, y, z + 0.5, "steel2")
        z += 1


def stripes(m, x0, x1, z0, z1, y, d=0.5, period=4.0):
    """Hazard stripes, slanting, on a south face."""
    X, Y, Z = m._grid()
    on = (X > x0) & (X < x1) & (Y > y - d) & (Y < y) & (Z > z0) & (Z < z1)
    m.fill(on, "hazard")
    m.fill(on & (np.mod(X + Z, period) < period / 2), "hazard_k")


def round_can(m, x, y, r, z0, z1, mat, cap=None, bands=(), band="steel2"):
    disc(m, x, y, r, z0, z1, mat)
    if cap:
        disc(m, x, y, r, z1 - 0.5, z1, cap)
    for z in bands:
        disc(m, x, y, r + 0.5, z, z + 1, band)


def gantry(m, x0, x1, y0, y1, z0, z1, step=14, w=3.0):
    """Two posts and the lattice between them, seen from the south."""
    for a, b in ((x0, x0 + 2 * w), (x1 - 2 * w, x1)):
        m.box(a, y0, z0, b, y1, z1, MOVES)
        m.box(a + 1, y0 - 0.5, z0, b - 1, y0, z1, MOVES2)            # a channel: the web sits back
        m.box(a + 2, y0 - 0.5, z0, b - 2, y0, z1, "opt_yellow")
        for z in range(int(z0) + 3, int(z1) - 1, 7):
            for x in (a + 0.5, b - 1):
                m.box(x, y0 - 0.5, z, x + 0.5, y0, z + 0.5, "steel2")
    yc = (y0 + y1) / 2
    xa, xb = x0 + 2 * w, x1 - 2 * w
    for i, z in enumerate(range(int(z0) + 4, int(z1) - step + 1, step)):
        m.box(xa, yc - 1.5, z - 1, xb, yc + 1.5, z + 1, "gunmetal")
        m.box(xa, yc - 2, z + 0.5, xb, yc + 2, z + 1, MOVES)
        m.bar((xa, yc, z + 1), (xb, yc, z + step - 1), 0.8, MOVES2)
        m.bar((xb, yc, z + 1), (xa, yc, z + step - 1), 0.8, MOVES)
        m.box(-1.5, yc - 1.5, z + step / 2 - 1.5, 1.5, yc + 1, z + step / 2 + 1.5, "gunmetal")      # the gusset where they cross
        m.dot(0, yc - 1.5, z + step / 2, "bare_metal", 0.6)


# ================================================================ The Works


def melt(m, d, a, r, z, seed=4, holes=70):
    """A bath of metal: plates of crust with the light coming up between
    them, thick at the wall and nearly gone in the middle."""
    X, Y = m.xy()
    rnd = random.Random(seed)
    pts = [(rnd.uniform(-r, r), rnd.uniform(-r, r)) for _ in range(holes)]
    ds = np.stack([np.hypot(X - x, (Y - y) * 1.14) for x, y in pts])
    two = np.sort(ds, axis=0)[:2]
    edge = (two[1] - two[0]) / 2                               # how far to the next plate
    n = F.noise3((m.sx, m.sy, 2), 34, seed)[:, :, 0]
    q = d / r + (n - 0.5) * 0.9                                # 0 in the middle, 1 at the wall
    pot = d <= r
    m.col(pot, z, z + 0.5, "liq_lava")
    m.col(pot, z + 0.5, z + 1, "furnace")
    m.col(pot & (q < 0.5), z + 0.5, z + 1, "molten")
    crust = pot & (edge > 0.35 + 2.6 * np.clip(0.72 - q, 0, 1))
    m.col(crust, z + 1, z + 1.5, "ember")
    m.col(crust & (q > 0.62) & (edge > 1.1), z + 1, z + 1.5, "red_dark")
    m.col(crust & (q > 0.62) & (edge > 1.1), z + 1.5, z + 2, "red_dark")
    m.col(crust & (q > 0.95) & (edge > 1.6), z + 1, z + 2, "soot")


def forge():
    """The plate forge: a pot three men deep, sunk in the deck behind a rail.
    You look down into it."""
    m = V.Model(168, 148, 30)
    X, Y = m.xy()
    d, a = np.hypot(X, Y * 1.14), np.arctan2(Y * 1.14, X)
    at = lambda q, r: (r * math.cos(q), r * math.sin(q) / 1.14)
    m.col(d < 80, 0, 1, "gunmetal")
    m.col((d < 80) & ticks(a, 24, 0.03), 0.5, 1, "gunmetal2")
    m.col(ring(d, 75, 76), 0.5, 1, "steel2")
    m.col(ring(d, 74, 79.5) & ticks(a, 72, 0.5), 1, 1.5, "hazard")          # paint, worn by boots
    m.col(ring(d, 74, 79.5) & ticks(a, 72, 0.5, 0.5), 1, 1.5, "hazard_k")
    m.col(ring(d, 44, 73), 1, 3, "gunmetal2")                                # the skirt, in plates
    m.col(ring(d, 44, 72), 3, 8, BODY2)
    m.col(ring(d, 71, 72) & ticks(a, 24, 0.03), 3, 8, "steel2")
    m.col(ring(d, 71, 72.4), 5, 6.5, TRIM)
    m.col(ring(d, 44, 72.6), 8, 9, BODY)
    walk = ring(d, 56, 69)                                                   # a grating to stand on
    m.col(walk, 8.5, 9, "gunmetal2")
    m.col(walk & ((np.mod(d, 2) < 0.6) | ticks(a, 120, 0.2)), 8.5, 9, "steel2")
    m.col(ring(d, 69, 70), 8.5, 9.5, TRIM)
    m.col(ring(d, 69, 72.6) & ticks(a, 24, 0.03), 8.5, 9, "steel2")
    # the lip: fire brick, course on course, black where it is hottest
    for i, z in enumerate(np.arange(9, 17, 2)):
        r = 55 - i * 0.7
        m.col(ring(d, 43, r), z, z + 2, "opt_iron")
        m.col(ring(d, 43, r) & ticks(a, 60, 0.09, 0.5 * (i % 2)), z, z + 2, "soot")
        m.col(ring(d, r - 0.8, r), z, z + 0.5, "soot")
    m.col(ring(d, 43, 52), 17, 17.5, "opt_iron2")
    m.col(ring(d, 43, 52) & ticks(a, 60, 0.09), 17, 17.5, "soot")
    m.col(ring(d, 47.2, 47.8), 17, 17.5, "soot")
    m.col(ring(d, 43, 46), 17, 17.5, "ter_scorch")
    m.col(ring(d, 43, 44.2), 10, 17, "ember")                                # and the inside of it glows
    m.col(ring(d, 43, 44.2) & ticks(a, 60, 0.09), 10, 17, "red_dark")
    m.col(ring(d, 43, 44.2), 1, 10, "red_dark")
    m.col(d < 43, 0, 30, 0)
    melt(m, d, a, 43, 1)
    m.col(ring(d, 65.2, 67), 9.5, 11, PIPE)                                  # the gas main, right round
    for i in range(24):
        x, y = at(i * TAU / 24, 66)
        disc(m, x, y, 1.6, 9, 11.5, "steel2")
    for i in range(8):                                                       # burners, each with its own feed
        q = i * TAU / 8 + 0.2
        x, y = at(q, 60)
        disc(m, x, y, 7, 9, 10.5, "gunmetal")
        for k in range(8):
            m.dot(x + 6.2 * math.cos(k * TAU / 8), y + 6.2 * math.sin(k * TAU / 8), 10.5, "bare_metal", 0.6)
        round_can(m, x, y, 5.5, 10.5, 19, "steel2", None, (12, 15.5), "gunmetal")
        disc(m, x, y, 5.5, 17.5, 19, "copper")
        disc(m, x, y, 6, 18, 18.5, "copper")
        disc(m, x, y, 4, 19, 19.5, "gunmetal2")
        disc(m, x, y, 3, 19, 20, "ember")
        disc(m, x, y, 1.5, 19.5, 20.5, "furnace")
        for k in range(6):
            m.dot(x + 4.8 * math.cos(k * TAU / 6), y + 4.8 * math.sin(k * TAU / 6), 19, "steel", 0.5)
        pipe(m, [(x, y, 15), at(q, 53) + (22,), at(q, 47) + (19,)], 1.4, "copper", "steel2")      # the lance, over the lip
        m.bar(at(q, 47) + (19,), at(q, 44.5) + (17,), 1.7, "soot")
        pipe(m, [(x, y, 12), at(q + 0.1, 64) + (12,), at(q + 0.1, 73.5) + (11,), at(q + 0.1, 75) + (1,)], 0.9, "soot", "gunmetal")
        wx, wy = at(q - 0.12, 64)
        wheel(m, wx, wy, 14, 2.2, "red2", "gunmetal")
        m.bar((wx, wy, 10), (wx, wy, 14), 0.5, "steel")
    for i in range(32):                                                      # the rail
        x, y = at(i * TAU / 32, 71)
        m.bar((x, y, 9), (x, y, 14.5), 0.5, "bare_metal")
    m.col(ring(d, 70.6, 71.4), 14, 15, MOVES)
    m.col(ring(d, 70.7, 71.3), 11.5, 12, "steel2")
    return done(m, False)


def wheels(m, y, xs, r=3.5, z=4.5):
    for x in xs:
        m.cylinder((x, y, z), r, 2, "y", "steel2")
        m.cylinder((x, y - 0.5, z), r - 1, 1, "y", "bare_metal")
        m.cylinder((x, y - 1, z), 1, 1, "y", "gunmetal")


def bogie(m, y0, y1):
    """The foot a crane rolls on, from y0 (south) to y1."""
    m.box(-20, y0, 0, 20, y1, 4, "gunmetal")
    m.box(-20, y0 - 0.5, 0, 20, y0, 1, "bare_metal")
    m.block(-18, y0 + 1, 4, 18, y1 - 1, 12, MOVES, 1)
    m.box(-18, y0 + 0.5, 10.5, 18, y1 - 0.5, 11, MOVES2)
    wheels(m, y0 - 1.5, (-12, 12))
    for x in (-18.5, 17):
        m.box(x, y0 + 3, 5, x + 1.5, y1 - 3, 9, "soot")                    # buffers
    plate(m, -6, 6, 5, 10, y0 + 1, BODY, "steel2", "gunmetal")
    m.box(-4, y0, 6.5, 4, y0 + 0.5, 7.5, TRIM)
    for x in (-8.5, 7.5):
        lamp(m, x + 0.5, y0 + 1, 8, "lamp_amber", "gunmetal", 0.8)


def crane_n():
    """A portal crane's foot on the far rail."""
    m = V.Model(44, 24, 104)
    bogie(m, -8, 8)
    gantry(m, -15, 15, -4, 4, 12, 104)
    m.box(-15, -5, 14, 15, -4, 22, "gunmetal")
    stripes(m, -14.5, 14.5, 14.5, 21.5, -5)
    pipe(m, [(16, 0, 10), (16, 0, 103)], 0.7, "dark")
    for z in range(20, 100, 16):
        m.box(14.5, -1, z, 17, 1, z + 1, "steel2")
    return done(m)


def crane():
    """The rest of it: two lattice beams overhead, the crab, the hook, the near foot."""
    m = V.Model(56, 190, 124)
    for x in (-15, 9):
        for z in (102, 114):
            m.box(x, -88, z, x + 6, 88, z + 1, MOVES)
            m.box(x + 1.5, -88, z + 1, x + 4.5, 88, z + 3, MOVES2)
            m.box(x, -88, z + 2.5, x + 6, 88, z + 3, MOVES)
        m.box(x + 2, -88, 117, x + 4, 88, 118, "bare_metal")               # the rail the crab runs on
        m.box(x + 1, -88, 117, x + 5, 88, 117.5, "gunmetal")
        for y in range(-84, 84, 14):
            for o in (0.8, 5.2):
                m.bar((x + o, y, 105), (x + o, y + 7, 114), 0.8, MOVES)
                m.bar((x + o, y + 7, 114), (x + o, y + 14, 105), 0.8, MOVES)
            m.box(x, y - 1, 117, x + 6, y + 1, 117.5, "gunmetal")
            for o in (0.75, 5.25):
                m.dot(x + o, y, 117.5, "steel", 0.5)
    for y in (-88, 82):
        m.box(-15, y, 100, 15, y + 6, 118, "gunmetal")
        plate(m, -9, 9, 103, 115, y, "gunmetal2", "steel2", "bare_metal")
        m.box(-15, y, 118, 15, y + 6, 119, MOVES)
        for x in range(-13, 14, 5):
            m.dot(x, y + 1, 119, "steel", 0.6)
            m.dot(x, y + 5, 119, "steel", 0.6)
    m.box(16, -86, 112, 20, 84, 112.5, "gunmetal2")                        # a way along it, for whoever greases it
    X, Y = m.xy()
    m.col((X > 16) & (X < 20) & (np.mod(Y, 2) < 1), 112, 112.5, "steel2")
    for y in range(-84, 86, 12):
        m.bar((20, y, 112), (20, y, 118), 0.4, "bare_metal")
    m.bar((20, -84, 118), (20, 84, 118), 0.5, MOVES)
    # the crab, with its winch, and the block hanging from it
    m.block(-20, 4, 117, 20, 34, 119, "steel2", 1)
    K.hazard(m, K.ring_of_rect(m, -20, 4, 20, 34, 1.5))
    m.block(-9, 24, 119, 9, 32, 122, BODY, 1)
    for x in (-7, 0, 7):
        m.box(x - 1.5, 25.5, 122, x + 1.5, 30.5, 122.5, "gunmetal2")
    m.cylinder((-8, 14, 120), 3.5, 16, "x", "copper")                      # the drum, wound
    for x in np.arange(-8, 8, 1):
        m.cylinder((x, 14, 120), 3.5, 0.5, "x", "opt_iron2")
    for x in (-10, 8):
        m.cylinder((x, 14, 120), 4, 2, "x", "gunmetal")
    m.block(10, 20, 119, 17, 30, 122, MOVES, 1)
    disc(m, 13.5, 25, 2.5, 122, 123, "gunmetal")
    for x in (-5, -3, 3, 5):
        m.bar((x, 19, 117), (x, 19, 72), 0.4, "opt_iron")
    m.block(-8, 14, 62, 8, 24, 73, MOVES, 1.5)
    stripes(m, -7, 7, 65, 69, 14)
    m.cylinder((-9, 19, 70), 2.5, 18, "x", "steel2")
    for q in range(28):
        t = q / 27 * math.pi * 1.35 - 0.6
        m.dot(6 * math.sin(t), 19, 55 - 6 * math.cos(t) + 1, "bare_metal", 1.9 - 0.7 * q / 27)
    m.bar((0, 19, 62), (0, 19, 57), 1.5, "bare_metal")
    # the cab under the beam
    m.block(-12, -70, 84, 12, -50, 101, BODY, 1)
    m.box(-12.5, -70.5, 88, 12.5, -49.5, 96, "glass")
    m.box(-11, -71, 89, 11, -70.5, 95, "window_dim")
    m.box(-11, -71, 89, 11, -70.5, 90.5, "gunmetal2")                      # her desk against the light
    for x in (-13, -4.5, 3.5, 12):
        m.box(x, -71.5, 87, x + 1, -70, 97, "gunmetal")
    m.box(-13, -71.5, 96, 13, -70, 97, "gunmetal")
    m.box(-12.5, -71, 84, 12.5, -70, 86.5, TRIM)
    for y in (-74, -40, -10, 46, 72):                                      # lamps under the beams
        for x in (-13, 11):
            m.box(x - 0.5, y - 0.5, 101, x + 3.5, y + 6.5, 102, "gunmetal")
            m.box(x, y, 100, x + 3, y + 6, 101.5, "lamp_white")
    # the near foot
    bogie(m, -90.5, -76.5)
    gantry(m, -15, 15, -87.5, -79.5, 12, 102)
    m.box(-15, -88.5, 14, 15, -87.5, 22, "gunmetal")
    stripes(m, -14.5, 14.5, 14.5, 21.5, -88.5)
    return done(m)


def rib():
    """A foot of one of the great arches outside, coming down through the deck."""
    m = V.Model(40, 30, 112)
    m.box(-18, -12, 0, 18, 12, 3, "gunmetal")
    m.box(-17, -11, 3, 17, 11, 4, "gunmetal2")
    for x in (-15.5, 15.5):
        for y in (-9.5, 0, 9.5):
            disc(m, x, y, 1.2, 3, 5, "bare_metal")
    m.block(-14, -9, 4, 14, 9, 16, BODY2, 1)
    m.box(-14, -9.5, 9, 14, -8.5, 12.5, TRIM)
    for x in (-13, 3):
        plate(m, x, x + 10, 4.5, 8.5, -9, BODY, "steel2", "gunmetal")
    X, Y, Z = grid(m)
    k = 12 - (Z - 16) * 0.03
    for s in (-1, 1):
        u = np.abs(X - s * k)
        up = Z > 16
        m.fill(up & (u < 2.8) & (np.abs(Y) < 6), BODY)
        m.fill(up & (u < 2.8) & (np.abs(Y) < 6) & (np.mod(Z, 24) < 0.5), "steel2")
        m.fill(up & (u < 1.8) & (Y < -5) & (Y > -6), BODY2)                  # a channel up its face, and the stripe in it
        m.fill(up & (u < 0.8) & (Y < -5) & (Y > -6.5), TRIM)
        m.fill(up & (u < 0.8) & (Y < -5) & (Y > -6.5) & (np.mod(Z, 24) < 6), BODY)
    for i, z in enumerate(range(18, 106, 16)):
        m.bar((-10, 0, z), (10, 0, z + 15), 1.0, "steel2")
        m.bar((10, 0, z), (-10, 0, z + 15), 1.0, "gunmetal")
        m.box(-10, -3, z - 1, 10, 3, z + 0.5, "gunmetal2")
        m.box(-10, -3.5, z + 0.5, 10, 3.5, z + 1, "steel2")
        m.box(-2, -2, z + 6, 2, 1, z + 9.5, "gunmetal")
        m.dot(0, -2, z + 7.7, "bare_metal", 0.8)
    lamp(m, 0, -9, 19.5, "lamp_amber", "gunmetal", 3)
    m.box(-4, -9, 16, 4, -5, 18, "gunmetal")
    return done(m)


def rollers():
    """Where a plate comes out of the forge, still red, on its way to the slip."""
    m = V.Model(150, 48, 26)
    for y in (-19, 16):
        m.box(-72, y, 0, 72, y + 4, 2, "gunmetal2")
        m.box(-72, y + 0.5, 2, 72, y + 3.5, 11, BODY2)
        m.box(-72, y, 11, 72, y + 4, 14, MOVES)
        m.box(-72, y, 12, 72, y + 0.5, 12.5, MOVES2)
        for x in range(-70, 72, 20):
            m.box(x, y - 1, 0, x + 5, y + 5, 11, "gunmetal")
            m.box(x + 1, y - 1.5, 2, x + 4, y - 1, 9, "gunmetal2")
            m.dot(x + 2.5, y - 1.5, 3.5, "bare_metal", 0.6)
            m.dot(x + 2.5, y - 1.5, 7.5, "bare_metal", 0.6)
            plate(m, x + 6.5, x + 18.5, 3, 10, y + 0.5, BODY, "steel2", "gunmetal")
    for i, x in enumerate(range(-68, 72, 8)):
        m.cylinder((x, -17, 10), 3, 34, "y", "steel")
        m.cylinder((x, -17, 10), 3, 1.5, "y", "gunmetal")
        for y in (-12, 11):
            m.cylinder((x, y, 10), 3.2, 1, "y", "bare_metal")
        m.box(x - 2, -20, 9, x + 2, -19, 12.5, "gunmetal")                   # its bearing
        m.dot(x, -20, 10.5, "brass", 0.8)
    X, Y = m.xy()
    n = F.noise3((m.sx, m.sy, 2), 9, 21)[:, :, 0]
    hot = (X > -66) & (X < 4) & (np.abs(Y) < 13.5)
    q = (X + 66) / 70 + (n - 0.5) * 0.28                                     # cooler as it goes
    m.col(hot, 13, 15.5, "ember")
    m.col(hot & (q < 0.45), 14, 15.5, "furnace")
    m.col(hot & (q > 0.86), 14, 15.5, "red_dark")
    m.col(hot & (np.abs(Y) > 12.5) & (q > 0.4), 14, 15.5, "red_dark")
    rnd = random.Random(8)
    for i in range(9):                                                       # scale cracking as it cools
        x = -62 + i * 7.4
        pts = [(x + rnd.uniform(-1.5, 1.5), y, 15.5) for y in np.linspace(-12.5, 12.5, 7)]
        pipe(m, pts, 0.45 if i < 5 else 0.6, "ember" if i < 4 else "red_dark")
    m.box(22, -13.5, 13, 66, 13.5, 15.5, "steel")
    m.box(22, -13.5, 15, 66, 13.5, 15.5, "bare_metal")
    m.col(K.ring_of_rect(m, 23, -12.5, 65, 12.5, 0.5), 15, 15.5, "steel2")
    m.box(31, -6, 15.5, 41, 2, 16, "ivory2")                                 # its label
    for y in (-4.5, -2.5, -0.5):
        m.box(32, y, 15.5, 39 - (y > -1) * 3, y + 0.5, 16.5, "blue2")
    m.box(4, -22, 0, 18, 22, 6, "gunmetal")                                  # rolls that press it flat
    for y in (-22, 16):
        m.block(5, y, 6, 17, y + 6, 24, BODY, 1)
        m.box(4.5, y - 0.5, 18, 17.5, y + 6.5, 21, TRIM)
        plate(m, 6.5, 15.5, 7, 17, y, BODY2, "steel2", "gunmetal")
        m.cylinder((11, y - 1.5, 12), 3, 1.5, "y", "gunmetal")
        m.dot(11, y - 1.5, 12, "brass", 1)
        disc(m, 11, y + 3, 3.5, 24, 25, "gunmetal")
        disc(m, 11, y + 3, 1.5, 24, 26, "bare_metal")
    m.cylinder((11, -16, 20), 3.6, 32, "y", "heat_blue")
    for y in (-15, 14):
        m.cylinder((11, y, 20), 4, 1, "y", "bare_metal")
    return done(m)


def press():
    """A drop press taller than two men, its ram up."""
    m = V.Model(66, 44, 92)
    m.box(-28, -16, 0, 28, 18, 6, "gunmetal")
    m.box(-28, -16, 6, 28, 18, 8, "gunmetal2")
    stripes(m, -27, 27, 1.5, 5, -16)
    m.block(-24, -13, 8, 24, 15, 24, BODY2, 1)
    for x in (-22, -7, 8):
        plate(m, x, x + 14, 10, 21, -13, BODY, "steel2", "gunmetal")
    louvre(m, -4, 4, 12, 19, -13.5)
    m.box(-24, -13.5, 22, 24, 15.5, 23.5, "steel2")
    m.block(-14, -13, 24, 14, 13, 27, "steel2", 1)
    m.box(-13, -12, 27, 13, 12, 28, "bare_metal")
    X, Y = m.xy()
    bar_ = (np.abs(X) < 9) & (Y > -9) & (Y < 8)                              # the work, white in the middle
    m.col(bar_, 28, 30, "ember")
    m.col((np.hypot(X / 7, (Y + 0.5) / 6) < 1), 29, 30, "furnace")
    m.col((np.hypot(X / 3.5, (Y + 0.5) / 3) < 1), 29, 30, "molten")
    for x in (-26, 18):
        m.block(x, -6, 8, x + 8, 14, 74, BODY, 1)
        m.box(x + 1, -6.5, 14, x + 7, -6, 68, "steel2")
        m.box(x + 2, -6.5, 15, x + 6, -6, 67, BODY2)
        m.box(x + 3, -7, 14, x + 5, -6, 68, TRIM)
        for z in (17, 31, 45, 59):
            m.box(x + 1, -7.5, z, x + 7, -6, z + 2, "gunmetal")
            for o in (1.5, 6):
                m.dot(x + o + 0.25, -7.5, z + 1, "bare_metal", 0.5)
        m.bar((x + 4 + (9 if x < 0 else -9), 2, 24), (x + 4 + (9 if x < 0 else -9), 2, 70), 1.6, "bare_metal")     # what the ram slides on
    m.block(-28, -12, 68, 28, 16, 84, BODY, 1.5)
    m.box(-28.5, -12.5, 70, 28.5, 16.5, 71, "steel2")
    m.box(-28, -12.5, 78, 28, -11.5, 81, TRIM)
    for x in (-26, 15):
        louvre(m, x, x + 11, 72, 77, -12)
    dial(m, 0, -12, 75, 2.8)
    m.block(-10, -12, 46, 10, 11, 57, MOVES, 1)
    stripes(m, -9.5, 9.5, 46, 50, -12)
    m.box(-9, -11, 44, 9, 10, 46, "bare_metal")
    m.box(-15, -2, 50, 15, 6, 54, MOVES2)
    m.cylinder((0, 0, 57), 5, 11, "z", "bare_metal")
    m.cylinder((0, 0, 65), 6.5, 3, "z", "gunmetal")
    round_can(m, 0, 2, 9, 84, 90, "copper", "copper", (84.5, 88), "gunmetal")
    disc(m, 0, 2, 4, 90, 91, "gunmetal")
    for k in range(8):
        m.dot(6.5 * math.cos(k * TAU / 8), 2 + 6.5 * math.sin(k * TAU / 8), 90, "bare_metal", 0.6)
    for x in (-20, 20):
        disc(m, x, 6, 3, 84, 85, "steel2")
        disc(m, x, 6, 1.5, 84, 86, "gunmetal")
    pipe(m, [(8, 4, 87), (22, 9, 87), (30, 10, 80), (30, 10, 8)], 1.3, PIPE, "steel2")
    for z in (20, 40, 60):
        m.box(25, 8, z, 32, 12, z + 1.5, "gunmetal")
    m.block(-31, -19, 8, -24, -12, 34, "gunmetal2", 0.5)                      # the controls on their post
    m.box(-30.5, -19.5, 25, -24.5, -19, 33, "steel2")
    m.box(-30, -20, 28, -27.5, -19.5, 31.5, "lamp_green")
    m.box(-27, -20, 28, -25, -19.5, 30, "lamp_red")
    m.box(-30, -20, 26, -25, -19.5, 27, "ivory2")
    return done(m)


def lathe():
    """A turning bench with an engine shaft in its jaws."""
    m = V.Model(108, 38, 40)
    m.box(-50, -11, 0, 50, 13, 2, "gunmetal2")
    m.box(-49, -10, 2, 49, 12, 6, "gunmetal")
    m.box(-48, -9, 6, 48, 11, 14, BODY2)
    for x in range(-47, 40, 19):
        plate(m, x, x + 17.5, 6.5, 13, -9, BODY, "steel2", "gunmetal")
    m.box(-48, -10, 9, 48, -9, 10.5, TRIM)
    m.box(-26, -11, 13, 48, -9, 14, "gunmetal")                              # the tray, and the ways
    for y in (-6, 6):
        m.box(-26, y, 14, 48, y + 2.5, 15.5, "bare_metal")
    m.block(-50, -11, 14, -26, 13, 36, BODY, 1.5)
    m.box(-50.5, -11.5, 16, -25.5, 13.5, 17, "steel2")
    m.box(-48.5, -11.5, 27, -27.5, -11, 34, "gunmetal")
    for i, c in enumerate(("lamp_green", "lamp_amber", "gunmetal2")):
        m.box(-47 + i * 4, -12, 31, -44.5 + i * 4, -11.5, 33, c)
    dial(m, -31.5, -11.5, 30.7, 2.2)
    m.box(-47, -12, 28, -36, -11.5, 29.5, "ivory2")
    wheel(m, -42, -11.5, 22, 3.2, "red2", "gunmetal", 1)
    louvre(m, -36, -28, 19, 25, -11)
    for x in range(-46, -28, 4):
        m.box(x, -6, 36, x + 2, 8, 36.5, "gunmetal2")
    m.cylinder((-26, 1, 25), 6, 2, "x", "gunmetal")                          # chuck and jaws
    m.cylinder((-24, 1, 25), 9, 5, "x", "bare_metal")
    m.cylinder((-23, 1, 25), 9.5, 1, "x", "steel2")
    for k in range(3):
        a = k * TAU / 3 + 0.5
        m.bar((-19, 1 + 5.5 * math.cos(a), 25 + 5.5 * math.sin(a)), (-16, 1 + 5.5 * math.cos(a), 25 + 5.5 * math.sin(a)), 1.8, "gunmetal")
    m.cylinder((-20, 1, 25), 5, 57, "x", "steel")
    for x in np.arange(-15, 36, 6):
        m.cylinder((x, 1, 25), 5, 0.5, "x", "bare_metal")
    for x, r, w, c in ((-12, 7, 5, "bare_metal"), (4, 7, 5, "copper"), (22, 7.5, 6, "bare_metal")):
        m.cylinder((x, 1, 25), r, w, "x", c)
        m.cylinder((x + w / 2 - 0.5, 1, 25), r - 0.6, 1, "x", "steel2")
    m.block(36, -8, 14, 48, 10, 32, BODY, 1.5)
    m.box(35.5, -8.5, 16, 48.5, 10.5, 17, "steel2")
    m.cylinder((33, 1, 25), 2.5, 3, "x", "bare_metal")
    wheel(m, 42, -8.5, 24, 4, "bare_metal", "gunmetal", 1)
    m.box(-1, -12, 14, 15, 11, 16, "gunmetal")                               # the slide, the post, the tool in it
    m.block(1, -14, 16, 13, -4, 22, MOVES, 1)
    wheel(m, 7, -14, 18.5, 2.6, "bare_metal", "gunmetal", 1)
    m.box(4.5, -11, 22, 9.5, -5, 24.5, "gunmetal2")
    m.box(6, -7, 23, 8, -4, 24.5, "heat_gold")
    rnd = random.Random(5)
    for _ in range(60):                                                      # swarf
        x, y = rnd.uniform(-20, 34), rnd.uniform(-11, -8)
        m.bar((x, y, 14), (x + rnd.uniform(-1, 1.5), y + rnd.uniform(-0.5, 0.5), 14.5), 0.35, rnd.choice(["bare_metal", "heat_blue", "heat_gold"]))
    return done(m)


def tools():
    """The tool wall: every spanner on its hook, its shape painted behind it."""
    m = V.Model(108, 20, 56)
    m.box(-52, 4, 10, 52, 7, 53, BODY)
    for x in (-52, -26, 0, 26):
        plate(m, x, x + 26, 13, 49, 4, BODY, "steel2", "gunmetal")
    m.box(-52.5, 3, 50, 52.5, 7.5, 53.5, "steel2")
    m.box(-52, 2.5, 50.5, 52, 3, 53, TRIM)
    m.box(-52, 0, 10, 52, 7, 12, "gunmetal2")
    m.box(-52, -0.5, 11, 52, 0, 12.5, "bare_metal")
    rnd = random.Random(9)
    for i in range(13):
        x, h = -47 + i * 7.8, rnd.randint(16, 30)
        z1, k = 47, i % 4
        for y0, y1, w, c in ((3, 3.5, 0.5, "blue2"), (1.5, 3, 0, rnd.choice(["bare_metal", "steel", "bare_metal"]))):
            if i == 8 and w == 0:                                            # one is missing. Only its shape is left
                break
            at = lambda x0, x1, za, zb, mat=None: m.box(x + x0 - w, y0, za - w, x + x1 + w, y1, zb + w, c if w else (mat or c))
            at(-1, 1, z1 - h + 4, z1 - 3)
            if k == 0:                                                       # ring spanner
                m.cylinder((x, y0, z1 - 2), 2.6 + w, y1 - y0, "y", c)
                m.cylinder((x, y0, z1 - h + 4), 2.2 + w, y1 - y0, "y", c)
                if not w:
                    m.cylinder((x, y0, z1 - 2), 1.3, y1 - y0, "y", "gunmetal2")
                    m.cylinder((x, y0, z1 - h + 4), 1, y1 - y0, "y", "gunmetal2")
            elif k == 1:                                                     # hammer
                at(-3, 3.5, z1 - 4, z1 - 1, "gunmetal")
                at(-3.5, -3, z1 - 4.5, z1 - 0.5, "steel2")
                at(-1, 1, z1 - h + 2, z1 - h + 12, "wood_warm2")
            elif k == 2:                                                     # driver
                at(-1.5, 1.5, z1 - h, z1 - h + 9, "red2")
                at(-2, 2, z1 - h + 8, z1 - h + 9.5, "gunmetal")
                at(-0.5, 0.5, z1 - 4, z1)
            else:                                                            # open spanner
                at(-2.5, 2.5, z1 - 5, z1 - 3)
                at(-2.5, -1, z1 - 4, z1)
                at(1, 2.5, z1 - 4, z1)
                at(-2, 2, z1 - h + 1, z1 - h + 4)
        m.dot(x, 2, z1 + 1.5, "brass", 0.7)
    for i in range(6):
        x = -49 + i * 17
        c = ["blue2", "gunmetal2", MOVES][i % 3]
        crate(m, x, -4, 0, 13, 9, 8, c, "steel2")
        m.box(x + 4, -4.5, 3, x + 9, -4, 5.5, "ivory2")
        m.box(x + 5, -4.5, 6, x + 8, -4, 6.5, "gunmetal")
        m.box(x + 1, -3, 7, x + 12, 4, 8, "dark")
        for k in range(9):
            m.bar((x + rnd.uniform(2, 11), rnd.uniform(-2, 3), 7), (x + rnd.uniform(2, 11), rnd.uniform(-2, 3), 8.2), 0.5, rnd.choice(["bare_metal", "steel2", "copper"]))
    return done(m)


def board(lit=1):
    """The line's board: three stations on one blue line, a lamp for each.
    The first lit of them are green."""
    m = V.Model(124, 16, 64)
    m.box(-60, 2, 6, 60, 7, 62, "gunmetal2")
    m.box(-58, 1.5, 9, 58, 2, 58, "corv_navy")
    X, Y, Z = m._grid()
    face = (np.abs(X) < 58) & (Y > 1.5) & (Y < 2) & (Z > 9) & (Z < 58)
    m.fill(face & ((np.mod(X, 8) < 0.5) | (np.mod(Z, 8) < 0.5)), "corv_navy2")
    rnd = random.Random(12)
    for _ in range(46):                                                      # stars, the ones that were steered by
        x, z = rnd.uniform(-56, 56), rnd.uniform(11, 56)
        m.box(x, 1.5, z, x + 0.5, 2, z + 0.5, rnd.choice(["steel", "white2", "blue"]))
    for z0, z1 in ((58, 62), (6, 9)):
        m.box(-60, 0, z0, 60, 2, z1, BODY)
        m.box(-60, -0.5, z0, 60, 0, z0 + 0.5, "steel2")
    for x in (-60, 58):
        m.box(x, 0, 6, x + 2, 2, 62, BODY)
    for x in range(-56, 57, 16):
        m.dot(x, 0, 7.5, "gunmetal", 0.5)
    for i, x in enumerate(range(-24, 24, 6)):                                # its name, too worn to read
        m.box(x, -0.5, 59, x + 4, 0, 61, "blue")
        m.box(x + 1 + i % 2, -0.5, 59.5 + i % 2 * 0.5, x + 2.5 + i % 2, 0, 60 + i % 2 * 0.5, BODY)
    pts = [(-44, 30), (0, 44), (44, 30)]
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        m.bar((x0, 1.5, z0), (x1, 1.5, z1), 1.1, "blue")
        for k in range(1, 10):
            t = k / 10
            m.dot(x0 + (x1 - x0) * t, 0.5, z0 + (z1 - z0) * t, "white2", 0.5)
    runs = [[(-44, 30), (-44, 14), (0, 14)]]                                 # the lane home, and the others' lanes
    if lit > 1:
        runs.append([(0, 38), (0, 14)])
    if lit > 2:
        runs.append([(44, 30), (44, 14), (0, 14)])
    for r in runs:
        pipe(m, [(x, 1.2, z) for x, z in r], 0.7, "lamp_green_dim")
    for i, (x, z) in enumerate(pts):
        m.cylinder((x, -0.5, z), 5, 2, "y", "steel2")
        m.cylinder((x, -1, z), 4.4, 1.5, "y", "bare_metal")
        m.cylinder((x, -1.5, z), 3.2, 1, "y", "gunmetal2")
        m.cylinder((x, -2, z), 2.6, 1.5, "y", "lamp_green" if i < lit else "red_dark")
        m.box(x - 6, 0.5, z - 10, x + 6, 1.5, z - 6.5, "steel2")
        m.box(x - 5.5, 0, z - 9.5, x + 5.5, 1.5, z - 7, "ivory2")
        for k in range(4):
            m.box(x - 4 + k * 2.2, -0.5, z - 9, x - 2.6 + k * 2.2, 0, z - 7.5, "blue2")
    m.box(-4, 0, 11, 4, 1.5, 17, "gold2")
    m.box(-3.5, -0.5, 11.5, 3.5, 0, 16.5, "gold")
    m.box(-1.5, -1, 13, 1.5, -0.5, 15, "gold2")
    return done(m)


def desk():
    """Posy's desk: a workbench door on trestles, plans, a kettle, one very big spanner."""
    m = V.Model(88, 38, 36)
    for x in (-34, 26):
        for y in (-10, 7):
            for o in (0, 8):
                m.bar((x + o, y, 0), (x + 4, y * 0.4, 13), 1.2, "wood_warm2")
        m.bar((x + 1.5, -9, 5), (x + 1.5, 6, 5), 0.8, "wood_warm2")
        m.bar((x + 6.5, -9, 5), (x + 6.5, 6, 5), 0.8, "wood_warm2")
        m.box(x + 2.5, -11, 11, x + 5.5, 11, 13, "wood_warm")
    m.box(-40, -14, 13, 40, 14, 15.5, BODY2)
    m.box(-39, -13, 15.5, 39, 13, 16, BODY)
    m.box(-40, -14.5, 13.5, 40, -14, 15, TRIM)
    m.col(K.ring_of_rect(m, -37, -11, -2, 11, 0.5) | K.ring_of_rect(m, 2, -11, 37, 11, 0.5), 15.5, 16, "steel2")      # it was a door: its two panels
    for y in (-9, 9):
        disc(m, -38.2, y, 0.8, 15.5, 16.5, "brass")
    m.box(-22, -10, 16, 6, 8, 16.5, "corv_navy")                             # plans of the yard
    m.box(-22.5, 7, 16, 6.5, 8.5, 17.5, "ivory2")
    X, Y = m.xy()
    m.col(K.ring_of_rect(m, -21, -9, 5, 7, 0.5), 16, 16.5, "blue")
    m.col((np.abs(X + 8) < 11) & (np.abs(np.abs(Y + 1) - 3.5 * np.sqrt(np.clip(1 - ((X + 8) / 11) ** 2, 0, 1))) < 0.35), 16, 16.5, "white2")
    m.box(-19, -1.2, 16, 3, -0.8, 16.5, "white2")
    for x in (-15, -11, -7, -3, 0):
        m.box(x, -3.5, 16, x + 0.5, 1.5, 16.5, "white2")
    for x in (-20, -17, -14):
        m.box(x, -7.5, 16, x + 2, -7, 16.5, "white2")
    m.bar((2, -8, 17), (7, -4, 17), 0.4, "red2")
    disc(m, 24, 4, 6.5, 16, 17, "gunmetal")                                  # the kettle, on its ring
    disc(m, 24, 4, 5.4, 17, 18, "ember", 4)
    m.ellipsoid((24, 4, 21.5), (5.8, 5.8, 5), "red2")
    disc(m, 24, 4, 5, 17.5, 18.5, "red_dark")
    m.ellipsoid((22.5, 2, 24), (1.6, 1.4, 1.2), "war_red", only_solid=True)
    disc(m, 24, 4, 3, 25.5, 26.5, "gunmetal")
    m.dot(24, 4, 27.5, "dark", 1.1)
    pipe(m, [(28.5, 2.5, 20), (31, 1.5, 22), (33, 0.5, 26)], 1, "red2")
    pipe(m, [(19.5, 5, 24), (20.5, 5, 29), (24, 5, 31), (27.5, 5, 29), (28.5, 5, 24)], 0.6, "dark")
    for i, c in enumerate(("ivory2", "red2", "teal2")):
        x, y = 11 + i * 6.5, -8 + i
        disc(m, x, y, 2.2, 16, 20, c)
        disc(m, x, y, 1.6, 18.5, 20, 0)
        disc(m, x, y, 1.6, 18, 18.5, "bark2")
        pipe(m, [(x + 2, y, 19), (x + 3.4, y, 18.5), (x + 2, y, 17)], 0.4, c)
    m.bar((-36, -10, 17), (-27, 7, 17), 1.6, "bare_metal")                    # the spanner
    m.bar((-35, -8.4, 18), (-28, 5, 18), 0.5, "steel2")
    a = np.arctan2(Y - 9, X + 26)
    m.col(ring(np.hypot(X + 26, Y - 9), 2.2, 4.8) & (np.abs(np.angle(np.exp(1j * (a - 1.1)))) > 0.6), 16, 18.5, "bare_metal")
    m.col(ring(np.hypot(X + 36.5, Y + 11), 1.4, 3.4), 16, 18.5, "bare_metal")
    disc(m, -34, 11, 3, 16, 17, "gunmetal")
    pipe(m, [(-34, 11, 16), (-35, 11, 24), (-34, 11, 31), (-27, 6, 34)], 0.7, "steel2", "gunmetal")
    m.cylinder((-25.5, 5, 30), 4, 3, "z", MOVES, 2.5)
    m.cylinder((-25.5, 5, 29.5), 3.2, 1, "z", "lamp_white")
    return done(m)


def lockers():
    """Eight lockers, one left open: a coat, a mug, a shift that never ended."""
    m = V.Model(94, 26, 52)
    m.box(-44.5, -4.5, 0, 44, 9, 2, "gunmetal2")
    for i in range(8):
        x = -44 + i * 11
        if i == 5:
            m.box(x, -5, 2, x + 10.5, 9, 46, "gunmetal")
            m.box(x + 1, -6, 3, x + 9.5, 6, 44, 0)
            m.box(x + 1, 5, 3, x + 9.5, 6, 44, "gunmetal2")
            m.box(x + 1, -4, 40, x + 9.5, 5, 40.5, "steel2")
            m.bar((x + 1, 1, 37.5), (x + 9.5, 1, 37.5), 0.4, "bare_metal")
            m.block(x + 2, 0, 15, x + 8, 3, 36, "blue2", 1)                   # the coat, two bright bands on it
            m.box(x + 2, -0.5, 24, x + 8, 0, 25, "opt_yellow")
            m.box(x + 2, -0.5, 20, x + 8, 0, 21, "opt_yellow")
            m.box(x + 4.8, -0.5, 16, x + 5.2, 0, 35, "corv_navy")
            m.cylinder((x + 5, -1, 40.5), 1.6, 3, "z", "red2")
            for o in (2, 5.7):
                m.block(x + o, -4, 3, x + o + 2.8, 2, 5, "bark2", 0.8)
                m.block(x + o, -1, 5, x + o + 2.8, 2, 8, "bark2", 0.8)
            m.box(x + 9.5, -14, 2.5, x + 10.5, -5, 45, BODY)                  # the door, wide open
            m.box(x + 9, -13, 26, x + 9.5, -8, 34, "ivory2")                  # and what she stuck inside it
            m.box(x + 9, -12.5, 29, x + 9.5, -8.5, 33, "blue")
        else:
            c = BODY if i % 2 else BODY2
            m.box(x, -5, 2, x + 10.5, 9, 46, "steel2")
            m.box(x + 0.5, -5.5, 2.5, x + 10, -5, 45.5, c)
            for z in (36, 38, 40, 42):
                m.box(x + 2.5, -5.5, z, x + 8, -5, z + 1, "gunmetal2")
            for z in (4, 6):
                m.box(x + 2.5, -5.5, z, x + 8, -5, z + 1, "gunmetal2")
            m.box(x + 7.5, -6.5, 21, x + 8.5, -5.5, 26, "bare_metal")
            m.box(x + 7.5, -6, 18.5, x + 9, -5.5, 20, "gunmetal")
            m.box(x + 2.5, -6, 29, x + 7, -5.5, 32.5, "steel2")
            m.box(x + 3, -6, 29.5, x + 6.5, -5.5, 32, "ivory2")
            m.box(x + 3.5, -6, 30.5, x + 5.5 + i % 2 * 0.5, -5.5, 31, "blue2")
            for z in (8, 41):
                m.box(x + 0.5, -6, z, x + 1, -5.5, z + 2.5, "gunmetal")
    m.box(-45, -6, 46, 44.5, 9.5, 47, "steel2")
    m.box(-44.5, -5.5, 47, 44, 9, 48, BODY2)
    m.box(-45, -6.5, 46, 44.5, -6, 47.5, TRIM)
    for x, c in ((-38, MOVES), (-12, "ivory2"), (24, MOVES)):                # hard hats
        ell(m, 4.6, 5.2, 48, 48.5, c, x=x, y=1.5)
        m.ellipsoid((x, 2, 48), (3.8, 4.2, 3.6), c)
        m.box(x - 0.5, -2, 48, x + 0.5, 6, 51.5, MOVES2, only_solid=True)
        m.dot(x, -1.9, 49.8, "blue", 0.8)
    m.block(2, -3, 48, 12, 5, 51, "wood_warm2", 0.5)                         # a box nobody came back for
    m.box(2, 0.5, 48, 12, 1.5, 51.5, "fabric_oat2")
    return done(m)


def engine():
    """A main engine on a stand, its covers off, taller than you."""
    m = V.Model(96, 52, 60)
    for x in (-30, 14):
        m.box(x, -18, 0, x + 6, 18, 2, "gunmetal2")
        m.box(x + 0.5, -17, 2, x + 5.5, 17, 4, "gunmetal")
        for s in (-1, 1):
            m.bar((x + 3, s * 16, 3), (x + 3, s * 9, 19), 1.7, MOVES)
            m.bar((x + 3, s * 16, 3), (x + 3, s * 16, 1), 2.4, "gunmetal")
        m.bar((x + 3, -13, 9), (x + 3, 13, 9), 1.0, MOVES2)
    x, y, z = grid(m)
    r, th = np.hypot(y, z - 31), np.arctan2(z - 31, y)
    q = np.where(x < 10, 17 - 0.004 * (x + 14) ** 2, 9 + 0.32 * np.maximum(x - 10, 0) ** 1.08)
    body = (np.abs(x) < 42) & (r < q)
    m.fill(body, "steel2")
    case = body & (x < 10)
    m.fill(case & ticks(th, 24, 0.09), "gunmetal")                           # fins between the ribs
    for k in range(-33, 10, 9):
        on = (x > k) & (x < k + 1.5)
        m.fill(on & (r < q + 0.6) & (x < 11), "copper")
        m.fill(on & (r < q + 0.9) & (r > q) & ticks(th, 24, 0.25) & (x < 11), "bare_metal")
    m.fill(body & (x < -34), BODY)
    m.fill((x > -36) & (x < -34) & (r < q + 1), "gunmetal")
    m.fill((x > -36.5) & (x < -36) & (r < q + 0.5) & (r > q - 1.5) & ticks(th, 16, 0.3), "bare_metal")
    m.fill(body & (x > 10) & (x < 16), "gunmetal")
    bell = body & (x > 14)
    m.fill(bell, "opt_iron")
    m.fill(bell & (np.mod(th * 40 / TAU, 1) < 0.28), "opt_iron2")            # cooling channels down the bell
    for k in (20, 28):
        m.fill((x > k) & (x < k + 1.2) & (r < q + 0.7) & (r > q - 2), "steel2")
    m.fill(bell & (x > 34), "heat_gold")
    m.fill(bell & (x > 37.5), "heat_blue")
    m.fill((x > 16) & (r < q - 2), 0)
    m.fill((x > 15) & (x < 17) & (r < 4), "soot")
    for i in range(10):
        a = i * TAU / 10
        c, s = math.cos(a), math.sin(a)
        w = 0.8 + 0.35 * (i % 2)
        pipe(m, [(-34, 15 * c, 31 + 15 * s), (-26, 18.4 * c, 31 + 18.4 * s), (-6, 18.8 * c, 31 + 18.8 * s), (8, 14.6 * c, 31 + 14.6 * s), (18, 11.6 * c, 31 + 11.6 * s)], w, ["copper", "soot", "red2"][i % 3], "steel2")
    m.block(-12, -23, 23, 5, -15, 37, BODY, 1)                               # its box of brains, the lid off
    m.box(-10.5, -23.5, 25, 3.5, -23, 35, "gunmetal2")
    for i in range(4):
        m.box(-9.5 + i * 3.3, -24, 26, -7.5 + i * 3.3, -23, 32, ["atlas_green", "blue2", "atlas_green", "copper"][i])
    m.box(-9.5, -24, 33, -8, -23.5, 34, "lamp_green")
    m.box(-7, -24, 33, -5.5, -23.5, 34, "lamp_amber")
    m.box(-12.5, -23.5, 35.5, 5.5, -15, 36.5, TRIM)
    return done(m)


def slip():
    """A stretch of the slip's open floor: bars, and the dark under them."""
    m = V.Model(16, 16, 3)
    X, Y = m.xy()
    m.col((np.mod(X + Y, 8) < 0.7) | (np.mod(X - Y, 8) < 0.7), 0, 1, "gunmetal2")
    m.col((np.mod(X + 0.5, 4) < 1) | (np.mod(Y + 0.5, 4) < 1), 1, 1.5, "gunmetal")
    m.col((np.mod(X + 0.5, 8) < 1) | (np.mod(Y + 0.5, 8) < 1), 1, 2, "steel2")
    m.col((np.abs(X) > 7.5) | (np.abs(Y) > 7.5), 1, 2.5, BODY2)
    m.col((np.abs(np.abs(X) - 7) < 0.5) & (np.abs(np.abs(Y) - 7) < 0.5), 1, 2.5, "bare_metal")
    m.soft = False
    return m


def cradle():
    """A blue block that holds a ship by its belly."""
    m = V.Model(40, 26, 18)
    m.box(-18, -10, 0, 18, 10, 4, "gunmetal")
    stripes(m, -17.5, 17.5, 0.5, 3.5, -10)
    m.block(-15, -8, 4, 15, 8, 10, "blue2", 1)
    m.box(-15.5, -8.5, 4, 15.5, 8.5, 5, "gunmetal2")
    for x in (-13.5, 2):
        plate(m, x, x + 11.5, 5.5, 9.5, -8, "blue", "corv_navy", "bare_metal")
    for x in (-15, 13):
        m.cylinder((x, 0, 7), 2.5, 2, "x", "bare_metal")
    X, Y = m.xy()
    top = 14 - 1.6 * np.clip(1 - (Y / 7) ** 2, 0, 1)                          # hollowed by the keels it has held
    m.col((np.abs(X) < 12) & (np.abs(Y) < 7), 10, top, "soot")
    m.col((np.abs(X) < 12) & (np.abs(Y) < 7) & (np.mod(X, 3) < 0.6), 10, top, "gunmetal2")
    for x in (-12, 11):
        m.box(x, -7.5, 10, x + 1, 7.5, 11.5, "bare_metal")
    return done(m)


# ---------------------------------------------------------- The Trade House

ORE = {"iron": ("rusty", "rust2", "copper"), "ice": ("teal2", "rock_ice", "teal"), "gold": ("gold2", "ochre", "gold"), "coal": ("rock3", "rock4", "steel2")}


def heaped(m, inside, top, mats, seed, size=3.2, floor=0.0):
    """Ore, lying as it fell: lumps of every size with flat faces, each its own
    tone, the light ones where it was broken fresh. `top` is the height (a
    number or an array) of the pile, `floor` what it lies on."""
    X, Y = np.broadcast_arrays(*m.xy())
    top = np.broadcast_to(np.asarray(top, float), X.shape)
    rnd = np.random.default_rng(seed)
    h, tone = np.array(top - size * 0.35), np.zeros(X.shape)
    for s, lift in ((size * 1.6, 0.35), (size, 0.8)):                        # a jittered grid of lumps, twice over
        i, j = np.floor(X / s), np.floor(Y / s)
        best = np.full(X.shape, 9e9)
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                ci, cj = (i + di).astype(int), (j + dj).astype(int)
                k = (ci * 73856093 ^ cj * 19349663 ^ int(s * 977) ^ seed * 83492791) & 0x7FFFFFFF
                u = [((k * p) % 1009) / 1009.0 for p in (31, 57, 83, 113, 131)]
                cx, cy = (ci + 0.15 + 0.7 * u[0]) * s, (cj + 0.15 + 0.7 * u[1]) * s
                d = np.maximum(np.abs(X - cx) * (0.8 + 0.5 * u[2]) + np.abs(Y - cy) * 0.35, np.abs(Y - cy) * (0.8 + 0.5 * u[3]) + np.abs(X - cx) * 0.35)
                on = d < best
                best = np.where(on, d, best)
                near = on & (d < s * 0.62)
                ti = np.clip(((cx + m.sx / 4) * 2).astype(int), 0, m.sx - 1)     # a lump lies as high as its middle
                tj = np.clip(((cy + m.sy / 4) * 2).astype(int), 0, m.sy - 1)
                hh = 0.75 * top[ti, tj] + 0.25 * top + lift * s * (0.75 - d / s) + (u[4] - 0.5) * s * 0.45 + ((X - cx) * (u[2] - 0.5) + (Y - cy) * (u[3] - 0.5)) * 0.5
                put = near & (hh > h)
                h = np.where(put, hh, h)
                tone = np.where(put, u[4] + 0.001, tone)
    Z = m._grid()[2]
    cells = inside[:, :, None] & (Z > floor) & (Z < np.maximum(h, floor + 1)[:, :, None]) & (m.g == 0)
    m.g[cells] = M[mats[1]]
    for lo, hi, c in ((-1, 0.4, mats[0]), (0.86, 2, mats[2])):
        m.g[cells & ((tone >= lo) & (tone < hi))[:, :, None]] = M[c]


def silo(kind):
    """One of the great silos, cut open at the height of a man's chest: you
    look over the rim at what is in it."""
    m = V.Model(80, 78, 40)
    X, Y = m.xy()
    d, a = np.hypot(X, Y * 1.06), np.arctan2(Y * 1.06, X)
    m.col(d < 39.5, 0, 2, "gunmetal")
    m.col(d < 38.6, 2, 3, "gunmetal2")
    m.col(ring(d, 37.6, 38.8) & ticks(a, 28, 0.12, 0.06), 2, 3.5, "bare_metal")
    m.col(ring(d, 31, 37), 3, 26, BODY)
    side = ring(d, 36, 37)
    m.col(side & ticks(a, 14, 0.05), 3, 26, "steel2")                        # staves, and the hoops round them
    m.col(ring(d, 36, 37.6) & ticks(a, 14, 0.1, 0.52), 3, 26, BODY2)
    for z in (7, 14):
        m.col(ring(d, 36, 38), z, z + 1.5, "gunmetal")
        m.col(ring(d, 37.8, 38.4) & ticks(a, 14, 0.12, 0.3), z - 0.5, z + 2, "bare_metal")
    m.col(ring(d, 36, 37.3), 17.5, 21.5, ORE[kind][0])                       # its colour
    m.col(ring(d, 36, 37.3), 18, 18.5, ORE[kind][2])
    m.col(ring(d, 36, 37.3), 23, 25, TRIM)
    m.col(ring(d, 30, 38.4), 26, 27.5, "steel2")
    m.col(ring(d, 30.5, 38), 27.5, 28, BODY)
    m.col(ring(d, 30, 38.4) & ticks(a, 20, 0.05), 27, 28, "steel2")
    m.col(ring(d, 30, 31.2), 26, 28, "gunmetal")
    m.col(ring(d, 34, 34.8) & ticks(a, 20, 0.12, 0.5), 28, 28.5, "bare_metal")
    m.col(d <= 30, 3, 40, 0)
    m.col(d <= 31, 0, 3, "gunmetal")
    heaped(m, d <= 31, 25.5 - d * 0.42, ORE[kind], len(kind) * 7)
    for i in range(12):                                                      # the rail that keeps you out
        x, y = 34 * math.cos(i * TAU / 12 + 0.26), 32.1 * math.sin(i * TAU / 12 + 0.26)
        m.bar((x, y, 28), (x, y, 37), 0.7, "hazard" if i % 3 == 0 else "bare_metal")
    m.col(ring(d, 33.5, 34.5), 36.5, 37.5, "bare_metal")
    m.col(ring(d, 33.7, 34.3), 32, 32.5, "steel2")
    for x in (17, 22):                                                       # the ladder up its side
        m.bar((x, -36.5 + (x - 17) * 0.4, 2), (x, -36.5 + (x - 17) * 0.4, 34), 0.6, MOVES)
    for z in range(4, 34, 3):
        m.bar((17, -36.5, z), (22, -34.5, z), 0.45, MOVES)
    m.box(-9, -38, 5, 9, -34, 18, "gunmetal")                                # its plate: how full, and of what
    m.box(-8, -38.5, 6, 8, -38, 17, "steel2")
    m.box(-7.5, -39, 6.5, 7.5, -38.5, 16.5, "ivory2")
    m.box(-6.5, -39, 11, -0.5, -38.5, 15.5, ORE[kind][0])
    m.box(-5, -39, 12, -2, -38.5, 14, ORE[kind][2])
    for z, w in ((14.5, 5.5), (13, 4), (11.5, 5)):
        m.box(1, -39, z, 1 + w, -38.5, z + 0.5, "gunmetal")
    m.box(-6.5, -39, 8, 6.5, -38.5, 9.5, "gunmetal2")
    m.box(-6, -39, 8.5, 3.5, -38.5, 9, "lamp_green_dim")
    m.box(10.5, -37.5, 7, 14, -34, 18, "gunmetal")
    m.box(11.5, -38, 8, 13, -37.5, 17, "gunmetal2")
    m.box(11.5, -38, 8, 13, -37.5, 14.5, "lamp_green")
    return done(m)


def heap():
    """The stockpile: a round pit with ore lying in a crescent, and the slewing
    arm that has worked it for sixty years."""
    m = V.Model(172, 156, 80)
    X, Y = m.xy()
    d, a = np.hypot(X, Y * 1.1), np.arctan2(Y * 1.1, X)
    m.col(d < 85.5, 0, 1, "gunmetal")
    m.col(ring(d, 76, 84), 1, 8, BODY)
    m.col(ring(d, 83, 84) & ticks(a, 36, 0.04), 1, 8, "steel2")
    m.col(ring(d, 83, 84.6), 1, 2, "gunmetal")
    m.col(ring(d, 83, 84.5), 4.5, 6.5, TRIM)
    m.col(ring(d, 75.5, 84.4), 8, 9.5, "steel2")
    m.col(ring(d, 76, 84), 9, 10, BODY)
    m.col(ring(d, 76, 84) & ticks(a, 36, 0.04), 9, 10, "steel2")
    m.col(ring(d, 82, 83.4) & ticks(a, 48, 0.5), 9.5, 10, "hazard")
    m.col(ring(d, 77.5, 80.5) & ticks(a, 120, 0.4), 10, 10.5, "gunmetal")     # sleepers, and the rail the arm runs on
    m.col(ring(d, 78.6, 79.6), 10, 12, "bare_metal")
    m.col(d <= 76, 0.5, 1.5, "hdeck2")
    m.col((d <= 76) & (ticks(a, 24, 0.02) | (np.mod(d, 19) < 0.6)), 1, 1.5, "gunmetal")
    rnd = random.Random(6)
    for _ in range(90):                                                      # what rolled away
        q, r = rnd.uniform(-1.9, -0.5), rnd.uniform(20, 72)
        m.dot(r * math.cos(q), r * math.sin(q) / 1.1, 1.8, rnd.choice(ORE["iron"][:2]), rnd.uniform(0.5, 1.3))
    ring_ = np.clip(1 - np.abs(d - 46) / 30, 0, 1)
    end = np.clip((math.pi - np.abs(np.angle(np.exp(1j * (a - 1.9)))) - 0.5) * 1.7, 0, 1)
    pile = ring_ * end * 33
    heaped(m, (d < 75) & (pile > 1.5), pile, ORE["iron"], 31, 4.2)
    # the post, and two arms: the short one throws ore on, the long one digs it off
    round_can(m, 0, 0, 15, 1, 8, "gunmetal", "steel2")
    for k in range(16):
        m.dot(13 * math.cos(k * TAU / 16), 13 * math.sin(k * TAU / 16), 8.3, "bare_metal", 0.9)
    r, th = np.hypot(X, Y), np.arctan2(Y, X)
    m.col(r < 10, 8, 58, BODY2)
    m.col(ring(r, 9, 10) & ticks(th, 8, 0.05), 8, 58, "steel2")
    m.col(ring(r, 8, 11.5) & ticks(th, 8, 0.12, 0.56), 8, 14, "gunmetal")
    for z in (20, 32):
        m.col(ring(r, 9, 10.5), z, z + 1, "steel2")
    m.col(ring(r, 9, 10.6), 44, 48, TRIM)
    disc(m, 0, 0, 14, 58, 60, "gunmetal")
    m.col(ring(r, 12, 15) & ticks(th, 40, 0.5), 58, 59.5, "bare_metal")      # the ring gear it turns on
    disc(m, 0, 0, 14, 60, 68, BODY)
    m.col(ring(r, 13, 14.5), 62, 65, "hazard")
    m.col(ring(r, 13, 14.5) & ticks(th, 14, 0.5), 62, 65, "hazard_k")
    m.col(ring(r, 0, 13) & ticks(th, 8, 0.04), 67.5, 68, "steel2")
    round_can(m, 0, 0, 9, 68, 74, "steel2", "gunmetal", (70,), "bare_metal")
    disc(m, 0, 0, 3.5, 74, 75, "gunmetal2")
    disc(m, 0, 0, 2.8, 75, 78, "lamp_amber")
    for an, r1, n in ((-0.55, 76, 7), (2.35, 58, 5)):
        c, s = math.cos(an), math.sin(an) / 1.1
        at = lambda q, o, z: (c * q - s * o, s * q + c * o, z)
        lo, hi = lambda q: 56 - 8 * (q - 12) / (r1 - 12), lambda q: 66 - 8 * (q - 12) / (r1 - 12)
        for o in (-5, 5):
            m.bar(at(10, o, 56), at(r1, o, lo(r1)), 1.2, MOVES)
            m.bar(at(10, o, 66), at(r1, o, hi(r1)), 1.2, MOVES)
            for k in range(n):
                q0, q1 = 12 + (r1 - 12) * k / n, 12 + (r1 - 12) * (k + 1) / n
                m.bar(at(q0, o, lo(q0)), at(q0, o, hi(q0)), 0.8, "opt_yellow")
                m.bar(at(q0, o, lo(q0)), at(q1, o, hi(q1)), 0.7, MOVES2)
                m.dot(*at(q0, o, hi(q0) + 0.8), "gunmetal", 1.2)
                m.bar(at(q0, -5, hi(q0)), at(q0, 5, hi(q0)), 0.6, MOVES)
        m.bar(at(12, 0, 60.5), at(r1, 0, 52.5), 3, "gunmetal2")               # the belt in it, with ore on
        for k in range(int((r1 - 14) / 3)):
            q0 = 14 + k * 3
            m.dot(*at(q0, rnd.uniform(-1.2, 1.2), lo(q0) + 7), rnd.choice(ORE["iron"]), rnd.uniform(1, 1.8))
    x, y = 76 * math.cos(-0.55), 76 * math.sin(-0.55) / 1.1
    m.box(x - 7, y - 6, 12, x + 7, y + 6, 18, "gunmetal")                    # the long arm's foot, on the rail
    stripes(m, x - 7, x + 7, 12.5, 17, y - 6)
    m.block(x - 6, y - 5.5, 18, x + 6, y + 5.5, 48, BODY, 1)
    m.box(x - 6.5, y - 6, 27, x + 6.5, y + 6, 28, "steel2")
    m.box(x - 5.5, y - 6, 31, x + 5.5, y - 5, 42, "gunmetal")
    m.box(x - 4.5, y - 6.5, 32, x + 4.5, y - 6, 41, "window_dim")
    m.box(x - 4.5, y - 6.5, 32, x + 4.5, y - 6, 34, "gunmetal2")
    m.box(x - 0.25, y - 6.5, 32, x + 0.25, y - 6, 41, "gunmetal")
    louvre(m, x - 4, x + 4, 20, 26, y - 5.5)
    m.box(x - 6.5, y - 6, 47, x + 6.5, y + 6, 49, MOVES)
    x, y = 58 * math.cos(2.35), 58 * math.sin(2.35) / 1.1
    m.cylinder((x, y, 42), 3.5, 12, "z", "gunmetal", 5.5)                     # the spout of the short one
    disc(m, x, y, 5.8, 53, 54, MOVES)
    disc(m, x, y, 4.2, 53.5, 54.5, "dark")
    return done(m, False)


def belt():
    """A stretch of the ore belt, running."""
    m = V.Model(130, 26, 26)
    for x in range(-60, 61, 24):
        for y in (-9, 6):
            m.box(x - 2, y, 0, x + 2, y + 3, 11, "gunmetal")
            m.box(x - 3, y - 0.5, 0, x + 3, y + 3.5, 1, "gunmetal2")
        m.bar((x, -8, 2), (x, 8, 9), 0.8, "steel2")
    for x in range(-58, 60, 6):                                              # idlers under it
        m.cylinder((x, -8, 11), 1.3, 16, "y", "bare_metal")
    for y in (-11, 8):
        m.box(-64, y, 10, 64, y + 3, 16, BODY)
        m.box(-64, y, 16, 64, y + 3, 17, "steel2")
        m.box(-64, y, 10, 64, y + 3, 10.5, "steel2")
    m.box(-64, -11.5, 12.5, 64, -11, 14.5, TRIM)
    for x in range(-64, 65, 16):
        m.box(x - 0.25, -11.5, 10, x + 0.25, -11, 17, "steel2")
    X, Y = m.xy()
    m.box(-64, -8, 12, 64, 8, 12.5, "dark")
    m.col((np.abs(Y) < 8) & (np.abs(X) < 64) & (np.abs(Y) > 5.5), 12.5, 13.5, "dark")
    heaped(m, (np.abs(X) < 64) & (np.abs(Y) < 6.6), 17.5 - np.abs(Y) * 0.7, ORE["iron"], 5, 2.6, 12.5)
    for i, x in enumerate(range(-60, 61, 12)):
        m.box(x, -12, 15, x + 3, -11, 17, "gunmetal")
        m.box(x + 0.5, -12.5, 15.5, x + 2.5, -12, 16.5, "lamp_amber" if i % 2 else "steel2")
    m.bar((-64, -11.8, 11), (64, -11.8, 11), 0.4, "red2")                    # the cord you pull when it takes your sleeve
    return done(m, False)


def spout():
    """A loading arm on the quay: a lattice mast, a boom, a telescoping chute."""
    m = V.Model(60, 86, 118)
    m.box(-20, 18, 0, 20, 40, 5, "gunmetal")
    m.box(-20, 17.5, 0, 20, 18, 1, "bare_metal")
    m.block(-18, 20, 5, 18, 38, 14, MOVES, 1)
    stripes(m, -17, 17, 7, 13, 20)
    wheels(m, 16.5, (-14, 14))
    for x in (-13, 8):
        for y in (22, 32):
            m.box(x, y, 14, x + 5, y + 5, 104, BODY)
            m.box(x + 1.5, y - 0.5, 14, x + 3.5, y, 104, BODY2)
            for z in range(28, 100, 14):
                m.box(x - 0.5, y - 0.5, z, x + 5.5, y + 5.5, z + 1, "steel2")
        for z in range(16, 98, 14):
            m.bar((x + 2.5, 25, z), (x + 2.5, 34, z + 12), 0.9, "steel2")
    for z in range(16, 98, 14):
        m.bar((-8, 24, z), (8, 24, z + 12), 0.8, "steel2")
        m.bar((8, 24, z), (-8, 24, z + 12), 0.8, "gunmetal")
        m.box(-8, 22.5, z - 0.5, 8, 25, z + 1, "gunmetal2")
    for x in (-15, 9):                                                       # the boom, an enclosed belt in it
        m.box(x, -34, 98, x + 6, 40, 106, MOVES)
        m.box(x - 0.5, -34, 99.5, x + 6.5, 40, 100.5, MOVES2)
        m.box(x + 1.5, -34, 106, x + 4.5, 40, 106.5, "gunmetal")
        for y in range(-32, 40, 8):
            m.box(x, y, 106, x + 6, y + 1, 107, MOVES)
    m.box(-9, -34, 98, 9, 40, 109, BODY2)
    X, Y = m.xy()
    m.col((np.abs(X) < 9) & (Y > -34) & (Y < 40), 109, 109.5 + 1.5 * np.sqrt(np.clip(1 - (X / 9.5) ** 2, 0, 1)), BODY)
    for y in range(-34, 40, 12):
        m.col((np.abs(X) < 9.3) & (Y > y) & (Y < y + 1), 109, 110 + 1.5 * np.sqrt(np.clip(1 - (X / 9.8) ** 2, 0, 1)), "steel2")
    m.col((np.abs(X) < 2) & (Y > -34) & (Y < 40), 110, 111.5, TRIM)
    for y in range(-30, 38, 12):
        m.box(3.5, y + 2, 110, 7, y + 7, 111, "gunmetal")                    # hatches
        m.box(4, y + 2.5, 110.5, 6.5, y + 6.5, 111.5, "gunmetal2")
    m.block(-12, 14, 74, 12, 22, 94, BODY, 1)                                # the man in the box
    m.box(-11.5, 13.5, 80, 11.5, 14, 91, "gunmetal")
    m.box(-10.5, 13, 81, 10.5, 13.5, 90, "window_dim")
    m.box(-10.5, 13, 81, 10.5, 13.5, 83, "gunmetal2")
    m.box(-2.5, 13, 83, 2.5, 13.5, 86.5, "gunmetal2")
    m.cylinder((0, 13, 87.5), 1.7, 0.5, "y", "gunmetal2")
    for x in (-4, 3.5):
        m.box(x, 12.5, 81, x + 0.5, 13.5, 90, "gunmetal")
    m.box(-12.5, 13.5, 75, 12.5, 14, 77.5, TRIM)
    m.box(-13, 11, 92, 13, 22, 93, "steel2")
    for r, z0, z1, c, trim in ((11, 86, 100, BODY, TRIM), (8.5, 70, 87, BODY2, "bare_metal"), (6.5, 56, 71, BODY, "steel2")):
        disc(m, 0, -28, r, z0, z1, c)
        disc(m, 0, -28, r + 0.6, z0, z0 + 1.5, "gunmetal")
        disc(m, 0, -28, r + 0.6, z0 + 5, z0 + 8, trim)
        for z in np.arange(z0 + 10, z1 - 1, 2.5):
            disc(m, 0, -28, r + 0.1, z, z + 0.5, "steel2")
        m.bar((r + 1, -28, z0), (r + 1, -28, z1), 0.6, "bare_metal")
    disc(m, 0, -28, 7.4, 54.5, 57, "hazard")
    a = np.arctan2(Y + 28, X)
    m.col((np.hypot(X, Y + 28) < 7.6) & ticks(a, 12, 0.5), 54.5, 57, "hazard_k")
    disc(m, 0, -28, 5, 54, 55, "dark")
    for x in (-13, 11):
        for y in (-30, 0):
            m.box(x - 0.5, y - 0.5, 97, x + 3.5, y + 6.5, 98, "gunmetal")
            m.box(x, y, 96, x + 3, y + 6, 97.5, "lamp_white")
    return done(m)


def wagon():
    """One of the line's own ore boxes, open on top, blue stripe and all."""
    m = V.Model(84, 46, 34)
    m.box(-38, -18, 2, 38, 18, 5, "gunmetal2")
    for x in (-34, -22, 14, 26):
        m.box(x, -18, 0, x + 8, 18, 3, "dark")
    m.box(-40, -20, 5, 40, 20, 27, BODY)
    X, Y = m.xy()
    m.col((np.abs(X) < 37.5) & (np.abs(Y) < 17.5), 7, 34, 0)
    for x in range(-40, 41, 10):
        for y in (-21, 20):
            m.box(max(-40, x - 1), y, 5, min(40, x + 1), y + 1, 27, "steel2")
        if x < 40:
            m.box(x + 1, -20.5, 6, x + 9, -20, 12, BODY2)                    # pressed panels
            m.box(x + 1.5, -20.5, 6.5, x + 8.5, -20, 11.5, BODY)
    m.box(-40, -21.5, 13, 40, -20, 19, TRIM)
    m.box(-40, -21.5, 15.5, 40, -21, 16.5, "white2")
    for x0, y0, x1, y1 in ((-41, -21.5, 41, -17), (-41, 17, 41, 21.5), (-41, -21.5, -37, 21.5), (37, -21.5, 41, 21.5)):
        m.box(x0, y0, 26, x1, y1, 28.5, "steel2")
        m.box(x0 + 0.5, y0 + 0.5, 28, x1 - 0.5, y1 - 0.5, 29, BODY)
    for x in (-39, 39):
        for y in (-19.3, 19.3):
            disc(m, x, y, 1.8, 28, 30.5, "gunmetal")                         # what the crane takes it by
            disc(m, x, y, 0.8, 30, 30.5, "dark")
    m.box(20, -22, 8, 34, -21, 24, "steel2")
    m.box(20.5, -22.5, 8.5, 33.5, -22, 23.5, "ivory2")
    m.box(22, -22.5, 16, 27, -22, 22, "gold2")
    for z, w in ((21, 4), (19, 3), (17, 4), (14, 9), (12, 7), (10, 9)):
        m.box(28 if z > 15 else 22, -22.5, z, (28 if z > 15 else 22) + w, -22, z + 0.5, "gunmetal")
    for x in (-38.5, 36):                                                    # latches
        m.box(x, -22, 9, x + 2.5, -21, 23, "gunmetal")
        m.box(x + 0.75, -22.5, 14, x + 1.75, -22, 18, "bare_metal")
    heaped(m, (np.abs(X) < 37.5) & (np.abs(Y) < 17.5), 28 - np.abs(X) * 0.12 - np.abs(Y) * 0.2, ORE["gold"], 12, 3, 7)
    return done(m)


def books(m, x0, x1, y, z, tall, rnd, tones, gap=0.06):
    """A shelf of spines at y, each its own height, thickness and band."""
    x = x0
    while x < x1 - 1:
        w, h = rnd.choice([1.5, 2, 2, 2.5]), rnd.uniform(tall - 2, tall)
        b, c = y + rnd.choice([0, 0, 0.5, 1]), rnd.choice(tones)
        m.box(x, b, z, min(x1, x + w), y + 5, z + h, c)
        m.box(x, b, z + h - 2.5, min(x1, x + w), b + 0.5, z + h - 2, "gold2")
        if w > 1.6:
            m.box(x, b, z + 1, min(x1, x + w), b + 0.5, z + 1.5, "gold2")
        x += w + (3 if rnd.random() < gap else 0)
        if rnd.random() < 0.4:
            x += 0.5


def ledgers():
    """Thirty years of ledgers, one a month, and the ladder that reaches them."""
    m = V.Model(64, 24, 68)
    m.box(-28, 0, 0, 28, 9, 62, "wood_warm2")
    m.box(-27, -1, 0, 27, 8, 2, "bark2")
    rnd = random.Random(30)
    tones = ["blue2", "blue2", "corv_navy2", "blue", "fabric_oat2", "red2", "corv_navy"]
    for row in range(5):
        z = 3 + row * 12
        m.box(-26, -1, z, 26, 7, z + 10.5, 0)
        m.box(-26, 6, z, 26, 7, z + 10.5, "bark2")
        books(m, -26, 26, -0.5, z, 9, rnd, tones)
        m.box(-28, -1.5, z - 2, 28, 7, z, "wood_warm")
        m.box(-28, -2, z - 1.5, 28, -1.5, z - 0.5, "wood_warm2")
        for k in range(4):                                                   # which years
            m.box(-23 + k * 13, -2, z - 1.5, -19 + k * 13, -1.5, z - 0.5, "brass")
    for x in (-28.5, 26.5):
        m.box(x, -2, 0, x + 2, 9, 62, "wood_warm")
    m.box(-30, -2.5, 61, 30, 9.5, 63, "wood_warm2")
    m.box(-29.5, -2, 63, 29.5, 9, 65, "wood_warm")
    m.box(-28, -3, 62, 28, -2, 62.5, "wood_warm")
    m.bar((-27, -3.5, 60), (27, -3.5, 60), 0.6, "brass")                     # the rail the ladder hangs on
    for x in (-20, 2):
        m.block(x, 1, 65, x + 9, 6, 67.5, rnd.choice(["fabric_oat2", "red2"]), 0.5)
    for x in (8, 20):
        m.bar((x, -9, 0), (x, -3, 62), 0.9, "brass")
        m.bar((x, -9, 0), (x, -9, 1), 1.5, "gunmetal")
    for k in range(9):
        y = -8.6 + k * 0.62
        m.box(8, y - 1, 4 + k * 6.5, 20, y + 1, 5 + k * 6.5, "wood_warm")
        m.box(8, y - 1, 4 + k * 6.5, 20, y - 0.5, 4.5 + k * 6.5, "wood_warm2")
    return done(m)


def panelled(m, x0, x1, y, z0, z1, n, inner="wood_warm", knob="brass"):
    """A row of fielded wooden panels on a south face."""
    w = (x1 - x0) / n
    for i in range(n):
        a, b = x0 + i * w + 0.5, x0 + (i + 1) * w - 0.5
        m.box(a, y - 0.5, z0, b, y, z1, "wood_warm")
        m.box(a + 1, y - 0.5, z0 + 1, b - 1, y, z1 - 1, "bark2")
        m.box(a + 1.5, y - 1, z0 + 1.5, b - 1.5, y, z1 - 1.5, inner)
        if knob:
            m.dot((a + b) / 2, y - 1, (z0 + z1) / 2, knob, 0.8)


def banker(m, x, y, z):
    """A brass lamp with a green shade."""
    disc(m, x, y, 4.5, z, z + 1, "brass")
    disc(m, x, y, 3.5, z + 1, z + 1.5, "gold2")
    m.bar((x, y, z + 1), (x, y, z + 14), 0.7, "brass")
    m.dot(x, y, z + 6, "gold2", 1.2)
    X, Y, Z = m._grid()
    q = np.hypot((Y - y + 1) / 5, (Z - z - 12.5) / 4.5)
    on = (np.abs(X - x) < 8) & (Z > z + 12.5)
    m.fill(on & (q < 1), "atlas_green")
    m.fill((np.abs(X - x) < 7.5) & (Z > z + 11.5) & (Z < z + 12.5) & (np.abs(Y - y + 1) < 4), "lamp_white")
    m.fill(on & (Z < z + 13) & (q < 1.05), "brass")
    m.dot(x, y - 1, z + 17.5, "brass", 0.8)


def scales():
    """The assay bench: a brass balance, a tray for each ore, a lamp."""
    m = V.Model(96, 34, 58)
    m.box(-42, -10, 0, 42, 11, 2, "bark2")
    m.box(-42, -10, 2, 42, 11, 14, "wood_warm2")
    panelled(m, -42, 42, -10, 2.5, 13, 5)
    m.box(-44, -12, 14, 44, 13, 17, "wood_warm")
    m.box(-43.5, -12.5, 14.5, 43.5, -12, 15.5, "wood_warm2")
    m.box(-43, -11, 17, 43, 12, 17.5, "wood_warm")
    m.box(-38, -8, 17.5, -2, 10, 18, "atlas_green")                          # felt under it, a drawer of its own
    m.block(-29, -5, 18, -11, 7, 21, "wood_warm2", 0.5)
    m.box(-22, -5.5, 19, -18, -5, 20, "brass")
    disc(m, -20, 1, 3, 21, 22, "gold2")
    m.bar((-20, 1, 21), (-20, 1, 48), 1.1, "brass")
    m.dot(-20, 1, 30, "gold2", 1.6)
    m.dot(-20, 1, 50, "gold", 1.7)
    m.bar((-37, 1, 45), (-3, 1, 49), 0.8, "brass")
    m.bar((-20, 0, 47), (-18.5, 0, 36), 0.35, "gunmetal")                     # the needle and its card
    m.box(-24, 0, 33, -16, 0.5, 36, "ivory2")
    for k in range(4):
        m.box(-23 + k * 2, -0.5, 34, -22.5 + k * 2, 0, 35.5, "gunmetal")
    for x, z in ((-36, 45), (-4, 49)):
        m.dot(x, 1, z, "gold2", 1.2)
        for o, p in ((-5.5, 0), (5.5, 0), (0, -5)):
            m.bar((x, 1, z), (x + o, 1 + p, z - 15.5), 0.3, "gold2")
        disc(m, x, 1, 5, z - 17.5, z - 17, "brass")
        disc(m, x, 1, 6.5, z - 17, z - 16, "brass", 4.5)
        disc(m, x, 1, 6.5, z - 16, z - 15.5, "gold", 5.8)
    X, Y = m.xy()
    heaped(m, np.hypot(X + 36, Y - 1) < 4.5, 31.5 - 0.3 * np.hypot(X + 36, Y - 1), ORE["iron"], 3, 1.8, 28)
    disc(m, -4, 1, 2.6, 32.5, 36.5, "steel")
    disc(m, -4, 1, 1, 36.5, 38, "steel2")
    for i, k in enumerate(ORE):
        x = 8 + i * 7.4
        m.box(x, -9, 17.5, x + 6.6, 2, 21, "gunmetal")
        m.box(x + 0.6, -8.4, 18, x + 6, 1.4, 21, 0)
        heaped(m, (X > x + 0.6) & (X < x + 6) & (Y > -8.4) & (Y < 1.4), 20.5, ORE[k], 4 + i, 1.8, 18)
        m.box(x + 1.3, -9.5, 18.5, x + 5.3, -9, 20.5, "ivory2")
    m.block(8, 5, 17.5, 27, 11, 22, "wood_warm2", 0.5)                       # the weights, in their box
    for k in range(5):
        r = 1.7 - k * 0.22
        disc(m, 10.5 + k * 3.6, 8, r, 22, 24.5 - k * 0.4, "brass")
        disc(m, 10.5 + k * 3.6, 8, 0.5, 24, 25.5 - k * 0.4, "gold2")
    disc(m, 40, 8, 3, 17.5, 18.5, "gunmetal")
    pipe(m, [(40, 8, 18), (41, 8, 31), (39, 7, 41), (30, 0, 46)], 0.8, "gunmetal", "steel2")
    m.cylinder((29, -0.5, 42.5), 5, 4, "z", BODY, 2.5)
    m.cylinder((29, -0.5, 42), 4, 1, "z", "lamp_white")
    return done(m)


def counter():
    """Ida's desk: a banker's counter with a brass rail, the ledger open on it, a green lamp."""
    m = V.Model(92, 38, 42)
    m.box(-42, -13, 0, 42, 13, 2, "bark2")
    m.box(-42, -13, 2, 42, 13, 15, "wood_warm2")
    panelled(m, -42, 42, -13, 2.5, 14, 5, "blue2", "gold")
    m.box(-44, -15, 15, 44, 15, 17, "wood_warm")
    m.box(-43.5, -14.5, 17, 43.5, 14.5, 18, "wood_warm")
    m.box(-44, -15.5, 15.5, 44, -15, 16.5, "wood_warm2")
    m.bar((-43, -16.5, 8), (43, -16.5, 8), 0.7, "brass")
    for x in range(-42, 43, 14):
        m.bar((x, -16.5, 8), (x, -13, 8), 0.6, "gold2")
        m.dot(x, -16.5, 8, "gold", 1.1)
    X, Y = m.xy()
    m.col((np.abs(X) < 18.5) & (Y > -11.5) & (Y < 10.5), 18, 18.5, "atlas_green")     # a blotter
    m.col(K.ring_of_rect(m, -18.5, -11.5, 18.5, 10.5, 1), 18, 18.5, "gold2")
    m.box(-13, -9, 18.5, 13, 9, 19, "blue2")
    m.col((np.abs(X) < 12) & (np.abs(Y) < 8), 19, 19.5 + 1.2 * np.sqrt(np.clip(1 - ((np.abs(X) - 5) / 7.5) ** 2, 0, 1)), "ivory")
    m.col((np.abs(X) < 0.4) & (np.abs(Y) < 8), 19, 22, 0)
    m.col((np.abs(X) < 0.4) & (np.abs(Y) < 8), 19, 19.5, "fabric_oat2")
    rnd = random.Random(2)
    for y in np.arange(-6.5, 7.5, 1.5):
        for x0 in (-10.5, 2):
            if x0 > 0 and y < -2:                                            # not written yet
                continue
            w = rnd.uniform(4, 6)
            m.paint_top((X > x0) & (X < x0 + w) & (Y > y) & (Y < y + 0.5), "steel2", 0.5)
            m.paint_top((X > x0 + 7) & (X < x0 + 8.5) & (Y > y) & (Y < y + 0.5), "red2" if rnd.random() < 0.2 else "steel2", 0.5)
    m.bar((6, 5, 21.5), (12, 10, 24), 0.45, "gold")
    m.box(7, -7, 20.5, 8, 7.5, 21, "red2")                                   # the ribbon
    banker(m, -28, 3, 18)
    m.block(20, -7, 18, 38, 8, 22, "gunmetal", 1)                            # the adding machine
    m.block(20.5, 0, 22, 37.5, 8, 27, BODY2, 1)
    m.box(22, -0.5, 23.5, 36, 0, 26, "gunmetal2")
    for k in range(6):
        m.box(23 + k * 2.1, -1, 24, 24.4 + k * 2.1, -0.5, 25.5, "ivory2")
    for i in range(18):
        x, y, z = 22 + i % 6 * 2.6, -6 + i // 6 * 2, 22 + i // 6 * 0.5
        m.box(x, y, 22, x + 1.6, y + 1.2, z + 1, "ivory2" if i % 5 else "red2")
    m.bar((38.5, 2, 21), (38.5, -2, 28), 0.5, "bare_metal")
    m.dot(38.5, -2, 28.5, "red2", 1.1)
    m.cylinder((23, 5, 28), 1.8, 11, "x", "ivory2")
    m.col((X > 24) & (X < 33) & (Y > 5.5) & (Y < 6.5), 27, 33, "ivory")
    m.box(26, 5, 30, 31, 5.5, 30.5, "steel2")
    m.box(26, 5, 31.5, 30, 5.5, 32, "steel2")
    disc(m, 14.5, -9, 2.2, 18.5, 22.5, "ivory2")                             # tea
    disc(m, 14.5, -9, 1.6, 21, 22.5, 0)
    disc(m, 14.5, -9, 1.6, 21, 21.5, "bark2")
    pipe(m, [(16.7, -9, 21.7), (18, -9, 20.7), (16.7, -9, 19.5)], 0.4, "ivory2")
    books(m, -41, -36, 4, 18, 9, rnd, ["blue2", "red2", "corv_navy"], 0)
    return done(m)


TRADE = dict({"silo_" + k: (lambda k=k: silo(k)) for k in ORE}, heap=heap, belt=belt, spout=spout, wagon=wagon, ledgers=ledgers, scales=scales, counter=counter, board_2=lambda: board(2))


# ----------------------------------------------------------- The Gatehouse

def lens():
    """The harbour light, seen from the gallery round it: a lamp as tall as a
    house behind rings of cut glass, on a bath it turns in."""
    m = V.Model(86, 82, 90)
    q8 = 0.72                                                                # of the drawing's size
    X, Y, Z = m._grid()
    X2, Y2 = m.xy()
    d = np.hypot(X2, Y2 * 1.06) / q8
    a = np.arctan2(Y2 * 1.06, X2)
    m.col(d < 52, 0, 2, "gunmetal")
    m.col(ring(d, 44, 50), 2, 8, BODY)
    m.col(ring(d, 49, 50) & ticks(a, 24, 0.05), 2, 8, "steel2")
    m.col(ring(d, 49, 50.6), 4.5, 6.5, TRIM)
    m.col(ring(d, 43.6, 50.6), 8, 9, "steel2")
    m.col(ring(d, 44.2, 50), 8.5, 9, BODY)
    m.col(ring(d, 47.4, 49.6) & ticks(a, 48, 0.5), 8.5, 9, "hazard")
    m.col(d < 44, 2, 4, "hdeck3")
    m.col((d < 44) & ((np.mod(d, 3) < 0.7) | ticks(a, 48, 0.12)), 3.5, 4, "gunmetal")
    dr = np.hypot(X2, Y2)
    disc(m, 0, 0, 24.5, 2, 10, "gunmetal2")                                  # the bath
    m.col(ring(dr, 23.5, 25) & ticks(a, 20, 0.12), 2, 10, "steel2")
    disc(m, 0, 0, 25.5, 10, 11, "brass")
    m.col(ring(dr, 22.4, 24.6), 11, 11.5, "gold2")
    disc(m, 0, 0, 22.2, 10.5, 11.5, "steel")                                 # quicksilver
    m.col(ring(dr, 21.4, 22), 11, 11.5, "white2")
    disc(m, 0, 0, 21, 11, 17, BODY2)
    m.col(ring(dr, 20, 21.6) & ticks(a, 60, 0.5), 12, 13.5, "bare_metal")    # the teeth it is turned by
    m.col(ring(dr, 20, 21.5), 14.5, 15.5, TRIM)
    disc(m, 0, 0, 22, 17, 18, "brass")
    disc(m, 0, 0, 6, 18, 74, "lamp_amber")                                   # the lamp in the middle
    disc(m, 0, 0, 3.6, 18, 75, "lamp_white")
    zz = Z - 19                                                              # glass, ring over ring, fattest at its waist
    r3 = np.hypot(X, Y)
    belly = 18 + 9 * np.sin(math.pi * np.clip(Z - 17, 0, 58) / 58.0)
    k = np.mod(zz, 5)
    lip = belly + 1.6 - np.where(k < 3.5, k * 0.75, 2.6)                      # each ring slopes back like a prism
    up = (Z > 19) & (Z < 73.5)
    wall = up & (r3 < lip) & (r3 > lip - 2.6)
    m.fill(wall, "glass")
    m.fill(wall & (k < 1), "lamp_white")
    m.fill(wall & (k >= 1) & (k < 2.5), "lamp_amber")
    m.fill(wall & (k >= 2.5) & (k < 3.5), "window_dim")
    ths = np.arctan2(Y, X)
    ribs = up & (r3 < belly + 2) & (r3 > belly - 2) & (np.mod(ths * 12 / TAU + 0.25, 1) < 0.07)
    m.fill(ribs, "brass")
    bull = up & (np.hypot((np.mod(ths * 6 / TAU, 1) - 0.5) * TAU / 6 * 26, Z - 46) < 5.5) & (r3 < belly + 2.2) & (r3 > belly - 2)
    m.fill(bull, "lamp_white")                                               # the bull's eyes, one to a side
    m.fill(bull & (np.hypot((np.mod(ths * 6 / TAU, 1) - 0.5) * TAU / 6 * 26, Z - 46) > 4.4), "brass")
    for z in (18, 72.5):
        r = 19 + 9 * math.sin(math.pi * (z - 16) / 58.0)
        m.col(ring(dr, r - 3, r + 1.4), z, z + 1.5, "brass")
    disc(m, 0, 0, 15.8, 74, 77, "brass")
    disc(m, 0, 0, 16.4, 74, 75, "gold2")
    m.fill((r3 < 13 - (Z - 77) * 0.9) & (Z > 77) & (Z < 83), BODY2)
    m.fill((r3 < 13 - (Z - 77) * 0.9) & (r3 > 12 - (Z - 77) * 0.9) & (Z > 77) & (Z < 83) & (np.mod(ths * 12 / TAU, 1) < 0.1), "brass")
    m.fill((r3 < 13.4 - (Z - 77) * 0.9) & (Z > 78.5) & (Z < 80), TRIM)
    disc(m, 0, 0, 4.3, 82, 86, "steel2")
    m.col(ring(dr, 3.6, 4.6) & ticks(a, 10, 0.5), 83, 85, "dark")
    m.ellipsoid((0, 0, 86), (4.6, 4.6, 2), "brass")
    m.dot(0, 0, 88, "gold", 0.9)
    for i in range(24):                                                      # the rail round it
        q = i * TAU / 24
        x, y = 34 * math.cos(q), 34 * math.sin(q) / 1.06
        m.bar((x, y, 8), (x, y, 17.5), 0.5, "bare_metal")
        m.dot(x, y, 9, "steel2", 0.9)
    m.col(ring(d, 46.6, 47.8), 17, 18, "brass")
    m.col(ring(d, 46.9, 47.5), 13, 13.5, "steel2")
    m.block(17, -27, 4, 28, -18, 14, "gunmetal", 1)                          # what turns it
    louvre(m, 18.5, 26.5, 6, 11, -27)
    m.cylinder((22.5, -22, 14), 4.5, 1, "z", MOVES)
    m.cylinder((22.5, -22, 15), 3, 2, "z", "bare_metal")
    m.bar((20, -20, 13), (14.5, -14.5, 13), 1.2, "bare_metal")
    return done(m, False)


def ear():
    """The listening table: the lanes for six jumps round in light, a mast up
    the middle that every dish on the roof runs down to, headphones on hooks."""
    m = V.Model(124, 116, 96)
    X, Y = m.xy()
    d, a = np.hypot(X, Y * 1.06), np.arctan2(Y * 1.06, X)
    at = lambda q, r: (r * math.cos(q), r * math.sin(q) / 1.06)
    m.col(d < 50, 0, 1.5, "gunmetal")
    m.col(ring(d, 48, 49) & ticks(a, 60, 0.5), 1, 2, "steel2")
    m.col(d < 45, 1.5, 15, BODY2)
    m.col(ring(d, 44.4, 45.4) & ticks(a, 24, 0.9, 0.05), 3, 14, BODY)        # panels round it
    m.col(ring(d, 44, 45.8), 6.5, 8.5, TRIM)
    m.col(ring(d, 44, 45.4) & ticks(a, 24, 0.35, 0.33), 10, 13, "gunmetal2")
    m.col(ring(d, 38, 49), 15, 17, "steel2")
    m.col(ring(d, 38.8, 48.4), 17, 17.5, BODY)
    m.col(ring(d, 38.8, 48.4) & ticks(a, 12, 0.012), 17, 17.5, "steel2")
    m.col(ring(d, 47.2, 47.8), 17, 17.5, TRIM)
    m.col(d <= 38, 14, 16, "corv_navy")
    m.col((d <= 38) & (ticks(a, 24, 0.05) | (np.abs(np.mod(d + 1, 7) - 1) < 0.3)), 15.5, 16, "corv_navy2")
    for r in (20, 27, 34):
        m.col(np.abs(d - r) < 0.35, 15.5, 16, "blue2")
    m.col(ring(d, 36.6, 37.6) & ticks(a, 72, 0.3), 15.5, 16, "blue")         # bearings
    rnd = random.Random(8)
    for _ in range(110):
        x, y = at(rnd.uniform(0, TAU), rnd.uniform(15, 36))
        m.box(x, y, 15.5, x + 0.5, y + 0.5, 16, rnd.choice(["blue", "steel", "white2"]))
    rnd, pts = random.Random(8), []
    for i in range(15):                                                      # stations, and the lanes between
        q, r = i * TAU / 15 + rnd.uniform(-0.15, 0.15), rnd.uniform(18, 35)
        pts.append(at(q, r))
    for i, (x, y) in enumerate(pts):
        x1, y1 = pts[(i + 1) % 15]
        m.bar((x, y, 16), (x1, y1, 16), 0.45, "neon_cyan" if i % 3 else "lamp_green_dim")
        if i % 4 == 1:
            x1, y1 = pts[(i + 3) % 15]
            m.bar((x, y, 16), (x1, y1, 16), 0.3, "blue")
    for i, (x, y) in enumerate(pts):
        disc(m, x, y, 2, 15.5, 16.5, "gunmetal2")
        m.bar((x, y, 16), (x, y, 18 + i % 4), 0.4, "bare_metal")
        m.dot(x, y, 18.5 + i % 4, "lamp_amber" if i in (4, 11) else "lamp_white", 1.1)
    dr, th = np.hypot(X, Y), np.arctan2(Y, X)
    disc(m, 0, 0, 13, 2, 21, "steel2")                                       # the mast
    m.col(ring(dr, 12, 13.5) & ticks(th, 16, 0.3), 15, 18, "gunmetal")
    m.col(ring(dr, 12, 13.6), 18.5, 20.5, "hazard")
    m.col(ring(dr, 12, 13.6) & ticks(th, 14, 0.5), 18.5, 20.5, "hazard_k")
    disc(m, 0, 0, 12, 21, 22, "gunmetal")
    disc(m, 0, 0, 6.8, 22, 86, BODY2)
    m.col(ring(dr, 6, 7) & ticks(th, 8, 0.08), 22, 86, "steel2")
    for i, z in enumerate(range(28, 84, 12)):
        disc(m, 0, 0, 7.8, z, z + 2, TRIM if i % 2 else "copper")
        disc(m, 0, 0, 8.4, z + 0.5, z + 1.5, "gunmetal")
    for i in range(10):
        q = i * TAU / 10 + 0.3
        c, s = math.cos(q), math.sin(q)
        pipe(m, [(11 * c, 11 * s, 21), (9.4 * c, 9.4 * s, 30), (9.4 * c, 9.4 * s, 62), (5 * c, 5 * s, 88)], 0.55 + 0.25 * (i % 2), ["copper", "red2", "blue2", "dark", MOVES][i % 5])
    for z in (40, 56, 70):
        m.col(ring(dr, 8.4, 10.6) & ticks(th, 10, 0.3, 0.6), z, z + 1.5, "gunmetal")
    disc(m, 0, 0, 10, 85, 87, "gunmetal")
    disc(m, 0, 0, 10, 87, 90, "steel2")
    m.col(ring(dr, 9, 10.4) & ticks(th, 12, 0.4), 87, 89.5, "copper")
    disc(m, 0, 0, 7, 90, 91, "gunmetal")
    disc(m, 0, 0, 2.8, 91, 94, "lamp_red")
    for i in range(6):                                                       # where they sit and listen
        x, y = at(i * TAU / 6 + 0.52, 43)
        m.block(x - 5.5, y - 4, 17, x + 5.5, y + 4, 21, "gunmetal", 1)
        m.box(x - 4.5, y - 4.5, 18, x + 4.5, y - 4, 20, "gunmetal2")
        for k in range(4):
            m.dot(x - 3.3 + k * 2.2, y - 4.5, 19, ["bare_metal", "lamp_green", "bare_metal", "red2"][k], 0.6)
        m.box(x - 4.5, y - 3, 21, x + 4.5, y + 2, 21.5, "gunmetal2")
        m.box(x - 4, y - 2.5, 21, x + 4, y + 1.5, 21.5, "corv_navy")
        wave = np.abs(Y - (y - 0.5) - 1.3 * np.sin((X - x) * (1.6 + i * 0.3)) * np.clip(1 - np.abs(X - x) / 4, 0, 1)) < 0.4
        m.col(wave & (np.abs(X - x) < 4), 21, 21.5, "lamp_amber" if i % 2 else "neon_cyan")
        for o in (-1.6, 1.6):                                                # headphones
            m.cylinder((x + 8, y + o, 17.5), 1.6, 2, "z", "dark")
            disc(m, x + 8, y + o, 0.8, 19, 20, "red2")
        pipe(m, [(x + 8, y - 1.6, 19), (x + 10, y, 19.5), (x + 8, y + 1.6, 19)], 0.4, "bare_metal")
        pipe(m, [(x + 6.5, y - 1.6, 18), (x + 6, y - 3, 18), (x + 5, y - 2, 18)], 0.35, "dark")
    return done(m, False)


def surgery():
    """The table under the big lamp, and the four steel arms Dr. Sloane doesn't trust."""
    m = V.Model(108, 64, 84)
    X, Y = m.xy()
    m.box(-46, -24, 0, 46, 24, 1, BODY)
    m.box(-46, -24, 0.5, 46, 24, 1, BODY)
    m.col((np.abs(X) < 46) & (np.abs(Y) < 24) & ((np.mod(X + 2, 4) < 0.5) | (np.mod(Y, 4) < 0.5)), 0.5, 1, BODY2)      # tiles
    m.col(K.ring_of_rect(m, -46, -24, 46, 24, 2), 0.5, 1.5, "teal2")
    m.col(ring(np.hypot(X - 20, Y + 17), 0, 2), 0.5, 1, "gunmetal")                                                    # the drain
    m.block(-14, -9, 1, 14, 9, 3.5, "gunmetal", 1)                           # the table
    m.block(-9, -6, 3.5, 9, 6, 12, "steel2", 1.5)
    m.box(-7, -6.5, 5, 7, -6, 11, "gunmetal")
    for z in (6, 8, 10):
        m.box(-6, -7, z, 6, -6.5, z + 0.5, "bare_metal")
    m.box(-28, -11, 12.5, 28, 11, 14, "gunmetal")
    m.box(-28.5, -11.5, 14, 28.5, 11.5, 15.5, "bare_metal")
    for x0, x1 in ((-27, -15), (-14.5, 7), (7.5, 27)):                        # the mattress, in three
        m.block(x0, -10, 15.5, x1, 10, 18.5, "teal2", 1)
    m.block(-26, -7, 18.5, -17, 7, 20.5, "ivory2", 1.5)
    m.block(-9, -10.7, 15.5, 24, 10.7, 19.5, BODY, 1)                        # the sheet, folded once
    m.box(12, -11, 15.5, 16, 11, 20, "teal")
    for x in (-4, 2, 8, 20):
        m.bar((x, -10.5, 19.4), (x + 1.5, 10, 19.4), 0.35, BODY2)
    for s in (-1, 1):
        m.bar((-10, s * 13, 17), (10, s * 13, 17), 0.6, "bare_metal")
        for x in (-9, 9):
            m.bar((x, s * 11, 15), (x, s * 13, 17), 0.5, "bare_metal")
    for sx in (-1, 1):                                                       # the arms, folded back
        for y in (-1, 1):
            bx, by = sx * 38, y * 14
            round_can(m, bx, by, 5.5, 1, 7, "gunmetal", "gunmetal2")
            for k in range(6):
                m.dot(bx + 4.4 * math.cos(k * TAU / 6), by + 4.4 * math.sin(k * TAU / 6), 7, "bare_metal", 0.6)
            disc(m, bx, by, 3.6, 7, 26, BODY)
            disc(m, bx, by, 4, 10, 11, "steel2")
            disc(m, bx, by, 4, 20, 23, TRIM)
            m.dot(bx, by, 27, "gunmetal", 3)
            pts = [(bx, by, 27), (sx * 34, y * 12, 42), (sx * 22, y * 9, 39), (sx * 18, y * 8, 29)]
            for (p, q, w) in ((pts[0], pts[1], 2), (pts[1], pts[2], 1.7), (pts[2], pts[3], 1.2)):
                m.bar(p, q, w, BODY)
            pipe(m, [(p[0], p[1] - 2, p[2] + 1.5) for p in pts[:3]], 0.45, "dark")
            for p, w in ((pts[1], 2.8), (pts[2], 2.2)):
                m.cylinder((p[0], p[1] - 3, p[2]), w, 6, "y", MOVES)
                m.cylinder((p[0], p[1] - 3.5, p[2]), w - 1, 7, "y", "gunmetal")
            m.dot(*pts[3], "gunmetal", 1.7)
            x, yy = pts[3][:2]
            if sx < 0:
                m.bar((x, yy, 29), (x + 1, yy, 23), 0.45, "bare_metal")
                m.dot(x, yy, 27.5, "lamp_red" if y > 0 else "neon_cyan", 0.7)
            else:
                for o in (-0.9, 0.9):
                    m.bar((x, yy, 28), (x + o, yy, 23.5), 0.4, "bare_metal")
    m.cylinder((0, 21.5, 0), 3.5, 3, "z", "gunmetal")
    pipe(m, [(0, 21.5, 0), (0, 21.5, 66), (0, 15, 74), (0, 3, 77)], 1.8, "steel2", "gunmetal")       # the lamp over it
    X3, Y3, Z3 = m._grid()
    m.fill(((X3 / 17) ** 2 + (Y3 / 17) ** 2 + ((Z3 - 69) / 6.5) ** 2 < 1) & (Z3 > 69), BODY2)
    disc(m, 0, 0, 17.4, 68, 70, "steel2")
    disc(m, 0, 0, 17.8, 68.5, 69.5, TRIM)
    m.fill((np.hypot(X3, Y3) > 4) & (np.hypot(X3, Y3) < 15) & (np.mod(np.arctan2(Y3, X3) * 6 / TAU, 1) < 0.06) & (Z3 > 70) & (Z3 < 76), "steel2", only_solid=True)
    disc(m, 0, 0, 4.5, 74.5, 76.5, "gunmetal")
    disc(m, 0, 0, 16, 67, 68, "gunmetal2")
    for i in range(7):
        q = i * TAU / 6
        r = 0 if i == 6 else 11
        disc(m, r * math.cos(q), r * math.sin(q), 4.2, 66.5, 67.5, "steel2")
        disc(m, r * math.cos(q), r * math.sin(q), 3.4, 66, 67.5, "lamp_white")
    for x in (-19, 19):                                                      # its handles
        pipe(m, [(x * 0.9, -2, 69), (x * 1.1, -2, 68), (x * 1.1, 2, 68), (x * 0.9, 2, 69)], 0.6, "gunmetal")
    return done(m)


def sickbed(blanket="blue2", full=False):
    """A ward bed: rails, a chart, a lamp and a screen that counts for you."""
    m = V.Model(48, 74, 50)
    X, Y = m.xy()
    dark_ = {"blue2": "corv_navy", "teal2": "atlas_green2"}[blanket]
    for x in (-13.5, 13.5):
        for y in (-26, 24):
            m.cylinder((x - 0.5, y, 1.7), 1.7, 1, "x", "dark")
            m.dot(x, y, 1.7, "bare_metal", 0.7)
            m.bar((x, y, 3), (x, y, 9), 0.9, "steel2")
    m.box(-15, -29, 8, 15, 27, 9.5, "gunmetal")
    m.box(-16, -30, 9.5, 16, 28, 11, "steel2")
    m.block(-15, -29, 11, 15, 27, 15, BODY, 1.5)
    m.block(-11.5, 14, 15, 11.5, 25, 18.5, "ivory2", 2)                      # the pillow, slept in
    m.ellipsoid((0, 19.5, 19), (7.5, 3.6, 1.4), 0)
    n = F.noise3((m.sx, m.sy, 2), 26, 5 if full else 9)[:, :, 0]
    fold = np.abs(np.sin(X * 0.3 + Y * 0.12 + 4 * n))
    lie = 1.9 * np.exp(-((X + 1) / 7) ** 2) * (np.clip((Y + 28) / 8, 0, 1) if full else 0)      # somebody under it
    m.col((np.abs(X) < 16) & (Y > -30) & (Y < 6), 12, 16 + 0.9 * (fold > 0.35) + lie, blanket)
    m.col((np.abs(X) < 15.5) & (Y > -29.5) & (Y < 5) & (fold < 0.09), 15, 16.2 + lie, dark_)
    m.col((np.abs(X) < 16) & (Y > 5) & (Y < 9.5), 12, 17.5 + lie, "ivory2")                      # the sheet, turned down
    m.col((np.abs(X) < 16) & (Y > 5) & (Y < 5.7), 12, 17.5 + lie, BODY2)
    for y in (-22, -20):
        m.paint_top((np.abs(X) < 16) & (np.abs(Y - y) < 0.5), "ivory2", 0.5)
    m.block(-17, 28, 5, 17, 30, 26, "steel2", 0.5)                           # head and foot
    m.box(-15, 27.5, 18, 15, 28, 24, "blue2")
    m.box(-17.5, 27.5, 25.5, 17.5, 30.5, 26.5, "bare_metal")
    m.block(-17, -32, 6, 17, -30, 18, "steel2", 0.5)
    m.box(-17.5, -32.5, 17.5, 17.5, -29.5, 18.5, "bare_metal")
    m.box(-15, -32.5, 8, 15, -32, 16, BODY2)
    m.box(-6, -33, 8.5, 5, -32.5, 17, "wood_warm2")                          # the chart
    m.box(-5.5, -33.5, 9, 4.5, -33, 16, "ivory")
    m.box(-2, -33.5, 16, 1, -33, 17.5, "bare_metal")
    for k, w in enumerate((8, 6, 8, 5)):
        m.box(-4.5, -33.5, 14.5 - k * 1.5, -4.5 + w, -33, 15 - k * 1.5, "blue2" if k else "red2")
    for x in (-17, 17):                                                      # the rails
        for y in range(-24, 20, 6):
            m.bar((x, y, 11), (x, y, 21), 0.35, "bare_metal")
        m.bar((x, -24, 21.5), (x, 18, 21.5), 0.6, "bare_metal")
        m.bar((x, -24, 16.5), (x, 18, 16.5), 0.35, "steel2")
    m.bar((11, 30, 0), (11, 30, 46), 0.9, "steel2")                          # the screen
    m.cylinder((11, 30, 0), 3, 1.5, "z", "gunmetal")
    m.block(1.5, 25.5, 32, 20.5, 29.5, 46.5, "gunmetal", 1)
    m.box(2.5, 25, 33, 19.5, 25.5, 45.5, "gunmetal2")
    m.box(3, 24.5, 34.5, 19, 25, 45, "corv_navy")
    zs = [37, 37, 37.5, 36.5, 41.5, 34.8, 37.5, 37, 37, 37.8, 37]
    for i in range(10):
        m.bar((3.6 + i * 1.5, 24.5, zs[i]), (5.1 + i * 1.5, 24.5, zs[i + 1]), 0.4, "lamp_green")
    m.box(4, 24, 42.5, 8, 24.5, 44, "lamp_amber")
    m.box(10, 24, 42.5, 13, 24.5, 43, "neon_cyan")
    m.box(10, 24, 43.5, 15, 24.5, 44, "neon_cyan")
    for i in range(4):
        m.box(4 + i * 2.5, 24.5, 33.3, 5.5 + i * 2.5, 25, 34, ["lamp_green", "steel2", "steel2", "red2"][i])
    pipe(m, [(4, 26, 32), (0, 24, 26), (-3, 16, 19.5)], 0.35, "dark")
    if full:                                                                 # a drip
        m.bar((-13, 30, 0), (-13, 30, 44), 0.6, "bare_metal")
        m.bar((-16, 30, 44), (-10, 30, 44), 0.5, "bare_metal")
        m.block(-17.5, 28.5, 35, -14, 31, 43, "rock_ice", 1)
        pipe(m, [(-15.7, 29, 35), (-15, 26, 27), (-11, 12, 18.5)], 0.35, "rock_ice")
    return done(m)


def bottle(m, x, y, z, w, h, c, k):
    """A bottle, a jar or a box, standing at (x, y)."""
    r = w / 2
    if k == 2:
        m.box(x - r, y - 1.5, z, x + r, y + 1.5, z + h * 0.8, c)
        m.box(x - r, y - 2, z + h * 0.35, x + r, y - 1.5, z + h * 0.55, "ivory2")
        return
    disc(m, x, y, r, z, z + h * (0.65 if k else 0.8), c)
    m.box(x - r, y - r - 0.01, z + h * 0.2, x + r, y - r + 0.8, z + h * 0.45, "ivory2", only_solid=True)
    if k:
        disc(m, x, y, r * 0.45, z + h * 0.65, z + h * 0.9, c)
        disc(m, x, y, r * 0.6, z + h * 0.85, z + h, "gunmetal")
    else:
        disc(m, x, y, r + 0.1, z + h * 0.8, z + h, "gunmetal")


def medwall():
    """Two hundred small drawers, every one labelled in the same square hand."""
    m = V.Model(112, 20, 64)
    m.box(-52, 0, 0, 52, 9, 59, BODY2)
    m.box(-52, -0.5, 0, 52, 0, 4, "gunmetal")
    m.box(-52.5, -1.5, 59, 52.5, 9.5, 61, "steel2")
    m.box(-52, -1, 61, 52, 9, 62, BODY)
    m.box(-52.5, -2, 59.5, 52.5, -1.5, 60.5, TRIM)
    rnd = random.Random(3)
    for i in range(20):
        for k in range(6):
            x, z = -51.5 + i * 5.15, 4.5 + k * 4.1
            m.box(x, -0.5, z, x + 4.9, 0, z + 3.9, "steel2")
            m.box(x + 0.3, -1, z + 0.3, x + 4.6, 0, z + 3.6, BODY)
            m.box(x + 0.8, -1.5, z + 2, x + 4.1, -1, z + 3.2, rnd.choice(["ivory2", "ivory2", "ivory2", "teal", "opt_yellow2", "red2"]))
            m.box(x + 1.8, -1.5, z + 0.8, x + 3.1, -1, z + 1.4, "gunmetal")
    m.box(-52, -5.5, 29.5, 52, 2, 31, "bare_metal")
    m.box(-52, -6, 29.5, 52, -5.5, 30.5, "steel2")
    tones = ["teal2", "ivory2", "red2", "gold2", "blue2", "atlas_green", "rock_ice", "bark2"]
    for z in (33, 45.5):                                                     # glass-fronted shelves
        m.box(-50.5, -1, z - 1.5, 50.5, 6, z + 11, 0)
        m.box(-50.5, 5, z - 1.5, 50.5, 6, z + 11, "gunmetal2")
        m.box(-50.5, -1.5, z - 1.5, 50.5, 5, z, "steel2")
        x = -49
        while x < 47:
            w = rnd.choice([2.5, 3, 3.5, 4.5])
            c, k = rnd.choice(tones), rnd.randrange(3)
            for _ in range(rnd.choice([1, 2, 3])):
                if x + w < 49:
                    bottle(m, x + w / 2, 1.5, z, w, rnd.uniform(6, 9) if k else rnd.uniform(4.5, 7), c, k)
                x += w + 0.5
            x += 0.7
        for x in range(-51, 52, 17):
            m.box(x - 0.5, -2, z - 1.5, x + 0.5, 0, z + 11, BODY)
            if x < 50:
                m.dot(x + 15.5, -2, z + 5, "bare_metal", 0.6)
    m.box(-8, -3, 50, 8, -2, 62, "steel2")                                   # the green cross
    m.box(-7.5, -3.5, 50.5, 7.5, -3, 61.5, "ivory2")
    m.box(-1.7, -4, 52, 1.7, -3.5, 60, "atlas_green")
    m.box(-4, -4, 54.3, 4, -3.5, 57.7, "atlas_green")
    for x, c in ((-44, "steel2"), (-30, "teal2"), (36, "steel2")):           # left out on the counter
        m.block(x, -5, 31, x + 8, -2, 32, c, 0.5)
        m.bar((x + 1.5, -3.5, 32), (x + 6.5, -3.5, 32), 0.35, "white2")
    return done(m)


def surgeon():
    """Her desk: a sheet of steel, a microscope, an ash-grey pile of charts, tea gone cold."""
    m = V.Model(92, 38, 42)
    for x0 in (-42, 24):
        m.box(x0 + 0.5, -11.5, 0, x0 + 17.5, 12, 1.5, "gunmetal2")
        m.box(x0, -12, 1.5, x0 + 18, 12, 15, BODY2)
        for z, h in ((2, 6), (8.5, 6)):
            plate(m, x0 + 0.5, x0 + 17.5, z, z + h, -12, BODY, "steel2")
            m.box(x0 + 6, -13.5, z + h - 2.5, x0 + 12, -12.5, z + h - 1.5, "bare_metal")
            m.box(x0 + 7, -13, z + 1.5, x0 + 11, -12.5, z + 2.8, "ivory2")
    m.box(-24, -9, 4, 24, -8, 15, "teal2")
    m.box(-24, -9.5, 9, 24, -9, 9.5, "steel2")
    m.box(-44, -15, 15, 44, 15, 17, "steel2")
    m.box(-43.5, -14.5, 17, 43.5, 14.5, 18, "steel")
    m.box(-44, -15.5, 15.5, 44, -15, 16.5, TRIM)
    m.block(-38, -5, 18, -26, 7, 20, "gunmetal", 1)                          # the microscope
    m.bar((-32, 5.5, 20), (-32, 5.5, 29), 1.7, "ivory2")
    m.bar((-32, 5.5, 29), (-32, 0, 32), 1.7, "ivory2")
    m.box(-35.5, -4, 23, -28.5, 3, 24, "gunmetal2")
    m.box(-33, -3, 24, -31, 2, 24.5, "rock_ice")
    m.dot(-32, -0.5, 21, "lamp_white", 1.2)
    m.bar((-32, -1, 25), (-32, 0, 30), 1.2, "bare_metal")
    m.bar((-32, 0, 30), (-32, 3.5, 38), 1.5, "gunmetal")
    m.bar((-32, 3.2, 37), (-32, 3.8, 39), 1.9, "dark")
    for s in (-1, 1):
        m.cylinder((-32 + (1.7 if s > 0 else -3), 5.5, 24), 1.6, 1.3, "x", "bare_metal")
    rnd = random.Random(7)
    for i in range(10):                                                      # charts
        x, y = -19 + rnd.uniform(-0.8, 0.8), -6 + rnd.uniform(-0.8, 0.8)
        z = 18 + i * 0.7
        m.box(x, y, z, x + 14, y + 11, z + 0.8, ["fabric_oat2", "ivory2", "steel2", "ivory2"][i % 4])
        m.box(x + 13.5, y + 1 + i % 4 * 2, z, x + 14.5, y + 3 + i % 4 * 2, z + 0.8, ["red2", "teal", "blue2", "gold2"][i % 4])
    m.box(2, -9, 18, 17, 3, 18.5, "wood_warm2")                              # one she is writing
    m.box(3, -8.5, 18.5, 16, 2, 19, "ivory")
    for k, w in enumerate((9, 7, 10, 8, 4)):
        m.box(4, 0 - k * 1.5, 18.5, 4 + w, 0.5 - k * 1.5, 19, "blue2" if k else "gunmetal")
    m.bar((11, -6, 19.5), (17, -1, 21), 0.4, "blue")
    disc(m, 24, -7, 3.4, 18, 18.5, "ivory2")
    disc(m, 24, -7, 2.4, 18.5, 22.5, "ivory2")
    disc(m, 24, -7, 1.8, 21, 22.5, 0)
    disc(m, 24, -7, 1.8, 21, 21.5, "bark2")
    pipe(m, [(26.3, -7, 21.7), (27.8, -7, 20.5), (26.3, -7, 19.5)], 0.4, "ivory2")
    disc(m, 36, 7, 4, 18, 19.5, "gunmetal")                                  # the lamp
    pipe(m, [(36, 7, 19), (37, 8, 31), (29, 0, 38)], 0.7, "steel2", "gunmetal")
    m.cylinder((28, -0.5, 33.5), 5.2, 4.5, "z", "teal2", 2)
    m.cylinder((28, -0.5, 33), 4.2, 1, "z", "lamp_white")
    pipe(m, [(-22, -10, 18.5), (-16, -12, 18.5), (-9, -10, 18.5), (-4, -11.5, 18.5)], 0.45, "dark")          # what she listens with
    pipe(m, [(-22, -10, 18.5), (-25, -8, 18.5), (-25.5, -5, 18.5)], 0.35, "bare_metal")
    pipe(m, [(-22, -10, 18.5), (-24, -11.5, 18.5), (-26, -12, 18.5)], 0.35, "bare_metal")
    disc(m, -3.5, -11.5, 1.7, 18, 19.5, "bare_metal")
    m.block(8, 7, 18, 16, 12, 23, "steel2", 1)                               # instruments, standing in a jar of blue
    m.box(9, 8, 22, 15, 11, 23.5, "blue2")
    for x in (10, 11.5, 13, 14):
        m.bar((x, 9.5, 21), (x + (x - 12) * 0.4, 10, 28), 0.35, "bare_metal")
    return done(m)


def reels():
    """The radio wall: tape turning in four machines, everything said out there since the lamp was lit."""
    m = V.Model(88, 24, 66)
    m.box(-39, 0, 0, 39, 10, 61, BODY2)
    m.box(-41, -1.5, 60.5, 41, 10.5, 62, "steel2")
    m.box(-40.5, -1, 62, 40.5, 10, 63.5, BODY)
    m.box(-41, -2, 61, 41, -1.5, 62, TRIM)
    X, Y, Z = m._grid()
    for i in range(4):
        x = -38.6 + i * 19.2
        m.box(x, -0.5, 21, x + 18.6, 0, 60, "steel2")
        m.box(x + 0.5, -1, 21.5, x + 18.1, 0, 59.5, "gunmetal2")
        for px in (x + 1.5, x + 17):
            for pz in (22.5, 58.5):
                m.dot(px, -1, pz, "bare_metal", 0.4)
        for j, zc in enumerate((50, 35)):
            full = (0.85, 0.5)[(i + j) % 2]                                  # how much tape is on it
            c, th = np.hypot(X - (x + 8.5), Z - zc), np.arctan2(Z - zc, X - (x + 8.5)) + i * 0.7 + j
            f = (Y > -2.5) & (Y < -2)
            m.fill((c < 2.6 + 4 * full) & (Y > -2) & (Y < -1), "bark2")
            m.fill(f & (c < 6.9), "bare_metal")
            m.fill(f & (c < 5.9) & (c > 2.6) & (np.mod(th * 3 / TAU, 1) < 0.72), 0)      # three windows in the flange
            m.fill(f & (c < 6.9) & (c > 6.3), "steel")
            m.fill((Y > -3) & (Y < -2.5) & (c < 1.7), "gunmetal")
            m.fill((Y > -3) & (Y < -2.5) & (c < 0.7), "red2" if j else "ivory2")
        pipe(m, [(x + 14.6, -1.5, 50), (x + 16, -1.5, 46), (x + 16, -1.5, 39), (x + 14.6, -1.5, 35)], 0.35, "bark2")
        for z in (45.5, 39.5):
            m.cylinder((x + 16, -2.5, z), 1, 2, "y", "bare_metal")
        m.box(x + 14.5, -2.5, 41, x + 17.5, -1, 44, "steel2")                # the head it runs over
        m.box(x + 1.5, -1.5, 23, x + 17, -1, 27, "steel2")
        m.box(x + 2, -2, 24, x + 4, -1.5, 26, "lamp_green" if i != 2 else "lamp_amber")
        m.box(x + 5, -2, 23.5, x + 11, -1.5, 26.5, "ivory2")                 # a needle, twitching
        m.bar((x + 8, -2, 24), (x + 7 + i, -2, 26), 0.3, "red2")
        for k in range(3):
            m.box(x + 12 + k * 1.6, -2, 24, x + 13 + k * 1.6, -1.5, 26, "gunmetal")
    m.box(-41, -9, 17, 41, 2, 19, "steel2")                                  # the shelf, with what they listen on
    m.box(-40.5, -8.5, 19, 40.5, 0, 19.5, "wood_warm2")
    m.box(-41, -9.5, 17.5, 41, -9, 18.5, "bare_metal")
    m.box(-39, -0.5, 0, 39, 0, 17, "gunmetal")
    for i in range(8):
        x = -38 + i * 9.6
        plate(m, x, x + 8.6, 2, 16, -0.5, BODY, "steel2")
        m.box(x + 2.5, -1.5, 9, x + 6, -1, 11.5, "ivory2")
        m.box(x + 3, -2, 6.5, x + 5.5, -1, 7.5, "gunmetal")
    for x in (-26, 14):                                                      # headphones
        for o in (0, 8):
            m.cylinder((x + o, -5, 19.5), 2.8, 1.5, "z", "dark")
            disc(m, x + o, -5, 1.8, 21, 21.5, "gunmetal")
        pipe(m, [(x, -5, 21), (x + 1, -3.5, 24), (x + 4, -3, 25.5), (x + 7, -3.5, 24), (x + 8, -5, 21)], 0.6, "bare_metal")
        pipe(m, [(x, -6, 20), (x - 4, -8, 20), (x - 8, -6, 20), (x - 9, -1.5, 20)], 0.35, "dark")
    m.box(-6, -7.5, 19.5, 3, -1.5, 20, "ivory")                              # the log
    m.box(-5, -4, 19.5, 1, -3.5, 20.5, "blue2")
    m.box(-5, -5.5, 19.5, 2, -5, 20.5, "blue2")
    disc(m, 32, -5, 2, 19.5, 23, "red2")
    disc(m, 32, -5, 1.4, 22, 23, 0)
    disc(m, 32, -5, 1.4, 22, 22.5, "bark2")
    return done(m)


def stretcher():
    m = V.Model(66, 28, 26)
    for x in (-21, 21):
        for y in (-8, 8):
            m.cylinder((x, y - 0.5, 1.8), 1.8, 1, "y", "dark")
            m.dot(x, y, 1.8, "bare_metal", 0.7)
            m.bar((x, y, 2), (x, y, 4), 0.6, "steel2")
        m.bar((x, -8, 4), (x, 8, 4), 0.6, "steel2")
    for y in (-7, 7):
        m.bar((-21, y, 4), (20, y, 14), 0.8, "bare_metal")
        m.bar((21, y, 4), (-20, y, 14), 0.8, "bare_metal")
        m.dot(0, y - 0.8, 9, "gunmetal", 1)
    m.box(-28, -9.5, 14, 28, 9.5, 15.5, "steel2")
    m.block(-26, -9, 15.5, 26, 9, 18.5, MOVES2, 1.5)
    for x in (-13, 0, 12):
        m.box(x, -9, 18, x + 0.5, 9, 19, 0)
    m.block(15, -7, 18, 25, 7, 20, "ivory2", 1.5)
    m.box(-24, -8.5, 18, -15, 8.5, 20, "blue2")                              # a blanket, folded square
    m.box(-24, -8.5, 19, -15, 8.5, 19.5, "corv_navy")
    for x in (-10, 5):                                                       # straps
        m.box(x, -10, 15, x + 2, 10, 19, "dark")
        m.box(x - 0.5, -2, 18.5, x + 2.5, 1, 19.5, "bare_metal")
    for y in (-10, 10):
        m.bar((-31, y, 16), (31, y, 16), 0.8, "bare_metal")
        for x in (-31, 28):
            m.bar((x, y, 16), (x + 3, y, 16), 1.2, "red2")
    return done(m)


GATE = dict(lens=lens, ear=ear, surgery=surgery, sickbed=sickbed, sickbed_2=lambda: sickbed("teal2", True), medwall=medwall, surgeon=surgeon, reels=reels, stretcher=stretcher, board_3=lambda: board(3))


# The same machines on the day you find them, out for thirty years
# (stations/line_dead.gd): what burned is slag, what shone is dull glass.
OUT = {"liq_lava": "soot", "furnace": "rock1", "molten": "soot", "ember": "rock2", "red_dark": "rock1", "heat_blue": "steel2",
       "lamp_white": "glass", "lamp_amber": "steel2", "window_dim": "glass", "lamp_green": "dark", "lamp_green_dim": "steel2", "lamp_red": "dark"}


def cold(fn):
    def f():
        m = fn()
        g = m.g.copy()
        for a, b in OUT.items():
            m.g[g == M[a]] = M[b]
        return m
    return f


COLD = {f.__name__ + "_cold": cold(f) for f in (forge, press, rollers, lens)}
COLD["board_cold"] = cold(board)

PIECES = {f.__name__: f for f in (forge, crane_n, crane, rib, rollers, press, lathe, tools, board, desk, lockers, engine, slip, cradle)}
PIECES.update(TRADE)
PIECES.update(GATE)
PIECES.update(COLD)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in PIECES.items():
        if want and n not in want:
            continue
        F.export_cut(fn(), "vx_lw_" + n, 10)


if __name__ == "__main__":
    main()
