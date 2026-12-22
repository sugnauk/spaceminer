"""Galaxy at Large: WILD DEPTH kit (vx_wd_*). What stands tall on open planet
ground, on top of the outcrops, shelves and gullies the terrain shader cuts:
rock spires and natural arches in every ground style, and the set pieces of
each kind of wild site (raider camps, bunkers, caves, crash sites, ore
fields). Placed by godot/src/planets/wild_depth.gd.

Run from the repo root:
    python3 art/voxel/pipeline/wild_depth.py [names...] [--fast]

x = east, +y voxel = NORTH, z = up; the camera sees top and SOUTH (-y) faces.
Tall models keep one empty layer on top. A map tile is 16 x 16 voxels.

| Model | Size | What |
|---|---|---|
| vx_wd_spire_<style>, _v2 | 30x24x54 | rock stack: stone, sand, ash, snow, moon, glass |
| vx_wd_arch_<style> | 82x24x54 | natural arch, walked under: stone, sand, ash, snow, moon, glass |
| vx_wd_log | 66x18x20 | fallen giant, mossed over |
| vx_wd_ribs | 60x34x36 | ribcage of something very large |
| vx_wd_fumarole | 26x22x18 | vent cone with a hot throat |
| vx_wd_tower | 30x28x72 | raiders' watchtower of scrap and timber |
| vx_wd_tent, _v2 | 40x30x24 | patched canvas shelter |
| vx_wd_fire | 20x18x12 | campfire ring |
| vx_wd_scrapgate | 84x12x52 | scrap arch over the way in |
| vx_wd_wall | 24x12x28 | poured concrete wall section with a firing step |
| vx_wd_guard | 34x30x66 | concrete guard tower |
| vx_wd_bgate | 100x16x50 | bunker gate, walked under |
| vx_wd_bags | 34x14x12 | sandbags |
| vx_wd_mouth | 150x34x66 | the cave's mouth in its cliff |
| vx_wd_mite, _v2 | 22x20x34 | stalagmites, one with glowing caps |
| vx_wd_frame, _v2 | 52x18x46 | a torn hull frame standing in the ground |
| vx_wd_fin | 40x18x60 | tail fin on end |
| vx_wd_rig | 40x34x86 | drill derrick |
| vx_wd_belt | 76x16x34 | conveyor to a spoil heap |
| vx_wd_heap | 40x30x20 | the heap |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from terrain import noise3  # noqa: E402

line3 = KL.line3
vox = K.vox

# strata from the foot up, the cap, what sits on ledges, the odd vein
ROCK = {
    "stone": (("rock3", "rock2", "rock3", "rock1", "rock2"), "ter_grass1", "ter_moss", None),
    "sand": (("rust2", "ter_dirt2", "ochre2", "rust2", "ter_sand"), "ter_sand", "ochre2", None),
    "ash": (("rock4", "ter_basalt", "rock4", "ter_basalt", "rock3"), "ter_dust", "ter_scorch", "ember"),
    "snow": (("rock2", "rock3", "rock_ice", "rock2", "rock_ice"), "white2", "white2", None),
    "moon": (("ter_rego3", "ter_rego1", "ter_basalt", "ter_rego3", "ter_rego1"), "ter_dust", "ter_rego2", None),
    "glass": (("umbra_black2", "corv_navy2", "umbra_black2", "corv_navy", "umbra_black2"), "ter_rego2", "ter_rego3", "umbra_violet"),
}


def grids(m):
    x = np.arange(m.sx)[:, None, None] - m.sx / 2 + 0.5
    y = np.arange(m.sy)[None, :, None] - m.sy / 2 + 0.5
    z = np.arange(m.sz)[None, None, :] + 0.5
    return np.broadcast_arrays(x, y, z)


def dress(m, solid, style, seed):
    """Fill a rock: bands of strata that dip a little, ledges and the cap in
    the ground's own cover, a vein here and there."""
    bands, cap, ledge, vein = ROCK[style]
    x, y, z = grids(m)
    n = noise3(m.g.shape, 7.0, seed + 5)
    s = np.floor((z + x * 0.14 + (n - 0.5) * 5) / 4.6).astype(int) % len(bands)
    for i, b in enumerate(bands):
        m.fill(solid & (s == i), b)
    if vein:
        v = np.abs(noise3(m.g.shape, 9.0, seed + 9) - 0.5) < 0.022
        m.fill(solid & v & (z > 3), vein)
    up = solid & ~np.concatenate([solid[:, :, 1:], np.zeros_like(solid[:, :, :1])], axis=2)
    n2 = noise3(m.g.shape, 4.0, seed + 13)
    m.fill(up & (n2 > 0.38), ledge)
    topz = np.where(solid, z, 0).max(axis=2, keepdims=True)
    m.fill(up & (z >= topz - 0.1) & (n2 > 0.2) & (z > 8), cap)
    return m


