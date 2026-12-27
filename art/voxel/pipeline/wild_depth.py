"""Galaxy at Large: WILD DEPTH kit (vx_wd_*). What stands tall on open planet
ground, on top of the outcrops, shelves and gullies the terrain shader cuts:
rock spires and natural arches in every ground style, and the set pieces of
each kind of wild site (raider camps, bunkers, caves, crash sites, ore
fields). Placed by godot/src/planets/wild_depth.gd.

Run from the repo root:
    python3 art/voxel/pipeline/wild_depth.py [names...]
and after vx_wd_rig its moving parts: python3 art/voxel/pipeline/room_moves.py vx_wd_rig

x = east, +y voxel = NORTH, z = up; the camera sees top and SOUTH (-y) faces.
A map tile is 16 x 16 voxels. Sizes are world voxels as ever, built in cells
of half a voxel, the player's block size; rock the game mostly draws larger
(SCALE) has cells that much smaller. Low things people take cover behind keep
their height (HIGH), because vaulting reads it from the model.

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

import finer  # noqa: E402
from city_edges import Piece  # noqa: E402

TAU = math.tau
SCALE = {"arch": 1.3, "mouth": 1.35, "spire": 1.15}      # how large the sites draw them, about (wildsites/)
CUTS = {"arch": 5, "mouth": 9}                           # sheets: too wide for one, or mostly air. None of these ever turns
HIGH = {"bags": 12.0}

# strata from the foot up, the cap, what sits on ledges, the odd vein
ROCK = {
    "stone": (("rock3", "rock2", "rock3", "rock1", "rock2"), "ter_grass1", "ter_moss", None),
    "sand": (("rust2", "ter_dirt2", "ochre2", "rust2", "ter_sand"), "ter_sand", "ochre2", None),
    "ash": (("rock4", "ter_basalt", "rock4", "ter_basalt", "rock3"), "ter_dust", "ter_scorch", "ember"),
    "snow": (("rock2", "rock3", "rock_ice", "rock2", "rock_ice"), "white2", "white2", None),
    "moon": (("ter_rego3", "ter_rego1", "ter_basalt", "ter_rego3", "ter_rego1"), "ter_dust", "ter_rego2", None),
    "glass": (("umbra_black2", "corv_navy2", "umbra_black2", "corv_navy", "umbra_black2"), "ter_rego2", "ter_rego3", "umbra_violet"),
}


def model(name, sx, sy, sz):
    return Piece(sx, sy, sz, 0.5 / SCALE.get(name, 1.0))


def grids(m):
    return np.broadcast_arrays(*m._grid())


def noise(m, scale, seed):
    """The same field at any cell size: scale in world voxels."""
    return finer.noise3(m.g.shape, scale / m.f, seed)


def facing_up(solid, r):
    """How flat the ground is at every cell of a rock, 0 (a wall) to 1 (level)."""
    s = solid.astype(np.float32)
    for ax in range(3):                                          # blur it, then ask which way it falls
        for _ in range(2):
            c = np.cumsum(np.pad(s, [(r + 1, r) if q == ax else (0, 0) for q in range(3)], mode="edge"), axis=ax)
            n = c.shape[ax]
            s = (np.take(c, range(2 * r + 1, n), axis=ax) - np.take(c, range(n - 2 * r - 1), axis=ax)) / (2 * r + 1)
    gx, gy, gz = np.gradient(s)
    return -gz / np.maximum(np.sqrt(gx * gx + gy * gy + gz * gz), 1e-6)


def _open(solid):
    p = np.pad(solid, 1)
    return ~(p[2:, 1:-1, 1:-1] & p[:-2, 1:-1, 1:-1] & p[1:-1, 2:, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 1:-1, 2:])


def dress(m, solid, style, seed, cracks=True, cover=0.56):
    """Fill a rock: bands of strata that dip a little, the joint between two
    worn back, cracks down the face, ledges and the cap in the ground's own
    cover, a vein here and there."""
    bands, cap, ledge, vein = ROCK[style]
    x, y, z = grids(m)
    n = noise(m, 7.0, seed + 5)
    b = (z + x * 0.14 + (n - 0.5) * 5) / 4.6
    s = np.floor(b).astype(int) % len(bands)
    air = _open(solid)
    if cracks:
        worn = noise(m, 5.0, seed + 21)
        line = np.abs(b - np.round(b)) * 4.6
        solid = solid & ~(air & (line < 0.34) & (worn > 0.42) & (z > 1))
        fall = np.abs(noise(m, 6.5, seed + 33) - 0.5 + 0.0 * z)
        solid = solid & ~(air & (fall < 0.012) & (z > 1.5) & (worn < 0.62))
    for i, c in enumerate(bands):
        m.fill(solid & (s == i), c)
    grain = noise(m, 1.7, seed + 41)                             # stones of another tone in a bed
    for i in range(len(bands)):
        m.fill(solid & (s == i) & (grain > 0.74), bands[(i + 1) % len(bands)])
    if vein:
        v = np.abs(noise(m, 9.0, seed + 9) - 0.5)
        m.fill(solid & (v < 0.017) & (z > 3), vein)
    over = np.zeros_like(solid)
    over[:, :, :-1] = solid[:, :, 1:]
    up = solid & ~over
    flat = facing_up(solid, max(2, int(round(1.6 / m.f))))
    n2 = noise(m, 4.0, seed + 13)
    lies = up & (flat + (n2 - 0.5) * 0.5 > cover)
    under = np.zeros_like(lies)
    under[:, :, :-1] = lies[:, :, 1:]                            # what lies there is two cells thick
    m.fill((lies | under & solid), ledge)
    topz = np.where(solid, z, 0).max(axis=2, keepdims=True)
    high = lies & (z >= topz - 0.1) & (n2 > 0.2) & (z > 8)
    under = np.zeros_like(high)
    under[:, :, :-1] = high[:, :, 1:]
    m.fill(high | under & solid, cap)
    if style == "stone":                                         # it stands up in blades, two tones of it
        rnd = np.random.default_rng(seed)
        for i, j, k in np.argwhere(high & (rnd.random(high.shape) < 0.13)):
            for q in range(1, int(rnd.integers(2, 4))):
                if k + q < m.sz - 1:
                    m.g[i, j, k + q] = finer.M["leaf3" if q == 2 else "ter_grass1"]
        m.fill(high & (noise(m, 1.6, seed + 3) > 0.66), "ter_moss")
    elif style in ("sand", "ash", "moon", "glass"):              # grit lying on it
        m.fill(high & (np.random.default_rng(seed).random(high.shape) < 0.02), ledge)
    return m


def spire(style, v):
    m = model("spire", 31, 25, 55)
    x, y, z = grids(m)
    rnd = random.Random(sum(map(ord, style)) * 7 + v)
    n = finer.noise3(m.g.shape, 6.0 / m.f, 40 + v)
    solid = np.zeros(m.g.shape, bool)
    edge = np.zeros(m.g.shape, bool)
    if style in ("glass", "snow"):               # leaning shards out of a low foot
        for k in range(6 if style == "glass" else 5):
            a = k * 2.4 + v
            bx, by = math.cos(a) * 5.5 * (k > 0), math.sin(a) * 3.6 * (k > 0)
            h = (50 if k == 0 else rnd.uniform(18, 36)) - v * 6
            lx, ly = bx * 0.09, by * 0.05
            r = (5.4 if k == 0 else rnd.uniform(2.6, 4.0)) * np.clip((h - z) / (h * 0.55), 0, 1)
            dx, dy = x - bx - lx * z, y - by - ly * z
            one = (np.maximum(np.abs(dx) * 0.9 + np.abs(dy) * 0.6, np.abs(dy) * 1.1) < r) & (r > 0.5)
            edge = edge & ~one | one & (np.abs(dx + dy * 0.2 + r * 0.12) < 0.36)      # the ridge down its face
            solid |= one
        foot = (x / 12) ** 2 + (y / 9) ** 2 + (z / (6 + n * 4)) ** 2 < 1
        edge &= ~foot
        solid |= foot
    elif style == "ash":                         # basalt columns, broken off at steps
        for i in range(-3, 4):
            for j in range(-2, 3):
                cx, cy = i * 4 + (j % 2) * 2, j * 3.6
                d = math.hypot(cx / 13, cy / 10)
                if d > 1:
                    continue
                h = int((1 - d) * 46 + rnd.uniform(-5, 6)) - v * 8
                if h > 2:
                    dx, dy = np.abs(x - cx), np.abs(y - cy)
                    solid |= (np.maximum(dy * 1.1, dx * 0.95 + dy * 0.42) < 1.95) & (z < h + (x - cx) * 0.3)       # six-sided
        solid |= (x / 11) ** 2 + (y / 8.5) ** 2 + (z / (3.4 + n * 3)) ** 2 < 1       # rubble round the foot
    else:                                        # a stack, pinched and shelved by the weather
        H = 50 - v * 14
        prof = 12.5 - 6.0 * (z / H) + 2.2 * np.sin(z * 0.42 + v * 2) + 2.6 * ((z / H) > 0.74)
        ox = (z / H) * (2.5 if v else -2.0)
        fine = (noise(m, 2.2, 90 + v) - 0.5) * 1.5
        d = np.sqrt((x - ox) ** 2 + (y * 1.25) ** 2) + (n - 0.5) * 6.5 + fine
        solid = (d < prof) & (z < H + (n - 0.5) * 7)
        if v:
            solid |= (np.sqrt((x + 8) ** 2 + (y * 1.2) ** 2) + (n - 0.5) * 5 + fine < 6.0 - z * 0.12) & (z < 21)
    solid[:, :, -1] = False
    if style == "ash":
        dress(m, solid, style, 60 + v, cover=0.5)
        for z0 in np.arange(5, 44, 6.5):         # a column breaks across
            gap = np.abs(z - z0 - np.floor(x / 4) * 1.7 % 5) < 0.24
            m.carve(gap & _open(solid) & (z > 3))
    else:
        dress(m, solid, style, 60 + v, cracks=style not in ("glass", "snow"), cover={"snow": 0.26, "glass": 0.4}.get(style, 0.56))
    m.fill(edge & (m.g > 0) & (z > 7), "corv_navy" if style == "glass" else "rock_ice")
    m.soft = False
    return m


def arch(style):
    m = model("arch", 83, 25, 55)
    x, y, z = grids(m)
    n = finer.noise3(m.g.shape, 7.0 / m.f, sum(map(ord, style)))
    fine = (noise(m, 2.4, 17) - 0.5) * 1.6
    r = np.sqrt((x / 1.0) ** 2 + (z * 0.86) ** 2)
    thick = 6.0 + 3.5 * np.abs(x) / 36 + (n - 0.5) * 6 + fine
    solid = (np.abs(r - 31.0) < thick) & (np.abs(y) < 7.5 + (n - 0.5) * 6 + np.abs(x) * 0.06 + fine)
    # a boulder has come down off it
    solid |= ((x - 31) / 9) ** 2 + ((y + 4) / 7) ** 2 + (z / 9) ** 2 < 1 + (n - 0.5)
    solid[:, :, -1] = False
    dress(m, solid, style, 80, cover=0.36 if style == "snow" else 0.56)
    if style in ("stone", "snow"):               # roots, or icicles, from the underside
        rnd = random.Random(5)
        for _ in range(26):
            px, py = rnd.uniform(-19, 19), rnd.uniform(-7, 1)
            i, j = int(px / m.f + m.sx / 2), int(py / m.f + m.sy / 2)
            col = np.nonzero(m.g[i, j])[0]
            if len(col) and col[0] * m.f > 15:
                z0 = col[0] * m.f
                m.bar((px, py, z0 + 0.4), (px, py, z0 - rnd.uniform(1.5, 5)), 0.6, "rock_ice" if style == "snow" else "ter_moss", 0.25)
    m.soft = False
    return m


def log():
    m = model("log", 66, 18, 20)
    x, y, z = grids(m)
    n = finer.noise3(m.g.shape, 5.0 / m.f, 3)
    a = np.arctan2(z - 7, y - 1)
    ridge = np.sin(a * 17 + n * 9 + x * 0.05)
    d = np.sqrt((y - 1) ** 2 + (z - 7) ** 2) + (n - 0.5) * 2.5 + 0.3 * (ridge < -0.2) + 0.3 * (ridge < -0.75)
    body = (d < 7.3) & (x > -30) & (x < 25 + n * 8)
    m.fill(body, "bark2")
    m.fill(body & (ridge > -0.2), "bark")
    m.fill(body & (np.abs((x + n * 6 + np.floor(a * 3) * 3.1) % 9) < 0.5) & (d > 6.4), "bark2")     # the bark is in plates
    rot = d - (n - 0.5) * 1.2
    m.fill(body & (x < -29) & (rot < 6.4), "wood_warm")          # the sawn end, ring on ring
    m.fill(body & (x < -29) & (np.abs(rot % 1.5) < 0.5) & (rot < 6.4), "wood_warm2")
    m.carve(body & (rot < 4.4) & (x < -20))
    m.fill(body & (rot < 5.0) & (rot >= 4.4) & (x < -20) & (x > -29), "bark2")
    m.g[(m.g > 0) & (rot < 5.0) & (x > -21) & (x < -20)] = finer.M["dark"]
    top = m.g > 0
    top[:, :, :-1] &= m.g[:, :, 1:] == 0
    lies = (m.g > 0) & (z > 10) & (d > 5.9)
    m.fill(lies & (n > 0.42), "ter_moss")
    m.fill(lies & (z > 12) & (n > 0.55), "leaf2")
    m.fill(lies & (z > 12) & (n > 0.55) & (noise(m, 1.5, 6) > 0.6), "leaf1")
    rnd = random.Random(8)
    for _ in range(60):                                          # tufts of it
        px, py = rnd.uniform(-27, 24), rnd.uniform(-4, 6)
        i, j = int(px * 2 + m.sx / 2), int(py * 2 + m.sy / 2)
        col = np.nonzero(m.g[i, j])[0]
        if len(col) and m.g[i, j, col[-1]] in (finer.M["ter_moss"], finer.M["leaf2"], finer.M["leaf1"]):
            k = int(col[-1])
            m.g[i, j, k + 1:k + rnd.choice((2, 2, 3))] = finer.M[rnd.choice(("leaf3", "leaf1"))]
    for k in range(5):                                           # what is left of its crown
        b = -0.6 + k * 0.35
        e = (32, 1 + 7 * math.sin(b * 3), 7 + 9 * math.cos(b * 2))
        m.bar((27, 1, 7), e, 1.5, "bark2", 0.7)
        m.bar(e, (32.7, e[1] + 1.0, e[2] + 0.8), 0.6, "wood_warm", 0.5)
    m.bar((4, 3, 13), (6, 5, 17.5), 1.2, "bark", 0.7)            # a branch stub
    m.dot(6.1, 5.1, 17.6, "wood_warm", 0.7)
    for _ in range(9):                                           # fungus along the shaded side, shelf over shelf
        fx, fz = rnd.uniform(-20, 21), rnd.uniform(3, 6)
        for q in range(rnd.choice((2, 3))):
            r = 2.0 - q * 0.45
            g, X, Y, Z = m.near((fx - r - 1, -8.6, fz), (fx + r + 1, -3, fz + 1))
            on = ((X - fx - q * 0.5) / r) ** 2 + ((Y + 5.6) / 2.6) ** 2 < 1
            m.put(g, on & (Z > fz) & (Z < fz + 0.9), "fabric_oat")
            m.put(g, on & (Z > fz) & (Z < fz + 0.5), "fabric_oat2")
            fz += 1.7
    return m


def ribs():
    m = model("ribs", 60, 34, 36)
    tall, wide = (24, 31, 33, 30, 25, 17), (10, 13, 14.5, 13, 11, 8)
    for i in range(6):
        x, h, w = -25 + i * 9, tall[i], wide[i]
        for s in (-1, 1):
            p = None
            for k in range(27):
                a = k / 26 * 1.35
                t = k / 2.0
                q = (x + t * 0.35, s * w * math.sin(a * 1.25), h - h * (1 - math.cos(a * 1.16)) - 0.5)
                if s < 0 and i in (1, 4) and t > 7.4:            # snapped off, the marrow showing
                    m.dot(*p, "ochre2", 0.7)
                    break
                if p:
                    r = 1.5 - t * 0.05
                    m.bar(p, q, r, "ivory2")
                    m.bar((p[0] - r * 0.5, p[1], p[2] + r * 0.4), (q[0] - r * 0.5, q[1], q[2] + r * 0.4), 0.5, "atlas_cream2")
                p = q
            for t, c in ((3.1, "ochre2"), (7.0, "rust")):        # cracks across it
                a = t / 13 * 1.4
                if not (s < 0 and i in (1, 4)):
                    m.dot(x + t * 0.35 - 0.6, s * w * math.sin(a * 1.25), h - h * (1 - math.cos(a * 1.16)) + 0.6, c, 0.5)
        m.ellipsoid((x, 0, h - 1), (2.7, 3.0, 2.2), "ivory2")    # the vertebra: a spool, a spine on it and two wings
        for q in (-2.4, 2.4):
            m.ellipsoid((x + q, 0, h - 1), (0.7, 2.6, 2.0), "atlas_cream2")
        m.bar((x, 0, h), (x + 1.2, 0, h + 2.2), 0.8, "atlas_cream2", 0.45)
        for s in (-1, 1):
            m.bar((x, 0, h), (x + 0.6, s * 4, h + 0.4), 0.7, "ivory2", 0.4)
        if i:
            a, b = np.array((x - 9, 0, tall[i - 1] - 1.0)), np.array((x, 0, h - 1.0))
            m.bar(a, b, 1.0, "atlas_cream2")
            for t in (0.4, 0.6):
                m.ellipsoid(tuple(a + (b - a) * t), (0.8, 1.7, 1.5), "ivory2")
    wear = noise(m, 2.6, 4)
    m.fill((m.g == finer.M["ivory2"]) & (wear > 0.72), "atlas_cream2")
    m.fill((m.g > 0) & (grids(m)[2] < 2.6 + 2 * wear), "ochre2")                     # stained where it goes in
    m.soft = False
    return m


def fumarole():
    m = model("fumarole", 26, 22, 18)
    x, y, z = grids(m)
    n = finer.noise3(m.g.shape, 5.0 / m.f, 9)
    a = np.arctan2(y, x)
    fine = noise(m, 1.8, 12)
    rill = 0.45 * np.sin(a * 9 + n * 5) * (z < 13)               # runnels down it
    d = np.sqrt(x ** 2 + (y * 1.15) ** 2) + (n - 0.5) * 4 + (fine - 0.5) + rill
    step = np.floor((z + n * 2) / 1.5) * 1.5                     # laid down crust on crust
    cone = (d < 12.3 - step * 0.45) & (z < 15)
    m.fill(cone, "ter_basalt")
    m.fill(cone & (n > 0.55), "rock4")
    m.fill(cone & (z > 10), "ter_scorch")
    m.fill(cone & (n < 0.32), "ochre2")          # sulphur
    m.fill(cone & (n < 0.36) & (fine > 0.66), "ochre")
    m.fill(cone & (z > 3) & (np.abs(np.sin(a * 2.5 + n * 5)) < 0.05) & (n > 0.36), "ember")      # hot in the cracks
    hole = np.sqrt(x ** 2 + y ** 2) + (fine - 0.5) < 3.4
    m.carve(hole & (z > 7))
    m.fill(hole & (z > 6) & (z < 7), "ember")
    m.fill(hole & (z > 6.5) & (z < 7) & (fine > 0.55), "fire_orange")
    m.soft = False
    return m


# ================================================================ made things


def rust_on(m, seed, k=0.7, old=("rusty", "rust2"), to="rust"):
    """Patches of deeper rust on plates that have some."""
    n = noise(m, 2.4, seed)
    for o in old:
        m.fill((m.g == finer.M[o]) & (n > k), to)


def plate(m, x0, x1, z0, z1, y, mat, d=1.0, rivets=True, bolt="steel2"):
    """A sheet of metal hung on a south face at y: a rolled rim, rivets, a crease."""
    m.box(x0, y, z0, x1, y + d, z1, mat)
    m.box(x0, y, z0, x1, y + 0.5, z0 + 0.5, "gunmetal2")
    if rivets:
        for x in (x0 + 0.9, x1 - 0.9):
            for z in (z0 + 1.2, z1 - 1):
                m.box(x - 0.3, y - 0.5, z - 0.3, x + 0.3, y, z + 0.3, bolt)


def lamp(m, x, y, z, w=1.0, h=2.4, light="lamp_amber", frame="gunmetal2"):
    """A caged light on a south face: a hood, the glow, two bars."""
    m.box(x - w - 0.5, y - 0.5, z + h, x + w + 0.5, y + 1.5, z + h + 0.6, frame)
    m.box(x - w - 0.5, y, z - 0.5, x + w + 0.5, y + 1.5, z, frame)
    m.box(x - w, y, z, x + w, y + 1, z + h, light)
    m.box(x - 0.25, y - 0.5, z, x + 0.25, y, z + h, frame)


def concrete(m, seed, amount=0.64):
    """Weather on what was poured: streaks and stains, a chipped arris here and there."""
    x, y, z = grids(m)
    n = noise(m, 5.0, seed)
    s = finer.noise3((m.sx, m.sy, 1), 1.3 / m.f, seed + 1) * np.ones(m.g.shape)
    c = m.g == finer.M["ter_conc"]
    m.fill(c & (n > amount) & (s > 0.35), "grime")
    m.fill(c & (n < 0.26), "ter_conc2")
    solid = m.g > 0
    p = np.pad(solid, 1)
    side = (~p[2:, 1:-1, 1:-1] | ~p[:-2, 1:-1, 1:-1]) & (~p[1:-1, :-2, 1:-1] | ~p[1:-1, 1:-1, 2:])
    m.carve(side & solid & np.isin(m.g, (finer.M["ter_conc"], finer.M["ter_conc2"])) & (noise(m, 1.8, seed + 2) > 0.7) & (z > 1))


# ================================================================ the camp


def tower():
    m = model("tower", 30, 28, 72)
    for x in (-11, 9):
        for y in (-9, 8):
            c = "wood_warm2" if x < 0 else "rusty"
            m.bar((x * 1.15, y * 1.15, 0), (x * 0.86, y * 0.86, 42), 1.25, c)
            m.box(x * 1.15 - 2, y * 1.15 - 2, 0, x * 1.15 + 2, y * 1.15 + 2, 1.5, "rust2")
            for z in (5, 17, 29):                                # lashed where the braces meet
                k = 1.15 - 0.29 * z / 42
                for q in (0, 1):
                    m.tube(x * k, y * k, z + q, z + q + 0.6, 1.8, "fabric_oat2")
    for k, z in enumerate((4, 16, 28)):
        for y in (-9.6, 8.6):
            s = 1 if k % 2 else -1
            m.bar((-11 * s, y, z + 0.5), (11 * s, y, z + 11.5), 0.7, "steel2")
        m.box(-12, -10, z, 12, -9, z + 1.5, "rusty")
        m.box(-12, -10, z + 0.5, 12, -9.5, z + 1, "rust2")
        for x in (-10.5, 8.5):
            m.dot(x, -10.2, z + 0.75, "bare_metal", 0.5)
    m.box(-13, -12, 41, 13, 11, 44, "bark2")                     # the platform, boarded
    for i, x in enumerate(np.arange(-13, 13, 2)):
        m.box(x, -12, 43, x + 1.5, 11, 44, ("wood_warm2", "wood_warm2", "wood_warm")[i % 3])
        m.box(x + 1.5, -12, 43.5, x + 2, 11, 44, 0)
        m.dot(x + 0.75, -11.5, 44, "opt_iron", 0.3)
    plates = ("rusty", "olive2", "gunmetal", "rust2", "opt_iron", "rusty")
    for i, x in enumerate(range(-13, 11, 4)):    # a breastwork of plates, no two the same
        h = 50 + (i * 5) % 4
        m.box(x, -12, 42, x + 4, -11, h - 0.5, plates[i])
        plate(m, x + 0.25 * (i % 2), x + 4, 42, h, -13, plates[i])
        for q in np.arange(x + 1.2, x + 3.4, 1.0) if i % 2 else ():
            m.box(q, -13, 43, q + 0.4, -12.6, h - 1, 0)          # ribbed sheet
    for x in (-13, 11):
        m.box(x, -11, 43, x + 2, 10, 50, "rust2")
        for y in range(-9, 10, 3):
            m.box(x, y, 43, x + 2, y + 0.5, 50, "rusty")
    for x in (-12, 10):
        for y in (-10, 8):
            m.box(x, y, 44, x + 2, y + 2, 63, "wood_warm2")
            m.box(x + 0.5, y, 44, x + 1, y + 0.4, 63, "wood_warm")
            m.box(x - 0.5, y - 0.5, 57, x + 2.5, y + 2.5, 58, "fabric_oat2")
    for i in range(8):                           # patched roof of ribbed sheet, sloping to the south
        c = "rusty" if i % 3 else "fabric_rust"
        m.box(-15, -13 + i * 3, 60 + i, 15, -10 + i * 3, 61.5 + i, c)
        for x in np.arange(-15, 15, 2):
            m.box(x, -13 + i * 3, 61.5 + i, x + 1, -10 + i * 3, 62 + i, c)
        m.box(-15, -13 + i * 3, 60 + i, 15, -12.5 + i * 3, 60.5 + i, "rust2")
    for x, i, c in ((-10, 2, "gunmetal"), (4, 5, "olive2")):     # two patches on it, a tyre to hold it down
        m.box(x, -13 + i * 3, 62 + i, x + 6, -10.5 + i * 3, 62.5 + i, c)
        for q in (x + 0.75, x + 5.25):
            m.dot(q, -12 + i * 3, 62.7 + i, "bare_metal", 0.4)
    g, X, Y, Z = m.near((-4, -1, 65), (4, 7, 69))
    d = np.hypot(X, Y - 3)
    m.put(g, (d < 3) & (d > 1.4) & (Z > 65) & (Z < 67.8), "dark")
    m.box(-3, -14, 45, 3, -12, 49, "gunmetal")   # the searchlight
    m.box(-2.5, -14, 45.5, 2.5, -13, 48.5, "opt_iron")
    m.ellipsoid((0, -13.5, 47), (1.7, 0.7, 1.3), "lamp_amber")
    m.bar((0, -12.6, 43), (0, -12.6, 45), 0.6, "steel2")
    for x in (3.4, 7.6):                         # ladder
        m.box(x - 0.35, -11, 0, x + 0.35, -10.2, 43, "steel2")
    for z in np.arange(1, 42, 2):
        m.box(3, -11, z, 8, -10.5, z + 0.5, "steel")
    m.box(-9, -13, 34, -3, -12, 43, "banner")
    for x, z in ((-9, 34.5), (-7.5, 33.5), (-6, 34), (-4.5, 33.3)):
        m.box(x, -13, z, x + 1, -12.5, 36, "banner")
    m.box(-9, -13, 41.8, -3, -12.6, 42.4, "olive")
    g, X, Y, Z = m.near((-9, -13, 36), (-3, -12, 41))            # their mark on it, broken ring
    d = np.hypot(X + 6, Z - 38.5)
    m.put(g, (g > 0) & (Y < -12.4) & (d < 2.1) & (d > 1.1) & (np.abs(X + 6) > 0.4), "green_glow_dim")
    rust_on(m, 14)
    return m


def tent(v):
    m = model("tent", 40, 30, 24)
    cloth = ("fabric_rust", "rust2") if v == 0 else ("olive2", "olive")
    x, y, z = grids(m)
    across = np.abs(y)
    sag = 0.9 * np.cos(x / 17 * math.pi * 1.5) ** 2 + 0.5 * np.sin(x * 0.9) * np.clip(across / 12, 0, 1)   # it hangs between its poles, in folds
    roof = 21 - across * 1.48 - sag
    sheet = (np.abs(x) < 17) & (z < roof) & (z > roof - 2.4) & (across < 13.6) & (z > 0)
    m.fill(sheet, cloth[0])
    for c in (-8.5, 0, 8.5):                                     # seams
        m.fill(sheet & (np.abs(x - c) < 0.3) & (z > roof - 0.7), cloth[1])
    n = noise(m, 3.0, v + 2)
    m.fill(sheet & (n > 0.72), cloth[1])
    for px, py, w in ((-9, -5.5, 4), (3, -4, 3.4), (10.5, -8.6, 2.6), (6, 5, 4)):        # patches, stitched round
        on = sheet & (np.abs(x - px) < w) & (np.abs(y - py) < 2.2)
        m.fill(on, cloth[1])
        m.fill(on & ((np.abs(np.abs(x - px) - w + 0.5) < 0.26) | (np.abs(np.abs(y - py) - 1.8) < 0.26)) & (np.floor((x + y) * 2) % 2 == 0), "fabric_oat2")
    m.fill((np.abs(np.abs(x) - 16.6) < 0.5) & (across < 13.3) & (z < roof - 1.5) & (z > roof - 3), "fabric_oat2")   # the hem at each end
    for px in (-17, 16):
        m.bar((px + 0.5, 0, 0), (px + 0.5, 0, 22.6), 0.8, "wood_warm2")
        m.dot(px + 0.5, 0, 22.8, "bark2", 0.9)
        for q in (20.4, 21.1):
            m.tube(px + 0.5, 0, q, q + 0.4, 1.3, "fabric_oat2")
    m.bar((-17, 0, 20.4), (17, 0, 20.4), 0.7, "wood_warm2")
    for px in (-14, -5.5, 5.5, 14):                              # guy ropes and pegs
        for s in (-1, 1):
            m.bar((px, s * 12.4, 2.6), (px + (0.8 if px > 0 else -0.8), s * 14.6, 0.2), 0.32, "fabric_oat")
            m.box(px - 0.4, s * 14.6 - 0.4, 0, px + 0.6, s * 14.6 + 0.4, 1.5, "wood_warm2")
    m.box(-17, -11, 0, 17, 11, 0.5, "ter_dirt2", only_empty=True)
    m.box(5, -13, 0, 15, -9, 6, "olive2")                        # what they've stacked outside
    for q in (0.4, 3.0, 5.2):
        m.box(5, -13.5, q, 15, -13, q + 0.6, "banner")
    m.box(9.4, -13.5, 2.4, 10.6, -13, 4, "bare_metal")
    m.box(6, -13, 6, 12, -9, 10, "rusty")
    m.box(6, -13.5, 6, 6.6, -13, 10, "rust2")
    m.box(11.4, -13.5, 6, 12, -13, 10, "rust2")
    m.bar((6.6, -13.2, 6.4), (11.4, -13.2, 9.6), 0.35, "rust2")
    for q in (0, 1.9):                                           # a bedroll
        m.bar((-15, -11.8, 1.6 + q), (-9, -11.8, 1.6 + q), 1.4 - q * 0.15, "fabric_oat")
        for e in (-13.4, -10.6):
            m.bar((e, -11.8, 1.6 + q), (e + 0.4, -11.8, 1.6 + q), 1.6 - q * 0.15, "bark2")
    m.box(-4, -13, 0, 4, -8, 13, "dark")                         # the flap, tied back
    m.box(-4, -13.5, 12.5, 4, -8, 13.5, cloth[1])
    for s in (-1, 1):
        for q in np.arange(0, 13, 0.5):
            w = 0.9 + 0.9 * abs(q - 7) / 7
            m.box(s * 4.6 - w, -14, q, s * 4.6 + w, -11, q + 0.5, cloth[1] if int(q * 2) % 5 else cloth[0])
        m.box(s * 4.6 - 1.2, -14.3, 6.8, s * 4.6 + 1.2, -13.6, 7.4, "fabric_oat2")
    m.bar((0, -13.5, 13), (0, -13.5, 11.8), 0.3, "opt_iron")
    m.box(-0.75, -14.2, 11.6, 0.75, -12.8, 12.1, "opt_iron")
    m.box(-0.5, -14, 10.1, 0.5, -13, 11.6, "lamp_amber")
    m.box(-0.75, -14.2, 9.7, 0.75, -12.8, 10.1, "opt_iron")
    return m


def fire():
    m = model("fire", 20, 18, 12)
    m.tube(0, 0, 0, 1, 6.0, "soot")
    g, X, Y, Z = m.near((-7, -7, 0), (7, 7, 1.6))
    ash = finer.noise3(m.g.shape, 1.5 / m.f, 2)[:g.shape[0], :g.shape[1], :1]
    m.put(g, (np.hypot(X, Y) < 5.4) & (Z < 0.9 + ash * 0.9), "ter_scorch")
    m.put(g, (np.hypot(X, Y) < 5) & (Z > 0.5) & (Z < 1.4) & (ash > 0.62), "rock4")
    rnd = random.Random(3)
    for k in range(11):                                          # stones, squared off and each its own shape
        a = k / 11 * TAU
        c, r = (8 * math.cos(a), 7 * math.sin(a)), (rnd.uniform(1.7, 2.2), rnd.uniform(1.6, 2.0), rnd.uniform(2.5, 3.5))
        g, X, Y, Z = m.near((c[0] - 2.6, c[1] - 2.6, 0), (c[0] + 2.6, c[1] + 2.6, 4))
        dx, dy = (X - c[0]) * math.cos(a) + (Y - c[1]) * math.sin(a), (Y - c[1]) * math.cos(a) - (X - c[0]) * math.sin(a)
        d = (np.abs(dx) / r[0]) ** 3 + (np.abs(dy) / r[1]) ** 3 + (Z / r[2]) ** 3
        tone = ("rock2", "rock3", "rock4")[k % 3]
        m.put(g, d < 1, tone)
        m.put(g, (d < 1) & (dx < -r[0] * 0.55), "soot")          # black on the side to the fire
        m.put(g, (d < 1) & (np.abs(dy - 0.3) < 0.25) & (Z > r[2] * 0.72), ("rock1", "rock2", "rock3")[k % 3])
    for k in range(6):                                           # logs leaning in, their ends alight
        a = k * 1.05 + 0.3
        p, q = np.array((5.6 * math.cos(a), 5 * math.sin(a), 1.2)), np.array((-math.cos(a) * 0.8, -math.sin(a) * 0.8, 6.4))
        m.bar(p, q, 0.95, "bark2", 0.75)
        m.dot(*p, "wood_warm2", 0.7)
        m.bar(p + (q - p) * 0.62, q, 0.85, "ember", 0.6)
    m.ellipsoid((0, 0, 1.6), (3.4, 3.2, 1.6), "ember")
    for x, y, h, w in ((0, 0, 9.2, 1.7), (-1.6, 0.6, 6.8, 1.2), (1.7, -0.3, 7.4, 1.2), (0.4, -1.6, 5.6, 1.1)):       # tongues of flame
        for t in np.linspace(0, 1, 16):
            r = w * (1 - t) ** 0.7 * (0.75 + 0.6 * math.sin(min(1.0, t * 2.2) * math.pi * 0.6))
            zz = 2 + (h - 2) * t
            c = "fire_yellow" if t < 0.45 else "fire_orange"
            sx = x + 0.45 * math.sin(t * 5 + x)
            m.ellipsoid((sx, y, zz), (max(r, 0.4), max(r, 0.4), 0.5), "fire_orange")
            if c == "fire_yellow":
                m.ellipsoid((sx, y - r * 0.5, zz), (max(r * 0.6, 0.35), max(r * 0.6, 0.35), 0.5), c)
    m.soft = False
    return m


def scrapgate():
    m = model("scrapgate", 84, 12, 52)
    for s in (-1, 1):
        x = 36 * s
        m.block(x - 5, -5, 0, x + 5, 5, 6, "rust2")
        m.box(x - 5, -5.5, 2.6, x + 5, -5, 3.4, "gunmetal2")
        for q in (-3.8, 0, 3.8):
            m.dot(x + q, -5.2, 4.8, "bare_metal", 0.5)
        m.box(x - 3, -3, 6, x + 3, 3, 46, "opt_iron")            # a girder, its web open
        m.box(x - 2, -3, 6, x + 2, -2, 46, 0)
        for z in np.arange(6, 46, 5):
            m.bar((x - 2, -2.4, z), (x + 2, -2.4, z + 5), 0.5, "gunmetal")
        for i, (z, w, mat) in enumerate(((9, 5, "rusty"), (17, 4, "olive2"), (26, 5, "gunmetal"), (35, 4, "rusty"))):
            m.box(x - w, -4.5, z, x + w, -3, z + 6, mat)
            plate(m, x - w, x + w, z, z + 6, -5, mat, 0.5, bolt="bare_metal")
            if i == 1:                                           # ribbed sheet
                for q in range(-2, 3, 2):
                    m.box(x + q - 0.25, -5, z + 1.2, x + q + 0.25, -4.6, z + 5, 0)
            if i == 2:
                m.box(x - 3, -5, z + 1.6, x + 3, -4.5, z + 4.4, "gunmetal2")
        m.bar((x - 4 * s, 0, 28), (x - 15 * s, 0, 41), 1.0, "steel2")
        m.bar((x - 4 * s, -1, 28), (x - 15 * s, -1, 41), 0.5, "steel")
        for z in (12, 24, 33):                                   # chain round it
            for q in np.arange(-3.2, 3.3, 1.2):
                m.dot(x + q, -5.4 if z != 24 and z != 33 else -3.3, z + 3.2 + 0.5 * math.sin(q * 2), "steel", 0.5)
        m.ellipsoid((x, -4, 49.4), (1.7, 1.5, 1.6), "ivory2")    # a skull on top
        m.box(x - 1, -5.4, 47.2, x + 1, -3.6, 48.6, "ivory2")
        for q in (-0.7, 0.7):
            m.box(x + q - 0.4, -5.8, 49, x + q + 0.4, -5, 49.8, "dark")
            m.bar((x + q * 1.4, -4, 50.2), (x + q * 4.6, -4, 51.4), 0.5, "atlas_cream2", 0.3)
        for q in (-0.5, 0.5):
            m.box(x + q - 0.2, -5.6, 47, x + q + 0.2, -5.3, 48, "dark")
        m.bar((x, -4, 45), (x, -4, 48), 0.6, "bark2")
    for i, px in enumerate(range(-40, 40, 8)):
        dz = (i * 7) % 3
        mat = ("rusty", "gunmetal2", "rust2", "olive2")[i % 4]
        m.box(px, -2.5, 39 + dz, px + 8, 2, 45 + dz, mat)
        plate(m, px, px + 8, 39 + dz, 45 + dz, -3, mat, 0.5, bolt="bare_metal")
        for q in np.arange(px + 2.0, px + 6.5, 1.5) if i % 2 else ():
            m.box(q, -3, 40.4 + dz, q + 0.5, -2.6, 44 + dz, 0)
        if i % 3 == 0:                                           # spikes welded on
            for q in (2, 5.5):
                m.bar((px + q, -0.5, 45 + dz), (px + q + (q - 3.8) * 0.3, -0.5, 48.5 + dz), 0.7, "steel2", 0.3)
    for px in (-22, 0, 22):                                      # rag banners and lamps
        z0, c = 27 + abs(px) // 11, "banner" if px else "fabric_rust"
        m.bar((px - 5, -3.5, 40), (px + 5, -3.5, 40), 0.5, "bark2")
        for i, q in enumerate(np.arange(px - 4, px + 4, 0.5)):
            low = z0 + 1.6 * abs(math.sin(q * 1.9 + px)) + (0.9 if i % 5 == 0 else 0)
            y = -3.5 + 0.35 * math.sin(q * 1.6)
            m.box(q, y - 0.5, low, q + 0.5, y + 0.1, 40, c)
        g, X, Y, Z = m.near((px - 3, -5, 31), (px + 3, -3, 38))
        d = np.hypot(X - px, Z - 34.5)
        m.put(g, (g > 0) & (d < 2.4) & (d > 1.2) & (np.abs(X - px) > 0.4), "green_glow_dim")
    for px in (-11, 11):
        for z in np.arange(34.6, 40, 0.9):
            m.dot(px, -4 + 0.2 * (int(z * 10) % 2), z, "steel2", 0.45)
        lamp(m, px, -5, 31.4)
    rust_on(m, 23)
    return m


# ============================================================== the bunker


def wall():
    m = model("wall", 24, 12, 28)
    m.box(-12, -5, 0, 12, 5, 5, "ter_conc2")
    m.box(-12, -5, 4.5, 12, -4.5, 5, 0)          # its arris taken off
    m.box(-12, -3, 5, 12, 3, 24, "ter_conc")
    m.box(-12, 1, 5, 12, 5, 11, "ter_conc2")     # firing step behind
    for z in (9.5, 14.0, 18.5):                  # the boards it was cast between
        m.box(-12, -3, z, 12, -2.75, z + 0.4, 0)
    for x in (-8, 0, 8):
        for z in (7.5, 20.4):
            m.box(x - 0.4, -3, z, x + 0.4, -2.5, z + 0.8, 0)
            m.box(x - 0.4, -2.5, z, x + 0.4, -2, z + 0.8, "grime")
    for x in (-12, 11):
        m.box(x, -4, 0, x + 1, 4, 25, "ter_conc2")
    m.box(-12, -4, 22, 12, 4, 25, "ter_conc2")
    m.box(-12, -4, 22, 12, -3.5, 22.5, 0)
    m.box(-6, -4, 13, 6, -3, 18, "ter_conc2")    # the slit, stepped in
    m.box(-5, -4, 14, 5, -3, 17, 0)
    m.box(-5, -3, 14, 5, -2.5, 14.5, "gunmetal2")
    m.box(-5, -3, 14.5, 5, -2, 17, "dark")
    m.box(-6.5, -4.5, 17.5, 6.5, -3, 18.5, "ter_conc2")
    g, X, Y, Z = m.near((-9, -3, 24), (9, 3, 25))
    m.put(g, (g > 0) & (Z > 24.5) & (np.abs(X) < 9) & (np.abs(Y) < 3), "ter_conc")
    concrete(m, 5, 0.66)
    for x in (-9, -3, 3, 9):                     # wire along the top
        m.bar((x, 0, 25), (x, 0, 27.4), 0.4, "steel2")
        m.box(x - 0.75, -0.75, 25, x + 0.75, 0.75, 25.5, "gunmetal")
    for z in (26, 27.2):
        m.bar((-12, 0, z), (12, 0, z), 0.3, "steel2")
        for x in np.arange(-11, 12, 2):
            m.bar((x, -0.5, z - 0.4), (x + 0.5, 0.5, z + 0.4), 0.26, "steel")
    m.bar((-9.4, -3.1, 10), (-9.4, -3.1, 6), 0.3, "rust2")       # rust run down from a tie
    return m


def ring_marks(m, x0, y0, x1, y1, z, w=1.0, step=2.0):
    """Hazard stripes round a rectangle on a roof whose top is at z."""
    g, X, Y, Z = m.near((x0, y0, z - 0.5), (x1, y1, z))
    on = (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & ~((X > x0 + w) & (X < x1 - w) & (Y > y0 + w) & (Y < y1 - w)) & (Z > z - 0.5) & (g > 0)
    odd = np.floor((X + Y) / step) % 2 == 0
    m.put(g, on & odd, "hazard")
    m.put(g, on & ~odd, "hazard_k")


def guard():
    m = model("guard", 34, 30, 66)
    m.block(-13, -11, 0, 13, 11, 6, "ter_conc2", 2)
    m.box(-13, -11, 5.5, 13, -10.5, 6, 0)
    m.block(-10, -8, 6, 10, 8, 44, "ter_conc", 2)
    for z in np.arange(10, 44, 4.0):                             # board marks and tie holes
        m.box(-11, -8, z, 11, -7.75, z + 0.4, 0)
        for x in (-7, 7):
            m.box(x - 0.4, -8, z + 1.8, x + 0.4, -7.5, z + 2.6, 0)
    for z in (16, 28, 40):
        m.block(-11, -9, z, 11, 9, z + 1.5, "ter_conc2", 2)
    m.box(-5, -9.5, 6, 5, -8, 19, "ter_conc2")                   # the door in its frame
    m.box(-4, -9.5, 6, 4, -8, 18, 0)
    m.box(-4, -8.5, 6, 4, -7, 18, "gunmetal2")
    for x0, x1 in ((-3.5, -0.25), (0.25, 3.5)):
        m.box(x0, -9, 6.5, x1, -8.5, 17.5, "gunmetal")
        for z in (7.5, 11.2, 14.9):
            m.box(x0 + 0.5, -9, z, x1 - 0.5, -8.8, z + 2.4, "dark")
        m.dot(x0 + 0.4 if x0 > 0 else x1 - 0.4, -9.2, 11, "bare_metal", 0.5)
    m.box(-4.5, -10.5, 18.5, 4.5, -8, 19.5, "gunmetal")
    m.box(5.6, -9, 12.5, 7.2, -8, 15.5, "gunmetal")              # a lock with its light
    m.box(6, -9.5, 14, 6.8, -8.8, 14.8, "lamp_red")
    m.box(-9.2, -8.5, 30.5, -4, -7.8, 37.5, "gunmetal2")         # a slit on the stair
    m.box(-8.4, -8.5, 31.5, -4.8, -8, 36.5, "dark")
    m.box(-6.8, -8.6, 31.5, -6.4, -8, 36.5, "gunmetal2")
    m.bar((9, -8.4, 7), (9, -8.4, 44), 0.6, "pipe")              # conduit up the corner
    for z in (12, 24, 36):
        m.box(8, -9, z, 10, -7.8, z + 0.8, "steel2")
    m.block(-15, -13, 44, 15, 13, 48, "ter_conc2", 2)
    m.box(-15, -13, 45.7, 15, -12.75, 46.2, 0)
    for x in np.arange(-12, 13, 6):                              # corbels under it
        m.box(x - 1, -12, 42, x + 1, -8, 44, "ter_conc2")
        m.box(x - 1, -12, 42, x + 1, -10, 43, 0)
    m.block(-13, -11, 48, 13, 11, 58, "gunmetal2", 2)            # the lookout, glazed all along
    m.box(-11.5, -11, 50.5, 11.5, -10.5, 55.5, 0)
    m.box(-11.5, -10.5, 50.5, 11.5, -10, 55.5, "window_dim")
    m.box(-11.5, -10.8, 52.8, 11.5, -10.4, 53.2, "gunmetal2")
    for x in (-11.5, -4.5, 4.5, 11.5):
        m.box(x - 0.6, -12, 48, x + 0.6, -10, 58, "gunmetal")
        m.dot(x, -12, 49.2, "bare_metal", 0.4)
        m.dot(x, -12, 56.8, "bare_metal", 0.4)
    for x in np.arange(-11, 12, 2):                              # a rail along the ledge
        m.box(x, -12.8, 48, x + 0.4, -12.4, 50, "steel2")
    m.box(-13, -12.8, 49.6, 13, -12.4, 50, "steel2")
    m.block(-15, -13, 58, 15, 13, 61, "ter_conc2", 2)
    m.box(-15, -13, 58, 15, -12.5, 58.5, 0)
    m.box(-6, -15, 58, 6, -12, 62, "gunmetal")                   # the floodlight
    m.box(-5.5, -15, 58.5, 5.5, -14.5, 61.5, "gunmetal2")
    for x in (-3.5, 0, 3.5):
        m.box(x - 1.4, -15, 59, x + 1.4, -14.4, 61, "lamp_amber")
    m.box(-6.5, -15, 61.5, 6.5, -12, 62.2, "gunmetal2")
    ring_marks(m, -11, -9, 11, 9, 61)
    m.block(-6, -3, 61, 1, 4, 62, "gunmetal", top="gunmetal2")   # hatch, vent and mast on the roof
    m.box(-3.5, -0.5, 62, -1.5, 0.3, 62.5, "bare_metal")
    m.tube(6, -2, 61, 63, 1.8, "gunmetal")
    m.tube(6, -2, 63, 63.7, 2.3, "steel2")
    m.bar((9, 6, 61), (9, 6, 65.4), 0.5, "steel")
    m.bar((7.6, 6, 63.6), (10.4, 6, 63.6), 0.3, "steel")
    m.box(8, 5, 61, 10, 7, 62, "gunmetal")
    concrete(m, 7)
    return m


def bgate():
    m = model("bgate", 100, 16, 50)
    for s in (-1, 1):
        x = 42 * s
        m.block(x - 8, -8, 0, x + 8, 8, 42, "ter_conc", 1.5)
        for z in np.arange(8, 42, 4.2):
            m.box(x - 8, -8, z, x + 8, -7.75, z + 0.4, 0)
        m.block(x - 8, -8, 0, x + 8, 8, 5, "ter_conc2", 1)
        m.box(x - 8, -8, 4.5, x + 8, -7.5, 5, 0)
        m.box(x - 5.5, -8, 9.5, x + 5.5, -7, 34.5, "gunmetal2")  # the sign, sunk in: bars of light in a cage
        m.box(x - 5, -8, 10, x + 5, -7.5, 34, "ter_conc2")
        m.box(x - 2.5, -8, 11.5, x + 2.5, -7, 32.5, 0)
        m.box(x - 2.5, -7, 11.5, x + 2.5, -6.5, 32.5, "gunmetal2")
        m.box(x - 2, -7.5, 12, x + 2, -7, 32, "lamp_red_dim")
        for z in np.arange(14.5, 32, 3.5):
            m.box(x - 2.5, -8, z, x + 2.5, -7.5, z + 0.5, "gunmetal2")
        for q in (-4, 4):
            for z in (11, 22, 33):
                m.dot(x + q, -8, z, "bare_metal", 0.45)
        concrete_edge = x + 8 * -s
        m.box(min(concrete_edge, concrete_edge + s), -8, 5, max(concrete_edge, concrete_edge + s), -6, 38, "opt_iron")   # iron on the corner lorries hit
        for z in np.arange(7, 38, 5):
            m.dot(concrete_edge + s * 0.5, -8, z, "bare_metal", 0.45)
    concrete(m, 8)
    m.box(-50, -6, 38, 50, 6, 47, "gunmetal2")
    m.box(-50, -7, 40, 50, -5, 45, "gunmetal")
    for x in np.arange(-48, 49, 6):                              # the beam: ribs, bolts, a flange top and foot
        m.box(x - 0.5, -6.5, 38, x + 0.5, -6, 47, "gunmetal")
        m.dot(x, -7, 44.2, "bare_metal", 0.42)
    m.box(-50, -7, 46.5, 50, 6.5, 47.5, "gunmetal2")
    for x in np.arange(-47, 48, 6):
        m.box(x, -5, 47.5, x + 3.4, 5, 48, "gunmetal")
    for x in range(-34, 34, 8):
        m.box(x, -8, 41, min(34, x + 8), -6, 44, "hazard_k")
        g, X, Y, Z = m.near((x, -8, 41), (x + 8, -6, 44))
        m.put(g, (X > x) & (X < min(34, x + 8)) & (Y < -6) & (Z > 41) & (Z < 44) & ((X - x + Z - 41) % 8 < 4), "hazard")
    m.box(-34.5, -8, 40.5, 34.5, -7, 41, "gunmetal2")
    m.box(-34.5, -8, 44, 34.5, -7, 44.5, "gunmetal2")
    m.box(-34, -2, 32, 34, 2, 38, "steel2")                      # the door, drawn up: slats and teeth
    for z in (33.5, 35.5, 37):
        m.box(-34, -2, z, 34, -1.6, z + 0.4, "gunmetal2")
    for x in range(-34, 34, 5):
        m.box(x, -3, 31, x + 2, 1, 38, "gunmetal")
        m.box(x + 0.5, -2.5, 30, x + 1.5, 0.5, 31, "gunmetal")
        m.box(x + 0.75, -3.3, 34, x + 1.25, -3, 37, "steel2")
    for x in (-24, 24):
        m.box(x - 3, -7, 34, x + 3, -3, 38, "gunmetal")
        lamp(m, x, -8, 34.8, 2, 2, frame="gunmetal")
    return m


def bags():
    m = model("bags", 34, 14, 12)
    rnd = random.Random(4)
    for row in range(4):
        for i in range(6 - row % 2):
            x = -13 + i * 5.2 + (row % 2) * 2.6
            c = (x, (row % 2) * 0.8 - 0.4, 1.5 + row * 2.5)
            r = (3.1, 4.6 - row * 0.5, 1.75)
            mat = rnd.choice(("fabric_oat2", "ter_sand", "fabric_oat"))
            g, X, Y, Z = m.near([p - q for p, q in zip(c, r)], [p + q for p, q in zip(c, r)])
            dx, dy, dz = X - c[0], Y - c[1], Z - c[2] + 0.18 * np.cos((X - c[0]) * 1.1)
            on = (np.abs(dx) / r[0]) ** 2.6 + (np.abs(dy) / r[1]) ** 2.6 + (np.abs(dz) / r[2]) ** 2.4 < 1       # full, flat where it lies on the next
            m.put(g, on, mat)
            m.put(g, on & (np.abs(dz) < 0.26) & (dy < -r[1] * 0.4), "ter_dirt2")                  # the seam round it
            weave = (np.floor(X * 2) + np.floor(Z * 2) + np.floor(Y * 2)) % 4 == 0
            m.put(g, on & weave & (dy < 0) & (rnd.random() < 0.6), {"fabric_oat2": "ter_sand", "ter_sand": "fabric_oat2", "fabric_oat": "fabric_oat2"}[mat])
            s = 1 if (i + row) % 2 else -1                       # its neck, tied
            m.box(c[0] + s * 2.4 - 0.4, c[1] - r[1] + 0.3, c[2] - 0.5, c[0] + s * 2.4 + 0.4, c[1] - r[1] + 1.4, c[2] + 0.6, "bark2")
    g, X, Y, Z = m.near((2, -5.4, 4), (6, -2, 7))                # one has split
    m.put(g, (g > 0) & (np.hypot(X - 4, (Z - 5.6) * 1.6) < 1.2), "ter_dirt2")
    for k in range(9):
        m.dot(3 + rnd.uniform(-1.6, 2.6), -5.4 + rnd.uniform(-0.8, 0.4), 0.3, "ter_sand", 0.55)
    m.soft = False
    return m


# ================================================================ the cave


def mouth():
    m = model("mouth", 150, 34, 67)
    x, y, z = grids(m)
    n = finer.noise3(m.g.shape, 9.0 / m.f, 71)
    n4 = finer.noise3(m.g.shape, 4.0 / m.f, 72)
    n2 = noise(m, 2.0, 73)
    b = (z + x * 0.1 + (n - 0.5) * 9) / 5.5
    bed = np.abs(b - np.round(b)) * 5.5
    shelf = 0.7 * (np.floor(b).astype(int) % 2)                  # every other bed stands out a little
    top = 60 * np.sqrt(np.clip(1 - (x / 74) ** 2, 0, 1)) + (n - 0.5) * 16
    front = -15 + 13 * np.clip(z / 60, 0, 1) + np.abs(x) * 0.09 + (n - 0.5) * 10 + (n2 - 0.5) * 2 + shelf
    front = front + 0.9 * np.clip(1 - bed / 0.45, 0, 1) * (n4 > 0.4)
    split = np.abs(noise(m, 8.0, 74) - 0.5)
    front = front + 2.0 * (split < 0.012)
    solid = (z < top) & (y > front) & (y < 16)
    # the way in: a low broad opening that runs back into the dark
    hole = (x / 33) ** 2 + (z / 33) ** 2 + (n4 - 0.5) * 0.55 < 1
    solid &= ~(hole & (y < 13))
    solid[:, :, -1] = False
    back = hole & (y >= 11) & (y < 14)
    bands = ("rock3", "rock4", "rock2", "rock3", "rock4")
    s = np.floor(b).astype(int) % 5
    for i, c in enumerate(bands):
        m.fill(solid & (s == i), c)
        m.fill(solid & (s == i) & (n2 > 0.76), bands[(i + 2) % 5])
    m.fill(back, "dark")
    over = np.zeros_like(solid)
    over[:, :, :-1] = solid[:, :, 1:]
    flat = facing_up(solid, 4)
    lies = solid & ~over & (flat + (n4 - 0.5) * 0.5 > 0.58)
    m.fill(lies, "ter_gravel")
    m.fill(lies & (n2 > 0.66), "rock2")
    rnd = random.Random(3)
    for _ in range(13):                          # teeth hanging from the lip
        hx = rnd.uniform(-25, 25)
        hz = 33 * math.sqrt(max(0, 1 - (hx / 33) ** 2)) + 2
        ln = rnd.uniform(5, 13)
        m.bar((hx, -6, hz + 1), (hx + 0.3, -6, hz - ln), 2.3, "rock3", 0.3)
        for k in np.arange(1.5, ln, 2.2):        # rings it grew in
            r = 2.3 * (1 - k / ln)
            m.tube(hx, -6, hz - k, hx * 0 + hz - k + 0.5, r + 0.35, "rock2")
        if ln > 9:
            m.bar((hx + 2.6, -4.6, hz + 1), (hx + 2.7, -4.6, hz - ln * 0.45), 1.3, "rock4", 0.3)
    for gx, gy, gz in ((-20, 9, 9), (-8, 10, 20), (11, 10, 14), (22, 8, 7), (3, 10, 27)):
        for k in range(5):                       # clusters of glowing caps
            a = k * 1.3 + gx
            q = 0.6 + 0.25 * (k % 3)
            m.ellipsoid((gx + math.cos(a) * 1.5, gy + 0.6, gz + math.sin(a) * 1.6), (q, 1.4, q * 0.8), "teal_glow_dim")
    for px in (-28.5, 30.5):                     # someone has shored it up
        m.box(px - 1.5, -8, 0, px + 1.5, -5, 25, "wood_warm2")
        for q in (-0.8, 0.4):
            m.box(px + q, -8.2, 0, px + q + 0.35, -7.8, 25, "bark2")
        m.box(px - 2.2, -8.5, 0, px + 2.2, -4.5, 1.5, "rock4")
        m.box(px - 1.8, -8.4, 22, px + 1.8, -4.6, 23, "opt_iron")
        m.bar((px, -7, 17), (px + (6 if px < 0 else -6), -7, 25), 0.9, "wood_warm2")
    m.box(-32, -8, 25, 34, -5, 28, "bark2")
    m.box(-32, -8.2, 26.2, 34, -7.8, 26.6, "wood_warm2")
    for px in np.arange(-30, 34, 8):
        m.dot(px, -8, 27.2, "bare_metal", 0.45)
    for px in (-14, 16):
        m.bar((px, -8, 25), (px, -8, 23.4), 0.3, "opt_iron")
        lamp(m, px, -9, 20.4)
    for a, e in ((-14, 16),):                    # the cable between them
        m.sag((a, -8.3, 25), (e, -8.3, 25), 1.6, 0.3, "dark")
    m.soft = False
    return m


def mite(v):
    m = model("mite", 22, 20, 34)
    rnd = random.Random(30 + v)
    n = finer.noise3(m.g.shape, 3.5 / m.f, v + 50)
    fine = noise(m, 1.4, v + 60)
    x, y, z = grids(m)
    for k in range(6):
        a = k * 2.2 + v
        cx, cy = math.cos(a) * 6 * (k > 0), math.sin(a) * 5 * (k > 0)
        h = 31 if k == 0 else rnd.uniform(9, 20)
        ring = 0.35 * (np.floor(z / 1.5 + n * 1.5) % 2)          # it grew drip by drip, ring on ring
        flute = 0.3 * np.sin(np.arctan2(y - cy, x - cx) * 7 + n * 6)
        r = (4.6 if k == 0 else 3.2) * np.clip(1 - z / h, 0, 1) ** 0.75
        one = np.sqrt((x - cx) ** 2 + (y - cy) ** 2) + (n - 0.5) * 1.6 + (ring + flute) * np.clip(r, 0, 1) < r
        one &= r > 0.35
        m.fill(one, "rock3")
        m.fill(one & (np.floor(z / 3 + n * 2) % 3 == 0), "rock2")
        m.fill(one & (n > 0.62), "rock4")
        m.fill(one & (fine > 0.75), "rock2")
        if v:                                                    # caps of light, and some of it running down
            m.fill(one & (z > h * 0.72), "teal_glow_dim")
            m.fill(one & (z > h * 0.45) & (np.abs(np.sin(np.arctan2(y - cy, x - cx) * 2 + k)) < 0.12), "teal_glow_dim")
    for k in range(14):                                          # crumbs of it round the foot
        a, d = rnd.uniform(0, TAU), rnd.uniform(6.5, 9)
        q = rnd.uniform(0.4, 1.1)
        m.ellipsoid((math.cos(a) * d, math.sin(a) * d * 0.9, 0.2), (q, q, q), ("rock3", "rock4", "rock2")[k % 3])
    m.soft = False
    return m


# =============================================================== the crash


def earth(m, on, seed):
    """Ground thrown up round a wreck: clods, stones in it."""
    on = on & (m.g == 0)
    n = noise(m, 1.5, seed)
    m.fill(on, "ter_dirt2")
    m.fill(on & (n > 0.66), "ter_dirt")
    m.fill(on & (n < 0.22), "rock3")


def frame(v):
    m = model("frame", 52, 18, 46)
    top = 41 if v == 0 else 31
    last = 11 if v else 16

    def at(a, r=22.0, up=0.0):
        return -r * math.cos(a), (top + up) * math.sin(a) ** 0.8 if a > 0 else 0.0
    for y, mat, dark in ((-5, "gunmetal2", "dark"), (5, "gunmetal", "gunmetal2")):
        p = None
        for k in range(4 * last + 1):                            # each rib an I: a web between two flanges, holes in it
            a = math.pi * k / 64
            yy = y + (k * 0.03 if v else 0)
            px, pz = at(min(a, math.pi - 1e-4))
            ix, iz = at(min(a, math.pi - 1e-4), 19.4, -2.6)
            q = (np.array((px, yy, pz)), np.array((ix, yy, max(iz, 0.0))))
            if p:
                m.bar(p[0], q[0], 0.62, mat)
                m.bar(p[1], q[1], 0.62, mat)
                for t in (0.25, 0.5, 0.75):
                    c = p[0] + (p[1] - p[0]) * t
                    e = q[0] + (q[1] - q[0]) * t
                    m.bar(c, e, 0.4, dark if k % 4 in (1, 2) and t == 0.5 else mat)
                for s in (-0.8, 0.8):
                    m.bar(p[0] + (0, s, 0), q[0] + (0, s, 0), 0.4, mat)
            p = q
        if v:                                                    # torn off: the ends curl
            for t, c in ((0.0, "steel2"), (0.5, "soot"), (1.0, "steel2")):
                e = p[0] + (p[1] - p[0]) * t
                m.bar(e, e + (2.2, 0.6 - t, 1.2 - 2 * t), 0.5, c, 0.3)
    for k in range(1, last, 2):                                  # stringers, bolted through
        a = math.pi * k / 16
        x, z = at(a, 21.4, -0.6)
        m.bar((x, -7, z), (x, 7, z), 0.8, "steel2")
        for y in (-7, 7):
            m.dot(x, y, z, "gunmetal", 1.0)
    for a0, mat in ((0.35, "white2"), (0.62, "orange2"), (2.5, "white2")):       # and plating that held on
        if v and a0 > 2:
            continue
        for k in range(24):
            a = a0 + k * 0.0125
            x, z = at(a, 23.6, 1.6)
            y0, y1 = -6 + (k // 3) % 3 + 0.5 * (k % 2), 6 - (k // 3) % 4 - 0.5 * (k % 3 == 0)
            c = "soot" if (k // 3) % 5 == 0 else mat
            m.box(x - 0.6, y0, z - 0.8, x + 0.7, y1, z + 0.8, c)
            if k % 8 == 4:
                m.box(x - 0.9, y0, z - 0.3, x + 0.7, y1, z + 0.3, "steel2")             # a panel line
            if k % 8 == 0:
                for y in (y0 + 1, y1 - 1):
                    m.dot(x - 0.5, y, z + 0.6, "bare_metal", 0.4)
    for i, x in enumerate((-14, 6)):                             # hanging cable, its strands apart
        z0, z1 = top * 0.86, top * 0.45
        if v and x > 0:
            z0 = top * 0.9
        for q in (-0.5, 0.5):
            m.sag((x + q, -4, z0), (x + 3 + q * 2.4, -5 + q, z1 + q * 2), 1.0, 0.4, "copper" if q < 0 else "dark")
        m.dot(x + 3 - 1.2, -5.5, z1 - 1, "gold2", 0.5)
    m.dot(9.5, -5.6, int(top * 0.45) + 0.5, "ember", 0.8)
    x, y, z = grids(m)
    n = finer.noise3(m.g.shape, 5 / m.f, 4 + v)
    m.fill((m.g != 0) & (n > 0.66), "soot")
    e = (np.abs(x) - 21) / 6.4
    earth(m, (z < 4.6 * n * np.clip(1.25 - e * e - (y / 9.5) ** 4, 0, 1)) & (np.abs(e) < 1), 31 + v)
    m.soft = False
    return m


def fin():
    m = model("fin", 40, 18, 60)
    x, y, z = grids(m)
    n = finer.noise3(m.g.shape, 6 / m.f, 12)
    rag = (noise(m, 2.0, 13) - 0.5) * 2.4
    lead, trail = -15 + z * 0.33, 13 + z * 0.02 - (z > 40) * (z - 40) * 0.3
    mid = 3 - z * 0.18 * 0.6
    chord = np.clip((x - lead) / np.maximum(trail - lead, 1), 0, 1)
    thick = 1.9 * np.clip(np.minimum(chord * 7, 1.0), 0.3, 1) * (1 - 0.45 * chord)      # a wing's section, blunt in front
    face = (x > lead) & (x < trail) & (z < 57)
    slab = face & (np.abs(y - mid) < thick + 0.3)
    deep = np.abs(y - mid) > thick - 0.25
    m.fill(slab, "white2")
    u = x - z * 0.17
    lines = (np.abs(z % 9) < 0.3) | (np.abs((u + np.floor(z / 9) % 2 * 4) % 8) < 0.3)
    m.fill(slab & (z > 38) & (z < 49), "orange2")
    m.fill(slab & (np.abs(z - 36.6) < 0.5), "orange2")
    m.fill(slab & (x < lead + 2.2), "gunmetal")
    m.fill(slab & (np.abs(x - lead - 2.4) < 0.3), "gunmetal2")
    m.fill(slab & lines & deep & (x > lead + 2.6), "steel2")
    m.carve(slab & lines & deep & (x > lead + 2.6) & (np.abs(z % 9) < 0.3))
    m.fill(slab & (np.abs(x - (trail - 6)) < 0.35) & (z > 9) & (z < 52), "gunmetal2")    # the rudder's hinge line
    stud = deep & (np.abs(z % 9 - 1) < 0.26) & (np.floor((u % 2) * 2) == 0)
    m.fill(slab & stud & (x > lead + 3), "bare_metal")
    m.fill(slab & (n > 0.63), "soot")
    gone = slab & (n < 0.2 + 0.0 * z) & (z < 34) | slab & (n + rag * 0.02 < 0.2) & (z < 34)
    m.carve(gone)                                                # holes, and the frame inside showing in them
    ribs_ = face & (np.abs(y - mid) < 0.55) & ((np.abs(z % 4.5) < 0.5) | (np.abs(x % 5) < 0.5)) & (z < 34)
    m.fill(ribs_ & (m.g == 0) & (z > 2), "gunmetal")
    m.box(-17, -6, 0, 15, 8, 6, "gunmetal2")                     # the root it tore out with
    m.box(-17, -6, 2.5, 15, -5.6, 3, 0)
    for px in np.arange(-15, 15, 4):
        m.box(px, -6.5, 0.5, px + 0.8, -6, 6, "gunmetal")
        m.dot(px + 2.4, -6, 4.4, "bare_metal", 0.45)
    for px, l in ((-12, 2.4), (-4, 1.6), (9, 2.8)):
        m.bar((px, -5.4, 5.6), (px - 1, -7 - l * 0.4, 5 + l), 0.6, "steel2", 0.35)
        m.sag((px + 2, -6, 5), (px + 5, -8, 1), 0.8, 0.4, "copper")
    earth(m, (x / 19) ** 2 + (y / 9) ** 2 + (z / (5 + 5 * n)) ** 2 < 1, 14)
    m.dot(3, -7.4, 56.4, "lamp_red", 0.8)
    m.box(1.5, -7.6, 55.4, 4.5, -6, 56, "gunmetal2")
    return m


# =============================================================== the field


def rig():
    """Its pipe and block turn and drop: room_moves.py cuts them out by their
    radius, so nothing else may stand within 4.4 of the middle at 32 to 42."""
    m = model("rig", 40, 34, 86)
    m.block(-18, -15, 0, 18, 15, 4, "gunmetal2", 2)
    ring_marks(m, -17, -14, 17, 14, 4)
    m.box(-18, -15, 1.7, 18, -14.7, 2.2, 0)
    for x in np.arange(-15, 16, 5):
        m.box(x - 0.6, -15.3, 0, x + 0.6, -14.8, 3.6, "gunmetal")
        m.dot(x + 2.5, -15, 3, "bare_metal", 0.42)
    g, X, Y, Z = m.near((-16, -13, 3), (16, 13, 4))              # the deck: treads
    m.put(g, (Z > 3.5) & (np.abs(X) < 15.6) & (np.abs(Y) < 12.6) & (np.floor(X * 2) % 3 == 0) & (np.floor(Y * 2) % 3 == 0) & (g > 0), "gunmetal")
    foot = lambda z: 1 - (z - 4) / 68 * 0.76
    for x in (-13, 12):
        for y in (-10, 10):
            a, b = np.array((x, y, 4.0)), np.array((x * 0.24, y * 0.24, 72.0))
            m.bar(a, b, 1.15, "opt_yellow2")
            m.bar(a + (0.7 if x < 0 else -0.7, -0.6, 0), b + (0.7 if x < 0 else -0.7, -0.6, 0), 0.4, "opt_yellow")
            m.box(x - 2, y - 2, 4, x + 2, y + 2, 5, "opt_iron")
            for q in (-1.4, 1.4):
                m.dot(x + q, y - 1.4, 5.1, "bare_metal", 0.45)
    for k in range(6):
        z = 6 + k * 11
        f0, f1 = foot(z), foot(z + 11)
        for y in (-10, 10):
            for s in (-1, 1) if k < 2 else (1 if k % 2 else -1,):
                m.bar((-13 * f0 * s, y * f0, z), (13 * f1 * s, y * f1, z + 11), 0.55, "steel2")
        for x in (-13, 12):
            m.bar((x * f0, -10 * f0, z), (x * f1, 10 * f1, z + 11), 0.45, "steel2")
        m.box(-13 * f0, -10 * f0 - 1, z, 13 * f0, -10 * f0, z + 1.5, "opt_iron")
        m.box(-13 * f0, -10 * f0 - 1.2, z + 0.5, 13 * f0, -10 * f0 - 0.9, z + 1, "gunmetal2")
        for x in (-13 * f0, 12 * f0):                            # gussets where they meet
            m.box(x - 1.5, -10 * f0 - 1.3, z - 0.7, x + 1.5, -10 * f0 - 0.4, z + 2.2, "opt_yellow2")
            for q in (-0.8, 0.8):
                m.dot(x + q, -10 * f0 - 1.3, z + 0.8, "bare_metal", 0.4)
    m.box(-5, -5, 70, 5, 5, 76, "gunmetal")                      # the crown and its sheaves
    m.box(-5.5, -5.5, 75.5, 5.5, 5.5, 76, "gunmetal2")
    m.box(-5.5, -5.5, 70, 5.5, 5.5, 70.6, "gunmetal2")
    for x in (-3, 0, 3):
        m.bar((x - 0.7, 0, 77), (x + 0.7, 0, 77), 2.2, "steel2")
        m.bar((x - 0.3, 0, 77), (x + 0.3, 0, 77), 2.6, "opt_iron")
    lamp(m, 0, -6, 71.6, 2.5, 2)
    m.tube(0, 0, 4, 72, 1.6, "steel")                            # the pipe, jointed
    for z in np.arange(46, 70, 6):
        m.tube(0, 0, z, z + 1.2, 2.1, "steel2")
    for z in (8, 14, 20):
        m.tube(0, 0, z, z + 1.2, 2.1, "steel2")
    m.tube(0, 0, 32, 42, 4.0, "opt_yellow2")                     # the block that rides on it
    for z in (32, 36.6, 41):
        m.tube(0, 0, z, z + 1, 4.3, "opt_iron")
    m.tube(0, 0, 32, 42, 1.6, "steel")
    for k in range(8):
        a = k * TAU / 8
        m.bar((math.cos(a) * 4.0, math.sin(a) * 4.0, 33.4), (math.cos(a) * 4.0, math.sin(a) * 4.0, 36.2), 0.4, "hazard_k")
    m.block(-5, -5, 24, 5, 5, 32, "gunmetal2", 1)                # the table under it
    m.box(-5.5, -5.5, 24, 5.5, 5.5, 25, "gunmetal")
    m.box(-5.5, -5.5, 31, 5.5, 5.5, 32, "gunmetal")
    for x in (-3, 0, 3):
        m.box(x - 0.9, -5.3, 26.4, x + 0.9, -5, 29.6, "dark")
    m.tube(0, 0, 4, 9, 4.5, "opt_iron", inner=2.3)               # the collar at the hole
    m.band(0, 0, 4.4, 7.4, 9, "gunmetal", 12)
    m.tube(0, 0, 7, 9.2, 2.3, 0)
    m.tube(0, 0, 4, 24, 1.6, "steel")
    for z in (12, 18):
        m.tube(0, 0, z, z + 1.2, 2.1, "steel2")
    m.box(-18, -14, 4, -9, -6, 15, "opt_yellow2")                # the driller's cabin
    m.box(-18.5, -14.5, 14.5, -8.5, -5.5, 15.5, "opt_iron")
    m.box(-17.5, -14.5, 7.5, -9.5, -13.5, 13.5, "gunmetal2")
    m.box(-17, -14.5, 8, -10, -14, 13, 0)
    m.box(-17, -14, 8, -10, -13.5, 13, "window_dim")
    m.box(-13.7, -14.4, 8, -13.3, -13.8, 13, "gunmetal2")
    m.box(-18, -14.3, 5, -9, -14, 6, "hazard_k")
    for x in np.arange(-18, -9, 2):
        m.box(x, -14.4, 5, x + 1, -14, 6, "hazard")
    m.tube(13, 5, 4, 16, 4, "rusty")                             # mud drum
    for z in (4, 8, 12, 15.2):
        m.tube(13, 5, z, z + 0.8, 4.4, "rust2")
    m.tube(13, 5, 15.4, 16, 3.5, "gunmetal2")
    m.dot(12, 4, 16.2, "bare_metal", 0.6)
    pts = [(13, 1, 13), (11, -2.5, 15), (7, -4, 12), (5.4, -3, 8)]
    for a, b in zip(pts, pts[1:]):
        m.bar(a, b, 0.8, "dark")
    for z in np.arange(5, 70, 2):                                # a ladder up the east leg
        k = foot(z)
        m.box(12 * k + 1.2, -10 * k - 0.6, z, 12 * k + 3.4, -10 * k - 0.1, z + 0.5, "steel2")
    m.bar((15.4, -10.4, 4), (12 * 0.26 + 3.4, -2.8, 70), 0.35, "steel2")
    m.bar((0, 0, 79), (0, 0, 83), 0.5, "steel")
    m.dot(0, 0, 83.4, "lamp_red", 0.8)
    rust_on(m, 3)
    return m


def belt():
    m = model("belt", 76, 16, 34)
    rise = lambda x: 6 + 22 * (x + 35) / 69
    for y in (-4.5, 4.5):                                        # two lattice girders
        m.bar((-35, y, 6.6), (34, y, 28.6), 0.8, "opt_yellow2")
        m.bar((-33, y, 4.4), (34, y, 25.6), 0.6, "opt_yellow2")
        for i, x in enumerate(np.arange(-32, 33, 3.0)):
            m.bar((x, y, rise(x) + (0.4 if i % 2 else -2.4)), (x + 3, y, rise(x + 3) + (-2.4 if i % 2 else 0.4)), 0.4, "opt_yellow2")
    for x in np.arange(-33, 34, 3.0):                            # rollers
        m.bar((x, -4, rise(x) - 0.4), (x, 4, rise(x) - 0.4), 0.6, "steel2")
        m.dot(x, -4.9, rise(x) - 0.2, "bare_metal", 0.5)
    rnd = random.Random(9)
    for k, x in enumerate(np.arange(-35, 35, 0.5)):              # the belt, cleated, its edges turned up
        z = rise(x)
        m.box(x, -4, z, x + 0.5, 4, z + 0.75, "dark" if k % 12 else "gunmetal")
        for y in (-4, 3.5):
            m.box(x, y, z, x + 0.5, y + 0.5, z + 1.5, "dark")
    for _ in range(74):                                          # ore riding up it
        x = rnd.uniform(-33, 32)
        q = rnd.uniform(0.6, 1.35)
        m.ellipsoid((x, rnd.uniform(-2.2, 2.2), rise(x) + 0.8 + q * 0.5), (q * 1.1, q, q * 0.85), rnd.choice(("rock2", "rock3", "ochre2", "rock3")))
    for x in (-24, -2, 20):
        zt = rise(x)
        for y in (-5, 5):
            m.bar((x - 3, y, 0), (x, y, zt), 0.75, "steel2")
            m.bar((x + 3, y, 0), (x, y, zt), 0.75, "steel2")
            if zt > 12:
                for t in (0.35, 0.65):
                    m.bar((x - 3 * (1 - t), y, zt * t), (x + 3 * (1 - t), y, zt * t), 0.45, "steel2")
            for s in (-3, 3):
                m.box(x + s - 1.4, y - 1.2, 0, x + s + 1.4, y + 1.2, 0.8, "gunmetal2")
            m.dot(x, y * 1.12, zt - 0.4, "bare_metal", 0.7)
    m.box(-38, -7, 0, -26, 7, 10, "opt_iron")                    # the hopper
    for x in (-37.8, -34, -30, -26.6):
        m.box(x, -7.5, 0, x + 0.6, -7, 10, "gunmetal")
    m.box(-36.6, -7.4, 3, -31.4, -7, 7.4, "gunmetal2")
    for z in (3.6, 4.8, 6):
        m.box(-36, -7.5, z, -32, -7.2, z + 0.5, "dark")
    m.box(-37, -6, 10, -27, 6, 13, "rusty")
    m.box(-38, -7, 12, -26, 7, 13, "rusty")
    m.box(-38, -7, 12.5, -26, 7, 13, "rust2")
    m.box(-35.5, -4.5, 9, -28.5, 4.5, 13.2, 0)
    m.box(-35.5, -4.5, 9, -28.5, 4.5, 9.5, "dark")
    for _ in range(26):
        q = rnd.uniform(0.7, 1.5)
        m.ellipsoid((rnd.uniform(-34.5, -29.5), rnd.uniform(-3.4, 3.4), 10 + rnd.uniform(0, 1.4)), (q, q, q), rnd.choice(("rock2", "rock3", "ochre2")))
    m.bar((33.6, -4, 28.6), (33.6, 4, 28.6), 1.5, "gunmetal")    # the head drum
    m.box(33, -6.5, 29.6, 34.4, -5.2, 31, "lamp_amber")
    m.box(32.6, -6.7, 29, 34.8, -5, 29.6, "gunmetal2")
    rust_on(m, 9)
    return m


def heap():
    m = model("heap", 40, 30, 20)
    x, y, z = grids(m)
    n = finer.noise3(m.g.shape, 3.2 / m.f, 15)
    d = np.sqrt((x / 19) ** 2 + (y / 14) ** 2)
    solid = z < 18 * (1 - d) + (n - 0.5) * 4
    m.fill(solid, "rock3")
    m.fill(solid & (n > 0.56), "rock2")
    m.fill(solid & (n < 0.36), "ter_dirt2")
    rnd = random.Random(15)
    h = np.where(solid.any(axis=2), m.sz - np.argmax(solid[:, :, ::-1], axis=2), 0) * m.f
    for k in range(330):                                         # broken stone all over it, the big ones rolled down
        a, t = rnd.uniform(0, TAU), rnd.uniform(0, 1) ** 0.6
        px, py = math.cos(a) * 18 * t, math.sin(a) * 13 * t
        i, j = int(px / m.f + m.sx / 2), int(py / m.f + m.sy / 2)
        q = rnd.uniform(0.6, 1.0) + 1.1 * (rnd.random() < 0.16 + 0.3 * (t > 0.8))
        near = n[i, j, min(m.sz - 1, max(0, int(h[i, j] / m.f) - 1))]
        tones = ("ter_dirt2", "ter_dirt2", "rock4") if near < 0.36 else ("rock2", "rock1", "rock3") if near > 0.56 else ("rock3", "rock4", "rock2")
        g, X, Y, Z = m.near((px - q - 1, py - q - 1, max(0, h[i, j] - 2)), (px + q + 1, py + q + 1, min(18.6, h[i, j] + q + 1)))
        b = rnd.uniform(0, 3)
        dx, dy = (X - px) * math.cos(b) + (Y - py) * math.sin(b), (Y - py) * math.cos(b) - (X - px) * math.sin(b)
        m.put(g, np.abs(dx) / q + np.abs(dy) / (q * 0.8) * 0.8 + np.abs(Z - h[i, j]) / (q * 0.9) * 0.7 < 1.25, rnd.choice(tones))
    m.soft = False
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
# two posts and the beam across them, the beam last: it laps over both
SPANS = {"vx_wd_scrapgate": [(None, -29.5, None, None, None, 40), (29.5, None, None, None, None, 40), (-31, 31, None, None, 25, 40), (None, None, None, None, 39, None)],
         "vx_wd_bgate": [(None, -33, None, None, None, 39), (33, None, None, None, None, 39), (-35, 35, None, None, 29, 39), (None, None, None, None, 38, None)]}


def main():
    want = sys.argv[1:]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_wd_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        kind = n.split("_")[2]
        if n in SPANS:
            finer.export_cut(m, n, boxes=SPANS[n], only_seen=True)
        elif kind in CUTS:
            finer.export_cut(m, n, CUTS[kind], only_seen=True)
        else:
            m.export(n, blend=False, preview=False)
            print(n, "%dx%dx%d" % m.g.shape)
        if kind in HIGH and m.sz * m.f > HIGH[kind]:
            sys.exit("%s: %.1f tall, it was %.1f" % (n, m.sz * m.f, HIGH[kind]))


if __name__ == "__main__":
    main()
