"""Galaxy at Large: what makes a capital one city with a shape of its own
(planets/city_form.gd says where it all stands): the housing blocks between
and round its districts in five looks and the bridge over its river. Every look
has houses of its own since (city_houses.py): these are only drawn for one that
has none. The city's edge and its landmark: city_edges.py.

Run from the repo root:
    python3 art/voxel/pipeline/city_blocks.py [names...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces.

| Model | Size | What |
|---|---|---|
| vx_cb_block_<look>, _v2.._v6 | 78x62 | six storeyed blocks, 3 to 8 floors (BLOCKS), roofs worked right over |
| vx_cb_low_<look>, _v2 | 78x46 | a low row for the side nearest the camera |
| vx_cb_span | 16x112x14 | bridge deck side rail with lamps |

Looks: neon, rust, sand, ice, glass.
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


S = 21                            # a storey; a person is 26 voxels with the hat on


def windows(m, x0, x1, y0, y1, z0, z1, lit, rnd, wall2, edge):
    """Storeys of windows as wide as a person is tall on the south face: most
    dark, some lit, blinds, plants, a balcony or an air unit under a few."""
    W = 12
    n = max(1, int((x1 - x0 - 4) // W))
    off = (x1 - x0 - n * W) / 2.0
    z = z0
    while z + S <= z1 + 1:
        for i in range(n):
            x = x0 + off + i * W + 2
            k = random.Random(i * 91 + int(z) * 17 + int(x0 * 3 + y0 * 7 + z1)).random()
            m.box(x - 1, y0, z + 5, x + 9, y0 + 1, z + 17, "dark")
            m.box(x, y0, z + 6, x + 8, y0 + 1, z + 16, lit[int(k * 97) % len(lit)] if k < 0.56 else "glass")
            m.box(x + 3.5, y0, z + 6, x + 4.5, y0 + 1, z + 16, wall2)
            j = int(k * 1000) % 9
            if j == 0:                                           # a balcony with something on it
                m.box(x - 2, y0 - 4, z + 3, x + 10, y0, z + 4, edge)
                for q in range(0, 12, 2):
                    m.box(x - 2 + q, y0 - 4, z + 4, x - 1 + q, y0 - 3, z + 8, "steel2")
                m.box(x - 2, y0 - 4, z + 8, x + 10, y0 - 3, z + 9, "steel2")
                for q in range(9):
                    K.vox(m, x + rnd.uniform(-1, 8), y0 - 1.5, z + 4 + rnd.randrange(4), rnd.choice(("leaf1", "leaf2", "leaf3", "ter_flower")))
            elif j == 1:                                         # an air unit and its drip
                m.box(x + 1, y0 - 3, z + 1, x + 8, y0, z + 5, "steel2")
                m.box(x + 2, y0 - 3.2, z + 2, x + 5, y0 - 2, z + 4, "dark")
            elif j == 2:                                         # a blind half down
                m.box(x, y0, z + 11, x + 8, y0 + 1, z + 16, ("fabric_oat", "fabric_rust", "fabric_sage")[int(k * 7) % 3])
            elif j == 3:                                         # washing
                for q, c in ((0, "fabric_oat"), (3, "red"), (6, "fabric_sage")):
                    m.box(x + q, y0 - 2, z + 2, x + q + 2, y0 - 1, z + 5, c)
        z += S


def mass(m, x0, y0, x1, y1, z0, z1, L, rnd, second=False):
    """One storeyed block: walls, windows, floor bands, pipes, a parapet roof."""
    wall, wall2, roof, edge, glow, glow2, lit = L
    m.box(x0, y0, z0, x1, y1, z1, wall2 if second else wall)
    windows(m, x0, x1, y0, y1, z0, z1, lit, rnd, wall if second else wall2, edge)
    z = z0 + S
    while z < z1 - 8:
        m.box(x0, y0 - 1, z - 1, x1, y0 + 1, z + 1, edge if int((z - z0) / S) % 2 == 0 else (wall if second else wall2))
        z += S
    px = x0 + 1 if rnd.random() < 0.5 else x1 - 3                # a pipe from roof to street
    m.box(px, y0 - 2, z0, px + 2, y0, z1, "copper")
    m.box(x0, y0, z1 - 1, x1, y1, z1 + 2, edge)
    m.box(x0 + 2, y0 + 2, z1 - 1, x1 - 2, y1 - 2, z1 + 2, 0)
    m.box(x0 + 2, y0 + 2, z1 - 2, x1 - 2, y1 - 2, z1 - 1, roof)
    for x in range(int(x0) + 12, int(x1) - 4, 16):               # roofing seams
        m.box(x, y0 + 2, z1 - 2, x + 1, y1 - 2, z1 - 1, wall2)


def roof_kit(m, x0, y0, x1, y1, z, L, rnd, n=5):
    """What people put on a flat roof: tanks, huts, fans, pipes, plants, lines."""
    wall, wall2, roof, edge, glow, glow2, lit = L
    spots = [(x, y) for x in range(int(x0) + 11, int(x1) - 9, 19) for y in range(int(y0) + 10, int(y1) - 8, 17)]
    rnd.shuffle(spots)
    for i, (x, y) in enumerate(spots[:n]):
        kind = (i + rnd.randrange(2)) % 6
        if kind == 0:                                            # water tank on legs
            for a in (-4, 4):
                for b in (-4, 4):
                    m.box(x + a - 0.6, y + b - 0.6, z, x + a + 0.6, y + b + 0.6, z + 6, "gunmetal2")
            m.cylinder((x, y, z + 6), 7, 12, "z", "pipe")
            m.cylinder((x, y, z + 11), 7.4, 1.4, "z", "steel2")
            m.cylinder((x, y, z + 18), 7, 4, "z", edge, r2=2)
        elif kind == 1:                                          # stair hut, door lit
            m.box(x - 7, y - 6, z, x + 7, y + 6, z + 17, wall2)
            m.box(x - 8, y - 7, z + 17, x + 8, y + 7, z + 19, edge)
            m.box(x - 3, y - 6.5, z, x + 3, y - 5, z + 13, "window_dim")
        elif kind == 2:                                          # air plant
            m.box(x - 8, y - 5, z, x + 8, y + 5, z + 9, "steel2")
            m.box(x - 8, y - 5.5, z + 3, x + 8, y - 4, z + 6, "dark")
            for k in (-4, 4):
                m.cylinder((x + k, y, z + 9), 3.4, 1, "z", "dark")
        elif kind == 3:                                          # roof garden
            m.box(x - 8, y - 6, z, x + 8, y + 6, z + 4, "wood_warm2")
            for k in range(7):
                m.ellipsoid((x + rnd.uniform(-6, 6), y + rnd.uniform(-4, 4), z + 5), (3, 2.6, rnd.uniform(2, 5)), rnd.choice(("leaf1", "leaf2", "leaf3")))
            for k in range(8):
                K.vox(m, x + rnd.uniform(-7, 7), y + rnd.uniform(-5, 5), z + 8, "ter_flower")
        elif kind == 4:                                          # skylight
            m.box(x - 7, y - 5, z, x + 7, y + 5, z + 4, edge)
            m.box(x - 6, y - 4, z + 3, x + 6, y + 4, z + 4, "window_dim")
            m.box(x - 0.6, y - 4, z + 3, x + 0.6, y + 4, z + 5, edge)
        else:                                                    # mast and dish
            m.box(x - 0.6, y - 0.6, z, x + 0.6, y + 0.6, z + 19, "steel2")
            K.vox(m, x, y, z + 19, "lamp_red")
            m.ellipsoid((x + 3, y - 3, z + 10), (4.6, 1.6, 4.6), "white2")
            K.vox(m, x + 3, y - 5, z + 10, "steel2")
    m.box(x0 + 3, y1 - 5, z, x1 - 3, y1 - 3.5, z + 2, "pipe")
    y = y0 + 4
    if x1 - x0 > 34:                                             # a washing line
        for k in (x0 + 5, x1 - 6):
            m.box(k, y, z, k + 1, y + 1, z + 13, "steel2")
        m.box(x0 + 5, y, z + 12, x1 - 6, y + 0.9, z + 13, "dark")
        x = x0 + 8
        while x < x1 - 14:
            w = rnd.randint(3, 6)
            m.box(x, y, z + 12 - rnd.randint(5, 8), x + w, y + 0.9, z + 12, rnd.choice(("fabric_rust", "fabric_oat", "fabric_sage", "red")))
            x += w + rnd.randint(1, 4)


def front(m, x0, x1, y0, z, L, rnd):
    """The street side of a block at a person's height: shops lit behind
    glass, shutters, awnings, front doors."""
    wall, wall2, roof, edge, glow, glow2, lit = L
    m.box(x0, y0 - 0.5, z, x1, y0 + 1, z + S - 1, wall2)
    x = int(x0) + 2
    while x < x1 - 17:
        kind = rnd.randrange(4)
        if kind < 2:                                             # a shop, somebody in it
            m.box(x, y0 - 0.5, z, x + 16, y0 + 1, z + 15, "dark")
            m.box(x + 1, y0 - 0.5, z + 1, x + 15, y0 + 1, z + 14, rnd.choice(("window_dim", "lamp_amber", lit[0])))
            m.box(x + 5, y0 - 0.5, z, x + 6, y0 + 1, z + 15, wall2)
            m.box(x + 9, y0 - 0.5, z + 1, x + 12, y0 + 1, z + 9, "dark")
            c = rnd.choice(("fabric_rust", "fabric_sage", "red", "teal2"))
            for k in range(6):
                for q in range(0, 18, 3):
                    m.box(x - 1 + q, y0 - 7 + k, z + 14 + k * 0.6, x + 2 + q, y0 - 6 + k, z + 15 + k * 0.6, c if (q // 3) % 2 == 0 else "fabric_oat")
            m.box(x, y0 - 1.5, z + 18, x + 16, y0, z + 21, rnd.choice((glow, glow2, glow)))
        elif kind == 2:                                          # a shutter
            m.box(x, y0 - 0.5, z, x + 14, y0 + 1, z + 15, "dark")
            for k in range(0, 14, 2):
                m.box(x + 1, y0 - 0.5, z + k, x + 13, y0 + 1, z + k + 1, "steel2")
            m.box(x + 5, y0 - 1.5, z + 16, x + 9, y0, z + 18, "lamp_amber")
        else:                                                    # a front door under a light, steps
            m.box(x + 3, y0 - 0.5, z, x + 11, y0 + 1, z + 15, "dark")
            m.box(x + 4, y0 - 0.5, z, x + 10, y0 + 1, z + 14, "wood_warm2")
            m.box(x + 2, y0 - 3, z, x + 12, y0 - 1, z + 1.5, edge)
            m.box(x + 6, y0 - 1.5, z + 16, x + 8, y0, z + 17, "lamp_amber")
        x += 18


def sign(m, x, y0, z0, z1, L, rnd):
    """An upright sign hung off a corner, words nobody can read from here."""
    glow, glow2 = L[4], L[5]
    m.box(x - 5, y0 - 5, z0, x + 5, y0, z1, "dark")
    m.box(x - 5, y0 - 5, z0, x + 5, y0 - 4, z0 + 1, glow)
    m.box(x - 5, y0 - 5, z1 - 1, x + 5, y0 - 4, z1, glow)
    z = z0 + 4
    while z < z1 - 8:
        for k in range(3):
            if rnd.random() < 0.8:
                m.box(x - 3 + rnd.randint(0, 2), y0 - 5, z + k * 2, x + 3 - rnd.randint(0, 2), y0 - 4, z + k * 2 + 1, glow2)
        if rnd.random() < 0.7:
            m.box(x - 3 + 4 * rnd.randint(0, 1), y0 - 5, z, x - 1 + 4 * rnd.randint(0, 1), y0 - 4, z + 6, glow2)
        z += 9


## height of each cut, voxels; city_form.gd TALL is the same list
BLOCKS = (74, 95, 116, 137, 158, 176)


def build_block(look, v):
    L = LOOKS[look]
    rnd = random.Random(hash_of(look) + v * 31)
    wall, wall2, roof, edge, glow, glow2, lit = L
    H = BLOCKS[v]
    m = V.Model(78, 62, H + 24)
    n = lambda k: 3 + S * k + 2
    top = (H - 5) // S
    m.box(-39, -29, 0, 39, 30, 3, "gunmetal2" if look != "sand" else "ter_dirt2")
    if v == 0:                                                   # houses in a row, three storeys
        roofs = []
        for i, (x, w) in enumerate(((-38, 27), (-11, 22), (11, 27))):
            h = n((2, 3, 2)[i])
            mass(m, x, -24 + (i % 2) * 5, x + w - 0.6, 29, 3, h, L, rnd, i % 2 == 1)
            front(m, x, x + w - 0.6, -24 + (i % 2) * 5, 3, L, rnd)
            roofs.append((x, -24 + (i % 2) * 5, x + w, 29, h - 1, 2))
    elif v == 1:                                                 # an L with a yard
        mass(m, -38, 2, 38, 29, 3, n(top), L, rnd)
        mass(m, -38, -24, -8, 4, 3, n(3), L, rnd, True)
        mass(m, 12, -24, 38, 4, 3, n(2), L, rnd)
        roofs = [(-38, 2, 38, 29, n(top) - 1, 4), (-38, -24, -8, 2, n(3) - 1, 2), (12, -24, 38, 2, n(2) - 1, 2)]
        front(m, -38, -8, -24, 3, L, rnd)
        front(m, 12, 38, -24, 3, L, rnd)
        m.cylinder((2, -14, 3), 1.6, 16, "z", "bark")
        m.ellipsoid((2, -14, 24), (9, 8, 8), "leaf1")
        m.ellipsoid((0, -17, 27), (6, 5, 5), "leaf2")
    elif v in (2, 4):                                            # a slab stepping back
        a, b = (2, 4) if v == 2 else (2, 5)
        mass(m, -38, -24, 38, 29, 3, n(a), L, rnd)
        mass(m, -34, -8, 26, 29, n(a) - 2, n(b), L, rnd, True)
        mass(m, -20, 4, 24, 29, n(b) - 2, n(top), L, rnd)
        roofs = [(-38, -24, 38, -8, n(a) - 1, 3), (-34, -8, 26, 4, n(b) - 1, 2), (-20, 4, 24, 29, n(top) - 1, 3)]
        front(m, -38, 38, -24, 3, L, rnd)
        sign(m, 31, -8, n(a), n(b) - 6, L, rnd)
    else:                                                        # twin towers on a deck
        mass(m, -38, -24, 38, 29, 3, n(1), L, rnd)
        mass(m, -36, -12, -6, 27, n(1) - 2, n(top), L, rnd, True)
        mass(m, 6, -6, 36, 27, n(1) - 2, n(top - 2), L, rnd)
        z = n(3)
        m.box(-6, 4, z, 6, 14, z + 16, wall2)                    # the bridge between
        m.box(-6, 3.5, z + 4, 6, 4.5, z + 12, "window_dim")
        roofs = [(-36, -12, -6, 27, n(top) - 1, 2), (6, -6, 36, 27, n(top - 2) - 1, 2), (-38, -24, 38, -12, n(1) - 1, 2)]
        front(m, -38, 38, -24, 3, L, rnd)
        sign(m, -21, -12, n(top) - S * 3, n(top) - 4, L, rnd)
    for (x0, y0, x1, y1, z, k) in roofs:
        roof_kit(m, x0, y0, x1, y1, z, L, rnd, k)
    # a run of light under the eaves of the tallest
    x0, y0, x1, y1, z, _k = max(roofs, key=lambda q: q[4])
    m.box(x0, y0 - 0.6, z - 2, x1, y0 + 0.4, z - 1, glow)
    if look == "ice":
        snow(m, rnd)
    if look == "glass":
        for i in range(4):
            x, y = rnd.uniform(-32, 32), rnd.uniform(8, 24)
            shard(m, x, y, H * 0.5, rnd.uniform(24, 44), 4.6, "cyan_dim" if i % 2 else "oru_lilac")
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
    """One storey, two at the most: the row in front of a street."""
    L = LOOKS[look]
    rnd = random.Random(hash_of(look) * 3 + v)
    m = V.Model(78, 46, 68)
    m.box(-39, -21, 0, 39, 22, 2, "gunmetal2" if look != "sand" else "ter_dirt2")
    n = 2 + v
    w = 77.0 / n
    for i in range(n):
        x = -38 + w * i
        h = 2 + S * (1 + (i + v) % 2 * (1 if i != 1 else 0)) + 2
        y0 = -14 + rnd.randrange(3) * 3
        mass(m, x, y0, x + w - 0.8, 21, 2, h, L, rnd, i % 2 == 1)
        front(m, x, x + w - 0.8, y0, 2, L, rnd)
        roof_kit(m, x, y0, x + w - 1, 21, h - 1, L, rnd, 2)
    if look == "ice":
        snow(m, rnd)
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
    for _v in range(6):
        MODELS["vx_cb_block_%s%s" % (_l, "_v%d" % (_v + 1) if _v else "")] = lambda l=_l, v=_v: build_block(l, v)
    for _v in range(2):
        MODELS["vx_cb_low_%s%s" % (_l, "_v%d" % (_v + 1) if _v else "")] = lambda l=_l, v=_v: build_low(l, v)
MODELS["vx_cb_span"] = build_span


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_cb_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        if n == "vx_cb_span":
            m.extra["true_shade"] = True                         # light passes under them
        m.g[:, :, -1] = 0                                        # a full top layer would draw dark
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
