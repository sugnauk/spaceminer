"""Weapon and tool effects (voxel): the rounds, hits and cuts of space combat,
mining and salvage, drawn by godot/src/art/strikes.gd. Run from the repo root:

    python3 art/voxel/pipeline/strikes.py [slug pellet rail distort spall bite dust grav slag]

Everything that glows is painted in the fire materials (wreckage.py HEAT), so
Voxel.energy() can recolour it. Things that fly or point face +x.

vx_fx_slug           a cannon round: a dark shell with its base burning.
vx_fx_pellet         one scattergun pellet.
vx_fx_rail           a railgun slug: a long needle in a sleeve of rings.
vx_fx_distort_0..3   a distortion bolt: two strands winding round each other.
vx_fx_spall_0..4     a hit on bare hull: a cone of burning metal thrown back.
vx_fx_bite_0..5      where a beam cuts: a crown of molten rock, looping.
vx_fx_dust_0..7      a rock breaking: a rolling shell of dust, hot at first.
vx_fx_grav_0..3      a gravity ring, seen along its beam, turning.
vx_fx_slag_0..2      a cut block of hull, its edges still glowing.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from wreckage import fbm, paint_heat, points, spread  # noqa: E402


def mid(m):
    """Voxel centres measured from the middle of the model."""
    return points(m) - np.array([0, 0, m.sz / 2])


def slug():
    m = V.Model(14, 6, 6)
    p = mid(m)
    x, r = p[..., 0], np.hypot(p[..., 1], p[..., 2])
    m.fill((x > -2) & (x < 4) & (r < 2.6), "gunmetal")
    m.fill((x >= 4) & (r < 2.6 - (x - 4) * 0.7), "fire_deep")
    m.fill((x > 0) & (x < 1.2) & (r < 2.9), "fire_orange")
    tail = (x <= -2) & (r < 2.6 + (x + 2) * 0.42)
    paint_heat(m, tail, 1.1 + (x + 2) * 0.13 - r * 0.1)
    return m


def pellet():
    m = V.Model(7, 3, 3)
    p = mid(m)
    r = np.abs(p[..., 1]) + np.abs(p[..., 2])
    paint_heat(m, r < 1.2 + (p[..., 0] > 0) * 1.2, 0.72 + p[..., 0] * 0.09)
    return m


def rail():
    n = 54
    m = V.Model(n, 9, 9)
    p = mid(m)
    x, r = p[..., 0] + n / 2, np.hypot(p[..., 1], p[..., 2])
    paint_heat(m, r < 0.6 + 1.2 * x / n, 0.45 + 0.6 * x / n)
    # rings thrown off behind the slug, wider and cooler the older they are
    for i, at in enumerate((44, 34, 23, 11)):
        s = (np.abs(x - at) < 0.8) & (np.abs(r - (2.0 + 0.65 * i)) < 0.62)
        paint_heat(m, s, np.where(s, 0.8 - 0.17 * i, 0))
    return m


def distort(k):
    n = 22
    m = V.Model(n, 9, 9)
    p = mid(m)
    x = p[..., 0] + n / 2
    a = x * 0.62 + 2 * np.pi * k / 4
    w = 2.8 * np.sin(np.clip(x / n, 0, 1) * np.pi) ** 0.6
    for s, h in ((1, 0.9), (-1, 0.62)):
        off = np.hypot(p[..., 1] - s * w * np.cos(a), p[..., 2] - s * w * np.sin(a))
        paint_heat(m, off < 1.05, np.full(x.shape, h))
    return m


SPALL_N = 26


def spall(k):
    """The cone opens towards +x from the middle of the model."""
    u = k / 4
    n = SPALL_N
    m = V.Model(n, n, n)
    p = mid(m)
    r = np.linalg.norm(p, axis=-1)
    rng = np.random.default_rng(61)
    solid = r < [3.4, 3.8, 2.6, 0, 0][k] * (0.7 + 0.6 * fbm(p / 3 + 20, 62, 2))
    heat = np.where(solid, 1.05 - 0.7 * u, 0.0)
    for i in range(20):
        d = np.array([1.0, *rng.normal(0, 0.55, 2)])
        d /= np.linalg.norm(d)
        far = rng.uniform(0.35, 1.0) * (n / 2 - 1)
        tip = far * (1 - (1 - min(1.0, 0.32 + u * 0.85)) ** 2)
        tail = tip * min(0.72, 0.1 + 0.75 * u)
        along = p @ d
        off = np.linalg.norm(p - along[..., None] * d, axis=-1)
        s = (along > tail) & (along < tip) & (off < 0.95 - 0.3 * u)
        heat = np.where(s, np.maximum(heat, 1.0 - 0.7 * u - 0.3 * (tip - along) / max(tip - tail, 1)), heat)
        solid |= s
    paint_heat(m, solid, heat)
    return m


def bite(k):
    """Stands on the rock face: the crown opens upwards."""
    n, h, f = 24, 16, 6
    m = V.Model(n, n, h)
    p = points(m)
    a = 2 * np.pi * k / f
    r = np.hypot(p[..., 0], p[..., 1])
    z = p[..., 2]
    # the pool: white in the middle, crusting over at a ragged edge
    edge = 6.6 * (0.7 + 0.6 * fbm(np.stack([p[..., 0] / 4 + 20, p[..., 1] / 4 + 20, np.full(r.shape, 3.0)], -1), 71, 2))
    pool = (z < 2.2 - 0.16 * r) & (r < edge)
    solid, heat = pool.copy(), np.where(pool, 1.08 - 0.72 * r / np.maximum(edge, 1), 0.0)
    rng = np.random.default_rng(72)
    for i in range(13):
        # drops thrown up and out, each at its own point of the loop
        t = ((k + rng.integers(0, f)) % f) / f
        ang, out, up = 2 * np.pi * i / 13 + rng.uniform(-0.2, 0.2), rng.uniform(6, 11), rng.uniform(8, 17)
        for j in range(3):
            q = max(0.0, t - 0.07 * j)
            c = np.array([np.cos(ang) * (1.5 + out * q), np.sin(ang) * (1.5 + out * q), 1 + up * q - 0.62 * up * q * q])
            s = np.linalg.norm(p - c, axis=-1) < (1.35 - 0.3 * j) * (1.1 - 0.5 * t)
            heat = np.where(s, np.maximum(heat, 1.02 - 0.62 * t - 0.13 * j), heat)
            solid |= s
    # tongues of flame licking off the pool
    for i in range(3):
        b = np.array([np.cos(i * 2.1 + 0.5), np.sin(i * 2.1 + 0.5)]) * 2.6
        top = 7.5 + 2.5 * np.sin(a + i * 2.1)
        v = z / top
        off = np.hypot(p[..., 0] - b[0] * (1 + v), p[..., 1] - b[1] * (1 + v))
        s = (v < 1) & (off < 1.9 * (1 - v) + 0.3)
        heat = np.where(s, np.maximum(heat, 0.95 - 0.55 * v), heat)
        solid |= s
    paint_heat(m, solid, heat)
    return m


def dust(k):
    u = k / 7
    n = 52
    m = V.Model(n, n, 40)
    p = mid(m) * np.array([1, 1, 1.3])
    r = np.linalg.norm(p, axis=-1)
    d = p / np.maximum(r, 1e-3)[..., None]
    full = n / 2 - 1
    out = 1 - (1 - u) ** 2.3
    fold = 1 - np.abs(2 * fbm(d * 3.0 + 20 + u * 0.4, 81, 2) - 1)
    edge = full * (0.4 + 0.6 * out) * np.clip(0.5 + 0.62 * fold, 0.4, 1.0)
    puff = fbm(p / 5.0 + 30 - d * u * 2.0, 82)
    solid = (r < edge) & (r > edge * (0.75 * u)) & (puff > 0.32 + 0.4 * u)
    tone = puff + 0.35 * (fold - 0.6) + 0.12 * p[..., 2] / full
    for i, name in enumerate(("rock1", "rock2", "rock3", "rock4")):
        m.fill(solid & (tone > [-9, 0.46, 0.56, 0.66][i]), name)
    # the break itself is hot: seams of fire that are gone by half way
    hot = 1.0 - 2.0 * u + 1.3 * (puff - 0.5) - 0.35 * r / full
    paint_heat_over(m, solid & (hot > 0.34), hot)
    # splinters ahead of the cloud
    rng = np.random.default_rng(83)
    for q in spread(18, 84):
        c = q * full * rng.uniform(0.7, 1.0) * (0.45 + 0.55 * out)
        m.fill(np.abs(p - c).sum(-1) < rng.uniform(1.4, 2.8) * (1.15 - 0.7 * u), "rock2")
    return m


def paint_heat_over(m, solid, heat):
    paint_heat(m, solid, np.where(solid, np.maximum(heat, 0.3), 0))


def grav(k):
    n = 22
    m = V.Model(6, n, n)
    p = mid(m)
    a = np.arctan2(p[..., 2], p[..., 1]) + 2 * np.pi / 3 * k / 4
    r = np.hypot(p[..., 1], p[..., 2])
    s = (np.abs(r - 8.6) < 1.05) & (np.abs(p[..., 0]) < 1.2)
    arc = np.mod(a, 2 * np.pi / 3) / (2 * np.pi / 3)          # three arcs chasing each other
    paint_heat(m, s & (arc < 0.8), 0.25 + 0.8 * arc)
    # a barb inside the head of each arc
    barb = (np.abs(p[..., 0] + 1) < 1.2) & (r > 5.4) & (r < 8.6) & (arc > 0.66) & (arc < 0.8)
    paint_heat(m, barb, np.full(r.shape, 0.75))
    return m


def slag(k):
    n = 12
    m = V.Model(n, n, 8)
    p = mid(m)
    half = np.array([[4.6, 3.4, 2.2], [3.4, 3.4, 3.0], [5.0, 2.2, 1.8]][k])
    cut = 0.75 + 0.5 * fbm(p / 3 + 15 + 7 * k, 91 + k, 2)
    q = (np.abs(p) / half).max(-1)
    solid = q < cut
    m.fill(solid, "steel2")
    m.fill(solid & (np.abs(p[..., 1]) < 0.8), "gunmetal")
    edge = solid & (q > cut - 0.24) & (np.abs(p[..., 0]) > half[0] * 0.6)
    m.fill(edge, "fire_orange")
    m.fill(edge & (q > cut - 0.1), "fire_yellow")
    return m


MAKE = [("slug", slug, 0), ("pellet", pellet, 0), ("rail", rail, 0), ("distort", distort, 4), ("spall", spall, 5),
        ("bite", bite, 6), ("dust", dust, 8), ("grav", grav, 4), ("slag", slag, 3)]


def main(only=()):
    for name, fn, n in MAKE:
        if only and name not in only:
            continue
        if n == 0:
            fn().export("vx_fx_" + name, blend=False, preview=False)
        for k in range(n):
            fn(k).export("vx_fx_%s_%d" % (name, k), blend=False, preview=False)


if __name__ == "__main__":
    main(sys.argv[1:])
