"""Interstellar Contractor: the SIGHTS beside the tube of the medium stations,
in half-size blocks (stations/tube_sights.gd lays them out), a few pieces each
station has and no other: Highbank's strongrooms, Aurora's falls of light,
Glacier's ice works, the Cut at Ember, the clans' smelter, burning field and
hull printers, the Vharr's resin, glass and scanning horns, the
independents' shaft, Fold, lanes, tolls and held cargo.

    python3 art/voxel/pipeline/station_sights.py [names...] [--look sheet.png]

World voxels as in deck_marks.py (16 to a floor tile, x = east, +y = NORTH,
z = up; the camera sees top and SOUTH faces), palette rows under 192 only.

| Model | What |
|---|---|
| vx_ss_vault | a strongroom's marble front, its round door ajar |
| vx_ss_bullion, _v2 | bars on a pallet, gold and copper |
| vx_ss_coffer | a bank's locked trolley |
| vx_ss_fallarch | the arch a curtain of light hangs from |
| vx_ss_fall_0.._3 | a strip of the curtain as it falls, four steps |
| vx_ss_fallpool | the long basin under it |
| vx_ss_icesaw | the frame of the wire saw |
| vx_ss_icewire | and what goes up and down in it |
| vx_ss_iceraw, vx_ss_iceblock, _v2 | ice as it comes in, and cut |
| vx_ss_seam, _v2, _v3 | a face of the mine, its seam aglow: 64 long, stand them side by side |
| vx_ss_rock, _v2, _v3 | its floor, a tile |
| vx_ss_orepile, _v2 | broken rock with ore in it |
| vx_ss_topiary, _v2 | clipped trees in stone pots, for the rich streets |
| vx_ss_books | a bookseller's tables |
| vx_ss_hottub | a round tub, steaming, for Glacier's |
| vx_ss_digger, vx_ss_diggerwheel | the wheel digger and its wheel, which looks down +x |
| vx_ss_furnace, vx_ss_ladle, vx_ss_ingots | Anvil's smelter: a blast furnace (vx_ss_runner its channel), what carries the iron off, what it is poured into |
| vx_ss_boiler | a boiler over its two fires |
| vx_ss_slag_0.._15, vx_ss_slag_c_0.._15 | ground that burns underneath, and where it has gone out: a tile each of a patch 4 by 4 (x first, then north) |
| vx_ss_vent, _v2, _v3 | a chimney of the burning field, a lower one, a hull's ribs in it |
| vx_ss_printer, vx_ss_printhead | Foundry's gantry that lays a hull down in layers, and its head |
| vx_ss_hearth, vx_ss_frame, _v2 | for the clans' streets: a fire to sit round, hull ribs on trestles |
| vx_ss_resin, vx_ss_resinbrick | Keth's sacs of resin, and what it is pressed into |
| vx_ss_glass, _v2, _v3 | Silith's glass as it grows, tall to small |
| vx_ss_scanner | the horns at Vharr Gate, an eye between them |
| vx_ss_shaftring, vx_ss_headgear, vx_ss_cage | Haven's shaft, the winding frame over it and what rides up and down |
| vx_ss_fold_0, _1, vx_ss_foldstone, _v2 | what the Order at Eidolon keeps, and its stones |
| vx_ss_lanegate, vx_ss_lanestrip, _v2 | Crossroads' lit lanes, amber and blue |
| vx_ss_tollbooth, vx_ss_tollbar_0, _1 | Narrows: the booth, and its bar down and up |
| vx_ss_heldcargo, _v2 | containers under the customs' seal |
| vx_ss_playframe, vx_ss_bundles, _v2 | for the independents' streets: swings and a slide, travellers' luggage |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
import voxlib as V  # noqa: E402
from deck_marks import cyl_x, cyl_y, drum, hazard, ladder, model, rail, wear  # noqa: E402

M = finer.M
TAU = math.tau


# ============================================================ Highbank


def vault():
    """Marble over steel, two pilasters, a door a man couldn't shift."""
    m = model(118, 46, 72)
    m.block(-56, -8, 0, 56, 20, 58, "atlas_cream", r=2)
    m.block(-58, -10, 0, 58, 21, 5, "corv_navy", r=2)
    m.block(-58, -10, 56, 58, 21, 62, "atlas_cream2", r=2)
    m.box(-58, -10.5, 58, 58, -9.5, 59.5, "corv_gold")
    m.block(-50, -4, 62, 50, 18, 66, "corv_navy2", r=2)
    for x in (-52, -39, 39, 52):                              # fluted pilasters
        m.block(x - 4, -12, 5, x + 4, -7, 54, "ivory", r=1)
        for d in (-2, 0, 2):
            m.box(x + d - 0.25, -12.1, 8, x + d + 0.25, -11.5, 50, "ivory2")
        m.block(x - 5, -13, 50, x + 5, -7, 56, "corv_gold", r=1)
        m.block(x - 5, -13, 5, x + 5, -7, 8, "corv_gold2", r=1)
    cyl_y(m, 0, -11, -6, 29, 27, "corv_navy", 0)               # the ring the door shuts in
    cyl_y(m, 0, -12, -10, 29, 27, "corv_gold", 24.5)
    cyl_y(m, 0, -12, 6, 29, 21, 0)
    cyl_y(m, 0, 5, 7, 29, 21, "umbra_black")
    for i in range(16):
        a = i * TAU / 16
        m.dot(25.8 * math.cos(a), -12, 29 + 25.8 * math.sin(a), "brass", 0.8)
    for x, z, w in ((-12, 10, 9), (2, 10, 12), (-7, 15, 8), (4, 15, 7)):      # what it keeps
        for k in range(int(w / 3)):
            m.box(x + k * 3, 0, z, x + k * 3 + 2.4, 4, z + 4, "gold" if k % 2 else "corv_gold")
    m.box(-15, -2, 8, 17, 5, 10, "opt_iron")
    m.box(-9, 4, 38, 9, 5.5, 40, "lamp_amber")
    # the door itself, swung out to the east
    X, Y, Z = m._grid()
    u = (X - 20) * 0.62 - (Y + 12) * 0.78
    n = (X - 20) * 0.78 + (Y + 12) * 0.62
    d = np.hypot(u - 14, Z - 29)
    m.fill((np.abs(n) < 2.6) & (d < 20) & (Y < -9), "steel2")
    m.fill((np.abs(n) < 3.2) & (d < 20) & (d > 17.5) & (Y < -9), "corv_gold")
    m.fill((n < -2.4) & (n > -3.6) & (d < 9) & (d > 7.4) & (Y < -9), "brass")
    m.fill((n < -2.4) & (n > -3.4) & ((np.abs(u - 14) < 0.7) | (np.abs(Z - 29) < 0.7)) & (d < 9) & (Y < -9), "brass")
    for x in (-46, 46):                                        # lamps, and the bank's mark
        m.box(x - 1.5, -13, 30, x + 1.5, -8, 38, "corv_gold2")
        m.box(x - 1, -13.5, 31, x + 1, -12.5, 37, "lamp_amber")
    m.block(-14, -11, 57, 14, -9, 66, "corv_navy", r=1)
    for k in (-8, 0, 8):
        m.block(k - 2, -11.6, 59, k + 2, -10.5, 64, "gold", r=1)
    wear(m, "atlas_cream", "atlas_cream2", 0.3, 11, 3)
    return m


def bullion(c="gold", c2="gold2", seed=1):
    m = model(38, 28, 20)
    for y in (-10, 0, 10):
        m.box(-17, y - 1.5, 0, 17, y + 1.5, 2, "wood_warm2")
    m.box(-18, -12, 2, 18, 12, 3.5, "wood_warm")
    rng = np.random.default_rng(seed)
    for lay in range(4):
        for i in range(6 - lay):
            for j in range(3 if lay < 3 else 2):
                x, y, z = (i - (5 - lay) / 2) * 5.5, (j - 1) * 7.4, 3.5 + lay * 3
                if lay == 3 and rng.random() < 0.4:
                    continue
                m.block(x - 2.4, y - 3.4, z, x + 2.4, y + 3.4, z + 2.7, c if (i + j + lay) % 3 else c2, r=0.6)
                m.box(x - 1, y - 1.6, z + 2.4, x + 1, y + 1.6, z + 2.8, c2 if (i + j + lay) % 3 else c)
    return m


def coffer():
    m = model(40, 26, 30)
    for x in (-12, 12):
        for y in (-9, 9):
            cyl_y(m, x, y - 1.5, y + 1.5, 3, 3, "opt_iron")
    m.block(-17, -10, 4, 17, 10, 7, "gunmetal", r=2)
    m.block(-16, -9, 7, 16, 9, 21, "corv_navy", r=2, top="corv_navy2")
    for x in (-11, 11):
        m.box(x - 1.5, -9.6, 7, x + 1.5, 9.6, 21.6, "corv_gold")
    m.block(-4, -10.5, 11, 4, -8, 18, "brass", r=1)
    m.box(-1, -11, 13, 1, -10, 16, "umbra_black")
    m.box(-14, -9.8, 9, -13, -8.8, 11, "lamp_green")
    m.bar((17, -7, 7), (19, -7, 24), 0.7, "steel")
    m.bar((17, 7, 7), (19, 7, 24), 0.7, "steel")
    m.bar((19, -7, 24), (19, 7, 24), 0.8, "steel2")
    return m


# ============================================================ Aurora


