"""Optimus Heavy Industries hulls, set A (v0.24 brand rework, BRANDS.md):
Prospector (entry all-rounder), Cutter (small miner), Forge (L heat miner)
and Scrapjaw (Optimus x Atlas M salvager). Run from the repo root:

    python3 art/voxel/pipeline/brand_optimus_a.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Optimus language: hazard-yellow armour slabs over worn iron, exposed
hydraulics, drill mandibles, hazard chevrons, bolted plates, ore hoppers,
amber windows; orange / orange2 only as small repaint accents.

Manifest anchors (game px, sprite-local), as in hulls.py:
  muzzle   tool / weapon hardpoint tips
  engine   one per thruster bell, on the rear face
  lights   port red, starboard green, white tail (in that order)
  tractor  under the belly
  cargo    6 gravity-pod mounting centres
  seat     pilot seat in the cockpit
  door     boarding hatch / ramp foot
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t13 as T  # noqa: E402
import brand_optimus_a_kit as O  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t13 import nav_lamps, cargo_points, strut  # noqa: E402
from brand_optimus_a_kit import sym, Y, Y2, I, I2  # noqa: E402


def side_hatch(m, x0, x1, z0, z1, s, only=(Y, Y2, I, I2)):
    """Boarding hatch painted on the side wall (s = +1 port, -1 starboard):
    hazard-striped frame, dark door with an amber lamp above."""
    def fn(x, z):
        if not (x0 < x < x1) or not (z0 <= z < z1 + 1):
            return None
        c = int(np.floor(x))
        edge = z in (z0, z1) or c in (int(np.floor(x0 + 0.5)), int(np.floor(x1 - 0.5)))
        if edge:
            return "hazard" if (c + z) % 2 == 0 else "hazard_k"
        if z == (z0 + z1) // 2 and c == int(np.floor(x1 - 1.5)):
            return "steel"
        return I2
    H.walls(m, x0 - 0.5, x1 + 0.5, fn, only=only, sides=(s,))


# ----------------------------------------------------------------- forge


def forge():
    m = V.Model(106, 60, 34)
    # 0.45 m/vox: pilot = 4 voxels. Heights: keel 6, core drum top 26,
    # radiator hoops 28, fin wings 20, bridge 29, heat core 31.
    zc = 14
    blk(m, -44, 28, -8, 8, 0, 6, I)
    m.cylinder((-44, 0, zc), 11, 72, "x", I)
    # radiator hoop sections: ember bed under thin radiator rings
    for (a, b) in ((-36, -14), (-6, 16)):
        m.cylinder((a, 0, zc), 11.6, b - a, "x", "ember")
        for xx in range(a + 1, b - 1, 3):
            m.cylinder((xx + 0.1, 0, zc), 13.4, 1.8, "x", "radiator")
            m.cylinder((xx + 0.1, 0, zc), 13.4, 0.8, "x", "steel")
        m.cylinder((a, 0, zc), 13.8, 1.0, "x", I2)
        m.cylinder((b - 1, 0, zc), 13.8, 1.0, "x", I2)
    x, y = m.xy()
    hoop = (np.abs(y) < 12) & (((x > -36) & (x < -14)) | ((x > -6) & (x < 16)))
    m.paint_top(hoop & H.grid_mod(m, "y", 5) & (m.heights() >= 26), "steel")
    # yellow armour collars (rear, mid, front) with hazard bands
    for (a, b) in ((-44, -36), (-14, -6), (16, 26)):
        m.cylinder((a, 0, zc), 14.2, b - a, "x", Y)
        m.cylinder((a, 0, zc), 14.6, 1.0, "x", Y2)
        m.cylinder((b - 1, 0, zc), 14.6, 1.0, "x", Y2)
        xg, yg, zg = m._grid()
        ang = np.arctan2(zg - zc, yg)
        rr = np.hypot(yg, zg - zc)
        band = (xg > a + 2) & (xg < a + 4) & (rr > 13) & (rr <= 14.3)
        m.fill(band & (np.mod(np.floor(ang / 0.3), 2) == 0), "hazard_k", only_solid=True)
        m.fill(band & (np.mod(np.floor(ang / 0.3), 2) == 1), "hazard", only_solid=True)
        O.bolts(m, a, b, -6, 6, step=3)
    # --- radiator wings on struts --------------------------------------------
    for s in (1, -1):
        for sx_ in (-28, -12, 4):
            strut(m, (sx_, 8 * s, 12), (sx_, 17 * s, 10), 1.6, I2)
        O.fin_bank(m, -34, -10, *sym(s, 15, 29), 4, 19, pitch=2, seed=1 + (s > 0))
        O.fin_bank(m, -8, 12, *sym(s, 15, 27), 4, 17, pitch=2, seed=3 + (s > 0))
        # v0.87: round the radiator wings into leaf shapes, not boxes
        for (a, b, yo, z0, z1) in ((-34, -10, 29, 4, 19), (-8, 12, 27, 4, 17)):
            xg, yg, zg = m._grid()
            yc = (15 + yo) / 2.0 * s
            box = (xg > a) & (xg < b) & (np.abs(yg - yc) < (yo - 15) / 2.0 + 0.5) & (zg > z0) & (zg < z1 + 1)
            d = (np.abs((xg - (a + b) / 2.0) / ((b - a) / 2.0)) ** 2.2 + np.abs((yg - yc) / ((yo - 15) / 2.0 + 1.5)) ** 2.2
                 + np.abs((zg - z0) / (z1 - z0 + 0.5)) ** 2.2)
            m.g[box & (d > 1.0)] = 0
        O.hazard_band(m, -10, -8, *sym(s, 15, 27))
        # copper heat pipes from the drum into the wing roots
        for px in (-22, 2):
            strut(m, (px, 10 * s, 17), (px, 16 * s, 7), 0.8, "copper")
    # --- dorsal heat core, exhaust stacks, bridge -----------------------------
    T.heat_core(m, -10, 0, 5.0, 25, 31)
    for s in (1, -1):
        m.cylinder((-30, 5 * s, 24), 2.0, 7, "z", "steel")
        m.cylinder((-30, 5 * s, 27), 2.6, 1.0, "z", Y)
        K.v(m, -30, 5 * s, 31, "furnace")
        K.v(m, -29.5, 5 * s, 31, "ember")
        m.cylinder((-20, 4 * s, 25), 1.3, 4, "z", "pipe")
        K.v(m, -20, 4 * s, 29, "ember")
    blk(m, 15, 27, -4, 4, 24, 28, I2)
    O.pebble(m, (22, 0, 27), 7.5, 7, 5.5, 4.5, I, p=2.4)
    O.pebble(m, (22, 0, 28), 6.5, 6, 4.5, 4.5, Y, p=2.4)
    O.canopy(m, 22, 28, -3, 3, 32, step_x=26, seed=21, bars=3)
    O.lit_row(m, 16, 22, 30, seed=22, step=2)
    O.mast(m, 17.5, 2.5, 32, 1, lamp="lamp_amber", bars=())
    K.paint(m, 18.5, -2.5, "orange")
    K.paint(m, 19.5, -2.5, "orange")
    for s in (1, -1):
        O.flood(m, 28, 4.5 * s, 31)
    # --- main heat lance ----------------------------------------------------
    m.cylinder((26, 0, zc), 9.5, 4, "x", I)
    m.cylinder((27, 0, zc), 10.2, 1, "x", Y2)
    m.cylinder((30, 0, zc), 7.0, 14, "x", "steel", r2=4.0)
    for k in range(31, 44, 2):
        m.cylinder((k, 0, zc), 7.6 - (k - 30) * 0.22, 1.0, "x", "copper")
    m.cylinder((44, 0, zc), 3.2, 4, "x", I2, r2=2.4)
    m.cylinder((48, 0, zc), 2.2, 3, "x", "furnace", r2=1.2)
    m.cylinder((48, 0, zc), 2.5, 1, "x", "ember")
    K.v(m, 50.5, 0, zc, "molten")
    m.anchor("muzzle", 51, 0)
    # --- twin side lances under the wings -----------------------------------
    for s in (1, -1):
        O.pebble(m, (19, 12 * s, 6), 7.5, 7, 4.5, 4.5, I, p=2.4)
        O.plate(m, 14, 24, *sym(s, 9, 15), mat=Y)
        t = O.laser_head(m, 24, 40, 12 * s, 6, r=2.5, coil="copper")
        m.anchor("muzzle", t, 12 * s)
        O.piston(m, (14, 15.5 * s, 9), (28, 15.5 * s, 8), r=0.8)
    # --- engines ------------------------------------------------------------
    O.pebble(m, (-46, 0, 14), 4.5, 4.5, 14.5, 13.5, Y, p=2.6)
    O.hazard_band(m, -50, -47, -13, 13)
    O.grille(m, -46, -43, -11, 11)
    for s in (1, -1):
        for zb in (8, 19):
            O.bell(m, -52, 7 * s, zb, 4.6, length=3)
    # --- walls ----------------------------------------------------------------
    H.walls(m, -44, 28, lambda xx, z: ("window_dim" if int(np.floor(xx)) % 3 == 0 else "dark")
            if z == 3 else None, only=(I,))
    O.walls_opt(m, -50, -42, 27, seams=3, seed=23)
    O.walls_opt(m, 16, 28, 32, z_low=28, seams=3, seed=24)
    side_hatch(m, 16, 22, 1, 5, 1, only=(I, I2))
    m.anchor("tractor", 6, 0)
    nav_lamps(m, -32.5, 28, -48.5, 0)
    cargo_points(m, [(-22, 8), (-22, -8), (4, 8), (4, -8), (-38, 20), (-38, -20)])
    m.anchor("seat", 25, 0)
    m.anchor("door", 19, 9)
    return m


# -------------------------------------------------------------- scrapjaw


def scrap_pile(m, x0, x1, y0, y1, z0, seed=0):
    """Heap of salvaged plates and girders on a bay floor."""
    rng = np.random.default_rng(seed)
    mats = ["steel", "steel2", "gunmetal", "gunmetal2", "white2", "rust", "rust2", "pipe"]
    for _ in range(int((x1 - x0) * (y1 - y0) / 3)):
        px = rng.uniform(x0 + 1, x1 - 2)
        py = rng.uniform(y0 + 1, y1 - 2)
        w, d = rng.integers(1, 5), rng.integers(1, 4)
        h = rng.integers(1, 3)
        zb = K.top(m, px, py)
        zb = max(zb, z0)
        if zb > z0 + 5:
            continue
        blk(m, int(px), min(int(px) + w, x1), int(py), min(int(py) + d, y1), zb, zb + h,
            mats[rng.integers(len(mats))])


def scrapjaw():
    m = V.Model(118, 72, 36)
    # 0.27 m/vox: pilot = 7 voxels. Heights: keel 4, hull 15, salvage bay
    # floor 6, container racks 14, gantry 26, cab 25, claws z 10.
    # v0.87: rounded masses (pebbles) instead of boxes
    O.pebble(m, (-11, 0, 2), 43, 42, 13, 2.5, I, p=2.6)
    O.pebble(m, (-11, 0, 7), 41, 41, 12, 8.5, Y, p=2.6)
    x, y = m.xy()
    hull = m.heights() == 15
    K.seam_x(m, [-44.5, 6.5, 14.5], hull, Y2)
    # --- salvage bay with gantry crane ------------------------------------
    bay = rect(m, -40, 2, -9, 9)
    K.cut_above(m, bay, 6)
    m.paint_top(bay, "deck2")
    m.paint_top(bay & (H.grid_mod(m, "x", 4) | H.grid_mod(m, "y", 4)), "deck")
    scrap_pile(m, -34, -4, -7, 7, 6, seed=31)
    m.paint_top(H.ring(rect(m, -41, 3, -10, 10)), "hazard")
    m.paint_top(H.ring(rect(m, -41, 3, -10, 10)) & H.grid_mod(m, "x", 2), "hazard_k")
    O.gantry(m, -26, -13, 13, 15, 25, trolley_y=2.0, cable=7)
    O.gantry(m, -10, -13, 13, 15, 25, trolley_y=-3.0, cable=6)
    # --- Atlas container racks on the flanks ------------------------------
    for s in (1, -1):
        blk(m, -48, -2, *sym(s, 12, 27), 1, 3, "atlas_green2")
        for k, (a, b) in enumerate(((-47, -33), (-32, -18), (-17, -3))):
            body = "atlas_green" if (k + (s > 0)) % 2 == 0 else "atlas_cream"
            O.pebble(m, ((a + b) / 2.0, 19.5 * s, 8), (b - a) / 2.0, (b - a) / 2.0, 6.5, 5, body, p=2.6)
        for px in (-48, -32.5, -17.5, -2.5):
            blk(m, px, px + 1, *sym(s, 25, 27), 1, 16, "steel")
            K.v(m, px + 0.5, 26.5 * s, 16, "lamp_amber")
        blk(m, -48, -2, *sym(s, 26, 27), 14, 15, "atlas_green2")
    # --- shoulders, booms and claws ----------------------------------------
    for s in (1, -1):
        O.pebble(m, (10, 18.5 * s, 7), 12.5, 12, 6.5, 8.5, Y, p=2.4)
        O.plate(m, 1, 12, *sym(s, 15, 22), mat="atlas_green", trim="atlas_green2")
        O.hazard_band(m, 18, 22, *sym(s, 13, 25))
        m.cylinder((15, 19 * s, 16), 3.4, 3, "z", I2)
        m.cylinder((15, 19 * s, 18), 2.2, 1, "z", "steel")
        O.pebble(m, (30, 20 * s, 9.5), 10, 10, 4, 4.5, I, p=2.4)
        O.plate(m, 23, 36, *sym(s, 17, 23), mat=Y)
        O.piston(m, (8, 17 * s, 16), (34, 18 * s, 14.5), r=1.2)
        O.piston(m, (8, 23 * s, 15), (34, 22.5 * s, 14.5), r=1.0)
        O.hose(m, [(0, 13.5 * s), (20, 15.5 * s), (40, 15.5 * s)], 14)
        gx, gy = O.claw(m, (41, 20 * s, 10), s, reach=17, spread=9, r=1.6)
        m.anchor("muzzle", gx, gy)
        O.flood(m, 39, 23.5 * s, 14)
    # --- stripping beam projector under the chin ---------------------------
    O.pebble(m, (29, 0, 6.5), 5.5, 5, 9, 5.5, I, p=2.4)
    O.chevrons(m, 28, 34, -8, 8, period=1)
    m.cylinder((32, 0, 6), 5.2, 4, "x", I2)
    m.cylinder((33, 0, 6), 5.8, 1, "x", Y)
    m.cylinder((36, 0, 6), 3.4, 6, "x", "steel")
    for k in (37, 39, 41):
        m.cylinder((k, 0, 6), 4.0, 1.0, "x", "copper")
    m.cylinder((42, 0, 6), 2.6, 4, "x", I, r2=5.4)
    m.cylinder((45, 0, 6), 5.0, 1, "x", "laser")
    m.cylinder((45, 0, 6), 3.2, 1, "x", "tractor")
    m.cylinder((45, 0, 6), 1.2, 1, "x", "plasma")
    m.anchor("muzzle", 46, 0)
    # --- cab -----------------------------------------------------------------
    O.pebble(m, (18, 0, 12), 12.5, 12, 8, 13, Y, p=2.3)
    x, y = m.xy()
    K.cut_above(m, (x > 27) & (np.abs(y) > 5), 23)
    O.canopy(m, 21, 30, -6, 6, 25, step_x=27, seed=33)
    m.paint_top(rect(m, 6, 21, -1, 1), I2)
    O.plate(m, 9, 15, 3, 7, mat="orange", trim="orange2", bolt=False)
    O.grille(m, 9, 16, -7, -3, axis="y")
    O.roll_bar(m, 19.5, -8, 8, 25, 27)
    H.walls(m, 21, 29.5, lambda xx, z: "glass" if 20 <= z <= 22 else None, only=(Y, Y2))
    O.lit_row(m, 8, 20, 21, seed=34)
    O.mast(m, 8.5, -6, 25, 5, lamp="lamp_amber", bars=((2, 2),))
    K.dish(m, 11.5, 0, 25, r=1.8, mat="atlas_cream", core="dark", mast=I2)
    # --- engines ------------------------------------------------------------
    O.pebble(m, (-52, 0, 9.5), 4.5, 4.5, 14, 8.5, I, p=2.6)
    O.hazard_band(m, -56, -53, -13, 13)
    O.grille(m, -52, -49, -10, 10)
    for s in (1, -1):
        O.bell(m, -58, 5.5 * s, 9, 4.2, length=4)
        O.bell(m, -58, 12 * s, 5, 2.4, length=3)
    # --- walls --------------------------------------------------------------
    O.walls_opt(m, -51, 30, 15, seams=6, seed=35, lit=11)
    O.walls_opt(m, -2, 22, 16, seams=4, seed=36, hazard_row=None)
    H.walls(m, -2, 22, lambda xx, z: "atlas_green" if z in (11, 12) else None, only=(Y, Y2))
    O.walls_opt(m, 6, 30, 25, z_low=13, seams=5, seed=37)
    side_hatch(m, 2, 9, 4, 12, 1)
    m.anchor("tractor", 8, 0)
    nav_lamps(m, -45.5, 26.5, -55.5, 0)
    cargo_points(m, [(-40, 19.5), (-40, -19.5), (-25, 19.5), (-25, -19.5), (-10, 19.5), (-10, -19.5)])
    m.anchor("seat", 25, 0)
    m.anchor("door", 5, 25)
    return m

MODELS = {
    "vx_ship_forge": forge,
    "vx_ship_scrapjaw": scrapjaw,
}

SCALE = {"vx_ship_forge": 0.45,
         "vx_ship_scrapjaw": 0.27}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        ok = m.sx * (m.sz + 1) <= 16384 and m.sz <= 44
        print("%-20s %dx%dx%d voxels, max h %d, limit %s, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), "ok" if ok else "OVER",
            {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
