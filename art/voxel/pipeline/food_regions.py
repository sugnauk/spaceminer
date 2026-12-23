"""Galaxy at Large REGIONAL FOOD: the dishes only one region's kitchens cook
(shop_items.gd REGION_MENU), seven each for the Concord, the Rustbanner
Clans, the Vharr and the free ports. The rest of the food is food.py, whose
crockery, grid and rules these share.

Run from the repo root:
    python3 art/voxel/pipeline/food_regions.py [names...] [--fast]

vx_int_food_<key>, keys as in godot/src/onfoot/personal.gd FOODS. Each region
sets its own table, so a counter reads at a glance: Concord ivory, navy and
gold; Rustbanner iron and enamel; Vharr dark chitin with lit food; free ports
gilt, red lacquer and brass. The side you see is -x, with +y on your left.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import food as F  # noqa: E402
from food import (R, TH, X, Y, Z, ball, bowl, box, cup, disc, dots, leaf, model, plate, put, rad, rod, saucer)  # noqa: E402


def grain(a=7, b=5, c=3, n=11):
    """A scatter of single voxels: 0 on one in n."""
    return (np.floor(X) * a + np.floor(Y) * b + np.floor(Z) * c) % n


# ------------------------------------------------ Concord: ivory, navy, gold


def navy_plate(m, r=10):
    plate(m, r, "ivory", "corv_gold")
    put(m, (R < r - 1) & (R > r - 2.2) & (Z > 1) & (Z < 2), "corv_navy")


def f_star_cake():
    """Glazed star cake: a five-pointed sponge under a mirror glaze, a gold
    star on top, on a footed stand."""
    m = model()
    disc(m, 0, 0, 5, 0, 1, "corv_gold")
    disc(m, 0, 0, 1.8, 1, 4, "ivory")
    disc(m, 0, 0, 10, 4, 5, "ivory")
    put(m, (R > 9) & (R < 10) & (Z > 4) & (Z < 5), "corv_gold")
    a = np.abs(((TH + math.pi / 5) % (math.tau / 5)) - math.pi / 5)      # 0 at a point
    star = R < 9.4 - 8.0 * a
    put(m, star & (Z > 5) & (Z < 12), "ochre")
    put(m, star & (Z > 8) & (Z < 9), "atlas_cream")
    top = R < 9.9 - 8.0 * a
    put(m, top & (Z > 11) & (Z < 13), "corv_navy2")
    put(m, top & (Z > 9) & (Z < 12) & (np.floor(TH * 4.4) % 3 == 0) & ~star, "corv_navy2")
    put(m, (R < 4.6 - 4.2 * a) & (Z > 12) & (Z < 14), "corv_gold")
    put(m, top & (grain(5, 3, 0, 9) == 0) & (Z > 12) & (Z < 13), "ivory")
    return m


def f_clear_broth():
    """Clear broth: a wide ivory bowl of gold broth with three little moons
    of tofu and a sprig, and its spoon."""
    m = model()
    z = bowl(m, "ivory", "corv_navy", "corv_gold", r=9.5, h=7)
    disc(m, 0, 0, 8.3, z - 1, z, "opt_yellow")
    put(m, (np.abs(R - 6) < 0.6) & (Z > z - 1) & (Z < z), "gold")
    for x, y in ((-3.5, 3), (-4, -2.5), (1.5, 0.5)):
        disc(m, x, y, 2.4, z - 1, z + 1, "white")
        disc(m, x, y, 1.2, z, z + 1, "atlas_cream2")
    leaf(m, 2, -1, z - 1, -1.0, 5, "leaf3", "leaf1")
    leaf(m, 2, 2, z - 1, 1.2, 4, "leaf1", "leaf3")
    rod(m, (2, 3, z), (6, 10, z + 5), 0.8, "corv_gold")
    return m


def f_rice_box():
    """Garden rice box: a navy lacquer box in four square rooms: rice, peas,
    pickled roots and a rolled omelette."""
    m = model()
    box(m, -9, -10, 0, 9, 10, 6, "corv_navy")
    box(m, -9, -10, 5, 9, 10, 6, "corv_gold")
    for (x0, y0, x1, y1), c, c2 in (((-8, 1, 0, 9), "white", "atlas_cream"), ((-8, -9, 0, 0), "leaf3", "leaf1"),
                                    ((1, 1, 8, 9), "neon_pink2", "red2"), ((1, -9, 8, 0), "corv_navy2", "corv_navy2")):
        box(m, x0, y0, 2, x1, y1, 6, None)
        box(m, x0, y0, 2, x1, y1, 5, c)
        s = (X > x0) & (X < x1) & (Y > y0) & (Y < y1)
        put(m, s & (grain(3, 5, 0, 4) == 0) & (Z > 4) & (Z < 6), c2)
    ball(m, -4, 5, 5, 3.4, "white", h=3)
    disc(m, -4, 5, 1.1, 7, 8.6, "war_red")
    for i in range(3):                                      # omelette, sliced
        d = np.hypot(X - 4.5, Z - 6)
        s = np.abs(Y + 7.3 - i * 2.8) < 1.1
        put(m, s & (d < 3), "opt_yellow")
        put(m, s & (np.abs(d - 1.5) < 0.4), "gold")
    for y in (-3, -1):
        rod(m, (-10, y - 2, 7), (9, y + 0.5, 7), 0.6, "corv_gold")
    return m


def f_reef_fish():
    """Seared reef fish: a whole blue-backed fish on navy and gold, lemon
    under its fin and asparagus beside it."""
    m = model()
    navy_plate(m, 10.4)
    w = 3.9 * np.sqrt(np.clip(1 - ((Y + 0.5) / 7.8) ** 2, 0, 1))
    body = (np.abs(X + 1.5) < w) & (np.abs(Y + 0.5) < 7.8)
    put(m, body & (Z > 2) & (Z < 5), "white2")
    put(m, body & (np.abs(X + 1.5) < w - 0.9) & (Z > 4) & (Z < 6), "teal")
    put(m, body & (np.abs(X + 1.5) < w - 0.9) & (np.floor(Y - 0.5) % 3 == 0) & (Z > 5) & (Z < 6) & (Y < 4), "rusty", only_solid=True)
    tail = (Y < -6.5) & (Y > -10.5) & (np.abs(X + 1.5) < 1 + (-6.5 - Y) * 0.9)
    put(m, tail & (Z > 2) & (Z < 5), "teal2")
    box(m, -3.4, 4, 5, -2, 5.4, 7, "ivory")
    box(m, -3.4, 4.4, 6, -2.4, 5.2, 7, "dark")
    put(m, (np.abs(Y - 3) < 0.6) & body & (Z > 4), "teal2", only_solid=True)
    for y in (-3, 0.5, 4):
        rod(m, (5, y - 3.5, 3), (6 - abs(y) * 0.1, y + 2, 3), 0.9, "leaf3")
        ball(m, 6 - abs(y) * 0.1, y + 2.4, 3.2, 1.2, "leaf1")
    put(m, (np.hypot(X + 6.8, Y - 0.5) < 2.4) & (Z > 2) & (Z < 4) & (X < -5), "opt_yellow", only_empty=True)
    return m


def f_herb_cutlet():
    """Herb cutlet: two cutlets crossed at the bone over pea puree, a green
    crust on each."""
    m = model()
    navy_plate(m, 10.4)
    put(m, (rad(-1, 0) < 7 + 0.7 * np.sin(TH * 5)) & (Z > 2) & (Z < 3), "leaf3")
    for sg in (1, -1):
        c = sg * 3.4
        ball(m, -2, c, 5, 3.6, "fabric_rust", h=3.4)
        put(m, (np.hypot(X + 2, Y - c) < 3.7) & (Z > 6), "leaf1", only_solid=True)
        put(m, (np.hypot(X + 2, Y - c) < 3.7) & (Z > 6) & (grain(3, 5, 1, 4) == 0), "leaf2", only_solid=True)
        put(m, (X < -4.2) & (np.hypot(Y - c, Z - 4.6) < 1.8), "red2", only_solid=True)
        rod(m, (0, c, 6), (5, -c * 0.4, 14), 1.0, "ivory")
        ball(m, 5.2, -c * 0.45, 14.6, 1.4, "ivory")
        put(m, (Z > 11.5) & (Z < 13) & (X > 2) & (Y * -sg > 0), "corv_gold", only_solid=True)
    dots(m, ((-9, 0), (-8, 5), (-8, -6)), 2, "red2", 1)
    return m


def flute(m, x, y, z0, z1, r0, r1, drink, rim="helix_white", foot="corv_gold", stem=6, fr=4):
    disc(m, x, y, fr, 0, 1, foot)
    disc(m, x, y, 1.0, 1, stem, foot)
    for z in range(z0, z1):
        r = r0 + (r1 - r0) * (z - z0) / max(1, z1 - z0 - 1)
        disc(m, x, y, r, z, z + 1, rim if z == z1 - 1 else drink)
    disc(m, x, y, r1 - 1, z1 - 1, z1, None)


def f_senate_spritz():
    """Senate spritz: a round glass of sunset orange, ice, a green olive on
    a gold pin."""
    m = model()
    disc(m, 0, 0, 5, 0, 1, "corv_gold")
    disc(m, 0, 0, 1.1, 1, 6, "helix_white")
    ball(m, 0, 0, 11, 7.2, "orange", h=6.2)
    put(m, (Z > 15), None)
    put(m, (Z > 11) & (Z < 15), "opt_yellow", only_solid=True)
    put(m, (R > 5.4) & (Z > 14) & (Z < 15), "helix_white", only_solid=True)
    put(m, (grain() == 0) & (Z > 7) & (Z < 14) & (R > 4), "atlas_cream", only_solid=True)
    box(m, -4, 0, 13, -1, 3, 16.6, "helix_white")
    box(m, 0, -4, 13, 3, -1, 16, "helix_white2")
    rod(m, (-1, -2, 15), (3, 8, 19), 0.6, "corv_gold")
    ball(m, 0.6, 2.2, 17, 1.7, "leaf3")
    d = np.hypot(X + 2, Z - 15)
    put(m, (d < 3.4) & (np.abs(Y + 6) < 0.8), "orange2")
    put(m, (d < 2.3) & (np.abs(Y + 6) < 0.8), "opt_yellow")
    return m


def f_white_vermouth():
    """White vermouth: a slim green bottle with a navy label and a small
    stemmed glass poured from it."""
    m = model()
    for z in range(0, 13):
        disc(m, 3, 4, 4.2 if z else 3.6, z, z + 1, "atlas_green2")
    for z, r in ((13, 3.4), (14, 2.4), (15, 1.7), (16, 1.7), (17, 1.7), (18, 1.7)):
        disc(m, 3, 4, r, z, z + 1, "atlas_green2" if z < 17 else "corv_gold")
    disc(m, 3, 4, 1.5, 19, 21, "wood_warm")
    lab = (rad(3, 4) > 3.2) & (X < 1.8) & (Z > 3) & (Z < 10)
    put(m, lab, "ivory", only_solid=True)
    put(m, lab & (Z > 5) & (Z < 8), "corv_navy", only_solid=True)
    put(m, lab & (Z > 6) & (Z < 7) & (np.abs(Y - 4) < 1.2), "corv_gold", only_solid=True)
    flute(m, -4, -4.5, 6, 11, 1.8, 4.2, "atlas_cream", stem=6, fr=3.4)
    ball(m, -4.5, -4, 10, 1.1, "leaf3")
    return m


# --------------------------------------------- Rustbanner: iron and enamel


def iron_plate(m, r=10):
    disc(m, 0, 0, r - 2, 0, 1, "gunmetal2")
    disc(m, 0, 0, r, 1, 2, "gunmetal")
    put(m, (R > r - 1) & (R < r) & (Z > 1) & (Z < 2) & (np.floor(TH * 3.2) % 3 == 0), "rust")


def f_boiler_tea():
    """Boiler tea: black tea in a dented kettle, with a chipped enamel mug."""
    m = model()
    c = (2, 3)
    disc(m, 0, 0, 10, 0, 1, "gunmetal2")
    ball(m, c[0], c[1], 5.5, 6.6, "copper", h=5.6)
    put(m, (Z < 1), "gunmetal2", only_solid=True)
    put(m, (rad(*c) < 7) & (Z > 4) & (Z < 5), "rusty", only_solid=True)
    put(m, (rad(*c) < 7) & (grain(3, 7, 5, 9) == 0) & (Z > 1), "soot", only_solid=True)
    disc(m, *c, 3, 10, 11.6, "gunmetal")
    ball(m, c[0], c[1], 12.4, 1.3, "wood_warm2")
    rod(m, (0, -2, 5), (-1, -6, 11), 1.3, "copper")
    for k in range(13):
        a = math.pi * k / 12
        ball(m, c[0], c[1] + 5.4 * math.cos(a), 10 + 6.5 * math.sin(a), 0.85, "wood_warm2" if 3 < k < 9 else "steel2")
    cup(m, -6, -5, 3.6, 1, 8, "war_red", "bark2", band="ivory", handle=-1)
    return m


def f_slab_bread():
    """Slab bread: half a black loaf as heavy as it looks, two slices cut,
    dripping and a knife left in it."""
    m = model()
    box(m, -9, -10, 0, 9, 10, 1.6, "wood_warm2")
    d = (np.abs(X - 1) / 5.8) ** 2.6 + (np.clip(Z - 3, 0, None) / 8.6) ** 2.2
    loaf = (d < 1) & (Z > 2)
    put(m, loaf & (Y > -2) & (Y < 9.5), "bark2")
    put(m, loaf & (Y > -2) & (Y < 9.5) & (Z > 9) & (np.floor(Y) % 4 == 0), "ochre2", only_solid=True)
    put(m, loaf & (Y > -2) & (Y < -1) & (np.abs(X - 1) < 4.6) & (Z < 9.6), "wood_warm")
    for i, x in enumerate((-8, -4.4)):                      # slices, lying down
        put(m, (np.abs(X - x - 2) < 3.4) & (np.abs(Y + 6) < 3.4) & (Z > 2 + i * 1.6) & (Z < 4 + i * 1.6), "bark2")
        put(m, (np.abs(X - x - 2) < 2.6) & (np.abs(Y + 6) < 2.6) & (Z > 3 + i * 1.6) & (Z < 4 + i * 1.6), "ochre2")
    box(m, -5, -7.5, 5, -1, -4.5, 6.6, "opt_yellow")
    rod(m, (1, 3, 9), (1, 1, 15), 0.7, "steel")
    rod(m, (1, 1, 15), (1, -0.4, 20), 1.1, "war_red")
    return m


def f_bolt_dumplings():
    """Bolt dumplings: six-sided dumplings with a dimple like a bolt head,
    fried in an iron pan."""
    m = model()
    for z in range(0, 5):
        disc(m, 0, 1.5, 8 + 0.25 * z, z, z + 1, "gunmetal2")
    disc(m, 0, 1.5, 8, 2, 5, None)
    disc(m, 0, 1.5, 8, 1, 2, "rust2")
    rod(m, (0, -7, 4), (0, -11, 6), 1.2, "wood_warm2")
    for i, (x, y) in enumerate(((0, 1.5), (-5, 1.5), (5, 1.5), (-2.5, 6), (2.5, 6), (-2.5, -3), (2.5, -3))):
        h = np.maximum(np.abs(Y - y), np.abs(Y - y) * 0.5 + np.abs(X - x) * 0.866)
        put(m, (h < 2.4) & (Z > 2) & (Z < 6), "ochre")
        put(m, (h < 2.4) & (Z > 2) & (Z < 3), "rusty")
        put(m, (h < 1.7) & (Z > 5) & (Z < 7), "atlas_cream2")
        put(m, (np.abs(Y - y) < 0.6) & (np.abs(X - x) < 1.2) & (Z > 6) & (Z < 7), "rust")
    dots(m, ((-4, 4), (0, -4), (3, 4), (-1, 8)), 6, "leaf3", 1)
    return m


def f_furnace_sausage():
    """Furnace sausage: one long coil, split and blackened, on a shovel
    plate with mustard and pickles."""
    m = model()
    iron_plate(m, 10.4)
    for i in range(150):                                    # wound in, rising to the middle
        a = i * 0.092
        r = 7.9 - a * 0.56
        ball(m, r * math.cos(a), r * math.sin(a), 3.4 + a * 0.3, 1.45, "soot" if i % 15 < 2 else "rusty" if i % 15 < 8 else "fabric_rust")
    rod(m, (0, 0, 7), (3, 1, 15), 0.75, "steel")
    ball(m, 3.2, 1, 15.6, 1.3, "brass")
    ball(m, -8, -5, 2.4, 1.9, "opt_yellow", h=1.6)
    for y in (7, 9):
        rod(m, (-5, y, 3), (-2, y + 0.4, 3), 1.0, "leaf3")
    return m


def f_clan_roast():
    """Clan roast: a joint black outside and red in, a clan's banner on a
    pike through the top."""
    m = model()
    iron_plate(m, 10.6)
    ball(m, 1, 1.5, 6, 7, "bark2", h=6)
    put(m, (Z < 2) & (R < 8), "gunmetal", only_solid=True)
    put(m, (X < -3.4) & (Z > 2), None)
    face = (X < -2.4) & (X > -3.5) & (Z > 2)
    put(m, face, "fabric_rust", only_solid=True)
    put(m, face & (np.hypot(Y - 1.5, Z - 6) < 3.8), "war_red", only_solid=True)
    put(m, face & (np.hypot(Y - 3, Z - 7) < 1.0), "ivory", only_solid=True)
    put(m, (X > -2) & (np.floor(X + Y) % 4 == 0) & (Z > 5), "rusty", only_solid=True)
    for i in range(2):                                      # slices off the front
        d = np.hypot(Y - 0.5 - i, (X + 7 - i * 1.4) * 1.4)
        put(m, (d < 4) & (Z > 2 + i) & (Z < 3 + i), "war_red" if i else "fabric_rust")
    rod(m, (2, 1.5, 10), (2, 1.5, 22), 0.6, "steel")
    box(m, 1, -4, 16, 2, 1.5, 21, "war_red")
    box(m, 1, -5, 18, 2, -4, 21, "war_red")
    box(m, 0.9, -2.4, 18, 2, -0.4, 20, "atlas_cream")
    for x, y in ((3, -8), (6, -6), (0, -8.6)):
        ball(m, x, y, 3, 1.9, "ochre2")
    return m


def f_coolant_shot():
    """Coolant shot: three glasses of something you shouldn't drink, racked
    in a bent length of pipe rail."""
    m = model()
    box(m, -5, -10, 0, 5, 10, 2, "gunmetal2")
    box(m, -5, -10, 1, 5, 10, 2, "rust")
    put(m, (X < -4) & (Z < 2) & (np.floor((Y + Z) / 2) % 2 == 0), "hazard", only_solid=True)
    for y, c, c2 in ((-6.5, "green_glow_dim", "opt_yellow"), (0, "neon_cyan", "helix_white"), (6.5, "green_glow_dim", "opt_yellow")):
        for z in range(2, 12):
            disc(m, 0, y, 2.5 + 0.07 * z, z, z + 1, "helix_white2" if z in (2, 11) else c)
        put(m, (rad(0, y) < 3.4) & (grain() == 0) & (Z > 3) & (Z < 10), c2, only_solid=True)
        disc(m, 0, y, 2.2, 11, 12, None)
    for y in (-10, 10):
        rod(m, (3.6, y * 0.96, 2), (3.6, y * 0.96, 14), 0.9, "pipe")
    rod(m, (3.6, -9.6, 14), (3.6, 9.6, 14), 0.9, "pipe")
    for y in (-3.2, 3.2):
        ball(m, 3.6, y, 14, 1.5, "brass")
    return m


def f_banner_ale():
    """Banner ale: a horn as long as your arm in an iron stand, a red rag
    tied round it."""
    m = model()
    box(m, -4, -8, 0, 4, 8, 1, "gunmetal2")
    for y in (-3, 3.5):
        for sx in (-1, 1):
            rod(m, (sx * 3.4, y, 0.5), (sx * 2.2, y, 7 + (y > 0) * 2), 0.8, "gunmetal")
    n = 40
    for i in range(n):                                      # the horn, from tip to mouth
        q = i / (n - 1.0)
        a = -2.5 + q * 2.3
        y, z = -1.0 + 9.0 * math.sin(a + 1.2) * 0.98, 13.0 - 7.6 * math.cos(a + 1.2)
        ball(m, 0, y, z, 1.0 + 3.4 * q, "atlas_cream" if (i // 5) % 2 else "ivory")
    y, z = -1.0 + 9.0 * math.sin(1.0) * 0.98, 13.0 - 7.6 * math.cos(1.0)
    disc(m, 0, y + 0.4, 4.6, z + 1, z + 5, "brass")
    disc(m, 0, y + 0.4, 3.8, z + 3, z + 5, "gold")
    for dx, dy, r in ((-2, 1, 2.2), (1.6, 1.4, 2.2), (0, -1.6, 2.4)):
        ball(m, dx, y + 0.4 + dy, z + 5, r, "white", h=1.8)
    put(m, (np.abs(Y + 0.6) < 1.2) & (Z > 2) & (Z < 11) & (np.abs(X) < 4.6) & (m.g != 0) & (Z > 3), "war_red")
    box(m, -4.6, -2, 1, -3.4, 0.6, 7, "war_red")
    return m


# ------------------------------------------------ Vharr: chitin and glow


def chitin_dish(m, r=9.6, lit="red_glow_dim"):
    """A scalloped shell dish with a lit seam."""
    q = r + 0.7 * np.cos(TH * 7)
    put(m, (R < q - 3) & (Z < 1), "st_ink")
    put(m, (R < q) & (Z > 1) & (Z < 3), "st_wine")
    put(m, (R < q - 1.4) & (Z > 2) & (Z < 3), "red_dark")
    put(m, (R > q - 1.0) & (R < q) & (Z > 1) & (Z < 2), lit)


def claws(m, r0, z0, r1, z1, n, start=0.0, mat="st_wine", tip="ivory"):
    for k in range(n):
        a = start + k * math.tau / n
        ca, sa = math.cos(a), math.sin(a)
        rm, zm = max(r0, r1) + 1.0, (z0 + z1) / 2.0
        rod(m, (r0 * ca, r0 * sa, z0), (rm * ca, rm * sa, zm), 1.05, mat)
        rod(m, (rm * ca, rm * sa, zm), (r1 * ca, r1 * sa, z1), 0.8, tip)


def f_resin_nectar():
    """Resin nectar: amber nectar in a cup that was grown, not made, with a
    drip that never quite falls."""
    m = model()
    disc(m, 0, 0, 5, 0, 1, "st_ink")
    claws(m, 5.0, 0.6, 5.2, 9, 3, 0.5, "st_wine", "red_dark")
    for z in range(3, 15):
        r = 6.6 * math.sin(0.55 + (z - 3) * 0.13)
        disc(m, 0, 0, r, z, z + 1, "gold" if z < 12 else "opt_yellow")
    put(m, (R > 3) & (np.sin(TH * 3 + Z * 0.7) > 0.72) & (Z > 3) & (Z < 14), "st_wine", only_solid=True)
    put(m, (R < 6.4) & (Z > 14) & (Z < 16), "st_wine")
    put(m, (R < 5) & (Z > 14) & (Z < 16), None)
    put(m, (R < 5) & (Z > 14) & (Z < 15), "neon_amber")
    rod(m, (-6, 1, 15), (-6.8, 1, 10), 1.0, "neon_amber")
    ball(m, -6.8, 1, 9.4, 1.4, "neon_amber")
    return m


def f_spore_puffs():
    """Spore puffs: pale round puffs, freckled, one open on something
    lit."""
    m = model()
    chitin_dish(m, 9.4, "neon_violet")
    for i, (x, y, z, r) in enumerate(((-4, 4, 5, 3.6), (-4, -4, 5, 3.6), (4, 0, 5.4, 4), (3, 7, 4, 2.4), (3, -7, 4, 2.4), (-0.5, 0, 10, 3.6))):
        ball(m, x, y, z, r, "oru_pale" if i % 2 else "fabric_oat")
        s = ((X - x) ** 2 + (Y - y) ** 2 + (Z - z) ** 2 < r * r)
        put(m, s & (grain(5, 3, 7, 7) == 0) & (Z > z), "umbra_violet", only_solid=True)
        rod(m, (x, y, 2), (x, y, z - r + 1), 1.2, "fabric_oat2")
    put(m, (np.hypot(X + 3.6, (Z - 10)) < 2.6) & (np.abs(Y) < 2.2) & (X < -2.4), None)
    ball(m, -1.6, 0, 10, 2.3, "neon_violet", only_solid=True)
    return m


def f_tendril_soup():
    """Tendril soup: green-lit broth in a shell, the tendrils still curling
    over the side."""
    m = model()
    z = bowl(m, "st_ink2", "st_wine", "st_ink", r=9.2, h=8)
    disc(m, 0, 0, 8, z - 1, z, "st_moss3")
    put(m, (np.sin(R * 1.7) > 0.55) & (R < 7.6) & (Z > z - 1) & (Z < z), "green_glow_dim")
    for k, a in enumerate((2.5, 3.6, 4.6, 0.4, 1.4)):
        ca, sa = math.cos(a), math.sin(a)
        for i in range(34):
            q = i / 33.0
            r = 3 + 6.6 * q
            t = q * 5.0
            zz = z + 5.2 * math.sin(min(t, 3.6) * 0.86) - max(0.0, t - 3.6) * 1.6
            bend = 1.6 * math.sin(q * 4 + k)
            ball(m, r * ca - bend * sa, r * sa + bend * ca, zz, 1.5 - 0.8 * q, "oru_orchid" if i % 5 == 0 else "umbra_violet")
    for x, y in ((0, 0), (-2, 5), (2, -5)):
        ball(m, x, y, z, 1.6, "green_glow")
    return m


def f_charred_carapace():
    """Charred carapace: a shell the size of a helmet, blackened, cracked
    open on white meat."""
    m = model()
    chitin_dish(m, 10.2)
    ball(m, 1, 0, 3, 8.6, "st_ink", h=8.4, only_empty=True)
    ridge = (np.floor((X - 1) / 2.0) % 2 == 0) & (Z > 4)
    put(m, ridge, "st_wine", only_solid=True)
    crack = (np.abs(Y - 1.2 * np.sin(X * 0.9)) < 2.4 - (X + 8) * 0.12) & (Z > 4)
    put(m, crack, "atlas_cream", only_solid=True)
    put(m, crack & (grain(3, 7, 5, 6) == 0), "neon_pink2", only_solid=True)
    put(m, crack & (np.hypot(np.hypot(X - 1, Y), Z - 3) > 7.6), None)
    for sg in (1, -1):
        for x in (-4, 0.5, 5):
            rod(m, (x, sg * 6.5, 4), (x - 1.4, sg * 9.6, 6), 0.95, "st_wine")
            rod(m, (x - 1.4, sg * 9.6, 6), (x - 2.4, sg * 10, 2), 0.7, "red_dark")
    return m


def f_amber_grubs():
    """Amber grubs: five fat grubs set in resin on a thorn stick, lit from
    inside."""
    m = model()
    chitin_dish(m, 9.6, "neon_amber")
    for x, z in ((-4.5, 5), (2.5, 5.4)):
        rod(m, (x, -11, z), (x, 10.5, z + 0.6), 0.7, "bark2")
        for k in range(3):
            yy = -5.6 + k * 5.6
            for s in range(4):
                c = "neon_amber" if (s + k) % 2 == 0 else "gold"
                ball(m, x, yy - 1.9 + s * 1.3, z + 0.9 * math.sin(s * 1.05), 2.5 - 0.25 * abs(s - 1.5), c)
            put(m, (np.abs(X - x) < 0.7) & (np.abs(Y - yy) < 2.4) & (Z > z + 2.0), "rusty", only_solid=True)
            ball(m, x, yy + 2.7, z + 0.6, 1.1, "st_ink")
    leaf(m, 6, 3, 3, 1.0, 5, "st_moss3", "green_glow_dim")
    return m


def f_glow_sap():
    """Glow sap: green light in a tall pod, stoppered with a thorn."""
    m = model()
    disc(m, 0, 0, 5.4, 0, 1, "st_ink")
    claws(m, 4.8, 0.6, 4.4, 7.5, 5, 0.3, "st_ink2", "st_moss3")
    for z in range(2, 17):
        r = 1.6 + 4.0 * math.sin(math.pi * min(1.0, (z - 1) / 17.0) ** 0.8)
        disc(m, 0, 0, r, z, z + 1, "green_glow_dim")
    put(m, (np.sin(TH * 2.5 + Z * 0.35) > 0.88) & (Z > 2) & (Z < 16) & (R > 2), "st_moss2", only_solid=True)
    ball(m, -1, 0.5, 8, 3.2, "opt_yellow", h=4, only_solid=True)
    put(m, (R > 2.6) & (grain(5, 7, 3, 13) == 0) & (Z > 4) & (Z < 15), "helix_white", only_solid=True)
    disc(m, 0, 0, 3, 16, 18, "st_wine")
    rod(m, (0, 0, 17), (0.8, 0.8, 21.5), 1.0, "ivory")
    return m


def f_brood_bitters():
    """Brood bitters: a black flask shaped like an egg case, its three cups
    round it."""
    m = model()
    disc(m, 1, 0, 9.4, 0, 1, "st_ink2")
    put(m, (rad(1, 0) < 9.4) & (rad(1, 0) > 8.4) & (Z < 1), "red_glow_dim")
    ball(m, 2.5, 0, 8, 5, "st_wine", h=8)
    put(m, (Z > 14) & (Z < 16), None)
    put(m, (np.abs(Z - 8 - 1.2 * np.cos(TH * 4)) < 0.7) & (rad(2.5, 0) > 3), "red_glow", only_solid=True)
    put(m, (np.floor(Z) % 4 == 1) & (rad(2.5, 0) > 2.4) & (Z > 2), "st_ink", only_solid=True)
    disc(m, 2.5, 0, 2.2, 14, 18, "st_ink")
    disc(m, 2.5, 0, 2.8, 18, 19, "ivory")
    ball(m, 2.5, 0, 19.8, 1.6, "red_glow")
    for x, y in ((-6, 0), (-3.4, 6), (-3.4, -6)):
        for z in range(1, 6):
            disc(m, x, y, 1.7 + 0.22 * z, z, z + 1, "st_ink")
        disc(m, x, y, 1.9, 5, 6, "red_glow")
    return m


# ------------------------------------------- free ports: gilt and lacquer


def gilt_plate(m, r=10):
    plate(m, r, "war_red", "corv_gold")
    put(m, (R < r - 1) & (R > r - 2) & (Z > 1) & (Z < 2) & (np.floor(TH * 5) % 2 == 0), "gold")


def f_gilded_mocha():
    """Gilded mocha: chocolate in a gold cup, cream piled high and gold leaf
    on that."""
    m = model()
    saucer(m, "war_red", "corv_gold")
    cup(m, 0, 1, 6.2, 2, 11, "gold", "bark2", band="war_red", handle=-1)
    for z, r in ((10, 5), (11, 4.8), (12, 4.2), (13, 3.4), (14, 2.4), (15, 1.4)):
        put(m, (np.hypot(X, Y - 1) < r + 0.5 * np.sin(np.arctan2(Y - 1, X) * 5 + z * 0.9)) & (Z > z) & (Z < z + 1), "white" if z % 2 else "atlas_cream")
    put(m, (grain(3, 5, 7, 8) == 0) & (Z > 11) & (rad(0, 1) < 5), "gold", only_solid=True)
    rod(m, (2, 2, 11), (4, 5, 19), 1.0, "bark2")
    put(m, (Z > 17) & (X > 2), "gold", only_solid=True)
    for x, y in ((-7, 4), (-6.4, 6)):
        box(m, x - 1, y - 1, 2, x + 0.6, y + 0.6, 3.6, "bark2")
    return m


def f_honey_twist():
    """Honey twist: a rope of fried dough plaited in a crown, running with
    honey, nuts on top."""
    m = model()
    gilt_plate(m, 10)
    for s in range(3):
        for i in range(120):
            a = i * math.tau / 120
            w = a * 5 + s * math.tau / 3
            r = 5.6 + 1.7 * math.cos(w)
            ball(m, r * math.cos(a), r * math.sin(a), 4.8 + 1.7 * math.sin(w), 1.55, ("ochre", "rusty", "ochre2")[s])
    put(m, (Z > 6.2) & (np.sin(TH * 7) > 0.1), "neon_amber", only_solid=True)
    put(m, (Z > 7) & (grain(3, 5, 7, 7) == 0), "atlas_cream", only_solid=True)
    disc(m, 0, 0, 3, 2, 3, "neon_amber")
    for a in (2.7, 3.7, 1.2, 5.2):
        put(m, (np.hypot(X - 8.2 * math.cos(a), Y - 8.2 * math.sin(a)) < 1.3) & (Z > 2) & (Z < 4), "neon_amber")
    return m


def f_saffron_noodles():
    """Saffron noodles: gold noodles wound up into a tower, prawns round the
    foot and a red chilli on top."""
    m = model()
    z = bowl(m, "umbra_black", "corv_gold", "corv_gold", r=9.4, h=6)
    disc(m, 0, 0, 8, z - 1, z, "orange2")
    for zz in range(z, z + 9):
        r = 6 - (zz - z) * 0.52
        put(m, (R < r) & (Z > zz) & (Z < zz + 1), "opt_yellow")
        put(m, (R < r) & (np.sin(TH * 3 + zz * 1.6 + R) > 0.35) & (Z > zz) & (Z < zz + 1), "gold")
        put(m, (R < r) & (np.sin(TH * 3 + zz * 1.6 + R) < -0.75) & (Z > zz) & (Z < zz + 1), "ochre2")
    for a in (2.4, 3.6, 4.9, 0.8):                          # prawns, curled
        for i in range(9):
            b = i * 0.42
            x, y = 6.4 * math.cos(a), 6.4 * math.sin(a)
            ball(m, x + 1.9 * math.cos(b + a), y + 1.9 * math.sin(b + a), z + 1, 1.25 - 0.06 * i, "orange" if i % 2 else "atlas_cream")
        box(m, x - 0.8, y - 2.6, z + 0.4, x + 0.8, y - 1.2, z + 2, "war_red", only_empty=True)
    rod(m, (0, 1.4, z + 8.6), (-0.6, -2.4, z + 10.4), 0.9, "war_red")
    rod(m, (0, 1.4, z + 8.6), (0.4, 2.8, z + 10), 0.6, "leaf3")
    return m


def f_lantern_crab():
    """Lantern crab: a red crab, claws up, a lit lantern of roe under its
    lid."""
    m = model()
    gilt_plate(m, 10.4)
    put(m, ((X + 0.5) / 5.2) ** 2 + (Y / 7) ** 2 + ((Z - 5) / 3.2) ** 2 < 1, "war_red")
    put(m, (Z > 6) & (grain(5, 3, 0, 8) == 0) & (R < 6), "orange", only_solid=True)
    disc(m, 0.5, 0, 4.0, 7, 9, "red_dark")                  # the lid cut away over the roe
    ball(m, 0.5, 0, 8.6, 3.2, "neon_amber", h=2.8)
    put(m, (rad(0.5, 0) < 3.2) & (Z > 9) & (grain(3, 5, 7, 4) == 0), "orange", only_solid=True)
    for sg in (1, -1):
        rod(m, (-2.5, sg * 6, 5), (-4, sg * 9, 9), 1.3, "red2")
        ball(m, -4.5, sg * 7.8, 12, 2.7, "war_red", h=3.2)
        put(m, (np.abs(Y - sg * 7.2) < 0.8) & (Z > 12) & (X < -1), None)
        put(m, (Z > 13.6) & (np.abs(X + 4.5) < 3) & (np.abs(Y - sg * 7.8) < 3), "ivory", only_solid=True)
        for x in (0, 2.6, 5):
            rod(m, (x * 0.7, sg * 5.6, 5), (x, sg * 8.6, 7), 0.8, "red2")
            rod(m, (x, sg * 8.6, 7), (x + 0.4, sg * 10, 2.4), 0.7, "red_dark")
        rod(m, (-4.2, sg * 1.8, 7), (-5.2, sg * 2, 9.4), 0.6, "war_red")
        ball(m, -5.2, sg * 2, 10, 1.0, "umbra_black")
    d = rad(6.6, 0)
    put(m, (d < 2.3) & (Z > 2) & (Z < 4), "opt_yellow", only_empty=True)
    return m


def f_spiced_kebab():
    """Spiced kebab: a standing spit of layered meat, carved on one side, a
    flatbread and sauce at its foot."""
    m = model()
    gilt_plate(m, 10)
    for z in range(3, 17):
        a = np.arctan2(Y - 1, X - 2)
        edge = rad(2, 1) < 3.0 + (z - 3) * 0.2 + 0.7 * np.sin(a * 5 + z * 1.9)
        put(m, edge & (Z > z) & (Z < z + 1), "rusty" if z % 2 else "ochre2")
        put(m, edge & (np.sin(a * 4 + z * 2.3) > 0.4) & (Z > z) & (Z < z + 1), "fabric_rust")
    put(m, (X < -1.0) & (np.abs(Y - 1) < 3) & (Z > 4) & (Z < 15), None)
    put(m, (X > -1.0) & (X < 0) & (np.abs(Y - 1) < 3) & (Z > 4) & (Z < 15), "fabric_rust", only_solid=True)
    put(m, (X > -1.0) & (X < 0) & (np.abs(Y - 1) < 3) & (np.floor(Z) % 4 == 0) & (Z > 4) & (Z < 15), "atlas_cream2", only_solid=True)
    for x, y in ((0, 0), (3.6, 0), (1.6, 3.4)):             # onions and a tomato on top
        ball(m, x, y, 17.4, 1.9, "atlas_cream" if x else "war_red")
    rod(m, (2, 1, 2), (2, 1, 22), 0.7, "corv_gold")
    for i in range(3):
        put(m, (np.hypot(X + 6, (Y + 5 - i) * 0.8) < 3.2 - 0.4 * i) & (Z > 2 + i) & (Z < 3 + i), "ochre" if i < 2 else "fabric_oat")
    disc(m, -6, 5.5, 2.4, 2, 4, "corv_gold")
    disc(m, -6, 5.5, 1.5, 3, 4, "neon_red2")
    dots(m, ((-7, -5), (-5, -7), (-6, -4)), 5, "leaf3", 1)
    return m


def die(m, x, y, z, s, pips):
    box(m, x - s, y - s, z, x + s, y + s, z + 2 * s, "ivory")
    for a, b in pips:
        box(m, x - s, y + a, z + s + b, x - s + 1, y + a + 1, z + s + b + 1, "war_red")


def f_gamblers_fizz():
    """Gambler's fizz: pink and gold in a cut glass, two dice for luck."""
    m = model()
    disc(m, 2, 3, 5, 0, 1, "corv_gold")
    for z in range(1, 17):
        r = 4.4 + 0.08 * z
        disc(m, 2, 3, r, z, z + 1, "helix_white2" if z in (1, 16) else "neon_pink" if z < 7 else "neon_pink2" if z < 11 else "neon_amber")
    put(m, (rad(2, 3) > 3.6) & (np.floor(np.arctan2(Y - 3, X - 2) * 10 / math.tau + Z * 0.4) % 4 == 0) & (Z > 2) & (Z < 9), "helix_white", only_solid=True)
    disc(m, 2, 3, 4.6, 16, 17, None)
    ball(m, 1, 2, 16.4, 1.8, "war_red")
    rod(m, (1, 2, 17.6), (2, 3.4, 20.6), 0.6, "leaf2")
    rod(m, (4, 4, 14), (6, 8, 21.5), 0.75, "corv_gold")
    die(m, -6, -2, 0, 2, ((-2, 1), (1, -2)))
    die(m, -4, -7.5, 0, 2, ((-2, 1), (1, -2), (1, 1), (-2, -2)))
    return m