def fallarch():
    """A long bow of dark wood and brass that a curtain of light hangs from."""
    m = model(152, 20, 104)
    m.soft = False
    for s in (-1, 1):
        m.block(s * 66 - 8, -7, 0, s * 66 + 8, 7, 5, "oru_stone", r=3)
        m.block(s * 66 - 6, -5, 5, s * 66 + 6, 5, 8, "brass", r=2)
        pts = [(s * 66, 8), (s * 69, 40), (s * 66, 66), (s * 54, 84), (s * 34, 94), (0, 98)]
        for a, b in zip(pts, pts[1:]):
            m.bar((a[0], 0, a[1]), (b[0], 0, b[1]), 3.2, "wood_warm2")
            m.bar((a[0], -3, a[1]), (b[0], -3, b[1]), 0.8, "corv_gold")
        for z in (22, 54):
            m.block(s * 68 - 5, -5, z, s * 68 + 5, 5, z + 3, "brass", r=2)
        m.bar((s * 60, -1, 60), (s * 60, -1, 50), 0.4, "opt_iron")
        m.ellipsoid((s * 60, -1, 47), (3, 3, 4), "lamp_amber")
    m.bar((-58, 0, 76), (58, 0, 76), 1.6, "brass")
    for x in range(-54, 55, 6):
        top = 97 - (x / 11.5) ** 2 * 0.62
        m.bar((x, 0, 76), (x, 0, max(77, top)), 0.45, "opt_iron")
        m.dot(x, -1.6, 76, "helix_glow", 0.9)
    return m


