"""WarTech Arms ship line (v0.24 brand rework, see BRANDS.md): Kestrel,
Hound, Halberd and the WarTech x Corvane collabs Harrow and Paragon. Run
from the repo root:

    python3 art/voxel/pipeline/brand_wartech.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
WarTech language: low, sharp angular wedges, layered bevelled gunmetal
armour, panel lines, red kill stripes, visible gun hardpoints and turrets.
Corvane collabs add navy plates, gold trim, teal bay lights, drone cradles
and a command bridge. orange / orange2 (player repaint) only on one or two
small accent panels per ship.

  vx_ship_kestrel   small fighter         90 vox @ 0.18 m
  vx_ship_hound     small bounty hunter   78 vox @ 0.18 m
  vx_ship_halberd   M gunship + turret   110 vox @ 0.27 m
  vx_ship_harrow    L dropship           100 vox @ 0.45 m
  vx_ship_paragon   L flagship           144 vox @ 0.45 m

Anchors (game px): muzzle (weapon tips), engine (one per bell, rear face),
lights (red port, green starboard, white tail), tractor, cargo (6), seat
(pilot seat in the cockpit) and door (boarding hatch or ramp foot).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
import kit_hulls_t13 as T  # noqa: E402
import brand_wartech_kit as W  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from brand_wartech_kit import HULL, HULL2, RED, RED2, sym, mir, cut_to, wedge  # noqa: E402


def lead_edge(m, mask, p0, p1, s, width, mat):
    """Paint a band `width` deep behind the leading edge p0 -> p1 (+y
    coords, mirrored by s) of a wing mask. Returns the band mask."""
    x, y = m.xy()
    ay = y * s
    (x0, y0), (x1, y1) = p0, p1
    xe = x0 + (ay - y0) * (x1 - x0) / (y1 - y0)
    band = mask & (x > xe - width)
    m.paint_top(band, mat)
    return band, xe


# ------------------------------------------------------------- kestrel


def kestrel():
    m = V.Model(90, 56, 24)
    # Heights: keel 3, fuselage 9 (chined), spine 12, canopy ~15,
    # wings 2..5, strakes 3..6, gun pods 7, twin canted fins 22.
    m.polygon([(-38, -6), (14, -6), (34, -2.5), (40, 0), (34, 2.5), (14, 6), (-38, 6)], 0, 2.9, "gunmetal2")
    fus = wedge(m, [(-41, -9), (4, -9), (22, -6), (44, -1), (44, 1), (22, 6), (4, 9), (-41, 9)], 1, 10, bevel=2)
    x, y = m.xy()
    hm = np.minimum(10.0 - np.maximum(np.abs(y) - 4, 0) * 0.75, np.where(x > 14, 10.0 - (x - 14) * 0.24, 99))
    cut_to(m, hm, fus)
    m.carve(((np.abs(y) > 7.5) & fus)[:, :, None] & (np.arange(m.sz) < 2)[None, None, :])
    W.lines(m, fus, "x", 6)
    W.marks(m, fus & (np.abs(y) > 3), seed=1, density=0.03)
    # --- LERX strakes running from the canopy into the wing roots ---------
    for s in (1, -1):
        st = wedge(m, mir([(26, 5), (8, 12.5), (-2, 12.5), (-2, 5)], s), 3, 7, bevel=1)
        m.paint_top(st & (x > 2) & (np.abs(y) > 8) & (np.abs(y) < 9.5), RED2)
    # --- cranked delta wings: dark leading edge, red kill band -------------
    for s in (1, -1):
        p = [(6, 11), (-20, 24), (-24, 27), (-33, 27), (-36, 9)]
        wm = wedge(m, mir(p, s), 2, 5, bevel=1)
        W.lines(m, wm, "x", 5)
        lead_edge(m, wm, (6, 11), (-20, 24), s, 2.2, HULL2)
        _, xe = lead_edge(m, wm, (6, 11), (-20, 24), s, 0, HULL)
        kb = wm & (x > xe - 5.5) & (x < xe - 3.5) & (np.abs(y) < 23)
        m.paint_top(kb, RED)
        m.paint_top(kb & H.grid_mod(m, "x", 7), RED2)
        m.paint_top(wm & (x < -34.5), "gunmetal2")                    # trailing flap line
        m.paint_top(wm & (x < -28) & (np.abs(y * s - 18) < 0.5), "gunmetal2")
        m.paint_top(wm & (x < -28) & (np.abs(y * s - 12) < 0.5), "gunmetal2")
        # wingtip missile rail
        blk(m, -32, -12, *sym(s, 25, 28), 1, 5, "gunmetal2")
        for yy in (25.5, 27.5):
            for xx in np.arange(-29.5, -13, 1):
                K.v(m, xx, yy * s, 5, "steel2")
            K.v(m, -13.5, yy * s, 5, RED)
            K.v(m, -14.5, yy * s, 5, "white2")
            K.v(m, -29.5, yy * s, 5, "dark")
        # under-wing cannon pod: armoured fairing and a long barrel
        W.plate(m, -16, 6, *sym(s, 13, 18), 1, 7, under=None, trim="steel2")
        m.paint_top(rect(m, -14, 2, *sym(s, 14, 17)) & H.grid_mod(m, "x", 2), "dark")
        m.paint_top(rect(m, -16, -12, *sym(s, 13, 18)), "gunmetal2")
        t = W.gun(m, 4, 36, 15.5 * s, 4.5, r=1.2, shroud=8, rings=4)
        m.anchor("muzzle", t + 0.5, 15.5 * s)
        # shoulder intakes behind the canopy
        W.plate(m, -12, 7, *sym(s, 4, 8.5), 7, 11, under=None, trim="steel2")
        mouth = rect(m, 4, 7, *sym(s, 4.5, 8))
        K.cut_above(m, mouth, 8)
        m.paint_top(mouth, "dark")
        m.paint_top(rect(m, -11, 3, *sym(s, 5, 7.5)) & H.grid_mod(m, "x", 3), HULL2)
    # --- spine with the kill stripe -----------------------------------------
    W.plate(m, -38, 3, -3, 3, 9, 12, under=None)
    sp = rect(m, -36, 2, -1, 1)
    m.paint_top(sp, RED)
    m.paint_top(sp & H.grid_mod(m, "x", 5), RED2)
    K.vent(m, -24, 1.5, -14, 2.5, slat="gunmetal2")
    K.vent(m, -24, -2.5, -14, -1.5, slat="gunmetal2")
    H.mast(m, -33.5, 0, 12, 3, lamp="lamp_red", bars=((1, 1),), mat="gunmetal2")
    # --- canopy -----------------------------------------------------------
    W.canopy(m, 18, 0, 9, 12.5, 7.0, 7.0, bows=(13, 21), glint_seed=3)
    m.anchor("seat", 17, 0)
    for xx in (8.5, 10.5, 12.5, 14.5):                              # kill tally
        K.paint(m, xx, 8.0, RED)
    K.paint(m, 43.5, 0, "dark")
    K.paint(m, 41.5, 0, "lamp_red")
    for s in (1, -1):
        for xx in (31.5, 32.5, 33.5):
            K.paint(m, xx, 2.5 * s, "dark")
    # --- twin canted tail fins, orange repaint caps ------------------------
    for s in (1, -1):
        W.fin(m, -42, -24, 5.5, s, 7, 14, rake=0.85, cant=0.25, thick=2, band=16,
              cap_aft=(-37, "orange"))
    # --- engines ----------------------------------------------------------
    W.plate(m, -42, -34, -10, 10, 1, 9, under=None, trim="steel2")
    K.vent(m, -42, 3, -36, 8, slat=HULL2)
    K.vent(m, -42, -8, -36, -3, slat=HULL2)
    W.bank(m, -45, [(5.0, 5.0, 4.2), (-5.0, 5.0, 4.2)], length=6)
    W.walls(m, -44, 44, 10, seams=5, stripe=6, only=(HULL,), seed=5)
    W.wall_marks(m, -40, 30, seed=6)
    m.anchor("tractor", 0, 0)
    T.nav_lamps(m, -27.5, 26.5, -41.5, 0)
    m.anchor("door", 6, 9.5)
    T.cargo_points(m, [(-6, 18), (-6, -18), (10, 15), (10, -15), (-24, 16), (-24, -16)])
    return m


def lines(m, mask, axis, period):
    W.lines(m, mask, axis, period)


# --------------------------------------------------------------- hound


def hound():
    m = V.Model(78, 54, 28)
    # Heights: keel 2, pod 11, brig 14, canopy ~16, booms r 4.2 at z 6,
    # wings 4..7, tracking dish on a pylon to ~20, boom fins 17.
    pod = wedge(m, [(-30, -8), (12, -8), (26, -6), (37, -2.5), (37, 2.5), (26, 6), (12, 8), (-30, 8)], 1, 11, bevel=2)
    m.polygon([(-28, -6), (24, -6), (34, -2), (34, 2), (24, 6), (-28, 6)], 0, 1.9, "gunmetal2")
    x, y = m.xy()
    hm = np.minimum(11.0 - np.maximum(np.abs(y) - 4.5, 0) * 0.9, np.where(x > 20, 11.0 - (x - 20) * 0.38, 99))
    cut_to(m, hm, pod)
    W.lines(m, pod, "x", 5)
    W.marks(m, pod & (np.abs(y) > 3), seed=11, density=0.04)
    # hunter chevrons on the snout
    sn = pod & (x > 27) & (x < 35)
    i = np.floor(x + m.cx) - np.floor(np.abs(y)) * 1.0
    m.paint_top(sn & (np.mod(i, 4) < 1.5), RED)
    # --- chin gun pack: twin light guns ---------------------------------
    blk(m, 14, 30, -5, 5, 0, 4, "gunmetal2")
    m.paint_top(rect(m, 14, 30, -5, 5) & H.grid_mod(m, "x", 3), "dark")
    for s in (1, -1):
        t = W.gun(m, 22, 39, 3 * s, 2.5, r=0.8, shroud=5, rings=3)
        m.anchor("muzzle", t - 0.5, 3 * s)
        K.paint(m, 33.5, 4.5 * s, "lamp_white")                     # searchlights
    # --- wings and booms ------------------------------------------------
    for s in (1, -1):
        wm = wedge(m, mir([(8, 7), (-2, 21), (-18, 21), (-24, 7)], s), 3, 7, bevel=1)
        W.lines(m, wm, "y", 4)
        m.paint_top(wm & (np.abs(y) > 9) & (np.abs(y) < 11) & (x > -16) & (x < 2), RED2)
        win = wedge(m, mir([(-6, 20), (6, 26), (2, 27), (-14, 21)], s), 4, 6, bevel=1)
        m.paint_top(win & (np.abs(y) > 25), "gunmetal2")
        yb = 16.5 * s
        m.cylinder((-34, yb, 6), 4.4, 46, "x", HULL)
        m.cylinder((-20, yb, 6), 4.8, 1.0, "x", HULL2)
        m.cylinder((-8, yb, 6), 4.8, 1.0, "x", "gunmetal2")
        m.cylinder((12, yb, 6), 4.4, 4, "x", HULL2, r2=3.4)            # intake lip
        m.cylinder((15, yb, 6), 3.0, 1.0, "x", "dark")
        K.v(m, 15.5, yb, 6, "gunmetal")
        bt = rect(m, -33, 12, yb - 2.5, yb + 2.5)
        # tiger stripes and an orange repaint panel on the boom top
        i = np.floor(x + m.cx) + np.floor(y + m.cy) * s
        m.paint_top(bt & (x > -18) & (x < -6) & (np.mod(i, 5) < 1.5), RED)
        m.paint_top(bt & (x > 2) & (x < 9) & (np.abs(y - yb) < 1.5), "orange")
        m.paint_top(bt & (x > 2) & (x < 9) & (np.abs(y - yb) < 1.5) & H.grid_mod(m, "x", 3), "orange2")
        m.paint_top(bt & (x > -32) & (x < -22) & H.grid_mod(m, "x", 2), "gunmetal2")
        K.paint(m, 10.5, yb, "lamp_white")
        # canted boom fin
        W.fin(m, -36, -22, abs(yb) - 1, s, 9, 8, rake=0.7, cant=0.3, thick=2, cap=HULL2)
    # --- canopy --------------------------------------------------------
    W.canopy(m, 18, 0, 10, 11, 6.5, 5.6, bows=(14, 21), glint_seed=7)
    m.anchor("seat", 17, 0)
    # --- tracking dish on a dorsal pylon ----------------------------------
    W.plate(m, -10, 4, -5, 5, 10, 13, under=None)
    K.vent(m, -8, -3, -4, 3, slat=HULL2)
    W.tracking_dish(m, -1, 0, 18, r=7.0, tilt=40, base_z=13)
    # --- brig module (prisoner cell) -------------------------------------
    W.plate(m, -28, -12, -5.5, 5.5, 10, 14, under=None)
    brig = rect(m, -26, -14, -3.5, 3.5)
    m.paint_top(brig, "gunmetal2")
    m.paint_top(brig & H.grid_mod(m, "x", 2), RED2)
    m.paint_top(H.ring(brig), "dark")
    K.paint(m, -13.5, 4.5, "lamp_red")
    K.paint(m, -13.5, -4.5, "lamp_red")
    # --- engines -------------------------------------------------------
    W.plate(m, -33, -26, -7, 7, 1, 11, under=None)
    W.bank(m, -39, [(16.5, 6, 4.2), (-16.5, 6, 4.2), (0, 6, 3.0)], length=5)
    W.walls(m, -30, 38, 11, seams=4, stripe=7, only=(HULL,), seed=12)
    W.walls(m, -36, 16, 10, seams=6, stripe=None, low=2, only=(HULL,), seed=13, band=False)
    W.wall_marks(m, -28, 30, seed=14)
    m.anchor("tractor", 0, 0)
    T.nav_lamps(m, 1.5, 25.0, -29.5, 0)
    m.anchor("door", 6, 8.5)
    T.cargo_points(m, [(-6, 12), (-6, -12), (6, 22), (6, -22), (-26, 12), (-26, -12)])
    return m


# ------------------------------------------------------------- halberd


def halberd():
    m = V.Model(110, 72, 34)
    # Heights: keel 3, hull 14 (chined), upper deck 17, cockpit 17,
    # axe blades 4..10 with missile racks to 13, cannon pods 11,
    # dorsal turret ring 17 -> housing 22 + gunner bubble, stab fins 15.
    m.polygon([(-48, -9), (28, -8), (46, -3), (50, 0), (46, 3), (28, 8), (-48, 9)], 0, 2.9, "gunmetal2")
    hull = wedge(m, [(-52, -13), (14, -13), (34, -9), (54, -2), (54, 2), (34, 9), (14, 13), (-52, 13)], 1, 14, bevel=2)
    x, y = m.xy()
    hm = np.minimum(14.0 - np.maximum(np.abs(y) - 8, 0) * 0.8, np.where(x > 32, 14.0 - (x - 32) * 0.36, 99))
    cut_to(m, hm, hull)
    m.carve(((np.abs(y) > 11) & hull)[:, :, None] & (np.arange(m.sz) < 3)[None, None, :])
    W.lines(m, hull, "x", 7)
    W.marks(m, hull & (np.abs(y) > 4), seed=21, density=0.035)
    # --- layered upper armour deck --------------------------------------
    deck = wedge(m, [(-46, -9), (8, -9), (24, -7), (30, -5), (30, 5), (24, 7), (8, 9), (-46, 9)], 13, 17, bevel=1,
                 trim="steel2")
    W.lines(m, deck, "x", 6, mat="gunmetal2")
    for s in (1, -1):
        m.paint_top(deck & (np.abs(y - 6.5 * s) < 0.6) & (x > -40) & (x < 22), RED)
    W.marks(m, deck & (np.abs(y) < 5), seed=22, density=0.05)
    K.vent(m, -40, -4, -30, 4, slat="gunmetal2")
    # --- armoured cockpit with a sloped, framed windscreen ---------------
    ck = wedge(m, [(26, -6.5), (38, -6.5), (49, -2.5), (49, 2.5), (38, 6.5), (26, 6.5)], 1, 18, bevel=1)
    cut_to(m, np.where(x > 34, 18.0 - (x - 34) * 0.75, 99), ck)
    gl = ck & (x > 34) & (x < 47.5) & (np.abs(y) < 5.5)
    m.paint_top(gl, "glass")
    m.paint_top(gl & ((np.abs(y) < 0.6) | (np.abs(x - 40.5) < 0.5) | (np.abs(np.abs(y) - 3.5) < 0.5) & (x > 44)), HULL2)
    rng = np.random.default_rng(23)
    for (i, j) in zip(*np.nonzero(gl)):
        if rng.random() < 0.08:
            K.paint(m, i + 0.5 - m.cx, j + 0.5 - m.cy, "engine_dim")
    H.walls(m, 33, 46, lambda xx, z: "glass" if 11 <= z <= 13 and int(np.floor(xx)) % 4 else None, only=(HULL, HULL2))
    m.anchor("seat", 38, 0)
    m.paint_top(ck & (x < 33) & (x > 27) & (np.abs(y) < 4) & H.grid_mod(m, "x", 2), "gunmetal2")
    for s in (1, -1):
        K.paint(m, 51.5, 1.5 * s, "lamp_white")
    K.paint(m, 53.5, 0, "dark")
    # --- axe blades with heavy cannon pods and missile racks -------------
    for s in (1, -1):
        p = [(30, 12), (20, 31), (6, 33), (-2, 28), (-10, 12)]
        bm = wedge(m, mir(p, s), 4, 10, bevel=2)
        W.lines(m, bm, "y", 5)
        lead_edge(m, bm, (30, 12), (20, 31), s, 2.5, HULL2)
        _, xe = lead_edge(m, bm, (30, 12), (20, 31), s, 0, HULL)
        kb = bm & (x > xe - 6.5) & (x < xe - 4.5) & (np.abs(y) < 26)
        m.paint_top(kb, RED)
        m.paint_top(kb & H.grid_mod(m, "y", 6), RED2)
        W.missile_rack(m, 0, 14, *sym(s, 16, 24), 10)
        m.paint_top(bm & (x < -2) & (np.abs(y) > 14) & (np.abs(y) < 24) & H.grid_mod(m, "y", 2), "gunmetal2")
        # cannon pod at the blade tip
        W.plate(m, -6, 22, *sym(s, 26, 34), 2, 12, under=None, trim="steel2")
        pod = rect(m, -6, 22, *sym(s, 26, 34))
        m.paint_top(pod & (x < 4) & (x > -4) & H.grid_mod(m, "x", 2), "dark")
        m.paint_top(pod & (x > 8) & (x < 18) & (np.abs(np.abs(y) - 30) < 1.5), "gunmetal2")
        K.paint(m, 20.5, 32.5 * s, "lamp_red_dim")
        t = W.gun(m, 18, 52, 30 * s, 7, r=1.6, shroud=8, rings=4)
        m.anchor("muzzle", t + 0.5, 30 * s)
        # tail stabilisers with endplate fins
        st = wedge(m, mir([(-34, 12), (-44, 25), (-52, 25), (-52, 12)], s), 6, 9, bevel=1)
        W.lines(m, st, "x", 4)
        for xx in range(-52, -42):
            xc = xx + 0.5
            for z in range(3, 15 - max(0, int((-44 - xc) * 0.6))):
                K.v(m, xc, 25.5 * s, z, HULL)
            K.v(m, xc, 25.5 * s, 14 - max(0, int((-44 - xc) * 0.6)), "steel2")
        # side boarding hatch / armour skirt panels
    # --- dorsal turret with the gunner bubble (optional second seat) -----
    tips = W.turret(m, -10, 0, 17, w=15, l=16, h=4, barrel=20, gap=2.2, r=0.9, glass=True, accent="orange", barbette=2)
    for t in tips[:1]:
        m.anchor("muzzle", t[0], 0)
    H.mast(m, -26.5, 4.5, 17, 5, lamp="lamp_red", bars=((2, 2),), mat="gunmetal2")
    H.mast(m, -26.5, -4.5, 17, 3, lamp="lamp_white", bars=(), mat="gunmetal2")
    # --- engine block: four bells in two rows ------------------------------
    W.plate(m, -52, -42, -15, 15, 1, 18, under=None, trim="steel2")
    K.vent(m, -50, 3, -44, 13, slat=HULL2)
    K.vent(m, -50, -13, -44, -3, slat=HULL2)
    W.bank(m, -55, [(7.5, 5.5, 3.8), (-7.5, 5.5, 3.8), (7.5, 13, 3.6), (-7.5, 13, 3.6)], length=5)
    W.walls(m, -52, 54, 14, seams=6, stripe=8, lit=11, only=(HULL,), seed=24)
    W.walls(m, -46, 30, 17, seams=4, stripe=None, low=13, only=(HULL,), seed=25, band=False)
    W.wall_marks(m, -44, 30, seed=26, z0=3)
    # boarding hatch on the port flank
    H.walls(m, 4, 12, lambda xx, z: ("dark" if (xx < 5 or xx > 11 or z in (3, 11)) else ("gunmetal2" if z < 11 else None))
            if 3 <= z <= 11 else None, only=(HULL, HULL2, RED, "window", "window_dim", "engine_dim", "dark", "gunmetal2"), sides=(1,))
    H.walls(m, 6, 10, lambda xx, z: "lamp_amber" if z == 12 else None, only=(HULL, HULL2, RED), sides=(1,))
    m.anchor("door", 8, 13.5)
    m.anchor("tractor", 0, 0)
    T.nav_lamps(m, -48.5, 23.5, -47.5, 0)
    T.cargo_points(m, [(-20, 18), (-20, -18), (6, 22), (6, -22), (-38, 20), (-38, -20)])
    return m


# -------------------------------------------------------------- harrow


def harrow():
    m = V.Model(100, 66, 34)
    # L scale (0.45 m/vox): a pilot is 4 voxels. Heights: keel 3, crew bay
    # floor 4 (interior to 11), hull 16, navy armour deck 18, clamshell
    # leaf to ~25, dorsal turret 18 -> 23, nacelles r 5.5 at z 9.
    NAVY, NAVY2, GOLD, GOLD2 = "corv_navy", "corv_navy2", "corv_gold", "corv_gold2"
    m.polygon([(-40, -9), (30, -9), (44, -3), (44, 3), (30, 9), (-40, 9)], 0, 2.9, "gunmetal2")
    body = wedge(m, [(-40, -13), (22, -13), (36, -9.5), (48, -3), (48, 3), (36, 9.5), (22, 13), (-40, 13)], 1, 16, bevel=2)
    x, y = m.xy()
    hm = np.minimum(16.0 - np.maximum(np.abs(y) - 9, 0) * 0.9, np.where(x > 28, 16.0 - (x - 28) * 0.45, 99))
    cut_to(m, hm, body)
    m.carve(((np.abs(y) > 10.5) & body)[:, :, None] & (np.arange(m.sz) < 3)[None, None, :])
    W.lines(m, body, "x", 6)
    W.marks(m, body & (np.abs(y) > 3), seed=31, density=0.03)
    # --- layered armour deck: gunmetal centre plate, navy side plates ---
    deck = wedge(m, [(-20, -10), (18, -10), (26, -7), (26, 7), (18, 10), (-20, 10)], 15, 18, bevel=1, trim="steel2")
    W.lines(m, deck, "x", 5, mat="gunmetal2")
    for s in (1, -1):
        sp = wedge(m, mir([(-20, 7.5), (16, 7.5), (22, 6), (20, 10.5), (-20, 10.5)], s), 16, 19, mat=NAVY, trim=NAVY2, bevel=0)
        m.paint_top(sp & H.grid_mod(m, "x", 5), NAVY2)
        m.paint_top(H.ring(sp) & (y * s > 10) , GOLD)
    m.paint_top(deck & (np.abs(y) < 1.1) & (x < 2) & (x > -18), RED)
    m.paint_top(deck & (np.abs(y) < 1.1) & (x < 2) & (x > -18) & H.grid_mod(m, "x", 4), RED2)
    # --- crew bay: open rear roof, benches, teal floor lights --------------
    bay = rect(m, -41, 14, -9, 9)
    m.carve(bay[:, :, None] & ((np.arange(m.sz) >= 4) & (np.arange(m.sz) < 12))[None, None, :])
    open_roof = rect(m, -41, -22, -9, 9)
    K.cut_above(m, open_roof, 4)
    m.paint_top(open_roof, "deck")
    m.paint_top(open_roof & (H.grid_mod(m, "x", 3) | H.grid_mod(m, "y", 4)), "deck2")
    m.paint_top(open_roof & (np.abs(y) < 0.6) & H.grid_mod(m, "x", 2), "teal_glow_dim")
    for s in (1, -1):
        W.bench_row(m, -40, 12, 7.5 * s, 4, seat=RED, step=2)
        for xx in np.arange(-39.5, -26, 4):
            K.v(m, xx, 8.5 * s, 9, "teal_glow")                          # bay wall lights
    # rear frame: gold posts and a hazard sill on the bay mouth
    for s in (1, -1):
        blk(m, -41, -39, *sym(s, 9, 13), 1, 16, GOLD2)
        blk(m, -41, -39, *sym(s, 10, 12), 15, 16, GOLD)
    K.hazard(m, -40.5, -8.5, -39.5, 8.5, period=1)
    # open roof: armoured roll-cage ribs over the bay, gold hinge rail
    for xr in (-35, -28):
        blk(m, xr, xr + 1, -10, 10, 14, 16, HULL2)
        m.paint_top(rect(m, xr, xr + 1, -10, 10) & H.grid_mod(m, "y", 3), "steel2")
    blk(m, -22, -21, -10, 10, 15, 17, GOLD2)
    # troopers waiting on the deck (4 voxels tall at L scale)
    for (tx, ty) in ((-34.5, 3.5), (-26.5, -2.5), (-37.5, -4.5), (-30.5, 1.5)):
        for z, mat in ((4, "dark"), (5, "dark"), (6, HULL2), (7, "steel")):
            K.v(m, tx, ty, z, mat)
        K.v(m, tx + 1, ty, 6, HULL2)
    # --- deploy ramp ------------------------------------------------------
    for i in range(10):
        xc = -49.5 + i
        ztop = int(round(i * 0.35)) + 1
        blk(m, xc - 0.5, xc + 0.5, -8, 8, 0, ztop, "deck2")
    ramp = rect(m, -50, -40, -8, 8)
    m.paint_top(ramp & H.grid_mod(m, "x", 2), "deck")
    for s in (1, -1):
        m.paint_top(ramp & (np.abs(y - 7.5 * s) < 0.6), "hazard")
        m.paint_top(ramp & (np.abs(y - 7.5 * s) < 0.6) & H.grid_mod(m, "x", 2), "hazard_k")
        K.paint(m, -49.5, 6.5 * s, "teal_glow")
        # ramp hydraulic rams
        T.strut(m, (-47.5, 8.5 * s, 1), (-40.5, 8.5 * s, 6), 0.6, "pipe")
    m.anchor("door", -49, 0)
    # --- raised gunship-style cockpit with a stepped windscreen ----------
    ck = wedge(m, [(24, -6.5), (36, -6.5), (44, -3), (44, 3), (36, 6.5), (24, 6.5)], 1, 20, bevel=1, trim="steel2")
    cut_to(m, np.where(x > 34, 20.0 - (x - 34) * 0.9, 99), ck)
    gl = ck & (x > 33) & (x < 43) & (np.abs(y) < 3.6)
    m.paint_top(gl, "glass")
    m.paint_top(gl & ((np.abs(y) < 0.6) | (np.abs(x - 38.5) < 0.5)), HULL2)
    H.walls(m, 31, 42, lambda xx, z: "glass" if z in (15, 16) and int(np.floor(xx)) % 3 else None, only=(HULL, HULL2))
    m.paint_top(ck & (x < 31) & (x > 25) & (np.abs(y) < 4), NAVY)
    m.paint_top(ck & (x < 31) & (x > 25) & (np.abs(y) < 4) & H.ring(ck & (x < 31) & (x > 25) & (np.abs(y) < 4)), GOLD)
    m.anchor("seat", 37, 0)
    K.paint(m, 47.5, 0, "dark")
    for s in (1, -1):
        K.paint(m, 45.5, 2.5 * s, "lamp_white")
    # chin gun
    blk(m, 34, 44, -3, 3, 0, 4, "gunmetal2")
    m.cylinder((40, 0, 2.0), 2.6, 3.0, "x", HULL2)
    t = W.gun(m, 42, 50, 0, 2.0, r=0.9, shroud=2, rings=2)
    m.anchor("muzzle", t - 0.5, 0)
    # --- dorsal point-defence turret --------------------------------------
    tips = W.turret(m, 8, 0, 18, w=9, l=10, h=3, barrel=11, gap=1.5, r=0.7, glass=False)
    m.anchor("muzzle", tips[0][0], 0)
    H.mast(m, -6.5, 5.5, 18, 4, lamp="lamp_red", bars=((2, 1),), mat="gunmetal2")
    T.dish_big(m, -6.5, -5, 18, r=2.6, mat=NAVY, rim=GOLD, core="dark", mast="gunmetal2")
    # --- aft lift-engine nacelles, forward stub wings, drone cradles -----
    for s in (1, -1):
        yn = 22.0 * s
        W.plate(m, -34, -8, *sym(s, 12, 17), 5, 13, under=None, trim="steel2")
        # chunky armoured nacelle: box core, chamfered top, intake grille
        nac = wedge(m, mir([(-44, 16), (-6, 16), (0, 19), (0, 25), (-6, 28), (-44, 28)], s), 2, 17, bevel=2, trim="steel2")
        W.lines(m, nac, "x", 5)
        gr = rect(m, -30, -10, yn - 3.5, yn + 3.5)
        K.cut_above(m, gr, 15)
        m.paint_top(gr, "gunmetal2")
        m.paint_top(gr & H.grid_mod(m, "x", 2), "engine_dim")
        m.paint_top(H.ring(gr), NAVY)
        front = rect(m, -3, 0, yn - 3, yn + 3)
        K.cut_above(m, front, 6)
        m.paint_top(front, "dark")
        m.paint_top(nac & (x < -34) & (x > -42) & (np.abs(y - yn) < 1.0), RED)
        m.paint_top(nac & (x < -34) & (x > -42) & (np.abs(y - yn) < 1.0) & H.grid_mod(m, "x", 3), RED2)
        K.paint(m, -1.5, (abs(yn) + 4.5) * s, "lamp_amber")
        # forward stub wing with a drone cradle and a tip cannon
        wm = wedge(m, mir([(22, 13), (14, 31), (-2, 31), (-4, 13)], s), 3, 7, bevel=1)
        W.lines(m, wm, "y", 4)
        lead_edge(m, wm, (22, 13), (14, 31), s, 2.0, HULL2)
        W.cradle(m, 0, 13, *sym(s, 15, 23), 7, facing=1)
        W.plate(m, -4, 14, *sym(s, 27, 32), 2, 9, under=None, trim="steel2")
        m.paint_top(rect(m, -4, 4, *sym(s, 27, 32)) & H.grid_mod(m, "x", 2), "dark")
        t = W.gun(m, 10, 40, 29.5 * s, 5.5, r=1.3, shroud=6, rings=4)
        m.anchor("muzzle", t + 0.5, 29.5 * s)
        # side crew door with teal bay light
        W.bay_mouth(m, 0, 10, s, 4, 10, frame=GOLD, only=(HULL, HULL2))
    m.paint_top(rect(m, -18, -12, -9, -6), "orange")                     # repaint accent
    m.paint_top(rect(m, -18, -12, -9, -6) & H.grid_mod(m, "x", 2), "orange2")
    # --- engines: two bells per nacelle --------------------------------------
    W.bank(m, -49, [(22, 6.5, 4.4), (-22, 6.5, 4.4), (22, 13, 3.6), (-22, 13, 3.6)], length=5)
    W.walls(m, -40, 48, 16, seams=6, stripe=12, lit=None, only=(HULL,), seed=33, stripe_mat=GOLD)
    C.band_wall(m, -40, 30, [7], NAVY, only=(HULL,))
    C.lit_wall(m, -36, 30, 9, only=(HULL,), step=3, seed=34)
    W.wall_marks(m, -36, 30, seed=35, z0=3)
    m.anchor("tractor", 0, 0)
    T.nav_lamps(m, 0.5, 30.5, -20.5, 0)
    T.cargo_points(m, [(-20, 16), (-20, -16), (8, 24), (8, -24), (-38, 30), (-38, -30)])
    return m


# ------------------------------------------------------------- paragon


def paragon():
    m = V.Model(144, 80, 42)
    # L scale (0.45 m/vox). Heights: keel 4, L1 12 (chined prow), L2 17,
    # navy L3 21, bridge tower 27, command bridge 31, masts ~38;
    # turrets A on L2, B superfiring on L3, broadside turrets on the
    # Corvane drone-bay sponsons (13).
    NAVY, NAVY2, GOLD, GOLD2 = "corv_navy", "corv_navy2", "corv_gold", "corv_gold2"
    m.polygon([(-66, -16), (30, -14), (62, -4), (68, 0), (62, 4), (30, 14), (-66, 16)], 0, 3.9, "gunmetal2")
    L1 = wedge(m, [(-68, -25), (0, -27), (40, -18), (71, -2.5), (71, 2.5), (40, 18), (0, 27), (-68, 25)], 1, 14, bevel=2)
    x, y = m.xy()
    hm = np.minimum(14.0 - np.maximum(np.abs(y) - 18, 0) * 0.7, np.where(x > 46, 14.0 - (x - 46) * 0.32, 99))
    cut_to(m, hm, L1)
    m.carve(((np.abs(y) > 20) & L1)[:, :, None] & (np.arange(m.sz) < 3)[None, None, :])
    W.lines(m, L1, "x", 8)
    W.marks(m, L1 & (np.abs(y) > 19), seed=41, density=0.05)
    # prow kill stripes along both chines
    for s in (1, -1):
        e0, e1 = (40, 18), (71, 2.5)
        _, xe = lead_edge(m, L1, e0, e1, s, 0, HULL)
        kb = L1 & (y * s > 0) & (x > xe - 5) & (x < xe - 3) & (x > 30)
        m.paint_top(kb, RED)
        m.paint_top(kb & H.grid_mod(m, "x", 8), RED2)
        m.paint_top(L1 & (y * s > 0) & (x > xe - 2) & (x > 26), HULL2)
    K.paint(m, 70.5, 0, "dark")
    # armoured prow ridge with chevron plating and torpedo hatches
    ridge = wedge(m, [(30, -5), (56, -2.5), (66, -1), (66, 1), (56, 2.5), (30, 5)], 12, 17, bevel=1, trim="steel2")
    cut_to(m, np.where(x > 52, 17.0 - (x - 52) * 0.4, 99), ridge)
    pr = L1 & ~ridge & (x > 46) & (x < 68)
    i = np.floor(x + m.cx) + np.floor(np.abs(y))
    m.paint_top(pr & (np.mod(i, 6) == 0), HULL2)
    m.paint_top(ridge & (np.abs(y) < 0.6), RED)
    for s in (1, -1):
        for xx in (40, 45, 50):
            hatch = rect(m, xx, xx + 3, *sym(s, 7, 10))
            m.paint_top(hatch, "gunmetal2")
            m.paint_top(H.ring(hatch), "dark")
            K.paint(m, xx + 1.5, 8.5 * s, RED2)
    # --- L2 armour deck ---------------------------------------------------
    L2 = wedge(m, [(-62, -18), (0, -19), (30, -13), (52, -5), (52, 5), (30, 13), (0, 19), (-62, 18)], 13, 20,
               bevel=1, trim="steel2")
    W.lines(m, L2, "x", 6, mat="gunmetal2")
    W.marks(m, L2 & (np.abs(y) > 12), seed=42, density=0.05)
    for s in (1, -1):
        H.windows(m, -58, 30, 17.0 * s, lit="window_dim", hot="window", frame="dark", step=3, seed=43 + s)
        W.missile_rack(m, -6, 6, *sym(s, 12, 17), 20)
    # --- L3 navy command deck with gold trim ------------------------------
    L3 = wedge(m, [(-54, -11), (8, -11), (26, -6), (26, 6), (8, 11), (-54, 11)], 19, 25, mat=NAVY, trim=NAVY2, bevel=1)
    W.gold_rim(m, L3, GOLD)
    m.paint_top(L3 & H.grid_mod(m, "x", 6) & (np.abs(y) < 9.5), NAVY2)
    m.paint_top(L3 & (np.abs(np.abs(y) - 7) < 0.6) & (x < 0) & (x > -50), GOLD2)
    # --- bridge tower and the Corvane command bridge -----------------------
    W.plate(m, -42, -18, -8, 8, 24, 31, under=None, trim="steel2")
    W.walls(m, -42, -18, 31, seams=3, stripe=None, low=24, lit=28, only=(HULL,), seed=44, band=False)
    br = wedge(m, [(-38, -9), (-18, -9), (-12, -5), (-12, 5), (-18, 9), (-38, 9)], 30, 35, mat=NAVY, trim=NAVY2, bevel=1)
    W.gold_rim(m, br, GOLD)
    H.walls(m, -38, -11, lambda xx, z: "glass" if z in (32, 33) else (GOLD if z == 31 else None), only=(NAVY, NAVY2))
    roof = br & (x > -36) & (x < -19) & (np.abs(y) < 7)
    m.paint_top(roof, "white2")
    m.paint_top(roof & H.grid_mod(m, "x", 4), "white")
    m.paint_top(H.ring(roof), GOLD2)
    gl = br & (x > -18)
    m.paint_top(gl, "glass")
    m.paint_top(gl & H.grid_mod(m, "y", 3), GOLD2)
    m.anchor("seat", -20, 0)
    H.mast(m, -30.5, 4.5, 35, 5, lamp="lamp_red", bars=((2, 2), (4, 1)), mat="gunmetal2")
    H.mast(m, -30.5, -4.5, 35, 4, lamp="lamp_white", bars=((2, 1),), mat="gunmetal2")
    K.dish(m, -24.5, 0, 35, r=2.4, mat=GOLD, core="dark", mast="gunmetal2")
    K.paint(m, -35.5, 0, "teal_glow")
    # vertical launch cells between the bridge and turret B, vents aft
    for xx in np.arange(-16, 4, 3):
        for yy in np.arange(-7.5, 7.6, 3):
            c = rect(m, xx, xx + 2, yy - 1, yy + 1)
            m.paint_top(c, "gunmetal2")
            K.paint(m, xx + 0.5, yy - 0.5, "dark")
    K.vent(m, -52, -6, -44, 6, slat=NAVY2)
    # --- main turrets ----------------------------------------------------
    tA = W.turret(m, 36, 0, 20, w=12, l=13, h=4, barrel=18, gap=1.3, r=0.9, barrels=3)
    m.anchor("muzzle", tA[1][0], 0)
    tB = W.turret(m, 14, 0, 25, w=12, l=13, h=4, barrel=16, gap=1.3, r=0.9, barrels=3, accent="orange")
    m.anchor("muzzle", tB[1][0], 0)
    # --- Corvane drone-bay sponsons with broadside turrets -----------------
    for s in (1, -1):
        sp = wedge(m, mir([(-50, 24), (-6, 24), (0, 28), (-4, 34), (-46, 34), (-52, 30)], s), 2, 14, mat=NAVY, trim=NAVY2, bevel=1)
        W.gold_rim(m, sp, GOLD)
        m.paint_top(sp & H.grid_mod(m, "x", 5), NAVY2)
        # launch rail with lit guides and a parked drone
        rail = rect(m, -46, -16, *sym(s, 27, 31))
        m.paint_top(rail, "deck2")
        m.paint_top(rail & (np.abs(np.abs(y) - 29) > 1.2) & H.grid_mod(m, "x", 3), "teal_glow_dim")
        m.paint_top(rect(m, -18, -16, *sym(s, 27, 31)), "teal_glow")
        W.drone(m, -38, 29 * s, 14, facing=1)
        W.drone(m, -26, 29 * s, 14, facing=1)
        for bx in (-44, -32, -20):
            W.bay_mouth(m, bx, bx + 8, s, 4, 10, frame=GOLD, only=(NAVY, NAVY2))
        tip = W.turret(m, -8, 29 * s, 14, w=8, l=9, h=3, barrel=10, gap=1.2, r=0.7)
        m.anchor("muzzle", tip[0][0], 29 * s)
        # aft stabilisers with endplates
        st = wedge(m, mir([(-50, 26), (-58, 37), (-68, 37), (-68, 26)], s), 4, 8, bevel=1)
        W.lines(m, st, "x", 4)
        for xx in range(-68, -58):
            xc = xx + 0.5
            for z in range(2, 16 - max(0, int((-60 - xc) * 0.8))):
                K.v(m, xc, 37.5 * s, z, HULL)
            K.v(m, xc, 37.5 * s, 15 - max(0, int((-60 - xc) * 0.8)), RED)
    # --- engine block: six bells -------------------------------------------
    W.plate(m, -68, -58, -21, 21, 1, 23, under=None, trim="steel2")
    K.vent(m, -66, 3, -60, 18, slat=HULL2)
    K.vent(m, -66, -18, -60, -3, slat=HULL2)
    m.paint_top(rect(m, -68, -58, -21, 21) & H.ring(rect(m, -68, -58, -21, 21)), GOLD2)
    W.bank(m, -72, [(6, 6.5, 4.4), (-6, 6.5, 4.4), (16.5, 6.5, 4.0), (-16.5, 6.5, 4.0), (6, 16, 4.0), (-6, 16, 4.0)], length=6)
    W.walls(m, -68, 72, 14, seams=8, stripe=10, lit=6, only=(HULL,), seed=45)
    W.walls(m, -62, 52, 20, seams=6, stripe=None, low=13, lit=17, only=(HULL,), seed=46, band=False)
    C.band_wall(m, -54, 26, [21], GOLD, only=(NAVY,))
    C.lit_wall(m, -50, 20, 23, only=(NAVY, NAVY2), step=3, seed=47)
    W.wall_marks(m, -60, 50, seed=48, z0=3)
    # boarding hatch amidships (port)
    H.walls(m, -2, 6, lambda xx, z: ("dark" if (xx < -1 or xx > 5 or z in (3, 9)) else "gunmetal2")
            if 3 <= z <= 9 else None, only=(HULL, HULL2, RED, "window", "window_dim", "engine_dim", "dark", "gunmetal2"), sides=(1,))
    m.anchor("door", 2, 26.5)
    m.paint_top(rect(m, -58, -52, 13, 16), "orange")                       # repaint accent
    m.anchor("tractor", 0, 0)
    T.nav_lamps(m, -63.5, 36.5, -66.5, 0)
    T.cargo_points(m, [(10, 24), (10, -24), (-20, 38), (-20, -38), (-40, 38), (-40, -38)])
    return m


MODELS = {
    "vx_ship_kestrel": kestrel,
    "vx_ship_hound": hound,
    "vx_ship_halberd": halberd,
    "vx_ship_harrow": harrow,
    "vx_ship_paragon": paragon,
}

SCALE = {"vx_ship_kestrel": 0.18, "vx_ship_hound": 0.18, "vx_ship_halberd": 0.27,
         "vx_ship_harrow": 0.45, "vx_ship_paragon": 0.45}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        W.ROUND = W.ROUND_HULLS.get(n, 0.0)
        m = MODELS[n]()
        W.ROUND = 0.0
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        ok = m.sx * (m.sz + 1) <= 16384 and m.sz <= 44
        need = ("muzzle", "engine", "lights", "tractor", "cargo", "seat", "door")
        missing = [k for k in need if k not in man["anchors"]]
        print("%-18s %dx%dx%d voxels, max h %d, limits %s, anchors %s%s" % (
            n, m.sx, m.sy, m.sz, h.max(), "ok" if ok else "OVER",
            {k: len(a) for k, a in man["anchors"].items()},
            (" MISSING " + ",".join(missing)) if missing else ""))


if __name__ == "__main__":
    main(sys.argv[1:])
