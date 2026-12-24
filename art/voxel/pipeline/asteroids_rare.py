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


def seams(vol, seed, w, outer, inner):
    """Light in the cracks all over the surface and some way in."""
    f = np.abs(K.fbm(P, 0.09, seed, 3))
    vol[(vol != 0) & (f < w)] = M[outer]
    vol[(vol != 0) & (f < w * 0.45)] = M[inner]


def plain(k, veins=1):
    """One of the ordinary shapes without its ore crystals, so that they don't
    stand in front of what this rock is about."""
    f = A.RECIPES[k]

    def quiet(P_, rng, seed):
        d, sp = f(P_, rng, seed)
        return d, dict(sp, crystals=0, pockets=0, core=0, veins=veins, craters=[], cracks=0)
    A.RECIPES[k] = quiet
    vol, _ = A.build(k)
    A.RECIPES[k] = f
    return vol


def prism(vol, base, axis, r, h, tones, tip="oru_pale"):
    """A crystal that stands up out of the floor, a tone to each of its six
    faces: seen from above that is what makes it a crystal and not a post."""
    axis = K.unit(axis)
    a0 = K.unit(np.cross(axis, [0.3, 0.7, 0.2]))
    b0 = np.cross(axis, a0)
    q = K.local(P, base)
    a, u, v = K.dot(q, axis), K.dot(q, a0), K.dot(q, b0)
    f = np.floor((np.arctan2(v, u) / (math.tau / 6)) + 0.5)
    flat = np.hypot(u, v) * np.cos(np.arctan2(v, u) - f * math.tau / 6)
    point = h - r * 2.3                                     # where it starts to narrow
    wide = np.where(a < point, r, r * np.clip((h - a) / (h - point), 0, 1))
    s = (a > -2) & (a < h) & (flat < wide)
    for i, mt in enumerate(tones):
        vol[s & (f.astype(int) % len(tones) == i)] = M[mt]
    vol[s & (a > h - r * 1.0)] = M[tip]
    vol[s & (a > point - 0.35) & (a < point) & (flat > r - 0.5)] = M[tip]      # light along the shoulder


def geode():
    """Dull stone outside; sawn open it is banded agate round a bed of tall
    violet crystals, the tallest in the middle."""
    vol = plain(0, 0)
    c, tall = (0.0, -0.5), 3.2
    rng = np.random.default_rng(12)
    q = 1.2 * np.hypot((P[0] - c[0]) / 1.12, P[1] - c[1]) + 1.3 * K.fbm(P * np.array([1, 1, 0])[:, None, None, None], 0.1, 4, 2)
    vol[(q < 15.4) & (P[2] > tall - 0.3 * np.maximum(0, 12 - q))] = 0      # the lid is off
    floor = -3.5
    for r, mat in ((15.4, "rock3"), (14.6, "white2"), (13.7, "oru_lilac2"), (13.0, "white"), (12.4, "oru_pale"), (11.7, "oru_plum"), (10.8, "oru_plum3")):
        vol[(q < r) & (vol != 0) & (P[2] > floor - 3)] = M[mat]
    vol[(q < 10.4) & (P[2] > floor + 0.035 * q ** 2)] = 0
    tones = [("oru_plum", "oru_lilac2", "oru_lilac", "oru_lilac2", "oru_plum", "oru_plum2"),
             ("oru_plum2", "oru_plum", "neon_violet", "oru_plum", "oru_plum2", "oru_plum3"),
             ("oru_lilac2", "oru_lilac", "oru_pale", "oru_lilac", "oru_lilac2", "oru_plum")]
    spots = [(0.0, 0.0)]
    for ring, n in ((3.9, 6), (7.2, 11), (9.9, 16)):
        spots += [(ring * rng.uniform(0.92, 1.08), i * math.tau / n + rng.uniform(-0.15, 0.15) + ring) for i in range(n)]
    for i, (d, a) in enumerate(spots):
        k = 1 - d / 12.5
        out = np.array([math.cos(a), math.sin(a), 0])
        base = np.array([c[0], c[1], floor + 0.03 * d ** 2]) + out * d * np.array([1.12, 1, 1]) / 1.2
        lean = out * (0.10 + 0.035 * d) * (-1 if d > 9 else 1)
        prism(vol, base, lean + [0, 0, 1], 0.7 + 1.5 * k * rng.uniform(0.75, 1.1), 3.2 + 9.5 * k * rng.uniform(0.75, 1.1), tones[i % 3])
    return vol


