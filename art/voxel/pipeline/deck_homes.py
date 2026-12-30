"""Galaxy at Large: what stands between the landmarks on the stations' decks,
in half-size blocks: storeys of housing with their roofs, the street trams with
their tracks and stops, the arch of Concord Prime's tube, and that tube from
space. Laid by stations/station_deck.gd (_house, _add_tram), tube_deck.gd and
exchange_dock.gd. The landmarks themselves are deck_marks.py.

Run from the repo root:
    python3 art/voxel/pipeline/deck_homes.py [names...] [--fast]

World voxels as in interior.py (16 to a floor tile, x = east, +y = NORTH,
z = up), kept in cells of half a voxel (finer.py), in the hall kits' five looks
(depth.py STYLES). Lamps are the soft neons (HOT), which stay their colour
where the old lamp tones burnt out white.

| Model | Size | What |
|---|---|---|
| vx_sm_house, _v2.._v6 | 16x6x32 | a storey of housing, a tile wide: door, window, balcony, blank plate, arcade, sign |
| vx_sm_roof, _v2.._v5 | 16x16x15 | housing roof, a tile: bare, air plant, garden, skylight, tank |
| vx_sm_parapet | 16x4x7 | its edge |
| vx_sm_top, _v2.._v5 | 16x16 | sheet roof, a tile: plain, or with one thing on it (Kepler, tube_yards.gd) |
| vx_sm_eave, vx_sm_eavecorner | 16x16 | its sloping edge and corner; these and the top also in _white, _clan, _gilt |
| vx_sm_lip | 16x4 | the low edge of a flat one |
| vx_sm_tram_l, _r | 79x38x46 each | street tram, faces +x, hollow, doorways open; its rear and front half |
| vx_sm_tramdoor | 10x4x28 | one leaf of its doors |
| vx_sm_rail | 16x44x3 | its track, let into the paving |
| vx_sm_railend | 44x46x22 | the end of a track: round kerb and buffer, track to -x |
| vx_sm_stop, vx_sm_stopend, vx_sm_stopendw | 16x26x4 | a tile of platform, track to +y; its east and west ends |
| vx_sm_stoppost | 22x8x58 | the stop's sign |
| vx_sm_arch | 9x110x64 | a ring of the tube over two tracks, which run along x |
| vx_sm_loop, vx_sm_train | 20x14x9, 18x7x7 | the tube and a car of its trains, from space |

The tram's halves reach one voxel past the middle each: stations/carriage.gd
put_car() draws the southern one over the other, or you look into its open end.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from deck_marks import LEAFY, M, TAU, cyl_y, drum, hazard, leaf_on, model  # noqa: E402
from depth import STYLES, name_seed  # noqa: E402

HOT = {"lamp_amber": "neon_amber", "furnace": "fire_orange", "red_glow": "neon_red", "oru_glow": "oru_glow"}
DIM = {"window_dim": "neon_amber2", "ember": "fire_deep", "red_glow_dim": "neon_red2", "oru_glow2": "oru_glow2"}
PAINT = {"": "opt_yellow2", "white": "ivory2", "clan": "olive", "hive": "red2", "gilt": "teal2"}
SEAT = {"white": "fabric_oat2", "clan": "war_red2"}


def style(st):
    s = dict(STYLES[st])
    s["hot"], s["soft"] = HOT[s["glow"]], DIM[s["dim"]]
    return s


# ================================================================== housing


def window(m, s, x0, x1, z0, z1, lit, rnd, curtain=None):
    """A framed pane set back in the wall, its sill, sometimes a curtain."""
    m.box(x0 - 0.5, -1.5, z0 - 0.5, x1 + 0.5, 0, z1 + 0.5, s["trim"])
    m.box(x0, -1.5, z0, x1, 0, z1, 0)
    m.box(x0, -0.5, z0, x1, 0, z1, lit)
    c = (x0 + x1) / 2
    m.box(c - 0.25, -1, z0, c + 0.25, 0, z1, s["dark"])
    m.box(x0, -1, z1 - 2, x1, 0, z1 - 1.5, s["dark"])
    if curtain:
        w = (x1 - x0) * 0.24
        for a, b in ((x0, x0 + w), (x1 - w, x1)):
            m.box(a, -0.9, z0, b, 0, z1, curtain)
            m.box((a + b) / 2, -0.9, z0, (a + b) / 2 + 0.5, 0, z1, s["dark"])
    m.box(x0 - 1, -2.2, z0 - 1, x1 + 1, 0, z0 - 0.5, s["trim"])


def build_house(st, v):
    s = style(st)
    m = model(16, 6, 32)
    m.soft = False
    rnd = random.Random(name_seed(st) + v)
    m.box(-8, -1, 0, 8, 3, 30, s["body"])
    for z in (8.5, 23):                                      # cladding: a joint at a third of each floor
        m.box(-8, -1, z, 8, -0.5, z + 0.5, s["dark"])
    m.box(-8, -1.5, 0, 8, 3, 1.5, s["dark"])
    m.box(-8, -2, 14.5, 8, 3, 16, s["trim"])                 # the floor line
    m.box(-8, -1.5, 14, 8, 0, 14.5, s["dark"])
    m.box(-8, -2, 29, 8, 3, 31, s["trim"])
    m.box(-8, -1.5, 28.5, 8, 0, 29, s["dark"])
    m.box(-8, -1, 1.5, -7.5, -0.5, 29, s["dark"])
    for z in (4, 12, 19, 27):
        m.box(-7, -1.3, z, -6.5, -0.9, z + 0.5, s["trim"])
        m.box(6.5, -1.3, z, 7, -0.9, z + 0.5, s["trim"])
    lit, cloth = s["dim"], {"": "fabric_rust", "white": "fabric_sage", "clan": "war_red2", "gilt": "corv_navy2"}.get(st, "red_dark")
    if v == 0:                                               # a front door and a lit room over it
        m.box(-4.5, -1.5, 1, 4.5, 0, 13, s["trim"])
        m.box(-3.5, -1.5, 1, 3.5, 0, 12, 0)
        c = {"white": "st_teal", "gilt": "corv_navy2", "hive": "red_dark"}.get(st, "rusty")
        m.box(-3.5, -0.5, 1, 3.5, 0, 12, c)
        for x in (-2.8, 0.4):
            for z in (2, 6.5):
                m.box(x, -0.9, z, x + 2.4, -0.4, z + 3.5, s["dark"])
        m.box(-0.2, -0.9, 1, 0.2, 0, 12, "soot")
        m.box(2.6, -1, 6, 3.1, -0.4, 7, "brass")
        m.box(-5.5, -3, 12.8, 5.5, -0.5, 13.5, s["trim"])     # a hood with a light under it
        m.box(-3, -2.5, 12.3, 3, -1.5, 12.8, s["hot"])
        m.box(5.2, -1.5, 6, 6.2, -0.8, 8, s["dark"])
        m.box(5.5, -1.8, 7, 6, -1.2, 7.5, s["hot"])
        m.box(-4.5, -2.5, 0, 4.5, -1, 0.8, "rock2")
        window(m, s, -4.5, 4.5, 19, 26, lit, rnd, cloth)
    elif v == 1:                                             # shutters, a flower box
        window(m, s, -4, 4, 4.5, 11.5, "glass", rnd)
        for z in np.arange(4.5, 9, 1.0):
            m.box(-4, -1, z, 4, -0.4, z + 0.5, s["trim"])
        window(m, s, -4, 4, 20, 27, lit, rnd)
        for a in (-6.8, 4.8):
            m.box(a, -1.6, 19.5, a + 2, -0.9, 27.5, cloth)
            for z in np.arange(20, 27, 1.0):
                m.box(a + 0.4, -1.7, z, a + 1.6, -1.3, z + 0.4, s["dark"])
        m.box(-5, -3, 17, 5, -1, 18.8, "wood_warm2" if st not in ("clan", "hive") else s["dark"])
        for x in np.arange(-4.4, 4.6, 1.1):
            if st in ("clan", "hive"):
                m.dot(x, -2, 19, s["trim"], 0.6)
            else:
                leaf_on(m, x, -2, 18.6, rnd.uniform(math.pi, TAU), 1.4, LEAFY[int(x * 10) % 3], 0.6, 0.6)
                m.dot(x, -2, 19.6 + rnd.random(), "fabric_oat" if rnd.random() < 0.5 else cloth, 0.5)
    elif v == 3:                                             # blank plate: pipes, a vent, a cable tray
        for a, b in ((2.5, 13.5), (17, 28)):
            m.box(-7, -1.5, a, 7.5, -1, b, s["body"])
            m.box(-7, -1.5, a, 7.5, -1, a + 0.5, s["trim"])
        for x, r1, c in ((-5, 1.0, "copper" if st != "hive" else "umbra_violet"), (-2.6, 0.7, "pipe" if st != "hive" else "red_dark")):
            m.bar((x, -2, 0), (x, -2, 32), r1, c)
            for z in (6, 21):
                m.box(x - r1 - 0.4, -3, z, x + r1 + 0.4, -1, z + 1, s["dark"])
        m.box(1, -2.5, 18, 7, -1, 25, s["dark"])
        for z in np.arange(18.8, 24.6, 1.2):
            m.box(1.5, -2.9, z, 6.5, -2, z + 0.6, s["trim"])
        m.box(1.5, -2.2, 5, 5.5, -1, 11, s["trim"])          # a meter box
        m.box(2, -2.5, 5.5, 5, -2, 10.5, s["dark"])
        m.box(2.6, -2.8, 8.5, 4.4, -2.2, 9.5, s["soft"])
        m.bar((3.5, -1.8, 0), (3.5, -1.8, 5), 0.4, "war_gun2")
        m.bar((4, -1.8, 11), (4, -1.8, 18), 0.4, "war_gun2")
    elif v == 4:                                             # an arcade: tall glass, a striped awning
        m.box(-7.5, -1.5, 1, 7.5, 0, 21, s["trim"])
        m.box(-7, -1.5, 1.5, 7, 0, 20.5, 0)
        m.box(-7, -0.5, 1.5, 7, 0, 20.5, lit)
        for x in (-7, -2.5, 2, 6.5):
            m.box(x, -1.2, 1.5, x + 0.5, 0, 20.5, s["dark"])
        m.box(-7, -1.2, 13, 7, 0, 13.5, s["dark"])
        m.box(-7, -0.9, 1.5, 7, 0, 4, s["dark"])             # a shelf of goods, two people behind it
        for x in np.arange(-6.4, 6.6, 1.3):
            m.box(x, -1, 4, x + 0.8, -0.4, 4.6 + rnd.randint(1, 3) * 0.5, rnd.choice((cloth, s["trim"], "copper", s["dark"])))
        for x, h in ((-4.8, 11), (3.6, 10)):
            m.box(x - 1, -0.7, 4, x + 1, 0, h - 1.5, "war_gun2")
            m.box(x - 0.6, -0.7, h - 1.5, x + 0.6, 0, h, "war_gun2")
        a = {"": "ochre2", "white": "st_teal", "clan": "banner", "hive": "red_dark", "gilt": "corv_navy2"}.get(st, "teal2")
        for k in range(16):
            x = -8 + k
            for q in range(6):
                m.box(x, -3 + q * 0.4, 21 + q * 0.5, x + 1, 0, 21.5 + q * 0.5, a if k // 2 % 2 else "fabric_oat2")
            m.box(x, -3, 20.3 if k % 2 else 20.6, x + 1, -2.5, 21, a if k // 2 % 2 else "fabric_oat2")
    elif v == 5:                                             # a sign two rooms high, one tile of it
        m.box(-7.5, -3, 3, 7.5, -1, 28, s["trim"])
        m.box(-7, -3, 3.5, 7, -2.5, 27.5, "soot")
        for x in (-4, 0, 4):
            for z in (6, 12, 18, 23.5):                      # tubes bent to letters nobody can read from here
                k = rnd.randrange(5)
                c = s["hot"] if rnd.random() < 0.7 else s["soft"]
                parts = ((0, 0, 3, 0), (0, 3, 3, 3), (0, 0, 0, 3), (3, 0, 3, 3), (0, 1.5, 3, 1.5))
                for i, (a, b, d, e) in enumerate(parts):
                    if i != k and (i != (k + 2) % 5 or z > 15):
                        m.box(x - 1.5 + a, -3, z + b, x - 1 + d, -2.5, z + b + max(0.5, e - b + 0.5), c)
        for z in (3.5, 27):
            m.box(-7, -3, z, 7, -2.4, z + 0.5, s["soft"])
    else:                                                    # a balcony, a pipe, washing on a line
        window(m, s, -4.5, 2.5, 18.5, 27, lit, rnd, cloth)
        m.box(-6.5, -3, 16, 5, 0, 17, s["trim"])
        for x in np.arange(-6.3, 5, 1.6):
            m.box(x, -3, 17, x + 0.5, -2.5, 21, s["dark"])
        m.box(-6.5, -3, 21, 5, -2.4, 21.5, s["trim"])
        m.bar((6.2, -1.6, 0), (6.2, -1.6, 32), 0.7, "copper" if st != "hive" else "umbra_violet")
        for z in (3, 17.5, 27):
            m.box(5.2, -2.3, z, 7.2, -1, z + 0.7, s["dark"])
        window(m, s, -5, 3, 3.5, 9, "glass", rnd)
        m.bar((-7, -2.5, 13.5), (5, -2.5, 13.2), 0.35, "war_gun2")
        for x, w, c, h in ((-6, 2.2, "fabric_rust", 3.5), (-3, 1.5, "fabric_oat", 2.6), (-1, 2.4, "fabric_sage", 3.8), (2.2, 1.6, "fabric_oat2", 2.8)):
            m.box(x, -2.7, 13.3 - h, x + w, -2.2, 13.3, c)
            m.box(x + w - 0.5, -2.7, 13.3 - h, x + w, -2.2, 12.6, s["dark"] if c == "fabric_oat2" else c)
    return m


# what the houses are roofed with: sheet, its seams, its light edge
SHEET = {"": ("deck", "deck2", "hdeck3"), "white": ("deck2", "floor3", "hdeck"), "clan": ("opt_iron2", "soot", "opt_iron"), "gilt": ("atlas_green2", "pine2", "atlas_green")}


def build_top(st, v):
    """A house's own roof, darker than the ground it stands on."""
    return build_roof(st, v, SHEET[st])


