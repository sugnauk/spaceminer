"""Galaxy at Large REGIONAL BOOSTS: the stim and the throwable only one
region's shops sell (godot/src/onfoot/boosts.gd LOCAL). The ones sold
everywhere are in boosts.py.

Run from the repo root:
    python3 art/voxel/pipeline/boosts_regions.py [names...] [--fast]

  vx_boost_<key>       the item on its stand, its card and your belt
  vx_foot_nade_<key>   a throwable in flight
  vx_act_foam_<k>      a lump of the foam wall; vx_act_resin_<k>  a gob of resin

Each is a different object, not a new colour of the same one: an inhaler, a
syringe in its case, a boiler flask, a split pod, a gold flask and dice. The
side you see is -x, with +y on your left.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import food as F  # noqa: E402

F.use_grid(F.FOOD_GRID, food=False)
import voxlib as V  # noqa: E402
from actions import fine  # noqa: E402
from foot_combat import blank  # noqa: E402
from foot_combat import lever as spoon  # noqa: E402
from food import R, TH, X, Y, Z, ball, box, disc, put, rad, rod  # noqa: E402
from wreckage import fbm, points  # noqa: E402

RND = np.random.RandomState(5).rand(*X.shape)


def model():
    m = F.model()
    m.book = "food"                       # its warm lit colours, beside the common ones
    return m


def rbox(m, x0, y0, z0, x1, y1, z1, r, mat, **kw):
    """A box with every edge rounded by r."""
    dx = np.maximum(np.maximum(x0 + r - X, X - (x1 - r)), 0)
    dy = np.maximum(np.maximum(y0 + r - Y, Y - (y1 - r)), 0)
    dz = np.maximum(np.maximum(z0 + r - Z, Z - (z1 - r)), 0)
    put(m, dx * dx + dy * dy + dz * dz < r * r, mat, **kw)


def face(m, rows, y, z, mat, x=None, px=0.667):
    """Paint a small sign on whatever faces you, its top left at y, z."""
    solid = m.g != 0
    first = solid & ~np.concatenate([np.zeros_like(solid[:1]), solid[:-1]], 0)
    for r, row in enumerate(rows):
        for c, ch in enumerate(row):
            if ch != ".":
                s = first & (np.abs(Y - (y - (c + 0.5) * px)) < px / 2) & (np.abs(Z - (z - (r + 0.5) * px)) < px / 2)
                if x is not None:
                    s &= X < x
                put(m, s, mat)


def lever(m, z, r=2.4, mat="steel", down=6):
    """A grenade's neck, spoon and ring."""
    disc(m, 0, 0, r, z, z + 2.6, "gunmetal2")
    box(m, -1, -1.4, z + 2, 6.6, 1.4, z + 3.4, mat)
    box(m, 5.4, -1.4, z - down, 6.6, 1.4, z + 2.6, mat)
    d = np.hypot(Y + 4.6, Z - (z + 1.4))
    put(m, (np.abs(X) < 0.7) & (d < 2.8) & (d > 1.7), "brass", only_empty=True)


# ------------------------------------------------------------------ stims


def b_wind():
    """Second Wind (Frontier): a miner's blue inhaler, canister in the top,
    its cap lying beside it."""
    m = model()
    rbox(m, -3.4, -5.4, 0.6, 3.4, 2.6, 13.4, 1.6, "blue")
    rbox(m, -2.8, 0, 0.6, 2.8, 9.4, 6.2, 1.4, "blue")                 # the mouthpiece
    put(m, (Y > 8) & (Y < 9.6) & (np.abs(X) < 2.8) & (Z > 0.6) & (Z < 6.2) & (m.g != 0), "helix_white")
    box(m, -1.8, 8.4, 1.8, 1.8, 10, 5, "dark")
    box(m, -3.6, -5.6, 10.8, 3.6, 2.8, 12.2, "helix_white", only_solid=True)
    disc(m, 0, -1.4, 2.7, 13, 18.4, "steel")                          # the canister
    put(m, (rad(0, -1.4) < 2.7) & (Z > 15) & (Z < 16.4), "hazard", only_solid=True)
    disc(m, 0, -1.4, 2.1, 18.4, 19.4, "steel2")
    disc(m, 0, -1.4, 1.1, 19.4, 20.4, "white")
    face(m, ("..#..#..", ".##..##.", "###..###", "###..###", "###..###", "##....##"), 1.3, 9.6, "helix_white")    # lungs
    disc(m, -6.4, 6.4, 2.8, 0, 2.6, "helix_white2")                   # the cap
    disc(m, -6.4, 6.4, 1.9, 1.2, 2.7, "blue2")
    return m


