"""Trees, bushes, grass, boulders, moon rocks, ore nodes and crash debris for
open planet ground, in fine voxels (see finer.py). Placed by
godot/src/planets/surface_gen.gd; godot/src/art/lively.gd picks the variant
and the pose.

Run from the repo root:
    python3 art/voxel/pipeline/nature.py [names or prefix*] [--fast]

| Model | What |
|---|---|
| vx_ter_tree_0, _v2, _v3 | broadleaf trees: round, tall and split, autumn-tipped |
| vx_ter_tree_1, _v2 | conifers: full and thin |
| vx_ter_bush, _v2 | shrubs, one in flower, one with berries |
| vx_ter_grass, _v2 | grass tufts, one with seed heads |
| vx_ter_boulder_0/1 | boulders, big and small: mossy stone |
| vx_ter_boulder_0/1_<style> | the same for sand, ash and snow ground |
| vx_ter_rock_l0..2 | moon rocks: hard facets, dust on the ledges |
| vx_ter_ore_0/1 | ore node: rock split open on crystals (tinted by the game) |
| vx_ter_debris_0..2 | crash debris: bent hull plate, ribs and wiring in thrown earth |

Plants also export poses `<name>_w0` and `<name>_w1`, leaning a little west
and east: the game swaps them for the wind. A lean moves whole layers, more
towards the top, so the foot never slides.

Footprints match the first versions, so collisions and placement carry over.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import M, V  # noqa: E402
from finer import noise3  # noqa: E402

TINT_VEIN, TINT_CRYSTAL = M["vein"], M["crystal"]


def noise(m, scale, seed):
    """Smooth 0..1 noise, scale in world voxels."""
    return noise3(m.g.shape, scale * 2.0, seed)


def tops(solid):
    """Cells with open air above them."""
    return solid & ~np.concatenate([solid[:, :, 1:], np.zeros_like(solid[:, :, :1])], axis=2)


# ---------------------------------------------------------------- plants


def foliage(m, clumps, mats, seed, ragged=0.42):
    """Leaf clumps ((x, y, z), r): each one dark underneath, its own tone in
    the middle and lit on top, with a ragged edge and gaps between, so a
    crown reads as many boughs and not one ball."""
    X, Y, Z = m._grid()
    n = noise(m, 1.1, seed)
    rnd = random.Random(seed)
    for (c, r) in sorted(clumps, key=lambda q: q[0][2]):
        dx, dy, dz = (X - c[0]) / r, (Y - c[1]) / r, (Z - c[2]) / (r * 0.74)
        d = dx * dx + dy * dy + dz * dz + (n - 0.5) * ragged * 2
        on = d < 1.0
        k = rnd.random() * 0.22
        m.fill(on, mats[1])
        m.fill(on & (dz < -0.25 + k), mats[0])
        m.fill(on & (dz > 0.42 - k) & (n > 0.38), mats[2])
        m.fill(on & (dz > 0.62) & (n > 0.66), mats[3])


def boughs(m, foot, crown, n, seed, mat="bark", r=1.0):
    """Limbs from the top of the trunk out to `n` points; returns the points."""
    rnd = random.Random(seed)
    out = []
    for k in range(n):
        a = k * 2.399 + rnd.uniform(-0.3, 0.3)
        q = math.sqrt((k + 0.6) / n)
        p = (crown[0] + math.cos(a) * q * crown[3], crown[1] + math.sin(a) * q * crown[3] * 0.94,
             crown[2] + (1 - q * q) * crown[4] + rnd.uniform(-1.2, 1.2))
        mid = ((foot[0] * 2 + p[0]) / 3, (foot[1] * 2 + p[1]) / 3, (foot[2] + p[2]) / 2 - 1)
        m.bar(foot, mid, r, mat, r2=r * 0.7)
        m.bar(mid, p, r * 0.7, mat, r2=0.4)
        out.append(p)
    return out


def trunk(m, h, r, lean=(0, 0), seed=1):
    """A ridged trunk with roots that grip the ground."""
    X, Y, Z = m._grid()
    ox, oy = lean[0] * (Z / h) ** 1.4, lean[1] * (Z / h) ** 1.4
    a = np.arctan2(Y - oy, X - ox)
    q = np.hypot(X - ox, Y - oy)
    flare = r * (1.0 - 0.35 * Z / h) + 2.0 * np.exp(-Z / 2.2) * (0.7 + 0.5 * np.cos(a * 5 + seed))
    on = (q <= flare) & (Z < h)
    m.fill(on, "bark")
    m.fill(on & (np.sin(a * 7 + Z * 0.35 + seed) > 0.45) & (q > flare - 0.8), "bark2")


GREENS = ("pine1", "leaf2", "leaf1", "leaf3")


def tree_broad(v):
    """v 0: a round old tree. 1: taller, the trunk forked. 2: a wide crown
    with the first gold in it."""
    m = V.Model(38, 38, 48)
    if v == 1:
        trunk(m, 17, 2.4, (0.5, 0), 3)
        c = boughs(m, (0.5, 0, 15), (3.5, 1, 27, 10.0, 11), 11, 21, r=1.3)
        c += boughs(m, (0.5, 0, 14), (-6, -2, 22, 6.0, 6), 5, 23, r=1.2)
        foliage(m, [(p, 4.4 + (k % 3) * 0.7) for k, p in enumerate(c)], GREENS, 25)
    elif v == 2:
        trunk(m, 19, 2.8, (-1, 0.5), 5)
        c = boughs(m, (-1, 0.5, 17), (0, 0, 25, 13.4, 9), 17, 31, r=1.4)
        foliage(m, [(p, 4.0 + (k % 4) * 0.6) for k, p in enumerate(c)], ("leaf2", "leaf1", "leaf3", "ter_tip"), 35)
    else:
        trunk(m, 20, 2.6, (0.6, 0), 1)
        c = boughs(m, (0.6, 0, 18), (0.5, 0, 26, 12.2, 12), 17, 11, r=1.3)
        foliage(m, [(p, 4.4 + (k % 4) * 0.6) for k, p in enumerate(c)], GREENS, 15)
    return m


def tree_pine(v):
    """Tiers of drooping boughs round a straight trunk, each bough its own
    tongue of needles with the dark under it."""
    m = V.Model(28, 28, 54)
    X, Y, Z = m._grid()
    n = noise(m, 1.0, 5 + v)
    H = 50.0 if v == 0 else 46.0
    trunk(m, H - 3, 1.7, seed=2 + v)
    tiers = 9 if v == 0 else 7
    a, q = np.arctan2(Y, X), np.hypot(X, Y)
    for k in range(tiers):
        t = k / (tiers - 1.0)
        z0 = 9 + (H - 13) * t ** 0.93
        R = (12.6 if v == 0 else 10.2) * (1 - t) ** 0.85 + 1.6
        arms = max(5, int(11 - 6 * t))
        lobe = 0.80 + 0.20 * np.cos(a * arms + k * 1.7)
        reach = R * lobe + (n - 0.5) * 2.0
        top = z0 + 4.2 * (1 - q / np.maximum(reach, 0.1)) - q * 0.10 + 1.0
        low = z0 - 0.26 * q - 0.6
        on = (q < reach) & (Z < top) & (Z > low - 0.8)
        m.fill(on, "pine2")
        m.fill(on & (Z > top - 1.5), "pine1")
        m.fill(on & (Z > top - 0.8) & (lobe > 0.93) & (q > reach * 0.35), "leaf2")
        m.fill(on & (Z > top - 0.8) & (lobe > 0.965) & (q > reach * 0.7) & (n > 0.45), "leaf1")
    m.bar((0, 0, H - 3), (0, 0, H + 1.5), 0.9, "pine1", r2=0.35)
    return m


def bush(v):
    m = V.Model(20, 18, 12)
    rnd = random.Random(7 + v)
    for k in range(7):
        a = k * 0.9
        m.bar((0, 0, 0), (math.cos(a) * 5, math.sin(a) * 4, 5), 0.4, "bark2")
    c = [((0, 0, 5.6), 4.0)]
    for k in range(8):
        a = k * math.tau / 8 + 0.3
        c.append(((math.cos(a) * 5.0, math.sin(a) * 4.0, 3.0 + rnd.random() * 1.8), 2.6 + rnd.random() * 0.8))
    foliage(m, c, ("pine1", "leaf2", "leaf1", "leaf3") if v == 0 else ("pine2", "pine1", "leaf2", "leaf1"), 17 + v)
    h = m.heights()
    spots = [(i, j) for (i, j) in zip(*np.nonzero(h > 6))]
    rnd.shuffle(spots)
    for (i, j) in spots[:15]:
        x, y, z = (i + 0.5 - m.sx / 2) / 2, (j + 0.5 - m.sy / 2) / 2, h[i, j] / 2.0
        if v == 0:
            m.dot(x, y, z, "stencil", 0.75)
            m.dot(x, y, z + 0.5, "ter_flower", 0.4)
        else:
            m.dot(x, y, z, "war_red", 0.6)
    return m


def grass(v):
    """Blades that bend over at the tip, each its own arc."""
    m = V.Model(14, 14, 10)
    rnd = random.Random(9 + v)
    for i in range(95 if v == 0 else 70):
        a, q = rnd.uniform(0, math.tau), abs(rnd.gauss(0, 2.7))
        x, y = math.cos(a) * q, math.sin(a) * q
        h = rnd.uniform(3.0, 7.5) * (1 - q * 0.05)
        out = rnd.uniform(0.6, 2.4)
        mats = rnd.choice((("ter_grass3", "ter_grass1", "ter_tip"), ("leaf2", "leaf1", "ter_grass2"), ("ter_grass1", "ter_grass2", "ter_tip")))
        for k in range(int(h * 2)):
            t = k / (h * 2.0)
            m.box(x + math.cos(a) * out * t * t - 0.4, y + math.sin(a) * out * t * t - 0.4, k * 0.5,
                  x + math.cos(a) * out * t * t + 0.4, y + math.sin(a) * out * t * t + 0.4, k * 0.5 + 0.5, mats[min(2, int(t * 3))])
        if v and i % 5 == 0:
            m.bar((x + math.cos(a) * out, y + math.sin(a) * out, h), (x + math.cos(a) * (out + 0.4), y + math.sin(a) * (out + 0.4), h + 1.6), 0.5, "ter_sand")
    m.soft = False
    return m


def lean(m, s):
    """The same plant leaning by s fine cells at its top."""
    t = V.Model(m.sx / 2, m.sy / 2, m.sz / 2)
    top = max(1, int(m.heights().max()))
    for z in range(m.sz):
        d = int(round(s * min(1.0, z / top) ** 1.6))
        t.g[:, :, z] = np.roll(m.g[:, :, z], d, axis=0)
        if d > 0:
            t.g[:d, :, z] = 0
        elif d < 0:
            t.g[d:, :, z] = 0
    t.soft = m.soft
    return t


# ---------------------------------------------------------------- stone

# body (dark to light), the cover that lies on the ledges, how much of it
STONE = {
    "": (("rock3", "rock2", "rock1", "rock4"), "ter_moss", 0.50),
    "sand": (("ter_dirt2", "fabric_oat2", "ter_path", "ter_sand"), "ter_sand", 0.40),
    "ash": (("ter_scorch", "ter_basalt", "rock3", "ter_basalt"), "ter_rego2", 0.62),
    "snow": (("rock3", "rock2", "ter_rego1", "rock_ice"), "white", 0.18),
    "moon": (("rock3", "ter_basalt", "rock2", "ter_rego2"), "ter_dust", 0.34),
}


def facets(m, c, r, seed, n=16, squash=1.0):
    """Distance field of a stone broken by flat faces: < 0 inside."""
    X, Y, Z = m._grid()
    rng = np.random.default_rng(seed)
    d = np.full(m.g.shape, -1e9)
    for i in range(n):
        a = i * 2.399 + rng.random() * 0.5
        b = -0.15 + 1.35 * ((i + 0.5) / n) + rng.random() * 0.2
        nx, ny, nz = math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)
        off = 0.74 + 0.26 * rng.random()
        d = np.maximum(d, (X - c[0]) / r[0] * nx + (Y - c[1]) / r[1] * ny + (Z - c[2]) / (r[2] * squash) * nz - off)
    return d


def stone(style, seed, lumps, size, chips=0):
    """A boulder of one or more broken lumps: hard faces, a cleft, bedding
    lines, the ground's own cover lying on whatever is flat."""
    m = V.Model(*size)
    X, Y, Z = m._grid()
    body, cover, much = STONE[style]
    n, n2 = noise(m, 5.0, seed + 1), noise(m, 1.3, seed + 2)
    big = max(lumps, key=lambda q: q[1][0])
    solid = np.zeros(m.g.shape, bool)
    for k, (c, r) in enumerate(lumps):
        d = facets(m, c, r, seed + k * 7) + (n - 0.5) * 0.10 + (n2 - 0.5) * 0.07
        on = d < 0
        solid |= on
        # one tone a lump, darker at the foot, two bedding lines across it
        m.fill(on, body[2 if k % 2 == 0 else 1])
        dip = Z + X * 0.22 + Y * 0.12 + (n - 0.5) * 3
        band = np.mod(dip + seed, r[2] * 0.62)
        m.fill(on & (band < 0.55), body[0])
        m.fill(on & (band > r[2] * 0.42) & (n > 0.42), body[3])
        m.fill(on & (Z < 1.2 + n * 1.5), body[0])
    # a cleft through the biggest lump
    (cx, cy, _cz), (rx, _ry, rz) = big
    a = seed * 1.3
    off = (X - cx) * math.cos(a) + (Y - cy) * math.sin(a) + (n - 0.5) * 4 - rx * 0.22
    cleft = solid & (np.abs(off) < 0.45) & (Z > rz * 0.3)
    m.fill(cleft & (np.abs(off) < 0.3), 0)
    m.fill(cleft & (m.g > 0), body[0])
    solid = m.g > 0
    top = tops(solid) & (Z > 1.5)
    flat = top & np.roll(top | np.roll(solid, 1, 2), 1, 0) & np.roll(top | np.roll(solid, 1, 2), 1, 1)
    lie = flat & (n * 0.65 + n2 * 0.35 > much)
    m.fill(lie, cover)
    m.fill(np.roll(lie, -1, axis=2) & solid & (n > 0.45), cover)
    if style == "snow":                                  # it lies deep, and rounds off
        m.fill(np.roll(lie & (n2 > 0.3), 1, axis=2) & ~solid, cover)
    elif style == "":
        m.fill(lie & (n2 > 0.62), "leaf2")
        m.fill(lie & (n2 < 0.36), "ter_grass2")
    rnd = random.Random(seed)
    for k in range(chips):                               # chips it has shed
        b = rnd.uniform(0, math.tau)
        px, py = math.cos(b) * size[0] * 0.44, math.sin(b) * size[1] * 0.43
        q = facets(m, (px, py, 0.2), (rnd.uniform(1.0, 1.9),) * 2 + (1.5,), seed + 50 + k, 9)
        m.fill((q < 0) & (m.g == 0), body[1 + k % 3])
    m.soft = False
    return m


