"""The rest of the Vharr on foot (vx_vh_<kind><pose>), one species with the
gunner, brute and leaper of vharr_foot.py. The rules every one of them keeps:
black shell in overlapping rows over red flesh, red rims, bone only as spines,
blades and claws, a long crest swept back from a wedge of a head, small red
eyes, and no other colour than one small lit part.

Run from the repo root:
    python3 art/voxel/pipeline/vharr_brood.py [names...] [--fast]

| Model | What |
|---|---|
| spitter | four legs under a sac shut in rows of shell; green shows only when it spits |
| officer | tall, the longest crest, wing cases down its back that open when it calls the brood |
| broodling | knee high, comes in numbers |
| thorn | the marksman: thin, a gun as long as it is tall |
| carrier | a walking nest on six legs; its pods (pod, pod_o, pod_b) are drawn on it by the game |
| worker | four arms, blunt crest, no spines: hauls ore |
| tender | robed, a lit pod carried at the belly |
| trader | a frame of goods on its back, a lamp on a staff |
| sketh | Brood-Marshal Sketh, commander of the Swarm |
| voice | the Voice, under a fan of crests, a throat that lights when it speaks |

Everyone faces +x. brood.gd MOVES plays the frames.
All: "" standing, "_w0".."_w3" walking. Fighters, worker and tender: "_fall0", "_fall1", "_down".

| | Moves |
|---|---|
| spitter | "_c0", "_c" the throat fills, "_a" spits, "_r" spent; "_s0", "_s1" stabs with a foreleg |
| officer | "_s0" glaive back, "_s" the sweep, "_s2" past you; "_k0" cases lifting, "_a", "_k1" open and beating: the call |
| broodling | "_c" low, "_a" in the air; "_b0", "_b1" bites at your legs |
| thorn | "_f0" down on one knee aiming, "_a" fires, "_f2" the kick; "_b0", "_b1" the spike on its gun |
| carrier | "_h0", "_a" squats and a pod opens; "_m0", "_m1" rears and comes down |
| worker | "_c" loaded, "_cw0".."_cw3" walking loaded; "_p0", "_p1" cowering |
| tender | "_a" holds the pod up and cries out |
| trader | "_a" offers, "_u" arms and lamp up, "_g" points, "_h" an empty claw, "_n" head down, "_k0", "_k1" raps its staff, "_t0", "_t1" looks a jar over |
| sketh | "_a" commands, "_s0", "_s", "_s2" the war blade, "_k" on one knee, beaten |
| voice | "_a" speaks |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V, noise3  # noqa: E402
from vharr_foot import (BONE, EDGE, FLESH, M, SHELL, TIP, groom, jaws, leg, model, plate, ring, rings, stride, topple, unit)  # noqa: E402

RED, RED2 = "neon_red", "neon_red2"
ACID = "liq_acid"
WALK = ("_w0", "_w1", "_w2", "_w3")
FALL = ("_fall0", "_fall1", "_down")


# ---------------------------------------------------------- the family's parts


def crest(m, h, k=1.0, long=8.0, up=3.2, w=2.6, eyes=3, rows=0):
    """The head at h, k times a soldier's: a long shell crest swept back, eyes
    down each cheek; rows of spines along it for those who lead."""
    x, y0, z = h

    def p(a, b, c):
        return (x + a * k, y0 + b * k, z + c * k)
    m.ellipsoid((x, y0, z), (3.0 * k, w * .86 * k, 2.0 * k), FLESH)
    m.bar(p(.6, 0, .7), p(-long, 0, up), w * k, SHELL, r2=k)
    m.bar(p(2.8, 0, -.1), p(.4, 0, 1.3), 1.25 * k, SHELL, r2=w * k)
    for sd in (-1, 1):
        m.bar(p(2.6, sd * 1.3, .7), p(-.6, sd * (w + .1), 1.2), .55 * k, EDGE)
        m.bar(p(-.6, sd * (w + .1), 1.2), p(-long, sd * .9, up + .4), .55 * k, EDGE, r2=.4 * k)
        for i in range(eyes):
            m.dot(*p(2.7 - i * 1.25, sd * (1.35 + i * .42), .05 - i * .05), RED, max(.5, .5 * k))
    m.bar(p(2.4, 0, 1.2), p(-long + .4, 0, up + 1.4), .5 * k, BONE, r2=.35 * k)
    for i in range(rows):
        t = .25 + .7 * i / max(rows - 1, 1)
        m.bar(p(-long * t, 0, 1.6 + up * t), p(-long * t - 1.6, 0, 4.2 + up * t), .7 * k, BONE, r2=.35)


def torso(m, z, k=1.0, wide=4.3, spines=3, lit=True, x=0.0):
    """Red chest under a black breast, plates down the back, spined shoulders."""
    X, Y, Z = m._grid()
    m.ellipsoid((x + .4, 0, z), (3.5 * k, wide * k, 3.6 * k), FLESH)
    plate(m, (x + .5, 0, z + .2), (4.1 * k, (wide + .4) * k, 4.0 * k), (1, 0, .12), .36)
    if lit:
        m.fill((np.abs(Y) < .5) & (m.g == M[SHELL]) & (X > x + 2) & (Z < z + 2.6) & (Z > z - 3), RED2)
    for i in range(3):
        plate(m, (x - .9 - i * .2, 0, z + (1.2 - i * 2.7) * k), ((3.9 - i * .5) * k, (wide + .6 - i * .7) * k, 3.2 * k), (-1, 0, .45), .18)
        if i < spines:
            m.bar((x - 4.0 * k, 0, z + (2.6 - i * 2.7) * k), (x + (-6.6 + i * .4) * k, 0, z + (4.2 - i * 2.4) * k), .8 * k, BONE, r2=.35)
    for sd in (-1, 1):
        plate(m, (x - .2, sd * (wide + .7) * k, z + 1.6 * k), (2.7 * k, 2.6 * k, 2.5 * k), (0, sd * .7, .8), -.1)
        if spines:
            m.bar((x - .4, sd * (wide + 2.5) * k, z + 3 * k), (x - 1.8, sd * (wide + 4.7) * k, z + 5.2 * k), .75 * k, BONE, r2=.35)


def limb(m, a, e, h, r=1.3, claw=True, d=(1, 0, -.6), blade=0):
    """An arm from shoulder a by elbow e to hand h, its claws pointing along d."""
    m.bar(a, e, r, FLESH, r2=r * .85)
    m.bar(e, h, r * .95, SHELL, r2=r * .7)
    m.dot(*e, EDGE, r)
    if claw:
        for k in (-1, 0, 1):
            m.bar(h, (h[0] + d[0] * 2.4, h[1] + k * 1.2 + d[1] * 2.4, h[2] + d[2] * 2.4), .55, BONE, r2=.3)
    if blade:
        m.bar(e, (e[0] - blade, e[1] * 1.12, e[2] + blade * .5), .75, BONE, r2=.3)


def two_legs(m, hipz, pose="", sp=2.7, r=1.7, s=0.0, toe=2.6, far=2.6, low=0.0):
    """Walking, or standing with the left foot s ahead; low bends the knees."""
    for sd in (-1, 1):
        q = 0.0 if pose[:2] == "_w" else s if sd > 0 else -s * .7
        leg(m, (-.4, sp, hipz - low), (3.2 + q * .8 + low * .5, sp + 1, hipz * .72 - low * .6), (-2.6 + q - low * .2, sp + 1, hipz * .4 - low * .25),
            (.6 + q * 1.6, sp + 1.2, .8), sd, r=r, toe=toe, step=stride(pose, 0.0 if sd > 0 else 0.5), far=far)


def swing(pose, late=0.0):
    return stride(pose, late)[0] if pose[:2] == "_w" else 0.0


def local(m, o, ax, side):
    """The grid seen from o: along ax, across towards side, and off that plane."""
    P = m._grid()
    ax = unit(ax)
    side = np.asarray(side, float)
    side = unit(side - ax * float(np.dot(side, ax)))
    n = np.cross(ax, side)
    return tuple(sum((P[i] - o[i]) * v[i] for i in range(3)) for v in (ax, side, n))


def glaive(m, a, b, side):
    """A pole from a to b with a curved blade of bone at b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    m.bar(a, b, .85, SHELL)
    for t in (.18, .36, .78):
        q = a + (b - a) * t
        m.bar(q - unit(b - a) * .5, q + unit(b - a) * .5, 1.3, EDGE)
    al, ac, n = local(m, b, b - a, side)
    d = np.hypot(ac - 3.6, al - 3.0)
    on = (np.abs(n) < 1.1) & (d < 9.6) & (np.hypot(ac - 6.4, al - 4.0) > 8) & (ac < 1.8)
    m.fill(on, BONE)
    m.fill(on & (d > 8.4), TIP)
    m.fill(on & (np.hypot(ac - 6.4, al - 4.0) < 8.8), EDGE)


