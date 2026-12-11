"""Beltbreaker voxel hub station and industry structures.

Run from the repo root:
    python3 art/voxel/pipeline/station.py [names...] [--fast]
names: any of vx_station, vx_struct_depot, vx_struct_power, vx_struct_lab,
vx_struct_terminal (or the short forms station, depot, power, lab, terminal);
none = all. --fast skips Blender (.blend + preview renders).

Exports (godot/assets/voxel/, see voxlib.Model.export):
  vx_station           central commercial/mining hub, 72 x 72, depth 40:
                       command tower, docking ring (12 dock lamps), two landing
                       pads, cargo bay with gantry, comms platform
  vx_station_dish      rotating radar dish (part of vx_station), 10 x 10
  vx_struct_depot      storage depot, 56 x 48: silos, container yard, gantry (teal)
  vx_struct_power      power station, 64 x 52: reactor dome with glowing core,
                       cooling towers, solar wings, radiators (yellow)
  vx_struct_lab        research lab, 56 x 48: observatory dome, glass labs,
                       sensor field (blue)
  vx_struct_lab_dish   rotating sensor dish (part of vx_struct_lab), 12 x 12
  vx_struct_terminal   logistics terminal, 64 x 52: H landing pads, cargo racks,
                       control tower (green)

Manifest "parts" follow refinery.py: pos = where the part's pivot sits on the
body (game px from the body centre, x = vx * VOXEL, y = -vy * VOXEL); pivot =
pivot in the part sprite px from its centre; lift = mount height in game px
(z voxels * VOXEL) to pass as the part's height offset; spin/rpm.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_station as K  # noqa: E402
import kit_station2 as K2  # noqa: E402
import voxlib as V  # noqa: E402

TAU = math.tau


def gp(x, y):
    return [round(x * V.VOXEL, 2), round(-y * V.VOXEL, 2)]


# ================================================================ hub station

ST_SX, ST_SY, ST_SZ = 72, 72, 40
ST_DECK = 8
RING_R = 31.0
RING_IN, RING_OUT = 28.6, 33.6
RING_TOP = 7
PAD_A = (16.6, 16.6)          # landing pads on the diagonals
PAD_B = (-16.6, -16.6)
PAD_R = 6.2
COMMS = (16.4, -16.4)         # comms platform: rotating radar dish mast
COMMS_Z = 13
CARGO = (-22, 11, -11, 22)    # cargo bay platform (x0 y0 x1 y1)


def build_station():
    m = V.Model(ST_SX, ST_SY, ST_SZ)
    X, Y = K.xy(m)
    R = np.hypot(X, Y)
    A = np.arctan2(Y, X)

    # ---- docking ring: lower dark lip, white ring body, segment seams
    lip = (R >= RING_IN - 0.6) & (R < RING_OUT + 1.0)
    K2.extrude(m, lip, 0, RING_TOP - 3, "gunmetal2")
    ring = (R >= RING_IN) & (R < RING_OUT)
    K2.extrude(m, ring, 0, RING_TOP, "white")
    K2.extrude(m, ring & (R > RING_OUT - 1.2), RING_TOP - 3, RING_TOP - 1, "orange")
    m.paint_top(ring & (R > RING_OUT - 1.0), "white2")
    m.paint_top(ring & (R < RING_IN + 1.0), "white2")
    m.paint_top(ring & (np.abs(R - (RING_IN + 1.5)) < 0.5), "orange")
    # passenger windows along the ring's middle
    win_band = ring & (np.abs(R - (RING_R + 0.6)) < 0.55)
    K2.ring_windows(m, win_band, 0, 0, n=72, lit_every=6, frame="white2", duty=0.6)
    # segment seams half way between dock clamps
    seg = ring & (np.abs(np.sin(6 * (A - TAU / 24))) * R < 0.6)
    K.sink(m, seg, "gunmetal2")

    # ---- spokes (pressurised corridors) on the axes
    for k in range(4):
        a = k * math.pi / 2
        ca, sa = round(math.cos(a)), round(math.sin(a))
        if ca:
            x0, x1 = sorted((ca * 15, ca * 29.5))
            m.box(x0, -3, 0, x1, 3, 6, "white")
            sp = K.rect_mask(m, x0, -3, x1, 3)
            m.paint_top(sp & (np.abs(Y) > 2), "white2")
            K.window_strip(m, x0 + 1, x1 - 1, -1, along="x", pane=3, bright=3)
            K.window_strip(m, x0 + 1, x1 - 1, 0, along="x", pane=3, bright=3)
        else:
            y0, y1 = sorted((sa * 15, sa * 29.5))
            m.box(-3, y0, 0, 3, y1, 6, "white")
            sp = K.rect_mask(m, -3, y0, 3, y1)
            m.paint_top(sp & (np.abs(X) > 2), "white2")
            K.window_strip(m, y0 + 1, y1 - 1, -1, along="y", pane=3, bright=3)
            K.window_strip(m, y0 + 1, y1 - 1, 0, along="y", pane=3, bright=3)
        # orange collar where the spoke meets the ring
        cx, cy = ca * (RING_IN - 1.0), sa * (RING_IN - 1.0)
        m.box(cx - 2.5 + (0.5 if ca else 0) - (0.5 if not ca else 0) * 0, cy - 2.5, 0, cx + 2.5, cy + 2.5, 7, "orange")
        m.paint_top(K.rect_mask(m, cx - 2, cy - 2, cx + 2, cy + 2), "orange2")

    # ---- hub: chamfered octagon deck with skirt
    outer = K2.ngon(0, 0, 18.6, 8)
    inner = K2.ngon(0, 0, 17.6, 8)
    deck, edge = K2.skirt_deck(m, outer, inner, ST_DECK, seed=4, cell=6)

    # ---- landing pads on the diagonals, linked to the hub by short bridges
    lights = []
    pad_lamps = []
    for (px, py) in (PAD_A, PAD_B):
        s = 1 if px > 0 else -1
        br = [(s * 10.0 + 2.6, s * 10.0 - 2.6), (s * 10.0 - 2.6, s * 10.0 + 2.6),
              (px - 2.4 * s - 2.0, py - 2.4 * s + 2.0), (px - 2.4 * s + 2.0, py - 2.4 * s - 2.0)]
        K2.prism(m, br, 0, ST_DECK - 2, "gunmetal")
        bm = K2.poly_mask(m, br) & (m.heights() == ST_DECK - 2)
        m.paint_top(bm, "deck2")
        K.rivets(m, bm, every=2, mat="steel2")
        pad_lamps += K2.round_pad(m, px, py, PAD_R, ST_DECK, accent="orange", lamp="lamp_green", n_lamps=4)
        m.anchor("pads", px, py)

    # ---- comms platform (lower right): round deck, mast for the radar part
    cx, cy = COMMS
    br = [(10.0 + 2.6, -10.0 + 2.6), (10.0 - 2.6, -10.0 - 2.6), (cx - 4, cy - 1.2), (cx - 1.2, cy - 4)]
    K2.prism(m, br, 0, ST_DECK - 2, "gunmetal")
    m.paint_top(K2.poly_mask(m, br) & (m.heights() == ST_DECK - 2), "deck2")
    plat = K2.ngon(cx, cy, 6.6, 8)
    K2.prism(m, K2.ngon(cx, cy, 7.6, 8), 0, ST_DECK - 2, "gunmetal2")
    K2.prism(m, plat, 0, ST_DECK, "gunmetal")
    pm = K2.poly_mask(m, plat)
    m.paint_top(pm, "deck")
    K.hazard(m, K2.band(pm, 0, 1), period=4)
    m.cylinder((cx, cy, ST_DECK), 2.6, COMMS_Z - ST_DECK, "z", "white")
    m.cylinder((cx, cy, ST_DECK + 2), 2.61, 1, "z", "orange", only_solid=True)
    m.paint_top(K.disc_mask(m, cx, cy, 2.6), "gunmetal2")
    m.paint_top(K.disc_mask(m, cx, cy, 1.0), "steel")
    for (ox, oy) in ((4.2, 1.5), (-1.5, -4.2)):
        K.hvac(m, cx + ox - 1, cy + oy - 1, cx + ox + 1, cy + oy + 1, ST_DECK, h=2)
    K.vox(m, cx + 4.5, cy - 4.5, ST_DECK, "lamp_red")
    lights.append((cx + 4.5, cy - 4.5))

    # ---- cargo bay (upper left): platform, container stacks, portal gantry
    x0, y0, x1, y1 = CARGO
    bay = [(x0, y0 + 3), (x0 + 3, y0), (x1, y0), (x1, y1 - 3), (x1 - 3, y1), (x0, y1)]
    bay = [(-11.2, 13.0), (-13.0, 11.2), (-22.5, 11.2), (-22.5, 22.5), (-11.2, 22.5)]
    K2.prism(m, [(x - 0.8 * (x < -12), y + 0.8 * (y > 12)) for (x, y) in bay], 0, ST_DECK - 3, "gunmetal2")
    K2.prism(m, bay, 0, ST_DECK - 1, "gunmetal")
    bmask = K2.poly_mask(m, bay)
    K.seam_plating(m, bmask, a="deck", b="deck2", cell=5, seed=8, hatch=0.1)
    K.hazard(m, K2.band(bmask, 0, 1) & (X < -21.5), period=4)
    rnd = random.Random(5)
    cols = [("orange", "orange2"), ("white", "white2"), ("steel", "steel2"), ("teal", "teal2"), ("white", "white2"),
            ("rust", "rust2")]
    k = 0
    for cy0 in (12.5, 16.5):
        for cx0 in (-21.5, -15.5):
            if cx0 > -16 and cy0 < 13:
                continue
            h = ST_DECK - 1
            for s in range(rnd.choice([1, 2, 2])):
                c = cols[k % len(cols)]
                K2.container(m, cx0, cy0, cx0 + 5, cy0 + 3, h, 3, c[0], c[1], along="x")
                h += 3
                k += 1
    pts = K2.gantry(m, -20.0, -17.0, 11.0, 23.0, 18, along="y", trolley_at=0.62)
    lights += pts

    # ---- command tower: two stepped octagon tiers, bridge collar, glass crown
    t1 = K2.ngon(0, 0, 13.6, 8)
    m.polygon(t1, ST_DECK + 0.01, 15 - 0.01, "white")
    t1m = K2.poly_mask(m, t1)
    m.box(-14, -14, 10, 14, 14, 11, "orange", only_solid=True)
    m.paint_top(t1m, "white")
    K.seam_plating(m, K.erode(t1m, 3), a="white", b="white", cell=6, seam="white2", seed=9, hatch=0.0)
    K2.radial_seams(m, K.erode(t1m, 3), 0, 0, n=8, mat="white2", sink=True, phase=0.0, rmin=9.0)
    m.paint_top(K2.band(t1m, 0, 1), "white2")
    wins = K2.ring_windows(m, K2.band(t1m, 1, 1), 0, 0, n=40, lit_every=4)
    # orange corner panels on the tier-1 roof diagonals, roof units, small dishes
    for q in range(4):
        a = math.pi / 4 + q * math.pi / 2
        qx, qy = 10.2 * math.cos(a), 10.2 * math.sin(a)
        m.paint_top(K.disc_mask(m, qx, qy, 1.9) & K.erode(t1m, 2), "orange")
        m.paint_top(K.disc_mask(m, qx, qy, 0.9), "orange2")
    K.hvac(m, -11.0, -2.0, -8.0, 2.0, 15, h=2)
    K.hvac(m, -2.0, -11.0, 2.0, -8.0, 15, h=2)
    K.dish(m, 9.5, 1.5, 2.2, 15, 18)
    K.dish(m, 1.5, 9.5, 2.0, 15, 17)

    t2 = K2.ngon(0, 0, 8.6, 8)
    m.polygon(t2, 15.01, 23 - 0.01, "white")
    t2m = K2.poly_mask(m, t2)
    m.box(-9, -9, 18, 9, 9, 19, "orange", only_solid=True)
    m.paint_top(t2m, "white")
    m.paint_top(K2.band(t2m, 0, 1), "white2")
    wins += K2.ring_windows(m, K2.band(t2m, 1, 1), 0, 0, n=24, lit_every=3, phase=0.5)
    K2.radial_seams(m, K.erode(t2m, 2), 0, 0, n=8, mat="white2", sink=True, rmin=5.2)
    # bridge collar + glass crown
    m.cylinder((0, 0, 23), 5.2, 2, "z", "gunmetal")
    K.rivets(m, K.disc_mask(m, 0, 0, 4.4, 5.2), every=2, mat="steel2")
    m.ellipsoid((0, 0, 25), (4.2, 4.2, 3.6), "glass")
    m.paint_top(K.disc_mask(m, -1.3, 1.3, 1.0), "solar_line")
    m.paint_top(K.disc_mask(m, 0, 0, 4.2, 4.6) & (np.cos(A * 6) > 0.5), "window_dim")
    # antenna mast + beacon
    m.box(-0.5 - 1, -0.5 - 1, 28, 1, 1, 29, "gunmetal2")
    K.column(m, 0.5, 0.5, 28, ST_SZ - 2, "steel")
    K.vox(m, 0.5, 0.5, ST_SZ - 2, "lamp_white")
    K.vox(m, 0.5, 0.5, ST_SZ - 1, "lamp_red")
    for (dx, dy) in ((1, 0), (0, 1)):
        K.vox(m, 0.5 + dx, 0.5 + dy, ST_SZ - 6, "steel2")
    lights.append((0.5, 0.5))

    # ---- hub deck dressing: chevrons where spokes join, rail, greebles
    for k in range(4):
        a = k * math.pi / 2
        ca, sa = round(math.cos(a)), round(math.sin(a))
        cm = K.rect_mask(m, ca * 15.5 - 2.5, sa * 15.5 - 2.5, ca * 15.5 + 2.5, sa * 15.5 + 2.5) & deck & ~t1m
        if ca:
            K.chevrons(m, cm, along="x", centre=0, period=4, flip=ca < 0)
        else:
            K.chevrons(m, cm, along="y", centre=0, period=4, flip=sa < 0)
    e = edge & (m.heights() == ST_DECK)
    K.railing(m, e, mat="steel2", post="steel", every=4)
    free = deck & ~t1m & (m.heights() == ST_DECK)
    K.greebles(m, K.erode(free, 1), ST_DECK, 14, seed=12)

    # ---- dock lamps: clamp blocks on the ring, lamp on each (k * TAU / 12 from +x)
    for k in range(12):
        a = k * TAU / 12
        lx, ly = RING_R * math.cos(a), RING_R * math.sin(a)
        cm = K.disc_mask(m, lx, ly, 1.8) & ring
        m.paint_top(cm, "orange")
        m.paint_top(cm & ~K.disc_mask(m, lx, ly, 1.2), "orange2")
        K.vox(m, lx, ly, RING_TOP, "lamp_green")
        m.anchor("dock_lights", lx, ly)

    # ---- nav beacons on the ring rim: red on the +y half, green on -y
    for (a, col) in ((0.75 * math.pi, "lamp_red"), (0.25 * math.pi, "lamp_red"),
                     (-0.25 * math.pi, "lamp_green"), (-0.75 * math.pi, "lamp_green")):
        lx, ly = (RING_OUT - 0.6) * math.cos(a), (RING_OUT - 0.6) * math.sin(a)
        K.vox(m, lx, ly, RING_TOP, col)
        lights.append((lx, ly))
    for (lx, ly) in lights + pad_lamps:
        m.anchor("lights", lx, ly)
    for (wx, wy) in wins:
        m.anchor("windows", wx, wy)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 12
        m.anchor("windows", (RING_R + 0.6) * math.cos(a), (RING_R + 0.6) * math.sin(a))
    m.anchor("beacon", 0.5, 0.5)

    m.parts = {
        "dish": dict(sprite="vx_station_dish", pos=gp(cx, cy), pivot=[0, 0], spin=True, rpm=8,
                     lift=round(COMMS_Z * V.VOXEL, 2)),
    }
    m.extra = {"notes": "anchors: dock_lights (12, in order k*TAU/12 from +x around the docking ring, radius "
                        "%.1f voxels), lights (blink: beacons, pad lamps, gantry), windows, pads (landing pad "
                        "centres), beacon (mast top). parts: dish = radar on the comms mast, spins about its "
                        "centre; lift = mount height (game px)." % RING_R}
    return m


def build_station_dish():
    """Radar dish seen from above: curved white reflector bar on one side,
    feed boom to the other, hub on the pivot (sprite centre)."""
    m = V.Model(10, 10, 6)
    X, Y = K.xy(m)
    r = np.hypot(X + 3.0, Y)
    a = np.arctan2(Y, X + 3.0)
    refl = (np.abs(r - 6.0) < 0.8) & (np.abs(a) < 0.8)
    back = (np.abs(r - 5.0) < 0.5) & (np.abs(a) < 0.6) & ~refl
    ii, jj = np.nonzero(refl)
    m.g[ii, jj, 0:5] = V.M["white"]
    m.g[ii, jj, 4] = V.M["white2"]
    m.paint_top(refl & (np.abs(a) > 0.6), "orange")
    ii, jj = np.nonzero(back)
    m.g[ii, jj, 0:3] = V.M["steel2"]
    boom = (np.abs(Y) < 1.0) & (X > -4.5) & (X < 2.5)
    ii, jj = np.nonzero(boom)
    m.g[ii, jj, 1:3] = V.M["steel"]
    m.g[0, 4:6, 0:4] = V.M["gunmetal"]
    m.g[0, 4:6, 3] = V.M["dark"]
    hub = np.hypot(X, Y) < 1.6
    ii, jj = np.nonzero(hub)
    m.g[ii, jj, 0:4] = V.M["gunmetal"]
    m.paint_top(np.hypot(X, Y) < 0.8, "orange")
    K.vox(m, -4.5, 0.5, 4, "lamp_red")
    return m


# ================================================================ depot

DP_SX, DP_SY, DP_SZ = 56, 48, 30
DP_DECK = 4
DP_SILOS = [(-19.0, 15.0, 17), (-8.0, 15.0, 19), (-19.0, 3.5, 15), (-8.0, 3.5, 17)]


def build_depot():
    m = V.Model(DP_SX, DP_SY, DP_SZ)
    X, Y = K.xy(m)
    outer = [(-28, -20), (-24, -24), (24, -24), (28, -20), (28, 20), (24, 24), (-24, 24), (-28, 20)]
    inner = [(-27, -20), (-23, -23), (23, -23), (27, -20), (27, 20), (23, 23), (-23, 23), (-27, 20)]
    deck, edge = K2.skirt_deck(m, outer, inner, DP_DECK, seed=6, cell=6)
    lights, wins = [], []

    # ---- truck lane across the yard: dark lane with hazard edge dashes
    lane = K.rect_mask(m, -3, -3, 27, 3) & deck
    m.paint_top(lane, "deck2")
    m.paint_top(lane & (np.abs(Y) > 2) & (np.floor(X) % 4 < 2), "hazard")
    m.paint_top(lane & (np.abs(Y) < 0.6) & (np.floor(X) % 6 < 3), "white2")

    # ---- silo farm (upper left): four domed tanks, teal bands, pipe manifold
    for (sx, sy, h) in DP_SILOS:
        m.cylinder((sx, sy, DP_DECK), 6.2, 1, "z", "gunmetal")
        K.silo(m, sx, sy, 5.2, DP_DECK, h, band="orange", cap="steel")
        m.cylinder((sx, sy, h - 4), 5.21, 1, "z", "orange", only_solid=True)
        X_, Y_ = X - sx, Y - sy
        rr = np.hypot(X_, Y_)
        ribs = (rr > 1.5) & (rr < 4.4) & ((np.abs(X_) < 0.5) | (np.abs(Y_) < 0.5))
        m.paint_top(ribs, "white2")
        m.paint_top(K.disc_mask(m, sx, sy, 1.5), "orange")
        m.paint_top(K.disc_mask(m, sx, sy, 0.7), "dark")
    m.paint_top(K.disc_mask(m, -8.0, 15.0, 4.6, 5.3) & (X > -6), "orange")
    K.pipe_run(m, -19, -8, 9, 14, along="x", width=1, mat="pipe", flange="steel2", every=4)
    K.pipe_run(m, -14, -13, -2, 10, along="y", width=1, mat="copper", every=0)
    K.pipe_run(m, -2, 22, -14, 9, along="y", width=1, mat="copper", flange="steel", every=6)
    K.pipe_run(m, -2, 22, -3, 8, along="y", width=1, mat="pipe", flange="steel2", every=6, phase=3)
    # silo walkway between the pairs
    K.ladder(m, -14.5, 0.0, -12.5, 20.0, along="y")

    # ---- control office (lower left): white block, teal band, window rows
    ox0, oy0, ox1, oy1 = -26, -22, -6, -8
    K2.block(m, ox0, oy0, ox1, oy1, DP_DECK, 12, band_mat="orange", seed=7, cell=6)
    wins.append(K.window_strip(m, ox0 + 2, ox1 - 2, oy0 + 1, pane=3, bright=3))
    wins.append(K.window_strip(m, ox0 + 2, ox1 - 9, oy1 - 2, pane=3, bright=4))
    K2.corner_panels(m, ox0, oy0, ox1, oy1, "orange", "orange2", s=3)
    K.hvac(m, -21.0, -17.0, -16.0, -13.0, 12, h=2, fan_r=None)
    m.box(-14, -15, 12, -8, -10, 15, "white2")
    m.paint_top(K.rect_mask(m, -13, -14, -9, -11), "white")
    K.vox(m, -9.5, -10.5, 15, "window")
    t = K.antenna(m, -24.5, -9.5, 12, 22)
    lights.append(t[:2])
    K.dish(m, -10.5, -19.5, 1.8, 12, 15)

    # ---- container yard (right): stacks on either side of the lane
    rnd = random.Random(14)
    cols = [("orange", "orange2"), ("white", "white2"), ("orange", "orange2"), ("orange", "orange2"),
            ("steel", "steel2"), ("rust", "rust2"), ("white", "white2"), ("blue", "blue2")]
    stacks = {}
    for (cx0, cx1) in ((-2, 6), (10, 18), (19, 27)):
        for (cy0, cy1) in ((4, 8), (9, 13), (14, 18), (-8, -4), (-13, -9), (-18, -14)):
            n = rnd.choice([1, 2, 2, 3, 3, 4])
            if cx0 == 19 and cy0 in (14, -18):
                n = min(n, 1)
            h = DP_DECK
            for s in range(n):
                c = rnd.choice(cols)
                K2.container(m, cx0, cy0, cx1, cy1, h, 3, c[0], c[1], along="x")
                h += 3
            stacks[(cx0, cy0)] = h
    # yard corner bollards with chevrons on the lane mouth
    K.chevrons(m, K.rect_mask(m, 24, -3, 27, 3) & deck, along="x", centre=0, period=4)

    # ---- portal gantry over the yard on rails (spans y), trolley over the lane
    for xr in (6.0, 9.0):
        r = K.rect_mask(m, xr, -23, xr + 1, 23) & deck
        K.sink(m, r, "steel")
    lights += K2.gantry(m, 6.0, 10.0, -23.0, 23.0, 21, along="y", mat="orange", mat2="orange2",
                        trolley_at=0.52, lamp="lamp_amber")
    # a container hanging under the trolley (lifted)
    K2.container(m, 4.5, -1.8, 11.5, 1.8, 13, 3, "orange", "orange2", along="x")

    # ---- deck rail, greebles, corner lamps
    finish_free = deck & ~K.rect_mask(m, -3, -23, 28, 23)
    K2.finish_edge(m, edge, DP_DECK, seed=31, n=8, free=finish_free)
    for (lx, ly, c) in ((-27.5, 19.5, "lamp_red"), (-23.5, -23.5, "lamp_red"), (27.5, 19.5, "lamp_green"),
                        (27.5, -19.5, "lamp_green")):
        z = int(m.heights()[K.idx(m, lx, ly)])
        K.vox(m, lx, ly, z, c)
        lights.append((lx, ly))
    for p in lights:
        m.anchor("lights", *p)
    for p in wins:
        m.anchor("windows", *p)
    m.anchor("dock", 20.0, 0.0)
    m.extra = {"notes": "anchors: lights (blink), windows, dock (truck lane / cargo hand-off point)."}
    return m


# ================================================================ power station

PW_SX, PW_SY, PW_SZ = 64, 52, 36
PW_DECK = 4
REACTOR = (-6.0, 0.0)
TOWERS = [(18.5, 11.0, 30), (18.5, -11.5, 25)]


def build_power():
    m = V.Model(PW_SX, PW_SY, PW_SZ)
    X, Y = K.xy(m)
    lights, wins = [], []

    # ---- solar wings (left) on truss spars
    for yy in (14, -16):
        K.lattice(m, -33, -21, yy, 3, along="x", width=3, step=2)
    K.lattice(m, -25, 25, -27.5, 3, along="y", width=2, step=3, mat="steel2")
    K.solar_wing(m, -32, 2, -23, 25, 3, along="y", panel=7, cell=4)
    K.solar_wing(m, -32, -25, -23, -2, 3, along="y", panel=7, cell=4)
    # radiators (top and bottom outriggers)
    for (y0, y1, yl) in ((22, 26, 19), (-26, -22, -22)):
        for xl in (-12, 2):
            K.lattice(m, yl, yl + 3, xl, 3, along="y", width=2, step=2)
        K.radiator(m, -18, y0, -5, y1, 2, along="x")
        K.radiator(m, -3, y0, 10, y1, 2, along="x")

    # ---- deck
    outer = [(-22, -19), (-19, -22), (28, -22), (32, -18), (32, 18), (28, 22), (-19, 22), (-22, 19)]
    inner = [(-21, -19), (-19, -21), (28, -21), (31, -18), (31, 18), (28, 21), (-19, 21), (-21, 19)]
    deck, edge = K2.skirt_deck(m, outer, inner, PW_DECK, seed=9, cell=6)

    # ---- reactor: octagon base, coolant pumps, dome with glowing oculus
    rx, ry = REACTOR
    base = K2.ngon(rx, ry, 15.0, 8)
    K2.prism(m, base, PW_DECK, 9, "white2")
    bm = K2.poly_mask(m, base)
    m.box(rx - 16, ry - 16, 6, rx + 16, ry + 16, 7, "hazard", only_solid=True)
    m.paint_top(bm, "deck")
    K.hazard(m, K2.band(bm, 0, 1), period=4)
    for k in range(8):                                  # coolant pumps on the ring deck
        a = math.pi / 8 + k * math.tau / 8
        px, py = rx + 12.0 * math.cos(a), ry + 12.0 * math.sin(a)
        m.cylinder((px, py, 9), 1.6, 3, "z", "gunmetal")
        m.paint_top(K.disc_mask(m, px, py, 1.6), "steel2")
        m.paint_top(K.disc_mask(m, px, py, 1.6), "hazard")
        m.paint_top(K.disc_mask(m, px, py, 0.7), "gunmetal2")
    # dome
    m.cylinder((rx, ry, 9), 11.0, 2, "z", "white2")
    m.ellipsoid((rx, ry, 11), (10.4, 10.4, 9.0), "white")
    dm = K.disc_mask(m, rx, ry, 10.4)
    K2.radial_seams(m, dm, rx, ry, n=12, mat="white2", sink=False, rmin=5.0)
    m.paint_top(K.disc_mask(m, rx, ry, 9.6, 11.1), "hazard")
    m.paint_top(K.disc_mask(m, rx, ry, 9.6, 11.1) & (np.floor(np.arctan2(Y - ry, X - rx) / TAU * 24) % 2 == 0),
                "hazard_k")
    # yellow panels on the dome flanks (livery), rivet ring
    ang = np.arctan2(Y - ry, X - rx)
    rr = np.hypot(X - rx, Y - ry)
    m.paint_top(dm & (rr > 6.0) & (rr < 8.4) & (np.abs(np.sin(2 * ang)) < 0.2), "hazard")
    # oculus: containment well with a glowing core at the bottom
    m.carve(K._cyl_mask(m, rx, ry, 4.4, 15, PW_SZ))
    m.g[K.disc_mask(m, rx, ry, 4.4), 14] = V.M["lamp_amber"]
    m.g[K.disc_mask(m, rx, ry, 3.2), 14] = V.M["molten"]
    m.g[K.disc_mask(m, rx, ry, 1.6), 15] = V.M["molten"]
    m.paint_top(K.disc_mask(m, rx, ry, 4.4, 5.6), "gunmetal")
    K.rivets(m, K.disc_mask(m, rx, ry, 4.4, 5.6), every=2, mat="hazard")
    # containment cross-bars over the core
    for (dx, dy) in ((1, 0), (0, 1)):
        bars = (np.abs((X - rx + 0.5) * dy - (Y - ry + 0.5) * dx) < 0.6) & (rr < 5.0) & (rr > 2.6)
        m.g[bars, 17] = V.M["steel"]
    m.anchor("core", rx, ry)

    # ---- cooling towers (right): hyperboloids, the taller one behind
    for (tx, ty, tz) in TOWERS:
        m.cylinder((tx, ty, PW_DECK), 8.6, 2, "z", "gunmetal")
        K2.cooling_tower(m, tx, ty, 8.0, 5.8, 6.6, PW_DECK, tz, mat="white", band_mat="hazard")
        K.vox(m, tx + 6.0, ty + 1.5, tz - 1, "lamp_red")
        lights.append((tx + 6.0, ty + 1.5))
        m.anchor("steam", tx, ty)
    # pipes reactor -> towers
    for (yy, z) in ((9.0, 9), (-11.0, 9)):
        K.pipe_run(m, 7, 12, yy, z, along="x", width=2, mat="copper", flange="steel", every=3)

    # ---- switchyard (right edge): transformers with copper coils, pylons
    for (ty, h) in ((14.0, 9), (2.0, 10), (-8.0, 9)):
        m.box(26, ty - 3, PW_DECK, 31, ty + 3, h, "gunmetal")
        m.paint_top(K.rect_mask(m, 26, ty - 3, 31, ty + 3), "steel2")
        K.louvre(m, 26.0, ty - 3, 28.0, ty + 3, along="y")
        for dy in (-1.5, 1.5):
            m.cylinder((29.5, ty + dy, h), 0.9, 2, "z", "copper")
            K.vox(m, 29.5, ty + dy, h + 2, "brass")
        m.paint_top(K.rect_mask(m, 30, ty - 3, 31, ty + 3), "hazard")
    for (px, py) in ((29.0, -16.0), (24.0, -19.0)):
        K2.mast(m, px, py, PW_DECK, 16, tip="lamp_amber")
        lights.append((px, py))
    # control block (lower middle): yellow-trimmed, lit windows
    cx0, cy0, cx1, cy1 = 6, -21, 13, -13
    K2.block(m, cx0, cy0, cx1, cy1, PW_DECK, 11, band_mat="hazard", seams=False)
    wins.append(K.window_strip(m, cx0 + 1, cx1 - 1, cy0 + 1, pane=2, bright=2))
    wins.append(K.window_strip(m, cy0 + 2, cy1 - 1, cx0 + 1, along="y", pane=2, bright=3))
    m.paint_top(K.rect_mask(m, cx1 - 3, cy1 - 3, cx1, cy1), "hazard")
    t = K.antenna(m, cx1 - 1.5, cy1 - 1.5, 11, 20)
    lights.append(t[:2])
    # top service block
    K2.block(m, 6, 13, 12, 21, PW_DECK, 9, band_mat="hazard", seams=False)
    K.hvac(m, 7.0, 15.0, 11.0, 19.0, 9, h=2)

    finish_free = deck & ~bm & (X < 9)
    K2.finish_edge(m, edge, PW_DECK, seed=41, n=10, free=finish_free)
    for (lx, ly, c) in ((-21.5, 18.5, "lamp_red"), (-21.5, -18.5, "lamp_red"), (31.5, 17.5, "lamp_green"),
                        (31.5, -17.5, "lamp_green")):
        z = int(m.heights()[K.idx(m, lx, ly)])
        K.vox(m, lx, ly, z, c)
        lights.append((lx, ly))
    for p in lights:
        m.anchor("lights", *p)
    for p in wins:
        m.anchor("windows", *p)
    m.extra = {"notes": "anchors: core (reactor glow light, warm yellow), steam (cooling tower mouths), "
                        "lights (blink), windows."}
    return m


# ================================================================ research lab

LB_SX, LB_SY, LB_SZ = 56, 48, 34
LB_DECK = 4
OBS = (-12.0, 6.0)
LAB_DISH = (21.0, -13.0)
LAB_DISH_Z = 15


def build_lab():
    m = V.Model(LB_SX, LB_SY, LB_SZ)
    X, Y = K.xy(m)
    lights, wins = [], []
    outer = [(-28, -19), (-23, -24), (24, -24), (28, -20), (28, 20), (24, 24), (-23, 24), (-28, 19)]
    inner = [(-27, -19), (-23, -23), (24, -23), (27, -20), (27, 20), (24, 23), (-23, 23), (-27, 19)]
    deck, edge = K2.skirt_deck(m, outer, inner, LB_DECK, seed=11, cell=6)

    # ---- observatory: collar drum, white dome, open slit with telescope
    ox, oy = OBS
    m.cylinder((ox, oy, LB_DECK), 12.4, 5, "z", "white2")
    m.cylinder((ox, oy, LB_DECK + 2), 12.41, 1, "z", "orange", only_solid=True)
    m.paint_top(K.disc_mask(m, ox, oy, 12.4), "deck")
    K.rivets(m, K.disc_mask(m, ox, oy, 11.0, 12.4), every=3, mat="steel2")
    m.paint_top(K.disc_mask(m, ox, oy, 11.6, 12.5), "orange2")
    m.ellipsoid((ox, oy, LB_DECK + 5), (10.4, 10.4, 11.0), "white")
    dm = K.disc_mask(m, ox, oy, 10.4)
    K2.radial_seams(m, dm, ox, oy, n=16, mat="white2", sink=False, rmin=3.0, phase=0.1)
    m.paint_top(K.disc_mask(m, ox, oy, 9.6, 10.5), "white2")
    m.paint_top(K.disc_mask(m, ox, oy, 8.2, 9.6), "orange")
    m.paint_top(K.disc_mask(m, ox, oy, 8.2, 9.6) & (np.cos(np.arctan2(Y - oy, X - ox) * 16) > 0.7), "orange2")
    # slit: shutter gap running from the crown down toward the lower right
    sd = np.array([0.72, -0.69])
    u = (X - ox) * sd[0] + (Y - oy) * sd[1]
    v = -(X - ox) * sd[1] + (Y - oy) * sd[0]
    slit = (np.abs(v) < 1.6) & (u > -2.0) & (u < 10.5)
    hts = m.heights()
    for (i, j) in zip(*np.nonzero(slit & (hts > LB_DECK + 5))):
        m.g[i, j, max(hts[i, j] - 3, LB_DECK + 5):] = 0
    m.paint_top(slit & dm, "dark")
    rails = (np.abs(np.abs(v) - 2.1) < 0.5) & (u > -2.5) & (u < 10.0) & dm
    m.paint_top(rails, "orange")
    # telescope tube inside the slit, tilted toward its open end
    for t in np.arange(-1.0, 7.0, 0.5):
        tx, ty = ox + sd[0] * t, oy + sd[1] * t
        z = LB_DECK + 12 + t * 0.4
        m.ellipsoid((tx, ty, z), (1.2, 1.2, 1.2), "steel", only_empty=True)
    K.vox(m, ox + sd[0] * 7.0, oy + sd[1] * 7.0, int(LB_DECK + 15), "lamp_blue")
    K.vox(m, ox - 0.5, oy + 0.5, int(m.heights()[K.idx(m, ox - 0.5, oy + 0.5)]), "lamp_white")
    lights.append((ox + sd[0] * 7.0, oy + sd[1] * 7.0))

    # ---- glass labs (right): white walls, glazed roofs, blue livery
    lx0, ly0, lx1, ly1 = 3, 4, 25, 21
    K2.block(m, lx0, ly0, lx1, ly1, LB_DECK, 11, band_mat="orange", seams=False)
    wins.append(K2.glass_roof(m, lx0 + 2, ly0 + 2, lx1 - 2, ly1 - 2, 11, cell=3, lit=0.4, seed=3))
    m.paint_top(K.rect_mask(m, lx0 + 2, ly0 + 8, lx1 - 2, ly0 + 9), "white")  # roof ridge beam
    K.top_layer(m, K.rect_mask(m, lx0 + 2, ly0 + 8, lx1 - 2, ly0 + 9), "white", 0)
    K2.corner_panels(m, lx0, ly0, lx1, ly1, "orange", "orange2", s=3)
    bx0, by0, bx1, by1 = 3, -21, 15, -4
    K2.block(m, bx0, by0, bx1, by1, LB_DECK, 9, band_mat="orange", seams=False)
    wins.append(K2.glass_roof(m, bx0 + 2, by0 + 2, bx1 - 2, by1 - 2, 9, cell=3, lit=0.45, seed=8))
    K2.corner_panels(m, bx0, by0, bx1, by1, "orange", "orange2", s=3)
    # corridor between the labs, with a window strip
    m.box(6, -4, LB_DECK, 11, 4, 8, "white")
    m.paint_top(K.rect_mask(m, 6, -4, 11, 4), "white2")
    wins.append(K.window_strip(m, -4, 4, 8, along="y", pane=2, bright=2))
    # corridor to the observatory
    m.box(-2, 3, LB_DECK, 3, 8, 8, "white")
    m.paint_top(K.rect_mask(m, -2, 3, 3, 8), "white2")
    K.window_strip(m, -2, 3, 5, along="x", pane=2, bright=2)
    # roof machinery on the big lab
    K.hvac(m, 19.0, 15.0, 23.0, 19.0, 11, h=2)
    t = K.antenna(m, 23.5, 5.5, 11, 22, tip="lamp_blue")
    lights.append(t[:2])

    # ---- sensor tower for the rotating dish (lower right)
    dx, dy = LAB_DISH
    m.box(dx - 4, dy - 4, LB_DECK, dx + 4, dy + 4, 8, "gunmetal")
    m.paint_top(K.rect_mask(m, dx - 4, dy - 4, dx + 4, dy + 4), "deck")
    K.hazard(m, K.ring_of_rect(m, dx - 4, dy - 4, dx + 4, dy + 4), period=4)
    m.cylinder((dx, dy, 8), 2.4, LAB_DISH_Z - 8, "z", "white")
    m.cylinder((dx, dy, 11), 2.41, 1, "z", "orange", only_solid=True)
    m.paint_top(K.disc_mask(m, dx, dy, 2.4), "gunmetal2")

    # ---- sensor field (lower left): array of small dishes and masts
    sx0, sy0, sx1, sy1 = -25, -21, -3, -9
    field = K.rect_mask(m, sx0, sy0, sx1, sy1) & deck
    m.paint_top(field, "deck2")
    K.sink(m, field & ((np.floor(X) % 6 == 0) | (np.floor(Y) % 6 == 0)), "gunmetal2")
    k = 0
    for fy in (-18.0, -12.0):
        for fx in (-22.0, -16.0, -10.0, -5.0):
            if (k % 2) == 0:
                K.dish(m, fx, fy, 2.7, LB_DECK, LB_DECK + 4 + (k % 3))
                m.paint_top(K.disc_mask(m, fx, fy, 2.2, 2.9) & (Y < fy), "orange")
            else:
                K2.mast(m, fx, fy, LB_DECK, LB_DECK + 9, tip="lamp_blue")
                for d in (-1, 1):
                    K.vox(m, fx + d, fy, LB_DECK + 7, "steel2")
                    K.vox(m, fx, fy + d, LB_DECK + 5, "steel2")
                lights.append((fx, fy))
            k += 1

    finish_free = deck & ~K.rect_mask(m, -26, -22, -2, -8)
    K2.finish_edge(m, edge, LB_DECK, seed=51, n=10, free=finish_free)
    for (lx, ly, c) in ((-27.5, 18.5, "lamp_red"), (-22.5, -23.5, "lamp_red"), (27.5, 19.5, "lamp_green"),
                        (27.5, -19.5, "lamp_green")):
        z = int(m.heights()[K.idx(m, lx, ly)])
        K.vox(m, lx, ly, z, c)
        lights.append((lx, ly))
    for p in lights:
        m.anchor("lights", *p)
    for p in wins:
        m.anchor("windows", *p)
    m.anchor("telescope", ox, oy)
    m.parts = {
        "dish": dict(sprite="vx_struct_lab_dish", pos=gp(dx, dy), pivot=[0, 0], spin=True, rpm=4,
                     lift=round(LAB_DISH_Z * V.VOXEL, 2)),
    }
    m.extra = {"notes": "anchors: lights (blink; blue tips on the sensor masts), windows (glass labs), "
                        "telescope (observatory centre). parts: dish = sensor dish on the tower, spins slowly "
                        "about its centre; lift = mount height (game px)."}
    return m


def build_lab_dish():
    """Sensor dish seen from above: concave white bowl tilted toward +x (rim
    higher on the far side), blue rim marker, tripod to a glowing feed."""
    n = 12
    m = V.Model(n, n, 9)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    bowl = r < 5.6
    h = np.zeros(r.shape, int)
    hh = 2.0 + (r / 5.6) ** 2 * 2.5 - X * 0.28           # concave, tilted
    h[bowl] = np.clip(np.round(hh[bowl]), 1, 6).astype(int)
    for (i, j) in zip(*np.nonzero(bowl)):
        m.g[i, j, :h[i, j]] = V.M["white2"]
        m.g[i, j, h[i, j] - 1] = V.M["white"]
    rim = bowl & (r > 4.8)
    m.paint_top(rim, "white2")
    m.paint_top(rim & (np.abs(a) < 0.5), "orange")
    m.paint_top(bowl & (np.abs(r - 3.0) < 0.4), "white2")
    # tripod struts and feed
    for k in range(3):
        aa = k * TAU / 3 + 0.3
        for t in np.arange(1.0, 4.8, 0.5):
            px, py = math.cos(aa) * t, math.sin(aa) * t
            z = int(7 - t * 0.6)
            K.vox(m, px, py, z, "steel2")
    K.vox(m, -0.5, -0.5, 7, "gunmetal")
    K.vox(m, 0.5, -0.5, 7, "gunmetal")
    K.vox(m, -0.5, 0.5, 7, "gunmetal")
    K.vox(m, 0.5, 0.5, 8, "lamp_blue")
    return m


# ================================================================ logistics terminal

TM_SX, TM_SY, TM_SZ = 64, 52, 36
TM_DECK = 4
TM_PADS = [(-20.0, 11.0, 8), (-20.0, -12.0, 8), (2.0, -13.0, 7)]
TOWER = (23.0, 14.0)


def build_terminal():
    m = V.Model(TM_SX, TM_SY, TM_SZ)
    X, Y = K.xy(m)
    lights, wins = [], []
    outer = [(-32, -22), (-29, -26), (28, -26), (32, -22), (32, 22), (28, 26), (-29, 26), (-32, 22)]
    inner = [(-31, -22), (-28, -25), (28, -25), (31, -22), (31, 22), (28, 25), (-28, 25), (-31, 22)]
    deck, edge = K2.skirt_deck(m, outer, inner, TM_DECK, seed=13, cell=6)

    # ---- taxi lanes: hazard-edged lanes linking pads to the racks
    lane = (K.rect_mask(m, -31, -1.5, 31, 1.5) | K.rect_mask(m, -10, -25, -7, 25)) & deck
    K.sink(m, lane, "deck2")
    lane_edge = lane & ~K.erode(lane, 1)
    m.paint_top(lane_edge & ((np.floor(X) + np.floor(Y)) % 4 < 2), "hazard")
    m.paint_top(K.rect_mask(m, -31, -0.5, 31, 0.5) & deck & (np.floor(X) % 6 < 2), "orange")

    # ---- landing pads with H markings
    pad_l = []
    for (px, py, half) in TM_PADS:
        pad_l += K2.h_pad(m, px, py, half, TM_DECK + 3, accent="orange", lamp="lamp_green", edge_lamp=None)
        m.anchor("pads", px, py)

    # ---- cargo racks (lower right): framed shelves with crates
    rnd = random.Random(21)
    crate = [("orange", "orange2"), ("white2", "white"), ("orange2", "orange"), ("brass", "brass"), ("rust", "rust2"),
             ("steel", "steel2"), ("blue2", "blue"), ("white", "white2")]
    for (ry0, ry1) in ((-24, -21), (-19, -16), (-14, -11), (-9, -6)):
        rx0, rx1 = 12, 30
        m.box(rx0, ry0, TM_DECK, rx1, ry1, TM_DECK + 2, "gunmetal2")
        for x in range(rx0, rx1, 3):
            hgt = TM_DECK + rnd.choice([3, 4, 5, 6])
            c = rnd.choice(crate)
            m.box(x, ry0, TM_DECK + 2, x + 3, ry1, hgt, c[0])
            m.paint_top(K.rect_mask(m, x, ry0, x + 3, ry1), c[0])
            m.paint_top(K.rect_mask(m, x + 1, ry0 + 1, x + 2, ry1 - 1), c[1])
        # rack end frames (taller, cast the row's shadow), green end marker
        for xe in (rx0 - 1, rx1):
            m.box(xe, ry0, TM_DECK, xe + 1, ry1, TM_DECK + 8, "steel")
            m.paint_top(K.rect_mask(m, xe, ry0, xe + 1, ry1), "steel2")
        K.vox(m, rx1 + 0.5, ry0 + 1.5, TM_DECK + 8, "lamp_green")
        lights.append((rx1 + 0.5, ry0 + 1.5))
    K.ladder(m, 12.0, -5.0, 30.0, -3.0, along="x", rung="hazard")

    # ---- warehouse (top middle): roller-door roof, green trim, skylights
    wx0, wy0, wx1, wy1 = -6, 5, 13, 23
    K2.block(m, wx0, wy0, wx1, wy1, TM_DECK, 12, band_mat="orange2", seams=False)
    roof = K.rect_mask(m, wx0 + 1, wy0 + 1, wx1 - 1, wy1 - 1)
    K.louvre(m, wx0 + 2, wy0 + 2, wx1 - 2, wy1 - 2, along="y", mat="white")
    for xx in (wx0 + 5, wx0 + 13):
        sky = K.rect_mask(m, xx, wy0 + 3, xx + 2, wy1 - 3)
        K.sink(m, sky, "window_dim")
        m.paint_top(sky & (np.floor(Y) % 3 == 0), "glass")
    K2.corner_panels(m, wx0, wy0, wx1, wy1, "orange", "orange2", s=3)
    wins.append(((wx0 + wx1) / 2, (wy0 + wy1) / 2))
    m.paint_top(K.rect_mask(m, wx0 + 3, wy0, wx1 - 3, wy0 + 1), "hazard")   # door apron
    K.chevrons(m, K.rect_mask(m, wx0 + 3, wy0 - 3, wx1 - 3, wy0) & deck, along="y", centre=(wx0 + wx1) / 2,
               period=4, flip=True)
    _ = roof

    # ---- control tower (upper right): office block, shaft, glass cab, mast
    tx, ty = TOWER
    K2.block(m, 15, 4, 31, 23, TM_DECK, 10, band_mat="orange2", seed=4, cell=6)
    wins.append(K.window_strip(m, 16, 30, 5, pane=3, bright=3))
    wins.append(K.window_strip(m, 5, 22, 30, along="y", pane=3, bright=4))
    K2.corner_panels(m, 15, 4, 31, 23, "orange", "orange2", s=3)
    K.hvac(m, 16.0, 17.0, 19.0, 21.0, 10, h=2)
    m.cylinder((tx, ty, 10), 4.2, 2, "z", "gunmetal")
    m.cylinder((tx, ty, 10), 3.2, 17, "z", "white")
    for zb in (16, 22):
        m.cylinder((tx, ty, zb), 3.21, 1, "z", "orange2", only_solid=True)
    cab = K2.ngon(tx, ty, 6.6, 8)
    m.polygon(cab, 26.01, 29.99, "white2")
    cm = K2.poly_mask(m, cab)
    m.paint_top(cm, "white")
    wins += K2.ring_windows(m, K2.band(cm, 0, 2), tx, ty, n=16, lit_every=2, frame="white2", duty=0.7)
    m.cylinder((tx, ty, 30), 3.6, 1, "z", "gunmetal")
    m.paint_top(K.disc_mask(m, tx, ty, 3.6), "orange2")
    m.paint_top(K.disc_mask(m, tx, ty, 2.0), "gunmetal2")
    K.column(m, tx + 0.5, ty + 0.5, 31, TM_SZ - 1, "steel")
    K.vox(m, tx + 0.5, ty + 0.5, TM_SZ - 1, "lamp_green")
    K.dish(m, tx - 2.0, ty - 2.5, 1.6, 31, 32)
    lights.append((tx + 0.5, ty + 0.5))

    finish_free = deck & ~lane & (X < 11) & (Y < 4) & (Y > -24)
    K2.finish_edge(m, edge, TM_DECK, seed=61, n=8, free=finish_free & (X > -3))
    for (lx, ly, c) in ((-31.5, 21.5, "lamp_red"), (-31.5, -21.5, "lamp_red"), (31.5, -21.5, "lamp_green"),
                        (27.5, 25.5, "lamp_green")):
        z = int(m.heights()[K.idx(m, lx, ly)])
        K.vox(m, lx, ly, z, c)
        lights.append((lx, ly))
    for p in lights + pad_l:
        m.anchor("lights", *p)
    for p in wins:
        m.anchor("windows", *p)
    m.extra = {"notes": "anchors: pads (H pad centres, landing spots), lights (blink; pad corner lamps), "
                        "windows."}
    return m


# ================================================================ main

MODELS = {
    "vx_station": [("vx_station", build_station), ("vx_station_dish", build_station_dish)],
    "vx_struct_depot": [("vx_struct_depot", build_depot)],
    "vx_struct_power": [("vx_struct_power", build_power)],
    "vx_struct_lab": [("vx_struct_lab", build_lab), ("vx_struct_lab_dish", build_lab_dish)],
    "vx_struct_terminal": [("vx_struct_terminal", build_terminal)],
}
SHORT = {"station": "vx_station", "depot": "vx_struct_depot", "power": "vx_struct_power", "lab": "vx_struct_lab",
         "terminal": "vx_struct_terminal"}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [SHORT.get(a, a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        if n not in MODELS:
            sys.exit("unknown model %s (choose from %s)" % (n, ", ".join(MODELS)))
        for (name, fn) in MODELS[n]:
            m = fn()
            man = m.export(name, blend=not fast, preview=not fast)
            print(name, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"],
                  {k: len(v) for k, v in man["anchors"].items()}, list(man["parts"]))


if __name__ == "__main__":
    main()
