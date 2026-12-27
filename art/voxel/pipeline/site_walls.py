"""Richer walls for the mission sites and the stations, added to the walls
they already have (walls.py): the same skin, livery line and cap, with more
built on it. Fine voxels (32 to a tile, manifest "fine": 0.5) like walls.py.

    python3 art/voxel/pipeline/site_walls.py [names...] [--fast]

Mission sites (stations/site_walls.gd), a set per look of site_depth.py (ds
deserted, fc facility, bk bunker, op outpost, cv cave):
vx_sw_<look>_bay, _v2, _v3    three tiles of back wall in one piece, nearly
                              twice as high as the plain wall
vx_sw_<look>_crown, _v2, _v3  one tile that stands on a plain wall's top
vx_sw_<look>_hulk, _v2, _v3   three tiles by two, on the mass round the rooms
vx_sw_ds_hall, vx_sw_fc_hall  bays for sites whose walls are the station's
                              (+ _v2, _v3, each also in _white)
Stations (deck_room.gd), and in every region kit (_white, _clan, ...):
vx_sw_hall_bay, _v2, _v3, _v4 three tiles of the 24 high back wall
vx_sw_hall_pair, vx_sw_hall_nook  two tiles and one, for walls that go in steps
                              (+ _v2 .. _v5 each)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import interior as I  # noqa: E402
import kit_lm as KL  # noqa: E402
import prison as P  # noqa: E402
import voxlib as V  # noqa: E402
import walls as W  # noqa: E402
from atelier import leaves, model  # noqa: E402

M = V.M
line3 = KL.line3
bar, rod, ring, lights = W.bar, W.rod, W.ring, W.lights
W3 = 96                    # three tiles
HULL = 26                  # the plain site wall's height
TALL = 46                  # a bay's
F = -6                     # its face row
LOOK = {                   # header, its trim, the lamps in it, frame posts
    "ds": dict(head="gunmetal2", trim="rusty", lamp="lamp_red_dim", post="gunmetal", back="dark"),
    "fc": dict(head="hdeck", trim="white2", lamp="helix_glow", post="white2", back="gunmetal2"),
    "bk": dict(head="olive2", trim="bark", lamp="lamp_amber", post="olive", back="bark2"),
    "op": dict(head="hdeck2", trim="ochre2", lamp="lamp_amber", post="gunmetal", back="gunmetal2"),
}


def put(m, src, dx):
    """Copy a plain wall tile's voxels in, its middle at x = dx."""
    i = m.sx // 2 + dx - src.sx // 2
    j = m.sy // 2 - src.sy // 2
    part = m.g[i:i + src.sx, j:j + src.sy, :src.sz]
    part[src.g != 0] = src.g[src.g != 0]


def stains(m, rnd, n, x0, x1, z0, z1, mats):
    """Runs of rust and damp down a face, only on what is there."""
    for _ in range(n):
        x, z = rnd.randint(x0, x1), rnd.randint(z0, z1)
        mat = rnd.choice(mats)
        for k in range(rnd.randint(3, 9)):
            i = m.sx // 2 + x
            col = np.nonzero(m.g[i, :, z - k])[0] if z - k >= 0 else []
            if len(col):
                m.g[i, col[0], z - k] = M[mat]


def shell(st):
    """The plain wall three times over, raised behind, a framed opening."""
    s = LOOK[st]
    m = model(W3, 28, TALL + 1)
    for dx in (-32, 0, 32):
        put(m, W.hull_ew(), dx)
    m.box(-48, 0, HULL - 2, 48, 8, TALL - 2, s["head"])
    m.box(-48, -2, TALL - 6, 48, 8, TALL - 1, s["head"])               # a brow
    m.box(-48, -3, TALL - 5, 48, -2, TALL - 3, s["trim"])
    m.box(-48, 0, TALL - 1, 48, 8, TALL, "gunmetal")
    m.box(-48, 2, TALL - 1, 48, 3, TALL, "copper")
    m.box(-48, 4.5, TALL - 1, 48, 6, TALL, "steel2")
    for x in (-40, -14, 12, 38):
        m.box(x, 0, TALL - 1, x + 2, 8, TALL, s["trim"])
    for x0 in (-48, 42):                                                # posts at the ends
        m.box(x0, -8, 0, x0 + 6, 2, TALL - 3, s["post"])
        m.box(x0 + 1, -9, 0, x0 + 5, -8, 5, "gunmetal2")
        m.box(x0 + 2, -9, 12, x0 + 4, -8, TALL - 8, "gunmetal2")
        for z in (9, 24, 38):
            m.box(x0, -9, z, x0 + 6, -8, z + 2, s["trim"])
        m.box(x0 + 2, -9, 30, x0 + 4, -8, 34, s["lamp"])
    return lights(m, (-45, -8), (45, -8))


def opening(m, x0, x1, z0, z1, back, depth=9):
    """Cut the bay open down to its back."""
    m.box(x0, -9, z0, x1, F + depth, z1, 0)
    m.box(x0, F + depth, z0, x1, F + depth + 1, z1, back)


def frame(m, x0, x1, z0, z1, mat, y=F - 1):
    for (a, b, c, d) in ((x0 - 2, x1 + 2, z0 - 2, z0), (x0 - 2, x1 + 2, z1, z1 + 2), (x0 - 2, x0, z0, z1), (x1, x1 + 2, z0, z1)):
        m.box(a, y, c, b, y + 4, d, mat)


# ------------------------------------------------------------ facility


def fc_racks(m, rnd):
    opening(m, -38, 38, 6, 38, "dark")
    frame(m, -38, 38, 6, 38, "white2")
    for k in range(7):                                                  # server racks, lit rows
        x = -36 + k * 10.5
        m.box(x, -3, 6, x + 9, 3, 35, "gunmetal2")
        m.box(x + 1, -4, 8, x + 8, -3, 34, "dark")
        for z in range(9, 33, 4):
            m.box(x + 1, -4, z, x + 8, -3, z + 2, "gunmetal")
            for i in range(6):
                if rnd.random() < 0.6:
                    m.box(x + 1.5 + i, -5, z, x + 2.5 + i, -4, z + 1, rnd.choice(("helix_glow", "cyan_dim", "cyan_dim", "lamp_green_dim")))
    m.box(-37, -4, 36, 37, -2, 38, "helix_glow")
    for x in (-13, 12):                                                 # mullions of the glass front
        m.box(x, F, 6, x + 1.5, F + 1, 38, "white2")
    lights(m, (-24, -8), (0, -8), (24, -8))


def fc_coolant(m, rnd):
    opening(m, -38, 38, 4, 40, "gunmetal2")
    frame(m, -38, 38, 4, 40, "hdeck")
    for x in (-26, 0, 26):                                              # three columns of coolant
        rod(m, x, -2, 4, 9, 8.5, "gunmetal")
        rod(m, x, -2, 9, 33, 6.6, "liq_coolant")
        rod(m, x, -2, 33, 38, 8.5, "gunmetal")
        for z in (9, 20, 31):
            rod(m, x, -2, z, z + 1.5, 7.8, "white2")
        for _ in range(9):
            a, z = rnd.uniform(-2.6, -0.5), rnd.uniform(11, 31)
            m.box(x + 6.4 * math.cos(a), -2 + 6.4 * math.sin(a) - 0.5, z, x + 6.4 * math.cos(a) + 1, -1 + 6.4 * math.sin(a), z + 1, "helix_white")
    for z, mat in ((8, "copper"), (35, "steel")):
        for a, b in ((-18, -8), (8, 18)):
            bar(m, a, b, -2, z, 1.8, mat)
    for x in (-13, 13):                                                 # a valve between them
        rod(m, x, -1, 8, 35, 1.6, "copper")
        ring(m, x, 21, 2.6, 4.4, -5, -3, "war_red")
        m.box(x - 0.6, -5, 17, x + 0.6, -3, 25, "war_red")
    lights(m, (-26, -9), (0, -9), (26, -9))