def trim(m):
    """Empty margins off, the same on both sides so it still turns about its middle."""
    a, b = np.nonzero(m.g.any(axis=(1, 2)))[0], np.nonzero(m.g.any(axis=(0, 2)))[0]
    px, py = min(a[0], m.sx - 1 - a[-1]) - 1, min(b[0], m.sy - 1 - b[-1]) - 1
    px, py = max(0, px) // 2 * 2, max(0, py) // 2 * 2
    m.g = m.g[px:m.sx - px, py:m.sy - py]
    m.sx, m.sy = m.g.shape[:2]
    m.cx, m.cy = m.sx / 2.0, m.sy / 2.0
    return m


def dead_lights(m):
    for a, b in ((RED, "red_dark"), (RED2, "umbra_black")):
        m.g[m.g == M[a]] = M[b]
    return m


# ------------------------------------------------------------------- fighters


def spitter(pose):
    dead = FALL.index(pose) + 1 if pose in FALL else 0
    sink = (0, 1.8, 4.6, 6.6)[dead]
    stab = {"_s0": 1, "_s1": 2}.get(pose, 0)
    m = model(60, 38, 40)
    # four legs, a corner each
    for i, (x, fx) in enumerate(((4.5, 9.0), (-4.5, -9.0))):
        for sd in (-1, 1):
            dx, dz = stride(pose, 0.0 if (sd > 0) == (i == 0) else 0.5)
            dx, dz = dx * 2.6, dz * 3.0
            out = 1.0 + .07 * dead
            hip = (x, sd * 3.2, 11 - sink)
            kn = (fx * .8 + 1.5 + dx * .5, sd * 7.4 * out, 13.5 + dz * .6 - sink * 1.1)
            hk = (fx * 1.05 - 1.8 + dx * .8, sd * 8.6 * out, 6.4 + dz * .9 - sink * .5)
            ft = (fx * 1.1 + .6 + dx, sd * 9.0 * out, .8 + dz)
            if stab and i == 0 and sd < 0:                 # a foreleg up, then through you
                kn, hk, ft = ((9.4, -7.4, 17.4), (12.0, -8.0, 22.6), (17.6, -7.0, 22.0)) if stab == 1 else ((13.0, -6.0, 14.4), (19.0, -4.0, 10.4), (25.0, -2.0, 6.4))
            m.bar(hip, kn, 1.9, FLESH, r2=1.4)
            m.bar(kn, hk, 1.35, SHELL, r2=1.0)
            m.bar(hk, ft, .95, FLESH, r2=.8)
            plate(m, ((hip[0] + kn[0]) / 2, sd * 6, (hip[2] + kn[2]) / 2 + .8), (3.0, 2.2, 2.6), (.3, sd * .8, .7), 0.)
            m.dot(*kn, EDGE, 1.4)
            m.bar(kn, (kn[0] + .4, kn[1] + sd * 1.2, kn[2] + 3.2), .8, BONE, r2=.35)
            m.bar(hk, (hk[0] - 2, hk[1], hk[2] + 1), .6, BONE, r2=.3)
            if stab and i == 0 and sd < 0:
                m.bar(hk, [a + (a - b) * .5 for a, b in zip(ft, hk)], 1.0, BONE, r2=.3)
                continue
            for q in (-.6, 0, .6):
                m.bar(ft, (ft[0] + math.cos(q) * 3.2, ft[1] + math.sin(q) * 3.2, .5 + dz * .7), .7, BONE, r2=.35)
    m.bar((-7, 0, 12 - sink), (6, 0, 12.5 - sink), 3.4, FLESH, r2=3.0)
    # the sac, behind the shoulders: the acid only shows between the rows
    big = {"_c0": .97, "_c": 1.07, "_a": 1.0, "_r": .84}.get(pose, .94)
    lit = pose in ("_c", "_a")
    z = 17.0 - sink
    if dead:                                                   # it burst: the lower half of the bag, slack and dark
        m.ellipsoid((-5.5, 0, z - 1.6), (7.6, 6.0, 3.6), "red_dark")
    else:
        m.ellipsoid((-5.5, 0, z), (8.4 * big, 6.2 * big, 6.4 * big), ACID if lit else "st_acid")
    for i in range(5):
        x = -12.0 + i * 3.1
        r = max(.35, math.sqrt(max(1 - ((x + 5.5) / 9.6) ** 2, 0))) * (1.0 if dead else .9 if lit else big + .04)
        if dead:                                               # its rows hang open to either side
            for sd in (-1, 1):
                plate(m, (x + .6, sd * (2.2 + dead * .8), z - 1.0), (2.7, 6.0 * r, 6.6 * r), (-.1, sd * 1.0, .35 - .1 * dead), .25, w=.13)
            continue
        plate(m, (x + .6, 0, z - .2), (2.7, 6.9 * r + .5, 7.3 * r + .4), (-.12, 0, 1), -.28, w=.13)
        if i > 0:
            m.bar((x, 0, z - .4 + 7.0 * r), (x - 2.2, 0, z + 3.2 + 7.0 * r), .95, BONE, r2=.35)
        for sd in (-1, 1):
            m.bar((x, sd * 5.6 * r, z + 4.0), (x - 1.8, sd * (5.6 * r + 1.8), z + 6.2), .6, BONE, r2=.3)
    # neck and the family head
    h = {"_c0": (9.6, 0, 19.4), "_c": (7.8, 0, 21.4), "_a": (13.4, 0, 15.4), "_r": (13.0, 0, 11.4), "_s1": (12.0, 0, 16.4)}.get(pose, (10.6, 0, 17.4))
    if dead:
        h = (11.4 + dead * .8, 0, (14.0, 7.4, 3.4)[dead - 1])
    m.bar((4.6, 0, 14 - sink), (h[0] - 1, 0, h[2] - .4), 2.6, FLESH, r2=2.0)
    if pose in ("_c0", "_c"):                                  # the throat fills
        q = .55 if pose == "_c0" else .8
        m.dot(4.6 + (h[0] - 4.6) * q + 1.0, 0, 14 + (h[2] - 14) * q - .6, "st_acid" if pose == "_c0" else ACID, 2.2)
    plate(m, (6.4, 0, 15.6 - sink), (4.0, 4.0, 3.6), (.2, 0, 1), .1)
    crest(m, h, 1.15, 7.5, 3.4 if pose != "_r" and not dead else 4.6, 2.5)
    jaws(m, (h[0] + 2.6, 0, h[2] - .8), 3.8, {"_a": 1.8, "_c": 1.0, "_r": 1.2, "_s1": 1.4}.get(pose, .9 if dead else .2), 1.5)
    if pose == "_a":
        m.dot(h[0] + 3.6, 0, h[2] - 2.0, ACID, 1.7)
        m.bar((h[0] + 3, 0, h[2] - 2), (h[0] + 10, 0, h[2] - .4), .8, ACID, r2=1.5)
    return groom(m, 5)


