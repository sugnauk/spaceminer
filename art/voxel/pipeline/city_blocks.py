"""Galaxy at Large: what makes a capital one city with a shape of its own
(planets/city_form.gd says where it all stands): the housing blocks between
and round its districts in five looks, the city's edge (a quay, a crater
lip, a dome's sill and ribs, a fort wall, a crystal hedge), the bridge over
its river and one landmark for each kind of city.

Run from the repo root:
    python3 art/voxel/pipeline/city_blocks.py [names...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces.

| Model | Size | What |
|---|---|---|
| vx_cb_block_<look>, _v2.._v4 | 62x44 | four storeyed blocks, roofs worked right over |
| vx_cb_low_<look>, _v2 | 60x30 | a low row for the side nearest the camera |
| vx_cb_rim_<edge>, _v2 | 16x16 | one tile of the city's edge |
| vx_cb_post_<edge> | | stands every few tiles along it |
| vx_cb_furnace | 112x92x120 | the Great Furnace |
| vx_cb_light | 34x34x130 | harbour light |
| vx_cb_catcher | 40x40x120 | wind tower |
| vx_cb_spire, _v2, _v3 | | giant crystals |
| vx_cb_still | 60x50x90 | the marsh city's purifier |
| vx_cb_span | 16x112x14 | bridge deck side rail with lamps |

Looks: neon, rust, sand, ice, glass. Edges: bank, quay, crater, dome, fort,
crystal.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

line3 = KL.line3

# wall, second wall, roof, roof edge, trim light, second light, lit windows
LOOKS = {
    "neon": ("umbra_black", "gunmetal2", "gunmetal", "steel2", "cyan_dim", "umbra_seam", ("window_dim", "cyan_dim", "engine_dim")),
    "rust": ("ter_basalt", "opt_iron", "gunmetal2", "copper", "fire_orange", "lamp_amber", ("window_dim", "fire_yellow", "window_dim")),
    "sand": ("ter_sand", "fabric_oat2", "ter_dirt", "fabric_oat", "lamp_amber", "teal_glow", ("window_dim", "window_dim", "fire_yellow")),
    "ice": ("white2", "steel", "ter_dust", "white", "cyan_dim", "lamp_amber", ("window_dim", "window_dim", "cyan_dim")),
    "glass": ("oru_indigo2", "oru_stone2", "oru_indigo", "oru_lilac2", "umbra_seam", "cyan_dim", ("cyan_dim", "oru_glow2", "umbra_seam")),
}


def windows(m, x0, x1, y0, y1, z0, z1, lit, rnd, dark="glass"):
    """Storeys of windows on the south face, a few down the sides."""
    for z in range(int(z0) + 2, int(z1) - 1):
        if (z - int(z0)) % 6 not in (2, 3, 4):
            continue
        for x in range(int(x0) + 2, int(x1) - 2):
            if (x - int(x0)) % 5 in (0, 1):
                continue
            k = random.Random(((x - int(x0)) // 5) * 91 + ((z - int(z0)) // 6) * 17 + int(x0 * 3 + y0 * 7 + z1)).random()
            K.vox(m, x + 0.5, y0 + 0.5, z, lit[int(k * 97) % len(lit)] if k < 0.52 else dark)
        for y in range(int(y0) + 3, int(y1) - 2):
            if (y - int(y0)) % 6 < 3:
                for x in (x0 + 0.5, x1 - 0.5):
                    K.vox(m, x, y + 0.5, z, "window_dim" if rnd.random() < 0.3 else dark)


def mass(m, x0, y0, x1, y1, z0, z1, L, rnd, second=False):
    """One storeyed block: walls, windows, floor bands, a parapet roof."""
    wall, wall2, roof, edge, glow, glow2, lit = L
    m.box(x0, y0, z0, x1, y1, z1, wall2 if second else wall)
    windows(m, x0, x1, y0, y1, z0, z1, lit, rnd)
    for z in range(int(z0) + 6, int(z1) - 2, 6):
        m.box(x0, y0, z, x1, y0 + 1, z + 1, edge if (z - int(z0)) % 12 == 0 else wall2)
    m.box(x0, y0, z1 - 1, x1, y1, z1, edge)
    m.box(x0 + 1, y0 + 1, z1 - 1, x1 - 1, y1 - 1, z1, 0)
    m.box(x0 + 1, y0 + 1, z1 - 2, x1 - 1, y1 - 1, z1 - 1, roof)
    for x in range(int(x0) + 6, int(x1) - 2, 8):                 # roofing seams
        m.box(x, y0 + 1, z1 - 2, x + 1, y1 - 1, z1 - 1, wall2)


def roof_kit(m, x0, y0, x1, y1, z, L, rnd, n=5):
    """What people put on a flat roof: tanks, huts, fans, pipes, plants, lines."""
    wall, wall2, roof, edge, glow, glow2, lit = L
    spots = [(x, y) for x in range(int(x0) + 6, int(x1) - 5, 11) for y in range(int(y0) + 6, int(y1) - 5, 11)]
    rnd.shuffle(spots)
    for i, (x, y) in enumerate(spots[:n]):
        kind = (i + rnd.randrange(2)) % 6
        if kind == 0:                                            # water tank on legs
            m.box(x - 3, y - 3, z, x + 3, y + 3, z + 3, "gunmetal2")
            m.cylinder((x, y, z + 3), 4, 6, "z", "pipe")
            m.cylinder((x, y, z + 8), 4, 2, "z", edge, r2=1.5)
        elif kind == 1:                                          # stair hut, door lit
            m.box(x - 4, y - 4, z, x + 4, y + 4, z + 7, wall2)
            m.box(x - 4.5, y - 4.5, z + 7, x + 4.5, y + 4.5, z + 8, edge)
            m.box(x - 1, y - 4, z, x + 1, y - 3, z + 5, "window_dim")
        elif kind == 2:                                          # air plant
            m.box(x - 5, y - 3, z, x + 5, y + 3, z + 4, "steel2")
            for k in (-2.5, 2.5):
                m.cylinder((x + k, y, z + 4), 2, 1, "z", "dark")
        elif kind == 3:                                          # roof garden
            m.box(x - 5, y - 4, z, x + 5, y + 4, z + 2, "wood_warm2")
            for k in range(26):
                K.vox(m, x + rnd.uniform(-4.5, 4.5), y + rnd.uniform(-3.5, 3.5), z + 2 + rnd.randrange(3), rnd.choice(("leaf1", "leaf2", "leaf3", "ter_flower")))
        elif kind == 4:                                          # skylight
            m.box(x - 4, y - 3, z, x + 4, y + 3, z + 2, edge)
            m.box(x - 3, y - 2, z + 1, x + 3, y + 2, z + 2, "window_dim")
        else:                                                    # mast and dish
            for k in range(12):
                K.vox(m, x, y, z + k, "steel2")
            K.vox(m, x, y, z + 12, "lamp_red")
            m.ellipsoid((x + 2, y - 2, z + 6), (2.6, 1.2, 2.6), "white2")
    # a pipe run and a washing line
    m.box(x0 + 2, y1 - 4, z, x1 - 2, y1 - 3, z + 1, "pipe")
    y = y0 + 3
    if x1 - x0 > 20:
        for k in (x0 + 4, x1 - 5):
            m.box(k, y, z, k + 1, y + 1, z + 5, "steel2")
        for x in range(int(x0) + 6, int(x1) - 6):
            K.vox(m, x + 0.5, y + 0.5, z + 5, "dark")
            if (x // 3) % 3:
                c = ("fabric_rust", "fabric_oat", "fabric_sage", "red")[(x // 3) % 4]
                K.vox(m, x + 0.5, y + 0.5, z + 4, c)
                K.vox(m, x + 0.5, y + 0.5, z + 3, c)


def front(m, x0, x1, y0, z, L, rnd):
    """The street side of a block: shutters, awnings, a balcony run, a sign."""
    wall, wall2, roof, edge, glow, glow2, lit = L
    x = int(x0) + 2
    while x < x1 - 9:
        kind = rnd.randrange(3)
        if kind == 0:
            m.box(x, y0, z, x + 8, y0 + 1, z + 6, "window_dim")
            for k in range(0, 8, 2):
                m.box(x + k, y0, z, x + k + 1, y0 + 1, z + 6, wall2)
            c = rnd.choice(("fabric_rust", "fabric_sage", "red", "fabric_oat"))
            for k in range(3):
                m.box(x - 1, y0 - 3 + k, z + 6 + k * 0.7, x + 9, y0 - 2 + k, z + 7 + k * 0.7, c if k % 2 == 0 else "fabric_oat")
        elif kind == 1:
            m.box(x, y0, z, x + 7, y0 + 1, z + 6, "dark")
            for k in range(1, 6, 2):
                m.box(x, y0 - 0.2, z + k, x + 7, y0 + 1, z + k + 1, "steel2")
        else:
            m.box(x + 2, y0, z, x + 6, y0 + 1, z + 5, "lamp_amber" if rnd.random() < 0.4 else "wood_warm2")
        x += 10


def build_block(look, v):
    L = LOOKS[look]
    rnd = random.Random(hash_of(look) + v * 31)
    wall, wall2, roof, edge, glow, glow2, lit = L
    H = (64, 84, 52, 74)[v]
    m = V.Model(66, 48, H + 20)
    m.box(-31, -21, 0, 31, 22, 3, "gunmetal2" if look != "sand" else "ter_dirt2")
    if v == 0:                                                   # an L with a yard
        mass(m, -30, 0, 30, 21, 3, H, L, rnd)
        mass(m, -30, -20, -6, 2, 3, int(H * 0.62), L, rnd, True)
        mass(m, 8, -20, 30, 2, 3, int(H * 0.4), L, rnd)
        roofs = [(-30, 0, 30, 21, H - 2, 6), (-30, -20, -6, 1, int(H * 0.62) - 2, 2), (8, -20, 30, 1, int(H * 0.4) - 2, 2)]
        front(m, -30, -6, -20, 3, L, rnd)
        front(m, 8, 30, -20, 3, L, rnd)
    elif v == 1:                                                 # a slab stepping back
        mass(m, -30, -20, 30, 21, 3, int(H * 0.42), L, rnd)
        mass(m, -26, -8, 22, 21, int(H * 0.42) - 2, int(H * 0.74), L, rnd, True)
        mass(m, -14, 2, 18, 21, int(H * 0.74) - 2, H, L, rnd)
        roofs = [(-30, -20, 30, -8, int(H * 0.42) - 2, 3), (-26, -8, 22, 2, int(H * 0.74) - 2, 3), (-14, 2, 18, 21, H - 2, 3)]
        front(m, -30, 30, -20, 3, L, rnd)
    elif v == 2:                                                 # four houses in a row
        roofs = []
        for i, x in enumerate((-30, -15, 1, 16)):
            h = int(H * (0.62, 0.95, 0.74, 0.5)[i])
            mass(m, x, -20 + (i % 2) * 3, x + 14.4, 21, 3, h, L, rnd, i % 2 == 1)
            roofs.append((x, -20 + (i % 2) * 3, x + 14, 21, h - 2, 2))
        front(m, -30, 30, -20, 3, L, rnd)
    else:                                                        # twin towers on a deck
        mass(m, -30, -20, 30, 21, 3, 20, L, rnd)
        mass(m, -28, -10, -4, 19, 18, H, L, rnd, True)
        mass(m, 6, -6, 28, 19, 18, int(H * 0.78), L, rnd)
        m.box(-4, 4, 38, 6, 9, 42, edge)                         # the bridge between
        m.box(-4, 4, 40, 6, 5, 41, "window_dim")
        roofs = [(-28, -10, -4, 19, H - 2, 3), (6, -6, 28, 19, int(H * 0.78) - 2, 3), (-30, -20, 30, -10, 18, 2)]
        front(m, -30, 30, -20, 3, L, rnd)
    for (x0, y0, x1, y1, z, n) in roofs:
        roof_kit(m, x0, y0, x1, y1, z, L, rnd, n)
    # a run of light under the eaves of the tallest, an upright sign
    x0, y0, x1, y1, z, _n = roofs[0] if v != 1 else roofs[2]
    m.box(x0, y0 - 0.2, z - 1, x1, y0 + 0.8, z, glow)
    sx = -18 + 12 * v
    for z in range(16, 34):
        for d in (0, 1, 2):
            K.vox(m, sx + 0.5, -23 + d + 0.5, z, (glow2 if z % 4 else "dark") if d < 2 else "dark")
    if look == "ice":
        snow(m, rnd)
    if look == "glass":
        for i in range(4):
            x, y = rnd.uniform(-26, 26), rnd.uniform(6, 18)
            shard(m, x, y, H * 0.5, rnd.uniform(14, 24), 2.6, "cyan_dim" if i % 2 else "oru_lilac")
    return m


def hash_of(s):
    return sum(ord(c) * (i + 3) for i, c in enumerate(s))


def snow(m, rnd):
    """Snow lies on everything that faces up."""
    h = m.heights()
    for i in range(m.sx):
        for j in range(m.sy):
            z = h[i, j]
            if 0 < z < m.sz - 1 and rnd.random() < 0.72:
                if m.g[i, j, z - 1] not in (V.M["window_dim"], V.M["lamp_red"], V.M["cyan_dim"]):
                    m.g[i, j, z - 1] = V.M["white" if rnd.random() < 0.8 else "ter_dust"]


def shard(m, x, y, z0, h, r, mat, lean=(0.0, 0.0), core="cyan"):
    X, Y, Z = m._grid()
    t = np.clip((Z - z0) / h, 0, 1)
    cx, cy = x + lean[0] * (Z - z0), y + lean[1] * (Z - z0)
    a = np.maximum(np.abs(X - cx), np.maximum(np.abs((X - cx) * 0.5 + (Y - cy) * 0.87), np.abs((X - cx) * 0.5 - (Y - cy) * 0.87)))
    rr = np.where(t < 0.72, r * (1 - 0.12 * t), r * (1 - 0.0864) * (1 - (t - 0.72) / 0.28))
    body = (Z >= z0) & (Z <= z0 + h) & (a <= rr)
    m.fill(body, mat)
    m.fill(body & ((X - cx) > rr * 0.35), "oru_lilac2" if mat != "oru_lilac2" else "oru_plum")
    m.fill(body & (np.abs(X - cx + rr * 0.2) < 0.6) & (Z > z0 + h * 0.1), "oru_pale")
    m.fill(body & (np.abs((Z - z0) % 13 - 6 + (X - cx) * 0.7) < 0.6), core)


def build_low(look, v):
    """Seen from behind and above: mostly roof, a lit back lane."""
    L = LOOKS[look]
    rnd = random.Random(hash_of(look) * 3 + v)
    m = V.Model(64, 34, 40)
    m.box(-31, -15, 0, 31, 15, 2, "gunmetal2" if look != "sand" else "ter_dirt2")
    n = 3 if v == 0 else 4
    w = 60 / n
    for i in range(n):
        x = -30 + w * i
        h = 14 + rnd.randrange(3) * 5
        y0 = -14 + rnd.randrange(3) * 2
        mass(m, x, y0, x + w - 0.6, 14, 2, h, L, rnd, i % 2 == 1)
        front(m, x, x + w, y0, 2, L, rnd)
        roof_kit(m, x, y0, x + w - 1, 14, h - 2, L, rnd, 3)
    if look == "ice":
        snow(m, rnd)
    return m


# ------------------------------------------------------------- the city's edge

def rough(m, z0, top, mats, seed, amp=4.0):
    """A tile of rock, every column its own height."""
    rnd = random.Random(seed)
    base = [[rnd.uniform(-1, 1) for _ in range(6)] for _ in range(6)]
    for i in range(m.sx):
        for j in range(m.sy):
            u, w = i * 5 / m.sx, j * 5 / m.sy
            a, b = int(u), int(w)
            fu, fw = u - a, w - b
            n = (base[a][b] * (1 - fu) + base[a + 1][b] * fu) * (1 - fw) + (base[a][b + 1] * (1 - fu) + base[a + 1][b + 1] * fu) * fw
            h = int(top + n * amp + rnd.uniform(-0.6, 0.6))
            for z in range(z0, min(h, m.sz - 1)):
                m.g[i, j, z] = V.M[mats[(z // 4 + (1 if n > 0.2 else 0)) % len(mats)]]


def build_rim(edge, v):
    rnd = random.Random(hash_of(edge) + v)
    if edge == "crater":
        m = V.Model(18, 18, 34)
        rough(m, 0, 24 if v == 0 else 18, ("ter_basalt", "ter_scorch", "ter_basalt", "smoke"), 5 + v, 6)
        for k in range(3):                                       # glowing cracks
            x, y = rnd.uniform(-7, 7), -9.0
            for z in range(2, 16):
                x += rnd.uniform(-0.8, 0.8)
                i, j = int(x + 9), 0
                while 0 <= i < 18 and j < 17 and m.g[i, j, z] == 0:
                    j += 1
                if 0 <= i < 18:
                    m.g[i, j, z] = V.M["fire_orange" if z < 9 else "fire_deep"]
        return m
    if edge == "crystal":
        m = V.Model(20, 20, 40)
        rough(m, 0, 6, ("ter_rego3", "oru_stone"), 3 + v, 3)
        for k in range(5):
            shard(m, rnd.uniform(-6, 6), rnd.uniform(-6, 6), 2, rnd.uniform(12, 32), rnd.uniform(1.8, 3.2), "oru_lilac" if k % 2 else "teal", (rnd.uniform(-0.14, 0.14), rnd.uniform(-0.1, 0.1)), "umbra_seam")
        return m
    m = V.Model(16, 16, 40 if edge == "fort" else 22)
    if edge == "fort":
        m.box(-8, -8, 0, 8, 8, 30, "ter_sand")
        for z in range(0, 30, 5):                                # courses
            m.box(-8, -8, z, 8, -7.2, z + 1, "ter_dirt")
            for x in range(-8 + (z // 5 % 2) * 4, 8, 8):
                m.box(x, -8, z, x + 1, -7.2, z + 5, "ter_dirt")
        m.box(-8, -8, 28, 8, 8, 30, "fabric_oat2")
        m.box(-8, -5, 30, 8, 5, 31, "ter_dirt")                  # the walk
        for x in ((-8, -3), (2, 7)):                             # battlements
            for y in ((-8, -5), (5, 8)):
                m.box(x[0], y[0], 30, x[1], y[1], 36, "ter_sand")
                m.box(x[0], y[0], 35, x[1], y[1], 36, "fabric_oat")
        if v:
            m.box(-2, -8, 12, 2, -7, 20, "window_dim")
            m.box(-3, -8.4, 20, 3, -7, 21, "fabric_oat")
    elif edge == "quay":
        m.box(-8, -8, 0, 8, 8, 6, "ter_conc2")
        m.box(-8, -8, 5, 8, 8, 6, "ter_conc")
        m.box(-8, -8, 2, 8, -7, 3, "ter_moss")
        for x in (-6, 2):
            m.box(x, -8, 0, x + 3, -7, 5, "bark")
        if v:
            m.cylinder((0, 0, 6), 2.6, 5, "z", "opt_iron")
            m.cylinder((0, 0, 10), 3.4, 1, "z", "opt_yellow2")
        else:
            m.box(-7, -1, 6, 7, 1, 11, 0)
            for x in (-7, 6):
                m.box(x, -1, 6, x + 1, 0, 13, "steel2")
            m.box(-8, -1, 12, 8, 0, 13, "opt_yellow2")
            m.box(-8, -1, 9, 8, 0, 10, "steel2")
    elif edge == "dome":
        m.box(-8, -8, 0, 8, 8, 8, "white2")
        m.box(-8, -8, 7, 8, 8, 8, "white")
        m.box(-8, -8, 3, 8, -7, 4, "cyan_dim")
        m.box(-8, -2, 8, 8, 2, 20, "glass")
        for x in (-8, 0):
            m.box(x, -3, 8, x + 1, 3, 20, "steel")
        m.box(-8, -3, 19, 8, 3, 21, "white")
        if v:
            m.box(-6, -7, 8, 5, -3, 10, "white")                 # snow piled on the sill
            m.box(-4, -6, 10, 3, -3, 11, "white")
    else:                                                        # bank: a planted parapet
        m.box(-8, -8, 0, 8, 8, 7, "gunmetal2")
        m.box(-8, -8, 6, 8, 8, 8, "ter_conc2")
        m.box(-6, -5, 7, 6, 5, 8, "ter_soil")
        m.box(-8, -8, 4, 8, -7, 5, "cyan_dim")
        for k in range(70 if v == 0 else 40):
            x, y = rnd.uniform(-6, 6), rnd.uniform(-5, 5)
            for z in range(8, 9 + rnd.randrange(6)):
                K.vox(m, x, y, z, rnd.choice(("leaf1", "leaf2", "leaf3")))
        for k in range(10):
            x = rnd.uniform(-7, 7)
            for z in range(7 - rnd.randrange(1, 5), 8):
                K.vox(m, x, -8.5 + 1, z, "leaf2")
    return m


def build_post(edge):
    if edge == "crater":                                         # a lava lamp of a tower
        m = V.Model(30, 30, 70)
        m.box(-12, -12, 0, 12, 12, 34, "ter_basalt")
        m.box(-9, -9, 34, 9, 9, 48, "opt_iron")
        for z in (12, 24, 40):
            m.box(-12.4, -12.4, z, 12.4, 12.4, z + 2, "opt_iron")
        for x in (-6, 0, 6):
            m.box(x - 1, -12.6, 4, x + 1, -11, 11, "fire_orange")
        m.cylinder((0, 0, 48), 9, 6, "z", "copper", r2=12)
        m.cylinder((0, 0, 53), 10, 1, "z", "fire_yellow")
        for k in range(7):
            m.ellipsoid((math.cos(k * 2.4) * 4, math.sin(k * 2.4) * 4, 55 + k), (3.4 - k * 0.3, 3.4 - k * 0.3, 3.2), ("fire_yellow", "fire_orange", "fire_deep")[k % 3])
        return m
    if edge == "dome":                                           # a rib that leans in overhead
        m = V.Model(22, 60, 100)
        m.box(-7, -26, 0, 7, -12, 14, "white2")
        m.box(-8, -27, 12, 8, -11, 15, "steel2")
        for k in range(60):
            a = k / 59 * 1.15
            y, z = -20 + 74 * (1 - math.cos(a)) * 0.62, 14 + 86 * math.sin(a) * 0.98
            m.box(-3, y - 3, z - 2, 3, y + 3, z + 1, "white" if k % 9 else "cyan_dim")
            m.box(-1, y - 4, z - 2, 1, y - 3, z, "steel2")
        return m
    if edge == "fort":
        m = V.Model(44, 44, 74)
        m.cylinder((0, 0, 0), 20, 52, "z", "ter_sand", r2=17)
        for z in range(6, 52, 9):
            m.cylinder((0, 0, z), 19.4 - z * 0.05, 1, "z", "ter_dirt", r2=19.4 - z * 0.05)
        m.cylinder((0, 0, 50), 19, 4, "z", "fabric_oat2")
        m.cylinder((0, 0, 54), 15, 4, "z", 0)
        for k in range(10):
            a = k * math.tau / 10
            m.box(math.cos(a) * 17 - 2.5, math.sin(a) * 17 - 2.5, 54, math.cos(a) * 17 + 2.5, math.sin(a) * 17 + 2.5, 60, "ter_sand")
        for k in (-1, 0, 1):
            m.box(k * 9 - 1.5, -20, 24, k * 9 + 1.5, -15, 33, "window_dim")
        m.cylinder((0, 0, 54), 2, 14, "z", "wood_warm2")
        m.cylinder((0, 0, 64), 7, 5, "z", "fabric_rust", r2=1)
        m.box(-3, -3, 56, 3, 3, 61, "lamp_amber")
        return m
    if edge == "quay":                                           # a harbour crane
        m = V.Model(70, 34, 84)
        for x in (-12, 10):
            for y in (-10, 8):
                m.box(x, y, 0, x + 3, y + 3, 44, "opt_yellow2")
        for z in (6, 24, 42):
            m.box(-12, -10, z, 13, -8, z + 2, "opt_iron")
            m.box(-12, 9, z, 13, 11, z + 2, "opt_iron")
        m.box(-13, -11, 44, 14, 12, 50, "opt_yellow")
        m.box(-10, -10, 50, 2, 6, 62, "opt_yellow2")
        m.box(-9, -11, 54, 1, -9, 60, "window_dim")
        line3(m, (2, 0, 52), (32, 0, 74), "opt_yellow", r=1.7)
        line3(m, (-4, 0, 62), (-4, 0, 78), "opt_iron", r=1.2)
        line3(m, (-4, 0, 78), (32, 0, 75), "dark", r=0.5)
        line3(m, (31, 0, 73), (31, 0, 46), "dark", r=0.5)
        m.box(26, -3, 38, 34, 3, 45, "fabric_rust")
        K.vox(m, 32, 0, 77, "lamp_red")
        return m
    if edge == "crystal":
        m = V.Model(40, 40, 92)
        rough(m, 0, 5, ("ter_rego3", "oru_stone"), 9, 4)
        rnd = random.Random(8)
        shard(m, 0, 2, 0, 88, 8.5, "oru_lilac", (0.03, 0.0), "umbra_seam")
        for k in range(6):
            a = k * 1.05
            shard(m, math.cos(a) * 9, math.sin(a) * 9, 0, rnd.uniform(20, 48), rnd.uniform(3, 5), "teal" if k % 2 else "oru_lilac2", (math.cos(a) * 0.2, math.sin(a) * 0.12), "cyan")
        return m
    m = V.Model(20, 20, 66)                                      # bank: a tall lamp
    m.box(-7, -7, 0, 7, 7, 8, "gunmetal2")
    m.box(-7, -7, 7, 7, 7, 9, "steel2")
    m.box(-1.5, -1.5, 9, 1.5, 1.5, 54, "opt_iron")
    for z in (20, 36):
        m.box(-3, -3, z, 3, 3, z + 2, "steel2")
    m.box(-5, -5, 52, 5, 5, 54, "steel2")
    m.box(-3.5, -3.5, 54, 3.5, 3.5, 61, "window_dim")
    m.box(-1.5, -4, 54, 1.5, 4, 61, "lamp_amber")
    m.box(-5, -5, 61, 5, 5, 63, "steel2")
    return m


# --------------------------------------------------------------- the landmarks

def build_furnace():
    m = V.Model(116, 96, 126)
    m.box(-54, -44, 0, 54, 44, 8, "ter_basalt")
    m.box(-54, -44, 7, 54, 44, 9, "opt_iron")
    m.cylinder((0, 6, 9), 36, 40, "z", "opt_iron", r2=30)
    m.cylinder((0, 6, 49), 30, 30, "z", "ter_basalt", r2=20)
    m.cylinder((0, 6, 79), 22, 8, "z", "opt_iron", r2=26)
    m.cylinder((0, 6, 82), 22, 5, "z", 0)
    m.cylinder((0, 6, 80), 22, 3, "z", "liq_lava")
    for z in (18, 34, 52, 66):
        r = 36.5 - (z - 9) * 0.16 if z < 49 else 31 - (z - 49) * 0.34
        m.cylinder((0, 6, z), r + 1, 3, "z", "copper")
        m.cylinder((0, 6, z + 1), r + 1.4, 1, "z", "gunmetal2")
    X, Y, Z = m._grid()
    for x in (-18, 0, 18):                                       # the tapping mouths, their light on the floor
        door = (np.abs(X - x) < 6) & (Z > 9) & (Z < 22 - np.abs(X - x) * 0.4) & (Y < -14)
        m.fill(door & (m.g > 0), "fire_yellow")
        m.box(x - 2, -44, 8, x + 2, -24, 9, "liq_lava")
        m.box(x - 7.5, -27, 9, x - 6, -22, 24, "opt_iron")
        m.box(x + 6, -27, 9, x + 7.5, -22, 24, "opt_iron")
        m.box(x - 8, -27, 23, x + 8, -22, 26, "opt_yellow2")
    for sx in (-1, 1):                                           # stacks and stoves
        for i, y in enumerate((-10, 14, 34)):
            m.cylinder((sx * 45, y, 9), 7, 56 + i * 16, "z", "ter_basalt", r2=5.5)
            m.cylinder((sx * 45, y, 58 + i * 16), 6.6, 4, "z", "copper")
            m.cylinder((sx * 45, y, 64 + i * 16), 4.4, 2, "z", "fire_orange")
            line3(m, (sx * 40, y, 40 + i * 6), (sx * 24, y * 0.5 + 4, 46 + i * 5), "pipe", r=2.2)
    line3(m, (-52, -34, 10), (-14, -4, 90), "opt_yellow", r=2.0)  # the skip hoist
    line3(m, (-46, -36, 10), (-8, -6, 90), "opt_yellow", r=2.0)
    m.box(-36, -26, 40, -26, -18, 50, "opt_yellow2")
    m.box(28, -40, 9, 50, -26, 22, "opt_iron")                   # control house
    m.box(29, -41, 14, 49, -39, 19, "window_dim")
    m.box(27, -41, 22, 51, -25, 24, "copper")
    return m


def build_light():
    m = V.Model(44, 44, 136)
    m.cylinder((0, 0, 0), 20, 6, "z", "ter_conc2")
    m.cylinder((0, 0, 5), 19, 2, "z", "ter_conc")
    for i in range(10):
        m.cylinder((0, 0, 7 + i * 9), 13 - i * 0.7, 9, "z", "white2" if i % 2 else "war_red2", r2=13 - (i + 1) * 0.7)
    for i, z in enumerate((24, 46, 68)):
        m.box(-1.5, -14, z, 1.5, 0, z + 5, "window_dim")
    m.cylinder((0, 0, 97), 11, 3, "z", "gunmetal2")
    m.cylinder((0, 0, 100), 6, 13, "z", "lamp_white")
    for k in range(8):
        a = k * math.tau / 8
        m.box(math.cos(a) * 7 - 0.6, math.sin(a) * 7 - 0.6, 100, math.cos(a) * 7 + 0.6, math.sin(a) * 7 + 0.6, 114, "steel2")
        m.box(math.cos(a) * 10 - 0.6, math.sin(a) * 10 - 0.6, 100, math.cos(a) * 10 + 0.6, math.sin(a) * 10 + 0.6, 105, "steel2")
    m.cylinder((0, 0, 113), 9, 9, "z", "war_red2", r2=1)
    for z in range(121, 130):
        K.vox(m, 0, 0, z, "steel")
    K.vox(m, 0, 0, 130, "lamp_red")
    return m


def build_catcher():
    m = V.Model(56, 56, 126)
    m.box(-24, -24, 0, 24, 24, 22, "ter_sand")
    m.box(-25, -25, 20, 25, 25, 23, "fabric_oat2")
    for x in (-15, 0, 15):
        m.box(x - 4, -24.6, 2, x + 4, -22, 14, "window_dim")
        m.box(x - 5, -25, 14, x + 5, -23, 16, "ter_dirt")
    m.box(-15, -13, 22, 15, 15, 88, "ter_sand")
    for z in range(28, 84, 8):
        m.box(-15.4, -13.4, z, 15.4, 15.4, z + 1, "ter_dirt")
    for k in range(-12, 13, 8):                                  # the wind slots
        m.box(k - 2, -13.6, 60, k + 2, -8, 84, "dark")
        m.box(k - 0.5, -13.6, 60, k + 0.5, -12.4, 84, "wood_warm2")
    m.box(-18, -16, 88, 18, 18, 92, "fabric_oat2")
    m.ellipsoid((0, 1, 92), (14, 14, 16), "teal")
    m.ellipsoid((-4, -3, 98), (4, 4, 5), "teal_glow")
    for z in range(107, 118):
        K.vox(m, 0, 1, z, "brass")
    m.ellipsoid((0, 1, 119), (2, 2, 2), "lamp_amber")
    for i, x in enumerate((-22, 22)):                            # sails
        line3(m, (x * 0.7, -13, 80), (x * 1.15, -25, 24), "wood_warm2", r=0.6)
        for k in range(20):
            t = k / 19
            m.box(x * (0.72 + 0.4 * t) - 3 - 3 * t, -13 - 11 * t, 78 - 50 * t, x * (0.72 + 0.4 * t) + 3 + 3 * t, -12 - 11 * t, 80 - 50 * t, "fabric_rust" if k % 6 < 3 else "fabric_oat")
    return m


def build_spire(v):
    H = (150, 104, 74)[v]
    m = V.Model(64, 60, H + 6)
    rnd = random.Random(40 + v)
    rough(m, 0, 4, ("ter_rego3", "oru_stone"), 20 + v, 5)
    shard(m, 0, 2, 0, H, 13 - v * 2, "oru_lilac" if v != 1 else "teal", (0.04 * (v - 1), 0.0), "umbra_seam")
    for k in range(9):
        a = k * 0.7 + v
        r = 12 + rnd.uniform(0, 6)
        shard(m, math.cos(a) * r, math.sin(a) * r, 0, H * rnd.uniform(0.18, 0.5), rnd.uniform(3, 6), ("teal", "oru_lilac2", "oru_lilac")[k % 3], (math.cos(a) * 0.22, math.sin(a) * 0.14), "cyan")
    return m


def build_still():
    m = V.Model(80, 64, 110)
    for x in (-32, 30):
        for y in (-26, 24):
            m.box(x, y, 0, x + 3, y + 3, 26, "bark2")
    m.box(-36, -29, 24, 36, 29, 28, "wood_warm2")
    m.cylinder((-14, 4, 28), 18, 40, "z", "opt_iron")
    m.ellipsoid((-14, 4, 68), (18, 18, 14), "copper")
    X, Y, Z = m._grid()
    m.fill((np.abs(X + 14) < 5) & (Y < -8) & (Z > 34) & (Z < 62) & (m.g > 0), "liq_acid")
    line3(m, (-14, 4, 80), (6, 4, 96), "pipe", r=3)
    line3(m, (6, 4, 96), (20, 4, 66), "pipe", r=3)
    m.cylinder((20, 4, 28), 12, 38, "z", "teal")
    for z in (32, 46, 60):
        m.cylinder((20, 4, z), 13, 2, "z", "steel2")
    m.box(-34, -28, 28, -20, -18, 42, "wood_warm")
    m.box(-32, -29, 32, -23, -27, 38, "window_dim")
    m.box(-36, -30, 42, -18, -16, 45, "fabric_sage")
    m.cylinder((32, 20, 28), 3, 60, "z", "opt_iron")
    m.cylinder((32, 20, 86), 3.4, 3, "z", "fire_orange")
    return m


def build_span():
    """One side of the bridge: a steel parapet that arches over, lamps on it."""
    m = V.Model(12, 200, 34)
    for y in range(-99, 100):
        z = 6 + 18 * (1 - (y / 99.0) ** 2)
        m.box(-2, y, z - 2, 2, y + 1, z + 1, "opt_iron")
        if y % 16 == 0:
            m.box(-1.5, y, 0, 1.5, y + 2, z, "steel2")
    m.box(-4, -99, 0, 4, 99, 4, "gunmetal2")
    m.box(-4, -99, 3, 4, 99, 5, "steel2")
    for y in (-72, -24, 24, 72):
        m.box(-1, y, 5, 1, y + 2, 32 if abs(y) < 30 else 28, "steel2")
        m.box(-2, y - 1, 28, 2, y + 3, 32, "lamp_amber")
    return m


MODELS = {}
for _l in LOOKS:
    for _v in range(4):
        MODELS["vx_cb_block_%s%s" % (_l, "_v%d" % (_v + 1) if _v else "")] = lambda l=_l, v=_v: build_block(l, v)
    for _v in range(2):
        MODELS["vx_cb_low_%s%s" % (_l, "_v%d" % (_v + 1) if _v else "")] = lambda l=_l, v=_v: build_low(l, v)
for _e in ("bank", "quay", "crater", "dome", "fort", "crystal"):
    for _v in range(2):
        MODELS["vx_cb_rim_%s%s" % (_e, "_v%d" % (_v + 1) if _v else "")] = lambda e=_e, v=_v: build_rim(e, v)
    MODELS["vx_cb_post_" + _e] = lambda e=_e: build_post(e)
for _v in range(3):
    MODELS["vx_cb_spire%s" % ("_v%d" % (_v + 1) if _v else "")] = lambda v=_v: build_spire(v)
for _n, _b in (("furnace", build_furnace), ("light", build_light), ("catcher", build_catcher), ("still", build_still), ("span", build_span)):
    MODELS["vx_cb_" + _n] = _b


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_cb_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        if n.startswith("vx_cb_post") or n in ("vx_cb_span", "vx_cb_still"):
            m.extra["true_shade"] = True                         # light passes under them
        m.g[:, :, -1] = 0                                        # a full top layer would draw dark
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
