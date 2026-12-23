"""Galaxy at Large: the outposts' ARMOUR HALL and FOOD HALL
(planets/flagship_halls.gd), the second pair of flagship stores. The armour
hall has a suit twice your height whose plates open and close round its
frame, a helmet gallery, a fitting bay that reads you with a ring of light
and a plate shop where a press and a ram test what is made. The food hall is
built round an open fire ringed by a moving belt of dishes, with a bar, a
noodle kitchen and a cafe in its garden along the back.

Run from the repo root:
    python3 art/voxel/pipeline/flagship_halls.py [names...] [--fast]

Grid, floors and livery as in flagship.py ("orange" and "orange2" take the
store's tint).

| Model | What |
|---|---|
| vx_fs_floor_suits, _food | the two floors (32 x 19 and 34 x 19 tiles) |
| vx_fs_wall_plates | back wall bay hung with breastplates and gauntlets |
| vx_fs_window_suits | front show window with helmets and plates |
| vx_fs_titan, _helm, _chest_l, _chest_r, _pad, _greave | the giant suit: frame and the plates that part from it |
| vx_fs_scan, _ring | fitting bay, and the ring of light that runs up it |
| vx_fs_mirror | three-sided mirror |
| vx_fs_press, _head | plate press and its moving head |
| vx_fs_ram, _head | proving rig: a breastplate on a post, and the ram that hits it |
| vx_fs_platerack, _fitbench | sheet stock, the armourer's bench |
| vx_fs_wall_food, _v2 | back wall bays of the food hall |
| vx_fs_casks, _still, _larder, _oven | barrels, copper still, larder rack, bread oven |
| vx_fs_belt_n, _s | the dish belt round the fire, far and near half |
| vx_fs_hearth, _hood, _spit | the fire, its copper hood, a spit (turned in 3D) |
| vx_fs_stool, _dish, _table, _tbench | seats, a plate for the belt, the shared table |
| vx_fs_planter, _herbs, _produce | front planter rail, herb bed, crates of produce |
| vx_fs_lantern, _string, _side_wood | lantern post, a string of bulbs, timber side wall |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import flagship as FS  # noqa: E402
import kit_rough as KR  # noqa: E402

T = FS.T
CH = FS.CH
TAU = math.tau


# =================================================================== floors


def build_floor_suits():
    """32 x 19: helmet gallery and fitting bay (0-7), hall (7-25), plate shop (25-32)."""
    f = FS.Floor(32, 19)
    every = f.rect(0, 0, 32, 19)
    f.slabs(every, 32, 32, ("floor3", "floor", "floor3"), "dark", 5)
    # hall: long pale planks, a dark border with a livery line
    hall = f.rect(7, 5, 25, 19)
    f.slabs(hall, 40, 8, ("wood_warm2", "wood_warm", "wood_warm2", "bark"), "bark2", 6, brick=True)
    f.frame(7, 5, 25, 19, 10, "gunmetal2")
    f.frame(7.3, 5.3, 24.7, 18.7, 2, "brass")
    # the way in: a dark runner, brass edged, up to the giant suit
    f.paint(f.rect(14.3, 12, 17.7, 19), "brass")
    run = f.rect(14.45, 12, 17.55, 19)
    f.paint(run, "orange2")
    f.paint(run & ((f.py + np.abs(f.px - 16 * T)) % 24 < 3), "orange")
    # rings under the suit, and a spoke of light to each stand
    o = f.oval(16, 10.8, 6.2, 4.3)
    f.paint(o < 1, "gunmetal2")
    f.paint((o < 0.975) & (o > 0.945), "brass")
    a = np.arctan2((f.Y - 10.8) / 4.3, (f.X - 16) / 6.2)
    f.paint((o < 0.92) & (o > 0.62) & (np.floor(a / (math.pi / 20)) % 2 == 0), "war_gun")
    f.paint((o < 0.62) & (o > 0.59), "orange")
    for cx, cy in ((9.4, 7.4), (22.6, 7.4), (8.8, 10.6), (23.2, 10.6), (9.4, 13.8), (22.6, 13.8), (12.2, 16.2), (19.8, 16.2)):
        s = np.hypot(f.X - cx, (f.Y - cy) * 1.25)
        f.paint(s < 1.15, "gunmetal2")
        f.paint((s < 1.08) & (s > 0.98), "orange")
        f.paint((s < 0.9) & (np.floor(np.arctan2(f.Y - cy, f.X - cx) / (math.pi / 8)) % 2 == 0), "war_gun")
    # stage
    st = f.rect(7, 0, 25, 5)
    f.slabs(st, 24, 16, ("war_gun", "war_gun2", "war_gun"), "umbra_black", 9)
    f.paint(st & (f.py % 16 == 8) & (f.px % 24 > 8) & (f.px % 24 < 16), "orange2")
    f.raise_stage(7, 0, 25, 5)
    # helmet gallery: dark carpet, a lit path past the busts
    g = f.rect(0.4, 0.5, 6.8, 9.2)
    f.paint(g, "corv_navy2")
    f.paint(g & ((f.px + f.py) % 8 == 0), "corv_navy")
    f.frame(0.4, 0.5, 6.8, 9.2, 3, "brass")
    # fitting bay: white tile, rings round the platform
    w = f.rect(0.4, 9.6, 6.8, 18.6)
    f.slabs(w, 16, 16, ("hdeck2", "hdeck3", "hdeck2"), "hdeck", 7)
    q = f.oval(3.6, 13.4, 2.7, 2.1)
    f.paint((q < 1) & (q > 0.95), "orange")
    f.paint((q < 0.9) & (q > 0.86) & (np.floor(np.arctan2(f.Y - 13.4, f.X - 3.6) / (math.pi / 12)) % 2 == 0), "window_dim")
    # plate shop: steel plate, scorched, a yellow line round what moves
    p = f.rect(25.2, 0, 32, 19)
    r = f.rnd.random_sample(f.X.shape)
    f.slabs(p, 24, 24, ("floor3", "floor2", "floor"), "dark", 8)
    f.paint(p & ((f.px % 24 < 2) | (f.px % 24 > 21)) & (f.py % 24 == 3), "bare_metal")
    f.paint(p & (np.hypot(f.X - 29.8, (f.Y - 3.8) * 1.3) + 0.8 * r < 2.6), "soot")
    f.paint(p & (np.hypot(f.X - 27.4, (f.Y - 9.4) * 1.4) + 0.8 * r < 1.9), "ter_scorch")
    hz = f.rect(25.5, 6.9, 31.6, 10.7) & ~f.rect(25.75, 7.15, 31.35, 10.45)
    f.paint(hz, "hazard_k")
    f.paint(hz & ((f.px + f.py) % 14 < 7), "hazard")
    f.trench(25.6, 5.4, 31.5, 6.2, "soot", "ember")
    f.trench(0.6, 17.4, 6.6, 18.1)
    f.trench(7.7, 17.5, 11.4, 18.2)
    f.trench(20.6, 17.5, 24.3, 18.2)
    return f.done([(7, 25, 5)])


def build_floor_food():
    """34 x 19: kitchens along the back, the fire in the middle, bar (0-10), garden (24-34)."""
    f = FS.Floor(34, 19)
    every = f.rect(0, 0, 34, 19)
    r = f.rnd.random_sample(f.X.shape)
    f.slabs(every, 48, 9, ("wood_warm2", "wood_warm", "bark", "wood_warm2", "wood_warm"), "bark2", 5, brick=True)
    f.paint(every & (r > 0.985), "bark")
    # kitchens: small pale and dark tiles
    k = f.rect(0, 0, 34, 3.6)
    f.paint(k, "ivory2")
    f.paint(k & ((f.px // 8 + f.py // 8) % 2 == 0), "gunmetal2")
    f.paint(k & ((f.px % 8 == 0) | (f.py % 8 == 0)), "floor3")
    f.paint(f.rect(0, 3.6, 34, 3.8), "copper")
    # terracotta round the fire, laid in rings
    o = f.oval(17, 9.6, 7.0, 4.7)
    a = np.arctan2((f.Y - 9.6) / 4.7, (f.X - 17) / 7.0)
    ring = np.floor(o * 11).astype(int)
    seg = np.floor((a / TAU + (ring % 2) * 0.012) * 44).astype(int)
    tone = f.tones((ring, seg), 3)
    on = o < 1
    for i, mt in enumerate(("rusty", "rust2", "ter_dirt2", "rusty")):
        f.paint(on & (tone >= i / 4.0) & (tone < (i + 1) / 4.0), mt)
    f.paint(on & (((o * 11) % 1 < 0.1) | (((a / TAU + (ring % 2) * 0.012) * 44) % 1 < 0.07)), "soot")
    f.paint((o < 1.0) & (o > 0.975), "copper")
    # bar: a rug
    f.paint(f.rect(1.6, 8.6, 7.8, 16.4), "orange2")
    f.frame(1.6, 8.6, 7.8, 16.4, 3, "brass")
    f.frame(2.0, 9.0, 7.4, 16.0, 2, "orange")
    d = (np.abs((f.px % 28) - 14) + np.abs((f.py % 28) - 14))
    inn = f.rect(2.3, 9.3, 7.1, 15.7)
    f.paint(inn & (d < 9), "orange")
    f.paint(inn & (d < 4), "brass")
    # garden: a stone path through moss
    g = f.rect(25.2, 4.6, 33.6, 18.4)
    f.paint(g, "ter_moss")
    f.paint(g & (r < 0.35), "leaf3")
    f.paint(g & (r > 0.985), "ter_flower")
    path = g & (np.abs(f.X - 29.2 - 0.9 * np.sin(f.Y * 0.8)) < 2.2)
    t2 = f.tones((f.px // 15 + f.py // 11, f.py // 11), 8)
    f.paint(path & (t2 < 0.5) & (f.py % 11 > 0) & ((f.px + (f.py // 11 % 2) * 7) % 15 > 0), "ter_conc")
    f.paint(path & (t2 >= 0.5) & (f.py % 11 > 0) & ((f.px + (f.py // 11 % 2) * 7) % 15 > 0), "ter_conc2")
    f.frame(25.2, 4.6, 33.6, 18.4, 3, "wood_warm2")
    # a slatted mat at every way in
    for x0, y0, x1, y1 in ((14.2, 17.2, 19.8, 19), (0, 8.7, 1.4, 11.1), (32.8, 8.7, 34, 11.1)):
        f.paint(f.rect(x0, y0, x1, y1), "ochre2")
        f.paint(f.rect(x0, y0, x1, y1) & (f.py % 6 < 2), "bark2")
        f.frame(x0, y0, x1, y1, 2, "copper")
    f.trench(10.4, 17.7, 13.8, 18.3)
    f.trench(20.2, 17.7, 23.6, 18.3)
    return f.done()


# ================================================================= armour hall


def _breastplate(m, cx, y, z, body, trim, glow="window_dim", k=1.0):
    """A breastplate hung facing south, its foot at z."""
    w = 6.5 * k
    m.block(cx - w, y, z + 5 * k, cx + w, y + 3 * k, z + 13 * k, body, 1.5)
    m.block(cx - w * 0.72, y, z, cx + w * 0.72, y + 2.5 * k, z + 5 * k, body, 1.2)
    m.box(cx - w * 0.8, y - 0.5, z + 7 * k, cx - 0.7, y + 0.5, z + 11.5 * k, trim)
    m.box(cx + 0.7, y - 0.5, z + 7 * k, cx + w * 0.8, y + 0.5, z + 11.5 * k, trim)
    m.box(cx - 0.7, y - 0.8, z + 6 * k, cx + 0.7, y, z + 8 * k, glow)
    for i in range(3):
        m.box(cx - w * 0.6, y - 0.4, z + (1 + 1.3 * i) * k, cx + w * 0.6, y + 0.2, z + (1.6 + 1.3 * i) * k, "dark")
    m.box(cx - 2.2 * k, y, z + 12 * k, cx + 2.2 * k, y + 3 * k, z + 13.2 * k, 0)


def _helm(m, cx, cy, z, body, visor, k=1.0):
    X, Y, Z = m._grid()
    d = np.hypot(np.hypot((X - cx) / (4.6 * k), (Y - cy) / (4.8 * k)), (Z - z - 5 * k) / (5.4 * k))
    m.fill((d < 1) & (Z > z), body)
    m.fill((d < 1.04) & (Y < cy - 1.5 * k) & (Z > z + 4 * k) & (Z < z + 6.6 * k), visor)
    m.fill((d < 1.05) & (np.abs(X - cx) < 0.6 * k) & (Z > z + 7 * k), "brass")
    m.box(cx - 2.4 * k, cy - 5.2 * k, z, cx + 2.4 * k, cy - 3 * k, z + 2.6 * k, "gunmetal2")


SHELLS = (("war_gun", "orange"), ("ivory2", "copper"), ("olive2", "olive"), ("corv_navy", "corv_gold2"), ("opt_iron", "hazard"), ("rusty", "bare_metal"))


def build_wall_plates():
    m = FS._bay(50, "war_gun2", "gunmetal2")
    m.box(-28, 0, 7, 28, 2, 43, "wood_warm2")
    for z in range(9, 43, 3):
        m.box(-28, 0, z, 28, 1, z + 1, "bark2")
    m.box(-28, -1, 6, 28, 1, 7, "brass")
    m.box(-28, -1, 42, 28, 1, 43, "window_dim")
    for i, cx in enumerate((-20, 0, 20)):                  # breastplates over a row of gauntlets
        b, t = SHELLS[(i * 2) % 6]
        m.box(cx - 7, -2, 28, cx + 7, 1, 37, b)
        m.box(cx - 5, -2, 22, cx + 5, 1, 28, b)
        m.box(cx - 5, -3, 30, cx - 1, -1, 35, t)
        m.box(cx + 1, -3, 30, cx + 5, -1, 35, t)
        m.box(cx - 1, -3, 28, cx + 1, -1, 30, "cyan")
        m.box(cx - 2, -2, 36, cx + 2, 1, 38, "dark")
        for z in (23, 25):
            m.box(cx - 4, -3, z, cx + 4, -2, z + 1, "dark")
        for s in (-1, 1):                                  # a pair of gauntlets on pegs
            x = cx + s * 5
            b2, t2 = SHELLS[(i * 2 + 1) % 6]
            m.box(x - 2, -3, 10, x + 2, 0, 16, b2)
            m.box(x - 3, -3, 15, x + 3, 0, 18, t2)
            m.box(x - 2, -3, 8, x + 1, -1, 10, "dark")
    FS._pier(m, -32, 52, 4)
    FS._pier(m, 28, 52, 4)
    return KR.finish(m, seed=15, dapple=0.05, light=0.3)


def build_window_suits():
    """A front show window: helmets and breastplates on stands under lamps."""
    m = F.Model(72, 14, 21)
    m.soft = False
    m.box(-36, -6, 0, 36, 6, 6, "gunmetal2")
    m.box(-36, -6.5, 1, 36, -6, 2, "window_dim")
    m.box(-36, -6.5, 4.5, 36, -6, 6, "orange")
    m.box(-35, -5, 6, 35, 5, 6.5, "corv_navy2")
    for x in (-36, -12.5, 11.5, 35):
        m.box(x, -6, 6, x + 1, 6, 20, "gunmetal")
    m.box(-36, 5, 6, 36, 6, 20, "wood_warm2")
    m.box(-36, 4.5, 18.5, 36, 5, 19, "lamp_white")
    m.box(-36, 3, 19, 36, 6.5, 20.5, "gunmetal2")
    m.box(-36, -6.5, 19.5, 36, -5.5, 20.5, "brass")
    for i, cx in enumerate((-24, 0, 23)):
        b, t = SHELLS[(i * 2 + 1) % 6]
        m.bar((cx - 5, 0, 6.5), (cx - 5, 0, 8), 1.2, "brass")
        _breastplate(m, cx - 5, -1, 8, b, t, "cyan_dim", 0.75)
        m.bar((cx + 5.5, 0, 6.5), (cx + 5.5, 0, 9), 0.9, "brass")
        _helm(m, cx + 5.5, 0, 9, SHELLS[i * 2][0], ("fire_yellow", "cyan", "lamp_red")[i], 0.75)
        for k in range(6):
            m.box(cx - 9 + k * 0.5, -6, 17 - k, cx - 8.5 + k * 0.5, -5.5, 18 - k, "helix_white")
    return m


def build_titan():
    """The frame of the giant suit: struts, cables and a lit core, on its pole."""
    m = F.Model(48, 26, 66)
    m.soft = False
    m.bar((0, 6, 0), (0, 6, 40), 1.6, "brass")
    m.box(-9, 3, 0, 9, 9, 1.5, "gunmetal2")
    for s in (-1, 1):
        hip, knee, foot = (s * 4.5, 0, 28), (s * 6.5, -1, 15), (s * 7, 1, 3)
        m.bar(hip, knee, 2.2, "gunmetal")
        m.bar(knee, foot, 1.8, "gunmetal")
        m.bar((hip[0] + s * 1.6, -1.5, 27), (knee[0] + s, -2.5, 16), 0.6, "copper")
        m.bar((knee[0], 1.5, 14), (foot[0], 2.5, 5), 0.6, "bare_metal")
        m.bar((knee[0] - 2.5, -1, 15), (knee[0] + 2.5, -1, 15), 2.0, "brass")
        m.block(foot[0] - 3.5, -7, 0, foot[0] + 3.5, 4, 3.5, "dark", 1.5)
        m.box(foot[0] - 2.5, -7.4, 1, foot[0] + 2.5, -6.8, 2, "orange")
        sh, el, ha = (s * 12, 0, 47), (s * 16, -1, 34), (s * 16.5, -4, 23)
        m.bar((s * 5, 0, 46), sh, 2.0, "gunmetal")
        m.bar(sh, el, 2.0, "gunmetal")
        m.bar(el, ha, 1.7, "gunmetal")
        m.bar((sh[0] - s, -2, 46), (el[0] - s, -2.6, 35), 0.6, "copper")
        m.bar((el[0] - 2, -1, 34), (el[0] + 2, -1, 34), 1.8, "brass")
        m.block(ha[0] - 2.5, -7, 18, ha[0] + 2.5, -2, 24, "dark", 1)
        for k in range(3):
            m.box(ha[0] - 2 + k * 1.5, -7.5, 18.5, ha[0] - 1 + k * 1.5, -6.8, 21, "bare_metal")
    m.bar((-5, 0, 28), (5, 0, 28), 2.4, "brass")
    for z in np.arange(30, 45, 2.5):                       # spine and ribs
        m.bar((0, 2, z), (0, 2, z + 1.5), 1.8, "bare_metal")
        w = 4.5 + (z - 30) * 0.28
        for s in (-1, 1):
            m.sag((0, 2.5, z), (s * w, -3, z - 0.5), -0.6, 0.5, "steel2")
    m.bar((0, -1.5, 40), (0, -1.5, 40.1), 3.6, "cyan")       # the core
    m.bar((0, -3.5, 40), (0, -3.6, 40), 2.2, "helix_glow")
    for a in range(6):
        c, s = math.cos(a * TAU / 6), math.sin(a * TAU / 6)
        m.bar((c * 3.8, -1.5, 40 + s * 3.8), (c * 5.4, 0.5, 40 + s * 5.4), 0.5, "copper")
    m.bar((0, 0, 46), (0, 0, 52), 1.6, "gunmetal")
    m.bar((0, 0, 54.5), (0, 0, 57), 2.6, "gunmetal2")        # a camera head inside the helmet
    m.box(-2.2, -3.2, 54.6, 2.2, -2, 56.2, "cyan")
    return m


def build_titan_helm():
    m = F.Model(20, 22, 24)
    _helm(m, 0, 1, 2, "orange", "fire_yellow", 1.35)
    m.block(-4, -7, 1, 4, -4, 6, "gunmetal2", 1)               # jaw, vents, crest, horns of plating
    for x in (-2.5, -0.5, 1.5):
        m.box(x, -7.4, 2, x + 1, -6.8, 5, "dark")
    for k in range(8):
        m.box(-0.7, -5 + k * 1.5, 14.5 + math.sin(k / 7 * math.pi) * 3.2, 0.7, -3.4 + k * 1.5, 16.5 + math.sin(k / 7 * math.pi) * 3.4, "brass")
    for s in (-1, 1):
        m.bar((s * 5.5, 1, 8), (s * 7.4, 1, 8), 2.4, "bare_metal")
        m.bar((s * 7.2, 1, 8), (s * 7.8, 1, 8), 1.2, "cyan_dim")
        m.box(s * 6.4 - 0.5, -3, 3, s * 6.4 + 0.5, 3, 6, "gunmetal")
    return m


def build_titan_chest():
    m = F.Model(36, 20, 28)
    m.block(-13, -7, 11, 13, 6, 22, "orange", 4)
    m.block(-9, -6, 1, 9, 5, 11, "orange2", 3)
    m.block(-11, -4, 13, 11, 6.5, 23, 0, 3)                    # hollow behind
    m.block(-7, -3.5, 0, 7, 6, 13, 0, 3)
    for s in (-1, 1):                                          # two breast plates, bevelled
        x0, x1 = (1, 11) if s > 0 else (-11, -1)
        m.block(x0, -8.6, 12.5, x1, -6, 20.5, "orange", 1.5)
        m.box(x0 + 1, -9.1, 19, x1 - 1, -8.4, 19.7, "brass")
        m.box(x0 + 1.5, -9, 14, x0 + 5.5, -8.4, 14.8, "dark")
        m.box(x0 + 1.5, -9, 15.6, x0 + 5.5, -8.4, 16.4, "dark")
        m.dot(x1 - 1.5 if s > 0 else x0 + 1.5, -8.8, 13.6, "bare_metal", 0.7)
    m.box(-1, -9, 11, 1, -6, 21, "gunmetal2")
    m.bar((0, -8, 12), (0, -9.4, 12), 2.4, "gunmetal")
    m.bar((0, -9.2, 12), (0, -9.8, 12), 1.4, "cyan")
    for k in range(4):                                         # lames over the belly
        z = 1.5 + k * 2.4
        w = 7.4 + k * 0.5
        m.block(-w, -7.2 - k * 0.2, z, w, -5, z + 1.8, "orange" if k % 2 else "bare_metal", 1)
    m.block(-6, -4, 21, 6, 6, 25, "gunmetal2", 2)                 # gorget
    m.block(-4.2, -2.5, 21, 4.2, 4.5, 26, 0, 2)
    m.box(-9, -7.4, 21, -4, -6, 21.8, "stencil")
    return m


def build_titan_half(s):
    """One half of the chest, parted down the middle: it opens like doors."""
    m = build_titan_chest()
    X = np.broadcast_to(m._grid()[0], m.g.shape)
    m.g[X * s < 0] = 0
    return m


def build_titan_pad():
    """A pauldron: three lames, brass edged (the same on both shoulders)."""
    m = F.Model(20, 22, 20)
    X, Y, Z = m._grid()
    for r, z, h, mt in ((8.2, 0.5, 3.6, "orange2"), (7.2, 3.6, 3.6, "orange"), (6.0, 6.8, 3.4, "orange2")):    # stepped, not a ball
        d = np.hypot(X / r, Y / (r + 1.0))
        slope = 1 - np.clip((Z - z) / h, 0, 1) * 0.16
        m.fill((d < slope) & (d > slope - 0.3) & (Z > z) & (Z < z + h), mt)
        m.fill((d < 1.05) & (d > 0.72) & (Z > z) & (Z < z + 0.9), "brass")
    d = np.hypot(X / 5.4, Y / 6.2)
    m.fill((d < 1) & (Z > 9.4) & (Z < 10.6), "orange")
    m.fill((d < 0.5) & (Z > 10) & (Z < 11.6), "gunmetal2")
    m.dot(0, 0, 12, "bare_metal", 1.2)
    for a in range(5):
        m.dot(4 * math.cos(a * TAU / 5), 4.6 * math.sin(a * TAU / 5), 11, "bare_metal", 0.6)
    return m


def build_titan_greave():
    """Thigh and shin plates of one leg."""
    m = F.Model(16, 16, 28)
    m.block(-5, -5.5, 14, 5, 4, 25, "orange", 2.5)
    m.block(-3.4, -3.4, 13, 3.4, 5, 26, 0, 2)
    m.block(-4.6, -5.4, 0, 4.6, 4, 12, "orange2", 2)
    m.block(-3, -3.4, -1, 3, 5, 13, 0, 1.5)
    m.block(-3.5, -7, 10.5, 3.5, -4, 15, "bare_metal", 1.5)       # knee
    m.box(-1, -7.5, 11.5, 1, -6.8, 14, "orange")
    m.box(-0.7, -6, 1, 0.7, -5.2, 10, "brass")
    m.box(-4, -5.9, 22, 4, -5.2, 23, "brass")
    m.box(-3, -5.9, 17, 3, -5.3, 17.6, "dark")
    m.box(-3, -5.9, 19, 3, -5.3, 19.6, "dark")
    return m


def build_scan():
    """The fitting bay's platform and its two masts."""
    m = F.Model(56, 44, 46)
    m.soft = False
    X, Y, _Z = m._grid()
    X, Y = np.broadcast_to(X[:, :, 0], (m.sx, m.sy)), np.broadcast_to(Y[:, :, 0], (m.sx, m.sy))
    o = np.hypot(X / 24, Y / 18)
    a = np.arctan2(Y, X)
    m.col(o < 1, 0, 2, "gunmetal2")
    m.col(o < 0.9, 2, 3.5, "hdeck2")
    m.col((o < 0.9) & (o > 0.82), 3, 3.5, "orange")
    m.col((o < 0.74) & (o > 0.68) & (np.floor(a / (math.pi / 14)) % 2 == 0), 3, 3.5, "window_dim")
    m.col((o < 0.4), 3, 3.5, "hdeck")
    m.col((o < 1) & (o > 0.95) & (np.floor(a / (math.pi / 20)) % 2 == 0), 1, 1.5, "cyan_dim")
    for s in (-1, 1):                                          # a shoe print for each foot
        m.box(s * 3 - 1.5, -4, 3, s * 3 + 1.5, 2, 3.5, "gunmetal2")
        m.block(s * 25 - 2.5, -3, 0, s * 25 + 2.5, 3, 42, "gunmetal2", 1)
        m.box(s * 25 - 1, -3.4, 4, s * 25 + 1, -2.8, 40, "cyan_dim")
        m.box(s * 25 - 0.5 - s * 2.4, -1, 3, s * 25 + 0.5 - s * 2.4, 1, 40, "bare_metal")
        m.block(s * 25 - 3, -3.5, 41, s * 25 + 3, 3.5, 44, "orange", 1)
    return m


