"""Beltbreaker walkable SHIP INTERIORS and station HANGARS: the deck kit for
the cutaway interiors of the bigger hulls (bridge, crafting room, cargo bay,
loading ramp) and the hangar bays an exchange docks ships in.

Run from the repo root:
    python3 art/voxel/pipeline/ship_interior.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; the fixed 40-degree camera sees top faces and the
SOUTH (-y) faces. Ships face north (nose up the screen), so the stern ramp
opens south toward the camera.

The ship deck is raised: every ship floor tile is a 16x16 slab DECK_H voxels
tall (its south face is the hull skirt you see from the hangar floor). Hull
walls stand from the hangar floor (z=0) so their outer face reads as the hull
side; their cut top shows the interior. Player-corp style: white hull panels,
gunmetal structure, orange livery, cyan utility glow.

Anchors (game px from the model centre):
  "seat"      vx_int_pilot_seat: where the pilot sits
  "use"       vx_int_craft_bench / vx_int_helm: where a character stands
  "top", "bottom"   vx_int_ship_ramp; manifest "rise"
  "lights"    lamp voxels
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import hall_bits as HB  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
DECK_H = 6          # ship deck height in voxels (9 wu)
WALL_H = DECK_H + 7


# ================================================================ decks


def _slab(m, top="gunmetal2", seam="gunmetal"):
    """Raised ship deck slab. v0.62: one calm plate per tile, low contrast:
    a plain top and a soft flush seam a shade lighter on the west and south
    edges only (so tiling gives one seam per joint). It replaces the v0.37
    grip-mat stripes, trims and floor lights, which read as a dense pixel
    grid, and stays readable from straight above. Hull skirt on the sides."""
    m.box(-8, -8, 0, 8, 8, DECK_H, "war_gun2")
    full = K.rect_mask(m, -8, -8, 8, 8)
    X, Y = K.xy(m)
    lu, lv = np.floor(X + 8) % 8, np.floor(Y + 8) % 8
    gu, gv = np.floor(X + 8).astype(int), np.floor(Y + 8).astype(int)
    m.paint_top(full, top)
    m.paint_top(full & ((gu == 0) | (gv == 0)), seam)
    # skirt: dark foot under the plating (hull walls carry the livery)
    m.g[K.ring_of_rect(m, -8, -8, 8, 8), 0] = M["dark"]
    return full, lu, lv


def build_ship_floor():
    m = V.Model(16, 16, DECK_H)
    _slab(m)
    return m


def build_ship_cargo():
    """Cargo deck (v0.62): the same calm plate a shade lighter, so the hold
    reads as a work bay without the old gold tie-down grid."""
    m = V.Model(16, 16, DECK_H)
    _slab(m, top="gunmetal", seam="deck2")
    return m


def build_ship_hall():
    """Corridor deck (v0.62): the calm plate with a soft, flush guide band
    a shade lighter down the middle (N-S), continuous rather than dashed."""
    m = V.Model(16, 16, DECK_H)
    full, lu, lv = _slab(m)
    m.paint_top(K.rect_mask(m, -1, -8, 1, 8), "gunmetal")
    return m


# ================================================================ hull


def build_bulkhead():
    """Interior partition across the ship (16 wide) with an open lit hatch
    in the middle (6 voxels wide)."""
    m = HB.tile(16, 4, WALL_H)
    z0, z1 = DECK_H, WALL_H
    m.box(-8, -1.5, z0, 8, 1.5, z1, "gunmetal")
    for y in (-2, 1.5):
        m.box(-8, y, z0, 8, y + 0.5, z0 + 1, "gunmetal2")
        for x0, x1 in ((-7.5, -4.5), (4.5, 7.5)):            # a plate each side, screwed on
            m.box(x0, y, z0 + 1.5, x1, y + 0.5, z1 - 1, "white2")
            m.box(x0, y, z0 + 1.5, x1, y + 0.5, z0 + 2, "steel2")
            HB.dots(m, [(x, y, z) for x in (x0 + 0.25, x1 - 0.5) for z in (z0 + 2.5, z1 - 1.5)], "steel2")
    m.box(-8, -2, z1 - 0.5, 8, 2, z1, "gunmetal2")
    m.box(-8, -1, z1 - 0.5, 8, 1, z1, "dark")
    m.box(-4, -2, z0, 4, 2, z1, "orange")                    # the hatch's coaming
    m.box(-4, -2, z1 - 1, 4, 2, z1, "gunmetal2")
    m.box(-3, -2, z0, 3, 2, z1, 0)
    for x0 in (-4, 3):
        HB.face_stripes(m, x0, x0 + 1, z0, z0 + 2, -2, "hazard", "hazard_k", 2)
        m.box(x0, -0.5, z0 + 2, x0 + 1, 0.5, z1 - 1.5, "orange2")
        m.box(x0 + 0.25, -2, z1 - 2, x0 + 0.75, -1.5, z1 - 1, "lamp_green")
        m.anchor("lights", x0 + 0.5, -1.5)
    return m


def build_ship_nose():
    """The bridge's glazed nose: 80 wide, 28 deep, a tapered deck slab with a
    low glass sill round its north edge (cut away so the bridge shows)."""
    m = V.Model(80, 32, WALL_H + 2)
    X, Y = K.xy(m)
    # taper: full width at the south edge, 36 wide at the tip
    half = 40 - np.clip(Y + 10, 0, 26) / 26.0 * 22.0
    shape = (np.abs(X) < half) & (Y < 16)
    for z in range(DECK_H):
        m.g[shape, z] = M["gunmetal2"]
    full = shape
    K.seam_plating(m, full, a="gunmetal", b="gunmetal", cell=8, seam="gunmetal2", hatch=0.0, offset=(-40, -16))
    rim = full & ~K.erode(full, 3)
    rim &= Y > -14          # open to the rest of the ship at the south edge
    for z in range(DECK_H):
        m.g[rim, z] = M["white"]
    for z in range(DECK_H, WALL_H + 2):
        m.g[rim, z] = M["glass"]
    m.g[rim, 2] = M["orange"]
    m.g[rim, 3] = M["orange2"]
    # mullions every 10 along x, white frame on top
    mull = rim & (np.floor(X + 40) % 10 < 2)
    for z in range(DECK_H, WALL_H + 2):
        m.g[mull, z] = M["white2"]
    m.g[rim, WALL_H + 1] = M["white2"]
    edge = rim & ~K.erode(full, 1)
    for z in range(DECK_H, WALL_H + 1):
        m.g[edge & (np.floor(X + 40) % 10 >= 2), z] = M["window"]
    # nav lamps on the tip corners
    L = KL.Lights()
    L.add(m, -16.5, 14.5, WALL_H + 1, "lamp_red")
    L.add(m, 16.5, 14.5, WALL_H + 1, "lamp_green")
    L.finish(m, beacon=False)
    return m


def build_ship_engine():
    """Stern engine pod: 24 wide, 24 long, nozzle facing south. A deep round
    bell: a petalled lip, a sooty bore, layered glow and a centre plug, heat-blued
    metal, idling on a pilot light while the ship is parked (voxel.gd
    ENGINES_IDLE). Service hatch, vent grille, pipe runs and grime on top."""
    m = F.Model(24, 24, 16)
    m.block(-11, -8, 0, 11, 12, 15, "gunmetal", r=1.5)
    for z0, z1, mat in ((1, 4, "white"), (4, 6, "orange"), (6, 13.5, "white")):       # shell plates round it
        m.block(-11, -8, z0, 11, 12, z1, mat, r=1.5)
    m.block(-11, -8, 3.5, 11, 12, 4, "gunmetal2", r=1.5)
    m.block(-11, -8, 13.5, 11, 12, 15, "white2", r=2)
    X, Y, Z = m._grid()
    for y in (-2, 4):                                        # joints down its flanks
        m.box(-11, y, 1, -10.5, y + 0.5, 13.5, "gunmetal2", only_solid=True)
        m.box(10.5, y, 1, 11, y + 0.5, 13.5, "gunmetal2", only_solid=True)
    m.block(-12, -8, 2, 12, -7, 14, "gunmetal2", r=0.5)
    r = np.hypot(X, Z - 8)
    a = np.arctan2(Z - 8, X)
    out = 5.0 + np.clip((-Y - 6) / 6.0, 0, 1) * 1.4          # the bell widens to its lip
    bell = (Y < -6) & (r < out)
    petal = np.abs(np.mod(a / (math.tau / 14), 1.0) - 0.5) > 0.42
    m.fill(bell, "steel2")
    m.fill(bell & petal, "gunmetal2")
    m.fill(bell & (Y < -9) & (Y > -10), "heat_gold")
    m.fill(bell & (Y < -10) & ~petal, "heat_blue")
    m.fill(bell & (Y < -11.5), "engine_rim")
    bore = (Y < -9) & (r < out - 1.0)
    m.fill(bore, 0)
    m.fill((Y > -9.5) & (Y < -9) & (r < 5), "engine_halo")
    m.fill((Y > -9.5) & (Y < -9) & (r < 3.6), "engine_dim")
    m.fill((Y > -9.5) & (Y < -9) & (r < 2.4), "engine")
    m.fill((Y > -11) & (Y < -9) & (r < 1.4 - (-9 - Y) * 0.35), "steel")
    lining = (Y < -9.5) & (Y > -11.5) & (r < out - 1.0) & (r > out - 1.6)
    m.fill(lining, "engine_halo")
    # the roof: a tray, a vent grille over a dim glow, a hatch, pipe runs
    m.box(-9, -6, 14.5, 9, 10, 15, 0)
    m.box(-9, -6, 14, 9, 10, 14.5, "gunmetal2")
    m.box(-7.5, -4.5, 14, 0.5, 8.5, 15, "steel2")
    m.box(-7, -4, 14, 0, 8, 15, 0)
    m.box(-7, -4, 13.5, 0, 8, 14, "engine_dim")
    for q in range(8):
        m.box(-7, -4 + q * 1.5, 14, 0, -3.5 + q * 1.5, 14.5, "gunmetal")
    m.block(2.5, 3.5, 14, 9, 9.5, 15, "white", r=1)
    m.block(3, 4, 14.5, 8.5, 9, 15.5, "white2", r=1)
    m.box(5, 6, 15, 6.5, 6.5, 16, "bare_metal")
    HB.dots(m, [(x, y, 15.5) for x in (3.5, 7.5) for y in (4.5, 8)], "steel")
    m.box(2.5, -4, 14, 8.5, 1.5, 14.5, "dark")
    m.cylinder((5.5, -1.2, 14), 2.2, 1.0, "z", "steel2")
    m.cylinder((5.5, -1.2, 14.5), 1.4, 1.0, "z", "gunmetal2")
    for px in (-10.5, 10.5):
        m.bar((px, -7.5, 12.5), (px, 11, 12.5), 0.6, "pipe")
        for y in (-5, 0, 5, 10):
            m.bar((px, y, 12.5), (px, y + 0.8, 12.5), 0.95, "steel2")
    XX, YY = HB.xy(m)
    fan = F.noise3((m.sx, m.sy, 1), 4, 7)[:, :, 0]           # soot creeping back over the roof from the nozzle
    top = m.heights() * 0.5
    m.paint_top((YY < -6.6 + fan * 2.4) & (top > 13) & (np.abs(XX) < 9), "soot", 0.5)
    m.paint_top((YY >= -6.6 + fan * 2.4) & (YY < -5.6 + fan * 2.6) & (top > 14.4) & (np.abs(XX) < 10), "grime", 0.5)
    m.dot(0.5, -7.6, 14.8, "lamp_amber", 0.7)
    m.anchor("lights", 0.5, -11.5)
    return m


def build_ship_ramp():
    """Stern loading ramp: 48 wide, 32 long, from the deck (north end) down
    to the hangar floor (south end); rails and hazard stripes."""
    m = V.Model(48, 32, DECK_H + 4)
    X, Y = K.xy(m)
    t = (Y + 16) / 32.0                       # 0 south .. 1 north
    h = np.clip(np.floor(t * DECK_H) + 1, 1, DECK_H).astype(int)
    full = K.rect_mask(m, -22, -16, 22, 16)
    for i, j in zip(*np.nonzero(full)):
        m.g[i, j, :h[i, j]] = M["gunmetal2"]
    top = full
    for i, j in zip(*np.nonzero(top)):
        m.g[i, j, h[i, j] - 1] = M["steel"]
    ribs = top & (np.floor(Y + 16) % 3 == 0)
    for i, j in zip(*np.nonzero(ribs)):
        m.g[i, j, h[i, j] - 1] = M["steel2"]
    edge = top & (np.abs(X) > 20)
    s = (np.floor(X) + np.floor(Y)) % 4 < 2
    for i, j in zip(*np.nonzero(edge)):
        m.g[i, j, h[i, j] - 1] = M["orange"] if s[i, j] else M["hazard_k"]
    # side rails
    for x0 in (-24, 22):
        sel = K.rect_mask(m, x0, -12, x0 + 2, 16)
        for i, j in zip(*np.nonzero(sel)):
            m.g[i, j, :h[i, j] + 3] = M["gunmetal"]
            m.g[i, j, h[i, j] + 2] = M["orange"]
    L = KL.Lights()
    L.add(m, -23.5, -11.5, int(h[K.idx(m, -23.5, -11.5)]) + 3, "lamp_amber")
    L.add(m, 22.5, -11.5, int(h[K.idx(m, 22.5, -11.5)]) + 3, "lamp_amber")
    L.finish(m, beacon=False)
    m.anchor("top", 0, -14)
    m.anchor("bottom", 0, 14)
    m.extra["rise"] = DECK_H
    return m


# ================================================================ bridge


def build_helm():
    """Flight console: a wide low desk with angled cyan screens facing the
    pilot (south) and a holo nav orb in the middle."""
    m = V.Model(44, 10, 11)
    L = KL.Lights()
    X, Y = K.xy(m)
    m.box(-21, -3, 0, 21, 5, 6, "gunmetal")
    m.box(-22, -4, 5, 22, 5, 7, "gunmetal2")
    m.paint_top(K.rect_mask(m, -22, -4, 22, 5), "gunmetal")
    m.paint_top(K.ring_of_rect(m, -22, -4, 22, 5), "orange")
    for cx in (-14, 0, 14):
        m.box(cx - 5, 1, 7, cx + 5, 4, 10, "gunmetal2")
        m.box(cx - 4, 1, 7, cx + 4, 2, 10, "cyan")
        m.box(cx - 4, 1, 7, cx + 4, 2, 8, "cyan_dim")
        m.paint_top(K.rect_mask(m, cx - 4, 1, cx + 4, 3), "cyan_dim")
        m.paint_top(K.rect_mask(m, cx - 3, 1, cx + 3, 2), "cyan")
        L.add(m, cx + 0.5, 1.5, 9, "cyan")
    # button rows on the desk
    for x in range(-20, 21, 3):
        K.vox(m, x + 0.5, -2.5, 6, "lamp_amber" if x % 2 else "lamp_green")
    KI.face_cells(m, -20, 20, 2, 3, "orange", j=1)
    L.finish(m, beacon=False)
    m.anchor("use", 0, -9)
    return m


def build_pilot_seat():
    """Pilot seat facing north: base, cushion, high back on the south side
    (the camera looks over it), armrests with flight sticks."""
    m = V.Model(12, 12, 16)
    L = KL.Lights()
    m.box(-2, -2, 0, 2, 2, 4, "gunmetal")
    m.box(-4, -4, 0, 4, 4, 1, "gunmetal2")
    m.box(-4, -3, 4, 4, 4, 6, "dark")
    m.paint_top(K.rect_mask(m, -3, -2, 3, 3), "gunmetal2")
    # back
    m.box(-4, -5, 4, 4, -3, 15, "white")
    m.box(-4, -5, 4, 4, -4, 15, "white2")
    m.box(-3, -3, 6, 3, -2, 14, "dark")
    m.box(-4, -5, 9, 4, -3, 10, "orange")
    m.box(-2, -5, 15, 2, -3, 16, "white")
    # armrests and sticks
    for sx in (-1, 1):
        x0 = 4 if sx > 0 else -6
        m.box(x0, -3, 5, x0 + 2, 4, 8, "gunmetal")
        m.paint_top(K.rect_mask(m, x0, -3, x0 + 2, 4), "orange")
        m.box(x0, 2, 8, x0 + 2, 4, 11, "gunmetal2")
        L.add(m, x0 + 0.5, 3.5, 11, "lamp_red" if sx < 0 else "cyan")
    L.finish(m, beacon=False)
    m.anchor("seat", 0, 1)
    m.extra["facing"] = "-y"
    return m


def build_crew_seat():
    """Crew seat facing north: a swivel foot, a cushion, a high padded back on
    the south side (the camera looks over it), armrests with a stick each."""
    m = F.Model(12, 12, 16)
    m.block(-4, -4, 0, 4, 4, 0.5, "gunmetal2", r=1.5)
    m.block(-3, -3, 0.5, 3, 3, 1, "gunmetal", r=1.5)
    m.cylinder((0, 0, 1), 1.6, 3, "z", "gunmetal")
    m.cylinder((0, 0, 2), 2.1, 0.5, "z", "steel2")
    m.block(-4, -3.5, 3.5, 4, 4, 4.5, "gunmetal", r=1)
    m.block(-3.5, -3, 4.5, 3.5, 4, 6, "dark", r=1)
    m.block(-3, -2.5, 5.5, 3, 3.5, 6, "gunmetal2", r=1)
    m.box(-0.25, -2.5, 5.5, 0.25, 3.5, 6, "dark")
    # back: a shell, side bolsters, a headrest, a trim line across
    X, Y, Z = m._grid()
    wide = 4 - np.clip(Z - 11, 0, 4) * 0.3
    m.fill((np.abs(X) < wide) & (Y > -5) & (Y < -3) & (Z > 4) & (Z < 15), "white")
    m.fill((np.abs(X) < wide) & (Y > -5) & (Y < -4.5) & (Z > 4) & (Z < 15), "white2")
    m.fill((np.abs(X) < wide - 1) & (Y > -5) & (Y < -4.5) & (Z > 5) & (Z < 8.5), 0)
    m.box(-2.5, -4.5, 5.5, 2.5, -4, 8, "gunmetal2")          # a pocket in it
    m.box(-4, -5, 9, 4, -3, 10, "steel2")
    m.box(-0.25, -5, 10, 0.25, -4.5, 14.5, "ivory2")
    m.box(-3, -3, 6, 3, -2.5, 14, "dark")
    m.box(-2.5, -2.5, 6, 2.5, -2, 9, "gunmetal2")
    m.block(-2, -5, 14.5, 2, -3, 16, "white", r=0.5)
    for x in (-2.5, 1.5):                                    # harness over the shoulders
        m.box(x, -3.5, 14, x + 1, -2, 14.5, "steel2")
        m.box(x, -2.5, 7, x + 1, -2, 14, "steel2")
    for sx, lamp in ((-1, "lamp_red"), (1, "cyan")):         # armrests and sticks
        x0 = 4 if sx > 0 else -6
        m.box(x0 + 0.5, -2, 4, x0 + 1.5, 0, 6.5, "gunmetal2")
        m.block(x0, -3, 6, x0 + 2, 4, 7.5, "gunmetal", r=0.5)
        m.block(x0, -3, 7.5, x0 + 2, 2, 8, "steel2", r=0.5)
        m.box(x0 + 0.5, 2.5, 7.5, x0 + 1.5, 3.5, 10.5, "gunmetal2")
        m.box(x0 + 0.5, 2, 9, x0 + 1.5, 2.5, 10, "dark")
        m.box(x0 + 0.5, 2.5, 10.5, x0 + 1.5, 3.5, 11, lamp)
        m.anchor("lights", x0 + 0.5, 3.5)
    m.anchor("seat", 0, 1)
    m.extra["facing"] = "-y"
    return m


# ================================================================ habitation


def build_craft_bench():
    """Crafting bench: a workbench against the north wall with a pegboard,
    a vice, a fabricator arm over a glowing work plate and parts bins."""
    m = F.Model(32, 14, 20)
    m.box(-15, -1.5, 0, 15, 6, 7, "gunmetal")
    m.box(-15, -1, 0, 15, 6, 1, "dark")
    for x in (-10, 0, 10):                                   # three pairs of drawers
        for z0, z1 in ((1.5, 3.5), (4, 6.5)):
            m.box(x - 4.5, -2, z0, x + 4.5, -1.5, z1, "gunmetal2")
            m.box(x - 1.5, -2.5, z1 - 1, x + 1.5, -2, z1 - 0.5, "steel")
            m.box(x - 4, -2, z0 + 0.5, x - 2.5, -1.5, z0 + 1, "stencil")
    m.box(-15, -2, 3.5, 15, -1.5, 4, "orange")
    m.block(-16, -3, 7, 16, 6, 8, "steel", r=0.5)
    m.block(-15.5, -2.5, 7.5, 15.5, 5.5, 8, "steel2", r=0.5)
    m.box(-15.5, -3, 7, 15.5, -2.5, 7.5, "orange")
    for x, y, n in ((-7, 0, 3), (5, -1.5, 2), (-15, 3.5, 4), (9, 3, 5)):       # knife marks
        m.box(x, y, 7.5, x + n, y + 0.5, 8, "gunmetal")
    # pegboard back with tools
    m.box(-16, 5.5, 8, 16, 7, 20, "gunmetal2")
    m.box(-15, 5, 9, 15, 5.5, 19, "gunmetal2")
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 14.5) & (Y > 5) & (Y < 5.5) & (Z > 9.5) & (Z < 18.5) & (np.mod(X, 2) < 0.5) & (np.mod(Z, 2) < 0.5), "dark")
    m.box(-16, 5, 19, 16, 7, 20, "gunmetal")

    def tool(x, z0, z1, grip, head):
        m.box(x, 4.5, z0, x + 1, 5, z0 + (z1 - z0) * 0.5, grip)
        m.box(x + 0.25, 4.5, z0 + (z1 - z0) * 0.5, x + 0.75, 5, z1, "steel")
        for q in head:
            m.box(x + q[0], 4.5, z1 + q[1], x + q[2], 5, z1 + q[3], "bare_metal")

    tool(-13, 10.5, 17, "orange", ((-1, 0, 2, 1.5),))                         # hammer
    tool(-9.5, 11, 17, "war_red2", ((-0.5, 0, 0.5, 1.5), (1, 0, 2, 1.5)))     # spanner
    tool(-6, 11, 17.5, "ochre2", ((0, 0, 1, 0.5),))                           # driver
    tool(8.5, 11, 17, "blue2", ((-1, -0.5, 0, 1), (1, -0.5, 2, 1)))
    HB.wheel(m, 12.5, 14, 2.6, 4.5, 5, "steel")                                # a saw blade
    HB.wheel(m, 12.5, 14, 2.0, 4.5, 5, "steel2")
    HB.wheel(m, 12.5, 14, 0.6, 4.5, 5, "red")
    # glowing work plate + fabricator arm
    m.block(-4.5, -1.5, 8, 4.5, 4.5, 8.5, "gunmetal2", r=1)
    m.block(-4, -1, 8.5, 4, 4, 9, "cyan_dim", r=1)
    m.block(-3, 0, 8.5, 3, 3, 9, "cyan", r=0.5)
    m.block(-1.5, 2.5, 8.5, 1.5, 5.5, 10, "gunmetal2", r=0.5)
    m.box(-1, 3.5, 10, 1, 5, 16, "gunmetal")
    m.box(-0.25, 3, 10, 0.25, 3.5, 15, "copper")
    m.bar((0, 4.5, 16), (0, 0.8, 16), 1.0, "gunmetal")
    m.bar((-1.5, 4.3, 16), (1.5, 4.3, 16), 1.2, "steel2")
    m.block(-1, 0, 13.5, 1, 1.5, 16, "orange", r=0.5)
    m.box(-0.5, 0.25, 11.5, 0.5, 1.25, 13.5, "steel")
    m.box(-0.25, 0.5, 11, 0.25, 1, 11.5, "cyan")
    m.anchor("lights", 0.5, 0.5)
    # vice and a part on the left, bins on the right
    m.block(-13, -1.5, 8, -8, 3, 9, "gunmetal2", r=0.5)
    m.box(-12.5, -1, 9, -11, 2.5, 11, "gunmetal2")
    m.box(-9.5, -1, 9, -8, 2.5, 11, "steel2")
    m.bar((-14.5, 0.8, 9.8), (-8, 0.8, 9.8), 0.4, "steel")
    m.box(-15, 0.5, 8.5, -14.5, 1, 11, "steel")
    m.cylinder((-10.2, -0.5, 10), 0.9, 2.5, "y", "copper")
    for i, mat in enumerate(("orange", "teal", "blue")):
        x0 = 7 + i * 3
        m.box(x0, -2, 8, x0 + 2.5, 2, 11, mat)
        m.box(x0 + 0.5, -1.5, 9.5, x0 + 2, 1.5, 11, 0)
        m.box(x0, -2, 10, x0 + 2.5, -1.5, 11, 0)
        m.box(x0 + 0.5, -2, 8.5, x0 + 2, -1.5, 9.5, "stencil")
        HB.dots(m, [(x0 + 0.5 + q % 3 * 0.5, -1 + q * 0.5, 9.5) for q in range(5)], ("bare_metal", "brass", "steel")[i])
    m.box(13, 4, 19, 16, 5, 19.5, "gunmetal2")
    m.box(13.5, 4, 18.5, 15.5, 5, 19, "lamp_amber")
    m.anchor("lights", 14.5, 4.5)
    m.anchor("use", 0, -10)
    return m


# ================================================================ hangar


def _hangar_deck(m, feature=None, seed=1, big=False):
    """Hangar deck: one heavy bolted plate per tile in light matte grey, a soft
    flush seam, and optionally a feature: a tie-down ring, a floor grate, an oil
    stain or stencil marks. Lighter and coarser than any ship deck so the two
    never read alike."""
    rnd = random.Random(seed * 13 + 1)
    m.box(-8, -8, 0, 8, 8, 2, "hdeck2")
    full = HB.rect(m, -8, -8, 8, 8)
    X, Y = HB.xy(m)
    m.paint_top(full, "hdeck", 0.5)
    m.paint_top(HB.rect(m, -8, -8, -7.5, 8) | HB.rect(m, -8, -8, 8, -7.5), "hdeck2", 0.5)
    m.paint_top(HB.rect(m, -7.5, -7.5, -7, 8) | HB.rect(m, -7.5, -7.5, 8, -7), "hdeck3", 0.5)     # the plate's worn edge
    for bx, by in ((-5.5, -5.5), (5.5, 5.5)):
        HB.disc(m, bx, by, 0.8, 1.5, 2, "hdeck2")
        m.box(bx - 0.25, by - 0.25, 1.5, bx + 0.25, by + 0.25, 2, "steel2")
    if feature == "tiedown":
        HB.disc(m, 0, 0, 3.2, 1.5, 2, "hdeck2")              # a round pocket with a ring lying in it
        HB.disc(m, 0, 0, 2.7, 0.5, 2, 0)
        HB.disc(m, 0, 0, 2.7, 0, 0.5, "umbra_black")
        HB.disc(m, 0, 0, 2.1, 0.5, 1.5, "steel", r0=1.2)
        m.box(-0.5, 1, 0.5, 0.5, 2.7, 2, "steel2")
        for x in (-4.5, 3.5):
            m.box(x, -0.5, 1.5, x + 1, 0.5, 2, "hazard")
    elif feature == "grate":
        m.paint_top(HB.rect(m, -5, -4, 5, 4), "hdeck3", 0.5)
        hole = HB.rect(m, -4, -3, 4, 3)
        m.col(hole, 0.5, 2, 0)
        m.col(hole, 0, 0.5, "umbra_black")
        m.box(-4, -0.25, 0.5, 4, 0.25, 1, "gunmetal")
        m.col(hole & (np.mod(X, 1.5) < 0.6), 1, 2, "steel2")
        HB.dots(m, [(x, y, 1.5) for x in (-4.75, 4.25) for y in (-3.75, 3.25)], "steel2")
    elif feature == "stain":
        cx, cy = rnd.uniform(-3, 3), rnd.uniform(-3, 3)
        n = F.noise3((m.sx, m.sy, 1), 4, seed)[:, :, 0]
        d = np.hypot(X - cx, (Y - cy) * 1.3) - n * 2.4
        m.paint_top(full & (d < 2.6), "grime", 0.5)
        m.paint_top(full & (d < 1.0), "soot", 0.5)
        for _ in range(4):                                   # drips round it
            a, q = rnd.uniform(0, math.tau), rnd.uniform(3.4, 4.8)
            HB.disc(m, cx + math.cos(a) * q, cy + math.sin(a) * q * 0.8, rnd.choice((0.3, 0.6)), 1.5, 2, "grime")
    elif feature == "stencil":
        n = F.noise3((m.sx, m.sy, 1), 2.4, seed)[:, :, 0] > 0.24          # worn paint
        m.paint_top(HB.rect(m, -5, 1, -1, 5) & ~HB.rect(m, -4, 2, -2, 4) & n, "stencil", 0.5)
        arrow = HB.rect(m, 0, -4, 3, -3) | ((X > 2.5) & (np.abs(Y + 3.5) < 5 - X))
        m.paint_top(arrow & (X < 5) & n, "opt_yellow", 0.5)
    return full


def build_hangar_deck(feature=None, seed=1):
    def b():
        m = KR.grow(HB.tile(), 4)
        _hangar_deck(m, feature, seed)
        return m
    b.__doc__ = "Hangar deck tile (%s)." % (feature or "plain")
    return b


def build_bay_floor():
    """Hangar landing deck (v0.37): plain hangar deck plate (its variants
    add tie-downs, stains and stencils)."""
    m = KR.grow(HB.tile(), 4)
    _hangar_deck(m, None, 3)
    return m


def build_hangar_line():
    """Hangar walkway line along x (v0.37): painted yellow edges either
    side of a lit strip, on hangar deck (the hangar's own floor_line)."""
    m = V.Model(16, 16, 2)
    KR.grow(m, 2)
    full = _hangar_deck(m, None, 6)
    X, Y = K.xy(m)
    m.paint_top(full & (Y >= -1) & (Y < 2), "opt_yellow2")
    for (i, j) in zip(*np.nonzero(full & (Y >= 0) & (Y < 1))):
        m.g[i, j, 2] = 0
        m.g[i, j, 1] = M["window"]
    return m


def build_bay_edge():
    """Pad boundary: a yellow and black line on the tile's north edge
    (rotate), on plain hangar deck."""
    m = KR.grow(HB.tile(), 4)
    _hangar_deck(m, None, 4)
    X, Y = HB.xy(m)
    m.paint_top(HB.rect(m, -8, 4, 8, 7), "gold", 0.5)
    m.paint_top(HB.rect(m, -8, 4.5, 8, 6.5) & (np.mod(X + Y, 5.333) < 2), "hazard_k", 0.5)
    return m


def build_bay_door():
    """Hangar space door, 128 wide (8 tiles): a tall frame round a
    shimmering atmosphere field with stars beyond, hazard-striped sill,
    beacons. Back-wall depth 4, room-facing -y."""
    m = V.Model(128, 4, 36)
    L = KL.Lights()
    m.box(-64, -2, 0, 64, 2, 36, "gunmetal")
    m.box(-56, -2, 2, 56, 2, 31, "empty")
    m.box(-56, 1, 2, 56, 2, 31, "dark")
    rng = np.random.RandomState(5)
    for _ in range(45):
        x = rng.randint(-56, 56)
        z = rng.randint(3, 31)
        i, _j = K.idx(m, x + 0.5, 0)
        m.g[i, 3, z] = M[rng.choice(["lamp_white", "window_dim", "window_dim", "teal_glow_dim"])]
    X, _Y = K.xy(m)
    m.g[(np.abs(X[:, 0]) < 56), 2, 2] = M["teal_glow_dim"]
    for x0 in (-64, 56):
        m.box(x0, -2, 0, x0 + 8, -1, 36, "white")
        m.box(x0 + 2, -2, 6, x0 + 6, -1, 28, "orange")
        m.box(x0 + 3, -2, 8, x0 + 5, -1, 26, "orange2")
    m.box(-64, -2, 31, 64, -1, 36, "white")
    m.box(-64, -2, 33, 64, -1, 34, "orange")
    sill = K.rect_mask(m, -56, -2, 56, 2)
    s = (np.floor(X) % 6) < 3
    m.g[sill & s, 0:2] = M["hazard"]
    m.g[sill & ~s, 0:2] = M["hazard_k"]
    for x in (-60.5, -30.5, -0.5, 29.5, 59.5):
        L.add(m, x, -1.5, 35, "lamp_red" if abs(x) > 50 else "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_bay_door_shut():
    m = build_bay_door()
    X, _Y = K.xy(m)
    for z in range(2, 31):
        band = M["steel2"] if z % 3 == 0 else M["gunmetal2"]
        m.g[np.abs(X[:, 0]) < 56, 0:4, z] = band
    return m


def build_clamp():
    """Landing clamp: a low yellow-black block with a cyan lock light."""
    m = F.Model(8, 8, 4)
    m.soft = False
    m.block(-4, -4, 0, 4, 4, 1.5, "gunmetal2", r=1, top="gunmetal")
    HB.dots(m, [(x, y, 1.5) for x in (-3.5, 3) for y in (-3.5, 3)], "steel")
    m.block(-3, -3, 1.5, 3, 3, 3.5, "hazard", r=1)
    X, Y, Z = m._grid()
    side = (Z > 1.5) & (Z < 3.5) & (m.g == M["hazard"])
    m.fill(side & (np.mod(X + Y + Z, 3) < 1.5), "hazard_k")
    m.block(-2, -2, 3, 2, 2, 4, "gunmetal2", r=0.5)
    m.block(-1, -1, 3.5, 1, 1, 4, "cyan", r=0.5)
    m.box(-3.5, -1, 1.5, -2.5, 1, 4, "steel2")               # the jaws
    m.box(2.5, -1, 1.5, 3.5, 1, 4, "steel2")
    m.anchor("lights", 0.5, 0.5)
    return m


def build_tool_wall():
    """v0.158 ground crew service rack for the hangar walkway: a pegboard of
    tools over a red drawer chest, a hose reel and a parts shelf, an amber
    work lamp. Faces the walkway (-y)."""
    m = F.Model(28, 6, 22)
    m.box(-14, 1, 0, 14, 3, 22, "gunmetal")
    m.box(-13.5, 0.5, 8.5, 13.5, 1, 21, "gunmetal2")
    m.box(-13, 0, 9, 13, 1, 20.5, "steel")
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 12.5) & (Y > 0) & (Y < 0.5) & (Z > 9.5) & (Z < 20) & (np.mod(X, 2) < 0.5) & (np.mod(Z, 2) < 0.5), "steel2")

    def tool(x, z0, z1, mat, head):
        m.box(x, -0.5, z0, x + 1, 0, z0 + (z1 - z0) * 0.55, mat)
        m.box(x + 0.25, -0.5, z0 + (z1 - z0) * 0.55, x + 0.75, 0, z1, "bare_metal")
        for a, b, c, d in head:
            m.box(x + a, -0.5, z1 + b, x + c, 0, z1 + d, "bare_metal")

    tool(-11.5, 11.5, 18, "orange", ((-1, -0.5, 2, 1),))
    tool(-8, 11, 17, "red", ((-0.5, 0, 0.25, 1.5), (0.75, 0, 1.5, 1.5)))
    tool(-5, 12.5, 18.5, "white", ((0, 0, 1, 1),))
    tool(-2, 10.5, 16.5, "orange", ((-1, 0, 0, 1), (1, 0, 2, 1)))
    tool(0.5, 14.5, 18.5, "cyan_dim", ((0, 0, 1, 1),))
    tool(9, 12, 18, "red", ((-0.5, 0, 0.25, 1.5), (0.75, 0, 1.5, 1.5)))
    tool(11.5, 11.5, 17, "white", ((-1, -0.5, 1.5, 1),))
    # hose reel on the board
    HB.wheel(m, 5, 16, 3.2, -1.5, 0, "gunmetal2")
    for r in (2.8, 2.0):                                     # the hose, turn on turn
        HB.wheel(m, 5, 16, r, -1.5, -0.5, "orange", r0=r - 0.6)
    HB.wheel(m, 5, 16, 1.0, -2, 0, "steel2")
    HB.wheel(m, 5, 16, 0.5, -2, -1, "dark")
    m.sag((7.8, -1, 15.5), (8.2, -1, 9), -1.0, 0.45, "orange2")
    m.box(7.7, -1.5, 8.2, 8.7, -0.5, 9.4, "brass")
    # drawer chest
    m.block(-13, -2.5, 0.5, 0, 1, 8, "red", r=0.5)
    m.box(-12.5, -2, 0, -0.5, 0.5, 0.5, "dark")
    for z, h in ((1, 2), (3.25, 1.75), (5.25, 1.25), (6.75, 0.75)):
        m.box(-12.5, -3, z, -0.5, -2.5, z + h, "red2")
        m.box(-12.5, -3, z, -0.5, -2.5, z + 0.5, "red_dark")
        m.box(-8.5, -3, z + h - 0.75, -4.5, -2.5, z + h - 0.25, "steel")
    m.block(-13, -2.5, 7.5, 0, 1, 8.5, "gunmetal2", r=0.5)
    m.box(-11, -1.5, 8.5, -8, 0, 9.5, "ochre")               # a box and a rag on it
    m.box(-5, -2, 8.5, -2.5, -0.5, 9, "ivory2")
    # parts shelf with canisters
    for z in (0, 5):
        m.box(2, -3, z, 13, 1, z + 1, "gunmetal2")
        m.box(2, -3, z + 0.5, 13, -2.5, z + 1, "steel2")
    for x in (2, 12.5):
        m.box(x, -3, 0, x + 0.5, -2.5, 9, "gunmetal2")
    for x, mat in ((4, "orange"), (7, "white"), (10, "teal")):
        m.cylinder((x, -1, 1), 1.2, 3, "z", mat)
        m.cylinder((x, -1, 4), 0.7, 0.5, "z", "steel")
        m.box(x - 0.5, -2.5, 2, x + 0.5, -2, 3, "stencil")
        m.cylinder((x, -1, 6), 1.1, 1.5, "z", "steel")
        m.cylinder((x, -1, 7.5), 0.8, 0.5, "z", mat)
    m.box(-14, -1, 21, 14, 1.5, 22, "orange")
    for x in (-7.5, 7.5):
        m.box(x - 2, -1, 20.5, x + 2, -0.5, 21, "gunmetal2")
        m.box(x - 1.5, -1, 20, x + 1.5, -0.5, 20.5, "lamp_amber")
        m.anchor("lights", x, -0.5)
    return m