def spire(style, v):
    m = V.Model(30, 24, 54)
    x, y, z = grids(m)
    rnd = random.Random(sum(map(ord, style)) * 7 + v)
    n = noise3(m.g.shape, 6.0, 40 + v)
    solid = np.zeros(m.g.shape, bool)
    if style in ("glass", "snow"):               # leaning shards out of a low foot
        for k in range(6 if style == "glass" else 5):
            a = k * 2.4 + v
            bx, by = math.cos(a) * 5.5 * (k > 0), math.sin(a) * 3.6 * (k > 0)
            h = (50 if k == 0 else rnd.uniform(18, 36)) - v * 6
            lx, ly = bx * 0.09, by * 0.05
            r = (5.4 if k == 0 else rnd.uniform(2.6, 4.0)) * np.clip((h - z) / (h * 0.55), 0, 1)
            dx, dy = x - bx - lx * z, y - by - ly * z
            solid |= (np.maximum(np.abs(dx) * 0.9 + np.abs(dy) * 0.6, np.abs(dy) * 1.1) < r) & (z < h)
        solid |= (x / 12) ** 2 + (y / 9) ** 2 + (z / (6 + n * 4)) ** 2 < 1
    elif style == "ash":                         # basalt columns, broken off at steps
        for i in range(-3, 4):
            for j in range(-2, 3):
                cx, cy = i * 4 + (j % 2) * 2, j * 3.6
                d = math.hypot(cx / 13, cy / 10)
                if d > 1:
                    continue
                h = int((1 - d) * 46 + rnd.uniform(-5, 6)) - v * 8
                if h > 2:
                    solid |= (np.maximum(np.abs(x - cx), np.abs(y - cy) * 1.1) < 1.95) & (z < h)
    else:                                        # a stack, pinched and shelved by the weather
        H = 50 - v * 14
        prof = 12.5 - 6.0 * (z / H) + 2.2 * np.sin(z * 0.42 + v * 2) + 2.6 * ((z / H) > 0.74)
        ox = (z / H) * (2.5 if v else -2.0)
        d = np.sqrt((x - ox) ** 2 + (y * 1.25) ** 2) + (n - 0.5) * 6.5
        solid = (d < prof) & (z < H + (n - 0.5) * 7)
        if v:
            solid |= (np.sqrt((x + 8) ** 2 + (y * 1.2) ** 2) + (n - 0.5) * 5 < 6.0 - z * 0.12) & (z < 21)
    solid[:, :, -1] = False
    return dress(m, solid, style, 60 + v)


def arch(style):
    m = V.Model(82, 24, 54)
    x, y, z = grids(m)
    n = noise3(m.g.shape, 7.0, sum(map(ord, style)))
    r = np.sqrt((x / 1.0) ** 2 + (z * 0.86) ** 2)
    thick = 6.0 + 3.5 * np.abs(x) / 36 + (n - 0.5) * 6
    solid = (np.abs(r - 31.0) < thick) & (np.abs(y) < 7.5 + (n - 0.5) * 6 + np.abs(x) * 0.06)
    # a boulder has come down off it
    solid |= ((x - 31) / 9) ** 2 + ((y + 4) / 7) ** 2 + (z / 9) ** 2 < 1 + (n - 0.5)
    solid[:, :, -1] = False
    return dress(m, solid, style, 80)


