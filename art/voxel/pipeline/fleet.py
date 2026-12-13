"""Beltbreaker industrial fleet (concept sheet v02), in the round-1 hull style
(hulls.py): drones, robots and the fleet ships. Run from the repo root:

    python3 art/voxel/pipeline/fleet.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Colour language: white / light-grey armour, gunmetal structure, orange
safety panels, black detail, blue thruster bells, cyan utility glow (the
`tractor` materials), amber lit windows, ember / furnace for hot process.

Manifest anchors (game px, sprite-local):
  engine   one per thruster bell, on the rear face
  muzzle   mining tool tips (units that mine)
  lights   nav lamps: port red, starboard green, white tail
  arm      (robot) the two manipulator-arm mounts, port then starboard
  bays     (carrier) drone launch points
  tractor  collector / tanker utility emitter
  tip      (robot arm) the claw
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
from kit_hulls import blk, rect  # noqa: E402
from kit_fleet import sym  # noqa: E402


# ------------------------------------------------------------ collector


def drone_collector():
    m = V.Model(16, 14, 10)
    # chassis 2, body 6, hoppers 8, collector array 0..4 at the nose
    m.polygon([(-6, -5), (2, -6), (4, -5), (4, 5), (2, 6), (-6, 5)], 0, 1.9, "gunmetal")
    H.armour(m, -6, 3, -4, 4, 1, 6, under=None)
    H.walls(m, -6, 3, lambda xx, z: "orange" if z == 3 else ("gunmetal" if z == 1 else None), only=("white", "white2"))
    # twin ore hoppers on the back
    F.hopper(m, -5, 1, 0, 4, 5, 8, seed=2)
    F.hopper(m, -5, 1, -4, 0, 5, 8, seed=3)
    m.paint_top(rect(m, -5, 1, -0.5, 0.5), "white2")
    H.panel(m, 1, 3, -3, 3, "orange", trim=None)
    K.paint(m, 2.5, 0, "dark")
    # collector array: gunmetal base, flared steel scoop, cyan throat
    blk(m, 3, 6, -4, 4, 0, 4, "gunmetal")
    m.polygon([(4.5, -3), (8, -6.5), (8, 6.5), (4.5, 3)], 0, 3.9, "steel")
    m.polygon([(5.5, -2), (8, -5), (8, 5), (5.5, 2)], 1, 3.9, 0)
    x, y = m.xy()
    lip = (m.heights() == 4) & (x > 4)
    m.paint_top(lip & H.grid_mod(m, "x", 2), "steel2")
    m.paint_top(lip & (x > 7), "orange")
    throat = (m.heights() == 1) & (x > 5)
    m.paint_top(throat, "tractor_dim")
    m.paint_top(throat & (np.abs(y) < 1) & (x < 6.5), "tractor")
    m.anchor("tractor", 7.5, 0)
    # side collector arms with emitter tips
    for s in (1, -1):
        blk(m, -3, 3, *sym(s, 4, 6), 0, 3, "gunmetal2")
        m.paint_top(rect(m, -3, 3, *sym(s, 4, 6)) & H.grid_mod(m, "x", 2), "steel2")
        K.v(m, 2.5, 5.5 * s, 3, "tractor")
    # sensor eye
    K.paint(m, 2.5, 1.5, "lamp_blue")
    K.paint(m, 2.5, -1.5, "engine_dim")
    F.engines(m, -8, [(0, 3, 2.4)], length=2)
    F.nav(m, -1.5, 5.5, -5.5, 0)
    return m


# ------------------------------------------------------------ loader (v0.38)


def drone_loader():
    """Cargo-raid loader drone: a stubby tug with a fork clamp at the nose.
    It flies loose cargo pods back to your hull (godot/src/flight/haul.gd
    draws the pod between the forks)."""
    m = V.Model(18, 14, 8)
    # tug body: white armour over a gunmetal chassis, orange safety panel
    blk(m, -7, 1, -4, 4, 0, 2, "gunmetal")
    H.armour(m, -7, 1, -4, 4, 2, 6, under=None)
    H.panel(m, -5, 0, -2, 2, "orange", trim=None)
    H.hazard_edge(m, -6, -4, -3, 3)
    m.paint_top(rect(m, -1, 1, -0.6, 0.6), "white2")
    K.paint(m, 0.5, 1.5, "lamp_blue")
    K.paint(m, 0.5, -1.5, "engine_dim")
    # fork clamp: two gunmetal arms with steel jaws and cyan clamp pads
    for s in (1, -1):
        blk(m, 1, 8, *sym(s, 4, 6), 0, 3, "gunmetal2")
        m.paint_top(rect(m, 1, 8, *sym(s, 4, 6)) & H.grid_mod(m, "x", 2), "steel2")
        blk(m, 7, 9, *sym(s, 3, 6), 0, 2, "steel")
        K.v(m, 7.5, 3.5 * s, 2, "tractor")
        K.v(m, 4.5, 4.5 * s, 3, "orange")
    # cross brace behind the jaws
    blk(m, 1, 2, -4, 4, 0, 2, "gunmetal")
    # twin thrusters and nav lamps
    F.engines(m, -9, [(2.0, 2, 1.4), (-2.0, 2, 1.4)], length=2)
    F.nav(m, -4.5, 4.5, -4.5, 0)
    m.anchor("tractor", 7.5, 0)
    return m


# ---------------------------------------------------------------- robot


def drone_robot():
    m = V.Model(20, 16, 12)
    # treads 5 (+1 fender), chassis 5, armour 9 (+1 panel), head 8, shoulders 11
    for s in (1, -1):
        F.tread(m, -9, 7, *sym(s, 5, 8), h=5)
    blk(m, -8, 6, -5, 5, 1, 5, "gunmetal")
    H.armour(m, -7, 3, -5, 5, 4, 9, under=None)
    H.panel(m, -6, -1, -3, 3, "orange", seam=[-3.5])
    K.vent(m, -6, -4.5, -1, -3.5, axis="x")
    m.paint_top(rect(m, -1, 3, -0.6, 0.6), "white2")
    H.walls(m, -7, 3, lambda xx, z: "orange" if z == 6 else None, only=("white",))
    # sensor head with a blue visor, amber worklights
    H.armour(m, 3, 8, -3, 3, 3, 8, under=None)
    scr = rect(m, 6, 8, -2, 2)
    K.cut_above(m, scr, 7)
    m.paint_top(scr, "glass")
    K.paint(m, 7.5, 0.5, "lamp_blue")
    K.paint(m, 7.5, -0.5, "engine_dim")
    K.paint(m, 6.5, 1.5, "engine_dim")
    # ripper bumper with steel teeth and floodlights
    blk(m, 7, 9, -4, 4, 0, 3, "gunmetal")
    for py in (-3.5, -1.5, 0.5, 2.5):
        K.v(m, 9.5, py, 0, "steel")
        K.v(m, 9.5, py + 1, 1, "steel2")
    K.v(m, 8.5, 3.5, 3, "lamp_amber")
    K.v(m, 8.5, -3.5, 3, "lamp_amber")
    # shoulder mounts for the manipulator arms (separate sprite)
    for s in (1, -1):
        m.cylinder((1.5, 4.0 * s, 8), 1.9, 2.0, "z", "steel")
        d = F.rr(m, 1.5, 4.0 * s)
        m.paint_top((d < 1.9) & (d > 1.0), "gunmetal2")
        K.paint(m, 1.5, 4.0 * s, "orange")
        m.anchor("arm", 1.5, 4.8 * s)
    # power pack and hop thrusters
    H.armour(m, -10, -6, -4, 4, 2, 9, mat="gunmetal", trim="steel2", under=None)
    H.hazard_edge(m, -9, -7, -3, 3)
    F.engines(m, -10, [(2.2, 4, 1.7), (-2.2, 4, 1.7)], length=2)
    F.nav(m, -8.5, 6.5, -7.5, 0)
    m.parts = {"arm": {"sprite": "vx_drone_robot_arm", "mounts": "arm", "mirror_starboard": True}}
    return m


def drone_robot_arm():
    m = V.Model(16, 6, 8)
    # root joint centred at x = -7 (pivot -10.5 px, as voxel_world.gd expects)
    m.cylinder((-7, 0, 0), 2.4, 7.0, "z", "gunmetal")
    d = F.rr(m, -7, 0)
    m.paint_top((d < 2.4) & (d > 1.4), "steel")
    m.paint_top(d <= 1.4, "orange")
    K.stack(m, -7, 0, "lamp_amber")
    # upper arm: white with orange plate and a piston
    H.armour(m, -6, 1, -1.5, 1.5, 1, 6, under=None, bevel=False)
    m.paint_top(rect(m, -4, 0, -1, 1), "orange")
    F.seg(m, (-5, 2.0, 3.5), (1, 2.0, 4.5), 0.6, "steel")
    F.seg(m, (-5, -2.0, 3.5), (-1, -2.0, 4.5), 0.6, "pipe")
    # elbow and forearm
    m.cylinder((2, 0, 1), 1.9, 5.0, "z", "gunmetal")
    m.paint_top(F.rr(m, 2, 0) < 1.0, "steel")
    blk(m, 3, 6, -1, 1, 2, 5, "orange")
    m.paint_top(rect(m, 3, 6, -1, 1) & H.grid_mod(m, "x", 2), "orange2")
    blk(m, 5, 6, -2, 2, 1, 5, "gunmetal2")
    # claw: two steel fingers curling in, cyan grip pad in the palm
    for s in (1, -1):
        blk(m, 6, 7, *sym(s, 1, 2.5), 2, 5, "steel")
        blk(m, 7, 8, *sym(s, 0.5, 1.5), 2, 4, "gunmetal2")
        K.v(m, 7.5, 1.0 * s, 4, "steel2")
    K.v(m, 6.5, 0, 3, "tractor")
    K.v(m, 6.5, 0, 2, "tractor_dim")
    m.extra = {"pivot": [round(-7.0 * V.VOXEL, 2), 0.0]}
    m.anchor("tip", 8.0, 0)
    return m


# --------------------------------------------------------------- tanker


def tanker():
    m = V.Model(20, 14, 12)
    blk(m, -8, 7, -3, 3, 0, 2, "gunmetal")
    for s in (1, -1):
        blk(m, -8, 3, *sym(s, 3, 6), 0, 3, "gunmetal2")
        m.paint_top(rect(m, -8, 3, *sym(s, 3, 6)) & H.grid_mod(m, "x", 2), "steel2")
        K.line(m, [(-7.5, 5.0 * s), (2.5, 5.0 * s)], 3, "pipe")
        K.line(m, [(-7.5, 4.0 * s), (1.5, 4.0 * s)], 3, "copper")
    F.tank_x(m, -7, 3, 0, 5.0, 4.6, bands=(-6, -2, 2), seed=5)
    x, y = m.xy()
    m.paint_top(rect(m, -5, 1, -1.5, 1.5) & (m.heights() >= 9), "orange")
    K.chevrons(m, -5, -1.5, 1, 1.5, period=1, a="orange", b="orange2")
    # cab
    H.armour(m, 3, 8, -3, 3, 1, 7, under=None)
    scr = rect(m, 6, 8, -2, 2)
    K.cut_above(m, scr, 6)
    m.paint_top(scr, "glass")
    K.paint(m, 7.5, 0.5, "lamp_blue")
    K.paint(m, 6.5, -1.5, "engine_dim")
    H.walls(m, 3, 8, lambda xx, z: "window_dim" if z == 4 and int(np.floor(xx)) % 2 else None)
    # refuelling boom: hinge on the tank, pipe over the cab, nozzle at the nose
    blk(m, -3, 0, -1.5, 1.5, 9, 11, "gunmetal")
    F.seg(m, (-1.5, 0, 10.5), (8.5, 0, 8.0), 0.75, "steel")
    F.seg(m, (1.0, 0, 9.9), (2.0, 0, 9.6), 1.2, "orange")
    F.seg(m, (8.0, 0, 8.1), (9.5, 0, 7.8), 1.2, "gunmetal2")
    K.v(m, 9.5, 0, 8, "tractor")
    K.v(m, 9.5, 0, 7, "tractor_dim")
    m.anchor("tractor", 9.5, 0)
    F.engines(m, -10, [(3.0, 4, 2.4), (-3.0, 4, 2.4)], length=2)
    F.nav(m, -6.5, 5.5, -7.5, 0)
    return m


# --------------------------------------------------------------- shuttle


def shuttle():
    m = V.Model(36, 22, 14)
    # keel 3, hull 8 (nose steps 7 / 5), canopy 9, ring 10, crate 10
    m.polygon([(-15, -5), (6, -5), (14, -2.5), (17, 0), (14, 2.5), (6, 5), (-15, 5)], 0, 2.9, "gunmetal")
    m.polygon([(-14, -4.5), (6, -4.5), (13, -2), (16, 0), (13, 2), (6, 4.5), (-14, 4.5)], 1, 7.9, "white")
    x, y = m.xy()
    K.cut_above(m, x > 11, 7)
    K.cut_above(m, x > 14, 5)
    m.paint_top((x > 13), "orange")
    m.paint_top((x > 11) & (x < 13) & (m.heights() == 7), "white2")
    hull = m.heights() == 8
    K.seam_x(m, [-8.5, -1.5], hull & (np.abs(y) > 2))
    # canopy
    can = rect(m, 4, 11, -2.5, 2.5) & (m.heights() >= 7)
    K.raise_top(m, can, "steel")
    m.paint_top(can, "glass")
    m.paint_top(can & ((np.abs(y) < 0.6) | (np.abs(x - 7.5) < 0.5)), "white2")
    for px, py in ((9.5, 1.5), (9.5, -1.5), (5.5, 1.5)):
        K.paint(m, px, py, "engine_dim")
    K.paint(m, 10.5, 0.5, "lamp_blue")
    # swept wings with orange leading panels and radiator strips
    for s in (1, -1):
        m.polygon([(-14, 4.0 * s), (-1, 4.0 * s), (-9, 10.6 * s), (-15, 10.6 * s)], 1, 3.9, "white")
        x, y = m.xy()
        wing = (y * s > 4.5) & (m.heights() == 4) & (x < 0)
        lead = wing & ~np.roll(wing, -1, 0)
        m.paint_top(lead | np.roll(lead, -1, 0), "orange")
        m.paint_top(wing & (x < -13), "gunmetal2")
        m.paint_top(wing & (np.abs(y * s - 7.5) < 0.5) & (x < -6), "white2")
        H.windows(m, -9, 5, 4.0 * s, step=2, seed=s + 3)
    # docking ring
    F.docking_ring(m, 0.5, 0, r=3.6)
    # cargo pallet held by four clamps
    blk(m, -12, -4, -3, 3, 8, 10, "orange")
    pal = rect(m, -12, -4, -3, 3)
    m.paint_top(H.ring(pal), "orange2")
    m.paint_top(pal & (np.abs(m.xy()[0] + 8) < 0.5), "dark")
    K.paint(m, -10.5, 1.5, "dark")
    K.paint(m, -9.5, 1.5, "dark")
    for cx in (-12, -5):
        for s in (1, -1):
            F.clamp(m, cx, cx + 1, *sym(s, 3, 4), 7, 11)
    H.hull_walls(m, -14, 13, 8, seams=5, lit=5, seed=2)
    F.engines(m, -18, [(2.6, 4.0, 2.6), (-2.6, 4.0, 2.6), (0, 8.0, 2.0)], length=3)
    F.nav(m, -12.5, 9.5, -12.5, 0)
    return m


# ----------------------------------------------------------------- barge


def barge():
    m = V.Model(48, 28, 18)
    # keel 3, spine 9, manifold 11, tanks to 10, bridge 14, mast 17
    m.polygon([(-21, -6), (16, -6), (19, -4), (19, 4), (16, 6), (-21, 6)], 0, 2.9, "gunmetal")
    H.armour(m, -20, 17, -4, 4, 1, 9)
    for s in (1, -1):
        blk(m, -19, 15, *sym(s, 3, 6), 0, 3, "gunmetal2")
        for i, tx in enumerate((-18, -1)):
            F.tank_x(m, tx, tx + 15, 8.5 * s, 5, 4.6, bands=(tx + 1, tx + 7, tx + 12), seed=i * 2 + s + 2)
            # transfer manifold: pipes from tank tops to the spine
            for px in (tx + 4.5, tx + 10.5):
                K.line(m, [(px, 8.0 * s), (px, 3.5 * s)], 9, "pipe")
                K.v(m, px, 5.5 * s, 10, "orange")
    blk(m, -17, 15, -2, 2, 9, 10, "steel")
    m.paint_top(rect(m, -17, 15, -2, 2) & H.grid_mod(m, "x", 2), "steel2")
    K.line(m, [(-16.5, 1.5), (14.5, 1.5)], 10, "copper")
    K.line(m, [(-16.5, -1.5), (14.5, -1.5)], 10, "pipe")
    for vx in (-13.5, -2.5, 8.5):
        K.v(m, vx, 0.5, 10, "orange")
        K.v(m, vx, -0.5, 10, "orange2")
    # bridge tower at the rear
    H.armour(m, -21, -12, -5, 5, 9, 14, under=None)
    H.panel(m, -20, -16, -3, 3, "orange")
    for s in (1, -1):
        H.windows(m, -20, -12, 4.5 * s, seed=8 + s)
    scr = rect(m, -14, -12, -4, 4)
    K.cut_above(m, scr, 13)
    m.paint_top(scr, "glass")
    K.paint(m, -12.5, 2.5, "lamp_blue")
    H.mast(m, -18.5, 0, 14, 3, bars=((1, 2),), mat="white2")
    # mining head: four lasers
    H.armour(m, 16, 21, -11, 11, 0, 8, mat="gunmetal", trim="steel2", under=None)
    H.panel(m, 17, 20, -9, 9, "orange", seam=[18.5])
    K.chevrons(m, 17, -9, 20, 9, period=1, a="orange", b="orange2")
    for (py, pz) in ((3.5, 5.5), (-3.5, 5.5), (8.5, 3), (-8.5, 3)):
        m.cylinder((21, py, pz), 1.5, 2.0, "x", "steel")
        m.cylinder((22, py, pz), 1.9, 0.9, "x", "white2")
        m.cylinder((23, py, pz), 1.0, 1.0, "x", "gunmetal2")
        K.v(m, 23.5, py, int(pz), "laser")
        m.anchor("muzzle", 24, py)
    H.hull_walls(m, -20, 16, 9, seams=4, lit=6, seed=4)
    H.armour(m, -24, -20, -8, 8, 0, 10, mat="white")
    F.engines(m, -24, [(4.5, 4.5, 3.0), (-4.5, 4.5, 3.0), (0, 8.5, 2.4)], length=3)
    F.nav(m, -16.5, 12.5, -22.5, 0)
    return m


# ------------------------------------------------------------- freighter


def freighter():
    m = V.Model(78, 32, 22)
    # spine 0..11, pods 1..8 and 9..16 (+lid), rack gantries to 18, cab 14,
    # roof 16, mast 21
    blk(m, -34, 30, -3, 3, 0, 11, "gunmetal")
    m.paint_top(rect(m, -34, 30, -3, 3), "steel")
    m.paint_top(rect(m, -34, 30, -3, 3) & H.grid_mod(m, "x", 2), "steel2")
    K.line(m, [(-33.5, 0.5), (29.5, 0.5)], 11, "copper")
    K.line(m, [(-33.5, -1.5), (29.5, -1.5)], 11, "pipe")
    racks = (-32, -18, -4, 10, 24)
    for rx in racks:
        blk(m, rx, rx + 2, -14, 14, 0, 17, "gunmetal2")
        r = rect(m, rx, rx + 2, -14, 14)
        m.paint_top(r, "white2")
        m.paint_top(r & H.grid_mod(m, "y", 3), "steel2")
        H.hazard_edge(m, rx, rx + 2, -2, 2)
        for s in (1, -1):
            K.stack(m, rx + 0.5, 13.5 * s, "tractor")
    for i, rx in enumerate(racks[:-1]):
        xc = rx + 8
        for s in (1, -1):
            for t, z0 in enumerate((1, 9)):
                H.cargo_pod(m, xc, 8.0 * s, z0, flip=s > 0, clamp=(t == 1 and (i + (s > 0)) % 2 == 0), seed=i)
    # cab
    H.armour(m, 26, 36, -9, 9, 1, 14)
    x, y = m.xy()
    K.cut_above(m, (x > 33) & (np.abs(y) > 6), 11)
    H.armour(m, 27, 33, -6, 6, 14, 16, under=None)
    scr = rect(m, 33, 36, -6, 6)
    K.cut_above(m, scr, 13)
    m.paint_top(scr, "glass")
    m.paint_top(scr & (np.abs(y) < 0.6), "white2")
    for py in (-4.5, -1.5, 2.5):
        K.paint(m, 34.5, py, "engine_dim")
    K.paint(m, 35.5, 4.5, "lamp_blue")
    for s in (1, -1):
        H.windows(m, 27, 33, 8.5 * s, seed=s + 1)
    H.mast(m, 29.5, 3.5, 16, 5, bars=((2, 1),), mat="white2")
    K.dish(m, 29.5, -3.0, 16, r=1.6)
    # tug interface at the nose: gunmetal collar, hazard face, latch jaws
    H.armour(m, 36, 39, -5, 5, 2, 11, mat="gunmetal", trim="steel2", under=None)
    K.hazard(m, 36.5, -4.5, 38.5, 4.5, period=1)
    m.paint_top(rect(m, 37, 39, -1.5, 1.5), "dark")
    K.stack(m, 37.5, 0, "tractor")
    for s in (1, -1):
        blk(m, 35, 39, *sym(s, 5, 7), 3, 9, "steel")
        K.v(m, 38.5, 6 * s, 9, "lamp_amber")
    H.hull_walls(m, 26, 36, 14, seams=3, lit=10, seed=2)
    # engine block
    H.armour(m, -35, -30, -15, 15, 0, 13, mat="white")
    for s in (1, -1):
        H.panel(m, -34, -31, *sym(s, 3, 13), "orange", seam=[-32.5])
    H.hull_walls(m, -35, -30, 13, seams=2)
    F.engines(m, -39, [(4.0, 5, 3.3), (-4.0, 5, 3.3), (11.0, 5, 3.3), (-11.0, 5, 3.3)], length=3)
    F.nav(m, -32.5, 14.5, -33.5, 0)
    return m


# ---------------------------------------------------------------- hauler


def container(m, x0, x1, y0, y1, z0, z1, body="white", seed=0):
    """Bulk container: armour box, orange (or white) end caps, ribs, dark
    hatches, stencil, amber status lamp."""
    H.armour(m, x0 + 1, x1 - 1, y0, y1, z0, z1, mat=body, trim=body + "2")
    cap = "orange" if body == "white" else "white"
    for ex in (x0, x1 - 1):
        blk(m, ex, ex + 1, y0 + 0.5, y1 - 0.5, z0, z1 + 1, cap)
    x, y = m.xy()
    r = rect(m, x0 + 1, x1 - 1, y0, y1)
    yc = (y0 + y1) / 2
    for k, hy in enumerate((yc - 6.5, yc + 0.5)):
        h = rect(m, x0 + 2, x1 - 2, hy, hy + 6)
        K.raise_top(m, h, "gunmetal")
        m.paint_top(H.ring(h), "dark")
    m.paint_top(r & (np.abs(y - yc - 7.5) < 0.5) & H.grid_mod(m, "x", 2), body + "2")
    rng = np.random.default_rng(seed)
    sx = x0 + 3.5 + rng.integers(0, 2)
    for d in range(3):
        K.paint(m, sx + d, yc + 9.5, "dark")
    K.stack(m, x1 - 2.5, yc - 9.5, "lamp_amber")

    def fn(xx, z):
        c = int(np.floor(xx - x0))
        if z == z1 - 3:
            return cap
        if z == z0 + 1:
            return "gunmetal2"
        if c % 3 == 0:
            return body + "2"
        return None
    H.walls(m, x0, x1, fn, only=(body,))


def hauler():
    m = V.Model(86, 34, 22)
    # spine 2..8, containers 1..14 (+caps 15, hatches 15), cab 13, roof 15
    blk(m, -40, 33, -3, 3, 1, 8, "gunmetal")
    m.paint_top(rect(m, -40, 33, -3, 3), "steel")
    m.paint_top(rect(m, -40, 33, -3, 3) & H.grid_mod(m, "x", 2), "steel2")
    K.line(m, [(-39.5, 2.5), (32.5, 2.5)], 8, "pipe")
    K.line(m, [(-39.5, -2.5), (32.5, -2.5)], 8, "copper")
    bodies = ("white", "orange", "white", "white", "orange")
    for i in range(5):
        x0 = -32 + i * 13
        container(m, x0, x0 + 11, -13, 13, 1, 14, body=bodies[i], seed=i)
        # coupler between containers: hazard collar on the spine
        if i < 4:
            H.hazard_edge(m, x0 + 11, x0 + 13, -3, 3)
            for s in (1, -1):
                blk(m, x0 + 11, x0 + 13, *sym(s, 3, 4), 2, 7, "gunmetal2")
                K.v(m, x0 + 11.5, 3.5 * s, 7, "tractor")
    # cab / tug
    H.armour(m, 31, 41, -9, 9, 1, 13)
    x, y = m.xy()
    K.cut_above(m, (x > 38) & (np.abs(y) > 6), 10)
    K.cut_above(m, (x > 40) & (np.abs(y) > 4), 8)
    H.armour(m, 31, 37, -6, 6, 13, 15, under=None)
    scr = rect(m, 37, 40, -6, 6)
    K.cut_above(m, scr, 12)
    m.paint_top(scr & (m.heights() == 12), "glass")
    m.paint_top(scr & (np.abs(y) < 0.6), "white2")
    for py in (-4.5, -1.5, 2.5, 4.5):
        K.paint(m, 38.5, py, "engine_dim")
    K.paint(m, 39.5, 0.5, "lamp_blue")
    m.paint_top(rect(m, 40, 41, -4, 4), "orange")
    for s in (1, -1):
        H.windows(m, 32, 37, 8.5 * s, seed=s + 6)
        H.panel(m, 32, 36, *sym(s, 1, 5), "orange")
    blk(m, 41, 43, -4, 4, 0, 4, "gunmetal")
    for py in (-3.5, 3.5):
        K.v(m, 42.5, py, 3, "lamp_amber")
    H.mast(m, 33.5, 0, 15, 5, bars=((2, 2),), mat="white2")
    H.hull_walls(m, 31, 41, 13, seams=3, lit=9, seed=7)
    # engine block
    H.armour(m, -39, -32, -14, 14, 0, 13, mat="white")
    for s in (1, -1):
        H.panel(m, -38, -33, *sym(s, 3, 12), "orange", seam=[-35.5])
        H.hazard_edge(m, -39, -37, *sym(s, 12, 14))
    H.hull_walls(m, -39, -32, 13, seams=3)
    F.engines(m, -43, [(4.0, 5, 3.3), (-4.0, 5, 3.3), (11.0, 5, 3.0), (-11.0, 5, 3.0)], length=3)
    F.nav(m, -35.5, 13.5, -36.5, 0)
    return m


# -------------------------------------------------------------- refinery


def refinery():
    m = V.Model(74, 36, 24)
    # keel 3, hull 10, side modules 8, process deck 13, stacks to 23,
    # bridge 15, mast 20
    m.polygon([(-33, -11), (28, -11), (34, -6), (34, 6), (28, 11), (-33, 11)], 0, 2.9, "gunmetal")
    m.polygon([(-32, -10), (27, -10), (32, -5), (32, 5), (27, 10), (-32, 10)], 1, 9.9, "white")
    x, y = m.xy()
    hull = m.heights() == 10
    K.seam_x(m, [-24.5, -12.5, 13.5, 20.5], hull & (np.abs(y) > 7))
    # processing modules on the flanks: gunmetal boxes, orange caps, ember slats
    for s in (1, -1):
        for i, (mx0, mx1) in enumerate(((-26, -15), (-13, -2), (0, 11))):
            H.armour(m, mx0, mx1, *sym(s, 10, 17), 0, 8, mat="gunmetal", trim="steel2", under=None)
            H.panel(m, mx0 + 1, mx0 + 4, *sym(s, 11, 16), "orange")
            K.vent(m, mx0 + 5, sym(s, 11.5, 15.5)[0], mx1 - 1.5, sym(s, 11.5, 15.5)[1], slat="gunmetal2", gap="ember", axis="x")
            K.stack(m, mx1 - 1.5, 16.5 * s, "lamp_amber" if i != 1 else "window")
        H.windows(m, -30, 26, 9.5 * s, step=3, seed=s + 9)
    # central processing deck: grated furnace with molten glow
    H.armour(m, -28, 12, -8, 8, 10, 13, mat="gunmetal", trim="steel2", under=None)
    for gx0 in (-26, -10):
        g = rect(m, gx0, gx0 + 10, -3, 3)
        K.cut_above(m, g, 12)
        m.paint_top(g, "dark")
        m.paint_top(g & H.grid_mod(m, "x", 2) & (np.abs(y) < 2), "ember")
        m.paint_top(g & H.grid_mod(m, "x", 4) & (np.abs(y) < 1), "furnace")
        m.paint_top(g & H.grid_mod(m, "y", 2), "gunmetal2")
    K.line(m, [(-27.5, 6.5), (11.5, 6.5)], 13, "pipe")
    K.line(m, [(-27.5, -6.5), (11.5, -6.5)], 13, "copper")
    # refinery stacks
    for (sx_, sy_, r, h) in ((-19, 5, 2.4, 11), (-19, -5, 2.4, 9), (-2, 4.5, 2.8, 10),
                             (-2, -4.5, 2.0, 8), (6, 0, 1.8, 7), (-30, 0, 1.6, 6)):
        F.chimney(m, sx_, sy_, 13 if sx_ > -29 else 10, h, r=r, lamp=h >= 10)
    # distillation column with a glowing sight strip
    m.cylinder((9, 5, 13), 1.6, 6, "z", "white")
    m.cylinder((9, 5, 19), 1.0, 1, "z", "steel")
    K.v(m, 9, 5, 20, "lamp_amber")
    # bridge
    H.armour(m, 18, 29, -6, 6, 10, 15, under=None)
    scr = rect(m, 25, 29, -5, 5)
    K.cut_above(m, scr, 14)
    K.cut_above(m, rect(m, 27, 29, -5, 5), 13)
    m.paint_top(scr, "glass")
    m.paint_top(scr & ((np.abs(y) < 0.6) | (np.abs(x - 26.5) < 0.5)), "white2")
    for px, py in ((28.5, 2.5), (28.5, -1.5), (25.5, 3.5), (27.5, 0.5)):
        K.paint(m, px, py, "engine_dim")
    K.paint(m, 28.5, -3.5, "lamp_blue")
    H.mast(m, 20.5, 3.5, 15, 5, bars=((2, 2),), mat="white2")
    K.dish(m, 20.5, -3.0, 15, r=1.6)
    H.panel(m, 12, 18, -5, 5, "orange", seam=[15.5])
    # ore intake at the nose: steel jaws, ember throat
    blk(m, 32, 36, -5, 5, 0, 6, "steel")
    blk(m, 33, 36, -3, 3, 1, 6, "dark")
    K.cut_above(m, rect(m, 33, 37, -3, 3), 2)
    m.paint_top(rect(m, 33, 37, -3, 3), "ember")
    m.paint_top(rect(m, 34, 37, -1, 1), "furnace")
    m.anchor("muzzle", 36, 0)
    H.hull_walls(m, -32, 30, 10, seams=6, lit=7, seed=3)
    H.walls(m, -32, 18, lambda xx, z: "ember" if z == 4 and int(np.floor(xx)) % 4 == 0 else None, only=("gunmetal2", "gunmetal"))
    # engine block
    H.armour(m, -34, -29, -12, 12, 0, 12, mat="white")
    for s in (1, -1):
        H.panel(m, -33, -30, *sym(s, 3, 11), "orange")
    F.engines(m, -37, [(4.5, 5, 3.2), (-4.5, 5, 3.2), (11.0, 4, 2.8), (-11.0, 4, 2.8)], length=2)
    F.nav(m, -31.5, 11.5, -31.5, 0)
    return m


# --------------------------------------------------------------- crusher


def crusher():
    m = V.Model(74, 40, 24)
    # keel 3, hull 12, sponsons 9, drum centred z 11 r 10, bridge 17
    m.polygon([(-32, -13), (16, -13), (20, -10), (20, 10), (16, 13), (-32, 13)], 0, 2.9, "gunmetal")
    H.armour(m, -31, 14, -12, 12, 1, 12)
    x, y = m.xy()
    hull = m.heights() == 12
    K.seam_x(m, [-23.5, -9.5, 4.5], hull & (np.abs(y) > 8))
    # side crusher sponsons: gunmetal housings with ember-lit jaw crushers
    for s in (1, -1):
        H.armour(m, -26, 12, *sym(s, 12, 19), 0, 9, mat="gunmetal", trim="steel2", under=None)
        for cx0 in (-24, -10, 2):
            H.panel(m, cx0, cx0 + 3, *sym(s, 13, 18), "orange")
            jaw = rect(m, cx0 + 4, cx0 + 9, *sym(s, 13.5, 17.5))
            K.cut_above(m, jaw, 7)
            m.paint_top(jaw, "dark")
            m.paint_top(jaw & H.grid_mod(m, "x", 2), "steel2")
            m.paint_top(jaw & H.grid_mod(m, "x", 2, 1) & (np.abs(m.xy()[1] - 15.5 * s) < 1), "ember")
        H.windows(m, -28, 10, 11.5 * s, step=3, seed=s + 2)
        H.hazard_edge(m, 10, 12, *sym(s, 12, 19))
    # conveyor from the intake back to the processor
    belt = rect(m, -6, 14, -2.5, 2.5)
    K.cut_above(m, belt, 11)
    m.paint_top(belt, "dark")
    rng = np.random.default_rng(4)
    for k in range(-6, 14):
        for j in (-1.5, -0.5, 0.5, 1.5):
            if rng.random() < 0.5:
                K.paint(m, k + 0.5, j, "ore_grey" if rng.random() < 0.6 else "rock4")
    m.paint_top(belt & (np.abs(y) > 1.6), "steel2")
    for s in (1, -1):
        H.panel(m, -4, 13, *sym(s, 4, 10), "orange", seam=[4.5])
        ya, yb = sym(s, 3, 11)
        K.rivets(m, -4, ya, 13, yb, "white2", step=2)
        H.panel(m, -29, -25, *sym(s, 7, 11), "orange")
    K.greebles(m, rect(m, -24, -6, -11, -8) | rect(m, -24, -6, 8, 11), ["white2", "steel", "gunmetal"], 0.35, seed=6)
    # processing block with ember vents and stacks
    H.armour(m, -24, -6, -8, 8, 12, 16, mat="gunmetal", trim="steel2", under=None)
    K.vent(m, -22, -6, -9, 6, slat="gunmetal2", gap="ember", axis="x")
    H.panel(m, -9, -7, -7, 7, "orange")
    F.chimney(m, -20, 0, 16, 5, r=1.8)
    F.chimney(m, -14, 0, 16, 4, r=1.4)
    # bridge
    H.armour(m, -31, -25, -6, 6, 12, 17, under=None)
    scr = rect(m, -27, -25, -5, 5)
    K.cut_above(m, scr, 16)
    m.paint_top(scr, "glass")
    K.paint(m, -25.5, 2.5, "lamp_blue")
    K.paint(m, -25.5, -1.5, "engine_dim")
    H.mast(m, -29.5, 3.0, 17, 4, bars=((2, 1),), mat="white2")
    # crusher intake: wide steel hopper behind the drum, toothed lips
    blk(m, 14, 22, -14, 14, 0, 9, "steel")
    it = rect(m, 15, 22, -10, 10)
    K.cut_above(m, it, 3)
    m.paint_top(it, "dark")
    m.paint_top(it & H.grid_mod(m, "y", 3), "ember")
    m.paint_top(it & H.grid_mod(m, "y", 3) & H.grid_mod(m, "x", 2), "furnace")
    m.paint_top(rect(m, 14, 22, -14, 14) & ~it & H.grid_mod(m, "x", 2), "steel2")
    # drum yoke arms with orange caps
    for s in (1, -1):
        H.armour(m, 18, 30, *sym(s, 13, 17), 0, 18, mat="white")
        H.panel(m, 19, 27, *sym(s, 14, 16), "orange", seam=[23.5])
        H.hazard_edge(m, 27, 30, *sym(s, 13, 17))
        m.cylinder((24, 12.5 * s, 11), 2.4, 1.0 if s > 0 else 1.0, "y", "gunmetal")
        K.v(m, 29.5, 16.5 * s, 18, "lamp_amber")
    tip = F.cutter_drum(m, 21, 31, 0, 11, 9.6, ring_step=3, teeth=1.4)
    m.anchor("muzzle", tip, 0)
    for py in (6, -6):
        m.anchor("muzzle", 32, py)
    H.hull_walls(m, -31, 14, 12, seams=5, lit=8, seed=5)
    H.armour(m, -34, -29, -12, 12, 0, 13, mat="white")
    for s in (1, -1):
        H.panel(m, -33, -30, *sym(s, 2, 11), "orange")
    F.engines(m, -37, [(4.0, 5, 3.3), (-4.0, 5, 3.3), (10.0, 5, 2.6), (-10.0, 5, 2.6)], length=2)
    F.nav(m, -24.5, 18.5, -32.5, 0)
    return m


# --------------------------------------------------------------- carrier


def carrier():
    m = V.Model(104, 44, 24)
    # tier 1: side launch decks 5; hull 11 with recessed bays to 7;
    # tier 2: flight deck 13; tier 3: command island 19, mast 23
    m.polygon([(-46, -12), (40, -12), (48, -6), (48, 6), (40, 12), (-46, 12)], 0, 2.9, "gunmetal")
    m.polygon([(-45, -11), (39, -11), (46, -5), (46, 5), (39, 11), (-45, 11)], 1, 10.9, "white")
    x, y = m.xy()
    K.cut_above(m, x > 41, 9)
    m.paint_top(x > 41, "orange")
    K.chevrons(m, 42, -4, 46, 4, period=1, a="orange", b="orange2")
    # tier 1 side decks with launch lanes
    for s in (1, -1):
        F.launch_deck(m, -30, 36, *sym(s, 11, 20), 5, lamp_side=-s, step=4)
        for k, lx in enumerate((-22, -6, 10, 26)):
            F.mini_drone(m, lx, 15.5 * s, 5)
        blk(m, -32, -30, *sym(s, 11, 20), 0, 7, "gunmetal2")
        H.hazard_edge(m, -32, -30, *sym(s, 11, 20))
        # outer bulwark: white armour rail, orange panels, blue deck lamps
        H.armour(m, -32, 30, *sym(s, 20, 22), 0, 8, under=None, bevel=False)
        for bx in range(-30, 28, 8):
            H.panel(m, bx, bx + 5, *sym(s, 20, 22), "orange", trim=None)
            K.paint(m, bx + 6.5, 21 * s, "lamp_blue")
        H.walls(m, -32, 30, lambda xx, z: "orange" if z == 4 else ("gunmetal2" if z == 1 else None), only=("white",), sides=(s,))
        m.anchor("bays", 36, 15.5 * s)
    # hangar mouths in the hull walls above the side decks (lit blue)
    def hangar(xx, z):
        c = int(np.floor(xx))
        if 6 <= z <= 9 and (c % 16) in range(2, 12):
            return "engine_dim" if z in (7, 8) and c % 2 else "dark"
        if z == 10 and (c % 16) in range(2, 12):
            return "hazard" if c % 2 else "hazard_k"
        return None
    H.walls(m, -28, 34, hangar, only=("white",))
    # tier 2: flight deck on the hull with a runway and recessed bays
    for s in (1, -1):
        H.panel(m, -30, 36, *sym(s, 8, 10.5), "orange", seam=[-14.5, 0.5, 14.5, 28.5])
    blk(m, -38, 40, -8, 8, 11, 13, "gunmetal")
    fd = rect(m, -38, 40, -8, 8)
    m.paint_top(fd, "deck")
    m.paint_top(fd & H.grid_mod(m, "x", 4), "deck2")
    m.paint_top(fd & (np.abs(y) < 0.6) & ~H.grid_mod(m, "x", 3), "white2")
    m.paint_top(fd & (np.abs(np.abs(y) - 7.5) < 0.5), "white2")
    for k in np.arange(-37.5, 39, 3):
        K.paint(m, k, 7.5, "lamp_blue" if int(k) % 2 else "engine_dim")
        K.paint(m, k, -7.5, "lamp_blue" if int(k) % 2 else "engine_dim")
    K.chevrons(m, 37, -7, 40, 7, period=1)
    for i, bx in enumerate((-30, -17, 10, 23)):
        for s in (1, -1):
            F.drone_bay(m, bx, bx + 10, *sym(s, 1, 6.5), 8)
            m.anchor("bays", bx + 9, 3.75 * s)
    # mid-ship tier: white control block over the bays
    H.armour(m, -5, 7, -6, 6, 13, 16, under=None)
    H.panel(m, -4, 2, -4, 4, "orange", seam=[-1.5])
    H.windows(m, -4, 6, 5.5, seed=3)
    H.windows(m, -4, 6, -5.5, seed=5)
    K.paint(m, 6.5, 0.5, "lamp_blue")
    H.hull_walls(m, -5, 7, 16, seams=3, lit=14, seed=11)
    # tier 3: command island and sensor mast
    H.armour(m, -44, -32, -8, 8, 11, 19, under=None)
    H.panel(m, -42, -36, -6, 6, "orange", seam=[-39.5])
    scr = rect(m, -35, -32, -6, 6)
    K.cut_above(m, scr, 18)
    m.paint_top(scr, "glass")
    m.paint_top(scr & (np.abs(y) < 0.6), "white2")
    for py in (-4.5, -1.5, 2.5):
        K.paint(m, -32.5, py, "engine_dim")
    K.paint(m, -32.5, 4.5, "lamp_blue")
    H.mast(m, -40.5, 3.5, 19, 4, bars=((2, 2),), mat="white2")
    K.dish(m, -40.5, -3.5, 19, r=1.8)
    H.hull_walls(m, -44, -32, 19, seams=3, lit=16, seed=4)
    H.hull_walls(m, -45, 46, 11, seams=8, lit=None, seed=1)
    # engine block
    H.armour(m, -48, -44, -21, 21, 0, 13, mat="white")
    for s in (1, -1):
        H.panel(m, -47, -45, *sym(s, 2, 20), "orange")
    F.engines(m, -52, [(4.0, 6, 3.3), (-4.0, 6, 3.3), (11.5, 5, 3.0), (-11.5, 5, 3.0),
                       (18.0, 4, 2.6), (-18.0, 4, 2.6)], length=2)
    F.nav(m, -46.5, 20.5, -46.5, 0)
    return m


# ------------------------------------------------------------- excavator


def excavator():
    m = V.Model(116, 52, 36)
    # tracks 0..7, chassis 6..11, hull 11..21, machinery house 21..27,
    # beam towers to 33, bucket wheel centred z 17, R 15
    for s in (1, -1):
        for (tx0, tx1) in ((-46, -22), (-12, 14)):
            F.tread(m, tx0, tx1, *sym(s, 9, 16), h=7)
    blk(m, -48, 28, -14, 14, 6, 11, "gunmetal")
    m.paint_top(rect(m, -48, 28, -14, 14) & H.grid_mod(m, "x", 3), "steel2")
    H.armour(m, -46, 24, -13, 13, 10, 21)
    x, y = m.xy()
    hull = m.heights() == 21
    K.seam_x(m, [-34.5, -20.5, 9.5], hull & (np.abs(y) > 9))
    for s in (1, -1):
        H.panel(m, -44, -30, *sym(s, 9, 12), "orange", seam=[-37.5])
        H.panel(m, 2, 22, *sym(s, 9, 12), "orange", seam=[12.5])
        H.hazard_edge(m, 20, 24, *sym(s, 9, 13))
        H.windows(m, -28, 0, 12.5 * s, step=2, seed=s + 1)
    # machinery house with lit band and roof vents
    H.armour(m, -42, -2, -9, 9, 21, 27, under=None)
    K.vent(m, -40, -6, -30, 6, axis="x")
    H.panel(m, -27, -16, -7, 7, "orange", seam=[-21.5])
    m.paint_top(rect(m, -14, -3, -2, 2), "dark")
    H.hull_walls(m, -42, -2, 27, seams=4, lit=24, seed=8)
    # cab: forward-left with a wide glass front
    H.armour(m, 10, 22, -8, 8, 21, 26, under=None)
    scr = rect(m, 18, 22, -7, 7)
    K.cut_above(m, scr, 25)
    m.paint_top(scr, "glass")
    m.paint_top(scr & ((np.abs(y) < 0.6) | (np.abs(np.abs(y) - 4) < 0.5)), "white2")
    for px, py in ((21.5, 5.5), (21.5, 1.5), (21.5, -2.5), (19.5, -5.5), (19.5, 3.5)):
        K.paint(m, px, py, "engine_dim")
    K.paint(m, 21.5, -5.5, "lamp_blue")
    H.mast(m, 12.5, 5.0, 26, 5, bars=((2, 2),), mat="white2")
    K.dish(m, 14.5, -4.5, 26, r=2.0)
    # beam array towers and their tubes to the wheel
    for s in (1, -1):
        H.armour(m, -10, -2, *sym(s, 3, 9), 21, 31, mat="gunmetal", trim="steel2", under=None)
        H.panel(m, -9, -3, *sym(s, 4, 8), "orange")
        K.stack(m, -8.5, 7.5 * s, "lamp_amber")
        F.beam(m, (-4, 6.0 * s, 30), (27, 6.0 * s, 25), r=2.2, collars=6)
    # boom: twin struts from the hull to the wheel hub
    for s in (1, -1):
        F.seg(m, (22, 6 * s, 14), (40, 3 * s, 16), 2.2, "gunmetal")
        F.seg(m, (22, 6 * s, 17), (40, 3 * s, 18), 1.2, "orange")
        F.seg(m, (24, 6 * s, 10), (38, 3 * s, 13), 1.0, "steel")
    blk(m, 22, 27, -8, 8, 6, 16, "gunmetal")
    H.hazard_edge(m, 22, 27, -8, 8)
    # bucket wheel at the nose
    F.bucket_wheel(m, (41, 0, 15), 19.0, tilt_deg=38.0, thick=5, nb=18)
    m.anchor("muzzle", 57, 0)
    m.anchor("muzzle", 45, 21)
    m.anchor("muzzle", 45, -21)
    # surface anchors (x6): legs splayed to orange foot pads
    for s in (1, -1):
        for ax in (-38, -16, 8):
            F.seg(m, (ax, 12.5 * s, 12), (ax + 2, 22.5 * s, 2), 1.4, "gunmetal")
            F.seg(m, (ax + 1, 12.5 * s, 15), (ax + 2, 20 * s, 4), 0.8, "steel")
            blk(m, ax - 1, ax + 5, *sym(s, 20, 25), 0, 3, "gunmetal2")
            H.panel(m, ax, ax + 4, *sym(s, 21, 24), "orange", trim=None)
            K.paint(m, ax + 2.5, 22.5 * s, "hazard_k")
            K.paint(m, ax + 1.5, 22.5 * s, "hazard")
    # engine block
    H.armour(m, -54, -46, -16, 16, 4, 20, mat="white")
    for s in (1, -1):
        H.panel(m, -53, -47, *sym(s, 3, 15), "orange", seam=[-50.5])
    H.hull_walls(m, -46, 24, 21, seams=7, lit=17, seed=9)
    F.engines(m, -58, [(5.0, 12, 3.6), (-5.0, 12, 3.6), (12.5, 11, 3.0), (-12.5, 11, 3.0)], length=3)
    F.nav(m, -50.5, 15.5, -50.5, 0)
    return m


# ------------------------------------------------------------- deeprobot


def deeprobot():
    m = V.Model(26, 16, 24)
    # treads 5, body 10, head 13, derrick 3..20, motor head 22
    for s in (1, -1):
        F.tread(m, -12, 8, *sym(s, 5, 8), h=5)
    blk(m, -11, 6, -5, 5, 1, 5, "gunmetal")
    H.armour(m, -11, 3, -5, 5, 4, 10, under=None)
    H.panel(m, -10, -4, -3, 3, "orange", seam=[-7.5])
    K.vent(m, -3, -4, 2, -2, axis="x")
    H.walls(m, -11, 3, lambda xx, z: "orange" if z == 7 else None, only=("white",))
    # sensor head
    H.armour(m, -3, 2, 0, 4, 10, 13, under=None)
    K.paint(m, 1.5, 2.5, "lamp_blue")
    K.paint(m, 1.5, 1.5, "engine_dim")
    # drill derrick at the front: lattice frame, auger, motor head
    blk(m, 2, 12, -5, 5, 0, 4, "gunmetal")
    H.hazard_edge(m, 10, 12, -5, 5)
    # mast behind the drill: lattice of two-by-two posts, orange crown
    F.lattice_tower(m, 3.5, 0, 4, 19, w0=2.2, w1=1.6, step=3)
    # big auger with its motor head on a cross arm
    F.auger(m, 8.5, 0, 2, 18, r=2.8)
    blk(m, 3, 9, -1, 1, 17, 19, "gunmetal")
    m.cylinder((8.5, 0, 17), 2.6, 3.0, "z", "white")
    m.cylinder((8.5, 0, 18), 2.9, 0.9, "z", "orange")
    d = F.rr(m, 8.5, 0)
    m.paint_top((d < 2.6) & (d > 1.6), "white2")
    m.paint_top(d <= 1.6, "gunmetal2")
    m.paint_top(d <= 0.8, "ember")
    for s in (1, -1):
        F.seg(m, (4.5, 2.5 * s, 5), (7.5, 2.5 * s, 16), 0.6, "steel")
    m.anchor("muzzle", 8.5, 0)
    # power pack and thrusters
    H.armour(m, -13, -10, -4, 4, 2, 9, mat="gunmetal", trim="steel2", under=None)
    F.engines(m, -13, [(2.2, 4, 1.7), (-2.2, 4, 1.7)], length=1)
    F.nav(m, -10.5, 6.5, -11.5, 0)
    return m


# ----------------------------------------------------------------- titan


def titan():
    m = V.Model(38, 22, 22)
    # treads 6, lower hull 7, process core 13, hopper 16, stacks 20, cab 14
    for s in (1, -1):
        F.tread(m, -17, 13, *sym(s, 7, 11), h=6)
    blk(m, -16, 13, -7, 7, 1, 7, "gunmetal")
    H.armour(m, -15, 6, -7, 7, 6, 13)
    F.hopper(m, -13, -3, -5, 5, 12, 16, seed=5)
    # processing unit: grill with ember glow, two stacks
    H.armour(m, -3, 5, -5, 5, 12, 15, mat="gunmetal", trim="steel2", under=None)
    g = rect(m, -2, 4, -2, 2)
    K.cut_above(m, g, 14)
    m.paint_top(g, "dark")
    m.paint_top(g & H.grid_mod(m, "x", 2), "ember")
    m.paint_top(g & H.grid_mod(m, "x", 2) & (np.abs(m.xy()[1]) < 1), "furnace")
    F.chimney(m, 0, 3.5, 15, 5, r=1.3)
    F.chimney(m, 0, -3.5, 15, 4, r=1.3)
    for s in (1, -1):
        H.windows(m, -14, 5, 6.5 * s, step=2, seed=s + 2)
    H.walls(m, -15, 6, lambda xx, z: "orange" if z in (9, 10) else None, only=("white",))
    # cab head
    H.armour(m, 6, 13, -4, 4, 7, 14, under=None)
    scr = rect(m, 10, 13, -3, 3)
    K.cut_above(m, scr, 13)
    m.paint_top(scr, "glass")
    K.paint(m, 12.5, 1.5, "lamp_blue")
    K.paint(m, 12.5, -1.5, "lamp_blue")
    K.paint(m, 11.5, 0.5, "engine_dim")
    H.panel(m, 6, 9, -3, 3, "orange")
    # crusher arms: orange-plated gunmetal booms with toothed steel jaws
    for s in (1, -1):
        blk(m, 10, 17, *sym(s, 4, 8), 2, 8, "gunmetal")
        H.armour(m, 11, 16, *sym(s, 4.5, 7.5), 6, 9, mat="orange", trim="orange2", under=None)
        blk(m, 16, 19, *sym(s, 3, 7), 1, 6, "steel")
        for k, tz in enumerate((1, 3)):
            for ty in (3.5, 5.5):
                K.v(m, 18.5, ty * s, tz + (1 if ty > 4 else 0), "steel2")
        K.v(m, 18.5, 4.5 * s, 5, "laser")
        m.anchor("muzzle", 19, 4.5 * s)
    blk(m, 13, 18, -3, 3, 0, 3, "dark")
    m.paint_top(rect(m, 13, 18, -2, 2), "ember")
    m.paint_top(rect(m, 15, 18, -1, 1), "furnace")
    H.armour(m, -19, -15, -5, 5, 2, 11, mat="gunmetal", trim="steel2", under=None)
    F.engines(m, -19, [(2.6, 5, 2.2), (-2.6, 5, 2.2)], length=1)
    F.nav(m, -14.5, 9.5, -16.5, 0)
    return m


# -------------------------------------------------------------- platform


def platform():
    m = V.Model(110, 70, 36)
    # legs 0..10, deck 8..11, pads 11..13, habitat 11..22, rigs 11..34
    oct_ = [(-50, -24), (-40, -33), (44, -33), (52, -24), (52, 24), (44, 33), (-40, 33), (-50, 24)]
    m.polygon(oct_, 8, 10.9, "gunmetal")
    x, y = m.xy()
    deck = m.heights() == 11
    m.paint_top(deck, "deck")
    m.paint_top(deck & (H.grid_mod(m, "x", 6) | H.grid_mod(m, "y", 6)), "deck2")
    edge = deck & ~(np.roll(deck, 1, 0) & np.roll(deck, -1, 0) & np.roll(deck, 1, 1) & np.roll(deck, -1, 1))
    edge2 = deck & ~edge & ~(np.roll(deck & ~edge, 1, 0) & np.roll(deck & ~edge, -1, 0) & np.roll(deck & ~edge, 1, 1) & np.roll(deck & ~edge, -1, 1))
    hz = np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 4) < 2
    m.paint_top((edge | edge2) & hz, "hazard")
    m.paint_top((edge | edge2) & ~hz, "hazard_k")
    # girder skirt below the deck
    def skirt(xx, z):
        c = int(np.floor(xx))
        if z == 8:
            return "steel2"
        return "steel" if c % 4 == 0 else None
    H.walls(m, -52, 54, skirt, only=("gunmetal",))
    # legs / surface anchors at the corners and mid-sides
    for (lx, ly) in ((-42, 26), (-42, -26), (40, 26), (40, -26), (0, 30), (0, -30)):
        m.cylinder((lx, ly, 0), 3.2, 10.0, "z", "white")
        for k in (2, 6):
            m.cylinder((lx, ly, k), 3.7, 0.9, "z", "orange")
        m.cylinder((lx, ly, 0), 4.4, 1.0, "z", "gunmetal2")
    # habitat / control block with bridge glass and lit windows
    H.armour(m, -48, -32, -14, 14, 11, 21)
    H.armour(m, -46, -36, -9, 9, 21, 24, under=None)
    scr = rect(m, -36, -32, -12, 12)
    K.cut_above(m, scr, 20)
    m.paint_top(scr, "glass")
    m.paint_top(scr & ((np.abs(y) < 0.6) | (np.abs(np.abs(y) - 6) < 0.5)), "white2")
    for py in (-10.5, -7.5, -3.5, 2.5, 4.5, 9.5):
        K.paint(m, -33.5, py, "engine_dim")
    K.paint(m, -32.5, 0.5, "lamp_blue")
    for s in (1, -1):
        H.windows(m, -47, -37, 13.5 * s, seed=s + 4)
        H.panel(m, -46, -40, *sym(s, 10, 13), "orange")
    H.panel(m, -45, -38, -6, 6, "orange", seam=[-41.5])
    H.mast(m, -42.5, 0, 24, 7, bars=((2, 3), (5, 2)), mat="white2")
    K.dish(m, -38.5, 6.0, 24, r=2.2)
    K.dish(m, -38.5, -6.0, 24, r=1.6)
    H.hull_walls(m, -48, -32, 21, seams=4, lit=16, seed=2)
    # landing pads
    for s in (1, -1):
        F.landing_pad(m, -22, 21 * s, 9.5, 11, 13)
    # drill rigs: drill floor, lattice derrick, moonpool glow
    rigs = ((6, 20), (6, -20), (34, 0))
    for (rx, ry) in rigs:
        H.armour(m, rx - 7, rx + 7, ry - 7, ry + 7, 11, 14, mat="white")
        H.hazard_edge(m, rx - 7, rx + 7, ry - 7, ry - 5)
        H.panel(m, rx - 6, rx - 3, ry + 2, ry + 6, "orange")
        F.lattice_tower(m, rx, ry, 14, 32, w0=4.5, w1=2.0, step=4)
        d = F.rr(m, rx, ry)
        F.auger(m, rx, ry, 0, 30, r=1.6)
        m.anchor("muzzle", rx, ry)
        m.paint_top((d < 3.4) & (d > 2.2) & (m.heights() == 14), "furnace")
        m.paint_top((d < 3.4) & (d > 2.2) & (m.heights() == 14) & H.grid_mod(m, "x", 2), "ember")
        K.v(m, rx + 5.5, ry + 5.5, 14, "lamp_amber")
    # processing module and storage silos
    H.armour(m, -8, 14, -8, 8, 11, 18, mat="gunmetal", trim="steel2", under=None)
    K.vent(m, -6, -6, 4, 6, slat="gunmetal2", gap="ember", axis="x")
    H.panel(m, 6, 12, -6, 6, "orange", seam=[9.5])
    F.chimney(m, 9, 3, 18, 6, r=1.6)
    F.chimney(m, 9, -3, 18, 4, r=1.4)
    for (sx_, sy_) in ((26, 24), (34, 24), (26, -24), (34, -24)):
        F.silo(m, sx_, sy_, 11, 10, r=3.4)
    for (sx_, sy_) in ((46, 12), (46, -12)):
        F.silo(m, sx_, sy_, 11, 7, r=3.0, body="orange", band="white")
    # crane: tower and jib over the pads
    m.cylinder((-14, 0, 11), 1.8, 14, "z", "white")
    for k in range(13, 25, 3):
        m.cylinder((-14, 0, k), 2.2, 0.9, "z", "orange")
    F.seg(m, (-14, 0, 25.5), (-26, 15, 26.5), 1.0, "orange")
    F.seg(m, (-14, 0, 25.5), (-8, -6, 25.5), 1.2, "gunmetal")
    K.v(m, -26, 15, 27, "lamp_amber")
    # pipe runs on the deck
    K.line(m, [(-31.5, 3.5), (-8.5, 3.5)], 11, "pipe")
    K.line(m, [(14.5, 0.5), (26.5, 0.5)], 11, "pipe")
    K.line(m, [(14.5, -1.5), (26.5, -1.5)], 11, "copper")
    K.line(m, [(6.5, 8.5), (6.5, 12.5)], 11, "pipe")
    K.line(m, [(6.5, -8.5), (6.5, -12.5)], 11, "pipe")
    K.line(m, [(30, 4), (30, 20)], 11, "copper")
    K.line(m, [(30, -4), (30, -20)], 11, "copper")
    K.greebles(m, rect(m, 14, 26, -10, 10) & (m.heights() == 11), ["steel", "gunmetal2", "orange2", "white2"], 0.15, seed=3)
    # cargo pods and painted walkways on the open deck
    for s in (1, -1):
        H.cargo_pod(m, 20, 14 * s, 11, flip=s > 0, seed=4 + s)
        H.cargo_pod(m, -4, 24 * s, 11, flip=s > 0, clamp=False, seed=6 + s)
    x, y = m.xy()
    walk = (m.heights() == 11) & ((np.abs(np.abs(y) - 9.5) < 0.5) | (np.abs(x - 45.5) < 0.5) | (np.abs(x + 9.5) < 0.5))
    m.paint_top(walk & ~H.grid_mod(m, "x", 3) & ~H.grid_mod(m, "y", 3), "white2")
    # station-keeping thrusters
    for s in (1, -1):
        blk(m, -52, -46, *sym(s, 16, 23), 5, 12, "gunmetal")
    F.engines(m, -55, [(19.5, 8, 3.0), (-19.5, 8, 3.0)], length=3)
    F.nav(m, -38, 31.5, -49.5, 0)
    return m


MODELS = {
    "vx_drone_collector": drone_collector,
    "vx_drone_loader": drone_loader,
    "vx_drone_robot": drone_robot,
    "vx_drone_robot_arm": drone_robot_arm,
    "vx_unit_tanker": tanker,
    "vx_unit_shuttle": shuttle,
    "vx_unit_barge": barge,
    "vx_unit_freighter": freighter,
    "vx_unit_hauler": hauler,
    "vx_unit_refinery": refinery,
    "vx_unit_crusher": crusher,
    "vx_unit_carrier": carrier,
    "vx_unit_excavator": excavator,
    "vx_unit_deeprobot": deeprobot,
    "vx_unit_titan": titan,
    "vx_unit_platform": platform,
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