def build_bay_door_tall():
    """v0.23 hangar space door, sized for ships drawn to scale: 176 wide
    (11 tiles), opening 160 x 83 voxels, so even capital hulls pass through
    it. Same parts as build_bay_door."""
    m = V.Model(176, 4, 90)
    L = KL.Lights()
    m.box(-88, -2, 0, 88, 2, 90, "gunmetal")
    m.box(-80, -2, 2, 80, 2, 85, "empty")
    m.box(-80, 1, 2, 80, 2, 90, "dark")
    rng = np.random.RandomState(7)
    for _ in range(90):
        x = rng.randint(-80, 80)
        z = rng.randint(3, 85)
        i, _j = K.idx(m, x + 0.5, 0)
        m.g[i, 3, z] = M[rng.choice(["lamp_white", "window_dim", "window_dim", "teal_glow_dim"])]
    X, _Y = K.xy(m)
    m.g[(np.abs(X[:, 0]) < 80), 2, 2] = M["teal_glow_dim"]
    for x0 in (-88, 80):
        m.box(x0, -2, 0, x0 + 8, -1, 90, "white")
        m.box(x0 + 2, -2, 8, x0 + 6, -1, 80, "orange")
        m.box(x0 + 3, -2, 10, x0 + 5, -1, 78, "orange2")
    m.box(-88, -2, 85, 88, -1, 90, "white")
    m.box(-88, -2, 87, 88, -1, 88, "orange")
    sill = K.rect_mask(m, -80, -2, 80, 2)
    s = (np.floor(X) % 6) < 3
    m.g[sill & s, 0:2] = M["hazard"]
    m.g[sill & ~s, 0:2] = M["hazard_k"]
    for x in (-84.5, -42.5, -0.5, 41.5, 83.5):
        L.add(m, x, -1.5, 89, "lamp_red" if abs(x) > 60 else "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_bay_door_tall_shut():
    m = build_bay_door_tall()
    X, _Y = K.xy(m)
    for z in range(2, 85):
        band = M["steel2"] if z % 3 == 0 else M["gunmetal2"]
        m.g[np.abs(X[:, 0]) < 80, 0:4, z] = band
    return m


def build_bay_door_frame():
    """v0.62 the space door's frame alone: pillars, header and sill with no
    view of space in the opening, drawn over the door's slats as they lift
    (godot/src/stations/bay_door.gd). Each pillar carries a warning beacon
    under the header that spins while the door moves."""
    m = build_bay_door_tall()
    X, _Y = K.xy(m)
    m.g[np.abs(X[:, 0]) < 80, :, 2:85] = M["empty"]
    for x0 in (-88, 80):
        m.box(x0 + 1, -2, 76, x0 + 7, -1, 83, "gunmetal2")
        m.box(x0 + 2, -2, 77, x0 + 6, -1, 82, "lamp_amber")
    return m


def build_bay_door_slat(low=False):
    """v0.62 one of the space door's four lifting slats, 160 x 21 voxels:
    heavy banded plate with stiffener ribs; the lowest slat has a hazard
    chevron kick edge and a row of red seal lamps."""
    m = V.Model(160, 4, 22)
    m.box(-80, -1, 0, 80, 2, 21, "gunmetal2")
    X, _Y = K.xy(m)
    xs = np.abs(X[:, 0]) < 80
    for z in range(0, 21):
        if z % 4 == 1:
            m.g[xs, 0:2, z] = M["steel2"]
    for x in range(-76, 77, 19):
        m.box(x, -2, 1, x + 2, -1, 20, "steel2")
    m.box(-80, -2, 20, 80, 2, 21, "dark")
    if low:
        for z in range(0, 5):
            s = (np.floor(X[:, 0] + z) % 8) < 4
            m.g[xs & s, 0, z] = M["hazard"]
            m.g[xs & ~s, 0, z] = M["hazard_k"]
        for x in range(-70, 71, 20):
            K.vox(m, x + 0.5, -1.5, 6, "lamp_red")
    else:
        m.box(-2, -2, 6, 2, -1, 15, "orange")
    return m


MODELS = {
    "vx_int_bay_door_frame": build_bay_door_frame,
    "vx_int_bay_door_slat": build_bay_door_slat,
    "vx_int_bay_door_slat_low": lambda: build_bay_door_slat(True),
    "vx_int_ship_floor": build_ship_floor,
    "vx_int_ship_cargo": build_ship_cargo,
    "vx_int_ship_hall": build_ship_hall,
    "vx_int_bulkhead": build_bulkhead,
    "vx_int_ship_nose": build_ship_nose,
    "vx_int_ship_engine": build_ship_engine,
    "vx_int_ship_ramp": build_ship_ramp,
    "vx_int_helm": build_helm,
    "vx_int_pilot_seat": KR.finished(build_pilot_seat, seed=35, dapple=0.18, nick=0.04, shade=0.5),
    "vx_int_crew_seat": build_crew_seat,
    "vx_int_craft_bench": build_craft_bench,
    "vx_int_bay_floor": build_bay_floor,
    "vx_int_bay_edge": build_bay_edge,
    "vx_int_bay_door": build_bay_door,
    "vx_int_bay_door_shut": build_bay_door_shut,
    "vx_int_bay_door_tall": build_bay_door_tall,
    "vx_int_bay_door_tall_shut": build_bay_door_tall_shut,
    "vx_int_clamp": build_clamp,
    "vx_int_tool_wall": build_tool_wall,
}

# v0.29 rough finish: worn, uneven deck plating with variants
KR.add_floor_variants(MODELS, "vx_int_ship_floor", build_ship_floor, 31, plates=0, features=("hatch", "cable", "scuff"),
                      matte=False)
# hangar decks: their own heavy plate (_hangar_deck); the variants are other
# plain plates and features


def _hd(build, seed):
    def b():
        m = build()
        KR._wear(m, random.Random(seed))
        return m
    b.__doc__ = build.__doc__
    return b


MODELS["vx_int_bay_floor"] = _hd(build_bay_floor, 33)
for _k, (_f, _s) in enumerate(((None, 41), ("stain", 42), ("tiedown", 43), ("grate", 44))):
    MODELS["vx_int_bay_floor_v%d" % (_k + 2)] = _hd(build_hangar_deck(_f, _s), _s)
MODELS["vx_int_hangar_deck"] = _hd(build_hangar_deck(None, 51), 51)
for _k, (_f, _s) in enumerate(((None, 52), (None, 53), ("grate", 54), ("stain", 55), ("tiedown", 56), ("stain", 57))):
    MODELS["vx_int_hangar_deck_v%d" % (_k + 2)] = _hd(build_hangar_deck(_f, _s), _s)
MODELS["vx_int_bay_edge"] = _hd(build_bay_edge, 35)
MODELS["vx_int_hangar_line"] = _hd(build_hangar_line, 36)
MODELS["vx_int_ship_cargo"] = KR.floor_tile(build_ship_cargo, 36, matte=False)
MODELS["vx_int_ship_hall"] = KR.floor_tile(build_ship_hall, 37, matte=False)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_int_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", *F.save(m, n, fast))


if __name__ == "__main__":
    main()
