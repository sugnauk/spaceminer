"""Galaxy at Large: what a capital is edged with and its one landmark
(planets/city_form.gd says where it all stands), at the block size of the
people beside it. The housing is city_houses.py.

Run from the repo root:
    python3 art/voxel/pipeline/city_edges.py [names...]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces. Sizes are in world voxels as ever; a piece the game draws
larger (SCALE: city_form.gd BIG for a landmark, _edge() for a post) is made of
cells that much smaller, so that every block comes out half a voxel in the city.

| Model | Size | What |
|---|---|---|
| vx_cb_rim_<edge>, _v2 | 16x16 | one tile of the city's edge |
| vx_cb_post_<edge> | | stands every few tiles along it |
| vx_cb_furnace | 112x92x120 | the Great Furnace |
| vx_cb_light | 34x34x130 | harbour light |
| vx_cb_catcher | 40x40x120 | wind tower |
| vx_cb_spire, _v2, _v3 | | giant crystals (the last two only out in the country) |
| vx_cb_still | 60x50x90 | the marsh city's purifier |

Edges: bank, quay, crater, dome, fort, crystal.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402

TAU = math.tau
MARK, POST = 1.7, 1.6
SCALE = {"rim": 1.0, "post": POST, "post_dome": 1.25, "spire_v2": 1.0, "spire_v3": 1.0}      # the rest: MARK


def hash_of(s):
    return sum(ord(c) * (i + 3) for i, c in enumerate(s))


class Piece(finer.Model):
    """A finer.Model of any cell size that only looks at the cells a shape can reach."""

    def near(self, lo, hi):
        half = np.array((self.sx * self.f / 2, self.sy * self.f / 2, 0.0))
        a = np.clip(np.floor((np.asarray(lo, float) + half) / self.f) - 1, 0, None).astype(int)
        b = np.minimum(np.ceil((np.asarray(hi, float) + half) / self.f) + 1, self.g.shape).astype(int)
        b = np.maximum(a, b)
        X, Y, Z = (np.arange(p, q) * self.f + self.f / 2 - h for p, q, h in zip(a, b, half))
        return self.g[tuple(slice(p, q) for p, q in zip(a, b))], X[:, None, None], Y[None, :, None], Z[None, None, :]

    def put(self, g, on, mat, only_empty=False, only_solid=False):
        if only_empty:
            on = on & (g == 0)
        if only_solid:
            on = on & (g != 0)
        g[np.broadcast_to(on, g.shape)] = finer.mat_id(mat)
        return self

    def box(self, x0, y0, z0, x1, y1, z1, mat, **kw):
        g, X, Y, Z = self.near((x0, y0, z0), (x1, y1, z1))
        return self.put(g, (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1) & (Z >= z0) & (Z <= z1), mat, **kw)

    def ellipsoid(self, c, r, mat, **kw):
        g, X, Y, Z = self.near([p - q for p, q in zip(c, r)], [p + q for p, q in zip(c, r)])
        return self.put(g, ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2 <= 1, mat, **kw)

    def dot(self, x, y, z, mat, r=0.4):
        return self.ellipsoid((x, y, z), (r, r, r), mat)

    def tube(self, x, y, z0, z1, r, mat, r2=None, inner=0.0, **kw):
        """An upright round body, r at its foot and r2 at its top."""
        big = max(r, r if r2 is None else r2)
        g, X, Y, Z = self.near((x - big, y - big, z0), (x + big, y + big, z1))
        rr = r if r2 is None else r + (r2 - r) * np.clip((Z - z0) / max(z1 - z0, 1e-6), 0, 1)
        d = np.hypot(X - x, Y - y)
        return self.put(g, (d <= rr) & (d >= inner) & (Z >= z0) & (Z <= z1), mat, **kw)

    def studs(self, x, y, r, z, n, mat="bare_metal", s=0.45):
        for k in range(n):
            a = (k + 0.5) * TAU / n
            if math.sin(a) < 0.35:                               # nobody sees the north side
                self.dot(x + math.cos(a) * r, y + math.sin(a) * r, z, mat, s)

    def band(self, x, y, r, z0, z1, mat, n=0, bolt="bare_metal"):
        """A hoop round a body of radius r, its rims rolled, bolts on it."""
        self.tube(x, y, z0, z1, r, mat)
        self.tube(x, y, z0 + 0.5, z1 - 0.5, r + 0.5, mat)
        if n:
            self.studs(x, y, r + 0.6, (z0 + z1) / 2, n, bolt)

    def masonry(self, lo, hi, along, deep, h, w, tones, joint, seed=1, half=0.3, first=0.0):
        """Dressed stone on what stands between lo and hi: along(X, Y) is the
        way round it, deep(X, Y, Z) how far in from the face. Courses h high of
        blocks w long, the joints cut in and `joint` at the back of them."""
        g, X, Y, Z = self.near(lo, hi)
        U, D = np.broadcast_to(along(X, Y), g.shape), np.broadcast_to(deep(X, Y, Z), g.shape)
        zz = np.broadcast_to(Z, g.shape) - lo[2] - first
        row = np.floor(zz / h).astype(int)
        u = U + (row % 2) * w / 2
        col = np.floor(u / w).astype(int)
        inside = (Z >= lo[2]) & (Z <= hi[2]) & (g > 0) & (D < 3 * self.f)
        gap = (np.abs(zz - np.round(zz / h) * h) < half) | (np.abs(u - np.round(u / w) * w) < half)
        pick = (col * 7919 + row * 104729 + seed * 31) % 97 % len(tones)
        for i, t in enumerate(tones):
            self.put(g, inside & (pick == i), t)
        self.put(g, inside & gap, joint)
        self.put(g, inside & gap & (D < self.f), 0)
        return self


def model(name, sx, sy, sz):
    key = next((k for k in ("post_dome", "spire_v2", "spire_v3", "rim", "post") if name.startswith(k)), "")
    return Piece(sx, sy, sz, 0.5 / SCALE.get(key, MARK))


def flat(y):
    """masonry() on a south face that stands at y."""
    return dict(along=lambda X, Y: X, deep=lambda X, Y, Z: Y - y)


def ground(m, top, amp, mats, seed, inset=0.0):
    """Rock or rubble over the whole piece: stones of one tone each, no two
    columns' worth of speckle."""
    n = finer.noise3((m.sx, m.sy, 1), 5 / m.f, seed)[:, :, 0] * 2 - 1
    k = finer.noise3((m.sx, m.sy, 1), 1.6 / m.f, seed + 1)[:, :, 0] * 2 - 1
    tone = finer.noise3(m.g.shape, 3.2 / m.f, seed + 2)
    H = top + n * amp + k * amp * 0.3
    X, Y, Z = m._grid()
    on = Z < H[:, :, None]
    m.fill(on, mats[0])
    m.fill(on & (tone > 0.56), mats[1])
    return H


def thin_out(m, rx, ry, y, seed):
    """No square of rubble: it ends in an uneven round."""
    X, Y, _ = m._grid()
    n = finer.noise3((m.sx, m.sy, 1), 7 / m.f, seed)[:, :, 0] - 0.5
    m.g[np.hypot(X / rx, (Y - y) / ry)[:, :, 0] + 0.16 * n > 0.97] = 0


def shard(m, x, y, z0, h, r, mat, lean=(0.0, 0.0), core="cyan"):
    """A six-sided crystal: a lit and a shaded side, bright edges, light in its seams."""
    far = r + max(abs(lean[0]), abs(lean[1])) * h + 1
    g, X, Y, Z = m.near((x - far, y - far, z0), (x + far, y + far, z0 + h))
    t = np.clip((Z - z0) / h, 0, 1)
    dx, dy = X - x - lean[0] * (Z - z0), Y - y - lean[1] * (Z - z0)
    a = np.maximum(np.abs(dx), np.maximum(np.abs(dx * 0.5 + dy * 0.87), np.abs(dx * 0.5 - dy * 0.87)))
    rr = np.where(t < 0.72, r * (1 - 0.12 * t), r * 0.9136 * (1 - (t - 0.72) / 0.28))
    body = (Z >= z0) & (a <= rr)
    side = "oru_lilac2" if mat != "oru_lilac2" else "oru_plum"
    m.put(g, body, mat)
    m.put(g, body & (dx > rr * 0.35), side)
    m.put(g, body & (np.abs(dx + rr * 0.2) < 0.3) & (Z > z0 + h * 0.1), "oru_pale")                     # the edge that catches the light
    m.put(g, body & (np.abs(t - 0.72 - dx / r * 0.02) < 0.35 / h) & (dx < rr * 0.35), "oru_pale")       # where the point begins
    step = 13.0
    wave = (Z - z0) % step - step / 2 + dx * 0.7
    deep = a > rr - m.f * 1.2
    m.put(g, body & (np.abs(wave) < max(0.36, m.f * 0.75)), core)                                       # a seam of light
    m.put(g, body & deep & (np.abs(wave - 2.6) < 0.2) & (np.abs(dx) < rr * 0.7), side)                         # a flaw beside it


# ------------------------------------------------------------- the city's edge

def leaves(m, rnd, x, y, z, r, mats=("leaf2", "leaf1", "leaf3")):
    """A small bush: a dark heart and clumps of leaf, lighter up."""
    m.ellipsoid((x, y, z), (r * 0.8, r * 0.8, r * 0.8), mats[0])
    for k in range(int(14 * r)):
        a, h = k * 2.4, rnd.uniform(-0.5, 1.0)
        w = math.sqrt(max(0.0, 1 - h * h)) * r
        q = rnd.uniform(0.5, 0.95)
        m.ellipsoid((x + math.cos(a) * w, y + math.sin(a) * w, z + h * r), (q, q, q * 0.7), mats[min(2, max(0, int((h + 0.5) * 2)))])


