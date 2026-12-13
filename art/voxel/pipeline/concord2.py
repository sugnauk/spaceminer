"""Concord warship line, round 2 (concept sheet factions_c), extending
concord.py in the same style: ivory / cream armour (warmed toward ivory2 for
the game shader's cool light), gold trim and ribs, teal emissive windows,
rings and engines, crescent blades, halo rings, spires, shield domes.

    python3 art/voxel/pipeline/concord2.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Ships face +x; port
(+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_concord_interceptor  30x20   dart with crescent wings
  vx_concord_corvette     54x28   patrol escort, small stern halo ring
  vx_concord_destroyer    94x36   precision lance: gold-ribbed beam spine,
                                  teal focusing rings
  vx_concord_cruiser      116x46  trimaran: spired citadel, shield-emitter
                                  domes, turrets
  vx_concord_battleship   140x58  temple-ship: colonnaded sanctum under a
                                  flat crown halo, three pairs of crescents
  vx_concord_carrier      130x60  twin hulls with teal-lit hangar galleries,
                                  launch lane under a launch arch
  vx_concord_shipyard     90x76   oval ring yard, three standing arches,
                                  gold gantries, half-built hull in a teal
                                  construction field

(vx_concord_capital serves as the dreadnought, vx_concord_raider as the
gunship.) Anchors: engine (one per bell, rear face), muzzle (weapon tips),
lights; carrier also bays; shipyard lights, berth, sparks.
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
import kit_concord2 as Q2  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from hulls import sym  # noqa: E402


# ------------------------------------------------------------ interceptor


def interceptor():
    m = V.Model(30, 20, 12)
    # crescent wings: broad roots sweeping back, horns curving forward
    for s in (1, -1):
        Q.blade(m, s, (0, 2.0), (-12, 8.0), (6, 9.4), 7.5, 1, thick=2, rise=1, w1=1.8, edge="gold2")
        m.paint_top(C.poly2d(m, C.mir([(6.5, 8.6), (3.5, 8.6), (3.5, 10), (6.5, 10)], s)), "gold")
    # fuselage: needle nose, cream body with gold keel line, dorsal ridge
    Q.pslab(m, [(14, 0.5), (9, 2.2), (0, 3.0), (-10, 3.0), (-12, 2.0), (-12, 0)], 0, 5,
            trim="ivory2", under="gunmetal2")
    Q.pslab(m, [(6, 0), (4, 1.5), (-9, 1.5), (-10, 0)], 5, 6, trim="ivory2")
    Q.slab(m, C.poly2d(m, [(10, 1.1), (6, 1.4), (6, -1.4), (10, -1.1), (12, 0)]), 5, 6, "glass", "gold", bevel=False)
    m.paint_top(rect(m, 7, 10, -0.6, 0.6), "teal_glow_dim")
    K.paint(m, 9.5, 0, "teal_glow")
    m.paint_top(C.poly2d(m, [(14, 0.5), (9, 1.6), (9, -1.6), (14, -0.5)]), "gold")
    # dorsal tail fin
    blk(m, -11, -6, -0.5, 0.5, 6, 8, "ivory")
    blk(m, -11, -8, -0.5, 0.5, 8, 9, "gold")
    K.v(m, -6.5, 0, 7, "teal_glow")
    Q.lit_walls(m, -12, 12, rows=[3], step=3, seed=1, band=1)
    for s in (1, -1):
        Q.cannon(m, 2, 12, 3.4 * s, 2, r=0.5, tip_len=1)
    Q.tbell(m, -15, 0, 2.5, 2.0, length=3)
    Q.nav_lamps(m, -4.5, 7.0, -10.5, 0)
    Q2.warm(m, 0.15, tile=(4, 3), seed=1, pilaster=4)
    return m


# ---------------------------------------------------------------- corvette


def corvette():
    m = V.Model(54, 28, 18)
    # swept mid fins with gold tip bars
    for s in (1, -1):
        pts = [(4, 5), (-4, 5), (-9, 12.5), (-4, 12.5)]
        Q.slab(m, C.poly2d(m, C.mir(pts, s)), 2, 5, "ivory", "gold", under="gunmetal2")
        m.paint_top(C.poly2d(m, C.mir([(1, 6.5), (-3, 6.5), (-6, 10.5), (-4, 10.5)], s)), "teal_glow_dim")
        blk(m, -10, -3, *sym(s, 12, 13.5), 2, 6, "gold")
    # hull and upper deck
    Q.pslab(m, [(26, 1), (21, 3.5), (8, 5.5), (-14, 5.5), (-17, 4), (-17, 0)], 0, 9, under="gunmetal2")
    Q.pslab(m, [(18, 0), (14, 3), (-12, 3), (-13, 0)], 9, 11)
    Q.channel(m, -11, 4, -1.2, 1.2, seed=41)
    Q.seams(m, rect(m, -17, 26, -6, 6) & (m.heights() == 9), xs=[-6.5, 9.5])
    # bridge with a teal canopy
    Q.plate(m, 4, 10, -2.5, 2.5, 11, 13, under=None)
    blk(m, 9, 10, -1.5, 1.5, 11, 13, "teal_glow_dim")
    K.paint(m, 9.5, 0, "teal_glow")
    Q.turret(m, 15, 0, 11, r=1.9, barrel=5)
    for s in (1, -1):
        Q.cannon(m, 16, 27, 2.2 * s, 4, r=0.6, tip_len=1)
    Q.lit_walls(m, -17, 26, rows=[5, 7], step=3, seed=42, band=3)
    # stern: gunmetal core through a small halo ring
    m.cylinder((-24, 0, 6), 4.0, 8.0, "x", "gunmetal")
    for xb in (-23, -19):
        m.cylinder((xb, 0, 6), 4.6, 1.0, "x", "gold2")
    for s in (1, -1):
        blk(m, -21, -19, *sym(s, 3, 8.5), 6, 9, "gold2")
        blk(m, -21, -19, *sym(s, 3, 8.5), 8, 9, "gold")
    Q.halo(m, -20, 8.5, 6.2, 9.0, 3, lean=0.3, seg=12, yscale=1.3)
    for yy in (2.6, -2.6):
        Q.tbell(m, -27, yy, 6, 2.0, length=3)
    Q.nav_lamps(m, -6.0, 11.0, -15.5, 0)
    Q2.warm(m, 0.2, tile=(5, 3), seed=2)
    return m


# --------------------------------------------------------------- destroyer


def destroyer():
    m = V.Model(94, 36, 24)
    zl = 7
    # aft crescent blades raked far back
    for s in (1, -1):
        Q.blade(m, s, (-14, 7), (-22, 17), (-40, 16.5), 7.0, 3, thick=3, rise=3, w1=1.5)
    # aft hull and upper deck
    Q.pslab(m, [(8, 3), (2, 7.5), (-30, 8.5), (-38, 6.5), (-40, 4), (-40, 0)], 0, 10, under="gunmetal2")
    Q.pslab(m, [(0, 0), (-4, 4.5), (-32, 4.5), (-34, 0)], 10, 13)
    Q.channel(m, -2, 4, -1.2, 1.2, seed=51)
    Q.seams(m, rect(m, -40, 8, -9, 9) & (m.heights() == 10), xs=[-26.5, -12.5])
    # the lance: gold-ribbed beam spine with side rails and focusing rings
    Q2.beam(m, 2, 41, 0, zl + 0.5, 2.4, rib=4)
    for s in (1, -1):
        blk(m, 4, 37, *sym(s, 3.4, 4.4), 6, 8, "gold2")
        blk(m, 4, 37, *sym(s, 3.4, 4.4), 7, 8, "gold")
    for xr, ri, ro in ((13, 4.2, 7.0), (23, 3.8, 6.2), (32, 3.4, 5.4)):
        Q.halo(m, xr, zl + 0.5, ri, ro, 2, lean=0.0, seg=10)
    Q2.emitter_tip(m, 40, 47, 0, zl + 0.5, 2.6)
    # turrets, bridge tower, spire
    Q.turret(m, -8, 0, 13, r=2.2, barrel=5)
    Q.turret(m, -16, 0, 13, r=2.2, barrel=4)
    Q.plate(m, -30, -20, -3, 3, 13, 16, under=None)
    blk(m, -21, -20, -2, 2, 13, 16, "teal_glow_dim")
    Q.spire(m, -26.5, 0.5, 16, 3, r=0.8)
    for s in (1, -1):
        Q.cannon(m, 3, 14, 6.2 * s, 4, r=0.6, tip_len=1)
        Q.glyph(m, -20, 6.5 * s)
    Q.lit_walls(m, -40, 8, rows=[5, 7], step=4, seed=52, band=3)
    Q.lit_walls(m, -32, 0, rows=[11], step=3, seed=53)
    for yy, zc, r in ((3.5, 4.5, 2.6), (-3.5, 4.5, 2.6), (0, 9.5, 2.2)):
        Q.tbell(m, -47, yy, zc, r, length=6)
    Q.nav_lamps(m, -24.5, 14.0, -37.5, 0)
    Q2.warm(m, 0.3, tile=(6, 3), seed=3)
    return m


# ----------------------------------------------------------------- cruiser


def cruiser():
    m = V.Model(116, 50, 36)
    # outrigger pods on struts, each carrying a shield dome and a turret
    for s in (1, -1):
        pod = [(22, 19.5), (18, 23.5), (-20, 23.5), (-24, 22), (-24, 18), (18, 18)]
        Q.pslab(m, C.mir(pod, s), 1, 7, sym=False, under="gunmetal2")
        for xa in (-12, 4):
            Q.plate(m, xa, xa + 5, *sym(s, 9, 19), 3, 6)
            m.paint_top(rect(m, xa + 2, xa + 3, *sym(s, 9, 19)), "gold")
            for yy in (12.5, 15.5):
                K.paint(m, xa + 2.5, yy * s, "teal_glow")
        Q.lit_walls(m, -24, 22, rows=[4, 6], step=3, seed=60 + s, sides=(s,), band=2)
        Q.tbell(m, -27, 20.75 * s, 4.0, 2.0, length=4)
    # main hull: three stepped tiers
    Q.pslab(m, [(56, 1), (46, 5), (30, 9.5), (-34, 10.5), (-46, 8), (-50, 5), (-50, 0)], 0, 11, under="gunmetal2")
    Q.pslab(m, [(42, 0), (34, 4.5), (20, 7), (-36, 7), (-40, 4.5), (-40, 0)], 11, 15)
    Q.pslab(m, [(14, 0), (10, 4.5), (-22, 4.5), (-24, 0)], 15, 19)
    Q.channel(m, -36, -26, -1.2, 1.2, seed=61)
    Q.channel(m, 34, 42, -1, 1, seed=62)
    hull = rect(m, -50, 56, -11, 11)
    Q.seams(m, hull & (m.heights() == 11), xs=[34.5, 14.5, -8.5, -30.5])
    Q.seams(m, hull & (m.heights() == 15), xs=[-29.5])
    for s in (1, -1):
        m.paint_top(rect(m, -36, 20, *sym(s, 5.6, 6.6)) & (m.heights() == 15), "gold2")
    # spired citadel
    Q.spire(m, -6.5, 0.5, 19, 11, r=1.4)
    Q.spire(m, 3.5, 0.5, 19, 7, r=1.0)
    Q.spire(m, -16.5, 0.5, 19, 8, r=1.0)
    for s in (1, -1):
        Q.spire(m, -11.5, 6 * s, 15, 6, r=0.8)
    # shield-emitter domes: bow, pods, aft flanks
    Q2.dome(m, 26, 0, 15, 3.4, 3.5)
    for s in (1, -1):
        Q2.dome(m, -4, 20.75 * s, 7, 3.0, 4.0)
        Q2.dome(m, -32, 8.6 * s, 11, 2.2, 2.5)
    # turrets and prow cannons
    Q.turret(m, 44, 0, 11, r=2.6, barrel=6)
    Q.turret(m, 36, 0, 15, r=2.3, barrel=6)
    for s in (1, -1):
        Q.turret(m, 12, 20.75 * s, 7, r=1.8, barrel=5)
        Q.turret(m, 8, 8.6 * s, 11, r=1.8, barrel=5, angle=0.3 * s)
        Q.turret(m, -20, 8.6 * s, 11, r=1.8, barrel=5, angle=0.4 * s)
        Q.cannon(m, 40, 57.5, 2.5 * s, 4, r=0.8)
        Q.glyph(m, 24, 8 * s)
    Q.lit_walls(m, -50, 56, rows=[5, 8], step=4, seed=63, band=3)
    Q.lit_walls(m, -40, 42, rows=[12], step=3, seed=64)
    for yy, zc, r in ((4.2, 4.5, 3.0), (-4.2, 4.5, 3.0), (0, 10.5, 2.6)):
        Q.tbell(m, -58, yy, zc, r, length=8)
    Q.nav_lamps(m, -14.5, 20.75, -47.5, 0)
    Q2.warm(m, 0.3, tile=(6, 4), seed=4)
    return m


# -------------------------------------------------------------- battleship


def battleship():
    m = V.Model(140, 58, 40)
    # three pairs of crescent blades: forward horns, midships, aft
    for s in (1, -1):
        Q.blade(m, s, (50, 7), (60, 15.5), (67, 9), 4.5, 3, thick=3, rise=2, w1=1.2)
        Q.blade(m, s, (34, 12), (46, 28.5), (16, 27.5), 11.0, 4, thick=4, rise=6)
        Q.blade(m, s, (-36, 14), (-30, 27.5), (-56, 25), 10.0, 3, thick=4, rise=5)
    # heavy hull with low side sponsons
    Q.pslab(m, [(68, 2), (58, 7), (40, 13), (-40, 15.5), (-58, 14), (-62, 11), (-62, 0)], 0, 13, under="gunmetal2")
    for s in (1, -1):
        Q.pslab(m, C.mir([(34, 13), (28, 18), (-30, 18), (-36, 15)], s), 1, 11, sym=False, under="gunmetal2")
        Q.lit_walls(m, -36, 34, rows=[5, 8], step=3, seed=70 + s, sides=(s,), band=3)
    # temple tiers
    Q.pslab(m, [(52, 0), (44, 5), (30, 10), (-44, 10), (-50, 7), (-50, 0)], 13, 17)
    Q.pslab(m, [(28, 0), (22, 7), (-34, 7), (-36, 0)], 17, 21)
    Q.channel(m, 34, 48, -1.2, 1.2, seed=71)
    Q.plate(m, -50, -38, -6, 6, 17, 20, under=None)
    Q.channel(m, -48, -40, -1.2, 1.2, seed=72)
    for s in (1, -1):
        Q.spire(m, -44.5, 4.5 * s, 20, 4, r=0.8)
        Q2.dome(m, -55, 8 * s, 13, 2.2, 2.5)
    hull = rect(m, -62, 68, -16, 16)
    Q.seams(m, hull & (m.heights() == 13), xs=[46.5, 24.5, 2.5, -20.5, -42.5])
    Q.seams(m, hull & (m.heights() == 17), xs=[-40.5])
    for s in (1, -1):
        m.paint_top(rect(m, -44, 30, *sym(s, 8.6, 9.8)) & (m.heights() == 17), "gold2")
    # gold ribs arching across the tiers
    for xr in (40.5, 32.5, -38.5, -44.5):
        m.paint_top(rect(m, xr - 0.5, xr + 0.5, -16, 16) & (m.heights() >= 13), "gold")
    for xr in (12.5, -0.5, -14.5, -28.5):
        for s in (1, -1):
            r = rect(m, xr - 1, xr + 1, *sym(s, 10.2, 15.2))
            K.raise_top(m, r, "gold2")
            m.paint_top(r & rect(m, xr - 0.5, xr + 0.5, -16, 16), "gold")
            K.paint(m, xr, 12.5 * s, "teal_glow")
    # sanctum: colonnade under a gold-rimmed roof, spires through it
    Q.plate(m, -18, 4, -4, 4, 21, 27, under=None)
    Q.lit_walls(m, -18, 4, rows=[23, 25], step=2, seed=73)
    for cx in (-17, -11, -5, 1):
        for s in (1, -1):
            Q2.column(m, cx + 0.5, 6.0 * s, 21, 27, r=0.8)
    Q.plate(m, -20, 6, -7.5, 7.5, 27, 29, under=None)
    m.paint_top(H.ring(rect(m, -20, 6, -7.5, 7.5)), "gold")
    Q.channel(m, -16, 2, -1, 1, seed=74)
    Q.spire(m, -7.5, 0.5, 29, 4, r=1.4)
    for cx in (-17.5, 2.5):
        for s in (1, -1):
            Q.spire(m, cx, 5.5 * s, 29, 3, r=0.7, glow=False)
    # crown halo, nearly flat, around the sanctum, on four pylons
    for s in (1, -1):
        Q2.column(m, -7.5, 21.5 * s, 11, 26, r=1.0)
    Q.halo(m, -7, 27, 17, 21.5, 3, lean=1.22, seg=24, yscale=1.12)
    # turrets and prow cannons
    Q.turret(m, 46, 0, 17, r=3.0, barrel=7)
    Q.turret(m, 34, 0, 17, r=3.0, barrel=7)
    for s in (1, -1):
        Q.turret(m, 18, 12.5 * s, 13, r=2.4, barrel=5, angle=0.2 * s)
        Q.turret(m, -24, 12.8 * s, 13, r=2.4, barrel=5, angle=0.3 * s)
        Q.turret(m, -48, 11.0 * s, 13, r=2.4, barrel=5, angle=0.45 * s)
        Q.cannon(m, 52, 69.5, 3.0 * s, 5, r=1.0)
        for gx in (8, -36):
            Q.glyph(m, gx, 13.5 * s)
    Q.lit_walls(m, -62, 68, rows=[3, 6, 9], step=3, seed=75, band=4, bands=(11,))
    Q.lit_walls(m, -50, 52, rows=[15], step=3, seed=76)
    for yy, zc, r in ((3.2, 5, 3.0), (-3.2, 5, 3.0), (9.6, 5, 3.0), (-9.6, 5, 3.0), (5.2, 11.5, 2.6), (-5.2, 11.5, 2.6)):
        Q.tbell(m, -70, yy, zc, r, length=7)
    Q.nav_lamps(m, -37.5, 22.0, -58.5, 0)
    Q2.warm(m, 0.3, tile=(7, 4), seed=5)
    return m


# ----------------------------------------------------------------- carrier


def carrier():
    m = V.Model(130, 60, 32)
    x, y = m.xy()
    # twin hulls flanking an open launch lane
    for s in (1, -1):
        pts = [(60, 12), (52, 20), (36, 26), (-46, 26.5), (-54, 23), (-56, 18), (-56, 9), (48, 9)]
        Q.pslab(m, C.mir(pts, s), 0, 12, sym=False, under="gunmetal2")
        Q.pslab(m, C.mir([(40, 13), (32, 22), (-42, 22), (-46, 18), (-46, 13)], s), 12, 15, sym=False)
        Q.channel(m, -38, 26, *sym(s, 16, 19), seed=80 + s)
        Q.lit_walls(m, -56, 60, rows=[10], step=3, seed=82 + s, sides=(s,), band=11)
    # lane floor with runway lights
    blk(m, -12, 50, -9, 9, 0, 2, "gunmetal")
    lane = rect(m, -12, 50, -9, 9)
    m.paint_top(lane, "gunmetal2")
    m.paint_top(lane & H.grid_mod(m, "x", 6), "gunmetal")
    ay = np.floor(np.abs(y))
    m.paint_top(lane & (ay == 4) & (np.mod(np.floor(x), 4) == 0), "teal_glow_dim")
    m.paint_top(lane & (ay == 4) & (np.mod(np.floor(x), 8) == 0), "teal_glow")
    m.paint_top(lane & (ay == 0) & (np.mod(np.floor(x), 6) < 3), "ivory2")
    m.paint_top(lane & (ay == 8), "gold2")
    m.paint_top(lane & (ay == 8) & (np.mod(np.floor(x), 5) == 0), "teal_glow_dim")
    # aft command block bridging the hulls, hangar mouth into the lane
    Q.plate(m, -56, -10, -10, 10, 0, 16)
    Q.plate(m, -50, -18, -6, 6, 16, 19, under=None)
    Q.channel(m, -46, -36, -1, 1, seed=84)

    def mouth(yy, z):
        if abs(yy) < 7 and 2 <= z <= 12:
            if abs(yy) > 6 or z == 12:
                return "gold"
            return "teal_glow" if (z % 3 == 1 and int(np.floor(yy)) % 2 == 0) else "teal_glow_dim"
        return None
    H.wall_x(m, -8, 8, mouth, only=Q.IVORY + ("gunmetal2",), front=True)
    m.anchor("bays", -8, 0)
    Q.spire(m, -28.5, 0.5, 19, 6, r=1.2)
    Q.spire(m, -40.5, 0.5, 19, 3, r=0.9)
    # hangar galleries: outer arcades and inner arcades facing the lane
    for s in (1, -1):
        Q2.gallery(m, -40, 28, s, 26 * s, 3, 10, depth=2, pillar=6, seed=85 + s)
        Q2.gallery(m, -6, 42, -s, 9 * s, 3, 10, depth=2, pillar=6, seed=87 + s)
        m.anchor("bays", -6, 27.5 * s)
    # raised gallery tiers along the lane: lit arcades facing the lane
    for s in (1, -1):
        Q.pslab(m, C.mir([(26, 9), (22, 14.5), (-30, 14.5), (-34, 9)], s), 12, 20, sym=False)
        Q2.gallery(m, -28, 22, -s, 9 * s, 13, 18, depth=2, pillar=4, seed=90 + s)
        Q.channel(m, -26, 18, *sym(s, 10.5, 13), seed=92 + s)
        Q.spire(m, 22.5, 11.5 * s, 20, 4, r=1.0)
        Q.spire(m, -29.5, 11.5 * s, 20, 6, r=1.0)
    # launch arch over the lane, gold lane gantries
    Q2.overlay(m, lambda t: Q.halo(t, 44, 2, 12, 17.5, 4, lean=0.0, seg=16), lambda xx, yy, zz: zz >= 2)
    for gx in (6, 24):
        Q2.girder(m, gx, gx + 2, -10, 10, 10, 13)
    m.anchor("bays", 52, 0)
    # weapons
    for s in (1, -1):
        Q.turret(m, 34, 17.5 * s, 15, r=2.2, barrel=5)
        Q.turret(m, -40, 17.5 * s, 15, r=2.2, barrel=5, angle=0.35 * s)
        Q.cannon(m, 50, 64.5, 13.0 * s, 5, r=0.8)
        Q.glyph(m, 0, 23.5 * s)
    for yy, zc, r in ((14.5, 5, 3.0), (-14.5, 5, 3.0), (21.5, 5, 3.0), (-21.5, 5, 3.0), (4.5, 6, 2.8), (-4.5, 6, 2.8)):
        Q.tbell(m, -63, yy, zc, r, length=7)
    Q.nav_lamps(m, 10, 24.5, -52.5, 0)
    Q2.warm(m, 0.3, tile=(7, 4), seed=6)
    return m


# ---------------------------------------------------------------- shipyard


def shipyard():
    m = V.Model(90, 76, 30)
    x, y = m.xy()
    rr = np.sqrt((x / 42.0) ** 2 + (y / 35.0) ** 2)
    ang = np.arctan2(y / 35.0, x / 42.0)
    # construction field under the berth: teal grid plane with emitter posts
    field = rect(m, -32, 32, -13, 13)
    C.layers(m, field, 0, 1, "teal2")
    fx = np.mod(np.floor(x + m.cx), 6) == 0
    fy = np.mod(np.floor(y + m.cy) + 1, 6) == 0
    m.paint_top(field & (fx | fy), "teal_glow_dim")
    m.paint_top(field & fx & fy, "teal_glow")
    m.paint_top(H.ring(field), "gold2")
    # oval ring frame
    ring = (rr > 0.86) & (rr < 1.0)
    Q.slab(m, ring, 2, 8, "ivory", "gold", under="gunmetal2")
    lane = (rr > 0.9) & (rr < 0.96)
    K.cut_above(m, lane, 7)
    seg = np.mod(np.floor((ang + np.pi) / (2 * np.pi / 64)), 4)
    m.paint_top(lane, "ivory2")
    m.paint_top(lane & (seg == 0), "gold2")
    m.paint_top(lane & (seg == 2), "teal_glow_dim")
    # ring nodes on the diagonals
    for a in (np.pi / 4, 3 * np.pi / 4, -np.pi / 4, -3 * np.pi / 4):
        px, py = 38.5 * np.cos(a), 32 * np.sin(a)
        node = np.hypot(x - px, y - py) < 4.5
        Q.slab(m, node, 1, 10, "ivory", "gold", under="gunmetal2")
        m.paint_top(node & (np.hypot(x - px, y - py) < 2.0), "teal_glow_dim")
        K.paint(m, px, py, "teal_glow")
    # gantry rails along the berth, meeting the ring
    for s in (1, -1):
        Q.plate(m, -35, 35, *sym(s, 15.5, 20), 0, 6)
        m.paint_top(rect(m, -35, 35, *sym(s, 17.2, 18.4)), "gold2")
        Q.lit_walls(m, -35, 35, rows=[3], step=3, seed=90 + s, sides=(s, -s), band=1)
        for k in range(-32, 33, 8):
            K.paint(m, k + 0.5, 17.75 * s, "teal_glow")
    # the half-built hull: finished plated bow, ribbed skeleton aft
    for cx in range(-24, 27, 8):
        blk(m, cx, cx + 2, -4, 4, 1, 3, "gunmetal")              # cradle blocks
    blk(m, -28, 30, -1.5, 1.5, 3, 5, "gunmetal2")               # keel
    Q.pslab(m, [(31, 1), (25, 5.5), (12, 7.5), (4, 7.5), (4, 0)], 3, 12, under="gunmetal2")
    Q.pslab(m, [(24, 0), (20, 3.5), (6, 3.5), (6, 0)], 12, 14)
    Q.channel(m, 8, 20, -1, 1, seed=93)
    Q.lit_walls(m, 4, 31, rows=[6, 9], step=3, seed=92, band=4)
    for s in (1, -1):
        Q.glyph(m, 16, 5.5 * s)
    blk(m, 2, 4, -7.5, 7.5, 3, 12, "gold2")                      # open bulkhead
    blk(m, 3, 4, -5, 5, 5, 11, "teal_glow_dim")
    for xb in range(-26, 2, 4):
        blk(m, xb, xb + 1, -7.5, 7.5, 3, 4, "gold2")              # rib floor
        for s in (1, -1):
            blk(m, xb, xb + 1, *sym(s, 6.5, 7.5), 3, 11, "gold")   # rib sides
            blk(m, xb, xb + 1, *sym(s, 3.5, 7.5), 11, 12, "gold2")  # rib shoulders
    for s in (1, -1):
        blk(m, -14, 2, *sym(s, 6.5, 7.5), 3, 8, "ivory")          # first plates
    blk(m, -10, 2, -6.5, 6.5, 3, 4, "ivory")
    # scanning lines of the construction field over the open frame
    for xb in (-24, -16, -8):
        K.v(m, xb + 2.5, 0, 6, "teal_glow")
    # three standing arches over the berth
    for xa in (-22, 0, 22):
        Q2.overlay(m, lambda t, xa=xa: Q.halo(t, xa, 5, 14.5, 18.5, 3, lean=0.0, seg=14),
                   lambda xx, yy, zz: zz >= 5)
    # gold gantries spanning the rails with welding heads
    for gx in (-11, 11):
        tops = {wy: max(K.top(m, gx - 0.5, wy + 0.5), 4) + 2 for wy in (-6, -2, 2, 6)}
        Q2.girder(m, gx - 1, gx + 1, -16, 16, 14, 17)
        for wy, top in tops.items():
            for z in range(top + 1, 14):
                K.v(m, gx - 0.5, wy + 0.5, z, "gunmetal")
            K.v(m, gx - 0.5, wy + 0.5, top, "teal_glow")
            m.anchor("sparks", gx - 0.5, wy)
    m.anchor("berth", 0, 0)
    # control spire at the stern node of the ring, docking lamps
    Q.spire(m, -39.5, 0.5, 8, 8, r=1.5)
    Q.spire(m, 39.5, 0.5, 8, 4, r=1.0)
    for (lx, ly, core, dim) in ((0.5, 32.5, "lamp_red", "lamp_red_dim"), (0.5, -32.5, "lamp_green", "lamp_green_dim")):
        K.stack(m, lx, ly, "gold2")
        K.glow(m, lx, ly, core, dim)
        m.anchor("lights", lx, ly)
    K.stack(m, -38.5, -5.5, "lamp_white")
    m.anchor("lights", -38.5, -5.5)
    Q2.warm(m, 0.3, tile=(6, 4), seed=7)
    return m


MODELS = {
    "vx_concord_interceptor": interceptor,
    "vx_concord_corvette": corvette,
    "vx_concord_destroyer": destroyer,
    "vx_concord_cruiser": cruiser,
    "vx_concord_battleship": battleship,
    "vx_concord_carrier": carrier,
    "vx_concord_shipyard": shipyard,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-24s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
