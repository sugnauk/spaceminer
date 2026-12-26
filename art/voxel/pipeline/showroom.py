"""Galaxy at Large: SHOWROOM kit (stations/exchange.gd build_showroom()).
The station shops as physical showrooms, Star Citizen style: every item
stands where you can walk up to it. The gun shop has lit slatwall racks,
glass vitrines and a glass sales counter with the sidearms under it; the
armour shop stands its suits on lit mannequin plinths under a helmet wall.

Run from the repo root:
    python3 art/voxel/pipeline/showroom.py [names...] [--fast]

Fine voxels (finer.py): half the size, same footprints and item heights.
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
Stage 4a, the rest of the outfitters floor (the barber, clothes racks and
food counters are in shops.py):
vx_sh_bust          display bust: a lit pedestal BUST_TOP voxels tall with a
                    neck, for a head and its hair or helmet (character
                    layers, whose head starts at z = 14) drawn on top.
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
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import K, KL, V  # noqa: E402
from street import text  # noqa: E402

BAYS = (-10.5, 0.0, 10.5)
RACK_LIFT = 3
CASE_BED = 8
COUNTER_BED = 9
MANNEQUIN_LIFT = 3
TAU = math.tau

# a cloth or paint tone and the darker one its folds and seams take
DARK = {
    "fabric_rust": "rust2", "fabric_sage": "olive", "fabric_oat": "fabric_oat2", "corv_navy": "corv_navy2", "war_red": "war_red2",
    "teal": "teal2", "ivory": "ivory2", "olive": "olive2", "umbra_violet": "umbra_black", "ochre": "ochre2", "gunmetal2": "umbra_black",
    "steel2": "gunmetal", "white": "white2", "white2": "steel", "orange": "orange2", "gunmetal": "gunmetal2", "steel": "steel2",
    "brass": "corv_gold2", "red": "red2", "blue": "blue2", "atlas_green": "atlas_green2", "copper": "rust2", "wood_warm": "wood_warm2",
    "gold": "gold2", "opt_yellow": "opt_yellow2", "helix_white": "helix_white2", "hazard": "ochre2", "helix_cyan": "teal2", "bark": "bark2",
}


def dark(mat):
    return DARK.get(mat, mat)


# --------------------------------------------------------- shared pieces


def wall(back="gunmetal2", rail=True, slats=True):
    """The back wall every shop unit hangs on, 32 wide: a slatted back, a
    toe-kick plinth and livery uprights with a lit slot."""
    m = V.Model(32, 6, 28)
    m.box(-16, 0, 0, 16, 3, 28, back)
    if slats:
        for z in np.arange(3, 23, 1.5):
            m.box(-15, -0.01, z, 15, 0.5, z + 0.5, dark(back) if dark(back) != back else "dark", only_solid=True)
    m.box(-16, -2.5, 0, 16, 0, 0.5, "dark")
    m.box(-16, -3, 0.5, 16, 0, 2, "gunmetal")
    m.box(-15, -3, 1, 15, -2.5, 1.5, "orange2")
    if rail:
        for x0, x1 in ((-16, -15), (15, 16)):
            upright(m, x0, x1)
    return m


def upright(m, x0, x1, y=-3):
    m.box(x0, y, 0, x1, 0, 23, "orange")
    m.box(x0, y, 2, x1, y + 0.5, 3, "steel2")
    m.box(x0, y, 21.5, x1, y + 0.5, 22.5, "steel2")
    for z in np.arange(5, 21, 2):                                       # adjustment holes
        m.box((x0 + x1) / 2 - 0.25, y, z, (x0 + x1) / 2 + 0.25, y + 0.5, z + 0.5, "dark")


def header(m, lamps=(-10, 0, 10), cap="gunmetal2", lamp="lamp_white", lit="lamp_amber"):
    """The livery fascia: trim lines, a lit slot and hooded down-lamps."""
    L = KL.Lights()
    m.box(-16, -1.5, 23, 16, 0, 27.5, "orange")
    m.box(-16, -2, 23, 16, -1, 23.5, "steel2")
    m.box(-16, -2, 24.5, 16, -1, 25, lit)
    m.box(-16, -2, 26.5, 16, -1, 27.5, "orange2")
    for x in np.arange(-15.5, 16, 7.75):
        m.box(x - 0.25, -2, 25, x + 0.25, -1, 26.5, "orange2")
    m.box(-16, -1, 27, 16, 3, 28, cap)
    for x in np.arange(-14, 14, 4):                                     # vents along the cap
        m.box(x, 0.5, 27.5, x + 2.5, 1, 28, "dark")
        m.box(x, 1.5, 27.5, x + 2.5, 2, 28, "dark")
    for cx in lamps:
        m.box(cx - 0.5, -2.5, 24, cx + 1.5, -1.5, 26, "gunmetal")
        L.add(m, cx + 0.5, -1.5, 25, lamp)
        m.box(cx, -3, 24, cx + 1, -2, 24.5, lamp)
    L.finish(m, beacon=False)
    return m


def shelf(m, x0, x1, y0, z, mat="steel2", lip="steel", lit=None):
    """A thin shelf board with a price rail along its edge, on brackets."""
    m.box(x0, y0, z - 0.5, x1, 0, z, mat)
    m.box(x0, y0, z - 1, x1, y0 + 0.5, z, lip)
    if lit:
        m.box(x0 + 0.5, y0 + 0.5, z - 1, x1 - 0.5, y0 + 1, z - 0.5, lit)
    x = x0 + 1.5
    while x < x1 - 2:
        m.box(x, y0, z - 1, x + 1.5, y0 + 0.5, z - 0.5, "stencil")
        x += 4.5


def plate(m, x, y, z, w=3.0):
    """A price plate on a little stand: lit edge, dark face, a line of text."""
    m.box(x - w / 2, y, z, x + w / 2, y + 0.5, z + 1.5, "dark")
    m.box(x - w / 2, y, z, x + w / 2, y + 0.5, z + 0.5, "lamp_amber")
    m.box(x - w / 2 + 0.5, y, z + 1, x + w / 2 - 1, y + 0.5, z + 1.5, "stencil")


def glint(m, pts, r=0.35):
    for p in pts:
        m.dot(p[0], p[1], p[2], "helix_glow", r)


def bottle(m, x, y, z, h, r, mat, cap="steel", label="stencil"):
    """A bottle: body, shoulder, neck, cap and a label."""
    m.cylinder((x, y, z), r, h * 0.62, "z", mat)
    m.cylinder((x, y, z + h * 0.62), r, h * 0.14, "z", mat, r2=r * 0.5)
    m.cylinder((x, y, z + h * 0.7), max(0.4, r * 0.42), h * 0.3, "z", mat)
    m.cylinder((x, y, z + h - 0.5), max(0.45, r * 0.5), 0.5, "z", cap)
    if label:
        m.box(x - r, y - r - 0.3, z + h * 0.2, x + r, y - r * 0.6, z + h * 0.45, label, only_solid=True)


def fold(m, x0, y0, z, x1, y1, mat, n):
    """A stack of n folded garments: rounded fronts, a dark line between."""
    for k in range(n):
        c = mat[k % len(mat)]
        zz = z + k * 1.0
        m.box(x0 + 0.25 * (k % 2), y0, zz, x1 - 0.25 * ((k + 1) % 2), y1, zz + 1, c)
        m.box(x0, y0, zz, x1, y0 + 0.5, zz + 0.5, dark(c), only_solid=True)
    z1 = z + n
    c = mat[(n - 1) % len(mat)]
    mx = (x0 + x1) / 2
    m.box(mx - 0.25, y0 + 0.5, z1 - 0.5, mx + 0.25, y1 - 0.5, z1, dark(c), only_solid=True)        # placket
    m.box(mx - 1, y1 - 1.5, z1 - 0.5, mx + 1, y1 - 0.5, z1, dark(c), only_solid=True)             # collar


def garment(m, x, w, yc, half, z_top, drop, mat, trim=None, hook=None):
    """A jacket on a hanger seen side on along the rail: sloped shoulders,
    a sleeve standing off the body, a hem and a hook over the bar."""
    low = z_top - drop
    m.box(x, yc - half, low, x + w, yc + half, z_top - 0.5, mat)
    m.box(x, yc - half * 0.45, z_top - 0.5, x + w, yc + half * 0.45, z_top + 0.5, mat)
    for s in (-1, 1):                                                 # sloped shoulders
        m.box(x, yc + s * half - 0.5, z_top - 1, x + w, yc + s * half + 0.5, z_top, 0)
    m.box(x + w - 0.5, yc - half, low, x + w, yc + half, z_top, dark(mat), only_solid=True)
    sl = z_top - drop * 0.72
    m.box(x + 0.5, yc - half - 0.5, sl, x + max(1.0, w - 0.5), yc - half, z_top - 1.5, mat)
    m.box(x + 0.5, yc - half - 0.5, sl, x + max(1.0, w - 0.5), yc - half, sl + 0.5, trim or dark(mat))
    m.box(x, yc - half, low, x + w, yc + half, low + 0.5, trim or dark(mat), only_solid=True)
    if hook:
        m.box(x + w / 2 - 0.25, yc - 0.25, z_top, x + w / 2 + 0.25, yc + 0.25, hook, "bare_metal")


# ------------------------------------------------------------------ guns


def build_gunrack():
    """Slatwall gun rack: a grooved back, three lit bays with a rubber cradle,
    pegs and a price plate each, livery pilasters and a lit header."""
    m = wall(rail=False)
    for x0, x1 in ((-16, -15.5), (-5.75, -4.75), (4.75, 5.75), (15.5, 16)):
        m.box(x0, -2, 2, x1, 0, 23, "orange")
        m.box(x0, -2, 2, x1, -1.5, 3, "steel2")
        for z in np.arange(4.5, 22, 2.5):
            m.box((x0 + x1) / 2 - 0.25, -2, z, (x0 + x1) / 2 + 0.25, -1.5, z + 0.5, "dark")
    for cx in BAYS:
        x0, x1 = cx - 4, cx + 4
        m.box(x0, 0, 3, x1, 0.5, 22, "steel2")
        m.box(x0 + 1, -0.01, 4, x1 - 1, 0.5, 21, "steel")
        for z in np.arange(5.5, 20.5, 1.5):
            m.box(x0 + 1.5, 0, z, x1 - 1.5, 0.5, z + 0.5, "steel2")
        for xx in (x0, x1 - 0.5):                                      # light tubes either side
            m.box(xx, -0.5, 4.5, xx + 0.5, 0, 20.5, "window_dim")
            m.box(xx, -0.5, 4, xx + 0.5, 0, 4.5, "gunmetal")
            m.box(xx, -0.5, 20.5, xx + 0.5, 0, 21, "gunmetal")
        m.box(x0 + 1, -0.5, 21.5, x1 - 1, 0, 22, "lamp_white")
        m.block(cx - 3.5, -2.5, 2, cx + 3.5, 0, 3, "gunmetal", 0.5)        # the cradle
        m.box(cx - 3, -2, 2.5, cx + 3, -0.5, 3, "dark")
        plate(m, cx, -3.5, 0.5, 4)
        for s in (-1, 1):
            m.bar((cx + s * 2.5, 0, 12.5), (cx + s * 2.5, -1, 12.7), 0.45, "bare_metal")
            m.dot(cx + s * 2.5, -1.2, 13, "dark", 0.5)
    return header(m, BAYS)


CASE = (28, 14, 14)


def _case_box():
    m = V.Model(*CASE)
    m.soft = False
    return m


def build_case():
    """Glass vitrine body, one big gun lying on it: a panelled cabinet with a
    livery band, a padded velvet bed lit from its rim, steel corner posts."""
    m = _case_box()
    L = KL.Lights()
    m.box(-13, -6, 0, 13, 6, 1, "dark")
    m.box(-13.5, -6.5, 1, 13.5, 6.5, CASE_BED, "white")
    for x in (-12.5, -4.2, 4.2):
        m.sink(x, x + 8.3, 1.5, 4.5, -6.5, 0.5, "white2")
        m.box(x + 3.4, -6.5, 3.5, x + 4.9, -6, 4, "steel2")
    m.box(-13.5, -7, 5, 13.5, -6.5, 6, "orange")
    m.box(-13.5, -7, 6, 13.5, -6.5, 6.5, "orange2")
    m.box(-14, -7, 7, 14, 7, CASE_BED, "steel")
    m.box(-13.5, -7, 6.5, 13.5, -6.5, 7, "lamp_amber")
    plate(m, 0, -7, 2, 5)
    m.box(-13, -6, 6.5, 13, 6, CASE_BED, 0)
    m.box(-13, -6, 6.5, 13, 6, 7, "red_dark")
    for (x0, y0, x1, y1) in ((-13, -6, 13, -5.5), (-13, 5.5, 13, 6), (-13, -6, -12.5, 6), (12.5, -6, 13, 6)):
        m.box(x0, y0, 7, x1, y1, 7.5, "lamp_white")
    for x in np.arange(-11.5, 11, 3.25):                                 # quilted pads
        for y in (-4.8, -1.6, 1.6):
            m.block(x, y, 7, x + 2.75, y + 2.75, 7.5, "red2" if abs(y + 0.2) < 2 else "red_dark", 0.6)
    for x in (-5.5, 4.5):                                                # rests under the gun
        m.block(x, -2, 7, x + 1, 2, CASE_BED, "gunmetal", 0.3)
        m.box(x, -0.7, 7.5, x + 1, 0.7, CASE_BED, "dark")
    for x in (-14, 13.5):
        for y in (-7, 6.5):
            m.box(x, y, CASE_BED, x + 0.5, y + 0.5, 13, "bare_metal")
    m.box(-13.5, 6.5, CASE_BED, 13.5, 7, 12.5, "glass")
    glint(m, ((8, 6.3, 10), (8.6, 6.3, 10.6), (9.2, 6.3, 11.2)))
    L.add(m, 0.5, -6.5, CASE_BED - 1, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_case_lid():
    """Vitrine lid: a slim steel rim, hinges, a lock, and a few short glints;
    the middle stays open so the gun shows from above."""
    m = _case_box()
    for (x0, y0, x1, y1) in ((-14, -7, 14, -6.5), (-14, 6.5, 14, 7), (-14, -7, -13.5, 7), (13.5, -7, 14, 7)):
        m.box(x0, y0, 12.5, x1, y1, 13, "bare_metal" if y0 < 0 or x1 - x0 < 1 else "steel2")
    for x in (-8, 7):
        m.box(x, 6, 12.5, x + 1.5, 7, 13.5, "steel2")
    m.box(-1, -7, 11.5, 1, -6.5, 13, "brass")
    m.box(-0.25, -7, 12, 0.25, -6.5, 12.5, "dark")
    for (gx, gy, n) in ((-12, 5, 5), (-10.8, 5, 3), (9.5, -3, 4)):
        for k in range(n):
            m.box(gx + k * 0.5, gy - k * 0.5 - 0.5, 12.5, gx + k * 0.5 + 0.5, gy - k * 0.5, 13, "helix_white")
    for gx, n in ((-9.5, 5), (-8.5, 3), (11, 3)):
        for k in range(n):
            m.box(gx + k * 0.5, -7, CASE_BED + 1 + k * 0.5, gx + k * 0.5 + 0.5, -6.5, CASE_BED + 1.5 + k * 0.5, "helix_white")
    return m


COUNTER = (34, 12, 14)


def build_counter():
    """Glass sales counter: a panelled, livery-banded body, a padded bed for
    three sidearms, and a till with a card reader on the keeper's side."""
    m = V.Model(*COUNTER)
    m.soft = False
    L = KL.Lights()
    m.box(-16, -4.5, 0, 16, 5, 1, "dark")
    m.box(-16, -5, 1, 16, 5, COUNTER_BED, "white")
    for x in BAYS:
        m.sink(x - 4.7, x + 4.7, 1.5, 6.2, -5, 0.5, "white2")
        plate(m, x, -5.5, 1.5, 6.5)
    m.box(-16, -5.5, 6.5, 16, -5, 7.5, "orange")
    m.box(-16, -5.5, 7.5, 16, -5, 8, "orange2")
    for x0 in (-17, 16):
        m.block(x0, -6, 0, x0 + 1, 6, 12, "gunmetal", 0.3)
        m.box(x0, -6, 6, x0 + 1, 6, 7, "orange")
        m.box(x0, -6, 11.5, x0 + 1, 6, 12, "steel2")
    m.box(-16, -5, 8, 16, 5, COUNTER_BED, "steel")
    m.box(-15.5, -4.5, 8, 15.5, 4.5, COUNTER_BED, "red_dark")
    for x in BAYS:
        m.block(x - 4.5, -3, 8.5, x + 4.5, 3, 9, "red2", 1.0)
        m.box(x - 4.5, -4.5, 8.5, x + 4.5, -4, 9, "lamp_white")
        for y in (-3, 0, 3):
            m.box(x - 4.2, y - 0.25, 8.5, x + 4.2, y + 0.25, 9, "red_dark")
    m.box(-16.5, 5, COUNTER_BED, 16.5, 6, 12, "gunmetal")
    m.box(-16.5, 4.5, 11.5, 16.5, 6, 12, "steel2")
    m.block(10, 3.5, 12, 15, 6, 12.5, "gunmetal2", 0.4)                       # the till
    m.block(10.5, 5, 12.5, 14.5, 5.5, 14, "gunmetal2", 0.3)
    m.box(11, 4.5, 12.5, 14, 5, 14, "cyan_dim")
    for x in (10.5, 11.5, 12.5, 13.5):
        m.box(x, 4, 12.5, x + 0.5, 4.4, 13, "stencil")
    m.block(6.5, 4.5, 12, 8.5, 6, 13, "dark", 0.3)                           # card reader
    m.box(7, 4.5, 12.5, 8, 5, 13, "lamp_green_dim")
    L.add(m, 12.5, 4.5, 12, "cyan_dim")
    L.finish(m, beacon=False)
    return m


