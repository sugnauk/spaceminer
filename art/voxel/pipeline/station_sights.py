"""Interstellar Contractor: the SIGHTS beside the tube of the medium stations,
in half-size blocks (stations/tube_sights.gd lays them out), a few pieces each
station has and no other: Highbank's strongrooms, Aurora's falls of light,
Glacier's ice works, the Cut at Ember.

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
