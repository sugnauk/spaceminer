"""The living FISH TANKS of eight stations, each with the fish of its own
worlds (godot/src/stations/fish_tank.gd TANKS). A tank is put together from
layers, so everything in it moves and every station dresses its own:

    vx_ft_tank*           stand and sea bed (paint 3 = stand, 4 = sand): a
                          wooden cabinet, _iron a riveted one, _pale a smooth one
    vx_ft_back_*          what stands behind the water: open, rocks, stars, ice
    vx_ft_<plant>_0..4    plants in five poses, bent west to bent east
    vx_ft_<coral>         corals and stones that stand still
    vx_ft_c_*             centrepieces
    vx_ft_<fish>_0..n     fish, facing east, in swimming poses
    vx_ft_bubble_*, vx_ft_flake   air and food
    vx_ft_glass           the water itself (material "aqua", see-through in
                          voxel.gdshader, paint slot = its colour) in its
                          frame, drawn over all of the above

Run from the repo root:  python3 art/voxel/pipeline/fish_tank.py [names...] [--fast]

Built like atelier.py: fine voxels (half a world voxel), x = east, +y =
north, seen from the south. W, D, BED and TOP below are the inside of the
tank; fish_tank.gd has the same numbers.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

M = V.M
TAU = math.tau
W, D = 84, 24          # inside, in fine voxels
BED, TOP = 24, 66      # the sea bed and the water line


class Grid(V.Model):
    def fill(self, mask, mat, **kw):
        return super().fill(np.broadcast_to(mask, self.g.shape), mat, **kw)


def model(sx, sy, sz):
    m = Grid(sx, sy, sz)
    m.extra["fine"] = 0.5
    return m


def noise(shape, seed):
    return np.random.RandomState(seed).rand(*shape)


def smooth2(sx, sy, scale, seed):
    """Smooth noise 0..1 over a floor."""
    r = np.random.RandomState(seed).rand(int(sx / scale) + 3, int(sy / scale) + 3)
    X, Y = np.meshgrid(np.arange(sx) / scale, np.arange(sy) / scale, indexing="ij")
    i, j = X.astype(int), Y.astype(int)
    f, h = X - i, Y - j
    f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
    return (r[i, j] * (1 - f) + r[i + 1, j] * f) * (1 - h) + (r[i, j + 1] * (1 - f) + r[i + 1, j + 1] * f) * h


# ------------------------------------------------------------ the tank


def stand_wood(m, x, y, z):
    m.fill((np.abs(x) < 42) & (np.abs(y) < 13) & (z < 3), "dark")
    m.fill((np.abs(x) < 44) & (np.abs(y) < 14.5) & (z >= 3) & (z < 20), "orange")
    face = (y < -13.5) & (z >= 4) & (z < 19)
    for k in range(4):                                  # doors, proud of the carcass
        c = -33 + 22 * k
        m.fill(face & (np.abs(x - c) > 9.9) & (np.abs(x - c) < 11.1), "dark")
        m.fill((np.abs(x - c) < 7) & (y < -13.5) & (z >= 7) & (z < 16) & ((np.abs(x - c) > 6) | (z < 8) | (z >= 15)), "gunmetal2")
        s = 1 if k % 2 == 0 else -1
        m.fill((np.abs(x - c - 8 * s) < 0.6) & (y < -13.5) & (z >= 9) & (z < 14), "brass")


def stand_iron(m, x, y, z):
    """Plate and girders, with the pump and its pipes showing between them."""
    m.fill((np.abs(x) < 44) & (np.abs(y) < 14.5) & (z < 2), "gunmetal2")
    m.fill((np.abs(x) < 42) & (np.abs(y) < 11) & (z >= 2) & (z < 17), "dark")
    for c in (-41, -14, 14, 41):                        # posts with a foot and a gusset
        m.fill((np.abs(x - c) < 2.6) & (np.abs(y) < 14.5) & (z >= 2) & (z < 17), "orange")
        m.fill((np.abs(x - c) < 4.6 - np.abs(z - 9.5) * -0.35) & (np.abs(np.abs(z - 9.5) - 6.5) < 1.1) & (np.abs(y) < 14.5), "orange", only_empty=True)
        for zz in (4, 9, 14):
            m.fill((np.abs(x - c) < 0.9) & (y < -13.5) & (np.abs(z - zz - 0.5) < 0.6), "steel")
    m.fill((np.abs(x) < 44) & (np.abs(y) < 14.5) & (z >= 16) & (z < 20), "orange")
    m.fill((np.floor(x / 4.0) % 2 == 0) & (np.abs(x) < 43) & (y < -13.5) & (z >= 17) & (z < 18), "steel2")
    for zz, c in ((6, "copper"), (10, "steel2")):       # pipes across the bays
        m.fill((np.abs(x) < 42) & (np.hypot(y + 12, z - zz) < 1.5), c, only_empty=True)
    m.cylinder((-27, -9, 9), 4.4, 6, "y", "gunmetal")   # the pump, its gauge lit
    m.fill((np.hypot(x + 27, z - 9) < 2.0) & (y < -11) & (y > -13), "neon_amber")
    m.fill((np.abs(x - 27) < 6) & (y < -11) & (y > -13) & (np.abs(z - 9) < 4) & (np.floor(z) % 2 == 0), "gunmetal")


def stand_pale(m, x, y, z):
    """One smooth body, narrower at the foot, with a line of light under the glass."""
    foot = np.clip(z / 14.0, 0, 1) ** 0.6
    m.fill((np.abs(x) < 34 + 10 * foot) & (np.abs(y) < 9.5 + 5 * foot) & (z < 20), "orange")
    m.fill((np.abs(x) < 34) & (np.abs(y) < 9.5) & (z < 1), "dark")
    m.fill((np.abs(x) < 43) & (np.abs(y) > 13) & (z >= 17) & (z < 18), "helix_cyan", only_solid=True)
    for c in (-22, 0, 22):                              # joints in the shell
        m.fill((np.abs(x - c) < 0.6) & (y < 0) & (z >= 1) & (z < 16), "gunmetal2", only_solid=True)


def build_tank(stand=stand_wood):
    m = model(W + 6, D + 6, 34)
    x, y, z = m._grid()
    stand(m, x, y, z)
    m.fill((np.abs(x) < 45) & (np.abs(y) < 15) & (z >= 20) & (z < 22), "steel2")
    # the sea bed, higher at the back and in one corner
    h = 24.2 + 3.2 * smooth2(m.sx, m.sy, 11.0, 4) + (y[:, :, 0].clip(-12, 12) + 12) * 0.09 + (x[:, :, 0] > 14) * 1.0
    bed = (np.abs(x) < W / 2) & (np.abs(y) < D / 2) & (z >= 22) & (z < h[:, :, None])
    m.fill(bed, "orange2")
    r = np.random.RandomState(8)
    for _ in range(26):                                 # pebbles and shells
        px, py = r.uniform(-40, 40), r.uniform(-11, 11)
        i, j = int(px + m.cx), int(py + m.cy)
        c = r.choice(["rock1", "rock4", "ivory", "ivory2", "rock2"])
        s = r.uniform(0.9, 1.9)
        m.ellipsoid((px, py, h[i, j]), (s, s, s * 0.8), c)
    return m


def back_base():
    m = model(W, 2, TOP - 22)
    return m, *m._grid()


def build_back_open():
    """Open water: light above, dark below."""
    m, x, y, z = back_base()
    m.fill(z > 0, "corv_navy")
    n = noise(m.g.shape, 2)
    k = z / m.sz + (n - 0.5) * 0.12
    m.fill(k > 0.35, "blue2")
    m.fill(k > 0.72, "blue")
    return m


def build_back_rocks():
    """A reef wall of ledges and holes."""
    m = model(W, 6, TOP - 22)
    x, y, z = m._grid()
    a = smooth2(m.sx, m.sz, 7.0, 5)
    b = smooth2(m.sx, m.sz, 3.0, 6)
    d = 1.5 + 5.0 * (0.65 * a + 0.35 * b) - 0.05 * np.arange(m.sz)[None, :]
    m.fill(y > 3 - d[:, None, :], "rock3")
    n = noise(m.g.shape, 7)
    front = (m.g != 0)
    m.g[front & (n < 0.2)] = M["soot"]
    m.g[front & (np.repeat(a[:, None, :], m.sy, 1) > 0.66)] = M["rock2"]
    m.g[front & (np.repeat(b[:, None, :], m.sy, 1) < 0.24)] = M["dark"]
    moss = front & (np.repeat(b[:, None, :], m.sy, 1) > 0.72)
    m.g[moss & (n < 0.6)] = M["pine2"]
    return m


def build_back_stars():
    """A night sky with a nebula across it, seen through the water."""
    m, x, y, z = back_base()
    m.fill(z > 0, "umbra_black2")
    a = smooth2(m.sx, m.sz, 9.0, 11)
    band = np.exp(-((np.arange(m.sz)[None, :] - 22 - 7 * np.sin(np.arange(m.sx) * 0.07)[:, None]) / 9.0) ** 2) * (0.5 + a)
    n = noise((m.sx, m.sz), 12)
    band = band + (n - 0.5) * 0.16
    for lim, c in ((0.38, "oru_indigo2"), (0.6, "oru_plum2"), (0.82, "oru_plum"), (1.02, "oru_orchid")):
        m.g[np.repeat((band > lim)[:, None, :], 2, 1)] = M[c]
    st = noise((m.sx, m.sz), 13)
    m.g[np.repeat((st > 0.982)[:, None, :], 2, 1)] = M["helix_white"]
    m.g[np.repeat((st > 0.995)[:, None, :], 2, 1)] = M["lamp_white"]
    return m


def build_back_ice():
    """The underside of a glacier: tall blue faces, cracks with light in them."""
    m = model(W, 6, TOP - 22)
    x, y, z = m._grid()
    r = np.random.RandomState(15)
    edges = np.cumsum(r.randint(4, 10, 20)) - W / 2.0
    col = np.searchsorted(edges, np.arange(m.sx) - W / 2.0)
    deep = r.uniform(1.2, 5.6, 32)[col]
    tone = r.randint(0, 3, 32)[col]
    zz = np.arange(m.sz)
    d = deep[:, None] + 0.8 * np.sin(zz[None, :] * 0.17 + col[:, None] * 2.0)
    body = y > 3 - d[:, None, :]
    for i, c in enumerate(("ice_deep", "blue", "blue2")):
        m.fill(body & (tone[:, None, None] == i), c)
    n = noise((m.sx, m.sz), 16)
    m.g[np.repeat((np.abs((zz[None, :] * 0.6 + col[:, None] * 5) % 17 - 3) < 0.7)[:, None, :], m.sy, 1) & (m.g != 0)] = M["helix_white2"]
    m.g[np.repeat((n > 0.96)[:, None, :], m.sy, 1) & (m.g != 0)] = M["helix_white"]
    m.g[np.repeat((np.roll(col, 1) != col)[:, None, None] & (zz[None, None, :] < 30), m.sy, 1) & (m.g != 0)] = M["helix_cyan"]
    return m


def build_glass():
    """The water, one see-through block, and the frame round it."""
    m = model(W + 6, D + 6, TOP + 8)
    x, y, z = m._grid()
    m.fill((np.abs(x) < W / 2) & (np.abs(y) < D / 2) & (z >= 22) & (z < TOP), "aqua")
    edge = (np.abs(x) < 44) & (np.abs(y) < 14) & ((np.abs(x) > W / 2) | (np.abs(y) > D / 2))
    m.fill(edge & (z >= 22) & (z < 23), "steel2")
    m.fill(edge & (z >= TOP) & (z < TOP + 2), "steel")
    corner = (np.abs(x) > W / 2 - 0.5) & (np.abs(x) < 44) & (np.abs(y) > D / 2 - 0.5) & (np.abs(y) < 14)
    m.fill(corner & (z >= 22) & (z < TOP + 2), "steel")
    # the lamp over the back of the tank
    for s in (-1, 1):
        m.fill((np.abs(x - s * 34) < 1.5) & (y > 11) & (y < 14) & (z >= TOP + 2) & (z < TOP + 5), "gunmetal")
    m.fill((np.abs(x) < 38) & (y > 7.5) & (y < 13.5) & (z >= TOP + 4) & (z < TOP + 7), "gunmetal")
    m.fill((np.abs(x) < 36) & (y > 7) & (y < 8.5) & (z >= TOP + 4) & (z < TOP + 6), "lamp_white")
    return m


# ------------------------------------------------------------ plants


def bend(pose, t):
    """How far a stem leans at t (0 foot .. 1 tip) in pose 0..4."""
    a = (pose - 2) / 2.0
    return a * 3.4 * t * t + math.sin(t * 5.0 + a * 1.6) * 0.9 * t


def build_kelp(p):
    m = model(16, 9, 32)
    x, y, z = m._grid()
    for s, (sx, sy, hh, ph) in enumerate(((-2.5, 1, 30, 0.0), (2, -1, 23, 1.0), (0.5, 2, 26, 2.0))):
        for k in range(hh):
            cx = sx + bend(p, k / hh) + math.sin(k * 0.35 + ph) * 0.6
            m.fill((np.hypot(x - cx, y - sy) < 0.9) & (z >= k) & (z < k + 1), "leaf2")
            if k > 3 and k % 4 == s:                      # broad blades, left and right
                d = 1 if (k // 4) % 2 else -1
                for q in range(4):
                    m.fill((np.abs(x - cx - d * (q + 1)) < 0.6) & (np.abs(y - sy) < (1.2 if q < 3 else 0.6)) & (np.abs(z - k - 0.5 - q * 0.5) < 0.8), "leaf3" if q > 1 else "leaf1")
    return m


def build_fern(p):
    """A feathery red weed."""
    m = model(16, 11, 20)
    x, y, z = m._grid()
    for (sx, sy, hh) in ((-3, 0, 14), (1, 2, 18), (3.5, -2, 12)):
        for k in range(hh):
            cx = sx + bend(p, k / hh) * 0.8
            w = 2.6 * math.sin(math.pi * min(1.0, (k + 2) / hh))
            on = (np.abs(x - cx) < 0.5 + (w if k % 2 else 0.2)) & (np.abs(y - sy) < 0.6) & (z >= k) & (z < k + 1)
            m.fill(on, "oru_orchid" if k > hh * 0.6 else "st_wine" if k < 3 else "red2")
    return m


def build_grass(p):
    m = model(20, 9, 13)
    x, y, z = m._grid()
    r = np.random.RandomState(3)
    for b in range(15):
        sx, sy, hh = r.uniform(-6.5, 6.5), r.uniform(-3, 3), r.randint(6, 13)
        c = r.choice(["leaf3", "leaf1", "ter_tip"])
        for k in range(hh):
            cx = sx + bend(p, k / hh) * 0.7 + (sx * 0.22) * k / hh
            m.fill((np.abs(x - cx) < 0.55) & (np.abs(y - sy) < 0.55) & (z >= k) & (z < k + 1), c)
    return m


def build_lumen(p):
    """Glow stalks: dark stems with lit bulbs."""
    m = model(18, 9, 28)
    x, y, z = m._grid()
    for (sx, sy, hh, c) in ((-3.5, 1, 20, "neon_cyan"), (0.5, 2, 25, "neon_violet"), (3, -1, 14, "neon_cyan"), (-1, -2, 9, "neon_pink")):
        for k in range(hh):
            cx = sx + bend(p, k / hh)
            m.fill((np.hypot(x - cx, y - sy) < 0.75) & (z >= k) & (z < k + 1), "st_teal" if k % 5 else c)
        m.ellipsoid((sx + bend(p, 1.0), sy, hh), (1.9, 1.9, 2.1), c)
    return m


def build_anemone(p):
    m = model(17, 13, 12)
    x, y, z = m._grid()
    m.ellipsoid((0, 0, 0), (4.5, 4, 5), "oru_plum")
    for k in range(16):
        a = k * 2.399
        d = 1.0 + 3.0 * math.sqrt(k / 16.0)
        for q in range(6):
            f = q / 5.0
            cx = math.cos(a) * d * (1 + f * 0.5) + bend(p, f) * 0.6
            cy = math.sin(a) * d * 0.8 * (1 + f * 0.4)
            m.fill((np.hypot(x - cx, y - cy) < 0.8) & (z >= 4 + q) & (z < 5 + q), "neon_pink" if q == 5 else "oru_lilac" if q > 2 else "oru_orchid")
    return m


# ------------------------------------------------------------ corals, stones


def build_coral_fan():
    m = model(20, 5, 20)
    x, y, z = m._grid()

    def limb(cx, cz, a, l, w):
        if l < 2:
            return
        for k in range(int(l)):
            px, pz = cx + math.cos(a) * k, cz + math.sin(a) * k
            m.fill((np.hypot(x - px, z - pz) < w) & (np.abs(y) < max(w, 0.8)), "fabric_rust" if l > 5 else "rust")
        ex, ez = cx + math.cos(a) * l, cz + math.sin(a) * l
        limb(ex, ez, a + 0.5, l * 0.68, w * 0.8)
        limb(ex, ez, a - 0.45, l * 0.72, w * 0.8)
    limb(0, 0, math.pi / 2, 7, 1.3)
    return m


def build_coral_brain():
    m = model(15, 13, 9)
    x, y, z = m._grid()
    m.ellipsoid((0, 0, 0), (7, 6, 8), "corv_gold")
    g = np.sin(x * 1.3 + 1.7 * np.sin(y * 0.8)) + np.sin(z * 1.5 + x * 0.4)
    m.fill(g > 0.7, "corv_gold2", only_solid=True)
    return m


def build_coral_tube():
    m = model(15, 11, 17)
    x, y, z = m._grid()
    for (cx, cy, h, r) in ((-3, 1, 15, 2.2), (1.5, 2, 11, 2), (4, -1, 8, 1.8), (-0.5, -2.5, 6, 1.7), (-5, -2, 9, 1.5)):
        d = np.hypot(x - cx, y - cy)
        m.fill((d < r) & (z < h), "blue")
        m.fill((d < r + 0.4) & (z >= h - 1) & (z < h), "helix_cyan")
        m.fill((d < r - 1) & (z >= h - 2), 0)
        m.fill((d < r - 1) & (z >= h - 3) & (z < h - 2), "corv_navy2")
    return m


def build_stones():
    m = model(26, 13, 16)
    x, y, z = m._grid()
    for (c, r, k) in (((-7, 1, 2), (5, 4.5, 9), "rock3"), ((6, 1, 2), (6, 5, 6), "rock2"), ((0, 2, 11), (10, 3.2, 2.6), "rock1"), ((1, -3, 0), (3, 2.5, 3), "rock4")):
        m.ellipsoid(c, r, k)
    n = noise(m.g.shape, 21)
    m.fill(n < 0.18, "rock4", only_solid=True)
    h = m.heights()
    for i, j in zip(*np.nonzero(h)):
        if n[i, j, 0] < 0.55 and h[i, j] > 5:
            m.g[i, j, h[i, j] - 1] = M["leaf1"] if n[i, j, 1] < 0.6 else M["leaf3"]
    return m


def build_icicles():
    """Needles of clear ice grown up from the bed."""
    m = model(20, 13, 26)
    x, y, z = m._grid()
    for (cx, cy, h, r, lx) in ((-1, 1, 24, 2.7, 0.10), (-5, -1, 14, 2.1, -0.22), (4.5, 0, 17, 2.2, 0.2), (1.5, -3, 9, 1.8, 0.05), (-3, 3.5, 18, 1.7, -0.08)):
        w = r * (1 - z / h)
        dx, dy = x - cx - z * lx, y - cy
        on = (z < h) & (np.abs(dx) + np.abs(dy) * 0.8 < w * 1.3 + 0.35)
        m.fill(on, "ice_blue")
        m.fill(on & (dx > w * 0.35), "ice_deep")
        m.fill(on & (np.abs(dx + w * 0.4) < 0.6), "helix_white")
    return m


# ------------------------------------------------------------ centrepieces


def build_c_cog():
    """A great gear out of the first foundry, half sunk in the sand."""
    m = model(36, 14, 24)
    x, y, z = m._grid()
    d, a = np.hypot(x, z - 7), np.arctan2(z - 7, x)
    teeth = np.where(np.cos(a * 14) > 0.1, 15.5, 12.8)
    lean = np.abs(y + (z - 7) * 0.12) < 2.8
    m.fill((d < teeth) & (d > 9.2) & lean, "gunmetal")
    m.fill((d < 4.6) & (np.abs(y + (z - 7) * 0.12) < 3.8), "gunmetal2")
    for k in range(6):
        t = np.abs(np.sin(a - k * math.pi / 3)) * d
        m.fill((t < 1.5) & (np.cos(a - k * math.pi / 3) > 0) & (d < 10) & (np.abs(y + (z - 7) * 0.12) < 1.9), "gunmetal", only_empty=True)
    m.fill((d < 1.9) & (np.abs(y) < 5), "brass")
    n = noise(m.g.shape, 73)
    m.fill(n < 0.2, "rusty", only_solid=True)
    m.fill((d > 9) & (n > 0.93), "copper", only_solid=True)
    h = m.heights()
    for i, j in zip(*np.nonzero(h)):
        if n[i, j, 0] < 0.3:
            m.g[i, j, h[i, j] - 1] = M["ter_moss"]
    return m


def build_c_wreck():
    """A little freighter, broken in two and grown over."""
    m = model(42, 18, 19)
    x, y, z = m._grid()
    for side, tilt, dx in ((-1, 0.32, -10), (1, -0.18, 10)):
        u = x - dx
        zz = z - 6 + u * tilt
        hull = (np.abs(u) < 9) & (np.abs(y) < 5.5 - 0.25 * np.clip(u * side, 0, 9)) & (np.abs(zz) < 4.2)
        torn = noise(m.g.shape, 40 + side) * 2.5 + 7
        hull &= ~((u * -side) > torn)
        m.fill(hull, "steel2")
        m.fill(hull & (np.floor(u) % 5 == 0), "gunmetal")
        m.fill(hull & (np.abs(zz - 1.4) < 0.7), "red2")
        m.fill(hull & (np.abs(y) < 4) & (np.abs(zz) < 3) & (u * -side > 5), "dark")
        if side > 0:
            m.fill((np.abs(u - 4) < 3) & (np.abs(y) < 3) & (zz >= 4) & (zz < 8), "steel")
            m.fill((np.abs(u - 4) < 2.2) & (y < -2) & (y > -3) & (zz >= 5) & (zz < 7), "neon_amber")
        else:
            for cy in (-3, 3):
                m.fill((np.hypot(y - cy, zz) < 2.2) & (u < -8) & (u > -11), "gunmetal2")
    for (bx, by, bz, a, b) in ((-1, 2, 3, 2.2, "gunmetal"), (1, -2, 2, 1.8, "steel2"), (0, 5, 2, 2.4, "gunmetal2"), (-2, -5, 1, 1.6, "rusty"), (3, -7, 1, 1.3, "gunmetal")):
        m.fill((np.abs(x - bx) < a) & (np.abs(y - by) < a * 0.8) & (z < bz + a), b, only_empty=True)
    n = noise(m.g.shape, 44)
    h = m.heights()
    grown = smooth2(m.sx, m.sy, 4.0, 45)
    for i, j in zip(*np.nonzero(h)):
        if grown[i, j] > 0.6 and n[i, j, 0] < 0.8:
            m.g[i, j, h[i, j] - 1] = M["leaf1" if n[i, j, 1] < 0.7 else "ter_moss"]
    return m


def build_c_ruins():
    m = model(40, 14, 24)
    x, y, z = m._grid()
    for cx, h in ((-15, 20), (-5, 20), (6, 20), (15, 9)):
        d = np.hypot(x - cx, y)
        m.fill((np.abs(x - cx) < 3.4) & (np.abs(y) < 3.4) & (z < 2), "ivory2")
        m.fill((d < 2.4) & (z < h - 2), "ivory")
        m.fill((d < 2.4) & (d > 1.6) & (np.floor(np.arctan2(y, x - cx) * 2.5) % 2 == 0) & (z < h - 2), "ivory2")
        if h == 20:
            m.fill((np.abs(x - cx) < 3.4) & (np.abs(y) < 3.4) & (z >= 18) & (z < 20), "ivory2")
    m.fill((x > -19) & (x < 9.5 - (z - 20)) & (np.abs(y) < 3.6) & (z >= 20) & (z < 23), "ivory")
    m.fill((x > -18) & (x < 6) & (y < -3) & (y > -4) & (z >= 21) & (z < 22) & (np.floor(x) % 3 > 0), "neon_cyan2")
    m.cylinder((9, -4, 2), 2.2, 9, "x", "ivory2")
    n = noise(m.g.shape, 51)
    h = m.heights()
    for i, j in zip(*np.nonzero(h)):
        if n[i, j, 0] < 0.35:
            m.g[i, j, h[i, j] - 1] = M["ter_moss"]
    return m


def build_c_vent():
    """A black smoker: a little volcano with a lit throat."""
    m = model(24, 18, 17)
    x, y, z = m._grid()
    d = np.hypot(x, y * 1.25)
    ang = np.arctan2(y, x)
    r = 10.5 - z * 0.62 + 0.9 * np.sin(ang * 5 + z * 0.3)
    m.fill((d < r) & (z < 15), "rock3")
    n = noise(m.g.shape, 61)
    m.fill(n < 0.25, "soot", only_solid=True)
    m.fill((d < 2.4) & (z >= 11), 0)
    m.fill((d < 2.4) & (z >= 10) & (z < 12), "neon_amber")
    vein = (np.abs(np.sin(ang * 2.5 + z * 0.22)) < 0.16) & (z > 3) & (d > r - 1.6)
    m.fill(vein, "fire_orange", only_solid=True)
    m.fill(vein & (n > 0.6), "fire_yellow", only_solid=True)
    return m


def build_c_helmet():
    """An old pressure helmet, a home for something small."""
    m = model(18, 16, 17)
    x, y, z = m._grid()
    m.ellipsoid((0, 0, 8), (7.5, 7, 7.5), "brass")
    m.fill((np.hypot(x, y) < 7.4) & (z < 3), "copper")
    m.fill((np.hypot(x, z - 8.5) < 4.4) & (y < -4.6), "copper")
    m.fill((np.hypot(x, z - 8.5) < 3.4) & (y < -4.6), "dark")
    m.fill((np.hypot(x, z - 8.5) < 3.4) & (y < -4.6) & (np.abs(x) < 0.5), "copper", only_solid=True)
    for s in (-1, 1):
        m.fill((np.hypot(y, z - 9) < 2.2) & (x * s > 6), "copper", only_solid=True)
    m.fill((np.abs(x) < 1.2) & (np.abs(y) < 2) & (z >= 14), "copper")
    n = noise(m.g.shape, 71)
    m.fill(n < 0.1, "teal2", only_solid=True)
    return m


# ------------------------------------------------------------ fish

# body: half length, half width, half height; tail; colours
FISH = {
    "guppy": dict(L=5, B=1.5, H=2.4, a="fire_orange", b="corv_gold", fin="fire_yellow", stripe=None, tail=4, th=3.2),
    "tetra": dict(L=5, B=1.2, H=1.9, a="corv_navy", b="st_haze2", fin="st_haze", stripe="neon_red", tail=3, th=1.8),
    "angel": dict(L=5, B=1.2, H=4.6, a="helix_white", b="helix_white2", fin="corv_gold", stripe="bars", tail=3.5, th=3),
    "koi": dict(L=8, B=2.4, H=2.8, a="helix_white", b="helix_white", fin="ivory", stripe="patch", tail=5, th=3.4),
    "lantern": dict(L=6, B=3.0, H=4.2, a="oru_plum2", b="oru_plum3", fin="oru_lilac2", stripe="lamp", tail=3, th=3),
    "minnow": dict(L=6, B=1.3, H=1.7, a="helix_white", b="helix_white2", fin="red", stripe="line", tail=3, th=2.2),
    "glassfin": dict(L=5, B=1.2, H=2.6, a="oru_pale", b="helix_white", fin="oru_orchid", stripe="bones", tail=3.5, th=2.6),
    "cod": dict(L=10, B=3.2, H=3.6, a="corv_navy", b="helix_white", fin="corv_navy2", stripe="speck", tail=5, th=3),
    "coin": dict(L=4.4, B=1.0, H=4.2, a="gold", b="gold2", fin="corv_gold2", stripe="coin", tail=2.5, th=2.2),
    "rustback": dict(L=9, B=3.8, H=3.0, a="fabric_rust", b="ivory", fin="copper", stripe="plates", tail=4, th=2.4),
    "fold": dict(L=6, B=1.6, H=3.0, a="helix_white", b="oru_pale", fin="neon_violet", stripe="fold", tail=4, th=3.4),
    "bream": dict(L=7, B=1.8, H=3.8, a="corv_gold", b="helix_white", fin="fabric_rust", stripe="scales", tail=4, th=3),
}


def build_fish(k, pose):
    f = FISH[k]
    L, B, H = f["L"], f["B"], f["H"]
    m = model(2 * int(L + f["tail"]) + 6, 2 * int(B) + 10, 2 * int(H) + 8)
    x, y, z = m._grid()
    c = m.sz / 2.0
    a = (pose - 1)                                       # -1, 0, 1: the tail's side
    # the whole body snakes a little, the tail most
    s = np.clip((L * 0.4 - x) / (L * 1.4 + f["tail"]), 0, 1.2)
    yy = y - a * 2.6 * s * s
    zz = z - c
    # nose blunt, tail end narrow
    u = x / L
    t = np.clip(1 - u * u, 0, 1) ** 0.5 * np.where(u < 0, 1 - 0.35 * np.abs(u), 1.0)
    body = (np.abs(u) <= 1) & ((yy / (B * t + 0.25)) ** 2 + (zz / (H * t + 0.25)) ** 2 <= 1)
    # tail and fins, thin
    q = (-L * 0.8 - x) / f["tail"]
    tail = (q >= 0) & (q <= 1) & (np.abs(yy) < 0.6) & (np.abs(zz) < 0.8 + f["th"] * q) & ~((q > 0.65) & (np.abs(zz) < 1.2 * q))
    dorsal = (np.abs(yy) < 0.6) & (x > -L * 0.6) & (x < L * 0.35) & (np.abs(zz) < H * t + min(1.8, 0.6 * H) * np.clip((L * 0.45 - x) / L, 0, 1) + 0.4)
    m.fill(dorsal, f["fin"])
    m.fill(tail, f["fin"])
    m.fill(body, f["a"])
    m.fill(body & (zz < -H * 0.25), f["b"])
    st = f["stripe"]
    if st == "bars":
        for bx in (-2.6, 0.6, 3.2):
            m.fill(body & (np.abs(x - bx) < 0.7), "umbra_black")
        m.fill(dorsal & ~body & (np.abs(zz) > 2), "corv_gold")
    elif st == "patch":
        g = np.sin(x * 0.55 + 0.8) + 0.6 * np.sin(yy * 1.1 + x * 0.3)
        m.fill(body & (g > 0.35) & (zz > -1.2), "fire_orange")
        m.fill(body & (g < -1.05) & (zz > 0), "umbra_black")
    elif st == "line":
        m.fill(body & (np.abs(zz - 0.3) < 0.6), "helix_cyan")
        m.fill(body & (zz > H * 0.5), "corv_navy")
    elif st == "bones":                                  # you can see right through to them
        m.fill(body & (np.abs(zz) < 0.6) & (x < L * 0.5), "helix_white")
        m.fill(body & (np.floor(x) % 2 == 0) & (np.abs(zz) < H * 0.6) & (x < L * 0.3), "helix_white")
        m.fill(body & (np.hypot(x - L * 0.25, zz + 0.8) < 1.1), "oru_orchid")
    elif st == "speck":
        n = noise(m.g.shape, 82)
        m.fill(body & (zz > -0.6) & (n < 0.2), "helix_cyan")
        m.fill(body & (np.abs(zz + 0.4) < 0.5), "helix_white")
        m.fill((np.abs(yy) < 0.6) & (np.abs(x - L * 0.8) < 0.7) & (zz < -H * 0.45) & (zz > -H * 0.45 - 2.2), "st_haze")
    elif st == "coin":
        m.fill(body & (np.abs(np.hypot(x, zz) - 2.9) < 0.5), "corv_gold2")
        m.fill(body & (np.abs(x - 0.2) < 0.7) & (np.abs(zz) < 1.6), "corv_gold2")
    elif st == "plates":                                 # armour, a plate over the next
        m.fill(body & (np.abs((x + 20) % 3.0 - 0.5) < 0.6) & (zz > -1), "gunmetal")
        m.fill(body & (zz > H * 0.62), "copper")
        for s_ in (-1, 1):
            m.fill((np.abs(x - L * 0.95) < 1.6) & (np.abs(y - s_ * 1.8) < 0.6) & (np.abs(zz + 1.4) < 0.6), "copper", only_empty=True)
    elif st == "fold":                                   # the same fish twice, a little apart
        k2 = np.abs(np.sin(x * 0.8 + zz * 0.9))
        m.fill(body & (k2 < 0.3), "neon_violet")
        m.fill(body & (np.abs(x) < 0.6), "neon_cyan")
        m.fill((q >= 0.2) & (q <= 1) & (np.abs(np.abs(yy) - 1.6) < 0.6) & (np.abs(zz) < 0.8 + f["th"] * q) & (np.abs(zz) > 1.6 * q), "neon_cyan", only_empty=True)
    elif st == "scales":
        m.fill(body & ((np.floor(x) + np.floor(zz)) % 3 == 0) & (zz > -1.5), "fire_orange")
        m.fill(body & (np.abs(x - L * 0.45) < 0.6), "fabric_rust")
    elif st == "lamp":
        n = noise(m.g.shape, 81)
        m.fill(body & (n < 0.1), "oru_lilac2")
        m.fill(body & (x > L * 0.35) & (np.abs(zz + 1.2) < 0.6), "ivory")
        for i in range(5):
            m.fill((np.hypot(x - L * 0.3 - i, zz - H - 0.6 - math.sin(i * 0.7) * 1.8) < 0.7) & (np.abs(y) < 0.6), "oru_lilac")
        m.fill((np.hypot(np.hypot(x - L * 0.3 - 5, y), zz - H - 0.4) < 1.5), "neon_amber")
    elif st:
        m.fill(body & (zz > -0.2) & (zz < 1.1), "neon_cyan")
        m.fill(body & (zz < -0.2) & (x < 0.5), st)
    if k == "guppy":
        m.fill(body & (np.abs(x - 1.5) < 0.6), "helix_white")
    eye = body & (np.abs(x - L * 0.55) < (1.1 if k in ("koi", "lantern", "angel", "cod", "rustback", "bream") else 0.6)) & (np.abs(zz - H * 0.2) < 0.9)
    m.fill(eye & (np.abs(yy) > B * t * 0.45), "umbra_black2")
    return m


def build_eel(p):
    """A cinder eel: black and long, with the fire showing between its scales."""
    m = model(34, 14, 9)
    x, y, z = m._grid()
    u = (14 - x) / 28.0                                  # 0 at the nose
    cy = 3.2 * np.sin(u * TAU * 1.15 - p * TAU / 4) * np.clip(u * 1.6, 0.15, 1)
    r = 1.9 * np.clip(1.15 - u, 0.12, 1) ** 0.7
    on = (u >= 0) & (u <= 1) & (np.hypot((y - cy), (z - 4) * 0.85) < r)
    m.fill((u > 0.2) & (u <= 1) & (np.abs(y - cy) < 0.6) & (np.abs(z - 4) < r + 1.3), "st_wine")
    m.fill(on, "soot")
    m.fill(on & (np.floor(x + z) % 4 == 0) & (z < 5), "fire_orange")
    m.fill(on & (np.floor(x) % 4 == 2) & (z < 3), "fire_yellow")
    m.fill(on & (np.abs(x - 12) < 0.6) & (z >= 4) & (z < 5) & (np.abs(y - cy) > 0.8), "fire_yellow")
    return m


def build_ray(p):
    """A manta: wings up, level, down."""
    m = model(26, 30, 14)
    x, y, z = m._grid()
    a = p - 1
    lift = 7 + a * 5.0 * (np.abs(y) / 13.0) ** 1.6
    half = 7.5 * (1 - (np.abs(y) / 14.0) ** 1.25)
    wing = (np.abs(y) < 13.5) & (x < half * 0.75 + 1) & (x > -half * 0.8 + np.abs(y) * -0.1) & (np.abs(z - lift) < 0.55 + 1.6 * np.exp(-(y / 3.2) ** 2))
    m.fill(wing, "corv_navy")
    m.fill(wing & (z < lift), "st_haze2")
    m.fill(wing & (np.abs(np.hypot(x + 0.5, np.abs(y) - 6) - 2) < 0.7) & (z > lift - 0.5), "neon_cyan")
    m.fill((np.abs(y) < 0.6) & (x < -5) & (np.abs(z - 7) < 0.6), "corv_navy2")
    for s in (-1, 1):
        m.fill((np.abs(y - s * 2.5) < 0.7) & (x > 5) & (x < 9) & (np.abs(z - 6.8) < 0.7), "corv_navy")
    return m


def build_jelly(p):
    """A moon jelly in four beats of its bell."""
    m = model(18, 18, 24)
    x, y, z = m._grid()
    r = (6.4, 5.6, 4.6, 5.6)[p]
    h = (4.0, 5.0, 6.4, 5.2)[p]
    d = np.hypot(x, y)
    bell = ((d / r) ** 2 + ((z - 15) / h) ** 2 <= 1) & (z >= 15)
    m.fill(bell, "oru_lilac")
    m.fill(bell & (z < 16), "neon_violet")
    m.fill(bell & (np.abs(np.hypot(np.abs(x) - 2, np.abs(y) - 2)) < 1.1) & (z > 15 + h * 0.55), "neon_pink")
    for k in range(9):
        a = k * TAU / 9
        l = 9 + (k * 5) % 5 + p % 2
        for q in range(l):
            w = r * 0.78 * (1 - q * 0.03) + 0.7 * math.sin(q * 0.8 + p * 1.57 + k)
            m.fill((np.hypot(x - math.cos(a) * w, y - math.sin(a) * w) < 0.62) & (z >= 14 - q) & (z < 15 - q), "oru_lilac" if q % 3 else "neon_violet")
    for q in range(8):
        m.fill((np.hypot(x - math.sin(q + p * 1.57) * 0.7, y) < 1.5 - q * 0.1) & (z >= 14 - q) & (z < 15 - q), "oru_pale")
    return m


def build_seahorse(p):
    m = model(14, 8, 20)
    x, y, z = m._grid()
    pts = [(1.5, 17), (0.5, 15.5), (-0.8, 13), (-1.2, 10.5), (-0.4, 8), (0.8, 6), (1.2, 4), (0.4, 2.4), (-0.8, 2), (-1.2, 3.2)]
    rs = [1.7, 1.5, 1.9, 2.2, 2.0, 1.5, 1.2, 1.0, 0.8, 0.7]
    for i in range(len(pts) - 1):
        for q in np.linspace(0, 1, 5):
            px, pz = (pts[i][k] * (1 - q) + pts[i + 1][k] * q for k in (0, 1))
            r = rs[i] * (1 - q) + rs[i + 1] * q
            m.fill(np.sqrt((x - px) ** 2 + (y * 1.15) ** 2 + (z - pz) ** 2) < r, "corv_gold" if i % 2 else "ter_flower")
    m.fill((x > 2) & (x < 5.5) & (np.abs(y) < 0.7) & (np.abs(z - 16.6) < 0.8), "corv_gold")
    m.fill((np.abs(x - 1) < 0.6) & (np.abs(y) < 0.7) & (z > 18) & (z < 20), "fire_orange")
    m.fill((np.abs(x - 2.1) < 0.6) & (np.abs(y) > 0.9) & (np.abs(y) < 1.7) & (np.abs(z - 17.5) < 0.6), "umbra_black2")
    w = 3.4 if p else 2.4
    m.fill((x < -2) & (x > -2 - w) & (np.abs(y) < 0.6) & (np.abs(z - 11 - (0.8 if p else -0.4)) < 2.2 - (np.abs(x + 2) * 0.35)), "fire_yellow")
    return m


def build_crab(p):
    m = model(20, 16, 9)
    x, y, z = m._grid()
    # walks sideways: its front looks south
    m.ellipsoid((0, 0, 4), (4.6, 3.6, 2.4), "red")
    m.fill((z > 5) & (noise(m.g.shape, 91) < 0.25), "fire_orange", only_solid=True)
    for s in (-1, 1):
        for k in range(3):
            up = (k + (s > 0) + p) % 2
            bx, by = s * (5 + k * 0.4), 2.4 - k * 2.0
            m.fill((np.abs(x - bx) < 1.4) & (np.abs(y - by) < 0.6) & (np.abs(z - 3.5 - up) < 0.7), "red2")
            m.fill((np.abs(x - bx - s * 1.8) < 0.7) & (np.abs(y - by) < 0.6) & (z >= up) & (z < 4), "red2")
        m.fill((np.abs(x - s * 5.4) < 1) & (y < -2) & (y > -5) & (np.abs(z - 4) < 0.8), "red2")
        m.ellipsoid((s * 5, -5.6, 4.4 + (p if s > 0 else 1 - p)), (1.9, 1.7, 1.5), "red")
        m.fill((np.abs(x - s * 1.5) < 0.6) & (y < -2.4) & (y > -3.6) & (z >= 5) & (z < 8), "umbra_black2")
    return m


# ------------------------------------------------------------ air and food


def build_bubble(r):
    n = int(r * 2 + 2)
    m = model(n, n, n)
    m.ellipsoid((0, 0, n / 2.0), (r, r, r), "vapour")
    if r > 1:
        m.fill((np.hypot(*(q for q in (m._grid()[0] + 0.5, m._grid()[1] - 0.5))) < 0.8) & (m._grid()[2] > n / 2.0 + r - 1.2), "helix_white", only_solid=True)
    return m


def build_flake():
    m = model(2, 2, 1)
    m.g[0, 0, 0] = m.g[1, 1, 0] = M["fire_yellow"]
    m.g[1, 0, 0] = M["rust"]
    return m


MODELS = {
    "tank": build_tank, "tank_iron": lambda: build_tank(stand_iron), "tank_pale": lambda: build_tank(stand_pale), "back_ice": build_back_ice, "icicles": build_icicles, "c_cog": build_c_cog,
    "glass": build_glass, "back_open": build_back_open, "back_rocks": build_back_rocks, "back_stars": build_back_stars,
    "coral_fan": build_coral_fan, "coral_brain": build_coral_brain, "coral_tube": build_coral_tube, "stones": build_stones,
    "c_wreck": build_c_wreck, "c_ruins": build_c_ruins, "c_vent": build_c_vent, "c_helmet": build_c_helmet,
    "bubble_0": lambda: build_bubble(0.8), "bubble_1": lambda: build_bubble(1.4), "bubble_2": lambda: build_bubble(2.1), "flake": build_flake,
}
for _k, _fn in (("kelp", build_kelp), ("fern", build_fern), ("grass", build_grass), ("lumen", build_lumen), ("anemone", build_anemone)):
    for _p in range(5):
        MODELS["%s_%d" % (_k, _p)] = lambda fn=_fn, p=_p: fn(p)
for _k in FISH:
    for _p in range(3):
        MODELS["%s_%d" % (_k, _p)] = lambda k=_k, p=_p: build_fish(k, p)
for _k, _n, _fn in (("ray", 3, build_ray), ("eel", 4, build_eel), ("jelly", 4, build_jelly), ("seahorse", 2, build_seahorse), ("crab", 2, build_crab)):
    for _p in range(_n):
        MODELS["%s_%d" % (_k, _p)] = lambda fn=_fn, p=_p: fn(p)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a.replace("vx_ft_", "") for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        mdl = MODELS[n]()
        man = mdl.export("vx_ft_" + n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (mdl.sx, mdl.sy, mdl.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
