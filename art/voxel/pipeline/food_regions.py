"""Galaxy at Large REGIONAL FOOD: the dishes only one region's kitchens cook
(shop_items.gd REGION_MENU), seven each for the Concord, the Rustbanner
Clans, the Vharr and the free ports, and two for each festival. The rest of the food is food.py, whose
crockery, grid and rules these share.

Run from the repo root:
    python3 art/voxel/pipeline/food_regions.py [names...] [--fast]

vx_int_food_<key>, keys as in godot/src/onfoot/personal.gd FOODS. The food
comes first: one big shape you can name at a glance, warm "f_" colours
(voxlib.py BOOKS "food"), a cut side or a filling showing, a wet highlight,
and only as much plate as it needs. The side you see is -x, +y on your left.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import food as F  # noqa: E402

F.use_grid(F.FOOD_GRID)
from food import R, TH, X, Y, Z, ball, box, disc, model, put, rad, rod  # noqa: E402

RND = np.random.RandomState(3).rand(*X.shape)


def dish(m, mat, rim, r=10.4, well="f_rice"):
    """A shallow plate: the food stands at z = 2."""
    disc(m, 0, 0, r - 3, 0, 1, mat)
    disc(m, 0, 0, r, 1, 2, mat)
    put(m, (R > r - 1.2) & (R < r) & (Z > 1) & (Z < 2), rim)
    disc(m, 0, 0, r - 2.4, 1, 2, well)


def deep(m, mat, rim, fill, r=10, h=7):
    """A round-sided bowl filled to just under its rim. Returns the level."""
    for z in np.arange(0, h, 2 / 3.0):
        q = r * min(1.0, 0.5 + 0.5 * math.sqrt((z + 0.3) / h))
        put(m, (R < q) & (Z > z) & (Z < z + 0.67), mat)
    put(m, (R < r) & (Z > h - 0.8) & (Z < h), rim)
    put(m, (R < r - 1.1) & (Z > h - 0.8), None)
    put(m, (R < r - 1.1) & (Z > h - 1.6) & (Z < h - 0.7), fill)
    return h - 0.7


def path(m, pts, r, mat, r1=None, **kw):
    """A tube along points; mat may be a function of the share along it."""
    n = len(pts)
    for i, p in enumerate(pts):
        q = i / float(max(1, n - 1))
        ball(m, p[0], p[1], p[2], r + ((r1 if r1 is not None else r) - r) * q, mat(q) if callable(mat) else mat, **kw)


def sprinkle(m, sel, mat, share, seed=1):
    """Dust the top faces of a patch: herbs, seeds, sugar."""
    solid = m.g != 0
    top = solid & ~np.concatenate([solid[:, :, 1:], np.zeros_like(solid[:, :, :1])], 2)
    put(m, sel & top & (np.roll(RND, seed * 7, 1) < share), mat)


def gloss(m, x, y, z, r=0.9):
    """A wet highlight on whatever is there."""
    ball(m, x, y, z, r, "f_gloss", only_solid=True)


def wheel(m, x, y, z, r, up="z", rind="f_yolk", flesh="f_butter"):
    """A slice of citrus, lying (up z) or standing to face you (up x)."""
    d, a, h = (rad(x, y), np.arctan2(Y - y, X - x), np.abs(Z - z)) if up == "z" else (np.hypot(Y - y, Z - z), np.arctan2(Z - z, Y - y), np.abs(X - x))
    put(m, (d < r) & (h < 0.55), rind)
    put(m, (d < r - 0.7) & (h < 0.55), "f_rice")
    put(m, (d < r - 1.1) & (d > 0.4) & (h < 0.55) & (np.abs(np.sin(a * 3)) > 0.3), flesh)


def sprig(m, x, y, z, a, n=4):
    for i in range(n):
        q = i / float(n)
        ball(m, x + math.cos(a) * i, y + math.sin(a) * i, z + 1.6 * math.sin(q * 2.4), 1.5 - 0.9 * q, "f_herb" if i % 2 else "f_herb2", h=0.8)


# ------------------------------------------------------------- the Concord


def f_star_cake():
    """Glazed star cake: a layer cake with a slice out of it: sponge, cream
    and berry; white glaze running down, cream stars round the top."""
    m = model()
    dish(m, "corv_navy", "corv_gold", well="corv_navy")
    cut = np.abs(((TH - 2.75 + math.pi) % math.tau) - math.pi) < 0.52
    for z0, z1, c in ((2, 5, "f_crumb"), (5, 6, "f_cream"), (6, 6.7, "f_berry"), (6.7, 10, "f_crumb"), (10, 10.8, "f_cream"), (10.8, 11.4, "f_berry"), (11.4, 13, "f_crumb")):
        put(m, (R < 8.2) & (Z > z0) & (Z < z1), c)
    run = 13.4 - (3.2 + 2.4 * np.sin(TH * 7) + 1.2 * np.sin(TH * 3 + 1))
    put(m, (R < 8.9) & (R > 7.2) & (Z < 13.4) & (Z > run), "f_rice")
    put(m, (R < 8.9) & (Z > 12.6) & (Z < 14), "f_rice")
    put(m, cut & (Z > 2), None)
    for k in range(9):
        a = 2.75 + 0.78 + k * (math.tau - 1.56) / 8
        x, y = 6.6 * math.cos(a), 6.6 * math.sin(a)
        ball(m, x, y, 14.6, 1.7, "f_cream", h=1.8)
        ball(m, x, y, 16.2, 0.9, "f_berry" if k % 2 else "f_yolk")
    a5 = np.abs(((np.arctan2(Y, X - 1) + math.pi / 5) % (math.tau / 5)) - math.pi / 5)
    put(m, (rad(1, 0) < 4.4 - 4.0 * a5) & (Z > 14) & (Z < 15.4), "f_yolk")
    return m


def f_clear_broth():
    """Clear broth: gold soup with prawn dumplings, mushroom, tofu and rings
    of spring onion."""
    m = model()
    z = deep(m, "corv_navy", "corv_gold", "f_broth")
    put(m, (R < 8.9) & (np.sin(R * 1.5 + np.sin(TH * 3)) > 0.6) & (Z > z - 0.9) & (Z < z), "f_honey")
    for x, y, a in ((-4.6, 3.6, 0.4), (-4.4, -3.4, 2.2), (2.6, 5, 1.2)):      # won tons, a pinched frill on each
        ball(m, x, y, z, 2.7, "f_cream", h=2.3)
        ball(m, x - 0.5, y, z + 0.7, 1.7, "f_prawn", h=1.3, only_solid=True)
        for s in (-1, 0, 1):
            ball(m, x + 1.4 * math.cos(a) + s * 0.9, y + 1.2 * s, z + 2.2, 1.0, "f_rice")
    for x, y in ((3.4, -4.6), (0.4, 0.4)):                                       # mushroom halves
        put(m, (rad(x, y) < 2.6) & (X < x + 0.6) & (Z > z - 0.4) & (Z < z + 1.6), "f_crust2")
        put(m, (rad(x, y) < 1.7) & (X < x + 0.6) & (Z > z - 0.4) & (Z < z + 1.7), "f_cream")
        box(m, x, y - 0.8, z - 0.4, x + 2.8, y + 0.8, z + 1.4, "f_cream")
    for x, y in ((-7, 0), (-1.6, 6.8), (-1.8, -6.4), (5.6, 0.8), (-3, 0.2), (5, -1.6)):
        d = rad(x, y)
        put(m, (d < 1.3) & (d > 0.45) & (Z > z - 0.4) & (Z < z + 0.7), "f_herb")
    return m


def f_rice_box():
    """Garden rice box: rice with sesame, a slab of glazed salmon, rolled
    omelette and broccoli, in a lacquer box."""
    m = model()
    box(m, -9, -10.6, 0, 9, 10.6, 5, "corv_navy")
    box(m, -9, -10.6, 4.2, 9, 10.6, 5, "corv_gold")
    box(m, -8.2, -9.8, 1.4, 8.2, 9.8, 5, None)
    put(m, (X > -8.2) & (X < 8.2) & (Y > 0.6) & (Y < 9.8) & (Z > 1.4) & (Z < 5 + 1.3 * np.cos(X / 8) * np.cos((Y - 5) / 4.4)), "f_rice")
    sprinkle(m, (Y > 1) & (Y < 9.4) & (np.abs(X) < 7.6), "f_char", 0.08)
    for i, x in enumerate((-4.8, 0, 4.8)):                                       # salmon laid over the rice
        s = (np.abs(X - x) < 2.1) & (np.abs(Y - 4.8) < 3.9)
        put(m, s & (Z > 5) & (Z < 7.8), "f_carrot")
        put(m, s & (np.floor(Y * 0.75 + X * 0.5) % 2 == 0) & (Z > 7) & (Z < 7.8), "f_fat")
        put(m, (np.abs(X - x) < 2.2) & (np.abs(Y - 4.8) < 0.7) & (Z > 3) & (Z < 8.2), "f_herb2" if i % 2 == 0 else "f_herb2")
    box(m, -8.2, -0.4, 1, 8.2, 0.6, 4.8, "corv_gold")
    for i in range(3):                                                           # omelette, sliced, spiral out
        d = np.hypot(Y + 3 + i * 2.5, Z - 5)
        s = (X > -7.8) & (X < -1.6) & (np.abs(Y + 2.4 + i * 2.6) < 1.15)
        put(m, s & (Z > 1.4) & (Z < 7.6), "f_butter")
        put(m, s & (X < -7.1) & (np.abs(Z - 4.8) < 0.5), "f_crust")
        put(m, s & (Z > 7) & (Z < 7.6), "f_yolk")
    for x, y in ((1.6, -3), (5.6, -3), (3.4, -6.4), (6.6, -7.4), (0.6, -7.6)):   # broccoli
        rod(m, (x, y, 1.6), (x, y, 5), 0.9, "f_mint")
        for k in range(5):
            ball(m, x + 1.2 * math.cos(k * 1.26), y + 1.2 * math.sin(k * 1.26), 6, 1.35, "f_herb2" if k % 2 else "f_herb")
        ball(m, x, y, 7, 1.3, "f_herb")
    return m


def f_reef_fish():
    """Seared reef fish: a whole fish with crisp golden skin and grill marks,
    lemon wheels tucked along it."""
    m = model()
    dish(m, "f_rice", "corv_navy", r=10.8)
    c = -0.5
    w = 4.9 * np.sin(np.clip((Y + 7) / 17.0, 0, 1) ** 0.75 * math.pi) ** 0.7
    body = (Y > -7) & (Y < 10) & ((X - c) ** 2 / np.maximum(w, 0.1) ** 2 + ((Z - 4.6) / 3.0) ** 2 < 1)
    put(m, body, "f_crust")
    put(m, body & (Z > 5.6), "f_crust2")
    put(m, body & (Z < 4.2), "f_cream")
    put(m, body & (np.floor((Y + X * 0.5) / 1.35) % 2 == 0) & (Z > 5.4) & (Y < 4), "f_char")
    tail = (Y < -5.6) & (Y > -10.6) & (np.abs(X - c) < 0.9 + (-5.6 - Y) * 0.95) & (np.abs(X - c) > (-8.2 - Y) * 1.2)
    put(m, tail & (Z > 3.4) & (Z < 5.2), "f_crust")
    put(m, tail & (np.floor(X * 1.2) % 2 == 0) & (Z > 4.4) & (Z < 5.2), "f_toast")
    put(m, body & (np.abs(np.hypot(X - c, Y - 9.6) - 4.6) < 0.5) & (Z > 4), "f_toast")
    ball(m, c - 2.2, 7.4, 6.4, 0.9, "f_choc2")
    rod(m, (c + 2, 1, 7), (c + 4.6, -2, 7.4), 1.0, "f_crust")
    gloss(m, c - 1, 4.8, 7.6, 1.0)
    for y in (3.6, -0.6, -4.8):
        wheel(m, -7.4, y, 2.7, 2.7)
    for y in (-5, 0, 5):
        sprig(m, 6.2, y, 2.6, 1.8, 4)
    return m


def f_herb_cutlet():
    """Herb cutlet: two thick chops, pink inside a green crust, crossed bones
    up, in gravy with small potatoes."""
    m = model()
    dish(m, "f_rice", "corv_navy", r=10.8)
    put(m, (rad(-1, 0) < 7.6 + 0.8 * np.sin(TH * 4)) & (Z > 1.9) & (Z < 2.7), "f_roast")
    for x0, y, z0 in ((1.6, 3.4, 7.0), (-3.6, -1.6, 6.2)):                       # one leaning on the other
        d = np.hypot((Y - y) / 5.2, (Z - z0) / 4.6)
        slab = (np.abs(X - x0) < 2.3) & (Z > 2.2)
        put(m, slab & (d < 1), "f_herb2")
        put(m, slab & (d < 1) & (RND > 0.55), "f_herb")
        put(m, slab & (d < 0.84), "f_roast")
        put(m, slab & (d < 0.74), "f_meat")
        put(m, slab & (d < 0.56), "f_rare")
        put(m, slab & (np.abs(d - 0.79) < 0.06) & (Y > y), "f_fat")
        rod(m, (x0, y + 3, z0 + 3), (x0, y + 5.8, z0 + 10.6), 1.05, "f_rice")
        ball(m, x0, y + 6, z0 + 11, 1.5, "f_rice")
    for x, y in ((-6.6, 7), (4.6, -6.6), (-1, -8.4)):
        ball(m, x, y, 3.8, 2.3, "f_butter", h=2)
        sprinkle(m, rad(x, y) < 2, "f_herb2", 0.2)
    for y in (-4.6, -2.4, 0.2):
        ball(m, -8, y, 2.8, 1.0, "f_tomato")
    return m


def bowl_glass(m, x, y, z0, z1, prof, liquid, foot=None, stem=0):
    """A drink: prof(q) gives the radius up the glass, liquid(q) its colour."""
    if foot:
        disc(m, x, y, foot, 0, 0.9, "helix_white2")
        disc(m, x, y, 1.0, 0.9, stem + 1, "helix_white2")
    for z in np.arange(z0, z1, 2 / 3.0):
        q = (z - z0) / (z1 - z0)
        disc(m, x, y, prof(q), z, z + 0.67, liquid(q))
    put(m, (rad(x, y) < prof(1)) & (rad(x, y) > prof(1) - 0.9) & (Z > z1 - 0.4) & (Z < z1 + 0.8), "helix_white")
    put(m, (rad(x, y) < prof(0.6)) & (np.abs(np.arctan2(Y - y, X - x) - 2.55) < 0.17) & (Z > z0 + 1) & (Z < z1 - 1) & (rad(x, y) > prof(0.6) - 3), "f_gloss", only_solid=True)


def ice(m, x, y, z, s=1.7):
    box(m, x - s, y - s, z - s, x + s, y + s, z + s, "helix_white")
    box(m, x - s + 0.7, y - s + 0.7, z - s, x + s - 0.7, y + s - 0.7, z + s, "f_gloss")


def f_senate_spritz():
    """Senate spritz: a balloon glass of orange fizz, ice at the top and half
    an orange wheel on the rim."""
    m = model()
    bowl_glass(m, 0, 0, 5, 15, lambda q: 3.2 + 4.4 * math.sin(min(1, q * 0.8 + 0.12) * math.pi * 0.62), lambda q: "f_chili" if q < 0.2 else "f_carrot" if q < 0.55 else "f_honey", foot=5, stem=5)
    ice(m, -2.6, 1.4, 14.6)
    ice(m, 1.6, -2.6, 14.4)
    ice(m, 2.4, 2.6, 14.2, 1.4)
    wheel(m, -3.6, -5.6, 15.4, 4.2, "x", "f_carrot", "f_honey")
    rod(m, (1, 3, 13), (3.4, 6, 21), 0.6, "corv_gold")
    ball(m, 0, 4.6, 15.8, 1.4, "f_herb")
    return m


def f_white_vermouth():
    """White vermouth: a wide cone glass with an olive on a stick and a curl
    of lemon."""
    m = model()
    disc(m, 0, 0, 5.4, 0, 0.9, "helix_white2")
    disc(m, 0, 0, 0.9, 0.9, 9, "helix_white2")
    for z in np.arange(8, 16, 2 / 3.0):
        disc(m, 0, 0, 1 + (z - 8) * 1.12, z, z + 0.67, "f_cream" if z > 10 else "f_rice")
    put(m, (R < 9.8) & (R > 8.4) & (Z > 15.6) & (Z < 16.8), "helix_white")
    put(m, (R < 8.4) & (Z > 15) & (Z < 16), "f_butter")
    put(m, (R < 8.4) & (np.sin(R * 1.4) > 0.75) & (Z > 15) & (Z < 16), "f_cream")
    rod(m, (-6, -4, 15.8), (5.4, 6, 19), 0.55, "corv_gold")
    for q in (0.2, 0.46):
        x, y, z = -6 + 11.4 * q, -4 + 10 * q, 15.8 + 3.2 * q
        ball(m, x, y, z + 0.2, 1.9, "f_herb")
        ball(m, x - 1.4, y - 0.8, z + 0.6, 0.8, "f_chili", only_solid=True)
    path(m, [(-7.6 - 0.6 * math.cos(t), 4 + 1.8 * math.sin(t), 16.6 - t * 0.75) for t in np.linspace(0, 9, 40)], 0.8, "f_yolk")
    return m


# ------------------------------------------------------------ the Rustbanner


def f_boiler_tea():
    """Boiler tea: a big dented enamel mug of strong tea, lemon floating in
    it and two biscuits to dunk."""
    m = model()
    c = (1.4, 2.4)
    for z in np.arange(0, 14, 2 / 3.0):
        disc(m, *c, 7.0, z, z + 0.67, "f_sauce")
    put(m, (rad(*c) < 7.4) & (Z > 12.8) & (Z < 14), "f_rice")
    put(m, (rad(*c) < 7) & (Z < 1), "f_rice")
    put(m, (rad(*c) < 6) & (Z > 11.8), None)
    disc(m, *c, 6.1, 11.6, 12.8, "f_crust2")
    put(m, (rad(*c) < 6) & (rad(*c) > 4.9) & (Z > 11.6) & (Z < 12.8), "f_honey")
    wheel(m, 0.2, 3, 12.9, 2.9)
    d = np.hypot(Y + 6.4, Z - 7)
    put(m, (np.abs(X - 1.4) < 1.2) & (d < 4.2) & (d > 2.4), "f_sauce", only_empty=True)
    put(m, (rad(*c) < 7.1) & (rad(*c) > 6.2) & (RND < 0.05), "f_char", only_solid=True)
    for x, y, z in ((-6.6, 5.6, 0), (-6.8, 1.4, 1.8)):
        disc(m, x, y, 3.8, z, z + 1.9, "f_crust")
        put(m, (rad(x, y) < 3) & (Z > z + 1.2) & (Z < z + 1.9), "f_crumb")
        put(m, (rad(x, y) < 2.8) & (np.floor(X) % 2 == 0) & (np.floor(Y) % 2 == 0) & (Z > z + 1.2) & (Z < z + 1.9), "f_toast")
    return m


def f_slab_bread():
    """Slab bread: a crusty round-topped loaf, two slices cut from it and
    butter melting on the first."""
    m = model()
    box(m, -10, -10.6, 0, 9, 10.6, 1.4, "wood_warm")
    put(m, (np.floor(X / 2) % 2 == 0) & (Z < 1.4), "wood_warm2", only_solid=True)

    def slab(x0, x1, y0, y1, lift=0.0):
        """The loaf's outline seen from the front (y, z), from x0 to x1."""
        q = (Z - 1.4 - lift)
        yc, hw = (y0 + y1) / 2, (y1 - y0) / 2
        top = 8.2 + 3.2 * np.sqrt(np.clip(1 - ((Y - yc) / (hw + 0.6)) ** 2, 0, 1))
        hwz = hw + 0.7 * (q > 6)
        o = (np.abs(Y - yc) < hwz) & (q > 0) & (q < top) & (X > x0) & (X < x1)
        i = (np.abs(Y - yc) < hwz - 1.1) & (q > 0.9) & (q < top - 1.2) & (X > x0) & (X < x1)
        return o, i
    o, i = slab(-1, 8.6, -7, 7)
    put(m, o, "f_crust2")
    put(m, o & (Z > 9.4), "f_crust")
    put(m, o & (np.floor((X + 0.5) / 1.6) % 2 == 0) & (Z > 11.6) & (np.abs(Y) < 4), "f_crumb")
    put(m, i & (X < 0.4), "f_crumb")
    put(m, i & (X < 0.4) & (RND < 0.14), "f_cream2")
    # a slice fallen forward: the outline laid flat
    yc = 0.5
    e = np.abs(Y - yc) < 6.4
    lay = e & (X > -9.6) & (X < -2.2) & (Z > 1.4) & (Z < 3.8)
    put(m, lay, "f_crust2")
    put(m, e & (np.abs(Y - yc) < 5.3) & (X > -8.6) & (X < -2.2) & (Z > 2.6) & (Z < 3.8), "f_crumb")
    put(m, (np.hypot((X + 5.6) / 2.7, (Y - 1) / 3.8) < 1 + 0.16 * np.sin(TH * 9)) & (Z > 3) & (Z < 4.4), "f_butter")
    box(m, -6.8, -0.6, 4.4, -4.4, 2.6, 6, "f_butter")
    gloss(m, -6.4, 2, 5.8, 0.8)
    sprinkle(m, (X > -1) & (Z > 11), "f_rice", 0.10)
    return m


