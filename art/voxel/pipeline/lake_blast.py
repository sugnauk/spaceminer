"""Galaxy at Large: the blasting line on the Stillwater, the side story "The
White Ravager" (planets/giants/lake_hunt.gd): what Halvorsen's crew left on
the ice when they ran.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/lake_blast.py [piece ...]

| Model | What |
|---|---|
| vx_lk_charge, _x | a charge hung through a bored hole under a tripod; hauled up, unplugged and laid on its side |
| vx_lk_clock, _x | the firing clock: a steel cabinet on skids with a dial, a plunger and a cable drum; after it has fired |
| vx_lk_cable | a length of firing cable on the snow, laid end to end |
| vx_lk_den | the White Ravager's old den on the shore: a rock hollow, ice teeth, forty years of bones |

x = east, +y = north, z = up. Halvorsen yellow, dented and iced over.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V, noise3  # noqa: E402

PAINT, PAINT2, DARK, STEEL, STEEL2 = "hazard", "opt_yellow2", "gunmetal2", "steel", "steel2"
SNOW, ICE, ICE2 = "ice_top", "ice_white", "ice_blue"


def _model(*size):
    m = V.Model(*size)
    m.book = "kraken"                                              # the lake's own ice colours
    return m


def quarter(m, size):
    """Turned to lie along y: a sheet has no room for it along x."""
    t = _model(size[1], size[0], size[2])
    t.g = m.g.transpose(1, 0, 2)[:, ::-1].copy()
    return t


def wear(m, seed, snow=1.0):
    """Rust and chipped paint, then a crust of snow on what faces up."""
    n = noise3(m.g.shape, 7, seed)
    n2 = noise3(m.g.shape, 3, seed + 1)
    paint = np.isin(m.g, [V.M[PAINT], V.M[PAINT2]])
    m.fill(paint & (n > 0.63), "rust")
    m.fill(paint & (n2 > 0.80), DARK)
    m.fill(np.isin(m.g, [V.M[STEEL], V.M[STEEL2]]) & (n > 0.66), "rusty")
    g = m.g > 0
    up = np.zeros_like(g)
    up[:, :, :-1] = g[:, :, :-1] & ~g[:, :, 1:]
    lit = np.isin(m.g, [V.M[x] for x in ("lamp_red", "lamp_amber")])
    m.fill(up & ~lit & (n < 0.40 * snow), SNOW)


def can(m, a, b, r, mat):
    """A round bar with flat ends."""
    X, Y, Z = m._grid()
    d = b - a
    u = ((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / float(d @ d)
    q = (X - a[0] - u * d[0]) ** 2 + (Y - a[1] - u * d[1]) ** 2 + (Z - a[2] - u * d[2]) ** 2
    m.fill((u >= 0) & (u <= 1) & (q <= r * r), mat)


def drum(m, a, b, r):
    """The charge itself: a banded steel drum from a to b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    can(m, a, b, r, PAINT)
    for k in (0.0, 0.30, 0.70, 1.0):
        can(m, a + d * (k - 0.03), a + d * (k + 0.03), r + 0.8, DARK)
    can(m, a + d * 0.44, a + d * 0.56, r + 0.3, "red2")             # the warning band
    can(m, a + d * 1.02, a + d * 1.12, r * 0.45, STEEL2)


def bore(m, r=10.5):
    """The hole it hangs in: a collar of bored ice and slush round black water."""
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 77)
    q = np.hypot(X, Y)
    h = 3.6 * np.exp(-((q - r - 1.5) / 2.4) ** 2) * (0.6 + 0.8 * n[:, :, :1])
    m.fill((Z < h) & (q > r - 0.5) & (m.g == 0), ICE)
    m.fill((Z < h) & (Z > h - 1.2) & (q > r - 0.5) & (n > 0.4), SNOW)
    m.fill((Z < 0.8) & (q < r) & (m.g == 0), "umbra_black")