def fall(step):
    """Threads of light, thick and thin, brighter where they fall fastest."""
    m = model(30, 6, 76)
    m.soft = False
    cols = ["neon_violet", "neon_cyan", "teal_glow", "neon_pink", "oru_glow", "neon_violet", "cyan_dim"]
    for i, x in enumerate(np.arange(-13.5, 14, 1.5)):
        c = cols[(i * 5 + i // 3) % 7]
        y = -1.5 if i % 3 == 0 else (0.5 if i % 3 == 1 else 1.5)
        long, gap = 8 + (i * 7) % 13, 7 + (i * 5) % 11
        z = 75.0 - ((step / 4.0 + (i * 0.37) % 1.0) % 1.0) * (long + gap) + long + gap
        while z > 0:
            lo, hi = max(0, z - long), min(75, z)
            if hi > lo:
                m.box(x - 0.5, y - 0.25, lo, x + 0.25 + 0.25 * (i % 2), y + 0.25, hi, c)
            z -= long + gap
    return m


def fallpool():
    m = model(164, 52, 14)
    X, Y, Z = m._grid()
    r = ((np.abs(X) / 80) ** 4 + (np.abs(Y) / 24) ** 4)
    m.fill((r < 1) & (Z < 8), "oru_stone2")
    m.fill((r < 1) & (Z > 7) & (Z < 8), "ivory")
    inner = ((np.abs(X) / 74) ** 4 + (np.abs(Y) / 19) ** 4) < 1
    m.fill(inner & (Z > 4), 0)
    swirl = np.sin(X * 0.16 + np.sin(Y * 0.3) * 2.2) + np.sin(Y * 0.5 - X * 0.05)
    for lo, c in ((-9, "teal2"), (-0.3, "heat_blue"), (0.7, "cyan_dim"), (1.45, "helix_glow")):
        m.fill(inner & (Z > 3) & (Z < 4) & (swirl > lo), c)
    m.fill((r < 1.0) & (r > 0.93) & (Z > 1) & (Z < 2.5), "corv_gold")
    for k in range(18):
        a = k * TAU / 18 + 0.2
        x, y = 66 * math.cos(a), 15 * math.sin(a)
        if abs(y) > 5:
            m.ellipsoid((x, y, 4.2), (3.2, 2.6, 0.8), "leaf2" if k % 2 else "leaf3")
            if k % 3 == 0:
                m.ellipsoid((x, y, 5.6), (1.2, 1.2, 1.2), "oru_pale")
    return m


# ============================================================ Glacier


def _frost(m, seed=1, blue=0.6):
    """Clear blue ice: deep inside it goes blue, a grain at a time, with a few cracks."""
    n = finer.noise3(m.g.shape, 30, seed)
    grain = np.random.default_rng(seed).random(m.g.shape)
    ice = m.g == M["rock_ice"]
    depth = np.clip((0.62 - n) * 2.6, 0, 1)
    m.g[ice & (grain < 0.75 + depth)] = M["solar_line"]
    m.g[ice & (grain < blue + depth * 0.45)] = M["blue"]
    m.g[ice & (grain < blue * 0.3 + depth * 0.12)] = M["blue2"]
    f = finer.noise3(m.g.shape, 18, seed + 1)
    m.g[ice & (np.abs(f - 0.5) < 0.006)] = M["helix_white"]


def _slab(m, x0, y0, z0, x1, y1, z1):
    m.block(x0, y0, z0, x1, y1, z1, "rock_ice", r=0.6)
    for a, b in (((x0, y0), (x1, y0)), ((x0, y1), (x1, y1)), ((x0, y0), (x0, y1)), ((x1, y0), (x1, y1))):
        m.bar((a[0], a[1], z1 - 0.3), (b[0], b[1], z1 - 0.3), 0.6, "helix_white")
    for x in (x0, x1):
        m.bar((x, y0, z0), (x, y0, z1), 0.6, "helix_white")


def iceblock(v=0):
    m = model(60, 40, 36)
    m.soft = False
    m.box(-27, -14, 0, 27, -11, 2, "wood_warm2")
    m.box(-27, 9, 0, 27, 12, 2, "wood_warm2")
    lots = [((-27, -16, 2, -2, 14, 15), (0, -16, 2, 26, 14, 15), (-18, -13, 15, 9, 13, 28)),
            ((-27, -16, 2, -9, 0, 14), (-27, 2, 2, -9, 15, 14), (-7, -16, 2, 11, 15, 14), (13, -14, 2, 27, 12, 14), (-22, -12, 14, 4, 10, 25))][v]
    for q in lots:
        _slab(m, *q)
    _frost(m, 4 + v)
    if v:
        m.bar((8, -9, 14), (22, -9, 15), 0.5, "steel")
        m.bar((8, -9, 14), (8, -5, 14), 0.7, "opt_iron")
    return m


def iceraw():
    """A lump of the ring as it was towed in, lashed on its cradle."""
    m = model(92, 66, 58)
    X, Y, Z = m._grid()
    n = finer.noise3(m.g.shape, 16, 9) - 0.5
    d = (np.abs(X) / 42) ** 2.6 + (np.abs(Y) / 28) ** 2.6 + (np.abs(Z - 26) / 26) ** 2.6
    on = d + n * 0.55 < 0.86
    for k, a in enumerate((0.4, 1.7, 2.9, 4.4, 5.5)):                         # broken flat here and there
        on &= X * math.cos(a) + Y * 1.4 * math.sin(a) + (Z - 24) * (0.35 if k % 2 else 0.7) < 34 - k
    m.fill(on & (Z > 5), "rock_ice")
    top = on & ~np.roll(on, -2, 2)
    _frost(m, 8, 0.12)
    m.g[top & (n > 0.16)] = M["helix_white"]
    for x in (-24, 0, 24):
        m.block(x - 3, -27, 0, x + 3, 27, 6, "wood_warm2", r=1)
        m.box(x - 3.5, -28, 2, x + 3.5, -26, 7, "opt_iron")
    solid = m.g > 0
    for x in (-13, 14):                                                       # the lashings
        band = (np.abs(X - x) < 0.8) & (Z > 5)
        rim = band & solid & ~(np.roll(solid, 1, 1) & np.roll(solid, -1, 1) & np.roll(solid, -1, 2))
        m.g[rim] = M["red"]
    return m


def icesaw():
    """Two posts and a beam; the wire runs up and down between them."""
    m = model(96, 34, 82)
    m.soft = False
    for s in (-1, 1):
        x = s * 40
        m.block(x - 7, -14, 0, x + 7, 14, 4, "gunmetal", r=2)
        hazard(m, x - 7, -14.5, 0, x + 7, -13.4, 4)
        for y in (-6, 6):
            m.box(x - 2.5, y - 2, 4, x + 2.5, y + 2, 70, "opt_yellow")
            m.box(x - 0.8, y - 2.4, 6, x + 0.8, y + 2.4, 70, "opt_iron")
        for z in range(10, 66, 12):
            m.bar((x, -6, z), (x, 6, z + 10), 0.6, "steel")
        wear(m, "opt_yellow", "opt_yellow2", 0.35, 8, 6 + s)
    m.block(-46, -8, 68, 46, 8, 76, "opt_yellow", r=1, top="opt_yellow2")
    for x in range(-36, 37, 12):
        m.box(x - 3.5, -8.4, 70, x + 3.5, -7.6, 74, "opt_iron")
    m.block(-12, -7, 76, 12, 7, 81, "gunmetal", r=2)
    m.box(-8, -7.5, 77, 8, -6.8, 80, "radiator")
    for x in (-30, 30):
        m.box(x - 5, -4, 65.5, x + 5, 4, 68, "opt_iron")
        m.box(x - 4, -3, 65, x + 4, 3, 65.6, "lamp_amber")
    ladder(m, 46, -5, 4, 70, "steel")
    m.dot(-44, 0, 77, "lamp_red", 1.4)
    m.dot(44, 0, 77, "lamp_red", 1.4)
    return m


def icewire():
    m = model(92, 20, 12)
    m.soft = False
    for s in (-1, 1):
        m.block(s * 40 - 5, -9, 0, s * 40 + 5, 9, 10, "gunmetal2", r=1)
        cyl_y(m, s * 36, -3, 3, 5, 4.5, "steel2")
        cyl_y(m, s * 36, -3.4, 3.4, 5, 1.6, "brass")
        m.box(s * 40 - 2, -9.5, 6, s * 40 + 2, -8.8, 8, "lamp_green")
    m.bar((-36, 0, 1), (36, 0, 1), 0.7, "jet_white")
    m.bar((-36, 0, 9.5), (36, 0, 9.5), 0.5, "steel")
    return m


# ============================================================ Ember


def seam(v=0):
    """A bench of the mine: dark rock cut in steps, the seam showing through."""
    m = model(66, 26, 50)
    m.soft = False
    X, Y, Z = m._grid()
    n = finer.noise3(m.g.shape, 14, 21 + v) - 0.5
    f = finer.noise3(m.g.shape, 5, 31 + v) - 0.5
    face = np.where(Z < 17, -9, np.where(Z < 33, -3, 4)) + n * 5 + f * 2.5
    on = (Y > face) & (np.abs(X) < 32.5) & (Z < 46 + n * 5)
    m.fill(on, "rock2")
    m.g[on & (n + f * 0.6 > 0.12)] = M["rock3"]
    m.g[on & (n + f * 0.6 < -0.16)] = M["rock1"]
    bed = np.sin(Z * 0.9 + X * 0.04 + n * 4)
    m.g[on & (bed > 0.93)] = M["rusty"]
    # the seam: a band that wanders, hot at its heart
    mid = [22, 12, 30][v] + X * [0.12, 0.22, -0.16][v] + np.sin(X * 0.13 + v) * 3 + n * 9
    d = np.abs(Z - mid) + f * 3
    m.g[on & (d < 5.2)] = M["rust"]
    m.g[on & (d < 3.4)] = M["orange2"]
    m.g[on & (d < 2.2)] = M["fire_orange"]
    m.g[on & (d < 1.1)] = M["fire_yellow"]
    for z in (17, 33):                                        # what lies on each step
        for k in range(7):
            x = -30 + (k * 17 + z * 3 + v * 5) % 60
            m.ellipsoid((x, (-6 if z < 20 else 0) + k % 3, z + 0.6), (2.2, 1.8, 1.6), "rock4" if k % 3 else "rusty")
    if v == 1:
        for x in (-20, 20):
            m.box(x - 1.5, -12, 0, x + 1.5, -9, 20, "wood_warm")
        m.box(-23, -12.5, 18, 23, -8.5, 21, "wood_warm")
        m.box(-18, -11, 0, 18, 4, 18, 0)
        m.box(-18, 3, 0, 18, 5, 18, "umbra_black")
        m.box(-3, -12, 15, 3, -10, 18, "lamp_amber")
    return m


def digger():
    """Tracks, a cab, a long boom and the belt that takes it all away."""
    m = model(150, 46, 66)
    m.soft = False
    for y in (-15, 15):
        m.block(-42, y - 6, 0, 10, y + 6, 12, "opt_iron2", r=4)
        for x in range(-40, 10, 4):
            m.box(x, y - 6.4, 0, x + 1.6, y + 6.4, 12.4, "gunmetal2", only_solid=True)
        for x in (-34, -22, -10, 2):
            cyl_y(m, x, y - 6.8, y + 6.8, 6, 3.6, "steel")
    m.block(-40, -13, 12, 8, 13, 17, "gunmetal", r=2)
    drum(m, -14, 0, 17, 21, 12, "opt_iron")
    m.block(-44, -13, 21, 4, 13, 38, "opt_yellow", r=2, top="opt_yellow2")
    m.block(-44, -13.4, 21, 4, 13.4, 24, "gunmetal", r=2)
    for x in range(-40, -20, 4):
        m.box(x, -13.6, 27, x + 2, -12.8, 35, "radiator")
    m.block(-14, -14, 38, 4, 2, 54, "opt_yellow", r=2, top="opt_iron")             # the cab
    m.box(-12, -14.5, 42, 2, -13.4, 50, "window")
    m.box(3.4, -12, 42, 4.5, 0, 50, "window")
    m.bar((-34, 6, 38), (-34, 6, 58), 1.8, "gunmetal")
    m.bar((-34, 6, 58), (-30, 6, 61), 1.8, "soot")
    # boom, its lattice and stays
    a, b = np.array((2.0, 0, 30.0)), np.array((58.0, 0, 26.0))
    for y in (-5, 5):
        for dz in (0, 9):
            m.bar(a + (0, y, dz), b + (0, y, dz * 0.6), 1.0, "opt_yellow")
        for k in range(8):
            p, q = a + (b - a) * k / 8, a + (b - a) * (k + 1) / 8
            m.bar(p + (0, y, 0), q + (0, y, 8 - k * 0.45), 0.6, "opt_yellow2")
    m.box(2, -3, 30, 58, 3, 31.5, "soot")
    m.bar((-22, 0, 38), (-16, 0, 64), 1.4, "gunmetal")
    m.bar((-16, 0, 64), (52, 0, 33), 0.5, "steel")
    m.bar((-16, 0, 64), (-44, 0, 40), 0.5, "steel")
    m.block(52, -7, 20, 62, -4.5, 32, "gunmetal", r=2)
    m.block(52, 4.5, 20, 62, 7, 32, "gunmetal", r=2)
    # the belt behind
    m.bar((-40, 0, 30), (-70, 0, 44), 2.0, "opt_yellow2")
    m.box(-72, -4, 42, -40, 4, 44, "soot")
    m.block(-52, -11, 24, -44, 11, 36, "gunmetal2", r=2)
    for p in ((4, -13, 40), (4, 12, 36), (56, -8, 33)):
        m.dot(*p, "lamp_white", 1.6)
    m.dot(-16, 0, 65, "lamp_red", 1.4)
    hazard(m, -45, -14.5, 21, -36, -12.5, 24)
    wear(m, "opt_yellow", "opt_yellow2", 0.3, 9, 3)
    wear(m, "gunmetal", "rusty", 0.16, 7, 8)
    return m


def diggerwheel(step):
    m = model(48, 14, 48)
    m.soft = False
    X, Y, Z = m._grid()
    r, a = np.hypot(X, Z - 23), np.arctan2(Z - 23, X) + step * TAU / 40
    m.fill((np.abs(Y) < 2.5) & (r < 17) & (r > 13.5), "opt_yellow")
    m.fill((np.abs(Y) < 1.5) & (r < 14) & (np.abs(np.sin(a * 4)) < 0.24), "opt_yellow2")
    m.fill((np.abs(Y) < 4) & (r < 4.5), "steel2")
    tooth = np.abs(((a / TAU * 10) % 1) - 0.5) < 0.27
    m.fill((np.abs(Y) < 5) & (r > 15.5) & (r < 21) & tooth, "gunmetal")
    m.fill((np.abs(Y) < 5) & (r > 20.5) & (r < 23) & tooth & (np.abs(((Y + 5) / 3.3) % 1 - 0.5) < 0.34), "steel")
    m.fill((np.abs(Y) < 3.6) & (r > 17) & (r < 20.6) & tooth, "fire_orange")
    return m


def rock(v=0):
    m = model(16, 16, 4)
    m.soft = False
    m.box(-8, -8, 0, 8, 8, 2, "rock2")
    n = finer.noise3((32, 32, 8), 9, 50 + v)[:, :, 2]
    f = finer.noise3((32, 32, 8), 4, 60 + v)[:, :, 2]
    top = m.g[:, :, 3]
    top[n > 0.6] = M["rock1"]
    top[n < 0.36] = M["rock3"]
    if v:
        top[(n < 0.5) & (f > 0.72)] = M["rusty"]
        for k in range(2 + v):
            m.ellipsoid(((k * 7 + v * 3) % 13 - 6, (k * 5 + v * 4) % 13 - 6, 2), (1.4, 1.1, 1.0), "rock4" if k % 2 else "rock3")
    if v == 2:
        X, Y, Z = m._grid()
        m.g[(m.g > 0) & (Z > 1.4) & (np.abs(Y - X * 0.4 - np.sin(X) * 0.8) < 0.45) & (np.abs(X) < 6)] = M["fire_orange"]
    return m


def orepile(v=0):
    """What came out of the wall: broken rock, and the pieces worth having."""
    m = model(60, 40, 28)
    rng = np.random.default_rng(5 + v)
    for k in range(70):
        a, d = rng.random() * TAU, rng.random() ** 0.7
        x, y = 23 * d * math.cos(a), 14 * d * math.sin(a)
        z = (18 - 5 * v) * (1 - d) * rng.random() ** 0.5
        r = 2.2 + rng.random() * 3.4
        c = ("rock1", "rock2", "rock3", "rock2", "rock4", "rusty")[k % 6]
        m.ellipsoid((x, y, z + r * 0.6), (r * 1.2, r, r * 0.9), c)
        if k % 6 == 0:
            m.ellipsoid((x + 1, y - r * 0.7, z + r), (r * 0.6, r * 0.5, r * 0.5), "fire_orange")
            m.ellipsoid((x + 1.4, y - r * 0.95, z + r * 1.1), (r * 0.3, r * 0.3, r * 0.3), "fire_yellow")
    return m


# ============================================================ the clans


def furnace():
    """A blast furnace on its legs, its mouth open, a runner of iron out of it."""
    m = model(92, 84, 112)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y - 8)
    for a in range(6):
        x, y = 25 * math.cos(a * TAU / 6 + 0.5), 8 + 25 * math.sin(a * TAU / 6 + 0.5)
        m.bar((x, y, 0), (x * 0.96, y, 16), 2.6, "opt_iron")
    wall = np.where(Z < 34, 24 + (Z - 14) * 0.25, np.where(Z < 60, 29 - (Z - 34) * 0.16, 24.8 - (Z - 60) * 0.3))
    on = (r < wall) & (Z > 14) & (Z < 92)
    m.fill(on, "rusty")
    course = (np.floor(Z / 3) + np.floor((np.arctan2(Y - 8, X) / TAU * 44) + np.floor(Z / 3) % 2 * 0.5)) % 2 == 0
    m.g[on & course] = M["rust2"]
    m.g[on & (np.abs((Z % 3) - 0.2) < 0.25)] = M["soot"]
    for z in (16, 36, 60, 78, 90):
        m.fill((r < wall + 1.6) & (r > wall - 3) & (np.abs(Z - z) < 1.6), "opt_iron")
    for a in range(18):                                       # rivets
        t = a * TAU / 18
        for z in (16, 36, 60):
            w = float(24 + (z - 14) * 0.25 if z < 34 else 29 - (z - 34) * 0.16) + 1.6
            m.dot(w * math.cos(t), 8 + w * math.sin(t), z, "bare_metal", 0.8)
    m.box(-9, -26, 14, 9, -12, 32, "opt_iron2")               # the mouth
    m.box(-6.5, -27, 16, 6.5, -14, 29, "fire_yellow")
    m.box(-6.5, -27, 24, 6.5, -20, 29, "fire_orange")
    m.box(-11, -28, 32, 11, -16, 35, "gunmetal2")
    m.box(-5, -41, 6, 5, -24, 16, "opt_iron2")                # the runner
    m.box(-3, -41.5, 13, 3, -24, 16.5, "fire_orange")
    m.box(-1.5, -41.5, 14, 1.5, -24, 16.6, "fire_yellow")
    for s in (-1, 1):                                          # blast pipes round its waist
        m.bar((s * 33, -8, 26), (s * 33, 24, 26), 3.2, "copper")
        m.bar((s * 33, -8, 26), (s * 24, -16, 24), 2.2, "copper")
        m.bar((s * 33, 24, 26), (s * 33, 24, 70), 3.2, "gunmetal")
        m.block(s * 38 - 6, 10, 0, s * 38 + 6, 34, 40, "gunmetal2", r=3, top="gunmetal")
        for z in (8, 18, 28):
            m.box(s * 38 - 4, 9.5, z, s * 38 + 4, 11, z + 5, "lamp_amber" if z == 18 else "radiator")
    drum(m, 0, 8, 90, 98, 17, "gunmetal")
    drum(m, 0, 8, 94, 99, 13, "fire_orange")
    drum(m, 0, 8, 98, 110, 6, "opt_iron", 4)
    rail(m, -24, 24, -17, 62, "opt_yellow", 8, 8)
    m.box(-25, -18, 60, 25, -10, 62, "opt_iron")
    ladder(m, 20, -20, 0, 60, "opt_yellow2")
    wear(m, "opt_iron", "rusty", 0.25, 9, 5)
    return m


def ladle():
    m = model(44, 36, 40)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((r < 11 + Z * 0.16) & (Z < 24), "opt_iron")
    m.fill((r < 12.6) & (Z > 18) & (Z < 25), 0)
    m.fill((r < 12.6) & (Z > 17) & (Z < 19), "fire_orange")
    m.fill((r < 9) & (Z > 18) & (Z < 19.5), "fire_yellow")
    m.fill((r < 16.5) & (r > 13) & (Z > 22) & (Z < 25), "gunmetal2")
    for s in (-1, 1):
        m.bar((s * 16, 0, 16), (s * 16, 0, 34), 1.4, "opt_yellow")
        cyl_x(m, s * 17 - 2, s * 17 + 2, 0, 16, 3, "steel2")
    m.bar((-16, 0, 34), (16, 0, 34), 1.6, "opt_yellow")
    m.bar((0, 0, 34), (0, 0, 40), 1.0, "steel")
    return m


def ingots():
    """Plate and bar, stacked still glowing."""
    m = model(64, 38, 18)
    for y in (-12, 12):
        m.box(-29, y - 2, 0, 29, y + 2, 2, "opt_iron2")
    for lay in range(4):
        for i in range(5 - lay):
            y = (i - (4 - lay) / 2) * 6.6
            hot = ("fire_deep", "fire_orange", "fire_red", "rusty")[(i + lay) % 4] if lay > 1 else ("gunmetal", "opt_iron", "gunmetal2")[(i + lay) % 3]
            m.block(-28 + lay, y - 2.8, 2 + lay * 3.4, 28 - lay, y + 2.8, 5 + lay * 3.4, hot, r=0.7)
    return m


def boiler():
    """Two furnace doors, a drum over them and a wheel to keep the steam honest."""
    m = model(72, 44, 78)
    m.block(-32, -14, 0, 32, 16, 30, "rust2", r=1)
    Xs, Ys, Zs = m._grid()
    m.g[(m.g == M["rust2"]) & (np.abs(Zs % 3 - 0.2) < 0.25)] = M["soot"]
    m.g[(m.g == M["rust2"]) & (np.abs((Xs + (np.floor(Zs / 3) % 2) * 2.5) % 5 - 0.2) < 0.25)] = M["soot"]
    for x in (-16, 16):
        m.block(x - 10, -16, 3, x + 10, -13, 22, "opt_iron", r=2)
        m.box(x - 7, -17, 6, x + 7, -14, 18, "fire_orange")
        m.box(x - 7, -17, 6, x + 7, -14, 10, "fire_yellow")
        for k in range(-6, 7, 3):
            m.box(x + k - 0.4, -17.5, 6, x + k + 0.4, -16.5, 18, "opt_iron2")
        m.block(x + 8, -21, 3, x + 9.5, -13, 21, "gunmetal", r=0.5)
    cyl_x(m, -34, 34, 2, 44, 14, "gunmetal")
    for x in (-28, -10, 10, 28):
        cyl_x(m, x - 1.4, x + 1.4, 2, 44, 14.8, "brass")
    for s in (-1, 1):
        cyl_x(m, s * 34 - 1, s * 34 + 1, 2, 44, 11, "rusty")
    cyl_y(m, 0, -14, -12, 44, 6, "atlas_cream")
    cyl_y(m, 0, -14.6, -12, 44, 7, "brass", 5.6)
    m.bar((0, -14.4, 44), (3, -14.4, 47), 0.5, "red")
    m.bar((-20, 6, 56), (-20, 6, 76), 5, "opt_iron")
    m.bar((-20, 6, 72), (-20, 6, 77), 6, "opt_iron2")
    m.bar((20, 2, 56), (20, 2, 66), 2, "copper")
    m.bar((20, 2, 66), (34, 2, 66), 2, "copper")
    m.bar((34, 2, 66), (34, 2, 0), 2, "copper")
    wear(m, "gunmetal", "rusty", 0.22, 8, 4)
    return m


SLAG = 4                                                     # tiles each way before it repeats


def _crust():
    """Cooled crust in plates, over the whole patch: how far to the nearest crack, which plate, how hot it is below."""
    n = SLAG * 32
    rng = np.random.default_rng(23)
    pts = np.array([((i + 0.5 + rng.uniform(-0.42, 0.42)) * n / 7, (j + 0.5 + rng.uniform(-0.42, 0.42)) * n / 7) for i in range(7) for j in range(7)])
    x, y = np.meshgrid(np.arange(n) + 0.5, np.arange(n) + 0.5, indexing="ij")
    wx = x + 2.2 * np.sin(TAU * (y * 5 / n + 0.2)) + 1.2 * np.sin(TAU * y * 13 / n)
    wy = y + 2.2 * np.sin(TAU * (x * 6 / n + 0.7)) + 1.2 * np.sin(TAU * x * 11 / n)
    d = np.stack([np.hypot((wx - a + n / 2) % n - n / 2, (wy - b + n / 2) % n - n / 2) for a, b in pts])
    o = np.sort(d, 0)
    hot = np.sin(TAU * (x / n + 0.1)) + np.sin(TAU * (y * 2 / n + x / n)) + 0.7 * np.sin(TAU * (y / n - x * 2 / n + 0.4))
    return o[1] - o[0], d.argmin(0), hot


def slag(i, j, cold=False):
    """Ground that is still burning: plates of black crust, and what is under it. One tile of the patch."""
    m = model(16, 16, 5)
    m.soft = False
    gap, plate, hot = (a[i * 32:i * 32 + 32, j * 32:j * 32 + 32] for a in _crust())
    wide = np.clip(1.6 + hot * 0.9, 0.9, 3.6)
    hot = hot - 3 if cold else hot - 0.2
    ox, oy = (m.g.shape[0] - 32) // 2, (m.g.shape[1] - 32) // 2
    for z in range(5):
        lay = np.zeros((32, 32), m.g.dtype)
        tall = np.where(gap > wide + 0.8, 3 + plate % 2, 2)
        solid = z < tall
        lay[solid] = M["soot"]
        lay[solid & (plate % 4 == 0)] = M["gunmetal2"]
        lay[solid & (z >= 2) & (gap < wide + 2.2) & (gap > wide + 0.8)] = M["opt_iron2" if cold else "rusty"]
        lit = gap <= wide + 0.8
        lay[solid & lit] = M["fire_dark"]
        lay[solid & lit & (hot > -0.5)] = M["fire_red"]
        lay[solid & (gap < wide * 0.6) & (hot > 0.5)] = M["fire_orange"]
        m.g[ox:ox + 32, oy:oy + 32, z] = lay
    return m


def runner():
    """The channel the iron runs away in, a tile, east and west."""
    m = model(16, 16, 6)
    m.soft = False
    m.box(-8, -8, 0, 8, 8, 2, "opt_iron2")
    m.box(-8, -6, 0, 8, -4, 4, "opt_iron")
    m.box(-8, 4, 0, 8, 6, 4, "opt_iron")
    m.box(-8, -4, 2, 8, 4, 2.6, "fire_orange")
    for y, x0, x1 in ((-2, -8, 8), (1.5, -8, -1), (1.5, 4, 8)):
        m.box(x0, y - 0.6, 2, x1, y + 0.6, 2.6, "fire_yellow")
    m.box(-3, 2.6, 2, 3, 3.6, 3, "fire_red")
    return m


def flamevent(v=0):
    """A chimney the field made for itself, or a wreck half sunk in it."""
    m = model(48, 44, 44)
    X, Y, Z = m._grid()
    n = finer.noise3(m.g.shape, 9, 90 + v) - 0.5
    r = np.hypot(X, Y * 1.1) + n * 9
    if v < 2:
        h = (30, 20)[v]
        m.fill((r < 19 - Z * 0.36) & (Z < h + n * 8), "rock1")
        m.fill((r < 6.5) & (Z > h - 9), 0)
        m.fill((r < 7) & (Z > h - 11) & (Z < h - 8), "fire_yellow")
        glow = (m.g > 0) & (np.abs(n + 0.02) < 0.028) & (Z < h - 3)
        m.g[glow] = M["fire_orange"]
        m.g[(m.g == M["rock1"]) & (n > 0.17)] = M["soot"]
        m.g[(m.g == M["rock1"]) & (n < -0.18)] = M["rusty"]
    else:                                                    # ribs of a hull
        for k in range(4):
            x = -16 + k * 10
            pts = [(x, 15, 0), (x + 3, 14, 18 - k * 2), (x + 5, 4, 30 - k * 3), (x + 6, -6, 33 - k * 5)]
            for a, b in zip(pts, pts[1:]):
                m.bar(a, b, 1.8, "opt_iron")
        m.bar((-14, 14, 16), (20, 14, 9), 1.4, "opt_iron2")
        m.box(-18, 12, 0, 6, 16, 12, "rust")
        m.fill((np.hypot(X, Y) < 20 + n * 10) & (Z < 3 + n * 4), "soot")
        m.fill((np.hypot(X - 2, Y) < 9 + n * 14) & (Z < 2.6), "fire_orange")
        wear(m, "opt_iron", "rusty", 0.4, 8, 5)
    return m


def printer():
    """The gantry that lays a hull down layer on layer, and its heads."""
    m = model(192, 40, 112)
    m.soft = False
    for s in (-1, 1):
        x = s * 86
        m.block(x - 9, -17, 0, x + 9, 17, 5, "gunmetal2", r=2)
        for y in (-11, 11):
            m.box(x - 3, y - 3, 5, x + 3, y + 3, 92, "opt_yellow")
            m.box(x - 1, y - 3.4, 8, x + 1, y + 3.4, 90, "opt_iron")
        for z in range(8, 84, 14):
            m.bar((x, -11, z), (x, 11, z + 12), 0.9, "opt_yellow2")
            m.bar((x, 11, z), (x, -11, z + 12), 0.9, "opt_yellow2")
        m.block(x - 7, -14, 40, x + 7, 14, 56, "gunmetal", r=2)
        m.box(x - 5, -14.6, 44, x + 5, -13.6, 52, "lamp_amber" if s > 0 else "radiator")
    for y in (-11, 11):
        m.box(-92, y - 3, 90, 92, y + 3, 98, "opt_yellow")
        for x in range(-84, 85, 14):
            m.bar((x, y - 3.3, 91), (x + 7, y - 3.3, 97), 0.6, "opt_iron")
    for x in range(-80, 81, 20):
        m.box(x - 2, -11, 92, x + 2, 11, 96, "opt_yellow2")
    for k, x in enumerate((-60, 60)):                          # reels of wire on top
        cyl_y(m, x, -9, 9, 105, 8, "copper", 0)
        for y in (-10, 10):
            cyl_y(m, x, y - 1, y + 1, 105, 10, "opt_iron2")
    hazard(m, -96, -18, 0, 96, -16, 5)
    m.dot(-90, -14, 99, "lamp_red", 1.6)
    m.dot(90, -14, 99, "lamp_red", 1.6)
    wear(m, "opt_yellow", "opt_yellow2", 0.3, 10, 3)
    return m


def printhead():
    m = model(40, 34, 34)
    m.soft = False
    m.block(-14, -15, 18, 14, 15, 30, "gunmetal", r=2, top="opt_iron")
    m.box(-10, -15.6, 21, 10, -14.6, 27, "opt_yellow")
    hazard(m, -10, -16, 21, 10, -14.4, 27)
    for x in (-8, 0, 8):
        m.bar((x, 0, 18), (x, 0, 7), 2.2, "steel2", 1.0)
        m.bar((x, 0, 7), (x, 0, 3), 0.9, "fire_white")
    for x in (-12, 12):
        m.bar((x, 6, 30), (x * 0.5, 6, 33.5), 1.2, "copper")
    m.box(-16, -3, 22, 16, 3, 26, "steel")
    return m


def hearth():
    """A fire in half a boiler, logs to sit on round it."""
    m = model(58, 48, 26)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((r < 13 + Z * 0.3) & (Z > 1) & (Z < 10), "opt_iron")
    m.fill((r < 13.4) & (Z > 7) & (Z < 11), 0)
    m.fill((r < 13.4) & (Z > 6) & (Z < 8), "fire_deep")
    m.fill((r < 16.6) & (r > 14.6) & (Z > 8) & (Z < 10), "rusty")
    for k in range(5):
        a = k * TAU / 5
        m.bar((10 * math.cos(a), 10 * math.sin(a), 8), (0, 0, 15), 1.7, "bark2" if k % 2 else "soot")
    for x, y, h, w in ((0, 0, 24, 4.5), (-5, 2, 18, 3.4), (5, 1, 19, 3.4), (1, -5, 16, 3.2)):
        for z in np.arange(8, h, 0.5):
            t = (z - 8) / (h - 8)
            m.ellipsoid((x + math.sin(z * 0.7) * 0.8, y, z), (w * (1 - t) + 0.4, w * (1 - t) + 0.4, 0.8), "fire_yellow" if t < 0.35 else "fire_orange" if t < 0.75 else "fire_red")
    return m


def frame(v=0):
    """Ribs of a hull just bent, on their trestles: no two alike."""
    m = model(96, 40, 40)
    m.soft = False
    for x in (-30, 0, 30):
        m.box(x - 1.5, -15, 0, x + 1.5, -12, 12, "opt_yellow2")
        m.box(x - 1.5, 12, 0, x + 1.5, 15, 12, "opt_yellow2")
        m.box(x - 2, -16, 11, x + 2, 16, 13, "opt_yellow")
    for k in range(4 - v):
        y = -10 + k * (7 + v * 2)
        pts = [(-42 + k * 2, y, 14), (-34, y, 22 + v * 4), (-14, y, 28 + v * 5), (14, y, 28 + v * 5), (34, y, 22 + v * 4), (42 - k * 2, y, 14)]
        for a, b in zip(pts, pts[1:]):
            m.bar(a, b, 2.0, "gunmetal")
            m.bar((a[0], a[1], a[2] + 1.6), (b[0], b[1], b[2] + 1.6), 0.9, "rusty" if k % 2 else "opt_iron")
        m.bar((-42 + k * 2, y, 14), (42 - k * 2, y, 14), 1.3, "steel2")
        m.ellipsoid((pts[1 + k][0], y, pts[1 + k][2]), (2.2, 2.2, 2.2), "fire_orange")
    return m


# ============================================================ the Vharr


SHELL, SHELL2, MEAT = "umbra_violet", "oru_plum3", "red_dark"


def _hide(m, mask, seed=1, a="oru_plum3", b="oru_plum2", c="umbra_violet"):
    """Shell in plates: two tones that wander, a dark join between."""
    m.fill(mask, a)
    n = finer.noise3(m.g.shape, 10, seed)
    k = finer.noise3(m.g.shape, 6, seed + 3)
    m.g[mask & (n > 0.56)] = M[b]
    m.g[mask & (np.abs(k - 0.5) < 0.018)] = M[c]


def resin():
    """A sac of amber held up by three ribs; it drips where they tap it."""
    m = model(86, 76, 92)
    X, Y, Z = m._grid()
    m.fill((np.hypot(X, Y * 1.1) < 34 + 3 * np.sin(np.arctan2(Y, X) * 7)) & (Z < 6 - np.hypot(X, Y) * 0.06), "oru_plum")
    n = finer.noise3(m.g.shape, 11, 5) - 0.5
    sac = (np.hypot(X, Y - 2) / 24) ** 2 + ((Z - 46) / 30) ** 2 + n * 0.5 < 1
    m.fill(sac, "ochre")
    m.g[sac & (n > 0.02)] = M["lamp_amber"]
    m.g[sac & (n > 0.13)] = M["heat_gold"]
    m.g[sac & (np.abs(n + 0.05) < 0.014)] = M["rusty"]
    for k in range(5):                                        # what is caught in it
        m.ellipsoid(((k * 13) % 30 - 15, -20 + abs(k - 2) * 2, 30 + (k * 11) % 34), (2.4, 2, 3.2), "red_dark")
    for a in (0.5, 1.6, 2.65, 3.8, 5.6):
        pts = [(33 * math.cos(a), 28 * math.sin(a), 0), (37 * math.cos(a), 31 * math.sin(a), 28), (30 * math.cos(a), 26 * math.sin(a), 58), (10 * math.cos(a), 8 * math.sin(a), 80)]
        for i, (p, q) in enumerate(zip(pts, pts[1:])):
            m.bar(p, q, 4.2 - i, "oru_plum3", 3.2 - i)
        for i in range(4):
            t = i / 3
            m.dot(pts[1][0] * (1 - t) + pts[2][0] * t, pts[1][1] * (1 - t) + pts[2][1] * t - 3, 28 + 30 * t, "red_glow_dim", 0.9)
    m.ellipsoid((0, 2, 80), (13, 12, 9), "oru_plum3")
    m.ellipsoid((0, 2, 86), (6, 6, 6), "umbra_violet")
    m.bar((0, -20, 24), (0, -30, 14), 3, "oru_plum3", 2)      # the tap, and its bowl
    m.bar((0, -30, 14), (0, -30, 7), 1.0, "lamp_amber")
    drum(m, 0, -30, 0, 7, 7, "umbra_violet")
    drum(m, 0, -30, 5, 6.5, 5.6, "lamp_amber")
    return m


def resinbrick():
    m = model(52, 34, 22)
    for i, (x, y, z) in enumerate(((-15, -6, 0), (2, -7, 0), (17, -4, 0), (-8, 6, 0), (10, 7, 0), (-7, -3, 9), (9, -1, 9))):
        m.block(x - 7, y - 6, z, x + 7, y + 6, z + 8, ("ochre", "ochre2", "rust")[i % 3], r=2)
        m.box(x - 4.5, y - 3.5, z + 7.6, x + 4.5, y + 3.5, z + 8.4, "heat_gold")
        m.box(x - 4, y - 6.4, z + 2, x + 4, y - 5.6, z + 6, "lamp_amber" if i % 2 else "heat_gold")
    return m


def glass(v=0):
    """Glass the hive has grown: a stand of blades, each its own colour, lit from the root."""
    m = model(72, 60, (92, 62, 40)[v])
    X, Y, Z = m._grid()
    rng = np.random.default_rng(30 + v)
    sets = [("neon_violet", "oru_lilac", "oru_glow"), ("neon_pink2", "oru_orchid", "oru_pale"), ("neon_cyan2", "teal", "helix_glow")]
    m.fill((np.hypot(X, Y * 1.25) < 27 + 3 * np.sin(np.arctan2(Y, X) * 5 + v)) & (Z < 4 - np.hypot(X, Y) * 0.05), "oru_plum")
    many = (9, 11, 13)[v]
    for i in range(many):
        a = i * 2.4 + v
        d = 3 + 20 * (i / many)
        x, y = d * math.cos(a), d * 0.8 * math.sin(a)
        h = (86, 56, 34)[v] * (1 - 0.6 * i / many) * (0.8 + rng.random() * 0.25)
        lean = np.array((math.cos(a) * 0.22, math.sin(a) * 0.16))
        w = 5.4 - 2.4 * i / many
        c = sets[(i + v) % 3]
        t = Z / h
        px, py = X - x - lean[0] * Z, Y - y - lean[1] * Z
        r = w * (1 - np.clip((t - 0.62) / 0.38, 0, 1)) * (0.72 + 0.28 * np.clip(t * 4, 0, 1))
        on = (np.abs(px) * 0.87 + np.abs(py) * 0.5 < r) & (np.abs(py) < r) & (Z < h) & (Z > 1)
        m.fill(on, c[1])
        m.g[on & (px + py * 0.4 < -r * 0.35)] = M[c[0]] if c[0] != "neon_cyan2" else M["teal2"]
        m.g[on & (np.abs(px - r * 0.3) < 0.5)] = M[c[2]]
        m.g[on & (Z < 5)] = M[c[2]]
    return m


def scanner():
    """The Gate's eye: two horns lean together over whoever goes through, one lens between."""
    m = model(132, 40, 116)
    X, Y, Z = m._grid()
    on = np.zeros(m.g.shape, bool)
    for s in (-1, 1):
        pts = [(s * 50, 0, 0, 13), (s * 58, 0, 26, 11), (s * 56, 0, 54, 9), (s * 42, 0, 82, 7), (s * 18, 0, 100, 5), (s * 4, 0, 104, 3)]
        for p, q in zip(pts, pts[1:]):
            a, b = np.array(p[:3], float), np.array(q[:3], float)
            v = b - a
            t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / (v @ v), 0, 1)
            d = np.sqrt((X - a[0] - t * v[0]) ** 2 + ((Y - a[1] - t * v[1]) * 1.1) ** 2 + (Z - a[2] - t * v[2]) ** 2)
            on |= d < p[3] + (q[3] - p[3]) * t
    _hide(m, on, 6)
    for s in (-1, 1):
        for k in range(7):                                     # barbs outside, lights inside
            t = k / 6
            z = 12 + 66 * t
            x = s * (50 + 9 * math.sin(t * 2.6) - 14 * max(0, t - 0.6))
            m.bar((x + s * 6, 0, z), (x + s * 17, 0, z + 9), 2.6 - t, "umbra_violet", 0.4)
            m.ellipsoid((x - s * 8, -5, z + 2), (2.2, 2.6, 2.6), "red_glow" if k % 2 else "lamp_amber")
        m.ellipsoid((s * 50, 0, 2), (18, 17, 7), "oru_plum")
    m.ellipsoid((0, 0, 92), (16, 11, 12), "umbra_violet")
    m.ellipsoid((0, -4, 91), (11.5, 9.5, 9), "red_dark")
    m.ellipsoid((0, -8, 90.5), (8, 7.5, 6.5), "red_glow")
    m.ellipsoid((0, -13, 90), (2, 3.2, 4.6), "umbra_black2")
    for x in (-10, -5, 5, 10):                                 # feelers
        m.bar((x, -2, 82), (x * 1.5, -3, 68 + abs(x)), 0.9, "oru_plum3", 0.4)
    return m