def build_scan_ring():
    m = F.Model(52, 40, 4)
    m.soft = False
    X, Y, _Z = m._grid()
    X, Y = np.broadcast_to(X[:, :, 0], (m.sx, m.sy)), np.broadcast_to(Y[:, :, 0], (m.sx, m.sy))
    o = np.hypot(X / 22, Y / 16.5)
    m.col((o < 1) & (o > 0.9), 0.5, 2, "gunmetal")
    m.col((o < 0.92) & (o > 0.85), 0.5, 1.5, "helix_glow")
    for s in (-1, 1):
        m.block(s * 23 - 2, -2, 0, s * 23 + 2, 2, 3, "orange2", 0.5)
    return m


def build_mirror():
    """Three tall panes on a hinge, lamps up the edges."""
    m = F.Model(56, 14, 42)
    m.soft = False
    X, Y, Z = m._grid()
    for x0, x1, y0, y1 in ((-26, -10, -4, 3), (-10, 10, 3, 3), (10, 26, 3, -4)):
        t = (X - x0) / (x1 - x0)
        yy = y0 + (y1 - y0) * t
        on = (t >= 0) & (t <= 1)
        m.fill(on & (np.abs(Y - yy - 0.6) < 1.1) & (Z < 40), "gunmetal2")
        m.fill(on & (np.abs(Y - yy + 0.7) < 0.6) & (Z > 4) & (Z < 38) & (t > 0.06) & (t < 0.94), "glass")
        gl = (X * 0.9 + Z * 0.7) % 26
        m.fill(on & (np.abs(Y - yy + 0.7) < 0.6) & (Z > 6) & (Z < 36) & (t > 0.12) & (t < 0.88) & (gl < 2.2), "vapour")
    for x, y in ((-26, -4), (-10, 3), (10, 3), (26, -4)):
        m.block(x - 0.8, y - 1.6, 0, x + 0.8, y + 1.6, 41, "brass", 0.5)
        for z in range(6, 38, 5):
            m.dot(x, y - 1.8, z, "lamp_white", 0.8)
    m.box(-10, 1.5, 39, 10, 4.5, 41, "orange")
    return m


