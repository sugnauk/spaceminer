"""Galaxy at Large: SHIP NOSES (6): the six ships cut like stones. See
ship_noses.py for how a nose is built.

What Angus wants ahead of a pilot, on these and on any new ship: something a
pilot would use, made as well as the Samara's star chart, and a different one
on every ship. Tech, never scenery. The four that come to a point are cut to
their hull; the two battleships have a bay.

| Ship | What is in her nose |
|---|---|
| merlin | the attitude ball, swinging in its rings |
| goshawk | the shadow plot: a small Goshawk, and whose sensors can see her |
| gyrfalcon | the gravity plot: every world a dent in a lit grid |
| buckler | the shield plot: a small Buckler in a ring of eight shield plates |
| mace | the target scope, and a heat column for each of her four guns |
| claymore | the battle table: her fleet, theirs, and the range of her guns |
"""
import math

import numpy as np

import kit_station as K
import voxlib as V
from ship_cabin import DECK, S
from ship_noses import Nose, bay
from ship_noses_hull import console
from ship_noses_small import polar

M = V.M


PIPES = {"umb": ("gunmetal2", "umbra_violet", "steel2"), "war": ("copper", "war_red", "steel2")}
LAMPS = {"umb": ("umbra_seam", "lamp_blue", "lamp_white"), "war": ("lamp_amber", "lamp_red", "lamp_white")}


