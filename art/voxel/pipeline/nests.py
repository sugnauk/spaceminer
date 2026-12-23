"""Galaxy at Large: ANIMAL DEN kit (godot/src/stations/site_beasts.gd). What
something that moved into a derelict or an asteroid cave leaves on the floor.

Run from the repo root:
    python3 art/voxel/pipeline/nests.py [names...] [--fast]

x = east, +y = NORTH, z = up. All of it is low enough to walk over.

vx_dn_nest       the bed: torn wiring, cloth and hull insulation trodden into
                 a ring, bones round it
vx_dn_bones_0..2 a rib cage, a long skull with a jaw, scattered long bones
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import finer as F  # noqa: E402

BONE, BONE2 = "ivory", "ivory2"


def shin(m, x, y, a, l, z=0.8, r=0.55):
    """A long bone lying at angle a, knuckled at both ends."""
    dx, dy = math.cos(a) * l / 2, math.sin(a) * l / 2
    m.bar((x - dx, y - dy, z), (x + dx, y + dy, z), r, BONE2)
    for s in (-1, 1):
        for o in (-0.6, 0.6):
            m.dot(x + s * dx - math.sin(a) * o, y + s * dy + math.cos(a) * o, z, BONE, 0.8)


def ribs(m, cx=0.0, cy=0.0, n=6, size=1.0):
    """A rib cage on its side: a spine with ribs curling up and over."""
    for i in range(n * 2 + 3):
        m.dot(cx + (i - n) * 1.35 * size, cy + 3.6 * size + math.sin(i * 0.35) * 0.5, 1.0, BONE if i % 2 else BONE2, 0.95 * size)
    for i in range(n):
        x = cx + (i - (n - 1) / 2) * 2.5 * size
        big = size * (1.0 - 0.09 * abs(i - (n - 1) / 2))
        last = None
        for k in range(9 if i != 1 else 5):                    # one is snapped off
            a = k / 8 * math.pi * 0.92
            p = (x + k * 0.12, cy + 3.4 * size - (1 - math.cos(a)) * 3.5 * big, 0.8 + math.sin(a) * 4.6 * big)
            if last:
                m.bar(last, p, 0.5, BONE)
            last = p


def skull(m, cx=0.0, cy=0.0):
    """Long-jawed, lying on its side and looking south-west."""
    m.ellipsoid((cx + 2.6, cy, 2.6), (3.0, 2.6, 2.4), BONE)
    m.bar((cx + 1.0, cy, 2.4), (cx - 5.2, cy - 0.6, 1.5), 1.7, BONE, 0.9)
    m.bar((cx + 2.2, cy - 3.4, 0.9), (cx - 4.4, cy - 3.8, 0.8), 0.7, BONE2, 0.5)
    m.dot(cx + 1.4, cy - 2.0, 3.2, "dark", 1.15)               # the eye
    m.dot(cx - 4.6, cy - 1.2, 2.2, "dark", 0.6)
    for i in range(4):
        m.bar((cx - 1.2 - i * 1.1, cy - 1.5, 1.5), (cx - 1.4 - i * 1.1, cy - 2.3, 0.5), 0.45, "white", 0.25)
    m.bar((cx + 4.6, cy + 1.2, 4.0), (cx + 8.0, cy + 2.6, 4.8), 0.9, BONE2, 0.3)


def bones(k):
    m = F.Model(26, 20, 8)
    if k == 0:
        ribs(m)
        shin(m, -7.5, -5.5, 0.4, 7)
        shin(m, 6.5, -6.2, 2.5, 6)
    elif k == 1:
        skull(m, -1, 1)
        shin(m, 7, -4.6, 1.0, 6)
        for i in range(6):
            m.dot(-9 + i * 1.6, 6.4 - i * 0.5, 0.7, BONE2 if i % 2 else BONE, 0.75)
    else:
        for x, y, a, l in ((-6, 3, 0.5, 9), (3, 4.5, 2.2, 8), (0, -2, 1.3, 7), (7, -3.4, 0.1, 6), (-7, -5, 2.7, 6)):
            shin(m, x, y, a, l)
    return m


def nest():
    m = F.Model(52, 42, 10)
    X, Y, Z = m._grid()
    n = F.noise3(X.shape[:1] + Y.shape[1:2] + Z.shape[2:], 5, 11) if X.shape != m.g.shape else F.noise3(m.g.shape, 5, 11)
    e = np.hypot(X / 1.22, Y)
    h = 4.6 * np.exp(-((e - 14.0) / 3.6) ** 2) + 1.0 * (e < 14) + (n - 0.5) * 2.2
    m.fill((Z < h) & (e < 20), "ter_soil")
    rng = np.random.default_rng(8)
    # what it dragged in, laid round the ring
    mats = ("fabric_oat2", "wood_warm2", "st_moss2", "rust2", "grime", "gunmetal2", "fabric_rust")
    for i in range(150):
        a = rng.random() * math.tau
        q = 14 + rng.normal(0, 2.1)
        z = 4.4 * math.exp(-((q - 14) / 3.6) ** 2) + 0.7
        b = a + 0.2 + rng.random() * 0.22
        q2 = q + rng.normal(0, 1.3)
        z2 = 4.4 * math.exp(-((q2 - 14) / 3.6) ** 2) + 0.7
        m.bar((math.cos(a) * q * 1.22, math.sin(a) * q, z), (math.cos(b) * q2 * 1.22, math.sin(b) * q2, z2), 0.4 + rng.random() * 0.35, mats[int(rng.random() * len(mats))])
    # cable ends sticking out, and what is left of a meal
    for a in (0.5, 2.0, 3.7, 5.2):
        m.bar((math.cos(a) * 17, math.sin(a) * 14, 4.2), (math.cos(a) * 23, math.sin(a) * 18.5, 5.8), 0.45, "copper")
    shin(m, -6, 2, 0.6, 8, 2.0)
    shin(m, 5, -3, 2.4, 7, 2.0)
    return m


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    todo = {"nest": ("vx_dn_nest", nest)}
    todo.update({"bones%d" % k: ("vx_dn_bones_%d" % k, lambda k=k: bones(k)) for k in range(3)})
    for key, (name, make) in todo.items():
        if args and key not in args:
            continue
        m = make()
        m.soft = False
        m.extra["true_shade"] = True
        m.export(name, blend=slow, preview=slow)
        print(name, m.g.shape)


if __name__ == "__main__":
    main()
