"""The small things on the casino's tables (godot/src/casino/): chips, the Orbit
ball, the Meteors dice, a lever. Run from the repo root, then a Godot import:

    python3 art/voxel/pipeline/casino_bits.py [names or name starts]

Cells are a quarter of a voxel (0.375 world units), as fine as people's heads.
Sizes below are in world units; south (-y) is towards you.

| model | what |
|---|---|
| vx_seat_chip_0..5 | one chip: the five values, and the black one |
| vx_seat_lever | the lever of an Ore Reels machine |
| vx_seat_moon | the ball of the great wheel |
| vx_seat_rock_0, _1 | the Meteors dice: 6 up, 1 down, 4 away from you, 3 towards you, 5 right, 2 left |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib  # noqa: E402

CELL = 0.375


class Fine(voxlib.Model):
    def __init__(self, x, y, z):
        super().__init__(*(max(2, int(round(q / CELL / 2)) * 2) for q in (x, y)), int(round(z / CELL)))
        self.extra["fine"] = 0.25

    def _grid(self):
        return tuple(q * CELL for q in super()._grid())

    def xyz(self):
        return np.broadcast_arrays(*self._grid())

    def slab(self, x0, y0, z0, x1, y1, z1, mat, r=0.0):
        """A box, all its edges rounded by r."""
        x, y, z = self.xyz()
        q = [np.maximum(np.maximum(a + r - v, v - (b - r)), 0) for v, a, b in ((x, x0, x1), (y, y0, y1), (z, z0, z1))]
        on = q[0] ** 2 + q[1] ** 2 + q[2] ** 2 <= max(r, 1e-6) ** 2 if r else (q[0] + q[1] + q[2]) <= 0
        return self.fill(on, mat)


CHIPS = (("ivory", "gold2"), ("red", "ivory"), ("blue", "ivory"), ("st_teal", "ivory"), ("neon_violet", "ivory"), ("umbra_black", "gold"))


def chip(k):
    a, b = CHIPS[k]
    m = Fine(6, 6, 1.2)
    x, y, z = m.xyz()
    d, q = np.hypot(x, y), np.arctan2(y, x)
    m.fill(d < 2.65, a)
    m.fill((d < 2.65) & (d > 1.75) & (np.mod(q * 8 / math.tau, 1) < 0.34), b)
    m.fill((d < 1.3) & (z > 0.7), b)
    m.fill((d < 0.8) & (z > 0.7), a)
    return m


def lever():
    m = Fine(8, 8, 26)
    x, y, z = m.xyz()
    d = np.hypot(x, y)
    m.fill((d < 2.6) & (z < 3), "gold2")
    m.fill((d < 0.9) & (z < 22), "steel")
    m.fill(x ** 2 + y ** 2 + (z - 22.4) ** 2 < 8, "red")
    return m


def moon():
    m = Fine(4, 4, 4)
    x, y, z = m.xyz()
    r = np.sqrt(x ** 2 + y ** 2 + (z - 1.6) ** 2)
    m.fill(r < 1.6, "white")
    m.fill((r < 1.6) & (np.sin(x * 3 + 1) * np.sin(y * 4) > 0.5), "ivory2")
    return m


PIPS = {1: ((0, 0),), 2: ((-1, -1), (1, 1)), 3: ((-1, -1), (0, 0), (1, 1)), 4: ((-1, -1), (1, -1), (-1, 1), (1, 1)),
        5: ((-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)), 6: ((-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1))}


def rock(k):
    """A lump of a meteor worn nearly square, embers for its pips."""
    a, b, c = (("rock2", "rock1", "rock3"), ("ore_grey", "steel2", "gunmetal2"))[k]
    m = Fine(9.75, 9.75, 9.75)
    x, y, z = m.xyz()
    z = z - 4.875
    rnd = np.random.default_rng(5 + k)
    r = (np.abs(x) ** 5 + np.abs(y) ** 5 + np.abs(z) ** 5) ** 0.2
    m.fill(r < 4.4 + 0.12 * np.sin(x * 2.1 + k) * np.sin(y * 2.7) * np.sin(z * 2.3 + 1), a)
    spot = rnd.random(m.g.shape)
    m.fill((m.g > 0) & (spot > 0.82), b)
    m.fill((m.g > 0) & (spot < 0.14), c)
    for face, (u, v, w) in {6: (x, y, z), 1: (x, y, -z), 4: (x, z, y), 3: (x, z, -y), 5: (y, z, x), 2: (y, z, -x)}.items():
        for p, q in PIPS[face]:
            d = np.hypot(u - p * 2.1, v - q * 2.1)
            m.fill((m.g > 0) & (d < 1.12) & (w > 3.2), "umbra_black")
            m.fill((m.g > 0) & (d < 0.85) & (w > 3.2), "lamp_amber")
    return m


MODELS = {"vx_seat_moon": moon, "vx_seat_rock_0": lambda: rock(0), "vx_seat_rock_1": lambda: rock(1), "vx_seat_lever": lever}
MODELS.update({"vx_seat_chip_%d" % k: (lambda k=k: chip(k)) for k in range(6)})


def main():
    want = sys.argv[1:]
    for n, fn in MODELS.items():
        if want and not any(n.startswith(w) or n[8:].startswith(w) for w in want):
            continue
        m = fn()
        top = int(np.nonzero(m.g.any((0, 1)))[0].max()) + 2
        m.g = np.pad(m.g, ((0, 0), (0, 0), (0, 1)))[:, :, :top]
        m.sz = top
        assert (m.sx + 2) * (top + 1) <= 16384, (n, m.sx, top)
        m.export(n, blend=False, preview=False)
        print("%-20s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