def build_press():
    """The plate press: a heavy arch over a lit bed."""
    m = F.Model(50, 28, 56)
    m.block(-23, -11, 0, 23, 11, 8, "gunmetal2", 2)
    m.box(-22, -11.4, 1.5, 22, -10.9, 3, "hazard")
    for x in range(-20, 22, 6):
        m.box(x, -11.5, 1.5, x + 3, -10.9, 3, "hazard_k")
    m.block(-13, -9, 8, 13, 8, 11, "bare_metal", 1)
    m.block(-10, -7, 11, 10, 6, 12, "ember", 1)               # the sheet in it, still hot
    m.block(-7, -5, 11.5, 7, 4, 12.6, "fire_orange", 1)
    m.block(-3, -3, 12, 3, 2, 13, "fire_yellow", 1)
    for s in (-1, 1):
        m.block(s * 18.5 - 4, -7, 8, s * 18.5 + 4, 8, 44, "opt_iron", 1.5)
        m.box(s * 18.5 - 2, -7.5, 12, s * 18.5 + 2, -6.9, 40, "orange2")
        m.bar((s * 12, 2, 11), (s * 12, 2, 44), 1.3, "bare_metal")
    m.block(-23, -8, 42, 23, 9, 52, "opt_iron", 2)
    m.box(-20, -8.5, 44, 20, -7.9, 50, "orange")
    m.box(-9, -9, 45, 9, -8.4, 49, "dark")
    for x in (-6, -1, 4):
        m.box(x, -9.4, 46, x + 2.5, -8.9, 48, "lamp_amber")
    m.bar((0, 0, 50), (0, 0, 55), 4.5, "gunmetal")
    m.bar((15, -9.5, 30), (15, -12.5, 30), 1.6, "lamp_red")
    m.sag((22, 2, 40), (24, 6, 6), 0, 0.7, "dark")
    return m


