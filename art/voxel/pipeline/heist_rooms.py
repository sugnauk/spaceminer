"""The two big robberies (godot/src/stations/drug_vault.gd, burn_room.gd): the
Lantern Syndicate's packing floor and cold vault, and the customs burn room.
Run from the repo root, then a Godot import:

    python3 art/voxel/pipeline/heist_rooms.py [names or name starts]

The goods are packed as drug_packs.py has them: white bricks taped blue, olive
tins, moss on cut plate. South is -y.

| model | what |
|---|---|
| vx_hr_salt_1..3, vx_hr_tins_1..3, vx_hr_moss_1..3 | a pallet of each, low to high |
| vx_hr_pallet | an empty one |
| vx_hr_one_salt, vx_hr_one_tins, vx_hr_one_moss | one package, on the belt |
| vx_hr_table_salt, vx_hr_table_tins, vx_hr_table_moss | a packing table |
| vx_hr_cold_0..1, vx_hr_cold_open_0..1 | the cold door, shut and slid back |
| vx_hr_cooler | a cooling unit, high on the vault's wall |
| vx_hr_lantern | an amber lantern on its chain |
| vx_hr_furnace_0..3 | the furnace, its mouth open to the room |
| vx_hr_fire_0..2 | what burns in it |
| vx_hr_belt, vx_hr_belt_end | a tile of the belt that feeds it |
| vx_hr_lever, vx_hr_lever_off | the belt's control stand |
| vx_hr_ash | a skip of ash |
| vx_hr_wine, vx_hr_steel, vx_hr_navy (_low) | walls |
| vx_hr_top | what is over them |
| vx_hr_pack_0..1, vx_hr_frost_0..1, vx_hr_soot_0..1 | floors |
| vx_hr_rime_0..2, vx_hr_burnt_0..2 | frost and soot lying over them |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from festivals import grid, new, strips  # noqa: E402
from thessil_things import ball  # noqa: E402

TAU = math.tau


def pack(m, kind, x, y, z, r):
    """One package, 6.4 x 5.4 x 3.4, its corner at x y z."""
    if kind == "salt":
        m.box(x, y, z, x + 6, y + 5, z + 3, "helix_white2" if r.random() < 0.7 else "white")
        m.box(x + 2.5, y, z, x + 3.5, y + 5, z + 3, "blue2")
        m.box(x, y + 2, z + 2.5, x + 6, y + 3, z + 3, "blue2")
    elif kind == "tins":
        m.box(x, y, z, x + 6, y + 5, z + 3, "olive" if r.random() < 0.7 else "olive2")
        m.box(x, y, z + 2.5, x + 6, y + 5, z + 3, "olive2")
        m.box(x + 1.5, y, z + 0.5, x + 4.5, y + 0.5, z + 2, "fire_orange")
    else:
        m.box(x, y, z, x + 6, y + 5, z + 1, "steel2" if r.random() < 0.6 else "rust")
        for i in range(6):
            for j in range(5):
                h = r.choice((0.5, 1, 1.5, 2))
                m.box(x + i, y + j, z + 1, x + i + 1, y + j + 1, z + 1 + h, r.choice(("leaf2", "leaf2", "pine1", "leaf3")))


def pallet(kind, layers):
    m = new(34, 26, 36)
    for y in (-9, -1, 7):
        m.box(-14, y, 0, 14, y + 2, 2, "bark2")
    for i in range(7):
        m.box(-14 + i * 4, -10, 2, -10.5 + i * 4, 10, 3, "wood_warm2")
    r = random.Random(len(kind) * 7 + layers)
    for k in range(layers):
        for i in range(4):
            for j in range(3):
                if k == layers - 1 and layers > 1 and r.random() < 0.25:
                    continue
                pack(m, kind, -13 + i * 6.5 + r.uniform(-0.3, 0.3), -8.5 + j * 5.7, 3 + k * 3, r)
    return m


def one(kind):
    m = new(10, 8, 8)
    pack(m, kind, -3, -2.5, 0, random.Random(3))
    return m


def table(kind):
    """What a packer has in front of them: the heap, the scale, and what is done."""
    m = new(52, 24, 30)
    for sx in (-23, 21.5):
        for sy in (-9, 7.5):
            m.box(sx, sy, 0, sx + 1.5, sy + 1.5, 10, "gunmetal")
    m.box(-22, -8, 3, 22, 8, 4, "gunmetal2")
    m.box(-24, -10, 10, 24, 10, 11, "steel2")
    m.box(-24, -10, 11, 24, 10, 11.5, "steel")
    r = random.Random(len(kind))
    for i in range(3):
        for k in range(3 - i):
            pack(m, kind, -23 + i * 6.6 + k * 1.2, 1, 11.5 + k * 3, r)
    x, y, z = grid(m)
    if kind == "salt":
        n = np.random.default_rng(4).random(m.g.shape)
        m.fill((np.hypot(x - 1, y + 0.5) < 7.5 - (z - 11.5) * 1.3) & (z > 11.5) & (z < 17), "white")
        m.fill((np.hypot(x - 1, y + 0.5) < 7.5 - (z - 11.5) * 1.3) & (z > 11.5) & (z < 17) & (n < 0.2), "helix_white")
        m.box(-18, -7, 11.5, -10, -4, 12, "blue2")
    elif kind == "tins":
        for i in range(7):
            for j in range(3):
                a, b = -5 + i * 2.2, -5 + j * 2.6
                m.box(a, b, 11.5, a + 1, b + 1, 15, "fire_orange")
                m.box(a, b, 15, a + 1, b + 1, 15.5, "atlas_cream")
    else:
        for i in range(70):
            a, b = r.uniform(-6, 8), r.uniform(-6, 5)
            m.box(a, b, 11.5, a + 1.5, b + 1.5, 11.5 + r.choice((1, 1.5, 2.5)), r.choice(("leaf2", "pine1", "leaf3")))
    m.box(12, -6, 11.5, 21, 3, 13, "gunmetal")
    m.box(12.5, -5.5, 13, 20.5, 2.5, 13.5, "steel")
    m.box(13.5, -6.5, 11.5, 19.5, -6, 13, "umbra_black")
    m.box(14, -7, 12, 17.5, -6.5, 12.5, "lamp_green")
    pack(m, kind, 13.5, -4, 13.5, r)
    for i in range(3):                                       # crates on the shelf under it
        m.box(-20 + i * 14, -6, 4, -9 + i * 14, 5, 8, "bark2" if i % 2 else "wood_warm2")
    return m


COLD_W = 64


def cold_door(is_open):
    """Four tiles of insulated steel on a rail. It slides to the east."""
    m = new(COLD_W + 16, 16, 46)
    x, y, z = grid(m)
    m.box(-36, -1, 0, 36, 7, 42, "steel2")
    m.box(-36, -2, 38, 36, 7, 42, "gunmetal2")
    m.box(-36, -2, 0, -32, 7, 40, "gunmetal2")
    m.box(32, -2, 0, 36, 7, 40, "gunmetal2")
    m.fill((np.abs(x) > 32) & (np.abs(x) < 36) & (y < -1.4) & (y > -2.1) & ((x + z) % 8 < 4) & (z < 20), "hazard")
    m.fill((np.abs(x) < 32) & (y > -1.6) & (z < 38), "empty")
    m.fill((np.abs(x) < 32) & (y > -1.6) & (y < 7) & (z < 0.8), "gunmetal")
    m.box(-35, -4, 39, 35, -2, 41, "umbra_black")
    x0 = 20.0 if is_open else -31.0
    if is_open:
        m.fill((x > 20) & (x < 32) & (y > 1) & (y < 5) & (z < 38), "steel")
        m.fill((x > 20) & (x < 21.5) & (y > 0.6) & (y < 5.4) & (z < 38), "umbra_black")
        n = np.random.default_rng(2).random(m.g.shape)
        m.fill((np.abs(x) < 32) & (y > -1.6) & (y < 7) & (z > 0.8) & (z < 1.4) & (n < 0.35), "helix_white2")
    else:
        m.fill((np.abs(x) < 32) & (y > 1) & (y < 5) & (z < 38), "steel")
        for q in range(-31, 31, 15):
            m.box(q + 1, 0.5, 3, q + 14, 1, 17, "steel2")
            m.box(q + 1, 0.5, 20, q + 14, 1, 35, "steel2")
        m.box(-0.7, 0, 0, 0.7, 1, 38, "umbra_black")
        n = np.random.default_rng(3).random(m.g.shape)
        m.fill((np.abs(x) < 32) & (y > 0.4) & (y < 1.1) & (z < 7) & (n < 0.5 - z * 0.06), "helix_white2")
        for q in (-9, 9):                                    # two wheels, one for each leaf
            d = np.hypot(x - q, z - 19)
            m.fill((d < 5) & (d > 3.8) & (y > -1.6) & (y < -0.5), "brass")
            for i in range(3):
                a = i * TAU / 6
                m.bar((q - 4.4 * math.cos(a), -1, 19 - 4.4 * math.sin(a)), (q + 4.4 * math.cos(a), -1, 19 + 4.4 * math.sin(a)), 0.5, "brass")
            m.bar((q, -1, 19), (q, 1, 19), 1, "gunmetal")
    m.box(x0 + 1, -2.6, 39.4, x0 + 5, -2, 40.6, "lamp_green" if is_open else "lamp_red")
    m.box(-7, -4.6, 34, 7, -4, 38.6, "umbra_black")
    m.box(-6, -5, 35, 6, -4.6, 37.6, "neon_cyan2")
    return m


def cooler():
    m = new(44, 16, 16)
    x, y, z = grid(m)
    m.box(-20, -5, 1, 20, 6, 13, "steel2")
    m.box(-20, -5.5, 11.5, 20, 6, 13, "steel")
    for q in (-10, 10):
        d = np.hypot(x - q, z - 6.5)
        m.fill((d < 5) & (y > -6) & (y < -4.6), "gunmetal")
        m.fill((d < 4.2) & (y > -6) & (y < -4.6), "umbra_black")
        for i in range(3):
            a = i * TAU / 6 + 0.3
            m.bar((q - 3.8 * math.cos(a), -5.6, 6.5 - 3.8 * math.sin(a)), (q + 3.8 * math.cos(a), -5.6, 6.5 + 3.8 * math.sin(a)), 0.5, "steel")
    r = random.Random(1)
    for i in range(18):
        a = r.uniform(-19, 18)
        m.box(a, -5.5, 1 - r.uniform(0.5, 1), a + 1, -4.5, 2, "helix_white2")
    m.box(17, -6, 4, 19, -5, 6, "neon_cyan2")
    return m


def lantern():
    m = new(12, 12, 40)
    m.bar((0, 0, 12), (0, 0, 39), 0.5, "gunmetal")
    ball(m, (0, 0, 6), 4.4, "lamp_amber")
    m.box(-3, -3, 9.5, 3, 3, 11, "brass")
    m.box(-1.5, -1.5, 11, 1.5, 1.5, 13, "brass")
    m.box(-2.5, -2.5, 1, 2.5, 2.5, 2.2, "brass")
    for i in range(4):
        a = i * TAU / 4 + 0.6
        m.bar((4.5 * math.cos(a), 4.5 * math.sin(a), 2), (4.5 * math.cos(a), 4.5 * math.sin(a), 10), 0.5, "brass")
    return m


def furnace():
    """Eight tiles wide. The mouth is 48 across, for the belt and the fire."""
    m = new(132, 44, 70)
    x, y, z = grid(m)
    m.box(-62, -8, 0, 62, 20, 50, "rock2")
    n = np.random.default_rng(5).random((200, 200))
    row = np.floor(z / 3).astype(int)
    col = np.floor((x + 70 + 3 * (row % 2)) / 6).astype(int)
    shade = n[np.clip(row, 0, 199), np.clip(col, 0, 199)]
    face = (np.abs(x) < 62) & (y >= -8) & (y < 20) & (z < 50)
    m.fill(face & (shade > 0.72), "bark2")
    m.fill(face & (shade < 0.16), "rust")
    m.fill(face & (y < -7.4) & ((z % 3 < 0.5) | ((x + 70 + 3 * (row % 2)) % 6 < 0.5)), "umbra_black2")
    m.box(-65, -11, 48, 65, 20, 54, "gunmetal2")
    m.box(-65, -11, 52.5, 65, 20, 54, "steel2")
    m.box(-64, -10, 0, 64, 20, 3, "gunmetal2")
    # the hood and the flues
    m.box(-34, -14, 34, 34, 0, 40, "gunmetal2")
    m.box(-36, -15, 39, 36, 0, 41, "steel2")
    for q in (-28, 28):
        m.box(q - 3, -13, 0, q + 3, -6, 36, "gunmetal2")
        m.fill((np.abs(x - q) < 3) & (y < -12.4) & (y > -13.1) & ((x + z) % 6 < 3) & (z < 12), "hazard")
    for q in (-48, 48):
        m.bar((q, 6, 50), (q, 6, 69), 7, "rust")
        for zz in (56, 66):
            m.fill((np.hypot(x - q, y - 6) < 8) & (np.abs(z - zz) < 1), "gunmetal")
        m.box(q - 6, -9, 16, q + 6, -8, 30, "gunmetal")
        m.box(q - 5, -9.6, 17, q + 5, -9, 29, "steel2")
        m.box(q - 3, -10, 22, q + 3, -9.6, 25, "fire_orange")          # a peephole
        m.fill((np.hypot(x - q, z - 38) < 4) & (y < -7.4) & (y > -9), "ivory")
        m.fill((np.hypot(x - q, z - 38) < 4.6) & (np.hypot(x - q, z - 38) > 3.8) & (y < -7.4) & (y > -9.4), "brass")
        m.bar((q, -9.2, 38), (q + 2.4, -9.2, 40), 0.5, "red")
    mouth = (np.abs(x) < 24) & (y < 14) & (z > 3) & (z < 33 - np.maximum(0, np.abs(x) - 16) * 0.8)
    m.fill(mouth, "empty")
    m.fill((np.abs(x) < 24) & (y >= 12) & (y < 14) & (z > 3) & (z < 33), "fire_orange")
    m.fill((np.abs(x) < 24) & (y > -8) & (y < 14) & (z > 3) & (z < 6), "umbra_black")
    c = np.random.default_rng(8).random(m.g.shape)
    m.fill((np.abs(x) < 24) & (y > -8) & (y < 14) & (z > 5) & (z < 6.5) & (c < 0.4), "fire_orange")
    m.fill((np.abs(x) < 24) & (y > -8) & (y < 14) & (z > 5) & (z < 6.5) & (c > 0.9), "gold")
    return m


def fire(k):
    m = new(54, 14, 36)
    r = random.Random(40 + k)
    x, y, z = grid(m)
    for i in range(13):
        a = -22 + i * 3.7 + r.uniform(-1, 1)
        h = r.uniform(11, 26) * (1.0 - abs(a) / 60)
        b = r.uniform(-3, 3)
        d = np.hypot(x - a - np.sin(z * 0.3 + i + k * 2) * 1.6, y - b)
        w = 3.6 * np.clip(1 - z / h, 0, 1) ** 0.7
        m.fill((d < w) & (z < h), "fire_orange")
        m.fill((d < w * 0.62) & (z < h * 0.7), "lamp_amber")
        m.fill((d < w * 0.3) & (z < h * 0.4), "gold")
    return m


def belt(end=False):
    m = new(34, 18, 16)
    y0, y1 = (-8, 8)
    for q in (-16, 13.5):
        m.box(q, y0, 3, q + 2.5, y1, 9, "steel2")
        m.box(q, y0, 8, q + 2.5, y1, 9, "steel")
        m.box(q + 0.5, -1.5, 0, q + 2, 1.5, 3, "gunmetal")
    m.box(-13.5, y0, 5, 13.5, y1, 7, "umbra_black")
    for q in range(-8, 8, 4):
        m.box(-13.5, q, 7, 13.5, q + 0.5, 7.5, "gunmetal")
    if end:
        m.bar((-14, -7, 5), (14, -7, 5), 3, "gunmetal2")
        m.box(-16, -8.5, 3, 16, -7.5, 9, "hazard")
    return m


def lever(on):
    m = new(30, 16, 30)
    m.box(-13, -4, 0, 13, 6, 14, "corv_navy2")
    m.box(-14, -6, 14, 14, 6, 16, "steel2")
    for i in range(4):
        m.box(-12 + i * 3, -5, 16, -10.5 + i * 3, -3.5, 16.8, ("lamp_green", "lamp_amber", "lamp_green", "lamp_red")[i])
    m.box(-12, 2, 16, 0, 4, 24, "umbra_black")
    m.box(-11, 1.5, 17.5, -1, 2, 23, "fire_orange" if on else "gunmetal2")
    m.box(5, -4, 16, 11, 4, 17.5, "hazard")
    tip = (8, 4, 27) if on else (8, -7, 23)
    m.bar((8, 0, 16), tip, 1, "steel")
    ball(m, tip, 2.1, "red")
    return m


def ash():
    m = new(40, 28, 20)
    m.box(-18, -11, 1, 18, 11, 13, "gunmetal2")
    m.box(-19, -12, 11.5, 19, 12, 13, "rust")
    m.box(-17, -10, 2, 17, 10, 14, "empty")
    x, y, z = grid(m)
    n = np.random.default_rng(6).random(m.g.shape[:2])[:, :, None] * np.ones_like(z)
    h = 8 + 7 * np.exp(-((x - 3) ** 2 + (y * 1.4) ** 2) / 90)
    m.fill((np.abs(x) < 17) & (np.abs(y) < 10) & (z > 1) & (z < h), "steel2")
    m.fill((np.abs(x) < 17) & (np.abs(y) < 10) & (z > 1) & (z < h) & (n < 0.35), "gunmetal")
    m.fill((np.abs(x) < 17) & (np.abs(y) < 10) & (z > h - 0.6) & (z < h) & (n > 0.97), "fire_orange")
    m.box(-8, -12.6, 4, 8, -12, 8, "hazard")
    return m


def wall(kind, high):
    m = new(16, 18, 26)
    a, b, trim = {"wine": ("st_wine", "hn_plum2", "brass"), "steel": ("steel2", "steel", "gunmetal"), "navy": ("corv_navy2", "corv_navy", "steel2")}[kind]
    m.box(-8, -8, 0, 8, 8, high, a)
    if high > 12:
        m.box(-8, -8.5, 0, 8, -8, 2, "umbra_black2" if kind != "steel" else "gunmetal2")
        if kind == "steel":
            m.box(-7.5, -8.5, 3, 7.5, -8, 11, b)
            m.box(-7.5, -8.5, 12, 7.5, -8, 21, b)
            r = random.Random(2)
            for i in range(9):
                q = r.uniform(-7.5, 6)
                m.box(q, -9, 0, q + r.uniform(1, 2.5), -8, r.uniform(1, 4), "helix_white2")
        else:
            m.box(-6, -8.5, 4, 6, -8, 18, b)
            m.box(-8, -8.5, 18.6, 8, -8, 19.6, trim)
        if kind == "navy":
            m.box(-8, -8.8, 2, 8, -8, 3.6, "hazard")
    m.box(-8, -8, high - 1, 8, 8, high, "umbra_black")
    m.box(-8, -8.5, high - 1.5, 8, -7, high, trim)
    return m


def top():
    m = new(16, 16, 2)
    m.box(-8, -8, 0, 8, 8, 1.5, "umbra_black")
    m.box(-7, -7, 1, 7, 7, 1.5, "umbra_black2")
    return m


def tile(a, b, line, seed, k=0.012):
    m = new(16, 16, 2)
    x, y, z = grid(m)
    n = np.random.default_rng(seed).random(m.g.shape[:2])[:, :, None] * np.ones_like(z)
    m.fill(z < 1.5, a)
    t = (z >= 1) & (z < 1.5)
    m.fill(t & (n < k), b)
    m.fill(t & ((x > 7.5) | (y > 7.5)), line)
    return m


def stain(cols, seed, most=1.0):
    """Frost or soot lying over several tiles: thick in the middle, thinning
    out to single grains, so no tile edge shows in it. cols: thin to thick."""
    m = new(88, 56, 1)
    x, y, z = grid(m)
    r = np.random.default_rng(seed)
    d = np.full(z.shape, 9.0)
    for _ in range(26):
        cx, cy, w, h = r.normal(0, 15), r.normal(0, 7), r.uniform(4, 14), r.uniform(2, 7)
        d = np.minimum(d, np.hypot((x - cx) / w, (y - cy) / h))
    n = r.random(m.g.shape[:2])[:, :, None] * np.ones_like(z)
    thick = np.clip(1.0 - d, 0, 1) * 1.5
    for i, c in enumerate(cols):
        m.fill((z < 0.5) & (np.minimum(thick, most) - i * 0.42 > n * 0.8 + 0.04), c)
    return m


MODELS = {}
for _k in ("salt", "tins", "moss"):
    for _n, _l in ((1, 2), (2, 4), (3, 7)):
        MODELS["vx_hr_%s_%d" % (_k, _n)] = (lambda k=_k, l=_l: pallet(k, l), 0)
    MODELS["vx_hr_one_" + _k] = (lambda k=_k: one(k), 0)
    MODELS["vx_hr_table_" + _k] = (lambda k=_k: table(k), 0)
MODELS.update({
    "vx_hr_pallet": (lambda: pallet("salt", 0), 0), "vx_hr_cold": (lambda: cold_door(False), 2), "vx_hr_cold_open": (lambda: cold_door(True), 2),
    "vx_hr_cooler": (cooler, 0), "vx_hr_lantern": (lantern, 0), "vx_hr_furnace": (furnace, 4), "vx_hr_belt": (belt, 0), "vx_hr_belt_end": (lambda: belt(True), 0),
    "vx_hr_lever": (lambda: lever(True), 0), "vx_hr_lever_off": (lambda: lever(False), 0), "vx_hr_ash": (ash, 0), "vx_hr_top": (top, 0)})
for _k in range(3):
    MODELS["vx_hr_fire_%d" % _k] = (lambda k=_k: fire(k), 0)
    MODELS["vx_hr_burnt_%d" % _k] = (lambda k=_k: stain(("gunmetal", "umbra_black2", "umbra_black"), 60 + k), 0)
    MODELS["vx_hr_rime_%d" % _k] = (lambda k=_k: stain(("helix_white2",), 70 + k, 0.62), 0)
for _k in ("wine", "steel", "navy"):
    MODELS["vx_hr_" + _k] = (lambda k=_k: wall(k, 23), 0)
    MODELS["vx_hr_%s_low" % _k] = (lambda k=_k: wall(k, 6), 0)
for _k in range(2):
    MODELS["vx_hr_pack_%d" % _k] = (lambda k=_k: tile(("gunmetal", "gunmetal2")[k], "steel2", "umbra_black2", 10 + k), 0)
    MODELS["vx_hr_soot_%d" % _k] = (lambda k=_k: tile(("hdeck3", "hdeck2")[k], "gunmetal2", "umbra_black2", 30 + k), 0)
    MODELS["vx_hr_frost_%d" % _k] = (lambda k=_k: tile(("steel2", "gunmetal2")[k], "steel", "gunmetal", 20 + k, 0.03), 0)



def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, (fn, cut) in MODELS.items():
        if want and not any(n.startswith(w) or n[6:].startswith(w) for w in want):
            continue
        m = fn()
        if cut:
            while m.sx % (cut * 2):                       # an even strip each
                m.g = np.pad(m.g, ((0, 1), (0, 0), (0, 0)))
                m.sx += 1
            strips(m, n, cut)
        else:
            m.export(n, blend=False, preview=False)
            print("%-24s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
