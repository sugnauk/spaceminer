"""The Perihelion from space (the only casino): a great ring with a street of
gardens on it, a hotel that climbs in terraces along its northern side, two wings
and pavilions, the domed hall in its court in the middle, and a quay for the
guests to the south.
Eight pieces and a json like a mothership's (warbases.py). No higher than 134
layers: a piece's sheet is 122 pixels wide a layer, and 16384 is the most.

    python3 art/voxel/pipeline/casino_out.py
"""
import math

import numpy as np

import voxlib as V
from warbases import Mother, smooth

M = V.M
CY, K = 24.0, 0.60             # the middle of the ring, and how flat it lies
FONT = {"H": "101,101,111,101,101", "E": "111,100,110,100,111", "P": "111,101,111,100,100", "R": "111,101,110,101,101", "I": "1,1,1,1,1",
        "L": "100,100,100,100,111", "O": "111,101,101,101,111", "N": "1001,1101,1011,1001,1001"}
PADS = (-190, -95, 0, 95, 190)
QUAY = (-184, 46)              # y, height


def oval(b, cx, cy, rx, ry):
    return ((b.x - cx) / rx) ** 2 + ((b.y - cy) / ry) ** 2 < 1


def facade(b, m, z0, z1, run, trim, lit, step=6, col=5):
    """A grid of dark glass on every outer wall of m, some panes lit. run counts along the wall."""
    pal = ("window", "lamp_amber", "window_dim", "window")
    edge = m & ~b.inset(m, 1)
    c = np.floor(run / col).astype(int)
    pane = np.mod(run, col) >= 1.2
    for n, z in enumerate(range(z0 + 3, z1 - 4, step)):
        h = (np.sin(c * 12.9898 + n * 78.233 + z0) * 43758.5453) % 1
        for i, q in enumerate(pal):
            b.g[edge & pane & (h < lit) & (np.floor(h / lit * len(pal)) == i), z:z + 4] = M[q]
        b.g[edge & pane & (h >= lit), z:z + 4] = M["glass"]
        b.g[edge, z + 4:z + 5] = M[trim]


def trees(b, mask, n, z):
    i, j = np.nonzero(mask)
    for k in range(n):
        q = b.rng.integers(len(i))
        r = b.rng.uniform(2, 3.6)
        d = np.hypot(b.x - b.x[i[q], j[q]], b.y - b.y[i[q], j[q]])
        b.raise_to((d < r) & mask, z, z + 2 + np.sqrt(np.maximum(r * r - d * d, 0)) * 1.3, ("leaf1", "leaf2", "leaf3")[k % 3])


def sign(b, y, z, s=4):
    """The name in lights, on a board that faces south."""
    word = "PERIHELION"
    wide = sum(len(FONT[c].split(",")[0]) + 1 for c in word) * s
    pen = -wide / 2
    b.slab((np.abs(b.x) < wide / 2 + 4) & (np.abs(b.y - y) < 1.6), z - 3, z + 5 * s + 3, "umbra_black", rim="gold2")
    for c in word:
        rows = FONT[c].split(",")
        for j, row in enumerate(rows):
            for i, q in enumerate(row):
                if q == "1":
                    b.g[(b.x > pen + i * s) & (b.x <= pen + (i + 1) * s) & (b.y > y - 3.2) & (b.y < y - 1), z + (4 - j) * s:z + (5 - j) * s] = M["lamp_amber"]
        pen += (len(rows[0]) + 1) * s


def polar(b, r=1.0):
    return np.hypot(b.x, (b.y - CY) / K) / r, np.arctan2((b.y - CY) / K, b.x)


def spread(a, mid):
    """How far round the ring from the bearing mid."""
    return np.abs(np.angle(np.exp(1j * (a - mid))))


def pool(b, cx, cy, rx, ry, z):
    b.slab(oval(b, cx, cy, rx + 2, ry + 2), z - 2, z + 2, "ivory", rim="ivory")
    q = oval(b, cx, cy, rx, ry)
    b.g[q, z - 1:] = 0
    b.top(q, "liq_lit")
    b.top(q & (smooth(b.rng, q.shape, 6, 2) > .62), "neon_cyan2")


