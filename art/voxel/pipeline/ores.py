"""Loose ore (voxel): the pieces that fly off an asteroid and wait to be picked
up, drawn by godot/src/art/voxel_world.gd draw_ore. Run from the repo root:

    python3 art/voxel/pipeline/ores.py

vx_ore_<look>_<size>_<variant>, sizes 0..2, two variants each, in the ore's own
colours (materials 240, 241 and 243). The look follows the ore's category:
  spire    crystal, precious: a tall point with thinner ones fanned round it
  burst    exotic, radioactive: spikes in every direction from a dark heart
  chunk    metal, mineral: broken rock with crystals growing out of a split
  column   ice: blunt six-sided columns, frosted at the foot
  nodule   gas: a cracked shell with the glow showing through the cracks
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from spacefinds import boulder, model, rock_paint  # noqa: E402
from wreckage import fbm, spread  # noqa: E402

TAU = 2 * np.pi
GRID = [18, 23, 28]            # voxels across per size (0.75 world units each)
VEIN, BODY, CORE = 240, 241, 243


def prism(m, p, base, d, r, length, tip=0.4, root=3.0, frost=None):
    """A six-sided crystal: dim at the root, clear in the middle, bright tip."""
    d = np.array(d, float)
    d /= np.linalg.norm(d)
    u = np.cross(d, [0.3, 0.2, 1.0] if abs(d[2]) < 0.9 else [1.0, 0.2, 0.0])
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    q = p - np.array(base, float)
    h, a, b = q @ d, q @ u, q @ w
    hexa = np.maximum(np.abs(a), np.abs(a) * 0.5 + np.abs(b) * 0.866)
    s = (h > -root) & (h < length) & (hexa <= r * np.clip((length - h) / (length * tip), 0, 1) + 0.1)
    m.fill(s, BODY)
    m.fill(s & (h < length * 0.22), VEIN)
    m.fill(s & (h > length * (0.8 if tip > 0.2 else 0.9)), frost or CORE)


def build(look, size, variant):
    n = GRID[size]
    k = n / 28.0
    m, p = model(n, n, n, 0.5)
    seed = 101 + 7 * ["spire", "burst", "chunk", "column", "nodule"].index(look) + 31 * size + 977 * variant
    rng = np.random.default_rng(seed)
    turn = rng.uniform(0, TAU)

    def side(i, c, wob=0.3):
        a = turn + i * TAU / c + rng.uniform(-wob, wob)
        return np.array([np.cos(a), np.sin(a), 0.0])

    if look == "spire":
        lean = np.array([rng.uniform(-.2, .2), rng.uniform(-.2, .2), 1.0])
        c = 5 + size
        for i in range(c + 3):
            s = side(i, c + 3)
            prism(m, p, s * rng.uniform(3, 6) * k + [0, 0, 2 * k], s * rng.uniform(.7, 1.3) + [0, 0, 1], 1.3 * k, rng.uniform(5, 8) * k)
        for i in range(c):
            s = side(i, c)
            prism(m, p, s * rng.uniform(1.5, 3.2) * k + [0, 0, 2 * k], s * rng.uniform(.4, .8) + lean, rng.uniform(1.9, 2.7) * k, rng.uniform(10, 16) * k)
        prism(m, p, [0, 0, 2 * k], lean, 3.4 * k, 24 * k, 0.45)
    elif look == "burst":
        c = np.array([0, 0, n * 0.46])
        for i, d in enumerate(spread(13 + 4 * size, seed)):
            big = i % 3 == 0
            prism(m, p, c + d * 2.5 * k, d + rng.normal(0, .1, 3), (2.2 if big else 1.5) * k, (11.5 if big else rng.uniform(6, 9)) * k, 0.7)
        heart = boulder(p, c, (5.4 * k,) * 3, seed, 0.4, 9) > 0
        m.fill(heart, "rock3")
        m.fill(heart & (fbm(p / 2.4 + 20, seed, 2) > 0.55), VEIN)
    elif look == "chunk":
        c = np.array([0, 0, 8.5 * k])
        d = boulder(p, c, (12.5 * k, 10.5 * k, 8.5 * k), seed, 0.5, 11)
        rock = d > 0
        rock_paint(m, p, rock, seed, 5.0)
        q = p[..., 0] * np.cos(turn) + p[..., 1] * np.sin(turn) + (fbm(p / 6 + 20, seed + 4, 2) - .5) * 7 * k
        split = rock & (np.abs(q) < 2.6 * k) & (p[..., 2] > 8 * k)
        m.fill(rock & (np.abs(q) < 4.0 * k) & (d < .3), "rock4")
        m.fill(rock & (np.abs(q) < 1.6 * k), VEIN)
        m.carve(split)
        m.fill(rock & (fbm(p / 3 + 20, seed + 9, 2) > 0.68) & (d < .25), VEIN, only_solid=True)
        along = np.array([-np.sin(turn), np.cos(turn), 0])
        for i in range(5 + 2 * size):
            t = rng.uniform(-6.5, 6.5) * k
            s = side(i, 2, .8)
            prism(m, p, along * t + [0, 0, 8 * k], s * rng.uniform(.1, .6) + along * t * .06 + [0, 0, 1], rng.uniform(1.5, 2.4) * k, rng.uniform(8, 13) * k)
        prism(m, p, [0, 0, 8 * k], along * .2 + [0, 0, 1], 2.8 * k, 16 * k)
    elif look == "column":
        c = 5 + size
        for i in range(c):
            s = side(i, c)
            prism(m, p, s * rng.uniform(4.2, 6.4) * k + [0, 0, 1.5 * k], s * rng.uniform(.08, .3) + [0, 0, 1], rng.uniform(2.1, 3.0) * k, rng.uniform(8, 15) * k, 0.12, frost="helix_white")
        prism(m, p, [0, 0, 1.5 * k], [rng.uniform(-.1, .1), rng.uniform(-.1, .1), 1], 3.8 * k, 20 * k, 0.12, frost="helix_white")
        foot = boulder(p, (0, 0, 3 * k), (11 * k, 11 * k, 4 * k), seed, 0.6, 9) > 0
        m.fill(foot, "rock_ice", only_empty=True)
    else:
        c = np.array([0, 0, n * 0.46])
        r = np.linalg.norm((p - c) / np.array([1, 1, .92]), axis=-1)
        u = (p - c) / np.maximum(np.linalg.norm(p - c, axis=-1), 1e-3)[..., None]
        near = np.sort(np.stack([u @ f for f in spread(11, seed)], -1), -1)
        seam = (near[..., -1] - near[..., -2]) < 0.09
        out = 11.5 * k * (1 + 0.09 * (fbm(u * 2 + 20, seed, 2) - .5) * 4)
        m.fill(r < out - 2.2 * k, BODY)
        m.fill(r < out - 4.5 * k, CORE)
        shell = (r < out) & (r >= out - 2.6 * k) & ~seam
        m.fill(shell, "rock2")
        m.fill(shell & (r > out - 1.1), "rock4")
        # a plate broken away, the inside bare, and small crystals at its lip
        f = np.array([np.cos(turn) * .5, np.sin(turn) * .5, .75])
        f /= np.linalg.norm(f)
        m.carve((u @ f > 0.78) & (r > out - 3.4 * k))
        for i in range(4 + size):
            d = f + rng.normal(0, .35, 3)
            d /= np.linalg.norm(d)
            prism(m, p, c + d * 6 * k, d, 1.5 * k, rng.uniform(5, 8) * k)
    return m


def main():
    for look in ("spire", "burst", "chunk", "column", "nodule"):
        for size in range(3):
            for variant in range(2):
                m = build(look, size, variant)
                top = int(m.heights().max())
                m.g = m.g[:, :, :min(m.sz, top + 1)]          # keep one empty layer above
                m.sz = m.g.shape[2]
                name = "vx_ore_%s_%d_%d" % (look, size, variant)
                m.export(name, blend=False, preview=False)
                print(name, m.g.shape, int((m.g > 0).sum()))


if __name__ == "__main__":
    main()