def f_bolt_dumplings():
    """Bolt dumplings: a fan of pan-fried dumplings, pleated along the top
    and crisp underneath, chilli oil and spring onion over them."""
    m = model()
    disc(m, 0, 0, 10.6, 0, 1.4, "gunmetal2")
    put(m, (R < 10.6) & (R > 9.4) & (Z < 2.2), "gunmetal")
    put(m, (R < 8.4 + 0.6 * np.sin(TH * 5)) & (Z > 1.4) & (Z < 2.1), "f_sauce")
    for k, (x, y, a) in enumerate(((-4.4, 5.6, 0.5), (-5.2, 0, 0.0), (-4.4, -5.6, -0.5), (3, 4.4, 0.35), (3, -3.2, -0.25))):
        ca, sa = math.cos(a), math.sin(a)
        u, v = (X - x) * ca + (Y - y) * sa, -(X - x) * sa + (Y - y) * ca          # u across, v along
        b = (v / 3.6) ** 2 + ((u - 0.12 * v * v + 0.4) / 2.7) ** 2 + ((Z - 3.6) / 2.9) ** 2 < 1
        put(m, b & (Z > 1.6), "f_cream")
        put(m, b & (Z > 1.6) & (Z < 4.6), "f_crust")
        put(m, b & (Z > 1.6) & (Z < 3.2), "f_crust2")
        ridge = (np.abs(v) < 3.8) & (np.abs(u - 0.12 * v * v + 0.4) < 0.75) & (Z > 4.4) & (Z < 7.4 - 0.16 * v * v)
        put(m, ridge, "f_cream2")
        put(m, ridge & (np.floor(v * 1.1) % 2 == 0), "f_rice")
        gloss(m, x - 1.7, y + 1, 5.2, 0.8)
    for x, y in ((-1, 2.4), (-1.4, -3), (6.6, 0.6), (-8, 3), (-8, -3.2), (6, 7), (6.4, -6)):
        put(m, (rad(x, y) < 1.1) & (rad(x, y) > 0.3) & (Z > 2) & (Z < 3), "f_herb")
    return m