def log():
    m = V.Model(66, 18, 20)
    x, y, z = grids(m)
    n = noise3(m.g.shape, 5.0, 3)
    d = np.sqrt((y - 1) ** 2 + (z - 7) ** 2) + (n - 0.5) * 2.5
    body = (d < 7.2) & (x > -30) & (x < 25 + n * 8)
    m.fill(body, "bark")
    m.fill(body & (np.sin(np.arctan2(z - 7, y - 1) * 9 + n * 4) > 0.3), "bark2")
    m.fill(body & (d < 4.4) & (x < -24), "empty")
    m.fill(body & (np.abs(x + 29) < 1.2) & (d >= 4.4), "wood_warm")
    m.fill(body & (z > 10) & (n > 0.42), "ter_moss")
    m.fill(body & (z > 12) & (n > 0.55), "leaf2")
    for k in range(5):
        a = -0.6 + k * 0.35
        line3(m, (28, 1, 7), (32, 1 + 7 * math.sin(a * 3), 7 + 9 * math.cos(a * 2)), "bark2", r=1.0)
    rnd = random.Random(8)
    for _ in range(12):                          # fungus along the shaded side
        fx = rnd.randint(-22, 20)
        m.box(fx, -8, rnd.randint(3, 8), fx + 3, -5, 9, "fabric_oat", only_empty=True)
    return m


def ribs():
    m = V.Model(60, 34, 36)
    m.fill(np.zeros_like(m.g, bool), "ivory")
    for i in range(6):
        x = -25 + i * 9
        h = (24, 31, 33, 30, 25, 17)[i]
        w = (10, 13, 14.5, 13, 11, 8)[i]
        for s in (-1, 1):
            p = None
            for k in range(13):
                a = k / 12 * 1.35
                q = (x + k * 0.35, s * w * math.sin(a * 1.25) + 0, h - h * (1 - math.cos(a * 1.16)) - 1)
                if s < 0 and i in (1, 4) and k > 7:
                    break                        # snapped off
                if p:
                    line3(m, p, q, "ivory2" if k % 3 else "atlas_cream2", r=1.2 - k * 0.03)
                p = q
        m.ellipsoid((x, 0, h - 1), (3.6, 3.0, 2.2), "ivory2")
        m.box(x - 0.5, -0.5, h, x + 1, 0.5, h + 2, "atlas_cream2")
        if i:
            line3(m, (x - 9, 0, (24, 31, 33, 30, 25, 17)[i - 1] - 1), (x, 0, h - 1), "atlas_cream2", r=1.2)
    return KR.finish(m, seed=4, dapple=0.2, light=0.3)


def fumarole():
    m = V.Model(26, 22, 18)
    x, y, z = grids(m)
    n = noise3(m.g.shape, 5.0, 9)
    d = np.sqrt(x ** 2 + (y * 1.15) ** 2) + (n - 0.5) * 4
    cone = (d < 12 - z * 0.45) & (z < 15)
    m.fill(cone, "ter_basalt")
    m.fill(cone & (n > 0.55), "rock4")
    m.fill(cone & (z > 10), "ter_scorch")
    m.fill(cone & (n < 0.32), "ochre2")          # sulphur
    hole = np.sqrt(x ** 2 + y ** 2) < 3.4
    m.carve(hole & (z > 7))
    m.fill(hole & (z > 6) & (z < 7), "ember")
    return m


# ================================================================ the camp