def b_clearhead():
    """Clearhead (Concord): a syringe of clear blue in a white doctor's case,
    two spare ampoules under it."""
    m = model()
    rbox(m, -6.4, -10.4, 0, 5.4, 10.4, 4.6, 1, "white")
    box(m, -6.4, -10.4, 1.8, 5.4, 10.4, 2.6, "corv_gold", only_solid=True)
    box(m, -5.2, -9.2, 3.2, 4.2, 9.2, 5, None)
    box(m, -5.2, -9.2, 2.6, 4.2, 9.2, 3.3, "corv_navy")
    rbox(m, 4.6, -10.4, 3.4, 6.6, 10.4, 14.6, 0.9, "white")          # the lid, standing open
    box(m, 4.4, -9.2, 4.8, 5.4, 9.2, 13.4, "corv_navy2")
    face(m, ("....#####....", "..##.....##..", ".#...###...#.", "#...##.##...#", ".#...###...#.", "..##.....##..", "....#####...."), 4.4, 11.8, "helix_glow")    # a clear eye
    z, x = 6.6, -2.2                                                   # the syringe
    q = np.hypot(X - x, Z - z)
    put(m, (q < 2.8) & (Y > -4.4) & (Y < 5), "helix_white2")
    put(m, (q < 2.8) & (Y > -4) & (Y < 2.6), "helix_cyan")
    put(m, (q < 2.8) & (Y > -4) & (Y < 2.6) & (Z > z + 1.4) & (X < x), "helix_glow")
    for y in (-2.9, -1.1, 0.7):                                        # its scale
        put(m, (q < 2.9) & (Z < z + 0.8) & (Z > z - 1.6) & (np.abs(Y - y) < 0.4) & (X < x), "corv_navy")
    put(m, (q < 3.7) & (np.abs(Y - 5) < 0.6), "white")
    put(m, (q < 1.1) & (Y > 5) & (Y < 9.4), "helix_white2")
    put(m, (q < 2.8) & (Y > 9.2) & (Y < 10.4), "white")
    put(m, (q < 1.5) & (Y > -6) & (Y < -4.4), "corv_gold")
    put(m, (q < 0.7) & (Y > -10.8) & (Y < -6), "white")
    for y in (-4, 1):
        put(m, (np.hypot(X - 2.6, Z - 4.4) < 1.2) & (Y > y) & (Y < y + 4), "helix_cyan")
        put(m, (np.hypot(X - 2.6, Z - 4.4) < 1.2) & (Y > y + 3) & (Y < y + 4), "corv_gold")
    return m


def b_furnace():
    """Furnace (Rustbanner): a riveted iron boiler flask with coals behind
    its grate, a chimney and a pressure dial."""
    m = model()
    disc(m, 0, 0, 7.6, 0, 1.4, "gunmetal2")
    disc(m, 0, 0, 7, 1.4, 13, "war_red2")
    ball(m, 0, 0, 13, 7, "war_red2", h=3.6)
    put(m, (R < 7) & (R > 5) & (RND < 0.08) & (Z > 1.4) & (Z < 13), "rust", only_solid=True)
    for z in (2, 11):
        put(m, (R < 7.6) & (Z > z) & (Z < z + 1.4), "gunmetal")
        put(m, (R < 7.6) & (R > 7) & (Z > z) & (Z < z + 1.4) & (np.floor(TH * 14 / math.tau) % 2 == 0), "steel2")
    box(m, -8, -4.4, 3.8, -4, 4.4, 10.4, "gunmetal2")                  # the grate
    box(m, -8.4, -3.4, 4.6, -4.6, 3.4, 9.6, "fire_orange")
    put(m, (X > -8) & (X < -4.6) & (np.abs(Y) < 3.4) & (Z > 4.6) & (Z < 5.6 + RND * 2.6), "fire_yellow", only_solid=True)
    for y in (-2.4, 0, 2.4):
        box(m, -9, y - 0.4, 4, -7.6, y + 0.4, 10.2, "gunmetal2")
    disc(m, 2, -2.4, 2, 14, 20, "gunmetal")                            # the chimney, still hot
    disc(m, 2, -2.4, 2.7, 19, 20.4, "steel2")
    disc(m, 2, -2.4, 1.4, 18, 20.6, "ember")
    q = np.hypot(Y - 3.4, Z - 17)                                       # the dial
    rod(m, (-1, 3.4, 13), (-1, 3.4, 16), 0.8, "brass")
    put(m, (q < 2.8) & (X > -2.6) & (X < -0.6), "brass")
    put(m, (q < 2) & (X > -2.7) & (X < -1.8), "white")
    put(m, (X > -2.7) & (X < -1.8) & (np.abs((Y - 3.4) + (Z - 17)) < 0.7) & (Y < 3.6) & (q < 1.8), "war_red")
    for s in (-1, 1):                                                   # two lugs to hold it by
        d = np.hypot(np.abs(Y) - 7.4, Z - 7.4)
        put(m, (Y * s > 6.6) & (np.abs(X) < 0.9) & (d < 3) & (d > 1.8), "steel2", only_empty=True)
    return m