def f_furnace_sausage():
    """Furnace sausage: three fat sausages with grill marks on a heap of
    mash, mustard squeezed down each."""
    m = model()
    disc(m, 0, 0, 10.6, 0, 1.4, "gunmetal2")
    put(m, (R < 10.6) & (R > 9.4) & (Z < 2.2), "gunmetal")
    put(m, (R < 9 + 0.5 * np.sin(TH * 6)) & (Z > 1.4) & (Z < 2.2), "f_roast")
    ball(m, 1.6, 0, 2, 8, "f_cream", h=5.4)
    put(m, (Z < 1.4) & (R < 9), "gunmetal2", only_solid=True)
    for k, x in enumerate((-5.6, -0.4, 4.6)):
        z = (4.4, 7.6, 7.2)[k]
        pts = [(x - 0.05 * (y ** 2) * 0.35, y, z + 0.018 * y * y) for y in np.linspace(-6.8, 6.8, 40)]
        path(m, pts, 2.35, "f_meat")
        put(m, (np.abs(X - x) < 3.4) & (np.floor((Y + X * 0.6) / 1.4) % 2 == 0) & (Z > z + 1.1) & (m.g == F.M["f_meat"]), "f_char")
        for s in (-1, 1):
            ball(m, pts[0][0], s * 8.6, z + 1.1, 1.0, "f_roast")
        path(m, [(x + 0.9 * math.sin(y * 1.5) - 0.2, y, z + 2.5) for y in np.linspace(-5.6, 5.6, 50)], 0.75, "f_butter")
    sprinkle(m, (Z > 3), "f_herb", 0.03)
    for y in (-7, 7.4):
        ball(m, -7, y, 3, 1.5, "f_herb")
    return m