def build_counter_lid():
    """Glass counter lid: a slim front rail and glints on the panes."""
    m = V.Model(*COUNTER)
    m.soft = False
    m.box(-16.5, -6, 11.5, 16.5, -5.5, 12, "bare_metal")
    m.box(-16.5, -6, COUNTER_BED, 16.5, -5.5, 9.5, "steel2")
    for x in (-5.5, 5):
        m.box(x, -6, 9, x + 0.5, -5.5, 12, "steel")
    for gx, n in ((-14.5, 4), (-13.5, 3), (1, 4), (2, 2), (12, 3)):
        for k in range(n):
            m.box(gx + k * 0.5, -6, 9.5 + k * 0.5, gx + k * 0.5 + 0.5, -5.5, 10 + k * 0.5, "helix_white")
    for gx in (-15, 7, 8):
        for k in range(4):
            m.box(gx + k * 0.5, -3 - k * 0.5, 11.5, gx + k * 0.5 + 0.5, -2.5 - k * 0.5, 12, "helix_white")
    return m


# ---------------------------------------------------------------- armour


def build_mannequin():
    """Mannequin plinth: a round stepped base with a lit rim in the livery,
    and a slim jointed stand."""
    m = V.Model(16, 16, 26)
    L = KL.Lights()
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.mod(np.arctan2(Y, X) / TAU, 1)
    m.col(r < 7.0, 0, 0.5, "dark")
    m.col(r < 7.4, 0.5, 1.5, "gunmetal2")
    m.col((r < 7.4) & (r > 6.8) & (np.mod(a * 32, 1) < 0.5), 0.5, 1.5, "steel2")
    m.col(r < 6.6, 1.5, 2.5, "white")
    m.col((r < 6.9) & (r > 6.2), 1.5, 2, "lamp_amber")
    m.col(r < 6.2, 2.5, 3, "white2")
    m.col((r < 6.2) & (r > 5.4), 2.5, 3, "orange")
    m.col((r < 4.6) & (r > 4.2), 2.5, 3, "steel2")
    for k in range(8):
        t = k * TAU / 8 + 0.39
        m.box(math.cos(t) * 5.8 - 0.25, math.sin(t) * 5.8 - 0.25, 2.5, math.cos(t) * 5.8 + 0.25, math.sin(t) * 5.8 + 0.25, 3, "dark")
    m.cylinder((0, 3.6, 3), 1.2, 0.8, "z", "gunmetal")
    m.bar((0, 3.6, 3), (0, 3.6, 19.5), 0.45, "steel2")
    m.cylinder((0, 3.6, 11), 0.9, 1, "z", "gunmetal")
    m.bar((-4, 3.6, 19.5), (4, 3.6, 19.5), 0.55, "bare_metal")
    for s in (-1, 1):
        m.dot(s * 4, 3.6, 19.5, "dark", 0.8)
    m.block(-3, -7.8, 0, 3, -6, 2.5, "gunmetal", 0.4)
    plate(m, 0, -8, 0.5, 4.5)
    m.soft = False
    L.add(m, 0.5, -7.5, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def _helmet(m, cx, cz, shell, visor, kind):
    """A small helmet on a shelf: a dome, a visor band, a jaw, ear pods and
    a crest, horn or lamp."""
    X, Y, Z = m._grid()
    y0 = -1.2
    d = ((X - cx) / 2.1) ** 2 + ((Y - y0) / 1.7) ** 2 + ((Z - cz - 2.0) / 2.4) ** 2
    on = (d <= 1.0) & (Z >= cz)
    m.fill(on, shell)
    m.fill(on & (Z < cz + 0.6), dark(shell))
    vis = on & (Y < y0 - 0.5) & (Z >= cz + 1.4) & (Z < cz + 2.7) & (np.abs(X - cx) < 1.6)
    if kind == 1:
        vis = on & (Y < y0 - 0.5) & (np.abs(Z - cz - 2) < 1.1) & (np.abs(X - cx) < 1.7)
    elif kind == 2:
        vis = on & (Y < y0 - 0.5) & (((np.abs(Z - cz - 2.2) < 0.5) & (np.abs(X - cx) < 1.7)) | ((np.abs(X - cx) < 0.4) & (Z > cz + 0.6) & (Z < cz + 2)))
    m.fill(vis, visor)
    m.fill(vis & (X > cx + 0.6) & (Z > cz + 2.1), "stencil")
    for s in (-1, 1):
        m.block(cx + s * 2.0 - 0.4, y0 - 0.4, cz + 1.2, cx + s * 2.0 + 0.4, y0 + 0.6, cz + 2.6, "gunmetal", 0.2)
    if kind == 0:
        m.box(cx - 0.25, y0 - 1.2, cz + 4, cx + 0.25, y0 + 1.2, cz + 4.6, dark(shell))
    elif kind == 2:
        for s in (-1, 1):
            m.bar((cx + s * 1.4, y0, cz + 3.6), (cx + s * 2.0, y0, cz + 4.8), 0.4, "ivory2", r2=0.25)
    else:
        m.box(cx + 1.2, y0 - 1, cz + 3.4, cx + 2, y0, cz + 4, "lamp_amber")


def build_helmet_wall():
    """Helmet wall: three lit shelves of helmets, no two neighbours alike."""
    m = wall()
    shells = ("white", "gunmetal", "orange", "steel", "olive", "white2", "war_red", "corv_navy", "ochre")
    visors = ("cyan_dim", "ember", "dark", "engine_rim", "lamp_red_dim")
    k = 0
    for row, z in enumerate((4, 10.5, 17)):
        shelf(m, -15, 15, -3, z, lit="window_dim")
        for i, hx in enumerate((-12, -6, 0, 6, 12)):
            cx = hx + (0.5 if row == 1 else 0)
            m.cylinder((cx, -1.2, z), 1.3, 0.4, "z", "dark")
            _helmet(m, cx, z + 0.3, shells[(k * 2) % len(shells)], visors[k % len(visors)], (i + row) % 3)
            k += 1
    return header(m)


def build_plinth():
    """Low square plinth: panelled sides, a livery band, a lit rim."""
    m = V.Model(12, 13, 9)
    L = KL.Lights()
    m.box(-5, -5, 0, 5, 5, 1, "dark")
    m.block(-5.5, -5.5, 1, 5.5, 5.5, 7, "white", 0.6)
    m.sink(-4.5, 4.5, 1.5, 3.5, -5.5, 0.5, "white2")
    m.box(-5.5, -5.9, 4.5, 5.5, -5.4, 5.5, "orange")
    m.box(-5.5, -5.9, 5.5, 5.5, -5.4, 6, "orange2")
    m.box(-5.5, -5.9, 6, 5.5, -5.4, 6.5, "lamp_amber")
    m.block(-6, -6, 6.5, 6, 6, 7, "steel", 0.8)
    m.block(-5, -5, 6.5, 5, 5, 7, "gunmetal2", 0.6)
    for k in range(-4, 5, 2):
        m.box(-4.5, k - 0.25, 6.5, 4.5, k + 0.25, 7, "dark")
    plate(m, 0, -6, 2, 4)
    m.soft = False
    L.add(m, 0.5, -5.5, 2, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def crate(m, x0, y0, z0, x1, y1, z1, mat, seed=0, stripe=None):
    """A small latched crate: ribs, a lid line, two latches, a stencil."""
    d = dark(mat)
    m.box(x0, y0, z0, x1, y1, z1, mat)
    lid = z1 - max(0.5, (z1 - z0) * 0.25)
    m.box(x0, y0, lid - 0.5, x1, y0 + 0.5, lid, d, only_solid=True)
    m.box(x0, y0, z0, x1, y0 + 0.5, z0 + 0.5, d, only_solid=True)
    for x in (x0, x1 - 0.5):
        m.box(x, y0, z0, x + 0.5, y0 + 0.5, z1, d, only_solid=True)
    if x1 - x0 >= 3:
        for x in (x0 + 0.75, x1 - 1.25):
            m.box(x, y0 - 0.3, lid - 0.75, x + 0.5, y0 + 0.3, lid + 0.5, "bare_metal")
        text(m, x0 + 1.5, x1 - 1.5, z0 + 0.75, y0, stripe or "stencil", seed, 0.5)


def build_ammo_wall():
    """Ammunition wall: shelves of latched crates, boxes of rounds with their
    brass showing, stood magazines and grenades."""
    m = wall()
    upright(m, -0.5, 0.5)
    rnd = random.Random(7)
    for row, sz in enumerate((2, 7.5, 13, 18.5)):
        if row:
            shelf(m, -15, 15, -3, sz, lit="window_dim")
        for (a, b) in ((-14.7, -0.7), (0.8, 14.8)):
            x = a
            while x < b - 1.5:
                kind = rnd.choice(("crate", "crate", "rounds", "mags", "nades"))
                w = min({"crate": rnd.uniform(3.5, 5), "rounds": 3.5, "mags": 4, "nades": 3.6}[kind], b - x)
                h = rnd.choice((2.5, 3, 3.5))
                if kind == "crate" or w < 3:
                    crate(m, x, -2.7, sz, x + w - 0.3, 0, sz + h, rnd.choice(("olive", "olive2", "gunmetal", "ochre", "steel2")), int(x * 9 + row), "hazard" if row % 2 else None)
                elif kind == "rounds":
                    m.box(x, -2.7, sz, x + w - 0.3, 0, sz + 2, "bark")
                    m.box(x, -2.7, sz + 0.5, x + w - 0.3, -2.2, sz + 1.5, "war_red")
                    for i in range(3):
                        for j in range(2):
                            m.bar((x + 0.6 + i, -2 + j * 1.1, sz + 2), (x + 0.6 + i, -2 + j * 1.1, sz + 3), 0.42, "brass")
                            m.dot(x + 0.6 + i, -2 + j * 1.1, sz + 3.3, "copper", 0.4)
                elif kind == "mags":
                    for i in range(3):
                        m.box(x + i * 1.3, -2.5, sz, x + i * 1.3 + 0.9, -0.5, sz + 3.2, "gunmetal")
                        m.box(x + i * 1.3, -2.5, sz + 0.8, x + i * 1.3 + 0.9, -2, sz + 1.3, "orange")
                        m.box(x + i * 1.3, -2.2, sz + 3.2, x + i * 1.3 + 0.9, -1, sz + 3.7, "brass")
                else:
                    m.box(x, -2.7, sz, x + w - 0.3, 0, sz + 1, "ore_grey")
                    for i in range(2):
                        m.ellipsoid((x + 0.8 + i * 1.6, -1.4, sz + 1.8), (0.75, 0.75, 1.1), "olive2")
                        m.box(x + 0.5 + i * 1.6, -1.6, sz + 2.8, x + 1.1 + i * 1.6, -1, sz + 3.3, "bare_metal")
                x += w
    return header(m, (-8, 8))


def build_mag_box():
    """Open ammo box: an olive crate with a livery band, its lid propped
    against the back, four magazines standing in it showing brass."""
    m = V.Model(12, 9, 10)
    L = KL.Lights()
    m.box(-5.5, -3.5, 0.5, 5.5, 3.5, 5, "olive")
    m.box(-6, -4, 0, 6, 4, 0.8, "olive2")
    m.box(-4.8, -2.8, 1.5, 4.8, 2.8, 5, 0)
    m.box(-4.8, -2.8, 1, 4.8, 2.8, 1.5, "dark")
    m.box(-5.8, -3.8, 4.5, 5.8, -3.2, 5, "olive2")
    m.box(-5.5, -3.9, 2.5, 5.5, -3.4, 3.5, "orange")
    for x in (-4, 3):
        m.box(x, -4.2, 3, x + 1, -3.4, 4.5, "bare_metal")
    m.box(-5.5, 3.5, 4.5, 5.5, 4, 9.5, "olive2")
    m.box(-5, 3.2, 5, 5, 3.6, 9, "olive")
    text(m, -3.5, 3.5, 6.5, 3, "hazard", 4, 1.0)
    for x in (-4.2, -1.8, 0.6, 3.0):
        m.box(x, -1.2, 1.5, x + 1.5, 1.4, 6.8, "gunmetal")
        m.box(x, -1.2, 2, x + 0.5, -0.8, 6.8, "steel2")
        m.box(x, -1.3, 5.4, x + 1.5, -0.8, 6, "orange2")
        m.box(x + 0.25, -0.8, 6.8, x + 1.25, 1, 7.3, "brass")
        m.box(x + 0.25, -0.8, 7.3, x + 1.25, 0.2, 7.8, "copper")
    m.box(-1.5, -4.2, 1, 1.5, -3.8, 1.5, "lamp_amber")
    m.soft = False
    L.add(m, 0.5, -4, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------- stage 4a: outfitters

BUST_TOP = 14


def build_bust():
    """Display bust: a turned pedestal with a livery ring and a jointed neck,
    BUST_TOP high, where a head layer starts."""
    m = V.Model(10, 10, BUST_TOP)
    L = KL.Lights()
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    m.col(r < 4.2, 0, 0.5, "dark")
    m.col(r < 4.6, 0.5, 1.5, "gunmetal2")
    m.cylinder((0, 0, 1.5), 3.8, 1.5, "z", "white", r2=2.9)
    m.col(r < 2.9, 3, 8.5, "white")
    a = np.mod(np.arctan2(Y, X) / TAU * 12, 1)
    m.col((r < 3.1) & (r > 2.5) & (a < 0.3), 3.5, 6.5, "white2")
    m.col(r < 3.2, 7, 8, "orange")
    m.cylinder((0, 0, 8.5), 2.9, 1.5, "z", "white2", r2=4.2)
    m.col(r < 4.3, 10, 11.5, "white2")
    m.col((r < 4.3) & (r > 3.8) & (Y < 0), 10.5, 11, "lamp_amber")
    m.col(r < 3.4, 11.5, 12, "gunmetal")
    m.col(r < 1.6, 11.5, BUST_TOP, "ivory2")
    m.col((r < 1.8) & (r > 1.2), 12.5, 13, "steel2")
    m.soft = False
    L.add(m, 0.5, -4, 10, "lamp_amber")
    L.finish(m, beacon=False)
    return m


CLOTH = ("fabric_rust", "fabric_sage", "fabric_oat", "corv_navy", "war_red", "teal", "ivory", "olive", "umbra_violet", "ochre")


def build_clothes_rail():
    """Clothes rail on the back wall: jackets on hangers along a steel bar, a
    shelf of folded shirts above, boots below, a lit header."""
    m = wall("wood_warm2")
    rnd = random.Random(11)
    x, last = -14.3, ""
    while x < 13:
        c = rnd.choice([q for q in CLOTH if q != last])
        last = c
        w = rnd.choice((1.5, 1.5, 2, 2.5))
        garment(m, x, w, -1.6, 1.2, 16.5, rnd.uniform(7.5, 11), c, rnd.choice((None, None, "ivory", "brass")), 18)
        x += w + 0.5
    m.bar((-15, -1.6, 18), (15, -1.6, 18), 0.45, "bare_metal")
    for x in (-13, -7.5, -2, 3.5, 9):                                    # boots under the rail
        c = rnd.choice(("bark", "gunmetal2", "fabric_rust"))
        for q in (0, 1.9):
            m.box(x + q, -2.6, 2, x + q + 1.4, -0.4, 3, "dark")
            m.box(x + q, -2.6, 2.5, x + q + 1.4, -0.4, 3.5, c)
            m.box(x + q, -1.4, 3, x + q + 1.4, -0.2, 5.2, c)
    shelf(m, -15, 15, -3, 20, lit="window_dim")
    x = -14.5
    while x < 12.5:
        cs = [rnd.choice(CLOTH) for _ in range(3)]
        fold(m, x, -2.5, 20, x + 3, -0.3, cs, rnd.choice((2, 3)))
        x += 3.7
    return header(m, cap="wood_warm2")


def build_med_cabinet():
    """Pharmacy cabinet: white with a green cross, rows of health shots and
    pill bottles behind a glass front, a pull-out drawer."""
    m = V.Model(17, 9, 17)
    L = KL.Lights()
    m.box(-7, -3, 0, 7, 3.5, 1, "dark")
    m.block(-8, -3.5, 1, 8, 4, 13, "white", 0.8)
    m.box(-7, -4, 4, 7, 1, 12, 0)
    m.box(-7, 0.5, 4, 7, 1, 12, "ivory2")
    m.box(-7.5, -4, 1.5, 7.5, -3.4, 3, "white2")
    m.box(-1.5, -4.3, 2, 1.5, -3.9, 2.5, "steel2")
    m.box(-7.5, -4, 3.2, 7.5, -3.4, 3.8, "orange")
    rnd = random.Random(3)
    for row, z in enumerate((4, 6.7, 9.4)):
        m.box(-7, -3, z - 0.3, 7, 1, z + 0.2, "steel")
        x = -6.4
        while x < 6.3:
            if rnd.random() < 0.6:                                      # an injector
                c = rnd.choice(("lamp_green_dim", "cyan_dim", "war_red"))
                m.bar((x, -2, z), (x, -2, z + 1.6), 0.4, "ivory")
                m.box(x - 0.25, -2.5, z + 0.5, x + 0.25, -2, z + 1.2, c)
                m.dot(x, -2, z + 2, "bare_metal", 0.35)
                x += 1.1
            else:
                bottle(m, x + 0.3, -1.6, z, 2.2, 0.7, rnd.choice(("ochre", "teal", "ivory")), "ivory")
                x += 1.9
    for x in (-7.5, 7, -0.25):
        m.box(x, -4, 4, x + 0.5, -3.5, 12, "bare_metal")
    m.box(-7.5, -4, 11.8, 7.5, -3.5, 12.3, "bare_metal")
    m.box(1, -4.2, 7.5, 1.5, -3.8, 9, "steel2")
    m.block(-8, -3.8, 12.5, 8, 4, 13.5, "white2", 0.8)
    m.block(-2.5, -1, 13.5, 2.5, 0.5, 14, "steel2", 0.3)                   # the cross stands on the roof
    m.box(-0.9, -0.8, 13.5, 0.9, 0.3, 17, "lamp_green_dim")
    m.box(-1.9, -0.8, 14.4, 1.9, 0.3, 16.1, "lamp_green_dim")
    m.soft = False
    L.add(m, 0.5, -0.5, 15, "lamp_green_dim")
    L.finish(m, beacon=False)
    return m


def build_nade_crate():
    """Open crate of frag grenades sitting in cut foam."""
    m = V.Model(12, 9, 9)
    L = KL.Lights()
    m.box(-6, -4, 0, 6, 4, 0.8, "olive2")
    m.box(-5.5, -3.5, 0.5, 5.5, 3.5, 5, "olive")
    for x in (-5.8, 5.2):
        m.box(x, -3.8, 0.5, x + 0.6, 3.8, 5.3, "olive2")
    m.box(-4.8, -2.8, 4, 4.8, 2.8, 5, 0)
    m.box(-4.8, -2.8, 3.5, 4.8, 2.8, 4, "ore_grey")
    m.box(-5.5, -3.9, 2.4, 5.5, -3.4, 3.4, "hazard_k")
    for x in np.arange(-5.5, 5, 2):
        m.box(x, -3.9, 2.4, x + 1, -3.4, 3.4, "hazard")
    m.box(-5.5, 3.5, 4.5, 5.5, 4, 8.5, "olive2")
    m.box(-4.8, 3.2, 5, 4.8, 3.6, 8, "ore_grey")
    for gx in (-3, 0, 3):
        for gy in (-1.3, 1.4):
            m.cylinder((gx, gy, 3.6), 1.4, 0.4, "z", "dark")
            m.ellipsoid((gx, gy, 5), (1.05, 1.05, 1.4), "atlas_green" if (gx + gy) % 2 > 1 else "olive")
            for z in (4.4, 5.4):
                m.box(gx - 1.1, gy - 1.1, z, gx + 1.1, gy + 1.1, z + 0.3, "olive2", only_solid=True)
            m.box(gx - 0.4, gy - 0.4, 6.2, gx + 0.4, gy + 0.4, 7, "bare_metal")
            m.bar((gx + 0.3, gy, 7), (gx + 1.1, gy - 0.3, 5.6), 0.3, "steel2")
            m.dot(gx - 0.8, gy - 0.3, 6.8, "brass", 0.4)
    m.box(-1.5, -4.1, 1, 1.5, -3.7, 1.6, "lamp_amber")
    m.soft = False
    L.add(m, 0.5, -4, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------ stage 4b: food court

FOOD_BED = 8


def build_food_case():
    """Food warmer: a steel counter with doors and a livery band, a glass
    top the dish sits on, two hooded heat lamps on a bent rail."""
    m = V.Model(13, 10, 17)
    L = KL.Lights()
    m.box(-5, -3, 0, 5, 3, 1, "dark")
    m.block(-5.5, -3.5, 1, 5.5, 3.5, FOOD_BED - 1, "steel", 0.5)
    for x in (-5, 0.3):
        m.sink(x, x + 4.7, 1.5, 4, -3.5, 0.5, "steel2")
        m.box(x + 1.4, -3.8, 3.4, x + 3.3, -3.3, 3.8, "bare_metal")
    m.box(-5.5, -3.9, 4.5, 5.5, -3.4, 5.5, "orange")
    for k in range(3):
        m.cylinder((-3.5 + k * 1.6, -4.2, 6.2), 0.45, 0.6, "y", "dark")
    m.box(2, -3.9, 6, 4.5, -3.4, 6.5, "lamp_amber")
    m.block(-6, -4, 7, 6, 4, 7.5, "bare_metal", 0.6)
    m.block(-5.5, -3.5, 7, 5.5, 3.5, FOOD_BED, "steel2", 0.5)
    m.box(-4.8, -2.8, 7.5, 4.8, 2.8, FOOD_BED, "glass")
    glint(m, ((-3.6, 1.4, 8), (-3, 2, 8)), 0.3)
    for x in (-5, 5):
        m.bar((x, 3.2, 8), (x, 3.2, 14.6), 0.4, "steel2")
    m.bar((-5, 3.2, 14.8), (5, 3.2, 14.8), 0.45, "bare_metal")
    for x in (-2.5, 2.5):
        m.bar((x, 3.2, 14.8), (x, 1.6, 14.4), 0.35, "steel2")
        m.cylinder((x, 1.4, 12.6), 1.5, 1.8, "z", "copper", r2=0.6)
        m.cylinder((x, 1.4, 12.2), 1.0, 0.5, "z", "ember")
    m.soft = False
    L.add(m, 0.5, -3.5, 6, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def pack(m, x, y, z, w, d, h, mat, seed):
    """Something wrapped or boxed on a shelf."""
    m.box(x, y, z, x + w, y + d, z + h, mat)
    m.box(x, y, z + h - 0.5, x + w, y + 0.5, z + h, dark(mat), only_solid=True)
    if w >= 1.4:
        m.box(x + 0.4, y - 0.01, z + 0.5, x + w - 0.4, y + 0.5, z + h * 0.6, "stencil" if seed % 2 else "ivory", only_solid=True)


def build_food_fridge():
    """Grab-and-go fridge: a cabinet with a framed glass door, four lit
    shelves of bottles, cans, packs and sandwiches, a grille at its foot."""
    m = V.Model(15, 10, 26)
    L = KL.Lights()
    m.box(-7, -2.5, 0, 7, 4, 25, "white")
    m.box(-6, -3, 4, 6, 1.5, 21.5, 0)
    m.box(-6, 1, 4, 6, 1.5, 21.5, "ivory2")
    m.box(-6.5, -3, 0.5, 6.5, -2, 3, "gunmetal2")
    for x in np.arange(-6, 6, 1):
        m.box(x, -3.01, 1, x + 0.5, -2.5, 2.5, "dark")
    rnd = random.Random(5)
    cols = ("red", "teal", "ochre", "ivory", "war_red", "opt_yellow", "fabric_oat", "blue", "atlas_green")
    for sz in (4, 8.4, 12.8, 17.2):
        m.box(-6, -2.5, sz - 0.4, 6, 1, sz, "bare_metal")
        m.box(-6, -2.5, sz + 3.8, 6, -2, sz + 4, "window_dim")
        x = -5.7
        while x < 5.2:
            k = rnd.random()
            c = rnd.choice(cols)
            if k < 0.45:
                bottle(m, x + 0.6, -1, sz, rnd.uniform(2.6, 3.4), 0.65, c, "steel")
                x += 1.45
            elif k < 0.7:
                m.cylinder((x + 0.6, -1, sz), 0.6, 1.8, "z", c)
                m.cylinder((x + 0.6, -1, sz + 1.8), 0.5, 0.4, "z", "bare_metal")
                x += 1.45
            else:
                w = min(rnd.uniform(1.6, 2.6), 5.9 - x)
                pack(m, x, -1.8, sz, w, 2, rnd.uniform(1.5, 2.6), c, int(x * 7))
                x += w + 0.3
    for (x0, z0, x1, z1) in ((-6.5, 3.2, 6.5, 3.8), (-6.5, 21, 6.5, 21.6), (-6.5, 3.2, -6, 21.6), (6, 3.2, 6.5, 21.6)):
        m.box(x0, -3.2, z0, x1, -2.6, z1, "bare_metal")
    m.bar((5.4, -3.8, 10), (5.4, -3.8, 15), 0.4, "steel2")
    for z in (10, 15):
        m.bar((5.4, -3.8, z), (6, -3, z), 0.35, "steel2")
    for gx, n in ((-4.5, 6), (-3.5, 3)):
        for k in range(n):
            m.box(gx + k * 0.5, -3.2, 14 + k, gx + k * 0.5 + 0.5, -2.8, 15 + k, "helix_white")
    m.block(-7.3, -3.5, 22, 7.3, 4, 25.5, "orange", 0.6)
    m.box(-6, -3.8, 22.7, 6, -3.4, 24.8, "umbra_black")
    text(m, -5, 5, 23.2, -4, "window_dim", 12, 1.0)
    m.box(-6, -3.9, 25, 6, -3.4, 25.5, "orange2")
    m.soft = False
    L.add(m, 0.5, -3.5, 24, "lamp_white")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_sh_food_case": build_food_case,
    "vx_sh_food_fridge": build_food_fridge,
    "vx_sh_bust": build_bust,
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
