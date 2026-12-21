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
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import interior as I  # noqa: E402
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


def _hull_wall(L, lamp=True):
    """L long (x) hull wall, 4 thick, standing from the hangar floor. The -y
    face is the hull exterior seen from the hangar (white with livery), the
    +y face the interior; the cut top shows structure."""
    m = V.Model(L, 6, WALL_H)
    h = L // 2
    m.box(-h, -3, 0, h, 3, WALL_H, "gunmetal2")
    for j, outer in ((0, True), (5, False)):
        if outer:
            m.g[:, j, 1:WALL_H - 1] = M["white"]
            m.g[:, j, 0] = M["dark"]
            m.g[:, j, 3] = M["orange"]
            m.g[:, j, 4] = M["orange2"]
            m.g[:, j, WALL_H - 2] = M["white2"]
        else:
            m.g[:, j, DECK_H:WALL_H - 1] = M["gunmetal"]
            m.g[:, j, DECK_H + 4] = M["steel2"]
    X, _Y = K.xy(m)
    # panel joints on the outer skin
    for x in range(-h, h, 8):
        i, _j = K.idx(m, x + 0.5, 0)
        m.g[i, 0, 1:WALL_H - 2] = M["white2"]
    # cut top: dark core between white skins, orange inner trim
    m.g[:, 0, WALL_H - 1] = M["white"]
    m.g[:, 1, WALL_H - 1] = M["white"]
    m.g[:, 2, WALL_H - 1] = M["white2"]
    m.g[:, 3, WALL_H - 1] = M["orange"]
    m.g[:, 4, WALL_H - 1] = M["gunmetal"]
    m.g[:, 5, WALL_H - 1] = M["gunmetal"]
    if lamp:
        for x in range(-h + 4, h, 8):
            K.vox(m, x + 0.5, 2.5, DECK_H + 5, "cyan")
            m.anchor("lights", x + 0.5, 2.5)
    return m


def build_hull_ew():
    return _hull_wall(16)


def build_hull_ew_fitted(kind, seed):
    """v0.37: a hull wall section with one of the station wall fittings
    (interior.WALL_FITTINGS) squeezed onto its room-facing skin."""
    def b():
        import random as _r
        m = _hull_wall(16)
        L = KL.Lights()
        I._ZMAP[:] = [5.0, 0.5]
        try:
            I._wall_fitting(m, L, kind, _r.Random(seed))
        finally:
            I._ZMAP[:] = [6.0, 1.0]
        L.finish(m, beacon=False)
        return m
    b.__doc__ = "Hull wall with a %s fitting (v0.37)." % kind
    return b


def build_hull_ns():
    a = _hull_wall(16)
    m = V.Model(6, 16, WALL_H)
    m.g = np.ascontiguousarray(a.g.transpose(1, 0, 2))
    m.anchors = {"lights": [[p[1], p[0]] for p in a.anchors.get("lights", [])]}
    return m


