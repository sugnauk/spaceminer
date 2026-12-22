"""Animals that hunt you (vx_an_*), in fine voxels (see finer.py): one for
each kind of country, beside the stalker and ravager in fauna.py.

Run from the repo root:
    python3 art/voxel/pipeline/predators.py [names...] [--fast]

| Model | What |
|---|---|
| burrower | deserts: a plated worm that comes up under you, jaws in four |
| rimeclaw | snow: a shaggy long-armed hunter, ice grown through its back |
| mirejaw | swamps: six legs, a long flat jaw, a back like a drifting log |
| razorwing | high rock and jungle: a wide-winged diver with a barbed tail |

Every animal faces +x. Poses: "" calm, "_a" attacking.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V, noise3  # noqa: E402
from vharr_foot import chain, plate  # noqa: E402

M = V.M


def spots(m, frm, to, scale, cut, seed, low=False):
    n = noise3(m.g.shape, scale, seed)
    m.g[(m.g == M[frm]) & ((n < cut) if low else (n > cut))] = M[to]


# ---------------------------------------------------------------- burrower


def burrower(pose):
    """Out of the ground: calm it lies half sunk, only its back showing;
    attacking it stands up out of a crater."""
    up = pose == "_a"
    m = V.Model(56, 40, 48 if up else 26)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 3.0, 21)
    if up:
        path = [(-9.0, 0, -3.0), (-10.4, 0, 6.0), (-9.4, 0, 14.0), (-5.6, 0, 21.6), (0.4, 0, 26.4), (7.0, 0, 27.0), (12.4, 0, 24.0)]
        rad = [6.6, 6.6, 6.3, 6.0, 5.6, 5.2, 4.6]
    else:
        path = [(-25.0, 0, -4.0), (-18.0, 0, 1.6), (-10.0, 0, 3.6), (-2.0, 0, 2.4), (4.0, 0, 1.4), (10.0, 0, 4.4), (16.0, 0, 5.4)]
        rad = [4.4, 5.2, 5.9, 6.0, 5.8, 5.2, 4.6]
    P = np.array(path, float)
    ts = np.linspace(0, len(P) - 1.001, 30)
    pts = [(P[int(t)] * (1 - t % 1) + P[int(t) + 1] * (t % 1), rad[int(t)] * (1 - t % 1) + rad[int(t) + 1] * (t % 1)) for t in ts]
    for (a, r), (b, r2) in zip(pts, pts[1:]):
        m.bar(a, b, r * 0.9, "fabric_oat2", r2=r2 * 0.9)
    # rings of shell, each lapping the next towards the tail, spined at the edges
    ks = np.linspace(0.15, len(P) - 1.35, 12 if up else 13)
    for t in ks:
        i, f = int(t), t % 1
        c = P[i] * (1 - f) + P[i + 1] * f
        d = P[i + 1] - P[i]
        d = d / np.linalg.norm(d)
        r = rad[i] * (1 - f) + rad[i + 1] * f
        along = (X - c[0]) * d[0] + (Z - c[2]) * d[2]
        nx, nz = -d[2], d[0]                                     # up out of the back
        side = (X - c[0]) * nx + (Z - c[2]) * nz
        q = np.hypot(side, Y)
        w = 1.9
        fl = r * (1.02 + 0.07 * np.clip((1 - along / w), 0, 2))
        on = (np.abs(along) < w) & (q < fl) & (q > r * 0.76) & (side > -r * 0.42)
        m.fill((np.abs(along) < 0.4) & (q < r * 0.93) & (side < 0), "ter_path")
        m.fill(on, "rusty")
        m.fill(on & (along < -w + 0.8), "bark2")
        m.fill(on & (along > w - 0.7), "rust2")
        for a in (0.0, 0.85, -0.85, 1.6, -1.6):
            ca, sa = math.cos(a), math.sin(a)
            p = np.array((c[0] + nx * r * ca - d[0] * 0.6, r * sa, c[2] + nz * r * ca - d[2] * 0.6))
            e = p + np.array((nx * ca, sa, nz * ca)) * (2.8 if a == 0 else 2.0) - d * 1.9
            m.bar(p, e, 0.85, "fabric_oat2", r2=0.35)
    # the mouth: four hooked jaws round a ring of teeth
    h, back = P[-1], P[-2]
    d = (h - back) / np.linalg.norm(h - back)
    u = np.array((-d[2], 0, d[0]))
    s = np.array((0, 1.0, 0))
    along = (X - h[0]) * d[0] + (Z - h[2]) * d[2]
    side = (X - h[0]) * u[0] + (Z - h[2]) * u[2]
    q = np.hypot(side, Y)
    r = rad[-1]
    m.fill((along > -1.6) & (along < 2.4) & (q < r * 1.1), "rusty")
    m.fill((along > 1.6) & (along < 2.6) & (q < r * 1.12) & (q > r * 0.8), "bark2")
    m.fill((along > (-0.6 if up else 1.0)) & (along < 4) & (q < r * 0.84), "red2")
    m.fill((along > (-0.6 if up else 1.0)) & (along < 0.6 + (0 if up else 1.2)) & (q < r * 0.55), "umbra_black")
    wide = 1.5 if up else 0.92
    if up:
        for k in range(14):
            a = k * math.tau / 14
            v = u * math.cos(a) + s * math.sin(a)
            m.bar(h + v * r * 0.84 + d * 1.6, h + v * r * 0.4 + d * 2.6, 0.5, "ivory2", r2=0.28)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        v = u * math.cos(a) + s * math.sin(a)
        p0 = h + v * r * 0.92 + d * 1.0
        p1 = h + v * r * (wide + 0.12) + d * 5.0
        p2 = h + v * r * (wide * 0.62) + d * 9.4
        m.bar(p0, p1, 1.9, "rusty", r2=1.4)
        m.bar(p0 + v * 0.8, p1 + v * 0.7, 1.3, "bark2", r2=0.9)
        m.bar(p1, p2, 1.25, "fabric_oat2", r2=0.4)
        for f in (0.35, 0.75):
            b = p0 * (1 - f) + p1 * f
            m.bar(b, b - v * 1.9 + d * 0.9, 0.5, "ivory2", r2=0.28)
    for sd in (-1, 1):                                            # pit eyes, small and many
        for k in range(3):
            e = h + u * r * 0.72 + s * sd * r * (0.45 + k * 0.17) - u * k * 1.0 - d * (k * 0.5 - 0.4)
            m.dot(e[0], e[1], e[2] + 0.3, "lamp_amber", 0.6)
    spots(m, "rusty", "rust_streak", 2.2, 0.66, 3)
    spots(m, "rusty", "ter_sand", 2.6, 0.24, 4, low=True)
    # the ground it broke: a ring of thrown sand and clods
    if up:
        e = np.hypot((X + 9.4) / 1.05, Y)
        h2 = 5.6 * np.exp(-((e - 10.2) / 3.2) ** 2) + (n - 0.5) * 2.6
        m.fill((Z < h2) & (e < 17) & (e > 5.4), "ter_sand", only_empty=True)
        rng = np.random.default_rng(5)
        for _ in range(26):
            a, q2 = rng.random() * math.tau, 9 + rng.random() * 8
            m.dot(-9.4 + math.cos(a) * q2, math.sin(a) * q2, 1.2 + rng.random() * 2.6, ("ter_sand", "ter_dirt")[int(rng.random() * 2)], 0.7 + rng.random() * 0.9)
    else:
        w = np.abs(Y) + np.clip(np.abs(X + 2) - 18, 0, 20) * 0.8
        h2 = 2.7 * np.exp(-((w - 7.0) / 2.6) ** 2) + (n - 0.5) * 1.6
        m.fill((Z < h2) & (w < 12), "ter_sand", only_empty=True)
    spots(m, "ter_sand", "ter_dirt", 1.8, 0.7, 6)
    return m


# ---------------------------------------------------------------- rimeclaw


def rimeclaw(pose):
    m = V.Model(50, 42, 42)
    X, Y, Z = m._grid()
    up = pose == "_a"
    fur, under, skin = "ivory", "fabric_oat2", "smoke_dark"
    # body: high shoulders, low hips; it walks on its knuckles, and rears to strike
    hip = np.array((-7.0, 0, 9.4))
    sh = np.array((4.6, 0, 16.4)) if not up else np.array((0.6, 0, 21.0))
    m.bar(hip, sh, 5.0, fur, r2=6.6)
    m.ellipsoid((sh[0] - 0.6, 0, sh[2] + 0.6), (6.4, 7.8, 6.6), fur)
    n = noise3(m.g.shape, 1.7, 31)
    m.fill((m.g == M[fur]) & (Z < hip[2] + (X - hip[0]) * (0.6 if not up else 1.3) - 1.6), under)
    for sd in (-1, 1):
        a = both = None
        # hind legs
        a, b, c = (-7.4, sd * 3.6, 8.6), (-4.4, sd * 5.0, 5.0), (-7.0, sd * 5.0, 1.2)
        m.bar(a, b, 3.1, fur, r2=2.3)
        m.bar(b, c, 2.0, skin, r2=1.6)
        for k in (-1, 0, 1):
            m.bar((c[0] + 1.0, c[1] + k * 1.2, 1.0), (c[0] + 4.0, c[1] + k * 1.6, 0.6), 0.75, "fabric_oat2", r2=0.4)
        # long arms, bare from the elbow, with hooked claws
        s = (sh[0] + 0.6, sd * 6.4, sh[2] - 0.6)
        if not up:
            fx = 2.2 if sd > 0 else -0.6
            e, h = (sh[0] + 1.0 + fx * 0.6, sd * 9.4, 9.0), (sh[0] + 3.4 + fx, sd * 8.8, 1.8)
        elif sd > 0:
            e, h = (6.4, 11.6, 24.4), (12.8, 11.4, 30.6)
        else:
            e, h = (6.0, -11.0, 17.0), (14.0, -8.0, 17.4)
        m.bar(s, e, 3.3, fur, r2=2.5)
        m.bar(e, h, 2.1, skin, r2=2.0)
        m.dot(h[0], h[1], h[2], skin, 2.3)
        m.bar((e[0], e[1], e[2] + 0.6), (e[0] - 2.8, e[1] + sd * 1.2, e[2] + 1.8), 1.2, "rock_ice", r2=0.4)
        w = np.array(h) - np.array(e)
        w = w / np.linalg.norm(w)
        for k in range(4):
            y = (k - 1.5) * 1.15
            p = np.array(h) + np.array((0.8, y, 0))
            if up:
                q = p + w * 3.0 + np.array((0.6, y * 0.3, 0.2))
                m.bar(p, q, 0.75, "fabric_oat2", r2=0.6)
                m.bar(q, q + np.array((2.2, 0, -2.4)), 0.6, "ivory2", r2=0.3)
            else:
                m.bar(p, p + np.array((3.0, y * 0.3, -0.6)), 0.75, "fabric_oat2", r2=0.6)
                m.bar(p + np.array((3.0, y * 0.3, -0.6)), p + np.array((4.8, y * 0.4, -1.4)), 0.55, "ivory2", r2=0.3)
    # shag: hanging locks under the body and arms
    g0 = m.g == M[fur]
    left = np.where(g0, 7, 0)                                     # how much further a lock may hang
    lock = noise3((m.sx, m.sy, 1), 1.5, 8)[:, :, 0]
    for z in range(m.sz - 2, 1, -1):
        s = (left[:, :, z + 1] > 0) & (m.g[:, :, z] == 0) & (lock > 0.42)
        m.g[:, :, z][s] = M[fur] if z % 5 else M[under]
        keep = noise3((m.sx, m.sy, 1), 2.0, 100 + z)[:, :, 0] > 0.25
        left[:, :, z][s & keep] = left[:, :, z + 1][s & keep] - 1
    m.g[(m.g == M[fur]) & (n > 0.68)] = M["white2"]
    m.g[(m.g == M[fur]) & (n < 0.3)] = M["fabric_oat"]
    # ice grown through the back
    ax = (sh - hip) / np.linalg.norm(sh - hip)
    nrm = np.array((-ax[2], 0, ax[0]))
    rng = np.random.default_rng(12)
    for k in range(17):
        t = 0.12 + 0.98 * (k // 3) / 5.0
        y = (0, 3.0, -3.0)[k % 3] * (0.75 + 0.3 * t)
        c = hip + (sh - hip) * t
        r = 5.2 + 1.8 * t - abs(y) * 0.22
        p = c + nrm * (r - 1.0) + np.array((0, y, 0))
        L = (3.2 + 4.4 * math.sin(min(t, 1) * math.pi * 0.8)) * (0.8 + rng.random() * 0.45) * (1.0 if y == 0 else 0.75)
        e = p + (nrm * 0.85 - ax * 0.45 + np.array((0, y * 0.14, 0))) * L
        m.bar(p, e, 1.35, "rock_ice", r2=0.4)
        m.bar(p * 0.45 + e * 0.55, e, 0.75, "helix_white", r2=0.3)
    # head: bare dark hide, heavy brow, sabre teeth
    h = sh + (np.array((6.4, 0, -0.6)) if not up else np.array((5.4, 0, 3.6)))
    m.bar(sh + np.array((3, 0, 0)), h, 4.4, fur, r2=3.6)
    m.ellipsoid((h[0] + 0.8, 0, h[2]), (3.6, 3.5, 3.4), skin)
    m.bar((h[0] - 0.6, 0, h[2] + 2.0), (h[0] + 1.6, 0, h[2] + 2.0), 2.9, fur, r2=2.0)
    m.bar((h[0] + 1.6, 0, h[2] - 0.2), (h[0] + 7.0, 0, h[2] - 1.4), 2.5, skin, r2=1.7)
    m.bar((h[0] + 1.0, 0, h[2] + 2.0), (h[0] + 6.8, 0, h[2] + 0.0), 0.7, "rock_ice", r2=0.5)
    gape = 2.6 if up else 0.6
    m.bar((h[0] + 1.2, 0, h[2] - 2.6), (h[0] + 6.2, 0, h[2] - 2.6 - gape), 1.8, skin, r2=1.2)
    if up:
        m.bar((h[0] + 1.6, 0, h[2] - 2.0), (h[0] + 4.6, 0, h[2] - 2.0 - gape * 0.5), 1.1, "red2")
    for sd in (-1, 1):
        m.bar((h[0] + 7.0, sd * 1.4, h[2] - 1.8), (h[0] + 6.6, sd * 1.7, h[2] - 7.2), 0.75, "ivory2", r2=0.32)
        m.bar((h[0] + 5.4, sd * 1.2, h[2] - 2.6 - gape), (h[0] + 5.8, sd * 1.4, h[2] - 0.6 - gape), 0.5, "ivory2", r2=0.28)
        m.bar((h[0] + 3.4, sd * 0.6, h[2] + 1.6), (h[0] + 2.6, sd * 2.8, h[2] + 2.0), 0.9, skin)              # brow
        m.dot(h[0] + 4.0, sd * 1.75, h[2] + 0.7, "lamp_blue", 0.45)
        m.bar((h[0] - 0.6, sd * 2.8, h[2] + 2.4), (h[0] - 1.0, sd * 5.6, h[2] + 4.4), 1.3, "rock_ice", r2=0.8)   # horns of ice
        m.bar((h[0] - 1.0, sd * 5.6, h[2] + 4.4), (h[0] + 2.0, sd * 6.4, h[2] + 7.2), 0.85, "helix_white", r2=0.35)
    spots(m, skin, "smoke", 2.0, 0.62, 7)
    return m


# ----------------------------------------------------------------- mirejaw


def mirejaw(pose):
    m = V.Model(68, 34, 26)
    X, Y, Z = m._grid()
    snap = pose == "_a"
    hide, dark, belly = "olive2", "bark2", "olive"
    zb = 5.0
    # legs, three a side, sprawled
    for i, x in enumerate((9.0, 0.6, -7.6)):
        for sd in (-1, 1):
            f = (1.4, -0.8, 0.6)[i] * sd
            a, b, c = (x, sd * 4.4, zb), (x + 1.2 + f, sd * 9.4, zb + 2.0), (x + 2.0 + f, sd * 11.4, 1.0)
            m.bar(a, b, 2.2, hide, r2=1.7)
            m.bar(b, c, 1.5, dark, r2=1.2)
            for k in (-1, 0, 1):
                m.bar(c, (c[0] + 2.8, c[1] + k * 1.5, 0.6), 0.75, "fabric_oat2", r2=0.35)
    # a long low body and tail
    spine = [(12.0, 0, zb + 0.8), (4.0, 0, zb + 1.2), (-5.0, 0, zb + 1.0), (-12.0, 0, zb), (-20.0, 1.6, 3.4), (-27.0, 5.0, 2.4), (-32.0, 9.6, 1.8)]
    wid = [4.6, 6.4, 6.2, 4.6, 3.0, 1.9, 0.8]
    for (a, wa), (b, wb) in zip(zip(spine, wid), zip(spine[1:], wid[1:])):
        for t in np.linspace(0, 1, 8):
            p = [u + (v - u) * t for u, v in zip(a, b)]
            w = wa + (wb - wa) * t
            m.ellipsoid(p, (2.4, w, min(w, 4.4) * 0.95), hide)
    m.fill((m.g == M[hide]) & (Z < 3.2), belly)
    # armour in rows, like bark: two high keels and studs between
    for k in range(20):
        t = k / 19.0
        s = t * (len(spine) - 1.01)
        i, f = int(s), s % 1
        p = [u + (v - u) * f for u, v in zip(spine[i], spine[i + 1])]
        w = wid[i] + (wid[i + 1] - wid[i]) * f
        top = p[2] + min(w, 4.4) * 0.9
        for sd in (-1, 1):
            q = (p[0], p[1] + sd * w * 0.42, top - 0.4)
            m.bar(q, (q[0] - 1.7, q[1] + sd * 0.4, q[2] + 2.3 * (1 - t * 0.45)), 1.15 - t * 0.4, dark, r2=0.4)
            if w > 3:
                q = (p[0] + 0.8, p[1] + sd * w * 0.82, top - 1.9)
                m.bar(q, (q[0] - 1.2, q[1] + sd * 1.1, q[2] + 0.9), 0.95, "bark", r2=0.4)
        m.dot(p[0] + 0.7, p[1], top + 0.1, "bark", 0.95)
    # moss, weed and mushrooms growing on it
    n = noise3(m.g.shape, 3.2, 41)
    h = m.heights()
    ii, jj = np.nonzero(h)
    for i, j in zip(ii, jj):
        k = h[i, j] - 1
        if n[i, j, k] > 0.6 and i < m.sx * 0.72 and k > 9:
            m.g[i, j, k] = M["ter_moss" if (i + j) % 3 else "leaf1"]
            if (i * 7 + j * 3) % 11 == 0 and k + 2 < m.sz:
                m.g[i, j, k + 1:k + 3] = M["leaf3"]
    for x, y, z in ((-2, 2.6, 11.4), (-4, -3.4, 10.6), (4.6, -2.6, 11.4)):
        m.bar((x, y, z - 1.6), (x, y, z + 0.6), 0.45, "fabric_oat")
        m.ellipsoid((x, y, z + 1.0), (1.5, 1.5, 0.8), "fabric_rust")
    # the head: a long flat jaw that drops like a gate
    hx, hz = 13.0, zb + 1.4
    lift = 6.0 if snap else 0.7
    m.ellipsoid((hx, 0, hz + 0.4), (4.6, 5.2, 3.6), hide)
    L = 17.0
    for t in np.linspace(0, 1, 26):
        w = 4.9 * (1 - 0.42 * t) + (0.9 if t > 0.86 else 0)
        x = hx + 1.6 + L * t
        zt = hz + 1.2 + lift * t
        m.ellipsoid((x, 0, zt), (1.1, w, 1.5 - 0.35 * t), hide)
        m.ellipsoid((x - 0.4, 0, zt - 0.9), (0.9, w * 0.82, 0.7), "red2" if snap else dark)
        zl = max(1.5, hz - 1.7 - t * (1.4 if snap else 0.5))
        m.ellipsoid((x - 0.6, 0, zl), (1.1, w * 0.92, 1.1), belly)
        if snap:
            m.ellipsoid((x - 0.8, 0, zl + 0.8), (0.9, w * 0.7, 0.5), "red2")
    for k in range(9):
        t = 0.16 + k * 0.1
        w = 4.9 * (1 - 0.42 * t) + 0.2
        x = hx + 1.6 + L * t
        big = 1.0 if k in (2, 5, 8) else 0.62
        for sd in (-1, 1):
            zt = hz + 1.0 + lift * t
            m.bar((x, sd * w, zt), (x + 0.2, sd * (w + 0.35), zt - 3.2 * big), 0.6 * big + 0.12, "ivory2", r2=0.28)
            zl = max(1.5, hz - 1.7 - t * (1.4 if snap else 0.5))
            m.bar((x + 0.9, sd * w * 0.95, zl), (x + 0.9, sd * (w + 0.1), zl + 2.6 * big), 0.55 * big + 0.1, "fabric_oat2", r2=0.28)
    for sd in (-1, 1):                                            # eyes on stalks of bone, high on the skull
        m.bar((hx + 1.6, sd * 2.6, hz + 2.4), (hx + 1.8, sd * 3.0, hz + 4.8), 1.35, dark, r2=1.15)
        m.dot(hx + 2.7, sd * 3.2, hz + 4.9, "lamp_amber", 0.5)
        m.bar((hx - 1.0, sd * 4.4, hz + 1.8), (hx - 4.0, sd * 7.4, hz + 3.4), 1.3, "bark", r2=0.45)
        m.dot(hx + L * 0.98 + 1.4, sd * 1.2, hz + 2.4 + lift, dark, 0.75)
    spots(m, hide, dark, 2.0, 0.68, 9)
    spots(m, hide, "olive", 2.4, 0.26, 10, low=True)
    return m


# --------------------------------------------------------------- razorwing


def razorwing(pose):
    """In the air: wings level and gliding, or swept back in the dive."""
    m = V.Model(54, 74, 32)
    X, Y, Z = m._grid()
    dive = pose == "_a"
    hide, web, edge = "war_gun2", "rust2", "ochre2"
    tilt = -0.34 if dive else 0.05                                 # nose down in the dive

    def P(x, y, z):
        return np.array((x, y, z + x * tilt + 14.0))
    for t in np.linspace(0, 1, 16):
        x = 8 - 18 * t
        w = 2.7 * math.sin(math.pi * (0.22 + 0.72 * t)) + 0.5
        p = P(x, 0, 0)
        m.ellipsoid(p, (1.8, w, w * 0.95), hide)
        m.ellipsoid(p - (0, 0, w * 0.5), (1.4, w * 0.75, w * 0.6), edge)
    # wings: a strong arm, four fingers, hide between them
    n = noise3(m.g.shape, 2.6, 51)
    for sd in (-1, 1):
        if dive:
            el, wr = (4.6, 9.0, 4.4), (0.6, 17.0, 6.0)
            tips = [(-15.6, 27.0, 7.8), (-17.6, 20.0, 6.0), (-16.0, 13.0, 4.4), (-13.0, 7.0, 2.6), (-9.5, 1.6, 0.6)]
        else:
            el, wr = (6.0, 9.6, 4.0), (8.6, 19.0, 5.4)
            tips = [(-3.6, 34.6, 3.2), (-9.6, 27.4, 2.4), (-11.8, 19.0, 2.0), (-11.0, 10.6, 1.6), (-9.0, 1.8, 0.4)]
        S = P(5.0, sd * 1.8, 1.0)
        E = P(el[0], sd * el[1], el[2])
        W = P(wr[0], sd * wr[1], wr[2])
        T = [P(a, sd * b, c) for a, b, c in tips]
        for (a, b, ra, rb) in ((T[0], T[1], W, W), (T[1], T[2], W, W), (T[2], T[3], W, E), (T[3], T[4], E, S)):
            for t in np.linspace(0, 1, 34):
                e = a + (b - a) * t
                r = ra + (rb - ra) * t
                e = e + (r - e) * 0.16 * math.sin(math.pi * t)            # scalloped between the fingers
                e = e + np.array((0, 0, -0.9)) * math.sin(math.pi * t)
                m.bar(r, e, 0.42, web)
        for a, b in zip((S, E, S), (E, W, W)):
            for t in np.linspace(0, 1, 10):
                m.bar(a + (b - a) * t, S * (1 - t) + T[3] * t if a is S else W * t + E * (1 - t), 0.4, web)
        m.bar(S, E, 1.6, hide, r2=1.2)
        m.bar(E, W, 1.2, hide, r2=1.0)
        for k, t in enumerate(T[:4]):
            r = E if k == 3 else W
            m.bar(r, t, 0.8, hide, r2=0.42)
        for k in range(7):                                                # a leading edge of blades
            f = k / 6.0
            q = E + (W - E) * f if k < 3 else W + (T[0] - W) * ((k - 2) / 5.0)
            m.bar(q, q + np.array((2.4 - k * 0.12, sd * 0.9, 0.2)), 0.65, "fabric_oat2", r2=0.3)
        m.bar(W, W + np.array((4.6, sd * 1.4, 0.4)), 0.95, "ivory2", r2=0.35)
        # feet: tucked, or thrown forward to grab
        f0 = P(-5.0, sd * 1.8, -1.6)
        f1 = P(-2.0, sd * 3.2, -4.2) if not dive else P(1.4, sd * 3.4, -5.4)
        f2 = f1 + (np.array((-4.4, 0, 0.2)) if not dive else np.array((4.6, 0, -1.8)))
        m.bar(f0, f1, 1.25, hide, r2=0.9)
        m.bar(f1, f2, 0.8, edge, r2=0.7)
        for k in (-1, 0, 1):
            m.bar(f2, f2 + np.array((-2.2 if not dive else 2.6, k * 1.3, -1.2)), 0.55, "ivory2", r2=0.3)
    m.g[(m.g == M[web]) & (n > 0.62)] = M["rusty"]
    m.g[(m.g == M[web]) & (n < 0.25)] = M[edge]
    # ridge
    for k in range(7):
        x = 6 - k * 2.2
        p = P(x, 0, 2.4 - abs(k - 2) * 0.15)
        m.bar(p, p + np.array((-1.6, 0, 2.2)), 0.7, "fabric_oat2", r2=0.3)
    # tail with a barb
    p = P(-9, 0, 0)
    for k in range(1, 9):
        t = k / 8.0
        q = P(-9 - 14.0 * t, 2.4 * math.sin(t * 3.0) if not dive else 0, 1.4 * t)
        m.bar(p, q, 1.3 - 0.75 * t, hide)
        p = q
    m.bar(p, p + np.array((-3.6, 0, 0.8)), 1.1, "ivory2", r2=0.3)
    for sd in (-1, 1):
        m.bar(p, p + np.array((-1.6, sd * 2.6, 0.4)), 0.65, "fabric_oat2", r2=0.3)
    # neck and head: a hooked beak, a crest swept back
    nk, h = P(7.4, 0, 0.8), P(12.4, 0, 2.6)
    m.bar(nk, h, 2.2, hide, r2=1.9)
    m.ellipsoid(h + (0.6, 0, 0.2), (2.8, 2.3, 2.2), hide)
    g = 1.8 if dive else 0.5
    b1 = h + np.array((6.6, 0, tilt * 5))
    m.bar(h + (1.8, 0, 0.3), b1, 1.6, "fabric_oat2", r2=0.95)
    m.bar(b1, b1 + np.array((1.6, 0, -2.4)), 0.85, "ivory2", r2=0.35)
    m.bar(h + (1.4, 0, -1.2), h + np.array((5.6, 0, tilt * 5 - 1.4 - g)), 1.1, "fabric_oat2", r2=0.5)
    if dive:
        m.bar(h + (1.6, 0, -0.8), h + np.array((4.8, 0, tilt * 4 - 1.4)), 0.7, "red2")
    m.bar(h + (-0.4, 0, 1.6), h + np.array((-7.4, 0, 5.4)), 1.35, "rusty", r2=0.5)
    for sd in (-1, 1):
        m.bar(h + (-0.6, sd * 1.4, 1.2), h + np.array((-5.4, sd * 3.2, 3.2)), 0.8, "rusty", r2=0.35)
        m.dot(*(h + (2.0, sd * 1.75, 0.9)), "lamp_amber", 0.62)
    spots(m, hide, "grime", 2.0, 0.66, 11)
    return m


MODELS = {"burrower": burrower, "rimeclaw": rimeclaw, "mirejaw": mirejaw, "razorwing": razorwing}
POSES = ("", "_a")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in MODELS.items():
        if args and n not in args:
            continue
        for pose in POSES:
            m = make(pose)
            m.soft = False
            m.extra["true_shade"] = True
            m.export("vx_an_" + n + pose, blend=slow, preview=slow)
        print(n, m.g.shape)


if __name__ == "__main__":
    main()