# ============================================================ the independents


def shaftring():
    """The mouth of Haven's shaft: a ring of old stone and iron, dark inside."""
    m = model(150, 112, 24)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y * 1.36)
    m.fill((r < 74) & (r > 60) & (Z < 12), "rock3")
    a = np.arctan2(Y * 1.36, X)
    m.g[(m.g > 0) & (np.abs(((a / TAU * 26) % 1) - 0.5) > 0.47)] = M["rock1"]
    m.fill((r < 75) & (r > 58) & (Z >= 12) & (Z < 14), "opt_iron")
    m.fill((r < 60.5) & (Z < 1), "umbra_black")
    for k, (lo, c) in enumerate(((52, "rock1"), (44, "soot"), (36, "umbra_black2"))):
        m.fill((r < lo + 8) & (r > lo) & (Z < 4 - k), c)
    for k in range(26):
        t = k * TAU / 26
        x, y = 66 * math.cos(t), 66 * math.sin(t) / 1.36
        m.bar((x, y, 13), (x, y, 22), 0.6, "opt_yellow")
        u = (k + 1) * TAU / 26
        for z in (17, 21.5):
            m.bar((x, y, z), (66 * math.cos(u), 66 * math.sin(u) / 1.36, z), 0.5, "opt_yellow2")
        if k % 2 == 0:
            m.dot(56 * math.cos(t), 56 * math.sin(t) / 1.36, 6, "lamp_amber", 1.5)
    return m