def b_moult():
    """Moult (Vharr): a pod split down the front, amber jelly in it with
    something curled up inside, and the stinger that gives you the dose."""
    m = model()
    k = np.sin(np.clip(Z / 17.0, 0, 1) * math.pi) ** 0.7
    q = np.hypot(X, Y) * 1.22
    inner = (q < 5.4 * k) & (Z > 1) & (Z < 17)
    put(m, inner, "f_honey")
    put(m, inner & (np.sin(Z * 1.5 + X) > 0.6), "f_yolk")
    put(m, inner & (np.hypot(Y + 0.4 - 1.4 * np.sin(Z * 0.7), 0) < 1.0) & (Z > 4.6) & (Z < 13), "f_toast")    # what is curled up in it
    put(m, inner & (np.abs(Y - 1.6) < 0.6) & (np.abs(Z - 12.6) < 0.7), "f_gloss")
    gape = 0.24 + 0.44 * np.sin(np.clip((Z - 1) / 16.0, 0, 1) * math.pi)
    a = np.abs(np.arctan2(Y, -X))
    shell = (q < 7.4 * k + 0.6) & (q > 5.3 * k) & (Z < 17.6) & (a > gape * 1.55)
    ridge = np.floor(Z / 2.0) % 2 == 0
    put(m, shell, "oru_plum2")
    put(m, shell & ridge & (q > 6.4 * k), "oru_plum")
    put(m, shell & (a < gape * 1.55 + 0.17), "ivory2")
    for y, z in ((3.4, 4), (-3.6, 6.4), (3.7, 9.6), (-3, 12.4)):       # strands across the split
        rod(m, (-4.6 * 0.8, y, z), (-4.4, y * -0.3, z + 0.5), 0.55, "f_honey")
    disc(m, 0, 0, 5.6, 0, 1.4, "umbra_black2")                          # a foot of black shell
    disc(m, 0, 0, 3.6, 1.2, 2.6, "oru_plum2")
    rod(m, (0, 0, 16.6), (0, 0, 18.2), 1.9, "umbra_black2")
    rod(m, (0, 0, 18), (-0.6, 0, 21.8), 0.8, "white")
    return m


DIE = {1: ((0, 0),), 2: ((-1, 1), (1, -1)), 3: ((-1, 1), (0, 0), (1, -1)), 5: ((-1, -1), (-1, 1), (0, 0), (1, -1), (1, 1)), 6: ((-1, -1), (-1, 0), (-1, 1), (1, -1), (1, 0), (1, 1))}


def die(m, x, y, z, front, top):
    s = 2.667
    rbox(m, x - s, y - s, z, x + s, y + s, z + 2 * s, 0.8, "f_rice")
    for a, b in DIE[front]:
        put(m, (X < x) & (np.abs(Y - y - a * 1.667) < 0.5) & (np.abs(Z - z - s - b * 1.667) < 0.5) & (m.g == V.M["f_rice"]) & (X < x - s + 0.8), "war_red")
    for a, b in DIE[top]:
        put(m, (np.abs(Y - y - a * 1.667) < 0.5) & (np.abs(X - x - b * 1.667) < 0.5) & (Z > z + 2 * s - 0.8) & (Z < z + 2 * s), "war_red", only_solid=True)


