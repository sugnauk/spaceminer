"""Beltbreaker HD-2D ships and drones.

Builds and renders, top-down and facing +X:
  ship_prospector    premium starter mining ship (white/orange over gunmetal)
  drone_miner        quad-thruster prospecting drone   (accent #76e4ca teal)
  drone_collector    cargo-scoop drone with tractor     (accent #6fbcff blue)
  drone_robot        asteroid crawler body, 6 legs      (accent #f6a573 orange)
  drone_robot_arm    one drill arm, pivot at the shoulder (game animates it)

Run from the repo root:  python3 art/hd2d/pipeline/ships.py [name ...]
Outputs maps + manifests to godot/assets/hd2d/, .blend files to
art/hd2d/source/, lit previews and ships_sheet.png to art/hd2d/previews/.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402,I001
import kit_ships as K  # noqa: E402

GLOW = 3


def mirror_pair(fn):
    """Call fn(s) for s in (+1, -1): build both sides of a symmetric part."""
    out = []
    for s in (1, -1):
        r = fn(s)
        out += r if isinstance(r, list) else [r]
    return out


# ======================================================================
#  Prospector: premium starter mining ship, ~62 x 38 px in a 64 x 40 frame
# ======================================================================


def build_prospector():
    C.reset()
    M = K.fleet_mats()
    rng = random.Random(7)

    # ---- layer 0: gunmetal keel / machinery chassis --------------------
    keel = K.mirror_half([(24, 3.0), (20, 6.0), (10, 8.0), (-21, 8.0), (-26.5, 5.5)])
    K.plate(keel, 0, 3.0, M["gun"], bevel=0.7)

    # ---- layer 1: main hull, white plating split into panels ------------
    hull = K.mirror_half([(24.5, 2.4), (21, 5.6), (12, 7.4), (-16, 7.4), (-20, 5.2)])

    def hull_mat(i, j):
        return M["white2"] if i == 1 else M["white"]
    K.panelled(hull, 3.0, 3.0, hull_mat, cuts_x=(-8.5, 3, 12.5), cuts_y=(0,), gap=0.7, bevel=1.0,
               rng=rng, jitter=0.6)
    # second layer: raised armour plates over the shoulders of the hull
    for s in (1, -1):
        y0, y1 = sorted((3.4 * s, 6.6 * s))
        K.plate(K.chamfer_rect(-7.6, y0, 2.2, y1, 0.8), 5.6, 0.7, M["white"], bevel=0.45)
    # orange shoulder chevrons on the hull flanks
    for s in (1, -1):
        chev = K.ccw([(p[0], p[1] * s) for p in [(11.5, 7.0), (7.5, 7.0), (4.0, 4.6), (8.0, 4.6)]])
        K.plate(chev, 5.8, 0.7, M["orange"], bevel=0.35)
        chev2 = K.ccw([(p[0], p[1] * s) for p in [(-9.0, 7.0), (-14.5, 7.0), (-14.5, 5.2), (-10.8, 5.2)]])
        K.plate(chev2, 5.8, 0.6, M["orange"], bevel=0.3)
    # dorsal spine: raised orange plate running to the cockpit
    spine = K.mirror_half([(12.5, 1.8), (10.5, 2.8), (-7, 2.8), (-10, 1.8)])
    K.plate(spine, 5.8, 1.3, M["orange"], bevel=0.6)
    K.vent(-6.2, -1.5, -1.0, 1.5, 6.9, 4, M["gun"], M["steel"], M["dark"], axis="x", depth=0.5)
    K.vent(4.0, -1.5, 9.4, 1.5, 6.9, 4, M["gun"], M["steel"], M["dark"], axis="x", depth=0.5)
    # rear spine: gunmetal conduit block
    K.plate(K.mirror_half([(-11, 2.4), (-17.5, 2.4), (-18.5, 1.2)]), 5.6, 1.0, M["gun2"], bevel=0.4)
    K.pipe([(-17.5, 1.2, 6.9), (-11.5, 1.2, 6.9)], 0.4, M["brass"])
    K.pipe([(-17.5, -1.2, 6.9), (-11.5, -1.2, 6.9)], 0.4, M["steel"])

    # rear machinery deck (recessed between the engines) -------------------
    K.plate(K.rect(-27.0, -6.0, -17.5, 6.0), 2.2, 1.0, M["gun2"], bevel=0.4)
    K.greebles(rng, -26.5, -5.6, -19.5, 5.6, 3.2, 14, [M["gun"], M["steel"], M["gun2"], M["brass"]],
               smin=0.9, smax=2.0, hmin=0.4, hmax=1.4)
    K.smooth(C.cyl("reactor", 2.5, 1.6, loc=(-22.5, 0, 4.0), material=M["steel"], verts=24, bevel=0.5))
    K.smooth(C.cyl("reactor_core", 1.5, 0.6, loc=(-22.5, 0, 5.0), material=M["hazard"], verts=20, bevel=0.2))
    K.lamp(-22.5, 0, 5.3, 0.6, M["amber"])

    # ---- side pods (sponsons) with forward prongs -------------------------
    def sponson(s):
        objs = []
        P = lambda pts: K.ccw([(p[0], p[1] * s) for p in pts])  # noqa: E731
        frame = P([(18.0, 9.5), (14.5, 15.0), (-12, 15.5), (-19.5, 13.5), (-19.5, 7.0), (12, 7.0)])
        objs.append(K.plate(frame, 0.0, 3.0, M["gun"], bevel=0.6))
        base = P([(17.5, 9.8), (14.0, 14.6), (-12, 15.0), (-19.0, 13.0), (-19.0, 8.2), (12, 8.2)])
        objs += K.panelled(base, 3.0, 2.6,
                           lambda i, j: M["orange"] if i == 2 else (M["white"] if i == 1 else M["white2"]),
                           cuts_x=(-11, 2), gap=0.7, bevel=0.9, rng=rng, jitter=0.4)
        # raised white armour cap on the orange prong
        cap = K.clip_rect(K.inset(base, 1.7), 3.5, 15.0)
        objs.append(K.plate(cap, 5.4, 0.8, M["white"], bevel=0.5))
        # hazard band across the rear of the prong
        hz = K.clip_rect(base, 2.6, 4.2)
        objs.append(K.plate(K.inset(hz, 0.3), 5.6, 0.5, M["hazard"], bevel=0.2))
        # pod hatch with machinery on the middle plate
        y0, y1 = sorted((10.2 * s, 14.0 * s))
        objs.append(K.plate(K.chamfer_rect(-9.8, y0, 0.6, y1, 1.0), 5.4, 0.5, M["gun2"], bevel=0.3))
        objs += K.greebles(rng, -9.3, y0 + 0.4, -3.0, y1 - 0.4, 5.9, 6, [M["steel"], M["gun"], M["white2"]],
                           smin=0.9, smax=1.8, hmin=0.3, hmax=1.0)
        # coolant pipes along the inner edge (pod to engine)
        objs.append(K.pipe([(-21, 8.7 * s, 5.0), (-14, 8.7 * s, 5.7), (10, 8.7 * s, 5.7), (13, 8.2 * s, 5.2)],
                           0.5, M["brass"]))
        # radiator fins, swept back (serrated side silhouette)
        for x0 in (-2.5, -10.0):
            fin = P([(x0, 14.6), (x0 - 2.6, 18.4), (x0 - 7.0, 18.4), (x0 - 4.4, 14.6)])
            objs.append(K.plate(fin, 1.6, 1.2, M["gun"], bevel=0.3))
            for k in range(4):
                xx = x0 - 1.3 - k * 1.05
                objs.append(K.plate(P([(xx + 0.3, 14.9), (xx - 2.1, 18.0), (xx - 2.55, 18.0), (xx - 0.15, 14.9)]),
                                    2.8, 0.45, M["steel"], bevel=0.12))
            objs.append(K.plate(P([(x0 - 2.5, 18.0), (x0 - 2.7, 18.4), (x0 - 7.0, 18.4), (x0 - 6.8, 18.0)]),
                                2.8, 0.6, M["orange"], bevel=0.15))
        # engine pylon and engine
        y0, y1 = sorted((8.0 * s, 14.5 * s))
        objs.append(K.plate(K.rect(-22.0, y0, -18.0, y1), 3.0, 2.8, M["gun2"], bevel=0.45))
        objs += K.engine(-29.8, 11.3 * s, 5.0, 3.3, 11.0, M["steel"], M["gun2"], M["engine"], M["bell"])
        objs.append(K.plate(K.rect(-23.8, y0 + 0.3, -22.6, y1 - 0.3), 7.0, 1.0, M["orange"], bevel=0.35))
        # nav lamps: prong tip and rear outer corner
        objs.append(K.lamp(16.6, 11.4 * s, 5.7, 0.8, M["amber"]))
        objs.append(K.lamp(-17.6, 13.0 * s, 5.7, 0.75, M["amber"]))
        return objs
    mirror_pair(sponson)

    # ---- cockpit -----------------------------------------------------------
    cab = K.mirror_half([(22.5, 2.6), (20.0, 5.0), (13.0, 5.6), (11.5, 4.0)])
    K.plate(cab, 6.0, 1.8, M["white"], bevel=0.8)
    canopy = K.mirror_half([(22.0, 1.8), (20.0, 3.9), (15.5, 4.3), (14.6, 2.6)])
    K.plate(canopy, 7.6, 0.9, M["glass"], bevel=0.5)
    # glowing windscreen panes (three across the front) + side ports
    K.plate(K.rect(20.7, -1.2, 21.8, 1.2), 8.2, 0.5, M["window"], bevel=0.15)
    for s in (1, -1):
        K.plate(K.ccw([(p[0], p[1] * s) for p in [(20.6, 1.7), (19.6, 3.5), (18.6, 3.5), (19.6, 1.7)]]),
                8.2, 0.5, M["window"], bevel=0.12)
        for x in (16.0, 17.6):
            K.smooth(C.box(f"port{x}{s}", (1.0, 0.7, 0.4), loc=(x, 3.95 * s, 8.4), material=M["window"], bevel=0.1))
    # cockpit roof hatch + beacon
    K.plate(K.chamfer_rect(15.4, -1.4, 18.6, 1.4, 0.6), 8.5, 0.5, M["white2"], bevel=0.25)
    K.lamp(17.0, 0, 9.1, 0.45, M["red"])

    # ---- forward mining laser ---------------------------------------------
    K.plate(K.mirror_half([(26.5, 1.9), (22.5, 2.5), (21.5, 1.6)]), 4.0, 1.3, M["gun"], bevel=0.4)
    K.hbar(21.0, 27.2, 0, 5.4, 1.4, M["steel"], verts=20, bevel=0.3)
    K.hbar(23.6, 24.6, 0, 5.4, 1.75, M["orange"], verts=20, bevel=0.2)
    K.hbar(25.4, 26.2, 0, 5.4, 1.6, M["laser"], verts=20, bevel=0.15)   # glowing focusing coil
    K.hbar(26.8, 28.6, 0, 5.4, 1.35, M["gun2"], verts=20, bevel=0.2, r2=0.95)
    C.sphere("laser_lens", 1.05, loc=(28.8, 0, 5.4), material=M["laser"], seg=16, scale=(1.0, 1, 1))
    for s in (1, -1):  # focusing rails
        K.hbar(21.5, 27.0, 1.8 * s, 4.9, 0.4, M["brass"], verts=8, bevel=0.05)

    # ---- tractor emitter on the starboard (image-down) prong ---------------
    tx, ty = 9.0, -11.6
    K.smooth(C.cyl("tractor_mount", 2.5, 1.2, loc=(tx, ty, 6.2), material=M["gun"], verts=24, bevel=0.4))
    K.ring(tx, ty, 7.0, 1.6, 0.55, M["tractor"])
    K.smooth(C.cyl("tractor_lens", 1.0, 0.4, loc=(tx, ty, 6.9), material=M["dark"], verts=20, bevel=0.1))
    K.lamp(tx, ty, 7.0, 0.45, M["tractor"])
    # sensor dish + antenna boom (port prong)
    K.smooth(C.cyl("dish_ring", 2.3, 0.8, loc=(9.0, 11.6, 6.2), material=M["gun"], verts=24, bevel=0.3))
    K.dome(9.0, 11.6, 6.3, 1.9, M["steel"], sz=0.45)
    K.dome(9.0, 11.6, 6.6, 0.75, M["gun"], sz=0.8)
    K.hbar(3.0, 8.0, 11.6, 6.4, 0.3, M["steel"], verts=8, bevel=0)
    K.lamp(3.0, 11.6, 6.4, 0.4, M["green"])

    anchors = {
        "engine": [(-30.6, 11.3), (-30.6, -11.3)],
        "muzzle": [(29.9, 0.0)],
        "tractor": [(tx, ty)],
        "lights": [(16.6, 11.4), (16.6, -11.4), (-17.6, 13.0), (-17.6, -13.0), (17.0, 0.0), (-22.5, 0.0)],
    }
    return 64, 40, anchors, {}


# ======================================================================
#  Drones
# ======================================================================


def build_miner():
    """Mining drone: compact quad-thruster prospector with a small laser."""
    C.reset()
    M = K.fleet_mats()
    paint, glow = K.accent_mats("miner", K.srgb("#76e4ca"))
    # four lift pods on diagonal struts; the rear pair also carry main nozzles
    pods = [(5.0, 7.0), (5.0, -7.0), (-6.0, 7.0), (-6.0, -7.0)]
    for (px, py) in pods:
        a = math.atan2(py, px)
        L = math.hypot(px, py)
        C.box(f"arm{px}{py}", (L, 1.8, 1.2), loc=(px / 2, py / 2, 2.0), material=M["gun2"], bevel=0.35,
              rot=(0, 0, a))
    for s in (1, -1):
        K.engine(-11.6, 7.0 * s, 2.6, 1.35, 4.2, M["steel"], M["gun2"], M["engine"], M["bell"])
    for (px, py) in pods:
        K.smooth(C.cyl(f"pod{px}{py}", 2.9, 2.0, loc=(px, py, 2.6), material=M["gun"], verts=24, bevel=0.5))
        K.ring(px, py, 3.7, 2.15, 0.55, paint)
        K.smooth(C.cyl(f"fan{px}{py}", 1.6, 0.4, loc=(px, py, 3.6), material=M["dark"], verts=20, bevel=0.1))
        for k in range(3):   # fan blades
            ang = k * math.pi / 3 + 0.4
            C.box(f"bl{px}{py}{k}", (3.0, 0.45, 0.2), loc=(px, py, 3.85), material=M["steel"], bevel=0, rot=(0, 0, ang))
        K.smooth(C.cyl(f"hub{px}{py}", 0.65, 0.6, loc=(px, py, 4.0), material=glow, verts=12, bevel=0.15))
    # body: armoured hexagonal shell, white with a teal chevron
    body = K.mirror_half([(8.0, 2.4), (5.0, 4.8), (-5.0, 4.8), (-7.5, 2.8)])
    K.plate(body, 1.2, 3.0, M["gun"], bevel=0.5)
    top = K.inset(body, 0.7)
    K.panelled(top, 4.2, 1.4, lambda i, j: M["white"] if i != 0 else M["white2"], cuts_x=(-3.2,), gap=0.6,
               bevel=0.7)
    for s in (1, -1):
        K.plate(K.ccw([(p[0], p[1] * s) for p in [(1.2, 0.0), (-1.0, 3.9), (-2.6, 3.9), (-0.4, 0.0)]]), 5.6, 0.5,
                paint, bevel=0.2)
    # sensor eye toward the nose + rear vent
    K.dome(4.6, 0, 5.4, 1.4, M["glass"], sz=0.6)
    K.lamp(5.0, 0, 6.0, 0.55, glow)
    K.vent(-6.4, -1.8, -3.9, 1.8, 5.2, 3, M["gun"], M["steel"], M["dark"], axis="x", depth=0.6)
    # mining laser on a chin mount
    K.plate(K.rect(6.5, -1.5, 9.0, 1.5), 2.6, 1.6, M["gun2"], bevel=0.35)
    K.hbar(7.0, 11.8, 0, 3.6, 0.95, M["steel"], verts=16, bevel=0.2)
    K.hbar(9.0, 9.9, 0, 3.6, 1.25, paint, verts=16, bevel=0.15)
    C.sphere("tip", 0.85, loc=(12.0, 0, 3.6), material=M["laser"], seg=12)
    anchors = {
        "engine": [(-12.2, 7.0), (-12.2, -7.0)],
        "muzzle": [(12.9, 0.0)],
        "lights": [(5.0, 0.0), (5.0, 7.0), (5.0, -7.0), (-6.0, 7.0), (-6.0, -7.0)],
    }
    return 28, 24, anchors, {"accent": "#76e4ca"}


def build_collector():
    """Collector drone: forward tractor funnel, cargo pod, twin rear thrusters."""
    C.reset()
    M = K.fleet_mats()
    paint, glow = K.accent_mats("collector", K.srgb("#6fbcff"))
    # chassis
    chassis = K.mirror_half([(4, 6.5), (-9, 6.5), (-12, 4)])
    K.plate(chassis, 0.8, 2.6, M["gun"], bevel=0.5)
    # cargo pod (rounded, white with blue straps) on the back
    K.hbar(-11.0, 1.0, 0, 4.4, 4.2, M["white"], verts=24, bevel=0.6)
    for x in (-8.4, -4.2):
        K.hbar(x - 0.55, x + 0.55, 0, 4.4, 4.45, paint, verts=24, bevel=0.15)
    K.vent(-2.6, -1.6, 0.4, 1.6, 7.6, 3, M["gun"], M["steel"], M["dark"], axis="x", depth=0.5)
    K.plate(K.chamfer_rect(-11.6, -2.2, -10.4, 2.2, 0.3), 2.0, 4.4, M["hazard"], bevel=0.3)
    # side thrusters on short pylons
    for s in (1, -1):
        y0, y1 = sorted((6.2 * s, 9.2 * s))
        K.plate(K.rect(-10, y0, -3.5, y1), 1.5, 2.4, M["gun2"], bevel=0.35)
        K.engine(-14.0, 9.0 * s, 3.4, 2.2, 7.0, M["steel"], M["gun2"], M["engine"], M["bell"])
        K.lamp(-7.6, 9.0 * s, 5.7, 0.75, glow)
    # scoop funnel: white flared jaws opening forward with blue lips
    for s in (1, -1):
        P = lambda pts: K.ccw([(p[0], p[1] * s) for p in pts])  # noqa: E731
        K.plate(P([(14.0, 11.8), (10.0, 12.3), (1.5, 6.8), (2.5, 3.5), (13.3, 8.8)]), 1.2, 3.6, M["white"], bevel=0.8)
        K.plate(P([(14.3, 11.8), (12.5, 12.1), (11.7, 8.6), (13.5, 8.8)]), 4.6, 0.8, paint, bevel=0.3)
        K.plate(P([(10.0, 11.0), (8.0, 10.2), (9.4, 9.4)]), 4.6, 0.5, M["hazard"], bevel=0.2)
        K.pipe([(3.0, 5.6 * s, 5.0), (8.5, 8.6 * s, 5.0)], 0.35, M["steel"])
    # funnel throat (dark) and tractor ring
    K.plate(K.mirror_half([(13.0, 8.2), (5.0, 3.6), (2.0, 3.0)]), 0.5, 1.2, M["gun2"], bevel=0.3)
    for k in range(3):   # throat ribs
        xx = 4.5 + k * 2.8
        K.plate(K.rect(xx, -(3.4 + k * 1.5), xx + 0.7, 3.4 + k * 1.5), 1.7, 0.5, M["steel"], bevel=0.15)
    K.ring(6.5, 0, 2.4, 2.4, 0.65, M["tractor"])
    K.smooth(C.cyl("tlens", 1.6, 0.4, loc=(6.5, 0, 2.0), material=M["gun"], verts=20, bevel=0.1))
    K.lamp(6.5, 0, 2.4, 0.7, M["tractor"])
    # sensor dome on top of the pod
    K.dome(-6.3, 0, 8.4, 1.0, M["glass"], sz=0.6)
    K.lamp(-6.3, 0, 8.8, 0.45, glow)
    anchors = {
        "engine": [(-14.6, 9.0), (-14.6, -9.0)],
        "tractor": [(6.5, 0.0)],
        "lights": [(-7.6, 9.0), (-7.6, -9.0), (-6.3, 0.0)],
    }
    return 32, 26, anchors, {"accent": "#6fbcff"}


ROBOT_SHOULDERS = [(5.2, 4.6), (5.2, -4.6)]
ARM_SHOULDER = (-6.0, 0.0)          # pivot of the arm sprite, Blender XY


def build_robot():
    """Surface robot body: armoured carapace on six clamp legs (arms excluded)."""
    C.reset()
    M = K.fleet_mats()
    paint, glow = K.accent_mats("robot", K.srgb("#f6a573"))
    lights = []
    # legs: hip -> knee -> clamp foot, three per side
    for s in (1, -1):
        for k, (hx, kx, ky, fx, fy) in enumerate([(3.0, 4.6, 8.8, 9.4, 10.4), (-1.2, -1.6, 9.4, 0.6, 11.8),
                                                   (-5.2, -6.4, 8.8, -10.6, 9.8)]):
            hip, knee, foot = (hx, 4.0 * s), (kx, ky * s), (fx, fy * s)
            K.pipe([(hip[0], hip[1], 3.4), (knee[0], knee[1], 3.2)], 1.05, M["steel"])
            # white thigh armour plate
            ta = math.atan2(knee[1] - hip[1], knee[0] - hip[0])
            tl = math.hypot(knee[0] - hip[0], knee[1] - hip[1])
            K.smooth(C.box(f"thigh{k}{s}", (tl * 0.75, 1.9, 0.9), loc=((hip[0] + knee[0]) / 2, (hip[1] + knee[1]) / 2, 4.3),
                           material=M["white"], bevel=0.35, rot=(0, 0, ta)))
            K.pipe([(knee[0], knee[1], 2.6), (foot[0], foot[1], 1.2)], 0.8, M["steel"])
            K.smooth(C.cyl(f"knee{k}{s}", 1.35, 1.8, loc=(knee[0], knee[1], 3.0), material=M["gun2"], verts=16,
                           bevel=0.35))
            K.smooth(C.cyl(f"kcap{k}{s}", 0.75, 0.5, loc=(knee[0], knee[1], 4.0), material=paint, verts=12,
                           bevel=0.12))
            # clamp foot: pad with two claws pointing outward
            ang = math.atan2(foot[1] - knee[1], foot[0] - knee[0])
            K.smooth(C.cyl(f"foot{k}{s}", 1.35, 1.2, loc=(foot[0], foot[1], 0.8), material=paint, verts=16,
                           bevel=0.3))
            for d in (-0.55, 0.55):
                cx = foot[0] + math.cos(ang + d) * 1.2
                cy = foot[1] + math.sin(ang + d) * 1.2
                C.box(f"claw{k}{s}{d}", (1.6, 0.6, 0.7), loc=(cx, cy, 0.6), material=M["steel"], bevel=0.2,
                      rot=(0, 0, ang + d * 0.6))
    # carapace: chamfered hexagon, gunmetal base, white shell, orange stripes
    shell = K.mirror_half([(8.5, 3.2), (6.2, 5.6), (-6.5, 5.6), (-9.2, 3.4)])
    K.plate(shell, 1.0, 3.2, M["gun"], bevel=0.5)
    top = K.inset(shell, 0.8)
    K.panelled(top, 4.2, 1.6, lambda i, j: M["white"] if i != 1 else M["white2"], cuts_x=(-3.5, 2.0),
               gap=0.65, bevel=0.75)
    for s in (1, -1):
        K.plate(K.ccw([(p[0], p[1] * s) for p in [(1.6, 4.8), (-3.2, 4.8), (-3.2, 2.9), (1.6, 2.9)]]),
                5.8, 0.6, paint, bevel=0.25)
    K.plate(K.rect(-2.9, -1.2, 1.3, 1.2), 5.8, 0.6, M["gun2"], bevel=0.3)
    K.lamp(-0.8, 0, 6.5, 0.55, M["amber"])
    # head / sensor block at the front between the shoulders
    K.plate(K.mirror_half([(10.6, 1.8), (9.0, 2.7), (6.5, 2.7)]), 3.6, 2.6, M["gun2"], bevel=0.45)
    K.plate(K.rect(9.3, -1.3, 10.0, 1.3), 6.0, 0.4, glow, bevel=0.12)
    # shoulder sockets (arms attach here)
    for (sx, sy) in ROBOT_SHOULDERS:
        K.smooth(C.cyl(f"sock{sy}", 1.8, 2.0, loc=(sx, sy, 5.0), material=M["steel"], verts=20, bevel=0.35))
        K.smooth(C.cyl(f"sockc{sy}", 1.0, 0.6, loc=(sx, sy, 6.1), material=M["dark"], verts=16, bevel=0.1))
    # rear power pack + little hop thrusters
    K.vent(-8.0, -2.0, -4.8, 2.0, 5.2, 3, M["gun"], M["steel"], M["dark"], axis="x", depth=0.8)
    for s in (1, -1):
        K.engine(-11.6, 2.6 * s, 2.6, 1.3, 4.0, M["steel"], M["gun2"], M["engine"], M["bell"])
    anchors = {
        "engine": [(-12.2, 2.6), (-12.2, -2.6)],
        "arm": ROBOT_SHOULDERS,
        "lights": [(-0.8, 0.0), (9.6, 0.0)],
    }
    return 28, 28, anchors, {"accent": "#f6a573", "arm_sprite": "drone_robot_arm"}


def build_robot_arm():
    """One drill arm, pointing +X, shoulder pivot at ARM_SHOULDER (sprite is
    drawn at each `arm` anchor of drone_robot, mirrored in Y for the left one)."""
    C.reset()
    M = K.fleet_mats()
    paint, glow = K.accent_mats("robot", K.srgb("#f6a573"))
    sx, sy = ARM_SHOULDER
    K.smooth(C.cyl("shoulder", 1.7, 1.6, loc=(sx, sy, 3.0), material=M["gun"], verts=20, bevel=0.35))
    K.smooth(C.cyl("shoulder_cap", 0.9, 0.5, loc=(sx, sy, 3.9), material=paint, verts=16, bevel=0.12))
    K.plate(K.chamfer_rect(sx + 0.8, -1.4, sx + 7.0, 1.4, 0.6), 2.0, 1.8, M["white"], bevel=0.5)
    K.plate(K.rect(sx + 2.4, -1.45, sx + 3.6, 1.45), 3.6, 0.45, paint, bevel=0.15)
    K.pipe([(sx + 1.4, 1.7, 2.6), (sx + 6.6, 1.7, 2.6)], 0.35, M["brass"])
    # drill motor + fluted cone bit
    K.hbar(sx + 6.6, sx + 9.0, 0, 2.6, 1.4, M["gun2"], verts=16, bevel=0.25)
    K.hbar(sx + 8.8, sx + 15.0, 0, 2.6, 1.3, M["steel"], verts=16, bevel=0.1, r2=0.15)
    for k in range(4):
        K.hbar(sx + 9.3 + k * 1.3, sx + 9.8 + k * 1.3, 0, 2.6, 1.2 - k * 0.27, M["brass"], verts=16, bevel=0.05)
    tip = (sx + 15.2, 0.0)
    return 22, 8, {"muzzle": [tip]}, {"pivots": {"shoulder": [sx, -sy]}}


# ======================================================================

ASSETS = {
    "ship_prospector": build_prospector,
    "drone_miner": build_miner,
    "drone_collector": build_collector,
    "drone_robot": build_robot,
    "drone_robot_arm": build_robot_arm,
}


def make(name):
    w, h, anchors, extra = ASSETS[name]()
    man = C.render_sprite(name, w, h, anchors=anchors, extra=extra, glow_radius=GLOW)
    C.save_blend(name)
    C.preview(name)
    return man


def contact_sheet(names):
    """All sprites at 4x: lit preview | albedo | normal | emit, on space blue."""
    from PIL import Image
    import numpy as np
    bg = (8, 12, 28)
    rows = []
    for n in names:
        tiles = [Image.open(os.path.join(C.PREVIEW, f"{n}_preview.png")).convert("RGBA")]
        for k in ("albedo", "normal", "emit"):
            im = Image.open(os.path.join(C.OUT, f"{n}_{k}.png")).convert("RGBA")
            tiles.append(im.resize((im.width * 4, im.height * 4), Image.NEAREST))
        rows.append(tiles)
    pad = 12
    W = max(sum(t.width for t in r) + pad * (len(r) + 1) for r in rows)
    H = sum(max(t.height for t in r) for r in rows) + pad * (len(rows) + 1)
    sheet = Image.new("RGBA", (W, H), bg + (255,))
    y = pad
    for r in rows:
        x = pad
        for t in r:
            b = Image.new("RGBA", t.size, bg + (255,))
            b.alpha_composite(t)
            sheet.paste(b, (x, y))
            x += t.width + pad
        y += max(t.height for t in r) + pad
    p = os.path.join(C.PREVIEW, "ships_sheet.png")
    sheet.convert("RGB").save(p)
    return p


def main(argv):
    names = argv or list(ASSETS)
    for n in names:
        man = make(n)
        print(n, man["w"], "x", man["h"], sorted(man["anchors"]))
    print(contact_sheet(list(ASSETS)) if all(
        os.path.exists(os.path.join(C.PREVIEW, f"{n}_preview.png")) for n in ASSETS) else "")


if __name__ == "__main__":
    main(sys.argv[1:])
