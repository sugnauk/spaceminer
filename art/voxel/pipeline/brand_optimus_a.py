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


# ------------------------------------------------------------ prospector


def prospector():
    m = V.Model(84, 48, 28)
    # Dumbbell tug: wide armoured cab forward, narrow cargo waist, outboard
    # engine nacelles on a cross beam aft. Heights: keel 4, waist 13, cab 22
    # (+roll bar 25), nacelles centred z 9 (top 15), laser chin z 5.
    # Pilot = 10 voxels.
    # --- waist: cargo spine -------------------------------------------------
    blk(m, -34, 10, -8, 8, 0, 4, I)
    O.slab(m, -32, 8, -7, 7, 2, 13)
    O.grille(m, -30, -24, -5, 5)
    hatch = rect(m, -21, -5, -6, 6)
    m.paint_top(hatch, I2)
    O.hazard_band(m, -21, -5, -6, 6)
    m.paint_top(rect(m, -20, -6, -5, 5), "dark")
    m.paint_top(rect(m, -19, -7, -4, 4), I2)
    m.paint_top(rect(m, -19, -7, -4, 4) & H.grid_mod(m, "x", 3), "steel2")
    K.paint(m, -13.5, 0, "lamp_amber")
    O.grille(m, -3, 6, -5, 5, axis="y")
    for s in (1, -1):
        # side cargo clamp rails and hydraulic lines
        blk(m, -24, -2, *sym(s, 7, 9), 4, 10, I2)
        for cx in (-21, -13, -5):
            blk(m, cx - 1, cx + 1, *sym(s, 8, 10), 3, 11, "steel")
            K.v(m, cx, 9.5 * s, 11, "lamp_amber")
        O.hose(m, [(-30, 6 * s), (8, 6 * s)], 13, every=5)
    # --- aft cross beam and engine nacelles ----------------------------------
    O.slab(m, -34, -24, -20, 20, 3, 11, mat=I, trim=I2, under=None)
    O.hazard_band(m, -34, -31, -19, 19)
    for s in (1, -1):
        yc = 16 * s
        m.cylinder((-38, yc, 9), 5.4, 26, "x", Y)
        for xb in (-35, -27, -19):
            m.cylinder((xb, yc, 9), 5.9, 1.0, "x", I2)
        m.cylinder((-14, yc, 9), 4.8, 3, "x", I, r2=3.6)               # intake cowl
        m.cylinder((-11.5, yc, 9), 2.6, 1, "x", "dark")
        x, y = m.xy()
        top = rect(m, -34, -27, *sym(s, 13, 19))
        m.paint_top(top & H.grid_mod(m, "x", 2), "dark")
        m.paint_top(rect(m, -26, -19, *sym(s, 14, 18)), Y2)
        m.paint_top(rect(m, -25, -20, *sym(s, 15, 17)), "hazard_k")
        m.paint_top(rect(m, -25, -20, *sym(s, 15, 17)) & H.grid_mod(m, "x", 2), "hazard")
        O.bell(m, -42, yc, 9, 4.6, length=4)
        # pylon strut nacelle -> waist
        strut(m, (-20, 6 * s, 8), (-14, 12 * s, 9), 1.4, I2)
        O.piston(m, (-24, 7 * s, 11), (-16, 13 * s, 13), r=0.7)
    blk(m, -38, -32, -6, 6, 2, 12, I)
    O.bell(m, -40, 0, 7, 3.2, length=3)
    O.mast(m, -29.5, 0, 11, 5, lamp="lamp_amber", bars=((2, 2),))
    # --- cab: wide armoured cockpit, glass canopy ---------------------------
    blk(m, 6, 34, -13, 13, 0, 4, I)
    O.slab(m, 6, 34, -14, 14, 2, 15)
    O.slab(m, 8, 32, -11, 11, 14, 22, under=None)
    for s in (1, -1):
        O.chamfer(m, 34, 14 * s, 1, s, 6, 0)
        O.chamfer(m, 6, 14 * s, -1, s, 3, 0)
        O.chamfer(m, 32, 11 * s, 1, s, 4, 15)
        O.chamfer(m, 8, 11 * s, -1, s, 2, 16)
        # cheek tool lockers with grilles and floodlights
        O.plate(m, 10, 22, *sym(s, 11, 14))
        O.grille(m, 12, 20, *sym(s, 12, 13), axis="x")
        O.flood(m, 26, 12.5 * s, 15)
        O.flood(m, 24, 12.5 * s, 15)
    x, y = m.xy()
    O.canopy(m, 21, 32, -8, 8, 22, step_x=28, seed=3)
    m.paint_top(rect(m, 8, 21, -1, 1), I2)
    O.plate(m, 11, 17, 3, 8, mat="orange", trim="orange2", bolt=False)
    O.grille(m, 11, 17, -8, -3, axis="y")
    O.roll_bar(m, 19.5, -11, 11, 22, 25)
    K.dish(m, 13.5, 0, 22, r=1.6, mat="steel", core="dark", mast=I2)
    H.walls(m, 21, 31.5, lambda xx, z: "glass" if 17 <= z <= 19 else None, only=(Y, Y2))
    O.lit_row(m, 9, 20, 18, seed=4)
    # --- chin, push bar and the mining laser -------------------------------
    O.slab(m, 30, 37, -8, 8, 1, 9, mat=I, trim=I2, under=None)
    O.chevrons(m, 31, 37, -7, 7, period=1)
    for s in (1, -1):
        blk(m, 36, 38, *sym(s, 4, 9), 1, 7, I2)
        K.v(m, 37.5, 8.5 * s, 7, "lamp_amber")
        O.piston(m, (30, 5 * s, 9), (37, 3 * s, 7), r=0.8)
    t = O.laser_head(m, 33, 42, 0, 4.5, r=1.8)
    m.anchor("muzzle", t, 0)
    # --- walls ---------------------------------------------------------------
    O.walls_opt(m, -32, 8, 13, seams=5, lit=9, seed=5)
    O.walls_opt(m, 6, 34, 15, seams=4, seed=6, hazard_row=None)
    O.walls_opt(m, 8, 32, 22, z_low=15, seams=5, seed=7)
    H.walls(m, -38, -12, lambda xx, z: (Y2 if int(np.floor(xx)) % 4 == 0 else None) if z > 4 else I2,
            only=(Y,))
    side_hatch(m, 9, 15, 4, 11, 1)
    m.anchor("tractor", -12, 0)
    nav_lamps(m, -24.5, 19.5, -36.5, 0)
    cargo_points(m, [(-21, 11), (-21, -11), (-13, 11), (-13, -11), (-5, 11), (-5, -11)])
    m.anchor("seat", 25, 0)
    m.anchor("door", 12, 14)
    return m


