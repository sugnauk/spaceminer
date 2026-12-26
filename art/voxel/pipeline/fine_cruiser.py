"""The Helix Cruiser, a new pilot's first ship, in the fine style (fine_works.py).
One ship whose own hull never changes. She is handed over with five empty
places on her, and each opening mission (godot/src/progression/first_ship.gd)
fills one of them, so there is a model for each step, on one grid:

  vx_ship_cruiser_0   the hull: forked nose, wings, two engines, empty places
  vx_ship_cruiser_1   + the scanner, on the ring behind the cockpit
  vx_ship_cruiser_2   + the mining laser, in the fork of the nose
  vx_ship_cruiser_3   + the guns, in the brackets on the wings' leading edges
  vx_ship_cruiser_4   + the holds, in the cradles along her sides
  vx_ship_cruiser     + the main engine, on the ring between the other two

The hull is white and cyan. Every part is banded in amber (A), so what is new on
her is plain to see. hull() and its empty places come first, then a function for each part.
Units are hull voxels, x forward, port +y; the finished drawing is shrunk (K).
"""
import numpy as np

import fine_wear
from fine_helix import CY, D, EDGE, GL, S, S2, W, W2, plank
from fine_large import ports
from fine_medium import dish
from fine_small import cargo
from fine_works import Rig

K = 0.72
A = "opt_yellow"                                         # the parts' own colour
CRADLE = [(8, 13), (4, 19), (-35, 21.4), (-39, 13)]      # where a hold lies along her side


def hull(m):
    wing = plank(m, [(4, 10), (-12, 27), (-44, 34.5), (-56, 34.5), (-50, 10)], 9, 14, 1.4)
    for x in (-24, -42):
        m.cut((np.abs(m.x2 - x) < 0.5) & (m.a2 > 20) & (wing > 3), 1, D)
    m.prism([(66, 3), (62, 8), (30, 14), (-6, 17), (-40, 19), (-52, 16), (-52, 0), (34, 0), (36, 2.6)], 5, 17, W, bevel=3, under=4, trim=CY, tw=0.8)
    m.paint(m.Z < 9, W2, only=(W,))
    m.paint(np.abs(m.Z - 10.4) < 0.7, CY, only=(W, W2))
    ports(m, 12.6, 4, -44, 54, (W,), y0=5, h=0.9)
    m.prism([(26, 0), (22, 6), (-8, 11), (-40, 11), (-46, 9), (-46, 0)], 16, 23, W, bevel=2, trim=D, tw=0.8)
    ports(m, 19.4, 4, -40, 16, (W,), y0=3, h=0.9)
    m.prism([(4, 0), (0, 5), (-26, 8), (-38, 7), (-38, 0)], 22, 28, W, bevel=1.6, trim=CY, tw=0.7)
    m.canopy([(-22, 5.6, 26, 29, 33), (-14, 6.4, 25, 28, 35), (-6, 5, 24, 27, 32), (2, 2, 23, 26, 28)], W2, bows=(-14, -6), rim=0.8)
    m.fin([(-38, 13), (-47, 25), (-55, 25), (-53, 13)], 31, 0.2, 1.6, W, trim=D, tw=0.8, tip=CY, tiph=3)
    for x in (44, 34, 16):
        m.cut((np.abs(m.x2 - x) < 0.5) & (m.a2 < 16) & (m.a2 > 3), 1, D)
    m.bell(-62, 12.4, 12, 5.4, 11, shell=S2, band=W2)


def places(m):
    """The five empty places, each as plain to see as what goes in it."""
    r = np.hypot(m.x2 + 32, m.y2)                                             # the scanner's ring
    m.ink(r < 5.4, D)
    m.ink((r > 3.6) & (r < 4.6), S2)
    m.fill((m.X > 27) & (m.X < 36) & (m.AY < 2.8) & (m.Z > 6) & (m.Z < 15), D)       # the laser's socket, deep in the fork
    m.fill((m.X > 35) & (m.X < 37) & (m.AY < 1.8) & (np.abs(m.Z - 11) < 1.8), S2)
    for x in (-13, -6):                                                       # two clamps a side for the guns
        m.fill((np.abs(m.X - x) < 1.4) & (np.abs(m.AY - 24.5) < 2.2) & (m.Z > 11) & (m.Z < 16.4), S2)
    c = m.dist(CRADLE)                                                        # the holds' cradles: a dark tray, a rib at each clamp
    m.fill((np.abs(m.X + 15) < 23) & (m.AY > 14) & (m.AY < 19.6) & (m.Z > 12) & (m.Z < 14.6), D)
    for x in (-34, -21, -8, 4):
        m.fill((np.abs(m.X - x) < 1.1) & (m.AY > 13) & (m.AY < 20.4) & (m.Z > 12) & (m.Z < 16.4), S2)
    m.keep |= c > 0
    m.fill((m.X > -54) & (m.X < -51) & (np.hypot(m.Y, m.Z - 13) < 6), D)              # the main engine's ring
    m.fill((m.X > -55.4) & (m.X < -53) & (np.abs(np.hypot(m.Y, m.Z - 13) - 4.6) < 0.8), S2)


