"""Beltbreaker player-faction warships (concept sheet factions_a): fighter,
gunship, frigate, carrier, battleship and a point-defence turret, in the
player hull style (hulls.py / hulls_t45.py) but darker and more armoured:
white / light-grey plates over gunmetal structure, orange livery bands,
blue thruster bells, blue and amber lit ports. Run from the repo root:

    python3 art/voxel/pipeline/warships.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_war_fighter     22 x 18   swept-wing interceptor, twin engines, tail fin
  vx_war_gunship     36 x 26   twin gun nacelles, cockpit, dorsal turret
  vx_war_frigate     64 x 30   bow guns, turrets fore and aft, bridge tower
  vx_war_carrier    110 x 50   flight deck, island + crane, lit hangars, gantry
  vx_war_battleship 140 x 52   twin forward main guns, stacked turrets
  vx_war_pdturret    14 x 14   point-defence turret (base + twin barrel)

Manifest anchors (game px, sprite-local):
  engine   one per thruster bell, on the rear face
  muzzle   weapon tips (main guns first, at most 8)
  lights   nav lamps: port red, starboard green, white tail
  bays     (carrier) launch points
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
import kit_war as W  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from hulls import sym, nav_lamps  # noqa: E402


def muzzles(m, pts, limit=8):
    for (px, py) in pts:
        if len(m.anchors.get("muzzle", [])) < limit:
            m.anchor("muzzle", px, py)


# ---------------------------------------------------------------- fighter


def fighter():
    m = V.Model(22, 18, 12)
    # Heights: fuselage 5, spine 6, canopy 7, wings 3..4, tail fin 10.
    m.polygon([(-8, -2), (4, -2), (9, -0.6), (9, 0.6), (4, 2), (-8, 2)], 0, 0.9, "gunmetal")
    m.polygon([(-9, -2.6), (3, -2.6), (10.5, -0.7), (10.5, 0.7), (3, 2.6), (-9, 2.6)], 1, 4.9, "white")
    x, y = m.xy()
    fus = m.heights() > 0
    # nose: white2 tip, orange chevron stripes
    K.cut_above(m, fus & (x > 6), 4)
    K.cut_above(m, fus & (x > 8.5), 3)
    m.paint_top(fus & (x > 8.5), "white2")
    m.paint_top(fus & (np.abs(y) > 0.9) & ((np.abs(x - 6.5) < 0.6) | (np.abs(x - 4.5) < 0.6)), "orange")
    K.paint(m, 9.5, 0, "dark")
    # dark spine and canopy
    blk(m, -8, 3, -1.5, 1.5, 5, 6, "white2")
    m.paint_top(rect(m, -8, 0, -0.5, 0.5), "gunmetal")
    blk(m, 0, 4, -1, 1, 5, 7, "glass")
    K.v(m, 3.5, 0.5, 6, "cyan_dim")
    K.v(m, 0.5, -0.5, 6, "gunmetal2")
    K.v(m, 0.5, 0.5, 6, "gunmetal2")
    m.paint_top(rect(m, -8, 0, -1.5, 1.5) & H.grid_mod(m, "x", 3), "dark")
    for s in (1, -1):
        # main swept wings with an orange panel
        wing = C.poly2d(m, C.mir([(2, 2.5), (-3.5, 8.6), (-6, 8.6), (-5.5, 2.5)], s))
        C.layers(m, wing, 2, 4, "white")
        inner = C.poly2d(m, C.mir([(0, 3.5), (-3.5, 7.4), (-4.8, 7.4), (-4.4, 3.5)], s))
        m.paint_top(inner & wing, "orange")
        m.paint_top(H.ring(wing) & (np.abs(y) > 3), "white2")
        # tail wings
        tw = C.poly2d(m, C.mir([(-6, 2.5), (-8.5, 5.6), (-10, 5.6), (-10, 2.5)], s))
        C.layers(m, tw, 3, 5, "white")
        m.paint_top(tw & (np.abs(y) > 3.5) & (np.abs(y) < 4.6), "orange")
        # wing-root cannons
        K.line(m, [(-1, 3.5 * s), (8, 3.5 * s)], 2, "steel")
        K.v(m, 1.5, 3.5 * s, 2, "gunmetal")
        K.v(m, 8, 3.5 * s, 2, "ember")
        m.anchor("muzzle", 8.5, 3.5 * s)
        # intake cheeks
        blk(m, -3, 3, *sym(s, 2, 3), 1, 5, "gunmetal")
        K.v(m, 2.5, 2.5 * s, 4, "dark")
    # vertical tail fin (white, orange top)
    for k, (fa, fb) in enumerate(((-10, -4), (-10, -5), (-10, -6), (-9.5, -7), (-9, -8))):
        blk(m, fa, fb, -0.5, 0.5, 6 + k, 7 + k, "white" if k < 3 else "orange")
    # engine block and twin bells
    blk(m, -9, -6, -2.6, 2.6, 1, 6, "gunmetal")
    for s in (1, -1):
        H.bell(m, -11, 1.5 * s, 3, 1.7, length=2)
        m.anchor("engine", -11, 1.5 * s)
    H.walls(m, -8, 9, lambda xx, z: "gunmetal2" if z == 1 else ("orange" if z == 3 and -6 < xx < -2 else None))
    nav_lamps(m, -4.5, 8.0, -9.5, 0, zt=11)
    return m


# ---------------------------------------------------------------- gunship


def gunship():
    m = V.Model(36, 26, 16)
    # Heights: keel 2, hull 8, cockpit 10, nacelles 8, turret 11, mast 15.
    m.polygon([(-14, -3.5), (10, -3.5), (14, -2), (14, 2), (10, 3.5), (-14, 3.5)], 0, 1.9, "gunmetal")
    m.polygon([(-14, -4), (9, -4), (14, -2), (14, 2), (9, 4), (-14, 4)], 2, 7.9, "white")
    x, y = m.xy()
    # cockpit: raised white block, glass front
    H.armour(m, 1, 11, -3, 3, 8, 10, under=None)
    scr = rect(m, 7, 11, -2.5, 2.5)
    K.cut_above(m, scr, 9)
    m.paint_top(scr, "glass")
    m.paint_top(scr & (np.abs(y) < 0.6), "white2")
    K.paint(m, 10.5, 1.5, "cyan_dim")
    K.paint(m, 8.5, -1.5, "engine_dim")
    # nose: gunmetal chin with an orange cap and the chin gun
    H.armour(m, 10, 15, -2.5, 2.5, 1, 6, mat="gunmetal", trim="gunmetal2", under=None)
    H.panel(m, 10, 14, -2, 2, "orange")
    K.line(m, [(12, 0), (17.6, 0)], 2, "steel")
    K.v(m, 14.5, 0, 2, "gunmetal")
    K.v(m, 17.5, 0, 2, "ember")
    # spine: orange livery band, dark vents
    H.panel(m, -6, -1, -4, 4, "orange", seam=[-3.5])
    H.armour(m, -14, -7, -4, 4, 8, 9, mat="gunmetal", trim="gunmetal2", under=None)
    W.top_ports(m, rect(m, -14, -7, -4, 4), seed=4, density=0.5)
    for s in (1, -1):
        # pylon and nacelle
        blk(m, -9, 5, *sym(s, 4, 5), 2, 6, "gunmetal")
        H.armour(m, -13, 7, *sym(s, 5, 10), 1, 8)
        H.panel(m, -6, -2, *sym(s, 5, 10), "orange", seam=[-4.5])
        x, y = m.xy()
        nac = rect(m, -13, 7, *sym(s, 5, 10))
        m.paint_top(nac & ((np.abs(x + 9.5) < 1) | (np.abs(x - 2.5) < 0.6)), "gunmetal")
        W.plate_detail(m, nac & (m.heights() == 8) & ~rect(m, -6, -2, -99, 99), seed=5 + s, density=0.06)
        K.cut_above(m, nac & (x > 4) & (np.abs(y) > 8), 6)
        # nacelle nose: gunmetal cap with an amber intake eye
        blk(m, 7, 9, *sym(s, 5.5, 9.5), 2, 7, "gunmetal")
        K.v(m, 8.5, 7.5 * s, 4, "window")
        K.v(m, 8.5, 7.5 * s, 5, "window_dim")
        K.v(m, 8.5, 6.5 * s, 4, "furnace")
        m.paint_top(rect(m, 7, 9, *sym(s, 6, 9)), "gunmetal2")
        # under-nacelle cannon
        tip = W.cannon(m, 3, 17, 8.5 * s, 2.5, r=1.1, rings=3, sleeve=3)
        m.anchor("muzzle", tip + 0.5, 8.5 * s)
        # rear wing angled out, white with an orange stripe
        wing = C.poly2d(m, C.mir([(-6, 10), (-10, 13), (-14, 13), (-12, 10)], s))
        C.layers(m, wing, 2, 4, "white")
        m.paint_top(wing & (np.abs(y) > 11) & (np.abs(y) < 12), "orange")
        m.paint_top(H.ring(wing) & (np.abs(y) > 10.5), "white2")
        # nacelle bell
        blk(m, -15, -12, *sym(s, 5, 10), 1, 8, "gunmetal")
    m.anchor("muzzle", 18, 0)
    C.bells(m, -18, [(7.5, 4.5, 2.4), (-7.5, 4.5, 2.4), (0, 4.5, 2.6)], length=3)
    # dorsal turret and mast
    m.paint_top(rect(m, -6, -1, -4, 4), "orange")
    tips = W.wturret(m, -2, 0, 8, w=5, l=6, h=2, barrel=6, gap=0.8)
    muzzles(m, tips)
    H.mast(m, -10.5, 1.5, 8, 6, bars=((3, 1),), mat="white2")
    H.hull_walls(m, -14, 14, 8, seams=4, lit=5, seed=2)
    W.lit_ports(m, -12, 6, 5, only=("white",), step=3, seed=3)
    nav_lamps(m, -12.5, 12.5, -13.5, 0)
    return m


# ---------------------------------------------------------------- frigate


def frigate():
    m = V.Model(64, 30, 24)
    # Heights: keel 3, core 9, plates 11, sponsons 6, front turret 15,
    # superfiring turret 16, tower 15 / bridge 18, masts 23.
    m.polygon([(-28, -8), (22, -8), (30, -4), (30, 4), (22, 8), (-28, 8)], 0, 2.9, "gunmetal")
    m.polygon([(-28, -7), (22, -7), (28, -3), (28, 3), (22, 7), (-28, 7)], 1, 8.9, "gunmetal2")
    W.plate_run(m, [(18, 29, "white"), (10, 18, "white"), (-2, 7, "white"),
                    (-14, -4, "white"), (-25, -16, "white")], -8, 8, 1, 11, seed=1)
    W.plate_detail(m, m.heights() == 11, seed=2, density=0.05)
    for s in (1, -1):
        H.panel(m, -13, -7, *sym(s, 3, 8), "orange", seam=[-10.5])
    x, y = m.xy()
    # bow chamfer and orange band
    K.cut_above(m, (x > 22) & (np.abs(y) > 8 - (x - 22) * 0.9), 0)
    K.cut_above(m, (x > 25), 9)
    K.cut_above(m, (x > 27), 7)
    m.paint_top((x > 13) & (x < 16) & (m.heights() == 11), "orange")
    H.walls(m, 13, 16, lambda xx, z: "orange" if z >= 3 else None, only=("white", "white2"))
    m.paint_top((x > 25) & (x < 29) & (m.heights() >= 7) & (np.abs(y) < 5), "gunmetal")
    # bow guns
    for s in (1, -1):
        W.cannon(m, 24, 32, 2.5 * s, 3.5, r=1.1, rings=3, sleeve=2)
    # lower side sponsons with orange brackets
    for s in (1, -1):
        for (a, b) in ((2, 12), (-20, -8)):
            H.armour(m, a, b, *sym(s, 8, 12), 1, 6, mat="white")
            H.walls(m, b - 3, b - 1, lambda xx, z: "orange" if z >= 1 else None, only=("white", "white2", "gunmetal"), sides=(s,))
        H.panel(m, -17, -14, *sym(s, 8, 11), "orange")
        W.lit_ports(m, -26, 28, 7, step=2, seed=5 + s, sides=(s,))
    # turrets
    tips = W.wturret(m, 20, 0, 11, w=6, l=7, h=3, barrel=8)
    muzzles(m, tips)
    blk(m, 7, 13, -3.5, 3.5, 11, 13, "gunmetal")                           # barbette
    tips = W.wturret(m, 10, 0, 13, w=5, l=6, h=2, barrel=7)
    muzzles(m, tips)
    tips = W.wturret(m, -20, 0, 11, w=6, l=7, h=3, barrel=6, angle=np.pi)
    muzzles(m, tips)
    for s in (1, -1):
        t = W.wturret(m, 7, 10.5 * s, 6, w=3, l=4, h=2, barrel=4, gap=0, stripe=False)
        muzzles(m, t)
    # bridge tower: gunmetal base, white stack, glass bridge, masts
    H.armour(m, -6, 6, -5, 5, 11, 14, mat="gunmetal", trim="gunmetal2", under=None)
    H.armour(m, -5, 3, -4, 4, 14, 16)
    C.bridge(m, -3, 5, -3.5, 3.5, 16, 18, glass_len=3, seed=4)
    H.panel(m, -5, -3, -4, 4, "orange")
    H.mast(m, -1.5, 2.0, 18, 5, bars=((2, 2),), mat="white2")
    H.mast(m, -3.5, -2.0, 16, 4, bars=((2, 1),), mat="steel", lamp="lamp_red")
    K.dish(m, -8.5, 0, 11, r=1.6)
    W.lit_ports(m, -6, 6, 12, only=("gunmetal", "gunmetal2"), step=2, seed=9)
    # engine block
    H.armour(m, -31, -25, -9, 9, 0, 13, mat="white")
    H.panel(m, -30, -26, -8, -5, "orange")
    H.panel(m, -30, -26, 5, 8, "orange")
    W.engine_glow(m, -30, -26, -4, 4)
    C.bells(m, -32, [(4.5, 4, 2.8), (-4.5, 4, 2.8), (4.5, 9.5, 2.6, 1), (-4.5, 9.5, 2.6, 1)], length=3)
    H.hull_walls(m, -31, -25, 13, seams=3)
    H.hull_walls(m, -26, 29, 11, seams=5, lit=8, seed=6)
    W.wall_detail(m, -26, 29, seed=7)
    nav_lamps(m, 4.5, 11.5, -29.5, 0)
    return m


# ---------------------------------------------------------------- carrier


def carrier():
    m = V.Model(110, 50, 32)
    # Heights: lower hull 3, hangar core 10, deck 12 (+lip 13), bow pods 14,
    # island 20 / 24 / bridge 27, masts 31, gantry 17.
    XD0, XD1, YD = -42, 34, 16
    m.polygon([(-50, -15), (44, -15), (52, -11), (52, 11), (44, 15), (-50, 15)], 0, 0.9, "gunmetal")
    m.polygon([(-50, -16), (44, -16), (50, -12), (50, 12), (44, 16), (-50, 16)], 1, 2.9, "gunmetal2")
    blk(m, -50, 46, -13, 13, 3, 10, "gunmetal2")                           # hangar core
    blk(m, XD0, XD1, -YD, YD, 10, 11, "gunmetal")                           # deck slab
    blk(m, XD0, XD1, -YD, YD, 11, 12, "deck")
    x, y = m.xy()
    deck = rect(m, XD0, XD1, -YD, YD)
    m.paint_top(deck & H.grid_mod(m, "x", 8), "deck2")
    m.paint_top(deck & (np.abs(y + 2) < 0.6) & (np.mod(np.floor(x), 4) < 2), "hazard")
    m.paint_top(deck & (np.abs(np.abs(y + 2) - 5) < 0.5) & (np.mod(np.floor(x), 6) < 3), "white2")
    m.paint_top(deck & (np.abs(y - 9) < 0.5) & (np.mod(np.floor(x), 3) == 0), "hazard")
    K.chevrons(m, XD0 + 1, -7, XD0 + 6, 3, yc=-2, period=1, point=1)
    # raised deck lip in orange / white blocks
    lip = deck & (np.abs(y) > YD - 2) & ~((x > -16) & (x < 10) & (y > 0))
    W.deck_edge(m, lip & (x > XD0 + 1), 1, 3)
    # lift elevators with lit rims (launch bays)
    for bx in (-28, -6, 16):
        mouth = rect(m, bx - 4, bx + 4, -14, -8)
        K.cut_above(m, mouth, 11)
        m.paint_top(mouth, "dark")
        m.paint_top(mouth & H.grid_mod(m, "x", 2), "gunmetal2")
        rim = H.ring(rect(m, bx - 5, bx + 5, -15, -7)) & ~mouth
        m.paint_top(rim, "white2")
        m.paint_top(rim & H.grid_mod(m, "x", 2), "window")
        m.anchor("bays", bx, -11)
    m.anchor("bays", XD1 - 2, -2)
    for (px, py, a) in ((-36, 7, 0.0), (-30, 11, 0.0), (8, -2, 0.0), (24, 6, 0.3)):
        W.parked_craft(m, px, py, 12, a)
    # --- hangar sides: open bays under the deck, lit amber -----------------
    for s in (1, -1):
        for (a, b) in ((-40, -26), (-24, -10), (-8, 6), (8, 20)):
            inner = rect(m, a, b, -99, 99)
            # interior wall at |y| = 13 (already gunmetal2), lit rows
            def fn(xx, z, a=a):
                c = int(np.floor(xx))
                if z == 9:
                    return "lamp_amber" if c % 4 == 0 else "gunmetal"
                if z in (5, 6, 7):
                    return "window" if (c + z) % 5 == 0 else ("window_dim" if c % 3 else "dark")
                if z == 4:
                    return "dark"
                return None
            H.walls(m, a, b, fn, only=("gunmetal2",), sides=(s,), z0=3, z1=10)
            blk(m, a, b, *sym(s, 13, 16), 3, 4, "deck2")                  # hangar floor
            m.paint_top(rect(m, a, b, *sym(s, 15, 16)) & H.grid_mod(m, "x", 2), "hazard")
        for px in (-42, -26, -10, 6, 20):                                   # pillars
            blk(m, px, px + 2, *sym(s, 13, 16), 3, 10, "gunmetal")
        # forward and aft white armour skirts covering the hangar ends
        H.armour(m, 20, 34, *sym(s, 12, 17), 1, 12, mat="white")
        H.panel(m, 24, 28, *sym(s, 13, 17), "orange")
        H.armour(m, -50, -40, *sym(s, 12, 17), 1, 12, mat="white")
    # --- bow: twin armoured prow pods -------------------------------------
    for s in (1, -1):
        H.armour(m, 33, 52, *sym(s, 1.5, 15), 1, 14)
        x, y = m.xy()
        pod = rect(m, 33, 52, *sym(s, 1.5, 15))
        K.cut_above(m, pod & (x > 46) & (np.abs(y) > 12), 0)
        K.cut_above(m, pod & (x > 48), 11)
        K.cut_above(m, pod & (x > 50), 8)
        m.paint_top(pod & (x > 48), "white2")
        H.panel(m, 39, 44, *sym(s, 1.5, 15), "orange", seam=[41.5])
        H.walls(m, 39, 44, lambda xx, z: "orange" if z >= 3 else None, only=("white", "white2"), sides=(s,))
        top_dark = rect(m, 34, 38, *sym(s, 4, 12))
        K.raise_top(m, top_dark, "gunmetal")
        W.top_ports(m, top_dark, seed=7 + s, density=0.5)
        # front face: dark recess with amber lit eyes
        H.wall_x(m, *sym(s, 2, 14), lambda yy, z: ("window" if (int(np.floor(abs(yy))) % 4 == 1 and z in (4, 5)) else
                                                 ("dark" if 3 <= z <= 6 else None)),
                 only=("white", "white2"), front=True)
    blk(m, 44, 52, -1.5, 1.5, 1, 6, "gunmetal")
    W.lit_ports(m, -50, 50, 7, only=("white",), step=2, seed=11)
    H.hull_walls(m, 20, 52, 12, seams=4, seed=12)
    W.wall_detail(m, 20, 52, seed=17)
    # --- island: stepped tower on the port deck edge, crane, masts ---------
    H.armour(m, -16, 10, 5, 17, 12, 19)
    H.panel(m, -14, -8, 6, 16, "orange", seam=[-11.5])
    W.plate_detail(m, rect(m, -7, 10, 5, 17) & (m.heights() == 19), seed=31, density=0.08)
    H.armour(m, -12, 6, 7, 16, 19, 23, mat="gunmetal", trim="gunmetal2", under=None)
    W.lit_ports(m, -12, 6, 21, only=("gunmetal",), step=2, seed=13, blue=0.8)
    C.bridge(m, -8, 7, 8, 15, 23, 26, glass_len=4, seed=14)
    H.panel(m, -8, -5, 8, 15, "orange")
    H.mast(m, -4.5, 12.5, 26, 5, bars=((2, 2), (4, 1)), mat="white2")
    H.mast(m, -6.5, 9.5, 26, 4, bars=((2, 1),), mat="steel", lamp="lamp_red")
    K.dish(m, 1.5, 11.5, 26, r=1.8)
    H.hull_walls(m, -16, 10, 19, seams=3, lit=16, seed=15, band=False)
    H.walls(m, -16, 10, lambda xx, z: "orange" if z == 14 and int(np.floor(xx)) % 4 else None, only=("white", "white2"))
    C.crane(m, (-13, 13), (12, 23), 23, 4)
    # deck turret and PD
    tips = W.wturret(m, 26, 8, 12, w=6, l=7, h=3, barrel=7)
    muzzles(m, tips)
    tips = W.wturret(m, -36, -9, 12, w=4, l=5, h=2, barrel=5, angle=np.pi * 0.85, stripe=False)
    muzzles(m, tips)
    # --- side gantry (starboard aft) ---------------------------------------
    W.gantry(m, -40, -28, -1, 16, 22, 0, 16, reach=3)
    # --- engines -------------------------------------------------------------
    H.armour(m, -51, -42, -16, 16, 0, 16, mat="gunmetal", trim="gunmetal2", under=None)
    H.armour(m, -50, -43, -12, 12, 16, 18, mat="white", under=None)
    for s in (1, -1):
        H.panel(m, -50, -44, *sym(s, 13, 16), "orange")
    W.engine_glow(m, -49, -44, -8, 8)
    C.bells(m, -55, [(5, 5, 3.4), (-5, 5, 3.4), (12.5, 5, 3.0), (-12.5, 5, 3.0),
                     (5, 12, 3.2, 1), (-5, 12, 3.2, 1)], length=4)
    W.lit_ports(m, -51, -42, 12, only=("gunmetal",), step=2, seed=16)
    nav_lamps(m, -44.5, 16.5, -46.5, 0)
    return m


# ------------------------------------------------------------- battleship


def battleship():
    m = V.Model(140, 52, 40)
    # Heights: keel 4, core 13, plates 15, sponsons 10, bow 15, turrets
    # 18/21, tower 22 / 26 / bridge 29, masts 37. Main guns centred z 6.
    m.polygon([(-62, -13), (44, -13), (54, -9), (54, 9), (44, 13), (-62, 13)], 0, 3.9, "gunmetal")
    m.polygon([(-62, -11), (44, -11), (52, -7), (52, 7), (44, 11), (-62, 11)], 1, 12.9, "gunmetal2")
    W.plate_run(m, [(26, 52, "white"), (10, 24, "white"), (-4, 8, "white"), (-6, -4, "gunmetal"), (-22, -6, "white"),
                    (-40, -24, "white"), (-56, -42, "white")], -12, 12, 1, 15, seed=21)
    x, y = m.xy()
    # bow: chamfered, orange band across
    K.cut_above(m, (x > 40) & (np.abs(y) > 12 - (x - 40) * 0.8), 0)
    K.cut_above(m, (x > 46), 12)
    K.cut_above(m, (x > 49), 9)
    band = (x > 30) & (x < 36)
    m.paint_top(band & (m.heights() == 15), "orange")
    m.paint_top(band & (m.heights() == 15) & (np.abs(x - 33) < 0.5), "orange2")
    H.walls(m, 30, 36, lambda xx, z: "orange" if z >= 4 else None, only=("white", "white2"))
    m.paint_top((x > 46) & (m.heights() >= 9) & (m.heights() < 15), "white2")
    W.plate_detail(m, (m.heights() == 15) & ~band, seed=22, density=0.05)
    # --- main guns: dark housings under the bow, twin long cannons --------
    for s in (1, -1):
        blk(m, 36, 50, *sym(s, 2, 11), 2, 10, "gunmetal")
        blk(m, 46, 50, *sym(s, 3, 10), 3, 9, "gunmetal2")
        tip = W.cannon(m, 47, 67, 6.5 * s, 6, r=2.2, rings=4, sleeve=5, flash=3)
    for s in (1, -1):
        m.anchor("muzzle", 67, 6.5 * s)
    for s in (1, -1):
        m.cylinder((52, 3 * s, 9.5), 1.0, 12.0, "x", "steel")             # coaxial guns
        m.cylinder((60, 3 * s, 9.5), 1.4, 1.0, "x", "gunmetal2")
        K.v(m, 63.5, 3 * s, 9, "furnace")
    # --- side sponsons, orange crate row, round port module ---------------
    for s in (1, -1):
        for (a, b) in ((14, 30), (-20, -6)):
            H.armour(m, a, b, *sym(s, 11, 17), 1, 10, mat="white")
            for bx in (a + 1, b - 3):
                H.walls(m, bx, bx + 2, lambda xx, z: "orange" if z >= 1 else None, only=("white", "white2", "gunmetal"), sides=(s,))
            blk(m, a + 2, b - 2, *sym(s, 13, 16), 0, 1, "orange2")
        H.panel(m, 18, 24, *sym(s, 12, 16), "orange", seam=[21.5])
        for k, cx in enumerate((-56, -49, -42, -35)):
            C.container(m, cx, cx + 7, *sym(s, 11, 18), 3, 11, body="orange", seed=k + (s > 0) * 7)
        m.cylinder((-28, 11 * s if s > 0 else -17, 8), 4.6, 6.0, "y", "gunmetal")
        m.cylinder((-28, 16 * s if s > 0 else -17, 8), 3.2, 1.0, "y", "steel2")
        xg, yg, zg = m._grid()
        m.fill((np.hypot(xg + 28, zg - 8) < 1.8) & (yg * s > 16) & (yg * s < 17.2), "cyan_dim", only_solid=True)
        K.paint(m, -28, 16.5 * s, "cyan")
        W.lit_ports(m, -60, 52, 11, step=2, seed=30 + s, sides=(s,))
        W.lit_ports(m, -60, 52, 7, step=3, seed=40 + s, sides=(s,), blue=0.3)
    # --- turret stacks ----------------------------------------------------
    tips_main = []
    for s in (1, -1):
        tips_main += W.wturret(m, 40, 5 * s, 15, w=6, l=7, h=3, barrel=8, gap=1.0)
    blk(m, 14, 24, -5, 5, 15, 18, "gunmetal")                              # barbette
    H.armour(m, 14, 24, -5, 5, 15, 18, mat="gunmetal", trim="gunmetal2", under=None)
    tips_super = W.wturret(m, 19, 0, 18, w=8, l=9, h=3, barrel=11, gap=1.5, thick=True)
    # aft superstructure: stepped tower
    H.armour(m, -40, -8, -9, 9, 15, 19, mat="white")
    H.panel(m, -30, -24, -8, 8, "orange", seam=[-27.5])
    H.armour(m, -34, -14, -7, 7, 19, 23, mat="gunmetal", trim="gunmetal2", under=None)
    W.lit_ports(m, -34, -14, 21, only=("gunmetal",), step=2, seed=51, blue=0.8)
    H.armour(m, -30, -18, -6, 6, 23, 27, mat="white", under=None)
    C.bridge(m, -27, -16, -5, 5, 27, 30, glass_len=4, seed=52)
    H.mast(m, -24.5, 3.5, 30, 7, bars=((2, 2), (5, 1)), mat="white2")
    H.mast(m, -26.5, -3.0, 30, 5, bars=((2, 1),), mat="steel", lamp="lamp_red")
    K.dish(m, -21, 0, 30, r=2.0)
    tips_tower = W.wturret(m, -10, 0, 19, w=6, l=7, h=3, barrel=8)
    tips_mid = W.wturret(m, 1, 0, 15, w=7, l=8, h=3, barrel=9, gap=1.2)
    tips_aft = W.wturret(m, -47, 0, 15, w=6, l=7, h=3, barrel=7, angle=np.pi)
    for s in (1, -1):
        W.wturret(m, -34, 7.5 * s, 19, w=3, l=4, h=2, barrel=4, gap=0, stripe=False)
    muzzles(m, tips_super + tips_main + tips_mid + tips_tower[:0] + tips_aft[:1])
    # --- engines ------------------------------------------------------------
    H.armour(m, -66, -56, -16, 16, 0, 20, mat="gunmetal", trim="gunmetal2", under=None)
    H.armour(m, -64, -56, -12, 12, 20, 22, mat="white", under=None)
    for s in (1, -1):
        H.panel(m, -65, -57, *sym(s, 10, 15), "orange", seam=[-61.5])
    W.engine_glow(m, -63, -58, -9, 9)
    C.bells(m, -70, [(5, 5, 3.6), (-5, 5, 3.6), (13, 5, 3.4), (-13, 5, 3.4),
                     (5, 13, 3.4, 1), (-5, 13, 3.4, 1)], length=5)
    W.lit_ports(m, -66, -56, 15, only=("gunmetal",), step=2, seed=60)
    H.hull_walls(m, -60, 52, 15, seams=6, seed=61)
    W.wall_detail(m, -60, 52, seed=62)
    nav_lamps(m, -4.5, 17.5, -60.5, 0)
    return m


# ------------------------------------------------------------- PD turret


def pdturret():
    m = V.Model(14, 14, 9)
    # gunmetal octagonal base, white housing ring, gun block, twin barrels
    m.cylinder((0, 0, 0), 5.3, 2.0, "z", "gunmetal")
    m.cylinder((0, 0, 1), 5.6, 1.0, "z", "gunmetal2")
    m.cylinder((0, 0, 2), 4.4, 2.0, "z", "white")
    x, y = m.xy()
    rr = np.hypot(x, y)
    a = np.arctan2(y, x)
    m.paint_top((rr < 4.4) & (rr > 3.4), "white2")
    m.paint_top((rr < 4.4) & (rr > 3.4) & (np.mod(np.floor(a / (np.pi / 4)), 2) == 0), "orange")
    m.paint_top((rr > 4.6) & (np.mod(np.floor(a / (np.pi / 6)), 2) == 0), "steel2")
    # gun block
    H.armour(m, -3, 3, -2.5, 2.5, 4, 7, under=None)
    K.cut_above(m, rect(m, 1.5, 3, -2.5, 2.5), 6)
    m.paint_top(rect(m, 1.5, 3, -2.5, 2.5), "white2")
    blk(m, -3, -1.5, -2, 2, 7, 8, "gunmetal")
    m.paint_top(rect(m, -1, 1, 1.5, 2.5), "orange")
    K.paint(m, 2.5, -1.5, "lamp_blue")
    for s in (1, -1):
        K.line(m, [(2, 1.0 * s), (6.6, 1.0 * s)], 5, "steel")
        K.v(m, 3.5, 1.0 * s, 5, "gunmetal")
        K.v(m, 5.5, 1.0 * s, 5, "gunmetal2")
        K.v(m, 6.5, 1.0 * s, 5, "ember")
        m.anchor("muzzle", 7.0, 1.0 * s)
    return m


MODELS = {
    "vx_war_fighter": fighter,
    "vx_war_gunship": gunship,
    "vx_war_frigate": frigate,
    "vx_war_carrier": carrier,
    "vx_war_battleship": battleship,
    "vx_war_pdturret": pdturret,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-20s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
