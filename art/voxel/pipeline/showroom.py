"""Galaxy at Large: SHOWROOM kit (stations/exchange.gd build_showroom()).
The station shops as physical showrooms, Star Citizen style: every item
stands where you can walk up to it. The gun shop has lit slatwall racks,
glass vitrines and a glass sales counter with the sidearms under it; the
armour shop stands its suits on lit mannequin plinths under a helmet wall.

Run from the repo root:
    python3 art/voxel/pipeline/showroom.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; the camera sees top faces and SOUTH (-y) faces.
The shop's livery shows on the "orange" / "orange2" materials (the game
draws these with the shop's sector tint slot).

Glass: the voxel shader has no see-through material, so glass is drawn as
its frame and a few bright glints. A case is two sprites of the same size,
drawn round the item inside it: the case (back and base) behind the item,
the lid (front posts, top frame, glints) in front of it.

vx_sh_gunrack       back-wall slatwall rack, 32 wide: three lit bays. The
                    game stands a gun (vx_int_gun_*) in each bay at
                    x = -10.5, 0, 10.5 voxels, lifted RACK_LIFT.
vx_sh_case          glass vitrine, one big gun (vx_gun_*) lying on its lit
vx_sh_case_lid      bed (CASE_BED voxels up); the lid is drawn over the gun.
vx_sh_counter       glass sales counter, 32 wide: three sidearms lie on its
vx_sh_counter_lid   bed (COUNTER_BED up) at x = -10.5, 0, 10.5; the till
                    stands at its east end on the keeper's side.
vx_sh_mannequin     round lit plinth with a stand: the game stands the
                    suit's legs, core and helmet layers on it (MANNEQUIN_LIFT).
vx_sh_helmet_wall   back-wall shelves of helmets and visors under a lit
                    header, 32 wide (dressing behind the suits).
vx_sh_plinth        low square plinth for a backpack or a small piece.
vx_sh_ammo_wall     back-wall shelves of ammunition: crates, boxes of rounds,
                    stacked magazines and grenade cases, 32 wide.
vx_sh_mag_box       (stage 2) an open ammo box at the ammo wall's foot with
                    a row of spare magazines standing in it, brass rounds on
                    top; the game hangs the gun they fit above it.
Stage 4a, the rest of the outfitters floor:
vx_sh_bust          display bust: a lit pedestal BUST_TOP voxels tall with a
                    neck, for a head and its hair or helmet (character
                    layers, whose head starts at z = 14) drawn on top.
vx_sh_barber        barber station against the back wall, 16 wide: a lit
                    mirror, a shelf of bottles and a chair before it.
vx_sh_clothes_rail  back-wall clothes rail, 32 wide: garments in many colours
                    on hangers under a lit header.
vx_sh_med_cabinet   pharmacy cabinet, 16 wide: white with a green cross and
                    rows of health shots behind glass.
vx_sh_nade_crate    an open olive crate of frag grenades in foam.
Stage 4b, the food court:
vx_sh_food_case     a lit food warmer, 12 wide: a dish (vx_int_food_*) sits on
                    its glass top at FOOD_BED, steam glints round it.
vx_sh_food_fridge   a tall grab-and-go fridge with a glass door: shelves of
                    food packs, drinks and sandwiches to take away.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

BAYS = (-10.5, 0.0, 10.5)
RACK_LIFT = 3
CASE_BED = 8
COUNTER_BED = 6
MANNEQUIN_LIFT = 3


# ------------------------------------------------------------------ guns


def build_gunrack():
    """Slatwall gun rack: a dark grooved back, three lit bays with a cradle
    and a price strip each, livery pilasters and a lit header."""
    m = V.Model(32, 6, 28)
    L = KL.Lights()
    m.box(-16, 0, 0, 16, 3, 28, "gunmetal2")                   # the back slab
    # slatwall grooves across the whole back
    for z in range(4, 24, 3):
        KI.face_cells(m, -16, 16, z, z + 1, "dark", j=3)
    m.box(-16, -3, 0, 16, 0, 2, "gunmetal")                    # plinth
    KI.face_cells(m, -16, 16, 1, 2, "orange2")
    m.paint_top(K.rect_mask(m, -16, -3, 16, 0), "gunmetal2")
    # pilasters in the shop's livery between and round the bays
    for x0, x1 in ((-16, -15.5), (-5.5, -5), (5, 5.5), (15.5, 16)):
        m.box(x0, -2, 2, x1, 0, 23, "orange")
        m.paint_top(K.rect_mask(m, x0, -2, x1, 0), "orange2")
    for cx in BAYS:
        x0, x1 = cx - 4.5, cx + 4.5
        # the bay: a warm backlit panel, outlined
        KI.face_cells(m, x0 + 0.5, x1 - 0.5, 3, 22, "steel2", j=3)
        KI.face_cells(m, x0 + 1.5, x1 - 1.5, 6, 20, "steel", j=3)
        KI.face_cells(m, x0 + 0.5, x1 - 0.5, 21, 22, "lamp_white", j=3)
        KI.face_cells(m, x0 + 0.5, x0 + 0.5, 4, 21, "window_dim", j=3)
        KI.face_cells(m, x1 - 0.5, x1 - 0.5, 4, 21, "window_dim", j=3)
        # the cradle and its price strip
        m.box(x0 + 1, -2, 2, x1 - 1, 0, 3, "steel")
        KI.face_cells(m, cx - 2, cx + 2, 2, 3, "lamp_amber", j=1)
        # two pegs the gun rests on
        m.box(cx - 3, -1, 12, cx - 2, 0, 13, "steel2")
        m.box(cx + 2, -1, 12, cx + 3, 0, 13, "steel2")
        L.add(m, cx + 0.5, -1.5, 25, "lamp_white")
    # header: livery band with a light line and a dark cap
    m.box(-16, -2, 23, 16, 0, 28, "orange")
    KI.face_cells(m, -16, 16, 24, 25, "lamp_amber", j=1)
    KI.face_cells(m, -16, 16, 26, 27, "orange2", j=1)
    m.box(-16, -1, 27, 16, 3, 28, "gunmetal2")
    m.paint_top(K.rect_mask(m, -16, -2, 16, 3), "gunmetal2")
    m.paint_top(K.rect_mask(m, -16, -2, 16, -1), "orange")
    for cx in BAYS:
        m.paint_top(K.rect_mask(m, cx - 2.5, 0, cx + 2.5, 1), "lamp_white")
    L.finish(m, beacon=False)
    return m


CASE = (28, 14, 13)


def _case_box():
    return V.Model(*CASE)


def build_case():
    """Glass vitrine body, one big gun lying on it: a cabinet with a livery
    band and a price plate, a lit velvet bed with a light line all round."""
    m = _case_box()
    L = KL.Lights()
    m.box(-14, -7, 0, 14, 7, 1, "gunmetal2")
    m.box(-13.5, -6.5, 1, 13.5, 6.5, CASE_BED, "white")
    KI.face_cells(m, -13.5, 13.5, 2, 3, "gunmetal", j=0)
    KI.face_cells(m, -13.5, 13.5, 5, 6, "orange", j=0)
    KI.face_cells(m, -13.5, 13.5, 6, 7, "orange2", j=0)
    KI.face_cells(m, -2.5, 2.5, 3, 4, "lamp_amber", j=0)          # price plate
    # corner posts holding the glass
    for x in (-14, 13.5):
        for y in (-7, 6.5):
            m.box(x, y, CASE_BED, x + 0.5, y + 0.5, CASE[2], "steel")
    # the bed: dark velvet, lit all round, a white cradle under the gun
    bed = K.rect_mask(m, -13.5, -6.5, 13.5, 6.5)
    m.paint_top(bed, "red_dark")
    m.paint_top(K.ring_of_rect(m, -13.5, -6.5, 13.5, 6.5), "lamp_white")
    m.paint_top(K.rect_mask(m, -9, -1, 9, 1), "red2")
    # back glass pane (the camera looks through the front one)
    m.box(-14, 6.5, CASE_BED, 14, 7, CASE[2] - 1, "glass")
    L.add(m, 0.5, -6.5, CASE_BED - 1, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_case_lid():
    """Vitrine lid: the top rim of the glass and glints on the front pane
    and the top; the middle stays open so the gun shows from above."""
    m = _case_box()
    top = CASE[2] - 1
    m.paint_top(K.ring_of_rect(m, -14, -7, 14, 7), "steel")
    m.box(-14, -7, top, 14, -6.5, top + 1, "steel")
    m.box(-14, -7, top, -13.5, 7, top + 1, "steel")
    m.box(13.5, -7, top, 14, 7, top + 1, "steel")
    m.box(-14, 6.5, top, 14, 7, top + 1, "steel2")
    # glints: short bright diagonals on the top glass and the front pane
    for gx, gy in ((-11.5, 4.5), (-10.5, 3.5), (-9.5, 2.5), (9.5, -3.5), (10.5, -4.5)):
        m.box(gx - 0.4, gy - 0.4, top, gx + 0.4, gy + 0.4, top + 1, "helix_glow")
    for gx, gz in ((-8.5, CASE_BED + 2), (-7.5, CASE_BED + 3), (11.5, CASE_BED + 1)):
        KI.face_cells(m, gx - 0.4, gx + 0.4, gz, gz + 1, "helix_glow", j=0)
    return m


COUNTER = (34, 12, 10)


def build_counter():
    """Glass sales counter: a livery-banded body, a lit velvet bed for three
    sidearms and the till on the keeper's (north) side at the east end."""
    m = V.Model(*COUNTER)
    L = KL.Lights()
    m.box(-16, -5, 0, 16, 5, 1, "gunmetal2")                   # recessed kick
    m.box(-16, -5, 1, 16, 5, COUNTER_BED, "white")
    KI.face_cells(m, -16, 16, 3, 4, "orange", j=1)
    KI.face_cells(m, -16, 16, 4, 5, "orange2", j=1)
    for x in BAYS:
        KI.face_cells(m, x - 1.5, x + 1.5, 1, 2, "lamp_amber", j=1)   # price plates
    for x0 in (-17, 16):
        m.box(x0, -6, 0, x0 + 1, 6, COUNTER_BED + 3, "gunmetal")
        m.box(x0, -6, 3, x0 + 1, 6, 4, "orange")
    # the bed under glass
    m.paint_top(K.rect_mask(m, -16, -5, 16, 5), "red_dark")
    m.paint_top(K.ring_of_rect(m, -16, -5, 16, 5), "steel")
    for x in BAYS:
        m.paint_top(K.rect_mask(m, x - 4.5, -4, x + 4.5, -3.5), "lamp_white")
    # back rail on the keeper's side and the till on it
    m.box(-17, 5, COUNTER_BED, 17, 6, COUNTER_BED + 3, "gunmetal")
    m.box(10, 4, COUNTER_BED + 3, 15, 6, COUNTER_BED + 4, "gunmetal2")
    m.paint_top(K.rect_mask(m, 10.5, 4, 14.5, 5), "cyan_dim")
    L.add(m, 12.5, 4.5, COUNTER_BED + 3, "cyan")
    L.finish(m, beacon=False)
    return m


