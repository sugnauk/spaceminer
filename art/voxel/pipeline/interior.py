"""Beltbreaker walkable station INTERIORS: modular rooms, the outfitter shop,
holo upgrade displays, props and little characters (player corp style:
white armour panels, gunmetal structure, orange livery, amber strips, cyan
utility glow). Drawn by the game's fixed 40-degree camera (HD-2D diorama).

Run from the repo root:
    python3 art/voxel/pipeline/interior.py [names...] [--fast]
names: any model below (or the short form without vx_int_ / vx_); none = all.
--fast skips Blender (.blend + preview renders).

Grid: a floor tile is 16x16 voxels (depth 2). Layer z=0 of every other model
is the deck it stands on. Axes as voxlib: x = east (right on screen),
+y voxel = NORTH (up the data map, game -y), z = up. The camera sees top faces
and SOUTH (-y) faces, so:
  - back walls (16 wide, 4 deep, 24 tall) sit on a tile's north edge and face
    the room with their -y face;
  - side walls (4 x 16, 5 tall) and front walls (16 x 4, 5 tall) are low
    cutaway walls (symmetric, either face can face the room);
  - signs, racks, counters, kiosks put their detailed face on -y.
Characters face +x (like ships) so the game can rotate them.

Anchors (game px from the body centre):
  "lights"    every lamp voxel (walls, signs, lamps, screens)
  "door"      vx_int_wall_back_door: floor point in front of the door
  "holo"      vx_int_pedestal: top centre; manifest "holo_z" = top layer
  "keeper", "customer", "screen"   vx_int_counter
  "use"       vx_int_terminal: where a character stands to use it
  "seat"      vx_int_bench
  "centre"    vx_int_platform(_hero): top centre; manifest "top_z"
  "seats"     vx_int_noodlebar (5 stools), vx_int_table (2 stools)
  "bottom", "top"   vx_int_stairs / vx_int_stairs_wide; manifest "rise"
Trade Exchange hall models use "orange"/"orange2" only for brand (livery)
accents, which the game recolours per brand.
Manifest extras: vx_int_sign_outfitter "mount_z" (suggested layer on a back
wall), characters "facing": "+x", holo items "float_z" (suggested hover).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import kit_station2 as K2  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M


# ================================================================ floors


def _deck(m):
    m.box(-8, -8, 0, 8, 8, 2, "deck")
    full = K.rect_mask(m, -8, -8, 8, 8)
    K.seam_plating(m, full, a="deck", b="deck", cell=8, seam="deck2", hatch=0.0, offset=(-8, -8))
    X, Y = K.xy(m)
    lu, lv = np.floor(X + 8) % 8, np.floor(Y + 8) % 8
    bolts = full & np.isin(lu, (1, 7)) & np.isin(lv, (1, 7))
    m.paint_top(bolts, "steel2")
    return full, lu, lv


def build_floor():
    m = V.Model(16, 16, 2)
    _deck(m)
    return m


def build_floor_hazard():
    """Deck tile with an orange/black stripe band on its NORTH (+y) edge
    (in front of a back-wall door); rotate the sprite for other edges."""
    m = V.Model(16, 16, 2)
    full, lu, lv = _deck(m)
    band = K.rect_mask(m, -8, 4, 8, 8)
    m.box(-8, 4, 0, 8, 8, 2, "deck")
    KI.stripes(m, K.rect_mask(m, -8, 5, 8, 8), "orange", "hazard_k", period=4)
    m.paint_top(K.rect_mask(m, -8, 4, 8, 5), "gunmetal2")
    m.paint_top(band & K.rect_mask(m, -8, 7, 8, 8), "orange2")
    return m


def build_floor_grate():
    """Garden / range floor grate. v0.55: a calm plate with one recessed
    panel of broad slats over a dim glow, instead of a dense bar mesh over
    bright cyan (it read as a busy pixel grid)."""
    m = V.Model(16, 16, 2)
    m.box(-8, -8, 0, 8, 8, 2, "gunmetal2")
    seam = K.rect_mask(m, -8, -8, -7, 8) | K.rect_mask(m, -8, -8, 8, -7)
    m.g[seam, 1] = M["floor"]
    X, Y = K.xy(m)
    panel = K.rect_mask(m, -5, -5, 5, 5)
    m.g[panel, 1] = 0
    m.g[panel, 0] = M["cyan_dim"]
    lu = np.floor(X + 8).astype(int)
    slat = panel & (lu % 3 != 0)
    m.g[slat, 1] = M["gunmetal"]
    return m


# ================================================================ walls


def _wall_back(m, L, strip=True):
    """Back wall body: 16 wide (x), 4 deep (y, face row j=0 at -y), 24 tall."""
    m.box(-8, -1, 0, 8, 2, 24, "gunmetal2")
    m.box(-8, -1, 0, 8, 0, 24, "white2")           # row behind the face (insets)
    m.box(-8, -2, 0, 8, -1, 24, "white")           # face
    # skirting with a cyan foot glow
    KI.face_cells(m, -8, 8, 0, 3, "gunmetal2")
    KI.face_cells(m, -6, 6, 1, 2, "cyan_dim")
    # orange livery band
    KI.face_cells(m, -8, 8, 4, 6, "orange")
    KI.face_cells(m, -8, 8, 3, 4, "orange2")
    # pilasters (tile joints: 2 + 2 = 4 wide when tiled)
    for x0 in (-8, 6):
        m.box(x0, -2, 0, x0 + 2, 2, 24, "gunmetal")
        KI.face_cells(m, x0, x0 + 2, 4, 6, "orange2")
        for z in (8, 12, 16):
            KI.face_cells(m, x0 + (1 if x0 < 0 else 0), x0 + (2 if x0 < 0 else 1), z, z + 1, "steel")
    # amber light strip under a gunmetal header
    KI.face_cells(m, -8, 8, 18, 19, "gunmetal")
    if strip:
        KI.face_cells(m, -6, 6, 19, 20, "window_dim")
        for x in (-4.5, -1.5, 1.5, 4.5):
            L.add(m, x, -1.5, 19, "lamp_amber")
    KI.face_cells(m, -8, 8, 20, 21, "gunmetal")
    # cap: steel lip on the room side, gunmetal2 top with an orange line
    m.box(-8, -2, 21, 8, 2, 24, "gunmetal")
    top = K.rect_mask(m, -8, -2, 8, 2)
    m.paint_top(top, "gunmetal2")
    m.paint_top(K.rect_mask(m, -8, -2, 8, -1), "steel")
    m.paint_top(K.rect_mask(m, -8, 0, 8, 1), "orange")


def _insets(m, panels):
    for (x0, x1, z0, z1) in panels:
        KI.face_cells(m, x0, x1, z0, z1, 0, 0)


def build_wall_back():
    m = V.Model(16, 4, 24)
    L = KL.Lights()
    _wall_back(m, L)
    # recessed panels (two per tile, lower and upper)
    _insets(m, [(-5, -1, 7, 12), (1, 5, 7, 12), (-5, -1, 13, 17), (1, 5, 13, 17)])
    # a small cyan status light between the panels
    KI.face_cells(m, -0.9, 0.9, 12, 13, "cyan")
    L.finish(m, beacon=False)
    return m


# v0.37 wall details: 3D fittings on the room face of a back wall. The
# face row (j=0) is cut back round each fitting, so the fitting stands
# proud of a recess and catches the light like a real object. The game
# picks one variant per wall tile by position (src/art/vx_vary.gd).
WALL_FITTINGS = ("vent", "lamp", "cables", "sign", "pipes", "screen", "panel")


_RECESS = [True]
# z mapping for fittings: designed for the 24-tall back wall (z 6..18); low
# ship hull walls squeeze them into their face (v0.37)
_ZMAP = [6.0, 1.0]


def _mz(z):
    return int(round(_ZMAP[0] + (z - 6) * _ZMAP[1]))


def _fc(m, x0, x1, z0, z1, mat, j=0):
    a, b = _mz(z0), _mz(z1)
    if b <= a:
        b = a + 1
    KI.face_cells(m, x0, x1, a, b, mat, j=j)


def _ladd(L, m, x, y, z, mat):
    L.add(m, x, y, _mz(z), mat)


def _recess(m, x0, x1, z0, z1):
    """Cut the face row back over x0..x1, z0..z1 into a shadowed recess
    (the row behind goes dark so whatever stands in it reads as proud).
    Off on walls whose panels are already set back (the mezzanine front):
    there the fitting simply stands one voxel proud of the panel."""
    if not _RECESS[0]:
        return
    _fc(m, x0, x1, z0, z1, 0, 0)
    _fc(m, x0, x1, z0, z1, "gunmetal2", j=1)


def _wall_fitting(m, L, kind, rnd):
    X, _Y = K.xy(m)
    if kind == "vent":
        # louvred vent: steel frame, slats over a dark duct
        _recess(m, -5, 5, 7, 14)
        _fc(m, -5, 5, 7, 14, "dark", j=1)
        _fc(m, -5, 5, 7, 8, "steel2")
        _fc(m, -5, 5, 13, 14, "steel2")
        _fc(m, -5, -5, 7, 14, "steel2")
        _fc(m, 4, 4, 7, 14, "steel2")
        for z in (9, 11):
            _fc(m, -4, 3, z, z + 1, "steel")
        _fc(m, -3, 2, 15, 16, "stencil")                       # label
    elif kind == "lamp":
        # caged wall lamp over a recess, warm glow spilling below
        _recess(m, -3, 2, 10, 17)
        _fc(m, -2, 1, 11, 16, "gunmetal")
        _fc(m, -1, 0, 12, 15, "lamp_white")
        _fc(m, -2, -2, 12, 15, "steel")
        _fc(m, 1, 1, 12, 15, "steel")
        _fc(m, -2, 1, 16, 17, "steel2")
        _fc(m, -1, 0, 9, 10, "window_dim")
        _ladd(L, m, -0.5, -1.5, 13, "lamp_white")
    elif kind == "cables":
        # junction box, thick cable bundles from the floor duct to the
        # header, clips, a loop hanging loose
        _recess(m, -6, 6, 6, 18)
        for x, mat in ((-5, "steel2"), (-4, "teal"), (3, "war_red"), (4, "corv_gold")):
            _fc(m, x, x, 3, 18, mat)
        _fc(m, -3, 2, 8, 13, "gunmetal")
        _fc(m, -3, 2, 12, 13, "hazard")
        _fc(m, -1, 0, 10, 11, "lamp_green")
        _fc(m, 1, 1, 10, 11, "lamp_red")
        _fc(m, -4, -3, 10, 11, "teal")                          # feeds into the box
        _fc(m, 2, 3, 9, 10, "war_red")
        for z in (5, 15):
            _fc(m, -5, -4, z, z + 1, "steel")                  # clips
            _fc(m, 3, 4, z, z + 1, "steel")
        for (x, z) in ((-2, 7), (-1, 6), (0, 6), (1, 7)):
            _fc(m, x, x, z, z + 1, "corv_gold")                 # loose loop
        _ladd(L, m, -0.5, -1.5, 10, "lamp_green")
    elif kind == "sign":
        # a lit direction sign: dark plate, steel frame, glyph and arrow
        _recess(m, -6, 6, 11, 18)
        _fc(m, -5, 5, 12, 17, "gunmetal2")
        _fc(m, -5, 5, 12, 13, "steel")
        _fc(m, -5, 5, 16, 17, "steel")
        glow = rnd.choice(("cyan", "lamp_amber", "teal_glow"))
        for (x, z) in ((-4, 14), (-3, 15), (-3, 13), (-2, 14), (-3, 14)):
            _fc(m, x, x, z, z + 1, glow)                        # arrow
        for x in range(0, 5):
            if rnd.random() < 0.75:
                _fc(m, x, x, 15, 16, "stencil")
            if rnd.random() < 0.6:
                _fc(m, x, x, 13, 14, "stencil")
        _ladd(L, m, -3.5, -1.5, 14, glow)
    elif kind == "pipes":
        # two copper service pipes floor to header, steel brackets, a
        # cross-over with a red valve wheel and a gauge
        _recess(m, -6, 6, 6, 18)
        for x in (-4, 2):
            _fc(m, x, x + 1, 3, 18, "copper")
            _fc(m, x + 1, x + 1, 3, 18, "rust")
            for z in (5, 15):
                _fc(m, x - 1, x + 2, z, z + 1, "steel2")
        _fc(m, -2, 1, 10, 12, "copper")
        for (x, z) in ((-1, 12), (-2, 13), (0, 13), (-1, 14), (-1, 13)):
            _fc(m, x, x, z, z + 1, "war_red" if (x, z) != (-1, 13) else "steel")
        _fc(m, 4, 5, 7, 9, "ivory")                             # gauge
        _fc(m, 4, 4, 8, 9, "dark")
    elif kind == "screen":
        # an info screen: bezel, rows of glowing text, a status light
        _recess(m, -5, 5, 9, 18)
        _fc(m, -5, 5, 10, 17, "gunmetal")
        _fc(m, -4, 4, 11, 16, "corv_navy2")
        for z in (12, 14, 15):
            for x in range(-4, 5):
                if rnd.random() < 0.65:
                    _fc(m, x, x, z, z + 1, "cyan_dim" if z != 15 else "cyan")
        _fc(m, 4, 4, 10, 11, "lamp_green")
        _ladd(L, m, 0.5, -1.5, 14, "cyan")
    elif kind == "panel":
        # a bolted access panel, one corner sprung, with a hazard stripe
        _recess(m, -5, 4, 6, 16)
        _fc(m, -4, 3, 7, 15, "white2")
        for (x, z) in ((-4, 7), (3, 7), (-4, 14), (3, 14)):
            _fc(m, x, x, z, z + 1, "steel")
        _fc(m, -4, 3, 9, 10, "hazard")
        _fc(m, 2, 3, 13, 15, 0, 0)                              # sprung corner
        _fc(m, 2, 3, 13, 15, "dark", j=1)


def build_wall_back_fitted(kind, seed):
    def b():
        m = V.Model(16, 4, 24)
        L = KL.Lights()
        _wall_back(m, L)
        _insets(m, [(-5, -1, 7, 12), (1, 5, 7, 12), (-5, -1, 13, 17), (1, 5, 13, 17)])
        # fill the insets back in under the fitting so it has a clean wall
        KI.face_cells(m, -6, 6, 6, 18, "white")
        _wall_fitting(m, L, kind, random.Random(seed))
        L.finish(m, beacon=False)
        return m
    b.__doc__ = "Back wall with a %s fitting (v0.37)." % kind
    return b


def build_deck_front_fitted(kind, seed):
    def b():
        m = build_deck_front()
        L = KL.Lights()
        _RECESS[0] = False
        try:
            _wall_fitting(m, L, kind, random.Random(seed))
        finally:
            _RECESS[0] = True
        for (x, y, z) in L.pts:
            m.anchor("lights", x, y)
        return m
    b.__doc__ = "Mezzanine front with a %s fitting (v0.37)." % kind
    return b


def build_wall_back_window():
    m = V.Model(16, 4, 24)
    L = KL.Lights()
    _wall_back(m, L)
    # opening x -6..6, z 6..17: two rows carved, glass at row j=2
    X, _Y = K.xy(m)
    cols = (X[:, 0] > -6) & (X[:, 0] < 6)
    m.g[cols, 0:2, 6:18] = 0
    rnd = random.Random(4)
    for i in np.nonzero(cols)[0]:
        for z in range(6, 18):
            t = (z - 6) / 11.0
            m.g[i, 2, z] = M["glass"] if (t < 0.45 or (t < 0.7 and rnd.random() < 0.5)) else M["dark"]
    # a curve of a distant planet limb in the lower corner
    for i in np.nonzero(cols)[0]:
        for z in range(6, 18):
            x = X[i, 0]
            d = math.hypot(x + 9.0, z - 1.0)
            if d < 9.5:
                m.g[i, 2, z] = M["blue2"] if d < 8.6 else M["blue"]
    stars = [(-4.5, 15), (-1.5, 12), (2.5, 16), (4.5, 11), (0.5, 9), (3.5, 7), (-3.5, 17)]
    for (x, z) in stars:
        i, _j = K.idx(m, x, 0)
        m.g[i, 2, z] = M["lamp_white"]
    # mullion (recessed one) and sill / header
    KI.face_cells(m, -1, 1, 6, 18, "gunmetal", j=1)
    KI.face_cells(m, -6, 6, 5, 6, "gunmetal")
    KI.face_cells(m, -6, 6, 18, 19, "gunmetal")
    for z in range(6, 18):
        KI.face_cells(m, -6.9, -6, z, z + 1, "white2")
        KI.face_cells(m, 6, 6.9, z, z + 1, "white2")
    L.finish(m, beacon=False)
    return m


def build_wall_back_door():
    m = V.Model(16, 4, 24)
    L = KL.Lights()
    _wall_back(m, L)
    X, _Y = K.xy(m)
    door = (X[:, 0] > -5) & (X[:, 0] < 5)
    m.g[door, 0, 0:15] = 0
    m.g[door, 1, 0:15] = M["white2"]                    # closed leaves, recessed one
    m.g[door, 1, 0] = M["steel"]
    m.g[door, 1, 6:8] = M["orange"]
    m.g[door, 1, 11:13] = M["steel2"]
    seam = door & (np.abs(X[:, 0]) < 1)
    m.g[seam, 1, 0:15] = M["dark"]
    for x in (-3.5, -2.5, 2.5, 3.5):
        i, _j = K.idx(m, x, 0)
        m.g[i, 1, 9:11] = M["window_dim"]
    # threshold plate
    m.g[door, 0, 0] = M["steel2"]
    # cyan frame glow
    KI.face_cells(m, -6, -5, 0, 16, "cyan")
    KI.face_cells(m, 5, 6, 0, 16, "cyan")
    KI.face_cells(m, -6, 6, 15, 16, "cyan")
    # hazard lintel + status lamp
    for z in (16, 17):
        for i in np.nonzero((X[:, 0] > -6) & (X[:, 0] < 6))[0]:
            m.g[i, 0, z] = M["orange"] if (i + z) % 4 < 2 else M["hazard_k"]
    L.add(m, -0.5, -1.5, 17, "lamp_green")
    L.add(m, 0.5, -1.5, 17, "lamp_green")
    L.finish(m, beacon=False)
    m.anchor("door", 0, -4)
    return m


def _low_wall(h=5):
    """16 wide (x), 4 thick (y), h tall cutaway wall, same on both faces."""
    m = V.Model(16, 4, h)
    m.box(-8, -2, 0, 8, 2, h, "gunmetal2")
    for j in (0, 3):
        m.g[:, j, 1:h - 1] = M["white"]
        m.g[:, j, 0] = M["gunmetal2"]
        m.g[:, j, 2] = M["orange"]
    X, _Y = K.xy(m)
    # foot glow every 8
    for x in (-4.5, 3.5):
        i, _j = K.idx(m, x, 0)
        m.g[i:i + 2, 0, 0] = M["cyan_dim"]
        m.g[i:i + 2, 3, 0] = M["cyan_dim"]
    # cut top: white2 skin edges, dark structural core with an orange line
    m.g[:, 0, h - 1] = M["white2"]
    m.g[:, 3, h - 1] = M["white2"]
    m.g[:, 1, h - 1] = M["gunmetal"]
    m.g[:, 2, h - 1] = M["gunmetal"]
    # joint posts
    for x0 in (-8, 7):
        m.box(x0, -2, 0, x0 + 1, 2, h, "gunmetal")
        m.paint_top(K.rect_mask(m, x0, -2, x0 + 1, 2), "steel")
    return m


def build_wall_front():
    return _low_wall(5)


def build_wall_side():
    a = _low_wall(5)
    m = V.Model(4, 16, 5)
    m.g = np.ascontiguousarray(a.g.transpose(1, 0, 2))
    return m


def build_wall_corner():
    m = V.Model(4, 4, 24)
    L = KL.Lights()
    m.box(-2, -2, 0, 2, 2, 24, "gunmetal")
    KI.shell_paint(m, 3, 18, "white")
    m.box(-1, -2, 3, 1, 2, 18, "white")
    m.box(-2, -1, 3, 2, 1, 18, "white")
    for z0, z1, mat in ((0, 3, "gunmetal2"), (3, 4, "orange2"), (4, 6, "orange"), (18, 19, "gunmetal"),
                        (20, 21, "gunmetal")):
        m.box(-1, -2, z0, 1, 2, z1, mat)
        m.box(-2, -1, z0, 2, 1, z1, mat)
    m.box(-1, -2, 19, 1, 2, 20, "window_dim")
    m.box(-2, -1, 19, 2, 1, 20, "window_dim")
    L.add(m, -0.5, -1.5, 19, "lamp_amber")
    m.paint_top(K.rect_mask(m, -2, -2, 2, 2), "gunmetal2")
    m.paint_top(K.rect_mask(m, -1, -1, 1, 1), "orange")
    L.finish(m, beacon=False)
    return m


def build_wall_corner_low():
    m = V.Model(4, 4, 5)
    m.box(-2, -2, 0, 2, 2, 5, "gunmetal")
    m.box(-1, -2, 1, 1, 2, 4, "white")
    m.box(-2, -1, 1, 2, 1, 4, "white")
    m.box(-1, -2, 2, 1, 2, 3, "orange")
    m.box(-2, -1, 2, 2, 1, 3, "orange")
    m.paint_top(K.rect_mask(m, -2, -2, 2, 2), "steel")
    m.paint_top(K.rect_mask(m, -1, -1, 1, 1), "gunmetal2")
    return m


# ================================================================ shop


def build_counter():
    m = V.Model(32, 10, 9)
    L = KL.Lights()
    m.box(-15, -4, 0, 15, 4, 1, "gunmetal2")                 # recessed kick
    m.box(-15, -4, 1, 15, 4, 6, "white")
    m.box(-15, -4, 1, 15, -3, 2, "white2")
    X, _Y = K.xy(m)
    for x in (-9, -3, 3, 9):
        KI.face_cells(m, x - 0.9, x - 0.1, 2, 6, "white2", j=1)
    KI.face_cells(m, -14, 14, 4, 5, "orange", j=1)
    KI.face_cells(m, -1.9, 1.9, 2, 4, "cyan_dim", j=1)       # glowing corp mark
    # ends: gunmetal posts with orange stripe
    for x0 in (-16, 15):
        m.box(x0, -5, 0, x0 + 1, 5, 6, "gunmetal")
        m.box(x0, -5, 3, x0 + 1, 5, 4, "orange")
    # top slab, overhang one, orange trim edge
    m.box(-16, -5, 6, 16, 5, 7, "gunmetal")
    top = K.rect_mask(m, -16, -5, 16, 5)
    m.paint_top(top, "white2")
    m.paint_top(K.ring_of_rect(m, -16, -5, 16, 5), "orange")
    m.paint_top(K.rect_mask(m, -15, 1, 15, 4), "white")
    # terminal: monitor on the keeper side, screen facing the customer (-y)
    m.box(-5, 0, 7, 5, 3, 9, "gunmetal2")
    m.box(-4, 0, 7, 4, 1, 9, "cyan")
    sc = K.rect_mask(m, -4, 0, 4, 2)
    m.paint_top(sc, "cyan_dim")
    m.paint_top(K.rect_mask(m, -3, 0, 3, 1), "cyan")
    m.paint_top(K.rect_mask(m, -4, 2, 4, 3), "gunmetal")
    L.add(m, 0.5, 0.5, 8, "cyan")
    # payment pad and a parts crate on the counter
    m.box(7, -3, 7, 10, -1, 8, "gunmetal2")
    L.add(m, 8.5, -2.5, 7, "lamp_green")
    K.vox(m, 7.5, -2.5, 7, "cyan_dim")
    m.box(-13, -2, 7, -9, 1, 9, "orange")
    m.paint_top(K.rect_mask(m, -13, -2, -9, 1), "orange2")
    m.paint_top(K.rect_mask(m, -12, -1, -10, 0), "gunmetal2")
    m.box(-7, -3, 7, -6, -1, 8, "steel")
    L.finish(m, beacon=False)
    m.anchor("screen", 0, 0.5)
    m.anchor("keeper", 0, 8)
    m.anchor("customer", 0, -8)
    return m


def build_pedestal():
    m = V.Model(10, 10, 6)
    L = KL.Lights()
    K2.prism(m, KI.octagon(0, 0, 5.3), 0, 1, "gunmetal2")
    K2.prism(m, KI.octagon(0, 0, 4.4), 1, 5, "white")
    KI.shell_paint(m, 2, 3, "orange")
    KI.shell_paint(m, 1, 2, "white2")
    K2.prism(m, KI.octagon(0, 0, 4.4), 5, 6, "gunmetal")
    KI.disc_layer(m, 0, 0, 2.2, 3.4, 5, "cyan")
    KI.disc_layer(m, 0, 0, 0, 2.2, 5, "dark")
    KI.disc_layer(m, 0, 0, 0, 1.0, 5, "cyan_dim")
    L.add(m, 0.5, 0.5, 5, "cyan_dim")
    L.finish(m, beacon=False)
    m.anchors.pop("lights", None)
    m.anchor("holo", 0, 0)
    m.anchor("lights", 0, 0)
    m.extra["holo_z"] = 6
    return m


FONT = {
    "S": ["111", "100", "111", "001", "111"],
    "H": ["101", "101", "111", "101", "101"],
    "O": ["111", "101", "101", "101", "111"],
    "P": ["111", "101", "111", "100", "100"],
}


def build_sign_outfitter():
    """Wall-mounted SHOP sign, face on -y; standing 8 tall, mount it on a
    back wall at manifest mount_z (layers above the deck)."""
    m = V.Model(24, 4, 8)
    L = KL.Lights()
    m.box(-12, -1, 0, 12, 2, 8, "gunmetal2")
    m.box(-12, -2, 0, 12, -1, 8, "gunmetal")
    X, _Y = K.xy(m)
    inner = (X[:, 0] > -11) & (X[:, 0] < 11)
    m.g[inner, 0, 1:7] = 0
    m.g[inner, 1, 1:7] = M["dark"]
    # letters (raised back to the face row), 3x5 font, rows top->bottom z6..z2
    word = "SHOP"
    for k, ch in enumerate(word):
        x0 = -8 + k * 4
        for r, row in enumerate(FONT[ch]):
            z = 6 - r
            for c, bit in enumerate(row):
                if bit == "1":
                    i, _j = K.idx(m, x0 + c + 0.5, 0)
                    m.g[i, 0, z] = M["window"]
    # small glowing arrows either side, pointing at the word
    for (xs, d) in ((-10.5, 1), (10.5, -1)):
        for r, dx in enumerate((0, 1, 0)):
            z = 5 - r
            i, _j = K.idx(m, xs + d * dx, 0)
            m.g[i, 0, z] = M["ember"]
    # top: lamp pins and an orange line
    m.paint_top(K.rect_mask(m, -11, -1, 11, 0), "orange")
    for x in (-11.5, 11.5):
        L.add(m, x, -1.5, 7, "lamp_amber")
    # wall brackets on the back
    for x in (-8, 7):
        m.box(x, 1, 2, x + 1, 2, 6, "steel")
    L.finish(m, beacon=False)
    m.extra["mount_z"] = 14
    return m


def build_rack():
    """Wall shelving (back against +y): parts and crates on four shelves."""
    m = V.Model(16, 6, 16)
    L = KL.Lights()
    m.box(-7, 2, 0, 7, 3, 16, "gunmetal2")                   # back panel
    for x0 in (-8, 7):
        m.box(x0, -3, 0, x0 + 1, 3, 16, "gunmetal")
    for z in (0, 5, 10, 15):
        m.box(-7, -3, z, 7, 2, z + 1, "steel2")
        m.box(-7, -3, z, 7, -2, z + 1, "orange")
    # bottom shelf: crates
    m.box(-6, -2, 1, -1, 2, 5, "orange")
    m.box(-6, -2, 3, -1, 2, 4, "orange2")
    m.box(-6, -2, 1, -5, -1, 5, "gunmetal2")
    m.box(-2, -2, 1, -1, -1, 5, "gunmetal2")
    m.box(0, -2, 1, 4, 1, 4, "white")
    m.box(0, -2, 2, 4, 1, 3, "white2")
    m.box(4, -2, 1, 6, 0, 3, "teal")
    # middle shelf: canister + nozzle part
    m.cylinder((-6, -0.5, 7.5), 1.5, 5, "x", "steel")
    m.cylinder((-6, -0.5, 7.5), 1.55, 0.8, "x", "orange", only_solid=True)
    m.cylinder((-2.2, -0.5, 7.5), 1.55, 0.8, "x", "orange", only_solid=True)
    m.cylinder((3.5, -0.5, 6), 2.4, 3, "z", "steel2", r2=1.3)
    K.vox(m, 3.5, -0.5, 8, "engine_dim")
    K.vox(m, 3.5, -0.5, 9, "engine_dim")
    # top shelf: small boxes, a coil and a lens
    m.box(-6, -2, 11, -3, 1, 14, "brass")
    m.box(-2, -2, 11, 1, 0, 13, "white2")
    m.cylinder((4, -0.5, 11), 1.5, 2, "z", "copper")
    K.vox(m, 4, -0.5, 13, "gunmetal")
    m.box(1.5, -2, 11, 2.5, -1, 12, "laser")
    # top of the unit: crate and hazard edge
    K.hazard(m, K.rect_mask(m, -7, -3, 7, -2) & (m.heights() == 16), period=4)
    # cyan price tags on the shelf lips
    for (x, z) in ((-3.5, 5), (2.5, 5), (-4.5, 10), (3.5, 10), (-0.5, 0)):
        L.add(m, x, -2.5, z, "cyan")
    L.finish(m, beacon=False)
    return m


# ================================================================ holo items


def _holo(m, float_z=3):
    m.extra["float_z"] = float_z
    m.extra["holo"] = True
    return m


def build_holo_laser():
    """Mining-laser emitter along +x: housing, three focusing prongs, an
    orange crystal at the focus and a short beam."""
    m = V.Model(12, 8, 8)
    m.cylinder((-6, 0, 4), 2.2, 5, "x", "cyan_dim")
    for x in (-5.5, -3.2):
        m.cylinder((x, 0, 4), 2.6, 0.8, "x", "cyan")
    m.cylinder((-1.2, 0, 4), 2.8, 0.9, "x", "cyan_dim")
    for k in range(3):
        a = math.pi / 2 + k * math.tau / 3
        KL.line3(m, (-0.8, 2.4 * math.cos(a), 4 + 2.4 * math.sin(a)), (2.4, 0.9 * math.cos(a), 4 + 0.9 * math.sin(a)),
                 "cyan_dim")
    m.ellipsoid((2.2, 0, 4), (1.3, 1.1, 1.1), "ember")
    m.cylinder((3.0, 0, 4), 0.8, 3.0, "x", "laser")
    return _holo(m)


def build_holo_engine():
    m = V.Model(10, 10, 9)
    # bell along -x
    m.cylinder((-5, 0, 4.5), 4.4, 5.0, "x", "cyan_dim", r2=2.2)
    x, y, z = m._grid()
    inner = (x < -1.8) & (np.hypot(y, z - 4.5) < 3.4 + (x + 5) * -0.35)
    m.carve(inner)
    m.fill((x < -1.5) & (x > -2.6) & (np.hypot(y, z - 4.5) < 3.0), "engine")
    for xr in (-4.6, -2.8):
        m.fill((np.abs(x - xr) < 0.5) & (np.hypot(y, z - 4.5) < 4.6) & (np.hypot(y, z - 4.5) > 3.0), "cyan")
    # combustion chamber + injector head
    m.cylinder((0, 0, 4.5), 2.4, 3.5, "x", "cyan_dim")
    m.cylinder((1.5, 0, 4.5), 2.7, 0.9, "x", "cyan")
    m.cylinder((3.5, 0, 4.5), 1.6, 1.4, "x", "cyan")
    m.cylinder((4.5, 0, 4.5), 1.0, 0.5, "x", "engine")
    return _holo(m)


def build_holo_cargo():
    m = V.Model(9, 9, 8)
    m.box(-4, -4, 0, 4, 4, 7, "cyan_dim")
    X, Y = K.xy(m)
    edge = K.ring_of_rect(m, -4, -4, 4, 4)
    corner = (np.abs(np.abs(X) - 3.5) < 0.1) & (np.abs(np.abs(Y) - 3.5) < 0.1)
    m.g[corner, 0:7] = M["cyan"]
    m.g[edge, 0] = M["cyan"]
    m.g[edge, 6] = M["cyan"]
    m.g[edge, 3] = M["cyan"]
    # cross straps on top + amber label
    m.paint_top(K.rect_mask(m, -0.5, -4, 0.5, 4) | K.rect_mask(m, -4, -0.5, 4, 0.5), "cyan")
    m.paint_top(K.rect_mask(m, -3, -3, -1, -1), "window")
    # handles (holes) on the -y face
    m.g[K.rect_mask(m, -2, -4, 2, -3), 4] = 0
    return _holo(m)


def build_holo_tractor():
    """Flat tractor emitter ring with beam pulses holding a little ore chunk."""
    m = V.Model(10, 10, 9)
    KI.disc_layer(m, 0, 0, 3.1, 4.7, 7, "tractor_dim")
    KI.disc_layer(m, 0, 0, 2.3, 3.1, 6, "cyan_dim")
    for k in range(4):
        a = math.pi / 4 + k * math.tau / 4
        K.vox(m, 3.9 * math.cos(a), 3.9 * math.sin(a), 8, "tractor")
    KI.disc_layer(m, 0, 0, 1.6, 2.3, 4, "tractor_dim")
    KI.disc_layer(m, 0, 0, 1.0, 1.7, 2, "tractor_dim")
    m.ellipsoid((0, 0, 1.0), (1.3, 1.1, 1.0), "ore_grey")
    K.vox(m, 0.5, -0.5, 1, "tractor")
    return _holo(m, 2)


def build_holo_range():
    """Optics scope along +x: eyepiece, slim tube, big objective lens."""
    m = V.Model(12, 8, 8)
    m.cylinder((-6, 0, 4), 1.2, 9.5, "x", "cyan_dim")
    m.cylinder((-6, 0, 4), 1.9, 1.6, "x", "cyan_dim")
    m.cylinder((-6, 0, 4), 2.0, 0.6, "x", "cyan")
    m.cylinder((0.5, 0, 4), 1.4, 3.2, "x", "cyan_dim", r2=2.9)
    m.cylinder((3.7, 0, 4), 3.0, 0.8, "x", "cyan")
    m.cylinder((4.5, 0, 4), 2.2, 0.8, "x", "engine_dim")
    # elevation and windage turrets
    m.box(-3, -1, 5, -1, 1, 7, "cyan_dim")
    m.box(-3, -1, 6, -1, 1, 7, "cyan")
    m.box(-3, -4, 3, -1, -1, 5, "cyan_dim")
    return _holo(m)


def build_holo_refine():
    """Upright credit coin facing -y (face reads from the angled camera)."""
    m = V.Model(10, 6, 10)
    KI.disc_xz(m, 0, 5, 4.7, -1, 1, "window")
    KI.disc_xz(m, 0, 5, 3.7, -1, 1, "window_dim")
    # raised credit glyph on the front: a ring with a bar through it
    KI.ring_xz(m, 0, 5, 1.2, 2.3, -2, -1, "lamp_amber")
    m.box(-0.5, -2, 1.5, 0.5, -1, 8.5, "lamp_amber")
    m.box(-1.5, -3, 0, 1.5, 3, 0.9, "window_dim")              # little stand glint
    m.carve((m.g == M["window_dim"]) & (np.arange(m.sz)[None, None, :] < 1))
    # mirror glyph on the back
    KI.ring_xz(m, 0, 5, 1.2, 2.3, 1, 2, "lamp_amber")
    return _holo(m)


def build_holo_droneTech():
    m = V.Model(10, 10, 7)
    m.ellipsoid((0, 0, 3.5), (2.6, 2.1, 1.7), "cyan_dim")
    m.ellipsoid((-0.3, 0, 4.8), (1.4, 1.2, 0.9), "cyan")
    for (sx, sy) in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        KL.line3(m, (sx * 1.2, sy * 1.0, 3.6), (sx * 3.4, sy * 3.4, 4.2), "cyan_dim")
        KI.disc_layer(m, sx * 3.4, sy * 3.4, 1.0, 1.9, 4, "cyan")
        K.vox(m, sx * 3.4, sy * 3.4, 4, "cyan_dim")
    K.vox(m, 2.3, -0.5, 3, "window")
    K.vox(m, 2.3, 0.5, 3, "window")
    m.box(-1.5, -2, 1, 1.5, -1.5, 2, "cyan_dim")
    m.box(-1.5, 1.5, 1, 1.5, 2, 2, "cyan_dim")
    return _holo(m)


def build_holo_fleetPower():
    m = V.Model(8, 8, 10)
    m.cylinder((0, 0, 0), 2.7, 8, "z", "cyan_dim")
    for z in (0, 7):
        m.cylinder((0, 0, z), 2.75, 1, "z", "cyan", only_solid=True)
    m.cylinder((0, 0, 8), 1.3, 2, "z", "cyan")
    K.vox(m, 0, 0, 9, "plasma")
    # charge bars on the -y face (and wrap)
    x, y, z = m._grid()
    for zb in (2, 4, 6):
        m.fill((np.abs(z - zb - 0.5) < 0.5) & (y < -0.8) & (np.abs(x) < 2.0), "green_glow_dim", only_solid=True)
        m.fill((np.abs(z - zb - 0.5) < 0.5) & (y > 0.8) & (np.abs(x) < 2.0), "green_glow_dim", only_solid=True)
    return _holo(m)


def build_holo_fuel():
    m = V.Model(10, 8, 8)
    m.cylinder((-3, 0, 3.6), 2.8, 6, "x", "window_dim")
    m.ellipsoid((-3, 0, 3.6), (1.6, 2.8, 2.8), "window_dim")
    m.ellipsoid((3, 0, 3.6), (1.6, 2.8, 2.8), "window_dim")
    for xb in (-2.5, 1.5):
        m.cylinder((xb, 0, 3.6), 2.95, 1, "x", "window")
    # valve and hand wheel on top
    m.cylinder((0, 0, 6), 0.8, 1.2, "z", "cyan")
    KI.disc_layer(m, 0, 0, 0.9, 1.9, 7, "cyan")
    # feet
    m.box(-3, -2, 0, -2, 2, 1, "cyan_dim")
    m.box(2, -2, 0, 3, 2, 1, "cyan_dim")
    return _holo(m)


# ================================================================ props


def build_plant():
    m = V.Model(8, 8, 13)
    KI.round_box(m, -4, -4, 0, 4, 4, 5, "white", r=0)
    KI.shell_paint(m, 1, 2, "orange")
    KI.shell_paint(m, 0, 1, "gunmetal2")
    m.paint_top(K.ring_of_rect(m, -4, -4, 4, 4), "white2")
    K.sink(m, K.rect_mask(m, -3, -3, 3, 3), "rust2")
    rnd = random.Random(7)
    m.cylinder((0, 0, 4), 0.6, 3, "z", "olive2")
    blobs = [((0, 0, 8.5), (3.4, 3.4, 2.6)), ((0.8, -0.6, 10.5), (2.4, 2.4, 1.8)),
             ((-2.4, 1.6, 6.5), (1.8, 1.8, 1.4)), ((2.4, 2.0, 6.8), (1.6, 1.6, 1.2)),
             ((1.8, -2.6, 6.6), (1.5, 1.5, 1.2))]
    for (c, r) in blobs:
        m.ellipsoid(c, r, "banner")
    x, y, z = m._grid()
    leaf = m.g == M["banner"]
    noise = np.random.RandomState(3).rand(*m.g.shape)
    m.g[leaf & (noise < 0.18) & (z > 6)] = 0
    leaf = m.g == M["banner"]
    m.g[leaf & (noise > 0.72)] = M["olive"]
    h = m.heights()
    tops = (h >= 9)
    m.paint_top(tops & (np.random.RandomState(5).rand(m.sx, m.sy) < 0.35), "olive")
    for (fx, fy) in ((-1.5, 1.5), (1.5, -0.5), (0.5, 2.5)):
        i, j = K.idx(m, fx, fy)
        if rnd.random() < 1 and h[i, j] > 0:
            m.g[i, j, h[i, j] - 1] = M["orange"]
    return m


def build_bench():
    m = V.Model(14, 6, 6)
    for x0 in (-6, 4):
        m.box(x0, -2, 0, x0 + 2, 2, 2, "gunmetal")
    m.box(-7, -3, 2, 7, 1, 3, "white")
    m.box(-7, -3, 2, 7, -2, 3, "orange")
    m.paint_top(K.rect_mask(m, -7, -2, 7, 1), "white")
    m.paint_top(K.rect_mask(m, -6, -2, 6, 0), "white2")
    m.box(-7, 1, 2, 7, 3, 6, "gunmetal")
    m.box(-7, 1, 3, 7, 2, 5, "white")
    m.box(-7, 1, 4, 7, 2, 5, "orange")
    m.paint_top(K.rect_mask(m, -7, 1, 7, 3), "gunmetal2")
    m.anchor("seat", -3, -1)
    m.anchor("seat", 3, -1)
    return m


def _crate(m, x0, y0, z0, x1, y1, z1, mat, edge="gunmetal2", top=None):
    m.box(x0, y0, z0, x1, y1, z1, mat)
    X, Y = K.xy(m)
    corner = ((np.abs(X - x0 - 0.5) < 0.1) | (np.abs(X - x1 + 0.5) < 0.1)) & \
             ((np.abs(Y - y0 - 0.5) < 0.1) | (np.abs(Y - y1 + 0.5) < 0.1))
    m.g[corner, int(z0):int(z1)] = M[edge]
    ring = K.ring_of_rect(m, x0, y0, x1, y1)
    m.g[ring, int(z1) - 1] = M[edge]
    m.g[ring, int(z0)] = M[edge]
    if top:
        m.paint_top(K.rect_mask(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1), top)


def build_crates():
    m = V.Model(14, 12, 10)
    m.box(-7, -6, 0, 7, 6, 1, "gunmetal2")
    K.hazard(m, K.ring_of_rect(m, -7, -6, 7, 6))
    _crate(m, -6, -5, 1, 0, 1, 7, "orange", top="orange2")
    KI.face_cells(m, -4, -2, 3, 5, "white", j=1)
    _crate(m, -5, -4, 7, -1, 0, 10, "white", edge="steel2", top="white2")
    _crate(m, 1, -5, 1, 6, 0, 5, "white2", edge="gunmetal")
    KI.face_cells(m, 1, 6, 2, 3, "orange", j=1)
    _crate(m, 1, 1, 1, 5, 5, 4, "teal", edge="teal2", top="teal2")
    _crate(m, -6, 2, 1, -2, 5, 3, "blue", edge="blue2")
    K.vox(m, 3.5, -2.5, 5, "lamp_amber")
    m.anchor("lights", 3.5, -2.5)
    return m


def build_terminal():
    m = V.Model(6, 6, 13)
    L = KL.Lights()
    m.box(-3, -3, 0, 3, 3, 1, "gunmetal2")
    m.paint_top(K.ring_of_rect(m, -3, -3, 3, 3), "orange")
    m.box(-1, -1, 1, 1, 2, 8, "white")
    m.box(-1, -1, 4, 1, 2, 5, "orange")
    m.box(-3, -1, 8, 3, 2, 13, "gunmetal")
    m.box(-3, -2, 8, 3, -1, 11, "gunmetal")
    # stepped (slanted) screen, facing -y and up
    m.box(-2, -2, 9, 2, -1, 11, "cyan")
    m.box(-2, -2, 9, 2, -1, 10, "cyan_dim")
    m.box(-2, -1, 11, 2, 0, 12, "cyan")
    m.paint_top(K.rect_mask(m, -2, -1, 2, 0), "cyan_dim")
    m.paint_top(K.rect_mask(m, -3, 0, 3, 2), "gunmetal2")
    m.paint_top(K.rect_mask(m, -0.9, 0.5, 0.9, 1.5), "orange")
    L.add(m, 0.5, -1.5, 10, "cyan")
    L.finish(m, beacon=False)
    m.anchor("use", 0, -5)
    return m


def build_lamp():
    m = V.Model(4, 4, 14)
    L = KL.Lights()
    m.box(-2, -2, 0, 2, 2, 2, "gunmetal2")
    m.box(-2, -2, 1, 2, 2, 2, "orange")
    m.box(-2, -2, 2, 2, 2, 12, "window_dim")
    X, Y = K.xy(m)
    corner = (np.abs(np.abs(X) - 1.5) < 0.1) & (np.abs(np.abs(Y) - 1.5) < 0.1)
    m.g[corner, 2:12] = M["gunmetal"]
    m.g[:, :, 2] = np.where(m.g[:, :, 2] != 0, M["white"], 0)
    m.box(-2, -2, 12, 2, 2, 13, "gunmetal")
    m.box(-2, -2, 13, 2, 2, 14, "white2")
    L.add(m, -0.5, -0.5, 13, "lamp_amber")
    L.add(m, 0.5, 0.5, 13, "lamp_amber")
    m.g[K.rect_mask(m, -1, -1, 1, 1), 13] = M["lamp_amber"]
    L.finish(m, beacon=False)
    return m


# ================================================================ characters

STYLES = {
    "player": dict(boot="gunmetal", shin="white2", thigh="white", belt="gunmetal", torso="white",
                   pack="gunmetal", pad="orange", arm="white", hand="gunmetal", head="helmet"),
    "keeper": dict(boot="gunmetal2", shin="gunmetal", thigh="gunmetal", belt="orange2", torso="white2",
                   pack=None, pad=None, arm="white2", hand="ivory", head="headset"),
    "crew": dict(boot="gunmetal2", shin="steel2", thigh="steel", belt="gunmetal2", torso="steel",
                 pack=None, pad="steel2", arm="steel", hand="gunmetal2", head="cap"),
}


def _head_human(m, hair="gunmetal2"):
    KI.round_box(m, -3, -3, 14, 3, 3, 20, "ivory")
    x, y, z = m._grid()
    head = m.g == M["ivory"]
    hairm = head & ((z > 18) | (x < -1) | ((np.abs(y) > 2) & (z > 16.5)) | ((x < 0.5) & (z > 17)))
    m.g[hairm] = M[hair]
    # eyes and a cheek line on the +x face
    for yy in (-1.5, 1.5):
        i, j = K.idx(m, 2.5, yy)
        m.g[i, j, 16] = M["dark"]
    i, j = K.idx(m, 2.5, -0.5)
    m.g[i, j, 15] = M["ivory2"]
    i, j = K.idx(m, 2.5, 0.5)
    m.g[i, j, 15] = M["ivory2"]


def build_character(kind, pose, arms=True):
    s = STYLES[kind]
    m = V.Model(10, 8, 20)
    climb = pose.startswith("climb")
    if pose == "idle":
        fa, fb, aa, ab = 0.0, 0.0, 0.0, 0.0
    elif pose == "climb0":
        fa, fb, aa, ab = 0.0, 0.0, -1.5, 1.5
    elif pose == "climb1":
        fa, fb, aa, ab = 0.0, 0.0, 1.5, -1.5
    elif pose == "walk0":
        fa, fb, aa, ab = 2.0, -2.0, -1.5, 1.5
    elif pose == "walk0h":      # v0.57 in-betweens (half strides)
        fa, fb, aa, ab = 1.0, -1.0, -0.75, 0.75
    elif pose == "walk1h":
        fa, fb, aa, ab = -1.0, 1.0, 0.75, -0.75
    else:
        fa, fb, aa, ab = -2.0, 2.0, 1.5, -1.5
    # legs: A = +y side, B = -y side
    for (y0, y1, f) in (() if climb else ((1, 3, fa), (-3, -1, fb))):
        KI.limb(m, y0, y1, 2, 5, f, f * 0.5, 2, s["shin"])
        KI.limb(m, y0, y1, 5, 8, f * 0.5, 0, 2, s["thigh"])
        bx = int(round(f))
        lift = 1 if f < -0.5 else 0
        m.box(bx - 1, y0, lift, bx + 2, y1, 2, s["boot"])
        if lift:
            m.box(bx - 1, y0, 0, bx + 1, y1, 1, s["boot"])
    # hips / belt and torso
    m.box(-2, -3, 7, 2, 3, 8, s["belt"])
    m.box(-2, -3, 8, 2, 3, 13, s["torso"])
    m.box(-1, -1, 13, 1, 1, 14, "gunmetal")
    # arms
    for (y0, y1, a) in (((3, 4, aa), (-4, -3, ab)) if arms else ()):
        KI.limb(m, y0, y1, 7, 12, a, 0, 2, s["arm"])
        bx = int(round(a))
        m.box(bx - 1, y0, 5, bx + 1, y1, 7, s["hand"])
    if kind == "player":
        m.box(-3, -2, 8, -2, 2, 13, "gunmetal")
        m.box(-3, -1, 10, -2, 1, 12, "cyan_dim")
        m.box(1, -3, 7, 2, -1, 8, "lamp_amber")       # belt buckle lights
        K.vox(m, 1.5, 0.5, 11, "cyan")                 # chest lamp
        m.box(1, -3, 9, 2, 3, 10, "white2")
        for yy in ((-4, -2), (2, 4)):
            m.box(-2, yy[0], 11, 2, yy[1], 14, s["pad"])
            oy = yy[0] if yy[0] < 0 else yy[1] - 1      # outer row rises one more
            m.box(-2, oy, 14, 2, oy + 1, 15, s["pad"])
        # helmet
        KI.round_box(m, -3, -3, 14, 3, 3, 20, "white")
        x, y, z = m._grid()
        m.fill((z < 15) & (m.g == M["white"]), "gunmetal")
        m.box(2, -2, 15, 3, 2, 18, "window")
        m.box(2, -2, 17, 3, 2, 18, "lamp_amber")
        m.box(1, -3, 15, 3, -2, 18, "window_dim", only_solid=True)
        m.box(1, 2, 15, 3, 3, 18, "window_dim", only_solid=True)
        m.paint_top(K.rect_mask(m, -3, -1, 3, 1), "orange")
        m.box(-3, -1, 16, -2, 1, 18, "cyan_dim", only_solid=True)
        if climb:
            _climb_legs(m, s, raised_a=(pose == "climb0"))
    elif kind == "keeper":
        # overalls: gunmetal bib + orange apron on the front, straps
        m.box(-2, -3, 7, 2, 3, 10, "gunmetal")
        m.box(1, -2, 3, 2, 2, 12, "orange")
        m.box(1, -2, 3, 2, 2, 4, "orange2")
        m.box(-2, -2, 10, 2, -1, 13, "gunmetal")
        m.box(-2, 1, 10, 2, 2, 13, "gunmetal")
        m.box(1, -1, 9, 2, 1, 10, "white")             # apron pocket
        for yy in ((-4, -3), (3, 4)):
            m.box(-1, yy[0], 11, 1, yy[1], 13, "white2")
        _head_human(m, hair="rust2")
        # headset: band over the top, cyan ear cups, mic boom
        m.box(-1, -3, 19, 0, 3, 20, "cyan_dim")
        for yy in ((-4, -3), (3, 4)):
            m.box(-1, yy[0], 15, 1, yy[1], 18, "cyan")
        m.box(-1, -3, 18, 0, 3, 19, "cyan_dim", only_solid=True)
        m.box(1, -4, 15, 3, -3, 16, "gunmetal")
        K.vox(m, 2.5, -3.5, 15, "cyan")
    else:  # crew
        x, y, z = m._grid()
        torso = (z >= 8) & (z < 13) & (np.abs(y) < 3)
        m.fill(torso & (np.abs(np.abs(y) - 1.5) < 0.6), "cyan_dim", only_solid=True)
        m.box(-2, -3, 12, 2, 3, 13, "steel2")
        for yy in ((-4, -3), (3, 4)):
            m.box(-1, yy[0], 11, 1, yy[1], 13, s["pad"])
            m.box(-1, yy[0], 9, 1, yy[1], 10, "cyan_dim", only_solid=True)
        m.box(-2, -3, 7, 2, 3, 8, "gunmetal2")
        K.vox(m, 1.5, -2.5, 11, "cyan")
        _head_human(m, hair="dark")
        # cap with forward brim
        m.box(-3, -3, 19, 3, 3, 20, "steel2")
        x, y, z = m._grid()
        m.fill((z > 18) & (z < 19) & (m.g != 0), "steel2")
        m.box(3, -2, 18, 5, 2, 19, "steel2")
        KI.round_box(m, -3, -3, 19, 3, 3, 20, "steel2", r=0)
        m.box(-3, -1, 19, 3, 0, 20, "cyan_dim")
    m.extra["facing"] = "+x"
    return m


# ================================================================ two-floor exchange (mezzanine kit)
# Mezzanine deck surface at z = DECK_Z (24 voxels = 36 wu) on the north half
# of the hall; vx_int_stairs links the floors.

DECK_Z = 24


def build_deck_front():
    """South facade of the mezzanine (16 x 4 x 24), detail on -y: tile-edge
    columns, recessed amber band, fascia lip with a row of downlights."""
    m = V.Model(16, 4, DECK_Z)
    L = KL.Lights()
    m.box(-8, -2, 0, 8, 2, DECK_Z, "gunmetal2")
    # panels recessed one (row j=1), lip stays at j=0
    KI.face_cells(m, -6, 6, 2, 19, 0, j=0)
    KI.face_cells(m, -6, 6, 2, 11, "white", j=1)
    KI.face_cells(m, -6, 6, 14, 19, "white", j=1)
    KI.face_cells(m, -6, 6, 2, 3, "white2", j=1)
    KI.face_cells(m, -6, 6, 17, 18, "orange", j=1)
    KI.face_cells(m, -0.9, -0.1, 3, 11, "white2", j=1)
    KI.face_cells(m, -0.9, -0.1, 14, 17, "white2", j=1)
    # recessed lit band (two deep) with amber lamps
    KI.face_cells(m, -6, 6, 11, 14, 0, j=1)
    KI.face_cells(m, -6, 6, 11, 14, "gunmetal", j=2)
    KI.face_cells(m, -6, 6, 12, 13, "window_dim", j=2)
    for x in (-4.5, -1.5, 1.5, 4.5):
        L.add(m, x, 0.5, 12, "lamp_amber")
    # structural columns at the tile edges (2 + 2 when tiled)
    for x0 in (-8, 6):
        m.box(x0, -2, 0, x0 + 2, 2, DECK_Z, "gunmetal")
        KI.face_cells(m, x0, x0 + 2, 0, 2, "gunmetal2")
        KI.face_cells(m, x0, x0 + 2, 11, 12, "orange2")
        xb = x0 + (1 if x0 < 0 else 0)
        for z in (4, 8, 15):
            KI.face_cells(m, xb, xb + 1, z, z + 1, "steel")
    L.add(m, -6.5, -1.5, 9, "cyan")
    L.add(m, 6.5, -1.5, 9, "cyan")
    # fascia (under-lip edge, white face, orange line, steel top edge)
    KI.face_cells(m, -8, 8, 19, 20, 0, j=0)
    KI.face_cells(m, -8, 8, 20, 21, "gunmetal", j=0)
    KI.face_cells(m, -8, 8, 21, 23, "white", j=0)
    KI.face_cells(m, -8, 8, 22, 23, "orange", j=0)
    KI.face_cells(m, -8, 8, 23, 24, "steel", j=0)
    KI.face_cells(m, -6, 6, 19, 20, "gunmetal2", j=1)
    for x in (-5.5, -2.5, 0.5, 3.5):
        L.add(m, x, -1.5, 19, "lamp_white")
        K.vox(m, x + 1, -1.5, 19, "lamp_white")
    m.paint_top(K.rect_mask(m, -8, -2, 8, 2), "gunmetal2")
    m.paint_top(K.rect_mask(m, -8, -2, 8, -1), "steel")
    m.paint_top(K.rect_mask(m, -8, -1, 8, 0), "orange")
    L.finish(m, beacon=False)
    return m


def build_deck_slab():
    """Raised deck tile: 16 x 16 x 24 solid block, top 2 layers = floor plate,
    gunmetal structure sides (ribs, a steel band under the plate)."""
    m = V.Model(16, 16, DECK_Z)
    m.box(-8, -8, 0, 8, 8, DECK_Z - 2, "gunmetal")
    m.g[:, :, DECK_Z - 2:DECK_Z] = build_floor().g
    edge = K.ring_of_rect(m, -8, -8, 8, 8)
    X, Y = K.xy(m)
    rib = edge & ((np.floor(X + 8) % 4 == 0) | (np.floor(Y + 8) % 4 == 0))
    m.g[rib, 2:DECK_Z - 3] = M["gunmetal2"]
    m.g[edge, 0:2] = M["gunmetal2"]
    m.g[edge, DECK_Z - 3] = M["steel2"]
    m.g[edge, 10] = M["gunmetal2"]
    return m


def _rail(L=16):
    """Glass railing along x: 2 deep, 6 tall, posts at the tile joint and centre."""
    m = V.Model(L, 2, 6)
    h = L / 2.0
    m.box(-h, -1, 0, h, 1, 1, "gunmetal2")
    m.box(-h, 0, 1, h, 1, 5, "glass")
    X, _Y = K.xy(m)
    for i in range(m.sx):
        for z in range(1, 5):
            if (i + z) % 7 in (0, 1) and (i // 7) % 2 == 0:
                m.g[i, 1, z] = M["solar_line"]
    for x0 in (-h, -0.5, h - 1):
        m.box(x0, -1, 0, x0 + 1, 1, 6, "gunmetal")
    m.box(-h, -1, 5, h, 1, 6, "white")
    m.paint_top(K.rect_mask(m, -h, 0, h, 1), "orange")
    for x0 in (-h, -0.5, h - 1):
        m.paint_top(K.rect_mask(m, x0, -1, x0 + 1, 1), "steel")
    return m


def build_rail():
    return _rail(16)


def build_rail_side():
    a = _rail(16)
    m = V.Model(2, 16, 6)
    m.g = np.ascontiguousarray(a.g.transpose(1, 0, 2))
    return m


def build_stairs(w=16):
    """Straight stair, w wide (16; vx_int_stairs_wide 32) x 32 deep: z=0 at
    the south (-y) end up to the mezzanine (z=24) at the north end; 12 steps
    of 2, orange nosing, gunmetal stringers with a cyan tread glow and small
    handrails."""
    rise, steps = DECK_Z, 12
    hw = w // 2
    m = V.Model(w, 32, DECK_Z + 6)
    X, Y = K.xy(m)
    J = np.floor(Y + 16).astype(int)
    k = np.minimum(J * steps // 32, steps - 1)
    H = 2 * (k + 1)
    first = np.zeros_like(J, bool)
    first[:, 1:] = k[:, 1:] != k[:, :-1]
    first[:, 0] = True
    inner = np.abs(X) < hw - 2
    for i in range(m.sx):
        for j in range(m.sy):
            h = H[i, j]
            if inner[i, j]:
                m.g[i, j, 0:h] = M["gunmetal2"]
                m.g[i, j, h - 1] = M["steel"] if h < rise else M["deck"]
                if first[i, j]:
                    m.g[i, j, h - 1] = M["orange"]       # nosing
                    m.g[i, j, h - 2] = M["dark"]         # shadowed riser
                elif first[i, min(j + 1, m.sy - 1)] and h < rise:
                    m.g[i, j, h - 1] = M["steel2"]       # back of the tread
            else:
                hs = min(h + 2, rise + 2)
                m.g[i, j, 0:hs] = M["gunmetal"]
                m.g[i, j, hs - 1] = M["white2"]
                if abs(X[i, j]) < hw - 1:
                    m.g[i, j, h] = M["cyan_dim"]
                # handrail: posts every 8 rows, continuous rail 4 above the cheek
                if abs(X[i, j]) > hw - 1:
                    if j % 8 == 3 or j == m.sy - 1:
                        m.g[i, j, hs:hs + 3] = M["gunmetal2"]
                    m.g[i, j, hs + 3] = M["white"]
                    if first[i, j]:
                        m.g[i, j, hs + 3] = M["orange"]
    # south face of the stringers (seen first)
    for x0 in (-hw, hw - 2):
        m.box(x0, -16, 0, x0 + 2, -15, 1, "gunmetal2")
    m.anchor("bottom", 0, -16)
    m.anchor("top", 0, 16)
    m.extra["rise"] = rise
    return m


def _low_wall2(h=7):
    """Partition wall 16 x 4 x h: white faces, gunmetal skirting and joint
    posts, orange cap (recoloured per shop)."""
    m = V.Model(16, 4, h)
    m.box(-8, -2, 0, 8, 2, h, "gunmetal2")
    for j in (0, 3):
        m.g[:, j, 1:h - 1] = M["white"]
        m.g[:, j, 0] = M["gunmetal2"]
        m.g[:, j, h - 2] = M["white2"]
    X, _Y = K.xy(m)
    seam = np.abs(X[:, 0] + 0.0) < 0.6
    m.g[np.nonzero(seam)[0][:1], 0, 1:h - 2] = M["white2"]
    m.g[np.nonzero(seam)[0][:1], 3, 1:h - 2] = M["white2"]
    for x in (-4.5, 3.5):
        i, _j = K.idx(m, x, 0)
        m.g[i:i + 2, 0, 0] = M["cyan_dim"]
        m.g[i:i + 2, 3, 0] = M["cyan_dim"]
    m.g[:, :, h - 1] = M["gunmetal"]
    m.g[:, 1:3, h - 1] = M["orange"]
    for x0 in (-8, 7):
        m.box(x0, -2, 0, x0 + 1, 2, h, "gunmetal")
        m.paint_top(K.rect_mask(m, x0, -2, x0 + 1, 2), "steel")
    return m


def build_wall_low():
    return _low_wall2(7)


def build_wall_low_side():
    a = _low_wall2(7)
    m = V.Model(4, 16, 7)
    m.g = np.ascontiguousarray(a.g.transpose(1, 0, 2))
    return m


def build_doorway():
    """Shop-front partition with a centred 8-voxel door gap and two lamp posts."""
    m = _low_wall2(7)
    L = KL.Lights()
    X, _Y = K.xy(m)
    gap = np.abs(X[:, 0]) < 4
    m.g[gap] = 0
    for x0 in (-6, 4):
        m.box(x0, -2, 0, x0 + 2, 2, 7, "gunmetal")
        m.box(x0, -2, 0, x0 + 2, 2, 1, "gunmetal2")
        m.paint_top(K.rect_mask(m, x0, -2, x0 + 2, 2), "steel")
        xi = x0 + 1.5 if x0 < 0 else x0 + 0.5           # inner column (gap side)
        for yy in (-1.5, 1.5):
            for z in range(1, 6):
                K.vox(m, xi, yy, z, "cyan_dim")
        L.add(m, xi, -0.5, 6, "cyan")
        L.add(m, xi, 0.5, 6, "cyan")
    L.finish(m, beacon=False)
    m.anchor("door", 0, 0)
    return m


def build_mat():
    m = V.Model(12, 8, 1)
    m.box(-6, -4, 0, 6, 4, 1, "gunmetal2")
    X, Y = K.xy(m)
    m.g[K.ring_of_rect(m, -6, -4, 6, 4), 0] = M["orange"]
    ribs = K.rect_mask(m, -5, -3, 5, 3) & (np.floor(X + 6) % 2 == 0)
    m.g[ribs, 0] = M["dark"]
    # chevron pointing north (into the shop)
    chev = (np.abs(np.abs(X) - (1.5 - Y)) < 0.6) & (np.abs(Y) < 2)
    m.g[chev, 0] = M["orange2"]
    return m


# ---------------------------------------------------------------- animated characters


def _repose(src, sz, split, drop=0, shift=None):
    """Copy src into a new model of height sz: layers >= split move down by
    `drop` and forward (+x) by shift(z) voxels (lean); lower layers stay."""
    m = V.Model(src.sx, src.sy, sz)
    for z in range(src.sz):
        layer = src.g[:, :, z]
        if z < split:
            m.g[:, :, z] = layer
            continue
        dx = shift(z) if shift else 0
        lay = np.zeros_like(layer)
        if dx > 0:
            lay[dx:] = layer[:-dx]
        else:
            lay[:] = layer
        nz = z - drop
        if 0 <= nz < sz:
            sel = lay != 0
            m.g[:, :, nz][sel] = lay[sel]
    m.extra.update(src.extra)
    return m


def _arm_down(m, side, dz=0, a=0.0, x_sh=0):
    s = STYLES["keeper"]
    y0, y1 = (3, 4) if side > 0 else (-4, -3)
    KI.limb(m, y0, y1, 7 - dz, 12 - dz, a + x_sh, x_sh, 2, s["arm"])
    bx = int(round(a + x_sh))
    m.box(bx - 1, y0, 5 - dz, bx + 1, y1, 7 - dz, s["hand"])


def _arm_up(m, hx):
    """-y arm raised high (the side the camera sees), hand at x = hx."""
    s = STYLES["keeper"]
    KI.limb(m, -4, -3, 11, 18, 0, hx, 2, s["arm"])
    bx = int(round(hx))
    m.box(bx - 1, -4, 18, bx + 1, -3, 21, s["hand"])
    K.vox(m, bx - 0.5, -3.5, 20, "ivory2")


def build_keeper(pose):
    base = build_character("keeper", "idle", arms=False)
    if pose == "idle0":
        m = _repose(base, 20, 99)
        _arm_down(m, 1)
        _arm_down(m, -1)
    elif pose == "idle1":                         # breathe out: torso, head, shoulders down one
        m = _repose(base, 20, 9, drop=1)
        _arm_down(m, 1, dz=1, a=-0.5)
        _arm_down(m, -1, dz=1, a=-0.5)
    elif pose in ("wave0", "wave1"):
        m = _repose(base, 21, 99)
        _arm_down(m, 1)
        _arm_up(m, -1.5 if pose == "wave0" else 2.5)
    elif pose == "bow":                           # lean forward, head lowered, hands clasped in front
        m = _repose(base, 20, 10, drop=2, shift=lambda z: 1 if z < 13 else 2)
        for (y0, y1) in ((2, 4), (-4, -2)):
            KI.limb(m, y0, y1, 6, 11, 3, 1, 2, "white2")
        m.box(2, -2, 5, 4, 2, 7, "ivory")
    elif pose == "point":                         # -y arm presenting along +x
        m = _repose(base, 20, 99)
        _arm_down(m, 1)
        m.box(-1, -4, 11, 4, -3, 13, "white2")
        m.box(4, -4, 11, 5, -3, 13, "ivory")
        m.box(3, -3, 11, 5, -2, 12, "ivory")
        K.vox(m, 4.5, -3.5, 13, "ivory")
    else:
        raise ValueError(pose)
    m.extra["facing"] = "+x"
    return m


def _climb_legs(m, s, raised_a=True):
    """Player climbing a step: one knee high (foot up and forward on the
    next tread), the other leg straight and planted."""
    for (y0, y1, up) in ((1, 3, raised_a), (-3, -1, not raised_a)):
        if up:
            m.box(2, y0, 3, 5, y1, 5, s["boot"], only_empty=True)       # foot on the step
            m.box(2, y0, 5, 4, y1, 8, s["shin"], only_empty=True)       # shin up to the knee
            m.box(0, y0, 7, 4, y1, 9, s["thigh"], only_empty=True)      # thigh forward
            m.box(3, y0, 8, 4, y1, 9, s["pad"], only_empty=True)        # knee pad
        else:
            m.box(-1, y0, 0, 2, y1, 2, s["boot"], only_empty=True)
            m.box(-1, y0, 2, 1, y1, 5, s["shin"], only_empty=True)
            m.box(-1, y0, 5, 1, y1, 8, s["thigh"], only_empty=True)


# ================================================================ trade exchange hall
# Dark premium expo / ship-dealer hall. "orange" / "orange2" are recoloured
# per brand by the game (livery): every brand accent below uses them.


def _platform(m, r, h, L, ring_r):
    """Round display platform of radius r, h tall (top layer h-1), with a
    1-voxel lower step ring (r-1..r, height 1)."""
    KI.disc_slab(m, 0, 0, r, 0, 1, "gunmetal2", r0=r - 1.0)           # step ring
    m.g[K.disc_mask(m, 0, 0, r - 1.0, r), 0] = M["gunmetal"]
    body = KI.disc_slab(m, 0, 0, r - 1.0, 0, h, "gunmetal2")
    # edge face: dark kick, livery band, gunmetal lip
    for z in range(h):
        s = m.g[:, :, z] != 0
        shell = body & ~K.erode(body, 1)
        if z == 0:
            continue                                                  # hidden by the step
        mat = "orange" if z >= h - 2 else "orange2"
        m.g[shell & s, z] = M[mat]
    top = h - 1
    m.g[body & K.erode(body, 1), top] = M["dark"]
    m.g[body & ~K.erode(body, 1), top] = M["orange"]
    m.g[K.erode(body, 1) & ~K.erode(body, 2), top] = M["gunmetal"]
    # faint radial panel seams + a concentric seam
    KI.radial_seams(m, 0, 0, 3.0, ring_r - 1.5, 12, top, "gunmetal2", phase=math.pi / 12)
    m.g[K.disc_mask(m, 0, 0, r * 0.45, r * 0.45 + 0.8) & body, top] = M["gunmetal2"]
    m.g[K.disc_mask(m, 0, 0, 2.6), top] = M["gunmetal2"]
    # inset glowing light ring (bright core, dim halo)
    m.g[K.disc_mask(m, 0, 0, ring_r - 1.0, ring_r + 2.0), top] = M["cyan_dim"]
    m.g[K.disc_mask(m, 0, 0, ring_r, ring_r + 1.0), top] = M["cyan"]
    for k in range(12):
        a = (k + 0.5) * math.tau / 12
        L.add(m, (ring_r + 0.5) * math.cos(a), (ring_r + 0.5) * math.sin(a), top, "cyan")
    return body


def build_platform():
    """Round raised display platform, diameter 64, 3 tall."""
    m = V.Model(64, 64, 3)
    L = KL.Lights()
    _platform(m, 32, 3, L, ring_r=27)
    L.finish(m, beacon=False)
    m.anchor("centre", 0, 0)
    m.extra["top_z"] = 3
    return m


def build_platform_hero():
    """Hero platform, diameter 96, 4 tall, hazard rim segment on the south
    edge and four slender clamp pylons on the diagonals (lamps on top)."""
    m = V.Model(96, 96, 19)
    L = KL.Lights()
    body = _platform(m, 48, 4, L, ring_r=42)
    # hazard-striped rim segment on the south (camera) side: top + edge face
    X, Y = K.xy(m)
    ang = np.degrees(np.arctan2(Y, X))
    seg = (ang > -120) & (ang < -60) & K.disc_mask(m, 0, 0, 44.5, 47.0)
    K.hazard(m, seg & body)
    shell = body & ~K.erode(body, 1)
    sseg = (ang > -120) & (ang < -60) & shell
    s = (np.floor(X) + 2 * 0) % 4 < 2
    for z in (1, 2):
        m.g[sseg & s, z] = M["hazard"]
        m.g[sseg & ~s, z] = M["hazard_k"]
    # clamp pylons at the diagonals
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        px, py = 40 * math.cos(a), 40 * math.sin(a)
        bx, by = round(px), round(py)
        m.box(bx - 2, by - 2, 4, bx + 2, by + 2, 6, "gunmetal")             # foot
        m.paint_top(K.rect_mask(m, bx - 2, by - 2, bx + 2, by + 2), "gunmetal2")
        m.box(bx - 1, by - 1, 6, bx + 1, by + 1, 18, "steel2")               # mast
        m.box(bx - 1, by - 1, 9, bx + 1, by + 1, 10, "orange")
        m.box(bx - 1, by - 1, 15, bx + 1, by + 1, 16, "orange2")
        # clamp arm pointing in toward the centre
        ux, uy = -math.cos(a), -math.sin(a)
        for t in range(1, 5):
            K.vox(m, bx + ux * (t + 0.5), by + uy * (t + 0.5), 14, "gunmetal")
            K.vox(m, bx + ux * (t + 0.5), by + uy * (t + 0.5), 13, "gunmetal2")
        K.vox(m, bx + ux * 4.5, by + uy * 4.5, 12, "cyan_dim")
        m.box(bx - 1, by - 1, 17, bx + 1, by + 1, 18, "gunmetal")
        for (dx, dy) in ((-0.5, -0.5), (0.5, 0.5), (-0.5, 0.5), (0.5, -0.5)):
            L.add(m, bx + dx, by + dy, 18, "lamp_white" if dx == dy else "lamp_amber")
    L.finish(m, beacon=False)
    m.anchor("centre", 0, 0)
    m.extra["top_z"] = 4
    return m


def build_ringlight():
    """Overhead oval ring light 80 x 56, 3 thick: gunmetal outer rim, wide
    lamp band, thin inner lip (hung high above the hero platform)."""
    m = V.Model(80, 56, 3)
    L = KL.Lights()
    outer = KI.ellipse_mask(m, 40, 28)
    rim_in = KI.ellipse_mask(m, 38, 26)
    band_in = KI.ellipse_mask(m, 34.5, 22.5)
    hole = KI.ellipse_mask(m, 33.5, 21.5)
    m.g[outer & ~hole, :] = M["gunmetal2"]
    m.g[outer & ~rim_in, 2] = M["gunmetal"]
    m.g[rim_in & ~band_in, :] = M["lamp_white"]
    core = KI.ellipse_mask(m, 37, 25) & ~KI.ellipse_mask(m, 35.5, 23.5)
    m.g[(rim_in & ~band_in) & ~core, 2] = M["white"]       # diffuser edges
    m.g[band_in & ~hole, 2] = M["gunmetal"]
    m.g[band_in & ~hole, 0:2] = M["steel2"]
    # hanger lugs on the rim
    for (x, y) in ((-39.5, 0), (39.5, 0), (0, 27.5), (0, -27.5)):
        K.vox(m, x, y, 2, "steel")
    for k in range(16):
        a = (k + 0.5) * math.tau / 16
        L.add(m, 36.2 * math.cos(a), 24.2 * math.sin(a), 2, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_banner():
    """Freestanding brand totem 8 x 4 x 34: dark body, livery emblem
    (diamond over stacked chevrons) on the -y face, lit cap."""
    m = V.Model(8, 4, 34)
    L = KL.Lights()
    m.box(-4, -2, 0, 4, 2, 2, "gunmetal")                     # plinth
    m.paint_top(K.rect_mask(m, -4, -2, 4, 2), "gunmetal2")
    m.box(-3, -1, 2, 3, 2, 32, "dark")                        # body
    m.box(-4, -2, 2, -3, 2, 32, "gunmetal2")                  # edge rails
    m.box(3, -2, 2, 4, 2, 32, "gunmetal2")
    m.box(-3, -2, 2, 3, -1, 32, "dark")
    KI.face_cells(m, -4, -3, 2, 32, "gunmetal")
    KI.face_cells(m, 3, 4, 2, 32, "gunmetal")
    KI.face_cells(m, -3, 3, 2, 3, "cyan_dim")                 # foot glow
    emblem = [
        "..AA..",
        ".AAAA.",
        "AABBAA",
        "AABBAA",
        ".AAAA.",
        "..AA..",
        "......",
        "A....A",
        "AA..AA",
        ".AAAA.",
        "..AA..",
        "......",
        "B....B",
        "BB..BB",
        ".BBBB.",
        "..BB..",
        "......",
        "B....B",
        "BB..BB",
        ".BBBB.",
        "..BB..",
    ]
    KI.pixel_face(m, -3, 29, emblem, {"A": "orange", "B": "orange2"})
    # side accent lines (wrap the camera-facing corners)
    m.box(-4, -2, 6, -3, 2, 7, "orange2")
    m.box(3, -2, 6, 4, 2, 7, "orange2")
    # lit cap
    m.box(-4, -2, 32, 4, 2, 33, "gunmetal")
    m.box(-4, -2, 33, 4, 2, 34, "gunmetal2")
    m.g[K.rect_mask(m, -3, -1, 3, 1), 33] = M["lamp_white"]
    KI.face_cells(m, -3, 3, 32, 33, "orange")
    for x in (-1.5, 1.5):
        L.add(m, x, -0.5, 33, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_screen():
    """Giant wall screen 64 x 3 x 32 standing on z=0, scene on the -y face:
    space gradient, stars, planet arc (lower right), white/livery ship with
    cyan engine glow."""
    m = V.Model(64, 3, 32)
    L = KL.Lights()
    m.box(-32, -1.5, 0, 32, 1.5, 32, "gunmetal")
    m.box(-32, 0.5, 0, 32, 1.5, 32, "gunmetal2")
    # screen surface recessed one row (j=1), frame on j=0
    x0, x1, z0, z1 = -30, 30, 3, 30
    X, _Y = K.xy(m)
    xs = X[:, 0]
    cols = (xs > x0) & (xs < x1)
    rnd = random.Random(11)
    nr = np.random.RandomState(12)
    for i in np.nonzero(cols)[0]:
        for z in range(z0, z1):
            t = (z - z0) / (z1 - z0 - 1)                       # 0 bottom .. 1 top
            v = t + (nr.rand() - 0.5) * 0.18
            mat = "engine_dim" if v < 0.18 else ("solar" if v < 0.55 else ("blue2" if v < 0.75 else "glass"))
            if v > 0.9:
                mat = "dark"
            m.g[i, 0, z] = 0
            m.g[i, 1, z] = M[mat]
    # stars
    for _ in range(46):
        x = rnd.uniform(x0 + 1, x1 - 1)
        z = rnd.randint(z0 + 4, z1 - 1)
        i, _j = K.idx(m, x, 0)
        m.g[i, 1, z] = M["lamp_white"] if rnd.random() < 0.35 else M["white2"]
    # planet arc, lower right corner
    for i in np.nonzero(cols)[0]:
        for z in range(z0, z1):
            d = math.hypot(xs[i] - 34, (z - (-8)) * 1.0)
            if d < 25.5:
                band = int((z + xs[i] * 0.35) / 2.5) % 3
                mat = ("teal2", "blue2", "tractor_dim")[band] if d < 23.5 else ("blue" if d < 24.5 else "cyan_dim")
                if d < 23.5 and xs[i] - 34 + (z + 8) * 0.4 > 6:
                    mat = "dark" if d < 20 else "blue2"           # terminator shadow
                m.g[i, 1, z] = M[mat]
    # ship silhouette pointing +x, raised to the face row (j=0)
    ship = [
        "....................HH......",
        "..................HHWWWH....",
        "...EECGGGHHHHHHHHHWWWWWWH...",
        "..EEECGWWWWWWWWWWWWWWWWWWHH.",
        ".EEEECGWWWOOOOOOOOOOWWWWWVVH",
        ".EEEECGWWWWWWWWWWWWWWWWWWVV.",
        "..EEECGSSSSSSSSSSSSSSSSSSS..",
        "...EECGGGSSSSSSSSSSSSSSS....",
        "..................SSSSS.....",
        "....................SS......",
    ]
    ship = [r.replace("E", "e", 1) for r in ship]
    cmap = {"W": "white", "S": "white2", "H": "lamp_white", "V": "glass", "O": "orange",
            "G": "gunmetal", "C": "cyan", "E": "cyan_dim", "e": "engine_dim"}
    KI.pixel_face(m, -24, 24, ship, cmap, j=1)
    # frame details: lit bottom edge, livery tab, top light line
    KI.face_cells(m, -26, 26, 1, 2, "cyan_dim")
    KI.face_cells(m, -3, 3, 0, 1, "orange")
    m.paint_top(K.rect_mask(m, -30, -1.5, 30, -0.5), "gunmetal2")
    m.paint_top(K.rect_mask(m, -28, 0, 28, 1), "orange2")
    for x in (-24.5, -8.5, 8.5, 24.5):
        L.add(m, x, -1.5, 1, "cyan_dim")
    L.add(m, -18.5, -0.5, 20, "cyan")
    L.finish(m, beacon=False)
    return m


def _hall_floor(m):
    """Dark gunmetal hall tile: plain top, a recessed 1-voxel seam only on
    the west (-x) and south (-y) edges (so tiling gives one seam per joint)."""
    m.box(-8, -8, 0, 8, 8, 2, "gunmetal2")
    # v0.38: a soft flush seam a shade lighter, not a sunk dark groove, so
    # a floor reads as one calm surface rather than a grid
    seam = K.rect_mask(m, -8, -8, -7, 8) | K.rect_mask(m, -8, -8, 8, -7)
    m.g[seam, 1] = M["floor"]
    X, Y = K.xy(m)
    return X, Y


def build_floor_dark():
    m = V.Model(16, 16, 2)
    _hall_floor(m)
    return m


def build_floor_line():
    """Light line along x through row j=8 (voxel y 0..1, just north of the
    centre); runs west edge to east edge."""
    m = V.Model(16, 16, 2)
    _hall_floor(m)
    line = K.rect_mask(m, -8, 0, 8, 1)
    m.g[line, 1] = M["window"]
    m.g[line, 0] = M["window_dim"]
    return m


def build_floor_line_corner():
    """Light line turning 90 degrees: from the WEST (-x) edge along row j=8
    (voxel y 0..1) to column i=7 (x -1..0), then down column i=7 to the
    SOUTH (-y voxel = game +y, camera side) edge."""
    m = V.Model(16, 16, 2)
    _hall_floor(m)
    line = K.rect_mask(m, -8, 0, 0, 1) | K.rect_mask(m, -1, -8, 0, 1)
    m.g[line, 1] = M["window"]
    m.g[line, 0] = M["window_dim"]
    return m


HALL_FONT = {
    "N": ["111", "101", "101", "101", "101"],
    "O": ["111", "101", "101", "101", "111"],
    "D": ["110", "101", "101", "101", "110"],
    "L": ["100", "100", "100", "100", "111"],
    "E": ["111", "100", "110", "100", "111"],
    "S": ["111", "100", "111", "001", "111"],
}


def build_noodlebar():
    """Street-food bar 48 x 14 x 22: counter facing -y with five stools,
    striped red awning, hanging amber lanterns, red neon NOODLES sign on top,
    steaming pots on the back counter. (Awning/sign use fixed reds, not the
    livery orange, so the stall keeps its own colours.)"""
    m = V.Model(48, 14, 22)
    L = KL.Lights()
    # back counter (cook side) with pots
    m.box(-22, 3, 0, 22, 7, 7, "gunmetal2")
    m.paint_top(K.rect_mask(m, -22, 3, 22, 7), "steel2")
    for (px, r) in ((-15, 2.2), (-8, 1.8), (8, 2.2), (15, 1.8)):
        m.cylinder((px, 5, 7), r, 3, "z", "steel")
        KI.disc_layer(m, px, 5, r - 0.9, r, 9, "steel2")
        KI.disc_layer(m, px, 5, 0, r - 0.9, 9, "ivory2")       # broth
        K.vox(m, px + 0.5, 5.5, 6, "ember")                    # burner glow under
        for (dx, dz) in ((0, 11), (0.6, 12), (-0.6, 13), (0.4, 14)):
            if rnd_ok(px, dz):
                K.vox(m, px + dx, 5, dz, "white")
        K.vox(m, px - 0.5, 4.5, 10, "white2")
    # wok burner glow
    m.box(-2, 4, 7, 2, 6, 8, "gunmetal")
    m.g[K.rect_mask(m, -1, 4.5, 1, 5.5), 7] = M["furnace"]
    L.add(m, 0.5, 5, 7, "furnace")
    # front counter (customer side), facing -y
    m.box(-21, -3, 0, 21, 1, 1, "dark")
    m.box(-21, -3, 1, 21, 1, 7, "gunmetal2")
    KI.face_cells(m, -21, 21, 3, 4, "red2")
    KI.face_cells(m, -20, 20, 1, 2, "window_dim")              # foot glow
    for x in range(-18, 19, 6):
        KI.face_cells(m, x - 0.5, x + 0.5, 4, 7, "rusty")      # slat joints
    m.box(-22, -4, 7, 22, 1, 8, "rusty")                        # wooden top
    m.paint_top(K.rect_mask(m, -22, -4, 22, 1), "ochre2")
    m.paint_top(K.rect_mask(m, -22, -4, 22, -3), "ochre")
    # bowls + chopsticks on the counter
    for bx in (-16, -8, 0, 8, 16):
        K.vox(m, bx + 0.5, -1.5, 8, "white")
        K.vox(m, bx - 0.5, -1.5, 8, "white2")
    # stools (red seats) in front
    seats = []
    for sx in (-16, -8, 0, 8, 16):
        m.box(sx - 0.5, -6.5, 0, sx + 0.5, -5.5, 4, "steel2")
        m.box(sx - 1, -7, 4, sx + 1, -5, 5, "red")
        m.paint_top(K.rect_mask(m, sx - 1, -7, sx + 1, -5), "red2")
        seats.append((sx, -6))
    # awning posts and the striped awning (slopes down toward -y)
    for x in (-23, 22):
        m.box(x, 6, 0, x + 1, 7, 17, "gunmetal")
        m.box(x, -3, 7, x + 1, -2, 14, "gunmetal")
    X, Y = K.xy(m)
    for y in range(-3, 7):
        z = 14 + (y + 3) // 3
        stripe = (np.floor(X[:, 0] + 24) // 4) % 2 == 0
        for i in range(m.sx):
            mat = "red" if stripe[i] else "rust"
            if y == -3:
                mat = "red2" if stripe[i] else "rust2"
            jj = y + 7
            m.g[i, jj, z] = M[mat]
            m.g[i, jj, z - 1] = M["red_dark"] if y > -3 else M[mat]
    # scalloped valance on the front edge
    for i in range(m.sx):
        if i % 4 in (1, 2):
            m.g[i, 4, 12] = M["red2"] if (i // 4) % 2 == 0 else M["rust2"]
    # neon sign block on top
    m.box(-15, 2, 16, 15, 4, 22, "dark")
    m.box(-15, 1, 16, 15, 2, 22, "gunmetal2")
    KI.face_cells(m, -15, 15, 16, 22, "gunmetal2", j=8)
    sign_j = 8
    word = "NOODLES"
    xw = -13.5
    for k, ch in enumerate(word):
        for r, row in enumerate(HALL_FONT[ch]):
            for c, bit in enumerate(row):
                if bit == "1":
                    i, _j = K.idx(m, xw + k * 4 + c, 0)
                    m.g[i, sign_j, 21 - r] = M["red_glow"]
    m.paint_top(K.rect_mask(m, -15, 1, 15, 2), "red_glow_dim")
    m.paint_top(K.rect_mask(m, -15, 2, 15, 4), "gunmetal2")
    for x in (-10.5, -2.5, 5.5):
        L.add(m, x, 1.5, 21, "red_glow")
    # hanging lanterns below the awning front
    for lx in (-19, -11, 11, 19):
        m.box(lx, -3, 11, lx + 1, -2, 14, "dark")
        m.box(lx - 0.5, -3.5, 8, lx + 1.5, -1.5, 11, "window_dim")
        m.box(lx - 0.5, -3.5, 10, lx + 1.5, -1.5, 11, "red2")
        m.box(lx - 0.5, -3.5, 8, lx + 1.5, -1.5, 8.5, "red2")
        L.add(m, lx + 0.5, -2.5, 9, "lamp_amber")
    L.finish(m, beacon=False)
    for (sx, sy) in seats:
        m.anchor("seats", sx, sy)
    return m


def rnd_ok(px, dz):
    return (int(px * 7 + dz * 3) % 5) != 0


def build_kiosk_brand():
    """Small brand info kiosk 8 x 6 x 16: slim dark body, glowing screen on
    -y, livery stripe."""
    m = V.Model(8, 6, 16)
    L = KL.Lights()
    m.box(-4, -3, 0, 4, 3, 1, "gunmetal")
    m.paint_top(K.ring_of_rect(m, -4, -3, 4, 3), "orange2")
    m.box(-3, -1, 1, 3, 2, 15, "dark")
    m.box(-3, -2, 5, 3, -1, 15, "gunmetal2")                   # screen bezel
    m.box(-2, -3, 6, 2, -2, 14, "cyan_dim")                    # screen
    for z in (12, 10, 8):
        m.box(-2, -3, z, 1 if z != 10 else 0, -2, z + 1, "cyan")
    m.box(-2, -3, 13, 2, -2, 14, "orange")                     # brand header
    # livery stripe up the -x edge and round the body
    m.box(-3, -2, 1, -2, 2, 15, "orange")
    KI.shell_paint(m, 3, 4, "orange2")
    m.box(-3, -2, 15, 3, 2, 16, "gunmetal")
    m.paint_top(K.rect_mask(m, -2, -1, 2, 1), "lamp_white")
    L.add(m, 0.5, -0.5, 15, "lamp_white")
    L.add(m, -0.5, -2.5, 10, "cyan")
    L.finish(m, beacon=False)
    return m


def build_planter_big():
    """Large round planter, diameter 20, with a small tree (~28 tall)."""
    m = V.Model(20, 20, 28)
    KI.disc_slab(m, 0, 0, 10, 0, 1, "dark")
    KI.disc_slab(m, 0, 0, 9.6, 1, 7, "gunmetal2")
    KI.shell_paint(m, 2, 3, "cyan_dim")
    KI.disc_slab(m, 0, 0, 10, 6, 7, "gunmetal", r0=8.6)
    KI.disc_slab(m, 0, 0, 8.6, 5, 6, "rust2")
    rnd = random.Random(5)
    for _ in range(14):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(3, 8)
        K.vox(m, r * math.cos(a), r * math.sin(a), 6, "olive2" if rnd.random() < 0.6 else "ore_grey")
    # trunk with a slight lean and two branches
    for z in range(6, 18):
        dx = 0.08 * (z - 6)
        m.box(-1 + dx, -1, z, 1 + dx, 1, z + 1, "rusty")
    KI.limb(m, -0.5, 0.5, 12, 17, 1, 4, 1, "rusty")
    KI.limb(m, 0, 1, 13, 18, 0, -4, 1, "rusty")
    blobs = [((0.8, 0, 21), (7.2, 7.0, 4.6)), ((3.5, -2.0, 18.5), (4.0, 3.8, 2.8)),
             ((-3.8, 1.6, 19), (4.0, 4.0, 3.0)), ((0.5, 1.5, 24.8), (4.6, 4.6, 2.8)),
             ((-1.5, -3.5, 20), (3.2, 3.2, 2.6))]
    for (c, r) in blobs:
        m.ellipsoid(c, r, "banner")
    x, y, z = m._grid()
    leaf = m.g == M["banner"]
    noise = np.random.RandomState(9).rand(*m.g.shape)
    m.g[leaf & (noise < 0.16) & (z > 17)] = 0
    leaf = m.g == M["banner"]
    m.g[leaf & (noise > 0.7)] = M["olive"]
    m.g[leaf & (noise < 0.22) & (z < 20)] = M["olive2"]
    h = m.heights()
    m.paint_top((h >= 22) & (np.random.RandomState(4).rand(m.sx, m.sy) < 0.3), "olive")
    return m


def build_table():
    """Cafe table with two stools (west and east), 14 x 10 x 8."""
    m = V.Model(14, 10, 8)
    KI.disc_slab(m, 0, 0, 2.2, 0, 1, "gunmetal")
    m.box(-0.5, -0.5, 1, 0.5, 0.5, 6, "steel2")
    KI.disc_slab(m, 0, 0, 4.2, 6, 7, "gunmetal2")
    KI.disc_layer(m, 0, 0, 3.4, 4.2, 6, "steel")
    KI.disc_layer(m, 0, 0, 0, 3.4, 6, "dark")
    K.vox(m, 0.5, 0.5, 7, "window")                             # tea light
    K.vox(m, -1.5, -0.5, 7, "white")                            # cups
    K.vox(m, 1.5, -1.5, 7, "white2")
    for sx in (-5.5, 5.5):
        m.box(sx - 0.5, -0.5, 0, sx + 0.5, 0.5, 3, "steel2")
        KI.disc_slab(m, sx, 0, 1.6, 3, 4, "gunmetal")
        KI.disc_layer(m, sx, 0, 0, 1.6, 3, "orange2")
        m.anchor("seats", sx, 0)
    m.anchor("lights", 0.5, 0.5)
    return m


def build_stairs_wide():
    return build_stairs(32)



# ================================================================ registry


MODELS = {
    "vx_int_floor": build_floor,
    "vx_int_floor_hazard": build_floor_hazard,
    "vx_int_floor_grate": build_floor_grate,
    "vx_int_wall_back": build_wall_back,
    "vx_int_wall_back_window": build_wall_back_window,
    "vx_int_wall_back_door": build_wall_back_door,
    "vx_int_wall_side": build_wall_side,
    "vx_int_wall_corner": build_wall_corner,
    "vx_int_wall_corner_low": build_wall_corner_low,
    "vx_int_wall_front": build_wall_front,
    "vx_int_counter": KR.finished(build_counter, seed=31, dapple=0.16, nick=0.03, shade=0.5, grain=0.5),
    "vx_int_pedestal": build_pedestal,
    "vx_int_sign_outfitter": build_sign_outfitter,
    "vx_int_rack": build_rack,
    "vx_holo_laser": build_holo_laser,
    "vx_holo_engine": build_holo_engine,
    "vx_holo_cargo": build_holo_cargo,
    "vx_holo_tractor": build_holo_tractor,
    "vx_holo_range": build_holo_range,
    "vx_holo_refine": build_holo_refine,
    "vx_holo_droneTech": build_holo_droneTech,
    "vx_holo_fleetPower": build_holo_fleetPower,
    "vx_holo_fuel": build_holo_fuel,
    "vx_int_plant": build_plant,
    "vx_int_bench": KR.finished(build_bench, seed=32, dapple=0.18, nick=0.04, shade=0.5, grain=0.6),
    "vx_int_crates": build_crates,
    "vx_int_terminal": build_terminal,
    "vx_int_lamp": build_lamp,
    "vx_chr_player_idle": lambda: build_character("player", "idle"),
    "vx_chr_player_walk0": lambda: build_character("player", "walk0"),
    "vx_chr_player_walk1": lambda: build_character("player", "walk1"),
    "vx_chr_player_walk0h": lambda: build_character("player", "walk0h"),
    "vx_chr_player_walk1h": lambda: build_character("player", "walk1h"),
    "vx_chr_keeper": lambda: build_character("keeper", "idle"),
    "vx_chr_crew": lambda: build_character("crew", "idle"),
    "vx_int_deck_front": build_deck_front,
    "vx_int_deck_slab": build_deck_slab,
    "vx_int_rail": build_rail,
    "vx_int_rail_side": build_rail_side,
    "vx_int_stairs": build_stairs,
    "vx_int_doorway": build_doorway,
    "vx_int_wall_low": build_wall_low,
    "vx_int_wall_low_side": build_wall_low_side,
    "vx_int_mat": build_mat,
    "vx_chr_keeper_idle0": lambda: build_keeper("idle0"),
    "vx_chr_keeper_idle1": lambda: build_keeper("idle1"),
    "vx_chr_keeper_wave0": lambda: build_keeper("wave0"),
    "vx_chr_keeper_wave1": lambda: build_keeper("wave1"),
    "vx_chr_keeper_bow": lambda: build_keeper("bow"),
    "vx_chr_keeper_point": lambda: build_keeper("point"),
    "vx_chr_player_climb0": lambda: build_character("player", "climb0"),
    "vx_chr_player_climb1": lambda: build_character("player", "climb1"),
    "vx_int_platform": build_platform,
    "vx_int_platform_hero": build_platform_hero,
    "vx_int_ringlight": build_ringlight,
    "vx_int_banner": build_banner,
    "vx_int_screen": build_screen,
    "vx_int_floor_dark": build_floor_dark,
    "vx_int_floor_line": build_floor_line,
    "vx_int_floor_line_corner": build_floor_line_corner,
    "vx_int_noodlebar": build_noodlebar,
    "vx_int_kiosk_brand": KR.finished(build_kiosk_brand, seed=33, dapple=0.14, nick=0.03, shade=0.4),
    "vx_int_planter_big": build_planter_big,
    "vx_int_table": KR.finished(build_table, seed=34, dapple=0.18, nick=0.04, shade=0.5, grain=0.6),
    "vx_int_stairs_wide": build_stairs_wide,
}


def _finish_chr(build, seed):
    """v0.35: the one-piece people (your pilot, shopkeepers, crew) get the
    plants' surface: two-tone suit and metal, the colour slot dappled with
    its shade, panel undersides darker. Two layers of headroom so the
    helmet and hair tops shade as real voxel tops (a top at the sprite's
    depth bound reads as a flat side face)."""
    def b():
        m = KR.grow(build(), 2)
        return KR.finish(m, seed=seed, dapple=0.28, light=0.35, livery=0.34, shade=0.7,
                         keep=("dark", "ivory", "ivory2"), bump=0.08)
    return b


for _n in list(MODELS):
    if _n.startswith("vx_chr_"):
        MODELS[_n] = _finish_chr(MODELS[_n], sum(map(ord, _n)))


# v0.29 rough finish: hall floors are worn, uneven plating with variants
# (the game picks one per tile by position, src/art/vx_vary.gd)
KR.add_floor_variants(MODELS, "vx_int_floor_dark", build_floor_dark, 3, plates=0,
                      features=("hatch", "vent", "cable", "scuff"))
MODELS["vx_int_floor_line"] = KR.floor_tile(build_floor_line, 5)
MODELS["vx_int_floor_line_corner"] = KR.floor_tile(build_floor_line_corner, 6)
MODELS["vx_int_floor_hazard"] = KR.floor_tile(build_floor_hazard, 7)
MODELS["vx_int_floor_grate"] = KR.floor_tile(build_floor_grate, 8)
MODELS["vx_int_floor"] = KR.floor_tile(build_floor, 9)
for _k, _f in enumerate(WALL_FITTINGS):
    MODELS["vx_int_wall_back_v%d" % (_k + 2)] = build_wall_back_fitted(_f, 70 + _k)
    MODELS["vx_int_deck_front_v%d" % (_k + 2)] = KR.wrap(build_deck_front_fitted(_f, 80 + _k), seed=90 + _k, grow_by=0,
                                                         chip=0.0, bump=0.0, dapple=0.1, south=0.25, light=0.0)
# walls: chipped edges and a weathered, dappled room-facing (-y) side
for _k, _n in enumerate(["vx_int_wall_back_v%d" % (_q + 2) for _q in range(len(WALL_FITTINGS))] + ["vx_int_wall_back", "vx_int_wall_back_window", "vx_int_wall_back_door", "vx_int_wall_side",
                         "vx_int_wall_corner", "vx_int_wall_corner_low", "vx_int_wall_front", "vx_int_wall_low",
                         "vx_int_wall_low_side"]):
    MODELS[_n] = KR.wrap(MODELS[_n], seed=50 + _k, grow_by=0, chip=0.0, bump=0.0, dapple=0.12, south=0.3, light=0.0)
# the small potted plant and crate stack: rough pots, worn crates
MODELS["vx_int_plant"] = KR.wrap(build_plant, seed=61, grow_by=0, chip=0.03, bump=0.0, dapple=0.15, south=0.35, light=0.2)
MODELS["vx_int_crates"] = KR.wrap(build_crates, seed=62, grow_by=1, chip=0.04, bump=0.03, dapple=0.2, south=0.35, light=0.3)


# ================================================ white Concord showroom
# The same hall kit re-skinned for the bright Concord exchanges: dark metal
# becomes white panelling, amber light lines become Concord teal.
WHITE_SWAP = {"gunmetal2": "white", "gunmetal": "white2", "dark": "ivory2",
              "steel2": "white2", "window": "teal_glow", "window_dim": "teal_glow_dim",
              "cyan": "teal_glow", "cyan_dim": "teal_glow_dim"}


def whiten(build, extra=None):
    def b():
        m = build()
        g = m.g.copy()
        for a, w in dict(WHITE_SWAP, **(extra or {})).items():
            m.g[g == M[a]] = M[w]
        return m
    return b


for _n in ["vx_int_floor_dark"] + ["vx_int_floor_dark_v%d" % _k for _k in range(2, 8)] + ["vx_int_floor_line", "vx_int_platform", "vx_int_platform_hero",
           "vx_int_deck_front", "vx_int_rail", "vx_int_wall_back", "vx_int_wall_back_door",
           "vx_int_wall_back_window", "vx_int_wall_side", "vx_int_wall_front", "vx_int_stairs_wide",
           "vx_int_ringlight"] + ["vx_int_%s_v%d" % (_w, _q + 2) for _q in range(len(WALL_FITTINGS))
                                  for _w in ("wall_back", "deck_front")]:
    MODELS[_n + "_white"] = whiten(MODELS[_n], {"dark": "white2", "gunmetal": "white", "umbra_black": "ivory2", "steel": "ivory",
                                      "ore_grey": "ivory2", "rust2": "white2", "corv_navy2": "ivory2",
                                      "floor": "white2", "floor2": "white", "floor3": "white2"} if "floor" in _n
                                   else {"umbra_black": "ivory2"})


# ================================================ regional hall kits (task 5.7)
# The same hall kit re-skinned for each authority's stations
# (godot/src/stations/station_style.gd picks the kit by the system's
# authority): Clan holds in rusted iron and olive plate with Rustbanner
# green light lines, Swarm stations in black resin with violet seams and red
# glow, free ports in navy and gilt with warm amber light.
HALL_KIT = (["vx_int_floor_dark"] + ["vx_int_floor_dark_v%d" % _k for _k in range(2, 8)] +
            ["vx_int_floor_line", "vx_int_platform", "vx_int_platform_hero",
             "vx_int_deck_front", "vx_int_rail", "vx_int_wall_back", "vx_int_wall_back_door",
             "vx_int_wall_back_window", "vx_int_wall_side", "vx_int_wall_front", "vx_int_stairs_wide",
             "vx_int_ringlight"] + ["vx_int_%s_v%d" % (_w, _q + 2) for _q in range(len(WALL_FITTINGS))
                                    for _w in ("wall_back", "deck_front")])
REGION_KITS = {
    "clan": {"gunmetal2": "olive2", "gunmetal": "rusty", "dark": "grime", "steel2": "rust_streak",
             "steel": "ochre2", "window": "green_glow_dim", "window_dim": "rust_halo",
             "cyan": "green_glow", "cyan_dim": "green_glow_dim", "umbra_black": "soot",
             "ore_grey": "ochre2", "corv_navy2": "olive2",
             "floor": "grime", "floor2": "soot", "floor3": "rust_streak"},
    "hive": {"gunmetal2": "umbra_black2", "gunmetal": "umbra_black", "dark": "red_dark", "steel2": "red2",
             "steel": "umbra_violet", "window": "red_glow_dim", "window_dim": "vharr_halo",
             "cyan": "umbra_seam", "cyan_dim": "red_glow_dim", "ore_grey": "umbra_violet",
             "rust2": "red2", "corv_navy2": "umbra_black2",
             "floor": "umbra_black", "floor2": "umbra_black2", "floor3": "umbra_violet"},
    "gilt": {"gunmetal2": "corv_navy2", "gunmetal": "corv_navy", "dark": "umbra_black2", "steel2": "gold2",
             "steel": "corv_gold", "cyan": "lamp_amber", "cyan_dim": "window_dim", "ore_grey": "gold2",
             "umbra_black": "corv_navy2",
             "floor": "corv_navy2", "floor2": "umbra_black2", "floor3": "corv_navy"},
}


def recolour(build, swap):
    def b():
        m = build()
        g = m.g.copy()
        for a, w in swap.items():
            m.g[g == M[a]] = M[w]
        return m
    return b


for _kit, _swap in REGION_KITS.items():
    for _n in HALL_KIT:
        MODELS[_n + "_" + _kit] = recolour(MODELS[_n], _swap)


def resolve(a):
    if a in MODELS:
        return a
    for p in ("vx_int_", "vx_holo_", "vx_chr_", "vx_"):
        if p + a in MODELS:
            return p + a
    sys.exit("unknown model %s (choose from %s)" % (a, ", ".join(MODELS)))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [resolve(a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"],
              {k: len(v) for k, v in man["anchors"].items()})


if __name__ == "__main__":
    main()
