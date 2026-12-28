"""Beltbreaker v0.24 SHIP STORAGE and CARGO HANDLING: cargo crates sized to
the hold grid, the little loader robots that carry them, and the fittings of
role-fitted ship interiors (lockers, see-through fridge, armour stand,
weapon wall and the guns hung on it, galley, med station, med bed, prisoner
cell, jump seat).

Run from the repo root:
    python3 art/voxel/pipeline/ship_storage.py [names...] [--fast]

Same grid and axes as interior.py / ship_interior.py: a floor tile is 16x16
voxels, x = east, +y voxel = NORTH, z = up; the camera sees top faces and
SOUTH (-y) faces, so wall fittings put their detailed face on -y.

Cargo crates: one hold cell is 8x8 voxels (half a deck tile), so a 1x1 crate
is 7x7, a 1x2 crate 7x15 (long in y) and a 2x2 crate 15x15. Their body is
"orange" (the game's livery swap recolours it for freight and contraband)
with a "vein" label band, which the shader paints in the tint index's
colour: the ore's own colour for ore crates.

The armour stand shares the character layer box (14x12x22, feet at z=0,
facing +x), so the game draws a stored vx_chr_torso_* / vx_chr_helmet_*
layer straight on top of it. The guns hung in front of the weapon wall
(vx_int_gun_*) come from guns.py.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import interior as I  # noqa: E402
import finer as F  # noqa: E402
import hall_bits as HB  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M


# ================================================================ crates


def _crate(sx, sy, h):
    m = V.Model(sx + 1, sy + 1, h + 1)
    hx, hy = sx / 2.0, sy / 2.0
    I._crate(m, -hx, -hy, 0, hx, hy, h, "orange", edge="gunmetal2", top="orange2")
    # label band round the middle (ore colour / freight colour)
    zb = max(2, h // 2 - 1)
    KI.shell_paint(m, zb, zb + 2, "vein")
    # corner posts stay dark over the band
    X, Y = K.xy(m)
    corner = ((np.abs(X + hx - 0.5) < 0.1) | (np.abs(X - hx + 0.5) < 0.1)) & \
             ((np.abs(Y + hy - 0.5) < 0.1) | (np.abs(Y - hy + 0.5) < 0.1))
    m.g[corner, 0:h] = M["gunmetal2"]
    # lid: cross straps
    m.paint_top(K.rect_mask(m, -0.5, -hy + 1, 0.5, hy - 1), "gunmetal2")
    if sx > 8:
        m.paint_top(K.rect_mask(m, -hx + 1, -0.5, hx - 1, 0.5), "gunmetal2")
    return m


# ================================================================ loader robot


# ================================================================ storage


def build_fridge(fill):
    """See-through fridge: a lit cabinet with a glass front and four shelves;
    `fill` (0..4) shelves hold food packs."""
    m = F.Model(14, 9, 24)
    m.block(-7, -4.5, 1, 7, 4.5, 24, "white2", r=0.5)
    m.block(-6.5, -4, 0, 6.5, 4.5, 1, "dark", r=0.5)
    m.box(-6, -4.5, 2, 6, 3.5, 22, 0)
    m.box(-6, 3, 2, 6, 3.5, 22, "cyan_dim")
    for x in (-3, 0, 3):
        m.box(x - 0.25, 3, 2, x + 0.25, 3.5, 22, "engine_dim")
    shelves = (4, 9, 14, 19)
    for z in shelves:
        m.box(-6, -3.5, z - 0.5, 6, 3.5, z, "glass")
        m.box(-6, -4, z - 0.5, 6, -3.5, z, "solar_line")
    rng = np.random.RandomState(7)
    foods = ("orange", "lamp_green_dim", "red", "gold", "teal", "ivory", "blue")
    for si, z in enumerate(shelves):
        x = -5.5
        while x < 5:
            w = 2 if rng.rand() < 0.6 else 3
            hgt = 2 + rng.randint(0, 3)
            mat = foods[rng.randint(0, len(foods))]
            y1 = 1 + rng.randint(0, 2)
            x1 = min(x + w - 0.5, 6)
            if si < fill:
                z1 = min(z + hgt, 21.5)
                if hgt == 4 and w == 2:                      # a bottle
                    HB.disc(m, x + 0.75, -1.8, 0.85, z, z + 2.5, mat)
                    HB.disc(m, x + 0.75, -1.8, 0.45, z + 2.5, min(z + 3.5, 21.5), mat)
                    m.box(x + 0.5, -2.05, min(z + 3, 21), x + 1, -1.55, min(z + 3.5, 21.5), "steel")
                    m.box(x, -3, z + 1, x + 1.5, -2.5, z + 1.5, "stencil")
                else:                                        # a pack with its label
                    m.box(x, -3, z, x1, y1, z1, mat)
                    m.box(x, -3, z1 - 0.5, x1, y1, z1, "white2")
                    m.box(x + 0.5, -3, z + 0.5, x1 - 0.5, -2.5, z + 1, "stencil")
            x += w
    for x in (-7, 6):                                        # the door's frame, its seal and handle
        m.box(x, -4.5, 1.5, x + 1, -4, 23, "white")
    m.box(-6.5, -4.5, 21.5, 6.5, -4, 22, "gunmetal")
    m.box(-7, -4.5, 1, 7, -4, 2, "gunmetal")
    for q in (-4, -2, 0, 2):
        m.box(q, -4.5, 1, q + 1.5, -4, 1.5, "dark")
    m.box(5.5, -4.5, 9, 6, -4, 15, "steel")
    m.box(5, -4.5, 9, 5.5, -4, 9.5, "steel2")
    m.box(5, -4.5, 14.5, 5.5, -4, 15, "steel2")
    m.box(-4.5, 1, 21.5, 4.5, 3, 22, "lamp_white")
    m.box(-6, -4.5, 22.5, -4.5, -4, 23, "cyan")
    m.anchor("lights", 0.5, 2.5)
    m.anchor("lights", -5.5, -4)
    return m


def build_armour_stand():
    """Armour stand in the character layer box: a base plate, a post and a
    dark mannequin torso and head form, facing +x."""
    m = F.Model(14, 12, 22)
    m.soft = False
    m.block(-4, -4, 0, 4, 4, 0.5, "gunmetal2", r=1.5)
    m.block(-4, -4, 0.5, 4, 4, 1, "orange", r=1.5)
    m.block(-3.5, -3.5, 0.5, 3.5, 3.5, 1, "gunmetal2", r=1.5)
    m.cylinder((0, 0, 1), 1.4, 0.5, "z", "gunmetal")
    m.cylinder((0, 0, 1), 0.8, 7.5, "z", "steel2")
    m.cylinder((0, 0, 5), 1.1, 0.5, "z", "gunmetal")
    X, Y, Z = m._grid()
    w = 2.2 + np.clip(Z - 8, 0, 3.5) * 0.3 - np.clip(Z - 12, 0, 1) * 1.2       # a waist, a chest, shoulders
    d = 1.5 + np.clip(Z - 8, 0, 3) * 0.17
    m.fill((Z > 8) & (Z < 13) & ((Y / w) ** 2 + (X / d) ** 2 < 1.15), "gunmetal")
    m.fill((Z > 8) & (Z < 13) & ((Y / w) ** 2 + (X / d) ** 2 < 1.15) & (np.abs(Y) < 0.3) & (X > 0), "gunmetal2")
    m.cylinder((0, 0, 13), 0.8, 1, "z", "steel2")
    m.ellipsoid((0, 0, 16), (1.9, 1.8, 2.2), "gunmetal")
    for s in (-1, 1):
        m.bar((0, s * 2.6, 12), (0, s * 3.7, 12), 0.7, "steel2")
        m.dot(0, s * 3.8, 12, "steel", 0.7)
    m.extra["facing"] = "+x"
    return m


def build_weapon_wall():
    """Weapon wall: a 32-wide pegboard panel against the north wall with four
    lit gun slots (the game hangs a gun model in front of each)."""
    m = F.Model(32, 5, 22)
    m.box(-16, -1, 0, 16, 2.5, 22, "gunmetal2")
    m.box(-16, -2.5, 0, 16, 2.5, 1.5, "gunmetal")
    m.box(-16, -2.5, 1.5, 16, -1, 2, "steel2")
    m.box(-15, -1.5, 2, 15, -1, 20, "white2")
    X, Y, Z = m._grid()
    for i in range(4):
        cx = -12 + i * 8
        m.box(cx - 3.25, -1.5, 2.5, cx + 3.25, -1, 19.5, 0)               # a sunk bay for each gun
        m.box(cx - 3.25, -1, 2.5, cx + 3.25, -0.5, 19.5, "white2")
        m.fill((np.abs(X - cx) < 2.8) & (Y > -1) & (Y < -0.5) & (Z > 5) & (Z < 15.5) & (np.mod(X - cx, 1.5) < 0.5) & (np.mod(Z, 1.5) < 0.5), "steel2")
        for z in (3, 16):                                    # the brackets
            m.box(cx - 2, -1.5, z, cx + 2, -0.5, z + 1, "steel")
            m.box(cx - 2, -2, z + 0.5, cx - 1.5, -1.5, z + 1.5, "gunmetal")
            m.box(cx + 1.5, -2, z + 0.5, cx + 2, -1.5, z + 1.5, "gunmetal")
        m.box(cx - 1.5, -1.5, 18.5, cx + 2, -1, 19.5, "cyan_dim")
        m.anchor("lights", cx + 0.5, -0.5)
    m.box(-16, -1.5, 20, 16, -1, 22, "orange")
    m.box(-16, -1.5, 20, 16, -1, 20.5, "orange2")
    m.box(-16, -1, 21, 16, 2.5, 22, "gunmetal")
    HB.dots(m, [(x, -1.5, 21) for x in (-15, -5, 4.5, 14.5)], "steel")
    return m


# ================================================================ fittings


def build_galley():
    """Ship's galley: a 32-wide counter on the north wall with a hob, a sink,
    a kettle and wall cupboards."""
    m = F.Model(32, 10, 20)
    m.box(-16, -2.5, 1, 16, 5, 8, "white2")
    m.box(-15.5, -2, 0, 15.5, 5, 1, "dark")
    for x0 in (-15, -7, 1, 9):
        m.box(x0 - 0.5, -3, 1.5, x0 + 6.5, -2.5, 7.5, "white")
        m.box(x0, -3, 2, x0 + 6, -2.5, 7, "white2")          # a framed door
        m.box(x0 + 0.5, -3, 2.5, x0 + 5.5, -2.5, 6.5, "white")
        m.box(x0 + 5, -3.5, 4, x0 + 5.5, -3, 6.5, "gunmetal2")
    m.box(-15, -3, 2, -9, -2.5, 7, "gunmetal2")              # the first one is the oven
    m.box(-14.5, -3, 2.5, -9.5, -2.5, 5.5, "ember")
    m.box(-14.5, -3.5, 6, -9.5, -3, 6.5, "steel")
    m.block(-16, -4, 8, 16, 5, 9, "steel", r=0.5)
    m.box(-15.5, -3.5, 8.5, 15.5, 4.5, 9, "steel2")
    # hob and sink
    m.block(-14, -2.5, 8.5, -3.5, 3, 9, "dark", r=0.5)
    for cx in (-11, -6):
        HB.disc(m, cx, 0.2, 2.1, 8.5, 9, "ember", r0=1.5)
        HB.disc(m, cx, 0.2, 1.0, 8.5, 9, "ember", r0=0.5)
    m.box(-9, -3.2, 8.5, -8.5, -2.7, 9, "steel")
    m.block(2.5, -2.5, 8.5, 10.5, 3, 9, "steel", r=0.5)
    m.box(3, -2, 7.5, 10, 2.5, 9, 0)
    m.box(3, -2, 7, 10, 2.5, 7.5, "glass")
    m.box(6, 0, 7, 6.5, 0.5, 7.5, "dark")
    m.box(8.5, 3, 9, 9, 3.5, 12.5, "steel")                  # the tap
    m.box(8.5, 0.5, 12, 9, 3, 12.5, "steel")
    m.box(8.5, 0.5, 11, 9, 1, 12, "steel")
    # kettle and pot
    m.cylinder((13.5, -0.5, 9), 1.6, 2.5, "z", "orange", r2=1.1)
    m.box(13, -1, 11.5, 14, 0, 12, "gunmetal2")
    m.bar((12, -0.5, 10), (11, -0.5, 11.2), 0.4, "orange2")
    m.bar((14.6, -0.5, 9.8), (15.3, -0.5, 11.2), 0.35, "gunmetal2")
    m.cylinder((-11, 0.2, 9), 1.8, 2, "z", "steel2")
    m.cylinder((-11, 0.2, 11), 1.5, 0.5, "z", "steel")
    m.box(-11.25, 0, 11.5, -10.75, 0.5, 12, "dark")
    m.box(-9.3, 0, 10, -7.5, 0.5, 10.5, "dark")
    # splashback, wall cupboards, a strip of light under them
    m.box(-16, 4.5, 9, 16, 5, 13, "helix_white2")
    for x in range(-14, 16, 2):
        m.box(x, 4.5, 9, x + 0.5, 5, 13, "white2")
    m.box(-16, 4.5, 11, 16, 5, 11.5, "white2")
    m.box(-16, 3, 13.5, 16, 5, 20, "white")
    for x0 in (-15.5, -7.5, 0.5, 8.5):
        m.box(x0, 2.5, 14.5, x0 + 7, 3, 19.5, "white2")
        m.box(x0 + 0.5, 2.5, 15, x0 + 6.5, 3, 19, "white")
        m.box(x0 + 3, 2, 15, x0 + 4, 2.5, 15.5, "gunmetal2")
    m.box(-16, 2.5, 13.5, 16, 3, 14, "orange")
    m.box(-6, 3, 13, 6, 4, 13.5, "lamp_white")
    m.anchor("lights", 0.5, 3.5)
    return m


def build_med_bed():
    """Med bay bed (long in y) with a scanner arch over the pillow end."""
    m = F.Model(14, 28, 18)
    m.block(-5, -12, 0, 5, 12, 1.5, "dark", r=1)
    m.block(-6, -13, 1.5, 6, 13, 3, "gunmetal", r=1.5)
    m.block(-6, -13, 3, 6, 13, 6, "white", r=1.5)
    X, Y, Z = m._grid()
    m.fill((Z > 3) & (Z < 4), "lamp_green_dim", only_solid=True)
    m.box(-3, -13, 4, 3, -12.5, 5.5, "white2")               # a chart at its foot
    m.box(-2.5, -13, 4.5, 1, -12.5, 5, "teal")
    m.block(-5, -12, 6, 5, 12, 7, "ivory", r=1.5)
    m.fill((Z > 6.5) & (Z < 7) & (np.mod(Y, 4) < 0.5) & (Y < 6) & (np.abs(X) < 5), "ivory2", only_solid=True)
    m.block(-5.5, -11, 6.5, 5.5, 0, 7.5, "ivory2", r=1)      # a folded blanket
    m.block(-5.5, -1, 6.5, 5.5, 0.5, 8, "white2", r=0.5)
    m.block(-4, 7.5, 7, 4, 12, 8.5, "white", r=1.5)
    for x in (-6.5, 6):                                      # side rails
        for y in (-7, 0, 4.5):
            m.box(x, y, 3.5, x + 0.5, y + 0.5, 8.5, "steel2")
        m.box(x, -7, 8.5, x + 0.5, 5, 9, "steel")
    # scanner arch at the north end
    arch = (Y > 6) & (Y < 9) & (np.hypot(X, np.maximum(Z - 11, 0)) < 7) & (np.hypot(X, np.maximum(Z - 11, 0)) > 5.5)
    m.fill(arch, "white2")
    m.fill(arch & (Y < 6.5), "white")
    m.fill((Y > 7) & (Y < 8) & (np.hypot(X, np.maximum(Z - 11, 0)) <= 5.5) & (np.hypot(X, np.maximum(Z - 11, 0)) > 5) & (Z > 9), "cyan")
    m.box(-1.5, 5.5, 16, 1.5, 6, 17.5, "gunmetal2")
    m.box(-1, 5.5, 16.5, 1, 6, 17, "cyan_dim")
    m.anchor("lights", 0.5, 7.5)
    m.box(-6.5, -12.5, 4.5, -5.5, -11.5, 5.5, "lamp_green")
    m.anchor("lights", -6.5, -12.5)
    return m


def build_cell():
    """Prisoner cell: a barred cage two tiles wide and one and a half deep
    with a bench and a red lock light, open to the camera above."""
    m = F.Model(30, 22, 20)
    m.soft = False
    m.box(-15, -11, 0, 15, 11, 1, "dark")
    X, Y = HB.xy(m)
    m.paint_top((np.mod(X, 5) < 0.5) | (np.mod(Y, 5) < 0.5), "gunmetal2", 0.5)
    HB.disc(m, 7, -3, 1.6, 0.5, 1, "steel2")                 # a drain
    HB.disc(m, 7, -3, 1.1, 0.5, 1, "umbra_black")
    for x in (-15, 13.5):                                    # corner posts on their plates
        for y in (-11, 9.5):
            m.box(x, y, 0, x + 1.5, y + 1.5, 20, "gunmetal")
            m.box(x, y, 1, x + 1.5, y + 1.5, 2, "steel2")
    for z0, z1 in ((1, 2), (9.5, 10.5), (18.5, 20)):         # sill, waist and top rail
        m.box(-15, -11, z0, 15, -10, z1, "gunmetal")
        m.box(-15, -11, z0, -14, 11, z1, "gunmetal")
        m.box(14, -11, z0, 15, 11, z1, "gunmetal")
    m.box(-15, 10, 18.5, 15, 11, 20, "gunmetal")
    for x in range(-13, 14, 3):                              # round bars
        m.cylinder((x + 0.5, -10.5, 1), 0.55, 17.5, "z", "steel")
    for y in range(-9, 10, 3):
        m.cylinder((-14.5, y + 0.5, 1), 0.55, 17.5, "z", "steel")
        m.cylinder((14.5, y + 0.5, 1), 0.55, 17.5, "z", "steel")
    # back wall and bench inside
    m.box(-14, 9.5, 1, 14, 11, 19, "gunmetal2")
    for x in (-7, 0, 7):
        m.box(x, 9.5, 1, x + 0.5, 10, 18.5, "dark")
    for q in range(9):                                       # days scratched on the wall
        m.box(8.5 + q * 0.5 + q // 5, 9.5, 11 + q % 2 * 0.5, 8.75 + q * 0.5 + q // 5, 10, 13, "steel2")
    m.box(-12, 4, 4, 4, 9.5, 5, "steel2")
    for x in (-11.5, 2.5):
        m.box(x, 4.5, 1, x + 1, 9, 4, "gunmetal")
    m.block(-11.5, 4, 5, 3.5, 9, 6, "olive", r=0.5)
    m.box(-7, 4, 5.5, -6.5, 9, 6, "olive2")
    m.block(-11.5, 4.5, 6, -8, 8.5, 7, "fabric_oat2", r=0.5)
    m.cylinder((10, 7, 1), 1.8, 3.5, "z", "steel2")          # a bucket
    m.cylinder((10, 7, 3), 1.4, 2, "z", 0)
    # door with a lock light
    for x in (-5, 4.5):
        m.box(x, -11, 1, x + 0.5, -10, 18.5, "steel2")
    m.box(-2, -11, 7.5, 2, -10, 12, "hazard")
    HB.face_stripes(m, -2, 2, 7.5, 8.5, -11, period=2)
    m.box(-1.5, -11, 9, 1.5, -10.5, 11, "gunmetal2")
    m.box(-0.5, -11, 9.5, 0.5, -10.5, 10.5, "dark")
    m.box(-0.5, -11, 12, 1.5, -10, 13, "lamp_red")
    m.anchor("lights", 0.5, -10.5)
    return m


def build_jump_seat():
    """Fold-down jump seat with a harness, against a side wall (faces
    south)."""
    m = F.Model(10, 8, 16)
    m.box(-5, 2, 0, 5, 4, 16, "gunmetal")
    m.box(-4.5, 1.5, 0.5, 4.5, 2, 4.5, "gunmetal2")
    HB.dots(m, [(x, 1.5, z) for x in (-4.25, 3.75) for z in (1, 15)], "steel")
    for x in (-3.5, 2.5):                                    # the struts it folds on
        m.bar((x + 0.5, 1.8, 2), (x + 0.5, -1.5, 5), 0.5, "steel2")
    m.block(-4, -3, 5, 4, 2, 6, "gunmetal2", r=0.5)
    m.block(-3.5, -2.5, 6, 3.5, 1.5, 7, "dark", r=0.5)
    m.box(-0.25, -2.5, 6.5, 0.25, 1.5, 7, "gunmetal2")
    m.block(-4, 1, 7.5, 4, 2, 14.5, "dark", r=0.5)
    m.box(-3.5, 0.5, 8, 3.5, 1, 11, "gunmetal2")
    m.block(-2.5, 0.5, 13, 2.5, 2, 15.5, "gunmetal2", r=0.5)
    for s in (-1, 1):                                        # harness down to the buckle
        m.bar((s * 2.2, 0.4, 13.5), (s * 1.8, 0.2, 9), 0.5, "orange")
        m.bar((s * 1.8, 0.2, 9), (s * 0.4, -0.2, 7.4), 0.5, "orange2")
    m.box(-1, -0.5, 7, 1, 0.5, 8, "steel")
    m.box(-0.25, -0.5, 7.25, 0.25, 0, 7.75, "red")
    m.box(-0.5, 1.5, 15.5, 1.5, 3, 16, "lamp_amber")
    m.anchor("lights", 0.5, 3.5)
    return m


MODELS = {
    "vx_int_armour_stand": build_armour_stand,
    "vx_int_weapon_wall": build_weapon_wall,
    "vx_int_galley": build_galley,
    "vx_int_med_bed": build_med_bed,
    "vx_int_cell": build_cell,
    "vx_int_jump_seat": build_jump_seat,
}
for _f in range(5):
    MODELS["vx_int_fridge_%d" % _f] = (lambda f=_f: build_fridge(f))
# the guns on the walls (vx_int_gun_*) come from guns.py, one model per gun


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_int_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", *F.save(m, n, fast))


if __name__ == "__main__":
    main()
