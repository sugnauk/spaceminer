"""What stands inside the Fermata (stations/home_garden.gd), beside what she
shares with the Oruun quarter (oruun.py). Run from the repo root:

    python3 art/voxel/pipeline/home_ship_rooms.py [--fast] [name ...]

vx_fm_bed_green|pink|gold, _v2, _v3   a long bed under the glass, by what flowers
vx_fm_trellis_green|pink|gold         climbers on a steel frame
vx_fm_lamp, vx_fm_lamp_on             the heart of the lamp under her arch
vx_fm_shoot                           the shoot from the Thessil home world
vx_fm_sick                            a bed that will not take
vx_fm_isle, _v2, _v3, _v4             deck plates for the terraces (depth.py build_isle)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from oruun import B  # noqa: E402

BLOOM = {"green": (), "pink": ("oru_orchid", "oru_pale", "neon_pink", "oru_orchid"), "gold": ("oru_glow", "gold", "fabric_oat", "oru_glow")}
W = 76


def tray(b, w=36, d=8.5):
    x, y, z = b.x, b.y, b.z
    end = np.clip(np.abs(x) - (w - d), 0, None)
    r = np.hypot(end, y)
    b.put((r < d) & (z < 7), "oru_plum2")
    b.put((r < d + 0.8) & (z > 5) & (z < 8), "gold")
    b.put((r < d - 0.8) & (z > 4) & (z < 9), 0)
    b.put((r < d - 0.8) & (z > 4) & (z < 7), "ter_soil")
    b.put((r < d + 0.2) & (r > d - 1) & (z > 1.5) & (z < 3) & (np.mod(x, 7) < 4), "oru_glow2")
    return r


def bed(kind, v):
    b = B(W, 22, 26)
    tray(b)
    rnd = random.Random(11 + v)
    for k in range(46):
        cx, cy = rnd.uniform(-33, 33), rnd.uniform(-6, 6)
        h = rnd.uniform(3, 9) + (5 if (k + v) % 5 == 0 else 0)
        tip = (cx + rnd.uniform(-2, 2), cy + rnd.uniform(-1, 1), 6 + h)
        b.put(b.rod([(cx, cy, 6), tip], 0.8, 0.6), "leaf2")
        r = rnd.uniform(1.8, 3.2)
        b.put(b.ball((cx, cy, 6 + h * 0.45), (r, r * 0.8, r * 0.7)), rnd.choice(("leaf1", "leaf3", "leaf1", "ter_grass2")))
        b.put(b.ball((cx + 1, cy, 7), (2.6, 2.0, 1.4)), rnd.choice(("leaf1", "leaf2")))
        if BLOOM[kind] and k % 4:
            c = BLOOM[kind][rnd.randrange(4)]
            b.put(b.ball(tip, rnd.uniform(1.5, 2.3)), c)
            b.put(b.ball((tip[0], tip[1], tip[2] + 1.2), 0.8), "oru_glow" if kind == "pink" else "fire_white")
        elif not BLOOM[kind] and k % 6 == 0:                   # shut buds, waiting
            b.put(b.ball(tip, 1.1), "oru_lilac2")
    return b.m


def sick():
    b = B(W, 22, 18)
    tray(b)
    rnd = random.Random(77)
    for k in range(30):
        cx, cy = rnd.uniform(-33, 33), rnd.uniform(-6, 6)
        h = rnd.uniform(3, 8)
        lean = rnd.uniform(-5, 5)
        b.put(b.rod([(cx, cy, 6), (cx + lean * 0.4, cy, 6 + h), (cx + lean, cy, 5 + h * 0.6)], 0.8, 0.6), "bark")
        b.put(b.ball((cx + lean, cy, 5 + h * 0.6), (2.0, 1.6, 1.0)), rnd.choice(("bark2", "ter_grass3", "bark")))
    return b.m


def trellis(kind):
    b = B(92, 14, 66)
    x, y, z = b.x, b.y, b.z
    up = 60 * np.sqrt(np.clip(1 - (x / 44.0) ** 2, 0, 1))
    frame = (np.abs(y) < 1.4) & (z < up) & ((z > up - 3) | (np.mod(x + 44, 11) < 1.6) | (np.mod(z, 13) < 1.5))
    b.put(frame, "steel2")
    b.put((np.abs(y) < 2.4) & (z < up + 1) & (z > up - 1.6), "gold")
    b.put(b.box(-44, 44, -5, 5, 0, 4), "oru_plum2")
    rnd = random.Random(5)
    for k in range(9):
        cx = -38 + k * 9.5
        top = 52 * math.sqrt(max(0.05, 1 - (cx / 44.0) ** 2))
        n = rnd.randint(6, 9)
        pts = [(cx + rnd.uniform(-5, 5) * (i > 0), -1.5, 4 + (top - 6) * i / n) for i in range(n + 1)]
        b.put(b.rod(pts, 1.0, 0.7), "leaf2")
        for p in pts[1:]:
            for _ in range(3):
                q = (p[0] + rnd.uniform(-4, 4), -2 + rnd.uniform(-1.5, 1), p[2] + rnd.uniform(-3, 3))
                b.put(b.ball(q, (2.6, 1.4, 1.9)), rnd.choice(("leaf1", "leaf3", "leaf2")))
            if BLOOM[kind] and rnd.random() < 0.75:
                b.put(b.ball((p[0] + rnd.uniform(-3, 3), -4, p[2]), 1.9), BLOOM[kind][rnd.randrange(4)])
    return b.m


def lamp(on):
    b = B(70, 46, 92)
    x, y, z = b.x, b.y, b.z
    b.put(b.drum(0, 0, 25, 0, 4, 16), "oru_stone3")
    b.put(b.drum(0, 0, 21, 4, 9, 13), "oru_plum2")
    b.put(b.drum(0, 0, 21.8, 7.6, 9.4, 13.8), "gold")
    b.put(b.drum(0, 0, 8, 9, 20, 6), "oru_plum")
    for s in (-1, 1):                                          # two arms holding the globe
        b.put(b.rod([(0, 0, 16), (s * 20, 0, 22), (s * 29, 0, 40), (s * 28, 0, 58)], 3.4, 2.2), "oru_plum")
        b.put(b.rod([(s * 28, 0, 54), (s * 20, 0, 54)], 1.8), "gold")
        b.put(b.ball((s * 28, 0, 59), 3), "gold")
    c = (0, 0, 54)
    glass = b.ball(c, 20)
    b.put(glass, "oru_glow" if on else "oru_stone2")
    if on:
        b.put(glass & (np.mod(z, 5) < 1), "oru_glow2")
        b.put(b.ball((-3, -8, 58), 12) & glass, "fire_white")
    else:
        b.put(glass & (np.mod(z, 5) < 1), "oru_stone")
        b.put(b.ball((-6, -14, 62), 5) & glass, "oru_stone3")
    r = np.sqrt(x ** 2 + y ** 2 + (z - 54) ** 2)
    ring = np.abs(r - 23) < 1.3
    b.put(ring & (np.abs(y * 0.9 + (z - 54) * 0.45) < 1.4), "gold")
    b.put(ring & (np.abs(y * 0.5 - (z - 54) * 0.87) < 1.4), "gold")
    b.put(ring & (np.abs(x) < 1.4), "gold2")
    return b.m


def shoot():
    b = B(26, 18, 30)
    b.put(b.drum(0, 0, 11, 0, 7, 7.5), "oru_stone3")
    b.put(b.drum(0, 0, 11.6, 6, 8, 8), "gold")
    b.put(b.drum(0, 0, 10, 6, 8.4, 6.5), "ter_soil")
    b.put(b.rod([(0, 0, 7), (0.5, 0, 14), (-0.5, 0, 20)], 1.0, 0.7), "leaf3")
    for s, h in ((-1, 14), (1, 17), (-1, 20), (1, 21)):
        b.put(b.rod([(0, 0, h), (s * 4, -1, h + 2), (s * 7, -1, h + 1)], 1.6, 0.6), "leaf3" if s > 0 else "leaf1")
    b.put(b.ball((-0.5, 0, 22), 2.0), "oru_glow")
    return b.m


def isle(v):
    """Metal plates, one or two to a tile, riveted at the corners."""
    m = V.Model(16, 16, 4)
    m.box(-8, -8, 0, 8, 8, 2, "oru_stone3")
    X, Y = K.xy(m)
    if v in (1, 2):                                           # a plate of another tone
        m.g[(X > 0) if v == 1 else (Y > 0), 1] = V.M["oru_lilac2" if v == 2 else "oru_stone"]
        m.g[(np.abs(X - 0.5) < 0.6) if v == 1 else (np.abs(Y - 0.5) < 0.6), 1] = V.M["oru_stone2"]
    m.g[(X < -7) | (Y < -7), 1] = V.M["oru_stone2"]
    for x in (-5, 5):
        for y in (-5, 5):
            m.g[(np.abs(X - x - 0.5) < 0.6) & (np.abs(Y - y - 0.5) < 0.6), 1] = V.M["oru_pale"]
    if v == 3:                                                # a light let into the plate
        m.g[(np.abs(X - 0.5) < 3.2) & (np.abs(Y - 0.5) < 0.9), 1] = V.M["oru_glow2"]
    return m


MODELS = {"vx_fm_lamp": lambda: lamp(False), "vx_fm_lamp_on": lambda: lamp(True), "vx_fm_shoot": shoot, "vx_fm_sick": sick}
for _v in range(4):
    MODELS["vx_fm_isle" + ("_v%d" % (_v + 1) if _v else "")] = lambda v=_v: isle(v)
for _k in BLOOM:
    MODELS["vx_fm_trellis_" + _k] = lambda k=_k: trellis(k)
    for _v in range(3):
        MODELS["vx_fm_bed_%s%s" % (_k, "_v%d" % (_v + 1) if _v else "")] = lambda k=_k, v=_v: bed(k, v)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in [k for k in MODELS if not names or any(k.startswith(a) for a in names)]:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
