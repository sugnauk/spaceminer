"""Racing drones and their course (godot/src/arcade/, drone racing). Run from
the repo root:

    python3 art/voxel/pipeline/race_drones.py [names...] [--fast]

| model | what |
|---|---|
| vx_rd_needle_0, _1 | a long thin body, four rotors on swept arms |
| vx_rd_ray_0, _1 | a flat wing round two big rotors, a forked tail |
| vx_rd_wasp_0, _1 | a big glass eye, a thin waist, two large rotors before two small |
| vx_rd_gate_n, _s | the two halves of a gate, so a drone can fly between them; _on: the next one |
| vx_rd_buoy | a light on a float or a kerb, between gates |

Cells are the player's block size (0.75). A drone faces +x (east) and turns; its
orange paint takes the owner's colour. _0 and _1 are two places of the rotors.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from atelier import model  # noqa: E402

TAU = 2 * math.pi


def ball(m, c, r, mat, **kw):
    """A stretched ball: middle, three half sizes."""
    x, y, z = m._grid()
    return m.fill(((x - c[0]) / r[0]) ** 2 + ((y - c[1]) / r[1]) ** 2 + ((z - c[2]) / r[2]) ** 2 <= 1, mat, **kw)


def rod(m, a, b, r, mat, r2=None):
    x, y, z = m._grid()
    a, b = np.asarray(a, float), np.asarray(b, float)
    v = b - a
    t = np.clip(((x - a[0]) * v[0] + (y - a[1]) * v[1] + (z - a[2]) * v[2]) / float(v @ v), 0, 1)
    d = np.sqrt((x - a[0] - t * v[0]) ** 2 + (y - a[1] - t * v[1]) ** 2 + (z - a[2] - t * v[2]) ** 2)
    return m.fill(d <= r + ((r2 if r2 is not None else r) - r) * t, mat)


def rotor(m, cx, cy, cz, r, k, way=1, lit="neon_cyan"):
    """A rotor in its ring: a thin guard with a painted lip, three blades, a hub."""
    x, y, z = m._grid()
    q, a = np.hypot(x - cx, y - cy), np.arctan2(y - cy, x - cx)
    m.fill((q <= r - 1) & (np.abs(z - cz) < 3), "empty")
    m.fill((np.abs(q - r) < 0.9) & (np.abs(z - cz) < 1.6), "gunmetal")
    m.fill((np.abs(q - r) < 0.9) & (z - cz > 0.6) & (z - cz < 1.6), "orange")
    m.fill((np.abs(q - r) < 0.9) & (np.abs(z - cz) < 0.6) & (np.mod(a / TAU * 8, 1) < 0.3), "steel")
    turn = np.mod(way * a / TAU * 3 + 0.5 * k + (q / r) * 0.35, 1.0)
    m.fill((q < r - 1) & (np.abs(z - cz) < 0.6) & (turn < 0.3), "steel")
    m.fill((q < r - 1) & (q > r - 2.4) & (np.abs(z - cz) < 0.6) & (turn < 0.3), "white")
    m.fill((q < 1.7) & (np.abs(z - cz + 0.5) < 2), "gunmetal2")
    m.fill((q < 0.9) & (np.abs(z - cz - 1.5) < 0.8), lit)


def needle(k):
    m = model(44, 38, 18)
    x, y, z = m._grid()
    for sx, sy in ((7.5, 10), (-9, 10.5)):
        for s in (1, -1):
            rod(m, (sx * 0.35, 0, 7), (sx, s * sy, 7.4), 1.5, "gunmetal", 1.0)
            rod(m, (sx * 0.45, s * 2, 8.4), (sx * 0.9, s * (sy - 4), 8.6), 0.7, "orange")
    for sx, sy in ((7.5, 10), (-9, 10.5)):
        for s in (1, -1):
            rotor(m, sx, s * sy, 8.0, 6.2, k, s)
    ball(m, (0, 0, 7.5), (18.5, 3.3, 3.2), "white")
    m.fill((m.g > 0) & (np.abs(y) < 3.6) & (z < 6) & (((x) / 18.5) ** 2 + (y / 3.3) ** 2 < 1), "gunmetal")
    ball(m, (-3, 0, 10), (8.5, 2.0, 2.3), "orange")
    ball(m, (5.2, 0, 9.8), (4.4, 1.9, 1.7), "glass")
    m.fill((np.abs(y) < 0.6) & (x < -4) & (x > -16) & (z > 9) & (z < 13.4 - np.abs(x + 12) * 0.5), "orange2")
    rod(m, (-15, 0, 7.4), (-19, 0, 7.4), 1.7, "gunmetal2", 1.9)
    m.fill((np.abs(x + 19.6) < 1) & (np.hypot(y, z - 7.4) < 1.4), "engine")
    ball(m, (17.4, 0, 7.5), (1.6, 1.2, 1.2), "lamp_white")
    m.fill((np.abs(np.abs(y) - 3.0) < 0.6) & (np.abs(z - 7.4) < 0.6) & (np.abs(x + 1) < 6), "neon_cyan", only_solid=True)
    return m


def ray(k):
    m = model(42, 50, 16)
    x, y, z = m._grid()
    ay = np.abs(y)
    lead = 14.5 - ay * 0.52 - (ay / 22.0) ** 4 * 5                  # a blunt nose running back to the tips
    tail = -8 - ay * 0.16 + np.clip(9 - ay, 0, 9) * 0.45
    thick = 3.4 * np.clip(1 - (ay / 24.0) ** 2, 0.2, 1) * np.clip(np.minimum(lead - x, x - tail) / 5.0, 0.25, 1)
    wing = (x < lead) & (x > tail) & (ay < 22)
    m.fill(wing & (np.abs(z - 6.5) < thick), "white")
    m.fill(wing & (z < 6.0) & (np.abs(z - 6.5) < thick), "gunmetal")
    m.fill(wing & (lead - x < 2.4) & (np.abs(z - 6.5) < thick), "orange")
    m.fill(wing & (ay > 17.5) & (np.abs(z - 6.5) < thick), "orange2")
    for s in (1, -1):
        rotor(m, 0.2, s * 11.6, 7.0, 7.4, k, s, "neon_pink")
        rod(m, (-6, s * 3, 7), (-16.5, s * 6.5, 7.6), 1.5, "gunmetal", 0.8)       # the forked tail
        m.fill((np.abs(y - s * 6.0) < 0.7) & (x < -11) & (x > -18) & (z > 7) & (z < 12.5 + (x + 18) * -0.35 + 1), "orange")
        m.fill((np.abs(x + 9.4) < 1) & (np.hypot(y - s * 2.4, z - 6.6) < 1.5), "engine")
    ball(m, (2, 0, 7.4), (11, 3.6, 3.7), "white2")
    ball(m, (6.0, 0, 9.4), (5.0, 2.3, 2.1), "glass")
    m.fill((np.abs(y) < 0.6) & (x < 1) & (x > -8) & (z > 9.4) & (z < 11.4), "orange", only_solid=True)
    for s in (1, -1):
        ball(m, (12.2, s * 2.6, 6.8), (1.3, 0.9, 0.9), "lamp_white")
    return m


def wasp(k):
    m = model(44, 42, 20)
    x, y, z = m._grid()
    for s in (1, -1):
        rod(m, (4, s * 2, 9), (3.5, s * 11, 10), 1.6, "gunmetal", 1.1)
        rod(m, (-9, 0, 8.6), (-11.5, s * 7.4, 8.8), 1.2, "gunmetal", 0.9)
        rotor(m, 3.5, s * 12.4, 10.0, 7.2, k, s, "neon_amber")
        rotor(m, -11.8, s * 8.0, 8.6, 4.6, k, -s, "neon_amber")
        for sx in (7, -1):                                          # legs tucked under it
            rod(m, (sx, s * 2, 6), (sx - 3, s * 5.5, 3.2), 0.7, "steel")
            rod(m, (sx - 3, s * 5.5, 3.2), (sx - 6.5, s * 5, 1.4), 0.7, "gunmetal2")
    ball(m, (5, 0, 9), (8.2, 4.6, 4.6), "white")
    ball(m, (9.4, 0, 9.2), (5.4, 4.0, 3.9), "glass")
    ball(m, (10.6, 0, 9.0), (4.9, 1.0, 4.4), "gunmetal")
    ball(m, (1.6, 0, 11.4), (6.5, 2.6, 2.7), "orange")
    ball(m, (-5, 0, 9), (4.5, 1.8, 1.9), "gunmetal")
    ball(m, (-12.5, 0, 8.6), (7.6, 2.9, 2.9), "white2")
    q = (np.abs(((x + 12.5) / 7.6)) < 1) & (np.abs(y) < 3) & (z > 6.6) & (np.mod(x, 4.0) < 1.6) & (x < -6.5) & (m.g > 0)
    m.fill(q & (((x + 12.5) / 7.6) ** 2 + (y / 3.0) ** 2 <= 1.02), "orange", only_solid=True)
    m.fill((np.abs(x + 20) < 1) & (np.hypot(y, z - 8.4) < 1.4), "engine")
    m.fill((np.hypot(y, z - 6.4) < 1.0) & (np.abs(x - 14) < 1.4), "lamp_white")
    return m


def gate(half, on):
    """A hoop that hangs in the air, 72 wide and 56 high inside (world units), flown through along x."""
    m = model(20, 124, 100)
    x, y, z = m._grid()
    ax, ay = np.abs(x), np.abs(y)
    # eight sides: how far outside the opening a cell is
    d = np.maximum(np.maximum(ay - 47, np.abs(z - 50) - 37), (ay + np.abs(z - 50) - 64) / math.sqrt(2))
    along = np.where(ay - 47 > np.abs(z - 50) - 37, z, y)
    m.fill((d > 0) & (d < 6) & (ax < 3.4), "gunmetal")
    m.fill((d > 1.6) & (d < 4.4) & (ax < 3.5) & (ax > 2.4), "gunmetal2")
    m.fill((d > 1.6) & (d < 4.4) & (ax < 3.5) & (ax > 1.4) & (np.mod(along, 8) < 1.6), "steel")      # ribs down both faces
    lit = "neon_amber" if on else "neon_cyan"
    m.fill((d > -0.9) & (d < 0.9) & (ax < 2), lit)
    m.fill((d > 5) & (d < 7) & (ax < 2.6) & (np.mod(along + 3, 24) < 13), "orange")
    for s in (1, -1):                                                # what holds it up: a fan pod at each side
        ball(m, (0, s * 54.5, 50), (7.5, 5.5, 13), "gunmetal2", only_empty=False)
        ball(m, (0, s * 56, 52), (5.4, 4.8, 9), "white2")
        m.fill((np.hypot(x, y - s * 55) < 4) & (z > 35) & (z < 39), "engine")
        m.fill((ax < 1.4) & (np.abs(y - s * 60) < 1.4) & (np.abs(z - 52) < 5), "lamp_red" if s > 0 else "lamp_green")
    m.fill((ay < 13) & (ax < 4.6) & (z > 91) & (z < 100), "gunmetal2")                                 # the plate over it, an arrow each way
    m.fill((ax > 3.4) & (ax < 4.6) & (z > 92.4) & (z < 98.6) & (ay < 11) & (np.mod(ay + np.abs(z - 95.5), 6) < 2.4), lit)
    m.fill((y < 0 if half == "n" else y >= 0) & (m.g > 0), "empty")
    return m


def buoy():
    m = model(18, 18, 26)
    x, y, z = m._grid()
    q = np.hypot(x, y)
    m.fill((q < 7.5 - np.abs(z - 3) * 0.8) & (z < 6), "orange")
    m.fill((q < 7.6) & (np.abs(z - 3) < 0.6), "white", only_solid=True)
    m.fill((q < 4 - z * 0.1) & (z < 14), "gunmetal")
    m.fill((q < 1.1) & (z < 20), "steel")
    ball(m, (0, 0, 20), (2.6, 2.6, 3), "neon_cyan")
    return m


MODELS = {}
for _k in (0, 1):
    MODELS["vx_rd_needle_%d" % _k] = lambda k=_k: needle(k)
    MODELS["vx_rd_ray_%d" % _k] = lambda k=_k: ray(k)
    MODELS["vx_rd_wasp_%d" % _k] = lambda k=_k: wasp(k)
for _h in "ns":
    MODELS["vx_rd_gate_%s" % _h] = lambda h=_h: gate(h, False)
    MODELS["vx_rd_gate_%s_on" % _h] = lambda h=_h: gate(h, True)
MODELS["vx_rd_buoy"] = buoy


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        man = MODELS[n]().export(n, blend=not fast, preview=not fast)
        print(n, man["w"], man["h"])


if __name__ == "__main__":
    main()
