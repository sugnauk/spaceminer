"""The spotted eagle ray: the Storm ray of the crystal gardens. A broad dark
diamond with its head sunk between its shoulders, and its light in spots. It is
posed by the same game code as its cousin (giant_ray.py, giants/ray_body.gd FORMS).

    skin             wings and body
    eye, eye_x       and one that is shut
    tail_a, tail_x   lengths of its tail, whole and cut through
    blade            the whip at its end
    bust             all of it, small, for the job cards
    star             a spot of light it has let go

Its colours are a book of their own (voxlib.py BOOKS "rayspotted"). The first six
are the spots, which the game lights by thirds, front to back; the twelfth is the
rings on its back, which the game turns to gold.

    python3 art/voxel/pipeline/giant_ray_spotted.py [part ...]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_ray import Fine, flow, smooth

SPAN = 160.0                   # half its width
MID = 11.0                     # height of its middle line in the skin
FORE = 4.0                     # the skin model's middle, ahead of the body's
CELL = 0.62
SKIN = (190.0, 328.0, 30.0)
LEAD = (44, 42, 35, 25, 13, 0, -14, -29, -47)         # its front and back edge, eighths of the way out
TRAIL = (-72, -65, -55, -47, -43, -42, -44, -47, -52)
HEAD = ((20, 34, 48, 60, 70, 77), (40, 31, 24.5, 20, 14, 2), (14, 15.5, 14, 10, 6, 1.5))      # along it: half its width, its height
EYE = (45.0, 24.5)


def plane(m, size, seed):
    return noise3((m.sx, m.sy, 1), size, seed)[:, :, 0]


def scatter(solid, cell):
    """Spots, big on its back and small out on the wings, none touching: (x, y, r)."""
    r = np.random.default_rng(21)
    ring = [(math.cos(a), math.sin(a)) for a in np.arange(8) * math.tau / 8]
    out = []

    def on(x, y):
        i = int(np.clip((x - FORE + SKIN[0] / 2) / cell, 0, solid.shape[0] - 1))
        j = int(np.clip((y + SKIN[1] / 2) / cell, 0, solid.shape[1] - 1))
        return solid[i, j]

    for _ in range(5000):
        x, y = r.uniform(-70, 54), r.uniform(-142, 142)
        size = r.uniform(.75, 1.2) * np.interp(abs(y), [0, 40, 142], [4.9, 4.4, 1.7]) * (1 if r.random() < .72 else .55) * (.7 if x > 30 else 1)
        if x > HEAD[0][2] or math.hypot(x - EYE[0], abs(y) - EYE[1]) < size + 8:
            continue
        if not all(on(x + (size + 3.2) * c, y + (size + 3.2) * s) for c, s in ring):
            continue
        if any(math.hypot(x - a, y - b) < size + c + np.interp(abs(y), [0, 140], [4.0, 4.5]) for a, b, c in out):
            continue
        out.append((x, y, size))
    return out


def skin(cell=CELL):
    m = Fine(*SKIN, cell)
    X, Y, Z = m._grid()
    x, y = np.broadcast_arrays(X[:, :, 0], Y[:, :, 0])
    x = x + FORE
    k = CELL / cell                                    # its grain stays the same size whatever the cells
    B = np.abs(y)
    t = np.clip(B / SPAN, 0, 1)
    big, med, fine = plane(m, 26 * k, 11), plane(m, 11 * k, 14), plane(m, max(2, 4 * k), 12)
    lead = flow(LEAD, t)
    trail = np.minimum(flow(TRAIL, t), lead - 2) + np.sin(B * .22 + big * 2) * smooth(B, 30, 60) * (1 - smooth(B, 130, 155))
    u = (lead - x) / np.maximum(lead - trail, 1)
    wing = (u >= 0) & (u <= 1) & (B < SPAN)
    thick = 9.5 * (1 - t) ** 1.2 + 1.4
    prof = thick * np.sqrt(np.clip(1 - np.clip(1 - u / .16, 0, 1) ** 2, 0, 1)) * np.cos(np.pi / 2 * np.clip((u - .16) / .84, 0, 1)) ** .8 + .9
    dome = np.interp(x, [-74, -45, -8, 22, 44], [2.5, 8, 13.5, 13.5, 8]) * (.5 + .5 * np.cos(np.pi * np.clip(B / np.interp(x, [-74, -30, 20], [16, 46, 54]), 0, 1)))
    top, bot = np.where(wing, prof + dome, -99), np.where(wing, -prof * .7 - dome * .4 - .5, 99)

    at, wide, high = HEAD                              # its head: no neck, a short round snout
    w = np.interp(x, at, wide) * np.where(x > at[4], np.sqrt(np.clip(1 - ((x - at[4]) / (at[5] - at[4])) ** 2, 0, 1)), 1)
    q = np.clip(1 - (B / np.maximum(w, .1)) ** 2.2, 0, 1) ** .5
    head = (x > at[0]) & (x < at[5]) & (B < w)
    h = np.interp(x, at, high)
    top = np.where(head, np.maximum(top, h * q * smooth(x, at[0], at[1])), top)
    bot = np.where(head, np.minimum(bot, -h * .5 * q), bot)
    solid = top > bot

    M = V.M
    tone = np.full(x.shape, M["rp_hide2"], np.uint8)
    tone[(dome > 4 + 3 * big) | (head & (h * q > 4))] = M["rp_hide"]
    fold = np.abs(np.sin((B * 1.02 + x * .35) * .21))
    tone[wing & (fold < .10) & (B > 44) & (u > .3)] = M["rp_dark"]
    tone[wing & (u > .955)] = M["rp_pale2"]
    tone[(u < .03) & (B > 30) & ~head] = M["rp_snout"]
    tone[head & (x > at[3] + 3 * med)] = M["rp_snout"]
    for i, (px, py, r) in enumerate(scatter(solid, cell)):
        d = np.hypot((x - px) * (1 + .2 * math.sin(i)), (y - py) * (1 - .2 * math.sin(i))) / r + .18 * (fine - .5)
        third = 1 if px > 4 else 2 if px > -22 else 3
        crest = abs(py) < 40 and -46 < px < 26 and r > 2.6
        if crest:
            tone[solid & (d < 1.75)] = M["rp_ring"]
        tone[d < 1.22] = M["rp_dark"]
        tone[d < 1] = M["rp_halo%d" % third]
        tone[d < .74] = M["rp_spot%d" % third]
        if r > 3.2 and i % 3 != 1:
            tone[d < .45] = M["rp_hide"]
    under = np.where((u > .9) | (B > 145), M["rp_pale2"], M["rp_pale"]).astype(np.uint8)

    z = Z - MID
    body = solid[:, :, None] & (z <= top[:, :, None]) & (z >= bot[:, :, None])
    m.g[body] = np.broadcast_to(tone[:, :, None], body.shape)[body]
    low = body & (z < np.minimum(bot + 2.4, -0.4)[:, :, None])
    m.g[low] = np.broadcast_to(under[:, :, None], body.shape)[low]
    for i in range(16):                                # the small fin at the root of its tail
        f = i / 15.
        m.bar((-62 - 10 * f - FORE, 0, MID + 4), (-72 - 10 * f - FORE, 0, MID + 6 + 9 * f ** .7 * (1 - .3 * f)), 1.6 - .6 * f, "rp_hide2", r2=.8)
    return m


def eye(shut=False):
    """It looks out along its own +z."""
    m = V.Model(18, 14, 12)
    X, Y, Z = m._grid()
    ball = (X / 6.4) ** 2 + (Y / 4.8) ** 2 + ((Z - 2) / 4.4) ** 2 < 1
    m.fill(ball, "rp_dark")
    if not shut:
        m.fill(ball & ((X / 4.6) ** 2 + (Y / 2.6) ** 2 < 1) & (Z > 3), "rp_black")
        m.fill(ball & (((X - 1) / 2.9) ** 2 + (Y / 1.5) ** 2 < 1) & (Z > 3), "rp_eye")
    lid = (X / 7.4) ** 2 + (Y / 5.8) ** 2 + ((Z - 2) / 5.2) ** 2 < 1
    m.fill(lid & ((Y > 2.4) | shut), "rp_hide")
    return m


def tail(cut=False):
    m = V.Model(34, 28, 34)
    X, Y, Z = m._grid()
    R, A = np.hypot(Y, Z - 14), np.arctan2(Y, Z - 14)
    n = noise3(m.g.shape, 6, 8)
    on = np.broadcast_to(np.maximum(np.abs(X) - 4.5, 0) ** 2 / 2.6 ** 2 + (R / 5.4) ** 2 < 1, m.g.shape)
    if cut:
        on = on & (X > -1.5 + 4 * (n - .5))
    m.fill(on, "rp_dark")
    m.fill(on & (np.abs(A) < 1.0 + .5 * (n - .5)), "rp_hide2")
    m.fill(on & (np.abs(A) > 2.2), "rp_pale2")
    if cut:
        m.fill(on & (X < 1.0) & (R < 4), "rp_raw")
    return m


def blade():
    m = V.Model(96, 14, 24)
    for i in range(60):
        t = i / 60.
        m.bar((-40 + 82 * t, 0, 12), (-40 + 82 * (t + .02), 0, 12), 4.4 * (1 - t) ** .8 + .6, "rp_hide2" if t < .6 else "rp_pale2")
    return m


def star():
    m = V.Model(16, 16, 16)
    X, Y, Z = m._grid()
    R = np.sqrt(X ** 2 + Y ** 2 + (Z - 8) ** 2)
    m.fill(R < 5.6, "rp_star2")
    m.fill(R < 4.4, "rp_star")
    return m


PARTS = {"skin": skin, "bust": lambda: skin(1.5), "eye": eye, "eye_x": lambda: eye(True), "tail_a": tail, "tail_x": lambda: tail(True), "blade": blade, "star": star}


def main():
    for n in sys.argv[1:] or PARTS:
        m = PARTS[n]()
        m.book = "rayspotted"
        m.soft = False
        m.export("vx_gb_ray_sp_" + n, blend=False, preview=False)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
