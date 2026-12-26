"""What you see from your seat in the casino (godot/src/casino/seat.gd): the
rail of the table under your hands, chips, the shoe, the reactor, your glass,
your hands, and a reel machine from its stool. Run from the repo root, then a
Godot import:

    python3 art/voxel/pipeline/casino_seat.py [names or name starts]

Cells are a quarter of a voxel (0.375 world units), as fine as people's heads,
since all of it is close to your eyes. Sizes below are in world units; south
(-y) is towards you.

| model | what |
|---|---|
| vx_seat_rail | the padded edge of a table, 150 wide, brass and leather |
| vx_seat_chip_0..5 | one chip: the five values, and the black one |
| vx_seat_shoe | where the cards come from |
| vx_seat_gauge | the reactor's frame; its light is drawn in the game |
| vx_seat_glass | a drink |
| vx_seat_hand | your right hand on the rail (the left is it turned over) |
| vx_seat_reel_lo, vx_seat_reel_hi | an Ore Reels machine, desk and head |
| vx_seat_lever | its lever |
| vx_seat_bowl | the rim of the Orbit wheel, 59 across; the wheel itself is drawn in the game |
| vx_seat_star, vx_seat_moon | the star in its middle, and the ball |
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


def rail():
    m = Fine(150, 20, 6)
    x, y, z = m.xyz()
    bow = -1.0 + 3.0 * (x / 75) ** 2                  # it bends away round you
    d = y - bow
    m.fill((np.abs(d) < 7) & (z < 2.2), "bark2")
    pad = (np.abs(d + 0.4) / 6.2) ** 2.4 + (np.maximum(z - 1.2, 0) / 3.6) ** 2.2 < 1
    m.fill(pad, "bark")
    seam = pad & (np.abs(np.abs(d + 0.4) - 4.4) < 0.2) & (np.mod(x, 1.5) < 0.9)
    m.fill(seam, "gold")
    m.fill((d > 5.4) & (d < 6.8) & (z < 2.6), "gold2")
    m.fill((d > 5.8) & (d < 6.4) & (z < 3.0), "gold")
    m.fill((d < -5.8) & (d > -7) & (z < 1.5), "gold2")
    return m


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


def shoe():
    m = Fine(16, 22, 11)
    x, y, z = m.xyz()
    top = 4 + (y + 10) * 0.3
    m.fill((np.abs(x) < 6.4) & (np.abs(y) < 10) & (z < top), "corv_navy2")
    m.fill((np.abs(x) < 6.4) & (np.abs(x) > 5.4) & (np.abs(y) < 10) & (z < top + 0.8), "gold2")
    m.fill((np.abs(x) < 5) & (y > 1) & (y < 9) & (z < top + 0.4), "bark2")
    m.fill((np.abs(x) < 4.4) & (y < -8.6) & (y > -10.4) & (z < 3.4), "ivory")
    m.fill((np.abs(x) < 4.4) & (y < -8.6) & (y > -10.4) & (np.mod(z, 0.75) < 0.38) & (z < 3.4), "ivory2")
    m.fill((np.abs(x) < 6.4) & (y > 9.2) & (y < 10) & (z < top + 0.8), "gold")
    return m


def gauge():
    m = Fine(12, 12, 34)
    x, y, z = m.xyz()
    d = np.hypot(x, y)
    m.fill((d < 5.4) & (z < 1.5), "gold2")
    m.fill((d < 4.6) & (z < 3), "gunmetal")
    m.fill((d < 4.8) & (d > 4.2) & (z > 2.4) & (z < 3.2), "gold")
    m.fill((d < 2.5) & (z >= 3) & (z < 29), "umbra_black")
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        m.fill((np.hypot(x - 3.6 * math.cos(a), y - 3.6 * math.sin(a)) < 0.55) & (z > 2) & (z < 30), "gold")
    m.fill((d < 4.8) & (z >= 29) & (z < 31), "gunmetal")
    m.fill((d < 5) & (d > 4) & (z >= 29.6) & (z < 30.6), "gold")
    m.fill((d < 3 - (z - 31) * 0.8) & (z >= 31), "gold2")
    return m


def glass():
    m = Fine(8, 8, 10)
    x, y, z = m.xyz()
    d = np.hypot(x, y)
    m.fill((d < 2.7) & (z < 0.8), "ivory")
    m.fill((d < 2.3 + z * 0.06) & (z < 5.6), "copper")
    m.fill((d < 2.8 + z * 0.06) & (d > 2.2 + z * 0.06) & (z < 8.2) & (np.mod(np.arctan2(y, x) * 9 / math.tau, 1) < 0.24), "ivory")
    m.fill((d < 2.9 + z * 0.06) & (d > 2.3 + z * 0.06) & (z > 7.8) & (z < 8.4), "ivory")
    m.slab(-1.6, -1.2, 4.6, 0.4, 0.8, 6.6, "ivory2", 0.3)
    m.fill((np.hypot(x - 2.2, z - 8.4) < 1.6) & (np.abs(y) < 0.5), "gold")
    return m


def hand():
    """Palm down, fingers away from you, a cuff and the end of a sleeve."""
    m = Fine(14, 34, 8)
    x, y, z = m.xyz()

    def rod(a, b, r, mat, r2=None):
        a, b = np.asarray(a, float), np.asarray(b, float)
        v = b - a
        t = np.clip(((x - a[0]) * v[0] + (y - a[1]) * v[1] + (z - a[2]) * v[2]) / (v @ v), 0, 1)
        rr = r + ((r if r2 is None else r2) - r) * t
        m.fill((x - a[0] - t * v[0]) ** 2 + (y - a[1] - t * v[1]) ** 2 + ((z - a[2] - t * v[2]) * 1.25) ** 2 < rr ** 2, mat)
    rod((1.6, -17, 2.8), (0.4, -5, 2.8), 3.7, "corv_navy2", 3.0)
    rod((0.3, -5.6, 2.8), (0.2, -4.0, 2.8), 3.3, "gold2")
    rod((0.1, -3, 2.6), (0, 2.5, 2.5), 2.5, "umbra_black", 3.0)
    rod((-1.4, 1.5, 2.5), (1.5, 1.8, 2.5), 2.1, "umbra_black")
    for i, (dx, n) in enumerate(((-2.4, 5.2), (-0.85, 6.4), (0.75, 6.1), (2.25, 4.7))):
        rod((dx * 0.9, 3, 2.6), (dx * 1.12, 3 + n * 0.55, 2.9), 0.92, "umbra_black")
        rod((dx * 1.12, 3 + n * 0.55, 2.9), (dx * 1.16, 3 + n, 1.6), 0.86, "umbra_black", 0.72)
    rod((-2.0, -0.6, 2.3), (-4.4, 2.6, 1.7), 1.05, "umbra_black", 0.85)
    m.fill((np.abs(y - 2.9) < 0.5) & (z > 3.9) & (m.g > 0), "gunmetal2")
    return m


def reel_lo():
    """The desk: buttons, the coin tray, and a brass foot rail."""
    m = Fine(58, 34, 34)
    x, y, z = m.xyz()
    m.slab(-27, -6, 0, 27, 16, 34, "red_dark", 1.5)
    for s in (-1, 1):
        m.slab(s * 27 - 1.4, -8, 0, s * 27 + 1.4, 16, 34, "gold2", 0.8)
    m.slab(-23, -7, 3, 23, -5, 18, "bark2", 0.6)
    for i in range(12):                                   # a sunburst on its belly
        a = math.pi * (i + 0.5) / 12
        u = x * math.cos(a) + (z - 3) * math.sin(a)
        v = -x * math.sin(a) + (z - 3) * math.cos(a)
        m.fill((u > 6) & (u < 13.5) & (np.abs(v) < 0.35 + u * 0.03) & (y > -7.6) & (y < -6.6), "gold")
    m.fill((np.hypot(x, z - 3) < 5) & (z > 3) & (y > -8) & (y < -6.6), "lamp_amber")
    m.slab(-15, -13, 16.5, 15, -5, 19, "gold2", 1.0)      # the tray
    m.slab(-13.6, -11.8, 17.6, 13.6, -6, 20, "umbra_black", 0.5)
    top = 24 + (y + 14) * 0.42                            # the desk slopes up to the glass
    desk = (np.abs(x) < 27) & (y > -14) & (y < -1) & (z < top) & (z > top - 3.4)
    m.fill(desk, "umbra_black")
    m.fill(desk & (y < -13), "gold2")
    m.fill(desk & (np.abs(np.abs(x) - 25.6) < 0.4) & (z > top - 0.5), "gold")
    for i, (px, w, c) in enumerate(((15.5, 7.5, "neon_red"),)):
        q = (np.abs(x - px) < w) & (np.abs(y + 7.5) < 2.7)
        m.fill(q & (z >= top - 0.4) & (z < top + 0.5), "gunmetal")
        q = (np.abs(x - px) < w - 0.6) & (np.abs(y + 7.5) < 2.1)
        m.fill(q & (z >= top - 0.4) & (z < top + 1.3), c)
    return m


def reel_hi():
    """The head: a brass arch round the glass, lamps all along it, a star on top."""
    m = Fine(58, 26, 42)
    x, y, z = m.xyz()
    arch = 31.4 + 5.6 * np.sqrt(np.clip(1 - (x / 28) ** 2, 0, 1))
    body = (np.abs(x) < 27.6) & (y > -2) & (y < 12) & (z < arch)
    m.fill(body, "red_dark")
    rim = body & ((np.abs(x) > 25.4) | (z > arch - 2.4))
    m.fill(rim & (y < 0), "gold2")
    front = (np.abs(x) < 27.6) & (y > -3.6) & (y <= -2)
    edge = np.minimum(27.6 - np.abs(x), arch - z)
    m.fill(front & (edge > 0) & (edge < 2.6), "gold")
    run = np.where(np.abs(x) > 26, z, x)
    m.fill((y > -4.4) & (y <= -3.4) & (edge > 0.7) & (edge < 1.9) & (np.mod(run, 3) < 1.2), "lamp_white")
    win = (np.abs(x) < 22.6) & (z > 1.6) & (z < 26.4)
    m.fill((np.abs(x) < 24) & (z > 0.4) & (z < 27.6) & (y > -3.4) & (y < -1.6), "gold2")
    m.carve(win & (y < 3))
    m.fill(win & (y >= 3) & (y < 4), "umbra_black")
    m.fill((np.abs(x) < 20) & (z > 28.8) & (z < 34.4) & (y > -3) & (y < -1.6), "umbra_black")      # the pot's lights
    m.fill((np.abs(x) < 20.8) & (z > 28.2) & (z < 35) & (y > -2.4) & (y < -1.6) & ~((np.abs(x) < 20) & (z > 28.8) & (z < 34.4)), "gold")
    return m


def lever():
    m = Fine(8, 8, 26)
    x, y, z = m.xyz()
    d = np.hypot(x, y)
    m.fill((d < 2.6) & (z < 3), "gold2")
    m.fill((d < 0.9) & (z < 22), "steel")
    m.fill(x ** 2 + y ** 2 + (z - 22.4) ** 2 < 8, "red")
    return m


def bowl():
    m = Fine(60, 60, 4.2)
    x, y, z = m.xyz()
    d, a = np.hypot(x, y), np.arctan2(y, x)
    h = 1.2 + 2.6 * np.clip((d - 27) / 1.6, 0, 1) - 1.4 * np.clip((d - 28.4) / 1.2, 0, 1) ** 2
    m.fill((d > 27) & (d < 29.6) & (z < h), "bark2")
    m.fill((d > 27) & (d < 29.6) & (z < h) & (z > h - 0.8) & (np.mod(a * 48 / math.tau, 1) < 0.5), "bark")
    m.fill((np.abs(d - 27.1) < 0.45) & (z < 1.9), "gold")
    m.fill((np.abs(d - 29.5) < 0.3) & (z < 1.2), "gold2")
    for i in range(12):                                   # lamps let into the wood
        q = (i + 0.5) * math.tau / 12
        m.fill((np.hypot(x - 28.4 * math.cos(q), y - 28.4 * math.sin(q)) < 0.75) & (z > 2) & (z < 4.1), "lamp_amber")
    return m


def star():
    """On a brass spindle, in two rings."""
    m = Fine(20, 20, 17)
    x, y, z = m.xyz()
    d = np.hypot(x, y)
    m.fill(d < 5.5 - z * 1.7, "gold2")
    m.fill((d < 0.9) & (z < 8), "gold")
    r = np.sqrt(d ** 2 + (z - 8.6) ** 2)
    n = np.sin(x * 1.9 + 3 * np.sin(z * 0.9)) * np.sin(y * 1.7 + 2 * np.sin(x)) * np.sin(z * 2.1)
    m.fill(r < 4.6, "lamp_amber")
    m.fill((r < 4.6) & (n > 0.18), "ember")
    m.fill((r < 4.6) & (n < -0.2), "lamp_white")
    for t, c in ((0.42, "gold"), (-0.7, "gold2")):
        m.fill((np.abs(r - 8.0) < 0.34) & (np.abs(y * math.sin(t) + (z - 8.6) * math.cos(t)) < 0.34), c)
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


MODELS = {"vx_seat_bowl": bowl, "vx_seat_star": star, "vx_seat_moon": moon, "vx_seat_rock_0": lambda: rock(0), "vx_seat_rock_1": lambda: rock(1),
          "vx_seat_rail": rail, "vx_seat_shoe": shoe, "vx_seat_gauge": gauge, "vx_seat_glass": glass, "vx_seat_hand": hand,
          "vx_seat_reel_lo": reel_lo, "vx_seat_reel_hi": reel_hi, "vx_seat_lever": lever}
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
