"""Old security machines that still guard derelicts, bunkers and works
(vx_rb_<kind><pose>), in fine voxels. One maker's look: worn pale armour cut
in chamfered sheets over dark joints, amber eyes, hazard paint where it bites.

Run from the repo root:
    python3 art/voxel/pipeline/foe_robots.py [names...] [--fast]

| Model | What |
|---|---|
| warden | a walking gun shut behind two doors |
| tick | a six-legged mine, knee high, comes in packs |
| arc | thin, a hoop of coils for a head; two string lightning between them |
| mender | low, six legs, two tool arms: puts wrecks back on their feet |
| breaker | all shoulders, one ram of a fist |

Everyone faces +x. foe_robots.gd MOVES plays the frames.
All: "" standing, "_w0".."_w3" walking; all but the tick, which blows up: "_fall0", "_fall1", "_down".

| | Moves |
|---|---|
| warden | "_o0" doors parting, "_o" open, "_a" open and firing |
| tick | "_c" low, "_a" in the air, "_r" armed and red |
| arc | "_c" arms rising, "_a" charged, "_a0".."_a3" charged and walking |
| mender | "_a", "_b" welding |
| breaker | "_s0" ram drawn back, "_a" through you, "_v" stooped, its vents glowing |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V, noise3  # noqa: E402
from vharr_brood import trim  # noqa: E402
from vharr_foot import model, ring, stride, topple, unit  # noqa: E402

M = V.M
PALE, FRAME, JOINT, STEEL, EYE = "ter_conc2", "opt_iron2", "dark", "bare_metal", "neon_amber"
WALK = ("_w0", "_w1", "_w2", "_w3")
FALL = ("_fall0", "_fall1", "_down")


# ------------------------------------------------------------- one maker's parts


def plate(m, c, r, n, k=0.15, mat=PALE, rim=FRAME, w=0.17, thick=0.3):
    """Bent sheet armour: the side of a chamfered block that n points to, from
    k out, its lower edge in rim, with seams and bolts."""
    X, Y, Z = m._grid()
    n = unit(n)
    a, b, q = np.broadcast_arrays((X - c[0]) / r[0], (Y - c[1]) / r[1], (Z - c[2]) / r[2])
    A, B, Q = np.abs(a), np.abs(b), np.abs(q)
    d = np.maximum.reduce([A, B, Q, (A + B) / 1.42, (A + Q) / 1.42, (B + Q) / 1.42, (A + B + Q) / 1.8]) / .9
    t = a * n[0] + b * n[1] + q * n[2]
    on = (d <= 1) & (d > 1 - thick) & (t > k)
    m.fill(on, mat)
    if rim:
        m.fill(on & (t < k + w), rim)
    s = on & (d > .9)
    if r[0] > 5:
        m.fill(s & (np.abs(np.mod(X - c[0] + r[0] * .5, r[0]) - .25) < .26), FRAME)
    m.fill(s & (np.mod(X * 2, 7) < 1) & (np.mod(Y * 2, 6) < 1) & (np.mod(Z * 2, 6) < 2), STEEL)


def wear(m, seed):
    """Years of it: dirt from the feet up, rust runs, paint down to the metal."""
    n, n2 = noise3(m.g.shape, 4.0, seed), noise3(m.g.shape, 1.7, seed + 1)
    Z = m._grid()[2]
    g = m.g
    on = g == M[PALE]
    g[on & (n > 0.7)] = M["ter_conc"]
    g[on & (n2 < 0.2)] = M["steel2"]
    g[on & (n < 0.3) & (n2 > 0.5)] = M["rust_streak"]
    g[on & (n2 > 0.86)] = M[JOINT]
    g[on & (Z < 5) & (n2 > 0.55)] = M["ter_dirt"]
    k = g == M[JOINT]
    g[k & (n > 0.72)] = M["opt_iron"]
    g[k & (n2 < 0.14)] = M["rusty"]
    return m


def joint(m, p, r, w=None):
    """A round pivot, its pin across the body."""
    ring(m, p, r, "y", w or r * 1.5, JOINT)
    ring(m, p, r * 0.55, "y", (w or r * 1.5) + 0.8, STEEL)


def piston(m, a, b, r=0.6):
    c = [(p + q) / 2 for p, q in zip(a, b)]
    m.bar(a, c, r, FRAME)
    m.bar(c, b, r * 0.6, STEEL)


def shell(m, a, b, r, n, k=0.05):
    """An armour cover over a limb from a to b on side n."""
    a, b, n = np.array(a, float), np.array(b, float), unit(n)
    P = np.stack(np.broadcast_arrays(*m._grid()), -1)
    v = b - a
    t = ((P - a) @ v) / float(v @ v)
    q = P - a - np.clip(t, 0, 1)[..., None] * v
    d = np.linalg.norm(q, axis=-1)
    s = (q @ n) / np.maximum(d, 1e-6)
    rr = r * (1 - 0.28 * np.clip(t, 0, 1))
    on = (t > 0) & (t < 1) & (d < rr) & (d > rr - 1.1) & (s > k)
    m.fill(on, PALE)
    m.fill(on & ((t < 0.09) | (t > 0.91)), FRAME)


def lights_out(m):
    for a, b in ((EYE, "neon_amber2"), ("neon_amber2", "umbra_black"), ("neon_cyan", "gunmetal"), ("fire_white", "gunmetal"), ("engine_hot", "gunmetal")):
        m.g[m.g == M[a]] = M[b]
    return m


# --------------------------------------------------------------------- the machines


def warden(pose):
    """A walking gun, shut up like a clam behind two plates that swing out
    when it shoots."""
    fire = pose == "_a"
    open_ = {"_o0": 0.45, "_o": 1.0, "_a": 1.0}.get(pose, 0.0)
    m = model(60, 54, 46)
    for sd in (-1, 1):
        dx, up = stride(pose, 0.0 if sd > 0 else 0.5)
        dx, up = dx * 3.0, up * 2.6
        s = 0.0 if pose[:2] == "_w" else 1.6 if sd > 0 else -1.4
        hip, knee = (-1, sd * 6.2, 18.5), (4.0 + s + dx * .5 + up * .5, sd * 7.4, 13.2 + up * .5)
        hock, foot = (-4.4 + s + dx * .9, sd * 7.6, 7.0 + up * .9), (0.4 + s * 1.6 + dx, sd * 7.8, 1.2 + up)
        m.bar(hip, knee, 1.7, JOINT)
        m.bar(knee, hock, 1.35, JOINT)
        m.bar(hock, foot, 1.1, JOINT)
        shell(m, hip, knee, 3.0, (0.7, sd * 0.7, 0.4))
        shell(m, knee, hock, 2.4, (0.9, sd * 0.3, -0.2))
        piston(m, (-3.4, sd * 6.4, 15.6), (hock[0] + 1.2, sd * 7.4, hock[2] + 1.4))
        for p, r in ((hip, 2.3), (knee, 1.9), (hock, 1.6)):
            joint(m, p, r, 3.2)
        for a in (-0.5, 0.5, math.pi):
            t = (foot[0] + math.cos(a) * 4.4, foot[1] + math.sin(a) * 3.4, 0.7 + up * .8)
            m.bar(foot, t, 1.0, JOINT, r2=0.8)
            m.dot(*t, STEEL, 0.9)
    m.bar((-1, -6, 18.5), (-1, 6, 18.5), 2.0, FRAME)
    m.bar((-1, 0, 18), (-1, 0, 22), 3.2, JOINT)
    # hull: a long keel between two shoulders, vents behind
    m.ellipsoid((-2, 0, 26), (8.5, 6.4, 6.0), JOINT)
    plate(m, (-2.6, 0, 26.4), (9.4, 7.4, 6.8), (-0.5, 0, 0.9), -0.05, thick=0.22, w=0.09)
    for y in (-3, 0, 3):
        m.bar((-10.4, y, 24.0), (-8.0, y, 28.5), 0.75, FRAME)
        m.bar((-10.9, y, 24.6), (-9.2, y, 27.6), 0.4, EYE if fire else "neon_amber2")
    m.bar((-4, 3.4, 32), (-6, 3.8, 39), 0.35, STEEL)
    m.dot(-6, 3.8, 39, "lamp_red", 0.6)
    # what it hides: the core and the eye
    m.ellipsoid((5.4, 0, 26.2), (2.6, 3.4, 3.4), FRAME)
    for x, r, w, c in ((7.4, 2.6, 1.0, STEEL), (7.9, 1.9, 1.2, EYE), (8.5, 0.8, 1.0, "fire_white")):
        ring(m, (x, 0, 26.2), r, "x", w, c)
    for sd in (-1, 1):                                         # twin rotary guns at the shoulders
        y = sd * 9.0
        m.bar((-1, sd * 5, 27.5), (-1, y, 27), 1.7, FRAME)
        m.bar((-5.4, y, 27), (4, y, 27), 2.5, JOINT)
        shell(m, (-5.8, y, 27), (4.6, y, 27), 3.3, (0, sd * 0.4, 1), k=0.2)
        ring(m, (-5.2, y, 23.2), 2.4, "y", 3.0, "olive2")
        ring(m, (-5.2, y, 23.2), 1.0, "y", 3.6, STEEL)
        for a in range(5):
            t = a * math.tau / 5 + (.6 if fire else 0)
            c, s = math.cos(t) * 1.15, math.sin(t) * 1.15
            m.bar((4, y + c, 27 + s), (15, y + c, 27 + s), 0.5, STEEL)
        for x in (8.6, 14):
            ring(m, (x, y, 27), 1.9, "x", 0.9, FRAME)
        if fire:
            m.dot(16.4, y, 27, "fire_white", 1.3)
            for a in range(6):
                c, s = math.cos(a * math.tau / 6), math.sin(a * math.tau / 6)
                m.bar((15.8, y, 27), (18.4, y + c * 2.8, 27 + s * 2.8), 0.7, "fire_yellow", r2=0.35)
            m.bar((16, y, 27), (21.5, y, 27), 1.0, "fire_yellow", r2=0.4)
    X, Y, Z = m._grid()
    for sd in (-1, 1):                                         # the two doors
        cx, cy, yaw = 8.6 + .2 * open_, sd * (3.5 + 10.7 * open_), sd * (0.38 + 0.67 * open_)
        c, s = math.cos(yaw), math.sin(yaw)
        u, v, h = (X - cx) * c + (Y - cy) * s, -(X - cx) * s + (Y - cy) * c, Z - 24.0
        half = 4.5 - np.clip(np.abs(h) - 5.5, 0, 9) * 0.45
        bow = -0.03 * v * v - 0.018 * h * h
        on = (np.abs(v) < half) & (np.abs(h) < 10) & (u < bow + 0.4) & (u > bow - 1.3)
        m.fill(on, PALE)
        m.fill(on & ((np.abs(v) > half - 0.8) | (np.abs(h) > 9.2)), FRAME)
        f = on & (u > bow - 0.5)
        m.fill(f & (np.abs(h - 5.0) < 0.5), FRAME)
        band = f & (h < -5) & (h > -7.4)
        m.fill(band, "hazard")
        m.fill(band & (np.mod(v + h, 3) < 1.5), "hazard_k")
        if open_ < .3:                                         # a slit to see by
            m.fill(f & (np.abs(h - 2.4) < 0.5) & (v * sd < 1.6) & (v * sd > -3.2), EYE)
        m.bar((1, sd * 6.4, 21.5), (cx - 1.5 * c, cy - 1.5 * s, 22.0), 0.9, STEEL)
    return wear(m, 4)


def tick(pose):
    leap, armed = pose == "_a", pose in ("_a", "_r")
    m = model(28, 28, 22)
    up = 6 if leap else -1.6 if pose == "_c" else 0
    hot = "neon_red" if armed else EYE
    for k in range(6):
        a = (k + 0.5) * math.tau / 6
        c, s = math.cos(a), math.sin(a)
        dx, dz = stride(pose, 0.5 * (k % 2))
        dx, dz = dx * 1.8, dz * 2.2
        if leap:
            e, f = (c * 7.0, s * 7.0, 8.6 + up), (c * 10.6, s * 10.6, 5.4 + up)
        else:
            e, f = (c * 7.2 + dx * .5, s * 7.2, 7.4 + up * .6 + dz * .6), (c * 9.8 + dx, s * 9.8, 0.6 + dz)
        m.bar((c * 3.6, s * 3.6, 4.6 + up), e, 0.8, JOINT)
        m.bar(e, f, 0.75, PALE, r2=0.35)
        m.dot(*e, STEEL, 1.0)
    m.ellipsoid((0, 0, 4.8 + up), (5.0, 5.0, 2.4), JOINT)
    X, Y, Z = m._grid()
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    rr = r * np.cos(np.mod(a, math.tau / 6) - math.pi / 6) * 1.05
    dome = (rr < 5.0) & (rr + (Z - 5 - up) * 1.1 < 7.6) & (Z < 8.6 + up) & (Z > 5.4 + up)
    m.fill(dome, PALE)
    m.fill(dome & (np.abs(np.sin(a * 3)) < 0.16), FRAME)
    m.fill((r < 5.9) & (r > 4.2) & (Z > 4.6 + up) & (Z < 5.6 + up), hot if armed else "neon_amber2")
    m.dot(0, 0, 8.6 + up, hot, 1.7)
    m.dot(5.0, 0, 5.8 + up, hot, 1.2)
    return wear(m, 9)


def arc(pose):
    """Tall and thin, a hoop of coils for a head."""
    on = pose[:2] == "_a"
    u = {"_a": 1.0, "_c": .5}.get(pose[:2], 0)
    pose = "_w" + pose[2:] if len(pose) > 2 else pose
    m = model(38, 38, 54)
    for k in range(3):
        a = k * math.tau / 3 + math.pi
        c, s = math.cos(a), math.sin(a)
        dx, dz = stride(pose, k / 3.0)
        dx, dz = dx * 3.0, dz * 2.6
        kn, ft = (c * 6.8 + dx * .5, s * 6.8, 12.4 + dz * .6), (c * 9.2 + dx, s * 9.2, 0.8 + dz)
        m.bar((c * 1.6, s * 1.6, 17), kn, 1.2, JOINT)
        m.bar(kn, ft, 1.05, JOINT, r2=0.8)
        shell(m, kn, (ft[0], ft[1], ft[2] + 1.2), 2.0, (c, s, 0.3))
        m.dot(*kn, STEEL, 1.6)
        m.bar((ft[0] - c * 1.2, ft[1] - s * 1.2, ft[2]), (ft[0] + c * 1.8, ft[1] + s * 1.8, ft[2]), 0.9, FRAME)
    m.ellipsoid((0, 0, 17.6), (3.6, 3.6, 2.4), JOINT)
    for i, z in enumerate(np.arange(19.5, 30, 1.6)):           # insulators up the spine
        m.cylinder((0, 0, z), 2.9 - i * 0.14, 0.8, "z", "copper" if i % 2 else FRAME)
    m.cylinder((0, 0, 24.5), 1.4, 12, "z", JOINT)
    for sd in (-1, 1):
        plate(m, (0, sd * 0.4, 25.5), (4.6, 4.6, 6.4), (0.3, sd, 0.1), 0.45)
        e = (2.0, sd * (8.6 + .8 * u), 25 + 6 * u)
        h = (4.8 - .8 * u, sd * (9.6 + 3.4 * u), 18.2 + 18.8 * u)
        m.bar((0, sd * 3, 29.0), e, 1.0, JOINT)
        m.bar(e, h, 0.95, JOINT)
        shell(m, e, h, 1.8, (0.3, sd, 0))
        m.dot(*e, STEEL, 1.4)
        d = -1 + 2 * u if u != .5 else .2
        for q in (-1, 1):
            m.bar(h, (h[0] + 1.2 + (1 - abs(d)) * 2, h[1] + q * 1.6, h[2] + d * 3.8), 0.55, "copper", r2=0.35)
        if u:
            m.dot(h[0] + 1, h[1], h[2] + 3.4 * d, "neon_cyan", 1.5 * max(u, .7))
        if on:
            m.dot(h[0] + 1, h[1], h[2] + 3.4, "engine_hot", 0.8)
    # head: a hoop across, the eye hung in it
    X, Y, Z = m._grid()
    t = np.hypot(np.hypot(Y, Z - 38) - 6.0, X)
    an = np.arctan2(Z - 38, Y)
    m.fill(t < 1.3, JOINT)
    m.fill((t < 1.75) & (np.sin(an * 9) > 0), "copper")
    for q in (-1, 1):
        m.fill((t < 2.0) & (np.abs(an - q * math.pi / 2) < 0.5), PALE)
    m.bar((0, 0, 30), (0, 0, 33), 1.3, JOINT)
    m.dot(0, 0, 38, FRAME, 2.6)
    m.dot(1.2, 0, 38, "neon_cyan" if u else EYE, 2.0)
    m.dot(2.6, 0, 38, "engine_hot" if u else "fire_white", 0.9)
    if on:
        for k in range(5):
            a = k * math.tau / 5 + 0.3
            m.bar((0, math.cos(a) * 2, 38 + math.sin(a) * 2), (0, math.cos(a + .3) * 5.2, 38 + math.sin(a + .3) * 5.2), 0.35, "neon_cyan")
    return wear(m, 12)


def mender(pose):
    """Low, six legs, a rack of parts on its back and two long tool arms."""
    work = {"_a": 1, "_b": 2}.get(pose, 0)
    m = model(56, 40, 32)
    for sd in (-1, 1):
        for k, x in enumerate((-5.5, 0, 5.5)):
            dx, dz = stride(pose, 0.0 if (k + (sd > 0)) % 2 else 0.5)
            dx, dz = dx * 2.6, dz * 2.4
            j = 0.0 if pose[:2] == "_w" else 0.8 if (k + (sd > 0)) % 2 else -0.8
            kn, ft = (x * 1.35 + dx * .5, sd * 9.4, 11.5 + dz * .6), (x * 1.6 + j + dx, sd * 12.8, 0.7 + dz)
            m.bar((x * 0.8, sd * 3.6, 7.6), kn, 1.05, JOINT)
            m.bar(kn, ft, 0.95, JOINT, r2=0.5)
            shell(m, kn, ft, 1.8, (0.1, sd, 0.4))
            m.dot(*kn, STEEL, 1.4)
    m.ellipsoid((0, 0, 8.4), (9.0, 5.2, 3.6), JOINT)
    plate(m, (0, 0, 8.6), (9.8, 6.0, 4.6), (0.15, 0, 1), 0.15)
    X, Y, Z = m._grid()                                        # a green band across: it fixes things
    m.fill((m.g == M[PALE]) & (Z > 9.5) & (np.abs(X + 1) < 1.4), "lamp_green_dim")
    for y, c in ((-3.2, "olive2"), (0, STEEL), (3.2, "copper")):
        m.bar((-9.0, y, 9.6), (-5.0, y, 13.4), 1.35, c)
    m.bar((-9.6, -4.6, 12), (-9.6, 4.6, 12), 0.5, FRAME)
    for sd in (-1, 1):
        m.bar((-9.6, sd * 4.6, 12), (-7, sd * 4.8, 7), 0.5, FRAME)
    m.ellipsoid((9.4, 0, 9.4), (3.2, 3.0, 2.6), JOINT)
    plate(m, (9.4, 0, 9.8), (3.8, 3.6, 3.0), (0.2, 0, 1), 0.1)
    for y, z, r in ((-1.5, 9.2, 1.2), (1.5, 9.2, 1.2), (0, 10.7, 0.8)):
        m.dot(12.0, y, z, "neon_cyan" if work else EYE, r)
    for sd in (-1, 1):
        sh = (6.0, sd * 3.8, 12.0)
        w2 = work and (work == 1) == (sd > 0)                  # one arm down at a time
        if w2:
            e, w, h = (12.0, sd * 7.6, 20.0), (19.0, sd * 4.2, 14.5), (21.5, sd * 1.6, 8.6)
        elif work:
            e, w, h = (9.0, sd * 8.4, 21.0), (17.0, sd * 6.4, 18.5), (20.5, sd * 4.4, 13.6)
        else:
            e, w, h = (3.0, sd * 7.2, 20.5), (11.0, sd * 5.2, 23.0), (15.6, sd * 4.0, 18.4)
        m.bar(sh, e, 1.0, JOINT)
        m.bar(e, w, 0.9, JOINT)
        m.bar(w, h, 0.75, STEEL)
        shell(m, e, w, 1.8, (0, sd * 0.3, 1))
        joint(m, sh, 1.7, 2.4)
        m.dot(*e, STEEL, 1.4)
        m.dot(*w, STEEL, 1.2)
        if sd > 0:                                             # a torch
            d = unit(np.array(h) - np.array(w))
            m.bar(h, np.array(h) + d * 2.6, 0.9, "copper", r2=0.45)
            if w2:
                m.dot(*(np.array(h) + d * 3.6), "engine_hot", 1.3)
        else:                                                  # and a claw
            for q in (-1, 1):
                k = (h[0] + 1.4, h[1] + q * 1.4, h[2] - 1.8)
                m.bar(h, k, 0.6, FRAME)
                m.bar(k, (h[0] + 2.4, h[1] + q * 0.5, h[2] - 3.4), 0.5, STEEL)
    return wear(m, 15)


def breaker(pose):
    """A demolition machine: all shoulders, one ram of a fist that knocks
    cover flat, and vents down its back that glow when it has."""
    hit, back, vent = pose == "_a", pose == "_s0", pose == "_v"
    hot = hit or vent
    m = model(70, 56, 46)
    for sd in (-1, 1):
        dx, up = stride(pose, 0.0 if sd > 0 else 0.5)
        dx, up = dx * 2.8, up * 2.2
        s = 0.0 if pose[:2] == "_w" else 2.6 if sd > 0 else -2.2
        hip, knee, foot = (-2, sd * 6, 14), (1.6 + s + dx * .6 + up * .4, sd * 7.6, 8.4 + up * .7), (-1.2 + s * 1.3 + dx, sd * 8, 2 + up)
        m.bar(hip, knee, 2.7, JOINT)
        m.bar(knee, foot, 2.3, JOINT)
        shell(m, hip, knee, 4.2, (0.7, sd * 0.7, 0.3))
        shell(m, knee, foot, 3.8, (1, sd * 0.3, 0))
        joint(m, knee, 2.8, 4.6)
        m.ellipsoid((foot[0] + 1.4, foot[1], 0.4 + up), (5.4, 3.8, 3.2), FRAME)
        plate(m, (foot[0] + 1.4, foot[1], 0.4 + up), (6, 4.4, 3.8), (0.4, 0, 1), 0.3, rim="hazard")
    lx = 4.0 if hit else 3.0 if vent else -1.6 if back else 0.0
    lz = -2.4 if vent else 0.0
    m.bar((-2, 0, 14), (-2 + lx * 0.3, 0, 20 + lz), 5.0, FRAME)
    m.ellipsoid((-1 + lx * 0.6, 0, 25 + lz), (8.6, 10.2, 8.0), JOINT)
    c = (-0.6 + lx * 0.6, 0, 25.4 + lz)
    plate(m, c, (9.8, 11.2, 9.0), (0.75, 0, 0.7), 0.12, rim="hazard", w=0.13)
    plate(m, (c[0] - 0.4, 0, c[2]), (9.8, 11.0, 9.0), (-0.9, 0, 0.45), 0.35)
    for y in (-3.6, 3.6):                                      # stacks
        m.bar((c[0] - 6.5, y, 29 + lz), (c[0] - 9.5, y, 36.5 + lz), 1.6, FRAME)
        m.dot(c[0] - 9.7, y, 37 + lz, "fire_orange" if hot else "soot", 1.3)
    X, Y, Z = m._grid()
    slats = (np.abs(Y) < (6.0 if vent else 4.5)) & (X < c[0] - (5.6 if vent else 6.5)) & (m.g != 0)
    for z in (21, 23, 25) + ((27,) if vent else ()):
        m.fill((np.abs(Z - z - lz) < (.75 if vent else 0.55)) & slats, "fire_yellow" if vent else "fire_orange" if hit else "neon_amber2")
    m.block(c[0] + 5, -3.4, 26.4 + lz, c[0] + 10.4, 3.4, 30.6 + lz, FRAME, 1.2)
    plate(m, (c[0] + 6.4, 0, 28.8 + lz), (5.0, 4.6, 3.6), (0.2, 0, 1), 0.25, rim="hazard")
    m.bar((c[0] + 10.4, -2.2, 28.4 + lz), (c[0] + 10.4, 2.2, 28.4 + lz), 0.95, EYE if not vent else "neon_amber2")
    # left: a small claw for balance
    d = stride(pose, 0.5)[0] * 1.6 if pose[:2] == "_w" else 0
    a, e, h = (c[0], 10, 28 + lz), (4 + lx * .2 + d * .5, 15, 21 + lz), (10 - lx + d, 13.4, 14 + lz)
    if hit:
        e, h = (-5, 16, 23), (-7, 15, 15)
    if back:
        e, h = (6, 15.4, 23), (12.4, 11.4, 21)
    m.bar(a, e, 2.4, JOINT)
    m.bar(e, h, 2.0, JOINT)
    shell(m, e, h, 3.4, (0.4, 1, 0))
    joint(m, e, 2.6, 4)
    plate(m, (a[0], 11.2, 29.4 + lz), (5.4, 5.0, 4.8), (0, 0.6, 0.8), 0.0, rim="hazard")
    for q in range(3):
        t = (q - 1) * 0.9
        m.bar(h, (h[0] + 2 + math.cos(t), h[1] + math.sin(t) * 3, h[2] - 3), 0.9, STEEL, r2=0.6)
    # right: the ram
    a = (c[0], -10.6, 28.5 + lz)
    e, h, d = {"_a": ((9.0, -14.5, 25.5), (15.5, -11.5, 22.5), (1, 0.18, -0.55)), "_s0": ((-10.0, -17.0, 27.0), (-9.0, -17.4, 21.0), (1, 0.05, .12)),
               "_v": ((6.0, -15.6, 18.0), (9.0, -14.6, 11.4), (1, 0.1, -.5))}.get(pose, ((-7.5, -15.5, 24), (-3.0 + stride(pose)[0] * 1.2, -15.6, 17.5), (1, 0, -0.32)))
    d = unit(d)
    plate(m, (a[0], -12, 30.0 + lz), (6.8, 6.0, 5.8), (0, -0.6, 0.8), -0.05, rim="hazard")
    m.bar(a, e, 3.2, JOINT)
    joint(m, e, 3.4, 5.4)
    m.bar(e, h, 2.8, JOINT)
    h = np.array(h)
    m.bar(h - d * 5, h + d * 5, 4.2, JOINT)
    shell(m, h - d * 5.4, h + d * 5.4, 5.4, (0, -0.6, 0.8), k=-0.2)
    ext = {"_a": 6.5, "_v": 3.0, "_s0": 0.0}.get(pose, 1.0)

    def round_(r, n, off=0.0):
        side = unit(np.cross(d, (0, 0, 1)))
        up = np.cross(side, d)
        return [(side * math.cos(q * math.tau / n + off) + up * math.sin(q * math.tau / n + off)) * r for q in range(n)]
    for o in round_(2.3, 4, .78):
        m.bar(h + d * 4 + o, h + d * (6 + ext) + o, 0.8, STEEL)
    m.bar(h + d * (5.4 + ext), h + d * (8.6 + ext), 5.0, FRAME)
    m.bar(h + d * (6.6 + ext), h + d * (7.2 + ext), 5.3, "hazard")
    for o in round_(3.1, 6):
        m.bar(h + d * (11.8 + ext) + o, h + d * (14.0 + ext) + o, 1.2, STEEL, r2=0.5)
    return wear(m, 21)


# --------------------------------------------------------------------- export

MODELS = {"warden": warden, "tick": tick, "arc": arc, "mender": mender, "breaker": breaker}
OWN = {"warden": ("_o0", "_o") + FALL, "tick": ("_c", "_r"), "arc": ("_c", "_a0", "_a1", "_a2", "_a3") + FALL, "mender": ("_b",) + FALL, "breaker": ("_s0", "_v") + FALL}


def poses(n):
    return ("", "_a") + WALK + OWN[n]


def make(n, pose):
    """Wrecked: over on its back or side, its lights going out."""
    if pose not in FALL:
        return MODELS[n](pose)
    k = FALL.index(pose)
    live = {"warden": "_o0", "arc": "_c", "mender": "_w1", "breaker": "_v"}[n]
    axis = "x" if n in ("arc", "mender", "warden") else "y"
    deg = {"x": (24, 58, 88), "y": (-18, -44, -72)}[axis][k]
    if n == "mender":
        deg = (40, 110, 172)[k]                                # on its back, legs up
    return lights_out(topple(MODELS[n](live), deg, axis, (0, 0, .8)[k])) if k else topple(MODELS[n](live), deg, axis)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n in args or MODELS:
        for pose in poses(n):
            m = trim(make(n, pose))
            m.soft = False
            m.extra["true_shade"] = True
            m.export("vx_rb_" + n + pose, blend=slow, preview=slow)
            print(n + pose, m.g.shape)


if __name__ == "__main__":
    main()