def build_bulkhead():
    """Interior partition across the ship (16 wide) with an open lit hatch
    in the middle (6 voxels wide)."""
    m = V.Model(16, 4, WALL_H)
    L = KL.Lights()
    m.box(-8, -2, DECK_H, 8, 2, WALL_H, "gunmetal")
    m.g[:, 0, DECK_H:WALL_H] = M["white2"]
    m.g[:, 0, DECK_H + 1] = M["gunmetal2"]
    m.box(-3, -2, DECK_H, 3, 2, WALL_H, "empty")
    for x0 in (-4, 3):
        m.box(x0, -2, DECK_H, x0 + 1, 2, WALL_H, "orange")
        m.box(x0, -2, DECK_H, x0 + 1, -1, DECK_H + 2, "hazard_k")
    m.box(-4, -2, WALL_H - 1, 4, 2, WALL_H, "gunmetal2")
    L.add(m, -3.5, -1.5, WALL_H - 2, "lamp_green")
    L.add(m, 3.5, -1.5, WALL_H - 2, "lamp_green")
    m.paint_top(K.rect_mask(m, -8, -2, 8, 2), "gunmetal2")
    m.paint_top(K.rect_mask(m, -8, -1, 8, 1) & ~K.rect_mask(m, -4, -2, 4, 2), "dark")
    L.finish(m, beacon=False)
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
    """Stern engine pod: 24 wide, 24 long, nozzle facing south. A deep bell
    (kit_hulls.bell): petalled lip, sooty bore, layered glow and a centre
    plug, cooling ribs and heat-blued metal, idling on a pilot light while
    the ship is parked (voxel.gd ENGINES_IDLE). Service hatch, vent grille,
    pipe runs and grime on top."""
    import kit_hulls as H
    m = V.Model(24, 24, 16)
    L = KL.Lights()
    m.box(-11, -8, 0, 11, 12, 15, "gunmetal")
    KI.shell_paint(m, 1, 14, "white")
    m.box(-11, -8, 4, 11, 12, 6, "orange")
    m.box(-12, -8, 2, 12, -7, 14, "gunmetal2")
    # the bell, built facing -x in a scratch model and turned to face -y
    b = V.Model(24, 24, 16)
    H.bell(b, -12, 0, 8, 6.2, length=6)
    g = np.rot90(b.g, 1, (0, 1))
    m.g[g != 0] = g[g != 0]
    # carve the bore through the bulkhead behind the lip too
    x, y, z = m._grid()
    rr = np.hypot(x, z - 8)
    m.g[(rr < 5.4) & (y < -9) & (y > -12)] = 0
    m.g[(rr < 5.4) & (rr >= 4.6) & (y < -9) & (y > -10)] = M["engine_rim"]
    m.paint_top(K.rect_mask(m, -11, -8, 11, 12), "white2")
    m.paint_top(K.rect_mask(m, -9, -6, 9, 10), "gunmetal2")
    K.vent_grille(m, -7, -4, 7, 8, 15, glow="engine_dim", along="x")
    # service hatch, pipe runs and wear on the roof
    X, Y = K.xy(m)
    hatch = K.rect_mask(m, 3, 4, 9, 9)
    m.paint_top(hatch, "white")
    m.paint_top(hatch & ~K.rect_mask(m, 4, 5, 8, 8), "dark")
    m.paint_top(K.rect_mask(m, 6, 6, 7, 7), "bare_metal")
    for px in (-10.5, 10.5):
        m.g[(np.abs(x - px) < 0.6) & (y > -8) & (y < 11) & (np.abs(z - 12.5) < 0.6)] = M["pipe"]
        m.g[(np.abs(x - px) < 0.9) & (np.mod(np.floor(y), 5) == 0) & (y > -8) & (y < 11) &
            (np.abs(z - 12.5) < 0.9)] = M["steel2"]
    h = m.heights()
    rng = np.random.default_rng(7)
    for (i, j) in zip(*np.nonzero(h > 0)):
        top = m.g[i, j, h[i, j] - 1]
        if top in (M["white"], M["white2"]) and rng.random() < 0.07:
            m.g[i, j, h[i, j] - 1] = M["grime"] if rng.random() < 0.7 else M["bare_metal"]
    # soot creeping back over the roof from the nozzle
    near = (Y < -4) & (h > 0)
    for (i, j) in zip(*np.nonzero(near)):
        if rng.random() < 0.3 and m.g[i, j, h[i, j] - 1] in (M["white"], M["white2"], M["gunmetal2"]):
            m.g[i, j, h[i, j] - 1] = M["soot"]
    L.add(m, 0.5, -11.5, 15, "lamp_amber")
    L.finish(m, beacon=False)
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
    m = build_pilot_seat()
    m.g[m.g == M["orange"]] = M["steel2"]
    return m


# ================================================================ habitation