def headgear():
    """The winding frame that stands over it."""
    m = model(136, 60, 124)
    m.soft = False
    for s in (-1, 1):
        for y in (-22, 22):
            m.bar((s * 60, y, 0), (s * 14, y * 0.45, 98), 2.8, "wood_warm")
            m.block(s * 60 - 5, y - 5, 0, s * 60 + 5, y + 5, 5, "rock3", r=2)
        for t in (0.25, 0.5, 0.75):
            x, y = 60 - 46 * t, 22 * (1 - 0.55 * t)
            m.bar((s * x, -y, 98 * t), (s * x, y, 98 * t), 1.6, "wood_warm2")
    for y in (-1, 1):
        for t in (0.3, 0.62):
            x = 60 - 46 * t
            m.bar((-x, y * 22 * (1 - 0.55 * t), 98 * t), (x, y * 22 * (1 - 0.55 * t), 98 * t), 1.6, "wood_warm2")
        m.bar((-46, y * 18, 30), (22, y * 12, 78), 1.0, "opt_iron")
        m.bar((46, y * 18, 30), (-22, y * 12, 78), 1.0, "opt_iron")
    m.block(-24, -13, 96, 24, 13, 100, "wood_warm2", r=1)
    m.block(-28, -15, 114, 28, 15, 116, "rust", r=1)
    for x in (-24, 24):
        for y in (-12, 12):
            m.bar((x, y, 100), (x, y, 114), 1.2, "wood_warm")
    cyl_y(m, 0, -3, 3, 106, 9, "opt_iron", 6.6)
    for k in range(6):
        t = k * TAU / 6
        m.bar((0, 0, 106), (8 * math.cos(t), 0, 106 + 8 * math.sin(t)), 0.7, "steel")
    m.bar((-9, 0, 106), (-9, 0, 8), 0.5, "steel2")
    m.bar((9, 0, 106), (9, 0, 8), 0.5, "steel2")
    m.dot(0, -14, 111, "lamp_amber", 2.2)
    return m


