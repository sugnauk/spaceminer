"""Galaxy at Large: SHOPS kit: the fittings of the barber, the clothes shop
and the food counters (stations/showroom.gd build_floor()), laid out like
real shops: a chair before every mirror, racks of clothes you walk between,
and one long glass counter with the kitchen working behind it.

Run from the repo root:
    python3 art/voxel/pipeline/shops.py [names...] [--fast]

Same fine voxels, axes, livery materials and glass trick as showroom.py.

vx_sh_barber         barber station on the back wall, 22 wide: a big mirror
                     in a ring of bulbs over a shelf of bottles and drawers.
vx_sh_barber_chair   the chair, facing the camera; its seat is SEAT_Z up.
vx_sh_barber_pole    striped pole on a foot, for the shopfront (_f1.._f3: the
                     stripes a quarter of the way on, art/lively.gd turns it).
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
                     pots, lanterns), grill (a fire and skewers; _f1 and
                     _f2 are its flames), cafe
                     (coffee machine, buns), bar (bottles and taps).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import K, KL, V  # noqa: E402
from showroom import CLOTH, bottle, dark, fold, garment, glint, pack, plate  # noqa: E402
from street import text  # noqa: E402

SEAT_Z = 7
DELI_BED = 7
DELI_BAYS = (-26.0, -11.0, 4.0, 19.0)
DENIM = ("corv_navy", "fabric_oat", "olive", "gunmetal2", "steel2", "fabric_rust")
TAU = math.tau


# ---------------------------------------------------------------- barber


def build_barber():
    """A mirror in a ring of bulbs, a shelf of tonics, combs and clippers, a
    basin and drawers under it."""
    m = V.Model(22, 9, 31)
    L = KL.Lights()
    m.box(-11, 2, 0, 11, 4, 30, "gunmetal2")
    for z in np.arange(10, 27, 2):                                    # glazed tiles
        for i, x in enumerate(np.arange(-11, 11, 2)):
            m.box(x + 0.25, 1.7, z, x + 2, 2.2, z + 1.5, "gunmetal" if (i + int(z / 2)) % 5 else "teal2")
    m.block(-8, 0.8, 11, 8, 2, 26, "steel", 0.4)
    m.box(-7.5, 0.5, 11.5, 7.5, 1, 25.5, "bare_metal")
    m.box(-6.5, 0.4, 12.5, 6.5, 1, 24.5, "glass")
    for i in range(12):                                               # the glint across it
        for w, c in ((0, "engine_dim"), (0.5, "helix_white"), (1, "engine_dim"), (3, "engine_dim")):
            m.box(-4 + i * 0.5 + w, 0.3, 14 + i * 0.75, -3.5 + i * 0.5 + w, 0.8, 15 + i * 0.75, c)
    for bz in np.arange(12, 26, 2.6):
        for bx in (-7.2, 7.2):
            m.dot(bx, 0.3, bz + 0.3, "lamp_white", 0.55)
    for bx in np.arange(-4.8, 5, 2.4):
        m.dot(bx, 0.3, 25.2, "lamp_white", 0.55)
    m.box(-10, 0, 0, 10, 2, 1.5, "dark")
    m.box(-10, -1.5, 1.5, 10, 2, 9, "white2")
    for x0 in (-9.7, -3.1, 3.5):
        for z0, z1 in ((2, 5), (5.4, 8.4)):
            m.sink(x0, x0 + 6.2, z0, z1, -1.5, 0.5, "white")
            m.box(x0 + 2.3, -1.8, z1 - 1, x0 + 3.9, -1.2, z1 - 0.5, "steel2")
    m.block(-10.5, -2.5, 9, 10.5, 2, 10, "orange", 0.6)
    m.box(-10.5, -2.7, 9, 10.5, -2.3, 9.5, "orange2")
    m.block(-3, -2, 9.5, 3, 0.8, 10.2, "ivory", 1.0)                    # basin and tap
    m.box(-2.2, -1.4, 9.5, 2.2, 0.2, 10.2, "engine_halo")
    m.bar((0, 0.6, 10), (0, 0.6, 12), 0.35, "bare_metal")
    m.bar((0, 0.6, 12), (0, -0.6, 11.8), 0.35, "bare_metal")
    for (bx, h, c) in ((-9.4, 3.6, "teal"), (-7.9, 2.6, "war_red"), (-6.5, 4, "ochre"), (4.4, 2.6, "ivory"), (5.7, 3.8, "atlas_green")):
        bottle(m, bx, -0.6, 10, h, 0.65, c, "brass")
    m.cylinder((7.6, -0.8, 10), 0.8, 2.2, "z", "engine_halo")           # combs in blue water
    for k in range(3):
        m.bar((7.2 + k * 0.4, -0.8, 11), (7 + k * 0.6, -0.8, 13.6), 0.28, "dark")
    m.box(-5.2, -2, 10, -3.4, -0.4, 11, "ivory")
    m.box(-5.2, -2, 10.4, -3.4, -1.6, 10.7, "teal")
    m.block(8.8, -1.6, 10, 10, -0.4, 10.8, "dark", 0.3)
    m.block(-11, -0.4, 27, 11, 3, 30.5, "orange", 0.4)
    m.box(-10.5, -0.8, 27.8, 10.5, -0.2, 28.3, "lamp_white")
    m.box(-11, -0.8, 29.5, 11, -0.2, 30, "orange2")
    m.soft = False
    L.add(m, 0.5, -0.5, 27, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_barber_chair():
    """A padded chair on a chromed column: piped cushions, arm pads, a
    pump lever, a slotted footrest."""
    m = V.Model(16, 19, 20)
    X, Y, Z = m._grid()
    m.cylinder((0, 0, 0), 5, 0.6, "z", "steel2")
    m.cylinder((0, 0, 0.6), 4.4, 0.6, "z", "bare_metal", r2=3.4)
    m.cylinder((0, 0, 1), 1.6, 1.4, "z", "gunmetal")
    m.cylinder((0, 0, 2), 1.1, 3, "z", "bare_metal")
    m.bar((1, 1, 1.6), (4.8, 3, 2.2), 0.4, "steel2")
    m.dot(4.8, 3, 2.3, "dark", 0.6)
    m.block(-4, -4, 4.5, 4, 4.5, 5.2, "steel2", 1.0)
    m.block(-4.4, -4.6, 5, 4.4, 4, SEAT_Z, "war_red", 1.4)
    m.box(-4.4, -4.8, 5.8, 4.4, 4, 6.2, "red_dark", only_solid=True)
    for x in (-1.6, 1.4):
        m.box(x, -4, 6.5, x + 0.3, 3.6, 7, "red_dark", only_solid=True)
    # the back leans away from the seat
    lean = 4 + (Z - 6) * 0.13
    back = (np.abs(X) < 4.2 - np.clip(Z - 14.5, 0, 2) * 0.5) & (Z > 6) & (Z < 16) & (Y > lean) & (Y < lean + 2)
    m.fill(back, "war_red")
    m.fill(back & (Y > lean + 1.4), "gunmetal")
    for x in (-2, 0, 2):
        m.fill(back & (np.abs(X - x) < 0.3) & (Y < lean + 0.6), "red_dark")
    for z in (9, 12):
        for x in (-3, -1, 1, 3):
            m.box(x - 0.25, 4 + (z - 6) * 0.13 - 0.3, z, x + 0.25, 4 + (z - 6) * 0.13 + 0.5, z + 0.5, "brass", only_solid=True)
    for x in (-1, 1):
        m.bar((x, 6, 15), (x, 6.2, 17), 0.35, "bare_metal")
    m.block(-2.6, 5, 16.6, 2.6, 7, 19.4, "war_red", 0.8)
    m.box(-2.6, 4.9, 17.8, 2.6, 7, 18.1, "red_dark", only_solid=True)
    for s in (-1, 1):
        x = s * 5.3
        m.bar((x, -2.6, 5.4), (x, -2.6, 9.2), 0.45, "bare_metal")
        m.bar((x, 3.4, 5.4), (x, 3.4, 9.2), 0.45, "bare_metal")
        m.bar((s * 4, 0, 5.2), (x, -2.6, 5.4), 0.4, "steel2")
        m.block(x - 1, -3.6, 9, x + 1, 4, 10, "dark", 0.7)
        m.box(x - 1, -3.8, 9.3, x + 1, -3.3, 9.7, "brass")
    m.bar((-2, -4, 5), (-2, -6.6, 2.6), 0.4, "bare_metal")
    m.bar((2, -4, 5), (2, -6.6, 2.6), 0.4, "bare_metal")
    m.block(-3, -8, 2, 3, -5.8, 2.8, "steel", 0.5)
    for x in np.arange(-2.4, 2.4, 1):
        m.box(x, -7.6, 2.5, x + 0.5, -6.2, 3, "dark")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def build_barber_pole(f=0):
    """A glass drum of slanting stripes between brass caps, a lamp on top.
    f: how far it has turned, in quarters of a stripe set."""
    m = V.Model(9, 9, 26)
    L = KL.Lights()
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.cylinder((0, 0, 0), 3.8, 0.8, "z", "dark")
    m.cylinder((0, 0, 0.8), 3.4, 1.2, "z", "gunmetal", r2=1.6)
    m.cylinder((0, 0, 2), 0.9, 5, "z", "steel2")
    m.cylinder((0, 0, 4), 1.3, 0.8, "z", "corv_gold2")
    m.cylinder((0, 0, 6.6), 2.0, 1, "z", "corv_gold2", r2=3.0)
    m.cylinder((0, 0, 7.6), 3.1, 1.2, "z", "corv_gold")
    body = (r < 2.5) & (Z >= 8.8) & (Z < 21)
    m.fill(body, "helix_white")
    band = np.mod(np.arctan2(Y, X) / TAU * 2 + Z * 0.16 - f / 4.0, 1)
    m.fill(body & (band < 0.3), "war_red")
    m.fill(body & (band > 0.5) & (band < 0.76), "corv_navy")
    for z in (8.8, 20.6):
        m.fill((r < 2.8) & (Z > z) & (Z < z + 0.6), "steel2")
    m.cylinder((0, 0, 21), 3.1, 1.2, "z", "corv_gold")
    m.cylinder((0, 0, 22.2), 2.8, 0.8, "z", "corv_gold2", r2=1.6)
    m.ellipsoid((0, 0, 24), (1.7, 1.7, 1.6), "lamp_white")
    m.soft = False
    L.add(m, 0.5, -0.5, 24, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_till():
    """A panelled sales desk: a till with keys and a drawer, a card reader,
    a wrapped parcel, a bell."""
    m = V.Model(20, 13, 15)
    L = KL.Lights()
    m.box(-8.5, -3.5, 0, 8.5, 4, 1, "dark")
    m.box(-9, -4, 1, 9, 4, 8, "wood_warm")
    for px in np.arange(-8.6, 8.5, 1.5):
        m.box(px + 1.1, -4.01, 1, px + 1.5, -3.5, 6, "wood_warm2", only_solid=True)
    m.box(-9.3, -4.4, 6, 9.3, -3.8, 7, "orange")
    m.box(-9.3, -4.4, 7, 9.3, -3.8, 7.5, "orange2")
    m.block(-10, -5, 8, 10, 5, 9, "ivory", 0.8)
    m.box(-10, -5.01, 8, 10, -4.6, 8.4, "ivory2", only_solid=True)
    m.block(1, -1.5, 9, 7, 3, 10.4, "gunmetal", 0.5)
    m.box(1.4, -1.8, 9.2, 6.6, -1.3, 10, "steel2")
    m.box(3.5, -2, 9.5, 4.5, -1.6, 9.8, "dark")
    for k in range(8):
        m.box(1.8 + (k % 4) * 1.1, -0.8 + (k // 4) * 1.0, 10.4, 2.5 + (k % 4) * 1.1, -0.2 + (k // 4) * 1.0, 10.9, "ivory" if k % 3 else "war_red")
    m.block(1.6, 1.4, 10.4, 6.4, 2.4, 14, "gunmetal2", 0.4)
    m.box(2, 1.1, 11, 6, 1.6, 13.5, "cyan_dim")
    text(m, 2.4, 5.6, 12.4, 0.9, "helix_glow", 3, 0.5)
    text(m, 2.4, 5, 11.5, 0.9, "helix_glow", 4, 0.5)
    m.block(8, -3, 9, 9.4, -1, 9.8, "dark", 0.3)
    m.box(8.3, -2.6, 9.6, 9.1, -1.8, 10, "lamp_green_dim")
    m.box(-7.5, -3, 9, -3.6, 0.5, 10.8, "orange2")
    m.box(-5.8, -3.1, 9, -5.3, 0.6, 11, "ivory")
    m.box(-7.6, -1.5, 9, -3.5, -1, 11, "ivory")
    m.dot(-5.9, -1.2, 11.2, "ivory", 0.6)
    m.dot(-5.1, -1.2, 11.2, "ivory", 0.6)
    m.cylinder((-1.4, -2.6, 9), 0.9, 0.7, "z", "corv_gold", r2=0.5)
    m.dot(-1.4, -2.6, 9.9, "corv_gold2", 0.35)
    m.soft = False
    L.add(m, 4.5, 1, 12, "cyan_dim")
    L.finish(m, beacon=False)
    return m


# --------------------------------------------------------------- clothes


def _rack_frame(m, w):
    """Two chromed end frames on castors, twin rails, a slatted foot shelf
    and the livery ticket on top."""
    for px in (-w + 0.5, w - 0.5):
        m.bar((px, 0, 1), (px, 0, 17), 0.6, "bare_metal")
        m.box(px - 0.5, -5, 1, px + 0.5, 5, 1.8, "gunmetal")
        m.bar((px, -2.6, 16.6), (px, 2.6, 16.6), 0.5, "bare_metal")
        for y in (-4.4, 4.4):
            m.dot(px, y, 0.6, "dark", 0.75)
    for y in (-2.6, 2.6):
        m.bar((-w + 0.5, y, 16.6), (w - 0.5, y, 16.6), 0.42, "bare_metal")
    for y in np.arange(-3.6, 3.6, 1.5):
        m.box(-w + 1, y, 1.2, w - 1, y + 1, 1.8, "gunmetal2")
    m.bar((0, 0, 16), (0, 0, 18), 0.4, "steel2")
    m.bar((0, -2.6, 16.6), (0, 2.6, 16.6), 0.4, "steel2")
    m.block(-4, -0.8, 17.5, 4, 0.8, 21, "orange", 0.5)
    m.box(-3.5, -1.1, 18, 3.5, -0.7, 20.5, "umbra_black")
    text(m, -2.8, 2.8, 18.8, -1.3, "lamp_amber", 6, 1.0)


def build_rack_torso():
    """Two rails of jackets back to back, sleeves hanging, trims and tags."""
    m = V.Model(32, 13, 22)
    _rack_frame(m, 15)
    rnd = random.Random(4)
    for y in (3, -3):
        x, last = -13.4, ""
        while x < 12:
            c = rnd.choice([q for q in CLOTH if q != last])
            last = c
            w = rnd.choice((1.5, 2, 2, 2.5))
            garment(m, x, w, y, 1.8, 15.4, rnd.uniform(8.5, 12), c, rnd.choice((None, None, "ivory", "brass", "war_red2")), 16.6)
            if rnd.random() < 0.3:
                m.box(x, y - 2.6, 12.5, x + 0.5, y - 2.2, 13.8, "stencil")
            x += w + 0.4
    m.soft = False
    return m


def build_rack_legs():
    """Trousers folded over hangers: waistband, crease, turn-ups, belts."""
    m = V.Model(32, 13, 22)
    _rack_frame(m, 15)
    rnd = random.Random(9)
    for y in (3, -3):
        x, i = -13.4, rnd.randrange(6)
        while x < 11.6:
            c = DENIM[i % len(DENIM)]
            low = 4 + rnd.random() * 1.5
            m.box(x, y - 1.1, 13.4, x + 3, y + 1.1, 15, c)
            m.box(x, y - 1.4, 14.2, x + 3, y - 0.9, 14.7, "bark" if i % 2 else dark(c))
            m.box(x + 1.2, y - 1.5, 14.1, x + 1.8, y - 1.1, 14.8, "brass")
            for s in (0, 1.6):
                m.box(x + s, y - 1, low, x + s + 1.4, y + 1, 13.4, c)
                m.box(x + s + 0.5, y - 1.2, low + 0.8, x + s + 0.9, y - 0.8, 13, dark(c))
                m.box(x + s, y - 1.2, low, x + s + 1.4, y + 1.1, low + 0.8, dark(c))
            for q in (0.3, 2.2):
                m.box(x + q, y - 0.4, 15, x + q + 0.5, y + 0.4, 15.6, "bare_metal")
            m.box(x + 0.2, y - 0.2, 15.4, x + 2.8, y + 0.2, 15.8, "bare_metal")
            m.bar((x + 1.5, y, 15.6), (x + 1.5, y, 16.8), 0.3, "bare_metal")
            x += 3.6
            i += 1
    m.soft = False
    return m


def _hat(m, cx, cy, z0, kind, mat):
    X, Y, Z = m._grid()
    r = np.hypot(X - cx, Y - cy)
    if kind == "brim":
        curl = z0 + 0.6 + np.where(np.abs(X - cx) > 1.8, (np.abs(X - cx) - 1.8) * 0.6, 0)
        m.fill((r < 3.2) & (Z > curl - 0.5) & (Z < curl + 0.3), mat)
        m.fill((r < 1.9 - np.clip(Z - z0 - 2, 0, 2) * 0.35) & (Z >= z0 + 0.5) & (Z < z0 + 3.4), mat)
        m.fill((r < 2.1) & (r > 1.5) & (Z >= z0 + 1) & (Z < z0 + 1.7), dark(mat))
        m.box(cx - 0.25, cy - 1.2, z0 + 2.9, cx + 0.25, cy + 1.2, z0 + 3.6, 0)
    elif kind == "cap":
        dome = (r / 2.2) ** 2 + ((Z - z0) / 2.5) ** 2 < 1
        m.fill(dome & (Z >= z0), mat)
        m.fill(dome & (Z >= z0) & (np.abs(X - cx) < 0.25), dark(mat))
        m.fill((np.hypot(X - cx, (Y - cy + 2.2) * 0.9) < 1.9) & (Y < cy - 1) & (Z >= z0) & (Z < z0 + 0.6), dark(mat))
        m.box(cx - 0.7, cy - 2.3, z0 + 0.8, cx + 0.7, cy - 1.6, z0 + 1.7, "stencil", only_solid=True)
        m.dot(cx, cy, z0 + 2.6, dark(mat), 0.4)
    else:
        dome = (r / 2.2) ** 2 + ((Z - z0 - 0.4) / 2.9) ** 2 < 1
        a = np.mod(np.arctan2(Y - cy, X - cx) / TAU * 14, 1)
        m.fill(dome & (Z >= z0), mat)
        m.fill(dome & (Z >= z0) & (a < 0.35), dark(mat))
        m.fill((r < 2.5) & (Z >= z0) & (Z < z0 + 1.1), "ivory")
        m.fill((r < 2.5) & (Z >= z0) & (Z < z0 + 1.1) & (a < 0.35), "ivory2")
        m.dot(cx, cy, z0 + 3.6, "ivory", 0.8)


def build_rack_helmet():
    """Three timber steps of caps, beanies and wide brims on turned stands."""
    m = V.Model(28, 17, 22)
    kinds = ("cap", "beanie", "brim")
    k = 0
    for row, (y0, h) in enumerate(((-7, 4), (-2, 9), (3, 14))):
        c = "wood_warm" if row % 2 == 0 else "wood_warm2"
        m.box(-13, y0, 0, 13, y0 + 5, h, c)
        for x in np.arange(-13, 13, 2.6):
            m.box(x, y0 - 0.01, max(0.5, h - 4.5), x + 0.4, y0 + 0.5, h - 1, dark("wood_warm"), only_solid=True)
        m.box(-13.3, y0 - 0.4, h - 1, 13.3, y0 + 0.2, h, "orange")
        m.box(-13.3, y0 - 0.4, h - 1, 13.3, y0 + 0.2, h - 0.6, "orange2")
        for i, cx in enumerate((-9, -3, 3, 9)):
            m.cylinder((cx, y0 + 2.6, h), 1.3, 0.5, "z", "dark")
            _hat(m, cx, y0 + 2.6, h + 0.5, kinds[(i + row) % 3], CLOTH[(k * 3 + row) % len(CLOTH)])
            m.box(cx - 1, y0 - 0.6, h - 0.9, cx + 1, y0 - 0.2, h - 0.3, "stencil")
            k += 1
    m.soft = False
    return m


def build_fold_table():
    """A plank table of folded shirts in stacks, more on the shelf below, a
    price card among them."""
    m = V.Model(28, 17, 15)
    for y in np.arange(-7, 7, 2.8):
        m.box(-13, y, 7, 13, y + 2.6, 8, "wood_warm")
        m.box(-13, y + 2.4, 7.5, 13, y + 2.8, 8, "wood_warm2")
    m.box(-12.5, -6.5, 6, 12.5, 6.5, 7, "wood_warm2")
    m.box(-13, -7.3, 7.2, 13, -6.9, 7.7, "orange")
    for px in (-12, 11):
        for py in (-6, 5):
            m.box(px, py, 0, px + 1.2, py + 1.2, 7, "wood_warm2")
            m.box(px - 0.2, py - 0.2, 0, px + 1.4, py + 1.4, 0.8, "brass")
    for y in np.arange(-5, 5, 1.7):
        m.box(-11, y, 3, 11, y + 1.3, 3.7, "wood_warm2")
    rnd = random.Random(2)
    for cx in (-9, -3, 3, 9):
        for cy in (-3.4, 3.2):
            fold(m, cx - 2.2, cy - 2.4, 8, cx + 2.2, cy + 2.2, [rnd.choice(CLOTH) for _ in range(4)], rnd.choice((2, 3, 4)))
        fold(m, cx - 2.2, -4.5, 3.7, cx + 2.2, 2, [rnd.choice(CLOTH) for _ in range(3)], 2)
    m.box(-1.4, -6.4, 8, 1.4, -5.9, 10, "umbra_black")
    text(m, -1, 1.1, 8.8, -6.6, "stencil", 8, 0.5)
    m.soft = False
    return m


def build_fitting():
    """Two fitting rooms under a livery fascia: one curtain drawn in folds
    with boots showing under it, one tied back on a mirror and a stool."""
    m = V.Model(36, 14, 31)
    L = KL.Lights()
    X, Y, Z = m._grid()
    m.box(-18, 5, 0, 18, 7, 30, "gunmetal2")
    for x in np.arange(-15.5, 16, 1.75):
        m.box(x, 4.6, 1, x + 1.4, 5.1, 26, "wood_warm2")
    m.box(-16, -5, 0, 16, 5, 0.8, "fabric_oat")
    m.box(-16, -5, 0.3, 16, -4.5, 0.8, "fabric_oat2")
    for px in (-18, -1, 16):
        m.box(px, -5, 0, px + 2, 7, 27, "wood_warm")
        m.box(px, -5.2, 0, px + 2, -4.7, 1.5, "brass")
        m.box(px + 0.4, -5.01, 3, px + 1.6, -4.5, 25, "wood_warm2", only_solid=True)
    m.block(-18, -6, 26, 18, 7, 30, "orange", 0.5)
    m.box(-17.5, -6.4, 27, 17.5, -5.9, 27.5, "lamp_white")
    m.box(-18, -6.4, 29, 18, -5.9, 29.5, "orange2")
    for cx, n in ((-8.5, 1), (8.5, 2)):                                  # booth numbers
        m.block(cx - 2, -6.5, 27.8, cx + 2, -6, 29.8, "umbra_black", 0.4)
        for k in range(n):
            m.box(cx - n * 0.6 + k * 1.2 + 0.2, -6.8, 28.2, cx - n * 0.6 + k * 1.2 + 0.8, -6.4, 29.4, "lamp_amber")
    for (x0, x1) in ((-16, -1), (1, 16)):
        m.bar((x0, -3.4, 25.2), (x1, -3.4, 25.2), 0.4, "brass")
    wave = -3.4 + 0.75 * np.sin(X * 2.1 + 0.25 * np.sin(Z * 0.3))
    cur = (X > -15.8) & (X < -1.2) & (Z > 2.4) & (Z < 25) & (np.abs(Y - wave) < 0.6)
    m.fill(cur, "war_red")
    m.fill(cur & (np.sin(X * 2.1 + 0.25 * np.sin(Z * 0.3)) > 0.35), "red_dark")
    m.fill(cur & (Z < 3.2), "corv_gold2")
    for q in (-10.5, -8.4):                                             # someone is in there
        m.box(q, -2.4, 0.8, q + 1.5, 0.6, 1.6, "dark")
        m.box(q, -1.2, 0.8, q + 1.5, 0.6, 3.6, "bark")
    side = 13.4 + 1.8 * np.sin(np.clip((Z - 8) / 17, 0, 1) * 1.6) * -1 + 0.9 * np.clip((8 - Z) / 6, 0, 1) * -1
    tied = (X > side - 0.4 + 0.5 * np.sin(Y * 3)) & (X < 15.8) & (Z > 2.4) & (Z < 25) & (np.abs(Y + 3.2) < 1.3)
    m.fill(tied, "war_red")
    m.fill(tied & (np.mod(X + 0.3 * Z, 1.5) < 0.6), "red_dark")
    m.box(12.6, -4.8, 8, 16, -1.8, 9, "corv_gold2", only_solid=True)
    m.block(3, 4.2, 3, 13, 5, 24, "brass", 0.4)
    m.box(3.7, 4, 3.8, 12.3, 4.5, 23.2, "glass")
    for i in range(14):
        for w, c in ((0, "engine_dim"), (0.5, "helix_white"), (1, "engine_dim"), (2.5, "engine_dim")):
            m.box(5 + i * 0.4 + w, 3.8, 8 + i * 0.8, 5.5 + i * 0.4 + w, 4.3, 9 + i * 0.8, c)
    m.cylinder((5.5, 0.5, 4), 2, 1, "z", "fabric_rust")                   # stool, hook with a coat
    for a in range(3):
        t = a * TAU / 3
        m.bar((5.5 + math.cos(t) * 1.4, 0.5 + math.sin(t) * 1.4, 4), (5.5 + math.cos(t) * 1.8, 0.5 + math.sin(t) * 1.8, 0.8), 0.35, "wood_warm2")
    m.soft = False
    m.extra["true_shade"] = True
    L.add(m, 8.5, 0.5, 25, "lamp_white")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------------------------ food

DELI = (76, 17, 17)


def build_deli():
    """The counter: a panelled livery body with a tray rail, a lit bed the
    length of it, a card before each dish, and the till at the east end."""
    m = V.Model(*DELI)
    m.soft = False
    L = KL.Lights()
    m.box(-35.5, -5, 0, 36, 6, 1, "dark")
    m.box(-36, -6, 1, 36, 6, DELI_BED, "white2")
    for px in np.arange(-36, 35, 6):
        m.sink(px + 0.4, px + 5.6, 1.5, 4.2, -6, 0.5, "white")
        m.box(px + 0.4, -6.01, 1.5, px + 5.6, -5.5, 1.9, "steel", only_solid=True)
    m.box(-36, -6.4, 4.4, 36, -5.9, 5.2, "orange")
    m.box(-36, -6.4, 5.2, 36, -5.9, 5.6, "orange2")
    for y in (-8, -7):                                               # the tray rail: two bars
        m.bar((-36, y, 5.6), (28, y, 5.6), 0.36, "bare_metal")
    for px in range(-34, 28, 10):
        m.box(px, -8.2, 4.8, px + 0.6, -6, 5.4, "steel2")
    m.block(-30, -8.3, 6, -24, -6.4, 6.4, "war_red2", 0.3)                # a tray left on it
    m.box(-36, -6, 6, 28, 6, DELI_BED, "steel2")
    m.box(-35.5, -5.5, 6.4, 27.5, 4.6, DELI_BED, "bare_metal")
    for bx in DELI_BAYS:
        m.block(bx - 6.4, -4.4, 6.4, bx + 6.4, 3.6, DELI_BED, "ivory", 0.8)
        m.block(bx - 5.8, -3.8, 6.4, bx + 5.8, 3, DELI_BED, "white", 0.8)
        plate(m, bx, -7, 5.6, 6)
        text(m, bx - 2.4, bx + 2.4, 6.4, -7.2, "stencil", int(bx) + 60, 0.4)
    for bx in (-18.5, -3.5, 11.5):
        m.box(bx - 0.25, -5.4, DELI_BED, bx + 0.25, 4.6, DELI_BED + 1.2, "steel")
    for x in np.arange(-35, 27, 1.0):                                     # a cold line at the back
        m.box(x, 3.9, 6.4, x + 0.5, 4.5, DELI_BED, "engine_halo")
    m.block(28, -6, DELI_BED, 37, 6, DELI_BED + 1.5, "wood_warm", 0.6)
    m.box(28, -6.2, DELI_BED, 37, -5.8, DELI_BED + 0.6, "wood_warm2")
    z = DELI_BED + 1.5
    m.block(30, 0, z, 36, 4, z + 1.6, "gunmetal", 0.4)
    for k in range(10):
        m.box(30.7 + (k % 5) * 1.0, 0.4 + (k // 5) * 0.9, z + 1.6, 31.3 + (k % 5) * 1.0, 0.9 + (k // 5) * 0.9, z + 2, "ivory" if k % 4 else "war_red")
    m.block(30.5, 2.6, z + 1.6, 35.5, 3.6, z + 5.4, "gunmetal2", 0.4)
    m.box(31, 2.3, z + 2.2, 35, 2.8, z + 4.9, "cyan_dim")
    text(m, 31.5, 34.5, z + 3.8, 2.1, "helix_glow", 5, 0.5)
    text(m, 31.5, 34, z + 2.8, 2.1, "helix_glow", 6, 0.5)
    for k, x in enumerate((29.6, 31.4)):                                  # cups, napkins
        m.cylinder((x, -3.4, z), 0.7, 3.4 - k, "z", "ivory", r2=0.85)
        for q in np.arange(0.6, 3.2 - k, 0.8):
            m.cylinder((x, -3.4, z + q), 0.9, 0.3, "z", "ivory2")
    m.block(33.5, -4.6, z, 35.8, -2.8, z + 1.6, "steel", 0.3)
    m.box(34, -4.2, z + 1.5, 35.3, -3.2, z + 2.2, "ivory")
    m.box(-36, 5.4, DELI_BED, 28, 6, DELI_BED + 7, "glass")
    m.box(-36, 5, DELI_BED + 7, 28, 6, DELI_BED + 7.5, "bare_metal")
    for bx in DELI_BAYS:
        m.box(bx - 4, 4.4, DELI_BED + 7, bx + 4, 5, DELI_BED + 7.4, "lamp_amber")
        L.add(m, bx + 0.5, 4.6, DELI_BED + 7, "lamp_amber")
    L.add(m, 33.5, 2.5, DELI_BED + 5, "cyan_dim")
    L.finish(m, beacon=False)
    return m


def build_deli_lid():
    """The glass over the dishes: a slim rail on posts with a warm light
    line, short glints between."""
    m = V.Model(*DELI)
    m.soft = False
    zt = DELI_BED + 7
    for px in (-36, -18.75, -3.75, 11.25, 27.5):
        m.box(px, -6, DELI_BED, px + 0.5, -5.5, zt, "bare_metal")
        m.box(px - 0.25, -6, DELI_BED, px + 0.75, -5.2, DELI_BED + 0.7, "steel2")
    m.box(-36, -6, zt, 28, -5.4, zt + 0.5, "bare_metal")
    m.box(-35.5, -5.4, zt, 27.5, -5, zt + 0.4, "lamp_amber")
    m.box(-36, -6, DELI_BED, 28, -5.5, DELI_BED + 0.4, "steel2")
    for px in (-36, 27.5):
        m.box(px, -6, zt, px + 0.5, 6, zt + 0.5, "bare_metal")
    for gx, n in ((-34, 5), (-32.8, 3), (-16, 4), (0, 5), (1.2, 2), (14, 4), (24, 3)):
        for k in range(n):
            m.box(gx + k * 0.5, -6, DELI_BED + 2 + k * 0.7, gx + k * 0.5 + 0.5, -5.5, DELI_BED + 2.7 + k * 0.7, "helix_white")
    return m


def _dish(m, x, z, kind, c):
    """A drawing of a dish on the menu board."""
    y = -0.9
    if kind == 0:                                                       # a bowl, steaming
        m.box(x, y, z + 0.5, x + 5, y + 0.5, z + 2.2, "ivory")
        m.box(x + 1, y, z, x + 4, y + 0.5, z + 0.6, "ivory2")
        m.box(x + 0.4, y, z + 2.2, x + 4.6, y + 0.5, z + 2.8, c)
        for q in (1.2, 2.6, 4):
            m.box(x + q, y, z + 3.2, x + q + 0.4, y + 0.5, z + 4, "stencil")
    elif kind == 1:                                                     # a skewer or roll
        m.bar((x, y + 0.2, z + 0.6), (x + 5, y + 0.2, z + 3.6), 0.3, "wood_warm")
        for q in range(4):
            m.dot(x + 1 + q, y + 0.2, z + 1.2 + q * 0.6, c if q % 2 else "atlas_green", 0.75)
    else:                                                               # a tall glass
        m.box(x + 1.4, y, z, x + 3.8, y + 0.5, z + 3.4, c)
        m.box(x + 1.4, y, z + 2.8, x + 3.8, y + 0.5, z + 3.6, "ivory")
        m.bar((x + 3, y + 0.2, z + 2.6), (x + 3.8, y + 0.2, z + 4.4), 0.25, "war_red")


def _kitchen(kinds=(0, 1)):
    """The shell every kitchen shares: a tiled wall, a steel worktop with
    doors and drawers, and three lit menu boards."""
    m = V.Model(76, 11, 40)
    m.soft = False
    L = KL.Lights()
    m.box(-38, 3, 0, 38, 5, 39, "white2")
    for i, z in enumerate(np.arange(10.5, 27, 2)):                       # brick-laid tiles
        for x in np.arange(-38 + (i % 2) * 1.5, 38, 3):
            m.box(x + 0.25, 2.6, z + 0.25, x + 3, 3.1, z + 2, "ivory" if (int(x * 2) + i * 7) % 11 else "ivory2")
    m.box(-38, -2.5, 0, 38, 3, 1, "dark")
    m.box(-38, -3, 1, 38, 3, 9, "steel2")
    for k, x0 in enumerate(np.arange(-37.6, 37, 7.6)):
        if k % 3 == 1:
            for z0 in (1.5, 4, 6.4):
                m.sink(x0, x0 + 7, z0, z0 + 2.1, -3, 0.5, "steel")
                m.box(x0 + 2, -3.4, z0 + 1.2, x0 + 5, -2.9, z0 + 1.6, "bare_metal")
        else:
            m.sink(x0, x0 + 7, 1.5, 8.5, -3, 0.5, "steel")
            m.box(x0 + 5.8, -3.4, 4.5, x0 + 6.3, -2.9, 7, "bare_metal")
            m.box(x0 + 1, -2.6, 2.4, x0 + 5, -2.1, 2.8, "steel2")
    m.block(-38, -4, 9, 38, 3, 10, "bare_metal", 0.4)
    m.box(-38, -4.01, 9, 38, -3.6, 9.4, "steel2", only_solid=True)
    m.block(-38, -0.2, 27, 38, 5, 39, "orange", 0.5)
    m.box(-38, -0.6, 27, 38, 0, 27.5, "orange2")
    m.box(-38, -0.6, 38.4, 38, 0, 39, "orange2")
    pics = ("war_red", "ochre", "leaf2", "fabric_rust", "teal", "opt_yellow")
    for b, x0 in enumerate((-36.5, -11.5, 13.5)):
        m.box(x0, -0.6, 28.2, x0 + 23, 0, 38, "umbra_black")
        for (a0, z0, a1, z1) in ((x0, 28.2, x0 + 23, 28.7), (x0, 37.5, x0 + 23, 38), (x0, 28.2, x0 + 0.5, 38), (x0 + 22.5, 28.2, x0 + 23, 38)):
            m.box(a0, -1, z0, a1, -0.4, z1, "steel2")
        for k in range(2):
            px = x0 + 1.6 + k * 10.6
            _dish(m, px, 32.6, kinds[(b + k) % len(kinds)], pics[(b * 2 + k) % 6])
            text(m, px + 5.8, px + 9.6, 35.4, -0.9, "lamp_amber", b * 9 + k, 0.8)
            for r in range(3):
                text(m, px + 5.8, px + 9.4, 34 - r * 1.1, -0.9, "stencil", b * 9 + k + r * 5 + 3, 0.5)
            text(m, px, px + 7, 30.4, -0.9, "window_dim", b * 9 + k + 41, 1.0)
            text(m, px + 1, px + 6, 29.3, -0.9, "stencil", b * 9 + k + 47, 0.5)
        m.box(x0 + 2, -1.6, 38.4, x0 + 21, -0.9, 38.8, "lamp_white")
        for q in (4, 18):
            m.bar((x0 + q, 0, 38.6), (x0 + q, -1.4, 38.6), 0.3, "steel2")
        L.add(m, x0 + 11.5, -0.7, 34, "umbra_black")
        L.pts[-1] = (x0 + 11.5, -1.2, 38)
    return m, L


def _shelf(m, x0, x1, z):
    m.box(x0, 0, z, x1, 3, z + 0.6, "wood_warm")
    m.box(x0, -0.2, z, x1, 0.2, z + 0.6, "wood_warm2")
    for x in (x0 + 1.5, x1 - 2):
        m.bar((x, 0.6, z), (x, 2.6, z - 2), 0.35, "steel2")


def _bottles(m, x0, x1, z, seed):
    rnd = random.Random(seed)
    cols = ("atlas_green", "ochre", "war_red", "teal", "ivory", "corv_gold", "umbra_violet", "copper")
    x = x0 + 1.2
    while x < x1 - 1:
        r = rnd.uniform(0.6, 0.95)
        bottle(m, x, 1.4, z, rnd.uniform(3, 4.9), r, rnd.choice(cols), rnd.choice(("brass", "steel", "dark")), rnd.choice(("stencil", "ivory", None)))
        x += r * 2 + 0.35


def _pot(m, cx, z0, rad, h, mat="steel", broth="ochre"):
    m.cylinder((cx, -0.5, z0), rad, h, "z", mat)
    m.cylinder((cx, -0.5, z0 + h - 0.6), rad + 0.35, 0.6, "z", "bare_metal")
    m.cylinder((cx, -0.5, z0 + h - 0.5), rad - 0.5, 0.7, "z", 0)
    m.cylinder((cx, -0.5, z0 + h - 1), rad - 0.4, 0.6, "z", broth)
    for k in range(6):
        t = k * 2.4
        m.dot(cx + math.cos(t) * rad * 0.55, -0.5 + math.sin(t) * rad * 0.5, z0 + h - 0.4, ("leaf3", "ivory", "war_red")[k % 3], 0.45)
    for s in (-1, 1):
        m.block(cx + s * (rad + 0.4) - 0.5, -1.4, z0 + h * 0.55, cx + s * (rad + 0.4) + 0.5, 0.4, z0 + h * 0.55 + 0.6, "dark", 0.2)
    m.box(cx - rad, -0.5 - rad - 0.01, z0 + 0.8, cx + rad, -0.5, z0 + 1.2, "steel2", only_solid=True)


def _crockery(m, x0, x1, z):
    x, k = x0 + 1.9, 0
    while x < x1 - 1:
        c = ("ivory", "teal", "white", "fabric_rust")[k % 4]
        if k % 3 == 2:                                                  # mugs
            for q in (-0.7, 0.8):
                m.cylinder((x + q, 1.3, z), 0.6, 1.5, "z", c)
                m.box(x + q + 0.4, 0.4, z + 0.4, x + q + 0.9, 0.9, z + 1.1, c)
        else:
            for q in range(2 + k % 3):                                    # stacked bowls or plates
                m.cylinder((x, 1.4, z + q * 0.9), 0.9, 0.5, "z", dark(c), r2=1.2)
                m.cylinder((x, 1.4, z + q * 0.9 + 0.4), 1.5, 0.5, "z", c)
        x += 3.4
        k += 1


def _hood(m, L, x0, x1):
    X, Y, Z = m._grid()
    m.fill((X > x0 + (Z - 23) * 0.5) & (X < x1 - (Z - 23) * 0.5) & (Y > -3 + (Z - 23) * 0.5) & (Y < 3) & (Z > 23) & (Z < 27), "steel2")
    m.box(x0, -3.4, 22, x1, 3, 23.2, "bare_metal")
    m.box(x0 + 0.6, -3.6, 22.4, x1 - 0.6, -3.2, 22.9, "orange")
    for x in np.arange(x0 + 1, x1 - 1.5, 2):                              # filters
        m.box(x, -2.4, 21.7, x + 1.5, 2, 22.2, "gunmetal")
    for x in (x0 + 3, x1 - 4):
        m.box(x, -3, 21.6, x + 1.5, -2.4, 22.1, "lamp_amber")
    for x in np.arange(x0 + 3, x1 - 3, 3.4):                              # ladles and pans hang from it
        m.bar((x, -2.8, 22), (x, -2.8, 19.4), 0.25, "bare_metal")
        m.dot(x, -2.8, 18.9, "steel" if int(x) % 2 else "copper", 0.8)
    L.add(m, (x0 + x1) / 2 + 0.5, -2, 21, "lamp_amber")


def _board(m, x, z, w, d=3.6):
    m.block(x, -2.2, z, x + w, -2.2 + d, z + 0.6, "wood_warm", 0.4)
    m.box(x + 0.4, -2.01, z + 0.3, x + 1, -1.4, z + 0.7, 0)


def build_kitchen_noodles():
    """Three broth pots over flames, lanterns, noodle trays, bowls."""
    m, L = _kitchen((0, 0, 2))
    _hood(m, L, -14, 14)
    for i, cx in enumerate((-9, 0, 9)):
        m.block(cx - 3.8, -3.2, 10, cx + 3.8, 2.2, 11, "gunmetal2", 0.5)
        for k in range(7):                                               # gas flames under the pot
            t = k * TAU / 7
            m.bar((cx + math.cos(t) * 2.8, -0.5 + math.sin(t) * 2.4, 11), (cx + math.cos(t) * 2.6, -0.5 + math.sin(t) * 2.2, 11.8), 0.4, "engine_rim")
        m.cylinder((cx + 2.6, -3.6, 9.4), 0.5, 0.6, "y", "dark")
        _pot(m, cx, 11.6, 3.1, 4.6, "steel" if i != 1 else "copper", ("ochre", "red2", "ochre2")[i])
        m.bar((cx - 0.6, -0.5, 16), (cx + 2.2, 0.8, 19), 0.3, "wood_warm")
    for x0 in (-37, 16):
        _shelf(m, x0, x0 + 21, 18)
        _crockery(m, x0, x0 + 21, 18.6)
        m.box(x0 + 2, -2.2, 10, x0 + 12, 2, 12, "wood_warm")               # a tray of noodle nests
        m.box(x0 + 2.5, -1.7, 11, x0 + 11.5, 1.5, 12, 0)
        for k in range(3):
            for y in (-0.8, 0.8):
                m.cylinder((x0 + 4 + k * 3, y, 11), 1.15, 0.9, "z", "ivory")
                m.cylinder((x0 + 4 + k * 3, y, 11.6), 0.5, 0.5, "z", "ochre")
        _pot(m, x0 + 16, 10, 2.2, 2.6, "red_dark", "leaf2")
        m.sag((x0 + 1, -1.6, 26), (x0 + 20, -1.6, 26), 0.8, 0.25, "dark")    # lanterns
        for q in (3, 10.5, 18):
            m.ellipsoid((x0 + q, -1.6, 23.4), (1.3, 1.3, 1.5), "ember")
            for z in (21.9, 24.7):
                m.cylinder((x0 + q, -1.6, z), 0.7, 0.4, "z", "corv_gold2")
            m.bar((x0 + q, -1.6, 21.8), (x0 + q, -1.6, 20.8), 0.3, "war_red")
    L.finish(m, beacon=False)
    return m


def build_kitchen_grill(f=0):
    """A long charcoal grill with skewers and steaks over live flames.
    f picks one of three frames of the fire."""
    m, L = _kitchen((1, 2))
    _hood(m, L, -18, 18)
    X, Y, Z = m._grid()
    m.block(-17, -3.4, 10, 17, 2.8, 12.4, "gunmetal2", 0.5)
    m.box(-16.2, -2.7, 11, 16.2, 2.2, 12.6, 0)
    rnd = random.Random(12)
    for _ in range(130):                                                  # the coals
        x, y = rnd.uniform(-16, 16), rnd.uniform(-2.5, 2)
        m.dot(x, y, 11.1, rnd.choice(("ember", "dark", "dark", "furnace", "rust2")), rnd.uniform(0.5, 0.8))
    for k in range(17):                                                   # tongues of flame
        x = -15.4 + k * 1.92
        h = 1.1 + 1.6 * abs(math.sin(k * 1.7 + f * TAU / 3)) + 0.5 * math.sin(k * 4.1 + f * 2.2)
        y = -2 + (k * 7 % 4) * 1.1
        lean = 0.5 * math.sin(k + f * TAU / 3)
        m.bar((x, y, 11.2), (x + lean, y, 11.4 + h), 0.75, "fire_orange", r2=0.3)
        m.bar((x, y - 0.3, 11.2), (x + lean * 0.5, y - 0.3, 11.2 + h * 0.5), 0.45, "fire_yellow", r2=0.25)
    for x in np.arange(-16, 16.5, 1.5):
        m.box(x, -3, 13, x + 0.4, 2.6, 13.4, "steel2")
    for y in (-3, 2.4):
        m.box(-16.4, y, 12.8, 16.4, y + 0.5, 13.4, "steel")
    for k, x in enumerate(np.arange(-14, 14, 4)):
        if k % 2:                                                         # a steak, grill marks
            m.block(x - 1.4, -1.8, 13.4, x + 1.6, 1, 14.3, "fabric_rust", 0.9)
            for q in (-0.8, 0.2, 1.1):
                m.box(x + q, -1.8, 14, x + q + 0.3, 1, 14.5, "bark2", only_solid=True)
        else:
            for q in (-1, 0.6):
                m.bar((x + q, -4, 13.8), (x + q, 2, 13.8), 0.25, "wood_warm")
                for j in range(4):
                    m.dot(x + q, -2.2 + j * 1.1, 13.9, ("fabric_rust", "leaf2", "ochre", "war_red")[(j + k) % 4], 0.7)
    for x in np.arange(-15, 16, 5):
        m.cylinder((x, -3.8, 11), 0.55, 0.6, "y", "bare_metal")
    for x0 in (-37, 20):
        _shelf(m, x0, x0 + 17, 18)
        _crockery(m, x0, x0 + 17, 18.6)
        _board(m, x0 + 1.5, 10, 13)
        for k, c in enumerate(("war_red", "leaf2", "ochre", "red")):
            for q in range(3):
                m.ellipsoid((x0 + 4 + k * 2.9 + (q % 2) * 0.7, -1.2 + q * 0.9, 11.2), (0.8, 0.7, 0.7), c)
                m.dot(x0 + 4 + k * 2.9 + (q % 2) * 0.7, -1.2 + q * 0.9, 11.9, "leaf1", 0.35)
        m.box(x0 + 1, 2.2, 14.5, x0 + 15, 2.8, 15.2, "gunmetal")               # knives on a magnet
        for k in range(6):
            m.box(x0 + 2 + k * 2.2, 2, 12.2, x0 + 2.8 + k * 2.2, 2.5, 14.5, "bare_metal")
            m.box(x0 + 2 + k * 2.2, 1.9, 14.5, x0 + 2.8 + k * 2.2, 2.4, 16, "bark2")
    L.finish(m, beacon=False)
    return m


def build_kitchen_cafe():
    """A two-group coffee machine, grinders, loaves on shelves, buns."""
    m, L = _kitchen((2, 0))
    m.block(-12, -2.8, 11, 12, 2, 19, "steel", 0.8)
    for x in (-11, 9.6):
        m.box(x, -2.4, 10, x + 1.4, 1.6, 11, "dark")
    m.block(-12.3, -3.4, 16.2, 12.3, 2.2, 19.4, "orange", 0.8)
    m.box(-11.5, -3.8, 18.4, 11.5, -3.3, 18.9, "orange2")
    m.box(-11.5, -3, 11.4, 11.5, -2.5, 15.6, "gunmetal2")
    m.block(-11.5, -4, 10.4, 11.5, -2, 11.2, "bare_metal", 0.4)
    for x in np.arange(-11, 11, 1):
        m.box(x, -3.8, 10.9, x + 0.5, -2.4, 11.3, "dark")
    for cx in (-6, 0, 6):
        m.cylinder((cx, -3.6, 15), 1.1, 1.4, "z", "bare_metal")
        m.bar((cx, -3.9, 14.9), (cx + 1.8, -4.6, 14.5), 0.35, "bark2")
        m.box(cx - 0.6, -3.8, 14.2, cx - 0.2, -3.4, 15, "steel2")
        m.box(cx + 0.2, -3.8, 14.2, cx + 0.6, -3.4, 15, "steel2")
        m.cylinder((cx, -3.4, 11.2), 0.7, 1.2, "z", "ivory", r2=0.95)
        m.cylinder((cx, -3.4, 12), 0.6, 0.6, "z", "bark")
        m.cylinder((cx + 2.6, -3.7, 17.5), 0.8, 0.5, "y", "ivory")           # gauges
        m.box(cx + 2.5, -4.1, 17.4, cx + 2.8, -3.6, 18, "war_red")
    m.box(-9, -3.9, 17.3, -7, -3.3, 17.8, "lamp_green_dim")
    m.bar((11.6, -3.6, 15), (12.4, -4, 12), 0.3, "bare_metal")
    _crockery(m, -11, 11.6, 19.4)
    for i, x0 in enumerate((-37, 15)):
        for z in (15, 21):
            _shelf(m, x0, x0 + 22, z)
        for k in range(5):                                                 # slashed loaves
            x = x0 + 3.4 + k * 4
            c = "ochre" if k % 2 else "fabric_rust"
            m.ellipsoid((x, 1.3, 16.5), (1.8, 1.2, 1.1), c)
            for q in (-0.9, 0, 0.9):
                m.box(x + q - 0.2, 0, 16.8, x + q + 0.2, 2.4, 17.8, "ivory2", only_solid=True)
        _bottles(m, x0, x0 + 22, 21.6, 3 + i)
        _board(m, x0 + 2, 10, 18)
        for k in range(5):                                                 # glazed buns
            x = x0 + 4 + k * 3.4
            m.ellipsoid((x, -0.4, 10.9), (1.4, 1.3, 1.2), "ochre")
            m.ellipsoid((x, -0.4, 11.5), (1.1, 1.0, 0.8), "bark" if k % 2 else "ivory")
            m.dot(x, -0.4, 12.4, "war_red", 0.45)
        gx = x0 + (20.4 if i == 0 else 1.2)                                  # a grinder with beans
        m.block(gx - 1, -1.8, 10, gx + 1, 0.4, 13, "gunmetal", 0.5)
        m.cylinder((gx, -0.7, 13), 0.7, 1.8, "z", "bark", r2=1.2)
    m.soft = False
    L.add(m, 0.5, -3.5, 21, "lamp_amber")
    L.pts[-1] = (0.5, -3.5, 18)
    L.finish(m, beacon=False)
    return m


def build_kitchen_bar():
    """Lit shelves of bottles either side of a brass tap tower."""
    m, L = _kitchen((2, 2, 1))
    for (x0, x1) in ((-36, -11), (11, 36)):
        m.box(x0, 2.4, 11, x1, 3, 26, "engine_halo")                        # a glowing back
        m.box(x0, 2.2, 11, x0 + 0.6, 3, 26, "brass")
        m.box(x1 - 0.6, 2.2, 11, x1, 3, 26, "brass")
    for i, z in enumerate((12.4, 19)):
        for (x0, x1, q) in ((-36, -11, 20), (11, 36, 30)):
            _shelf(m, x0, x1, z)
            m.box(x0 + 0.5, -0.3, z + 0.1, x1 - 0.5, 0, z + 0.4, "lamp_amber")
            _bottles(m, x0, x1, z + 0.6, q + i)
    m.block(-9.5, -3.2, 10, 9.5, 2, 10.8, "gunmetal", 0.4)
    for x in np.arange(-9, 9, 1):
        m.box(x, -3, 10.5, x + 0.5, -0.8, 11, "dark")
    for x in (-6.5, 6.5):
        m.cylinder((x, 0.4, 10.8), 1.1, 6.4, "z", "corv_gold")
        m.cylinder((x, 0.4, 12), 1.4, 0.7, "z", "corv_gold2")
    m.bar((-8.2, 0.4, 17.8), (8.2, 0.4, 17.8), 1.25, "corv_gold")
    for x in (-8.4, 8.4):
        m.dot(x, 0.4, 17.8, "corv_gold2", 1.5)
    for k, cx in enumerate((-5, -1.7, 1.7, 5)):
        m.bar((cx, -0.6, 17.2), (cx, -1.8, 16.6), 0.45, "brass")
        m.bar((cx, -1.8, 16.6), (cx, -1.8, 15), 0.35, "brass")
        m.bar((cx, -0.6, 18.6), (cx, -1.2, 21.6), 0.5, ("war_red", "atlas_green", "corv_navy", "umbra_violet")[k], r2=0.8)
        m.dot(cx, -1.2, 22, "corv_gold", 0.6)
        m.cylinder((cx, -1.8, 11), 0.9, 2.6, "z", "ochre")
        m.cylinder((cx, -1.8, 13.4), 1.0, 0.8, "z", "ivory")
        m.box(cx + 0.8, -2.2, 11.6, cx + 1.4, -1.5, 13, "helix_white2")
    for x in np.arange(-8, 9, 1.8):                                         # glasses hang over the taps
        m.bar((x, 1, 26.5), (x, 1, 25), 0.25, "bare_metal")
        m.cylinder((x, 1, 23.6), 0.8, 1.5, "z", "steel", r2=0.5)
    m.box(-9, 0.4, 26, 9, 1.6, 26.6, "wood_warm2")
    m.block(-3, 1.6, 11, 3, 3, 15, "umbra_black", 0.6)
    text(m, -2.2, 2.2, 12.4, 1.3, "umbra_seam", 9, 1.2)
    for cx in (-24, 24):
        L.add(m, cx + 0.5, -0.5, 26, "lamp_amber")
    L.pts.append((0.5, -0.5, 17))
    m.box(0, -1, 17, 1, 0, 18, "lamp_amber")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_sh_barber": build_barber,
    "vx_sh_barber_chair": build_barber_chair,
    "vx_sh_barber_pole": build_barber_pole,
    "vx_sh_barber_pole_f1": lambda: build_barber_pole(1),
    "vx_sh_barber_pole_f2": lambda: build_barber_pole(2),
    "vx_sh_barber_pole_f3": lambda: build_barber_pole(3),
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
    "vx_sh_kitchen_grill_f1": lambda: build_kitchen_grill(1),
    "vx_sh_kitchen_grill_f2": lambda: build_kitchen_grill(2),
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
