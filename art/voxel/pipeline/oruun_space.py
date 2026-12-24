"""What the Oruun's missions put in space (godot/src/careers/oruun_jobs.gd).
Run from the repo root:

    python3 art/voxel/pipeline/oruun_space.py [names]

| model | what |
|---|---|
| vx_or_buoy, _on | a lane chime: a bell hung in a gold hoop, silent or ringing |
| vx_or_bells | a rack of glass bells in a padded frame, tied down |
| vx_or_ember | the lamp a silent ship leaves out, no engine and no voice |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
from sixth_ship import tube  # noqa: E402


def buoy(on):
    m = finer.Model(52, 40, 50)
    x, y, z = np.broadcast_arrays(*m._grid())
    glow, dim = ("oru_glow", "oru_glow2") if on else ("oru_stone", "oru_stone2")
    # the hoop stands across the lane, on a weighted foot
    d = np.hypot(x, z - 26)
    a = np.arctan2(z - 26, x)
    hoop = (np.abs(d - 19) < 2.4) & (np.abs(y) < 2.6)
    m.fill(hoop, "gold2")
    m.fill(hoop & (np.abs(y) < 1.1) & (d > 19), "oru_plum2")
    m.fill(hoop & (np.mod(a * 9 / math.pi, 3) < 0.8) & (np.abs(y) > 1.6), glow)
    for q in (-1, 1):
        m.fill((np.abs(x - q * 21) < 2.6) & (np.abs(y) < 4.6) & (np.abs(z - 26) < 5.0), "oru_plum")
        m.fill((np.abs(x - q * 21) < 2.9) & (np.abs(y) < 1.6) & (np.abs(z - 26) < 3.4), "gold")
        # its little sails turn it to the sun
        sail = (np.abs(x - q * 12) < 6.0) & (np.abs(z - 5) < 0.9) & (np.abs(y) < 15) & (np.abs(y) > 5)
        m.fill(sail, "oru_indigo")
        m.fill(sail & (np.mod(y, 5) < 0.9), "gold2")
    foot = (np.hypot(x / 9.0, y / 7.0) < 1) & (z < 9 - np.hypot(x, y) * 0.3)
    m.fill(foot, "oru_plum")
    m.fill(foot & (np.abs(z - 4) < 0.8), "gold")
    for q in (-1, 0, 1):
        tube(m, [(q * 4, 0, 44), (q * 7, 5, 47), (q * 9, 11, 48)] if q else [(0, 0, 45), (0, 6, 48.5), (0, 13, 49)], 1.8, "oru_lilac", 0.7)
    # the bell and its clapper
    r = np.hypot(x, y)
    prof = np.interp(z, [15, 18, 24, 30, 34], [8.6, 7.2, 5.8, 4.8, 1.6])
    bell = (z > 15) & (z < 34) & (r < prof)
    m.fill(bell, "oru_pale" if on else "oru_lilac2")
    m.fill(bell & (r < prof - 1.6) & (z < 27), 0)
    m.fill(bell & (np.abs(z - 20) < 0.9), "gold")
    m.fill(bell & (np.abs(z - 29) < 0.7), "gold")
    m.fill(bell & (np.abs(z - 24.5) < 1.6) & (np.abs(np.sin(np.arctan2(y, x) * 5)) < 0.45), glow)
    m.fill((np.abs(x) < 0.9) & (np.abs(y) < 0.9) & (z > 33) & (z < 44), "gold2")
    m.fill(r ** 2 + (z - 14) ** 2 < 7.5, dim if not on else "fire_white")
    return m


def bells():
    m = finer.Model(46, 30, 34)
    x, y, z = np.broadcast_arrays(*m._grid())
    base = (np.abs(x) < 21) & (np.abs(y) < 12) & (z < 7)
    m.fill(base, "oru_plum2")
    m.fill(base & (np.abs(z - 5) < 0.9), "gold2")
    m.fill((np.abs(x) < 19) & (np.abs(y) < 10) & (z > 5.5) & (z < 8), "fabric_oat")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.fill((np.abs(x - sx * 19.5) < 1.5) & (np.abs(y - sy * 10.5) < 1.5) & (z < 31), "gold2")
    for q in (-10.5, 10.5):
        m.fill((np.abs(y - q) < 1.2) & (np.abs(z - 30) < 1.2) & (np.abs(x) < 20), "oru_plum")
    m.fill((np.abs(y) < 1.0) & (np.abs(z - 30) < 1.0) & (np.abs(x) < 20), "gold")
    m.fill((np.abs(np.abs(x) - 19.5) < 1.2) & (np.abs(z - 30) < 1.2) & (np.abs(y) < 11), "oru_plum")
    cols = ("oru_lilac", "oru_glow", "oru_orchid", "oru_pale")
    for i in range(4):
        cx, top, w = -14 + i * 9.4, 28, 4.4 - 0.5 * i
        h = 15 - 2.3 * i
        r = np.hypot(x - cx, y)
        p = np.interp(z, [top - h, top - h * 0.7, top - h * 0.2, top], [w, w * 0.8, w * 0.62, 0.8])
        b = (z > top - h) & (z < top) & (r < p)
        m.fill(b, cols[i])
        m.fill(b & (np.abs(z - top + h - 1.2) < 0.8), "fire_white")
        m.fill((r < 0.8) & (z >= top) & (z < 30), "gold")
    for q in (-1, 1):        # tied down
        m.fill((np.abs(x - q * 6) < 0.8) & (np.abs(np.abs(y) - 12.3) < 0.7) & (z < 30), "oru_orchid")
    return m


def ember():
    m = finer.Model(22, 22, 26)
    x, y, z = np.broadcast_arrays(*m._grid())
    r = np.hypot(x, y)
    b = r ** 2 + (z - 12) ** 2 < 49
    m.fill(b, "oru_glow")
    m.fill(b & (np.mod(z, 3.2) < 0.9), "oru_glow2")
    m.fill((r < 5) & (np.abs(np.abs(z - 12) - 6.6) < 1.3), "gold2")
    m.fill((np.abs(r - 7.2) < 0.9) & (np.abs(z - 12) < 0.9), "gold")
    m.fill((r < 1) & (z > 18) & (z < 25), "gold")
    return m


MODELS = {"vx_or_buoy": lambda: buoy(False), "vx_or_buoy_on": lambda: buoy(True), "vx_or_bells": bells, "vx_or_ember": ember}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in MODELS.items():
        if want and n not in want and n[3:] not in want:
            continue
        m = fn()
        m.export(n, blend=False, preview=False)
        print("%-18s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
