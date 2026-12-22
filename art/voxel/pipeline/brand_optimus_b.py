"""Optimus Heavy Industries big hulls (v0.24 brand rework, see BRANDS.md).
Run from the repo root:

    python3 art/voxel/pipeline/brand_optimus_b.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Optimus language: hazard-yellow armour slabs over worn iron structure,
exposed hydraulics, big cutting heads, hazard chevrons, bolted plates,
ore hoppers, amber windows. orange / orange2 (the player's repaint slot)
only on one or two small accent panels per ship.

  (the Dreadminer is in fine_hulls.py)
  vx_ship_bastion       Optimus x WarTech XL mining fortress (0.72 m/vox,
                        118 long): star-fort deck with four arrow-head
                        bastions carrying heavy twin gun turrets, armoured
                        citadel, a twin-drill breaching ram at the bow
  vx_ship_worldbreaker  colossal formation breaker (1.08 m/vox, 148 long):
                        full-width toothed drum cutter on hydraulic booms,
                        stepped ziggurat hull, ore silos, station docking
                        collars, nine-bell engine wall

Anchors: muzzle (tool / gun tips), engine (one per bell), lights (red port,
green starboard, white tail), tractor (belly), cargo (6), seat (pilot seat
in the bridge) and door (boarding hatch).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from brand_optimus_a_kit import pebble  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t13 as T  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
import brand_optimus_b_kit as O  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from brand_optimus_b_kit import sym  # noqa: E402


# --------------------------------------------------------------- bastion


def bastion_pts(cx, cy, theta, tip=13.0, flank=9.0, gorge=7.0):
    """Arrow-head bastion plan: point outward along theta."""
    pts = []
    for a, r in ((0.0, tip), (1.15, flank), (2.5, gorge), (-2.5, gorge), (-1.15, flank)):
        pts.append((cx + r * np.cos(theta + a), cy + r * np.sin(theta + a)))
    return pts


def bastion():
    m = V.Model(118, 84, 32)
    # Heights: keel 3, deck 10, curtain parapet 12, bastions 13 (+turrets
    # 18), citadel 15 / 20, bridge 24, masts 30. Augers centred z 5.
    hull = [(-52, -22), (36, -22), (44, -14), (44, 14), (36, 22), (-52, 22)]
    # v0.87: rounded keel and hull (pebbles) instead of a slab
    pebble(m, (-4, 0, 1.5), 50, 50, 23, 2, "opt_iron", p=2.8)
    pebble(m, (-4, 0, 5), 48, 48, 22, 5.5, "opt_yellow", p=2.8)
    x, y = m.xy()
    ay = np.abs(y)
    deck = C.poly2d(m, [(-49, -19), (34, -19), (41, -12), (41, 12), (34, 19), (-49, 19)])
    m.paint_top(deck, "deck")
    m.paint_top(deck & (H.grid_mod(m, "x", 7) | H.grid_mod(m, "y", 7)), "deck2")
    m.paint_top(H.ring(deck), "opt_yellow2")
    O.skin(m, -52, 45, 10, lit=7, iron=(2,), seams=6, seed=21)
    # WarTech layered side armour and kill-stripe on the hull flanks
    for s in (1, -1):
        blk(m, -30, 14, *sym(s, 22, 24), 1, 9, "war_gun")
        blk(m, -24, 8, *sym(s, 24, 25), 2, 8, "war_gun2")
        H.walls(m, -31, 15, lambda xx, z: "war_red" if z == 6 else
                ("dark" if z == 4 and int(np.floor(xx)) % 4 == 0 else
                 ("war_gun2" if int(np.floor(xx)) % 8 == 0 else None)),
                only=("war_gun", "war_gun2"), sides=(s,))
    # curtain-wall parapet with gun slits along the deck edge
    edge = C.poly2d(m, hull) & ~deck
    K.raise_top(m, edge, "opt_yellow")
    K.raise_top(m, edge & ~H.grid_mod(m, "x", 4), "war_gun")
    m.paint_top(edge & H.grid_mod(m, "x", 4), "opt_yellow2")
    m.paint_top(edge & H.grid_mod(m, "x", 12, 2), "war_red")
    # yellow walkway lanes on the deck
    for s in (1, -1):
        m.paint_top(deck & (np.abs(s * y - 17.5) < 0.6) & (np.mod(np.floor(x), 4) < 2), "hazard")
    m.paint_top(deck & (np.abs(x + 29.5) < 0.6) & (np.mod(np.floor(y), 4) < 2), "hazard")
    # --- four arrow-head bastions with heavy gun turrets ---------------------
    gun_spots = []
    for (bx, by, th, aim) in ((24, 27, 0.8, 0.2), (-34, 27, 2.35, 1.75)):
        for s in (1, -1):
            pts = bastion_pts(bx, by * s, th * s, tip=16.0, flank=11.5, gorge=9.0)
            msk = C.poly2d(m, pts)
            C.layers(m, msk, 0, 3, "opt_iron")
            C.layers(m, msk, 2, 10, "opt_yellow")
            C.layers(m, msk, 10, 13, "war_gun")
            e = H.ring(msk)
            K.cut_above(m, e, 12)
            m.paint_top(e, "war_gun2")
            x, y = m.xy()
            rr = np.hypot(x - bx, y - by * s)
            ca, sa = np.cos(th * s), np.sin(th * s)
            along = (x - bx) * ca + (y - by * s) * sa
            across = -(x - bx) * sa + (y - by * s) * ca
            m.paint_top(msk & ~e & (np.abs(along - 11.0 + np.abs(across) * 0.55) < 0.8), "war_red")
            m.paint_top(msk & ~e & (np.abs(along - 9.3 + np.abs(across) * 0.55) < 0.5), "war_red2")
            m.paint_top(msk & (rr > 6.6) & (rr < 7.4) & ~e, "war_gun2")
            O.bolt_rows(m, msk, "gunmetal2", step=2)
            H.walls(m, bx - 14, bx + 14, lambda xx, z: "hazard" if z == 4 and int(np.floor(xx)) % 4 < 2 else
                    ("hazard_k" if z == 4 else ("opt_iron2" if z == 2 else
                     ("window_dim" if z == 7 and int(np.floor(xx)) % 3 == 0 else None))),
                    only=("opt_yellow",), sides=(s,))
            gun_spots.append((bx, by * s, aim * s))
    for (gx, gy, aim) in gun_spots:
        t = O.gun_turret(m, gx, gy, 13, r=5.2, barrel=11, angle=aim)
        m.anchor("muzzle", *t)
    # --- armoured citadel -----------------------------------------------------
    O.slab(m, -30, 20, -13, 13, 10, 15, under=None)
    O.plate_grid(m, rect(m, -30, 20, -13, 13) & (m.heights() == 15), px=6, py=4, ox=1, oy=2)
    O.skin(m, -30, 20, 15, lit=13, iron=(11,), seams=5, seed=23)
    O.slab(m, -24, 12, -9, 9, 15, 20, mat="war_gun", trim="war_gun2", under=None, bolts="gunmetal2")
    H.walls(m, -24, 12, lambda xx, z: "war_red" if z == 17 else
            ("window_dim" if z == 18 and int(np.floor(xx)) % 2 == 0 else None), only=("war_gun",))
    x, y = m.xy()
    up = rect(m, -24, 12, -9, 9) & (m.heights() == 20)
    m.paint_top(up & (np.abs(np.mod(x + np.abs(y) * 0.8, 7) - 0.5) < 0.6) & (x > -20), "war_gun2")   # layered V plates
    m.paint_top(rect(m, -22, 0, -1, 1) & (m.heights() == 20), "war_red")
    K.vent(m, -23, -6, -19, 6, slat="war_gun2", gap="dark", axis="y")
    for s in (1, -1):
        K.vent(m, -29, min(4 * s, 11 * s), -25, max(4 * s, 11 * s), slat="opt_iron", gap="dark")
        K.greebles(m, rect(m, -2, 12, *sym(s, 10, 12.5)) & (m.heights() == 15), ["opt_iron", "pipe", "opt_yellow2"], 0.4, seed=60 + s)
        for xx in (-14.5, -6.5, 2.5):
            K.paint(m, xx, 12.5 * s, "lamp_amber")
    # WarTech wedge bridge: angled glass prow
    br = C.poly2d(m, [(-8, -6), (8, -6), (14, -2), (14, 2), (8, 6), (-8, 6)])
    C.layers(m, br, 20, 23, "war_gun")
    m.paint_top(H.ring(br), "war_gun2")
    glass = br & (x > 8)
    K.cut_above(m, glass, 22)
    m.paint_top(glass, "glass")
    m.paint_top(glass & (np.abs(y) < 0.6), "war_gun2")
    m.paint_top(glass & (x > 12), "glass")
    H.walls(m, -8, 14, lambda xx, z: "glass" if z == 21 else ("window" if z == 20 and int(np.floor(xx)) % 3 == 0 else None),
            only=("war_gun", "war_gun2"))
    m.paint_top(rect(m, -6, 4, -3, 3) & (m.heights() == 23), "war_gun2")
    K.paint(m, 10.5, 0.5, "engine_dim")
    H.mast(m, -4.5, 3.5, 23, 6, bars=((2, 2), (4, 1)), mat="gunmetal2", lamp="lamp_red")
    T.dish_big(m, -4.5, -3.5, 23, r=2.6, mat="war_gun2", rim="gunmetal2")
    # small repaint accent on the citadel cheeks
    m.paint_top(rect(m, 14, 19, 8, 12) & (m.heights() == 15), "orange")
    m.paint_top(rect(m, 14, 19, -12, -8) & (m.heights() == 15), "orange")
    # --- ore works on the deck: conveyor, hoppers, smelter ---------------------
    O.conveyor(m, 20, 40, 0, w=2.5)
    for s in (1, -1):
        O.hopper(m, 22, 36, *sym(s, 5, 15), 10, 15, seed=7 + s)
        O.hopper(m, -10, 6, *sym(s, 14, 19.5), 10, 13, seed=9 + s)
    O.refinery(m, -48, -30, *sym(1, 9, 18), 10, 15, seed=4)
    O.stack(m, -44, 13.5, 15, 6, 1.8)
    O.stack(m, -35, 13.5, 15, 4, 1.5)
    # landing pad aft on the starboard deck, crane on the port refinery
    O.tinted({"white": "opt_yellow", "white2": "opt_yellow2"}, C.pad, m, -40, -11, 7.5)
    # --- breaching ram with twin augers -----------------------------------------
    O.slab(m, 38, 48, -14, 14, 0, 11, mat="opt_iron", trim="opt_iron2", under=None, bolts="steel2")
    K.chevrons(m, 39, -13, 47, 13, period=2, a="hazard", b="hazard_k")
    for s in (1, -1):
        t = O.auger(m, 45, 7.5 * s, 5.5, 5.0, 10, axis_sign=s)
        m.anchor("muzzle", t, 7.5 * s)
        O.piston(m, (30, 12 * s, 11), (44, 12 * s, 8), r=1.2)
    for yy in (-0.5, 0.5):
        K.v(m, 47.5, yy, 10, "lamp_amber")
    # --- engines ---------------------------------------------------------------------
    pebble(m, (-52, 0, 7), 4.5, 4.5, 22, 7, "opt_yellow", p=2.6)
    for s in (1, -1):
        O.chev_band(m, -55, -49, *sym(s, 15, 21))
    O.skin(m, -56, -48, 14, lit=10, iron=(2,), seams=3, seed=26)
    O.bells(m, -59, [(5, 5, 3.6), (-5, 5, 3.6), (14, 5, 3.4), (-14, 5, 3.4),
                     (9.5, 11, 3.0, 1), (-9.5, 11, 3.0, 1)], length=5)
    O.side_hatch(m, -20, -17, 1, 3, 7, wall_only=("war_gun", "war_gun2"))
    m.anchor("tractor", 0, 0)
    O.nav_lamps(m, -46.5, 21.0, -53.5, 0)
    O.cargo_points(m, [(-3, 29), (-3, -29), (9, 29), (9, -29), (-15, 29), (-15, -29)])
    m.anchor("seat", 10, 0)
    m.anchor("door", -18.5, 25.5)
    return m


# ----------------------------------------------------------- worldbreaker


def worldbreaker():
    m = V.Model(148, 96, 44)
    # Heights: keel 4, L1 16, L2 26, L3 34, bridge 39, mast 43, silos 31,
    # booms 22, drum centred z 14 r 12.
    L1 = [(-66, -34), (36, -34), (44, -28), (44, 28), (36, 34), (-66, 34)]
    L2 = [(-60, -24), (24, -24), (32, -18), (32, 18), (24, 24), (-60, 24)]
    L3 = [(-52, -13), (8, -13), (14, -8), (14, 8), (8, 13), (-52, 13)]
    # v0.87: stepped decks rebuilt as rounded pebble tiers instead of slabs
    pebble(m, (-11, 0, 2), 57, 57, 35, 3, "opt_iron", p=2.8)
    pebble(m, (-11, 0, 8), 55, 55, 34, 8.5, "opt_yellow", p=2.8)
    pebble(m, (-14, 0, 16), 46, 46, 24, 10.5, "opt_yellow", p=2.6)
    pebble(m, (-19, 0, 26), 33, 33, 13, 8.5, "opt_iron", p=2.4)
    x, y = m.xy()
    ay = np.abs(y)
    h = m.heights()
    l1top = (h == 16)
    m.paint_top(l1top, "opt_iron")
    m.paint_top(l1top & (H.grid_mod(m, "x", 4) | H.grid_mod(m, "y", 4)), "opt_iron2")
    m.paint_top(l1top & (ay > 32.5), "opt_yellow")
    m.paint_top(l1top & (np.abs(ay - 32) < 0.6) & (np.mod(np.floor(x), 4) < 2), "hazard_k")
    O.plate_grid(m, h == 26, px=7, py=4, ox=1, oy=2)
    m.paint_top((h == 34) & H.grid_mod(m, "x", 2), "opt_iron2")
    m.paint_top((h == 34) & (ay > 11), "opt_yellow")
    for pts, ht, mat in ((L2, 26, "opt_yellow2"),):
        msk = C.poly2d(m, pts)
        m.paint_top(H.ring(msk) & (m.heights() == ht), mat)
    O.skin(m, -66, 45, 16, lit=12, lit2=9, iron=(2, 5), seams=8, seed=31, step=2)
    O.skin(m, -60, 33, 26, lit=23, lit2=20, iron=(17,), seams=6, seed=32, step=2)
    O.iron_skin(m, -52, 15, rows=(28,), seams=4, lit=31, seed=33)
    # --- ore silos on the L1 shelves -----------------------------------------
    for i, sx_ in enumerate((-54, -42, -30, -18, -6)):
        for s in (1, -1):
            O.silo(m, sx_, 29 * s, 16, 13 if i % 2 else 15, 4.4)
    for s in (1, -1):
        K.line(m, [(-58, 25 * s), (0, 25 * s)], 16, "pipe")
        K.line(m, [(-58, 25 * s), (0, 25 * s)], 17, "pipe")
    # side station docking collars
    for s in (1, -1):
        O.tinted({"orange": "hazard", "gunmetal": "opt_iron"}, T.side_dock, m, -26, s, 34, 9, r=4.2, depth=3)
    # --- dorsal works: reactors, refinery, dock collar ----------------------
    for (rx, ry) in ((-45, 6.5), (-45, -6.5), (-33, 6.5), (-33, -6.5)):
        O.stack(m, rx, ry, 34, 6, 3.0, glow="tractor", dim="tractor_dim")
    O.refinery(m, -22, -4, -10, 10, 34, 37, seed=5)
    O.tinted({"orange": "hazard", "gunmetal": "opt_iron"}, T.dock_collar, m, -54, 18, 26, r=4.6)
    O.tinted({"orange": "hazard", "gunmetal": "opt_iron"}, T.dock_collar, m, -54, -18, 26, r=4.6)
    for s in (1, -1):
        O.fins(m, -46, -26, *sym(s, 14, 23), 26, 31, seed=44 + s)
        O.hopper(m, -22, -10, *sym(s, 14, 23), 26, 31, seed=46 + s)
        O.hopper(m, -9, 0, *sym(s, 14, 23), 26, 30, seed=48 + s)
    # --- bridge tower ---------------------------------------------------------------
    pebble(m, (11, 0, 26), 11, 11, 10, 8.5, "opt_yellow", p=2.4)
    O.skin(m, 0, 22, 34, lit=31, lit2=28, iron=(27,), seams=4, seed=34, step=2)
    O.bridge(m, 4, 24, -8, 8, 34, 38, glass_len=4, seed=7)
    H.mast(m, 8.5, 5.0, 38, 5, bars=((2, 2), (4, 1)), mat="steel")
    T.dish_big(m, 8.5, -4.5, 38, r=2.4, mat="opt_yellow2", rim="opt_iron")
    m.paint_top(rect(m, 14, 19, 5, 8) & (m.heights() == 38), "orange")
    m.paint_top(rect(m, 14, 19, -8, -5) & (m.heights() == 38), "orange")
    # --- ore intake: conveyor trench from the drum ------------------------------
    pebble(m, (39, 0, 8.5), 8, 8, 20, 9.5, "opt_iron", p=2.8)
    K.chevrons(m, 33, -19, 45, 19, period=2, a="hazard", b="hazard_k")
    O.conveyor(m, 22, 46, 0, w=4.0)
    O.conveyor(m, 26, 46, 12, w=2.5)
    O.conveyor(m, 26, 46, -12, w=2.5)
    # --- booms and drum cutter -----------------------------------------------------
    for s in (1, -1):
        boom = C.poly2d(m, C.mir([(0, 34), (8, 44), (60, 44), (64, 38), (50, 35), (40, 34)], s))
        C.layers(m, boom, 2, 15, "opt_iron")
        C.layers(m, boom, 15, 21, "opt_yellow")
        x, y = m.xy()
        e = H.ring(boom)
        K.cut_above(m, e, 20)
        m.paint_top(e, "opt_yellow2")
        O.plate_grid(m, boom & (m.heights() == 21), px=6, py=3, ox=2)
        O.chev_band(m, 52, 62, *sym(s, 37, 43))
        H.walls(m, 0, 64, lambda xx, z: "opt_iron2" if z in (3, 9) else
                ("hazard" if z == 17 and int(np.floor(xx)) % 4 < 2 else
                 ("hazard_k" if z == 17 else ("window_dim" if z == 12 and int(np.floor(xx)) % 4 == 0 else None))),
                only=("opt_yellow", "opt_iron"), sides=(s,))
        # drum hub / gearbox at the boom tip
        m.cylinder((58, 38 * s if s > 0 else -46, 14), 7.0, 8.0, "y", "opt_iron2")
        m.cylinder((58, 40 * s if s > 0 else -45, 14), 5.0, 5.0, "y", "steel")
        O.piston(m, (6, 30 * s, 26.5), (40, 40 * s, 21.5), r=2.2)
        O.piston(m, (10, 22 * s, 26.5), (48, 30 * s, 17.0), r=1.6)
        # fracture lances on the boom tips
        t = O.tinted({"white": "opt_iron", "white2": "opt_yellow2", "orange": "hazard",
                      "gunmetal": "opt_iron2"}, C.emitter, m, 62, 41 * s, 8, r=2.6, length=10)
        m.anchor("muzzle", t, 41 * s)
    O.drum_cutter(m, 58, 14.0, 12.0, -37, 37, pitch=8.0, twist=1.0)
    for s in (1, -1):
        m.anchor("muzzle", 72, 18 * s)
    # drum hood: yellow shroud over the rear top of the drum
    xg, yg, zg = m._grid()
    rad = np.hypot(xg - 58, zg - 14)
    ang = np.arctan2(zg - 14, xg - 58)
    hood = (np.abs(yg) < 36) & (rad > 14.2) & (rad < 16.2) & (ang > 2.0) & (ang < 2.75)
    m.fill(hood, "opt_iron")
    m.fill(hood & (np.mod(np.floor(yg), 6) < 4), "opt_yellow")
    m.fill(hood & (rad > 15.3) & (ang < 2.15), "hazard_k")
    m.fill(hood & (rad > 15.3) & (ang < 2.15) & (np.mod(np.floor(yg), 4) < 2), "hazard")
    # --- engine wall ------------------------------------------------------------------
    pebble(m, (-66, 0, 17), 6.5, 6.5, 35, 17, "opt_yellow", p=2.6)
    for s in (1, -1):
        O.chev_band(m, -71, -61, *sym(s, 27, 34))
        O.fins(m, -71, -61, *sym(s, 6, 25), 34, 38, seed=50 + s)
    K.vent(m, -70, -4.5, -62, 4.5, slat="opt_iron", gap="dark")
    O.skin(m, -72, -60, 34, lit=30, lit2=24, iron=(2,), seams=3, seed=36)
    O.bells(m, -74, [(0, 7, 5.0), (14, 7, 5.0), (-14, 7, 5.0), (0, 18, 5.0, 1), (14, 18, 5.0, 1), (-14, 18, 5.0, 1),
                     (0, 29, 4.6, 2), (14, 29, 4.6, 2), (-14, 29, 4.6, 2)], length=7)
    O.side_hatch(m, -47, -44, 1, 3, 6)
    m.anchor("tractor", 0, 0)
    O.nav_lamps(m, -60.5, 33.0, -68.5, 0)
    O.cargo_points(m, [(-30, 40), (-30, -40), (-10, 40), (-10, -40), (-50, 40), (-50, -40)])
    m.anchor("seat", 19, 0)
    m.anchor("door", -45.5, 34.5)
    return m


MODELS = {
    "vx_ship_bastion": bastion,
    "vx_ship_worldbreaker": worldbreaker,
}

M_PER_VOX = {"vx_ship_bastion": 0.72, "vx_ship_worldbreaker": 1.08}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        tex = m.sx * (m.sz + 1)
        assert tex <= 16384 and m.sz <= 44, (n, tex, m.sz)
        print("%-22s %dx%dx%d voxels, max h %d, tex %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), tex, {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