def fc_ops(m, rnd):
    m.box(-37, F - 1, 14, 37, 1, 41, "gunmetal")                        # a wall of screens
    m.box(-35, F - 1, 16, 35, F, 39, 0)
    m.box(-35, F, 16, 35, F + 1, 39, "corv_navy2")
    X, Y, Z = m._grid()
    face = (Y > F) & (Y < F + 1)
    for cx, cz, r in ((-20, 27, 9), (-20, 27, 5.5)):
        q = np.hypot(X - cx, Z - cz)
        m.fill(face & (np.abs(q - r) < 0.6), "cyan_dim")
    m.box(-20.5, F, 17, -19.5, F + 1, 38, "teal2")
    m.box(-30, F, 26.5, -10, F + 1, 27.5, "teal2")
    for x, z in ((-23, 31), (-15, 24), (-18, 33)):
        m.box(x, F, z, x + 2, F + 1, z + 2, "lamp_amber")
    for k in range(9):
        m.box(-5 + k * 2, F, 17, -4 + k * 2, F + 1, 18 + rnd.randint(3, 15), "helix_glow" if k % 3 == 0 else "cyan_dim")
    for r in range(7):
        m.box(17, F, 35 - r * 3, 19, F + 1, 36 - r * 3, "lamp_green" if r % 3 else "lamp_red")
        m.box(20, F, 35 - r * 3, 22 + rnd.randint(3, 11), F + 1, 36 - r * 3, "solar_line")
    for x in (-7, 14.5):
        m.box(x, F - 1, 16, x + 1, F + 1, 39, "gunmetal")
    m.box(-34, F - 5, 8, 34, F, 11, "white2")                           # the desk under them
    m.box(-34, F - 5, 10, 34, F - 1, 11, "gunmetal")
    for x in (-34, -12, 11, 33):
        m.box(x, F - 4, 0, x + 1, F, 8, "gunmetal")
    for k in range(20):
        m.box(-31 + k * 3.1, F - 4, 11, -29.5 + k * 3.1, F - 2, 12, rnd.choice(("cyan_dim", "steel2", "steel2", "lamp_amber")))
    lights(m, (-22, -9), (4, -9), (26, -9))


# ------------------------------------------------------------ deserted


def ds_torn(m, rnd):
    opening(m, -36, 34, 5, 39, "dark")
    for x in range(-33, 34, 11):                                        # the frames under the skin
        m.box(x, -1, 4, x + 3, 3, 40, "gunmetal2")
        m.box(x, -2, 4, x + 1, -1, 40, "rusty")
    for z in (13, 28):
        m.box(-36, 0, z, 34, 2, z + 2, "gunmetal")
    for z, mat, r in ((9, "copper", 1.7), (19, "pipe", 2.2), (34, "rust2", 1.5)):
        bar(m, -36, 34 if z != 19 else 8, -1.5, z, r, mat)
    for i in range(-36, 34):                                            # what is left of the skin, jagged
        lo = 5 + int(3.5 + 3 * math.sin(i * 0.35) + rnd.uniform(0, 3))
        hi = 39 - int(3.5 + 3 * math.sin(i * 0.27 + 2) + rnd.uniform(0, 3))
        m.box(i, F, 5, i + 1, F + 2, lo, "white2")
        m.box(i, F, hi, i + 1, F + 2, 40, "gunmetal2")
        m.box(i, F, lo - 1, i + 1, F + 1, lo, "bare_metal")
        m.box(i, F, hi, i + 1, F + 1, hi + 1, "bare_metal")
    for k in range(12):                                                 # a plate peeled out and down
        m.box(12, F - 1 - k * 0.45, 26 - k * 1.7, 27, F + 0.5 - k * 0.45, 28 - k * 1.7, "white2" if k % 5 else "rusty")
    for x, mat in ((-28, "war_red2"), (-22, "teal2"), (-6, "corv_gold2"), (-3, "war_red2"), (30, "grime")):
        z, px = 37.0, float(x)
        while z > rnd.uniform(6, 16):
            m.box(px, F - 0.6, z, px + 1, F + 1, z + 1, mat)
            z -= 1
            px += rnd.uniform(-0.45, 0.45)
    m.box(-17, F, 26, -10, F + 5, 33, "gunmetal")                       # an emergency lamp still going
    m.box(-15.5, F - 1, 27.5, -11.5, F, 31.5, "lamp_red")
    lights(m, (-13, -9))