# ---------------------------------------------------------------- cutter


def cutter():
    m = V.Model(100, 52, 28)
    # Heights: keel 4, spine 13, sponsons 11, hopper 19, cab 22, drills z 7.
    m.polygon([(-44, -10), (30, -10), (34, -7), (34, 7), (30, 10), (-44, 10)], 0, 3.9, I)
    m.polygon([(-43, -9), (28, -9), (32, -6), (32, 6), (28, 9), (-43, 9)], 2, 12.9, Y)
    x, y = m.xy()
    # --- sponsons with engines ----------------------------------------------
    for s in (1, -1):
        O.slab(m, -46, -6, *sym(s, 9, 21), 1, 11)
        O.chamfer(m, -46, 21 * s, -1, s, 5, 0)
        O.plate(m, -38, -22, *sym(s, 12, 19))
        O.grille(m, -20, -9, *sym(s, 12, 19))
        O.hazard_band(m, -46, -43, *sym(s, 9, 21))
        O.bell(m, -50, 15 * s, 6, 4.6, length=4)
    # --- ore hopper -----------------------------------------------------------
    O.hopper(m, -34, -4, -8, 8, 10, 19, seed=11)
    # --- shoulders, mandible arms and drills --------------------------------
    for s in (1, -1):
        O.slab(m, -6, 14, *sym(s, 9, 22), 1, 13)
        O.chamfer(m, 14, 22 * s, 1, s, 4, 0)
        O.chamfer(m, -6, 22 * s, -1, s, 2, 6)
        O.plate(m, -3, 11, *sym(s, 13, 20), mat=Y)
        O.hazard_band(m, 11, 14, *sym(s, 10, 22))
        # pivot drum on the shoulder
        m.cylinder((4, 16 * s, 13), 3.2, 3, "z", I2)
        m.cylinder((4, 16 * s, 15), 2.0, 1, "z", "steel")
        # arm beam
        O.slab(m, 12, 31, *sym(s, 12, 19), 3, 11, mat=I, trim=I2, under=None)
        O.plate(m, 15, 27, *sym(s, 13, 18), mat=Y, bolt=True)
        # drill gearbox
        O.slab(m, 29, 36, *sym(s, 9, 21), 1, 15)
        O.chevrons(m, 30, 35, *sym(s, 10, 20), yc=15 * s, period=1)
        m.cylinder((32.5, 15 * s, 15), 2.2, 1, "z", I2)
        # hydraulic rams from the shoulder to the arm
        O.piston(m, (0, 13 * s, 13), (29, 13 * s, 13), r=1.0)
        O.piston(m, (0, 20 * s, 12), (29, 19 * s, 13), r=1.0)
        O.hose(m, [(-4, 11 * s), (14, 12.5 * s), (32, 12.5 * s)], 11)
        # drill, toe-in toward the centre
        t = O.drill(m, 38, 15 * s, 8, 6.4, 11, flutes=3)
        m.anchor("muzzle", t, 15 * s)
        O.flood(m, 35, 20.5 * s, 15)
    # --- ore intake mouth between the mandibles ------------------------------
    O.slab(m, 28, 40, -8, 8, 0, 9, mat=I, trim=I2, under=None)
    mouth = rect(m, 34, 40, -6, 6)
    K.cut_above(m, mouth, 3)
    m.paint_top(mouth, "dark")
    m.paint_top(mouth & H.grid_mod(m, "x", 2), "pipe")
    m.paint_top(mouth & H.grid_mod(m, "x", 2) & (np.abs(y) < 1), "ore_grey")
    O.chevrons(m, 28, 34, -7, 7, period=1)
    # conveyor along the starboard side of the cab up to the hopper
    belt = rect(m, -4, 30, -9, -6)
    K.raise_top(m, belt, I2)
    m.paint_top(rect(m, -4, 30, -8, -7), "ore_grey")
    m.paint_top(rect(m, -4, 30, -8, -7) & H.grid_mod(m, "x", 3), "rock2")
    m.paint_top(rect(m, -4, 30, -9, -6) & H.grid_mod(m, "x", 4) & ~rect(m, -4, 30, -8, -7), "steel")
    # --- cab ----------------------------------------------------------------
    O.slab(m, 4, 26, -6, 9, 10, 22, under=None)
    x, y = m.xy()
    K.cut_above(m, (x > 23) & (y > 6), 20)
    O.canopy(m, 15, 26, -4, 8, 22, step_x=22, seed=12)
    m.paint_top(rect(m, 4, 15, 1, 3), I2)
    O.plate(m, 6, 13, 4, 8, mat="orange", trim="orange2", bolt=False)
    O.grille(m, 6, 13, -5, 0, axis="y")
    O.roll_bar(m, 13.5, -6, 9, 22, 24)
    H.walls(m, 15, 25.5, lambda xx, z: "glass" if 17 <= z <= 19 else None, only=(Y, Y2))
    O.mast(m, 6.5, -4.5, 22, 4, lamp="lamp_amber", bars=((2, 1),))
    # --- aft spine and engine ----------------------------------------------
    O.slab(m, -44, -34, -9, 9, 1, 15, mat=I, trim=I2, under=None)
    O.grille(m, -42, -36, -7, 7)
    for s in (1, -1):
        m.cylinder((-38, 5 * s, 14), 1.4, 6, "z", "pipe")
        K.v(m, -38, 5 * s, 20, "ember")
        K.v(m, -38, 5 * s, 21, I2)
    O.bell(m, -48, 0, 7, 4.0, length=4)
    # --- walls --------------------------------------------------------------
    O.walls_opt(m, -46, -6, 11, seams=4, seed=13, hazard_row=9)
    O.walls_opt(m, -6, 14, 13, seams=5, seed=14, lit=9)
    O.walls_opt(m, 4, 26, 22, z_low=11, seams=4, seed=15)
    O.walls_opt(m, -43, 32, 13, seams=6, seed=16)
    side_hatch(m, 5, 10, 14, 20, 1)
    m.anchor("tractor", 10, 0)
    nav_lamps(m, -40.5, 20, -42.5, 0)
    cargo_points(m, [(-28, 24), (-28, -24), (-14, 24), (-14, -24), (-40, 24), (-40, -24)])
    m.anchor("seat", 20, 2)
    m.anchor("door", 7, 9)
    return m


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
    O.slab(m, 15, 29, -5, 5, 27, 31, mat=I, trim=I2, under=None)
    O.slab(m, 16, 28, -4, 4, 28, 32, under=None)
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
        blk(m, 12, 26, *sym(s, 8, 16), 2, 10, I)
        O.plate(m, 14, 24, *sym(s, 9, 15), mat=Y)
        t = O.laser_head(m, 24, 40, 12 * s, 6, r=2.5, coil="copper")
        m.anchor("muzzle", t, 12 * s)
        O.piston(m, (14, 15.5 * s, 9), (28, 15.5 * s, 8), r=0.8)
    # --- engines ------------------------------------------------------------
    O.slab(m, -50, -42, -14, 14, 1, 27, mat=Y, trim=Y2)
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
    m.polygon([(-52, -13), (26, -13), (32, -10), (32, 10), (26, 13), (-52, 13)], 0, 3.9, I)
    m.polygon([(-51, -12), (24, -12), (30, -9), (30, 9), (24, 12), (-51, 12)], 2, 14.9, Y)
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
            O.container(m, a, b, *sym(s, 13, 26), 3, 13, body=body, seed=k + 5 * s)
        for px in (-48, -32.5, -17.5, -2.5):
            blk(m, px, px + 1, *sym(s, 25, 27), 1, 16, "steel")
            K.v(m, px + 0.5, 26.5 * s, 16, "lamp_amber")
        blk(m, -48, -2, *sym(s, 26, 27), 14, 15, "atlas_green2")
    # --- shoulders, booms and claws ----------------------------------------
    for s in (1, -1):
        O.slab(m, -2, 22, *sym(s, 12, 25), 1, 16)
        O.chamfer(m, 22, 25 * s, 1, s, 4, 0)
        O.plate(m, 1, 12, *sym(s, 15, 22), mat="atlas_green", trim="atlas_green2")
        O.hazard_band(m, 18, 22, *sym(s, 13, 25))
        m.cylinder((15, 19 * s, 16), 3.4, 3, "z", I2)
        m.cylinder((15, 19 * s, 18), 2.2, 1, "z", "steel")
        O.slab(m, 20, 40, *sym(s, 16, 24), 5, 14, mat=I, trim=I2, under=None)
        O.plate(m, 23, 36, *sym(s, 17, 23), mat=Y)
        O.piston(m, (8, 17 * s, 16), (34, 18 * s, 14.5), r=1.2)
        O.piston(m, (8, 23 * s, 15), (34, 22.5 * s, 14.5), r=1.0)
        O.hose(m, [(0, 13.5 * s), (20, 15.5 * s), (40, 15.5 * s)], 14)
        gx, gy = O.claw(m, (41, 20 * s, 10), s, reach=17, spread=9, r=1.6)
        m.anchor("muzzle", gx, gy)
        O.flood(m, 39, 23.5 * s, 14)
    # --- stripping beam projector under the chin ---------------------------
    O.slab(m, 24, 34, -9, 9, 1, 12, mat=I, trim=I2, under=None)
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
    O.slab(m, 6, 30, -8, 8, 12, 25, under=None)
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
    O.slab(m, -56, -48, -14, 14, 1, 18, mat=I, trim=I2)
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
    "vx_ship_prospector": prospector,
    "vx_ship_cutter": cutter,
    "vx_ship_forge": forge,
    "vx_ship_scrapjaw": scrapjaw,
}

SCALE = {"vx_ship_prospector": 0.18, "vx_ship_cutter": 0.18, "vx_ship_forge": 0.45,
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