def f_clan_roast():
    """Clan roast: the whole joint on its bone, glazed and scored, a slice cut
    away to show it pink, roast potatoes round it."""
    m = model()
    box(m, -9.6, -10.8, 0, 9.6, 10.8, 1.4, "wood_warm2")
    box(m, -9, -10.4, 1, 9, 10.4, 1.8, "wood_warm")
    j = (X / 6.8) ** 2 + ((Y - 0.6) / 7.8) ** 2 + ((Z - 8) / 6.4) ** 2 < 1
    put(m, j & (Z > 1.8), "f_meat")
    put(m, j & (Z > 1.8) & (Z < 6), "f_roast")
    score = (np.abs(((X + Y) / 3.2) % 1 - 0.5) > 0.36) | (np.abs(((X - Y) / 3.2) % 1 - 0.5) > 0.36)
    put(m, j & score & (Z > 7), "f_toast")
    put(m, j & ~score & (Z > 11.6), "f_crust2")
    # the cut end, toward you on the right
    cut = (Y < -3.4) & (Z > 1.8)
    put(m, cut, None)
    d = np.hypot(X / 6.4, (Z - 8) / 6.0)
    face = (Y > -3.4) & (Y < -2.6) & (Z > 1.8)
    for r, c in ((1.0, "f_roast"), (0.84, "f_meat"), (0.68, "f_rare")):
        put(m, face & (d < r), c, only_solid=True)
    put(m, face & (np.abs(d - 0.76) < 0.05), "f_fat", only_solid=True)
    put(m, face & (d < 0.24), "f_rice", only_solid=True)
    for i, y in enumerate((-6, -8.4)):                                       # slices leaning over
        s = (np.abs(Y - y + (Z - 2) * 0.12) < 0.75) & (Z > 1.8)
        dd = np.hypot((X + 0.6) / 5.4, (Z - 5.6 + i) / 4.8)
        for r, c in ((1.0, "f_roast"), (0.84, "f_meat"), (0.68, "f_rare")):
            put(m, s & (dd < r), c)
    rod(m, (0, 6, 9), (0, 10.4, 12), 1.5, "f_rice")
    for x in (-1.3, 1.3):
        ball(m, x, 10, 13, 1.6, "f_rice")
    gloss(m, -4, 1.4, 12.6, 1.1)
    gloss(m, -5.4, 3.4, 10.4, 0.8)
    for x, y in ((-8, 4), (-7.8, 7.6), (-8, 0.4)):
        ball(m, x, y, 3.2, 1.9, "f_crust")
        put(m, (rad(x, y) < 1.3) & (Z > 4.2), "f_butter", only_solid=True)
    sprig(m, -7.6, -2.6, 2.4, -1.0, 4)
    return m


def f_coolant_shot():
    """Coolant shot: three shot glasses, layered blue to mint like something
    out of an engine, a lime wedge on each."""
    m = model()
    box(m, -4.6, -10.6, 0, 4.6, 10.6, 1.6, "wood_warm2")
    for k, y in enumerate((-7, 0, 7)):
        cs = (("neon_cyan2", "neon_cyan", "f_mint"), ("f_herb2", "f_herb", "f_butter"), ("f_berry2", "f_berry", "f_carrot"))[k]
        for z in np.arange(1.6, 12.4, 2 / 3.0):
            q = (z - 1.6) / 10.8
            disc(m, 0, y, 2.5 + 0.7 * q, z, z + 0.67, "helix_white2" if q < 0.1 else cs[min(2, int((q - 0.1) * 3.4))])
        put(m, (rad(0, y) < 3.4) & (rad(0, y) > 2.5) & (Z > 12) & (Z < 13.2), "f_gloss")
        put(m, (X < -1.8) & (np.abs(Y - y - 1.1) < 0.4) & (Z > 3) & (Z < 11), "f_gloss", only_solid=True)
        d = np.hypot(Y - y + 1.6, Z - 13)
        w = (np.abs(X + 1) < 0.7) & (Z > 12.6)
        put(m, w & (d < 3.2), "f_herb2")
        put(m, w & (d < 2.5), "f_herb")
        put(m, w & (d < 2.1) & (np.abs(np.sin(np.arctan2(Z - 13, Y - y + 1.6) * 3)) < 0.25), "f_mint")
    return m


def f_banner_ale():
    """Banner ale: a heavy glass stein of amber ale, the foam over the top
    and running down."""
    m = model()
    c = (0, 1.4)
    for z in np.arange(0, 15, 2 / 3.0):
        disc(m, *c, 7.2 if 1 < z < 13.6 else 7.6, z, z + 0.67, "helix_white2" if z < 1.4 else "f_crust2" if z < 5 else "f_honey" if z < 11 else "f_yolk")
    a = np.arctan2(Y - 1.4, X)
    put(m, (rad(*c) > 6.4) & (np.floor(a * 14 / math.tau) % 2 == 0) & (np.abs(((a * 14 / math.tau) % 1) - 0.5) < 0.22) & (Z > 2) & (Z < 12), "f_butter", only_solid=True)
    put(m, (rad(*c) > 6) & (RND < 0.05) & (Z > 2) & (Z < 13), "f_gloss", only_solid=True)
    d = np.maximum(np.abs(Y + 8.2) - 0.4, np.abs(Z - 7.4) - 2.6)
    put(m, (np.abs(X) < 1.4) & (d < 2.6) & (d > 0.9), "helix_white2", only_empty=True)
    for x, y, r in ((0, 1.4, 5.6), (-4.4, 4, 3.6), (-4.6, -1, 3.6), (0, 6.4, 3.4), (1, -3.6, 3.4), (4.4, 2, 3.8)):
        ball(m, x, y, 15.4, r, "f_rice", h=3.2)
    for x, y, r in ((-2, 2.8, 3.4), (1.6, 0.4, 3)):
        ball(m, x, y, 17.6, r, "f_cream", h=2)
    for y, z in ((5, 7), (4, 9.4), (-1.4, 10), (-2.6, 8.4), (1.2, 11)):
        put(m, (X < -3) & (rad(*c) < 8.2) & (np.abs(Y - y) < 0.8) & (Z > z) & (Z < 15), "f_rice")
        put(m, (X < -3) & (rad(*c) < 8.4) & (np.hypot(Y - y, Z - z) < 1.1), "f_rice")
    return m


# --------------------------------------------------------------- the Vharr


def shell(m, r=10.4):
    """The Vharr's plate: a dark scalloped shell with a lit lip."""
    q = r - 0.6 + 0.6 * np.cos(TH * 8)
    put(m, (R < q - 3) & (Z < 1), "st_ink2")
    put(m, (R < q) & (Z > 1) & (Z < 2), "st_wine")
    put(m, (R > q - 0.9) & (R < q) & (Z > 1) & (Z < 2.2), "red_glow_dim")


def f_resin_nectar():
    """Resin nectar: a cup brimming with amber syrup, running down the side,
    a piece of comb standing in it."""
    m = model()
    for z in np.arange(0, 12.6, 2 / 3.0):
        r = 4.4 + 3.6 * math.sin(min(1, z / 12.0) * 1.6)
        disc(m, 0, 0, r, z, z + 0.67, "st_wine")
    put(m, (np.floor(TH * 10 / math.tau) % 2 == 0) & (Z < 11), "red2", only_solid=True)
    put(m, (R < 8.2) & (Z > 11.4) & (Z < 13), "f_toast")
    disc(m, 0, 0, 7.2, 12, 13.2, "f_honey")
    put(m, (R < 6.4) & (np.sin(R * 1.6 - TH) > 0.5) & (Z > 12) & (Z < 13.2), "f_yolk")
    for a, z in ((2.9, 4), (3.5, 7.4), (2.3, 8), (4.2, 9)):
        x, y = 7.9 * math.cos(a), 7.9 * math.sin(a)
        rod(m, (x, y, z), (x * 0.96, y * 0.96, 13), 1.0, "f_honey")
        ball(m, x, y, z, 1.5, "f_honey")
        gloss(m, x - 0.8, y + 0.4, z + 0.4, 0.6)
    u, v = Y - 1, Z - 15                                                    # the comb, standing
    comb = (np.abs(X - 2.4) < 1.5) & (np.abs(u) < 5.2 - np.abs(v) * 0.25) & (Z > 12) & (Z < 20.6)
    put(m, comb, "f_yolk")
    cell = np.hypot(((u + 1.4 * (np.floor(v / 2.4) % 2)) % 2.8) - 1.4, (v % 2.4) - 1.2) < 0.85
    put(m, comb & cell & (X < 1.7), "f_crust2")
    gloss(m, -4, 3, 12.8, 1.2)
    return m


