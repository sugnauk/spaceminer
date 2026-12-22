"""Corvane Systems and Umbra Works player hulls (v0.24 brand rework, see
BRANDS.md). Run from the repo root:

    python3 art/voxel/pipeline/brand_corvane_umbra.py [name ...] [--fast]

  vx_ship_pilgrim      Corvane small two-seat drone tender, wing cradles   94 vox (0.18 m)
  vx_ship_tender       Corvane L fleet command, flank cradle racks, bridge 122 vox (0.45 m)
  vx_ship_monarch      Corvane XL carrier, launch bays, offset island     139 vox (0.72 m)
  vx_ship_wraith       Umbra M stealth miner, manta with mining prongs    110 vox (0.27 m)
  vx_ship_ghostrunner  Umbra M smuggler, hidden hold, recessed engines     96 vox (0.27 m)

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.

Manifest anchors (game px, sprite-local), as in hulls.py plus:
  muzzle   weapon / tool tips
  engine   one per thruster, on the rear face
  lights   port red, starboard green, white tail (in that order)
  tractor  one, under the belly
  cargo    6 gravity-pod mounting centres
  seat     pilot seat in the cockpit
  door     boarding hatch / ramp foot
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
import brand_corvane_umbra_kit as B  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t13 import sym, cargo_points  # noqa: E402
from brand_corvane_umbra_kit import mast, NAVY, NAVY2, GOLD, GOLD2, BLK, BLK2, VIO, SEAM  # noqa: E402


def gun(m, x0, x1, y, z, mat="steel", tip="dark", collar=GOLD2):
    """Small fixed cannon along +x at layer z. Returns tip x."""
    for xx in np.arange(x0 + 0.5, x1, 1):
        K.v(m, xx, y, z, mat)
    K.v(m, x0 + 1.5, y, z, collar)
    K.v(m, x1 - 0.5, y, z, tip)
    return x1


# =============================================================== tender


def tender():
    m = V.Model(122, 72, 38)
    # Heights: keel 1, hull terraces 8 / 13 / 17 / 20 / 22, flank racks
    # 2..9 (+drones 12), bridge tower 22..26 / 26..31, crown 33, masts 37.
    out = B.sympoly([(61, 1.5), (52, 6), (34, 11), (10, 14), (-40, 14), (-52, 13), (-58, 11), (-58, 0)])
    hull = B.poly2d(m, out)
    tr = B.terraces(m, hull, [(0, 8), (2, 13), (4, 17), (7, 20), (10, 22)], 0, seams=7)
    x, y = m.xy()
    B.scale_plates(m, tr[1] & ~tr[2], -54, 44, pitch=7)
    m.paint_top(B.colmask(m, H.ring(tr[2]), 17) & (x > -50) & (x < 40) & ~H.grid_mod(m, "x", 7), "white2")
    # --- flank drone cradle racks ------------------------------------------
    for s in (1, -1):
        # longeron spar carrying four cradles
        pebble(m, (-3, 18.5 * s, 4), 39, 39, 4.5, 3.5, NAVY, p=2.4)
        r = rect(m, -42, 36, *sym(s, 14, 23))
        m.paint_top(H.ring(r), GOLD2)
        m.paint_top(r & H.grid_mod(m, "x", 4) & ~H.ring(r), NAVY2)
        B.scale_plates(m, rect(m, -42, 36, *sym(s, 15, 19)), -42, 36, pitch=9)
        prow = B.poly2d(m, B.mir([(36, 14), (36, 23), (44, 19), (44, 14)], s))
        B.layers(m, prow, 1, 7, NAVY)
        m.paint_top(prow, NAVY2)
        m.paint_top(H.ring(prow), GOLD2)
        for k, cx in enumerate((-32, -15, 2, 19)):
            B.cradle(m, cx, 28.5 * s, 2, s, length=12, accent=GOLD if k % 2 == 0 else "white2")
            # gold clamp arms from the spar over the cradle ends
            for ax in (cx - 6.5, cx + 6.5):
                blk(m, ax - 0.5, ax + 0.5, *sym(s, 20, 26), 7, 8, GOLD2)
            K.v(m, cx, 21.5 * s, 7, "teal_glow")
            K.v(m, cx - 2, 21.5 * s, 7, "teal_glow_dim")
            K.v(m, cx + 2, 21.5 * s, 7, "teal_glow_dim")
        # aft thruster on each spar
        H.bell(m, -46, 18.5 * s, 4, 2.6, length=4, housing=NAVY2)
        m.anchor("engine", -46, 18.5 * s)
        # bow gun on the spar prow
        t = gun(m, 38, 48, 16.5 * s, 4)
        m.anchor("muzzle", t, 16.5 * s)
    # --- prow -----------------------------------------------------------------
    B.gold_chevron(m, 58, 5, 8)
    B.gold_chevron(m, 52, 8, 12, mat=GOLD2, back=NAVY2, w=1.2)
    for s in (1, -1):
        B.plate(m, 36, 46, *sym(s, 3, 8), mat=NAVY, trim=GOLD2)
        K.paint(m, 50.5, 6.5 * s, "lamp_amber")
    K.paint(m, 60.5, 0.5, "lamp_white")
    # --- dorsal turrets (superfiring forward of the bridge) ----------------
    t = B.turret_corv(m, 30, 0, 20, r=3.2, barrel=7)
    m.anchor("muzzle", *t)
    t = B.turret_corv(m, 14, 0, 22, r=3.4, barrel=7)
    m.anchor("muzzle", *t)
    # --- command bridge tower ------------------------------------------------
    pebble(m, (-12, 0, 22), 14, 14, 10, 4.5, NAVY, p=2.4)
    B.walls_corv(m, -26, 2, 26, gold_row=24, lit_row=None, seams=3, only=(NAVY,))
    B.bridge_corv(m, -20, 4, -8, 8, 26, 31, glass_rows=1, seed=21)
    pebble(m, (-12, 0, 31), 6, 6, 5, 2.5, NAVY2, p=2.3)
    for s in (1, -1):
        # bridge wings: lookout stubs with glass ends
        pebble(m, (-2, 10 * s, 28.5), 4, 4, 2.5, 2, NAVY, p=2.3)
        m.paint_top(H.ring(rect(m, -6, 2, *sym(s, 8, 12))), GOLD2)
        H.walls(m, -6, 2, lambda xx, z: "glass" if z == 28 else None, only=(NAVY,), sides=(s,))
        K.paint(m, 1.5, 11.5 * s, "lamp_red" if s > 0 else "lamp_green")
    mast(m, -15.5, 2.5, 33, 4, "lamp_white", ((2, 2),))
    mast(m, -11.5, -2.5, 33, 3, "lamp_red", ((1, 1),))
    K.dish(m, -8.5, 2.5, 33, r=1.6, mat="white2")
    m.anchor("seat", 0, 0)
    # --- aft launch bay and service deck -----------------------------------
    B.launch_bay(m, -52, -30, -4, 4, 20, depth=3, drone_len=9)
    for s in (1, -1):
        x, y = m.xy()
        K.vent(m, -50, min(6.5 * s, 9.5 * s), -32, max(6.5 * s, 9.5 * s), slat=NAVY2, gap="dark", axis="x")
        m.paint_top(B.colmask(m, rect(m, 20, 30, *sym(s, 5, 8)), 17), "orange") if s > 0 else None
    # --- engines --------------------------------------------------------------
    B.bells_corv(m, -62, [(5.5, 6, 3.6), (-5.5, 6, 3.6), (5.5, 14, 3.2, 1), (-5.5, 14, 3.2, 1)], length=6)
    B.walls_corv(m, -58, 60, 22, gold_row=7, lit_row=11, seams=6, seed=7)
    B.walls_corv(m, -58, 60, 22, lit_row=15, seams=6, seed=8, only=(NAVY2,))
    dx = B.door_hatch(m, -4, 0, 1, 2, 6)
    m.anchor("door", dx, 14.5)
    m.anchor("tractor", 8, 0)
    B.nav_lamps(m, 42.5, 15.5, -56.5, 0)
    cargo_points(m, [(-48, 24), (-48, -24), (44, 24), (44, -24), (-2, 36), (-2, -36)])
    return m


# ============================================================== monarch


def monarch():
    m = V.Model(139, 84, 40)
    # Heights: keel 1, slab terraces 6 / 10 / 13 (flight deck), central
    # armoured spine 17 / 20, island sponson 13..22, bridge 26, masts 36.
    out = B.sympoly([(68, 3), (56, 16), (40, 30), (24, 34), (-50, 34), (-60, 30), (-66, 22), (-66, 0)])
    hull = B.poly2d(m, out)
    tr = B.terraces(m, hull, [(0, 6), (2, 10), (4, 13)], 0, seams=0)
    x, y = m.xy()
    deck = B.colmask(m, tr[2], 13)
    m.paint_top(deck, NAVY2)
    m.paint_top(deck & (H.grid_mod(m, "x", 8) | H.grid_mod(m, "y", 11)), NAVY)
    B.scale_plates(m, tr[1] & ~tr[2], -62, 56, pitch=8)
    # central armoured spine
    spine = B.poly2d(m, B.sympoly([(58, 2), (44, 8), (30, 11), (-54, 11), (-60, 8), (-60, 0)]))
    st = B.terraces(m, spine, [(0, 17), (3, 20), (6, 22)], 13, under=None, seams=6)
    m.paint_top(B.colmask(m, H.ring(st[1]), 20) & ~H.grid_mod(m, "x", 5), "white2")
    # --- launch bays: two wide tubes per side, open at the bow -----------
    for s in (1, -1):
        for k, (ya, yb, xa, xb) in enumerate(((14, 21, -46, 42), (24, 31, -50, 22))):
            B.launch_bay(m, xa, xb, *sym(s, ya, yb), 13, depth=4, drone_len=10, drones=4 - k, pitch=17)
            x, y = m.xy()
            mouth = rect(m, xb - 1, xb + 30, *sym(s, ya, yb)) & hull
            K.cut_above(m, mouth, 9)
            m.paint_top(mouth & (m.heights() == 9), "dark")
            m.paint_top(mouth & (m.heights() == 9) & (np.abs(np.abs(y) - (ya + yb) / 2.0) < 0.6), "teal_glow_dim")
            m.paint_top(mouth & (m.heights() == 9) & H.ring(mouth), "teal_glow")
        for xx in np.arange(-48, 24, 6):
            K.paint(m, xx + 0.5, 32.5 * s, "teal_glow")
    # --- turrets ----------------------------------------------------------------
    for (tx, tz) in ((40, 20), (-40, 22)):
        t = B.turret_corv(m, tx, 0, tz, r=3.4, barrel=6, angle=0.0 if tx > 0 else np.pi)
        m.anchor("muzzle", *t)
    for s in (1, -1):
        t = gun(m, 56, 68, 8 * s, 6)
        m.anchor("muzzle", t, 8 * s)
    # --- command island on a starboard sponson --------------------------------
    isl = B.poly2d(m, [(14, -30), (14, -41), (-22, -41), (-28, -36), (-28, -30)])
    B.layers(m, isl, 2, 13, NAVY)
    B.layers(m, isl & (x > -20) & (x < 8), 13, 22, NAVY)
    m.paint_top(H.ring(isl), GOLD2)
    H.armour(m, -18, 8, -40, -30, 13, 22, mat=NAVY, trim=GOLD2, under=None)
    B.walls_corv(m, -18, 8, 22, gold_row=19, lit_row=16, seams=3, seed=31, sides=(-1,))
    B.bridge_corv(m, -14, 10, -39, -31, 22, 26, glass_rows=1, seed=33, nose_cut=2)
    H.armour(m, -10, 0, -38, -32, 26, 28, mat=NAVY2, trim=GOLD, under=None)
    mast(m, -6.5, -35.5, 28, 7, "lamp_white", ((2, 2), (5, 1)), mat=GOLD2)
    mast(m, -2.5, -33.5, 28, 4, "lamp_red", ((2, 1),))
    K.dish(m, 4.5, -35.0, 26, r=2.0, mat="white2")
    t = B.turret_corv(m, -23, -35.5, 13, r=2.6, barrel=5, angle=-np.pi * 0.75)
    m.anchor("muzzle", *t)
    m.anchor("seat", 6, -35)
    # port side: angled landing strip marks on the deck
    x, y = m.xy()
    # stern recovery pads (gold rings, teal centre) either side of the spine
    x, y = m.xy()
    for s in (1, -1):
        for px_ in (-57,):
            rr = np.hypot(x - px_, y - 20 * s)
            m.paint_top((rr < 5.5) & (rr >= 4.5) & (m.heights() == 13), GOLD2)
            m.paint_top((rr < 3.5) & (rr >= 2.6) & (m.heights() == 13), "white2")
            m.paint_top((rr < 1.2) & (m.heights() == 13), "teal_glow")
            for a in range(4):
                K.paint(m, px_ + 5 * np.cos(a * np.pi / 2), 20 * s + 5 * np.sin(a * np.pi / 2), "lamp_amber")
    # spine detail
    for xx in (-30, -10, 10):
        B.plate(m, xx, xx + 12, -4, 4, mat=NAVY2, trim=GOLD2)
    K.vent(m, -54, -3, -36, 3, slat=NAVY2, gap="dark", axis="x")
    B.gold_chevron(m, 56, 6, 10)
    m.paint_top(B.colmask(m, rect(m, 20, 30, 4, 9), 20), "orange")
    m.paint_top(B.colmask(m, rect(m, 20, 30, 4, 9), 20) & H.grid_mod(m, "x", 3), "orange2")
    # --- engines ---------------------------------------------------------------
    B.bells_corv(m, -71, [(0, 7, 4.0), (10, 6, 3.6), (-10, 6, 3.6), (21, 5, 3.0), (-21, 5, 3.0), (0, 16, 3.4, 1)], length=6)
    B.walls_corv(m, -66, 68, 13, gold_row=4, lit_row=8, seams=6, seed=37)
    B.walls_corv(m, -66, 68, 13, lit_row=11, seams=6, seed=38, only=(NAVY2,))
    dx = B.door_hatch(m, -40, -36, 1, 2, 5)
    m.anchor("door", dx, 34.5)
    m.anchor("tractor", 0, 0)
    B.nav_lamps(m, 24.5, 33.5, -64.5, 0)
    cargo_points(m, [(-50, 38), (-50, -38), (30, 38), (30, -38), (-10, 40), (-10, -42)])
    return m


MODELS = {
    "vx_ship_tender": tender,
    "vx_ship_monarch": monarch,
}

SCALE = {
    "vx_ship_tender": 0.45,
    "vx_ship_monarch": 0.72,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        assert m.sx * (m.sz + 1) <= 16384 and m.sz <= 44, n
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-20s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
