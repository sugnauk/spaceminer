"""Interstellar Contractor: a market stall of its own for each great station
(vx_ls_<system key>), put up by stations/station_deck.gd where a deck has a
"stall" (local_shops.gd STALLS says which stations have one; the Swarm's are
grown: hive_halls.py).

Each is put together from a counter, a roof and what is sold there (STALLS),
so no two share all three. They keep the footprint of the old striped stall
(vx_city_stall): 32 x 20 voxels, at most 30 high, front to the south.

Run from the repo root, then import:
    python3 art/voxel/pipeline/local_stalls.py [keys...] [--fast]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import KL, V  # noqa: E402
from street import awning, bulb  # noqa: E402

TOP = 9.0                       # the counter's height
W = 14.0                        # half its width


# ================================================================= counters


def c_wood(m, rnd, a, b):
    m.block(-13, -6, 0, 13, 5, 8, a, 0.5)
    for x in np.arange(-13, 13, 2.6):
        m.box(x, -6.1, 0.5, x + 0.5, -5.5, 7.5, b)
    m.block(-W, -7, 8, W, 5.5, TOP, a, 0.5)


def c_crates(m, rnd, a, b):
    """Shipping crates pushed together, a plank over them."""
    for k, x in enumerate((-13.5, -4.5, 4.5)):
        t = (a, b, a)[k]
        m.block(x, -6, 0, x + 8.6, 5, 8, t, 0.4)
        for z in (1, 6.4):
            m.box(x + 0.4, -6.4, z, x + 8.2, -5.8, z + 0.8, "war_gun2")
        m.box(x + 3, -6.5, 3, x + 5.6, -5.9, 5, "stencil")
    m.block(-W, -7, 8, W, 5.5, TOP, "wood_warm2", 0.4)


def c_barrels(m, rnd, a, b):
    for x in (-10, -3.4, 3.4, 10):
        m.cylinder((x, -1.5, 0), 3.4, 8, "z", a)
        for z in (1.2, 6):
            m.cylinder((x, -1.5, z), 3.7, 0.8, "z", b)
    m.block(-W, -7, 8, W, 5.5, TOP, "bare_metal", 0.4)


def c_stone(m, rnd, a, b):
    """A pale counter with a metal line round it."""
    m.block(-13, -5.5, 0, 13, 5, 8, a, 1.0)
    m.box(-13.2, -5.9, 2, 13.2, -5.3, 2.8, b)
    m.box(-13.2, -5.9, 6.4, 13.2, -5.3, 7, b)
    m.block(-W, -7, 8, W, 5.5, TOP, "helix_white2", 0.6)


def c_plate(m, rnd, a, b):
    """Hull plate, bent round and riveted."""
    x = -13.0
    while x < 12.5:
        n = min(13.0, x + rnd.choice((5, 6.5, 8)))
        m.box(x, -6 + rnd.choice((0, 0.5)), 0, n, 5, 8, rnd.choice((a, b)))
        for z in (1.2, 6.8):
            m.dot(x + 1, -6.2, z, "bare_metal", 0.5)
        x = n
    m.block(-W, -7, 8, W, 5.5, TOP, "war_gun2", 0.4)


def c_cart(m, rnd, a, b):
    """A barrow on two wheels."""
    m.block(-13, -6, 4, 13, 5, 8, a, 0.6)
    m.box(-13, -6.4, 5.4, 13, -5.8, 6.2, b)
    for x in (-8, 8):
        m.cylinder((x, -7, 3.2), 3.2, 1.4, "y", "war_gun2")
        m.cylinder((x, -7.4, 3.2), 1.3, 1, "y", "brass")
    m.bar((13, 0, 6), (15.5, 0, 9), 0.6, "wood_warm")
    m.block(-W, -7, 8, W, 5.5, TOP, a, 0.4)


# ==================================================================== roofs


def _poles(m, mat="steel2", front=21.0, back=25.0):
    for x in (-W, W):
        m.bar((x, 5, 0), (x, 5, back), 0.55, mat)
        m.bar((x, -7, TOP), (x, -7, front), 0.4, mat)


def r_awning(m, rnd, a, b):
    _poles(m)
    awning(m, -15.5, 15.5, -9, 6, 21, 25.5, a, b, 5.2, 1.8)


def r_plain(m, rnd, a, b):
    """One sheet of cloth, sagging, with a coloured hem."""
    _poles(m, "wood_warm2")
    X, Y, Z = m._grid()
    top = 24.5 + (Y - 6) * 0.2 - 1.7 * np.cos(X / 15.5 * math.pi / 2)
    on = (np.abs(X) <= 15.5) & (Y >= -9) & (Y <= 6) & (Z <= top) & (Z > top - 1)
    m.fill(on, a)
    m.fill(on & ((np.abs(X) > 13.6) | (Y < -7.4)), b)


def r_tin(m, rnd, a, b):
    """Corrugated sheet at a slant, weighed down with what was to hand."""
    _poles(m, "steel2", 20.5, 23.5)
    X, Y, Z = m._grid()
    top = 23.5 + (Y - 6) * 0.2 + 0.5 * (np.floor(X) % 3 == 0)
    on = (np.abs(X) <= 15) & (Y >= -9) & (Y <= 6) & (Z <= top) & (Z > top - 1)
    m.fill(on, a)
    m.fill(on & (np.sin(X * 0.4) * np.sin(Y * 0.6 + 1) > 0.45), b)
    m.block(5, -2, 23, 9, 2, 25, "war_gun2", 0.5)
    m.block(-10, 1, 23.5, -7, 4, 25.5, "ter_conc2", 0.5)


def r_slats(m, rnd, a, b):
    """Timber slats, light falling between them."""
    _poles(m, b, 22, 22)
    for y in (-8, 5):
        m.box(-15.5, y - 0.5, 22, 15.5, y + 0.6, 23.2, b)
    for k, x in enumerate(np.arange(-15.5, 15, 2.4)):
        m.box(x, -9.5, 23.2, x + 1.2, 6.5, 24, a)


def r_dome(m, rnd, a, b):
    """Ribs and glass, half a barrel."""
    _poles(m, b, 17, 17)
    X, Y, Z = m._grid()
    d = np.hypot((Y + 1.5) / 8.0, (Z - 17) / 8.0)
    on = (d < 1.0) & (d > 0.88) & (Z > 17) & (np.abs(X) < 15.5)
    m.fill(on & (Y > 1.0), a)
    m.fill(on & (np.abs((X + 15.5) % 6.2 - 0.4) < 0.45), b)
    m.box(-15.5, -10, 16.6, 15.5, -9, 17.6, b)
    m.box(-15.5, 6, 16.6, 15.5, 7, 17.6, b)
    m.box(-15.5, -2.2, 24.4, 15.5, -0.8, 25.2, b)


def r_wing(m, rnd, a, b):
    """The wing of a lost ship on two struts."""
    for x in (-10, 10):
        m.bar((x, 4, 0), (x, 1, 22), 0.9, "war_gun2")
    X, Y, Z = m._grid()
    front = -10 + np.abs(X) * 0.28
    on = (np.abs(X) < 15.5) & (Y > front) & (Y < 6.5) & (np.abs(Z - 23 - np.abs(X) * 0.1) < 0.9)
    m.fill(on, a)
    m.fill(on & (np.abs(np.abs(X) - 9) < 1.4), b)
    m.fill(on & (np.floor(X) % 7 == 0) & (Z > 23), "war_gun2")
    for s in (-1, 1):
        m.dot(s * 15, -5, 24.8, "lamp_red" if s < 0 else "lamp_green", 0.8)


def r_brolly(m, rnd, a, b):
    """Two umbrellas, one a little lower."""
    X, Y, Z = m._grid()
    for x, z, p, q in ((-7.5, 25, a, b), (7.5, 22.5, b, a)):
        m.bar((x, 2, TOP), (x, 2, z), 0.5, "brass")
        d = np.hypot(X - x, (Y + 0.5) * 1.05)
        top = z - (d / 8.6) ** 2 * 3.4
        on = (d < 8.6) & (Z <= top) & (Z > top - 1)
        seg = np.floor((np.arctan2(Y + 0.5, X - x) + math.pi) / (math.pi / 4)).astype(int) % 2 == 0
        m.fill(on & seg, p)
        m.fill(on & ~seg, q)
        m.dot(x, -0.5, z + 0.6, "brass", 0.9)


def r_banner(m, rnd, a, b):
    """No roof: a tall frame with banners down its back."""
    for x in (-W, W):
        m.bar((x, 4.5, 0), (x, 4.5, 28), 0.8, "bark2")
        m.dot(x, 4.5, 28.4, "brass", 1.1)
    m.bar((-W, 4.5, 27), (W, 4.5, 27), 0.6, "bark2")
    X, Y, Z = m._grid()
    for k, x in enumerate((-9.2, 0, 9.2)):
        t = (a, b, a)[k]
        on = (np.abs(X - x) < 3.9) & (np.abs(Y - 4) < 0.6) & (Z < 27) & (Z > 13.5 + np.abs(X - x) * 0.7)
        m.fill(on, t)
        m.fill(on & (np.abs(np.abs(X - x) * 1.4 + np.abs(Z - 21) - 3.4) < 0.8), "fabric_oat" if t != "fabric_oat" else "red2")


# ===================================================== what is on the counter


def _crate(m, x, w, mat="wood_warm2", rise=0.28):
    for q in range(12):                                        # tipped towards you
        y = -6 + q * 0.75
        m.box(x, y, TOP, x + w, y + 0.75, TOP + 1 + q * rise, mat)
    for xx in (x, x + w - 0.4):
        for q in range(12):
            y = -6 + q * 0.75
            m.box(xx, y, TOP, xx + 0.4, y + 0.75, TOP + 2.2 + q * rise, "wood_warm")


def _heap(m, rnd, x, w, tones, r=0.85):
    _crate(m, x, w)
    for i in range(int((w - 1) / 1.3)):
        for j in range(5):
            m.dot(x + 1.1 + i * 1.3 + rnd.uniform(-0.2, 0.2), -5.2 + j * 1.6, TOP + 1.8 + j * 0.62 + rnd.uniform(-0.2, 0.3), rnd.choice(tones), r)


def g_heaps(*sets):
    """Crates of small round things, a colour each."""
    def put(m, rnd, L):
        for k, tones in enumerate(sets):
            _heap(m, rnd, -13 + k * 26.4 / len(sets), 26.4 / len(sets) - 0.6, tones)
    return put


def g_jars(*tones):
    """Rows of jars and tins, taller at the back."""
    def put(m, rnd, L):
        for row, y in enumerate((-4.5, -0.8, 3)):
            z = TOP + row * 1.6
            m.box(-13, y - 1.7, TOP, 13, y + 1.8, z, "bark2")
            for k, x in enumerate(np.arange(-11.8, 12.5, 3.35)):
                h = 2.4 + row * 0.5 + rnd.choice((0, 0.5))
                m.cylinder((x, y, z), 1.25, h, "z", tones[(k + row * 2) % len(tones)])
                m.cylinder((x, y, z + h), 0.9, 0.6, "z", "brass")
    return put


def g_fish(m, rnd, L):
    """Reef fish on crushed ice."""
    _crate(m, -13, 26, "steel2", 0.2)
    for _ in range(90):
        m.dot(rnd.uniform(-12, 12), rnd.uniform(-5.5, 2.4), TOP + 1.9 + rnd.uniform(0, 0.6), rnd.choice(("helix_white", "helix_white2", "vapour")), 0.8)
    for k in range(7):
        x = -10.6 + k * 3.5
        t = ("teal2", "helix_cyan", "orange", "blue2")[k % 4]
        m.ellipsoid((x, -2.4, TOP + 3.2), (1.3, 3, 1), t)
        m.ellipsoid((x, -2.6, TOP + 2.8), (1.0, 2.6, 0.9), "helix_white")
        m.box(x - 1.2, 0.6, TOP + 2.8, x + 1.2, 1.6, TOP + 3.6, t)


def g_grill(m, rnd, L):
    """A bed of coals with skewers over it, a pot beside it."""
    m.block(-12.5, -6, TOP, 3.5, 2, TOP + 2.2, "war_gun2", 0.4)
    for _ in range(46):
        m.dot(rnd.uniform(-11.5, 2.5), rnd.uniform(-5.2, 1.2), TOP + 2.2, rnd.choice(("fire_orange", "fire_deep", "soot")), 0.7)
    for k in range(7):
        x = -11 + k * 2.1
        m.bar((x, -6.6, TOP + 3.6), (x, 2, TOP + 3.6), 0.25, "steel2")
        for y in (-4.4, -2.6, -0.8):
            m.dot(x, y, TOP + 3.7, rnd.choice(("rust", "red2", "ochre")), 0.8)
    L.add(m, -4.5, -6.5, TOP + 3, "lamp_amber")
    m.cylinder((9, -1.5, TOP), 3.6, 4, "z", "gunmetal")
    m.cylinder((9, -1.5, TOP + 4), 3.9, 0.7, "z", "bare_metal")
    m.cylinder((9, -1.5, TOP + 4.2), 3.0, 0.8, "z", "ochre2")


def g_parts(m, rnd, L):
    """Gears, coils and bits of engine."""
    m.box(-13, -6, TOP, 13, 4.5, TOP + 0.6, "umbra_black2")
    for x, y, r, t in ((-10, -2.5, 2.8, "copper"), (-3.6, -3.6, 2.0, "brass"), (2.2, -2.2, 2.6, "bare_metal"), (9.6, -3.4, 2.3, "rusty"), (-6.4, 1.8, 2.0, "steel"), (6, 2, 2.2, "brass")):
        m.cylinder((x, y, TOP + 0.6), r, 1.4, "z", t)
        for k in range(8):
            a = k * math.pi / 4
            m.dot(x + r * math.cos(a), y + r * math.sin(a), TOP + 1.3, t, 0.7)
        m.cylinder((x, y, TOP + 1.6), r * 0.4, 0.8, "z", "war_gun2")
    for x in (-1, 11.4):
        m.cylinder((x, 2.4, TOP + 0.6), 1.2, 3.6, "z", "war_red2")
        m.cylinder((x, 2.4, TOP + 4), 0.7, 0.8, "z", "lamp_amber")


def g_cloth(*tones):
    """Bolts of cloth, stood up behind and folded in front."""
    def put(m, rnd, L):
        for k, x in enumerate(np.arange(-12, 12.5, 3)):
            m.cylinder((x, 2.6, TOP), 1.35, 6.5 + (k * 2) % 3, "z", tones[k % len(tones)])
        for k, x in enumerate((-12.6, -6, 0.6, 7.2)):
            for i in range(3):
                m.block(x, -6, TOP + i * 1.1, x + 5.6, -0.8, TOP + 1 + i * 1.1, tones[(k + i * 2 + 1) % len(tones)], 0.3)
    return put


def g_plants(m, rnd, L):
    """Pots and seedlings under a lamp."""
    for k, x in enumerate(np.arange(-11.5, 12, 4.6)):
        for y, big in ((-4, 0), (1.8, 1)):
            m.cylinder((x, y, TOP), 1.6, 1.8, "z", ("rust", "ochre2", "teal2")[(k + big) % 3])
            m.ellipsoid((x, y, TOP + 2.8 + big * 1.4), (1.9 + big * 0.4, 1.8, 1.5 + big * 1.4), ("leaf1", "leaf3", "leaf2")[(k + big) % 3])
            if (k + big) % 2:
                m.dot(x + 0.4, y - 1.2, TOP + 4 + big * 1.6, ("neon_pink", "ochre", "fire_white")[k % 3], 0.7)


def g_books(m, rnd, L):
    """Maps in rolls, books, a globe."""
    x = -13.0
    while x < 3:
        n = rnd.choice((1, 1.5, 1.5))
        m.box(x, -1.5, TOP, x + n, 2.8, TOP + rnd.uniform(3.6, 5.6), rnd.choice(("red2", "corv_navy", "teal2", "ochre2", "bark", "fabric_oat")))
        x += n
    for k in range(6):
        m.cylinder((-12 + k * 2.3, -6, TOP + 0.9 + (k % 2) * 0.4), 0.9, 4, "y", "fabric_oat")
    m.ellipsoid((8.4, -1, TOP + 4.4), (3.5, 3.5, 3.5), "blue2")
    for k in range(9):
        m.dot(8.4 + 2.6 * math.cos(k * 2.1), -3.4 + (k % 3) * 0.3, TOP + 4.4 + 2.2 * math.sin(k * 1.7), "leaf2", 0.9)
    m.cylinder((8.4, -1, TOP), 1.8, 0.9, "z", "brass")


def g_radios(m, rnd, L):
    """Old sets with lit dials."""
    for k, (x, w, h, t) in enumerate(((-13, 7, 5, "wood_warm2"), (-5.4, 5.4, 6.4, "olive2"), (0.6, 6.6, 4.2, "ivory2"), (7.8, 5.4, 5.6, "bark2"))):
        m.block(x, -3.4, TOP, x + w, 2.6, TOP + h, t, 0.4)
        m.box(x + 0.8, -3.9, TOP + h - 2.2, x + w - 0.8, -3.2, TOP + h - 1, ("lamp_amber", "lamp_green", "cyan", "lamp_amber")[k])
        for q in np.arange(x + 1, x + w - 0.6, 1.6):
            m.dot(q, -3.7, TOP + 1.4, "brass", 0.55)
        m.bar((x + w - 1, 1, TOP + h), (x + w + 0.4, 1, TOP + h + 5), 0.25, "steel2")


def g_ice(m, rnd, L):
    """Blocks of shelf ice with things frozen in them, lit from below."""
    for k, (x, w, h) in enumerate(((-13, 6, 4.4), (-6, 5, 6.4), (0, 6.4, 3.6), (7.4, 5.4, 5.4))):
        m.block(x, -4.6, TOP, x + w, 2.4, TOP + h, "helix_cyan", 0.8)
        m.box(x + 0.6, -5, TOP + 0.6, x + 1.2, -4.2, TOP + h - 1, "helix_white")
        m.box(x + w * 0.4, -5, TOP + h * 0.35, x + w * 0.4 + 2, -4.3, TOP + h * 0.35 + 1.6, ("orange", "leaf1", "red2", "ochre")[k])
        m.box(x, -5, TOP, x + w, -4.4, TOP + 0.5, "cyan")


def g_lanterns(m, rnd, L):
    """Little lamps on the counter, all lit."""
    for k, x in enumerate(np.arange(-11.5, 12, 3.8)):
        y = (-3.6, 0.6)[k % 2]
        t = ("lamp_amber", "neon_red2", "lamp_white", "neon_violet")[k % 4]
        m.block(x - 1.4, y - 1.4, TOP, x + 1.4, y + 1.4, TOP + 0.8, "bark2", 0.2)
        m.ellipsoid((x, y, TOP + 2.8), (1.5, 1.5, 1.9), t)
        m.box(x - 0.8, y - 0.8, TOP + 4.6, x + 0.8, y + 0.8, TOP + 5.2, "brass")


def g_relics(m, rnd, L):
    """Pale stones on cloth, one of them not quite a stone."""
    m.box(-13, -6, TOP, 13, 4, TOP + 0.5, "umbra_violet")
    for k in range(9):
        x, y = -11 + (k % 5) * 5.3 + (k // 5) * 2.4, -3.8 + (k // 5) * 4.8
        m.ellipsoid((x, y, TOP + 1.6), (rnd.uniform(1.2, 2.2), 1.4, rnd.uniform(1.2, 2.6)), ("ivory2", "rock_ice", "vapour")[k % 3])
    m.box(-1, 0.2, TOP + 0.5, 1, 2.2, TOP + 7, "ivory2")
    m.box(-0.5, -0.1, TOP + 2, 0.5, 0.4, TOP + 6, "neon_cyan")


def g_bottles(m, rnd, L):
    """Bottles in rows, no two labels agreeing."""
    for y, z in ((-4, 0), (0.6, 1.8)):
        m.box(-13, y - 1.6, TOP, 13, y + 1.7, TOP + z + 0.1, "bark2")
        for k, x in enumerate(np.arange(-12, 12.5, 2.4)):
            t = rnd.choice(("leaf1", "war_red2", "neon_amber2", "teal2", "umbra_violet"))
            m.cylinder((x, y, TOP + z), 0.95, 3, "z", t)
            m.cylinder((x, y, TOP + z + 3), 0.5, 1.6, "z", t)
            m.box(x - 0.6, y - 1.2, TOP + z + 0.8, x + 0.6, y - 0.7, TOP + z + 2, "fabric_oat")


RED, OCH, LEAF, VIO = ("war_red", "war_red", "red2"), ("ochre", "ochre", "ochre2"), ("leaf1", "leaf1", "leaf3"), ("umbra_violet", "corv_navy")
# key: counter, its two tones, roof, its two tones, what is sold, the lamps
STALLS = {
    "kepler": (c_crates, "blue2", "corv_navy2", r_awning, "corv_navy", "fabric_oat", g_books, "lamp_white"),
    "ember": (c_barrels, "rusty", "war_gun2", r_tin, "ochre2", "rusty", g_grill, "lamp_amber"),
    "glacier": (c_wood, "wood_warm2", "bark2", r_plain, "helix_white2", "blue2", g_ice, "lamp_white"),
    "aurora": (c_stone, "helix_white2", "brass", r_brolly, "teal", "fabric_oat", g_plants, "lamp_white"),
    "concord_prime": (c_stone, "helix_white2", "corv_gold", r_dome, "helix_cyan", "corv_gold", g_fish, "lamp_white"),
    "highbank": (c_wood, "atlas_green2", "corv_gold", r_slats, "wood_warm", "bark2", g_jars("ochre", "gold2", "fabric_oat", "atlas_green"), "lamp_white"),
    "free_port": (c_cart, "red2", "brass", r_plain, "umbra_violet", "gold2", g_cloth("orange", "teal2", "umbra_violet", "gold2", "war_red"), "lamp_amber"),
    "crossroads": (c_cart, "teal2", "ivory2", r_brolly, "orange", "ivory2", g_heaps(RED, OCH, LEAF, VIO), "lamp_white"),
    "clan_hold": (c_plate, "war_gun", "rusty", r_banner, "war_red2", "olive2", g_cloth("war_red2", "olive2", "bark", "fabric_oat2"), "lamp_amber"),
    "anvil": (c_plate, "gunmetal", "copper", r_tin, "rusty", "copper", g_parts, "lamp_amber"),
    "cinder": (c_barrels, "war_gun", "copper", r_plain, "fabric_rust", "soot", g_lanterns, "lamp_amber"),
    "ironwake": (c_plate, "rusty", "olive2", r_wing, "olive", "ochre2", g_heaps(("copper", "brass"), ("steel", "bare_metal"), ("ochre2", "rusty")), "lamp_amber"),
    "foundry": (c_crates, "war_gun", "ochre2", r_wing, "war_gun", "war_red2", g_grill, "lamp_white"),
    "haven": (c_wood, "wood_warm2", "bark2", r_tin, "teal2", "blue2", g_heaps(LEAF, ("orange", "orange2"), RED), "lamp_white"),
    "narrows": (c_crates, "ochre2", "gunmetal", r_awning, "ochre", "opt_iron2", g_jars("war_red", "teal2", "fabric_oat"), "lamp_amber"),
    "abandoned_works": (c_crates, "opt_iron", "opt_iron2", r_tin, "opt_iron", "ochre2", g_parts, "lamp_white"),
    "eidolon": (c_wood, "umbra_violet", "corv_navy2", r_slats, "umbra_black", "umbra_violet", g_lanterns, "lamp_blue"),
    "pale_reach": (c_stone, "ivory2", "umbra_violet", r_plain, "ivory2", "umbra_violet", g_relics, "lamp_white"),
    "farwatch": (c_wood, "olive2", "bark2", r_slats, "olive", "war_gun2", g_radios, "lamp_amber"),
    "outlaw_port": (c_barrels, "umbra_black", "rusty", r_awning, "umbra_black", "war_red2", g_bottles, "lamp_red"),
}


def build(key):
    counter, a, b, roof, p, q, goods, lamp = STALLS[key]
    rnd = random.Random(sum(ord(c) * (i + 3) for i, c in enumerate(key)))
    m = V.Model(34, 22, 31)
    L = KL.Lights()
    counter(m, rnd, a, b)
    roof(m, rnd, p, q)
    goods(m, rnd, L)
    m.box(-13, -7.4, 8.2, 13, -7, 8.7, lamp)                    # a strip under the counter's lip
    hung = {r_dome: 16.2, r_banner: 0, r_wing: 21.4, r_brolly: 0}.get(roof, 18.8)
    if hung:
        for x in (-10, 0, 10):
            bulb(m, L, x, -7.5, hung - 1.4, lamp, True)
    else:
        L.add(m, 0, -7.6, 8.4, lamp)
    L.finish(m, beacon=False)
    m.extra["true_shade"] = True
    return m


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    fast = "--fast" in sys.argv
    for key in STALLS:
        if args and key not in args:
            continue
        man = build(key).export("vx_ls_" + key, blend=not fast, preview=not fast)
        print(key, "sheet", man["w"] * (man["depth"] + 1))


if __name__ == "__main__":
    main()
