"""Explosions and wreckage (voxel): real 3D models for everything that blows
up, drawn by godot/src/art/blasts.gd. Run from the repo root:

    python3 art/voxel/pipeline/wreckage.py

vx_fx_blast_0..9     one fireball, frame by frame: a white-hot ball that swells,
                     tears into burning rolls and ends as drifting soot.
vx_fx_flame_0..7     a looping deck fire.
vx_fx_spark(_cold)   a glowing chip off metal, or off a shield.
vx_fx_plate_0..3     torn pieces of deck plate with their edges still glowing.
<ship>_brk_0..2      a flagship's own hull broken in three: bow, waist and
                     stern, the decks inside open and burning at each break.
                     The manifest's "off" is where each piece sat (world
                     units along the hull).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

BLAST_N, BLAST_F = 46, 10
FLAME_F = 8
SHIPS = ["vx_war_dreadnought", "vx_vharr_capital", "vx_rust_capital", "vx_concord_capital"]


def noise3(p, seed, cells=64):
    """Value noise at points p (..., 3), 0..1, smooth; wraps at `cells`."""
    lat = np.random.default_rng(seed).random((cells,) * 3).astype(np.float32)
    i = np.floor(p).astype(int)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * lat[(i[..., 0] + dx) % cells, (i[..., 1] + dy) % cells, (i[..., 2] + dz) % cells]
    return out


def fbm(p, seed, octaves=3):
    s, a, t = 0.0, 1.0, 0.0
    for o in range(octaves):
        s = s + a * noise3(p * 2 ** o, seed + o)
        t += a
        a *= 0.5
    return s / t


def points(m):
    x, y, z = np.broadcast_arrays(*m._grid())
    return np.stack([x, y, z], axis=-1)


HEAT = ["smoke", "smoke_dark", "fire_dark", "fire_red", "fire_deep", "fire_orange", "fire_yellow", "fire_white"]
STEPS = [-9, 0.06, 0.16, 0.26, 0.38, 0.52, 0.68, 0.86, 9]


def paint_heat(m, solid, heat):
    """Colour solid voxels by temperature, 0 (soot) to 1 (white hot)."""
    for i, name in enumerate(HEAT):
        m.fill(solid & (heat >= STEPS[i]) & (heat < STEPS[i + 1]), name)


def blast(k):
    u = k / (BLAST_F - 1)
    n = BLAST_N
    m = V.Model(n, n, n)
    p = points(m) - np.array([0, 0, n / 2])
    r = np.linalg.norm(p, axis=-1)
    d = p / np.maximum(r, 1e-3)[..., None]
    # the ball swells fast, then slows; its rolls turn outward as it goes
    big = (n / 2 - 1) * (0.34 + 0.66 * (1 - (1 - u) ** 2.4))
    # billows: folded noise gives round rolls with dark creases between
    fold = 1 - np.abs(2 * fbm(d * 3.4 + 20 + u * 0.7, 3, 2) - 1)
    rolls = 0.7 * fbm(d * 1.9 + 40, 5, 2) + 0.4 * fold
    edge = big * np.clip(0.02 + 1.25 * rolls, 0.3, 1.0)
    puff = fbm(p / 6.0 + 30 - d * u * 2.5, 9)
    # it hollows from the inside and tears into separate burning puffs
    holes = 0.22 + 0.42 * max(0.0, u - 0.3) / 0.7
    solid = (r < edge) & (puff > holes)
    skin = np.clip((edge - r) / np.maximum(edge, 1), 0, 1)
    heat = 1.02 - 1.28 * u + 1.1 * (puff - 0.5) + 0.7 * (fold - 0.72) + 0.8 * skin
    paint_heat(m, solid, heat)
    return m


def flame(k):
    n, h = 20, 28
    m = V.Model(n, n, h)
    p = points(m)
    a = 2 * np.pi * k / FLAME_F
    solid = np.zeros(p.shape[:3], bool)
    heat = np.zeros(p.shape[:3])
    rng = np.random.default_rng(4)
    for i in range(7):
        bx, by = rng.uniform(-5.5, 5.5, 2) if i else (0, 0)
        ph, sp = rng.uniform(0, 6.28), rng.integers(1, 3)
        top = (24 if i == 0 else rng.uniform(9, 18)) * (0.82 + 0.18 * np.sin(sp * a + ph))
        w = 4.6 if i == 0 else rng.uniform(2.2, 3.4)
        z = p[..., 2] / top
        sway = 2.6 * z ** 1.4
        dx = p[..., 0] - bx - sway * np.sin(a + ph + z * 3)
        dy = p[..., 1] - by - sway * np.cos(a + ph * 1.7 + z * 2.4)
        rad = w * np.clip(1 - z, 0, 1) ** 0.75 * (0.75 + 0.6 * np.clip(z * 4, 0, 0.5))
        dist = np.hypot(dx, dy)
        s = (dist < rad) & (z < 1)
        solid |= s
        heat = np.where(s, np.maximum(heat, 1.0 - 0.62 * z - 0.3 * dist / np.maximum(rad, 0.1)), heat)
    paint_heat(m, solid, heat)
    return m


def plate(k):
    n, h = 26, 7
    m = V.Model(n, n, h)
    p = points(m)
    a = np.arctan2(p[..., 1], p[..., 0])
    r = np.hypot(p[..., 0], p[..., 1])
    ang = np.stack([np.cos(a) * 1.7 + 9 * k + 9, np.sin(a) * 1.7 + 9, np.zeros_like(a)], -1)
    edge = 11.8 * (0.45 + 0.75 * fbm(ang, 40 + k, 2))
    z = p[..., 2]
    slab = (r < edge) & (z > 2) & (z < 5)
    m.fill(slab, "steel2")
    x, y = np.floor(p[..., 0]).astype(int), np.floor(p[..., 1]).astype(int)
    m.fill(slab & (z > 4) & ((x % 9 == 0) | (y % 9 == 0)), "gunmetal")
    # ribs and pipes hanging off the underside, run past the torn edge
    rib = (r < edge + 1.5) & (z > 0.9) & (z < 3) & (np.abs((p[..., 0] + 2 * k) % 8 - 4) < 0.9)
    m.fill(rib, "gunmetal", only_empty=True)
    m.fill(slab & (r > edge - 1.2), "fire_deep")
    m.fill(slab & (r > edge - 2.4) & (r <= edge - 1.3), "soot")
    return m


def spark(cold):
    m = V.Model(5, 5, 5)
    p = points(m) - np.array([0, 0, 2.5])
    r = np.abs(p).sum(axis=-1)
    m.fill(r < 3.2, "cyan" if cold else "fire_deep")
    m.fill(r < 2.2, "cyan" if cold else "fire_yellow")
    m.fill((r < 3.2) & (p[..., 2] > 0), "cyan" if cold else "fire_yellow")
    return m


def break_ship(name):
    g = V.read_vox(os.path.join(V.SOURCE, name + ".vox"))
    sx, sy, sz = g.shape
    base = V.Model(sx, sy, sz)
    p = points(base)
    x = np.arange(sx)[:, None, None] + 0.0
    xs = np.nonzero((g != 0).any(axis=(1, 2)))[0]
    lo, hi = xs[0], xs[-1]
    cuts = []
    for i, f in enumerate((0.35, 0.67)):
        c = lo + (hi - lo) * f
        q = np.stack([np.full((sy, sz), 5.0 + 9 * i), p[0, ..., 1] / 7.0 + 30, p[0, ..., 2] / 6.0], -1)
        cuts.append(c + 20 * (fbm(q, 70 + i) - 0.5))
    for k in range(3):
        a = cuts[k - 1][None] if k > 0 else -99.0
        b = cuts[k][None] if k < 2 else sx + 99.0
        keep = (g != 0) & (x >= a) & (x < b)
        # distance in from the torn faces (only real cuts count)
        inn = np.minimum(x - a, b - x)
        # inside the hull: solid all round for two voxels
        occ = g != 0
        inside = occ.copy()
        for ax in (1, 2):
            for s in (-2, -1, 1, 2):
                inside &= np.roll(occ, s, axis=ax)
        zz = np.arange(sz)[None, None, :]
        yy = np.arange(sy)[None, :, None]
        deck = (zz % 6 == 0) | (yy % 13 == 0)
        out = np.where(keep, g, 0)
        depth = 4 + 7 * fbm(p / 5.0 + 11, 80 + k, 2)
        room = keep & inside & ~deck & (inn < depth)
        out[room] = 0
        face = keep & (inn < depth + 2)
        out[face & inside & ~deck & (inn >= depth)] = V.M["fire_yellow"]
        out[face & inside & deck & (inn < 2)] = V.M["fire_orange"]
        out[face & inside & deck & (inn >= 2) & (inn < depth)] = V.M["fire_red"]
        out[keep & ~inside & (inn < 1.5)] = V.M["fire_deep"]
        scorch = keep & ~inside & (inn >= 1.5) & (inn < 4 + 9 * fbm(p / 4.0 + 50, 90 + k, 2))
        out[scorch] = V.M["soot"]
        used = np.nonzero((out != 0).any(axis=(1, 2)))[0]
        x0, x1 = used[0], used[-1] + 1
        m = V.Model(x1 - x0, sy, sz)
        m.g = out[x0:x1].astype(np.uint8)
        m.extra["off"] = round(((x0 + x1) / 2.0 - sx / 2.0) * V.VOXEL, 2)
        m.export("%s_brk_%d" % (name, k), blend=False, preview=False)


def main():
    for k in range(BLAST_F):
        blast(k).export("vx_fx_blast_%d" % k, blend=False, preview=False)
    for k in range(FLAME_F):
        flame(k).export("vx_fx_flame_%d" % k, blend=False, preview=False)
    for k in range(4):
        plate(k).export("vx_fx_plate_%d" % k, blend=False, preview=False)
    spark(False).export("vx_fx_spark", blend=False, preview=False)
    spark(True).export("vx_fx_spark_cold", blend=False, preview=False)
    for s in SHIPS:
        break_ship(s)


if __name__ == "__main__":
    main()
