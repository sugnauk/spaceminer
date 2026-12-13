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
layer straight on top of it. Guns (vx_int_gun_*) stand upright, profile in
the x-z plane, to hang in front of the weapon wall.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import interior as I  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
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


def build_crate_1x1():
    return _crate(7, 7, 7)


def build_crate_1x2():
    return _crate(7, 15, 7)


def build_crate_2x2():
    return _crate(15, 15, 10)


# ================================================================ loader robot


def build_loader_bot():
    """Loader robot: a low tracked chassis with a lift deck on top (a crate
    rides on it, drawn by the game ~9 voxels up), a sensor head on the
    front (+x) and hazard stripes. Faces +x."""
    m = V.Model(14, 12, 12)
    L = KL.Lights()
    # tracks
    for y0, y1 in ((-6, -3), (3, 6)):
        KI.round_box(m, -6, y0, 0, 6, y1, 4, "dark")
        for x in range(-5, 6, 2):
            m.box(x, y0, 3, x + 1, y1, 4, "gunmetal2")
    # chassis
    m.box(-5, -3, 2, 5, 3, 7, "gunmetal")
    KI.shell_paint(m, 4, 6, "hazard")
    for x in range(-5, 6, 2):
        m.box(x, -3, 4, x + 1, 3, 6, "hazard_k", only_solid=True)
    # lift scissor and deck
    m.box(-2, -2, 7, 2, 2, 8, "steel2")
    m.box(-5, -4, 8, 5, 4, 9, "steel")
    m.paint_top(K.rect_mask(m, -5, -4, 5, 4), "steel")
    m.paint_top(K.ring_of_rect(m, -5, -4, 5, 4), "orange")
    # sensor head at the front
    m.box(5, -2, 5, 7, 2, 11, "white")
    m.box(6, -2, 9, 7, 2, 10, "dark")
    L.add(m, 6.5, -1.5, 9, "cyan")
    L.add(m, 6.5, 1.5, 9, "cyan")
    L.add(m, -5.5, 0.5, 7, "lamp_amber")
    L.finish(m, beacon=False)
    m.extra["facing"] = "+x"
    m.extra["deck_z"] = 9
    return m


# ================================================================ storage


def build_locker():
    """Tall double locker against a wall (detailed face south)."""
    m = V.Model(14, 8, 22)
    L = KL.Lights()
    m.box(-7, -4, 0, 7, 4, 22, "gunmetal")
    m.box(-7, -4, 0, 7, 4, 1, "dark")
    KI.face_cells(m, -6, -0.5, 1, 21, "white")
    KI.face_cells(m, 0.5, 6, 1, 21, "white")
    KI.face_cells(m, -0.5, 0.5, 1, 21, "gunmetal2")
    for x0 in (-5, 2):
        for z in (17, 15):
            KI.face_cells(m, x0, x0 + 3, z, z + 1, "gunmetal2")
        KI.face_cells(m, x0 + 2, x0 + 3, 9, 11, "steel2")
    KI.face_cells(m, -6, 6, 2, 3, "orange")
    m.paint_top(K.rect_mask(m, -7, -4, 7, 4), "gunmetal2")
    L.add(m, -1.5, -3.5, 19, "lamp_green")
    L.finish(m, beacon=False)
    return m


def build_locker_tiny():
    """A fighter's tiny locker: one narrow door, a flight-kit shelf."""
    m = V.Model(10, 7, 16)
    L = KL.Lights()
    m.box(-5, -3.5, 0, 5, 3.5, 16, "gunmetal")
    KI.face_cells(m, -4, 4, 1, 15, "white")
    for z in (12, 10):
        KI.face_cells(m, -3, 3, z, z + 1, "gunmetal2")
    KI.face_cells(m, 2, 3, 6, 8, "steel2")
    KI.face_cells(m, -4, 4, 2, 3, "orange")
    L.add(m, -2.5, -3, 14, "lamp_green")
    L.finish(m, beacon=False)
    return m


