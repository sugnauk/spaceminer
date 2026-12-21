"""Galaxy at Large: SHIPWORKS SHOWROOM kit (stations/showroom.gd, stage 4c).
The Shipworks floor as physical showrooms: real parts on warm timber
benches instead of holograms over pedestals. Same grid, axes and livery
rules as showroom.py (vx_sh_*).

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
vx_sh_sgun_*        a ship gun each: laser, cannon, scatter, rail, distort.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

STAND_BED = 7
PAD_BED = 2
TABLE_BED = 7
TURN_BED = 4
DAIS_BED = 2
DOCK_BED = 2


# -------------------------------------------------------------- fittings


def build_stand():
    m = V.Model(18, 14, STAND_BED)
    L = KL.Lights()
    for x in (-8, 6):
        for y in (-6, 4):
            m.box(x, y, 0, x + 2, y + 2, 5, "wood_warm2")
    m.box(-7, -4, 1, 7, 5, 2, "wood_warm2")                    # lower shelf
    m.box(-5, -3, 2, -1, 3, 4, "steel2")
    m.box(1, -3, 2, 5, 2, 4, "ochre")
    m.box(-9, -7, 5, 9, 7, STAND_BED, "wood_warm")
    KI.face_cells(m, -9, 9, 5, 6, "orange", j=0)
    m.paint_top(K.ring_of_rect(m, -9, -7, 9, 7), "wood_warm2")
    m.paint_top(K.rect_mask(m, -7, -5, 7, 5), "floor3")        # the work mat
    KI.face_cells(m, -2, 2, 5, 7, "lamp_amber", j=0)           # price plate
    L.add(m, 0.5, -6.5, 6, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_pad():
    m = V.Model(28, 28, PAD_BED)
    L = KL.Lights()
    x, y, z = m._grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    m.fill((r < 13.8) & (z < PAD_BED), "gunmetal2")
    m.fill((r < 13.0) & (z >= 1), "steel2")
    m.fill((r < 13.0) & (r >= 11.2) & (z >= 1), "hazard")
    m.fill((r < 13.0) & (r >= 11.2) & (z >= 1) & (np.floor(a / (np.pi / 12)) % 2 == 0), "hazard_k")
    m.fill((r < 9.0) & (r >= 8.0) & (z >= 1), "orange")
    m.fill((r < 3.0) & (z >= 1), "gunmetal")
    for k in range(6):
        t = np.pi / 6 + k * np.pi / 3
        lx, ly = 10.2 * np.cos(t), 10.2 * np.sin(t)
        K.vox(m, lx, ly, 1, "lamp_amber")
        L.add(m, lx, ly, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_model_table():
    m = V.Model(30, 24, TABLE_BED + 1)
    L = KL.Lights()
    for x in (-14, 12):
        for y in (-11, 9):
            m.box(x, y, 0, x + 2, y + 2, 5, "wood_warm2")
    m.box(-15, -12, 4, 15, 12, TABLE_BED, "wood_warm")
    KI.face_cells(m, -15, 15, 4, 5, "orange", j=0)
    m.paint_top(K.rect_mask(m, -15, -12, 15, 12), "wood_warm2")
    # the diorama: regolith with a few craters and pebbles
    bed = K.rect_mask(m, -13, -10, 13, 10)
    m.paint_top(bed, "ter_sand")
    rnd = np.random.default_rng(3)
    for _ in range(9):
        cx, cy = rnd.uniform(-12, 12), rnd.uniform(-9, 9)
        m.paint_top(K.disc_mask(m, cx, cy, rnd.uniform(1.2, 2.4)) & bed, "ter_path")
    for _ in range(8):
        K.vox(m, np.floor(rnd.uniform(-12, 12)) + 0.5, np.floor(rnd.uniform(-9, 9)) + 0.5, TABLE_BED, "ter_gravel")
    for x in (-14.5, 14.5):
        K.vox(m, x, -11.5, TABLE_BED, "lamp_amber")
        L.add(m, x, -11.5, TABLE_BED, "lamp_amber")
    KI.face_cells(m, -3, 3, 5, 6, "lamp_amber", j=0)
    L.finish(m, beacon=False)
    return m


def build_turntable():
    """The disc wears the scheme on show: the game draws it with that
    scheme's tint slot, so its rings are the paint and its trim."""
    m = V.Model(28, 28, TURN_BED + 3)
    L = KL.Lights()
    x, y, z = m._grid()
    r = np.hypot(x, y)
    m.fill((r < 12.8) & (z < 1), "gunmetal2")
    m.fill((r < 12.0) & (z >= 1) & (z < 3), "wood_warm")
    m.fill((r < 11.4) & (z >= 3) & (z < TURN_BED), "orange")
    m.fill((r < 8.0) & (r >= 6.4) & (z >= 3) & (z < TURN_BED), "orange2")
    m.fill((r < 6.4) & (z >= 3) & (z < TURN_BED), "ivory")
    # two cans of it by the front, main colour and trim
    for cx, mat in ((-5.5, "orange"), (5.5, "orange2")):
        c = np.hypot(x - cx, y + 11.5)
        m.fill((c < 2.5) & (z < 5), mat)
        m.fill((c < 2.5) & (z >= 5) & (z < 6), "bare_metal")
        m.fill((c < 1.6) & (z >= 5) & (z < 6), mat)
    KI.face_cells(m, -2, 2, 1, 3, "lamp_amber", j=2)
    L.add(m, 0.5, -11.5, 2, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_dais():
    m = V.Model(32, 22, DAIS_BED)
    m.box(-16, -11, 0, 16, 11, DAIS_BED, "wood_warm2")
    for y in range(-10, 10, 3):
        m.paint_top(K.rect_mask(m, -15, y, 15, y + 2), "wood_warm")
    KI.face_cells(m, -4, 4, 0, 1, "lamp_amber", j=0)
    L = KL.Lights()
    L.add(m, 0.5, -10.5, 0, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_bot_dock():
    m = V.Model(20, 20, 16)
    L = KL.Lights()
    x, y, z = m._grid()
    r = np.hypot(x, y)
    m.fill((r < 9.6) & (z < 1), "gunmetal2")
    m.fill((r < 8.8) & (z >= 1) & (z < DOCK_BED), "white2")
    m.fill((r < 8.8) & (r >= 7.6) & (z >= 1) & (z < DOCK_BED), "orange")
    m.fill((r < 3.0) & (z >= 1) & (z < DOCK_BED), "lamp_amber")
    # the charging arch behind the bot
    for px in (-8, 6):
        m.box(px, 7, 0, px + 2, 9, 14, "white2")
        m.box(px, 7, 5, px + 2, 9, 7, "orange")
    m.box(-8, 7, 13, 8, 9, 16, "white2")
    KI.face_cells(m, -5, 5, 14, 15, "lamp_amber", j=17)
    L.add(m, 0.5, 7.5, 14, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------------------ back walls


def _wall(back="wood_warm2"):
    """A back wall 32 wide: timber back, livery uprights and lit header."""
    m = V.Model(32, 6, 28)
    m.box(-16, 0, 0, 16, 3, 28, back)
    m.box(-16, -3, 0, 16, 0, 2, "gunmetal")
    KI.face_cells(m, -16, 16, 1, 2, "orange2")
    for x0, x1 in ((-16, -15), (15, 16)):
        m.box(x0, -3, 2, x1, 0, 23, "orange")
    return m


def _header(m):
    L = KL.Lights()
    m.box(-16, -2, 23, 16, 0, 28, "orange")
    KI.face_cells(m, -16, 16, 24, 25, "lamp_amber", j=1)
    m.box(-16, -1, 27, 16, 3, 28, "wood_warm2")
    m.paint_top(K.rect_mask(m, -16, -2, 16, 3), "wood_warm2")
    for cx in (-10, 0, 10):
        L.add(m, cx + 0.5, -1.5, 24, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_parts_wall():
    m = _wall()
    # shelves: bins and boxed parts
    rnd = np.random.default_rng(21)
    bins = ("ochre", "steel2", "blue2", "rust", "teal2", "steel", "brass", "gunmetal")
    for sz in (2, 7):
        m.box(-15, -3, sz + 4, 15, 0, sz + 5, "wood_warm")
        x = -15
        while x < 13:
            w = int(rnd.integers(3, 6))
            mat = bins[int(rnd.integers(0, len(bins)))]
            m.box(x, -2.5, sz, min(15, x + w - 1), 0, sz + int(rnd.integers(2, 4)), mat)
            K.vox(m, x + 1.5, -2.5, sz + 1, "stencil")
            x += w
    # pegboard: wrench, coil, gears, saw, drill bits
    KI.face_cells(m, -15, 15, 13, 23, "wood_warm", j=3)
    m.box(-14, -1, 14, -13, 0, 21, "steel")                      # wrench
    m.box(-15, -1, 20, -12, 0, 22, "steel")
    m.box(-14, -1, 21, -13, 0, 22, "wood_warm")
    KI.disc_xz(m, -7, 18, 3.2, -1, 0, "brass")                   # big gear
    KI.disc_xz(m, -7, 18, 1.2, -1, 0, "gunmetal2")
    for k in range(3):                                           # drill bits
        m.box(-1 + k * 2, -1, 15, k * 2, 0, 19 + k, "bare_metal")
    KI.disc_xz(m, 8, 18, 2.8, -1, 0, "copper")                   # cable coil
    KI.disc_xz(m, 8, 18, 1.4, -1, 0, "wood_warm2")
    m.box(12, -1, 14, 13, 0, 18, "rust")                         # hammer
    m.box(11, -1, 18, 14, 0, 20, "steel2")
    return _header(m)


def build_shell_wall():
    m = _wall()
    # upright shells and missiles along the foot, boxed rounds above
    for i, x in enumerate(range(-14, 14, 4)):
        body = ("ivory", "olive", "steel")[i % 3]
        m.box(x, -3, 2, x + 2, -1, 12, body)
        m.box(x, -3, 12, x + 2, -1, 14, "war_red" if i % 3 == 0 else "brass")
        m.box(x, -3, 4, x + 2, -1, 5, "hazard")
    m.box(-15, -3, 9, 15, -2.5, 10, "wood_warm")                 # retaining rail
    m.box(-15, -3, 15, 15, 0, 16, "wood_warm")
    for i, x in enumerate(range(-15, 13, 5)):
        m.box(x, -2, 16, x + 4, 0, 19 + i % 2, ("olive", "ochre2", "olive2")[i % 3])
        KI.face_cells(m, x + 1, x + 3, 17, 18, "stencil", j=1)
    return _header(m)


def build_paint_wall():
    m = _wall()
    cols = ("war_red", "opt_yellow", "blue", "teal", "ivory", "umbra_violet", "atlas_green", "copper",
            "helix_cyan", "ochre", "corv_navy", "fabric_rust", "hazard", "fabric_sage", "red", "helix_white")
    k = 0
    for sz in (2, 7, 12, 17):
        if sz > 2:
            m.box(-15, -3, sz - 1, 15, 0, sz, "wood_warm")
        for x in range(-15, 13, 4):
            # a can: steel body, a band of its colour, the lid
            m.box(x, -3, sz, x + 3, 0, sz + 3, cols[k % len(cols)])
            KI.face_cells(m, x, x + 3, sz + 2, sz + 3, "bare_metal", j=0)
            k += 1
        k += 3
    return _header(m)


# ------------------------------------------------ whole-item displays


def build_easel():
    m = V.Model(18, 10, 20)
    L = KL.Lights()
    for x in (-7, 5):
        m.box(x, -3, 0, x + 1.9, -1, 6, "wood_warm2")
        m.box(x, 3, 0, x + 1.9, 5, 14, "wood_warm2")
    # the tilted board: each row up steps back
    for k in range(13):
        y = -4 + k * 0.6
        z = 5 + k
        m.box(-9, y, z, 9, y + 2, z + 1, "wood_warm")
        m.box(-8, y - 0.5, z, 8, y + 1, z + 1, "solar" if 0 < k < 12 else "stencil")
        if k in (3, 9):
            m.box(-5, y - 0.5, z, 5, y + 0.6, z + 1, "solar_line")
        elif 3 < k < 9:
            m.box(-5, y - 0.5, z, -4, y + 0.6, z + 1, "solar_line")
            m.box(4, y - 0.5, z, 5, y + 0.6, z + 1, "solar_line")
            if k == 6:
                m.box(-2, y - 0.5, z, 2, y + 0.6, z + 1, "stencil")
    m.box(-9, -5, 4, 9, -3, 5, "orange")
    KI.face_cells(m, -2, 2, 4, 5, "lamp_amber", j=0)
    L.add(m, 0.5, -4.5, 4, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_missiles():
    m = V.Model(26, 14, 12)
    L = KL.Lights()
    for x in (-9, 6):
        m.box(x, -7, 0, x + 3, 7, 4, "wood_warm2")
        m.box(x, -7, 4, x + 3, 7, 5, "steel2")
    m.box(-11, -7, 1, 11, -6, 3, "orange")
    KI.face_cells(m, -2, 2, 1, 3, "lamp_amber", j=0)
    for y, z in ((-3.5, 6.5), (3.5, 6.5), (0.0, 9.5)):
        m.cylinder((-10, y, z), 2.1, 17, "x", "ivory")
        m.cylinder((7, y, z), 2.1, 4, "x", "war_red", r2=0.6)
        m.cylinder((-5, y, z), 2.2, 1.5, "x", "hazard")
        m.cylinder((-12, y, z), 1.6, 2, "x", "gunmetal")
        m.box(-11, y - 3, z - 0.5, -8, y + 3, z + 0.5, "war_red2")
    L.add(m, 0.5, -6.5, 2, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_flares():
    m = V.Model(18, 12, 12)
    L = KL.Lights()
    m.box(-8, -5, 0, 8, 4, 6, "olive")
    m.box(-7, -4, 3, 7, 3, 6, "gunmetal2")
    KI.face_cells(m, -8, 8, 3, 4, "hazard", j=1)
    m.box(-8, 4, 6, 8, 5, 12, "olive2")                          # the lid
    m.box(-4, 3.5, 8, 4, 4.5, 10, "stencil")
    for x in range(-6, 6, 3):
        for y in (-3, 0):
            m.box(x, y, 3, x + 2, y + 2, 8, "ivory")
            m.box(x, y, 7, x + 2, y + 2, 8, "laser" if (x + y) % 2 else "war_red")
    KI.face_cells(m, -2, 2, 1, 2, "lamp_amber", j=1)
    L.add(m, 0.5, -4.5, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_chips():
    m = V.Model(18, 12, 10)
    L = KL.Lights()
    m.box(-8, -5, 0, 8, 5, 7, "wood_warm")
    KI.face_cells(m, -8, 8, 4, 5, "orange", j=1)
    m.paint_top(K.rect_mask(m, -8, -5, 8, 5), "wood_warm2")
    m.paint_top(K.rect_mask(m, -7, -4, 7, 4), "umbra_black")
    for x in (-5.5, -0.5, 4.5):
        for y in (-2, 2):
            m.box(x - 1.5, y - 1, 7, x + 1.5, y + 1, 8, "atlas_green")
            K.vox(m, x, y, 7, "gold")
    for x in (-8, 7):
        m.box(x, 4, 7, x + 1, 5, 10, "steel")
    m.box(-8, 4, 9, 8, 5, 10, "steel")
    KI.face_cells(m, -6, 6, 9, 10, "lamp_amber", j=10)
    KI.face_cells(m, -2, 2, 2, 3, "lamp_amber", j=1)
    L.add(m, 0.5, 4.5, 9, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# --------------------------------------------------------------- parts
# each about 14 x 10 x 10, standing on z = 0, its working end to the east


def _part():
    return V.Model(16, 12, 12)


def _skid(m, x0=-6, x1=6):
    for y in (-3, 2):
        m.box(x0, y, 0, x1, y + 1, 1, "gunmetal2")


def part_laser():
    m = _part()
    _skid(m)
    m.cylinder((-7, 0, 4.5), 3.2, 7, "x", "orange")
    m.cylinder((-5, 0, 4.5), 3.4, 1.2, "x", "gunmetal")
    m.cylinder((0, 0, 4.5), 2.4, 4, "x", "steel")
    m.cylinder((4, 0, 4.5), 1.8, 3, "x", "bare_metal", r2=1.0)
    m.cylinder((6.5, 0, 4.5), 1.0, 1.5, "x", "laser")
    m.box(-6, -1, 7, 0, 1, 9, "gunmetal2")
    return m


def part_tractor():
    m = _part()
    m.cylinder((0, 0, 0), 4.6, 3, "z", "gunmetal")
    m.cylinder((0, 0, 3), 3.0, 3, "z", "steel")
    x, y, z = m._grid()
    r = np.hypot(x, y)
    # an upturned bowl of emitters
    m.fill((r < 5.6) & (r >= 3.4) & (z >= 6) & (z < 8), "orange")
    m.fill((r < 5.6) & (r >= 4.6) & (z >= 8) & (z < 9), "white2")
    m.fill((r < 3.4) & (z >= 6) & (z < 7), "tractor_dim")
    m.fill((r < 1.4) & (z >= 6) & (z < 8), "tractor")
    return m


def part_range():
    m = _part()
    m.box(-4, -3, 0, 4, 3, 3, "gunmetal")
    m.box(-1, -1, 3, 1, 1, 6, "steel")
    KL.tilted_dish(m, (0, 0, 7), 5.0, 3.0, 0.7, -np.pi / 2, mat="white", back="steel2")
    m.box(-4, -3, 1, 4, -2.5, 2, "orange")
    return m


def part_cargo():
    m = _part()
    m.box(-7, -4, 0, 7, 4, 9, "ochre")
    for x in range(-6, 7, 3):
        m.box(x, -4, 1, x + 1, 4, 8, "ochre2")
    for x in (-7, 6):
        for y in (-4, 3):
            m.box(x, y, 0, x + 1, y + 1, 9, "gunmetal")
    m.paint_top(K.ring_of_rect(m, -7, -4, 7, 4), "gunmetal")
    m.box(-2, -4, 3, 2, -3.5, 6, "stencil")
    return m


def part_engine():
    m = _part()
    _skid(m)
    m.cylinder((-3, 0, 5), 3.6, 8, "x", "steel")
    m.cylinder((5, 0, 5), 3.0, 2.5, "x", "gunmetal")
    m.cylinder((-7.5, 0, 5), 4.6, 5, "x", "bare_metal", r2=3.2)
    m.cylinder((-7.8, 0, 5), 3.2, 2, "x", "heat_blue")
    m.cylinder((-7.8, 0, 5), 1.8, 1.4, "x", "engine_rim")
    m.cylinder((0, 0, 5), 3.9, 1.5, "x", "orange")
    m.box(-1, -1, 8, 5, 1, 10, "copper")
    return m


def part_refine():
    m = _part()
    m.box(-7, -4, 0, 7, 4, 2, "gunmetal")
    for x, mat in ((-4, "steel"), (3.5, "copper")):
        m.cylinder((x, 0, 2), 3.0, 7, "z", mat)
        m.cylinder((x, 0, 5), 3.2, 1.2, "z", "orange")
        m.cylinder((x, 0, 9), 1.8, 1, "z", "gunmetal2")
    m.box(-3, -1, 9, 3, 1, 10.5, "pipe")
    m.box(-1, -4, 1, 1, -3, 4, "ember")
    return m


def part_drone():
    m = _part()
    m.box(-3, -3, 3, 3, 3, 7, "orange")
    m.box(-2, -2, 7, 2, 2, 8, "white2")
    m.box(-1, -3, 4, 1, -2.5, 6, "cyan")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box(min(sx * 2, sx * 6), sy * 3.5 - 0.5, 5, max(sx * 2, sx * 6), sy * 3.5 + 0.5, 6, "steel2")
            m.cylinder((sx * 5.5, sy * 3.5, 5), 1.9, 2, "z", "gunmetal")
            m.cylinder((sx * 5.5, sy * 3.5, 7), 1.6, 0.9, "z", "teal")
    m.box(-3, -1, 0, -2, 1, 3, "steel")
    m.box(2, -1, 0, 3, 1, 3, "steel")
    return m


def part_power():
    m = _part()
    m.box(-7, -4, 0, 7, 4, 2, "gunmetal")
    for x in (-4.5, 0, 4.5):
        m.cylinder((x, 0, 2), 2.0, 7, "z", "white2")
        m.cylinder((x, 0, 4), 2.1, 2.5, "z", "lamp_amber")
        m.cylinder((x, 0, 9), 1.2, 1, "z", "brass")
    m.box(-6, 3, 2, 6, 4, 8, "orange")
    return m


def part_fuel():
    m = _part()
    _skid(m)
    m.cylinder((-6, 0, 5), 4.0, 12, "x", "white2")
    for x in (-4, 3):
        m.cylinder((x, 0, 5), 4.2, 1.2, "x", "orange")
    m.cylinder((-7, 0, 5), 2.6, 1, "x", "steel")
    m.cylinder((6, 0, 5), 2.6, 1, "x", "steel")
    m.box(-1, -1, 9, 1, 1, 11, "brass")
    m.box(-1, -5, 4, 1, -4, 6, "hazard")
    return m


def part_reactor():
    m = _part()
    m.cylinder((0, 0, 0), 5.4, 2, "z", "gunmetal")
    m.cylinder((0, 0, 2), 3.2, 6, "z", "window")
    x, y, z = m._grid()
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    m.fill((r < 4.6) & (r >= 3.2) & (z >= 2) & (z < 8) & (np.floor(a / (np.pi / 4) + 0.5) % 2 == 0), "steel")
    m.cylinder((0, 0, 8), 5.0, 2, "z", "orange")
    m.cylinder((0, 0, 10), 2.4, 1, "z", "gunmetal2")
    return m


def part_cooling():
    m = _part()
    m.box(-7, -3, 0, 7, 3, 2, "gunmetal")
    for x in range(-6, 7, 2):
        m.box(x, -3, 2, x + 1, 3, 9, "radiator")
    m.box(-7, -1, 3, 7, 0, 4, "copper")
    m.box(-7, -1, 7, 7, 0, 8, "copper")
    m.box(-7, -4, 0, 7, -3, 1, "orange")
    return m


def part_aux():
    m = _part()
    m.box(-5, -4, 0, 3, 4, 6, "steel2")
    m.box(-4, -4, 2, 2, -3.5, 4, "orange")
    m.cylinder((3, -1.8, 3), 1.6, 4, "x", "bare_metal", r2=2.2)
    m.cylinder((3, 1.8, 3), 1.6, 4, "x", "bare_metal", r2=2.2)
    m.box(-4, -2, 6, 0, 2, 8, "gunmetal")
    m.box(-3, -1, 8, -1, 1, 9, "lamp_amber")
    return m


def part_cutter():
    m = _part()
    m.box(-4, -1.5, 3, 3, 1.5, 6, "orange")
    m.box(-7, -1, 3, -4, 1, 5, "dark")
    m.box(-2, -1, 0, 0, 1, 3, "dark")
    m.cylinder((3, 0, 4.5), 1.3, 4, "x", "bare_metal")
    m.cylinder((6.5, 0, 4.5), 0.9, 1.4, "x", "tractor")
    m.box(-2, -1, 6, 1, 1, 8, "gunmetal")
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


MODELS = {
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
