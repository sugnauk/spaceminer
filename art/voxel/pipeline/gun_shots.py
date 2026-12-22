"""Galaxy at Large GUN SHOTS: what the guns with abilities fire and leave
behind, drawn by godot/src/onfoot/gun_tricks.gd. The plain rounds are in
actions.py. Run from the repo root:

    python3 art/voxel/pipeline/gun_shots.py [names...]

In flight, nose along +x:  vx_act_rivet, vx_act_spine, vx_act_glob,
  vx_act_glob_red, vx_act_ember, vx_act_saw, vx_act_quarrel, vx_act_siege,
  vx_act_grub_<0|1> (it runs along the floor), vx_act_rocket, vx_act_stake,
  vx_act_charge (it sticks and blinks)
Left behind: vx_act_acid_<0..2>, vx_act_ice and vx_act_rime (round someone
frozen, or getting cold)
Over someone's head: vx_act_sign_mark, vx_act_sign_hex
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from actions import fine  # noqa: E402
from wreckage import fbm, points  # noqa: E402


def grid(m):
    return np.broadcast_arrays(*m._grid())


def rivet():
    m = fine(16, 8, 8)
    x, y, z = grid(m)
    r = np.hypot(y, z - 4)
    m.fill((r < 1.3) & (x > -7) & (x < 5), "steel")
    m.fill((r < 1.3) & (x < -3), "fire_orange")
    m.fill((r < 1.3) & (x < -5), "ember")
    m.fill((r < 2.6) & (x >= 4) & (x < 6), "bare_metal")
    m.fill((r < 1.7) & (x >= 6) & (x < 7), "bare_metal")
    return m


def spine():
    m = fine(22, 8, 8)
    x, y, z = grid(m)
    u = (x + 11) / 22.0
    r = np.hypot(y, z - 4 - 1.2 * (u - 0.5) ** 2 * 4)
    m.fill(r < 2.1 * (1 - u) ** 0.6 * np.clip(u * 6, 0, 1) + 0.35, "ivory2")
    m.fill((r < 1.2 * (1 - u) + 0.6) & (u > 0.45), "ivory")
    m.fill((r < 2.1) & (u < 0.14), "green_glow_dim")
    return m


def glob(body, core, tail):
    m = fine(24, 14, 14)
    x, y, z = grid(m)
    p = points(m)
    n = fbm(p / 3.0 + 17, 12, 2)
    head = np.sqrt((x - 4) ** 2 + y ** 2 + (z - 7) ** 2)
    m.fill((np.hypot(y, z - 7) < (x + 12) * 0.26) & (x < 4) & (n > 0.45), tail)
    m.fill(head < 4.6 + 1.6 * (n - 0.5), body)
    m.fill((np.sqrt((x - 5) ** 2 + y ** 2 + (z - 8) ** 2)) < 2.7, core)
    return m


def ember():
    m = fine(10, 10, 10)
    p = points(m) - np.array([0, 0, 5])
    n = fbm(p / 2.0 + 9, 5, 2)
    r = np.linalg.norm(p, axis=-1)
    m.fill(r < 3.0 + 2.4 * (n - 0.5), "ember")
    m.fill((r < 3.4) & (n > 0.5), "fire_orange")
    m.fill(r < 1.6, "fire_yellow")
    return m


def saw():
    """A circular saw blade lying flat, teeth raked the way it spins."""
    m = fine(28, 28, 6)
    x, y, z = grid(m)
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    tooth = ((a / (2 * np.pi) * 12 + r * 0.06) % 1.0)
    flat = np.abs(z - 3) < 1
    m.fill(flat & (r < 9.6 + 3.4 * tooth), "bare_metal")
    m.fill(flat & (r < 9.4), "steel")
    m.fill(flat & (r < 8.4) & (np.abs(((a / np.pi * 3) % 1) - 0.5) < 0.16) & (r > 5), "dark")
    m.fill((np.abs(z - 3) < 2) & (r < 3.6), "war_red2")
    m.fill((np.abs(z - 3) < 2) & (r < 1.5), "dark")
    return m


def quarrel():
    m = fine(34, 10, 10)
    x, y, z = grid(m)
    z = z - 5
    r = np.hypot(y, z)
    m.fill((r < 1.2) & (x > -15) & (x < 11), "gunmetal2")
    m.fill((r < 1.2) & (np.abs(x + 1) < 1.5), "umbra_seam")
    m.fill((r < 1.2) & (x >= 9) & (x < 11), "neon_violet")
    m.fill((r < (17 - x) * 0.5) & (x >= 10) & (x < 17), "bare_metal")
    fin = ((np.abs(y) < 0.8) | (np.abs(z) < 0.8)) & (r < np.clip((-7 - x) * 0.9, 0, 4))
    m.fill(fin & (x > -16) & (x < -7), "umbra_violet")
    return m


def siege():
    """The Goliath's shell: as long as a forearm, banded and finned."""
    m = fine(30, 14, 14)
    x, y, z = grid(m)
    z = z - 7
    r = np.hypot(y, z)
    m.fill((r < 5.0) & (x > -9) & (x < 5), "olive2")
    m.fill((r < 5.0 * np.sqrt(np.clip((14 - x) / 9.5, 0, 1))) & (x >= 5), "brass")
    m.fill((r < 5.6) & ((np.abs(x + 7) < 1) | (np.abs(x - 4) < 1)), "copper")
    m.fill((r < 5.2) & (np.abs(x + 1) < 1), "hazard")
    m.fill(((np.abs(y) < 0.9) | (np.abs(z) < 0.9)) & (r < 6.5) & (x < -8) & (x > -14), "gunmetal2")
    m.fill((r < 2.6) & (x < -8), "fire_orange")
    m.fill((r < 1.6) & (x < -8), "fire_yellow")
    return m


