"""Galaxy at Large: SHIP SALES HALL kit (stations/sales_depth.gd). Each maker
has a floor of its own material, a back wall with its emblem and name, and a
piece from its own world on show; the ships stand on stepped round stands
built from rings of blocks, so one kit fits a hull of any size.

Run from the repo root:
    python3 art/voxel/pipeline/sales.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. "orange" and
"orange2" take the maker's colour. Makers (MAKERS): optimus, atlas, corvane,
wartech, helix, umbra, tidewright, halcyon.

| Model | Size | What |
|---|---|---|
| vx_sl_floor_<maker>, _v2 | 48x48x4 | a maker's floor (3 x 3 tiles) |
| vx_sl_edge_<maker> | 48x16x4 | its border strip (3 x 1 tiles) |
| vx_sl_wall_<maker> | 48x5x13 | low back wall |
| vx_sl_sign_<maker> | 124x12x50 (wider for a long name) | back wall with emblem and name |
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
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
line3 = KL.line3
vox = D.vox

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


def text(m, s, x0, z_top, j, mat, k=2, gap=2):
    """Raised letters on an upright face: row j, k voxels a pixel."""
    x = x0
    for ch in s:
        for p, on in enumerate(FONT[ch].replace(" ", "")):
            if on == "#":
                a, b = x + (p % 5) * k, z_top - (p // 5 + 1) * k
                KI.face_cells(m, a + 0.5, a + k - 0.5, b, b + k, mat, j=j)
        x += 5 * k + gap


def text_w(s, k=2, gap=2):
    return len(s) * (5 * k + gap) - gap


def emblem(m, who, cx, z0, j, mat, k=2):
    for r, row in enumerate(EMBLEMS[who]):
        for i, ch in enumerate(row):
            if ch == "#":
                x = cx - 7 * k + i * k
                z = z0 + (13 - r) * k
                KI.face_cells(m, x + 0.5, x + k - 0.5, z, z + k, mat, j=j)


# ================================================================== floors


def _slab(sx, sy, mat):
    m = V.Model(sx, sy, 4)
    m.box(-sx / 2, -sy / 2, 0, sx / 2, sy / 2, 2, mat)
    return m


def _floor(who, v):
    m = _slab(48, 48, "floor2")
    rnd = random.Random(D.name_seed(who) + v * 17)
    X, Y = K.xy(m)
    fx, fy = np.floor(X + 24).astype(int), np.floor(Y + 24).astype(int)
    top = m.g[:, :, 1]
    if who == "optimus":                       # worn tread plate, bolted, with a hazard-edged hatch
        top[:] = M["floor"]
        top[((fx + fy) % 4 == 0) & (fx % 2 == 0)] = M["floor3"]
        top[(fx % 24 == 0) | (fy % 24 == 0)] = M["dark"]
        for x in (2, 21, 26, 45):
            for y in (2, 21, 26, 45):
                top[x:x + 1, y:y + 1] = M["steel2"]
        if v:
            h = (np.abs(X - 12) < 9) & (np.abs(Y - 12) < 9)
            i = (np.abs(X - 12) < 7) & (np.abs(Y - 12) < 7)
            s = (fx + fy) % 6 < 3
            top[h & ~i & s] = M["opt_yellow2"]
            top[h & ~i & ~s] = M["hazard_k"]
            top[i] = M["floor"]
            top[i & (fx % 3 == 0)] = M["floor2"]
    elif who == "atlas":                       # a freighter's plank deck with tie-down rails
        for r in range(8):
            band = fy // 6 == r
            cut = rnd.randrange(6, 42)
            for side in (fx < cut, fx >= cut):
                top[band & side] = M[rnd.choice(("bark2", "bark", "bark", "bark2"))]
            top[band & (fx == cut)] = M["ter_soil"]
        top[fy % 6 == 0] = M["ter_soil"]
        for y in (23, 24):
            top[fy == y] = M["gunmetal"]
        top[((fy == 23) | (fy == 24)) & (fx % 12 < 3)] = M["dark"]
        top[(fy == 25) & (fx % 12 == 1)] = M["atlas_cream2"]
    elif who == "corvane":                     # navy marble in big lozenges with gold between
        d = (np.abs(X) + np.abs(Y))
        top[:] = M["dark"]
        top[d < 23] = M["corv_navy2"]
        vein = np.abs(np.sin(X * 0.21 + 1.7 * np.sin(Y * 0.13 + v * 2) + v)) < 0.05
        top[vein] = M["corv_navy"]
        top[np.abs(d - 23.5) < 0.6] = M["ochre2"]
        star = (np.abs(X) * np.abs(Y) < 4) & (d < 7)
        top[star] = M["corv_gold2" if v else "ochre2"]
    elif who == "wartech":                     # interlocked armour plate, red in the joints
        a = (fx + 8 * (fy // 16 % 2)) % 24
        joint = (fy % 16 == 0) | (a == 0)
        top[:] = M["war_gun2"]
        top[((fx + 8 * (fy // 16 % 2)) // 24 + fy // 16) % 2 == 0] = M["floor2"]
        top[joint] = M["dark"]
        top[(fy % 16 == 0) & (a > 7) & (a < 16)] = M["war_red2"]
        top[(fy % 16 == 13) & ((a == 3) | (a == 21))] = M["steel2"]
        if v:                                  # target rings let into the plate
            r = np.hypot(X, Y)
            for q in (8, 14):
                top[np.abs(r - q) < 0.7] = M["war_red2"]
            top[((np.abs(X) < 0.6) | (np.abs(Y) < 0.6)) & (r > 5) & (r < 18)] = M["war_red2"]
    elif who == "helix":                       # clean lab hexes, a cyan cell lit here and there
        pts = [(i * 16 + (8 if r % 2 else 0) - 24, r * 12 - 24) for r in range(5) for i in range(-1, 5)]
        dist = np.stack([np.maximum(np.abs(X - a) , np.abs(X - a) * 0.5 + np.abs(Y - b) * 0.87) for a, b in pts])
        s = np.sort(dist, axis=0)
        top[:] = M["deck2"]
        near = dist.argmin(axis=0)
        for i, (a, b) in enumerate(pts):
            if (int(a + 24) // 8 + int(b + 24) // 12 * 3) % 5 == 0:
                top[near == i] = M["hdeck2"]
        top[(s[1] - s[0]) < 1.1] = M["floor3"]
        if v:
            c = min(range(len(pts)), key=lambda i: abs(pts[i][0]) + abs(pts[i][1]))
            edge = (near == c) & ((s[1] - s[0]) < 3.2) & ((s[1] - s[0]) >= 1.1)
            top[edge] = M["cyan_dim"]
    elif who == "tidewright":                  # a slipway: wet iron plate, copper and teal tide lines
        top[:] = M["gunmetal2"]
        top[((fx // 24 + fy // 12) % 2 == 0)] = M["floor3"]
        wave = fy + 2.2 * np.sin(fx * math.tau / 24)
        top[np.abs((wave % 24) - 8) < 1.0] = M["teal2"]
        top[np.abs((wave % 24) - 10.5) < 0.5] = M["copper"]
        top[(fx % 24 == 0)] = M["dark"]
        if v:                                  # a round bilge grate
            r = np.hypot(X, Y)
            top[r < 11] = M["dark"]
            top[(r < 9) & (fx % 3 == 0)] = M["steel2"]
            top[np.abs(r - 10.4) < 0.8] = M["copper"]
    elif who == "halcyon":                     # herringbone parquet, a brass-edged crimson square let in
        u, w = fx + fy, fx - fy
        a = (u // 8) % 2 == 0
        n = np.where(a, w // 4, w // 4 + 7) + u // 8 * 3
        top[:] = M["bark"]
        top[n % 3 == 0] = M["bark2"]
        top[np.where(a, w % 4 == 0, False) | (u % 8 == 0)] = M["ter_soil"]
        if v:
            d = np.maximum(np.abs(X), np.abs(Y))
            top[d < 15] = M["red2"]
            top[np.abs(d - 14.5) < 0.6] = M["brass"]
            lz = np.abs(X) + np.abs(Y)
            top[np.abs(lz - 8.5) < 0.6] = M["brass"]
    else:                                      # black slats, a violet line of light sunk between
        top[:] = M["umbra_black"]
        top[fx % 8 < 1] = M["umbra_black2"]
        top[(fx % 8 == 4)] = M["floor2"]
        top[(fy % 24 == 0)] = M["umbra_black2"]
        run = 28 if v else 4
        top[(fx == run) & (fy > 5) & (fy < 42)] = M["umbra_violet"]
    return m


def _edge(who):
    body, dark, trim, glow, dim, _l = MAKERS[who]
    m = _slab(48, 16, dark)
    X, Y = K.xy(m)
    top = m.g[:, :, 1]
    top[(Y > -6) & (Y < 6)] = M[body if who not in ("helix",) else "deck"]
    top[(np.abs(np.abs(Y) - 5.5) < 0.6)] = M[trim]
    if who in ("optimus",):
        s = (np.floor(X) + np.floor(Y)) % 8 < 4
        top[(np.abs(Y) < 4) & s] = M["opt_yellow2"]
        top[(np.abs(Y) < 4) & ~s] = M["hazard_k"]
    else:
        for x in (-20, -4, 12):
            top[(X > x) & (X < x + 8) & (np.abs(Y) < 1)] = M[dim]
    return m


# =================================================================== walls


def build_wall(who):
    """Kept low and thin: a dozen or so stand in view at once."""
    body, dark, trim, glow, dim, _l = MAKERS[who]
    m = V.Model(48, 5, 13)
    m.box(-24, -1, 0, 24, 2, 11, body)
    m.box(-24, -2, 0, 24, 2, 2, dark)
    m.box(-24, -2, 9, 24, 2, 12, dark)
    m.paint_top(K.rect_mask(m, -24, -2, 24, -1), trim)
    face, lip = K.idx(m, 0, -0.5)[1], K.idx(m, 0, -1.5)[1]
    for x in (-24, -8, 8):
        m.box(x, -2, 2, x + 2, 2, 9, dark)
        if who == "helix":
            KI.face_cells(m, x + 4, x + 13, 3, 8, "solar", j=face)
            KI.face_cells(m, x + 5, x + 8, 4, 7, dim, j=face)
        elif who == "atlas":
            KI.face_cells(m, x + 2.5, x + 15.5, 5, 6, "bark2", j=face)
            KI.face_cells(m, x + 6, x + 11, 4, 7, trim, j=face)
        elif who == "corvane":
            KI.face_cells(m, x + 4, x + 14, 3, 8, "corv_navy2", j=face)
            for z in (3, 7):
                KI.face_cells(m, x + 4, x + 14, z, z + 1, trim, j=face)
        elif who == "wartech":
            for i in range(9):
                KI.face_cells(m, x + 4 + i, x + 5 + i, 3 + i // 3, 6 + i // 3, trim if i % 4 < 2 else dark, j=face)
        elif who == "tidewright":              # a brass-rimmed porthole between ribs
            KI.face_cells(m, x + 6, x + 12, 3, 8, trim, j=face)
            KI.face_cells(m, x + 5, x + 13, 4, 7, trim, j=face)
            KI.face_cells(m, x + 7, x + 11, 4, 7, dim, j=face)
        elif who == "halcyon":                 # panelling framed in brass
            KI.face_cells(m, x + 4, x + 14, 3, 8, trim, j=face)
            KI.face_cells(m, x + 5, x + 13, 4, 7, body, j=face)
        elif who == "umbra":
            KI.face_cells(m, x + 8, x + 9, 3, 8, glow, j=face)
        else:
            for i in range(4):
                KI.face_cells(m, x + 4 + i * 3, x + 5 + i * 3, 3, 8, dark, j=face)
        KI.face_cells(m, x + 6, x + 12, 10, 11, dim, j=lip)
    return KR.finish(m, seed=5, dapple=0.08, light=0.3)


def build_sign(who):
    """The emblem on its own raised block, the name in raised letters beside
    it, lamps along the top washing down the face."""
    body, dark, trim, glow, dim, let = MAKERS[who]
    name = who.upper()
    w = text_w(name)
    more = (max(0, w - 82) + 1) // 2                    # a long name widens the sign both ways
    B = 62 + more
    L, N = -more, 16                                    # the emblem moves out, the name grows round its middle
    m = V.Model(2 * B, 12, 50)
    m.box(-B, -2, 0, B, 5, 32, body)
    m.box(-B, -4, 0, B, 5, 4, dark)
    m.box(-B, -3, 30, B, 5, 34, dark)
    m.paint_top(K.rect_mask(m, -B, -3, B, -2), trim)
    KI.face_cells(m, -B + 2, B - 2, 1, 2, dim, j=K.idx(m, 0, -3.5)[1])
    face = K.idx(m, 0, -1.5)[1]
    m.g[34:2 * B - 2, face, 7:27] = M[dark]                                         # the name's panel
    for x in (-B, B - 2):
        m.box(x, -4, 0, x + 2, 5, 36, dark)
        vox(m, x + 0.5, -4, 33, glow)
    text(m, name, N - w // 2, 25, face - 1, let)
    text(m, name, N - w // 2, 25, face, let)
    KI.face_cells(m, N - w // 2, N + w // 2, 8, 9, dim, j=face - 1)
    # emblem block
    m.box(L - 60, -3, 0, L - 24, 6, 44, dark)
    m.box(L - 58, -4, 4, L - 26, 5, 42, body)
    for z in (4, 41):
        m.box(L - 59, -5, z, L - 25, 0, z + 1, trim)
    for x in (L - 59, L - 26):
        m.box(x, -5, 4, x + 1, 0, 42, trim)
    emblem(m, who, L - 42, 9, K.idx(m, 0, -4.5)[1], let)
    emblem(m, who, L - 42, 9, K.idx(m, 0, -3.5)[1], let)
    m.box(L - 54, -3, 44, L - 30, 3, 46, "gunmetal2")
    # hooded lamps over the name
    for x in range(-16 - more, 58 + more, 18):
        m.box(x, -5, 34, x + 6, 2, 37, "gunmetal2")
        m.box(x + 1, -5, 34, x + 5, -3, 35, glow if who != "umbra" else "umbra_seam")
    return KR.finish(m, seed=8, dapple=0.06, light=0.3)


def build_crest(who):
    body, dark, trim, glow, dim, let = MAKERS[who]
    m = V.Model(34, 5, 38)
    m.box(-17, -1, 0, 17, 2, 34, dark)
    m.box(-16, -2, 1, 16, 1, 33, body)
    for z in (0, 33):
        m.box(-17, -2, z, 17, 2, z + 1, trim)
    for x in (-17, 16):
        m.box(x, -2, 0, x + 1, 2, 34, trim)
        m.box(x, 0, 34, x + 1, 1, 38, "steel2")
    emblem(m, who, 0, 3, 0, let)
    return m


# ============================================================== showpieces


def _base(m, who, h=4):
    body, dark, trim, glow, dim, _l = MAKERS[who]
    KI.round_box(m, -24, -16, 0, 24, 16, h, dark, r=0)
    m.paint_top(K.ring_of_rect(m, -24, -16, 24, 16), trim)
    KI.face_cells(m, -20, 20, 1, 2, dim, j=0)


def build_show(who):
    m = V.Model(48, 32, 42)
    rnd = random.Random(D.name_seed(who) + 3)
    _base(m, who)
    if who == "optimus":                       # a drill head biting into an ore boulder
        for _ in range(26):
            m.ellipsoid((13 + rnd.uniform(-6, 6), rnd.uniform(-7, 7), 4 + rnd.uniform(0, 9)), (5, 5, 5), rnd.choice(("rock1", "rock2", "rock3")))
        for _ in range(9):
            m.ellipsoid((11 + rnd.uniform(-7, 7), rnd.uniform(-9, 2), rnd.uniform(8, 16)), (1.6, 1.6, 1.6), "gold")
        m.box(-21, -7, 4, -8, 7, 9, "opt_iron")
        m.box(-18, -4, 9, -11, 4, 14, "opt_iron2")
        m.cylinder((-20, 0, 18), 7, 13, "x", "opt_yellow")
        m.cylinder((-16, 0, 18), 7.6, 3, "x", "opt_iron2")
        for i in range(15):                    # the cone, with a spiral of teeth
            r = 7.5 * (1 - i / 16)
            m.cylinder((-7 + i, 0, 18), r, 1, "x", "steel2" if i % 2 else "steel")
            for q in range(3):
                a = i * 0.7 + q * math.tau / 3
                vox(m, -6.5 + i, r * math.cos(a), 18 + r * math.sin(a), "bare_metal")
    elif who == "atlas":                       # strapped containers, and one open with its goods
        for (x, y, z, c) in ((-22, 1, 4, "atlas_green"), (0, 1, 4, "atlas_cream2"), (-12, 1, 18, "atlas_green2")):
            m.box(x, y, z, x + 21, y + 13, z + 13, c)
            for i in range(x + 1, x + 21, 3):
                m.box(i, y - 0.5, z + 2, i + 1, y + 1, z + 11, "dark" if c != "atlas_cream2" else "atlas_green2")
            for i in (x + 5, x + 15):
                m.box(i, y - 1, z, i + 1, y + 13, z + 13.9, "ochre")
        m.box(-20, -13, 4, -8, -3, 12, "wood_warm")
        m.box(-19, -12, 9, -9, -4, 12, "dark")
        for x in (-17, -13):
            for y in (-10, -6):
                m.ellipsoid((x + 0.5, y, 11), (2, 2, 2), rnd.choice(("orange", "fabric_sage", "war_red")))
        m.box(4, -12, 4, 16, -4, 10, "wood_warm2")
        m.box(5, -11, 10, 13, -5, 15, "wood_warm")
        for x in (4, 15):
            m.box(x, -12.5, 4, x + 1, -4, 10, "steel2")
    elif who == "corvane":                     # a gilded orrery over a velvet plinth
        KI.disc_slab(m, 0, 0, 13, 4, 7, "corv_navy")
        KI.disc_slab(m, 0, 0, 13, 6, 7, "corv_gold", r0=12)
        KI.disc_slab(m, 0, 0, 5, 7, 10, "corv_gold2")
        m.cylinder((0, 0, 10), 1.2, 9, "z", "corv_gold")
        m.ellipsoid((0, 0, 23), (6, 6, 6), "solar")
        m.ellipsoid((-1, -1.6, 24), (5, 5, 5), "blue2")
        for a in np.linspace(0, math.tau, 220):
            vox(m, 15 * math.cos(a), 9 * math.sin(a), 23 + 7 * math.cos(a), "corv_gold")
            vox(m, 11 * math.cos(a), 11 * math.sin(a), 23 - 5 * math.cos(a), "corv_gold2")
            vox(m, 0.5, 10 * math.cos(a), 23 + 12 * math.sin(a), "corv_gold")
        m.ellipsoid((15, 0, 30), (2, 2, 2), "ivory")
        m.ellipsoid((-10, 2, 28), (1.6, 1.6, 1.6), "teal")
        for x in (-20, 20):
            for y in (-12, 12):
                m.cylinder((x, y, 4), 1, 8, "z", "corv_gold")
                m.ellipsoid((x, y, 13), (1.6, 1.6, 1.6), "corv_gold")
        for x in range(-20, 21):
            z = 10 - 2.5 * (1 - (x / 20) ** 2)
            vox(m, x, -12, z, "war_red2")
    elif who == "wartech":                     # a twin-barrel ship turret and a rack of missiles
        KI.disc_slab(m, -10, 2, 11, 4, 8, "war_gun2")
        KI.disc_slab(m, -10, 2, 9, 8, 10, "war_red2")
        m.box(-18, -5, 10, -3, 10, 21, "war_gun")
        m.box(-16, -6, 12, -5, -4, 19, "war_gun2")
        m.box(-16, -3, 21, -5, 8, 23, "war_red")
        for y in (-1, 5):
            m.cylinder((-3, y, 16), 2.2, 9, "x", "war_gun2")
            m.cylinder((6, y, 16), 1.4, 14, "x", "steel2")
            m.cylinder((18, y, 16), 2, 3, "x", "dark")
        vox(m, -10.5, -6, 16, "lamp_red")
        m.box(4, -14, 4, 23, -6, 7, "war_gun2")
        for i in range(4):
            x = 6 + i * 4.6
            m.cylinder((x, -10, 7), 1.6, 12, "z", "helix_white2")
            m.cylinder((x, -10, 19), 1.1, 3, "z", "war_red")
            for d in (-2, 2):
                m.box(x + d - 0.5, -10.5, 7, x + d + 0.5, -9.5, 10, "war_red2")
    elif who == "helix":                       # a double strand turning in a glass-ribbed column
        KI.disc_slab(m, 0, 0, 13, 4, 7, "helix_white2")
        KI.disc_slab(m, 0, 0, 10, 6, 7, "cyan_dim", r0=8.5)
        KI.disc_slab(m, 0, 0, 13, 37, 40, "steel", r0=10)            # an open collar: the camera looks down through it
        KI.disc_slab(m, 0, 0, 13, 38, 39, "helix_cyan", r0=12)
        for a in range(6):
            x, y = 12 * math.cos(a * math.pi / 3 + 0.5), 12 * math.sin(a * math.pi / 3 + 0.5)
            if y > 0:
                m.box(x - 0.5, y - 0.5, 7, x + 0.5, y + 0.5, 37, "steel")
        for z in range(8, 37):
            a = z * 0.27
            for s, c in ((0, "helix_cyan"), (math.pi, "helix_white")):
                m.ellipsoid((7 * math.cos(a + s), 7 * math.sin(a + s), z + 0.5), (1.6, 1.6, 1.2), c)
            if z % 4 == 0:
                line3(m, (6 * math.cos(a), 6 * math.sin(a), z), (-6 * math.cos(a), -6 * math.sin(a), z), "steel")
        for x in (-20, 17):
            m.box(x, -10, 4, x + 4, 2, 13, "helix_white2")
            KI.face_paint(m, x, x + 4, 7, 11, "cyan_dim")
    elif who == "tidewright":                  # a great copper-banded anchor, its chain down to a winch
        m.box(-22, -12, 4, -6, 2, 6, "wood_warm")
        m.cylinder((-20, -5, 12), 5, 12, "x", "copper")
        m.cylinder((-19, -5, 12), 6, 1.5, "x", "gunmetal2")
        m.cylinder((-10, -5, 12), 6, 1.5, "x", "gunmetal2")
        m.box(-21, -8, 4, -20, -2, 13, "gunmetal2")
        m.box(-8, -8, 4, -7, -2, 13, "gunmetal2")
        m.box(8.5, 1, 9, 12.5, 5, 35, "teal2")
        for z in (12, 20, 28):
            m.box(8, 0.5, z, 13, 5.5, z + 2, "copper")
        m.box(1, 2, 30, 20, 4, 32.5, "gunmetal2")
        for x in (0, 19):
            m.ellipsoid((x + 1, 3, 31), (2, 2, 2), "copper")
        for a in np.linspace(math.pi, math.tau, 60):      # the arms, and a fluke at each end
            m.ellipsoid((10.5 + 11 * math.cos(a), 3, 17 + 11 * math.sin(a)), (1.8, 1.8, 1.8), "teal2")
        for s in (-1, 1):
            for k in range(6):
                m.box(10.5 + s * 11 - 3 + k * 0.5, 1.5, 16 + k, 10.5 + s * 11 + 3 - k * 0.5, 4.5, 17 + k, "copper")
        for a in np.linspace(0, math.tau, 60):
            m.ellipsoid((10.5 + 3 * math.cos(a), 3, 38 - 1 + 3 * math.sin(a)), (0.9, 0.9, 0.9), "steel2")
        for k in range(26):                     # chain, sagging from the ring to the drum
            u = k / 25
            x, y = 9 - 24 * u, 2 - 7 * u
            z = 36 * (1 - u) + 17 * u - 14 * math.sin(math.pi * u)
            m.box(x - 1, y - (1 if k % 2 else 0.5), z - 0.5, x + 1, y + (1 if k % 2 else 0.5), z + 0.9, "steel2" if k % 2 else "steel")
        m.cylinder((-14, 9, 4), 4, 10, "z", "wood_warm2")
        for z in (5, 11):
            m.cylinder((-14, 9, z), 4.4, 1, "z", "copper")
    elif who == "halcyon":                     # a brass telescope on its tripod, trunks packed for the voyage
        for a in (0.3, 2.4, 4.5):
            line3(m, (4, 0, 21), (4 + 10 * math.cos(a), 9 * math.sin(a), 4), "bark")
            line3(m, (4.8, 0, 21), (4.8 + 10 * math.cos(a), 9 * math.sin(a), 4), "bark2")
        m.cylinder((4.5, 0, 19), 2, 5, "z", "brass")
        for k in range(60):
            u = k / 59
            r = 2.0 if u < 0.3 else 2.8 if u < 0.65 else 3.6
            c = "brass" if (u < 0.3 or abs(u - 0.3) < 0.03 or abs(u - 0.65) < 0.03 or u > 0.96) else "red2"
            m.ellipsoid((-9 + 28 * u, 0, 21 + 15 * u), (r, r, r), c)
        m.ellipsoid((20, 0, 36.5), (2.4, 2.4, 2.4), "glass")
        m.box(-22, -2, 4, -8, 10, 14, "red2")
        m.box(-22, -2, 14, -8, 10, 15, "bark2")
        m.box(-20, 0, 15, -10, 8, 21, "ivory")
        for x in (-19, -12):
            m.box(x, -2.6, 4, x + 1.5, 10, 15.5, "brass")
        m.box(-15.5, -2.8, 11, -14, -2, 13, "brass")
        m.box(-17, -0.8, 17, -13, 0, 18, "brass")
        m.ellipsoid((-15, -10, 8), (4, 4, 4), "blue2")                 # a globe
        for a in np.linspace(0, math.tau, 70):
            vox(m, -15 + 4.8 * math.cos(a), -10, 8 + 4.8 * math.sin(a), "brass")
    else:                                      # a black monolith split by an eye of light
        for z in range(4, 40):
            w = 11 - 0.16 * z
            m.box(-w, -4, z, w, 5, z + 1, "umbra_black" if z % 7 else "umbra_black2")
        for x in range(-9, 10):
            h = 4.5 * math.sqrt(max(0, 1 - (x / 9.5) ** 2))
            for z in range(int(22 - h), int(22 + h) + 1):
                KI.face_cells(m, x, x + 0.9, z, z + 1, "umbra_violet", j=K.idx(m, 0, -3.5)[1])
        for x in range(-2, 3):
            for z in range(20, 25):
                if abs(x) + abs(z - 22) < 4:
                    KI.face_cells(m, x, x + 0.9, z, z + 1, "umbra_seam", j=K.idx(m, 0, -3.5)[1])
        for x, h in ((-19, 14), (-15, 21), (14, 21), (18, 14)):
            m.box(x, -3, 4, x + 3, 4, 4 + h, "umbra_black")
            m.box(x + 1, -4, 6, x + 2, -3, 2 + h, "umbra_seam")
    return KR.finish(m, seed=D.name_seed(who) % 89, dapple=0.06, light=0.3)


# ================================================================== stands


def build_step():
    m = V.Model(18, 14, 5)
    m.box(-9, -7, 0, 9, 7, 4, "gunmetal")
    m.box(-9, -7, 0, 9, -6, 2, "dark")
    m.paint_top(K.rect_mask(m, -9, -6, 9, 7), "floor3")
    X, Y = K.xy(m)
    m.paint_top((np.floor(X) % 3 == 0) & (Y > -5) & (Y < 1), "gunmetal2")
    m.paint_top(K.rect_mask(m, -9, -7, 9, -6), "orange2")
    KI.face_cells(m, -5, 5, 2, 3, "window_dim", j=0)
    return m


def build_rim():
    m = V.Model(18, 14, 9)
    m.box(-9, -7, 0, 9, 7, 7, "gunmetal2")
    KI.face_cells(m, -9, 9, 3, 6, "orange", j=0)
    for x in (-9, 0):
        KI.face_cells(m, x, x + 1, 0, 7, "dark", j=0)
    m.paint_top(K.rect_mask(m, -9, -7, 9, 7), "gunmetal")
    m.box(-9, -7, 7, 9, -5, 8, "orange2")
    m.paint_top(K.rect_mask(m, -1, -7, 1, -4), "dark")
    m.paint_top(K.rect_mask(m, -5, -7, -3, -5) | K.rect_mask(m, 4, -7, 6, -5), "lamp_amber")
    m.paint_top(K.rect_mask(m, -9, 0, 9, 1), "gunmetal2")
    m.paint_top(K.rect_mask(m, 0, 1, 1, 5), "orange2")
    return m


def build_plate(v):
    m = V.Model(16, 16, 9)
    m.box(-8, -8, 0, 8, 8, 6, "gunmetal2")
    X, Y = K.xy(m)
    top = m.g[:, :, 5]
    top[:] = M["floor"]
    top[(X < -7) | (Y < -7)] = M["floor2"]
    if v:
        top[(np.abs(X) < 5) & (np.abs(Y) < 5) & (np.floor(Y) % 2 == 0)] = M["floor3"]
    else:
        for x in (-5.5, 6.5):
            for y in (-5.5, 6.5):
                vox(m, x, y, 5, "steel2")
    return m


def build_post():
    m = V.Model(7, 7, 16)
    KI.round_box(m, -3, -3, 0, 3, 3, 2, "gunmetal2")
    m.box(-2, -2, 2, 2, 2, 9, "gunmetal")
    m.box(-2, -3, 3, 2, -2, 5, "orange")
    m.box(-2, -2, 9, 2, 2, 13, "lamp_amber")
    KI.round_box(m, -3, -3, 13, 3, 3, 14, "gunmetal2", r=0)
    m.paint_top(K.rect_mask(m, -1, -1, 1, 1), "orange")
    return m


def build_mast():
    m = V.Model(20, 12, 56)
    KI.round_box(m, -5, -4, 0, 5, 5, 4, "gunmetal2")
    m.paint_top(K.ring_of_rect(m, -4, -3, 4, 4), "orange")
    for x in (-2, 1):
        m.box(x, 0, 4, x + 1, 1, 46, "steel2")
        m.box(x, 2, 4, x + 1, 3, 46, "gunmetal")
    for z in range(6, 44, 5):
        line3(m, (-1.5, 0.5, z), (1.5, 0.5, z + 4), "steel2")
    m.box(-9, -1, 44, 9, 3, 47, "gunmetal2")
    for x in (-9, -3, 3):
        m.box(x, -5, 45, x + 6, 1, 52, "gunmetal")
        m.box(x + 1, -6, 46, x + 5, -4, 51, "lamp_amber")
        m.box(x, -5, 52, x + 6, 2, 53, "orange2")
    return m


def build_term():
    """A lectern: a slanted screen the visitor reads from the south."""
    m = V.Model(20, 14, 22)
    KI.round_box(m, -7, -4, 0, 7, 5, 2, "gunmetal2")
    m.box(-3, -1, 2, 3, 3, 12, "gunmetal")
    m.box(-1, -2, 3, 1, -1, 11, "orange")
    for y in range(-6, 5):
        z = 12 + (y + 6) * 0.7
        m.box(-9, y, z - 1.5, 9, y + 1, z + 1, "gunmetal2")
        m.box(-8, y, z, 8, y + 1, z + 1, "corv_navy2" if -5 <= y < 4 else "orange")
    X, Y = K.xy(m)
    m.paint_top((X > -7) & (X < 0) & (Y > -1) & (Y < 2), "cyan_dim")
    for y in (-4, -2, 0, 2):
        m.paint_top((X > 2) & (X < 7 - (y % 4)) & (Y > y) & (Y < y + 1), "helix_white2")
    m.paint_top((X > -7) & (X < -1) & (Y > -4) & (Y < -3), "window_dim")
    return m


def build_pad():
    m = V.Model(40, 32, 10)
    for a, b, z0, z1, c in ((19, 15, 0, 3, "gunmetal2"), (16, 12.5, 3, 6, "gunmetal"), (10, 8, 6, 8, "gunmetal2")):
        m.g[KI.ellipse_mask(m, a, b), z0:z1] = M[c]
    ring = KI.ellipse_mask(m, 19, 15) & ~KI.ellipse_mask(m, 18, 14)
    m.paint_top(ring, "orange")
    m.paint_top(KI.ellipse_mask(m, 14.6, 11.4) & ~KI.ellipse_mask(m, 13, 10), "cyan_dim")
    m.paint_top(KI.ellipse_mask(m, 7, 5.4), "cyan_dim")
    m.paint_top(KI.ellipse_mask(m, 4, 3), "cyan")
    for a in range(8):
        x, y = 17 * math.cos(a * math.pi / 4 + 0.4), 13.4 * math.sin(a * math.pi / 4 + 0.4)
        vox(m, x, y, 3, "steel")
    return m


# ==================================================================== nave


def build_nave(v):
    m = _slab(16, 16, "floor2")
    X, Y = K.xy(m)
    top = m.g[:, :, 1]
    top[:] = M["floor"]
    top[np.abs(np.sin(X * 0.31 + 1.3 * np.sin(Y * 0.23 + v * 2.1) + v * 1.3)) < 0.05] = M["floor3"]
    top[(X < -7) | (Y < -7)] = M["floor2"]
    return m


def build_runner(v):
    m = _slab(16, 16, "floor2")
    X, Y = K.xy(m)
    top = m.g[:, :, 1]
    d = np.abs(X) + np.abs(Y)
    top[:] = M["bark2"]
    top[d < 8] = M["bark"]
    top[np.abs(d - 7.5) < 0.6] = M["ochre2"]
    if v:
        top[d < 3] = M["ochre2"]
    top[Y < -7] = M["bark2"]
    return m


def build_kerb():
    m = _slab(16, 16, "floor2")
    X, Y = K.xy(m)
    top = m.g[:, :, 1]
    top[:] = M["floor"]
    top[X < -3] = M["gunmetal2"]
    top[(np.abs(X + 5.5) < 1) & (np.abs(Y) < 6)] = M["window_dim"]
    top[np.abs(X + 2.5) < 0.6] = M["brass"]
    top[(Y < -7) & (X > -2)] = M["floor2"]
    return m


def build_medal():
    """An eight-pointed star with an orbit round it and a ship crossing it."""
    m = V.Model(160, 112, 4)
    X, Y = K.xy(m)
    yy = Y / 0.7
    r = np.hypot(X, yy)
    a = np.arctan2(yy, X)
    disc = r < 79
    m.g[disc, 0:2] = M["floor2"]
    top = m.g[:, :, 1]
    top[disc] = M["corv_navy2"]
    for q, w, c in ((78, 1.8, "brass"), (58, 1.0, "brass"), (55, 0.6, "gold2"), (30, 0.8, "brass")):
        top[np.abs(r - q) < w] = M[c]
    top[(r > 60) & (r < 75) & (np.floor((a + math.pi) * 48 / math.tau) % 4 == 0)] = M["bark"]
    for k in range(8):
        L = 53 if k % 2 == 0 else 34
        t = k * math.pi / 4
        along = X * math.cos(t) + yy * math.sin(t)
        side = -X * math.sin(t) + yy * math.cos(t)
        w = 8.5 * (1 - along / L)
        pt = (along > 0) & (along < L) & (np.abs(side) < w)
        top[pt & (side >= 0)] = M["gold2" if k % 2 == 0 else "copper"]
        top[pt & (side < 0)] = M["ochre2" if k % 2 == 0 else "rust2"]
    top[r < 7] = M["ivory2"]
    top[r < 4] = M["brass"]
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
    MODELS["vx_sl_sign_" + _w] = lambda w=_w: build_sign(w)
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
