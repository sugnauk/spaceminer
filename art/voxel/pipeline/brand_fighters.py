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


MODELS = {
    "vx_ship_lancer": lancer,
    "vx_ship_nightjar": nightjar,
}

M_PER_VOX = {"vx_ship_lancer": 0.27, 
             "vx_ship_nightjar": 0.27, }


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