def b_streak():
    """Lucky Streak (free ports): a gold hip flask with a four-leaf clover on
    it, and a pair of dice."""
    m = model()
    rbox(m, -1.4, -6.4, 0, 4.6, 5, 14.6, 1.8, "gold")
    put(m, (Z < 1.3) & (m.g != 0), "gold2")
    put(m, (Z > 12) & (Z < 13.2) & (m.g != 0), "gold2")
    for s, t in ((1, 1), (1, -1), (-1, 1), (-1, -1)):                  # clover, raised
        q = np.hypot(Y + 0.7 - s * 1.7, Z - 8.4 - t * 1.7)
        put(m, (q < 1.85) & (X > -2.2) & (X < 0), "f_herb")
        put(m, (q < 0.7) & (X > -2.2) & (X < -1.4), "f_herb2")
    rod(m, (-1.6, -0.7, 8), (-1.6, 0.6, 4), 0.55, "f_herb2")
    disc(m, 1.6, -0.7, 2, 14.4, 16.4, "gold2")
    disc(m, 1.6, -0.7, 2.7, 16.2, 19.6, "f_berry2")                    # the stopper
    put(m, (rad(1.6, -0.7) < 2.7) & (Z > 17.4) & (Z < 18.2), "gold", only_solid=True)
    die(m, -5.667, 6.333, 0, 5, 3)
    die(m, -7, -4.333, 0, 3, 5)
    return m


# ------------------------------------------------------------- throwables


def hexa(r):
    a = np.maximum(np.abs(Y), np.abs(Y) * 0.5 + np.abs(X) * 0.866)
    return a < r


def b_flash():
    """The flash charge (Frontier): a steel tube full of holes, white hot
    inside, between two hexagon caps."""
    m = model()
    disc(m, 0, 0, 3.6, 2, 14, "fire_white")
    q = (R < 4.8) & (R > 3.4) & (Z > 2) & (Z < 14)
    put(m, q, "white")
    for i, z in enumerate((4.7, 8, 11.3)):
        t = (TH * 5 / math.tau + (i % 2) * 0.5) % 1.0 - 0.5
        put(m, q & (np.hypot(t * math.tau / 5 * 4.4, Z - z) < 1.5), None)
    put(m, hexa(6) & (Z < 2.4), "gunmetal")
    put(m, hexa(6) & (Z > 13.6) & (Z < 16), "gunmetal")
    put(m, hexa(5) & (Z > 15.4) & (Z < 16), "hazard")
    put(m, hexa(6.01) & ~hexa(5.2) & (Z > 1) & (Z < 1.8), "hazard")
    put(m, hexa(6.01) & ~hexa(5.2) & (Z > 14.4) & (Z < 15.2), "hazard")
    lever(m, 16, down=7)
    return m


def b_foam():
    """The foam wall (Concord): a white and navy can with the foam already
    swelling out of its nozzle."""
    m = model()
    rbox(m, -5.4, -5.4, 0, 5.4, 5.4, 13, 0.6, None)
    disc(m, 0, 0, 5.8, 0, 12, "white")
    disc(m, 0, 0, 6.2, 0, 1.4, "corv_navy")
    put(m, (R < 5.8) & (Z > 3) & (Z < 10), "corv_navy", only_solid=True)
    put(m, (R < 5.8) & (((Z > 2.4) & (Z < 3.1)) | ((Z > 10) & (Z < 10.7))), "corv_gold", only_solid=True)
    face(m, ("#######", "#######", "#######", ".#####.", ".#####.", "..###..", "...#..."), 2.3, 9.1, "white")      # a shield
    ball(m, 0, 0, 12, 5.6, "steel2", h=2.4)
    puffs = ((0, 0, 15, 3.6), (-3.4, 2.6, 14.6, 3.2), (-2.6, -3, 14.8, 3), (2.4, 2.8, 15, 3), (2, -3, 15.4, 2.8), (-0.4, 0.4, 18, 3), (-5.4, 4, 11.6, 2.2), (-5.8, 4.4, 8.8, 1.7), (-1, 5.6, 13.4, 2.2))
    for i, (x, y, z, r) in enumerate(puffs):
        ball(m, x, y, z, r, "f_rice" if i % 2 else "f_gloss")
        put(m, (((X - x) ** 2 + (Y - y) ** 2 + (Z - z) ** 2) < r * r) & (Z < z - r * 0.45), "helix_white2", only_solid=True)
    return m