def boulder(big, style, seed):
    if big:
        lumps = [((-1.5, 0.8, 2.6), (9.4, 7.8, 9.6)), ((6.6, -3.0, 1.0), (4.6, 4.0, 5.0)), ((-7.2, -4.2, 0.4), (3.6, 3.2, 3.6))]
        return stone(style, seed, lumps, (26, 22, 15), 5)
    lumps = [((-0.8, 0.5, 1.4), (6.0, 5.0, 6.0)), ((4.3, -2.0, 0.4), (2.7, 2.4, 2.8))]
    return stone(style, seed, lumps, (16, 14, 9), 3)


def moon_rock(k):
    if k == 0:
        return stone("moon", 21, [((-2.0, 0.5, 1.6), (10.2, 8.6, 10.5)), ((7.6, -2.8, 0.6), (4.8, 4.6, 5.6))], (28, 24, 15), 6)
    if k == 1:
        return stone("moon", 23, [((-0.5, 0.4, 1.0), (7.0, 5.8, 6.8)), ((5.2, -2.6, 0.2), (2.6, 2.4, 2.4))], (18, 16, 9), 3)
    return stone("moon", 25, [((0, 0, 0.8), (4.6, 4.0, 4.6))], (12, 11, 6), 2)


def ore_node(v):
    """A rock split open on a nest of crystals: six-sided prisms with cut
    tips, every size, leaning out of the break."""
    s = 11 if v == 0 else 9
    m = stone("moon", 31 + v, [((0, 1.0, -0.4), (s * 1.0, s * 0.9, s * 0.66)), ((-s * 0.6, -s * 0.3, 0), (s * 0.42, s * 0.4, s * 0.42))],
              (s * 2.2, s * 2.2, s * 1.9), 4)
    X, Y, Z = m._grid()
    rng = np.random.default_rng(31 + v)
    solid = m.g > 0
    seam = np.abs(noise(m, 4.0, 77 + v) - 0.5) < 0.035
    m.fill(solid & seam, TINT_VEIN)
    lip = np.hypot(X, Y - 0.5) + (noise(m, 2.0, 80 + v) - 0.5) * 2.5
    m.fill(solid & (lip < s * 0.5) & (Z > s * 0.22), 0)
    m.fill((m.g > 0) & (lip < s * 0.6) & (Z > s * 0.1), TINT_VEIN)
    for i in range(12):
        a = i * 2.399 + rng.random() * 0.4
        q = (0.05 if i == 0 else 0.18 + 0.30 * rng.random()) * s
        base = np.array([math.cos(a) * q, math.sin(a) * q * 0.9 + 0.5, s * 0.08])
        ax = np.array([math.cos(a) * q / s * 1.5, math.sin(a) * q / s * 1.1, 1.0])
        ax /= np.linalg.norm(ax)
        L = s * (1.35 if i == 0 else 0.45 + 0.75 * rng.random())
        r = (2.1 if i == 0 else 0.8 + 0.9 * rng.random()) * (1 if v == 0 else 0.86)
        P = np.stack(np.broadcast_arrays(X - base[0], Y - base[1], Z - base[2]), -1)
        t = P @ ax
        u = np.cross(ax, [0.0, 1.0, 0.0])
        u /= np.linalg.norm(u)
        w = np.cross(ax, u)
        pu, pw = P @ u, P @ w
        hexr = np.max([np.abs(pu * math.cos(g) + pw * math.sin(g)) for g in (0.2, 0.2 + math.pi / 3, 0.2 + 2 * math.pi / 3)], axis=0)
        cut = np.clip((L - t) / (r * 1.7), 0, 1)
        on = (t > 0) & (t < L) & (hexr <= r * np.maximum(cut, 0.12))
        m.fill(on, TINT_CRYSTAL)
    return m