def build_craft_bench():
    """Crafting bench: a workbench against the north wall with a pegboard,
    a vice, a fabricator arm over a glowing work plate and parts bins."""
    m = V.Model(32, 14, 20)
    L = KL.Lights()
    m.box(-15, -2, 0, 15, 6, 7, "gunmetal")
    m.box(-16, -3, 7, 16, 6, 8, "steel")
    m.paint_top(K.rect_mask(m, -16, -3, 16, 6), "steel2")
    m.paint_top(K.ring_of_rect(m, -16, -3, 16, 6), "orange")
    KI.face_cells(m, -14, 14, 2, 3, "orange", j=1)
    for x in (-10, 0, 10):
        KI.face_cells(m, x - 3, x + 3, 3, 6, "gunmetal2", j=1)
        KI.face_cells(m, x - 0.5, x + 0.5, 4, 5, "steel", j=1)
    # pegboard back with tools
    m.box(-16, 5, 8, 16, 7, 20, "gunmetal2")
    m.box(-15, 5, 9, 15, 6, 19, "dark")
    for (x, z0, z1, mat) in ((-12, 12, 18, "steel"), (-9, 13, 18, "orange"), (-6, 11, 17, "steel2"),
                             (9, 12, 18, "steel"), (12, 14, 18, "red")):
        m.box(x, 5, z0, x + 1, 6, z1, mat)
    # glowing work plate + fabricator arm
    m.box(-4, -1, 8, 4, 4, 9, "cyan_dim")
    m.paint_top(K.rect_mask(m, -3, 0, 3, 3), "cyan")
    m.box(-1, 3, 9, 1, 5, 16, "gunmetal")
    m.box(-1, 0, 15, 1, 4, 17, "gunmetal")
    m.box(-1, 0, 13, 1, 1, 15, "orange")
    L.add(m, 0.5, 0.5, 12, "cyan")
    # vice and a part on the left, bins on the right
    m.box(-13, -1, 8, -8, 3, 10, "gunmetal2")
    m.box(-12, 0, 10, -9, 2, 11, "copper")
    for i, mat in enumerate(("orange", "teal", "blue")):
        x0 = 7 + i * 3
        m.box(x0, -2, 8, x0 + 3, 2, 11, mat)
        m.paint_top(K.rect_mask(m, x0, -2, x0 + 3, 2), "dark")
    L.add(m, 14.5, 4.5, 19, "lamp_amber")
    L.finish(m, beacon=False)
    m.anchor("use", 0, -10)
    return m


def build_bunk():
    """Crew bunk and locker along a side wall (long in y)."""
    m = V.Model(14, 30, 12)
    L = KL.Lights()
    m.box(-7, -15, 0, 7, 9, 4, "gunmetal2")
    m.box(-6, -14, 4, 6, 8, 6, "white2")
    m.box(-6, 4, 6, 6, 8, 7, "white")
    m.box(-6, -14, 6, 6, -2, 7, "orange2")
    m.box(-7, -15, 4, 7, -14, 7, "gunmetal")
    # locker at the north end
    m.box(-7, 9, 0, 7, 15, 12, "gunmetal")
    m.box(-7, 9, 1, 7, 10, 11, "white")
    m.box(-0.5, 9, 1, 0.5, 10, 11, "gunmetal2")
    L.add(m, 3.5, 9.5, 8, "lamp_green")
    L.finish(m, beacon=False)
    return m


def build_cargo_box():
    """One standard cargo container (12x12, 10 tall), livery-tinted orange."""
    m = V.Model(14, 14, 11)
    I._crate(m, -6, -6, 0, 6, 6, 10, "orange", edge="gunmetal2", top="orange2")
    KI.face_cells(m, -4, 4, 3, 7, "white", j=1)
    KI.face_cells(m, -3, 3, 4, 6, "dark", j=1)
    m.paint_top(K.rect_mask(m, -2, -2, 2, 2), "gunmetal2")
    return m