def tower():
    m = V.Model(30, 28, 72)
    for x in (-11, 9):
        for y in (-9, 8):
            line3(m, (x * 1.15, y * 1.15, 0), (x * 0.86, y * 0.86, 42), "wood_warm2" if x < 0 else "rusty", r=1.1)
    for k, z in enumerate((4, 16, 28)):
        for y in (-9.6, 8.6):
            s = 1 if k % 2 else -1
            line3(m, (-11 * s, y, z), (11 * s, y, z + 11), "steel2")
        m.box(-12, -10, z, 12, -9, z + 1, "rusty")
    m.box(-13, -12, 41, 13, 11, 44, "bark2")
    m.paint_top(K.rect_mask(m, -13, -12, 13, 11), "wood_warm2")
    for x in range(-12, 13, 4):
        m.box(x, -12, 43, x + 0.9, 11, 44, "bark")
    plates = ("rusty", "olive2", "gunmetal", "rust2", "opt_iron", "rusty")
    for i, x in enumerate(range(-13, 11, 4)):    # a breastwork of plates, no two the same
        m.box(x, -13, 42, x + 4, -11, 50 + (i * 5) % 4, plates[i])
    for x in (-13, 11):
        m.box(x, -11, 43, x + 2, 10, 50, "rust2")
    for x in (-12, 10):
        for y in (-10, 8):
            m.box(x, y, 44, x + 2, y + 2, 63, "wood_warm2")
    for i in range(8):                           # patched roof, sloping to the south
        m.box(-15, -13 + i * 3, 60 + i, 15, -10 + i * 3, 62 + i, "rusty" if i % 3 else "fabric_rust")
    m.box(-3, -14, 45, 3, -12, 49, "gunmetal")   # the searchlight
    m.box(-2, -14, 46, 2, -13, 48, "lamp_amber")
    for z in range(1, 42, 3):                    # ladder
        m.box(3, -11, z, 8, -10, z + 1, "steel2")
    m.box(-9, -13, 34, -3, -12, 43, "banner")
    m.box(-8, -13, 37, -4, -12, 40, "green_glow_dim")
    return KR.finish(m, seed=14, dapple=0.16, light=0.35)


def tent(v):
    m = V.Model(40, 30, 24)
    cloth = ("fabric_rust", "rust2") if v == 0 else ("olive2", "olive")
    for i in range(12):
        z = 21 - i * 1.7
        for s in (-1, 1):
            y0 = s * i * 1.15
            m.box(-17, y0 - 1, z - 2, 17, y0 + 1, z, cloth[0])
            if i in (3, 4, 5):
                m.box(-9 + i, y0 - 1, z - 1, -1 + i, y0 + 1, z, cloth[1])
    for x in (-17, 16):
        line3(m, (x, 0, 0), (x, 0, 22), "wood_warm2", r=0.8)
    m.box(-17, -11, 0, 17, 11, 1, "ter_dirt2")
    m.box(5, -13, 0, 15, -9, 6, "olive2")        # what they've stacked outside
    m.box(6, -13, 6, 12, -9, 10, "rusty")
    m.box(-15, -13, 0, -9, -10, 4, "fabric_oat")
    m.box(-4, -13, 0, 4, -8, 13, "dark")         # the flap, tied back
    m.box(-5, -14, 0, -3, -11, 13, cloth[1])
    vox(m, 0, -13.5, 11, "lamp_amber")
    return KR.finish(m, seed=v + 2, dapple=0.2, light=0.35)


def fire():
    m = V.Model(20, 18, 12)
    K_ = 11
    for k in range(K_):
        a = k / K_ * math.tau
        m.ellipsoid((8 * math.cos(a), 7 * math.sin(a), 1), (2.0, 1.8, 2.4), ("rock2", "rock3", "rock4")[k % 3])
    m.cylinder((0, 0, 0), 5.5, 1, "z", "soot")
    for k in range(5):
        a = k * 1.3
        line3(m, (5 * math.cos(a), 5 * math.sin(a), 1), (-math.cos(a), -math.sin(a), 6), "bark2", r=0.7)
    m.ellipsoid((0, 0, 2), (3.4, 3.2, 2.2), "ember")
    m.ellipsoid((0, 0, 5), (1.8, 1.7, 4.0), "fire_orange")
    m.ellipsoid((0, 0, 4), (1.0, 1.0, 3.6), "fire_yellow")
    return m


