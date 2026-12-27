"""Galaxy at Large: raw rock and poured concrete, for caves, mines, pits and
bunkers (first made for the prison Gravelock): rough floors, rock faces for
walls, steel mine props, sodium lamps, ore carts, and cell block concrete with
a cell to stand in it. Gravelock's own ship pieces are in prison_ship.py.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/prison.py [names...]

Fine voxels (finer.py), written in world voxels: a floor tile is 16 x 16, x =
east, +y = NORTH, z = up; the camera sees top faces and SOUTH (-y) faces. The
walls match the station wall pieces the site builder places (vx_int_hull_ew
16 x 6, vx_int_hull_ns 6 x 16, vx_int_wall_low 16 x 4), so they swap in place.
Tiles of one kind stand in any order, so at its edges every variant is the
same rock: shared().

vx_pr_rock_floor(_v2.._v5)  cave floor: worn ledges, grit, cracks; one
                            variant with rubble
vx_pr_conc(_v2.._v4)        cell block concrete: big slabs; variants with a
                            yellow guide line, a drain, an inmate stencil
vx_pr_rock_wall(_v2.._v6)   rock face back wall; variants with a steel mine
                            prop, a sodium work lamp, a pipe run, a vein of
                            ore, a painted level number
vx_pr_rock_side             rock face side wall
vx_pr_rock_low              rubble lip (front wall)
vx_pr_cell                  a concrete cell: barred front, orange door frame,
                            number plate, bunk, steel toilet
vx_pr_ore_cart              ore cart heaped with rock on a stub of rail
vx_pr_floodlight            tripod work light (anchor "lights")
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import K, KL, V  # noqa: E402
from line_decks import heaped, stripes  # noqa: E402

M = V.M
WALL_H = 13         # as vx_int_hull_ew (ship_interior.WALL_H)


def loop(n, scale, seed, m=None):
    """Smooth noise 0..1 over n x m cells that runs on into itself at the edges."""
    m = m or n
    a, b = max(1, round(n / scale)), max(1, round(m / scale))
    g = np.random.RandomState(seed).rand(a, b)
    x, y = (np.arange(n) + 0.5) / n * a, (np.arange(m) + 0.5) / m * b
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[None, :]
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    at = lambda i, j: g[(x0 + i) % a][:, (y0 + j) % b]
    return (at(0, 0) * (1 - fx) + at(1, 0) * fx) * (1 - fy) + (at(0, 1) * (1 - fx) + at(1, 1) * fx) * fy


def shared(n, scale, seed, common, m=None, wall=False, rim=5):
    """Noise of a tile's own in the middle and the same as every other tile's
    at the edges (of a wall: at its two ends)."""
    m = m or n
    i = np.minimum(np.arange(n) + 0.5, n - np.arange(n) - 0.5)
    w = np.clip(i / rim, 0, 1)[:, None]
    if not wall:
        j = np.minimum(np.arange(m) + 0.5, m - np.arange(m) - 0.5)
        w = np.minimum(w, np.clip(j / rim, 0, 1)[None, :])
    w = w * w * (3 - 2 * w)
    return loop(n, scale, seed, m) * w + loop(n, scale, common, m) * (1 - w)


# ================================================================ floors


def build_rock_floor(feature=None, seed=1):
    def b():
        m = V.Model(16, 16, 5)
        X, Y = np.broadcast_arrays(*m.xy())
        n = shared(32, 11, seed, 900) * 0.7 + shared(32, 4.5, seed + 7, 901) * 0.3
        h = np.where(n < 0.36, 1.5, np.where(n < 0.66, 2.0, 2.5))            # ledges, worn round
        m.col(h > 0, 0, 1.5, "rock3")
        m.col(h > 1.6, 1.5, 2, "rock3")
        m.col(h > 2.1, 2, 2.5, "rock2")
        m.paint_top(n < 0.27, "ter_basalt", 0.5)
        t = shared(32, 7, seed + 20, 902)
        m.paint_top((h == 2) & (t > 0.6), "rock2", 0.5)
        m.paint_top((h == 2.5) & (t > 0.72), "rock1", 0.5)
        rnd = random.Random(seed)
        for _ in range(rnd.randint(1, 2)):                                   # a crack or two, and never to the edge
            x, y, q = rnd.uniform(-4, 4), rnd.uniform(-4, 4), rnd.uniform(0, math.tau)
            for k in range(rnd.randint(9, 16)):
                if max(abs(x), abs(y)) < 7.2:
                    m.col((np.abs(X - x) < 0.3) & (np.abs(Y - y) < 0.3), 1.5, 3, 0)
                    m.paint_top((np.abs(X - x) < 0.3) & (np.abs(Y - y) < 0.3), "soot", 0.5)
                q += rnd.uniform(-0.6, 0.6)
                x, y = x + 0.5 * math.cos(q), y + 0.5 * math.sin(q)
        for _ in range(rnd.randint(3, 6)):                                   # grit
            x, y, r = rnd.uniform(-7, 7), rnd.uniform(-7, 7), rnd.choice((0.35, 0.35, 0.6))
            m.dot(x, y, 2.6, rnd.choice(("rock4", "rock1")), r)
        if feature == "rubble":
            for _ in range(9):
                x, y, r = rnd.uniform(-5.5, 5.5), rnd.uniform(-5.5, 5.5), rnd.uniform(0.7, 1.7)
                stone(m, x, y, 2 + r * 0.4, r, rnd)
        m.soft = False
        return m
    b.__doc__ = "Cave floor (%s)." % (feature or "plain")
    return b


def stone(m, x, y, z, r, rnd, mats=("rock2", "rock4", "rock1")):
    """A broken stone: flat faces, the top one lighter."""
    X, Y, Z = m._grid()
    a = rnd.uniform(0, math.tau)
    u, v = (X - x) * math.cos(a) + (Y - y) * math.sin(a), -(X - x) * math.sin(a) + (Y - y) * math.cos(a)
    d = np.maximum(np.maximum(np.abs(u) / 1.15 + np.abs(v) * 0.3, np.abs(v) + np.abs(u) * 0.25), (Z - z) * 1.2 + u * 0.25 + (v * v) * 0.02)
    on = (d < r) & (Z > 0.5)
    i = rnd.randrange(2)
    m.fill(on, mats[i])
    m.fill(on & ((Z - z) * 1.2 + u * 0.25 > r - 0.75), mats[i + 1])


def build_conc(feature=None, seed=1):
    def b():
        m = V.Model(16, 16, 4)
        X, Y = np.broadcast_arrays(*m.xy())
        m.box(-8, -8, 0, 8, 8, 2, "ter_conc2")
        n = shared(32, 9, seed, 910)
        m.paint_top(n > 0.66, "ter_rego2", 0.5)                              # damp, and where it was walked on
        m.col((X < -7.5) | (Y < -7.5), 1.5, 2, "hdeck2")                     # the joint round a slab
        m.paint_top((np.abs(X + 7.25) < 0.3) & (Y > -7.5) | (np.abs(Y - 7.75) < 0.3) & (X > -7.5), "ter_conc", 0.5)
        for x in (-4, 4):
            for y in (-4, 4):
                m.paint_top(np.hypot(X - x, Y - y) < 0.6, "hdeck3", 0.5)     # where the shutters were tied
        rnd = random.Random(seed)
        x, y, q = rnd.uniform(-5, 5), rnd.uniform(-5, 5), rnd.uniform(0, math.tau)
        for _ in range(12):
            m.paint_top((np.abs(X - x) < 0.3) & (np.abs(Y - y) < 0.3) & (np.maximum(np.abs(X), np.abs(Y)) < 7), "hdeck3", 0.5)
            q += rnd.uniform(-0.7, 0.7)
            x, y = x + 0.5 * math.cos(q), y + 0.5 * math.sin(q)
        worn = shared(32, 3, seed + 3, 911) < 0.78
        if feature == "line":
            m.paint_top((np.abs(Y + 1) < 1.1) & worn, "ter_paint", 0.5)
            m.paint_top((np.abs(np.abs(Y + 1) - 1.4) < 0.3), "hdeck3", 0.5)
        elif feature == "drain":
            on = np.maximum(np.abs(X), np.abs(Y)) < 3
            m.col(np.maximum(np.abs(X), np.abs(Y)) < 3.5, 1.5, 2, "steel2")
            m.col(on, 0.5, 2, 0)
            m.col(on & (np.mod(X, 1.5) < 0.5), 0.5, 1.5, "gunmetal")
            m.col(on & (np.abs(Y) < 0.3), 0.5, 1.5, "gunmetal")
            m.paint_top((np.abs(X - 1) < 2.2 + n) & (Y < -3.5) & (Y > -7.5 + 4 * n), "ter_rego2", 0.5)
        elif feature == "stencil":                                           # B 4, sprayed through a plate
            m.paint_top(K.ring_of_rect(m, -6, -4, 6, 4, 0.5) & worn, "orange", 0.5)
            for x0, y0, x1, y1 in ((-4, -2.5, -3, 2.5), (-3, 1.5, -1, 2.5), (-3, -0.5, -1, 0.5), (-3, -2.5, -1, -1.5), (-1, 0.5, 0, 1.5), (-1, -1.5, 0, -0.5),
                                   (1.5, 0, 2.5, 2.5), (1.5, -0.5, 4.5, 0.5), (3.5, -2.5, 4.5, 2.5)):
                m.paint_top(K.rect_mask(m, x0, y0, x1, y1) & worn, "stencil", 0.5)
        m.soft = False
        return m
    b.__doc__ = "Cell block concrete (%s)." % (feature or "plain")
    return b


# ================================================================ walls


def strata(m, Z, n):
    """Beds of rock, a thin dark parting between them."""
    u = Z / 3.2 + n * 2.4
    k = np.floor(u).astype(int) % 4
    on = m.g != 0
    for i, mat in enumerate(("rock3", "rock2", "ter_basalt", "rock2")):
        m.fill(on & (k == i), mat)
    m.fill(on & (np.mod(u, 1) < 0.13), "grime")


def rock_face(seed, L=16, D=6, H=WALL_H):
    """L x D x H of rock, its room face (south) in ledges and hollows."""
    m = V.Model(L, D, H + 1)
    nx, ny, nz = m.g.shape
    _X, Y, Z = np.broadcast_arrays(*m._grid())
    big = shared(nx, 10, seed, 920, nz, wall=True)
    small = shared(nx, 4, seed + 1, 921, nz, wall=True)
    face = -D / 2 + np.round((big * 1.7 + small * 0.7) * 2) / 2               # in half steps: flat faces, hard edges
    face = np.where(np.arange(nz)[None, :] < 3, np.minimum(face, -D / 2 + 0.5), face)
    top = H - 1.5 + np.round(shared(nx, 7, seed + 2, 922, ny, wall=True) * 4) / 2
    m.fill((Y > face[:, None, :]) & (Z < top[:, :, None]), "rock3")
    beds = np.minimum(shared(nx, 14, seed + 3, 923, nz, wall=True), 1)
    strata(m, Z, beds[:, None, :])
    h = m.heights()
    lit = shared(nx, 5, seed + 4, 924, ny, wall=True)
    m.paint_top(h > 0, "rock2", 0.5)                                         # dust along the top
    m.paint_top((h > 0) & (lit > 0.55), "rock4", 0.5)
    m.soft = False
    return m


def on_face(m, x, z, mat, r=0.5, proud=0.0):
    """Paint the rock itself where the face is at (x, z), or lay a bead on it."""
    i, k = int((x + m.sx / 4) * 2), int(z * 2)
    if not (0 <= i < m.sx and 0 <= k < m.sz):
        return
    c = np.nonzero(m.g[i, :, k])[0]
    if len(c):
        m.dot(x, c[0] / 2 - m.sy / 4 - proud, z, mat, r)


def build_rock_wall(feature=None, seed=1):
    def b():
        m = rock_face(seed)
        L = KL.Lights()
        rnd = random.Random(seed)
        if feature == "prop":                                                # a steel mine prop: two posts, a cap beam, wedges
            for x in (-7, 5):
                m.box(x, -3, 0, x + 2, -1, 11, "gunmetal")
                m.box(x + 0.5, -3, 0, x + 1.5, -2.5, 11, "steel2")
                m.box(x - 0.5, -3, 0, x + 2.5, -1, 0.5, "steel2")
                stripes(m, x, x + 2, 0.5, 3, -2.5, 0.5, 2)
                m.box(x - 0.5, -3, 10.5, x + 2.5, -1, 11, "steel2")
            m.box(-8, -3, 11, 8, 0.5, 13, "gunmetal")
            m.box(-8, -3, 11.5, 8, -2.5, 12.5, "gunmetal2")
            m.box(-8, -3, 12.5, 8, -2.5, 13, "steel2")
            for x in (-6, 0, 6):
                m.dot(x, -2.8, 12, "bare_metal", 0.5)
            for x in (-4, 3):
                m.box(x, -1.5, 13, x + 1.5, 1, 13.5, "wood_warm2")
        elif feature == "lamp":                                              # a sodium lamp in its cage, the cable down the rock
            m.box(-2, -3, 10, 2, 0, 11, "gunmetal")
            m.box(-2, -3, 10.5, 2, -2.5, 11, "steel2")
            m.box(-1.5, -2.5, 6.5, 1.5, -1, 10, "lamp_amber")
            for x in (-2, -0.25, 1.5):
                m.box(x, -3, 6, x + 0.5, -2.5, 10, "gunmetal")
            m.box(-2, -3, 6, 2, -1, 6.5, "gunmetal")
            L.add(m, 0, -2, 8, "lamp_amber")
            x = 1.5
            for z in np.arange(9.5, 0, -0.25):
                x += 0.12 * math.sin(z * 1.3) + 0.03
                on_face(m, x, z, "dark", 0.4, 0.2)
        elif feature == "pipe":
            m.bar((-8.5, -2.2, 5), (8.5, -2.2, 5), 0.9, "pipe")
            m.bar((-8.5, -2.4, 3), (8.5, -2.4, 3), 0.55, "copper")
            for x in (-5, 3):
                m.box(x, -3, 2, x + 1, -1, 6.5, "gunmetal")
                m.dot(x + 0.5, -3, 4, "bare_metal", 0.5)
            m.bar((-1.5, -2.2, 5), (0.5, -2.2, 5), 1.3, "steel2")            # a joint, and it weeps
            for z in np.arange(4, 0, -0.5):
                on_face(m, 0, z, "rust_streak", 0.4)
        elif feature == "ore":                                               # a vein, bright where it was cut
            for x in np.arange(-6.5, 6.6, 0.35):
                z = 6.5 + 2.6 * math.sin(x * 0.55 + seed) + rnd.uniform(-0.4, 0.4)
                w = 1.0 - (x / 7.5) ** 2
                on_face(m, x, z, "copper", 0.4 + 0.5 * w)
                if rnd.random() < 0.4:
                    on_face(m, x, z + rnd.uniform(-0.6, 0.6), "brass", 0.5, 0.3)
            for _ in range(4):
                x = rnd.uniform(-5, 5)
                on_face(m, x, 6.5 + 2.6 * math.sin(x * 0.55 + seed), "gold", 0.55, 0.5)
        elif feature == "level":                                             # the level, sprayed on: L 3
            m2 = [(-3.5, 5, -2.5, 10), (-3.5, 5, -0.5, 6), (0.5, 9, 3.5, 10), (0.5, 7, 3.5, 8), (0.5, 5, 3.5, 6), (3, 5, 4, 10)]
            for x0, z0, x1, z1 in m2:
                for x in np.arange(x0 + 0.25, x1, 0.5):
                    for z in np.arange(z0 + 0.25, z1, 0.5):
                        i, k = int((x + 8) * 2), int(z * 2)
                        c = np.nonzero(m.g[i, :, k])[0]
                        if len(c) and rnd.random() < 0.93:
                            m.g[i, c[0], k] = M["stencil"]
        L.finish(m, beacon=False)
        return m
    b.__doc__ = "Rock face back wall (%s)." % (feature or "plain")
    return b


def build_rock_side():
    """The same rock end on. It runs north, so it is worn on both its long sides."""
    a = rock_face(77)
    m = V.Model(6, 16, WALL_H + 1)
    m.g = np.ascontiguousarray(a.g.transpose(1, 0, 2))
    m.soft = False
    return m


def build_rock_low():
    """Rubble lip along the south edge (the cutaway front wall)."""
    m = V.Model(16, 4, 8)
    nx, ny, _nz = m.g.shape
    X, Y = np.broadcast_arrays(*m.xy())
    n = shared(nx, 8, 91, 930, ny, wall=True) * 0.6 + shared(nx, 3.5, 92, 931, ny, wall=True) * 0.4
    top = np.round((2.2 + n * 3.6 + 0.35 * Y) * 2) / 2
    m.col(top > 0, 0, top, "rock3")
    rnd = random.Random(91)
    for x, r in ((-5.6, 1.5), (-2.6, 1.1), (0.8, 1.8), (4.4, 1.3), (6.2, 0.9)):
        stone(m, x, rnd.uniform(-0.8, 0.4), 3.4 + rnd.uniform(-0.4, 0.8), r, rnd)
    Z = m._grid()[2]
    m.fill((m.g == M["rock3"]) & (np.mod(Z / 2.2 + n[:, :, None] * 1.5, 1) < 0.18), "ter_basalt")
    m.paint_top((m.heights() > 0) & (n > 0.5), "rock2", 0.5)
    m.soft = False
    return m


# ================================================================ props


def build_cell():
    """A concrete cell, 2 tiles wide: thick side walls, a barred front with
    an orange door frame and number plate, bunk and steel toilet inside.
    The roof is off so the camera sees in."""
    m = V.Model(30, 23, 20)
    X, Y = np.broadcast_arrays(*m.xy())
    L = KL.Lights()
    m.box(-15, -11, 0, 15, 11, 1, "hdeck2")
    m.col((np.abs(X) < 13) & (np.abs(Y) < 11) & ((np.mod(X + 0.25, 6.5) < 0.5) | (np.mod(Y + 0.25, 5.5) < 0.5)), 0.5, 1, "floor3")
    for x0, y0, x1, y1 in ((-15, 8, 15, 11), (-15, -11, -13, 11), (13, -11, 15, 11)):
        m.box(x0, y0, 0, x1, y1, 19, "ter_conc2")
        m.box(x0, y0, 19, x1, y1, 20, "steel2")
    m.box(-13, 7.5, 1, 13, 8, 5, "hdeck")                                    # washable paint, to the height of a hand
    m.box(-13, 7.5, 5, 13, 8, 5.5, "orange2")
    for x in (-7, 0, 7):
        m.box(x, 7.5, 5.5, x + 0.5, 8, 19, "hdeck")
    for i in range(23):                                                      # days, in fives
        x = 1 + (i % 12) * 0.9 + (i % 12) // 5 * 0.6
        m.box(x, 7.5, 12 - i // 12 * 2.5, x + 0.5, 8, 13.8 - i // 12 * 2.5, "ivory2" if i % 5 != 4 else "ter_conc")
    m.box(-4, 7, 12, -1, 8, 17, "gunmetal")                                  # the slit
    m.box(-3.5, 6.5, 12.5, -1.5, 7.5, 16.5, "glass")
    m.box(-2.75, 6.5, 12.5, -2.25, 7, 16.5, "steel2")
    # front: a sill, bars, a header with the number plate
    m.box(-13, -11, 0, 13, -9.5, 1.5, "gunmetal")
    for x in np.arange(-12, 13, 1.7):
        if not 2.5 < x < 10.5:
            m.bar((x, -10.3, 1), (x, -10.3, 16.5), 0.45, "bare_metal")
    for z in (6, 11):
        m.box(-13, -10.5, z, 3, -10, z + 0.5, "steel2")
    m.box(-15, -11, 16, 15, -9, 19, "ter_conc2")
    m.box(-15, -11, 19, 15, -9, 20, "steel2")
    m.box(-14.5, -11.5, 17, 14.5, -11, 18, "orange")
    m.box(-4, -11.5, 16.3, 4, -11, 18.8, "gunmetal2")
    for x0, z0, x1, z1 in ((-2.5, 17, -1.5, 18.5), (-1, 17, 0, 17.5), (-0.5, 17, 0, 18.5), (-1, 18, 0, 18.5), (1, 17, 2.5, 17.5), (1, 18, 2.5, 18.5), (1, 17, 1.5, 18.5), (2, 17, 2.5, 18.5)):
        m.box(x0, -11.5, z0, x1, -11, z1, "stencil")
    for x in (3, 9.5):                                                       # the door: heavier bars in an orange frame
        m.box(x, -11, 1, x + 1, -9.5, 16, "orange")
    m.box(3, -11, 15, 10.5, -9.5, 16, "orange2")
    for x in (4.8, 6.3, 7.8, 9):
        m.bar((x, -10.5, 1), (x, -10.5, 15), 0.6, "bare_metal")
    m.box(4, -11, 7.5, 9.5, -10, 10.5, "gunmetal")                           # lock, and the hatch for a tray
    m.box(4.5, -11.5, 8, 7.5, -11, 10, "steel2")
    m.dot(8.6, -11, 9, "brass", 0.5)
    m.box(11.3, -11, 12.5, 12.8, -10, 15, "gunmetal2")
    m.box(11.5, -11.5, 13, 12.5, -11, 14.5, "lamp_red")
    L.add(m, 12, -11.2, 13.5, "lamp_red")
    # the bunk on the west wall: a shelf on chains, a thin mattress, a blanket
    m.box(-13, -6, 4, -4.5, 7, 5, "steel2")
    m.box(-5, -6, 3.5, -4.5, 7, 5, "gunmetal")
    for y in (-5.5, 6.5):
        m.bar((-13, y, 11), (-5, y, 5), 0.4, "bare_metal")
    m.block(-12.5, -5.5, 5, -5, 6.5, 6.5, "ter_conc", 0.8)
    m.block(-12.5, -5.5, 5.5, -4.7, 2, 7, "olive", 0.5)
    m.paint_top((X > -13) & (X < -4) & (Y > 0.5) & (Y < 1.2), "olive2", 0.5)
    m.paint_top((X > -13) & (X < -4) & (Y > -4) & (Y < -3.4), "olive2", 0.5)
    m.block(-11.5, 3, 6.5, -6, 6, 7.5, "ivory2", 0.8)
    m.block(-12, -5, 1, -9.5, -2, 2.5, "bark2", 0.5)                         # boots under it
    # steel toilet and basin in one, against the back wall
    m.block(6, 3, 1, 10, 8, 4.5, "steel", 1)
    m.col(np.hypot((X - 8) / 1.6, (Y - 5) / 1.5) < 1, 3, 6, 0)
    m.col(np.hypot((X - 8) / 1.6, (Y - 5) / 1.5) < 1, 2.5, 3, "dark")
    m.block(6, 6, 4.5, 10, 8, 9, "steel", 0.5)
    m.box(7, 6.5, 8.5, 9, 7.5, 9.5, "gunmetal2")
    m.box(7.75, 6.5, 9, 8.25, 8, 10.5, "bare_metal")
    m.box(11.5, 1, 1, 13, 4, 10, "steel2")                                   # a shelf with a mug and a book
    m.box(11, 1, 9.5, 13, 4, 10, "gunmetal")
    m.box(11.5, 1.5, 10, 12.5, 2.3, 11.5, "ivory2")
    m.box(11.5, 2.8, 10, 12.7, 3.8, 10.8, "blue2")
    L.finish(m, beacon=False)
    return m


def build_ore_cart():
    """An ore cart heaped with rock on a stub of rail."""
    m = V.Model(20, 13, 13)
    X, Y = np.broadcast_arrays(*m.xy())
    for x in (-8, -4, 0, 4, 8):                                              # sleepers, rail, a little ballast
        m.box(x - 0.8, -5.5, 0, x + 0.8, 4.5, 0.5, "bark")
    for y in (-3.5, 2.5):
        m.box(-9, y - 0.5, 0.5, 9, y + 0.5, 1, "steel2")
        m.box(-9, y - 0.25, 1, 9, y + 0.25, 1.5, "bare_metal")
    for x in (-4.5, 4.5):
        m.bar((x, -4, 2.8), (x, 3, 2.8), 0.5, "steel2")
        for y in (-4.5, 2.5):
            m.cylinder((x, y, 2.8), 1.7, 1, "y", "gunmetal")
            m.cylinder((x, y - 0.5, 2.8), 0.9, 0.5, "y", "bare_metal")
    m.box(-7.5, -3.5, 3.5, 7.5, 2.5, 4.5, "gunmetal2")
    Z = m._grid()[2]
    lean = np.clip((Z - 4) * 0.16, 0, 1)
    tub = (np.abs(X)[:, :, None] < 6.2 + lean) & (Y[:, :, None] > -4 - lean) & (Y[:, :, None] < 3 + lean) & (Z > 4) & (Z < 9)
    m.fill(tub, "rusty")
    m.fill(tub & (np.abs(X)[:, :, None] < 5.7 + lean) & (Y[:, :, None] > -3.5 - lean) & (Y[:, :, None] < 2.5 + lean) & (Z > 4.5), 0)
    for x in (-5, 0, 5):                                                     # ribs, rivets, the worn stripe
        m.box(x - 0.5, -5.5, 4, x + 0.5, -4, 9, "rust2")
    m.fill(tub & (Z > 5.9) & (Z < 7) & (Y[:, :, None] < -3) & (m.g == M["rusty"]), "ochre2")
    for x in (-2.5, 2.5):
        m.dot(x, -4.9, 7.8, "steel2", 0.5)
    m.col(K.ring_of_rect(m, -7.5, -5.5, 7.5, 4.5, 1), 8.5, 9.5, "gunmetal")
    for x in (-9, 7.5):                                                      # buffers
        m.box(x, -1.5, 3.5, x + 1.5, 0.5, 4.5, "gunmetal")
    inside = (np.abs(X) < 6.4) & (Y > -4.4) & (Y < 3.4)
    heaped(m, inside, 9.6 + 1.2 * np.clip(1 - (X / 7) ** 2 - ((Y + 0.5) / 5) ** 2, 0, 1), ("rock2", "rock4", "copper"), 5, 2.2, 4.5)
    return m


def build_floodlight():
    """Tripod work light: three legs, a mast and a bar of white lamps."""
    m = V.Model(12, 10, 24)
    L = KL.Lights()
    for x, y in ((-4, -3), (4, -3), (0, 4)):
        m.bar((x, y, 0.5), (x * 0.1, y * 0.1, 8), 0.5, "gunmetal")
        m.bar((x * 0.5, y * 0.5, 4.2), (0, 0, 4.2), 0.3, "steel2")
        m.dot(x, y, 0.5, "hazard", 0.9)
    m.bar((0, 0, 4), (0, 0, 12), 0.8, "gunmetal")
    m.bar((0, 0, 12), (0, 0, 19), 0.5, "steel2")
    m.dot(0, 0, 12, "hazard", 1.1)
    for x in (-3, 3):                                                        # two heads with fins behind
        m.box(x - 2.5, -1, 18, x + 2.5, 0.5, 22, "gunmetal")
        for k in np.arange(-2, 2.1, 1):
            m.box(x + k - 0.25, 0.5, 18.5, x + k + 0.25, 1.5, 21.5, "gunmetal2")
        m.box(x - 2.5, -2, 21.5, x + 2.5, -1, 22, "hazard")
        m.box(x - 2, -1.5, 18.5, x + 2, -1, 21.5, "lamp_white")
        m.box(x - 0.25, -1.5, 18.5, x + 0.25, -1, 21.5, "steel2")
        for k in (-1, 1):
            L.add(m, x + k, -1.3, 19, "lamp_white")
    m.box(-0.5, -0.5, 18.5, 0.5, 0.5, 20.5, "steel2")
    m.bar((0.8, -0.5, 17.5), (1.5, -1, 9), 0.3, "dark")
    m.bar((1.5, -1, 9), (4.5, 2, 0.4), 0.3, "dark")
    L.finish(m, beacon=False)
    return m


# ================================================================ table

MODELS = {
    "vx_pr_rock_side": build_rock_side,
    "vx_pr_rock_low": build_rock_low,
    "vx_pr_cell": build_cell,
    "vx_pr_ore_cart": build_ore_cart,
    "vx_pr_floodlight": build_floodlight,
}


def _add(name, build, rows):
    for k, (f, s) in enumerate(rows):
        MODELS[name + ("_v%d" % (k + 1) if k else "")] = build(f, s)


_add("vx_pr_rock_floor", build_rock_floor, ((None, 201), (None, 202), (None, 207), (None, 208), ("rubble", 203)))
_add("vx_pr_conc", build_conc, ((None, 221), ("line", 222), ("drain", 223), ("stencil", 224)))
_add("vx_pr_rock_wall", build_rock_wall, ((None, 241), ("prop", 242), ("lamp", 243), ("pipe", 244), ("ore", 245), ("level", 246)))


def main():
    names = [a if a in MODELS else "vx_pr_" + a for a in sys.argv[1:] if not a.startswith("--")] or list(MODELS)
    for n in names:
        man = MODELS[n]().export(n, blend=False, preview=False)
        print(n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
