"""Vharr faction warships (enemy), after concept sheet factions_b.png.
Run from the repo root:

    python3 art/voxel/pipeline/vharr.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x.
Colour language: deep red armour plates (red / red2) with dark seams over
near-black structure (gunmetal2 / dark / red_dark), curved blade claws and
raked spine blades, glowing red slits, grills and engine bells (red_glow),
red beam lances.

  vx_vharr_fighter   dart with raked wing blades and hooked lower claws
  vx_vharr_raider    gunship: forward mandible claws, glowing eye, twin lances
  vx_vharr_frigate   long layered hull, dorsal spines, swept-back claws
  vx_vharr_capital   dreadnought: triple prow, spine-blade row, crescent
                     claws, red reactor eye
  vx_vharr_hauler    armoured spiky transport with cargo pods
  vx_vharr_outpost   hive fortress: ring of inward-curving blades, red core

Anchors: engine (one per bell, rear face), muzzle (weapon tips), lights (red
glow points); outpost: lights, dock, core.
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
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t45 import poly2d, mir, layers  # noqa: E402


def both(fn):
    for s in (1, -1):
        fn(s)


# ---------------------------------------------------------------- fighter


def fighter():
    m = V.Model(24, 22, 12)
    # fuselage: charcoal keel, red armour nose and spine, glowing eye slits
    X.slab(m, [(-9, -3), (2, -3), (9, -1), (9, 1), (2, 3), (-9, 3)], 1, 4, "gunmetal2", top="gunmetal",
           rim="dark")
    X.plate(m, [(0, -2), (5, -1.5), (9, -0.5), (9, 0.5), (5, 1.5), (0, 2)], "red", rim="red2")
    X.plate(m, [(-8, -1), (-1, -1), (-1, 1), (-8, 1)], "red2", rim=None)
    m.paint_top(rect(m, 1, 3, -1, 1), "dark")                        # canopy
    K.paint(m, 1.5, 0.5, "red_glow_dim")
    for s in (1, -1):
        K.paint(m, 6.5, 1.0 * s, "red_glow")                          # eye slits
    # raked wing blades rising aft and out (the concept's tall back fins)
    for s in (1, -1):
        X.claw(m, (1, 2.0 * s, 4), (-2, 6 * s, 5), (-9, 10 * s, 7), w=(2.8, 0.5), h=(0.9, 0.5),
               seg=3)
    # hooked lower claws curving forward-in
    for s in (1, -1):
        X.claw(m, (-5, 2.5 * s, 1), (2, 9.5 * s, 1), (8, 6 * s, 1), w=(1.4, 0.5), h=(0.6, 0.5),
               seg=4, side="red_dark")
    # nose lance
    t = X.lance(m, 8, 12, 0, 2, r=0.5, collar=1)
    m.anchor("muzzle", t, 0)
    m.anchor("muzzle", 8, 6)
    m.anchor("muzzle", 8, -6)
    # engine
    blk(m, -10, -6, -2.5, 2.5, 1, 5, "gunmetal2")
    X.thruster(m, -12, 0, 3, 2.4, length=3)
    X.slits(m, -8, 8, [2], seed=1)
    for s in (1, -1):
        X.lamp(m, -9, 10 * s, 7)
    return m


# ----------------------------------------------------------------- raider


def raider():
    m = V.Model(44, 34, 18)
    # core body: charcoal hull, layered red plates, head with glowing eye
    X.slab(m, [(-17, -5), (6, -6), (13, -4), (16, -2), (16, 2), (13, 4), (6, 6), (-17, 5)], 1, 7,
           "gunmetal2", top="gunmetal", rim="dark")
    for s in (1, -1):
        X.plate(m, mir([(-15, 1.5), (-5, 1.5), (-4, 4.5), (-15, 4)], s), "red2", rim="red")
        X.plate(m, mir([(-2, 1.5), (7, 1.5), (11, 2.5), (8, 5), (-2, 5)], s), "red", rim="red2")
    x, y = m.xy()
    m.paint_top(rect(m, -13, 4, -0.5, 0.5), "dark")
    X.eye(m, 10.5, 0, 6, 2.0, rings=1, dome=False)
    X.grill(m, -9, 0, nx=2, ny=1)
    # forward mandible claws (the raider's signature): from the hull sides
    # bulging out and hooking forward-in past the nose
    for s in (1, -1):
        X.claw(m, (-8, 5 * s, 5), (6, 19 * s, 5), (21, 7.5 * s, 3), w=(3.0, 0.6), h=(1.6, 0.6),
               seg=5, glow="red_glow_dim", glow_every=5)
        # backswept upper blades
        X.claw(m, (-5, 4 * s, 7), (-11, 9 * s, 9), (-20, 13 * s, 10), w=(2.4, 0.5), h=(1.0, 0.5), seg=4)
        # small lower rear claws
        X.claw(m, (-14, 5 * s, 2), (-18, 9 * s, 2), (-21, 8 * s, 1), w=(1.4, 0.5), h=(0.8, 0.5), seg=0,
               side="red_dark")
    # dorsal fin
    X.spine(m, -4, 0, 7, 6, 5, base=3.5, thick=1.0, glow="red_glow_dim")
    # twin beam lances under the head
    for s in (1, -1):
        t = X.lance(m, 10, 21, 2.0 * s, 2, r=0.5, collar=1)
        m.anchor("muzzle", t, 2.0 * s)
    # engines
    blk(m, -19, -15, -6, 6, 1, 8, "gunmetal2")
    X.thruster(m, -22, 3.2, 4, 2.9, length=4)
    X.thruster(m, -22, -3.2, 4, 2.9, length=4)
    X.slits(m, -16, 14, [3, 5], seed=2)
    for s in (1, -1):
        X.lamp(m, -20, 13 * s, 10)
        X.lamp(m, 20.5, 7.5 * s, 3)
    return m


# ---------------------------------------------------------------- frigate


def frigate():
    m = V.Model(72, 40, 28)
    x, y = m.xy()
    # long layered hull: charcoal keel and deck, overlapping red scales
    X.slab(m, [(-31, -9), (14, -9), (26, -5), (30, -2), (30, 2), (26, 5), (14, 9), (-31, 9)], 1, 9,
           "gunmetal2", top="gunmetal", rim="dark")
    X.slab(m, [(-28, -5), (12, -5), (22, -2), (22, 2), (12, 5), (-28, 5)], 9, 13,
           "gunmetal2", top="gunmetal", rim="dark")
    for s in (1, -1):
        for x0 in (-29, -18, -7, 4):
            X.plate(m, mir([(x0, 5.5), (x0 + 9, 5.5), (x0 + 11, 8.5), (x0 + 1, 9)], s), "red",
                    seams=[x0 + 5.5], n=2)
        for x0 in (-26, -15, -4, 7):
            X.plate(m, mir([(x0, 1.5), (x0 + 9, 1.5), (x0 + 10, 4.5), (x0 + 1, 5)], s),
                    "red2" if (x0 // 11) % 2 else "red", rim="red_dark")
        X.grill(m, 17, 6.5 * s, nx=2, ny=1)
    m.paint_top((m.heights() == 13) & (np.abs(y) < 0.6), "dark")
    # bridge hump with glowing visor
    X.slab(m, [(13, -2.5), (22, -1), (22, 1), (13, 2.5)], 13, 15, "dark", top="red2")
    m.paint_top(rect(m, 19, 22, -1, 1), "red_glow_dim")
    K.paint(m, 21.5, 0, "red_glow")
    # dorsal spine row: tall, near-triangular blades
    for (sx, hh, rk, base) in ((9, 10, 4, 4.0), (-2, 15, 6, 5.0), (-13, 13, 5, 4.5), (-23, 9, 4, 3.5)):
        X.spine(m, sx, 0, 13, hh, rk, base=base, thick=1.0, curl=0.2, glow="red_glow_dim")
    # swept-back lateral claws, dipping toward the tips
    for s in (1, -1):
        X.claw(m, (8, 8 * s, 7), (5, 18 * s, 6), (-7, 19.5 * s, 2), w=(3.2, 0.6), h=(1.5, 0.6),
               seg=5, glow="red_glow_dim", glow_every=5)
        X.claw(m, (-13, 8 * s, 7), (-15, 17.5 * s, 6), (-28, 19 * s, 2), w=(3.2, 0.6), h=(1.5, 0.6),
               seg=5, glow="red_glow_dim", glow_every=5)
        # forward spurs
        X.claw(m, (19, 6.5 * s, 5), (25, 10 * s, 5), (31, 9 * s, 3), w=(1.6, 0.5), h=(0.8, 0.5), seg=4)
    # prow: three beam lances
    t = X.lance(m, 28, 36, 0, 6, r=1.0, collar=2)
    m.anchor("muzzle", t, 0)
    for s in (1, -1):
        t = X.lance(m, 24, 34, 4.5 * s, 3, r=0.5, collar=1.5)
        m.anchor("muzzle", t, 4.5 * s)
    # engines
    X.slab(m, [(-33, -9), (-27, -9), (-25, -6), (-25, 6), (-27, 9), (-33, 9)], 1, 12, "gunmetal2",
           top="gunmetal", rim="dark")
    for s in (1, -1):
        X.plate(m, mir([(-32, 2), (-26, 2), (-26, 7), (-32, 8)], s), "red")
    X.thruster(m, -36, 0, 7, 3.6, length=4)
    X.thruster(m, -36, 6, 4, 3.0, length=4)
    X.thruster(m, -36, -6, 4, 3.0, length=4)
    X.slits(m, -30, 28, [3, 6], seed=3)
    X.slits(m, -27, 20, [11], seed=13)
    for s in (1, -1):
        X.lamp(m, -28, 19 * s, 2)
        X.lamp(m, -7, 19.5 * s, 2)
    return m


# ---------------------------------------------------------------- capital


def capital():
    m = V.Model(150, 70, 40)
    x, y = m.xy()
    # --- keel and armoured body ---------------------------------------------
    X.slab(m, [(-62, -15), (24, -15), (40, -10), (50, -6), (50, 6), (40, 10), (24, 15), (-62, 15)], 1, 11,
           "gunmetal2", top="gunmetal", rim="dark")
    X.slab(m, [(-58, -10), (22, -10), (38, -5), (44, -3), (44, 3), (38, 5), (22, 10), (-58, 10)], 11, 17,
           "gunmetal2", top="gunmetal", rim="dark")
    deck = m.heights() == 17
    # overlapping red armour scales: dorsal pair rows and the lower flanks
    for s in (1, -1):
        for x0 in range(-56, 30, 11):
            X.plate(m, mir([(x0, 3), (x0 + 9, 3), (x0 + 10.5, 9), (x0 + 1, 9.5)], s),
                    "red2" if (x0 // 11) % 2 else "red", rim="red_dark", seams=[x0 + 5.5])
        for x0 in range(-60, 26, 11):
            X.plate(m, mir([(x0, 11), (x0 + 9, 11), (x0 + 10.5, 14.5), (x0 + 1, 15)], s), "red",
                    rim="red2", n=2)
        for gx in (-41, -8, 14):
            X.grill(m, gx, 10.5 * s, nx=3, ny=1)
    m.paint_top(deck & (np.abs(y) < 0.6), "dark")
    for gx in (-14, 8, 30):
        X.grill(m, gx, 0, nx=2, ny=1)
    # --- reactor eye (aft dorsal), raised in an armoured collar ----------
    X.slab(m, [(-46, -12), (-30, -12), (-24, -7), (-24, 7), (-30, 12), (-46, 12)], 11, 19,
           "dark", top="red2", rim="red")
    X.eye(m, -36, 0, 19, 8.5, rings=4)
    # --- dorsal spine-blade row (tall, raked back) ----------------------
    for (sx, hgt, rake, base) in ((36, 10, 7, 3.0), (25, 15, 10, 4.0), (13, 19, 13, 4.5), (0, 21, 14, 5.0),
                                  (-13, 20, 13, 4.5), (-52, 13, 9, 3.5)):
        X.spine(m, sx, 0, 17, hgt, rake, base=base, thick=1.0, glow="red_glow_dim")
    # --- lateral crescent claws (sweeping aft, dipping at the tips) -------
    for s in (1, -1):
        X.claw(m, (14, 13 * s, 10), (8, 31 * s, 9), (-12, 34 * s, 2), w=(4.0, 0.7), h=(2.0, 0.6),
               seg=6, glow="red_glow_dim", glow_every=4)
        X.claw(m, (-16, 14 * s, 10), (-22, 31 * s, 9), (-42, 34 * s, 2), w=(4.0, 0.7), h=(2.0, 0.6),
               seg=6, glow="red_glow_dim", glow_every=4)
        X.claw(m, (-48, 15 * s, 11), (-54, 31 * s, 10), (-73, 32 * s, 3), w=(4.5, 0.7), h=(2.2, 0.6),
               seg=6, glow="red_glow_dim", glow_every=4)
    # --- triple prow: centre lance on the dorsal deck, two lower prongs
    # with hooked mandible claws ------------------------------------------
    t = X.lance(m, 42, 75, 0, 14, r=1.5, collar=2.5, band_every=4)
    m.anchor("muzzle", t, 0)
    for s in (1, -1):
        prong = mir([(30, 6), (56, 7), (60, 9), (60, 12), (30, 15)], s)
        X.slab(m, prong, 1, 9, "gunmetal2", top="gunmetal", rim="dark")
        X.plate(m, mir([(32, 8), (54, 8.5), (56, 11), (32, 13)], s), "red", seams=[39.5, 47.5])
        t = X.lance(m, 58, 72, 9.5 * s, 5, r=1.0, collar=2.0)
        m.anchor("muzzle", t, 9.5 * s)
        X.claw(m, (34, 14 * s, 5), (54, 25 * s, 4), (68, 15 * s, 2), w=(3.0, 0.6), h=(1.6, 0.5),
               seg=5, glow="red_glow_dim", glow_every=5)
    # --- dorsal beam turrets ------------------------------------------------
    for (tx, ty) in ((30, 5.5), (30, -5.5), (-20, 9.0), (-20, -9.0)):
        X.turret(m, tx, ty, int(m.heights()[K.ij(m, tx, ty)]), r=2.4, barrel=5)
        m.anchor("muzzle", tx + 2.4 + 5, ty)
    # --- engine block --------------------------------------------------------
    X.slab(m, [(-72, -15), (-67, -20), (-58, -20), (-54, -15), (-54, 15), (-58, 20), (-67, 20), (-72, 15)],
           1, 20, "gunmetal2", top="gunmetal", rim="dark")
    for s in (1, -1):
        X.plate(m, mir([(-70, 4), (-57, 4), (-56, 14), (-66, 18), (-70, 15)], s), "red", seams=[-63.5], n=2)
        X.grill(m, -63, 10 * s, nx=2, ny=2)
        X.spine(m, -62, 12 * s, 22, 8, 6, base=3.0, thick=1.0)
    m.paint_top(rect(m, -70, -55, -2, 2), "dark")
    X.thruster(m, -75, 0, 13, 4.6, length=4)
    X.thruster(m, -75, 0, 4, 3.4, length=4)
    for s in (1, -1):
        X.thruster(m, -75, 9.5 * s, 9, 4.2, length=4)
        X.thruster(m, -75, 16 * s, 4, 3.2, length=4)
    X.slits(m, -66, 50, [4, 7], seed=4, every=4)
    X.slits(m, -58, 40, [14], seed=5, every=3)
    for s in (1, -1):
        X.lamp(m, -73, 32 * s, 3)
        X.lamp(m, -12, 34 * s, 2)
    return m


# ----------------------------------------------------------------- hauler


def pod(m, xc, yc, s, seed=0):
    """Armoured cargo pod (10 x 7): charcoal box with fore / aft red armour
    straps, a dark hatch seam, glowing slit band on the walls and a raked
    claw spike curving out and aft from its outer edge."""
    X.slab(m, [(xc - 5, yc - 3.5), (xc + 5, yc - 3.5), (xc + 5, yc + 3.5), (xc - 5, yc + 3.5)], 1, 8,
           "gunmetal2", top="gunmetal", rim="dark")
    for x0 in (xc - 4.5, xc + 1):
        X.plate(m, [(x0, yc - 3), (x0 + 3.5, yc - 3), (x0 + 3.5, yc + 3), (x0, yc + 3)],
                "red" if x0 < xc else "red2", rim="red_dark")
    m.paint_top(rect(m, xc - 1, xc + 1, yc - 2, yc + 2), "dark")
    K.paint(m, xc - 0.5, yc + 0.5 * s, "red_glow_dim")
    X.claw(m, (xc + 3, yc + 3 * s, 6), (xc - 1, yc + 6.5 * s, 7), (xc - 6, yc + 7 * s, 8),
           w=(1.5, 0.5), h=(0.8, 0.5), seg=0)


def hauler():
    m = V.Model(60, 32, 22)
    # keel spine
    X.slab(m, [(-25, -4.5), (20, -4.5), (24, -3), (24, 3), (20, 4.5), (-25, 4.5)], 1, 10, "gunmetal2",
           top="gunmetal", rim="dark")
    for x0 in (-23, -11, 1, 13):
        X.plate(m, [(x0, -3), (x0 + 8, -3), (x0 + 8, 3), (x0, 3)], "red2" if x0 % 2 else "red", rim="red_dark")
    X.top_seams(m, [-17.5, -5.5, 6.5], (m.heights() == 10))
    x, y = m.xy()
    m.paint_top((m.heights() == 10) & (np.abs(y) < 0.6), "red_dark")
    # cargo pods, three per side
    for s in (1, -1):
        for i, xc in enumerate((-15, -3, 9)):
            pod(m, xc, 9.0 * s, s, seed=i)
    # armoured prow with mandibles
    X.slab(m, [(16, -6), (25, -5), (30, -1.5), (30, 1.5), (25, 5), (16, 6)], 1, 8, "gunmetal2", top="red",
           rim="red2")
    m.paint_top(rect(m, 23, 27, -1, 1), "red_glow")
    for s in (1, -1):
        X.claw(m, (16, 6 * s, 4), (26, 15 * s, 4), (30, 8 * s, 2), w=(2.0, 0.5), h=(1.0, 0.5), seg=4)
        X.claw(m, (-22, 5 * s, 4), (-25, 12 * s, 4), (-30, 15 * s, 2), w=(1.8, 0.5), h=(0.9, 0.5), seg=4)
    # dorsal spines along the keel
    for (sx, hh) in ((14, 7), (2, 9), (-10, 9), (-21, 6)):
        X.spine(m, sx, 0, 10, hh, hh * 0.6, base=2.5, glow="red_glow_dim")
    # lance pair at the prow
    for s in (1, -1):
        t = X.lance(m, 25, 30, 3.0 * s, 2, r=0.5, collar=1)
        m.anchor("muzzle", t, 3.0 * s)
    # engines
    X.slab(m, [(-28, -6), (-24, -6), (-24, 6), (-28, 6)], 1, 11, "gunmetal2", top="red", rim="red2")
    X.thruster(m, -30, 3.0, 5, 2.8, length=3)
    X.thruster(m, -30, -3.0, 5, 2.8, length=3)
    X.thruster(m, -30, 0, 9, 2.0, length=3)
    X.slits(m, -24, 24, [3, 5], seed=6)
    X.slits(m, -21, 15, [3, 5], seed=7, only=("gunmetal2",))
    for s in (1, -1):
        X.lamp(m, -30, 15 * s, 2)
        X.lamp(m, 30, 8 * s, 2)
    return m


# ---------------------------------------------------------------- outpost


def outpost():
    m = V.Model(70, 70, 36)
    x, y = m.xy()
    rr = np.hypot(x, y)
    a = np.arctan2(y, x)
    # octagonal base platform
    oct_ = [(24 * np.cos(k * np.pi / 4 + np.pi / 8), 24 * np.sin(k * np.pi / 4 + np.pi / 8)) for k in range(8)]
    X.slab(m, oct_, 0, 6, "gunmetal2", rim="dark")
    sect = np.mod(np.floor((a + np.pi) / (np.pi / 4)), 2) == 0
    m.paint_top((rr > 15) & (rr < 22) & sect, "red")
    m.paint_top((rr > 15) & (rr < 22) & ~sect, "gunmetal")
    m.paint_top((np.abs(rr - 15.5) < 0.6) | (np.abs(rr - 22.2) < 0.5), "red_dark")
    # radial seams
    m.paint_top((rr > 15) & (rr < 23) & (np.mod(a + np.pi, np.pi / 4) < 0.05), "dark")
    # stepped hive tiers
    for (r, z0, z1, top) in ((15, 6, 11, "gunmetal"), (10.5, 11, 16, "red"), (6.5, 16, 21, "gunmetal")):
        poly = [(r * np.cos(k * np.pi / 4 + np.pi / 8), r * np.sin(k * np.pi / 4 + np.pi / 8)) for k in range(8)]
        X.slab(m, poly, z0, z1, "gunmetal2", top=top, rim="red_dark")
    m.paint_top((rr > 11) & (rr < 14) & (np.mod(np.floor((a + np.pi) / (np.pi / 12)), 3) == 0), "red_glow_dim")
    # glowing core eye on the summit
    X.eye(m, 0, 0, 21, 6.5, rings=3)
    m.anchor("core", 0, 0)
    # ring of inward-curving blades (rise from the rim, hook over the core)
    nb = 6
    for k in range(nb):
        a0 = k * 2 * np.pi / nb + np.pi / 6
        pts = []
        for (r, da, z) in ((22, 0.0, 4), (34, 0.18, 15), (24, 0.36, 28), (11, 0.42, 31)):
            pts.append((r * np.cos(a0 + da), r * np.sin(a0 + da), z))
        X.sweep(m, pts, (3.4, 3.4, 2.0), (0.6, 0.6, 0.6), mode="flat", seg=6, glow="red_glow_dim",
                glow_every=4, power=0.9)
    # short outward spikes along the rim between the blades
    for k in range(12):
        aa = k * 2 * np.pi / 12
        c, s_ = np.cos(aa), np.sin(aa)
        X.claw(m, (21 * c, 21 * s_, 3), (26 * c, 26 * s_, 3), (31 * c - 2 * s_, 31 * s_ + 2 * c, 2),
               w=(1.6, 0.5), h=(1.0, 0.5), seg=0)
    # glowing slits on tier walls (all around)
    xg, yg, zg = m._grid()
    rg = np.hypot(xg, yg)
    ag = np.arctan2(yg, xg)
    shell = (m.g == V.M["gunmetal2"]) & (np.mod(np.floor((ag + np.pi) / (np.pi / 16)), 2) == 0)
    edge = np.zeros_like(shell)
    occ = m.g != 0
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nb_ = np.roll(occ, d, (0, 1))
        edge |= ~nb_
    m.fill(shell & edge & ((np.floor(zg) == 3) | (np.floor(zg) == 8) | (np.floor(zg) == 13) | (np.floor(zg) == 18)),
           "red_glow_dim")
    # docking arm on +x
    X.slab(m, [(20, -3.5), (34, -3), (34, 3), (20, 3.5)], 1, 5, "gunmetal2", top="red", rim="red2")
    for s in (1, -1):
        X.claw(m, (30, 3 * s, 3), (35, 7 * s, 3), (34.5, 3.5 * s, 4), w=(1.0, 0.5), h=(0.8, 0.5), seg=0)
        K.stack(m, 33.5, 2.5 * s, "red_glow")
    m.paint_top(rect(m, 22, 33, -1, 1) & H.grid_mod(m, "x", 3), "red_glow_dim")
    m.anchor("dock", 34, 0)
    # beacon lamps
    for k in range(4):
        aa = k * np.pi / 2 + np.pi / 4
        X.lamp(m, 19 * np.cos(aa), 19 * np.sin(aa))
    X.lamp(m, 0, 0, None, anchor=True)
    return m


MODELS = {
    "vx_vharr_fighter": fighter,
    "vx_vharr_raider": raider,
    "vx_vharr_frigate": frigate,
    "vx_vharr_capital": capital,
    "vx_vharr_hauler": hauler,
    "vx_vharr_outpost": outpost,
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
