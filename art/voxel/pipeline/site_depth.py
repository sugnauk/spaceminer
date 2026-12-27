"""Galaxy at Large: SITE DEPTH kit (stations/site_depth.gd). What gives the
on-foot mission sites and the puzzle chambers height and layers: the solid
mass the rooms are cut into (it steps up from the walls), things standing on
it, raised platforms, grated channels in the floor, pillars along the back
walls with something strung between them, wall dressing and tall pieces that
stand in the rooms.

Run from the repo root:
    python3 art/voxel/pipeline/site_depth.py [names...] [--fast]

Half-size voxels (finer.py): sizes and coordinates below are world voxels in
half steps, so every piece keeps the footprint and height the game places it
by. Clean tones, no speckle; pieces that stand end to end keep hard rims.

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. Six looks, one per
site theme: ds deserted station, fc corporate facility, bk bunker, cv cave
(and Gravelock's rock), op frontier outpost, lb field engineering chamber.

| Model (vx_sd_<look>_*) | Size | What |
|---|---|---|
| top, _v2 .. _v5 | 16x16x29 | one tile of the mass; its top is at 28 (_v4, _v5: a hatch and lapped sheets, or more ground) |
| feat, _v2, _v3 | up to 30x26x20 | stands on the mass |
| chan, _v2 | 16x16x14 | a grated channel; its top 2 voxels are floor level |
| isle, _v2 | 16x16x5 | platform paving, drawn ISLE_Z up |
| kerb | 16x4x6 | platform riser, a light under its lip |
| pil | 10x7x27 | pillar against a back wall |
| span | 62x6x15 | strung between two pillars, hangs from its top |
| hang, _v2 | 20x5x14 | on a back wall between pillars |
| stand, _v2 | about 20x16x40 | tall, stands in a room |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import K, V, noise3  # noqa: E402
from nature import facets  # noqa: E402

M = V.M
TOP = 28
TAU = math.tau

# body: big surfaces, dark: recesses, trim: edges, glow / dim: lights,
# wire: what hangs, slab: platform paving
ST = {
    "ds": dict(body="gunmetal", dark="gunmetal2", trim="steel2", glow="lamp_red_dim", dim="lamp_red_dim", wire="grime", slab="deck2"),
    "fc": dict(body="hdeck", dark="gunmetal", trim="white2", glow="helix_glow", dim="cyan_dim", wire="gunmetal2", slab="hdeck"),
    "bk": dict(body="olive2", dark="bark2", trim="bark", glow="lamp_amber", dim="window_dim", wire="grime", slab="bark"),
    "cv": dict(body="rock2", dark="rock3", trim="bark", glow="lamp_amber", dim="window_dim", wire="bark2", slab="bark"),
    "op": dict(body="hdeck2", dark="gunmetal2", trim="ochre2", glow="lamp_amber", dim="window_dim", wire="grime", slab="hdeck2"),
    "lb": dict(body="gunmetal", dark="gunmetal2", trim="brass", glow="lamp_amber", dim="window_dim", wire="grime", slab="wood_warm2"),
}
EARTH = ("bk", "cv", "op")
# a stone's foot, its body, a second lump, what catches the light
STONE = {"bk": ("ter_soil", "ter_dirt2", "bark2", "ter_gravel"), "cv": ("rock3", "ter_basalt", "rock2", "rock1"), "op": ("ter_dirt2", "rock2", "rock1", "ter_gravel")}


def rng(st, n, v=0):
    return random.Random(sum((i + 1) * ord(c) for i, c in enumerate(st + n)) * 7 + v * 131)


# ================================================================== helpers


def grid(m):
    """Every cell's middle, as three full arrays."""
    return np.broadcast_arrays(*m._grid())


def noise(m, scale, seed):
    return noise3(m.g.shape, scale * 2.0, seed)


def collar(m, p, u, r, mat, w=0.5):
    """A flat ring round a pipe that runs along u."""
    X, Y, Z = grid(m)
    d = (X - p[0], Y - p[1], Z - p[2])
    t = sum(q * k for q, k in zip(d, u))
    m.fill((np.abs(t) < w) & (sum(q * q for q in d) - t * t < r * r), mat)


def tube(m, a, b, r, mat, bands=(), band="steel2"):
    """A pipe along x or y (or any way), with collars at the given shares."""
    m.bar(a, b, r, mat)
    a, b = np.asarray(a, float), np.asarray(b, float)
    u = (b - a) / max(np.linalg.norm(b - a), 1e-6)
    for t in bands:
        p = a + (b - a) * t
        collar(m, p, u, r + 0.5, band)


def frame_xz(m, x0, x1, z0, z1, y0, y1, w, mat):
    for a, b, c, d in ((x0, x1, z0, z0 + w), (x0, x1, z1 - w, z1), (x0, x0 + w, z0, z1), (x1 - w, x1, z0, z1)):
        m.box(a, y0, c, b, y1, d, mat)


def bolts(m, pts, mat="steel2"):
    for x, y, z in pts:
        m.box(x - 0.25, y - 0.25, z, x + 0.25, y + 0.25, z + 0.5, mat)


def wheel(m, x, y, z, r, mat):
    """A valve wheel facing the camera."""
    X, Y, Z = grid(m)
    q = np.hypot(X - x, Z - z)
    on = np.abs(Y - y) < 0.5
    m.fill(on & (q < r) & (q > r - 0.7), mat)
    m.fill(on & (q < r) & ((np.abs(X - x) < 0.3) | (np.abs(Z - z) < 0.3)), mat)


def fan(m, x, y, z, r, rim, blade):
    """A fan lying in a ring, seen from above; z is the ring's top."""
    X, Y, Z = grid(m)
    q, a = np.hypot(X - x, Y - y), np.arctan2(Y - y, X - x)
    m.fill((q < r + 0.8) & (Z > z - 2) & (Z < z), rim)
    m.fill((q < r) & (Z > z - 2) & (Z < z), 0)
    m.fill((q < r) & (Z > z - 2.5) & (Z < z - 1.5), "dark")
    m.fill((q < r) & (np.cos(a * 5 + q * 0.35) > 0.25) & (Z > z - 1.5) & (Z < z - 1), blade)
    m.fill((q < r) & ((np.abs(q - r * 0.62) < 0.27) | (np.abs(X - x) < 0.27) | (np.abs(Y - y) < 0.27)) & (Z > z - 0.5) & (Z < z), rim)
    m.fill((q < 1.1) & (Z > z - 1.5) & (Z < z), rim)


def ground(m, v, seed, n=4):
    """Patches 0..1 on a tile's top that run on into any other shape of it:
    the lattice points on its edges are the same in all of them."""
    lat = np.random.RandomState(seed).rand(n, n)
    lat[1:, 1:] = np.random.RandomState(seed + 17 + v).rand(n - 1, n - 1)
    u = (np.arange(m.sx) + 0.5) / m.sx * n
    i = np.floor(u).astype(int)
    f = u - i
    f = f * f * (3 - 2 * f)
    a, b = i % n, (i + 1) % n
    x = lat[a] * (1 - f)[:, None] + lat[b] * f[:, None]
    return (x[:, a] * (1 - f)[None, :] + x[:, b] * f[None, :])[:, :, None]


def rock(m, c, r, st, seed, lump=0):
    """A broken stone: hard faces, a dark foot, one bedding line, light on top."""
    foot, tone, alt, light = STONE[st]
    n = noise(m, 4.0, seed + 1)
    d = facets(m, c, r, seed, 14) + (n - 0.5) * 0.12
    X, Y, Z = grid(m)
    on = d < 0
    m.fill(on, alt if lump % 3 == 1 else tone)
    dip = np.mod(Z + X * 0.2 + (n - 0.5) * 2.4 + seed % 5, max(r[2] * 0.7, 1.6))
    m.fill(on & (dip < 0.55), foot)
    m.fill(on & (Z < 0.9 + n), foot)
    up = on & ~np.concatenate([on[:, :, 1:], np.zeros_like(on[:, :, :1])], axis=2)
    m.fill(up & (d < -0.03) & (n > 0.5) & (Z > c[2] + r[2] * 0.25), light if st != "bk" else alt)
    return on


def spire(m, x, y, h, r, rnd, tip="rock1"):
    """A stalagmite: drip rings that shrink and wander a little."""
    X, Y, Z = grid(m)
    p, q = rnd.uniform(0, TAU), rnd.uniform(0, TAU)
    t = np.clip(Z / h, 0, 1)
    cx, cy = x + 0.09 * r * np.sin(Z * 0.35 + p) * 2, y + 0.06 * r * np.sin(Z * 0.3 + q) * 2
    ring = np.mod(Z + 0.3 * np.sin(np.arctan2(Y - cy, X - cx) * 2 + p), 3.2)
    R = r * (1 - t) ** 1.15 + 0.45 + 0.28 * (ring < 1.0) * (1 - t)
    on = (np.hypot(X - cx, Y - cy) < R) & (Z < h)
    m.fill(on, "ter_basalt" if rnd.random() < 0.6 else "rock2")
    m.fill(on & (ring < 0.55), "rock3")
    m.fill(on & (Z < r * 0.5), "rock3")
    m.fill(on & (t > 0.88), tip)


