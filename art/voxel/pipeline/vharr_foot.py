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

Everyone faces +x. Every move has its own frames; brood.gd MOVES plays them.
All: "" standing, "_w0".."_w3" walking, "_fall0", "_fall1", "_down" shot dead.

| | Moves |
|---|---|
| gunner | "_f0" aims, "_a" fires, "_f2" the kick; "_r0", "_r1" growing new spines; "_b0", "_b1" the bayonet |
| brute | "_m0" maul up, "_a" coming down, "_m2" in the floor; "_s0", "_s1" the shield bash; "_o" shield knocked aside |
| leaper | "_c" crouched, "_a" in the air, "_l" landing; "_s0", "_s1", "_s2" scythes left and right |
| spitter | "_c0", "_c" the throat fills, "_a" spits, "_r" spent; "_s0", "_s1" stabs with a foreleg |
| officer | "_s0" glaive back, "_s" the sweep, "_s2" past you; "_k0" wings wrapped, "_a", "_k1" open and beating: the call |

Also the acid (vx_vh_glob, vx_vh_pool_0.._2) and the hole one climbs out of
(vx_vh_hole).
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


def stride(pose, late=0.0):
    """Where a foot is in a walk frame: (how far forward -1..1, how high 0..1)."""
    if pose[:2] != "_w":
        return 0.0, 0.0
    a = (int(pose[2]) / 4.0 + late) * math.tau
    return math.cos(a), max(0.0, -math.sin(a))


def topple(m, deg, axis="y", drop=0.0):
    """The model tipped over: about y it goes on its back (deg below 0), about x
    on its side. Set down on the floor (drop sinks it in) and centred."""
    n = int(max(m.sx, m.sy, m.sz) * 1.25 / 2)
    o = V.Model(n, n, n)
    o.extra.update(m.extra)
    X, Y, Z = np.broadcast_arrays(*o._grid())
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    Z = Z - n / 2
    zc = m.sz / 4.0
    if axis == "y":
        x, y, z = X * c - Z * s, Y, X * s + Z * c
    else:
        x, y, z = X, Y * c + Z * s, -Y * s + Z * c
    i = np.floor(x * 2 + m.cx).astype(int)
    j = np.floor(y * 2 + m.cy).astype(int)
    k = np.floor((z + zc) * 2).astype(int)
    ok = (i >= 0) & (j >= 0) & (k >= 0) & (i < m.sx) & (j < m.sy) & (k < m.sz)
    o.g[ok] = m.g[i[ok], j[ok], k[ok]]
    return settle(o, drop)


def settle(o, drop=0.0):
    """Down onto the floor, and the body over the middle."""
    ii, jj, kk = np.nonzero(o.g)
    k0 = np.percentile(kk, 1.5) + drop * 2
    g = np.zeros_like(o.g)
    i2 = ii - int(round((ii.min() + ii.max()) / 2.0 - o.sx / 2.0))
    j2 = jj - int(round((jj.min() + jj.max()) / 2.0 - o.sy / 2.0))
    k2 = kk - int(k0)
    ok = (k2 >= 0) & (i2 >= 0) & (j2 >= 0) & (i2 < o.sx) & (j2 < o.sy)
    g[i2[ok], j2[ok], k2[ok]] = o.g[ii[ok], jj[ok], kk[ok]]
    a, b = np.nonzero(g.any(axis=(1, 2)))[0], np.nonzero(g.any(axis=(0, 2)))[0]
    px, py = min(a[0], o.sx - 1 - a[-1]) - 1, min(b[0], o.sy - 1 - b[-1]) - 1
    px, py = max(0, px) // 2 * 2, max(0, py) // 2 * 2
    g = g[px:o.sx - px, py:o.sy - py]
    o.g = g
    o.sx, o.sy, o.sz = g.shape
    o.cx, o.cy = o.sx / 2.0, o.sy / 2.0
    return o