def cage():
    m = model(36, 30, 44)
    m.soft = False
    m.box(-14, -11, 0, 14, 11, 3, "opt_iron")
    m.box(-14, -11, 35, 14, 11, 38, "opt_yellow2")
    for x in (-13, 13):
        for y in (-10, 10):
            m.box(x - 1, y - 1, 3, x + 1, y + 1, 35, "opt_yellow")
    for x in range(-9, 10, 3):
        m.bar((x, 10, 3), (x, 10, 35), 0.4, "opt_iron")
    m.box(-13, -10.6, 14, 13, -10, 15, "opt_iron")
    m.bar((0, 0, 38), (0, 0, 44), 1, "steel")
    m.dot(0, 0, 33, "lamp_white", 1.8)
    return m


def fold(step=0):
    """Eidolon's Fold: rings of pale metal one inside the other, folded the wrong way through each other."""
    m = model(104, 40, 104)
    m.soft = False
    X, Y, Z = m._grid()
    z = Z - 54
    for k, (rad, c, g) in enumerate(((44, "umbra_black2", "umbra_seam"), (34, "corv_navy", "teal_glow"), (24, "umbra_black2", "oru_glow"), (14, "corv_navy2", "neon_cyan"))):
        tilt = 0.55 * math.sin(step * TAU / 6 + k * 1.3)
        y = Y - X * tilt * (1 if k % 2 else -1) * 0.5
        d = np.maximum(np.abs(X), np.abs(z)) * 0.42 + np.hypot(X, z) * 0.62
        on = (np.abs(d - rad) < 2.6) & (np.abs(y) < 4.2 - k * 0.5)
        m.fill(on, c)
        m.g[on & (np.abs(d - rad) < 0.55) & (y < 0)] = M[g]
    m.block(-20, -14, 0, 20, 14, 5, "umbra_black2", r=4)
    m.block(-13, -9, 5, 13, 9, 8, "corv_navy", r=3)
    m.box(-9, -14.6, 1.5, 9, -13.4, 3.5, "umbra_seam")
    return m