def grub(k):
    """What the Broodcaster lets go: a fat plated grub at a run."""
    m = fine(26, 18, 14)
    x, y, z = grid(m)
    for i in range(5):
        cx = -9 + i * 4.4
        lift = 1.2 * np.sin(i * 1.5 + k * np.pi)
        rad = (3.0, 4.0, 4.6, 4.4, 3.4)[i]
        q = np.sqrt((x - cx) ** 2 + (y * 0.95) ** 2 + (z - 5.4 - lift) ** 2)
        m.fill(q < rad, "ivory2")
        m.fill((q < rad + 0.5) & (z > 6.6 + lift), "umbra_black")
        m.fill((q < rad + 0.3) & (np.abs(x - cx) < 0.8) & (z > 4 + lift), "green_glow_dim")
        for s in (-1, 1):
            step = 1.5 * np.sin(i * 2.1 + k * np.pi)
            leg = (np.abs(x - cx - step) < 1) & (s * y > rad - 1) & (s * y < rad + 3) & (z < 3 + (rad + 3 - s * y) * 0.5)
            m.fill(leg, "umbra_black")
    for s in (-1, 1):
        m.fill((np.abs(y - s * 2) < 1) & (np.abs(z - 7) < 1) & (np.abs(x - 11.5) < 1.2), "green_glow")
        m.fill((np.abs(y - s * (3.2 - np.abs(x - 11) * 0.5)) < 0.8) & (np.abs(z - 3.5) < 0.9) & (x > 9) & (x < 13), "ivory")
    return m


def rocket():
    m = fine(26, 12, 12)
    x, y, z = grid(m)
    z = z - 6
    r = np.hypot(y, z)
    m.fill((r < 3.0) & (x > -8) & (x < 5), "ivory2")
    m.fill((r < 3.0 * np.sqrt(np.clip((12 - x) / 7.5, 0, 1))) & (x >= 5), "war_red")
    m.fill((r < 3.4) & (np.abs(x + 2) < 1.2), "war_red2")
    m.fill(((np.abs(y) < 0.9) | (np.abs(z) < 0.9)) & (r < 5.4) & (x < -5) & (x > -9), "gunmetal2")
    m.fill((r < 2.2) & (x < -8), "fire_orange")
    m.fill((r < 1.3) & (x < -7), "fire_yellow")
    return m


def stake():
    m = fine(30, 10, 10)
    x, y, z = grid(m)
    r = np.hypot(y, z - 5)
    m.fill((r < 3.0) & (x < 6), "steel")
    m.fill((r < 3.0 * (14 - x) / 8.0) & (x >= 6), "bare_metal")
    m.fill((r < 3.6) & (np.abs(x + 12) < 2), "opt_iron")
    m.fill((r < 3.3) & (np.abs(x - 1) < 1), "opt_yellow")
    return m


def charge():
    """A sticky charge: a red puck in a yellow strap, its light on top."""
    m = fine(16, 16, 12)
    x, y, z = grid(m)
    r = np.hypot(x, y)
    m.fill((r < 6.2) & (z < 6), "opt_iron2")
    m.fill((r < 5.6) & (z < 8), "war_red")
    m.fill((r < 6.4) & (np.abs(y) < 1.5) & (z < 9), "opt_yellow")
    m.fill((r < 1.8) & (z < 11), "neon_red")
    return m