def leg(m, hip, knee, hock, foot, sd, r=1.7, plates=True, toes=3, toe=2.6, step=(0.0, 0.0), far=2.6):
    """Thigh forward, shin back, a long foot: with shell on the thigh and
    shin and bone claws. step: stride(), far: how long the stride is."""
    dx, up = step
    dx, up = dx * far, up * 2.4
    knee = (knee[0] + dx * 0.45 + up * 0.5, knee[1], knee[2] + up * 0.5)
    hock = (hock[0] + dx * 0.9 - up * 0.5, hock[1], hock[2] + up * 0.9)
    foot = (foot[0] + dx, foot[1], foot[2] + up)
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
        q = (foot[0] + d[0] * toe * 0.6, foot[1] + d[1] * toe * 0.7, 0.7 + up)
        m.bar((foot[0], foot[1], 0.9 + up), q, 0.75, SHELL, r2=0.6)
        m.bar(q, (foot[0] + d[0] * (toe + 0.9), foot[1] + d[1] * (toe + 0.6), 0.45 + up * 0.7), 0.5, BONE, r2=0.35)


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
    m = model(42 if pose != "_b1" else 52, 26, 38)
    fire = pose in ("_f0", "_a", "_f2", "_b0", "_b1")
    for sd in (-1, 1):
        s = 1.0 if (sd > 0) == fire else -0.6 if fire else 0.0
        leg(m, (-0.4, 2.7, 11.6), (3.2 + s * 0.8, 3.7, 8.4), (-2.6 + s, 3.7, 4.6), (0.6 + s * 1.6, 3.9, 0.8), sd, step=stride(pose, 0.0 if sd > 0 else 0.5))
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
    jaws(m, (6.6, 0, 23.6), 3.0, 1.1 if pose in ("_r0", "_r1", "_b1") else 0.5 if fire else 0.0, 1.3)
    # the spine rifle, grown to the right forearm and carried in both hands:
    # how far forward, how high and how far the muzzle is tipped up
    gy = -2.6
    fwd, gz, tip = {"_f0": (0.6, 17.0, 0.0), "_a": (-0.6, 17.2, 0.05), "_f2": (-2.4, 17.4, 0.16), "_r0": (-1.6, 16.4, 0.7), "_r1": (-1.2, 17.0, 0.95),
                    "_b0": (-4.0, 15.4, -0.1), "_b1": (5.6, 16.6, 0.0), "_x1": (-0.6, 15.0, 0.8), "_x2": (0.4, 13.0, 1.4)}.get(pose, (0.0, 15.6, 0.0))
    ct, st = math.cos(tip), math.sin(tip)

    def Q(x, z=0.0, y=0.0):
        return (2.0 + fwd + (x - 2.0) * ct - z * st, gy + y, gz + (x - 2.0) * st + z * ct)
    m.bar((0.2, -5.2, 18.4), (0.0 + fwd * 0.4, -7.0, 14.8), 1.35, FLESH, r2=1.1)
    m.bar((0.0 + fwd * 0.4, -7.0, 14.8), Q(4.4, -0.4, -0.6), 1.3, SHELL, r2=1.0)
    if pose in ("_r0", "_r1"):                             # the free hand feeds spines into it
        e, h = ((3.4, 7.0, 14.6), (6.0, 2.0, 15.0)) if pose == "_r0" else ((3.0, 7.4, 16.4), Q(9.0, -1.6, 1.4))
    else:
        e, h = (3.8 + fwd * 0.5, 6.4, 14.8), Q(9.4, -0.8, 1.4)
    m.bar((0.6, 5.2, 18.4), e, 1.35, FLESH, r2=1.1)
    m.bar(e, h, 1.25, SHELL, r2=0.9)
    m.bar((e[0] + 0.1, 6.6, e[2] + 0.4), (e[0] - 1.4, 8.0, e[2] - 1.0), 0.6, BONE, r2=0.3)
    m.bar(Q(1.0), Q(8.4, 0.2), 1.75, SHELL, r2=1.45)
    m.bar(Q(2.0, 1.3), Q(8.0, 1.4), 0.8, EDGE, r2=0.5)
    big = {"_r0": 0.6, "_r1": 1.3}.get(pose, 1.0)          # the sac it feeds from, empty and filling
    q = Q(3.6, -2.2)
    m.ellipsoid(q, (1.9 * big, 1.4 * big, 1.7 * big), "neon_red2")
    m.ellipsoid((q[0] + 0.6, gy, q[2] - 0.3), (1.0 * big, 1.5 * big, 0.9 * big), "neon_red")
    m.bar(Q(8.2, 0.2), Q(17.4, 0.4), 0.95, BONE, r2=0.7)
    for k in range(4):                                                             # bone ribs round the barrel
        x = 9.0 + k * 1.9
        if tip:
            m.bar(Q(x - 0.2, 0.3), Q(x + 0.2, 0.3), 1.35 - k * 0.12, EDGE)
        else:
            ring(m, Q(x, 0.3), 1.5 - k * 0.12, "x", 0.6, EDGE)
    long = {"_r0": 0.2, "_r1": 0.65}.get(pose, 1.0)
    for sd in (-1, 1):
        m.bar(Q(15.4, 0.4, sd * 0.9), Q(15.4 + 3.6 * long, 0.4, sd * 1.3), 0.55, TIP, r2=0.35)
    if pose == "_a":
        q = Q(19.4, 0.4)
        m.dot(*q, "neon_red", 1.5)
        for a in range(6):
            c, w = math.cos(a * math.tau / 6), math.sin(a * math.tau / 6)
            m.bar(q, (q[0] + 1.6, q[1] + c * 2.6, q[2] + w * 2.6), 0.5, "neon_red", r2=0.3)
    elif pose == "_f0":
        m.dot(*Q(18.4, 0.4), "neon_red", 0.7)
    for sd in (-1, 1):                                                             # the small pair, folded on the belly
        m.bar((2.2, sd * 3.2, 15.4), (4.0, sd * 3.6, 12.8), 0.62, EDGE)
        m.bar((4.0, sd * 3.6, 12.8), (5.0, sd * 1.4, 13.6), 0.5, BONE, r2=0.35)
    return groom(m, 5)