def officer(pose):
    cut = pose in ("_s0", "_s", "_s2")
    call = pose in ("_a", "_k1")
    m = model(84 if cut else 64, 72, 60)
    z = 24.0
    two_legs(m, 16.4, pose, 2.9, 2.0, 1.3 if cut else .6, 3.0, 3.2, 1.2 if cut or pose == "_k0" else 0)
    rings(m, (-.3, 0, 18), (2.6, 3.0, 4.0), 0)
    torso(m, z, 1.18, 4.5)
    m.ellipsoid((4.9, 0, z - .4), (1.1, 1.7, 2.0), RED)
    # wing cases: a cloak of shell in rows shut down its back, or open with the red under them
    wings = {"_k0": ((-6.4, 13.0, 27.0), (-8.0, 9.0, 8.0)), "_a": ((-6.0, 21.0, 40.0), (-7.0, 15.5, 12.0)), "_k1": ((-3.0, 18.5, 48.0), (-10.0, 21.0, 21.0))}.get(pose)
    for sd in (-1, 1):
        root = np.array((-3.4, sd * 3.2, 28.5))
        sway = swing(pose, 0.0 if sd > 0 else 0.5)
        el, out = [np.array((p[0], p[1] * sd, p[2])) for p in (wings or ((0, 0, 0), (-9.0 - sway, 5.6, 4.0)))]
        b = el if wings else out
        if wings:                                              # the hide between the bones
            for i, t in enumerate(np.linspace(0, 1, 26)):
                e = el + (out - el) * t + np.array((-1.5, 0, 0)) * math.sin(t * math.pi)
                m.bar(root, e, .6, "war_red2" if i % 5 or not call else RED)
        ax, span = unit(b - root), np.linalg.norm(b - root)
        for i in range(5):
            t = (i + .3) / 5
            c = root + (b - root) * t
            wide = 3.4 + 2.2 * math.sin(math.pi * min(t + .15, 1))
            if wings:
                plate(m, tuple(c + np.array((-.6, 0, .6))), (3.0, span / 5 * .95, wide * .85), (-.75, 0, .6), -.05, thick=.36)
            else:
                plate(m, tuple(c), (2.8, wide * .92, span / 5 + .8), (-1, sd * .35, .25), .0, thick=.36)
            if i < 4:
                q = c + np.array((-2.2, 0, 1.5))
                m.bar(q, q + np.array((-1.8, sd * .6, 2.6)), .7, BONE, r2=.3)
        m.bar(b, b + ax * 3.2, 1.0, BONE, r2=.35)
    m.bar((1.2, 0, 28), (3.4, 0, 31.4), 2.0, FLESH)
    crest(m, (4.6, 0, 33.0 - (1.6 if pose == "_k0" else 0)), 1.3, 11, 5.6, 2.6, 4, rows=4)
    jaws(m, (7.6, 0, 31.4), 3.8, 1.2 if call or cut else .2, 1.6)
    # the glaive, clear of the body
    sh = (.2, -6.6, 25.6)
    if cut:
        g, a, b, side, e = {
            "_s0": ((-3.0, -12.4, 23.4), (4.0, -5.6, 20.0), (-14.0, -23.0, 27.6), (1, -1, 0), (-1.4, -11.8, 25.4)),
            "_s": ((9.4, -9.4, 19.0), (-1.0, -13.0, 21.0), (25.0, -2.6, 15.0), (1, -2, 0), (4.4, -11.6, 21.4)),
            "_s2": ((8.4, 1.4, 18.6), (3.4, -9.6, 20.0), (13.4, 17.4, 15.0), (2, -1, 0), (6.4, -6.4, 20.4))}[pose]
        limb(m, sh, e, g, 1.6, False)
        glaive(m, a, b, side)
    else:
        gx, gy, up = 3.0, -17.5, 1.6 if pose[:2] == "_w" else 0
        limb(m, sh, (4.4, -11.4, 21.4), (gx, gy, 20.4), 1.6, False)
        glaive(m, (gx, gy, 1 + up), (gx, gy, 34 + up), (0, -1, 0))
    s = (.2, 6.6, 25.6)
    if call:
        limb(m, s, (4.4, 11.4, 27.4), (8.8, 11, 34), 1.6, True, (.5, 0, 1.2))
    elif cut:
        limb(m, s, (-1.6, 10.8, 21), (2.0, 13.4, 17.6), 1.6, True, (.8, .4, -.4), blade=3)
    else:
        d = swing(pose, 0.5) * 1.6
        limb(m, s, (1.6 + d * .5, 10.4, 20), (6.4 + d, 9.4, 17), 1.6, True, blade=3)
    return groom(m, 15)


