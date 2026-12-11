"""Beltbreaker hub station variants and connector styles (voxel, player style).

Run from the repo root:
    python3 art/voxel/pipeline/hubs.py [names...] [--fast]
names: any model below (or its short form: spire, dome, cross, frost, bastion,
bridge, pipe, cablepylon, cablecar); none = all. --fast skips Blender.

Hub variants (drop-in replacements for vx_station: 72 x 72 at the origin,
depth <= 40, same anchors: dock_lights = 12 lamps in order k*TAU/12 from +x
at radius 31 voxels, lights (blink), windows, beacon (mast top), pads where
there are landing pads; part "dish" = the vx_station_dish radar):
  vx_hub_spire     commercial capital: needle tower with stacked halo rings,
                   twelve docking arms radiating out, shop pods on the arms
  vx_hub_dome      residential / research: big glass garden dome on a terrace
                   ring, rounded docking collar, glass corridors
  vx_hub_cross     mining / manufacturing: plus-shaped heavy hub, four arms
                   with cranes, containers and conveyors, silos and stacks
  vx_hub_frost     cold world: quilted white insulated pods on a beaded ring,
                   rounded core cluster, ember heater radiators, antenna array
  vx_hub_bastion   military fortress: octagonal armoured wall, gun turrets on
                   the corners, stepped command keep in a courtyard

Connector styles (tile along +x like links.vx_link_tube: 16-voxel segments,
walkway floor at TUBE_Z = 4, anchors a/b at the segment ends):
  vx_link_bridge      open girder skybridge, glass side rails, walkway, 16 x 9
  vx_link_pipe        industrial pipeline pair with flanges, orange catwalk, 16 x 9
  vx_link_cablepylon  cable-car pylon tower 10 x 10, depth 30, crossarm across y;
                      anchors "cable" = the two crossarm sheave ends (cables run along x)
  vx_link_cablecar    hanging cable-car gondola 8 x 6, depth 6
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_bld as B  # noqa: E402
import kit_hubs as H  # noqa: E402
import kit_station as K  # noqa: E402
import kit_station2 as K2  # noqa: E402
import voxlib as V  # noqa: E402

TAU = math.tau
SX = SY = 72
SZ = 40
TUBE_Z = 4
NOTES = ("anchors: dock_lights (12, in order k*TAU/12 from +x, radius 31 voxels, same as vx_station), "
         "lights (blink), windows, beacon (mast top)%s. parts: dish = vx_station_dish radar, spins about its "
         "centre; lift = mount height (game px).")


def gp(x, y):
    return [round(x * V.VOXEL, 2), round(-y * V.VOXEL, 2)]


def dish_part(x, y, z):
    return {"dish": dict(sprite="vx_station_dish", pos=gp(x, y), pivot=[0, 0], spin=True, rpm=8,
                         lift=round(z * V.VOXEL, 2))}


def dish_mount(m, x, y, z0, z1, r=2.2):
    """Short white mast with an orange band that carries the dish part."""
    m.cylinder((x, y, z0), r, z1 - z0, "z", "white")
    m.cylinder((x, y, z0 + 1), r + 0.01, 1, "z", "orange", only_solid=True)
    m.paint_top(K.disc_mask(m, x, y, r), "gunmetal2")
    m.paint_top(K.disc_mask(m, x, y, 0.9), "steel")


def finish(m, lights, wins, beacon, extra_note=""):
    for p in lights:
        m.anchor("lights", p[0], p[1])
    for p in wins:
        m.anchor("windows", p[0], p[1])
    m.anchor("beacon", beacon[0], beacon[1])
    m.extra = {"notes": NOTES % extra_note}


def mast_beacon(m, x, y, z0, z1):
    """Antenna mast with white strobe under a red beacon at the very top."""
    K.column(m, x, y, z0, z1 - 1, "steel")
    K.vox(m, x, y, z1 - 1, "lamp_white")
    K.vox(m, x, y, z1, "lamp_red")
    return (x, y)


# ================================================================ spire

def build_spire():
    """Commercial capital: a needle tower ringed by stacked halo rings (open
    gaps between them show the shaft), on a round plaza; twelve docking arms
    radiate like a sunburst, the major ones carrying lit shop pods."""
    m = V.Model(SX, SY, SZ)
    X, Y, R, A = H.polar(m)
    lights, wins = [], []
    DECK = 6

    # ---- docking arms: 6 major (white, windowed corridors) and 6 minor girders
    for k in range(12):
        a = k * TAU / 12
        p0 = H.polar_pt(13.0, a)
        p1 = H.polar_pt(30.0, a)
        if k % 2 == 0:
            H.bar(m, p0, p1, 6.0, 0, DECK - 3, "gunmetal2")
            msk = H.bar(m, p0, p1, 5.0, 0, DECK - 1, "white")
            m.paint_top(msk & ~H.seg_mask(m, p0, p1, 3.0), "white2")
            wins.append(H.line_windows(m, H.polar_pt(14.0, a), H.polar_pt(29.0, a), w=1.0, pane=3, lit_every=2))
            # berth head: T clamp across the arm end
            n = (-math.sin(a), math.cos(a))
            c = H.polar_pt(31.0, a)
            q0 = (c[0] + n[0] * 4.2, c[1] + n[1] * 4.2)
            q1 = (c[0] - n[0] * 4.2, c[1] - n[1] * 4.2)
            H.bar(m, q0, q1, 3.2, 0, DECK, "orange2")
            hm = H.bar(m, q0, q1, 2.2, 0, DECK + 1, "orange")
            K.hazard(m, hm & (np.abs((X - c[0]) * n[0] + (Y - c[1]) * n[1]) > 2.6), period=2)
            for s in (-3.6, 3.6):
                lights.append(H.lamp_on_top(m, c[0] + n[0] * s, c[1] + n[1] * s, "lamp_red_dim"))
        else:
            # open girder: two rails and cross ties, a cyan guide strip
            msk = H.bar(m, p0, p1, 3.0, 2, DECK - 1, "gunmetal")
            d, t, L = H.seg_dist(m, p0, p1)
            gap = msk & (d < 0.6) & (np.floor(t) % 3 != 0)
            K.sink(m, gap, "gunmetal2", depth=2)
            m.paint_top(msk & (d > 0.9) & (np.floor(t) % 4 == 0), "steel")
            H.bar(m, H.polar_pt(14.0, a), H.polar_pt(28.5, a), 0.9, 0, 0, "cyan_dim")
            # round clamp at the end
            c = H.polar_pt(31.0, a)
            m.cylinder((c[0], c[1], 0), 2.6, DECK - 1, "z", "gunmetal")
            m.paint_top(K.disc_mask(m, c[0], c[1], 2.6), "orange")
            m.paint_top(K.disc_mask(m, c[0], c[1], 1.6), "orange2")
        # cyan guide light down each arm's side
    # ---- plaza: 16-gon deck with skirt, cyan rim lights
    outer = K2.ngon(0, 0, 15.6, 16)
    inner = K2.ngon(0, 0, 14.6, 16)
    deck, edge = K2.skirt_deck(m, outer, inner, DECK, seed=21, cell=5)
    m.paint_top(edge & (np.cos(A * 16) > 0.6), "cyan_dim")
    # radial plaza paving and an orange inner circle
    m.paint_top(deck & (np.abs(R - 11.8) < 0.6), "orange")
    K.sink(m, deck & (np.abs(np.sin(6 * A)) * R < 0.5) & (R > 8), "gunmetal2")

    # ---- shop pods on the major arms (octagonal, lit window band, orange cap)
    pod_at = []
    for k in range(0, 12, 2):
        a = k * TAU / 12
        px, py = H.polar_pt(21.5, a)
        hh = 11 if k % 4 == 0 else 9
        o = K2.ngon(px, py, 4.2, 8)
        K2.prism(m, o, 0, hh, "white")
        om = K2.poly_mask(m, o)
        m.box(px - 5, py - 5, hh - 3, px + 5, py + 5, hh - 2, "orange", only_solid=True)
        m.paint_top(om, "white")
        wins += K2.ring_windows(m, K2.band(om, 0, 1), px, py, n=12, lit_every=3, frame="white2", duty=0.5)[:1]
        m.paint_top(K.erode(om, 2), "white2")
        if k == 4:
            pod_at = (px, py, hh)
        else:
            K.hvac(m, px - 1.5, py - 1.5, px + 1.5, py + 1.5, hh, h=1)
    dx, dy, dz = pod_at
    dish_mount(m, dx, dy, dz, dz + 3)
    dish_z = dz + 3

    # ---- podium + needle with stacked halo rings (thin, widely spaced, open
    # gaps between them so the shaft and its lit bands show at 40 degrees)
    pod = K2.ngon(0, 0, 7.6, 8)
    K2.prism(m, pod, DECK, 10, "white")
    pm = K2.poly_mask(m, pod)
    m.box(-8, -8, 7, 8, 8, 8, "orange", only_solid=True)
    m.paint_top(pm, "white2")
    m.paint_top(K2.band(pm, 0, 1), "white")
    SH = 2.6
    m.cylinder((0, 0, 10), SH, 27, "z", "white")              # shaft z 10..37
    for z in range(12, 36, 4):
        m.cylinder((0, 0, z), SH + 0.01, 1, "z", "window_dim", only_solid=True)
    for z in (17, 25, 33):
        m.cylinder((0, 0, z), SH + 0.01, 1, "z", "orange", only_solid=True)
    rings = [(12.6, 9.6, 14, 2), (8.8, 6.4, 22, 2), (5.8, 4.2, 30, 1)]
    for n_, (ro, ri, z0, h) in enumerate(rings):
        rm = K.disc_mask(m, 0, 0, ri, ro)
        K2.extrude(m, rm, z0, z0 + h, "white")
        K2.extrude(m, rm & (R > ro - 1.0), z0, z0 + 1, "orange")
        m.paint_top(rm & (np.abs(R - (ro - 0.5)) < 0.5), "white2")
        if n_ == 0:
            wins += K2.ring_windows(m, rm & (np.abs(R - (ri + ro) / 2) < 0.55), 0, 0, n=36, lit_every=3,
                                    frame="white", duty=0.5)[:2]
        # spokes to the shaft
        for q in range(4):
            sa = q * math.pi / 2 + math.pi / 4 + n_ * math.pi / 4
            H.bar(m, H.polar_pt(SH - 0.4, sa), H.polar_pt(ri + 0.2, sa), 1.2, z0, z0 + 1, "gunmetal")
        # cyan inner glow lip
        m.paint_top(rm & (R < ri + 0.9) & (np.cos(A * (12 - 3 * n_)) > 0.4), "cyan")
    # needle tip
    m.cylinder((0, 0, 37), 1.6, 1, "z", "orange")
    m.paint_top(K.disc_mask(m, 0, 0, SH), "white2")
    m.paint_top(K.disc_mask(m, 0, 0, 1.6), "orange")
    K.vox(m, 0.5, 0.5, 38, "lamp_white")
    K.vox(m, 0.5, 0.5, 39, "lamp_red")
    beacon = (0.5, 0.5)
    lights.append(beacon)

    K.greebles(m, deck & (m.heights() == DECK) & (R > 8.5) & (R < 11), DECK, 8, seed=4)
    H.dock_lights(m, lamp="lamp_green", clamp=None)
    for k in range(12):
        lights.append(H.polar_pt(27.0, k * TAU / 12 + (0.06 if k % 2 else 0)))
    m.parts = dish_part(dx, dy, dish_z)
    finish(m, lights, wins, beacon)
    return m


# ================================================================ dome

def build_dome():
    """Residential / research hub: a great glass garden dome (greens and
    garden lamps under a white geodesic frame) on a terrace ring with small
    lab domes, linked by glass corridors to a rounded docking collar."""
    m = V.Model(SX, SY, SZ)
    X, Y, R, A = H.polar(m)
    lights, wins = [], []
    DECK = 4

    # ---- docking collar: rounded white torus with a blue band
    H.profile_ring(m, 28.2, 34.0, 0, 3, "gunmetal2", flat=0.9)
    col = H.profile_ring(m, 28.6, 33.4, 0, 7, "white", flat=0.35)
    m.paint_top(col & (np.abs(R - 30.0) < 0.5), "blue2")
    m.paint_top(col & (np.abs(R - 32.4) < 0.45), "white2")
    wins += K2.ring_windows(m, col & (np.abs(R - 31.6) < 0.5), 0, 0, n=60, lit_every=5, frame="white2",
                            duty=0.55)[:4]
    K.sink(m, col & (np.abs(np.sin(6 * (A - TAU / 24))) * R < 0.55), "blue2")

    # ---- glass corridors collar <-> terrace (between the docks)
    for k in range(6):
        a = k * TAU / 6 + TAU / 24
        p0, p1 = H.polar_pt(22.0, a), H.polar_pt(29.5, a)
        H.bar(m, p0, p1, 4.0, 0, 5, "white2")
        gm = H.seg_mask(m, p0, p1, 2.2)
        m.paint_top(gm, "glass")
        d, t, L = H.seg_dist(m, p0, p1)
        m.paint_top(gm & (np.floor(t) % 3 == 0), "white")

    # ---- terrace deck ring with residences
    outer = K2.ngon(0, 0, 25.4, 24)
    inner = K2.ngon(0, 0, 24.4, 24)
    deck, edge = K2.skirt_deck(m, outer, inner, DECK, seed=17, cell=5)
    # terrace houses: low white blocks with amber windows around the dome foot
    rnd = random.Random(7)
    for k in range(18):
        a = k * TAU / 18 + 0.05
        if k % 3 == 2:
            continue
        cx, cy = H.polar_pt(22.4, a)
        h = DECK + rnd.choice([2, 3, 3])
        m.cylinder((cx, cy, DECK), 1.9, h - DECK, "z", "white")
        m.paint_top(K.disc_mask(m, cx, cy, 1.9), "white2")
        K.vox(m, cx, cy, h - 1, "window" if k % 2 else "window_dim")
        wins.append((cx, cy)) if k % 4 == 1 else None
    # three small lab domes on the terrace
    for k in range(3):
        a = k * TAU / 3 + TAU / 6 + 0.17
        cx, cy = H.polar_pt(22.2, a)
        m.cylinder((cx, cy, DECK), 3.2, 1, "z", "gunmetal")
        m.ellipsoid((cx, cy, DECK + 1), (2.8, 2.8, 3.2), "white")
        m.paint_top(K.disc_mask(m, cx, cy, 1.2), "blue")
        m.paint_top(K.disc_mask(m, cx, cy, 2.4, 2.9), "white2")
        K.vox(m, cx, cy, top_z(m, cx, cy), "lamp_blue")
        lights.append((cx, cy))

    # ---- the great dome: a white geodesic rib cage with glass panes over a
    # real garden (mound, trees, lake) that shows through the open panes
    Z0 = DECK + 3
    DR, DH = 19.4, 16
    m.cylinder((0, 0, DECK), DR + 1.0, 3, "z", "white2")
    bm = K.disc_mask(m, 0, 0, DR + 1.0)
    wins += K2.ring_windows(m, bm & (R > DR + 0.2), 0, 0, n=48, lit_every=3, frame="white", duty=0.5)[:4]
    # garden: low mound of greens, trees, paths, a lake
    m.ellipsoid((0, 0, Z0 - 1), (DR - 0.6, DR - 0.6, 5.0), "teal2")
    gm = K.disc_mask(m, 0, 0, DR - 0.6)
    H.foliage(m, gm, seed=5, mats=("teal2", "banner", "teal", "banner"), lamps=0.0)
    rnd = random.Random(11)
    tmats = ("teal", "banner", "teal", "olive", "green_glow_dim", "teal2")
    for _ in range(46):
        rr, aa = 17.0 * math.sqrt(rnd.random()), rnd.uniform(0, TAU)
        tx, ty = rr * math.cos(aa), rr * math.sin(aa)
        if math.hypot(tx + 6.0, ty - 5.5) < 4.5:
            continue
        tz = top_z(m, tx, ty)
        cr = rnd.uniform(1.3, 2.4)
        m.ellipsoid((tx, ty, tz + cr * 0.6), (cr, cr, cr * 0.9), rnd.choice(tmats), only_empty=True)
    paths = gm & ((np.abs(np.sin(3 * A)) * R < 0.6) | (np.abs(R - 10.5) < 0.5)) & (R > 3)
    m.paint_top(paths, "white2")
    lake = K.disc_mask(m, -6.5, 5.5, 3.4) | K.disc_mask(m, -4.0, 7.5, 2.2)
    K.sink(m, lake & ~paths, "blue2", depth=1)
    m.paint_top(lake & K.disc_mask(m, -6.0, 5.0, 1.6), "blue")
    glamps = []
    for k in range(9):
        aa = k * TAU / 9 + 0.2
        gx, gy = H.polar_pt(10.5, aa)
        glamps.append(H.lamp_on_top(m, gx, gy, "lamp_green"))
    for k in range(6):
        aa = k * TAU / 6 + 0.5
        glamps.append(H.lamp_on_top(m, *H.polar_pt(5.5 + k % 2 * 9, aa), "lamp_green"))
    # rib cage: meridians + latitude rings of the shell; glass panes on the crown
    Xg, Yg, Zg = m._grid()
    Rg = np.hypot(Xg, Yg)
    Ag = np.arctan2(Yg, Xg)
    e = (Rg / DR) ** 2 + ((Zg - Z0) / DH) ** 2
    shell = (e <= 1.0) & (e > ((DR - 1.3) / DR) ** 2) & (Zg >= Z0)
    el = np.degrees(np.arcsin(np.clip((Zg - Z0) / DH, 0, 1)))
    rib = (np.abs(np.sin(4 * Ag)) * Rg < 0.65) | (np.abs(((el + 6) % 30) - 15) > 13.8) | (Zg < Z0 + 1)
    crown = Zg > Z0 + DH * 0.9
    m.g[shell & rib] = V.M["white"]
    m.g[shell & ~rib & crown] = V.M["glass"]
    # crown: observatory cap with a cyan ring
    m.cylinder((0, 0, Z0 + DH - 1), 2.6, 2, "z", "white")
    m.paint_top(K.disc_mask(m, 0, 0, 2.6), "white2")
    m.paint_top(K.disc_mask(m, 0, 0, 1.8, 2.6) & (np.cos(A * 4) > 0), "cyan")
    beacon = mast_beacon(m, 0.5, 0.5, Z0 + DH + 1, Z0 + DH + 6)
    lights.append(beacon)
    lights += glamps

    # ---- comms mast for the dish on the terrace (lower right)
    dx, dy = H.polar_pt(22.4, -TAU / 8 - 0.12)
    m.cylinder((dx, dy, 0), 3.0, DECK, "z", "gunmetal")
    dish_mount(m, dx, dy, DECK, 11, r=2.0)
    m.parts = dish_part(dx, dy, 11)

    K2.finish_edge(m, edge, DECK, seed=3, n=0)
    H.dock_lights(m, lamp="lamp_green", clamp=("blue2", "blue"))
    for k in range(12):
        a = k * TAU / 12 + TAU / 24
        if k % 2:
            lights.append(H.lamp_on_top(m, *H.polar_pt(33.0, a), "lamp_amber"))
    finish(m, lights, wins, beacon)
    return m


def top_z(m, x, y):
    return H.top_z(m, x, y)


# ================================================================ cross

def build_cross():
    """Mining / manufacturing hub: a heavy plus-shaped platform. Each arm is a
    working dock (containers, conveyor, tower crane, hazard edges) ending in a
    big clamp, with two side berths (the 30/60 degree docks); the core holds
    ore silos, two smoke stacks and the control block."""
    m = V.Model(SX, SY, SZ)
    X, Y, R, A = H.polar(m)
    lights, wins = [], []
    DECK = 7
    AW = 6.5                                  # arm half-width

    # ---- side berths: girder outriggers to square pads at the 30/60 deg docks
    for k in range(12):
        if k % 3 == 0:
            continue
        a = k * TAU / 12
        cx, cy = H.polar_pt(31.0, a)
        # project back onto the nearest arm side
        if abs(cx) > abs(cy):
            sx = np.sign(cx)
            foot = (cx, np.sign(cy) * AW)
        else:
            foot = (np.sign(cx) * AW, cy)
        H.bar(m, foot, (cx, cy), 3.0, 2, DECK - 1, "gunmetal")
        gm = H.seg_mask(m, foot, (cx, cy), 3.0)
        m.paint_top(gm, "steel2")
        m.paint_top(gm & ((np.floor(X) + np.floor(Y)) % 2 == 0), "steel")
        m.paint_top(gm & ~H.seg_mask(m, foot, (cx, cy), 1.6), "orange")
        m.box(cx - 3.5, cy - 3.5, 0, cx + 3.5, cy + 3.5, DECK - 2, "gunmetal2")
        m.box(cx - 3, cy - 3, 0, cx + 3, cy + 3, DECK - 1, "gunmetal")
        pm = K.rect_mask(m, cx - 3, cy - 3, cx + 3, cy + 3)
        m.paint_top(pm, "deck")
        K.hazard(m, K.ring_of_rect(m, cx - 3, cy - 3, cx + 3, cy + 3), period=4)
        m.paint_top(K.rect_mask(m, cx - 1.5, cy - 1.5, cx + 1.5, cy + 1.5), "orange")

    # ---- the plus: four heavy arms + core
    for (ax, ay) in ((1, 0), (0, 1), (-1, 0), (0, -1)):
        if ax:
            x0, x1 = sorted((ax * 10, ax * 34.5))
            m.box(x0, -AW - 1, 0, x1, AW + 1, DECK - 2, "gunmetal2")
            m.box(x0, -AW, 0, x1 - (0 if ax > 0 else 0), AW, DECK, "gunmetal")
            am = K.rect_mask(m, x0, -AW, x1, AW)
        else:
            y0, y1 = sorted((ay * 10, ay * 34.5))
            m.box(-AW - 1, y0, 0, AW + 1, y1, DECK - 2, "gunmetal2")
            m.box(-AW, y0, 0, AW, y1, DECK, "gunmetal")
            am = K.rect_mask(m, -AW, y0, AW, y1)
        K.seam_plating(m, am, a="deck", b="deck2", cell=6, seed=3 + ax + 2 * ay, hatch=0.15)
        K.rivets(m, (m.heights() == DECK - 2) & ~K.erode(m.heights() == DECK - 2, 1), every=3, mat="steel2")
    core = K2.ngon(0, 0, 12.5, 8)
    K2.prism(m, K2.ngon(0, 0, 13.5, 8), 0, DECK - 2, "gunmetal2")
    K2.prism(m, core, 0, DECK, "gunmetal")
    cm = K2.poly_mask(m, core)
    K.seam_plating(m, cm, a="deck2", b="deck", cell=5, seed=9, hatch=0.1)
    deck = m.heights() == DECK
    edge = deck & ~K.erode(deck, 1)
    K.hazard(m, edge, period=4)

    for q, (ax, ay) in enumerate(((1, 0), (0, 1), (-1, 0), (0, -1))):
        def P(u, v):                         # arm-local (u along, v across) -> xy
            return (ax * u - ay * v, ay * u + ax * v)

        def rect(u0, v0, u1, v1):
            a, b = P(u0, v0), P(u1, v1)
            return min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])
        # armoured bulwarks along both arm edges (white, orange band), broken
        # where the side-berth gangways join
        for vs in (1, -1):
            for (u0, u1) in ((11.0, 24.6), (29.0, 29.5)):
                r = rect(u0, vs * (AW - 1.6), u1, vs * AW)
                m.box(*r[:2], DECK, *r[2:], DECK + 3, "white")
                m.box(*r[:2], DECK + 1, *r[2:], DECK + 2, "orange", only_solid=True)
                wm = K.rect_mask(m, *r)
                m.paint_top(wm, "white")
                m.paint_top(wm & ((np.floor(X) + np.floor(Y)) % 6 == 0), "white2")
            r = rect(24.6, vs * (AW - 1.0), 29.0, vs * AW)
            K.hazard(m, K.rect_mask(m, *r), period=2)
        # conveyor belt down the arm centre: ore on a dark belt with orange rails
        r = rect(12, -1.5, 29, 1.5)
        m.box(*r[:2], DECK, *r[2:], DECK + 1, "gunmetal2")
        bm = K.rect_mask(m, *r)
        rails = bm & ~K.erode(bm, 1)
        K.top_layer(m, rails, "orange", 0)
        inner = K.erode(bm, 1)
        m.paint_top(inner, "dark")
        rnd = np.random.RandomState(q)
        K.top_layer(m, inner & (rnd.rand(*bm.shape) < 0.45), "ore_grey", 0)
        # containers on one side, ore hoppers on the other
        side = 1 if q % 2 == 0 else -1
        k = 0
        for u in (13.0, 19.0, 25.0):
            c = B.CONTAINER_COLS[(q * 3 + k) % 4]
            n = 1 + (q + k) % 3
            for s in range(n):
                cx0, cy0, cx1, cy1 = rect(u, side * 2.0, u + 5, side * 4.8)
                K2.container(m, cx0, cy0, cx1, cy1, DECK + s * 3, 3, c[0], c[1], along="x" if ax else "y")
            k += 1
        for u in (14.5, 22.5):
            hx, hy = P(u, -side * 3.4)
            m.box(hx - 1.5, hy - 1.5, DECK, hx + 1.5, hy + 1.5, DECK + 4, "steel2")
            m.paint_top(K.rect_mask(m, hx - 1.5, hy - 1.5, hx + 1.5, hy + 1.5), "orange")
            K.sink(m, K.rect_mask(m, hx - 1, hy - 1, hx + 1, hy + 1), "ore_grey", depth=2)
        # arm-end clamp: heavy orange jaws with chevrons
        r = rect(29.5, -AW, 34.5, AW)
        m.box(*r[:2], 0, *r[2:], DECK + 2, "orange2")
        em = K.rect_mask(m, *r)
        m.paint_top(em, "orange")
        jaw = rect(31.0, -2.0, 34.5, 2.0)
        K.sink(m, K.rect_mask(m, *jaw), "gunmetal2", depth=3)
        K.chevrons(m, em & ~K.rect_mask(m, *jaw) & ~K.erode(em, 1), along="x" if ax else "y",
                   centre=0, period=4, flip=(ax + ay) < 0)
        for v in (-AW + 0.5, AW - 0.5):
            lights.append(H.lamp_on_top(m, *P(34.0, v), "lamp_red"))
        # tower crane on alternate sides, jib swung over the containers
        cx, cy = P(12.5, side * 5.0)
        jx, jy = P(27.5, side * 5.0)
        B.tower_crane(m, cx, cy, DECK, DECK + 15 + (q % 2) * 2, (jx, jy), counter_len=4)
        m.anchors["lights"].pop()          # re-added below via our own list
        lights.append((jx, jy))

    # ---- core: four ore silos, two smoke stacks, control block, beacon mast
    for (sx, sy) in ((-6.5, 6.5), (6.5, 6.5), (-6.5, -6.5)):
        m.cylinder((sx, sy, DECK), 4.4, 1, "z", "gunmetal2")
        K.silo(m, sx, sy, 3.7, DECK, DECK + 13, band="orange", cap="hazard")
        m.cylinder((sx, sy, DECK + 6), 3.71, 1, "z", "hazard", only_solid=True)
        m.paint_top(K.disc_mask(m, sx, sy, 1.4), "hazard_k")
    for (sx, sy, zt) in ((6.5, -6.5, 34), (2.5, -10.5, 29)):
        B.stack_gallery(m, sx, sy, 2.2, DECK + 8, zt, band="orange")
    m.anchors.pop("lights", None)
    sm = m.anchors.get("smoke")
    # control block in the middle with lit band
    m.box(-3, -3, DECK, 3, 3, DECK + 10, "white")
    m.box(-3, -3, DECK + 6, 3, 3, DECK + 7, "orange", only_solid=True)
    tb = K.rect_mask(m, -3, -3, 3, 3)
    m.paint_top(tb, "white2")
    wins.append(K.window_strip(m, -2, 2, -3, along="x", pane=1, bright=2))
    m.paint_top(K.ring_of_rect(m, -3, -3, 3, 3), "white")
    beacon = mast_beacon(m, 0.5, 0.5, DECK + 10, SZ - 1)
    lights.append(beacon)
    # rust streaks on the arm decks
    rn = np.random.RandomState(4)
    m.paint_top((m.heights() == DECK) & (rn.rand(SX, SY) < 0.05), "rust2")
    m.paint_top((m.heights() == DECK) & (rn.rand(SX, SY) < 0.03), "rusty")

    # dish on the +y/-x core corner? keep the radar on the -x/-y berth pad
    dx, dy = H.polar_pt(31.0, 8 * TAU / 12)
    dish_mount(m, dx - 0.5, dy + 0.5, DECK - 1, DECK + 3, r=1.8)
    m.parts = dish_part(dx - 0.5, dy + 0.5, DECK + 3)
    H.dock_lights(m, lamp="lamp_green", clamp=None)
    if sm:
        m.anchors["smoke"] = sm
    finish(m, lights, wins, beacon, extra_note=", smoke (stack mouths)")
    return m


# ================================================================ frost

def build_frost():
    """Cold-world hub: a beaded ring of twelve quilted, insulated pods; three
    thick capsule spokes to a cluster of rounded modules around a central
    dome; ember-glowing heater radiators and an antenna array."""
    m = V.Model(SX, SY, SZ)
    X, Y, R, A = H.polar(m)
    lights, wins = [], []

    # ---- beaded ring: insulated tubes between pods, then the pods
    for k in range(12):
        a0, a1 = k * TAU / 12, (k + 1) * TAU / 12
        H.capsule(m, H.polar_pt(31.0, a0), H.polar_pt(31.0, a1), 1.9, 2.6, "white2")
        mid = H.polar_pt(30.4, (a0 + a1) / 2)
        m.cylinder((mid[0], mid[1], 0), 2.3, 5, "z", "orange")
        m.paint_top(K.disc_mask(m, mid[0], mid[1], 2.3), "orange2")
    for k in range(12):
        a = k * TAU / 12
        cx, cy = H.polar_pt(31.0, a)
        rr = 4.2 if k % 3 == 0 else 3.6
        m.cylinder((cx, cy, 0), rr + 0.6, 2, "z", "gunmetal2")
        pm = H.pod(m, cx, cy, rr, 1, 7 if k % 3 == 0 else 6)
        K2.radial_seams(m, pm, cx, cy, n=6, mat="white2", sink=False, rmin=1.6, phase=a)
        m.paint_top(K.disc_mask(m, cx, cy, rr - 0.7, rr + 0.1), "white2")
        m.paint_top(K.disc_mask(m, cx - 0.4, cy + 0.4, rr * 0.42), "rock_ice")
        m.paint_top(K.disc_mask(m, cx, cy, 1.4), "white")
        # window slit facing out
        o = H.polar_pt(31.0 + rr - 1.3, a)
        K.sink(m, K.disc_mask(m, o[0], o[1], 0.8), "window")
        if k % 3 == 1:
            wins.append(o)

    # ---- spokes: fat insulated capsules with orange collars
    for a in (TAU / 4 + TAU / 24, TAU / 4 + TAU / 3 + TAU / 24, TAU / 4 + 2 * TAU / 3 + TAU / 24):
        p0, p1 = H.polar_pt(10.0, a), H.polar_pt(28.0, a)
        cap = H.capsule(m, p0, p1, 2.8, 3.2, "white")
        H.quilt(m, cap, cell=3, seam="white2", ice=0.03, seed=3)
        d, t, L = H.seg_dist(m, p0, p1)
        for tt in (4.0, 12.0):
            m.paint_top(cap & (np.abs(t - tt) < 0.8), "orange")
        m.paint_top(cap & (d < 0.6) & (np.floor(t) % 3 == 0) & (t > 1) & (t < L - 1), "window_dim")

    # ---- heater radiators: two ember-finned wings on insulated booms
    for (a, n) in ((-TAU / 12, 0), (math.pi - TAU / 12, 1), (TAU / 12 + 0.12, 2), (math.pi + TAU / 12 - 0.12, 3)):
        if n >= 2:
            # small heater banks on short booms
            ux, uy = math.cos(a), math.sin(a)
            H.bar(m, H.polar_pt(9.0, a), H.polar_pt(21.0, a), 1.6, 2, 5, "gunmetal")
            p0, p1 = H.polar_pt(15.0, a), H.polar_pt(21.0, a)
            msk = H.bar(m, p0, p1, 4.0, 3, 5, "radiator")
            d, t, L = H.seg_dist(m, p0, p1)
            fin = msk & (np.floor(t) % 2 == 0)
            K.top_layer(m, fin, "steel2", 0)
            m.paint_top(msk & ~fin, "ember")
            continue
        ux, uy = math.cos(a), math.sin(a)
        H.bar(m, H.polar_pt(9.0, a), H.polar_pt(26.0, a), 1.6, 3, 6, "gunmetal")
        for off in (-4.0, 4.0):
            nx, ny = -uy * off, ux * off
            p0 = (13.0 * ux + nx, 13.0 * uy + ny)
            p1 = (25.0 * ux + nx, 25.0 * uy + ny)
            msk = H.bar(m, p0, p1, 5.0, 4, 6, "radiator")
            d, t, L = H.seg_dist(m, p0, p1)
            fin = msk & (np.floor(t) % 2 == 0) & (d < 2.0)
            K.top_layer(m, fin, "steel2", 0)
            m.paint_top(msk & ~fin & (d < 2.0), "ember")
            m.paint_top(msk & (d >= 2.0), "gunmetal")
            wins.append(((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2))

    # ---- core cluster: central quilted dome + four round modules
    for k, (a, rr, h) in enumerate(((TAU / 8, 6.0, 11), (TAU * 3 / 8, 5.2, 9), (TAU * 5 / 8, 5.6, 10),
                                    (TAU * 7 / 8, 4.8, 8))):
        cx, cy = H.polar_pt(11.0, a)
        m.cylinder((cx, cy, 0), rr + 0.8, 3, "z", "gunmetal2")
        pm = H.pod(m, cx, cy, rr, 2, h)
        H.quilt(m, pm, cell=3, seam="white2", ice=0.03, seed=10 + k)
        m.paint_top(K.disc_mask(m, cx, cy, rr - 0.8, rr + 0.1), "white2")
        wins += K2.ring_windows(m, K.disc_mask(m, cx, cy, rr - 1.9, rr - 1.0), cx, cy, n=10, lit_every=2,
                                frame="white", duty=0.4)[:1]
    m.cylinder((0, 0, 0), 9.6, 4, "z", "gunmetal")
    cm = H.pod(m, 0, 0, 8.8, 3, 18)
    H.quilt(m, cm, cell=4, seam="white2", ice=0.02, seed=2)
    m.paint_top(K.disc_mask(m, 0, 0, 8.0, 8.9), "white2")
    wins += K2.ring_windows(m, K.disc_mask(m, 0, 0, 6.2, 7.0), 0, 0, n=20, lit_every=2, frame="white",
                            duty=0.5)
    # heater vent ring round the crown: ember slots between steel slats
    hv = K.disc_mask(m, 0, 0, 4.2, 5.8)
    K.sink(m, hv & (np.cos(A * 10) > -0.2), "ember")
    m.paint_top(hv & (np.cos(A * 10) <= -0.2), "steel2")
    m.paint_top(K.disc_mask(m, 0, 0, 3.2, 4.0), "orange")
    m.paint_top(K.disc_mask(m, 0, 0, 3.2), "white")
    m.paint_top(K.disc_mask(m, 0, 0, 2.0, 3.2) & (np.cos(A * 4) > 0.3), "cyan_dim")

    # ---- antenna array on a pad (upper left between spokes)
    ax0, ay0 = H.polar_pt(20.0, TAU / 4 + TAU / 6 + TAU / 24 + 0.05)
    pad = K2.ngon(ax0, ay0, 6.0, 8)
    K2.prism(m, pad, 0, 3, "gunmetal")
    pm = K2.poly_mask(m, pad)
    m.paint_top(pm, "deck")
    K.hazard(m, K2.band(pm, 0, 1), period=4)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            x, y = ax0 + i * 3.2, ay0 + j * 3.2
            zt = 10 + ((i + 2 * j) % 3) * 3
            K.column(m, x, y, 3, zt, "steel")
            for zz in range(5, zt, 3):
                K.vox(m, x + 1, y, zz, "steel2")
                K.vox(m, x, y + 1, zz, "steel2")
            K.vox(m, x, y, zt, "lamp_red" if (i + j) % 2 == 0 else "lamp_white")
            lights.append((x, y))

    # dish mount on the lower right
    dx, dy = H.polar_pt(19.0, -TAU / 4 - TAU / 24 - 0.25)
    m.cylinder((dx, dy, 0), 3.4, 3, "z", "gunmetal")
    m.paint_top(K.disc_mask(m, dx, dy, 3.4), "deck")
    dish_mount(m, dx, dy, 3, 9, r=1.8)
    m.parts = dish_part(dx, dy, 9)

    beacon = mast_beacon(m, 0.5, 0.5, 21, 28)
    lights.append(beacon)
    H.dock_lights(m, lamp="lamp_green", clamp=None)
    finish(m, lights, wins, beacon)
    return m


# ================================================================ bastion

def build_bastion():
    """Military fortress hub: an octagonal armoured curtain wall with
    crenellated walkway, eight corner gun turrets, docking gates in the wall,
    an inner courtyard with landing pads and a stepped command keep."""
    m = V.Model(SX, SY, SZ)
    X, Y, R, A = H.polar(m)
    lights, wins = [], []
    WALL = 11
    COURT = 3

    # ---- courtyard floor
    court = K2.ngon(0, 0, 29.0, 8)
    K2.prism(m, court, 0, COURT, "gunmetal2")
    cm = K2.poly_mask(m, court)
    K.seam_plating(m, cm, a="deck2", b="gunmetal", cell=6, seed=5, hatch=0.12)

    # ---- curtain wall: battered skirt, wall, walkway, parapet with merlons
    o1, o2, i1 = K2.ngon(0, 0, 33.4, 8), K2.ngon(0, 0, 32.4, 8), K2.ngon(0, 0, 28.0, 8)
    om1, om2, im = K2.poly_mask(m, o1), K2.poly_mask(m, o2), K2.poly_mask(m, i1)
    K2.extrude(m, om1 & ~im, 0, 5, "gunmetal2")
    wall = om2 & ~im
    K2.extrude(m, wall, 0, WALL, "gunmetal")
    K2.extrude(m, wall, WALL - 4, WALL - 3, "orange")
    m.paint_top(wall, "deck")
    outer_band = wall & ~K.erode(om2, 2)
    inner_band = wall & K.erode(om2, 2) & ~K.erode(om2, 3)
    # white armour plates on the outer parapet, merlons
    m.paint_top(outer_band, "white")
    H.crenellate(m, outer_band, h=2, period=2, mat="white")
    m.paint_top(wall & K.erode(om2, 3) & ~K.erode(om2, 4), "white2")  # inner kerb
    K.sink(m, wall & K.erode(om2, 2) & ~K.erode(om2, 3), "steel2")
    # rivets on the battered skirt
    sk = (m.heights() == 5)
    K.rivets(m, sk, every=3, mat="steel2")
    # hazard chevrons on the inner wall face top
    K.hazard(m, wall & ~K.erode(om2, 4) & K.erode(om2, 4 - 1) & ~K.erode(om2, 4), period=4)
    wtop = wall & (m.heights() == WALL)
    m.paint_top(wtop & (np.abs(np.sin(8 * (A))) * R < 0.6), "gunmetal2")

    # ---- docking gates at the 12 dock angles: orange gate blocks across the wall
    for k in range(12):
        a = k * TAU / 12
        c = H.polar_pt(31.0, a)
        n = (-math.sin(a), math.cos(a))
        g0, g1 = (c[0] + n[0] * 2.2, c[1] + n[1] * 2.2), (c[0] - n[0] * 2.2, c[1] - n[1] * 2.2)
        gm = H.seg_mask(m, H.polar_pt(27.5, a), H.polar_pt(34.0, a), 4.4) & om1
        K2.extrude(m, gm, 0, WALL + 1, "orange2")
        m.paint_top(gm, "orange")
        m.paint_top(gm & H.seg_mask(m, H.polar_pt(27.5, a), H.polar_pt(34.0, a), 2.0), "gunmetal2")
        K.sink(m, gm & H.seg_mask(m, H.polar_pt(33.0, a), H.polar_pt(34.5, a), 4.6), "hazard_k", depth=1)

    # ---- corner gun turrets on round bastions at the 8 wall corners
    for k in range(8):
        a = math.pi / 8 + k * TAU / 8
        cx, cy = H.polar_pt(31.6, a)
        m.cylinder((cx, cy, 0), 4.0, WALL + 1, "z", "gunmetal")
        m.cylinder((cx, cy, WALL - 4), 4.01, 1, "z", "orange", only_solid=True)
        tm = K.disc_mask(m, cx, cy, 4.0)
        m.paint_top(tm, "deck2")
        K.hazard(m, K.disc_mask(m, cx, cy, 3.3, 4.0), period=2)
        H.turret(m, cx, cy, WALL + 1, a, r=2.6, blen=2.6, dome="white")
        lights.append(H.lamp_on_top(m, cx - math.cos(a) * 2.6, cy - math.sin(a) * 2.6, "lamp_red"))

    # ---- courtyard: two landing pads, buttress walls, hangars
    pads = []
    for (px, py) in ((-16.0, 13.0), (16.0, -13.0)):
        pads += K2.h_pad(m, px, py, 5, COURT + 2, accent="orange", lamp="lamp_red")
        m.anchor("pads", px, py)
    for (bx0, by0, bx1, by1) in ((8, 9, 22, 19), (-22, -19, -8, -9)):
        B.block(m, bx0, by0, bx1, by1, COURT + 6, wall="gunmetal", band="orange", roof="gunmetal",
                seam="gunmetal2", rim="steel2", z0=COURT)
        wins.append(K.window_strip(m, bx0 + 1, bx1 - 1, by0 + 1 if by0 > 0 else by1 - 2, pane=2, bright=2))
        K.hvac(m, bx0 + 2, (by0 + by1) / 2 - 1, bx0 + 6, (by0 + by1) / 2 + 2, COURT + 6, h=1)
    # buttress walkways from keep to wall on the diagonals' perpendiculars
    for k in range(4):
        a = k * TAU / 4
        H.bar(m, H.polar_pt(11.0, a), H.polar_pt(28.5, a), 3.4, 0, 7, "gunmetal")
        bm = H.seg_mask(m, H.polar_pt(11.0, a), H.polar_pt(28.5, a), 3.4)
        m.paint_top(bm, "deck")
        m.paint_top(bm & ~H.seg_mask(m, H.polar_pt(11.0, a), H.polar_pt(28.5, a), 1.6), "steel2")

    # ---- command keep: stepped square tiers rotated 45 deg, bridge, mast
    def diamond(r):
        return [(r, 0), (0, r), (-r, 0), (0, -r)]
    K2.prism(m, diamond(15.0), 0, 12, "gunmetal")
    km = K2.poly_mask(m, diamond(15.0))
    m.box(-16, -16, 8, 16, 16, 9, "orange", only_solid=True)
    m.paint_top(km, "white2")
    m.paint_top(K2.band(km, 0, 1), "gunmetal2")
    m.paint_top(km & ~K.erode(km, 3) & K.erode(km, 1), "white")
    K.hazard(m, km & K.erode(km, 3) & ~K.erode(km, 4), period=4)
    for q in range(4):
        a = q * TAU / 4
        cx, cy = H.polar_pt(11.0, a)
        m.cylinder((cx, cy, 12), 1.8, 3, "z", "gunmetal2")
        H.turret(m, cx, cy, 14, a, r=1.6, blen=1.8, twin=False, dome="white2")
    K2.prism(m, diamond(10.0), 12, 20, "white")
    k2 = K2.poly_mask(m, diamond(10.0))
    m.box(-11, -11, 16, 11, 11, 17, "gunmetal", only_solid=True)
    m.paint_top(k2, "white")
    m.paint_top(K2.band(k2, 0, 1), "white2")
    wins += K2.ring_windows(m, K2.band(k2, 1, 1), 0, 0, n=32, lit_every=3, frame="gunmetal2")
    m.paint_top(k2 & (np.abs(X) < 0.6) | k2 & (np.abs(Y) < 0.6), "white2")
    K2.prism(m, K2.ngon(0, 0, 5.6, 8), 20, 25, "gunmetal")
    b3 = K2.poly_mask(m, K2.ngon(0, 0, 5.6, 8))
    m.paint_top(b3, "gunmetal2")
    wins += K2.ring_windows(m, K2.band(b3, 0, 1), 0, 0, n=24, lit_every=2, frame="gunmetal", duty=0.75)[:2]
    m.paint_top(K.erode(b3, 2), "orange")
    m.paint_top(K.erode(b3, 3), "gunmetal")
    # sensor mast + beacon, and the radar dish on a keep corner
    beacon = mast_beacon(m, 0.5, 0.5, 25, 37)
    for zz in (29, 33):
        for (dx_, dy_) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            K.vox(m, 0.5 + dx_, 0.5 + dy_, zz, "steel2")
    lights.append(beacon)
    dx, dy = 7.0, 0.0
    dish_mount(m, dx, dy, 20, 23, r=1.6)
    m.parts = dish_part(dx, dy, 23)

    H.dock_lights(m, lamp="lamp_green", clamp=None)
    finish(m, lights + pads, wins, beacon, extra_note=", pads (landing pad centres)")
    return m


# ================================================================ connectors

def build_bridge():
    """Open girder skybridge: lattice girders under a plated walkway at
    TUBE_Z, glass side rails between white posts, orange handrail, cyan
    walkway edge lights."""
    m = V.Model(16, 9, 9)
    X, Y = K.xy(m)
    # two side girders (open lattice) under the walk
    for yy in (-4.5, 3.5):
        m.box(-8, yy, TUBE_Z - 2, 8, yy + 1, TUBE_Z, "gunmetal")
        for x in range(-8, 8):
            t = (x + 8) % 8
            zb = int(round(abs(t - 4) / 4 * (TUBE_Z - 2)))
            K.vox(m, x + 0.5, yy + 0.5, zb, "steel2")
            K.column(m, x + 0.5, yy + 0.5, zb, TUBE_Z - 2, "gunmetal2") if t in (0, 4) else None
        m.box(-8, yy, 0, 8, yy + 1, 1, "gunmetal2")
    # cross beams under the deck every 4
    for x in (-8, -4, 0, 4):
        m.box(x, -3.5, TUBE_Z - 2, x + 1, 3.5, TUBE_Z - 1, "steel2")
    # walkway deck (open grating with a solid centre plank)
    m.box(-8, -3.5, TUBE_Z - 1, 8, 3.5, TUBE_Z, "deck")
    wk = K.rect_mask(m, -8, -3.5, 8, 3.5)
    m.paint_top(wk & (np.abs(Y) > 1.5) & (np.floor(X) % 2 == 0), "deck2")
    m.paint_top(wk & (np.abs(Y) < 0.6), "steel")
    m.paint_top(wk & (np.abs(np.abs(Y) - 2.5) < 0.5) & (np.floor(X) % 4 == 1), "cyan_dim")
    # glass side rails with white posts and an orange handrail
    for yy in (-4.5, 3.5):
        m.box(-8, yy, TUBE_Z, 8, yy + 1, TUBE_Z + 3, "glass")
        m.box(-8, yy, TUBE_Z + 3, 8, yy + 1, TUBE_Z + 4, "orange")
        for x in (-8, -4, 0, 4):
            m.box(x, yy, TUBE_Z - 2, x + 1, yy + 1, TUBE_Z + 4, "white")
            K.vox(m, x + 0.5, yy + 0.5, TUBE_Z + 4, "white2")
    m.anchor("a", -8, 0)
    m.anchor("b", 8, 0)
    return m


def build_pipe():
    """Industrial pipeline pair: a fat main and a smaller return line on
    saddles, bolted flanges every 8 voxels, and an orange grated catwalk
    with a hazard rail beside them (walking surface at TUBE_Z)."""
    m = V.Model(16, 9, 9)
    X, Y = K.xy(m)
    zc = TUBE_Z + 1.0
    # saddles (supports) at the segment end and middle
    for x in (-8, 0):
        m.box(x, -4.5, 0, x + 2, 4.5, TUBE_Z - 1, "gunmetal2")
        m.box(x, -4.5, TUBE_Z - 1, x + 2, 1.9, TUBE_Z, "gunmetal")
        m.paint_top(K.rect_mask(m, x, 1.9, x + 2, 4.5), "hazard_k")
    for (yc, r, mat, band) in ((-2.75, 1.75, "pipe", "orange"), (0.45, 1.4, "steel", "copper")):
        m.cylinder((-8, yc, zc), r, 16, "x", mat)
        for x in (-5, 3):
            m.cylinder((x, yc, zc), r + 0.55, 1, "x", "steel2")
            m.cylinder((x + 1, yc, zc), r + 0.05, 1, "x", band, only_solid=True)
    m.paint_top(K.rect_mask(m, -8, -3.0, 8, -2.0) & (m.heights() > TUBE_Z + 1), "steel")
    # catwalk: orange grating at TUBE_Z, hazard rail on the outside
    m.box(-8, 2.0, TUBE_Z - 2, 8, 4.5, TUBE_Z - 1, "gunmetal")
    m.box(-8, 2.0, TUBE_Z - 1, 8, 4.0, TUBE_Z, "orange")
    cw = K.rect_mask(m, -8, 2.0, 8, 4.0)
    m.paint_top(cw & (np.floor(X) % 3 == 0), "orange2")
    m.box(-8, 4.0, TUBE_Z - 1, 8, 4.5, TUBE_Z + 1, "hazard")
    for x in range(-8, 8, 4):
        m.box(x, 4.0, TUBE_Z - 1, x + 1, 4.5, TUBE_Z + 2, "hazard_k")
    K.vox(m, -3.5, 4.0, TUBE_Z + 1, "lamp_amber")
    m.anchor("a", -8, 0)
    m.anchor("b", 8, 0)
    m.anchor("lights", -3.5, 4.0)
    return m


def build_cablepylon():
    """Cable-car pylon: splayed lattice tower on a footing, white/orange
    aviation bands, a crossarm across y with sheave heads at both ends
    (anchors 'cable'), red warning lamp."""
    m = V.Model(10, 10, 30)
    X, Y = K.xy(m)
    # footing
    m.box(-5, -5, 0, 5, 5, 2, "gunmetal2")
    m.box(-4, -4, 2, 4, 4, 3, "gunmetal")
    K.hazard(m, K.ring_of_rect(m, -4, -4, 4, 4), period=2)
    # four legs tapering in toward the top
    ZT = 25
    for z in range(3, ZT):
        t = (z - 3) / (ZT - 3)
        h = 3.0 - 1.6 * t
        for (sx, sy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            K.vox(m, sx * h, sy * h, z, "steel" if (sx + sy) == 0 else "steel2")
        if z % 3 == 0:
            for s in np.arange(-h, h + 0.01, 1.0):
                for (px, py) in ((s, -h), (s, h), (-h, s), (h, s)):
                    K.vox(m, px, py, z, "gunmetal")
        # aviation bands near the top
        if z in (17, 18, 21, 22):
            for s in np.arange(-h, h + 0.01, 1.0):
                for (px, py) in ((s, -h), (s, h), (-h, s), (h, s)):
                    K.vox(m, px, py, z, "orange")
        if z in (19, 20, 23):
            for s in np.arange(-h, h + 0.01, 1.0):
                for (px, py) in ((s, -h), (s, h), (-h, s), (h, s)):
                    K.vox(m, px, py, z, "white")
    # head block + crossarm across y
    m.box(-2, -2, ZT, 2, 2, ZT + 2, "white")
    m.box(-1, -5, ZT + 1, 1, 5, ZT + 3, "orange")
    m.paint_top(K.rect_mask(m, -1, -5, 1, 5), "orange2")
    m.paint_top(K.rect_mask(m, -1, -1, 1, 1), "white2")
    # sheave heads (steel wheels) at the ends
    for sy in (-4.5, 3.5):
        m.box(-2, sy, ZT + 2, 2, sy + 1, ZT + 4, "steel")
        K.vox(m, -1.5, sy + 0.5, ZT + 4, "gunmetal2")
        K.vox(m, 1.5, sy + 0.5, ZT + 4, "gunmetal2")
        m.anchor("cable", 0, sy + 0.5)
    K.vox(m, 0.5, 0.5, ZT + 3, "lamp_red")
    m.anchor("lights", 0.5, 0.5)
    return m


def build_cablecar():
    """Hanging gondola: white cabin with an orange roof and skirt, lit amber
    window bands along both long sides, steel hanger grip on the roof."""
    m = V.Model(8, 6, 6)
    X, Y = K.xy(m)
    m.box(-3.5, -2.5, 0, 3.5, 2.5, 1, "gunmetal")
    m.box(-4, -3, 1, 4, 3, 4, "white")
    m.box(-4, -3, 1, 4, 3, 2, "orange", only_solid=True)
    # window bands on the long sides (top rim), white corner posts
    side = K.rect_mask(m, -3, -3, 3, -2) | K.rect_mask(m, -3, 2, 3, 3)
    m.paint_top(side & (np.floor(X) % 2 == 0), "window")
    m.paint_top(side & (np.floor(X) % 2 != 0), "window_dim")
    m.paint_top(K.rect_mask(m, -4, -3, -3, 3) | K.rect_mask(m, 3, -3, 4, 3), "white2")
    # roof
    m.box(-3, -2, 4, 3, 2, 5, "orange")
    m.paint_top(K.rect_mask(m, -3, -2, 3, 2) & (np.floor(X) % 2 == 0), "orange2")
    m.box(-1, -0.5, 5, 1, 0.5, 6, "steel")
    K.vox(m, -3.5, 0.5, 4, "lamp_red_dim")
    K.vox(m, 3.5, -0.5, 4, "lamp_white")
    m.anchor("cable", 0, 0)
    m.anchor("windows", 0, 0)
    return m


# ================================================================ main

MODELS = {
    "vx_hub_spire": build_spire,
    "vx_hub_dome": build_dome,
    "vx_hub_cross": build_cross,
    "vx_hub_frost": build_frost,
    "vx_hub_bastion": build_bastion,
    "vx_link_bridge": build_bridge,
    "vx_link_pipe": build_pipe,
    "vx_link_cablepylon": build_cablepylon,
    "vx_link_cablecar": build_cablecar,
}
SHORT = {k.split("_", 2)[2]: k for k in MODELS}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [SHORT.get(a, a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        if n not in MODELS:
            sys.exit("unknown model %s (choose from %s)" % (n, ", ".join(MODELS)))
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "top", int(m.heights().max()),
              {k: len(v) for k, v in man["anchors"].items()}, list(man["parts"]))


if __name__ == "__main__":
    main()