# ------------------------------------------------------------------- brute


def brute(pose):
    m = model(44 if pose not in ("_m2", "_s1") else 54, 44, 44)
    hit = pose in ("_m0", "_a", "_m2")
    bash = {"_s0": -1, "_s1": 1}.get(pose, 0)
    open_ = pose == "_o"
    for sd in (-1, 1):
        s = 1.4 if (hit or bash > 0) and sd > 0 else 0.0
        st = stride(pose, 0.0 if sd > 0 else 0.5)
        leg(m, (-1.0, 4.2, 11.0), (2.6 + s, 5.4, 7.6), (-1.8 + s * 0.6, 5.4, 4.2), (0.8 + s, 5.6, 1.0), sd, r=2.7, toe=3.4, step=st, far=2.4)
        plate(m, (0.4 + s * 0.5 + st[0], sd * 5.2, 9.4 + st[1]), (3.6, 2.9, 3.6), (0.7, sd * 0.7, 0.4), 0.05, rim2=BONE)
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
    jaws(m, (7.4, 0, 19.8), 2.8, 0.9 if hit or bash > 0 else 0.2, 1.6)
    for sd in (-1, 1):
        plate(m, (-0.6, sd * 8.4, 21.6), (4.8, 4.4, 4.2), (0, sd * 0.7, 0.8), -0.15, rim2=BONE)
        m.bar((-0.6, sd * 11.2, 24.0), (-1.8, sd * 13.6, 27.2), 1.1, BONE, r2=0.4)
        m.bar((1.8, sd * 10.4, 24.0), (2.4, sd * 12.4, 26.4), 0.9, BONE, r2=0.4)
    # right: the maul
    e, h = {"_m0": ((-1.6, -11.6, 27.0), (-3.0, -9.0, 34.4)), "_a": ((5.4, -11.6, 25.6), (11.0, -8.4, 28.0)), "_m2": ((6.0, -10.4, 15.4), (12.6, -6.4, 4.4)),
            "_s0": ((-2.4, -11.8, 16.6), (-3.6, -11.2, 10.6)), "_s1": ((-3.4, -11.8, 18.4), (-6.4, -11.4, 13.0))}.get(pose, ((0.4, -11.4, 16.2), (4.0, -11.2, 10.4)))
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
    cy = 5.4
    if open_:
        sx, cy = 4.6, 12.6
    if bash:
        sx, cy = (7.6, 4.4) if bash < 0 else (15.6, 2.6)
    m.bar((0.2, 8.6, 20.0), (3.6 if not open_ else 0.6, 10.6, 15.0), 2.4, FLESH, r2=2.0)
    m.bar((3.6 if not open_ else 0.6, 10.6, 15.0), (sx - 1.0, cy + 1.2, 13.4), 2.0, SHELL)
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
    low = pose in ("_c", "_l", "_s0")
    slash = {"_s0": 0, "_s1": 1, "_s2": 2}.get(pose, -1)
    run = pose[:2] == "_w"
    up = 7.0 if air else -2.6 if low else 1.4 * abs(stride(pose)[0]) if run else 0.0
    X, Y, Z = m._grid()
    # long back legs folded high beside it, or flung out behind
    for sd in (-1, 1):
        if air:
            hip, knee, hock, foot = (-4, 2.4, 9.6 + up), (-9.0, 4.6, 8.4 + up), (-13.4, 4.2, 11.0 + up), (-18.6, 4.4, 8.6 + up)
        else:
            dx, dz = stride(pose, 0.0 if sd > 0 else 0.38)
            dx, dz = dx * 5.0, dz * 4.0
            hip, knee = (-4, 2.4, 8.4 + up), (0.2 + dx * 0.35, 5.6, 13.4 + up * 0.6)
            hock, foot = (-9.4 + dx * 0.7, 6.2, 7.0 + dz + up * 0.7), (-5.0 + dx, 6.0, 0.9 + dz)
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
                m.bar(foot, (foot[0] + 3.0, foot[1] + k * 1.6, foot[2] - 0.4), 0.7, BONE, r2=0.35)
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
    dz = 3.2 if air or slash > 0 or pose == "_l" else 1.7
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
            dx, dz = stride(pose, 0.5 if sd > 0 else 0.88)
            dx, dz = dx * 4.4, dz * 4.0
            e, w, t = (3.4 + dx * 0.4, sd * 6.0, 6.6 + up * 0.5), (8.6 + dx * 0.8, sd * 5.6, 10.2 + dz + up * 0.5), (12.4 + dx, sd * 4.4, 0.8 + dz)
            if low:                                        # scythes drawn back, about to spring
                e, w, t = (0.4, sd * 6.8, 6.0), (5.0, sd * 8.4, 9.4), (9.6, sd * 7.0, 0.8)
            if pose == "_l":                               # both driven into the floor in front
                e, w, t = (6.0, sd * 5.4, 9.0), (12.6, sd * 3.6, 10.6), (15.6, sd * 2.2, 0.6)
            if slash == 0:                                 # one up beside its head, the other to stand on
                e, w, t = ((3.0, 8.0, 14.0), (6.0, 11.0, 20.0), (14.0, 13.0, 23.0)) if sd > 0 else (e, w, t)
            if slash == 1:                                 # across, while the second comes up
                e, w, t = ((7.0, 5.0, 11.0), (13.0, 0.0, 12.0), (19.0, -7.0, 8.0)) if sd > 0 else ((3.0, -8.0, 14.0), (6.0, -11.0, 20.0), (14.0, -13.0, 22.0))
            if slash == 2:
                e, w, t = ((2.0, 6.8, 8.0), (6.0, 8.0, 10.6), (10.0, 7.0, 1.6)) if sd > 0 else ((7.0, -5.0, 11.0), (13.0, 0.0, 12.0), (19.0, 7.0, 8.0))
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
    m = model(46 if pose != "_s1" else 54, 32, 36)
    spit = pose == "_a"
    full = pose == "_c"
    stab = {"_s0": 1, "_s1": 2}.get(pose, 0)
    dead = {"_fall0": 1, "_fall1": 2, "_down": 3}.get(pose, 0)
    sink = (0, 1.6, 4.0, 5.4)[dead]
    X, Y, Z = m._grid()
    for i, (x, fx) in enumerate(((4.0, 8.0), (-4.0, -8.6))):
        for sd in (-1, 1):
            dx, dz = stride(pose, 0.0 if (sd > 0) == (i == 0) else 0.5)
            dx, dz = dx * 2.6, dz * 3.0
            out = 1.0 + 0.06 * dead
            hip, knee, foot = (x, sd * 3.0, 8.4 - sink), (fx * 0.9 + dx * 0.5, sd * 8.4 * out, 12.0 + dz * 0.5 - sink * 1.1), (fx * 1.15 * out + dx, sd * 9.6 * (out + 0.1 * dead), 0.6 + dz)
            if stab and i == 0 and sd < 0:                 # a foreleg up, then through you
                knee, foot = ((9.0, -7.0, 17.0), (14.6, -7.4, 21.0)) if stab == 1 else ((13.0, -5.0, 12.4), (22.4, -2.6, 6.0))
            m.bar(hip, knee, 1.8, FLESH, r2=1.25)
            m.bar(knee, foot, 1.3, SHELL, r2=0.7)
            m.bar([a * 0.8 + b * 0.2 for a, b in zip(foot, knee)], foot, 0.95, BONE, r2=0.4)
            m.dot(knee[0], knee[1], knee[2], EDGE, 1.45)
            m.bar(knee, (knee[0] * 1.05, knee[1] + sd * 1.0, knee[2] + 3.2), 0.85, BONE, r2=0.35)
            q = [a * 0.55 + b * 0.45 for a, b in zip(knee, foot)]
            m.bar(q, (q[0] - (1.4 if x > 0 else -1.4), q[1] + sd * 1.0, q[2] + 0.8), 0.6, BONE, r2=0.3)
    m.ellipsoid((0, 0, 8.8 - sink), (7.0, 4.4, 3.4), FLESH)
    # the sac, held in ribs of shell
    c, r = ((-3.6, 0, 14.4), (8.0, 6.4, 6.4)) if not full else ((-3.6, 0, 14.9), (8.5, 7.2, 7.2))
    if pose == "_r":                                           # spent: the bag hangs slack
        c, r = (-3.6, 0, 13.2), (8.0, 6.0, 5.2)
    c = (c[0], 0, c[2] - sink)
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
    if dead:                                                   # it burst: ribs standing round an empty bag
        gone = (d < 0.93) & (Z > c[2] - (2.0, 3.6, 4.6)[dead - 1])
        m.fill(gone, 0)
        m.fill((d < 1.2) & (d > 0.84) & (Z > c[2] + (4.6, 2.4, 0.8)[dead - 1] + (n - 0.5) * 7), 0)
        m.fill((d < 0.84) & (d > 0.7) & (Z < c[2] - 1.4) & (n > 0.4), FLESH)
    for k in range(5 if not dead else 0):
        x = 2.0 - k * 2.9
        z = c[2] + r[2] * math.sqrt(max(0.05, 1 - ((x - c[0]) / r[0]) ** 2)) + 0.4
        m.bar((x, 0, z), (x - 1.8, 0, z + 2.6), 0.85, BONE, r2=0.35)
    # neck and head: a throat with four petals of jaw
    neck = [(4.0, 0, 11.0, 2.7), (8.0, 0, 13.6, 2.3), (10.4, 0, 16.8, 2.0)] if not spit else [(4.0, 0, 11.0, 2.7), (8.6, 0, 13.0, 2.5), (12.4, 0, 14.4, 2.3)]
    if full:                                                   # reared back, throat filling
        neck = [(4.0, 0, 11.0, 2.9), (7.0, 0, 15.0, 2.9), (8.0, 0, 19.0, 2.4)]
    if pose == "_c0":
        neck = [(4.0, 0, 11.0, 2.8), (7.6, 0, 14.4, 2.6), (9.4, 0, 18.0, 2.2)]
    if pose == "_r":
        neck = [(4.0, 0, 11.0, 2.6), (8.6, 0, 11.6, 2.1), (12.4, 0, 10.4, 1.9)]
    if dead:
        neck = [(4.0, 0, 11.0 - sink, 2.7), (8.6, 0, 11.4 - sink * 1.35, 2.4), (12.4, 0, 9.0 - sink * 1.1, 2.0)]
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
    g = {"_a": 2.4, "_c": 1.6, "_r": 1.6, "_s1": 1.8}.get(pose, 0.8)
    for sy, sz in ((1, 0.7), (-1, 0.7), (1, -0.8), (-1, -0.8)):
        a = (h[0] + 3.0, sy * 1.4, h[2] + sz)
        b = (h[0] + 6.4, sy * (1.3 + g), h[2] + sz * (1.0 + g))
        m.bar(a, b, 1.05, SHELL if sz > 0 else FLESH, r2=0.75)
        m.bar(b, (h[0] + 8.0, sy * (0.8 + g), h[2] + sz * (0.6 + g)), 0.55, TIP, r2=0.3)
    m.dot(h[0] + 4.2, 0, h[2], ACID, 0.7 if dead or pose == "_r" else 2.0 if full else 1.35)
    if spit:
        m.dot(h[0] + 7.6, 0, h[2], ACID, 1.7)
        m.dot(h[0] + 7.9, 0, h[2] + 0.2, "opt_yellow", 0.9)
    return groom(m, 11)