def build_eave(st, corner):
    """The edge of that roof, sloping down to the south (a corner: to the west
    as well). It hangs two voxels over the wall."""
    a, seam, light = SHEET[st]
    s = style(st)
    m = model(20, 20, 8)
    m.soft = False
    X, Y, Z = m._grid()
    on = (X < 8) & (Y < 8) & (X > (-10 if corner else -8))
    rise = np.minimum(X, Y) if corner else Y                # which way is down
    h = 1 + (rise + 10) / 18 * 5.5
    m.fill(on & (Z < h) & (Z > h - 2.5), a)
    run = np.where(Y < X, X, Y) if corner else X
    m.fill(on & (Z < h) & (Z > h - 1) & (np.abs(np.mod(run, 4) - 0.25) < 0.25), seam)
    m.fill(on & (Z < h) & (Z > h - 1) & (rise < -9), light)      # the gutter
    if corner:
        m.fill(on & (Z < h + 0.5) & (Z > h - 1) & (np.abs(X - Y) < 0.6), light)
    return m


def build_lip(st):
    """A low edge for a flat roof."""
    a, _seam, light = SHEET[st]
    m = model(16, 4, 3)
    m.soft = False
    m.box(-8, -2, 0, 8, 0.5, 1, a)
    m.box(-8, -2, 0.5, 8, -0.5, 1, light)
    return m