def build_fridge(fill):
    """See-through fridge: a lit cabinet with a glass front and four shelves;
    `fill` (0..4) shelves hold food packs."""
    m = V.Model(14, 9, 24)
    L = KL.Lights()
    m.box(-7, -4.5, 0, 7, 4.5, 24, "white2")
    # hollow: inside open to the south (the glass), lit
    m.box(-6, -4.5, 2, 6, 3.5, 22, "empty")
    m.box(-6, 2.5, 2, 6, 3.5, 22, "cyan_dim")
    shelves = (4, 9, 14, 19)
    for z in shelves:
        m.box(-6, -3.5, z - 1, 6, 3.5, z, "glass")
    rng = np.random.RandomState(7)
    foods = ("orange", "lamp_green_dim", "red", "gold", "teal", "ivory", "blue")
    for si, z in enumerate(shelves):
        if si >= fill:
            continue
        x = -5.5
        while x < 5:
            w = 2 if rng.rand() < 0.6 else 3
            hgt = 2 + rng.randint(0, 3)
            mat = foods[rng.randint(0, len(foods))]
            m.box(x, -3, z, min(x + w, 6), 1 + rng.randint(0, 2), z + hgt, mat)
            x += w + 0.0
    # glass frame: thin edges at the south face (corners and top)
    m.box(-7, -4.5, 0, -6, 4.5, 24, "white")
    m.box(6, -4.5, 0, 7, 4.5, 24, "white")
    m.box(-7, -4.5, 22, 7, 4.5, 24, "white")
    m.box(-7, -4.5, 0, 7, 4.5, 2, "gunmetal")
    m.box(5, -4.5, 9, 6, -3.5, 15, "steel")              # door handle
    L.add(m, 0.5, 2.5, 21, "lamp_white")
    L.add(m, -5.5, -4, 23, "cyan")
    L.finish(m, beacon=False)
    return m


def build_armour_stand():
    """Armour stand in the character layer box: a base plate, a post and a
    dark mannequin torso and head form, facing +x."""
    m = V.Model(14, 12, 22)
    m.box(-4, -4, 0, 4, 4, 1, "gunmetal2")
    m.paint_top(K.ring_of_rect(m, -4, -4, 4, 4), "orange")
    m.box(-1, -1, 1, 1, 1, 8, "steel2")
    m.box(-2, -3, 8, 2, 3, 13, "gunmetal")
    m.box(-1, -1, 13, 1, 1, 14, "steel2")
    KI.round_box(m, -2, -2, 14, 2, 2, 18, "gunmetal")
    for yy in ((-4, -3), (3, 4)):
        m.box(-1, yy[0], 11, 1, yy[1], 13, "steel2")
    m.extra["facing"] = "+x"
    return m


def build_weapon_wall():
    """Weapon wall: a 32-wide pegboard panel against the north wall with four
    lit gun slots (the game hangs a gun model in front of each)."""
    m = V.Model(32, 5, 22)
    L = KL.Lights()
    m.box(-16, -1, 0, 16, 2.5, 22, "gunmetal2")
    m.box(-16, -2.5, 0, 16, 2.5, 2, "gunmetal")
    KI.face_cells(m, -15, 15, 2, 21, "white2", j=1)
    m.paint_top(K.rect_mask(m, -16, -1, 16, 2.5), "gunmetal")
    KI.face_cells(m, -16, 16, 20, 22, "orange", j=1)
    for i in range(4):
        cx = -12 + i * 8
        KI.face_cells(m, cx - 2, cx + 2, 3, 4, "steel", j=1)
        KI.face_cells(m, cx - 2, cx + 2, 16, 17, "steel", j=1)
        L.add(m, cx + 0.5, -0.5, 19, "cyan_dim")
    L.finish(m, beacon=False)
    return m


GUNS = {
    # key: (height, width, body, accent)
    "pistol": (8, 4, "gunmetal", "steel"),
    "smg": (11, 5, "gunmetal2", "orange"),
    "rifle": (15, 4, "gunmetal", "olive"),
    "shotgun": (14, 5, "dark", "brass"),
    "energy": (14, 5, "white", "cyan"),
}


