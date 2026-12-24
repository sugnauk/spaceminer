"""The big rocks worth a detour (galaxy/odd_rocks.gd): rock volumes 10 to 15,
made out of the ordinary ones in asteroids.py and written the same way.

Run from the repo root:  python3 art/voxel/pipeline/asteroids_rare.py [k ...]
then import and godot/tools/bake_volumes.gd.

  10 geode, 11 star heart, 12 swallowed ship, 13 gas, 14 storm, 15 molten

Rocks turn as they drift and are seen from above, so whatever is worth seeing
opens upwards. What glows in a colour of its own is a plain material; the ore
(vein, crystal, core) takes the colour of the rock's mineral as ever.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxlib as V  # noqa: E402
import kit_rocks as K  # noqa: E402
import asteroids as A  # noqa: E402

M = V.M
P = K.coords()


def dist(c, k=(1, 1, 1)):
    return np.sqrt(sum(((P[i] - c[i]) / k[i]) ** 2 for i in range(3)))


def opened(vol, R, c, lining, teeth, seed, long=(0.28, 0.62)):
    """A hollow with its lid gone, lined with shell and crystal teeth."""
    rng = np.random.default_rng(seed)
    q = dist(c) + 1.0 * K.fbm(P, 0.12, seed, 2)
    lid = (P[2] - c[2]) + 1.4 * K.fbm(P, 0.2, seed + 1, 2) > 1.0
    vol[lid & (dist(c) < R + 7)] = 0
    vol[lid & (vol >= 240)] = 0
    for r, mat in ((R + 2.2, lining[0]), (R + 1.0, lining[1])):
        vol[(q < r) & (vol != 0)] = M[mat]
    vol[q < R] = 0
    for i in range(teeth):
        a = K.unit(rng.normal(0, 1, 3))
        if a[2] > 0.15:
            continue
        h = K.hexprism(P, np.asarray(c) + a * (R + 0.6), -a, rng.uniform(0.7, 1.5), rng.uniform(*long) * R, root=1)
        vol[h if h.dtype == bool else h < 0] = M[lining[2 if i % 3 else 3]]
    return vol


def seams(vol, seed, w, outer, inner):
    """Light in the cracks all over the surface and some way in."""
    f = np.abs(K.fbm(P, 0.09, seed, 3))
    vol[(vol != 0) & (f < w)] = M[outer]
    vol[(vol != 0) & (f < w * 0.45)] = M[inner]


def geode():
    vol, _ = A.build(0)
    opened(vol, 11.0, (0.5, -1.0, 4.0), ("white2", "oru_plum", "oru_lilac2", "oru_lilac"), 90, 3)
    # a point of light here and there among them
    vol[(vol == M["oru_lilac"]) & (K.fbm(P, 0.5, 13, 2) > 0.25)] = M["neon_violet"]
    return vol


def star_heart():
    vol, _ = A.build(2)
    c = (0.0, -1.0, 3.0)
    opened(vol, 10.0, c, ("rock3", "rust", "ember", "corv_gold"), 26, 5)
    q = dist(c) + 0.8 * np.abs(K.fbm(P, 0.35, 9, 2))
    vol[q < 4.8] = M["neon_amber"]
    vol[(q < 4.9) & (np.abs(K.fbm(P, 0.22, 17, 2)) > 0.12)] = M["corv_gold"]
    vol[q < 4.2] = M["fire_yellow"]
    # what holds it: five bridges of stone out to the wall
    for i in range(5):
        a = i * math.tau / 5 + 0.3
        for s in np.linspace(4.2, 11.0, 26):
            vol[dist((c[0] + s * math.cos(a), c[1] + s * math.sin(a), c[2] - 1.5 - 0.14 * s)) < 0.8] = M["ember"]
    return vol


def swallowed_ship():
    """An old hull grown into the rock, its back and one side out in the open."""
    vol, _ = A.build(0)
    import scene3d as S
    ship = S.model("vx_ship_pilgrim")
    c = np.array([0.5, -0.5, 7.0])
    vol[(dist(c, (17.5, 9.5, 8)) + 0.12 * K.fbm(P, 0.15, 3, 2) < 1) & (vol != 0)] = 0
    vol[(P[2] > c[2] + 1) & (dist(c, (19, 11, 30)) < 1)] = 0
    a, k = 0.42, 108.0 / ship.shape[0]
    x, y, z = [(P[i] - c[i]) * 3 for i in range(3)]
    u = (x * math.cos(a) + y * math.sin(a)) / k + ship.shape[0] / 2
    v = (-x * math.sin(a) + y * math.cos(a)) / k + ship.shape[1] / 2
    w = (z + 13) / k
    ok = (u >= 0) & (u < ship.shape[0]) & (v >= 0) & (v < ship.shape[1]) & (w >= 0) & (w < ship.shape[2])
    got = np.zeros(vol.shape, int)
    got[ok] = ship[u[ok].astype(int), v[ok].astype(int), w[ok].astype(int)]
    got[got >= 240] = M["steel"]
    # rock grown over parts of it, rust in between
    over = (K.fbm(P, 0.11, 21, 3) > 0.3) & (P[2] < c[2] + 2.4)
    put = (got > 0) & ~over
    vol[put] = got[put]
    vol[put & (K.fbm(P, 0.3, 23, 2) > 0.42)] = M["rust"]
    vol[(got > 0) & over] = M["rock4"]
    return vol


def gas():
    vol, _ = A.build(3)
    for i, (x, y) in enumerate([(-7, -2), (4, -6), (9, 3), (-1, 6), (-12, 5), (2, 0)]):
        X, Y = int((x + 24) * 3), int((y + 24) * 3)
        col = np.nonzero(vol[X, Y])[0]
        if not len(col):
            continue
        z, r = col[-1] / 3 - 15, 2.0 + 0.6 * (i % 2)
        q = np.hypot(P[0] - x, P[1] - y)
        vol[(q < r + 1.8 - (P[2] - z) * 0.55) & (P[2] > z - 2) & (P[2] < z + 2.6)] = M["rock1"]
        vol[(q < r + 0.5) & (q > r * 0.6) & (P[2] > z + 1.6) & (P[2] < z + 2.6) & (vol != 0)] = M["green_glow_dim"]
        vol[(q < r * 0.65) & (P[2] > z - 1.0)] = 0
        vol[(q < r * 0.65) & (P[2] > z - 2.4) & (P[2] <= z - 1.0)] = M["green_glow"]
    return vol


def storm():
    vol, _ = A.build(8)
    seams(vol, 31, 0.03, "lamp_blue", "neon_cyan")
    return vol


def molten():
    vol, _ = A.build(6)
    dark = (vol != 0) & (vol < 240)
    vol[dark & (K.fbm(P, 0.12, 41, 2) > -0.1)] = M["rock3"]
    seams(vol, 44, 0.055, "fire_red", "fire_orange")
    return vol


BUILD = {10: ("geode", geode), 11: ("star heart", star_heart), 12: ("swallowed ship", swallowed_ship),
         13: ("gas", gas), 14: ("storm", storm), 15: ("molten", molten)}


def main():
    from PIL import Image
    ks = [int(a) for a in sys.argv[1:] if a.isdigit()] or list(BUILD)
    tiles = []
    for k in ks:
        kind, f = BUILD[k]
        vol = f().astype(np.uint8)
        vol[:, :, A.Z_TOP:] = 0
        vol[~K.largest_component(vol != 0)] = 0
        info = A.export(k, vol, kind)
        print("vx_rock_%02d %-15s r=%.1f voxels=%d" % (k, kind, info["radius"], (vol > 0).sum()))
        tiles.append(K.top_colours(vol))
    if "--sheet" in sys.argv:
        Image.fromarray(np.concatenate(tiles, axis=1)).save(sys.argv[sys.argv.index("--sheet") + 1])


if __name__ == "__main__":
    main()
