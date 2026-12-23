"""Galaxy at Large FOOD: one dish for every food in the game, for the food
court counters, the shop cards and your pouch, fridge and galley. The dishes
sold in one region only are in food_regions.py.

Run from the repo root:
    python3 art/voxel/pipeline/food.py [names...] [--fast]

vx_int_food_<key>, keys as in godot/src/onfoot/personal.gd FOODS (tests check
that every food has its dish). Fine voxels (manifest "fine": 0.5) like the
guns and suits, about 18 across: a dish sits in a counter bay 12 body voxels
wide (showroom.gd "food" and "deli"). The side you see on a counter is -x,
with +y on your left.

Each dish is its crockery, the food with more than one tone to it, then a
garnish that breaks the outline. No steam: loose voxels read as crumbs.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
SIZE = 22.0          # a dish's space in the units the shapes below are drawn in
EPS = 1e-6           # a voxel whose middle is on an edge belongs to one side only
FOOD_GRID = 33       # voxels across it for a dish; boosts.py stays on 22
# Edible things use the "food" book (voxlib.py BOOKS); these stand-ins let the
# older dishes keep the plain names they were drawn with.
TASTY = {"ochre": "f_crust", "ochre2": "f_broth", "rust": "f_crust2", "rusty": "f_roast", "fabric_rust": "f_meat", "rust2": "f_sauce",
         "leaf1": "f_herb2", "leaf3": "f_herb", "opt_yellow": "f_yolk", "gold": "f_noodle", "atlas_cream": "f_cream", "atlas_cream2": "f_cream2",
         "white": "f_rice", "orange": "f_carrot", "orange2": "f_meat", "red_dark": "f_char", "ivory": "f_rice", "fabric_oat": "f_crumb"}
tasty = False


def use_grid(n, food=True):
    """Draw on a grid n voxels across from here on."""
    global SX, SY, SZ, X, Y, Z, R, TH, tasty
    SX = SY = SZ = n
    x = (np.arange(n) + 0.5) * SIZE / n
    X, Y, Z = np.meshgrid(x - SIZE / 2, x - SIZE / 2, x, indexing="ij")
    R = np.hypot(X, Y)
    TH = np.arctan2(Y, X)
    tasty = food


use_grid(22, food=False)


def at(v):
    """The index of a place given in units from the edge."""
    return int(v * SX / SIZE)


def model():
    m = V.Model(SX, SY, SZ)
    m.extra["fine"] = 0.5 * SIZE / SX
    if tasty:
        m.book = "food"
    return m


def put(m, sel, mat, only_empty=False, only_solid=False):
    if only_empty:
        sel = sel & (m.g == 0)
    if only_solid:
        sel = sel & (m.g != 0)
    if tasty:
        mat = TASTY.get(mat, mat)
    m.g[sel] = M[mat] if mat else 0


def rad(x, y):
    return np.hypot(X - x, Y - y)


def disc(m, x, y, r, z0, z1, mat, **kw):
    put(m, (rad(x, y) < r) & (Z > z0) & (Z < z1), mat, **kw)


def ball(m, x, y, z, r, mat, h=None, **kw):
    h = h or r
    put(m, ((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - z) / h) ** 2 < 1.0, mat, **kw)


def box(m, x0, y0, z0, x1, y1, z1, mat, **kw):
    put(m, (X >= x0 - EPS) & (X < x1 - EPS) & (Y >= y0 - EPS) & (Y < y1 - EPS) & (Z >= z0 - EPS) & (Z < z1 - EPS), mat, **kw)


def rod(m, a, b, r, mat, **kw):
    pa, pb = np.array(a, float), np.array(b, float)
    ab = pb - pa
    p = np.stack([X, Y, Z], -1) - pa
    t = np.clip((p @ ab) / (ab @ ab), 0, 1)
    put(m, ((p - t[..., None] * ab) ** 2).sum(-1) < r * r, mat, **kw)


def dots(m, cells, z, mat, h=1):
    for x, y in cells:
        box(m, x, y, z, x + 1, y + 1, z + h, mat)


def plate(m, r=9.5, mat="white", rim="teal"):
    """A plate with a painted rim: the food sits at z = 2."""
    disc(m, 0, 0, r - 3, 0, 1, mat)
    disc(m, 0, 0, r, 1, 2, mat)
    put(m, (R > r - 1) & (R < r) & (Z > 1) & (Z < 2), rim)


def bowl(m, mat, band, foot, r=9, h=8):
    """An open bowl with a band under the lip, filled to h - 1."""
    disc(m, 0, 0, r - 4, 0, 1, foot)
    for z in range(1, h):
        q = r * min(1.0, 0.62 + 0.38 * math.sqrt((z - 0.5) / (h - 3.0)))
        disc(m, 0, 0, q, z, z + 1, band if z == h - 2 else mat)
    disc(m, 0, 0, r - 1, h - 1, h, None)
    return h - 1


def egg(m, x, y, z, r=2.6):
    """Half a boiled egg, cut side up."""
    disc(m, x, y, r, z - 1, z + 1, "white")
    disc(m, x, y, r - 1.2, z, z + 1, "ochre")
    box(m, x - 0.6, y - 0.6, z, x + 0.6, y + 0.6, z + 1, "opt_yellow")


def f_noodles():
    """Belt noodles: a red bowl of ramen with an egg, pork, greens, a sheet
    of seaweed and chopsticks laid across."""
    m = model()
    z = bowl(m, "war_red", "atlas_cream", "corv_gold")
    disc(m, 0, 0, 7.6, z - 1, z, "ochre2")
    w = np.sin(X * 1.3 + np.sin(Y * 0.8) * 2.2) + np.sin(Y * 1.1 + X * 0.5)
    noodle = (R < 7.4) & (w > -0.4)
    put(m, noodle & (Z > z - 1) & (Z < z), "gold")
    put(m, noodle & (R < 6.2) & (w > 0.5) & (Z > z) & (Z < z + 1), "atlas_cream2")
    egg(m, -3.5, 3.5, z + 1)
    for y in (-1, -4):
        disc(m, -4, y, 2.2, z, z + 1, "fabric_rust")
        disc(m, -4, y, 1.1, z, z + 1, "atlas_cream")
    box(m, 3, -3, z - 1, 4, 4, z + 6, "leaf2")
    box(m, 4, -2, z - 1, 5, 5, z + 4, "atlas_green2")
    dots(m, ((0, 0), (1, 4), (-1, -6), (2, -5), (0, 5), (-6, 1)), z + 1, "leaf3")
    for d in (0, 2):
        rod(m, (-9.5, -7.5 + d, 8.5), (9.5, -4.5 + d, 8.5), 0.75, "red_dark")
        rod(m, (-9.5, -7.5 + d, 8.5), (-7, -7 + d, 8.5), 0.75, "corv_gold")
    return m


def f_skewers():
    """Grav-grill skewers: three on a board with a pot of red sauce."""
    m = model()
    box(m, -8, -10, 0, 8, 10, 1, "wood_warm2")
    box(m, -8, -10, 1, 8, 10, 2, "wood_warm")
    put(m, (np.floor(X) % 4 == 0) & (Z > 1) & (Z < 2), "wood_warm2", only_solid=True)
    for i, x in enumerate((-5, -0.5, 4)):
        rod(m, (x, -10.5, 3.5), (x, 8, 3.5), 0.75, "steel")
        for k, c in enumerate(("fabric_rust", "leaf3", "fabric_rust", "war_red", "fabric_rust", "opt_yellow")):
            y = -7.5 + k * 2.5 + (i % 2) * 0.5
            s = 1.7 if c == "fabric_rust" else 1.45
            put(m, (np.abs(X - x) < s) & (np.abs(Y - y) < 1.2) & (np.abs(Z - 3.6) < s), c)
            if c == "fabric_rust":
                put(m, (np.abs(X - x) < s) & (np.abs(Y - y) < 0.6) & (Z > 4), "red_dark", only_solid=True)
    disc(m, 4, 7.5, 2.8, 2, 5, "ivory")
    disc(m, 4, 7.5, 1.8, 4, 5, "war_red")
    disc(m, -5, 8.5, 1.5, 2, 3, "opt_yellow")
    return m


def saucer(m, mat, rim):
    disc(m, 0, 0, 5, 0, 1, mat)
    disc(m, 0, 0, 9, 1, 2, mat)
    put(m, (R > 8) & (R < 9) & (Z > 1) & (Z < 2), rim)


def cup(m, x, y, r, z0, z1, mat, drink, band=None, handle=None):
    for z in range(z0, z1):
        disc(m, x, y, r - (1.4 if z == z0 else 0.6 if z == z0 + 1 else 0), z, z + 1, mat)
    if band:
        put(m, (rad(x, y) < r) & (Z > z1 - 2) & (Z < z1 - 1), band)
    disc(m, x, y, r - 1, z1 - 1, z1, None)
    disc(m, x, y, r - 1, z1 - 2, z1 - 1, drink)
    if handle:
        zc = (z0 + z1) / 2.0
        d = np.hypot(Y - (y + handle * r), Z - zc)
        put(m, (np.abs(X - x) < 1.1) & (d < 3.2) & (d > 1.6), mat, only_empty=True)
        disc(m, x, y, r - 1, z1 - 1, z1, None)


def f_tea():
    """Spice tea: a teal cup with a gold rim, a slice of lemon, a cinnamon
    stick and a star of anise on the saucer."""
    m = model()
    saucer(m, "teal", "corv_gold")
    cup(m, 0, 1, 6, 2, 10, "teal", "rust", band="corv_gold", handle=-1)
    disc(m, 1, 2, 2.6, 9, 10, "opt_yellow")
    disc(m, 1, 2, 1.4, 9, 10, "atlas_cream")
    rod(m, (2, 4, 8), (4, 6, 13), 1.0, "rusty")
    for a in range(5):
        rod(m, (-7, 4, 2.5), (-7 + 1.9 * math.cos(a * 1.257), 4 + 1.9 * math.sin(a * 1.257), 2.5), 0.6, "rusty")
    return m


def f_coffee():
    """Long-haul coffee: a big white mug with a red band, a heart poured in
    the foam and a biscuit on the side."""
    m = model()
    saucer(m, "helix_white2", "war_red")
    cup(m, 0, 1, 6.4, 2, 13, "white", "rusty", handle=-1)
    put(m, (rad(0, 1) < 6.4) & (rad(0, 1) > 5.2) & (Z > 5) & (Z < 9), "war_red")
    for r, row in enumerate((".##.##.", "#######", "#######", ".#####.", "..###..", "...#...")):
        for c, ch in enumerate(row):
            if ch == "#":
                box(m, 2 - r, 4 - c, 11, 3 - r, 5 - c, 12, "atlas_cream")
    disc(m, -6.5, 5.5, 2.4, 2, 4, "wood_warm")
    dots(m, ((-7, 5), (-6, 6), (-8, 6)), 4, "bark2")
    return m


def f_bun():
    """Hab-bakery bun: three glazed buns in a paper-lined basket."""
    m = model()
    for z, r in ((0, 7.5), (1, 8.5), (2, 9.2), (3, 9.6)):
        disc(m, 0, 0, r, z, z + 1, "wood_warm")
        put(m, (R < r) & (R > r - 1.2) & (Z > z) & (Z < z + 1) & ((np.floor(TH * 5.0) + z) % 2 == 0), "wood_warm2")
    disc(m, 0, 0, 8.4, 3, 4, "white")
    put(m, (R < 9.8) & (R > 8) & (Z > 3) & (Z < 5) & (np.floor(TH * 2.6) % 2 == 0), "white")
    for x, y in ((-3.4, 3.8), (-3.4, -3.8), (3.6, 0)):
        ball(m, x, y, 4.5, 4.3, "ochre", h=5.4)
        put(m, (rad(x, y) < 3.4) & (Z > 7), "rust", only_solid=True)
        put(m, (rad(x, y) < 3.0) & (Z > 8) & (np.abs(X - x - Y + y) < 0.9), "atlas_cream", only_solid=True)
    return m


def f_ration():
    """Hot ration box: a stamped tray with its foil peeled back on stew,
    rice, peas and a biscuit."""
    m = model()
    box(m, -8, -10, 0, 8, 10, 5, "steel2")
    box(m, -9, -11, 4, 9, 11, 5, "steel")
    put(m, (X < -7) & (Z > 1) & (Z < 4) & (np.floor((Y + Z) / 2) % 2 == 0) & (np.abs(Y) < 8), "hazard", only_solid=True)
    put(m, (X < -7) & (Z > 1) & (Z < 4) & (np.floor((Y + Z) / 2) % 2 == 1) & (np.abs(Y) < 8), "hazard_k", only_solid=True)
    for (x0, y0, x1, y1), c, c2 in (((-7, 1, 1, 9), "rust2", "war_red"), ((-7, -9, 1, 0), "white", "atlas_cream"), ((2, 1, 7, 9), "leaf3", "leaf1"),
                                    ((2, -9, 7, 0), "wood_warm", "wood_warm2")):
        box(m, x0, y0, 3, x1, y1, 5, c)
        n = (np.floor(X * 1.7) * 3 + np.floor(Y * 1.3) * 5) % 4 == 0
        put(m, n & (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > 4) & (Z < 5), c2)
        put(m, n & (X > x0 + 1) & (X < x1 - 1) & (Y > y0 + 1) & (Y < y1 - 1) & (Z > 5) & (Z < 6), c if c != "white" else "white2")
    for i in range(6):                                              # the peeled foil, curling back
        box(m, 8 + (i > 2) - (i > 4) * 2, -9, 5 + i, 9 + (i > 2) - (i > 4) * 2, 9, 6 + i, "helix_white2" if i % 2 else "bare_metal")
    box(m, 8, -3, 7, 9.5, 3, 9, "orange", only_solid=True)
    return m


def f_burger():
    """Mass-driver burger: two patties, melting cheese, a sesame bun with a
    pirate's flag in it, and chips."""
    m = model()
    box(m, -9, -10, 0, 9, 10, 1, "wood_warm2")
    c = (0, 2)
    disc(m, *c, 7, 1, 3, "ochre")
    fr = 7.6 + 0.8 * np.sin(np.arctan2(Y - 2, X) * 9)
    put(m, (rad(*c) < fr) & (Z > 3) & (Z < 4), "leaf3")
    disc(m, *c, 7.2, 4, 6, "rusty")
    ch = np.maximum(np.abs(X), np.abs(Y - 2))
    put(m, (ch < 7) & (Z > 6) & (Z < 7), "opt_yellow")
    put(m, (ch < 7) & (ch > 6) & (np.minimum(np.abs(X), np.abs(Y - 2)) < 2) & (Z > 4) & (Z < 7), "opt_yellow")
    disc(m, *c, 6.8, 7, 8, "war_red")
    disc(m, *c, 7.2, 8, 10, "rusty")
    put(m, (rad(*c) < fr) & (Z > 10) & (Z < 11), "leaf3")
    ball(m, c[0], c[1], 11, 7.3, "ochre", h=5.2, only_empty=True)
    put(m, (rad(*c) < 5) & (Z > 14), "rust", only_solid=True)
    for x, y in ((-5, 1), (-4, 5), (-3, -2), (0, 6), (-2, 3), (2, -2), (-5, 4)):
        col = np.nonzero(m.g[at(x + 11), at(y + 11)])[0]
        m.g[at(x + 11), at(y + 11), col[-1]] = M["f_gloss"]
    rod(m, (0.5, 2.5, 14), (0.5, 2.5, 22), 0.6, "wood_warm")
    box(m, 0, -3, 18, 1, 2, 22, "umbra_black")
    box(m, 0, -1, 19, 1, 1, 21, "ivory")
    for i, (x, y) in enumerate(((-7, -8), (-5, -9), (-3, -7), (-1, -9), (1, -7), (3, -8), (5, -9), (-6, -6))):
        rod(m, (x, y, 1.5), (x + (i % 3) - 1, y - 0.5, 5 + i % 3), 0.75, "opt_yellow" if i % 2 else "gold", only_empty=True)
    return m


