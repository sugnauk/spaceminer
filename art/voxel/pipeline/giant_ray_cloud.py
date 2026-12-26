"""The storm cloud ray: the Storm ray of the ash lands. A wide dark cloud with
lightning in it, whose hind edge is a torn veil. The veil moves in the shader
(voxel.gdshader skin_at) and is told how by the game (giants/cloud_ray.gd); it is
posed by the same code as its cousins (giant_ray.py, giants/ray_body.gd FORMS).

    skin             wings and body
    eye, eye_x       a narrow slit of light, and one that is shut
    tail_a, tail_x   lengths of the three ribbons it trails, whole and cut through
    blade            the point of a ribbon
    bust             all of it, small, for the job cards

Its colours are a book of their own (voxlib.py BOOKS "raycloud"). The first six
are the lightning, which the game lights by branches, front to back; the twelfth
is its dark heart, which the game turns to gold.

    python3 art/voxel/pipeline/giant_ray_cloud.py [part ...]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_ray import Fine, flow, smooth

SPAN = 160.0                   # half its width
MID = 11.0                     # height of its middle line in the skin
CELL = 0.62
SKIN = (196.0, 328.0, 30.0)
LEAD = (58, 55, 48, 40, 31, 20, 6, -12, -36)          # its front edge, and its back one without the veil, eighths of the way out
TRAIL = (-60, -64, -60, -52, -50, -46, -44, -40, -46)
BRANCH = ((14, 150, 1.62, 2.0), (0, 135, 1.95, 1.8), (-16, 85, 2.35, 1.5))      # where each leaves its heart, how long, which way, how thick


def plane(m, size, seed):
    return noise3((m.sx, m.sy, 1), size, seed)[:, :, 0]


def lightning(x, y, r):
    """How far every cell is from the nearest branch (1 = its edge), and which one that is."""
    far, which = np.full(x.shape, 99.0), np.zeros(x.shape, int)
    x0, y0, cell = x[0, 0], y[0, 0], x[1, 0] - x[0, 0]

    def seg(a, b, w, k):
        pad = w * 3 + 3
        i0, i1 = [int(np.clip((v - x0) / cell, 0, x.shape[0])) for v in (min(a[0], b[0]) - pad, max(a[0], b[0]) + pad)]
        j0, j1 = [int(np.clip((v - y0) / cell, 0, x.shape[1])) for v in (min(a[1], b[1]) - pad, max(a[1], b[1]) + pad)]
        if i1 <= i0 or j1 <= j0:
            return
        xx, yy = x[i0:i1, j0:j1], y[i0:i1, j0:j1]
        vx, vy = b[0] - a[0], b[1] - a[1]
        t = np.clip(((xx - a[0]) * vx + (yy - a[1]) * vy) / max(vx * vx + vy * vy, 1e-6), 0, 1)
        d = np.hypot(xx - a[0] - t * vx, yy - a[1] - t * vy) / w
        f = far[i0:i1, j0:j1]
        hit = d < f
        f[hit] = d[hit]
        which[i0:i1, j0:j1][hit] = k

    def grow(p, a, w, l, k, s, deep=0):
        while l > 0 and w > .35:
            st = r.uniform(4, 8.5)
            a += r.normal(0, .30)
            q = (p[0] + math.cos(a) * st, p[1] + s * math.sin(a) * st)
            seg(p, q, w, k)
            p = q
            l -= st
            w *= .955
            if r.random() < (.42 if deep < 2 else .16) and w > .5:
                grow(p, a + r.choice([-1, 1]) * r.uniform(.45, .95), w * .62, l * r.uniform(.3, .55), k, s, deep + 1)
            if abs(p[1]) > 150:
                break
            if not deep:
                a += (BRANCH[k][2] - a) * .25

    for s in (-1, 1):
        for k, (at, l, way, w) in enumerate(BRANCH):
            grow((at, s * 7), way, w, l, k, s)
    return far, which


def wounds(x, y, r):
    """What sixty years of its own storms have done to its front edge: a few
    bites torn out of it, a thin crack running in from each, and one old set of
    small claw marks. Gives how much is bitten off, and how far every cell is
    from a crack (1 = its rim)."""
    bite, far = np.zeros(x.shape), np.full(x.shape, 99.0)

    def line(p, q, w):
        vx, vy = q[0] - p[0], q[1] - p[1]
        t = np.clip(((x - p[0]) * vx + (y - p[1]) * vy) / (vx * vx + vy * vy), 0, 1)
        np.minimum(far, np.hypot(x - p[0] - t * vx, y - p[1] - t * vy) / w, out=far)

    def crack(p, a, long, w, deep=0):
        while long > 0 and w > .3:
            st = r.uniform(3, 6)
            a += r.normal(0, .42)
            q = (p[0] + math.cos(a) * st, p[1] + math.sin(a) * st)
            line(p, q, w)
            if not deep and r.random() < .3:
                crack(q, a + r.choice([-1, 1]) * r.uniform(.5, 1.0), long * .45, w * .75, 1)
            p, long, w = q, long - st, w * .92

    def front(b):
        return float(np.interp(b, np.linspace(0, SPAN, len(LEAD)), LEAD))

    for s in (-1, 1):
        for i in range(6):
            at = 32 + (i + r.uniform(.1, .9)) * 116 / 6
            wide, bit = (r.uniform(5, 8), r.uniform(4, 7)) if i % 3 == 0 else (r.uniform(2.5, 4), r.uniform(1.5, 3))
            off = (y * s - at) / wide
            skew = np.where(off < 0, 1.6, .8)          # steep on one side, ragged on the other
            bite = np.maximum(bite, bit * np.clip(1 - np.abs(off * skew) ** 1.3, 0, 1) * (1 + .22 * np.sin(y * 2.1 + i)))
            crack((front(at) - bit * .7, at * s), math.pi + s * r.uniform(-1.0, .2), r.uniform(7, 19), r.uniform(.65, 1.0))
    for i in range(3):                                 # something once had it by the wing
        p, a = (front(82 + i * 4.5) - 6 - i, 82 + i * 4.5), math.pi + .55
        for k in range(5):
            q = (p[0] + 2.8 * math.cos(a), p[1] + 2.8 * math.sin(a))
            line(p, q, .65 * math.sin(math.pi * (k + 1) / 6.5) + .2)
            p, a = q, a - .06
    return bite, far


def skin(cell=CELL):
    m = Fine(*SKIN, cell)
    X, Y, Z = m._grid()
    x, y = np.broadcast_arrays(X[:, :, 0], Y[:, :, 0])
    n = CELL / cell                                    # its grain stays the same size whatever the cells
    B = np.abs(y)
    t = np.clip(B / SPAN, 0, 1)
    big, med, fine = plane(m, 34 * n, 31), plane(m, 11 * n, 32), plane(m, max(2, 4 * n), 33)
    r = np.random.default_rng(5)
    lead = flow(LEAD, t) + 3.0 * np.sin(B * .09 + big * 3) * smooth(t, .3, .6)
    bite, split = wounds(x, y, np.random.default_rng(21))
    lead = lead - bite
    yy = y + 3.0 * np.sin(x * .07 + big * 4)           # the veil: every strip its own width and length
    edge = np.cumsum(np.concatenate([[0], r.uniform(9, 21, 40)]))
    j = np.clip(np.searchsorted(edge, yy + SPAN) - 1, 0, 39)
    f = np.clip((yy + SPAN - edge[j]) / (edge[j + 1] - edge[j]), 0, 1)
    strip = r.uniform(6, 34, 40)[j] * np.sin(np.pi * f) ** .55 * np.interp(B, [0, 24, 38, 125, 160], [.1, .2, 1.0, .9, .1])
    core = np.minimum(flow(TRAIL, t), lead - 2)
    trail = core - strip - 13 * smooth(B, 22, 60) * (1 - smooth(B, 120, 158))
    u = (lead - x) / np.maximum(lead - core, 1)
    wing = (x <= lead) & (x >= trail) & (B < SPAN)
    prof = (8.0 * (1 - t) ** 1.3 + 1.0) * np.sqrt(np.clip(1 - np.clip(1 - u / .2, 0, 1) ** 2, 0, 1)) * np.clip(1 - (u - .2) / .9, 0, 1) + .8
    ripple = 1.7 * np.sin(B * .16 + x * .05 + big * 6) * smooth(u, .45, 1.0) * smooth(B, 20, 50)
    dome = np.interp(x, [-62, -30, 14, 42, 62], [2, 8, 14, 13, 4]) * np.exp(-(B / np.interp(x, [-60, 0, 50], [13, 26, 30])) ** 2.2)
    top = np.where(wing, prof + dome + ripple + .8 * (med - .5) - 1.5 * np.clip(1.25 - split, 0, 1) + .7 * np.clip(1 - np.abs(split - 1.7) / .6, 0, 1), -99)
    bot = np.where(wing, -prof * .8 - dome * .35 - .4 + ripple, 99)

    M = V.M
    deep = np.clip(dome / 14 + .42 * (1 - t) + .55 * (big - .5) - .45 * np.clip(u - .22, 0, 1), 0, 1) + .16 * (med - .5) + .05 * (fine - .5)
    tone = np.select([deep > .62, deep > .36, deep > .17, deep > .02], [M["rc_heart"], M["rc_dark"], M["rc_cloud"], M["rc_cloud2"]], M["rc_pale"]).astype(np.uint8)
    tone[wing & ((x < trail + 2.2) | ((x > lead - 1.4) & (bite < .6)))] = M["rc_pale"]
    tone[wing & (x < trail + 1.0)] = M["rc_hem"]
    far, which = lightning(x - 11, y, np.random.default_rng(12))
    lit = wing & (top > bot) & (u > .10 + .05 * med) & ~((x > 33) & (B < 32))      # none over its edge, nor on its face
    for k in range(3):
        tone[lit & (which == k) & (far < 1.0)] = M["rc_halo%d" % (k + 1)]
        tone[lit & (which == k) & (far < .52)] = M["rc_vein%d" % (k + 1)]
    raw = wing & (bite > .6) & (x > lead - 2.6)         # torn cloth: pale where it frays, dark behind
    tone[raw] = M["rc_heart"]
    tone[raw & (x > lead - 1.2)] = M["rc_hem"]
    scar = wing & (top > bot) & ~((x > 26) & (B < 26))
    tone[scar & (split >= 1.25) & (split < 2.1) & (med > .42)] = M["rc_cloud2"]       # healed over at its lips
    tone[scar & (split < 1.25)] = M["rc_heart"]
    under = np.where(med > .5, M["rc_pale"], M["rc_hem"]).astype(np.uint8)

    z = Z - MID
    body = (top > bot)[:, :, None] & (z <= top[:, :, None]) & (z >= bot[:, :, None])
    m.g[body] = np.broadcast_to(tone[:, :, None], body.shape)[body]
    low = body & (z < np.minimum(bot + 1.4, -0.4)[:, :, None])
    m.g[low] = np.broadcast_to(under[:, :, None], body.shape)[low]
    return m


def eye(shut=False):
    """Runs along its own x (its front end is +x), looking out along its +z."""
    import os
    k = os.environ.get("EYE", "A")
    m = V.Model(40, 22, 8)
    X, Y, Z = m._grid()
    if k == "A":                                       # a hard slit, sharp at both ends, under a heavy brow
        for i in range(56):
            f = i / 55.
            w = min(f / .7, (1 - f) / .3)
            p = (-15 + 30 * f, -1.2 * w, 3.0)
            m.bar(p, (p[0] + .6, p[1], p[2]), 3.4 * w + .8, "rc_heart")
            if not shut:
                m.bar((p[0], p[1] - .4, 5.2), (p[0] + .6, p[1] - .4, 5.0), 2.6 * w + .3, "rc_eye2")
                m.bar((p[0], p[1] - .4, 6.0), (p[0] + .6, p[1] - .4, 6.4), 1.7 * w + .2, "rc_eye")
    elif k == "B":                                     # a black hollow with one small cold light far inside
        c = ((X - 2) / 1.5) ** 2 + Y ** 2
        m.fill((c < 40) & (Z < 5), "rc_heart")
        if not shut:
            m.fill((c < 9) & (Z < 6), "rc_eye2")
            m.fill((c < 4) & (Z < 7), "rc_eye")
    elif k == "D":                                     # three small ones in a row, the front one biggest
        for x, r in ((11, 3.6), (0.5, 2.8), (-8.5, 2.1)):
            c = (X - x) ** 2 + Y ** 2
            m.fill((c < (r + 1.5) ** 2) & (Z < 5), "rc_heart")
            if not shut:
                m.fill((c < r * r) & (Z < 6), "rc_eye2")
                m.fill((c < (r * .62) ** 2) & (Z < 7), "rc_eye")
    return m


def tail(cut=False):
    """A flat ribbon with a thread of light along it."""
    m = V.Model(34, 28, 34)
    X, Y, Z = m._grid()
    on = np.broadcast_to((np.maximum(np.abs(X) - 4.5, 0) / 2.6) ** 2 + (np.abs(Y) / 9.0) ** 2.2 + ((Z - 14) / 2.2) ** 2 < 1, m.g.shape)
    if cut:
        on = on & (X > -1.5 + 5 * (noise3(m.g.shape, 5, 8) - .5))
    m.fill(on, "rc_cloud")
    m.fill(on & (np.abs(Y) > 6), "rc_pale")
    m.fill(on & (np.abs(Y) < 1.1) & (Z > 14.6), "rc_dark" if cut else "rc_eye2")
    return m


def blade():
    m = V.Model(96, 14, 24)
    for i in range(60):
        f = i / 60.
        m.bar((-40 + 82 * f, 0, 12), (-40 + 82 * (f + .02), 0, 12), 4.4 * (1 - f) ** .8 + .6, "rc_cloud2" if f < .6 else "rc_hem")
    return m


PARTS = {"skin": skin, "bust": lambda: skin(1.5), "eye": eye, "eye_x": lambda: eye(True), "tail_a": tail, "tail_x": lambda: tail(True), "blade": blade}


def main():
    for n in sys.argv[1:] or PARTS:
        m = PARTS[n]()
        m.book = "raycloud"
        m.soft = False
        m.export("vx_gb_ray_cl_" + n, blend=False, preview=False)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
