"""Beltbreaker voxel moons (v0.29 planet landings): small airless bodies seen
in space, drawn by the same voxel shader as ships, stations and asteroids.

Run from the repo root:  python3 art/voxel/pipeline/moons.py

A moon is too big for a volume atlas (one slice per voxel layer), so it is
exported as a *column map*, the convex-rock layout the shader already reads
(godot/shaders/voxel.gdshader): one texel per voxel column,
  R = top height (voxels), G = top material, B = baked AO,
  A = 255 - column bottom (A >= 128 means the column exists).
A sphere is convex, so top + bottom per column describes it exactly: the
camera ray sees the cratered top, the voxel terraces of the limb and the
strata of the side faces (rock materials), lit by the game's sun.

Writes godot/assets/voxel/vx_moon_<name>.png + .json and a quick top-down
preview in art/voxel/previews/vx_moon_<name>.png.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxlib as V  # noqa: E402

M = V.M

# body measures (voxels)
R0 = 78.0           # radius
FLAT = 0.42         # dome height / radius
BASE = 2.0          # rim height (voxels)
PAD = 1


def vnoise3(p, freq, seed):
    """Smooth value noise on unit-sphere points p (3, ...) -> (...)."""
    rng = np.random.default_rng(seed)
    n = 64
    lat = rng.random((n, n, n)).astype(np.float32)
    q = p * freq + 32.0
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[0] if dx else 1 - f[0]) * (f[1] if dy else 1 - f[1]) * (f[2] if dz else 1 - f[2])
                out = out + w * lat[(i[0] + dx) % n, (i[1] + dy) % n, (i[2] + dz) % n]
    return out


def fbm3(p, freq, seed, octaves=4):
    tot, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise3(p, freq * (2 ** o), seed + o * 17)
        norm += amp
        amp *= 0.5
    return tot / norm


def build(name, seed, craters=34, maria=0.42, fine=1):
    """fine: columns to a voxel. The moon keeps its size, its craters and its
    rays; between them come smaller craters and stones."""
    R = R0 * fine
    rng = np.random.default_rng(seed)
    D = int(R * 2) + 2
    c = (np.arange(D) + 0.5 - D / 2.0).astype(np.float32)
    X, Y = np.meshgrid(c, c, indexing="xy")          # X right, Y down the image
    r2 = X * X + Y * Y
    inside = r2 < R * R
    hh = np.sqrt(np.clip(R * R - r2, 0, None))
    # unit surface point of each column's top (z toward the camera)
    P = np.stack([X / R, Y / R, hh / R])
    rel = np.zeros_like(X)
    mat = np.full(X.shape, M["rock1"], np.uint8)
    # broad relief and the dark maria (old lava plains, smooth and low)
    broad = fbm3(P, 1.6, seed, 4)
    mare = broad < maria
    rel += (broad - 0.5) * 7.0 * fine
    rel += (fbm3(P, 9.0, seed + 5, 3 if fine == 1 else 5) - 0.5) * 2.2 * fine
    rel[mare] -= 1.5 * fine
    mat[mare] = M["rock3"]
    high = (~mare) & (fbm3(P, 4.0, seed + 9, 3) > 0.55)
    mat[high] = M["rock4"]
    # craters: bowls with raised rims, measured along the surface
    fresh = []
    for k in range(craters):
        v = rng.normal(0, 1, 3)
        v[2] = abs(v[2]) * 1.4 + 0.15                # most on the visible face
        v /= np.linalg.norm(v)
        rc = float(rng.choice([4.5, 6, 7.5, 9, 12, 16, 22], p=[.22, .22, .18, .14, .12, .08, .04])) * fine
        dep = rc * rng.uniform(0.28, 0.42)
        dot = np.clip(P[0] * v[0] + P[1] * v[1] + P[2] * v[2], -1, 1)
        d = np.arccos(dot) * R                       # arc distance (voxels)
        bowl = d < rc
        rel[bowl] -= dep * (1.0 - (d[bowl] / rc) ** 2)
        rim = np.exp(-((d - rc) / (0.32 * rc)) ** 2) * dep * 0.55
        rel += rim
        floor = d < rc * 0.62
        mat[floor & inside] = M["rock2"]
        if 7 <= rc / fine <= 12 and len(fresh) < 2 and v[2] > 0.4:
            fresh.append((v, rc))
        if rc >= 12 * fine:
            # central peak
            pk = d < rc * 0.16
            rel[pk] += dep * 0.55 * (1.0 - d[pk] / (rc * 0.16))
    # young craters: bright ejecta and rays (white regolith)
    for v, rc in fresh[:3]:
        dot = np.clip(P[0] * v[0] + P[1] * v[1] + P[2] * v[2], -1, 1)
        d = np.arccos(dot) * R
        # direction round the crater for the rays
        t1 = np.cross(v, [0.0, 0.0, 1.0] if abs(v[2]) < 0.9 else [1.0, 0.0, 0.0])
        t1 /= np.linalg.norm(t1)
        t2 = np.cross(v, t1)
        ang = np.arctan2(P[0] * t2[0] + P[1] * t2[1] + P[2] * t2[2], P[0] * t1[0] + P[1] * t1[1] + P[2] * t1[2])
        rays = np.zeros_like(d)
        for _r in range(int(rng.integers(7, 12))):
            a0 = rng.uniform(-math.pi, math.pi)
            da = np.angle(np.exp(1j * (ang - a0)))
            reach = rc * rng.uniform(2.0, 4.5)
            wid = rng.uniform(0.05, 0.11)
            rays = np.maximum(rays, np.exp(-(da / wid) ** 2) * np.clip(1.0 - (d - rc) / reach, 0, 1))
        blanket = (d > rc * 0.9) & (d < rc * (1.45 + 0.25 * fbm3(P, 14.0, 77, 2)))
        bright = (blanket | ((rays > 0.45) & (d > rc))) & inside
        mat[bright] = M["white2"]
    if fine > 1:
        # what the coarse columns had no room for: terraces down the big
        # craters' walls, a swarm of small craters, stones thrown out of them
        small = np.random.default_rng(seed + 50)
        for k in range(230):
            v = small.normal(0, 1, 3)
            v[2] = abs(v[2]) + 0.1
            v /= np.linalg.norm(v)
            rc = fine * float(small.choice([1.3, 1.8, 2.4, 3.2], p=[.4, .3, .2, .1]))
            d = np.arccos(np.clip(P[0] * v[0] + P[1] * v[1] + P[2] * v[2], -1, 1)) * R
            bowl = d < rc
            dep = rc * 0.32
            rel[bowl] -= dep * (1.0 - (d[bowl] / rc) ** 2)
            rel += np.exp(-((d - rc) / (0.32 * rc)) ** 2) * dep * 0.5
            mat[(d < rc * 0.6) & (mat != M["white2"])] = M["rock2"]
        stones = (fbm3(P, 60.0, seed + 60, 2) > 0.74) & ~mare
        rel[stones] += 1.0
        mat[stones & (mat == M["rock1"])] = M["rock4"]
    # only the upper hemisphere, flattened: seen from the tilted camera the
    # moon then shows lit, bevelled tops instead of tall shadowed sides (and
    # its rays stay well inside the shader's march)
    top = np.where(inside, np.round(BASE * fine + hh * FLAT + rel * 0.8), 0).clip(1, 250).astype(np.int32)
    bot = np.zeros_like(top)
    top = np.maximum(top, bot + 1)
    # AO: concave spots (crater floors, rim feet) darker, the limb a little too
    k = 5 if fine == 1 else 7
    hp = np.pad(top.astype(np.float32), k, mode="edge")
    blur = np.zeros_like(top, np.float32)
    for dx in range(-k, k + 1):
        for dy in range(-k, k + 1):
            blur += hp[k + dy:k + dy + D, k + dx:k + dx + D]
    blur /= (2 * k + 1) ** 2
    ao = np.clip(0.86 + (top - blur) * 0.05 / (1 if fine == 1 else fine ** 0.5), 0.35, 1.0)
    ao *= np.where(inside, 0.75 + 0.25 * (hh / R) ** 0.5, 1.0)
    img = np.zeros((D + 2 * PAD, D + 2 * PAD, 4), np.uint8)
    body = np.stack([top, mat, (ao * 255).astype(np.int32), np.where(inside, 255 - bot, 0)], axis=-1)
    img[PAD:PAD + D, PAD:PAD + D] = np.clip(body, 0, 255).astype(np.uint8)
    depth = int(top.max()) + 1
    return img, depth, D


def export(name, seed, fine=1, **kw):
    from PIL import Image
    img, depth, D = build(name, seed, fine=fine, **kw)
    os.makedirs(V.OUT, exist_ok=True)
    full = "vx_moon_" + name
    Image.fromarray(img, "RGBA").save(os.path.join(V.OUT, full + ".png"))
    man = {"name": full, "voxel": V.VOXEL, "w": int(img.shape[1]), "h": int(img.shape[0]),
           "pad": PAD, "depth": depth, "anchors": {}, "parts": {},
           "radius": R0 * V.VOXEL, "kind": "moon"}
    if fine > 1:
        man["fine"] = round(1.0 / fine, 5)
    with open(os.path.join(V.OUT, full + ".json"), "w") as f:
        json.dump(man, f, indent=1)
    # quick top-down preview: palette colour shaded by height
    pal = np.zeros((256, 3), np.float32)
    for i, (_n, col, _e, _m) in enumerate(V.MATERIALS):
        pal[i] = V.hex_rgb(col)
    a = img[:, :, 3] > 127
    shade = (0.55 + 0.45 * (img[:, :, 0] / max(1, depth))) * (img[:, :, 2] / 255.0)
    rgb = pal[img[:, :, 1]] * shade[:, :, None]
    rgb[~a] = 12
    os.makedirs(V.PREVIEW, exist_ok=True)
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).resize((D * 3 // fine, D * 3 // fine), Image.NEAREST).save(
        os.path.join(V.PREVIEW, full + ".png"))
    print("%s %dx%d depth %d" % (full, img.shape[1], img.shape[0], depth))


def column_map(top, bot, mat, inside):
    """Column-map image from top/bottom heights and top materials (PAD all round)."""
    h, w = top.shape
    k = 2
    hp = np.pad(top.astype(np.float32), k, mode="edge")
    blur = np.zeros_like(top, np.float32)
    for dx in range(-k, k + 1):
        for dy in range(-k, k + 1):
            blur += hp[k + dy:k + dy + h, k + dx:k + dx + w]
    blur /= (2 * k + 1) ** 2
    ao = np.clip(0.88 + (top - blur) * 0.06, 0.4, 1.0)
    img = np.zeros((h + 2 * PAD, w + 2 * PAD, 4), np.uint8)
    body = np.stack([np.where(inside, top, 0), mat, (ao * 255).astype(np.int32), np.where(inside, 255 - bot, 0)], axis=-1)
    img[PAD:PAD + h, PAD:PAD + w] = np.clip(body, 0, 255).astype(np.uint8)
    return img


def write_small(name, img, depth, kind):
    from PIL import Image
    Image.fromarray(img, "RGBA").save(os.path.join(V.OUT, name + ".png"))
    man = {"name": name, "voxel": V.VOXEL, "w": int(img.shape[1]), "h": int(img.shape[0]),
           "pad": PAD, "depth": int(depth), "anchors": {}, "parts": {}, "kind": kind}
    with open(os.path.join(V.OUT, name + ".json"), "w") as f:
        json.dump(man, f, indent=1)
    print("%s %dx%d depth %d" % (name, img.shape[1], img.shape[0], depth))


def boulder(k):
    """Ground boulders for the landing views: convex rocks with strata sides."""
    rng = np.random.default_rng(900 + k)
    rx, ry, rz = [(14, 10, 9), (11, 11, 11), (16, 8, 7)][k % 3]
    W, H = int(rx * 2 + 4), int(ry * 2 + 4)
    X, Y = np.meshgrid(np.arange(W) + 0.5 - W / 2, np.arange(H) + 0.5 - H / 2, indexing="xy")
    P = np.stack([X / rx, Y / ry, np.zeros_like(X)])
    lump = 1.0 + (vnoise3(P * 1.0 + k, 2.2, 31 + k) - 0.5) * 0.5
    d2 = (X / (rx * lump)) ** 2 + (Y / (ry * lump)) ** 2
    inside = d2 < 1.0
    hh = np.sqrt(np.clip(1.0 - d2, 0, None))
    top = np.round(2 + rz * hh * (0.75 + 0.5 * vnoise3(P, 4.0, 47 + k))).astype(np.int32)
    # facets: quantise a little so it reads as broken rock, not a blob
    top = (top // 2) * 2 + 1
    bot = np.zeros_like(top)
    mat = np.where(vnoise3(P, 3.0, 5 + k) > 0.5, M["rock4"], M["rock1"]).astype(np.uint8)
    mat[top < 4] = M["rock2"]
    return column_map(top, bot, mat, inside), int(top.max()) + 1


def tree(k):
    """Terra's trees for the landing views: a lit canopy over a short trunk."""
    rng = np.random.default_rng(700 + k)
    R = 11 if k == 0 else 8
    W = R * 2 + 4
    X, Y = np.meshgrid(np.arange(W) + 0.5 - W / 2, np.arange(W) + 0.5 - W / 2, indexing="xy")
    r = np.sqrt(X * X + Y * Y)
    P = np.stack([X / R, Y / R, np.zeros_like(X)])
    edge = R * (0.82 + 0.3 * vnoise3(P, 3.0, 11 + k))
    inside = r < edge
    trunk = r < 1.6
    if k == 0:     # round broadleaf
        crown = np.sqrt(np.clip(1.0 - (r / edge) ** 2, 0, None))
        top = np.round(14 + 10 * crown + 2.0 * vnoise3(P, 6.0, 3 + k)).astype(np.int32)
        bot = np.round(9 + 3 * (r / edge)).astype(np.int32)
    else:          # conifer
        top = np.round(30 * (1.0 - r / edge) + 6 + 1.5 * vnoise3(P, 7.0, 3 + k)).astype(np.int32)
        bot = np.round(5 + 2 * (r / edge)).astype(np.int32)
    bot = np.where(trunk, 0, bot)
    top = np.maximum(top, bot + 2)
    leaf = vnoise3(P * 1.0, 5.0, 19 + k)
    mat = np.where(leaf > 0.55, M["atlas_green"], np.where(leaf > 0.35, M["banner"], M["atlas_green2"])).astype(np.uint8)
    return column_map(top, bot, mat, inside), int(top.max()) + 1


def main():
    # Selka, Terra's moon (phase 1 of planet landings)
    export("selka", 4101, fine=2, craters=38, maria=0.44)
    # ground scatter for the descent's final approach (src/planets/descent.gd)
    for k in range(3):
        img, d = boulder(k)
        write_small("vx_boulder_%d" % k, img, d, "boulder")
    for k in range(2):
        img, d = tree(k)
        write_small("vx_tree_%d" % k, img, d, "tree")


if __name__ == "__main__":
    main()