def build_gun(key):
    """A personal weapon standing upright on its stock (barrel up), its
    profile in the x-z plane facing the camera."""
    h, w, body, acc = GUNS[key]
    m = V.Model(8, 4, 16)
    # stock / grip at the bottom, receiver, barrel to the top
    m.box(-2, -1, 0, 1, 1, 3, body)
    m.box(-1, -1, 3, 2, 1, h * 0.55, body)
    m.box(0, -1, 3, 0 + (w - 2), 1, 5, acc)
    m.box(-0.5, -0.5, h * 0.55, 0.5, 0.5, h, "steel")
    m.box(-1, -1, h * 0.4, 1, 1, h * 0.5, acc)
    if key == "shotgun":
        m.box(-1, -1, h * 0.55, 1, 1, h * 0.75, "brass")
    if key == "energy":
        m.box(-0.5, -1, h * 0.6, 0.5, 1, h - 1, "cyan")
    if key == "rifle":
        m.box(1, -1, h * 0.45, 2, 1, h * 0.5 + 2, "steel2")
    return m


# ================================================================ fittings


def build_galley():
    """Ship's galley: a 32-wide counter on the north wall with a hob, a sink,
    a kettle and wall cupboards."""
    m = V.Model(32, 10, 20)
    L = KL.Lights()
    m.box(-16, -3, 0, 16, 5, 8, "white2")
    m.box(-16, -4, 8, 16, 5, 9, "steel")
    m.paint_top(K.rect_mask(m, -16, -4, 16, 5), "steel2")
    KI.face_cells(m, -15, 15, 0, 1, "dark")
    for x0 in (-15, -7, 1, 9):
        KI.face_cells(m, x0, x0 + 6, 2, 7, "white")
        KI.face_cells(m, x0 + 5, x0 + 6, 4, 6, "gunmetal2")
    # hob (glowing rings) and sink
    for cx in (-11, -6):
        m.paint_top(K.ring_of_rect(m, cx - 2, -2, cx + 2, 2), "ember")
    m.box(3, -2, 8, 10, 3, 9, "glass")
    m.box(9, 2, 9, 10, 3, 12, "steel")
    # kettle and pot
    m.box(12, -2, 9, 15, 1, 12, "orange")
    m.box(-12, -1, 9, -9, 2, 11, "steel2")
    # wall cupboards
    m.box(-16, 3, 13, 16, 5, 20, "white")
    KI.face_cells(m, -16, 16, 13, 14, "orange", j=4)
    L.add(m, 0.5, 3.5, 13, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_med_station():
    """Wall med station: a white cabinet with a green cross, medpen rack and
    a diagnostic screen."""
    m = V.Model(16, 7, 22)
    L = KL.Lights()
    m.box(-8, -2, 0, 8, 3.5, 22, "white")
    m.box(-8, -3.5, 0, 8, 3.5, 2, "gunmetal")
    KI.face_cells(m, -7, 7, 3, 4, "steel2")
    # medpens on the shelf
    for x in range(-6, 7, 2):
        m.box(x, -3, 4, x + 1, -2, 8, "lamp_green_dim")
    KI.face_cells(m, -7, 7, 9, 10, "steel2")
    # green cross
    KI.face_cells(m, -1.5, 1.5, 12, 20, "lamp_green")
    KI.face_cells(m, -4.5, 4.5, 15, 17, "lamp_green")
    L.add(m, 0.5, -1.5, 16, "lamp_green")
    m.box(4, -2.5, 12, 7, -2, 19, "cyan_dim")
    L.finish(m, beacon=False)
    return m


def build_med_bed():
    """Med bay bed (long in y) with a scanner arch over the pillow end."""
    m = V.Model(14, 28, 18)
    L = KL.Lights()
    m.box(-6, -13, 0, 6, 13, 3, "gunmetal")
    m.box(-6, -13, 3, 6, 13, 6, "white")
    m.box(-5, -12, 6, 5, 12, 7, "ivory")
    m.box(-4, 8, 7, 4, 12, 8, "white")
    KI.shell_paint(m, 3, 4, "lamp_green_dim")
    # scanner arch at the north end
    m.box(-7, 6, 0, -6, 9, 17, "white2")
    m.box(6, 6, 0, 7, 9, 17, "white2")
    m.box(-7, 6, 16, 7, 9, 18, "white2")
    m.box(-6, 7, 15, 6, 8, 16, "cyan")
    L.add(m, 0.5, 7.5, 15, "cyan")
    L.add(m, -6.5, -12.5, 5, "lamp_green")
    L.finish(m, beacon=False)
    return m


def build_cell():
    """Prisoner cell: a barred cage two tiles wide and one and a half deep
    with a bench and a red lock light, open to the camera above."""
    m = V.Model(30, 22, 20)
    L = KL.Lights()
    m.box(-15, -11, 0, 15, 11, 1, "dark")
    # frame posts and top rail
    for x in (-15, 14):
        for y in (-11, 10):
            m.box(x, y, 0, x + 1, y + 1, 20, "gunmetal")
    m.box(-15, -11, 19, 15, -10, 20, "gunmetal")
    m.box(-15, 10, 19, 15, 11, 20, "gunmetal")
    m.box(-15, -11, 19, -14, 11, 20, "gunmetal")
    m.box(14, -11, 19, 15, 11, 20, "gunmetal")
    # bars on the south and the sides
    for x in range(-13, 14, 3):
        m.box(x, -11, 1, x + 1, -10, 19, "steel")
    for y in range(-9, 10, 3):
        m.box(-15, y, 1, -14, y + 1, 19, "steel")
        m.box(14, y, 1, 15, y + 1, 19, "steel")
    # back wall and bench inside
    m.box(-14, 9, 1, 14, 11, 19, "gunmetal2")
    m.box(-12, 4, 1, 4, 9, 5, "steel2")
    m.box(-12, 4, 5, 4, 9, 6, "olive")
    # door with a lock light
    m.box(-2, -11, 8, 2, -10, 11, "hazard")
    L.add(m, 0.5, -10.5, 12, "lamp_red")
    L.finish(m, beacon=False)
    return m


def build_jump_seat():
    """Fold-down jump seat with a harness, against a side wall (faces
    south)."""
    m = V.Model(10, 8, 16)
    L = KL.Lights()
    m.box(-5, 2, 0, 5, 4, 16, "gunmetal")
    m.box(-4, -3, 5, 4, 2, 7, "gunmetal2")
    m.paint_top(K.rect_mask(m, -3, -2, 3, 2), "dark")
    m.box(-4, 1, 7, 4, 2, 15, "dark")
    m.box(-3, 0, 8, -2, 1, 14, "orange")
    m.box(2, 0, 8, 3, 1, 14, "orange")
    m.box(-1, 0, 6, 1, 1, 8, "steel")
    L.add(m, 0.5, 3.5, 15, "lamp_amber")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_int_crate_1x1": build_crate_1x1,
    "vx_int_crate_1x2": build_crate_1x2,
    "vx_int_crate_2x2": build_crate_2x2,
    "vx_int_loader_bot": build_loader_bot,
    "vx_int_locker": build_locker,
    "vx_int_locker_tiny": build_locker_tiny,
    "vx_int_armour_stand": build_armour_stand,
    "vx_int_weapon_wall": build_weapon_wall,
    "vx_int_galley": build_galley,
    "vx_int_med_station": build_med_station,
    "vx_int_med_bed": KR.finished(build_med_bed, seed=39, dapple=0.15, nick=0.03, shade=0.5),
    "vx_int_cell": build_cell,
    "vx_int_jump_seat": KR.finished(build_jump_seat, seed=40, dapple=0.18, nick=0.04, shade=0.5),
}
for _f in range(5):
    MODELS["vx_int_fridge_%d" % _f] = (lambda f=_f: build_fridge(f))
for _g in GUNS:
    MODELS["vx_int_gun_" + _g] = (lambda k=_g: build_gun(k))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_int_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
