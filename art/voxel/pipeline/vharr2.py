"""Vharr faction warships, second pass (concept sheet factions_b.png).
Run from the repo root:

    python3 art/voxel/pipeline/vharr2.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x.
Same colour language as vharr.py, with more near-black structure showing:
charcoal hulls (gunmetal / gunmetal2 / dark / red_dark) carrying red armour
accents and red curved blades, glowing red slits and cells, red thrusters.

  vx_vharr_interceptor  needle fuselage, long swept-back claw blades
  vx_vharr_corvette     forked jaw prow with mandibles, outrigger engines
  vx_vharr_destroyer    anti-capital: full-length glowing beam-lance spine
  vx_vharr_cruiser      crest of arching sickle blades, six beam turrets
  vx_vharr_battleship   hammer prow, stacked flank blades, twin reactor eyes
  vx_vharr_carrier      hive carrier: glowing brood-cell bays under rib claws
  vx_vharr_shipyard     hive spawning cradle with a half-grown ship, claws

Anchors: engine (one per bell, rear face), muzzle (weapon tips), lights (red
glow points); carrier also bays; shipyard: lights, berth, sparks.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_vharr as X  # noqa: E402
import kit_vharr2 as Y  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t45 import poly2d, mir  # noqa: E402


def hz(m, x, y):
    return int(m.heights()[K.ij(m, x, y)])


def top_mat(m):
    h = m.heights()
    ii, jj = np.nonzero(h)
    t = np.zeros(h.shape, np.uint8)
    t[ii, jj] = m.g[ii, jj, h[ii, jj] - 1]
    return t


def hullpanels(m, seed, region=None, **kw):
    """Charcoal panelling on every plain gunmetal deck (optionally inside a
    region mask)."""
    t = top_mat(m)
    msk = (t == V.M["gunmetal"]) | (t == V.M["gunmetal2"])
    if region is not None:
        msk &= region
    Y.panels(m, msk, seed=seed, **kw)


# ------------------------------------------------------------ interceptor


def interceptor():
    m = V.Model(30, 22, 12)
    # needle fuselage
    X.slab(m, [(-11, -1.8), (2, -2.2), (10, -1), (13, -0.5), (13, 0.5), (10, 1), (2, 2.2), (-11, 1.8)],
           1, 4, "gunmetal2", top="gunmetal", rim="dark")
    X.plate(m, [(3, -1), (12, -0.4), (12, 0.4), (3, 1)], "red", rim=None)
    m.paint_top(rect(m, -1, 3, -1, 1), "dark")
    K.paint(m, 2.5, 0, "red_glow")
    m.paint_top(rect(m, -9, -2, -0.5, 0.5), "red_dark")
    # long swept-back claw blades (the silhouette): root mid-hull, tips far aft
    for s in (1, -1):
        X.claw(m, (4, 1.5 * s, 3), (-3, 6 * s, 4), (-15, 10.5 * s, 4), w=(2.0, 0.5), h=(0.9, 0.5),
               seg=3, side="red_dark")
        # lower inner blades, shorter, also swept
        X.claw(m, (-1, 1.5 * s, 1), (-6, 5 * s, 1), (-13, 6.5 * s, 1), w=(1.3, 0.5), h=(0.6, 0.5),
               seg=3, body="red_dark", side="red_dark", notch="gunmetal2")
        # nose canard spikes
        X.claw(m, (8, 1 * s, 2), (7, 3 * s, 2), (4, 4.5 * s, 2), w=(0.9, 0.5), h=(0.5, 0.5), seg=0,
               body="red2")
    t = X.lance(m, 12, 15, 0, 2, r=0.5, collar=1)
    m.anchor("muzzle", t, 0)
    for s in (1, -1):
        K.v(m, 4, 4.5 * s, 2, "red_glow")
        m.anchor("muzzle", 4.5, 4.5 * s)
    blk(m, -13, -9, -2, 2, 1, 5, "gunmetal2")
    X.thruster(m, -15, 0, 2.5, 2.1, length=2)
    X.slits(m, -9, 10, [2], seed=21)
    for s in (1, -1):
        X.lamp(m, -14.5, 10.5 * s, 4)
    return m


# --------------------------------------------------------------- corvette


def corvette():
    m = V.Model(52, 30, 16)
    # main body: charcoal, hunched toward the rear
    X.slab(m, [(-20, -5), (0, -6.5), (10, -6), (10, 6), (0, 6.5), (-20, 5)], 1, 8, "gunmetal2",
           top="gunmetal", rim="dark")
    X.slab(m, [(-19, -3.5), (-2, -3.5), (3, -2), (3, 2), (-2, 3.5), (-19, 3.5)], 8, 11, "gunmetal2",
           top="gunmetal", rim="red_dark")
    hullpanels(m, 2)
    m.paint_top(rect(m, -17, 1, -0.5, 0.5), "red_dark")
    X.grill(m, -12, 0, nx=2, ny=1)
    # forked jaw prow: two armoured prongs with a glowing gullet between
    for s in (1, -1):
        X.slab(m, mir([(6, 1.5), (18, 2), (23, 3), (22, 5.5), (8, 6.5)], s), 1, 7, "gunmetal2",
               top="gunmetal", rim="dark")
        hullpanels(m, 3, poly2d(m, mir([(6, 1.5), (18, 2), (23, 3), (22, 5.5), (8, 6.5)], s)), lx=(3, 5))
        X.plate(m, mir([(8, 4.2), (18, 3.8), (21, 4.5), (20, 5.4), (8, 6.2)], s), "red2", rim="red")
        K.paint(m, 19.5, 3.2 * s, "red_glow")
    m.paint_top(rect(m, 7, 19, -1.5, 1.5), "red_glow_dim")
    t = X.lance(m, 10, 22, 0, 2, r=0.5, collar=1)
    m.anchor("muzzle", t, 0)
    # mandibles: big claws bulging out and hooking in ahead of the jaws
    for s in (1, -1):
        X.claw(m, (2, 6 * s, 5), (18, 14.5 * s, 5), (26, 4.5 * s, 3), w=(2.6, 0.5), h=(1.3, 0.5),
               seg=4, glow="red_glow_dim", glow_every=6)
        # inner fang
        X.claw(m, (14, 6 * s, 2), (21, 8 * s, 2), (24, 6.5 * s, 1), w=(1.2, 0.5), h=(0.6, 0.5), seg=0,
               body="red2", side="red_dark")
        m.anchor("muzzle", 25.5, 4.5 * s)
    # outrigger engine nacelles with swept rear blades
    for s in (1, -1):
        X.slab(m, mir([(-23, 4), (-10, 5), (-12, 10), (-23, 10)], s), 1, 8, "gunmetal2", top="gunmetal",
               rim="dark")
        X.plate(m, mir([(-21, 8), (-13, 8), (-14, 9.6), (-21, 9.6)], s), "red2", rim=None)
        X.thruster(m, -25, 7.2 * s, 4, 2.6, length=3)
        X.claw(m, (-13, 9 * s, 7), (-17, 13 * s, 8), (-25, 14.5 * s, 8), w=(2.0, 0.5), h=(0.9, 0.5),
               seg=3, side="red_dark")
    X.thruster(m, -23, 0, 6, 2.0, length=3)
    X.spine(m, -8, 0, 11, 5, 4, base=3.0, thick=0.5, glow="red_glow_dim")
    X.slits(m, -20, 20, [3, 5], seed=22)
    for s in (1, -1):
        X.lamp(m, -24.5, 14.5 * s, 8)
        X.lamp(m, 10, 13.5 * s, 5)
    return m


# -------------------------------------------------------------- destroyer


def destroyer():
    m = V.Model(92, 40, 24)
    # long narrow hull
    X.slab(m, [(-36, -8), (6, -8), (18, -5), (22, -3), (22, 3), (18, 5), (6, 8), (-36, 8)], 1, 9,
           "gunmetal2", top="gunmetal", rim="dark")
    X.slab(m, [(-33, -5.5), (12, -5.5), (18, -3.5), (18, 3.5), (12, 5.5), (-33, 5.5)], 9, 12,
           "gunmetal2", top="gunmetal2", rim="dark")
    hullpanels(m, 4)
    # side armour scales (sparse: charcoal shows between)
    for s in (1, -1):
        for x0 in (-30, -14, 2):
            X.plate(m, mir([(x0, 6), (x0 + 9, 6), (x0 + 10, 8), (x0 + 1, 8)], s),
                    "red" if x0 == 2 else "red2", rim="red_dark")
        X.grill(m, -22, 4 * s, nx=2, ny=1)
        X.grill(m, -6, 4 * s, nx=2, ny=1)
    # the lance spine: glowing trench the whole length, barrel far forward
    Y.trench(m, -34, 22, 0, 1.0, 12, every=6)
    for cx in range(-30, 20, 8):                                # coil clamps over the trench
        blk(m, cx, cx + 2, -3, 3, 12, 14, "dark")
        blk(m, cx, cx + 2, -3, 3, 13, 14, "gunmetal2")
        blk(m, cx, cx + 2, -3, -2, 13, 14, "red2")
        blk(m, cx, cx + 2, 2, 3, 13, 14, "red2")
    m.cylinder((22, 0, 8.5), 2.2, 20, "x", "gunmetal2")
    blk(m, 22, 42, -1, 1, 10, 11, "red_glow_dim")
    for xc in (24, 30, 36):
        m.cylinder((xc, 0, 8.5), 3.6, 1.5, "x", "dark")
        m.cylinder((xc, 0, 8.5), 3.6, 0.6, "x", "red2")
        K.paint(m, xc + 0.5, 0, "red_glow")
    m.cylinder((42, 0, 8.5), 1.4, 2.5, "x", "dark")
    blk(m, 43, 45, -1, 1, 8, 10, "red_glow")
    # focusing prongs around the muzzle
    for s in (1, -1):
        X.claw(m, (34, 2.5 * s, 8), (42, 5 * s, 8), (46, 1.8 * s, 8), w=(1.0, 0.5), h=(0.7, 0.5), seg=3,
               body="red2", side="red_dark")
    m.anchor("muzzle", 45, 0)
    # secondary bow lances
    for s in (1, -1):
        t = X.lance(m, 14, 26, 4.5 * s, 3, r=0.5, collar=1.5)
        m.anchor("muzzle", t, 4.5 * s)
    # low swept-back flank blades
    for s in (1, -1):
        X.claw(m, (-4, 7.5 * s, 6), (-10, 16 * s, 5), (-28, 19.5 * s, 2), w=(3.0, 0.6), h=(1.4, 0.5),
               seg=4, side="red_dark", glow="red_glow_dim", glow_every=6)
        X.claw(m, (-24, 7.5 * s, 6), (-30, 13 * s, 6), (-44, 16 * s, 4), w=(2.6, 0.6), h=(1.2, 0.5),
               seg=4, side="red_dark")
        X.claw(m, (14, 6 * s, 5), (18, 10 * s, 5), (22, 9 * s, 3), w=(1.4, 0.5), h=(0.7, 0.5), seg=0)
    # engines
    X.slab(m, [(-42, -8), (-34, -8), (-32, -6), (-32, 6), (-34, 8), (-42, 8)], 1, 13, "gunmetal2",
           top="gunmetal", rim="dark")
    hullpanels(m, 41, rect(m, -44, -31, -9, 9), lx=(3, 4), ly=(2, 4))
    for s in (1, -1):
        X.plate(m, mir([(-41, 5), (-35, 5), (-35, 7), (-41, 7)], s), "red2", rim=None)
    X.thruster(m, -45, 0, 8, 3.4, length=4)
    for s in (1, -1):
        X.thruster(m, -45, 5.2 * s, 4, 2.6, length=4)
    X.slits(m, -34, 20, [4], seed=23, every=4)
    X.slits(m, -32, 16, [10], seed=24, every=5)
    for s in (1, -1):
        X.lamp(m, -28, 19.5 * s, 2)
        X.lamp(m, -44, 16 * s, 4)
    return m


# ---------------------------------------------------------------- cruiser


def cruiser():
    m = V.Model(116, 50, 30)
    X.slab(m, [(-46, -9), (-20, -13), (14, -12.5), (32, -8), (44, -3), (44, 3), (32, 8), (14, 12.5),
               (-20, 13), (-46, 9)], 1, 10, "gunmetal2", top="gunmetal", rim="dark")
    X.slab(m, [(-42, -6), (24, -6), (36, -2.5), (36, 2.5), (24, 6), (-42, 6)], 10, 15, "gunmetal2",
           top="gunmetal", rim="red_dark")
    hullpanels(m, 5)
    deck = m.heights() == 15
    m.paint_top(deck & (np.abs(m.xy()[1]) < 0.6), "dark")
    for s in (1, -1):
        for x0 in (-40, -24, 6):
            X.plate(m, mir([(x0, 7), (x0 + 10, 7), (x0 + 11.5, 11.5), (x0 + 1, 11.5)], s),
                    "red" if x0 != -24 else "red2", rim="red_dark", seams=[x0 + 5.5])
        X.grill(m, -10, 9.5 * s, nx=3, ny=1)
        X.grill(m, 22, 2.5 * s, nx=2, ny=1)
    # bridge visor
    X.slab(m, [(26, -2.5), (34, -1.2), (34, 1.2), (26, 2.5)], 15, 17, "dark", top="red2")
    m.paint_top(rect(m, 30, 34, -1, 1), "red_glow_dim")
    K.paint(m, 33.5, 0, "red_glow")
    # blade crest: arching sickles from both deck edges hooking over the spine
    for (cx, hh, y0) in ((18, 14, 10), (-2, 17, 12), (-22, 15, 12.5), (-40, 11, 9)):
        for s in (1, -1):
            Y.sickle(m, cx, y0, 9, s, 6, hh, rake=7, tip_y=2.5)
    # lateral claws and forward spurs
    for s in (1, -1):
        X.claw(m, (-2, 12 * s, 8), (-8, 22 * s, 7), (-26, 24.5 * s, 3), w=(3.4, 0.6), h=(1.6, 0.5),
               seg=5, side="red_dark", glow="red_glow_dim", glow_every=6)
        X.claw(m, (-36, 10 * s, 7), (-42, 17 * s, 7), (-55, 18 * s, 4), w=(2.6, 0.6), h=(1.2, 0.5),
               seg=4, side="red_dark")
        X.claw(m, (28, 8 * s, 6), (38, 13 * s, 5), (49, 9 * s, 3), w=(2.0, 0.5), h=(1.0, 0.5), seg=4,
               side="red_dark")
    # prow twin lances
    for s in (1, -1):
        t = X.lance(m, 38, 55, 2.0 * s, 6, r=0.5, collar=1.5)
        m.anchor("muzzle", t, 2.0 * s)
    # six beam turrets on the hull shoulders
    for (tx, ty) in ((28, 6.0), (28, -6.0), (8, 9.5), (8, -9.5), (-12, 10.5), (-12, -10.5)):
        tip = X.turret(m, tx, ty, hz(m, tx, ty), r=2.7, barrel=6)
        m.anchor("muzzle", tip[0], tip[1])
    # engines
    X.slab(m, [(-54, -11), (-46, -12), (-43, -9), (-43, 9), (-46, 12), (-54, 11)], 1, 14, "gunmetal2",
           top="gunmetal", rim="dark")
    hullpanels(m, 51, rect(m, -56, -42, -13, 13), lx=(3, 5))
    for s in (1, -1):
        X.plate(m, mir([(-52, 7), (-45, 7), (-45, 10), (-52, 10)], s), "red2", rim=None)
    for s in (1, -1):
        X.thruster(m, -57, 4.2 * s, 8, 3.4, length=4)
        X.thruster(m, -57, 9.5 * s, 4, 2.6, length=4)
    X.slits(m, -44, 42, [3, 6], seed=25, every=4)
    X.slits(m, -40, 34, [12], seed=26)
    for s in (1, -1):
        X.lamp(m, -26, 24.5 * s, 3)
        X.lamp(m, -55, 18 * s, 4)
        X.lamp(m, 49, 9 * s, 3)
    return m


# ------------------------------------------------------------- battleship


def battleship():
    m = V.Model(140, 60, 40)
    x, y = m.xy()
    # heavy three-tier hull
    X.slab(m, [(-58, -18), (20, -19), (42, -15), (52, -12), (58, -12), (58, 12), (52, 12), (42, 15),
               (20, 19), (-58, 18)], 1, 12, "gunmetal2", top="gunmetal", rim="dark")
    X.slab(m, [(-54, -13), (30, -13), (48, -9), (48, 9), (30, 13), (-54, 13)], 12, 18, "gunmetal2",
           top="gunmetal", rim="dark")
    X.slab(m, [(-44, -8.5), (14, -8.5), (24, -5), (24, 5), (14, 8.5), (-44, 8.5)], 18, 23, "gunmetal2",
           top="gunmetal2", rim="red_dark")
    hullpanels(m, 6, lx=(5, 9), ly=(3, 7))
    for s in (1, -1):
        for x0 in (-52, -30, -8, 14):
            X.plate(m, mir([(x0, 13.5), (x0 + 12, 13.5), (x0 + 13.5, 18), (x0 + 1, 18)], s), "red",
                    rim="red2", n=2, seams=[x0 + 6.5])
        for x0 in (-48, 0):
            X.plate(m, mir([(x0, 9), (x0 + 14, 9), (x0 + 15, 12.5), (x0 + 1, 12.5)], s), "red2",
                    rim="red_dark")
        X.grill(m, -20, 11 * s, nx=3, ny=1)
        X.grill(m, 36, 7 * s, nx=2, ny=1)
    m.paint_top((m.heights() == 23) & (np.abs(y) < 0.6), "dark")
    # hammer prow: armoured face, red-plated, glowing gullet
    X.slab(m, [(46, -13), (62, -11), (64, -7), (64, 7), (62, 11), (46, 13)], 1, 14, "gunmetal2",
           top="gunmetal", rim="dark")
    for s in (1, -1):
        X.plate(m, mir([(48, 4), (61, 4), (62, 9), (60, 11.5), (48, 12)], s), "red", rim="red2",
                seams=[54.5])
    m.paint_top(rect(m, 54, 63, -2, 2), "red_glow_dim")
    t = X.lance(m, 48, 70, 0, 15, r=1.5, collar=2.5, band_every=4)
    m.anchor("muzzle", t, 0)
    for s in (1, -1):
        t = X.lance(m, 60, 70, 8.5 * s, 6, r=1.0, collar=2.0)
        m.anchor("muzzle", t, 8.5 * s)
    # twin reactor eyes side by side in an armoured collar
    X.slab(m, [(-38, -15), (-12, -15), (-6, -9), (-6, 9), (-12, 15), (-38, 15)], 18, 24, "dark",
           top="gunmetal2", rim="red_dark")
    hullpanels(m, 62, rect(m, -39, -5, -16, 16), lx=(3, 5), ly=(2, 4))
    for s in (1, -1):
        X.eye(m, -23, 7.2 * s, 24, 5.2, rings=3)
    # stacked dorsal blades: pairs of raked spines, a tall rank and a short one
    for (sx, hh, rk) in ((16, 9, 6), (6, 12, 8), (-2, 9, 6), (-44, 10, 7)):
        for s in (1, -1):
            X.spine(m, sx, 3.5 * s, 23, hh, rk, base=3.5, thick=1.0, glow="red_glow_dim")
    X.spine(m, 11, 0, 23, 15, 10, base=4.5, thick=1.0, glow="red_glow_dim")
    # stacked flank blades (three layers per station)
    for s in (1, -1):
        Y.stacked(m, 24, 17, s, (3, 8, 13), 13, 22, w=4.4, seg=6, side="red_dark",
                  glow="red_glow_dim", glow_every=8)
        Y.stacked(m, -8, 18, s, (3, 8, 13), 12, 24, w=4.4, seg=6, side="red_dark",
                  glow="red_glow_dim", glow_every=8)
        Y.stacked(m, -38, 17, s, (4, 9), 11, 20, w=3.8, seg=6, side="red_dark")
    # broadside turrets
    for (tx, ty) in ((32, 13), (32, -13), (-28, 14.5), (-28, -14.5), (40, 6), (40, -6)):
        tip = X.turret(m, tx, ty, hz(m, tx, ty), r=2.6, barrel=6)
        m.anchor("muzzle", tip[0], tip[1])
    # engine block
    X.slab(m, [(-68, -16), (-64, -20), (-56, -20), (-52, -16), (-52, 16), (-56, 20), (-64, 20), (-68, 16)],
           1, 24, "gunmetal2", top="gunmetal", rim="dark")
    hullpanels(m, 61, rect(m, -70, -51, -21, 21), lx=(3, 5))
    for s in (1, -1):
        X.plate(m, mir([(-66, 13), (-56, 13), (-56, 15), (-62, 19), (-66, 16)], s), "red2", n=2)
        X.grill(m, -61, 11 * s, nx=2, ny=2)
    m.paint_top(rect(m, -67, -53, -2, 2), "dark")
    X.thruster(m, -71, 0, 15, 5.0, length=4)
    X.thruster(m, -71, 0, 5, 3.6, length=4)
    for s in (1, -1):
        X.thruster(m, -71, 10.5 * s, 11, 4.4, length=4)
        X.thruster(m, -71, 15.5 * s, 4, 3.2, length=4)
    X.slits(m, -66, 56, [4, 8], seed=27, every=4)
    X.slits(m, -52, 46, [14], seed=28)
    X.slits(m, -42, 22, [20], seed=29)
    for s in (1, -1):
        X.lamp(m, 4, 29 * s, 11)
        X.lamp(m, -66, 18 * s, 6)
    return m


# ---------------------------------------------------------------- carrier


def carrier():
    m = V.Model(130, 60, 34)
    x, y = m.xy()
    # central hull
    X.slab(m, [(-54, -9), (-20, -11), (30, -10), (46, -6), (54, -2.5), (54, 2.5), (46, 6), (30, 10),
               (-20, 11), (-54, 9)], 1, 14, "gunmetal2", top="gunmetal", rim="dark")
    X.slab(m, [(-48, -5.5), (34, -5.5), (44, -2), (44, 2), (34, 5.5), (-48, 5.5)], 14, 18,
           "gunmetal2", top="gunmetal2", rim="red_dark")
    hullpanels(m, 7)
    for x0 in range(-44, 32, 24):
        X.plate(m, [(x0, -4), (x0 + 9, -4), (x0 + 9, 4), (x0, 4)], "red2", rim="red_dark")
    # brood-bay sponsons on both flanks
    for s in (1, -1):
        X.slab(m, mir([(-42, 9), (26, 9), (34, 12), (30, 26), (-34, 27), (-44, 20)], s), 1, 11,
               "gunmetal2", top="gunmetal", rim="dark")
        hullpanels(m, 8 + (s > 0), poly2d(m, mir([(-44, 9), (34, 9), (34, 30), (-44, 30)], s)))
        for k, (bx, br) in enumerate(((24, 3.8), (9, 4.6), (-9, 4.6), (-27, 4.6))):
            Y.brood_pit(m, bx, 18 * s, br, 5.0, 7, eggs=1, seed=31 + k + (s > 0) * 7)
        # armoured outer rim
        X.plate(m, mir([(-34, 25), (30, 24.2), (30, 26), (-34, 27)], s), "red", rim=None)
        # bay mouths facing forward (launch hatches)
        for yc in (15.5, 21):
            blk(m, 30, 34, yc * s - 2, yc * s + 2, 2, 8, "dark")
            blk(m, 33, 34, yc * s - 1.5, yc * s + 1.5, 3, 7, "red_glow_dim")
            blk(m, 33, 34, yc * s - 0.5, yc * s + 0.5, 4, 6, "red_glow")
            m.anchor("bays", 34, yc * s)
        # rib claws arching over each bay (a rib cage)
        for rx in (20, 2, -16, -34):
            X.sweep(m, [(rx + 2, 8 * s, 15), (rx, 18 * s, 21), (rx - 3, 27 * s, 16), (rx - 6, 30 * s, 5)],
                    (1.6, 1.6, 1.0), (0.6, 0.6, 0.6), mode="flat", seg=4, side="red_dark", power=1.0)
        # side wall cells
    Y.wall_cells(m, -42, 34, [3, 7], every=4, seed=33)
    # prow: head with short mandibles and a lance
    for s in (1, -1):
        X.claw(m, (40, 7 * s, 8), (52, 12 * s, 7), (60, 4.5 * s, 5), w=(2.4, 0.5), h=(1.2, 0.5), seg=4,
               side="red_dark")
    t = X.lance(m, 50, 64, 0, 8, r=1.0, collar=2.0)
    m.anchor("muzzle", t, 0)
    X.slab(m, [(36, -2.5), (46, -1.2), (46, 1.2), (36, 2.5)], 18, 20, "dark", top="red2")
    m.paint_top(rect(m, 41, 46, -1, 1), "red_glow_dim")
    # defence turrets on the spine
    for (tx, ty) in ((28, 0), (-2, 0), (-30, 0)):
        tip = X.turret(m, tx, ty, hz(m, tx, ty), r=2.4, barrel=5)
        m.anchor("muzzle", tip[0], tip[1])
    # reactor eye at the rear of the spine
    X.slab(m, [(-52, -8), (-38, -8), (-34, -4), (-34, 4), (-38, 8), (-52, 8)], 14, 20, "dark",
           top="gunmetal2", rim="red_dark")
    X.eye(m, -44, 0, 20, 5.0, rings=3)
    # engines
    X.slab(m, [(-62, -10), (-54, -11), (-50, -9), (-50, 9), (-54, 11), (-62, 10)], 1, 16, "gunmetal2",
           top="gunmetal", rim="dark")
    hullpanels(m, 71, rect(m, -64, -49, -12, 12), lx=(3, 5))
    for s in (1, -1):
        X.thruster(m, -65, 4.5 * s, 9, 3.6, length=4)
        X.thruster(m, -65, 7.5 * s, 3, 2.4, length=4)
        X.claw(m, (-46, 22 * s, 8), (-54, 25 * s, 8), (-64, 22 * s, 6), w=(2.2, 0.5), h=(1.0, 0.5), seg=3,
               side="red_dark")
    X.slits(m, -52, 52, [10, 12], seed=34, every=4)
    for s in (1, -1):
        X.lamp(m, -64, 22 * s, 6)
        X.lamp(m, -24 - 7, 30 * s, 6)
        X.lamp(m, 60, 4.5 * s, 5)
    return m


# --------------------------------------------------------------- shipyard


def shipyard():
    m = V.Model(90, 70, 32)
    x, y = m.xy()
    rr = np.hypot(x + 30, y)
    # cradle bed: long trough, dark floor with a glowing amniotic channel
    X.slab(m, [(-30, -17), (28, -15), (38, -11), (38, 11), (28, 15), (-30, 17)], 0, 4, "gunmetal2",
           top="gunmetal", rim="dark")
    hullpanels(m, 40, lx=(3, 6), ly=(2, 4))
    bed = poly2d(m, [(-26, -11), (28, -9.5), (34, -6), (34, 6), (28, 9.5), (-26, 11)])
    K.cut_above(m, bed, 2)
    m.paint_top(bed, "red_dark")
    m.paint_top(bed & (np.abs(y) < 7.5) & (x < 30), "red_glow_dim")
    m.paint_top(bed & (np.abs(y) < 7.5) & (np.mod(np.floor(x + 100), 5) == 0), "red_dark")
    # hive mass at the rear: stepped organic dome with the reactor eye
    m.ellipsoid((-31, 0, 0), (13, 22, 12), "gunmetal2")
    m.ellipsoid((-33, 0, 0), (10, 15, 17), "gunmetal2")
    a = np.arctan2(y, x + 31)
    h0 = m.heights()
    hive = (rr > 8) & (h0 > 4) & (x < -18)
    m.paint_top(hive, "gunmetal")
    m.paint_top(hive & (np.mod(np.floor((a + np.pi) / (np.pi / 9)), 2) == 0), "gunmetal2")
    m.paint_top(hive & (np.mod(np.floor((a + np.pi) / (np.pi / 9)), 4) == 0) & (rr < 15), "red2")
    m.paint_top(hive & (np.mod(a + np.pi, np.pi / 9) < 0.12), "dark")
    X.eye(m, -34, 0, 15, 5.5, rings=3)
    # brood cells on the hive flanks
    flank = (h0 > 3) & (h0 < 9) & (x < -22) & (np.abs(y) > 12)
    Y.cells(m, flank, w=2, h=2, seed=41, hot_every=6, dark_frac=0.45)
    # the half-grown ship: armoured bow, then a skeleton of rib frames over
    # a glowing womb floor toward the hive
    X.slab(m, [(8, -6), (20, -5.5), (30, -2), (30, 2), (20, 5.5), (8, 6)], 2, 10, "gunmetal2",
           top="gunmetal", rim="dark")
    for s in (1, -1):
        X.plate(m, mir([(10, 2), (19, 2), (26, 1.5), (20, 5), (10, 5.5)], s), "red", rim="red2")
    m.paint_top(rect(m, 10, 27, -0.5, 0.5), "dark")
    K.paint(m, 27, 0, "red_glow")
    blk(m, -20, 8, -1.5, 1.5, 2, 5, "gunmetal2")                 # exposed keel
    blk(m, -20, 8, -0.5, 0.5, 4, 5, "red_glow")
    for rx in (5, 1, -3, -7, -11, -15, -19):
        hw = 6 if rx > -8 else 5
        Y.rib_frame(m, rx, hw, 2, 10 if rx > -8 else 8)
    X.spine(m, 16, 0, 10, 6, 4, base=2.5, thick=0.5, glow="red_glow_dim")
    X.spine(m, 4, 0, 5, 4, 3, base=1.5, thick=0.5)
    # cradle claws: big hooked fingers out from the trough rim, rising and
    # curling back over the growing hull
    for s in (1, -1):
        for (cx, hh, lean) in ((24, 20, 3), (11, 24, 2), (-2, 25, 1), (-14, 21, 0)):
            X.sweep(m, [(cx, 15 * s, 3), (cx + lean, 31 * s, 5), (cx + lean * 2, 30 * s, hh + 2),
                        (cx + lean * 3, 10 * s, hh)],
                    (2.8, 2.8, 1.6), (0.6, 0.6, 0.6), mode="flat", seg=4, side="red_dark", power=0.9,
                    glow="red_glow_dim", glow_every=6)
        # mouth claws hooking forward-in at the cradle entrance
        X.claw(m, (32, 12 * s, 3), (46, 24 * s, 5), (44, 7 * s, 7), w=(2.6, 0.6), h=(1.4, 0.6), seg=4,
               side="red_dark")
        # outer spikes on the hive
        for k, ang in enumerate((1.5, 2.0, 2.5)):
            c, sn = np.cos(ang), np.sin(ang) * s
            X.claw(m, (-31 + 20 * c, 21 * sn, 3), (-31 + 26 * c, 27 * sn, 4),
                   (-31 + 29 * c - 3, 33 * sn, 3), w=(1.8, 0.5), h=(1.0, 0.5), seg=0, side="red_dark")
        # umbilical feeds from the hive to the growing hull
        Y.glow_line(m, [(-20, 7 * s), (-12, 8.5 * s), (0, 8.5 * s), (8, 6.5 * s)], 3,
                    nodes=[(-12, 8.5 * s), (0, 8.5 * s)])
    m.anchor("berth", 4, 0)
    for (sx_, sy_, sz_) in ((5, 5.5, 10), (5, -5.5, 10), (-3, 5.5, 10), (-11, -4.5, 8), (-15, 4.5, 8),
                            (8, 0, 10)):
        K.v(m, sx_, sy_, sz_, "red_glow")
        m.anchor("sparks", sx_, sy_)
    for (lx, ly) in ((44, 7), (44, -7), (37, 0)):
        X.lamp(m, lx, ly)
    for s in (1, -1):
        X.lamp(m, -31 + 29 * np.cos(2.5) - 3, 33 * np.sin(2.5) * s)
    X.slits(m, -30, 38, [1, 2], seed=42, every=5, only=("gunmetal2", "dark"))
    return m


MODELS = {
    "vx_vharr_interceptor": interceptor,
    "vx_vharr_corvette": corvette,
    "vx_vharr_destroyer": destroyer,
    "vx_vharr_cruiser": cruiser,
    "vx_vharr_battleship": battleship,
    "vx_vharr_carrier": carrier,
    "vx_vharr_shipyard": shipyard,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-22s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
