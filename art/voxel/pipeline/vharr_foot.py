"""The Vharr's own soldiers on foot (vx_vh_<kind><pose>), in fine voxels (see
finer.py). The husks (enemies.py) are people grown over; these are bred:
black shell in plates over red flesh, bone along the edges, legs that bend
the other way.

Run from the repo root:
    python3 art/voxel/pipeline/vharr_foot.py [names...] [--fast]

| Model | What |
|---|---|
| gunner | rank and file: a crested soldier with a spine rifle grown to its arms |
| brute | a wall of shell; its left arm is the shield, its right a bone maul |
| leaper | low and eyeless on sprung legs, a scythe for each hand |
| spitter | four legs under a swollen acid sac, a throat that opens |
| officer | tall, four-armed, crowned; its mantle opens when it calls the brood |

Everyone faces +x. Poses: "" standing, "_a" attacking.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V, noise3  # noqa: E402

M = V.M
SHELL, FLESH, EDGE, BONE, TIP = "smoke_dark", "red_dark", "red2", "fabric_oat2", "ivory2"


def model(L, W, H):
    m = V.Model(L, W, H)
    m.extra["facing"] = "+x"
    return m


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def plate(m, c, r, n, k=0.15, mat=SHELL, rim=EDGE, w=0.17, thick=0.3, rim2=None):
    """A curved piece of shell: the cap of an ellipsoid on the side n points
    to, from k (0 the middle, 1 the tip) out, its lower edge in rim."""
    X, Y, Z = m._grid()
    n = unit(n)
    a, b, q = (X - c[0]) / r[0], (Y - c[1]) / r[1], (Z - c[2]) / r[2]
    d = np.sqrt(a * a + b * b + q * q)
    t = (a * n[0] + b * n[1] + q * n[2])
    on = (d <= 1) & (d > 1 - thick) & (t > k)
    m.fill(on, mat)
    if rim:
        m.fill(on & (t < k + w), rim)
    if rim2:
        m.fill(on & (t < k + w * 0.5), rim2)


def chain(m, pts, mat, tip=None):
    """Bars through [(x, y, z, r)], the last stretch in tip."""
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        m.bar(a[:3], b[:3], a[3], tip if tip and i == len(pts) - 2 else mat, r2=b[3])


def ring(m, c, r, axis, w, mat):
    """A band round a bar: a disc of radius r and width w on an axis."""
    P = m._grid()
    o = [i for i in range(3) if i != "xyz".index(axis)]
    a = np.abs(P["xyz".index(axis)] - c["xyz".index(axis)])
    m.fill((a <= w / 2) & (sum((P[i] - c[i]) ** 2 for i in o) <= r * r), mat)


def both(p, sd):
    return (p[0], p[1] * sd) + tuple(p[2:])


def leg(m, hip, knee, hock, foot, sd, r=1.7, plates=True, toes=3, toe=2.6):
    """Thigh forward, shin back, a long foot: with shell on the thigh and
    shin and bone claws."""
    hip, knee, hock, foot = (both(p, sd) for p in (hip, knee, hock, foot))
    m.bar(hip, knee, r, FLESH, r2=r * 0.72)
    m.bar(knee, hock, r * 0.7, FLESH, r2=r * 0.5)
    m.bar(hock, foot, r * 0.52, SHELL, r2=r * 0.6)
    if plates:
        mid = [(a * 0.55 + b * 0.45) for a, b in zip(hip, knee)]
        plate(m, (mid[0] + 0.2, mid[1] + sd * 0.3, mid[2] + 0.3), (r * 1.35, r * 1.2, r * 1.75), (0.7, sd * 0.8, 0.5), 0.0)
        m.dot(knee[0] + 0.5, knee[1], knee[2] + 0.3, EDGE, r * 0.72)
        m.bar((knee[0] + 0.8, knee[1], knee[2] + 0.4), (knee[0] + 2.4, knee[1] + sd * 0.4, knee[2] + 1.8), 0.7, BONE, r2=0.35)
        m.bar(knee, hock, r * 0.62, SHELL, r2=r * 0.5)
        m.bar(hock, (hock[0] - 1.7, hock[1], hock[2] + 1.0), 0.6, BONE, r2=0.3)
    for k in range(toes):
        a = (k - (toes - 1) / 2) * 0.62
        d = (math.cos(a), math.sin(a))
        q = (foot[0] + d[0] * toe * 0.6, foot[1] + d[1] * toe * 0.7, 0.7)
        m.bar((foot[0], foot[1], 0.9), q, 0.75, SHELL, r2=0.6)
        m.bar(q, (foot[0] + d[0] * (toe + 0.9), foot[1] + d[1] * (toe + 0.6), 0.45), 0.5, BONE, r2=0.35)


def rings(m, c, r, n, step=1.3, a=FLESH, b=EDGE, lean=0.0):
    """A soft belly in rings."""
    X, Y, Z = m._grid()
    d = ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2
    m.fill(d < 1, a)
    m.fill((d < 1) & (np.mod(Z - np.abs(Y) * 0.35 + X * lean, step) < step * 0.36), b)


def jaws(m, h, reach=3.0, gape=0.0, spread=1.5):
    """Two pairs of bone mandibles in front of a mouth at h."""
    for sd in (-1, 1):
        a = (h[0], sd * spread * 0.9, h[2])
        b = (h[0] + reach * 0.6, sd * (spread + gape), h[2] - reach * 0.35)
        m.bar(a, b, 0.7, BONE, r2=0.55)
        m.bar(b, (h[0] + reach, sd * (0.35 + gape * 0.7), h[2] - reach * 0.8), 0.55, TIP, r2=0.3)


def groom(m, seed=5):
    """Wear in the shell: cracks and scuffs, wet red showing through."""
    n = noise3(m.g.shape, 3.0, seed)
    n2 = noise3(m.g.shape, 1.6, seed + 1)
    g = m.g
    g[(g == M[SHELL]) & (n > 0.7)] = M["smoke"]
    g[(g == M[SHELL]) & (n < 0.17)] = M[FLESH]
    g[(g == M[EDGE]) & (n2 > 0.76)] = M["red"]
    g[(g == M[BONE]) & (n2 > 0.68)] = M["ivory2"]
    g[(g == M[BONE]) & (n2 < 0.24)] = M["ter_path"]
    return m


# ------------------------------------------------------------------ gunner


def crest_head(m, h, long=6.0, w=2.3, up=2.0, eyes=3):
    """A wedge of a head at h: long shell crest swept back, a row of small
    eyes down each cheek, jaws under it."""
    x, z = h[0], h[2]
    m.ellipsoid((x, 0, z), (3.0, w * 0.86, 2.0), FLESH)
    m.bar((x + 0.6, 0, z + 0.7), (x - long, 0, z + up), w, SHELL, r2=1.0)
    m.bar((x + 2.8, 0, z - 0.1), (x + 0.4, 0, z + 1.3), 1.25, SHELL, r2=w)
    for sd in (-1, 1):                                    # the crest's edges, and a brow over the eyes
        m.bar((x + 2.6, sd * 1.3, z + 0.7), (x - 0.6, sd * (w + 0.1), z + 1.2), 0.55, EDGE)
        m.bar((x - 0.6, sd * (w + 0.1), z + 1.2), (x - long, sd * 0.9, z + up + 0.4), 0.55, EDGE, r2=0.4)
        for k in range(eyes):
            m.dot(x + 2.7 - k * 1.25, sd * (1.35 + k * 0.42), z + 0.05 - k * 0.05, "neon_red", 0.5)
    m.bar((x + 2.4, 0, z + 1.2), (x - long + 0.4, 0, z + up + 1.4), 0.5, BONE, r2=0.35)


def gunner(pose):
    m = model(42, 26, 36)
    fire = pose == "_a"
    for sd in (-1, 1):
        s = 1.0 if (sd > 0) == fire else -0.6 if fire else 0.0
        leg(m, (-0.4, 2.7, 11.6), (3.2 + s * 0.8, 3.7, 8.4), (-2.6 + s, 3.7, 4.6), (0.6 + s * 1.6, 3.9, 0.8), sd)
    rings(m, (-0.4, 0, 13.2), (2.7, 2.9, 3.4), 0)
    X, Y, Z = m._grid()
    m.ellipsoid((0.4, 0, 17.4), (3.5, 4.3, 3.6), FLESH)
    plate(m, (0.5, 0, 17.6), (4.1, 4.7, 4.0), (1, 0, 0.12), 0.36, rim=EDGE)          # breast
    m.fill((np.abs(Y) < 0.5) & (m.g == M[SHELL]) & (X > 2) & (Z < 20), "neon_red2")
    for k in range(3):                                                             # three plates down the back
        plate(m, (-0.9 - k * 0.2, 0, 18.6 - k * 2.7), (3.9 - k * 0.5, 4.9 - k * 0.7, 3.2), (-1, 0, 0.45), 0.18)
        m.bar((-4.0, 0, 20.0 - k * 2.7), (-6.6 + k * 0.4, 0, 21.6 - k * 2.4), 0.8, BONE, r2=0.35)
    for sd in (-1, 1):
        plate(m, (-0.2, sd * 5.0, 19.0), (2.7, 2.6, 2.5), (0, sd * 0.7, 0.8), -0.1)
        m.bar((-0.4, sd * 6.8, 20.4), (-1.8, sd * 9.0, 22.6), 0.75, BONE, r2=0.35)
        m.bar((1.4, sd * 6.4, 20.2), (1.2, sd * 7.9, 21.8), 0.6, BONE, r2=0.35)
    m.bar((1.2, 0, 19.6), (3.0, 0, 23.4), 1.6, FLESH)
    crest_head(m, (4.2, 0, 24.6), 8.0, 2.6, 3.2)
    jaws(m, (6.6, 0, 23.6), 3.0, 0.5 if fire else 0.0, 1.3)
    # the spine rifle, grown to the right forearm and carried in both hands
    gy, gz = -2.6, 15.6 if not fire else 16.6
    m.bar((0.2, -5.2, 18.4), (0.0, -7.0, 14.8), 1.35, FLESH, r2=1.1)
    m.bar((0.0, -7.0, 14.8), (4.4, gy - 0.6, gz - 0.4), 1.3, SHELL, r2=1.0)
    m.bar((0.6, 5.2, 18.4), (3.8, 6.4, 14.8), 1.35, FLESH, r2=1.1)
    m.bar((3.8, 6.4, 14.8), (9.4, gy + 1.4, gz - 0.8), 1.25, SHELL, r2=0.9)
    m.bar((3.9, 6.6, 15.2), (2.4, 8.0, 13.8), 0.6, BONE, r2=0.3)
    m.bar((1.0, gy, gz), (8.4, gy, gz + 0.2), 1.75, SHELL, r2=1.45)
    m.bar((2.0, gy, gz + 1.3), (8.0, gy, gz + 1.4), 0.8, EDGE, r2=0.5)
    m.ellipsoid((3.6, gy, gz - 2.2), (1.9, 1.4, 1.7), "neon_red2")                 # the sac it feeds from
    m.ellipsoid((4.2, gy, gz - 2.5), (1.0, 1.5, 0.9), "neon_red")
    m.bar((8.2, gy, gz + 0.2), (17.4, gy, gz + 0.4), 0.95, BONE, r2=0.7)
    for k in range(4):                                                             # bone ribs round the barrel
        x = 9.0 + k * 1.9
        ring(m, (x, gy, gz + 0.3), 1.5 - k * 0.12, "x", 0.6, EDGE)
    for sd in (-1, 1):
        m.bar((15.4, gy + sd * 0.9, gz + 0.4), (19.0, gy + sd * 1.3, gz + 0.4), 0.55, TIP, r2=0.35)
    if fire:
        m.dot(18.4, gy, gz + 0.4, "neon_red", 0.8)
    for sd in (-1, 1):                                                             # the small pair, folded on the belly
        m.bar((2.2, sd * 3.2, 15.4), (4.0, sd * 3.6, 12.8), 0.62, EDGE)
        m.bar((4.0, sd * 3.6, 12.8), (5.0, sd * 1.4, 13.6), 0.5, BONE, r2=0.35)
    return groom(m, 5)


# ------------------------------------------------------------------- brute


def brute(pose):
    m = model(44, 40, 36)
    hit = pose == "_a"
    for sd in (-1, 1):
        s = 1.4 if hit and sd > 0 else 0.0
        leg(m, (-1.0, 4.2, 11.0), (2.6 + s, 5.4, 7.6), (-1.8 + s * 0.6, 5.4, 4.2), (0.8 + s, 5.6, 1.0), sd, r=2.7, toe=3.4)
        plate(m, (0.4 + s * 0.5, sd * 5.2, 9.4), (3.6, 2.9, 3.6), (0.7, sd * 0.7, 0.4), 0.05, rim2=BONE)
    rings(m, (-0.4, 0, 13.0), (4.4, 5.2, 4.2), 0, 1.6)
    m.ellipsoid((-0.6, 0, 18.4), (5.6, 7.4, 5.6), FLESH)
    X, Y, Z = m._grid()
    plate(m, (0.0, 0, 18.0), (6.4, 7.8, 5.6), (1, 0, 0.0), 0.35)
    m.fill((np.abs(Y) < 4.4) & (m.g == M[SHELL]) & (X > 3) & (np.mod(Z + np.abs(Y) * 0.5, 2.4) < 0.7), EDGE)
    for k in range(4):                                                             # a hump of shell in rows, spined
        z, w = 22.4 - k * 3.1, 8.6 - k * 0.5
        plate(m, (-1.6 - k * 0.35, 0, z), (6.0, w, 4.4), (-0.75, 0, 0.75 - k * 0.2), 0.16)
        for y in (0, 3.6, -3.6):
            if k < 3:
                x = -6.0 - k * 0.7 + abs(y) * 0.35
                m.bar((x, y, z + 2.6 - k * 0.9), (x - 2.6, y * 1.25, z + 5.0 - k * 1.3), 1.0, BONE, r2=0.4)
    # the head, small and sunk between the shoulders under a bone ram
    m.ellipsoid((5.2, 0, 21.2), (3.0, 2.8, 2.5), FLESH)
    plate(m, (4.6, 0, 21.8), (4.0, 3.5, 3.1), (0.7, 0, 0.8), 0.05, rim2=BONE)
    m.bar((5.6, 0, 24.2), (8.8, 0, 23.4), 1.4, BONE, r2=1.0)
    for sd in (-1, 1):
        m.bar((6.0, sd * 1.4, 24.0), (9.6, sd * 3.0, 25.8), 1.0, BONE, r2=0.4)
        m.dot(8.1, sd * 1.25, 21.6, "neon_red", 0.6)
        m.dot(7.6, sd * 2.2, 21.8, "neon_red", 0.5)
    jaws(m, (7.4, 0, 19.8), 2.8, 0.7 if hit else 0.2, 1.6)
    for sd in (-1, 1):
        plate(m, (-0.6, sd * 8.4, 21.6), (4.8, 4.4, 4.2), (0, sd * 0.7, 0.8), -0.15, rim2=BONE)
        m.bar((-0.6, sd * 11.2, 24.0), (-1.8, sd * 13.6, 27.2), 1.1, BONE, r2=0.4)
        m.bar((1.8, sd * 10.4, 24.0), (2.4, sd * 12.4, 26.4), 0.9, BONE, r2=0.4)
    # right: the maul
    e, h = ((0.4, -11.4, 16.2), (4.0, -11.2, 10.4)) if not hit else ((4.4, -12.0, 21.6), (10.8, -9.0, 20.6))
    m.bar((-0.4, -8.6, 20.4), e, 2.6, FLESH, r2=2.1)
    m.bar(e, h, 2.3, SHELL, r2=2.6)
    m.dot(h[0], h[1], h[2], SHELL, 3.0)
    for a in range(9):                                                             # knuckles of bone
        t, u = a * math.tau / 5, (0.2, 0.9)[a // 5]
        d = unit((math.cos(t), math.sin(t), u - 0.7 if not hit else u - 0.4))
        m.bar([h[i] + d[i] * 2.4 for i in range(3)], [h[i] + d[i] * 4.4 for i in range(3)], 0.95, BONE, r2=0.45)
    m.dot(h[0], h[1], h[2] + 0.4, EDGE, 2.6)
    m.dot(h[0], h[1], h[2] + 0.8, SHELL, 2.7)
    # left: the shield, a door of shell held out in front
    sx = 9.6 if not hit else 7.4
    m.bar((0.2, 8.6, 20.0), (3.6, 10.6, 15.0), 2.4, FLESH, r2=2.0)
    m.bar((3.6, 10.6, 15.0), (sx - 1.0, 6.6, 13.4), 2.0, SHELL)
    cy = 5.4
    bow = sx - ((Y - cy) ** 2) * 0.032 - ((Z - 13.5) ** 2) * 0.007
    half = 7.2 - np.clip(8.0 - Z, 0, 8) * 0.62 - np.clip(Z - 20, 0, 9) * 0.55
    on = (np.abs(Y - cy) < half) & (Z > 1.4) & (Z < 24.6)
    sh = on & (X < bow) & (X > bow - 1.5)
    m.fill(sh, SHELL)
    rows = np.mod(Z - np.abs(Y - cy) * 0.55 + 0.6, 4.6)                            # overlapping scales
    m.fill(on & (X > bow - 0.2) & (X < bow + 0.55) & (rows > 1.1), SHELL)
    m.fill(sh & (rows < 0.9), EDGE)
    m.fill(sh & (np.abs(Y - cy) > half - 1.0), BONE)
    m.fill(sh & (Z > 23.4), BONE)
    m.fill(on & (np.abs(Y - cy) < 0.9) & (X > bow - 0.5) & (X < bow + 1.2), BONE)      # a keel
    for z in (7.0, 12.0, 17.0, 21.6):
        b = sx - (z - 13.5) ** 2 * 0.007
        m.bar((b + 0.8, cy, z), (b + 3.4, cy, z + 1.0), 0.95, BONE, r2=0.4)
    for sd in (-1, 1):
        for z in (9.6, 15.2, 20.0):
            hf = 7.2 - max(z - 20, 0) * 0.55
            m.bar((sx - 1.6, cy + sd * hf, z), (sx - 1.0, cy + sd * (hf + 1.8), z + 1.6), 0.8, BONE, r2=0.35)
    return groom(m, 7)


# ------------------------------------------------------------------ leaper


def leaper(pose):
    m = model(52, 34, 32)
    air = pose == "_a"
    up = 7.0 if air else 0.0
    X, Y, Z = m._grid()
    # long back legs folded high beside it, or flung out behind
    for sd in (-1, 1):
        if air:
            hip, knee, hock, foot = (-4, 2.4, 9.6 + up), (-9.0, 4.6, 8.4 + up), (-13.4, 4.2, 11.0 + up), (-18.6, 4.4, 8.6 + up)
        else:
            hip, knee, hock, foot = (-4, 2.4, 8.4), (0.2, 5.6, 13.4), (-9.4, 6.2, 7.0), (-5.0, 6.0, 0.9)
        hip, knee, hock, foot = (both(p, sd) for p in (hip, knee, hock, foot))
        m.bar(hip, knee, 2.1, FLESH, r2=1.3)
        m.bar([a * 0.8 + b * 0.2 for a, b in zip(hip, knee)], knee, 1.9, SHELL, r2=1.35)
        m.bar(knee, hock, 1.15, SHELL, r2=0.85)
        m.bar(hock, foot, 0.85, FLESH, r2=0.8)
        m.dot(knee[0], knee[1], knee[2] + 0.4, EDGE, 1.2)
        m.bar(knee, (knee[0] - 0.6, knee[1] + sd * 0.8, knee[2] + 3.0), 0.75, BONE, r2=0.35)
        for t in (0.3, 0.6):
            q = [a + (b - a) * t for a, b in zip(knee, hock)]
            m.bar(q, (q[0] - 0.4, q[1], q[2] + 2.0), 0.55, BONE, r2=0.3)
        for k in (-1, 0, 1):
            if air:
                m.bar(foot, (foot[0] - 2.4, foot[1] + k * 1.2, foot[2] - 1.4), 0.6, BONE, r2=0.35)
            else:
                m.bar(foot, (foot[0] + 3.0, foot[1] + k * 1.6, 0.5), 0.7, BONE, r2=0.35)
    # a narrow body slung between them, ribs showing
    a, b = (-6.0, 0, 8.0 + up), (5.0, 0, 10.6 + up * 1.15)
    m.bar(a, b, 2.3, FLESH, r2=3.1)
    m.fill((m.g == M[FLESH]) & (np.abs(Y) < 3.4) & (X > -4) & (X < 6) & (np.mod(X, 1.8) < 0.65) & (Z < 11.5 + up), BONE)
    for k in range(6):
        t = k / 5.0
        c = [p + (q - p) * t for p, q in zip(a, b)]
        plate(m, (c[0], 0, c[2] + 0.5), (2.3, 2.7 + t * 1.0, 3.0 + t * 0.7), (-0.55, 0, 1), 0.12)
        m.bar((c[0], 0, c[2] + 3.0 + t * 0.6), (c[0] - 2.0, 0, c[2] + 5.0 + t * 1.2), 0.65, BONE, r2=0.3)
    # tail
    p = (-7, 0, 8.0 + up)
    for k in range(1, 9):
        t = k / 8.0
        q = (-7 - 13.0 * t, 0 if air else 3.6 * math.sin(t * 2.6), 8.0 + up - (1.0 if air else 3.8) * math.sin(t * 2.6) + 2.4 * t * t)
        m.bar(p, q, 1.6 - 1.0 * t, SHELL if k % 2 else EDGE)
        p = q
    m.bar(p, (p[0] - 3.0, p[1], p[2] + 1.8), 0.8, BONE, r2=0.35)
    # head: a long smooth skull with no eyes, split by its mouth
    hz = 12.6 + up * 1.1
    m.bar((5.4, 0, hz - 1.0), (7.4, 0, hz), 1.8, FLESH)
    m.bar((9.4, 0, hz - 0.2), (2.6, 0, hz + 2.8), 1.9, SHELL, r2=1.5)
    m.bar((9.4, 0, hz - 0.2), (12.0, 0, hz - 0.9), 1.8, SHELL, r2=1.0)
    m.bar((10.6, 0, hz + 1.2), (1.4, 0, hz + 4.4), 0.6, EDGE, r2=0.4)
    dz = 3.2 if air else 1.7
    m.bar((7.6, 0, hz - 1.6), (11.4, 0, hz - 1.0 - dz), 1.3, FLESH, r2=0.8)
    m.bar((8.0, 0, hz - 1.4), (10.4, 0, hz - 0.9 - dz * 0.5), 0.9, "neon_red2")
    for sd in (-1, 1):
        for k in range(4):
            x = 8.8 + k * 0.95
            m.bar((x, sd * (1.35 - k * 0.12), hz - 1.2), (x + 0.1, sd * (1.3 - k * 0.12), hz - 2.5), 0.36, TIP, r2=0.25)
        m.bar((7.0, sd * 1.7, hz + 0.4), (4.6, sd * 1.8, hz + 1.4), 0.4, "neon_red")          # heat pits
    # scythes
    for sd in (-1, 1):
        s = (3.4, sd * 3.0, 10.8 + up * 1.1)
        if air:
            e, w, t = (6.0, sd * 6.4, 15.0 + up), (12.0, sd * 6.0, 16.0 + up), (19.6, sd * 3.6, 9.0 + up)
        else:
            e, w, t = (3.4, sd * 6.0, 6.6), (8.6, sd * 5.6, 10.2), (12.4, sd * 4.4, 0.8)
        m.bar(s, e, 1.4, FLESH, r2=1.0)
        m.bar(e, w, 1.25, SHELL, r2=1.15)
        m.dot(w[0], w[1], w[2], EDGE, 1.35)
        mid = [(p + q) / 2 for p, q in zip(w, t)]
        mid = (mid[0] + 2.2, mid[1], mid[2] + 2.2)
        m.bar(w, mid, 1.15, BONE, r2=0.95)
        m.bar(mid, t, 0.95, TIP, r2=0.35)
        m.bar(e, (e[0] - 2.2, e[1] + sd * 0.6, e[2] - 0.2), 0.6, BONE, r2=0.3)
    return groom(m, 9)


# ----------------------------------------------------------------- spitter

ACID, ACID2 = "liq_acid", "lamp_green_dim"


def spitter(pose):
    m = model(46, 32, 34)
    spit = pose == "_a"
    X, Y, Z = m._grid()
    for i, (x, fx) in enumerate(((4.0, 8.0), (-4.0, -8.6))):
        for sd in (-1, 1):
            hip, knee, foot = (x, sd * 3.0, 8.4), (fx * 0.9, sd * 8.4, 12.0), (fx * 1.15, sd * 9.6, 0.6)
            m.bar(hip, knee, 1.8, FLESH, r2=1.25)
            m.bar(knee, foot, 1.3, SHELL, r2=0.7)
            m.bar((foot[0], foot[1], 2.4), foot, 0.85, BONE, r2=0.4)
            m.dot(knee[0], knee[1], knee[2], EDGE, 1.45)
            m.bar(knee, (knee[0] * 1.05, knee[1] + sd * 1.0, knee[2] + 3.2), 0.85, BONE, r2=0.35)
            q = [a * 0.55 + b * 0.45 for a, b in zip(knee, foot)]
            m.bar(q, (q[0] - (1.4 if x > 0 else -1.4), q[1] + sd * 1.0, q[2] + 0.8), 0.6, BONE, r2=0.3)
    m.ellipsoid((0, 0, 8.8), (7.0, 4.4, 3.4), FLESH)
    # the sac, held in ribs of shell
    c, r = (-3.6, 0, 14.4), (8.0, 6.4, 6.4)
    d = np.sqrt(((X - c[0]) / r[0]) ** 2 + (Y / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2)
    m.fill(d < 0.96, ACID)
    n = noise3(m.g.shape, 4.0, 4)
    m.fill((d < 0.96) & (d > 0.8) & (n > 0.58), "olive")
    m.fill((d < 0.96) & (d > 0.8) & (n < 0.24), "opt_yellow")
    ang = np.mod(X - c[0] + 0.7, 3.1)
    ribs = (d < 1.09) & (d > 0.86) & (ang < 1.25)
    m.fill(ribs, SHELL)
    m.fill(ribs & (ang > 0.85), EDGE)
    m.fill((d < 1.16) & (d > 0.86) & (np.abs(Y) < 1.3) & (Z > c[2]), SHELL)                  # spine
    m.fill((d < 1.1) & (d > 0.8) & (Z < c[2] - 2.6), SHELL)                               # cradle
    m.fill((d < 1.1) & (d > 0.8) & (Z < c[2] - 2.0) & (Z > c[2] - 2.6), EDGE)
    for k in range(5):
        x = 2.0 - k * 2.9
        z = c[2] + r[2] * math.sqrt(max(0.05, 1 - ((x - c[0]) / r[0]) ** 2)) + 0.4
        m.bar((x, 0, z), (x - 1.8, 0, z + 2.6), 0.85, BONE, r2=0.35)
    # neck and head: a throat with four petals of jaw
    neck = [(4.0, 0, 11.0, 2.7), (8.0, 0, 13.6, 2.3), (10.4, 0, 16.8, 2.0)] if not spit else [(4.0, 0, 11.0, 2.7), (8.6, 0, 13.0, 2.5), (12.4, 0, 14.4, 2.3)]
    chain(m, neck, FLESH)
    for a, b in zip(neck, neck[1:]):
        for t in (0.15, 0.6):
            q = [p + (s - p) * t for p, s in zip(a, b)]
            plate(m, (q[0], 0, q[2]), (2.2, q[3] + 0.7, q[3] + 0.8), (-0.5, 0, 1), 0.05)
    h = neck[-1]
    m.fill((np.abs(Y) < 1.0) & (m.g == M[FLESH]) & (X > 4) & (Z > 9) & (Z < h[2]), ACID)       # it glows down the throat
    m.ellipsoid((h[0] + 1.2, 0, h[2] + 0.4), (3.4, 2.7, 2.6), FLESH)
    plate(m, (h[0] + 0.4, 0, h[2] + 0.8), (4.6, 3.3, 3.0), (-0.15, 0, 1), 0.05, rim2=BONE)
    for sd in (-1, 1):
        m.dot(h[0] + 2.8, sd * 2.1, h[2] + 1.6, "neon_red", 0.55)
        m.dot(h[0] + 1.4, sd * 2.7, h[2] + 1.6, "neon_red", 0.5)
        m.bar((h[0] - 2.0, sd * 2.2, h[2] + 2.2), (h[0] - 5.4, sd * 3.8, h[2] + 4.2), 0.9, BONE, r2=0.35)
    g = 2.4 if spit else 0.8
    for sy, sz in ((1, 0.7), (-1, 0.7), (1, -0.8), (-1, -0.8)):
        a = (h[0] + 3.0, sy * 1.4, h[2] + sz)
        b = (h[0] + 6.4, sy * (1.3 + g), h[2] + sz * (1.0 + g))
        m.bar(a, b, 1.05, SHELL if sz > 0 else FLESH, r2=0.75)
        m.bar(b, (h[0] + 8.0, sy * (0.8 + g), h[2] + sz * (0.6 + g)), 0.55, TIP, r2=0.3)
    m.dot(h[0] + 4.2, 0, h[2], ACID, 1.35)
    if spit:
        m.dot(h[0] + 7.6, 0, h[2], ACID, 1.7)
        m.dot(h[0] + 7.9, 0, h[2] + 0.2, "opt_yellow", 0.9)
    return groom(m, 11)


# ----------------------------------------------------------------- officer


def officer(pose):
    m = model(46, 44, 46)
    call = pose == "_a"
    X, Y, Z = m._grid()
    for sd in (-1, 1):
        leg(m, (-0.4, 2.6, 15.6), (3.0, 3.6, 11.0), (-2.4, 3.6, 5.8), (0.6, 3.9, 0.8), sd, r=1.8, toe=2.8)
    rings(m, (-0.3, 0, 17.6), (2.4, 2.7, 4.0), 0)
    m.ellipsoid((0.3, 0, 23.0), (3.3, 4.4, 4.2), FLESH)
    plate(m, (0.5, 0, 23.2), (4.0, 4.8, 4.6), (1, 0, 0.1), 0.34, mat=BONE, rim=TIP)            # bone breastplate, ribbed
    m.fill((m.g == M[BONE]) & (X > 1.5) & (np.mod(Z - np.abs(Y) * 0.6, 1.9) < 0.7), SHELL)
    m.dot(4.1, 0, 23.6, "neon_red", 1.0)
    # skirts of shell
    for sd in (-1, 1):
        for k in range(3):
            y = sd * (1.6 + k * 1.4)
            m.bar((2.0 - k * 1.2, y, 16.4), (2.8 - k * 1.5, y * 1.35, 10.6 + k * 0.8), 1.15, SHELL, r2=0.7)
            m.dot(2.8 - k * 1.5, y * 1.35, 10.6 + k * 0.8, BONE, 0.7)
    # the mantle: two wings of hide on bone fingers, folded like a cloak or thrown open
    n = noise3(m.g.shape, 2.4, 13)
    for sd in (-1, 1):
        root = np.array((-2.6, sd * 3.6, 27.0))
        tips = ([(-6.0, 5.2, 3.0), (-7.2, 3.0, 2.2), (-7.6, 0.6, 3.2)] if not call
                else [(-3.6, 19.6, 27.0), (-6.2, 17.0, 15.0), (-7.4, 9.6, 6.4), (-7.2, 1.0, 5.0)])
        tips = [np.array(both(t, sd)) for t in tips]
        elbow = np.array(both((-5.2, 6.4, 30.6) if not call else (-4.4, 10.6, 34.6), sd))
        for a, b in zip(tips, tips[1:]):
            for t in np.linspace(0, 1, 26):
                e = a + (b - a) * t
                e = e + np.array((0, 0, 1)) * 3.4 * math.sin(t * math.pi)              # a scalloped hem
                m.bar(elbow * 0.75 + root * 0.25, e, 0.5, EDGE)
        for t in tips:
            m.bar(elbow, t, 0.75, SHELL, r2=0.5)
            m.bar(t, t + (t - elbow) * 0.06, 0.5, BONE)
        m.bar(root, elbow, 1.2, SHELL, r2=0.95)
        m.bar(elbow, elbow + np.array((-0.8, sd * 1.0, 3.6)), 0.85, BONE, r2=0.35)
    m.fill((m.g == M[EDGE]) & (X < -2.4) & (n > 0.62), FLESH)
    for sd in (-1, 1):
        plate(m, (-0.2, sd * 5.0, 25.8), (3.2, 3.0, 2.8), (0, sd * 0.7, 0.8), -0.1, rim2=BONE)
        plate(m, (-0.2, sd * 5.6, 24.4), (3.0, 3.0, 2.6), (0, sd * 0.9, 0.5), 0.1, rim2=BONE)
        m.bar((0.4, sd * 6.8, 27.2), (0.4, sd * 8.6, 30.0), 0.8, BONE, r2=0.35)
        # lower arms: hands folded, or spread to call
        e, h = ((2.2, sd * 5.4, 18.0), (5.6, sd * 1.6, 18.8)) if not call else ((2.6, sd * 6.4, 19.6), (7.6, sd * 7.4, 21.6))
        m.bar((0.8, sd * 3.8, 21.6), e, 0.95, FLESH, r2=0.8)
        m.bar(e, h, 0.85, SHELL, r2=0.7)
        for k in (-1, 0, 1):
            m.bar(h, (h[0] + 1.8, h[1] - (sd * 0.4 if not call else -sd * 0.4) + k * 0.8, h[2] + 0.4 + (0.8 if call else 0)), 0.4, BONE, r2=0.28)
    # right: a glaive of bone. left: a hooked claw
    gx, gy = 3.4, -11.6
    e = (0.4, -9.0, 21.4)
    m.bar((0.2, -5.6, 25.0), e, 1.3, FLESH, r2=1.05)
    m.bar(e, (gx, gy, 20.0), 1.15, SHELL, r2=0.95)
    m.bar((gx, gy, 1.0), (gx, gy, 33.0), 0.62, "bark2")
    for z in (3.0, 14.0, 17.0, 23.0, 27.0, 31.0):
        ring(m, (gx, gy, z), 1.1, "z", 0.6, EDGE)
    m.bar((gx, gy, 1.4), (gx, gy, 0.2), 0.8, BONE, r2=0.4)
    d = np.hypot(Y - gy - 3.2, Z - 34.4)
    m.fill((np.abs(X - gx) < 0.7) & (d < 7.4) & (np.hypot(Y - gy - 5.4, Z - 35.2) > 7.2) & (Y < gy + 1.4), BONE)
    m.fill((np.abs(X - gx) < 0.7) & (d < 7.4) & (d > 6.5) & (m.g == M[BONE]), TIP)
    m.dot(gx, gy, 33.0, "neon_red", 0.95)
    e, h = ((1.4, 8.4, 21.0), (6.0, 6.8, 18.6)) if not call else ((3.4, 9.6, 26.4), (7.0, 8.0, 33.0))
    m.bar((0.2, 5.6, 25.0), e, 1.3, FLESH, r2=1.05)
    m.bar(e, h, 1.15, SHELL, r2=0.95)
    for k in (-1, 0, 1):
        m.bar(h, (h[0] + (2.6 if not call else 1.0), h[1] + k * 1.2, h[2] - 1.4 if not call else h[2] + 3.0), 0.55, BONE, r2=0.3)
    # the head: a bone mask under a crown of horn
    z = 30.4
    m.bar((1.2, 0, 26.4), (2.6, 0, 29.4), 1.6, FLESH)
    m.ellipsoid((2.6, 0, z), (3.2, 2.5, 2.9), FLESH)
    m.bar((3.0, 0, z + 0.8), (-4.8, 0, z + 5.6), 2.5, SHELL, r2=1.0)
    m.fill((((X - 2.8) / 3.7) ** 2 + (Y / 2.5) ** 2 + ((Z - z) / 3.4) ** 2 < 1) & (X > 4.3), BONE)       # mask
    m.bar((5.4, 0, z - 0.6), (6.4, 0, z - 3.6), 0.9, BONE, r2=0.4)
    for sd in (-1, 1):
        m.bar((6.0, sd * 0.9, z + 0.3), (5.0, sd * 2.0, z + 1.2), 0.75, "dark")
        m.dot(6.2, sd * 1.1, z + 0.5, "neon_red", 0.5)
        m.dot(5.5, sd * 1.9, z + 1.1, "neon_red", 0.42)
        chain(m, [(1.6, sd * 1.9, z + 2.4, 1.0), (0.4, sd * 4.0, z + 5.0, 0.85), (-0.6, sd * 4.6, z + 8.6, 0.6), (0.4, sd * 3.8, z + 12.0, 0.32)], BONE, TIP)
        chain(m, [(-1.6, sd * 1.7, z + 3.8, 0.9), (-4.0, sd * 3.2, z + 7.0, 0.7), (-6.2, sd * 3.4, z + 10.0, 0.32)], BONE, TIP)
        m.bar((5.0, sd * 1.6, z - 1.8), (7.0, sd * 1.4, z - 4.0), 0.55, TIP, r2=0.3)
    m.bar((3.6, 0, z + 3.0), (2.6, 0, z + 7.4), 0.9, BONE, r2=0.35)
    return groom(m, 15)


MODELS = {"gunner": gunner, "brute": brute, "leaper": leaper, "spitter": spitter, "officer": officer}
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
            m.export("vx_vh_" + n + pose, blend=slow, preview=slow)
        print(n, m.g.shape)


if __name__ == "__main__":
    main()