# ----------------------------------------------------------------- officer


def officer(pose):
    cut = pose in ("_s0", "_s", "_s2")
    m = model(46 if not cut else 60, 44 if not cut else 62, 50)
    call = pose in ("_a", "_k1")
    wrap = pose == "_k0"
    X, Y, Z = m._grid()
    for sd in (-1, 1):
        leg(m, (-0.4, 2.6, 15.6), (3.0, 3.6, 11.0), (-2.4, 3.6, 5.8), (0.6, 3.9, 0.8), sd, r=1.8, toe=2.8, step=stride(pose, 0.0 if sd > 0 else 0.5) if not cut else (sd * 1.1, 0), far=2.8)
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
        if pose == "_k1":                                  # the beat: up and forward
            tips = [(1.0, 18.6, 35.0), (-3.0, 19.4, 22.0), (-6.4, 12.0, 11.0), (-7.2, 1.0, 6.0)]
        if wrap:                                           # drawn in round itself
            tips = [(6.4, 1.6, 7.0), (3.0, 8.0, 5.0), (-3.6, 8.4, 4.0), (-7.0, 1.0, 4.0)]
        tips = [np.array(both(t, sd)) for t in tips]
        elbow = np.array(both((1.6, 8.8, 28.6) if wrap else (-5.2, 6.4, 30.6) if not call else (-4.4, 10.6, 34.6) if pose == "_a" else (-3.0, 10.0, 38.4), sd))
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
    if cut:
        gx, gy = {"_s0": (0.0, -9.6), "_s": (6.0, -10.8), "_s2": (6.2, -2.6)}[pose]
    e = (0.4 + (gx - 3.4) * 0.5, -9.0 + (gy + 11.6) * 0.4, 21.4)
    m.bar((0.2, -5.6, 25.0), e, 1.3, FLESH, r2=1.05)
    m.bar(e, (gx, gy, 20.0), 1.15, SHELL, r2=0.95)
    if cut:                                                    # swung flat across its front
        g0, g1 = [np.array(p) for p in {"_s0": ((2.0, -7.0, 21.0), (-12.0, -20.0, 27.0)), "_s": ((4.0, -12.0, 17.0), (25.0, -2.0, 13.0)),
                                        "_s2": ((5.0, -6.0, 17.0), (12.0, 18.0, 13.0))}[pose]]
        ax = unit(g1 - g0)
        sd_ = unit(np.cross((0, 0, 1), ax))
        m.bar(g0, g1, 0.62, "bark2")
        for t in (0.1, 0.45, 0.6, 0.8, 0.95):
            m.dot(*(g0 + (g1 - g0) * t), EDGE, 1.0)
        al = (X - g1[0]) * ax[0] + (Y - g1[1]) * ax[1] + (Z - g1[2]) * ax[2]
        ac = (X - g1[0]) * sd_[0] + (Y - g1[1]) * sd_[1]
        d = np.hypot(ac - 3.2, al - 1.4)
        flat = np.abs(Z - g1[2] - al * ax[2]) < 0.75
        blade = flat & (d < 7.4) & (np.hypot(ac - 5.4, al - 2.2) > 7.2) & (ac < 1.4)
        m.fill(blade, BONE)
        m.fill(blade & (d > 6.4), TIP)
        m.dot(*g1, "neon_red", 0.95)
    else:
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