def build_counter_lid():
    """Glass counter lid: the front glass rail and glints, the end caps."""
    m = V.Model(*COUNTER)
    m.box(-17, -6, COUNTER_BED + 2, 17, -5, COUNTER_BED + 3, "steel")
    m.box(-17, -6, COUNTER_BED, 17, -5.5, COUNTER_BED + 2, "glass")
    for gx in (-14, -13, 2, 3, 13):
        KI.face_cells(m, gx - 0.4, gx + 0.4, COUNTER_BED, COUNTER_BED + 1, "helix_glow", j=0)
    # glints on the top glass, near the front rail
    for gx, gy in ((-14.5, -4), (-13.5, -3), (1.5, -4), (2.5, -3)):
        m.box(gx - 0.4, gy - 0.4, COUNTER_BED + 2, gx + 0.4, gy + 0.4, COUNTER_BED + 3, "helix_glow")
    return m


# ---------------------------------------------------------------- armour


def build_mannequin():
    """Mannequin plinth: a round lit base in the livery and a slim stand."""
    m = V.Model(16, 16, 26)
    L = KL.Lights()
    x, y, z = m._grid()
    r = np.hypot(x, y)
    m.fill((r < 7.2) & (z < 1), "gunmetal2")
    m.fill((r < 6.6) & (z >= 1) & (z < MANNEQUIN_LIFT), "white")
    m.paint_top(K.disc_mask(m, 0, 0, 6.6), "white2")
    m.paint_top(K.disc_mask(m, 0, 0, 5.4, 6.2), "orange")
    m.fill((r < 6.6) & (r >= 6.0) & (y < -1.5) & (z >= 1) & (z < 2), "lamp_amber")
    # the stand: a post at the back of the plinth and a shoulder bar
    m.box(-0.5, 3, MANNEQUIN_LIFT, 0.5, 4, 20, "steel2")
    m.box(-4, 3, 19, 4, 4, 20, "steel")
    # name plate at the front
    m.box(-2.5, -7, 0, 2.5, -6, 3, "gunmetal")
    KI.face_cells(m, -2, 2, 1, 2, "lamp_amber")
    L.add(m, 0.5, -6.5, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def _helmet(m, cx, cz, shell, visor):
    """A small helmet bust on a shelf: a dome with a visor band."""
    x, y, z = m._grid()
    d = ((x - cx) / 2.6) ** 2 + ((y + 0.5) / 2.3) ** 2 + ((z - cz - 1.6) / 2.6) ** 2
    sel = (d <= 1.0) & (z >= cz)
    m.fill(sel, shell)
    vis = sel & (y < -1.2) & (z >= cz + 1) & (z < cz + 2.4)
    m.fill(vis, visor)


def build_helmet_wall():
    """Helmet wall: three shelves of helmets and visors on a dark back,
    livery uprights and a lit header."""
    m = V.Model(32, 6, 28)
    L = KL.Lights()
    m.box(-16, 0, 0, 16, 3, 28, "gunmetal2")
    m.box(-16, -3, 0, 16, 0, 2, "gunmetal")
    KI.face_cells(m, -16, 16, 1, 2, "orange2")
    for x0, x1 in ((-16, -15.5), (15.5, 16)):
        m.box(x0, -3, 2, x1, 0, 23, "orange")
    shells = ("white", "gunmetal", "orange", "steel", "olive", "white2", "war_red", "corv_navy")
    visors = ("cyan", "lamp_amber", "dark", "cyan_dim")
    k = 0
    for row, sz in enumerate((5, 11, 17)):
        m.box(-15.5, -3, sz - 1, 15.5, 0, sz, "steel2")
        KI.face_cells(m, -15.5, 15.5, sz - 1, sz, "lamp_white" if row == 2 else "steel", j=0)
        for hx in (-12, -6, 0, 6, 12):
            _helmet(m, hx + (1 if row == 1 else 0), sz, shells[k % len(shells)], visors[k % len(visors)])
            k += 1
    m.box(-16, -2, 23, 16, 0, 28, "orange")
    KI.face_cells(m, -16, 16, 24, 25, "lamp_amber", j=1)
    m.box(-16, -1, 27, 16, 3, 28, "gunmetal2")
    m.paint_top(K.rect_mask(m, -16, -2, 16, 3), "gunmetal2")
    for cx in (-10, 0, 10):
        L.add(m, cx + 0.5, -1.5, 25, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_plinth():
    """Low square plinth: a white block with a livery band and a lit top."""
    m = V.Model(12, 12, 8)
    L = KL.Lights()
    m.box(-6, -6, 0, 6, 6, 1, "gunmetal2")
    m.box(-5.5, -5.5, 1, 5.5, 5.5, 7, "white")
    KI.face_cells(m, -5.5, 5.5, 4, 5, "orange", j=0)
    m.paint_top(K.rect_mask(m, -5.5, -5.5, 5.5, 5.5), "white2")
    m.paint_top(K.ring_of_rect(m, -5.5, -5.5, 5.5, 5.5), "orange2")
    KI.face_cells(m, -1.5, 1.5, 2, 3, "lamp_amber")
    L.add(m, 0.5, -5.5, 2, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_ammo_wall():
    """Ammunition wall: four shelves of crates, round boxes, magazines and
    grenade cases on a dark back, livery uprights and a lit header."""
    m = V.Model(32, 6, 28)
    L = KL.Lights()
    m.box(-16, 0, 0, 16, 3, 28, "gunmetal2")
    m.box(-16, -3, 0, 16, 0, 2, "gunmetal")
    KI.face_cells(m, -16, 16, 1, 2, "orange2")
    for x0, x1 in ((-16, -15.5), (-0.5, 0.5), (15.5, 16)):
        m.box(x0, -3, 2, x1, 0, 23, "orange")
    rnd = np.random.default_rng(7)
    boxes = ("olive", "olive2", "brass", "gunmetal", "ochre2", "steel2")
    for row, sz in enumerate((2, 7, 12, 17)):
        if row:
            m.box(-15.5, -3, sz - 1, 15.5, 0, sz, "steel2")
            KI.face_cells(m, -15.5, 15.5, sz - 1, sz, "steel", j=0)
        x = -15.0
        while x < 14.5:
            w = int(rnd.integers(2, 5))
            if x + w > 15.5:
                w = int(15.5 - x)
            if w < 1:
                break
            if -1.0 < x + w and x < 1.0:
                x = 1.0
                continue
            h = int(rnd.integers(2, 5))
            mat = boxes[int(rnd.integers(0, len(boxes)))]
            d = int(rnd.integers(2, 4))
            m.box(x, -d, sz, x + w - 1, 0, sz + h - 1, mat)
            if mat in ("olive", "olive2", "gunmetal"):
                # a stencil stripe or a brass row of rounds on top
                KI.face_cells(m, x, x + w - 1, sz + h - 2, sz + h - 1, "hazard" if row % 2 else "brass", j=3 - d)
            x += w + 0.5
    m.box(-16, -2, 23, 16, 0, 28, "orange")
    KI.face_cells(m, -16, 16, 24, 25, "lamp_amber", j=1)
    m.box(-16, -1, 27, 16, 3, 28, "gunmetal2")
    m.paint_top(K.rect_mask(m, -16, -2, 16, 3), "gunmetal2")
    for cx in (-8, 8):
        L.add(m, cx + 0.5, -1.5, 25, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_mag_box():
    """Open ammo box: an olive crate with a livery band, its lid propped
    against the back, four magazines standing in it showing brass."""
    m = V.Model(12, 8, 10)
    L = KL.Lights()
    m.box(-6, -4, 0, 6, 4, 1, "gunmetal")
    m.box(-5.5, -3.5, 1, 5.5, 3.5, 5, "olive")
    m.box(-4.5, -2.5, 2, 4.5, 2.5, 5, "gunmetal2")
    KI.face_cells(m, -5.5, 5.5, 3, 4, "orange", j=0)
    # the lid, propped up behind
    m.box(-5.5, 3.5, 5, 5.5, 4, 9, "olive2")
    KI.face_cells(m, -4.5, 4.5, 7, 8, "hazard", j=0)
    for x in (-4, -1.5, 1, 3.5):
        m.box(x, -1, 2, x + 1.5, 1, 7, "steel2")
        m.box(x + 0.25, -0.5, 7, x + 1.25, 0.5, 8, "brass")
    KI.face_cells(m, -1.5, 1.5, 1, 2, "lamp_amber", j=0)
    L.add(m, 0.5, -4, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------- stage 4a: outfitters

BUST_TOP = 14


def build_bust():
    """Display bust: a round lit pedestal with a livery band and a neck,
    BUST_TOP high, where a head layer starts."""
    m = V.Model(10, 10, BUST_TOP)
    L = KL.Lights()
    x, y, z = m._grid()
    r = np.hypot(x, y)
    m.fill((r < 4.6) & (z < 1), "gunmetal2")
    m.fill((r < 3.6) & (z >= 1) & (z < 10), "white")
    m.fill((r < 3.7) & (z >= 7) & (z < 8), "orange")
    m.fill((r < 4.2) & (z >= 10) & (z < 12), "white2")
    m.fill((r < 1.6) & (z >= 12) & (z < BUST_TOP), "ivory2")
    m.fill((r < 4.2) & (r >= 3.6) & (y < -1) & (z >= 10) & (z < 11), "lamp_amber")
    L.add(m, 0.5, -4, 10, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_barber():
    """Barber station: a mirror with a ring of bulbs on the back wall, a
    shelf of bottles under it, and a padded chair facing it."""
    m = V.Model(16, 14, 26)
    L = KL.Lights()
    # back wall unit
    m.box(-8, 4, 0, 8, 7, 26, "gunmetal2")
    m.box(-6, 3, 9, 6, 4, 22, "steel")
    m.box(-5, 2.5, 10, 5, 3, 21, "glass")
    for bx in (-5.5, 5.5):
        for bz in (11, 14, 17, 20):
            K.vox(m, bx, 2.5, bz, "lamp_white")
    for bx in (-4, 4):
        K.vox(m, bx, 2.5, 21, "lamp_white")
    m.box(-7, 1, 8, 7, 4, 9, "orange")
    for i, bx in enumerate((-6, -4, -2, 2, 4, 6)):
        mat = ("cyan", "red", "gold", "teal", "ivory", "green_glow")[i]
        m.box(bx - 0.5, 1.5, 9, bx + 0.5, 2.5, 11 + (i % 2), mat)
    # the chair: base, seat, back, arms
    x, y, z = m._grid()
    r = np.hypot(x, y + 3)
    m.fill((r < 2.6) & (z < 1), "steel2")
    m.box(-0.5, -3.5, 1, 0.5, -2.5, 5, "steel")
    m.box(-3, -6, 5, 3, -1, 7, "dark")
    m.box(-3, -1, 7, 3, 0, 14, "dark")
    m.box(-2.5, -1.5, 8, 2.5, -1, 13, "red_dark")
    m.box(-2.5, -5.5, 7, 2.5, -1.5, 7.5, "red_dark")
    for ax in (-3.5, 2.5):
        m.box(ax, -5, 7, ax + 1, -1, 9, "steel2")
    m.box(-1, -7, 2, 1, -6, 3, "steel")
    L.add(m, 0.5, 2.5, 15, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_clothes_rail():
    """Clothes rail on the back wall: a steel bar, garments on hangers in
    many colours, a shelf of folded shirts above, a lit header."""
    m = V.Model(32, 6, 28)
    L = KL.Lights()
    m.box(-16, 0, 0, 16, 3, 28, "gunmetal2")
    m.box(-16, -3, 0, 16, 0, 2, "gunmetal")
    for x0, x1 in ((-16, -15.5), (15.5, 16)):
        m.box(x0, -3, 2, x1, 0, 23, "orange")
    m.box(-15.5, -2, 18, 15.5, -1, 19, "steel")
    cols = ("fabric_rust", "fabric_sage", "fabric_oat", "corv_navy", "war_red", "teal", "ivory", "olive", "umbra_violet", "ochre")
    rnd = np.random.default_rng(11)
    x = -15.0
    k = 0
    while x < 14.5:
        w = 2 if k % 3 else 3
        mat = cols[int(rnd.integers(0, len(cols)))]
        drop = int(rnd.integers(7, 12))
        m.box(x, -3, 18 - drop, x + w - 0.5, -1, 18, mat)
        K.vox(m, x + w * 0.5 - 0.5, -1.5, 19, "steel2")
        x += w
        k += 1
    m.box(-15.5, -3, 21, 15.5, 0, 22, "steel2")
    x = -15.0
    while x < 14.0:
        mat = cols[int(rnd.integers(0, len(cols)))]
        m.box(x, -2.5, 22, x + 2.5, -0.5, 23, mat)
        x += 3.5
    m.box(-16, -2, 23, 16, 0, 28, "orange")
    KI.face_cells(m, -16, 16, 24, 25, "lamp_amber", j=1)
    m.box(-16, -1, 27, 16, 3, 28, "gunmetal2")
    m.paint_top(K.rect_mask(m, -16, -2, 16, 3), "gunmetal2")
    for cx in (-10, 0, 10):
        L.add(m, cx + 0.5, -1.5, 25, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_med_cabinet():
    """Pharmacy cabinet: a white low cabinet with a green cross, rows of
    health shots behind a glass front, a lit top."""
    m = V.Model(16, 8, 14)
    L = KL.Lights()
    m.box(-8, -4, 0, 8, 4, 1, "gunmetal")
    m.box(-7.5, -3.5, 1, 7.5, 3.5, 13, "white")
    m.box(-7, -4, 3, 7, -3.5, 12, "glass")
    for row, bz in enumerate((4, 7, 10)):
        m.box(-7, -3.5, bz - 0.5, 7, 3, bz, "white2")
        for bx in range(-6, 7, 2):
            m.box(bx, -3.5, bz, bx + 0.5, -2.5, bz + 2, "lamp_green" if (bx + row) % 4 == 0 else "ivory")
    m.paint_top(K.rect_mask(m, -7.5, -3.5, 7.5, 3.5), "white2")
    m.box(-1.5, -1, 13, 1.5, 1, 14, "lamp_green")
    m.box(-0.5, -2, 13, 0.5, 2, 14, "lamp_green")
    KI.face_cells(m, -7.5, 7.5, 1, 2, "orange", j=0)
    L.add(m, 0.5, 0, 14, "lamp_green")
    L.finish(m, beacon=False)
    return m


def build_nade_crate():
    """Open crate of frag grenades sitting in grey foam."""
    m = V.Model(12, 8, 8)
    L = KL.Lights()
    m.box(-6, -4, 0, 6, 4, 1, "gunmetal")
    m.box(-5.5, -3.5, 1, 5.5, 3.5, 5, "olive")
    m.box(-4.5, -2.5, 3, 4.5, 2.5, 5, "ore_grey")
    KI.face_cells(m, -5.5, 5.5, 3, 4, "hazard", j=0)
    x, y, z = m._grid()
    for gx in (-3, 0, 3):
        for gy in (-1.2, 1.2):
            d = ((x - gx) / 1.3) ** 2 + ((y - gy) / 1.3) ** 2 + ((z - 5.5) / 1.6) ** 2
            m.fill(d <= 1.0, "olive2")
            K.vox(m, gx, gy, 7, "steel")
    L.add(m, 0.5, -4, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------ stage 4b: food court

FOOD_BED = 8


def build_food_case():
    """Food warmer: a steel counter with a livery band, a lit glass top
    where the dish sits, and a heat lamp bar on two posts."""
    m = V.Model(12, 10, 16)
    L = KL.Lights()
    m.box(-6, -4, 0, 6, 4, 1, "gunmetal")
    m.box(-5.5, -3.5, 1, 5.5, 3.5, FOOD_BED - 1, "steel")
    KI.face_cells(m, -5.5, 5.5, 3, 4, "orange", j=0)
    m.box(-5.5, -3.5, FOOD_BED - 1, 5.5, 3.5, FOOD_BED, "glass")
    m.paint_top(K.ring_of_rect(m, -5.5, -3.5, 5.5, 3.5), "steel2")
    for px in (-5, 4):
        m.box(px, 2.5, FOOD_BED, px + 1, 3.5, 15, "steel2")
    m.box(-5, 2.5, 14, 5, 3.5, 15, "gunmetal2")
    KI.face_cells(m, -4, 4, 14, 15, "lamp_amber", j=0)
    L.add(m, 0.5, 2, 14, "lamp_amber")
    L.add(m, 0.5, -3.5, 4, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_food_fridge():
    """Grab-and-go fridge: a white cabinet, a glass door with a steel
    frame, four shelves of packs, sandwiches and bottles, a lit header."""
    m = V.Model(14, 8, 26)
    L = KL.Lights()
    m.box(-7, -2, 0, 7, 4, 26, "white")
    m.box(-6, -3, 1, 6, -2, 22, "steel2")
    m.box(-5.5, -3, 2, 5.5, -2.5, 21, "glass")
    cols = ("red", "cyan", "lamp_green", "gold", "ivory", "teal", "war_red", "opt_yellow", "fabric_oat", "orange2")
    rnd = np.random.default_rng(5)
    for sz in (2, 7, 12, 17):
        m.box(-5.5, -2.5, sz, 5.5, 3, sz + 0.5, "white2")
        x = -5.0
        while x < 5.0:
            w = 1 if rnd.random() < 0.5 else 2
            h = int(rnd.integers(2, 5))
            m.box(x, -2.5, sz + 0.5, min(5.5, x + w - 0.25), 0, sz + h, cols[int(rnd.integers(0, len(cols)))])
            x += w + 0.25
    m.box(-7, -3, 22, 7, 4, 26, "orange")
    KI.face_cells(m, -6, 6, 23, 25, "lamp_white", j=0)
    m.box(4.5, -3.5, 9, 5, -3, 14, "steel")
    L.add(m, 0.5, -3, 24, "lamp_white")
    L.add(m, 0.5, -3, 12, "cyan_dim")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_sh_food_case": build_food_case,
    "vx_sh_food_fridge": build_food_fridge,
    "vx_sh_bust": build_bust,
    "vx_sh_barber": build_barber,
    "vx_sh_clothes_rail": build_clothes_rail,
    "vx_sh_med_cabinet": build_med_cabinet,
    "vx_sh_nade_crate": build_nade_crate,
    "vx_sh_mag_box": build_mag_box,
    "vx_sh_ammo_wall": build_ammo_wall,
    "vx_sh_gunrack": build_gunrack,
    "vx_sh_case": build_case,
    "vx_sh_case_lid": build_case_lid,
    "vx_sh_counter": build_counter,
    "vx_sh_counter_lid": build_counter_lid,
    "vx_sh_mannequin": build_mannequin,
    "vx_sh_helmet_wall": build_helmet_wall,
    "vx_sh_plinth": build_plinth,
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