def f_spore_puffs():
    """Spore puffs: soft violet buns like toadstools, cream showing in the
    bitten one, sugar on top."""
    m = model()
    shell(m)
    for i, (x, y, z, r) in enumerate(((4, 5, 5.4, 4), (4.4, -4.4, 5.4, 4), (-4, 0.2, 6, 4.8), (-3.6, 7, 4, 3), (-3.6, -7, 4, 3))):
        rod(m, (x, y, 2), (x, y, z), r * 0.52, "f_cream")
        cap = ((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - z) / (r * 0.95)) ** 2 < 1
        put(m, cap & (Z > z - 0.7), "f_ube")
        put(m, cap & (Z > z - 0.7) & (Z < z + 0.2), "f_cream2")
        for k in range(5):
            a = k * 1.26 + i
            ball(m, x + r * 0.62 * math.cos(a), y + r * 0.62 * math.sin(a), z + r * 0.72, r * 0.2, "f_rice")
        ball(m, x, y, z + r * 0.92, r * 0.24, "f_rice")
        gloss(m, x - r * 0.55, y + r * 0.35, z + r * 0.62, 0.8)
    bite = (np.hypot(Y + 1.2, Z - 8.4) < 3) & (X < -5.6)
    put(m, bite, None)
    put(m, (np.hypot(Y + 1.2, Z - 8.4) < 3.4) & (X < -4.8) & (X > -5.8), "f_crumb", only_solid=True)
    put(m, (np.hypot(Y + 1.2, Z - 7.8) < 2.0) & (X < -4.8) & (X > -6.6), "f_berry")
    return m


def f_tendril_soup():
    """Tendril soup: a bowl of thick noodles in red broth, three curled
    tentacles lying in it, suckers up."""
    m = model()
    z = deep(m, "st_wine", "f_char", "f_sauce", r=10.4, h=7)
    w = np.sin(X * 1.5 + np.sin(Y * 0.9) * 2) + np.sin(Y * 1.2 + X * 0.6)
    ball(m, 2.4, 0, z - 1, 6.2, "f_noodle", h=2.6)
    put(m, (R < 9) & (w > 0.3) & (Z > z - 1) & (Z < z + 2) & (m.g != 0), "f_cream")
    for k, (x, y, a0, sg) in enumerate(((-3.4, 4.6, 0.3, 1), (-3.8, -3.6, -0.4, -1), (4, 0.4, 2.0, 1))):
        pts = []
        for t in np.linspace(0, 6.0, 60):                                   # each a coil, tip in the middle and up
            r = 4.4 * (1 - t / 7.4)
            pts.append((x + r * math.cos(a0 + sg * t), y + r * math.sin(a0 + sg * t), z + 0.4 + 0.24 * t * t))
        path(m, pts, 1.9, "f_berry", 0.8)
        path(m, [(p[0] - 0.7, p[1], p[2] + 0.9) for p in pts], 0.8, "f_prawn", 0.4)
        for p in pts[3::5]:
            ball(m, p[0] - 0.9, p[1], p[2] + 1.2, 0.75, "f_prawn2")
    for x, y in ((-7.6, 0.6), (0, -8), (0.4, 8), (7.4, 4), (7, -4.4)):
        put(m, (rad(x, y) < 1.2) & (rad(x, y) > 0.4) & (Z > z - 0.4) & (Z < z + 0.8), "f_herb")
    return m


def f_charred_carapace():
    """Charred carapace: a tail split down its shell and grilled, the white
    meat lifted out, butter and herbs on it, lemon by the side."""
    m = model()
    shell(m, 10.9)
    s = np.clip((Y + 7.6) / 15.4, 0, 1)
    w = 5.4 * (0.62 + 0.38 * s)
    on = (Y > -6) & (Y < 9)
    sh = on & (((X - 0.4) / w) ** 2 + ((Z - 3.6) / 3.6) ** 2 < 1) & (Z > 1.9)
    put(m, sh, "f_sauce")
    put(m, sh & (np.floor(Y / 1.5) % 2 == 0), "f_tomato")
    put(m, sh & (np.floor(Y / 1.5) % 2 == 0) & (np.abs(X - 0.4) > w - 1.4), "f_char")
    meat = (Y > -5) & (Y < 8.4) & (((X - 0.4) / (w - 1.3)) ** 2 + ((Z - 6.2) / (3.4 + 0.7 * np.sin(Y * 1.5))) ** 2 < 1) & (Z > 4.4)
    put(m, meat, "f_prawn2")
    put(m, meat & (np.sin(Y * 1.5) < -0.55), "f_prawn")
    put(m, meat & (np.floor((Y + X) / 1.7) % 3 == 0) & (Z > 8.4), "f_crust2")
    put(m, meat & (np.abs(X - 0.4 - np.sin(Y)) < 1.2) & (Z > 8.4), "f_butter")
    for k in range(5):                                                       # the tail fan
        a = -math.pi / 2 + (k - 2) * 0.42
        path(m, [(0.4 + t * math.cos(a), -5.4 + t * math.sin(a), 3) for t in np.linspace(0, 5, 14)], 0.9, "f_sauce" if k % 2 else "f_tomato", 1.5, h=1.0)
    sprinkle(m, meat, "f_herb", 0.10)
    gloss(m, -1.6, 3.8, 9.4, 0.9)
    gloss(m, -1.4, -1.4, 8.6, 0.8)
    wheel(m, -7.8, 1.6, 2.8, 2.7)
    wheel(m, -7.6, -3.6, 2.8, 2.7)
    return m


def f_amber_grubs():
    """Amber grubs: plump and sticky on two skewers, glazed like sweet
    chicken, seeds and green onion over them."""
    m = model()
    shell(m, 10.9)
    for x, z in ((-4.4, 4.8), (3, 5.4)):
        rod(m, (x, -10.9, z), (x, 10.9, z), 0.65, "f_cream2")
        for k, y in enumerate((-5.6, 0, 5.6)):
            for s in range(4):                                               # a fat curled body in rolls
                yy = y - 2.1 + s * 1.4
                ball(m, x, yy, z + 0.4 * math.sin(s * 1.05), 2.9 - 0.35 * abs(s - 1.5), "f_honey" if s % 2 else "f_crust")
            put(m, (np.abs(X - x) < 3) & (np.abs(Y - y) < 2.6) & (Z < z - 1), "f_crust2", only_solid=True)
            put(m, (np.abs(X - x - 0.4) < 1.0) & (np.abs(Y - y) < 2.2) & (Z > z + 2.2), "f_toast", only_solid=True)
            gloss(m, x - 1.7, y + 0.9, z + 2, 0.75)
            gloss(m, x - 1.8, y - 0.9, z + 1.8, 0.5)
    sprinkle(m, (Z > 6), "f_rice", 0.10, 2)
    sprinkle(m, (Z > 6), "f_herb", 0.06, 5)
    put(m, (rad(-0.8, 0) < 3 + np.sin(TH * 3)) & (Z > 1.9) & (Z < 2.7), "f_crust2", only_empty=True)
    return m