def build_cargo_box_small():
    m = V.Model(10, 10, 8)
    I._crate(m, -4, -4, 0, 4, 4, 7, "white", edge="gunmetal2", top="white2")
    KI.face_cells(m, -3, 3, 2, 3, "orange", j=1)
    return m


# ================================================================ hangar


def _hangar_deck(m, feature=None, seed=1, big=False):
    """v0.37 hangar deck: one heavy bolted plate per tile in light matte
    grey (v0.38: plain, soft flush seams), and optionally a
    feature: a tie-down ring, a floor grate, an oil stain or stencil marks.
    Lighter and coarser than any ship deck so the two never read alike."""
    rnd = np.random.RandomState(seed)
    m.box(-8, -8, 0, 8, 8, 2, "hdeck2")
    full = K.rect_mask(m, -8, -8, 8, 8)
    X, Y = K.xy(m)
    gu, gv = np.floor(X + 8).astype(int), np.floor(Y + 8).astype(int)
    m.paint_top(full, "hdeck")
    # v0.38: no raised tread (it read as noise across a whole hangar); a
    # plain heavy plate, calmer than the props and ships standing on it
    # sunk seam on the west and south edges, bolts in the corners
    seam = full & ((gu == 0) | (gv == 0))
    for (i, j) in zip(*np.nonzero(seam)):
        m.g[i, j, 1] = M["hdeck2"]                  # v0.38: soft flush seam
        m.g[i, j, 2] = 0
    for (bx, by) in ((2, 2), (13, 13)):
        m.g[bx, by, 1] = M["steel2"]
    if feature == "tiedown":
        # a recessed tie-down: dark pocket, a steel ring standing in it
        for (i, j) in zip(*np.nonzero(full & (np.abs(X + 0.0) < 2.5) & (np.abs(Y + 0.0) < 2.5))):
            m.g[i, j, 2] = 0
            m.g[i, j, 1] = M["umbra_black"]
        ring = full & (np.abs(np.hypot(X, Y) - 1.6) < 0.6)
        for (i, j) in zip(*np.nonzero(ring)):
            m.g[i, j, 1] = M["steel"]
            if (i + j) % 2:
                m.g[i, j, 2] = M["steel2"]
        for (i, j) in zip(*np.nonzero(full & (np.abs(np.abs(X) - 3.5) < 0.5) & (np.abs(Y) < 0.5))):
            m.g[i, j, 2] = M["hazard"]
    elif feature == "grate":
        sel = full & (gu >= 4) & (gu < 12) & (gv >= 5) & (gv < 11)
        for (i, j) in zip(*np.nonzero(sel)):
            m.g[i, j, 2] = 0
            m.g[i, j, 1] = M["umbra_black"] if gu[i, j] % 2 == 0 else M["steel2"]
        for (i, j) in zip(*np.nonzero(full & (gu >= 3) & (gu < 13) & (gv >= 4) & (gv < 12) & ~sel)):
            m.g[i, j, 2] = M["hdeck3"]
    elif feature == "stain":
        cx, cy = rnd.uniform(-3, 3), rnd.uniform(-3, 3)
        d = np.hypot(X - cx, (Y - cy) * 1.3)
        for (i, j) in zip(*np.nonzero(full & (d < 4.2))):
            k = 2 if m.g[i, j, 2] else 1
            if rnd.rand() < (0.9 if d[i, j] < 2.5 else 0.45):
                m.g[i, j, k] = M["soot"] if rnd.rand() < 0.6 else M["grime"]
    elif feature == "stencil":
        # a painted bay number block and an arrow, worn
        for (i, j) in zip(*np.nonzero(full & (gu >= 3) & (gu < 7) & (gv >= 9) & (gv < 13))):
            if rnd.rand() < 0.8:
                m.g[i, j, 1] = M["stencil"]
                m.g[i, j, 2] = 0
        arrow = full & (((gv == 4) & (gu >= 8) & (gu < 13)) | ((np.abs(gu - 11) + np.abs(gv - 4) == 1) & (gu >= 11)))
        for (i, j) in zip(*np.nonzero(arrow)):
            if rnd.rand() < 0.85:
                m.g[i, j, 1] = M["opt_yellow"]
                m.g[i, j, 2] = 0
    return full


