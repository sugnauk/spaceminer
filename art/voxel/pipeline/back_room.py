"""The back rooms of the criminal bases (godot/src/stations/lair_deck.gd): where
what you sold gets used. Fine voxels, two to a block. South (-y) faces you.

    python3 art/voxel/pipeline/back_room.py [couch ...]

  vx_ld_couch        a long sofa burst at the seams and taped up again
  vx_ld_stack_0, _1  speakers strapped in a tower; _1 with the cones out
  vx_ld_strips       a doorway hung with strips of old cold-store plastic
  vx_ld_mattress     on the floor, with a blanket kicked off it
  vx_ld_litter       a cable drum for a table, and what is left on it
  vx_ld_fire         an oil drum with a fire in it
  vx_ld_redtube      a red strip light on its bracket, wired by hand
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from spacefinds import model, rbox, rod  # noqa: E402
from wreckage import fbm  # noqa: E402


def grid(sx, sy, sz, k=1.0):
    """k shrinks what is drawn in it."""
    m, p = model(*(2 * round(n * k / 2) for n in (sx, sy, sz)), 0.5)
    p = p / k
    return m, p, p[..., 0], p[..., 1], p[..., 2]


def couch():
    m, p, X, Y, Z = grid(132, 46, 34)
    n = fbm(p / 5.0, 7, 2)
    hide = lambda s: (m.fill(s, "red_dark"), m.fill(s & (n > 0.6), "umbra_black2"))
    m.fill(rbox(p, (0, 2, 4), (62, 17, 3.2), 1.0), "opt_iron2")
    hide(rbox(p, (0, 15, 17), (62, 5.5, 13), 4.5))                 # back
    for s in (-1, 1):
        hide(rbox(p, (s * 59, 1, 13), (5.5, 19, 9.5), 4.0))        # arms
    for i, c in enumerate((-35, 0, 35)):                            # three seats, the middle one sunk
        top = 13.0 - (1.6 if i == 1 else 0.0)
        dip = 1.4 * np.exp(-(((X - c) / 9) ** 2 + ((Y + 4) / 8) ** 2))
        hide(rbox(p + np.stack([X * 0, X * 0, dip], -1), (c, -4, top - 3.0), (16.6, 14, 3.8), 2.4))
        b = rbox(p, (c + (1.5 if i == 2 else 0), 9.5, 20.5), (15.6, 3.6, 8.0), 3.2)
        hide(b)
        for bx in (-7, 7):
            m.fill((np.hypot(X - c - bx, Z - 21) < 1.0) & (Y < 7.0) & (Y > 4.5), "umbra_black2")
    skin = m.g != 0
    m.fill(skin & (np.abs(X - 31 - 0.35 * Y) < 2.2) & (Y < 7) & (Z > 9), "steel")              # tape
    m.fill(skin & (np.abs(X + 48 + 0.2 * Y) < 1.6) & (Y < 7) & (Z > 9), "steel")
    m.fill(skin & (np.hypot(X + 22, (Y + 10) * 1.3) < 4.0 + 2.0 * n) & (Z > 11.5), "atlas_cream")  # stuffing
    return m


def stack(out):
    m, p, X, Y, Z = grid(48, 40, 92)
    for i, (z, h, w) in enumerate(((15, 14.5, 21), (45, 14.5, 21), (71, 10.5, 18))):
        ox = (0, 1.5, -1.5)[i]
        q = p - np.array((ox, 0, 0))
        m.fill(rbox(q, (0, 2, z), (w, 15, h), 1.6), "umbra_black2")
        m.fill(rbox(q, (0, -12.6, z), (w - 2, 0.9, h - 2), 0.6), "gunmetal2")
        for cx, r in (((0, 11.5),) if i < 2 else ((-8.5, 6.5), (8.5, 6.5))):
            d = np.hypot(X - ox - cx, Z - z)
            dep = -11.6 + (0 if out else 1.8) + np.clip(d - r * 0.34, 0, 9) * -0.18
            m.g[(d < r) & (Y < dep) & (Y > -17)] = 0
            m.fill((d < r) & (Y >= dep) & (Y < dep + 1.8), "dark")
            m.fill((d < r * 0.36) & (Y >= dep - 1.4) & (Y < dep + 1), "steel")
            m.fill((np.abs(d - r) < 0.8) & (Y > -14.8) & (Y < -12.5), "steel")
    for z in (29.6, 60):                                            # straps, and the lamp someone left on it
        m.fill((m.g != 0) & (np.abs(Z - z - 0.12 * X) < 1.1), "rust_streak")
    m.fill(rbox(p, (9, -13.4, 78.6), (1.2, 0.9, 1.2), 0.4), "neon_red")
    m.fill(rod(p, (12, 2, 82), (17, 6, 82), 1.6), "opt_iron2")
    return m


def strips():
    m, p, X, Y, Z = grid(30, 104, 76)                               # hangs across a door in the west-east wall
    for s in (-1, 1):
        m.fill(rbox(p, (0, s * 49, 36), (3.4, 2.4, 36), 0.6), "opt_iron2")
    m.fill(rod(p, (0, -49, 71), (0, 49, 71), 1.8), "steel")
    for i in range(11):
        y = -42 + i * 8.4
        if i in (5, 6):                                             # tied back where people come through
            y += (-3 if i == 5 else 3)
        lean = 2.2 * math.sin(i * 2.1) * (1 - Z / 70)
        s = (np.abs(Y - y - lean * 0.8) < 3.3) & (np.abs(X - lean) < 0.7) & (Z > 4 + 3 * (i % 3)) & (Z < 71)
        m.fill(s, "red_dark" if i % 4 == 1 else "neon_red" if i in (3, 8) else "war_red")
    return m


def mattress():
    m, p, X, Y, Z = grid(92, 48, 18, 0.86)
    n = fbm(p / 6.0, 3, 2)
    s = rbox(p, (0, 0, 5), (43, 20, 4.6), 3.0)
    m.fill(s, "atlas_cream")
    m.fill(s & (np.floor((X + 100) / 5) % 2 == 0), "steel")
    m.fill(s & (np.hypot((X - 8) / 13, (Y + 3) / 8) + n * 0.7 < 1.0), "rust_streak")
    m.fill(rbox(p, (-33, 2, 11), (8, 13, 3.2), 3.0), "helix_white2")
    w = 10.4 + 1.6 * np.sin(X / 3.4 + Y / 7) + 1.2 * n
    m.fill((X > 14) & (X < 44 - 3 * n) & (np.abs(Y + 3) < 21 - 2 * n) & (Z < w) & (Z > w - 2.2), "umbra_black2")
    return m


def litter():
    m, p, X, Y, Z = grid(56, 56, 30, 0.76)
    d = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    for z in (3, 17):
        m.fill((d < 24) & (np.abs(Z - z) < 1.9), "rust_streak")
        m.fill((d < 24) & (np.abs(Z - z) < 1.9) & (np.floor((X + 60) / 6) % 2 == 0) & (np.abs(((X + 60) % 6) - 0.5) < 0.5), "dark")
    m.fill((d < 11) & (Z > 4) & (Z < 16), "dark")
    m.fill((np.abs(d - 23) < 1.2) & (np.abs(Z - 17) < 2.1), "opt_iron2")
    t = 18.8
    m.fill((np.hypot(X + 11, Y + 8) < 4.6) & (Z > t) & (Z < t + 2.2), "steel")                  # ash
    m.fill((np.hypot(X + 11, Y + 8) < 3.5) & (Z > t + 1) & (Z < t + 2.4), "umbra_black2")
    for i, (x, y) in enumerate(((3, -14), (7, -11), (13, -5))):                                  # spent injectors
        k = 0.7 + i * 1.3
        m.fill(rod(p, (x, y, t + 1), (x + 5 * math.cos(k), y + 5 * math.sin(k), t + 1), 0.9), "helix_white2")
        m.fill(rod(p, (x, y, t + 1), (x + 1.4 * math.cos(k), y + 1.4 * math.sin(k), t + 1), 1.0), "orange")
    m.fill((np.hypot(X - 12, Y - 9) < 2.2) & (Z > t) & (Z < t + 6), "leaf3")
    m.fill((np.hypot(X - 12, Y - 9) < 0.9) & (Z >= t + 6) & (Z < t + 8), "steel")
    m.fill(rbox(p, (-6, 8, t + 1), (6.5, 4, 1), 0.4), "dark")                                    # a mirror, and lines on it
    for j in range(3):
        m.fill((np.abs(X + 9 - 3 * j) < 0.5) & (np.abs(Y - 8) < 2.6) & (np.abs(Z - t - 2.0) < 0.5), "white")
    return m


def redtube():
    m, p, X, Y, Z = grid(76, 12, 72)
    for s in (-1, 1):
        m.fill(rbox(p, (s * 33, 1, 64), (3, 3, 3), 0.6), "opt_iron2")
    m.fill(rod(p, (-31, -1, 64), (31, -1, 64), 1.7), "neon_red")
    x = -33 + 3 * np.sin(Z / 9.0)
    m.fill((np.hypot(X - x, Y - 3) < 0.9) & (Z < 62), "dark")
    return m


def fire():
    """An oil drum somebody burns what is left of ships in."""
    m, p, X, Y, Z = grid(30, 30, 54)
    n = fbm(p / 4.0, 3, 2)
    r = np.hypot(X, Y)
    drum = (r < 11.5) & (Z < 27)
    m.fill(drum, "opt_iron2")
    m.fill(drum & (n > 0.5), "rust")
    m.fill(drum & (Z > 19) & (n > 0.42), "umbra_black2")
    for z in (0.8, 9, 18, 26):
        m.fill((r < 12.5) & (np.abs(Z - z) < 1.0), "rust")
    a = np.arctan2(Y, X)
    m.carve(drum & (r > 9) & (np.abs(Z - 5) < 1.6) & (np.sin(a * 5) > 0.55))
    m.fill((r < 9) & (Z > 2) & (Z < 24), "fire_orange")
    m.carve((r < 9.8) & (Z > 24.5))
    for i, (x, y, h, w) in enumerate([(-3, 1, 21, 4.5), (3, -2, 26, 4.8), (1, 4, 17, 4), (-5, -4, 13, 3.4), (6, 3, 13, 3.2)]):
        u = np.clip((Z - 23) / h, 0, 1)
        d = np.hypot(X - x - 2.2 * np.sin(u * 5 + i), Y - y)
        s = (Z > 23) & (u < 1) & (d < w * (1 - u) ** 0.7 + 0.3)
        m.fill(s, "fire_orange")
        m.fill(s & (d < w * 0.5 * (1 - u)), "fire_white")
    m.fill(rod(p, (-6, -7, 20), (-11, -10, 33), 1.3), "opt_iron")
    return m


import voxlib as V  # noqa: E402

M = V.M
PIECES = {"couch": couch, "stack_0": lambda: stack(False), "stack_1": lambda: stack(True), "strips": strips, "mattress": mattress, "litter": litter, "redtube": redtube, "fire": fire}


def main():
    want = sys.argv[1:]
    for k, fn in PIECES.items():
        if want and k not in want:
            continue
        m = fn()
        m.g[..., -1] = 0
        m.export("vx_ld_" + k, blend=False, preview=False)
        print(k, m.g.shape, int((m.g != 0).sum()))


if __name__ == "__main__":
    main()