def rim_bank(m, v, rnd):
    """A planted parapet: a kerb of concrete on a dark footing with a line of light."""
    m.box(-8, -7.5, 0, 8, 8, 6, "gunmetal2")
    m.box(-8, -8, 0, 8, -7, 1.5, "gunmetal")
    m.box(-8, -7.5, 3.5, 8, -7, 5.5, "dark")
    m.box(-8, -7.5, 4, 8, -7, 5, "cyan_dim")
    for x in (-8, 0):
        m.box(x, -7.5, 1.5, x + 0.5, -7, 6, "dark")
    m.box(-8, -8, 6, 8, 8, 8, "ter_conc2")
    m.box(-8, -7.5, 7.5, 8, 7.5, 8, "ter_conc")
    m.box(-0.25, -8, 6, 0.25, 8, 8, "gunmetal")
    m.box(-7, -5.5, 6.5, 7, 5.5, 8.5, 0)
    m.box(-7, -5.5, 6, 7, 5.5, 7.5, "ter_soil")
    for k in range(7 if v == 0 else 4):
        x, y = -5.6 + (k * 4.3) % 11.4, rnd.uniform(-4, 4)
        leaves(m, rnd, x, y, 8.6 + rnd.uniform(0, 1.6), rnd.uniform(1.7, 2.5))
    for k in range(13):                                          # blades standing out of it
        x, y, a = rnd.uniform(-6, 6), rnd.uniform(-4.6, 4.6), rnd.uniform(0, TAU)
        m.bar((x, y, 7.5), (x + math.cos(a) * 1.4, y + math.sin(a) * 1.4, rnd.uniform(11, 14.5)), 0.5, rnd.choice(("leaf1", "leaf3")), 0.3)
    for k in range(4):                                           # and hanging over the front
        x = -6 + k * 3.7 + rnd.uniform(-0.8, 0.8)
        z = 8.4
        while z > 8 - rnd.uniform(2, 5.5):
            m.ellipsoid((x + math.sin(z * 1.3) * 0.5, -8.0, z), (0.8, 0.6, 0.6), rnd.choice(("leaf2", "leaf1")))
            z -= 0.8
        m.bar((x, -4.5, 8.4), (x, -8, 8.6), 0.6, "leaf2")
    if v:
        for k in range(5):
            m.dot(rnd.uniform(-5.5, 5.5), rnd.uniform(-4, 2), 11.5, "ter_flower", 0.7)


def rim_quay(m, v, rnd):
    m.box(-8, -8, 0, 8, 8, 6, "ter_conc2")
    m.box(-8, -7.5, 5.5, 8, 8, 6, "ter_conc")
    m.box(-8, -8, 4.5, 8, -7.5, 5, "gunmetal2")                  # an iron edge let into it
    H = 1.6 + 1.2 * np.sin(np.arange(m.sx) * 0.33) * np.sin(np.arange(m.sx) * 0.12 + v)
    g, X, Y, Z = m.near((-8, -8, 0), (8, -7, 5))                 # weed as high as the tide comes
    m.put(g, (g > 0) & (Z < np.interp(X.ravel(), np.linspace(-8.5, 8.5, m.sx), H)[:, None, None]), "ter_moss")
    m.box(-0.25, -8, 0, 0.25, 8, 6, "gunmetal")
    for x in (-6, 2):                                            # timber fenders, strapped on
        m.box(x, -9, 0, x + 3, -8, 5.5, "bark")
        m.box(x + 1.25, -9, 0, x + 1.75, -8.5, 5.5, "bark2")
        m.box(x, -9, 3.5, x + 3, -8.5, 4.5, "opt_iron")
        for q in (0.5, 2.5):
            m.dot(x + q, -9, 4, "bare_metal", 0.45)
    if v:                                                        # a bollard, a rope round it
        m.tube(0, 0, 6, 7, 4, "opt_iron")
        for k in range(6):
            m.dot(math.cos(k * TAU / 6) * 3.3, math.sin(k * TAU / 6) * 3.3, 7.1, "bare_metal", 0.5)
        m.tube(0, 0, 7, 10, 2.6, "opt_iron", r2=2.1)
        m.tube(0, 0, 10, 12, 2.4, "opt_yellow2", r2=3.4)
        m.tube(0, 0, 11.5, 12.5, 2.6, "opt_yellow2")
        for z in (7.7, 8.7):
            m.tube(0, 0, z, z + 0.6, 3.1, "fabric_oat2", inner=1.5)
        m.bar((2.8, -1.5, 8), (6, -4, 6.4), 0.5, "fabric_oat2")
        for r in (2.4, 1.3):
            m.tube(5, -5, 6, 6.6, r, "fabric_oat2", inner=r - 0.6)
    else:                                                        # the rail
        for x in (-6.5, 6.5):
            m.box(x - 1, -1.5, 6, x + 1, 0.5, 6.5, "gunmetal")
            m.tube(x, -0.5, 6, 13, 0.55, "steel2")
        m.bar((-8, -0.5, 9.4), (8, -0.5, 9.4), 0.5, "steel2")
        m.bar((-8, -0.5, 12.6), (8, -0.5, 12.6), 0.8, "opt_yellow2")
        for x in (-6.5, 6.5):
            m.box(x - 0.75, -1.5, 11.5, x + 0.75, 0.5, 12, "steel2")


def rim_crater(m, v, rnd):
    """A lip of old lava: beds of it one on another, still hot in the cracks."""
    top = 46 if v == 0 else 38
    n = finer.noise3((m.sx, m.sy, 1), 6 / m.f, 5 + v)[:, :, 0] * 2 - 1
    k = finer.noise3((m.sx, m.sy, 1), 2.2 / m.f, 15 + v)[:, :, 0] * 2 - 1
    X, Y, Z = m._grid()
    H = np.round((top + n * 7 + k * 3) / 1.5) * 1.5              # broken off in steps
    bed = Z + (n[:, :, None] * 2.4)
    b = np.floor(bed / 5.5).astype(int)
    crag = finer.noise3(m.g.shape, 3 / m.f, 25 + v) * 2.6
    crag = np.round((crag + (b % 2) * 0.7) / 0.5) * 0.5          # every bed stands a little out or in
    crag = np.where(Z < 3, 0, crag)
    on = (Z < H[:, :, None]) & (Y > -9 + crag)
    m.fill(on, "ter_basalt")
    m.fill(on & (b % 3 == 1), "ter_scorch")
    m.fill(on & (b % 3 == 2), "smoke")
    m.fill(on & (np.abs(bed % 5.5) < 0.35), "ter_scorch")
    front = on.argmax(axis=1)                                    # first solid row from the south
    for c in range(3):                                           # cracks, light a little way in
        x, z, dx = c * 5 - 5 + rnd.uniform(-1.2, 1.2), 0.25, 0.0
        while z < 32 - 5 * v:
            dx = max(-0.9, min(0.9, dx + rnd.uniform(-0.45, 0.45)))
            x = max(-8, min(8, x + dx * 0.4))
            wide = 0.6 - z * 0.01
            for i in range(max(0, int((x - wide + 9) / m.f)), min(m.sx, int((x + wide + 9) / m.f) + 1)):
                q = int(z / m.f)
                j = front[i, q]
                m.g[i, j, q] = 0
                m.g[i, j + 1:j + 3, q] = finer.M["fire_orange" if z < 13 else "fire_deep"]
            z += m.f


def rim_crystal(m, v, rnd):
    ground(m, 5, 2.5, ("ter_rego3", "oru_stone"), 3 + v)
    for k in range(5):
        shard(m, rnd.uniform(-6, 6), rnd.uniform(-6, 6), 2, rnd.uniform(20, 56), rnd.uniform(2.4, 4.2), "oru_lilac" if k % 2 else "teal", (rnd.uniform(-0.14, 0.14), rnd.uniform(-0.1, 0.1)), "umbra_seam")
    for k in range(6):                                           # young ones at their feet
        a = k * 1.1 + v
        shard(m, math.cos(a) * 7, math.sin(a) * 7, 2, rnd.uniform(5, 10), rnd.uniform(0.9, 1.4), ("oru_lilac", "teal")[k % 2], (math.cos(a) * 0.3, math.sin(a) * 0.2), "umbra_seam")


SANDSTONE = ("ter_sand",) * 4 + ("fabric_oat2",)


def merlon(m, x0, x1, y0, y1, z0, z1):
    m.box(x0, y0, z0, x1, y1, z1 - 1.5, "ter_sand")
    m.box(x0 - 0.5, y0 - 0.5, z1 - 1.5, x1 + 0.5, y1 + 0.5, z1 - 0.5, "fabric_oat")
    m.box(x0, y0, z1 - 0.5, x1, y1, z1, "fabric_oat")
    m.box(x0, y0, z0 + 4, x1, y0 + 0.5, z0 + 4.5, "ter_dirt")
    m.box((x0 + x1) / 2 - 0.25, y0, z0, (x0 + x1) / 2 + 0.25, y0 + 0.5, z0 + 4, "ter_dirt")