def b_nail():
    """The nail bomb (Rustbanner): a tin packed with nails, taped twice, a
    lit fuse in the lid."""
    m = model()
    disc(m, 0, 0, 5.4, 0.6, 14, "rust")
    put(m, (R < 5.4) & (np.floor(Z / 1.334) % 2 == 0) & (Z > 0.6), "rusty", only_solid=True)
    disc(m, 0, 0, 5.9, 0, 1.3, "steel2")
    disc(m, 0, 0, 5.9, 13.4, 14.8, "steel2")
    for row, z in enumerate((3, 7.4, 11.6)):                            # long nails driven out through the sides
        for i in range(7):
            t = (i + row * 0.5) * math.tau / 7 + 0.2
            c, q = math.cos(t), math.sin(t)
            rise = (-0.5, 0, 0.5)[row]
            rod(m, (4 * c, 4 * q, z), (9.6 * c, 9.6 * q, z + rise * 3), 0.6, "white")
            if (i + row) % 2:                                          # every other one head out
                ball(m, 9.8 * c, 9.8 * q, z + rise * 3, 1.35, "steel", h=1.35)
    for i in range(6):                                                  # and more on top, packed in heads up
        t = i * math.tau / 6 + 0.5
        disc(m, 3.4 * math.cos(t), 3.4 * math.sin(t), 1.2, 14.6, 16, "steel")
    for z in (4.2, 9):
        put(m, (R < 5.9) & (Z > z) & (Z < z + 1.8), "war_red")
    pts = [(0, 0, 14.6), (0, 1, 16.4), (-0.6, 2.8, 17.6), (-1.2, 4.6, 17.8)]
    for a, b in zip(pts, pts[1:]):
        rod(m, a, b, 0.7, "fabric_oat")
    ball(m, -1.4, 5.4, 18, 1.4, "fire_yellow")
    for d in ((0, 2.4, 0.8), (0, 1, 2.4), (-1.6, 1.6, -1.2), (0, -0.8, 2)):
        rod(m, (-1.4, 5.4, 18), (-1.4 + d[0], 5.4 + d[1], 18 + d[2]), 0.45, "fire_orange", only_empty=True)
    return m


def b_resin():
    """The resin trap (Vharr): a fat amber sac gripped by black claws,
    already dripping into a puddle."""
    m = model()
    wob = 1 + 0.12 * np.sin(TH * 5 + 1) + 0.06 * np.sin(TH * 9)
    put(m, (R < 9.6 * wob) & (Z < 0.8), "f_honey")
    put(m, (R < 7.6 * wob) & (Z > 0.6) & (Z < 1.5), "f_broth")
    ball(m, 0, 0, 9, 6.4, "f_honey", h=7)
    q = ((X / 6.4) ** 2 + (Y / 6.4) ** 2 + ((Z - 9) / 7) ** 2)
    put(m, (q < 1) & (Z < 6.4 + np.sin(TH * 4)), "f_broth")
    put(m, (q < 1) & (RND < 0.05), "f_yolk")
    ball(m, -4.2, 2.6, 12.2, 1.3, "f_gloss", only_solid=True)
    put(m, (np.hypot(Y + 1.6, Z - 8) < 1.6) & (X < -4) & (q < 1), "f_toast")         # a beetle, stuck
    for i in range(5):
        t = 0.62 + i * math.tau / 5
        c, s = math.cos(t), math.sin(t)
        pts = [(8.4 * c, 8.4 * s, 0.4), (7.6 * c, 7.6 * s, 6), (6.8 * c, 6.8 * s, 11.4), (3.6 * c, 3.6 * s, 16), (1.4 * c, 1.4 * s, 17.4)]
        for j, (a, b) in enumerate(zip(pts, pts[1:])):
            rod(m, a, b, (1.2, 1.25, 1.1, 0.7)[j], "umbra_black2" if j % 2 else "oru_plum2")
    for y, z, x in ((3.6, 3.4, -5.8), (-4.4, 2.6, -5.4), (0.2, 2.4, -6.2)):
        rod(m, (x, y, 7), (x - 0.4, y, z), 0.7, "f_honey")
        ball(m, x - 0.4, y, z, 1.05, "f_yolk")
    return m