def f_brew():
    """Slag-pit stout: a wooden tankard bound in brass, the head running
    over the side."""
    m = model()
    for z in range(0, 14):
        disc(m, 0, 1, 6.8 - 0.06 * z, z, z + 1, "wood_warm")
    put(m, (np.floor(np.arctan2(Y - 1, X) * 3.2) % 2 == 0) & (Z < 14), "wood_warm2", only_solid=True)
    for z in (1, 11):
        disc(m, 0, 1, 7.4, z, z + 2, "brass")
    d = np.maximum(np.abs(Y + 7.5) - 0.5, np.abs(Z - 7) - 2)
    put(m, (np.abs(X) < 1.2) & (d < 2.2) & (d > 0.6), "brass", only_empty=True)
    disc(m, 0, 1, 6.6, 13, 15, "atlas_cream")
    for x, y, r in ((-3, 3, 3.4), (2, -1, 3.6), (3, 4, 3), (-3, -2, 3)):
        ball(m, x, y, 15, r, "white", h=2.6)
    for y, z in ((-4, 9), (-3, 11), (5, 10), (6, 8)):                # drips
        box(m, -8, y, z, -6, y + 1, 15, "atlas_cream")
    skull(m, 9)
    return m


def skull(m, z, mat="ivory", eyes="dark", y=1):
    """The mark, small, on the side you see."""
    for r, row in enumerate((".###.", "#o#o#", "#####", ".#o#.")):
        for c, ch in enumerate(row):
            if ch == ".":
                continue
            y0, z0 = y - 3 + c, z - r
            put(m, (X < X[np.argmax(m.g != 0, 0), 0, 0][None] + 0.1) & (Y > y0) & (Y < y0 + 1) & (Z > z0) & (Z < z0 + 1), mat if ch == "#" else eyes, only_solid=True)


