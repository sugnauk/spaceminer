"""Galaxy at Large: the houses a capital is filled with (planets/city_form.gd,
picked by art/houses.gd). Every one is a design of its own: its shape, its
walls, its roof. Built from the parts in buildkit.py; one cell is one world
unit, a storey 32.

Run from the repo root:
    python3 art/voxel/pipeline/city_houses.py [names...] [--fast] [--look out.png]

--look draws them on one sheet without the game and saves nothing else.

| Models | Foot | What |
|---|---|---|
| vx_ho_<look>_<name> | 116 x 92 | a tall one, 2 to 7 storeys |
| vx_ho_<look>_low_<name> | 116 x 68 | for the rows before a street, 69 high at the walls |

A model comes in slabs (`_s1`, `_s2`...), drawn together by the first one's name.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import city_hive  # noqa: E402
import city_plain  # noqa: E402
import city_glass  # noqa: E402
import city_ice  # noqa: E402
import city_sand  # noqa: E402
import city_rust  # noqa: E402
import city_skins  # noqa: E402
from buildkit import PAINT, STOREY as S, TRIM, Build  # noqa: E402

G = 3                             # the footing every house stands on
NEON_LIT = ("hn_warm", "hn_warm", "hn_warm2", "hn_cyan", "hn_pink", "hn_lilac")


def start(look, low, high, seed):
    size = (118, 70 if low else 94, high)
    b = city_skins.Skinned(city_skins.on[0], *size, seed) if city_skins.on[0] else Build(*size, "h_" + look, seed)
    b.x, b.s, b.n = 57, -(33 if low else 45), 33 if low else 45      # half its width, its south and north sides
    b.put(-58, 58, b.s, b.n + 1, 0, G, "hn_conc3")
    return b


# ------------------------------------------------- the neon capitals, tall


def n_gate():
    """A tea house: glazed sea-green tiles, a great curling roof and a second above it."""
    b = start("neon", False, 150, 3)
    b.block(-54, 54, -36, 44, G, 70, b.tiles("hn_sea", "hn_sea2", "hn_ink2", 7, c="hn_sea3"))
    b.put(-56, 56, -39, 45, G, G + 7, "hn_conc2")
    for x in (-54, -28, 22, 48):
        b.put(x, x + 6, -40, -35, G, 72, TRIM)
        b.put(x - 1, x + 7, -41, -35, 60, 64, "gold2")
    b.shop(-20, 20, -37, G + 1, "hn_warm", "hn_pink", "hn_warm", None, 26)
    for x in (-46, 30):
        b.window(x, G + 10, -36, 16, 20, "grid", TRIM, True, "hn_warm")
    b.windows(-48, 48, -36, 36, 1, "grid", 14, 18, 8, 6, 32, TRIM, ("hn_warm", "hn_warm2"), 0.8, False)
    b.hip(-58, 58, -46, 47, 70, 26, b.pantile(PAINT, TRIM, "hn_grout", 6, 9), 9, "hn_milk2")
    b.put(-34, 34, -22, 30, 76, 90, "dark")
    b.block(-32, 32, -18, 28, 78, 108, b.lap("hn_ink", "hn_ink2", "dark"))
    b.windows(-30, 30, -18, 82, 1, "grid", 12, 18, 5, 4, 30, "gold2", ("hn_warm", "hn_pink"), 0.9, False)
    b.hip(-40, 40, -27, 36, 108, 24, b.pantile(PAINT, TRIM, "hn_grout", 6, 9), 8, "gold2")
    b.ball(0, 4, 136, 3, 3, 4, "gold")
    for x in (-38, 38):
        b.lanterns((x, -28, 113), (x * 1.42, -45, 80), 5, ("hn_warm", "hn_pink"), 4)
    for x in (-50, -17, 17, 50):
        b.put(x, x + 1, -45, -44, 62, 72, "dark")
        b.ball(x + 0.5, -44.5, 58, 3, 3, 4, "hn_pink" if x in (-17, 17) else "hn_warm")
    b.cut(-19)
    return b


def n_pods():
    """Capsules stacked like drawers, each with one round window."""
    b = start("neon", False, 165, 5)
    b.block(-55, 55, -34, 44, G, 34, b.panels("hn_ink", "hn_ink2", "dark", 20, 16))
    b.shop(-50, -8, -34, G, "hn_cyan", "hn_lilac", "hn_pink", "hn_blue", 20)
    b.door(4, -34, G, "hn_conc", "hn_rose2", "hn_cyan")
    b.roller(26, 50, -34, G, 22, "hn_slate")
    b.block(-55, 55, -26, 44, 34, 128, b.panels("hn_ink", "hn_ink2", "dark", 14, 12))
    body = ("hn_milk", "hn_milk", PAINT, "hn_milk2", "hn_milk", TRIM)
    for k in range(4):
        for i in range(4):
            if (k, i) in ((1, 3), (3, 0)):
                continue
            x, z = -54 + i * 28 + (k % 2) * 0, 36 + k * 23
            c = b.r.choice(body)
            f = -36 - ((i + k) % 2) * 6
            b.put(x + 1, x + 25, f, -25, z, z + 20, c)
            b.put(x + 1, x + 25, f, f + 1, z, z + 2, "hn_conc3")
            for q in ((x + 1, z), (x + 24, z), (x + 1, z + 19), (x + 24, z + 19)):
                b.put(q[0], q[0] + 1, f, -25, q[1], q[1] + 1, 0)
            b.window(x + 6, z + 3, f, 14, 14, "round", "hn_conc2", False, b.r.choice(NEON_LIT) if b.r.random() < 0.65 else None)
            b.put(x + 22, x + 24, f - 1, f, z + 14, z + 16, "hn_cyan")
    b.sign(38, -26, 62, 124, "hn_pink", "hn_cyan")
    b.ac(-46, -26, 126)
    b.flat(-55, 55, -26, 44, 128, b.flags("hn_felt", "hn_felt2", "hn_ink", 12), "hn_ink", 5, "hn_conc2")
    for k, (x, c) in enumerate(((-50, "hn_milk"), (-23, PAINT), (4, "hn_milk2"))):      # spare capsules lying on the roof
        b.barrel(x, x + 22, 2, 40, 129, 15, b.ribs(c, c, 12, "hn_conc3"), "y")
        b.window(x + 6, 131, 2, 10, 10, "round", "hn_conc2", False, "hn_warm" if k == 1 else None)
    b.fan(42, 26, 128)
    b.fan(42, 4, 128, 7)
    b.duct(-48, 24, -12, 128)
    b.mast(34, -14, 128, 26)
    b.cut(-20)
    return b


def n_tenement():
    """Plum brick with zigzag fire escapes, a round tank, a pigeon loft and washing."""
    b = start("neon", False, 160, 7)
    br = b.brick("hn_plum", "hn_plum2", "hn_plum3", "hn_grout")
    top = G + S * 3 + 4
    b.block(-55, 55, -34, 44, G, top, br)
    b.put(-55, 55, -36, -34, G + S - 2, G + S + 2, "hn_milk2")
    b.windows(-54, 54, -34, G + S, 2, "arch", 11, 20, 10, 7, S, "hn_milk2", NEON_LIT, 0.55, True, ((0, 2), (1, 2)))
    b.escape(-18, 14, -34, G + S + 2, 2, "steel")
    b.shop(-52, -12, -35, G, "hn_warm", "hn_pink", "hn_warm", "hn_rose", 18)
    b.door(0, -34, G, "hn_milk2", PAINT)
    b.window(20, G + 6, -34, 13, 16, "plain", "hn_milk2", True, "hn_warm2")
    b.window(39, G + 6, -34, 13, 16, "shut", "hn_milk2")
    for i in range(-55, 55, 6):                              # a toothed cornice
        b.put(i, i + 3, -37, -34, top - 5, top, "hn_milk2")
    b.flat(-56, 56, -35, 44, top, b.felt("hn_felt", "hn_felt2", "hn_ink"), "hn_plum2", 7, "hn_milk2")
    b.put(-56, 56, -38, -34, top, top + 3, "hn_milk2")
    b.tank(34, 24, top, 13, 22, "hn_conc", "hn_conc3")
    b.hut(-30, 28, top, br, "hn_conc2")
    b.put(-6, 14, 18, 40, top, top + 14, "hn_patina2")        # the loft
    b.gable(-8, 16, 16, 42, top + 14, 9, b.sheets((TRIM, "hn_slate", "hn_conc")), "y")
    for i in range(-5, 14, 4):
        for k in (3, 8):
            b.put(i, i + 2, 17, 19, top + k, top + k + 3, "dark")
    for x, y in ((-12, 12), (-4, 8), (18, 12), (22, 20)):    # pigeons
        b.put(x, x + 3, y, y + 2, top, top + 2, "hn_conc")
        b.dot(x + 3, y, top + 2, "hn_milk")
    b.washing(-48, -4, -2, top, 20)
    b.washing(2, 44, -14, top, 18)
    b.duct(-50, -20, -22, top, "hn_conc2")
    b.cut(-24)
    return b


def n_glass():
    """Cast panels below, a greenhouse the whole width of the roof above."""
    b = start("neon", False, 160, 11)
    top = G + S * 3
    b.block(-55, 55, -38, 44, G, top, b.panels("hn_conc", "hn_conc2", "hn_conc3", 22, 16))
    for x in (-55, -20, 15, 49):
        b.put(x, x + 6, -41, -38, G, top, "hn_conc2")
    for s in (1, 2):
        for x in (-46, -11, 24):
            b.window(x, G + S * s + 6, -38, 23, 18, "grid", "hn_ink", True, b.r.choice(NEON_LIT) if b.r.random() < 0.6 else None)
            b.planter(x, x + 23, -38, G + S * s + 4)
    b.shop(-48, -21, -39, G, "hn_cyan", "hn_cyan", "hn_milk", None, 18)
    b.roller(-10, 14, -38, G, 22, PAINT, up=0.35)
    b.door(30, -38, G, "hn_ink", "hn_sea2", "hn_cyan")
    b.flat(-56, 56, -39, 44, top, b.flags("hn_conc2", "hn_conc", "hn_conc3", 11), "hn_conc2", 5, "hn_conc")
    b.glasshouse(-52, 52, -12, 40, top, 40, "hn_milk", ("leaf1", "leaf3", "oru_plum", "leaf2"))
    b.bed(-50, -14, -33, -20, top, "hn_ink", ("leaf1", "leaf2", "leaf3"))
    b.tank(40, -26, top, 7, 12, "hn_sea3", "hn_sea2", "hn_sea2")
    b.put(-6, 26, -30, -26, top, top + 5, "wood_warm")
    b.seats(8, -20, top)
    b.cut(-33)
    return b


def n_steps():
    """Four floors going back like stairs, a garden on every one."""
    b = start("neon", False, 200, 13)
    tex = (b.tiles("hn_slate", "hn_slate2", "hn_grout", 6, c="hn_slate3"), b.tiles("hn_milk", "hn_milk2", "hn_conc3", 6), b.tiles("hn_slate", "hn_slate2", "hn_grout", 6, c="hn_slate3"), b.tiles(PAINT, TRIM, "hn_grout", 6))
    ys = (-38, -20, 0, 18)
    z = G
    for k, y in enumerate(ys):
        h = S + (12 if k == 0 else 0)
        x = 55 - k * 5
        b.block(-x, x, y, 44, z, z + h, tex[k])
        if k:
            b.windows(-x, x, y, z, 1, "plain", 15, 20, 6, 4, S, "hn_ink", NEON_LIT, 0.65, False)
            b.cut(y - 1)
        z += h
        b.flat(-x - 1, x + 1, y - 1, 45, z, b.flags("hn_conc", "hn_conc2", "hn_conc3", 8), "hn_conc2", 4, "hn_milk")
        if k < 3:
            b.bed(-x + 2, -8 + k * 6, y + 1, y + 9, z, "hn_ink", ("leaf1", "leaf2", "leaf3"), ("oru_orchid", "hn_pink", "ter_flower"), 10)
            b.bed(6 + k * 6, x - 2, y + 1, y + 9, z, "hn_ink", ("leaf2", "oru_plum", "leaf3"), ("oru_orchid", "ter_flower"), 9)
            for i in range(-x + 3, x - 3):                   # hanging over the edge
                if abs(i) > 8 and b.r.random() < 0.6:
                    b.put(i, i + 1, y - 3, y - 1, z - b.r.randint(2, 11), z + 4, b.r.choice(("leaf1", "leaf2", "leaf3")))
    b.shop(-50, -6, -39, G, "hn_warm", "hn_lilac", "hn_warm", "hn_sea", 22)
    b.shop(6, 50, -39, G, "hn_pink", "hn_cyan", "hn_milk", PAINT, 22)
    b.tree(-26, 32, z, 11, 14, ("oru_plum", "oru_orchid", "oru_lilac2"))
    b.tree(26, 34, z, 9, 12)
    b.put(-10, 12, 24, 40, z, z + 3, "hn_milk")
    b.put(-8, 10, 26, 38, z + 2, z + 3, "liq_water")
    return b


def n_bath():
    """A bath house: chequered glaze, one great round window, green copper vaults, steam."""
    b = start("neon", False, 150, 17)
    top = G + 66
    b.block(-55, 55, -36, 44, G, top, b.tiles("hn_milk", "hn_sea3", "hn_sea2", 7, True))
    b.put(-55, 55, -38, -36, G, G + 12, "hn_sea2")
    b.put(-24, 24, -40, -36, G, top + 10, "hn_sea")
    b.wall(-24, 24, -40, G, top + 10, b.scales("hn_sea", "hn_sea2", "hn_ink", 8, "hn_sea3"))
    b.window(-17, 36, -40, 34, 34, "round", "gold2", False, "hn_pink")
    for a in range(8):
        q = a * math.pi / 4
        b.bar((0, -39, 53), (math.cos(q) * 16, -39, 53 + math.sin(q) * 16), "gold2")
    b.put(-13, 13, -43, -39, G, 32, "hn_milk")
    b.put(-9, 9, -44, -38, G, 28, 0)
    b.put(-9, 9, -38, -37, G, 28, "hn_warm")
    for i, c in enumerate(("hn_blue", "hn_blue2", "hn_blue", "hn_blue2")):
        b.put(-9 + i * 5, -5 + i * 5, -42, -41, 15 + i % 2, 28, c)
    for x in (-48, 32):
        b.window(x, G + 16, -36, 15, 34, "arch", "gold2", True, "hn_cyan")
    b.put(-57, 57, -38, 45, top, top + 4, "hn_milk")
    for x0, x1 in ((-56, -22), (22, 56)):
        b.barrel(x0, x1, -36, 45, top + 4, 17, b.ribs("hn_patina", "hn_patina2", 9, "hn_patina2"), "y", b.scales("hn_sea", "hn_sea2", "hn_ink"))
    b.put(-22, 22, -38, 45, top + 4, top + 10, "hn_sea2")
    b.barrel(-24, 24, -40, 45, top + 10, 24, b.ribs("hn_patina", "hn_patina2", 9, "hn_patina2"), "y", b.scales("hn_sea", "hn_sea2", "hn_ink"))
    for y in range(-24, 40, 16):                             # lights along the ridge
        b.put(-6, 6, y, y + 9, top + 30, top + 36, "hn_milk2")
        b.put(-5, 5, y + 1, y + 8, top + 35, top + 37, "hn_cyan")
    b.tube(44, 34, top + 4, top + 44, 6, "hn_rose", 5)
    b.tube(44, 34, top + 40, top + 44, 6.5, "hn_milk")
    b.tube(44, 34, top + 43, top + 45, 3, "dark")
    b.cut(-30)
    return b


def n_data():
    """Black cladding with violet light in its seams; fans, dishes and fins on top."""
    b = start("neon", False, 236, 19)
    clad = b.panels("umbra_black", "hn_ink2", "hn_ink", 18, 32, None)
    b.block(-55, 55, -38, 44, G, 38, clad)
    b.flat(-56, 56, -39, 44, 38, b.panels("hn_ink", "hn_felt", "hn_ink2", 16, 16, None), "hn_ink2", 4, "hn_conc3")
    for x in range(-50, 50, 12):
        b.put(x, x + 7, -39, -38, G + 6, 30, "hn_ink")
        for z in range(G + 8, 29, 3):
            b.put(x, x + 7, -40, -39, z, z + 1, "hn_conc3")
        b.put(x + 9, x + 10, -39, -38, G, 38, "hn_lilac")
    b.block(-40, 48, -14, 44, 38, 166, clad)
    b.cut(-16)
    b.cut(-9)
    for x in range(-40, 48, 11):
        b.put(x, x + 1, -16, -14, 38, 166, "hn_lilac" if (x // 11) % 3 == 0 else "hn_conc3")
    for z in range(48, 160, 8):                              # racks blinking behind slits
        for x in range(-36, 44, 11):
            if b.r.random() < 0.7:
                b.put(x, x + 7, -15, -13, z, z + 3, "hn_ink")
                for i in range(x, x + 7, 2):
                    if b.r.random() < 0.55:
                        b.put(i, i + 1, -16, -15, z + 1, z + 2, b.r.choice(("hn_cyan", "hn_lilac", "hn_pink", "lamp_green_dim")))
    b.flat(-41, 49, -15, 44, 166, b.panels("hn_ink", "hn_felt", "hn_ink2", 15, 15, None), "hn_ink2", 6, "hn_lilac")
    for x in (-26, -2):
        for y in (0, 26):
            b.fan(x, y, 166, 10)
    b.dish(32, 24, 166, 13)
    b.mast(20, 36, 166, 44)
    b.put(18, 44, -8, 4, 166, 182, "hn_ink")
    b.put(19, 43, -9, -8, 169, 179, "hn_cyan")
    for x in range(-48, 40, 22):
        b.fan(x, -27, 38, 7)
    b.bar((-50, -20, 40), (-40, -10, 80), "pipe", 3)
    return b


def n_court():
    """Two wings and a yard: a ball court on one roof, a pool on the other."""
    b = start("neon", False, 150, 23)
    tx = b.plaster("hn_slate", b.brick("hn_plum", "hn_plum2", "hn_plum3", "hn_grout"), "hn_slate2", 0.76)
    a, c = G + S * 3 + 6, G + S * 2 + 10
    b.block(-55, 0, -36, 44, G, a, tx)
    b.windows(-54, -2, -36, G + S, 2, "plain", 12, 18, 8, 8, S, "hn_milk", NEON_LIT, 0.6)
    b.shop(-52, -20, -37, G, "hn_lilac", "hn_pink", "hn_cyan", "hn_rose", 18)
    b.door(-15, -36, G, "hn_milk", "hn_sea2")
    b.block(0, 55, -22, 44, G, c, b.lap(PAINT, PAINT, TRIM, 6))
    b.windows(4, 54, -22, G + S + 4, 1, "round", 15, 15, 8, 6, S, "hn_milk", NEON_LIT, 0.8, False)
    b.roller(10, 44, -22, G, 24, "hn_conc", up=0.5)
    b.tree(12, -34, G, 7, 13, ("oru_plum", "oru_orchid", "oru_lilac2"))
    b.put(30, 52, -36, -30, G, G + 5, "wood_warm2")
    b.flat(-56, 1, -37, 44, a, b.flags("hn_sea2", "hn_sea2", "hn_sea", 28), "hn_slate2", 6, "hn_milk2")
    for q in ((-51, -4, -31, -30), (-51, -4, 38, 39), (-51, -50, -31, 39), (-5, -4, -31, 39), (-51, -4, 3, 4)):
        b.put(*q, a - 1, a, "hn_milk")
    for i in range(48):
        q = i * math.tau / 48
        b.put(-28 + math.cos(q) * 9, -27 + math.cos(q) * 9, 4 + math.sin(q) * 9, 5 + math.sin(q) * 9, a - 1, a, "hn_milk")
        if math.sin(q) >= 0:
            b.put(-28 + math.cos(q) * 13, -27 + math.cos(q) * 13, -30 + math.sin(q) * 13, -29 + math.sin(q) * 13, a - 1, a, "hn_milk")
            b.put(-28 + math.cos(q) * 13, -27 + math.cos(q) * 13, 37 - math.sin(q) * 13, 38 - math.sin(q) * 13, a - 1, a, "hn_milk")
    for y, d in ((40, -1),):                                 # the hoop
        b.put(-29, -27, y, y + 2, a, a + 24, "steel2")
        b.put(-36, -20, y - 1, y, a + 17, a + 28, "hn_milk")
        b.put(-32, -24, y - 2, y - 1, a + 19, a + 25, "hn_rose")
        for i in range(12):
            q = i * math.tau / 12
            b.put(-28 + math.cos(q) * 3, -27 + math.cos(q) * 3, y - 6 + math.sin(q) * 3, y - 5 + math.sin(q) * 3, a + 18, a + 19, "hazard")
    b.ball(-14, -10, a + 3, 2.6, 2.6, 2.6, "fire_orange")
    for x in range(-55, 0, 9):                               # the fence round it
        b.put(x, x + 1, -36, -35, a, a + 16, "steel2")
    b.put(-55, 0, -36, -35, a + 15, a + 16, "steel2")
    b.flat(0, 56, -23, 44, c, b.flags("hn_milk", "hn_milk2", "hn_conc2", 7), "hn_milk2", 5, "hn_milk")
    b.put(12, 46, -6, 32, c, c + 3, "hn_milk")
    b.put(14, 44, -4, 30, c - 3, c + 3, 0)
    b.put(14, 44, -4, 30, c - 3, c + 2, "liq_lit")
    for x, col in ((8, "hn_rose"), (50, "hazard")):
        b.parasol(x if x > 20 else 9, 37, c, col, 8)
    for i in range(3):
        b.put(14 + i * 11, 20 + i * 11, -17, -9, c, c + 3, "hn_milk")
        b.put(14 + i * 11, 20 + i * 11, -11, -9, c, c + 7, ("hn_blue", "hn_rose", "hazard")[i])
    b.cut(-16)
    return b


def n_stack():
    """Sheds on sheds: corrugated rooms piled up by whoever needed one."""
    b = start("neon", False, 165, 29)
    pal = ((PAINT, TRIM, "hn_conc"), ("hn_sea", "hn_sea2", "hn_slate"), ("hn_rose", "hn_rose2", "hn_plum3"), ("hn_slate3", "hn_slate", "hn_conc"), ("hn_patina", "hn_patina2", "hn_milk2"), ("hn_conc", "hn_conc2", "hn_plum"))
    rooms = (                                                # x0, x1, south, z, high, colours
        (-55, -14, -38, 0, 34, 1), (-14, 26, -32, 0, 38, 3), (26, 55, -38, 0, 32, 0),
        (-50, -20, -28, 34, 30, 2), (-20, 12, -34, 38, 28, 0), (12, 52, -26, 38, 32, 5),
        (-54, -26, -14, 64, 28, 4), (-26, 6, -22, 66, 32, 3), (8, 36, -10, 70, 28, 2),
        (-20, 14, -4, 98, 26, 1))
    tops = []
    for i, (x0, x1, y, z, h, c) in enumerate(rooms):
        b.block(x0, x1, y, 44, G + z, G + z + h, b.sheets(pal[c]), "hn_ink")
        w = x1 - x0
        if z:
            for q in range(max(1, w // 19)):
                b.window(x0 + 5 + q * 18, G + z + 8, y, 11, 14, "grid" if (i + q) % 2 else "plain", "hn_milk2", True, b.r.choice(NEON_LIT) if b.r.random() < 0.7 else None)
            b.canopy(x0 + 2, x0 + 18, y, G + z + 25, b.r.choice(("hn_rose", "hn_blue", "hn_patina")), 6)
        tops.append((x0, x1, y, G + z + h))
    for x0, x1, y, z in tops:                                # each its own lid, tin of some colour
        cover = [q for q in tops if q[3] > z and q[0] < x1 and q[1] > x0]
        back = min([q[2] for q in cover], default=44)
        b.deck(x0 - 1, x1 + 1, y - 3, 44, z + 1, b.sheets(b.r.choice(pal), p=5, sw=16, sh=18)) if not cover else b.deck(x0 - 1, x1 + 1, y - 3, max(back + 2, y + 6), z + 1, b.sheets(b.r.choice(pal), p=5, sw=16, sh=18))
        for x in (x0 + 4, x1 - 9):                           # tyres and bricks to hold it down
            if b.r.random() < 0.7:
                b.tube(x + 2, y + 5, z + 1, z + 4, 3.6, "dark")
                b.tube(x + 2, y + 5, z + 2, z + 5, 1.6, 0)
    b.shop(-52, -18, -39, G, "hn_warm", "hn_cyan", "hn_warm", None, 16)
    b.shop(-10, 22, -33, G, "hn_pink", "hn_pink", "hn_milk", None, 18)
    b.door(34, -38, G, "hn_ink", "hn_rose2")
    b.sign(40, -26, G + 72, G + 118, "hn_warm", "hn_pink", 12)
    b.put(44, 48, -22, -18, G + 70, G + 110, "opt_iron")
    b.dish(-40, 14, G + 93, 8)
    b.tank(24, 22, G + 99, 9, 14, "hn_blue", "hn_blue2", "hn_blue2")
    b.mast(-6, 30, G + 125, 24)
    b.washing(-52, -28, 0, G + 93, 17)
    b.lanterns((-50, -26, G + 66), (48, -24, G + 72), 12, ("hn_warm", "hn_pink", "hn_cyan"), 9)
    b.cut(-15)
    return b


def n_dome():
    """An old picture house: rounded marquee, a ribbed dome with a lit crown."""
    b = start("neon", False, 160, 31)
    top = G + 74
    b.block(-55, 55, -30, 44, G, top, b.brick("hn_ink", "hn_slate2", "hn_plum2", "hn_ink2", 11, 5))
    for x in (-52, -40, 34, 46):
        b.put(x, x + 6, -33, -30, G, top + 4, "hn_milk2")
        b.put(x - 1, x + 7, -34, -30, top - 6, top - 2, "gold2")
    for k in range(5):                                       # the marquee, curved
        b.tube(0, -22, G + 28 + k * 3, G + 30 + k * 3, 25, "hn_rose2")
        b.tube(0, -22, G + 30 + k * 3, G + 31 + k * 3, 25.6, "hn_pink" if k % 2 == 0 else "hn_warm")
    b.tube(0, -22, G + 43, G + 45, 26, "hn_milk")
    b.put(-60, 60, -30, 40, G + 28, G + 45, "hn_ink")
    b.wall(-55, 55, -30, G + 28, G + 45, b.brick("hn_ink", "hn_slate2", "hn_plum2", "hn_ink2", 11, 5))
    b.shop(-22, 22, -31, G, "hn_warm", "hn_pink", "hn_warm", None, 14)
    b.put(-23, 23, -36, -31, G + 14, G + 28, 0)
    b.put(-22, 22, -31, -29, G + 14, G + 28, "hn_warm")
    for x in (-50, 36):
        b.window(x, G + 8, -30, 14, 24, "arch", "gold2", False, "hn_lilac")
    b.sign(-7, -30, G + 46, G + 98, "hn_pink", "hn_warm", 15)
    b.flat(-56, 56, -31, 44, top, b.flags("hn_felt", "hn_felt2", "hn_ink", 10), "hn_milk2", 6, "gold2")
    b.tube(0, 8, top, top + 10, 34, "hn_milk2")
    for i in range(20):
        q = -i * math.pi / 19
        x, y = math.cos(q) * 34, 8 + math.sin(q) * 34
        b.put(x - 1, x + 2, y - 1, y + 1, top + 3, top + 8, "hn_warm")
    b.dome(0, 8, top + 10, 34, 34, b.scales(PAINT, TRIM, "hn_grout", 9), 12, "gold2")
    b.tube(0, 8, top + 42, top + 50, 7, "hn_milk")
    b.tube(0, 8, top + 44, top + 48, 7.4, "hn_warm")
    b.tube(0, 8, top + 50, top + 58, 8, "gold2", 1)
    for x in (-48, 48):
        b.fan(x - 2, 30, top, 6)
        b.tube(x, -18, top, top + 14, 5, "hn_milk2", 4)
        b.ball(x, -18, top + 17, 5, 5, 6, "hn_patina")
    b.cut(-22)
    return b


def n_drums():
    """Two round towers ringed with balconies, joined by a glass bridge."""
    b = start("neon", False, 210, 37)
    b.block(-55, 55, -38, 44, G, 34, b.panels("hn_plum", "hn_plum2", "hn_grout", 18, 15))
    b.shop(-50, -8, -39, G, "hn_cyan", "hn_lilac", "hn_milk", "hn_rose", 18)
    b.shop(4, 50, -39, G, "hn_warm", "hn_cyan", "hn_warm", "hn_sea", 18)
    b.flat(-56, 56, -39, 44, 34, b.flags("hn_conc2", "hn_conc", "hn_conc3", 9), "hn_plum2", 4, "hn_milk2")
    b.cut(-30)
    b.cut(5)
    for x, y, r, top, col in ((-29, 6, 25, 146, "hn_milk"), (29, 12, 23, 130, PAINT)):
        b.tube(x, y, 34, top, r - 3, "hn_ink")
        for z in range(34, top - 24, 24):
            b.tube(x, y, z, z + 8, r, col)
            b.tube(x, y, z + 7, z + 8, r + 0.6, "hn_conc2")
            for i in range(-r, r, 5):                        # rooms seen through the glass
                j = y - math.sqrt(max((r - 3) ** 2 - i * i, 0))
                if b.r.random() < 0.55:
                    c = b.r.choice(NEON_LIT)
                    b.put(x + i, x + i + 4, j - 1, j + 2, z + 9, z + 22, c)
                    if b.r.random() < 0.5:
                        b.put(x + i + 1, x + i + 3, j - 1, j, z + 9, z + 16, "dark")
                if b.r.random() < 0.3 and abs(i) < r - 6:
                    j2 = y - math.sqrt(max(r * r - i * i, 0))
                    for q in range(5):
                        b.put(x + i + q, x + i + q + 1, j2, j2 + 2, z + 8, z + 9 + b.r.randint(0, 5), b.r.choice(("leaf1", "leaf3", "leaf2")))
        b.tube(x, y, top - 4, top, r + 1, "hn_conc")
        b.tube(x, y, top, top + 3, r + 1, col)
        b.tube(x, y, top, top + 3, r - 2, "hn_felt")
    b.dome(-29, 6, 146, 19, 15, b.tiles("hn_sea3", "hn_sea", "hn_milk", 7), 10, "hn_milk")
    b.tube(-29, 6, 158, 176, 1.4, "steel")
    b.ball(-29, 6, 177, 2.4, 2.4, 2.4, "lamp_red")
    for i in range(-14, 15):                                 # a landing ring on the other
        for j in range(-14, 15):
            d = math.hypot(i, j)
            if 11 < d < 13.5 or (abs(i) in (4, 5) and abs(j) < 8) or (abs(j) < 2 and abs(i) < 5):
                b.put(29 + i, 30 + i, 12 + j, 13 + j, 132, 134, "hn_warm")
    b.put(-10, 10, 4, 18, 96, 98, "hn_conc")
    b.put(-10, 10, 4, 18, 98, 112, "hn_blue2")
    b.put(-10, 10, 3, 4, 99, 110, "hn_cyan")
    for i in range(-10, 10, 5):
        b.put(i, i + 1, 2, 4, 98, 112, "hn_milk")
    b.put(-10, 10, 3, 19, 112, 114, "hn_conc")
    b.tree(-2, -22, 38, 7, 10, ("oru_plum", "oru_orchid", "oru_lilac2"))
    b.bed(-50, -14, -34, -26, 34, "hn_ink")
    b.seats(20, -26, 34)
    b.parasol(42, -24, 34, "hn_rose", 8)
    return b


# -------------------------------------------------------- the low ones


def nl_gables():
    """Three narrow houses under steep roofs, no two alike."""
    b = start("neon", True, 100, 41)
    look = (
        (-56, -19, 36, 28, b.plaster("hn_milk", b.brick("hn_plum", "hn_plum2", "hn_plum3", "hn_grout"), "hn_milk2", 0.74), b.pantile("hn_roof", "hn_roof2", "hn_grout", 6, 8), "arch"),
        (-19, 19, 46, 24, b.lap(PAINT, PAINT, TRIM, 6), b.scales("hn_slate", "hn_slate2", "hn_ink2", 9, "hn_slate3"), "plain"),
        (19, 56, 34, 30, b.brick("hn_sea", "hn_sea2", "hn_sea3", "hn_ink"), b.ribs("hn_patina", "hn_patina2", 7, "hn_patina2"), "round"))
    for i, (x0, x1, h, r, wall, roof, kind) in enumerate(look):
        y = -28 + (i % 2) * -3
        b.block(x0 + 1, x1 - 1, y, 33, G, G + h, wall)
        b.gable(x0, x1, y - 4, 34, G + h, r, roof, "y", "hn_milk2", wall)
        c = (x0 + x1) // 2
        b.window(c - 5, G + h + 2, y - 2, 10, 11, kind, "hn_milk", False, ("hn_warm", "hn_lilac", "hn_cyan")[i])
        b.door(x0 + 5, y, G, "hn_milk", ("hn_rose2", "hn_blue2", TRIM)[i], w=10, h=21)
        b.window(x0 + 21, G + 8, y, 11, 14, kind, "hn_milk", True, "hn_warm")
        b.planter(x0 + 20, x0 + 33, y, G + 7)
        if h > 40:
            b.canopy(x0 + 3, x1 - 3, y, G + 32, "hn_rose", 6)
    for x, y in ((-30, 14), (32, 4)):                        # chimneys
        b.put(x, x + 7, y, y + 7, G + 40, G + 72, "hn_plum2")
        b.put(x - 1, x + 8, y - 1, y + 8, G + 70, G + 73, "hn_milk2")
        b.put(x + 2, x + 5, y + 2, y + 5, G + 73, G + 77, "hn_roof")
    b.mast(2, 24, G + 66, 16, "lamp_red_dim", 2)
    b.cut(-22)
    return b


def nl_saw():
    """A market hall: a saw-toothed roof, every tooth a strip of window."""
    b = start("neon", True, 86, 43)
    b.block(-56, 56, -28, 33, G, 42, b.tiles("hn_slate", "hn_slate2", "hn_grout", 8, c="hn_cyan"))
    for i, (c, l) in enumerate((("hn_rose", "hn_warm"), (PAINT, "hn_cyan"), ("hn_sea", "hn_pink"))):
        b.shop(-54 + i * 37, -21 + i * 37, -29, G, l, ("hn_pink", "hn_cyan", "hn_lilac")[i], "hn_milk", c, 17)
    for k in range(3):
        y0 = -30 + k * 21
        for j in range(21):                                  # low at the back, a lit upright pane to the south
            h = int(14 - j * 12 / 21)
            b.put(-57, 57, y0 + j, y0 + j + 1, 42, 42 + h, "hn_conc2")
        t, r = b.ribs(*((PAINT, TRIM, 8, "hn_grout"), ("hn_conc", "hn_conc2", 8, "hn_conc3"))[k % 2])(114, 20, 0, k * 3)
        for j in range(1, 21):
            h = int(14 - j * 12 / 21)
            for i in range(114):
                b.g[i - 57 + b.ox, y0 + j + b.oy, 41 + h:42 + h + r[i, j - 1]] = t[i, j - 1]
        for i in range(-56, 56, 9):
            b.put(i, i + 8, y0, y0 + 1, 44, 53, b.r.choice(("hn_warm", "hn_warm2", "hn_cyan", "glass", "glass", "st_belly2")))
            b.put(i, i + 8, y0, y0 + 1, 48, 49, "hn_conc3")
        b.put(-57, 57, y0 - 1, y0 + 1, 53, 56, "hn_milk2")
    b.put(-60, 60, -31, -29, 40, 44, "hn_pink")
    b.cut(-20)
    return b


def nl_garage():
    """A workshop: roller doors, a hoist, sun panels tipped over the whole roof."""
    b = start("neon", True, 86, 47)
    top = G + 42
    b.block(-56, 56, -28, 33, G, top, b.sheets((PAINT, PAINT, TRIM, "hn_conc"), sw=28, sh=42))
    b.roller(-50, -20, -28, G, 28, "hn_conc", up=0.6)
    b.put(-46, -26, -26, -24, G, G + 9, "hn_blue")
    b.roller(-10, 20, -28, G, 28, "hn_slate3", up=0.0)
    b.door(32, -28, G, "hn_conc3", "hn_ink", "hn_cyan")
    b.board(-52, 24, -28, top - 9, top + 6, "hn_cyan", "hn_milk")
    b.flat(-57, 57, -29, 34, top, b.felt("hn_felt", "hn_felt2", "hn_ink", 16), "hn_conc3", 5, "hn_conc")
    b.solar(-52, 26, -20, 30, top + 1, 2)
    b.tank(42, 16, top, 8, 12, "hn_rose", "hn_rose2", "hn_rose2")
    b.put(34, 50, -20, -8, top, top + 8, "wood_warm2")
    for i in range(5):
        b.tube(38 + i % 3 * 5, -16 + i // 3 * 5, top + 8, top + 12, 2.6, "dark")
    b.bar((28, -10, top + 5), (28, -36, top + 34), "hazard", 2)
    b.bar((28, -10, top), (28, -10, top + 30), "hazard", 2)
    b.bar((28, -34, top + 10), (28, -34, top + 32), "dark")
    b.put(26, 32, -36, -31, top + 4, top + 11, "hn_conc2")
    b.cut(-20)
    return b


def nl_terrace():
    """A noodle bar with its tables on the roof, under lanterns and parasols."""
    b = start("neon", True, 90, 53)
    top = G + 40
    b.block(-56, 56, -26, 33, G, top, b.tiles("hn_rose", "hn_rose2", "hn_ink", 6, c="hn_pink"))
    b.shop(-46, 14, -27, G, "hn_warm", "hn_pink", "hn_warm", "hn_rose", 20)
    b.door(26, -26, G, "gold2", "hn_ink", "hn_warm")
    b.window(43, G + 10, -26, 10, 16, "slit", "gold2", False, "hn_warm")
    b.flat(-57, 57, -27, 34, top, b.lap("wood_warm", "wood_warm2", "bark", 6), "hn_ink", 6, "gold2")
    for i, (x, y, c) in enumerate(((-38, -8, "hn_rose"), (-8, 14, "hn_sea"), (22, -6, "hazard"), (-36, 22, PAINT))):
        b.seats(x, y - 8, top, "hn_rose2")
        b.parasol(x, y, top, c, 11)
    b.block(30, 54, 6, 32, top, top + 20, b.lap("hn_ink", "hn_ink2", "dark", 5))
    b.put(33, 51, 5, 7, top + 7, top + 16, "hn_warm")
    b.hip(27, 57, 1, 34, top + 20, 12, b.pantile("hn_roof", "hn_roof2", "hn_grout", 5, 7), 4, "gold2")
    b.bed(-54, 24, 28, 33, top, "hn_ink", high=8)
    for x in (-54, 54):
        b.put(x, x + 1, -25, -24, top, top + 26, "dark")
    b.lanterns((-54, -25, top + 26), (0, -25, top + 24), 6, ("hn_warm", "hn_pink"), 6)
    b.lanterns((0, -25, top + 24), (54, -25, top + 26), 6, ("hn_pink", "hn_warm"), 6)
    b.put(0, 1, -25, -24, top, top + 25, "dark")
    b.cut(-20)
    return b


def nl_vaults():
    """Two round-backed sheds of ribbed tin with a glazed strip along the top."""
    b = start("neon", True, 86, 59)
    for i, (x0, x1, h, a, c) in enumerate(((-57, 2, 30, PAINT, TRIM), (2, 57, 24, "hn_slate3", "hn_slate"))):
        wall = b.brick("hn_conc2", "hn_conc3", "hn_conc", "hn_grout")
        b.block(x0 + 2, x1 - 2, -26 - i * 4, 33, G, G + h, wall)
        b.barrel(x0, x1, -29 - i * 4, 34, G + h, 28 - i * 2, b.sheets((a, a, c), sw=19, sh=24, p=5), "y", wall)
        m = (x0 + x1) // 2
        for y in range(-22 - i * 4, 28, 13):
            b.put(m - 5, m + 5, y, y + 9, G + h + 22, G + h + 30 - i * 2, "hn_milk2")
            b.put(m - 4, m + 4, y + 1, y + 8, G + h + 29 - i * 2, G + h + 31 - i * 2, "hn_cyan" if (y // 13) % 2 else "hn_warm2")
        b.window(m - 9, G + h + 3, -27 - i * 4, 18, 14, "arch", "hn_milk", False, ("hn_warm", "hn_lilac")[i])
    b.roller(-46, -12, -26, G, 24, "hn_conc", up=0.4)
    b.shop(8, 50, -31, G, "hn_pink", "hn_lilac", "hn_cyan", None, 14)
    b.cut(-20)
    return b


def nl_shrine():
    """A small shrine in a walled garden, a blossom tree over it."""
    b = start("neon", True, 100, 61)
    wall = b.plaster("hn_milk", b.brick("hn_conc", "hn_conc2", "hn_conc", "hn_conc3"), "hn_milk2", 0.8)
    b.deck(-56, 56, -26, 33, G, b.flags("hn_conc", "hn_conc2", "hn_conc3", 8))
    for x0, x1 in ((-56, -12), (12, 56)):
        b.block(x0, x1, -30, -25, G, G + 20, wall)
        b.gable(x0 - 1, x1 + 1, -34, -21, G + 20, 7, b.pantile("hn_roof", "hn_roof2", "hn_grout", 5, 6), "x")
    for x in (-12, 9):                                       # the gate
        b.put(x, x + 4, -31, -26, G, G + 40, PAINT)
    b.put(-20, 21, -32, -26, G + 36, G + 41, PAINT)
    b.put(-23, 24, -33, -25, G + 41, G + 44, "hn_ink")
    b.put(-15, 16, -30, -27, G + 28, G + 31, PAINT)
    b.put(-4, 5, -32, -31, G + 29, G + 38, "gold2")
    b.block(-18, 18, 6, 30, G + 4, G + 34, b.lap("hn_ink", "hn_ink2", "dark", 6))
    b.put(-22, 22, 0, 33, G, G + 4, "hn_conc")
    b.put(-8, 8, 5, 8, G + 6, G + 26, "hn_warm")
    b.put(-2, 2, 6, 7, G + 6, G + 18, "gold")
    b.hip(-28, 28, -4, 34, G + 34, 24, b.pantile("hn_patina", "hn_patina2", "hn_grout", 6, 8), 8, "gold2")
    b.tree(-40, 10, G, 17, 26, ("oru_orchid", "hn_plum3", "oru_lilac"))
    b.put(24, 52, -14, 12, G, G + 3, "hn_conc2")
    b.put(26, 50, -12, 10, G + 1, G + 3, 0)
    b.put(26, 50, -12, 10, G, G + 2, "liq_water")
    for x, y in ((31, -6), (42, 2), (46, -8)):
        b.tube(x, y, G + 2, G + 3, 2.6, "leaf3")
    b.ball(42, 2, G + 4, 1.4, 1.4, 1.4, "hn_pink")
    for x in (-24, 22):
        b.put(x, x + 4, -14, -10, G, G + 12, "hn_conc2")
        b.put(x - 1, x + 5, -15, -9, G + 12, G + 18, "hn_warm")
        b.put(x - 2, x + 6, -16, -8, G + 18, G + 20, "hn_conc")
    b.tree(44, 24, G, 9, 13)
    return b


def nl_laundry():
    """A laundry: drum windows below, line after line of washing above."""
    b = start("neon", True, 86, 67)
    top = G + 40
    b.block(-56, 56, -27, 33, G, top, b.tiles("hn_milk", "hn_blue", "hn_conc3", 6, True))
    b.put(-57, 57, -29, -27, G, G + 6, "hn_blue2")
    for i in range(4):
        b.window(-50 + i * 20, G + 9, -27, 15, 15, "round", "hn_conc2", False, ("hn_cyan", None, "hn_cyan", "hn_warm")[i])
        b.put(-49 + i * 20, -37 + i * 20, -28, -27, G + 26, G + 28, "hn_conc3")
    b.door(36, -27, G, "hn_blue2", "hn_rose", "hn_cyan")
    b.board(-50, 24, -27, top - 9, top + 5, "hn_cyan", "hn_milk")
    b.flat(-57, 57, -28, 34, top, b.flags("hn_conc", "hn_conc2", "hn_conc3", 14), "hn_blue2", 5, "hn_milk")
    for k in range(4):
        b.washing(-52 + k % 2 * 4, 28 - k % 2 * 3, -14 + k * 13, top, 19)
    b.tank(43, 18, top, 8, 10, "hn_patina", "hn_patina2", "hn_patina2")
    b.fan(43, -9, top, 6)
    return b


def nl_cistern():
    """Three water drums under pointed lids, a walkway round them."""
    b = start("neon", True, 100, 71)
    b.block(-56, 56, -24, 33, G, G + 18, b.brick("hn_slate", "hn_slate2", "hn_slate3", "hn_grout", 11, 5))
    b.roller(-6, 10, -24, G, 15, "hn_conc3")
    for i, (x, r, h, c, l) in enumerate(((-34, 20, 34, PAINT, TRIM), (5, 17, 26, "hn_sea", "hn_sea2"), (39, 16, 40, "hn_slate3", "hn_slate"))):
        y = 6 + i % 2 * 6
        z = G + 18
        b.tube(x, y, z, z + h, r, c)
        for q in range(z + 4, z + h, 8):
            b.tube(x, y, q, q + 1, r + 0.8, "hn_conc2")
        b.tube(x, y, z + h, z + h + 2, r + 2, "hn_conc")
        b.tube(x, y, z + h + 2, z + h + 14, r + 1, l, 3)
        for a in range(12):                                  # ribs down the lid
            q = a * math.tau / 12
            b.bar((x + math.cos(q) * (r + 1), y + math.sin(q) * (r + 1), z + h + 2), (x + math.cos(q) * 3, y + math.sin(q) * 3, z + h + 14), "hn_milk2")
        b.tube(x, y, z + h + 14, z + h + 17, 3, "hn_warm")
        b.bar((x + r // 2, y - r + 2, z), (x + r // 2, y - r + 2, z + h), "steel", 2)
    b.put(-56, 56, -24, -19, G + 18, G + 20, "hn_conc3")
    for x in range(-56, 56, 6):
        b.put(x, x + 1, -24, -23, G + 20, G + 28, "hazard")
    b.put(-56, 56, -24, -23, G + 28, G + 29, "hazard")
    for x, w in ((-50, 16), (18, 14)):
        b.pipe(x, -24, G, G + 18, "hn_patina", 5)
        b.put(x, x + w, -29, -24, G + 8, G + 13, "hn_patina")
    return b


def nl_bowl():
    """A skate hall: the roof itself is the bowl."""
    b = start("neon", True, 80, 73)
    top = G + 44
    b.block(-56, 56, -27, 33, G, top, b.panels("hn_plum3", "hn_plum", "hn_plum2", 28, 20))
    b.shop(-50, -14, -28, G, "hn_pink", "hn_cyan", "hn_pink", None, 18)
    b.roller(0, 34, -27, G, 26, PAINT, up=0.8)
    b.flat(-57, 57, -28, 34, top, b.flags("hn_conc", "hn_conc2", "hn_conc3", 18), "hn_plum2", 5, "hn_milk2")
    for cx, cy, r, d in ((-26, 3, 22, 16), (16, 6, 25, 20)):
        for i in range(-r, r + 1):
            for j in range(-r, r + 1):
                q = math.hypot(i, j) / r
                if q <= 1:
                    k = int(d * math.sqrt(1 - q * q))
                    b.put(cx + i, cx + i + 1, cy + j, cy + j + 1, top - k, top, 0)
                    b.put(cx + i, cx + i + 1, cy + j, cy + j + 1, top - k - 2, top - k, "hn_milk" if q > 0.93 else ("hn_sea3" if q > 0.8 else ("hn_slate3" if (i + j) % 13 else "hn_slate")))
    for i, c in enumerate(("hn_pink", "hn_warm", "hn_cyan")):    # paint across the floor of it
        for t in range(26):
            x = -38 + t * 2
            b.put(x, x + 2, 0, 1, 0, 1, "hn_conc3")
            y = 2 + i * 3 + int(math.sin(t * 0.4) * 5)
            h = b.heights()[x + b.ox, y + b.oy]
            b.put(x, x + 2, y, y + 2, h - 1, h, c)
    b.put(46, 54, -18, 24, top, top + 7, "wood_warm")
    for x in (-52, 50):
        b.put(x, x + 1, 28, 29, top, top + 30, "steel2")
        b.put(x - 4, x + 5, 27, 28, top + 28, top + 32, "lamp_white")
    return b


def _skater(b, x, y, z, coat, lean):
    """Somebody on a board, `lean` cells over to one side."""
    b.put(x - 6, x + 7, y - 2, y + 2, z, z + 2, "hn_pink")
    for q in (-4, 4):
        b.put(x + q - 1, x + q + 1, y - 2, y + 2, z - 1, z, "dark")
    b.bar((x - 3, y - 1, z + 2), (x - 1 + lean // 2, y - 1, z + 9), "hn_ink", 3)
    b.bar((x + 3, y - 1, z + 2), (x + 1 + lean // 2, y - 1, z + 9), "hn_ink", 3)
    b.put(x - 3 + lean, x + 4 + lean, y - 2, y + 3, z + 9, z + 18, coat)
    b.bar((x - 3 + lean, y, z + 15), (x - 10 + lean, y, z + 18), coat, 2)
    b.bar((x + 3 + lean, y, z + 15), (x + 10 + lean, y, z + 13), coat, 2)
    b.ball(x + lean * 1.3, y, z + 21, 3.4, 3.4, 3.6, "hn_milk")


def nl_ramp():
    """A skate park on a workshop: a timber half pipe, a rail and a box."""
    b = start("neon", True, 104, 73)
    top = G + 40
    b.block(-56, 56, -27, 33, G, top, b.panels("hn_plum3", "hn_plum", "hn_plum2", 28, 20))
    b.shop(-50, -14, -28, G, "hn_pink", "hn_cyan", "hn_pink", None, 18)
    b.roller(0, 34, -27, G, 26, PAINT, up=0.8)
    b.flat(-57, 57, -28, 34, top, b.flags("hn_conc2", "hn_conc", "hn_conc3", 18), "hn_plum2", 5, "hn_milk2")
    t, _r = b.lap("wood_warm", "wood_warm2", "bark", 6)(110, 60, 0, 0)
    y0, y1 = -8, 30                                          # the pipe runs north, its end open to the street
    for i in range(-52, 25):
        q = max(0, abs(i + 14) - 13) / 25.0
        h = 2 + int(26 * (1 - math.sqrt(max(1 - q * q, 0)))) if q < 1 else 28
        b.put(i, i + 1, y0, y1, top, top + h, "wood_warm2")
        for j in range(y1 - y0):
            b.g[i + b.ox, y0 + j + b.oy, top + h - 1] = t[i + 52, j]
        b.put(i, i + 1, y0, y0 + 2, top, top + h, "hn_ink")
        b.put(i, i + 1, y0 - 1, y0 + 1, top + h - 2, top + h, TRIM)      # its painted edge
        if (i + 52) % 11 == 0 and h > 10:                    # props under it
            b.put(i, i + 2, y0 - 1, y0, top, top + h - 2, "wood_warm")
    for x in (-52, 23):                                      # steel along both lips
        b.put(x, x + 2, y0, y1, top + 27, top + 30, "steel")
    _skater(b, 14, 10, top + 30, "hn_cyan", -2)
    _skater(b, -20, 0, top + 4, "hn_rose", 4)
    b.put(32, 52, 10, 28, top, top + 9, PAINT)               # a box to jump, chalked over
    b.put(31, 53, 9, 29, top + 9, top + 11, "hn_milk2")
    b.put(38, 46, 18, 20, top + 10, top + 11, "hn_pink")
    b.put(41, 43, 14, 24, top + 10, top + 11, "hn_pink")
    for x in (30, 50):                                       # a rail
        b.put(x, x + 2, -14, -12, top, top + 9, "steel2")
    b.put(26, 55, -14, -12, top + 9, top + 11, "hazard")
    for x in (-54, 52):
        b.put(x, x + 1, 31, 32, top, top + 44, "steel2")
        b.put(x - 4, x + 5, 30, 31, top + 42, top + 46, "lamp_white")
    b.cut(-12)
    return b


def nl_nursery():
    """A plant shop: a little glass dome among beds of seedlings."""
    b = start("neon", True, 90, 79)
    top = G + 36
    b.block(-56, 56, -26, 33, G, top, b.lap("hn_patina", "hn_patina", "hn_patina2", 7))
    b.shop(-34, 34, -27, G, "hn_lilac", "hn_lilac", "hn_milk", "hn_patina2", 18)
    for x in (-52, 40):
        b.window(x, G + 8, -26, 12, 18, "arch", "hn_milk", True, "hn_cyan")
        b.planter(x, x + 12, -26, G + 6)
    b.flat(-57, 57, -27, 34, top, b.lap("wood_warm", "wood_warm2", "bark", 7), "hn_patina2", 5, "hn_milk")
    b.ball(0, 6, top, 23, 23, 14, "leaf2")                       # what grows inside shows between the ribs
    for _i in range(60):
        a, q = b.r.random() * math.tau, b.r.random() * 20
        b.ball(math.cos(a) * q, 6 + math.sin(a) * q, top + 14 - q * 0.4, 2.4, 2.4, 3, b.r.choice(("leaf1", "leaf3", "oru_orchid", "leaf3")))
    for a in range(12):
        q = a * math.tau / 12
        p = None
        for t in range(9):
            u = t / 8 * math.pi / 2
            n = (math.cos(q) * math.cos(u) * 26, 6 + math.sin(q) * math.cos(u) * 26, top + math.sin(u) * 26)
            if p:
                b.bar(p, n, "hn_milk", 1)
            p = n
    for z in (8, 17):
        r = math.sqrt(26 * 26 - z * z)
        for i in range(90):
            q = i * math.tau / 90
            b.dot(math.cos(q) * r, 6 + math.sin(q) * r, top + z, "hn_milk")
    for k in range(3):
        b.bed(-53, -30, -18 + k * 16, -8 + k * 16, top, "hn_ink", (("leaf1", "leaf2"), ("oru_plum", "leaf2"), ("leaf3", "leaf1"))[k], (("ter_flower", "hn_pink"), ("oru_orchid", "oru_pale"), ("hn_rose", "ivory"))[k], 7)
        b.bed(30, 53, -18 + k * 16, -8 + k * 16, top, "hn_ink", (("leaf3", "leaf2"), ("leaf1", "leaf3"), ("oru_plum", "oru_lilac2"))[k], (("hn_rose", "ivory"), ("hazard", "fire_orange"), ("hn_cyan", "oru_pale"))[k], 7)
    return b


def nl_arcade():
    """A games hall with a grinning face in neon lying across its roof."""
    b = start("neon", True, 80, 83)
    top = G + 44
    b.block(-56, 56, -27, 33, G, top, b.tiles("hn_ink", "hn_ink2", "umbra_black2", 9, c="hn_slate2"))
    for i, c in enumerate(("hn_pink", "hn_warm", "hn_cyan")):
        b.put(-56 + i * 3, 56 - i * 3, -28, -27, top - 6 - i * 4, top - 4 - i * 4, c)
        for x in (-56 + i * 3, 54 - i * 3):
            b.put(x, x + 2, -28, -27, G, top - 4 - i * 4, c)
    b.shop(-34, 34, -28, G, "hn_lilac", "hn_cyan", "hn_pink", None, 14)
    b.flat(-57, 57, -28, 34, top, b.panels("hn_ink", "hn_ink2", "umbra_black2", 19, 15, None), "hn_ink2", 5, "hn_lilac")
    face = ("..X.....X..", "...X...X...", "..XXXXXXX..", ".XXoXXXoXX.", "XXXXXXXXXXX", "X.XXXXXXX.X", "X.X.....X.X", "...XX.XX...")
    for j, row in enumerate(face):
        for i, q in enumerate(row):
            if q != ".":
                x, y = -28 + i * 5, 24 - j * 5
                b.put(x, x + 4, y - 4, y, top, top + 3, "hn_ink")
                b.put(x, x + 4, y - 4, y, top + 3, top + 4, "hn_warm" if q == "o" else PAINT)
                b.put(x + 1, x + 3, y - 3, y - 1, top + 4, top + 5, "hn_warm" if q == "o" else "hn_pink")
    b.fan(44, 16, top, 7)
    b.fan(-44, 16, top, 7)
    b.duct(-52, -34, -16, top)
    b.hut(44, -10, top, b.tiles("hn_ink", "hn_ink2", "umbra_black2", 9), "hn_conc3", "hn_cyan", 18, 14, 22)
    b.cut(-20)
    return b


HOUSES = {"neon": (("gate", n_gate), ("pods", n_pods), ("tenement", n_tenement), ("glass", n_glass), ("steps", n_steps), ("bath", n_bath), ("data", n_data), ("court", n_court), ("stack", n_stack), ("dome", n_dome), ("drums", n_drums),
    ("low_gables", nl_gables), ("low_saw", nl_saw), ("low_garage", nl_garage), ("low_terrace", nl_terrace), ("low_vaults", nl_vaults), ("low_shrine", nl_shrine),
    ("low_laundry", nl_laundry), ("low_cistern", nl_cistern), ("low_bowl", nl_bowl), ("low_ramp", nl_ramp), ("low_nursery", nl_nursery), ("low_arcade", nl_arcade)),
    "hive": city_hive.HOUSES,
    "rust": city_rust.HOUSES,
    "ice": city_ice.HOUSES,
    "sand": city_sand.HOUSES,
    "glass": city_glass.HOUSES}
REGULAR = {}                      # look -> the ordinary housing, most of a street; the rest are its feature buildings
for _look in HOUSES:
    _home = [(n, lambda n=n: city_plain.home(start, "neon", n)) for n in city_plain.HOMES]
    if _look == "neon":
        REGULAR[_look] = [n for n, _f in _home] + ["tenement", "steps", "low_garage", "low_gables"]
    else:
        _home += [(n, f) for n, f in HOUSES["neon"] if n in city_skins.TAKES]
        _home = [(n, city_skins.dress(_look, f)) for n, f in _home if n not in dict(HOUSES[_look])]
        REGULAR[_look] = [n for n, _f in _home]
    HOUSES[_look] = tuple(HOUSES[_look]) + tuple(_home)
MODELS = {"vx_ho_%s_%s" % (look, n): f for look, l in HOUSES.items() for n, f in l}
SHOW = (("#a5517f", "#6f3558"), ("#3f86a0", "#2b5c70"), ("#c58a3e", "#865a28"), ("#5f6fb8", "#404b80"))


def main():
    args = sys.argv[1:]
    sheet = args[args.index("--look") + 1] if "--look" in args else None
    want = [a for a in args if not a.startswith("--") and a != sheet]
    names = [n for n in MODELS if not want or any(w in n for w in want)]
    pics = []
    for i, n in enumerate(names):
        b = MODELS[n]()
        if sheet:
            pics.append(b.picture(SHOW[i % 4]))
        else:
            mb, slabs = b.save(n)
            print("%s: %d high, %d slabs, %.1f MB" % (n, b.heights().max(), len(slabs), mb), slabs)
    if sheet:
        from PIL import Image
        cols = min(4, len(pics))
        rows = [pics[i:i + cols] for i in range(0, len(pics), cols)]
        hs = [max(p.shape[0] for p in r) for r in rows]
        out = np.full((sum(hs), cols * 480, 3), 58, np.uint8)
        y = 0
        for r, h in zip(rows, hs):
            for i, p in enumerate(r):
                out[y + h - p.shape[0]:y + h, i * 480:i * 480 + p.shape[1]] = p
            y += h
        Image.fromarray(out).save(sheet)
    else:
        V.write_palette()


if __name__ == "__main__":
    main()