def ice(full):
    """Ice up someone's legs, or right round them: leaning shards."""
    m = fine(56, 56, 72)
    x, y, z = grid(m)
    rng = np.random.default_rng(8)
    n = 15 if full else 11
    for i in range(n):
        a = 2 * np.pi * (i + 0.5 * rng.random()) / n
        d = rng.uniform(9, 15) if full else rng.uniform(8, 13)
        h = rng.uniform(24, 58) if full else rng.uniform(8, 18)
        w = rng.uniform(3.2, 5.0) if full else rng.uniform(2.2, 3.4)
        lean = rng.uniform(-0.12, 0.16)
        cx, cy = np.cos(a) * (d + z * lean), np.sin(a) * (d + z * lean)
        q = np.abs(x - cx) + np.abs(y - cy)
        s = (z < h) & (q < w * np.clip((h - z) / h * 1.7, 0, 1))
        m.fill(s, ("rock_ice", "liq_ice", "helix_white2")[i % 3])
    m.fill((np.hypot(x, y) < (20 if full else 16)) & (z < 1), "liq_ice")
    return m


def acid(k):
    """A pool of it: a ragged sheet, bright at the rim, bubbles coming up."""
    m = fine(88, 88, 6)
    x, y, z = grid(m)
    p = points(m)
    n = fbm(p * np.array([1, 1, 0]) / 9.0 + 60, 77, 3)
    r = np.hypot(x, y) / (26 + 22 * (n - 0.35))
    m.fill((z < 1) & (r < 1), "atlas_green")
    m.fill((z < 1) & (r < 0.8) & (n > 0.5), "green_glow_dim")
    m.fill((z < 2) & (r > 0.9) & (r < 1), "green_glow_dim")
    rng = np.random.default_rng(12)
    for i in range(11):
        a, d = rng.uniform(0, 2 * np.pi), rng.uniform(0, 24)
        s = (i + k) % 3
        if s < 2:
            m.fill((np.sqrt((x - d * np.cos(a)) ** 2 + (y - d * np.sin(a)) ** 2 + (z - 0.5) ** 2) < 1.6 + 1.4 * s) & (r < 1), "green_glow" if i < 3 else "green_glow_dim")
    return m


def mark():
    """A spotter's chevron, pointing down at them."""
    m = fine(16, 6, 14)
    x, y, z = grid(m)
    v = np.abs(z - 3 - np.abs(x) * 0.9)
    m.fill((np.abs(y) < 2) & (v < 2) & (np.abs(x) < 7) & (z < 13), "lamp_amber")
    m.fill((np.abs(y) < 1) & (v < 1) & (np.abs(x) < 7) & (z < 13), "fire_yellow")
    return m


def hexed():
    """A six-sided ring round a violet spark."""
    m = fine(22, 22, 12)
    x, y, z = grid(m)
    d = np.maximum(np.abs(x), np.maximum(np.abs(x * 0.5 + y * 0.866), np.abs(x * 0.5 - y * 0.866)))
    m.fill((np.abs(z - 6) < 1) & (d < 9) & (d > 7), "neon_violet")
    m.fill((np.abs(z - 6) < 1) & (d < 9) & (d > 8), "umbra_violet")
    q = np.abs(x) + np.abs(y) + np.abs(z - 6) * 0.8
    m.fill(q < 4.4, "umbra_seam")
    m.fill(q < 2.4, "neon_violet")
    return m


MODELS = {
    "vx_act_rivet": rivet, "vx_act_spine": spine, "vx_act_ember": ember, "vx_act_saw": saw,
    "vx_act_glob": lambda: glob("green_glow_dim", "green_glow", "atlas_green"),
    "vx_act_glob_red": lambda: glob("red_glow_dim", "red_glow", "war_red2"),
    "vx_act_quarrel": quarrel, "vx_act_siege": siege, "vx_act_sign_mark": mark, "vx_act_sign_hex": hexed,
    "vx_act_rocket": rocket, "vx_act_stake": stake, "vx_act_charge": charge, "vx_act_ice": lambda: ice(True), "vx_act_rime": lambda: ice(False),
}
for _k in range(2):
    MODELS["vx_act_grub_%d" % _k] = lambda k=_k: grub(k)
for _k in range(3):
    MODELS["vx_act_acid_%d" % _k] = lambda k=_k: acid(k)


def main():
    names = sys.argv[1:] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        assert m.g.any(), n
        m.export(n, blend=False, preview=False)
    print("built", len(names))


if __name__ == "__main__":
    main()