def broodling(pose):
    leap, low = pose == "_a", pose in ("_c", "_b0")
    m = model(30, 22, 20)
    up = 5 if leap else -1.4 if low else 0
    for sd in (-1, 1):
        dx, dz = stride(pose, 0.0 if sd > 0 else 0.45)
        dx, dz = dx * 2.4, dz * 1.8
        if leap:
            m.bar((-2, sd * 1.6, 5 + up), (-6, sd * 2.6, 4 + up), .9, FLESH)
            m.bar((-6, sd * 2.6, 4 + up), (-10, sd * 2.6, 5.5 + up), .6, SHELL, r2=.35)
        else:
            m.bar((-2, sd * 1.6, 5 + up), (.6 + dx * .4, sd * 3.6, 7.0 + up * .5), .95, FLESH)
            m.bar((.6 + dx * .4, sd * 3.6, 7 + up * .5), (-4.4 + dx * .8, sd * 4, 3.6 + dz + up * .4), .75, SHELL)
            m.bar((-4.4 + dx * .8, sd * 4, 3.6 + dz + up * .4), (-1.6 + dx, sd * 4, .5 + dz), .5, BONE)
        dx, dz = stride(pose, 0.5 if sd > 0 else 0.95)
        dx, dz = dx * 2.2, dz * 1.8
        a, e, h = (3, sd * 1.8, 5.4 + up), (4.6 + dx * .4, sd * 3.8, 7.6 + up), (9.0 + dx, sd * 2.4, (5 + up) if leap else .6 + dz)
        if pose == "_b1":
            h = (10.4, sd * 1.4, 5.0)
        m.bar(a, e, .7, FLESH)
        m.bar(e, h, .8, BONE, r2=.3)
    m.bar((-4, 0, 5 + up), (3.4, 0, 6 + up), 1.9, FLESH, r2=2.1)
    for i in range(3):
        plate(m, (-3 + i * 2.6, 0, 5.6 + up), (2.1, 2.5, 2.5), (-.4, 0, 1), 0)
        m.bar((-3.4 + i * 2.6, 0, 7.8 + up), (-4.6 + i * 2.6, 0, 9.8 + up), .5, BONE, r2=.3)
    m.bar((-5, 0, 5 + up), (-9.5, swing(pose) * 1.6, 7.5 + up), 1.0, SHELL, r2=.4)
    f = {"_b0": -.8, "_b1": 2.2}.get(pose, 0)
    crest(m, (5.8 + f, 0, 7.4 + up - (1.4 if f > 0 else 0)), .72, 6, 2.6, 2.5, 2)
    jaws(m, (7.4 + f, 0, 6.6 + up - (1.4 if f > 0 else 0)), 2, .9 if leap or pose == "_b0" else .1, .9)
    return groom(m, 3)


def thorn(pose):
    aim = pose in ("_f0", "_a", "_f2")
    stab = pose in ("_b0", "_b1")
    lo = 3.4 if aim else 0.0
    m = model(80 if aim or stab else 64, 34, 46)
    if aim:                                                    # down on its right knee, the left foot ahead
        leg(m, (-.8, 2.2, 14 - lo), (5.8, 3.2, 9.6), (1.0, 3.4, 5.0), (4.2, 3.6, .8), 1, r=1.35)
        leg(m, (-.8, 2.2, 14 - lo), (.6, 3.2, 2.6), (-6.4, 3.4, 2.6), (-8.4, 3.6, .9), -1, r=1.35)
    else:
        two_legs(m, 14, pose, 2.2, 1.35, 1.6, far=2.8)
    rings(m, (-.4, 0, 15.4 - lo), (2.1, 2.3, 3.4), 0)
    z = 19.4 - lo
    torso(m, z, .82, 3.6)
    for i in range(7):                                         # a ragged mantle of hide down its back
        y = -4.4 + i * 1.45
        m.bar((-2.6, y * .8, z + 2.6), (-5.6 - .3 * (i % 3) - swing(pose, i * .1) * .8, y * 1.15, 7.5 - lo + 2.2 * (i % 3)), 1.0, "red_dark" if i % 2 else "war_red2", r2=.5)
    m.bar((1, 0, z + 2), (3.4, 0, z + 5.2), 1.4, FLESH)
    crest(m, (4.6, 0, z + 6.2), .95, 10, 2.0, 2.1, 1)
    m.dot(7.6, -1.0, z + 6.0, RED, 1.25)                       # one great eye to aim with
    # the gun, as long as it is tall; carried muzzle up when it walks
    y = -2.8 if aim or stab else -3.4
    ox, oz, tip = {"_f0": (0, z + .2, 0), "_a": (-.8, z + .3, .03), "_f2": (-2.8, z + .6, .14), "_b0": (-5.0, z - 3.6, -.1), "_b1": (6.0, z - 3.0, -.05)}.get(pose, (3.4, z - 4.4, 1.12))
    ct, st = math.cos(tip), math.sin(tip)

    def q(x, dz=0.0, dy=0.0):
        return (ox + x * ct - dz * st, y + dy, oz + x * st + dz * ct)
    m.bar(q(-3, -.8), q(7), 1.5, SHELL, r2=1.25)
    m.bar(q(-2, .7), q(6, 1.3), .7, EDGE)
    m.bar(q(7), q(26, .2), 1.15, SHELL, r2=.8)
    m.bar(q(25, .2), q(31, .3), .9, BONE, r2=.4)
    for x in (8.5, 24.5):
        m.bar(q(x - .4, .1), q(x + .4, .1), 1.6, EDGE)
    m.bar(q(8, 1), q(24, .9), .4, EDGE)
    m.ellipsoid(q(2.6, -2), (1.8, 1.2, 1.5), RED2)
    m.bar(q(9, 1.6), q(13, 1.8), .8, SHELL)
    m.dot(*q(13.4, 1.8), RED, .7)
    a, b = q(4, -1.0, -.4), q(12 if aim or stab else 9, -.9, .6)
    limb(m, (.2, -4, z + 1.2), (-.6 if not stab else -2.0, -6.4, z - 2.4), a, 1.05, False)
    limb(m, (.4, 4, z + 1.2), (5.4, 4.8, z - 2.4), b, 1.05, False)
    if aim:                                                    # two thorns to rest it on
        for sd in (-1, 1):
            m.bar(q(20), (22, y + 3 * sd, .6), .5, BONE)
    else:                                                      # folded along the barrel
        for sd in (-1, 1):
            m.bar(q(20, -.8, sd * .8), q(11, -1.2, sd * 1.4), .45, BONE)
    if pose == "_a":
        m.dot(*q(31.6, .3), RED, 1.8)
        m.bar(q(31, .3), q(38, .3), 1.0, RED, r2=.3)
    return groom(m, 8)


PODS = ((-10.5, 7.8, 18.0), (-4.0, 7.8, 18.0), (2.5, 7.8, 18.0))     # brood.gd PODS holds the same, and the other side


