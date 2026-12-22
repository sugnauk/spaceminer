"""Galaxy at Large: SHOPS kit: the fittings of the barber, the clothes shop
and the food counters (stations/showroom.gd build_floor()), laid out like
real shops: a chair before every mirror, racks of clothes you walk between,
and one long glass counter with the kitchen working behind it.

Run from the repo root:
    python3 art/voxel/pipeline/shops.py [names...] [--fast]

Same grid, axes, livery materials and glass trick as showroom.py.

vx_sh_barber         barber station on the back wall, 22 wide: a big mirror
                     in a ring of bulbs over a shelf of bottles and drawers.
vx_sh_barber_chair   the chair, facing the camera; its seat is SEAT_Z up.
vx_sh_barber_pole    striped pole on a foot, for the shopfront.
vx_sh_till           a small sales desk with a till, 18 wide.
vx_sh_rack_torso     free-standing double clothes rack: jackets and tops.
vx_sh_rack_legs      the same for trousers, clipped on hangers.
vx_sh_rack_helmet    stepped hat stand: caps, beanies and wide brims.
vx_sh_fold_table     a timber table of folded shirts in stacks.
vx_sh_fitting        two fitting-room booths, 36 wide: one curtain drawn,
                     one open on its mirror.
vx_sh_deli           the food counter, 72 wide: dishes lie on its lit bed
vx_sh_deli_lid       (DELI_BED up) at x = DELI_BAYS, the till at its east
                     end; the lid (glass and frame) is drawn over them.
vx_sh_kitchen_*      the kitchen on the back wall behind the counter, 72
                     wide, under three lit menu boards: noodles (steaming
                     pots, lanterns), grill (a fire and skewers), cafe
                     (coffee machine, buns), bar (bottles and taps).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

SEAT_Z = 7
DELI_BED = 7
DELI_BAYS = (-26.0, -11.0, 4.0, 19.0)
CLOTH = ("fabric_rust", "fabric_sage", "fabric_oat", "corv_navy", "war_red", "teal", "ivory", "olive", "umbra_violet", "ochre")
DENIM = ("corv_navy", "fabric_oat", "olive", "gunmetal2", "steel2", "fabric_rust")


def _face(m, x0, x1, z0, z1, mat, j=0):
    """KI.face_cells, where a zero width or height means one cell."""
    KI.face_cells(m, x0, x1 if x1 > x0 else x0 + 1, z0, max(z1, z0 + 1), mat, j=j)


# ---------------------------------------------------------------- barber


def build_barber():
    m = V.Model(22, 8, 30)
    L = KL.Lights()
    m.box(-11, 2, 0, 11, 4, 30, "gunmetal2")
    # tiled splash either side of the mirror
    for z in range(10, 27, 3):
        _face(m, -11, 11, z, z + 1, "gunmetal", j=6)
    # mirror: steel frame, glass with a slanted glint, bulbs all round
    m.box(-8, 1, 11, 8, 2, 26, "steel")
    m.box(-7, 0.5, 12, 7, 1, 25, "glass")
    for i in range(6):
        for w in (0, 1, 4):
            K.vox(m, -4 + i + w, 0.5, 14 + int(i * 1.6), "helix_glow")
    for bz in range(12, 26, 3):
        for bx in (-7.5, 7.5):
            K.vox(m, bx, 0.5, bz, "lamp_white")
    for bx in range(-5, 7, 3):
        K.vox(m, bx, 0.5, 25, "lamp_white")
    # shelf, bottles, drawers
    m.box(-10, -2, 9, 10, 2, 10, "orange")
    m.box(-10, -1, 2, 10, 2, 9, "white2")
    for x0 in (-9.5, -3, 3.5):
        _face(m, x0, x0 + 6, 3, 8, "white", j=3)
        _face(m, x0 + 2, x0 + 4, 6, 7, "steel2", j=3)
    m.box(-10, 0, 0, 10, 2, 2, "gunmetal")
    for i, (bx, h) in enumerate(((-9, 3), (-7.5, 2), (-6, 4), (4, 2), (5.5, 3), (7, 2), (8.5, 4))):
        mat = ("cyan", "red", "gold", "teal", "ivory", "green_glow", "umbra_violet")[i]
        m.box(bx - 0.5, -1, 10, bx + 0.5, 0, 10 + h, mat)
    m.box(-1.5, -1.5, 10, 1.5, 0.5, 11, "ivory")                 # folded towel
    m.box(-11, 0, 27, 11, 2, 30, "orange")
    _face(m, -11, 11, 28, 29, "lamp_white", j=4)
    L.add(m, 0.5, -0.5, 27, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_barber_chair():
    m = V.Model(16, 18, 20)
    x, y, z = m._grid()
    r = np.hypot(x, y)
    m.fill((r < 5) & (z < 1), "steel2")
    m.fill((r < 4) & (z < 1), "steel")
    m.fill((r < 1.6) & (z >= 1) & (z < 5), "steel")
    m.box(-4, -4, 5, 4, 4, SEAT_Z, "war_red")                  # seat
    _face(m, -4, 4, 5, 6, "steel", j=5)
    m.box(-4, 4, 6, 4, 6, 16, "war_red")                       # back
    for sx in (-2, 0, 2):
        _face(m, sx, sx, 8, 15, "dark", j=13)
    m.box(-2.5, 4, 16, 2.5, 6, 19, "war_red")                  # headrest
    for ax in (-6, 4):
        m.box(ax, -3, 9, ax + 2, 4, 10, "dark")
        m.box(ax + 0.5, -3, 5, ax + 1.5, -2, 9, "steel")
        m.box(ax + 0.5, 3, 5, ax + 1.5, 4, 9, "steel")
    m.box(-3, -7, 2, 3, -5, 3, "steel")                         # footrest
    m.box(-0.5, -6, 2, 0.5, -4, 5, "steel2")
    return m


def build_barber_pole():
    m = V.Model(8, 8, 26)
    L = KL.Lights()
    x, y, z = m._grid()
    r = np.hypot(x, y)
    m.fill((r < 3.6) & (z < 2), "gunmetal2")
    m.fill((r < 1.2) & (z >= 2) & (z < 7), "steel")
    m.fill((r < 3) & (z >= 7) & (z < 9), "steel")
    body = (r < 2.6) & (z >= 9) & (z < 21)
    m.fill(body, "white")
    band = np.floor((np.arctan2(y, x) / (2 * np.pi) * 6 + z * 0.5)) % 6
    m.fill(body & (band < 2), "war_red")
    m.fill(body & (band == 3), "corv_navy")
    m.fill((r < 3) & (z >= 21) & (z < 23), "steel")
    m.fill((r < 2.2) & (z >= 23) & (z < 25), "lamp_white")
    L.add(m, 0.5, -0.5, 24, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_till():
    m = V.Model(20, 12, 14)
    L = KL.Lights()
    m.box(-9, -4, 0, 9, 4, 1, "gunmetal2")
    m.box(-9, -4, 1, 9, 4, 8, "wood_warm")
    for px in range(-8, 9, 4):
        _face(m, px, px, 2, 7, "wood_warm2", j=2)
    _face(m, -9, 9, 6, 7, "orange", j=2)
    m.box(-10, -5, 8, 10, 5, 9, "ivory")
    m.box(1, -1, 9, 7, 3, 11, "gunmetal")
    m.box(1.5, 1, 11, 6.5, 2, 14, "gunmetal2")
    _face(m, 2, 6, 11, 13, "cyan_dim", j=7)
    m.box(-7, -3, 9, -4, 0, 10, "orange2")                       # a wrapped parcel
    L.add(m, 4.5, 0.5, 12, "cyan")
    L.finish(m, beacon=False)
    return m


# --------------------------------------------------------------- clothes


def _rack_frame(m, w):
    for px in (-w, w - 1):
        m.box(px, -1, 1, px + 1, 1, 17, "steel")
        m.box(px, -5, 0, px + 1, 5, 1, "gunmetal")
    m.box(-w, -3, 16, w, -2, 17, "steel")
    m.box(-w, 2, 16, w, 3, 17, "steel")
    for px in (-w, w - 1):
        m.box(px, -3, 16, px + 1, 3, 17, "steel")
    m.box(-w, -4, 1, w, 4, 2, "gunmetal2")
    # the livery ticket on top
    m.box(-4, -1, 17, 4, 1, 21, "orange")
    _face(m, -3, 3, 18, 20, "lamp_amber", j=5)


def build_rack_torso():
    """Two rails of jackets back to back, sleeves hanging, some with a
    second colour at the hem and collar."""
    m = V.Model(32, 12, 22)
    _rack_frame(m, 15)
    rnd = np.random.default_rng(4)
    last = ""
    for y0, y1 in ((2, 5), (-5, -2)):
        x = -13.5
        while x < 12:
            w = int(rnd.integers(2, 4))
            mat = CLOTH[int(rnd.integers(0, len(CLOTH)))]
            if mat == last:
                continue
            last = mat
            low = 16 - int(rnd.integers(8, 12))
            m.box(x, y0, low, x + w - 0.4, y1, 15, mat)
            m.box(x, y0 + 0.5, 15, x + w - 0.4, y1 - 0.5, 16, mat)
            if w == 3:
                m.box(x + 1, y0, low, x + 2, y0 + 1, 15, CLOTH[int(rnd.integers(0, len(CLOTH)))])
            x += w
    return m


def build_rack_legs():
    m = V.Model(32, 12, 22)
    _rack_frame(m, 15)
    rnd = np.random.default_rng(9)
    for y0, y1 in ((2, 4), (-4, -2)):
        x = -13.5
        i = int(rnd.integers(0, 6))
        while x < 11:
            mat = DENIM[i % len(DENIM)]
            low = 4 + int(rnd.integers(0, 2))
            m.box(x, y0, 13, x + 3.4, y1, 15, mat)              # waist
            m.box(x, y0, low, x + 1.2, y1, 13, mat)             # two legs
            m.box(x + 2, y0, low, x + 3.4, y1, 13, mat)
            m.box(x + 1, y0, 15, x + 2, y1, 16, "steel2")       # clip
            x += 4.5
            i += 1
    return m


def _hat(m, cx, cy, z0, kind, mat):
    x, y, z = m._grid()
    r = np.hypot(x - cx, y - cy)
    if kind == "brim":
        m.fill((r < 3.4) & (z >= z0) & (z < z0 + 1), mat)
        m.fill((r < 2) & (z >= z0 + 1) & (z < z0 + 3), mat)
        m.fill((r < 2.3) & (r >= 1.6) & (z >= z0 + 1) & (z < z0 + 2), "dark")
    elif kind == "cap":
        m.fill((r < 2.3) & (z >= z0) & (z < z0 + 2), mat)
        m.box(cx - 1.5, cy - 4, z0, cx + 1.5, cy - 2, z0 + 1, "dark")
    else:
        m.fill((r < 2.3) & (z >= z0) & (z < z0 + 3), mat)
        m.fill((r < 2.6) & (z >= z0) & (z < z0 + 1), "ivory")


def build_rack_helmet():
    """Three steps of hats, tallest at the back."""
    m = V.Model(28, 16, 22)
    kinds = ("cap", "beanie", "brim")
    k = 0
    for row, (y0, h) in enumerate(((-7, 4), (-2, 9), (3, 14))):
        m.box(-13, y0, 0, 13, y0 + 5, h, "wood_warm" if row % 2 == 0 else "wood_warm2")
        _face(m, -13, 13, h - 1, h, "orange", j=int(y0 + 8))
        for i, cx in enumerate((-9, -3, 3, 9)):
            _hat(m, cx, y0 + 2.5, h, kinds[(i + row) % 3], CLOTH[(k * 3 + row) % len(CLOTH)])
            k += 1
    return m


def build_fold_table():
    m = V.Model(28, 16, 14)
    m.box(-13, -7, 7, 13, 7, 8, "wood_warm")
    for px in (-12, 11):
        for py in (-6, 5):
            m.box(px, py, 0, px + 1, py + 1, 7, "wood_warm2")
    m.box(-11, -5, 3, 11, 5, 4, "wood_warm2")
    rnd = np.random.default_rng(2)
    for cx in (-9, -3, 3, 9):
        for cy in (-3, 3):
            for k in range(int(rnd.integers(2, 5))):
                m.box(cx - 2, cy - 2, 8 + k, cx + 2, cy + 2, 9 + k, CLOTH[int(rnd.integers(0, len(CLOTH)))])
        for k in range(2):
            m.box(cx - 2, -3, 4 + k, cx + 2, 3, 5 + k, CLOTH[int(rnd.integers(0, len(CLOTH)))])
    return m


def build_fitting():
    m = V.Model(36, 14, 30)
    L = KL.Lights()
    m.box(-18, 5, 0, 18, 7, 30, "gunmetal2")
    for px in (-18, -1, 16):
        m.box(px, -5, 0, px + 2, 7, 28, "wood_warm")
    m.box(-18, -6, 26, 18, 7, 30, "orange")
    _face(m, -18, 18, 27, 28, "lamp_white", j=1)
    # west booth: the curtain is drawn, in folds
    for i, px in enumerate(range(-16, -1)):
        m.box(px, -4 + (i % 3 == 0), 2, px + 1, -3 + (i % 3 == 0), 26, "war_red" if i % 3 else "red_dark")
    # east booth: open, its mirror and a stool inside, the curtain tied back
    m.box(3, 4, 3, 14, 5, 24, "steel")
    m.box(4, 3.5, 4, 13, 4, 23, "glass")
    for i in range(6):
        K.vox(m, 6 + i, 3.5, 9 + int(i * 1.7), "helix_glow")
        K.vox(m, 7 + i, 3.5, 9 + int(i * 1.7), "helix_glow")
    for px in (13, 14, 15):
        m.box(px, -4 + (px % 2), 2, px + 1, -3 + (px % 2), 26, "war_red" if px % 2 else "red_dark")
    m.box(1, -5, 0, 16, 5, 1, "fabric_oat")
    L.add(m, 8.5, 0.5, 25, "lamp_white")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------------------------ food

DELI = (76, 16, 18)


def build_deli():
    """The counter: a livery body with a tray rail, a lit bed the length of
    it with a price plate before each dish, and the till at the east end."""
    m = V.Model(*DELI)
    L = KL.Lights()
    m.box(-36, -5, 0, 36, 6, 1, "gunmetal2")
    m.box(-36, -6, 1, 36, 6, DELI_BED, "white2")
    for px in range(-35, 36, 5):
        _face(m, px, px, 1, DELI_BED, "steel", j=2)
    _face(m, -36, 36, 2, 3, "orange", j=2)
    m.box(-36, -8, 5, 28, -7, 6, "steel")                       # tray rail
    for px in range(-34, 28, 12):
        m.box(px, -7, 5, px + 1, -6, 6, "steel2")
    m.paint_top(K.rect_mask(m, -36, -6, 28, 6), "steel2")
    m.paint_top(K.rect_mask(m, -35, -5, 27, 4), "ivory")
    for bx in DELI_BAYS:
        m.paint_top(K.rect_mask(m, bx - 6, -4, bx + 6, 3), "white")
        _face(m, bx - 3, bx + 3, 4, 6, "lamp_amber", j=2)
    for bx in (-18.5, -3.5, 11.5):
        m.box(bx - 0.5, -5, DELI_BED, bx + 0.5, 4, DELI_BED + 1, "steel")
    # the till end: a solid worktop with the till and a stack of cups
    m.box(28, -6, DELI_BED, 37, 6, DELI_BED + 2, "wood_warm")
    m.box(30, 0, DELI_BED + 2, 36, 4, DELI_BED + 4, "gunmetal")
    m.box(30.5, 2, DELI_BED + 4, 35.5, 3, DELI_BED + 7, "gunmetal2")
    _face(m, 31, 35, DELI_BED + 4, DELI_BED + 6, "cyan_dim", j=10)
    m.box(29, -4, DELI_BED + 2, 31, -2, DELI_BED + 6, "ivory")
    # back rail: the glass's posts stand on it
    m.box(-36, 5, DELI_BED, 28, 6, DELI_BED + 7, "glass")
    m.box(-36, 5, DELI_BED + 7, 28, 6, DELI_BED + 8, "steel")
    L.add(m, 33.5, 1.5, DELI_BED + 6, "cyan")
    for bx in DELI_BAYS:
        L.add(m, bx + 0.5, 4, DELI_BED + 7, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_deli_lid():
    """The glass over the dishes: a top rail on posts with a warm light
    line, glints between."""
    m = V.Model(*DELI)
    for px in (-36, -19, -4, 11, 27):
        m.box(px, -6, DELI_BED, px + 1, -5, DELI_BED + 7, "steel2")
    m.box(-36, -6, DELI_BED + 7, 28, -5, DELI_BED + 8, "steel")
    m.box(-36, -6, DELI_BED, 28, -5.5, DELI_BED + 1, "steel")
    for px in (-36, 27):
        m.box(px, -6, DELI_BED + 7, px + 1, 6, DELI_BED + 8, "steel")
    _face(m, -35, 27, DELI_BED + 7, DELI_BED + 8, "lamp_amber", j=2)
    for gx in (-33, -15, 0, 15):
        for i in range(3):
            K.vox(m, gx + i, -5.5, DELI_BED + 2 + int(i * 1.5), "helix_glow")
    return m


def _kitchen():
    """The shell every kitchen shares: a tiled wall, a steel worktop, an
    extractor and three lit menu boards over it."""
    m = V.Model(76, 10, 40)
    L = KL.Lights()
    m.box(-38, 3, 0, 38, 5, 40, "white2")
    for z in range(11, 27, 3):
        _face(m, -38, 38, z, z + 1, "ivory", j=8)
    m.box(-38, -3, 0, 38, 3, 9, "steel2")
    for x0 in range(-37, 37, 9):
        _face(m, x0, x0 + 7, 1, 8, "steel", j=2)
        _face(m, x0 + 2, x0 + 5, 6, 7, "gunmetal", j=2)
    m.box(-38, -4, 9, 38, 3, 10, "steel")
    # menu boards: a livery frame, a dark board, a picture and its lines
    m.box(-38, 0, 27, 38, 3, 40, "orange")
    pics = ("war_red", "gold", "lamp_green", "orange2", "teal", "ochre")
    for b, x0 in enumerate((-36, -11, 14)):
        m.box(x0, -0.5, 28, x0 + 22, 0, 39, "dark")
        for k in range(2):
            px = x0 + 2 + k * 10
            _face(m, px, px + 6, 33, 37, pics[(b * 2 + k) % 6], j=4)
            _face(m, px + 1, px + 4, 34, 36, "ivory", j=4)
            _face(m, px, px + 7, 31, 31, "lamp_white", j=4)
            _face(m, px, px + 4, 29, 29, "lamp_amber", j=4)
        L.add(m, x0 + 11.5, -1, 34, "lamp_white")
    return m, L


def _shelf(m, x0, x1, z):
    m.box(x0, 0, z, x1, 3, z + 1, "wood_warm")


def _bottles(m, x0, x1, z, seed):
    rnd = np.random.default_rng(seed)
    cols = ("green_glow", "ochre", "red", "cyan", "ivory", "gold", "teal", "umbra_violet")
    x = x0 + 1
    while x < x1 - 1:
        h = int(rnd.integers(3, 6))
        c = cols[int(rnd.integers(0, len(cols)))]
        m.box(x, 1, z, x + 1.5, 2.5, z + h - 1, c)
        K.vox(m, x + 0.5, 1.5, z + h - 1, c)
        x += 2.5


def _pot(m, cx, z0, rad, h, mat="steel"):
    x, y, z = m._grid()
    r = np.hypot(x - cx, y + 0.5)
    m.fill((r < rad) & (z >= z0) & (z < z0 + h), mat)
    m.fill((r < rad - 0.8) & (z >= z0 + h - 1) & (z < z0 + h), "ochre")


def _crockery(m, x0, x1, z):
    x = x0 + 2.5
    k = 0
    while x < x1 - 1:
        m.box(x - 1.5, 0.5, z, x + 1.5, 2.5, z + 2 + k % 3, ("ivory", "teal", "white")[k % 3])
        x += 4.5
        k += 1


def _hood(m, L, x0, x1):
    m.box(x0, -3, 23, x1, 3, 27, "steel2")
    m.box(x0 + 1, -3.5, 22, x1 - 1, 3, 23, "gunmetal")
    _face(m, x0 + 2, x1 - 2, 24, 25, "orange", j=2)
    L.add(m, (x0 + x1) / 2 + 0.5, -2, 21, "lamp_amber")


def build_kitchen_noodles():
    m, L = _kitchen()
    _hood(m, L, -14, 14)
    for cx in (-9, 0, 9):
        m.box(cx - 3, -3, 10, cx + 3, 2, 11, "gunmetal2")
        _face(m, cx - 2, cx + 2, 10, 10, "lamp_amber", j=2)
        _pot(m, cx, 11, 3.4, 5)
    for x0 in (-37, 16):
        _shelf(m, x0, x0 + 21, 18)
        _crockery(m, x0, x0 + 21, 19)
        m.box(x0 + 3, -2, 10, x0 + 11, 2, 12, "wood_warm")          # noodle trays
        m.box(x0 + 3.5, -1.5, 12, x0 + 10.5, 1.5, 13, "ivory")
        _pot(m, x0 + 16, 10, 2.5, 3, "red_dark")
    L.finish(m, beacon=False)
    return m


def build_kitchen_grill():
    m, L = _kitchen()
    _hood(m, L, -18, 18)
    m.box(-17, -3, 10, 17, 3, 12, "gunmetal2")
    m.box(-16, -2, 12, 16, 2, 12.5, "lamp_amber")
    for x0 in range(-15, 16, 3):
        m.box(x0, -3, 13, x0 + 1, 3, 14, "steel")
        if x0 % 2:
            m.box(x0 - 0.5, -2, 14, x0 + 1.5, 1.5, 15.5, "fabric_rust")
    for x0 in (-37, 20):
        _shelf(m, x0, x0 + 17, 18)
        _crockery(m, x0, x0 + 17, 19)
        m.box(x0 + 2, -2, 10, x0 + 14, 2, 11, "wood_warm")
        for k in range(4):
            m.box(x0 + 3 + k * 3, -1.5, 11, x0 + 4.5 + k * 3, 1.5, 12.5, ("war_red", "lamp_green", "ochre", "red")[k])
    L.finish(m, beacon=False)
    return m


def build_kitchen_cafe():
    m, L = _kitchen()
    # the coffee machine: steel, a livery panel, two spouts and cups on top
    m.box(-12, -3, 10, 12, 2, 20, "steel")
    m.box(-11, -3.5, 16, 11, -3, 19, "orange")
    _face(m, -10, 10, 11, 15, "dark", j=2)
    for cx in (-6, 0, 6):
        m.box(cx - 1, -4, 14, cx + 1, -3, 16, "steel2")
        m.box(cx - 1, -4, 10, cx + 1, -2.5, 12, "ivory")
    _crockery(m, -12, 12, 20)
    for i, x0 in enumerate((-37, 15)):
        for z in (15, 21):
            _shelf(m, x0, x0 + 22, z)
        for k in range(5):
            m.box(x0 + 2 + k * 4, 0.5, 16, x0 + 5 + k * 4, 2.5, 18, "ochre" if k % 2 else "fabric_rust")   # loaves
        _bottles(m, x0, x0 + 22, 22, 3 + i)
        for k in range(4):
            m.box(x0 + 3 + k * 4.5, -2, 10, x0 + 6 + k * 4.5, 1, 12, "ochre")                              # buns
    L.add(m, 0.5, -3.5, 21, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_kitchen_bar():
    m, L = _kitchen()
    for i, z in enumerate((13, 19)):
        _shelf(m, -36, 36, z)
        _face(m, -36, 36, z, z, "lamp_amber", j=5)
        _bottles(m, -36, -12, z + 1, 20 + i)
        _bottles(m, 12, 36, z + 1, 30 + i)
    # the taps in the middle, over a keg
    m.box(-9, -3, 10, 9, 2, 11, "gunmetal")
    m.box(-8, -1, 17, 8, 1, 19, "gold")
    for cx in (-6, -2, 2, 6):
        m.box(cx - 0.5, -2, 14, cx + 0.5, -1, 18, "gold")
        m.box(cx - 0.5, -2, 19, cx + 0.5, -1, 22, "red_dark")
        m.box(cx - 1, -2.5, 11, cx + 1, -0.5, 13, "ochre")
        K.vox(m, cx, -1.5, 13, "ivory")
    for cx in (-24, 0, 24):
        L.add(m, cx + 0.5, -1, 24, "lamp_amber")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_sh_barber": build_barber,
    "vx_sh_barber_chair": build_barber_chair,
    "vx_sh_barber_pole": build_barber_pole,
    "vx_sh_till": build_till,
    "vx_sh_rack_torso": build_rack_torso,
    "vx_sh_rack_legs": build_rack_legs,
    "vx_sh_rack_helmet": build_rack_helmet,
    "vx_sh_fold_table": build_fold_table,
    "vx_sh_fitting": build_fitting,
    "vx_sh_deli": build_deli,
    "vx_sh_deli_lid": build_deli_lid,
    "vx_sh_kitchen_noodles": build_kitchen_noodles,
    "vx_sh_kitchen_grill": build_kitchen_grill,
    "vx_sh_kitchen_cafe": build_kitchen_cafe,
    "vx_sh_kitchen_bar": build_kitchen_bar,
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