def works(n, s, maker, deep, high=11, unit=0.56):
    """The ship's own machinery, built in along the inside of the hull: pipes
    clamped to her side, and a run of cabinets in front of them, louvres,
    breakers and gauges by turns. `deep`: how far it stands in, in tiles."""
    aft = n.room | (n.Y > 1.9)
    here = n.room & (n.Y < 1.72)
    px = int(deep * 32)
    into = np.zeros(n.X.shape, int)                                             # voxels in from the hull
    m = aft.copy()
    for k in range(px):
        m = K.erode(m, 1)
        into[here & ~m & (into == 0)] = k + 1
    run = n.Y + np.abs(n.X) * 0.6 + 40
    cell, t = np.floor(run / unit).astype(int), np.mod(run / unit, 1)
    pipes = 11 if px >= 16 else 4                                               # room for three pipes, or one
    for k, mat in enumerate(PIPES[maker][:(pipes + 1) // 4]):
        a = into - k * 4
        for w, top in ((1, 1), (2, 2), (3, 1)):
            q = a == w
            n.m.g[q, DECK:DECK + high - 1] = M[s["k2"]]
            n.m.g[q, DECK + high - 1:DECK + high + 2 + top] = M[mat]
        n.m.g[(a >= 1) & (a <= 3) & (t < 0.1), DECK + high:DECK + high + 5] = M["gunmetal"]
    box = into > pipes
    n.m.g[box, DECK:DECK + high] = M[s["k"]]
    n.m.g[box, DECK + high - 1] = M[s["a"]]
    n.m.g[box & (t < 0.07), DECK + high - 1:DECK + high] = 0                    # a joint between one unit and the next
    lip = into == px
    n.m.g[lip, DECK + high - 1] = M[s["t2"]]
    face = box & (into > pipes + 1) & (into < px - 1) & (t > 0.18) & (t < 0.92)
    v = np.floor(run * 32).astype(int)
    kind = cell % 3
    n.m.g[face & (kind == 0) & (v % 3 == 0), DECK + high - 1] = M["dark"]       # louvres
    n.m.g[face & (kind == 1) & (v % 4 < 2) & (into % 4 < 2), DECK + high - 1] = M["dark"]
    lit = face & (kind == 1) & (v % 4 < 2) & (into % 4 < 2) & ((v // 4 * 7 + into // 4 * 5 + cell) % 5 < 2)
    for c in range(3):
        n.m.g[lit & ((v // 4 + cell) % 3 == c), DECK + high - 1:DECK + high + 1] = M[LAMPS[maker][c]]
    mid = np.abs(into - (pipes + px) / 2.0) / 32.0
    dial = np.hypot(mid, (t - 0.55) * unit * 0.86)
    n.m.g[box & (kind == 2) & (dial < 0.13), DECK + high - 1:DECK + high + 1] = M["steel2"]
    n.m.g[box & (kind == 2) & (dial < 0.095), DECK + high] = M["dark"]
    n.m.g[box & (kind == 2) & (dial < 0.095) & (mid < 0.02) & (t > 0.55), DECK + high] = M[LAMPS[maker][0]]


def fed(n, maker, x, y, r, to, both=True):
    """What bolts a table down and feeds it: feet round its base, and cables
    in a clamped bundle to each place in `to` (x, y)."""
    for k in range(8):
        t = math.tau * (k + 0.5) / 8
        for q in (0.02, 0.1):
            n.drum(x + math.cos(t) * (r + q), y + math.sin(t) * (r + q), 2.6, 0, 4, "gunmetal2")
        n.drum(x + math.cos(t) * (r + 0.1), y + math.sin(t) * (r + 0.1), 1.0, 4, 5, "steel2")
    for bx, by in to:
        a = math.atan2(by - y, bx - x)
        sx, sy = -math.sin(a) * 0.105, math.cos(a) * 0.105
        fx, fy = x + math.cos(a) * r * 0.9, y + math.sin(a) * r * 0.9
        for k, mat in zip((-1, 0, 1), PIPES[maker]):
            n.pipe([(fx + sx * k, fy + sy * k, 3), (bx + sx * k, by + sy * k, 3)], 1.5, mat, both)
        for f in (0.35, 0.8):
            cx, cy = fx + (bx - fx) * f, fy + (by - fy) * f
            n.pipe([(cx + sx * 1.7, cy + sy * 1.7, 4), (cx - sx * 1.7, cy - sy * 1.7, 4)], 1.5, "gunmetal", both)


def trunks(n, maker, y, x0, x1):
    """The same for a long table: bundles out of its front and its ends."""
    for k, mat in zip((-1, 0, 1), PIPES[maker]):
        n.pipe([(x0, y - 0.45 + k * 0.105, 3), (x1, y - 0.45 + k * 0.105, 3)], 1.5, mat, True)
        for x in (0.7, 1.9):
            n.pipe([(x + k * 0.105, y - 0.95, 3), (x + k * 0.105, y - 1.6, 3)], 1.5, mat, True)
    for x in (0.7, 1.9):
        n.box(x - 0.18, y - 1.2, x + 0.18, y - 1.12, 2, 6, "gunmetal", True)
    for x in (0.0, 1.3, 2.5):                                                   # and its feet
        n.box(x - 0.1, y + 0.98, x + 0.1, y + 1.12, 0, 4, "gunmetal2", True)
        n.box(x - 0.03, y + 1.03, x + 0.03, y + 1.08, 4, 5, "steel2", True)


def pointed(key, maker, tiles, high, deep):
    s = S[maker]
    n = Nose(key, None, tiles)
    n.deck(s, (s["f"], s["f2"], s["f"]))
    n.close(s, high)
    n.step(s)
    works(n, s, maker, deep)
    return n


def broad(key, maker, shape, by, deep):
    s = S[maker]
    n = bay(key, shape, by, 24, 9, True)
    n.deck(s, (s["f"], s["f2"], s["f"]))
    works(n, s, maker, deep, 9)
    n.glass(s)
    return n


def drumtop(n, x, y, r, z, body, rim, tick, face="dark", step=30):
    """A round pedestal, its rim marked every `step` degrees. The distance and
    bearing of every column from its middle, and its face."""
    d, a = polar(n, x, y)
    n.m.g[d < r, DECK:DECK + z] = M[body]
    n.m.g[(d < r) & (np.mod(a, 45) < 8), DECK + 2:DECK + z - 2] = M[tick]
    n.m.g[(d < r) & (d > r - 0.13), DECK + z] = M[rim]
    n.m.g[(d < r - 0.02) & (d > r - 0.1) & (np.mod(a + 3, step) < 6), DECK + z] = M[tick]
    on = d < r - 0.13
    n.m.g[on, DECK + z - 1] = M[face]
    return d, a, on


def hoop(n, x, y, z, r, tilt, w, mat, bead=None):
    """The near half of a ring standing over a table, leaning by `tilt`."""
    pts = [(x + math.cos(t) * r, y - math.sin(t) * r * math.sin(tilt), z + math.sin(t) * r * 32 * math.cos(tilt)) for t in (math.pi * i / 48 for i in range(49))]
    n.pipe(pts, w, mat)
    if bead:
        n.ball(*pts[15], w + 1.2, bead)


def small(n, x, y, z, k, shape, mat, trim, high=3):
    """A model of a ship, bow north: half its outline as (x, y), k tiles long."""
    px, py = np.abs(n.X - x) / k, (n.Y - y) / k
    on = np.zeros(px.shape, bool)
    for (x0, y0), (x1, y1) in zip(shape, shape[1:] + shape[:1]):               # inside by crossings
        with np.errstate(divide="ignore", invalid="ignore"):
            on ^= ((y0 > py) != (y1 > py)) & (px < (x1 - x0) * (py - y0) / (y1 - y0) + x0)
    n.m.g[on, DECK + z:DECK + z + high] = M[mat]
    n.m.g[on & ~K.erode(on, 1), DECK + z + high - 1] = M[trim]
    n.m.g[K.erode(on, 3), DECK + z + high] = M[mat]
    return on


GOSHAWK = [(0, -0.6), (0.1, -0.25), (0.2, -0.02), (0.44, -0.32), (0.34, 0.12), (0.12, 0.42), (0, 0.5)]
BUCKLER = [(0, -0.55), (0.12, -0.12), (0.24, 0.1), (0.46, -0.12), (0.34, 0.26), (0.14, 0.42), (0, 0.42)]


def merlin():
    n = pointed("merlin", "umb", 3, 22, 0.34)
    x, y, r = 0.0, 0.74, 0.8
    drumtop(n, x, y, r, 9, "umbra_black2", "gunmetal2", "umbra_seam", step=15)
    gx, gy, gz = n.m._grid()
    q = 0.52 * 32
    dx, dy, dz = gx - n.x(x), gy - n.y(y), gz - DECK - 13
    ball = dx * dx + dy * dy + dz * dz < q * q
    lean = dy * 0.97 + dx * 0.24                                                # she is banked a little to port
    n.m.fill(ball & (gz > DECK + 8), "umbra_violet")
    n.m.fill(ball & (gz > DECK + 8) & (lean > 0), "blue2")
    for k in (-10.5, -7, -3.5, 3.5, 7, 10.5):                                   # the ladder
        n.m.fill(ball & (np.abs(lean - k) < 0.6) & (np.abs(dx) < (6 if k % 7 == 0 else 3)) & (gz > DECK + 12), "ivory2")
    n.m.fill(ball & (np.abs(lean) < 0.9), "lamp_white")
    for sx in (-1, 1):                                                          # the fixed wings she is read against
        n.box(sx * 0.66 - 0.13, y - 0.025, sx * 0.66 + 0.13, y + 0.025, 10, 32, "gunmetal2")
        n.box(sx * 0.56 - 0.13, y - 0.03, sx * 0.56 + 0.13, y + 0.03, 30, 32, "lamp_amber")
    for sx in (-1, 0, 1):
        n.pipe([(sx * 0.13, 0.0, 3), (sx * 0.1, -0.85, 3), (sx * 0.1, -0.98, 15)], 1.7, PIPES["umb"][sx + 1])
    return n.m


def goshawk():
    s = S["umb"]
    n = pointed("goshawk", "umb", 7, 28, 0.72)
    x, y, r = 0.0, 0.1, 1.38
    d, a, on = drumtop(n, x, y, r, 9, "umbra_black2", "gunmetal2", "umbra_violet")
    for q in (0.42, 0.74, 1.06):
        n.m.g[on & (np.abs(d - q) < 0.02), DECK + 8] = M["umbra_violet"]
    fed(n, "umb", x, y, r, ((1.75, 1.2), (1.45, -0.85)))
    # who can see her: a cone out of each sensor, bright where it is strong
    for bx, by, wide, mat, lamp in ((-0.86, -0.62, 17, "lamp_red_dim", "lamp_red"), (0.98, -0.3, 13, "ochre", "lamp_amber"), (0.55, 0.92, 15, "lamp_green_dim", "lamp_green")):
        e, b = polar(n, bx, by)
        to = math.degrees(math.atan2(y - by, x - bx))
        off = np.abs(np.mod(b - to + 180, 360) - 180)
        cone = on & (off < wide) & (e < 0.78)
        n.m.g[cone & ((np.floor(n.X * 32) + np.floor(n.Y * 32)) % 2 == 0), DECK + 8] = M[mat]
        n.m.g[cone & ((off > wide - 3) | (np.mod(e, 0.26) < 0.03)), DECK + 8] = M[lamp]
        n.drum(bx, by, 2.6, 8, 14, "gunmetal2")
        n.ball(bx, by, 15, 2.4, lamp)
    n.drum(x, y, 2, 8, 13, "gunmetal2")
    small(n, x, y, 13, 0.92, GOSHAWK, "umbra_black", "umbra_seam", 4)
    hoop(n, x, y, 9, 1.26, 1.15, 1.2, "umbra_violet", "umbra_seam")
    # the mast that listens for them, collared, to the bow
    n.barrel(0, -3.75, -1.5, 7, 13, "gunmetal2", 4.5)
    for q in (-3.2, -2.6, -2.0):
        n.barrel(0, q - 0.07, q + 0.07, 9, 13, "umbra_black2")
        n.barrel(0, q + 0.07, q + 0.11, 8.4, 13, "umbra_seam")
        n.box(-0.12, q - 0.1, 0.12, q + 0.1, 0, 7, s["k"])
    return n.m


def gyrfalcon():
    n = broad("gyrfalcon", "umb", "prow", 1.1, 0.62)
    X, Y = n.X, n.Y
    y0 = -0.1
    w = 3.0 - np.maximum(0, -(Y - y0) - 0.55) * 0.8
    table = (np.abs(X) < w) & (np.abs(Y - y0) < 1.0)
    face = K.erode(table, 4)
    n.m.g[table, DECK:DECK + 12] = M["umbra_black2"]
    n.m.g[table & ~face, DECK + 12] = M["gunmetal2"]
    n.m.g[table & ~K.erode(table, 1) & (np.floor(X * 32) % 16 < 3), DECK + 12] = M["umbra_seam"]
    worlds = ((-1.95, 0.25, 0.13, 6.0, "lamp_amber"), (-0.75, -0.45, 0.09, 4.0, "teal"), (0.25, 0.1, 0.23, 10.0, "window"), (1.45, -0.35, 0.12, 6.0, "blue2"), (2.2, 0.35, 0.09, 4.0, "red2"))
    dip = np.zeros(X.shape)
    pull = [np.zeros(X.shape), np.zeros(X.shape)]
    for x, y, r, deep, _ in worlds:
        e = np.hypot(X - x, Y - y)
        f = deep / (1 + (e / (r * 1.5)) ** 2)
        dip += f
        pull[0] += (X - x) * f * 0.03
        pull[1] += (Y - y) * f * 0.03
    h = np.clip(np.round(12 - dip), 2, 12).astype(int)
    grid = (np.mod(X + pull[0] + 8, 0.25) < 0.036) | (np.mod(Y + pull[1] + 8, 0.25) < 0.036)     # its lines drawn in to each world
    k = np.arange(n.m.sz)[None, None, :]
    n.m.g[face[:, :, None] & (k >= (DECK + h)[:, :, None])] = 0
    ii, jj = np.nonzero(face)
    n.m.g[ii, jj, DECK + h[ii, jj] - 1] = np.where(grid[ii, jj], np.where(h[ii, jj] > 9, M["umbra_violet"], M["umbra_seam"]), M["dark"])
    for x, y, r, deep, c in worlds:
        n.ball(x, y, 12 - deep * 0.55, r * 32, c)
    way = [(-1.95, 0.62), (-1.3, 0.55), (-0.5, 0.5), (0.15, 0.62), (0.75, 0.3), (1.1, -0.2), (1.2, -0.62)]      # a road that falls round them
    for p, q in zip(way, way[1:]):
        n.pipe([(*p, 15), (*q, 15)], 0.8, "lamp_green")
    small(n, -1.95, 0.62, 14, 0.24, [(0, -0.6), (0.3, 0.2), (0.2, 0.5), (0, 0.5)], "ivory", "lamp_white", 3)
    trunks(n, "umb", y0, 2.9, 3.6)
    for sx in (-1, 1):                                                          # a clock of the pull on her, either side
        x = sx * 3.75
        d, a, on = drumtop(n, x, 0.55, 0.44, 11, "umbra_black2", "gunmetal2", "umbra_violet", step=45)
        n.m.g[on & (np.mod(a + 90, 360) < 210) & (d > 0.18), DECK + 10] = M["umbra_seam" if sx < 0 else "lamp_amber"]
    return n.m


def buckler():
    n = pointed("buckler", "war", 3, 20, 0.34)
    x, y = 0.0, 0.78
    d, a, on = drumtop(n, x, y, 0.82, 9, "war_gun2", "steel2", "war_red2", step=45)
    state = ("lamp_green", "lamp_green", "lamp_amber", "lamp_green", "lamp_green", "lamp_green", "lamp_red", "lamp_green")
    for k, c in enumerate(state):                                               # eight plates, one nearly gone
        q = (d < 0.66) & (d > 0.5) & (np.mod(a, 360) > k * 45 + 5) & (np.mod(a, 360) < k * 45 + 40)
        n.m.g[q, DECK + 9:DECK + 13] = M["gunmetal2"]
        n.m.g[q & (d < 0.63) & (d > 0.53), DECK + 13] = M[c]
    n.m.g[on & (np.abs(d - 0.44) < 0.018), DECK + 8] = M["lamp_red_dim"]
    small(n, x, y, 11, 0.62, BUCKLER, "steel", "war_red", 3)
    for sx in (-1, 0, 1):
        n.pipe([(sx * 0.16, 0.1, 4), (sx * 0.1, -0.5, 4)], 1.7, PIPES["war"][sx + 1])
    return n.m


def mace():
    n = pointed("mace", "war", 9, 30, 0.8)
    x, y, r = 0.0, 0.1, 1.3
    d, a, on = drumtop(n, x, y, r, 9, "war_gun2", "steel2", "war_red2", step=15)
    for q in (0.36, 0.7, 1.02):
        n.m.g[on & (np.abs(d - q) < 0.02), DECK + 8] = M["lamp_red_dim"]
    n.m.g[on & ((np.abs(n.X - x) < 0.017) | (np.abs(n.Y - y) < 0.017)), DECK + 8] = M["lamp_red_dim"]
    fed(n, "war", x, y, r, ((2.6, 1.0), (1.72, -0.75), (2.3, 0.15)))
    back = np.mod(-62 - a, 360)                                                 # the sweep, and the glow it leaves
    u = np.floor(n.X * 32) + np.floor(n.Y * 32) * 2
    n.m.g[on & (back < 70) & (np.mod(u, 5) < 4 - back / 18), DECK + 8] = M["ember"]
    n.m.g[on & (back < 4), DECK + 8] = M["lamp_amber"]
    for bx, by, hot in ((0.42, -0.62, True), (-0.5, -0.32, False), (0.72, 0.36, False), (-0.28, 0.72, False)):
        n.drum(x + bx, y + by, 2.4, 8, 11, "lamp_red" if hot else "lamp_amber")
        if hot:                                                                 # the one she has locked, in brackets
            for sx in (-1, 1):
                for sy in (-1, 1):
                    cx, cy = x + bx + sx * 0.17, y + by + sy * 0.17
                    n.box(cx - 0.05, cy - 0.016, cx + 0.05, cy + 0.016, 8, 12, "lamp_white")
                    n.box(cx - 0.016, cy - 0.05, cx + 0.016, cy + 0.05, 8, 12, "lamp_white")
    for sx in (-1, 1):                                                          # the heat in each gun, a column apiece
        for k, (gx, gy, hot) in enumerate(((1.72, -0.75, 0.8), (2.3, 0.15, 0.45))):
            hot = hot if sx > 0 else 1.1 - hot
            n.drum(sx * gx, gy, 9, 0, 6, "gunmetal2")
            n.drum(sx * gx, gy, 9.6, 5, 7, "war_red2")
            for z in range(7, 29):
                f = (z - 7) / 22.0
                n.drum(sx * gx, gy, 6.2, z, z + 1, ("lamp_amber" if f < 0.4 else "ember" if f < 0.6 else "lamp_red") if f < hot else "dark")
                if z % 5 == 0:
                    n.drum(sx * gx, gy, 6.8, z, z + 1, "steel2")
            n.drum(sx * gx, gy, 8, 28, 31, "gunmetal2")
    return n.m


def claymore():
    n = broad("claymore", "war", "step", 1.2, 0.62)
    X, Y = n.X, n.Y
    y0 = -0.1
    table = (np.abs(X) < 3.1) & (np.abs(Y - y0) < 1.02) & (np.abs(X) + np.abs(Y - y0) < 3.8)
    face = K.erode(table, 4)
    n.m.g[table, DECK:DECK + 10] = M["war_gun2"]
    n.m.g[table & ~face, DECK + 10] = M["steel2"]
    n.m.g[table & ~K.erode(table, 2) & (np.floor(X * 32) % 24 < 5), DECK + 10] = M["war_red2"]
    n.m.g[face, DECK + 9] = M["dark"]
    grid = (np.mod(Y + 8, 0.25) < 0.034) | (np.mod(X + 8, 0.25) < 0.034)
    n.m.g[face & grid, DECK + 9] = M["blue2"]
    n.m.g[face & grid & (X > 0.95 + 0.25 * np.sin(Y * 4)), DECK + 9] = M["lamp_red_dim"]          # their half of it
    e, b = polar(n, -1.75, y0 + 0.1)
    for q in (1.0, 1.75, 2.5):                                                  # how far her guns reach
        n.m.g[face & (np.abs(e - q) < 0.022) & (np.abs(b) < 34), DECK + 9] = M["lamp_amber"]
    dart = [(0, -0.6), (0.34, 0.45), (0, 0.25)]
    slab = [(0, -0.6), (0.14, -0.35), (0.2, 0.2), (0.34, 0.42), (0, 0.5)]
    for x, y, k, shape, a, c in ((-1.75, 0.1, 0.62, slab, "ivory2", "lamp_blue"), (-2.3, -0.42, 0.3, dart, "ivory2", "lamp_blue"), (-1.15, -0.45, 0.3, dart, "ivory2", "lamp_blue"), (-2.4, 0.5, 0.3, dart, "ivory2", "lamp_blue"), (-0.95, 0.52, 0.3, dart, "ivory2", "lamp_blue"),
                                 (1.9, -0.3, 0.56, slab, "war_red2", "lamp_red"), (1.35, 0.3, 0.3, dart, "war_red2", "lamp_red"), (2.45, 0.35, 0.3, dart, "war_red2", "lamp_red"), (1.2, -0.55, 0.3, dart, "war_red2", "lamp_red")):
        n.drum(x, y, 1.2, 9, 14, "gunmetal2")
        small(n, x, y, 14, k, shape, a, c, 3)
    for p, q in (((-0.95, 0.4), (0.3, 0.1)), ((0.3, 0.1), (1.15, 0.28))):       # the order just given
        n.pipe([(*p, 11), (*q, 11)], 0.8, "lamp_amber")
    trunks(n, "war", y0, 3.0, 3.7)
    for sx in (-1, 1):                                                          # a sight for each broadside
        d, a, on = drumtop(n, sx * 3.8, 0.55, 0.44, 11, "war_gun2", "steel2", "war_red2", step=45)
        n.m.g[on & (np.abs(d - 0.18) < 0.02), DECK + 10] = M["lamp_red"]
        n.m.g[on & ((np.abs(n.X - sx * 3.8) < 0.017) | (np.abs(n.Y - 0.55) < 0.017)), DECK + 10] = M["lamp_red"]
        n.drum(sx * 3.86, 0.47, 1.6, 10, 12, "lamp_amber")
    return n.m


NOSES = {"merlin": merlin, "goshawk": goshawk, "gyrfalcon": gyrfalcon, "buckler": buckler, "mace": mace, "claymore": claymore}
SIDES = {
    "goshawk": ("umb", 2.3, console(("umbra_violet", "umbra_seam"), ("lamp_blue", "ivory", "umbra_seam"), 41)),
    "gyrfalcon": ("umb", 2.3, console(("lamp_blue", "umbra_seam"), ("lamp_blue", "ivory", "umbra_seam"), 42)),
    "mace": ("war", 2.3, console(("lamp_red_dim", "ember"), ("lamp_red", "lamp_amber", "stencil"), 43)),
    "claymore": ("war", 2.3, console(("lamp_red_dim", "ember"), ("lamp_red", "lamp_amber", "stencil"), 44)),
}
