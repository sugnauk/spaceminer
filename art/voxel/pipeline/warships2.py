"""Beltbreaker player-faction warships, line 2 (concept sheet factions_a,
same style as warships.py): white / light-grey armour over gunmetal
structure, orange livery, blue thruster bells, blue and amber lit ports.
Also the player shipyard construction set and a neutral wreck debris set.
Run from the repo root:

    python3 art/voxel/pipeline/warships2.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Ships face +x; port
(+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_war_interceptor   28 x 20   long needle nose, two big engine pods
  vx_war_corvette      50 x 26   sleek wedge raider, one dorsal turret
  vx_war_destroyer     90 x 34   spinal railgun, torpedo tube banks
  vx_war_cruiser      112 x 44   five turret mounts, command tower
  vx_war_dreadnought  180 x 72   triple main batteries, layered armour
  vx_war_repair        60 x 34   repair tender: crane arms, drone bay, pods
  vx_build_scaffold    70 x 40   shipyard gantry (open centre)
  vx_build_hull_0..2   60 x 26   generic hull at 30 / 60 / 90 % built
  vx_wreck_small/medium/large    neutral scorched hull wrecks
  vx_wreck_chunk_0..2            loose plates / girders

Manifest anchors (game px, sprite-local):
  engine   one per thruster bell, on the rear face
  muzzle   weapon tips (main guns first, at most 10)
  lights   nav lamps: port red, starboard green, white tail
  repair   (repair tender) crane tips
  sparks   (scaffold) weld points;  berth  (scaffold) hull centre
  fire     (wrecks) ember points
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
import kit_war2 as X  # noqa: E402
import kit_fleet as F  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from hulls import sym, nav_lamps  # noqa: E402


def muzzles(m, pts, limit=10):
    for (px, py) in pts:
        if len(m.anchors.get("muzzle", [])) < limit:
            m.anchor("muzzle", px, py)


# ----------------------------------------------------------- interceptor


def interceptor():
    m = V.Model(28, 20, 12)
    # Heights: needle 3..4, spine 5, canopy 6, pods 7, fins 11.
    m.polygon([(-9, -1.6), (6, -1.2), (13.5, -0.4), (13.5, 0.4), (6, 1.2), (-9, 1.6)], 0, 0.9, "gunmetal")
    m.polygon([(-10, -2.2), (5, -2.0), (13, -0.6), (13, 0.6), (5, 2.0), (-10, 2.2)], 1, 3.9, "white")
    x, y = m.xy()
    fus = m.heights() > 0
    K.cut_above(m, fus & (x > 8), 3)
    K.cut_above(m, fus & (x > 11), 2)
    m.paint_top(fus & (x > 11), "steel")
    K.paint(m, 13.0, 0, "orange")
    m.paint_top(fus & (np.abs(x - 9.5) < 0.6), "orange")
    m.paint_top(fus & (np.abs(x - 7.5) < 0.5) & (np.abs(y) > 0.5), "orange")
    # spine and canopy set well back on the long nose
    blk(m, -9, 4, -1, 1, 4, 5, "white2")
    m.paint_top(rect(m, -9, -2, -0.5, 0.5), "gunmetal")
    blk(m, 0, 5, -1, 1, 4, 6, "glass")
    K.cut_above(m, rect(m, 3.5, 5, -1, 1), 5)
    K.v(m, 4.5, 0.5, 4, "cyan_dim")
    K.v(m, 1.5, -0.5, 5, "white2")
    # nose guns along the needle
    for s in (1, -1):
        K.line(m, [(0, 1.5 * s), (10.5, 1.5 * s)], 1, "steel")
        K.v(m, 3, 1.5 * s, 1, "gunmetal")
        K.v(m, 10.5, 1.5 * s, 1, "ember")
        m.anchor("muzzle", 11, 1.5 * s)
    for s in (1, -1):
        yc = 4.6 * s
        # big engine pod: gunmetal tube, white cowl, orange band
        m.cylinder((-13, yc, 3.5), 2.6, 12.0, "x", "gunmetal")
        m.cylinder((-11, yc, 3.5), 2.9, 9.0, "x", "white")
        m.cylinder((-6, yc, 3.5), 3.0, 1.5, "x", "orange")
        m.cylinder((-2, yc, 3.5), 2.4, 2.0, "x", "gunmetal2", r2=1.6)
        K.paint(m, -0.5, yc, "dark")
        pod = rect(m, -12, -2, yc - 3, yc + 3)
        m.paint_top(pod & (np.abs(y - yc) < 0.6) & (x < -7), "white2")
        K.paint(m, -9.5, yc, "dark")
        K.paint(m, -3.5, yc + 1.5 * s, "lamp_blue")
        # pylon to the fuselage
        blk(m, -9, -3, *sym(s, 1.5, 3), 1, 4, "gunmetal2")
        # clipped delta wing outboard of the pod
        wing = C.poly2d(m, C.mir([(-1, 6.5), (-7, 9.8), (-11, 9.8), (-10, 6.5)], s))
        C.layers(m, wing, 3, 5, "white")
        m.paint_top(wing & (np.abs(y) > 8.8), "orange")
        m.paint_top(H.ring(wing) & (x > -4.5), "white2")
        # forward canard
        can = C.poly2d(m, C.mir([(7, 1.5), (5, 4.2), (3.5, 4.2), (4, 1.5)], s))
        C.layers(m, can, 2, 3, "white2")
        m.paint_top(can & (np.abs(y) > 3.4), "orange")
        # canted twin fins on the pods
        for k, (fa, fb) in enumerate(((-12, -6), (-12, -7), (-11.5, -8), (-11, -9))):
            blk(m, fa, fb, *sym(s, 4.2 + k * 0.6, 5.2 + k * 0.6), 7 + k, 8 + k, "white" if k < 2 else "orange")
    C.bells(m, -15, [(4.6, 3.5, 2.6), (-4.6, 3.5, 2.6)], length=2)
    H.bell(m, -11.5, 0, 2.5, 1.5, length=1)
    m.anchor("engine", -11.5, 0)
    H.walls(m, -9, 13, lambda xx, z: "gunmetal2" if z == 1 else ("orange" if z == 3 and 5 < xx < 8 else None))
    nav_lamps(m, -8.5, 9.3, -12, 0, zt=6)
    return m


# --------------------------------------------------------------- corvette


def corvette():
    m = V.Model(50, 26, 18)
    # Heights: keel 2, hull 7, wedge deck 8..10, turret 13, bridge 13,
    # nacelles 7, fins 12, mast 16.
    plan = [(-22, -7.5), (-4, -8.5), (10, -6.5), (24, -0.8), (24, 0.8), (10, 6.5), (-4, 8.5), (-22, 7.5)]
    m.polygon([(px * 0.97, py * 0.85) for (px, py) in plan], 0, 1.9, "gunmetal")
    m.polygon(plan, 2, 6.9, "gunmetal2")
    x, y = m.xy()
    hull = C.poly2d(m, plan)
    # sloped white wedge deck: three layers, each inset
    inner1 = C.poly2d(m, [(-21, -6.5), (-4, -7.5), (10, -5.5), (22, -0.6), (22, 0.6), (10, 5.5), (-4, 7.5), (-21, 6.5)])
    inner2 = C.poly2d(m, [(-20, -4.5), (-4, -5.5), (9, -3.8), (18, -0.5), (18, 0.5), (9, 3.8), (-4, 5.5), (-20, 4.5)])
    C.layers(m, hull, 4, 7, "white")
    C.layers(m, inner1, 7, 8, "white")
    C.layers(m, inner2, 8, 9, "white")
    m.paint_top(H.ring(hull), "white2")
    m.paint_top(H.ring(inner1) & ~H.ring(hull), "white2")
    # ventral gunmetal stays visible below the white skirt
    H.walls(m, -22, 25, lambda xx, z: "gunmetal" if z == 3 else None, only=("gunmetal2",))
    # livery: twin orange chevrons on the bow, an orange spine band
    for xo in (12.5, 15.5):
        chev = inner1 & (np.abs(x - xo + np.abs(y) * 0.8) < 0.9)
        m.paint_top(chev, "orange")
    m.paint_top(inner2 & (np.abs(y) < 1.2) & (x > -16) & (x < -6), "orange")
    m.paint_top(inner2 & (np.abs(y) < 0.5) & (x > -16) & (x < -6) & H.grid_mod(m, "x", 3), "orange2")
    flank = inner1 & ~inner2 & (x > -19) & (x < 3) & ~H.ring(inner1)
    m.paint_top(flank, "gunmetal")
    W.top_ports(m, flank, seed=4, density=0.4)
    W.plate_detail(m, inner1 & ~inner2 & (x >= 3) & (x < 9), seed=3, density=0.07)
    # dark sensor nose
    K.cut_above(m, hull & (x > 21), 5)
    m.paint_top(hull & (x > 21), "gunmetal")
    K.paint(m, 23.5, 0, "lamp_blue")
    # dorsal turret forward (the single turret)
    blk(m, 4, 11, -3, 3, 9, 10, "gunmetal")
    tips = W.wturret(m, 7.5, 0, 10, w=5, l=6, h=2, barrel=8, gap=0.9)
    muzzles(m, tips)
    # raked bridge aft of the turret
    H.armour(m, -9, 0, -3.5, 3.5, 9, 11, mat="gunmetal", trim="gunmetal2", under=None)
    C.bridge(m, -8, 1, -2.5, 2.5, 11, 13, glass_len=3, seed=5)
    H.mast(m, -6.5, 1.0, 13, 3, bars=((1, 1),), mat="white2")
    K.dish(m, -11.5, 0, 9, r=1.3)
    # aft dark vents with lit ports
    vent = rect(m, -20, -12, -3, 3)
    m.paint_top(vent, "gunmetal")
    W.top_ports(m, vent, seed=8, density=0.5)
    for s in (1, -1):
        yc = 10.0 * s
        # slung engine nacelle on a swept pylon
        pyl = C.poly2d(m, C.mir([(-6, 6), (-10, 9.5), (-18, 9.5), (-16, 6)], s))
        C.layers(m, pyl, 3, 5, "gunmetal")
        m.cylinder((-22, yc, 4.0), 2.4, 17.0, "x", "white")
        m.cylinder((-14, yc, 4.0), 2.7, 1.5, "x", "orange")
        m.cylinder((-6, yc, 4.0), 2.2, 2.5, "x", "gunmetal", r2=1.2)
        K.paint(m, -4.5, yc, "window")
        nac = rect(m, -22, -6, yc - 3, yc + 3)
        m.paint_top(nac & (np.abs(y - yc) < 0.6) & (x < -15), "white2")
        # swept fin on each nacelle
        for k, (fa, fb) in enumerate(((-21, -14), (-21, -15), (-20.5, -16.5), (-20, -18))):
            blk(m, fa, fb, *sym(s, 9.5, 10.5), 6 + k, 7 + k, "white" if k < 2 else "orange")
        W.lit_ports(m, -20, 20, 5, step=2, seed=11 + s, sides=(s,), only=("gunmetal2",))
    C.bells(m, -25, [(10, 4.0, 2.4), (-10, 4.0, 2.4)], length=2)
    H.armour(m, -24, -20, -5, 5, 1, 8, mat="gunmetal", trim="gunmetal2", under=None)
    C.bells(m, -26, [(2.6, 4.0, 2.2), (-2.6, 4.0, 2.2)], length=2)
    H.walls(m, -21, 22, lambda xx, z: "white2" if int(np.floor(xx)) % 5 == 0 else
            ("orange" if z == 5 and 11 < xx < 17 else None), only=("white",))
    nav_lamps(m, -4.5, 7.5, -22.5, 0)
    return m


# --------------------------------------------------------------- destroyer


def destroyer():
    m = V.Model(90, 34, 24)
    # Heights: keel 3, core 9, plates 11, railgun 11..15, tube banks 4..8,
    # tower 17 / bridge 19, masts 23.
    m.polygon([(-40, -7), (26, -7), (34, -3), (34, 3), (26, 7), (-40, 7)], 0, 2.9, "gunmetal")
    m.polygon([(-40, -8), (24, -8), (33, -3.5), (33, 3.5), (24, 8), (-40, 8)], 1, 8.9, "gunmetal2")
    W.plate_run(m, [(24, 33, "white"), (13, 23, "white"), (2, 12, "white"), (-6, 1, "gunmetal"),
                    (-20, -7, "white"), (-36, -21, "white")], -8, 8, 1, 11, seed=31)
    x, y = m.xy()
    K.cut_above(m, (x > 24) & (np.abs(y) > 8 - (x - 24) * 0.6), 0)
    K.cut_above(m, (x > 30), 9)
    m.paint_top((x > 30) & (m.heights() >= 7), "white2")
    W.plate_detail(m, m.heights() == 11, seed=32, density=0.05)
    m.paint_top((np.abs(x - 19.5) < 1.5) & (m.heights() == 11), "orange")
    H.walls(m, 18, 21, lambda xx, z: "orange" if z >= 3 else None, only=("white", "white2"))
    # --- spinal railgun down the whole hull, past the bow ----------------
    tip = X.railgun(m, -24, 43, 11, gap=1.5, coil=8, coil_w=4)
    m.anchor("muzzle", tip + 0.5, 0)
    blk(m, -30, -24, -5, 5, 9, 15, "gunmetal")                              # capacitor block
    m.paint_top(rect(m, -30, -24, -5, 5) & H.grid_mod(m, "y", 2), "gunmetal2")
    for yy in (-3.5, 3.5):
        K.paint(m, -27, yy, "cyan_dim")
    K.paint(m, -27, 0, "cyan")
    # --- torpedo tube banks along both flanks -----------------------------
    tubes = []
    for s in (1, -1):
        blk(m, -14, 26, *sym(s, 7, 10), 2, 7, "gunmetal")                   # mounting rail
        for k, (yy, zc) in enumerate(((11.0, 4.5), (14.0, 4.0))):
            x0 = -12 + k * 4
            x1 = 30 - k * 5
            tubes.append((X.torpedo_bank(m, x0, x1, yy * s, zc, r=1.4), yy * s))
            X.hatch_row(m, x0 + 3, x1 - 4, yy * s, step=4)
        H.panel(m, -10, -4, *sym(s, 9.5, 15.5), "orange", seam=[-7.5])
        W.lit_ports(m, -38, 36, 7, step=2, seed=33 + s, sides=(s,))
    for (tx, ty) in sorted(tubes, key=lambda t: -t[0]):
        m.anchor("muzzle", tx + 0.5, ty)
    # --- aft bridge tower and PD turrets -----------------------------------
    H.armour(m, -21, -9, -6, 6, 11, 14, mat="gunmetal", trim="gunmetal2", under=None)
    H.armour(m, -19, -11, -5, 5, 14, 16)
    C.bridge(m, -18, -10, -4, 4, 16, 18, glass_len=3, seed=35)
    H.panel(m, -19, -17, -5, 5, "orange")
    H.mast(m, -15.5, 2.5, 18, 5, bars=((2, 2),), mat="white2")
    H.mast(m, -17.5, -2.5, 16, 4, bars=((2, 1),), mat="steel", lamp="lamp_red")
    W.lit_ports(m, -21, -9, 12, only=("gunmetal", "gunmetal2"), step=2, seed=36)
    for (px, s) in ((-3, 1), (-3, -1)):
        t = W.wturret(m, px, 6 * s, 11, w=3, l=4, h=2, barrel=4, gap=0, stripe=False)
        muzzles(m, t)
    t = W.wturret(m, -35, 0, 11, w=4, l=5, h=2, barrel=5, angle=np.pi, gap=0.8)
    muzzles(m, t)
    # --- engines -----------------------------------------------------------
    H.armour(m, -43, -36, -10, 10, 0, 14, mat="white")
    for s in (1, -1):
        H.panel(m, -42, -37, *sym(s, 6, 9), "orange")
    W.engine_glow(m, -42, -37, -4.5, 4.5)
    C.bells(m, -46, [(4.5, 4, 2.8), (-4.5, 4, 2.8), (0, 10, 2.4, 1), (8.5, 4.5, 2.2, 1), (-8.5, 4.5, 2.2, 1)], length=3)
    H.hull_walls(m, -43, -36, 14, seams=3)
    H.hull_walls(m, -38, 36, 11, seams=5, lit=8, seed=37)
    W.wall_detail(m, -38, 36, seed=38)
    nav_lamps(m, -24.5, 15.5, -40.5, 0)
    return m


# ----------------------------------------------------------------- cruiser


def cruiser():
    m = V.Model(112, 44, 30)
    # Heights: keel 3, core 11, plates 13, swept wings 9, turrets 16 / 19,
    # tower 16 / 20 / 23 / bridge 26, masts 29.
    m.polygon([(-50, -11), (36, -11), (50, -4), (50, 4), (36, 11), (-50, 11)], 0, 2.9, "gunmetal")
    m.polygon([(-50, -12), (34, -12), (49, -4.5), (49, 4.5), (34, 12), (-50, 12)], 1, 10.9, "gunmetal2")
    W.plate_run(m, [(37, 49, "white"), (24, 36, "white"), (11, 23, "white"), (-7, 10, "gunmetal"),
                    (-23, -8, "white"), (-37, -24, "white"), (-50, -38, "white")], -13, 13, 1, 13, seed=41)
    x, y = m.xy()
    K.cut_above(m, (x > 34) & (np.abs(y) > 13 - (x - 34) * 0.62), 0)
    K.cut_above(m, (x > 44), 11)
    K.cut_above(m, (x > 47), 9)
    m.paint_top((x > 44) & (m.heights() >= 8), "white2")
    W.plate_detail(m, m.heights() == 13, seed=42, density=0.05)
    band = (x > 18) & (x < 22)
    m.paint_top(band & (m.heights() == 13), "orange")
    H.walls(m, 18, 22, lambda xx, z: "orange" if z >= 3 else None, only=("white", "white2"))
    m.paint_top((x > -36) & (x < -33) & (m.heights() == 13), "orange")
    # chin sensor and bow guns
    blk(m, 42, 48, -3, 3, 1, 6, "gunmetal")
    K.v(m, 47.5, 0, 3, "lamp_blue")
    K.v(m, 47.5, 1, 3, "engine_dim")
    # --- swept armoured wings aft, each carrying a turret ------------------
    for s in (1, -1):
        wing = C.poly2d(m, C.mir([(14, 12), (-10, 21.5), (-30, 21.5), (-24, 12)], s))
        C.layers(m, wing, 2, 3, "gunmetal")
        C.layers(m, wing, 3, 9, "white", only_empty=True)
        m.paint_top(H.ring(wing), "white2")
        K.cut_above(m, H.ring(wing), 8)
        m.paint_top(wing & (np.abs(y) > 19.5) & (x < -12), "orange")
        m.paint_top(wing & (np.abs(y) > 19.5) & (x < -12) & H.grid_mod(m, "x", 3), "orange2")
        blk(m, -28, -18, *sym(s, 13, 15), 9, 10, "gunmetal")
        W.top_ports(m, rect(m, -28, -18, *sym(s, 13, 15)), seed=43 + s, density=0.6)
        W.lit_ports(m, -30, 10, 5, only=("white",), step=2, seed=44 + s, sides=(s,), blue=0.7)
        W.lit_ports(m, -36, 46, 7, step=2, seed=45 + s, sides=(s,))
    # --- turrets -------------------------------------------------------------
    tips_a = W.wturret(m, 40, 0, 13, w=7, l=8, h=3, barrel=9, gap=1.2, thick=True)
    H.armour(m, 19, 31, -5, 5, 13, 16, mat="gunmetal", trim="gunmetal2", under=None)
    tips_b = W.wturret(m, 25, 0, 16, w=7, l=8, h=3, barrel=7, gap=1.2, thick=True)
    tips_c = W.wturret(m, -42, 0, 13, w=7, l=8, h=3, barrel=9, gap=1.2, angle=np.pi)
    tips_w = []
    for s in (1, -1):
        tips_w += W.wturret(m, -17, 17 * s, 9, w=5, l=6, h=2, barrel=8, gap=0.9)
    tips_pd = []
    for s in (1, -1):
        tips_pd += W.wturret(m, 10, 9 * s, 13, w=3, l=4, h=2, barrel=4, gap=0, stripe=False, angle=0.5 * s)
    muzzles(m, tips_b + tips_a + tips_w + tips_c + tips_pd)
    # --- command tower --------------------------------------------------------
    H.armour(m, -22, 6, -10, 10, 13, 16, mat="gunmetal", trim="gunmetal2", under=None)
    W.lit_ports(m, -22, 6, 14, only=("gunmetal", "gunmetal2"), step=2, seed=46)
    H.armour(m, -19, 3, -7.5, 7.5, 16, 20)
    H.panel(m, -19, -14, -7.5, 7.5, "orange", seam=[-16.5])
    H.walls(m, -19, 3, lambda xx, z: "orange" if z == 17 and int(np.floor(xx)) % 3 else None, only=("white", "white2"))
    H.armour(m, -16, 0, -5.5, 5.5, 20, 23, mat="gunmetal", trim="gunmetal2", under=None)
    W.lit_ports(m, -16, 0, 21, only=("gunmetal",), step=2, seed=47, blue=0.8)
    C.bridge(m, -14, 3, -8, 8, 23, 25, glass_len=3, seed=48)
    for s in (1, -1):
        K.v(m, 2.5, 7.5 * s, 24, "lamp_blue")
    H.mast(m, -9.5, 3.5, 25, 4, bars=((2, 2),), mat="white2")
    H.mast(m, -11.5, -3.5, 25, 3, bars=((1, 1),), mat="steel", lamp="lamp_red")
    K.dish(m, -5, 0, 25, r=1.8)
    K.dish(m, -26, 0, 13, r=1.6)
    # --- engines ---------------------------------------------------------------
    H.armour(m, -54, -48, -15, 15, 0, 17, mat="gunmetal", trim="gunmetal2", under=None)
    H.armour(m, -53, -48, -11, 11, 17, 19, mat="white", under=None)
    for s in (1, -1):
        H.panel(m, -53, -49, *sym(s, 12, 15), "orange")
    W.engine_glow(m, -52, -49, -8, 8)
    C.bells(m, -56, [(5, 5, 3.3), (-5, 5, 3.3), (12, 5, 3.0), (-12, 5, 3.0),
                     (0, 13, 3.0, 1), (7.5, 12.5, 2.8, 1), (-7.5, 12.5, 2.8, 1)], length=3)
    W.lit_ports(m, -54, -48, 11, only=("gunmetal",), step=2, seed=49)
    H.hull_walls(m, -50, 46, 13, seams=6, lit=10, seed=50)
    W.wall_detail(m, -50, 46, seed=51)
    nav_lamps(m, -21.5, 20.5, -47.5, 0)
    return m


# ------------------------------------------------------------- dreadnought


def dreadnought():
    m = V.Model(180, 72, 40)
    # Heights: keel 4, core 16, deck plates 18, inner belt 15, outer skirt
    # 9, spine deck 21, main turrets 21 / 25 / 24, citadel 25 / 29 / 32,
    # bridge 35, masts 39. Bow cannons centred z 8.
    m.polygon([(-82, -21), (58, -21), (76, -10), (80, -6), (80, 6), (76, 10), (58, 21), (-82, 21)], 0, 3.9, "gunmetal")
    m.polygon([(-82, -22), (56, -22), (75, -9), (79, -5), (79, 5), (75, 9), (56, 22), (-82, 22)], 1, 15.9, "gunmetal2")
    W.plate_run(m, [(62, 79, "white"), (44, 60, "white"), (26, 42, "white"), (14, 24, "white"),
                    (8, 12, "gunmetal"), (-14, 6, "white"), (-34, -16, "white"), (-40, -36, "gunmetal"),
                    (-60, -42, "white"), (-80, -62, "white")], -22, 22, 1, 18, seed=61)
    x, y = m.xy()
    # stepped armoured ram bow
    K.cut_above(m, (x > 56) & (np.abs(y) > 22 - (x - 56) * 0.75), 0)
    K.cut_above(m, (x > 70), 16)
    K.cut_above(m, (x > 74), 13)
    K.cut_above(m, (x > 77), 10)
    m.paint_top((x > 70) & (m.heights() >= 9), "white2")
    m.paint_top((x > 74) & (x < 77) & (m.heights() >= 9) & (np.abs(y) < 6), "orange")
    W.plate_detail(m, m.heights() == 18, seed=62, density=0.05)
    for xb in (49.5, -50.5):
        bnd = (np.abs(x - xb) < 2.5) & (m.heights() == 18)
        m.paint_top(bnd, "orange")
        m.paint_top(bnd & (np.abs(x - xb) < 0.5), "orange2")
    H.walls(m, 47, 52, lambda xx, z: "orange" if z >= 4 else None, only=("white", "white2"))
    # --- bow battery: three heavy cannons out of the ram -------------------
    blk(m, 66, 78, -3, 3, 2, 10, "gunmetal")
    for yy in (10.0, -10.0):
        blk(m, 60, 76, yy - 4, yy + 4, 3, 13, "gunmetal")
        blk(m, 72, 76, yy - 3, yy + 3, 4, 12, "gunmetal2")
        W.cannon(m, 68, 89, yy, 8, r=2.6, rings=4, sleeve=6, flash=0)
    m.anchor("muzzle", 89.5, 10)
    m.anchor("muzzle", 89.5, -10)
    # --- layered side armour: inner belt, outer skirt ------------------------
    for s in (1, -1):
        X.belt(m, -64, 44, s, 22, 28, 2, 15, segs=9, seed=1, mats=("white", "gunmetal", "white", "orange", "white", "gunmetal"))
        H.armour(m, -58, 30, *sym(s, 28, 32), 1, 9, mat="gunmetal", trim="gunmetal2", under=None)
        for k, cx in enumerate(range(-56, 28, 7)):
            if k % 4 == 1:
                C.container(m, cx, cx + 7, *sym(s, 28.5, 32), 4, 9, body="orange", seed=k + (s > 0) * 9)
        W.lit_ports(m, -58, 30, 6, only=("gunmetal", "gunmetal2"), step=2, seed=64 + s, sides=(s,))
        W.lit_ports(m, -64, 44, 11, only=("white", "white2"), step=3, seed=65 + s, sides=(s,), blue=0.35)
        W.lit_ports(m, -80, 76, 14, only=("white", "white2", "gunmetal2"), step=2, seed=66 + s, sides=(s,))
        # forward armour cheek ahead of the belt
        H.armour(m, 44, 58, *sym(s, 18, 25), 1, 12, mat="white")
        H.panel(m, 48, 54, *sym(s, 19, 24), "orange", seam=[51.5])
    # --- spine deck ------------------------------------------------------------
    H.armour(m, -66, 50, -13, 13, 18, 21, mat="white", under=None)
    W.plate_detail(m, rect(m, -66, 50, -13, 13) & (m.heights() == 21), seed=67, density=0.06)
    for (a, b) in ((14, 28), (-38, -33), (-66, -58)):
        H.armour(m, a, b, -12, 12, 21, 22, mat="gunmetal", trim="gunmetal2", under=None)
        W.top_ports(m, rect(m, a + 1, b - 1, -11, 11), seed=68 + a, density=0.4)
    for s in (1, -1):
        X.hatch_row(m, -30, 12, 11.5 * s, step=3)
        X.hatch_row(m, 15, 28, 9 * s, step=3)
    # --- main batteries: three triple turrets ---------------------------------
    tips_a = X.heavy_turret(m, 62, 0, 18, w=15, l=15, h=4, barrels=3, barrel=17, r=1.2, spacing=3.2)
    H.armour(m, 29, 45, -8, 8, 21, 25, mat="gunmetal", trim="gunmetal2", under=None)
    W.lit_ports(m, 29, 45, 23, only=("gunmetal",), step=2, seed=69)
    tips_b = X.heavy_turret(m, 37, 0, 25, w=15, l=15, h=4, barrels=3, barrel=11, r=1.2, spacing=3.2)
    H.armour(m, -56, -40, -8, 8, 21, 24, mat="gunmetal", trim="gunmetal2", under=None)
    tips_c = X.heavy_turret(m, -48, 0, 24, w=15, l=15, h=4, barrels=3, barrel=16, r=1.2, spacing=3.2, back=True)
    muzzles(m, tips_b[1:2] + tips_a[1:2] + tips_c[1:2])
    # --- secondary twin turrets on the belts ----------------------------------
    sec = []
    for s in (1, -1):
        for px in (28, 2, -24):
            sec += W.wturret(m, px, 25 * s, 15, w=5, l=6, h=2, barrel=7, gap=0.9)
    muzzles(m, sec[0:1] + sec[6:7] + sec[2:3] + sec[8:9])
    for s in (1, -1):
        for px in (-36, 18):
            W.wturret(m, px, 15 * s, 21, w=3, l=4, h=2, barrel=4, gap=0, stripe=False, angle=0.6 * s)
    # --- command citadel ----------------------------------------------------------
    H.armour(m, -32, 12, -14, 14, 21, 25, mat="gunmetal", trim="gunmetal2", under=None)
    W.lit_ports(m, -32, 12, 23, only=("gunmetal",), step=2, seed=70)
    H.armour(m, -28, 6, -11, 11, 25, 29)
    H.panel(m, -28, -22, -11, 11, "orange", seam=[-25.5])
    H.walls(m, -28, 6, lambda xx, z: "orange" if z == 26 and int(np.floor(xx)) % 4 else None, only=("white", "white2"))
    W.lit_ports(m, -28, 6, 27, only=("white",), step=2, seed=71, blue=0.3)
    H.armour(m, -24, 2, -8, 8, 29, 32, mat="gunmetal", trim="gunmetal2", under=None)
    W.lit_ports(m, -24, 2, 30, only=("gunmetal",), step=2, seed=72, blue=0.8)
    W.plate_detail(m, rect(m, -28, 6, -11, 11) & (m.heights() == 29), seed=78, density=0.08)
    C.bridge(m, -16, 6, -7, 7, 32, 34, glass_len=4, seed=73)
    for s in (1, -1):
        blk(m, -2, 5, *sym(s, 7, 12), 31, 33, "white")                      # bridge wings
        m.paint_top(rect(m, -2, 5, *sym(s, 7, 12)), "white2")
        m.paint_top(rect(m, 3, 5, *sym(s, 7, 12)), "glass")
        K.v(m, 4.5, 11.5 * s, 32, "lamp_blue")
    H.armour(m, -24, -16, -5, 5, 32, 35, mat="gunmetal", trim="gunmetal2", under=None)
    W.lit_ports(m, -24, -16, 33, only=("gunmetal",), step=2, seed=79, blue=0.8)
    H.mast(m, -20.5, 2.5, 35, 4, bars=((2, 2),), mat="white2")
    H.mast(m, -18.5, -2.5, 35, 3, bars=((1, 1),), mat="steel", lamp="lamp_red")
    K.dish(m, -7, 0, 34, r=2.2)
    K.dish(m, -30, 10, 25, r=1.8)
    K.dish(m, -30, -10, 25, r=1.8)
    # --- huge engine block ---------------------------------------------------------
    H.armour(m, -86, -64, -32, 32, 0, 22, mat="gunmetal", trim="gunmetal2", under=None)
    H.armour(m, -84, -66, -26, 26, 22, 25, mat="white", under=None)
    for s in (1, -1):
        H.panel(m, -84, -70, *sym(s, 17, 25), "orange", seam=[-77.5])
        H.armour(m, -80, -66, *sym(s, 26, 34), 0, 16, mat="white")
        H.panel(m, -78, -70, *sym(s, 27, 33), "orange")
    W.engine_glow(m, -82, -72, -14, 14)
    C.bells(m, -90, [(6, 6, 4.4), (-6, 6, 4.4), (17, 6, 4.4), (-17, 6, 4.4), (28, 6, 3.8), (-28, 6, 3.8),
                     (6, 16, 4.2, 1), (-6, 16, 4.2, 1), (17, 15.5, 3.8, 1), (-17, 15.5, 3.8, 1)], length=5)
    W.lit_ports(m, -86, -64, 18, only=("gunmetal",), step=2, seed=74)
    W.lit_ports(m, -86, -64, 9, only=("gunmetal",), step=3, seed=75, blue=0.9)
    H.hull_walls(m, -82, 76, 18, seams=6, seed=76)
    W.wall_detail(m, -82, 76, seed=77)
    nav_lamps(m, -61.5, 30.5, -84.5, 0)
    return m


# ----------------------------------------------------------- repair tender


def repair():
    m = V.Model(60, 34, 22)
    # Heights: keel 3, hull 9, bay floor 5, pod racks 8, cab 13, crane
    # houses 12, arms up to 18, mast 19.
    m.polygon([(-26, -9), (14, -9), (20, -6), (20, 6), (14, 9), (-26, 9)], 0, 2.9, "gunmetal")
    H.armour(m, -26, 18, -10, 10, 1, 9, mat="white")
    x, y = m.xy()
    K.cut_above(m, (x > 14) & (np.abs(y) > 10 - (x - 14) * 0.9), 0)
    W.plate_detail(m, m.heights() == 9, seed=81, density=0.05)
    # --- open repair / drone bay amidships --------------------------------
    bay = rect(m, -12, 8, -6, 6)
    K.cut_above(m, bay, 5)
    m.paint_top(bay, "deck")
    m.paint_top(bay & H.grid_mod(m, "x", 4), "deck2")
    m.paint_top(H.ring(bay), "hazard")
    m.paint_top(H.ring(bay) & H.grid_mod(m, "x", 2), "hazard_k")
    for k, (dx, dy) in enumerate(((-7, 2.5), (-1, -2.5), (4.5, 2.5))):
        rr = F.rr(m, dx, dy)
        m.paint_top((rr < 2.6) & (rr >= 1.8) & bay, "lamp_green_dim")
        if k != 1:
            F.mini_drone(m, dx, dy, 5, body="white", panel="orange")
    for cx in (-11.5, 7.5):
        for cy in (-5.5, 5.5):
            K.paint(m, cx, cy, "lamp_amber")
    # bay walls lit green / amber inside
    for s in (1, -1):
        blk(m, -12, 8, *sym(s, 6, 7), 5, 9, "gunmetal")
        m.paint_top(rect(m, -12, 8, *sym(s, 6, 7)), "gunmetal2")
        for xx in np.arange(-10.5, 7, 3):
            K.v(m, xx, (6.5) * s, 7, "lamp_green" if int(xx) % 2 else "lamp_amber")
    # --- forward cab ---------------------------------------------------------
    H.armour(m, 9, 18, -5, 5, 9, 11, mat="gunmetal", trim="gunmetal2", under=None)
    C.bridge(m, 10, 18, -4, 4, 11, 13, glass_len=3, seed=82)
    H.panel(m, 10, 12, -4, 4, "orange")
    # --- crane arms reaching past the bow --------------------------------------
    for s in (1, -1):
        bx, by = 13.0, 8.0 * s
        m.cylinder((bx, by, 9), 3.2, 1.0, "z", "gunmetal")
        blk(m, bx - 2.5, bx + 2.5, by - 2.5, by + 2.5, 10, 12, "orange")
        m.paint_top(rect(m, bx - 2.5, bx + 2.5, by - 2.5, by + 2.5) & H.grid_mod(m, "x", 2), "orange2")
        K.v(m, bx - 2, by, 12, "lamp_amber")
        p = X.arm(m, [(bx, by, 12.5), (19, 10 * s, 17), (26.5, 7 * s, 13), (28, 6 * s, 9)], r=1.3, joint_r=0.4)
        blk(m, 26.5, 29.5, 5.5 * s - 1.5, 5.5 * s + 1.5, 7, 9, "gunmetal")    # tool head
        K.v(m, 28.5, 5.5 * s, 9, "tractor")
        K.v(m, 29.5, 5.5 * s, 8, "lamp_green")
        K.v(m, 29.5, 5.5 * s + s, 7, "steel")
        K.v(m, 29.5, 5.5 * s - s, 7, "steel")
        K.v(m, 19, 10 * s, 18, "lamp_amber")
        m.anchor("repair", 29.5, 5.5 * s)
    # --- supply pod racks on both flanks -------------------------------------------
    for s in (1, -1):
        blk(m, -25, 6, *sym(s, 10, 11), 1, 4, "gunmetal")                     # rack rail
        bodies = ("orange", "white", "orange", "steel")
        for k, cx in enumerate((-25, -17, -9, -1)):
            C.container(m, cx, cx + 7, *sym(s, 10.5, 16), 1, 7, body=bodies[(k + (s > 0)) % 4], seed=k * 3 + s)
            blk(m, cx + 3, cx + 4, *sym(s, 10, 11), 7, 8, "gunmetal2")         # clamp strap
        for xx in (-21, -5):
            X.work_light(m, xx, 16.4 * s, 8, "lamp_green", post=1)
        W.lit_ports(m, -24, 16, 5, only=("white",), step=2, seed=83 + s, sides=(s,), blue=0.3)
    # --- aft: engine block, mast, PD turret ------------------------------------------
    H.armour(m, -29, -24, -9, 9, 0, 11, mat="gunmetal", trim="gunmetal2", under=None)
    for s in (1, -1):
        H.panel(m, -28, -25, *sym(s, 5, 8), "orange")
    C.bells(m, -30, [(3.5, 3.5, 2.4), (-3.5, 3.5, 2.4), (3.5, 8.5, 2.0, 1), (-3.5, 8.5, 2.0, 1)], length=2)
    H.armour(m, -22, -14, -5, 5, 9, 11, mat="gunmetal", trim="gunmetal2", under=None)
    W.top_ports(m, rect(m, -22, -14, -5, 5), seed=84, density=0.5)
    H.mast(m, -18.5, 3.0, 11, 7, bars=((3, 2), (5, 1)), mat="white2", lamp="lamp_green")
    t = W.wturret(m, -17, -2, 11, w=4, l=5, h=2, barrel=5, gap=0.8)
    muzzles(m, t)
    K.dish(m, -22, -6, 9, r=1.4)
    H.hull_walls(m, -26, 18, 9, seams=5, seed=85)
    H.walls(m, -26, 18, lambda xx, z: "hazard" if z == 3 and int(np.floor(xx)) % 4 < 2 else
            ("hazard_k" if z == 3 else None), only=("white", "white2", "gunmetal", "gunmetal2"))
    nav_lamps(m, 5.5, 9.5, -27.5, 0)
    return m


# ------------------------------------------------------- shipyard: scaffold


def scaffold():
    m = V.Model(70, 40, 24)
    # Open gantry around a 60 x 26 berth: base rails, three lattice bays per
    # side, end bridges outside the hull length, welding arms over the hull
    # edges, flood and work lights. The centre stays empty for the hull.
    x, y = m.xy()
    for s in (1, -1):
        blk(m, -35, 35, *sym(s, 15, 20), 0, 2, "gunmetal")                  # base rail
        blk(m, -35, 35, *sym(s, 15, 16), 2, 3, "gunmetal2")
        rail = rect(m, -35, 35, *sym(s, 15, 16))
        m.paint_top(rail & (np.mod(np.floor(x + m.cx), 4) < 2), "hazard")
        m.paint_top(rail & (np.mod(np.floor(x + m.cx), 4) >= 2), "hazard_k")
        m.paint_top(rect(m, -35, 35, *sym(s, 17, 20)) & H.grid_mod(m, "x", 3), "gunmetal2")
        for (a, b) in ((-35, -13), (-11, 11), (13, 35)):
            W.gantry(m, a, b, s, 15, 20, 2, 18, reach=2)
        # trolley rail along the top, a walkway with lamps
        blk(m, -35, 35, *sym(s, 16, 19), 18, 19, "orange2")
        m.paint_top(rect(m, -35, 35, *sym(s, 16, 19)) & H.grid_mod(m, "x", 2), "orange")
        for xx in np.arange(-31, 33, 8):
            K.v(m, xx + 0.5, 19.5 * s, 19, "lamp_amber")
    # end bridges (outside the hull length)
    for ex in (-35, 32):
        blk(m, ex, ex + 3, -20, 20, 0, 2, "gunmetal")
        blk(m, ex, ex + 3, -20, 20, 17, 20, "orange")
        er = rect(m, ex, ex + 3, -20, 20)
        m.paint_top(er & H.grid_mod(m, "y", 2), "orange2")
        m.paint_top(er & (np.abs(y) < 1), "gunmetal")
        for yy in np.arange(-13, 14, 2):
            K.v(m, ex + 1.5, yy + 0.5, 16, "steel2")
        for yy in (-8, 0, 8):
            K.v(m, ex + 1.5, yy + 0.5, 20, "lamp_white")
            K.v(m, ex + 1.5, yy + 0.5, 15, "lamp_white")
        # cradle blocks on the floor
        for yy in (-10, 10):
            blk(m, ex, ex + 3, yy - 2, yy + 2, 2, 4, "steel2")
            K.paint(m, ex + 1.5, yy, "hazard")
    # keel cradles across the berth floor
    for cx in (-22, -6, 10, 24):
        blk(m, cx - 1, cx + 1, -15, 15, 0, 1, "gunmetal2")
        for yy in (-5, 5):
            blk(m, cx - 1.5, cx + 1.5, yy - 1.5, yy + 1.5, 0, 2, "steel2")
            K.paint(m, cx, yy, "hazard")
    # welding arms hanging in over the hull edges
    k = 0
    for s in (1, -1):
        for xa in (-24, -2, 20):
            xa2 = xa + (3 if s > 0 else -3)
            base = (xa2, 17.5 * s, 17.0)
            elbow = (xa2 + 1, 14 * s, 21.0)
            tip = (xa2 + 3, 10.5 * s, 14.0)
            X.arm(m, [base, elbow, tip], r=1.1, mats=("white", "orange"), seglen=2.5, joint_r=0.4)
            K.v(m, tip[0], tip[1], 12, "plasma")
            K.v(m, tip[0], tip[1], 13, "plasma")
            K.v(m, tip[0], tip[1], 14, "lamp_white")
            for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                K.v(m, tip[0] + dx, tip[1] + dy, 12, "laser")
            K.v(m, tip[0] - 1, tip[1], 13, "steel")
            m.anchor("sparks", tip[0], tip[1])
            k += 1
        # low welding carts on the rail, reaching in at deck height
        for xa in (-13, 9):
            blk(m, xa - 2, xa + 2, *sym(s, 13.5, 16), 2, 5, "orange")
            m.paint_top(rect(m, xa - 2, xa + 2, *sym(s, 13.5, 16)), "orange2")
            K.v(m, xa - 1.5, 15.5 * s, 5, "lamp_amber")
            tip = (xa + 1, 12.5 * s, 7.0)
            X.arm(m, [(xa, 14.5 * s, 5.0), (xa + 1, 13.5 * s, 9.0), tip], r=0.7, mats=("steel", "steel2"), seglen=2.0)
            K.v(m, tip[0] + 0.5, tip[1], 6, "plasma")
            m.anchor("sparks", tip[0] + 0.5, tip[1])
    # flood lights on the corner posts
    for xx in (-34, 34):
        for s in (1, -1):
            K.v(m, xx, 15.5 * s, 18, "lamp_white")
    m.anchor("berth", 0, 0)
    return m


# ------------------------------------------------- shipyard: hull stages


def yard_hull():
    """Complete generic 60 x 26 player hull (built up in stages by
    build_hull): keel, white plated hull, bridge block, engine block."""
    m = V.Model(60, 26, 16)
    m.polygon([(-26, -10), (18, -10), (27, -4), (27, 4), (18, 10), (-26, 10)], 0, 2.9, "gunmetal")
    m.polygon([(-26, -11), (17, -11), (27, -4), (27, 4), (17, 11), (-26, 11)], 1, 7.9, "gunmetal2")
    W.plate_run(m, [(16, 27, "white"), (4, 15, "white"), (-4, 3, "gunmetal"), (-15, -5, "white"),
                    (-25, -16, "white")], -11, 11, 1, 10, seed=91)
    x, y = m.xy()
    K.cut_above(m, (x > 18) & (np.abs(y) > 11 - (x - 18) * 0.8), 0)
    K.cut_above(m, (x > 24), 8)
    m.paint_top((x > 24) & (m.heights() >= 6), "white2")
    m.paint_top((np.abs(x - 10) < 1.5) & (m.heights() == 10), "orange")
    H.walls(m, 8.5, 11.5, lambda xx, z: "orange" if z >= 3 else None, only=("white", "white2"))
    W.plate_detail(m, m.heights() == 10, seed=92, density=0.05)
    H.armour(m, -14, -3, -6, 6, 10, 12, mat="gunmetal", trim="gunmetal2", under=None)
    C.bridge(m, -12, -3, -4.5, 4.5, 12, 14, glass_len=3, seed=93)
    H.panel(m, -12, -10, -4.5, 4.5, "orange")
    H.armour(m, -30, -24, -11, 11, 0, 12, mat="white")
    for s in (1, -1):
        H.panel(m, -29, -25, *sym(s, 6, 10), "orange")
    W.engine_glow(m, -29, -25, -4, 4)
    for (yy, zc, r) in ((4.5, 4, 2.8), (-4.5, 4, 2.8)):
        H.bell(m, -30, yy, zc, r, length=2)
    H.hull_walls(m, -26, 27, 10, seams=5, lit=7, seed=94)
    W.wall_detail(m, -26, 27, seed=95)
    return m


def cold_engines(m):
    """Unlit engines and windows for a hull still on the slip."""
    rep = {"engine": "gunmetal2", "engine_dim": "dark", "engine_rim": "steel2", "engine_hot": "steel2",
           "engine_ring": "gunmetal2", "engine_halo": "dark", "window": "dark",
           "window_dim": "gunmetal2", "lamp_blue": "dark", "cyan_dim": "dark"}
    for a, b in rep.items():
        m.g[m.g == V.M[a]] = V.M[b]


def build_hull(stage):
    m = yard_hull()
    cold_engines(m)
    x, y = m.xy()
    xg, yg, zg = np.broadcast_arrays(*m._grid())
    if stage == 0:
        # 30 %: keel, U frames and stringers only; engine block frame
        K.cut_above(m, np.ones((m.sx, m.sy), bool), 10)
        everything = np.ones(m.g.shape, bool)
        X.ribs_open(m, everything, step=4, rib_depth=1, stringer_z=(1, 5), rib="steel2", rib_alt="gunmetal")
        # open the frames into U shapes (no deck beams yet) on most ribs
        xs = np.floor(xg + m.cx)
        m.g[(zg > 8) & (np.abs(yg) < 7) & (np.mod(xs, 8) != 0)] = 0
        # orange primer on every other frame
        prim = (np.mod(xs, 8) == 4) & (m.g == V.M["steel2"])
        m.g[prim] = V.M["orange2"]
        blk(m, -28, 26, -1.5, 1.5, 0, 2, "gunmetal")                         # keel
        m.paint_top(rect(m, -28, 26, -1.5, 1.5) & H.grid_mod(m, "x", 4), "steel")
        blk(m, -28, 26, -0.5, 0.5, 2, 3, "gunmetal2")
        # forward frames not yet raised
        m.g[(xg > 15) & (zg > 2)] = 0
        for xx in (18.5, 22.5):
            K.v(m, xx, 0, 2, "hazard")
    elif stage == 1:
        # 60 %: lower hull plated, upper plating aft half done, open frames
        # forward, no superstructure yet
        K.cut_above(m, rect(m, -16, 0, -7, 7), 10)
        fwd = (xg > 2) & (zg > 3)
        X.ribs_open(m, fwd.copy(), step=4, rib_depth=1, stringer_z=(5, 8), rib="steel2", rib_alt="gunmetal", floor=4)
        xs = np.floor(xg + m.cx)
        m.g[fwd & (np.mod(xs, 8) == 4) & (m.g == V.M["steel2"])] = V.M["orange2"]
        # bow not yet closed
        m.g[(xg > 20) & (zg > 3)] = 0
        # missing top panels on the aft half
        for (a, b, c, d) in ((-22, -16, -9, -3), (-12, -5, 2, 9), (-4, 2, -9, -2)):
            r = rect(m, a, b, c, d)
            K.cut_above(m, r, 8)
            m.paint_top(r, "dark")
            m.paint_top(r & H.grid_mod(m, "x", 4), "steel2")
        # deck plates stacked inside
        blk(m, 6, 12, -3, 3, 4, 6, "white2")
        blk(m, 14, 18, -3, 1, 4, 5, "white")
    else:
        # 90 %: complete but for a few panels and the mast; exposed ribs
        holes = ((19, 23, 2, 6), (5, 9, -10, -5), (-20, -16, 3, 9), (12, 15, -4, 1), (-8, -5, 7, 10))
        for (a, b, c, d) in holes:
            r = rect(m, a, b, c, d)
            K.cut_above(m, r, 7)
            m.paint_top(r, "dark")
            m.paint_top(r & H.grid_mod(m, "x", 3), "steel2")
            m.paint_top(r & H.grid_mod(m, "x", 3) & H.grid_mod(m, "y", 4), "orange2")
        # missing wall panels: dark gaps with ribs on the side walls
        H.walls(m, 2, 11, lambda xx, z: ("steel2" if int(np.floor(xx)) % 3 == 0 else "dark") if 3 <= z <= 7 else None,
                only=("white", "white2", "orange", "gunmetal2"), sides=(1,))
        H.walls(m, -21, -15, lambda xx, z: ("steel2" if int(np.floor(xx)) % 3 == 0 else "dark") if 4 <= z <= 8 else None,
                only=("white", "white2", "gunmetal2"), sides=(-1,))
        # primer-orange replacement plates not yet painted
        m.paint_top(rect(m, -2, 3, -8, -4), "orange2")
    # construction lights and hazard marks
    for (lx, ly) in ((-20, 6), (8, -6), (16, 4)):
        if stage < 2 or lx != 8:
            K.stack(m, lx, ly, "lamp_amber")
    return m


# ---------------------------------------------------------------- wrecks


def wreck_hull(L, Wd, Ht, seed=0, bells=2, turret=True):
    """Neutral (any faction) hull for the wreck set: gunmetal keel, steel /
    light-grey plates with dark seams, dead ports, a turret stub, cold
    engine bells. Size L x (2 Wd) x Ht + margins."""
    m = V.Model(L + 8, 2 * Wd + 6, Ht + 6)
    hx = L / 2.0
    m.polygon([(-hx, -Wd + 1), (hx - 6, -Wd + 1), (hx, -2), (hx, 2), (hx - 6, Wd - 1), (-hx, Wd - 1)], 0, 1.9, "gunmetal")
    m.polygon([(-hx, -Wd), (hx - 7, -Wd), (hx - 1, -2), (hx - 1, 2), (hx - 7, Wd), (-hx, Wd)], 1, Ht - 2.1, "gunmetal2")
    rng = np.random.default_rng(seed)
    nseg = max(int(L / 10), 2)
    segs = []
    edges = np.linspace(-hx, hx - 2, nseg + 1)
    for k in range(nseg):
        mat = ("radiator", "steel", "rock_metal", "radiator", "steel2")[int(rng.integers(5))]
        segs.append((edges[k] + 0.5, edges[k + 1] - 0.5, mat))
    for (a, b, mat) in segs:
        H.armour(m, a, b, -Wd, Wd, 1, Ht, mat=mat, trim="steel2" if mat != "steel2" else "gunmetal", under=None)
    x, y = m.xy()
    K.cut_above(m, (x > hx - 7) & (np.abs(y) > Wd - (x - hx + 7) * 0.9), 0)
    W.plate_detail(m, m.heights() >= Ht - 1, seed=seed + 1, density=0.07,
                   mats=("dark", "gunmetal", "steel2", "gunmetal2", "pipe"))
    H.walls(m, -hx, hx, lambda xx, z: "dark" if z == Ht - 3 and int(np.floor(xx)) % 2 == 0 else
            ("gunmetal" if z == 2 else ("steel2" if int(np.floor(xx)) % 5 == 0 else None)),
            only=("radiator", "steel", "rock_metal", "steel2", "gunmetal2"))
    if turret:
        tx = hx * 0.35
        m.cylinder((tx, 0, Ht), 3.2, 1.0, "z", "gunmetal")
        blk(m, tx - 2.5, tx + 2.5, -2, 2, Ht + 1, Ht + 3, "steel2")
        K.line(m, [(tx + 2, 0.8), (tx + 7, 1.6)], Ht + 2, "steel")          # bent barrel
    # cold engine block
    blk(m, -hx - 2, -hx + 3, -Wd + 1, Wd - 1, 0, Ht - 1, "gunmetal")
    for k in range(bells):
        yy = (k - (bells - 1) / 2.0) * (2 * Wd - 4) / max(bells, 1)
        H.bell(m, -hx - 3, yy, Ht * 0.4, min(Ht * 0.35, Wd * 0.45), length=2)
    cold_engines(m)
    m.g[m.g == V.M["engine_rim"]] = V.M["gunmetal2"]
    return m


def wreck_finish(m, seed, n_craters=2, crater_r=2.5, fire=None, amount=0.5):
    """Scorch the top and walls, punch craters, record ember anchors."""
    hm = m.heights() > 0
    X.scorch(m, hm, seed=seed, scale=6.0, amount=amount)
    X.scorch_walls(m, -m.cx, m.cx, seed=seed + 5, amount=amount * 0.8)
    rng = np.random.default_rng(seed)
    ii, jj = np.nonzero(m.heights() > 2)
    for k in range(n_craters):
        q = int(rng.integers(len(ii)))
        cx, cy = ii[q] + 0.5 - m.cx, jj[q] + 0.5 - m.cy
        X.crater(m, cx, cy, crater_r * (0.7 + 0.6 * rng.random()), depth=2 + int(rng.integers(2)), ember=k < 2)
        if k < 2:
            m.anchor("fire", cx, cy)
    for (fx, fy) in (fire or []):
        K.glow(m, fx, fy, "furnace", "ember")
        m.anchor("fire", fx, fy)
    X.settle(m)
    return m


def ember_break(m, near, seed, n=3):
    """A few ember voxels on the broken edge (on top of the break zone)."""
    rng = np.random.default_rng(seed)
    h = m.heights()
    cols = near.any(axis=2) & (h > 0)
    ii, jj = np.nonzero(cols)
    pts = []
    for _ in range(min(n, len(ii))):
        q = int(rng.integers(len(ii)))
        px, py = ii[q] + 0.5 - m.cx, jj[q] + 0.5 - m.cy
        K.glow(m, px, py, "furnace", "ember")
        pts.append((px, py))
    return pts


def wreck_small():
    m = V.Model(24, 18, 10)
    part = wreck_hull(17, 3, 5, seed=201, bells=1, turret=False)
    # stub wing still attached on the port side
    part.polygon([(1, 2.5), (-3, 7.5), (-6, 7.5), (-5, 2.5)], 1, 1.9, "steel")
    px_, py_ = part.xy()
    part.paint_top((py_ > 5.5) & (py_ < 6.5) & (px_ < -2), "steel2")
    xg, yg, zg = np.broadcast_arrays(*part._grid())
    near = X.jagged_cut(part, 5.0, keep_lt=True, amp=1.2, seed=3, width=4.0)
    X.ribs_open(part, near & (zg > 0), step=2, rib_depth=1, stringer_z=(2,), floor=1)
    pts = ember_break(part, near, 4, n=1)
    tf = X.paste(m, part, -2, 1, ang=0.3, roll=0.2)
    # torn starboard wing, lying askew
    wing = V.Model(12, 8, 3)
    wing.polygon([(-4, -3), (2, -3), (4, 2), (0, 3), (-4, 1)], 0, 0.9, "steel")
    wx, wy = wing.xy()
    wing.paint_top((np.abs(wx + 1) < 0.6), "steel2")
    wing.paint_top((wx > 1.5) & (wy > 0), "dark")
    X.paste(m, wing, 5, -5.5, ang=-0.8, dz=0, roll=0.35)
    F.seg(m, (7, 4, 0.5), (10.5, 6.5, 1.5), 0.6, "gunmetal")
    wreck_finish(m, 211, n_craters=1, crater_r=1.3, amount=0.35)
    for (px, py) in pts:
        m.anchor("fire", *tf(px, py))
    return m


def wreck_medium():
    m = V.Model(48, 30, 16)
    part = wreck_hull(40, 8, 10, seed=301, bells=2, turret=True)
    H.armour(part, -12, -2, -4, 4, 10, 12, mat="steel", trim="steel2", under=None)   # deckhouse stub
    xg, yg, zg = np.broadcast_arrays(*part._grid())
    near = X.jagged_cut(part, 11.0, keep_lt=True, amp=2.0, seed=4, slope=0.3, width=8.0)
    X.ribs_open(part, near & (zg > 1), step=3, rib_depth=1, stringer_z=(4, 7), floor=2)
    # a gash torn into the port side
    gash = (xg > -6) & (xg < 3) & (yg > 4) & (zg > 3)
    X.ribs_open(part, gash, step=3, rib_depth=1, stringer_z=(6,))
    pts = ember_break(part, near, 5, n=3)
    tf = X.paste(m, part, 0, 1.5, ang=0.1, roll=0.1)
    # torn plate and girders drifting off the break
    plate = V.Model(10, 8, 2)
    plate.box(-4, -3, 0, 4, 3, 0.9, "radiator")
    px_, py_ = plate.xy()
    plate.paint_top(np.abs(px_) < 0.6, "steel2")
    plate.paint_top((px_ > 2) & (py_ < -1), "dark")
    X.paste(m, plate, 18, -9, ang=0.9, dz=0, roll=0.3, pitch=0.15)
    F.seg(m, (17, 6, 1), (22, 10, 2.5), 0.6, "gunmetal")
    F.seg(m, (18, 1, 1), (21, -2, 3), 0.5, "steel2")
    wreck_finish(m, 311, n_craters=2, crater_r=1.8, amount=0.38)
    for (px, py) in pts:
        m.anchor("fire", *tf(px, py))
    return m


def wreck_large():
    m = V.Model(90, 46, 22)
    # one long hull broken in two: aft half (engines, deckhouse) and the bow
    # half, drifting apart with debris between
    def hull(seed):
        h = wreck_hull(72, 11, 13, seed=seed, bells=3, turret=True)
        H.armour(h, -24, -8, -6, 6, 13, 16, mat="steel", trim="steel2", under=None)
        blk(h, -20, -12, -4, 4, 16, 17, "gunmetal")
        K.line(h, [(-16, 2), (-16, 8)], 17, "steel2")
        for s in (1, -1):
            H.armour(h, -6, 14, *sym(s, 11, 14), 1, 8, mat="rock_metal", trim="steel2")
        return h
    aft = hull(401)
    xg, yg, zg = np.broadcast_arrays(*aft._grid())
    near_a = X.jagged_cut(aft, 4.0, keep_lt=True, amp=2.5, seed=6, slope=-0.25, width=9.0)
    X.ribs_open(aft, near_a & (zg > 1), step=3, rib_depth=1, stringer_z=(4, 8), floor=2)
    pa = ember_break(aft, near_a, 7, n=3)
    tfa = X.paste(m, aft, -4, -4, ang=0.06, roll=0.08)
    bow = hull(402)
    xg, yg, zg = np.broadcast_arrays(*bow._grid())
    near_b = X.jagged_cut(bow, 4.0, keep_lt=False, amp=2.5, seed=8, slope=-0.25, width=9.0)
    X.ribs_open(bow, near_b & (zg > 1), step=3, rib_depth=1, stringer_z=(4, 8), floor=2)
    pb = ember_break(bow, near_b, 9, n=2)
    tfb = X.paste(m, bow, 4, 9, ang=-0.3, roll=-0.15)
    # debris between the halves
    for (p0, p1, r, mat) in (((4, -2, 1), (9, -8, 2), 0.7, "gunmetal"), ((1, 6, 1), (6, 9, 4), 0.6, "steel2"),
                             ((8, -14, 1), (13, -17, 1), 0.8, "gunmetal2")):
        F.seg(m, p0, p1, r, mat)
    plate = V.Model(10, 8, 2)
    plate.box(-4, -3, 0, 4, 3, 0.9, "steel")
    X.paste(m, plate, 2, -15, ang=0.5, roll=0.3, pitch=0.1)
    wreck_finish(m, 411, n_craters=3, crater_r=2.2, amount=0.38)
    for (px, py) in pa:
        m.anchor("fire", *tfa(px, py))
    for (px, py) in pb:
        m.anchor("fire", *tfb(px, py))
    return m


def wreck_chunk(k):
    m = V.Model(14, 12, 6)
    if k == 0:
        # bent armour plate with a seam and a scorch hole
        p = V.Model(12, 8, 3)
        p.box(-5, -3.5, 0, 5, 3.5, 0.9, "radiator")
        px, py = p.xy()
        p.paint_top((np.abs(px) < 0.6) | (np.abs(py) > 3), "steel2")
        p.carve((np.hypot(px - 2.5, py - 1) < 1.3)[:, :, None] & np.ones(p.g.shape, bool))
        X.paste(m, p, 0, 0, ang=0.4, roll=0.25, pitch=0.12)
        X.scorch(m, m.heights() > 0, seed=501, scale=3.0, amount=0.5)
    elif k == 1:
        # snapped I-beam girder with lightening holes
        g = V.Model(14, 5, 4)
        blk(g, -6, 6, -2, 2, 0, 1, "gunmetal")
        blk(g, -6, 6, -0.5, 0.5, 1, 3, "steel2")
        blk(g, -6, 6, -2, 2, 3, 4, "gunmetal")
        gx, gy, gz = g._grid()
        g.g[(np.mod(np.floor(gx + g.cx), 3) == 1) & (np.abs(gy) < 0.6) & (gz > 1) & (gz < 2)] = 0
        g.g[(gx > 3) & (gy < -0.2) & (gz > 2)] = 0
        X.paste(m, g, 0, 0, ang=-0.55, pitch=0.12)
        X.scorch(m, m.heights() > 0, seed=502, scale=3.0, amount=0.4)
    else:
        # torn rib frame section with a hot edge
        r = V.Model(12, 12, 5)
        rx, ry, rz = r._grid()
        rr = np.hypot(rx, ry)
        r.fill((rr > 3.2) & (rr < 5.2) & (rz < 2) & (ry > -1.5), "steel2")
        r.fill((rr > 4.2) & (rr < 5.2) & (rz < 3) & (ry > -1.5), "gunmetal")
        r.fill((np.abs(rx) < 0.8) & (rr < 5.0) & (ry > 0) & (rz < 1), "gunmetal2")
        X.paste(m, r, 0, 1, ang=0.3, roll=0.15)
        X.scorch(m, m.heights() > 0, seed=503, scale=3.0, amount=0.5)
        K.paint(m, -4.2, -0.8, "ember")
        K.paint(m, 4.8, 1.8, "ember")
        m.anchor("fire", -4.2, -0.8)
    X.settle(m)
    return m


MODELS = {
    "vx_war_interceptor": interceptor,
    "vx_war_corvette": corvette,
    "vx_war_destroyer": destroyer,
    "vx_war_cruiser": cruiser,
    "vx_war_dreadnought": dreadnought,
    "vx_war_repair": repair,
    "vx_build_scaffold": scaffold,
    "vx_build_hull_0": lambda: build_hull(0),
    "vx_build_hull_1": lambda: build_hull(1),
    "vx_build_hull_2": lambda: build_hull(2),
    "vx_wreck_small": wreck_small,
    "vx_wreck_medium": wreck_medium,
    "vx_wreck_large": wreck_large,
    "vx_wreck_chunk_0": lambda: wreck_chunk(0),
    "vx_wreck_chunk_1": lambda: wreck_chunk(1),
    "vx_wreck_chunk_2": lambda: wreck_chunk(2),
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