# ------------------------------------------------------------ acid, a hole


def glob(_pose):
    m = V.Model(14, 10, 10)
    n = noise3(m.g.shape, 2.4, 3)
    X, Y, Z = m._grid()
    d = np.sqrt((X / 4.4) ** 2 + (Y / 3.4) ** 2 + ((Z - 5) / 3.4) ** 2)
    m.fill(d < 0.84 + n * 0.3, ACID)
    m.fill((d < 0.7) & (n > 0.55), "opt_yellow")
    chain(m, [(-2.0, 0.6, 5.4, 1.5), (-5.0, 1.0, 6.0, 0.8), (-6.4, 0.6, 6.2, 0.4)], ACID)
    m.dot(-5.6, -1.6, 4.4, ACID, 0.6)
    return m


def pool(k):
    """Acid on the floor, eating in: three stills that bubble."""
    m = V.Model(46, 46, 5)
    X, Y, Z = m._grid()
    n = noise3((m.sx, m.sy, 1), 9.0, 17)
    n2 = noise3((m.sx, m.sy, 1), 3.0, 18 + k)
    r = np.hypot(X, Y) / 20.0 + (n - 0.5) * 0.7
    m.fill((r < 1.0) & (Z < 0.6), "olive")
    m.fill((r < 0.9) & (Z < 1.1), ACID)
    m.fill((r < 0.8) & (Z < 1.1) & (n2 > 0.72), "opt_yellow")
    m.fill((r > 0.9) & (r < 1.0) & (Z < 1.1) & (n2 > 0.5), "umbra_black")
    rng = np.random.default_rng(30 + k)
    for _ in range(13):
        a, q = rng.random() * math.tau, rng.random() * 14
        b = 0.7 + rng.random() * 1.3
        m.ellipsoid((math.cos(a) * q, math.sin(a) * q, 1.0), (b, b, b), ("opt_yellow", ACID)[int(rng.random() * 2)])
    return m


