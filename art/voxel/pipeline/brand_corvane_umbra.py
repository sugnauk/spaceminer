"""Corvane Systems and Umbra Works player hulls (v0.24 brand rework, see
BRANDS.md). Run from the repo root:

    python3 art/voxel/pipeline/brand_corvane_umbra.py [name ...] [--fast]

  vx_ship_pilgrim      Corvane small two-seat drone tender, wing cradles   94 vox (0.18 m)
  vx_ship_tender       Corvane L fleet command, flank cradle racks, bridge 122 vox (0.45 m)
  vx_ship_monarch      Corvane XL carrier, launch bays, offset island     139 vox (0.72 m)
  vx_ship_wraith       Umbra M stealth miner, manta with mining prongs    110 vox (0.27 m)
  vx_ship_ghostrunner  Umbra M smuggler, hidden hold, recessed engines     96 vox (0.27 m)

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.

Manifest anchors (game px, sprite-local), as in hulls.py plus:
  muzzle   weapon / tool tips
  engine   one per thruster, on the rear face
  lights   port red, starboard green, white tail (in that order)
  tractor  one, under the belly
  cargo    6 gravity-pod mounting centres
  seat     pilot seat in the cockpit
  door     boarding hatch / ramp foot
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
import brand_corvane_umbra_kit as B  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t13 import sym, cargo_points  # noqa: E402
from brand_corvane_umbra_kit import mast, NAVY, NAVY2, GOLD, GOLD2, BLK, BLK2, VIO, SEAM  # noqa: E402


def gun(m, x0, x1, y, z, mat="steel", tip="dark", collar=GOLD2):
    """Small fixed cannon along +x at layer z. Returns tip x."""
    for xx in np.arange(x0 + 0.5, x1, 1):
        K.v(m, xx, y, z, mat)
    K.v(m, x0 + 1.5, y, z, collar)
    K.v(m, x1 - 0.5, y, z, tip)
    return x1


# ============================================================== pilgrim


def pilgrim():
    m = V.Model(94, 56, 28)
    # Heights: keel 1, hull terraces 6 / 9 / 12 / 14, canopy 19, wings 3..5,
    # cradles 5..11 with drones, fins 21, mast 24.
    out = B.sympoly([(46, 1.5), (40, 5), (28, 9), (12, 11.5), (-22, 11.5), (-36, 10.5), (-43, 8.5), (-43, 0)])
    hull = B.poly2d(m, out)
    tr = B.terraces(m, hull, [(0, 6), (2, 9), (4, 12), (7, 14)], 0, seams=6)
    x, y = m.xy()
    # overlapping flank scales on the lowest terrace, white2 line on the 2nd
    B.scale_plates(m, tr[0] & ~tr[1] & ~B.erode(~tr[0], 1), -40, 34, pitch=6)
    m.paint_top(B.colmask(m, B.H.ring(tr[1]), 9) & (x > -30) & (x < 30) & ~H.grid_mod(m, "x", 6), "white2")
    # --- wings carrying the drone cradles ---------------------------------
    for s in (1, -1):
        wing = B.poly2d(m, B.mir([(4, 10), (-6, 22), (-6, 27), (-24, 27), (-26, 22), (-30, 10)], s))
        B.layers(m, wing & ~hull, 2, 3, "gunmetal2")
        B.layers(m, wing & ~hull, 3, 5, NAVY)
        x, y = m.xy()
        wt = wing & ~hull
        m.paint_top(H.ring(wing) & wt, GOLD2)
        m.paint_top(wt & (s * y > 14) & (s * y < 16) & (x < -2) & (x > -27), NAVY2)
        m.paint_top(wt & H.grid_mod(m, "x", 5) & (s * y < 20), NAVY2)
        B.cradle(m, -15, 21.5 * s, 5, s, length=14, arm_to=None)
        # wing-root intake vent and leading-edge lamp
        K.vent(m, -27, min(11 * s, 15 * s), -20, max(11 * s, 15 * s), slat=NAVY2, gap="dark", axis="x")
        K.paint(m, -2.5, 17.5 * s, "lamp_amber")
        # small aft thruster on each cradle pod
        H.bell(m, -27, 21.5 * s, 3.0, 1.6, length=3, housing=NAVY2)
        m.anchor("engine", -27, 21.5 * s)
    # --- spine plates, gold chevron nose --------------------------------
    x, y = m.xy()
    B.gold_chevron(m, 44, 4, 7)
    B.gold_chevron(m, 39, 6, 9, mat=GOLD2, back=NAVY2, w=1.0)
    B.plate(m, -34, -20, -4, 4)
    B.plate(m, -18, -6, -3, 3, mat=NAVY2, trim=GOLD2)
    K.vent(m, -33, -2.5, -22, 2.5, slat=NAVY2, gap="dark", axis="x")
    for s in (1, -1):
        B.plate(m, -4, 8, *sym(s, 3, 7), mat=NAVY, trim=NAVY2, rivet=GOLD2)
        # repaint accent (player colour) on the shoulders
        m.paint_top(B.colmask(m, rect(m, -14, -6, *sym(s, 5, 8)), 12), "orange")
        m.paint_top(B.colmask(m, rect(m, -14, -6, *sym(s, 5, 8)), 12) & H.grid_mod(m, "x", 3), "orange2")
    # --- tandem two-seat canopy ------------------------------------------
    cmsk = B.canopy_poly(m, [(35, 1.5), (31, 6), (24, 7.5), (13, 7.5), (13, -7.5), (24, -7.5), (31, -6), (35, -1.5)],
                         12, 18, bars_x=(23.5,))
    for (hx_, hy_) in ((28.5, 0.5), (28.5, -0.5), (18.5, 0.5), (18.5, -0.5)):
        K.paint(m, hx_, hy_, "dark")    # seat head-rests through the glass
    K.paint(m, 31.5, 0.5, "teal_glow_dim")
    K.paint(m, 31.5, -0.5, "teal_glow_dim")
    K.paint(m, 21.5, 2.5, "teal_glow_dim")
    m.anchor("seat", 27.5, 0)
    # sensor hump and drone-control array behind the canopy
    H.armour(m, 2, 12, -4, 4, 14, 16, mat=NAVY, trim=GOLD2, under=None)
    K.dish(m, 6.5, 2.0, 16, r=1.6, mat="white2")
    B.mast(m, 4.5, -2.0, 16, 6, lamp="teal_glow", bars=((2, 2), (4, 1)), mat=GOLD2)
    for xx in (9.5, 10.5):
        K.v(m, xx, 0.5, 16, "teal_glow_dim")
    # --- twin tail fins (canted outward by a step) ------------------------
    for s in (1, -1):
        for k, (xa, xb) in enumerate(((-40, -27), (-40, -29), (-39, -31), (-38, -33), (-37, -34))):
            yy = 6.5 + (0 if k < 3 else 1)
            blk(m, xa, xb, *sym(s, yy - 0.5, yy + 0.5), 14 + k * 1.5, 15.5 + k * 1.5, NAVY)
        blk(m, -40, -27, *sym(s, 6, 7), 12, 16, NAVY)
        blk(m, -37, -34, *sym(s, 7, 8), 20, 21, GOLD)
        H.walls(m, -41, -26, lambda xx, z, s=s: ("orange" if 15 <= z <= 16 and -38 < xx < -31 else
                                                  (GOLD2 if z == 13 else None)), only=(NAVY,), sides=(s,), z0=12)
    # --- weapons: twin chin cannons --------------------------------------
    for s in (1, -1):
        t = gun(m, 34, 47, 3.5 * s, 2)
        m.anchor("muzzle", t, 3.5 * s)
        K.v(m, 44.5, 3.5 * s, 3, GOLD2)
    # nose sensor and landing lamps
    K.paint(m, 45.5, 0.5, "lamp_white")
    for s in (1, -1):
        K.paint(m, 36.5, 6.5 * s, "lamp_amber")
    # --- main engines -------------------------------------------------------
    B.bells_corv(m, -47, [(6, 5, 3.4), (-6, 5, 3.4), (0, 10.5, 2.6, 1)], length=5)
    # --- side walls, hatch -----------------------------------------------
    B.walls_corv(m, -43, 44, 14, gold_row=5, lit_row=8, seams=5, seed=3)
    B.walls_corv(m, -43, 44, 14, gold_row=None, lit_row=None, seams=5, only=(NAVY2,))
    dx = B.door_hatch(m, 3, 9, 1, 2, 9)
    m.anchor("door", dx, 12.5)
    m.anchor("tractor", 0, 0)
    B.nav_lamps(m, -6.5, 26.5, -42.5, 0)
    cargo_points(m, [(-34, 15), (-34, -15), (8, 15), (8, -15), (22, 13), (22, -13)])
    return m


# =============================================================== tender


def tender():
    m = V.Model(122, 72, 38)
    # Heights: keel 1, hull terraces 8 / 13 / 17 / 20 / 22, flank racks
    # 2..9 (+drones 12), bridge tower 22..26 / 26..31, crown 33, masts 37.
    out = B.sympoly([(61, 1.5), (52, 6), (34, 11), (10, 14), (-40, 14), (-52, 13), (-58, 11), (-58, 0)])
    hull = B.poly2d(m, out)
    tr = B.terraces(m, hull, [(0, 8), (2, 13), (4, 17), (7, 20), (10, 22)], 0, seams=7)
    x, y = m.xy()
    B.scale_plates(m, tr[1] & ~tr[2], -54, 44, pitch=7)
    m.paint_top(B.colmask(m, H.ring(tr[2]), 17) & (x > -50) & (x < 40) & ~H.grid_mod(m, "x", 7), "white2")
    # --- flank drone cradle racks ------------------------------------------
    for s in (1, -1):
        # longeron spar carrying four cradles
        blk(m, -42, 36, *sym(s, 14, 23), 1, 2, NAVY2)
        blk(m, -42, 36, *sym(s, 14, 23), 2, 7, NAVY)
        r = rect(m, -42, 36, *sym(s, 14, 23))
        m.paint_top(H.ring(r), GOLD2)
        m.paint_top(r & H.grid_mod(m, "x", 4) & ~H.ring(r), NAVY2)
        B.scale_plates(m, rect(m, -42, 36, *sym(s, 15, 19)), -42, 36, pitch=9)
        prow = B.poly2d(m, B.mir([(36, 14), (36, 23), (44, 19), (44, 14)], s))
        B.layers(m, prow, 1, 7, NAVY)
        m.paint_top(prow, NAVY2)
        m.paint_top(H.ring(prow), GOLD2)
        for k, cx in enumerate((-32, -15, 2, 19)):
            B.cradle(m, cx, 28.5 * s, 2, s, length=12, accent=GOLD if k % 2 == 0 else "white2")
            # gold clamp arms from the spar over the cradle ends
            for ax in (cx - 6.5, cx + 6.5):
                blk(m, ax - 0.5, ax + 0.5, *sym(s, 20, 26), 7, 8, GOLD2)
            K.v(m, cx, 21.5 * s, 7, "teal_glow")
            K.v(m, cx - 2, 21.5 * s, 7, "teal_glow_dim")
            K.v(m, cx + 2, 21.5 * s, 7, "teal_glow_dim")
        # aft thruster on each spar
        H.bell(m, -46, 18.5 * s, 4, 2.6, length=4, housing=NAVY2)
        m.anchor("engine", -46, 18.5 * s)
        # bow gun on the spar prow
        t = gun(m, 38, 48, 16.5 * s, 4)
        m.anchor("muzzle", t, 16.5 * s)
    # --- prow -----------------------------------------------------------------
    B.gold_chevron(m, 58, 5, 8)
    B.gold_chevron(m, 52, 8, 12, mat=GOLD2, back=NAVY2, w=1.2)
    for s in (1, -1):
        B.plate(m, 36, 46, *sym(s, 3, 8), mat=NAVY, trim=GOLD2)
        K.paint(m, 50.5, 6.5 * s, "lamp_amber")
    K.paint(m, 60.5, 0.5, "lamp_white")
    # --- dorsal turrets (superfiring forward of the bridge) ----------------
    t = B.turret_corv(m, 30, 0, 20, r=3.2, barrel=7)
    m.anchor("muzzle", *t)
    t = B.turret_corv(m, 14, 0, 22, r=3.4, barrel=7)
    m.anchor("muzzle", *t)
    # --- command bridge tower ------------------------------------------------
    H.armour(m, -26, 2, -10, 10, 22, 26, mat=NAVY, trim=GOLD2, under=None)
    B.walls_corv(m, -26, 2, 26, gold_row=24, lit_row=None, seams=3, only=(NAVY,))
    B.bridge_corv(m, -20, 4, -8, 8, 26, 31, glass_rows=1, seed=21)
    H.armour(m, -18, -6, -5, 5, 31, 33, mat=NAVY2, trim=GOLD, under=None)
    for s in (1, -1):
        # bridge wings: lookout stubs with glass ends
        blk(m, -6, 2, *sym(s, 8, 12), 27, 30, NAVY)
        m.paint_top(H.ring(rect(m, -6, 2, *sym(s, 8, 12))), GOLD2)
        H.walls(m, -6, 2, lambda xx, z: "glass" if z == 28 else None, only=(NAVY,), sides=(s,))
        K.paint(m, 1.5, 11.5 * s, "lamp_red" if s > 0 else "lamp_green")
    mast(m, -15.5, 2.5, 33, 4, "lamp_white", ((2, 2),))
    mast(m, -11.5, -2.5, 33, 3, "lamp_red", ((1, 1),))
    K.dish(m, -8.5, 2.5, 33, r=1.6, mat="white2")
    m.anchor("seat", 0, 0)
    # --- aft launch bay and service deck -----------------------------------
    B.launch_bay(m, -52, -30, -4, 4, 20, depth=3, drone_len=9)
    for s in (1, -1):
        x, y = m.xy()
        K.vent(m, -50, min(6.5 * s, 9.5 * s), -32, max(6.5 * s, 9.5 * s), slat=NAVY2, gap="dark", axis="x")
        m.paint_top(B.colmask(m, rect(m, 20, 30, *sym(s, 5, 8)), 17), "orange") if s > 0 else None
    # --- engines --------------------------------------------------------------
    B.bells_corv(m, -62, [(5.5, 6, 3.6), (-5.5, 6, 3.6), (5.5, 14, 3.2, 1), (-5.5, 14, 3.2, 1)], length=6)
    B.walls_corv(m, -58, 60, 22, gold_row=7, lit_row=11, seams=6, seed=7)
    B.walls_corv(m, -58, 60, 22, lit_row=15, seams=6, seed=8, only=(NAVY2,))
    dx = B.door_hatch(m, -4, 0, 1, 2, 6)
    m.anchor("door", dx, 14.5)
    m.anchor("tractor", 8, 0)
    B.nav_lamps(m, 42.5, 15.5, -56.5, 0)
    cargo_points(m, [(-48, 24), (-48, -24), (44, 24), (44, -24), (-2, 36), (-2, -36)])
    return m


# ============================================================== monarch


def monarch():
    m = V.Model(139, 84, 40)
    # Heights: keel 1, slab terraces 6 / 10 / 13 (flight deck), central
    # armoured spine 17 / 20, island sponson 13..22, bridge 26, masts 36.
    out = B.sympoly([(68, 3), (56, 16), (40, 30), (24, 34), (-50, 34), (-60, 30), (-66, 22), (-66, 0)])
    hull = B.poly2d(m, out)
    tr = B.terraces(m, hull, [(0, 6), (2, 10), (4, 13)], 0, seams=0)
    x, y = m.xy()
    deck = B.colmask(m, tr[2], 13)
    m.paint_top(deck, NAVY2)
    m.paint_top(deck & (H.grid_mod(m, "x", 8) | H.grid_mod(m, "y", 11)), NAVY)
    B.scale_plates(m, tr[1] & ~tr[2], -62, 56, pitch=8)
    # central armoured spine
    spine = B.poly2d(m, B.sympoly([(58, 2), (44, 8), (30, 11), (-54, 11), (-60, 8), (-60, 0)]))
    st = B.terraces(m, spine, [(0, 17), (3, 20), (6, 22)], 13, under=None, seams=6)
    m.paint_top(B.colmask(m, H.ring(st[1]), 20) & ~H.grid_mod(m, "x", 5), "white2")
    # --- launch bays: two wide tubes per side, open at the bow -----------
    for s in (1, -1):
        for k, (ya, yb, xa, xb) in enumerate(((14, 21, -46, 42), (24, 31, -50, 22))):
            B.launch_bay(m, xa, xb, *sym(s, ya, yb), 13, depth=4, drone_len=10, drones=4 - k, pitch=17)
            x, y = m.xy()
            mouth = rect(m, xb - 1, xb + 30, *sym(s, ya, yb)) & hull
            K.cut_above(m, mouth, 9)
            m.paint_top(mouth & (m.heights() == 9), "dark")
            m.paint_top(mouth & (m.heights() == 9) & (np.abs(np.abs(y) - (ya + yb) / 2.0) < 0.6), "teal_glow_dim")
            m.paint_top(mouth & (m.heights() == 9) & H.ring(mouth), "teal_glow")
        for xx in np.arange(-48, 24, 6):
            K.paint(m, xx + 0.5, 32.5 * s, "teal_glow")
    # --- turrets ----------------------------------------------------------------
    for (tx, tz) in ((40, 20), (-40, 22)):
        t = B.turret_corv(m, tx, 0, tz, r=3.4, barrel=6, angle=0.0 if tx > 0 else np.pi)
        m.anchor("muzzle", *t)
    for s in (1, -1):
        t = gun(m, 56, 68, 8 * s, 6)
        m.anchor("muzzle", t, 8 * s)
    # --- command island on a starboard sponson --------------------------------
    isl = B.poly2d(m, [(14, -30), (14, -41), (-22, -41), (-28, -36), (-28, -30)])
    B.layers(m, isl, 2, 13, NAVY)
    B.layers(m, isl & (x > -20) & (x < 8), 13, 22, NAVY)
    m.paint_top(H.ring(isl), GOLD2)
    H.armour(m, -18, 8, -40, -30, 13, 22, mat=NAVY, trim=GOLD2, under=None)
    B.walls_corv(m, -18, 8, 22, gold_row=19, lit_row=16, seams=3, seed=31, sides=(-1,))
    B.bridge_corv(m, -14, 10, -39, -31, 22, 26, glass_rows=1, seed=33, nose_cut=2)
    H.armour(m, -10, 0, -38, -32, 26, 28, mat=NAVY2, trim=GOLD, under=None)
    mast(m, -6.5, -35.5, 28, 7, "lamp_white", ((2, 2), (5, 1)), mat=GOLD2)
    mast(m, -2.5, -33.5, 28, 4, "lamp_red", ((2, 1),))
    K.dish(m, 4.5, -35.0, 26, r=2.0, mat="white2")
    t = B.turret_corv(m, -23, -35.5, 13, r=2.6, barrel=5, angle=-np.pi * 0.75)
    m.anchor("muzzle", *t)
    m.anchor("seat", 6, -35)
    # port side: angled landing strip marks on the deck
    x, y = m.xy()
    # stern recovery pads (gold rings, teal centre) either side of the spine
    x, y = m.xy()
    for s in (1, -1):
        for px_ in (-57,):
            rr = np.hypot(x - px_, y - 20 * s)
            m.paint_top((rr < 5.5) & (rr >= 4.5) & (m.heights() == 13), GOLD2)
            m.paint_top((rr < 3.5) & (rr >= 2.6) & (m.heights() == 13), "white2")
            m.paint_top((rr < 1.2) & (m.heights() == 13), "teal_glow")
            for a in range(4):
                K.paint(m, px_ + 5 * np.cos(a * np.pi / 2), 20 * s + 5 * np.sin(a * np.pi / 2), "lamp_amber")
    # spine detail
    for xx in (-30, -10, 10):
        B.plate(m, xx, xx + 12, -4, 4, mat=NAVY2, trim=GOLD2)
    K.vent(m, -54, -3, -36, 3, slat=NAVY2, gap="dark", axis="x")
    B.gold_chevron(m, 56, 6, 10)
    m.paint_top(B.colmask(m, rect(m, 20, 30, 4, 9), 20), "orange")
    m.paint_top(B.colmask(m, rect(m, 20, 30, 4, 9), 20) & H.grid_mod(m, "x", 3), "orange2")
    # --- engines ---------------------------------------------------------------
    B.bells_corv(m, -71, [(0, 7, 4.0), (10, 6, 3.6), (-10, 6, 3.6), (21, 5, 3.0), (-21, 5, 3.0), (0, 16, 3.4, 1)], length=6)
    B.walls_corv(m, -66, 68, 13, gold_row=4, lit_row=8, seams=6, seed=37)
    B.walls_corv(m, -66, 68, 13, lit_row=11, seams=6, seed=38, only=(NAVY2,))
    dx = B.door_hatch(m, -40, -36, 1, 2, 5)
    m.anchor("door", dx, 34.5)
    m.anchor("tractor", 0, 0)
    B.nav_lamps(m, 24.5, 33.5, -64.5, 0)
    cargo_points(m, [(-50, 38), (-50, -38), (30, 38), (30, -38), (-10, 40), (-10, -42)])
    return m


# =============================================================== wraith


def wraith():
    m = V.Model(110, 60, 22)
    # Heights: faceted manta wing 2..6, fuselage ridge 13, canopy 16,
    # mining prongs 8, recessed engines in the flat stern.
    wing = B.poly2d(m, B.sympoly([(36, 0.5), (24, 8), (6, 18), (-14, 29), (-26, 29), (-30, 22),
                                  (-38, 24), (-44, 16), (-46, 9), (-46, 0)]))
    B.facets(m, wing, [(6.0, 0, -0.13), (6.0, -0.22, 0, 14), (6.0, 0.14, 0, -30)], 0)
    fus = B.poly2d(m, B.sympoly([(42, 0.5), (34, 4.5), (10, 8.5), (-20, 9.5), (-46, 7.5), (-46, 0)]))
    B.facets(m, fus, [(13.0, 0, -0.75), (13.0, -0.4, 0, 16), (13.0, 0.18, 0, -24), (10.5, 0, -0.35)], 0)
    x, y = m.xy()
    # --- mining prongs with violet emitter crystals ------------------------
    for s in (1, -1):
        pr = B.poly2d(m, B.mir([(54, 7.5), (52, 10.5), (36, 13), (14, 15), (16, 8.5), (38, 6.0)], s))
        B.facets(m, pr, [(15.0, 0, -0.7), (1.0, 0, 0.7), (8.0, -0.25, 0, 40)], 0, zmax=8)
        x, y = m.xy()
        B.seam_line(m, [(17, 10.6 * s), (36, 10.0 * s), (51, 9.0 * s)])
        # crystal emitter at the tip
        for (cx, cz, mat) in ((52.5, 3, VIO), (53.5, 3, SEAM), (52.5, 4, SEAM), (51.5, 3, VIO), (52.5, 2, VIO)):
            K.v(m, cx, 9.0 * s, cz, mat)
        K.v(m, 53.5, 8.5 * s, 4, SEAM)
        m.anchor("muzzle", 54, 9.0 * s)
        # small ore hold hatches on the wings
        B.flush_hatch(m, -16, -6, *sym(s, 12, 17))
        # leading-edge glow seam (thin) and trailing creases
        B.seam_line(m, [(20, 9.6 * s), (5, 17.0 * s), (-13, 27.0 * s)])
        B.seam_line(m, [(-25, 27.5 * s), (-29, 21.0 * s)], mat=VIO)
        B.seam_line(m, [(-37, 22.5 * s), (-43, 15.5 * s)], mat=VIO)
        # recessed sensor slit on the wing root
        B.seam_line(m, [(-2, 11.5 * s), (4, 11.0 * s)], mat=BLK2)
    # nose emitter between the prongs (recessed)
    B.layers(m, B.poly2d(m, [(46, 1.5), (46, -1.5), (40, -2.5), (40, 2.5)]), 2, 6, BLK2)
    for zz in (3, 4):
        K.v(m, 45.5, 0.5, zz, VIO)
        K.v(m, 45.5, -0.5, zz, VIO)
    K.v(m, 46.5, 0.5, 4, SEAM)
    K.v(m, 46.5, -0.5, 4, SEAM)
    m.anchor("muzzle", 47, 0)
    # spine seam and fuselage chines
    B.seam_line(m, [(-40, 0.5), (12, 0.5)])
    for s in (1, -1):
        # dim panel lines breaking up the wing
        B.seam_line(m, [(-34, 21.0 * s), (-24, 14.0 * s), (-4, 13.5 * s)], mat=BLK2)
        B.seam_line(m, [(-40, 12.0 * s), (-30, 11.0 * s)], mat=VIO)
    # --- faceted canopy -----------------------------------------------------
    B.umbra_canopy(m, B.sympoly([(33, 0.5), (28, 4.5), (17, 5), (14, 0.5)]), 9,
                   [(16.5, 0, -0.6), (16.5, -0.45, 0, 25), (16.5, 0.6, 0, 19)])
    K.paint(m, 24.5, 0.5, "dark")
    K.paint(m, 24.5, -0.5, "dark")
    m.anchor("seat", 24.5, 0)
    # dorsal heat-sink louvres and an orange repaint fleck
    K.vent(m, -36, -3, -26, 3, slat=BLK, gap=BLK2, axis="x")
    m.paint_top(rect(m, -22, -17, 25, 27), "orange")
    # --- recessed quiet engines in the flat stern --------------------------
    for (yy, zc, w, hg) in ((2.5, 4.0, 3, 3), (-2.5, 4.0, 3, 3), (6.5, 2.5, 3, 2), (-6.5, 2.5, 3, 2)):
        B.quiet_engine(m, -46, yy, zc, w, hg, depth=4)
    B.umbra_walls(m, -46, 54, seam_row=1, seams=8)
    # door: flush hatch on the port flank behind the canopy
    B.flush_hatch(m, 4, 10, 6, 8.5, hot=False)
    m.anchor("door", 7, 9)
    m.anchor("tractor", 0, 0)
    B.nav_lamps(m, -20.5, 28.5, -45.5, 0)
    cargo_points(m, [(-11, 15), (-11, -15), (-28, 20), (-28, -20), (6, 14), (6, -14)])
    return m


# =========================================================== ghostrunner


def ghostrunner():
    m = V.Model(96, 48, 20)
    # Heights: chine wing 2..5, body ridge 12, slit canopy 14, V-tail 17,
    # shrouded engines under a stern hood.
    # forward-swept wings, small canards and tail planes on a long chined body
    wing = np.zeros((m.sx, m.sy), bool)
    for s in (1, -1):
        wing |= B.poly2d(m, B.mir([(-6, 6), (6, 21), (5, 23), (-1, 23), (-28, 6)], s))
        wing |= B.poly2d(m, B.mir([(32, 3), (25, 10), (22, 10), (21, 3)], s))
        wing |= B.poly2d(m, B.mir([(-32, 6), (-42, 14), (-45, 14), (-44, 6)], s))
    wing |= B.poly2d(m, B.sympoly([(47, 0.5), (36, 4.5), (14, 7.5), (-20, 8.5), (-44, 7), (-44, 0)]))
    B.facets(m, wing, [(5.0, 0, -0.1), (5.0, 0.1, 0, -6, True), (5.0, -0.16, 0, 24)], 0)
    body = B.poly2d(m, B.sympoly([(45, 0.5), (36, 3.5), (14, 6.5), (-20, 7.5), (-44, 6), (-44, 0)]))
    B.facets(m, body, [(12.0, 0, -0.95), (12.0, -0.3, 0, 12), (12.0, 0.12, 0, -30), (9.0, 0, -0.4)], 0)
    x, y = m.xy()
    # --- slit canopy, far forward ----------------------------------------------
    B.umbra_canopy(m, B.sympoly([(31, 0.5), (27, 3.5), (15, 4), (13, 0.5)]), 9,
                   [(14.5, 0, -0.8), (14.5, -0.5, 0, 24), (14.5, 0.6, 0, 17)])
    K.paint(m, 22.5, 0.5, "dark")
    K.paint(m, 22.5, -0.5, "dark")
    m.anchor("seat", 22.5, 0)
    # --- hidden hold: flush dorsal panel, outlined only in matte black2 ----
    hold = rect(m, -22, -2, -4.5, 4.5)
    m.paint_top(hold, BLK)
    m.paint_top(H.ring(hold), BLK2)
    for (hx_, hy_) in ((-21.5, 4.0), (-2.5, -4.0)):
        K.paint(m, hx_, hy_, VIO)          # concealed latches
    K.paint(m, -12.5, 0.5, BLK2)
    # false skin panels around it so the hold doesn't stand out
    for xa in (-30, 4):
        m.paint_top(H.ring(rect(m, xa, xa + 8, -3.5, 3.5)), BLK2)
    for s in (1, -1):
        # chine glow seam along the body / wing join (thin, broken)
        B.seam_line(m, [(-6.5, 7.5 * s), (4.5, 20.5 * s)])          # wing leading edge
        B.seam_line(m, [(30.5, 4.0 * s), (25.0, 9.0 * s)])         # canard
        B.seam_line(m, [(-26, 8.0 * s), (-2, 20.0 * s)], mat=VIO)
        B.seam_line(m, [(-33, 7.5 * s), (-42, 13.0 * s)], mat=VIO)
        # concealed chine guns: tiny dark ports with violet tips
        for xx in np.arange(26.5, 33, 1):
            K.v(m, xx, 6.0 * s, 2, "dark")
        K.v(m, 32.5, 6.0 * s, 2, SEAM)
        m.anchor("muzzle", 33, 6.0 * s)
        # --- canted V-tail fins ------------------------------------------
        for k in range(9):
            z = 7 + k
            yy = 5.0 + k * 0.75
            xa, xb = -44 + k * 1.2, -28 - k * 0.8
            blk(m, xa, xb, *sym(s, yy, yy + 2), z, z + 1, BLK if k % 3 else BLK2)
        for k in range(9):
            K.v(m, -43.5 + k * 1.2, (5.5 + k * 0.75) * s, 7 + k, SEAM if k > 2 else VIO)
        blk(m, -34, -30, *sym(s, 11, 13), 15, 16, BLK2)
        # wing-tip edges
        B.seam_line(m, [(-0.5, 22.5 * s), (4.5, 22.5 * s)], mat=VIO)
    # repaint accent: a small stripe on the starboard fin root
    m.paint_top(rect(m, -3, 1, -19, -17), "orange")
    m.paint_top(rect(m, -3, 1, -19, -17) & H.grid_mod(m, "x", 2), "orange2")
    B.seam_line(m, [(-6, 0.5), (40, 0.5)], mat=VIO)
    # --- quiet engines under a stern hood --------------------------------------
    for yy in (3.0, -3.0):
        B.quiet_engine(m, -44, yy, 4.0, 4, 3, depth=6)
    B.layers(m, rect(m, -47, -44, -6, 6), 6, 8, BLK)
    m.paint_top(H.ring(rect(m, -47, -44, -6, 6)) & (x < -46), BLK2)
    B.seam_line(m, [(-46.5, 5.5), (-46.5, -5.5)], mat=VIO)
    B.umbra_walls(m, -44, 46, seam_row=1, seams=6)
    B.flush_hatch(m, 2, 8, 4.5, 7, hot=False)
    m.anchor("door", 5, 7)
    m.anchor("tractor", -6, 0)
    B.nav_lamps(m, 1.5, 22.5, -44.5, 0)
    cargo_points(m, [(-12, 3), (-12, -3), (-18, 3), (-18, -3), (-6, 3), (-6, -3)])
    return m


MODELS = {
    "vx_ship_pilgrim": pilgrim,
    "vx_ship_tender": tender,
    "vx_ship_monarch": monarch,
    "vx_ship_wraith": wraith,
    "vx_ship_ghostrunner": ghostrunner,
}

SCALE = {
    "vx_ship_pilgrim": 0.18,
    "vx_ship_tender": 0.45,
    "vx_ship_monarch": 0.72,
    "vx_ship_wraith": 0.27,
    "vx_ship_ghostrunner": 0.27,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        assert m.sx * (m.sz + 1) <= 16384 and m.sz <= 44, n
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-20s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