# --------------------------------------------------------------- debris


def debris(v):
    """Hull torn off and driven into the ground: a bent plate with its ribs
    behind it, a snapped spar, wiring, and the earth it threw up."""
    m = V.Model(30, 22, 13)
    X, Y, Z = m._grid()
    seed = 41 + v
    n, n2 = noise(m, 3.0, seed), noise(m, 1.2, seed + 1)
    earth = (X / 13.0) ** 2 + (Y / 9.6) ** 2 + (Z / (2.0 + n * 2.6)) ** 2 < 1
    m.fill(earth, "ter_dirt2")
    m.fill(earth & (n > 0.55), "ter_dirt")
    m.fill(earth & tops(earth) & (n2 > 0.62), "ter_scorch")
    skin = (("white2", "orange"), ("steel", "blue2"), ("ivory2", "war_red2"))[v]
    rnd = random.Random(seed)
    for i in range(2 + v % 2):
        a = (0.35, -0.5, 0.15)[(i + v) % 3] + i * 0.7
        c = ((-3.5, 2.0), (5.0, -2.5), (1.0, 5.0))[i]
        u = (X - c[0]) * math.cos(a) + (Y - c[1]) * math.sin(a)
        w = -(X - c[0]) * math.sin(a) + (Y - c[1]) * math.cos(a)
        W, H = (9.5, 5.5, 4.0)[i], (11.5, 7.5, 6.0)[i]
        face = w - Z * (0.42 - 0.2 * i) + 0.030 * u * u        # leaning, bent about its middle
        torn = H - np.abs(u) * 0.35 - (n2 - 0.35) * 4.5
        on = (np.abs(u) < W - (n - 0.5) * 3) & (Z < torn)
        plate = on & (np.abs(face) < 0.55)
        m.fill(plate, skin[0])
        m.fill(plate & (np.abs(Z - H * 0.45) < 0.9), skin[1])                      # its painted band
        m.fill(plate & ((np.mod(u + 20, 4.6) < 0.5) | (np.abs(Z - H * 0.7) < 0.3)), "steel2")   # panel lines
        m.fill(plate & (Z > torn - 1.4), "ter_scorch")
        rib = on & (face >= 0.5) & (face < 1.6) & (np.mod(u + 20, 4.6) < 0.9)
        m.fill(rib, "gunmetal")
        m.fill(on & (face >= 0.5) & (face < 1.2) & (np.abs(Z - H * 0.35) < 0.5), "gunmetal2")
    m.bar((-11, -5, 1), (-3, -7.5, 6.5), 0.8, "steel2", r2=0.6)
    m.bar((9, 4, 0.5), (12.5, 6, 6), 0.7, "gunmetal", r2=0.5)
    m.sag((-3, 0, 6), (5, -4, 2.5), 2.0, 0.35, "war_red")
    m.sag((-2, 0, 5), (7, -5, 1.8), 2.4, 0.35, "hazard_k")
    for k in range(9):
        b = rnd.uniform(0, math.tau)
        px, py = math.cos(b) * rnd.uniform(6, 12.5), math.sin(b) * rnd.uniform(5, 9)
        m.block(px - 0.8, py - 0.6, 0.5, px + 0.8, py + 0.6, rnd.choice((1.5, 2.0, 2.5)), rnd.choice(("steel", "gunmetal", skin[0], "ter_scorch")), 0.3)
    m.dot(4.0, -4.6, 2.2, "ember", 0.5)
    if v == 1:
        m.g = m.g[::-1].copy()
    m.soft = False
    return m