def build_hangar_deck(feature=None, seed=1):
    def b():
        m = V.Model(16, 16, 2)
        KR.grow(m, 2)
        _hangar_deck(m, feature, seed)
        return m
    b.__doc__ = "Hangar deck tile (%s)." % (feature or "plain")
    return b


def build_bay_floor():
    """Hangar landing deck (v0.37): plain hangar deck plate (its variants
    add tie-downs, stains and stencils)."""
    m = V.Model(16, 16, 2)
    KR.grow(m, 2)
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
    m = V.Model(16, 16, 2)
    KR.grow(m, 2)
    full = _hangar_deck(m, None, 4)
    X, Y = K.xy(m)
    band = full & (Y >= 4) & (Y < 7)
    m.paint_top(band, "gold")
    m.paint_top(band & (np.floor(X + 8) % 6 < 2) & (Y >= 5), "hazard_k")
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
    m = V.Model(8, 8, 4)
    m.box(-4, -4, 0, 4, 4, 2, "gunmetal2")
    m.box(-3, -3, 2, 3, 3, 4, "hazard")
    K.hazard(m, K.rect_mask(m, -3, -3, 3, 3))
    K.vox(m, 0.5, 0.5, 3, "cyan")
    m.anchor("lights", 0.5, 0.5)
    return m


def build_bay_console():
    """Bay control post with a holo bay number plate."""
    m = V.Model(8, 8, 16)
    L = KL.Lights()
    m.box(-3, -3, 0, 3, 3, 2, "gunmetal2")
    m.box(-1, -1, 2, 1, 2, 12, "gunmetal")
    m.box(-4, -2, 12, 4, 2, 16, "gunmetal2")
    m.box(-3, -2, 13, 3, -1, 15, "cyan")
    m.paint_top(K.rect_mask(m, -4, -2, 4, 2), "orange")
    L.add(m, 0.5, -1.5, 14, "cyan")
    L.finish(m, beacon=False)
    m.anchor("use", 0, -6)
    return m