def ds_shutter(m, rnd):
    opening(m, -30, 30, 0, 38, "dark", 10)
    frame(m, -30, 30, 2, 38, "gunmetal")
    for x in range(-32, 32, 4):
        m.box(x, F - 2, 38, x + 4, F + 1, 41, "hazard" if (x // 4) % 2 else "hazard_k")
    for x0 in (-32, 30):
        for z in range(0, 38, 5):
            m.box(x0, F - 2, z, x0 + 2, F - 1, z + 3, "hazard" if (z // 5) % 2 else "hazard_k")
    for i in range(-30, 30):                                            # the shutter, jammed askew
        z0 = 15 + int((i + 30) * 0.13)
        m.box(i, -3, z0, i + 1, 0, 38, "steel2")
        for z in range(z0, 38):
            if (z - z0) % 6 < 2:
                m.box(i, -4, z, i + 1, -3, z + 1, "gunmetal")
        m.box(i, -4, z0, i + 1, 0, z0 + 2, "rusty")
    for x, r in ((-20, 4.5), (-9, 6), (7, 5), (19, 4)):                 # rubble pushed through
        m.ellipsoid((x, -1, r * 0.4), (r * 1.3, 4, r * 0.8), rnd.choice(("gunmetal2", "rusty", "steel2")))
    line3(m, (-14, -5, 0), (5, -3, 21), "rusty", r=1.4)                 # a girder propping it
    m.box(33, F - 3, 15, 40, F, 25, "gunmetal")
    m.box(35, F - 4, 20, 38, F - 3, 23, "lamp_red_dim")
    for z in (16, 18):
        m.box(34.5, F - 4, z, 38.5, F - 3, z + 1, "steel2")
    lights(m, (36, -10))


def ds_ducts(m, rnd):
    m.box(-40, -1, 24, 40, 0, 40, "dark")
    X, Y, Z = m._grid()
    q = np.maximum(np.abs(Y + 3), np.abs(Z - 32))                       # a square duct, broken in the middle
    for a, b, mat in ((-42, -6, "steel2"), (12, 42, "steel2")):
        m.fill((X > a) & (X < b) & (q < 6), mat)
        m.fill((X > a) & (X < b) & (q < 4.6) & ((X > b - 1) if a < 0 else (X < a + 1)), "dark")
        for x in range(int(a) + 4, int(b) - 1, 10):
            m.fill((X > x) & (X < x + 2) & (q < 7), "gunmetal")
    for k in range(10):                                                 # the piece that came off, hanging
        m.box(-5 + k * 1.3, -8, 29 - k * 1.8, 1 + k * 1.3, -5, 32 - k * 1.8, "gunmetal2" if k % 4 else "rusty")
    for z, mat, r in ((19, "rusty", 2.1), (14, "copper", 1.5)):
        bar(m, -42, 42, -8, z, r, mat)
        for x in range(-36, 42, 18):
            m.fill((X > x) & (X < x + 2) & (np.hypot(Y + 8, Z - z) < r + 1), "steel2")
    rod(m, -24, -8, 0, 20, 2.1, "rusty")
    rod(m, 27, -8, 0, 15, 1.6, "copper")
    ring(m, -24, 10, 2.8, 4.6, -12, -10.6, "war_red2")
    m.box(-24.6, -12, 6, -23.4, -10, 14, "war_red2")


# ------------------------------------------------------------ bunker


def bk_stores(m, rnd):
    opening(m, -37, 37, 3, 39, "bark2")
    for x in (-38, -13, 11, 36):                                        # timber uprights
        m.box(x, F - 1, 0, x + 3, 3, 41, "bark")
        m.box(x, F - 1, 0, x + 1, F, 41, "wood_warm2")
    for z in (3, 15, 27):
        m.box(-37, F, z, 37, 3, z + 2, "wood_warm2")
        m.box(-37, F, z, 37, F + 1, z + 1, "bark")
    m.box(-39, F - 2, 39, 40, 3, 42, "bark")
    for c in range(3):
        x0 = -34 + c * 24.5
        for z in (5, 17, 29):
            x = x0
            while x < x0 + 18:
                kind = rnd.choice(("ammo", "ammo", "can", "tin", "sack"))
                if kind == "ammo":
                    m.box(x, -4, z, x + 7, 2, z + 5, rnd.choice(("olive", "olive2")))
                    m.box(x, -5, z + 4, x + 7, 2, z + 6, "gunmetal2")
                    m.box(x + 2, -5, z + 1, x + 5, -4, z + 3, "stencil")
                    x += 8
                elif kind == "can":
                    m.box(x, -4, z, x + 4, 1, z + 7, "war_red2")
                    m.box(x + 1, -5, z + 2, x + 3, -4, z + 5, "war_red")
                    x += 5
                elif kind == "tin":
                    for k in range(2):
                        rod(m, x + 1.5, -2, z + k * 3, z + 2.6 + k * 3, 1.6, "steel2" if k else "ochre2")
                    x += 4
                else:
                    m.ellipsoid((x + 3.5, -1, z + 2.4), (3.8, 3.2, 2.8), rnd.choice(("fabric_oat2", "ter_path")))
                    x += 8
    for x in (-24, 26):                                                 # lanterns off the head beam
        rod(m, x, F - 3, 35, 39, 0.6, "steel2")
        m.box(x - 2, F - 5, 29, x + 2, F - 1, 35, "lamp_amber")
        m.box(x - 2.6, F - 5.6, 34, x + 2.6, F - 0.4, 36, "steel2")
    lights(m, (-24, -9), (26, -9))


def bk_signals(m, rnd):
    opening(m, -37, 37, 9, 38, "olive2", 6)
    frame(m, -37, 37, 9, 38, "bark")
    for x, w in ((-35, 20), (-13, 15)):                                 # field radios
        m.box(x, -5, 10, x + w, 0, 31, "olive")
        m.box(x + 1, -6, 12, x + w - 1, -5, 30, "gunmetal2")
        for cx in range(int(x) + 4, int(x + w) - 2, 6):
            ring(m, cx + 0.5, 25, 0, 2.6, -7, -6, "ivory")
            line3(m, (cx, -7.4, 24), (cx + 1.5, -7.4, 26.5), "war_red2")
            ring(m, cx + 0.5, 18, 0, 1.8, -7.5, -6, "steel2")
        for k in range(int(w / 3) - 1):
            m.box(x + 2 + k * 3, -7, 13, x + 3 + k * 3, -6, 14, rnd.choice(("lamp_green", "lamp_amber", "lamp_red_dim")))
    m.box(6, -4, 11, 35, 0, 36, "bark")                                 # the map, pinned and marked
    m.box(7, -5, 12, 34, -4, 35, "fabric_oat2")
    X, Y, Z = m._grid()
    f = (Y > -5) & (Y < -4) & (X > 7) & (X < 34) & (Z > 12) & (Z < 35)
    n = np.sin(X * 0.31) + np.cos(Z * 0.42 + 1) + 0.6 * np.sin((X + Z) * 0.2)
    m.fill(f & (np.abs(n - 0.2) < 0.14), "ter_dirt2")
    m.fill(f & (np.abs(n - 1.1) < 0.16), "ter_dirt2")
    m.fill(f & (n < -0.9), "fabric_sage")
    for a, b in (((11, 16), (20, 24)), ((20, 24), (30, 30))):
        line3(m, (a[0], -5, a[1]), (b[0], -5, b[1]), "war_red")
    for x, z in ((11, 16), (20, 24), (30, 30), (27, 17)):
        m.box(x - 1, -6, z - 1, x + 1, -5, z + 1, "war_red")
    for k in range(9):                                                  # sandbags along the foot
        m.ellipsoid((-36 + k * 9, F - 2, 3), (5, 3.4, 3), "fabric_oat2" if k % 3 else "ter_path")
    for k in range(5):
        m.ellipsoid((-31 + k * 9, F - 1.5, 7), (4.8, 3, 2.6), "ter_path" if k % 2 else "fabric_oat2")
    lights(m, (-24, -9), (20, -9))


def bk_pipes(m, rnd):
    opening(m, -38, 38, 3, 39, "ter_soil", 9)                           # bare earth behind corrugated iron
    X, Y, Z = m._grid()
    wav = 1.0 + np.sin(X * 1.05)
    for a, b, top in ((-38, -14, 39), (-12, 10, 31), (13, 38, 36)):
        m.fill((X > a) & (X < b) & (Z > 3) & (Z < top) & (Y > -1 + wav) & (Y < 1 + wav), "rusty")
        m.fill((X > a) & (X < b) & (Z > 3) & (Z < top) & (Y > -1 + wav) & (Y < wav) & (wav < 0.8), "ter_conc2")
    for z, mat, r in ((33, "olive", 2.8), (26, "pipe", 2.0), (9, "copper", 1.6)):
        bar(m, -40, 40, -6, z, r, mat)
        for x in (-34, -10, 14, 36):
            m.fill((X > x) & (X < x + 2) & (np.hypot(Y + 6, Z - z) < r + 1.2), "gunmetal")
    for x, z0, z1 in ((-20, 9, 33), (22, 9, 26)):
        rod(m, x, -6, z0, z1, 1.8, "copper")
        ring(m, x, (z0 + z1) / 2, 3, 5, -11, -9.4, "war_red")
        m.box(x - 0.7, -11, (z0 + z1) / 2 - 4, x + 0.7, -9, (z0 + z1) / 2 + 4, "war_red")
    for x in (-39, 37):
        m.box(x, F - 2, 0, x + 3, 2, 41, "bark")
    rod(m, 2, -7, 17, 31, 0.6, "grime")
    m.box(0, -10, 12, 4, -5, 18, "lamp_amber")
    m.box(-1, -11, 17, 5, -4, 19, "steel2")
    lights(m, (2, -10))


# ------------------------------------------------------------ outpost


def op_tanks(m, rnd):
    opening(m, -40, 40, 2, 38, "gunmetal2", 10)
    X, Y, Z = m._grid()
    for x, a, b in ((-26, "hdeck2", "ochre2"), (0, "ochre2", "hdeck2"), (26, "hdeck2", "ochre2")):
        rod(m, x, -2, 3, 34, 9.6, a)
        rod(m, x, -2, 34, 37, 7.5, a)
        for z in (7, 30):
            rod(m, x, -2, z, z + 2, 10.4, "steel2")
        m.fill((np.hypot(X - x, Y + 2) <= 9.7) & (np.hypot(X - x, Y + 2) > 8) & (Z > 16) & (Z < 21), b)
        m.box(x - 1, -13, 11, x + 1, -11, 28, "dark")                   # its sight glass
        m.box(x - 1, -13, 11, x + 1, -12, 12 + rnd.randint(5, 14), "lamp_amber")
    for z, mat in ((39, "copper"), (6, "pipe")):
        bar(m, -40, 40, -4, z, 1.6, mat)
    lights(m, (-26, -12), (0, -12), (26, -12))


def op_tools(m, rnd):
    m.box(-38, F - 1, 11, 38, 1, 40, "hdeck2")
    for x in range(-36, 38, 4):
        for z in range(14, 39, 4):
            m.box(x, F - 1, z, x + 1, F, z + 1, "gunmetal2")
    y = F - 2
    for x, h, head in ((-34, 20, "steel"), (-27, 17, "ochre2"), (-20, 21, "steel2")):   # picks and shovels
        m.box(x, y, 15, x + 1.5, y + 1, 15 + h, "wood_warm2")
        m.box(x - 3, y - 1, 12 + h, x + 4.5, y + 1, 15 + h, head)
    ring(m, -7, 27, 5, 8, y, y + 1, "grime")                            # a coil of hose
    ring(m, -7, 27, 2.6, 4, y, y + 1, "war_red2")
    for k, (x, r) in enumerate(((6, 4.6), (16, 3.4), (24, 2.6))):       # saw blades, gears
        ring(m, x, 31, 1, r, y, y + 1, "steel2" if k % 2 else "steel")
    for k in range(6):                                                  # spanners by size
        m.box(3 + k * 5, y, 15, 4.5 + k * 5, y + 1, 25 - k, "steel2")
        m.box(2 + k * 5, y, 24 - k, 5.5 + k * 5, y + 1, 27 - k, "steel")
    m.box(-38, F - 7, 8, 38, F, 11, "wood_warm2")                       # the bench under it
    m.box(-38, F - 7, 8, 38, F - 6, 9, "bark")
    for x in (-37, -13, 11, 34):
        m.box(x, F - 6, 0, x + 3, F - 1, 8, "gunmetal2")
    for x, w, h, mat in ((-32, 9, 6, "war_red2"), (-18, 6, 4, "ochre"), (-4, 5, 7, "hdeck3"), (8, 12, 4, "gunmetal"), (26, 7, 5, "ochre2")):
        m.box(x, F - 5, 11, x + w, F - 1, 11 + h, mat)
        m.box(x, F - 6, 10 + h, x + w, F - 1, 11 + h, "steel2")
    for x in (-22, 18):
        m.box(x - 6, F - 5, 39, x + 6, F, 41, "ochre2")
        m.box(x - 5, F - 4, 38, x + 5, F - 1, 39, "lamp_amber")
    lights(m, (-22, -10), (18, -10))


def op_power(m, rnd):
    for k in range(4):                                                  # breaker cabinets, one open
        x = -39 + k * 20
        m.box(x, F - 3, 5, x + 17, 0, 34, "hdeck2" if k != 2 else "gunmetal2")
        m.box(x, F - 4, 33, x + 17, F - 3, 34, "steel2")
        if k == 2:
            m.box(x + 1, F - 3, 7, x + 16, F, 32, "dark")
            for r in range(5):
                for c in range(4):
                    m.box(x + 2 + c * 3.6, F - 3, 9 + r * 4.6, x + 4.4 + c * 3.6, F - 1, 12 + r * 4.6, "steel2")
                    m.box(x + 2.6 + c * 3.6, F - 4, 10 + r * 4.6, x + 3.8 + c * 3.6, F - 3, 11 + r * 4.6, rnd.choice(("lamp_green", "lamp_green", "lamp_red", "lamp_amber")))
            m.box(x + 17, F - 11, 6, x + 18.5, F, 33, "hdeck2")
        else:
            for z in range(8, 14, 2):
                m.box(x + 3, F - 4, z, x + 14, F - 3, z + 1, "gunmetal2")
            m.box(x + 6, F - 4, 21, x + 11, F - 3, 28, "hazard")
            m.box(x + 8, F - 5, 22, x + 9, F - 4, 27, "hazard_k")
            m.box(x + 13, F - 5, 16, x + 15, F - 3, 21, "steel")
        for c, mat in ((3, "war_red2"), (8, "grime"), (12, "ochre2")):  # up into the tray
            rod(m, x + c, F, 34, 40, 1.2, mat)
    m.box(-42, F - 3, 38, 42, 0, 41, "steel2")
    for x in range(-40, 42, 5):
        m.box(x, F - 3, 38, x + 2.5, F - 2, 40, "gunmetal2")
    for k, mat in enumerate(("war_red2", "grime", "ochre2")):
        bar(m, -42, 42, F - 1 + k * 1.8, 41.5, 1.0, mat)
    lights(m, (8, -11))


BAYS = {"fc": (fc_racks, fc_coolant, fc_ops), "ds": (ds_torn, ds_shutter, ds_ducts),
        "bk": (bk_stores, bk_signals, bk_pipes), "op": (op_tanks, op_tools, op_power)}


def build_bay(st, v):
    m = shell(st)
    rnd = random.Random(ord(st[0]) * 31 + v)
    BAYS[st][v](m, rnd)
    if st in ("ds", "bk", "op"):
        stains(m, rnd, {"ds": 40, "bk": 22, "op": 14}[st], -46, 46, 12, TALL - 6, ("rust_streak", "grime", "rusty") if st == "ds" else ("grime", "rust_streak"))
    return m


# ---------------------------------------------------------------- crowns


def build_crown(st, v):
    """Stands on a plain wall: its bottom is the wall's cap (HULL)."""
    s = LOOK[st]
    rnd = random.Random(ord(st[1]) * 7 + v)
    m = model(32, 24, 22)
    H = 19
    m.box(-16, 0, 0, 16, 8, H, s["head"])
    m.box(-16, -2, H - 5, 16, 8, H - 1, s["head"])
    m.box(-16, -3, H - 4, 16, -2, H - 2, s["trim"])
    m.box(-16, 0, H - 1, 16, 8, H, "gunmetal")
    m.box(-16, 2, H, 16, 3, H + 0.9, "copper")
    m.box(-16, 4.5, H - 1, 16, 6, H, "steel2")
    for x in (-16, 14):                                                 # a rib at each joint
        m.box(x, -3, 0, x + 2, 0, H - 5, s["post"])
        m.box(x, 0, H, x + 2, 8, H + 1, s["trim"])
    if v == 0:                                                          # sunk panels
        for x0 in (-13, 1):
            m.box(x0, 0, 2, x0 + 12, 1, H - 6, 0)
            m.box(x0, 1, 2, x0 + 12, 2, H - 6, "gunmetal2" if st != "fc" else "white2")
            m.box(x0 + 1, 0, 3, x0 + 2, 1, 4, "steel2")
            m.box(x0 + 10, 0, H - 8, x0 + 11, 1, H - 7, "steel2")
        if st == "fc":
            m.box(-13, -1, H - 6, 13, 0, H - 5, "cyan_dim")
    elif v == 1:                                                        # pipes along it, a clamp
        for z, mat, r in ((3.5, "copper", 1.6), (8.5, "pipe" if st != "fc" else "white2", 2.3)):
            bar(m, -16, 16, -2, z, r, mat)
        for x in (-8, 7):
            m.box(x, -5, 1, x + 2, 0, 12, "gunmetal")
    else:                                                               # a grille with a lamp by it
        m.box(-13, 0, 2, 4, 3, H - 6, 0)
        m.box(-13, 3, 2, 4, 4, H - 6, "dark")
        for x in range(-13, 4, 3):
            m.box(x, 0, 2, x + 1, 2, H - 6, "steel2")
        m.box(7, -2, 4, 13, 0, 12, "gunmetal")
        m.box(8.5, -3, 5.5, 11.5, -2, 10.5, s["lamp"])
        lights(m, (10, -3))
    if st != "fc":
        stains(m, rnd, 9, -15, 14, 4, H - 3, ("rust_streak", "grime"))
    return m


# ------------------------------------------------------------------ caves


def cave_face(h, seed):
    """Rock three tiles long that leans and bulges, for a cave's back wall."""
    m = model(W3, 28, h + 5)
    X, Y, Z = m._grid()
    n = P._noise2(W3, h + 5, seed, 9)[:, None, :] * 9 + P._noise2(W3, h + 5, seed + 1, 3)[:, None, :] * 3
    top = h + P._noise2(W3, 28, seed + 2, 8)[:, :, None] * 9 - 6
    solid = (Y > 1.5 - n) & (Y < 9) & (Z < top)
    k = np.floor(Z / 6.0 + P._noise2(W3, h + 5, seed + 3, 10)[:, None, :] * 2.4).astype(int) % 4
    for i, mat in enumerate(("rock3", "rock2", "ter_basalt", "rock3")):
        m.fill(solid & (k == i), mat)
    return m


def build_cave_bay(v):
    m = cave_face(44, 60 + v * 11)
    rnd = random.Random(90 + v)
    if v == 0:                                                          # an old drift, boarded up
        m.box(-22, -12, 0, 22, 5, 34, 0)
        m.box(-22, 5, 0, 22, 6, 34, "dark")
        for x in (-26, 21):
            m.box(x, -10, 0, x + 5, -4, 36, "bark")
            m.box(x, -10, 0, x + 1.5, -9, 36, "wood_warm2")
        m.box(-31, -11, 34, 31, -3, 40, "bark")
        m.box(-31, -11, 38, 31, -10, 40, "wood_warm2")
        for z0, z1 in ((6, 11), (15, 13), (22, 28)):
            for i in range(-25, 25):
                z = z0 + (z1 - z0) * (i + 25) / 50.0
                m.box(i, -11, z, i + 1, -9.5, z + 4, "wood_warm2" if z0 != 15 else "bark")
        rod(m, 0, -12, 28, 35, 0.6, "steel2")
        m.box(-2, -14, 22, 2, -10, 28, "lamp_amber")
        m.box(-3, -15, 27, 3, -9, 29, "steel2")
        lights(m, (0, -13))
    elif v == 1:                                                        # a vein, cut back to the crystal
        for _ in range(24):
            t = rnd.uniform(-1, 1)
            x, z = t * 36, 22 + 11 * math.sin(t * 2.3) + rnd.uniform(-3, 3)
            line3(m, (x, 2, z), (x + rnd.uniform(-5, 5), rnd.uniform(-11, -6), z + rnd.uniform(-1, 8)), rnd.choice(("teal2", "teal_glow_dim", "teal")), r=rnd.uniform(1, 2.2))
        for x in (-24, 6, 30):
            lights(m, (x, -9))
        line3(m, (22, -11, 0), (30, -6, 24), "wood_warm2", r=0.9)       # a pick left against it
        line3(m, (24, -8, 22), (36, -6, 25), "steel2", r=1.2)
    else:                                                               # water down the face, growth beside it
        for x0, w in ((-9, 7), (3, 4)):
            for i in range(x0, x0 + w):
                for z in range(0, 43):
                    c = np.nonzero(m.g[m.sx // 2 + i, :, z])[0]
                    if len(c) and c[0] > 0:
                        m.g[m.sx // 2 + i, c[0] - 1, z] = M["liq_water" if (i * 3 + z) % 7 else "liq_lit"]
        for _ in range(26):
            x, z = rnd.choice((rnd.uniform(-40, -12), rnd.uniform(9, 40))), rnd.uniform(5, 38)
            r = rnd.uniform(2, 4.4)
            c = np.nonzero(m.g[int(m.sx // 2 + x), :, int(z)])[0]
            y = (c[0] - 14) if len(c) else 0
            m.ellipsoid((x, y - 1, z), (r, r * 0.9, 1.1), "teal_glow_dim" if rnd.random() < 0.5 else "ter_moss")
            m.ellipsoid((x, y - 0.5, z - 1.4), (r * 0.5, 1.2, 1.2), "rock_ice")
        lights(m, (-26, -9), (24, -9))
    for _ in range(9):                                                  # fallen stone at its foot
        x = rnd.uniform(-44, 44)
        if v or abs(x) > 28:
            r = rnd.uniform(2, 5)
            m.ellipsoid((x, -8, r * 0.3), (r * 1.3, r, r * 0.8), rnd.choice(("rock2", "rock1", "rock3")))
    return m


# --------------------------------------------------------------- stations


def hall_shell():
    m = model(W3, 28, 57)
    for dx in (-32, 0, 32):
        put(m, W._wall_back(), dx)
    for x0 in (-48, 41):                                                # bigger piers at its ends
        m.box(x0, -8, 0, x0 + 7, 4, 51, "gunmetal")
        m.box(x0 - 0, -9, 0, x0 + 7, -8, 8, "gunmetal2")
        m.box(x0 + 3, -9, 12, x0 + 4, -8, 42, "cyan_dim")
        for z in (9, 43):
            m.box(x0, -9, z, x0 + 7, -8, z + 3, "orange")
    m.box(-48, -7, 46, 48, 4, 53, "gunmetal2")                          # a deeper header
    m.box(-48, -8, 48, 48, -7, 51, "orange")
    m.box(-48, -7, 53, 48, 4, 54, "steel2")
    m.box(-48, -4, 54, 48, 1, 55, "gunmetal")
    m.box(-44, -2, 55, 44, 0, 56, "copper")
    return lights(m, (-44, -9), (44, -9))


def hall_green(m, rnd):
    opening(m, -39, 39, 9, 44, "gunmetal2", 7)
    frame(m, -39, 39, 9, 44, "white2", F)
    m.box(-39, F - 2, 7, 39, F + 5, 13, "wood_warm2")                   # a trough, and what climbs from it
    m.box(-39, F - 2, 11, 39, F - 1, 13, "wood_warm")
    for x in range(-36, 39, 6):
        rod(m, x, 0, 13, 43, 0.6, "wood_warm2")
    blobs = []
    for k in range(30):
        x = rnd.uniform(-36, 36)
        blobs.append(((x, rnd.uniform(-4, -1), 15 + abs(rnd.gauss(0, 11)) % 24), (rnd.uniform(3, 6.5), 3.2, rnd.uniform(2.4, 5))))
    leaves(m, blobs, 41)
    for _ in range(26):
        x, z = rnd.uniform(-36, 36), rnd.uniform(15, 36)
        m.box(x, -8, z, x + 1.4, -6.6, z + 1.4, rnd.choice(("ivory", "solar_line", "fabric_rust")))
    m.box(-37, -4, 42, 37, -2, 44, "window_dim")
    lights(m, (-24, -8), (0, -8), (24, -8))


def hall_window(m, rnd):
    opening(m, -39, 39, 11, 44, "dark", 8)
    X, Y, Z = m._grid()
    pane = (Y > 1) & (Y < 2) & (np.abs(X) < 39) & (Z > 11) & (Z < 44)
    m.fill(pane, "umbra_black2")
    q = np.hypot(X - 14, Z + 14)                                        # a world's edge across three tiles
    m.fill(pane & (q < 45), "blue2")
    m.fill(pane & (q < 45) & (q > 43.4), "vapour")
    m.fill(pane & (q < 42) & (np.sin(Z * 0.7 + np.sin(X * 0.16) * 2.2) > 0.72), "solar_line")
    m.fill(pane & (q < 41) & (np.sin(X * 0.2 + 1) + np.cos(Z * 0.33) > 1.15), "teal2")
    for _ in range(46):
        x, z = rnd.randint(-38, 37), rnd.randint(13, 43)
        if math.hypot(x - 14, z + 14) > 47:
            m.box(x, 1, z, x + 1, 2, z + 1, rnd.choice(("lamp_white", "solar_line", "solar_line")))
    m.box(-30, 1, 35, -24, 2, 36, "steel2")                             # a hauler going by
    m.box(-24, 1, 35, -22, 2, 36, "engine_dim")
    frame(m, -39, 39, 11, 44, "white2", F)
    for x in (-14, 12):
        m.box(x, -3, 11, x + 2, 2, 44, "gunmetal")
    m.box(-41, F - 3, 9, 41, F + 6, 12, "steel")                        # a sill to sit on
    m.box(-41, F - 3, 11, 41, F, 12, "white2")
    for x, w, mat in ((-33, 14, "fabric_oat"), (-6, 13, "fabric_rust"), (20, 14, "fabric_oat")):
        m.box(x, F - 2, 12, x + w, F + 3, 14, mat)
    lights(m, (-26, -8), (0, -8), (26, -8))


def hall_works(m, rnd):
    opening(m, -39, 39, 8, 44, "dark", 8)
    X, Y, Z = m._grid()
    for z, mat, r in ((38, "steel", 3), (30, "copper", 2), (13, "teal2", 2.4)):
        bar(m, -40, 40, -1, z, r, mat)
        for x in (-30, -4, 22):
            m.fill((X > x) & (X < x + 2.5) & (np.hypot(Y + 1, Z - z) < r + 1), "gunmetal")
    for x, z0, z1 in ((-22, 13, 38), (14, 13, 30)):
        rod(m, x, -1, z0, z1, 2, "copper" if x > 0 else "steel")
        ring(m, x, 22, 3, 5, -6.5, -5, "war_red")
        m.box(x - 0.7, -6.5, 18, x + 0.7, -4, 26, "war_red")
    for x in (-36, -8, 28):                                             # pumps with their dials
        m.box(x, -4, 8, x + 9, 1, 26, "gunmetal")
        m.box(x + 1, -5, 10, x + 8, -4, 13, "gunmetal2")
        ring(m, x + 4.5, 20, 0, 3.2, -5, -4, "ivory")
        line3(m, (x + 4.5, -5.4, 20), (x + 6, -5.4, 22), "war_red")
        m.box(x + 1, -5, 15, x + 2, -4, 16, "lamp_green")
        m.box(x + 3, -5, 15, x + 4, -4, 16, "lamp_amber")
    frame(m, -39, 39, 8, 44, "gunmetal", F)
    for x in range(-39, 40, 13):                                        # a rail in front, not glass
        m.box(x - 0.5, F - 2, 0, x + 0.5, F - 1, 14, "steel")
    m.box(-39, F - 2, 13, 39, F - 1, 15, "orange")
    m.box(-37, -3, 42, 37, -1, 44, "window_dim")
    lights(m, (-24, -8), (0, -8), (24, -8))


def hall_lounge(m, rnd):
    opening(m, -39, 39, 0, 42, "wood_warm2", 9)                         # an alcove: a bench, a lamp, pictures
    for x in range(-39, 39, 4):
        m.box(x, 3, 13, x + 1, 4, 42, "bark")
    m.box(-39, -5, 0, 39, 3, 9, "wood_warm2")
    m.box(-38, -6, 9, 38, 3, 12, "fabric_rust")
    for x in (-19, 0, 19):
        m.box(x - 0.5, -6, 9, x + 0.5, 3, 12, "bark2")
    for x, mat in ((-34, "fabric_oat"), (-14, "fabric_sage"), (12, "fabric_oat"), (30, "teal2")):
        m.box(x - 4, -2, 12, x + 5, 1, 19, mat)
    for x, w, h, a, b in ((-27, 15, 12, "corv_navy", "gold2"), (-5, 11, 14, "teal2", "ivory2"), (14, 16, 11, "rust2", "ochre")):
        m.box(x - 1, 1, 21, x + w + 1, 3, 23 + h, "brass")
        m.box(x, 0, 22, x + w, 2, 22 + h, a)
        X, Y, Z = m._grid()
        m.fill((Y > 0) & (Y < 1) & (np.hypot(X - x - w * 0.62, Z - 22 - h * 0.5) < h * 0.3), b)
        m.fill((Y > 0) & (Y < 1) & (X > x) & (X < x + w) & (Z > 22) & (Z < 24.5 + np.sin(X * 0.6) * 1.2), b)
    frame(m, -39, 39, 2, 42, "wood_warm", F)
    m.box(-39, F, 0, 39, F + 1, 2, "gunmetal")
    for x in (-32, 34):
        rod(m, x, -2, 34, 42, 0.6, "brass")
        m.ellipsoid((x, -2, 33), (3.6, 3, 3), "lamp_amber")
    m.box(-37, 0, 40, 37, 2, 42, "window_dim")
    lights(m, (-32, -8), (0, -8), (34, -8))


HALLS = (hall_green, hall_window, hall_works, hall_lounge)


def build_hall(v):
    m = hall_shell()
    HALLS[v](m, random.Random(200 + v))
    return m


# Walls that go in steps, on stations with round decks, are one or two tiles
# wide. h: half the opening, 11 or 26.


def step_shell(n):
    m = model(n * 32, 28, 55)
    for i in range(n):
        put(m, W._wall_back(), i * 32 - (n - 1) * 16)
    e, p = n * 16, 4 if n == 1 else 5
    for x0 in (-e, e - p):
        m.box(x0, -8, 0, x0 + p, 4, 49, "gunmetal")
        m.box(x0, -9, 0, x0 + p, -8, 7, "gunmetal2")
        m.box(x0 + p // 2, -9, 12, x0 + p // 2 + 1, -8, 40, "cyan_dim")
        m.box(x0, -9, 42, x0 + p, -8, 45, "orange")
    m.box(-e, -7, 46, e, 4, 52, "gunmetal2")
    m.box(-e, -8, 47, e, -7, 50, "orange")
    m.box(-e, -7, 52, e, 4, 53, "steel2")
    m.box(2 - e, -2, 53, e - 2, 0, 54, "copper")
    return m


def step_green(m, rnd, h):
    opening(m, -h, h, 8, 44, "gunmetal2", 7)
    frame(m, -h, h, 8, 44, "white2", F)
    m.box(-h, F - 3, 6, h, F + 5, 13, "wood_warm2")                     # a trough that stands out a little
    m.box(-h, F - 3, 11, h, F - 2, 13, "wood_warm")
    for x in range(-h + 3, h, 6):
        rod(m, x, 0, 13, 43, 0.6, "wood_warm2")
    blobs = []
    for k in range(h):
        x = rnd.uniform(-h + 2, h - 2)
        blobs.append(((x, rnd.uniform(-5, -1), 15 + abs(rnd.gauss(0, 12)) % 25), (rnd.uniform(2.6, 5), 3, rnd.uniform(2.4, 4.6))))
    for x in (-h * 0.6, h * 0.5):                                       # and over its edge
        blobs.append(((x, F - 2, 11), (3, 2, 4)))
    leaves(m, blobs, 40 + h)
    for _ in range(h):
        x, z = rnd.uniform(-h + 2, h - 3), rnd.uniform(15, 36)
        m.box(x, -8, z, x + 1.4, -6.6, z + 1.4, rnd.choice(("ivory", "solar_line", "fabric_rust")))
    m.box(2 - h, -4, 42, h - 2, -2, 44, "window_dim")


def step_window(m, rnd, h):
    X, Y, Z = m._grid()
    if h < 20:                                                          # a porthole, bolted in
        d = np.hypot(X, (Z - 27) / 1.3)                                 # taller than wide: one looks down on it
        m.fill((d < 13) & (Y < F + 3), 0)
        m.fill((d < 13) & (Y > F + 1) & (Y < F + 3), "umbra_black2")
        m.fill((d >= 11) & (d < 14) & (Y > F - 2) & (Y < F + 1), "white2")
        m.fill((d >= 13) & (d < 14) & (Y > F - 2) & (Y < F + 1), "steel")
        for k in range(8):
            a = k * math.tau / 8 + 0.39
            m.ellipsoid((12.3 * math.cos(a), F - 2, 27 + 16 * math.sin(a)), (0.9, 0.9, 0.9), "gunmetal")
        pane = (d < 11) & (Y > F + 1) & (Y < F + 2)
        q = np.hypot(X + 9, Z - 10)
        r, z0, z1 = 16, 14, 40
        m.box(-9, F - 4, 6, 9, F + 2, 8, "steel")                       # a ledge under it
    else:
        opening(m, -h, h, 11, 44, "dark", 8)
        pane = (Y > 1) & (Y < 2) & (np.abs(X) < h) & (Z > 11) & (Z < 44)
        m.fill(pane, "umbra_black2")
        q = np.hypot(X + 12, Z + 4)
        r, z0, z1 = 31, 13, 43
    m.fill(pane & (q < r), "blue2")
    m.fill(pane & (q < r) & (q > r - 1.6), "vapour")
    m.fill(pane & (q < r - 3) & (np.sin(Z * 0.7 + np.sin(X * 0.2) * 2) > 0.7), "solar_line")
    m.fill(pane & (q < r - 3) & (np.sin(X * 0.3 + 1) + np.cos(Z * 0.4) > 1.2), "teal2")
    y0 = F + 1 if h < 20 else 1
    i0 = m.sy // 2 + y0
    for _ in range(h * 2):
        x, z = rnd.randint(-h, h - 1), rnd.randint(z0, z1 - 1)
        if m.g[m.sx // 2 + x, i0, z] == M["umbra_black2"]:
            m.box(x, y0, z, x + 1, y0 + 1, z + 1, rnd.choice(("lamp_white", "solar_line")))
    if h >= 20:
        frame(m, -h, h, 11, 44, "white2", F)
        m.box(-1, -3, 11, 1, 2, 44, "gunmetal")
        m.box(-h - 2, F - 3, 9, h + 2, F + 6, 12, "steel")              # a sill to sit on
        for x, mat in ((-h + 3, "fabric_oat"), (h - 17, "fabric_rust")):
            m.box(x, F - 2, 12, x + 14, F + 3, 14, mat)


def step_works(m, rnd, h):
    opening(m, -h, h, 8, 44, "dark", 8)
    X, Y, Z = m._grid()
    for z, mat, r in ((38, "steel", 2.6), (31, "copper", 1.8)):
        bar(m, -h - 1, h + 1, -1, z, r, mat)
        for x in range(-h + 5, h, 14):
            m.fill((X > x) & (X < x + 2) & (np.hypot(Y + 1, Z - z) < r + 1), "gunmetal")
    for x in ((4,) if h < 20 else (-6, 19)):                            # a riser and its wheel
        rod(m, x, -1, 8, 31, 1.8, "copper")
        ring(m, x, 22, 2.6, 4.6, -6.5, -5, "war_red")
        m.box(x - 0.7, -6.5, 18, x + 0.7, -4, 26, "war_red")
    for x in ((-9,) if h < 20 else (-22, 4)):                           # a pump with its dial
        m.box(x, -4, 8, x + 9, 1, 27, "gunmetal")
        m.box(x + 1, -5, 10, x + 8, -4, 13, "gunmetal2")
        ring(m, x + 4.5, 21, 0, 3.2, -5, -4, "ivory")
        line3(m, (x + 4.5, -5.4, 21), (x + 6, -5.4, 23), "war_red")
        m.box(x + 1, -5, 15, x + 2, -4, 16, "lamp_green")
        m.box(x + 3, -5, 15, x + 4, -4, 16, "lamp_amber")
    frame(m, -h, h, 8, 44, "gunmetal", F)
    m.box(2 - h, -3, 42, h - 2, -1, 44, "window_dim")


def step_seat(m, rnd, h):
    opening(m, -h, h, 0, 42, "wood_warm2", 9)
    for x in range(-h, h, 4):
        m.box(x, 3, 13, x + 1, 4, 42, "bark")
    m.box(-h, -5, 0, h, 3, 9, "wood_warm2")
    m.box(1 - h, -6, 9, h - 1, 3, 12, "fabric_rust")
    for x, mat in (((-4, "fabric_oat"),) if h < 20 else ((-19, "fabric_oat"), (-3, "fabric_sage"), (18, "teal2"))):
        m.box(x - 4, -2, 12, x + 5, 1, 19, mat)
    X, Y, Z = m._grid()
    for x, w, t, a, b in (((-9, 11, 11, "corv_navy", "gold2"),) if h < 20 else ((-21, 14, 12, "teal2", "ivory2"), (-2, 11, 14, "rust2", "ochre"))):
        m.box(x - 1, 1, 21, x + w + 1, 3, 23 + t, "brass")
        m.box(x, 0, 22, x + w, 2, 22 + t, a)
        m.fill((Y > 0) & (Y < 1) & (np.hypot(X - x - w * 0.6, Z - 22 - t * 0.55) < t * 0.28), b)
        m.fill((Y > 0) & (Y < 1) & (X > x) & (X < x + w) & (Z > 22) & (Z < 24.5 + np.sin(X * 0.6) * 1.2), b)
    frame(m, -h, h, 2, 42, "wood_warm", F)
    m.box(-h, F, 0, h, F + 1, 2, "gunmetal")
    rod(m, h - 5, -2, 34, 42, 0.6, "brass")
    m.ellipsoid((h - 5, -2, 33), (3.2, 3, 3), "lamp_amber")
    m.box(2 - h, 0, 40, h - 2, 2, 42, "window_dim")


def step_stores(m, rnd, h):
    """Shelves behind a half open shutter: what a deck needs to hand."""
    opening(m, -h, h, 4, 44, "gunmetal2", 9)
    for z in (4, 16, 28):
        m.box(-h, -4, z, h, 3, z + 1, "steel")
        x = 1 - h
        while x < h - 4:
            w = min(rnd.randint(4, 8), h - 1 - x)
            t = rnd.randint(5, 9)
            mat = rnd.choice(("ochre", "teal2", "rust2", "ivory2", "steel2", "wood_warm"))
            if rnd.random() < 0.3:                                      # a bottle
                rod(m, x + 2, -1, z + 1, z + t + 1, 1.8, mat)
                m.box(x + 1, -2, z + t + 1, x + 3, 0, z + t + 2, "steel")
            else:
                m.box(x, -3, z + 1, x + w, 2, z + 1 + t, mat)
                m.box(x, -3.9, z + t - 1, x + w, -3, z + t, "gunmetal")
                m.box(x + 1, -4, z + 2, x + 3, -3, z + 4, "ivory")
            x += w + 1
    for z in range(39, 45):                                             # the shutter, rolled up
        m.box(-h, -5 if z % 2 else -4, z, h, -2, z + 1, "steel2" if z % 2 else "gunmetal")
    m.box(-h, -6, 38, h, -3, 39, "orange")
    frame(m, -h, h, 4, 44, "gunmetal", F)
    m.box(-h, 1, 36, h, 2, 37, "lamp_amber")


STEPS = (step_green, step_window, step_works, step_seat, step_stores)


def build_step(v, n):
    m = step_shell(n)
    STEPS[v](m, random.Random(400 + v * 7 + n), 11 if n == 1 else 26)
    return lights(m, *(((0, -8),) if n == 1 else ((-16, -8), (16, -8))))


def slanted(build, n, way):
    """The same piece on a slant: every column of it moved back as far as it
    lies along the wall, one tile over its n tiles. way: 1 back to the east."""
    src = build()
    m = model(n * 32, 28 + 32, src.sz)
    i0 = (m.sx - src.sx) // 2
    for i in range(src.sx):
        x = i + i0 - m.sx // 2 + 0.5
        dy = int(round(way * x / n + (16 if m.sy >= src.sy + 32 else 0) - 0.5)) if 0 <= i + i0 < m.sx else None
        if dy is not None:
            dy = max(0, min(m.sy - src.sy, dy))
            m.g[i + i0, dy:dy + src.sy, :src.sz] = src.g[i]
    return m


def plain_step(n):
    m = model(n * 32, 28, 50)
    for i in range(n):
        put(m, W._wall_back(), i * 32 - (n - 1) * 16)
    return m


def build_site_hall(st, v):
    """A mission site's bay on the 24 high wall some hand-drawn sites have."""
    m = hall_shell()
    rnd = random.Random(300 + v)
    BAYS[st][v](m, rnd)
    if st == "ds":
        stains(m, rnd, 40, -46, 46, 12, 50, ("rust_streak", "grime", "rusty"))
    return m


# ------------------------------------------- what stands outside the rooms


def slab(m, x0, y0, x1, y1, z0, z1, mat, trim, seam="dark"):
    """A hull block: a trimmed lid, seams across it, a lit foot."""
    m.box(x0, y0, z0, x1, y1, z1, mat)
    m.box(x0, y0, z1 - 2, x1, y0 + 1, z1, trim)
    m.box(x0, y0, z1 - 1, x0 + 1, y1, z1, trim)
    m.box(x1 - 1, y0, z1 - 1, x1, y1, z1, trim)
    for x in np.arange(x0 + 14, x1 - 6, 16):
        m.box(x, y0, z0, x + 1, y1, z1, seam)


def fan(m, x, y, z, r, rim, blade):
    X, Y, Z = m._grid()
    q = np.hypot(X - x, Y - y)
    m.fill((q < r + 2) & (Z > z) & (Z < z + 4), rim)
    m.fill((q < r) & (Z > z + 1) & (Z < z + 4), 0)
    m.fill((q < r) & (Z > z + 1) & (Z < z + 2), "dark")
    a = np.arctan2(Y - y, X - x)
    m.fill((q < r) & (np.cos(a * 5 + q * 0.12) > 0.35) & (Z > z + 2) & (Z < z + 3), blade)
    m.fill((q < 2.6) & (Z > z + 2) & (Z < z + 4), rim)


def tank(m, x, y, z, h, r, mat, band):
    X, Y, Z = m._grid()
    q = np.hypot(X - x, Y - y)
    m.fill((q < r) & (Z > z) & (Z < z + h), mat)
    m.fill((q < r - 2) & (Z > z + h) & (Z < z + h + 2), mat)
    for zz in (z + 2, z + h * 0.6):
        m.fill((q < r + 1) & (Z > zz) & (Z < zz + 2), band)
    m.fill((q < 3) & (Z > z + h) & (Z < z + h + 4), "gunmetal")


def boulders(m, rnd, n, mats, r0=5, r1=13):
    for _ in range(n):
        x, y, r = rnd.uniform(-34, 34), rnd.uniform(-18, 18), rnd.uniform(r0, r1)
        m.ellipsoid((x, y, r * 0.3), (min(r * 1.3, 46 - abs(x)), min(r, 30 - abs(y)), r * 0.85), rnd.choice(mats))


def hulk_ds(m, v, rnd):
    slab(m, -44, -26, 44, 26, 0, 7, "gunmetal2", "steel2")
    if v == 0:                                                          # a split tank among its pipes
        X, Y, Z = m._grid()
        for r, mat in ((13, "steel2"), (11, 0)):
            m.fill((np.hypot(Y - 4, Z - 17) < r) & (np.abs(X) < 34 - (mat == 0) * 2), mat)
        for x in (-30, -12, 10, 28):
            m.fill((np.hypot(Y - 4, Z - 17) < 14.5) & (np.hypot(Y - 4, Z - 17) > 11) & (np.abs(X - x) < 1.5), "rusty")
        for i in range(-10, 9):                                         # where it burst
            w = 7 - abs(i) * 0.4 + rnd.uniform(-1.5, 1.5)
            m.fill((np.abs(X - i) < 0.6) & (np.abs(Y + 1 - i * 0.3) < w) & (Z > 19), 0)
        for z, y, mat in ((9, -16, "copper"), (9, -21, "rusty")):
            bar(m, -42, 42, y, z, 2.2, mat)
        m.box(34, -20, 7, 40, -14, 16, "gunmetal")
        m.box(35, -21, 11, 39, -20, 15, "lamp_red")
    elif v == 1:                                                        # radiator fins, some torn away
        for k in range(17):
            if k in (6, 7, 12):
                continue
            x = -40 + k * 5
            m.box(x, -20, 7, x + 2, 20, 21 - (k % 5 == 3) * 6, "ore_grey" if k % 4 else "rusty")
            m.box(x, -20, 20, x + 2, 20, 21, "steel2")
        for y in (-22, 20):
            m.box(-42, y, 7, 42, y + 3, 12, "war_red2" if y < 0 else "gunmetal")
    else:                                                               # a dead aerial dish
        rod(m, -16, 0, 7, 12, 9, "gunmetal")
        X, Y, Z = m._grid()
        q = np.hypot(X + 16, Y)
        bowl = 12 + q * q * 0.022
        m.fill((q < 23) & (Z > bowl) & (Z < bowl + 2), "ivory2")
        m.fill((q < 23) & (q > 21.4) & (Z > bowl) & (Z < bowl + 3), "rusty")
        line3(m, (-16, 0, 13), (-12, -3, 33), "steel2", r=1.0)
        m.box(-14, -5, 32, -10, -1, 35, "lamp_red_dim")
        slab(m, 14, -18, 40, 16, 7, 16, "gunmetal", "orange2")
        fan(m, 27, 0, 15, 9, "steel2", "ore_grey")
    stains(m, rnd, 40, -44, 43, 6, 26, ("rusty", "rust_streak", "grime"))


def hulk_fc(m, v, rnd):
    slab(m, -44, -26, 44, 26, 0, 7, "hdeck", "white2", "gunmetal")
    m.box(-42, -27, 2, 42, -26, 4, "cyan_dim")
    if v == 0:                                                          # two big coolers
        slab(m, -42, -20, 42, 22, 7, 20, "white2", "orange", "hdeck")
        for x in (-21, 21):
            fan(m, x, 1, 19, 15, "gunmetal", "steel")
        for z in (10, 13, 16):
            m.box(-38, -21, z, 38, -20, z + 1, "gunmetal2")
    elif v == 1:                                                        # a roof light over some lab
        m.box(-38, -18, 7, 38, 20, 12, "white2")
        m.box(-35, -15, 9, 35, 17, 13, "liq_coolant")
        for x in range(-35, 36, 14):
            m.box(x, -16, 9, x + 2, 18, 15, "white")
        m.box(-35, 0, 12, 35, 2, 15, "white")
        for _ in range(12):
            x, y = rnd.randint(-33, 31), rnd.randint(-13, 14)
            m.box(x, y, 12, x + 3, y + 1, 13, "helix_glow")
    else:                                                               # tanks and their manifold
        for x, r in ((-29, 12), (0, 14), (28, 11)):
            tank(m, x, 6, 7, 17, r, "white2", "orange" if r == 14 else "helix_cyan")
        for y, mat in ((-14, "copper"), (-20, "steel")):
            bar(m, -42, 42, y, 11, 2.2, mat)
        for x in (-29, 0, 28):
            m.box(x - 1.5, -14, 10, x + 1.5, -4, 13, "steel")


def hulk_bk(m, v, rnd):
    earth = ("ter_dirt2", "ter_soil", "bark2", "ter_gravel")
    if v == 0:                                                          # a concrete cap with a slit in it
        boulders(m, rnd, 7, earth, 6, 10)
        slab(m, -34, -20, 34, 20, 0, 18, "ter_conc2", "ter_conc")
        slab(m, -28, -15, 28, 15, 18, 25, "ter_conc2", "ter_conc")
        m.box(-22, -16, 19, 22, -12, 22, "dark")
        for x in (-20, 14):
            m.box(x, -21, 6, x + 6, -20, 12, "olive2")
        tank(m, 16, 4, 25, 5, 5, "olive", "gunmetal")
        m.box(-18, 0, 25, -6, 10, 29, "olive2")
    elif v == 1:                                                        # a gun pit under netting
        for a in range(18):
            q = a * math.tau / 18
            for z in range(3):
                m.ellipsoid((32 * math.cos(q + z * 0.17), 19 * math.sin(q + z * 0.17), 3 + z * 4.4), (6, 5, 3), "fabric_oat2" if (a + z) % 3 else "ter_path")
        m.box(-9, -6, 0, 9, 8, 9, "olive2")
        rod(m, 0, 1, 9, 14, 6, "gunmetal")
        for x in (-3, 3):
            line3(m, (x, 0, 13), (x + 2, -24, 21), "war_gun", r=1.7)
        for x in (-22, 17):
            m.box(x, 2, 0, x + 8, 10, 7, "olive")
            m.box(x, 2, 6, x + 8, 10, 8, "bark2")
    else:                                                               # a dead tree in stones
        boulders(m, rnd, 15, earth, 5, 12)
        line3(m, (-4, 2, 4), (2, 0, 26), "bark", r=3.6)
        for a, b in (((2, 0, 24), (20, -6, 38)), ((1, 0, 20), (-20, 4, 36)), ((12, -3, 32), (28, 6, 36)), ((-10, 2, 28), (-16, -10, 38))):
            line3(m, a, b, "bark2", r=1.7)
        for k in range(8):
            a = k * 0.8
            line3(m, (-3, 2, 6), (-3 + 26 * math.cos(a), 2 + 17 * math.sin(a), 3), "bark", r=1.6)


def hulk_op(m, v, rnd):
    boulders(m, rnd, 6, ("rock2", "rock1", "ter_dirt2"), 5, 9)
    if v == 0:                                                          # panels turned to the sun
        for y in (-13, 11):
            for x in (-28, 1, 30):
                m.box(x - 1, y, 0, x + 1, y + 2, 12, "steel2")
                for k in range(18):
                    m.box(x - 13, y - 9 + k, 8 + k * 0.45, x + 13, y - 8 + k, 10 + k * 0.45, "solar" if k % 6 else "solar_line")
                for g in (-13, -4, 4, 12):
                    for k in range(18):
                        m.box(x + g, y - 9 + k, 9 + k * 0.45, x + g + 1, y - 8 + k, 10 + k * 0.45, "steel2")
    elif v == 1:                                                        # silos on a frame
        slab(m, -42, -22, 42, 22, 0, 6, "hdeck2", "ochre2")
        for x, mat in ((-28, "ochre2"), (0, "hdeck2"), (28, "ochre2")):
            tank(m, x, 3, 6, 24, 12.5, mat, "steel2")
            m.box(x - 1, -11, 12, x + 1, -9, 26, "lamp_amber")
        bar(m, -40, 40, 3, 34, 2, "copper")
        bar(m, -42, 42, -17, 9, 2.4, "pipe")
    else:                                                               # a drill head over its hole
        slab(m, -26, -20, 26, 20, 0, 6, "gunmetal2", "hazard")
        for x, y in ((-20, -14), (20, -14), (-20, 14), (20, 14)):
            line3(m, (x, y, 6), (x * 0.25, y * 0.25, 37), "ochre2", r=1.7)
            line3(m, (x, y, 8), (-x * 0.6, y * 0.6, 24), "steel2", r=0.8)
        rod(m, 0, 0, 6, 34, 4, "gunmetal")
        for z in range(8, 32, 5):
            rod(m, 0, 0, z, z + 2, 6, "steel")
        m.box(-7, -6, 34, 7, 6, 39, "ochre2")
        m.box(-2, -7, 35, 2, -6, 38, "lamp_amber")


def hulk_cv(m, v, rnd):
    boulders(m, rnd, 12, ("rock3", "rock2", "ter_basalt"), 6, 13)
    if v == 0:                                                          # a burst of crystal
        for _ in range(17):
            a, l = rnd.uniform(0, math.tau), rnd.uniform(12, 30)
            x, y = rnd.uniform(-13, 13), rnd.uniform(-8, 8)
            line3(m, (x, y, 4), (x + math.cos(a) * l * 0.6, y + math.sin(a) * l * 0.4, 5 + l), rnd.choice(("teal2", "teal_glow_dim", "teal", "teal2")), r=rnd.uniform(1.6, 3.6))
    elif v == 1:                                                        # stalagmites
        for _ in range(15):
            x, y, h, r = rnd.uniform(-34, 34), rnd.uniform(-17, 17), rnd.uniform(14, 36), rnd.uniform(4, 8)
            for k in range(int(h)):
                m.cylinder((x, y, 2 + k), r * (1 - k / h) ** 1.2 + 0.7, 1, "z", ("rock3", "rock2", "ter_basalt", "rock1")[k // 5 % 4])
    else:                                                               # a stand of giant caps
        for _ in range(9):
            x, y, h, r = rnd.uniform(-30, 30), rnd.uniform(-14, 14), rnd.uniform(9, 26), rnd.uniform(6, 12)
            rod(m, x, y, 2, h, r * 0.24, "rock_ice")
            m.ellipsoid((x, y, h), (r, r * 0.9, r * 0.36), "teal2")
            m.ellipsoid((x, y, h + 1.6), (r * 0.72, r * 0.62, r * 0.28), "teal_glow_dim")


HULKS = {"ds": hulk_ds, "fc": hulk_fc, "bk": hulk_bk, "op": hulk_op, "cv": hulk_cv}


def build_hulk(st, v):
    m = model(W3, 64, 42)
    HULKS[st](m, v, random.Random(ord(st[0]) * 13 + v))
    return m


def suf(v):
    return "_v%d" % (v + 1) if v else ""


MODELS = {}
for _st in LOOK:
    for _v in range(3):
        MODELS["vx_sw_%s_bay%s" % (_st, suf(_v))] = lambda s=_st, v=_v: build_bay(s, v)
        MODELS["vx_sw_%s_crown%s" % (_st, suf(_v))] = lambda s=_st, v=_v: build_crown(s, v)
for _v in range(3):
    MODELS["vx_sw_cv_bay" + suf(_v)] = lambda v=_v: build_cave_bay(v)
_HALL = {"vx_sw_hall_bay" + suf(_v): (lambda v=_v: build_hall(v)) for _v in range(4)}
for _w, _t in (("pair", 2), ("nook", 1)):
    for _v in range(5):
        _HALL["vx_sw_hall_%s%s" % (_w, suf(_v))] = lambda v=_v, n=_t: build_step(v, n)
for _w, _t in (("pair", 2), ("nook", 1)):
    for _way, _d in (("e", 1), ("w", -1)):
        _HALL["vx_sw_hall_%s_plain_%s" % (_w, _way)] = lambda n=_t, d=_d: slanted(lambda: plain_step(n), n, d)
        for _v in range(5):
            _HALL["vx_sw_hall_%s%s_%s" % (_w, suf(_v), _way)] = lambda v=_v, n=_t, d=_d: slanted(lambda: build_step(v, n), n, d)
for _n in _HALL:
    MODELS[_n] = _HALL[_n]
    MODELS[_n + "_white"] = I.whiten(MODELS[_n], {"umbra_black": "ivory2"})
    for _kit, _swap in I.REGION_KITS.items():
        if _kit != "hive" or "bay" in _n:                               # the Vharr have walls of their own
            MODELS["%s_%s" % (_n, _kit)] = I.recolour(MODELS[_n], _swap)
for _st in ("ds", "fc"):
    for _v in range(3):
        _n = "vx_sw_%s_hall%s" % (_st, suf(_v))
        MODELS[_n] = lambda s=_st, v=_v: build_site_hall(s, v)
        MODELS[_n + "_white"] = I.whiten(MODELS[_n], {"umbra_black": "ivory2"})
for _st in HULKS:
    for _v in range(3):
        MODELS["vx_sw_%s_hulk%s" % (_st, suf(_v))] = lambda s=_st, v=_v: build_hulk(s, v)
MODELS = {_n: W.roomy(_b) for _n, _b in MODELS.items()}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in MODELS:
        if want and not any(n == a or n.startswith("vx_sw_" + a) for a in want):
            continue
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
