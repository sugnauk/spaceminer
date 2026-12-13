"""Beltbreaker planet-surface kit (voxel), v0.29 planet landings. Run from the
repo root:

    python3 art/voxel/pipeline/terrain.py [--fast]

The ground itself is not a model: each site's terrain is generated on the GPU
as a voxel column map (godot/shaders/terrain_gen.gdshader) from the terrain
materials this kit adds to the palette (voxlib.MATERIALS, ter_grass1 ..
ter_sand: meadow grass, soil, scree, poured concrete, Selka regolith, basalt,
dust and scorch). Cliffs show rock strata from rock1-4 below a lip of the top
material (voxel.gdshader strata_lo / strata_hi).

These are the props that stand on it, at the same 1.5 wu voxel as ships,
stations and people (never scaled up into chunky blocks):

vx_ter_shop        landing-zone shop: glass front, canopy, rooftop plant and sign band
vx_ter_hab         ground hab: a rounded module on a plinth, airlock door, roof solar
vx_ter_lamp        lamp post for plazas and pads
vx_ter_mast        lattice comms mast with a dish and a red beacon
vx_ter_solar       solar array on legs
vx_ter_tanks       pair of storage tanks with pipework
vx_ter_tree_0      broadleaf tree (Terra)
vx_ter_tree_1      conifer (Terra)
vx_ter_bush        low shrub (Terra)
vx_ter_grass       tall grass tuft (Terra)
vx_ter_boulder_0/1 mossy boulders (Terra)
vx_ter_rock_l0..2  angular moon rocks with dust tops (Selka)
vx_ter_ore_0/1     ore node: rock with mineral crystals (tinted per ore by the game)
vx_ter_debris_0..2 crash debris: torn, scorched hull plates half buried
vx_ter_scrapwall   Rustbanner barricade of welded scrap with a rag banner
vx_ter_scrap_crate Rustbanner supply crate (cover)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402


def noise3(shape, scale, seed):
    """Smooth value noise in 0..1 over a grid (trilinear on a coarse lattice)."""
    rng = np.random.default_rng(seed)
    sx, sy, sz = shape
    gx, gy, gz = int(sx / scale) + 2, int(sy / scale) + 2, int(sz / scale) + 2
    lat = rng.random((gx, gy, gz))
    x = np.arange(sx)[:, None, None] / scale
    y = np.arange(sy)[None, :, None] / scale
    z = np.arange(sz)[None, None, :] / scale
    x0, y0, z0 = np.floor(x).astype(int), np.floor(y).astype(int), np.floor(z).astype(int)
    fx, fy, fz = x - x0, y - y0, z - z0
    fx, fy, fz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)

    def L(i, j, k):
        return lat[x0 + i, y0 + j, z0 + k]
    c00 = L(0, 0, 0) * (1 - fx) + L(1, 0, 0) * fx
    c10 = L(0, 1, 0) * (1 - fx) + L(1, 1, 0) * fx
    c01 = L(0, 0, 1) * (1 - fx) + L(1, 0, 1) * fx
    c11 = L(0, 1, 1) * (1 - fx) + L(1, 1, 1) * fx
    c0 = c00 * (1 - fy) + c10 * fy
    c1 = c01 * (1 - fy) + c11 * fy
    return c0 * (1 - fz) + c1 * fz


def grid(m):
    x, y, z = m._grid()
    return np.broadcast_arrays(x, y, z)


# ------------------------------------------------------------- buildings


def shop():
    m = V.Model(80, 40, 28)
    x, y, z = grid(m)
    # plinth and a step up to the doors
    m.box(-39.5, -19.5, 0, 39.5, 19.5, 1.5, "ter_conc2")
    m.box(-38, -16, 2, 38, 18, 18, "white")
    # base course and corner pillars
    m.box(-38, -16, 2, 38, -15, 3.5, "gunmetal")
    for px in (-38, -13, 12, 37):
        m.box(px, -16.5, 2, px + 1.5, 18, 19, "white2")
    # shop front: tall glass between the pillars, two doors with lit transoms
    for x0, x1 in ((-36, -14), (-11, 11), (14, 36)):
        m.box(x0, -16.4, 4, x1, -15.5, 14, "glass")
        for mx in range(x0 + 5, x1, 6):
            m.box(mx, -16.6, 4, mx + 0.6, -15.5, 14, "steel2")
        m.box(x0, -16.6, 14, x1, -15.5, 15, "steel")
    m.box(-4, -16.6, 2, 4, -15, 12, "dark")
    m.box(-4, -16.8, 12, 4, -15, 13.5, "window")
    # the canopy over the front, with lamps along its edge
    m.box(-39, -21, 15, 39, -14, 16.5, "white2")
    m.box(-39, -21.5, 15, 39, -20.5, 17, "orange")
    for lx in range(-34, 36, 9):
        m.box(lx, -20.8, 14.4, lx + 2, -19.5, 15, "lamp_white")
    # roof: parapet, plant units, vents and the sign band facing the plaza
    m.box(-38, -16, 18, 38, 18, 19, "white2")
    m.box(-38, -16, 19, 38, -15, 20.5, "white")
    m.box(-38, 17, 19, 38, 18, 20.5, "white")
    for cx in (-26, 4, 24):
        m.box(cx - 5, 2, 19, cx + 5, 12, 23, "steel")
        m.cylinder((cx, 7, 23), 3.0, 0.8, "z", "gunmetal")
        m.cylinder((cx, 7, 23.3), 2.2, 0.8, "z", "dark")
    for vx in range(-34, 36, 7):
        m.box(vx, -12, 19, vx + 2, -9, 20.5, "pipe")
    m.box(-20, -17, 20.5, 20, -14.5, 26, "gunmetal2")
    m.box(-19, -17.4, 21.5, 19, -16.6, 25, "teal")
    m.box(-17, -17.6, 22.5, 17, -17, 24, "teal_glow")
    m.anchor("door", 0, -17, 0)
    m.anchor("lights", 0, -19, 15)
    return m


def hab():
    m = V.Model(84, 36, 24)
    x, y, z = grid(m)
    m.box(-41.5, -17.5, 0, 41.5, 17.5, 2, "ter_conc2")
    # a long rounded module: elliptical section along x
    body = ((y / 15.5) ** 2 + ((z - 2) / 17.0) ** 2 <= 1.0) & (np.abs(x) <= 36) & (z >= 2)
    m.fill(body, "white")
    shell = body & ((y / 14.0) ** 2 + ((z - 2) / 15.5) ** 2 > 1.0)
    # ribs every few voxels and an orange band at the waist
    m.fill(shell & (np.mod(np.floor(x + 100), 8) < 1.2), "white2")
    m.fill(body & (np.abs(z - 9) < 0.8) & (y < 0), "orange")
    # end caps
    for sx in (-1, 1):
        cap = ((y / 14) ** 2 + ((z - 2) / 15.5) ** 2 <= 1.0) & (np.abs(x - sx * 37.5) <= 1.5) & (z >= 2)
        m.fill(cap, "gunmetal")
    # windows along the front, lit
    for wx in range(-31, 32, 7):
        win = (np.abs(x - wx - 1.5) <= 1.5) & (z >= 11) & (z <= 13.5) & (y < -11) & body
        m.fill(win & ~((y / 13.0) ** 2 + ((z - 2) / 14.5) ** 2 <= 1.0), "window_dim")
    # airlock: a boxy porch with a door and a lamp
    m.box(-6, -17.5, 2, 6, -11, 12, "white2")
    m.box(-4, -17.8, 2, 4, -16, 10, "dark")
    m.box(-4, -18, 10, 4, -16, 11, "lamp_amber")
    m.box(-6, -17.6, 12, 6, -11, 13, "orange")
    # roof solar and a whip antenna
    for sx in (-24, -8, 8):
        m.box(sx, -6, 17.5, sx + 13, 6, 18.5, "solar")
        m.fill((np.abs(x - sx - 6.5) < 6.5) & (np.abs(y) < 6) & (np.abs(z - 18) < 0.6) & (np.mod(np.floor(x), 3) == 0), "solar_line")
    m.box(28, 2, 14, 29, 3, 23, "steel")
    m.box(27.5, 1.5, 23, 29.5, 3.5, 24, "lamp_red")
    m.anchor("door", 0, -18, 0)
    return m


def lamp():
    m = V.Model(8, 8, 32)
    m.cylinder((0, 0, 0), 2.6, 1.5, "z", "gunmetal")
    m.cylinder((0, 0, 1.5), 1.0, 26, "z", "steel2")
    m.box(-2.5, -1.2, 26.5, 2.5, 1.2, 28, "gunmetal")
    m.box(-2, -1, 25.5, 2, 1, 26.5, "lamp_white")
    m.box(-0.5, -0.5, 28, 0.5, 0.5, 30, "steel")
    m.anchor("lamp", 0, 0, 26)
    return m


def mast():
    m = V.Model(22, 22, 56)
    x, y, z = grid(m)
    m.box(-9, -9, 0, 9, 9, 2, "ter_conc2")
    # four legs tapering up, with cross braces
    for sx in (-1, 1):
        for sy in (-1, 1):
            for zz in range(2, 46):
                k = 1.0 - (zz - 2) / 60.0
                px, py = sx * 7.0 * k, sy * 7.0 * k
                m.box(px - 0.6, py - 0.6, zz, px + 0.6, py + 0.6, zz + 1, "steel")
    for zz in range(6, 46, 7):
        k = 1.0 - (zz - 2) / 60.0
        r = 7.0 * k
        ring = (np.maximum(np.abs(x), np.abs(y)) <= r + 0.6) & (np.maximum(np.abs(x), np.abs(y)) >= r - 0.6) & (np.abs(z - zz) < 0.6)
        m.fill(ring, "orange" if (zz // 7) % 2 else "white")
    m.cylinder((0, 0, 45), 1.0, 9, "z", "steel2")
    # a dish facing south-east and the beacon
    dish = (((x - 2) ** 2 + (y + 3) ** 2) <= 16) & (np.abs(z - 40 - 0.25 * (x - 2) + 0.25 * (y + 3)) < 1.0)
    m.fill(dish, "white2")
    m.box(-1, -1, 54, 1, 1, 55.5, "lamp_red")
    m.anchor("lamp", 0, 0, 55)
    return m


def solar():
    m = V.Model(54, 22, 12)
    x, y, z = grid(m)
    for lx in (-22, 0, 22):
        m.box(lx - 0.6, -1, 0, lx + 0.6, 1, 6, "steel2")
    # a tilted panel facing south (towards the camera and the sun's arc)
    panel = (np.abs(x) <= 26) & (np.abs(y) <= 9) & (np.abs(z - (7 + y * 0.32)) < 0.7)
    m.fill(panel, "solar")
    m.fill(panel & ((np.mod(np.floor(x + 100), 4) == 0) | (np.mod(np.floor(y + 100), 6) == 0)), "solar_line")
    m.fill(panel & (np.abs(x) > 25.2), "steel")
    return m


def tanks():
    m = V.Model(42, 28, 28)
    m.box(-20.5, -13.5, 0, 20.5, 13.5, 1.5, "ter_conc2")
    for cx, mat in ((-10, "white"), (10, "white2")):
        m.cylinder((cx, 2, 1.5), 8.5, 20, "z", mat)
        m.cylinder((cx, 2, 21.5), 8.5, 2, "z", "steel", r2=4.0)
        m.cylinder((cx, 2, 9), 8.7, 1.5, "z", "orange")
        m.cylinder((cx, 2, 16), 8.7, 0.8, "z", "steel2")
        m.box(cx - 0.8, -7.2, 3, cx + 0.8, -6.5, 20, "hazard_k")
    m.box(-12, -10, 2, 12, -8.5, 3.5, "pipe")
    m.box(-1, -10, 2, 1, -6, 12, "pipe")
    m.box(-2, -11, 10, 2, -9, 13, "copper")
    m.anchor("lights", 0, -10, 13)
    return m


# ------------------------------------------------------------- nature


def blob(m, centre, radii, seed, rough=0.35, scale=4.0):
    """Mask of a noisy ellipsoid (rocks, canopies)."""
    x, y, z = grid(m)
    n = noise3(m.g.shape, scale, seed)
    d = ((x - centre[0]) / radii[0]) ** 2 + ((y - centre[1]) / radii[1]) ** 2 + ((z - centre[2]) / radii[2]) ** 2
    return d <= 1.0 - rough + rough * 2.0 * n


def tree_broad(seed=3):
    m = V.Model(36, 36, 46)
    x, y, z = grid(m)
    rng = np.random.default_rng(seed)
    # trunk with a flared base and three limbs
    m.fill((x ** 2 + y ** 2 <= (2.6 + 2.0 * np.exp(-z / 2.5)) ** 2) & (z < 24), "bark")
    m.fill((x ** 2 + y ** 2 <= 1.2) & (z < 24) & (np.mod(np.floor(z), 4) == 0), "bark2")
    for a in (0.3, 2.4, 4.4):
        for t in np.linspace(0, 1, 30):
            px, py, pz = math.cos(a) * 9 * t, math.sin(a) * 9 * t, 16 + 10 * t
            m.box(px - 1, py - 1, pz, px + 1, py + 1, pz + 1, "bark")
    # canopy: clumps of leaves, lighter on top
    can = np.zeros(m.g.shape, bool)
    for i in range(7):
        a = rng.random() * math.tau
        r = rng.random() * 8
        c = (math.cos(a) * r, math.sin(a) * r, 29 + rng.random() * 8)
        can |= blob(m, c, (9 + rng.random() * 3, 9 + rng.random() * 3, 7 + rng.random() * 2), seed + i, 0.3, 3.0)
    n = noise3(m.g.shape, 2.5, seed + 40)
    m.fill(can & (n < 0.4), "leaf2")
    m.fill(can & (n >= 0.4), "leaf1")
    m.fill(can & (z > 34) & (n > 0.55), "leaf3")
    return m


def tree_pine(seed=5):
    m = V.Model(28, 28, 52)
    x, y, z = grid(m)
    r = np.hypot(x, y)
    m.fill((r <= 1.8) & (z < 14), "bark")
    n = noise3(m.g.shape, 2.0, seed)
    # stacked skirts of needles, each drooping at its rim
    for k, (z0, rad) in enumerate(((10, 12.5), (18, 10.5), (25, 8.5), (32, 6.5), (38, 4.5), (43, 2.6))):
        cone = (r <= rad * (1.0 - (z - z0) / 9.0) + n * 1.6 - 0.8) & (z >= z0 - r * 0.25) & (z <= z0 + 9)
        m.fill(cone, "pine1" if k % 2 else "pine2")
    m.fill((r <= 1.0) & (z >= 44) & (z < 49), "pine1")
    m.fill((m.g == V.M["pine1"]) & (n > 0.62) & (z > 20), "leaf2")
    return m


def bush(seed=7):
    m = V.Model(18, 16, 10)
    x, y, z = grid(m)
    b = blob(m, (0, 0, 3.5), (8, 7, 5.5), seed, 0.35, 2.5)
    n = noise3(m.g.shape, 2.0, seed + 1)
    m.fill(b & (n < 0.45), "leaf2")
    m.fill(b & (n >= 0.45), "leaf1")
    m.fill(b & (z > 5) & (n > 0.6), "leaf3")
    m.fill(b & (n > 0.8) & (z > 4), "ter_flower")
    return m


def grass(seed=9):
    m = V.Model(12, 12, 8)
    rng = np.random.default_rng(seed)
    for i in range(34):
        px, py = rng.normal(0, 2.6, 2)
        h = int(3 + rng.random() * 5)
        mat = ["ter_grass1", "ter_grass2", "ter_tip", "leaf1"][int(rng.random() * 4)]
        m.box(px - 0.5, py - 0.5, 0, px + 0.5, py + 0.5, h, mat)
    return m


def boulder(seed, size):
    s = size
    m = V.Model(int(s * 2.4), int(s * 2.0), int(s * 1.5))
    x, y, z = grid(m)
    b = blob(m, (0, 0, s * 0.35), (s * 1.1, s * 0.9, s * 0.9), seed, 0.28, 4.0) & (z >= 0)
    n = noise3(m.g.shape, 3.0, seed + 3)
    m.fill(b & (n < 0.33), "rock3")
    m.fill(b & (n >= 0.33) & (n < 0.6), "rock1")
    m.fill(b & (n >= 0.6), "rock4")
    h = m.heights()
    top = (h > s * 0.6)
    m.paint_top(top & (noise3((m.sx, m.sy, 1), 3.0, seed + 5)[:, :, 0] > 0.42), "ter_moss", depth=2)
    return m


def moon_rock(seed, size):
    s = size
    m = V.Model(int(s * 2.4), int(s * 2.0), int(s * 1.4))
    x, y, z = grid(m)
    rng = np.random.default_rng(seed)
    inside = np.ones(m.g.shape, bool) & (z >= 0)
    # a convex chunk cut by random planes: hard faceted edges, not round
    for i in range(14):
        a, b = rng.random() * math.tau, rng.random() * 0.9 + (0.6 if i % 4 == 0 else 0.0)
        nrm = np.array([math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)])
        d = s * (0.7 + 0.3 * rng.random())
        inside &= (x * nrm[0] + y * nrm[1] * 1.15 + (z - s * 0.15) * nrm[2] * 1.9) <= d
    n = noise3(m.g.shape, 3.0, seed + 1)
    m.fill(inside & (n < 0.4), "ter_basalt")
    m.fill(inside & (n >= 0.4), "rock2")
    m.fill(inside & (n >= 0.7), "rock1")
    h = m.heights()
    m.paint_top((h > 0) & (noise3((m.sx, m.sy, 1), 2.5, seed + 2)[:, :, 0] > 0.45), "ter_dust", depth=1)
    return m


def ore_node(seed, size):
    s = size
    m = V.Model(int(s * 2.2), int(s * 2.2), int(s * 1.9))
    x, y, z = grid(m)
    rng = np.random.default_rng(seed)
    base = blob(m, (0, 0, 0), (s * 0.95, s * 0.85, s * 0.55), seed, 0.3, 3.0) & (z >= 0)
    n = noise3(m.g.shape, 2.5, seed + 2)
    m.fill(base & (n < 0.5), "rock3")
    m.fill(base & (n >= 0.5), "rock2")
    m.fill(base & (n > 0.72), V.TINT_VEIN)
    # crystal spires: tilted hexagonal prisms with glowing cores
    for i in range(7):
        a = rng.random() * math.tau
        r0 = rng.random() * s * 0.45
        cx, cy = math.cos(a) * r0, math.sin(a) * r0
        tilt = (math.cos(a) * 0.35, math.sin(a) * 0.35)
        length = s * (0.8 + rng.random() * 0.8)
        rad = 1.3 + rng.random() * 1.6
        for zz in np.arange(0, length, 0.5):
            px, py = cx + tilt[0] * zz, cy + tilt[1] * zz
            k = 1.0 if zz < length - rad * 1.5 else max(0.15, (length - zz) / (rad * 1.5))
            hexr = np.maximum(np.abs(x - px) * 0.866 + np.abs(y - py) * 0.5, np.abs(y - py))
            m.fill((hexr <= rad * k) & (np.abs(z - (s * 0.25 + zz)) < 0.5), V.TINT_CRYSTAL)
    return m


def debris(seed):
    m = V.Model(30, 22, 12)
    x, y, z = grid(m)
    rng = np.random.default_rng(seed)
    n = noise3(m.g.shape, 3.0, seed)
    # torn plates sticking out of the ground at angles
    for i in range(3):
        a = rng.random() * math.pi
        c = rng.normal(0, 4, 2)
        tilt = 0.4 + rng.random() * 0.9
        u = (x - c[0]) * math.cos(a) + (y - c[1]) * math.sin(a)
        v = -(x - c[0]) * math.sin(a) + (y - c[1]) * math.cos(a)
        plate = (np.abs(u) < 9 - i * 2) & (np.abs(v - z * tilt * 0.5) < 1.0 + 0.6 * i) & (z < 8 + rng.random() * 3)
        plate &= n + 0.25 * np.abs(u) / 9 < 0.85        # torn edges
        m.fill(plate, ["gunmetal", "steel2", "opt_iron"][i % 3])
        m.fill(plate & (np.abs(v) < 0.6) & (np.mod(np.floor(u + 50), 5) < 1), "steel")
    solid = m.g != 0
    m.fill(solid & (n > 0.6), "ter_scorch")
    m.fill(solid & (n < 0.2), "orange2")
    # a clod of earth thrown up round the foot
    m.fill(blob(m, (0, 0, 0), (11, 8, 2.5), seed + 9, 0.4, 3.0) & (z >= 0), "ter_dirt2", only_empty=True)
    return m


def scrapwall(seed=51):
    """Rustbanner barricade: welded scrap plates, a rail on top, a rag banner."""
    m = V.Model(36, 12, 16)
    x, y, z = grid(m)
    rng = np.random.default_rng(seed)
    n = noise3(m.g.shape, 3.0, seed)
    mats = ["olive", "rusty", "ochre2", "olive2", "opt_iron"]
    for i in range(5):
        x0 = -17 + i * 7 + rng.random() * 1.5
        h = 9 + rng.random() * 4
        lean = rng.random() * 0.25 - 0.12
        plate = (x >= x0) & (x <= x0 + 7.5) & (np.abs(y - z * lean) <= 1.2 + (i % 2) * 0.6) & (z < h)
        plate &= n < 0.82
        m.fill(plate, mats[i % len(mats)])
        m.fill(plate & (np.abs(x - x0 - 3.7) < 0.5), "rusty")
    m.box(-17.5, -0.6, 10, 17.5, 0.6, 11, "steel2")
    for sx in (-12, 2, 14):
        m.box(sx, -0.6, 11, sx + 0.8, 0.6, 14, "steel")
    m.box(-6, -1.4, 6, 0, -0.9, 12, "banner")
    m.box(-6, -1.6, 9, 0, -1.1, 10, "green_glow_dim")
    m.fill((m.g == 0) & (z < 2) & (np.abs(y) < 5) & (n > 0.5), "ter_dirt2")
    return m


def scrap_crate(seed=53):
    m = V.Model(20, 16, 14)
    m.box(-9, -7, 0, 9, 7, 11, "olive2")
    m.box(-9.3, -7.3, 0, 9.3, 7.3, 1.5, "rusty")
    m.box(-9.3, -7.3, 9.5, 9.3, 7.3, 11, "rusty")
    for sx in (-9.3, 8.3):
        m.box(sx, -7.3, 0, sx + 1, 7.3, 11, "ochre2")
    m.box(-3, -7.6, 4, 3, -7, 7, "ochre")
    m.box(-1, -7.8, 5, 1, -7.4, 6, "green_glow")
    m.box(-6, -5, 11, 2, 3, 13, "olive")
    return m


def main():
    fast = "--fast" in sys.argv
    kw = dict(blend=not fast, preview=not fast)
    shop().export("vx_ter_shop", **kw)
    hab().export("vx_ter_hab", **kw)
    lamp().export("vx_ter_lamp", **kw)
    mast().export("vx_ter_mast", **kw)
    solar().export("vx_ter_solar", **kw)
    tanks().export("vx_ter_tanks", **kw)
    tree_broad(3).export("vx_ter_tree_0", **kw)
    tree_pine(5).export("vx_ter_tree_1", **kw)
    bush(7).export("vx_ter_bush", **kw)
    grass(9).export("vx_ter_grass", **kw)
    boulder(11, 10).export("vx_ter_boulder_0", **kw)
    boulder(13, 6).export("vx_ter_boulder_1", **kw)
    moon_rock(21, 11).export("vx_ter_rock_l0", **kw)
    moon_rock(23, 7).export("vx_ter_rock_l1", **kw)
    moon_rock(25, 4.5).export("vx_ter_rock_l2", **kw)
    ore_node(31, 11).export("vx_ter_ore_0", **kw)
    ore_node(33, 9).export("vx_ter_ore_1", **kw)
    for i in range(3):
        debris(41 + i).export("vx_ter_debris_%d" % i, **kw)
    scrapwall().export("vx_ter_scrapwall", **kw)
    scrap_crate().export("vx_ter_scrap_crate", **kw)


if __name__ == "__main__":
    main()