def build_fuel_cart():
    """Ground crew fuel cart with a hose reel."""
    m = V.Model(16, 10, 9)
    L = KL.Lights()
    m.box(-7, -4, 1, 7, 4, 5, "orange")
    m.box(-7, -4, 1, 7, -3, 2, "gunmetal2")
    for x in (-5, 5):
        for y in (-4, 4):
            m.box(x - 1, y - 1, 0, x + 1, y, 2, "dark")
    m.box(-6, -3, 5, 0, 3, 8, "white")
    x, y, z = m._grid()
    reel = (np.hypot(x - 4, z - 6) < 2.6) & (np.abs(y) < 2)
    m.g[reel] = M["gunmetal"]
    m.g[reel & (np.hypot(x - 4, z - 6) < 1.4)] = M["red"]
    L.add(m, -6.5, -3.5, 7, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_hangar_terminal():
    """v0.158 bay services terminal: a tall kiosk at the foot of your bay
    (hangar_ops.gd). A slanted screen faces the walkway (-y) showing your
    ship's outline over a cyan grid under an orange header; a card slot on
    the post and an amber service beacon on top."""
    m = V.Model(14, 8, 24)
    L = KL.Lights()
    m.box(-6, -3, 0, 6, 4, 2, "gunmetal2")
    m.paint_top(K.ring_of_rect(m, -6, -3, 6, 4), "hazard")
    K.hazard(m, K.ring_of_rect(m, -6, -3, 6, 4))
    m.box(-4, 0, 2, 4, 3, 12, "gunmetal")
    m.box(-4, -1, 2, 4, 0, 12, "white")
    m.box(-4, -1, 7, 4, 0, 8, "orange")
    m.box(1, -2, 9, 3, -1, 11, "gunmetal2")
    K.vox(m, 2, -1.5, 10, "lamp_green")
    # the head: a wide frame with a screen stepped back toward the top
    m.box(-7, -2, 12, 7, 4, 22, "gunmetal")
    m.box(-6, -3, 12, 6, -2, 17, "cyan_dim")
    m.box(-6, -2, 17, 6, -1, 21, "cyan_dim")
    m.box(-6, -1, 21, 6, 0, 22, "cyan_dim")
    m.box(-6, -3, 16, 6, -2, 17, "orange")
    X, Z = np.meshgrid(np.arange(m.sx) - m.sx / 2 + 0.5, np.arange(m.sz), indexing="ij")
    j = 0
    for i in range(m.sx):
        for z in range(12, 16):
            x = i - m.sx / 2 + 0.5
            # grid lines and a ship outline (nose up the screen)
            if (int(x) % 3 == 0 or z == 12) and abs(x) < 6:
                m.g[i, j, z] = M["cyan"]
            w = 3.5 - (z - 12) * 0.8
            if abs(x) < w and abs(x) > w - 1.4:
                m.g[i, j, z] = M["white"]
    j = 1
    for i in range(m.sx):
        x = i - m.sx / 2 + 0.5
        for z in range(17, 21):
            if abs(x) < 6 and (z == 18 and abs(x) < 4 or z == 20 and abs(x) < 2.5):
                m.g[i, j, z] = M["white"]
            elif abs(x) < 6 and z == 19 and x < 1:
                m.g[i, j, z] = M["green_glow"]
    m.box(-7, -2, 22, 7, 4, 23, "gunmetal2")
    m.box(-1, 0, 23, 1, 2, 24, "lamp_amber")
    L.add(m, 0.5, 1, 23.5, "lamp_amber")
    L.add(m, 0.5, -2.5, 14, "cyan")
    L.finish(m, beacon=False)
    m.anchor("use", 0, -8)
    return m


def build_tool_wall():
    """v0.158 ground crew service rack for the hangar walkway: a pegboard of
    tools over a red drawer chest, a hose reel and a parts shelf, an amber
    work lamp. Faces the walkway (-y)."""
    m = V.Model(28, 6, 22)
    L = KL.Lights()
    m.box(-14, 1, 0, 14, 3, 22, "gunmetal")
    m.box(-14, 2, 0, 14, 3, 22, "gunmetal2")
    m.box(-13, 0, 9, 13, 1, 21, "steel")
    # pegboard holes and tools
    for x in range(-12, 13, 2):
        for z in range(10, 21, 2):
            K.vox(m, x + 0.5, 0.5, z, "dark")
    for x, z0, z1, mat in ((-11, 13, 19, "orange"), (-8, 12, 18, "red"), (-5, 14, 20, "white"), (-2, 11, 17, "orange"),
                           (1, 15, 20, "cyan_dim"), (8, 13, 19, "red"), (11, 12, 18, "white")):
        m.box(x, -1, z0, x + 1, 0, z1, mat)
        m.box(x - 1, -1, z1 - 1, x + 2, 0, z1, mat)
    # hose reel on the board
    xg, yg, zg = m._grid()
    reel = (np.hypot(xg - 5, zg - 16) < 3.2) & (yg > -1.5) & (yg < 0.5)
    m.g[reel] = M["gunmetal2"]
    m.g[reel & (np.hypot(xg - 5, zg - 16) < 2.0)] = M["orange"]
    m.g[reel & (np.hypot(xg - 5, zg - 16) < 0.8)] = M["dark"]
    # drawer chest
    m.box(-13, -3, 0, 0, 1, 8, "red")
    for z in (2, 4, 6):
        m.box(-12, -3, z, -1, -2, z + 1, "red_dark")
        m.box(-8, -3, z, -5, -2, z + 1, "steel2")
    m.paint_top(K.rect_mask(m, -13, -3, 0, 1), "gunmetal2")
    # parts shelf with canisters
    m.box(2, -3, 0, 13, 1, 1, "gunmetal2")
    m.box(2, -3, 5, 13, 1, 6, "gunmetal2")
    for x, mat in ((4, "orange"), (7, "white"), (10, "teal")):
        m.box(x - 1, -2, 1, x + 1, 0, 5, mat)
        m.box(x - 1, -2, 6, x + 1, 0, 8, "steel")
    m.box(-14, -1, 21, 14, 1, 22, "orange")
    L.add(m, -7.5, -0.5, 21, "lamp_amber")
    L.add(m, 7.5, -0.5, 21, "lamp_amber")
    L.finish(m, beacon=False)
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
    "vx_int_hull_ew": build_hull_ew,
    "vx_int_hull_ns": build_hull_ns,
    "vx_int_bulkhead": build_bulkhead,
    "vx_int_ship_nose": build_ship_nose,
    "vx_int_ship_engine": build_ship_engine,
    "vx_int_ship_ramp": build_ship_ramp,
    "vx_int_helm": build_helm,
    "vx_int_pilot_seat": KR.finished(build_pilot_seat, seed=35, dapple=0.18, nick=0.04, shade=0.5),
    "vx_int_crew_seat": KR.finished(build_crew_seat, seed=36, dapple=0.18, nick=0.04, shade=0.5),
    "vx_int_craft_bench": KR.finished(build_craft_bench, seed=37, dapple=0.16, nick=0.03, shade=0.5, grain=0.6),
    "vx_int_bunk": KR.finished(build_bunk, seed=38, dapple=0.18, nick=0.04, shade=0.5),
    "vx_int_cargo_box": build_cargo_box,
    "vx_int_cargo_box_small": build_cargo_box_small,
    "vx_int_bay_floor": build_bay_floor,
    "vx_int_bay_edge": build_bay_edge,
    "vx_int_bay_door": build_bay_door,
    "vx_int_bay_door_shut": build_bay_door_shut,
    "vx_int_bay_door_tall": build_bay_door_tall,
    "vx_int_bay_door_tall_shut": build_bay_door_tall_shut,
    "vx_int_clamp": build_clamp,
    "vx_int_bay_console": build_bay_console,
    "vx_int_fuel_cart": build_fuel_cart,
    "vx_int_hangar_terminal": KR.finished(build_hangar_terminal, seed=91, dapple=0.14, nick=0.03, shade=0.5),
    "vx_int_tool_wall": KR.finished(build_tool_wall, seed=92, dapple=0.16, nick=0.04, shade=0.5),
}
for _k, _f in enumerate(I.WALL_FITTINGS):
    MODELS["vx_int_hull_ew_v%d" % (_k + 2)] = KR.wrap(build_hull_ew_fitted(_f, 120 + _k), seed=130 + _k, grow_by=0,
                                                      chip=0.0, bump=0.0, dapple=0.1, south=0.25, light=0.0)

# v0.29 rough finish: worn, uneven deck plating with variants
KR.add_floor_variants(MODELS, "vx_int_ship_floor", build_ship_floor, 31, plates=0, features=("hatch", "cable", "scuff"),
                      matte=False)
# v0.37 hangar decks: their own heavy plate (_hangar_deck), roughened
# lightly; the variants are other plain plates and features
_HDECK = dict(chip=0.0, bump=0.0, dapple=0.03, grit=0.0015, light=0.3, matte=False)


def _hd(build, seed):
    def b():
        m = build()
        KR.roughen(m, seed=seed, chip=_HDECK["chip"], bump=0.0, dapple=_HDECK["dapple"], edge=1, light=_HDECK["light"])
        KR.debris(m, m.heights() > 0, seed=seed + 3, frac=_HDECK["grit"], mats=("hdeck3", "steel2", "soot"))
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
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