def build_press_head():
    m = F.Model(28, 20, 30)
    m.bar((0, 0, 7), (0, 0, 29), 3.6, "bare_metal")
    m.bar((0, 0, 20), (0, 0, 22), 4.4, "brass")
    m.block(-12.5, -7, 3, 12.5, 7, 9, "gunmetal", 1)
    m.box(-12.5, -7.4, 5, 12.5, -6.9, 7, "orange")
    m.block(-10, -6, 0, 10, 6, 3, "bare_metal", 1)
    return m


def build_ram():
    """The proving rig: a breastplate on a braced post, dented and still whole."""
    m = F.Model(58, 24, 36)
    m.block(-27, -8, 0, 27, 8, 3, "gunmetal2", 1.5)
    m.box(-26, -8.4, 0.5, 26, -7.9, 2, "hazard")
    m.block(14, -5, 3, 18, 5, 27, "gunmetal", 0.8)
    m.bar((17, 0, 24), (26, 0, 3), 1.6, "orange2")
    b, t = "ivory2", "copper"
    m.block(8, -8, 12, 14, 8, 26, b, 2)                           # seen from its side: it faces the ram
    m.block(9, -5.5, 6, 14, 5.5, 12, b, 1.5)
    m.box(7.5, -6.5, 17, 8.5, -1, 23, t)
    m.box(7.5, 1, 17, 8.5, 6.5, 23, t)
    m.box(9, -8.4, 14, 13, -7.8, 24, t)
    m.dot(8, 0, 18, "dark", 2)
    m.block(-26, -5, 3, -12, 5, 14, "opt_iron", 1)                 # the ram's cradle
    m.block(-27, -6, 14, -12, 6, 24, "gunmetal2", 1.5)
    m.box(-26, -6.4, 17, -13, -5.9, 21, "orange")
    m.bar((-27, 0, 19), (-24, 0, 19), 6, "bare_metal")
    m.block(-6, -9, 3, 2, -6, 12, "dark", 0.6)                     # the read-out
    m.box(-5, -9.5, 5, 1, -8.9, 11, "cyan_dim")
    m.box(-4, -9.8, 7, -1, -9.3, 8, "lamp_green")
    return m


def build_ram_head():
    m = F.Model(30, 12, 12)
    m.bar((-14, 0, 6), (6, 0, 6), 2.4, "bare_metal")
    m.bar((6, 0, 6), (11, 0, 6), 4.6, "gunmetal")
    m.bar((11, 0, 6), (13.5, 0, 6), 4.0, "hazard", r2=2.2)
    m.bar((4, 0, 6), (5, 0, 6), 3.4, "brass")
    return m


def build_platerack():
    """Sheet stock on edge, blanks on the shelf above."""
    m = F.Model(50, 20, 42)
    for x in (-23, 21):
        m.block(x, -7, 0, x + 2, 7, 40, "orange2", 0.5)
    for z in (0, 22, 38):
        m.box(-23, -7, z, 23, 7, z + 1.5, "gunmetal2")
    rnd = random.Random(4)
    x = -20
    while x < 19:                                             # sheets leaning in their slots
        h = rnd.uniform(13, 19)
        w = rnd.choice((1, 1, 1.5))
        m.box(x, -6, 1.5, x + w, 6, 1.5 + h, rnd.choice(("bare_metal", "steel2", "ivory2", "olive2", "copper", "steel2")))
        x += w + rnd.choice((0.5, 1, 1.5))
    for i, cx in enumerate((-15, 0, 15)):
        b, t = SHELLS[(i * 2 + 1) % 6]
        _breastplate(m, cx, -3, 23.5, b, t, "dark", 0.9)
    m.box(-22, -7.4, 39, 22, -6.9, 40, "window_dim")
    return m


