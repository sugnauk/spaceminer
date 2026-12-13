"""Optimus Heavy Industries big hulls (v0.24 brand rework, see BRANDS.md).
Run from the repo root:

    python3 art/voxel/pipeline/brand_optimus_b.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Optimus language: hazard-yellow armour slabs over worn iron structure,
exposed hydraulics, big cutting heads, hazard chevrons, bolted plates,
ore hoppers, amber windows. orange / orange2 (the player's repaint slot)
only on one or two small accent panels per ship.

  vx_ship_dreadminer    L capital miner (0.45 m/vox, 138 long): stag-beetle
                        crusher with two hydraulic drill mandibles, twin
                        heavy beam emitters in the jaw, ore hoppers, smelter
  vx_ship_bastion       Optimus x WarTech XL mining fortress (0.72 m/vox,
                        118 long): star-fort deck with four arrow-head
                        bastions carrying heavy twin gun turrets, armoured
                        citadel, a twin-drill breaching ram at the bow
  vx_ship_worldbreaker  colossal formation breaker (1.08 m/vox, 148 long):
                        full-width toothed drum cutter on hydraulic booms,
                        stepped ziggurat hull, ore silos, station docking
                        collars, nine-bell engine wall

Anchors: muzzle (tool / gun tips), engine (one per bell), lights (red port,
green starboard, white tail), tractor (belly), cargo (6), seat (pilot seat
in the bridge) and door (boarding hatch).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t13 as T  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
import brand_optimus_b_kit as O  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from brand_optimus_b_kit import sym  # noqa: E402


# ------------------------------------------------------------ dreadminer


def dreadminer():
    m = V.Model(138, 72, 36)
    # Heights: keel 4, hull 16, upper deck 19, sponsons 12, head 14,
    # mandibles 13, bridge 23, hoppers 25, smelter 25 (+stacks 32).
    # --- hull ----------------------------------------------------------
    m.polygon([(-62, -15), (34, -15), (40, -12), (40, 12), (34, 15), (-62, 15)], 0, 3.9, "opt_iron")
    m.polygon([(-60, -14), (30, -14), (37, -10), (37, 10), (30, 14), (-60, 14)], 1, 15.9, "opt_yellow")
    m.polygon([(-54, -9), (18, -9), (18, 9), (-54, 9)], 16, 18.9, "opt_iron")
    x, y = m.xy()
    ay = np.abs(y)
    h = m.heights()
    O.plate_grid(m, (h == 16) & (ay > 9.5), px=7, py=3, ox=2)
    m.paint_top((h == 19) & H.grid_mod(m, "x", 2), "opt_iron2")
    m.paint_top((h == 19) & (ay > 8), "opt_yellow")
    m.paint_top((h == 19) & (ay > 8) & H.grid_mod(m, "x", 4), "hazard_k")
    O.skin(m, -60, 38, 16, lit=12, lit2=9, iron=(2, 5), seams=7, seed=11)
    O.iron_skin(m, -54, 18, rows=(17,), seams=3)
    # --- sponsons: heavy bolted armour, fin banks, boarding hatch ------
    for s in (1, -1):
        O.slab(m, -58, 22, *sym(s, 13, 25), 1, 12)
        x, y = m.xy()
        side = s * y > 13.5
        K.cut_above(m, side & (x - 22 > -(25 - s * y) * 0.0) & (x + s * y > 41), 9)      # chamfered nose
        K.cut_above(m, side & (x + s * y > 44), 6)
        K.cut_above(m, side & (x < -48) & (s * y - 18 > (x + 48) * -0.0) & (s * y > 21), 7)
        K.cut_above(m, side & (x - (-58) < (s * y - 18) * 1.2), 0)
        O.fins(m, -52, -30, *sym(s, 16, 24), 12, 16, seed=3 + s)
        O.plate_grid(m, rect(m, -28, 18, *sym(s, 14, 24)) & (m.heights() == 12), px=8, py=5, ox=3, oy=1)
        H.panel(m, -24, -10, *sym(s, 16, 22), "opt_yellow", trim="opt_yellow2", seam=[-17.5])
        O.chev_band(m, 14, 18, *sym(s, 14, 24))
        K.vent(m, -6, sym(s, 16, 22)[0], 6, sym(s, 16, 22)[1], slat="opt_iron", gap="dark", axis="x")
        O.skin(m, -58, 22, 12, lit=8, iron=(2,), hazard_rows=(4,), seams=8, seed=13 + s, sides=(s,))
    for s in (1, -1):                                   # iron buttress ribs on the flanks
        for rx in range(-50, 14, 9):
            blk(m, rx, rx + 2, *sym(s, 25, 26), 1, 11, "opt_iron")
            K.v(m, rx + 0.5, s * 25.5, 10, "opt_iron2")
            K.v(m, rx + 1.5, s * 25.5, 6, "steel2")
        for rx in (-64, -60):
            blk(m, rx, rx + 2, *sym(s, 24, 25), 1, 20, "opt_iron")
    for (px, py) in ((-17, 19), (10, 19)):
        for s in (1, -1):
            pr = rect(m, px - 3.5, px + 3.5, s * py - 3.5, s * py + 3.5)
            K.raise_top(m, pr, "opt_iron")
            m.paint_top(H.ring(pr) & H.grid_mod(m, "x", 2), "opt_iron2")
            for cx_ in (px - 3, px + 3):
                for cy_ in (s * py - 3, s * py + 3):
                    K.paint(m, cx_, cy_, "hazard")
            K.glow(m, px, s * py, "tractor", "tractor_dim")
    O.side_hatch(m, -1, 3, 1, 3, 8)
    K.stack(m, 1.0, 23.5, "lamp_amber")
    # --- crusher head between the mandible roots --------------------------
    O.slab(m, 32, 46, -17, 17, 0, 14, mat="opt_iron", trim="opt_iron2", under=None, bolts="steel2")
    H.panel(m, 33, 40, -15, 15, "opt_yellow", trim="opt_yellow2", seam=[36.5])
    K.chevrons(m, 40.5, -15, 45, 15, period=2, a="hazard", b="hazard_k")
    x, y = m.xy()
    mouth = rect(m, 43, 47, -8, 8)
    K.cut_above(m, mouth, 3)
    m.paint_top(mouth, "dark")
    for k, zz in enumerate(range(4, 12, 2)):            # crusher rollers in the mouth
        m.cylinder((43.5, -8, zz + 0.5), 0.9, 16.0, "y", "steel" if k % 2 == 0 else "opt_iron2")
    for yy in np.arange(-7.5, 8, 2):
        K.v(m, 45.5, yy, 3, "laser")
        K.v(m, 44.5, yy, 3, "ember")
    # --- twin heavy beam emitters in the jaw -------------------------------
    for s in (1, -1):
        t = O.tinted({"white": "opt_iron", "white2": "opt_yellow2", "orange": "hazard",
                      "gunmetal": "opt_iron2"}, C.emitter, m, 46, 4.5 * s, 7, r=2.6, length=14)
        m.anchor("muzzle", t, 4.5 * s)
    # --- drill mandibles ----------------------------------------------------
    for s in (1, -1):
        arm = C.poly2d(m, C.mir([(28, 14), (36, 27.5), (47, 28.5), (54, 23), (54, 9.5), (48, 11), (42, 16), (35, 15)], s))
        C.layers(m, arm, 1, 9, "opt_iron")
        C.layers(m, arm, 9, 12, "opt_yellow")
        x, y = m.xy()
        e = H.ring(arm)
        K.cut_above(m, e, 11)
        m.paint_top(e, "opt_yellow2")
        O.plate_grid(m, arm & (m.heights() == 12), px=5, py=4, ox=1)
        m.paint_top(arm & (np.abs(s * y - 22) < 1.2) & (x > 38) & (x < 52) & (m.heights() == 12), "hazard_k")
        H.walls(m, 28, 54, lambda xx, z: "opt_iron2" if z in (2, 6) else
                ("hazard" if z == 10 and (int(np.floor(xx)) % 4 < 2) else
                 ("hazard_k" if z == 10 else None)), only=("opt_yellow", "opt_iron"), sides=(s,))
        # knuckle and drill head at the tip
        blk(m, 47, 53, *sym(s, 9, 22), 1, 11, "opt_iron2")
        m.paint_top(rect(m, 47, 53, *sym(s, 9, 22)) & H.grid_mod(m, "y", 2), "opt_iron")
        t = O.auger(m, 51, 15.5 * s, 7.0, 5.8, 13, axis_sign=s)
        m.anchor("muzzle", t, 15.5 * s)
        # exposed hydraulic rams: dorsal (shoulder -> arm) and flank
        O.piston(m, (20, 15 * s, 17.5), (45, 22 * s, 13.5), r=1.6)
        O.piston(m, (24, 10 * s, 17.5), (49, 12.5 * s, 12.5), r=1.2)
        O.piston(m, (10, 25.5 * s, 7), (40, 28 * s, 7), r=1.3)
        # shoulder pivot drum
        m.cylinder((34, 20 * s, 1), 4.2, 13.0, "z", "opt_iron")
        m.cylinder((34, 20 * s, 13), 3.0, 2.0, "z", "steel")
        K.v(m, 34, 20 * s, 15, "hazard")
    # --- bridge, forward over the head ---------------------------------------
    O.slab(m, 18, 34, -8, 8, 16, 21, under=None)
    O.skin(m, 18, 34, 21, lit=19, iron=(17,), seams=4, seed=8)
    O.bridge(m, 20, 36, -7, 7, 21, 25, glass_len=4, seed=3)
    H.mast(m, 23.5, 4.5, 25, 6, bars=((2, 2), (4, 1)), mat="steel")
    K.dish(m, 23.5, -4.0, 25, r=2.0, mat="opt_yellow2")
    for s in (1, -1):
        K.stack(m, 35.5, 6.5 * s, "lamp_amber")
    # --- conveyors from the head back to the hoppers ---------------------------
    for s in (1, -1):
        O.conveyor(m, 4, 32, 11.5 * s, w=2.0)
        blk(m, -2, 4, *sym(s, 7, 14), 16, 23, "opt_iron")              # transfer chute
        m.paint_top(rect(m, -2, 4, *sym(s, 7, 14)), "opt_yellow")
        m.paint_top(rect(m, -1, 3, *sym(s, 9, 13)), "dark")
        O.iron_skin(m, -2, 4, rows=(20,), seams=2, sides=(s,))
    # --- ore hoppers ---------------------------------------------------------
    for i, hx in enumerate(((-30, -17), (-15, -3))):
        for s in (1, -1):
            O.hopper(m, hx[0], hx[1], *sym(s, 0.5, 8.5), 19, 25, seed=i * 2 + (s > 0))
    # --- gantry crane straddling the hoppers ----------------------------------
    for gx in (-31.5, -1.5):
        for s in (1, -1):
            for k in range(16, 29):
                for dy in (0, 1):
                    K.v(m, gx, s * (11.5 + dy), k, "opt_iron" if k < 27 else "opt_yellow")
            K.v(m, gx, s * 12.5, 16, "hazard_k")
    for s in (1, -1):
        blk(m, -32, -1, *sym(s, 11, 13), 28, 30, "opt_yellow")
        m.paint_top(rect(m, -32, -1, *sym(s, 11, 13)) & H.grid_mod(m, "x", 3), "hazard_k")
    blk(m, -20, -14, -12, 12, 29, 31, "opt_iron")                      # trolley bridge
    m.paint_top(rect(m, -20, -14, -12, 12) & H.grid_mod(m, "y", 3), "opt_iron2")
    blk(m, -19, -15, -3, 3, 31, 33, "opt_yellow")
    K.v(m, -17.5, 0.5, 33, "lamp_amber")
    K.v(m, -16.5, -1.5, 32, "window")
    for k in range(25, 29):
        K.v(m, -17.5, 4.5, k, "steel2")
    blk(m, -20, -15, 2, 7, 23, 25, "opt_iron2")                         # grab bucket
    m.paint_top(rect(m, -20, -15, 2, 7), "hazard")
    K.paint(m, -17.5, 4.5, "dark")
    # --- smelter and stacks ------------------------------------------------------
    O.refinery(m, -52, -34, -8, 8, 19, 25, seed=2)
    for (px, py) in ((-48, 4.5), (-48, -4.5), (-38.5, 0)):
        O.stack(m, px, py, 25, 7 if py else 5, 2.0)
    K.line(m, [(-33, 3.5), (-31, 3.5)], 19, "pipe")
    K.line(m, [(-33, -3.5), (-31, -3.5)], 19, "pipe")
    # --- repaint accent: two small panels on the bridge roof sides -------------
    m.paint_top(rect(m, 26, 30, 4, 7) & (m.heights() == 25), "orange")
    m.paint_top(rect(m, 26, 30, -7, -4) & (m.heights() == 25), "orange")
    # --- engines -----------------------------------------------------------------
    O.slab(m, -66, -56, -24, 24, 0, 22)
    for s in (1, -1):
        O.chev_band(m, -65, -57, *sym(s, 15, 23))
        H.panel(m, -65, -58, *sym(s, 3, 12), "opt_iron", trim="opt_iron2")
    K.vent(m, -64, -2.5, -58, 2.5, slat="opt_iron", gap="dark")
    O.skin(m, -66, -56, 22, lit=17, iron=(2,), seams=3, seed=5)
    O.bells(m, -69, [(6, 6, 4.0), (-6, 6, 4.0), (16.5, 6, 3.8), (-16.5, 6, 3.8),
                     (7, 15.5, 3.6, 1), (-7, 15.5, 3.6, 1)], length=6)
    m.anchor("tractor", 4, 0)
    nav_lamps_xy = (-44.5, 24.5, -61.5, 0)
    O.nav_lamps(m, *nav_lamps_xy)
    O.cargo_points(m, [(-41, 20), (-41, -20), (-17, 19), (-17, -19), (10, 19), (10, -19)])
    m.anchor("seat", 31, 0)
    m.anchor("door", 1, 25.5)
    return m


# --------------------------------------------------------------- bastion


def bastion_pts(cx, cy, theta, tip=13.0, flank=9.0, gorge=7.0):
    """Arrow-head bastion plan: point outward along theta."""
    pts = []
    for a, r in ((0.0, tip), (1.15, flank), (2.5, gorge), (-2.5, gorge), (-1.15, flank)):
        pts.append((cx + r * np.cos(theta + a), cy + r * np.sin(theta + a)))
    return pts


def bastion():
    m = V.Model(118, 84, 32)
    # Heights: keel 3, deck 10, curtain parapet 12, bastions 13 (+turrets
    # 18), citadel 15 / 20, bridge 24, masts 30. Augers centred z 5.
    hull = [(-52, -22), (36, -22), (44, -14), (44, 14), (36, 22), (-52, 22)]
    m.polygon([(-54, -23), (37, -23), (46, -14), (46, 14), (37, 23), (-54, 23)], 0, 2.9, "opt_iron")
    m.polygon(hull, 1, 9.9, "opt_yellow")
    x, y = m.xy()
    ay = np.abs(y)
    deck = C.poly2d(m, [(-49, -19), (34, -19), (41, -12), (41, 12), (34, 19), (-49, 19)])
    m.paint_top(deck, "deck")
    m.paint_top(deck & (H.grid_mod(m, "x", 7) | H.grid_mod(m, "y", 7)), "deck2")
    m.paint_top(H.ring(deck), "opt_yellow2")
    O.skin(m, -52, 45, 10, lit=7, iron=(2,), seams=6, seed=21)
    # WarTech layered side armour and kill-stripe on the hull flanks
    for s in (1, -1):
        blk(m, -30, 14, *sym(s, 22, 24), 1, 9, "war_gun")
        blk(m, -24, 8, *sym(s, 24, 25), 2, 8, "war_gun2")
        H.walls(m, -31, 15, lambda xx, z: "war_red" if z == 6 else
                ("dark" if z == 4 and int(np.floor(xx)) % 4 == 0 else
                 ("war_gun2" if int(np.floor(xx)) % 8 == 0 else None)),
                only=("war_gun", "war_gun2"), sides=(s,))
    # curtain-wall parapet with gun slits along the deck edge
    edge = C.poly2d(m, hull) & ~deck
    K.raise_top(m, edge, "opt_yellow")
    K.raise_top(m, edge & ~H.grid_mod(m, "x", 4), "war_gun")
    m.paint_top(edge & H.grid_mod(m, "x", 4), "opt_yellow2")
    m.paint_top(edge & H.grid_mod(m, "x", 12, 2), "war_red")
    # yellow walkway lanes on the deck
    for s in (1, -1):
        m.paint_top(deck & (np.abs(s * y - 17.5) < 0.6) & (np.mod(np.floor(x), 4) < 2), "hazard")
    m.paint_top(deck & (np.abs(x + 29.5) < 0.6) & (np.mod(np.floor(y), 4) < 2), "hazard")
    # --- four arrow-head bastions with heavy gun turrets ---------------------
    gun_spots = []
    for (bx, by, th, aim) in ((24, 27, 0.8, 0.2), (-34, 27, 2.35, 1.75)):
        for s in (1, -1):
            pts = bastion_pts(bx, by * s, th * s, tip=16.0, flank=11.5, gorge=9.0)
            msk = C.poly2d(m, pts)
            C.layers(m, msk, 0, 3, "opt_iron")
            C.layers(m, msk, 2, 10, "opt_yellow")
            C.layers(m, msk, 10, 13, "war_gun")
            e = H.ring(msk)
            K.cut_above(m, e, 12)
            m.paint_top(e, "war_gun2")
            x, y = m.xy()
            rr = np.hypot(x - bx, y - by * s)
            ca, sa = np.cos(th * s), np.sin(th * s)
            along = (x - bx) * ca + (y - by * s) * sa
            across = -(x - bx) * sa + (y - by * s) * ca
            m.paint_top(msk & ~e & (np.abs(along - 11.0 + np.abs(across) * 0.55) < 0.8), "war_red")
            m.paint_top(msk & ~e & (np.abs(along - 9.3 + np.abs(across) * 0.55) < 0.5), "war_red2")
            m.paint_top(msk & (rr > 6.6) & (rr < 7.4) & ~e, "war_gun2")
            O.bolt_rows(m, msk, "gunmetal2", step=2)
            H.walls(m, bx - 14, bx + 14, lambda xx, z: "hazard" if z == 4 and int(np.floor(xx)) % 4 < 2 else
                    ("hazard_k" if z == 4 else ("opt_iron2" if z == 2 else
                     ("window_dim" if z == 7 and int(np.floor(xx)) % 3 == 0 else None))),
                    only=("opt_yellow",), sides=(s,))
            gun_spots.append((bx, by * s, aim * s))
    for (gx, gy, aim) in gun_spots:
        t = O.gun_turret(m, gx, gy, 13, r=5.2, barrel=11, angle=aim)
        m.anchor("muzzle", *t)
    # --- armoured citadel -----------------------------------------------------
    O.slab(m, -30, 20, -13, 13, 10, 15, under=None)
    O.plate_grid(m, rect(m, -30, 20, -13, 13) & (m.heights() == 15), px=6, py=4, ox=1, oy=2)
    O.skin(m, -30, 20, 15, lit=13, iron=(11,), seams=5, seed=23)
    O.slab(m, -24, 12, -9, 9, 15, 20, mat="war_gun", trim="war_gun2", under=None, bolts="gunmetal2")
    H.walls(m, -24, 12, lambda xx, z: "war_red" if z == 17 else
            ("window_dim" if z == 18 and int(np.floor(xx)) % 2 == 0 else None), only=("war_gun",))
    x, y = m.xy()
    up = rect(m, -24, 12, -9, 9) & (m.heights() == 20)
    m.paint_top(up & (np.abs(np.mod(x + np.abs(y) * 0.8, 7) - 0.5) < 0.6) & (x > -20), "war_gun2")   # layered V plates
    m.paint_top(rect(m, -22, 0, -1, 1) & (m.heights() == 20), "war_red")
    K.vent(m, -23, -6, -19, 6, slat="war_gun2", gap="dark", axis="y")
    for s in (1, -1):
        K.vent(m, -29, min(4 * s, 11 * s), -25, max(4 * s, 11 * s), slat="opt_iron", gap="dark")
        K.greebles(m, rect(m, -2, 12, *sym(s, 10, 12.5)) & (m.heights() == 15), ["opt_iron", "pipe", "opt_yellow2"], 0.4, seed=60 + s)
        for xx in (-14.5, -6.5, 2.5):
            K.paint(m, xx, 12.5 * s, "lamp_amber")
    # WarTech wedge bridge: angled glass prow
    br = C.poly2d(m, [(-8, -6), (8, -6), (14, -2), (14, 2), (8, 6), (-8, 6)])
    C.layers(m, br, 20, 23, "war_gun")
    m.paint_top(H.ring(br), "war_gun2")
    glass = br & (x > 8)
    K.cut_above(m, glass, 22)
    m.paint_top(glass, "glass")
    m.paint_top(glass & (np.abs(y) < 0.6), "war_gun2")
    m.paint_top(glass & (x > 12), "glass")
    H.walls(m, -8, 14, lambda xx, z: "glass" if z == 21 else ("window" if z == 20 and int(np.floor(xx)) % 3 == 0 else None),
            only=("war_gun", "war_gun2"))
    m.paint_top(rect(m, -6, 4, -3, 3) & (m.heights() == 23), "war_gun2")
    K.paint(m, 10.5, 0.5, "engine_dim")
    H.mast(m, -4.5, 3.5, 23, 6, bars=((2, 2), (4, 1)), mat="gunmetal2", lamp="lamp_red")
    T.dish_big(m, -4.5, -3.5, 23, r=2.6, mat="war_gun2", rim="gunmetal2")
    # small repaint accent on the citadel cheeks
    m.paint_top(rect(m, 14, 19, 8, 12) & (m.heights() == 15), "orange")
    m.paint_top(rect(m, 14, 19, -12, -8) & (m.heights() == 15), "orange")
    # --- ore works on the deck: conveyor, hoppers, smelter ---------------------
    O.conveyor(m, 20, 40, 0, w=2.5)
    for s in (1, -1):
        O.hopper(m, 22, 36, *sym(s, 5, 15), 10, 15, seed=7 + s)
        O.hopper(m, -10, 6, *sym(s, 14, 19.5), 10, 13, seed=9 + s)
    O.refinery(m, -48, -30, *sym(1, 9, 18), 10, 15, seed=4)
    O.stack(m, -44, 13.5, 15, 6, 1.8)
    O.stack(m, -35, 13.5, 15, 4, 1.5)
    # landing pad aft on the starboard deck, crane on the port refinery
    O.tinted({"white": "opt_yellow", "white2": "opt_yellow2"}, C.pad, m, -40, -11, 7.5)
    # --- breaching ram with twin augers -----------------------------------------
    O.slab(m, 38, 48, -14, 14, 0, 11, mat="opt_iron", trim="opt_iron2", under=None, bolts="steel2")
    K.chevrons(m, 39, -13, 47, 13, period=2, a="hazard", b="hazard_k")
    for s in (1, -1):
        t = O.auger(m, 45, 7.5 * s, 5.5, 5.0, 10, axis_sign=s)
        m.anchor("muzzle", t, 7.5 * s)
        O.piston(m, (30, 12 * s, 11), (44, 12 * s, 8), r=1.2)
    for yy in (-0.5, 0.5):
        K.v(m, 47.5, yy, 10, "lamp_amber")
    # --- engines ---------------------------------------------------------------------
    O.slab(m, -56, -48, -22, 22, 0, 14)
    for s in (1, -1):
        O.chev_band(m, -55, -49, *sym(s, 15, 21))
    O.skin(m, -56, -48, 14, lit=10, iron=(2,), seams=3, seed=26)
    O.bells(m, -59, [(5, 5, 3.6), (-5, 5, 3.6), (14, 5, 3.4), (-14, 5, 3.4),
                     (9.5, 11, 3.0, 1), (-9.5, 11, 3.0, 1)], length=5)
    O.side_hatch(m, -20, -17, 1, 3, 7, wall_only=("war_gun", "war_gun2"))
    m.anchor("tractor", 0, 0)
    O.nav_lamps(m, -46.5, 21.0, -53.5, 0)
    O.cargo_points(m, [(-3, 29), (-3, -29), (9, 29), (9, -29), (-15, 29), (-15, -29)])
    m.anchor("seat", 10, 0)
    m.anchor("door", -18.5, 25.5)
    return m


# ----------------------------------------------------------- worldbreaker


def worldbreaker():
    m = V.Model(148, 96, 44)
    # Heights: keel 4, L1 16, L2 26, L3 34, bridge 39, mast 43, silos 31,
    # booms 22, drum centred z 14 r 12.
    L1 = [(-66, -34), (36, -34), (44, -28), (44, 28), (36, 34), (-66, 34)]
    L2 = [(-60, -24), (24, -24), (32, -18), (32, 18), (24, 24), (-60, 24)]
    L3 = [(-52, -13), (8, -13), (14, -8), (14, 8), (8, 13), (-52, 13)]
    m.polygon([(-68, -35), (38, -35), (46, -28), (46, 28), (38, 35), (-68, 35)], 0, 3.9, "opt_iron")
    m.polygon(L1, 1, 15.9, "opt_yellow")
    m.polygon(L2, 16, 25.9, "opt_yellow")
    m.polygon(L3, 26, 33.9, "opt_iron")
    x, y = m.xy()
    ay = np.abs(y)
    h = m.heights()
    l1top = (h == 16)
    m.paint_top(l1top, "opt_iron")
    m.paint_top(l1top & (H.grid_mod(m, "x", 4) | H.grid_mod(m, "y", 4)), "opt_iron2")
    m.paint_top(l1top & (ay > 32.5), "opt_yellow")
    m.paint_top(l1top & (np.abs(ay - 32) < 0.6) & (np.mod(np.floor(x), 4) < 2), "hazard_k")
    O.plate_grid(m, h == 26, px=7, py=4, ox=1, oy=2)
    m.paint_top((h == 34) & H.grid_mod(m, "x", 2), "opt_iron2")
    m.paint_top((h == 34) & (ay > 11), "opt_yellow")
    for pts, ht, mat in ((L2, 26, "opt_yellow2"),):
        msk = C.poly2d(m, pts)
        m.paint_top(H.ring(msk) & (m.heights() == ht), mat)
    O.skin(m, -66, 45, 16, lit=12, lit2=9, iron=(2, 5), seams=8, seed=31, step=2)
    O.skin(m, -60, 33, 26, lit=23, lit2=20, iron=(17,), seams=6, seed=32, step=2)
    O.iron_skin(m, -52, 15, rows=(28,), seams=4, lit=31, seed=33)
    # --- ore silos on the L1 shelves -----------------------------------------
    for i, sx_ in enumerate((-54, -42, -30, -18, -6)):
        for s in (1, -1):
            O.silo(m, sx_, 29 * s, 16, 13 if i % 2 else 15, 4.4)
    for s in (1, -1):
        K.line(m, [(-58, 25 * s), (0, 25 * s)], 16, "pipe")
        K.line(m, [(-58, 25 * s), (0, 25 * s)], 17, "pipe")
    # side station docking collars
    for s in (1, -1):
        O.tinted({"orange": "hazard", "gunmetal": "opt_iron"}, T.side_dock, m, -26, s, 34, 9, r=4.2, depth=3)
    # --- dorsal works: reactors, refinery, dock collar ----------------------
    for (rx, ry) in ((-45, 6.5), (-45, -6.5), (-33, 6.5), (-33, -6.5)):
        O.stack(m, rx, ry, 34, 6, 3.0, glow="tractor", dim="tractor_dim")
    O.refinery(m, -22, -4, -10, 10, 34, 37, seed=5)
    O.tinted({"orange": "hazard", "gunmetal": "opt_iron"}, T.dock_collar, m, -54, 18, 26, r=4.6)
    O.tinted({"orange": "hazard", "gunmetal": "opt_iron"}, T.dock_collar, m, -54, -18, 26, r=4.6)
    for s in (1, -1):
        O.fins(m, -46, -26, *sym(s, 14, 23), 26, 31, seed=44 + s)
        O.hopper(m, -22, -10, *sym(s, 14, 23), 26, 31, seed=46 + s)
        O.hopper(m, -9, 0, *sym(s, 14, 23), 26, 30, seed=48 + s)
    # --- bridge tower ---------------------------------------------------------------
    O.slab(m, 0, 22, -10, 10, 26, 34, under=None)
    O.skin(m, 0, 22, 34, lit=31, lit2=28, iron=(27,), seams=4, seed=34, step=2)
    O.bridge(m, 4, 24, -8, 8, 34, 38, glass_len=4, seed=7)
    H.mast(m, 8.5, 5.0, 38, 5, bars=((2, 2), (4, 1)), mat="steel")
    T.dish_big(m, 8.5, -4.5, 38, r=2.4, mat="opt_yellow2", rim="opt_iron")
    m.paint_top(rect(m, 14, 19, 5, 8) & (m.heights() == 38), "orange")
    m.paint_top(rect(m, 14, 19, -8, -5) & (m.heights() == 38), "orange")
    # --- ore intake: conveyor trench from the drum ------------------------------
    O.slab(m, 32, 46, -20, 20, 0, 18, mat="opt_iron", trim="opt_iron2", under=None, bolts="steel2")
    K.chevrons(m, 33, -19, 45, 19, period=2, a="hazard", b="hazard_k")
    O.conveyor(m, 22, 46, 0, w=4.0)
    O.conveyor(m, 26, 46, 12, w=2.5)
    O.conveyor(m, 26, 46, -12, w=2.5)
    # --- booms and drum cutter -----------------------------------------------------
    for s in (1, -1):
        boom = C.poly2d(m, C.mir([(0, 34), (8, 44), (60, 44), (64, 38), (50, 35), (40, 34)], s))
        C.layers(m, boom, 2, 15, "opt_iron")
        C.layers(m, boom, 15, 21, "opt_yellow")
        x, y = m.xy()
        e = H.ring(boom)
        K.cut_above(m, e, 20)
        m.paint_top(e, "opt_yellow2")
        O.plate_grid(m, boom & (m.heights() == 21), px=6, py=3, ox=2)
        O.chev_band(m, 52, 62, *sym(s, 37, 43))
        H.walls(m, 0, 64, lambda xx, z: "opt_iron2" if z in (3, 9) else
                ("hazard" if z == 17 and int(np.floor(xx)) % 4 < 2 else
                 ("hazard_k" if z == 17 else ("window_dim" if z == 12 and int(np.floor(xx)) % 4 == 0 else None))),
                only=("opt_yellow", "opt_iron"), sides=(s,))
        # drum hub / gearbox at the boom tip
        m.cylinder((58, 38 * s if s > 0 else -46, 14), 7.0, 8.0, "y", "opt_iron2")
        m.cylinder((58, 40 * s if s > 0 else -45, 14), 5.0, 5.0, "y", "steel")
        O.piston(m, (6, 30 * s, 26.5), (40, 40 * s, 21.5), r=2.2)
        O.piston(m, (10, 22 * s, 26.5), (48, 30 * s, 17.0), r=1.6)
        # fracture lances on the boom tips
        t = O.tinted({"white": "opt_iron", "white2": "opt_yellow2", "orange": "hazard",
                      "gunmetal": "opt_iron2"}, C.emitter, m, 62, 41 * s, 8, r=2.6, length=10)
        m.anchor("muzzle", t, 41 * s)
    O.drum_cutter(m, 58, 14.0, 12.0, -37, 37, pitch=8.0, twist=1.0)
    for s in (1, -1):
        m.anchor("muzzle", 72, 18 * s)
    # drum hood: yellow shroud over the rear top of the drum
    xg, yg, zg = m._grid()
    rad = np.hypot(xg - 58, zg - 14)
    ang = np.arctan2(zg - 14, xg - 58)
    hood = (np.abs(yg) < 36) & (rad > 14.2) & (rad < 16.2) & (ang > 2.0) & (ang < 2.75)
    m.fill(hood, "opt_iron")
    m.fill(hood & (np.mod(np.floor(yg), 6) < 4), "opt_yellow")
    m.fill(hood & (rad > 15.3) & (ang < 2.15), "hazard_k")
    m.fill(hood & (rad > 15.3) & (ang < 2.15) & (np.mod(np.floor(yg), 4) < 2), "hazard")
    # --- engine wall ------------------------------------------------------------------
    O.slab(m, -72, -60, -35, 35, 0, 34)
    for s in (1, -1):
        O.chev_band(m, -71, -61, *sym(s, 27, 34))
        O.fins(m, -71, -61, *sym(s, 6, 25), 34, 38, seed=50 + s)
    K.vent(m, -70, -4.5, -62, 4.5, slat="opt_iron", gap="dark")
    O.skin(m, -72, -60, 34, lit=30, lit2=24, iron=(2,), seams=3, seed=36)
    O.bells(m, -74, [(0, 7, 5.0), (14, 7, 5.0), (-14, 7, 5.0), (0, 18, 5.0, 1), (14, 18, 5.0, 1), (-14, 18, 5.0, 1),
                     (0, 29, 4.6, 2), (14, 29, 4.6, 2), (-14, 29, 4.6, 2)], length=7)
    O.side_hatch(m, -47, -44, 1, 3, 6)
    m.anchor("tractor", 0, 0)
    O.nav_lamps(m, -60.5, 33.0, -68.5, 0)
    O.cargo_points(m, [(-30, 40), (-30, -40), (-10, 40), (-10, -40), (-50, 40), (-50, -40)])
    m.anchor("seat", 19, 0)
    m.anchor("door", -45.5, 34.5)
    return m


MODELS = {
    "vx_ship_dreadminer": dreadminer,
    "vx_ship_bastion": bastion,
    "vx_ship_worldbreaker": worldbreaker,
}

M_PER_VOX = {"vx_ship_dreadminer": 0.45, "vx_ship_bastion": 0.72, "vx_ship_worldbreaker": 1.08}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        tex = m.sx * (m.sz + 1)
        assert tex <= 16384 and m.sz <= 44, (n, tex, m.sz)
        print("%-22s %dx%dx%d voxels, max h %d, tex %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), tex, {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