def build_roof(st, v, sheet=None):
    s = style(st)
    if sheet:
        s["joint"] = sheet[1]
    m = model(16, 16, 15)
    m.soft = False
    rnd = random.Random(name_seed(st) + v * 7)
    slab = sheet[0] if sheet else s["slab"][0] if st != "white" else "rock3"
    m.box(-8, -8, 0, 8, 8, 2, slab)
    X, Y, Z = m._grid()                                      # sheets of roofing, lapped
    m.box(-8, -8, 1.5, 8, -7.5, 2, s["joint"])
    m.box(-8, -8, 1.5, -7.5, 8, 2, s["joint"])
    for x in (-4, 0, 4):
        m.box(x, -7.5, 1.5, x + 0.5, 8, 2, s["joint"])
    for x in (-7, -3, 1, 5):
        for y in (-7, 7):
            m.box(x, y, 1.5, x + 0.5, y + 0.5, 2, s["joint"])
    if v == 1:                                               # an air plant: a fan under its guard
        m.block(-6.5, -6, 2, 6.5, 6, 9, s["body"], r=0.7, top=s["trim"])
        for z in np.arange(3.2, 7.8, 1.0):
            m.box(-5.5, -6.5, z, 2.5, -5.5, z + 0.5, s["dark"])
        m.box(3.4, -6.4, 3.5, 5.6, -5.5, 7.5, s["trim"])
        m.box(4, -6.7, 6, 5, -6, 6.5, s["hot"])
        drum(m, -1, 0, 8.5, 10, 4.8, s["trim"], 4.1)
        drum(m, -1, 0, 7.5, 9.5, 4.1, "soot")
        for k in range(5):
            a = k * TAU / 5
            m.bar((-1, 0, 8.7), (-1 + math.cos(a) * 3.8, math.sin(a) * 3.8, 8.9), 0.7, "steel2")
        drum(m, -1, 0, 8.5, 9.7, 1.0, "steel")
        for q in (-2, 0, 2):
            m.box(-5, q - 0.2, 9.5, 3, q + 0.2, 10, s["trim"])
        m.bar((5, 3, 6), (7.8, 3, 2), 0.8, "copper")
    elif v == 2:                                             # a roof garden (or a heap under a sheet)
        m.box(-7, -5, 2, 7, 6, 4.5, "wood_warm2" if st not in ("clan", "hive") else s["dark"])
        m.box(-7, -5, 3, 7, 6, 3.5, "bark")
        m.box(-6.3, -4.3, 4, 6.3, 5.3, 4.5, "ter_soil")
        if st in ("clan", "hive"):
            for k in range(7):
                m.ellipsoid((rnd.uniform(-4, 4), rnd.uniform(-2, 3), 4.5), (rnd.uniform(2, 3.4), 2.4, rnd.uniform(2, 3.4)), (s["body"], s["trim"], s["dark"])[k % 3])
        else:
            for k in range(10):
                x, y = -4.8 + (k % 5) * 2.4, -2.6 + (k // 5) * 5
                for q in range(6):
                    leaf_on(m, x, y, 4.5, q * TAU / 6 + k, 2.2 + (k % 3) * 0.6, LEAFY[(q + k) % 3], 0.4, 0.9)
                m.bar((x, y, 4.5), (x, y, 7.5 + k % 3), 0.4, "leaf2")
                m.dot(x, y, 8 + k % 3, ("fabric_oat", "fabric_rust", "leaf3")[k % 3], 0.9)
    elif v == 3:                                             # a skylight, one leaf propped
        m.box(-6.5, -5.5, 2, 6.5, 6.5, 4, s["trim"])
        m.box(-5.7, -4.7, 3, 5.7, 5.7, 4.5, s["soft"])
        for x in (-5.8, -2, 1.8, 5.5):
            m.box(x, -5, 4, x + 0.5, 6, 5, s["trim"])
        for y in (-5, 0.3, 5.5):
            m.box(-6, y, 4, 6, y + 0.5, 5, s["trim"])
    elif v == 4:                                             # a water tank on legs
        for x in (-4, 4):
            for y in (-4, 4):
                m.bar((x * 1.15, y * 1.15, 2), (x, y, 6), 0.6, "opt_iron")
        c = s["trim"] if st != "white" else "copper"
        drum(m, 0, 0, 5, 12.5, 6.4, c)
        for z in (6, 9, 11.5):
            drum(m, 0, 0, z, z + 0.7, 6.8, "opt_iron")
        for q in range(8):
            drum(m, 0, 0, 12.5 + q * 0.25, 12.75 + q * 0.25, 6.4 - q * 0.75, s["dark"])
        m.dot(0, 0, 14, "opt_iron", 0.8)
        m.bar((6, -2, 6), (7.2, -2, 2), 0.6, "copper")
        for z in np.arange(3, 12.5, 1.5):
            m.box(-1.2, -7.2, z, 1.2, -6.7, z + 0.4, "steel2")
        for x in (-1.4, 1):
            m.box(x, -7.4, 2, x + 0.4, -6.8, 12.5, "steel2")
    return m


def build_parapet(st):
    s = style(st)
    m = model(16, 4, 8)
    m.soft = False
    m.box(-8, -1.5, 0, 8, 1, 5.5, s["body"])
    m.box(-8, -1.5, 0, 8, 1, 1, s["dark"])
    for x in (-8, 0):
        m.box(x + 0.75, -2, 1.5, x + 7.25, 0, 4.5, s["body"])
        m.box(x + 0.75, -2, 4, x + 7.25, 0, 4.5, s["trim"])
    m.box(-8, -2, 5, 8, 2, 6.5, s["dark"])                   # a dark cap: the light ones drew a frame round every roof
    m.box(-8, -2, 5.5, 8, -1.5, 6, s["body"])
    for x in (-7, 6.5):
        m.box(x, -0.25, 6, x + 0.5, 0.25, 6.5, s["trim"])
    m.box(-0.75, -2, 2, 0.75, -1.5, 3.5, s["soft"])
    return m


# ==================================================================== trams


def build_tram(st):
    """Two cars and a bellows: a person comes up to its window sills. Hollow,
    with a floor and seats, so the game can cut the roof away (voxel.gd cut)
    while you are aboard. Its four doorways are open holes; the leaves are
    vx_sm_tramdoor, hung outside and slid along the car (stations/carriage.gd
    knows where the doorways, the floor and the sills are)."""
    s = style(st)
    paint, seat = PAINT[st], SEAT.get(st, "teal2")
    m = model(156, 38, 46)
    m.soft = False
    X, Y, Z = m._grid()
    ax, ay = np.abs(X), np.abs(Y)
    m.box(-70, -12, 1.5, 70, 12, 5, "war_gun2")
    for x in (-56, -22, 22, 56):                             # bogies: two wheels in a frame
        for y in (-13, 13):
            m.box(x - 8, y - 1.5, 2.5, x + 8, y + 1.5, 4.5, "opt_iron")
            for q in (-5, 5):
                cyl_y(m, x + q, y - 1.8, y + 1.8, 2.4, 2.4, "gunmetal2")
                cyl_y(m, x + q, y - 2, y + 2, 2.4, 0.9, "steel2")
    nose = 76 - np.clip(Z - 14, 0, None) * 0.7 - np.clip(9 - Z, 0, None) * 0.6
    w = 17 - np.clip(Z - 32, 0, None) ** 1.35 * 0.55
    body = (ax < nose) & (ay < w) & (ax + ay * 0.7 < nose + 6) & (Z > 5) & (Z < 39)
    m.fill(body, paint)
    if st == "white":                                        # an ivory roof burns out under the hall lights
        m.fill(body & (Z > 37.5), "ter_conc")
    m.fill(body & (Z < 7), s["dark"])
    m.fill(body & (Z > 7) & (Z < 7.6), s["trim"])
    m.fill(body & (Z > 13) & (Z < 14.5) & (ax > 5), s["trim"])
    m.fill(body & (Z > 19) & (Z < 31), "war_gun2")           # the window band
    for q in (12, 24, 48, 60):                               # panel joints
        m.fill(body & (np.abs(ax - q) < 0.3) & (Z < 19), s["dark"])
    for y in (-16.5, 16.5):
        for sx in (-1, 1):
            for x in (12, 21.5, 51):                         # panes with a rounded frame, some with somebody in them
                a, b = sx * x - 4.2, sx * x + 4.2
                m.box(a, y - 1, 20, b, y + 1, 30, "window_dim")
                m.box(a, y - 1, 26.5, b, y + 1, 27, "war_gun2")
                for c in (a, b - 0.5):
                    for z in (20, 29.5):
                        m.box(c, y - 1, z, c + 0.5, y + 1, z + 0.5, "war_gun2")
    bel = body & (ax < 5)
    m.fill(bel, "war_gun2")
    m.fill(bel & (np.floor(X) % 2 == 0) & (ay < w - 0.9), "gunmetal")
    # inside: a floor, a cab wall at each end, benches along the sides, poles
    room = (ax < 60) & (ay < 15)
    m.fill(room & (Z > 6) & (Z < 33), 0)
    m.fill(room & (Z > 5) & (Z < 6), "wood_warm2" if st in ("", "gilt") else "rock2" if st == "white" else s["dark"])
    m.fill(room & (Z > 5.5) & (Z < 6) & (np.abs(np.mod(Y, 5) - 0.25) < 0.25), s["joint"])
    m.fill((ax < 62) & (ax > 60) & (ay < 15) & (Z > 6) & (Z < 33), s["trim"])
    m.fill((ax < 60.5) & (ax > 60) & (ay < 4) & (Z > 6) & (Z < 27), s["dark"])
    m.fill((np.abs(ax - 36) < 9) & (ay < 15) & (ay > 13) & (Z > 5) & (Z < 6), "opt_yellow2")
    for sx in (-1, 1):
        for x0, x1 in ((10, 26), (46, 59)):
            for sy in (-1, 1):
                a, b = sorted((sx * x0, sx * x1))
                y0, y1 = sorted((sy * 15, sy * 10))
                m.box(a, y0, 6, b, y1, 9.5, s["dark"])
                n = int(round((b - a) / 4.0))
                for k in range(n):                           # a cushion each
                    u, t = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
                    m.box(u + 0.25, y0, 9.5, t - 0.25, y1, 11, seat)
                    m.box(u + 0.25, min(sy * 15, sy * 13.5), 11, t - 0.25, max(sy * 15, sy * 13.5), 17, seat)
        for x in (24, 48):
            m.bar((sx * x, 0, 6), (sx * x, 0, 33), 0.5, "brass")
        for sy in (-1, 1):
            m.bar((sx * 10, sy * 7, 28), (sx * 59, sy * 7, 28), 0.4, "brass")
        for y in (-16.5, 16.5):                              # a doorway to a car on each side, its frame
            m.box(sx * 36 - 9, y - 1.5, 5, sx * 36 + 9, y + 1.5, 33, s["trim"])
            m.box(sx * 36 - 8.5, y - 1.7, 6, sx * 36 + 8.5, y + 1.7, 32.5, s["dark"])
            m.box(sx * 36 - 8, y - 2.5, 6, sx * 36 + 8, y + 2.5, 32, 0)
            m.box(sx * 36 - 8, y - 0.5, 5, sx * 36 + 8, y + 0.5, 6, "opt_yellow2")
        m.block(sx * 48 - 10, -8, 38, sx * 48 + 10, 8, 42, "steel2", r=1.5)     # its air plant
        for q in np.arange(-8.5, 8.6, 1.5):
            m.box(sx * 48 + q, -6.5, 41.5, sx * 48 + q + 0.8, 6.5, 42, "war_gun2")
        m.block(sx * 12 - 5, -6, 38, sx * 12 + 5, 6, 40.5, s["dark"], r=1.0)    # the arm that takes its power
        m.bar((sx * 9, -3.5, 40), (sx * 17, -3.5, 43), 0.6, "brass")
        m.bar((sx * 9, 3.5, 40), (sx * 17, 3.5, 43), 0.6, "brass")
        m.bar((sx * 17, -3.5, 43), (sx * 12, 0, 45), 0.6, "brass")
        m.bar((sx * 17, 3.5, 43), (sx * 12, 0, 45), 0.6, "brass")
        m.box(sx * 12 - 1, -8, 45, sx * 12 + 1, 8, 46, "brass")
        # the driver's glass goes round the nose
        front = body & (X * sx > 61) & (Z > 20) & (Z < 30)
        m.fill(front & (Z > 20.5) & (Z < 29.5), "blue2" if st != "hive" else "umbra_violet")
        m.fill(front & (np.abs(ay - 5.5) < 0.4), "war_gun2")
        m.fill(body & (X * sx > 58) & (Z > 31.2) & (Z < 34) & (ay < 7), "war_gun2")
    for y in (-9.5, 9.5):
        for x, c in ((74, "lamp_white"), (-74, "neon_red")):
            m.box(x - 3, y - 2.6, 9, x + 2.2, y + 2.6, 12.5, "war_gun2")
            m.box(x - 3, y - 2, 9.5, x + 2.6, y + 2, 12, c)
    for x in (-76, 73):
        m.box(x, -12, 5.5, x + 3, 12, 7.5, "opt_iron")       # bumpers
    if st == "clan":
        for x in (-67, 67):
            for y in (-16, 16):
                m.box(x - 2.5, y - 1, 8, x + 2.5, y + 1, 18, "opt_iron")
                for z in (9, 16.5):
                    m.box(x - 2, y - 1.3, z, x - 1.5, y + 1.3, z + 0.5, "steel")
    return m


def build_tramdoor(st):
    s = style(st)
    m = model(10, 4, 28)
    m.soft = False
    m.box(-4.5, -1, 0, 4.5, 1, 27, PAINT[st])
    m.box(-4.5, -1, 0, 4.5, 1, 2, s["dark"])
    m.box(-4.5, -1, 26.3, 4.5, 1, 27, s["trim"])
    m.box(-3.4, -1, 7.5, 3.4, 1, 24.5, "war_gun2")
    m.box(-2.9, -1, 8, 2.9, 1, 24, "window_dim")
    m.box(-2.9, -1, 16, 2.9, 1, 16.5, "war_gun2")
    for x in (-4.5, 4):
        m.box(x, -1, 2, x + 0.5, 1, 27, "war_gun2")
    m.box(-3, -1.3, 4.5, 3, 1.3, 5.2, s["trim"])
    return m


BED = 21                                                     # half the width of the track's bed


def build_rail(st):
    """A tile of track: kerb stones, grooved rails on their clips, a soft line
    of light down the middle. Laid closer than a tile in a bend."""
    s = style(st)
    m = model(16, 44, 3)
    m.soft = False
    m.box(-8, -BED, 0, 8, BED, 1, s["dark"])
    for y in (-1, 1):
        a = y * (BED - 1.5)
        m.box(-8, a - 1.5, 0, 8, a + 1.5, 2, s["slab"][0])
        m.box(-8, a - 1.5, 1.5, -7.5, a + 1.5, 2, s["joint"])
        m.box(-8, a - 1.5 * y - 0.25, 1.5, 8, a - 1.5 * y + 0.25, 2, s["trim"])
        c = y * 9
        for x in (-6, 2):                                    # clips
            m.box(x, c - 2.8, 1, x + 2, c + 2.8, 1.5, "opt_iron")
            for q in (-2.4, 1.9):
                m.box(x + 0.7, c + q, 1.5, x + 1.3, c + q + 0.5, 2, "steel2")
        m.box(-8, c - 1.5, 1, 8, c + 1.5, 1.5, "gunmetal2")
        m.box(-8, c - 1, 1, 8, c + 1, 2, "steel")
        m.box(-8, c - 0.25 - y * 0.25, 1.5, 8, c + 0.25 - y * 0.25, 2, "war_gun2")
    m.box(-3.5, -0.8, 1, 3.5, 0.8, 1.5, "war_gun2")
    m.box(-3, -0.5, 1, 3, 0.5, 1.5, s["soft"])
    return m


def build_railend(st):
    s = style(st)
    m = model(44, 46, 22)
    m.soft = False
    X, Y, Z = m._grid()
    r = np.hypot(np.maximum(X + 1, 0), Y)
    on = (X > -22) & (np.abs(Y) < BED) & (r < BED)
    kerb = (np.abs(Y) > BED - 3) | (r > BED - 3)
    m.fill(on & (Z < 1), s["dark"])
    m.fill(on & kerb & (Z < 2), s["slab"][0])
    m.fill(on & (np.abs(np.maximum(np.where(X < -1, np.abs(Y), r), 0) - (BED - 3)) < 0.3) & (Z < 2), s["trim"])
    floor = on & (X > 6) & (r < BED - 3) & (Z < 1)
    m.fill(floor & (np.floor((X + Y) / 2) % 2 == 0), "ter_paint")
    m.fill(floor & (np.floor((X + Y) / 2) % 2 != 0), "hazard_k")
    for y in (-1, 1):
        c = y * 9
        m.box(-22, c - 1.5, 1, 2, c + 1.5, 1.5, "gunmetal2")
        m.box(-22, c - 1, 1, 2, c + 1, 2, "steel")
        m.box(-22, c - 0.25 - y * 0.25, 1.5, 2, c + 0.25 - y * 0.25, 2, "war_gun2")
        for x in (-20, -12, -4):
            m.box(x, c - 2.8, 1, x + 2, c + 2.8, 1.5, "opt_iron")
        m.bar((11, c, 1), (2, c, 12), 1.2, "opt_iron")
        cx = y * 8
        for q in range(5):                                   # a sprung buffer
            m.fill((X > -4 + q * 0.9) & (X < -3.5 + q * 0.9) & (np.hypot(Y - cx, Z - 9.5) < 1.9), "steel")
        m.fill((X > -4) & (X < 0.5) & (np.hypot(Y - cx, Z - 9.5) < 1.2), "gunmetal2")
        m.fill((X > -6) & (X < -4) & (np.hypot(Y - cx, Z - 9.5) < 2.9), "war_gun")
    m.block(0, -15, 5, 5, 15, 14, s["body"], r=1.0)
    m.box(0, -14, 8.5, 5, 14, 9, s["trim"])
    m.block(-0.5, -15.5, 13, 5.5, 15.5, 15, "ter_paint", r=1.0)
    hazard(m, -1, -16, 13, 6, 16, 15.1, w=3.0, up=False)
    for y in (-12, 12):
        m.block(1, y - 1.8, 15, 4.5, y + 1.8, 19, "war_gun2", r=0.5)
        m.box(0.5, y - 1.1, 16, 5, y + 1.1, 18, "neon_red")
    return m


def build_stop(st, end):
    """A tile of platform: slabs, studs along the edge, a lit lip. The end
    tiles have a corner cut off and a kerb."""
    s = style(st)
    m = model(16, 26, 4)
    m.soft = False
    m.box(-8, -13, 0, 8, 13, 2, s["slab"][0])
    for x, y0, y1 in ((-8, -11, -1.5), (0, -11, -1.5), (-4, -1.5, 7.5), (4, -1.5, 7.5)):
        m.box(x, y0, 1.5, x + 0.5, y1, 2, s["joint"])
    m.box(-8, -1.75, 1.5, 8, -1.25, 2, s["joint"])
    m.box(-8, -13, 0, 8, -11, 3, s["trim"])
    m.box(-8, -11.25, 1.5, 8, -11, 2.5, s["dark"])
    m.box(-8, 7.5, 0, 8, 11, 2, "opt_yellow2")
    for x in np.arange(-7.5, 8, 2):
        for y in (8.25, 9.5):
            m.box(x, y, 2, x + 0.5, y + 0.5, 2.5, "ter_paint")
            m.box(x + 0.5, y, 2, x + 1, y + 0.5, 2.5, "ter_paint")
    m.box(-8, 11, 0, 8, 12, 2, s["dark"])
    m.box(-8, 11.25, 0, 8, 11.75, 2, s["soft"])
    m.box(-8, 12, 0, 8, 13, 2, s["dark"])
    if end:                                                  # 1 the east end, -1 the west
        m.box(min(end * 6, end * 8), -13, 0, max(end * 6, end * 8), 13, 3, s["trim"])
        X, Y, Z = m._grid()
        m.fill((end * X + np.abs(Y) > 17) & (Z > -1), 0)
    return m


def build_stoppost(st):
    """The stop's sign: a slim post, the line's round mark, a timetable."""
    s = style(st)
    m = model(22, 8, 58)
    m.soft = False
    m.block(-5, -3, 0, 5, 3, 2, s["dark"], r=1.0)
    m.block(-3, -2, 2, 3, 2, 3.5, s["trim"], r=0.5)
    m.bar((0, 0, 3), (0, 0, 40), 1.3, s["body"])
    m.fill(np.abs(m._grid()[2] - 14.5) < 0.6, s["hot"], only_solid=True)
    m.box(-4.5, -2, 18, 4.5, -1, 31, s["trim"])              # when the next one comes
    m.box(-4, -2.2, 18.5, 4, -1.5, 30.5, "war_gun2")
    for k, z in enumerate(np.arange(19.5, 30, 1.6)):
        m.box(-3.4, -2.4, z, -3.4 + (2, 3, 2.5, 1.5)[k % 4], -2, z + 0.5, "fabric_oat2")
        m.box(1.4, -2.4, z, 3.2, -2, z + 0.5, s["soft"])
    m.block(-9, -2, 38, 9, 2, 56, "war_gun2", r=1.0)
    X, Y, Z = m._grid()
    d = np.hypot(X, Z - 47)
    face = (np.abs(Y) > 1.9) & (np.abs(Y) < 2.5)
    inner = "corv_navy2" if st == "white" else s["soft"]
    m.fill(face & (d < 7.5), "bare_metal")
    m.fill(face & (d < 6.3), inner)
    m.fill(face & (np.abs(Z - 47) < 1.6) & (np.abs(X) < 8.4), "bare_metal")
    m.fill(face & (np.abs(Z - 47) < 1.0) & (np.abs(X) < 7.8), "war_gun2")
    for x in np.arange(-6, 6.1, 2.4):
        m.box(x, -2.5, 46.5, x + 1.2, -2, 47.5, "bare_metal")
        m.box(x, 2, 46.5, x + 1.2, 2.5, 47.5, "bare_metal")
    m.box(-9.5, -2.5, 55.5, 9.5, 2.5, 56.5, s["trim"])
    return m


# ===================================================== Concord Prime's tube


def build_arch(st):
    """One ring of the tube, over both its tracks: slim enough to see the train
    pass under it, a thread of light along its edge."""
    s = style(st)
    m = model(9, 110, 64)
    m.soft = False
    for y in (-1, 1):
        m.block(-4, y * 51 - 3.5, 0, 4, y * 51 + 3.5, 4, s["slab"][0], r=1.0)
        m.block(-3, y * 51 - 2.5, 4, 3, y * 51 + 2.5, 8, s["trim"], r=0.5)
        for x in (-3.4, 2.9):
            for q in (-2, 1.5):
                m.box(x, y * 51 + q, 4, x + 0.5, y * 51 + q + 0.5, 5, "steel2")
    body = "ivory2" if st == "white" else s["body"]
    n, old = 90, None
    for i in range(n + 1):
        a = math.pi * i / n
        c, q = math.cos(a), math.sin(a)
        p = (50.5 * math.copysign(abs(c) ** 0.62, c), 3 + 56 * abs(q) ** 0.62)
        if old:
            m.bar((0, *old), (0, *p), 1.6, body)
            for x in (-1.75, 1.75):                          # a flange each side
                m.bar((x, *old), (x, *p), 0.55, s["trim"])
            if i % 15 > 1:
                m.bar((0, old[0], old[1] + 1.5), (0, p[0], p[1] + 1.5), 0.55, "window_dim" if s["hot"] == "neon_amber" else s["hot"])
            else:
                m.bar((0, *old), (0, *p), 2.3, s["dark"])
        old = p
    for i in range(-2, 3):                                   # where the ties to the next ring clamp on
        m.box(-3.5, i * 17 - 1.5, 55.5, 3.5, i * 17 + 1.5, 57.5, "steel2")
        m.box(-4, i * 17 - 0.5, 56, 4, i * 17 + 0.5, 57, "gold2" if st in ("white", "gilt") else s["dark"])
    return m


def build_loop():
    """A piece of the tube as space sees it: white ribs over glass, lit inside."""
    m = model(20, 14, 10)
    m.soft = False
    X, Y, Z = m._grid()
    m.box(-10, -7, 0, 10, 7, 1.5, "ivory2")
    m.box(-10, -7, 0, 10, 7, 0.5, "rock2")
    d = np.hypot(Y / 6.2, (Z - 1.5) / 6.2)
    m.fill((X > -10) & (d < 1) & (Z > 1.5), 0)
    m.box(-10, -5.5, 1.5, 10, 5.5, 2, "war_gun")
    for y in (-3, 3):
        m.box(-10, y - 0.5, 1.5, 10, y + 0.5, 2.5, "teal_glow_dim")
    for x in (-9, -4, 1, 6):
        m.fill((X > x) & (X < x + 1.5) & (d < 1.08) & (d > 0.88) & (Z > 1.5), "ivory2")
    for y in (-6, 6):
        m.box(-10, y - 0.75, 1.5, 10, y + 0.75, 3, "ivory2")
        m.box(-10, y - 0.25, 3, 10, y + 0.25, 3.5, "gold2")
    m.box(-10, -0.5, 7, 10, 0.5, 8, "ivory2")
    return m


def build_train():
    """One car of its trains, from space."""
    m = model(18, 7, 8)
    m.block(-9, -3, 0, 9, 3, 5, "ivory2", r=1.0)
    m.block(-8, -2.3, 5, 8, 2.3, 6, "atlas_cream2", r=1.0)
    m.box(-8.2, -3, 1, 8.2, 3, 1.5, "gold2")
    m.box(-8, -3, 2.5, 8, 3, 4.5, "war_gun2")
    for x in np.arange(-7.5, 7, 2.6):
        m.box(x, -3, 3, x + 1.8, 3, 4, "neon_amber")
    m.box(-5, -1.2, 6, 5, 1.2, 6.5, "steel2")
    for x in (-9, 8.5):
        for y in (-2, 1.2):
            m.box(x, y, 1.8, x + 0.5, y + 0.8, 2.4, "lamp_white" if x > 0 else "neon_red")
    m.soft = False
    return m


MODELS = {}
for _st in ("", "white", "clan", "hive", "gilt"):
    _x = "_" + _st if _st else ""
    for _n, _b in (("tram", build_tram), ("tramdoor", build_tramdoor), ("rail", build_rail), ("railend", build_railend), ("stop", lambda s: build_stop(s, 0)),
                   ("stopend", lambda s: build_stop(s, 1)), ("stopendw", lambda s: build_stop(s, -1)), ("stoppost", build_stoppost), ("parapet", build_parapet)):
        MODELS["vx_sm_%s%s" % (_n, _x)] = lambda s=_st, b=_b: b(s)
    for _n, _b, _c in (("house", build_house, 6), ("roof", build_roof, 5)):
        for _v in range(_c):
            MODELS["vx_sm_%s%s%s" % (_n, "_v%d" % (_v + 1) if _v else "", _x)] = lambda s=_st, b=_b, v=_v: b(s, v)
for _st in SHEET:
    _x = "_" + _st if _st else ""
    for _v in range(5):
        MODELS["vx_sm_top%s%s" % ("_v%d" % (_v + 1) if _v else "", _x)] = lambda s=_st, v=_v: build_top(s, v)
    for _n, _b in (("eave", lambda s: build_eave(s, False)), ("eavecorner", lambda s: build_eave(s, True)), ("lip", build_lip)):
        MODELS["vx_sm_%s%s" % (_n, _x)] = lambda s=_st, b=_b: b(s)
for _st in ("", "white", "clan", "hive", "gilt", "oruun"):
    MODELS["vx_sm_arch%s" % ("_" + _st if _st else "")] = lambda s=_st: build_arch(s)
MODELS.update({"vx_sm_loop": build_loop, "vx_sm_train": build_train})
SHADED = ("vx_sm_tram", "vx_sm_railend", "vx_sm_arch")       # light passes under them


def halves(m, name):
    """The tram, rear and front: too wide for one sheet."""
    c = m.sx // 2
    look = name[len("vx_sm_tram"):]
    for e, g in (("l", m.g[:c + 2]), ("r", m.g[c - 2:])):
        q = model(g.shape[0] / 2.0, m.sy / 2.0, m.sz / 2.0)
        q.g[:] = g
        q.soft = False
        yield "vx_sm_tram_%s%s" % (e, look), q


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or any(n.startswith("vx_sm_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        for nm, q in (halves(m, n) if n.startswith("vx_sm_tram") and "door" not in n else ((n, m),)):
            if n.startswith(SHADED):
                q.extra["true_shade"] = True
            man = q.export(nm, blend=not fast, preview=not fast)
            print(nm, "%dx%dx%d" % (q.sx, q.sy, q.sz), "sheet %dx%d" % (man["w"] * (man["depth"] + 1), man["h"]))


if __name__ == "__main__":
    main()
