"""Galaxy at Large: Barrow Hill, the village on a Hillback, the side story
"Higher Ground" (planets/giants/hill_walk.gd).

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/hill_village.py [piece ...]

| Model | What |
|---|---|
| vx_hv_horn | a herding horn on a post, blue cloth on it |
| vx_hv_horn_long | the long one out on the trail: twice the length, on trestles |
| vx_hv_fence, _x | a post of the stock fence with its insulators and a lamp; trodden flat |
| vx_hv_wire | one span of its three wires, 48 units long |
| vx_hv_switch, _x | the fence's switch box, live; switched off |
| vx_hv_ladder | a rope ladder, hung from the edge of the hill |
| vx_hv_peg | a survey peg with a brass plate |

x = east, +y = north, z = up.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402

M = V.M
BONE, BONE2 = "ivory", "ivory2"


def curve(m, pts, rs, mat, n=36):
    """A bent tube through pts, its thickness running through rs."""
    pts = np.asarray(pts, float)
    k = np.linspace(0, len(pts) - 1, n)
    at = np.stack([np.interp(k, range(len(pts)), pts[:, i]) for i in range(3)], 1)
    r = np.interp(k, range(len(rs)), rs)
    for i in range(n - 1):
        m.bar(at[i], at[i + 1], r[i], mat, r2=r[i + 1])


def bell(m, at, r):
    """The dark mouth of a horn."""
    X, Y, Z = m._grid()
    d = np.sqrt((X - at[0]) ** 2 + (Y - at[1]) ** 2 + (Z - at[2]) ** 2)
    m.fill((m.g > 0) & (d < r), "bark2")


def cloth(m, x, y, z, mats, n=5):
    for k in range(n):
        a = k * 1.3
        m.bar((x + math.cos(a), y + math.sin(a), z), (x + math.cos(a) * 3.4, y + math.sin(a) * 3.4, z - 8 - k), 0.8, mats[k % 2], r2=0.5)


def horn():
    m = V.Model(44, 22, 48)
    m.bar((0, 0, 0), (0, 0, 32), 1.7, "wood_warm2")
    for s in (-1, 1):
        m.bar((s * 6, 0, 0), (0, 0, 13), 1.0, "bark2")
        m.bar((0, s * 6, 0), (0, 0, 13), 1.0, "bark2")
    curve(m, [(-15, 0, 38), (-9, 0, 33), (1, 0, 32.5), (10, 0, 36), (15, 0, 42)], [1.0, 1.8, 2.9, 4.3, 6.0], BONE)
    bell(m, (16.6, 0, 43.6), 4.6)
    for x, z, r in ((-8, 33, 2.6), (2, 32.8, 3.7)):
        m.bar((x - 0.8, 0, z), (x + 0.8, 0, z), r, "brass")
    m.dot(-15.4, 0, 38.4, "brass", 1.4)
    cloth(m, 0, 0, 30, ("blue2", "blue"))
    return m


def horn_long():
    m = V.Model(82, 26, 46)
    for x, h in ((-20, 17), (12, 21)):
        for s in (-1, 1):
            m.bar((x - 3, s * 8, 0), (x, 0, h + 4), 1.2, "bark2")
            m.bar((x + 3, s * 8, 0), (x, 0, h + 4), 1.2, "bark2")
        m.bar((x, -5, 8), (x, 5, 8), 0.8, "bark")
    curve(m, [(-37, 0, 17), (-20, 0, 17), (0, 0, 19), (16, 0, 22), (27, 0, 28), (32, 0, 35)], [1.2, 2.0, 2.9, 4.0, 5.6, 8.0], BONE, 60)
    bell(m, (34, 0, 38), 6.0)
    for x, z, r in ((-28, 17, 2.4), (-8, 18.2, 3.3), (10, 21, 4.4)):
        m.bar((x - 1, 0, z), (x + 1, 0, z), r, "brass")
    m.dot(-37, 0, 17, "brass", 1.8)
    cloth(m, -20, -1, 16, ("blue2", "blue"))
    cloth(m, 12, -1, 20, ("blue", "blue2"))
    return m


def fence(down=False):
    m = V.Model(40, 22, 30)
    if down:
        m.bar((-14, -3, 1.6), (12, 3, 2.4), 1.6, "wood_warm2")
        for x in (-6, 2, 9):
            m.dot(x, -1 + x * 0.2, 4, "white", 1.3)
        curve(m, [(-16, 6, 0.8), (-8, 7, 3), (0, 5, 1), (8, 8, 3.4), (16, 6, 0.8)], [0.4] * 5, "steel2")
        curve(m, [(-12, -7, 0.8), (-2, -6, 2.6), (9, -8, 0.8)], [0.4] * 3, "steel2")
        m.dot(14, 4, 2, "dark", 1.4)
        return m
    m.bar((0, 0, 0), (0, 0, 25), 1.6, "wood_warm2")
    m.bar((0, 6, 0), (0, 0, 14), 0.9, "bark2")
    for z in (8, 14.5, 21):
        m.bar((0, -2.6, z), (0, -1.2, z), 1.2, "white")
        m.bar((0, 1.2, z), (0, 2.6, z), 1.2, "white")
    m.bar((0, 0, 25), (0, 0, 26), 2.1, "gunmetal2")
    m.dot(0, 0, 27, "lamp_amber", 1.3)
    return m


def wire():
    m = V.Model(4, 52, 26)
    for z in (8, 14.5, 21):
        curve(m, [(0, -24, z), (0, -8, z - 1.3), (0, 8, z - 1.3), (0, 24, z)], [0.42] * 4, "steel")
    return m


def switch(off=False):
    m = V.Model(26, 20, 40)
    m.block(-9, -6, 0, 9, 6, 3, "rock2", 1)
    m.block(-7, -4, 3, 7, 5, 27, "hazard", 1, top="gunmetal2")
    m.box(-5.4, -4.8, 6, 5.4, -3.8, 24, "gunmetal2")
    lamp = "lamp_green" if off else "lamp_red"
    m.dot(-2.6, -5.2, 21, lamp, 1.4)
    for i in range(3):
        m.box(1 + i * 1.5, -5.2, 19.6, 1.8 + i * 1.5, -4.6, 22.4, "white")
    z = 9.5 if off else 17
    m.bar((0, -5, 13), (0, -8, z), 0.9, "steel")
    m.dot(0, -8.2, z, "red2", 1.6)
    m.bar((4, 2, 26), (4, 2, 35), 0.9, "steel2")
    m.dot(4, 2, 36, lamp, 1.8)
    for y in (0, 3):
        m.bar((-7, y, 8), (-11, y, 1), 0.7, "umbra_black")
    return m


def ladder():
    """Hangs in the x-z plane, its top at z 44."""
    m = V.Model(18, 8, 48)
    for s in (-1, 1):
        curve(m, [(s * 5, 0, 44), (s * 5.4, -0.6, 28), (s * 4.8, 0.4, 14), (s * 5.6, -0.6, 0.6)], [0.6] * 4, "fabric_oat")
    for i in range(9):
        z = 3 + i * 4.8
        m.bar((-6.4, 0, z), (6.4, 0, z + (0.5 if i % 2 else -0.3)), 0.75, "wood_warm" if i % 3 else "wood_warm2")
    return m


def peg():
    m = V.Model(20, 14, 40)
    m.bar((0, 0, 0), (0, 0, 33), 1.3, "steel")
    for z, c in ((5, "red2"), (15, "red2"), (25, "red2")):
        m.bar((0, 0, z), (0, 0, z + 5), 1.6, c)
    m.block(-6, -2.4, 18, 6, -1.0, 26, "brass", 0.5)
    for i, w in enumerate((8, 6, 9)):
        m.box(-w / 2, -2.9, 19.4 + i * 2, w / 2, -2.2, 20.2 + i * 2, "bark2")
    m.dot(0, 0, 34.5, "lamp_amber", 1.6)
    for a in range(5):
        m.dot(math.cos(a * 1.3) * 4, math.sin(a * 1.3) * 3, 0.8, ("rock1", "rock2")[a % 2], 1.8)
    return m


MODELS = {"horn": horn, "horn_long": horn_long, "fence": fence, "fence_x": lambda: fence(True), "wire": wire,
          "switch": switch, "switch_x": lambda: switch(True), "ladder": ladder, "peg": peg}


def main():
    want = sys.argv[1:]
    for n, f in MODELS.items():
        if not want or n in want:
            f().export("vx_hv_" + n, blend=False, preview=True)
            print("built", n, flush=True)


if __name__ == "__main__":
    main()