def f_gold_rum():
    """Gold rum: a squat square bottle with a gold stopper and coin seal,
    and a tumbler with one big cube."""
    m = model()
    box(m, -1, -2, 0, 8, 9, 11, "orange2")
    put(m, (X > -1) & (X < 8) & (Y > -2) & (Y < 9) & (Z > 9) & (Z < 11), "ochre", only_solid=True)
    for x in (-1, 7):
        for y in (-2, 8):
            box(m, x, y, 0, x + 1, y + 1, 11, "corv_gold")
    box(m, 0, -1, 11, 7, 8, 13, "orange2")
    disc(m, 3.5, 3.5, 2.2, 13, 16, "orange2")
    disc(m, 3.5, 3.5, 2.8, 15, 17, "corv_gold")
    ball(m, 3.5, 3.5, 18.4, 2.2, "gold")
    d = np.hypot(Y - 3.5, Z - 5.5)
    put(m, (d < 3.4) & (X > -2) & (X < -1), "corv_gold")
    put(m, (d < 2.2) & (X > -2) & (X < -1), "war_red")
    put(m, (d < 1.0) & (X > -2) & (X < -1), "gold")
    for z in range(0, 8):
        disc(m, -5, -6, 4, z, z + 1, "helix_white2" if z in (0, 7) else "orange2" if z < 5 else "helix_white")
    disc(m, -5, -6, 3, 5, 8, None)
    box(m, -7, -8, 4, -3.4, -4.4, 8.6, "helix_white")
    return m


FOODS = {k[2:]: f for k, f in list(globals().items()) if k.startswith("f_")}
MODELS = {"vx_int_food_" + k: (lambda k=k, f=f: F._finish(f(), k)) for k, f in FOODS.items()}


if __name__ == "__main__":
    F.main(MODELS)