def build_fitbench():
    """The armourer's bench: a helmet in the clamp, tools, a lamp."""
    m = F.Model(62, 22, 32)
    m.block(-29, -8, 9, 29, 7, 11, "wood_warm", 1)
    m.box(-29, -8.4, 9, 29, -7.9, 10, "brass")
    for x in (-28, 14):
        m.block(x, -7, 0, x + 14, 6, 9, "gunmetal2", 0.6)
        for z in (1.5, 4.5):
            m.box(x + 1, -7.5, z, x + 13, -6.9, z + 2.4, "orange2")
            m.box(x + 5, -7.9, z + 1, x + 9, -7.4, z + 1.6, "bare_metal")
    m.box(-29, 6, 11, 29, 7, 26, "gunmetal2")                    # tool board
    for i in range(9):
        x = -26 + i * 3
        h = 5 + (i * 7) % 5
        m.box(x, 5.4, 23 - h, x + 1, 6, 23, ("bare_metal", "steel2", "wood_warm")[i % 3])
        m.box(x - 0.7, 5.2, 22 - h, x + 1.7, 6, 24 - h, ("orange", "dark", "bare_metal")[(i * 2) % 3])
    m.bar((-14, -1, 11), (-14, -1, 14), 2.6, "gunmetal")
    _helm(m, -14, -1, 13.5, "orange", "cyan", 1.0)
    _breastplate(m, 6, -4, 11, "corv_navy", "corv_gold2", "cyan", 0.9)
    m.bar((20, 3, 11), (20, 3, 22), 0.6, "bare_metal")
    m.bar((20, 3, 22), (15, -2, 25), 0.6, "bare_metal")
    m.block(12.5, -5, 23.5, 17.5, 0, 25.5, "orange", 1)
    m.box(13, -4.5, 23, 17, -0.5, 23.5, "lamp_white")
    for i in range(6):                                          # rivets and cut-offs
        m.dot(20 + (i * 2.3) % 7, -5 + (i * 3.1) % 6, 11.4, "brass" if i % 2 else "bare_metal", 0.7)
    return m


# ================================================================= food hall


