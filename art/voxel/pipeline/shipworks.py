"""Galaxy at Large: SHIPWORKS SHOWROOM kit (stations/showroom.gd, stage 4c).
The Shipworks floor as physical showrooms: real parts on warm timber
benches instead of holograms over pedestals. Same fine voxels, axes and
livery rules as showroom.py (vx_sh_*); only the ship guns are coarse.

Run from the repo root:
    python3 art/voxel/pipeline/shipworks.py [names...] [--fast]

Fittings (the game stands an item on them):
vx_sh_stand         timber workbench, one part lies on its mat (STAND_BED up).
vx_sh_pad           round drone pad with a hazard rim and amber lamps (PAD_BED).
vx_sh_model_table   timber table with a square of regolith for a scale model
                    of a base module or a hauler (TABLE_BED).
vx_sh_turntable     lit turntable for a painted ship model (TURN_BED).
vx_sh_dais          low timber platform for a piece of furniture (DAIS_BED).
vx_sh_bot_dock      charging dock a companion bot stands on (DOCK_BED).
Back walls, 32 wide (mezzanine shops only, they face the camera):
vx_sh_parts_wall    pegboard of tools over shelves of parts and bins.
vx_sh_shell_wall    racked missiles and shells (Ordnance Depot).
vx_sh_paint_wall    shelves of paint cans in every colour.
Displays that are the item themselves:
vx_sh_easel         a blueprint on a drafting easel.
vx_sh_missiles      three missiles in a cradle.
vx_sh_flares        an open box of flare cartridges.
vx_sh_chips         a glass-topped case of bot chips.
vx_sh_part_*        a ship part each: laser, tractor, range, cargo, engine,
                    refine, droneTech, fleetPower, fuel, reactor, cooling,
                    aux, cutter (the handheld mining beam).
Stage 4d, the concourse:
vx_sh_berth         a ship cradle on a deck plate, clamps and guide lamps
                    (BERTH_BED), for the hulls at the yard.
vx_sh_directory     the ship directory: a lit star chart on a timber stand.
vx_sh_job_wall      back wall: a corkboard of pinned contracts.
vx_sh_stash_wall    back wall: the Back Room's shelves of unmarked goods.
vx_sh_brief_desk    contract desk: a map under a lamp, folders and a mug.
vx_sh_stash_table   the fence's table: scales, wrapped parcels, a lantern.
vx_sh_sgun_*        a ship gun each: laser, cannon, scatter, rail, distort.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from finer import K, KL  # noqa: E402
from finer import V as F  # noqa: E402
from showroom import crate, dark, header, plate, shelf, wall  # noqa: E402
from street import text  # noqa: E402

STAND_BED = 7
PAD_BED = 2
TABLE_BED = 7
TURN_BED = 4
DAIS_BED = 2
DOCK_BED = 2
BERTH_BED = 4
TAU = math.tau


# -------------------------------------------------------------- fittings


def ring(m):
    X, Y = K.xy(m)
    return np.hypot(X, Y), np.mod(np.arctan2(Y, X) / TAU, 1)


def _legs(m, xs, ys, z1, mat="wood_warm2", w=2.0):
    for x in xs:
        for y in ys:
            m.block(x, y, 0, x + w, y + w, z1, mat, 0.4)
            m.box(x - 0.2, y - 0.2, 0, x + w + 0.2, y + w + 0.2, 0.8, "gunmetal2")


def _planks(m, x0, y0, x1, y1, z0, z1, step, a="wood_warm", b="wood_warm2"):
    """A plank top: boards along x with a dark joint, butt joints staggered."""
    m.box(x0, y0, z0, x1, y1, z1, a)
    k = 0
    for y in np.arange(y0, y1 - 0.1, step):
        m.box(x0, y, z1 - 0.5, x1, y + 0.4, z1, b, only_solid=True)
        x = x0 + (5 + k * 7) % 13
        while x < x1:
            m.box(x, y, z1 - 0.5, x + 0.4, y + step, z1, b, only_solid=True)
            x += 13
        k += 1


def build_stand():
    """Workbench: a plank top with a cutting mat, vice, parts tray below."""
    m = F.Model(18, 15, STAND_BED + 1)
    m.soft = False
    L = KL.Lights()
    _legs(m, (-8.5, 6.5), (-6.5, 4.5), 5.5)
    m.box(-7.5, -4, 1.2, 7.5, 5, 1.9, "wood_warm2")
    crate(m, -6, -3, 1.9, -1, 2, 4.2, "steel2", 3)
    crate(m, 0.6, -3.4, 1.9, 5.6, 1, 3.8, "ochre", 4)
    m.box(-8, -6, 4.6, 8, 6, 5.4, "wood_warm2")
    _planks(m, -9, -7, 9, 7, 5.4, STAND_BED, 2.8)
    m.box(-9, -7.4, 5.4, 9, -6.9, 6.2, "orange")
    m.box(-9, -7.4, 6.2, 9, -6.9, 6.5, "orange2")
    m.block(-7, -5, 6.4, 7, 5, STAND_BED, "corv_navy2", 0.6)               # the mat, ruled
    for x in np.arange(-6, 7, 2):
        m.box(x, -4.6, 6.5, x + 0.4, 4.6, STAND_BED, "corv_navy", only_solid=True)
    for y in np.arange(-4, 5, 2):
        m.box(-6.6, y, 6.5, 6.6, y + 0.4, STAND_BED, "corv_navy", only_solid=True)
    m.bar((-8.2, -3, 7.2), (-8.2, 2, 7.2), 0.3, "bare_metal")               # a spanner, a screw tin
    m.dot(-8.2, 2.2, 7.2, "bare_metal", 0.6)
    m.cylinder((8, 4.4, 7), 0.7, 0.9, "z", "copper")
    plate(m, 0, -7.6, 5.4, 4)
    L.add(m, 0.5, -7, 5, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_pad():
    """Drone pad: a bevelled disc, hazard rim, a landing cross, sunk lamps."""
    m = F.Model(28, 28, PAD_BED + 1)
    m.soft = False
    L = KL.Lights()
    r, a = ring(m)
    X, Y = K.xy(m)
    m.col(r < 13.8, 0, 1, "gunmetal2")
    m.col(r < 13.2, 1, 1.5, "steel")
    m.col(r < 12.6, 1.5, PAD_BED, "steel2")
    m.col((r < 12.6) & (r > 11.2), 1.5, PAD_BED, "hazard")
    m.col((r < 12.6) & (r > 11.2) & (np.mod(a * 36 + r * 0.25, 1) < 0.5), 1.5, PAD_BED, "hazard_k")
    m.col((r < 10.9) & (np.mod(X + 40, 2) < 0.5) & (np.mod(Y + 40, 2) < 0.5), 1.5, PAD_BED, "gunmetal")
    m.col((r < 8.8) & (r > 8.0), 1.5, PAD_BED, "orange")
    for k in range(4):
        m.col((np.abs(np.mod(a * 4 - k + 0.5, 4) - 0.5) < 0.05) & (r > 3.8) & (r < 11), 1.5, PAD_BED, "stencil")
    m.col(r < 3.4, 1.5, PAD_BED, "gunmetal")
    m.col((r < 3.4) & (r > 2.9), 1.5, PAD_BED, "orange2")
    m.col(r < 1.0, 1.5, PAD_BED, "dark")
    for k in range(6):
        t = TAU / 12 + k * TAU / 6
        x, y = 10.2 * math.cos(t), 10.2 * math.sin(t)
        m.cylinder((x, y, 1.5), 1.0, 0.8, "z", "gunmetal")
        L.add(m, x, y, 1, "lamp_amber")
        m.cylinder((x, y, 1.6), 0.6, 0.9, "z", "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_model_table():
    """A model maker's table: a tray of regolith with craters, a track, tiny
    flags, brushes in a cup."""
    m = F.Model(30, 25, TABLE_BED + 3)
    m.soft = False
    L = KL.Lights()
    _legs(m, (-14, 12), (-11, 9), 5)
    m.box(-13, -10, 4, 13, 10, 5, "wood_warm2")
    m.box(-15, -12, 5, 15, 12, TABLE_BED, "wood_warm")
    m.box(-15, -12.4, 5, 15, -11.9, 5.8, "orange")
    for (x0, y0, x1, y1) in ((-15, -12, 15, -10.6), (-15, 10.6, 15, 12), (-15, -12, -13.6, 12), (13.6, -12, 15, 12)):
        m.block(x0, y0, 6, x1, y1, TABLE_BED + 0.5, "wood_warm2", 0.3)
    X, Y = K.xy(m)
    bed = K.rect_mask(m, -13.6, -10.6, 13.6, 10.6)
    m.col(bed, 6, TABLE_BED, "ter_sand")
    rnd = random.Random(3)
    for _ in range(11):                                                      # craters: a lip and a sunk floor
        cx, cy, r0 = rnd.uniform(-11.5, 11.5), rnd.uniform(-8.5, 8.5), rnd.uniform(1.0, 2.6)
        d = np.hypot(X - cx, Y - cy)
        m.col(bed & (d < r0) & (d > r0 - 0.6), TABLE_BED, TABLE_BED + 0.4, "ter_rego1")
        m.col(bed & (d < r0 - 0.6), 6.4, TABLE_BED + 0.5, 0)
        m.col(bed & (d < r0 - 0.6), 6, 6.5, "ter_path")
    for q in (-0.7, 0.7):                                                     # a rover track
        t = np.abs(Y - 3 * np.sin(X * 0.3) - q)
        m.col(bed & (t < 0.3) & (np.mod(X + 40, 1) < 0.5), 6.5, TABLE_BED, "ter_path", only_solid=True)
    for _ in range(16):
        m.dot(rnd.uniform(-12.5, 12.5), rnd.uniform(-9.5, 9.5), TABLE_BED + 0.1, "ter_gravel", rnd.uniform(0.4, 0.8))
    for x, y in ((-11, 8), (11, -8)):
        m.bar((x, y, 7), (x, y, 9.2), 0.25, "bare_metal")
        m.box(x, y, 8.4, x + 1.6, y + 0.4, 9.3, "war_red")
    for x in (-14.5, 14.5):
        L.add(m, x, -11.5, TABLE_BED, "lamp_amber")
    plate(m, 0, -12.5, 5, 6)
    L.finish(m, beacon=False)
    return m


def build_turntable():
    """The disc wears the scheme on show: the game draws it with that
    scheme's tint slot, so its rings are the paint and its trim."""
    m = F.Model(28, 28, TURN_BED + 3)
    m.soft = False
    L = KL.Lights()
    r, a = ring(m)
    m.col(r < 12.4, 0, 0.6, "dark")
    m.col(r < 12.8, 0.6, 1.2, "gunmetal2")
    m.col(r < 12.0, 1.2, 3, "wood_warm")
    m.col((r < 12.0) & (r > 11.4) & (np.mod(a * 40, 1) < 0.2), 1.2, 3, "wood_warm2")
    m.col((r < 12.2) & (r > 11.4), 2.5, 3, "lamp_amber")
    m.col(r < 11.2, 3, TURN_BED, "orange")
    m.col((r < 8.0) & (r > 6.4), 3.5, TURN_BED, "orange2")
    m.col(r < 6.4, 3.5, TURN_BED, "ivory")
    m.col((r < 11.0) & (r > 10.6), 3.5, TURN_BED, "orange2")
    m.col((r < 6.0) & (r > 5.6), 3.5, TURN_BED, "ivory2")
    m.col((r < 10.4) & (r > 8.4) & (np.mod(a * 24, 1) < 0.08), 3.5, TURN_BED, "orange2")
    X, Y, Z = m._grid()
    for cx, mat in ((-5.5, "orange"), (5.5, "orange2")):                    # its two open tins, a brush across one
        c = np.hypot(X - cx, Y + 11.4)
        m.fill((c < 2.3) & (Z < 5), "bare_metal")
        m.fill((c < 2.4) & (Z > 1.2) & (Z < 4), mat)
        m.fill((c < 2.4) & (Z > 4.6) & (Z < 5.2), "steel2")
        m.fill((c < 1.7) & (Z > 4.2) & (Z < 6), 0)
        m.fill((c < 1.7) & (Z > 4) & (Z < 4.6), mat)
        m.box(cx - 1.6, -13.8, 2, cx + 1, -13.2, 3.2, "stencil", only_solid=True)
        for q in range(2):
            m.bar((cx - 1 + q * 1.5, -13.6, 4), (cx - 1.1 + q * 1.5, -13.7, 2.6 - q), 0.35, mat)
    m.bar((-8.4, -12.6, 5.6), (-3, -10.6, 5.6), 0.35, "wood_warm")
    m.block(-3.4, -11, 5.2, -1.6, -10, 5.9, "bark2", 0.2)
    m.box(-2, -12.8, 1, 2, -12, 2, "lamp_amber")
    L.add(m, 0.5, -11.8, 2, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_dais():
    """A low planked stage with a brass edge and a lit riser."""
    m = F.Model(32, 23, DAIS_BED + 1)
    m.soft = False
    m.box(-15.5, -10.5, 0, 15.5, 10.5, 1, "gunmetal2")
    m.box(-15.5, -10.9, 0.4, 15.5, -10.4, 0.9, "lamp_amber")
    _planks(m, -16, -11, 16, 11, 1, DAIS_BED, 2.4)
    for (x0, y0, x1, y1) in ((-16, -11, 16, -10.4), (-16, 10.4, 16, 11), (-16, -11, -15.4, 11), (15.4, -11, 16, 11)):
        m.box(x0, y0, 1.4, x1, y1, DAIS_BED, "corv_gold2")
    for x in (-14.6, 14.2):
        for y in (-9.6, 9.2):
            m.box(x, y, 1.5, x + 0.5, y + 0.5, DAIS_BED, "dark")
    L = KL.Lights()
    L.add(m, 0.5, -10.5, 0, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_bot_dock():
    """Charging dock: a lit pad, floor contacts, an arch with status lamps
    and a coiled lead."""
    m = F.Model(20, 20, 17)
    m.soft = False
    L = KL.Lights()
    r, a = ring(m)
    m.col(r < 9.4, 0, 0.6, "dark")
    m.col(r < 9.7, 0.6, 1.2, "gunmetal2")
    m.col(r < 9.0, 1.2, DOCK_BED, "white2")
    m.col((r < 8.8) & (r > 7.6), 1.5, DOCK_BED, "orange")
    m.col((r < 7.2) & (r > 6.8), 1.5, DOCK_BED, "steel")
    m.col((r < 6.4) & (np.mod(a * 12, 1) < 0.1) & (r > 3.4), 1.5, DOCK_BED, "steel")
    m.col(r < 3.0, 1.5, DOCK_BED, "gunmetal")
    m.col(r < 2.4, 1.5, DOCK_BED, "lamp_amber")
    m.col((r < 2.4) & (np.mod(a * 3, 1) < 0.2), 1.5, DOCK_BED, "gunmetal")
    for px in (-8, 6):
        m.block(px, 6.5, 0, px + 2, 9.4, 14, "white2", 0.4)
        m.box(px, 6.2, 4.5, px + 2, 9.5, 6.5, "orange")
        m.box(px + 0.6, 6.2, 8, px + 1.4, 6.8, 12, "gunmetal")
        for k in range(4):
            m.box(px + 0.7, 6, 8.3 + k * 0.9, px + 1.3, 6.5, 8.9 + k * 0.9, "lamp_green_dim" if k < 3 else "dark")
    m.block(-8, 6.5, 13, 8, 9.4, 16, "white2", 0.6)
    m.box(-7, 6.2, 13.6, 7, 6.8, 15.4, "umbra_black")
    m.box(-5, 6, 14.2, 5, 6.5, 14.8, "lamp_amber")
    m.block(-2, 6.4, 12, 2, 9, 13, "gunmetal", 0.4)
    m.sag((5.6, 6.4, 13), (6.4, 5, 2), 0, 0.35, "dark")
    for x in np.arange(-6, 6, 1.5):
        m.box(x, 7, 15.6, x + 0.9, 9, 16, "steel")
    L.add(m, 0.5, 6.5, 14, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------------------ back walls


def _header(m, cap="wood_warm2"):
    return header(m, cap=cap, lamp="lamp_amber")


def disc(m, x, z, r, y0, y1, mat, r1=0.0):
    X, Y, Z = m._grid()
    d = np.hypot(X - x, Z - z)
    return m.fill((d < r) & (d >= r1) & (Y > y0) & (Y < y1), mat)


def gear(m, x, z, r, y0, y1, mat, teeth):
    X, Y, Z = m._grid()
    d = np.hypot(X - x, Z - z)
    a = np.mod(np.arctan2(Z - z, X - x) / TAU * teeth, 1)
    on = (Y > y0) & (Y < y1)
    m.fill(on & (d < r - 0.7), mat)
    m.fill(on & (d < r) & (a < 0.5), mat)
    m.fill(on & (d < r - 1.2) & (d > r * 0.35) & (np.mod(a * 0 + np.arctan2(Z - z, X - x) / TAU * 5, 1) < 0.55), 0)
    m.fill(on & (d < r * 0.22), "dark")


def build_parts_wall():
    """Bins and boxed parts on shelves, tools hung over their outlines."""
    m = wall("wood_warm2", slats=False)
    m.box(-15, -0.4, 12.6, 15, 0, 22.8, "wood_warm")
    for x in np.arange(-14.5, 15, 1.5):                                      # peg holes
        for z in np.arange(13.4, 22.6, 1.5):
            m.box(x, -0.41, z, x + 0.4, 0, z + 0.4, "bark2", only_solid=True)
    rnd = random.Random(21)
    cols = ("ochre", "blue", "rust", "teal", "steel", "war_red")
    for row, sz in enumerate((2, 7.4)):
        x = -14.8
        while x < 12.4:
            w = rnd.uniform(2.8, 4)
            if row == 0 and rnd.random() < 0.45:
                crate(m, x, -2.8, sz, x + w, 0, sz + rnd.uniform(2.6, 3.8), rnd.choice(("olive", "gunmetal", "ochre", "steel2")), int(x * 5))
            else:                                                             # an open bin, parts in it
                c = rnd.choice(cols)
                m.box(x, -2.4, sz, x + w, 0, sz + 2.6, c)
                m.box(x, -2.8, sz, x + w, -2.2, sz + 1.6, c)
                m.box(x + 0.5, -2.2, sz + 1, x + w - 0.5, -0.4, sz + 2.8, 0)
                m.box(x + 0.7, -3, sz + 0.5, x + w - 0.7, -2.6, sz + 1.1, "stencil")
                for _ in range(7):
                    m.dot(rnd.uniform(x + 0.8, x + w - 0.8), rnd.uniform(-1.9, -0.7), sz + 1.3 + rnd.random() * 0.5, rnd.choice(("brass", "steel", "copper", "bare_metal")), 0.5)
            x += w + 0.3
        shelf(m, -15, 15, -3, sz + 5, "wood_warm", "wood_warm2", lit="window_dim")
    m.bar((-13.4, -0.9, 14.4), (-13.4, -0.9, 20), 0.55, "bare_metal")           # spanner
    disc(m, -13.4, 21, 1.5, -1.4, -0.4, "bare_metal")
    m.box(-13.8, -1.5, 21, -13, -0.4, 23, 0)
    disc(m, -13.4, 14, 1.0, -1.4, -0.4, "bare_metal", 0.4)
    gear(m, -8, 18, 3.4, -1.4, -0.4, "corv_gold2", 14)
    gear(m, -4.2, 15.2, 1.9, -1.2, -0.4, "copper", 10)
    for k in range(4):                                                        # drill bits
        m.bar((-1.4 + k * 1.3, -0.9, 14.4), (-1.4 + k * 1.3, -0.9, 18.6 + k * 0.8), 0.32 + k * 0.05, "steel2" if k % 2 else "bare_metal")
        m.box(-1.8 + k * 1.3, -1.4, 18.6 + k * 0.8, -1 + k * 1.3, -0.4, 19.6 + k * 0.8, "brass")
    disc(m, 7.4, 18.2, 2.9, -1.6, -0.4, "copper", 1.3)                          # cable coil
    X, Y, Z = m._grid()
    q = np.hypot(X - 7.4, Z - 18.2)
    m.fill((q > 1.3) & (q < 2.9) & (np.mod(q, 1) < 0.45) & (Y < -1) & (Y > -1.7), "rust2")
    m.bar((12.6, -0.9, 13.6), (12.6, -0.9, 19.4), 0.5, "bark")                   # hammer
    m.block(10.9, -1.6, 19.2, 14.2, -0.4, 21, "steel2", 0.3)
    m.box(10.7, -1.7, 19.4, 11.3, -0.4, 20.8, "bare_metal")
    return _header(m)


def _shell(m, x, y, z, r, h, body, tip, band="hazard"):
    m.cylinder((x, y, z), r + 0.15, 0.7, "z", "corv_gold2")
    m.cylinder((x, y, z + 0.7), r, h * 0.66, "z", body)
    m.cylinder((x, y, z + 0.7 + h * 0.2), r + 0.12, 0.8, "z", band)
    m.cylinder((x, y, z + 0.7 + h * 0.66), r, h * 0.3, "z", tip, r2=r * 0.25)


def build_shell_wall():
    """Upright shells behind a rail, racked rockets over them, boxed rounds."""
    m = wall("wood_warm2", slats=False)
    for i, x in enumerate(np.arange(-13.4, 14, 3.35)):
        _shell(m, x, -1.5, 2, 1.25, 9.5 + (i % 2), ("ivory", "olive", "steel")[i % 3], ("war_red", "corv_gold2", "ochre")[i % 3])
    for z in (5.4, 9):
        m.bar((-15, -2.9, z), (15, -2.9, z), 0.35, "bare_metal")
    for z in (14.6, 16.8):                                                    # two rockets on cradles
        for x0, s in ((-14, 1), (0.8, 1)):
            m.bar((x0 + 1, -1.4, z), (x0 + 10, -1.4, z), 0.8, "ivory")
            m.bar((x0 + 10, -1.4, z), (x0 + 13, -1.4, z), 0.8, "war_red", r2=0.25)
            m.bar((x0 + 4, -1.4, z), (x0 + 4.8, -1.4, z), 0.9, "hazard_k")
            m.box(x0, -1.6, z - 1.1, x0 + 1.8, -1.2, z + 1.1, "war_red2")
            m.box(x0, -2.6, z - 0.2, x0 + 1.8, -0.2, z + 0.2, "war_red2")
        for x in (-11, -4, 4, 11):
            m.box(x, -1.8, z - 1.4, x + 0.8, 0, z - 0.6, "wood_warm")
    shelf(m, -15, 15, -3, 18.8, "wood_warm", "wood_warm2", lit="window_dim")
    for i, x in enumerate(np.arange(-14.8, 12, 5)):
        crate(m, x, -2.6, 18.8, x + 4.5, 0, 21.4 + 0.8 * (i % 2), ("olive", "ochre", "olive2")[i % 3], i, "hazard" if i % 2 else None)
    return _header(m)


def build_paint_wall():
    """Tins of every colour on lit shelves, a dab on each lid."""
    m = wall("wood_warm2", slats=False)
    cols = ("war_red", "opt_yellow", "blue", "teal", "ivory", "umbra_violet", "atlas_green", "copper",
            "helix_cyan", "ochre", "corv_navy", "fabric_rust", "hazard", "fabric_sage", "red", "helix_white")
    k = 0
    for sz in (2, 7.2, 12.4, 17.6):
        if sz > 2:
            shelf(m, -15, 15, -3, sz, "wood_warm", "wood_warm2", lit="window_dim")
        for x in np.arange(-13.2, 14, 3.3):
            c = cols[k % len(cols)]
            m.cylinder((x, -1.4, sz), 1.4, 3.2, "z", "steel")
            m.cylinder((x, -1.4, sz + 0.5), 1.5, 2.1, "z", c)
            m.box(x - 0.8, -3, sz + 1, x + 0.8, -2.5, sz + 1.8, "stencil", only_solid=True)
            m.cylinder((x, -1.4, sz + 3), 1.55, 0.4, "z", "bare_metal")
            m.cylinder((x, -1.4, sz + 3.1), 1.0, 0.4, "z", c)
            if k % 3 == 0:
                m.bar((x + 0.6, -2.8, sz + 2.8), (x + 0.6, -2.8, sz + 1.8), 0.3, c)
            k += 1
        k += 3
    return _header(m)


# ------------------------------------------------ whole-item displays


def build_easel():
    """A blueprint pinned to a tilted drawing board, a rule and a lamp."""
    m = F.Model(19, 11, 22)
    m.soft = False
    L = KL.Lights()
    X, Y, Z = m._grid()
    for x in (-7, 7):
        m.bar((x, -3, 0), (x, -1, 7), 0.6, "wood_warm2")
        m.bar((x, 4.6, 0), (x, 2.4, 15), 0.6, "wood_warm2")
        m.bar((x, -2.4, 2.4), (x, 4, 2.4), 0.4, "wood_warm2")
    m.bar((-7, 3.8, 5), (7, 3.8, 5), 0.45, "wood_warm2")
    d = Y - (-4 + (Z - 5) * 0.6)                                               # distance behind the board's face
    m.fill((np.abs(X) < 9) & (Z > 5) & (Z < 18) & (d > 0.3) & (d < 2), "wood_warm")
    paper = (np.abs(X) < 8) & (Z > 5.6) & (Z < 17.4) & (d > -0.5) & (d < 0.9)
    m.fill(paper, "solar")
    rim = paper & ((np.abs(X) > 7.4) | (Z < 6.2) | (Z > 16.8))
    m.fill(rim, "stencil")
    m.fill(paper & ~rim & ((np.mod(X + 40, 2) < 0.4) | (np.mod(Z, 2) < 0.4)) & (np.abs(X) < 7), "blue2")
    a, b = np.abs(X + 1), Z - 11.6                                             # a hull in plan
    hull = (a / 5.2) ** 2 + (b / 3.2) ** 2
    m.fill(paper & (np.abs(hull - 1) < 0.2), "stencil")
    m.fill(paper & (np.hypot(X + 1, b) < 1.3) & (np.hypot(X + 1, b) > 0.7), "stencil")
    m.fill(paper & (np.abs(b) < 0.3) & (a < 6), "solar_line")
    m.fill(paper & (np.abs(X - 5.6) < 1.2) & (np.mod(Z, 1.2) < 0.5) & (Z < 10), "stencil")
    m.block(-9, -5.2, 4, 9, -3, 5, "orange", 0.3)
    m.bar((-6, -4.4, 5.3), (2, -4.4, 5.3), 0.3, "corv_gold")
    m.bar((4, -4.2, 5.3), (6.5, -4.4, 5.3), 0.3, "war_red")
    for x in (-7.4, 7.4):
        m.dot(x, 3.4, 17, "brass", 0.6)
    m.bar((8.4, 4, 17), (8.4, 2.6, 21), 0.35, "steel2")
    m.bar((8.4, 2.6, 21), (6.4, 0.6, 21), 0.35, "steel2")
    m.cylinder((6.2, 0.4, 19.6), 1.4, 1.4, "z", "atlas_green", r2=0.7)
    m.cylinder((6.2, 0.4, 19.3), 1.0, 0.4, "z", "lamp_amber")
    plate(m, 0, -5.6, 4, 4)
    L.add(m, 0.5, -5, 4, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def _missile(m, y, z):
    X, Y, Z = m._grid()
    m.bar((-9.5, y, z), (6.5, y, z), 1.9, "ivory")
    m.bar((6.5, y, z), (11, y, z), 1.9, "war_red", r2=0.4)
    r = np.hypot(Y - y, Z - z)
    on = (r < 2.05) & (r > 1.2)
    for (x0, x1, c) in ((-5, -3.6, "hazard"), (-3.2, -2.8, "steel2"), (1.6, 2, "steel2"), (6, 6.6, "gunmetal")):
        m.fill(on & (X > x0) & (X < x1), c)
    m.bar((-12, y, z), (-9.5, y, z), 1.6, "gunmetal", r2=1.3)
    m.fill((r < 1.1) & (X < -11.4) & (X > -13), "ember")
    for (dy, dz) in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        for q in np.arange(1.6, 3.2, 0.4):
            m.box(-11 + (q - 1.6) * 0.3, y + dy * q * 0.8 - 0.3, z + dz * q * 0.8 - 0.3, -8 - (q - 1.6), y + dy * q * 0.8 + 0.3, z + dz * q * 0.8 + 0.3, "war_red2")


def build_missiles():
    m = F.Model(28, 15, 13)
    m.soft = False
    L = KL.Lights()
    for x in (-8, 4):
        m.block(x, -7, 0, x + 3, 7, 2.6, "wood_warm2", 0.4)
        for y in (-7, 0, 6):
            m.block(x, y - 0.4, 2, x + 3, y + 1, 4.8, "wood_warm", 0.3)
        m.box(x + 1.2, -7.2, 0, x + 1.8, 7.2, 2.8, "steel2")
    m.box(-11, -7.4, 0.8, 11, -6.8, 2.2, "orange")
    plate(m, 0, -7.6, 0.6, 5)
    for y, z in ((-3.4, 5), (3.4, 5), (0.0, 9)):
        _missile(m, y, z)
    text(m, -1.6, 1.4, 9, -2.1, "dark", 5, 0.6)
    L.add(m, 0.5, -7, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_flares():
    """An open tin of flare cartridges in a foam grid, lid stencilled."""
    m = F.Model(18, 13, 13)
    m.soft = False
    L = KL.Lights()
    m.box(-8, -5, 0.4, 8, 4, 6, "olive")
    m.box(-8.3, -5.3, 0, 8.3, 4.3, 1, "olive2")
    m.box(-8.3, -5.3, 5.3, 8.3, 4.3, 6, "olive2")
    m.box(-7.3, -4.3, 4, 7.3, 3.3, 6, 0)
    m.box(-7.3, -4.3, 3.6, 7.3, 3.3, 4.6, "ore_grey")
    for x in np.arange(-8, 8, 2):
        m.box(x, -5.5, 2.8, x + 1, -5, 4, "hazard")
        m.box(x + 1, -5.5, 2.8, x + 2, -5, 4, "hazard_k")
    for x in (-6, 5):
        m.box(x, -5.7, 4.4, x + 1, -5, 6, "bare_metal")
    m.box(-8, 4, 5.6, 8, 4.8, 12, "olive2")
    m.box(-7.3, 3.7, 6.4, 7.3, 4.2, 11.4, "olive")
    text(m, -5, 5, 9, 3.4, "stencil", 3, 1.2)
    text(m, -5, 3, 7.6, 3.4, "stencil", 4, 0.6)
    for i, x in enumerate(np.arange(-5.8, 6.5, 2.35)):
        for j, y in enumerate((-2.8, -0.5, 1.8)):
            m.cylinder((x, y, 4), 0.95, 2.8, "z", "ivory")
            m.cylinder((x, y, 6), 1.0, 0.5, "z", "corv_gold2")
            m.cylinder((x, y, 6.8), 0.95, 0.6, "z", ("war_red", "opt_yellow", "war_red2")[(i + j) % 3])
    plate(m, 0, -5.7, 0.6, 4)
    L.add(m, 0.5, -5.2, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_chips():
    """A lit case of bot chips on black felt, gold legs and all."""
    m = F.Model(18, 13, 11)
    m.soft = False
    L = KL.Lights()
    m.box(-7.5, -4.5, 0, 7.5, 4.5, 0.8, "dark")
    m.box(-8, -5, 0.8, 8, 5, 6.4, "wood_warm")
    for x in (-7.4, 0.3):
        m.sink(x, x + 7, 1.4, 3.6, -5, 0.5, "wood_warm2")
        m.dot(x + 3.5, -5, 2.6, "brass", 0.5)
    m.box(-8.2, -5.4, 4.2, 8.2, -4.9, 5.2, "orange")
    m.block(-8.4, -5.4, 6, 8.4, 5.4, 7, "wood_warm2", 0.6)
    m.box(-7.4, -4.4, 6.4, 7.4, 4.4, 7, 0)
    m.box(-7.4, -4.4, 6, 7.4, 4.4, 6.5, "umbra_black")
    for i, x in enumerate((-5, 0, 5)):
        for j, y in enumerate((-2.2, 2.2)):
            m.block(x - 1.7, y - 1.2, 6.5, x + 1.7, y + 1.2, 7.2, ("atlas_green", "corv_navy", "war_red2")[(i + j) % 3], 0.3)
            for q in np.arange(-1.4, 1.5, 0.9):
                for s in (-1, 1):
                    m.box(x + q - 0.2, y + s * 1.6 - 0.3, 6.5, x + q + 0.2, y + s * 1.6 + 0.3, 7, "gold")
            m.block(x - 0.8, y - 0.6, 7, x + 0.8, y + 0.6, 7.7, "gunmetal", 0.2)
            m.dot(x + 1.2, y + 0.7, 7.3, "cyan_dim", 0.35)
    for x in (-8, 7.5):
        m.bar((x + 0.2, 5, 7), (x + 0.2, 5, 10), 0.35, "brass")
    m.bar((-8, 5, 10), (8, 5, 10), 0.5, "brass")
    m.box(-6, 4.2, 9.3, 6, 4.8, 9.8, "lamp_amber")
    plate(m, 0, -5.8, 2.2, 4)
    L.add(m, 0.5, 4.5, 9, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# --------------------------------------------------------------- parts
# each about 14 x 10 x 10, standing on z = 0, its working end to the east


def _part():
    m = F.Model(17, 13, 13)
    m.soft = False
    return m


def _skid(m, x0=-6, x1=6):
    for y in (-3, 3):
        m.bar((x0, y, 0.5), (x1, y, 0.5), 0.5, "gunmetal2")
    for x in (x0 + 1.5, x1 - 1.5):
        m.box(x - 0.4, -3, 0.4, x + 0.4, 3, 1.2, "steel2")


def _x(m, x0, x1, r, mat, y=0.0, z=4.5, r2=None):
    m.cylinder((x0, y, z), r, x1 - x0, "x", mat, r2=r if r2 is None else r2)


def _bolts(m, x, r, n, z=4.5, mat="bare_metal"):
    for k in range(n):
        t = k * TAU / n + 0.3
        m.dot(x, math.cos(t) * r, z + math.sin(t) * r, mat, 0.4)


def part_laser():
    m = _part()
    _skid(m)
    _x(m, -7, 0, 3.1, "orange")
    for x in (-6.4, -4.4, -2.4):
        _x(m, x, x + 1, 3.5, "gunmetal")
    _bolts(m, -0.2, 2.6, 8)
    _x(m, -7.8, -7, 2.2, "steel2")
    _x(m, 0, 4, 2.2, "steel")
    for x in (0.6, 1.8, 3):
        _x(m, x, x + 0.5, 2.6, "steel2")
    _x(m, 4, 7, 1.8, "bare_metal", r2=1.0)
    _x(m, 6.8, 8, 0.8, "laser")
    m.block(-6, -1.2, 7.4, 0, 1.2, 9, "gunmetal2", 0.4)
    m.box(-5, -1.5, 8, -2, -1, 8.5, "lamp_amber")
    m.sag((-6, 1.6, 8), (2.4, 1.8, 6), 0.4, 0.4, "copper")
    m.sag((-6, -1.6, 7.6), (1.4, -2, 5.8), 0.6, 0.35, "war_red2")
    return m


def part_tractor():
    m = _part()
    r, a = ring(m)
    m.col(r < 5, 0, 0.8, "gunmetal2")
    m.col(r < 4.4, 0.8, 3, "gunmetal")
    m.col((r < 4.7) & (r > 4) & (np.mod(a * 16, 1) < 0.4), 0.8, 2.6, "steel2")
    m.col(r < 2.8, 3, 6, "steel")
    m.col(r < 3.2, 4, 4.8, "orange")
    X, Y, Z = m._grid()
    q = np.hypot(X, Y)
    bowl = 6 + (q / 5.6) ** 2 * 3.4                                          # an upturned bowl of emitters
    m.fill((q < 5.6) & (Z > bowl - 0.9) & (Z < bowl + 0.3), "white2")
    m.fill((q < 5.8) & (q > 5) & (Z > 8.6) & (Z < 9.8), "orange")
    m.fill((q < 3.6) & (np.abs(Z - bowl) < 0.4), "tractor_dim")
    for k in range(6):
        t = k * TAU / 6
        m.bar((math.cos(t) * 4.4, math.sin(t) * 4.4, 8.2), (math.cos(t) * 2.8, math.sin(t) * 2.8, 9.8), 0.4, "steel2", r2=0.3)
        m.dot(math.cos(t) * 2.7, math.sin(t) * 2.7, 10, "tractor", 0.4)
    m.dot(0, 0, 7.6, "tractor", 1.2)
    return m


def part_range():
    m = _part()
    m.block(-4, -3, 0, 4, 3, 3, "gunmetal", 0.6)
    m.box(-4, -3.4, 0.8, 4, -2.9, 1.8, "orange")
    m.box(1.4, -3.5, 2, 3.4, -2.9, 2.6, "lamp_green_dim")
    m.sink(-3.4, 0.6, 2, 2.8, -3, 0.5, "dark")
    m.cylinder((0, 0, 3), 1.6, 1, "z", "steel2")
    m.bar((0, 0, 3), (0, 0, 7), 0.8, "steel")
    KL.tilted_dish(m, (0, 0.4, 7), 5.0, 3.0, 0.7, -np.pi / 2, mat="white", back="steel2")
    m.bar((0, 0, 7.4), (0, -2.4, 10.2), 0.35, "steel2")
    m.dot(0, -2.5, 10.4, "war_red", 0.7)
    m.bar((2.6, 1.6, 3), (1, 0.8, 7), 0.4, "copper")
    return m


def part_cargo():
    m = _part()
    m.box(-7, -4, 0, 7, 4, 9, "ochre")
    for x in np.arange(-6, 6, 1.5):
        m.box(x, -4.3, 1, x + 0.7, 4.3, 8, "ochre2")
        m.box(x, -3.4, 9, x + 0.7, 3.4, 9.3, "ochre2")
    for x in (-7.2, 6.2):
        for y in (-4.4, 3.4):
            m.box(x, y, 0, x + 1, y + 1, 9.4, "gunmetal")
            for z in (0, 8.4):
                m.box(x - 0.2, y - 0.2, z, x + 1.2, y + 1.2, z + 1.2, "steel2")
    for y in (-4.4, 3.8):
        for z in (0, 8.6):
            m.box(-7, y, z, 7, y + 0.6, z + 0.8, "gunmetal")
    m.box(-3, -4.7, 3, 1.4, -4.2, 6.4, "stencil")
    text(m, -2.6, 1.2, 4.8, -4.9, "dark", 7, 0.9)
    text(m, -2.6, 0.2, 3.6, -4.9, "dark", 8, 0.5)
    for x in (3.4, 5):
        m.bar((x, -4.6, 0.8), (x, -4.6, 8.6), 0.3, "bare_metal")
    m.box(3.2, -4.9, 4, 4.8, -4.4, 4.5, "bare_metal")
    return m


def part_engine():
    m = _part()
    _skid(m)
    X, Y, Z = m._grid()
    r = np.hypot(Y, Z - 5)
    _x(m, -3, 5, 3.4, "steel", z=5)
    for x in np.arange(-2.4, 4.6, 1.2):
        _x(m, x, x + 0.5, 3.8, "steel2", z=5)
    _x(m, 0.4, 1.8, 4.1, "orange", z=5)
    _x(m, 5, 7.4, 3.0, "gunmetal", z=5)
    _bolts(m, 7.4, 2.4, 8, 5)
    bell = 3.0 + (-3 - X) * 0.36                                              # a ribbed bell, glowing throat
    on = (X < -3) & (X > -8)
    m.fill(on & (r < bell) & (r > bell - 0.8), "bare_metal")
    m.fill(on & (r < bell + 0.3) & (r > bell - 0.3) & (np.mod(X, 1.5) < 0.5), "steel2")
    m.fill(on & (r < bell - 0.8) & (X > -5.6), "heat_blue")
    m.fill(on & (r < 1.4) & (X > -7), "engine_rim")
    for t in (0.6, 1.4, 2.5):
        y, z = math.cos(t) * 4, 5 + math.sin(t) * 4
        m.bar((-3, y * 0.9, z), (5.4, y * 0.8, z - 0.4), 0.4, "copper")
    m.block(1.8, -1.4, 8.4, 5, 1.4, 10.4, "gunmetal", 0.4)
    m.box(2.4, -1.7, 9, 4.4, -1.2, 9.6, "lamp_amber")
    return m


def part_refine():
    m = _part()
    m.block(-7.4, -4.4, 0, 7.4, 4.4, 1.4, "gunmetal2", 0.6)
    m.block(-7, -4, 1.4, 7, 4, 2, "steel2", 0.6)
    for x, mat in ((-3.8, "steel"), (3.8, "copper")):
        m.cylinder((x, 0, 2), 2.9, 6.6, "z", mat)
        m.ellipsoid((x, 0, 8.6), (2.9, 2.9, 1.5), mat)
        m.cylinder((x, 0, 4.4), 3.15, 1.1, "z", "orange")
        for z in (2.6, 7.4):
            m.cylinder((x, 0, z), 3.15, 0.5, "z", "steel2" if mat == "copper" else "gunmetal")
        m.cylinder((x, 0, 9.6), 1.0, 1.0, "z", "gunmetal2")
        m.box(x - 0.7, -3.5, 5.9, x + 0.7, -2.6, 7.1, "ember")                 # sight glass
    m.bar((-3.8, 0, 11), (3.8, 0, 11), 0.55, "pipe")
    m.cylinder((0, 0, 11.2), 1.0, 0.5, "z", "war_red")
    m.bar((0, -3.4, 2), (0, -3.4, 8), 0.5, "brass")
    m.bar((0, -3.4, 8), (-2, -1.4, 8), 0.45, "brass")
    m.dot(0, -3.6, 5, "lamp_amber", 0.7)
    return m


def part_drone():
    m = _part()
    X, Y, Z = m._grid()
    m.block(-3, -2.6, 3, 3.4, 2.6, 6.6, "orange", 1.0)
    m.block(-2, -1.8, 6.4, 2, 1.8, 7.6, "white2", 0.8)
    for x in (-1.2, 0, 1.2):
        m.box(x, -1.2, 7.4, x + 0.5, 1.2, 8, "dark")
    m.dot(3.2, 0, 4.8, "dark", 1.5)
    m.dot(4.2, 0, 4.8, "cyan", 0.8)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * 5.2, sy * 3.8
            m.bar((sx * 2, sy * 1.6, 5.2), (cx, cy, 5.6), 0.55, "steel2")
            q = np.hypot(X - cx, Y - cy)
            m.fill((np.abs(q - 2.1) < 0.4) & (np.abs(Z - 6.2) < 0.8), "gunmetal")
            a = np.mod(np.arctan2(Y - cy, X - cx) + sx, math.pi)
            m.fill((q < 1.8) & (a < 0.7) & (np.abs(Z - 6.6) < 0.4), "teal")
            m.cylinder((cx, cy, 5), 0.7, 2, "z", "dark")
    for y in (-2, 2):
        m.bar((-3, y, 0.4), (3, y, 0.4), 0.35, "steel")
        for x in (-2, 2):
            m.bar((x, y, 0.4), (x, y * 0.8, 3.2), 0.35, "steel")
    m.bar((2, 0, 3), (3.6, 0, 1.6), 0.4, "steel2")
    return m


def part_power():
    m = _part()
    m.block(-7.4, -4, 0, 7.4, 4, 1.6, "gunmetal", 0.5)
    m.box(-6.6, 2.6, 1.6, 6.6, 4, 8, "orange")
    for x in (-4.5, 0, 4.5):
        m.cylinder((x, -0.4, 1.6), 2.1, 0.8, "z", "steel2")
        m.cylinder((x, -0.4, 2.4), 1.8, 6.4, "z", "white2")
        m.cylinder((x, -0.4, 4), 1.95, 2.8, "z", "window_dim")
        for k in range(6):
            t = k * TAU / 6
            m.bar((x + math.cos(t) * 1.9, -0.4 + math.sin(t) * 1.9, 3.6), (x + math.cos(t) * 1.9, -0.4 + math.sin(t) * 1.9, 7.2), 0.28, "steel2")
        m.cylinder((x, -0.4, 8.8), 1.3, 0.7, "z", "gunmetal")
        m.cylinder((x, -0.4, 9.5), 0.7, 0.8, "z", "corv_gold")
    m.bar((-4.5, -0.4, 10.2), (4.5, -0.4, 10.2), 0.35, "copper")
    for x in (-6, -4.6, -3.2):
        m.box(x, -4.3, 0.6, x + 0.8, -3.9, 1.1, "lamp_green_dim")
    text(m, 1, 6, 0.5, -4.3, "stencil", 5, 0.6)
    return m


def part_fuel():
    m = _part()
    _skid(m)
    _x(m, -5.6, 5.6, 3.9, "white2", z=5.2)
    for s in (-1, 1):
        _x(m, min(s * 5.6, s * 7), max(s * 5.6, s * 7), 3.9 if s > 0 else 2.6, "white2", z=5.2, r2=2.6 if s > 0 else 3.9)
        _x(m, s * 7.2 - 0.4, s * 7.2 + 0.4, 1.6, "steel", z=5.2)
    for x in (-4, 3):
        _x(m, x, x + 1, 4.15, "orange", z=5.2)
        m.box(x, -3.2, 0.6, x + 1, 3.2, 2, "gunmetal")
    for x in (-1.6, 1.4):
        _x(m, x, x + 0.4, 4.05, "steel2", z=5.2)
    m.cylinder((0, 0, 9), 1.2, 0.6, "z", "steel2")
    m.cylinder((0, 0, 9.5), 0.6, 1, "z", "brass")
    X, Y, Z = m._grid()
    q = np.hypot(X, Y)
    m.fill((Z > 10.4) & (Z < 11) & (((q < 1.7) & (q > 1.1)) | ((q < 1.5) & (np.abs(X) < 0.3))), "war_red")
    m.box(-1.2, -4.5, 4.6, 0.8, -3.6, 6.4, "hazard")
    m.box(-0.5, -4.7, 5, 0.1, -4.2, 6, "dark")
    m.bar((2.6, -3.6, 7), (6, -2.6, 2), 0.4, "copper")
    return m


def part_reactor():
    m = _part()
    r, a = ring(m)
    m.col(r < 5.6, 0, 1.2, "gunmetal2")
    m.col(r < 5.2, 1.2, 2, "gunmetal")
    m.col((r < 5.5) & (r > 4.8) & (np.mod(a * 12, 1) < 0.4), 1.2, 2.4, "steel2")
    m.cylinder((0, 0, 2), 2.7, 6, "z", "window")
    m.cylinder((0, 0, 4.4), 2.9, 1, "z", "lamp_amber")
    m.col((r < 4.4) & (r > 3.3) & (np.mod(a * 6 + 0.25, 1) < 0.42), 2, 8, "steel")
    m.col((r < 4.6) & (r > 4.1) & (np.mod(a * 6 + 0.17, 1) < 0.26), 2.6, 7.4, "steel2")
    m.col((r < 4.6) & (r > 3.2), 4.6, 5.2, "gunmetal")
    m.col(r < 4.8, 8, 9.6, "orange")
    m.col((r < 4.9) & (r > 4.3), 8.6, 9, "orange2")
    m.col(r < 3.6, 9.6, 10.2, "gunmetal2")
    m.col((r < 3.2) & (np.mod(a * 10, 1) < 0.5) & (r > 1.6), 10.2, 10.6, "steel2")
    m.col(r < 1.2, 10, 11.4, "window_dim")
    for k in range(3):
        t = k * TAU / 3 + 0.5
        m.bar((math.cos(t) * 5, math.sin(t) * 5, 1.4), (math.cos(t) * 5, math.sin(t) * 5, 8.4), 0.4, "copper")
    return m


def part_cooling():
    m = _part()
    m.block(-7.4, -3.6, 0, 7.4, 3.6, 1.6, "gunmetal", 0.5)
    m.box(-7, -4, 0.4, 7, -3.4, 1.2, "orange")
    for x in np.arange(-6.5, 6.6, 1.2):
        m.box(x, -3, 1.6, x + 0.5, 3, 9, "radiator")
        m.box(x, -3, 9, x + 0.5, 3, 9.4, "white2")
    for z in (3, 5.4, 7.8):
        m.bar((-7.2, -1.4, z), (7.2, -1.4, z), 0.45, "copper")
        m.bar((-7.2, 1.4, z), (7.2, 1.4, z), 0.45, "copper")
    for s, zz in ((1, ((3, 5.4),)), (-1, ((5.4, 7.8),))):
        for (a, b) in zz:
            for y in (-1.4, 1.4):
                m.bar((s * 7.2, y, a), (s * 7.2, y, b), 0.45, "copper")
    m.block(-7.6, -3.4, 1.6, -7, 3.4, 9.6, "steel2", 0.3)
    m.block(7, -3.4, 1.6, 7.6, 3.4, 9.6, "steel2", 0.3)
    m.cylinder((5, -3.8, 0.8), 0.7, 0.5, "y", "engine_halo")
    return m


def part_aux():
    m = _part()
    m.block(-5.4, -4, 0, 3, 4, 6, "steel2", 0.5)
    m.sink(-4.6, 2.2, 0.8, 5, -4, 0.5, "steel")
    m.box(-4.6, -4, 2.4, 2.2, -3.4, 3.4, "orange")
    for x in np.arange(-4.2, -0.6, 0.9):
        m.box(x, -3.9, 4, x + 0.4, -3.4, 4.8, "dark")
    X, Y, Z = m._grid()
    for y in (-2, 2):                                                          # twin thruster bells
        m.cylinder((3, y, 3), 1.2, 1.2, "x", "gunmetal")
        q = np.hypot(Y - y, Z - 3)
        b = 1.1 + (X - 4) * 0.32
        m.fill((X > 4) & (X < 7.4) & (q < b) & (q > b - 0.6), "bare_metal")
        m.fill((X > 4) & (X < 5.4) & (q < b - 0.6), "heat_blue")
        m.fill((X > 4) & (X < 6) & (q < 0.5), "engine_rim")
    m.block(-4.4, -2.4, 6, 0, 2.4, 8, "gunmetal", 0.6)
    m.box(-3.6, -2.7, 6.8, -1, -2.2, 7.4, "lamp_amber")
    for x in (-3.6, -2.4, -1.2):
        m.box(x, -1.6, 7.8, x + 0.6, 1.6, 8.4, "dark")
    m.sag((0, 1, 7), (3.4, 2, 4.4), 0, 0.4, "copper")
    m.sag((0, -1, 7), (3.4, -2, 4.4), 0, 0.4, "war_red2")
    return m


def part_cutter():
    m = _part()
    m.block(-4, -1.4, 3, 3, 1.4, 6, "orange", 0.4)
    m.box(-3.4, -1.7, 4.2, 1.6, -1.3, 4.7, "orange2")
    for x in np.arange(-0.6, 2.6, 0.9):
        m.box(x, -1.7, 5, x + 0.4, 1.7, 5.6, "dark")
    m.block(-7.2, -1, 3.2, -4, 1, 5, "gunmetal2", 0.4)
    m.box(-7.6, -1.1, 2.6, -6.8, 1.1, 5.4, "dark")
    m.bar((-1.4, 0, 3), (-2.2, 0, 0.6), 0.75, "dark")
    m.box(-0.6, -0.3, 1.6, 0.8, 0.3, 2, "steel2")
    m.box(0.6, -0.3, 1.6, 1, 0.3, 3, "steel2")
    m.bar((2.2, 0, 3), (2.2, 0, 1.4), 0.6, "gunmetal")
    _x(m, 3, 7, 1.2, "bare_metal")
    for x in (3.6, 5, 6.4):
        _x(m, x, x + 0.6, 1.5, "steel2")
    _x(m, 7, 8.2, 0.7, "tractor")
    m.block(-2.4, -0.8, 6, 1, 0.8, 7.6, "gunmetal", 0.4)
    m.dot(-2.4, 0, 7, "cyan_dim", 0.6)
    m.sag((-4, 1.2, 5), (3.4, 1.2, 4.4), 1.2, 0.35, "copper")
    return m


# ----------------------------------------------------------- ship guns


def _gun():
    m = V.Model(24, 12, 9)
    m.box(-9, -3, 0, -1, 3, 1, "gunmetal2")                       # mount
    m.box(-7, -2, 1, -3, 2, 2, "steel2")
    return m


def sgun_laser():
    m = _gun()
    m.box(-10, -3, 2, 0, 3, 7, "steel")
    m.box(-9, -3, 4, -1, -2.5, 5, "orange")
    for y in (-1.8, 1.8):
        m.cylinder((0, y, 4.5), 1.1, 9, "x", "bare_metal")
        m.cylinder((9, y, 4.5), 1.0, 1.5, "x", "lamp_amber")
    m.box(-7, -1, 7, -3, 1, 8, "gunmetal")
    return m


def sgun_cannon():
    m = _gun()
    m.box(-10, -4, 2, 0, 4, 8, "olive")
    m.cylinder((0, 0, 5), 2.2, 9, "x", "gunmetal")
    m.cylinder((8, 0, 5), 2.9, 3, "x", "steel2")
    m.cylinder((10.6, 0, 5), 1.4, 1, "x", "dark")
    m.box(-8, -5, 3, -3, -4, 7, "brass")
    return m


def sgun_scatter():
    m = _gun()
    m.box(-10, -4, 2, -1, 4, 7, "rust")
    for y in (-3, 0, 3):
        for z in (3.2, 6.0):
            m.cylinder((-1, y, z), 1.2, 7, "x", "bare_metal")
    m.box(2, -4.5, 2, 4, 4.5, 8, "gunmetal")
    return m


def sgun_rail():
    m = _gun()
    m.box(-11, -3, 2, -3, 3, 8, "white2")
    for y in (-3, 1.5):
        m.box(-3, y, 3, 11, y + 1.5, 6, "steel")
    for x in range(-1, 10, 3):
        m.box(x, -3.5, 2, x + 1, 3.5, 7, "copper")
    m.box(-3, -0.5, 4, 10, 0.5, 5, "engine_rim")
    return m


def sgun_distort():
    m = _gun()
    m.box(-10, -3, 2, -2, 3, 7, "umbra_black")
    m.box(-9, -3, 4, -3, -2.5, 5, "umbra_seam")
    m.cylinder((-2, 0, 4.5), 1.6, 8, "x", "umbra_violet")
    for x in (0, 3, 6):
        m.cylinder((x, 0, 4.5), 3.4, 1.2, "x", "steel2")
    m.cylinder((5.8, 0, 4.5), 1.8, 1.8, "x", "umbra_seam")
    return m


# ------------------------------------------------ stage 4d: concourse


def build_berth():
    """A ship cradle: a plated deck with a hazard border, padded clamps on
    rams, corner lamps, a tool line."""
    m = F.Model(34, 27, BERTH_BED + 3)
    m.soft = False
    L = KL.Lights()
    X, Y = K.xy(m)
    m.box(-17, -13, 0, 17, 13, 0.6, "gunmetal2")
    deck = K.rect_mask(m, -16.4, -12.4, 16.4, 12.4)
    m.col(deck, 0.6, 1, "floor3")
    m.col(deck & ((np.mod(X + 40, 5.5) < 0.5) | (np.mod(Y + 40, 5) < 0.5)), 0.6, 1, "gunmetal2")
    rim = K.ring_of_rect(m, -16.4, -12.4, 16.4, 12.4, 1.2)
    m.col(rim, 0.6, 1, "hazard")
    m.col(rim & (np.mod(X + Y + 60, 3) < 1.5), 0.6, 1, "hazard_k")
    m.box(-12, -0.4, 0.6, 12, 0.4, 1.1, "orange")
    for x in np.arange(-11, 12, 3):
        m.box(x, -0.2, 0.6, x + 1.4, 0.2, 1.4, "lamp_amber")
    for cx in (-6, 6):
        m.block(cx - 1.2, -8, 1, cx + 1.2, 8, 2, "steel2", 0.4)
        m.block(cx - 0.9, -7, 2, cx + 0.9, 7, BERTH_BED - 1, "wood_warm2", 0.3)
        for s in (-1, 1):
            y = s * 7
            m.block(cx - 1.3, y - 1.3, 1, cx + 1.3, y + 1.3, BERTH_BED, "orange", 0.4)
            m.bar((cx, y + s * 0.6, BERTH_BED), (cx, y - s * 0.8, BERTH_BED + 1.8), 0.7, "orange2")
            m.block(cx - 1.2, y - s * 1.2 - 0.5, BERTH_BED + 1, cx + 1.2, y - s * 1.2 + 0.5, BERTH_BED + 2.2, "dark", 0.3)
            m.bar((cx + 1.6, y, 1.2), (cx + 1.6, y - s * 0.4, BERTH_BED + 0.6), 0.35, "bare_metal")
    for cx in (-15.5, 15.5):
        for cy in (-11.5, 11.5):
            m.cylinder((cx, cy, 1), 0.9, 1, "z", "gunmetal")
            L.add(m, cx, cy, 1, "lamp_amber")
    m.sag((12, 9, 1.3), (7.6, 6, 1.4), 0, 0.35, "dark")
    m.block(11, 8, 1, 14, 11, 3, "war_red2", 0.4)
    plate(m, 0, -13.4, 0.4, 6)
    L.finish(m, beacon=False)
    return m


def build_directory():
    """The ship directory: a framed star chart, a ringed planet, routes."""
    m = F.Model(20, 11, 23)
    m.soft = False
    L = KL.Lights()
    X, Y, Z = m._grid()
    for x in (-7, 7):
        m.bar((x, 1.4, 0), (x, 1.4, 20), 0.9, "wood_warm2")
        m.bar((x, -4, 0.5), (x, 5, 0.5), 0.6, "wood_warm2")
        m.bar((x, -3, 0.8), (x, 1.2, 4.4), 0.4, "brass")
    m.block(-9.4, 0, 6.6, 9.4, 2.2, 19.4, "wood_warm", 0.4)
    m.box(-8.6, -0.2, 7.4, 8.6, 0.5, 18.8, "brass")
    m.box(-8.2, -0.4, 7.8, 8.2, 0.5, 18.4, "corv_navy2")
    face = (Y > -0.7) & (Y < 0) & (np.abs(X) < 8) & (Z > 8) & (Z < 18.2)
    d = np.hypot(X - 2.4, Z - 13.2)
    m.fill(face & (d < 2.6), "ochre")
    m.fill(face & (d < 2.6) & (np.mod(Z + X * 0.2, 1.5) < 0.6), "ochre2")
    e = np.hypot((X - 2.4) / 5, (Z - 13.2 - (X - 2.4) * 0.3) / 1.2)
    m.fill(face & (np.abs(e - 0.9) < 0.12) & ~((d < 2.6) & (Z > 13.2 + (X - 2.4) * 0.3)), "corv_gold")
    pts = ((-6.8, 16.6), (-4.4, 14.6), (-5.6, 11.4), (-3.2, 9.4), (0.4, 9))
    for p, q in zip(pts, pts[1:]):
        for t in np.arange(0, 1, 0.12):
            m.box(p[0] + (q[0] - p[0]) * t - 0.2, -0.9, p[1] + (q[1] - p[1]) * t - 0.2, p[0] + (q[0] - p[0]) * t + 0.2, -0.3, p[1] + (q[1] - p[1]) * t + 0.2, "engine_rim")
    for p in pts:
        m.dot(p[0], -0.6, p[1], "lamp_amber", 0.6)
    rnd = random.Random(8)
    for _ in range(18):
        m.box(*(lambda x, z: (x, -0.7, z, x + 0.4, -0.2, z + 0.4))(rnd.uniform(-7.8, 7.4), rnd.uniform(8.2, 17.8)), "stencil", only_solid=False)
    m.block(-9.6, -1.2, 19, 9.6, 2.4, 22, "orange", 0.4)
    m.box(-7, -1.6, 19.8, 7, -1.1, 21.4, "umbra_black")
    text(m, -5.6, 5.6, 20.2, -1.8, "lamp_amber", 14, 0.9)
    m.box(-7.6, -1.4, 5.8, 7.6, 0.4, 6.4, "brass")
    L.add(m, 0.5, -1.5, 20, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_job_wall():
    """A corkboard of contracts: pinned sheets, photos, string between."""
    m = wall("wood_warm2", slats=False)
    m.box(-14.4, -0.6, 3.6, 14.4, 0, 22.4, "bark")
    m.box(-13.8, -0.8, 4.2, 13.8, 0, 21.8, "fabric_oat2")
    rnd = random.Random(17)
    for _ in range(120):
        x, z = rnd.uniform(-13.6, 13.2), rnd.uniform(4.4, 21.4)
        m.box(x, -0.81, z, x + 0.4, -0.3, z + 0.4, "fabric_oat", only_solid=True)
    pins = []
    for z0 in (4.8, 10.4, 16):
        x = -13.2
        while x < 10.4:
            w, h, up = rnd.uniform(3, 4.6), rnd.uniform(3.6, 4.8), rnd.uniform(0, 0.8)
            c = rnd.choice(("stencil", "ivory", "ivory", "fabric_oat", "opt_yellow"))
            m.box(x, -1.3, z0 + up, x + w, -0.8, z0 + up + h, c)
            m.box(x + w - 0.8, -1.3, z0 + up, x + w, -0.8, z0 + up + 0.8, 0)            # a curled corner
            text(m, x + 0.5, x + w - 0.5, z0 + up + h - 1.4, -1.6, "war_red" if rnd.random() < 0.4 else "gunmetal", int(x * 9 + z0), 0.6)
            if rnd.random() < 0.45:
                m.box(x + 0.6, -1.5, z0 + up + 0.6, x + w - 1, -1.2, z0 + up + h - 2, rnd.choice(("corv_navy", "gunmetal2", "rust2")))
                m.dot(x + w / 2, -1.5, z0 + up + 1.6, "ochre", 0.6)
            else:
                for k in range(3):
                    text(m, x + 0.5, x + w - 0.7, z0 + up + h - 2.3 - k * 0.8, -1.5, "steel2", int(x * 9 + z0 + k), 0.35)
            p = (x + w / 2, -1.6, z0 + up + h - 0.4)
            m.dot(p[0], p[1], p[2], rnd.choice(("war_red", "corv_gold", "teal", "blue")), 0.55)
            pins.append(p)
            x += w + 0.7
    for a, b in ((1, 7), (7, 9), (9, 13)):
        if b < len(pins):
            m.bar(pins[a], pins[b], 0.22, "war_red")
    return _header(m)


def _parcel(m, x0, y0, z0, x1, y1, z1, mat, string="fabric_oat"):
    """Wrapped goods: folded ends, string both ways, a knot."""
    m.box(x0, y0, z0, x1, y1, z1, mat)
    m.box(x0, y0 - 0.01, z0, x1, y0 + 0.5, z0 + 0.4, dark(mat), only_solid=True)
    mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
    m.box(mx - 0.25, y0 - 0.3, z0, mx + 0.25, y1, z1 + 0.3, string)
    m.box(x0, y0 - 0.3, mz - 0.25, x1, y0 + 0.2, mz + 0.25, string)
    m.dot(mx, y0 - 0.3, mz, string, 0.6)


def build_stash_wall():
    """Unmarked goods: parcels, sacks, jars, a strongbox, a lantern."""
    m = wall("bark2")
    rnd = random.Random(29)
    for row, sz in enumerate((2, 9, 16)):
        if row:
            shelf(m, -15, 15, -3, sz, "wood_warm2", "bark", lit="window_dim" if row == 2 else None)
        x = -14.6
        while x < 12:
            k = rnd.random()
            w = min(rnd.uniform(2.6, 5), 14.6 - x)
            h = rnd.uniform(2.6, 5)
            if k < 0.45:
                _parcel(m, x, -2.6, sz, x + w, -0.2, sz + h, rnd.choice(("fabric_rust", "olive", "ochre", "fabric_oat", "umbra_violet")), rnd.choice(("ivory", "bark")))
            elif k < 0.62:                                                        # a tied sack
                m.ellipsoid((x + w / 2, -1.3, sz + h * 0.36), (w / 2, 1.3, h * 0.42), "fabric_oat2")
                m.box(x, -3, sz - 0.5, x + w, 0, sz, "wood_warm2", only_solid=False)
                m.cylinder((x + w / 2, -1.3, sz + h * 0.7), 0.6, 0.9, "z", "fabric_oat", r2=0.9)
            elif k < 0.8:                                                         # jars of something
                for q in np.arange(x + 0.7, x + w - 0.5, 1.7):
                    m.cylinder((q, -1.4, sz), 0.75, 2.2, "z", rnd.choice(("teal", "ochre", "umbra_violet")))
                    m.cylinder((q, -1.4, sz + 2.2), 0.8, 0.5, "z", "corv_gold2")
            else:
                crate(m, x, -2.6, sz, x + w, 0, sz + min(h, 3.6), rnd.choice(("gunmetal", "olive", "bark")), int(x * 3))
            x += w + 0.4
    m.bar((5, -2.4, 15), (5, -2.4, 13.8), 0.25, "bare_metal")
    m.box(4, -3, 11.6, 6, -1.6, 13.4, "window")
    for x in (4, 5.6):
        m.box(x, -3, 11.4, x + 0.4, -2.6, 13.6, "corv_gold2")
    m.cylinder((5, -2.3, 13.4), 1.3, 0.5, "z", "corv_gold2")
    m.cylinder((5, -2.3, 11.2), 1.3, 0.5, "z", "corv_gold2")
    return _header(m, "bark2")


def _desk(top="wood_warm"):
    m = F.Model(38, 18, 18)
    m.soft = False
    low = dark(top)
    for x in (-18, 12):
        m.box(x, -7, 0.6, x + 6, 7, 6, "wood_warm2")
        m.box(x + 0.3, -6.7, 0, x + 5.7, 6.7, 0.6, "dark")
        for z in (1.2, 3.6):
            m.sink(x + 0.5, x + 5.5, z, z + 2, -7, 0.5, "wood_warm")
            m.box(x + 2.2, -7.3, z + 0.9, x + 3.8, -6.6, z + 1.4, "brass")
    m.box(-12, 4, 1, 12, 6, 6, "wood_warm2")
    m.block(-19, -8, 6, 19, 8, 8, top, 0.6)
    for y in np.arange(-6, 7, 3.2):
        m.box(-18.6, y, 7.5, 18.6, y + 0.4, 8, low, only_solid=True)
    m.box(-19, -8.4, 6.2, 19, -7.9, 7, "orange")
    m.box(-19, -8.4, 7, 19, -7.9, 7.3, "orange2")
    return m


def _lamp(m, x, y, z, shade="atlas_green"):
    """A banker's lamp."""
    m.cylinder((x, y, z), 1.5, 0.6, "z", "corv_gold2")
    m.bar((x, y, z), (x, y, z + 6.2), 0.4, "corv_gold")
    m.bar((x, y, z + 6.2), (x - 1.6, y - 0.8, z + 7), 0.35, "corv_gold")
    X, Y, Z = m._grid()
    cx, cy = x - 2.4, y - 1.2
    q = np.hypot((Y - cy) / 2.0, (Z - z - 5.6) / 2.2)
    m.fill((q < 1) & (Z > z + 5.6) & (np.abs(X - cx) < 3.4), shade)
    m.fill((q < 0.72) & (Z > z + 5.6) & (Z < z + 6.4) & (np.abs(X - cx) < 3), "lamp_amber")
    m.box(cx - 3.4, cy - 2, z + 5.4, cx + 3.4, cy - 1.6, z + 5.9, "corv_gold2")


def build_brief_desk():
    """The contract desk: a chart with a pinned route, folders, a steaming
    mug, a pen, a banker's lamp."""
    m = _desk()
    L = KL.Lights()
    m.box(-8, -6, 8, 7, 5, 8.4, "fabric_oat")
    m.box(-8, -6, 8, 7, 5, 8.4, "fabric_oat")
    for (x0, y0, x1, y1) in ((-8, -6, 7, -5.6), (-8, 4.6, 7, 5), (-8, -6, -7.6, 5), (6.6, -6, 7, 5)):
        m.box(x0, y0, 8, x1, y1, 8.4, "ivory2")
    X, Y, Z = m._grid()
    sheet = (X > -7.4) & (X < 6.4) & (Y > -5.4) & (Y < 4.4) & (Z > 8) & (Z < 8.5)
    h = np.sin(X * 0.6) + np.sin(Y * 0.8 + X * 0.3)
    m.fill(sheet & (h > 0.7), "fabric_sage")
    m.fill(sheet & (np.abs(h - 0.7) < 0.12), "bark2")
    m.fill(sheet & (np.mod(X + 40, 3) < 0.3), "fabric_oat2")
    m.fill(sheet & (np.mod(Y + 40, 3) < 0.3), "fabric_oat2")
    pts = ((-6, -4), (-4, -2.6), (-2.6, -0.6), (-0.4, 0.4), (2, 0.6), (4.4, 2.6))
    for p, q in zip(pts, pts[1:]):
        m.bar((p[0], p[1], 8.5), (q[0], q[1], 8.5), 0.35, "war_red")
    for p, c in ((pts[0], "corv_gold"), (pts[-1], "war_red"), (pts[3], "blue")):
        m.bar((p[0], p[1], 8.4), (p[0], p[1], 9.8), 0.25, "bare_metal")
        m.dot(p[0], p[1], 10, c, 0.6)
    m.box(-17.4, -5, 8, -11, 0, 8.8, "fabric_rust")
    m.box(-16.8, -4.6, 8.8, -10.8, 0.6, 9.2, "ivory")
    m.box(-16.6, -4, 9.2, -10.6, 1.2, 9.9, "corv_navy")
    m.box(-15, -2.4, 9.9, -12.4, -0.6, 10.2, "stencil")
    for q in (-14.6, -13.6):
        m.box(q, -2, 10, q + 0.6, -1, 10.4, "gunmetal")
    m.cylinder((10.6, -4, 8), 1.4, 2.6, "z", "ivory")
    m.cylinder((10.6, -4, 10.2), 1.0, 0.6, "z", 0)
    m.cylinder((10.6, -4, 9.8), 1.1, 0.4, "z", "bark")
    m.bar((12, -4.6, 8.8), (12.8, -5, 9.4), 0.3, "ivory")
    m.bar((8.2, -5.6, 8.4), (9, -2, 8.4), 0.3, "corv_gold")
    m.cylinder((-15, 4.6, 8), 1.2, 3, "z", "bark2")                              # rolled charts
    for k, c in enumerate(("ivory", "fabric_oat", "ivory2")):
        m.bar((-15.5 + k * 0.6, 4.6, 9), (-16.2 + k * 1.2, 4.8, 13 + k % 2), 0.45, c)
    _lamp(m, 15.6, 4.6, 8)
    m.extra["true_shade"] = True
    L.add(m, 13.5, 2.5, 13, "lamp_amber")
    L.pts[-1] = (13.5, 3.5, 13)
    m.box(13, 3, 13, 14, 4, 14, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_stash_table():
    """The fence's table: a fringed cloth, brass scales with a crystal on
    one pan, wrapped parcels, coins, a lantern."""
    m = _desk("bark")
    L = KL.Lights()
    m.box(-14, -8.4, 8, 14, 7, 8.5, "umbra_violet")
    m.box(-14, -8.7, 6.2, 14, -8.2, 8.5, "umbra_violet")
    for (x0, y0, x1, y1) in ((-14, -8, 14, -7.4), (-14, 6.4, 14, 7), (-14, -8, -13.4, 7), (13.4, -8, 14, 7)):
        m.box(x0, y0, 8, x1, y1, 8.5, "corv_gold2")
    for x in np.arange(-13.8, 14, 1):
        m.box(x, -8.7, 5.6, x + 0.5, -8.2, 6.4, "corv_gold2")
    m.cylinder((0, 0.5, 8.5), 2.2, 0.7, "z", "corv_gold2")
    m.bar((0, 0.5, 9), (0, 0.5, 16), 0.45, "corv_gold")
    m.dot(0, 0.5, 16.4, "corv_gold", 0.8)
    m.bar((-6, 0.5, 15), (6, 0.5, 14.2), 0.4, "corv_gold")
    for x, zt, zp in ((-6, 15, 11.6), (6, 14.2, 10.4)):
        m.cylinder((x, 0.5, zp), 2.2, 0.6, "z", "corv_gold2")
        m.cylinder((x, 0.5, zp + 0.5), 2.4, 0.4, "z", "corv_gold")
        for t in (0.5, 2.6, 4.7):
            m.bar((x + math.cos(t) * 2.1, 0.5 + math.sin(t) * 2.1, zp + 0.8), (x, 0.5, zt), 0.2, "bare_metal")
    m.bar((6, 0.5, 11), (6.6, 0.7, 13.4), 0.9, "tractor_dim", r2=0.3)
    m.bar((5.2, 0.2, 11), (4.6, 0, 12.4), 0.6, "tractor_dim", r2=0.25)
    for k in range(3):
        m.cylinder((-6.6 + k * 0.9, 0.2 + (k % 2) * 0.8, 12.4), 0.6, 0.8 + 0.4 * k, "z", "steel2")
    _parcel(m, -17.4, -4.4, 8.4, -11.4, 1.4, 12, "fabric_rust", "ivory")
    _parcel(m, -16, 2.4, 8.4, -10.6, 6, 11, "olive", "ivory")
    for (x, y, n) in ((-3.6, -5, 3), (-2, -5.6, 5), (-2.6, -4, 2), (1.4, -5, 1)):
        for k in range(n):
            m.cylinder((x, y, 8.5 + k * 0.5), 0.7, 0.45, "z", "corv_gold" if k % 2 else "corv_gold2")
    m.block(12, -3.2, 8.4, 16, 1.2, 9.2, "corv_gold2", 0.6)
    m.box(12.7, -2.5, 9.2, 15.3, 0.5, 13, "window")
    for x in (12.4, 15.2):
        for y in (-2.8, 0.2):
            m.box(x, y, 9, x + 0.5, y + 0.5, 13.2, "corv_gold2")
    m.cylinder((14, -1, 13.2), 2.2, 1.2, "z", "corv_gold2", r2=0.8)
    m.bar((12.8, -1, 14.4), (15.2, -1, 14.4), 0.3, "bare_metal")
    L.add(m, 13.5, -2.5, 10, "window")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_sh_berth": build_berth,
    "vx_sh_directory": build_directory,
    "vx_sh_job_wall": build_job_wall,
    "vx_sh_stash_wall": build_stash_wall,
    "vx_sh_brief_desk": build_brief_desk,
    "vx_sh_stash_table": build_stash_table,
    "vx_sh_stand": build_stand,
    "vx_sh_pad": build_pad,
    "vx_sh_model_table": build_model_table,
    "vx_sh_turntable": build_turntable,
    "vx_sh_dais": build_dais,
    "vx_sh_bot_dock": build_bot_dock,
    "vx_sh_parts_wall": build_parts_wall,
    "vx_sh_shell_wall": build_shell_wall,
    "vx_sh_paint_wall": build_paint_wall,
    "vx_sh_easel": build_easel,
    "vx_sh_missiles": build_missiles,
    "vx_sh_flares": build_flares,
    "vx_sh_chips": build_chips,
    "vx_sh_part_laser": part_laser,
    "vx_sh_part_tractor": part_tractor,
    "vx_sh_part_range": part_range,
    "vx_sh_part_cargo": part_cargo,
    "vx_sh_part_engine": part_engine,
    "vx_sh_part_refine": part_refine,
    "vx_sh_part_droneTech": part_drone,
    "vx_sh_part_fleetPower": part_power,
    "vx_sh_part_fuel": part_fuel,
    "vx_sh_part_reactor": part_reactor,
    "vx_sh_part_cooling": part_cooling,
    "vx_sh_part_aux": part_aux,
    "vx_sh_part_cutter": part_cutter,
    "vx_sh_sgun_laser": sgun_laser,
    "vx_sh_sgun_cannon": sgun_cannon,
    "vx_sh_sgun_scatter": sgun_scatter,
    "vx_sh_sgun_rail": sgun_rail,
    "vx_sh_sgun_distort": sgun_distort,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_sh_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        mdl = MODELS[n]()
        man = mdl.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (mdl.sx, mdl.sy, mdl.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