def star_heart():
    """A small sun in a burst shell: slabs of crust lean away from it, and the
    light runs out through the stone in cracks."""
    vol = plain(2, 0)
    c = np.array([0.0, -0.5, 3.0])
    q = np.hypot(P[0] - c[0], P[1] - c[1])
    a = np.arctan2(P[1] - c[1], P[0] - c[0])
    flat = P * np.array([1, 1, 0])[:, None, None, None]
    # the moat: burnt black at the lip, hot at the bottom
    lip = 11.5 + 1.8 * np.sin(a * 5 + 0.6) + 1.2 * K.fbm(flat, 0.2, 3, 2)
    vol[(q < lip) & (P[2] > -3.0 + 0.045 * q ** 2)] = 0
    for r, mat in ((lip + 2.2, "rock3"), (lip + 0.9, "fire_dark"), (lip - 2.6, "fire_red")):
        vol[(q < r) & (vol != 0) & (P[2] > -6)] = M[mat]
    # cracks that run from it to the edge, narrower as they go
    solid = vol != 0
    for i in range(7):
        b = i * math.tau / 7 + 0.35 + 0.25 * math.sin(i * 2.3)
        off = (q * (((a - b + math.pi) % math.tau) - math.pi)) + 2.6 * K.fbm(flat, 0.16, 40 + i, 2) * np.clip((q - 9) / 6, 0, 1)
        near = np.abs(((a - b + math.pi) % math.tau) - math.pi) < 0.6
        w = np.clip(1.15 - (q - 10) * 0.07, 0.3, 1.15)
        vol[solid & near & (q > 9) & (np.abs(off) < w + 0.55)] = M["fire_dark"]
        vol[solid & near & (q > 9) & (np.abs(off) < w)] = M["fire_red"]
        vol[solid & near & (q > 9) & (np.abs(off) < w * 0.45)] = M["fire_deep"]
    # crust thrown up round it: thick plates on edge, lit from inside
    for i in range(7):
        b = i * math.tau / 7 + 0.8 + 0.25 * math.sin(i * 2.3)
        r0 = 12.2 + 0.8 * math.cos(i * 1.7)
        n = np.array([math.cos(b), math.sin(b), 0.0])
        side = np.array([-n[1], n[0], 0.0])
        o = c + n * r0
        z = P[2] - 1.0
        t = K.dot(K.local(P, (o[0], o[1], 0)), n) - 0.42 * z
        u = K.dot(K.local(P, (o[0], o[1], 0)), side) + 0.5 * K.fbm(P, 0.3, i, 2)
        tall = 5.6 + 1.6 * math.sin(i * 2.9)
        s = (np.abs(t) < 1.15) & (np.abs(u) < 3.6 - 0.28 * z) & (z > -3) & (z < tall - 0.4 * np.abs(u))
        vol[s] = M["rock2" if i % 2 else "rock4"]
        vol[s & (t < -0.5)] = M["fire_dark"]
        vol[s & (t < -0.5) & (z < tall * 0.3)] = M["fire_red"]
    # a mound of hot stone at its foot
    foot = c[2] - 0.6 - 0.95 * np.maximum(0, q - 5.6) + 1.0 * K.fbm(flat, 0.35, 77, 2)
    mound = (q < 9.4) & (P[2] < foot) & (P[2] > -4)
    vol[mound] = M["fire_red"]
    vol[mound & (K.fbm(flat, 0.3, 78, 2) > 0.08)] = M["fire_dark"]
    vol[mound & (q < 6.9)] = M["fire_deep"]
    # the heart: grains of light like the face of a sun, and eight short rays
    d3 = dist(c)
    ball = d3 < 6.6
    grain = K.fbm(P, 0.36, 9, 2)
    vol[ball] = M["fire_deep"]
    vol[ball & (np.abs(grain) > 0.05)] = M["fire_orange"]
    vol[ball & (np.abs(grain) > 0.13)] = M["corv_gold"]
    vol[ball & (np.abs(grain) > 0.24)] = M["fire_yellow"]
    vol[d3 < 5.5] = M["fire_yellow"]
    # what is left of its shell: two broken hoops of black stone round it
    for tilt, turn_ in ((0.5, 0.4), (-0.35, 2.2)):
        h = P[2] - c[2] - tilt * ((P[0] - c[0]) * math.cos(turn_) + (P[1] - c[1]) * math.sin(turn_))
        hoop = (np.abs(d3 - 8.3) < 0.75) & (np.abs(h) < 0.85) & (np.sin(a * 2 + turn_ * 3) > -0.55)
        vol[hoop] = M["rock3"]
        vol[hoop & (d3 < 7.9)] = M["fire_red"]
    return vol