def scrapgate():
    m = V.Model(84, 12, 52)
    for s in (-1, 1):
        x = 36 * s
        m.box(x - 5, -5, 0, x + 5, 5, 6, "rust2")
        m.box(x - 3, -3, 6, x + 3, 3, 46, "opt_iron")
        for z, w, mat in ((9, 5, "rusty"), (17, 4, "olive2"), (26, 5, "gunmetal"), (35, 4, "rusty")):
            m.box(x - w, -5, z, x + w, -3, z + 6, mat)
        line3(m, (x - 4 * s, 0, 28), (x - 15 * s, 0, 41), "steel2", r=1.0)
        m.box(x - 1, -5, 46, x + 1, -3, 51, "ivory2")
    for i, x in enumerate(range(-40, 40, 8)):
        dz = (i * 7) % 3
        m.box(x, -3, 39 + dz, x + 8, 2, 45 + dz, ("rusty", "gunmetal2", "rust2", "olive2")[i % 4])
    for x in (-22, 0, 22):                       # rag banners and lamps
        m.box(x - 4, -4, 27 + abs(x) // 11, x + 4, -3, 40, "banner" if x else "fabric_rust")
        m.box(x - 2, -5, 33, x + 2, -4, 36, "green_glow_dim")
    for x in (-11, 11):
        line3(m, (x, -4, 34), (x, -4, 40), "steel2")
        m.box(x - 1, -5, 31, x + 2, -3, 34, "lamp_amber")
    return KR.finish(m, seed=23, dapple=0.16, light=0.35)


# ============================================================== the bunker


def wall():
    m = V.Model(24, 12, 28)
    m.box(-12, -5, 0, 12, 5, 5, "ter_conc2")
    m.box(-12, -3, 5, 12, 3, 24, "ter_conc")
    m.box(-12, 1, 5, 12, 5, 11, "ter_conc2")     # firing step behind
    for x in (-12, 11):
        m.box(x, -4, 0, x + 1, 4, 25, "ter_conc2")
    m.box(-12, -4, 22, 12, 4, 25, "ter_conc2")
    m.box(-5, -4, 14, 5, -2, 17, "dark")
    m.box(-6, -4, 17, 6, -3, 18, "ter_conc2")
    m.paint_top(K.rect_mask(m, -9, -3, 9, 3), "ter_conc")
    for x in range(-9, 11, 6):
        line3(m, (x, 0, 25), (x, 0, 27), "steel2")
    n = noise3(m.g.shape, 4.0, 5)
    m.fill((m.g == V.M["ter_conc"]) & (n > 0.66), "grime")
    m.fill((m.g == V.M["ter_conc"]) & (n < 0.24), "ter_conc2")
    return m


def guard():
    m = V.Model(34, 30, 66)
    KI.round_box(m, -13, -11, 0, 13, 11, 6, "ter_conc2", r=2)
    KI.round_box(m, -10, -8, 6, 10, 8, 44, "ter_conc", r=2)
    for z in (16, 28, 40):
        m.box(-11, -9, z, 11, 9, z + 1, "ter_conc2")
    m.box(-4, -9, 6, 4, -7, 18, "gunmetal")
    m.box(-3, -9, 7, 3, -8, 17, "dark")
    vox(m, 4.5, -8.5, 14, "lamp_red")
    KI.round_box(m, -15, -13, 44, 15, 13, 48, "ter_conc2", r=2)
    KI.round_box(m, -13, -11, 48, 13, 11, 58, "gunmetal2", r=2)
    KI.face_cells(m, -11, 11, 51, 55, "window_dim", j=0)
    for x in (-12, -5, 4, 11):
        m.box(x, -12, 48, x + 1, -10, 58, "gunmetal")
    KI.round_box(m, -15, -13, 58, 15, 13, 61, "ter_conc2", r=2)
    m.box(-6, -15, 58, 6, -12, 62, "gunmetal")
    KI.face_cells(m, -5, 5, 59, 61, "lamp_amber")
    line3(m, (9, 6, 61), (9, 6, 65), "steel")
    K.hazard(m, K.ring_of_rect(m, -11, -9, 11, 9))
    n = noise3(m.g.shape, 5.0, 7)
    m.fill((m.g == V.M["ter_conc"]) & (n > 0.64), "grime")
    return m


def bgate():
    m = V.Model(100, 16, 50)
    for s in (-1, 1):
        x = 42 * s
        KI.round_box(m, x - 8, -8, 0, x + 8, 8, 42, "ter_conc", r=2)
        m.box(x - 8, -8, 0, x + 8, 8, 5, "ter_conc2")
        m.box(x - 5, -8, 10, x + 5, -7, 34, "ter_conc2")
        m.box(x - 2, -8, 12, x + 2, -7, 32, "lamp_red_dim")
    m.box(-50, -6, 38, 50, 6, 47, "gunmetal2")
    m.box(-50, -7, 40, 50, -5, 45, "gunmetal")
    for x in range(-34, 34, 8):
        m.box(x, -8, 41, x + 4, -6, 44, "hazard")
        m.box(x + 4, -8, 41, x + 8, -6, 44, "hazard_k")
    m.box(-34, -2, 32, 34, 2, 38, "steel2")      # the door, drawn up
    for x in range(-34, 34, 5):
        m.box(x, -3, 30, x + 2, 1, 38, "gunmetal")
    for x in (-24, 24):
        m.box(x - 3, -7, 34, x + 3, -3, 38, "gunmetal")
        m.box(x - 2, -8, 35, x + 2, -7, 37, "lamp_amber")
    n = noise3(m.g.shape, 5.0, 8)
    m.fill((m.g == V.M["ter_conc"]) & (n > 0.64), "grime")
    return m


def bags():
    m = V.Model(34, 14, 12)
    rnd = random.Random(4)
    for row in range(4):
        for i in range(6 - row % 2):
            x = -13 + i * 5.2 + (row % 2) * 2.6
            m.ellipsoid((x, (row % 2) * 0.8 - 0.4, 1.5 + row * 2.5), (3.1, 4.6 - row * 0.5, 1.8), rnd.choice(("fabric_oat2", "ter_sand", "fabric_oat")))
    return KR.finish(m, seed=6, dapple=0.25, light=0.4)


# ================================================================ the cave


def mouth():
    m = V.Model(150, 34, 66)
    x, y, z = grids(m)
    n = noise3(m.g.shape, 9.0, 71)
    n4 = noise3(m.g.shape, 4.0, 72)
    top = 60 * np.sqrt(np.clip(1 - (x / 74) ** 2, 0, 1)) + (n - 0.5) * 16
    front = -15 + 13 * np.clip(z / 60, 0, 1) + np.abs(x) * 0.09 + (n - 0.5) * 10
    solid = (z < top) & (y > front) & (y < 16)
    # the way in: a low broad opening that runs back into the dark
    hole = (x / 33) ** 2 + (z / 33) ** 2 + (n4 - 0.5) * 0.55 < 1
    solid &= ~(hole & (y < 13))
    solid[:, :, -1] = False
    back = hole & (y >= 11) & (y < 14)
    bands = ("rock3", "rock4", "rock2", "rock3", "rock4")
    s = np.floor((z + x * 0.1 + (n - 0.5) * 9) / 5.5).astype(int) % 5
    for i, b in enumerate(bands):
        m.fill(solid & (s == i), b)
    m.fill(back, "dark")
    up = solid & ~np.concatenate([solid[:, :, 1:], np.zeros_like(solid[:, :, :1])], axis=2)
    m.fill(up & (n4 > 0.42), "ter_gravel")
    rnd = random.Random(3)
    for _ in range(13):                          # teeth hanging from the lip
        hx = rnd.uniform(-25, 25)
        hz = 33 * math.sqrt(max(0, 1 - (hx / 33) ** 2)) + 2
        ln = rnd.uniform(5, 13)
        for k in range(int(ln)):
            r = 1.9 * (1 - k / ln)
            m.box(hx - r, -6 - r, hz - k - 1, hx + r + 0.6, -6 + r + 0.6, hz - k, "rock3" if k % 3 else "rock2")
    for gx, gy, gz in ((-20, 9, 9), (-8, 10, 20), (11, 10, 14), (22, 8, 7), (3, 10, 27)):
        m.ellipsoid((gx, gy, gz), (1.6, 2.5, 1.8), "teal_glow_dim")
    for px in (-30, 29):                         # someone has shored it up
        m.box(px, -8, 0, px + 3, -5, 25, "wood_warm2")
    m.box(-32, -8, 25, 34, -5, 28, "bark2")
    m.box(-15, -9, 20, -13, -7, 25, "lamp_amber")
    m.box(15, -9, 20, 17, -7, 25, "lamp_amber")
    return m


def mite(v):
    m = V.Model(22, 20, 34)
    rnd = random.Random(30 + v)
    n = noise3(m.g.shape, 3.5, v + 50)
    x, y, z = grids(m)
    for k in range(6):
        a = k * 2.2 + v
        cx, cy = math.cos(a) * 6 * (k > 0), math.sin(a) * 5 * (k > 0)
        h = 31 if k == 0 else rnd.uniform(9, 20)
        r = (4.6 if k == 0 else 3.2) * np.clip(1 - z / h, 0, 1) ** 0.75
        one = np.sqrt((x - cx) ** 2 + (y - cy) ** 2) + (n - 0.5) * 1.6 < r
        m.fill(one, "rock3")
        m.fill(one & (np.floor(z / 3 + n * 2) % 3 == 0), "rock2")
        m.fill(one & (n > 0.62), "rock4")
        if v:
            m.fill(one & (z > h * 0.72), "teal_glow_dim")
    return m


# =============================================================== the crash


def frame(v):
    m = V.Model(52, 18, 46)
    top = 41 if v == 0 else 31
    for y, mat in ((-5, "gunmetal2"), (5, "gunmetal")):
        p = None
        for k in range(17):
            a = math.pi * k / 16
            if v and k > 11:
                break
            q = (-22 * math.cos(a), y + (k * 0.12 if v else 0), top * math.sin(a) ** 0.8)
            if p:
                line3(m, p, q, mat, r=1.5)
            p = q
    for k in range(1, 16 if not v else 11, 2):   # stringers, and plating that held on
        a = math.pi * k / 16
        x, z = -22 * math.cos(a), top * math.sin(a) ** 0.8
        line3(m, (x, -7, z), (x, 7, z), "steel2", r=0.8)
    for a0, mat in ((0.35, "white2"), (0.62, "orange2"), (2.5, "white2")):
        if v and a0 > 2:
            continue
        for k in range(8):
            a = a0 + k * 0.035
            x, z = -23.4 * math.cos(a), (top + 1.5) * math.sin(a) ** 0.8
            m.box(x - 1, -6 + k % 3, z - 2, x + 1.5, 6 - k % 4, z + 2, mat if k % 5 else "soot")
    for x in (-14, 6):                           # hanging cable
        line3(m, (x, -4, top * 0.86), (x + 3, -5, top * 0.45), "copper")
    vox(m, 9.5, -5.5, int(top * 0.45), "ember")
    n = noise3(m.g.shape, 5, 4 + v)
    m.fill((m.g != 0) & (n > 0.66), "soot")
    m.fill((m.g == 0) & (grids(m)[2] < 4 * n) & (np.abs(np.abs(grids(m)[0]) - 21) < 6), "ter_dirt2")
    return m


def fin():
    m = V.Model(40, 18, 60)
    x, y, z = grids(m)
    n = noise3(m.g.shape, 6, 12)
    lean = z * 0.18
    face = (x > -15 + z * 0.33) & (x < 13 + z * 0.02 - (z > 40) * (z - 40) * 0.3) & (z < 57)
    slab = face & (np.abs(y - 3 + lean * 0.6) < 1.9)
    m.fill(slab, "white2")
    m.fill(slab & (np.floor(z / 9) % 2 == 0) & (np.abs((x + z) % 11) < 1), "steel2")
    m.fill(slab & (z > 38) & (z < 49), "orange2")
    m.fill(slab & (x < -12.5 + z * 0.33), "gunmetal")
    m.fill(slab & (n > 0.63), "soot")
    m.carve(slab & (n < 0.2) & (z < 34))
    m.box(-17, -6, 0, 15, 8, 6, "gunmetal2")
    m.fill((m.g == 0) & ((x / 19) ** 2 + (y / 9) ** 2 + (z / (5 + 5 * n)) ** 2 < 1), "ter_dirt2")
    vox(m, 3, -8, 56, "lamp_red")
    return m


# =============================================================== the field


def rig():
    m = V.Model(40, 34, 86)
    KI.round_box(m, -18, -15, 0, 18, 15, 4, "gunmetal2", r=2)
    K.hazard(m, K.ring_of_rect(m, -17, -14, 17, 14))
    for x in (-13, 12):
        for y in (-10, 10):
            line3(m, (x, y, 4), (x * 0.24, y * 0.24, 72), "opt_yellow2", r=1.0)
    for k in range(6):
        z = 6 + k * 11
        f0, f1 = 1 - z / 90, 1 - (z + 11) / 90
        for y in (-10, 10):
            s = 1 if k % 2 else -1
            line3(m, (-13 * f0 * s, y * f0, z), (13 * f1 * s, y * f1, z + 11), "steel2")
        m.box(-13 * f0, -10 * f0 - 1, z, 13 * f0, -10 * f0 + 0.5, z + 1.2, "opt_iron")
    m.box(-5, -5, 70, 5, 5, 76, "gunmetal")
    m.cylinder((0, 0, 4), 1.6, 68, "z", "steel")
    m.cylinder((0, 0, 32), 4.0, 10, "z", "opt_yellow2")
    KI.round_box(m, -5, -5, 24, 5, 5, 32, "gunmetal2", r=1)
    m.cylinder((0, 0, 4), 4.5, 5, "z", "opt_iron")
    m.box(-18, -14, 4, -9, -6, 15, "opt_yellow2")
    m.box(-17, -15, 8, -10, -14, 13, "window_dim")
    m.cylinder((13, 5, 4), 4, 12, "z", "rusty")
    m.box(-3, -6, 71, 3, -5, 74, "lamp_amber")
    line3(m, (0, 0, 76), (0, 0, 83), "steel")
    vox(m, 0.5, 0.5, 83, "lamp_red")
    return KR.finish(m, seed=3, dapple=0.14, light=0.35)


def belt():
    m = V.Model(76, 16, 34)
    for y in (-5, 4):
        line3(m, (-35, y, 6), (34, y, 28), "opt_yellow2", r=0.9)
    for k in range(70):
        x = -35 + k
        z = 6 + 22 * k / 69
        m.box(x, -4, z, x + 1, 4, z + 1, "dark" if k % 6 else "gunmetal")
        if (k * 7) % 11 < 5:
            m.box(x, -2 + k % 3, z + 1, x + 1, 1 + k % 3, z + 2 + k % 2, ("rock2", "rock3", "ochre2")[k % 3])
    for x in (-24, -2, 20):
        zt = 6 + 22 * (x + 35) / 69
        for y in (-5, 4):
            line3(m, (x - 3, y, 0), (x, y, zt), "steel2")
            line3(m, (x + 3, y, 0), (x, y, zt), "steel2")
    m.box(-38, -7, 0, -26, 7, 10, "opt_iron")
    m.box(-37, -6, 10, -27, 6, 13, "rusty")
    m.carve(K.rect_mask(m, -35, -4, -29, 4)[:, :, None] & (grids(m)[2] > 9))
    vox(m, 33.5, -6, 30, "lamp_amber")
    return KR.finish(m, seed=9, dapple=0.14, light=0.35)


def heap():
    m = V.Model(40, 30, 20)
    x, y, z = grids(m)
    n = noise3(m.g.shape, 3.2, 15)
    d = np.sqrt((x / 19) ** 2 + (y / 14) ** 2)
    solid = z < 18 * (1 - d) + (n - 0.5) * 4
    m.fill(solid, "rock3")
    m.fill(solid & (n > 0.56), "rock2")
    m.fill(solid & (n < 0.36), "ter_dirt2")
    return m


MODELS = {"vx_wd_log": log, "vx_wd_ribs": ribs, "vx_wd_fumarole": fumarole, "vx_wd_tower": tower, "vx_wd_fire": fire,
          "vx_wd_scrapgate": scrapgate, "vx_wd_wall": wall, "vx_wd_guard": guard, "vx_wd_bgate": bgate, "vx_wd_bags": bags,
          "vx_wd_mouth": mouth, "vx_wd_fin": fin, "vx_wd_rig": rig, "vx_wd_belt": belt, "vx_wd_heap": heap}
for _s in ROCK:
    MODELS["vx_wd_arch_" + _s] = lambda s=_s: arch(s)
    for _v in range(2):
        MODELS["vx_wd_spire_" + _s + ("_v2" if _v else "")] = lambda s=_s, v=_v: spire(s, v)
for _n, _f in (("tent", tent), ("mite", mite), ("frame", frame)):
    for _v in range(2):
        MODELS["vx_wd_" + _n + ("_v2" if _v else "")] = lambda f=_f, v=_v: f(v)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_wd_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
