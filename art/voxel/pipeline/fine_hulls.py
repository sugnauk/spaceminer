"""Player hulls rebuilt in the fine style (fine_kit.py): twice the voxels,
clean trimmed armour, stronger outlines. Same size, anchors and deck as the
hulls they replace. Run from the repo root:

    python3 art/voxel/pipeline/fine_hulls.py [name ...]
    python3 art/voxel/pipeline/hull_fittings.py --mounts vx_ship_<key> ...

  vx_ship_kestrel     WarTech fighter   (S)
  vx_ship_nomad       Helix explorer    (M)
  vx_ship_dreadminer  Optimus miner     (L)
  small hulls         fine_small.py, fine_fighters.py
  medium hulls        fine_medium.py
  large hulls         fine_large.py
  capital hulls       fine_capital.py
  small yards, earned fine_yards.py
  Umbra bombers       fine_umbra.py
  Oruun, Thessil      fine_oruun.py, fine_thessil.py
  cut stones          fine_cut.py
  after old films     fine_classics.py
  all wing            fine_wings.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import fine_capital  # noqa: E402
import fine_fighters  # noqa: E402
import fine_large  # noqa: E402
import fine_medium  # noqa: E402
import fine_small  # noqa: E402
import fine_umbra  # noqa: E402
import fine_wartech  # noqa: E402
import fine_cruiser  # noqa: E402
import fine_cut  # noqa: E402
import fine_classics  # noqa: E402
import fine_wings  # noqa: E402
import fine_corvane  # noqa: E402
import fine_optimus  # noqa: E402
import fine_helix  # noqa: E402
import fine_atlas  # noqa: E402
import fine_tidewright  # noqa: E402
import fine_halcyon  # noqa: E402
import fine_oruun  # noqa: E402
import fine_thessil  # noqa: E402
import fine_works  # noqa: E402
import fine_yards  # noqa: E402
from fine_kit import Hull, SKULL, auger, pchip  # noqa: E402


def cargo(m, pts):
    for x, y in pts:
        for s in (1, -1):
            m.anchor("cargo", x, y * s)


# ------------------------------------------------------------- kestrel


def kestrel():
    """A bird of prey: hooked nose, broad armoured shoulders, wings swept
    back to forward-raked talons, twin canted tail blades, two big bells."""
    m = Hull(90, 56, 24)
    G, G2, P, LT, R, R2 = "steel2", "war_gun2", "steel", "radiator", "war_red", "war_red2"
    # wings: a dark slab, then two armour plates with a red leading edge
    wing = [(17, 0), (15, 8), (2, 14), (-15, 25), (-27, 27), (-31, 25), (-26, 17), (-28, 9), (-31, 0)]
    m.prism(wing, 2.0, 5.5, G2, bevel=1.5, under=1.5)
    inner = [(9, 7), (1, 12), (-9, 18.8), (-23, 18.8), (-23.5, 15), (-25, 9), (-25, 6)]
    outer = [(-11, 20.2), (-16, 23.6), (-26.5, 24.8), (-24.5, 20.2)]
    m.prism(inner, 4, 7.0, P, bevel=1.0, trim=G)
    m.prism(outer, 4, 6.5, P, bevel=1.0, trim=G)
    m.ink((np.abs(m.dist(wing)) < 1.6) & (m.x2 > -14) & (m.a2 > 7.5), R)
    # flaps along the trailing edge
    for y0, y1 in ((9.5, 13.2), (14.0, 17.6)):
        m.cut(m.rect(-23.5, -18, y0 - 0.5, y1 + 0.5), 1, G2)
        m.sheet(m.rect(-23.5, -18.6, y0, y1), G, 1)
    # a red slash across the outer plate
    sl = (np.abs(m.x2 + m.a2 * 0.9 + 0.5) < 1.6) & (m.dist(outer) > 1)
    m.ink(sl, R)
    # talons on the wingtips
    m.prism([(11, 27.2), (0, 27.9), (-28, 27.9), (-37, 27.2), (-28, 25.0), (-8, 25.0)], 1.5, 7.0, G2, bevel=1.4, under=1.5)
    m.prism([(10.6, 27.2), (0, 27.9), (-14, 27.9), (-14, 25.2), (-8, 25.2)], 2.5, 7.5, R, bevel=0.6)
    m.ink(m.rect(-28, -15.5, 26.0, 27.0), LT)
    # fuselage: a hooked beak running into deep shoulders
    m.loft([(-39, 8.5, 1.0, 5.5, 10), (-20, 10, 0.5, 5.5, 11.5), (0, 10, 0.5, 5.5, 12), (14, 8, 1.0, 5.5, 11.5),
            (28, 5.0, 1.8, 5.0, 9.0), (38, 2.8, 2.0, 4.6, 6.8), (44.5, 0.8, 1.2, 2.8, 4.4)], G2, top=2.8, bot=2.2)
    top = m.top()
    # beak: one red plate, dark tip
    m.sheet(m.dist([(43.5, 0), (42.5, 1.4), (33, 3.4), (30.5, 4.4), (29, 0)]), R, 1)
    m.ink(m.rect(41.5, 45, 0, 3), G2)
    # cheek plates either side of the cockpit
    m.sheet(m.dist([(33, 2.4), (28, 4.6), (14, 7.4), (4, 9.4), (4, 5.8), (18, 5.4), (29, 2.2)]), P, 1, trim=G, tw=0.6)
    m.ink(m.rect(20, 30, 3.0, 4.0) & (np.mod(np.floor(m.x2), 2) == 0), "dark")
    # shoulder intakes: open mouths lit from inside
    m.prism([(11, 5.6), (9, 10.6), (-14, 11.6), (-18, 5.6)], 5, 12.6, P, bevel=1.6, trim=G)
    m.fill((m.X > 7.8) & (m.X < 12) & (m.AY > 6.4) & (m.AY < 10.0) & (m.Z > 6.5) & (m.Z < 11.0), "empty")
    m.fill((m.X > 7.0) & (m.X < 7.9) & (m.AY > 6.4) & (m.AY < 10.0) & (m.Z > 6.5) & (m.Z < 11.0), "dark")
    m.vent(-14, -4, 7.6, 10.0, slat=G, step=1.0)
    m.ink(m.rect(-2, 6, 7.4, 8.4), R)
    # spine: a raised ridge with the red stripe, the skull on its broad aft end
    m.prism([(4, 0), (4, 3.2), (-10, 5.2), (-33, 6.6), (-37, 4.5), (-37, 0)], 9, 14.0, G, bevel=1.2, trim=P)
    m.sheet(m.rect(-9, 3.4, -1, 1.5), R, 1)
    m.sheet(m.rect(-9, 3.4, -1, 0.5), "white", 0)
    m.sheet(m.rect(-33.5, -31.5, -1, 5.0), R, 1)
    m.decal(SKULL, -20.5, 0, "stencil", px=0.75, dark=G2)
    # cockpit: long raked bubble
    m.canopy([(4.5, 4.0, 9, 11, 14.5), (10, 5.0, 8, 11, 16.6), (17, 4.8, 7, 10.5, 16.0), (25, 3.4, 6, 9, 12.0),
              (31, 1.2, 5, 7.6, 8.4)], P, bows=(11, 20), rim=0.7)
    m.anchor("seat", 17, 0)
    # wing cannons in armoured shrouds
    m.prism([(12, 14.6), (12, 16.4), (7, 17.6), (-6, 17.6), (-11, 15.5), (-6, 13.4), (7, 13.4)], 2, 8.6, G, bevel=1.4, under=1.0, trim=P)
    m.ink(m.rect(-6, -1, 14.6, 16.4), R)
    m.vent(1, 7, 14.4, 16.6, slat=P, step=0.5, depth=1)
    m.barrel(8, 37, 15.5, 5.4, 1.5, hot="lamp_red_dim")
    # tail blades
    m.fin([(-22, 11), (-34, 22), (-40, 22.6), (-41, 16), (-38, 9), (-22, 9)], 7.4, 0.28, 1.5, P, trim=G, tw=0.6, tip="orange", tiph=5.0)
    m.fin([(-33.5, 18.0), (-39.8, 18.0), (-39.8, 19.2), (-34.8, 19.2)], 9.9, 0.28, 1.6, "stencil")
    # engine block
    m.prism([(-30, 0), (-30, 9.2), (-33, 11), (-40, 11), (-41, 10), (-41, 0)], 1, 10.5, G, bevel=1.2, under=1.0, trim=P)
    m.vent(-40, -34.5, 2.0, 8.0, slat=P, step=0.5)
    m.bell(-45, 5.4, 5.6, 4.7, 6.0, band=R2)
    # side strip of red under the chine and running lights along the shoulders
    m.paint((np.abs(m.Z - 4.6) < 0.5) & (m.AY > 3) & (m.X > 14) & (m.X < 38), R, only=(G2, G))
    for x in (-18, -21, -24):
        m.lamp(x, 12.2, "window", 0.3)
        m.lamp(x, -12.2, "window", 0.3)
    m.mast(-27, 0.2, 3.5)
    m.edges({G2: "war_gun", G: P, P: LT, R2: R}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-30.5, 26.6, -37.8)
    m.anchor("door", 6, 9.5)
    cargo(m, [(-6, 18), (10, 15), (-24, 16)])
    return m


# --------------------------------------------------------------- nomad


def nomad():
    """A white manta with two horns either side of its bridge: one smooth shell cut into broad plates by dark gaps,
    a panoramic bridge, the round survey dish and two long nacelles."""
    m = Hull(104, 64, 30)
    W, W2, C, D = "helix_white", "helix_white2", "helix_cyan", "corv_navy"
    # dark core, seen in every gap and under the shell
    planform = [(42, 0), (42.5, 4.5), (51.5, 8.4), (51.5, 11), (42, 17.5), (28, 22.5), (12, 26.6), (-10, 30.4), (-26, 31.8), (-42, 30),
                (-37, 25), (-45, 14), (-46.5, 0)]
    d = m.dist(planform)
    crown = 5.5 + 5.0 * np.sqrt(np.clip(1 - (1 - np.clip(d / 15.0, 0, 1)) ** 2, 0, 1))
    m.prism(planform, 2.0, crown, D, under=3.0)
    # the white shell: three plates a side, gaps following the hull lines
    shells = [[(40.4, 0), (40.8, 5.6), (49.2, 9.2), (49, 10.4), (41, 15.6), (27.4, 20.6), (19, 22.8), (19, 0)],
              [(17.8, 0), (17.8, 23.6), (11, 25.2), (-3, 27.8), (-9, 12), (-9, 0)],
              [(-10.4, 0), (-10.4, 12), (-4.6, 28.2), (-19, 29.8), (-26, 30), (-37.6, 28.6), (-34.6, 24.6), (-43, 13), (-45, 0)]]
    for p in shells:
        ds = m.dist(p)
        m.sheet(np.where(ds > 0, ds, -1.0), W, 2)
        m.ink((ds > 0) & (ds < 0.6), W2)
    # a cyan line all round, inside the rim, and the dark lip under it
    m.ink((d > 2.6) & (d < 3.8) & (m.x2 < 48), C, only=(W, W2))
    m.paint((np.abs(m.Z - 5.2) < 0.5), C, only=(D,))
    # keel
    m.loft([(-42, 9, 0.5, 3, 5), (0, 15, 0, 3, 5), (36, 7, 1, 3, 5)], "steel2")
    # wing panels: solar fields and a big number
    sol = [(-13, 16.5), (-9.5, 24.6), (-19, 26.2), (-21, 16.5)]
    ds = m.dist(sol)
    m.cut(ds > 0, 1, D)
    m.ink(ds > 0.6, "solar")
    m.ink((ds > 0.6) & ((np.mod(m.x2, 3) < 0.5) | (np.mod(m.a2, 4) < 0.5)), "solar_line")
    m.vent(4, 12, 15.0, 20.0, slat=W2, step=1.0)
    # raised spine: rounded cabin deck stepping down to the tail
    m.loft([(-47, 6.5, 5, 9, 13.5), (-38, 9.0, 5, 9, 16.0), (-10, 10, 5, 9, 17.0), (14, 9.8, 5, 9, 17.0), (28, 8.8, 5, 9, 15.6),
            (36, 6, 5, 8, 12), (42, 3, 5, 7, 9)], W, top=3.2, bot=3)
    sp = m.top() > 13.0
    for x in (-31, 9.5):
        m.cut((np.abs(m.x2 - x) < 0.5) & (m.a2 < 10.2) & sp, 2, D)
    # window ribbon down both sides of the cabin
    m.paint((np.abs(m.Z - 13.8) < 0.75) & (m.AY > 5) & (m.X > -28) & (m.X < 16), "glass", only=(W,))
    m.paint((np.abs(m.Z - 13.8) < 0.3) & (m.AY > 5) & (m.X > -27) & (m.X < 15) & (np.mod(np.floor(m.X / 1.5), 4) < 2), "window")
    m.paint((np.abs(m.Z - 12.3) < 0.3) & (m.AY > 7) & (m.X > -36) & (m.X < 22), C, only=(W,))
    # roof: red centre stripe between cyan rails, orange owner's panel
    m.ink((m.a2 < 1.6) & (m.x2 < 8.5) & (m.x2 > -30) & sp, "red")
    m.ink((np.abs(m.a2 - 5.6) < 0.5) & (m.x2 < 8.5) & (m.x2 > -30) & sp, C)
    m.sheet(m.rect(-42, -33.5, -1, 4.2), "orange", 1)
    m.ink(m.rect(-42, -33.5, -1, 4.2) & (np.abs(m.x2 + 37.7) < 0.6), "orange2")
    # panoramic bridge
    m.canopy([(11, 6.6, 14, 15.5, 20), (17, 7.8, 13, 15.0, 21.6), (25, 7.6, 11, 14.0, 20.6), (33, 6.0, 9, 11.5, 16.6),
              (40, 2.8, 7, 8.6, 10.4)], W2, bows=(16.5, 24.5, 32.5), rim=0.8)
    m.ink(m.dist([(18, 0), (17, 3.4), (11, 5.2), (10, 5.2), (10, 0)]) > 0, W)
    m.anchor("seat", 26, 0)
    # survey dish on its turntable, tipped to port
    m.tube((-14, 0, 16), (-14, 0, 19), 5.2, W2, yside=False)
    m.tube((-14, 0, 18.4), (-14, 0, 19.1), 5.7, "steel2", yside=False)
    ax = np.array([0.42, 0.30, 0.857])
    px, py, pz = m.X + 14, m.Y, m.Z - 22.5
    al = px * ax[0] + py * ax[1] + pz * ax[2]
    rad = np.sqrt(np.maximum(px ** 2 + py ** 2 + pz ** 2 - al ** 2, 0))
    bowl = 0.055 * rad ** 2 - 1.2
    m.tube((-14, 0, 18), (-14, 0, 22), 1.4, "steel2", yside=False)
    m.fill((rad < 7.4) & (al > bowl - 0.9) & (al < bowl + 0.35), W)
    m.fill((rad < 6.7) & (al > bowl - 0.1) & (al < bowl + 0.45), "steel")
    m.fill((rad < 7.5) & (rad > 6.6) & (al > bowl - 0.9) & (al < bowl + 0.5), C)
    m.fill((rad < 0.6) & (al > 0) & (al < 4.2), "steel2")
    m.fill((rad < 1.1) & (al > 3.6) & (al < 5.0), "helix_glow")
    # nacelles on short pylons
    m.prism([(-20, 10), (-20, 20), (-34, 20), (-34, 10)], 8, 12.5, W2, bevel=1.0)
    m.loft([(-46, 3.6, 8.6, 12.4, 16.2), (-36, 4.4, 8.0, 12.4, 16.8), (-20, 4.4, 8.0, 12.4, 16.8), (-10, 3.4, 9, 12.4, 15.8),
            (-5, 1.6, 10.8, 12.2, 13.8)], W, yc=19.0, top=2.3, bot=2.3)
    near = np.abs(m.AY - 19) < 5
    for x0, x1, c in ((-41.5, -39.5, C), (-13.5, -12.0, C)):
        m.paint(near & (m.X > x0) & (m.X < x1) & (m.Z > 7.8), c, only=(W,))
    m.sheet(m.rect(-34, -18, 17.6, 20.4), W2, 1)
    m.ink(m.rect(-32, -20, 18.4, 19.6) & (np.mod(m.x2, 2) < 1), D)
    # tail blades and wingtip feathers
    m.fin([(-30, 14), (-41, 26), (-46, 26.5), (-46, 20), (-42, 14)], 6.6, 0.2, 1.3, W, trim=W2, tw=0.6, tip=C, tiph=3.0)
    m.fin([(-16, 6), (-27, 15), (-31.5, 15), (-30, 6)], 27.4, 0.28, 1.2, W, tip=C, tiph=2.0)
    # survey lasers in the wing roots
    m.prism([(38, 13), (36.5, 16), (22, 18.5), (20, 13)], 6, 12.0, W2, bevel=1.0)
    m.barrel(34, 45, 14.4, 9.6, 1.1, sleeve=W2, brake=C, hot="helix_glow")
    # engines
    m.bell(-50, 0, 9.4, 4.2, 5.5, shell="steel2", band=W2)
    m.bell(-50, 19.0, 12.4, 3.8, 5.0, shell="steel2", band=W2)
    # boarding hatch on the port side of the cabin
    m.fill((m.X > -2) & (m.X < 5) & (m.Y > 9.4) & (m.Y < 11) & (m.Z > 9.5) & (m.Z < 15.0), W2)
    m.paint((m.X > -1) & (m.X < 4) & (m.Y > 10) & (m.Y < 11.2) & (m.Z > 10) & (m.Z < 14.2), D)
    m.lamp(1.5, 10.4, "lamp_amber", 0.5)
    m.anchor("door", 1.5, 10.5)
    for x, y in ((48.4, 9.8), (24, 20.0)):
        for s in (1, -1):
            m.lamp(x, y * s, "helix_glow", 0.5)
    m.mast(2, 4.0, 4.0, "helix_glow", W2)
    m.edges({D: "blue2", W2: W}, 1.0)
    m.anchor("tractor", -4, 0)
    m.nav(-30, 29.6, -44.5)
    cargo(m, [(-12, 31), (-30, 31), (12, 22)])
    return m


# ---------------------------------------------------------- dreadminer


def dreadminer():
    """A foundry with teeth: two armoured jaws carrying drill heads round a
    burning maw, slab-sided yellow armour over black iron, ore bins under a
    gantry, a smelter and six bells."""
    m = Hull(138, 71.8, 34.7, 0.552)
    Yl, Y2, I, I2 = "opt_yellow", "opt_yellow2", "opt_iron", "opt_iron2"
    # iron hull
    base = [(38, 0), (38, 17), (30, 24), (-46, 24), (-58, 20), (-63, 14), (-63, 0)]
    m.prism(base, 0, 15.5, I2, bevel=2.0, under=3.0)
    # flank sponsons: three great yellow slabs a side with iron between
    m.prism([(27, 12), (24, 30), (14, 34), (-50, 34), (-60, 28), (-60, 12)], 2, 10.5, I2, bevel=1.5, under=2.5)
    for x0, x1 in ((3.5, 23.5), (-20, 2), (-43, -21.5)):
        c = 3.0
        m.prism([(x1, 19), (x1, 34.4 - c - (1.8 if x1 > 20 else 0)), (x1 - c, 34.4 - (1.8 if x1 > 20 else 0)), (x0 + c, 34.4), (x0, 34.4 - c), (x0, 19)],
                4.5, 13.0, Yl, bevel=1.6, trim=Y2, tw=0.9)
    m.prism([(-45, 19), (-45, 33), (-48.6, 33.4), (-53, 30.4), (-53, 19)], 4.5, 13, Yl, bevel=1.6, trim=Y2, tw=0.9)
    # skirt lamps under the slabs
    m.paint((np.abs(m.Z - 3.6) < 0.4) & (m.AY > 28) & (np.mod(np.floor(m.X / 2), 3) == 0) & (m.X < 22) & (m.X > -48), "window", only=(I2,))
    # slab dressing: hazard toes, tie-down wells, vents
    m.chevrons(m.rect(18.5, 22.2, 20, 31), w=2.2)
    m.chevrons(m.rect(-51.4, -46.6, 20, 31), w=2.2)
    for x in (10.5, -9, -32):
        w = m.rect(x - 4, x + 4, 23, 30.5)
        m.cut(w, 2, I2)
        m.sheet(m.rect(x - 2.8, x + 2.8, 24.2, 29.3), I, 1)
        for q in (-1.6, 0, 1.6):
            m.ink(m.rect(x + q - 0.3, x + q + 0.3, 24.8, 28.7), "dark")
    m.decal(["#.#.#.#", "#.#.#.#", "#######", "..###..", "..###..", "..###.."], -14.5, 26.8, "hazard_k", px=0.0 + 0.552)
    # upper deck: yellow walkway edge round an iron well
    m.prism([(20, 0), (20, 15), (14, 19), (-50, 19), (-56, 14), (-56, 0)], 10, 18.0, I, bevel=1.2, trim=Yl, tw=2.0)
    m.ink(m.rect(-50, 14, 15.0, 16.2) & (np.mod(np.floor(m.x2 / 1.5), 2) == 0), "hazard_k")
    m.paint((np.abs(m.Z - 14.4) < 0.45) & (m.AY > 16) & (m.X > -48) & (m.X < 12) & (np.mod(np.floor(m.X / 1.1), 4) < 2), "window", only=(I, I2, Yl))
    # maw between the jaws: rollers over a furnace throat
    m.prism([(50, 0), (50, 9), (44, 12), (30, 12), (30, 0)], 0.5, 12, I2, bevel=1.0)
    m.fill((m.X > 42) & (m.AY < 8) & (m.Z > 2.5) & (m.Z < 13), "empty")
    m.fill((m.X > 38.5) & (m.X < 43) & (m.AY < 8) & (m.Z > 2.5) & (m.Z < 9.5), "ember")
    m.fill((m.X > 41) & (m.X < 43) & (m.AY < 6.5) & (m.Z > 3.5) & (m.Z < 7), "furnace")
    m.fill((m.X > 43) & (m.X < 49.5) & (m.AY < 8) & (m.Z > 1.6) & (m.Z < 2.7), "ember")
    for k, x in enumerate((44.2, 47.6)):
        c = np.hypot(m.X - x, m.Z - 4.6)
        m.fill((c < 1.5) & (m.AY < 8), "steel2")
        m.fill((c < 1.9) & (m.AY < 8) & (np.mod(np.floor(m.AY / 1.1) + k, 2) == 0), "steel")
    m.prism([(43, 0), (43, 9), (40, 13), (29, 13), (29, 0)], 9, 14.5, Yl, bevel=1.4, trim=Y2, tw=0.9)
    m.chevrons(m.rect(38.2, 42, 0, 10), w=2.0)
    # jaws: heavy knuckled arms, one plate each
    jaw = [(24, 17), (24, 26), (33, 32), (46, 33), (55, 27.5), (57, 21), (57, 10.5), (49, 10.5), (44, 15), (36, 17)]
    m.prism(jaw, 1.0, 10.5, I2, bevel=1.5, under=2.0)
    m.prism([(30, 20), (30, 26.5), (35, 30.4), (45.5, 31.2), (53, 26.6), (54.4, 21), (54.4, 13), (50, 13), (45.6, 17.4), (37, 20)], 8, 13.0, Yl,
            bevel=1.6, trim=Y2, tw=0.9)
    m.chevrons((m.dist(jaw) > 3.6) & (m.x2 > 49.6) & (m.a2 > 14), w=2.0)
    m.tube((35, 24.5, 8), (35, 24.5, 15.4), 5.0, I)
    m.tube((35, 24.5, 14), (35, 24.5, 16.5), 3.4, "steel")
    m.tube((35, 24.5, 14), (35, 24.5, 17.0), 1.6, "hazard")
    # hydraulic rams from the deck to the jaws
    m.tube((13, 12, 18.5), (28, 17, 17.0), 1.9, I2)
    m.tube((26, 16.4, 17.2), (45, 23, 13.8), 1.1, "bare_metal")
    m.tube((43.5, 22.4, 14.0), (46.5, 23.6, 13.4), 1.9, I)
    # drills
    m.tube((53, 15.8, 6.6), (57.4, 15.8, 6.6), 6.4, I)
    m.tube((55, 15.8, 6.6), (56.4, 15.8, 6.6), 6.7, "hazard")
    auger(m, 57, 15.8, 6.6, 5.8, 10.5)
    # beam emitters in the maw's lip
    m.barrel(40, 60, 4.5, 11.8, 1.9, mat=I, sleeve=Y2, brake="steel2", hot="laser")
    # bridge tower
    m.prism([(33, 0), (33, 6), (30, 9), (18, 9), (15, 7), (15, 0)], 14, 20.5, Yl, bevel=1.2, trim=Y2, tw=0.9)
    m.prism([(36, 0), (36, 5.5), (32, 9.2), (22, 9.2), (19, 7), (19, 0)], 20.5, 25.5, I2, bevel=0.6)
    m.fill((m.Z > 21.4) & (m.Z < 24.2) & (m.X > 23) & (m.dist([(36, 0), (36, 5.5), (32, 9.2), (22, 9.2), (19, 7), (19, 0)]) < 0.8)[:, :, None], "glass", only_solid=True)
    m.paint((m.Z > 22.0) & (m.Z < 23.8) & (m.X > 23) & (m.X < 37) & (np.mod(np.floor((m.X + m.AY) / 1.1), 4) != 0), "window", only=("glass",))
    m.prism([(37.4, 0), (37.4, 6), (32.6, 10.2), (21, 10.2), (17.6, 7.6), (17.6, 0)], 25.4, 28.0, Yl, bevel=1.1, trim=Y2, tw=0.8)
    m.sheet(m.rect(21, 29, 2.6, 6.8), "orange", 1)
    m.ink(m.rect(24.4, 25.6, 2.6, 6.8), "orange2")
    m.chevrons(m.rect(32.5, 35.6, 0, 6.4), w=1.7)
    for y in (3.0, -5.0):
        m.mast(18.6, y, 6.0, "lamp_red")
    m.anchor("seat", 31, 0)
    # ore bins: two a side, heaped and glowing with fresh ore
    rng = np.random.default_rng(5)
    for x0, x1 in ((-13.5, 1.5), (-30, -15)):
        b = [(x1, 0), (x1, 12), (x0, 12), (x0, 0)]
        m.prism(b, 17, 23.5, Yl, trim=Y2, tw=1.2, bevel=0.5)
        for s in (1, -1):
            pit = (m.x2 > x0 + 1.6) & (m.x2 < x1 - 1.6) & (m.y2 * s > 0.9) & (m.y2 * s < 10.4)
            m.cut(pit, 5, "dark")
            cx = (x0 + x1) / 2
            hp = 22.6 - ((m.x2 - cx) / 6.5) ** 2 * 1.6 - ((m.y2 * s - 5.6) / 5) ** 2 * 1.6
            lump = rng.random((m.sx // 3 + 2, m.sy // 3 + 2)).repeat(3, 0).repeat(3, 1)[:m.sx, :m.sy]
            m.fill(pit[:, :, None] & (m.Z < (hp + lump * 1.9)[:, :, None]) & (m.Z > 17), "ore_grey", only_empty=True)
            m.ink(pit & (lump > 0.72), "copper")
            m.ink(pit & (lump > 0.9), "lamp_amber")
            m.ink(pit & (lump < 0.25), "rock3")
    # gantry over the bins with its trolley
    for x in (-31.2, 2.8):
        m.fill((np.abs(m.X - x) < 1.1) & (np.abs(m.AY - 14) < 1.1) & (m.Z > 17) & (m.Z < 29), I)
    m.fill((m.X > -32.4) & (m.X < 4) & (np.abs(m.AY - 14) < 1.2) & (m.Z > 28) & (m.Z < 30.6), Yl)
    m.chevrons((m.x2 > -32.4) & (m.x2 < 4) & (np.abs(m.a2 - 14) < 1.2), w=2.2)
    m.fill((np.abs(m.X + 10) < 2.6) & (m.AY < 15) & (m.Z > 29) & (m.Z < 31.4), I)
    m.fill((np.abs(m.X + 10) < 3.4) & (np.abs(m.Y - 4) < 4) & (m.Z > 30) & (m.Z < 33.4), Yl)
    m.ink((np.abs(m.x2 + 10) < 2.0) & (np.abs(m.y2 - 4) < 2.6), I2)
    m.lamp(-10, 4, "lamp_amber", 0.6)
    # smelter: iron block, glowing slats, three stacks
    m.prism([(-34, 0), (-34, 10), (-37, 13), (-51, 13), (-54, 10), (-54, 0)], 17, 25.0, I2, bevel=1.4, trim=I)
    m.paint((m.Z > 19) & (m.Z < 23) & (m.AY > 8) & (m.X > -50) & (m.X < -38) & (np.mod(np.floor(m.X / 1.1), 2) == 0), "ember", only=(I2, I))
    m.vent(-49, -37.5, 6.4, 10.6, slat=I, gap="furnace", step=1.1)
    for x, y in ((-39, 0), (-49, 3.6), (-49, -3.6)):
        m.tube((x, y, 24), (x, y, 31.5), 2.7, I, yside=False)
        m.tube((x, y, 28.6), (x, y, 30.0), 3.0, Yl, yside=False)
        m.tube((x, y, 30.4), (x, y, 32.4), 3.0, I2, yside=False)
        m.fill((np.hypot(m.X - x, m.Y - y) < 1.9) & (m.Z > 30.6), "empty")
        m.fill((np.hypot(m.X - x, m.Y - y) < 1.9) & (m.Z > 29.6) & (m.Z < 30.7), "ember")
    # engine block and bells
    m.prism([(-52, 0), (-52, 27), (-58, 29), (-63.5, 27), (-63.5, 0)], 1, 17.5, I, bevel=1.6, under=1.5, trim=Yl, tw=1.4)
    m.chevrons(m.rect(-61.6, -58.6, 0, 25), w=2.2, fwd=-1)
    m.vent(-57, -53.4, 15.5, 24, slat=I2, step=1.1, axis="y")
    m.bell(-69, 6.6, 8.2, 5.8, 7.0, shell=I, band=I2)
    m.bell(-69, 20.4, 8.2, 5.8, 7.0, shell=I, band=I2)
    m.bell(-67.5, 13.5, 13.6, 2.8, 5.0, shell=I, band=I2)
    # boarding hatch, port flank
    m.paint((np.abs(m.X - 1) < 3) & (m.Y > 30) & (m.Z > 3) & (m.Z < 10), I2)
    m.paint((np.abs(m.X - 1) < 2.2) & (m.Y > 30) & (m.Z > 3) & (m.Z < 9), "dark")
    m.lamp(1, 33, "lamp_amber", 0.6)
    m.anchor("door", 1, 25.5)
    m.edges({I2: I, I: "steel2", Y2: Yl}, 1.0)
    m.anchor("tractor", 4, 0)
    m.nav(-46, 32.4, -60)
    cargo(m, [(-41, 20), (-17, 19), (10, 19)])
    return m


MODELS = {"vx_ship_kestrel": kestrel, "vx_ship_nomad": nomad, "vx_ship_dreadminer": dreadminer, **fine_small.MODELS, **fine_fighters.MODELS, **fine_medium.MODELS, **fine_large.MODELS, **fine_capital.MODELS, **fine_yards.MODELS, **fine_umbra.MODELS, **fine_wartech.MODELS, **fine_corvane.MODELS, **fine_optimus.MODELS, **fine_helix.MODELS, **fine_atlas.MODELS, **fine_tidewright.MODELS, **fine_halcyon.MODELS, **fine_oruun.MODELS, **fine_thessil.MODELS, **fine_cut.MODELS, **fine_classics.MODELS, **fine_wings.MODELS, **fine_cruiser.MODELS}
# how used each ship looks (fine_wear.py): fittings, then wear() settings
USED = {
    "kestrel": (80, dict(dirt=1.2, chips=1.3, rust=0.8)),
    "nomad": (130, dict(dirt=1.25, chips=1.1, rust=0.9)),
    "dreadminer": (150, dict(dirt=1.3, chips=1.3, rust=1.5)),
    "skiff": (40, dict(dirt=1.3, chips=1.3, rust=1.4)), "prospector": (70, dict(dirt=1.3, chips=1.3, rust=1.4)),
    "mule": (80, dict(dirt=0.85, chips=0.9, rust=1.0)), "cutter": (80, dict(dirt=1.4, chips=1.4, rust=1.5)),
    "hound": (60, dict(dirt=1.4, chips=1.5, rust=1.2)), "talon": (50, dict(dirt=1.1, chips=1.3, rust=0.7)),
    "gemini": (70, dict(dirt=1.1, chips=1.2, rust=0.7)), "swift": (36, dict(dirt=1.0, chips=1.1, rust=0.4)),
    "vesper": (26, dict(dirt=0.7, chips=0.8, rust=0.0)), "pilgrim": (70, dict(dirt=1.1, chips=1.1, rust=0.8)),
    "seeker": (90, dict(dirt=1.1, chips=1.0, rust=0.7)), "lifeline": (100, dict(dirt=0.7, chips=1.0, rust=0.6)),
    "eclipse": (70, dict(dirt=1.0, chips=0.9, rust=0.3)), "wraith": (44, dict(dirt=0.8, chips=0.9, rust=0.0)),
    "ghostrunner": (34, dict(dirt=0.9, chips=1.1, rust=0.0)), "nightjar": (44, dict(dirt=0.7, chips=0.8, rust=0.0)),
    "halberd": (110, dict(dirt=1.2, chips=1.4, rust=0.8)), "lancer": (90, dict(dirt=1.2, chips=1.4, rust=0.8)),
    "packhorse": (110, dict(dirt=0.95, chips=1.0, rust=1.2)), "lodestar": (120, dict(dirt=1.0, chips=1.0, rust=1.1)),
    "scrapjaw": (110, dict(dirt=1.4, chips=1.5, rust=1.8)),
    "forge": (90, dict(dirt=1.4, chips=1.3, rust=1.6)), "tender": (120, dict(dirt=1.0, chips=1.0, rust=0.6)),
    "harrow": (110, dict(dirt=1.3, chips=1.4, rust=0.8)), "paragon": (170, dict(dirt=1.1, chips=1.3, rust=0.7)),
    "bastion": (170, dict(dirt=1.3, chips=1.4, rust=1.4)), "monarch": (170, dict(dirt=0.9, chips=1.0, rust=0.5)),
    "leviathan": (170, dict(dirt=1.0, chips=1.1, rust=1.3)), "worldbreaker": (200, dict(dirt=1.4, chips=1.4, rust=1.6)),
    "sparrow": (44, dict(dirt=1.1, chips=1.0, rust=0.6)),
    "barnacle": (70, dict(dirt=1.2, chips=1.2, rust=1.3)), "stevedore": (120, dict(dirt=1.1, chips=1.1, rust=1.2)),
    "sojourn": (90, dict(dirt=0.7, chips=0.8, rust=0.3)),
    "outrider": (36, dict(dirt=0.55, chips=0.8, rust=0.3)), "gaff": (40, dict(dirt=1.5, chips=1.6, rust=1.6)),
    **fine_umbra.USED,
    **fine_wartech.USED, **fine_corvane.USED, **fine_optimus.USED, **fine_helix.USED, **fine_atlas.USED, **fine_tidewright.USED, **fine_halcyon.USED, **fine_oruun.USED, **fine_thessil.USED, **fine_cut.USED, **fine_classics.USED, **fine_wings.USED, **fine_cruiser.USED,
}


def aged(name):
    """The whole ship as it looks in a shop, worn."""
    return fine_works.build(name, MODELS[name], *USED[name[8:]])[0][1]


def main(args):
    for n in [a for a in args if not a.startswith("--")] or MODELS:
        m, man = fine_works.export(n, MODELS[n], *USED[n[8:]])
        print("%-20s %dx%dx%d @ %.3f, anchors %s" % (n, m.sx, m.sy, m.sz, m.f, {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