PLANTS = {
    "vx_ter_tree_0": (lambda: tree_broad(0), 3.2),
    "vx_ter_tree_0_v2": (lambda: tree_broad(1), 3.6),
    "vx_ter_tree_0_v3": (lambda: tree_broad(2), 3.0),
    "vx_ter_tree_1": (lambda: tree_pine(0), 2.6),
    "vx_ter_tree_1_v2": (lambda: tree_pine(1), 2.8),
    "vx_ter_bush": (lambda: bush(0), 1.4),
    "vx_ter_bush_v2": (lambda: bush(1), 1.4),
    "vx_ter_grass": (lambda: grass(0), 2.4),
    "vx_ter_grass_v2": (lambda: grass(1), 2.4),
}
MODELS = {
    "vx_ter_rock_l0": lambda: moon_rock(0),
    "vx_ter_rock_l1": lambda: moon_rock(1),
    "vx_ter_rock_l2": lambda: moon_rock(2),
    "vx_ter_ore_0": lambda: ore_node(0),
    "vx_ter_ore_1": lambda: ore_node(1),
    "vx_ter_debris_0": lambda: debris(0),
    "vx_ter_debris_1": lambda: debris(1),
    "vx_ter_debris_2": lambda: debris(2),
}
for _k, _s in enumerate(("", "sand", "ash", "snow")):
    for _b in (0, 1):
        MODELS["vx_ter_boulder_%d%s" % (_b, "_" + _s if _s else "")] = lambda b=_b, s=_s, k=_k: boulder(b == 0, s, 11 + b * 2 + k * 5)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kw = dict(blend="--fast" not in sys.argv, preview="--fast" not in sys.argv)

    def want(n):
        return not args or any(n == a or n == "vx_ter_" + a or (a.endswith("*") and n.startswith("vx_ter_" + a[:-1])) for a in args)
    for n in MODELS:
        if want(n):
            m = MODELS[n]()
            m.export(n, **kw)
            print(n, m.g.shape)
    for n, (make, amount) in PLANTS.items():
        if want(n):
            m = make()
            for tail, s in (("_w0", -amount), ("_w1", amount), ("", 0)):
                p = lean(m, s) if s else m
                p.extra["true_shade"] = True
                p.export(n + tail, **kw)
            print(n, m.g.shape)


if __name__ == "__main__":
    main()