def carrier(pose):
    """A walking nest. Its pods are models of their own, so each can open."""
    dead = FALL.index(pose) + 1 if pose in FALL else 0
    squat = {"_h0": 1.4, "_a": 2.8}.get(pose, 0) + (0, 2.4, 6.2, 8.4)[dead]
    rear = {"_m0": 5.0, "_m1": -2.0}.get(pose, 0)
    m = model(76, 60, 52)
    for i, x in enumerate((9, 0, -9)):
        for sd in (-1, 1):
            dx, dz = stride(pose, 0.0 if (i + (sd > 0)) % 2 else 0.5)
            dx, dz = dx * 3.0, dz * 3.0
            j = (1.2 if (i + (sd > 0)) % 2 else -1.2) if pose[:2] != "_w" else 0
            out = 1.0 + .05 * dead
            lift = rear * (.5 + x / 18.0)
            hip = (x, sd * 5, 12 - squat + lift)
            kn = (x * 1.15 + j + dx * .5, sd * 14 * out, 16.5 + dz * .6 - squat * .9 + lift)
            ft = (x * 1.35 + j * 2 + dx, sd * 17.5 * out, .8 + dz)
            if i == 0 and pose == "_m0":                       # its forelegs off the floor
                kn, ft = (15.0, sd * 12.0, 24.0), (22.0, sd * 11.0, 17.0)
            if i == 0 and pose == "_m1":
                kn, ft = (17.0, sd * 11.0, 13.0), (23.0, sd * 8.0, .8)
            m.bar(hip, kn, 2.5, FLESH, r2=1.9)
            m.bar(kn, ft, 1.9, SHELL, r2=.9)
            m.bar([a * .78 + b * .22 for a, b in zip(ft, kn)], ft, 1.2, BONE, r2=.5)
            plate(m, ((x + kn[0]) / 2, sd * 9.6, (hip[2] + kn[2]) / 2 + .8), (3.6, 4.4, 3.2), (0, sd * .4, 1), 0.)
            m.dot(*kn, EDGE, 2.0)
            m.bar(kn, (kn[0], kn[1] + sd * 1.4, kn[2] + 4.2), 1.1, BONE, r2=.4)

    def b(x):                                                  # how high the back rides at x
        return -squat + rear * (.5 + x / 18.0)
    m.bar((-13, 0, 14 + b(-13)), (11, 0, 14.5 + b(11)), 6.2, FLESH, r2=5.4)
    for x in (-13, -8, -3, 2, 7):                              # a high ridge of shell, the pods under it
        r = 1 - ((x + 2) / 22.) ** 2
        z = 17.5 + b(x)
        plate(m, (x + 1, 0, z), (4.2, 7.4 * r, 10.2 * r), (-.25, 0, 1), .3, thick=.34)
        m.bar((x, 0, z + 9.6 * r), (x - 3.0, 0, z + 9.6 * r + 5), 1.4, BONE, r2=.4)
        for sd in (-1, 1):
            m.bar((x, sd * 5.6 * r, z + 6.5), (x - 2, sd * 8.2 * r, z + 9.9), .9, BONE, r2=.35)
    for x, y, z in PODS:                                       # the sockets they sit in
        for sd in (-1, 1):
            m.ellipsoid((x, sd * (y - 1.6), z + b(x)), (3.4, 2.4, 4.2), "red_dark")
    n = b(13) - (1.6 if squat else 0)
    m.bar((10, 0, 15 + b(10)), (15.4, 0, 14.4 + n), 4.0, FLESH, r2=2.8)
    plate(m, (13, 0, 16 + n), (5.2, 5.6, 5.0), (.2, 0, 1), .1, rim2=BONE)
    crest(m, (17.6, 0, 14.8 + n), 1.6, 5.6, 3.0, 2.6, 4)
    jaws(m, (21.0, 0, max(6.0, 12.8 + n)), 5.0, 1.4 if pose in ("_a", "_m0", "_m1") else .3, 2.4)
    return groom(m, 17)


def pod(state):
    """One pod on the carrier's side, opening towards +y: shut and lit, opening
    ("_o"), burst ("_b"). Its middle is at the model's own, 6 up."""
    m = model(16, 16, 14)
    c = (0, -2.0, 6.0)
    m.ellipsoid(c, (3.2, 3.2, 4.0), RED2 if state == "" else "red_dark")
    if state == "":
        m.ellipsoid((0, -1.1, 6), (2.2, 2.6, 2.8), "red2")
        m.dot(0, .6, 6.4, RED, 1.1)
    if state == "_o":
        m.ellipsoid((0, -1.0, 6), (2.0, 2.2, 2.6), RED)
    for a in range(4):
        t = a * math.tau / 4 + .4
        o = {"": .9, "_o": 1.9, "_b": 2.1}[state]
        y = {"": 3.0, "_o": 3.6, "_b": 1.0}[state]
        m.bar((math.cos(t) * 2.8, c[1], 6 + math.sin(t) * 3.4), (math.cos(t) * 2.8 * o, c[1] + y, 6 + math.sin(t) * 3.4 * o - (1.4 if state == "_b" else 0)), .75, SHELL if state else EDGE, r2=.4)
    return m


# --------------------------------------------- people of the brood, who don't fight


def worker(pose):
    """Four arms, a blunt low crest, no spines; carries things."""
    load = pose[:2] == "_c"
    walk = "_" + pose[2:] if load and len(pose) > 2 else pose if pose[:2] == "_w" else ""
    cower = {"_p0": 1.0, "_p1": 1.6}.get(pose, 0)
    m = model(44, 36, 38)
    lo = cower * 2.6
    two_legs(m, 11.0, walk, 2.9, 1.9, .8 if load or cower else 0, low=lo)
    rings(m, (-.4, 0, 12.6 - lo), (3.0, 3.4, 3.4), 0)
    z = 16.8 - lo * 1.2
    torso(m, z, 1.0, 4.6, spines=0, lit=False, x=cower * .8)
    h = (4.4 + cower * 1.4, 0, z + 5.6 - cower * 1.8)
    m.bar((1.0 + cower * .6, 0, z + 2.2), (h[0] - 1.4, 0, h[2] - .8), 1.7, FLESH)
    crest(m, h, .95, 4.6, .6, 2.9, 2)
    for sd in (-1, 1):
        d = swing(walk, 0.5 if sd > 0 else 0.0) * 2.0
        a, a2 = (.4, sd * 5.2, z + 1.6), (.8, sd * 4.4, z - 2.2)
        if cower:                                              # arms over its head
            limb(m, a, (5.0, sd * 8.0, z + 4.4), (h[0] + .6, sd * 2.6, h[2] + 4.2), 1.25, True, (.4, -sd * .8, -.2))
            limb(m, a2, (5.4, sd * 6.0, z - 2.0), (h[0] + 3.4, sd * 1.4, h[2] - 1.6), .95, True, (-.2, -sd * .8, .4))
        elif load:
            limb(m, a, (2.4, sd * 7.6, z + 5.2), (3.4, sd * 6.0, z + 10.6), 1.25, False)
            limb(m, a2, (4.6 + d * .3, sd * 7.4, z - 3.8), (8.4 + d, sd * 4.6, z - 3.2), .95, True, (1, 0, .2))
        else:
            limb(m, a, (1.0 + d * .5, sd * 7.8, z - 3.2), (4.6 + d, sd * 7.2, z - 7.2), 1.25, True, (.4, 0, -1))
            limb(m, a2, (4.6, sd * 5.6, z - 4.8), (7.2, sd * 1.6, z - 3.4), .95, True, (.8, -sd * .3, .2))
    if load:                                                   # a rib-bound load over its head
        rg = np.random.default_rng(4)
        for i in range(16):
            m.ellipsoid((1.4 + rg.uniform(-5, 5), rg.uniform(-4.6, 4.6), 30.6 + rg.uniform(0, 2.4)), rg.uniform(1.6, 2.6, 3), ("rock2", "rock3", "rust2", "rock1")[i % 4])
        plate(m, (1.4, 0, 31.4), (8.2, 7.2, 5.0), (0, 0, -1), .25)
        for sd in (-1, 1):
            m.bar((-5, sd * 5.4, 30), (8, sd * 5.4, 30), .7, BONE)
    m.bar((-1, -5.2, z - 4.6), (3.6, -3.6, z - 5.4), .9, "bark2")      # a tool on its hip
    m.bar((-1, -6.4, z - 4.8), (-1.6, -6.8, max(1.4, z - 10.8)), .7, BONE, r2=.4)
    return groom(m, 11)