def spokes(b):
    x, y = b.x, (b.y - CY) / K
    for i in range(6):
        a = i * math.tau / 6 + math.pi / 6
        u, v = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
        m = (u > 100) & (u < 262) & (np.abs(v) < 10)
        b.slab(m, 24, 40, "corv_navy2", rim="gold2", top="corv_navy")
        b.top(m & (np.abs(v) < 1.2) & (np.mod(u, 12) < 7), "lamp_amber")
        b.g[m & (np.abs(v) > 8.4) & (np.mod(u, 6) < 3.6), 30:34] = M["window"]


def ring(b):
    """The ring: a street of gardens under brass ribs, three decks of windows below it."""
    d, a = polar(b)
    run = a * 300 + 2000
    b.slab((d < 306) & (d > 246), 2, 14, "gunmetal", rim="steel2")
    hull = (d < 314) & (d > 238)
    b.slab(hull, 12, 48, "corv_navy2", rim="gold2", top="ivory2")
    facade(b, hull, 13, 46, run, "gunmetal", .5, 8, 6)
    park = (d < 304) & (d > 248)
    b.g[park, 42:] = 0
    b.top(park, "leaf1")
    b.top(park & (smooth(b.rng, d.shape, 20, 2) > .62), "leaf2")
    b.top(park & (np.abs(d - 276) < 4.5), "fabric_oat")
    b.top(park & (np.abs(d - 276) < .8) & (np.mod(run, 12) < 5), "lamp_amber")
    return park


def terraces(b, mid, steps, seed):
    """A hotel that bends with the ring and steps back as it climbs, gardens on every step."""
    d, a = polar(b)
    off = spread(a, mid)
    z0 = 40
    for i, (r0, r1, wide, z) in enumerate(steps):
        c = (d > r0) & (d < r1) & (off < wide)
        b.slab(c, z0 - 2, z, ("umbra_black", "corv_navy2", "corv_navy2")[(i + seed) % 3], rim="gold2", top="corv_navy")
        facade(b, c, z0, z, a * r0 + 900, "gunmetal", .58)
        if i + 1 < len(steps):
            p, q = steps[i + 1][0], steps[i + 1][2]
            walk = b.inset(c, 2) & ((d < p - 1) | (off > q + .02))
            b.top(walk, "fabric_oat2")
            trees(b, walk, int(walk.sum() / 75), z)
        else:
            roof = b.inset(c, 3)
            b.top(roof & (np.mod(a * r0 + 900, 16) < 9) & (np.abs(d - (r0 + r1) / 2) < 3), "window_dim")
        z0 = z


def houses(b, park):
    """What stands on the ring: the great hotel to the north, two wings, pavilions and pools to the south."""
    N, E, W = math.pi / 2, 0.0, math.pi
    terraces(b, N, ((244, 308, 1.02, 60), (247, 306, .84, 78), (250, 304, .65, 96), (253, 302, .45, 112), (256, 300, .23, 125)), 0)
    terraces(b, E - .10, ((252, 306, .34, 58), (261, 303, .24, 72), (269, 300, .13, 84)), 1)
    terraces(b, W + .10, ((252, 306, .34, 58), (261, 303, .24, 72), (269, 300, .13, 84)), 1)
    d, a = polar(b)
    south = park & (b.h() < 46) & (a < 0)
    for s in (-1, 1):
        terraces(b, -N + s * .62, ((254, 302, .15, 56), (264, 298, .09, 68)), 2)
        for q in (.36, .90):
            pool(b, 276 * math.cos(-N + s * q), CY + 276 * K * math.sin(-N + s * q), 17, 9, 43)
    south &= b.h() < 43
    trees(b, south & (np.abs(d - 276) > 7), 210, 42)
    # brass ribs over the gardens, where no house stands
    rib = (d < 310) & (d > 242) & (np.mod(a * 60 / math.tau, 1) < .05) & (spread(a, -N) > .24)
    arch = 48 + 18 * np.sqrt(np.clip(1 - ((d - 276) / 35) ** 2, 0, 1))
    i, j = np.nonzero(rib & (b.h() < 56))
    c, t, zz = b.g[i, j], arch[i, j][:, None], np.arange(b.g.shape[2])[None, :]
    c[(zz < t) & (zz > t - 3)] = M["gold2"]
    b.g[i, j] = c
    b.slab(b.disc(0, CY + 290 * K, 1.4), 122, 129, "steel2")                 # a mast on the highest roof
    b.slab(b.disc(0, CY + 290 * K, 2.2), 128, 131, "lamp_red")