def foldstone(v=0):
    m = model(36, 28, 62)
    X, Y, Z = m._grid()
    q = [(0, 0), (4, 0.2), (-3, -0.2)][v]
    for k in range(5):
        z0, s = 4 + k * 11, 10 - k * 1.2
        c, d = math.cos(q[1] + k * 0.35), math.sin(q[1] + k * 0.35)
        u, w = X * c + Y * d, -X * d + Y * c
        m.fill((np.abs(u) < s) & (np.abs(w) < s * 0.7) & (Z > z0) & (Z < z0 + 9), "umbra_black2" if k % 2 else "corv_navy")
        m.fill((np.abs(u) < s * 0.6) & (np.abs(w) < s * 0.45) & (Z > z0 - 2.1) & (Z < z0), "umbra_seam" if (k + v) % 2 else "teal_glow")
    m.block(-13, -10, 0, 13, 10, 4, "umbra_black", r=3)
    return m


def lanegate(c="neon_amber"):
    """A gantry over one of the four lanes, its number of lamps the lane's own."""
    m = model(132, 22, 84)
    m.soft = False
    for s in (-1, 1):
        m.block(s * 58 - 6, -8, 0, s * 58 + 6, 8, 6, "rock3", r=2)
        m.box(s * 58 - 2.5, -2.5, 6, s * 58 + 2.5, 2.5, 68, "gunmetal")
        for z in range(10, 66, 9):
            m.box(s * 58 - 3, -3, z, s * 58 + 3, -2.4, z + 3, c)
    m.box(-62, -4, 64, 62, 4, 74, "gunmetal")
    m.box(-62, -4.5, 63, 62, -3.5, 64.2, c)
    m.box(-62, -4.5, 73.6, 62, -3.5, 74.8, c)
    for x in range(-48, 49, 16):                               # arrows
        for k in range(5):
            m.box(x - 5 + k, -5, 69 - k, x - 3 + k, -4, 69 + k + 0.5, c)
    m.block(-16, -5, 74, 16, 5, 82, "opt_iron", r=1)
    m.box(-13, -5.6, 76, 13, -4.6, 80, "lamp_white")
    return m


def lanestrip(c="neon_amber"):
    """A length of a lane, two tiles: dark, with a lit edge and a dash down the middle."""
    m = model(32, 48, 3)
    m.soft = False
    m.box(-16, -24, 0, 16, 24, 2, "ter_basalt")
    for s in (-1, 1):
        m.box(-16, s * 22 - 0.8, 1.5, 16, s * 22 + 0.8, 2.4, c)
    m.box(-7, -0.7, 1.5, 7, 0.7, 2.3, "atlas_cream2")
    return m


def tollbooth():
    """Four panes, a fat lamp and somebody who has all day."""
    m = model(52, 46, 62)
    m.block(-18, -15, 0, 18, 15, 3, "rock3", r=2)
    m.block(-15, -12, 3, 15, 12, 16, "rust", r=1)
    hazard(m, -15, -13, 3, 15, -11.5, 7)
    m.block(-15, -12, 16, 15, 12, 34, "glass", r=1)
    m.box(-12, -12.6, 18, 12, -11.4, 32, "window")
    for x in (-15, -5, 5, 15):
        m.box(x - 0.8, -13, 16, x + 0.8, -11.6, 34, "opt_iron")
    m.block(-19, -16, 34, 19, 16, 38, "opt_yellow", r=2, top="opt_yellow2")
    m.block(-8, -7, 38, 8, 7, 42, "opt_iron", r=2)
    m.ellipsoid((0, 0, 48), (7, 7, 8), "lamp_amber")
    m.ellipsoid((0, 0, 56), (2, 2, 2.4), "opt_iron")
    m.box(16, -20, 3, 21, -14, 16, "opt_iron")
    m.dot(18.5, -20, 13, "lamp_red", 1.4)
    wear(m, "rust", "rusty", 0.4, 7, 4)
    return m


def tollbar(up=0):
    """The bar across the way, down or up."""
    m = model(100, 12, 72)
    m.soft = False
    m.block(-48, -5, 0, -38, 5, 20, "opt_iron", r=1)
    m.dot(-43, -3, 21, "lamp_red" if not up else "lamp_green", 2)
    a = np.array((-43.0, -1, 15.0))
    b = np.array((46.0, -1, 15.0)) if not up else np.array((-12.0, -1, 68.0))
    for k in range(12):
        m.bar(a + (b - a) * k / 12, a + (b - a) * (k + 1) / 12, 1.7, "red" if k % 2 else "atlas_cream")
    if not up:
        m.bar((44, -1, 0), (44, -1, 13), 1.2, "opt_iron")
    return m


def heldcargo(v=0):
    """Containers with the customs' seal on, under a net, and nobody's in a hurry."""
    m = model(100, 60, 74)
    lots = [((-46, -14, 0, "blue"), (4, -14, 0, "rust"), (-28, -10, 24, "ochre")), ((-46, -10, 0, "olive"), (4, -16, 0, "blue2"), (-6, -12, 24, "rust2"), (-26, -8, 48, "rust"))][v]
    for x, y, z, c in lots:
        m.block(x, y, z, x + 42, y + 30, z + 23, c, r=0.6)
        for k in range(2, 41, 3):
            m.box(x + k, y - 0.6, z + 2, x + k + 1.4, y + 0.2, z + 21, c)
            m.box(x + k + 1.5, y - 0.1, z + 2, x + k + 2.9, y + 0.6, z + 21, "opt_iron2", only_solid=True) if k % 6 == 2 else None
        for px in (x, x + 40.5):
            m.box(px, y - 0.8, z, px + 1.5, y + 0.4, z + 23, "opt_iron")
        m.box(x, y - 0.8, z + 21.4, x + 42, y + 0.4, z + 23, "opt_iron")
        m.box(x + 15, y - 1.4, z + 8, x + 27, y - 0.4, z + 15, "opt_yellow")    # the seal
        m.box(x + 20, y - 1.9, z + 10, x + 22, y - 1.2, z + 13, "red")
    wear(m, lots[0][3], "rusty", 0.2, 9, 3)
    return m


def playframe():
    """Two swings and a slide, painted by whoever had paint left."""
    m = model(84, 44, 50)
    for x in (-36, 8):
        for s in (-1, 1):
            m.bar((x, s * 14, 0), (x, 0, 42), 1.6, "red")
    m.bar((-38, 0, 42), (10, 0, 42), 1.8, "opt_yellow")
    for x, y, c in ((-24, -5, "blue"), (-5, 4, "opt_yellow2")):
        for d in (-4, 4):
            m.bar((x + d, 0, 41), (x + d, y, 13), 0.45, "steel")
        m.block(x - 5.5, y - 3, 11, x + 5.5, y + 3, 13, c, r=0.6)
    for y in (-6, 6):
        m.bar((14, y, 0), (14, y, 36), 1.4, "red")
        m.bar((8, y, 28), (20, y, 28), 1.2, "opt_yellow")
    m.block(9, -7, 26, 19, 7, 28, "wood_warm", r=0.6)
    for k in range(24):
        t = k / 23
        x, z = 19 + 21 * t, 27 * (1 - t) ** 1.25 + 2
        m.box(x - 0.8, -5, z - 1, x + 0.8, 5, z, "blue")
        for y in (-5.6, 5.6):
            m.box(x - 0.8, y - 0.7, z - 1, x + 0.8, y + 0.7, z + 2.4, "blue2")
    ladder(m, 14, -8, 0, 26, "opt_yellow2")
    return m


def bundles(v=0):
    """All somebody has with them: cases, a roll of bedding, a lamp and a bird's cage without the bird."""
    m = model(56, 38, 34)
    lots = [((-20, -2, 0, 20, 12, 13, "wood_warm"), (0, -4, 0, 22, 14, 10, "red_dark"), (-14, -1, 13, 16, 11, 8, "olive"), (2, -2, 10, 15, 11, 9, "blue2")),
            ((-22, -3, 0, 24, 14, 11, "blue2"), (4, -3, 0, 17, 13, 15, "wood_warm2"), (-20, -1, 11, 18, 11, 9, "rust"), (6, -1, 15, 12, 9, 7, "ochre"))][v]
    for x, y, z, w, d, h, c in lots:
        m.block(x, y, z, x + w, y + d, z + h, c, r=1)
        for f in (0.25, 0.75):
            m.box(x + w * f - 0.7, y - 0.3, z, x + w * f + 0.7, y + d + 0.3, z + h + 0.3, "opt_iron2")
        m.box(x + w * 0.5 - 2.5, y - 1, z + h * 0.6, x + w * 0.5 + 2.5, y, z + h * 0.6 + 1.4, "brass")
    cyl_x(m, -16 + v * 10, 6 + v * 10, -9, 4, 4, "atlas_cream")
    cyl_x(m, -9 + v * 10, -7 + v * 10, -9, 4, 4.4, "red")
    cyl_x(m, 1 + v * 10, 3 + v * 10, -9, 4, 4.4, "red")
    drum(m, 18 - v * 34, -9, 0, 8, 2.6, "opt_iron")
    m.ellipsoid((18 - v * 34, -9, 5), (2, 2, 2.4), "lamp_amber")
    return m


