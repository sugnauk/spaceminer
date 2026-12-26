"""The stone stingray: the Storm ray of the iron scrub. Heavy and low, crusted
with plates of rock, with its light in the cracks between them. It is posed by
the same game code as its cousin (giant_ray.py, giants/ray_body.gd FORMS).

    skin, skin_x     wings and body, and with the crust off its back
    eye, eye_x       and one that is shut
    tail_a, tail_b   lengths of its tail, plain and with a thorn
    tail_x           cut through
    blade            the barb at its end
    bust             all of it, small, for the job cards
    plate_K          a plate of its crust, thrown or fallen

Its colours are a book of their own (voxlib.py BOOKS "raystone"). The first six
are the cracks, which the game lights by thirds; the twelfth is the crust on its
back, which the game turns to gold.

    python3 art/voxel/pipeline/giant_ray_stone.py [part ...]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_ray import Fine, smooth

SPAN = 143.0                   # half its width
MID = 11.0                     # height of its middle line in the skin
CELL = 0.62
SKIN = (176.0, 300.0, 34.0)
PLATES = 74
VEINS = [("rs_vein1", "rs_halo1"), ("rs_vein2", "rs_halo2"), ("rs_vein3", "rs_halo3")]
TORN = ((-96, 8), (-63, 5), (52, 6), (74, 9), (112, 6))        # bites out of its hind edge: how far out, how big


def plane(m, size, seed):
    return noise3((m.sx, m.sy, 1), size, seed)[:, :, 0]


def cells(x, y, pts):
    """How far from the crack between two plates, and which plate."""
    d = np.stack([np.hypot(x - a, y - b) for a, b in pts])
    o = np.argsort(d, 0)[:2]
    near = np.take_along_axis(d, o[:1], 0)[0]
    return np.take_along_axis(d, o[1:2], 0)[0] - near, o[0]


def scatter():
    rng = np.random.default_rng(4)
    pts = []
    while len(pts) < PLATES:
        p = (rng.uniform(-84, 70), rng.uniform(-122, 122))
        if all(math.hypot(p[0] - a, p[1] - b) > 13.5 for a, b in pts):
            pts.append(p)
    return pts


def back(x, y):
    """The hump of its back, over its middle line."""
    return 17.5 * np.clip(1 - (x - 8) ** 2 / 80 ** 2 - (np.abs(y) / 58) ** 2, 0, 1) ** 0.9


def skin(bare=False, cell=CELL):
    m = Fine(*SKIN, cell)
    X, Y, Z = m._grid()
    x, y = np.broadcast_arrays(X[:, :, 0], Y[:, :, 0])
    k = CELL / cell                                    # its grain stays the same size whatever the cells
    B = np.abs(y)
    big, med, fine = plane(m, 30 * k, 1), plane(m, 12 * k, 3), plane(m, max(2, 5 * k), 2)
    round_ = np.arctan2(y, x - 6)

    # a blunt round kite, widest a little behind its shoulders, with an edge that ripples
    fx = x - 6 + B * 0.16
    long = np.where(fx > 0, 74.0, 84.0 - 22 * np.sin(np.pi * np.clip(B / SPAN, 0, 1)) ** 2)
    e = (np.abs(fx) / long) ** 1.22 + (B / SPAN) ** 1.30 - 0.05 * np.exp(-(B / 16) ** 2) * (x > 6)
    e = e + 0.05 * (big - .5) + np.where(e > .8, 0.022 * np.sin(round_ * 15 + big * 9), 0)
    on = e < 1
    for at, r in TORN:
        row = np.nonzero(on[:, int((at + SKIN[1] / 2) / cell)])[0]
        on &= np.hypot((x - x[row[0], 0]) * .8, (y - at) * (1.1 + .4 * fine)) > r * (.85 + .3 * med)

    top = back(x, y) + 6.0 * np.clip(1 - e, 0, 1) ** 0.55 + 1.0 + 1.6 * np.sin(round_ * 17 + big * 9) * smooth(e, .55, .95)
    for s in (-1, 1):                                  # a brow over each eye
        top = np.maximum(top, 14 + 10 * (1 - ((x - 38) / 15) ** 2 - ((y - s * 17) / 9.5) ** 2))
    bot = -(3 + 4.5 * np.clip(1 - e, 0, 1) ** .6)

    # plates of storm stone: thick on its shoulders, thinner outwards, none on its face
    gap, who = cells(x + 10 * (med - .5), y + 7.5 * (fine - .5), scatter())
    lift = np.random.default_rng(9).uniform(0, 1, PLATES)[who]
    cover = np.clip(1.1 - e * 1.35 + 0.4 * (big - .5), 0, 1) * (1 - smooth(x, 24, 40) * (B < 34))
    plate = on & (gap > 2.0) & (cover > 0.28 + 0.42 * lift)
    crust = plate & (B < 52) & (x < 26) & (x > -46) & (lift > .30)       # the ones that come off
    if not bare:
        top = top + np.where(plate, 1.2 + 2.6 * lift * cover * np.clip((gap - 2) / 4, 0, 1) ** .5, 0)
    else:
        top = top + np.where(plate & ~crust, 1.2 + 2.6 * lift * cover * np.clip((gap - 2) / 4, 0, 1) ** .5, 0) - np.where(crust, 1.2, 0)

    M = V.M
    tone = np.where(med > .52, M["rs_hide"], M["rs_hide2"]).astype(np.uint8)
    tone[e > .86] = M["rs_dark"]
    crack = on & (gap <= 2.0) & (cover > .36)
    tone[crack] = M["rs_dark"]
    tone[plate] = np.where(lift < .34, M["rs_hide"], np.where(lift < .72, M["rs_stone"], M["rs_hide2"]))[plate]
    tone[plate & (fine > .70)] = M["rs_pale"]
    tone[plate & (fine < .27)] = M["rs_hide2"]
    if bare:
        tone[crust] = np.where(fine > .5, M["rs_raw"], M["rs_raw2"])[crust]
    else:
        tone[crust & (gap > 3.4) & (fine > .34)] = M["rs_crust"]
    third = np.clip(((40 - x) / 30).astype(int), 0, 2)
    live = crack & (gap < 2) & (who % 3 != 0) & (np.abs(x - 6) < 62) & (B > 10) & (B < 84)
    halo = np.array([M[h] for _v, h in VEINS], np.uint8)[third]
    vein = np.array([M[v] for v, _h in VEINS], np.uint8)[third]
    lit = live & (gap < 1.5)
    tone[lit] = halo[lit]
    lit = live & (gap < max(.8, .5 * cell))
    tone[lit] = vein[lit]

    h = Z - MID
    body = on[:, :, None] & (h <= top[:, :, None]) & (h >= bot[:, :, None])
    m.g[body] = np.broadcast_to(tone[:, :, None], body.shape)[body]
    under = np.where(big > .55, M["rs_belly"], M["rs_pale"]).astype(np.uint8)
    low = body & (h < np.minimum(bot + 1.7, -0.4)[:, :, None])
    m.g[low] = np.broadcast_to(under[:, :, None], body.shape)[low]

    for s in (-1, 1):
        m.fill(((X - 41) / 6.0) ** 2 + ((Y - s * 23.5) / 4.0) ** 2 + ((Z - MID - 18.5) / 4.2) ** 2 < 1.7, "rs_dark")      # where its eye sits
        m.fill((((X - 26 - .3 * (np.abs(Y) - 19)) / 1.5) ** 2 + ((Y - s * 19) / 4.2) ** 2 < 1) & (m.g > 0) & (Z > MID + 8), "rs_dark")      # what it breathes through
    r = np.random.default_rng(3)
    for i in range(17):                                # thorns down its back, none like the next
        px, py = 30 - 6.3 * i + r.uniform(-1.6, 1.6), r.uniform(-2.2, 2.2)
        tall = r.uniform(5, 12) * (1 if 3 < i < 14 else .7)
        z0 = MID + 17.5 * max(0, 1 - (px - 8) ** 2 / 80 ** 2) ** .75 + 4
        m.bar((px, py, z0), (px - tall * .75, py + r.uniform(-1.5, 1.5), z0 + tall), r.uniform(2.4, 3.8), "rs_pale" if i % 3 else "rs_belly", r2=.6)
    return m


def eye(shut=False):
    """It looks up its own +z; a heavy lid along its back edge."""
    m = V.Model(18, 14, 12)
    X, Y, Z = m._grid()
    ball = (X / 6.6) ** 2 + (Y / 4.8) ** 2 + ((Z - 3) / 4.6) ** 2 < 1
    m.fill(ball, "rs_dark")
    if not shut:
        m.fill(ball & (np.abs(Y + .10 * X) < 2.1) & (np.abs(X) < 5.4) & (Z > 4), "rs_eye2")
        m.fill(ball & (np.abs(Y + .10 * X) < 1.1) & (np.abs(X) < 3.8) & (Z > 4), "rs_eye")
    lid = (X / 7.8) ** 2 + (Y / 6.0) ** 2 + ((Z - 3) / 5.6) ** 2 < 1
    m.fill(lid & ((Y > 2.2 + .12 * X) | shut), "rs_hide2")
    m.fill(lid & ((Y > 3.6 + .12 * X) | (shut & (noise3(m.g.shape, 3, 5) > .6))), "rs_stone")
    return m


def tail(kind):
    m = V.Model(34, 28, 34)
    X, Y, Z = m._grid()
    R, A = np.hypot(Y, Z - 14), np.arctan2(Y, Z - 14)
    n = noise3(m.g.shape, 6, 8)
    on = np.broadcast_to(np.maximum(np.abs(X) - 4.5, 0) ** 2 / 2.6 ** 2 + (R / 6.2) ** 2 < 1, m.g.shape)
    if kind == "x":
        on = on & (X > -1.5 + 4 * (n - .5))
    m.fill(on, "rs_hide2")
    m.fill(on & (np.abs(A) < 1.0 + .5 * (n - .5)), "rs_hide")
    m.fill(on & (np.abs(A) > 2.2), "rs_belly")
    m.fill(on & (n > .62), "rs_pale")
    if kind == "x":
        m.fill(on & (X < 1.0) & (R < 5), "rs_raw")
        m.fill(on & (X < 1.0) & (R < 2.4), "rs_halo2")
    if kind == "b":
        m.bar((2, 0, 19.2), (-6, 0, 26.2), 2.2, "rs_belly", r2=.5)
    return m


def blade():
    """The barb: a long saw of bone. The tail holds it by its -x end."""
    m = V.Model(96, 34, 26)
    m.bar((-44, 0, 12), (-20, 0, 12), 5.0, "rs_hide", r2=4.0)
    for i in range(50):
        t = i / 50.
        m.bar((-24 + 66 * t, 1.5 * math.sin(t * 3), 12 + 3 * t), (-24 + 66 * (t + .02), 1.5 * math.sin(t * 3 + .06), 12 + 3 * t), 4.2 * (1 - t) + .7, "rs_bone" if t > .35 else "rs_bone2")
    for i in range(9):
        t = .1 + .085 * i
        for s in (-1, 1):
            m.bar((-24 + 66 * t, s * 2 * (1 - t), 12 + 3 * t), (-32 + 66 * t, s * (8.5 - 6 * t), 12 + 3 * t), 1.6 * (1 - t) + .6, "rs_bone", r2=.4)
    return m


def plate(k):
    r = np.random.default_rng(30 + k)
    m = V.Model(26, 24, 12)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 60 + k)
    on = np.ones(m.g.shape, bool)
    for i in range(5 + k % 2):                         # broken off along straight lines
        a = math.tau * (i + r.uniform(-.25, .25)) / (5 + k % 2)
        on &= X * math.cos(a) + Y * math.sin(a) < r.uniform(6, 10.5)
    top = 6 + 1.6 * (n - .5) + .15 * X
    on &= (Z > 2.5 + .12 * Y) & (Z < top)
    m.fill(on, "rs_stone" if k % 2 else "rs_hide")
    m.fill(on & (n > .62), "rs_pale")
    m.fill(on & (Z < 3.6 + .12 * Y), "rs_dark")
    return m


PARTS = {"skin": skin, "skin_x": lambda: skin(True), "bust": lambda: skin(cell=1.5), "eye": eye, "eye_x": lambda: eye(True), "blade": blade,
         "tail_a": lambda: tail("a"), "tail_b": lambda: tail("b"), "tail_x": lambda: tail("x"), **{"plate_%d" % k: (lambda k=k: plate(k)) for k in range(4)}}


def main():
    for n in sys.argv[1:] or PARTS:
        m = PARTS[n]()
        m.book = "raystone"
        m.soft = False
        m.export("vx_gb_ray_st_" + n, blend=False, preview=False)
        print(n, m.g.shape)


if __name__ == "__main__":
    main()