def swallowed_ship():
    """An old freighter the rock closed round: the nose stands out of one side,
    the engines out of the other, and arms of stone hold her by the waist."""
    vol = plain(3, 0)
    yaw, pitch = 0.5, 0.0
    R = K.rot_matrix(yaw, -pitch, 0.10)
    q = K.local(P, (-1.0, -0.5, 5.6), R) * 1.14
    x, y, z = q
    out = np.zeros(vol.shape, np.uint8)

    def put(s, mat):
        out[s] = M[mat]

    def rbox(cx, cy, cz, hx, hy, hz, r=0.8):
        e = [np.abs(x - cx) - hx + r, np.abs(y - cy) - hy + r, np.abs(z - cz) - hz + r]
        return np.sqrt(sum(np.maximum(k, 0) ** 2 for k in e)) + np.minimum(np.maximum(np.maximum(e[0], e[1]), e[2]), 0) < r
    # hull: a long body that tapers to a blunt nose
    half = np.interp(x, [-17, -14, 6, 15, 21.5], [4.6, 5.4, 5.4, 4.2, 1.9])
    hull = (np.abs(x - 2) < 19.6) & ((np.abs(y) / half) ** 3 + (np.abs(z) / (half * 0.72)) ** 3 < 1)
    put(hull, "white2")
    top = z > 0.6
    put(hull & (np.abs(np.mod(x + 40, 5.2) - 2.6) > 2.38), "steel2")            # plate seams
    put(hull & top & (np.abs(np.abs(y) - 2.6) < 0.2), "steel2")
    put(hull & (np.abs(x - 9.5) < 1.5), "orange")                                # her stripes
    put(hull & (np.abs(x - 12.4) < 0.5), "orange")
    put(hull & (np.abs(z + 0.4) < 0.5) & (x < 8), "orange2")
    # cockpit
    cab = ((x - 14.5) / 4.0) ** 2 + (y / 2.5) ** 2 + ((z - 2.0) / 2.3) ** 2 < 1
    put(cab, "helix_cyan")
    put(cab & (np.abs(np.mod(x + 40, 2.6) - 1.3) > 1.05), "gunmetal")
    put(cab & (np.abs(y) < 0.25), "gunmetal")
    # cargo spine: three holds, one torn open on its crates
    for i, cx in enumerate((-10.0, -3.6, 2.8)):
        put(rbox(cx, 0, 4.0, 2.7, 3.4, 1.8), "blue2" if i != 1 else "gunmetal2")
        if i != 1:
            put(rbox(cx, 0, 5.6, 2.1, 2.7, 0.5, 0.3), "blue")
            put(rbox(cx, 0, 6.0, 0.4, 2.7, 0.4, 0.2), "steel")
        else:
            out[rbox(cx, 0, 5.4, 2.0, 2.7, 1.5, 0.3)] = 0
            put(rbox(cx - 0.7, 1.1, 4.6, 0.9, 1.0, 0.9, 0.2), "opt_yellow2")
            put(rbox(cx + 0.8, -0.9, 4.5, 0.9, 1.2, 0.8, 0.2), "helix_glow")
    # engines on short wings
    for sy in (-1, 1):
        put(rbox(-9, sy * 6.0, -0.3, 4.4, 3.2, 0.7), "steel2")
        r = np.hypot(y - sy * 8.8, z - 0.2)
        put((r < 2.7) & (x > -17.5) & (x < -4), "white2")
        put((r < 2.75) & (np.abs(x + 7) < 0.9), "orange")
        put((r < 2.9) & (x > -19.5) & (x < -16.5), "gunmetal")
        out[(r < 2.0) & (x > -20) & (x < -17.6)] = 0
        put((r < 2.0) & (x > -18.0) & (x < -17.2), "ember")
        put((r < 1.7) & (x >= -4.2) & (x < -2.8), "gunmetal")
    put(rbox(-15, 0, 5.4, 2.4, 0.45, 3.0, 0.3), "orange2")                       # tail fin
    # years: rust from the seams, scorched where she struck
    n = K.fbm(P, 0.24, 23, 3)
    own = out != 0
    put(own & np.isin(out, [M["white2"], M["blue2"], M["steel2"]]) & (n > 0.4), "rust")
    put(own & np.isin(out, [M["white2"], M["orange"]]) & (n < -0.52), "gunmetal2")
    for lx, ly in ((18.5, 0.0), (7.0, 4.6), (7.0, -4.6)):                         # lamps still burning
        put((np.sqrt((x - lx) ** 2 + (y - ly) ** 2) < 0.75) & own & (z > 0), "lamp_amber" if ly else "helix_glow")
    # a bed for her, broken wider than she is
    gap = (np.abs(x - 1) < 23) & (np.abs(y) < np.where(x < -2, 13.0, 8.2) + 1.6 * K.fbm(P, 0.16, 5, 2)) & (z > -1.6 + 0.02 * y ** 2)
    vol[gap] = 0
    near = K.dilate(gap, 1) & (vol != 0)
    vol[near & (K.fbm(P, 0.3, 6, 2) > -0.1)] = M["rock3"]
    vol[own & (vol == 0)] = out[own & (vol == 0)]
    # stone grown up her sides, and under all of her: nothing hangs in the air
    foot = own.any(axis=2)
    for _ in range(3):
        foot = K.dilate(foot[:, :, None], 3)[:, :, 0]
    collar = foot[:, :, None] & (vol == 0) & (z < -0.2 + 1.3 * K.fbm(P, 0.2, 8, 2)) & (P[2] > -6)
    vol[collar] = M["rock4"]
    vol[collar & (K.fbm(P, 0.22, 9, 2) > 0.05)] = M["rock1"]
    under = (np.cumsum(own[:, :, ::-1], axis=2)[:, :, ::-1] > 0) & (vol == 0) & (P[2] > -6)
    vol[under] = M["rock3"]
    # the arms of stone: two bands over her waist and one over a wing
    for cx, w, h in ((6.4, 1.1, 5.0),):
        wob = cx + 1.6 * K.fbm(P, 0.12, int(cx * 10) + 90, 2) + 0.18 * y
        arch = h - 0.045 * y ** 2 + 0.9 * K.fbm(P, 0.25, 71, 2)
        s = (np.abs(x - wob) < w + 0.05 * np.abs(y)) & (np.abs(y) < 14) & (z < arch) & (z > -5) & (z > arch - 3.4 - 0.3 * np.abs(y))
        s &= ~((np.abs(y) < 2.2) & (np.abs(x - wob) > w * 0.75))
        vol[s] = M["rock4"]
        vol[s & (K.fbm(P, 0.2, 72, 2) > 0.12)] = M["rock1"]
        vol[s & (z < arch - 1.6)] = M["rock2"]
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
