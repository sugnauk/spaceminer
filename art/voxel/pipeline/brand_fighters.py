"""Fighter pack (v0.25, see BRANDS.md): six more fighters in different
styles, from forward-swept interceptors to a stealth flying-wing bomber.
Run from the repo root:

    python3 art/voxel/pipeline/brand_fighters.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_ship_talon     WarTech small forward-swept interceptor, canards     86 vox @ 0.18 m
  vx_ship_lancer    WarTech M heavy fighter, twin engines, nose cannon  100 vox @ 0.27 m
  vx_ship_gemini    WarTech x Corvane small twin-fuselage fighter         88 vox @ 0.18 m
  vx_ship_nightjar  Umbra M stealth flying-wing bomber, sawtooth tail   104 vox @ 0.27 m
  vx_ship_vesper    Umbra small faceted stealth fighter, canted tails    84 vox @ 0.18 m
  vx_ship_swift     Helix small canard-delta racer / interceptor         80 vox @ 0.18 m

Anchors (game px): muzzle (weapon tips), engine (one per thruster, rear
face), lights (red port, green starboard, white tail), tractor, cargo (6),
seat (pilot seat in the cockpit) and door (boarding hatch).
orange / orange2 (player repaint) only on one or two small accents a ship.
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
import brand_corvane_umbra_kit as B  # noqa: E402
import brand_helix_kit as X  # noqa: E402
import brand_fighters_kit as F  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t13 import sym, cargo_points  # noqa: E402
from brand_wartech_kit import HULL, HULL2, RED, RED2, mir, cut_to, wedge  # noqa: E402
from brand_corvane_umbra_kit import NAVY, NAVY2, GOLD, GOLD2, BLK, BLK2, VIO, SEAM  # noqa: E402
from brand_fighters_kit import sympoly, lead_edge  # noqa: E402


# --------------------------------------------------------------- talon


def talon():
    """WarTech small interceptor: a slim chined needle with big canards,
    sharply forward-swept wings rooted far aft, small tailplanes, one tall
    dorsal fin and a single big engine. Twin chin cannons."""
    m = V.Model(86, 58, 22)
    # Heights: keel 3, fuselage 9 (chined), spine 10, canopy ~13,
    # wings 2..5, canards 5..7, tailplanes 4..6, dorsal fin to 20.
    m.polygon(sympoly([(38, 0.5), (30, 2.5), (-36, 4.5)]), 0, 2.9, "gunmetal2")
    fus = wedge(m, sympoly([(43, 0.5), (34, 2.5), (18, 5.5), (0, 7), (-30, 7), (-41, 6)]), 1, 10, bevel=2)
    x, y = m.xy()
    hm = np.minimum(10.0 - np.maximum(np.abs(y) - 3, 0) * 0.85, np.where(x > 18, 10.0 - (x - 18) * 0.27, 99))
    cut_to(m, hm, fus)
    W.lines(m, fus, "x", 5)
    W.marks(m, fus & (np.abs(y) > 2.5), seed=101, density=0.03)
    # nose: dark radome tip, red chevrons
    F.chevron_paint(m, fus & (x > 30) & (x < 38), 40, period=4, width=1.2)
    m.paint_top(fus & (x > 39), "gunmetal2")
    # --- intake ducts under the canards ---------------------------------
    for s in (1, -1):
        ip = wedge(m, mir([(15, 5), (15, 9.5), (-2, 9.5), (-12, 6.5), (-12, 5)], s), 1, 7, bevel=1, trim="steel2")
        cut_to(m, np.where(x > 8, 7.0 - (x - 8) * 0.25, 99), ip)
        mouth = rect(m, 13, 16, *sym(s, 5.5, 9))
        K.cut_above(m, mouth, 3)
        m.paint_top(mouth, "dark")
        va, vb = sym(s, 6, 8.5)
        K.vent(m, -6, va, 4, vb, slat=HULL2)
    # --- canards ----------------------------------------------------------
    for s in (1, -1):
        p = [(29, 4), (19, 15), (15, 15), (15, 4)]
        cm = wedge(m, mir(p, s), 6, 8, bevel=1)
        lead_edge(m, cm, (29, 4), (19, 15), s, 1.6, HULL2)
        _, xe = lead_edge(m, cm, (29, 4), (19, 15), s, 0, HULL)
        m.paint_top(cm & (x < xe - 1.5) & (x > xe - 3.0) & (np.abs(y) > 7), RED)
        m.paint_top(cm & (np.abs(y) > 13.5), "gunmetal2")
    # --- forward-swept wings rooted far aft --------------------------------
    for s in (1, -1):
        p = [(-12, 6), (3, 25), (2, 27.5), (-5, 27.5), (-30, 7), (-30, 6)]
        wm = wedge(m, mir(p, s), 2, 5, bevel=1)
        W.lines(m, wm, "y", 4)
        lead_edge(m, wm, (-12, 6), (3, 25), s, 2.0, HULL2)
        _, xe = lead_edge(m, wm, (-12, 6), (3, 25), s, 0, HULL)
        kb = wm & (x < xe - 3.5) & (x > xe - 5.5) & (np.abs(y) > 9) & (np.abs(y) < 24)
        m.paint_top(kb, RED)
        m.paint_top(kb & H.grid_mod(m, "y", 6), RED2)
        F.trail_edge(m, wm, (-5, 27.5), (-30, 7), s, 1.5, "gunmetal2")
        # flap hinge lines and an access panel
        m.paint_top(wm & (np.abs(np.abs(y) - 16) < 0.5) & (x < -8), "gunmetal2")
        W.marks(m, wm & ~H.ring(wm), seed=102 + s, density=0.03)
        # wingtip missile rail
        blk(m, -8, 4, *sym(s, 26, 29), 1, 5, "gunmetal2")
        F.missile(m, -7, 9, 27.5 * s, 5)
        # orange repaint flash on the starboard root only
        if s < 0:
            m.paint_top(wm & (x > -24) & (x < -18) & (np.abs(np.abs(y) - 9.5) < 1.0), "orange")
    # --- tailplanes -------------------------------------------------------
    for s in (1, -1):
        p = [(-28, 6), (-37, 15), (-41, 15), (-41, 6)]
        tp = wedge(m, mir(p, s), 4, 6, bevel=1)
        lead_edge(m, tp, (-28, 6), (-37, 15), s, 1.2, HULL2)
        m.paint_top(tp & (np.abs(y) > 13.5), RED)
    # --- spine, canopy ----------------------------------------------------
    W.plate(m, -36, 8, -2.5, 2.5, 8, 11, under=None)
    sp = rect(m, -34, 6, -1, 1)
    m.paint_top(sp, RED)
    m.paint_top(sp & H.grid_mod(m, "x", 4), RED2)
    K.vent(m, -14, 1.5, -6, 2.5, slat="gunmetal2")
    K.vent(m, -14, -2.5, -6, -1.5, slat="gunmetal2")
    W.canopy(m, 20, 0, 8, 9.5, 4.6, 5.5, bows=(16,), glint_seed=11)
    m.anchor("seat", 19, 0)
    for xx in (9.5, 11.5, 13.5):                                    # kill tally
        K.paint(m, xx, 4.5, RED)
    # --- twin chin cannons --------------------------------------------------
    blk(m, 18, 34, -3.5, 3.5, 0, 3, "gunmetal2", only_empty=True)
    for s in (1, -1):
        t = W.gun(m, 26, 43, 2.5 * s, 1.5, r=0.7, shroud=4, rings=3)
        m.anchor("muzzle", t - 0.5, 2.5 * s)
    # --- tall dorsal fin, orange cap ---------------------------------------
    W.fin(m, -42, -24, -1, 1, 9, 11, rake=0.75, cant=0.0, thick=2, band=15, cap_aft=(-37, "orange"))
    # --- single big engine --------------------------------------------------
    W.plate(m, -41, -32, -8, 8, 1, 10, under=None, trim="steel2")
    K.vent(m, -40, 3, -34, 7, slat=HULL2)
    K.vent(m, -40, -7, -34, -3, slat=HULL2)
    W.bank(m, -43, [(0, 5.0, 4.6)], length=6)
    W.walls(m, -42, 43, 10, seams=5, stripe=6, only=(HULL,), seed=105)
    W.wall_marks(m, -38, 30, seed=106)
    H.walls(m, 2, 8, lambda xx, z: ("dark" if (xx < 2.8 or xx > 7.2 or z in (3, 8)) else "gunmetal2")
            if 3 <= z <= 8 else None, only=(HULL, HULL2, RED, "dark", "gunmetal2"), sides=(1,))
    m.anchor("door", 5, 7.5)
    m.anchor("tractor", -6, 0)
    T.nav_lamps(m, -1.5, 26.5, -35.5, 0)
    cargo_points(m, [(-12, 16), (-12, -16), (-22, 12), (-22, -12), (6, 12), (6, -12)])
    return m


# -------------------------------------------------------------- lancer


def lancer():
    """WarTech M heavy fighter: a broad armoured fuselage flanked by two big
    engine nacelles, a heavy nose cannon jutting far forward, short thick
    trapezoid wings with wingtip rocket pods and missile racks, and two
    straight fins on the nacelles."""
    m = V.Model(100, 76, 26)
    # Heights: keel 3, fuselage 12, deck 14, cockpit ~17, nacelles r 6 at
    # z 7 (top 13), wings 4..8, rocket pods r 2.6, fins to 23.
    m.polygon(sympoly([(30, 0.5), (24, 6), (-44, 5)]), 0, 2.9, "gunmetal2")
    fus = wedge(m, sympoly([(43, 0.5), (36, 4), (22, 8.5), (4, 10), (-18, 8.5), (-40, 6.5), (-46, 5.5)]), 1, 13, bevel=2)
    x, y = m.xy()
    hm = np.minimum(13.0 - np.maximum(np.abs(y) - 6, 0) * 0.9, np.where(x > 26, 13.0 - (x - 26) * 0.42, 99))
    cut_to(m, hm, fus)
    W.lines(m, fus, "x", 6)
    W.marks(m, fus & (np.abs(y) > 4), seed=201, density=0.035)
    # --- engine nacelles ---------------------------------------------------
    for s in (1, -1):
        yn = 16.0 * s
        # armoured pylon tying the nacelle to the body
        W.plate(m, -32, -18, *sym(s, 5, 11), 3, 10, under=None, trim="steel2")
        va, vb = sym(s, 7, 9)
        K.vent(m, -30, va, -20, vb, slat=HULL2)
        m.cylinder((-46, yn, 7), 6.0, 54, "x", HULL)
        m.cylinder((-46, yn, 7), 6.4, 1.0, "x", HULL2)
        m.cylinder((-28, yn, 7), 6.4, 1.0, "x", HULL2)
        m.cylinder((-10, yn, 7), 6.4, 1.0, "x", "gunmetal2")
        # round shading: dark flanks, a steel crest line
        nfl = rect(m, -45, 8, yn - 6.5, yn + 6.5) & (np.abs(y - yn) > 4.2)
        m.paint_top(nfl & (m.heights() <= 11), "gunmetal2")
        m.paint_top(rect(m, -44, 4, yn - 0.5, yn + 0.5) & ~H.grid_mod(m, "x", 6) & (x < -28), "steel2")
        # angular armoured intake cowl
        cw = wedge(m, mir([(13, abs(yn) - 6), (13, abs(yn) + 6), (4, abs(yn) + 7), (-2, abs(yn) + 6.5),
                           (-2, abs(yn) - 6), ], s), 2, 13, bevel=2)
        cut_to(m, np.where(x > 4, 13.0 - (x - 4) * 0.7, 99), cw)
        mouth = rect(m, 9, 14, yn - 4.5, yn + 4.5)
        K.cut_above(m, mouth, 4)
        m.paint_top(mouth, "dark")
        m.paint_top(cw & (np.abs(y - yn) > 5.5) & (x < 8), RED)
        nt = rect(m, -45, 8, yn - 3, yn + 3)
        m.paint_top(nt & H.grid_mod(m, "x", 3) & (x < -30), "gunmetal2")
        m.paint_top(nt & (np.abs(y - yn) < 0.6) & (x > -26) & (x < 4), RED)
        K.vent(m, -24, yn - 2.5, -12, yn + 2.5, slat=HULL2)
        if s > 0:                                                          # repaint accent
            H.panel(m, -6, 0, yn - 1.5, yn + 1.5, mat="orange", trim="orange2")
        # nacelle fin: straight, tall, raked
        W.fin(m, -48, -30, abs(yn) - 1, s, 12, 11, rake=0.7, cant=0.05, thick=2, band=17, cap="steel2")
    # --- short thick wings, rocket pods and missile racks ------------------
    for s in (1, -1):
        p = [(4, 21), (-8, 34), (-20, 34), (-30, 21)]
        wm = wedge(m, mir(p, s), 4, 8, bevel=2)
        W.lines(m, wm, "y", 4)
        lead_edge(m, wm, p[0], p[1], s, 2.2, HULL2)
        _, xe = lead_edge(m, wm, p[0], p[1], s, 0, HULL)
        m.paint_top(wm & (x < xe - 3.2) & (x > xe - 5.2) & (np.abs(y) > 23), RED)
        m.paint_top(wm & (x < -27), "gunmetal2")
        W.missile_rack(m, -22, -8, *sym(s, 24, 30), 8, pitch=2)
        t = W.pod_rockets(m, -24, 6, 34.5 * s, 6, r=2.8)
        m.anchor("muzzle", t, 34.5 * s)
        m.paint_top(rect(m, -22, 4, *sym(s, 33, 36)) & H.grid_mod(m, "x", 4), "gunmetal2")
    # --- armoured upper deck and cockpit ------------------------------------
    deck = wedge(m, sympoly([(18, 0.5), (14, 6), (-38, 6.5), (-40, 4)]), 11, 15, bevel=1, trim="steel2")
    W.lines(m, deck, "x", 5, mat="gunmetal2")
    for s in (1, -1):
        m.paint_top(deck & (np.abs(y - 4.5 * s) < 0.6) & (x > -34) & (x < 12), RED)
    K.vent(m, -34, -3, -24, 3, slat="gunmetal2")
    W.marks(m, deck & (np.abs(y) < 3), seed=202, density=0.05)
    ck = wedge(m, sympoly([(36, 0.5), (30, 4.5), (16, 6), (12, 6)]), 10, 15, bevel=1)
    W.faceted_canopy(m, 17, 31, 4.5, 15, 18, slope=2.5, side=1.0, seed=203)
    m.anchor("seat", 22, 0)
    H.mast(m, -36.5, 0, 15, 4, lamp="lamp_red", bars=((2, 2),), mat="gunmetal2")
    # --- heavy nose cannon --------------------------------------------------
    blk(m, 22, 40, -4, 4, 0, 5, "gunmetal2", only_empty=True)
    m.cylinder((30, 0, 4.5), 3.6, 9, "x", HULL2)
    m.cylinder((33, 0, 4.5), 3.9, 1.0, "x", RED)
    m.cylinder((37, 0, 4.5), 3.9, 1.0, "x", "gunmetal2")
    t = W.gun(m, 38, 50, 0, 4.5, r=2.0, shroud=3, rings=3)
    m.anchor("muzzle", t - 0.5, 0)
    # --- engines -----------------------------------------------------------
    W.bank(m, -50, [(16, 7, 5.2), (-16, 7, 5.2)], length=5)
    W.plate(m, -46, -38, -6, 6, 1, 12, under=None, trim="steel2")
    K.vent(m, -45, -4, -40, 4, slat=HULL2)
    W.walls(m, -46, 42, 13, seams=6, stripe=8, lit=None, only=(HULL,), seed=204)
    W.wall_marks(m, -42, 40, seed=205, z0=3)
    H.walls(m, -2, 6, lambda xx, z: ("dark" if (xx < -1.2 or xx > 5.2 or z in (3, 10)) else "gunmetal2")
            if 3 <= z <= 10 else None, only=(HULL, HULL2, RED, "dark", "gunmetal2"), sides=(1,))
    m.anchor("door", 2, 10.5)
    m.anchor("tractor", -8, 0)
    T.nav_lamps(m, -14.5, 32.5, -40.5, 0)
    cargo_points(m, [(-14, 26), (-14, -26), (-30, 24), (-30, -24), (10, 24), (10, -24)])
    return m


# -------------------------------------------------------------- gemini


def gemini():
    """WarTech x Corvane small twin-fuselage fighter: two slim gunmetal
    fuselages with gun noses, joined by a navy centre wing that carries the
    cockpit pod, outer wings with gold leading edges, twin fins and a
    tail bridge between the booms. Navy plates and gold trim."""
    m = V.Model(88, 64, 22)
    # Heights: booms 9, centre pod 10, canopy ~14, centre wing 3..6,
    # outer wings 3..6, fins to 18, tail bridge 9..11.
    YB = 14.0
    x, y = m.xy()
    # --- centre wing (navy) between the booms -------------------------------
    cw = wedge(m, [(10, -YB), (16, -6), (16, 6), (10, YB), (-24, YB), (-24, -YB)], 3, 6, mat=NAVY, trim=NAVY2, bevel=1)
    m.paint_top(cw & H.grid_mod(m, "x", 5), NAVY2)
    for s in (1, -1):
        W.gold_rim(m, cw & (y * s > 0) & (x > 6), GOLD2)
    # --- twin fuselages -----------------------------------------------------
    for s in (1, -1):
        yb = YB * s
        pts = [(42, yb), (34, yb + 2.5), (20, yb + 4.5), (-38, yb + 4.5), (-42, yb + 3.5),
               (-42, yb - 3.5), (-38, yb - 4.5), (20, yb - 4.5), (34, yb - 2.5)]
        bm = wedge(m, pts, 1, 10, bevel=2)
        cut_to(m, np.minimum(10.0 - np.maximum(np.abs(y - yb) - 2, 0) * 1.0,
                             np.where(x > 22, 10.0 - (x - 22) * 0.3, 99)), bm)
        W.lines(m, bm, "x", 5)
        top = rect(m, -36, 22, yb - 2, yb + 2)
        m.paint_top(top & (np.abs(y - yb) < 0.6), RED)
        m.paint_top(top & (np.abs(y - yb) < 0.6) & H.grid_mod(m, "x", 5), RED2)
        # navy armour plate with gold rivets on each boom
        B.plate(m, -26, -8, yb - 2.5, yb + 2.5, mat=NAVY, trim=GOLD2, rivet=GOLD)
        B.gold_chevron(m, 33, 2.5, 3.0, yc=yb, w=1.2)
        m.paint_top(bm & (x > 38), "gunmetal2")
        # nose gun
        t = W.gun(m, 30, 44, yb, 3.5, r=0.8, shroud=4, rings=3)
        m.anchor("muzzle", t - 0.5, yb)
        # intake slit with teal bay light
        mouth = rect(m, 14, 17, *sym(s, YB + 2.5, YB + 4.5))
        K.cut_above(m, mouth, 5)
        m.paint_top(mouth, "dark")
        K.paint(m, 15.5, (YB + 3.5) * s, "teal_glow_dim")
        K.vent(m, -36, yb - 2, -30, yb + 2, slat=HULL2)
        # canted fin at each boom tail
        W.fin(m, -43, -28, YB + 1, s, 9, 9, rake=0.8, cant=0.15, thick=2, cap=GOLD2, band=14, band_mat=NAVY)
    # --- tail bridge (stabiliser) between the booms ------------------------
    br = rect(m, -42, -34, -YB, YB)
    C.layers(m, br, 9, 11, NAVY)
    m.paint_top(br, NAVY)
    m.paint_top(H.ring(br), GOLD2)
    m.paint_top(br & H.grid_mod(m, "y", 4) & ~H.ring(br), NAVY2)
    m.paint_top(rect(m, -40, -36, -2, 2), "orange")                      # repaint accent
    # --- outer wings --------------------------------------------------------
    for s in (1, -1):
        p = [(6, YB + 4), (-8, 31), (-18, 31), (-24, YB + 4)]
        wm = wedge(m, mir(p, s), 3, 6, bevel=1)
        W.lines(m, wm, "y", 4)
        lead_edge(m, wm, p[0], p[1], s, 1.6, GOLD)
        _, xe = lead_edge(m, wm, p[0], p[1], s, 0, HULL)
        m.paint_top(wm & (x < xe - 2.5) & (x > xe - 4.5) & (np.abs(y) > 21), NAVY)
        F.missile(m, -16, -2, 29.5 * s, 6, tip=GOLD)
        m.paint_top(wm & (x < -21), "gunmetal2")
    # --- centre cockpit pod ---------------------------------------------------
    pod = wedge(m, sympoly([(30, 0.5), (24, 3), (14, 5.5), (-22, 5.5), (-26, 3.5)]), 1, 10, mat=HULL, bevel=2)
    cut_to(m, np.minimum(10.0 - np.maximum(np.abs(y) - 2.5, 0) * 1.0, np.where(x > 16, 10.0 - (x - 16) * 0.42, 99)), pod)
    W.lines(m, pod, "x", 4)
    pt = rect(m, -24, 2, -3, 3)
    m.paint_top(pt, NAVY)
    m.paint_top(H.ring(pt), GOLD2)
    K.vent(m, -20, -1.5, -10, 1.5, slat=NAVY2)
    W.canopy(m, 12, 0, 8, 8.5, 4.4, 5.5, bows=(9,), frame=GOLD2, glint_seed=21)
    m.anchor("seat", 11, 0)
    K.paint(m, 28.5, 0, "teal_glow")
    # Corvane mini sensor dish behind the canopy
    K.dish(m, -1.5, 0, 10, r=1.6, mat=GOLD2)
    # --- engines -------------------------------------------------------------
    B.bells_corv(m, -44, [(YB, 5, 3.8), (-YB, 5, 3.8)], length=5)
    H.bell(m, -28, 0, 5, 2.4, length=3)
    m.anchor("engine", -28, 0)
    W.walls(m, -42, 44, 10, seams=5, stripe=6, only=(HULL,), seed=301)
    B.walls_corv(m, -42, 20, 6, seams=4, seed=302, only=(NAVY,))
    W.wall_marks(m, -38, 30, seed=303)
    H.walls(m, -10, -4, lambda xx, z: ("dark" if (xx < -9.2 or xx > -4.8 or z in (2, 8)) else NAVY2)
            if 2 <= z <= 8 else None, only=(HULL, HULL2, RED, "dark", "gunmetal2"), sides=(1,))
    m.anchor("door", -7, 18.5)
    m.anchor("tractor", -6, 0)
    T.nav_lamps(m, -13.5, 30.5, -38.5, 0)
    cargo_points(m, [(-8, 8), (-8, -8), (-18, 8), (-18, -8), (-12, 24), (-12, -24)])
    return m


# ------------------------------------------------------------ nightjar


def nightjar():
    """Umbra M stealth bomber: a very wide, flat flying wing with straight
    swept leading edges, a double-W sawtooth trailing edge, a faceted centre
    body with a slit canopy, buried engines (dorsal serrated intakes and
    recessed exhaust troughs) and a ventral bomb-bay outline."""
    m = V.Model(104, 96, 18)
    # Heights: wing 1..4, centre body 10, intake humps 7, canopy 12.
    half = [(51, 0.5), (44, 5), (-20, 46.5), (-27, 46.5), (-15, 33), (-33, 21), (-21, 11), (-40, 5), (-50, 0.5)]
    wing = B.poly2d(m, sympoly(half))
    # leading-edge slope plane: thin at the edge, thicker inboard
    # planes: gentle spanwise taper, a leading-edge slope (thin at the edge)
    # and a slight rise from the trailing point forward
    B.facets(m, wing, [(5.0, 0, -0.05), (1.5, -0.25, -0.386, 51.7), (2.0, 0.09, 0, -50)], 0, seam=None)
    body = B.poly2d(m, sympoly([(48, 0.5), (38, 5.5), (14, 11), (-18, 12), (-36, 6), (-46, 0.5)]))
    B.facets(m, body, [(10.0, 0, -0.6), (10.0, -0.24, 0, 20), (10.0, 0.22, 0, -26), (8.0, 0, -0.25)], 0)
    x, y = m.xy()
    blacktop = F.top_of(m, (BLK, BLK2))
    # big facet bands on the wing, alternating blacks
    for s in (1, -1):
        band = wing & ~body & (np.mod(np.floor((x + 1.4 * np.abs(y)) / 12.0), 2) == 1)
        m.paint_top(band & blacktop, BLK2)
    # --- buried engines: dorsal intake humps with serrated lips ------------
    for s in (1, -1):
        hump = B.poly2d(m, mir([(14, 10), (6, 21), (-16, 21), (-22, 16), (-18, 10)], s))
        B.facets(m, hump, [(7.0, 0, 0), (7.0, -0.45, 0, 8), (7.0, 0.35, 0, -14),
                           (7.0 + 15.5 * 0.7, 0, -0.7)], 0, zmax=7)
        m.paint_top(H.ring(hump) & (np.mod(np.floor(x), 2) == 0), VIO)
        # serrated intake mouth: dark sawtooth slots across the hump front
        for yy in np.arange(11.5, 20, 1.0):
            d = int(yy) % 2
            for xx in np.arange(5.5 + d - (yy - 11) * 0.6, 8.5 - (yy - 11) * 0.6, 1.0):
                K.paint(m, xx, yy * s, "dark")
        B.seam_line(m, [(9.5, 11.0 * s), (4.5, 20.0 * s)], mat=VIO)
        # recessed exhaust troughs on the upper trailing edge (B-2 style)
        for (yc, w) in ((14.0, 3.5), (19.5, 3.0)):
            ys = yc * s
            # trailing edge x at this |y|: between (-21, 11) and (-33, 21)
            xt = -21 - (yc - 11) * 12.0 / 10.0
            tr = rect(m, xt, xt + 12, ys - w / 2, ys + w / 2)
            K.cut_above(m, tr & wing, 1)
            m.paint_top(tr & wing, VIO)
            m.paint_top(tr & wing & (x < xt + 7) & (np.abs(y - ys) < 1.0), "engine_dim")
            m.paint_top(tr & wing & (x > xt + 9), BLK2)
            K.paint(m, xt + 8.5, ys, SEAM)
            m.anchor("engine", xt, ys)
        # wing leading-edge glow seam and sawtooth trailing seams
        B.seam_line(m, [(36, 7.0 * s), (-17, 44.0 * s)])
        B.seam_line(m, [(-26, 46.0 * s), (-15.5, 33.5 * s), (-32, 21.5 * s)], mat=SEAM)
        B.seam_line(m, [(-31, 20.0 * s), (-22, 11.5 * s), (-38, 5.5 * s)], mat=VIO)
        # dashed violet panel line parallel to the leading edge
        for t in np.linspace(0, 1, 60):
            if int(t * 59) % 4 == 3:
                continue
            K.paint(m, 24 - 38 * t, (10 + 26 * t) * s, VIO)
        # violet access panels, outlined in black2
        for (px0, px1, py0, py1) in ((10, 18, 13, 17), (-10, -2, 33, 37)):
            r = rect(m, px0, px1, *sym(s, py0, py1))
            m.paint_top(r, VIO)
            m.paint_top(H.ring(r), BLK2)
        # dim panel lines and flush hatches
        B.seam_line(m, [(-4, 24.0 * s), (-20, 36.0 * s)], mat=BLK2)
        B.flush_hatch(m, -6, 4, *sym(s, 26, 31), hot=True)
        # elevon split lines near the tips
        B.seam_line(m, [(-23.5, 42 * s), (-17.5, 35 * s)], mat=BLK2)
        # recessed leading-edge cannons
        for xx in np.arange(30.5, 37, 1.0):
            K.paint(m, xx, 9.5 * s, "dark")
        K.paint(m, 36.5, 9.5 * s, SEAM)
        m.anchor("muzzle", 37, 9.5 * s)
    # --- slit canopy and spine ----------------------------------------------
    B.umbra_canopy(m, sympoly([(36, 0.5), (32, 3.5), (22, 4.5), (20, 0.5)]), 8,
                   [(12.0, 0, -0.7), (12.0, -0.5, 0, 30), (12.0, 0.5, 0, 22)])
    K.paint(m, 27.5, 0.5, "dark")
    K.paint(m, 27.5, -0.5, "dark")
    m.anchor("seat", 27.5, 0)
    B.seam_line(m, [(-40, 0.5), (18, 0.5)], mat=VIO)
    K.vent(m, -30, -2.5, -22, 2.5, slat=BLK, gap=BLK2, axis="x")
    m.paint_top(rect(m, 6, 12, -9, -7), "orange")                         # repaint fleck
    # --- ventral bomb bay (belly outline, lit doors) ------------------------
    bay = rect(m, -16, 14, -5, 5)
    F.paint_bottom(m, bay, BLK2)
    F.paint_bottom(m, H.ring(bay), VIO)
    F.paint_bottom(m, bay & (np.abs(y) < 0.5), VIO)
    for (px, py) in ((13.5, 4.5), (13.5, -4.5), (-15.5, 4.5), (-15.5, -4.5)):
        F.paint_bottom(m, rect(m, px - 0.5, px + 0.5, py - 0.5, py + 0.5), SEAM)
    # matching dorsal hatch outline (so the bay reads from above too)
    m.paint_top(H.ring(rect(m, -16, 14, -5, 5)) & H.grid_mod(m, "x", 2), BLK2)
    m.anchor("muzzle", 0, 0)
    B.umbra_walls(m, -50, 51, seam_row=1, seams=9)
    B.flush_hatch(m, 2, 8, 9, 11.5, hot=False)
    m.anchor("door", 5, 11.5)
    m.anchor("tractor", 0, 0)
    B.nav_lamps(m, -22.5, 45.5, -48.5, 0)
    cargo_points(m, [(-8, 18), (-8, -18), (-24, 26), (-24, -26), (6, 28), (6, -28)])
    return m


# -------------------------------------------------------------- vesper


def vesper():
    """Umbra small faceted stealth fighter: an arrowhead of flat black
    panels (pyramid fuselage, steeply swept wings, W trailing edge), a
    faceted slit canopy, two outward-canted tails, a platypus exhaust slot
    and thin violet seams along the panel creases."""
    m = V.Model(84, 58, 20)
    # Heights: wing 1..3, fuselage pyramid 11, canopy 13, tails to 19.
    half = [(42, 0.5), (16, 5.5), (-2, 9.5), (-19, 27.5), (-25, 27.5), (-22, 18), (-36, 10), (-41, 8), (-41, 0.5)]
    hull = B.poly2d(m, sympoly(half))
    # thin wing panels: spanwise taper and a slight rise from the tail forward
    B.facets(m, hull, [(3.4, 0, -0.07), (2.0, 0.07, 0, -41)], 0)
    # pyramid fuselage: two side planes, nose and tail planes, a shoulder crease
    body = B.poly2d(m, sympoly([(42, 0.5), (16, 5.5), (0, 8.5), (-30, 8.5), (-41, 6.5), (-41, 0.5)]))
    B.facets(m, body, [(11.0, 0, -0.95), (11.0, -0.36, 0, 14), (11.0, 0.28, 0, -24), (8.0, 0, -0.42)], 0)
    x, y = m.xy()
    # --- faceted canopy -------------------------------------------------------
    B.umbra_canopy(m, sympoly([(28, 0.5), (24, 3.0), (14, 3.5), (12, 0.5)]), 6,
                   [(12.5, 0, -0.8), (12.5, -0.55, 0, 22), (12.5, 0.6, 0, 15)])
    K.paint(m, 19.5, 0.5, "dark")
    K.paint(m, 19.5, -0.5, "dark")
    m.anchor("seat", 19.5, 0)
    for s in (1, -1):
        # thin violet seams: wing leading edge and the W trailing edge
        B.seam_line(m, [(-3.5, 10.5 * s), (-18.5, 26.0 * s)])
        B.seam_line(m, [(-23.5, 26.5 * s), (-21.5, 18.5 * s), (-35, 10.5 * s)], mat=VIO)
        # panel joints on the wing
        B.seam_line(m, [(-8, 12 * s), (-22, 21 * s)], mat=VIO)
        B.seam_line(m, [(-14, 10 * s), (-20, 15 * s)], mat=BLK2)
        # small flush intake grille on each shoulder
        g = rect(m, 4, 10, *sym(s, 4.5, 7.5))
        m.paint_top(g, BLK2)
        m.paint_top(g & H.grid_mod(m, "x", 2), VIO)
        # concealed nose guns
        K.paint(m, 30.5, 3.0 * s, "dark")
        K.paint(m, 31.5, 2.5 * s, SEAM)
        m.anchor("muzzle", 32, 2.5 * s)
        # canted twin tails (outward V)
        for k in range(11):
            z = 5 + k
            yy = 5.0 + k * 0.65
            xa, xb = -42 + k * 1.0, -26 - k * 0.7
            blk(m, xa, xb, *sym(s, yy, yy + 1.5), z, z + 1, BLK if k % 4 else BLK2)
        for k in range(11):
            K.v(m, -26.5 - k * 0.7, (5.5 + k * 0.65) * s, 5 + k, SEAM if k > 1 else VIO)
        blk(m, -32, -27 - 10 * 0.7, *sym(s, 11.5, 13), 15, 16, VIO)
        # wingtip edge
        B.seam_line(m, [(-19.5, 27 * s), (-24.5, 27 * s)], mat=VIO)
    B.seam_line(m, [(-24, 0.5), (8, 0.5)], mat=VIO)
    m.paint_top(rect(m, -12, -8, -15, -13), "orange")                    # repaint accent
    # weapons bay outline (flush, matte)
    B.flush_hatch(m, -14, 2, -3, 3, frame=BLK2, hot=False, mat=BLK)
    # --- platypus exhaust slot --------------------------------------------------
    for yy in (2.5, -2.5):
        B.quiet_engine(m, -41, yy, 2.5, 4, 2, depth=5)
    B.umbra_walls(m, -41, 42, seam_row=1, seams=6)
    B.flush_hatch(m, 2, 7, 5, 7.5, hot=False)
    m.anchor("door", 4.5, 7.5)
    m.anchor("tractor", -6, 0)
    B.nav_lamps(m, -21.5, 26.5, -39.5, 0)
    cargo_points(m, [(-10, 10), (-10, -10), (-18, 14), (-18, -14), (-4, 5), (-4, -5)])
    return m


# --------------------------------------------------------------- swift


def swift():
    """Helix small canard-delta racer / interceptor: a needle fuselage with
    a big bubble canopy, broad delta wings with cyan racing chevrons,
    small canards, one raked dorsal fin and a main engine flanked by two
    boost thrusters."""
    m = V.Model(80, 54, 20)
    X.body(m, [(-38, 3.6, 3.5, 7.0, 10.0), (-32, 5.5, 2.5, 7.0, 11.0), (-14, 6.4, 2.0, 7.0, 11.5),
               (4, 5.8, 2.5, 7.0, 11.0), (18, 4.2, 3.5, 7.0, 9.8), (30, 2.2, 5.0, 7.0, 8.6),
               (38, 0.8, 6.2, 7.0, 7.6)], "helix_white", p=2.3)
    X.body(m, [(-34, 3.0, 1.0, 3.5, 4.5), (-8, 4.5, 0.5, 3.0, 4.5), (16, 2.5, 2.0, 4.0, 5.0)], "helix_white2", p=2.0)
    # --- delta wings -------------------------------------------------------
    for s in (1, -1):
        p = [(8, 5), (-27, 24), (-33, 24), (-35, 5)]
        wm = X.wing(m, s, p, 4, 6)
        x, y = m.xy()
        ay = y * s
        lb, xe = lead_edge(m, wm, (8, 5), (-27, 24), s, 1.5, "helix_cyan")
        # racing chevrons
        ch = wm & (x < xe - 3) & (ay > 7) & (ay < 21)
        i = np.floor(x - (ay * -0.0))
        m.paint_top(ch & ((np.abs(x - (-14 - (ay - 7) * 0.4)) < 0.7) | (np.abs(x - (-18 - (ay - 7) * 0.4)) < 0.7)),
                    "helix_cyan")
        F.trail_edge(m, wm, (-33, 24), (-35, 5), s, 1.2, "helix_white2")
        m.paint_top(wm & (np.abs(ay - 14) < 0.5) & (x < -31), "gunmetal2")
        m.paint_top(wm & (np.abs(ay - 19) < 0.5) & (x < -31), "gunmetal2")
        if s > 0:                                                          # repaint flash
            m.paint_top(wm & (x > -26) & (x < -21) & (np.abs(ay - 10) < 0.7), "orange")
        # wingtip fence with lamp
        X.fin(m, [(-34, 6), (-26, 6), (-30, 9), (-34, 9.5)], 23.5 * s, thick=1.0, cant=0.0, z_root=6)
        # canards
        X.wing(m, s, [(25, 3), (17, 11.5), (14, 11.5), (14, 3)], 7, 8, taper=False)
        lead_edge(m, X.poly2d(m, mir([(25, 3), (17, 11.5), (14, 11.5), (14, 3)], s)), (25, 3), (17, 11.5), s, 1.2,
                  "helix_cyan")
        # pulse lasers in the wing roots
        t = X.laser(m, 2, 20, 6.5 * s, 5, r=0.8)
        m.anchor("muzzle", t, 6.5 * s)
        # flank intakes
        lip = rect(m, -6, 2, *sym(s, 4.5, 7))
        K.raise_top(m, lip & (m.heights() > 6), "helix_white2")
    # --- bubble canopy and fairing ----------------------------------------
    X.canopy(m, 12.0, 0, 10, 9.0, 4.6, 5.2, ribs=(-3.0,), seed=61)
    m.anchor("seat", 10.5, 0)
    X.body(m, [(-16, 0.5, 10, 11, 12), (-8, 3.4, 10, 11, 14), (0, 3.8, 10, 11, 14.5), (4, 3.5, 10, 11, 14)],
           "helix_white", p=2.2)
    # --- dorsal fin -----------------------------------------------------------
    X.fin(m, [(-38, 10), (-24, 11), (-31, 18.5), (-37, 19)], 0, thick=2.0, tip="lamp_white")
    # --- top detailing: racing stripes, seams, nose ---------------------------
    x, y = m.xy()
    hull = X.white_top(m)
    for s in (1, -1):
        X.stripe(m, -36, 34, lambda xx, s=s: s * (1.6 + max(0.0, (6 - xx) * 0.03) if xx < 6 else s * 1.6),
                 "helix_cyan", width=1.0, mask=hull)
        X.blister(m, -12, 4.0 * s, 1.0)
    X.top_seams(m, [-26.5, -20.5, 22.5, 28.5])
    K.vent(m, -22, -1, -16, 1, slat="helix_white2", gap="dark", axis="x")
    m.cylinder((32, 0, 7.0), 1.7, 1.0, "x", "helix_cyan")
    K.v(m, 39.5, 0, 7, "helix_glow")
    # --- engines -----------------------------------------------------------
    H.bell(m, -41, 0, 7.0, 3.4, length=4, housing="helix_white2")
    m.anchor("engine", -41, 0)
    for s in (1, -1):
        H.bell(m, -38, 5.0 * s, 4.5, 2.0, length=3, housing="helix_white2")
        m.anchor("engine", -38, 5.0 * s)
    X.skin(m, -38, 38, stripe_z=7, seams=5, lit=None, low=3, seed=62)
    X.hatch(m, -6, 1, 1, 6, 3, 8)
    m.anchor("door", -2.5, 6.5)
    m.anchor("tractor", -6, 0)
    T.nav_lamps(m, -30.5, 23.0, -36.5, 0, zt=19)
    cargo_points(m, [(-14, 14), (-14, -14), (-24, 18), (-24, -18), (-4, 10), (-4, -10)])
    return m


MODELS = {
    "vx_ship_talon": talon,
    "vx_ship_lancer": lancer,
    "vx_ship_gemini": gemini,
    "vx_ship_nightjar": nightjar,
    "vx_ship_vesper": vesper,
    "vx_ship_swift": swift,
}

M_PER_VOX = {"vx_ship_talon": 0.18, "vx_ship_lancer": 0.27, "vx_ship_gemini": 0.18,
             "vx_ship_nightjar": 0.27, "vx_ship_vesper": 0.18, "vx_ship_swift": 0.18}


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
        print("%-18s %dx%dx%d voxels, max h %d, anchors %s %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()},
            " ".join(F.check(m, man)) or "OK"))


if __name__ == "__main__":
    main(sys.argv[1:])