def f_glow_sap():
    """Glow sap: a tall curved glass of green nectar, bright at the bottom,
    crushed ice, a leaf and a berry on top."""
    m = model()
    bowl_glass(m, 0, 0, 3, 16, lambda q: 3.2 + 2.0 * math.sin(q * 5.2 + 0.6) * (1 - q * 0.4) + 2.4 * q, lambda q: "st_acid" if q < 0.38 else "f_herb" if q < 0.62 else "f_mint", foot=4.6, stem=2)
    for x, y in ((-2.6, 1.6), (0.6, -2.6), (2.2, 1.6), (-0.6, 3.6)):
        ice(m, x, y, 16.2, 1.25)
    for a in (0.6, 1.7, 2.7):
        path(m, [(0.8 + t * math.cos(a), 0.6 + t * math.sin(a), 16.6 + 3.2 * math.sin(t * 0.5)) for t in np.linspace(0, 5, 16)], 1.3, "f_herb2", 0.5, h=0.9)
    ball(m, -2.2, -1.2, 18.2, 1.8, "f_berry")
    gloss(m, -3.4, -0.8, 19, 0.7)
    rod(m, (2, -2, 14), (4.4, -5.2, 21.6), 0.8, "f_chili")
    return m


def f_brood_bitters():
    """Brood bitters: a dark red coupe with a sugared rim, three berries on a
    thorn across it."""
    m = model()
    disc(m, 0, 0, 5.2, 0, 0.9, "st_wine")
    disc(m, 0, 0, 1.1, 0.9, 7, "st_wine")
    for z in np.arange(7, 14, 2 / 3.0):
        q = (z - 7) / 7
        disc(m, 0, 0, 2 + 6.8 * math.sin(min(1, q * 0.9 + 0.1) * math.pi / 2), z, z + 0.67, "f_berry2" if q < 0.45 else "f_berry")
    put(m, (R < 9.4) & (R > 7.8) & (Z > 13.4) & (Z < 15), "f_rice")
    put(m, (R < 9.4) & (R > 7.8) & (Z > 13.4) & (Z < 15) & (RND < 0.3), "f_gloss")
    put(m, (R < 7.9) & (Z > 13) & (Z < 14.2), "f_sauce")
    put(m, (R < 7.9) & (np.sin(R * 1.7 + TH) > 0.7) & (Z > 13) & (Z < 14.2), "f_chili")
    rod(m, (-1, -9.6, 15.6), (-1, 9.8, 16.4), 0.55, "f_cream2")
    for y, c in ((-3.6, "f_berry"), (0.2, "f_chili"), (4, "f_berry")):
        for k in range(7):                                                   # each a cluster, like a raspberry
            a = k * 1.05
            ball(m, -1 + 1.2 * math.cos(a), y + 1.2 * math.sin(a), 16.2 + (k % 2) * 0.7, 1.05, c if k % 2 else "f_tomato")
        gloss(m, -2.4, y + 0.6, 17.2, 0.6)
    gloss(m, -7, 2, 10.6, 1.0)
    return m


# ------------------------------------------------------------ the free ports


def f_gilded_mocha():
    """Gilded mocha: chocolate under a swirl of cream, sauce run over it, a
    rolled wafer and gold dust."""
    m = model()
    disc(m, 0, 0, 10, 0, 1.4, "f_sauce")
    put(m, (R < 10) & (R > 8.8) & (Z < 1.4), "f_yolk")
    for z in np.arange(1.4, 11, 2 / 3.0):
        disc(m, 0.6, 0.8, 5 + 2.2 * math.sin(min(1, (z - 1) / 8.0) * 1.5), z, z + 0.67, "f_sauce")
    c = rad(0.6, 0.8)
    put(m, (c < 7.6) & (Z > 9.8) & (Z < 11.2), "f_yolk")
    disc(m, 0.6, 0.8, 6.2, 10, 11.4, "f_choc")
    d = np.hypot(Y + 7.4, Z - 6.4)
    put(m, (np.abs(X - 0.6) < 1.1) & (d < 3.6) & (d > 2), "f_yolk", only_empty=True)
    a = np.arctan2(Y - 0.8, X - 0.6)
    for z in np.arange(11, 19.4, 2 / 3.0):                                   # soft-serve swirl
        q = (z - 11) / 8.4
        rr = 5.6 * (1 - q) ** 0.75 + 0.55 * np.sin(a - z * 1.9) + 0.3
        put(m, (c < rr) & (Z > z) & (Z < z + 0.67), "f_rice")
        put(m, (c < rr) & (np.sin(a - z * 1.9) < -0.3) & (Z > z) & (Z < z + 0.67), "f_cream")
    top = (Z > 12) & (c > 1) & (np.abs(np.sin(a * 2 + Z * 0.25)) < 0.24)
    put(m, top & (m.g != 0) & ((m.g == F.M["f_rice"]) | (m.g == F.M["f_cream"])), "f_choc")
    rod(m, (3, 3.4, 11), (5, 6.6, 20.4), 1.1, "f_crust")
    put(m, (X > 2) & (Y > 2) & (np.floor(Z * 0.8 + Y * 0.5) % 2 == 0) & (Z > 14) & (m.g == F.M["f_crust"]), "f_toast")
    sprinkle(m, (Z > 12), "f_yolk", 0.12)
    for x, y in ((-7.4, 3.4), (-6.8, 6)):
        ball(m, x, y, 2.4, 1.3, "f_choc")
    return m


def f_honey_twist():
    """Honey twist: a fat golden pretzel, shining with honey, with coarse
    sugar on it."""
    m = model()
    disc(m, 0, 0, 9, 0, 0.8, "f_sauce")
    put(m, (R < 10.6) & (Z > 0.6) & (Z < 1.6), "f_sauce")
    put(m, (R < 10.6) & (R > 9.6) & (Z > 0.6) & (Z < 1.6), "f_yolk")
    pts = []                                                                 # one rope, arms crossing in the middle
    for t in np.linspace(0, 1, 170):
        a = math.pi * (-0.5 + 2 * t)
        if t < 0.2:
            q = t / 0.2
            x, y, z = -6.8 + 7.8 * q, 4.6 - 5.4 * q, 6 - 0.4 * q
        elif t > 0.8:
            q = (1 - t) / 0.2
            x, y, z = -6.8 + 7.8 * q, -4.6 + 5.4 * q, 4.4
        else:
            q = (t - 0.2) / 0.6
            b = -0.9 + q * 1.8                                               # the big loop behind
            y = -8.0 * math.sin(b * math.pi * 0.62) * (0.9 + 0.1 * math.cos(b * 3))
            x = -1.2 + 7.8 * math.cos(b * math.pi * 0.62)
            z = 4.2
            y = y if abs(b) < 0.75 else y
        pts.append((x, y, z))
    path(m, pts, 2.15, "f_crust")
    lit = m.g == F.M["f_crust"]
    put(m, lit & (Z < 3.6), "f_crust2")
    put(m, lit & (Z > 5.2), "f_honey")
    put(m, lit & (Z > 5.6) & (np.sin(X * 0.9) * np.sin(Y * 0.8) > 0.35), "f_crust2")
    sprinkle(m, Z > 4.8, "f_gloss", 0.13)
    for x, y in ((-8.4, 0), (-1, 0.4), (8.4, 4.8)):
        put(m, (rad(x, y) < 1.7) & (Z > 1.4) & (Z < 2.4), "f_honey", only_empty=True)
    return m


def f_saffron_noodles():
    """Saffron noodles: a high nest of yellow noodles with three curled
    prawns, peas, chilli and lemon."""
    m = model()
    z = deep(m, "f_char", "f_yolk", "f_broth", r=10.4, h=6)
    ball(m, 0.6, 0, z - 1, 8, "f_noodle", h=7)
    put(m, (Z < z - 0.9) & (m.g == F.M["f_noodle"]), "f_char")
    a = TH
    strand = np.sin(np.hypot(X - 0.6, Y) * 2.6 + a * 2 + Z * 0.8)
    n = (m.g == F.M["f_noodle"]) & (Z > z - 0.9)
    put(m, n & (strand > 0.45), "f_butter")
    put(m, n & (strand < -0.6), "f_honey")
    for x, y, zz, a0 in ((-5, 3.4, z + 3.2, 0.6), (-5, -3.4, z + 3.2, 2.4), (1.4, 0, z + 6.6, 1.4)):
        pts = [(x + 2.2 * math.cos(a0 + t), y + 2.2 * math.sin(a0 + t), zz + 0.4 * math.sin(t)) for t in np.linspace(0, 4.4, 34)]
        path(m, pts, 1.65, lambda q: "f_prawn" if int(q * 9) % 2 else "f_prawn2", 0.9)
        ball(m, pts[-1][0], pts[-1][1], zz + 0.4, 1.3, "f_chili", h=0.9)
        gloss(m, pts[8][0] - 0.6, pts[8][1], zz + 1.5, 0.6)
    for x, y in ((-3.6, 0), (-7, 0.6), (-1.6, 5.8), (-1.6, -5.6), (4, 5), (4.6, -4.4), (-6.8, 6), (-6.8, -6)):
        hh = np.nonzero((m.g != 0)[int((x + 11) * 1.5), int((y + 11) * 1.5)])[0]
        ball(m, x, y, (hh[-1] + 1) / 1.5, 0.95, "f_herb")
    d = np.hypot(Y - 6.8, Z - z - 1.6)
    put(m, (d < 3.4) & (np.abs(X - 5.4) < 1) & (Z > z), "f_yolk")
    put(m, (d < 2.6) & (np.abs(X - 5.4) < 1.1) & (Z > z), "f_butter")
    return m