def court(b):
    """The hub: the domed hall in a garden, on a drum of rooms."""
    d, a = polar(b)
    b.slab(d < 96, 4, 20, "gunmetal", rim="steel2")
    b.slab(d < 128, 16, 40, "corv_navy2", rim="gold2", top="hdeck2")
    facade(b, d < 128, 17, 39, a * 128 + 900, "gunmetal", .6, 7)
    walk = np.abs(d - 100) < 4
    b.top(walk, "fabric_oat2")
    b.top(walk & (np.abs(d - 100) < 1) & (np.mod(a * 98 + 900, 12) < 4), "lamp_amber")
    beds = (np.abs(d - 114) < 7) & (np.mod(a * 6 / math.tau, 1) > .1) & (np.mod(a * 6 / math.tau, 1) < .9) & (spread(a, -math.pi / 2) > .75)
    b.top(beds, "leaf1")
    trees(b, beds, 90, 40)
    for s in (-1, 1):
        pool(b, s * 82, CY - 32, 15, 8, 41)


def hall(b):
    """The gaming hall: a lit drum under a dome of glass."""
    x, y = b.x, b.y - CY - 2
    m, a = oval(b, 0, CY + 2, 66, 44), np.arctan2(y / 44, x / 66)
    b.slab(m, 38, 66, "ivory2", rim="gold2")
    facade(b, m, 38, 66, a * 60 + 500, "gold2", .95, 8, 6)
    q, a = np.hypot(x / 58, y / 37), np.arctan2(y / 37, x / 58)
    dome = 66 + 26 * np.sqrt(np.clip(1 - q * q, 0, 1))
    b.raise_to(q < 1, 64, dome, "glass")
    b.raise_to(q < .45, 64, dome, "window")
    b.raise_to((q < 1) & ((np.mod(a * 24 / math.tau, 1) < .07 / np.maximum(q, .25)) | (np.abs(np.mod(q * 4 + .5, 1) - .5) < .05)), 64, dome + 1, "gold2")


def quay(b):
    y0, z = QUAY
    b.slab((np.abs(b.x) < 14) & (b.y < CY - 236 * K) & (b.y > y0 + 4), 34, 47, "gunmetal2", rim="gold2", top="red_dark")
    m = np.hypot(np.maximum(np.abs(b.x) - 222, 0), b.y - y0) < 28
    b.slab(m, z - 10, z, "gunmetal2", rim="steel2", top="hdeck2")
    b.g[m & ~b.inset(m, 1) & (np.mod(b.x, 7) < 4), z - 7:z - 4] = M["window"]
    b.top(b.inset(m, 3) & ~b.inset(m, 4) & (np.mod(b.x, 10) < 5), "lamp_amber")
    for x in PADS:
        b.pad(x, y0, 20, z, "hdeck3", "ivory2", "lamp_amber")
    for x in (-142, -48, 48, 142):                   # lamp posts along the back of it
        b.slab(b.disc(x, y0 + 23, 1.3), z, z + 12, "gold2", top="lamp_white")


def main():
    b = Mother(813, 134)
    spokes(b)
    houses(b, ring(b))
    court(b)
    hall(b)
    sign(b, CY - 80, 42)
    quay(b)
    b.grime("gunmetal2", "bare_metal", 0.2)
    b.prune()
    b.write("vx_casino", (250, PADS[3], QUAY[0], 28, QUAY[1]))
    for k in range(b.g.shape[0] // 120):             # export() wants something in every piece
        if not b.g[k * 120:(k + 1) * 120].any():
            b.g[k * 120 + 60, 220, 0] = M["dark"]
    b.export("vx_casino")


if __name__ == "__main__":
    main()