def arch(m, x, y, z0, z1, w, frame, light, deep=1.5):
    """A window let into the south face at y: round head, stone round it, a bar down the middle."""
    r = w / 2
    g, X, Y, Z = m.near((x - r - 1.5, y - 1, z0 - 1.5), (x + r + 1.5, y + deep + 1, z1 + 1.5))
    dx = np.abs(X - x)

    def shape(q):
        return (dx <= r + q) & (Z >= z0 - q) & ((Z <= z1 - r) | (dx ** 2 + (Z - z1 + r) ** 2 <= (r + q) ** 2))
    m.put(g, shape(1.0) & (Y >= y - 0.5) & (Y <= y + deep), frame)
    m.put(g, shape(0) & (Y <= y + deep), 0)
    m.put(g, shape(0) & (Y > y + deep), light)
    bars = shape(0) & ((dx < 0.3) | (np.abs(Z - (z0 + z1) / 2) < 0.3)) & (Y > y + deep - 0.6) & (Y <= y + deep)
    m.put(g, bars, "wood_warm2")
    m.box(x - r - 1.5, y - 1, z0 - 1.5, x + r + 1.5, y + 0.5, z0 - 0.5, frame)      # the sill


def rim_fort(m, v, rnd):
    m.box(-8, -8, 0, 8, 8, 57, "ter_sand")
    m.masonry((-8, -8, 0), (8, -7, 57), h=6, w=8, tones=SANDSTONE, joint="ter_dirt", seed=3 + v, half=0.26, **flat(-8))
    for _ in range(4):                                           # corners knocked off in time
        x, z = -8 + 4 * rnd.randrange(1, 4), 6 * rnd.randrange(1, 9)
        m.ellipsoid((x, -8, z), (rnd.uniform(0.7, 1.4), 0.7, rnd.uniform(0.6, 1.2)), 0)
    m.box(-8, -8, 0, 8, -7.5, 1.5, "ter_dirt")
    m.box(-8, -8.5, 57, 8, 8, 59, "fabric_oat2")
    m.box(-8, -8, 59, 8, 8, 60, "fabric_oat2")
    m.box(-8, -5, 60, 8, 5, 60.5, "ter_dirt")                    # the walk, flagged
    for x in range(-8, 8, 4):
        m.box(x, -5, 60, x + 0.5, 5, 60.5, "ter_dirt2")
    m.box(-8, -0.25, 60, 8, 0.25, 60.5, "ter_dirt2")
    for x0, x1 in ((-7.5, -3), (2, 6.5)):                        # battlements
        merlon(m, x0, x1, -8, -5, 60, 70)
        merlon(m, x0, x1, 5, 8, 60, 70)
    if v:
        arch(m, 0, -8, 27, 40, 6, "fabric_oat", "window_dim")


def rim_dome(m, v, rnd):
    m.box(-8, -7.5, 0, 8, 8, 7.5, "white2")
    m.box(-8, -8, 0, 8, -7, 2, "steel2")
    m.box(-8, -7.5, 2.5, 8, -7, 4.5, "gunmetal")
    m.box(-8, -7.5, 3, 8, -7, 4, "cyan_dim")
    m.box(-8, -8, 6, 8, 8, 7.5, "white")
    m.box(-8, -7.5, 7.5, 8, 7.5, 8, "white")
    m.box(-0.25, -8, 2, 0.25, -6.5, 8, "steel2")
    m.box(-8, -3, 8, 8, 3, 9, "gunmetal")                        # the seal the panes stand in
    m.box(-8, -1.5, 9, 8, 1.5, 39, "glass")
    for x in (-8, 0):
        m.box(x, -3, 8, x + 1, 3, 40, "steel")
        m.box(x + 0.25, -3.5, 9, x + 0.75, -3, 39, "steel2")
        for z in (11, 21, 26.5, 36.5):
            m.dot(x + 0.5, -3.4, z, "bare_metal", 0.5)
    m.box(-8, -2.5, 23, 8, 2.5, 24, "steel")
    m.box(-8, -3, 38.5, 8, 3, 39.5, "gunmetal")
    m.box(-8, -3.5, 39.5, 8, 3.5, 41, "white2")
    m.box(-8, -3, 41, 8, 3, 42, "white")
    if v:                                                        # snow blown up against the sill
        for x, y, w, d, h in ((-1, -5, 6, 2.6, 3.2), (3.5, -5.4, 3.6, 1.9, 2.0), (-5, -5.2, 2.4, 1.8, 1.6)):
            m.ellipsoid((x, y, 7.5), (w, d, h), "white")
        for x in (-6, -4.5, 2, 5):
            m.box(x, -8, 5 + (x % 2) * 0.5, x + 1, -7.5, 7.5, "white")


# ------------------------------------------------------------------- the posts

def post_bank(m):
    """A tall lamp on a planter's block."""
    m.box(-7, -7, 0, 7, 7, 7, "gunmetal2")
    for s in (-1, 1):
        m.box(s * 3.5 - 2.6, -7, 1.5, s * 3.5 + 2.6, -6.6, 5.8, 0)
        m.box(s * 3.5 - 2.6, -6.6, 1.5, s * 3.5 + 2.6, -6.2, 5.8, "gunmetal")
        for z in (2.1, 5.2):
            for q in (-2.0, 2.0):
                m.dot(s * 3.5 + q, -6.6, z, "bare_metal", 0.35)
    m.box(-7.4, -7.4, 6.6, 7.4, 7.4, 8.2, "steel2")
    m.box(-6.8, -6.8, 8.2, 6.8, 6.8, 8.8, "steel2")
    m.tube(0, 0, 8.8, 10.4, 3.4, "opt_iron", r2=2.2)
    m.studs(0, 0, 2.9, 9.3, 8, s=0.4)
    m.tube(0, 0, 9, 54, 1.5, "opt_iron", r2=1.2)
    for z in (20, 36):
        m.tube(0, 0, z - 0.6, z + 2.6, 2.1, "gunmetal")
        m.tube(0, 0, z, z + 2, 2.9, "steel2")
        m.studs(0, 0, 3, z + 1, 8, s=0.35)
    for sx, sy in ((-1, 0), (1, 0), (0, -1)):                    # brackets under the lantern
        m.bar((sx * 1, sy * 1, 47.5), (sx * 4, sy * 4, 52), 0.45, "steel2")
    m.box(-5, -5, 51.6, 5, 5, 53, "steel2")
    m.box(-4.4, -4.4, 53, 4.4, 4.4, 54, "gunmetal")
    m.box(-3.5, -3.5, 54, 3.5, 3.5, 61, "window_dim")
    m.box(-1.5, -3.9, 54, 1.5, 3.9, 61, "lamp_amber")
    for x in (-3.7, 3.7):
        for y in (-3.7, 3.7):
            m.box(x - 0.45, y - 0.45, 54, x + 0.45, y + 0.45, 61, "gunmetal2")
    m.box(-4, -4.1, 57.2, 4, 4.1, 57.7, "gunmetal2")
    m.box(-5, -5, 61, 5, 5, 62.2, "steel2")
    m.box(-4, -4, 62.2, 4, 4, 63.2, "gunmetal")
    m.box(-2.4, -2.4, 63.2, 2.4, 2.4, 64.2, "steel2")


def flame(m, x, y, z, r, h, seed=1):
    """Tongues of fire standing in a bowl, hottest at the foot."""
    rnd = random.Random(seed)
    for mat, k, tall in (("fire_deep", 1.0, 1.0), ("fire_orange", 0.8, 0.86), ("fire_yellow", 0.58, 0.62)):
        rnd.seed(seed)
        for i in range(7):
            a, q = i * 2.4, r * (0.0 if i == 0 else 0.55)
            t = h * tall * (1 if i == 0 else rnd.uniform(0.45, 0.75))
            px, py = x + math.cos(a) * q, y + math.sin(a) * q - (1 - k) * r * 0.5
            w = r * 0.5 * k
            for s in range(9):
                u = s / 8
                m.ellipsoid((px + math.sin(u * 3 + i) * 0.9 * u, py, z + t * u), (w * (1 - u) ** 0.7 + 0.35, w * (1 - u) ** 0.7 + 0.35, t / 9 + 0.5), mat, only_empty=mat == "fire_deep")


def post_crater(m):
    """A beacon tower: a fire in a copper bowl."""
    m.box(-12, -12, 0, 12, 12, 34, "ter_basalt")
    m.masonry((-12, -12, 0), (12, -11, 34), h=4, w=8, tones=("ter_basalt", "ter_basalt", "gunmetal", "smoke"), joint="ter_scorch", seed=4, half=0.2, **flat(-12))
    m.box(-9, -9, 34, 9, 9, 48, "opt_iron")
    m.box(-11, -11, 34, 11, 11, 35.2, "ter_basalt")
    for x in (-6, 0, 6):                                         # plates and rivets on the iron storey
        m.box(x - 2.4, -9, 43, x + 2.4, -8.7, 47, 0)
        m.box(x - 2.4, -9, 36, x + 2.4, -8.7, 39.4, 0)
    for z, r in ((12, 12), (24, 12), (40, 9)):
        m.box(-r - 0.5, -r - 0.5, z, r + 0.5, r + 0.5, z + 2, "opt_iron2" if r > 9 else "opt_iron")
        k = -r + 1.5
        while k < r:
            m.dot(k, -r - 0.6, z + 1, "bare_metal", 0.42)
            k += 3
    for x in (-6, 0, 6):                                         # stoke holes behind bars
        m.box(x - 1.9, -12.5, 3.2, x + 1.9, -11, 11.6, "opt_iron")
        m.box(x - 1.2, -12.5, 4, x + 1.2, -11.6, 11, 0)
        m.box(x - 1.2, -11.6, 4, x + 1.2, -11, 11, "fire_orange")
        m.box(x - 1.2, -11.6, 4, x + 1.2, -11, 6, "fire_yellow")
        m.box(x - 0.25, -12.2, 4, x + 0.25, -11.8, 11, "opt_iron2")
    m.tube(0, 0, 48, 49.5, 7, "opt_iron2")
    m.tube(0, 0, 49, 54, 8.4, "copper", r2=12)
    for k in range(20):                                          # flutes up the bowl
        a = k * TAU / 20
        m.bar((math.cos(a) * 8.6, math.sin(a) * 8.6, 49.2), (math.cos(a) * 11.9, math.sin(a) * 11.9, 53.4), 0.4, "rust2")
    m.tube(0, 0, 53.4, 54.8, 12.5, "copper")
    m.tube(0, 0, 53.8, 55, 10.8, 0)
    m.tube(0, 0, 53, 54, 10.8, "fire_orange")
    m.tube(0, 0, 53, 54, 8, "fire_yellow")
    flame(m, 0, 0, 54, 6.5, 14, 3)