def charge(pulled=False):
    m = _model(64, 58, 66)
    feet = [(math.cos(a) * 24, math.sin(a) * 21, 0) for a in (0.45, 2.69, 4.71)]
    for f in feet:
        m.bar(f, (f[0] * 0.05, f[1] * 0.05, 52), 1.5, STEEL2, r2=1.1)
        m.bar((f[0], f[1], 0.5), (f[0], f[1], 2.0), 3.4, DARK)
    ring = [(f[0] * 0.58, f[1] * 0.58, 21.5) for f in feet]
    for i in range(3):
        m.bar(ring[i], ring[(i + 1) % 3], 0.8, STEEL)
    m.bar((0, 0, 49), (0, 0, 55), 3.4, DARK)
    m.bar((-4.5, 0, 46), (4.5, 0, 46), 2.6, STEEL)                  # the pulley
    if pulled:
        m.bar((0, 0, 46), (3, -4, 30), 0.45, STEEL)
        m.bar((3, -4, 30), (4, -5, 27), 1.1, STEEL2)
        bore(m)
        drum(m, (6, -20, 6.2), (22, -15, 6.2), 5.6)
        m.sag((9, -18, 8), (-16, -20, 0.8), 3.0, 0.55, "umbra_black2")
        for k in range(4):
            m.dot(-16 - k * 0.8, -20 + k % 2, 1.0, ["red2", STEEL, "opt_yellow2", STEEL][k], 0.7)     # wires pulled apart
        m.dot(0, 0, 56.5, DARK, 1.9)
    else:
        m.bar((0, 0, 46), (0, 0, 33), 0.45, STEEL)
        drum(m, (0, 0, 7), (0, 0, 33), 8.0)
        bore(m)
        m.sag((5, -4, 31), (feet[2][0] + 3, feet[2][1], 2), 4.0, 0.6, "umbra_black2")
        m.block(-2.6, -9.8, 23, 2.6, -7.0, 28, DARK)                 # its fuse box, facing you
        m.dot(-1.2, -10.0, 26, "lamp_red", 0.9)
        m.dot(1.2, -10.0, 26, "lamp_amber", 0.9)
        m.dot(0, 0, 57.0, "lamp_red", 2.1)
    wear(m, 11 if pulled else 12)
    return m


def clock(fired=False):
    m = _model(66, 50, 60)
    for s in (-1, 1):                                              # skids, turned up at the front
        m.bar((-24, s * 11, 1.8), (22, s * 11, 1.8), 1.6, STEEL2)
        m.bar((22, s * 11, 1.8), (29, s * 11, 6.0), 1.6, STEEL2)
        for x in (-18, 0, 16):
            m.bar((x, s * 11, 2), (x, s * 9, 7), 1.2, STEEL)
    m.block(-22, -10, 6, 12, 11, 36, PAINT, r=2.0, top=PAINT2)
    m.block(-19.5, -11.4, 9, 9.5, -9.4, 34, DARK, r=1.0)               # its door, with the dial
    X, Y, Z = m._grid()
    q = np.hypot(X + 5, Z - 23.0)
    face = (Y < -10.6) & (Y > -12.8)
    m.fill(face & (q < 9.6), STEEL)
    m.fill(face & (q < 8.2), "ivory")
    for i in range(12):
        a = i * math.tau / 12
        m.dot(-5 + math.cos(a) * 7.0, -13.0, 23.0 + math.sin(a) * 7.0, "umbra_black2", 0.7)
    a = -math.pi * 0.5 if fired else 0.9
    m.bar((-5, -13.2, 23), (-5 + math.cos(a) * 6.0, -13.2, 23 + math.sin(a) * 6.0), 0.7, "red2")
    m.bar((-5, -13.2, 23), (-5, -13.2, 27.0), 0.8, "umbra_black2")
    for i in range(3):                                             # a lamp for each charge
        m.dot(-13 + i * 8, -12.2, 11.6, DARK if fired else "lamp_red", 1.1)
    z = 38 if fired else 48                                         # the plunger
    m.bar((-14, 2, 36), (-14, 2, z), 1.2, STEEL)
    m.bar((-21, 2, z), (-7, 2, z), 1.8, "red2")
    m.bar((4, 4, 36), (4, 4, 51), 0.9, STEEL2)                       # the beacon
    m.dot(4, 4, 53.5, DARK if fired else "lamp_amber", 2.3)
    for s in (-1, 1):                                              # the cable drum on the back of the sled
        m.bar((20, s * 9.5, 15), (20, s * 8, 15), 9.5, STEEL2)
    m.bar((20, -8, 15), (20, 8, 15), 6.8, "umbra_black2")
    for y in range(-7, 8, 3):
        m.bar((20, y, 15), (20, y + 0.8, 15), 7.4, "gunmetal")
    if fired:                                                      # scorched where it kicked
        n = noise3(m.g.shape, 8, 30)
        m.fill((m.g > 0) & (Z < 20 * n + 6) & (np.abs(Y) > 7), "umbra_black2")
    wear(m, 21, 0.9)
    return m