def scanner(m):
    m.fill((np.hypot(m.X + 32, m.Y) < 7.4) & (m.Z > 27) & (m.Z < 30), A)
    m.fill((np.hypot(m.X + 32, m.Y) < 5.6) & (m.Z > 28) & (m.Z < 31), D)
    dish(m, -32, 0, 31, 7.4, (0.3, 0.3), post=5)


def laser(m):
    m.fill((m.X > 26) & (m.X < 45) & (m.AY < 2.8 + 2.4 * (m.X < 36)) & (m.Z > 7) & (m.Z < 18.6), A)
    m.fill((m.X > 28.4) & (m.X < 34) & (m.AY < 3.2) & (m.Z > 17) & (m.Z < 19.4), D)
    m.tube((44, 0, 11.4), (62, 0, 11.4), 2.0, S2)
    for x in (46, 51, 56):
        m.tube((x, 0, 11.4), (x + 1.8, 0, 11.4), 2.7, A)
    m.tube((62, 0, 11.4), (69, 0, 11.4), 1.4, GL)
    m.anchor("muzzle", 68, 0)


def guns(m):
    m.fill((m.X > -18) & (m.X < 0) & (np.abs(m.AY - 24.5) < 2.7) & (m.Z > 12) & (m.Z < 18.6), A)
    m.paint((np.abs(m.X + 9) < 2.6) & (np.abs(m.AY - 24.5) < 3) & (m.Z > 12), D, only=(A,))
    m.barrel(0, 26, 24.5, 15.4, 1.9, sleeve=S2, brake=CY, hot=GL)


def holds(m):
    m.prism(CRADLE, 12, 22, W, bevel=1.4, trim=A, tw=1.2)
    h = m.dist(CRADLE)
    for x in (-28, -19, -10, -1):
        m.ink((h > 0.9) & (np.abs(m.x2 - x) < 0.8), S2)
        m.ink((h > 1.9) & (np.abs(m.x2 - x - 4.5) < 2.8) & (x < -1), A)         # a hatch over each bay


def main_engine(m):
    m.prism([(-40, 0), (-41, 4), (-47, 7.4), (-60, 7.4), (-60, 0)], 6, 22, W, bevel=2.4, trim=D, tw=0.8)
    m.paint((m.X < -41) & (m.AY < 7.6) & (np.abs(m.X + 55.5) < 2.4) & (m.Z > 6), A, only=(W,))
    m.vent(-52, -45, 0, 4.4, gap="dark", step=1.4)
    m.bell(-68, 0, 13, 8.2, 12, shell=S2, band=A)


PARTS = (scanner, laser, guns, holds, main_engine)


def bare(step):
    m = Rig(148, 86, 38, 0.62)
    hull(m)
    places(m)
    for part in PARTS[:step]:
        part(m)
    if step < 2:
        m.anchor("muzzle", 37, 0)
    m.anchor("seat", -8, 0)
    m.anchor("door", -28, -18)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -10, 0)
    m.nav(-30, 33, -54)
    cargo(m, [(-32, 17), (-18, 17), (-4, 16)])
    m.resize(K)
    return m


def cruiser(step=len(PARTS)):
    """The same hull at every step, down to its scratches: a voxel that a new
    part leaves as it was drawn keeps the wear of the step before."""
    clean = worn = None
    for k in range(step + 1):
        m = bare(k)
        own = m.g.copy()
        fine_wear.busy(m, 5 + k, 26)
        fine_wear.wear(m, 5 + k, dirt=0.6, chips=0.6)
        if k:
            m.g = np.where(clean == own, worn, m.g)
        clean, worn = own, m.g
    return m


STEPS = range(len(PARTS))
MODELS = {"vx_ship_cruiser": cruiser}
MODELS.update({"vx_ship_cruiser_%d" % n: (lambda n=n: cruiser(n)) for n in STEPS})
USED = {n[8:]: (0, dict(dirt=0.0, chips=0.0, rust=0.0, soot=0.0, panels=False)) for n in MODELS}      # (worn already)

# Her mining laser aims by itself (ship_parts.py; world px, 1.08 to a voxel here).
AIM = [{"cut": {"x": [48.8, 80], "y": [-3.3, 3.3], "z": [8.6, 15.8]}, "at": [48.8, 0, 12.3], "move": "aim", "arc": 0.5, "drive": "mine",
        "mouth": [[25.0, 0.0, 0.0]], "side": True}]
WORKS = {n: AIM for n in MODELS if n[-1] not in "01"}