def post_dome(m):
    """A rib that leans in overhead."""
    m.box(-7, -26, 0, 7, -12, 13, "white2")
    m.box(-7.6, -26.8, 0, 7.6, -11.4, 2.4, "steel2")
    m.box(-5.6, -26, 4, 5.6, -25.6, 11, 0)
    m.box(-5.6, -25.6, 4, 5.6, -25.2, 11, "white")
    for x in (-4.8, 4.8):
        for z in (4.9, 10.1):
            m.dot(x, -25.7, z, "steel2", 0.45)
    m.box(-2, -26, 6, 2, -25.4, 9, "gunmetal")
    m.box(-1.5, -26, 6.8, 1.5, -25.6, 8.2, "cyan_dim")
    m.box(-8, -27, 12.4, 8, -11, 14.4, "steel2")
    m.box(-7.2, -26.2, 14.4, 7.2, -11.8, 15.2, "white2")
    pts = [(-20 + 74 * (1 - math.cos(a)) * 0.62, 14 + 86 * math.sin(a) * 0.98) for a in np.linspace(0, 1.15, 240)]
    for k, (y, z) in enumerate(pts):                             # white shell, steel spine and web
        m.box(-3, y - 2.6, z - 1.2, 3, y + 3, z + 0.6, "white2")
        m.box(-3.4, y - 3, z - 1, -2.2, y + 3.2, z + 0.4, "white")
        m.box(2.2, y - 3, z - 1, 3.4, y + 3.2, z + 0.4, "white")
        m.box(-1, y - 3.8, z - 1, 1, y - 2.6, z + 0.2, "steel2")
    for k, (y, z) in enumerate(pts):
        if k % 36 == 0 and k:                                    # a lit joint
            m.box(-3.6, y - 3.4, z - 0.9, 3.6, y + 3.4, z + 0.7, "cyan_dim")
            m.box(-1.2, y - 4, z - 0.9, 1.2, y - 3, z + 0.7, "gunmetal")
        elif k % 36 in (4, 32):
            m.box(-3.6, y - 3.4, z - 0.5, 3.6, y + 3.4, z + 0.5, "steel2")
        elif k % 12 == 0:
            for x in (-1.6, 1.6):
                m.dot(x, y - 2.7, z, "steel2", 0.45)


def post_fort(m):
    """A drum tower: battlements round it, a parasol on its roof."""
    def r_at(z):
        return 20 - z * 3 / 52
    m.tube(0, 0, 0, 52, 20, "ter_sand", r2=17)
    m.masonry((-20, -20, 0), (20, 20, 50), along=lambda X, Y: np.arctan2(Y, X) * 14 / math.pi * 2, deep=lambda X, Y, Z: r_at(Z) - np.hypot(X, Y),
              h=5, w=4, tones=SANDSTONE, joint="ter_dirt", seed=7, half=0.17)
    m.tube(0, 0, 0, 1.6, 20.6, "ter_dirt")
    for z in (15, 41):                                           # string courses
        m.tube(0, 0, z, z + 1.2, r_at(z) + 0.5, "fabric_oat2")
    for k in range(-8, 9):                                       # corbels under the parapet
        a = -math.pi / 2 + k * TAU / 36
        m.bar((math.cos(a) * 16.6, math.sin(a) * 16.6, 46), (math.cos(a) * 18.4, math.sin(a) * 18.4, 50), 0.8, "fabric_oat2")
    m.tube(0, 0, 49.6, 53.4, 19, "fabric_oat2")
    m.tube(0, 0, 53.4, 54, 18.6, "fabric_oat")
    m.tube(0, 0, 53, 54.2, 15, 0)
    m.tube(0, 0, 52, 53, 15, "ter_dirt")
    g, X, Y, Z = m.near((-15, -15, 52), (15, 15, 53))            # flags of the roof
    m.put(g, (g > 0) & (np.hypot(X, Y) < 15) & (((np.abs(X % 5) < 0.3) | (np.abs(Y % 5) < 0.3))), "ter_dirt2")
    for k in range(10):
        a = k * TAU / 10
        x, y = math.cos(a) * 17, math.sin(a) * 17
        m.box(x - 2.4, y - 2.4, 54, x + 2.4, y + 2.4, 59, "ter_sand")
        m.box(x - 2.8, y - 2.8, 58.4, x + 2.8, y + 2.8, 59.4, "fabric_oat")
        m.box(x - 2.2, y - 2.2, 59.4, x + 2.2, y + 2.2, 60, "fabric_oat")
        m.box(x - 0.2, y - 2.5, 54, x + 0.2, y - 2, 56.4, "ter_dirt")
        m.box(x - 2.5, y - 2.5, 56.4, x + 2.5, y - 2, 56.8, "ter_dirt")
    for k in (-1, 0, 1):
        arch(m, k * 9, -math.sqrt(r_at(28) ** 2 - 81 * k * k) + (0.8 if k else 0), 24, 33.5, 3.6, "fabric_oat", "window_dim", 1.2)
    m.tube(0, 0, 53, 70, 0.9, "wood_warm2")
    g, X, Y, Z = m.near((-8, -8, 63), (8, 8, 71))                # the parasol, in gores
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    gore = (a / TAU * 12) % 1
    cap = 70 - r * 0.72 - 0.5 * np.abs(gore - 0.5)
    on = (r < 7.6) & (Z < cap) & (Z > cap - 0.8)
    m.put(g, on, "fabric_rust")
    m.put(g, on & (np.floor(a / TAU * 12) % 2 == 0), "fabric_oat")
    m.dot(0, 0, 70.6, "brass", 0.9)
    m.box(-3, -3, 53, 3, 3, 54.4, "wood_warm2")
    m.box(-2.4, -2.4, 54.4, 2.4, 2.4, 59.4, "lamp_amber")
    for x in (-2.4, 0, 2.4):
        m.box(x - 0.3, -2.7, 54.4, x + 0.3, -2.2, 59.4, "brass")
    m.box(-2.8, -2.8, 59.4, 2.8, 2.8, 60.2, "brass")