def cable():
    m = _model(38, 12, 6)
    pts = [(x, 1.6 * math.sin(x / 15.0 * math.pi), 0.9) for x in np.linspace(-15, 15, 16)]
    for a, b in zip(pts, pts[1:]):
        m.bar(a, b, 1.0, "umbra_black2")
    m.bar((-2, pts[7][1], 1.0), (2, pts[8][1], 1.0), 1.6, PAINT)
    m.fill((noise3(m.g.shape, 5, 41) > 0.62) & (m.g > 0), SNOW)
    return m


def den():
    m = _model(148, 72, 54)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 17, 51)
    n2 = noise3(m.g.shape, 6, 52)
    top = 45 - 0.0078 * X ** 2 + 5 * np.sin(X / 11.0 + 0.7) + (n[:, :, :1] - 0.5) * 16
    front = -10 + 0.0045 * X ** 2 + (Z / 54.0) * 15 + (n - 0.5) * 15
    rock = (Z < top) & (Y > front) & (np.abs(X) < 70 + (n - 0.5) * 8) & (Y < 33)
    m.fill(rock, "ter_basalt")
    m.fill(rock & (np.sin(Z * 0.55 + n * 9) > 0.55), "gunmetal2")
    m.fill(rock & (n2 > 0.66), "gunmetal")
    arch = np.sqrt((X / 23.0) ** 2 + (np.maximum(Z, 0) / 27.0) ** 2) + (n2 - 0.5) * 0.10
    hole = (arch < 1) & (Y < 26)
    m.g[hole] = 0
    m.fill((arch < 1.0) & (Y >= 20) & (Y < 34) & (Z < 34), "umbra_black")
    rng = np.random.default_rng(9)
    for i, x in enumerate(np.linspace(-19, 19, 9)):                  # ice hanging in its mouth
        z = 27 * math.sqrt(max(0.05, 1 - (x / 23.0) ** 2)) + 2
        l = rng.uniform(4, 12) * (1 if i % 3 else 0.5)
        y = -6 + z * 0.26 + rng.uniform(-1, 2)
        m.bar((x, y, z), (x + rng.uniform(-0.6, 0.6), y, z - l), 2.3, ICE, r2=0.5)
    for k in range(17):                                            # bones, trodden flat before it
        x, y, a = rng.uniform(-34, 34), rng.uniform(-31, -14), rng.uniform(0, math.pi)
        l = rng.uniform(4, 9)
        d = np.array([math.cos(a) * l, math.sin(a) * l * 0.8, 0])
        c = np.array([x, y, 1.2])
        if abs(x) + l > 70 or y - l < -36:
            continue
        m.bar(c - d, c + d, 1.0, "ivory2")
        for s in (-1, 1):
            m.dot(*(c + d * s), "ivory", 1.7)
    for i in range(6):                                             # an old rib cage by the door
        x = 27 + i * 4.2
        for s in (-1, 1):
            pts = [(x, -24, 2.0), (x + 0.6, -24 + s * 6, 7 - i * 0.4), (x + 0.3, -24 + s * 5, 13 - i)]
            m.bar(pts[0], pts[1], 1.0, "ivory2")
            m.bar(pts[1], pts[2], 0.9, "ivory", r2=0.4)
    m.bar((24, -24, 2), (51, -24, 2), 1.5, "ivory2")
    for z in (13, 18, 24):                                         # where it has sharpened its tusks
        for s in (-1, 1):
            m.bar((s * 29, -12 + z * 0.2, z), (s * 37, -8 + z * 0.2, z + 6), 0.9, "ivory2")
    g = m.g > 0
    up = np.zeros_like(g)
    up[:, :, :-1] = g[:, :, :-1] & ~g[:, :, 1:]
    bone = np.isin(m.g, [V.M["ivory"], V.M["ivory2"]])
    for k in range(4):
        m.g[np.roll(up, -k, axis=2) & g & ~bone & (n2 > 0.22 + 0.06 * k)] = V.M[SNOW]
    return quarter(m, (148, 72, 54))


PIECES = {"charge": charge, "charge_x": lambda: charge(True), "clock": clock, "clock_x": lambda: clock(True), "cable": cable, "den": den}


def main():
    for n in sys.argv[1:] or PIECES:
        m = PIECES[n]()
        for ax in range(2):
            for side in (0, -1):
                if np.take(m.g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_lk_" + n)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
