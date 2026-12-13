"""Concord faction ships and station (concept sheet factions_c): elegant
ivory / cream armour with gold trim and ribs, teal emissive windows,
rings and engines, flat crescent blades, tilted halo rings, spires.

    python3 art/voxel/pipeline/concord.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Ships face +x; port
(+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_concord_fighter    24x20  swept gold-tipped wings, teal cockpit
  vx_concord_raider     48x28  gunship: twin nose cannons, two pairs of A-fins
  vx_concord_frigate    80x36  crescent blades, rear fins, turrets
  vx_concord_capital    150x64 spires, crescent blades, stern halo ring
  vx_concord_hauler     60x32  boxy ivory cargo cubes on a lit spine
  vx_concord_outpost    72x72  ring trade station with a central spire

Anchors: engine (one per bell, rear face), muzzle (weapon tips), lights;
the outpost has lights and dock.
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
import kit_concord as Q  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from hulls import sym  # noqa: E402


# ---------------------------------------------------------------- fighter


def fighter():
    m = V.Model(24, 20, 12)
    # swept wings (flat, gold leading edge, teal inner panel), gold tip bars
    for s in (1, -1):
        wing = [(3, 1.5), (-5, 1.5), (-11, 9.5), (-5.5, 9.5)]
        msk = C.poly2d(m, C.mir(wing, s))
        Q.slab(m, msk, 1, 4, "ivory", "ivory2", under="gunmetal2")
        lead = C.poly2d(m, C.mir([(3, 1.5), (-5.5, 9.5), (-7, 9.5), (1.2, 1.5)], s))
        m.paint_top(lead, "gold")
        inner = C.poly2d(m, C.mir([(-2.5, 3.5), (-5, 3.5), (-8.2, 7.6), (-6.4, 7.6)], s))
        K.cut_above(m, inner, 3)
        m.paint_top(inner, "teal_glow_dim")
        blk(m, -11, -4, *sym(s, 8.5, 10), 2, 5, "gold")              # tip bar
        K.v(m, -4.5, 9.2 * s, 5, "teal_glow")
        Q.cannon(m, -1, 9, 3.5 * s, 4, r=0.6, tip_len=1)
    # fuselage: gunmetal keel, ivory body stepping up to the canopy
    Q.pslab(m, [(11, 0.5), (7, 2.5), (-9, 2.5), (-9, 0)], 0, 6, "ivory", "gold", under="gunmetal2")
    x, y = m.xy()
    Q.slab(m, C.poly2d(m, [(7, 1.6), (1, 1.6), (1, -1.6), (7, -1.6), (9, 0)]), 6, 7, "glass", "gold", bevel=False)
    m.paint_top(rect(m, 3, 7, -0.6, 0.6), "teal_glow_dim")
    K.paint(m, 6.5, 0, "teal_glow")
    Q.slab(m, rect(m, -8, 0, -2, 2), 6, 8, "ivory", "gold")
    K.paint(m, -3.5, 0, "teal_glow")
    blk(m, 10, 12, -0.5, 0.5, 2, 4, "gold")                          # gold nose
    Q.lit_walls(m, -9, 10, rows=[3], step=3, seed=3, band=1)
    Q.tbell(m, -11, 0, 3, 2.2, length=3)
    Q.nav_lamps(m, -6.5, 8.5, -8.5, 0)
    return m


# ---------------------------------------------------------------- raider


def raider():
    m = V.Model(48, 28, 16)
    # two pairs of A-fins (gold frame, teal glass inside), aft
    for s in (1, -1):
        for x0, span in ((-6, 13.5), (-15, 12.5)):
            pts = [(x0, 4), (x0 - 6, 4), (x0 - 8, span), (x0 - 3, span)]
            msk = C.poly2d(m, C.mir(pts, s))
            Q.slab(m, msk, 2, 5, "ivory", "gold", under="gunmetal2")
            hole = C.poly2d(m, C.mir([(x0 - 1.5, 5.5), (x0 - 4.5, 5.5), (x0 - 5.8, span - 2), (x0 - 3.8, span - 2)], s))
            K.cut_above(m, hole, 3)
            m.paint_top(hole, "glass")
            m.paint_top(hole & (np.abs(m.xy()[1]) < 9), "teal_glow_dim")
            blk(m, x0 - 9, x0 - 2, *sym(s, span - 0.5, span + 0.5), 2, 6, "gold")
    # side gun pods
    for s in (1, -1):
        Q.plate(m, -6, 12, *sym(s, 5, 9), 1, 7)
        Q.lit_walls(m, -6, 12, rows=[4], step=3, seed=5 + s, sides=(s,), band=2)
        Q.cannon(m, 10, 19, 7 * s, 4, r=0.7)
    # main hull: tapered nose, stepped decks
    Q.pslab(m, [(16, 2), (12, 5.5), (-20, 5.5), (-22, 3), (-22, 0)], 0, 8, "ivory", "gold", under="gunmetal2")
    Q.pslab(m, [(12, 0), (10, 3.5), (-16, 3.5), (-16, 0)], 8, 10, "ivory", "gold")
    Q.channel(m, -12, 8, -1.5, 1.5, seed=7)
    x, y = m.xy()
    Q.seams(m, rect(m, -22, 16, -6, 6) & (m.heights() == 8), xs=[-8.5, 2.5])
    # twin nose cannons
    for s in (1, -1):
        Q.cannon(m, 12, 24, 2.5 * s, 3, r=0.8)
    # dorsal turret and sensor mast
    Q.turret(m, 3, 0, 10, r=2.3, barrel=5)
    blk(m, -14, -11, -1, 1, 10, 14, "ivory")
    blk(m, -14, -11, -1, 1, 13, 14, "gold")
    K.v(m, -12.5, 0.5, 14, "teal_glow")
    Q.lit_walls(m, -22, 16, rows=[5], step=4, seed=9, band=2)
    for yy in (3.0, -3.0):
        Q.tbell(m, -24, yy, 4, 2.4, length=3)
    Q.tbell(m, -24, 0, 7.5, 1.8, length=3)
    Q.nav_lamps(m, -20.5, 13.0, -18.5, 0)
    return m


# ---------------------------------------------------------------- frigate


def frigate():
    m = V.Model(80, 36, 22)
    # crescent blades, forward of midships, rising toward the tips
    for s in (1, -1):
        Q.blade(m, s, (8, 5), (17, 14), (-3, 17.5), 9.0, 3, thick=3, rise=4)
    # rear swept fins with gold tip bars
    for s in (1, -1):
        pts = [(-20, 6), (-28, 6), (-33, 16), (-27, 16)]
        msk = C.poly2d(m, C.mir(pts, s))
        Q.slab(m, msk, 2, 6, "ivory", "gold", under="gunmetal2")
        m.paint_top(C.poly2d(m, C.mir([(-23, 8), (-27, 8), (-29.5, 13), (-27, 13)], s)), "teal_glow_dim")
        blk(m, -35, -25, *sym(s, 15.5, 17), 2, 6, "gold")
    # side modules
    for s in (1, -1):
        Q.plate(m, -24, -6, *sym(s, 6, 10), 1, 9)
        Q.plate(m, 10, 26, *sym(s, 5, 9), 1, 8)
        Q.cannon(m, 22, 32, 7 * s, 4, r=0.7)
        Q.lit_walls(m, -24, -6, rows=[5], step=3, seed=11 + s, sides=(s,), band=3)
    # hull: gunmetal keel, ivory body, stepped dorsal decks
    Q.pslab(m, [(32, 2.5), (27, 6), (-34, 6), (-37, 3), (-37, 0)], 0, 10, "ivory", "gold", under="gunmetal2")
    Q.pslab(m, [(26, 0), (24, 4), (-8, 4), (-10, 3.5), (-10, 0)], 10, 13, "ivory", "gold")
    Q.pslab(m, [(-12, 0), (-12, 4.5), (-31, 4.5), (-31, 0)], 10, 14, "ivory", "gold")
    Q.channel(m, -6, 22, -1.5, 1.5, seed=13)
    Q.channel(m, -29, -14, -1.5, 1.5, seed=14)
    x, y = m.xy()
    hull = rect(m, -37, 32, -6, 6)
    Q.seams(m, hull & (m.heights() == 10), xs=[-15.5, 2.5, 16.5])
    # twin nose cannons, turrets, bridge
    for s in (1, -1):
        Q.cannon(m, 26, 40, 2.5 * s, 4, r=0.9)
    Q.turret(m, 17, 0, 13, r=2.5, barrel=6)
    Q.turret(m, 7, 0, 13, r=2.5, barrel=5)
    Q.plate(m, -26, -16, -3, 3, 14, 17, under=None)
    blk(m, -18, -16, -2, 2, 15, 17, "teal_glow_dim")
    Q.glyph(m, -22.5, 0)
    Q.spire(m, -12.5, 0, 13, 4, r=0.8)
    Q.lit_walls(m, -37, 32, rows=[6, 8], step=4, seed=15, band=3)
    Q.lit_walls(m, -31, 26, rows=[11], step=3, seed=16, band=None)
    # engines
    for yy, zc, r in ((3.5, 4.5, 2.8), (-3.5, 4.5, 2.8), (0, 9.5, 2.4)):
        Q.tbell(m, -40, yy, zc, r, length=4)
    Q.nav_lamps(m, -30.5, 15.0, -33.5, 0)
    return m


# ---------------------------------------------------------------- capital


def capital():
    m = V.Model(150, 64, 40)
    zc_ring = 19
    # --- crescent blades (big, flat, rising), midships
    for s in (1, -1):
        Q.blade(m, s, (8, 8), (16, 24), (-10, 30.5), 11.0, 4, thick=4, rise=6)
    # --- forward hull: long pointed prow
    Q.pslab(m, [(75, 0.5), (60, 5), (40, 10), (-30, 11), (-34, 8), (-34, 0)], 0, 12, "ivory", "gold", under="gunmetal2")
    # side sponsons with teal lit walls
    for s in (1, -1):
        Q.pslab(m, C.mir([(36, 10), (30, 13.5), (-4, 13.5), (-10, 11)], s), 1, 10, "ivory", "gold", sym=False, under="gunmetal2")
        Q.lit_walls(m, -10, 36, rows=[5, 7], step=3, seed=20 + s, sides=(s,), band=3)
    # dorsal decks stepping up
    Q.pslab(m, [(60, 0), (52, 4), (36, 7), (-24, 7), (-28, 5), (-28, 0)], 12, 15, "ivory", "gold")
    Q.pslab(m, [(40, 0), (34, 3.5), (-20, 3.5), (-22, 0)], 15, 18, "ivory", "gold")
    Q.channel(m, 46, 70, -1.5, 1.5, seed=21)
    Q.channel(m, -18, 30, -1.5, 1.5, seed=22)
    x, y = m.xy()
    hullm = rect(m, -34, 75, -14, 14)
    Q.seams(m, hullm & (m.heights() == 12), xs=[52.5, 38.5, 22.5, 6.5, -9.5, -21.5])
    Q.seams(m, hullm & (m.heights() == 15), xs=[44.5, 26.5, 8.5, -12.5])
    # gold side rails along the dorsal deck edges
    for s in (1, -1):
        m.paint_top(rect(m, -24, 36, *sym(s, 5, 6.2)) & (m.heights() == 15), "gold2")
    # --- temple: raised block with spires
    Q.plate(m, 14, 30, -5, 5, 18, 22, under=None)
    Q.channel(m, 16, 28, -1, 1, seed=23)
    Q.spire(m, 25.5, 0.5, 22, 10, r=1.2)
    Q.spire(m, 19.5, 0.5, 22, 12, r=1.2)
    for s in (1, -1):
        Q.spire(m, 22.5, 6.5 * s, 15, 8, r=0.9)
        Q.spire(m, 31.5, 4.5 * s, 15, 4, r=0.8)
    # --- turrets
    Q.turret(m, 48, 0, 15, r=3.0, barrel=7)
    Q.turret(m, 38, 0, 18, r=2.6, barrel=6)
    for s in (1, -1):
        Q.turret(m, 2, 9.5 * s, 12, r=2.4, barrel=5, angle=0.25 * s)
        Q.turret(m, -14, 9.5 * s, 12, r=2.4, barrel=5, angle=0.35 * s)
    # twin prow cannons low on the nose
    for s in (1, -1):
        Q.cannon(m, 50, 70, 4.5 * s, 4, r=1.0)
    # --- stern machinery through the ring: gunmetal core with teal rings
    zk = 11
    m.cylinder((-60, 0, zk), 7.5, 30.0, "x", "gunmetal")
    for xb in range(-58, -32, 6):
        m.cylinder((xb, 0, zk), 8.2, 1.0, "x", "gold2")
    m.cylinder((-48, 0, zk), 8.6, 4.0, "x", "gold")
    m.cylinder((-47, 0, zk), 9.0, 2.0, "x", "teal_glow_dim")
    m.cylinder((-46.5, 0, zk), 9.2, 1.0, "x", "teal_glow")
    for s in (1, -1):
        Q.lit_walls(m, -60, -30, rows=[11], step=4, seed=25, sides=(s,), only=("gunmetal",))
    # stern block behind the ring
    Q.pslab(m, [(-58, 9), (-72, 7), (-72, 0), (-58, 0)], 0, 14, "ivory", "gold", under="gunmetal2")
    Q.pslab(m, [(-60, 0), (-60, 4), (-70, 4), (-70, 0)], 14, 16, "ivory", "gold")
    Q.lit_walls(m, -72, -58, rows=[6, 9], step=3, seed=26, band=4)
    # --- the halo ring, leaning aft
    Q.halo(m, -46, zc_ring, 16.5, 22, 4, lean=0.6, seg=16, yscale=1.22)
    # ring pylons to the core
    for s in (1, -1):
        Q.plate(m, -49, -43, *sym(s, 7, 21), 13, 17, under="gunmetal2")
    Q.lit_walls(m, -34, 75, rows=[6, 9], step=4, seed=27, band=3, bands=(10,), sides=(1, -1))
    for gx, gy in ((24, 11.0), (10, 11.0), (-26, 9.0)):
        for s in (1, -1):
            Q.glyph(m, gx, gy * s)
    # --- engines
    for yy, zc, r in ((4, 4.5, 3.0), (-4, 4.5, 3.0), (4, 10.5, 2.8), (-4, 10.5, 2.8)):
        Q.tbell(m, -75, yy, zc, r, length=4)
    Q.nav_lamps(m, 0.5, 13.5, -70.5, 0)
    return m


# ---------------------------------------------------------------- hauler


def cube(m, x0, x1, y0, y1, z0, z1, seed=0):
    """Ivory cargo cube: gold-edged, quartered top, teal lit side panels."""
    Q.plate(m, x0, x1, y0, y1, z0, z1, trim="ivory2", under="gunmetal2")
    r = rect(m, x0, x1, y0, y1)
    xm, ym = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    Q.seams(m, r, xs=[xm - 0.5], ys=[ym - 0.5])
    rng = np.random.default_rng(seed)
    gx = xm + (rng.random() - 0.5) * 3
    gy = ym + (rng.random() - 0.5) * 3
    K.paint(m, gx, gy, "gold")
    K.paint(m, gx + 1, gy, "gold2")
    for cx in (x0 + 0.5, x1 - 0.5):
        for cy in (y0 + 0.5, y1 - 0.5):
            K.paint(m, cx, cy, "gold")

    def fn(x, z):
        c = int(np.floor(x - x0))
        if z in (z0 + 3, z0 + 4, z0 + 5) and c in (2, 3, x1 - x0 - 4, x1 - x0 - 3):
            return "teal_glow_dim" if z != z0 + 4 else "teal_glow"
        if c in (0, x1 - x0 - 1):
            return "gold"
        return None
    H.walls(m, x0, x1, fn, only=Q.IVORY)


def hauler():
    m = V.Model(60, 32, 18)
    # lit spine
    blk(m, -26, 22, -4, 4, 0, 7, "gunmetal")
    Q.lit_walls(m, -26, 22, rows=[3, 5], step=3, seed=31, only=("gunmetal",))
    blk(m, -26, 22, -2, 2, 7, 8, "gunmetal2")
    Q.channel(m, -24, 20, -1, 1, depth=0, step=2, seed=32, frame=None)
    # cargo cubes: two pairs each side, fore and aft
    for s in (1, -1):
        for k, (x0, x1) in enumerate(((5, 13), (13, 21), (-23, -15), (-15, -7))):
            cube(m, x0, x1, *sym(s, 4, 14), 1, 12, seed=k * 2 + (s > 0))
    # centre module and gold service boxes
    Q.plate(m, -7, 5, -4, 4, 1, 11)
    Q.channel(m, -5, 3, -1.5, 1.5, seed=33)
    for s in (1, -1):
        Q.plate(m, -5, 3, *sym(s, 4, 7), 1, 8, mat="gold", trim="gold2")
        K.paint(m, -1.5, 5.5 * s, "teal_glow")
    # cab
    Q.pslab(m, [(29, 1.5), (27, 4), (21, 5), (21, 0)], 0, 9, "ivory", "gold", under="gunmetal2")
    Q.slab(m, C.poly2d(m, [(27, 2), (24, 3), (24, -3), (27, -2)]), 9, 10, "teal_glow_dim", "gold", bevel=False)
    K.paint(m, 26.5, 0, "teal_glow")
    for s in (1, -1):
        blk(m, 24, 27, *sym(s, 4, 6), 1, 5, "gold")
    Q.turret(m, 23.5, 0, 9, r=1.8, barrel=3)
    # engine block
    Q.plate(m, -27, -23, -6, 6, 0, 9, under=None)
    for yy in (3.0, -3.0):
        Q.tbell(m, -30, yy, 4.0, 2.4, length=3)
    Q.nav_lamps(m, 17.5, 13.5, -24.5, 0)
    return m


# ---------------------------------------------------------------- outpost


def outpost():
    m = V.Model(72, 72, 40)
    x, y = m.xy()
    rr = np.hypot(x, y)
    ang = np.arctan2(y, x)
    # hub base and spokes
    hub = rr < 9
    Q.slab(m, hub, 4, 13, "ivory", "gold", under="gunmetal2")
    for k in range(4):
        a = k * np.pi / 2
        ca, sa = np.cos(a), np.sin(a)
        u = x * ca + y * sa
        v = -x * sa + y * ca
        spoke = (u > 6) & (u < 27) & (np.abs(v) < 2.6)
        Q.slab(m, spoke, 6, 11, "ivory", "gold", under="gunmetal2")
        m.paint_top(spoke & (np.abs(v) < 0.6) & (np.mod(np.floor(u), 4) == 0), "teal_glow_dim")
    # the ring
    ring = (rr > 25.5) & (rr < 32)
    Q.slab(m, ring, 5, 12, "ivory", "gold", under="gunmetal2")
    lane = (rr > 27.6) & (rr < 29.9)
    K.cut_above(m, lane, 11)
    seg = np.mod(np.floor((ang + np.pi) / (2 * np.pi / 48)), 4)
    m.paint_top(lane, "ivory2")
    m.paint_top(lane & (seg == 0), "gold2")
    m.paint_top(lane & (seg == 2) & (np.abs(rr - 28.75) < 0.7), "teal_glow_dim")
    m.paint_top(ring & ~lane & (np.mod(np.floor((ang + np.pi) / (2 * np.pi / 24)), 2) == 0)
                & (np.mod((ang + np.pi) / (2 * np.pi / 24), 1) < 0.15), "gold2")
    # lit inner / outer ring walls
    zz = np.arange(m.sz)
    wall = ((rr > 25.4) & (rr < 26.6)) | ((rr > 30.9) & (rr < 32))
    for z in (8,):
        lit = wall & (np.mod(np.floor((ang + np.pi) * 26 / np.pi), 3) != 0)
        sel = lit[:, :, None] & (zz == z)[None, None, :] & (m.g != 0)
        m.g[sel] = V.M["teal_glow_dim"]
    # ring modules at the four cardinal points (extend past the ring)
    for k in range(4):
        a = k * np.pi / 2
        ca, sa = np.cos(a), np.sin(a)
        u = x * ca + y * sa
        v = -x * sa + y * ca
        mod = (u > 23) & (u < 35.5) & (np.abs(v) < 4.5)
        K.cut_above(m, mod, 0)
        Q.slab(m, mod, 4, 14, "ivory", "gold", under="gunmetal2")
        m.paint_top(mod & (np.abs(v) < 1.6) & (np.abs(u - 29) < 1.6), "teal_glow_dim")
        m.paint_top(mod & (np.abs(v) < 0.6) & (np.abs(u - 29) < 0.6), "teal_glow")
        m.paint_top(mod & (np.abs(u - 33.5) < 0.6) & (np.abs(v) < 3), "ivory2")
        m.paint_top(mod & (np.abs(u - 24.5) < 0.6) & (np.abs(v) < 3), "ivory2")
        m.anchor("dock", 36 * ca, 36 * sa)
    # small teal pods on the ring diagonals
    for k in range(4):
        a = np.pi / 4 + k * np.pi / 2
        px, py = 28.7 * np.cos(a), 28.7 * np.sin(a)
        pod = np.hypot(x - px, y - py) < 2.2
        K.raise_top(m, pod, "gold2", 2)
        m.paint_top(pod & (np.hypot(x - px, y - py) < 1.2), "teal_glow")
    # hub: stepped octagon, teal core ring and the central spire
    hub2 = rr < 6.5
    Q.slab(m, hub2, 13, 17, "ivory", "gold")
    m.paint_top((rr < 8.6) & (rr > 7.0), "teal_glow_dim")
    m.paint_top((rr < 8.6) & (rr > 7.0) & (np.mod(np.floor((ang + np.pi) * 8 / np.pi), 2) == 0), "teal_glow")
    m.paint_top(hub2 & (np.abs(np.sin(4 * ang)) * rr < 0.6) & (rr > 2.5), "gold2")
    Q.spire(m, 0.5, 0.5, 17, 14, r=2.0)
    for k in range(4):
        a = np.pi / 4 + k * np.pi / 2
        Q.spire(m, 4.6 * np.cos(a), 4.6 * np.sin(a), 17, 4, r=0.7, glow=False)
    # masts on the module tips
    for k in range(4):
        a = k * np.pi / 2
        H.mast(m, 34.5 * np.cos(a), 34.5 * np.sin(a), 14, 3, lamp=None, bars=())
        K.v(m, 34.5 * np.cos(a), 34.5 * np.sin(a), 17, "gold")
    # lights: red port (+y), green starboard (-y), white aft (-x)
    for (lx, ly, core, dim) in ((0.5, 34.5, "lamp_red", "lamp_red_dim"), (0.5, -34.5, "lamp_green", "lamp_green_dim"),
                                (-34.5, 0.5, "lamp_white", "lamp_white")):
        K.stack(m, lx, ly, core)
        m.anchor("lights", lx, ly)
    return m


MODELS = {
    "vx_concord_fighter": fighter,
    "vx_concord_raider": raider,
    "vx_concord_frigate": frigate,
    "vx_concord_capital": capital,
    "vx_concord_hauler": hauler,
    "vx_concord_outpost": outpost,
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