def tender(pose):
    """Looks after the young: long, soft-robed, a lit pod carried at the belly."""
    up = pose == "_a"
    m = model(40, 36, 46)
    dx = swing(pose)
    for a in range(26):                                        # a skirt of hide strips to the floor
        t = a * math.tau / 26
        r = 6.2 + .7 * (a % 2) + .8 * dx * math.cos(t * 1.0)
        m.bar((math.cos(t) * 2.6, math.sin(t) * 2.8, 17), (math.cos(t) * r - .6 + dx * .7 * math.sin(t * 2), math.sin(t) * (r + .5 * swing(pose, .25)), .9 + (a % 3) * .7), 1.0, ("war_red2", "red_dark", "red2")[a % 3], r2=.7)
    m.cylinder((0, 0, 9), 4.0, 16, "z", "red_dark")
    torso(m, 20.6, .92, 3.8, spines=1, lit=False)
    m.bar((.8, 0, 23.4), (3.2, 0, 27), 1.3, FLESH)
    crest(m, (4.4, 0, 28 + (.8 if up else 0)), .95, 7.5, 5.4, 2.0, 3)
    jaws(m, (6.8, 0, 27.2), 2.4, 1.2 if up else 0, 1.0)
    c = (9.0, 0, 34.0) if up else (7.0, 0, 17.2 + .4 * swing(pose, .2))
    m.ellipsoid(c, (2.8, 2.8, 3.6), RED2)
    m.ellipsoid((c[0] + .7, 0, c[2]), (2.4, 2.3, 2.6), RED)
    m.dot(c[0] + 1.6, 0, c[2], "red_dark", 1.3)
    for a in range(4):
        t = a * math.pi / 2 + .5
        m.bar((c[0] + math.cos(t) * 1.8, math.sin(t) * 1.8, c[2] - 3.4), (c[0] + math.cos(t) * 3.0, math.sin(t) * 3.0, c[2] + 1.0), .5, SHELL, r2=.3)
    for sd in (-1, 1):
        limb(m, (.2, sd * 4.4, 21.6), (4.4, sd * 8.4, 26.0) if up else (3.0, sd * 7.4, 17.6), (c[0] - .4, sd * 3.2, c[2] - 2), 1.0, True, (.6, -sd * .5, .3))
        limb(m, (.2, sd * 3.6, 18.4), (2.0, sd * 6.0, 13.4), (6.2, sd * 4.4, 11.8), .75, True, (.6, 0, -.4))
    return groom(m, 19)


def trader(pose):
    """Deals with outsiders: a frame of goods on its back, a lamp on a staff.
    What it does about
    a customer is played by mother_deck.gd (TRADER)."""
    show = pose == "_a"
    bow = {"_n": 2.6, "_t0": 1.2, "_t1": 1.2}.get(pose, 0)      # how far the head is down
    m = model(48, 44, 46)
    two_legs(m, 12, pose, 2.7, 1.8, .6)
    rings(m, (-.4, 0, 13.6), (3.4, 3.8, 3.6), 0)
    torso(m, 18, 1.0, 4.4, spines=0, lit=False)
    for i in range(9):                                         # a shawl over the shoulders
        t = (i - 4) / 4
        m.bar((1.8 - abs(t) * 1.5, t * 4.6, 21.4), (4.0 - abs(t) * 3.4, t * 7.6, 13.6 + (i % 2) * 1.6), 1.1, "ter_path" if i % 3 else "war_red2", r2=.7)
    m.bar((1.2, 0, 20.6), (3.2 + bow * .5, 0, 23.6 - bow), 1.6, FLESH)
    crest(m, (4.6 + bow * .5, 0, 24.6 - bow), 1.0, 7, 1.6 + bow * .7, 2.5, 3)
    for sd in (-1, 1):                                         # brass in its crest
        ring(m, (-1.0 + bow * .5, sd * 2.7, 25.6 - bow * .8), 1.1, "x", .7, "brass")
        m.dot(-1.0 + bow * .5, sd * 3.2, 24.0 - bow * .8, "gold", .7)
    for sd in (-1, 1):
        m.bar((-5.4, sd * 5.0, 7), (-6.6, sd * 5.4, 31), .8, BONE)
    for z in (9, 17, 25, 30):
        m.bar((-6, -5.4, z), (-6, 5.4, z), .7, BONE)
    for y, z, r, mt in ((-3, 12, 2.4, "gunmetal"), (2.6, 12.4, 2.7, "bark2"), (-2.6, 20.4, 2.5, "gold2"), (3.2, 20.6, 2.2, "gunmetal"), (0, 27, 2.4, "red_dark")):
        m.bar((-9.4, y, z), (-5.6, y, z), r, mt)
        ring(m, (-8, y, z), r + .25, "x", .7, "bark2")
    for y, c in ((-6.4, RED), (6.4, "neon_cyan")):
        m.bar((-6, y, 24), (-6, y, 19), .35, "ter_path")
        m.dot(-6, y, 18, c, 1.3)
    gx, gy, up = 7.5, -9.5, {"_u": 9.0, "_k1": 2.4}.get(pose, 1.2 if pose[:2] == "_w" else 0)
    limb(m, (.2, -5, 19.4), (3.6, -8.4, 16 + (up * .4 if up > 2 else 0)), (gx, gy, 17 + up), 1.2, False)
    m.bar((gx, gy, .8 + up), (gx, gy, 30 + up), .75, "bark")
    m.bar((gx, gy, 30 + up), (gx + 3.6, gy, 32 + up), .6, BONE)
    m.bar((gx + 3.6, gy, 32 + up), (gx + 3.6, gy, 29 + up), .3, "brass")
    m.ellipsoid((gx + 3.6, gy, 27 + up), (1.7, 1.7, 2.2), RED)
    if show:
        limb(m, (.4, 5, 19.4), (5, 8, 17.6), (10, 6.4, 19.6), 1.2, True, (.9, 0, .4))
        m.ellipsoid((12.4, 6.4, 22), (1.6, 1.6, 2.0), "neon_cyan")
    elif pose == "_u":                                         # both arms up
        limb(m, (.4, 5, 19.4), (2.6, 9.4, 22.4), (4.6, 10.4, 29), 1.2, True, (.3, .2, 1))
    elif pose == "_g":                                         # that one there
        limb(m, (.4, 5, 19.4), (5.4, 7.2, 19.2), (12, 7.0, 20.4), 1.2, False)
        m.bar((12, 7.0, 20.4), (15.4, 7.0, 20.8), .6, BONE, r2=.3)
    elif pose == "_h":                                         # nothing to be done: an empty claw out to the side
        limb(m, (.4, 5, 20.4), (2.4, 9.6, 17), (6.4, 13, 19.4), 1.2, True, (.4, .8, .5))
    elif pose in ("_k0", "_k1"):                               # claws rapped on the staff
        limb(m, (.4, 5, 19.4), (6.4, 5.4, 16.4), (7.6, -5.4 if pose == "_k1" else -1.6, 20), 1.2, True, (.2, -1, .2))
    elif pose in ("_t0", "_t1"):                               # turning over a jar off the frame
        t = 1.0 if pose == "_t1" else 0
        limb(m, (.4, 5, 19.4), (4.4, 7.8, 14.4), (9, 3.4, 15.6 + t), 1.2, True, (.6, -.5, .5))
        m.bar((10.6, 2.2 - t * .5, 17.4 + t), (10.6, 2.8 + t * .5, 19.4 + t), 1.5, "gold2")
        m.dot(10.6, 2.9 + t * .5, 20.8 + t, "neon_cyan", .9)
    else:
        d = swing(pose, 0.5) * 1.6
        limb(m, (.4, 5, 19.4), (2 + d * .4, 8, 14.6), (6.4 + d, 5.4, 14), 1.2, True)
    return groom(m, 23)


