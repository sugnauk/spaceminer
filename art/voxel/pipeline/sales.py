"""Galaxy at Large: SHIP SALES HALL kit (stations/sales_depth.gd). Each maker
has a floor of its own material, a back wall with its emblem and name, and a
piece from its own world on show; the ships stand on stepped round stands
built from rings of blocks, so one kit fits a hull of any size.

Run from the repo root:
    python3 art/voxel/pipeline/sales.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. Fine voxels
(finer.py): sizes are world voxels, cells half that. "orange" and
"orange2" take the maker's colour. Makers (MAKERS): optimus, atlas, corvane,
wartech, helix, umbra, tidewright, halcyon.

| Model | Size | What |
|---|---|---|
| vx_sl_floor_<maker>, _v2 | 48x48x4 | a maker's floor (3 x 3 tiles) |
| vx_sl_edge_<maker> | 48x16x4 | its border strip (3 x 1 tiles) |
| vx_sl_wall_<maker> | 48x5x13 | low back wall |
| vx_sl_sign_<maker>, vx_sl_name_<maker> | 124x12x50 together (wider for a long name) | back wall with emblem and name, cut in a west and an east half because one sheet can't hold it (sales_depth.gd sign_parts()) |
| vx_sl_crest_<maker> | 32x5x34 | hanging emblem (lounges) |
| vx_sl_show_<maker> | 48x32x40 | the maker's own showpiece |
| vx_sl_step | 18x14x5 | outer step of a ship's stand (one block of the ring) |
| vx_sl_rim | 18x14x8 | its raised, lit rim |
| vx_sl_plate, _v2 | 16x16x8 | its deck |
| vx_sl_post | 7x7x15 | light bollard |
| vx_sl_mast | 20x12x56 | floodlight mast behind a stand |
| vx_sl_term | 16x12x20 | spec lectern |
| vx_sl_pad | 38x30x9 | hologram pad |
| vx_sl_nave, _v2, _v3 | 16x16x4 | the nave's stone |
| vx_sl_runner, _v2 | 16x16x4 | the inlaid path down its middle |
| vx_sl_kerb | 16x16x4 | its lit edge (lights on the west side) |
| vx_sl_medal | 160x112x4 | the star laid in the floor by the doors |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import depth as D  # noqa: E402
import voxlib  # noqa: E402
from finer import K, KI, V  # noqa: E402

M = voxlib.M

# body, dark, trim, glow (small lights), dim (larger lit areas), letters
MAKERS = {
    "optimus": ("opt_iron", "opt_iron2", "opt_yellow", "lamp_amber", "window_dim", "fire_yellow"),
    "atlas": ("atlas_green2", "bark2", "atlas_cream2", "lamp_amber", "window_dim", "fire_white"),
    "corvane": ("corv_navy", "corv_navy2", "corv_gold", "lamp_amber", "window_dim", "fire_yellow"),
    "wartech": ("war_gun", "war_gun2", "war_red", "lamp_red", "lamp_red_dim", "vharr_ring"),
    "helix": ("helix_white2", "steel2", "helix_cyan", "cyan", "cyan_dim", "concord_ring"),
    "umbra": ("umbra_black", "umbra_black2", "umbra_violet", "umbra_seam", "umbra_violet", "umbra_seam"),
    "tidewright": ("teal2", "gunmetal2", "copper", "lamp_amber", "window_dim", "fire_white"),
    "halcyon": ("red2", "bark2", "brass", "lamp_amber", "window_dim", "fire_yellow"),
}

FONT = {       # 5 x 7, rows from the top
    "A": ".###. #...# #...# ##### #...# #...# #...#",
    "C": ".#### #.... #.... #.... #.... #.... .####",
    "D": "####. #...# #...# #...# #...# #...# ####.",
    "G": ".#### #.... #.... #.### #...# #...# .####",
    "Y": "#...# #...# .#.#. ..#.. ..#.. ..#.. ..#..",
    "E": "##### #.... #.... ####. #.... #.... #####",
    "H": "#...# #...# #...# ##### #...# #...# #...#",
    "B": "####. #...# #...# ####. #...# #...# ####.",
    "I": "##### ..#.. ..#.. ..#.. ..#.. ..#.. #####",
    "L": "#.... #.... #.... #.... #.... #.... #####",
    "M": "#...# ##.## #.#.# #.#.# #...# #...# #...#",
    "N": "#...# ##..# ##..# #.#.# #..## #..## #...#",
    "O": ".###. #...# #...# #...# #...# #...# .###.",
    "P": "####. #...# #...# ####. #.... #.... #....",
    "R": "####. #...# #...# ####. #.#.. #..#. #...#",
    "S": ".#### #.... #.... .###. ....# ....# ####.",
    "T": "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
    "U": "#...# #...# #...# #...# #...# #...# .###.",
    "V": "#...# #...# #...# #...# #...# .#.#. ..#..",
    "W": "#...# #...# #...# #.#.# #.#.# ##.## #...#",
    "X": "#...# #...# .#.#. ..#.. .#.#. #...# #...#",
}

# our own maker marks, 14 x 14
EMBLEMS = {
    "optimus": ["#............#", "##..........##", "###........###", ".###......###.", "#.###....###.#", "##.###..###.##",
                "###.######.###", ".###.####.###.", "..###.##.###..", "...###..###...", "....######....", ".....####.....", "......##......", ".............."],
    "atlas": ["##############", "##############", "##..........##", "##.##....##.##", "##..##..##..##", "##...####...##", "##....##....##",
              "##....##....##", "##...####...##", "##..##..##..##", "##.##....##.##", "##..........##", "##############", "##############"],
    "corvane": ["......##......", "......##......", ".....####.....", "#....####....#", "##...####...##", "##..######..##", "###.######.###",
                "##############", "##############", "##############", ".############.", "..............", ".############.", ".############."],
    "wartech": ["......##......", "......##......", ".....####.....", ".....####.....", "....######....", "....##..##....", "...###..###...",
                "...##....##...", "..###.##.###..", "..##.####.##..", ".###.####.###.", ".##.######.##.", "###..####..###", "#......##....#"],
    "helix": ["###........###", ".###......###.", "..##########..", "....##..##....", ".....####.....", "......##......", ".....####.....",
              "....##..##....", "..##########..", "..##......##..", "..##########..", "....##..##....", ".....####.....", "......##......"],
    "umbra": ["..............", ".....####.....", "...########...", "..###....###..", ".##...##...##.", "##...####...##", "#...######...#",
              "#...######...#", "##...####...##", ".##...##...##.", "..###....###..", "...########...", ".....####.....", ".............."],
    # a stocked anchor over a wave
    "tidewright": ["......##......", ".....#..#.....", "......##......", "..##########..", "......##......", "......##......", "#.....##.....#",
                   "##....##....##", "###...##...###", ".###..##..###.", "..####..####..", "....######....", "##....##....##", "..####..####.."],
    # a kingfisher, wings up, over the sun
    "halcyon": ["##..........##", ".###......###.", ".####....####.", "..####..####..", "..##########..", "...########...", "....######....",
                ".....####.....", "......##......", "....##..##....", "..##......##..", "..#...##...#..", ".....####.....", "......##......"],
}


def stamp(m, art, k, x0, z_top, y0, y1, mat):
    """Rows of '#' as solid relief between y0 and y1, k voxels a pixel, the
    stairs of its slopes and corners cut round at the finer cell."""
    n = int(k * 2)
    on = np.array([[ch == "#" for ch in row] for row in art], float)
    big = np.pad(np.kron(on, np.ones((n, n))), n)
    acc = np.zeros_like(big)
    r = 1
    for a in range(-r, r + 1):
        for b in range(-r, r + 1):
            acc += np.roll(np.roll(big, a, 0), b, 1)
    big = (acc / (2 * r + 1) ** 2 > 0.48)[n:-n, n:-n]
    i0 = int(round((x0 + m.sx / 4.0) * 2))
    k0 = int(round(z_top * 2)) - 1
    j0, j1 = (int(round((y + m.sy / 4.0) * 2)) for y in (y0, y1))
    for q, p in zip(*np.nonzero(big)):
        m.g[i0 + p, j0:j1, k0 - q] = M[mat]


def text(m, s, x0, z_top, y0, y1, mat, k=2, gap=2):
    """Raised letters on an upright face, k voxels a pixel."""
    for ch in s:
        stamp(m, FONT[ch].split(), k, x0, z_top, y0, y1, mat)
        x0 += 5 * k + gap


def text_w(s, k=2, gap=2):
    return len(s) * (5 * k + gap) - gap


def emblem(m, who, cx, z0, y0, y1, mat, k=2):
    stamp(m, EMBLEMS[who], k, cx - 7 * k, z0 + 14 * k, y0, y1, mat)


def frame(m, x0, z0, x1, z1, y0, y1, mat, w=0.5):
    """A raised frame on an upright face."""
    for q in ((x0, z0, x1, z0 + w), (x0, z1 - w, x1, z1), (x0, z0, x0 + w, z1), (x1 - w, z0, x1, z1)):
        m.box(q[0], y0, q[1], q[2], y1, q[3], mat)


def hoop(m, c, r, thick, mat, plane="xy", squash=1.0, tip=0.0):
    """A ring of round bar; tip raises it along its first axis."""
    pts = []
    for a in np.linspace(0, math.tau, 49):
        u, v = r * math.cos(a), r * squash * math.sin(a)
        pts.append({"xy": (c[0] + u, c[1] + v, c[2] + tip * math.cos(a)), "xz": (c[0] + u, c[1], c[2] + v), "yz": (c[0], c[1] + u, c[2] + v)}[plane])
    for p, q in zip(pts, pts[1:]):
        m.bar(p, q, thick, mat)


# ================================================================== floors
# Laid in half voxels: joints are half a voxel wide and sunk, so the light
# finds an edge at every plate.


def _slab(sx, sy, mat):
    m = V.Model(sx, sy, 2)
    m.box(-sx / 2, -sy / 2, 0, sx / 2, sy / 2, 2, mat)
    m.soft = False
    return m


class _Top:
    """The top half voxel of a slab: paint it, or sink it to what lies under."""

    def __init__(self, m):
        self.m = m

    def __setitem__(self, mask, mat):
        self.m.g[:, :, 3][mask] = M[mat]

    def sink(self, mask, mat):
        self.m.g[:, :, 3][mask] = 0
        self.m.g[:, :, 2][mask] = M[mat]


def _floor(who, v):
    m = _slab(48, 48, "floor2")
    rnd = random.Random(D.name_seed(who) + v * 17)
    X, Y = K.xy(m)
    U, W = X + 24, Y + 24
    hx, hy = np.floor(U * 2).astype(int), np.floor(W * 2).astype(int)              # half voxels
    top = _Top(m)
    if who == "optimus":                       # tread plate: raised bars both ways, bolted, a hazard-edged hatch
        top[:] = "floor"
        cu, cw = hx % 8, hy % 8
        flip = (hx // 8 + hy // 8) % 2 == 0
        top[(flip & (cu >= 1) & (cu <= 5) & (cw == 3)) | (~flip & (cw >= 1) & (cw <= 5) & (cu == 3))] = "floor3"
        rim = (hx % 48 < 4) | (hx % 48 > 44) | (hy % 48 < 4) | (hy % 48 > 44)
        top[rim] = "floor"
        top.sink((hx % 48 == 0) | (hy % 48 == 0), "dark")
        for x in (1.5, 22.5, 25.5, 46.5):
            for y in (1.5, 22.5, 25.5, 46.5):
                top[np.hypot(U - x, W - y) < 0.8] = "steel2"
        if v:
            q = np.maximum(np.abs(X - 12), np.abs(Y - 12))
            s = np.floor(U + W) % 5 < 2.5
            top[(q < 9) & s] = "opt_yellow2"
            top[(q < 9) & ~s] = "hazard_k"
            top[q < 7.5] = "floor"
            top.sink((q < 7.5) & (q > 7), "dark")
            top.sink((q < 6) & (hx % 4 < 2), "dark")
            top[(q < 6) & (np.abs(Y - 12) < 0.5)] = "floor"
            top[(np.abs(X - 12) < 1.6) & (np.abs(Y - 7.6) < 0.6)] = "steel2"
    elif who == "atlas":                       # a freighter's plank deck with a tie-down rail let into it
        for r in range(12):
            band = hy // 8 == r
            cut = rnd.randrange(12, 84)
            for side in (hx < cut, hx >= cut):
                top[band & side] = rnd.choice(("bark2", "bark", "bark"))
            grain = np.abs(np.sin(U * 0.16 + rnd.random() * 9) * 1.3 + (hy % 8) - rnd.choice((2.6, 3.6, 4.6))) < 0.45
            top[band & grain] = "bark2"
            top.sink(band & (hx == cut), "ter_soil")
            for q in (cut - 2, cut + 2):
                top[band & (hx == q) & ((hy % 8 == 2) | (hy % 8 == 6))] = "gunmetal"
        top.sink(hy % 8 == 0, "ter_soil")
        rail = np.abs(Y + 0.25) < 1.6
        top[rail] = "gunmetal"
        top.sink(rail & (np.abs(Y + 0.25) < 0.6), "dark")
        top.sink(rail & (np.hypot((U % 6) - 3, Y + 0.25) < 1.1), "dark")
        top[(np.abs(np.abs(Y + 0.25) - 1.9) < 0.3)] = "atlas_cream2"
    elif who == "corvane":                     # navy marble in big lozenges, gold let in between
        d = np.abs(X) + np.abs(Y)
        top[:] = "dark"
        top[d < 23.2] = "corv_navy2"
        vein = np.abs(np.sin(X * 0.21 + 1.7 * np.sin(Y * 0.13 + v * 2) + v + 0.4 * np.sin(X * 0.9 + Y * 0.6)))
        top[(vein < 0.035) & (d < 23)] = "corv_navy"
        top[(vein < 0.03) & (d > 24)] = "corv_navy2"
        top[np.abs(d - 23.6) < 0.36] = "ochre2"
        top.sink(np.abs(d - 22.3) < 0.3, "dark")
        star = np.sqrt(np.abs(X)) + np.sqrt(np.abs(Y))
        top[star < 2.75] = "corv_gold2" if v else "ochre2"
        top[(star < 2.75) & (X * Y > 0)] = "corv_gold"
        if v:
            top[np.abs(np.hypot(X, Y) - 9.5) < 0.3] = "ochre2"
    elif who == "wartech":                     # interlocked armour plate, red in the joints
        row = hy // 32
        u = (hx + 16 * (row % 2)) % 48
        w = hy % 32
        top[:] = "war_gun2"
        top[((hx + 16 * (row % 2)) // 48 + row) % 2 == 0] = "floor2"
        corner = np.minimum(u, 48 - u) + np.minimum(w, 32 - w) < 5
        top.sink((w == 0) | (u == 0) | corner, "dark")
        top[(w == 1) & (u > 14) & (u < 34)] = "war_red2"
        top[(np.abs(w - 26) < 1.2) & ((np.abs(u - 6) < 1.2) | (np.abs(u - 42) < 1.2))] = "steel2"
        top.sink((w > 13) & (w < 19) & (u > 18) & (u < 30) & (u % 3 == 0) & (row == 1) & (hx < 48), "dark")
        if v:                                  # target rings let into the plate
            r = np.hypot(X, Y)
            for q in (8, 14):
                top[np.abs(r - q) < 0.45] = "war_red2"
            top[((np.abs(X) < 0.5) | (np.abs(Y) < 0.5)) & (r > 5) & (r < 18)] = "war_red2"
            top[(np.abs(r - 14) < 1.1) & (np.floor(np.arctan2(Y, X) / math.tau * 48) % 4 == 0)] = "war_red2"
    elif who == "helix":                       # clean lab hexes, a cyan cell lit here and there
        pts = [(i * 16 + (8 if r % 2 else 0) - 24, r * 12 - 24) for r in range(5) for i in range(-1, 5)]
        dist = np.stack([np.maximum(np.abs(X - a), np.abs(X - a) * 0.5 + np.abs(Y - b) * 0.87) for a, b in pts])
        s = np.sort(dist, axis=0)
        near = dist.argmin(axis=0)
        gap = s[1] - s[0]
        top[:] = "deck2"
        for i, (a, b) in enumerate(pts):
            if (int(a + 24) // 8 + int(b + 24) // 12 * 3) % 5 == 0:
                top[near == i] = "hdeck2"
        top[(gap < 2.4) & (gap > 1.7)] = "floor3"
        top.sink(gap < 0.7, "steel2")
        if v:
            c = min(range(len(pts)), key=lambda i: abs(pts[i][0]) + abs(pts[i][1]))
            top[(near == c) & (gap < 3.4) & (gap >= 2.2)] = "cyan_dim"
            top[(near == c) & (s[0] < 1.4)] = "cyan_dim"
    elif who == "tidewright":                  # a slipway: wet iron plate, copper and teal tide lines
        top[:] = "gunmetal2"
        top[(hx // 48 + hy // 24) % 2 == 0] = "floor3"
        wave = W + 2.2 * np.sin(U * math.tau / 24)
        top[np.abs((wave % 24) - 8) < 0.9] = "teal2"
        top[np.abs((wave % 24) - 6.4) < 0.3] = "teal2"
        top[np.abs((wave % 24) - 10.4) < 0.36] = "copper"
        top.sink((hx % 48 == 0) | (hy % 24 == 0), "dark")
        top[(hy % 24 == 3) & (hx % 8 == 4)] = "steel2"
        if v:                                  # a round bilge grate
            r = np.hypot(X, Y)
            top.sink(r < 11, "dark")
            top[(r < 9.4) & (hx % 4 < 2)] = "steel2"
            top[(r < 9.4) & (np.abs(Y) < 0.6)] = "steel2"
            top[(r > 9.4) & (r < 11)] = "copper"
            for a in range(8):
                top.sink(np.hypot(X - 10.2 * math.cos(a * math.pi / 4 + 0.4), Y - 10.2 * math.sin(a * math.pi / 4 + 0.4)) < 0.5, "dark")
    elif who == "halcyon":                     # herringbone parquet, a brass-edged crimson square let in
        u, w = hx + hy, hx - hy
        a = (u // 16) % 2 == 0
        n = np.where(a, w // 8, w // 8 + 7) + u // 16 * 3
        top[:] = "bark"
        top[n % 3 == 0] = "bark2"
        top.sink(np.where(a, w % 8 == 0, False) | (u % 16 == 0), "ter_soil")
        if v:
            d = np.maximum(np.abs(X), np.abs(Y))
            lz = np.abs(X) + np.abs(Y)
            top[d < 15] = "red2"
            top[np.abs(d - 14.6) < 0.5] = "brass"
            top[np.abs(d - 13) < 0.3] = "brass"
            top[np.abs(lz - 8.5) < 0.4] = "brass"
            top[(np.sqrt(np.abs(X)) + np.sqrt(np.abs(Y)) < 2.2)] = "brass"
    else:                                      # black slats, a violet line of light sunk between
        top[:] = "umbra_black"
        top.sink(hx % 16 == 0, "umbra_black2")
        top[hx % 16 == 8] = "floor2"
        top.sink(hy % 48 == 0, "umbra_black2")
        run = 57 if v else 9
        slot = (np.abs(hx - run) < 2) & (hy > 10) & (hy < 84)
        top[(np.abs(hx - run) < 3) & (hy > 8) & (hy < 86)] = "umbra_black2"
        top.sink(slot & (hx != run), "umbra_black2")
        top.sink(slot & (hx == run), "umbra_violet")
    return m


def _edge(who):
    body, dark, trim, glow, dim, _l = MAKERS[who]
    m = _slab(48, 16, dark)
    X, Y = K.xy(m)
    top = _Top(m)
    top[(Y > -6) & (Y < 6)] = body if who not in ("helix",) else "deck"
    top[np.abs(np.abs(Y) - 5.5) < 0.5] = trim
    top.sink(np.abs(np.abs(Y) - 6.75) < 0.3, "dark")
    if who in ("optimus",):
        s = (X + Y) % 8 < 4
        top[(np.abs(Y) < 4) & s] = "opt_yellow2"
        top[(np.abs(Y) < 4) & ~s] = "hazard_k"
    else:
        for x in (-20, -4, 12):
            on = (X > x) & (X < x + 8) & (np.abs(Y) < 1.5)
            top[on] = dark
            top.sink((X > x + 0.5) & (X < x + 7.5) & (np.abs(Y) < 0.8), dim)
        top[((X + 24) % 16 < 0.5) & (np.abs(Y) < 5)] = dark
    return m


# =================================================================== walls


def build_wall(who):
    """Kept low and thin: a dozen or so stand in view at once."""
    body, dark, trim, glow, dim, _l = MAKERS[who]
    m = V.Model(48, 5, 13)
    m.soft = False                                   # they stand end to end
    m.box(-24, -1, 0, 24, 2, 11, body)
    m.box(-24, -2, 0, 24, 2, 1.5, dark)
    m.box(-24, -1.5, 1.5, 24, 2, 2, trim)
    m.box(-24, -2, 9.5, 24, 2, 12, dark)
    m.box(-24, -1.5, 9, 24, 2, 9.5, dark)
    m.box(-24, -2, 11, 24, -1.5, 11.5, trim)
    m.box(-23.5, 0, 11.5, 23.5, 1, 12, trim, only_solid=True)
    for x in (-24, -8, 8):
        m.box(x, -2, 1.5, x + 2, 2, 9.5, dark)
        m.box(x + 0.5, -2.5, 2, x + 1.5, -2, 8.5, body)
        a, b = x + 3, x + 15                             # the bay between two posts
        if who == "helix":
            m.sink(a, b, 2.5, 8.5, -1, 0.5, "solar")
            m.box(a + 1, -1, 3.5, a + 4, -0.5, 7.5, "helix_white2")
            m.box(a + 1.5, -1.5, 4, a + 3.5, -1, 7, dim)
            for i in range(3):
                m.box(a + 5, -1, 3.5 + i * 1.5, b - 1 - i, -0.5, 4 + i * 1.5, "helix_cyan")
        elif who == "atlas":
            for z in (2.5, 4.5, 6.5):                    # boarded
                m.box(a - 1, -1.5, z, b + 1, -1, z + 1.5, "bark2" if z != 4.5 else "bark")
            m.box(a + 3, -2, 3.5, b - 3, -1.5, 7.5, dark)
            m.box(a + 3.5, -2.5, 4, b - 3.5, -2, 7, trim)
            m.box(a + 5, -3, 5, b - 5, -2.4, 6, dark)
        elif who == "corvane":
            m.sink(a, b, 2.5, 8.5, -1, 0.5, "corv_navy2")
            frame(m, a, 2.5, b, 8.5, -1.5, -1, trim)
            for i in range(4):                           # a fan of gold in each panel
                m.bar((a + 6, -0.75, 3), (a + 6 + (i - 1.5) * 2.4, -0.75, 7.6), 0.3, trim)
        elif who == "wartech":
            m.sink(a, b, 2.5, 8.5, -1, 0.5, "war_gun2")
            for i in range(4):
                m.bar((a + 0.5 + i * 3, -1, 3.2), (a + 2.5 + i * 3, -1, 7.8), 0.6, trim if i % 2 == 0 else "steel2")
        elif who == "tidewright":                        # a copper-rimmed porthole between ribs
            for r, y0, y1, c in ((3, -1.75, -1, trim), (2.2, -2, -1, dark), (2, -1.5, -1, dim)):
                m.cylinder((a + 6, y0, 5.6), r, y1 - y0, "y", c)
            for q in range(6):
                t = q * math.tau / 6 + 0.3
                m.dot(a + 6 + 2.6 * math.cos(t), -1.9, 5.6 + 2.6 * math.sin(t), "bare_metal", 0.4)
            for q in (a + 0.5, b - 1):
                m.box(q, -1.5, 2, q + 0.5, -1, 9, "gunmetal")
        elif who == "halcyon":                           # panelling framed in brass
            m.sink(a, b, 2.5, 8.5, -1, 0.5, "red2")
            frame(m, a, 2.5, b, 8.5, -1.5, -1, trim)
            frame(m, a + 1.5, 3.5, b - 1.5, 7.5, -1, -0.5, "bark2")
            m.bar((a + 6, -1.2, 4.5), (a + 6, -1.2, 6.5), 0.5, trim)
            m.dot(a + 6, -1.6, 7, glow, 0.7)
        elif who == "umbra":
            m.sink(a, b, 2.5, 8.5, -1, 0.5, "umbra_black2")
            for q in range(5):
                m.box(a + 1 + q * 2.3, -1, 2.5, a + 1.8 + q * 2.3, -0.5, 8.5, "umbra_black")
            m.box(a + 5.8, -1, 3, a + 6.3, -0.6, 8, glow)
        else:                                            # louvred iron, a pressure gauge
            m.sink(a, b, 2.5, 8.5, -1, 0.5, "dark")
            for z in range(6):
                m.box(a, -1, 2.5 + z, a + 7, -0.5, 3 + z, body)
            m.box(a + 7.5, -1, 2.5, b, -0.5, 8.5, body)
            m.cylinder((a + 9.8, -1.5, 5.6), 1.7, 1, "y", "steel2")
            m.cylinder((a + 9.8, -1.75, 5.6), 1.1, 0.5, "y", "ivory")
            m.bar((a + 9.8, -1.9, 5.6), (a + 10.5, -1.9, 6.4), 0.3, "war_red")
        m.box(x + 6, -2.1, 10, x + 12, -1.5, 10.8, dim)
    return m


def build_sign(who):
    """The emblem on its own raised block, the name in raised letters beside
    it, hooded lamps along the top washing down the face."""
    body, dark, trim, glow, dim, let = MAKERS[who]
    name = who.upper()
    w = text_w(name)
    more = (max(0, w - 82) + 1) // 2                    # a long name widens the sign both ways
    B = 62 + more
    L, N = -more, 16                                    # the emblem moves out, the name grows round its middle
    m = V.Model(2 * B, 12, 50)
    m.box(-B, -2, 0, B, 5, 32, body)
    m.box(-B, -4, 0, B, 5, 3.5, dark)
    m.box(-B, -3.5, 3.5, B, 5, 4, trim)
    m.box(-B + 2, -4.1, 1.25, B - 2, -3.5, 2, dim)
    m.box(-B, -3, 30, B, 5, 34, dark)
    m.box(-B, -3.5, 30, B, -3, 30.5, trim)
    m.box(-B, -3, 33.5, B, -2.5, 34, trim)
    # the name's panel: sunk, framed, its plates bolted
    p0, p1 = L - 23, B - 3                              # its west end runs in behind the emblem
    m.sink(p0, p1, 6.5, 27.5, -2, 1, dark)
    frame(m, p0 - 0.5, 6, p1 + 0.5, 28, -2.5, -1.5, trim)
    for x in (-B, B - 2):
        m.block(x, -4, 0, x + 2, 5, 36, dark)
        m.box(x + 0.5, -4.5, 5, x + 1.5, -4, 29, body)
        m.dot(x + 1, -4, 33, glow, 0.8)
    text(m, name, N - w // 2, 24.5, -2, -1, trim if who not in ("helix", "umbra") else dark)
    text(m, name, N - w // 2, 24.5, -3, -2, let)
    m.box(N - w // 2, -1.5, 8, N + w // 2, -1, 8.6, dim)
    # emblem block
    m.block(L - 60, -3, 0, L - 24, 6, 44, dark)
    m.box(L - 57.5, -4, 4.5, L - 26.5, 5, 41.5, body)
    frame(m, L - 59, 4, L - 25, 42, -5, -3, trim, 1.0)
    frame(m, L - 56.5, 6, L - 27.5, 39.5, -4.5, -4, dark)
    for x in (L - 58.5, L - 25.5):
        for z in (4.5, 41.5):
            m.dot(x, -5, z, "bare_metal", 0.6)
    emblem(m, who, L - 42, 9, -4.5, -4, trim if who not in ("helix", "umbra") else dark)
    emblem(m, who, L - 42, 9, -5.5, -4.5, let)
    m.block(L - 54, -3, 44, L - 30, 3, 46, "gunmetal2")
    m.box(L - 52, -3.5, 44.5, L - 32, -3, 45.5, dim)
    # hooded lamps over the name, each on an arm
    for x in range(-16 - more, 58 + more, 18):
        m.box(x + 2.5, -3, 34, x + 3.5, 2, 35.5, "steel2")
        m.block(x, -5.5, 34.5, x + 6, -1.5, 36.5, "gunmetal2")
        m.box(x + 0.5, -5.5, 34, x + 5.5, -2, 34.5, glow if who != "umbra" else "umbra_seam")
        m.box(x + 0.5, -5.5, 36, x + 5.5, -5, 36.5, trim)
    return m


def halves(m):
    """A sign as two models, cut down the middle (its sheet is too wide)."""
    m.soften()
    out = []
    for g in (m.g[:m.sx // 2], m.g[m.sx // 2:]):
        h = V.Model(m.sx // 4, m.sy // 2, m.sz // 2)
        h.g, h.soft = g.copy(), False
        out.append(h)
    return out


def build_crest(who):
    body, dark, trim, glow, dim, let = MAKERS[who]
    m = V.Model(34, 6, 38)
    m.block(-17, -1, 0, 17, 2, 34, dark)
    m.box(-15.5, -2, 1.5, 15.5, 1, 32.5, body)
    frame(m, -17, 0, 17, 34, -2, 1, trim, 1.0)
    frame(m, -14.5, 2.5, 14.5, 31.5, -2.5, -2, dark)
    for x in (-15.5, 15.5):
        hoop(m, (x, 0.5, 35), 0.9, 0.35, "steel2", "xz")
        m.bar((x, 0.5, 36), (x, 0.5, 38), 0.4, "steel2")
    emblem(m, who, 0, 3, -2.5, -2, trim if who not in ("helix", "umbra") else dark)
    emblem(m, who, 0, 3, -3, -2.5, let)
    return m


# ============================================================== showpieces


def _base(m, who, h=4):
    body, dark, trim, glow, dim, _l = MAKERS[who]
    m.block(-24, -16, 0, 24, 16, h - 1, dark, r=1.5)
    m.block(-23.5, -15.5, h - 1, 23.5, 15.5, h, dark, r=1.5)
    X, Y = K.xy(m)
    d = np.maximum(np.abs(X) - 24, np.abs(Y) - 16)
    m.fill(((d > -2) & (d < -1.2))[:, :, None] & (m._grid()[2] > h - 0.5) & (m._grid()[2] < h), trim, only_solid=True)
    m.box(-20, -16, 1, 20, -15.5, 2, dim)
    for x in (-21.5, 21.5):
        m.dot(x, -16, 1.5, trim, 0.7)


def build_show(who):
    m = V.Model(48, 32, 42)
    rnd = random.Random(D.name_seed(who) + 3)
    _base(m, who)
    if who == "optimus":                       # a drill head biting into an ore boulder
        for _ in range(26):
            m.ellipsoid((13 + rnd.uniform(-6, 6), rnd.uniform(-7, 7), 4 + rnd.uniform(0, 9)), (rnd.uniform(3.5, 5), rnd.uniform(3.5, 5), rnd.uniform(3, 5)), rnd.choice(("rock1", "rock2", "rock3")))
        for _ in range(26):                    # gold showing in the breaks
            m.ellipsoid((11 + rnd.uniform(-7, 8), rnd.uniform(-10, 3), rnd.uniform(6, 16)), (rnd.uniform(0.6, 1.5), rnd.uniform(0.6, 1.5), rnd.uniform(0.5, 1.1)), "gold", only_solid=True)
        for _ in range(16):                    # chips on the plinth
            m.dot(rnd.uniform(0, 21), rnd.uniform(-14, -9), 4.4, rnd.choice(("rock1", "rock2", "gold")), rnd.uniform(0.5, 1.1))
        m.block(-21, -7, 4, -8, 7, 6, "opt_iron2", r=1)
        for y in (-6, 4):                      # the cradle: two frames with a cross brace
            for x in (-20, -10.5):
                m.box(x, y, 6, x + 1.5, y + 2, 14, "opt_iron")
            m.bar((-19, y + 1, 6.5), (-10, y + 1, 13), 0.5, "steel2")
            m.bar((-10, y + 1, 6.5), (-19, y + 1, 13), 0.5, "steel2")
        m.cylinder((-20.5, 0, 18), 7, 13.5, "x", "opt_yellow")
        for x in (-19.5, -15.5, -11.5, -8.5):  # bands and cooling ribs
            m.cylinder((x, 0, 18), 7.5, 1, "x", "opt_iron2")
        for q in range(12):
            t = q * math.tau / 12
            m.bar((-14.3, 7 * math.cos(t), 18 + 7 * math.sin(t)), (-11.8, 7 * math.cos(t), 18 + 7 * math.sin(t)), 0.45, "opt_iron")
            m.dot(-7.3, 6.4 * math.cos(t), 18 + 6.4 * math.sin(t), "bare_metal", 0.55)
        m.sag((-18, -6.5, 21), (-9, -6.5, 21), 4, 0.6, "dark")
        m.block(-18, -3, 24.5, -13, 3, 27, "opt_iron2")
        m.dot(-15.5, -2.8, 25.8, "lamp_amber", 0.7)
        for i in range(32):                    # the cone, grooved, with a spiral of teeth
            x = -7 + i * 0.5
            m.cylinder((x, 0, 18), 7.6 * (1 - i / 34), 0.5, "x", "steel" if i % 4 < 2 else "steel2")
        for i in range(30):
            r = 7.6 * (1 - i / 34)
            for q in range(3):
                t = i * 0.35 + q * math.tau / 3
                m.dot(-6.8 + i * 0.5, r * math.cos(t), 18 + r * math.sin(t), "bare_metal", 0.75)
    elif who == "atlas":                       # strapped containers, and crates open with their goods
        for (x, y, z, c) in ((-22, 1, 4, "atlas_green"), (0, 1, 4, "atlas_cream2"), (-12, 1, 18, "atlas_green2")):
            alt = "atlas_green2" if c == "atlas_cream2" else "dark"
            m.box(x, y, z, x + 21, y + 13, z + 13, c)
            for i in np.arange(x + 1.5, x + 19.5, 1.5):            # corrugated sides
                m.box(i, y - 0.01, z + 1.5, i + 0.75, y + 0.5, z + 11.5, 0)
            for (a0, a1) in ((x, x + 1), (x + 20, x + 21)):       # corner posts and castings
                m.box(a0, y - 0.5, z, a1, y + 0.5, z + 13, alt)
                for zz in (z, z + 12):
                    m.box(a0 - 0.0, y - 0.5, zz, a1, y + 1, zz + 1, "steel2")
            m.box(x, y - 0.5, z, x + 21, y + 0.5, z + 1, alt)
            m.box(x, y - 0.5, z + 12, x + 21, y + 0.5, z + 13, alt)
            m.box(x + 7.5, y - 0.5, z + 5, x + 13.5, y + 0.5, z + 9, "atlas_cream2" if c != "atlas_cream2" else "atlas_green")
            m.box(x + 8.5, y - 0.6, z + 6.5, x + 12.5, y, z + 7.2, alt)
            for i in np.arange(y + 2, y + 12, 2):                  # roof ribs
                m.box(x + 1, i, z + 12.5, x + 20, i + 1, z + 13, 0)
            for i in (x + 4.5, x + 15.5):                          # straps with a buckle
                m.box(i, y - 1, z, i + 1, y + 13, z + 13.5, "ochre")
                m.box(i - 0.5, y - 1.5, z + 3, i + 1.5, y - 0.5, z + 5, "steel2")
        for (x, y, w, d, h, wood) in ((-20, -13, 12, 10, 8, "wood_warm"), (4, -12, 12, 8, 6, "wood_warm2")):
            m.box(x, y, 4, x + w, y + d, 4 + h, wood)
            for z in np.arange(6, 4 + h, 2):
                m.box(x, y - 0.01, z, x + w, y + 0.5, z + 0.5, 0)
            for a0 in (x, x + w - 1):
                m.box(a0, y - 0.5, 4, a0 + 1, y, 4 + h, "bark")
        m.box(-19, -12, 9, -9, -4, 12.5, 0)
        m.box(-19, -12, 8.5, -9, -4, 9, "bark2")
        for x in np.arange(-17.7, -9, 2.6):                         # fruit, in rows
            for y in np.arange(-10.8, -4, 2.6):
                m.ellipsoid((x, y, 10.3), (1.25, 1.25, 1.25), rnd.choice(("orange", "fabric_sage", "war_red")))
                m.dot(x, y, 11.6, "bark2", 0.35)
        m.bar((-7.5, -12.5, 4.5), (-6.2, -4, 12.3), 0.6, "wood_warm")     # its lid, leaning
        m.bar((-6.5, -12.5, 4.5), (-5.2, -4, 12.3), 0.6, "wood_warm")
        m.block(5, -11, 10, 13, -5, 15, "wood_warm")
        m.box(5, -11.5, 12, 13, -11, 12.5, "steel2")
        m.box(8.4, -11.6, 11.6, 9.6, -11, 13, "brass")
    elif who == "corvane":                     # a gilded orrery over a velvet plinth
        for r, z0, z1, c in ((13, 4, 5, "corv_gold"), (12.5, 5, 6.5, "corv_navy"), (13, 6.5, 7, "corv_gold"), (12, 7, 7.5, "corv_navy2"), (5, 7, 8, "corv_gold2"), (3.6, 8, 9.5, "corv_gold"), (2.4, 9.5, 10.5, "corv_gold2")):
            m.cylinder((0, 0, z0), r, z1 - z0, "z", c)
        for q in range(16):
            t = q * math.tau / 16
            m.dot(11 * math.cos(t), 11 * math.sin(t), 7.6, "corv_gold2", 0.45)
        m.cylinder((0, 0, 10), 1.3, 8, "z", "corv_gold", r2=0.8)
        for z in (12, 15):
            m.ellipsoid((0, 0, z), (1.8, 1.8, 0.7), "corv_gold2")
        x, y, z = m._grid()                                          # the planet: seas, land, a cap of ice
        ball = x ** 2 + y ** 2 + (z - 23) ** 2 <= 36
        land = np.sin(x * 0.8 + 1.3 * np.sin(z * 0.6)) + np.sin(y * 0.7 + z * 0.5 + 1) > 0.5
        m.fill(ball, "blue2")
        m.fill(ball & land, "teal")
        m.fill(ball & (z > 27.6), "ivory")
        hoop(m, (0, 0, 23), 15, 0.5, "corv_gold", squash=0.6, tip=7)
        hoop(m, (0, 0, 23), 11, 0.5, "corv_gold2", tip=-5)
        hoop(m, (0, 0, 23), 9.6, 0.45, "corv_gold", "yz", squash=1.2)
        m.ellipsoid((15, 0, 30), (2, 2, 2), "ivory")
        m.dot(14.4, -1.6, 30.6, "steel2", 0.7)
        m.ellipsoid((-9.4, 5, 27.6), (1.6, 1.6, 1.6), "teal")
        m.bar((0, 0, 35), (0, 0, 37), 0.5, "corv_gold2")
        m.dot(0, 0, 37.6, "corv_gold", 0.9)
        for x in (-20, 20):
            for y in (-12, 12):
                m.cylinder((x, y, 4), 1.5, 0.7, "z", "corv_gold2")
                m.cylinder((x, y, 4), 0.75, 8.5, "z", "corv_gold")
                m.ellipsoid((x, y, 13), (1.3, 1.3, 1.3), "corv_gold")
        for y in (-12, 12):
            m.sag((-20, y, 11.4), (0, y, 11), 2.6, 0.65, "war_red2")
            m.sag((0, y, 11), (20, y, 11.4), 2.6, 0.65, "war_red2")
            m.cylinder((0, y, 4), 0.75, 7, "z", "corv_gold")
            m.dot(0, y, 11.4, "corv_gold", 1.0)
    elif who == "wartech":                     # a twin-barrel ship turret and a rack of missiles
        m.cylinder((-10, 2, 4), 11, 3, "z", "war_gun2")
        m.cylinder((-10, 2, 7), 10.4, 0.5, "z", "steel2")
        m.cylinder((-10, 2, 7.5), 9, 2.5, "z", "war_red2")
        for q in range(20):
            t = q * math.tau / 20
            m.dot(-10 + 10 * math.cos(t), 2 + 10 * math.sin(t), 7.5, "bare_metal", 0.5)
        x, y, z = m._grid()
        slope = np.maximum(z - 16, 0) * 0.7                          # the house, its armour sloped back
        house = (x > -18 + slope) & (x < -2.5 - slope) & (y > -5.5 + slope) & (y < 10 - slope) & (z > 10) & (z < 22)
        m.fill(house, "war_gun")
        m.fill(house & (np.abs(x + 10.5) < 0.3), "war_gun2")
        m.fill(house & (np.abs(z - 15.8) < 0.3), "war_gun2")
        m.block(-14, -1.5, 22, -7, 5.5, 23.5, "war_red")             # hatch and sight
        m.cylinder((-10.5, 2, 23.5), 1.8, 0.7, "z", "war_gun2")
        m.box(-17.5, -6, 11.5, -12, -5, 15, "war_gun2")
        m.box(-9, -6, 11.5, -4, -5, 15, "war_gun2")
        for x0 in (-17, -8.5):
            m.box(x0, -6.2, 12.2, x0 + 1.5, -5.8, 14.3, "war_red")
        m.box(-11.8, -6.2, 13, -9.4, -5, 14.4, "dark")
        m.box(-11.2, -6.4, 13.4, -10, -5.8, 14, "lamp_red")
        for y0 in (-1, 5):                                           # barrels: jacket, vents, muzzle brake
            m.cylinder((-5, y0, 16), 2.7, 3.5, "x", "war_gun2")
            m.cylinder((-2, y0, 16), 2.1, 8, "x", "war_gun")
            m.cylinder((6, y0, 16), 1.35, 13, "x", "steel2")
            for q in range(4):
                m.cylinder((-0.8 + q * 1.8, y0, 16), 2.4, 0.6, "x", "war_gun2")
            m.cylinder((18, y0, 16), 2, 3.5, "x", "war_gun2")
            m.cylinder((19, y0, 16), 2.1, 0.6, "x", "dark")
            m.cylinder((20.3, y0, 16), 2.1, 0.6, "x", "dark")
            m.cylinder((21, y0, 16), 1, 1, "x", "dark")
        m.block(4, -14, 4, 23, -6, 6.5, "war_gun2")
        m.box(4.5, -14.1, 5, 22.5, -13.5, 5.6, "war_red")
        for z in (12, 16.5):                                         # the rack's rails
            m.box(4.5, -8, z, 22.5, -7.3, z + 0.7, "steel2")
        for q in (4.5, 21.8):
            m.box(q, -8, 6.5, q + 0.7, -7.3, 18, "steel2")
        for i in range(4):
            x0 = 6.4 + i * 4.6
            m.cylinder((x0, -10.4, 6.5), 1.15, 0.8, "z", "dark")
            m.cylinder((x0, -10.4, 7.3), 1.6, 12, "z", "helix_white2")
            m.cylinder((x0, -10.4, 9), 1.65, 0.6, "z", "war_red")
            m.cylinder((x0, -10.4, 17.4), 1.65, 0.9, "z", "war_red")
            m.ellipsoid((x0, -10.4, 19.3), (1.55, 1.55, 3.6), "war_red")
            for q in range(4):
                t = q * math.tau / 4 + 0.78
                for h in range(6):
                    m.bar((x0, -10.4, 7.4 + h * 0.5), (x0 + (3.1 - h * 0.3) * math.cos(t), -10.4 + (3.1 - h * 0.3) * math.sin(t), 7.4 + h * 0.5), 0.3, "war_red2", only_empty=True)
    elif who == "helix":                       # a double strand turning in a glass-ribbed column
        for r, z0, z1, c in ((13, 4, 6, "helix_white2"), (12.4, 6, 6.5, "steel2"), (12, 6.5, 7, "helix_white2")):
            m.cylinder((0, 0, z0), r, z1 - z0, "z", c)
        rr = np.hypot(*K.xy(m))
        m.col((rr > 8.6) & (rr < 9.8), 6.5, 7, "cyan_dim")
        m.col((rr > 10.4) & (rr < 13), 37, 40, "steel")              # an open collar: the camera looks down through it
        m.col((rr > 12.4) & (rr < 13), 38, 39, "helix_cyan")
        m.col((rr > 11) & (rr < 12.4), 39.5, 40, "helix_white2")
        for a in range(6):
            x, y = 12 * math.cos(a * math.pi / 3 + 0.5), 12 * math.sin(a * math.pi / 3 + 0.5)
            m.cylinder((x, y, 6.5), 1.1, 1.5, "z", "steel2")
            if y > 0:
                m.bar((x, y, 7), (x, y, 37.5), 0.5, "steel")
        for i in range(0, 117):                                      # two round strands, a rung every quarter turn
            z = 8 + i * 0.25
            a = z * 0.27
            for s, c in ((0, "helix_cyan"), (math.pi, "helix_white")):
                m.ellipsoid((7 * math.cos(a + s), 7 * math.sin(a + s), z), (1.25, 1.25, 1.0), c)
            if i % 9 == 4:
                p, q = (6 * math.cos(a), 6 * math.sin(a), z), (-6 * math.cos(a), -6 * math.sin(a), z)
                mid = (0, 0, z)
                m.bar(p, mid, 0.55, "helix_cyan")
                m.bar(mid, q, 0.55, "steel")
                m.dot(0, 0, z, "bare_metal", 0.9)
        for x in (-20, 16):                                          # sample stations
            m.block(x, -10, 4, x + 4.5, 2, 12, "helix_white2", r=1)
            m.box(x + 0.5, -10.1, 6.5, x + 4, -9.5, 10.5, "dark")
            m.box(x + 1, -10.3, 7, x + 3.5, -9.7, 10, "cyan_dim")
            for y in (-7.5, -4.5, -1.5):
                m.cylinder((x + 2.2, y, 12), 1.05, 0.5, "z", "steel2")
                m.cylinder((x + 2.2, y, 12.5), 0.7, 2.2, "z", "helix_cyan")
    elif who == "tidewright":                  # a great copper-banded anchor, its chain down to a winch
        for y in np.arange(-12, 2, 2):
            m.box(-22, y, 4, -6, y + 1.5, 6, "wood_warm")
        m.box(-22, -12, 4, -6, 2, 5, "bark2")
        m.cylinder((-20, -5, 12), 4, 12, "x", "gunmetal2")
        for i in range(9):                                           # cable laid on the drum
            m.cylinder((-19 + i * 1.12, -5, 12), 5, 0.75, "x", "copper")
        for x in (-20, -9):
            m.cylinder((x, -5, 12), 6, 0.8, "x", "gunmetal2")
            m.cylinder((x - 0.2, -5, 12), 5, 0.4, "x", "steel2")
        for x in (-21.5, -7.5):
            m.bar((x, -9, 6), (x, -5, 12), 0.7, "gunmetal")
            m.bar((x, -1, 6), (x, -5, 12), 0.7, "gunmetal")
            m.dot(x, -5, 12, "brass", 1.3)
        m.bar((-7, -5, 12), (-5.5, -5, 12), 0.5, "steel2")
        m.bar((-5.5, -5, 12), (-5.5, -8.5, 14), 0.5, "steel2")
        m.box(8.6, 1.2, 9, 12.4, 4.8, 35, "teal2")
        m.box(9.4, 0.9, 10, 11.6, 5.1, 34, "teal2")
        for z in (12, 20, 28):
            m.block(8, 0.5, z, 13, 5.5, z + 2, "copper", r=1)
            m.dot(10.5, 0.4, z + 1, "bare_metal", 0.6)
        m.bar((0.6, 3, 31.2), (20.4, 3, 31.2), 1.15, "gunmetal2")
        for x in (1, 20):
            m.ellipsoid((x, 3, 31.2), (1.9, 1.9, 1.9), "copper")
        pts = [(10.5 + 11 * math.cos(a), 3, 17 + 11 * math.sin(a)) for a in np.linspace(math.pi, math.tau, 25)]
        for p, q in zip(pts, pts[1:]):                                # the arms, and a fluke at each end
            m.bar(p, q, 1.8, "teal2")
        for s in (-1, 1):
            for k in range(14):
                hw = 3.2 * (1 - k / 14)
                m.box(10.5 + s * 11 - hw, 1.4, 15 + k * 0.5, 10.5 + s * 11 + hw, 4.6, 15.5 + k * 0.5, "copper")
        m.dot(10.5, 3, 5.4, "copper", 2.0)
        hoop(m, (10.5, 3, 37.2), 2.9, 0.8, "steel2", "xz")
        for k in range(21):                                           # chain: links on edge and flat in turn
            u0, u1 = k / 21, (k + 1.25) / 21
            ends = []
            for u in (u0, min(u1, 1)):
                ends.append(np.array((9 - 24 * u, 2 - 5 * u, 36 * (1 - u) + 17 * u - 14 * math.sin(math.pi * u))))
            side = np.array((0, 0.9, 0)) if k % 2 else np.array((0, 0, 0.8))
            for sg in (-1, 1):
                m.bar(ends[0] + side * sg, ends[1] + side * sg, 0.45, "steel2" if k % 2 else "steel")
        m.cylinder((-14, 9, 4), 3.6, 10, "z", "wood_warm2", r2=3.6)
        m.ellipsoid((-14, 9, 9), (4.3, 4.3, 6.5), "wood_warm2")
        for z in (5, 8.6, 12.2):
            m.cylinder((-14, 9, z), 4.4, 0.8, "z", "copper")
    elif who == "halcyon":                     # a brass telescope on its tripod, trunks packed for the voyage
        for a in (0.3, 2.4, 4.5):
            foot = (4.4 + 10 * math.cos(a), 9 * math.sin(a), 4.4)
            m.bar((4.4, 0, 21), foot, 0.75, "bark")
            m.dot(*foot, "brass", 0.9)
            m.bar((4.4 + 5 * math.cos(a), 4.5 * math.sin(a), 12.6), (4.4, 0, 12.6), 0.35, "brass")
        m.cylinder((4.4, 0, 19), 2, 3, "z", "brass")
        m.cylinder((4.4, 0, 22), 1.2, 3, "z", "bark2")
        p0, p1 = np.array((-9.0, 0, 21)), np.array((19.0, 0, 36))
        for u0, u1, r, c in ((0, 0.3, 1.7, "brass"), (0.27, 0.66, 2.5, "red2"), (0.62, 1.0, 3.3, "red2")):
            m.bar(p0 + (p1 - p0) * u0, p0 + (p1 - p0) * u1, r, c)
        for u, r in ((0.02, 2.1), (0.28, 2.8), (0.45, 2.75), (0.63, 3.6), (0.8, 3.5), (0.99, 3.8)):       # brass collars
            m.bar(p0 + (p1 - p0) * (u - 0.006), p0 + (p1 - p0) * (u + 0.006), r, "brass")
        m.ellipsoid((21, 0, 37), (2.4, 2.6, 2.6), "glass")
        m.bar((-10.6, 0, 20.1), (-9, 0, 21), 1.0, "dark")
        m.bar((3, -2.6, 30), (9, -2.6, 33.2), 0.6, "brass")            # finder scope
        for (x, y, z, w, d, h, c) in ((-22, -2, 4, 14, 12, 11, "red2"), (-20, 0, 15, 10, 8, 6, "ivory")):
            m.block(x, y, z, x + w, y + d, z + h, c, r=1)
            m.box(x, y - 0.01, z + h - 3.2, x + w, y + 0.5, z + h - 2.8, "bark2")
            for q in (x + 2.5, x + w - 4):
                m.box(q, y - 0.5, z, q + 1.5, y + d, z + h + 0.5, "bark")
                m.box(q + 0.2, y - 1, z + h - 4, q + 1.3, y, z + h - 2, "brass")
            for q in (x, x + w - 1):
                for zz in (z, z + h - 1):
                    m.box(q, y - 0.5, zz, q + 1, y + 1, zz + 1, "brass")
            m.bar((x + w / 2 - 1.6, y - 0.8, z + h - 5), (x + w / 2 + 1.6, y - 0.8, z + h - 5), 0.45, "bark2")
        x, y, z = m._grid()                                            # a globe on a stand
        ball = (x + 15) ** 2 + (y + 10) ** 2 + (z - 9.4) ** 2 <= 16
        m.fill(ball, "blue2")
        m.fill(ball & (np.sin(x * 1.1 + 1.2 * np.sin(z)) + np.sin(y + z * 0.8) > 0.5), "ochre2")
        hoop(m, (-15, -10, 9.4), 4.7, 0.4, "brass", "xz")
        m.cylinder((-15, -10, 4), 2.6, 0.8, "z", "bark2")
        m.bar((-15, -10, 4.5), (-15, -10, 5.2), 0.8, "brass")
    else:                                      # a black monolith split by an eye of light
        x, y, z = m._grid()
        w = 11 - 0.16 * z
        body = (np.abs(x) < w) & (np.abs(y - 0.5) < 4.5) & (z > 4) & (z < 40) & (np.abs(x) - w + np.maximum(np.abs(y - 0.5) - 3.5, 0) < 0)
        m.fill(body, "umbra_black")
        m.fill(body & (z % 7 < 0.5) & (y < -3.5), 0)                  # courses cut into the face
        eye = (np.abs(z - 22) < 4.8 * np.sqrt(np.maximum(0, 1 - (x / 9.0) ** 2))) & (y < -3) & (y > -4.5)
        rim = (np.abs(z - 22) < 5.6 * np.sqrt(np.maximum(0, 1 - (x / 9.4) ** 2))) & (y < -3.5) & (y > -4.5)
        m.fill(rim & ~eye, "umbra_black2")
        m.fill(eye & (y < -3.5), 0)
        m.fill(eye & (y > -3.5), "umbra_violet")
        m.fill((np.hypot(x, z - 22) < 3.6) & (y > -4) & (y < -3), "umbra_black2")
        m.fill((np.abs(x) * 1.6 + np.abs(z - 22) * 0.9 < 2.6) & (y > -4.5) & (y < -3), "umbra_seam")
        for a in np.linspace(0, math.tau, 13)[:-1]:                    # lashes of light
            u, v = math.cos(a), math.sin(a)
            m.bar((9.6 * u if abs(u) > 0.3 else 3.4 * u, -4, 22 + 6.6 * v), (10.4 * u if abs(u) > 0.3 else 3.8 * u, -4, 22 + 8.4 * v), 0.3, "umbra_seam", only_solid=True)
        for x0, h in ((-19, 14), (-15, 21), (14, 21), (18, 14)):       # slabs either side, a lit seam in each
            top = 4 + h
            slab = (x > x0) & (x < x0 + 3) & (y > -3) & (y < 4) & (z > 4) & (z < top - (y + 3) * 0.35)
            m.fill(slab, "umbra_black")
            m.box(x0 + 1, -3.01, 5.5, x0 + 2, -2.5, 2.5 + h, 0)
            m.box(x0 + 1.25, -2.6, 6, x0 + 1.75, -2, 2 + h, "umbra_seam")
        m.col(np.hypot(K.xy(m)[0], K.xy(m)[1] + 11) < 3.4, 4, 4.5, "umbra_black2")
        m.col(np.abs(np.hypot(K.xy(m)[0], K.xy(m)[1] + 11) - 2.4) < 0.4, 4, 4.5, "umbra_violet")
    return m


# ================================================================== stands


def build_step():
    m = V.Model(18, 14, 5)
    m.soft = False
    m.box(-9, -7, 0, 9, 7, 4, "gunmetal")
    m.box(-9, -7, 0, 9, -6.5, 2, "dark")
    X, Y = K.xy(m)
    m.col((Y > -6), 3.5, 4, "floor3")
    tread = (Y > -5) & (Y < 1.5)
    m.col(tread & (np.floor(X * 2) % 4 == 0), 3.5, 4, "gunmetal2")
    m.col(tread & (np.floor(X * 2) % 4 == 2), 4, 4.5, "floor3")
    m.col((np.abs(X + 8.75) < 0.3) & (Y > -6), 3.5, 4, 0)
    m.col(Y < -6, 3, 4, "orange2")
    m.col(Y < -6.5, 3.5, 4, 0)
    m.box(-5, -7, 2, 5, -6.5, 3, "window_dim")
    for x in (-7, 7):
        m.dot(x, -6.8, 2.5, "steel2", 0.5)
    return m


def build_rim():
    m = V.Model(18, 14, 9)
    m.soft = False
    m.box(-9, -7, 0, 9, 7, 7, "gunmetal2")
    m.box(-9, -7, 3, 9, -6.5, 6, "orange")
    m.box(-9, -7, 3.5, 9, -6.5, 3.8, "orange2")
    for x in (-9, 0):
        m.box(x, -7.01, 0, x + 0.5, -6.5, 7, "dark")
    for x in np.arange(-7.5, 8, 1.5):                 # vents under the band
        m.box(x, -7.01, 0.5, x + 0.75, -6.5, 2.5, "dark")
    X, Y = K.xy(m)
    m.col(Y > -7, 6.5, 7, "gunmetal")
    m.box(-9, -6.5, 7, 9, -5, 8, "orange2")
    m.box(-9, -5.5, 7.5, 9, -5, 8, "orange")
    m.box(-0.5, -7, 6.5, 0.5, -4.5, 8.01, "dark")
    for x in (-4, 5):                                 # lamps let into the rim
        m.box(x - 1.5, -6.5, 7, x + 1.5, -4.5, 8.01, "gunmetal2")
        m.box(x - 1, -6.5, 7.5, x + 1, -5, 8.01, "lamp_amber")
    m.col(np.abs(Y - 0.5) < 0.3, 6.5, 7, 0)
    m.col((np.abs(X - 0.5) < 0.5) & (Y > 1) & (Y < 5), 6.5, 7, "orange2")
    for x in (-7.5, 7.5):
        m.dot(x, -2.5, 7, "steel2", 0.6)
    return m


def build_plate(v):
    m = V.Model(16, 16, 7)
    m.soft = False
    m.box(-8, -8, 0, 8, 8, 6, "gunmetal2")
    X, Y = K.xy(m)
    m.col(np.ones_like(X, bool), 5.5, 6, "floor")
    m.col((X < -7.5) | (Y < -7.5), 5.5, 6, 0)
    m.col((X < -7.5) | (Y < -7.5), 5, 5.5, "floor2")
    if v:                                              # a grille over a duct
        g = (np.abs(X) < 5.5) & (np.abs(Y) < 5.5)
        m.col(g, 5.5, 6, "floor3")
        slot = (np.abs(X) < 5) & (np.abs(Y) < 5) & (np.floor(Y * 2) % 3 != 0) & (np.abs(X) > 0.4)
        m.col(slot, 5.5, 6, 0)
        m.col(slot, 5, 5.5, "floor2")
    else:
        m.col((np.abs(np.maximum(np.abs(X), np.abs(Y)) - 4.5) < 0.3), 5.5, 6, "floor2")
    for x in (-6, 6.5):
        for y in (-6, 6.5):
            m.dot(x, y, 5.8, "steel2", 0.6)
    return m


def build_post():
    m = V.Model(7, 7, 16)
    for r, z0, z1, c in ((3, 0, 1.5, "gunmetal2"), (2.5, 1.5, 2, "steel2"), (2, 2, 9, "gunmetal"), (2.2, 3.5, 5, "orange"), (2.4, 8.5, 9, "gunmetal2"),
                         (1.6, 9, 13, "lamp_amber"), (3, 13, 14, "gunmetal2"), (2.2, 14, 14.5, "gunmetal2"), (1, 14.5, 15, "orange")):
        m.cylinder((0, 0, z0), r, z1 - z0, "z", c)
    for q in range(4):                                 # the cage round the lamp
        t = q * math.tau / 4 + 0.78
        m.bar((2.3 * math.cos(t), 2.3 * math.sin(t), 9), (2.3 * math.cos(t), 2.3 * math.sin(t), 13), 0.36, "steel2")
    m.soft = False
    return m


def build_mast():
    m = V.Model(20, 12, 56)
    m.block(-5, -4, 0, 5, 5, 3, "gunmetal2", r=1.5)
    m.block(-4, -3, 3, 4, 4, 4, "gunmetal", r=1)
    X, Y = K.xy(m)
    m.col((np.maximum(np.abs(X) - 5, np.abs(Y - 0.5) - 4.5) > -1.2) & (np.maximum(np.abs(X) - 5, np.abs(Y - 0.5) - 4.5) < -0.6), 2.5, 3, "orange", only_solid=True)
    m.box(-2, -4.1, 1, 2, -3.6, 2, "window_dim")
    for x in (-1.6, 1.6):                              # a square lattice mast
        for y in (0, 3):
            m.bar((x, y, 4), (x, y, 46), 0.5, "steel2")
    for i, z in enumerate(range(4, 44, 5)):
        s = 1 if i % 2 else -1
        for y in (0, 3):
            m.bar((-1.6 * s, y, z), (1.6 * s, y, z + 5), 0.36, "steel2")
        for x in (-1.6, 1.6):
            m.bar((x, 0, z), (x, 3, z + 5), 0.36, "gunmetal")
    m.sag((2.6, 1, 44), (2.6, 1, 4.5), 0, 0.4, "dark")
    m.box(-9, 0, 45, 9, 2, 46.5, "gunmetal2")
    m.bar((-9, 1, 50.5), (9, 1, 50.5), 0.5, "steel2")
    for x in (-9, -3, 3):                              # three floods: finned back, barn doors, a sunk lamp
        m.block(x + 0.25, -4, 46, x + 5.75, 1, 52, "gunmetal")
        for z in np.arange(46.5, 52, 1):
            m.box(x + 0.25, 1, z, x + 5.75, 1.5, z + 0.5, "gunmetal2")
        m.box(x + 0.75, -4.5, 46.5, x + 5.25, -3.5, 51.5, "dark")
        m.box(x + 1, -4.4, 46.8, x + 5, -3.5, 51.2, "lamp_amber")
        m.box(x + 2.9, -4.6, 46.8, x + 3.2, -4, 51.2, "dark")
        m.box(x + 0.25, -6, 52, x + 5.75, 1, 52.5, "orange2")
    return m


def build_term():
    """A lectern: a slanted screen the visitor reads from the south."""
    m = V.Model(20, 14, 22)
    m.block(-7, -4, 0, 7, 5, 1.5, "gunmetal2", r=1.5)
    m.block(-3, -1, 1.5, 3, 3, 12, "gunmetal", r=1)
    m.box(-1, -1.5, 3, 1, -1, 11, "orange")
    m.box(-2.4, -1.25, 2.5, -1.8, -0.9, 11, "gunmetal2")
    m.box(1.8, -1.25, 2.5, 2.4, -0.9, 11, "gunmetal2")
    x, y, z = m._grid()
    h = 12 + (y + 6) * 0.7                               # the slope, half a voxel at a time
    desk = (np.abs(x) < 9) & (y > -6) & (y < 5) & (np.abs(x) - 9 + np.maximum(np.abs(y + 0.5) - 4.5, 0) < 0)
    m.fill(desk & (z > h - 1.5) & (z < h + 1), "gunmetal2")
    face = desk & (z > h) & (z < h + 1)
    scr = (np.abs(x) < 8) & (y > -5) & (y < 4)
    m.fill(face & ~scr, "orange")
    m.fill(face & scr, "corv_navy2")
    ink = face & scr
    ship = (np.abs(y - 1) < 1.8 * (1 - np.abs(x + 3.5) / 4.0)) & (np.abs(x + 3.5) < 3.8)
    m.fill(ink & ship, "cyan_dim")                        # a hull in plan, wings out
    m.fill(ink & (np.abs(x + 4.6) < 0.6) & (np.abs(y - 1) < 2.6), "cyan_dim")
    for i, yy in enumerate((-4, -2.75, -1.5, -0.25, 1, 2.25)):
        m.fill(ink & (x > 2) & (x < 6.8 - (i * 7 % 4) * 0.8) & (np.abs(y - yy - 0.25) < 0.3), "helix_white2")
        m.fill(ink & (np.abs(x - 1.2) < 0.3) & (np.abs(y - yy - 0.25) < 0.3), "cyan")
    m.fill(ink & (x > -7) & (x < -0.5) & (np.abs(y + 3.6) < 0.6), "window_dim")
    m.box(-9, -6.2, 11, 9, -5.8, 11.8, "orange2")
    m.soft = False
    return m


def build_pad():
    m = V.Model(40, 32, 10)
    X, Y = K.xy(m)

    def oval(a, b):
        return (X / a) ** 2 + (Y / b) ** 2 <= 1.0
    for a, b, z0, z1, c in ((19, 15, 0, 2.5, "gunmetal2"), (18.5, 14.5, 2.5, 3, "gunmetal2"), (16, 12.5, 3, 5.5, "gunmetal"), (15.6, 12.1, 5.5, 6, "gunmetal"), (10, 8, 6, 7.5, "gunmetal2"), (9.6, 7.6, 7.5, 8, "gunmetal2")):
        m.col(oval(a, b), z0, z1, c)
    m.col(oval(18.5, 14.5) & ~oval(17.6, 13.8), 2.5, 3, "orange")
    m.col(oval(14.4, 11.2) & ~oval(12.8, 9.8), 5.5, 6, 0)               # a channel of light
    m.col(oval(14.4, 11.2) & ~oval(12.8, 9.8), 5, 5.5, "cyan_dim")
    ang = np.floor(np.arctan2(Y / 0.78, X) / math.tau * 32)
    m.col(oval(14.4, 11.2) & ~oval(12.8, 9.8) & (ang % 4 == 0), 5.5, 6, "steel2")
    m.col(oval(7.4, 5.8), 7.5, 8, 0)                                      # the projector's lens, sunk
    m.col(oval(7.4, 5.8), 7, 7.5, "cyan_dim")
    m.col(oval(5.6, 4.4) & ~oval(4.8, 3.7), 7, 7.5, "gunmetal2")
    m.col(oval(3.4, 2.6), 7, 7.5, "cyan")
    for a in range(16):
        t = a * math.tau / 16 + 0.2
        m.dot(17.2 * math.cos(t), 13.4 * math.sin(t), 3, "steel", 0.6)
    m.soft = False
    return m


# ==================================================================== nave


def build_nave(v):
    m = _slab(16, 16, "floor2")
    X, Y = K.xy(m)
    top = _Top(m)
    top[:] = "floor"
    vein = np.abs(np.sin(X * 0.31 + 1.3 * np.sin(Y * 0.23 + v * 2.1) + v * 1.3 + 0.35 * np.sin(X * 1.1 - Y * 0.8)))
    top[vein < 0.04] = "floor3"
    top.sink((X < -7.5) | (Y < -7.5), "floor2")
    return m


def build_runner(v):
    m = _slab(16, 16, "floor2")
    X, Y = K.xy(m)
    top = _Top(m)
    d = np.abs(X) + np.abs(Y)
    top[:] = "bark2"
    top[d < 8] = "bark"
    top[np.abs(d - 7.6) < 0.4] = "ochre2"
    top[np.abs(d - 5.6) < 0.25] = "bark2"
    if v:
        top[np.sqrt(np.abs(X)) + np.sqrt(np.abs(Y)) < 2.0] = "ochre2"
    top.sink(Y < -7.5, "bark2")
    return m


def build_kerb():
    m = _slab(16, 16, "floor2")
    X, Y = K.xy(m)
    top = _Top(m)
    top[:] = "floor"
    top[X < -3] = "gunmetal2"
    slot = (np.abs(X + 5.5) < 1.2) & (np.abs(Y) < 6.2)
    top.sink(slot, "dark")
    top.sink((np.abs(X + 5.5) < 0.8) & (np.abs(Y) < 5.8) & (np.abs(Y) > 0.3), "window_dim")
    top[np.abs(X + 2.5) < 0.4] = "brass"
    top.sink((np.abs(X + 7.75) < 0.3) | (Y < -7.5), "floor2")
    return m


def build_medal():
    """An eight-pointed star with an orbit round it and a ship crossing it."""
    m = _slab(160, 112, 0)
    X, Y = K.xy(m)
    yy = Y / 0.7
    r = np.hypot(X, yy)
    a = np.arctan2(yy, X)
    disc = r < 79
    m.col(disc, 0, 2, "floor2")
    top = _Top(m)
    top[disc] = "corv_navy2"
    top.sink(np.abs(r - 75.6) < 0.3, "dark")
    for q, w, c in ((78, 1.8, "brass"), (58, 1.0, "brass"), (55, 0.6, "gold2"), (30, 0.8, "brass")):
        top[np.abs(r - q) < w] = c
    top[(r > 60) & (r < 75) & (np.floor((a + math.pi) * 48 / math.tau) % 4 == 0)] = "bark"
    for k in range(8):
        L = 53 if k % 2 == 0 else 34
        t = k * math.pi / 4
        along = X * math.cos(t) + yy * math.sin(t)
        side = -X * math.sin(t) + yy * math.cos(t)
        w = 8.5 * (1 - along / L)
        pt = (along > 0) & (along < L) & (np.abs(side) < w)
        top[pt & (side >= 0)] = "gold2" if k % 2 == 0 else "copper"
        top[pt & (side < 0)] = "ochre2" if k % 2 == 0 else "rust2"
    top[r < 7] = "ivory2"
    top[r < 4] = "brass"
    top[np.abs(r - 5.4) < 0.4] = "brass"
    return m


MODELS = {"vx_sl_step": build_step, "vx_sl_rim": build_rim, "vx_sl_plate": lambda: build_plate(0), "vx_sl_plate_v2": lambda: build_plate(1),
          "vx_sl_post": build_post, "vx_sl_mast": build_mast, "vx_sl_term": build_term, "vx_sl_pad": build_pad,
          "vx_sl_runner": lambda: build_runner(0), "vx_sl_runner_v2": lambda: build_runner(1), "vx_sl_kerb": build_kerb, "vx_sl_medal": build_medal}
for _v in range(3):
    MODELS["vx_sl_nave" + ("_v%d" % (_v + 1) if _v else "")] = lambda v=_v: build_nave(v)
for _w in MAKERS:
    MODELS["vx_sl_floor_" + _w] = lambda w=_w: _floor(w, 0)
    MODELS["vx_sl_floor_%s_v2" % _w] = lambda w=_w: _floor(w, 1)
    MODELS["vx_sl_edge_" + _w] = lambda w=_w: _edge(w)
    MODELS["vx_sl_wall_" + _w] = lambda w=_w: build_wall(w)
    MODELS["vx_sl_sign_" + _w] = lambda w=_w: halves(build_sign(w))[0]
    MODELS["vx_sl_name_" + _w] = lambda w=_w: halves(build_sign(w))[1]
    MODELS["vx_sl_crest_" + _w] = lambda w=_w: build_crest(w)
    MODELS["vx_sl_show_" + _w] = lambda w=_w: build_show(w)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_sl_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