def hole(_pose):
    """Where one came up through the floor: broken plate and clawed earth."""
    m = V.Model(34, 34, 8)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 3.0, 44)
    q = np.hypot(X, Y)
    m.fill((q < 7.6) & (Z < 0.6), "umbra_black")
    h = 4.4 * np.exp(-((q - 9.4) / 2.6) ** 2) + (n - 0.5) * 2.4
    m.fill((Z < h) & (q < 15), "smoke")
    m.fill((Z < h) & (q < 15) & (n > 0.6), "grime")
    rng = np.random.default_rng(6)
    for k in range(11):
        a = k * math.tau / 11 + rng.random() * 0.3
        c, s = math.cos(a), math.sin(a)
        m.bar((c * 7.4, s * 7.4, 1.4), (c * (10 + rng.random() * 3), s * (10 + rng.random() * 3), 4.0 + rng.random() * 2.4), 1.1, SHELL if k % 2 else "grime", r2=0.5)
    return m


MODELS = {"gunner": gunner, "brute": brute, "leaper": leaper, "spitter": spitter, "officer": officer}
WALK = ("_w0", "_w1", "_w2", "_w3")
FALL = ("_fall0", "_fall1", "_down")
OWN = {"gunner": ("_f0", "_f2", "_r0", "_r1", "_b0", "_b1"), "brute": ("_m0", "_m2", "_s0", "_s1", "_o"), "leaper": ("_c", "_l", "_s0", "_s1", "_s2"),
       "spitter": ("_c0", "_c", "_r", "_s0", "_s1"), "officer": ("_s0", "_s", "_s2", "_k0", "_k1")}
