"""Beltbreaker settlement LANDMARKS and DECOR props (player station style:
white armour, gunmetal structure, orange livery, amber windows, cyan glow).

Run from the repo root:
    python3 art/voxel/pipeline/landmarks.py [names...] [--fast]
names: any model below (or the short form without vx_lm_ / vx_dec_); none =
all. --fast skips Blender (.blend + preview renders).

Landmarks (one per planet, ~70-110 voxels across, depth <= 40):
  vx_lm_elevator     space-elevator anchor: buttressed tether tower, climber
                     car on a glowing cyan tether
  vx_lm_statue       monument: giant miner with a pickaxe on a stepped plinth,
                     floodlit plaza
  vx_lm_greenhouse   farm: glass greenhouse domes and a vault hall with crops
  vx_lm_solarfarm    solar array wings on a truss spine, collector tower
  vx_lm_megadish     giant deep-space dish on a turntable gimbal
  vx_lm_habring      habitat wheel lying flat: lit ring, spokes, hub
  vx_lm_icetower     ice-harvesting tower, frosted tanks and pipes (frozen)
  vx_lm_forge        volcanic foundry: crucible, molten channels, heat
                     exchanger towers (volcanic)
  vx_lm_bazaar       market: striped stalls, neon signs, spire, landing pads
  vx_lm_bastion      star fort: big gun turrets, shield pylons, keep

Decor (gap fillers, ~16-30 voxels, depth <= 20):
  vx_dec_hab, vx_dec_antenna, vx_dec_tanks, vx_dec_pad, vx_dec_billboard,
  vx_dec_greenhouse, vx_dec_crates, vx_dec_radiator, vx_dec_pdturret_base

Anchors (game px from the body centre): "lights" on every lamp voxel,
landmarks also "beacon" (one point: their highest light; manifest
"beacon_z" = its voxel layer). vx_dec_pad: "pads" (landing spot);
vx_dec_pdturret_base: "mount" (turret pivot, manifest "mount_z" = deck layer).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_bld as B  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import kit_station2 as K2  # noqa: E402
import voxlib as V  # noqa: E402

TAU = math.tau
M = V.M


def polar(r, a, cx=0.0, cy=0.0):
    return (cx + r * math.cos(a), cy + r * math.sin(a))


# ================================================================ elevator


def build_elevator():
    m = V.Model(88, 88, 40)
    L = KL.Lights()
    X, Y = K.xy(m)
    R = np.hypot(X, Y)
    A = np.arctan2(Y, X)
    D = 4
    deck, edge = K2.skirt_deck(m, K2.ngon(0, 0, 43, 8), K2.ngon(0, 0, 41, 8), D, seed=5)
    # hazard anchor ring and cable trench around the tower foot
    K.sink(m, deck & (np.abs(R - 22) < 1.0), "dark")
    ring = deck & (np.abs(R - 24.2) < 0.9)
    s = np.floor((A + math.pi) / TAU * 48) % 2 == 0
    m.paint_top(ring & s, "hazard")
    m.paint_top(ring & ~s, "hazard_k")

    # four buttresses: sloped white ridges from the deck rim into the tower
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        ux, uy = math.cos(a), math.sin(a)
        along = X * ux + Y * uy
        across = -X * uy + Y * ux
        sel = (np.abs(across) < 3.0 + (36 - along) * 0.08) & (along > 8) & (along < 36)
        for (i, j) in zip(*np.nonzero(sel)):
            r = along[i, j]
            h = int(round(7 + (36 - r) / 28 * 15))
            m.g[i, j, :h] = M["white"]
            m.g[i, j, max(h - 4, 0):max(h - 2, 0)] = M["gunmetal"]
        ridge = sel & (np.abs(across) < 1.0)
        m.paint_top(ridge & (np.floor(along) % 4 < 2), "orange")
        m.paint_top(ridge & (np.floor(along) % 4 >= 2), "orange2")
        m.paint_top(sel & ~K.erode(sel, 1), "white2")
        for t in (14.5, 22.5, 30.5):
            L.top(m, ux * t + 0.5, uy * t + 0.5, "cyan")
        # foot pylon with a red lamp
        fx, fy = ux * 37.5, uy * 37.5
        m.box(fx - 2.5, fy - 2.5, 0, fx + 2.5, fy + 2.5, 9, "gunmetal")
        m.paint_top(K.rect_mask(m, fx - 2.5, fy - 2.5, fx + 2.5, fy + 2.5), "orange")
        m.paint_top(K.rect_mask(m, fx - 1, fy - 1, fx + 1, fy + 1), "gunmetal2")
        L.top(m, fx + 0.5, fy + 0.5, "lamp_red")

    # anchor house: octagonal white drum with windows and orange band
    house = K2.ngon(0, 0, 15.5, 8)
    K2.prism(m, house, 0, 14, "white")
    hm = K2.poly_mask(m, house)
    KL.side_band(m, hm, 10, 12, "orange")
    KL.drum_windows(m, 0, 0, 15.6, 5, 9, n=40, every=3, lit_every=2)
    m.paint_top(hm, "white2")
    K.seam_plating(m, K.erode(hm, 2), a="white", b="white", seam="white2", cell=6, hatch=0.0)
    K2.radial_seams(m, hm & ~K.disc_mask(m, 0, 0, 9), 0, 0, n=8, mat="gunmetal2")
    # tapering tower
    TT = 24
    for z in range(14, TT):
        r = 10.0 - 4.0 * (z - 14) / (TT - 14)
        m.cylinder((0, 0, z), r, 0.99, "z", "white")
    for z in range(14, TT):
        r = 10.0 - 4.0 * (z - 14) / (TT - 14)
        sh = K.disc_mask(m, 0, 0, r + 0.1) & ~K.disc_mask(m, 0, 0, r - 1.2)
        rib = sh & (np.abs(np.sin(4 * A)) < 0.22)
        m.g[rib & (m.g[:, :, z] != 0), z] = M["gunmetal"]
        glow = sh & (np.abs(np.sin(4 * A - math.pi / 2)) < 0.16)
        m.g[glow & (m.g[:, :, z] != 0), z] = M["cyan_dim" if z % 3 else "cyan"]
    m.cylinder((0, 0, 18), 9.4, 1, "z", "orange", only_solid=True)
    m.paint_top(K.disc_mask(m, 0, 0, 10.2), "white2")
    # collar with guide clamps
    m.cylinder((0, 0, TT), 6.6, 2, "z", "gunmetal")
    m.paint_top(K.disc_mask(m, 0, 0, 6.6), "orange")
    m.paint_top(K.disc_mask(m, 0, 0, 4.0), "gunmetal2")
    for k in range(6):
        L.add(m, *polar(5.8, k * TAU / 6 + 0.3), TT + 2, "lamp_amber")
    # tether: cyan core with a dim sheath up to the top layer
    m.cylinder((0, 0, TT), 2.0, 40 - TT, "z", "cyan_dim")
    m.cylinder((0, 0, TT), 1.2, 40 - TT, "z", "cyan")
    # climber car riding the tether
    CZ = 29
    car = K2.ngon(0, 0, 6.5, 8)
    K2.prism(m, car, CZ, CZ + 5, "white")
    cm = K2.poly_mask(m, car)
    KL.side_band(m, cm, CZ, CZ + 1, "orange")
    KL.drum_windows(m, 0, 0, 6.6, CZ + 2, CZ + 4, n=16, every=2, lit_every=2)
    m.paint_top(cm, "white2")
    m.paint_top(K.disc_mask(m, 0, 0, 5.0) & ~K.disc_mask(m, 0, 0, 2.2), "orange")
    m.paint_top(K.disc_mask(m, 0, 0, 2.2), "cyan")
    for k in range(4):
        cx, cy = polar(4.2, k * TAU / 4 + math.pi / 4)
        m.box(cx - 1, cy - 1, CZ - 2, cx + 1, cy + 1, CZ, "gunmetal")
        m.box(cx - 1, cy - 1, CZ + 5, cx + 1, cy + 1, CZ + 6, "gunmetal")
    L.add(m, 0.5, 0.5, 39, "lamp_white")
    L.add(m, -6.0, 0.5, CZ + 4, "lamp_red")
    L.add(m, 6.0, 0.5, CZ + 4, "lamp_green")

    # quadrant fill: container yard, a pad, pipe runs and greebles
    B.container_yard(m, 14, -9.5, 29, 9.5, D, along="y", L=6, W=3, seed=4, hmax=2, h=2)
    K2.round_pad(m, -26, 0, 7.5, D + 2, accent="orange")
    for (lx, ly) in ((-26 + 5.3, 0.5), (-26 - 5.3, 0.5)):
        L.pts.append((lx, ly, D + 2))
    KL.shuttle(m, -26, 0, D + 2, 0.4, L=10, W=6, lights=L)
    K.pipe_run(m, -9, 9, 22, D + 2, along="x", every=6)
    K.pipe_run(m, -9, 9, -24, D + 2, along="x", every=6)
    for (x, y) in ((0, 30), (0, -31)):
        m.box(x - 6, y - 3, 0, x + 6, y + 3, D + 5, "white2")
        m.paint_top(K.rect_mask(m, x - 6, y - 3, x + 6, y + 3), "gunmetal")
        K.louvre(m, x - 5, y - 2, x + 5, y + 2, along="x", hot="cyan_dim")
    K2.finish_edge(m, edge, D, seed=8, n=14, free=deck & (R > 26) & (R < 38))
    for k in range(8):
        L.top(m, *polar(40.0, k * TAU / 8), "lamp_amber" if k % 2 else "lamp_green")
    L.finish(m)
    return m


# ================================================================ statue


def build_statue():
    m = V.Model(72, 72, 40)
    L = KL.Lights()
    X, Y = K.xy(m)
    R = np.hypot(X, Y)
    A = np.arctan2(Y, X)
    # plaza: octagon with radial paving and an orange ring
    deck, edge = K2.skirt_deck(m, K2.ngon(0, 0, 35, 8), K2.ngon(0, 0, 33, 8), 3, seed=2)
    pl = deck & (R < 30)
    K2.radial_seams(m, pl & (R > 18), 0, 0, n=16, mat="deck2", sink=True)
    K.sink(m, pl & (np.abs(R - 25.5) < 0.6), "orange2")
    m.paint_top(pl & (np.abs(R - 24.5) < 0.6), "orange")
    # stepped plinth
    K2.prism(m, K2.ngon(0, 0, 18, 8), 0, 4, "gunmetal")
    K2.prism(m, K2.ngon(0, 0, 15, 8), 0, 6, "white2")
    K2.prism(m, K2.ngon(0, 0, 12.5, 8), 0, 8, "white")
    pm = K2.poly_mask(m, K2.ngon(0, 0, 12.5, 8))
    KL.side_band(m, pm, 6, 7, "orange")
    m.paint_top(pm, "white2")
    K2.radial_seams(m, pm & ~K.disc_mask(m, 0, 0, 3), 0, 0, n=8, mat="gunmetal2")
    m.paint_top(pm & ~K.erode(pm, 1), "orange")
    m.paint_top(K2.poly_mask(m, K2.ngon(0, 0, 18, 8)) & ~K2.poly_mask(m, K2.ngon(0, 0, 15, 8)), "deck")
    st = K2.poly_mask(m, K2.ngon(0, 0, 15, 8)) & ~pm
    m.paint_top(st, "white2")
    # brass plaque on the camera face (-y)
    for z in (4, 5):
        for x in np.arange(-4.5, 5, 1.0):
            K.vox(m, x, -14.4, z, "gold" if (z == 5 and int(x) % 2) else "brass")
    Z0 = 8
    S = "white"
    # boots and legs (wide stance)
    for sx in (-1, 1):
        m.box(sx * 4.5 - 3, -5, Z0, sx * 4.5 + 3, 2.5, Z0 + 3, "gunmetal")
        m.box(sx * 4.5 - 2.5, -4, Z0 + 3, sx * 4.5 + 2.5, 2, Z0 + 11, S)
        m.box(sx * 4.5 - 2.5, -4, Z0 + 6, sx * 4.5 + 2.5, -3, Z0 + 8, "orange", only_solid=True)
    # hips and belt
    m.box(-7.5, -3.5, Z0 + 11, 7.5, 2.5, Z0 + 13, "gunmetal")
    m.box(-1.5, -4, Z0 + 11, 1.5, -3.5, Z0 + 13, "brass")
    # torso (suit), chest plate, backpack
    m.box(-7.5, -4, Z0 + 13, 7.5, 3.5, Z0 + 22, S)
    m.box(-6, -5, Z0 + 15, 6, -4, Z0 + 21, "orange")
    m.box(-3.5, -5, Z0 + 17, 3.5, -4, Z0 + 19, "orange2", only_solid=True)
    K.vox(m, -3.5, -4.5, Z0 + 20, "cyan")
    K.vox(m, 3.5, -4.5, Z0 + 20, "lamp_amber")
    m.box(-6, 3.5, Z0 + 13, 6, 7.5, Z0 + 23, "gunmetal")
    for sx in (-3.0, 3.0):
        m.cylinder((sx, 6.0, Z0 + 13), 1.9, 11, "z", "steel")
        m.cylinder((sx, 6.0, Z0 + 16), 1.95, 1, "z", "cyan", only_solid=True)
        m.cylinder((sx, 6.0, Z0 + 20), 1.95, 1, "z", "cyan_dim", only_solid=True)
    # shoulder pads
    for sx in (-1, 1):
        m.ellipsoid((sx * 8.5, -0.3, Z0 + 21.5), (3.2, 3.8, 2.4), "orange")
    # neck + helmet with an amber visor, a crest and a head lamp
    m.cylinder((0, 0, Z0 + 22), 2.6, 2, "z", "gunmetal")
    m.ellipsoid((0, -0.3, Z0 + 26.5), (4.8, 4.8, 4.5), S)
    X3, Y3, Z3 = m._grid()
    vis = (m.g == M[S]) & (Y3 < -2.0) & (np.abs(Z3 - (Z0 + 26)) < 1.7) & (np.abs(X3) < 3.8) & (Z3 > Z0 + 23)
    m.g[vis] = M["window"]
    m.box(-1, -5.5, Z0 + 28, 1, 4.5, Z0 + 31, "orange", only_empty=True)
    m.box(-1, -5.5, Z0 + 28, 1, 4.5, Z0 + 31, "orange", only_solid=True)
    L.add(m, 0.5, -4.5, Z0 + 29, "lamp_white")
    # right arm raised, pickaxe held high (handle vertical, head across x)
    sh = (9.0, -0.5, Z0 + 20.5)
    el = (12.5, -1.0, Z0 + 24)
    hd = (15.0, -1.0, Z0 + 28)
    KL.line3(m, sh, el, S, r=2.0)
    KL.line3(m, el, hd, S, r=1.8)
    m.ellipsoid(el, (1.9, 1.9, 1.9), "orange")
    m.ellipsoid(hd, (2.0, 2.0, 2.0), "gunmetal")
    hx = 15.0
    KL.line3(m, (hx, -1.0, Z0 + 18), (hx, -1.0, 38.5), "copper", r=1.2)
    head = (hx, -1.0, 37.0)
    for (dx, dz) in ((-9.0, -3.5), (9.0, -3.5)):
        KL.line3(m, head, (hx + dx * 0.55, -1.0, 37.5 + dz * 0.1), "white", r=1.8)
        KL.line3(m, (hx + dx * 0.55, -1.0, 37.5 + dz * 0.1), (hx + dx, -1.0, 37.0 + dz), "white2", r=1.4)
        KL.line3(m, (hx + dx, -1.0, 37.0 + dz), (hx + dx * 1.05, -1.0, 37.0 + dz - 1.2), "steel2", r=0.7)
    m.ellipsoid(head, (2.2, 2.2, 2.0), "orange")
    # left arm down, gripping a planted rock drill
    sh = (-9.0, -0.5, Z0 + 20.5)
    el = (-12.0, -2.5, Z0 + 16)
    hd = (-12.5, -5.5, Z0 + 12.5)
    KL.line3(m, sh, el, S, r=2.0)
    KL.line3(m, el, hd, S, r=1.8)
    m.ellipsoid(el, (1.9, 1.9, 1.9), "orange")
    dxp, dyp = -12.5, -7.5
    m.cylinder((dxp, dyp, Z0 + 4), 2.2, 10, "z", "orange")
    m.cylinder((dxp, dyp, Z0 + 7), 2.25, 1, "z", "hazard_k", only_solid=True)
    m.cylinder((dxp, dyp, Z0 + 11), 2.25, 1, "z", "hazard", only_solid=True)
    m.cylinder((dxp, dyp, Z0 + 14), 1.4, 2, "z", "gunmetal")
    m.cylinder((dxp, dyp, 4), 0.7, Z0, "z", "steel", r2=1.4)
    m.ellipsoid(hd, (2.0, 2.0, 2.0), "gunmetal")
    K.vox(m, dxp + 2.2, dyp - 1.0, Z0 + 9, "cyan")
    # uplights on the plinth top rim
    for k in range(8):
        L.add(m, *polar(11.3, k * TAU / 8 + TAU / 16), 8, "lamp_white")
    # floodlights on the plaza aimed at the statue, light pools on the deck
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        fx, fy = polar(23.0, a)
        KL.floodlight(m, fx, fy, 3, 6, L)
        m.paint_top(K.disc_mask(m, *polar(17.5, a), 1.4) & deck, "white2")
    # flag posts with orange banners on the outer ring
    for k in range(8):
        a = k * TAU / 8 + TAU / 16
        fx, fy = polar(29.0, a)
        K.column(m, fx, fy, 3, 12, "steel")
        for dz in range(9, 12):
            K.vox(m, fx + math.cos(a + math.pi / 2), fy + math.sin(a + math.pi / 2), dz, "orange")
        L.add(m, fx, fy, 12, "lamp_red")
    # ore cart offering at the plinth's foot
    m.box(-5, -23, 3, 5, -19, 6, "gunmetal")
    m.box(-4, -22, 6, 4, -20, 7, "gold")
    K.vox(m, -1.5, -21.5, 7, "gold2")
    K.vox(m, 2.5, -20.5, 7, "brass")
    K.vox(m, 0.5, -21.0, 8, "gold")
    K2.finish_edge(m, edge, 3, seed=5, n=10, free=deck & (R > 30))
    L.finish(m)
    return m


# ================================================================ greenhouse


def build_greenhouse():
    m = V.Model(96, 78, 26)
    L = KL.Lights()
    X, Y = K.xy(m)
    D = 4
    deck, edge = B.deck_slab(m, -44, -35, 44, 35, D, c=7, seed=11)
    # glass corridor tubes linking the domes
    for (p0, p1) in (((-22, 8), (8, 12)), ((8, 12), (28, -14)), ((-22, 8), (-12, -18)), ((-12, -18), (28, -14))):
        KL.line3(m, (p0[0], p0[1], D + 1.5), (p1[0], p1[1], D + 1.5), "white2", r=2.0)
        KL.line3(m, (p0[0], p0[1], D + 2.5), (p1[0], p1[1], D + 2.5), "glass", r=1.0)
    KL.glass_dome(m, -22, 8, 17, D, 15, n_ribs=16, rings=4, seed=1, lights=L)
    KL.glass_dome(m, 8, 14, 12, D, 11, n_ribs=12, rings=3, seed=2, lights=L)
    KL.glass_dome(m, 28, -14, 11.5, D, 10, n_ribs=12, rings=3, seed=3, lights=L)
    KL.glass_dome(m, -12, -19, 10, D, 9, n_ribs=10, rings=3, seed=4, lights=L)
    KL.vault_hall(m, 14, 40, 16, 6.5, D, seed=6, lights=L)
    # water silos and pump house
    for (sx, sy) in ((-38, -26), (-31, -28)):
        K.silo(m, sx, sy, 3.4, D, D + 12, band="orange", cap="steel")
        L.top(m, sx + 0.5, sy + 0.5, "lamp_red")
    m.box(-38, -20, D, -30, -14, D + 5, "white")
    m.paint_top(K.rect_mask(m, -38, -20, -30, -14), "white2")
    K.louvre(m, -37, -19, -31, -15, along="x", hot="tractor_dim")
    K.pipe_run(m, -30, -22, -18, D + 2, along="x", every=4)
    # seed / produce containers by the loading edge
    B.container_yard(m, 4, -32, 18, -26, D, along="x", L=6, W=3, seed=9, hmax=2, h=2,
                     cols=[("banner", "olive"), ("orange", "orange2"), ("white", "white2")])
    # deck lamps
    for (lx, ly) in ((-42, 0), (42, 0), (0, 33), (0, -33), (-40, 30), (40, -31)):
        L.top(m, lx + 0.5, ly + 0.5, "lamp_green" if lx > 0 else "lamp_amber")
    free = deck & (m.heights() == D)
    K.greebles(m, K.erode(free, 2), D, 18, seed=5)
    B.finish_deck(m, D, edge, seed=12, n=0)
    L.finish(m)
    return m


# ================================================================ solar farm


def build_solarfarm():
    m = V.Model(110, 86, 40)
    L = KL.Lights()
    X, Y = K.xy(m)
    Zs = 9
    # truss spine along x on pylons
    for x0 in range(-54, 54, 1):
        pass
    K.lattice(m, -54, 54, -3, Zs, along="x", width=6, mat="gunmetal", brace="steel2", step=3)
    K.lattice(m, -54, 54, -3, Zs - 2, along="x", width=6, mat="steel2", brace="gunmetal2", step=3)
    m.box(-54, -1, Zs - 1, 54, 1, Zs, "orange")
    for x in range(-50, 52, 12):
        m.box(x - 1, -3, 0, x + 1, 3, Zs - 2, "gunmetal")
        m.box(x - 2, -4, 0, x + 2, 4, 2, "gunmetal2")
    # solar wings: 4 per side, each on its own stepped tilt (2 bands)
    wings = [(-52, -30), (-26, -6), (6, 26), (30, 52)]
    for (x0, x1) in wings:
        for sgn in (1, -1):
            y0, y1 = (5, 40) if sgn > 0 else (-40, -5)
            for b, (a0, a1) in enumerate(((5, 22), (23, 40))):
                yy0, yy1 = (a0, a1) if sgn > 0 else (-a1, -a0)
                K.solar_wing(m, x0, yy0, x1, yy1, Zs + b, along="x", panel=5, cell=3)
            # frame and arm
            fr = K.ring_of_rect(m, x0, y0, x1, y1) & (m.heights() > 0)
            m.paint_top(fr, "steel2")
            cx = (x0 + x1) / 2
            for yy in np.arange(min(y0, y1), max(y0, y1), 1.0):
                K.vox(m, cx + 0.5, yy + 0.5, Zs - 1, "gunmetal")
            m.box(cx - 1, min(y0, y1) if sgn > 0 else y1 - 2, Zs - 3, cx + 1,
                  y0 + 2 if sgn > 0 else max(y0, y1), Zs, "orange2")
            L.add(m, x0 + 0.5, (y1 - 0.5) if sgn > 0 else (y0 + 0.5), Zs + 1, "lamp_red" if sgn > 0 else "lamp_green")
    # central hub and collector tower
    K2.prism(m, K2.ngon(0, 0, 11, 8), 0, 8, "gunmetal")
    hm = K2.poly_mask(m, K2.ngon(0, 0, 10, 8))
    K2.prism(m, K2.ngon(0, 0, 10, 8), 0, 11, "white")
    KL.side_band(m, hm, 8, 9, "orange")
    KL.drum_windows(m, 0, 0, 10.2, 4, 7, n=28, every=3, lit_every=2)
    m.paint_top(hm, "white2")
    K2.radial_seams(m, hm & ~K.disc_mask(m, 0, 0, 6), 0, 0, n=8, mat="gunmetal2")
    # tower
    m.cylinder((0, 0, 11), 4.6, 20, "z", "white", r2=3.4)
    for z in range(11, 31, 4):
        m.cylinder((0, 0, z), 5.0, 1, "z", "gunmetal", only_solid=False)
    Xg, Yg, Zg = m._grid()
    A = np.arctan2(Y, X)
    for z in range(12, 31):
        sh = K.disc_mask(m, 0, 0, 5.1) & ~K.disc_mask(m, 0, 0, 3.0)
        m.g[sh & (np.abs(np.sin(2 * A)) < 0.25) & (m.g[:, :, z] != 0), z] = M["cyan_dim"]
    # receiver head: glowing amber band between gunmetal rings, lamp on top
    m.cylinder((0, 0, 31), 5.6, 7, "z", "gunmetal")
    m.cylinder((0, 0, 32), 5.65, 4, "z", "window", only_solid=True)
    m.cylinder((0, 0, 33), 5.7, 2, "z", "molten", only_solid=True)
    KL.drum_windows(m, 0, 0, 5.7, 32, 36, n=12, every=2, lit_every=1, dim="window", lit="molten")
    m.paint_top(K.disc_mask(m, 0, 0, 5.6), "white2")
    m.paint_top(K.disc_mask(m, 0, 0, 3.4), "orange")
    K.column(m, 0.5, 0.5, 38, 39, "steel")
    L.add(m, 0.5, 0.5, 39, "lamp_red")
    for k in range(6):
        L.add(m, *polar(4.8, k * TAU / 6), 38, "lamp_amber")
    # transformer yard on the hub with cyan coils
    for (cx, cy) in ((-6, -6), (6, 6), (-6, 6), (6, -6)):
        m.cylinder((cx, cy, 11), 1.6, 3, "z", "steel2")
        K.vox(m, cx, cy, 14, "cyan")
        L.pts.append((cx, cy, 14))
    # maintenance crawler on one wing
    m.box(8, 24, Zs + 2, 13, 29, Zs + 4, "orange")
    m.paint_top(K.rect_mask(m, 8, 24, 13, 29), "white")
    K.vox(m, 12.5, 26.5, Zs + 4, "window")
    L.add(m, 8.5, 24.5, Zs + 4, "lamp_amber")
    L.finish(m)
    return m


# ================================================================ megadish


def build_megadish():
    m = V.Model(80, 80, 40)
    L = KL.Lights()
    X, Y = K.xy(m)
    R = np.hypot(X, Y)
    A = np.arctan2(Y, X)
    D = 4
    deck, edge = K2.skirt_deck(m, K2.ngon(0, 0, 38, 8), K2.ngon(0, 0, 36, 8), D, seed=7)
    # turntable: rail ring and gunmetal drum
    tt = K.disc_mask(m, 0, 0, 22)
    K2.extrude(m, tt, 0, 7, "gunmetal")
    m.paint_top(tt & (R > 20.5), "steel")
    seg = np.floor((A + math.pi) / TAU * 40) % 2 == 0
    band = tt & (R > 18.8) & (R < 20.4)
    m.paint_top(band & seg, "hazard")
    m.paint_top(band & ~seg, "hazard_k")
    m.paint_top(tt & (R < 18.8), "deck")
    K2.radial_seams(m, tt & (R < 18.8) & (R > 6), 0, 0, n=12, mat="deck2")
    K.sink(m, deck & (np.abs(R - 23.5) < 0.6), "dark")
    # bogies on the rail
    for k in range(8):
        bx, by = polar(21.3, k * TAU / 8)
        m.box(bx - 1.5, by - 1.5, 6, bx + 1.5, by + 1.5, 8, "orange2")
    az = math.radians(128)
    tilt = math.radians(40)
    c = (-math.cos(az) * 4.0, -math.sin(az) * 4.0, 16.0)
    # elevation yoke: two orange arms rising from the turntable to the bearing
    ax_dir = (-math.sin(az), math.cos(az))
    for s in (1, -1):
        bx, by = c[0] + ax_dir[0] * 9 * s, c[1] + ax_dir[1] * 9 * s
        fx, fy = ax_dir[0] * 12 * s, ax_dir[1] * 12 * s
        KL.line3(m, (fx, fy, 7), (bx, by, c[2] - 1), "orange", r=2.2)
        KL.line3(m, (fx, fy, 7), (bx, by, c[2] - 1), "orange2", r=1.0)
        m.ellipsoid((bx, by, c[2] - 1), (2.4, 2.4, 2.4), "gunmetal")
    # counterweight behind the dish
    cwx, cwy = -math.cos(az) * 13, -math.sin(az) * 13
    pts = KL.rot_rect(cwx, cwy, -3, 3, 12, az)
    K2.prism(m, pts, 7, 14, "gunmetal2")
    cwm = K2.poly_mask(m, pts)
    m.paint_top(cwm, "gunmetal")
    K.hazard(m, cwm & ~K.erode(cwm, 1))
    KL.line3(m, (0, 0, 7), (c[0], c[1], c[2] - 2), "gunmetal", r=3.0)
    f = 20.0
    Rd = 25.0
    focus, n, u, v = KL.tilted_dish(m, c, Rd, f, tilt, az)
    # feed tripod and horn
    for k in range(3):
        p = KL.dish_point(c, n, u, v, f, Rd - 2.0, k * TAU / 3 + math.pi / 2)
        KL.line3(m, p, focus, "steel2", r=0.6)
    m.ellipsoid(focus, (1.8, 1.8, 1.8), "gunmetal")
    KL.line3(m, focus, tuple(focus[k] - n[k] * 2.5 for k in range(3)), "white", r=1.2)
    tip = tuple(focus[k] + n[k] * 1.8 for k in range(3))
    L.add(m, tip[0], tip[1], int(tip[2]), "lamp_red")
    # rim lamps
    for k in range(6):
        p = KL.dish_point(c, n, u, v, f, Rd - 0.4, k * TAU / 6)
        if p[2] < m.sz - 0.5:
            L.add(m, p[0], p[1], int(p[2]), "lamp_amber" if k % 2 else "lamp_red")
    # control block and cable trays on the platform
    m.box(-34, 4, 0, -24, 16, D + 6, "white")
    KL.rect_windows(m, -34, 4, -24, 16, D + 2, D + 5, every=3, lit_every=2)
    m.paint_top(K.rect_mask(m, -34, 4, -24, 16), "white2")
    K.hvac(m, -32, 6, -27, 11, D + 6, h=2)
    K.dish(m, -27.5, 13.5, 1.8, D + 6, D + 9)
    L.add(m, -27.5, 13.5, D + 11, "lamp_white")
    for (lx, ly) in ((30, 15), (-15, -31), (15, -31), (30, -15), (-30, -15)):
        L.top(m, lx + 0.5, ly + 0.5, "lamp_amber")
    K2.finish_edge(m, edge, D, seed=3, n=16, free=deck & (R > 25) & (R < 34))
    L.finish(m)
    return m


# ================================================================ habitat ring


def build_habring():
    m = V.Model(100, 100, 24)
    L = KL.Lights()
    X, Y = K.xy(m)
    R = np.hypot(X, Y)
    A = np.arctan2(Y, X)
    RI, RO = 37.0, 47.0
    H = 9
    ring = (R >= RI) & (R < RO)
    K2.extrude(m, ring & (R > RI - 0.8) & (R < RO + 0.8), 0, 3, "gunmetal2")
    K2.extrude(m, ring, 0, H, "white")
    # outer wall: two window decks and an orange band
    KL.drum_windows(m, 0, 0, RO, 3, 7, n=120, every=3, lit_every=3, row_every=2)
    KL.side_band(m, ring, 7, 8, "orange")
    # roof: outer white, window strip, hydroponics glass strip on the inner half
    m.paint_top(ring & (R > RO - 1.0), "white2")
    m.paint_top(ring & (R < RI + 1.0), "white2")
    wb = ring & (np.abs(R - (RO - 2.4)) < 0.55)
    K2.ring_windows(m, wb, 0, 0, n=96, lit_every=4, frame="white2", duty=0.6)
    hyd = ring & (R > RI + 1.4) & (R < RI + 4.6)
    ph = np.floor((A + math.pi) / TAU * 48) % 4 == 0
    K.sink(m, hyd & ~ph, "glass")
    hx = hyd & ~ph & (np.floor((A + math.pi) / TAU * 240) % 3 != 0)
    m.paint_top(hx & (np.floor(R * 2) % 2 == 0), "banner")
    m.paint_top(hx & (np.floor(R * 2) % 2 == 1), "green_glow_dim")
    m.paint_top(hyd & ph, "white2")
    # segment collars at the spokes and between them
    for k in range(12):
        a = k * TAU / 12
        col = ring & (np.abs(np.angle(np.exp(1j * (A - a)))) * R < 2.2)
        m.g[col & (R > RI - 0.6), :H + 2] = M["white"]
        m.paint_top(col, "gunmetal" if k % 2 else "orange")
        if k % 2 == 0:
            L.top(m, *polar(RO - 1.2, a), "lamp_red")
            L.top(m, *polar(RI + 0.8, a), "lamp_green")
        else:
            L.top(m, *polar(RO - 1.2, a), "lamp_amber")
    # spokes: six tubes with lit bands
    for k in range(6):
        a = k * TAU / 6
        p0 = polar(12.0, a)
        p1 = polar(RI + 0.5, a)
        KL.line3(m, (p0[0], p0[1], 5.0), (p1[0], p1[1], 5.0), "white", r=2.6)
        for t in np.arange(16, RI - 2, 5.0):
            q = polar(t, a)
            KL.line3(m, (q[0], q[1], 2.2), (q[0], q[1], 7.8), "orange", r=0.9)
        sp = (np.abs(np.angle(np.exp(1j * (A - a)))) * R < 0.6) & (R > 13) & (R < RI)
        m.paint_top(sp & (np.floor(R) % 4 != 0), "window_dim")
        m.paint_top(sp & (np.floor(R) % 8 == 2), "window")
    # hub: drum, window band, dome and docking mast
    K2.extrude(m, K.disc_mask(m, 0, 0, 13), 0, 10, "white")
    KL.drum_windows(m, 0, 0, 13, 3, 8, n=36, every=3, lit_every=2, row_every=3)
    KL.side_band(m, K.disc_mask(m, 0, 0, 13), 8, 9, "orange")
    m.paint_top(K.disc_mask(m, 0, 0, 13), "white2")
    K2.dome(m, 0, 0, 10, 10, 6, mat="white", seams=8, seam_mat="gunmetal2")
    K2.ring_windows(m, K.disc_mask(m, 0, 0, 9.0, 10.0), 0, 0, n=24, lit_every=3, frame="white2")
    m.cylinder((0, 0, 15), 2.6, 3, "z", "gunmetal")
    m.cylinder((0, 0, 18), 1.2, 4, "z", "steel")
    m.paint_top(K.disc_mask(m, 0, 0, 2.6) & ~K.disc_mask(m, 0, 0, 1.3), "orange")
    L.add(m, 0.5, 0.5, 22, "lamp_white")
    for k in range(4):
        L.add(m, *polar(11.8, k * TAU / 4 + TAU / 8), 10, "cyan")
    L.finish(m)
    return m


# ================================================================ ice tower


def build_icetower():
    m = V.Model(82, 78, 40)
    L = KL.Lights()
    X, Y = K.xy(m)
    D = 4
    deck, edge = B.deck_slab(m, -37, -35, 37, 35, D, c=6, seed=17)
    KL.frost(m, deck, frac=0.22, seed=2)
    TX, TY = -6.0, 4.0
    # pipe runs from tanks to the tower (under everything else)
    K.pipe_run(m, -30, TX, -20, D + 3, along="x", width=2, every=5)
    K.pipe_run(m, TX, 30, 20, D + 3, along="x", width=2, every=5)
    K.pipe_run(m, -20, 20, 22, D + 3, along="y", width=2, every=5)
    K.pipe_run(m, -28, -8, -32, D + 3, along="y", width=2, every=5)
    # harvester tower: hex body, frost rings, crown, drill mast
    hexp = K2.ngon(TX, TY, 10, 6, 0)
    K2.prism(m, hexp, 0, 30, "white")
    hm = K2.poly_mask(m, hexp)
    for zb in (9, 16, 23):
        KL.side_band(m, hm, zb, zb + 2, "rock_ice")
    KL.side_band(m, hm, 27, 28, "orange")
    shell = hm & ~K.erode(hm, 1)
    A = np.arctan2(Y - TY, X - TX)
    KL.shell_windows(m, shell, 12, 15, (A + math.pi) / TAU * 30, every=3, lit_every=2)
    KL.shell_windows(m, shell, 19, 22, (A + math.pi) / TAU * 30, every=3, lit_every=3)
    # vertical coolant lines on the hex corners
    for k in range(6):
        px, py = polar(9.6, k * TAU / 6, TX, TY)
        K.column(m, px, py, D, 28, "cyan_dim" if k % 2 else "pipe")
    crown = K2.ngon(TX, TY, 12, 6, 0)
    K2.prism(m, crown, 30, 34, "gunmetal")
    cm = K2.poly_mask(m, crown)
    KL.side_band(m, cm, 31, 32, "orange")
    m.paint_top(cm, "deck")
    K.hazard(m, cm & ~K.erode(cm, 1))
    m.paint_top(K.disc_mask(m, TX, TY, 5), "white2")
    m.cylinder((TX, TY, 34), 4.2, 3, "z", "white")
    K.sink(m, K.disc_mask(m, TX, TY, 3.0), "cyan")
    m.paint_top(K.disc_mask(m, TX, TY, 1.6), "tractor_dim")
    K.column(m, TX + 0.5, TY + 0.5, 37, 39, "steel")
    L.add(m, TX + 0.5, TY + 0.5, 39, "lamp_red")
    for k in range(6):
        L.add(m, *polar(10.8, k * TAU / 6 + TAU / 12, TX, TY), 34, "cyan" if k % 2 else "lamp_white")
    # spherical frosted tanks on legs
    for (sx, sy, r) in ((22, 18, 7.5), (24, -4, 6.5), (-26, 20, 7.0)):
        for k in range(4):
            lx, ly = polar(r * 0.7, k * TAU / 4 + TAU / 8, sx, sy)
            m.box(lx - 0.5, ly - 0.5, D, lx + 0.5, ly + 0.5, D + 6, "gunmetal")
        m.ellipsoid((sx, sy, D + 4 + r), (r, r, r), "white")
        m.box(sx - r - 1, sy - r - 1, D + 3 + r, sx + r + 1, sy + r + 1, D + 5 + r, "orange", only_solid=True)
        KL.frost(m, K.disc_mask(m, sx, sy, r), frac=0.5, seed=int(sx * 7 + sy))
        m.paint_top(K.disc_mask(m, sx, sy, r * 0.3), "white2")
        m.paint_top(K.disc_mask(m, sx, sy, 1.0), "steel")
        L.add(m, sx + 0.5, sy - r + 1.5, D + 4 + r, "cyan")
    # tall frosted cylinder tanks
    for (sx, sy) in ((-26, -10), (-26, -22), (-16, -26)):
        m.cylinder((sx, sy, D), 4.4, 20, "z", "white")
        for zb in range(D + 3, D + 20, 5):
            m.cylinder((sx, sy, zb), 4.45, 2, "z", "rock_ice", only_solid=True)
        m.ellipsoid((sx, sy, D + 20), (4.0, 4.0, 2.0), "rock_ice")
        m.cylinder((sx, sy, D + 17), 4.5, 1, "z", "orange", only_solid=True)
        m.paint_top(K.disc_mask(m, sx, sy, 1.6), "orange")
        m.paint_top(K.disc_mask(m, sx, sy, 0.9), "steel")
        L.top(m, sx + 3.0, sy + 0.5, "lamp_amber")
    # ice block stockpile and a loader gantry
    rnd = random.Random(5)
    for i in range(4):
        for j in range(3):
            n = rnd.choice([1, 1, 2, 2, 3])
            for k in range(n):
                x0, y0 = 10 + i * 4, -32 + j * 4
                m.box(x0, y0, D + k * 3, x0 + 3, y0 + 3, D + k * 3 + 3, "rock_ice")
                m.paint_top(K.rect_mask(m, x0, y0, x0 + 3, y0 + 3), "white")
                K.top_paint(m, x0 + 0.5, y0 + 0.5, "cyan_dim")
    B.tower_crane(m, 31, -27, D, D + 20, (14, -21), counter_len=7)
    L.pts.append((14, -21, D + 21))
    K.greebles(m, K.erode(deck & (m.heights() == D), 2), D, 14, seed=3,
               mats=("gunmetal", "steel2", "rock_ice", "white2"))
    for (lx, ly) in ((-35, 33), (35, 33), (35, -33), (-35, -33)):
        L.top(m, lx + 0.5, ly + 0.5, "lamp_amber")
    L.finish(m)
    return m


# ================================================================ forge


def build_forge():
    m = V.Model(92, 82, 36)
    L = KL.Lights()
    X, Y = K.xy(m)
    D = 5
    deck, edge = B.deck_slab(m, -43, -38, 43, 38, D, c=7, seed=23)
    # scorched deck: rusty / gunmetal2 patches
    KL.frost(m, deck, frac=0.4, seed=9, mat="rusty")
    KL.frost(m, deck, frac=0.15, seed=4, mat="gunmetal2")
    CX, CY = -14.0, 4.0

    def channel(p0, p1, w=3.0):
        Lx = math.dist(p0, p1)
        ux, uy = (p1[0] - p0[0]) / Lx, (p1[1] - p0[1]) / Lx
        along = (X - p0[0]) * ux + (Y - p0[1]) * uy
        across = -(X - p0[0]) * uy + (Y - p0[1]) * ux
        ch = (along >= 0) & (along <= Lx) & (np.abs(across) <= w / 2 + 1)
        inner = ch & (np.abs(across) <= w / 2)
        m.g[ch, D:] = 0
        m.g[ch, D - 1] = M["gunmetal2"]
        m.g[ch & ~inner, D - 1] = M["ember"]
        m.g[ch & ~inner, D] = M["gunmetal2"]
        m.g[inner, D - 2] = M["furnace"]
        m.g[inner, D - 1] = 0
        m.g[inner & (np.abs(across) < 0.8), D - 2] = M["molten"]
        return ch
    # molten channels: crucible -> casting beds, and a cross channel
    chs = channel((CX, CY), (34, 24)) | channel((CX, CY), (34, -20)) | channel((CX, CY), (-14, -34))
    # casting beds: ingot moulds glowing
    for (bx, by) in ((26, 18), (26, -27)):
        for i in range(4):
            for j in range(3):
                x0, y0 = bx + i * 4, by + j * 3
                m.box(x0, y0, D, x0 + 3, y0 + 2, D + 1, "gunmetal2")
                m.paint_top(K.rect_mask(m, x0 + 0.6, y0 + 0.6, x0 + 2.4, y0 + 1.4),
                            "molten" if (i + j) % 3 == 0 else ("furnace" if (i + j) % 3 == 1 else "ember"))
    # crucible: dark drum with rust bands, copper ribs, molten pool
    m.cylinder((CX, CY, 0), 13.0, 20, "z", "gunmetal2")
    for zb in (8, 14):
        m.cylinder((CX, CY, zb), 13.05, 2, "z", "rusty", only_solid=True)
    A = np.arctan2(Y - CY, X - CX)
    rib = K.disc_mask(m, CX, CY, 13.1) & ~K.disc_mask(m, CX, CY, 12.0) & (np.abs(np.sin(8 * A)) < 0.2)
    for z in range(0, 20):
        m.g[rib & (m.g[:, :, z] != 0), z] = M["copper"]
    KL.drum_windows(m, CX, CY, 13.1, 4, 6, n=32, every=2, lit_every=2, dim="ember", lit="furnace")
    m.cylinder((CX, CY, 20), 13.6, 2, "z", "steel2")
    m.paint_top(K.disc_mask(m, CX, CY, 13.6) & ~K.disc_mask(m, CX, CY, 12.4), "orange")
    m.carve(K._cyl_mask(m, CX, CY, 10.6, 16, m.sz))
    pool = K.disc_mask(m, CX, CY, 10.6)
    m.paint_top(pool, "furnace")
    Rr = np.hypot(X - CX, Y - CY)
    m.paint_top(pool & (Rr < 7.5) & (np.sin(X * 0.9) + np.cos(Y * 1.1) > -0.6), "molten")
    m.paint_top(pool & (Rr > 9.5), "ember")
    # crust islands on the pool
    for (dx, dy) in ((-3, 2), (4, -3), (1, 5)):
        m.paint_top(K.disc_mask(m, CX + dx, CY + dy, 1.2), "rusty")
    # stirrer bridge across the crucible
    m.box(CX - 1.5, CY - 14, 20, CX + 1.5, CY + 14, 23, "orange")
    K.sink(m, K.rect_mask(m, CX - 0.5, CY - 13, CX + 0.5, CY + 13), "orange2")
    m.box(CX - 2.5, CY - 2.5, 20, CX + 2.5, CY + 2.5, 25, "gunmetal")
    m.paint_top(K.rect_mask(m, CX - 2.5, CY - 2.5, CX + 2.5, CY + 2.5), "steel2")
    L.add(m, CX + 0.5, CY + 13.5, 23, "lamp_amber")
    L.add(m, CX + 0.5, CY - 13.5, 23, "lamp_amber")
    # heat-exchanger towers: finned, glowing slots
    for k, (tx, ty) in enumerate(((10, 28), (19, 28), (28, 28), (37, 28))):
        h = 26 - (k % 2) * 4
        m.box(tx - 3.5, ty - 6, 0, tx + 3.5, ty + 6, h, "gunmetal")
        fins = K.rect_mask(m, tx - 3.5, ty - 6, tx + 3.5, ty + 6) & (np.floor(Y) % 2 == 0)
        for z in range(D + 2, h - 2):
            m.g[fins & K.ring_of_rect(m, tx - 3.5, ty - 6, tx + 3.5, ty + 6), z] = M["radiator"]
        KL.rect_windows(m, tx - 3.5, ty - 6, tx + 3.5, ty + 6, D + 1, h - 4, every=2, lit_every=5,
                        dim="ember", lit="furnace", frame="gunmetal2")
        m.box(tx - 3.5, ty - 6, h - 4, tx + 3.5, ty + 6, h - 2, "rusty", only_solid=True)
        K.vent_grille(m, tx - 2.5, ty - 5, tx + 2.5, ty + 5, h, glow="furnace", along="y")
        L.top(m, tx - 3.0, ty + 5.5, "lamp_red")
    # chimneys
    for (sx, sy) in ((-36, 28), (-36, 16)):
        top_ = K.chimney(m, sx, sy, 3.6, 0, 34, band="orange")
        m.anchor("smoke", sx, sy)
        L.pts.append((sx + 3.0, sy + 1.08, 33))
    # copper heat pipes from the crucible to the exchangers
    K.pipe_run(m, -2, 40, 20, D + 3, along="x", width=2, mat="copper", every=6)
    K.pipe_run(m, -38, -26, 0, D + 3, along="x", width=2, mat="copper", every=4)
    # slag tips
    for (sx, sy, r) in ((-34, -26, 6), (-26, -31, 4)):
        m.ellipsoid((sx, sy, D), (r, r, r * 0.6), "rock3")
        m.paint_top(K.disc_mask(m, sx, sy, r * 0.4), "ember")
    K2.gantry(m, 18, 22, -36, 12, D + 14, along="y", mat="orange", mat2="orange2", trolley_at=0.45)
    L.pts.extend([(18.5, 11.5, D + 14), (21.5, -35.5, D + 14)])
    for (lx, ly) in ((-41, 36), (41, -36), (41, 36), (-41, -36)):
        L.top(m, lx + 0.5, ly + 0.5, "lamp_amber")
    B.finish_deck(m, D, edge, seed=31, n=10, avoid=chs)
    L.finish(m)
    return m


# ================================================================ bazaar


STALL_COLS = [("orange", "white"), ("blue", "white"), ("teal", "ivory"), ("red", "ivory"), ("hazard", "hazard_k"),
              ("rust", "ivory"), ("gold", "ivory"), ("blue2", "teal"), ("olive", "ochre"), ("copper", "white")]
NEON = ["cyan", "lamp_red", "green_glow", "teal_glow", "lamp_blue", "red_glow", "window", "lamp_amber"]


def build_bazaar():
    m = V.Model(104, 86, 36)
    L = KL.Lights()
    X, Y = K.xy(m)
    D = 3
    deck, edge = K2.skirt_deck(m, B.chamfer(-51, -41, 51, 41, 9), B.chamfer(-49, -39, 49, 39, 8), D, seed=9)
    rnd = random.Random(7)
    SX, SY = -6.0, 0.0
    R = np.hypot(X - SX, Y - SY)
    A = np.arctan2(Y - SY, X - SX)
    # plaza: chequered tiles around the spire, radial lanes, outer promenade
    plaza = deck & (R < 13.5)
    m.paint_top(plaza & ((np.floor(X) + np.floor(Y)) % 2 == 0), "white2")
    m.paint_top(plaza & ((np.floor(X) + np.floor(Y)) % 2 == 1), "deck")
    m.paint_top(deck & (np.abs(R - 13.8) < 0.6), "orange")
    lanes = deck & (R > 14) & (np.abs(np.sin(3 * (A - math.pi / 6))) * R < 2.4)
    m.paint_top(lanes & ((np.floor(X) + np.floor(Y)) % 2 == 0), "white2")
    m.paint_top(lanes & ((np.floor(X) + np.floor(Y)) % 2 == 1), "deck2")
    # stalls in two rings, varied sizes and colours, gaps on the lanes
    k = 0
    for (rr, n, off) in ((20.5, 10, 0.0), (32.0, 14, 0.17)):
        for q in range(n):
            a = q * TAU / n + off
            if abs(math.sin(3 * (a - math.pi / 6))) * rr < 4.5:
                continue
            cx, cy = polar(rr, a, SX, SY)
            w = rnd.choice([7, 8, 9])
            d = rnd.choice([6, 7])
            if abs(cy) + d / 2 > 37 or abs(cx) + w / 2 > 47:
                continue
            KL.stall(m, cx - w / 2, cy - d / 2, cx + w / 2, cy + d / 2, D, STALL_COLS[(k * 3) % len(STALL_COLS)],
                     lights=L if k % 2 == 0 else None, h=5 + rnd.choice([0, 1, 1]))
            k += 1
    # neon sign boards on the lanes
    for q, mat in enumerate(("cyan", "lamp_red", "green_glow", "teal_glow", "red_glow", "window")):
        a = q * TAU / 6 + math.pi / 6
        cx, cy = polar(25.0, a + 0.21, SX, SY)
        KL.neon_sign(m, cx - 3, cy - 0.5, cx + 3, cy + 0.5, D + 7, D + 11, face=mat, seed=q + 50, lights=L)
    # spire: octagon tower with neon rings and a holo crown
    K2.prism(m, K2.ngon(SX, SY, 8, 8), 0, 12, "white")
    sm = K2.poly_mask(m, K2.ngon(SX, SY, 8, 8))
    KL.drum_windows(m, SX, SY, 8.2, 4, 10, n=24, every=3, lit_every=2, row_every=3)
    KL.side_band(m, sm, 10, 11, "orange")
    m.paint_top(sm, "white2")
    m.cylinder((SX, SY, 12), 5.0, 18, "z", "white", r2=3.6)
    for (z, mat) in ((15, "cyan"), (19, "lamp_red"), (23, "green_glow"), (27, "teal_glow")):
        m.cylinder((SX, SY, z), 5.3 - (z - 12) * 0.08, 1, "z", mat)
    m.ellipsoid((SX, SY, 31.5), (3.4, 3.4, 2.6), "teal_glow_dim")
    m.ellipsoid((SX, SY, 31.5), (2.2, 2.2, 2.0), "teal_glow")
    K.column(m, SX + 0.5, SY + 0.5, 33, 35, "steel")
    L.add(m, SX + 0.5, SY + 0.5, 35, "lamp_red")
    for (z, k2) in ((15, 0), (19, 1), (23, 2), (27, 3)):
        L.pts.append(polar(5.0 - (z - 12) * 0.08, k2 * 1.3, SX, SY) + (z,))
    # landing pads with parked haulers
    for (px, py, ang) in ((38, 24, 2.3), (39, -20, -2.2)):
        lamps = K2.round_pad(m, px, py, 9.0, D + 2, accent="orange", n_lamps=6)
        for (lx, ly) in lamps:
            L.pts.append((lx, ly, D + 2))
        KL.shuttle(m, px, py, D + 2, ang, L=12, W=7, lights=L, stripe="blue" if py > 0 else "orange")
    # big holo billboards on the west end facing the camera
    KL.neon_sign(m, -47, -37, -37, -35, D + 6, D + 15, face="lamp_blue", seed=3, lights=L)
    KL.neon_sign(m, -47, 33, -39, 35, D + 6, D + 13, face="red_glow", seed=4, lights=L)
    # string lights around the plaza
    for q in range(16):
        L.top(m, *polar(13.8, q * TAU / 16, SX, SY), NEON[q % len(NEON)])
    K2.finish_edge(m, edge, D, seed=6, n=12, free=deck & (np.abs(X) > 44))
    L.finish(m)
    return m


# ================================================================ bastion


def build_bastion():
    m = V.Model(104, 104, 36)
    L = KL.Lights()
    X, Y = K.xy(m)
    R = np.hypot(X, Y)
    A = np.arctan2(Y, X)
    rot = -math.pi / 2          # one point facing the camera (-y)
    star = []
    for k in range(10):
        r = 50.0 if k % 2 == 0 else 33.0
        star.append(polar(r, rot + k * TAU / 10))
    sm = K2.poly_mask(m, star)
    inner = K.erode(sm, 6)
    wall = sm & ~inner
    # courtyard and walls
    K2.extrude(m, sm, 0, 3, "gunmetal2")
    K2.extrude(m, inner, 0, 4, "gunmetal")
    K.seam_plating(m, inner, a="deck", b="deck2", cell=8, seed=4, hatch=0.15)
    K2.extrude(m, wall, 0, 11, "white")
    KL.side_band(m, sm, 0, 4, "gunmetal")
    KL.side_band(m, sm, 7, 9, "orange")
    # wall walk (sunk), merlons on the outer lip
    walk = K.erode(sm, 3) & ~K.erode(sm, 5)
    K.sink(m, walk, "deck")
    lip = sm & ~K.erode(sm, 2)
    merl = lip & ((np.floor(X) + np.floor(Y)) % 4 < 2)
    m.paint_top(lip, "white2")
    K.top_layer(m, merl, "white", 0)
    m.paint_top(wall & ~K.erode(sm, 5) & K.erode(sm, 5 - 1) & ~walk, "white2")
    # gate on the camera-facing inner corner
    gx, gy = polar(33.0, rot + TAU / 10)
    # point platforms: 3 turrets, 2 shield pylons
    tips = [polar(43.0, rot + k * TAU / 5) for k in range(5)]
    for k, (tx, ty) in enumerate(tips):
        a = rot + k * TAU / 5
        if k in (0, 2, 3):
            # big twin-gun turret
            m.cylinder((tx, ty, 0), 8.0, 13, "z", "gunmetal")
            ring = K.disc_mask(m, tx, ty, 8.0) & ~K.disc_mask(m, tx, ty, 6.6)
            s = np.floor((np.arctan2(Y - ty, X - tx) + math.pi) / TAU * 28) % 2 == 0
            m.paint_top(ring & s, "hazard")
            m.paint_top(ring & ~s, "hazard_k")
            m.cylinder((tx, ty, 13), 6.0, 2, "z", "gunmetal2")
            body = KL.rot_rect(tx, ty, -6, 5, 10, a)
            K2.prism(m, body, 15, 20, "white")
            bm = K2.poly_mask(m, body)
            KL.side_band(m, bm, 16, 17, "orange")
            m.paint_top(bm, "white2")
            m.paint_top(K2.poly_mask(m, KL.rot_rect(tx, ty, -5, 3, 4, a)) & bm, "orange")
            m.paint_top(K2.poly_mask(m, KL.rot_rect(tx, ty, 2.5, 4, 2, a)) & bm, "window")
            ux, uy = math.cos(a), math.sin(a)
            nx, ny = -uy, ux
            for s2 in (-2.2, 2.2):
                p0 = (tx + ux * 4 + nx * s2, ty + uy * 4 + ny * s2, 18.0)
                p1 = (tx + ux * 19 + nx * s2, ty + uy * 19 + ny * s2, 20.5)
                KL.line3(m, p0, p1, "gunmetal", r=1.25)
                KL.line3(m, p0, (p0[0] + ux * 3, p0[1] + uy * 3, p0[2] + 0.5), "steel2", r=1.7)
                KL.line3(m, (p1[0] - ux * 2, p1[1] - uy * 2, p1[2] - 0.3), p1, "dark", r=1.6)
            L.add(m, tx - ux * 5.5 + nx * 4.5, ty - uy * 5.5 + ny * 4.5, 20, "lamp_red")
        else:
            # shield pylon: tapered obelisk with cyan coil rings and crown
            m.box(tx - 5, ty - 5, 0, tx + 5, ty + 5, 12, "gunmetal")
            pm = K.rect_mask(m, tx - 5, ty - 5, tx + 5, ty + 5)
            K.hazard(m, pm & ~K.erode(pm, 1))
            for z in range(12, 33):
                hw = 3.5 - (z - 12) * 0.08
                m.box(tx - hw, ty - hw, z, tx + hw, ty + hw, z, "white")
            for z in range(14, 32, 4):
                m.cylinder((tx, ty, z), 4.6, 1, "z", "cyan_dim")
                m.cylinder((tx, ty, z), 4.6, 1, "z", "gunmetal", only_solid=True) if False else None
                m.box(tx - 3.8, ty - 3.8, z, tx + 3.8, ty + 3.8, z, "cyan", only_solid=True)
            m.ellipsoid((tx, ty, 34), (2.4, 2.4, 2.2), "cyan")
            m.paint_top(K.disc_mask(m, tx, ty, 1.0), "plasma")
            L.add(m, tx + 0.5, ty + 0.5, 35, "plasma")
            for (dx, dy) in ((-4.5, -4.5), (4.5, 4.5), (-4.5, 4.5), (4.5, -4.5)):
                L.top(m, tx + dx, ty + dy, "cyan")
    # central keep
    K2.prism(m, K2.ngon(0, 0, 15, 8), 0, 12, "white")
    km = K2.poly_mask(m, K2.ngon(0, 0, 15, 8))
    KL.drum_windows(m, 0, 0, 15.2, 4, 10, n=40, every=3, lit_every=3, row_every=3)
    KL.side_band(m, km, 10, 11, "orange")
    m.paint_top(km, "white2")
    K.seam_plating(m, K.erode(km, 2), a="white", b="white", seam="white2", cell=6, hatch=0.0)
    K2.prism(m, K2.ngon(0, 0, 9, 8), 12, 18, "white2")
    k2m = K2.poly_mask(m, K2.ngon(0, 0, 9, 8))
    KL.drum_windows(m, 0, 0, 9.2, 13, 16, n=24, every=2, lit_every=2)
    m.paint_top(k2m, "gunmetal")
    K2.dome(m, 0, 0, 5.5, 18, 4, mat="glass", rim="white2", seams=6, seam_mat="white2")
    K.dish(m, 5.5, 5.5, 2.4, 18, 21)
    K.column(m, -5.5, -5.5, 18, 26, "steel")
    L.add(m, -5.5, -5.5, 26, "lamp_red")
    # shield emitter studs around the courtyard, ammo bunkers, gate
    for k in range(5):
        a = rot + TAU / 10 + k * TAU / 5
        bx, by = polar(24.0, a)
        pts = KL.rot_rect(bx, by, -3, 3, 7, a)
        K2.prism(m, pts, 0, 7, "gunmetal")
        pm = K2.poly_mask(m, pts)
        m.paint_top(pm, "orange2")
        m.paint_top(pm & K.erode(pm, 1), "orange")
        L.top(m, bx, by, "lamp_amber")
    for (lx, ly) in tips:
        pass
    m.box(gx - 4, gy - 3, 0, gx + 4, gy + 3, 4, "hazard_k")
    K.hazard(m, K.rect_mask(m, gx - 4, gy - 3, gx + 4, gy + 3))
    # wall lamps
    for k in range(10):
        a = rot + k * TAU / 10 + TAU / 20
        r = 41.5 if k % 2 == 0 else 40.5
        p = polar(r, a)
        L.top(m, p[0], p[1], "lamp_red" if k % 2 else "lamp_amber")
    L.finish(m)
    return m


# ================================================================ decor


def build_dec_hab():
    m = V.Model(26, 20, 16)
    L = KL.Lights()
    m.box(-12, -9, 0, 12, 9, 2, "gunmetal2")
    m.box(-11, -8, 0, 7, 8, 10, "white")
    KL.rect_windows(m, -11, -8, 7, 8, 3, 9, every=3, lit_every=2, row_every=3)
    KL.side_band(m, K.rect_mask(m, -11, -8, 7, 8), 9, 10, "orange")
    m.paint_top(K.rect_mask(m, -11, -8, 7, 8), "white2")
    K.seam_plating(m, K.rect_mask(m, -10, -7, 6, 7), a="white", b="white", seam="white2", cell=5, hatch=0.0)
    m.box(7, -6, 0, 11, 2, 6, "white2")
    m.box(7, -6, 0, 11, -5, 4, "orange", only_solid=True)
    m.paint_top(K.rect_mask(m, 7, -6, 11, 2), "gunmetal")
    K.vox(m, 10.5, -2.5, 6, "window")
    K.hvac(m, -9, 1, -3, 6, 10, h=2, fan_r=None)
    K.window_strip(m, -9, 5, -4, along="x", pane=3, bright=2)
    K.antenna(m, 4.5, 5.5, 10, 14, tip="lamp_red")
    L.pts.append((4.5, 5.5, 14))
    L.add(m, 10.5, 1.5, 6, "lamp_green")
    L.add(m, -10.5, -7.5, 10, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_dec_antenna():
    m = V.Model(22, 22, 20)
    L = KL.Lights()
    m.box(-10, -10, 0, 10, 10, 2, "gunmetal")
    dm = K.rect_mask(m, -10, -10, 10, 10)
    K.seam_plating(m, dm, cell=5, hatch=0.0)
    K.hazard(m, dm & ~K.erode(dm, 1))
    # lattice mast with orange bands
    for (dx, dy) in ((-1, -1), (0, -1), (-1, 0), (0, 0)):
        K.column(m, 3 + dx + 0.5, 3 + dy + 0.5, 2, 19, "steel")
    for z in range(4, 19, 4):
        m.box(1.5, 1.5, z, 4.5, 4.5, z, "orange")
    L.add(m, 3.5, 3.5, 19, "lamp_red")
    for (x, y, h) in ((-6.5, 5.5, 14), (6.5, -6.5, 11), (-2.5, -7.5, 9)):
        K.antenna(m, x, y, 2, h, tip="lamp_red")
        m.box(x - 1, y - 1, 2, x + 1, y + 1, 3, "gunmetal2")
        L.pts.append((x, y, h))
    K.dish(m, -5.0, -3.0, 3.6, 2, 6)
    L.pts.append((-5.0, -3.0, 8))
    m.box(3, -9, 0, 9, -3, 6, "white")
    KL.rect_windows(m, 3, -9, 9, -3, 2, 5, every=2, lit_every=2)
    m.paint_top(K.rect_mask(m, 3, -9, 9, -3), "white2")
    m.paint_top(K.rect_mask(m, 4, -8, 8, -4), "gunmetal")
    L.finish(m, beacon=False)
    return m


def build_dec_tanks():
    m = V.Model(24, 22, 16)
    L = KL.Lights()
    m.box(-11, -10, 0, 11, 10, 2, "gunmetal2")
    K.seam_plating(m, K.rect_mask(m, -11, -10, 11, 10), cell=5, hatch=0.0)
    for (x, y, r, h, band) in ((-5, 3, 5.0, 14, "orange"), (5.5, 4.5, 4.0, 11, "orange"),
                               (3, -5.5, 3.4, 9, "cyan_dim"), (-6.5, -6.5, 2.6, 7, "orange")):
        m.cylinder((x, y, 2), r, h - 2, "z", "white")
        for zb in (4, h - 4):
            m.cylinder((x, y, zb), r + 0.05, 1, "z", band, only_solid=True)
        m.ellipsoid((x, y, h), (r - 0.4, r - 0.4, 1.6), "white")
        m.paint_top(K.disc_mask(m, x, y, r - 0.3, r + 0.1), "white2")
        m.paint_top(K.disc_mask(m, x, y, 0.8), "steel")
    K.pipe_run(m, -10, 10, -1, 4, along="x", width=1, every=4)
    K.pipe_run(m, -10, 10, 8, 4, along="y", width=1, every=4)
    L.top(m, -5.5, 6.5, "lamp_red")
    L.top(m, 9.5, -9.5, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_dec_pad():
    m = V.Model(28, 28, 12)
    L = KL.Lights()
    lamps = K2.round_pad(m, 0, 0, 12.5, 3, accent="orange", n_lamps=8)
    for (lx, ly) in lamps:
        L.pts.append((lx, ly, 3))
    KL.shuttle(m, 0, 0, 3, 0.6, L=13, W=8, lights=L)
    m.anchor("pads", 0, 0)
    L.finish(m, beacon=False)
    return m


def build_dec_billboard():
    m = V.Model(26, 14, 20)
    L = KL.Lights()
    m.box(-12, -3, 0, 12, 6, 2, "gunmetal2")
    for x in (-8, 7):
        m.box(x, 1, 0, x + 2, 3, 9, "gunmetal")
    # tilted holo panel: rises toward +y so it shows to the camera and above
    X, Y = K.xy(m)
    for j in range(10):
        y = -4.5 + j
        z0 = 8 + int(j * 1.1)
        m.box(-12, y - 0.5, z0, 12, y + 0.5, z0 + 2, "gunmetal2")
    pane = K.rect_mask(m, -11, -4, 11, 4.5)
    rnd = np.random.RandomState(3)
    h = m.heights()
    for (i, j) in zip(*np.nonzero(pane)):
        z = h[i, j] - 1
        x = X[i, j]
        mat = "cyan" if (int(Y[i, j] + 5) % 3) else "cyan_dim"
        if abs(x + 4) < 3.5 and abs(Y[i, j]) < 2.5:
            mat = "lamp_amber" if rnd.rand() < 0.7 else "window"
        elif 2 < x < 10 and int(Y[i, j] + 5) % 3 == 1 and rnd.rand() < 0.75:
            mat = "white"
        m.g[i, j, z] = M[mat]
    m.paint_top(K.ring_of_rect(m, -12, -5, 12, 5), "orange")
    L.pts.append((-4.0, 0.0, int(h[K.idx(m, -4, 0)]) - 1))
    L.pts.append((5.0, 2.0, int(h[K.idx(m, 5, 2)]) - 1))
    L.add(m, -11.5, 5.5, 2, "lamp_amber")
    L.add(m, 11.5, -2.5, 2, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_dec_greenhouse():
    m = V.Model(26, 26, 14)
    L = KL.Lights()
    K2.prism(m, K2.ngon(0, 0, 12.5, 8), 0, 2, "gunmetal2")
    KL.glass_dome(m, 0, 0, 10.5, 2, 10, n_ribs=10, rings=3, seed=5, lights=L)
    m.box(9, -2, 0, 12.5, 2, 5, "white")
    m.paint_top(K.rect_mask(m, 9, -2, 12.5, 2), "orange")
    L.add(m, 12.0, -1.5, 5, "lamp_green")
    L.finish(m, beacon=False)
    return m


def build_dec_crates():
    m = V.Model(26, 20, 12)
    L = KL.Lights()
    m.box(-12, -9, 0, 12, 9, 1, "gunmetal2")
    K.hazard(m, K.ring_of_rect(m, -12, -9, 12, 9))
    cols = [("orange", "orange2"), ("blue", "blue2"), ("white", "white2"), ("teal", "teal2"),
            ("white", "white2"), ("orange", "orange2"), ("hazard", "hazard_k")]
    for (x0, y0, along, Ln, z, c) in ((-11, -8, "x", 9, 1, 0), (-11, -5, "x", 9, 1, 1), (-11, -5, "x", 9, 4, 3),
                                      (-11, -2, "x", 9, 1, 2), (0, 2, "y", 6, 1, 4), (3, 2, "y", 6, 1, 0),
                                      (0, 2, "y", 6, 4, 6)):
        B.container(m, x0, y0, along, Ln, 3, z, 3, cols[c])
    # small crate stack
    rnd = random.Random(2)
    for (x, y, n) in ((2, -8, 3), (5, -8, 2), (8, -8, 1), (2, -5, 2), (5, -5, 1), (-10, 3, 2), (-7, 4, 1)):
        for k in range(n):
            mat = rnd.choice(["brass", "orange", "white2", "teal", "steel"])
            m.box(x, y, 1 + k * 2, x + 3, y + 3, 3 + k * 2, mat)
            K.top_paint(m, x + 1.5, y + 1.5, "gunmetal2")
    # forklift
    m.box(8, 3, 1, 11, 7, 4, "hazard")
    m.paint_top(K.rect_mask(m, 8, 3, 11, 7), "hazard_k")
    m.box(7, 4, 1, 8, 6, 2, "steel")
    L.add(m, 10.5, 6.5, 4, "lamp_amber")
    L.add(m, -11.5, 8.5, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_dec_radiator():
    m = V.Model(28, 18, 14)
    L = KL.Lights()
    m.box(-13, -8, 0, 13, 8, 2, "gunmetal2")
    m.box(-13, -1.5, 0, 13, 1.5, 4, "pipe")
    m.box(-13, -0.5, 4, 13, 0.5, 4, "cyan_dim")
    for x in range(-12, 13, 3):
        m.box(x, -7, 2, x + 1, 7, 12, "radiator")
        m.box(x, -7, 11, x + 1, 7, 12, "steel")
        m.box(x, -7, 2, x + 1, -6, 12, "steel2")
        m.box(x, 6, 2, x + 1, 7, 12, "steel2")
        m.box(x, -1, 2, x + 1, 1, 5, "cyan_dim", only_solid=True)
    # top manifold: white frame beams across the fins, glowing coolant line
    for yb in (-6.5, 5.5):
        m.box(-13, yb, 12, 13, yb + 1, 13, "white")
    m.box(-13, -0.5, 12, 13, 0.5, 13, "cyan")
    for x in (-13, 12):
        m.box(x, -7, 2, x + 1, 7, 13, "orange")
    for (x, y) in ((-12.5, -7.5), (12.5, 7.5)):
        m.box(x - 0.5, y - 0.5, 0, x + 0.5, y + 0.5, 3, "orange")
    L.add(m, -12.5, -7.5, 3, "lamp_amber")
    L.add(m, 12.5, 7.5, 3, "cyan")
    L.finish(m, beacon=False)
    return m


def build_dec_pdturret_base():
    m = V.Model(22, 22, 10)
    L = KL.Lights()
    K2.prism(m, K2.ngon(0, 0, 10.5, 8), 0, 3, "gunmetal2")
    K2.prism(m, K2.ngon(0, 0, 9, 8), 0, 6, "white")
    pm = K2.poly_mask(m, K2.ngon(0, 0, 9, 8))
    KL.side_band(m, pm, 3, 4, "orange")
    m.paint_top(pm, "gunmetal")
    X, Y = K.xy(m)
    R = np.hypot(X, Y)
    A = np.arctan2(Y, X)
    rim = pm & (R > 7.0)
    s = np.floor((A + math.pi) / TAU * 24) % 2 == 0
    m.paint_top(rim & s, "hazard")
    m.paint_top(rim & ~s, "hazard_k")
    m.paint_top(pm & (R < 5.5), "deck")
    m.paint_top(pm & (np.abs(R - 4.6) < 0.5) & (np.floor((A + math.pi) / TAU * 12) % 2 == 0), "steel")
    m.paint_top(pm & (R < 1.5), "orange")
    for k in range(4):
        a = k * TAU / 4 + TAU / 8
        L.top(m, *polar(8.3, a), "lamp_red" if k % 2 else "lamp_amber")
    for (x, y) in ((-9, -2), (-9, 1)):
        m.box(x - 1, y, 0, x + 1, y + 2.5, 4, "olive")
        m.paint_top(K.rect_mask(m, x - 1, y, x + 1, y + 2.5), "hazard")
    m.anchor("mount", 0, 0)
    m.extra["mount_z"] = 6
    L.finish(m, beacon=False)
    return m


# ================================================================ main

# ================================================================ rockhold
# Mining colony dug into a large asteroid: terraced cuts, lit window bands in
# the rock faces, a hangar mouth on the camera side, a habitat dome and drill
# rigs on top, an ore conveyor down to a loading pad.


def build_rockhold():
    m = V.Model(104, 90, 40)
    L = KL.Lights()
    x, y, z = m._grid()
    rnd = np.random.default_rng(11)
    # lumpy body: ellipsoid plus a few blobs, warped by low-frequency noise
    warp = (np.sin(x * 0.21 + 1.3) * np.cos(y * 0.17) + np.sin(y * 0.33 + z * 0.2)) * 0.09
    d = ((x + 6) / 40.0) ** 2 + ((y - 2) / 34.0) ** 2 + ((z + 4) / 34.0) ** 2 + warp
    body = d <= 1.0
    for (cx, cy, cz, r) in ((22, 14, 6, 18), (-30, -12, 2, 16), (8, -20, 0, 17)):
        body |= ((x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2) <= r * r
    body &= z <= 33
    # terraces: flat dug shelves at three heights
    X, Y = m.xy()
    R = np.hypot(X + 6, Y - 2)
    body &= ~((z > 26) & (R[:, :, None] > 14))
    body &= ~((z > 18) & (R[:, :, None] > 26) & (Y[:, :, None] < 10))
    rock = np.array([M["rock1"], M["rock2"], M["rock3"], M["rock4"]])
    m.g[body] = rock[rnd.integers(0, 4, size=body.shape)][body]
    h = m.heights()
    # terrace floors paved
    m.paint_top((h == 27) | (h == 19), "deck")
    m.paint_top(((h == 27) | (h == 19)) & ((np.floor(X) + np.floor(Y)) % 6 == 0), "deck2")
    # window bands cut into the south-facing rock
    for zz in (8, 12, 16, 22, 30):
        for i in range(m.sx):
            for j in range(m.sy):
                k = zz
                if k >= m.sz or not m.g[i, j, k]:
                    continue
                if j > 0 and m.g[i, j - 1, k] == 0 and (i + zz) % 4 != 0:
                    m.g[i, j, k] = M["window"] if (i // 3 + zz) % 3 else M["window_dim"]
    # hangar mouth on the south face, framed with hazard and lamps
    hx0, hx1 = -20, -2
    for (i, j) in zip(*np.nonzero((X >= hx0) & (X <= hx1))):
        col = m.g[i, :, 4:13]
        occ = np.nonzero(col.any(axis=1))[0]
        if occ.size:
            j0 = occ[0]
            m.g[i, j0:j0 + 10, 4:13] = 0
            m.g[i, j0 + 10, 4:13] = M["dark"]
            m.g[i, j0:j0 + 10, 3] = M["deck2"]
            m.g[i, j0, 13] = M["hazard" if (i // 2) % 2 else "hazard_k"]
            if (i % 6) == 0:
                L.add(m, X[i, 0], j0 - m.sy / 2 + 0.5, 13, "lamp_amber")
    # habitat dome on the top terrace
    m.ellipsoid((-6, 2, 27), (9, 9, 7), "glass", only_empty=True)
    m.cylinder((-6, 2, 27), 9.5, 1, "z", "white2")
    for q in range(8):
        a = q * TAU / 8
        L.add(m, -6 + 9.5 * math.cos(a), 2 + 9.5 * math.sin(a), 28, "cyan")
    # drill rigs on the shelves: lattice tower with a lit drill head
    for (rx, ry) in ((26, 10), (-34, -8), (14, -18)):
        i, j = K.idx(m, rx, ry)
        base = int(m.heights()[i, j]) if K.inside(m, i, j) else 0
        m.box(rx - 3, ry - 3, base, rx + 3, ry + 3, base + 1, "gunmetal")
        for (dx, dy) in ((-2, -2), (2, -2), (-2, 2), (2, 2)):
            K.column(m, rx + dx, ry + dy, base + 1, min(base + 11, m.sz - 3), "steel2")
        m.box(rx - 2, ry - 2, base + 4, rx + 2, ry + 2, base + 4, "orange")
        m.box(rx - 2, ry - 2, min(base + 11, m.sz - 3), rx + 2, ry + 2, min(base + 12, m.sz - 2), "orange2")
        K.column(m, rx, ry, base - 2, base + 1, "laser")
        L.add(m, rx, ry, min(base + 13, m.sz - 1), "lamp_red")
    # ore conveyor from the hangar down to a loading pad on the south-east
    for t in range(40):
        f = t / 39.0
        cx, cy = -10 + f * 40, -30 - f * 6
        K.vox(m, cx, cy, 4, "gunmetal")
        K.vox(m, cx, cy - 1, 4, "gunmetal")
        K.vox(m, cx, cy, 5, "ore_grey" if t % 3 else "copper")
    lamps = K2.round_pad(m, 36, -30, 9.0, 3, accent="orange", n_lamps=6)
    for (lx, ly) in lamps:
        L.pts.append((lx, ly, 3))
    KL.shuttle(m, 36, -30, 3, 0.6, L=12, W=7, lights=L, stripe="orange")
    L.finish(m)
    return m


# ================================================================ logistics hub


def build_logihub():
    """Cargo port: a deck of container stacks in livery and freight colours,
    two gantry cranes over the yard, a control tower and two docking arms with
    a freighter tied up."""
    m = V.Model(110, 86, 34)
    L = KL.Lights()
    X, Y = m.xy()
    D = 3
    deck, edge = K2.skirt_deck(m, B.chamfer(-54, -41, 54, 41, 8), B.chamfer(-52, -39, 52, 39, 7), D, seed=4)
    # yard markings
    m.paint_top(deck & (np.abs(Y + 2) < 0.6), "hazard")
    m.paint_top(deck & (np.abs(X - 10) < 0.6) & (Y > -30), "white2")
    # container stacks: 3 x 6 bays of 8x4 containers, 1-3 high
    rnd = random.Random(5)
    cols = ["orange", "blue", "teal", "rust", "white2", "olive", "red", "orange"]
    for bx in range(7):
        for by in range(4):
            cx = -46 + bx * 10
            cy = -28 + by * 7
            if by == 2:
                continue
            n = rnd.choice([1, 2, 2, 3])
            for k in range(n):
                mat = rnd.choice(cols)
                z0 = D + k * 4
                m.box(cx, cy, z0, cx + 8, cy + 4, z0 + 3, mat)
                # ribs + doors on the south face
                for q in range(0, 9, 2):
                    K.column(m, cx + q, cy, z0, z0 + 3, mat + "2" if mat + "2" in M else "gunmetal")
                m.box(cx, cy, z0 + 3, cx + 8, cy + 4, z0 + 3, mat)
    # gantry cranes spanning the yard
    for gx in (-38, -10):
        for gy in (-32, 4):
            m.box(gx - 1, gy - 1, D, gx + 1, gy + 1, 20, "orange")
            m.box(gx + 18 - 1, gy - 1, D, gx + 18 + 1, gy + 1, 20, "orange")
        m.box(gx - 1, -32, 20, gx + 19, -31, 22, "orange2")
        m.box(gx - 1, 3, 20, gx + 19, 4, 22, "orange2")
        m.box(gx - 1, -32, 21, gx + 1, 4, 22, "orange")
        m.box(gx + 17, -32, 21, gx + 19, 4, 22, "orange")
        # trolley with a hanging spreader and a container
        tx = gx + 6 + rnd.randint(0, 6)
        m.box(tx - 2, -14, 22, tx + 2, -10, 24, "gunmetal")
        for zz in range(14, 22):
            K.vox(m, tx, -12, zz, "steel")
        m.box(tx - 4, -14, 13, tx + 4, -10, 13, "hazard")
        m.box(tx - 4, -14, 10, tx + 4, -10, 12, "blue")
        L.add(m, gx, -32, 23, "lamp_amber")
        L.add(m, gx + 18, 4, 23, "lamp_amber")
    # control tower on the east end
    K2.prism(m, K2.ngon(28, 22, 6, 8), D, 22, "white")
    tm = K2.poly_mask(m, K2.ngon(28, 22, 6, 8))
    KL.drum_windows(m, 28, 22, 6.2, 6, 18, n=20, every=3, lit_every=2, row_every=4)
    m.cylinder((28, 22, 22), 8.0, 4, "z", "glass")
    m.cylinder((28, 22, 26), 8.4, 1, "z", "white2")
    for q in range(10):
        a = q * TAU / 10
        L.add(m, 28 + 8.4 * math.cos(a), 22 + 8.4 * math.sin(a), 26, "cyan")
    K.column(m, 28, 22, 27, 32, "steel")
    L.add(m, 28, 22, 33, "lamp_red")
    # docking arms reaching east with a freighter tied up
    for ay in (-26, -6):
        m.box(40, ay - 2, D + 4, 54, ay + 2, D + 6, "gunmetal")
        m.box(40, ay - 2, D + 7, 54, ay + 2, D + 7, "orange")
        L.add(m, 54, ay, D + 8, "lamp_green")
    m.box(30, -36, D, 52, 4, D, "gunmetal2")
    # freighter hull (long box with a cockpit)
    m.box(32, -22, D + 1, 52, -10, D + 7, "white")
    m.box(32, -22, D + 8, 52, -10, D + 8, "white2")
    for q in range(4):
        m.box(34 + q * 4, -20, D + 9, 36 + q * 4, -12, D + 11, cols[q])
    m.box(30, -19, D + 2, 32, -13, D + 6, "glass")
    for zz in (D + 3, D + 5):
        L.add(m, 52.5, -16, zz, "engine")
    # deck lamps
    for q in range(10):
        L.top(m, -50 + q * 11, -38, "lamp_amber")
    K2.finish_edge(m, edge, D, seed=8, n=10, free=deck & (X < 30))
    L.finish(m)
    return m


MODELS = {
    "vx_lm_elevator": build_elevator,
    "vx_lm_statue": build_statue,
    "vx_lm_greenhouse": build_greenhouse,
    "vx_lm_solarfarm": build_solarfarm,
    "vx_lm_megadish": build_megadish,
    "vx_lm_habring": build_habring,
    "vx_lm_icetower": build_icetower,
    "vx_lm_forge": build_forge,
    "vx_lm_bazaar": build_bazaar,
    "vx_lm_bastion": build_bastion,
    "vx_lm_rockhold": build_rockhold,
    "vx_lm_logihub": build_logihub,
    "vx_dec_hab": build_dec_hab,
    "vx_dec_antenna": build_dec_antenna,
    "vx_dec_tanks": build_dec_tanks,
    "vx_dec_pad": build_dec_pad,
    "vx_dec_billboard": build_dec_billboard,
    "vx_dec_greenhouse": build_dec_greenhouse,
    "vx_dec_crates": build_dec_crates,
    "vx_dec_radiator": build_dec_radiator,
    "vx_dec_pdturret_base": build_dec_pdturret_base,
}


def resolve(a):
    if a in MODELS:
        return a
    for p in ("vx_lm_", "vx_dec_", "vx_"):
        if p + a in MODELS:
            return p + a
    sys.exit("unknown model %s (choose from %s)" % (a, ", ".join(MODELS)))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [resolve(a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"],
              {k: len(v) for k, v in man["anchors"].items()})


if __name__ == "__main__":
    main()