def _woodbay(v):
    m = FS._bay(46, "wood_warm2", "bark2")
    for x in range(-31, 32, 6):                                # upright boards
        m.box(x, 0, 4, x + 1, 1, 40, "bark2")
    m.box(-32, -1, 4, 32, 1, 15, "ivory2")                      # tiled to the hip
    for x in range(-32, 32, 4):
        for z in (4, 8, 12):
            if (x // 4 + z // 4) % 2:
                m.box(x, -1, z, x + 4, 0, z + 3, "ivory")
    m.box(-32, -2, 15, 32, 0, 16, "copper")
    if v == 0:
        m.box(-18, -1, 20, 18, 1, 36, "bark2")                   # a many-paned window, lit
        for i in range(5):
            for k in range(2):
                m.box(-17 + i * 7, -1, 21 + k * 8, -11 + i * 7, 0, 28 + k * 8, "window_dim" if (i + k) % 3 else "lamp_white")
    else:
        rnd = random.Random(6)
        for z in (20, 29):                                       # jars and plates on two shelves
            m.box(-26, -4, z, 26, 0, z + 1, "wood_warm")
            x = -25
            while x < 23:
                w = rnd.choice((3, 4, 5))
                h = rnd.choice((4, 5, 6))
                m.box(x, -3, z + 1, x + w - 1, 0, z + 1 + h, rnd.choice(("f_chili", "f_honey", "leaf2", "ivory", "teal", "copper", "f_berry", "f_carrot")))
                m.box(x, -3, z + 1 + h, x + w - 1, 0, z + 2 + h, rnd.choice(("brass", "bark2")))
                x += w
    for x in (-32, 28):
        m.box(x, -3, 0, x + 4, 5, 48, "bark")
        m.box(x, -4, 38, x + 4, -2, 46, "copper")
    return KR.finish(m, seed=21 + v, dapple=0.06, light=0.3)


def build_casks():
    """Five barrels on a rack, the lower ones tapped."""
    m = F.Model(56, 24, 44)
    for x in (-26, -1, 24):
        m.block(x, -8, 0, x + 2, 8, 2, "bark2", 0.5)
    m.box(-26, -6, 2, 26, -4, 4, "wood_warm2")
    m.box(-26, 4, 2, 26, 6, 4, "wood_warm2")

    def barrel(cx, cz, r):
        for i in range(9):
            y0 = -9 + i * 2
            rr = r * (0.88 + 0.12 * math.sin((i + 0.5) / 9 * math.pi))
            m.cylinder((cx, y0, cz), rr, 2, "y", "wood_warm" if i % 2 else "wood_warm2")
        for y in (-9.5, -5, 4, 8.5):
            m.cylinder((cx, y, cz), r * (0.93 if abs(y) > 6 else 1.04), 1.2, "y", "brass")
        m.cylinder((cx, -9.5, cz), r * 0.8, 1, "y", "wood_warm")
        for k in range(-3, 4):
            m.box(cx + k * r * 0.2, -9.6, cz - r * 0.6, cx + k * r * 0.2 + 0.4, -9, cz + r * 0.6, "bark2", only_solid=True)
        m.box(cx - 2.5, -10, cz + 1, cx + 2.5, -9.4, cz + 4, "orange2")
    for cx in (-17.5, 0, 17.5):
        barrel(cx, 12, 8.4)
        m.bar((cx, -11, 7), (cx, -12, 7), 0.8, "brass")
        m.box(cx - 0.5, -12, 7, cx + 0.5, -11.4, 9.5, "brass")
    for cx in (-8.8, 8.8):
        barrel(cx, 28.5, 8.4)
    return m


def build_still():
    """Two copper brewing tanks, their pipework and gauges."""
    m = F.Model(60, 26, 58)
    m.block(-29, -10, 0, 29, 11, 3, "gunmetal2", 1.5)
    m.box(-28, -10.4, 1, 28, -9.9, 2, "window_dim")
    X, Y, Z = m._grid()
    for i, (cx, r, h) in enumerate(((-15, 10.5, 34), (13, 9, 28))):
        for a in range(4):
            c, s = math.cos(a * TAU / 4 + 0.8), math.sin(a * TAU / 4 + 0.8)
            m.bar((cx + c * r * 0.8, s * r * 0.8, 3), (cx + c * r * 0.8, s * r * 0.8, 9), 1, "brass")
        d = np.hypot(X - cx, Y)
        m.fill((d < r) & (Z > 8) & (Z < h), "copper")
        m.fill((d < r * np.sqrt(np.clip(1 - ((Z - h) / 9.0) ** 2, 0, 1))) & (Z >= h) & (Z < h + 9), "copper")
        m.fill((d < r * np.sqrt(np.clip(1 - ((8 - Z) / 4.0) ** 2, 0, 1))) & (Z <= 8) & (Z > 4), "brass")
        for z in (11, 20, h - 1):
            m.fill((d < r + 0.6) & (d > r - 1) & (Z > z) & (Z < z + 1), "brass")
        m.bar((cx, -r - 0.6, 16), (cx, -r + 1, 16), 3.2, "brass")       # a round window into the brew
        m.bar((cx, -r - 1, 16), (cx, -r - 0.8, 16), 2.2, "f_honey")
        m.bar((cx - 5, -r + 1, 25), (cx - 5, -r - 0.4, 25), 1.8, "ivory")
        m.box(cx - 5.2, -r - 1.2, 25, cx - 4.8, -r - 0.6, 26.4, "war_red")
        m.bar((cx, 0, h + 8), (cx, 0, h + 14 - i * 2), 1.4, "copper")
        m.bar((cx + 5, -r + 2, 9), (cx + 5, -r - 3, 9), 0.8, "bare_metal")
        m.bar((cx + 5, -r - 3, 9), (cx + 5, -r - 3, 7), 0.8, "brass")
    m.bar((-15, 0, 48), (0, 0, 50), 1.3, "copper")
    m.bar((0, 0, 50), (13, 0, 46), 1.3, "copper")
    m.bar((13, 0, 37), (13, 0, 46), 1.3, "copper")
    m.bar((25, 4, 3), (25, 4, 40), 0.9, "brass")
    m.bar((25, 4, 40), (13, 0, 42), 0.9, "brass")
    return m


def build_larder():
    """An open rack: hams and sausages hung from the rail, cheeses, loaves, herbs."""
    m = F.Model(50, 20, 48)
    for x in (-24, 22):
        m.block(x, -6, 0, x + 2, 7, 46, "bark", 0.5)
    m.box(-24, -6, 44, 24, 7, 46, "wood_warm2")
    m.box(-24, 6, 0, 24, 7, 44, "bark2")
    for z in (2, 13):
        m.box(-23, -6, z, 23, 6, z + 1, "wood_warm")
    m.bar((-23, -1, 41), (23, -1, 41), 0.7, "brass")
    for i in range(3):                                          # hams
        x = -17 + i * 8
        m.bar((x, -1, 41), (x, -1, 37), 0.4, "bare_metal")
        m.bar((x, -1, 36.5), (x, -1, 28), 1.5, "f_roast", r2=3.8)
        m.bar((x, -1, 37.5), (x, -1, 35.5), 1.0, "f_fat")
        m.box(x - 3.4, -4.8, 29, x + 3.4, -3.8, 29.8, "f_char", only_solid=True)
    for i in range(4):                                          # sausages in loops
        x = 6 + i * 4
        for k in range(4):
            m.bar((x, -1, 39 - k * 3), (x + 0.6 * (-1) ** k, -1, 37 - k * 3), 1.1, "f_meat" if i % 2 else "f_chili")
    for i, (x, mt) in enumerate(((-18, "f_butter"), (-8, "f_yolk"), (1, "f_butter"))):
        m.bar((x, 0, 14), (x, 0, 18), 4.2, mt)
        m.bar((x, 0, 18), (x, 0, 18.4), 4.4, "f_crust")
        m.box(x, -5, 14, x + 4, -1, 19, 0)
    for i in range(4):
        m.bar((8 + i * 4, -3, 16), (8 + i * 4, 3, 17), 1.9, "f_crust" if i % 2 else "f_toast")
    rnd = random.Random(3)
    for x0, mt in ((-22, "f_tomato"), (-7, "f_carrot"), (8, "leaf2")):    # crates of vegetables
        m.box(x0, -5.5, 3, x0 + 13, 4, 8, "wood_warm2")
        m.box(x0 + 1, -4.5, 4, x0 + 12, 3, 8.5, 0)
        for _ in range(26):
            m.dot(x0 + rnd.uniform(1.8, 11), rnd.uniform(-4, 2.6), rnd.uniform(6, 8.6), mt if rnd.random() > 0.15 else "leaf3", rnd.uniform(1, 1.5))
    for x in (-23.5, 20):
        for k in range(8):
            m.dot(x + (k * 5 % 4) - 0.5, -5, 34 + (k * 3 % 6), "f_herb" if k % 2 else "leaf3", 1.4)
    return m


def build_oven():
    """A domed brick oven with bread in it."""
    m = F.Model(46, 32, 46)
    X, Y, Z = m._grid()
    m.block(-21, -12, 0, 21, 14, 12, "rock3", 1.5)
    rnd = random.Random(8)
    for z in np.arange(0, 12, 3):
        x = -21 + rnd.random() * 3
        while x < 20:
            w = rnd.choice((4, 5, 7))
            m.box(x, -12.5, z, min(21, x + w - 0.5), -11.5, z + 2.5, rnd.choice(("rock1", "rock2", "rock4")))
            x += w
    m.box(-9, -13, 1, 9, -4, 9, 0)                                # the wood store under it
    for i in range(8):
        m.bar((-7 + (i % 4) * 4.4, -11, 2.4 + (i // 4) * 3.6), (-7 + (i % 4) * 4.4, -4, 2.4 + (i // 4) * 3.6), 1.8, "bark" if i % 2 else "wood_warm2")
    d = np.sqrt((X / 19) ** 2 + ((Y - 1) / 13) ** 2 + ((Z - 12) / 18) ** 2)
    dome = (d < 1) & (Z > 12)
    m.fill(dome, "rusty")
    a = np.arctan2(Y - 1, X)
    ring = np.floor((Z - 12) / 2.5)
    m.fill(dome & (d > 0.93) & ((((Z - 12) / 2.5) % 1 < 0.2) | (((a / TAU + ring % 2 * 0.02) * 26) % 1 < 0.12)), "soot")
    m.fill(dome & (np.abs(X) < 7.5) & (Y < -1) & (Z < 13 + np.sqrt(np.clip(64 - X ** 2, 0, None))), 0)
    m.box(-7, -1, 12, 7, 0, 20, "fire_deep")
    for i in range(16):
        x = rnd.uniform(-6.5, 6)
        m.box(x, -2, 12, x + 1, -1, 12 + rnd.uniform(2, 7), rnd.choice(("fire_orange", "fire_yellow", "fire_red")))
    for i in range(3):
        m.bar((-4.5 + i * 4.5, -9, 13.2), (-4.5 + i * 4.5, -5, 13.6), 1.7, "f_crust")
    for t in np.linspace(0, math.pi, 13):                          # the arch
        m.bar((8 * math.cos(t), -12.4, 12.5 + 8.5 * math.sin(t)), (8 * math.cos(t), -9.5, 12.5 + 8.5 * math.sin(t)), 1.3, "ivory2" if int(t * 4) % 2 else "copper")
    m.bar((0, 6, 27), (0, 6, 43), 3.6, "rusty")
    m.bar((0, 6, 42), (0, 6, 44), 4.4, "copper")
    m.box(-22, -14, 11.5, 22, -11, 12.5, "wood_warm")
    m.bar((18, -13, 12), (23, -9, 38), 0.5, "wood_warm")
    m.box(15.5, -14, 11.8, 20, -12.6, 16, "bare_metal")
    return m


BELT = (86, 52)                    # the belt's outer half-size in voxels


def _belt():
    m = F.Model(2 * BELT[0] + 4, 2 * BELT[1] + 4, 14)
    m.soft = False
    X, Y, _Z = m._grid()
    X, Y = np.broadcast_to(X[:, :, 0], (m.sx, m.sy)), np.broadcast_to(Y[:, :, 0], (m.sx, m.sy))

    def oval(k):
        return np.hypot(X / (BELT[0] - k), Y / (BELT[1] - k))
    a = np.arctan2(Y / BELT[1], X / BELT[0])
    body = (oval(3) < 1) & (oval(15) >= 1)
    seg = np.floor(a / TAU * 72).astype(int)
    m.col(body, 0, 10, "wood_warm2")
    m.col(body & (oval(3.5) >= 1), 1, 9, "wood_warm")
    m.col(body & (oval(3.5) >= 1) & ((a / TAU * 72) % 1 < 0.12), 1, 9, "bark2")
    m.col(body & (oval(3.5) >= 1) & (seg % 6 == 0), 1, 9, "orange2")
    m.col(body & (oval(3.5) >= 1), 0, 1, "copper")
    top = (oval(0) < 1) & (oval(16) >= 1)
    m.col(top, 10, 11, "ivory2")                                   # the counter, then the track let into it
    m.col(top & (oval(0.8) >= 1), 10, 11, "copper")
    track = (oval(6.5) < 1) & (oval(14.5) >= 1)
    m.col(track, 10, 11, 0)
    m.col(track, 9, 10, "gunmetal2")
    m.col(track & (np.abs(a / TAU * 120 % 1 - 0.5) < 0.42), 9.5, 10, "gunmetal")
    m.col((oval(6) < 1) & (oval(6.7) >= 1), 10.5, 11.5, "brass")
    m.col((oval(14.3) < 1) & (oval(15) >= 1), 10.5, 11.5, "brass")
    for k in range(24):                                            # place settings along the rim
        t = (k + 0.5) / 24 * TAU
        x, y = (BELT[0] - 3) * math.cos(t), (BELT[1] - 3) * math.sin(t)
        if k % 3 == 0:
            m.bar((x, y, 11), (x, y, 13), 0.9, ("ivory", "teal", "f_chili")[k // 3 % 3])
        elif k % 3 == 1:
            m.bar((x, y, 11), (x, y, 11.4), 1.6, "ivory")
    return m, Y


def build_belt(south):
    m, Y = _belt()
    m.g[(Y < 0) != south] = 0
    return m


def build_hearth():
    """The fire: a ring of stone, a bed of coals, the grate, the spit's posts."""
    m = F.Model(72, 46, 34)
    m.soft = False
    X, Y, _Z = m._grid()
    X, Y = np.broadcast_to(X[:, :, 0], (m.sx, m.sy)), np.broadcast_to(Y[:, :, 0], (m.sx, m.sy))
    o = np.hypot(X / 33, Y / 20)
    a = np.arctan2(Y / 20, X / 33)
    for i in range(3):
        z = i * 4
        q = (a / TAU * 26 + (i % 2) * 0.5)
        cell = np.floor(q).astype(int)
        for j, mt in enumerate(("rock1", "rock2", "rock4", "rock3")):
            m.col((o < 1 - i * 0.012) & (o > 0.74) & ((cell * 7 + i * 3) % 4 == j) & (q % 1 > 0.08), z, z + 3.6, mt)
    m.col((o < 1.02) & (o > 0.76), 12, 13, "copper")
    m.col(o < 0.76, 0, 8, "soot")
    rnd = random.Random(9)
    for _ in range(420):
        t, r = rnd.uniform(0, TAU), math.sqrt(rnd.random()) * 0.72
        m.dot(33 * r * math.cos(t), 20 * r * math.sin(t), 8 + rnd.uniform(0, 1.6), rnd.choice(("ember", "ember", "fire_deep", "soot", "fire_red", "fire_orange", "dark")), rnd.uniform(0.7, 1.4))
    for i in range(7):                                             # logs
        t = i * TAU / 7 + 0.3
        m.bar((16 * math.cos(t), 9 * math.sin(t), 9), (2 * math.cos(t), 1.5 * math.sin(t), 13), 1.6, "f_char" if i % 2 else "bark")
    for x in np.arange(8, 25, 1.5):                                 # a grate over the east end, steaks on it
        k = 14 * math.sqrt(max(0, 1 - (x / 25.5) ** 2))
        m.box(x, -k, 13.5, x + 0.5, k, 14, "steel2")
    for x, y in ((12, -5), (17, -3), (13, 1), (18, 2.5), (14, 6)):
        m.block(x - 2, y - 1.4, 14, x + 2, y + 1.4, 15.2, "f_roast", 1)
        for k in (-1, 0.5):
            m.box(x + k, y - 1.4, 15, x + k + 0.5, y + 1.4, 15.4, "f_char")
    for x in (-30, 3):
        m.bar((x, 0, 12), (x, 0, 28), 1.3, "gunmetal")
        m.bar((x, -2, 30), (x, 0, 28), 0.9, "gunmetal")
        m.bar((x, 2, 30), (x, 0, 28), 0.9, "gunmetal")
    return m


def build_hood():
    """The copper hood over it and the first length of flue."""
    m = F.Model(56, 36, 40)
    m.soft = False
    X, Y, Z = m._grid()
    u = np.clip(Z / 22.0, 0, 1)
    rx, ry = 26 - 20 * u ** 0.7, 16 - 11 * u ** 0.7
    d = np.hypot(X / rx, Y / ry)
    m.fill((d < 1) & (d > 0.85) & (Z < 22), "copper")
    a = np.arctan2(Y, X)
    m.fill((d < 1.02) & (d > 0.85) & (Z < 22) & ((a / TAU * 16) % 1 < 0.07), "brass")
    m.fill((np.hypot(X / 26.6, Y / 16.6) < 1) & (np.hypot(X / 24, Y / 14) > 1) & (Z < 2.5), "brass")
    m.bar((0, 0, 21), (0, 0, 40), 5.2, "copper")
    for z in (24, 33):
        m.bar((0, 0, z), (0, 0, z + 1), 5.9, "brass")
    return m


def build_spit():
    """A spit along x with three roasts on it (turned by put_limb)."""
    m = F.Model(40, 12, 12)
    m.bar((-19, 0, 6), (19, 0, 6), 0.7, "bare_metal")
    for i, (x, r, l) in enumerate(((-10, 4.0, 4), (0, 4.4, 3.2), (10, 3.8, 4))):
        m.bar((x - l * 0.5, 0, 6), (x + l * 0.5, 0, 6), r, "f_roast")
        for k in range(4):
            t = k * TAU / 4 + i
            m.bar((x - l * 0.5 - 1, r * math.cos(t) * 0.9, 6 + r * math.sin(t) * 0.9), (x + l * 0.5 + 1, r * math.cos(t) * 0.9, 6 + r * math.sin(t) * 0.9), 0.7, ("f_char", "f_honey", "f_fat", "f_crust")[k])
        m.bar((x + l * 0.5 + 2.6, 0, 6), (x + l * 0.5 + 3, 0, 6), 1.7, "f_carrot")
    m.bar((-19, 0, 6), (-19, 4, 6), 0.7, "bare_metal")
    m.bar((-19, 4, 6), (-19.4, 4, 6), 1.2, "wood_warm")
    return m


def build_dish():
    """A plate for the belt."""
    m = F.Model(14, 14, 3)
    m.soft = False
    m.cylinder((0, 0, 0), 4.5, 0.5, "z", "ivory2")
    m.cylinder((0, 0, 0.5), 6, 0.5, "z", "ivory")
    m.cylinder((0, 0, 0.5), 4.4, 0.5, "z", "teal")
    m.cylinder((0, 0, 0.5), 3.8, 0.5, "z", "ivory")
    return m


def build_stool():
    m = F.Model(12, 12, 9)
    m.bar((0, 0, 0), (0, 0, 0.4), 3.6, "gunmetal2")
    m.bar((0, 0, 0), (0, 0, 6), 0.8, "bare_metal")
    m.bar((0, 0, 6), (0, 0, 6.6), 3.6, "wood_warm")
    m.bar((0, 0, 7), (0, 0, 7.2), 3.4, "orange")
    return m


def build_table():
    """The shared table: thick boards, a runner, plates and candles down it."""
    m = F.Model(96, 20, 18)
    for x in (-40, 0, 40):
        m.block(x - 2, -6, 0, x + 2, 6, 8, "bark", 0.5)
    m.block(-47, -8, 8, 47, 8, 10, "wood_warm", 1)
    for y in (-4, 0, 4):
        m.box(-47, y, 9.5, 47, y + 0.5, 10, "bark2", only_solid=True)
    m.box(-46, -1.5, 10, 46, 1.5, 10.5, "orange")
    foods = ("f_noodle", "f_roast", "f_tomato", "f_rice", "f_carrot", "f_herb", "f_meat", "f_yolk")
    for i in range(8):
        for s in (-1, 1):
            x = -41 + i * 11.7 + (1.5 if s > 0 else 0)
            m.bar((x, s * 5, 10.3), (x, s * 5, 10.4), 2.4, "ivory")
            if (i * 3 + s) % 5:
                m.bar((x, s * 5, 11), (x, s * 5, 11.6), 1.5, foods[(i * 3 + (s > 0)) % 8])
                m.dot(x + 0.6, s * 5, 12.3, foods[(i * 5 + 2) % 8], 0.8)
            m.bar((x + 4, s * 5.5, 10), (x + 4, s * 5.5, 12.5), 0.9, ("teal", "glass", "f_berry")[(i + (s > 0)) % 3])
    for x in (-30, -5, 20):
        m.bar((x, 0, 10.5), (x, 0, 11), 2, "brass")
        m.bar((x, 0, 11), (x, 0, 14.5), 0.8, "ivory")
        m.dot(x, 0, 15.6, "fire_yellow", 0.9)
    for x in (-17, 8, 34):
        m.block(x - 3, -1.5, 10.5, x + 3, 1.5, 12, "wood_warm2", 0.5)
        for k in range(4):
            m.dot(x - 2 + k * 1.3, 0, 12.6, "f_crust" if k % 2 else "f_toast", 1.0)
    return m


def build_tbench():
    m = F.Model(94, 7, 8)
    for x in (-38, 0, 38):
        m.box(x - 1, -2.5, 0, x + 1, 2.5, 5, "bark")
    m.block(-45, -3, 5, 45, 3, 6.5, "wood_warm2", 0.8)
    m.box(-45, -0.3, 6, 45, 0.2, 6.5, "bark2", only_solid=True)
    for x in (-30, -8, 14, 33):
        m.block(x - 4, -2.6, 6.5, x + 4, 2.6, 7.3, "orange2", 1)
    return m


def _green(m, rnd, x0, x1, y0, y1, z, n, tall=5.0):
    for _ in range(n):
        x, y, h = rnd.uniform(x0, x1), rnd.uniform(y0, y1), rnd.uniform(1.5, tall)
        m.bar((x, y, z), (x + rnd.uniform(-1, 1), y + rnd.uniform(-1, 1), z + h), 0.5, "leaf3")
        m.dot(x + rnd.uniform(-1, 1), y + rnd.uniform(-1, 1), z + h, rnd.choice(("leaf1", "leaf2", "leaf3", "f_herb", "leaf2")), rnd.uniform(1.1, 1.9))
        if rnd.random() < 0.18:
            m.dot(x, y, z + h + 1.4, rnd.choice(("f_chili", "f_yolk", "f_berry", "neon_pink", "ivory")), 0.8)


def build_planter():
    """The front rail: a timber trough of herbs and flowers with a lit foot."""
    m = F.Model(64, 14, 18)
    m.soft = False
    m.block(-32, -5, 0, 32, 5, 9, "wood_warm2", 0.5)
    for z in (3, 6):
        m.box(-32, -5.1, z, 32, -4.5, z + 0.5, "bark2", only_solid=True)
    m.box(-32, -5.5, 8, 32, -4.5, 9.5, "copper")
    m.box(-32, -5.4, 0.5, 32, -4.9, 1.3, "window_dim")
    for x in (-32, -11, 10, 30):
        m.box(x, -5.6, 0, x + 2, 5.4, 10, "bark")
        m.box(x + 0.5, -6, 5, x + 1.5, -5.4, 7, "orange")
    m.box(-31, -3.8, 8, 31, 4, 9.2, "ter_soil")
    _green(m, random.Random(12), -30, 30, -3, 3, 9, 96, 6)
    return m


def build_herbs():
    """A raised herb bed on legs, a row to a kind, tags at the ends."""
    m = F.Model(54, 20, 18)
    m.soft = False
    m.block(-25, -8, 2, 25, 8, 8, "wood_warm2", 0.5)
    m.box(-25, -8.4, 7, 25, -7.9, 8.4, "copper")
    m.box(-24, -7, 7, 24, 7, 8.3, "ter_soil")
    for x in (-24, 22):
        m.box(x, -7, 0, x + 2, 7, 2, "bark2")
    rnd = random.Random(5)
    kinds = (("leaf1", "f_tomato"), ("f_herb", "f_mint"), ("leaf2", "f_yolk"), ("leaf3", "f_berry"))
    for i, (g, f) in enumerate(kinds):
        x0 = -23 + i * 12
        for _ in range(22):
            x, y, h = x0 + rnd.uniform(1, 9.5), rnd.uniform(-6, 6), rnd.uniform(2, 5.5 + (i % 2) * 2)
            m.bar((x, y, 8), (x, y, 8 + h), 0.45, "leaf3")
            m.dot(x, y, 8 + h, g, rnd.uniform(1, 1.7))
            if rnd.random() < 0.4:
                m.dot(x + 0.8, y - 1, 8 + h * 0.7, f, 0.8)
        m.box(x0 + 4, -8.8, 8, x0 + 7, -8.3, 11, "ivory")
    return m


def build_produce():
    """Crates and sacks by the kitchen door."""
    m = F.Model(46, 26, 22)
    rnd = random.Random(7)
    for x0, y0, z0, mt in ((-21, -8, 0, "f_carrot"), (-5, -9, 0, "f_tomato"), (-18, -6, 9, "leaf1"), (10, -7, 0, "f_yolk")):
        m.box(x0, y0, z0, x0 + 14, y0 + 13, z0 + 8, "wood_warm")
        for z in (2.4, 5.2):
            m.box(x0, y0 - 0.1, z0 + z, x0 + 14, y0 + 0.5, z0 + z + 0.5, "bark2", only_solid=True)
        m.box(x0 + 1, y0 + 1, z0 + 2, x0 + 13, y0 + 12, z0 + 8.5, 0)
        for _ in range(46):
            m.dot(x0 + rnd.uniform(1.8, 12), y0 + rnd.uniform(1.8, 11), z0 + rnd.uniform(5.5, 8.4), mt if rnd.random() > 0.12 else "leaf3", rnd.uniform(1.0, 1.7))
    for x, y in ((4, 8), (15, 9)):
        m.block(x - 5, y - 4, 0, x + 5, y + 3, 9, "fabric_oat", 3)
        m.bar((x, y, 9), (x, y, 11), 2, "fabric_oat2")
    return m


def build_lantern():
    """A timber post with a crossarm and two paper lanterns."""
    m = F.Model(26, 14, 54)
    m.block(-5, -5, 0, 5, 5, 4, "rock3", 1)
    m.block(-2, -2, 4, 2, 2, 50, "bark", 0.6)
    m.box(-2.4, -2.4, 20, 2.4, 2.4, 21, "copper")
    m.box(-11, -1, 46, 11, 1, 48, "wood_warm2")
    m.block(-3, -3, 50, 3, 3, 52, "copper", 1)
    for s in (-1, 1):
        m.bar((s * 9, 0, 46), (s * 9, 0, 42), 0.3, "dark")
        m.bar((s * 9, 0, 40), (s * 9, 0, 35), 3.2, "lamp_amber")
        for z in (35, 37.5, 40):
            m.bar((s * 9, 0, z), (s * 9, 0, z + 0.2), 3.5, "fire_yellow")
        m.bar((s * 9, 0, 42), (s * 9, 0, 43), 1.6, "orange2")
        m.bar((s * 9, 0, 32), (s * 9, 0, 33), 1.4, "orange2")
    return m


def build_string():
    """8 tiles of cable with bulbs, slung between two posts."""
    m = F.Model(130, 5, 16)
    m.soft = False
    m.sag((-64, 0, 14), (64, 0, 14), 9, 0.4, "dark", 28)
    for i in range(11):
        t = (i + 0.5) / 11
        x, z = -64 + 128 * t, 14 - 36 * t * (1 - t)
        m.bar((x, 0, z), (x, 0, z - 1.4), 0.6, "gunmetal")
        m.bar((x, 0, z - 2.4), (x, 0, z - 3), 1.3, ("lamp_amber", "lamp_white", "fire_yellow")[i % 3])
    return m


def build_side_wood():
    m = F.Model(10, 64, 18)
    m.soft = False
    m.box(-3, -32, 0, 3, 32, 12, "wood_warm2")
    for y in range(-32, 32, 5):
        m.box(-3.1, y, 0, 3.1, y + 0.5, 12, "bark2", only_solid=True)
    m.box(-4, -32, 12, 4, 32, 13.5, "copper")
    for y in (-32, -2, 28):
        m.box(-4, y, 0, 4, y + 4, 15, "bark")
        m.box(-2, y + 1, 15, 2, y + 3, 16.5, "lamp_amber")
    return m


MODELS = {
    "vx_fs_floor_suits": build_floor_suits, "vx_fs_floor_food": build_floor_food,
    "vx_fs_wall_plates": build_wall_plates, "vx_fs_window_suits": build_window_suits,
    "vx_fs_titan": build_titan, "vx_fs_titan_helm": build_titan_helm, "vx_fs_titan_chest_l": lambda: build_titan_half(-1), "vx_fs_titan_chest_r": lambda: build_titan_half(1),
    "vx_fs_titan_pad": build_titan_pad, "vx_fs_titan_greave": build_titan_greave,
    "vx_fs_scan": build_scan, "vx_fs_scan_ring": build_scan_ring, "vx_fs_mirror": build_mirror,
    "vx_fs_press": build_press, "vx_fs_press_head": build_press_head, "vx_fs_ram": build_ram, "vx_fs_ram_head": build_ram_head,
    "vx_fs_platerack": build_platerack, "vx_fs_fitbench": build_fitbench,
    "vx_fs_wall_food": lambda: _woodbay(0), "vx_fs_wall_food_v2": lambda: _woodbay(1),
    "vx_fs_casks": build_casks, "vx_fs_still": build_still, "vx_fs_larder": build_larder, "vx_fs_oven": build_oven,
    "vx_fs_belt_n": lambda: build_belt(False), "vx_fs_belt_s": lambda: build_belt(True),
    "vx_fs_hearth": build_hearth, "vx_fs_hood": build_hood, "vx_fs_spit": build_spit,
    "vx_fs_stool": build_stool, "vx_fs_dish": build_dish, "vx_fs_table": build_table, "vx_fs_tbench": build_tbench,
    "vx_fs_planter": build_planter, "vx_fs_herbs": build_herbs, "vx_fs_produce": build_produce,
    "vx_fs_lantern": build_lantern, "vx_fs_string": build_string, "vx_fs_side_wood": build_side_wood,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n == "vx_fs_" + a for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        m.book = "food"                                    # the f_ colours
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