def b_decoy():
    """The decoy (free ports): a gold-rimmed puck throwing up a little you
    made of light, gun and all."""
    m = model()
    disc(m, 0, 0, 8.4, 0, 1.4, "gunmetal2")
    disc(m, 0, 0, 7.8, 1.4, 3.2, "gunmetal")
    put(m, (R < 8.4) & (R > 7) & (Z > 2) & (Z < 3.3), "gold")
    disc(m, 0, 0, 5, 3, 3.8, "neon_cyan2")
    disc(m, 0, 0, 3, 3, 3.9, "helix_glow")
    for k in range(4):
        t = math.pi / 4 + k * math.pi / 2
        disc(m, 6 * math.cos(t), 6 * math.sin(t), 0.9, 3, 4, "neon_red")
    c = "neon_cyan"
    for s in (-1, 1):                                                   # facing you, feet apart
        box(m, -0.9, s * 1.7 - 0.9, 5, 0.9, s * 1.7 + 0.9, 10, c)
    rbox(m, -1.4, -2.7, 9.6, 1.4, 2.7, 15.2, 0.6, c)
    box(m, -1.1, 2.6, 11, 1.1, 4.1, 15, c)
    box(m, -1.1, -4.1, 11, 1.1, -2.6, 15, c)
    rbox(m, -1.8, -1.8, 15.6, 1.8, 1.8, 19.8, 0.8, c)
    box(m, -2.2, -1.3, 17.2, -1.2, 1.3, 18.4, "helix_white")            # its visor
    box(m, -3.2, -4, 11.4, -1.4, 4.4, 12.8, "helix_white")              # a rifle across the chest
    box(m, -3.2, -3.4, 10, -1.6, -2, 11.6, "helix_white")
    put(m, (m.g == V.M[c]) & (np.floor(Z * 1.5) % 3 == 0), "neon_cyan2")
    for k in range(12):                                                 # the cone of light it stands in
        t = k * math.tau / 12
        rod(m, (4 * math.cos(t), 4 * math.sin(t), 4), (6 * math.cos(t), 6 * math.sin(t), 6 + (k % 3) * 1.3), 0.4, "neon_cyan2", only_empty=True)
    return m


# the throwables in the air, small (foot_combat.py)


def fly_flash():
    m, X, Y, Z, r, a = blank()
    hx = np.maximum(np.abs(Y), np.abs(Y) * 0.5 + np.abs(X) * 0.866)
    m.cylinder((0, 0, 0), 1.6, 5.5, "z", "white")
    for i, z in enumerate((1.75, 2.75, 3.75)):
        m.fill((r < 1.7) & (r > 0.8) & (np.abs(Z - z) < 0.3) & (np.mod(a * 4 + 0.5 * (i % 2), 1) < 0.45), "fire_white", only_solid=True)
    for z in (0, 4.5):
        m.fill((hx < 2.3) & (Z > z) & (Z < z + 1), "gunmetal")
        m.fill((hx < 2.3) & (hx > 1.7) & (Z > z + 0.5) & (Z < z + 1), "hazard")
    spoon(m, 5.5)
    return m


def fly_foam():
    m, X, Y, Z, r, a = blank()
    m.cylinder((0, 0, 0), 2, 4.5, "z", "white")
    m.fill((r < 2.1) & (Z > 1) & (Z < 3.5), "corv_navy", only_solid=True)
    m.fill((r < 2.1) & (np.abs(Z - 3.75) < 0.3), "corv_gold", only_solid=True)
    m.fill((r < 2.1) & (np.abs(np.mod(a * 2 + 0.5, 1) - 0.5) < 0.12) & (Z > 1.5) & (Z < 3), "white", only_solid=True)
    m.cylinder((0, 0, 4.5), 1.4, 0.5, "z", "steel2")
    for x, y, z, q in ((0, 0, 5.8, 1.4), (1.2, 0.8, 5.2, 1), (-1, -0.9, 5.3, 1)):
        m.ellipsoid((x, y, z), (q, q, q), "helix_white")
    return m


def fly_nail():
    m, X, Y, Z, r, a = blank()
    m.cylinder((0, 0, 0), 1.9, 5, "z", "rusty")
    m.fill((r < 2) & (np.abs(np.mod(Z, 1.5) - 0.75) < 0.3), "rust", only_solid=True)
    m.fill((r < 2) & (Z > 2) & (Z < 3), "war_red", only_solid=True)
    for row, z in enumerate((1.25, 3.75)):
        for k in range(5):
            t = (k + row * 0.5) * math.tau / 5
            m.bar((math.cos(t) * 1.6, math.sin(t) * 1.6, z), (math.cos(t) * 2.8, math.sin(t) * 2.8, z), 0.36, "white")
    m.cylinder((0, 0, 4.5), 2.1, 0.5, "z", "steel2")
    m.bar((0, 0, 5), (0.8, 0, 6.2), 0.36, "fabric_oat")
    m.dot(1, 0, 6.6, "fire_yellow", 0.6)
    return m