def truss(m, a, b, w, h, n, mat, r=0.55, thin=0.35):
    """A lattice boom between a and b: four chords, zigzags on its south side and top."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    c = [(sy * w / 2, sz * h / 2) for sy in (-1, 1) for sz in (-1, 1)]
    for y, z in c:
        m.bar(a + (0, y, z), b + (0, y * 0.6, z * 0.5), r, mat)
    for i in range(n):
        p, q = (a + (b - a) * (k / n) for k in (i, i + 1))
        f, e = 1 - 0.4 * i / n, 1 - 0.5 * i / n
        s = 1 if i % 2 else -1
        for y in (-1, 1):
            m.bar(p + (0, y * w / 2 * f, s * h / 2 * e), q + (0, y * w / 2 * f, -s * h / 2 * e), thin, mat)
        m.bar(p + (0, -w / 2 * f * s, h / 2 * e), q + (0, w / 2 * f * s, h / 2 * e), thin, mat)


def post_quay(m):
    """A harbour crane."""
    for x in (-10.5, 11.5):
        for y in (-8.5, 9.5):
            m.box(x - 2.6, y - 2.6, 0, x + 2.6, y + 2.6, 1.6, "ter_conc2")
            m.box(x - 1.5, y - 1.5, 1.6, x + 1.5, y + 1.5, 44, "opt_yellow2")
            m.box(x - 0.8, y - 1.5, 3, x + 0.8, y - 1.1, 43, 0)                 # an I beam, not a post
            m.box(x - 0.8, y - 1.1, 3, x + 0.8, y - 0.7, 43, "opt_yellow2")
    for z in (6, 24, 41.6):
        for y in (-9, 10):
            m.box(-12, y - 0.8, z, 13, y + 0.8, z + 2, "opt_iron")
        for x in (-10.5, 11.5):
            m.dot(x, -10.1, z + 1, "bare_metal", 0.6)
    for y in (-8.5, 9.5):                                        # braces
        m.bar((-9.5, y, 8.5), (10.5, y, 23.5), 0.5, "opt_iron")
        m.bar((10.5, y, 8.5), (-9.5, y, 23.5), 0.5, "opt_iron")
        m.bar((-9.5, y, 26.5), (10.5, y, 41), 0.5, "opt_iron")
        m.bar((10.5, y, 26.5), (-9.5, y, 41), 0.5, "opt_iron")
    for x in (-15, -13):                                         # the ladder up
        m.bar((x, -9.6, 0), (x, -9.6, 50), 0.32, "steel2")
    for z in range(1, 50, 2):
        m.bar((-15, -9.6, z), (-13, -9.6, z), 0.25, "steel2")
    m.box(-13, -11, 44, 14, 12, 49, "opt_yellow")
    m.box(-13.4, -11.4, 48.4, 14.4, 12.4, 49.4, "opt_yellow2")
    for x in range(-13, 14, 3):                                  # warning stripes along its edge
        g, X, Y, Z = m.near((x, -11, 44), (x + 3, -10.6, 46.4))
        m.put(g, (g > 0) & (Y < -10.6) & (Z < 46.4) & ((X + Z) % 3 < 1.5), "hazard_k")
    for x in (3, 6.5, 10, 13.5):
        m.bar((x, -10.8, 49), (x, -10.8, 54), 0.3, "steel2")
    m.bar((3, -10.8, 54), (13.5, -10.8, 54), 0.35, "steel2")
    m.bar((3, -10.8, 51.6), (13.5, -10.8, 51.6), 0.28, "steel2")
    m.box(-10, -10, 49, 2, 6, 61, "opt_yellow2")                 # the cab
    m.box(-10.6, -10.8, 61, 2.6, 6.6, 62.4, "opt_yellow")
    m.box(-9.4, -10.4, 53, 1.4, -9.4, 60, "gunmetal2")
    m.box(-8.8, -10.4, 53.6, 0.8, -10, 59.4, 0)
    m.box(-8.8, -10, 53.6, 0.8, -9.4, 59.4, "window_dim")
    m.box(-4.3, -10.4, 53.6, -3.7, -9.8, 59.4, "gunmetal2")
    m.bar((-7.4, -10.4, 54), (-5.4, -10.4, 58), 0.22, "dark")    # its wiper
    m.box(-7.5, -4, 62.4, -5, 0, 64, "steel2")
    m.box(-12.6, -7, 50, -10, 4, 57, "opt_iron")                 # the counterweight
    m.bar((-12.8, -7.2, 53.5), (-12.8, 4, 53.5), 0.4, "opt_iron2")
    truss(m, (2, 0, 53), (32, 0, 74), 4.4, 4.0, 11, "opt_yellow")
    m.bar((-4, -1.8, 62), (-4, 0, 78), 0.6, "opt_iron")
    m.bar((-4, 1.8, 62), (-4, 0, 78), 0.6, "opt_iron")
    m.dot(-4, 0, 78.4, "opt_iron", 1.2)
    for y in (-0.8, 0.8):
        m.bar((-4, y, 78), (32, y, 75.4), 0.26, "dark")
    m.bar((-4, 0, 78), (-11, 0, 57), 0.3, "dark")
    g, X, Y, Z = m.near((30, -1.5, 71), (34.5, 1.5, 76))         # the wheel the rope runs over
    m.put(g, (np.hypot(X - 32, Z - 73.6) < 1.9) & (np.abs(Y) < 0.9), "opt_iron")
    m.put(g, (np.hypot(X - 32, Z - 73.6) < 0.6) & (np.abs(Y) < 1.3), "bare_metal")
    m.bar((30.4, 0, 73), (30.4, 0, 49), 0.26, "dark")
    m.box(29.4, -0.8, 48, 31.4, 0.8, 50, "opt_yellow2")
    for x, y in ((26.6, -2.6), (33.4, -2.6), (26.6, 2.6), (33.4, 2.6)):
        m.bar((30.4, 0, 48.6), (x, y, 45), 0.25, "dark")
    m.box(26, -3, 38, 34, 3, 45, "fabric_rust")                  # its load
    for x in np.arange(26.6, 34, 1.2):
        m.box(x, -3, 38.8, x + 0.4, -2.7, 44.2, 0)
    for x in (26, 33.4):
        m.box(x, -3.3, 38, x + 0.6, 3.3, 45.2, "rust2")
    m.box(26, -3.3, 38, 34, 3.3, 38.6, "rust2")
    m.box(26, -3.3, 44.6, 34, 3.3, 45.2, "rust2")
    m.tube(32, 0, 75.4, 76.2, 0.8, "opt_iron")
    m.dot(32, 0, 76.9, "lamp_red", 0.8)


def post_crystal(m):
    ground(m, 4.6, 3, ("ter_rego3", "oru_stone"), 9)
    thin_out(m, 19.8, 19.8, 0, 9)
    rnd = random.Random(8)
    shard(m, 0, 2, 0, 88, 8.5, "oru_lilac", (0.03, 0.0), "umbra_seam")
    for k in range(6):
        a = k * 1.05
        shard(m, math.cos(a) * 9, math.sin(a) * 9, 0, rnd.uniform(20, 48), rnd.uniform(3, 5), "teal" if k % 2 else "oru_lilac2", (math.cos(a) * 0.2, math.sin(a) * 0.12), "cyan")
    for k in range(9):
        a = k * 0.7 + 0.3
        shard(m, math.cos(a) * 15.5, math.sin(a) * 15, 2, rnd.uniform(6, 13), rnd.uniform(1, 1.7), ("oru_lilac", "teal")[k % 2], (math.cos(a) * 0.3, math.sin(a) * 0.2), "umbra_seam")


# --------------------------------------------------------------- the landmarks

def build_furnace(m):
    """The Great Furnace: a riveted stack full to the brim, tapped at its foot."""
    m.box(-54, -44, 0, 54, 44, 7, "ter_basalt")
    m.masonry((-54, -44, 0), (54, -43, 7), h=3.5, w=12, tones=("ter_basalt", "ter_basalt", "gunmetal"), joint="ter_scorch", seed=2, half=0.2, **flat(-44))
    m.box(-54, -44, 7, 54, 44, 8.6, "opt_iron")
    g, X, Y, Z = m.near((-54, -44, 8), (54, 44, 8.6))            # floor plates, a tread on every second
    px, py = np.floor(X / 9).astype(int), np.floor(Y / 11).astype(int)
    lines = (np.abs(X - np.round(X / 9) * 9) < 0.2) | (np.abs(Y - np.round(Y / 11) * 11) < 0.2)
    m.put(g, (g > 0) & (Z > 8.3) & lines, 0)
    m.put(g, (g > 0) & (Z > 8.3) & ((px + py) % 2 == 0) & ((X + Y) % 2.4 < 0.5), "opt_iron2")

    def r_at(z):
        return 36 - (z - 9) * 6 / 40 if z < 49 else 30 - (z - 49) * 10 / 30
    m.tube(0, 6, 8, 49, 36, "opt_iron", r2=30)
    m.tube(0, 6, 49, 79, 30, "ter_basalt", r2=20)
    m.masonry((-36, -30, 9), (36, 20, 49), along=lambda X, Y: np.arctan2(Y - 6, X) * 24 / TAU, deep=lambda X, Y, Z: 36 - (Z - 9) * 0.15 - np.hypot(X, Y - 6),
              h=20, w=2, tones=("opt_iron", "opt_iron", "gunmetal"), joint="opt_iron2", seed=3, half=0.05)      # big plates
    m.masonry((-30, -24, 49), (30, 20, 79), along=lambda X, Y: np.arctan2(Y - 6, X) * 40 / TAU, deep=lambda X, Y, Z: 30 - (Z - 49) / 3 - np.hypot(X, Y - 6),
              h=3, w=1, tones=("ter_basalt", "ter_basalt", "smoke", "gunmetal"), joint="ter_scorch", seed=5, half=0.05)   # firebrick
    m.tube(0, 6, 79, 87, 22, "opt_iron", r2=26)
    m.tube(0, 6, 86, 87.6, 26.6, "opt_iron")
    m.tube(0, 6, 82, 88, 22, 0)
    m.tube(0, 6, 80, 83, 22, "liq_lava")
    m.studs(0, 6, 26.7, 86.6, 44, s=0.5)
    for k in range(28):                                          # ribs under the lip
        a = k * TAU / 28
        if math.sin(a) < 0.4:
            m.bar((math.cos(a) * 21.4, 6 + math.sin(a) * 21.4, 78.6), (math.cos(a) * 26, 6 + math.sin(a) * 26, 85.8), 0.6, "opt_iron2")
    for z in (18, 34, 52, 66):                                   # hoops
        r = r_at(z)
        m.tube(0, 6, z, z + 3, r + 1, "copper")
        m.tube(0, 6, z + 0.6, z + 2.4, r + 1.5, "copper")
        m.studs(0, 6, r + 1.6, z + 1.5, 40, "gold2", 0.5)
    for x in (-18, 0, 18):                                       # the tapping mouths, their light on the floor
        y0 = 6 - math.sqrt(35.4 ** 2 - x * x)
        m.box(x - 8, y0 - 2, 8, x + 8, y0 + 5, 25, "opt_iron")
        g, X, Y, Z = m.near((x - 6, y0 - 3, 8), (x + 6, y0 + 5, 23))
        hole = ((np.abs(X - x) < 5.6) & (Z < 16)) | (np.hypot(X - x, Z - 16) < 5.6)
        m.put(g, hole & (Y < y0 + 2), 0)
        m.put(g, hole & (Y >= y0 + 2), "fire_orange")
        heart = ((np.abs(X - x) < 4) & (Z < 15)) | (np.hypot(X - x, Z - 15) < 4)
        m.put(g, heart & (Y >= y0 + 2), "fire_yellow")
        ring = (np.hypot(X - x, Z - 16) < 6.6) & (np.hypot(X - x, Z - 16) >= 5.6) & (Z > 16)
        m.put(g, ring & (Y < y0 - 1.4), "copper")
        m.box(x - 8.6, y0 - 2.6, 23.4, x + 8.6, y0 + 4, 26, "opt_yellow2")
        for q in np.arange(-7.5, 8, 2.5):
            m.dot(x + q, y0 - 2.7, 24.7, "hazard_k", 0.45)
        for s in (-1, 1):
            m.box(x + s * 7 - 0.9, y0 - 2.6, 8.6, x + s * 7 + 0.9, y0 - 1.8, 23.4, "opt_iron2")
            for z in (11, 15, 19):
                m.dot(x + s * 7, y0 - 2.7, z, "bare_metal", 0.42)
        m.box(x - 3.4, -44, 8, x + 3.4, y0 + 2, 9.4, "ter_basalt")         # a channel to the edge
        m.box(x - 2, -44.5, 8, x + 2, y0 + 2, 9.6, 0)
        m.box(x - 2, -44, 7, x + 2, y0 + 2.4, 8.8, "liq_lava")
    for sx in (-1, 1):                                           # stacks and stoves
        for i, y in enumerate((-10, 14, 34)):
            top = 65 + i * 16
            m.tube(sx * 45, y, 8, 11, 8.4, "opt_iron2")
            m.tube(sx * 45, y, 9, top, 7, "ter_basalt", r2=5.5)
            m.masonry((sx * 45 - 7, y - 7, 11), (sx * 45 + 7, y + 7, top), along=lambda X, Y, c=sx * 45, y=y: np.arctan2(Y - y, X - c) * 12 / TAU,
                      deep=lambda X, Y, Z, c=sx * 45, y=y, top=top: 7 - 1.5 * (Z - 9) / (top - 9) - np.hypot(X - c, Y - y),
                      h=2.6, w=1, tones=("ter_basalt", "ter_basalt", "smoke"), joint="ter_scorch", seed=i + 6, half=0.05)
            for z in range(22, top - 12, 14):
                m.tube(sx * 45, y, z, z + 1.2, 7.1 - 1.5 * (z - 9) / (top - 9) + 0.2, "opt_iron")
            m.tube(sx * 45, y, top - 7, top - 3, 6.2, "copper")
            m.tube(sx * 45, y, top - 6.4, top - 3.6, 6.7, "copper")
            m.studs(sx * 45, y, 6.8, top - 5, 14, "gold2", 0.45)
            m.tube(sx * 45, y, top - 3, top + 0.4, 5.6, "opt_iron2")
            m.tube(sx * 45, y, top - 1, top + 1, 4.6, 0)
            m.tube(sx * 45, y, top - 2, top - 0.6, 4.6, "fire_orange")
            m.tube(sx * 45, y, top - 2, top - 0.6, 3, "fire_yellow")
            a, b = np.array((sx * 40, y, 40 + i * 6)), np.array((sx * 24, y * 0.5 + 4, 46 + i * 5))
            m.bar(a, b, 2.2, "pipe")
            for t in (0.12, 0.5, 0.88):                          # flanges
                c, d = a + (b - a) * (t - 0.03), a + (b - a) * (t + 0.03)
                m.bar(c, d, 2.9, "steel2")
    a, b = np.array((-49.0, -35, 10)), np.array((-11.0, -5, 90))  # the skip hoist: rails on a lattice
    for q in (-3, 3):
        m.bar(a + (q, -q / 3, 0), b + (q, -q / 3, 0), 1.0, "opt_yellow")
        m.bar(a + (q, 2 - q / 3, -4), b + (q, 2 - q / 3, -4), 0.7, "opt_yellow2")
    for i in range(22):
        p, q = a + (b - a) * i / 22, a + (b - a) * (i + 1) / 22
        m.bar(p + (-3, 1, 0), p + (3, -1, 0), 0.5, "opt_yellow2")
        for s in (-3, 3):
            m.bar(p + (s, -s / 3, 0), q + (s, 2 - s / 3, -4), 0.4, "opt_yellow2")
    m.box(-37, -28, 41, -25, -19, 42.4, "opt_iron")               # the skip, heaped
    m.box(-36, -27, 42.4, -26, -20, 50, "opt_yellow2")
    for x in (-36, -31.4, -26.8):
        m.box(x, -27.5, 42.4, x + 0.8, -27, 50, "opt_yellow")
    m.box(-36.5, -27.5, 49.2, -25.5, -19.5, 50.2, "opt_yellow")
    m.box(-35, -26, 48, -27, -21, 51, 0)
    for k in range(12):
        m.ellipsoid((-34.4 + (k * 2.9) % 7, -25.4 + (k * 1.7) % 4, 48.6), (1.3, 1.2, 1.3), ("ter_scorch", "rust2", "ter_basalt")[k % 3])
    m.box(28, -40, 8.6, 50, -26, 21, "opt_iron")                 # control house
    for x in np.arange(29, 50, 1.6):
        m.box(x, -40, 9, x + 0.5, -39.7, 13, 0)
    m.box(28.6, -40.8, 13, 49.4, -39.6, 20, "opt_iron2")
    m.box(29.4, -40.8, 13.8, 48.6, -40.3, 19.2, 0)
    m.box(29.4, -40.3, 13.8, 48.6, -39.6, 19.2, "window_dim")
    for x in (34, 39, 44):
        m.box(x - 0.3, -40.7, 13.8, x + 0.3, -40.1, 19.2, "opt_iron2")
    m.box(27, -41.4, 21, 51, -25, 23, "copper")
    for x in np.arange(28, 51, 2):                               # standing seams
        m.box(x, -41.4, 23, x + 0.4, -25, 23.5, "rust2")
    m.box(44, -33, 23, 48, -29, 27, "steel2")
    m.box(44.6, -33.4, 24, 47.4, -32.8, 26, "dark")


def build_light(m):
    """The harbour light: banded in red and white, a gallery under its lamp."""
    m.tube(0, 0, 0, 5.6, 20, "ter_conc2")
    m.masonry((-20, -20, 0), (20, 20, 5.6), along=lambda X, Y: np.arctan2(Y, X) * 26 / TAU, deep=lambda X, Y, Z: 20 - np.hypot(X, Y),
              h=2.8, w=1, tones=("ter_conc2", "ter_conc2", "ter_gravel"), joint="gunmetal", seed=3, half=0.03)
    m.tube(0, 0, 5.6, 7, 19.4, "ter_conc")
    for k in range(26):
        a = k * TAU / 26
        m.bar((math.cos(a) * 14, math.sin(a) * 14, 7), (math.cos(a) * 19.4, math.sin(a) * 19.4, 7), 0.25, "ter_conc2")
    for k in range(20):                                          # a rail round the foot, open to the south
        a = k * TAU / 20
        if abs(a - TAU * 0.75) > 0.4:
            x, y = math.cos(a) * 18.4, math.sin(a) * 18.4
            m.bar((x, y, 7), (x, y, 11), 0.3, "steel2")
            b = a + TAU / 20
            if abs(b - TAU * 0.75) > 0.4:
                m.bar((x, y, 11), (math.cos(b) * 18.4, math.sin(b) * 18.4, 11), 0.32, "steel2")

    def r_at(z):
        return 13 - (z - 7) * 0.7 / 9
    m.tube(0, 0, 7, 97, 13, "white2", r2=6)
    m.masonry((-13, -13, 7), (13, 13, 97), along=lambda X, Y: np.arctan2(Y, X) * 18 / TAU, deep=lambda X, Y, Z: r_at(Z) - np.hypot(X, Y),
              h=3, w=1, tones=("white2",), joint="hdeck3", half=0.035)
    g, X, Y, Z = m.near((-14, -14, 7), (14, 14, 97))
    band = np.floor((Z - 7) / 9).astype(int) % 2 == 0
    m.put(g, (g > 0) & band & (np.hypot(X, Y) < 13.2), "war_red2")
    for i in range(1, 10):                                       # a thin lip where the paint changes
        m.tube(0, 0, 6.8 + i * 9, 7.2 + i * 9, r_at(7 + i * 9) + 0.35, "steel2" if i % 2 else "white")
    m.box(-3, -15, 7, 3, -10, 18, "white2")                      # its door
    m.box(-3.6, -15.6, 17.4, 3.6, -9, 18.8, "steel2")
    m.box(-1.9, -15.2, 7, 1.9, -14.4, 16, "wood_warm2")
    m.box(-0.2, -15.2, 7, 0.2, -14.8, 16, "wood_warm")
    m.dot(1.1, -15.3, 11, "brass", 0.4)
    m.box(-3, -18, 7, 3, -15, 7.8, "ter_conc2")
    for z in (24, 46, 68):
        arch(m, 0, -r_at(z) - 0.1, z, z + 6, 3, "white", "window_dim", 0.9)
    for k in range(16):                                          # brackets
        a = k * TAU / 16
        m.bar((math.cos(a) * 6.2, math.sin(a) * 6.2, 92.4), (math.cos(a) * 10.4, math.sin(a) * 10.4, 97), 0.55, "gunmetal2")
    m.tube(0, 0, 97, 98.4, 10.6, "gunmetal2")
    m.tube(0, 0, 98.4, 99.6, 11.2, "steel2")
    m.tube(0, 0, 99.6, 100, 10.6, "gunmetal")
    m.tube(0, 0, 100, 103, 6.4, "gunmetal2")
    m.tube(0, 0, 103, 113, 5.4, "lamp_white")
    for z in (105, 107, 109, 111):                               # the lens in its rings
        m.tube(0, 0, z, z + 0.4, 5.8, "brass")
    for k in range(10):
        a = (k + 0.5) * TAU / 10
        m.bar((math.cos(a) * 7, math.sin(a) * 7, 100), (math.cos(a) * 7, math.sin(a) * 7, 114), 0.42, "steel2")
    for k in range(20):
        a, b = k * TAU / 20, (k + 1) * TAU / 20
        p, q = (math.cos(a) * 10.4, math.sin(a) * 10.4), (math.cos(b) * 10.4, math.sin(b) * 10.4)
        m.bar((*p, 100), (*p, 105), 0.3, "steel2")
        for z in (102.6, 105):
            m.bar((*p, z), (*q, z), 0.32, "steel2")
    m.tube(0, 0, 113, 114.2, 9.4, "war_red2")
    m.tube(0, 0, 114, 122, 8.8, "war_red2", r2=1.6)
    for k in range(12):                                          # seams of the roof
        a = k * TAU / 12
        m.bar((math.cos(a) * 8.8, math.sin(a) * 8.8, 114.2), (math.cos(a) * 1.4, math.sin(a) * 1.4, 122.2), 0.35, "red2")
    m.dot(0, 0, 122.6, "steel2", 1.7)
    m.bar((0, 0, 122), (0, 0, 130), 0.45, "steel")
    m.dot(0, 0, 130.6, "lamp_red", 0.8)


def build_catcher(m):
    """A wind tower over a hall, its cloth sails out to both sides."""
    m.box(-24, -24, 0, 24, 24, 20, "ter_sand")
    m.masonry((-24, -24, 0), (24, -23, 20), h=4, w=8, tones=SANDSTONE, joint="ter_dirt", seed=2, half=0.18, **flat(-24))
    m.box(-24.4, -24.4, 0, 24.4, 24.4, 1.4, "ter_dirt")
    m.box(-25, -25, 20, 25, 25, 21.4, "fabric_oat2")
    m.box(-25.4, -25.4, 21.4, 25.4, 25.4, 22.4, "fabric_oat")
    m.box(-23.4, -23.4, 22, 23.4, 23.4, 23, 0)
    m.box(-23.4, -23.4, 21, 23.4, 23.4, 22, "ter_sand")
    for x in range(-24, 25, 8):                                  # beam ends
        m.box(x - 0.8, -25.6, 17, x + 0.8, -23, 18.6, "wood_warm2")
    for x in (-15, 0, 15):
        arch(m, x, -24, 2.6, 14.6, 7.4, "fabric_oat", "window_dim", 1.4)
    for x in (-7.5, 7.5):
        m.box(x - 0.6, -25.4, 11, x + 0.6, -24, 12, "opt_iron")
        m.box(x - 0.8, -26, 8, x + 0.8, -24.6, 11, "lamp_amber")
        m.box(x - 1, -26.2, 11, x + 1, -24.4, 11.5, "brass")
    m.box(-15, -13, 21, 15, 15, 88, "ter_sand")
    m.masonry((-15, -13, 22), (15, -12, 88), h=4, w=7.5, tones=SANDSTONE, joint="ter_dirt", seed=9, half=0.18, **flat(-13))
    for s in (-1, 1):                                            # dressed corners
        for i, z in enumerate(range(22, 88, 4)):
            w = 3 if i % 2 else 2
            m.box(s * 15.4 if s < 0 else 15.4 - w, -13.4, z + 0.3, -15.4 + w if s < 0 else 15.4, -12, z + 3.7, "fabric_oat2")
    m.box(-16, -14, 22, 16, 15, 24, "fabric_oat2")
    m.box(-15.6, -13.6, 56.6, 15.6, 15, 58.2, "fabric_oat2")
    for k in range(-12, 13, 8):                                  # the wind slots, a louvre in each
        g, X, Y, Z = m.near((k - 2.6, -14, 59), (k + 2.6, -8, 86))
        slot = ((np.abs(X - k) < 2) & (Z > 60) & (Z < 82)) | ((np.hypot(X - k, Z - 82) < 2) & (Z >= 82))
        edge = ((np.abs(X - k) < 2.5) & (Z > 59.4) & (Z < 82)) | ((np.hypot(X - k, Z - 82) < 2.5) & (Z >= 82))
        m.put(g, edge & (Y > -13.4) & (Y < -12.6), "fabric_oat")
        m.put(g, slot & (Y < -9), 0)
        m.put(g, slot & (Y >= -9) & (Y < -8), "dark")
        for z in np.arange(61, 82, 2.4):
            m.put(g, slot & (np.abs(Z - z - (Y + 13) * 0.6) < 0.4) & (Y > -12.8) & (Y < -10.6), "wood_warm2")
        m.box(k - 0.35, -13.2, 60, k + 0.35, -12.6, 84, "wood_warm")
    m.box(-17, -15, 87.4, 17, 17, 89, "fabric_oat2")
    m.box(-18, -16, 89, 18, 18, 91.2, "fabric_oat2")
    m.box(-17.4, -15.4, 91.2, 17.4, 17.4, 92, "fabric_oat")
    for x in range(-16, 17, 4):                                  # teeth under the ledge
        m.box(x - 0.9, -15.8, 86.4, x + 0.9, -14, 89, "fabric_oat2")
    m.tube(0, 1, 92, 94, 14.8, "fabric_oat2")
    m.ellipsoid((0, 1, 93), (14, 14, 15.4), "teal")
    g, X, Y, Z = m.near((-15, -14, 94), (15, 16, 109))           # tiles on the dome
    d = np.hypot(X, Y - 1)
    a, el = np.arctan2(Y - 1, X), np.arctan2(Z - 93, d)
    skin = (g == finer.M["teal"]) & ((d / 14) ** 2 + ((Z - 93) / 15.4) ** 2 > 0.94)
    row = np.floor(el / 0.14).astype(int)
    m.put(g, skin & ((row + np.floor(a / TAU * 24).astype(int)) % 4 == 0), "teal2")
    m.put(g, skin & (np.abs(el / 0.14 - np.round(el / 0.14)) < 0.1), "teal2")
    m.put(g, skin & (row == 1), "brass")
    m.tube(0, 1, 107.6, 109, 2.2, "brass")
    m.bar((0, 1, 108), (0, 1, 117), 0.55, "brass")
    m.dot(0, 1, 111.4, "brass", 1.3)
    m.dot(0, 1, 114, "brass", 1.0)
    m.dot(0, 1, 118.6, "lamp_amber", 1.8)
    for s in (-1, 1):                                            # sails, cloth on a mast and yards
        a, b = np.array((s * 15.0, -13.0, 80.0)), np.array((s * 25.3, -25.0, 24.0))
        m.bar(a, b, 0.8, "wood_warm2")
        n = 170
        for k in range(n + 1):
            t = k / n
            c = np.array((s * 22 * (0.72 + 0.4 * t), -13 - 11 * t, 80 - 51 * t))
            w = 3 + 3 * t
            belly = 1.5 * math.sin(math.pi * ((t * 4) % 1)) * (0.4 + 0.6 * t)
            stripe = int(t * 16)
            m.box(c[0] - w, c[1] - 0.6 - belly, c[2] - 0.3, min(27.6, c[0] + w), c[1] + 0.3 - belly, c[2] + 0.3, "fabric_rust" if stripe % 4 < 2 else "fabric_oat")
        for t in (0.0, 0.25, 0.5, 0.75, 1.0):
            c = np.array((s * 22 * (0.72 + 0.4 * t), -13.4 - 11 * t, 80 - 51 * t))
            w = 3.6 + 3 * t
            m.bar(c - (w, 0, 0), c + (w, 0, 0), 0.5, "wood_warm")


def build_spire(m, v):
    H = (150, 104, 74)[v]
    rnd = random.Random(40 + v)
    ground(m, 4, 2.6, ("ter_rego3", "oru_stone"), 20 + v)
    thin_out(m, 31, 29, 1, 60 + v)
    shard(m, 0, 2, 0, H, 13 - v * 2, "oru_lilac" if v != 1 else "teal", (0.04 * (v - 1), 0.0), "umbra_seam")
    for k in range(9):
        a = k * 0.7 + v
        r = 12 + rnd.uniform(0, 6)
        shard(m, math.cos(a) * r, math.sin(a) * r, 0, H * rnd.uniform(0.18, 0.5), rnd.uniform(3, 6), ("teal", "oru_lilac2", "oru_lilac")[k % 3], (math.cos(a) * 0.22, math.sin(a) * 0.14), "cyan")
    for k in range(12):
        a = k * 0.52 + v
        r = 21 + rnd.uniform(0, 4)
        shard(m, math.cos(a) * r, math.sin(a) * r, 1, rnd.uniform(7, 15), rnd.uniform(1.2, 2.2), ("oru_lilac", "teal")[k % 2], (math.cos(a) * 0.3, math.sin(a) * 0.2), "umbra_seam")


def pipe(m, pts, r, mat, flange="steel2"):
    for p, q in zip(pts, pts[1:]):
        m.bar(p, q, r, mat)
        p, q = np.asarray(p, float), np.asarray(q, float)
        for t in (0.18, 0.82):
            c = p + (q - p) * t
            d = (q - p) / np.linalg.norm(q - p) * 0.5
            m.bar(c - d, c + d, r + 0.7, flange)
    for p in pts[1:-1]:
        m.dot(*p, mat, r * 1.05)


def build_still(m):
    """The marsh city's purifier, on stilts out of the wet."""
    for x in (-30.5, 31.5):
        for y in (-24.5, 25.5):
            m.tube(x, y, 0, 25, 1.7, "bark2")
            m.tube(x, y, 8, 9, 2.2, "opt_iron")
            m.tube(x, y, 0, 2, 2.4, "ter_moss")
    for y in (-24.5, 25.5):
        m.bar((-30.5, y, 6), (0, y, 23), 0.7, "bark2")
        m.bar((31.5, y, 6), (0, y, 23), 0.7, "bark2")
    m.box(-36, -29, 24, 36, 29, 26.4, "wood_warm2")
    m.box(-36, -29, 26.4, 36, 29, 28, "wood_warm2")
    g, X, Y, Z = m.near((-36, -29, 26), (36, 29, 28))            # decking, laid east to west, boards of two tones
    row = np.floor(Y / 2.4).astype(int)
    m.put(g, (g > 0) & (Z > 27) & ((row * 7 + np.floor((X + row * 11) / 18).astype(int) * 3) % 5 == 0), "wood_warm")
    m.put(g, (g > 0) & (Z > 27.6) & (np.abs(Y - np.round(Y / 2.4) * 2.4) < 0.2), 0)
    m.put(g, (g > 0) & (Z > 27.6) & (np.abs((X + row * 11) % 18) < 0.35), 0)
    for x in range(-34, 36, 6):                                  # joist ends
        m.box(x - 0.8, -29.5, 24.6, x + 0.8, -28.6, 26, "bark2")
    for x in np.arange(-16, 37, 6.5):                            # a rail along the front
        m.bar((x, -28, 28), (x, -28, 33), 0.4, "bark")
    m.bar((-16, -28, 33), (36, -28, 33), 0.5, "bark")
    m.bar((-16, -28, 30.6), (36, -28, 30.6), 0.3, "fabric_oat2")
    c = (-14, 4)                                                 # the pot
    m.tube(*c, 28, 30, 19, "gunmetal2")
    m.tube(*c, 28, 68, 18, "opt_iron")
    m.masonry((-32, -14, 30), (4, 22, 68), along=lambda X, Y: np.arctan2(Y - 4, X + 14) * 14 / TAU, deep=lambda X, Y, Z: 18 - np.hypot(X + 14, Y - 4),
              h=9.5, w=1, tones=("opt_iron", "opt_iron", "gunmetal"), joint="opt_iron2", seed=4, half=0.03)
    for z in (30.6, 66):
        m.band(*c, 18.3, z, z + 2, "copper", 30, "gold2")
    m.ellipsoid((*c, 68), (18, 18, 14), "copper")
    for k in range(16):                                          # the dome beaten out of sheets
        a = k * TAU / 16
        last = None
        for t in np.linspace(0, 1.45, 12):
            p = (c[0] + math.cos(a) * 18 * math.cos(t), c[1] + math.sin(a) * 18 * math.cos(t), 68 + 14 * math.sin(t))
            if last:
                m.bar(last, p, 0.4, "rust2")
            last = p
    m.band(*c, 4, 80.4, 83, "steel2", 10)
    g, X, Y, Z = m.near((-21, -16, 33), (-7, 0, 64))             # the gauge glass, working inside
    dx = np.abs(X + 14)
    tall = (dx < 5) & (Z > 35.4) & (Z < 60.6)
    frame = (dx < 6.2) & (Z > 34.2) & (Z < 61.8)
    m.put(g, frame & (Y > -15.2) & (Y < -10), "brass")
    m.put(g, tall & (Y < -13.6), 0)
    m.put(g, tall & (Y >= -13.6) & (Y < -10), "liq_acid")
    for z in (41.7, 48, 54.3):
        m.box(-19, -14.8, z - 0.35, -9, -13.8, z + 0.35, "brass")
    for x in (-19.6, -8.4):
        for z in np.arange(35, 62, 4.3):
            m.dot(x, -15.3, z, "gold2", 0.42)
    pipe(m, [(-14, 4, 81), (6, 4, 96), (20, 4, 66)], 3, "pipe")
    c = (20, 4)                                                  # the cooler
    m.tube(*c, 28, 66, 12, "teal")
    g, X, Y, Z = m.near((8, -8, 28), (32, 16, 66))
    a = np.arctan2(Y - 4, X - 20) * 18 / TAU
    r = np.hypot(X - 20, Y - 4)
    m.put(g, (r <= 12) & (r > 11.5) & (np.abs(a - np.round(a)) < 0.12), 0)
    m.put(g, (r <= 11.5) & (r > 11) & (np.abs(a - np.round(a)) < 0.12), "teal2")
    m.tube(*c, 65, 67, 12.6, "teal2")
    m.tube(*c, 66, 67, 11, "teal")
    m.tube(*c, 65, 69, 4.4, "steel2")
    m.studs(*c, 11.8, 67, 14, "bare_metal", 0.5)
    for z in (32, 46, 60):
        m.band(*c, 12.6, z, z + 2, "steel2", 22)
    pipe(m, [(20, -7, 40), (20, -14, 40), (20, -14, 29)], 1.2, "copper", "rust2")     # clean water out of the bottom
    m.tube(20, -8.6, 38, 42, 0.5, "steel2")
    m.tube(20, -18, 28, 33, 4.4, "wood_warm2")
    m.tube(20, -18, 31.6, 33.6, 3.8, "teal")
    for z in (29, 31.6):
        m.tube(20, -18, z, z + 0.6, 4.7, "opt_iron", inner=4)
    m.box(-34, -28, 28, -20, -18, 42, "wood_warm")               # the keeper's hut
    for x in np.arange(-34, -20, 1.75):
        m.box(x, -28, 28, x + 0.35, -27.7, 42, 0)
    m.box(-32.6, -28.8, 31.4, -22.4, -27.4, 38.6, "bark2")
    m.box(-32, -28.8, 32, -23, -28.2, 38, 0)
    m.box(-32, -28.2, 32, -23, -27.6, 38, "window_dim")
    m.box(-27.8, -28.7, 32, -27.2, -28, 38, "bark2")
    m.box(-32, -28.7, 34.8, -23, -28, 35.3, "bark2")
    m.box(-33.4, -29.6, 30.4, -21.6, -27.6, 31.4, "bark")
    m.box(-36, -30, 42, -18, -16, 44, "fabric_sage")
    for i, y in enumerate(np.arange(-30, -16, 2.3)):             # laps of its roof
        m.box(-36, y, 44, -18, y + 1.5, 44.6, "fabric_sage")
    m.box(-36.3, -30.4, 42.4, -17.7, -29.8, 43.6, "bark2")
    c = (32, 20)                                                 # the flare
    m.tube(*c, 28, 30, 4.4, "gunmetal2")
    m.tube(*c, 28, 86, 3, "opt_iron", r2=2.4)
    for z in (42, 57, 72):
        m.band(*c, 3, z, z + 1.2, "gunmetal2")
    for a in (0.9, 2.6, 4.4):
        m.bar((*c, 72), (max(-35, min(35, c[0] + math.cos(a) * 12)), max(-28, min(28, c[1] + math.sin(a) * 12)), 28), 0.25, "dark")
    m.tube(*c, 85, 88, 3.6, "gunmetal2")
    m.tube(*c, 87, 89, 2.8, 0)
    m.tube(*c, 86, 87.4, 2.8, "fire_orange")
    flame(m, *c, 87.4, 2.6, 6.5, 2)