def f_lantern_crab():
    """Lantern crab: a big red crab, claws up, cracked open over golden roe,
    with lemon."""
    m = model()
    dish(m, "f_rice", "f_yolk", r=10.8)
    b = ((X - 1) / 5.6) ** 2 + (Y / 7.0) ** 2 + ((Z - 5.6) / 3.6) ** 2 < 1
    put(m, b & (Z > 2), "f_chili")
    put(m, b & (Z > 2) & (Z < 4.6), "f_prawn2")
    put(m, b & (Z > 7) & (RND < 0.08), "f_carrot")
    put(m, b & (np.hypot((X - 1.4) / 3.0, Y / 4.2) < 1) & (Z > 7.4), None)
    put(m, (np.hypot((X - 1.4) / 3.0, Y / 4.2) < 1) & (Z > 6) & (Z < 8.2), "f_yolk")
    put(m, (np.hypot((X - 1.4) / 3.0, Y / 4.2) < 1) & (Z > 7) & (Z < 8.9) & (RND < 0.42), "f_honey")
    for sg in (1, -1):
        path(m, [(-3.4, sg * 5, 5), (-5, sg * 7.4, 5.6), (-6, sg * 8.4, 7)], 1.7, "f_tomato")
        # the claw: a fat palm and two fingers with a gap
        ball(m, -6, sg * 7.8, 10, 2.9, "f_chili", h=3.6)
        rod(m, (-6, sg * 9.4, 12), (-6, sg * 8.2, 16.8), 1.25, "f_chili")
        rod(m, (-6, sg * 6.2, 12), (-6, sg * 5.6, 15.6), 1.1, "f_chili")
        put(m, (Z > 14.6) & (np.abs(X + 6) < 2) & (np.abs(Y - sg * 7.6) < 3.4), "f_prawn2", only_solid=True)
        gloss(m, -8.2, sg * 7.2, 11.2, 0.9)
        for x in (-0.4, 2.8, 5.6):
            rod(m, (x * 0.8, sg * 6, 5.4), (x + 0.6, sg * 8.8, 7.6), 1.05, "f_chili")
            rod(m, (x + 0.6, sg * 8.8, 7.6), (x + 1.2, sg * 10.6, 2.6), 0.8, "f_carrot")
        rod(m, (-4, sg * 1.7, 7), (-5, sg * 1.9, 9.4), 0.6, "f_tomato")
        ball(m, -5.1, sg * 1.9, 10, 1.0, "f_choc2")
    gloss(m, -3, 3, 8, 0.8)
    wheel(m, -7.8, 0, 2.8, 2.9)
    return m


def f_spiced_kebab():
    """Spiced kebab: a flatbread folded round shaved meat, lettuce, tomato
    and white sauce, stood up in its paper."""
    m = model()
    disc(m, 0, 0, 8, 0, 1.2, "f_sauce")
    put(m, (R < 8) & (R > 6.8) & (Z < 1.2), "f_yolk")
    for z in np.arange(1.2, 14, 2 / 3.0):                                    # the cone of bread
        r = 3.0 + 0.36 * z
        s = (((X - 0.4) / (r * 0.72)) ** 2 + (Y / r) ** 2 < 1) & (Z > z) & (Z < z + 0.67)
        put(m, s, "f_crumb")
        put(m, s & (RND < 0.08), "f_crust")
    put(m, (Z > 12.4) & (Z < 14), "f_crust", only_solid=True)
    k = ((X - 0.4) / 4.9) ** 2 + (Y / 7.0) ** 2 < 1
    put(m, k & (Z > 12), None)
    put(m, k & (Z > 11.4) & (Z < 13), "f_roast")
    for i, (x, y) in enumerate(((-2.6, 5), (-3, 1.8), (-3.2, -1.6), (-2.6, -5), (0.6, 4), (0.4, 0), (0.6, -4), (2.8, 2), (2.8, -2.2))):
        c = ("f_meat", "f_roast")[i % 2]
        rod(m, (x - 0.8, y - 1.6, 13.4 + i % 3), (x + 0.8, y + 1.6, 15.4 + (i * 2) % 3), 1.35, c)
        put(m, (rad(x, y) < 2.4) & (np.floor(Y + Z) % 3 == 0) & (Z > 14) & (m.g == F.M[c]), "f_crust2")
    for y in (6, 3.4, -3.2, -6):                                             # frilled lettuce at the lip
        put(m, (np.hypot(Y - y, X + 3.6 - 0.05 * y * y) < 2 + 0.5 * np.sin(np.arctan2(X + 3.6, Y - y) * 5)) & (Z > 12.8) & (Z < 14.2), "f_herb")
    for y in (1, -4.6, 4.8):
        ball(m, -4.2 + 0.05 * y * y, y, 14.8, 1.7, "f_tomato", h=1.4)
        gloss(m, -5.4 + 0.05 * y * y, y, 15.4, 0.5)
    path(m, [(-1.6 + 1.6 * math.sin(y * 1.5), y, 17 - 0.03 * y * y) for y in np.linspace(-5, 5, 44)], 0.9, "f_gloss")
    paper = (Z > 1.2) & (Z < 8 + 0.5 * Y) & (m.g != 0)
    put(m, paper, "f_rice")
    put(m, paper & (np.floor((Y + Z) / 1.8) % 2 == 0), "f_chili")
    return m


def f_gamblers_fizz():
    """Gambler's fizz: a tall sunset of a drink, pink into gold, a cherry, an
    orange wheel and a paper umbrella."""
    m = model()
    bowl_glass(m, 0, 0.6, 2.6, 15, lambda q: 3.6 + 2.0 * q + 0.8 * math.sin(q * 3.1), lambda q: "f_berry" if q < 0.24 else "f_chili" if q < 0.42 else "f_carrot" if q < 0.62 else "f_honey" if q < 0.82 else "f_butter", foot=4.8, stem=2)
    ice(m, -2.4, 2.6, 15.2, 1.4)
    ice(m, 1.4, -1, 15.2, 1.4)
    wheel(m, -2.4, -5.4, 15.2, 3.8, "x", "f_carrot", "f_honey")
    ball(m, -2.8, 0.2, 16.6, 1.7, "f_chili")
    gloss(m, -4, 0.6, 17.4, 0.6)
    rod(m, (-2.8, 0.2, 18), (-1.8, 1.6, 20.4), 0.5, "f_herb2")
    rod(m, (1, 3, 14), (2.4, 6.4, 19), 0.5, "f_cream2")
    d = np.hypot(X - 2.4, Y - 6.2)                                            # the umbrella
    u = (d < 4.6) & (np.abs(Z - (20.4 - d * 0.62)) < 0.6)
    put(m, u, "f_berry")
    put(m, u & (np.floor(np.arctan2(Y - 6.2, X - 2.4) * 8 / math.tau) % 2 == 0), "f_butter")
    return m


