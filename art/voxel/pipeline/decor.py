"""Beltbreaker v0.25 DECOR: voxel plants, furniture, displays, wall decor
and shopfront signs that players buy at the Decor & Plants shop and place
in their ship interiors and base rooms (src/stations/decor.gd).

Run from the repo root:
    python3 art/voxel/pipeline/decor.py [names...] [--fast]
names: any model below (or the short form without vx_decor_); none = all.
--fast skips Blender (.blend + preview renders).

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; people are 20 voxels tall (0.09 m a voxel). The
camera sees top faces and SOUTH (-y) faces, so every piece puts its front
(seat opening, shelf faces, poster art) on -y. Models stand at z = 0 (they
are drawn on the deck, not with a deck layer of their own).

Footprints: one tile pieces fit in 16x16; two tile pieces (sofa, long
table, bench, bed, rug, statement tree) fit 31x15 / 15x31 / 31x31.
Wall pieces (posters, neon, screens) are 2-3 voxels deep and stand upright
in the x-z plane; the game hangs them on a tile's north edge.

Materials are the shared palette only (no new ids): wood is rusty / rust2 /
ochre2, leaves banner / olive / atlas_green, fabric atlas_cream / corv_navy /
war_red2 / teal2, glows umbra_seam / teal_glow / cyan / lamp_*.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from kit_rough import finish, finished  # noqa: E402

M = V.M
line3 = KL.line3


# ================================================================ helpers


def pot_round(m, cx, cy, r, h, body="white", rim="white2", soil="rust2", band=None, foot="gunmetal2"):
    """Round pot: a slightly tapered body, a rim lip, sunken soil."""
    for z in range(h):
        rr = r - 0.9 + 0.9 * z / max(1, h - 1)
        KI.disc_slab(m, cx, cy, rr, z, z + 1, body)
    KI.disc_slab(m, cx, cy, r - 0.6, 0, 1, foot)
    KI.disc_slab(m, cx, cy, r + 0.4, h - 1, h, rim, r0=r - 1.0)
    KI.disc_slab(m, cx, cy, r - 1.0, h - 2, h - 1, soil)
    m.g[K.disc_mask(m, cx, cy, r - 1.0), h - 1] = 0
    if band:
        bz = max(1, h // 2 - 1)
        sel = K.disc_mask(m, cx, cy, r - 1.4, r + 1)
        m.g[sel & (m.g[:, :, bz] != 0), bz] = M[band]
    return h - 1                                   # soil top layer


def pot_square(m, x0, y0, x1, y1, h, body="gunmetal", rim="steel2", soil="rust2", band=None, slats=None):
    KI.round_box(m, x0, y0, 0, x1, y1, h, body, r=0)
    if slats:
        X, Y = K.xy(m)
        for z in range(1, h - 1):
            stripe = ((np.floor(X) + 0) % 3 == 0) | ((np.floor(Y)) % 3 == 0)
            sel = K.ring_of_rect(m, x0, y0, x1, y1) & stripe & (m.g[:, :, z] != 0)
            m.g[sel, z] = M[slats]
    m.g[K.ring_of_rect(m, x0, y0, x1, y1) & (m.g[:, :, h - 1] != 0), h - 1] = M[rim]
    inner = K.rect_mask(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1)
    m.g[inner, h - 1] = 0
    m.g[inner, h - 2] = M[soil]
    if band:
        KI.shell_paint(m, h // 2, h // 2 + 1, band)
    return h - 2


def pebbles(m, mask2d, z, seed=1, frac=0.18, mats=("ore_grey", "olive2", "rock4")):
    rnd = np.random.RandomState(seed)
    sel = mask2d & (rnd.rand(m.sx, m.sy) < frac)
    for (i, j) in zip(*np.nonzero(sel)):
        if 0 <= z < m.sz and m.g[i, j, z] == 0:
            m.g[i, j, z] = M[mats[rnd.randint(len(mats))]]


def foliage(m, blobs, seed=1, base="banner", hi="olive", lo="olive2", carve=0.16, zmin=0, only_empty=True,
            tip=None, tip_frac=0.0):
    """Leafy crown from ellipsoid blobs, with holes and two-tone dapple; the
    sun-facing tops get the light tone."""
    before = m.g.copy()
    for (c, r) in blobs:
        m.ellipsoid(c, r, base, only_empty=only_empty)
    new = (m.g != before) & (m.g == M[base])
    x, y, z = m._grid()
    noise = np.random.RandomState(seed).rand(*m.g.shape)
    m.g[new & (noise < carve) & (z > zmin)] = 0
    new &= m.g != 0
    m.g[new & (noise > 0.72)] = M[hi]
    m.g[new & (noise < carve + 0.08) & (noise >= carve)] = M[lo]
    # sunlit tops
    h = m.heights()
    rs = np.random.RandomState(seed + 7)
    for (i, j) in zip(*np.nonzero(h)):
        k = h[i, j] - 1
        if new[i, j, k] and rs.rand() < 0.45:
            m.g[i, j, k] = M[hi]
        if tip and new[i, j, k] and rs.rand() < tip_frac:
            m.g[i, j, k] = M[tip]
    return new


def frond(m, base, ang, length, rise, droop, mat="banner", leaf=True, leaf_mat=None, leaf_len=2.0, elev=0.0, step=1.2,
          tip_mat=None):
    """Arching frond: a curved rib from base heading `ang` (radians, in the
    x-y plane), rising then drooping, with leaflets either side."""
    pts = []
    n = max(4, int(length * 2))
    for s in range(n + 1):
        t = s / n
        d = length * t
        x = base[0] + math.cos(ang) * d
        y = base[1] + math.sin(ang) * d
        z = base[2] + rise * t - droop * t * t + elev * d
        pts.append((x, y, z))
    for a, b in zip(pts, pts[1:]):
        line3(m, a, b, mat)
    if leaf:
        lm = leaf_mat or mat
        nx, ny = -math.sin(ang), math.cos(ang)
        k = 0.0
        while k < length - 0.5:
            t = k / length
            px = base[0] + math.cos(ang) * k
            py = base[1] + math.sin(ang) * k
            pz = base[2] + rise * t - droop * t * t + elev * k
            ll = leaf_len * (1.0 - 0.6 * t) + 0.4
            for sgn in (-1, 1):
                line3(m, (px, py, pz), (px + nx * ll * sgn + math.cos(ang) * 0.6, py + ny * ll * sgn + math.sin(ang) * 0.6,
                                         pz - 0.6 - 0.3 * t * droop / max(1, length) * 4), lm)
            k += step
    if tip_mat:
        x, y, z = pts[-1]
        K.vox(m, x, y, int(z), tip_mat)
    return pts


def rosette(m, cx, cy, z, r, mat, core, layers=2):
    """Succulent rosette: stacked leaf rings narrowing upward."""
    for k in range(layers):
        rr = r - k * (r / (layers + 0.5))
        KI.disc_slab(m, cx, cy, rr, z + k, z + k + 1, mat)
        X, Y = K.xy(m)
        ang = np.arctan2(Y - cy, X - cx)
        notch = K.disc_mask(m, cx, cy, rr - 0.9, rr + 0.1) & (np.cos(ang * 5 + k) < -0.4)
        m.g[notch, z + k] = 0
    K.vox(m, cx, cy, z + layers, core)


def lights_at(m, pts, mat):
    L = KL.Lights()
    for (x, y, z) in pts:
        L.add(m, x, y, z, mat)
    L.finish(m, beacon=False)


def mark_lights(m, mats):
    """Anchor every exposed voxel of the given glow materials as a light
    (one per cluster of 3x3 columns, so lamps light the room)."""
    ids = [M[a] for a in mats]
    h = m.heights()
    seen = set()
    for (i, j) in zip(*np.nonzero(h)):
        col = m.g[i, j]
        if any(int(c) in ids for c in col):
            key = (i // 4, j // 4)
            if key in seen:
                continue
            seen.add(key)
            m.anchor("lights", i + 0.5 - m.cx, j + 0.5 - m.cy)


# ================================================================ plants


def build_fern():
    """Boston fern in a white ceramic pot with an orange band (1 tile)."""
    m = V.Model(16, 16, 15)
    soil = pot_round(m, 0, 0, 4.2, 7, "white", "white2", band="orange")
    rnd = random.Random(11)
    for k in range(17):
        a = k * math.tau / 17 + rnd.uniform(-0.2, 0.2)
        L = rnd.uniform(5.5, 7.5)
        frond(m, (math.cos(a) * 0.8, math.sin(a) * 0.8, soil + 1), a, L, rise=rnd.uniform(5.5, 7.5), droop=rnd.uniform(6.5, 9.0),
              mat="banner" if k % 3 else "atlas_green", leaf_mat="olive" if k % 2 else "banner", leaf_len=1.6, step=1.0)
    for k in range(6):
        a = k * math.tau / 6 + 0.5
        frond(m, (0, 0, soil + 1), a, 3.0, rise=6.5, droop=2.5, mat="olive", leaf_len=1.0)
    return m


def build_palm():
    """Areca-style palm in a tall dark planter, ringed trunk (1 tile, ~2.6 m)."""
    m = V.Model(16, 16, 30)
    soil = pot_round(m, 0, 0, 4.4, 9, "gunmetal2", "steel", band="cyan_dim", soil="rust2")
    pebbles(m, K.disc_mask(m, 0, 0, 3.4), soil, seed=2, frac=0.35, mats=("ore_grey", "white2"))
    rnd = random.Random(3)
    tops = []
    for (bx, by, lean, hgt) in ((0.3, 0.2, (0.3, -0.2), 20), (-1.3, 0.8, (-0.8, 0.6), 16), (1.2, -1.0, (0.9, -0.6), 14)):
        prev = (bx, by, soil)
        for z in range(soil, soil + hgt):
            t = (z - soil) / hgt
            x = bx + lean[0] * t * 3
            y = by + lean[1] * t * 3
            K.vox(m, x, y, z, "ochre2" if (z % 3) else "rusty")
            prev = (x, y, z)
        tops.append(prev)
    for (tx, ty, tz) in tops:
        n = 7
        for k in range(n):
            a = k * math.tau / n + rnd.uniform(-0.3, 0.3)
            frond(m, (tx, ty, tz), a, rnd.uniform(6.0, 7.5), rise=rnd.uniform(2.5, 4), droop=rnd.uniform(6, 8),
                  mat="atlas_green", leaf_mat="banner" if k % 2 else "olive", leaf_len=2.2, step=0.9)
    return m


def build_succulents():
    """Long concrete trough of succulents and a tiny flowering cactus (1 tile)."""
    m = V.Model(16, 10, 8)
    soil = pot_square(m, -7, -4, 7, 4, 3, body="white2", rim="white", soil="ochre2")
    pebbles(m, K.rect_mask(m, -6, -3, 6, 3), soil + 1, seed=5, frac=0.25, mats=("white", "ore_grey"))
    rosette(m, -4.2, -0.6, soil + 1, 2.8, "teal2", "teal", 4)
    rosette(m, 0.6, 1.0, soil + 1, 2.4, "atlas_green", "olive", 3)
    rosette(m, 3.8, -1.2, soil + 1, 2.2, "helix_cyan", "teal", 3)
    rosette(m, 5.4, 2.0, soil + 1, 1.4, "umbra_violet", "war_red", 2)
    rosette(m, -1.6, -2.4, soil + 1, 1.3, "olive", "atlas_green", 1)
    # little columnar cactus with a pink bloom
    K.column(m, -1.0, 2.3, soil + 1, soil + 6, "atlas_green2")
    K.column(m, -0.0, 2.3, soil + 1, soil + 4, "atlas_green")
    K.vox(m, -1.0, 2.3, soil + 6, "war_red")
    return m


def build_bonsai():
    """Bonsai: twisted juniper on a low glazed tray atop a little wooden
    stand (1 tile)."""
    m = V.Model(16, 12, 16)
    # stand
    m.box(-7, -5, 0, 7, 5, 1, "rusty")
    for (x, y) in ((-6.5, -4.5), (5.5, -4.5), (-6.5, 3.5), (5.5, 3.5)):
        m.box(x, y, 1, x + 1, y + 1, 4, "rust2")
    m.box(-7, -5, 4, 7, 5, 5, "rusty")
    # tray
    KI.round_box(m, -5, -3, 5, 5, 3, 7, "corv_navy", r=0)
    m.g[K.rect_mask(m, -4, -2, 4, 2), 6] = M["olive2"]
    pebbles(m, K.rect_mask(m, -4, -2, 4, 2), 7, seed=3, frac=0.2, mats=("banner", "ore_grey"))
    # trunk: S-curve with a jin (dead white branch)
    pts = [(-1.5, 0, 6), (-0.5, 0.3, 8), (1.2, 0, 9.5), (1.6, -0.3, 11), (0.2, 0, 12.5), (-1.8, 0.2, 13)]
    for a, b in zip(pts, pts[1:]):
        line3(m, a, b, "rusty", r=0.7)
    line3(m, (1.2, 0, 9.5), (4.5, -0.5, 10.5), "rust2")
    line3(m, (0.2, 0, 12.5), (-4.0, 0.5, 12.0), "rust2")
    line3(m, (1.6, -0.3, 11), (2.5, 0.5, 14.5), "white2")
    # flat cloud pads
    foliage(m, [((4.8, -0.3, 11.2), (3.0, 2.8, 1.4)), ((-4.3, 0.4, 12.6), (2.8, 2.4, 1.2)),
                ((-0.6, 0.0, 14.2), (3.8, 3.2, 1.5)), ((2.2, 0.8, 13.0), (1.8, 1.8, 1.0))],
            seed=4, base="atlas_green2", hi="banner", lo="olive2", carve=0.08)
    return m


def build_vines():
    """Hanging vines: a slim arched stand with a woven basket hung from it,
    trailing vines and a few blooms (1 tile, ~2.3 m)."""
    m = V.Model(16, 12, 26)
    m.box(-6, -2, 0, 6, 2, 1, "gunmetal")
    m.box(-6, -1, 1, -5, 1, 24, "steel2")
    m.box(-6, -1, 24, 3, 1, 25, "steel2")
    m.box(-6, -1, 25, -1, 1, 26, "steel")
    line3(m, (2, 0, 23.5), (2, 0, 19.5), "steel")       # chain
    # basket
    for z in range(15, 19):
        rr = 2.2 + (z - 15) * 0.5
        KI.disc_slab(m, 2, 0, rr, z, z + 1, "ochre2" if z % 2 else "ochre")
    KI.disc_slab(m, 2, 0, 3.5, 18, 19, "ochre2", r0=2.5)
    m.g[K.disc_mask(m, 2, 0, 2.5), 18] = M["olive2"]
    rnd = random.Random(8)
    # trailing strands
    for k in range(11):
        a = k * math.tau / 11 + rnd.uniform(-0.2, 0.2)
        x0, y0 = 2 + math.cos(a) * 3.0, math.sin(a) * 3.0
        z = 19
        x, y = x0, y0
        L = rnd.randint(8, 15)
        for s in range(L):
            K.vox(m, x, y, z, "banner" if s % 3 else "atlas_green")
            if s % 2 == 0:
                K.vox(m, x + rnd.choice((-1, 1)) * 0.9, y + rnd.choice((-1, 1)) * 0.9, z, "olive" if rnd.random() < 0.6 else "banner")
            x += math.cos(a) * 0.25 + rnd.uniform(-0.3, 0.3)
            y += math.sin(a) * 0.25 + rnd.uniform(-0.2, 0.2)
            z -= 1
            if z < 2:
                break
        if k % 3 == 0:
            K.vox(m, x, y, z + 1, "war_red" if k % 2 else "opt_yellow")
    foliage(m, [((2, 0, 19.6), (3.4, 3.0, 1.6))], seed=9, carve=0.1)
    return m


def build_shrub():
    """Flowering shrub in a square planter with timber slats (1 tile)."""
    m = V.Model(16, 16, 17)
    soil = pot_square(m, -6, -6, 6, 6, 6, body="rusty", rim="ochre2", soil="rust2", slats="rust2")
    rnd = random.Random(4)
    for k in range(5):
        a = k * math.tau / 5
        line3(m, (0, 0, soil), (math.cos(a) * 3, math.sin(a) * 3, soil + 4), "rusty")
    foliage(m, [((0, 0, 11.5), (6.2, 6.2, 4.4)), ((2.2, -2.0, 9.6), (3.6, 3.6, 2.6)), ((-2.4, 2.0, 13.0), (3.6, 3.4, 2.6)),
                ((-2.0, -2.6, 10.0), (3.0, 3.0, 2.2))], seed=6, carve=0.12)
    # flowers: clusters of pink / white / yellow on the outside
    h = m.heights()
    rs = np.random.RandomState(12)
    for (i, j) in zip(*np.nonzero(h > soil + 3)):
        if rs.rand() < 0.16:
            c = ["war_red", "war_red", "white", "opt_yellow", "umbra_violet"][rs.randint(5)]
            m.g[i, j, h[i, j] - 1] = M[c]
    # south face blooms (the camera sees them)
    for z in range(soil + 3, 15):
        for i in range(m.sx):
            js = np.nonzero(m.g[i, :, z])[0]
            if len(js) and rs.rand() < 0.12 and m.g[i, js[0], z] in (M["banner"], M["olive"], M["olive2"]):
                m.g[i, js[0], z] = M[["war_red", "white", "opt_yellow"][rs.randint(3)]]
    return m


def build_bamboo():
    """Bamboo grove in a long black trough with river stones (1 tile, ~2.7 m)."""
    m = V.Model(16, 10, 31)
    soil = pot_square(m, -7, -4, 7, 4, 5, body="umbra_black", rim="gunmetal", soil="rust2")
    pebbles(m, K.rect_mask(m, -6, -3, 6, 3), soil + 1, seed=7, frac=0.3, mats=("white2", "ore_grey", "rock4"))
    rnd = random.Random(5)
    culms = [(-5, -1.5, 27), (-3, 1.5, 30), (-1, -1, 24), (1, 1.8, 29), (3, -1.5, 26), (5, 1, 22), (-4.5, 2.2, 19), (4.5, -2.2, 17)]
    for (cx, cy, top) in culms:
        lean = rnd.uniform(-0.04, 0.04)
        for z in range(soil + 1, top):
            x = cx + lean * (z - soil)
            node = (z - soil) % 5 == 0
            K.vox(m, x, cy, z, "opt_yellow2" if node else ("atlas_green" if (z // 5) % 2 else "olive"))
        # leaf tufts at the top nodes
        for k in range(3):
            zt = top - 1 - k * 4
            if zt < soil + 8:
                continue
            for sgn in (-1, 1):
                a = rnd.uniform(-0.6, 0.6) + (0 if sgn > 0 else math.pi)
                frond(m, (cx + lean * (zt - soil), cy, zt), a, rnd.uniform(3.0, 4.5), rise=0.5, droop=2.5, mat="banner",
                      leaf=False)
                frond(m, (cx + lean * (zt - soil), cy, zt), a + 0.5 * sgn, rnd.uniform(2.5, 3.5), rise=0.8, droop=2.0,
                      mat="atlas_green", leaf=False)
    return m


def build_bloom():
    """Glowing alien bloom: a black urn with violet seams, curling stems that
    end in glowing bulbs, and one big open flower with a teal heart."""
    m = V.Model(16, 16, 22)
    soil = pot_round(m, 0, 0, 4.0, 6, "umbra_black", "umbra_violet", soil="umbra_black2")
    KI.shell_paint(m, 2, 3, "umbra_violet")
    X, Y = K.xy(m)
    m.g[(m.g[:, :, 2] == M["umbra_violet"]) & (np.cos(np.arctan2(Y, X) * 6) > 0.7), 2] = M["umbra_seam"]
    rnd = random.Random(9)
    bulbs = []
    for k in range(6):
        a = k * math.tau / 6 + 0.3
        L = rnd.uniform(4.0, 5.5)
        pts = frond(m, (0, 0, soil), a, L, rise=rnd.uniform(9, 14), droop=rnd.uniform(3, 6), mat="teal2", leaf=False)
        x, y, z = pts[-1]
        m.ellipsoid((x, y, z), (1.3, 1.3, 1.5), "umbra_violet" if k % 2 else "teal2")
        K.vox(m, x, y - 1.0, int(z), "umbra_seam" if k % 2 else "teal_glow")
        K.vox(m, x, y, int(z + 1.2), "umbra_seam" if k % 2 else "teal_glow")
        bulbs.append((x, y, z))
        # broad leaf at the base of each stem
        frond(m, (0, 0, soil), a + 0.5, 4.5, rise=2.5, droop=4.5, mat="umbra_violet", leaf_mat="teal2", leaf_len=1.5, step=1.0)
    # centre flower: cup of petals
    cz = soil + 13
    line3(m, (0, 0, soil), (0, 0, cz), "teal2", r=0.6)
    for k in range(7):
        a = k * math.tau / 7
        line3(m, (0, 0, cz), (math.cos(a) * 3.6, math.sin(a) * 3.6, cz + 2.5), "umbra_violet", r=0.6)
        line3(m, (math.cos(a) * 2.6, math.sin(a) * 2.6, cz + 1.8), (math.cos(a) * 4.2, math.sin(a) * 4.2, cz + 3.4), "umbra_violet")
        K.vox(m, math.cos(a) * 4.2, math.sin(a) * 4.2, int(cz + 3.4), "umbra_seam")
    m.ellipsoid((0, 0, cz + 1), (1.3, 1.3, 1.0), "teal_glow_dim")
    K.vox(m, 0, 0, cz + 2, "plasma")
    for (x, y, z) in bulbs[:4]:
        m.anchor("lights", x, y)
    m.anchor("lights", 0, 0)
    return m


def build_cactus():
    """Saguaro-style cactus with ribs and a red bloom, in a terracotta pot."""
    m = V.Model(14, 14, 22)
    soil = pot_round(m, 0, 0, 3.8, 6, "rust", "rust2", soil="ochre", foot="rusty")
    pebbles(m, K.disc_mask(m, 0, 0, 2.8), soil + 1, seed=3, frac=0.4, mats=("ochre", "white2"))
    # main column, ribbed
    for z in range(soil + 1, 19):
        KI.disc_slab(m, 0, 0, 1.9, z, z + 1, "atlas_green")
    X, Y = K.xy(m)
    rib = (np.cos(np.arctan2(Y, X) * 4) > 0.5) & K.disc_mask(m, 0, 0, 1.0, 2.0)
    for z in range(soil + 1, 19):
        m.g[rib & (m.g[:, :, z] != 0), z] = M["atlas_green2"]
    KI.disc_slab(m, 0, 0, 1.2, 19, 20, "atlas_green")
    # arms
    line3(m, (1.5, 0, 10), (3.8, 0, 10), "atlas_green", r=0.9)
    line3(m, (3.8, 0, 10), (3.8, 0, 15), "atlas_green", r=0.9)
    line3(m, (-1.5, 0.3, 12), (-3.5, 0.3, 12), "atlas_green", r=0.9)
    line3(m, (-3.5, 0.3, 12), (-3.5, 0.3, 16.5), "atlas_green", r=0.9)
    # spines (light dots) and the bloom
    rs = np.random.RandomState(4)
    for z in range(soil + 2, 19, 2):
        for i in range(m.sx):
            js = np.nonzero(m.g[i, :, z])[0]
            if len(js) and m.g[i, js[0], z] in (M["atlas_green"], M["atlas_green2"]) and rs.rand() < 0.3:
                m.g[i, js[0], z] = M["ivory"]
    K.vox(m, 0, 0, 20, "war_red")
    K.vox(m, 0.9, 0, 20, "war_red2")
    K.vox(m, -0.9, 0, 20, "war_red2")
    K.vox(m, 0, 0, 21, "opt_yellow")
    K.vox(m, 3.8, 0, 16, "war_red")
    return m


def build_tree_small():
    """Small tree in a cube planter with timber slats and a lit base strip:
    a lollipop crown on a straight trunk (1 tile, ~2.3 m)."""
    m = V.Model(16, 16, 26)
    soil = pot_square(m, -7, -7, 7, 7, 7, body="white", rim="white2", soil="rust2", band="orange")
    m.g[K.ring_of_rect(m, -7, -7, 7, 7), 0] = M["gunmetal2"]
    KI.shell_paint(m, 1, 2, "window_dim")
    pebbles(m, K.rect_mask(m, -6, -6, 6, 6), soil + 1, seed=6, frac=0.22)
    m.box(-1, -1, soil, 1, 1, 15, "rusty")
    m.g[K.idx(m, 0.5, -0.5)[0], K.idx(m, 0.5, -0.5)[1], soil:15] = M["rust2"]
    line3(m, (0, 0, 13), (3, -1, 16), "rusty")
    line3(m, (0, 0, 12), (-3, 1.5, 15.5), "rusty")
    foliage(m, [((0, 0, 19.5), (6.4, 6.4, 5.2)), ((2.8, -1.4, 17), (3.6, 3.4, 2.6)), ((-2.6, 1.8, 18), (3.6, 3.6, 2.8)),
                ((0.6, 0.8, 23.2), (4.0, 4.0, 2.4))], seed=21, carve=0.14, zmin=15)
    return m


def build_hydro():
    """Hydroponic rack: three tiers of trays of greens under violet grow
    strips, with a nutrient tank and a pump line (1 tile)."""
    m = V.Model(16, 9, 21)
    for x in (-8, 7):
        m.box(x, -4, 0, x + 1, 4, 21, "steel2")
    m.box(-8, -4, 20, 8, -3, 21, "gunmetal")
    m.box(-8, 3, 20, 8, 4, 21, "gunmetal")
    m.box(-7, -0.5, 20, 7, 0.5, 21, "umbra_seam")
    rs = np.random.RandomState(14)
    crops = ["banner", "atlas_green", "olive", "teal2", "war_red2"]
    for t, z in enumerate((2, 8, 14)):
        top = t == 2
        m.box(-7, -4, z, 7, 4, z + 2, "white2")
        m.box(-7, -4, z, 7, -3, z + 2, "white")
        m.g[K.rect_mask(m, -6, -3, 6, 3), z + 1] = M["glass"]
        # plants in a grid of cups
        for cx in range(-5, 6, 2):
            for cy in (-2, 0, 2):
                mat = crops[(t * 2 + cx + cy) % len(crops)]
                hh = 2 + rs.randint(0, 3)
                K.vox(m, cx + 0.5, cy + 0.5, z + 2, mat)
                for dz in range(1, hh):
                    for (dx, dy) in ((0, 0), (0.9 if dz % 2 else -0.9, 0), (0, 0.9 if dz % 2 else -0.9)):
                        K.vox(m, cx + 0.5 + dx, cy + 0.5 + dy, z + 2 + dz, mat if rs.rand() < 0.8 else "olive")
        # grow strip under the next tier
        if not top:
            m.box(-6, -1, z + 5, 6, 0, z + 6, "umbra_seam")
    m.box(-7, -4, 0, 7, 4, 1, "gunmetal")
    KI.round_box(m, 3, -3, 1, 7, 2, 2, "teal", r=0)
    line3(m, (7.5, 0, 2), (7.5, 0, 16), "pipe")
    mark_lights(m, ["umbra_seam"])
    return m


def build_tree_big():
    """Statement tree (2x2 tiles, ~4.3 m): a gnarled trunk with root flare in
    a big round stone planter with a seating ledge and uplights; a wide
    layered crown with blossom (the hall tree's big sibling)."""
    m = V.Model(32, 32, 48)
    KI.disc_slab(m, 0, 0, 15.5, 0, 1, "dark")
    KI.disc_slab(m, 0, 0, 15, 1, 6, "white2")
    KI.disc_slab(m, 0, 0, 15.5, 5, 6, "white", r0=11)        # seating ledge
    KI.radial_seams(m, 0, 0, 11, 15.5, 12, 5, "white2", phase=0.13)
    KI.shell_paint(m, 2, 3, "window_dim")
    KI.disc_slab(m, 0, 0, 11, 6, 9, "white2", r0=9.6)
    KI.disc_slab(m, 0, 0, 9.6, 6, 8, "rust2")
    pebbles(m, K.disc_mask(m, 0, 0, 9), 8, seed=2, frac=0.25, mats=("olive2", "banner", "ore_grey"))
    # ground cover tufts and little flowers
    rnd = random.Random(31)
    for _ in range(26):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(4, 9)
        K.vox(m, r * math.cos(a), r * math.sin(a), 8, rnd.choice(["banner", "olive", "atlas_green", "war_red", "white"]))
    # uplights in the ledge
    L = KL.Lights()
    for k in range(4):
        a = k * math.tau / 4 + math.pi / 4
        L.add(m, 10.4 * math.cos(a), 10.4 * math.sin(a), 8, "lamp_amber")
    # roots: flare out over the soil
    for k in range(7):
        a = k * math.tau / 7 + 0.2
        line3(m, (0, 0, 11), (math.cos(a) * 6.5, math.sin(a) * 6.5, 8), "rusty", r=1.0)
    # trunk: thick, twisting, splitting into three leaders
    pts = [(0, 0, 8), (0.6, -0.4, 14), (-0.4, 0.4, 19), (0.4, 0, 23)]
    for a, b in zip(pts, pts[1:]):
        line3(m, a, b, "rusty", r=2.4)
    line3(m, (0, 0, 9), (0.6, -0.4, 17), "rust2", r=1.2)        # bark furrow tone
    for (dx, dy, dz) in ((8, -3, 9), (-8, 2, 8), (1, 8, 10), (2, -7, 11), (-4, -5, 13)):
        line3(m, (0.4, 0, 22), (dx, dy, 22 + dz), "rusty", r=1.2)
        line3(m, (dx, dy, 22 + dz), (dx * 1.4, dy * 1.4, 24 + dz), "rust2", r=0.6)
    # crown: big layered canopy masses
    blobs = [((0.5, 0, 36), (14, 13.5, 6.5)), ((7.5, -4, 32), (7.5, 7, 4.6)), ((-8, 3, 33), (7.5, 7.5, 5)),
             ((2, 8.5, 34), (7.5, 6, 4.6)), ((2, -8.5, 34), (7, 6, 4.4)), ((-3, -2, 41.5), (8.5, 8, 4.4)),
             ((5, 3, 40), (6.5, 6.5, 4)), ((-6, -6, 37), (5, 5, 3.6))]
    foliage(m, blobs, seed=17, carve=0.15, zmin=26, tip="white", tip_frac=0.03)
    # blossom dabs on the sunlit top and the south face
    h = m.heights()
    rs = np.random.RandomState(23)
    for (i, j) in zip(*np.nonzero(h > 30)):
        if rs.rand() < 0.035:
            m.g[i, j, h[i, j] - 1] = M["white" if rs.rand() < 0.7 else "opt_yellow"]
    L.finish(m, beacon=False)
    m.extra["sway"] = True
    return m


def build_flowers():
    """Window box of tulips and daisies in a long white trough (1 tile)."""
    m = V.Model(16, 8, 11)
    soil = pot_square(m, -7, -3, 7, 3, 4, body="white", rim="white2", soil="rust2", band="teal")
    rnd = random.Random(6)
    cols = ["war_red", "opt_yellow", "white", "umbra_violet", "orange", "war_red"]
    for k, x in enumerate(range(-6, 7, 2)):
        for y in (-1.5, 1.0):
            hgt = rnd.randint(4, 6)
            line3(m, (x + 0.5, y, soil + 1), (x + 0.5 + rnd.uniform(-0.6, 0.6), y, soil + hgt), "atlas_green")
            c = cols[(k + int(y > 0)) % len(cols)]
            m.ellipsoid((x + 0.5, y, soil + hgt + 0.5), (0.9, 0.9, 1.0), c)
            K.vox(m, x + 1.4, y + 0.3, soil + 2, "banner")
            K.vox(m, x - 0.4, y - 0.3, soil + 2, "olive")
    return m


# ================================================================ furniture


def build_chair_cafe():
    """Cafe chair: bent-steel frame, round seat, curved back (1 tile)."""
    m = V.Model(10, 10, 12)
    for (x, y) in ((-3.5, -3.5), (2.5, -3.5), (-3.5, 2.5), (2.5, 2.5)):
        m.box(x, y, 0, x + 1, y + 1, 5, "steel2")
    KI.disc_slab(m, 0, 0, 3.8, 5, 6, "orange")
    KI.disc_slab(m, 0, 0, 3.8, 4, 5, "steel2", r0=3)
    # back on the north (the camera sees the seat in front of it)
    for z in range(6, 12):
        m.box(-3, 2.5, z, 3, 3.5, z + 1, "orange" if z < 11 else "orange2")
    m.box(-3, 2.5, 7, 3, 3.5, 9, "orange2")
    return m


def build_chair_lounge():
    """Lounge armchair: deep cushion, rolled arms, navy fabric, brass feet."""
    m = V.Model(14, 13, 11)
    for (x, y) in ((-6, -5.5), (5, -5.5), (-6, 4.5), (5, 4.5)):
        m.box(x, y, 0, x + 1, y + 1, 1, "brass")
    KI.round_box(m, -6.5, -6, 1, 6.5, 6, 4, "corv_navy2", r=0)
    KI.round_box(m, -4.5, -5.5, 4, 4.5, 4, 5, "corv_navy", r=1)          # seat cushion
    m.box(-4, -5.5, 4.0, 4, -4.5, 5, "corv_navy")
    for sx in (-6.5, 4.5):                                               # arms
        KI.round_box(m, sx, -6, 4, sx + 2, 6, 8, "corv_navy", r=1)
    KI.round_box(m, -6.5, 3.5, 4, 6.5, 6, 11, "corv_navy", r=1)          # back
    m.box(-4, 3.5, 5, 4, 4.5, 10, "corv_navy2")
    KI.round_box(m, -2, 2.0, 5, 2, 3.5, 8, "corv_gold", r=0)             # cushion
    return m


def build_stool():
    """Bar stool: chrome pole, foot ring, padded top (1 tile)."""
    m = V.Model(8, 8, 11)
    KI.disc_slab(m, 0, 0, 2.6, 0, 1, "gunmetal")
    m.box(-0.5, -0.5, 1, 0.5, 0.5, 10, "steel")
    KI.disc_slab(m, 0, 0, 2.4, 4, 5, "steel", r0=1.6)
    KI.disc_slab(m, 0, 0, 3.0, 10, 11, "war_red")
    KI.disc_slab(m, 0, 0, 3.0, 9, 10, "war_red2")
    return m


def build_bench():
    """Park bench: timber slats on cast iron ends (2 tiles wide).
    v0.35: chunkier: scrolled iron ends with feet and bolts, slats with
    gaps, staggered ends and grain, a back of two rails on posts."""
    m = V.Model(30, 10, 11)
    rnd = random.Random(7)
    for x in (-13, -1, 11):
        m.box(x, -4, 0, x + 2, -3, 1, "gunmetal2")                         # front foot
        m.box(x, -3.5, 1, x + 2, -2.5, 4, "gunmetal2")                     # front leg
        m.box(x - 0.5, 2, 0, x + 2.5, 4, 1, "gunmetal2")                   # back foot
        m.box(x, 2.5, 1, x + 2, 3.5, 10, "gunmetal2")                      # back post
        m.box(x, -3.5, 3, x + 2, 3.5, 4, "gunmetal2")                      # seat bearer
        m.box(x, -1.5, 2, x + 2, 1.5, 3, "gunmetal")                       # brace
        K.vox(m, x + 0.5, 3.0, 9, "steel2")                                # bolt heads
        K.vox(m, x + 1.5, 3.0, 6, "steel2")
    for k, y in enumerate((-3.6, -1.7, 0.2, 2.0)):
        e0, e1 = rnd.choice((0, 0.5, 1)), rnd.choice((0, 0.5, 1))
        mat = ("rusty", "ochre2", "rusty", "rust2")[k]
        m.box(-15 + e0, y, 4, 15 - e1, y + 1.4, 5, mat)
        if rnd.random() < 0.7:                                              # a warped end
            m.box(-15 + e0, y, 5, -13 + e0, y + 1.4, 6, mat)
    for z, mat in ((6, "rusty"), (8, "ochre2")):
        m.box(-15, 3.2, z, 15, 4.2, z + 1.4, mat)
    for x in (-12.5, -0.5, 11.5):                                           # slat screws
        for y in (-3, -1, 1):
            K.vox(m, x + 0.5, y, 5, "steel2")
    finish(m, seed=3, dapple=0.22, light=0.3, nick=0.05, shade=0.6, grain=0.8)
    m.anchor("seats", -7, 0)
    m.anchor("seats", 7, 0)
    return m


def build_table_round():
    """Round cafe table: pedestal foot, steel top with a tea light, a cup
    and a little bud vase (1 tile)."""
    m = V.Model(12, 12, 10)
    KI.disc_slab(m, 0, 0, 2.6, 0, 1, "gunmetal")
    m.box(-0.5, -0.5, 1, 0.5, 0.5, 7, "steel2")
    KI.disc_slab(m, 0, 0, 5.2, 7, 8, "white")
    KI.disc_layer(m, 0, 0, 4.4, 5.2, 7, "white2")
    K.vox(m, 0.5, 0.5, 8, "window")
    K.vox(m, -2.5, -1.5, 8, "white2")
    K.vox(m, 2.0, -2.0, 8, "teal")
    K.vox(m, 2.0, -2.0, 9, "war_red")
    m.anchor("lights", 0.5, 0.5)
    return m


def build_table_long():
    """Long dining table: timber top on two trestles, place settings, a
    runner and a centrepiece of flowers (2 tiles wide)."""
    m = V.Model(30, 13, 11)
    for x in (-12, 10):
        m.box(x, -4, 0, x + 2, 4, 1, "gunmetal2")
        m.box(x + 0.5, -0.5, 1, x + 1.5, 0.5, 7, "gunmetal2")
        m.box(x, -1, 1, x + 2, 1, 2, "gunmetal")
    m.box(-15, -6, 7, 15, 6, 8, "rusty")
    X, Y = K.xy(m)
    m.g[K.rect_mask(m, -15, -6, 15, 6) & (np.floor(Y) % 3 == 0), 7] = M["rust2"]
    m.g[K.rect_mask(m, -11, -1, 11, 1), 7] = M["atlas_cream"]                     # runner
    for x in (-9, -3, 3, 9):
        for y in (-4.5, 3.5):
            K.vox(m, x + 0.5, y, 8, "white")
            K.vox(m, x - 0.5, y, 8, "steel")
    m.ellipsoid((0.5, 0, 9), (1.6, 1.0, 1.4), "war_red")
    K.vox(m, -0.5, 0, 9, "white")
    K.vox(m, 1.5, 0, 10, "opt_yellow")
    for x in (-6, 6):
        K.vox(m, x + 0.5, 0, 8, "brass")
        K.vox(m, x + 0.5, 0, 9, "window")
        m.anchor("lights", x + 0.5, 0)
    return m


def build_table_coffee():
    """Low coffee table: dark glass top on a timber frame, with a stack of
    books, a mug and a tiny succulent (1 tile)."""
    m = V.Model(15, 10, 7)
    m.box(-7, -4.5, 0, 7, 4.5, 1, "rusty")
    for (x, y) in ((-7, -4.5), (6, -4.5), (-7, 3.5), (6, 3.5)):
        m.box(x, y, 1, x + 1, y + 1, 4, "rusty")
    m.box(-7, -4.5, 3, 7, 4.5, 4, "rusty")
    m.g[K.rect_mask(m, -6, -3.5, 6, 3.5), 3] = M["glass"]
    m.box(-5, -3, 4, -1, 0, 5, "war_red2")
    m.box(-4.5, -2.5, 5, -1.5, 0, 6, "corv_navy")
    K.vox(m, 2.5, -1.5, 4, "white")
    K.vox(m, 2.5, -1.5, 5, "orange")
    rosette(m, 3.5, 2.0, 4, 1.4, "teal2", "atlas_green", 1)
    return m


def build_table_bar():
    """Bar counter: timber front with brass rail, steel top, bottles and
    glasses, an amber under-glow (1 tile wide)."""
    m = V.Model(16, 8, 15)
    m.box(-8, -3, 0, 8, 4, 11, "rusty")
    m.box(-8, -3, 0, 8, -2, 1, "gunmetal2")
    for x in range(-7, 8, 3):
        m.box(x, -3, 1, x + 1, -2.5, 10, "rust2")
    m.box(-8, -4, 2, 8, -3, 3, "brass")                                         # foot rail
    m.box(-8, -4, 10, 8, 4, 11, "steel")
    m.box(-8, -4, 9, 8, -3, 10, "window_dim")                                   # under-glow
    bottles = ["teal", "war_red2", "opt_yellow2", "atlas_green2", "glass", "umbra_violet"]
    for k, x in enumerate(range(-6, 7, 2)):
        mat = bottles[k % len(bottles)]
        K.column(m, x + 0.5, 2.5, 11, 14, mat)
        K.vox(m, x + 0.5, 2.5, 14, "gunmetal")
    for x in (-4, 1, 5):
        K.vox(m, x + 0.5, -2.5, 11, "glass")
        K.vox(m, x + 0.5, -2.5, 12, "white2")
    m.anchor("lights", 0, -3.5)
    return m


def build_sofa():
    """Three-seat sofa in cream with teal cushions (2 tiles wide)."""
    m = V.Model(30, 14, 11)
    for (x, y) in ((-14, -6), (13, -6), (-14, 5), (13, 5)):
        m.box(x, y, 0, x + 1, y + 1, 1, "gunmetal2")
    KI.round_box(m, -15, -6.5, 1, 15, 6.5, 4, "atlas_cream2", r=0)
    for k, x0 in enumerate((-12, -4, 4)):
        KI.round_box(m, x0, -6, 4, x0 + 8, 4, 5, "atlas_cream", r=1)
        m.box(x0, -6, 4, x0 + 0.6, 4, 5, "atlas_cream2")
    for sx in (-15, 12):
        KI.round_box(m, sx, -6.5, 4, sx + 3, 6.5, 8, "atlas_cream", r=1)
    KI.round_box(m, -15, 3.5, 4, 15, 6.5, 11, "atlas_cream", r=1)
    for x in (-4, 4):
        m.box(x - 0.5, 3.5, 5, x + 0.5, 4.5, 10, "atlas_cream2")
    KI.round_box(m, -11, 2, 5, -6, 3.5, 9, "teal", r=0)
    KI.round_box(m, 6, 2, 5, 11, 3.5, 9, "teal", r=0)
    KI.round_box(m, -1.5, 2, 5, 1.5, 3.5, 8, "opt_yellow", r=0)
    m.anchor("seats", -8, -1)
    m.anchor("seats", 0, -1)
    m.anchor("seats", 8, -1)
    return m


def build_bed():
    """Double bed: timber frame and headboard (north), two pillows, a navy
    blanket folded back over white sheets (2 tiles long, in y)."""
    m = V.Model(16, 30, 13)
    m.box(-7.5, -14.5, 0, 7.5, 14.5, 3, "rusty")
    m.box(-7.5, -14.5, 0, 7.5, -13.5, 4, "rust2")
    KI.round_box(m, -7, -14, 3, 7, 13, 6, "white", r=0)                       # mattress
    m.box(-7.5, 13, 0, 7.5, 14.5, 13, "rusty")                                # headboard
    m.box(-6, 13, 6, 6, 13.5, 12, "rust2")
    for x in (-6, -4, -2, 0, 2, 4):
        m.box(x + 0.5, 12.8, 7, x + 1.5, 13.0, 11, "ochre2")
    for x0 in (-6, 0.5):
        KI.round_box(m, x0, 8.5, 6, x0 + 5.5, 12, 8, "white2", r=1)
    KI.round_box(m, -7.2, -14.2, 5, 7.2, 4, 7, "corv_navy", r=0)              # blanket
    m.box(-7.2, 3, 6, 7.2, 5, 7, "white2")                                     # fold
    m.box(-7.2, -14.2, 6, 7.2, -13.2, 7, "corv_gold")
    m.box(-7.2, -6, 6, 7.2, -5, 7, "corv_navy2")
    return m


def build_shelf():
    """Bookshelf: open timber frame, four shelves of books, a plant, a
    globe and a little ship model; faces -y (1 tile wide)."""
    m = V.Model(16, 6, 24)
    m.box(-8, -3, 0, 8, 3, 24, "rusty")
    m.box(-7, -3, 1, 7, 2, 23, 0)        # placeholder (overwritten below)
    m.g[K.rect_mask(m, -7, -3, 7, 2), 1:23] = 0                                # open front
    m.box(-8, 2, 0, 8, 3, 24, "rust2")                                        # back panel
    rs = np.random.RandomState(5)
    books = ["war_red2", "corv_navy", "atlas_green2", "ochre", "teal2", "umbra_violet", "white2", "opt_yellow2"]
    for s, z in enumerate((1, 7, 13, 19)):
        m.box(-7, -3, z - 1, 7, 2, z, "rusty")
        x = -7
        while x < 7:
            if s == 1 and -3 <= x < 1:
                # plant in a pot
                pot = (-1.0, -0.5)
                m.box(-3, -1.5, z, 0, 1.5, z + 2, "white")
                foliage(m, [((-1.5, 0, z + 3.5), (2.4, 2.0, 1.8))], seed=s + 3, carve=0.1)
                for k in range(3):
                    K.vox(m, -3.4 + k * 1.5, -1.8, z + 2 - k % 2, "banner")
                x = 1
                continue
            if s == 2 and 2 <= x < 6:
                KI.round_box(m, 2.5, -1.5, z, 5.5, 1.5, z + 1, "gunmetal", r=0)
                m.ellipsoid((4, 0, z + 3), (1.6, 1.6, 1.6), "blue2")
                K.vox(m, 4, -1.2, z + 3, "atlas_green")
                K.vox(m, 3.4, -1.0, z + 4, "atlas_green")
                x = 6
                continue
            w = 1 if rs.rand() < 0.75 else 2
            hgt = rs.randint(3, 6)
            mat = books[rs.randint(len(books))]
            m.box(x, -2.5 + rs.randint(0, 2) * 0.5, z, x + w, 1.5, z + hgt, mat)
            x += w
            if rs.rand() < 0.12:
                x += 1
    m.box(-8, -3, 23, 8, 3, 24, "rusty")
    return m


def build_rug():
    """Round-cornered rug, woven pattern in rust, cream and navy (2x2 tiles,
    walkable: it lies under people and furniture)."""
    m = V.Model(30, 30, 1)
    X, Y = K.xy(m)
    r = np.maximum(np.abs(X), np.abs(Y)) + 0.0 * X
    shape = (np.abs(X) < 14.6) & (np.abs(Y) < 14.6) & ~((np.abs(X) > 12.5) & (np.abs(Y) > 12.5) & (np.hypot(np.abs(X) - 12.5, np.abs(Y) - 12.5) > 2.1))
    m.g[shape, 0] = M["war_red2"]
    m.g[shape & (r < 13.0), 0] = M["atlas_cream"]
    m.g[shape & (r < 12.0), 0] = M["rust2"]
    diamond = (np.abs(X) + np.abs(Y))
    m.g[shape & (r < 12.0) & ((diamond.astype(int) % 6) < 2), 0] = M["corv_navy"]
    m.g[shape & (diamond < 7), 0] = M["atlas_cream"]
    m.g[shape & (diamond < 5), 0] = M["war_red2"]
    m.g[shape & (diamond < 2.5), 0] = M["opt_yellow2"]
    fringe = ((np.abs(X) > 14.0) & (np.abs(Y) < 12.5)) & (np.floor(Y) % 2 == 0)
    m.g[fringe, 0] = M["atlas_cream2"]
    return m


def build_lamp_floor():
    """Arc floor lamp: marble foot, brass arc, dome shade with a warm glow."""
    m = V.Model(16, 8, 25)
    KI.disc_slab(m, -5, 0, 2.6, 0, 2, "white")
    KI.disc_slab(m, -5, 0, 2.6, 1, 2, "white2", r0=2)
    pts = []
    for k in range(31):
        t = k / 30.0
        a = t * math.pi * 0.75
        pts.append((-5 + 9.0 * (1 - math.cos(a)) * 0.75, 0, 2 + 21.0 * math.sin(a) / math.sin(math.pi * 0.5)))
    pts = [(x, y, min(z, 23.0)) for (x, y, z) in pts]
    for a, b in zip(pts, pts[1:]):
        line3(m, a, b, "brass")
    tx = pts[-1][0]
    for z, rr in ((22, 1.6), (21, 2.4), (20, 2.9), (19, 3.0)):
        KI.disc_slab(m, tx, 0, rr, z, z + 1, "gunmetal2")
    KI.disc_slab(m, tx, 0, 2.0, 19, 20, "lamp_amber")
    K.vox(m, tx, 0, 18, "window")
    m.anchor("lights", tx, 0)
    return m


def build_lamp_table():
    """Lava lamp on a side table: a tall glass cone with glowing violet
    blobs (1 tile)."""
    m = V.Model(10, 10, 17)
    KI.disc_slab(m, 0, 0, 4.2, 0, 1, "rusty")
    m.box(-0.5, -0.5, 1, 0.5, 0.5, 6, "rusty")
    KI.disc_slab(m, 0, 0, 4.2, 6, 7, "rusty")
    KI.disc_slab(m, 0, 0, 2.2, 7, 9, "steel")
    for z in range(9, 15):
        rr = 1.8 - (z - 9) * 0.12
        KI.disc_slab(m, 0, 0, rr, z, z + 1, "glass")
    for (x, y, z) in ((0, 0, 10), (0.5, -0.4, 12), (-0.4, 0.3, 14)):
        K.vox(m, x, y, z, "umbra_seam")
    K.vox(m, -0.9, -0.9, 11, "umbra_seam")
    KI.disc_slab(m, 0, 0, 1.4, 15, 17, "steel")
    m.anchor("lights", 0, 0)
    return m


# ================================================================ displays


def build_trophy():
    """Trophy pedestal: dark plinth with a gold band and a lit edge, and a
    big gold cup with handles on top (1 tile)."""
    m = V.Model(12, 12, 22)
    KI.round_box(m, -5, -5, 0, 5, 5, 2, "gunmetal2", r=0)
    KI.round_box(m, -4, -4, 2, 4, 4, 12, "dark", r=0)
    KI.shell_paint(m, 9, 10, "gold")
    m.box(-4, -4.5, 3, 4, -4, 4, "window_dim")
    KI.round_box(m, -4.5, -4.5, 12, 4.5, 4.5, 13, "gunmetal", r=0)
    KI.disc_slab(m, 0, 0, 2.2, 13, 14, "gold2")
    m.box(-0.5, -0.5, 14, 0.5, 0.5, 16, "gold")
    for z in range(16, 21):
        rr = 1.4 + (z - 16) * 0.55
        KI.disc_slab(m, 0, 0, rr, z, z + 1, "gold")
    m.g[K.disc_mask(m, 0, 0, rr - 1.0), 20] = M["gold2"]
    for sx in (-1, 1):
        line3(m, (sx * 2.5, 0, 19), (sx * 3.8, 0, 18), "gold")
        line3(m, (sx * 3.8, 0, 18), (sx * 2.6, 0, 16.5), "gold")
    m.anchor("lights", 0, -4.5)
    return m


def build_ship_model():
    """Ship model on a stand: a little stealth flying-wing (umbra black with
    violet seams) on a chrome rod above a lit base (1 tile)."""
    m = V.Model(16, 12, 15)
    KI.round_box(m, -5, -4, 0, 5, 4, 2, "gunmetal2", r=0)
    m.box(-4, -4, 1, 4, -3.5, 2, "cyan_dim")
    m.box(-0.5, -0.5, 2, 0.5, 0.5, 9, "steel")
    # flying wing: chevron planform, 15 wide, nose toward -y (the camera)
    X, Y = K.xy(m)
    wing = (Y > -5 + np.abs(X) * 0.55) & (Y < -1.5 + np.abs(X) * 0.55) & (np.abs(X) < 7.6)
    saw = ((np.abs(X) % 3.0) < 1.5) & (Y > -2.5 + np.abs(X) * 0.55)
    wing &= ~saw
    m.g[wing, 9] = M["umbra_black2"]
    m.g[wing, 10] = M["umbra_black"]
    lead = wing & ~np.roll(wing, 1, axis=1)
    m.g[lead, 10] = M["steel2"]
    body = wing & (np.abs(X) < 2.6)
    m.g[body, 11] = M["umbra_violet"]
    m.g[wing & (np.abs(X) < 1.0) & (Y < -3.0), 11] = M["glass"]
    seam = wing & (np.abs(np.abs(X) - 3.2) < 0.5)
    m.g[seam, 10] = M["umbra_seam"]
    m.g[wing & (np.abs(X) > 6.5), 10] = M["umbra_violet"]
    m.g[wing & (Y > 0.5 + np.abs(X) * 0.55) & (np.abs(X) < 2), 10] = M["engine"]
    m.anchor("lights", 0, -3.5)
    return m


# ================================================================ wall decor
# Upright, 2 voxels deep, front on -y; the game hangs them with their foot
# WALL_Z voxels above the deck on a tile's north edge.


def _frame(m, w, h, mat="gunmetal2"):
    hw = w / 2.0
    m.box(-hw, -1, 0, hw, 1, h, mat)
    return hw


def _pix(m, x0, ztop, rows, cmap):
    KI.pixel_face(m, x0, ztop, rows, cmap, j=0)


def build_poster_belt():
    """Beltbreaker poster: a mining ship over an asteroid belt at sunrise,
    with BELT lettering (our own game brand)."""
    m = V.Model(14, 2, 18)
    _frame(m, 14, 18, "gunmetal2")
    rows = [
        "............",
        "..oooooooo..",
        ".oyyyyyyyyo.",
        "kkkkkkkkkkkk",
        "kk..kkk..kkk",
        "kkkkk..kkkkk",
        "kkkwwwwkkkkk",
        "kkwocccowkkk",
        "kkkwwwwkkkkk",
        "kkkkkkkkkkkk",
        "krrkkrrrkkrk",
        "rrrrrrrrrrrr",
        "RrRrRRrRRrRr",
        "kkkkkkkkkkkk",
        "kOkOkOkOkkkk",
        "kkkkkkkkkkkk",
    ]
    cmap = {".": "corv_navy", "o": "orange", "y": "opt_yellow", "k": "dark", "w": "white", "c": "cyan",
            "r": "rock1", "R": "rock3", "O": "orange"}
    _pix(m, -6, 16, rows, cmap)
    return m


def build_poster_helix():
    """Helix Dynamics recruitment poster: gloss white with a cyan helix and
    a sleek racer silhouette (in-game brand)."""
    m = V.Model(12, 2, 16)
    _frame(m, 12, 16, "helix_white2")
    rows = [
        "wwwwwwwwww",
        "wwccwwccww",
        "wwwccccwww",
        "wwwwccwwww",
        "wwwccccwww",
        "wwccwwccww",
        "wwwccccwww",
        "wwwwccwwww",
        "wwwwwwwwww",
        "wkkkkkkkkw",
        "wwkwwwwkww",
        "wwwwwwwwww",
        "wcwcwcwcww",
        "wwwwwwwwww",
    ]
    cmap = {"w": "helix_white", "c": "helix_cyan", "k": "gunmetal2"}
    _pix(m, -5, 14, rows, cmap)
    K.vox(m, 0.5, -1.5, 9, "helix_glow")
    return m


def build_poster_atlas():
    """Atlas Haulage poster: freight green and cream, a hauler towing
    containers and a big arrow (in-game brand)."""
    m = V.Model(16, 2, 12)
    _frame(m, 16, 12, "atlas_green2")
    rows = [
        "cccccccccccccc",
        "cggggggggggggc",
        "cgcccgcccgcccg",
        "cggggggggggggc",
        "cccccccccccccc",
        "ccooccooccwwgc",
        "ccooccooccwwgg",
        "cccccccccccccc",
        "cggccggccggccc",
        "cccccccccccccc",
    ]
    cmap = {"c": "atlas_cream", "g": "atlas_green", "o": "orange", "w": "white"}
    _pix(m, -7, 10, rows, cmap)
    return m


def build_neon_noodle():
    """Neon sign: a steaming noodle bowl with chopsticks, in hot pink and
    cyan tubes on a black backing."""
    m = V.Model(14, 3, 12)
    m.box(-7, 0, 0, 7, 1.5, 12, "umbra_black")
    rows = [
        "......p..p....",
        ".....p..p.....",
        "......p..p....",
        "...........cc.",
        "..........cc..",
        ".ppppppppcppp.",
        "..p.......cp..",
        "...p.....p....",
        "....ppppp.....",
        "..............",
    ]
    cmap = {"p": "lamp_red", "c": "cyan"}
    for r, row in enumerate(rows):
        z = 10 - r
        for c, ch in enumerate(row):
            if ch in cmap:
                K.vox(m, -7 + c + 0.5, -1, z, cmap[ch])
                K.vox(m, -7 + c + 0.5, 0.5, z, "lamp_red_dim" if ch == "p" else "cyan_dim")
    m.anchor("lights", 0, -1)
    return m


def build_neon_planet():
    """Neon sign: a ringed planet with a little moon, violet and amber tubes."""
    m = V.Model(16, 3, 12)
    m.box(-8, 0, 0, 8, 1.5, 12, "umbra_black")
    for k in range(64):
        a = k * math.tau / 64
        K.vox(m, 3.4 * math.cos(a), -1, int(6 + 3.4 * math.sin(a)), "umbra_seam")
    for k in range(120):
        a = k * math.tau / 120
        x = 7.2 * math.cos(a)
        z = 6 + 1.8 * math.sin(a) - 0.25 * x
        if math.sin(a) < 0 or abs(x) > 3.4:
            K.vox(m, x, -1, int(round(z)), "lamp_amber")
    K.vox(m, 5.5, -1, 10, "lamp_amber")
    K.vox(m, 6.5, -1, 10, "lamp_amber")
    K.vox(m, -5.5, -1, 2, "cyan")
    K.vox(m, -4.5, -1, 1, "cyan")
    m.anchor("lights", 0, -1)
    return m


def build_screen():
    """Wall screen: slim bezel, a star map with a route and a status bar."""
    m = V.Model(16, 2, 10)
    _frame(m, 16, 10, "gunmetal2")
    rows = [
        "kkkkkkkkkkkkkk",
        "kk.kkkkkk.kkkk",
        "kkkkcckkkkkk.k",
        "k.kkkkcckkkkkk",
        "kkkkkkkkcyykkk",
        "kkk.kkkkkkkk.k",
        "kkkkkkkk.kkkkk",
        "aaaaaagggggkkk",
    ]
    cmap = {"k": "glass", ".": "lamp_white", "c": "cyan", "y": "lamp_amber", "a": "window", "g": "green_glow"}
    _pix(m, -7, 9, rows, cmap)
    m.anchor("lights", 0, -1)
    return m


# ================================================================ shopfronts
# Same footprint as characters.py build_shopfront (112 x 12 x 46): "orange"
# is the sector livery the game recolours.


def _shopfront_base(m, L):
    m.box(-52, -1, 0, 52, 1, 1, "orange2")
    for x in (-40.5, 0.5, 40.5):
        L.add(m, x, -1.5, 45, "lamp_amber")


def build_shopfront_garden():
    """Garden arch: two timber trellis posts wound with flowering vines,
    planters at their feet and a leafy header beam with a lit sign band."""
    m = V.Model(112, 12, 46)
    L = KL.Lights()
    rnd = random.Random(12)
    for x0 in (-56, 49):
        m.box(x0, -2, 0, x0 + 7, 3, 3, "white2")                    # planter
        m.box(x0 + 1, -1, 3, x0 + 6, 2, 4, "rust2")
        for xx in (x0 + 1, x0 + 5):
            m.box(xx, -1, 3, xx + 1, 1, 40, "rusty")
        for z in range(5, 40, 4):
            m.box(x0 + 1, -1, z, x0 + 6, 1, z + 1, "ochre2")
        # vines spiralling up
        for k in range(70):
            z = rnd.uniform(4, 40)
            x = x0 + rnd.uniform(0, 7)
            y = rnd.choice((-2, -1.5, 1.5))
            K.vox(m, x, y, int(z), rnd.choice(["banner", "banner", "olive", "atlas_green"]))
        for k in range(10):
            K.vox(m, x0 + rnd.uniform(0, 7), -2, int(rnd.uniform(6, 38)), rnd.choice(["war_red", "white", "opt_yellow"]))
    # header: beam and a trough of greenery along the top
    m.box(-56, -2, 38, 56, 2, 42, "rusty")
    m.box(-50, -2.5, 39, 50, -2, 41, "orange")
    for x in range(-48, 48, 6):
        m.box(x, -2.5, 39.5, x + 3, -2, 40.5, "window")
    foliage(m, [((x, 0, 43.5), (4.5, 3.0, 2.2)) for x in range(-54, 56, 7)], seed=5, carve=0.18)
    h = m.heights()
    rs = np.random.RandomState(9)
    for (i, j) in zip(*np.nonzero(h > 42)):
        if rs.rand() < 0.1:
            m.g[i, j, h[i, j] - 1] = M[rs.choice(["war_red", "white", "opt_yellow"])]
    # draping vine strands from the beam
    for x in range(-50, 52, 5):
        ln = rnd.randint(3, 9)
        for z in range(38 - ln, 38):
            K.vox(m, x + rnd.uniform(0, 2), -2.5, z, "banner" if z % 2 else "olive")
    _shopfront_base(m, L)
    L.finish(m, beacon=False)
    return m


def build_shopfront_lumen():
    """Living wall front: dark frames packed with glowing alien plants,
    violet tube lights and a neon header."""
    m = V.Model(112, 12, 46)
    L = KL.Lights()
    rnd = random.Random(4)
    for x0 in (-56, 46):
        m.box(x0, -1, 0, x0 + 10, 3, 44, "umbra_black")
        m.box(x0 + 1, -2, 1, x0 + 9, -1, 43, "umbra_black2")
        for z in range(2, 42):
            for x in range(x0 + 1, x0 + 9):
                r = rnd.random()
                if r < 0.55:
                    K.vox(m, x + 0.5, -2, z, rnd.choice(["teal2", "atlas_green2", "umbra_violet", "banner"]))
                elif r < 0.6:
                    K.vox(m, x + 0.5, -2, z, rnd.choice(["umbra_seam", "teal_glow"]))
                    if rnd.random() < 0.25:
                        L.pts.append((x + 0.5, -2, z))
        m.box(x0 + 4, -2.5, 0, x0 + 5, -2, 44, "umbra_seam")
    m.box(-56, -1, 40, 56, 2, 46, "umbra_black")
    m.box(-46, -2, 41, 46, -1, 42, "orange")
    m.box(-46, -2, 44, 46, -1, 45, "umbra_seam")
    for x in range(-42, 42, 10):
        m.box(x, -2, 42, x + 5, -1, 44, "teal_glow")
    _shopfront_base(m, L)
    L.finish(m, beacon=False)
    return m


def build_shopfront_timber():
    """Timber front: heavy beams, a hanging painted sign board on chains and
    a row of potted plants along the sill."""
    m = V.Model(112, 12, 46)
    L = KL.Lights()
    for x0 in (-56, 50):
        m.box(x0, -2, 0, x0 + 6, 2, 42, "rusty")
        m.box(x0 + 1, -2.5, 2, x0 + 2, -2, 40, "rust2")
        m.box(x0 - 1, -3, 0, x0 + 7, 3, 2, "gunmetal")
    m.box(-56, -3, 38, 56, 3, 44, "rusty")
    m.box(-56, -3, 43, 56, 3, 44, "ochre2")
    for x in range(-54, 56, 8):
        m.box(x, -3.5, 39, x + 1, -3, 43, "rust2")
    # hanging sign board
    for x in (-18, 17):
        line3(m, (x + 0.5, -2, 38), (x + 0.5, -2, 33), "steel")
    m.box(-22, -2.5, 25, 22, -1, 33, "rust2")
    m.box(-21, -3, 26, 21, -2.5, 32, "orange")
    m.box(-19, -3.5, 28, 19, -3, 30, "atlas_cream")
    # sill planters
    for x in (-46, -38, 38, 46):
        m.box(x - 3, -2, 0, x + 3, 2, 3, "white")
        foliage(m, [((x, 0, 4.5), (3.2, 2.5, 2.0))], seed=x + 60, carve=0.1)
        K.vox(m, x + 0.5, -2.5, 5, "war_red")
    _shopfront_base(m, L)
    for x in (-40.5, 0.5, 40.5):
        L.add(m, x, -3.5, 37, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ================================================================ registry


MODELS = {
    # plants
    "vx_decor_fern": build_fern,
    "vx_decor_palm": build_palm,
    "vx_decor_succulents": build_succulents,
    "vx_decor_bonsai": build_bonsai,
    "vx_decor_vines": build_vines,
    "vx_decor_shrub": build_shrub,
    "vx_decor_bamboo": build_bamboo,
    "vx_decor_bloom": build_bloom,
    "vx_decor_cactus": build_cactus,
    "vx_decor_tree_small": build_tree_small,
    "vx_decor_hydro": build_hydro,
    "vx_decor_tree_big": build_tree_big,
    "vx_decor_flowers": build_flowers,
    # furniture
    "vx_decor_chair_cafe": finished(build_chair_cafe, seed=11, dapple=0.18, nick=0.04, shade=0.5, livery=0.12),
    "vx_decor_chair_lounge": finished(build_chair_lounge, seed=12, dapple=0.2, nick=0.06, shade=0.6),
    "vx_decor_stool": finished(build_stool, seed=13, dapple=0.18, nick=0.04, shade=0.5),
    "vx_decor_bench": build_bench,
    "vx_decor_table_round": finished(build_table_round, seed=14, dapple=0.14, nick=0.04, shade=0.5),
    "vx_decor_table_long": finished(build_table_long, seed=15, dapple=0.18, nick=0.04, shade=0.5, grain=0.6),
    "vx_decor_table_coffee": finished(build_table_coffee, seed=16, dapple=0.18, nick=0.04, shade=0.5, grain=0.6, livery=0.1),
    "vx_decor_table_bar": finished(build_table_bar, seed=17, dapple=0.18, nick=0.03, shade=0.5, grain=0.6),
    "vx_decor_sofa": finished(build_sofa, seed=18, dapple=0.2, nick=0.06, shade=0.6),
    "vx_decor_bed": finished(build_bed, seed=19, dapple=0.18, nick=0.04, shade=0.6, grain=0.6),
    "vx_decor_shelf": finished(build_shelf, seed=20, dapple=0.16, nick=0.03, shade=0.4, grain=0.6),
    "vx_decor_rug": build_rug,
    "vx_decor_lamp_floor": finished(build_lamp_floor, seed=21, dapple=0.15, shade=0.4),
    "vx_decor_lamp_table": finished(build_lamp_table, seed=22, dapple=0.15, shade=0.4),
    # displays
    "vx_decor_trophy": build_trophy,
    "vx_decor_ship_model": build_ship_model,
    # wall
    "vx_decor_poster_belt": build_poster_belt,
    "vx_decor_poster_helix": build_poster_helix,
    "vx_decor_poster_atlas": build_poster_atlas,
    "vx_decor_neon_noodle": build_neon_noodle,
    "vx_decor_neon_planet": build_neon_planet,
    "vx_decor_screen": build_screen,
    # shopfronts
    "vx_int_shopfront_garden": build_shopfront_garden,
    "vx_int_shopfront_lumen": build_shopfront_lumen,
    "vx_int_shopfront_timber": build_shopfront_timber,
}


def resolve(a):
    if a in MODELS:
        return a
    for p in ("vx_decor_", "vx_int_shopfront_", "vx_"):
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