# -------------------------------------------------------------------- leaders


def war_blade(m, g, ax, side):
    """Sketh's sword of bone from its grip g along ax, its edge towards side."""
    g, ax = np.asarray(g, float), unit(ax)
    m.bar(g - ax * 8, g + ax * 4, 1.1, "bark2")
    m.dot(*(g - ax * 8.6), BONE, 1.7)
    al, ac, n = local(m, g + ax * 4, ax, side)
    t = al / 18.5
    bow = 1.4 * np.sin(np.clip(t, 0, 1) * math.pi)
    back, edge = -3.2 + 3.4 * t ** 2 + bow * .4, 3.6 + bow - 3.0 * t ** 3
    on = (np.abs(n) < 1.0) & (t > 0) & (t < 1) & (ac > back) & (ac < edge)
    m.fill(on, BONE)
    m.fill(on & (ac > edge - 1.2), TIP)
    m.fill(on & (ac < back + 1.6), EDGE)
    side = unit(np.asarray(side, float) - ax * float(np.dot(side, ax)))
    c = g + ax * 3
    m.bar(c - side * 5.4, c + side * 5.4, 1.3, SHELL)
    for q in (-1, 1):
        m.bar(c + side * 5.4 * q, c + side * 7.0 * q + ax * 2.4, .9, BONE, r2=.35)


def sketh(pose):
    """The soldier's shape grown old and huge: the longest crest of any, its
    side crests scarred and one snapped off, shoulders in rows, skulls on a cord."""
    kneel = pose == "_k"
    cut = pose in ("_s0", "_s", "_s2")
    lo = 9.0 if kneel else 1.6 if cut else 0.0
    m = model(98 if cut else 82, 84, 68)
    if kneel:
        leg(m, (-.4, 4.6, 19 - lo), (8.0, 6.0, 13.6), (2.4, 6.0, 7.0), (6.4, 6.4, .8), 1, r=3.3, toe=4.4)
        leg(m, (-.4, 4.6, 19 - lo), (3.4, 6.0, 3.2), (-8.0, 6.0, 3.0), (-11.0, 6.4, .9), -1, r=3.3, toe=4.0)
    else:
        two_legs(m, 19, pose, 4.6, 3.3, 2.4 if cut else 1.4, 4.4, 4.0, lo)
        for sd in (-1, 1):
            dx, up = stride(pose, 0.0 if sd > 0 else 0.5)
            plate(m, (2.6 + dx * 1.8, sd * 5.8, 15.5 - lo * .7 + up), (4.4, 3.8, 5.2), (.7, sd * .6, .2), 0., rim=BONE)
    rings(m, (-.3, 0, 21 - lo), (4.8, 5.6, 5.0), 0)
    z = 28.4 - lo
    torso(m, z, 1.78, 4.6, spines=3)
    m.ellipsoid((6.6, 0, z - .8), (1.6, 2.2, 2.8), RED if not kneel else RED2)
    for sd in (-1, 1):                                         # shoulders in four rows, each spined
        for i in range(4):
            plate(m, (-.8, sd * (10.4 + i * 2.0), z + 6.2 - i * 3.0), (6.2 - i * .5, 4.6, 4.8), (0, sd * .75, .7), -.05, rim=BONE if i == 0 else EDGE)
        for q, far in ((-3, 5), (0, 8), (3, 5)):
            m.bar((q, sd * 13.4, z + 8.6), (q * 1.7 - 1, sd * (14.6 + far * .55), z + 8.6 + far), 1.4, BONE, r2=.4)
    for i in range(15):                                        # a cloak of old hide, torn at the hem
        y = -10.5 + i * 1.5
        back = -12.0 - 1.6 * math.cos(y * .28) - (3.0 if kneel else 0) - swing(pose, i * .06) * 1.4
        m.bar((-6.2, y * .86, z + 5.6), (back, y * 1.15, 1.6 + 2.6 * ((i * 5) % 3) * (0 if kneel else 1) + (1.0 if not kneel else 0)), 1.3, ("war_red2", "red_dark", "red2")[i % 3], r2=1.0)
    for y in (-5.4, -1.8, 1.8, 5.4):                           # skulls of what it beat
        s = z - 7.2 + abs(y) * .35
        m.dot(6.6 - abs(y) * .2, y, s, BONE, 1.7)
        for d in (-.6, .6):
            m.dot(8.2 - abs(y) * .2, y + d, s + .2, "dark", .55)
    # the head; beaten, it is bowed
    h = (7.4, 0, z + 11.6) if not kneel else (10.4, 0, z + 8.6)
    m.bar((1.8, 0, z + 6.6), (h[0] - 1.8, 0, h[2] - 1.4), 3.2, FLESH)
    crest(m, h, 1.95, 10.5, 6.0 if not kneel else 8.4, 2.6, 4, rows=5)
    for sd in (-1, 1):                                         # side crests, the right one snapped off short
        e = (h[0] - 16.9, 11.5, h[2] + 10.0) if sd > 0 else (h[0] - 9.4, -7.6, h[2] + 5.0)
        m.bar((h[0] - 2.4, sd * 3.6, h[2] + 2), e, 2.3, SHELL, r2=1.2 if sd > 0 else 1.9)
        m.bar((h[0] - 1.4, sd * 4.6, h[2] + 2), (e[0], e[1] + sd * .9, e[2]), .7, EDGE, r2=.4)
        if sd > 0:
            m.bar(e, (e[0] - 3.4, e[1] + 1.2, e[2] + 3.4), 1.2, BONE, r2=.4)
    jaws(m, (h[0] + 5.0, 0, h[2] - 2.6), 5.6, 1.5 if pose in ("_a", "_s") else .5, 2.6)
    for sd in (-1, 1):
        m.bar((h[0] + 4.0, sd * 2.6, h[2] - 3.4), (h[0] + 6.2, sd * 3.4, h[2] - 9.2), 1.1, BONE, r2=.4)
    # left arm: pointing the brood on, or a fist on the knee
    a = (.4, 11.6, z + 3.1)
    if pose == "_a":
        limb(m, a, (9, 17, z + 1.6), (19, 14.6, z + 5.6), 2.6, True, (1.7, 0, .2), blade=5)
    elif kneel:
        limb(m, a, (5.0, 15.6, z - 3.6), (10.4, 8.6, z - 4.0), 2.6, True, (.8, -.4, -.9), blade=5)
    else:
        d = swing(pose, 0.5) * 2.2 - (3.0 if cut else 0)
        limb(m, a, (1.6 + d * .4, 17.6, z - 4.9), (8 + d, 14.4, z - 9.9), 2.6, True, (1.3, 0, -.8), blade=5)
    # right: the war blade, point down; kneeling it is planted and leant on
    a = (.4, -11.6, z + 3.1)
    if cut:
        e, g, ax, side = {
            "_s0": ((-2.0, -18.4, z + 7.0), (-5.4, -19.4, z + 15.0), (-.75, -.1, .65), (1, 0, 1)),
            "_s": ((6.4, -16.4, z - .6), (12.6, -11.0, z - 5.4), (.84, .46, -.3), (0, 1, .3)),
            "_s2": ((8.4, -11.4, z - 5.0), (13.4, -2.4, z - 11.0), (.62, .72, -.3), (-1, 1, .3))}[pose]
        limb(m, a, e, g, 2.6, False, blade=5)
        war_blade(m, g, ax, side)
    else:
        gx, gy, gz = (12.0, -13.0, 24.0) if kneel else (7.0 + swing(pose) * 1.2, -20.0, 23.0 + (1.0 if pose[:2] == "_w" else 0))
        limb(m, a, (3.4, -18, z - 3.8), (gx, gy, gz + (2.0 if kneel else 0)), 2.6, False, blade=5)
        war_blade(m, (gx, gy, gz), (0, 0, -1), (1, 0, 0))
    return groom(m, 25)