def f_gold_rum():
    """Gold rum: a heavy tumbler, one great clear cube in dark gold rum, a
    twist of orange over the edge."""
    m = model()
    s = np.maximum(np.maximum(np.abs(X), np.abs(Y)), (np.abs(X) + np.abs(Y)) * 0.74)
    put(m, (s < 7.4) & (Z < 13.4), "helix_white2")
    put(m, (s < 7.4) & (Z > 1.6) & (Z < 9.6), "f_crust2")
    put(m, (s < 7.4) & (Z > 4) & (Z < 9.6), "f_honey")
    put(m, (s < 7.4) & (s > 6.4) & (Z > 1.6) & (Z < 6) & (np.abs(((Y + X) / 2.6) % 1 - 0.5) < 0.16), "f_butter")
    put(m, (s < 6.3) & (Z > 9.2), None)
    put(m, (s < 6.3) & (Z > 8.4) & (Z < 9.6), "f_yolk")
    put(m, (s < 7.4) & (s > 6.3) & (Z > 9.6) & (Z < 12.6) & (np.abs(TH) > 0) & (X < -5), None)
    box(m, -3.6, -3, 7, 3.4, 4, 14, "helix_white")
    box(m, -2.8, -2.2, 7, 2.6, 3.2, 14, "f_gloss")
    put(m, (X > -3.6) & (X < -2.9) & (Y > -2.2) & (Y < 3.2) & (Z > 9.6) & (Z < 13), "f_cream", only_solid=True)
    path(m, [(-6.8 - 0.9 * math.sin(t * 0.9), -4 + 1.7 * math.cos(t), 14.4 - t * 0.9) for t in np.linspace(0, 8, 44)], 0.95, "f_carrot")
    disc(m, 0, 7.8, 0.1, 0, 1, "f_carrot")
    return m


# -------------------------------------------- the festivals (stations/festivals.gd)


def f_bell_cakes():
    """Bell cakes (Song Night): three little sponge bells glazed violet, a
    gold bead for a clapper, one bitten open on its berry middle."""
    m = model()
    dish(m, "corv_navy", "corv_gold", r=10.8, well="f_rice")
    for x, y, r, bite in ((-3.8, -4.2, 4.0, True), (-3.4, 4.6, 4.0, False), (4.4, 0.3, 4.4, False)):
        d = rad(x, y)
        prof = np.interp(Z, [2, 3.2, 5, 8, 10.4, 11.6], [r * 1.16, r, r * 0.86, r * 0.76, r * 0.56, r * 0.2])
        b = (Z > 2) & (Z < 11.6) & (d < prof)
        put(m, b, "f_crumb")
        run = 5.0 + 1.3 * np.sin(np.arctan2(Y - y, X - x) * 5 + x)
        put(m, b & (Z > run) & (d > prof - 1.1), "f_ube")
        put(m, b & (Z > 10.2), "f_ube")
        put(m, b & (Z < 3.4), "f_crust2")
        if bite:
            put(m, b & (rad(x - 4.4, y - 0.6) < 3.1), None)
            put(m, b & (rad(x - 4.4, y - 0.6) < 4.0) & (Z > 3.4) & (Z < 9.6), "f_crumb")
            put(m, b & (rad(x - 4.4, y - 0.6) < 4.2) & (np.abs(Z - 6) < 1.4) & (np.abs(Y - y) < 2), "f_berry")
        ball(m, x, y, 12.2, 1.3, "f_yolk")
        gloss(m, x - r * 0.4, y + r * 0.3, 9.4, 0.9)
    sprinkle(m, (Z > 8), "f_cream", 0.08)
    sprig(m, 6.2, 7.0, 2.6, 2.4, 4)
    return m


def f_hush_tea():
    """Hush tea (Song Night): violet tea in a glass bowl of a cup, a slice of
    star fruit floating, a honey stick across it."""
    m = model()
    disc(m, 0, 0, 9.4, 0, 1, "corv_navy")
    disc(m, 0, 0, 10, 1, 1.8, "corv_gold")
    disc(m, 0, 0, 9, 1, 1.8, "corv_navy")
    z = deep(m, "helix_white2", "helix_white", "f_ube", r=8, h=9.4)
    put(m, (R < 6.8) & (np.abs(np.sin(R * 1.3 + TH)) > 0.86) & (Z > z - 0.9) & (Z < z), "f_berry2")
    a5 = np.abs(((np.arctan2(Y + 1.5, X + 2.4) + math.pi / 5) % (math.tau / 5)) - math.pi / 5)
    put(m, (rad(-2.4, -1.5) < 4.0 - 3.0 * a5) & (Z > z - 0.3) & (Z < z + 0.8), "f_yolk")
    put(m, (rad(-2.4, -1.5) < 2.4 - 1.8 * a5) & (Z > z) & (Z < z + 0.9), "f_butter")
    rod(m, (-7.6, 5.4, z + 1.6), (7.2, 3.0, z + 2.4), 0.6, "f_crust2")
    ball(m, -7.4, 5.4, z + 1.8, 1.9, "f_honey")
    gloss(m, -7, -1.6, 6.4, 0.9)
    return m


def f_petal_tart():
    """Petal tart (The Bloom): a crimped shell, custard, and a whole flower
    of fruit petals fanned on it, a slice gone."""
    m = model()
    dish(m, "f_mint", "f_herb2", r=10.9)
    cut = np.abs(((TH - 2.9 + math.pi) % math.tau) - math.pi) < 0.36
    wall = 8.8 + 0.5 * np.cos(TH * 18)
    put(m, (R < wall) & (Z > 2) & (Z < 6.4), "f_crust")
    put(m, (R < wall) & (Z > 5.6) & (Z < 6.6) & (np.cos(TH * 18) > 0), "f_crust2")
    put(m, (R < 7.6) & (Z > 3), None)
    put(m, (R < 7.6) & (Z > 3) & (Z < 5.6), "f_butter")
    for n, r0, z0, c, c2, off in ((9, 5.6, 6.2, "f_berry", "f_berry2", 0.0), (7, 3.5, 7.4, "f_berry2", "f_cream", 0.3), (4, 1.6, 8.6, "f_cream", "f_berry2", 0.1)):
        for k in range(n):
            a = off + k * math.tau / n
            px, py = r0 * math.cos(a), r0 * math.sin(a)
            u, w = (X - px) * math.cos(a) + (Y - py) * math.sin(a), -(X - px) * math.sin(a) + (Y - py) * math.cos(a)
            t = z0 + 0.32 * u
            put(m, ((u / 2.5) ** 2 + (w / 1.75) ** 2 < 1) & (np.abs(Z - t) < 0.75), c)
            put(m, ((u / 2.5) ** 2 + (w / 1.75) ** 2 < 1) & (np.abs(Z - t) < 0.75) & (u > 1.2), c2)
    ball(m, 0, 0, 9.4, 1.4, "f_yolk")
    put(m, cut & (Z > 2) & (R > 0.6), None)
    gloss(m, -4.6, 3.8, 7.4, 0.8)
    sprig(m, 7.8, -5.6, 2.4, 2.2, 4)
    return m


def f_nectar_cup():
    """Nectar cup (The Bloom): a folded leaf for a glass, gold nectar, and a
    small flower on the rim."""
    m = model()
    disc(m, 0, 0, 5.4, 0, 1.4, "f_crust2")
    for z in np.arange(1.4, 15.4, 2 / 3.0):
        q = (z - 1.4) / 14.0
        r = 3.2 + 3.7 * q ** 0.7
        put(m, (R < r) & (Z > z) & (Z < z + 0.67), "f_herb2")
        put(m, (R < r) & (Z > z) & (Z < z + 0.67) & (np.abs(np.sin(TH * 3 + q)) < 0.10), "f_mint")
    put(m, (R < 6.9) & (Z > 14.6) & (Z < 15.6 + 1.1 * np.sin(TH * 2)) & (R > 5.5), "f_herb")
    put(m, (R < 5.7) & (Z > 13.2), None)
    put(m, (R < 5.8) & (Z > 12.6) & (Z < 13.8), "f_honey")
    put(m, (R < 3.6) & (np.sin(R * 2 + TH * 2) > 0.3) & (Z > 13.0) & (Z < 13.8), "f_yolk")
    for k in range(6):
        a = k * math.tau / 6
        ball(m, -5.6 + 0.3 * math.cos(a), -2.6 + 2.0 * math.cos(a), 15.6 + 2.0 * math.sin(a), 1.35, "f_berry2" if k % 2 else "f_berry")
    ball(m, -6.6, -2.6, 15.6, 1.2, "f_yolk")
    rod(m, (1.6, 2.4, 12), (3.4, 5.6, 21), 0.55, "f_cream")
    gloss(m, -5.4, 2.4, 10, 0.8)
    return m


FOODS = {k[2:]: f for k, f in list(globals().items()) if k.startswith("f_")}
MODELS = {"vx_int_food_" + k: (lambda k=k, f=f: F._finish(f(), k)) for k, f in FOODS.items()}


if __name__ == "__main__":
    F.main(MODELS)
