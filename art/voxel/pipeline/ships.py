"""Beltbreaker ships and drones (voxel): the premium starter ship and the
three autonomous drone types. Run from the repo root:

    python3 art/voxel/pipeline/ships.py [name ...]

Everything faces +x. Port (+y) carries the red lamp, starboard (-y) the green.
The game sees these straight from above, so the design work is in the
silhouette, the height steps (cast shadows from the upper-left sun) and the
top-surface colour pattern; the Blender 3/4 preview is for review.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import kit_ships as K  # noqa: E402


# ------------------------------------------------------------ prospector


def prospector():
    m = V.Model(52, 36, 18)
    # Height plan (voxels, 1.5 wu each): skirt 4, radiator wings 5-6, pods 10,
    # hull 10 (nose steps 9 / 8), shoulder plates 11, deck 12, canopy frame
    # 13, spine 14 with fins 15, hatch 15, dish 16, antenna lamp 17.
    x, y = m.xy()
    ay = np.abs(y)
    # --- symmetric hull, built on the +y (port) half, mirrored later -----
    m.polygon([(-19, -8), (10, -8.8), (20.6, -4.8), (20.6, 4.8), (10, 8.8), (-19, 8)], 0, 4, "gunmetal")
    m.polygon([(-18, -7.2), (9, -8), (19.4, -4), (19.4, 4), (9, 8), (-18, 7.2)], 2, 10, "white")
    K.cut_above(m, x > 15, 9)                       # stepped nose plates
    K.cut_above(m, x > 17.6, 8)
    h = m.heights()
    # skirt rim: dark lip with rivets where it shows past the hull
    skirt = (h == 4)
    m.paint_top(skirt & (np.mod(np.floor(x + m.cx), 3) == 0), "steel2")
    hull = h >= 8
    # panel seams and a longitudinal seam on the hull top
    K.seam_x(m, [-12.5, -6.5, 0.5, 6.5], hull & (ay > 5.5))
    K.seam_y(m, [6.5], hull & (x > 1) & (x < 15))
    # nose: orange cap, darker chevron tip, steel plate seam
    m.paint_top((x > 15) & (x < 19.4), "orange")
    m.paint_top((x > 17.6) & (ay < 4.2), "orange2")
    m.paint_top((x > 15) & (x < 16) & (ay < 4), "steel2")
    K.chevrons(m, 18, -3, 19.4, 3, period=1, a="orange", b="orange2")
    # orange livery plates on the rear shoulders, raised one voxel
    m.box(-17, 5.4, 10, -3.2, 7.0, 10.9, "orange")
    m.box(-17, -7.0, 10, -3.2, -5.4, 10.9, "orange")
    m.paint_top((x > -4.2) & (x < -3) & (ay > 5.4) & (ay < 7.2), "orange2")
    m.paint_top((x > -17) & (x < -3) & (ay > 6.2) & (ay < 7.2) & (np.mod(np.floor(x + m.cx), 2) == 0), "orange2")
    K.chevrons(m, -17, 5.4, -14.4, 7.0, yc=6.2, a="hazard", b="hazard_k", point=-1)
    K.chevrons(m, -17, -7.0, -14.4, -5.4, yc=-6.2, a="hazard", b="hazard_k", point=-1)
    # upper deck with panel seams
    m.polygon([(-16, -5.2), (6, -5.6), (8.4, -4.4), (8.4, 4.4), (6, 5.6), (-16, 5.2)], 10, 11.9, "white")
    deck = m.heights() == 12
    K.seam_x(m, [-9.5, 3.5], deck)
    K.seam_y(m, [4.5, -4.5], deck & (x > -3), "white2")
    K.rivets(m, -2.8, -4.4, 6.2, 4.4, "white2", step=2)
    # canopy: steel body, raised frame and mullions, recessed glass panes
    can = [(7, -4.4), (12.8, -4.4), (15.2, -2.4), (15.2, 2.4), (12.8, 4.4), (7, 4.4)]
    m.polygon(can, 9, 11.9, "steel")
    cm = (m.heights() == 12) & (x > 6.9)
    m.paint_top(cm, "glass")
    edge = cm & ~(np.roll(cm, 1, 0) & np.roll(cm, -1, 0) & np.roll(cm, 1, 1) & np.roll(cm, -1, 1))
    frame = edge | (cm & ((np.abs(x - 10.5) < 0.5) | (np.abs(x - 13.5) < 0.5) | (ay < 0.6)))
    K.raise_top(m, frame, "white2")
    for yy in (-1.5, 1.5):                          # softly lit cockpit
        K.paint(m, 14.5, yy, "window_dim")
    K.paint(m, 12.0, 2.5, "window_dim")
    # dorsal spine: steel block, louvred side vents, radiator fins, hatch
    m.box(-15.2, -3.2, 12, -3, 3.2, 13.9, "steel")
    K.vent(m, -14.6, 2.4, -3.6, 3.2, axis="x")
    K.vent(m, -14.6, -3.2, -3.6, -2.4, axis="x")
    m.box(-14, -2, 14, -10, 2, 14.9, "white2")
    K.outline_top(m, K.rect_mask(m, -14, -2, -10, 2), "steel2")
    m.paint_top(K.rect_mask(m, -12.5, -0.6, -11.5, 0.6), "dark")      # hatch handle
    fins = K.rect_mask(m, -9, -2, -4, 2) & (np.mod(np.floor(x + m.cx), 2) == 0)
    K.raise_top(m, fins, "radiator")
    m.paint_top(K.rect_mask(m, -9, -2, -4, 2) & ~fins, "gunmetal2")
    # shoulder pipes with clamps
    K.line(m, [(-2.5, 6.5), (6.5, 6.5), (8.5, 5.5)], 10, "pipe")
    K.line(m, [(-2.5, 7.4), (5.0, 7.4)], 10, "copper")
    for xx in (-1.5, 1.5, 4.5):
        K.v(m, xx, 6.5, 11, "gunmetal2")
    # engine pod on a pylon: banded body, orange top stripe, hazard collar
    m.box(-18.4, 6.8, 3, -13, 9.2, 7.9, "gunmetal2")
    m.paint_top(K.rect_mask(m, -18, 7, -13.4, 9) & (np.mod(np.floor(x + m.cx), 2) == 0), "steel2")
    K.engine_pod(m, -26, -11.2, 12.0, 5.0, 4.4)
    x, y = m.xy()
    m.paint_top((x > -19) & (x < -11.2) & (np.abs(y - 12) < 1.1), "orange")
    m.paint_top((x > -19) & (x < -11.2) & (np.abs(y - 12) > 1.1) & (np.abs(y - 12) < 2.1), "orange2")
    pod_top = (x > -19) & (x < -11.2) & (np.abs(y - 12) >= 2.1) & (np.abs(y - 12) < 4.4)
    m.paint_top(pod_top & (np.abs(x + 15.5) < 0.5), "white2")                # band seam
    m.paint_top(pod_top & (np.abs(y - 12) > 3.2) & (np.mod(np.floor(x + m.cx), 2) == 0), "steel2")
    m.paint_top((x > -12.2) & (np.abs(y - 12) < 3.2) & (x < -11.2), "dark")   # intake
    K.hazard(m, -23, 9.4, -21.4, 14.6, period=1)
    # swept radiator wing: ribbed panels, orange leading edge, steel tip
    m.polygon([(-8.8, 7.2), (3.2, 7.6), (-2.8, 17.4), (-8.8, 17.4)], 2, 5.9, "radiator")
    x, y = m.xy()
    rad = (x > -9) & (x < 3.4) & (y > 7.8) & (m.heights() == 6)
    K.cut_above(m, rad & (np.mod(np.floor(y + m.cy), 2) == 1), 5)
    m.paint_top(rad & (np.mod(np.floor(y + m.cy), 2) == 1), "steel2")
    m.paint_top(rad & (np.mod(np.floor(y + m.cy), 2) == 0) & (np.mod(np.floor(x + m.cx), 4) == 0), "white2")
    wing = (x > -9) & (y > 7.8) & (m.heights() >= 5)
    lead = wing & ~np.roll(wing, -1, 0)
    m.paint_top(lead | np.roll(lead, -1, 0), "orange")
    m.paint_top(wing & (y > 16), "steel")
    m.paint_top(wing & (x < -8), "gunmetal2")
    m.mirror_y()

    # --- asymmetric kit --------------------------------------------------
    # forward mining laser under the nose: barrel, focusing rings, hot tip
    m.cylinder((17, 0, 4), 2.0, 8.0, "x", "gunmetal")
    m.cylinder((19.5, 0, 4), 2.8, 1.0, "x", "steel")
    m.cylinder((22.0, 0, 4), 2.5, 0.8, "x", "steel2")
    m.cylinder((24.2, 0, 4), 1.7, 1.8, "x", "gunmetal2")
    K.paint(m, 25.5, 0.5, "laser")
    K.paint(m, 25.5, -0.5, "ember")
    K.paint(m, 24.5, 0.5, "ember")
    m.anchor("muzzle", 26.0, 0.0)
    # tractor emitter on a starboard boom: steel rim, dark ring, dim lens, core
    m.box(7, -10.8, 0, 12, -8.2, 5.6, "gunmetal")
    K.hazard(m, 7, -10.8, 11, -8.2, period=1)
    tc = (13.2, -12.8)
    m.cylinder((tc[0], tc[1], 0), 3.5, 7.0, "z", "steel")
    x, y = m.xy()
    rr = np.hypot(x - tc[0], y - tc[1])
    K.cut_above(m, rr < 2.6, 5)
    m.paint_top(rr < 2.6, "gunmetal2")
    m.paint_top(rr < 1.6, "tractor_dim")
    K.stack(m, tc[0], tc[1], "tractor")
    m.paint_top((rr >= 2.6) & (rr < 3.5) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 3) == 0), "steel2")
    m.anchor("tractor", tc[0], tc[1])
    # port equipment box (ore sampler): orange cap, vents, hazard corner
    m.box(7, 8.2, 0, 13.2, 11.2, 8.5, "gunmetal")
    m.box(7.6, 8.6, 9, 12.6, 10.8, 9.9, "orange")
    K.vent(m, 8, 9, 10.4, 10.4, slat="orange2", gap="dark", axis="x")
    K.paint(m, 12.0, 10.0, "orange2")
    # sensor dish behind the canopy: raised rim, dark well, feed horn
    dc = (-0.5, 0.0)
    K.v(m, dc[0], dc[1], 12, "steel")
    K.v(m, dc[0], dc[1], 13, "steel")
    m.cylinder((dc[0], dc[1], 14), 3.0, 0.9, "z", "white2")
    x, y = m.xy()
    rr = np.hypot(x - dc[0], y - dc[1])
    K.raise_top(m, (rr > 2.1) & (rr <= 3.0) & (m.heights() == 15), "white")
    m.paint_top((rr < 1.4), "steel2")
    K.stack(m, dc[0], dc[1], "dark")
    # antenna mast with struts and an amber lamp (core + dim neighbours)
    for k in range(12, 16):
        K.v(m, 2.5, -3.5, k, "steel")
    K.line(m, [(2.5, -3.5), (4.5, -4.5)], 12, "steel2")
    K.line(m, [(2.5, -3.5), (0.5, -4.5)], 12, "steel2")
    K.v(m, 2.5, -3.5, 16, "lamp_amber")
    K.v(m, 3.5, -3.5, 15, "window_dim")
    K.v(m, 1.5, -3.5, 15, "window_dim")
    m.anchor("lights", 2.5, -3.5)
    # hazard chevrons on the rear deck edge, pointing aft
    K.chevrons(m, -16, -5, -14.6, 5, point=-1)
    # navigation lamps on the wing tips (port red, starboard green)
    for s, core, dim in ((1, "lamp_red", "lamp_red_dim"), (-1, "lamp_green", "lamp_green_dim")):
        K.stack(m, -6.5, 16.5 * s, "steel")
        K.glow(m, -6.5, 16.5 * s, core, dim)
        m.anchor("lights", -6.5, 16.5 * s)
    for s in (1, -1):
        m.anchor("engine", -26.0, 12.0 * s)
    return m


# --------------------------------------------------------------- drones


def thruster(m, x0, x1, y, z1, w=1.2, body="steel2"):
    """Small drone thruster block: body, rim lip, recessed core + dim halo."""
    m.box(x0 + 1, y - w, 0, x1, y + w, z1, body)
    m.box(x0, y - w - 0.4, 0, x0 + 1, y + w + 0.4, z1 + 0.6, "engine_rim")
    x, yy = m.xy()
    mouth = (x < x0 + 1) & (np.abs(yy - y) < w - 0.2)
    K.cut_above(m, mouth, int(z1))
    m.paint_top(mouth, "engine_dim")
    K.paint(m, x0 + 0.5, y, "engine")
    m.paint_top((x > x1 - 1) & (np.abs(yy - y) <= w), "gunmetal2")


def drone_miner():
    m = V.Model(20, 18, 10)
    body = [(-6, -5), (3, -6), (7, -3), (7, 3), (3, 6), (-6, 5)]
    m.polygon(body, 0, 2.4, "gunmetal")
    m.polygon([(-5.2, -4.2), (2.6, -5.2), (6, -2.4), (6, 2.4), (2.6, 5.2), (-5.2, 4.2)], 2, 5.9, "white")
    x, y = m.xy()
    m.paint_top((m.heights() == 2) & (np.mod(np.floor(x + m.cx), 2) == 0), "steel2")   # chassis rivets
    sh = m.heights() == 6
    K.seam_x(m, [-4.5], sh)
    m.paint_top(sh & (x > 4), "white2")
    # teal top plate, raised, with trim, vents and a sensor eye
    m.box(-3.6, -2.4, 6, 2.6, 2.4, 6.9, "teal")
    K.outline_top(m, K.rect_mask(m, -3.6, -2.4, 2.6, 2.4), "teal2")
    K.vent(m, -3.0, -1.6, -1.6, 1.6, slat="teal2", gap="dark", axis="x")
    K.rivets(m, -5, -4, 5, 4, "white2", step=2)
    m.box(0.4, -1.2, 7, 2.6, 1.2, 7.9, "gunmetal")
    K.paint(m, 2.0, 0.5, "window")
    K.paint(m, 2.0, -0.5, "window_dim")
    K.paint(m, 1.0, 0.5, "window_dim")
    # cutter laser forward: barrel, ring, hot tip
    m.cylinder((5.5, 0, 3), 1.6, 4.0, "x", "steel")
    m.cylinder((7.6, 0, 3), 2.0, 0.8, "x", "gunmetal2")
    K.paint(m, 9.5, 0.5, "laser")
    K.paint(m, 9.5, -0.5, "ember")
    m.anchor("muzzle", 10.0, 0)
    for s in (1, -1):
        # side mining claws with teal jaws
        m.box(2, 5.2 * s - 1, 0, 7, 5.2 * s + 1, 3.6, "gunmetal2")
        m.paint_top(K.rect_mask(m, 2, 5.2 * s - 1, 7, 5.2 * s + 1) & (np.mod(np.floor(x + m.cx), 2) == 0), "steel2")
        m.box(7, 6.0 * s - 0.6, 0, 8.6, 6.0 * s + 0.6, 2.6, "teal")
        K.v(m, 8.5, 6.0 * s, 2, "teal2")
        # twin rear thrusters
        thruster(m, -10, -5, 3.5 * s, 4)
        m.anchor("engine", -10.0, 3.5 * s)
    K.stack(m, -2.5, 2.5, "lamp_amber")
    m.anchor("lights", -2.5, 2.5)
    return m


def drone_collector():
    m = V.Model(22, 18, 10)
    c = -0.6
    # round shell: dark chassis ring, white dome, blue band, ribbed cap
    m.cylinder((c, 0, 0), 7.2, 2.0, "z", "gunmetal")
    m.ellipsoid((c, 0, 1), (6.4, 6.4, 6.8), "white")
    x, y = m.xy()
    r = np.hypot(x - c, y)
    h = m.heights()
    m.paint_top((r > 6.4) & (h == 2) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 2) == 0), "steel2")
    m.paint_top((r > 2.6) & (r < 4.4) & (h >= 5), "blue")
    m.paint_top((r >= 4.4) & (r < 5.0) & (h >= 4), "steel2")
    ang = np.arctan2(y, x - c)
    spokes = (np.abs(np.sin(2 * ang)) < 0.18) & (r > 2.6) & (r < 4.4)
    m.paint_top(spokes, "blue2")
    m.paint_top(r <= 2.6, "white2")
    K.raise_top(m, r < 1.6, "steel")
    # flared tractor funnel forward: ribbed steel lips, dark throat, glow
    m.polygon([(4, -2.8), (10.8, -7.2), (10.8, 7.2), (4, 2.8)], 0, 5.8, "steel")
    m.polygon([(5.2, -1.8), (10.8, -5.2), (10.8, 5.2), (5.2, 1.8)], 1.5, 5.8, 0)
    m.polygon([(5.2, -1.8), (10.8, -5.2), (10.8, 5.2), (5.2, 1.8)], 0, 1.4, "gunmetal2")
    x, y = m.xy()
    lip = (m.heights() == 6) & (x > 4)
    m.paint_top(lip & (np.mod(np.floor(x + m.cx), 2) == 0), "steel2")
    m.paint_top(lip & (x > 9.6), "blue2")
    throat = (m.heights() == 2) & (x > 5) & (x < 8) & (np.abs(y) < 1.6)
    m.paint_top(throat, "tractor_dim")
    K.stack(m, 6.0, 0.5, "tractor")
    K.paint(m, 6.0, -0.5, "tractor_dim")
    m.anchor("tractor", 10.6, 0)
    # cargo pod on the back: hazard-striped hatch with seams
    m.box(-10.8, -4, 0, -5.2, 4, 5.9, "gunmetal")
    m.box(-10, -3.2, 6, -6, 3.2, 6.9, "steel")
    K.outline_top(m, K.rect_mask(m, -10, -3.2, -6, 3.2), "steel2")
    m.paint_top(K.rect_mask(m, -10, -0.4, -6, 0.4), "gunmetal2")
    K.chevrons(m, -10.8, -4, -10, 4, point=-1, period=1)
    for s in (1, -1):
        thruster(m, -10.8, -4.6, 5.8 * s, 3.8, w=1.0)
        m.anchor("engine", -10.8, 5.8 * s)
    K.stack(m, c, 0, "lamp_amber")
    m.anchor("lights", c, 0)
    return m


def drone_robot():
    m = V.Model(20, 20, 10)
    # four splayed legs with pistons and clamp feet (body overlaps them)
    for sx in (1, -1):
        for sy in (1, -1):
            K.line(m, [(2.4 * sx, 3.6 * sy), (6.4 * sx, 7.6 * sy)], 3, "gunmetal2", thick=1)
            K.line(m, [(2.9 * sx, 3.1 * sy), (6.9 * sx, 7.1 * sy)], 3, "gunmetal", thick=1)
            K.line(m, [(3.4 * sx, 3.2 * sy), (5.6 * sx, 5.6 * sy)], 4, "pipe")
            m.box(6.4 * sx - 1.4, 7.6 * sy - 1.4, 0, 6.4 * sx + 1.4, 7.6 * sy + 1.4, 2.9, "rust2")
            K.v(m, 7.2 * sx, 8.4 * sy, 3, "gunmetal")
            K.v(m, 5.6 * sx, 6.8 * sy, 3, "steel")
    # armoured body: dark chassis, rust armour, raised white keel stripe
    m.box(-5.6, -5.2, 0, 5.2, 5.2, 5.9, "gunmetal")
    m.box(-4.8, -4.4, 4, 4.4, 4.4, 7.9, "rust")
    K.rivets(m, -4.8, -4.4, 4.4, 4.4, "rust2", step=2)
    K.vent(m, -2.6, 1.6, 2.6, 3.4, slat="rust2", gap="dark", axis="x")
    K.vent(m, -2.6, -3.4, 2.6, -1.6, slat="rust2", gap="dark", axis="x")
    m.box(-4.8, -0.8, 8, 4.4, 0.8, 8.9, "white")
    m.paint_top(K.rect_mask(m, -1, -0.8, 0, 0.8), "white2")
    K.chevrons(m, -4.8, -4.4, -3.2, 4.4, point=-1, period=1)
    # sensor head with a framed visor
    m.box(4, -2.6, 2, 8, 2.6, 6.9, "white")
    m.paint_top(K.rect_mask(m, 6.6, -2, 7.6, 2), "glass")
    K.paint(m, 7.5, 0.5, "window_dim")
    K.paint(m, 7.5, -0.5, "window_dim")
    m.paint_top(K.rect_mask(m, 4, -2.6, 5, 2.6), "white2")
    # shoulder mounts for the drill arms (separate sprite)
    for s in (1, -1):
        m.box(0.8, 4.4 * s - 1.2, 4, 3.6, 4.4 * s + 1.2, 8.9, "steel")
        K.outline_top(m, K.rect_mask(m, 0.8, 4.4 * s - 1.2, 3.6, 4.4 * s + 1.2), "gunmetal2")
        m.anchor("arm", 2.2, 4.8 * s)
    K.stack(m, -2.5, 2.5, "lamp_amber")
    m.anchor("lights", -2.5, 2.5)
    m.parts = {"arm": {"sprite": "vx_drone_robot_arm", "mounts": "arm", "mirror_starboard": True}}
    return m


def drone_robot_arm():
    m = V.Model(18, 6, 8)
    # shoulder joint housing, rust forearm with a piston, fluted drill bit
    m.cylinder((-7, 0, 0), 2.6, 7.0, "z", "gunmetal")
    m.box(-8.8, -2.8, 0, -5, 2.8, 6.9, "gunmetal")
    m.paint_top(K.rect_mask(m, -8.8, -2.8, -5, 2.8) & (np.mod(np.floor(m.xy()[0] + m.cx), 2) == 0), "gunmetal2")
    m.box(-5, -2, 1, 1.5, 2, 5.9, "rust")
    m.paint_top(K.rect_mask(m, -5, -0.5, 1.5, 0.5), "rust2")
    K.line(m, [(-4.5, 1.5), (0.5, 1.5)], 6, "pipe")
    K.rivets(m, -5, -2, 1.5, 2, "rust2", step=2)
    m.cylinder((1.0, 0, 3.4), 2.6, 1.2, "x", "gunmetal2")
    m.cylinder((2.2, 0, 3.4), 2.4, 6.6, "x", "steel", r2=0.4)
    x, y = m.xy()
    m.paint_top((x > 2.2) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 3) == 0), "brass")
    K.stack(m, -7, 0, "lamp_amber")
    # shoulder pivot in sprite-local game px (centre of the joint)
    m.extra = {"pivot": [round(-7.0 * V.VOXEL, 2), 0.0]}
    m.anchor("tip", 9.0, 0)
    return m


MODELS = {
    "vx_ship_prospector": prospector,
    "vx_drone_miner": drone_miner,
    "vx_drone_collector": drone_collector,
    "vx_drone_robot": drone_robot,
    "vx_drone_robot_arm": drone_robot_arm,
}


def main(names):
    for n in names or MODELS:
        m = MODELS[n]()
        man = m.export(n)
        h = m.heights()
        print("%-22s %dx%d voxels, max h %d, anchors %s" % (n, m.sx, m.sy, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
