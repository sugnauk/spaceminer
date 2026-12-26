"""The Perihelion from space (the only casino): a stepped hotel curved round a
court with the domed hall in it, on trusses over a great round shield that keeps
the star off it, and a quay for the guests to the south.
Eight pieces and a json like a mothership's (warbases.py). No higher than 134
layers: a piece's sheet is 122 pixels wide a layer, and 16384 is the most.

    python3 art/voxel/pipeline/casino_out.py
"""
import math

import numpy as np

import voxlib as V
from warbases import Mother, smooth

M = V.M
CY = 20.0                      # the middle of the shield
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


def shield(b):
    """A shallow dish of dark plates, its northern edge glowing where the star strikes it."""
    x, y = b.x, b.y
    k, r = 0.60, 330.0
    d, an = np.hypot(x, (y - CY) / k) / r, np.arctan2((y - CY) / k, x)
    gap = np.abs(np.mod(an * 24 / math.tau + .5, 1) - .5) * d * r * math.tau / 24
    m = (d < 1) & (d > .2)
    b.raise_to(m, 0, 6 + 34 * d ** 2, "umbra_black")
    b.top(m & (gap > 2.2) & (np.mod(d * 27, 1) < .12), "opt_iron2")
    b.top(m & (np.mod(d * 9, 1) < .05), "gunmetal2")
    b.top(m & (gap < 2.2), "gunmetal")
    b.top(m & (gap < .7), "gold2")
    rim = (d < 1) & (d > .972)
    b.raise_to(rim, 20, 11 + 34 * d ** 2, "gold2")
    b.top(rim & (np.mod(an * 72 / math.tau, 1) < .16), "lamp_amber")
    b.raise_to((d < 1 + .013 * np.sqrt(np.clip(np.sin(an), 0, 1))) & (d >= .998) & (y > CY), 24, 9 + 34 * d ** 2, "ember")
    # radiators under the dish's lip, and the trusses that hold the house over it
    for i in range(24):
        a = (i + .5) * math.tau / 24
        u = x * math.cos(a) + (y - CY) / k * math.sin(a)
        v = -x * math.sin(a) + (y - CY) / k * math.cos(a)
        fin = (u > 262) & (u < 306) & (np.abs(v) < 17)
        if i % 3 != 1:
            b.raise_to(fin, 20, 10 + 34 * d ** 2, "gunmetal2")
            b.top(fin & (np.mod(v, 5) < 1.2), "steel2")
    for a in (.25, .75, 1.25, 1.75):
        a *= math.pi
        b.girder((60 * math.cos(a), CY + 44 * math.sin(a)), (255 * math.cos(a), CY + 255 * k * math.sin(a)), 7, 34, 44, "steel2", "lamp_amber")


def hotel(b):
    x, y = b.x, b.y
    d, a = np.hypot(x, (y - CY) / .72), np.arctan2((y - CY) / .72, x)
    b.slab(d < 176, 30, 40, "gunmetal2", rim="gold2", top="hdeck2")
    b.g[(d < 176) & (d > 174) & (np.mod(a * 176 + 900, 6) < 3.8), 33:37] = M["window"]
    court = (d < 108) & (np.abs(d - 98) < 4)
    b.top(court, "fabric_oat2")                      # the walk round the court, and its lamps
    b.top(court & (np.abs(d - 98) < 1) & (np.mod(a * 98 + 900, 12) < 4), "lamp_amber")
    north = np.abs(np.angle(np.exp(1j * (a - math.pi / 2))))
    for i, (r0, r1, wide, z) in enumerate(((112, 166, 2.05, 60), (118, 160, 1.72, 77), (124, 154, 1.36, 94), (128, 150, .98, 111), (131, 147, .58, 126))):
        c = (d > r0) & (d < r1) & (north < wide)
        b.slab(c, 38, z, "corv_navy2" if i % 2 else "umbra_black", rim="gold2", top="corv_navy")
        facade(b, c, max(38, z - 20), z, a * r0 + 900, "gunmetal", .55)
        # its roofs: gardens at both ends, plant and skylights between
        roof = b.inset(c, 3) & (b.h() == z)
        b.top(roof & (north < wide - .28) & (np.abs(d - (r0 + r1) / 2) < 2.2) & (np.mod(a * r0 + 900, 16) < 9), "window_dim")
        if i < 4:
            trees(b, b.inset(c, 2) & (north > wide - .24), 20, z)
    b.slab(b.disc(0, CY + 100, 1.4), 124, 130, "steel2")
    b.slab(b.disc(0, CY + 100, 2.2), 129, 132, "lamp_red")
    trees(b, (d < 92) & (d > 80) & (y < CY + 20), 60, 40)
    for s in (-1, 1):
        b.slab(oval(b, s * 84, CY - 30, 24, 12), 39, 43, "ivory", rim="ivory")
        q = oval(b, s * 84, CY - 30, 22, 10)
        b.g[q, 40:] = 0
        b.top(q, "liq_lit")
        b.top(q & (smooth(b.rng, q.shape, 6, 2) > .62), "neon_cyan2")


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
    b.slab((np.abs(b.x) < 12) & (b.y < -96) & (b.y > y0 + 4), 34, 44, "gunmetal2", rim="gold2", top="red_dark")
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
    shield(b)
    hotel(b)
    hall(b)
    sign(b, CY - 104, 44)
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