def voice(pose):
    """The Voice: thin and tall under a fan of crests."""
    speak = pose == "_a"
    m = model(50, 60, 66)
    dx = swing(pose)
    for a in range(30):                                        # a long train of narrow plates
        t = a * math.tau / 30
        r = 6.0 + 1.8 * (math.cos(t) < -.1) * -math.cos(t) * 2.4 + dx * .8 * math.cos(t)
        m.bar((math.cos(t) * 2.4, math.sin(t) * 2.6, 24), (math.cos(t) * r - .5, math.sin(t) * (7.2 + swing(pose, .25) * .5), .9), 1.05, SHELL if a % 3 else "red2", r2=.95)
    m.cylinder((0, 0, 12), 3.6, 23, "z", "red_dark")
    for i in range(4):
        ring(m, (0, 0, 22.5 - i * 5.2), 3.6 + i * 1.05, "z", .8, EDGE)
    torso(m, 29, 1.0, 3.9, spines=3, lit=False)
    m.bar((.8, 0, 32), (3.0, 0, 40), 1.7, FLESH, r2=1.4)
    for i in range(4):                                         # the throat it speaks with
        m.bar((2.8 + i * .32, -1.1, 32.8 + i * 1.8), (2.8 + i * .32, 1.1, 32.8 + i * 1.8), .7, RED if speak else RED2)
    h = (4.4, 0, 42)
    crest(m, h, 1.25, 11, 7.5, 2.1, 4)
    for sd in (-1, 1):                                         # the fan: two more crests a side
        for k, (y, z) in enumerate(((7.0, 12.0), (12.4, 7.6))):
            e = (-8.6 + k * 2, sd * y, h[2] + z)
            m.bar((2.4, sd * 1.6, h[2] + 1), e, 2.4, SHELL, r2=1.5)
            m.bar(e, (e[0] - 1.6, e[1] + sd * .8, e[2] + 3.4), .9, BONE, r2=.35)
            m.bar((2.8, sd * 2.4, h[2] + .6), (e[0], e[1] + sd * .7, e[2] - .4), .5, EDGE, r2=.35)
    jaws(m, (7.6, 0, 40.6), 3.0, 1.0 if speak else 0, 1.3)
    for sd in (-1, 1):
        if speak:
            limb(m, (.2, sd * 4.8, 30.6), (4, sd * 10.4, 27), (10, sd * 13.4, 31.6), 1.05, True, (.8, sd * .5, .7))
            limb(m, (.2, sd * 4, 27), (4.4, sd * 7, 21), (9.4, sd * 7.4, 23.4), .8, True, (1, 0, .4))
        else:
            limb(m, (.2, sd * 4.8, 30.6), (3, sd * 8.4, 24), (7.6, sd * 2.0, 23.6), 1.05, True, (.4, -sd * .6, -.2))
            limb(m, (.2, sd * 4, 27), (2.4, sd * 7, 19.4), (6.6, sd * 3.0, 17), .8, True, (.5, -sd * .4, -.4))
    return groom(m, 27)


# --------------------------------------------------------------------- export

MODELS = {"spitter": spitter, "officer": officer, "broodling": broodling, "thorn": thorn, "carrier": carrier, "worker": worker, "tender": tender,
          "trader": trader, "sketh": sketh, "voice": voice, "pod": pod}
OWN = {"spitter": ("_c0", "_c", "_r", "_s0", "_s1") + FALL, "officer": ("_s0", "_s", "_s2", "_k0", "_k1") + FALL, "broodling": ("_c", "_b0", "_b1") + FALL,
       "thorn": ("_f0", "_f2", "_b0", "_b1") + FALL, "carrier": ("_h0", "_m0", "_m1") + FALL, "worker": ("_c", "_cw0", "_cw1", "_cw2", "_cw3", "_p0", "_p1") + FALL,
       "tender": FALL, "trader": ("_u", "_g", "_h", "_n", "_k0", "_k1", "_t0", "_t1"), "sketh": ("_s0", "_s", "_s2", "_k")}


def poses(n):
    if n == "pod":
        return ("", "_o", "_b")
    return ("",) + (("_a",) if n != "worker" else ()) + WALK + OWN.get(n, ())


def make(n, pose):
    """The spitter and carrier go down where they stand, a broodling on its
    side, anyone else on their back; the last frame's lights go out."""
    k = FALL.index(pose) if pose in FALL else -1
    if k < 0 or n in ("spitter", "carrier"):
        m = MODELS[n](pose)
    elif n == "broodling":
        m = topple(broodling(("_c", "_w1", "_w3")[k]), (30, 75, 112)[k], "x", (0, 0, .5)[k])
    else:
        m = topple(MODELS[n]("_w1"), (-28, -62, -86)[k], "y", (0, 0, 1.2)[k])
    return dead_lights(m) if k == 2 else m


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n in args or MODELS:
        for pose in poses(n):
            m = trim(make(n, pose))
            m.soft = False
            m.extra["true_shade"] = True
            m.export("vx_vh_" + n + pose, blend=slow, preview=slow)
            print(n + pose, m.g.shape)


if __name__ == "__main__":
    main()
