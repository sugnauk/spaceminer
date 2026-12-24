"""Galaxy at Large LOOT FINDS: the small valuables you take out of a crate or
off a body (godot/src/onfoot/loadout.gd LOOT), as things you can turn round on
the search screen (ui/loot_reveal.gd) and see lying on the floor.

Run from the repo root:
    python3 art/voxel/pipeline/loot_finds.py [names...] [--fast]

vx_find_<key>, keys as in LOOT, and cr (credits), mag, medpen. Drawn with
food.py's shapes on its fine grid, in plain colours. The side you see is -x,
with +y on your left. An item with no model here shows its icon.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import food as F  # noqa: E402

F.use_grid(33, food=False)
from food import R, TH, X, Y, Z, box, disc, put, rod  # noqa: E402


def slab(m, w, h, z0, d, mat, x=0.0, cut=1.2):
    """An upright plate facing you: w wide, h high, d deep, corners cut."""
    y, z = np.abs(Y), np.abs(Z - z0 - h / 2)
    put(m, (y < w / 2) & (z < h / 2) & (y + z < w / 2 + h / 2 - cut) & (np.abs(X - x) < d / 2), mat)


def gem(m, c, r, h, mats, n=6, top=0.35, seed=0):
    """A cut stone: flat facets, each with its own tone."""
    cx, cy, cz = c
    x, y, z = X - cx, Y - cy, (Z - cz) / h
    a = np.arctan2(y, x) + seed
    f = np.floor(a / (math.tau / n) + 0.5) * math.tau / n
    flat = np.hypot(x, y) * np.cos(a - f)
    wide = np.where(z > 0, 1 - z / top * 0.55, 1 + z)
    sel = (z < top) & (z > -1) & (flat < r * wide)
    k = (np.floor(a / (math.tau / n) + 0.5) + (z > 0) * 2).astype(int) % len(mats)
    for i, mt in enumerate(mats):
        put(m, sel & (k == i), mt)
    put(m, sel & (z > top - 0.12), mats[0])


def f_cr():
    """Credits: three stacks of milled coins with a lit edge."""
    m = F.model()
    for x, y, n, mt in ((1.5, -4.2, 6, "corv_gold"), (2.5, 4.4, 4, "gold"), (-4.2, 0.6, 3, "corv_gold")):
        for k in range(n):
            ox = 0.35 * math.sin(k * 2.1 + y)
            disc(m, x + ox, y, 3.9, k * 1.7, k * 1.7 + 1.1, mt)
            disc(m, x + ox, y, 3.4, k * 1.7 + 1.1, k * 1.7 + 1.7, "corv_gold2")
        disc(m, x, y, 2.6, n * 1.7 - 0.6, n * 1.7, "opt_yellow")
    return m


def f_chip():
    """An encrypted data chip: a black wafer on edge, gold pins, a lit die."""
    m = F.model()
    slab(m, 13, 13, 2.5, 2, "st_ink")
    slab(m, 14, 14, 2, 1, "teal2", x=0.8)
    slab(m, 6, 6, 6, 1, "neon_cyan2", x=-1.2, cut=0.5)
    slab(m, 3.4, 3.4, 7.3, 1, "neon_cyan", x=-1.7, cut=0.3)
    for k in range(5):
        for s in (-1, 1):
            box(m, -1, s * 7.6 - 1, 4.2 + k * 2.2, 0.6, s * 7.6 + 1, 5.2 + k * 2.2, "corv_gold")
    for y in (-5, 5):
        rod(m, (-1.2, y, 5), (-1.2, y * 0.6, 9), 0.4, "corv_gold")
        rod(m, (-1.2, y, 13), (-1.2, y * 0.6, 9), 0.4, "corv_gold")
    box(m, -2, -4, 1, 2, 4, 2.6, "gunmetal2")
    return m


def f_cell():
    """A power cell: a ribbed drum with a green charge window."""
    m = F.model()
    disc(m, 0, 0, 5.4, 0, 2.5, "gunmetal2")
    disc(m, 0, 0, 4.6, 2.5, 14, "steel2")
    put(m, (R < 4.7) & (R > 3) & (X < 0) & (np.abs(Y) < 2.2) & (Z > 4) & (Z < 12.5), "leaf3")
    put(m, (R < 4.7) & (R > 3) & (X < 0) & (np.abs(Y) < 1.4) & (Z > 4.6) & (Z < 9.5), "green_glow_dim")
    disc(m, 0, 0, 5.4, 14, 16.5, "gunmetal2")
    disc(m, 0, 0, 2, 16.5, 18.2, "brass")
    for k in range(6):
        a = k * math.tau / 6 + math.pi / 6
        rod(m, (4.9 * math.cos(a), 4.9 * math.sin(a), 2), (4.9 * math.cos(a), 4.9 * math.sin(a), 15), 0.7, "gunmetal")
    put(m, (R < 5.5) & (R > 4.8) & (Z > 0.9) & (Z < 1.7), "hazard", only_solid=True)
    return m


def f_parts():
    """Weapon parts: a barrel, a spring and a trigger group on a rag."""
    m = F.model()
    put(m, (np.abs(X) + 0.2 * np.sin(Y) < 6.4) & (np.abs(Y) + 0.4 * np.sin(X * 1.3) < 9) & (Z < 1), "fabric_rust")
    rod(m, (2.5, -8, 2.8), (2.5, 7, 2.8), 1.7, "gunmetal")
    rod(m, (2.5, -8.6, 2.8), (2.5, -6, 2.8), 2.2, "steel2")
    rod(m, (2.5, -9, 2.8), (2.5, -7.8, 2.8), 0.9, "dark")
    for k in range(40):
        a = k * 0.8
        rod(m, (-2.2 + 1.5 * math.cos(a), -7 + k * 0.2, 2.6 + 1.5 * math.sin(a)), (-2.2 + 1.5 * math.cos(a + 0.8), -6.8 + k * 0.2, 2.6 + 1.5 * math.sin(a + 0.8)), 0.45, "bare_metal")
    box(m, -4.6, 2.6, 1, -0.6, 8, 4.4, "steel2")
    box(m, -4.6, 3.6, 4.4, -1.6, 7, 6, "steel")
    d = np.hypot(Y - 5.2, Z - 6.4)
    put(m, (np.abs(X + 3) < 0.7) & (d < 2.4) & (d > 1.4) & (Z > 5.6), "brass")
    return m


def f_tags():
    """Gang tags: two stamped plates on a ball chain."""
    m = F.model()
    for k in range(26):
        a = math.pi * k / 25
        F.ball(m, 0.6, 6 * math.cos(a), 11 + 7 * math.sin(a), 0.62, "bare_metal")
    slab(m, 7.4, 11, 1, 1.4, "hazard", x=0.8, cut=1.6)
    put(m, (np.abs(X - 0.8) < 0.8) & (np.abs(Y) < 2.4) & (np.abs(Z - 5.5) < 2.4) & (np.abs(np.abs(Y) - np.abs(Z - 5.5)) < 0.8), "war_red2", only_solid=True)
    y, z = Y * 0.94 + (Z - 6) * 0.34, (Z - 6) * 0.94 - Y * 0.34
    put(m, (np.abs(y + 3) < 3.2) & (np.abs(z) < 5) & (np.abs(X + 1.2) < 0.7), "steel")
    for k in range(3):
        put(m, (np.abs(y + 3) < 2.2) & (np.abs(z - 2.6 + k * 2.2) < 0.45) & (np.abs(X + 1.6) < 0.5), "gunmetal")
    return m


def f_meds():
    """Med supplies: a white case with a red cross and a carry handle."""
    m = F.model()
    slab(m, 16, 11, 0, 6, "helix_white")
    put(m, (np.abs(Z - 7) < 0.4) & (np.abs(X) < 3.2) & (np.abs(Y) < 8), "steel2", only_solid=True)
    put(m, (X < -2.2) & (((np.abs(Y) < 1.3) & (np.abs(Z - 5.5) < 3.8)) | ((np.abs(Y) < 3.8) & (np.abs(Z - 5.5) < 1.3))), "war_red", only_solid=True)
    for y in (-6, 6):
        box(m, -3.6, y - 1, 6, -2.8, y + 1, 8.4, "brass")
    for s in (-1, 1):
        rod(m, (0, 3 * s, 11), (0, 3 * s, 13), 0.7, "gunmetal")
    rod(m, (0, -3, 13), (0, 3, 13), 0.9, "gunmetal")
    return m


def f_relic():
    """A relic shard: a split of dark stone with gold light in its cracks."""
    m = F.model()
    gem(m, (0.5, 0, 9), 4.4, 9, ("st_haze", "st_ash", "st_slate"), n=5, top=0.9)
    gem(m, (1, 4.2, 5), 2.6, 5, ("st_haze", "st_ash"), n=5, top=0.9, seed=0.5)
    gem(m, (1, -4, 4), 2.3, 4, ("st_ash", "st_slate"), n=5, top=0.9, seed=1.1)
    v = np.abs(Y - 1.8 * np.sin(Z * 0.7) - 0.4 * X)
    put(m, ((v < 0.75) | (np.abs(Y - 4.2 + 0.8 * np.sin(Z)) < 0.5)) & (Z > 1), "oru_glow", only_solid=True)
    return m


def f_husk():
    """A husk gland: a wet red sac with veins, cut off at the neck."""
    m = F.model()
    F.ball(m, 0, 0, 6.4, 6, "war_red2", h=6.4)
    F.ball(m, -1, 3.6, 4, 3.4, "red", h=3.6)
    put(m, (np.sin(TH * 5 + Z * 0.7 + 1.4 * np.sin(Z)) > 0.86), "red_glow_dim", only_solid=True)
    F.ball(m, -3, -1.6, 9, 1.8, "red")
    rod(m, (0, 0, 11), (1, -1, 15.5), 1.7, "red2")
    rod(m, (0, 1, 11), (-0.6, 2.6, 14), 1.0, "red2")
    return m


def f_watch():
    """Antique clockwork: an open brass watch, its wheels showing."""
    m = F.model()
    d = np.hypot(Y, Z - 8.4)
    a = np.arctan2(Z - 8.4, Y)
    put(m, (d < 7.6) & (np.abs(X - 0.4) < 1.6), "corv_gold")
    put(m, (d < 7.6) & (d > 6.8) & (np.abs(X - 0.4) < 1.6) & (np.sin(a * 24) > 0), "corv_gold2")
    put(m, (d < 6.3) & (X < -0.2) & (X > -1.4), "atlas_cream")
    put(m, (d < 6.1) & (d > 5) & (np.abs(np.mod(a, math.tau / 12) - math.tau / 24) > 0.18) & (X < -0.2) & (X > -1.4), "atlas_cream", only_solid=True)
    put(m, (d < 6.0) & (d > 4.8) & (np.abs(np.mod(a + 0.05, math.tau / 12)) < 0.13) & (X < -0.2) & (X > -1.4), "dark", only_solid=True)
    w = np.hypot(Y - 1.2, Z - 6.8)
    b = np.arctan2(Z - 6.8, Y - 1.2)
    put(m, (w < 3.0 + 0.5 * (np.sin(b * 9) > 0)) & (w > 1.0) & (X < -0.9) & (X > -1.8), "brass")
    rod(m, (-2, 0, 8.4), (-2, 0, 13), 0.5, "dark")
    rod(m, (-2, 0, 8.4), (-2, -3.4, 10), 0.5, "dark")
    F.ball(m, -1.8, 0, 8.4, 0.9, "war_red")
    disc(m, 0.4, 0, 1.3, 15.6, 17.6, "corv_gold2")
    e = np.hypot(Y, Z - 18.8)
    put(m, (e < 2.2) & (e > 1.3) & (np.abs(X - 0.4) < 0.6), "corv_gold")
    return m


def bar(m, x, y, z, w=4.2, l=10.0):
    k = np.clip((Z - z) / 3.4, 0, 1) * 0.9
    sel = (np.abs(X - x) < w / 2 - k) & (np.abs(Y - y) < l / 2 - k) & (Z > z) & (Z < z + 3.4)
    put(m, sel, "gold")
    put(m, sel & (Z > z + 2.8), "corv_gold")
    put(m, sel & (Z > z + 2.8) & (np.abs(X - x) < 0.8) & (np.abs(Y - y) < l * 0.28), "gold2")


def f_gold():
    """Gold bars: two and one on top, stamped."""
    m = F.model()
    bar(m, -2.5, 0, 0, l=14)
    bar(m, 2.5, 0, 0, l=14)
    bar(m, 0, 0, 3.6, l=14)
    return m


def f_codes():
    """Bank access codes: a dark card with a lit strip, in a clear sleeve."""
    m = F.model()
    slab(m, 17, 11, 3, 1.4, "corv_navy", cut=1.0)
    slab(m, 17, 1.8, 10, 1.6, "st_ink", x=-0.2, cut=0.2)
    for k, h in enumerate((2, 4, 3, 4.6, 1.6, 3.4)):
        box(m, -1.2, -7 + k * 1.4, 4.4, -0.4, -6.2 + k * 1.4, 4.4 + h, "neon_cyan")
    box(m, -1.2, 3.4, 5, -0.4, 6.6, 8, "corv_gold")
    box(m, -1.3, 4.6, 5, -0.4, 5.2, 8, "corv_gold2")
    box(m, -2, -6, 0, 2, 6, 1.2, "gunmetal2")
    box(m, -1.4, -5, 1.2, 1.4, 5, 3.2, "gunmetal")
    return m


def stand(m, mat="gunmetal2", trim="corv_gold", r=5.0):
    disc(m, 0, 0, r, 0, 1.2, mat)
    disc(m, 0, 0, r - 1, 1.2, 2.2, trim)


def f_diamond():
    """A void diamond held in three claws."""
    m = F.model()
    stand(m)
    gem(m, (0, 0, 13), 6.8, 9.6, ("oru_pale", "oru_lilac", "neon_violet", "oru_lilac2", "oru_plum", "oru_lilac"), n=8, top=0.4)
    for k in range(3):
        a = k * math.tau / 3 + 0.5
        rod(m, (3.4 * math.cos(a), 3.4 * math.sin(a), 1.8), (4.6 * math.cos(a), 4.6 * math.sin(a), 9.4), 0.7, "corv_gold")
    return m


def f_amber():
    """Gas amber: a tall drop of green glass with bubbles caught in it."""
    m = F.model()
    stand(m, trim="steel2")
    d = np.sqrt((X / 6) ** 2 + (Y / 6) ** 2 + ((Z - 9.5) / np.where(Z > 9.5, 9.0, 7.0)) ** 2)
    put(m, d < 1, "green_glow_dim", only_empty=True)
    lit = np.sin(TH * 2 + Z * 0.45) + 0.8 * np.sin(Z * 0.7 - TH)
    put(m, (d < 1) & (lit > 0.7), "leaf3", only_solid=True)
    put(m, (d < 1) & (lit < -1.1), "leaf2", only_solid=True)
    for k in range(9):                                       # bubbles, all the way round
        a, z, r = k * 2.4, 5 + (k * 3.7) % 10, 0.9 + 0.35 * (k % 3)
        w = 5.4 * math.sqrt(max(0.1, 1 - ((z - 9.5) / 9) ** 2))
        put(m, np.sqrt((X - w * math.cos(a)) ** 2 + (Y - w * math.sin(a)) ** 2 + (Z - z) ** 2) < r, "green_glow", only_solid=True)
    return m


def f_stormglass():
    """Storm glass: a leaning shard with the bolt still in it."""
    m = F.model()
    stand(m)
    lean = 0.16 * (Z - 2)
    w = np.interp(Z, (1, 6, 14, 21), (3.4, 5.0, 4.2, 0.4))
    put(m, (np.abs(Y - lean) + np.abs(X) * 0.9 < w) & (Z > 1), "glass", only_empty=True)
    put(m, (np.abs(np.abs(Y - lean) + np.abs(X) * 0.9 - w) < 0.6) & ((np.abs(X) < 0.7) | (np.abs(Y - lean) < 0.6)) & (Z > 2), "jet_pale", only_solid=True)
    zig = lean + np.interp(Z, (2, 6, 8, 12, 14, 19), (0.5, -1.6, 1.4, -1.2, 1.2, 0.0))
    put(m, (np.abs(Y - zig) < 0.9) & (X < 0) & (Z > 2) & (Z < 19.5), "jet_blue", only_solid=True)
    return m


def f_pearl():
    """An ember pearl: a black ball cracked over fire, in a claw."""
    m = F.model()
    stand(m, trim="rust")
    x, y, z = X, Y, Z - 10
    d = np.sqrt(x ** 2 + y ** 2 + z ** 2)
    put(m, d < 6.6, "gunmetal2")
    crack = np.abs(np.sin(TH * 2 + np.sin(z * 0.8) * 1.1) + 0.5 * np.sin(z * 0.9 + 1)) < 0.2
    put(m, (d < 6.6) & crack, "furnace", only_solid=True)
    put(m, (d < 6.7) & (d > 5) & (np.abs(z - 0.25 * y) < 0.7), "ember", only_solid=True)
    for k in range(3):
        a = k * math.tau / 3 + 0.5
        rod(m, (3.4 * math.cos(a), 3.4 * math.sin(a), 1.8), (6.6 * math.cos(a), 6.6 * math.sin(a), 8.4), 0.8, "steel2")
    return m


def f_geode():
    """A whole geode crystal: a cluster of violet points on its own rock."""
    m = F.model()
    put(m, (R < 7.6 + np.sin(TH * 5)) & (Z < 3.2 + 0.7 * np.sin(TH * 3 + 1)), "rock2")
    vio = ("oru_pale", "oru_lilac", "neon_violet", "oru_lilac2", "oru_plum", "oru_lilac")
    for x, y, r, h, s in ((0.8, 0.4, 3.4, 15, 0.0), (-2.6, 3.8, 2.4, 9.5, 0.5), (-2.8, -3.6, 2.2, 7.5, 0.9), (3.0, -3.6, 2.2, 10, 0.3), (3.2, 4.0, 1.9, 7, 0.7), (-5.0, 0.2, 1.6, 4.6, 0.2)):
        a = np.arctan2(Y - y, X - x) + s
        f = np.floor(a / (math.tau / 6) + 0.5)
        flat = np.hypot(X - x, Y - y) * np.cos(a - f * math.tau / 6)
        top = 2 + h
        sel = (flat < np.minimum(r, (top + 1 - Z) * 0.75)) & (Z > 1.5) & (Z < top + 1)
        k = f.astype(int) % 6
        for i, mt in enumerate(vio):
            put(m, sel & (k == i), mt)
        put(m, sel & (Z > top - 1.2), "oru_pale", only_solid=True)
    return m


def f_star():
    """A star heart: a gold star of light growing out of a black shell."""
    m = F.model()
    stand(m, r=6.0)
    y, z = Y, Z - 13
    d = np.sqrt(X ** 2 + y ** 2 + z ** 2)
    put(m, d < 4.6, "opt_yellow")
    for u in ((0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1), (1, 0, 0), (-1, 0, 0)):
        t = X * u[0] + y * u[1] + z * u[2]
        off = np.sqrt(np.maximum(0, d ** 2 - t ** 2))
        put(m, (t > 0) & (t < 9.6) & (off < 2.9 * (1 - t / 9.8)), "corv_gold", only_empty=True)
    put(m, d < 3.2, "helix_white", only_solid=True)
    put(m, (np.abs(np.hypot(X, y) - 7.4) < 0.8) & (np.abs(z + 0.3 * y) < 0.8), "gunmetal2", only_empty=True)
    put(m, (d < 4.7) & (np.sin(TH * 4 + z) > 0.75), "helix_white", only_solid=True)
    disc(m, 0, 0, 1.2, 2.2, 4.2, "corv_gold")
    return m


def f_core():
    """A prototype reactor core: a ball of light in two turned rings."""
    m = F.model()
    disc(m, 0, 0, 7, 0, 2, "gunmetal2")
    put(m, (R < 7) & (R > 6) & (np.sin(TH * 12) > 0) & (Z < 2), "hazard", only_solid=True)
    disc(m, 0, 0, 7, 17, 19, "gunmetal2")
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        rod(m, (6 * math.cos(a), 6 * math.sin(a), 1), (6 * math.cos(a), 6 * math.sin(a), 18), 0.9, "steel")
    d = np.sqrt(X ** 2 + Y ** 2 + (Z - 9.5) ** 2)
    put(m, d < 4.4, "jet_blue")
    put(m, (d < 4.4) & (np.sin(TH * 3 + Z * 1.4) > 0.5), "jet_pale", only_solid=True)
    for tx, ty in ((0.5, 0.15), (-0.35, 0.5)):
        h = Z - 9.5 - tx * X - ty * Y
        put(m, (np.abs(h) < 0.7) & (d < 6.4) & (d > 5.1), "corv_gold", only_empty=True)
    disc(m, 0, 0, 2.4, 2, 4, "steel2")
    disc(m, 0, 0, 2.4, 15, 17, "steel2")
    return m


def f_deed():
    """The deed to a small moon: a rolled sheet, a ribbon, a seal, and the
    moon itself drawn on it."""
    m = F.model()
    put(m, (np.abs(Y) < 7.4) & (Z > 3) & (Z < 18) & (np.abs(X - 0.5 * np.cos(Y * 0.4)) < 0.75), "atlas_cream")
    d = np.hypot(Y, Z - 12.4)
    put(m, (d < 3.4) & (X < 0.9), "st_haze", only_solid=True)
    put(m, (d < 3.4) & (np.hypot(Y - 1.6, Z - 13.2) > 3.2) & (X < 0.9), "st_ash", only_solid=True)
    for k in range(3):
        put(m, (np.abs(Z - 7.6 + k * 1.3) < 0.36) & (np.abs(Y) < 5 - k) & (X < 0.9), "ochre2", only_solid=True)
    for z in (2.6, 18.4):
        rod(m, (0.4, -8, z), (0.4, 8, z), 1.5, "atlas_cream2")
        for s in (-1, 1):
            rod(m, (0.4, 8 * s, z), (0.4, 9.6 * s, z), 1.0, "corv_gold")
    F.ball(m, -0.8, -4.2, 5, 1.7, "war_red")
    F.ball(m, -2.2, -4.2, 5, 0.8, "war_red2")
    return m


def f_jewel():
    """The Blind Star: a white gold star stone in a blackened crown."""
    m = F.model()
    stand(m, "umbra_black", "corv_gold2", 6)
    d = np.hypot(Y, Z - 11.6)
    a = np.arctan2(Z - 11.6, Y)
    star = 8.6 * (0.42 + 0.58 * np.abs(np.cos(a * 4 / 2 * 1.0)) ** 3)
    put(m, (d < star) & (np.abs(X) < 1.6 * (1 - d / 9.5)), "corv_gold")
    put(m, (d < star * 0.72) & (np.abs(X) < 2.2 * (1 - d / 9.5)), "opt_yellow")
    F.ball(m, 0, 0, 11.6, 3.0, "oru_glow")
    put(m, (np.abs(a % (math.tau / 8) - math.tau / 16) < 0.12) & (d < 3) & (X < -1), "white", only_solid=True)
    rod(m, (0, 0, 2), (0, 0, 4.2), 0.9, "corv_gold2")
    for k in range(5):
        b = k * math.tau / 5
        rod(m, (4.6 * math.cos(b), 4.6 * math.sin(b), 1.6), (5.2 * math.cos(b), 5.2 * math.sin(b), 5.4), 0.7, "umbra_black2")
    return m


def f_mag():
    """Two spare magazines, taped together."""
    m = F.model()
    for y, z in ((-2.6, 0), (2.6, 2.4)):
        for k in range(26):
            h = k * 0.5
            box(m, -2 + 0.012 * h * h, y - 2, z + h, 2 + 0.012 * h * h, y + 2, z + h + 0.7, "gunmetal" if int(h) % 3 else "gunmetal2")
        rod(m, (0.6, y - 1, z + 13.8), (3.4, y - 1, z + 13.8), 0.8, "brass")
        rod(m, (0.6, y + 1, z + 13.8), (3.4, y + 1, z + 13.8), 0.8, "brass")
    put(m, (Z > 5) & (Z < 8), "hazard", only_solid=True)
    return m


def f_medpen():
    """A health shot: a white pen, green dose, orange cap."""
    m = F.model()
    disc(m, 0, 0, 4.4, 0, 1.4, "gunmetal2")
    disc(m, 0, 0, 3, 1.4, 14, "helix_white")
    put(m, (R < 3.1) & (X < 0) & (np.abs(Y) < 1.5) & (Z > 4) & (Z < 11), "green_glow_dim", only_solid=True)
    put(m, (R < 3.1) & (Z > 12) & (Z < 13.2), "leaf3", only_solid=True)
    disc(m, 0, 0, 2.2, 14, 16, "steel2")
    disc(m, 0, 0, 2.8, 16, 19, "leaf3")
    return m


MODELS = {"vx_find_" + k[2:]: (lambda k=k, f=f: F._finish(f(), k)) for k, f in list(globals().items()) if k.startswith("f_")}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
