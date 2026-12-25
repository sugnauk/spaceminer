"""Galaxy at Large FISH SUPPERS: what a galley makes of the fish you catch in
space (godot/src/careers/fishing.gd), a dish a water. Crockery, grid and rules
are food.py's and food_regions.py's. Run from the repo root:

    python3 art/voxel/pipeline/food_fish.py [names...] [--fast]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import food as F  # noqa: E402
from food_regions import deep, dish, path, sprinkle  # noqa: E402
from food import R, TH, X, Y, Z, ball, box, disc, model, put, rod  # noqa: E402


def fishchips():
    """Fish and chips: one long battered fish over a heap of chips in a paper
    tray, mushy peas and a wedge of lemon."""
    m = model()
    box(m, -9.4, -10.6, 0, 9.4, 10.6, 1, "corv_navy")
    for z in np.arange(1, 5, 0.67):
        q = 0.32 * z
        put(m, (np.abs(X) < 9 + q) & (np.abs(Y) < 10.2 + q) & ((np.abs(X) > 8.1 + q) | (np.abs(Y) > 9.3 + q)) & (Z > z) & (Z < z + 0.7), "f_rice" if int(z * 1.5) % 2 else "corv_navy")
    rnd = np.random.RandomState(4)
    for i in range(34):
        x, y, a = rnd.uniform(-7.4, 7.4), rnd.uniform(-8.6, 8.6), rnd.uniform(0, math.pi)
        z = 2.4 + rnd.uniform(0, 3.2)
        d = 2.6
        rod(m, (x - d * math.cos(a), y - d * math.sin(a), z), (x + d * math.cos(a), y + d * math.sin(a), z + 0.8), 0.95, "f_yolk" if i % 3 else "f_butter")
    body = [(-1.5 + 1.2 * math.sin(k * 0.35), -9.4 + 1.75 * k, 7.6 + 0.9 * math.sin(k * 0.3)) for k in range(11)]
    for k, p in enumerate(body):
        w = [1.6, 2.4, 3.2, 3.8, 4.0, 4.0, 3.8, 3.4, 2.8, 2.0, 1.4][k]
        ball(m, *p, w, "f_crust", h=2.6)
    solid = m.g != 0
    bump = np.random.RandomState(9).rand(*X.shape)
    crust = solid & (np.abs(X + 1.5) < 5.2) & (Z > 6.4)
    put(m, crust & (bump < 0.20), "f_crust2")
    put(m, crust & (bump > 0.86), "f_toast")
    for s in (-1, 1):
        rod(m, (-1.4, 9.4, 8), (-1.4 + s * 3.2, 12.0, 8.6), 1.1, "f_crust")
    disc(m, 6.2, -6.4, 3.1, 5, 7.4, "f_rice")
    disc(m, 6.2, -6.4, 2.4, 6.4, 7.6, "f_herb")
    sprinkle(m, np.hypot(X - 6.2, Y + 6.4) < 2.3, "f_mint", 0.4)
    ball(m, 6.4, 5.6, 7.2, 2.4, "f_yolk", h=1.8)
    put(m, (np.hypot(X - 6.4, Y - 5.6) < 1.5) & (Z > 7.6), "f_butter", only_solid=True)
    return m


def cloudrolls():
    """Cloudtop rolls: six rounds of banded bream on a slate, a leaf and a
    twist of ginger."""
    m = model()
    box(m, -9.6, -8.4, 0, 9.6, 8.4, 1.4, "corv_navy")
    box(m, -9.6, -8.4, 1.4, 9.6, 8.4, 2, "f_char")
    for i in range(6):
        x, y = -5.8 + 5.8 * (i % 3), 3.6 - 6.4 * (i // 3)
        r = np.hypot(X - x, Y - y)
        put(m, (r < 2.7) & (Z > 2) & (Z < 6.6), "f_herb2")
        put(m, (r < 2.3) & (Z > 2) & (Z < 7.2), "f_rice")
        put(m, (r < 1.2) & (Z > 2) & (Z < 7.4), "f_carrot" if i % 2 else "f_fat")
        lid = (np.abs(X - x) < 1.6) & (np.abs(Y - y) < 2.9) & (Z > 7.0) & (Z < 8.8)
        if i % 2 == 0:
            put(m, lid, "f_carrot")
            put(m, lid & (np.floor((Y - y) * 0.9 + (X - x) * 0.5) % 2 == 0) & (Z > 8), "f_fat")
        else:
            ball(m, x, y, 7.6, 1.2, "f_yolk")
    path(m, [(7.8 + 0.9 * math.cos(k * 0.9), -0.6 + k * 0.25, 2.6 + 0.1 * k) for k in range(12)], 0.8, "f_fat")
    for k in range(3):
        rod(m, (8.0, -6.6 + k, 2.4), (8.9, -4.6 + k, 5.4 - k * 0.6), 0.6, "f_mint")
    return m


def cinderfish():
    """Blackened cinderfish: a thick steak charred outside, orange inside, on
    hot stones that still glow."""
    m = model()
    dish(m, "war_gun2", "copper", r=10.8, well="f_char")
    rnd = np.random.RandomState(12)
    for i in range(15):
        a = i * 2.4
        r = 8.0 * math.sqrt((i + 0.5) / 15)
        ball(m, r * math.cos(a), r * math.sin(a), 2.6, 1.5 + 0.5 * rnd.rand(), "war_gun" if i % 4 else "ember", h=1.2)
    q = (np.abs(X / 7.6) ** 2.6 + np.abs((Y + 0.4) / 5.0) ** 2.6) < 1
    put(m, q & (Z > 3.2) & (Z < 8.0), "f_carrot")
    put(m, q & (Z > 7.2) & (Z < 8.6), "f_char")
    edge = (np.abs(X / 7.6) ** 2.6 + np.abs((Y + 0.4) / 5.0) ** 2.6) > 0.80
    put(m, q & edge & (Z > 6.2), "f_char", only_solid=True)
    put(m, q & ~edge & (np.floor((X + Y) * 0.55) % 3 == 0) & (Z > 7.9), "f_crust2", only_solid=True)
    put(m, q & (np.abs(np.sin(X * 1.5)) < 0.25) & (Z < 7.0), "f_fat", only_solid=True)
    for x, y in ((-3, 1.5), (0.5, -1), (3.4, 1.8)):
        ball(m, x, y, 9.0, 1.0, "f_butter", h=0.8)
    for y in (-1.6, 0.2, 2.0):
        rod(m, (5.4, y, 8.6), (8.8, y + 1.6, 10.2), 0.5, "f_herb")
    return m


def veilbisque():
    """Veil bisque: a deep pale bowl, violet soup with a swirl of cream, and
    a silk fin standing in it."""
    m = model()
    z = deep(m, "helix_white", "corv_gold", "umbra_violet", r=10.2, h=8)
    top = (Z > z - 0.9) & (Z < z) & (R < 9)
    put(m, top & (np.sin(TH * 2 + R * 1.1) > 0.72), "f_cream", only_solid=True)
    put(m, top & (np.sin(TH * 2 + R * 1.1) > 0.94), "f_rice", only_solid=True)
    for k in range(7):                                      # the fin, a fan of rays
        a = 0.5 + 0.34 * k
        rod(m, (0, -1, 7), (6.6 * math.cos(a), -1 + 1.2 * math.sin(k), 7 + 7.4 * math.sin(a)), 0.75, "oru_orchid" if k % 2 else "oru_lilac")
    for x, y in ((-4, 4), (4.2, 3.6), (-5, -3.4), (3.6, -5)):
        ball(m, x, y, 7.6, 1.5, "f_fat")
        ball(m, x + 1.0, y + 0.8, 8.0, 0.8, "f_herb")
    return m


def gazerpie():
    """Stargazer pie: a deep pie with five small heads looking out of the
    crust at the stars, one slice gone."""
    m = model()
    disc(m, 0, 0, 10.2, 0, 1, "war_gun")
    for z in np.arange(1, 6, 0.67):
        put(m, (R < 8.6 + 0.28 * z) & (Z > z) & (Z < z + 0.7), "war_gun2")
    put(m, (R < 10.6) & (Z > 5.6) & (Z < 7.6), "f_crust")
    put(m, (R < 10.6) & (R > 9.0) & (np.sin(TH * 20) > 0.1) & (Z > 6.8) & (Z < 8.3), "f_toast")
    put(m, (R < 9.0) & (Z > 7.4) & (Z < 7.8 + 1.8 * np.sqrt(np.clip(1 - (R / 9.2) ** 2, 0, 1))), "f_crust")
    weave = (R < 8.4) & (Z > 7.5) & ((np.floor((X + Y) * 0.36) + np.floor((X - Y) * 0.36)) % 2 == 0)
    put(m, weave, "f_crust2", only_solid=True)
    for k in range(5):
        a = math.tau * k / 5 + 0.5
        x, y = 5.6 * math.cos(a), 5.6 * math.sin(a)
        rod(m, (x, y, 8), (x * 1.18, y * 1.18, 13.0), 1.8, "steel2")
        ball(m, x * 1.22, y * 1.22, 14.0, 1.6, "steel", h=1.9)
        for s in (-1, 1):
            ball(m, x * 1.3 - s * 1.2 * math.sin(a), y * 1.3 + s * 1.2 * math.cos(a), 13.6, 0.75, "f_yolk")
    cut = (TH > -0.62) & (TH < 0.02) & (R > 0.5)
    put(m, cut & (Z > 3), None)
    put(m, cut & (Z > 1.4) & (Z < 3.4) & (R < 9), "f_cream")
    sprinkle(m, cut & (R < 9), "f_herb", 0.25)
    return m


MODELS = {"vx_int_food_" + f.__name__: f for f in (fishchips, cloudrolls, cinderfish, veilbisque, gazerpie)}

if __name__ == "__main__":
    F.main(MODELS)