def crystal(m, a, b, r, mat, tip="teal_glow_dim"):
    """A six-sided needle from a to b with a point on it."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    e = a + (b - a) * 0.78
    m.bar(a, e, r, mat)
    m.bar(e, b, r, tip, r2=0.2)


def cap(m, x, y, z, r, foot=0.0):
    """A glowing cap on its stalk."""
    m.bar((x, y, foot), (x, y, z), max(0.4, r * 0.24), "rock_ice")
    m.ellipsoid((x, y, z), (r, r, r * 0.5), "teal2")
    m.ellipsoid((x, y, z + r * 0.22), (r * 0.5, r * 0.5, r * 0.4), "teal_glow_dim")


def bag(m, x, y, z, mat, r=(2.9, 1.9, 1.35)):
    """A sandbag: flattened, tied at one end, a seam round it."""
    X, Y, Z = grid(m)
    d = (np.abs(X - x) / r[0]) ** 2.6 + (np.abs(Y - y) / r[1]) ** 2.4 + (np.abs(Z - z) / r[2]) ** 2.4
    m.fill(d < 1, mat)
    m.fill((d < 1) & (np.abs(Z - z) < 0.27) & (d > 0.72), "bark")
    m.box(x + r[0] - 0.3, y - 0.5, z - 0.4, x + r[0] + 0.3, y + 0.5, z + 0.4, "ter_path")


def lamp_box(m, x, y, z, w, h, mat, cage="steel2"):
    """A caged lamp hanging down from z."""
    m.box(x - w, y - w, z - h, x + w, y + w, z, mat)
    m.box(x - w, y - w, z - 0.5, x + w, y + w, z + 0.5, cage)
    m.box(x - w - 0.5, y - w - 0.5, z - h - 0.5, x + w + 0.5, y + w + 0.5, z - h, cage)
    for dx in (-w - 0.25, w + 0.25):
        for dy in (-w - 0.25, w + 0.25):
            m.box(x + dx - 0.25, y + dy - 0.25, z - h, x + dx + 0.25, y + dy + 0.25, z, cage)


def leafy(m, x0, x1, y0, y1, z0, z1, n, rnd, mats=("leaf1", "leaf2", "leaf3")):
    for _ in range(n):
        x, y, z = rnd.uniform(x0, x1), rnd.uniform(y0, y1), rnd.uniform(z0, z1)
        m.ellipsoid((x, y, z), (rnd.uniform(0.6, 1.3), 0.7, rnd.uniform(0.5, 1.0)), rnd.choice(mats))


# =================================================================== mass


def build_top(st, v):
    """A tile of the mass. Its south face shows where it steps down. What
    crosses an edge is the same in every shape, so tiles run on."""
    s = ST[st]
    m = V.Model(16, 16, TOP + 4)
    m.soft = False
    X, Y, Z = grid(m)
    rnd = rng(st, "top", v)
    if st in EARTH:
        foot, tone, alt, light = STONE[st]
        a = X * TAU / 16
        b = Y * TAU / 16
        wave = 0.9 * np.sin(a + 0.6) + 0.5 * np.sin(2 * a + 2.1) + 0.6 * np.sin(b + 1.0)
        inner = np.clip((8 - np.maximum(np.abs(X), np.abs(Y))) / 3.0, 0, 1)
        n, n2 = noise(m, 4.5, 11 + v * 5), noise(m, 1.6, 31 + v)
        bed = np.mod(Z + wave + (n - 0.5) * 2.0 * inner, 14.0)
        ledge = 0.35 + 0.35 * np.sin(np.mod(Z + wave, 4.7) * 1.34) + (n2 - 0.5) * 0.9
        solid = (Z < TOP) & (Y > -8 + np.clip(ledge, 0, 1.4) * (Z < TOP - 0.5))
        m.fill(solid, tone)
        m.fill(solid & (bed > 4.6) & (bed < 8.4), alt)
        m.fill(solid & (bed > 10.4), foot)
        for q in (4.6, 8.4, 10.4):
            m.fill(solid & (np.abs(bed - q) < 0.3), foot)
        top = solid & (Z > TOP - 1)
        m.fill(top, tone)
        g = ground(m, v, ord(st[0]) * 3 + ord(st[1])) + (n2 - 0.5) * 0.16
        patch = "ter_dirt2" if st == "op" else alt
        m.fill(top & (g > 0.52), patch)
        m.fill((Z >= TOP) & (Z < TOP + 0.5) & (g > 0.6), patch)             # low swells
        m.fill((Z >= TOP) & (Z < TOP + 1) & (g > 0.74), patch)
        for k in range((1, 0, 4, 2, 0)[v]):                                 # stones lying on it
            q = rnd.uniform(0.9, 2.1)
            rock(m, (rnd.uniform(-5, 5), rnd.uniform(-5, 5), TOP + q * 0.2), (q * 1.25, q, q * 0.8), st, 40 + v * 9 + k, k)
        m.fill((Z < TOP - 1) & (m.g > 0) & (Y > -6), foot)                  # never seen: one tone
        if st == "bk":                                                      # roots and buried stones
            for k in range(3):
                x, z = rnd.uniform(-6, 6), TOP - 0.7
                while z > TOP - rnd.uniform(6, 12):
                    x2, z2 = float(np.clip(x + rnd.uniform(-1.4, 1.4), -7, 7)), z - 1.6
                    m.bar((x, -7.4, z), (x2, -7.4, z2), 0.45, "bark")
                    x, z = x2, z2
            for k in range(2):
                m.ellipsoid((rnd.uniform(-6, 6), -7.2, rnd.uniform(14, 24)), (1.5, 0.9, 1.0), "ter_gravel")
        elif st == "op" and v in (1, 2):
            for k in range(v):                                              # dry tufts
                x, y = rnd.uniform(-6, 6), rnd.uniform(-6, 6)
                for _ in range(6):
                    m.bar((x, y, TOP - 0.5), (x + rnd.uniform(-1.3, 1.3), y + rnd.uniform(-1, 1), TOP + rnd.uniform(1.4, 2.6)), 0.27, "ter_path")
        elif v == 2:                                                        # a patch of glowing growth
            for _ in range(6):
                q = rnd.uniform(0.8, 1.7)
                cap(m, rnd.gauss(-1, 2.6), rnd.gauss(1, 2.4), TOP + rnd.uniform(1.0, 2.2), q, TOP - 1)
        return m
    # built: plating over a frame, panels with a shadow line down its face
    m.box(-8, -8, 0, 8, 8, TOP, s["dark"])
    m.box(-8, -7.5, 0, 8, 8, TOP, s["body"])
    face = Y < -7
    for z in range(1, TOP - 2, 9):                                          # panels, their seams set back
        m.box(-7.5, -8, z, 7.5, -7.5, z + 8, s["body"])
        m.box(-7.5, -8, z + 7.5, 7.5, -7.5, z + 8, s["trim"])
        for x in (-6.75, 6.75):
            for q in (z + 1, z + 6):
                m.box(x - 0.25, -8, q, x + 0.25, -7.5, q + 0.5, s["dark"])
    if st == "fc":                                                          # a lit slot under a pale brow
        m.box(-8, -8, TOP - 2, 8, -7, TOP, s["trim"])
        m.box(-8, -7.6, TOP - 3.5, 8, -7, TOP - 2, "dark")
        m.box(-5, -8, TOP - 5, 5, -7.5, TOP - 4, s["dim"])
        for x in (-2, 1.5):
            m.box(x, -8, TOP - 5, x + 0.5, -7.5, TOP - 4, "gunmetal")
    elif st == "lb":                                                        # little windows in brass frames
        for k, x in enumerate((-5.5, -1.5, 2.5)):
            m.box(x, -8, TOP - 8, x + 3, -7.5, TOP - 3.5, s["trim"])
            m.box(x + 0.5, -8, TOP - 7.5, x + 2.5, -7.5, TOP - 4, "window_dim" if (k + v) % 3 else "dark")
            m.box(x + 1.25, -8, TOP - 7.5, x + 1.75, -7.5, TOP - 4, s["trim"])
    else:                                                                   # rust weeping from the lid
        for x, l in ((-5, 8), (-4.5, 5), (2.5, 10), (3, 6), (5.5, 4)):
            m.box(x, -8, TOP - l, x + 0.5, -7.5, TOP - 0.5, "rust_streak")
    m.fill((Z > TOP - 0.5) & (Z < TOP) & ((X < -7.5) | (Y < -7.5)) & (st != "fc"), "dark")
    if v == 0:                                                              # a plain plate, bolted down
        m.block(-6.5, -6.5, TOP, 7, 7, TOP + 0.5, s["body"], r=1)
        bolts(m, [(x, y, TOP + 0.5) for x in (-5.5, 6) for y in (-5.5, 6)], s["trim"])
    elif v == 3:                                                            # a hatch
        m.block(-6.5, -6.5, TOP, 7, 7, TOP + 0.5, s["body"], r=1)
        m.block(-4, -3.5, TOP + 0.5, 4.5, 4, TOP + 1, s["dark"], r=1)
        m.block(-3.5, -3, TOP + 0.5, 4, 3.5, TOP + 1.5, s["body"], r=1)
        m.box(-1, 1.5, TOP + 1.5, 1.5, 2, TOP + 2, s["trim"])
        for x in (-2.5, 2):
            m.box(x, 3.5, TOP + 0.5, x + 1, 4.5, TOP + 1.5, s["trim"])
        bolts(m, [(x, y, TOP + 0.5) for x in (-5.5, 6) for y in (-5.5, 6)], s["trim"])
    elif v == 4:                                                            # two sheets, one lapped over the other
        m.box(-7.5, -7.5, TOP, 8, 0.5, TOP + 0.5, s["body"])
        m.box(-7.5, 0, TOP, 8, 8, TOP + 1, s["body"])
        m.box(-7.5, 0, TOP + 0.5, 8, 0.5, TOP + 1, s["trim"] if st != "fc" else "gunmetal")
        bolts(m, [(x, 1.75, TOP + 1) for x in (-6, -2, 2, 6)], s["dark"])
        m.box(2.5, -5.5, TOP + 0.5, 6, -3, TOP + 1, s["dark"])
        for x in (3, 4, 5):
            m.box(x, -5.5, TOP + 0.5, x + 0.5, -3, TOP + 1.5, s["body"])
    elif v == 1:                                                            # a grille over a dark well
        m.box(-6, -5, TOP - 2, 6, 5, TOP, 0)
        m.box(-6, -5, TOP - 2.5, 6, 5, TOP - 2, "dark")
        for x in np.arange(-5.5, 6, 1.5):
            m.box(x, -5, TOP - 1, x + 0.5, 5, TOP - 0.5, s["trim"])
        m.box(-6, -0.25, TOP - 1, 6, 0.25, TOP, s["trim"])
        ring = K.rect_mask(m, -6.5, -5.5, 6.5, 5.5) & ~K.rect_mask(m, -6, -5, 6, 5)
        m.col(ring, TOP, TOP + 0.5, s["trim"])
    else:                                                                   # conduits running through
        for y, r, mat in ((-4.4, 0.9, "pipe"), (-1.9, 0.6, "copper"), (3.4, 0.7, s["trim"])):
            m.bar((-9, y, TOP + r), (9, y, TOP + r), r, mat)
        for x in (-4, 4):
            m.box(x - 0.5, -6, TOP, x + 0.5, 5, TOP + 0.5, s["dark"])
            for y, r in ((-4.4, 0.9), (-1.9, 0.6), (3.4, 0.7)):
                collar(m, (x, y, TOP + r), (1, 0, 0), r + 0.5, s["dark"])
        m.block(-1.5, -5.6, TOP, 1.5, -3.2, TOP + 2.5, s["body"], r=0.5, top=s["trim"])
    return m


def build_feat(st, v):
    s = ST[st]
    rnd = rng(st, "feat", v)
    m = V.Model(30, 26, 22)
    if st in EARTH:
        if v == 0:                                                          # boulders leaning together
            for k, (x, y, r) in enumerate(((-3.5, 2, 6.2), (5.5, 0.5, 5.0), (0.5, -5, 3.9), (-9, -4, 3.0), (9.5, -6, 2.4), (-6.5, 8, 3.2), (7, 7.5, 3.0), (3.5, -9, 1.7), (-3, -9.5, 1.4))):
                rock(m, (x, y, r * 0.38), (r * 1.18, r, r * 1.05), st, ord(st[0]) + k * 5, k)
        elif st == "cv":
            spots = ((-4, 2, 20, 3.9), (4.5, 3.5, 15, 3.3), (0.5, -4, 11, 2.7), (-9.5, -2, 9, 2.4), (9.5, -2.5, 8, 2.3), (5.5, -7, 5, 1.7))
            for x, y, h, r in spots[:6 if v == 1 else 4]:
                spire(m, x, y, h, r, rnd)
            if v == 2:                                                      # crystals among them
                for k in range(9):
                    x, y = rnd.uniform(-9, 9), rnd.uniform(-9, -1)
                    crystal(m, (x, y, 0), (x + rnd.uniform(-3, 3), y + rnd.uniform(-1, 1), rnd.uniform(4, 11)), rnd.uniform(0.6, 1.2), "teal2")
        elif st == "bk":
            if v == 1:                                                      # a sandbag parapet with a wire coil
                for lay in range(3):
                    for k in range(5 - lay % 2):
                        bag(m, -11 + k * 5.5 + (lay % 2) * 2.75, -3, 1.4 + lay * 2.4, "fabric_oat2" if (k + lay) % 3 else "ter_path")
                p = None
                for k in range(100):
                    a = k * 0.5
                    q = (-13 + k * 0.26, 4 + math.cos(a) * 2.6, 3.4 + math.sin(a) * 2.8)
                    if p:
                        m.bar(p, q, 0.3, "steel2")
                    if k % 5 == 0:
                        m.dot(*q, "ore_grey", 0.45)
                    p = q
                for x in (-12, 0, 12):
                    m.bar((x, 4, 0), (x, 4, 7.5), 0.5, "bark")
            else:                                                           # a vent stack and its cowl
                m.block(-7, -6, 0, 7, 7, 4.5, "ter_conc2", r=1)
                m.block(-6, -5, 4.5, 6, 6, 5.5, "ter_conc2", r=1)
                m.bar((0, 0.5, 5), (0, 0.5, 14), 3.3, "olive2")
                for z in (7, 11.5):
                    m.cylinder((0, 0.5, z), 3.8, 0.9, "z", "olive")
                m.cylinder((0, 0.5, 14), 3.4, 1.4, "z", "olive", r2=4.9)
                m.cylinder((0, 0.5, 15.4), 4.9, 1.6, "z", "olive")
                m.cylinder((0, 0.5, 16), 4.1, 1.2, "z", "dark")
                for x in np.arange(-3.5, 4, 1.5):
                    m.box(x, -3.5, 15.6, x + 0.5, 4.5, 16.4, "steel2")
                m.sink(-4, 4, 1.5, 3.5, -6, 0.5, "dark")
                for z in (1.9, 2.9):
                    m.box(-4, -5.9, z, 4, -5.4, z + 0.4, "steel2")
                for x in (-6, 6):
                    m.bar((x, -5, 5), (x * 0.5, -1, 11), 0.35, "steel2")
        elif v == 1:                                                        # a relay mast with a dish
            m.block(-5, -5, 0, 5, 5, 2.5, "ter_conc2", r=0.5)
            bolts(m, [(x, y, 2.5) for x in (-4, 4) for y in (-4, 4)])
            for x in (-1.2, 1.2):
                for y in (-1.2, 1.2):
                    m.bar((x, y, 2.5), (x * 0.5, y * 0.5, 19), 0.42, "steel2")
            for k, z in enumerate(np.arange(4, 18, 2.6)):
                w = 1.2 - z / 34.0
                m.bar((-w if k % 2 else w, -w, z), (w if k % 2 else -w, -w, z + 2.4), 0.3, "steel2")
                m.bar((-w, -w, z), (w, -w, z), 0.3, "steel2")
            for x, y in ((-9, -7), (9, -7), (0, 11)):                       # guy wires
                m.bar((x, y, 0), (0, 0, 17), 0.27, "gunmetal")
                m.block(x - 1, y - 1, 0, x + 1, y + 1, 1, "ter_conc2", r=0.5)
            X, Y, Z = grid(m)
            q = np.hypot(X - 3.5, Z - 13)
            bowl = -4.6 + q * q * 0.075 - 1.6
            m.fill((q < 4.7) & (Y > bowl) & (Y < bowl + 0.8), "hdeck3")
            m.fill((q < 4.7) & (q > 4.1) & (Y > bowl - 0.3) & (Y < bowl + 0.8), "ochre2")
            m.bar((3.5, -5, 13), (3.5, -8.5, 13), 0.3, "steel2")
            m.dot(3.5, -8.8, 13, "gunmetal", 0.7)
            m.bar((0.5, 0, 13), (3.5, -4.4, 13), 0.6, "gunmetal")
            m.dot(0, 0, 20, "lamp_red", 0.8)
        else:                                                               # water tanks on a frame
            for x, mat in ((-7, "hdeck2"), (6, "ochre2")):
                for dx in (-3.4, 3.4):
                    for dy in (-2.4, 4.4):
                        m.bar((x + dx, dy, 0), (x + dx, dy, 4.5), 0.5, "gunmetal")
                m.bar((x - 3.4, -2.4, 0.5), (x + 3.4, -2.4, 4), 0.3, "steel2")
                m.cylinder((x, 1, 4), 5.6, 0.6, "z", "gunmetal")
                m.cylinder((x, 1, 4.5), 5.1, 11, "z", mat)
                m.cylinder((x, 1, 15.5), 5.1, 1.6, "z", mat, r2=2.4)
                m.cylinder((x, 1, 17), 1.4, 0.9, "z", "gunmetal")
                for z in (6.5, 12.5):
                    m.cylinder((x, 1, z), 5.4, 0.6, "z", "steel2")
                m.box(x + 1.5, -4.6, 5, x + 2, -4, 15, "gunmetal")            # a sight glass
                m.box(x - 0.6, -4.6, 7, x, -4, 13, "gunmetal")
                m.box(x - 0.6, -4.8, 7.5, x, -4.2, 10.5, "window_dim")
            tube(m, (-2.2, -2.5, 6), (1.2, -2.5, 6), 0.9, "pipe", (0.15, 0.85))
            wheel(m, -0.5, -4, 6, 1.6, "war_red2")
            m.bar((-0.5, -4, 6), (-0.5, -2.5, 6), 0.35, "steel2")
        return m
    if v == 0:                                                              # an air handler with its fans
        m.block(-13, -8, 0, 13, 9, 1, s["dark"], r=0.5)
        m.block(-12.5, -7.5, 1, 12.5, 8.5, 8.5, s["body"], r=1)
        m.block(-13, -8, 7.5, 13, 9, 8.5, s["body"], r=1)
        for x in (-6.4, 6.4):
            fan(m, x, 0.5, 9.5, 4.6, s["trim"] if st != "fc" else "gunmetal", "steel" if st == "ds" else s["trim"])
        for x0 in (-11.5, -1.5):                                            # louvres down its front
            m.sink(x0, x0 + 8.5, 2, 6.5, -7.5, 0.5, "dark")
            for z in (2.5, 4, 5.5):
                m.box(x0, -7.5, z, x0 + 8.5, -7, z + 0.5, s["trim"])
        m.box(8.5, -8, 2, 11.5, -7.5, 6.5, s["dark"])
        m.box(9, -8.5, 4.5, 11, -8, 5.5, s["dim"])
        m.box(9, -8.5, 3, 9.5, -8, 3.5, "lamp_green" if st != "ds" else "rusty")
        tube(m, (-13, 9.6, 3), (13, 9.6, 3), 1.0, "copper" if st == "lb" else "pipe", (0.2, 0.8))
        if st == "ds":                                                      # one fan's cover hangs off
            m.bar((9, -7.8, 9), (12.4, -8.6, 2), 0.7, "rusty")
    elif v == 1:                                                            # ducts turning a corner
        for a, mat in (((-15, 1, 2, 5, 8, 9), s["body"]), ((-2, -12, 2, 5, 8, 9), s["body"])):
            m.box(*a, mat)
        for x in (-14, -9.5, -5):
            m.box(x, 0.5, 1.5, x + 1, 8.5, 9.5, s["trim"])
        for y in (-11.5, -7, -2.5):
            m.box(-2.5, y, 1.5, 5.5, y + 1, 9.5, s["trim"])
        for x in (-12, -7):                                                 # folded creases on the sheet
            m.box(x, 1, 9, x + 0.5, 8, 9.5, s["body"])
        m.sink(-1, 4, 3, 8, -12, 1, "dark")
        for z in (3.5, 5, 6.5):
            m.box(-1, -12, z, 4, -11.5, z + 0.5, s["trim"])
        m.block(-0.5, 2.5, 9, 3.5, 6.5, 10, s["dark"], r=0.5, top=s["trim"])
        for x in (-12, 3.5):
            for y in (2, 7):
                m.bar((x, y, 0), (x, y, 2), 0.5, s["dark"])
        tube(m, (9, -12, 2.2), (9, 12, 2.2), 1.3, "copper", (0.12, 0.5, 0.88))
        tube(m, (12, -12, 1.4), (12, 12, 1.4), 0.7, s["trim"], (0.12, 0.88))
        if st == "ds":
            m.box(-10, 0.5, 4, -7, 1.5, 7, "dark")
            m.bar((-9.5, 0.4, 7), (-7.5, -1.5, 2.5), 0.6, "rusty")
    elif st == "lb":                                                        # a skylight
        m.block(-11, -8, 0, 11, 8, 3.5, s["dark"], r=1)
        m.block(-10.5, -7.5, 3, 10.5, 7.5, 4, s["trim"], r=1)
        m.box(-9, -6, 3, 9, 6, 4.5, "window_dim")
        for x in (-9.5, -3.25, 2.75, 9):
            m.box(x, -6.5, 3.5, x + 0.5, 6.5, 5.5, s["trim"])
        m.box(-9.5, -0.25, 3.5, 9.5, 0.25, 6, s["trim"])
        m.sink(-9, 9, 1, 2, -8, 0.5, "gunmetal")
    else:                                                                   # an aerial cluster
        m.block(-9, -7, 0, 9, 7, 2.5, s["dark"], r=0.5, top=s["body"])
        bolts(m, [(x, y, 2.5) for x in (-8, 8) for y in (-6, 6)], s["trim"])
        for x, h in ((-6, 19), (-1, 13), (5, 16)):
            m.cylinder((x, 1, 2.5), 1.1, 1.5, "z", s["trim"])
            m.bar((x, 1, 3), (x, 1, h), 0.4, s["trim"])
            for q, w in ((h - 3, 2.6), (h - 5, 2.0), (h - 7, 1.4)):
                m.bar((x - w, 1, q), (x + w, 1, q), 0.3, s["trim"])
            m.dot(x, 1, h + 0.4, "lamp_red" if st == "fc" else "lamp_red_dim", 0.7)
        X, Y, Z = grid(m)
        q = np.hypot(X - 2.5, Z - 7.5)
        bowl = -5.5 + q * q * 0.09
        m.fill((q < 4.2) & (Y > bowl) & (Y < bowl + 0.7), "white2" if st == "fc" else "ore_grey")
        m.fill((q < 4.2) & (q > 3.6) & (Y > bowl - 0.3) & (Y < bowl + 0.7), s["trim"] if st == "ds" else "gunmetal")
        m.bar((2.5, -5, 7.5), (2.5, -8, 7.5), 0.3, "gunmetal")
        m.bar((2.5, -4, 2.5), (2.5, -4, 7), 0.6, "gunmetal")
    return m


# =============================================================== the floor

CH = 14
BED = 8


def build_chan(st, v):
    s = ST[st]
    m = V.Model(16, 16, CH)
    m.soft = False
    rnd = rng(st, "chan", v)
    earth = st in ("bk", "cv")
    edge = {"bk": "ter_dirt2", "cv": "rock3"}.get(st, s["dark"])
    X, Y, Z = grid(m)
    m.box(-8, -8, 0, 8, 8, CH, edge)
    wob = 0.45 * np.sin(X * TAU / 8 + 1) + 0.35 * np.sin(X * TAU / 16 * 3) if earth else 0 * X
    pit = np.abs(Y) < 6 + wob
    m.fill(pit & (Z > BED), 0)
    m.box(-8, 6, 1, 8, 7, CH - 1, {"bk": "ter_soil", "cv": "rock2"}.get(st, s["body"]), only_solid=True)
    if not earth:                                                           # a light strip along the far wall
        m.box(-8, 6, 10.5, 8, 6.5, 11.5, s["dark"])
        m.box(-7, 6, 10.5, 7, 6.5, 11.5, s["dim"])
        for x in (-8, 7.5):
            m.box(x, 6, BED, x + 0.5, 6.5, CH - 1, s["trim"])
    w = 1.4 * np.sin((X + 8) * TAU / 16)
    if st == "cv":                                                          # a stream with glowing growth on its banks
        m.fill(pit & (Z < BED + 1), "rock3")
        m.fill(pit & (np.abs(Y - w) < 3.8) & (Z > BED), 0)
        m.fill(pit & (np.abs(Y - w) < 3.8) & (Z > BED - 1) & (Z < BED + 0.5), "liq_water")
        for k in range(6):
            x, y, q = rnd.uniform(-6, 6), (-4.7, 4.9)[k % 2], rnd.uniform(1.0, 1.7)
            rock(m, (x, y, BED + 0.8), (q * 1.2, q * 0.8, q), "cv", 7 + v * 11 + k, k)
        for k in range(4):
            q = rnd.uniform(0.6, 1.0)
            cap(m, rnd.uniform(-6.5, 6.5), (-5, 5)[k % 2], BED + rnd.uniform(2.2, 3.4), q, BED)
    elif st == "bk":                                                        # standing water in a drain
        m.fill(pit & (Z < BED), "bark2")
        m.fill(pit & (np.abs(Y - w) < 4.4) & (Z > BED - 0.5) & (Z < BED), "liq_murk")
        for k in range(5):
            q = rnd.uniform(0.9, 1.6)
            rock(m, (rnd.uniform(-6, 6), (-5, 5)[k % 2], BED + 0.2), (q * 1.2, q * 0.8, q * 0.9), "bk", 3 + v * 13 + k, k)
    elif st == "ds":                                                        # burst plumbing, dead cable
        end = 9 if v else 2.5
        tube(m, (-9, 3, BED + 2), (end, 3, BED + 2), 1.8, "pipe", (0.25, 0.7))
        if not v:                                                           # where it tore
            m.bar((1.5, 3, BED + 2), (3.4, 3, BED + 2), 1.2, "dark")
            for a in range(6):
                q = a * TAU / 6
                m.bar((2, 3 + 1.6 * math.cos(q), BED + 2 + 1.6 * math.sin(q)), (3.8, 3 + 2.3 * math.cos(q), BED + 2 + 2.3 * math.sin(q)), 0.35, "rusty")
        tube(m, (-9, -2.6, BED + 1.2), (9, -2.6, BED + 1.2), 1.1, "rusty", (0.35, 0.8), "gunmetal")
        for y, mat in ((0.4, "war_red2"), (5.2, "grime")):
            m.sag((-9, y, BED + 0.4), (-1.5, y - 1.2, BED + 0.6), -0.8, 0.35, mat)
            m.sag((0 if v else 2, y - 1, BED + 0.5), (9, y, BED + 0.4), -0.6, 0.35, mat)
        m.dot(4.2, 5.6, BED + 3, "lamp_red_dim", 0.6)
    elif st == "fc":                                                        # coolant between white pipes
        m.fill(pit & (Z < BED + 0.5), "liq_coolant")
        for y in (-4.6, 4.6):
            tube(m, (-9, y, BED + 1), (9, y, BED + 1), 1.0, "white2", (0.3, 0.7), "gunmetal")
        x = -5 if v else 2
        m.box(x, -6, BED + 1, x + 1.5, 6, BED + 2.5, "steel2")
        m.box(x + 0.5, -6, BED + 2, x + 1, 6, BED + 3, "gunmetal")
    else:                                                                   # cables, pipes and valves
        tube(m, (-9, 3.2, BED + 2), (9, 3.2, BED + 2), 1.8, "copper" if st == "lb" else "pipe", (0.2, 0.5, 0.8))
        tube(m, (-9, -3, BED + 1.2), (9, -3, BED + 1.2), 1.1, "steel2" if st == "lb" else "ochre2", (0.35, 0.65), "gunmetal")
        x = 3 if v else -3
        m.bar((x, 3.2, BED + 2), (x, 3.2, BED + 4.5), 0.5, "brass")
        X2 = np.hypot(X - x, Y - 3.2)
        m.fill((X2 < 1.9) & (X2 > 1.2) & (Z > BED + 4) & (Z < BED + 4.5), "war_red2")
        m.fill((X2 < 1.9) & ((np.abs(X - x) < 0.3) | (np.abs(Y - 3.2) < 0.3)) & (Z > BED + 4) & (Z < BED + 4.5), "war_red2")
        for y, mat in ((0.6, "war_red2"), (-0.5, "gunmetal")):
            m.sag((-9, y, BED + 0.4), (0, y - 0.6, BED + 0.4), -0.5, 0.35, mat)
            m.sag((0, y - 0.6, BED + 0.4), (9, y, BED + 0.4), 0.2, 0.35, mat)
        m.dot(-x, 5.7, BED + 4, "lamp_green", 0.5)
    # what you walk on
    if earth:                                                               # loose boards laid across
        for k, x in enumerate((-7.5, -2.5, 3)):
            dy, tw = rnd.uniform(-0.7, 0.7), rnd.uniform(-0.035, 0.035)
            on = (np.abs(X - x - 1.25 - Y * tw) < 1.25) & (np.abs(Y - dy) < 7) & (Z > CH - 2) & (Z < CH - 1)
            m.fill(on, "bark" if k % 2 else "wood_warm2")
            m.fill(on & (np.abs(X - x - 1.25 - Y * tw - 0.4) < 0.26) & (Z > CH - 1.5) & (np.sin(Y * 0.9 + k) > -0.3), "bark2")
            for y in (-5.8, 5.8):
                m.box(x + 1, y + dy - 0.25, CH - 1.5, x + 1.5, y + dy + 0.25, CH - 1, "steel2")
        m.box(-8, -8, CH - 1, 8, 8, CH, 0)
        return m
    for x in (-8, 0):                                                       # bearers of the grating
        m.box(x, -6, CH - 1.5, x + 1, 6, CH - 0.5, s["body"])
        m.box(x + 0.5, -6, CH - 1, x + 1, 6, CH - 0.5, s["dark"])
    m.box(-8, 0, CH - 1, 8, 0.5, CH - 0.5, s["body"])
    for y in (-8, 6):
        m.box(-8, y, CH - 1, 8, y + 2, CH, s["body"])
    m.box(-8, -7, CH - 0.5, 8, -6, CH, s["trim"])
    m.box(-8, 6, CH - 0.5, 8, 7, CH, s["trim"])
    bolts(m, [(x, y, CH - 0.5) for x in (-6, -2, 2, 6) for y in (-6.5, 6.5)], s["dark"])
    return m


def build_isle(st, v):
    s = ST[st]
    m = V.Model(16, 16, 5)
    m.soft = False
    rnd = rng(st, "isle", v)
    X, Y, Z = grid(m)
    m.box(-8, -8, 0, 8, 8, 2, s["dark"])
    lid = (Z > 1.5) & (Z < 2)
    if st in ("cv", "bk", "lb"):                                            # planks, their grain and nails
        warm = ("wood_warm2", "wood_warm2", "wood_warm") if st == "lb" else ("bark", "wood_warm2", "bark")
        for k in range(4):
            y0 = -8 + k * 4
            on = (Y > y0 + 0.5) & (Y < y0 + 4) & (Z > 0.5) & (Z < 2)
            cut = (-3.5, 4.5, 0.5, -6)[(k + v) % 4]
            a, b = rnd.choice(warm), rnd.choice(warm)
            m.fill(on & (X < cut), a)
            m.fill(on & (X > cut + 0.5), b)
            m.fill((Y > y0) & (Y < y0 + 0.5) & (Z > 1) & (Z < 2), "bark2")
            m.fill(on & (X > cut) & (X < cut + 0.5) & (Z > 1), "bark2")
            q = (1.4, 2.4, 1.9, 2.8)[(k + v) % 4]                            # a little grain on the pale boards
            for x0, mat in ((-8, a), (cut, b)):
                if mat != "bark":
                    x1 = x0 + 1.5 + rnd.uniform(0, 1.5)
                    m.box(x1, y0 + q, 1.5, x1 + 2.5, y0 + q + 0.4, 2, "bark" if mat == "wood_warm2" else "wood_warm2", only_solid=True)
            for x in (cut - 0.75, cut + 1.25):
                m.box(x - 0.25, y0 + 2, 1.5, x + 0.25, y0 + 2.5, 2, "steel2")
        return m
    m.box(-7.5, -7.5, 1, 8, 8, 2, s["slab"])
    m.fill(lid & ((X < -7.5) | (Y < -7.5)), s["dark"])
    if st == "op" or v:                                                     # tread plate: short raised bars, crosswise
        a, b = np.mod(np.floor(X * 2), 6), np.mod(np.floor(Y * 2), 6)
        one = (a < 3) & (b == 1)
        two = (a == 4) & ((b >= 3) | (b == 2))
        m.fill(lid & (one | two) & (np.abs(X) < 6.5) & (np.abs(Y) < 6.5), "hdeck3" if st == "fc" else "hdeck")
    else:
        m.fill(lid & (((np.abs(X - 0.25) < 0.25) & (Y > -7)) | ((np.abs(Y - 0.25) < 0.25) & (X > -7))), "hdeck2" if st == "fc" else s["body"])
    bolts(m, [(x, y, 1.5) for x in (-6.75, 7.25) for y in (-6.75, 7.25)], s["trim"])
    if v and st == "fc":
        m.col(K.rect_mask(m, -4, -4, 4, 4) & ~K.rect_mask(m, -3.5, -3.5, 3.5, 3.5), 1.5, 2, "cyan_dim")
    return m


def build_kerb(st):
    s = ST[st]
    m = V.Model(16, 4, 7)
    m.soft = False
    wood = st in ("bk", "cv")
    lip = "bark" if wood else s["body"]
    m.box(-8, -1, 0, 8, 2, 5, s["dark"])
    m.box(-7.5, -1, 0.5, 7.5, -0.5, 2.5, lip)
    m.box(-8, -0.5, 2.5, 8, 0, 4, "dark")
    m.box(-8, -2, 4, 8, 2, 6, lip)
    m.box(-8, -2, 5.5, 8, -1, 6, "wood_warm2" if wood else s["trim"])
    m.box(-8, -2, 4, 8, -1.5, 4.5, s["dark"])
    if st == "op":
        X, Y, Z = grid(m)
        on = (Y < -1) & (Z > 5) & (Z < 6)
        m.fill(on, "hazard_k", only_solid=True)
        m.fill(on & (np.mod(X + Y, 4) < 2), "hazard", only_solid=True)
    m.box(-8, -2, 4, -7.5, 2, 6, "dark")
    for x in (-5, 0, 5):
        if st == "fc" or x == 0:
            m.box(x - 0.5, -0.5, 3, x + 0.5, 0, 3.5, s["dim"])
        m.box(x + 2.25, -2, 5, x + 2.75, -1.5, 5.5, "steel2")
    return m


# ================================================================== height


def build_pil(st):
    """Stands against the back wall, half as tall again as it."""
    s = ST[st]
    m = V.Model(12, 8, 28)
    m.soft = False
    if st in ("bk", "cv"):                                                  # timber props with a cross head
        X, Y, Z = grid(m)
        for x in (-4.5, 2):
            m.block(x, -1, 0, x + 2.5, 2, 22, "bark", r=0.5)
            m.box(x, -1, 0, x + 0.5, -0.5, 22, "wood_warm2")
            m.fill((X > x) & (X < x + 2.5) & (Y < -0.5) & (np.abs(X - x - 1.4 - 0.3 * np.sin(Z * 0.5)) < 0.26) & (np.sin(Z * 0.8 + x) > -0.2), "bark2", only_solid=True)
        m.box(-6, -2, 21, 6, 3, 24, "bark")
        m.box(-6, -2, 23.5, 6, -1.5, 24, "wood_warm2")
        for x in (-5.5, 1):
            m.box(x, -2, 22, x + 3.5, -1.5, 22.5, "bark2")
        m.bar((-3, -1.4, 4), (3, -1.4, 17), 0.75, "wood_warm2")
        m.bar((3, -1.4, 14), (4.6, -1.8, 21), 0.6, "bark")
        for x in (-3.25, 3.25):                                             # iron straps
            m.box(x - 1.5, -2, 20, x + 1.5, -1, 21, "gunmetal")
            m.box(x - 0.25, -2.5, 20.25, x + 0.25, -2, 20.75, "steel2")
            m.box(x - 1.5, -1.5, 3.5, x + 1.5, -1, 4.5, "gunmetal")
        if st == "bk":
            for k, (x, z) in enumerate(((-3.2, 1.3), (2.8, 1.3), (-0.3, 3.6))):
                bag(m, x, -1.2, z, "fabric_oat2" if k != 1 else "ter_path", (2.7, 1.8, 1.3))
        else:
            for k, (x, y, q) in enumerate(((-3.4, -0.6, 2.4), (3, -1.2, 1.9), (0.2, -2, 1.3))):
                rock(m, (x, y, q * 0.3), (q * 1.1, q * 0.9, q), "cv", 5 + k * 3, k)
        return m
    m.block(-6, -4, 0, 6, 4, 1.5, s["dark"], r=0.5)
    m.block(-5.5, -3.5, 1.5, 5.5, 4, 3, s["body"], r=0.5)
    m.box(-4, -2, 3, 4, 4, 23, s["body"])
    m.box(-2, -2, 4.5, 2, -1, 21.5, 0)
    m.box(-2, -1, 4.5, 2, -0.5, 21.5, "dark")
    for x in (-4, 3):                                                       # flanges
        m.box(x, -3, 3, x + 1, -2, 23, s["trim"])
        for z in (6, 10, 14, 18):
            m.box(x + 0.25, -3.5, z, x + 0.75, -3, z + 0.5, s["dark"])
    if st == "fc":
        m.box(-0.5, -1.5, 5.5, 0.5, -1, 20.5, "cyan_dim")
        for z in (5, 12.5, 20.5):
            m.box(-1.5, -2, z, 1.5, -1, z + 1, "gunmetal")
    elif st == "ds":
        for k, z in enumerate((5, 9, 13, 17)):
            m.bar((-1.6 if k % 2 else 1.6, -1.5, z), (1.6 if k % 2 else -1.6, -1.5, z + 3.8), 0.35, "steel2")
        m.sag((-1, -1.7, 21), (1.4, -1.8, 7), 0, 0.3, "war_red2")
        m.bar((4.8, -0.5, 0), (4.8, -0.5, 14), 0.6, "rusty")
        m.bar((4.8, -0.5, 14), (5.4, -2, 15.6), 0.5, "rusty")
        for x, z0, z1 in ((-3.5, 15, 22), (3, 10, 16), (3.5, 5, 9), (-4, 4, 8)):
            m.box(x, -3, z0, x + 0.5, -2.5, z1, "rust_streak")
    elif st == "op":
        X, Y, Z = grid(m)
        foot = (Z < 1.5) & (np.abs(X) < 6) & (Y < -3)
        m.fill(foot, "hazard_k", only_solid=True)
        m.fill(foot & (np.mod(X + Z, 4) < 2), "hazard", only_solid=True)
        for k, z in enumerate((5, 9)):
            m.bar((-1.6, -1.5, z), (1.6, -1.5, z + 3.6), 0.35, "steel2")
        m.box(-1.5, -2.5, 14, 1.5, -1, 19, "ochre2")
        m.box(-1, -3, 15, 1, -2, 18, "lamp_amber")
        m.box(-1.5, -3.5, 18, 1.5, -2, 18.5, "ochre2")
    else:
        m.box(-1.5, -1.5, 5, 1.5, -1, 21, "wood_warm")
        for z in (7, 12, 17):
            m.box(-1, -2.5, z, 1, -1.5, z + 2, "window")
            m.box(-1.5, -3, z + 2, 1.5, -1, z + 2.5, "brass")
            m.box(-1.5, -3, z - 0.5, 1.5, -1, z, "brass")
    m.block(-5, -3, 22, 5, 4, 23.5, s["dark"], r=0.5)
    m.block(-6, -4, 23.5, 6, 4, 25.5, s["body"], r=0.5)
    m.block(-6, -4, 25.5, 6, 4, 26, s["trim"], r=0.5)
    m.block(-5, -3, 25.5, 5, 3, 26, s["body"], r=0.5)
    if st in ("fc", "lb"):
        m.box(-4, -4, 24, 4, -3.5, 25, s["glow"])
        for x in (-1.5, 1):
            m.box(x, -4, 24, x + 0.5, -3.5, 25, s["body"])
    return m


SL = 62


def build_span(st):
    """Hangs between two pillars four tiles apart; its top is their head."""
    s = ST[st]
    m = V.Model(SL, 6, 16)
    m.soft = False
    rnd = rng(st, "span")
    h = SL / 2.0 - 0.3

    def sag(x, drop):
        return 14 - drop * (1 - (x / h) ** 2)

    def rope(y, drop, mat, x0=-1.0, x1=1.0, r=0.35):
        prev = None
        for k in range(41):
            u = x0 + (x1 - x0) * k / 40.0
            q = (u * h, y, sag(u * h, drop))
            if prev:
                m.bar(prev, q, r, mat)
            prev = q

    if st in ("fc", "op", "lb"):                                            # a light truss
        for z, mat in ((11.4, s["body"]), (14.4, s["trim"])):
            m.bar((-h, 0.5, z), (h, 0.5, z), 0.5, mat)
        for k in range(20):
            x = -h + h / 10 * k
            m.bar((x, 0.5, 11.4 if k % 2 else 14.4), (x + h / 10, 0.5, 14.4 if k % 2 else 11.4), 0.33, s["body"])
    if st == "fc":
        for x in (-19, 0, 19):                                              # long lamps under it
            for dx in (-5, 5):
                m.bar((x + dx, 0, 9.5), (x + dx, 0.4, 11.4), 0.33, "steel2")
            m.box(x - 7, -1.5, 9, x + 7, 1.5, 9.5, "gunmetal")
            m.box(x - 7, -1, 9.5, x + 7, 1, 10, "white2")
            m.box(x - 6.5, -1, 8, x + 6.5, 1, 9, "lamp_white")
            for dx in (-7, 6.5):
                m.box(x + dx, -1.5, 8, x + dx + 0.5, 1.5, 9.5, "white2")
        rope(1.7, 4, "gunmetal2")
    elif st == "op":
        for x in (-18, 0, 18):                                              # work lamps in ochre shades
            m.bar((x, 0.5, 8.5), (x, 0.5, 11.4), 0.4, "gunmetal")
            m.cylinder((x, 0, 7), 2.7, 1.8, "z", "ochre2", r2=1.0)
            m.cylinder((x, 0, 5), 2.2, 2, "z", "lamp_amber")
        rope(1.7, 7, "war_red2")
    elif st == "lb":
        for k, x in enumerate((-22, -11, 0, 11, 22)):
            n = 4 + k % 2 * 3
            m.bar((x, 0.5, 11.4 - n), (x, 0.5, 11.4), 0.3, "brass")
            if k % 2:                                                       # a hanging planter
                m.cylinder((x, 0.5, 2), 1.6, 2.6, "z", "fabric_rust", r2=2.4)
                m.cylinder((x, 0.5, 4.2), 2.7, 0.6, "z", "brass")
                leafy(m, x - 2.6, x + 2.6, -1.6, 2, 4.8, 6.6, 10, rnd)
                for _ in range(4):
                    a = rnd.uniform(-2.6, 2.6)
                    m.bar((x + a, -1.8, 4.6), (x + a * 1.2, -2.1, rnd.uniform(0.6, 2.6)), 0.35, "leaf2")
            else:                                                           # a brass bell lamp
                m.cylinder((x, 0.5, 6.4), 2.2, 1.8, "z", "brass", r2=0.8)
                m.ellipsoid((x, 0.5, 5.6), (1.9, 1.9, 1.6), "lamp_amber", only_empty=True)
    elif st == "ds":                                                        # torn cable, a pipe that let go
        rope(-1, 9, "grime", -1.0, 0.15, 0.42)
        rope(-1, 11, "grime", 0.45, 1.0, 0.42)
        rope(1.7, 5, "gunmetal2")
        tube(m, (-h, 0.5, 13.4), (6, 0.5, 9.4), 0.95, "rusty", (0.15, 0.55, 0.93), "gunmetal")
        m.bar((5.6, 0.5, 9.5), (6.3, 0.5, 9.3), 0.6, "dark")
        for k in range(5):                                                  # frayed ends
            m.bar((4.6, -1, 5.2), (4.6 + rnd.uniform(-1.4, 1.4), -1 + rnd.uniform(-1, 1), rnd.uniform(0.8, 3)), 0.27, "copper" if k % 2 else "war_red2")
        z = sag(-12, 9)
        m.box(-12.5, -1.5, z - 1.5, -11.5, -0.5, z, "gunmetal")
        m.dot(-12, -1, z - 2, "lamp_red_dim", 0.7)
    else:                                                                   # a string of lanterns
        rope(0, 6, s["wire"], r=0.42)
        rope(1.7, 3, "grime")
        for x in (-20, -7, 7, 20):
            z = sag(x, 6)
            m.bar((x, 0, z - 1.4), (x, 0, z), 0.33, "steel2")
            lamp_box(m, x, 0, z - 1.8, 1, 2.8, "lamp_amber")
            m.box(x - 0.5, -0.5, z - 1.4, x + 0.5, 0.5, z - 0.9, "steel2")
        if st == "bk":                                                      # scraps of camouflage net
            for k in range(34):
                x = -h + 2 + k * (2 * h - 4) / 33
                l = 1.5 + 2.2 * abs(math.sin(k * 0.7)) + rnd.uniform(0, 1)
                z = sag(x, 3)
                m.bar((x, 1.9, z), (x + rnd.uniform(-0.8, 0.8), 1.9, z - l), 0.3, "olive2")
                m.ellipsoid((x, 1.9, z - l * rnd.uniform(0.4, 1)), (1.0, 0.6, 0.8), ("olive", "olive2", "banner")[k % 3])
    return m


def build_hang(st, v):
    s = ST[st]
    m = V.Model(20, 5, 15)
    m.soft = False
    rnd = rng(st, "hang", v)
    if st == "cv":
        if v == 0:                                                          # shelves of glowing caps
            for x, z, r in ((-6.5, 9.5, 2.4), (-2.6, 6, 2.9), (2.4, 10.5, 2.0), (6, 7, 2.6), (-7, 3.4, 1.8), (1.6, 2.6, 1.9), (7.6, 2.4, 1.4)):
                m.ellipsoid((x, 2, z - 0.8), (r * 0.5, 1.4, 1.1), "rock_ice")
                m.ellipsoid((x, 1.8, z), (r, r, 0.75), "teal2")
                m.ellipsoid((x, 1.4, z + 0.45), (r * 0.5, r * 0.5, 0.5), "teal_glow_dim")
        else:                                                               # roots
            for k in range(7):
                x, z, r = -8 + k * 2.6, 14.0, 0.75
                end = 14 - rnd.uniform(6, 13)
                while z > end:
                    x2, z2 = x + rnd.uniform(-1, 1), z - 1.6
                    m.bar((x, 1.4, z), (x2, 1.1, z2), r, "bark" if k % 2 else "bark2")
                    if rnd.random() < 0.35:
                        m.bar((x2, 1, z2), (x2 + rnd.choice((-2, 2)), 0.6, z2 - 1.8), 0.3, "bark")
                    x, z, r = x2, z2, max(0.3, r - 0.07)
                m.ellipsoid((x, 1.2, 13.6), (1.3, 0.9, 0.7), "ter_moss")
    elif st == "bk":
        if v == 0:                                                          # a map board
            m.box(-8, 1, 2, 8, 2, 13, "bark")
            frame_xz(m, -8, 8, 2, 13, 0.5, 1.5, 0.5, "wood_warm2")
            m.box(-7, 0.5, 3, 7, 1, 12, "fabric_oat2")
            X, Y, Z = grid(m)
            f = (Y > 0.5) & (Y < 1) & (np.abs(X) < 7) & (Z > 3) & (Z < 12)
            n = np.sin(X * 0.62) + np.cos(Z * 0.84 + 1) + 0.6 * np.sin((X + Z) * 0.4)
            m.fill(f & ((np.abs(n - 0.2) < 0.16) | (np.abs(n - 1.1) < 0.18)), "ter_path")
            m.fill(f & (n < -0.9), "fabric_sage")
            m.bar((-5, 0.4, 4.5), (0, 0.4, 8.5), 0.27, "war_red")
            m.bar((0, 0.4, 8.5), (5, 0.4, 10), 0.27, "war_red")
            for x, z in ((-5, 4.5), (0, 8.5), (5, 10), (4, 5)):
                m.dot(x, 0.2, z, "war_red2", 0.55)
            m.box(-2, -1, 1.5, 6, 1.5, 2, "wood_warm2")
        else:                                                               # helmets and packs on pegs
            m.box(-9, 1, 9.5, 9, 2, 11, "bark")
            m.box(-9, 0.5, 10.5, 9, 1.5, 11, "wood_warm2")
            for x in (-6, 0, 6):
                m.box(x - 0.25, -0.5, 10, x + 0.25, 1, 10.5, "steel2")
                if x:
                    m.ellipsoid((x, 0.4, 7.4), (2.6, 2.2, 2.6), "olive")
                    m.box(x - 3, -2.4, 4, x + 3, 2.4, 7, 0)
                    m.ellipsoid((x, 0.4, 7), (3.0, 2.4, 0.5), "olive2")
                    m.bar((x - 2, 0.4, 7), (x, 0.2, 4), 0.3, "bark")
                    m.bar((x + 2, 0.4, 7), (x, 0.2, 4), 0.3, "bark")
                else:
                    m.block(-2, -1, 3, 2, 1.5, 9, "ter_path", r=0.5)
                    m.block(-2.5, -1.5, 7, 2.5, 1.5, 9, "fabric_oat2", r=0.5)
                    m.box(-1.5, -2, 3.5, 1.5, -1, 6, "fabric_oat2")
                    m.box(-0.25, -2.5, 4.5, 0.25, -1, 8, "bark")
                    m.bar((-3, 0, 9.4), (3, 0, 9.4), 0.9, "olive2")
    elif st == "ds":
        if v == 0:                                                          # an open panel, its door off a hinge
            m.box(-7, 1, 2, 7, 2, 13, "dark")
            frame_xz(m, -7.5, 7.5, 1.5, 13.5, 0.5, 2, 1, "steel2")
            for z in (4, 7.5):
                m.box(-6, 1, z, 0, 1.5, z + 2, "gunmetal")
                m.box(-5.5, 0.5, z + 0.5, -4.5, 1, z + 1.5, "rusty")
                m.box(-3, 0.5, z + 0.5, -1, 1, z + 1, "steel2")
            for x, mat in ((-5, "war_red2"), (-2, "copper"), (2, "blue2"), (3.4, "war_red2"), (5, "copper")):
                m.sag((x, 0.7, 12.4), (x + rnd.uniform(-1.6, 1.6), 0.2, rnd.uniform(2, 5)), 0, 0.3, mat)
            for k in range(16):
                m.box(6.2 + k * 0.14, -1.2 - k * 0.05, 11.5 - k * 0.7, 9.4 + k * 0.04, -0.7 - k * 0.05, 12.2 - k * 0.7, "steel2" if k not in (3, 12) else "gunmetal")
            m.dot(4.5, 0.6, 11.5, "lamp_red_dim", 0.5)
        else:                                                               # cable loops on hooks
            for x, n, mat in ((-6, 9, "grime"), (-5.2, 7, "gunmetal2"), (-1, 12, "rust2"), (0, 10, "grime"), (5, 7, "rust2")):
                p = None
                for k in range(21):
                    a = math.pi * k / 20.0
                    q = (x + 2.6 * math.cos(a), 0.8, 13 - n * math.sin(a))
                    if p:
                        m.bar(p, q, 0.42, mat)
                    p = q
            for x in (-6, -0.5, 5):
                m.box(x - 3, 1, 12.5, x + 3, 2, 14, "gunmetal")
                m.box(x - 3, 0.5, 13.5, x + 3, 1.5, 14, "steel2")
    elif st == "fc":
        if v == 0:                                                          # a data panel
            m.box(-8, 0.5, 3, 8, 2, 13, "white2")
            m.box(-7.5, 0, 3.5, 7.5, 1, 12.5, "gunmetal")
            m.box(-7, 0, 4, 7, 0.5, 12, "dark")
            for z in (6, 8, 10):
                m.box(-6.5, 0, z, 1, 0.5, z + 0.5, "gunmetal2") if z != 6 else None
            for k in range(9):
                h = (2, 3.5, 3, 5, 4, 6, 5, 3, 4.5)[k]
                m.box(-6.5 + k * 0.85, 0, 4.5, -6 + k * 0.85, 0.5, 4.5 + h, "helix_glow" if k % 4 == 3 else "cyan_dim")
            for r in range(5):
                m.box(2.5, 0, 10.5 - r * 1.3, 3, 0.5, 11 - r * 1.3, "lamp_green" if r != 2 else "lamp_amber")
                m.box(3.5, 0, 10.5 - r * 1.3, 4.5 + rnd.uniform(0, 2), 0.5, 11 - r * 1.3, "cyan_dim")
            m.box(-7, -1, 2, 7, 1.5, 3, "white2")
            m.box(-6.5, -1, 2.5, 6.5, 0, 3, "gunmetal")
        else:                                                               # a planted wall
            m.box(-9, 0.5, 1, 9, 2, 13, "gunmetal")
            frame_xz(m, -9.5, 9.5, 0.5, 13.5, 0, 2, 0.5, "white2")
            for z in (2, 5, 8, 11):
                m.box(-9, 0, z - 0.5, 9, 1, z, "gunmetal2")
                leafy(m, -8.4, 8.4, -0.4, 0.8, z, z + 2, 22, rnd)
            for _ in range(7):
                m.dot(rnd.uniform(-8, 8), -0.7, rnd.uniform(2, 12), "helix_white2", 0.5)
    elif st == "op":
        if v == 0:                                                          # tools on a rack
            m.box(-9, 1, 2, 9, 2, 13, "hdeck2")
            for x in np.arange(-8.5, 9, 1.5):
                for z in np.arange(3, 13, 1.5):
                    m.box(x, 1, z, x + 0.5, 1.5, z + 0.5, "gunmetal")
            frame_xz(m, -9, 9, 2, 13, 0.5, 2, 0.5, "ochre2")
            m.bar((-6.8, 0.6, 3), (-6.8, 0.6, 10), 0.45, "wood_warm2")       # a hammer
            m.box(-8.4, -0.2, 9.6, -5.4, 1.2, 11.4, "steel2")
            m.bar((-3.2, 0.6, 4), (-3.2, 0.6, 10), 0.5, "steel2")            # a spanner
            X, Y, Z = grid(m)
            for z in (3.6, 10.8):
                q = np.hypot(X + 3.2, Z - z)
                m.fill((q < 1.5) & (q > 0.6) & (np.abs(Y - 0.6) < 0.5) & ~((np.abs(X + 3.2) < 0.5) & (np.abs(Z - z) > 0.4) & ((Z - z) * (z - 7) > 0)), "steel2")
            m.bar((1, 0.6, 5.5), (1, 0.6, 11.5), 0.45, "wood_warm2")         # a shovel
            m.block(-0.5, 0, 2.5, 2.5, 1, 6, "steel2", r=0.5)
            m.box(4.4, -0.2, 7, 7.6, 1, 10, "ochre2")                        # a drill
            m.bar((3.2, 0.4, 8.8), (4.6, 0.4, 8.8), 0.4, "steel2")
            m.box(6, -0.2, 4, 7.2, 1, 7, "gunmetal")
        else:                                                               # pipes and a gauge
            for z, r, mat in ((3.5, 1.2, "pipe"), (8, 1.4, "ochre2"), (12, 0.8, "copper")):
                tube(m, (-10, 1, z), (10, 1, z), r, mat, (0.12, 0.42, 0.9), "gunmetal")
            m.cylinder((2, -1.4, 7.5), 3.3, 1.6, "y", "gunmetal")
            m.cylinder((2, -1.8, 7.5), 2.8, 0.6, "y", "white2")
            for a in range(7):
                q = -0.6 + a * 0.72
                m.dot(2 + 2.3 * math.cos(q), -1.7, 7.5 + 2.3 * math.sin(q), "gunmetal", 0.33)
            m.bar((2, -2, 7.5), (3.6, -2, 9), 0.33, "war_red")
            wheel(m, -5.5, -0.8, 3.5, 1.9, "war_red2")
            m.bar((-5.5, -0.8, 3.5), (-5.5, 1, 3.5), 0.4, "steel2")
    elif v == 0:                                                            # a lit shelf of parts and books
        for z in (4.5, 10.5):
            m.box(-9, 0, z, 9, 2, z + 0.5, "wood_warm")
            m.box(-9, -0.5, z, 9, 0, z + 0.5, "brass")
            for x in (-7, 6.5):
                m.box(x, 0.5, z - 1.5, x + 0.5, 2, z, "brass")
        m.box(-8.5, 1, 9.5, 8.5, 1.5, 10.5, "window_dim")
        x = -8.0
        while x < 4:
            w, t = rnd.choice((0.5, 1, 1)), rnd.uniform(2.6, 4.2)
            m.box(x, 0.3, 5, x + w, 1.8, 5 + t, rnd.choice(("fabric_rust", "teal2", "ochre2", "ivory2", "corv_navy")))
            x += w if rnd.random() < 0.8 else w + 1
        m.cylinder((6, 1, 5), 1.2, 2.4, "z", "copper")
        m.cylinder((6, 1, 7.4), 0.7, 0.8, "z", "brass")
        for x, r in ((-6, 1.2), (-2.5, 0.9), (3, 1.3)):
            m.cylinder((x, 1, 11), r, 1.4, "z", "fabric_rust" if x < -3 else "brass")
        leafy(m, 2, 4, 0.4, 1.4, 12.4, 13.6, 6, rnd)
    else:                                                                   # a pinned schematic
        m.box(-8, 1, 2, 8, 2, 13, "corv_navy")
        frame_xz(m, -8, 8, 2, 13, 0.5, 2, 0.5, "brass")
        X, Y, Z = grid(m)
        f = (Y > 0.5) & (Y < 1)
        m.box(-7, 0.5, 3, 7, 1, 12, "corv_navy")
        for q in (((-5.5, 4.5), (3, 4.5)), ((3, 4.5), (3, 9.5)), ((3, 9.5), (-2, 9.5)), ((-5.5, 4.5), (-5.5, 8.5)), ((3, 7), (6, 7))):
            m.bar((q[0][0], 0.6, q[0][1]), (q[1][0], 0.6, q[1][1]), 0.27, "cyan_dim")
        for x, z, r in ((-3.5, 8.8, 1.8), (6, 7, 0.9), (0.2, 4.5, 1.0)):
            q = np.hypot(X - x, Z - z)
            m.fill(f & (np.abs(q - r) < 0.3), "cyan_dim")
        for x in (-6.75, 6.75):
            m.dot(x, 0.4, 11.75, "brass", 0.4)
        m.box(3.5, 0.5, 3.5, 6.5, 1, 4, "cyan_dim")
        m.box(4.5, 0.5, 10.5, 6.5, 1, 11, "cyan_dim")
    return m


def build_stand(st, v):
    s = ST[st]
    rnd = rng(st, "stand", v)
    m = V.Model(24, 20, 42)
    X, Y, Z = grid(m)
    if st == "cv":
        spire(m, 0, 1, 39 if v else 28, 6.8 if v else 6.2, rnd)
        for x, y, h, r in ((-7, -1.5, 15, 2.8), (6.8, -2, 11, 2.7), (5, 5, 18, 2.8), (-4.5, 6, 12, 2.4), (1, -6, 6.5, 2.0)):
            spire(m, x, y, h + v * 2, r, rnd)
        for k, (x, y, r) in enumerate(((-3.6, -7, 1.6), (-1.6, -8.2, 1.0), (4.6, -7, 1.4), (8.6, -5.6, 1.0), (-9.4, -5, 1.2))):
            cap(m, x, y, 1.6 + r, r)
    elif st == "bk":
        if v == 0:                                                          # an A-frame of timber with a lamp
            for x in (-9, 9):
                m.bar((x, 0, 0), (x * 0.12, 0, 35), 1.25, "bark")
                m.bar((x - 0.4, -0.9, 0), (x * 0.12 - 0.3, -0.9, 34), 0.4, "wood_warm2")
            m.box(-7, -1.5, 12, 7, -0.5, 14, "wood_warm2")
            m.box(-7, -1.5, 12, 7, -1, 12.5, "bark2")
            m.box(-4, -1.5, 23, 4, -0.5, 24.5, "wood_warm2")
            for x in (-5.8, 5.8):
                m.box(x - 0.25, -2, 12.75, x + 0.25, -1.5, 13.25, "steel2")
            for z in np.arange(31.5, 34, 0.9):                              # the lashing
                m.box(-2.2, -1.5, z, 2.2, 1.5, z + 0.5, "fabric_oat2")
            m.bar((0, -1.8, 27), (0, -1.2, 32), 0.33, "steel2")
            lamp_box(m, 0, -2, 26.5, 1.25, 3.2, "lamp_amber")
            m.sag((0, -1.8, 30), (8, -1, 5), 2, 0.3, "grime")
        else:                                                               # a stack of ammunition and fuel
            for t in range(4):
                z, w = t * 6, 9 - t
                a = "olive2" if t % 2 else "olive"
                m.block(-w, -6, z, w, 6, z + 5.5, a, r=0.5)
                m.box(-w, -6, z + 4, w, 6, z + 4.5, "gunmetal2")
                m.block(-w, -6, z + 4.5, w, 6, z + 5.5, a, r=0.5)
                for x in (-w + 2, w - 3):                                   # clasps and rope handles
                    m.box(x, -6.5, z + 3.5, x + 1, -6, z + 5, "steel2")
                m.bar((-1.6, -6.4, z + 2.8), (1.6, -6.4, z + 2.8), 0.35, "fabric_oat2")
                m.box(-w + 1.5, -6.5, z + 1, -w + 5, -6, z + 1.5, "stencil")
                m.box(-w + 1.5, -6.5, z + 2, -w + 4, -6, z + 2.5, "stencil")
            m.block(-4, -4, 24, 1, 1, 30, "war_red2", r=0.5)                 # a can on top
            m.box(-3, -4.5, 25.5, 0, -4, 28.5, "war_red")
            m.box(-2.5, -2, 30, -0.5, -1.5, 31, "gunmetal")
            m.cylinder((-3, 0, 30), 0.6, 1, "z", "gunmetal")
        for k in range(4):
            bag(m, -8.4 + 5.6 * k, -7.6, 1.4, "fabric_oat2" if k % 3 else "ter_path", (2.8, 1.8, 1.35))
    elif st == "op":                                                        # a floodlight mast, or a drill rig
        m.block(-8, -7, 0, 8, 7, 3.5, "hdeck2", r=0.5)
        rim = (Z > 3) & (Z < 3.5) & ((np.abs(X) > 7) | (np.abs(Y) > 6))
        m.fill(rim, "hazard_k", only_solid=True)
        m.fill(rim & (np.mod(X + Y, 4) < 2), "hazard", only_solid=True)
        m.sink(-6, 6, 1, 2.5, -7, 0.5, "gunmetal2")
        for x in (-2.6, 2.6):
            for y in (-0.8, 1.8):
                m.bar((x, y, 3.5), (x * 0.8, y, 35), 0.5, "steel2")
        for k, z in enumerate(np.arange(5, 33, 4)):
            d = 1 if k % 2 else -1
            m.bar((-2.4 * d, -0.8, z), (2.2 * d, -0.8, z + 4), 0.33, "steel2")
            m.bar((-2.4, -0.8, z), (2.4, -0.8, z), 0.33, "gunmetal")
        if v == 0:
            m.box(-10.5, -1.5, 33.5, 10.5, 1, 35, "gunmetal")
            for x in (-7, 0, 7):
                m.block(x - 3, -3.5, 35, x + 3, 0, 40, "ochre2", r=0.5)
                m.box(x - 2.5, -4, 35.5, x + 2.5, -3.5, 39.5, "gunmetal")
                m.box(x - 2, -4, 36, x + 2, -3.5, 39, "lamp_white")
                m.box(x - 3, -4.5, 39.5, x + 3, -3, 40, "ochre2")
            m.sag((3, 1.5, 33), (6, 4, 3.5), 1, 0.35, "war_red2")
            m.block(4, 1, 3.5, 7, 5, 7, "gunmetal", r=0.5, top="steel2")
        else:
            for z in np.arange(3.5, 24, 1):                                 # the auger's thread
                a = z * 1.3
                m.bar((0, -3.5, z), (2.4 * math.cos(a), -3.5 + 2.4 * math.sin(a), z), 0.5, "ochre2")
            m.bar((0, -3.5, 3.5), (0, -3.5, 24), 1.2, "steel2")
            m.cylinder((0, -3.5, 24), 3.3, 5, "z", "gunmetal")
            for z in (24.5, 27.5):
                m.cylinder((0, -3.5, z), 3.7, 0.8, "z", "steel2")
            m.cylinder((0, -3.5, 29), 2, 2, "z", "ochre2")
            m.box(-1, -4, 31, 1, -3, 34, "steel2")
            m.block(-6, -5, 34, 6, 4, 37.5, "ochre2", r=0.5)
            m.sink(-4, 4, 35, 36.5, -5, 0.5, "gunmetal2")
            m.cylinder((0, 0, 37.5), 2.2, 1, "z", "gunmetal")
            m.dot(0, 0, 39, "lamp_red", 0.8)
            m.sag((3, -3, 27), (6, 2, 3.5), 1, 0.45, "grime")
    elif st == "ds":                                                        # a girder that came down
        a, b = np.array((-7.0, 0, 0)), np.array((8.5, 0, 38.0))
        u = (b - a) / np.linalg.norm(b - a)
        nrm = np.array((u[2], 0, -u[0]))
        P = (X - a[0]) * nrm[0] + Z * nrm[2]
        L = (X - a[0]) * u[0] + Z * u[2]
        near = (L > -1) & (L < 40 + 1.2 * np.sin(Y * 2) + 0.8 * np.sin(P * 3))
        m.fill(near & (np.abs(np.abs(P) - 2.2) < 0.5) & (np.abs(Y) < 2.2), "steel2")   # flanges
        m.fill(near & (np.abs(P) < 2) & (np.abs(Y) < 0.5), "gunmetal")                  # web
        hole = np.hypot(np.mod(L, 7) - 3.5, P) < 1.2
        m.fill(near & hole & (np.abs(Y) < 0.6), 0)
        m.fill(near & (np.abs(np.abs(P) - 2.2) < 0.5) & (Y < -1.5) & (np.sin(L * 0.45) + np.sin(L * 1.1 + 1) > 1.45), "rusty")
        m.fill(near & (np.mod(L, 7) < 0.6) & (np.abs(P) < 2) & (np.abs(Y) < 1.6), "gunmetal2")
        for k in range(8):                                                  # plate and rubble at its foot
            q, r = k * TAU / 8 + 0.3, rnd.uniform(1.3, 2.8)
            d = facets(m, (8.2 * math.cos(q), 5.6 * math.sin(q), 0.6), (r * 1.2, r, r * 0.8), 60 + k, 9)
            m.fill(d < 0, ("gunmetal2", "steel2", "gunmetal", "rusty")[k % 4])
        if v:                                                               # and the locker it hit
            m.block(-11, 2, 0, -3.5, 8, 12, "gunmetal2", r=0.5, top="gunmetal")
            m.sink(-10, -7.5, 1.5, 10.5, 2, 0.5, "dark")
            m.box(-7, 1.5, 1.5, -4.5, 2, 10.5, "gunmetal")
            m.box(-6.5, 1, 6, -6, 1.5, 7.5, "steel2")
            for z in (8, 9):
                m.box(-6.5, 1, z, -5, 1.5, z + 0.5, "dark")
        for k in range(5):
            m.sag((6.5, -0.5, 34), (7 + rnd.uniform(-1, 4), -2, rnd.uniform(17, 27)), 0.5, 0.33, "copper" if k % 2 else "grime")
    else:                                                                   # fc, lb: a lit column
        lit = "cyan_dim" if st == "fc" else "window_dim"
        post = "white2" if st == "fc" else "brass"
        for r, z0, z1, mat in ((8.5, 0, 2, s["dark"]), (8, 2, 3.5, s["body"]), (7.2, 3.5, 4.5, s["trim"]), (6.4, 4.5, 6, s["dark"])):
            m.cylinder((0, 0, z0), r, z1 - z0, "z", mat)
        m.cylinder((0, 0, 5), 4.2, 30, "z", s["body"] if v else lit)
        if v:                                                               # closed, with slits of light
            for a in range(6):
                q = (a + 0.5) * TAU / 6
                m.bar((4 * math.cos(q), 4 * math.sin(q), 14), (4 * math.cos(q), 4 * math.sin(q), 20), 0.5, lit)
                m.bar((4 * math.cos(q), 4 * math.sin(q), 25), (4 * math.cos(q), 4 * math.sin(q), 31), 0.5, lit)
        else:
            for k in range(16):                                             # what drifts up in it
                q, z = rnd.uniform(-2.8, -0.3), rnd.uniform(7, 33)
                m.dot(4.1 * math.cos(q), 4.1 * math.sin(q), z, s["glow"], rnd.uniform(0.35, 0.6))
        for a in range(6):
            q = a * TAU / 6
            m.bar((5 * math.cos(q), 5 * math.sin(q), 5), (5 * math.cos(q), 5 * math.sin(q), 35), 0.75, post)
        for z in (11.5, 21.5, 32.5):
            m.cylinder((0, 0, z), 6.2, 1.8, "z", s["dark"])
            m.cylinder((0, 0, z + 0.6), 6.5, 0.6, "z", post)
        m.cylinder((0, 0, 35), 6.6, 1.5, "z", s["body"], r2=8)
        m.cylinder((0, 0, 36.5), 8, 1.5, "z", s["body"])
        m.cylinder((0, 0, 38), 6, 0.6, "z", s["trim"])
        m.cylinder((0, 0, 38), 5, 1, "z", s["body"])
    return m


MODELS = {}
for _st in ST:
    for _n, _b, _k in (("top", build_top, 5), ("feat", build_feat, 3), ("chan", build_chan, 2), ("isle", build_isle, 2),
                       ("hang", build_hang, 2), ("stand", build_stand, 2)):
        for _v in range(_k):
            MODELS["vx_sd_%s_%s%s" % (_st, _n, "_v%d" % (_v + 1) if _v else "")] = lambda s=_st, b=_b, v=_v: b(s, v)
    for _n, _b in (("kerb", build_kerb), ("pil", build_pil), ("span", build_span)):
        MODELS["vx_sd_%s_%s" % (_st, _n)] = lambda s=_st, b=_b: b(s)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or any(n.startswith("vx_sd_" + a) or n == a for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