# ============================================================ in the streets


def topiary(v=0):
    m = model(24, 24, 46)
    m.block(-7, -7, 0, 7, 7, 9, "ivory", r=2, top="ivory2")
    m.block(-7.6, -7.6, 7.4, 7.6, 7.6, 9, "atlas_cream", r=2)
    m.block(-6, -6, 8.5, 6, 6, 9.2, "ter_soil", r=1.5)
    m.bar((0, 0, 9), (0, 0, 36), 0.9, "bark")
    X, Y, Z = m._grid()
    n = finer.noise3(m.g.shape, 5, 3 + v)
    if v == 0:                                               # three balls
        on = np.zeros(m.g.shape, bool)
        for z, r in ((17, 8.5), (29, 6.5), (38.5, 4.6)):
            on |= X ** 2 + Y ** 2 + (Z - z) ** 2 < r * r
    else:                                                    # a spiral cone
        r = 9.2 * (1 - (Z - 10) / 35)
        on = (np.hypot(X, Y) < r - 1.6 * (np.sin(np.arctan2(Y, X) - Z * 0.55) > 0.55)) & (Z > 10)
    m.fill(on, "leaf2")
    m.g[on & (n > 0.56)] = M["leaf3"]
    m.g[on & (n < 0.4)] = M["leaf1"]
    return m


def books():
    m = model(72, 34, 30)
    rng = np.random.default_rng(12)
    cols = ["fabric_rust", "corv_navy2", "fabric_sage", "corv_gold2", "fabric_oat", "red2", "teal2", "wood_warm"]
    for x0 in (-33, 1):
        m.block(x0, -13, 0, x0 + 32, 3, 9, "wood_warm2", r=1)
        m.block(x0 - 0.5, -13.5, 9, x0 + 32.5, 3.5, 10, "wood_warm", r=1)
        for j, y in enumerate((-11, -4)):
            x = x0 + 1.5
            while x < x0 + 29:
                w, h = 1.2 + rng.random() * 1.2, 4 + rng.random() * 2
                m.box(x, y, 10, x + w, y + 5, 10 + h, cols[rng.integers(8)])
                x += w + 0.2
    m.block(-33, 7, 0, 33, 14, 27, "wood_warm2", r=1)       # the shelves behind
    for z in (11, 18.5):
        m.box(-31.5, 6.5, z, 31.5, 12, z + 6.5, "umbra_black")
        m.box(-32, 6, z - 1, 32, 8, z, "wood_warm")
        x = -31
        while x < 29:
            w, h = 1.2 + rng.random() * 1.3, 4 + rng.random() * 2
            if rng.random() < 0.9:
                m.box(x, 7.2, z, x + w, 12, z + h, cols[rng.integers(8)])
            x += w + 0.2
    m.box(-2, 5, 26, 2, 8, 29, "lamp_amber")
    return m


def hottub():
    m = model(58, 58, 20)
    drum(m, 0, 0, 0, 13, 26, "wood_warm")
    X, Y, Z = m._grid()
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.g[(m.g > 0) & (r > 25) & (np.abs(((a / TAU * 40) % 1) - 0.5) > 0.42)] = M["wood_warm2"]
    for z in (3, 9):
        drum(m, 0, 0, z, z + 1.5, 26.6, "opt_iron", 25)
    drum(m, 0, 0, 10, 20, 22.5, 0)
    w = finer.noise3(m.g.shape, 9, 5)
    on = (r < 22.5) & (Z > 9.4) & (Z < 10)
    m.g[on] = M["teal2"]
    m.g[on & (w > 0.52)] = M["cyan_dim"]
    m.g[on & (w > 0.63)] = M["helix_white2"]
    drum(m, 0, 0, 12, 14, 26.4, "wood_warm2", 21.5)
    for z in (3, 7):
        m.box(-7, -28.5 + z / 2, 0, 7, -25 + z / 2, z, "wood_warm2")
    m.ellipsoid((21, 12, 15), (2.2, 2.2, 1.4), "brass")
    return m


MODELS = {
    "vx_ss_rock": rock, "vx_ss_rock_v2": lambda: rock(1), "vx_ss_rock_v3": lambda: rock(2),
    "vx_ss_orepile": orepile, "vx_ss_orepile_v2": lambda: orepile(1),
    "vx_ss_topiary": topiary, "vx_ss_topiary_v2": lambda: topiary(1), "vx_ss_books": books, "vx_ss_hottub": hottub,
    "vx_ss_vault": vault, "vx_ss_bullion": bullion, "vx_ss_bullion_v2": lambda: bullion("copper", "brass", 5), "vx_ss_coffer": coffer,
    "vx_ss_fallarch": fallarch, "vx_ss_fallpool": fallpool, **{"vx_ss_fall_%d" % i: (lambda i=i: fall(i)) for i in range(4)},
    "vx_ss_icesaw": icesaw, "vx_ss_icewire": icewire, "vx_ss_iceraw": iceraw, "vx_ss_iceblock": iceblock, "vx_ss_iceblock_v2": lambda: iceblock(1),
    "vx_ss_seam": seam, "vx_ss_seam_v2": lambda: seam(1), "vx_ss_seam_v3": lambda: seam(2),
    "vx_ss_digger": digger, **{"vx_ss_diggerwheel_%d" % i: (lambda i=i: diggerwheel(i)) for i in range(4)},
    "vx_ss_furnace": furnace, "vx_ss_runner": runner, "vx_ss_ladle": ladle, "vx_ss_ingots": ingots, "vx_ss_boiler": boiler, "vx_ss_hearth": hearth, "vx_ss_frame": frame, "vx_ss_frame_v2": lambda: frame(1),
    **{"vx_ss_slag%s_%d" % ("_c" if c else "", k): (lambda k=k, c=c: slag(k % SLAG, k // SLAG, c)) for k in range(SLAG * SLAG) for c in (False, True)},
    **{"vx_ss_vent" + ("_v%d" % (v + 1) if v else ""): (lambda v=v: flamevent(v)) for v in range(3)},
    "vx_ss_printer": printer, "vx_ss_printhead": printhead,
    "vx_ss_resin": resin, "vx_ss_resinbrick": resinbrick, "vx_ss_glass": glass, "vx_ss_glass_v2": lambda: glass(1), "vx_ss_glass_v3": lambda: glass(2), "vx_ss_scanner": scanner,
    "vx_ss_shaftring": shaftring, "vx_ss_headgear": headgear, "vx_ss_cage": cage, "vx_ss_fold_0": fold, "vx_ss_fold_1": lambda: fold(1), "vx_ss_foldstone": foldstone, "vx_ss_foldstone_v2": lambda: foldstone(1),
    "vx_ss_lanegate": lanegate, "vx_ss_lanegate_v2": lambda: lanegate("neon_cyan"), "vx_ss_lanestrip": lanestrip, "vx_ss_lanestrip_v2": lambda: lanestrip("neon_cyan"),
    "vx_ss_tollbooth": tollbooth, "vx_ss_tollbar_0": tollbar, "vx_ss_tollbar_1": lambda: tollbar(1), "vx_ss_heldcargo": heldcargo, "vx_ss_heldcargo_v2": lambda: heldcargo(1),
    "vx_ss_playframe": playframe, "vx_ss_bundles": bundles, "vx_ss_bundles_v2": lambda: bundles(1),
}


def picture(m, k=2):
    """The model as the camera sees it, near enough to judge its shape: top and south faces."""
    col = np.zeros((256, 3))
    for i, (_n, c, *_r) in enumerate(V.MATERIALS[:256]):
        col[i] = [int(c[j:j + 2], 16) for j in (1, 3, 5)]
    sx, sy, sz = m.g.shape
    out = np.full((sy + sz + 2, sx, 3), 46.0)
    g = np.pad(m.g, ((0, 0), (0, 0), (0, 1)))
    for y in range(sy - 1, -1, -1):
        for z in range(sz):
            on = g[:, y, z] > 0
            if not on.any():
                continue
            c = col[g[:, y, z]] * (1.0 if z + 1 >= sz else np.where(g[:, y, z + 1] > 0, 0.72, 1.0)[:, None])
            row = sz + (sy - 1 - y) - z
            out[row][on] = np.minimum(255, c[on])
    im = np.clip(out, 0, 255).astype(np.uint8)
    return im


def main():
    args = sys.argv[1:]
    sheet = args[args.index("--look") + 1] if "--look" in args else None
    want = [a for a in args if not a.startswith("--") and a != sheet]
    pics = []
    for n, f in MODELS.items():
        if want and not any(n.startswith("vx_ss_" + a) for a in want):
            continue
        m = f()
        if sheet:
            pics.append(picture(m))
            continue
        m.extra["true_shade"] = True
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), finer.save(m, n, fast=True))
    if sheet:
        from PIL import Image
        rows, x = [[]], 0
        for p in pics:
            if x + p.shape[1] > 1100:
                rows.append([])
                x = 0
            rows[-1].append(p)
            x += p.shape[1] + 12
        im = Image.new("RGB", (1110, sum(max(p.shape[0] for p in r) + 12 for r in rows)), (46, 46, 46))
        y = 0
        for r in rows:
            x = 0
            for p in r:
                im.paste(Image.fromarray(p), (x, y))
                x += p.shape[1] + 12
            y += max(p.shape[0] for p in r) + 12
        im.save(sheet)
    else:
        V.write_palette()


if __name__ == "__main__":
    main()