BITS = {"glob": glob, "pool_0": lambda _: pool(0), "pool_1": lambda _: pool(1), "pool_2": lambda _: pool(2), "hole": hole}


def fallen(n, pose):
    """Shot dead: over on its back, or on its side with its legs in the air;
    the spitter goes down where it stands."""
    k = FALL.index(pose)
    if n == "spitter":
        m = spitter(pose)
    elif n == "leaper":
        m = topple(leaper(("_c", "_w1", "_w3")[k]), (30, 75, 112)[k], "x", (0, 0, 1.0)[k])
    else:
        m = topple(MODELS[n]({"brute": ("_w1", "_w1", "_o"), "gunner": ("_w1", "_x1", "_x2")}.get(n, ("_w1",) * 3)[k]), (-28, -62, -86)[k], "y", (0, 0, 1.2)[k])
    if k == 2:                                                 # its lights go out
        for a, b in (("neon_red", "red_dark"), ("neon_red2", "umbra_black")):
            m.g[m.g == M[a]] = M[b]
    return m


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    jobs = [(n, p, make(p) if p not in FALL else fallen(n, p)) for n, make in MODELS.items() if not args or n in args
            for p in ("", "_a") + WALK + OWN.get(n, ()) + FALL]
    jobs += [(n, "", make("")) for n, make in BITS.items() if not args or "bits" in args]
    for n, pose, m in jobs:
        m.soft = False
        m.extra["true_shade"] = True
        m.export("vx_vh_" + n + pose, blend=slow, preview=slow)
        print(n + pose, m.g.shape)


if __name__ == "__main__":
    main()