def fly_resin():
    m, X, Y, Z, r, a = blank()
    m.ellipsoid((0, 0, 3), (2.1, 2.1, 2.7), "gold")
    m.fill((r < 2.2) & (Z < 2.2 + np.sin(a * 4 * math.tau) * 0.4), "ochre2", only_solid=True)
    m.dot(-0.9, -1.4, 4, "ivory", 0.5)
    for k in range(4):
        c, s = math.cos((k + 0.5) * math.tau / 4), math.sin((k + 0.5) * math.tau / 4)
        m.bar((c * 1.6, s * 1.6, 0.4), (c * 2.4, s * 2.4, 2.6), 0.5, "umbra_black2")
        m.bar((c * 2.4, s * 2.4, 2.6), (c * 0.8, s * 0.8, 5.8), 0.45, "oru_plum2")
    return m


def fly_decoy():
    """The puck, which also stands on the ground while your double is up."""
    m, X, Y, Z, r, a = blank()
    m.cylinder((0, 0, 0), 2.9, 0.5, "z", "gunmetal2")
    m.cylinder((0, 0, 0.5), 2.6, 1, "z", "gunmetal")
    m.fill((r < 2.7) & (r > 2.05) & (Z > 1) & (Z < 1.5), "gold", only_solid=True)
    m.fill((r < 2.7) & (r > 2.05) & (np.mod(a * 4 + 0.5, 1) < 0.25) & (Z > 1) & (Z < 1.5), "neon_red", only_solid=True)
    m.cylinder((0, 0, 1.5), 1.6, 0.5, "z", "neon_cyan2")
    m.cylinder((0, 0, 1.5), 0.9, 1, "z", "neon_cyan")
    return m


def foam(k):
    """A lump of the foam wall, set hard: swollen bubbles piled up."""
    m = fine(44, 40, 52)
    x, y, z = np.broadcast_arrays(*m._grid())
    rng = np.random.default_rng(30 + k)
    for i in range(26):
        u = i / 26.0
        r = rng.uniform(6.5, 9.5) * (1.1 - 0.35 * u)
        a, d = rng.uniform(0, math.tau), rng.uniform(0, 11) * (1.1 - 0.5 * u)
        c = (d * math.cos(a), d * 0.8 * math.sin(a), 4 + u * 36)
        q = np.sqrt((x - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2)
        m.fill(q < r, ("white", "helix_white", "white")[i % 3])
        m.fill((q < r) & (z < c[2] - r * 0.55), "steel2")
    return m


def resin(k):
    """A gob of the resin sheet: they run together into one, and keep to the
    floor. Thick at the rim, with strings standing up out of it."""
    m = fine(68, 68, 18)
    m.book = "food"
    x, y, z = np.broadcast_arrays(*m._grid())
    p = points(m)
    n = fbm(p * np.array([1, 1, 0]) / 9.0 + 40 + 9 * k, 41 + k, 3)
    r = np.hypot(x, y) / (24 + 22 * (n - 0.35))
    m.fill((z < 1) & (r < 1), "neon_amber2")
    m.fill((z < 1) & (r < 0.9) & (n > 0.6), "f_honey")
    rng = np.random.default_rng(8 + k)
    for i in range(6):
        a, d = rng.uniform(0, math.tau), rng.uniform(2, 20)
        c = np.hypot(x - d * math.cos(a), y - d * math.sin(a))
        h = rng.uniform(5, 16)
        m.fill((c < 5.0 * (1 - z / h) ** 2 + 0.7) & (z < h) & (r < 1), "f_honey" if i % 3 else "f_yolk")
    return m


MODELS = {"vx_boost_" + k[2:]: (lambda k=k, f=f: F._finish(f(), k)) for k, f in list(globals().items()) if k.startswith("b_")}
MODELS.update({"vx_foot_nade_" + k[4:]: f for k, f in list(globals().items()) if k.startswith("fly_")})

MODELS["vx_act_foam_0"] = lambda: foam(0)
MODELS["vx_act_foam_1"] = lambda: foam(1)
MODELS["vx_act_resin_0"] = lambda: resin(0)
MODELS["vx_act_resin_1"] = lambda: resin(1)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
