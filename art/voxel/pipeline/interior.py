"""Beltbreaker walkable station INTERIORS: modular rooms, the outfitter shop,
holo upgrade displays, props and little characters (player corp style:
white armour panels, gunmetal structure, orange livery, amber strips, cyan
utility glow). Drawn by the game's fixed 40-degree camera (HD-2D diorama).

Run from the repo root:
    python3 art/voxel/pipeline/interior.py [names...] [--fast]
names: any model below (or the short form without vx_int_ / vx_); none = all.
--fast skips Blender (.blend + preview renders).

Grid: a floor tile is 16x16 voxels (depth 2). Layer z=0 of every other model
is the deck it stands on. Axes as voxlib: x = east (right on screen),
+y voxel = NORTH (up the data map, game -y), z = up. The camera sees top faces
and SOUTH (-y) faces, so:
  - back walls (walls.py) sit on a tile's north edge and face the room with
    their -y face;
  - side walls (4 x 16, 5 tall) and front walls (16 x 4, 5 tall) are low
    cutaway walls (symmetric, either face can face the room);
  - signs, racks, counters, kiosks put their detailed face on -y.
Characters face +x (like ships) so the game can rotate them.

Anchors (game px from the body centre):
  "lights"    every lamp voxel (walls, signs, lamps, screens)
  "use"       vx_int_terminal: where a character stands to use it
  "seat"      vx_int_bench
  "centre"    vx_int_platform(_hero): top centre; manifest "top_z"
  "seats"     vx_int_noodlebar (5 stools), vx_int_table (2 stools)
  "bottom", "top"   vx_int_stairs / vx_int_stairs_wide; manifest "rise"
Trade Exchange hall models use "orange"/"orange2" only for brand (livery)
accents, which the game recolours per brand.
Back walls, deck fronts: walls.py. Counters, planters, banners: furnish.py.
Manifest extras: vx_int_sign_outfitter "mount_z" (suggested layer on a back
wall), characters "facing": "+x", holo items "float_z" (suggested hover).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import hall_bits as HB  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M


# ================================================================ floors


def _deck(m):
    m.box(-8, -8, 0, 8, 8, 2, "deck")
    full = HB.rect(m, -8, -8, 8, 8)
    X, Y = HB.xy(m)
    lu, lv = np.mod(X + 8, 8), np.mod(Y + 8, 8)
    joint = (lu < 0.5) | (lv < 0.5)
    m.col(joint, 1.5, 2, 0)                                  # a groove between the plates
    m.col(joint, 1, 1.5, "deck2")
    m.paint_top(~joint & ((lu < 1) | (lv < 1)), "steel2", 0.5)    # the lit edge beyond it
    at = [p + q for p in (-8, 0) for q in (1.5, 6.5)]
    HB.dots(m, [(x, y, 1.5) for x in at for y in at], "steel2")
    return full, lu, lv


def build_floor():
    m = HB.tile()
    _deck(m)
    return m


def build_floor_hazard():
    """Deck tile with an orange/black stripe band on its NORTH (+y) edge
    (in front of a back-wall door); rotate the sprite for other edges."""
    m = HB.tile()
    _deck(m)
    m.box(-8, 4, 0, 8, 8, 2, "deck")
    HB.stripes(m, HB.rect(m, -8, 5, 8, 7), "orange", "hazard_k", 4)
    m.paint_top(HB.rect(m, -8, 4, 8, 5), "gunmetal2")
    m.col(HB.rect(m, -8, 4, 8, 4.5), 1.5, 2, 0)
    m.paint_top(HB.rect(m, -8, 7, 8, 8), "orange2")
    HB.dots(m, [(x, 7.25, 1.5) for x in (-6.5, -2.5, 1.5, 5.5)], "gunmetal2")
    return m


def build_floor_grate():
    """Garden / range floor grate: a calm plate with one recessed panel of
    broad slats over a dim glow, a rolled lip round it and a screw in each
    corner."""
    m = HB.tile()
    m.box(-8, -8, 0, 8, 8, 2, "gunmetal2")
    m.paint_top(HB.rect(m, -8, -8, -7.5, 8) | HB.rect(m, -8, -8, 8, -7.5), "floor", 0.5)
    hole = HB.rect(m, -5, -5, 5, 5)
    m.col(hole, 0.5, 2, 0)
    m.col(hole, 0, 0.5, "cyan_dim")
    for y in (-2, 2):                                        # the bearers under the slats
        m.box(-5, y - 0.5, 0.5, 5, y + 0.5, 1, "dark")
    for k in range(5):
        x = -5 + k * 2.125
        m.box(x, -5, 1, x + 1.4, 5, 2, "gunmetal")
        m.box(x, -5, 1.5, x + 0.5, 5, 2, "steel2")
    m.paint_top(HB.ring(m, -5.5, -5.5, 5.5, 5.5), "steel2", 0.5)
    HB.dots(m, [(x, y, 1.5) for x in (-7, 6.5) for y in (-7, 6.5)], "steel2")
    return m


# ================================================================ walls


def _low_wall(h=5):
    """16 wide (x), 4 thick (y), h tall cutaway wall, same on both faces:
    white plates between joint posts, a livery line between them, a dressed
    cut top with its core showing."""
    m = HB.tile(16, 4, h)
    m.box(-8, -1.5, 0, 8, 1.5, h - 0.5, "gunmetal2")
    m.box(-8, -2, 0, 8, -1.5, 1, "gunmetal2")                # skirting
    HB.panel(m, -7, 7, 1, 2, -1.5, "white", lip="white2")
    m.box(-7, -2, 2, 7, -1.5, 3, "orange")
    HB.panel(m, -7, 7, 3, h - 1, -1.5, "white", foot="white2")
    m.box(-0.25, -2, 1, 0.25, -1.5, h - 1, "gunmetal")       # the joint between two plates
    for x in (-4, 4):                                        # foot lights in their slots
        m.box(x - 1.5, -2, 0, x + 1.5, -1.5, 1, "gunmetal")
        m.box(x - 1, -2, 0, x + 1, -1.5, 0.5, "cyan_dim")
    m.box(-8, -2, h - 1, 8, -1, h, "white2")                 # cap: two lips and the core between
    m.box(-8, -1, h - 0.5, 8, 0, h, "gunmetal")
    m.box(-8, -0.5, h - 0.5, 8, 0, h, 0)
    m.box(-8, -0.5, h - 1, 8, 0, h - 0.5, "steel2")
    for x0 in (-8, 7):
        m.box(x0, -2, 0, x0 + 1, 0, h, "gunmetal")
        m.box(x0, -2, h - 0.5, x0 + 1, 0, h, "steel")
    HB.dots(m, [(x, -2, 1.5) for x in (-6.5, 6)] + [(x, -2, h - 1.75) for x in (-6.5, 6)], "steel2")
    return HB.both(m)


def build_wall_front():
    return _low_wall(5)


def build_wall_side():
    return HB.across(_low_wall(5))


def build_wall_corner():
    m = F.Model(4, 4, 24)
    m.soft = False
    m.block(-2, -2, 0, 2, 2, 24, "gunmetal", r=1)
    m.block(-2, -2, 0, 2, 2, 3, "gunmetal2", r=0.5, top="steel2")
    for a, b, c, d in ((-1, -2, 1, 2), (-2, -1, 2, 1)):      # a plate on each side, sunk where it is lit
        m.box(a, b, 3.5, c, d, 18, "white")
        m.box(a, b, 4, c, d, 6, "orange")
        m.box(a, b, 3.5, c, d, 4, "orange2")
        m.box(a, b, 11.5, c, d, 12, "gunmetal2")
        m.box(a, b, 18, c, d, 18.5, "white2")
        m.box(a, b, 19, c, d, 20.5, "window_dim")
        m.box(a, b, 21.5, c, d, 22, "gunmetal2")
    m.box(-0.5, -2, 19, 0.5, 2, 20.5, "lamp_amber")
    m.anchor("lights", -0.5, -1.5)
    m.block(-2, -2, 23, 2, 2, 24, "gunmetal2", r=1)
    m.box(-1, -1, 23.5, 1, 1, 24, "orange")
    return m


def build_wall_corner_low():
    m = V.Model(4, 4, 5)
    m.box(-2, -2, 0, 2, 2, 5, "gunmetal")
    m.box(-1, -2, 1, 1, 2, 4, "white")
    m.box(-2, -1, 1, 2, 1, 4, "white")
    m.box(-1, -2, 2, 1, 2, 3, "orange")
    m.box(-2, -1, 2, 2, 1, 3, "orange")
    m.paint_top(K.rect_mask(m, -2, -2, 2, 2), "steel")
    m.paint_top(K.rect_mask(m, -1, -1, 1, 1), "gunmetal2")
    return m


# ================================================================ shop


FONT = {
    "S": ["111", "100", "111", "001", "111"],
    "H": ["101", "101", "111", "101", "101"],
    "O": ["111", "101", "101", "101", "111"],
    "P": ["111", "101", "111", "100", "100"],
}


def build_sign_outfitter():
    """Wall-mounted SHOP sign, face on -y; standing 8 tall, mount it on a
    back wall at manifest mount_z (layers above the deck)."""
    m = V.Model(24, 4, 8)
    L = KL.Lights()
    m.box(-12, -1, 0, 12, 2, 8, "gunmetal2")
    m.box(-12, -2, 0, 12, -1, 8, "gunmetal")
    X, _Y = K.xy(m)
    inner = (X[:, 0] > -11) & (X[:, 0] < 11)
    m.g[inner, 0, 1:7] = 0
    m.g[inner, 1, 1:7] = M["dark"]
    # letters (raised back to the face row), 3x5 font, rows top->bottom z6..z2
    word = "SHOP"
    for k, ch in enumerate(word):
        x0 = -8 + k * 4
        for r, row in enumerate(FONT[ch]):
            z = 6 - r
            for c, bit in enumerate(row):
                if bit == "1":
                    i, _j = K.idx(m, x0 + c + 0.5, 0)
                    m.g[i, 0, z] = M["window"]
    # small glowing arrows either side, pointing at the word
    for (xs, d) in ((-10.5, 1), (10.5, -1)):
        for r, dx in enumerate((0, 1, 0)):
            z = 5 - r
            i, _j = K.idx(m, xs + d * dx, 0)
            m.g[i, 0, z] = M["ember"]
    # top: lamp pins and an orange line
    m.paint_top(K.rect_mask(m, -11, -1, 11, 0), "orange")
    for x in (-11.5, 11.5):
        L.add(m, x, -1.5, 7, "lamp_amber")
    # wall brackets on the back
    for x in (-8, 7):
        m.box(x, 1, 2, x + 1, 2, 6, "steel")
    L.finish(m, beacon=False)
    m.extra["mount_z"] = 14
    return m


# ================================================================ holo items


def _holo(m, float_z=3):
    m.extra["float_z"] = float_z
    m.extra["holo"] = True
    return m


def build_holo_laser():
    """Mining-laser emitter along +x: housing, three focusing prongs, an
    orange crystal at the focus and a short beam."""
    m = V.Model(12, 8, 8)
    m.cylinder((-6, 0, 4), 2.2, 5, "x", "cyan_dim")
    for x in (-5.5, -3.2):
        m.cylinder((x, 0, 4), 2.6, 0.8, "x", "cyan")
    m.cylinder((-1.2, 0, 4), 2.8, 0.9, "x", "cyan_dim")
    for k in range(3):
        a = math.pi / 2 + k * math.tau / 3
        KL.line3(m, (-0.8, 2.4 * math.cos(a), 4 + 2.4 * math.sin(a)), (2.4, 0.9 * math.cos(a), 4 + 0.9 * math.sin(a)),
                 "cyan_dim")
    m.ellipsoid((2.2, 0, 4), (1.3, 1.1, 1.1), "ember")
    m.cylinder((3.0, 0, 4), 0.8, 3.0, "x", "laser")
    return _holo(m)


def build_holo_engine():
    m = V.Model(10, 10, 9)
    # bell along -x
    m.cylinder((-5, 0, 4.5), 4.4, 5.0, "x", "cyan_dim", r2=2.2)
    x, y, z = m._grid()
    inner = (x < -1.8) & (np.hypot(y, z - 4.5) < 3.4 + (x + 5) * -0.35)
    m.carve(inner)
    m.fill((x < -1.5) & (x > -2.6) & (np.hypot(y, z - 4.5) < 3.0), "engine")
    for xr in (-4.6, -2.8):
        m.fill((np.abs(x - xr) < 0.5) & (np.hypot(y, z - 4.5) < 4.6) & (np.hypot(y, z - 4.5) > 3.0), "cyan")
    # combustion chamber + injector head
    m.cylinder((0, 0, 4.5), 2.4, 3.5, "x", "cyan_dim")
    m.cylinder((1.5, 0, 4.5), 2.7, 0.9, "x", "cyan")
    m.cylinder((3.5, 0, 4.5), 1.6, 1.4, "x", "cyan")
    m.cylinder((4.5, 0, 4.5), 1.0, 0.5, "x", "engine")
    return _holo(m)


def build_holo_cargo():
    m = V.Model(9, 9, 8)
    m.box(-4, -4, 0, 4, 4, 7, "cyan_dim")
    X, Y = K.xy(m)
    edge = K.ring_of_rect(m, -4, -4, 4, 4)
    corner = (np.abs(np.abs(X) - 3.5) < 0.1) & (np.abs(np.abs(Y) - 3.5) < 0.1)
    m.g[corner, 0:7] = M["cyan"]
    m.g[edge, 0] = M["cyan"]
    m.g[edge, 6] = M["cyan"]
    m.g[edge, 3] = M["cyan"]
    # cross straps on top + amber label
    m.paint_top(K.rect_mask(m, -0.5, -4, 0.5, 4) | K.rect_mask(m, -4, -0.5, 4, 0.5), "cyan")
    m.paint_top(K.rect_mask(m, -3, -3, -1, -1), "window")
    # handles (holes) on the -y face
    m.g[K.rect_mask(m, -2, -4, 2, -3), 4] = 0
    return _holo(m)


def build_holo_tractor():
    """Flat tractor emitter ring with beam pulses holding a little ore chunk."""
    m = V.Model(10, 10, 9)
    KI.disc_layer(m, 0, 0, 3.1, 4.7, 7, "tractor_dim")
    KI.disc_layer(m, 0, 0, 2.3, 3.1, 6, "cyan_dim")
    for k in range(4):
        a = math.pi / 4 + k * math.tau / 4
        K.vox(m, 3.9 * math.cos(a), 3.9 * math.sin(a), 8, "tractor")
    KI.disc_layer(m, 0, 0, 1.6, 2.3, 4, "tractor_dim")
    KI.disc_layer(m, 0, 0, 1.0, 1.7, 2, "tractor_dim")
    m.ellipsoid((0, 0, 1.0), (1.3, 1.1, 1.0), "ore_grey")
    K.vox(m, 0.5, -0.5, 1, "tractor")
    return _holo(m, 2)


def build_holo_range():
    """Optics scope along +x: eyepiece, slim tube, big objective lens."""
    m = V.Model(12, 8, 8)
    m.cylinder((-6, 0, 4), 1.2, 9.5, "x", "cyan_dim")
    m.cylinder((-6, 0, 4), 1.9, 1.6, "x", "cyan_dim")
    m.cylinder((-6, 0, 4), 2.0, 0.6, "x", "cyan")
    m.cylinder((0.5, 0, 4), 1.4, 3.2, "x", "cyan_dim", r2=2.9)
    m.cylinder((3.7, 0, 4), 3.0, 0.8, "x", "cyan")
    m.cylinder((4.5, 0, 4), 2.2, 0.8, "x", "engine_dim")
    # elevation and windage turrets
    m.box(-3, -1, 5, -1, 1, 7, "cyan_dim")
    m.box(-3, -1, 6, -1, 1, 7, "cyan")
    m.box(-3, -4, 3, -1, -1, 5, "cyan_dim")
    return _holo(m)


def build_holo_refine():
    """Upright credit coin facing -y (face reads from the angled camera)."""
    m = V.Model(10, 6, 10)
    KI.disc_xz(m, 0, 5, 4.7, -1, 1, "window")
    KI.disc_xz(m, 0, 5, 3.7, -1, 1, "window_dim")
    # raised credit glyph on the front: a ring with a bar through it
    KI.ring_xz(m, 0, 5, 1.2, 2.3, -2, -1, "lamp_amber")
    m.box(-0.5, -2, 1.5, 0.5, -1, 8.5, "lamp_amber")
    m.box(-1.5, -3, 0, 1.5, 3, 0.9, "window_dim")              # little stand glint
    m.carve((m.g == M["window_dim"]) & (np.arange(m.sz)[None, None, :] < 1))
    # mirror glyph on the back
    KI.ring_xz(m, 0, 5, 1.2, 2.3, 1, 2, "lamp_amber")
    return _holo(m)


def build_holo_droneTech():
    m = V.Model(10, 10, 7)
    m.ellipsoid((0, 0, 3.5), (2.6, 2.1, 1.7), "cyan_dim")
    m.ellipsoid((-0.3, 0, 4.8), (1.4, 1.2, 0.9), "cyan")
    for (sx, sy) in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        KL.line3(m, (sx * 1.2, sy * 1.0, 3.6), (sx * 3.4, sy * 3.4, 4.2), "cyan_dim")
        KI.disc_layer(m, sx * 3.4, sy * 3.4, 1.0, 1.9, 4, "cyan")
        K.vox(m, sx * 3.4, sy * 3.4, 4, "cyan_dim")
    K.vox(m, 2.3, -0.5, 3, "window")
    K.vox(m, 2.3, 0.5, 3, "window")
    m.box(-1.5, -2, 1, 1.5, -1.5, 2, "cyan_dim")
    m.box(-1.5, 1.5, 1, 1.5, 2, 2, "cyan_dim")
    return _holo(m)


def build_holo_fleetPower():
    m = V.Model(8, 8, 10)
    m.cylinder((0, 0, 0), 2.7, 8, "z", "cyan_dim")
    for z in (0, 7):
        m.cylinder((0, 0, z), 2.75, 1, "z", "cyan", only_solid=True)
    m.cylinder((0, 0, 8), 1.3, 2, "z", "cyan")
    K.vox(m, 0, 0, 9, "plasma")
    # charge bars on the -y face (and wrap)
    x, y, z = m._grid()
    for zb in (2, 4, 6):
        m.fill((np.abs(z - zb - 0.5) < 0.5) & (y < -0.8) & (np.abs(x) < 2.0), "green_glow_dim", only_solid=True)
        m.fill((np.abs(z - zb - 0.5) < 0.5) & (y > 0.8) & (np.abs(x) < 2.0), "green_glow_dim", only_solid=True)
    return _holo(m)


def build_holo_fuel():
    m = V.Model(10, 8, 8)
    m.cylinder((-3, 0, 3.6), 2.8, 6, "x", "window_dim")
    m.ellipsoid((-3, 0, 3.6), (1.6, 2.8, 2.8), "window_dim")
    m.ellipsoid((3, 0, 3.6), (1.6, 2.8, 2.8), "window_dim")
    for xb in (-2.5, 1.5):
        m.cylinder((xb, 0, 3.6), 2.95, 1, "x", "window")
    # valve and hand wheel on top
    m.cylinder((0, 0, 6), 0.8, 1.2, "z", "cyan")
    KI.disc_layer(m, 0, 0, 0.9, 1.9, 7, "cyan")
    # feet
    m.box(-3, -2, 0, -2, 2, 1, "cyan_dim")
    m.box(2, -2, 0, 3, 2, 1, "cyan_dim")
    return _holo(m)


# ================================================================ props


def _crate(m, x0, y0, z0, x1, y1, z1, mat, edge="gunmetal2", top=None):
    m.box(x0, y0, z0, x1, y1, z1, mat)
    X, Y = K.xy(m)
    corner = ((np.abs(X - x0 - 0.5) < 0.1) | (np.abs(X - x1 + 0.5) < 0.1)) & \
             ((np.abs(Y - y0 - 0.5) < 0.1) | (np.abs(Y - y1 + 0.5) < 0.1))
    m.g[corner, int(z0):int(z1)] = M[edge]
    ring = K.ring_of_rect(m, x0, y0, x1, y1)
    m.g[ring, int(z1) - 1] = M[edge]
    m.g[ring, int(z0)] = M[edge]
    if top:
        m.paint_top(K.rect_mask(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1), top)


def build_lamp():
    """A standing lantern: a foot, four posts round milky glass, a lid."""
    m = F.Model(4, 4, 14)
    m.soft = False
    m.block(-2, -2, 0, 2, 2, 1, "gunmetal2", r=0.5)
    m.block(-2, -2, 1, 2, 2, 1.5, "orange", r=0.5)
    m.block(-1.5, -1.5, 1.5, 1.5, 1.5, 12, "window_dim", r=0.5)
    m.block(-1, -1, 1.5, 1, 1, 12, "window_dim")
    for x in (-2, 1.5):
        for y in (-2, 1.5):
            m.box(x, y, 1.5, x + 0.5, y + 0.5, 12, "gunmetal")
    for z in (2, 6.5, 11.5):                                 # hoops
        m.g[HB.ring(m, -2, -2, 2, 2) & ~(m.g[:, :, int(z * 2)] == M["gunmetal"]), int(z * 2)] = M["white" if z == 2 else "gunmetal"]
    m.block(-2, -2, 12, 2, 2, 13, "gunmetal", r=0.5)
    m.block(-1.5, -1.5, 13, 1.5, 1.5, 13.5, "white2", r=0.5)
    m.block(-1, -1, 13, 1, 1, 14, "lamp_amber", r=0.5)
    m.anchor("lights", -0.5, -0.5)
    m.anchor("lights", 0.5, 0.5)
    return m


# ================================================================ characters

STYLES = {
    "player": dict(boot="gunmetal", shin="white2", thigh="white", belt="gunmetal", torso="white",
                   pack="gunmetal", pad="orange", arm="white", hand="gunmetal", head="helmet"),
}


def build_character(kind, pose, arms=True):
    s = STYLES[kind]
    m = V.Model(10, 8, 20)
    climb = pose.startswith("climb")
    if pose == "idle":
        fa, fb, aa, ab = 0.0, 0.0, 0.0, 0.0
    elif pose == "climb0":
        fa, fb, aa, ab = 0.0, 0.0, -1.5, 1.5
    elif pose == "climb1":
        fa, fb, aa, ab = 0.0, 0.0, 1.5, -1.5
    elif pose == "walk0":
        fa, fb, aa, ab = 2.0, -2.0, -1.5, 1.5
    elif pose == "walk0h":      # v0.57 in-betweens (half strides)
        fa, fb, aa, ab = 1.0, -1.0, -0.75, 0.75
    elif pose == "walk1h":
        fa, fb, aa, ab = -1.0, 1.0, 0.75, -0.75
    else:
        fa, fb, aa, ab = -2.0, 2.0, 1.5, -1.5
    # legs: A = +y side, B = -y side
    for (y0, y1, f) in (() if climb else ((1, 3, fa), (-3, -1, fb))):
        KI.limb(m, y0, y1, 2, 5, f, f * 0.5, 2, s["shin"])
        KI.limb(m, y0, y1, 5, 8, f * 0.5, 0, 2, s["thigh"])
        bx = int(round(f))
        lift = 1 if f < -0.5 else 0
        m.box(bx - 1, y0, lift, bx + 2, y1, 2, s["boot"])
        if lift:
            m.box(bx - 1, y0, 0, bx + 1, y1, 1, s["boot"])
    # hips / belt and torso
    m.box(-2, -3, 7, 2, 3, 8, s["belt"])
    m.box(-2, -3, 8, 2, 3, 13, s["torso"])
    m.box(-1, -1, 13, 1, 1, 14, "gunmetal")
    # arms
    for (y0, y1, a) in (((3, 4, aa), (-4, -3, ab)) if arms else ()):
        KI.limb(m, y0, y1, 7, 12, a, 0, 2, s["arm"])
        bx = int(round(a))
        m.box(bx - 1, y0, 5, bx + 1, y1, 7, s["hand"])
    if kind == "player":
        m.box(-3, -2, 8, -2, 2, 13, "gunmetal")
        m.box(-3, -1, 10, -2, 1, 12, "cyan_dim")
        m.box(1, -3, 7, 2, -1, 8, "lamp_amber")       # belt buckle lights
        K.vox(m, 1.5, 0.5, 11, "cyan")                 # chest lamp
        m.box(1, -3, 9, 2, 3, 10, "white2")
        for yy in ((-4, -2), (2, 4)):
            m.box(-2, yy[0], 11, 2, yy[1], 14, s["pad"])
            oy = yy[0] if yy[0] < 0 else yy[1] - 1      # outer row rises one more
            m.box(-2, oy, 14, 2, oy + 1, 15, s["pad"])
        # helmet
        KI.round_box(m, -3, -3, 14, 3, 3, 20, "white")
        x, y, z = m._grid()
        m.fill((z < 15) & (m.g == M["white"]), "gunmetal")
        m.box(2, -2, 15, 3, 2, 18, "window")
        m.box(2, -2, 17, 3, 2, 18, "lamp_amber")
        m.box(1, -3, 15, 3, -2, 18, "window_dim", only_solid=True)
        m.box(1, 2, 15, 3, 3, 18, "window_dim", only_solid=True)
        m.paint_top(K.rect_mask(m, -3, -1, 3, 1), "orange")
        m.box(-3, -1, 16, -2, 1, 18, "cyan_dim", only_solid=True)
        if climb:
            _climb_legs(m, s, raised_a=(pose == "climb0"))
    m.extra["facing"] = "+x"
    return m


# ================================================================ two-floor exchange (mezzanine kit)
# Mezzanine deck surface at z = DECK_Z (24 voxels = 36 wu) on the north half
# of the hall; vx_int_stairs links the floors.

DECK_Z = 24


def build_deck_slab():
    """Raised deck tile: 16 x 16 x 24 solid block, top 2 layers = floor plate,
    gunmetal structure sides (ribs, a steel band under the plate)."""
    m = V.Model(16, 16, DECK_Z)
    m.box(-8, -8, 0, 8, 8, DECK_Z - 2, "gunmetal")
    m.g[:, :, DECK_Z - 2:DECK_Z] = build_floor().g
    edge = K.ring_of_rect(m, -8, -8, 8, 8)
    X, Y = K.xy(m)
    rib = edge & ((np.floor(X + 8) % 4 == 0) | (np.floor(Y + 8) % 4 == 0))
    m.g[rib, 2:DECK_Z - 3] = M["gunmetal2"]
    m.g[edge, 0:2] = M["gunmetal2"]
    m.g[edge, DECK_Z - 3] = M["steel2"]
    m.g[edge, 10] = M["gunmetal2"]
    return m


def _rail(L=16):
    """Glass railing along x: 2 deep, 6 tall, posts at the tile joint and centre."""
    m = HB.tile(L, 2, 6)
    h = L / 2.0
    m.box(-h, -1, 0, h, 1, 0.5, "gunmetal2")
    m.box(-h, -0.5, 0.5, h, 1, 1, "gunmetal")                # the shoe the glass stands in
    m.box(-h, 0, 1, h, 0.5, 5, "glass")
    X, Y, Z = m._grid()
    m.fill((Y > 0) & (Y < 0.5) & (Z > 1.5) & (Z < 4.5) & (np.mod(X - Z, 8) < 1.5) & (np.mod(X - Z, 8) > 0.0), "solar_line", only_solid=True)
    for x0 in (-h, -0.5, h - 1):
        m.box(x0, -0.5, 0, x0 + 1, 1, 5, "gunmetal")
        m.box(x0, -1, 0, x0 + 1, 1, 1, "gunmetal")
        m.box(x0 + 0.25, -1, 3, x0 + 0.75, -0.5, 3.5, "steel")    # the clamp on the pane
    m.box(-h, -1, 5, h, 1, 5.5, "white2")
    m.box(-h, -0.5, 5, h, 0.5, 6, "white")
    m.box(-h, 0.5, 5.5, h, 1, 6, "orange")
    for x0 in (-h, -0.5, h - 1):
        m.box(x0, -0.5, 5.5, x0 + 1, 0.5, 6, "steel")
    return m


def build_rail():
    return _rail(16)


def build_rail_side():
    return HB.across(_rail(16))


def build_stairs(w=16):
    """Straight stair, w wide (16; vx_int_stairs_wide 32) x 32 deep: z=0 at
    the south (-y) end up to the mezzanine (z=24) at the north end; 12 steps
    of 2 with a livery nosing that stands over a shadowed riser and grip lines
    on the tread, stringers with a lit line, and a handrail that runs with the slope."""
    rise, steps = DECK_Z, 12
    hw = w / 2.0
    m = F.Model(w, 32, DECK_Z + 6)
    m.soft = False
    X, Y = HB.xy(m)
    t = (Y + 16) / 32.0 * steps
    k = np.minimum(np.floor(t), steps - 1)
    H = 2 * (k + 1)
    deep = (t - k) * 32.0 / steps                            # how far onto the tread, 0..2.67
    inner = np.abs(X) < hw - 2
    m.col(inner, 0, H, "gunmetal2")
    m.col(inner, H - 0.5, H, "steel")
    m.col(inner & (H >= rise), H - 0.5, H, "deck")
    m.col(inner & (deep < 0.5), H - 2, H - 0.5, "dark")      # riser, in the nosing's shade
    m.col(inner & (deep < 1.0), H - 0.5, H, "orange")
    m.col(inner & (deep < 0.5), H - 1, H - 0.5, "orange2")
    grip = inner & (H < rise) & (deep > 1.3) & (deep < 2.4) & (np.mod(X, 1.0) < 0.5) & (np.abs(X) < hw - 3)
    m.col(grip, H - 0.5, H, "steel2")
    m.col(inner & (deep > 2.2) & (H < rise), H - 0.5, H, "steel2")
    cheek = ~inner
    hs = np.minimum(H + 2, rise + 2)
    m.col(cheek, 0, hs, "gunmetal")
    m.col(cheek, hs - 0.5, hs, "white2")
    side = np.abs(X)
    m.col((side < hw - 1.5) & cheek, H, H + 0.5, "cyan_dim")          # the line that lights the treads
    m.col((side < hw - 1.5) & cheek, H + 0.5, H + 1, "gunmetal2")
    slope = np.clip((Y + 16) / 32.0 * rise + 1.4, 2, rise) + 2        # the rail's own line
    run = (side > hw - 1.0) & (side < hw - 0.0)
    post = run & ((np.mod(Y + 16, 5.33) < 0.99) | (Y > 15))
    m.col(post, hs, slope + 2.5, "gunmetal2")
    m.col(run & (np.mod(Y + 16, 5.33) >= 0.99) & (side > hw - 0.5), slope + 0.8, slope + 1.3, "steel2")
    m.col(run, slope + 2.5, slope + 3.5, "white")
    m.col(run & (side > hw - 0.5), slope + 3, slope + 3.5, "orange")
    for x0 in (-hw, hw - 2):                                 # the stringers' feet
        m.box(x0, -16, 0, x0 + 2, -15, 1, "gunmetal2")
        m.box(x0 + 0.5, -16, 2, x0 + 1.5, -15.5, 3, "orange")
    m.anchor("bottom", 0, -16)
    m.anchor("top", 0, 16)
    m.extra["rise"] = rise
    return m


def _low_wall2(h=7):
    """Partition wall 16 x 4 x h: white faces, gunmetal skirting and joint
    posts, orange cap (recoloured per shop)."""
    m = V.Model(16, 4, h)
    m.box(-8, -2, 0, 8, 2, h, "gunmetal2")
    for j in (0, 3):
        m.g[:, j, 1:h - 1] = M["white"]
        m.g[:, j, 0] = M["gunmetal2"]
        m.g[:, j, h - 2] = M["white2"]
    X, _Y = K.xy(m)
    seam = np.abs(X[:, 0] + 0.0) < 0.6
    m.g[np.nonzero(seam)[0][:1], 0, 1:h - 2] = M["white2"]
    m.g[np.nonzero(seam)[0][:1], 3, 1:h - 2] = M["white2"]
    for x in (-4.5, 3.5):
        i, _j = K.idx(m, x, 0)
        m.g[i:i + 2, 0, 0] = M["cyan_dim"]
        m.g[i:i + 2, 3, 0] = M["cyan_dim"]
    m.g[:, :, h - 1] = M["gunmetal"]
    m.g[:, 1:3, h - 1] = M["orange"]
    for x0 in (-8, 7):
        m.box(x0, -2, 0, x0 + 1, 2, h, "gunmetal")
        m.paint_top(K.rect_mask(m, x0, -2, x0 + 1, 2), "steel")
    return m


def build_doorway():
    """Shop-front partition with a centred 8-voxel door gap and two lamp posts."""
    m = _low_wall2(7)
    L = KL.Lights()
    X, _Y = K.xy(m)
    gap = np.abs(X[:, 0]) < 4
    m.g[gap] = 0
    for x0 in (-6, 4):
        m.box(x0, -2, 0, x0 + 2, 2, 7, "gunmetal")
        m.box(x0, -2, 0, x0 + 2, 2, 1, "gunmetal2")
        m.paint_top(K.rect_mask(m, x0, -2, x0 + 2, 2), "steel")
        xi = x0 + 1.5 if x0 < 0 else x0 + 0.5           # inner column (gap side)
        for yy in (-1.5, 1.5):
            for z in range(1, 6):
                K.vox(m, xi, yy, z, "cyan_dim")
        L.add(m, xi, -0.5, 6, "cyan")
        L.add(m, xi, 0.5, 6, "cyan")
    L.finish(m, beacon=False)
    m.anchor("door", 0, 0)
    return m


def build_mat():
    m = F.Model(12, 8, 1)
    m.soft = False
    m.block(-6, -4, 0, 6, 4, 0.5, "gunmetal2", r=1)
    X, Y = HB.xy(m)
    solid = m.g[:, :, 0] > 0
    inside = HB.rect(m, -5, -3, 5, 3)
    m.col(solid & ~inside, 0, 1, "orange")
    m.col(inside & (np.mod(X, 1.0) < 0.5), 0.5, 1, "dark")
    chev = (np.abs(np.abs(X) - (1.75 - Y)) < 0.75) & (np.abs(Y) < 2)      # points into the shop
    m.col(chev, 0, 1, "orange2")
    return m


# ---------------------------------------------------------------- animated characters


def _repose(src, sz, split, drop=0, shift=None):
    """Copy src into a new model of height sz: layers >= split move down by
    `drop` and forward (+x) by shift(z) voxels (lean); lower layers stay."""
    m = V.Model(src.sx, src.sy, sz)
    for z in range(src.sz):
        layer = src.g[:, :, z]
        if z < split:
            m.g[:, :, z] = layer
            continue
        dx = shift(z) if shift else 0
        lay = np.zeros_like(layer)
        if dx > 0:
            lay[dx:] = layer[:-dx]
        else:
            lay[:] = layer
        nz = z - drop
        if 0 <= nz < sz:
            sel = lay != 0
            m.g[:, :, nz][sel] = lay[sel]
    m.extra.update(src.extra)
    return m


def _climb_legs(m, s, raised_a=True):
    """Player climbing a step: one knee high (foot up and forward on the
    next tread), the other leg straight and planted."""
    for (y0, y1, up) in ((1, 3, raised_a), (-3, -1, not raised_a)):
        if up:
            m.box(2, y0, 3, 5, y1, 5, s["boot"], only_empty=True)       # foot on the step
            m.box(2, y0, 5, 4, y1, 8, s["shin"], only_empty=True)       # shin up to the knee
            m.box(0, y0, 7, 4, y1, 9, s["thigh"], only_empty=True)      # thigh forward
            m.box(3, y0, 8, 4, y1, 9, s["pad"], only_empty=True)        # knee pad
        else:
            m.box(-1, y0, 0, 2, y1, 2, s["boot"], only_empty=True)
            m.box(-1, y0, 2, 1, y1, 5, s["shin"], only_empty=True)
            m.box(-1, y0, 5, 1, y1, 8, s["thigh"], only_empty=True)


# ================================================================ trade exchange hall
# Dark premium expo / ship-dealer hall. "orange" / "orange2" are recoloured
# per brand by the game (livery): every brand accent below uses them.


def _platform(m, r, h, L, ring_r):
    """Round display platform of radius r, h tall (top layer h-1), with a
    1-voxel lower step ring (r-1..r, height 1)."""
    HB.disc(m, 0, 0, r, 0, 0.5, "gunmetal")
    HB.disc(m, 0, 0, r - 0.5, 0.5, 1, "gunmetal2")                    # the step's tread
    body = HB.disc(m, 0, 0, r - 1.0, 0, h, "orange2")
    HB.disc(m, 0, 0, r - 1.0, h - 2, h, "orange")
    HB.disc(m, 0, 0, r - 0.5, h - 1.5, h - 1, "gunmetal2")            # a rubbing strake round the livery
    HB.disc(m, 0, 0, r - 1.5, h - 0.5, h, "gunmetal")
    HB.disc(m, 0, 0, r - 2.5, h - 1, h, "dark")
    X, Y = HB.xy(m)
    d, a = np.hypot(X, Y), np.arctan2(Y, X)
    # plates: twelve sectors in three rings, a fine groove between them
    sector = np.abs(np.mod(a / (math.tau / 12) + 0.5, 1.0) - 0.5) * (math.tau / 12) * d
    groove = ((sector < 0.3) & (d > 3) & (d < ring_r - 1.5)) | (np.abs(d - r * 0.45) < 0.3) | (np.abs(d - r * 0.68) < 0.3)
    m.col(groove, h - 0.5, h, 0)
    m.col(groove, h - 1, h - 0.5, "gunmetal2")
    for rr in (r * 0.45 - 1.4, r * 0.68 + 1.4):                       # a screw at each corner of a plate
        for k in range(12):
            for s in (-1, 1):
                b = (k + 0.0) * math.tau / 12 + s * 1.3 / rr
                m.box(math.cos(b) * rr - 0.25, math.sin(b) * rr - 0.25, h - 0.5, math.cos(b) * rr + 0.25, math.sin(b) * rr + 0.25, h, "gunmetal")
    HB.disc(m, 0, 0, 2.6, h - 1, h, "gunmetal2")
    HB.disc(m, 0, 0, 1.4, h - 0.5, h, "gunmetal")
    # the ring of light: a bright core in a dim trough between two lips
    HB.disc(m, 0, 0, ring_r + 2.5, h - 0.5, h, "gunmetal", r0=ring_r - 1.5)
    HB.disc(m, 0, 0, ring_r + 2.0, h - 0.5, h, "cyan_dim", r0=ring_r - 1.0)
    HB.disc(m, 0, 0, ring_r + 1.0, h - 0.5, h, "cyan", r0=ring_r)
    for k in range(12):
        b = (k + 0.5) * math.tau / 12
        m.anchor("lights", (ring_r + 0.5) * math.cos(b), (ring_r + 0.5) * math.sin(b))
    for k in range(int(r * 0.75)):                                    # rivets round the rim
        b = k * math.tau / int(r * 0.75)
        m.box(math.cos(b) * (r - 2) - 0.25, math.sin(b) * (r - 2) - 0.25, h - 0.5, math.cos(b) * (r - 2) + 0.25, math.sin(b) * (r - 2) + 0.25, h, "steel2")
    return body


def build_platform():
    """Round raised display platform, diameter 64, 3 tall."""
    m = HB.tile(64, 64, 3)
    _platform(m, 32, 3, None, ring_r=27)
    m.anchor("centre", 0, 0)
    m.extra["top_z"] = 3
    return m


def build_platform_hero():
    """Hero platform, diameter 96, 4 tall, hazard rim segment on the south
    edge and four slender clamp pylons on the diagonals (lamps on top)."""
    m = HB.tile(96, 96, 19)
    _platform(m, 48, 4, None, ring_r=42)
    X, Y = HB.xy(m)
    d, ang = np.hypot(X, Y), np.degrees(np.arctan2(Y, X))
    south = (ang > -120) & (ang < -60)
    along = np.radians(ang) * 46
    s = np.mod(along + d, 4) < 2                                      # stripes that follow the rim
    for on, z0, z1 in (((d > 44.5) & (d < 47), 3.5, 4), ((d > 46) & (d < 47), 1, 2.5)):
        m.col(south & on & s, z0, z1, "hazard")
        m.col(south & on & ~s, z0, z1, "hazard_k")
    for k in range(4):                                                # clamp pylons at the diagonals
        a = math.pi / 4 + k * math.pi / 2
        bx, by = round(40 * math.cos(a)), round(40 * math.sin(a))
        ux, uy = -math.cos(a), -math.sin(a)
        m.block(bx - 2.5, by - 2.5, 4, bx + 2.5, by + 2.5, 5, "gunmetal", r=1, top="gunmetal2")
        m.block(bx - 1.5, by - 1.5, 5, bx + 1.5, by + 1.5, 6, "gunmetal2", r=0.5)
        HB.dots(m, [(bx + sx * 2 - 0.25, by + sy * 2 - 0.25, 5) for sx in (-0.9, 0.9) for sy in (-0.9, 0.9)], "steel")
        m.block(bx - 1, by - 1, 6, bx + 1, by + 1, 17, "steel2", r=0.5)
        m.box(bx - 0.5, by - 1, 6.5, bx + 0.5, by - 0.5, 16, "gunmetal2")
        for z, mat in ((9, "orange"), (15, "orange2")):
            m.block(bx - 1.5, by - 1.5, z, bx + 1.5, by + 1.5, z + 1, mat, r=0.5)
        m.bar((bx + ux, by + uy, 14), (bx + ux * 5, by + uy * 5, 13.4), 0.8, "gunmetal")
        m.bar((bx + ux, by + uy, 11), (bx + ux * 3.5, by + uy * 3.5, 13), 0.5, "gunmetal2")     # its strut
        m.dot(bx + ux * 5, by + uy * 5, 12.6, "cyan_dim", 0.8)
        m.block(bx - 1.5, by - 1.5, 17, bx + 1.5, by + 1.5, 18, "gunmetal", r=0.5)
        m.block(bx - 1, by - 1, 18, bx + 1, by + 1, 19, "lamp_white", r=0.5)
        m.box(bx - 1, by - 1, 18, bx + 1, by + 1, 18.5, "lamp_amber")
        m.anchor("lights", bx - 0.5, by - 0.5)
    m.anchor("centre", 0, 0)
    m.extra["top_z"] = 4
    return m


def build_ringlight():
    """Overhead oval ring light 80 x 56, 3 thick: gunmetal outer rim, wide
    lamp band, thin inner lip (hung high above the hero platform)."""
    m = V.Model(80, 56, 3)
    L = KL.Lights()
    outer = KI.ellipse_mask(m, 40, 28)
    rim_in = KI.ellipse_mask(m, 38, 26)
    band_in = KI.ellipse_mask(m, 34.5, 22.5)
    hole = KI.ellipse_mask(m, 33.5, 21.5)
    m.g[outer & ~hole, :] = M["gunmetal2"]
    m.g[outer & ~rim_in, 2] = M["gunmetal"]
    m.g[rim_in & ~band_in, :] = M["lamp_white"]
    core = KI.ellipse_mask(m, 37, 25) & ~KI.ellipse_mask(m, 35.5, 23.5)
    m.g[(rim_in & ~band_in) & ~core, 2] = M["white"]       # diffuser edges
    m.g[band_in & ~hole, 2] = M["gunmetal"]
    m.g[band_in & ~hole, 0:2] = M["steel2"]
    # hanger lugs on the rim
    for (x, y) in ((-39.5, 0), (39.5, 0), (0, 27.5), (0, -27.5)):
        K.vox(m, x, y, 2, "steel")
    for k in range(16):
        a = (k + 0.5) * math.tau / 16
        L.add(m, 36.2 * math.cos(a), 24.2 * math.sin(a), 2, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_screen():
    """Giant wall screen 64 x 3 x 32 standing on z=0, scene on the -y face:
    space gradient, stars, planet arc (lower right), white/livery ship with
    cyan engine glow. The ship flies: room_moves.py cuts it out by its colours."""
    m = F.Model(64, 3, 32)
    m.soft = False
    m.box(-32, -1.5, 0, 32, 1.5, 32, "gunmetal")
    m.box(-32, 0.5, 0, 32, 1.5, 32, "gunmetal2")
    m.box(-30, -1.5, 3, 30, -0.5, 30, 0)
    m.box(-30.5, -1.5, 2.5, 30.5, -1, 30.5, "steel2", only_solid=True)     # the lip of the frame
    rnd = random.Random(11)
    X, _Y, Z = (np.broadcast_to(q, m.g.shape)[:, 2, :] for q in m._grid())
    pic = m.g[:, 2, :]
    on = (np.abs(X) < 30) & (Z > 3) & (Z < 30)
    haze = F.noise3((m.sx, 1, m.sz), 9, 12)[:, 0, :] - 0.5
    v = (Z - 3) / 27 + haze * 0.3
    for lo, mat in ((-9, "engine_dim"), (0.16, "solar"), (0.52, "blue2"), (0.74, "glass"), (0.9, "dark")):
        pic[on & (v > lo)] = M[mat]
    for _ in range(80):                                               # stars, never in the ship's lane
        x, z = rnd.uniform(-29.5, 29), rnd.uniform(6, 29.5)
        if 14.5 < z < 26.5:
            continue
        i, k = int((x + 32) * 2), int(z * 2)
        pic[i, k] = M["solar_line" if rnd.random() < 0.6 else "helix_white"]
    d = np.hypot(X - 34, Z + 8)                                       # the planet, lower right
    band = np.floor((Z + X * 0.35 + haze * 5) / 1.7).astype(int) % 4
    for n, mat in enumerate(("teal2", "blue2", "tractor_dim", "teal2")):
        pic[on & (d < 23.7) & (band == n)] = M[mat]
    shade = (X - 34) + (Z + 8) * 0.4 > 6
    pic[on & (d < 23.7) & shade] = M["blue2"]
    pic[on & (d < 20.5) & shade] = M["dark"]
    pic[on & (d >= 23.7) & (d < 24.7)] = M["blue"]
    pic[on & (d >= 24.7) & (d < 25.3)] = M["tractor_dim"]
    # the ship, nose to the right
    x, z = X + 10, Z - 20
    hull = on & (x > -7) & (x < 14) & (np.abs(z) < 3.4 - np.clip(x - 6, 0, 8) * 0.36) & (z > -3.2 + np.clip(-x, 0, 9) * 0.1)
    fin = on & (x > 2.5) & (x < 10) & (z >= 2) & (z < 5.2) & (x - 3 > (z - 2) * 1.6) & (x < 10.5 - (z - 2) * 0.6)
    keel = on & (x > 3) & (x < 9) & (z <= -2) & (z > -4.6) & (x - 3 > -(z + 2) * 0.9) & (x < 9 + (z + 2) * 0.9)
    pic[fin | hull] = M["white"]
    pic[keel | (hull & (z < -1.3))] = M["white2"]
    pic[(hull & (z > 2.6)) | (fin & (z > 4.6))] = M["lamp_white"]
    pic[hull & (z > -0.6) & (z < 0.6) & (x > -5) & (x < 6)] = M["orange"]
    pic[hull & (np.abs(x - 7.5) < 0.3) | (hull & (np.abs(x + 1) < 0.3) & (z > 0.6))] = M["white2"]
    pic[on & (x > 9) & (x < 12.6) & (z > -0.4) & (z < 1.4) & hull] = M["gunmetal"]     # its cockpit
    pic[on & (x > 9.5) & (x < 12) & (z > 0.3) & (z < 1) & hull] = M["cyan_dim"]
    pic[on & (x > -8) & (x <= -6) & (np.abs(z) < 2.6)] = M["gunmetal"]
    for r, a, mat in ((2.2, 5, "engine_dim"), (1.5, 3.4, "cyan_dim"), (0.8, 2.2, "cyan")):
        pic[on & (x <= -8) & (x > -8 - a * (1 - (z / r) ** 2)) & (np.abs(z) < r)] = M[mat]
    # frame details: lit bottom edge, livery tab, top light line
    m.box(-26, -1.5, 1, 26, -1, 2, "cyan_dim")
    m.box(-3, -1.5, 0, 3, -1, 1, "orange")
    for x0 in (-31.5, 31):
        HB.dots(m, [(x0, -1.5, q) for q in (1, 10.5, 21, 31)], "steel")
    m.box(-30, -1.5, 31.5, 30, -0.5, 32, "gunmetal2")
    m.box(-28, 0, 31, 28, 1, 32, "orange2")
    for q in (-24.5, -8.5, 8.5, 24.5):
        m.anchor("lights", q, -1.5)
    m.anchor("lights", -18.5, -0.5)
    return m


def _hall_floor(m):
    """Dark gunmetal hall tile: plain top, one soft flush seam a shade lighter
    on the west (-x) and south (-y) edges, so tiling gives one seam per joint,
    and a flush screw in two corners."""
    m.box(-8, -8, 0, 8, 8, 2, "gunmetal2")
    m.paint_top(HB.rect(m, -8, -8, -7.5, 8) | HB.rect(m, -8, -8, 8, -7.5), "floor", 0.5)
    HB.dots(m, [(-6.5, -6.5, 1.5), (6, 6, 1.5)], "floor")
    return HB.xy(m)


def build_floor_dark():
    m = HB.tile()
    _hall_floor(m)
    return m


def _light_line(m, core, lip):
    m.paint_top(lip, "floor3", 0.5)
    m.col(core, 0, 2, "window_dim")
    m.col(core, 1, 2, "window")


def build_floor_line():
    """Light line along x through row j=8 (voxel y 0..1, just north of the
    centre) between two thin lips; runs west edge to east edge."""
    m = HB.tile()
    _hall_floor(m)
    _light_line(m, HB.rect(m, -8, 0, 8, 1), HB.rect(m, -8, -0.5, 8, 1.5))
    return m


def build_floor_line_corner():
    """Light line turning 90 degrees: from the WEST (-x) edge along row j=8
    (voxel y 0..1) to column i=7 (x -1..0), then down column i=7 to the
    SOUTH (-y voxel = game +y, camera side) edge."""
    m = V.Model(16, 16, 2)
    _hall_floor(m)
    line = K.rect_mask(m, -8, 0, 0, 1) | K.rect_mask(m, -1, -8, 0, 1)
    m.g[line, 1] = M["window"]
    m.g[line, 0] = M["window_dim"]
    return m


HALL_FONT = {
    "N": ["111", "101", "101", "101", "101"],
    "O": ["111", "101", "101", "101", "111"],
    "D": ["110", "101", "101", "101", "110"],
    "L": ["100", "100", "100", "100", "111"],
    "E": ["111", "100", "110", "100", "111"],
    "S": ["111", "100", "111", "001", "111"],
}


def build_noodlebar():
    """Street-food bar 48 x 14 x 22: counter facing -y with five stools,
    striped red awning, hanging amber lanterns, red neon NOODLES sign on top,
    steaming pots on the back counter. (Awning/sign use fixed reds, not the
    livery orange, so the stall keeps its own colours.)"""
    m = F.Model(48, 14, 22)
    X, Y, Z = m._grid()
    # back counter (cook side) with pots
    m.box(-22, 3, 0, 22, 7, 6.5, "gunmetal2")
    m.box(-22, 3, 6, 22, 7, 7, "steel2")
    for (px, r) in ((-15, 2.4), (-8, 2.0), (8, 2.4), (15, 2.0)):
        HB.disc(m, px, 5, r + 0.3, 7, 7.5, "ember")                   # the flame under it
        HB.disc(m, px, 5, r, 7.5, 9.5, "steel")
        HB.disc(m, px, 5, r + 0.4, 9.5, 10, "steel2", r0=r - 0.6)
        HB.disc(m, px, 5, r - 0.6, 9, 9.5, "ivory2")                  # broth
        m.box(px - r - 1, 4.6, 8.5, px - r, 5.4, 9, "dark")
        m.box(px + r, 4.6, 8.5, px + r + 1, 5.4, 9, "dark")
        for q in range(4):                                            # steam
            m.dot(px + 0.7 * math.sin(q * 1.7 + px), 5, 11 + q, "white" if q < 2 else "white2", 0.8 - q * 0.13)
    m.box(-2.5, 3.5, 7, 2.5, 6.5, 7.5, "gunmetal")                    # the wok on its burner
    HB.disc(m, 0, 5, 1.4, 7.5, 8, "furnace")
    HB.disc(m, 0, 5, 2.2, 8, 8.5, "dark", r0=1.0)
    m.anchor("lights", 0.5, 5)
    # front counter (customer side), facing -y
    m.box(-21, -2.5, 0, 21, 1, 1, "dark")
    m.box(-21, -2.5, 1, 21, 1, 7, "gunmetal2")
    m.box(-20.5, -3, 0.5, 20.5, -2.5, 1, "window_dim")                # foot glow
    slat = (np.abs(X) < 21) & (Y > -3) & (Y < -2.5) & (Z > 2) & (Z < 7)
    m.fill(slat, "red2")
    m.fill(slat & (np.mod(X, 1.5) < 0.5), 0)                          # boards, a gap between each two
    m.box(-21, -3, 4, 21, -2.5, 4.5, "rusty")
    for x in range(-18, 19, 6):
        m.box(x - 0.5, -3, 2, x + 0.5, -2.5, 7, "rusty")
    m.box(-22, -4, 7, 22, 1, 8, "ochre2")                             # wooden top
    m.box(-22, -4, 7, 22, -3.5, 8, "ochre")
    for y, x0, x1 in ((-2.5, -20, -3), (-1, 2, 19), (0.25, -14, 6)):
        m.box(x0, y, 7.5, x1, y + 0.5, 8, "rusty")
    for n, bx in enumerate((-16, -8, 0, 8, 16)):                      # bowls and chopsticks
        HB.disc(m, bx, -1.5, 1.0, 8, 8.5, "white2")
        HB.disc(m, bx, -1.5, 1.4, 8.5, 9, "white")
        HB.disc(m, bx, -1.5, 0.8, 8.5, 9, "ochre")
        m.box(bx - 0.5, -2.5, 9, bx + 2, -2, 9.5, "red2" if n % 2 else "bark2")
    seats = []
    for sx in (-16, -8, 0, 8, 16):                                    # stools
        HB.disc(m, sx, -6, 1.1, 0, 0.5, "gunmetal")
        HB.disc(m, sx, -6, 0.6, 0.5, 4, "steel2")
        HB.disc(m, sx, -6, 1.0, 1.5, 2, "steel2", r0=0.7)
        HB.disc(m, sx, -6, 1.05, 4, 4.5, "red")
        HB.disc(m, sx, -6, 0.95, 4.5, 5, "red2")
        seats.append((sx, -6))
    # awning posts and the striped awning (slopes down toward -y)
    for x in (-23, 22):
        m.box(x, 6, 0, x + 1, 7, 17, "gunmetal")
        m.box(x, -3, 7, x + 1, -2, 14, "gunmetal")
    top = 14.5 + (np.clip(Y, -3, 7) + 3) / 10 * 3
    cloth = (Y > -3) & (Z < top) & (Z > top - 1.0)
    odd = np.mod(np.floor((X + 24) / 4), 2) == 0
    m.fill(cloth & odd, "red")
    m.fill(cloth & ~odd, "rust")
    m.fill(cloth & (np.mod(X + 24, 4) < 0.5), "red2")                 # seams
    drop = 12.2 + 1.3 * np.abs(np.mod((X + 24) / 4, 1) - 0.5) * 2     # scalloped valance
    hem = (Y > -3.5) & (Y < -3) & (Z > drop) & (Z < 15)
    m.fill(hem & odd, "red2")
    m.fill(hem & ~odd, "rust2")
    # neon sign block on top
    m.box(-15.5, 1.5, 16, 15.5, 4, 22, "dark")
    m.box(-15.5, 1, 16, 15.5, 1.5, 16.5, "steel2")
    m.box(-15.5, 1, 21.5, 15.5, 1.5, 22, "red_glow_dim")
    for x in (-15.5, 15):
        m.box(x, 1, 16, x + 0.5, 1.5, 22, "steel2")
    for k, ch in enumerate("NOODLES"):                                # tubes standing off the board
        for r, row in enumerate(HALL_FONT[ch]):
            for c, bit in enumerate(row):
                if bit == "1":
                    x = -14 + k * 4 + c
                    m.box(x, 1, 20.5 - r, x + 1, 1.5, 21.5 - r, "red_glow")
    for x in (-10.5, -2.5, 5.5):
        m.anchor("lights", x, 1.5)
    for lx in (-18.5, -10.5, 11.5, 19.5):                             # paper lanterns under the awning
        m.box(lx - 0.25, -2.75, 11, lx + 0.25, -2.25, 14, "dark")
        m.ellipsoid((lx, -2.5, 9.6), (1.5, 1.3, 1.6), "window_dim")
        m.box(lx - 1, -3.4, 9, lx + 1, -1.6, 10.2, "lamp_amber", only_solid=True)
        HB.disc(m, lx, -2.5, 0.9, 11, 11.5, "red2")
        HB.disc(m, lx, -2.5, 0.8, 8, 8.5, "red2")
        m.anchor("lights", lx, -2.5)
    for (sx, sy) in seats:
        m.anchor("seats", sx, sy)
    return m


def rnd_ok(px, dz):
    return (int(px * 7 + dz * 3) % 5) != 0


def build_stairs_wide():
    return build_stairs(32)



# ================================================================ registry


MODELS = {
    "vx_int_floor": build_floor,
    "vx_int_floor_hazard": build_floor_hazard,
    "vx_int_floor_grate": build_floor_grate,
    "vx_int_wall_side": build_wall_side,
    "vx_int_wall_corner": build_wall_corner,
    "vx_int_wall_corner_low": build_wall_corner_low,
    "vx_int_wall_front": build_wall_front,
    "vx_int_sign_outfitter": build_sign_outfitter,
    "vx_holo_laser": build_holo_laser,
    "vx_holo_engine": build_holo_engine,
    "vx_holo_cargo": build_holo_cargo,
    "vx_holo_tractor": build_holo_tractor,
    "vx_holo_range": build_holo_range,
    "vx_holo_refine": build_holo_refine,
    "vx_holo_droneTech": build_holo_droneTech,
    "vx_holo_fleetPower": build_holo_fleetPower,
    "vx_holo_fuel": build_holo_fuel,
    "vx_int_lamp": build_lamp,
    "vx_chr_player_idle": lambda: build_character("player", "idle"),
    "vx_chr_player_walk0": lambda: build_character("player", "walk0"),
    "vx_chr_player_walk1": lambda: build_character("player", "walk1"),
    "vx_chr_player_walk0h": lambda: build_character("player", "walk0h"),
    "vx_chr_player_walk1h": lambda: build_character("player", "walk1h"),
    "vx_int_deck_slab": build_deck_slab,
    "vx_int_rail": build_rail,
    "vx_int_rail_side": build_rail_side,
    "vx_int_stairs": build_stairs,
    "vx_int_doorway": build_doorway,
    "vx_int_mat": build_mat,
    "vx_chr_player_climb0": lambda: build_character("player", "climb0"),
    "vx_chr_player_climb1": lambda: build_character("player", "climb1"),
    "vx_int_platform": build_platform,
    "vx_int_platform_hero": build_platform_hero,
    "vx_int_ringlight": build_ringlight,
    "vx_int_screen": build_screen,
    "vx_int_floor_dark": build_floor_dark,
    "vx_int_floor_line": build_floor_line,
    "vx_int_floor_line_corner": build_floor_line_corner,
    "vx_int_noodlebar": build_noodlebar,
    "vx_int_stairs_wide": build_stairs_wide,
}


def _finish_chr(build, seed):
    """v0.35: the one-piece people (your pilot, shopkeepers, crew) get the
    plants' surface: two-tone suit and metal, the colour slot dappled with
    its shade, panel undersides darker. Two layers of headroom so the
    helmet and hair tops shade as real voxel tops (a top at the sprite's
    depth bound reads as a flat side face)."""
    def b():
        m = KR.grow(build(), 2)
        return KR.finish(m, seed=seed, dapple=0.28, light=0.35, livery=0.34, shade=0.7,
                         keep=("dark", "ivory", "ivory2"), bump=0.08)
    return b


for _n in list(MODELS):
    if _n.startswith("vx_chr_"):
        MODELS[_n] = _finish_chr(MODELS[_n], sum(map(ord, _n)))


# v0.29 rough finish: hall floors are worn, uneven plating with variants
# (the game picks one per tile by position, src/art/vx_vary.gd)
KR.add_floor_variants(MODELS, "vx_int_floor_dark", build_floor_dark, 3, plates=0,
                      features=("hatch", "vent", "cable", "scuff"))
MODELS["vx_int_floor_line"] = KR.floor_tile(build_floor_line, 5)
MODELS["vx_int_floor_line_corner"] = KR.floor_tile(build_floor_line_corner, 6)
MODELS["vx_int_floor_hazard"] = KR.floor_tile(build_floor_hazard, 7)
MODELS["vx_int_floor_grate"] = KR.floor_tile(build_floor_grate, 8)
MODELS["vx_int_floor"] = KR.floor_tile(build_floor, 9)


# ================================================ white Concord showroom
# The same hall kit re-skinned for the bright Concord exchanges: dark metal
# becomes white panelling, amber light lines become Concord teal.
WHITE_SWAP = {"gunmetal2": "white", "gunmetal": "white2", "dark": "ivory2",
              "steel2": "white2", "window": "teal_glow", "window_dim": "teal_glow_dim",
              "cyan": "teal_glow", "cyan_dim": "teal_glow_dim"}


def whiten(build, extra=None):
    def b():
        m = build()
        g = m.g.copy()
        for a, w in dict(WHITE_SWAP, **(extra or {})).items():
            m.g[g == M[a]] = M[w]
        return m
    return b


HALL_KIT = (["vx_int_floor_dark"] + ["vx_int_floor_dark_v%d" % _k for _k in range(2, 8)] +
            ["vx_int_floor_line", "vx_int_platform", "vx_int_platform_hero", "vx_int_rail", "vx_int_wall_side",
             "vx_int_wall_front", "vx_int_stairs_wide", "vx_int_ringlight"])      # its back walls: walls.py
for _n in HALL_KIT:
    MODELS[_n + "_white"] = whiten(MODELS[_n], {"dark": "white2", "gunmetal": "white", "umbra_black": "ivory2", "steel": "ivory",
                                      "ore_grey": "ivory2", "rust2": "white2", "corv_navy2": "ivory2",
                                      "floor": "white2", "floor2": "white", "floor3": "white2"} if "floor" in _n
                                   else {"umbra_black": "ivory2"})


# ================================================ regional hall kits (task 5.7)
# The same hall kit re-skinned for each authority's stations
# (godot/src/stations/station_style.gd picks the kit by the system's
# authority): Clan holds in rusted iron and olive plate with Rustbanner
# green light lines, Swarm stations in black resin with violet seams and red
# glow, free ports in navy and gilt with warm amber light.
REGION_KITS = {
    "clan": {"gunmetal2": "olive2", "gunmetal": "rusty", "dark": "grime", "steel2": "rust_streak",
             "steel": "ochre2", "window": "green_glow_dim", "window_dim": "rust_halo",
             "cyan": "green_glow", "cyan_dim": "green_glow_dim", "umbra_black": "soot",
             "ore_grey": "ochre2", "corv_navy2": "olive2",
             "floor": "grime", "floor2": "soot", "floor3": "rust_streak"},
    "hive": {"gunmetal2": "umbra_black2", "gunmetal": "umbra_black", "dark": "red_dark", "steel2": "red2",
             "steel": "umbra_violet", "window": "red_glow_dim", "window_dim": "vharr_halo",
             "cyan": "umbra_seam", "cyan_dim": "red_glow_dim", "ore_grey": "umbra_violet",
             "rust2": "red2", "corv_navy2": "umbra_black2",
             "floor": "umbra_black", "floor2": "umbra_black2", "floor3": "umbra_violet"},
    "gilt": {"gunmetal2": "corv_navy2", "gunmetal": "corv_navy", "dark": "umbra_black2", "steel2": "gold2",
             "steel": "corv_gold", "cyan": "lamp_amber", "cyan_dim": "window_dim", "ore_grey": "gold2",
             "umbra_black": "corv_navy2",
             "floor": "corv_navy2", "floor2": "umbra_black2", "floor3": "corv_navy"},
    # one floor of a human station: the Oruun quarter (oruun.py)
    "oruun": {"gunmetal2": "oru_plum3", "gunmetal": "oru_indigo", "dark": "umbra_black2", "steel2": "gold2",
              "steel": "gold", "cyan": "oru_glow", "cyan_dim": "oru_glow2", "window": "oru_glow", "window_dim": "oru_glow2",
              "ore_grey": "oru_lilac2", "corv_navy2": "oru_plum3", "umbra_black": "oru_indigo2",
              "white": "oru_lilac", "white2": "oru_plum", "ivory": "oru_lilac2", "ivory2": "oru_plum",
              "orange": "oru_lilac", "orange2": "oru_lilac2", "hazard": "gold2", "hazard_k": "oru_plum3",
              "floor": "oru_stone", "floor2": "oru_stone2", "floor3": "oru_stone3"},
}


def recolour(build, swap):
    def b():
        m = build()
        g = m.g.copy()
        for a, w in swap.items():
            m.g[g == M[a]] = M[w]
        return m
    return b


for _kit, _swap in REGION_KITS.items():
    for _n in HALL_KIT:
        MODELS[_n + "_" + _kit] = recolour(MODELS[_n], _swap)


def resolve(a):
    if a in MODELS:
        return a
    for p in ("vx_int_", "vx_holo_", "vx_chr_", "vx_"):
        if p + a in MODELS:
            return p + a
    sys.exit("unknown model %s (choose from %s)" % (a, ", ".join(MODELS)))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [resolve(a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", *F.save(m, n, fast))


if __name__ == "__main__":
    main()
