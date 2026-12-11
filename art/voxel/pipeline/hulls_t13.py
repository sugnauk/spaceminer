"""Beltbreaker player hulls, tiers 1-3 (round 2): Sparrow, Pilgrim, Nomad,
Packhorse, Kestrel, Forge, Tender, Lodestar and Seeker, in the approved
round-1 style (hulls.py). Run from the repo root:

    python3 art/voxel/pipeline/hulls_t13.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Colour language: white / light-grey armour, gunmetal structure, orange
safety panels, black detail, blue thruster bells, cyan utility glow (the
`tractor` materials) and amber lit windows; heat parts use ember / furnace.

Manifest anchors (game px, sprite-local), as in hulls.py:
  muzzle   mining hardpoint tip(s)
  engine   one per thruster bell, on the rear face
  tractor  one
  lights   port red, starboard green, white tail (in that order)
  cargo    6 gravity-pod mounting centres, in fill order (port / starboard)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t13 as T  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t13 import sym, nav_lamps, cargo_points  # noqa: E402


def windscreen(m, x0, x1, y0, y1, ztop, step_x=None, mullion_x=None, seed=0):
    """Cut a stepped windscreen into the front of a cab block whose top is
    ztop: glass with white mullions and a few blue-lit cells."""
    scr = rect(m, x0, x1, y0, y1)
    K.cut_above(m, scr, ztop - 1)
    if step_x is not None:
        K.cut_above(m, rect(m, step_x, x1, y0, y1), ztop - 2)
    m.paint_top(scr, "glass")
    x, y = m.xy()
    mx = (x0 + x1) / 2 if mullion_x is None else mullion_x
    m.paint_top(scr & ((np.abs(y - (y0 + y1) / 2) < 0.6) | (np.abs(x - mx) < 0.5)), "white2")
    rng = np.random.default_rng(seed)
    cells = [(i, j) for i, j in zip(*np.nonzero(scr)) if (i + j) % 2 == 0]
    for (i, j) in cells:
        if rng.random() < 0.45:
            m.g[i, j, m.heights()[i, j] - 1] = V.M["engine_dim"]
    K.paint(m, x1 - 0.5, y1 - 1.5, "lamp_blue")


def laser_barrel(m, x0, x1, y, zc, r=1.0, ring_x=None):
    """Small mining laser: steel barrel, white ring, hot tip. Returns tip x."""
    m.cylinder((x0, y, zc), r, x1 - x0, "x", "steel")
    m.cylinder((x0 + 1, y, zc), r + 0.5, 1.0, "x", "gunmetal")
    m.cylinder((ring_x if ring_x is not None else x1 - 2, y, zc), r + 0.45, 1.0, "x", "white2")
    K.v(m, x1 - 0.5, y, int(zc), "laser")
    K.v(m, x1 - 1.5, y, int(zc), "ember")
    return x1


# ------------------------------------------------------------- sparrow


def sparrow():
    m = V.Model(44, 30, 16)
    # Heights: keel 3, fuselage 8, canopy 10, wings 2..4, fins 9,
    # nacelles centred z 4.5 (top 8), sensor nose z 4.5.
    m.polygon([(-16, -4), (8, -4), (15, -2), (15, 2), (8, 4), (-16, 4)], 0, 2.9, "gunmetal")
    m.polygon([(-15, -3), (6, -3), (13, -1.5), (13, 1.5), (6, 3), (-15, 3)], 1, 7.9, "white")
    x, y = m.xy()
    m.paint_top((m.heights() == 8) & (x > 6), "white2")
    # --- swept wings with tip fins ----------------------------------------
    for s in (1, -1):
        T.wing(m, [(6, 3), (-9, 14), (-15, 14), (-15, 3)], 1.5, 4.9, s)
        x, y = m.xy()
        ay = y * s
        w = (ay > 3) & (ay < 14) & (m.heights() == 5)
        lead = w & (x > 6 - (ay - 3) * 15 / 11 - 2.0)
        m.paint_top(lead, "gunmetal")
        m.paint_top(lead & (x > 6 - (ay - 3) * 15 / 11 - 1.0), "white2")
        m.paint_top(w & (np.abs(x + 14.5) < 0.6), "white2")
        m.paint_top(w & ~lead & (ay > 9.5) & (ay < 12), "orange")
        m.paint_top(w & ~lead & (ay > 9.5) & (ay < 12) & H.grid_mod(m, "x", 3), "orange2")
        m.paint_top(w & ~lead & (np.abs(ay - 8.5) < 0.5) & H.grid_mod(m, "x", 2), "dark")
        # wingtip fin: raked white plate, orange cap, lamp on top
        blk(m, -15, -9, *sym(s, 13, 14), 2, 7, "white")
        blk(m, -15, -11, *sym(s, 13, 14), 7, 9, "white")
        blk(m, -15, -12, *sym(s, 13, 14), 8, 9, "orange")
    # --- big engine nacelles ---------------------------------------------
    for s in (1, -1):
        yc = 5.0 * s
        m.cylinder((-17, yc, 4.5), 3.5, 16, "x", "white")
        m.cylinder((-1, yc, 4.5), 3.0, 2.5, "x", "gunmetal", r2=2.2)            # intake cone
        m.cylinder((-12, yc, 4.5), 3.9, 1.0, "x", "steel2")                    # band
        m.cylinder((-4, yc, 4.5), 3.8, 1.0, "x", "gunmetal")
        x, y = m.xy()
        m.paint_top(rect(m, -11, -4, *sym(s, 4, 6)), "orange")
        m.paint_top(rect(m, -11, -4, *sym(s, 4, 6)) & H.grid_mod(m, "x", 3), "orange2")
        m.paint_top(rect(m, -16, -12, *sym(s, 4, 6)) & H.grid_mod(m, "x", 2), "dark")
        H.bell(m, -22, yc, 4.5, 3.8, length=5)
        m.anchor("engine", -22, yc)
        # twin nose lasers on the nacelle intakes
        t = laser_barrel(m, 1, 7, yc, 4.5, r=0.9, ring_x=3)
        m.anchor("muzzle", t, yc)
    H.bell(m, -19, 0, 6.5, 2.2, length=3)
    m.anchor("engine", -19, 0)
    H.walls(m, -17, -1, lambda xx, z: "orange" if z == 6 else ("gunmetal" if z == 2 else
            ("white2" if int(np.floor(xx)) % 4 == 0 else None)), only=("white",))
    # --- canopy and spine --------------------------------------------------
    H.armour(m, -3, 9, -2, 2, 8, 10, under=None)
    windscreen(m, 3, 9, -2, 2, 10, step_x=7, seed=2)
    blk(m, -14, -3, -1, 1, 8, 9, "steel")
    K.vent(m, -13, -1, -6, 1, axis="x")
    K.paint(m, -4.5, 0.5, "orange")
    K.paint(m, -4.5, -0.5, "orange")
    H.mast(m, -9.5, 0, 9, 3, lamp="lamp_amber", bars=((1, 1),), mat="white2")
    # --- sensor nose: tapered radome, ringed probe, blue eye -------------
    m.cylinder((12, 0, 4.5), 2.2, 5, "x", "white2", r2=1.4)
    m.cylinder((14, 0, 4.5), 2.4, 1.0, "x", "gunmetal")
    m.cylinder((17, 0, 4.5), 0.9, 4, "x", "steel")
    m.cylinder((18.5, 0, 4.5), 1.3, 1.0, "x", "dark")
    K.v(m, 20.5, 0, 4, "lamp_blue")
    K.v(m, 21.5, 0, 4, "engine_dim")
    K.paint(m, 15.5, 0, "tractor")
    H.hull_walls(m, -15, 14, 8, seams=4, lit=5, seed=3)
    m.anchor("tractor", 2, 0)
    nav_lamps(m, -12.5, 13.5, -14.5, 0)
    cargo_points(m, [(9, 12.5), (9, -12.5), (-8, 20), (-8, -20), (-25, 14), (-25, -14)])
    return m


# ------------------------------------------------------------- pilgrim


def pilgrim():
    m = V.Model(52, 36, 20)
    # Heights: keel 3, hull / drone deck 7, coamings 10, rails 8, drones 12,
    # bridge 12 (+roof 14), antenna 18.
    m.polygon([(-22, -12), (16, -12), (23, -8), (23, 8), (16, 12), (-22, 12)], 0, 3.9, "gunmetal")
    m.polygon([(-21, -11), (14, -11), (21, -7), (21, 7), (14, 11), (-21, 11)], 1, 6.9, "white")
    x, y = m.xy()
    # --- drone deck ---------------------------------------------------------
    deck = rect(m, -21, 6, -9, 9)
    m.paint_top(deck, "deck")
    m.paint_top(deck & (H.grid_mod(m, "x", 4) | H.grid_mod(m, "y", 4)), "deck2")
    for s in (1, -1):
        T.launch_rail(m, -21, 5, 4.5 * s, 7, glow_step=None)
        T.mini_drone(m, -7, 4.5 * s, 8, accent="orange", facing=-1)
        # coaming sponsons with orange panels and hazard ends
        H.armour(m, -21, 7, *sym(s, 9, 12), 1, 10)
        H.panel(m, -16, -2, *sym(s, 10, 12), "orange", seam=[-9.5])
        H.hazard_edge(m, -21, -18, *sym(s, 9, 12))
        m.paint_top(rect(m, 1, 6, *sym(s, 9, 10)) & H.grid_mod(m, "x", 2), "tractor_dim")
    m.paint_top(rect(m, -20, 5, -1, 1), "hazard_k")
    m.paint_top(rect(m, -20, 5, -1, 1) & H.grid_mod(m, "x", 4), "hazard")
    # drone service hatch forward on the deck
    hatch = rect(m, -1, 5, -2, 2)
    m.paint_top(hatch, "gunmetal2")
    m.paint_top(H.ring(hatch), "dark")
    # --- bridge: overlooks the deck aft, windscreen forward ---------------
    H.armour(m, 6, 20, -9, 9, 6, 12, under=None)
    x, y = m.xy()
    K.cut_above(m, (x > 17) & (np.abs(y) > 6), 10)
    K.cut_above(m, (x > 19) & (np.abs(y) > 4), 9)
    H.armour(m, 8, 16, -6, 6, 12, 14, under=None)
    windscreen(m, 16, 20, -6, 6, 12, step_x=18, seed=4)
    # aft control windows looking over the deck (side faces toward -x)
    H.wall_x(m, -8, 8, lambda yy, z: ("window" if int(np.floor(yy)) % 4 == 0 else "window_dim") if z in (9, 10) and int(np.floor(yy)) % 2 == 0 else None,
             only=("white", "white2"), front=False, z0=8, z1=11)
    m.paint_top(rect(m, 6, 8, -6, 6) & H.grid_mod(m, "y", 2), "window_dim")
    for s in (1, -1):
        H.windows(m, 9, 16, 8.5 * s, seed=6 + s)
        H.panel(m, 9, 14, *sym(s, 2, 5), "orange")
    m.paint_top(rect(m, 8, 16, -1, 1), "white2")
    H.mast(m, 10.5, -3.5, 14, 4, lamp="lamp_amber", bars=((2, 1),), mat="white2")
    K.dish(m, 12.5, 3.5, 14, r=1.6)
    # nose: gunmetal bumper, orange cap, small laser, floodlights
    H.armour(m, 20, 24, -6, 6, 0, 6, mat="gunmetal", trim="steel2", under=None)
    H.panel(m, 20, 23, -4, 4, "orange")
    K.chevrons(m, 20, -4, 23, 4, period=1, a="orange", b="orange2")
    for py in (-5.5, 5.5):
        K.stack(m, 22.5, py, "lamp_amber")
    t = laser_barrel(m, 22, 26, 0, 3, r=1.1)
    m.anchor("muzzle", t, 0)
    # --- engines under the deck lip -------------------------------------
    for s in (1, -1):
        H.bell(m, -26, 7.5 * s, 4, 3.4, length=4)
        m.anchor("engine", -26, 7.5 * s)
    H.bell(m, -25, 0, 3.5, 2.6, length=4)
    m.anchor("engine", -25, 0)
    H.hull_walls(m, -21, 22, 10, seams=5, lit=5, seed=5)
    H.hull_walls(m, 6, 20, 12, seams=3, band=False, lit=9, seed=8)
    m.anchor("tractor", 12, 0)
    nav_lamps(m, -19.5, 10.5, -20.5, 0)
    cargo_points(m, [(-4, 17.5), (-4, -17.5), (10, 17.5), (10, -17.5), (-18, 17.5), (-18, -17.5)])
    return m


# --------------------------------------------------------------- nomad


def nomad():
    m = V.Model(70, 38, 22)
    # Heights: keel 3, hull 9, work deck 7, rear modules 9 / 13 / 16,
    # bridge 13, crane boom to 19, drills centred z 4.
    m.polygon([(-30, -10), (24, -10), (29, -7), (29, 7), (24, 10), (-30, 10)], 0, 3.9, "gunmetal")
    m.polygon([(-29, -9), (22, -9), (27, -6), (27, 6), (22, 9), (-29, 9)], 1, 8.9, "white")
    x, y = m.xy()
    # --- work deck (mid): lowered, wide, deck plates, hazard edges ------
    K.cut_above(m, rect(m, -7, 15, -16, 16), 7)
    blk(m, -7, 15, -16, 16, 1, 6, "gunmetal")
    blk(m, -7, 15, -16, 16, 6, 7, "deck")
    m.paint_top(rect(m, -7, 15, -16, 16) & (H.grid_mod(m, "x", 5) | H.grid_mod(m, "y", 5)), "gunmetal2")
    m.paint_top(rect(m, -7, 15, -16, 16) & H.grid_mod(m, "x", 5, 2) & H.grid_mod(m, "y", 5, 2), "steel")
    for s in (1, -1):
        H.hazard_edge(m, -7, 15, *sym(s, 15, 16))
        for tx in (-4.5, 3.5, 11.5):
            K.paint(m, tx, 13.5 * s, "steel")
    # parked deck cargo: orange container and a hazard-striped skid
    blk(m, 1, 9, -13, -6, 7, 11, "orange")
    m.paint_top(H.ring(rect(m, 1, 9, -13, -6)), "white2")
    m.paint_top(rect(m, 4.5, 5.5, -13, -6), "dark")
    H.walls(m, 1, 9, lambda xx, z: "orange2" if int(np.floor(xx)) % 3 == 0 or z == 8 else None, only=("orange",), sides=(-1,))
    blk(m, -6, -1, 8, 14, 7, 8, "gunmetal2")
    H.hazard_edge(m, -6, -1, 8, 14, period=1)
    for (lx, ly) in ((-6.5, 15.5), (-6.5, -15.5), (14.5, 15.5), (14.5, -15.5)):
        K.stack(m, lx, ly, "lamp_amber")
    # load under the crane claw: orange container with white frame
    blk(m, 10, 15, 3, 10, 7, 9, "orange")
    m.paint_top(H.ring(rect(m, 10, 15, 3, 10)), "white2")
    m.paint_top(rect(m, 12, 13, 3, 10), "dark")
    # deck pipe run along the port edge
    blk(m, -7, 15, 14, 15, 7, 8, "pipe")
    m.paint_top(rect(m, -7, 15, 14, 15) & H.grid_mod(m, "x", 4), "gunmetal")
    # --- crane / manipulator boom -------------------------------------
    cb = (-2.5, -10.5)
    m.cylinder((cb[0], cb[1], 7), 3.0, 3.0, "z", "gunmetal")
    m.cylinder((cb[0], cb[1], 10), 2.4, 1.0, "z", "orange")
    K.v(m, cb[0], cb[1], 10, "dark")
    T.strut(m, (cb[0], cb[1], 11), (8, -1, 19), 1.2, "orange")
    T.strut(m, (cb[0] + 1, cb[1] + 1, 10), (5, -3, 16), 0.6, "steel")        # hydraulic ram
    T.strut(m, (8, -1, 19), (13, 7, 15), 0.9, "white2")
    blk(m, 7, 9, -2, 0, 17, 20, "gunmetal")                                    # elbow
    K.v(m, 7.5, -0.5, 20, "lamp_amber")
    for z in range(13, 15):
        K.v(m, 13, 7, z, "steel")
    blk(m, 12, 14, 6, 8, 11, 13, "gunmetal")                                    # claw
    for (cx, cy) in ((11.5, 6.5), (14.5, 7.5), (12.5, 8.5), (13.5, 5.5)):
        K.v(m, cx, cy, 10, "gunmetal2")
        K.v(m, cx, cy, 9, "steel")
    K.v(m, 13, 7, 13, "hazard")
    T.mini_drone(m, -2, 3.5, 7, accent="teal")
    # --- bridge and twin drills ----------------------------------------
    H.armour(m, 15, 27, -7, 7, 8, 13, under=None)
    x, y = m.xy()
    K.cut_above(m, (x > 24) & (np.abs(y) > 5), 11)
    windscreen(m, 22, 27, -5, 5, 13, step_x=25, seed=9)
    m.paint_top(rect(m, 15, 22, -1, 1), "white2")
    for s in (1, -1):
        H.windows(m, 15, 22, 6.5 * s, seed=10 + s)
    H.mast(m, 17.5, 4.0, 13, 5, bars=((2, 2), (4, 1)), mat="white2")
    K.dish(m, 18.5, -3.5, 13, r=1.6)
    H.armour(m, 24, 29, -11, 11, 0, 8, mat="gunmetal", trim="steel2", under=None)
    H.panel(m, 25, 28, -10, 10, "orange", seam=[26.5])
    K.chevrons(m, 25, -10, 28, 10, period=1, a="orange", b="orange2")
    for s in (1, -1):
        t = H.drill_head(m, 28, 6.5 * s, 4, 3.6, length=4, crown=2)
        m.anchor("muzzle", t, 6.5 * s)
    # --- stacked modules aft --------------------------------------------
    for s in (1, -1):
        H.armour(m, -28, -10, *sym(s, 9, 13), 1, 9)                            # sponsons
        H.panel(m, -25, -14, *sym(s, 10, 12), "orange", seam=[-19.5])
        H.armour(m, -27, -18, *sym(s, 1, 9), 9, 13, under=None)
        H.armour(m, -17, -9, *sym(s, 1, 9), 9, 12, under=None)
        H.panel(m, -16, -10, *sym(s, 3, 7), "orange")
        H.windows(m, -27, -18, 8.0 * s, seed=12 + s, step=2)
    H.armour(m, -26, -14, -5, 5, 13, 16, mat="orange", trim="orange2", under=None)
    m.paint_top(rect(m, -23, -17, -2, 2), "gunmetal")
    K.vent(m, -22, -1.5, -18, 1.5, axis="x")
    H.walls(m, -26, -14, lambda xx, z: "window_dim" if z == 14 and int(np.floor(xx)) % 2 == 0 else None, only=("orange",))
    K.dish(m, -11.5, 4.5, 12, r=1.6)
    H.mast(m, -24.5, 6.5, 13, 5, lamp="lamp_amber", bars=((2, 1), (4, 1)), mat="white2")
    H.mast(m, -20.5, -6.5, 13, 3, lamp="lamp_red", bars=((1, 1),), mat="steel")
    T.dock_collar(m, -13, -4.5, 12, r=3.6, height=1)
    # side docking port on the starboard sponson
    T.side_dock(m, -19, -1, 13, 5, r=3.4, depth=3)
    # --- engines ----------------------------------------------------------
    H.armour(m, -33, -28, -14, 14, 0, 12, mat="gunmetal", trim="steel2", under=None)
    for s in (1, -1):
        H.panel(m, -32, -29, *sym(s, 6, 13), "orange")
        for yb in (4, 10.5):
            H.bell(m, -35, yb * s, 5, 3.0, length=3)
            m.anchor("engine", -35, yb * s)
    H.hull_walls(m, -29, 24, 9, seams=5, lit=6, seed=11)
    H.hull_walls(m, -28, -9, 13, seams=3, band=False, lit=11, seed=13)
    m.anchor("tractor", 4, 0)
    nav_lamps(m, -26.5, 12.5, -31.5, 0)
    cargo_points(m, [(4, 21), (4, -21), (-20, 19.5), (-20, -19.5), (19, 16.5), (19, -16.5)])
    return m


# ----------------------------------------------------------- packhorse


def packhorse():
    m = V.Model(80, 40, 22)
    # Heights: keel 3, spine 10, rack floor 2, pods 2..9 (+clamps), clamp
    # bars 11, cab 12 (+roof 15), engine block 14.
    blk(m, -34, 24, -4, 4, 0, 3, "gunmetal")
    # --- spine: steel truss with ribs and a lit catwalk --------------------
    blk(m, -32, 24, -3, 3, 2, 10, "steel")
    x, y = m.xy()
    spine = rect(m, -32, 24, -3, 3)
    m.paint_top(spine & H.grid_mod(m, "x", 2), "steel2")
    m.paint_top(rect(m, -32, 24, -1, 1), "white2")
    for lx in np.arange(-29.5, 23, 6):
        K.paint(m, lx, 0, "lamp_amber")
    for rx in np.arange(-31.5, 24, 4):
        blk(m, rx - 0.5, rx + 0.5, -3, 3, 2, 10, "gunmetal")
    H.walls(m, -32, 24, lambda xx, z: "dark" if z in (4, 7) and int(np.floor(xx)) % 2 else None, only=("steel",))
    # --- cargo racks: 4 pods a side in gunmetal frames --------------------
    pods = (-25, -12, 1, 14)
    for s in (1, -1):
        blk(m, -32, 21, *sym(s, 3, 16), 1, 2, "gunmetal2")
        blk(m, -32, 21, *sym(s, 15, 16), 1, 5, "gunmetal")                   # outer rail
        m.paint_top(rect(m, -32, 21, *sym(s, 15, 16)) & H.grid_mod(m, "x", 3), "hazard")
        for i, px in enumerate(pods):
            H.cargo_pod(m, px, 10 * s, 2, flip=(s > 0), seed=i)
        for fx in (-31.5, -18.5, -5.5, 7.5, 20.5):
            blk(m, fx - 0.5, fx + 0.5, *sym(s, 3, 16), 1, 10, "gunmetal")
            blk(m, fx - 1, fx + 1, *sym(s, 3, 16), 10, 11, "white")             # clamp bars
            m.paint_top(rect(m, fx - 1, fx + 1, *sym(s, 3, 16)) & H.grid_mod(m, "y", 3), "white2")
            K.v(m, fx, 15.5 * s, 11, "tractor")
    # --- cab --------------------------------------------------------------
    H.armour(m, 21, 35, -10, 10, 1, 12)
    x, y = m.xy()
    K.cut_above(m, (x > 32) & (np.abs(y) > 7), 9)
    K.cut_above(m, (x > 34) & (np.abs(y) > 5), 7)
    H.armour(m, 22, 31, -7, 7, 12, 15, under=None)
    windscreen(m, 28, 31, -6, 6, 15, seed=14)
    m.paint_top(rect(m, 31, 34, -7, 7), "glass")
    m.paint_top(rect(m, 31, 34, -7, 7) & H.grid_mod(m, "y", 4), "white2")
    for s in (1, -1):
        H.windows(m, 22, 30, 8.5 * s, seed=15 + s)
        H.panel(m, 23, 28, *sym(s, 2, 6), "orange")
    m.paint_top(rect(m, 22, 28, -1, 1), "white2")
    H.mast(m, 24.5, 3.5, 15, 5, bars=((2, 2),), mat="white2")
    K.dish(m, 25.5, -3.5, 15, r=1.6)
    blk(m, 35, 38, -7, 7, 0, 5, "gunmetal")
    H.panel(m, 35, 37, -6, 6, "orange")
    K.chevrons(m, 35, -6, 37, 6, period=1, a="orange", b="orange2")
    for py in (-5.5, 5.5):
        K.v(m, 37.5, py, 4, "lamp_amber")
    t = laser_barrel(m, 36, 40, 0, 2.5, r=1.2)
    m.anchor("muzzle", t, 0)
    # --- engine block: quad bells, upper pair ----------------------------
    H.armour(m, -38, -31, -15, 15, 0, 14)
    for s in (1, -1):
        H.panel(m, -37, -32, *sym(s, 9, 14), "orange")
        H.hazard_edge(m, -38, -36, *sym(s, 2, 8))
        for yb in (4.5, 11):
            H.bell(m, -40, yb * s, 5, 3.2, length=3)
            m.anchor("engine", -40, yb * s)
    m.paint_top(rect(m, -36, -33, -3, 3), "gunmetal2")
    K.vent(m, -36, -2.5, -33, 2.5, axis="y")
    H.hull_walls(m, 21, 36, 12, seams=4, lit=8, seed=16)
    H.hull_walls(m, -38, -31, 14, seams=3, lit=10, seed=17)
    m.anchor("tractor", -6, 0)
    nav_lamps(m, -34.5, 13.5, -37.5, 0)
    cargo_points(m, [(-5, 21.5), (-5, -21.5), (9, 21.5), (9, -21.5), (-19, 21.5), (-19, -21.5)])
    return m


# ------------------------------------------------------------- kestrel


def kestrel():
    m = V.Model(62, 34, 18)
    # Heights: keel 3, hull 9, canopy 11, wings 2..4, prongs 1..7 with
    # coils r 2.8 around z 4, engine block 10.
    m.polygon([(-22, -6), (8, -6), (14, -3), (14, 3), (8, 6), (-22, 6)], 0, 3.9, "gunmetal")
    m.polygon([(-21, -5), (6, -5), (12, -2), (12, 2), (6, 5), (-21, 5)], 1, 8.9, "white")
    x, y = m.xy()
    for s in (1, -1):
        # swept wings, orange tips, gunmetal leading edge
        T.wing(m, [(3, 5), (-12, 15), (-17, 15), (-18, 5)], 1.5, 3.9, s)
        x, y = m.xy()
        ay = y * s
        w = (ay > 5) & (m.heights() == 4)
        lead = w & (x > 3 - (ay - 5) * 1.5 - 2.0)
        m.paint_top(lead, "gunmetal")
        m.paint_top(w & ~lead & (ay > 11), "orange")
        m.paint_top(w & ~lead & (ay > 11) & H.grid_mod(m, "x", 2), "orange2")
        m.paint_top(w & ~lead & (np.abs(ay - 8.5) < 0.5), "white2")
        m.paint_top(w & (x < -16.5), "white2")
        # canards
        T.wing(m, [(11, 3), (6, 8), (3, 8), (4, 3)], 3.5, 5.9, s)
        m.paint_top(rect(m, 3, 7, *sym(s, 6, 8)), "orange")
        # prong beam: gunmetal box, white armour top, then the coil stack
        H.armour(m, 6, 24, *sym(s, 3, 8), 1, 7, under=None)
        H.panel(m, 7, 13, *sym(s, 4, 7), "orange")
        T.coil(m, 13, 25, 5.5 * s, 4, 2.9, pitch=2)
        m.cylinder((25, 5.5 * s, 4), 2.0, 3.0, "x", "steel", r2=1.2)
        m.cylinder((26, 5.5 * s, 4), 2.4, 1.0, "x", "gunmetal")
        K.v(m, 28.5, 5.5 * s, 4, "tractor")
        K.v(m, 28.5, 5.5 * s, 3, "tractor_dim")
        K.v(m, 29.5, 5.5 * s, 4, "lamp_white")
        # emitter claws above / outboard of the tip
        blk(m, 24, 28, *sym(s, 7, 8), 3, 6, "gunmetal2")
        blk(m, 26, 29, *sym(s, 7, 8), 4, 5, "white2")
        m.anchor("muzzle", 30, 5.5 * s)
    # focusing node between the prongs
    blk(m, 12, 17, -2, 2, 2, 5, "gunmetal")
    m.cylinder((17, 0, 3.5), 1.4, 3, "x", "teal2", r2=0.8)
    K.v(m, 19.5, 0, 3, "tractor")
    K.paint(m, 16.5, 0.5, "tractor_dim")
    K.paint(m, 16.5, -0.5, "tractor_dim")
    # --- cockpit and capacitor deck ------------------------------------
    H.armour(m, -1, 11, -3, 3, 9, 11, under=None)
    windscreen(m, 5, 11, -3, 3, 11, step_x=9, seed=18)
    blk(m, -16, -2, -4, 4, 9, 10, "gunmetal")
    x, y = m.xy()
    cap = rect(m, -15, -3, -3, 3)
    m.paint_top(cap & H.grid_mod(m, "x", 2), "teal2")
    m.paint_top(cap & H.grid_mod(m, "x", 2) & (np.abs(y) < 1), "tractor_dim")
    m.paint_top(cap & ~H.grid_mod(m, "x", 2), "dark")
    for s in (1, -1):
        H.windows(m, -14, 4, 4.5 * s, seed=19 + s, step=3)
    # cyan conduit lines from the capacitor deck to the prongs
    for s in (1, -1):
        K.line(m, [(-2, 3.5 * s), (6, 3.5 * s)], 9, "tractor_dim")
    # --- engines --------------------------------------------------------
    H.armour(m, -24, -19, -9, 9, 0, 10)
    for s in (1, -1):
        H.panel(m, -23, -20, *sym(s, 4, 8), "orange")
        H.bell(m, -29, 4.5 * s, 4.5, 3.4, length=5)
        m.anchor("engine", -29, 4.5 * s)
    H.bell(m, -27, 0, 9, 2.2, length=3)
    m.anchor("engine", -27, 0)
    H.hull_walls(m, -21, 13, 9, seams=5, lit=6, seed=21)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -14.5, 14.5, -21.5, 0)
    cargo_points(m, [(-6, 20), (-6, -20), (12, 15), (12, -15), (-25, 14), (-25, -14)])
    return m


# --------------------------------------------------------------- forge


def forge():
    m = V.Model(84, 44, 24)
    # Heights: keel 3, hull 12, fin banks 1..10, heat core 17, bridge 16,
    # stacks to 21, engine block 14.
    m.polygon([(-36, -11), (30, -11), (36, -8), (36, 8), (30, 11), (-36, 11)], 0, 3.9, "gunmetal")
    m.polygon([(-35, -10), (28, -10), (34, -7), (34, 7), (28, 10), (-35, 10)], 1, 11.9, "white")
    x, y = m.xy()
    hull = m.heights() == 12
    K.seam_x(m, [-28.5, -19.5, 7.5, 15.5], hull & (np.abs(y) > 5))
    # --- radiator fin arrays, both flanks ----------------------------------
    for s in (1, -1):
        blk(m, -29, 19, *sym(s, 9, 12), 1, 8, "gunmetal")
        for k, (fx0, fx1) in enumerate(((-28, -6), (-4, 18))):
            T.fin_bank(m, fx0, fx1, *sym(s, 12, 21), 1, 11, pitch=2, seed=k * 2 + (s > 0))
        H.hazard_edge(m, -6, -4, *sym(s, 12, 21))
        # heat pipes from the core to the fin roots
        for px in (-16, 6):
            K.line(m, [(-6, 4 * s), (px, 9.5 * s)], 12, "copper")
        H.windows(m, -26, 12, 9.5 * s, seed=22 + s, step=3)
    # --- heat core ----------------------------------------------------------
    blk(m, -16, 4, -8, 8, 11, 13, "gunmetal")
    H.armour(m, -15, 3, -8, 8, 12, 14, mat="gunmetal", trim="steel2", under=None)
    T.heat_core(m, -6, 0, 6.5, 13, 18)
    for (sx_, sy_) in ((-13, 6), (-13, -6), (1, 6), (1, -6)):
        K.v(m, sx_, sy_, 14, "orange")
        K.v(m, sx_, sy_, 15, "hazard_k")
    # aft hull: orange armour plates, vents, a gunmetal pump block
    for s in (1, -1):
        H.armour(m, -34, -26, *sym(s, 3, 9), 12, 13, mat="orange", trim="orange2", under=None)
        m.paint_top(rect(m, -33, -27, *sym(s, 5, 7)), "dark")
        m.paint_top(rect(m, -33, -27, *sym(s, 5, 7)) & H.grid_mod(m, "x", 2), "gunmetal2")
        H.armour(m, 4, 13, *sym(s, 2, 9), 12, 14, mat="gunmetal", trim="steel2", under=None)
        vy0, vy1 = sym(s, 4, 8)
        K.vent(m, 6, vy0, 11, vy1, axis="x")
        K.line(m, [(4, 1.5 * s), (13, 1.5 * s)], 12, "copper")
    blk(m, -26, -18, -2, 2, 12, 13, "steel")
    K.greebles(m, rect(m, -34, -16, -2, 2) | rect(m, -16, 4, -10, -8) | rect(m, -16, 4, 8, 10),
               ["white2", "steel", "gunmetal", "orange2"], 0.35, seed=8)
    # exhaust stacks aft of the core, glowing mouths
    for sy_ in (-3.5, 3.5):
        m.cylinder((-22, sy_, 12), 1.6, 7, "z", "steel")
        m.cylinder((-22, sy_, 15), 2.0, 1.0, "z", "orange")
        K.v(m, -22, sy_, 18, "ember")
        K.v(m, -22, sy_, 19, "gunmetal2")
    # --- bridge ------------------------------------------------------------
    H.armour(m, 14, 28, -7, 7, 11, 16, under=None)
    x, y = m.xy()
    K.cut_above(m, (x > 25) & (np.abs(y) > 5), 14)
    windscreen(m, 23, 28, -5, 5, 16, step_x=26, seed=23)
    m.paint_top(rect(m, 14, 23, -1, 1), "white2")
    for s in (1, -1):
        H.windows(m, 15, 23, 6.5 * s, seed=24 + s)
        H.panel(m, 16, 22, *sym(s, 2, 5), "orange")
    H.mast(m, 17.5, -3.5, 16, 5, bars=((2, 2),), mat="white2")
    K.dish(m, 19.5, 3.5, 16, r=1.6)
    # --- twin thermal lances --------------------------------------------
    H.armour(m, 30, 36, -10, 10, 0, 9, mat="gunmetal", trim="steel2", under=None)
    H.panel(m, 31, 35, -9, 9, "orange")
    K.chevrons(m, 31, -9, 35, 9, period=1, a="orange", b="orange2")
    for s in (1, -1):
        yc = 5.5 * s
        m.cylinder((35, yc, 5), 2.8, 3.0, "x", "gunmetal")
        m.cylinder((38, yc, 5), 2.0, 3.5, "x", "steel", r2=1.4)
        for cx in (35.5, 37):
            m.cylinder((cx, yc, 5), 3.1, 0.8, "x", "copper")
        m.cylinder((41, yc, 5), 1.6, 1.0, "x", "gunmetal2")
        K.v(m, 41.5, yc, 5, "furnace")
        K.v(m, 41.5, yc, 4, "ember")
        K.v(m, 40.5, yc, 5, "ember")
        m.anchor("muzzle", 42, yc)
    # --- engines --------------------------------------------------------
    H.armour(m, -40, -34, -14, 14, 0, 14)
    for s in (1, -1):
        H.panel(m, -39, -35, *sym(s, 8, 13), "orange")
        H.hazard_edge(m, -40, -38, *sym(s, 1, 7))
        for yb in (4.5, 11):
            H.bell(m, -42, yb * s, 5.5, 3.3, length=3)
            m.anchor("engine", -42, yb * s)
    H.hull_walls(m, -35, 30, 12, seams=6, lit=None, seed=25)
    H.hull_walls(m, 14, 28, 16, seams=3, band=False, lit=14, seed=26)
    H.hull_walls(m, -40, -34, 14, seams=3)
    m.anchor("tractor", 8, 0)
    nav_lamps(m, -27.5, 20.5, -37.5, 0)
    cargo_points(m, [(25, 15.5), (25, -15.5), (-28, 5), (-28, -5), (-37, 20), (-37, -20)])
    return m


# -------------------------------------------------------------- tender


def tender():
    m = V.Model(84, 44, 26)
    # Heights: keel 3, hull 11, hangars 10 (+doors 11), tower 15 / 19 / 22,
    # antennas to 25, engine block 13.
    m.polygon([(-36, -10), (32, -10), (38, -6), (38, 6), (32, 10), (-36, 10)], 0, 3.9, "gunmetal")
    m.polygon([(-35, -9), (30, -9), (36, -5), (36, 5), (30, 9), (-35, 9)], 1, 10.9, "white")
    x, y = m.xy()
    hull = m.heights() == 11
    K.seam_x(m, [-28.5, 18.5, 26.5], hull & (np.abs(y) > 4))
    # --- side drone hangars ---------------------------------------------
    for s in (1, -1):
        blk(m, -23, 16, *sym(s, 8, 10), 1, 8, "gunmetal")
        T.hangar(m, -22, 14, *sym(s, 9, 20), 1, 10, s, bays=3)
        T.lit_band(m, -22, 14, 6, s_list=(s,), seed=27 + s, step=2)
        T.lit_band(m, -22, 14, 3, s_list=(s,), only=("white", "gunmetal"), seed=29 + s, step=6)
    # --- command tower --------------------------------------------------
    H.armour(m, -12, 8, -7, 7, 10, 15, mat="gunmetal", trim="steel2", under=None)
    for s in (1, -1):
        H.panel(m, -11, 7, *sym(s, 5, 7), "orange", seam=[-2.5])
    H.armour(m, -9, 6, -5, 5, 15, 19, under=None)
    H.armour(m, -7, 8, -6, 6, 19, 22, under=None)
    windscreen(m, 3, 8, -5, 5, 22, step_x=6, seed=30)
    x, y = m.xy()
    m.paint_top(rect(m, -7, 3, -6, 6) & ~rect(m, -6, 2, -5, 5), "glass")      # wraparound roof glass
    m.paint_top(rect(m, -6, 2, -1, 1), "white2")
    T.lit_band(m, -12, 8, 13, seed=31, step=2, only=("gunmetal", "orange"))
    T.lit_band(m, -9, 6, 17, seed=32, step=2)
    T.lit_band(m, -7, 8, 20, seed=33, step=1, period_dark=0.05)
    H.wall_x(m, -7, 7, lambda yy, z: "window_dim" if z in (13, 17, 20) and int(np.floor(yy)) % 2 == 0 else None,
             only=("white", "gunmetal"), front=False)
    # antenna arrays on the tower roof
    T.antenna(m, -5.5, 4.5, 22, 3, lamp="lamp_red", bars=((1, 1),))
    T.antenna(m, -5.5, -4.5, 22, 3, lamp="lamp_red", bars=((1, 1),))
    T.antenna(m, -2.5, 0.5, 22, 3, lamp="lamp_amber", bars=((1, 2),), mat="white2")
    # aft antenna farm and big dish
    blk(m, -33, -24, -6, 6, 11, 12, "gunmetal")
    for ax in (-31.5, -28.5, -25.5):
        for ay in (-4.5, 4.5):
            T.antenna(m, ax, ay, 12, 7 if ax == -28.5 else 5, lamp="lamp_red" if ax == -28.5 else "lamp_amber",
                      bars=((2, 2), (4, 1)), mat="white2")
    T.dish_big(m, -18, 0, 11, r=3.6)
    K.vent(m, -22, -7, -15, -4, axis="x")
    K.vent(m, -22, 4, -15, 7, axis="x")
    # --- bow --------------------------------------------------------------
    H.armour(m, 14, 30, -7, 7, 10, 13, under=None)
    for s in (1, -1):
        H.panel(m, 17, 28, *sym(s, 2, 5), "orange", seam=[22.5])
    m.paint_top(rect(m, 15, 30, -1, 1), "white2")
    T.dock_collar(m, 25, 0, 13, r=2.6, height=1)
    for s in (1, -1):
        H.windows(m, 12, 30, 8.5 * s, seed=34 + s, step=2)
    H.armour(m, 32, 38, -6, 6, 0, 7, mat="gunmetal", trim="steel2", under=None)
    K.chevrons(m, 33, -5, 37, 5, period=1, a="orange", b="orange2")
    for py in (-4.5, 4.5):
        K.stack(m, 36.5, py, "lamp_amber")
    t = laser_barrel(m, 36, 41, 0, 3, r=1.2)
    m.anchor("muzzle", t, 0)
    # --- engines --------------------------------------------------------
    H.armour(m, -40, -34, -13, 13, 0, 13)
    for s in (1, -1):
        H.panel(m, -39, -35, *sym(s, 7, 12), "orange")
        for yb in (4, 10):
            H.bell(m, -42, yb * s, 5, 2.9, length=3)
            m.anchor("engine", -42, yb * s)
    H.hull_walls(m, -35, 32, 11, seams=6, lit=7, seed=35)
    H.hull_walls(m, -40, -34, 13, seams=3)
    m.anchor("tractor", 20, 0)
    nav_lamps(m, -21.5, 19.5, -37.5, 0)
    cargo_points(m, [(24, 15), (24, -15), (-30, 16), (-30, -16), (-4, 26), (-4, -26)])
    return m


# ------------------------------------------------------------ lodestar


def lodestar():
    m = V.Model(80, 42, 22)
    # Heights: keel 3, hull 11, sponsons 8, collector ring 2..8, hopper
    # rim 13, bridge 15, engine block 13.
    m.polygon([(-36, -10), (8, -10), (13, -7), (13, 7), (8, 10), (-36, 10)], 0, 3.9, "gunmetal")
    m.polygon([(-35, -9), (6, -9), (11, -6), (11, 6), (6, 9), (-35, 9)], 1, 10.9, "white")
    x, y = m.xy()
    # --- gravity collector ring at the bow --------------------------------
    rc = (26, 0)
    T.flat_ring(m, rc[0], rc[1], 14.5, 10, 2, 7, nseg=12)
    for s in (1, -1):
        T.strut(m, (6, 7 * s, 6), (16, 12 * s, 5), 1.5, "white")               # yoke arms
        T.strut(m, (6, 7 * s, 3), (16, 12 * s, 3), 1.1, "gunmetal")
        T.strut(m, (rc[0], 0.0, 4.5), (rc[0], 10.5 * s, 4.5), 0.6, "steel")     # spokes
        # mining lasers on the ring shoulders
        ly = 12.5 * s
        H.armour(m, 29, 34, ly - 2, ly + 2, 7, 10, mat="gunmetal", trim="steel2", under=None)
        m.paint_top(rect(m, 29, 31, ly - 2, ly + 2), "orange")
        t = laser_barrel(m, 32, 39, ly, 8.5, r=1.0)
        m.anchor("muzzle", t + 0.5, ly)
    # emitter boom and hub
    m.cylinder((11, 0, 5), 2.4, 8, "x", "gunmetal", r2=1.6)
    for bx in (13, 16):
        m.cylinder((bx, 0, 5), 2.6, 1.0, "x", "tractor_dim")
    m.cylinder((rc[0], 0, 2), 2.4, 5.0, "z", "gunmetal")
    m.cylinder((rc[0], 0, 7), 1.6, 1.0, "z", "tractor_dim")
    K.stack(m, rc[0], 0, "tractor")
    K.v(m, rc[0] - 0.5, 0, 7, "tractor")
    m.cylinder((19, 0, 4.5), 1.0, 5, "x", "steel")
    # --- bridge ------------------------------------------------------------
    H.armour(m, -2, 12, -7, 7, 10, 15, under=None)
    x, y = m.xy()
    K.cut_above(m, (x > 9) & (np.abs(y) > 5), 13)
    windscreen(m, 7, 12, -5, 5, 15, step_x=10, seed=36)
    m.paint_top(rect(m, -2, 7, -1, 1), "white2")
    for s in (1, -1):
        H.windows(m, -1, 7, 6.5 * s, seed=37 + s)
    H.mast(m, 0.5, 4.0, 15, 5, bars=((2, 2),), mat="white2")
    K.dish(m, 2.5, -3.5, 15, r=1.6)
    # --- collection hopper: open bin with ore and cyan intake chutes ------
    H.armour(m, -24, -4, -8, 8, 10, 13, mat="gunmetal", trim="steel2", under=None)
    x, y = m.xy()
    bin_ = rect(m, -22, -6, -6, 6)
    K.cut_above(m, bin_, 11)
    rng = np.random.default_rng(5)
    m.paint_top(bin_, "dark")
    for (i, j) in zip(*np.nonzero(bin_)):
        if rng.random() < 0.55:
            h = m.heights()[i, j]
            m.g[i, j, h] = V.M["ore_grey" if rng.random() < 0.6 else ("rock4" if rng.random() < 0.5 else "rock2")]
            if rng.random() < 0.08:
                m.g[i, j, h] = V.M["brass"]
    m.paint_top(bin_ & H.grid_mod(m, "x", 6, 2) & (np.abs(y) < 5), "gunmetal2")
    for s in (1, -1):
        m.paint_top(rect(m, -22, -6, *sym(s, 6, 7)) & H.grid_mod(m, "x", 2), "tractor_dim")
        H.panel(m, -23, -18, *sym(s, 6, 8), "orange")
    # conveyor from hopper to bow
    blk(m, -4, 0, -2, 2, 10, 12, "steel")
    m.paint_top(rect(m, -4, 0, -2, 2) & H.grid_mod(m, "x", 2), "dark")
    # --- sponsons and engines ------------------------------------------
    for s in (1, -1):
        H.armour(m, -33, -10, *sym(s, 9, 13), 1, 8)
        H.panel(m, -30, -14, *sym(s, 10, 12), "orange", seam=[-22.5])
        H.hazard_edge(m, -33, -30, *sym(s, 9, 13))
    H.armour(m, -34, -25, -6, 6, 11, 13, mat="gunmetal", trim="steel2", under=None)
    K.vent(m, -33, -4.5, -26, -1.5, axis="x")
    m.paint_top(rect(m, -33, -26, 1, 5), "orange")
    m.paint_top(rect(m, -33, -26, 1, 5) & H.grid_mod(m, "x", 3), "orange2")
    K.dish(m, -29.5, 3, 13, r=1.6)
    for s in (1, -1):
        m.paint_top(rect(m, -35, -24, *sym(s, 6.5, 8.5)) & H.grid_mod(m, "x", 2), "white2")
    H.armour(m, -38, -33, -13, 13, 0, 13)
    for s in (1, -1):
        H.panel(m, -37, -34, *sym(s, 6, 12), "orange")
        for yb in (4, 10):
            H.bell(m, -40, yb * s, 5, 2.9, length=3)
            m.anchor("engine", -40, yb * s)
    H.hull_walls(m, -35, 12, 11, seams=5, lit=8, seed=39)
    H.hull_walls(m, -33, -10, 8, seams=4, band=False, lit=5, seed=40)
    m.anchor("tractor", rc[0], rc[1])
    nav_lamps(m, -31.5, 12.5, -36.5, 0)
    cargo_points(m, [(-10, 18), (-10, -18), (-24, 18), (-24, -18), (3, 16), (3, -16)])
    return m


# -------------------------------------------------------------- seeker


def seeker():
    m = V.Model(76, 38, 20)
    # Heights: keel 3, hull 9, canopy 11, wings 2..4, wing sensor pods z 4,
    # sensor boom z 5, dorsal scanner dish to ~15, engines 10.
    m.polygon([(-30, -7), (10, -7), (18, -3), (18, 3), (10, 7), (-30, 7)], 0, 3.9, "gunmetal")
    m.polygon([(-29, -6), (8, -6), (16, -2), (16, 2), (8, 6), (-29, 6)], 1, 8.9, "white")
    x, y = m.xy()
    m.paint_top((m.heights() == 9) & (x > 8), "white2")
    # --- slim swept wings with scanner panels and sensor pods ------------
    for s in (1, -1):
        T.wing(m, [(-2, 6), (-14, 15), (-20, 15), (-21, 6)], 1.5, 3.9, s)
        x, y = m.xy()
        ay = y * s
        w = (ay > 6) & (m.heights() == 4)
        lead = w & (x > -2 - (ay - 6) * 12 / 9 - 2.0)
        m.paint_top(lead, "gunmetal")
        pan = w & ~lead & (ay > 7) & (ay < 13) & (x < -6) & (x > -20)
        m.paint_top(pan, "solar")
        m.paint_top(pan & (H.grid_mod(m, "x", 3) | H.grid_mod(m, "y", 3)), "solar_line")
        m.paint_top(w & (x < -19.5), "white2")
        yc = 15.5 * s
        m.cylinder((-23, yc, 3.5), 1.8, 12, "x", "white")
        m.cylinder((-20, yc, 3.5), 2.1, 1.0, "x", "gunmetal")
        m.cylinder((-14, yc, 3.5), 2.0, 1.0, "x", "teal2")
        m.cylinder((-19, yc, 3.5), 1.9, 3.0, "x", "orange")
        m.cylinder((-11, yc, 3.5), 1.4, 2.0, "x", "white2", r2=0.8)
        K.v(m, -9.5, yc, 3, "lamp_blue")
        K.paint(m, -16.5, yc, "tractor_dim")
        K.paint(m, -17.5, yc, "tractor")
        # precision lasers under the chin
        t = laser_barrel(m, 12, 21, 3.5 * s, 2, r=0.9, ring_x=15)
        m.anchor("muzzle", t, 3.5 * s)
    # --- long sensor boom with dishes ---------------------------------------
    m.cylinder((16, 0, 5), 1.4, 17, "x", "steel")
    for bx in np.arange(18, 33, 3):
        m.cylinder((bx, 0, 5), 1.7, 1.0, "x", "white2" if bx % 2 else "gunmetal")
    T.dish_big(m, 22.5, 0, 6, r=2.6)
    blk(m, 27, 29, -3, 3, 4, 6, "gunmetal")                                    # side antennae
    for s in (1, -1):
        K.v(m, 28, 3.5 * s, 5, "white2")
        K.v(m, 28, 4.5 * s, 5, "lamp_blue")
    m.cylinder((32, 0, 5), 2.2, 4, "x", "white")
    m.cylinder((32, 0, 5), 2.5, 1.0, "x", "gunmetal")
    m.cylinder((36, 0, 5), 1.6, 1.5, "x", "glass", r2=0.8)
    K.v(m, 37.5, 0, 5, "lamp_blue")
    K.v(m, 36.5, 0, 6, "engine_dim")
    # --- canopy -------------------------------------------------------------
    H.armour(m, 0, 13, -3, 3, 9, 11, under=None)
    windscreen(m, 7, 13, -3, 3, 11, step_x=11, seed=41)
    # --- dorsal scanner array: big dish, emitter ring, sensor masts ------
    H.armour(m, -16, -2, -5, 5, 9, 11, mat="gunmetal", trim="steel2", under=None)
    T.dish_big(m, -9, 0, 11, r=4.4, tilt=0.0)
    x, y = m.xy()
    for s in (1, -1):
        m.paint_top(rect(m, -16, -3, *sym(s, 4, 5)) & H.grid_mod(m, "x", 2), "tractor_dim")
        H.mast(m, -19.5, 3.0 * s, 9, 4 if s > 0 else 3, lamp="lamp_amber", bars=((1, 1),), mat="white2")
        H.windows(m, -26, 0, 5.5 * s, seed=42 + s, step=3)
        H.panel(m, -27, -21, *sym(s, 2, 5), "orange")
        H.panel(m, 1, 7, *sym(s, 3, 5), "orange", trim=None)
    H.armour(m, -28, -20, -4, 4, 9, 10, mat="gunmetal", trim="steel2", under=None)
    K.vent(m, -27, -2.5, -21, 2.5, axis="x")
    K.seam_x(m, [-16.5, 1.5], (m.heights() == 9))
    # --- engines --------------------------------------------------------
    H.armour(m, -34, -29, -8, 8, 0, 10)
    for s in (1, -1):
        H.panel(m, -33, -30, *sym(s, 3, 7), "orange")
        H.bell(m, -38, 4 * s, 4.5, 3.1, length=4)
        m.anchor("engine", -38, 4 * s)
    H.bell(m, -37, 0, 8.5, 2.2, length=3)
    m.anchor("engine", -37, 0)
    H.hull_walls(m, -29, 17, 9, seams=5, lit=6, seed=43)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -21.5, 15.5, -31.5, 0)
    cargo_points(m, [(6, 12.5), (6, -12.5), (-12, 22.5), (-12, -22.5), (-30, 14), (-30, -14)])
    return m


MODELS = {
    "vx_ship_sparrow": sparrow,
    "vx_ship_pilgrim": pilgrim,
    "vx_ship_nomad": nomad,
    "vx_ship_packhorse": packhorse,
    "vx_ship_kestrel": kestrel,
    "vx_ship_forge": forge,
    "vx_ship_tender": tender,
    "vx_ship_lodestar": lodestar,
    "vx_ship_seeker": seeker,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-20s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
