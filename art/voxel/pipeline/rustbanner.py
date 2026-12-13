"""Rustbanner faction ships (scavenger clans, concept sheet factions_d.png).
Run from the repo root:

    python3 art/voxel/pipeline/rustbanner.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Colour language: patched dark gunmetal / rust hulls with olive, ochre and
rust plates, hazard stripes, hanging green cloth banners with ochre chevron
emblems, ochre lattice cranes with hanging crates, mismatched red / blue /
green containers, green emissive thrusters and lit ports.

  vx_rust_fighter   delta fighter, tall canted ochre fin, twin green engines
  vx_rust_raider    gunship: twin nose cannon, side engine pods, banners
  vx_rust_frigate   twin long cannons, bridge tower, draped banners
  vx_rust_capital   capital: four great guns, crane, banners, big salvage ring
  vx_rust_hauler    container hauler: truss spine, crane, barrel thrusters
  vx_rust_outpost   junk-built scavenger station: pad, cranes, crates, banners

Anchors: engine (one per bell, rear face), muzzle (weapon tips), lights
(red port, green starboard, white tail); outpost: lights, dock.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_fleet as F  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
import kit_rust as R  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_fleet import sym  # noqa: E402


def wedge(m, pts, z0, z1, mat, **kw):
    m.polygon(pts, z0, z1 - 0.01, mat, **kw)
    return C.poly2d(m, pts)


# ------------------------------------------------------------------ fighter


def fighter():
    m = V.Model(26, 20, 12)
    # swept main wings (low), ochre / olive plates with rust leading edges
    for s in (1, -1):
        w = wedge(m, C.mir([(4, 2), (-4, 9.6), (-8, 9.6), (-7, 2)], s), 2, 4, "ochre2")
        m.paint_top(w & (np.abs(m.xy()[1]) > 5.5), "ochre")
        m.paint_top(w & (np.abs(m.xy()[1]) <= 5.5) & (m.xy()[0] < -3), "olive")
        m.paint_top(H.ring(w), "rusty")
        K.paint(m, -6.5, 8.5 * s, "hazard_k")
        K.paint(m, -5.5, 7.5 * s, "ochre2")
    # fuselage: long pointed nose, raised spine
    f = wedge(m, [(12.9, 0.5), (12.9, -0.5), (5, -3.4), (-10, -3.8), (-10, 3.8), (5, 3.4)], 0, 5, "rusty")
    m.paint_top(H.ring(f), "rust2")
    sp = wedge(m, [(10, 0.5), (10, -0.5), (4, -2.4), (-8, -2.6), (-8, 2.6), (4, 2.4)], 5, 6, "hazard_k")
    m.paint_top(sp & (m.xy()[0] < -1), "olive2")
    m.paint_top(sp & (np.abs(m.xy()[1]) < 0.6) & (m.xy()[0] < -1), "ochre")
    # canopy: green-lit glass
    cp = wedge(m, [(8, 0), (5, -1.6), (1, -1.6), (1, 1.6), (5, 1.6)], 6, 7, "glass")
    m.paint_top(cp & (m.xy()[0] > 3), "green_glow_dim")
    K.paint(m, 6.5, 0.5, "green_glow")
    # ochre nose plates and a dark nose stripe
    m.paint_top(rect(m, 8, 12, -2, 2) & f, "ochre")
    m.paint_top(rect(m, 10, 11, -2, 2) & f, "hazard_k")
    # wing-root guns
    for s in (1, -1):
        K.line(m, [(0, 4.5 * s), (10.5, 4.5 * s)], 3, "hazard_k")
        K.v(m, 2, 4.5 * s, 4, "ochre")
        K.v(m, 10.5, 4.5 * s, 3, "steel2")
        m.anchor("muzzle", 11, 4.5 * s)
    # engine nacelles + green bells
    for s in (1, -1):
        m.cylinder((-9, 3.2 * s, 3.5), 2.4, 9.0, "x", "hazard_k")
        m.cylinder((-4, 3.2 * s, 3.5), 2.7, 1.0, "x", "ochre")
        R.gbell(m, -12.5, 3.2 * s, 3.5, 2.4, length=4)
    # tall canted tail fin (ochre with olive panel)
    for k in range(5, 12):
        dx = (k - 5) * 0.7
        K.line(m, [(-9 - dx, 0), (-4 - dx, 0)], k, "ochre" if k % 4 else "olive")
    K.v(m, -12.5, 0, 11, "rusty")
    K.v(m, -8.5, 0, 9, "green_glow")
    F.nav(m, -6.5, 9.0, -10.5, 0)
    return m


# ------------------------------------------------------------------- raider


def raider():
    m = V.Model(46, 30, 20)
    # main hull
    R.plate(m, -16, 14, -7, 7, 0, 9, base="hazard_k", seed=1)
    wedge(m, [(22, -2), (22, 2), (18, 5), (13, 6), (13, -6), (18, -5)], 1, 7, "rusty")
    nose = rect(m, 13, 23, -6, 6) & (m.heights() == 7)
    R.patchwork(m, nose, seed=2, density=1.5, raise_frac=0.0)
    m.paint_top(rect(m, 19, 21, -4, 4) & nose, "hazard_k")
    # cabin with green windscreen
    R.plate(m, 5, 16, -5, 5, 8, 13, base="olive2", seed=3, patch=0.6, under=None)
    cut = rect(m, 13, 16, -4, 4)
    K.cut_above(m, cut, 12)
    R.windscreen(m, cut)
    R.front_skin(m, -4, 4, rows=(10, 11), only=("olive2", "dark", "glass"))
    # twin nose cannons
    for s in (1, -1):
        R.cannon(m, 13, 23, 3.0 * s, 3.5, r=1.2)
    # mid superstructure
    R.plate(m, -7, 3, -4, 4, 8, 15, base="rusty", seed=4, patch=0.8, under=None)
    H.mast(m, -5.5, 1.5, 15, 4, lamp="green_glow", bars=((2, 1),), mat="steel2")
    K.glow(m, 0.5, -1.5, "green_glow", "green_glow_dim")
    # side engine pods
    for s in (1, -1):
        m.cylinder((-19, 10.5 * s, 5.5), 4.2, 15.0, "x", "hazard_k")
        for xb, mat in ((-16, "ochre"), (-11, "rusty"), (-6, "ochre2")):
            m.cylinder((xb, 10.5 * s, 5.5), 4.6, 1.0, "x", mat)
        m.cylinder((-5, 10.5 * s, 5.5), 3.0, 1.1, "x", "dark")
        m.cylinder((-4.5, 10.5 * s, 5.5), 1.4, 1.0, "x", "green_glow_dim")
        R.gbell(m, -22, 10.5 * s, 5.5, 3.8, length=4)
        blk(m, -14, -8, *sym(s, 6, 8), 3, 8, "rusty")           # pylon
    # centre engine
    R.gbell(m, -20, 0, 5, 3.4, length=5)
    R.skin(m, -16, 14, seed=5, ports=(5,))
    # banners: green on starboard over the pod, ochre cloth on port
    R.banner(m, -13, -6, -1, -2, -14.6, drop=6, seed=6)
    R.banner(m, -13, -7, 1, 2, 14.6, drop=5, cloth="ochre", trim="ochre2", emblem="rusty", seed=7)
    # hull top lamps
    for (lx, ly) in ((10, 5.5), (-12, 0), (6, -6)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, -9, 14.0, -15.5, 0)
    return m


# ------------------------------------------------------------------ frigate


def frigate():
    m = V.Model(76, 38, 28)
    hull = [(-34, -11), (18, -11), (28, -7), (28, 7), (18, 11), (-34, 11)]
    wedge(m, [(-35, -11.5), (19, -11.5), (29, -7.5), (29, 7.5), (19, 11.5), (-35, 11.5)], 0, 2, "gunmetal")
    hm = wedge(m, hull, 2, 10, "olive2")
    R.patchwork(m, hm, seed=11, density=1.0)
    # lower forward gun deck + twin long cannons
    R.plate(m, 20, 31, -8, 8, 0, 6, base="rusty", seed=12)
    K.hazard(m, 28.5, -7.5, 30.5, 7.5, period=1)
    for s in (1, -1):
        R.cannon(m, 26, 38, 4.5 * s, 3.5, r=1.4)
    # forward cabin with green windscreen
    R.plate(m, 10, 24, -7, 7, 9, 14, base="olive2", seed=13, patch=0.6, under=None)
    cut = rect(m, 20, 24, -6, 6)
    K.cut_above(m, cut, 13)
    R.windscreen(m, cut)
    R.front_skin(m, -6, 6, rows=(11, 12), only=("olive2", "dark", "glass", "gunmetal2"))
    # bridge tower with antennae
    R.plate(m, -6, 6, -5, 5, 9, 20, base="olive2", seed=14, patch=0.7, under=None)
    R.skin(m, -6, 6, seed=15, ports=(17,), port_step=2, only=("olive2", "dark"))
    R.front_skin(m, -4, 4, rows=(17,), only=("olive2", "dark"))
    H.mast(m, -3.5, 2.5, 20, 7, lamp="green_glow", bars=((3, 1),), mat="steel2")
    H.mast(m, -1.5, -2.5, 20, 5, lamp="lamp_red", bars=(), mat="steel2")
    K.dish(m, 2.5, 0, 20, r=1.6, mat="ochre")
    # rear sponsons
    for s in (1, -1):
        R.plate(m, -32, -12, *sym(s, 8, 18), 0, 12, base="hazard_k", seed=16 + s)
        R.gun_turret(m, -15, 13 * s, 12, r=2.6, barrel=6)
    R.plate(m, -34, -12, -8, 8, 9, 14, base="olive2", seed=19)
    R.junk(m, rect(m, -12, 10, -10, 10) & ~rect(m, -7, 7, -6, 6), 5, seed=125, hgt=(1, 3))
    # banners: green over the starboard sponson, ochre drape on the aft deck
    R.banner(m, -31, -21, -1, -9, -18.6, drop=8, seed=20)
    R.banner(m, -30, -22, 1, 9, 18.6, drop=7, seed=21)
    R.banner(m, -10, -3, 1, -4, 11.6, drop=6, cloth="ochre", trim="ochre2", emblem="rusty", seed=22)
    R.banner(m, 5, 10, -1, 2, -11.6, drop=5, seed=23, top_emblem=False)
    # engines
    R.gbell(m, -38, 0, 7, 4.6, length=5)
    for s in (1, -1):
        R.gbell(m, -36, 13 * s, 6, 3.6, length=4)
    R.skin(m, -34, 28, seed=24, ports=(7,), hazard_rows=(3,), hazard_x=(4, 16))
    for (lx, ly) in ((14, 9), (-8, -9.5), (-30, 3), (16, -9)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, -22, 18.0, -34.5, 0)
    return m


# ------------------------------------------------------------------ capital


def capital():
    m = V.Model(150, 64, 40)
    # keel and main hull
    wedge(m, [(-56, -15), (50, -15), (60, -10), (60, 10), (50, 15), (-56, 15)], 0, 3, "gunmetal")
    hm = wedge(m, [(-54, -14), (48, -14), (58, -9), (58, 9), (48, 14), (-54, 14)], 3, 13, "olive2")
    R.patchwork(m, hm, seed=31, density=1.0)
    # forward gun block, stepped
    R.plate(m, 34, 56, -12, 12, 10, 16, base="rusty", seed=32)
    m.paint_top(rect(m, 52, 56, -12, 12), "ochre")
    K.hazard(m, 52.5, -11.5, 55.5, 11.5, period=1)
    # four great guns: upper pair, lower pair
    for s in (1, -1):
        R.cannon(m, 48, 74, 5.0 * s, 17.5, r=1.8)
        R.cannon(m, 54, 70, 11.0 * s, 7.0, r=1.6)
        R.plate(m, 44, 52, *sym(s, 2, 8), 15, 20, base="rusty", seed=60 + s, under=None)
    # mid deck sponsons
    for s in (1, -1):
        R.plate(m, -22, 34, *sym(s, 13, 22), 0, 14, base="hazard_k", seed=33 + s)
        R.plate(m, 16, 30, *sym(s, 14, 21), 13, 17, base="olive2", seed=35 + s)
    # bridge tower with green windows and a salvage dish
    R.plate(m, 22, 40, -8, 8, 13, 25, base="olive2", seed=37, patch=0.7, under=None)
    R.plate(m, 26, 36, -6, 6, 24, 28, base="rusty", seed=38, patch=0.6, under=None)
    R.skin(m, 22, 40, seed=39, ports=(21, 22), port_step=2, only=("olive2", "dark", "rusty"))
    R.front_skin(m, -7, 7, rows=(21, 22), only=("olive2", "dark"))
    R.dish(m, 30, 0, 28, r=3.5)
    H.mast(m, 34.5, 4.5, 28, 6, lamp="green_glow", bars=((3, 1),), mat="steel2")
    R.junk(m, rect(m, -52, -24, -13, 13), 10, seed=146)
    R.junk(m, rect(m, -22, 34, 12, 21) | rect(m, -22, 34, -21, -12), 8, seed=147)
    # big draped banners across the mid deck (both sides hang)
    R.banner(m, -4, 10, -1, 4, -22.6, drop=10, seed=40)
    R.banner(m, -4, 10, 1, 4, 22.6, drop=9, seed=41)
    R.banner(m, 14, 19, -1, -15, -22.6, drop=12, seed=42, top_emblem=False)
    R.banner(m, -18, -12, 1, 14, 22.6, drop=7, cloth="ochre", trim="ochre2", emblem="rusty", seed=43)
    # hazard band on the starboard sponson wall below the banners
    R.skin(m, -22, 34, seed=44, ports=(10,), hazard_rows=(3, 4, 5), hazard_x=(-20, 12))
    # crane amidships with a hanging crate
    R.crane(m, (-16, -6), (8, -6), 32, 20, cable=8, crate_size=6, crate_body="red2", seed=45)
    # junk greebles and bolt-on scrap boxes
    K.greebles(m, rect(m, -30, -20, -10, 10), ["rusty", "ochre2", "gunmetal", "olive"], 0.4, seed=46, maxh=2)
    K.greebles(m, rect(m, 10, 20, -10, 10), ["rusty", "ochre2", "gunmetal", "olive"], 0.3, seed=47, maxh=2)
    # great salvage ring around the aft hull
    R.tilted_ring(m, -40, 15.0, 27.5, 5.0, 4.0, -58, seg=16)
    # aft engine section
    R.plate(m, -70, -54, -18, 18, 0, 20, base="hazard_k", seed=48)
    R.skin(m, -70, -54, seed=49, ports=(15,))
    bells = [(6.5, 6, 4.2), (-6.5, 6, 4.2), (15, 6, 3.4), (-15, 6, 3.4), (0, 14.5, 3.8)]
    for (by, bz, br) in sorted(bells, key=lambda t: t[1]):
        R.gbell(m, -74, by, bz, br, length=5)
    R.skin(m, -54, 58, seed=50, ports=(8,), only=R.BASES)
    for (lx, ly) in ((44, 13), (-50, 12), (-50, -12), (0, 13.5), (24, -13.5), (-30, 21)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, -12, 21.5, -69.5, 0)
    return m


# ------------------------------------------------------------------- hauler


def hauler():
    m = V.Model(110, 44, 34)
    # nose block (blunt, with green windows) and ochre side plates
    wedge(m, [(54, -4), (54, 4), (50, 10), (34, 11), (34, -11), (50, -10)], 0, 10, "olive2")
    R.patchwork(m, rect(m, 34, 55, -11, 11) & (m.heights() == 10), seed=51)
    R.plate(m, 38, 50, -7, 7, 9, 14, base="olive2", seed=52, patch=0.5, under=None)
    cut = rect(m, 46, 50, -6, 6)
    K.cut_above(m, cut, 13)
    R.windscreen(m, cut)
    R.front_skin(m, -6, 6, rows=(5, 11, 12), only=("olive2", "gunmetal2", "dark", "glass"))
    for s in (1, -1):
        blk(m, 31, 35, *sym(s, 9, 12.5), 0, 14, "ochre")
        H.walls(m, 31, 35, lambda xx, z: "ochre2" if z % 3 == 0 else None, only=("ochre",), sides=(s,))
    # bridge tower with mast
    R.plate(m, 16, 32, -10, 10, 0, 18, base="hazard_k", seed=53)
    R.plate(m, 19, 29, -6, 6, 17, 21, base="ochre2", seed=54, patch=0.5, under=None)
    R.skin(m, 16, 32, seed=55, ports=(14, 15), port_step=2)
    R.front_skin(m, -9, 9, rows=(14, 15), only=R.BASES)
    H.mast(m, 23.5, 0.5, 21, 9, lamp="green_glow", bars=((3, 2), (6, 1)), mat="steel2")
    # truss spine with deck under the containers
    for y in (-11.5, -3.5, 3.5, 11.5):
        R.truss(m, -40, 16, y, 0, 7, step=4)
    blk(m, -40, 16, -12, 12, 7, 8, "gunmetal")
    # mismatched container stacks
    rng = np.random.default_rng(56)
    for ci, x0 in enumerate(range(-38, 14, 9)):
        for ri, (y0, y1) in enumerate(((-12, -4), (-4, 4), (4, 12))):
            n = 1 + int(rng.random() < 0.6)
            z = 8
            for k in range(n):
                body = R.CRATE_MATS[int(rng.integers(len(R.CRATE_MATS)))]
                R.crate(m, x0, x0 + 8.6, y0 + 0.2, y1 - 0.2, z, z + 6, body=body, seed=ci * 7 + ri * 3 + k)
                z += 6
    # crane over the cargo from the bridge
    R.crane(m, (12, 9), (-18, 9), 30, 22, cable=5, crate_size=6, crate_body="steel2", seed=57)
    # banners on the nose sides
    R.banner(m, 36, 45, -1, 7, -11.6, drop=8, seed=58)
    R.banner(m, 24, 29, 1, 5, 10.6, drop=10, seed=59, top_emblem=False)
    R.banner(m, -24, -19, -1, -6, -12.6, drop=6, seed=60, cloth="ochre", trim="ochre2", emblem="rusty")
    # engine frame and barrel thrusters
    R.plate(m, -42, -38, -17, 17, 0, 13, base="rusty", seed=61, under=None)
    for (y, zc, r) in sorted([(14.5, 6, 5.4), (-14.5, 6, 5.4), (5, 6, 4.8), (-5, 6, 4.8),
                              (9.5, 16, 5.0), (-9.5, 16, 5.0)], key=lambda t: t[1]):
        R.barrel_engine(m, -55, -34, y, zc, r)
    for s in (1, -1):
        blk(m, 6, 12, *sym(s, 12, 17), 0, 9, "rusty")
        R.gun_turret(m, 9, 14.5 * s, 9, r=2.6, barrel=6, angle=0.5 * s)
    R.skin(m, -44, 55, seed=62, ports=(4,), only=R.BASES)
    for (lx, ly) in ((52, 4), (40, -10), (20, 9.5), (-42, 0)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, 33, 12.0, -43.5, 0)
    return m


# ------------------------------------------------------------------ outpost


def outpost():
    m = V.Model(70, 64, 32)
    x, y = m.xy()
    # junk-built main platform: overlapping plates at different heights
    wedge(m, [(-24, -22), (14, -26), (26, -14), (26, 18), (8, 26), (-22, 24), (-28, 4)], 0, 4, "gunmetal")
    R.plate(m, -24, 4, -22, 24, 3, 7, base="hazard_k", seed=71)
    R.plate(m, 2, 26, -24, 2, 3, 6, base="olive2", seed=72)
    R.plate(m, 2, 24, 2, 24, 3, 8, base="rusty", seed=73)
    R.skin(m, -30, 30, seed=74, ports=(4,), hazard_rows=(2,), hazard_x=(-30, 0))
    # landing pad (starboard fore)
    px, py, pr = 14, -12, 10
    rr = np.hypot(x - px, y - py)
    m.cylinder((px, py, 6), pr, 2.0, "z", "gunmetal")
    m.paint_top(rr < pr - 0.5, "deck2")
    a = np.arctan2(y - py, x - px)
    hz = (rr < pr - 0.6) & (rr >= pr - 2.0)
    m.paint_top(hz & (np.mod(np.floor(a / 0.3), 2) == 0), "hazard")
    m.paint_top(hz & (np.mod(np.floor(a / 0.3), 2) == 1), "hazard_k")
    m.paint_top((rr < 4.5) & (rr >= 3.6), "ochre")
    m.paint_top((np.abs(x - px) < 0.6) & (rr < 3.6), "ochre")
    m.paint_top((np.abs(y - py) < 0.6) & (rr < 3.6), "ochre")
    for k in range(8):
        aa = k * np.pi / 4
        K.paint(m, px + (pr - 0.5) * np.cos(aa), py + (pr - 0.5) * np.sin(aa), "green_glow")
    m.anchor("dock", px, py)
    # hab block with green windows, draped banner and a salvage dish
    R.plate(m, -20, -2, 4, 20, 6, 17, base="olive2", seed=75, patch=0.7, under=None)
    R.plate(m, -16, -6, 7, 16, 16, 21, base="rusty", seed=76, patch=0.6, under=None)
    R.skin(m, -20, -2, seed=77, ports=(10, 13), port_step=2, only=("olive2", "dark", "rusty"))
    R.banner(m, -16, -8, -1, 14, 4.4, drop=7, seed=78)
    R.dish(m, -11, 11.5, 21, r=3.5)
    H.mast(m, -14.5, 14.5, 21, 6, lamp="green_glow", bars=((3, 1),), mat="steel2")
    # spherical olive tanks (port fore)
    for (tx, ty) in ((10, 14), (19, 9)):
        m.ellipsoid((tx, ty, 11), (5.0, 5.0, 4.5), "olive")
        m.ellipsoid((tx, ty, 11), (5.4, 5.4, 0.9), "ochre2")
        K.stack(m, tx, ty, "green_glow")
    # container yard (aft starboard)
    rng = np.random.default_rng(79)
    for ci, x0 in enumerate((-23, -15, -7)):
        for ri, (y0, y1) in enumerate(((-21, -14), (-13, -6))):
            z = 7
            for k in range(1 + int(rng.random() < 0.55)):
                body = R.CRATE_MATS[int(rng.integers(len(R.CRATE_MATS)))]
                R.crate(m, x0, x0 + 7.6, y0, y1, z, z + 5, body=body, seed=ci * 5 + ri + k * 11)
                z += 5
    # cranes: one over the yard, one over the pad
    R.crane(m, (-1, -2), (-17, -10), 26, 19, cable=7, crate_size=4, crate_body="red2", seed=80)
    R.crane(m, (24, 2), (22, -18), 24, 17, cable=10, claw=True, seed=81)
    # strut legs / docking arms out to the corners with green lamps
    for (x0, y0, x1, y1) in ((-24, -20, -32, -28), (-22, 22, -31, 29), (24, 16, 31, 27), (6, -24, 4, -31)):
        R.leg(m, x0, y0, x1, y1, 5, 0)
        m.anchor("lights", x1, y1)
    # docking arm (port aft)
    blk(m, -34, -24, 2, 6, 3, 6, "rusty")
    blk(m, -35, -33, 1, 7, 2, 7, "ochre")
    K.paint(m, -34, 4, "green_glow")
    m.anchor("dock", -34, 4)
    # banners on poles and draped over the fore deck edge
    R.banner(m, 6, 12, 1, 20, 25.6, drop=5, seed=82)
    R.banner(m, -4, 2, -1, -16, -23.2, drop=5, seed=83, cloth="ochre", trim="ochre2", emblem="rusty")
    R.flag_pole(m, 0, 8, 7, 9, length=5)
    R.flag_pole(m, -26, -2, 7, 7, length=4)
    K.greebles(m, rect(m, -1, 8, -6, 6), ["rusty", "ochre2", "gunmetal", "olive"], 0.4, seed=84, maxh=2)
    for (lx, ly) in ((25, -2), (-25, 10), (0, 22), (-10, -24)):
        K.stack(m, lx, ly, "steel2")
        K.paint(m, lx, ly, "green_glow")
        m.anchor("lights", lx, ly)
    return m


MODELS = {
    "vx_rust_fighter": fighter,
    "vx_rust_raider": raider,
    "vx_rust_frigate": frigate,
    "vx_rust_capital": capital,
    "vx_rust_hauler": hauler,
    "vx_rust_outpost": outpost,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-18s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