# size, build; "cut": too big for one sheet, or mostly air
RIMS = {"bank": (18, 18, 18, rim_bank), "quay": (18, 18, 16, rim_quay), "crater": (18, 18, 60, rim_crater), "dome": (16, 18, 44, rim_dome),
        "fort": (16, 18, 72, rim_fort), "crystal": (20, 20, 64, rim_crystal)}
POSTS = {"bank": (20, 20, 66, post_bank), "quay": (70, 34, 84, post_quay), "crater": (30, 30, 72, post_crater), "dome": (22, 60, 100, post_dome),
         "fort": (44, 44, 74, post_fort), "crystal": (40, 40, 92, post_crystal)}
MARKS = {"furnace": (116, 96, 126, build_furnace), "light": (44, 44, 136, build_light), "catcher": (56, 56, 126, build_catcher), "still": (80, 64, 110, build_still),
         "spire": (64, 60, 156, lambda m: build_spire(m, 0)), "spire_v2": (64, 60, 110, lambda m: build_spire(m, 1)), "spire_v3": (64, 60, 80, lambda m: build_spire(m, 2))}
MODELS = {}
for _e, (*_s, _f) in RIMS.items():
    for _v in range(2):
        MODELS["rim_%s%s" % (_e, "_v2" if _v else "")] = (_s, lambda m, f=_f, v=_v, e=_e: f(m, v, random.Random(hash_of(e) + v)))
for _e, (*_s, _f) in POSTS.items():
    MODELS["post_" + _e] = (_s, _f)
for _e, (*_s, _f) in MARKS.items():
    MODELS[_e] = (_s, _f)


def main():
    want = [a.removeprefix("vx_cb_") for a in sys.argv[1:]]
    names = [n for n in MODELS if not want or any(n.startswith(a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        size, build = MODELS[n]
        m = model(n, *size)
        build(m)
        m.soft = not n.startswith("rim")                         # tiles stand end to end
        if n.startswith("post") or n == "still":
            m.extra["true_shade"] = True                         # light passes under them
        finer.export_cut(m, "vx_cb_" + n, 3 if n.startswith("post") else 10, only_seen=True)    # many posts are in sight at once: few parts


if __name__ == "__main__":
    main()