def f_fizz():
    """Ion fizz: a tall glass of something blue, ice on top, a striped straw
    and a wedge of lime."""
    m = model()
    disc(m, 0, 0, 5.6, 0, 1, "helix_white")
    for z in range(1, 17):
        r = 4.6 + z * 0.09
        disc(m, 0, 0, r, z, z + 1, "helix_white2" if z in (1, 16) else ("blue" if z < 6 else "helix_cyan"))
    n = (np.floor(X) * 7 + np.floor(Y) * 5 + np.floor(Z) * 3) % 11 == 0
    put(m, n & (R > 4) & (Z > 2) & (Z < 15), "helix_white", only_solid=True)
    disc(m, 0, 0, 5, 16, 17, None)
    box(m, -3, -1, 15, 0, 2, 18, "helix_white")
    box(m, 0, 1, 15, 3, 4, 17, "helix_white2")
    for i in range(8):
        y = -2 - i // 3
        box(m, 1, y - 1, 14 + i, 3, y + 1, 15 + i, "war_red" if (i // 2) % 2 else "white")
    d = np.hypot(Y - 5, Z - 16)
    put(m, (np.abs(X + 1) < 1) & (d < 3.2), "leaf1")
    put(m, (np.abs(X + 1) < 1) & (d < 2.3), "leaf3")
    return m


def f_orbit_tea():
    """Concord orbit tea: an ivory pot ringed like a planet, with its cup."""
    m = model()
    disc(m, 0, 0, 10, 0, 1, "corv_navy")
    put(m, (R > 9) & (R < 10) & (Z < 1), "corv_gold")
    c = (1, 3)
    disc(m, *c, 3.4, 1, 2, "corv_gold")
    ball(m, c[0], c[1], 7, 5.6, "ivory")
    d = rad(*c)
    put(m, (d < 7.6) & (d > 5.4) & (Z > 6) & (Z < 7), "corv_gold")
    put(m, (d < 5.8) & (Z > 7) & (Z < 9), "teal", only_solid=True)
    disc(m, *c, 2.6, 12, 13, "corv_gold")
    ball(m, c[0], c[1], 14, 1.5, "teal")
    rod(m, (1, -2, 6), (0, -6, 11), 1.2, "ivory")
    cup(m, -5, -5, 3.4, 1, 6, "ivory", "leaf3", band="corv_gold")
    return m


def f_scrap_stew():
    """Rustbanner scrap stew: a battered iron pot, half a rib cage and
    whatever else was going."""
    m = model()
    z = bowl(m, "gunmetal", "rust", "gunmetal2", r=9, h=10)
    put(m, ((np.floor(TH * 3) + np.floor(Z / 3)) % 5 == 0) & (Z < 8), "rust2", only_solid=True)
    for sg in (1, -1):
        box(m, -2, 8 if sg > 0 else -11, 7, 2, 11 if sg > 0 else -8, 8, "steel2", only_empty=True)
    disc(m, 0, 0, 7.8, z - 1, z, "rust2")
    n = (np.floor(X / 2) * 3 + np.floor(Y / 2) * 5) % 7
    for k, c in ((0, "orange2"), (2, "ochre"), (4, "leaf1"), (5, "red2")):
        put(m, (R < 6.8) & (n == k) & (Z > z - 1) & (Z < z + (k % 4 == 0)), c)
    for y in (-3, 0, 3):                                            # ribs, curving up
        for a in np.linspace(0.0, 1.7, 12):
            ball(m, 4.5 - 5.0 * math.sin(a), y, z - 1 + 5.5 * math.sin(a + 0.35), 0.95, "ivory")
    rod(m, (-3, 4, 8), (-7, 8.5, 16), 0.8, "steel")
    ball(m, -7, 8.5, 16.5, 1.3, "brass")
    return m


def f_hive_jelly():
    """Vharr hive jelly: a red dome that shouldn't glow, in a chitin claw
    on honeycomb."""
    m = model()
    hexr = np.maximum(np.abs(Y), np.abs(Y) * 0.5 + np.abs(X) * 0.866)
    put(m, (hexr < 9.5) & (Z < 1), "umbra_black")
    put(m, (hexr < 8.6) & (Z > 1) & (Z < 3), "gold")
    put(m, (hexr < 8.6) & (Z > 2) & (Z < 3) & ((np.floor(X / 2) + np.floor(Y / 2)) % 2 == 0), "ochre2")
    ball(m, 0, 0, 3, 6.4, "war_red", h=9.5, only_empty=True)
    ball(m, -1, 1, 5, 3.4, "red_glow_dim", h=4.6, only_solid=True)
    put(m, (R < 6.6) & (Z > 3) & (np.floor(Z) % 4 == 0) & (R > 3.5), "red2", only_solid=True)
    ball(m, -3.2, 2.5, 9, 1.3, "atlas_cream", only_solid=True)
    for a in (0.6, 2.0, 3.6, 5.0):
        pts = [(8.6, 2), (8.8, 6), (7.4, 10), (5.0, 13)]
        for (r0, z0), (r1, z1) in zip(pts, pts[1:]):
            ca, sa = math.cos(a), math.sin(a)
            rod(m, (r0 * ca, r0 * sa, z0), (r1 * ca, r1 * sa, z1), 1.05 if z0 < 9 else 0.75, "red_dark" if z0 < 9 else "ivory")
    return m


def f_port_dumplings():
    """Free-port dumplings: a bamboo steamer, its lid leaning on the side,
    and a dish of soy."""
    m = model()
    disc(m, 0, 1, 9, 0, 5, "wood_warm")
    put(m, (rad(0, 1) < 9) & (rad(0, 1) > 8) & (Z > 1) & (Z < 2), "wood_warm2")
    put(m, (rad(0, 1) < 9) & (Z > 4) & (Z < 5) & (rad(0, 1) > 8), "ochre")
    disc(m, 0, 1, 7.9, 3, 5, None)
    disc(m, 0, 1, 7.9, 2, 3, "leaf3")
    for i, (x, y) in enumerate(((0, 1), (-5, 1), (5, 1), (-2.5, 5.5), (2.5, 5.5), (-2.5, -3.5), (2.5, -3.5))):
        ball(m, x, y, 4, 2.7, "atlas_cream", h=3.2)
        ball(m, x, y, 7, 1.1, "white")
        if i % 3 == 0:
            box(m, x - 0.6, y - 0.6, 7, x + 0.6, y + 0.6, 8.2, "war_red")
        put(m, (rad(x, y) < 2.7) & (rad(x, y) > 1.5) & (np.floor(np.arctan2(Y - y, X - x) * 2) % 2 == 0) & (Z > 5) & (Z < 6), "atlas_cream2", only_solid=True)
    d = np.hypot(Y - 1, Z - 8)
    lid = (d < 8) & (X > 8) & (X < 10)
    put(m, lid, "wood_warm")
    put(m, lid & ((d > 7) | (np.floor(Y) % 3 == 0)), "wood_warm2")
    disc(m, -7.5, -7.5, 2.6, 0, 2, "corv_navy")
    disc(m, -7.5, -7.5, 1.6, 1, 2, "bark2")
    return m


def leaf(m, x, y, z, a, n, mat, vein):
    for i in range(n):
        q = i / float(n)
        w = 1.6 * math.sin(math.pi * (0.25 + 0.7 * q)) + 0.4
        ball(m, x + math.cos(a) * i, y + math.sin(a) * i, z + 3.0 * math.sin(q * 2.2), w, mat, h=0.9)
    rod(m, (x, y, z + 0.8), (x + math.cos(a) * n * 0.6, y + math.sin(a) * n * 0.6, z + 3.2), 0.6, vein)


def f_greens():
    """Base-grown greens: a crate straight from the garden: a lettuce,
    carrots and tomatoes."""
    m = model()
    box(m, -7, -10, 0, 8, 10, 6, "wood_warm")
    put(m, (np.floor(Z) == 2) & (R > 0), "bark2", only_solid=True)
    for y in (-10, 9):
        box(m, -7, y, 0, -6, y + 1, 7, "wood_warm2")
    box(m, -6, -9, 4, 7, 9, 6, "ter_soil")
    for k in range(9):
        a = k * 0.7
        leaf(m, 1, 3, 6, a, 5, "leaf3" if k % 2 else "leaf1", "atlas_cream2")
    ball(m, 1, 3, 9, 3, "leaf3")
    ball(m, 1, 3, 11, 1.6, "ter_tip")
    for x, y in ((-4, -3), (-4, 1), (4, -2)):
        ball(m, x, y, 6.5, 2.2, "war_red")
        box(m, x - 0.6, y - 0.6, 8, x + 0.6, y + 0.6, 9.4, "leaf2")
    for x, y in ((-3, -7), (0, -6), (3, -7)):
        rod(m, (x, y, 5), (x, y - 0.5, 10), 1.35, "orange")
        for q in (-1, 0, 1):
            rod(m, (x, y - 0.5, 10), (x + q, y - 0.5 + q, 14), 0.6, "leaf3")
    return m


def f_stirfry():
    """Garden stir-fry: a black wok, still tossing."""
    m = model()
    z = bowl(m, "gunmetal2", "gunmetal", "gunmetal2", r=9, h=7)
    rod(m, (0, -8, 6), (0, -11, 8), 1.2, "wood_warm")
    rod(m, (0, 8, 6), (0, 11, 8), 1.2, "wood_warm")
    disc(m, 0, 0, 7.8, z - 1, z, "ochre2")
    rnd = np.random.RandomState(5)
    cols = ("leaf3", "orange", "leaf1", "war_red", "opt_yellow", "fabric_rust", "atlas_cream", "leaf3")
    for i in range(46):
        a, r = rnd.rand() * math.tau, 6.8 * math.sqrt(rnd.rand())
        x, y = r * math.cos(a), r * math.sin(a)
        zz = z + (1 - r / 7.5) * 3.5
        b = rnd.rand() * math.pi
        rod(m, (x, y, zz - 0.6), (x + 1.8 * math.cos(b), y + 1.8 * math.sin(b), zz), 0.8, cols[i % len(cols)])
    return m


def f_powerbowl():
    """Spacer's power bowl: a teal bowl laid out in wedges, an egg in the
    middle."""
    m = model()
    z = bowl(m, "teal2", "atlas_cream", "corv_gold", r=9.5, h=7)
    w = np.floor((TH + math.pi) / (math.tau / 6)).astype(int) % 6
    n = (np.floor(X) * 3 + np.floor(Y) * 5) % 4
    for k, (a, b) in enumerate((("fabric_rust", "orange"), ("leaf3", "leaf1"), ("white", "white2"), ("umbra_violet", "corv_gold2"), ("opt_yellow", "gold"),
                                ("war_red", "red2"))):
        s = (R < 8.3) & (w == k)
        put(m, s & (Z > z - 1) & (Z < z + 1), a)
        put(m, s & (n == 0) & (Z > z) & (Z < z + 1), b)
        put(m, s & (n == 2) & (R < 7) & (Z > z + 1) & (Z < z + 2), a)
    disc(m, 0, 0, 3.6, z, z + 2, "white")
    ball(m, 0, 0, z + 2, 2.1, "opt_yellow", h=1.8)
    return m


def f_habstew():
    """Hab stew: a red enamel pot, the lid off on the table and a ladle
    in it."""
    m = model()
    for z in range(0, 9):
        disc(m, 1, 1, 8.4 if z else 7.6, z, z + 1, "war_red")
    put(m, (rad(1, 1) < 8.4) & (Z > 7) & (Z < 9), "atlas_cream")
    put(m, (rad(1, 1) < 8.4) & (Z > 1) & (Z < 2), "war_red2")
    for y0, y1 in ((9, 11), (-10, -7)):
        box(m, -1, y0, 5, 3, y1, 7, "war_red2", only_empty=True)
    disc(m, 1, 1, 7.3, 8, 9, None)
    disc(m, 1, 1, 7.3, 7, 8, "ochre2")
    n = (np.floor(X / 2) * 3 + np.floor(Y / 2) * 5) % 6
    for k, c in ((0, "orange"), (1, "leaf3"), (3, "atlas_cream2"), (4, "fabric_rust")):
        put(m, (rad(1, 1) < 6.8) & (n == k) & (Z > 7) & (Z < 8 + (k % 3 == 0)), c)
    rod(m, (3, 3, 8), (6, 7, 18), 0.85, "steel")
    ball(m, 6.3, 7.4, 18.5, 1.2, "wood_warm2")
    d = np.hypot(Y + 5, (Z - 4) * 1.0)                               # the lid, propped on the front
    put(m, (d < 4.6) & (X > -9.5) & (X < -7.8) & (Z > 0), "war_red")
    put(m, (d < 4.6) & (d > 3.5) & (X > -9.5) & (X < -7.8), "atlas_cream")
    put(m, (d < 1.2) & (X > -11) & (X < -9), "corv_gold")
    return m


def f_navbreakfast():
    """Navigator's breakfast: eggs, bacon, toast and juice, on a plate with
    a compass rose."""
    m = model()
    plate(m, 10, "white", "corv_navy")
    for x, y in ((-4, 3.5), (0, 6)):
        fr = 3.4 + 0.5 * np.sin(np.arctan2(Y - y, X - x) * 4)
        put(m, (rad(x, y) < fr) & (Z > 2) & (Z < 3), "atlas_cream")
        ball(m, x, y, 3, 1.7, "opt_yellow", h=1.8)
    for k, y in enumerate((-1, -4)):                                 # bacon, rippled
        for i in range(12):
            zz = 2 + (i // 2) % 2
            box(m, -7 + i, y - 1, zz, -6 + i, y + 1, zz + 1, "red2" if (i + k) % 3 else "fabric_oat")
            box(m, -7 + i, y - 0.1, zz, -6 + i, y + 1, zz + 1, "fabric_rust")
    for i, x in enumerate((3, 5.5)):                                  # toast, standing
        box(m, x, -3, 2, x + 1.6, 4, 9, "ochre")
        box(m, x, -2, 3, x + 0.8, 3, 8, "atlas_cream2")
    box(m, 3, 0, 5, 4, 2, 7, "opt_yellow")
    disc(m, 4, -7, 2.7, 2, 11, "helix_white2")
    disc(m, 4, -7, 2.7, 3, 9, "orange")
    disc(m, 4, -7, 1.7, 9, 11, None)
    dots(m, ((-7, 0), (-1, 2), (-2, -7)), 2, "leaf3", 1)
    return m


def f_brawler():
    """Brawler's feast: a roast on the bone, a mountain of mash and corn, on
    an iron platter."""
    m = model()
    disc(m, 0, 0, 10, 0, 1, "gunmetal2")
    disc(m, 0, 0, 10.6, 1, 2, "gunmetal")
    put(m, (R > 9.4) & (R < 10.6) & (Z > 1) & (Z < 2) & (np.floor(TH * 4) % 2 == 0), "brass")
    ball(m, 1, 2, 6, 6, "rusty", h=5.4)
    put(m, (np.floor(Y + Z * 0.5) % 4 == 0) & (Z > 5), "rust", only_solid=True)
    disc(m, 0, 0, 0.1, 0, 1, "gunmetal2")
    rod(m, (1, 6, 8), (0, 10, 12), 1.1, "ivory")
    for dx in (-1, 1):
        ball(m, dx, 10, 13, 1.3, "ivory")
    ball(m, -5.5, -4.5, 2, 3.6, "atlas_cream", h=4)
    ball(m, -5.5, -4.5, 6, 1.3, "opt_yellow", h=0.9)
    for x, y in ((0, -7), (4, -6)):
        rod(m, (x, y - 1.5, 3.2), (x + 1.5, y + 2, 3.2), 1.6, "opt_yellow")
        rod(m, (x, y - 2.8, 3.2), (x, y - 1.5, 3.2), 1.2, "leaf3")
    for x, y in ((-7, 2), (-7, 5), (-5, 7)):
        ball(m, x, y, 3, 1.7, "war_red")
    return m


# ---- the Oruun kitchen (oruun_quarter.gd)


def f_chime_bowl():
    """Chime-fruit bowl: round fruit cut open round their glowing pips, in a
    plum bowl with a gold rim."""
    m = model()
    bowl(m, "oru_plum", "oru_plum2", "gold", r=9.3, h=6)
    for k, (x, y) in enumerate(((-4.4, 0), (-1, 5), (4, 3), (4.4, -2.6), (-0.6, -5), (0.4, 0.2))):
        ball(m, x, y, 7, 3.0, ("oru_orchid", "oru_lilac", "oru_orchid")[k % 3], h=3.4)
        if k % 2 == 0 or k == 5:                                     # cut: pale flesh and lit pips
            put(m, (rad(x, y) < 2.5) & (Z > 9), None)
            put(m, (rad(x, y) < 2.4) & (Z > 8) & (Z < 9), "oru_pale", only_solid=True)
            put(m, (rad(x, y) < 1.1) & (Z > 8) & (Z < 9.6), "oru_glow")
    leaf(m, -1, 1.5, 9, 2.2, 6, "leaf2", "leaf3")
    return m


def f_lownote_broth():
    """Low-note broth: a tall indigo pot of clear gold broth, with roots
    laid across it like the strings of an instrument."""
    m = model()
    for z in range(0, 11):
        disc(m, 0, 0, 5.6 + 2.6 * math.sin(min(1.0, z / 9.0) * 2.3), z, z + 1, "oru_indigo")
    put(m, (R < 9) & (Z > 3) & (Z < 4) & (R > 6.4), "gold", only_solid=True)
    disc(m, 0, 0, 7.4, 10, 11, "gold")
    disc(m, 0, 0, 6.4, 9, 11, None)
    disc(m, 0, 0, 6.4, 8, 10, "oru_glow2")
    put(m, (np.abs(np.hypot(X, Y) - 3.4) < 0.6) & (Z > 9) & (Z < 10), "oru_glow")
    for y in (-3.4, 0.2, 3.6):
        rod(m, (-7.6, y, 11.4), (7.2, y + 0.8, 11.4), 0.8, "fabric_oat")
        ball(m, -8, y, 11.6, 1.2, "oru_orchid")
    ball(m, 2.6, -1.6, 10.4, 1.4, "leaf3")
    ball(m, -2.4, 1.9, 10.4, 1.2, "leaf2")
    return m


def f_sunroot_cakes():
    """Sunroot cakes: a stack of flat griddle cakes on a pale leaf, syrup
    running down them and a purple flower on top."""
    m = model()
    disc(m, 0, 0, 10, 0, 1, "oru_stone3")
    put(m, (np.abs(Y) < 7.5 * np.cos(X / 10.5 * 1.4)) & (R < 10.4) & (Z > 1) & (Z < 2), "leaf2")
    put(m, (np.abs(Y) < 0.6) & (R < 9.6) & (Z > 1) & (Z < 2), "leaf3")
    for k, (x, y, r) in enumerate(((0.3, 0.2, 6.6), (-0.6, -0.3, 6.2), (0.5, 0.4, 5.8), (-0.2, 0, 5.4))):
        disc(m, x, y, r, 2 + k * 3, 4 + k * 3, "ochre")
        disc(m, x, y, r - 0.7, 4 + k * 3, 5 + k * 3, "fabric_oat")
    put(m, (R < 4.2 + 0.9 * np.sin(TH * 5)) & (Z > 13) & (Z < 14), "oru_glow2")
    for a in (2.6, 3.4, 4.3, 0.6):
        x, y = math.cos(a) * 5.6, math.sin(a) * 5.6
        put(m, (rad(x, y) < 1.2) & (Z > 7) & (Z < 14), "oru_glow2")
    for k in range(5):
        a = k * math.tau / 5
        ball(m, math.cos(a) * 1.7, math.sin(a) * 1.7, 14.6, 1.3, "oru_lilac")
    ball(m, 0, 0, 15.3, 1.1, "oru_glow")
    return m


def f_huntroast():
    """Hunter's roast: a haunch on the bone, carved, on a wooden board."""
    m = model()
    disc(m, 0, 0, 10.4, 0, 1.6, "wood_warm")
    put(m, (rad(0, 0) < 10.4) & (rad(0, 0) > 9.2) & (Z < 1.6), "bark2")
    ball(m, 1.0, -1.0, 5.4, 5.6, "fabric_rust", h=4.2)
    ball(m, -1.6, 2.0, 5.0, 4.4, "rust", h=3.6)
    put(m, (np.hypot(X - 1.0, Y + 1.0) < 5.4) & (Z > 7.6) & (np.floor(X + Y) % 3 == 0), "wood_warm2", only_solid=True)
    rod(m, (3.6, -4.4, 6.0), (7.6, -8.4, 9.6), 1.0, "ivory")
    ball(m, 8.0, -9.2, 10.2, 1.4, "ivory")
    ball(m, 8.8, -8.0, 10.0, 1.3, "ivory")
    for k in range(3):                                      # slices fallen from the cut end
        y = 5.4 + k * 1.5
        d = np.hypot(X + 3.0, (Z - 3.2) * 1.2)
        put(m, (d < 3.0) & (np.abs(Y - y) < 0.55), "rust2")
        put(m, (d < 2.2) & (np.abs(Y - y) < 0.55), "fabric_rust")
    for x, y in ((-7, -3), (-6, -6), (7, 4), (5, 7)):
        ball(m, x, y, 2.6, 1.5, "ochre2")
        ball(m, x + 1.2, y - 1.4, 2.2, 1.0, "leaf3")
    return m


def f_gamestew():
    """Trapper's stew: an iron camp pot on its legs, dark gravy and roots."""
    m = model()
    for z in range(2, 11):
        r = 8.6 * math.sqrt(max(0.1, 1 - ((z - 6.6) / 8.2) ** 2))
        disc(m, 0, 0, r, z, z + 1, "war_gun2")
    disc(m, 0, 0, 7.2, 9, 11, None)
    disc(m, 0, 0, 7.2, 9, 10, "wood_warm2")
    put(m, (rad(0, 0) < 8.9) & (rad(0, 0) > 7.2) & (Z > 10) & (Z < 12), "war_gun")
    for a in (0.6, 2.7, 4.8):
        rod(m, (6.0 * math.cos(a), 6.0 * math.sin(a), 3), (7.6 * math.cos(a), 7.6 * math.sin(a), 0), 0.9, "war_gun")
    rnd = np.random.RandomState(11)
    cols = ("fabric_rust", "orange", "rust", "ochre2", "leaf3", "fabric_rust")
    for i in range(22):
        a, r = rnd.rand() * math.tau, 6.0 * math.sqrt(rnd.rand())
        ball(m, r * math.cos(a), r * math.sin(a), 10.0, 1.1 + 0.4 * rnd.rand(), cols[i % len(cols)])
    for k in range(13):                                     # the bail handle
        a = math.pi * k / 12
        ball(m, 0, 8.6 * math.cos(a), 11 + 6.4 * math.sin(a), 0.8, "steel")
    return m


def f_hotpot():
    """Miner's hotpot: a copper pot on its burner, split down the middle
    into red and pale broth, everything the shift had in it."""
    m = model()
    disc(m, 0, 0, 6, 0, 2, "gunmetal2")
    put(m, (R < 6) & (R > 4.6) & (Z > 1) & (Z < 3) & (np.floor(TH * 12 / math.tau) % 2 == 0), "orange")
    for z in range(3, 10):
        disc(m, 0, 0, 7.6 + 0.24 * (z - 3), z, z + 1, "brass")
    disc(m, 0, 0, 8, 8, 10, None)
    disc(m, 0, 0, 8, 8, 9, "war_red")
    put(m, (R < 8) & (Y > np.sin(X * 0.4) * 2) & (Z > 8) & (Z < 9), "atlas_cream")
    put(m, (R < 8) & (np.abs(Y - np.sin(X * 0.4) * 2) < 0.7) & (Z > 8) & (Z < 10), "brass")
    put(m, (R < 9.6) & (R > 8) & (Z > 9) & (Z < 11), "corv_gold")
    for sg in (1, -1):
        box(m, -2, 9 if sg > 0 else -11, 7, 2, 11 if sg > 0 else -9, 8, "wood_warm2", only_empty=True)
    rnd = np.random.RandomState(5)
    for i, c in enumerate(("fabric_rust", "leaf3", "white", "ochre", "leaf3", "fabric_rust", "orange", "white", "leaf1", "fabric_rust", "ochre", "leaf3")):
        a, r = i * 2.4, 6.4 * math.sqrt((i + 0.6) / 12)
        ball(m, r * math.cos(a), r * math.sin(a), 9.2, 1.2 + 0.5 * rnd.rand(), c)
    egg(m, -4, 3.5, 10)
    rod(m, (3, -3, 9), (8, -8, 17), 0.8, "steel")
    return m


def f_ribs():
    """Smoked belt ribs: a glazed rack leaning on its board, the bones
    showing, with a pot of sauce."""
    m = model()
    box(m, -8, -10, 0, 8, 10, 1, "wood_warm2")
    box(m, -8, -10, 1, 8, 10, 2, "wood_warm")
    for i, y in enumerate((-8, -5, -2, 1, 4)):
        for a in np.linspace(0.0, 1.5, 14):
            x, z = 5.5 - 10.5 * a / 1.5, 3 + 6.5 * math.sin(a * 2.0)
            ball(m, x, y, z, 1.6, "rusty" if i % 2 else "rust")
            ball(m, x, y + 1.5, z - 0.5, 1.0, "red_dark", only_empty=True)
        rod(m, (-5, y, 4.4), (-8.6, y, 3.2), 1.0, "ivory")
        put(m, (np.abs(Y - y) < 0.6) & (Z > 7) & (np.floor(X * 0.7) % 2 == 0), "orange2", only_solid=True)
    disc(m, -3, 8, 2.6, 2, 5, "ivory")
    disc(m, -3, 8, 1.7, 4, 5, "red_dark")
    dots(m, ((5, 7), (6, 8), (4, 8)), 2, "leaf3", 2)
    return m


def f_sour():
    """Void sour: a wide coupe of something violet with stars in it, foam on
    top and a curl of peel."""
    m = model()
    disc(m, 0, 0, 5, 0, 1, "helix_white2")
    disc(m, 0, 0, 1.2, 1, 8, "helix_white2")
    for z in range(8, 15):
        r = 2.4 + (z - 8) * 0.95
        disc(m, 0, 0, r, z, z + 1, "umbra_violet" if z < 14 else "helix_white2")
        put(m, (R < r) & (R > r - 1) & (Z > z) & (Z < z + 1) & ((np.floor(X * 1.3) * 7 + np.floor(Y * 1.3) * 5 + z * 3) % 13 == 0), "helix_white", only_solid=True)
    disc(m, 0, 0, 7, 14, 15, "atlas_cream")
    put(m, (R < 6.4) & (np.sin(TH * 2 + R) > 0.6) & (Z > 14) & (Z < 15), "umbra_violet")
    for a in np.linspace(0.0, 4.6, 22):
        ball(m, -5.5 + 1.8 * math.cos(a), 4 + 1.8 * math.sin(a), 14 + a * 1.1, 0.8, "opt_yellow")
    return m


FOODS = {k[2:]: f for k, f in list(globals().items()) if k.startswith("f_")}


def _finish(m, name):
    return KR.finish(m, seed=sum(map(ord, name)) % 9973, dapple=0.03, light=0.6, livery=0.0, shade=0.0,
                     keep=("white", "ivory", "atlas_cream", "dark", "umbra_black", "oru_glow", "gold"), bump=0.0)


MODELS = {"vx_int_food_" + k: (lambda k=k, f=f: _finish(f(), k)) for k, f in FOODS.items()}


def main(models=None):
    use_grid(FOOD_GRID)
    models = models or MODELS
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(models)
    for n in names:
        for nn in ([n] if n in models else [k for k in models if k.startswith(n)]):
            m = models[nn]()
            man = m.export(nn, blend=not fast, preview=not fast)
            print(nn, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
