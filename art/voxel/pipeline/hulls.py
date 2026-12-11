"""Beltbreaker player hulls, round 1 (concept sheets v01 / v02): the new
Prospector, Mule and Cutter, the mining drone and the gravity-clamped cargo
pod. Run from the repo root:

    python3 art/voxel/pipeline/hulls.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Colour language: white / light-grey armour, gunmetal structure, orange
safety panels, black detail, blue thruster bells, cyan utility glow (the
`tractor` materials) and amber lit windows.

Manifest anchors (game px, sprite-local):
  muzzle   mining hardpoint tip(s)
  engine   one per thruster bell, on the rear face (the game reads "engine")
  tractor  under the belly
  lights   nav lamps: port red, starboard green, white tail
  cargo    6 gravity-pod mounting centres on the flanks / spine, in fill order
  clamp    (cargo pod) the gravity-clamp emitter
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402


def sym(s, a, b):
    """Span a..b on the +y side mirrored to side s (+1 port, -1 starboard)."""
    return (a, b) if s > 0 else (-b, -a)


def nav_lamps(m, xp, yp, xt, yt, zt=None):
    """Red port / green starboard lamps at (xp, +-yp) and a white tail lamp."""
    for s, core, dim in ((1, "lamp_red", "lamp_red_dim"), (-1, "lamp_green", "lamp_green_dim")):
        K.stack(m, xp, yp * s, "steel")
        K.glow(m, xp, yp * s, core, dim)
        m.anchor("lights", xp, yp * s)
    if zt is None:
        K.stack(m, xt, yt, "lamp_white")
    else:
        K.v(m, xt, yt, zt, "lamp_white")
    m.anchor("lights", xt, yt)


def cargo_points(m, pts):
    for (px, py) in pts:
        m.anchor("cargo", px, py)


# ------------------------------------------------------------ prospector


def prospector():
    m = V.Model(52, 34, 20)
    # Heights: skirt 3, sponsons 8 (+1 panels), hull 10, spine 12, bridge 13,
    # thruster housing 12, mast lamp 19. Drill head centred at z 5.
    # --- hull ------------------------------------------------------------
    m.polygon([(-20, -8), (12, -8), (17, -5), (17, 5), (12, 8), (-20, 8)], 0, 3.9, "gunmetal")
    m.polygon([(-19, -7), (8, -7), (14, -4), (14, 4), (8, 7), (-19, 7)], 1, 9.9, "white")
    x, y = m.xy()
    ay = np.abs(y)
    hull = m.heights() == 10
    K.seam_x(m, [-13.5, -6.5, 0.5], hull & (ay > 4))
    m.paint_top(hull & (x > 8), "white2")
    for s in (1, -1):
        # skirt and sponson armour block with an orange panel
        blk(m, -18, 8, *sym(s, 7, 13), 0, 3, "gunmetal")
        m.paint_top(rect(m, -18, 8, *sym(s, 12, 13)) & H.grid_mod(m, "x", 3), "steel2")
        H.armour(m, -17, 5, *sym(s, 7, 12), 1, 8)
        x, y = m.xy()
        side = (y * s > 6.5)
        K.cut_above(m, side & (x + np.abs(y) > 13.5), 6)       # chamfered front
        K.cut_above(m, side & (x + np.abs(y) > 15.5), 4)
        m.paint_top(side & (x + np.abs(y) > 13.5) & (m.heights() == 6), "white2")
        H.panel(m, -13, -1, *sym(s, 8, 11), "orange", seam=[-7.5])
        H.hazard_edge(m, -17, -14, *sym(s, 7, 12))
        # amber window row on the hull side above the sponson
        H.windows(m, -12, 4, 6.5 * s, seed=4 + s)
        # front sponson cheek: stepped, gunmetal with a lit slit
        H.armour(m, 5, 9, *sym(s, 7, 11), 1, 6, mat="gunmetal", trim="steel2", under=None)
        K.paint(m, 7.5, 9.5 * s, "window_dim")
    # nose block: gunmetal frame and orange cap over the drill mount
    H.armour(m, 12, 17, -5, 5, 1, 7, mat="gunmetal", trim="steel2", under=None)
    H.panel(m, 12, 16, -3, 3, "orange", trim="orange2")
    K.chevrons(m, 13, -3, 16, 3, period=1, a="orange", b="orange2")
    # --- bridge: white block, blue-lit windscreen, side lights -----------
    H.armour(m, 2, 13, -5, 5, 9, 14, under=None)
    x, y = m.xy()
    scr = rect(m, 8, 13, -4, 4)
    K.cut_above(m, scr, 13)
    K.cut_above(m, rect(m, 11, 13, -4, 4), 12)
    m.paint_top(scr, "glass")
    m.paint_top(scr & ((np.abs(y) < 0.6) | (np.abs(x - 10.5) < 0.5)), "white2")
    for px in (8.5, 9.5, 11.5, 12.5):
        for py in (1.5, 2.5, -1.5, -2.5):
            if (px + py) % 2 == 0:
                K.paint(m, px, py, "engine_dim")
    K.paint(m, 12.5, 0.5, "lamp_blue")
    K.paint(m, 12.5, -0.5, "engine_dim")
    for s in (1, -1):                               # side glass strips
        m.paint_top(rect(m, 3, 8, *sym(s, 4, 5)) & H.grid_mod(m, "x", 2), "glass")
        K.paint(m, 6.5, 4.5 * s, "engine_dim")
    m.paint_top(rect(m, 2, 9, -1, 1), "white2")
    K.rivets(m, 3, -4, 8, 4, "white2", step=2)
    # --- dorsal spine: steel block, vents, orange equipment panel -------
    blk(m, -17, 2, -4, 4, 10, 12, "steel")
    K.vent(m, -16, -3, -8, 3, axis="x")
    H.panel(m, -7, 1, -3, 3, "orange", trim="orange2")
    m.paint_top(rect(m, -5, -1, -1.5, 1.5), "dark")
    K.dish(m, -12, -2.5, 12, r=1.6)
    K.greebles(m, rect(m, -18, 2, -7, -4) | rect(m, -18, 2, 4, 7), ["white2", "steel", "gunmetal", "orange2"], 0.3, seed=7)
    for s in (1, -1):                               # chunky shoulder plates
        H.armour(m, -15, -9, *sym(s, 4, 7), 10, 12, under=None)
        H.armour(m, -6, 1, *sym(s, 4, 7), 10, 11, under=None)
    # survey sensor mast with two crossbars and an amber lamp
    H.mast(m, -3.5, 2.0, 12, 7, bars=((2, 2), (5, 1)), mat="white2")
    H.hull_walls(m, -18, 14, 10, seams=5, lit=7, seed=1)
    H.walls(m, -17, 5, lambda xx, z: "orange" if z == 5 and int(np.floor(xx)) % 4 else None, only=("white", "white2"))
    # --- tri thruster cluster -------------------------------------------
    H.armour(m, -21, -16, -10, 10, 0, 12, mat="gunmetal", trim="steel2", under=None)
    H.panel(m, -20, -17, -9, -5, "orange")
    H.panel(m, -20, -17, 5, 9, "orange")
    for s in (1, -1):
        H.bell(m, -26, 5.5 * s, 5, 3.4, length=5)
        m.anchor("engine", -26, 5.5 * s)
    H.bell(m, -25, 0, 9.5, 3.0, length=4)
    m.anchor("engine", -25, 0)
    # --- kit -------------------------------------------------------------
    tip = H.drill_head(m, 16, 0, 6, 5.6, length=6, crown=3)
    m.anchor("muzzle", tip, 0)
    m.anchor("tractor", 4, 0)
    nav_lamps(m, -15.5, 11.5, -16.5, 0)
    cargo_points(m, [(-6, 17), (-6, -17), (7, 17), (7, -17), (-19, 17), (-19, -17)])
    return m


# ------------------------------------------------------------------- mule


def crate(m, x0, x1, y0, y1, z0, z1, seed=0):
    """Hold crate: orange box, white corner caps, dark strap seams, stencil."""
    blk(m, x0, x1, y0, y1, z0, z1, "orange")
    r = rect(m, x0, x1, y0, y1)
    m.paint_top(H.ring(r), "white2")
    x, y = m.xy()
    m.paint_top(r & (np.abs(x - (x0 + x1) / 2) < 0.5), "dark")           # strap
    H.walls(m, x0, x1, lambda xx, z: "dark" if z == z1 - 3 else ("orange2" if int(np.floor(xx)) % 3 == 0 or z == z0 + 1 else None),
            only=("orange",))
    for cx in (x0 + 1, x1 - 1):
        for cy in (y0 + 1, y1 - 1):
            blk(m, cx - 1, cx + 1, cy - 1, cy + 1, z0, z1 + 1, "white")
            K.paint(m, cx - 0.5 if cx < (x0 + x1) / 2 else cx + 0.5 - 1, cy, "white2")
    rng = np.random.default_rng(seed)
    if rng.random() < 0.6:
        sx = x0 + 2.5 + rng.integers(0, 2)
        for d in range(3):
            K.paint(m, sx + d, (y0 + y1) / 2 + 1.5, "dark")
    K.paint(m, x1 - 3.5, (y0 + y1) / 2 - 1.5, "orange2")


def mule():
    m = V.Model(60, 36, 20)
    # Heights: keel 3, rear block 12, crates 13 (+1 caps), gantry 15, cab 12,
    # cab roof 14, docking port 16, mast lamp 19.
    m.polygon([(-27, -14), (20, -14), (25, -10), (25, 10), (20, 14), (-27, 14)], 0, 3.9, "gunmetal")
    x, y = m.xy()
    m.paint_top((m.heights() == 4) & H.grid_mod(m, "x", 3) & (np.abs(y) > 12), "steel2")
    # --- cab -------------------------------------------------------------
    H.armour(m, 12, 26, -10, 10, 1, 12)
    x, y = m.xy()
    K.cut_above(m, (x > 23) & (np.abs(y) > 7), 9)                  # chamfered nose corners
    K.cut_above(m, (x > 25) & (np.abs(y) > 5), 7)
    H.armour(m, 13, 22, -7, 7, 12, 14, under=None)                 # roof block
    scr = rect(m, 21, 26, -8, 8) & (m.heights() >= 11)
    K.cut_above(m, rect(m, 22, 26, -8, 8), 11)
    m.paint_top(rect(m, 22, 25, -8, 8), "glass")
    x, y = m.xy()
    m.paint_top(rect(m, 22, 25, -8, 8) & ((np.abs(y) < 0.6) | (np.abs(np.abs(y) - 4.5) < 0.5)), "white2")
    for py in (-6.5, -2.5, 2.5, 6.5, -1.5, 1.5):
        K.paint(m, 24.5, py, "engine_dim")
    K.paint(m, 23.5, 6.5, "lamp_blue")
    m.paint_top(rect(m, 25, 26, -8, 8), "orange")
    for s in (1, -1):
        H.windows(m, 13, 21, 9.5 * s, seed=2 + s)
        H.panel(m, 14, 20, *sym(s, 3, 6), "orange")
    m.paint_top(rect(m, 13, 22, -1, 1), "white2")
    # front bumper with amber floodlights and a small cutting laser
    blk(m, 25, 28, -6, 6, 0, 4, "gunmetal")
    for py in (-4.5, 4.5):
        K.v(m, 27.5, py, 3, "lamp_amber")
    m.cylinder((27, 0, 2), 1.4, 3.0, "x", "steel")
    K.v(m, 29.5, 0.5, 2, "laser")
    K.v(m, 29.5, -0.5, 2, "ember")
    m.anchor("muzzle", 30, 0)
    # --- cargo hold: 3 x 2 crates on a gunmetal cradle --------------------
    blk(m, -20, 12, -14, 14, 1, 5, "gunmetal2")
    for i, cx0 in enumerate((-19, -8, 3)):
        for s in (1, -1):
            crate(m, cx0, cx0 + 10, *sym(s, 1.5, 13.5), 4, 13, seed=i * 2 + (s > 0))
    # spine gantry: steel rail with white clamp bars over the crates
    blk(m, -20, 13, -1.5, 1.5, 4, 14, "steel")
    x, y = m.xy()
    m.paint_top(rect(m, -20, 13, -1.5, 1.5) & H.grid_mod(m, "x", 2), "steel2")
    for cx in (-8.5, 2.5):
        blk(m, cx - 1, cx + 1, -14, 14, 12, 15, "white2")
        H.hazard_edge(m, cx - 1, cx + 1, -2, 2)
        for s in (1, -1):
            K.v(m, cx - 0.5, 13.5 * s, 15, "tractor")              # clamp glow
    for cx in (-19.5, 12.5):
        blk(m, cx - 0.5, cx + 0.5, -14, 14, 4, 14, "gunmetal")
    # --- engine block and docking port -----------------------------------
    H.armour(m, -27, -19, -14, 14, 0, 12, mat="white")
    for s in (1, -1):
        H.panel(m, -26, -20, *sym(s, 8, 13), "orange")
        H.hazard_edge(m, -27, -25, *sym(s, 2, 7))
    x, y = m.xy()
    # docking port: raised steel collar, orange hazard ring, dark lock, lamps
    dc = (-23, 0)
    rr = np.hypot(x - dc[0], y - dc[1])
    K.raise_top(m, rr < 4.6, "gunmetal", 2)
    K.raise_top(m, (rr < 4.6) & (rr > 3.2), "steel", 1)
    m.paint_top((rr < 3.2) & (rr > 2.2), "orange")
    m.paint_top((rr <= 3.2) & (rr > 2.2) & (np.mod(np.floor(np.arctan2(y, x - dc[0]) / 0.5), 2) == 0), "hazard_k")
    m.paint_top(rr <= 2.2, "dark")
    m.paint_top(rr <= 1.0, "steel2")
    for a in range(4):
        K.paint(m, dc[0] + 4 * np.cos(a * np.pi / 2 + 0.78), 4 * np.sin(a * np.pi / 2 + 0.78), "lamp_amber")
    for s in (1, -1):
        for yb in (4, 10.5):
            H.bell(m, -30, yb * s, 5, 3.0, length=4)
            m.anchor("engine", -30, yb * s)
    H.hull_walls(m, 12, 26, 12, seams=4, lit=8, seed=3)
    H.hull_walls(m, -27, -19, 12, seams=3, band=True)
    # mast on the cab roof
    H.mast(m, 15.5, -4.5, 14, 5, bars=((2, 1),), mat="white2")
    K.dish(m, 15.5, 4.0, 14, r=1.6)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -21.5, 13.5, -26.5, 0)
    cargo_points(m, [(-2, 19), (-2, -19), (10.5, 19), (10.5, -19), (-14.5, 19), (-14.5, -19)])
    return m


# ----------------------------------------------------------------- cutter


def cutter():
    m = V.Model(72, 36, 22)
    # Heights: keel 4, hull 11, radiators 2..6, bridge 15, processor 14 with
    # stacks to 18, engine block 13, drills centred z 6 / 4.
    m.polygon([(-33, -9), (20, -9), (24, -7), (24, 7), (20, 9), (-33, 9)], 0, 3.9, "gunmetal")
    m.polygon([(-31, -8), (16, -8), (22, -5), (22, 5), (16, 8), (-31, 8)], 1, 10.9, "white")
    x, y = m.xy()
    ay = np.abs(y)
    hull = m.heights() == 11
    K.seam_x(m, [-22.5, -15.5, 6.5, 13.5], hull & (ay > 4))
    for s in (1, -1):
        H.windows(m, -24, 6, 7.5 * s, seed=11 + s, step=3)
        H.panel(m, -30, -24, *sym(s, 4, 8), "orange")
    # --- radiator wings on the flanks ------------------------------------
    for s in (1, -1):
        blk(m, -21, 4, *sym(s, 8, 10), 2, 7, "gunmetal")             # root beam
        for rx0, rx1 in ((-21, -9), (-8, 4)):
            H.radiator(m, rx0, rx1, *sym(s, 10, 17), 2, 6, axis="x")
            blk(m, rx0, rx1, *sym(s, 17, 18), 2, 7, "orange2")      # outer lip
        H.hazard_edge(m, -9, -8, *sym(s, 8, 18))
    # --- ore processor (mid hull): grated top with molten glow, stacks ----
    H.armour(m, -17, 5, -6, 6, 11, 14, mat="gunmetal", trim="steel2", under=None)
    x, y = m.xy()
    grate = rect(m, -14, -2, -3, 3)
    K.cut_above(m, grate, 13)
    m.paint_top(grate, "dark")
    m.paint_top(grate & H.grid_mod(m, "x", 2) & (np.abs(y) < 2), "ember")
    m.paint_top(grate & H.grid_mod(m, "x", 4) & (np.abs(y) < 1), "furnace")
    m.paint_top(grate & H.grid_mod(m, "y", 2), "gunmetal2")
    for s in (1, -1):
        m.paint_top(rect(m, -16, 4, *sym(s, 4.5, 5.5)) & H.grid_mod(m, "x", 2), "window_dim")
        H.panel(m, 0, 4, *sym(s, 1, 5), "orange")
    for (sx_, sy_) in ((2, 0), (-0.5, 2.5)):
        m.cylinder((sx_, sy_, 14), 1.2, 3.0, "z", "steel")
        K.v(m, sx_, sy_, 17, "gunmetal2")
    K.v(m, 2, 0, 18, "lamp_amber")
    # --- bridge --------------------------------------------------------
    H.armour(m, 6, 18, -5, 5, 11, 15, under=None)
    scr = rect(m, 14, 18, -4, 4)
    K.cut_above(m, scr, 14)
    K.cut_above(m, rect(m, 16, 18, -4, 4), 13)
    m.paint_top(scr, "glass")
    x, y = m.xy()
    m.paint_top(scr & ((np.abs(y) < 0.6) | (np.abs(x - 15.5) < 0.5)), "white2")
    for px, py in ((17.5, 2.5), (17.5, -1.5), (14.5, 2.5), (14.5, -2.5), (16.5, 1.5)):
        K.paint(m, px, py, "engine_dim")
    K.paint(m, 17.5, -2.5, "lamp_blue")
    m.paint_top(rect(m, 6, 14, -1, 1), "white2")
    H.mast(m, 8.5, 3.0, 15, 5, bars=((2, 2),), mat="white2")
    K.dish(m, 9.5, -2.5, 15, r=1.6)
    # --- triple mining array -----------------------------------------
    H.armour(m, 20, 26, -11, 11, 0, 8, mat="gunmetal", trim="steel2", under=None)
    H.panel(m, 21, 25, -9, 9, "orange", seam=[23.5])
    K.chevrons(m, 21, -9, 25, 9, period=1, a="orange", b="orange2")
    t = H.drill_head(m, 25, 0, 6.5, 5.2, length=5, crown=3)
    m.anchor("muzzle", t, 0)
    for s in (1, -1):
        blk(m, 22, 28, *sym(s, 7, 12), 0, 5, "gunmetal2")
        t = H.drill_head(m, 27, 10 * s, 3.5, 3.4, length=4)
        m.anchor("muzzle", t, 10 * s)
    # --- engine block: tri cluster -------------------------------------
    H.armour(m, -33, -26, -11, 11, 0, 13, mat="white")
    for s in (1, -1):
        H.panel(m, -32, -27, *sym(s, 6, 10), "orange")
        H.bell(m, -36, 6.5 * s, 5, 3.6, length=5)
        m.anchor("engine", -36, 6.5 * s)
    H.bell(m, -35, 0, 10, 3.0, length=4)
    m.anchor("engine", -35, 0)
    K.greebles(m, rect(m, -25, -17, -6, 6) | rect(m, 5, 6, -6, 6), ["white2", "steel", "gunmetal"], 0.35, seed=5)
    H.hull_walls(m, -33, 20, 11, seams=6, lit=8, seed=6)
    H.hull_walls(m, 6, 18, 15, seams=3, band=False)
    m.anchor("tractor", 2, 0)
    nav_lamps(m, -3.5, 17.5, -29.5, 0)
    cargo_points(m, [(11, 14.5), (11, -14.5), (-28, 17), (-28, -17), (-9, 23.5), (-9, -23.5)])
    return m


# ----------------------------------------------------------- mining drone


def drone_miner():
    m = V.Model(14, 12, 10)
    m.polygon([(-5, -4), (3, -5), (5, -3), (5, 3), (3, 5), (-5, 4)], 0, 1.9, "gunmetal")
    H.armour(m, -5, 4, -4, 4, 1, 6, under=None)
    x, y = m.xy()
    H.panel(m, 0, 3, -3, 3, "orange", trim="orange2")
    K.vent(m, -4, -2, -2.6, 2, axis="x")
    m.paint_top(rect(m, -5, -3, -4, 4) & H.grid_mod(m, "y", 2), "engine_dim")
    m.paint_top(rect(m, -1, 0, -3, 3), "white2")
    H.walls(m, -5, 4, lambda xx, z: "orange" if z == 3 else ("gunmetal" if z == 1 else None), only=("white", "white2"))
    # ore intake: steel rim, dark throat with an ember glint
    blk(m, 4, 7, -3, 3, 0, 4, "steel")
    blk(m, 5, 7, -2, 2, 1, 4, "dark")
    K.cut_above(m, rect(m, 5, 7, -2, 2), 2)
    m.paint_top(rect(m, 5, 7, -2, 2), "dark")
    K.paint(m, 6.5, 0.5, "ember")
    K.paint(m, 6.5, -0.5, "ember")
    # mining laser on the shoulder: steel barrel, white ring, hot tip
    m.cylinder((1, 2.0, 6.5), 1.0, 6.0, "x", "steel")
    m.cylinder((3, 2.0, 6.5), 1.4, 1.0, "x", "white2")
    K.v(m, 6.5, 2.0, 6, "laser")
    m.anchor("muzzle", 7, 2.0)
    # sensor eye and amber lamp
    K.paint(m, 3.5, -2.5, "engine_dim")
    K.paint(m, 3.5, -1.5, "lamp_blue")
    K.stack(m, -3.5, -3.0, "lamp_amber")
    m.anchor("lights", -3.5, -3.0)
    # big blue rear thruster
    H.bell(m, -7, 0, 3.5, 3.0, length=3)
    m.anchor("engine", -7, 0)
    for s in (1, -1):
        blk(m, -2, 2, *sym(s, 4, 6), 0, 3, "gunmetal2")
        K.v(m, 1.5, 5.5 * s, 3, "white2")
    return m


# --------------------------------------------------------------- cargo pod


def cargo_pod():
    m = V.Model(14, 12, 8)
    c = H.cargo_pod(m, 0, -0.5, 0, flip=False)
    m.anchor("clamp", *c)
    return m


MODELS = {
    "vx_ship_prospector": prospector,
    "vx_ship_mule": mule,
    "vx_ship_cutter": cutter,
    "vx_drone_miner": drone_miner,
    "vx_cargo_pod": cargo_pod,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-22s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
