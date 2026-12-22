"""The Great worm, in loose parts the game poses itself (godot/src/art/limbs.gd).

It is never drawn as frames: the game strings `vx_gb_worm_ring_*` along a
curve, hangs four jaws on a head at the front and turns every part any way
it needs. So each part here is drawn once, lying along x (its front at +x),
its back at +z, and its joint at the height PIVOT below.

    ring_a, ring_b   a length of body: lapping shell over a soft pale core.
                     Packed close (STEP) only shell shows; pull them apart
                     and the core comes out between: that is where it hurts.
    ring_x           the same with its shell shot away
    ring_k           the same with domed ends, for a sharp bend
    head             the collar and the gullet, teeth in rings, a hot throat
    jaw, jaw_x       one of four; the four close to a point. jaw_x: broken
    tail             the last length, a fork of bone
    shard_0..3       plates knocked off, spine_0/1 a spine on its own

Style (Angus: the Stiltwalker and the Storm ray are the bar): two or three
deep tones, long lines that run on from part to part, pale bone at the edges
and one glow.

    python3 art/voxel/pipeline/giant_worm.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3

HIDE, HIDE2, RIM, SKIN, GUM = "gb_hide", "gb_hide2", "gb_rim", "gb_skin", "gb_gum"
BONE, GLOW, DIM = "st_tooth", "lamp_amber", "ember"
AX = 30.0                      # height of the body's middle line in ring, head and tail
LINES = (0.0, 0.52, 1.08, 1.66)          # long ribs down the body, either side of the back


def polar(m, ax=AX):
    X, Y, Z = m._grid()
    return X, np.arctan2(Y, Z - ax), np.hypot(Y, Z - ax)


def tube(m, pts, rs, mat, n=22):
    """A smooth taper through the points."""
    pts = np.asarray(pts, float)
    t = np.linspace(0, len(pts) - 1, n)
    q = np.stack([np.interp(t, range(len(pts)), pts[:, k]) for k in range(3)], 1)
    for _ in range(2):
        q[1:-1] = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
    r = np.interp(t, range(len(pts)), rs)
    for i in range(n - 1):
        m.bar(q[i], q[i + 1], r[i], mat, r2=r[i + 1])


def hide(m, on, A, seed):
    """Long streaks of three tones, the same all along the body."""
    n = noise3(m.g.shape, 9, seed)
    w = np.broadcast_to(np.sin(A * 13.0) + (n - 0.5) * 1.7, on.shape)
    m.fill(on, HIDE)
    m.fill(on & (w > 0.35), HIDE2)
    m.fill(on & (w > 1.12), RIM)


def core(m, x0, x1, r, seed):
    """Soft pale skin in folds, hot veins under it."""
    X, A, R = polar(m)
    fold = 0.7 * np.sin(X * 1.9)
    on = (X > x0) & (X < x1) & (R < r + fold)
    m.fill(on, SKIN)
    n = noise3(m.g.shape, 17, seed) + noise3(m.g.shape, 7, seed + 1) * 0.3
    v = np.abs(n - 0.65)
    m.fill(on & (v < 0.034), DIM)
    m.fill(on & (v < 0.014), GLOW)


def spine(m, x, a, r, k, lean=1.0):
    """A bone spine growing out at angle a round the back, swept to the tail."""
    v = np.array((0, math.sin(a), math.cos(a)))
    o = np.array((x, 0, AX)) + v * r
    tube(m, [o - v * 4, o + v * 5 * k + (-3 * lean * k, 0, 0), o + v * 10 * k + (-9 * lean * k, 0, 0), o + v * 12 * k + (-16 * lean * k, 0, 0)],
         [3.6 * k, 3.0 * k, 1.9 * k, 0.5], BONE)
    m.bar(o - v * 3, o + v * 1.2 * k, 4.6 * k, HIDE2, r2=3.6 * k)


def ring(kind):
    m = V.Model(37 if kind != "k" else 56, 64, 72)
    X, A, R = polar(m)
    core(m, -17, 11, 20.5, 3)
    B = np.abs(A)
    back = B < 2.3
    # the shell: tucked in at the front, lifting to a pale lip at the rear
    f = np.clip((9.0 - X) / 19.0, 0, 1)
    top = 21.6 + 4.6 * f ** 1.5 + 0.7 * np.cos(B * 2)
    rear = -10.0 - 2.6 * np.cos(A * 5.5) ** 2 * (B < 1.75)                    # its edge runs to a point on each rib
    for a in LINES:                                                    # the ribs, one long line from part to part
        top = top + 1.5 * np.exp(-((B - a) / 0.075) ** 2)
    on = back & (X < 9) & (X > rear) & (R < top) & (R > top - 4.4)
    hide(m, on, A, 5)
    lip = on & (X < rear + 1.6)
    m.fill(lip & (R > top - 2.6), BONE)
    m.fill(on & (X >= rear + 1.6) & (X < rear + 2.8), RIM)
    m.fill(on & (R < top - 3.4), RIM)
    # broad pale scutes under it
    und = (B >= 2.3) & (X < 9) & (X > -11) & (R < 21.6 + 2.0 * f) & (R > 18)
    m.fill(und, SKIN)
    m.fill(und & (X < -9.4), HIDE2)
    if kind == "a":
        spine(m, -2, 0.0, 24, 1.15)
        for s in (-1, 1):
            spine(m, -3, s * 1.08, 23.5, 0.62)
    elif kind == "b":
        for s in (-1, 1):
            spine(m, -2, s * 0.52, 23.5, 0.62)
            spine(m, -3, s * 1.66, 23, 0.8)
    elif kind == "k":                                                  # at a sharp bend: both ends are domes of shell, no way in
        D = np.sqrt(np.where(X > 0, X, np.minimum(X + 6, 0) * 1.35) ** 2 + R ** 2)
        dome = (D < 23.4) & (D > 19)
        hide(m, dome, A, 5)
        for d in (7.0, 14.5):                                          # two more lips lapping over it
            m.fill(dome & (D > 22) & (np.abs(X - d) < 0.9), BONE)
            m.fill(dome & (D > 22) & (X >= d + 0.9) & (X < d + 2.0), RIM)
    else:                                                              # shot away: jagged stumps round raw flesh
        n = noise3(m.g.shape, 8, 21)
        gone = (B < 1.75 + (n - 0.5) * 0.9) & (R > 20.6 + (n - 0.5) * 1.5)
        m.fill(gone, 0)
        raw = (B < 1.9) & (m.g > 0) & (R > 18.6) & (X < 8) & (X > -13)
        m.fill(raw, GUM)
        q = np.abs(noise3(m.g.shape, 15, 33) + noise3(m.g.shape, 6, 34) * 0.3 - 0.65)
        m.fill(raw & (q < 0.07), DIM)
        m.fill(raw & (q < 0.032), GLOW)
        rng = np.random.default_rng(4)
        for a in (-1.55, -0.95, -0.2, 0.45, 1.1, 1.6):
            v = np.array((0, math.sin(a), math.cos(a)))
            o = np.array((-9 + rng.random() * 13, 0, AX)) + v * 19
            m.bar(o, o + v * (3.5 + rng.random() * 3.5) + (-1.5, 0, 0), 2.6, HIDE2, r2=0.7)
    return m


def head():
    """Collar, lip and gullet. x = 0 is where the body ends, mouth at +x."""
    m = V.Model(46, 60, 60)
    X, A, R = polar(m)
    x = X + 22                                                         # 0 at its back end, 45 at the front
    B = np.abs(A)
    core(m, -23, -12, 20.5, 3)
    t = np.clip(x / 30, 0, 1)
    top = 26.0 + 2.2 * np.sin(t * math.pi) - 1.6 * t
    for a in LINES + (2.25, 2.8):
        top = top + 1.4 * np.exp(-((B - a) / 0.075) ** 2) * (1 - t * 0.4)
    front = 29.0 + 1.6 * np.cos(A * 4 + math.pi)                       # its rim dips where a jaw hinges
    on = (x > 2) & (x < front) & (R < top)
    hide(m, on, A, 5)
    for x0 in (2, 11.5, 20.5):                                         # three lapping collars
        st = on & (x > x0) & (x < x0 + 9.5) & (R > top - 0.1 - 2.0 * np.clip((x - x0) / 9.5, 0, 1))
        m.fill(st, 0)
        m.fill(on & (m.g > 0) & (x > x0) & (x < x0 + 1.3) & (R > top - 2.8), BONE)
    m.fill(on & (x > front - 1.6) & (R > 21), RIM)
    # the mouth, stepping down to a hot throat
    m.fill((x > 26) & (R < 21.5), 0)
    m.fill((x > 20) & (x <= 26) & (R < 21.5), GUM)
    m.fill((x > 20) & (R < 15.5), 0)
    m.fill((x > 13) & (x <= 20) & (R < 15.5), GUM)
    m.fill((x > 13) & (R < 10), 0)
    m.fill((x > 5) & (x <= 13) & (R < 10), DIM)
    m.fill((x > 7) & (R < 8), 0)
    m.fill((x > 5) & (x <= 7) & (R < 8), GLOW)
    folds = (np.sin(A * 26) > 0.55) & (m.g == V.M[GUM])
    m.fill(folds, RIM)
    for n, q0, q1, z0, z1, r in ((20, 21.5, 13.5, 24, 34, 1.5), (14, 15.5, 8.5, 18, 26, 1.3), (9, 10, 5.0, 12, 18, 1.0)):
        for k in range(n):
            a = k * math.tau / n + n
            v = np.array((0, math.cos(a), math.sin(a)))
            o = np.array((-22, 0, AX))
            tube(m, [o + v * (q0 + 0.6) + (z0, 0, 0), o + v * (q0 - 1.5) + ((z0 + z1) / 2 + 1, 0, 0), o + v * q1 + (z1, 0, 0)], [r, r * 0.85, 0.35], BONE, n=9)
    return m


JL = 64.0                      # a jaw from hinge to point
JZ = 4.0                       # the mouth's middle line stands this far above the model's foot


def jaw(broken=False):
    """A quarter of a long closed beak: it opens like a petal. Hinge at x = -32."""
    m = V.Model(74, 42, 36)
    X, Y, Z = m._grid()
    x = X + 33
    t = np.clip(x / JL, 0, 1)
    z = Z - JZ
    ro = 25.5 * np.clip(1 - t ** 2.1, 0, 1) ** 0.72 + 0.6              # the closed beak's outline
    A = np.arctan2(Y, z)
    R = np.hypot(Y, z)
    B = np.abs(A)
    th = 7.0 * (1 - t) ** 0.7 + 1.6
    half = 0.74 - 0.10 * t                                             # a hair of a gap between the four
    ridge = 2.4 * np.exp(-(A / 0.16) ** 2) * (1 - t * 0.6) + 0.9 * np.exp(-((B - 0.45) / 0.07) ** 2)
    on = (x > -4) & (x < JL) & (B < half) & (R < ro + ridge) & (R > ro - th)
    knob = (x < 5) & (x > -5) & ((X + 33) ** 2 + (R - 21) ** 2 < 30) & (B < 0.6)
    on = on | knob
    hide(m, on, A, 8)
    m.fill(on & (R < ro - th * 0.52), GUM)
    m.fill(on & (R < ro - th * 0.52) & (np.sin(x * 0.9 + B * 9) > 0.62), RIM)
    m.fill(on & (B > half - 0.055) & (R > ro - th * 0.52), BONE)      # pale along the edges
    m.fill(on & (np.abs(A) < 0.045) & (R < ro - th + 1.2) & (x > 8) & (x < 50), DIM)         # a hot line up the inside
    m.fill(on & (np.abs(A) < 0.025) & (R < ro - th + 1.2) & (x > 8) & (x < 44), GLOW)
    m.fill(on & (t > 0.79), BONE)
    for x0 in (13.0, 26.0, 38.0):                                      # lapped plates down its back
        m.fill(on & (R > ro + ridge - 0.9 - 0.02 * (x - x0)) & (x > x0) & (x < x0 + 1.3 + 2.5 * (0.5 - B)), RIM)
    for i, u in enumerate(np.linspace(0.12, 0.78, 8)):                 # teeth, longest half way up
        r0 = 25.5 * (1 - u ** 2.1) ** 0.72 - 3.0 * (1 - u) ** 0.7 - 1.0
        k = 0.75 + 0.75 * math.sin(u * math.pi)
        for s in (-1, 1):
            a = s * (0.74 - 0.1 * u - 0.12)
            p = np.array((u * JL - 33, math.sin(a) * r0, math.cos(a) * r0 + JZ))
            into = np.array((0.55, -math.sin(a) * 0.55, -math.cos(a)))
            reach = min(9.0 * k, r0 * 0.62)
            tube(m, [p - into * 1.5, p + into * reach * 0.5, p + into * reach + (1.2, 0, 0)], [1.7 * k, 1.25 * k, 0.35], BONE, n=9)
    if broken:
        n = noise3(m.g.shape, 7, 12)
        cut = 27 + 9 * n + np.abs(Y) * 0.35
        m.fill(x > cut, 0)
        end = (m.g > 0) & (x > cut - 2.6)
        m.fill(end, GUM)
        m.fill(end & (n > 0.5), DIM)
        m.fill(end & (n > 0.62), GLOW)
        q = np.abs(noise3(m.g.shape, 9, 14) - 0.5)                      # cracks running back from the break
        m.fill((m.g > 0) & (q < 0.02) & (x > 8), DIM)
    return m


def tail():
    m = V.Model(64, 50, 58)
    X, A, R = polar(m)
    x = 30 - X                                                         # 0 at its front, growing to the tip
    t = np.clip(x / 44, 0, 1)
    top = 20.5 * (1 - t) ** 0.8 + 3.0
    for a in LINES:
        top = top + 1.3 * np.exp(-((np.abs(A) - a) / 0.09) ** 2) * (1 - t)
    on = (x > 0) & (x < 46) & (R < top)
    hide(m, on, A, 5)
    m.fill(on & (np.abs(A) > 2.35), SKIN)
    for x0 in (10, 20, 30, 39):
        m.fill(on & (x > x0) & (x < x0 + 1.4) & (R > top - 1.6) & (np.abs(A) < 2.35), BONE)
        m.fill(on & (x > x0 + 1.4) & (x < x0 + 2.6), RIM)
    for s in (-1, 1):
        tube(m, [(-12, 0, AX), (-20, s * 7, AX + 3), (-28, s * 11, AX + 9), (-31, s * 9, AX + 18)], [4, 3.6, 2.4, 0.5], BONE)
        for q, k in ((18, 0.7), (2, 0.5)):
            spine(m, q, s * 0.8, (20.5 * (1 - (30 - q) / 44) ** 0.8), k)
    return m


def shard(k):
    """A plate that has come off: a curved flake, pale along one edge."""
    w = (9, 7, 5.5, 4)[k]
    m = V.Model(26, 24, 14)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 60 + k)
    z = 7 - (X * X + Y * Y) * 0.035
    on = (np.hypot(X * (1.0 + 0.2 * k), Y) < w * (0.72 + 0.6 * n)) & (np.abs(Z - z) < 1.5)
    m.fill(on, HIDE)
    m.fill(on & (n > 0.55), HIDE2)
    m.fill(on & (Z < z - 0.8), RIM)
    m.fill(on & (X < -w * 0.52), BONE)
    return m


def loose_spine(k):
    m = V.Model(32, 10, 15)
    tube(m, [(12, 0, 5), (4, 0, 5), (-5, 0, 7), (-13, 0, 11)], [(3.4, 2.6)[k], 2.8, 1.8, 0.5], BONE)
    m.bar((12, 0, 5), (9, 0, 5), (4.2, 3.2)[k], HIDE2)
    return m


# --------------------------------------------------- the ground it breaks


def sand(m, on, seed):
    """Dune sand: two tones in ripples."""
    X, Y, _ = m._grid()
    n = noise3(m.g.shape, 14, seed)
    m.fill(on, "ter_sand")
    m.fill(on & (np.sin((X * 0.45 + Y + 9 * n) * 0.9) > 0.82), "ter_dirt")


def lip():
    """Sand heaped round a body that stands out of it."""
    m = V.Model(112, 112, 13)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 13, 71)
    r = np.hypot(X, Y)
    h = 11.0 * np.exp(-((r - 32) / 9.5) ** 2) * (0.62 + 0.75 * n[:, :, :1])
    sand(m, (Z < h) & (h > 0.7) & (r > 22), 72)
    rng = np.random.default_rng(7)
    for _ in range(34):                                                # clods rolled down it
        a, q = rng.random() * math.tau, 36 + rng.random() * 15
        s = 0.9 + rng.random() * 1.9
        m.dot(math.cos(a) * q, math.sin(a) * q, s * 0.6, "ter_sand" if rng.random() < 0.7 else "ter_dirt", s)
    return m


def wake():
    """The ridge a body pushes up just under the sand. Its way is +x."""
    m = V.Model(66, 46, 12)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 11, 75)[:, :, :1]
    t = np.clip((X + 32) / 64, 0, 1)
    wide = 7 + 11 * np.sin(np.clip(t, 0, 1) * math.pi) ** 0.7
    h = 10.0 * np.sin(np.clip(t * 1.04, 0, 1) * math.pi) ** 0.8 * np.exp(-(Y / wide) ** 2 * 1.5) * (0.75 + 0.5 * n)
    crack = (np.abs(Y + (n[:, :, 0:1] - 0.5) * 6) < 1.1) & (h > 5)
    h = np.where(crack, h - 2.5, h)
    sand(m, (Z < h) & (h > 0.6), 76)
    m.fill((m.g > 0) & np.broadcast_to(crack, m.g.shape), "ter_dirt2")
    return m


def slab(k, state=0):
    """A flat table of bare rock in the sand: the one thing it cannot break
    through from below. state 1: cracked by its fall; 2: rubble."""
    m = V.Model(176, 128, 11)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 34, 80 + k)[:, :, :1] + noise3(m.g.shape, 10, 84 + k)[:, :, :1] * 0.35
    q = np.hypot(X / 82.0, Y / 58.0)
    edge = 0.72 + 0.34 * n
    top = 6.6 - 1.8 * (noise3(m.g.shape, 46, 88 + k)[:, :, :1] > 0.5)     # a bed or two of stone
    top = np.where(q > edge - 0.07, top - 1.6, top)
    on = (q < edge) & (Z < top)
    rng = np.random.default_rng(90 + k)
    if state:
        pts = np.stack([rng.uniform(-78, 78, 26), rng.uniform(-54, 54, 26)], 1)
        d = np.sort(np.stack([np.hypot(X[:, :, 0] - a, Y[:, :, 0] - b) for a, b in pts]), axis=0)
        gap = (d[1] - d[0])[:, :, None]
        own = np.argmin(np.stack([np.hypot(X[:, :, 0] - a, Y[:, :, 0] - b) for a, b in pts]), axis=0)
        if state == 1:
            on &= ~((gap < 1.8) & (Z > 1.5))
        else:                                                          # pieces tipped and half sunk
            tilt = rng.normal(0, 0.05, (26, 2))
            sink = rng.uniform(0.5, 5.5, 26)
            c = pts[own]
            z2 = top + (X - c[:, :, 0:1]) * tilt[own][:, :, 0:1] + (Y - c[:, :, 1:2]) * tilt[own][:, :, 1:2] - sink[own][:, :, None]
            on = (q < edge) & (Z < z2) & (gap > 3.5 + 0.0 * Z)
    m.fill(on, "ter_path")
    grain = noise3(m.g.shape, 9, 95 + k)
    m.fill(on & (grain > 0.62), "ter_gravel")
    m.fill(on & (Z < top - 1.2) & (np.sin(Z * 2.4 + n * 3) > 0.2), "ter_dirt")
    m.fill(on & (np.abs(noise3(m.g.shape, 22, 99 + k)[:, :, :1] - 0.5) < 0.012) & (Z > top - 0.7), "ter_dirt2")
    return m


def stone():
    """What it spits: a knot of glassy rock, still hot in the cracks."""
    m = V.Model(20, 20, 18)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 61)
    on = np.sqrt(X ** 2 + Y ** 2 + (Z - 8.5) ** 2) < 6.2 + 3.4 * (n - 0.4)
    m.fill(on, HIDE2)
    v = np.abs(noise3(m.g.shape, 8, 63) - 0.5)
    m.fill(on & (v < 0.05), DIM)
    m.fill(on & (v < 0.02), GLOW)
    return m


def cloud(k):
    """Sand thrown up in a billow, five frames: a tight boil that swells,
    hollows and comes apart into grains."""
    u = k / 4.0
    m = V.Model(48, 48, 32)
    X, Y, Z = m._grid()
    r = np.random.default_rng(97)
    on = np.zeros(m.g.shape, bool)
    tone = np.zeros(m.g.shape)
    for i in range(15):                          # round heads that ride outwards and shrink
        a, d, h = r.uniform(0, 6.283), r.uniform(0.1, 1.0), r.uniform(0.2, 1.0)
        far = d * (5 + 12 * (1 - (1 - u) ** 2))
        at = (math.cos(a) * far, math.sin(a) * far, 3 + h * (5 + 9 * math.sin(math.pi * min(1, u * 0.75 + 0.2))) * (1.15 - 0.5 * d))
        size = (r.uniform(3.6, 5.6) + 1.6 * math.sin(math.pi * min(1, u + 0.25))) * (1 - 0.62 * u ** 1.6)
        q = (X - at[0]) ** 2 + (Y - at[1]) ** 2 + ((Z - at[2]) * 1.1) ** 2
        ball = np.broadcast_to(q < size ** 2, on.shape)
        lift = np.broadcast_to((Z - at[2]) / size, on.shape)
        tone = np.where(ball & (~on | (lift > tone)), lift, tone)
        on |= ball
    on = on & np.broadcast_to(Z >= 0, on.shape)
    m.fill(on, "ter_dirt")
    m.fill(on & (tone > -0.1), "ter_path")
    m.fill(on & (tone > 0.52), "ter_sand")
    return m


def blot():
    """Its blood in the sand: a flat splash, still glowing in the middle."""
    m = V.Model(26, 20, 4)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4.5, 88)
    r = np.sqrt((X / 11.0) ** 2 + (Y / 8.0) ** 2) + (n - 0.5) * 0.9
    r = np.broadcast_to(r, m.g.shape)
    top = np.broadcast_to(Z < 1.6, m.g.shape)
    m.fill(top & (r < 0.72), "gb_gum")
    m.fill(top & (r < 0.5), DIM)
    m.fill(np.broadcast_to(Z < 2.1, m.g.shape) & (r < 0.24), GLOW)
    return m


def mount():
    """What a giant's head hangs on: a shield of black timber in a steel rim,
    with a bare name plate below."""
    m = V.Model(56, 9, 58)
    X, Y, Z = m._grid()
    q = (Z - 32) / 24.0
    half = 23.0 * np.sqrt(np.clip(1 - np.clip(-q, 0, 1.2) ** 2.4, 0, 1)) * np.where(q > 0.86, 0.94, 1.0)
    on = np.broadcast_to((np.abs(X) < half) & (q < 0.98) & (q > -1), m.g.shape)
    back = np.broadcast_to(Y < -0.5, m.g.shape)
    grain = np.broadcast_to(np.sin(X * 1.9 + noise3(m.g.shape, 9, 3) * 5), m.g.shape)
    m.fill(on & back, "bark2")
    m.fill(on & back & (grain > 0.5), "bark")
    rim = on & (np.broadcast_to(np.abs(X) > half - 2.6, m.g.shape) | np.broadcast_to(q > 0.9, m.g.shape))
    m.fill(rim & np.broadcast_to(Y < 1.0, m.g.shape), "gunmetal2")
    m.fill(np.broadcast_to((np.abs(X) < 13) & (Y < 2) & (Z > 3) & (Z < 9), m.g.shape), "gunmetal2")
    m.fill(np.broadcast_to((np.abs(X) < 11.6) & (Y > 1.4) & (Y < 2.8) & (Z > 4.2) & (Z < 7.8), m.g.shape), "brass")
    return m


def bait():
    """A side of meat hung from a bent post, a rattle turning under it."""
    m = V.Model(40, 30, 44)
    m.bar((-9, 0, 0), (-8, 0, 30), 1.3, "bark2")
    tube(m, [(-8, 0, 28), (-4, 0, 36), (4, 0, 38), (10, 0, 35)], [1.3, 1.2, 1.0, 0.7], "bark")
    for x, y in ((-15, 5), (-14, -6)):
        m.bar((x, y, 0), (-8.4, 0, 15), 0.7, "bark2")
    m.bar((9, 0, 35), (9, 0, 29), 0.35, "steel2")
    tube(m, [(9, 0, 29), (8, 0, 23), (9, 0, 15), (10, 1, 9)], [2.0, 5.2, 6.0, 2.4], GUM, n=16)
    for z in (13, 16, 19, 22):
        m.bar((4.6, -4.2, z), (8.5, -5.6, z + 1), 0.7, BONE)
        m.bar((8.5, -5.6, z + 1), (12.6, -3.6, z), 0.7, BONE)
    m.bar((-8.4, 0, 9), (-8.4, 0, 14), 3.0, "rusty")
    m.bar((-8.4, 0, 11), (-8.4, 0, 12), 3.5, "steel2")
    m.dot(-8.4, -3.4, 12.6, "lamp_red", 0.8)
    return m


def carcass():
    """A hauler beast picked clean: a spine, ribs standing out of the sand."""
    m = V.Model(120, 62, 44)
    S = [(-52, 4, 3), (-30, 1, 12), (-8, 0, 17), (14, 0, 14), (34, 2, 8), (46, 4, 6)]
    tube(m, S, [1.4, 2.6, 3.4, 3.2, 2.6, 2.4], BONE, n=40)
    for i, x in enumerate(np.linspace(-34, 26, 11)):
        z = np.interp(x, [p[0] for p in S], [p[2] for p in S])
        w = 9 + 13 * math.sin((i + 1) / 12 * math.pi)
        for s in (-1, 1):
            if (i, s) in ((3, 1), (7, -1), (8, -1)):                       # bitten through
                tube(m, [(x, 0, z), (x + 1, s * w * 0.6, z + 5)], [1.9, 1.2], BONE, n=8)
                continue
            tube(m, [(x, 0, z), (x - 1, s * w * 0.75, z + 6 + w * 0.3), (x - 3, s * w * 1.12, z * 0.6), (x - 2, s * w * 0.95, -1)], [2.0, 1.8, 1.5, 1.0], BONE, n=18)
    m.bar((46, 4, 7), (52, 5, 6), 6.0, BONE, r2=4.2)
    m.bar((51, 5, 5), (57, 5, 2.5), 4.0, BONE, r2=2.0)
    for s in (-1, 1):
        m.dot(50, 5 + s * 4.6, 8, "smoke_dark", 1.7)
        tube(m, [(45, 4 + s * 4, 10), (42, 4 + s * 12, 17), (50, 4 + s * 17, 22)], [1.8, 1.4, 0.5], BONE, n=12)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 16, 40)[:, :, :1]
    h = 5.0 * np.exp(-(X / 42.0) ** 2 - (Y / 20.0) ** 2) * (0.5 + n)
    keep = m.g.copy()
    sand(m, (Z < h) & (h > 1.1), 41)
    m.g[keep > 0] = keep[keep > 0]
    return m


PARTS = {"ring_a": lambda: ring("a"), "ring_b": lambda: ring("b"), "ring_x": lambda: ring("x"), "ring_k": lambda: ring("k"), "head": head,
         "jaw": jaw, "jaw_x": lambda: jaw(True), "tail": tail, "spine_0": lambda: loose_spine(0), "spine_1": lambda: loose_spine(1)}
PARTS.update({"lip": lip, "wake": wake, "stone": stone, "blot": blot, "mount": mount, "bait": bait, "carcass": carcass})
for _k in range(2):
    for _s, _n in enumerate(("", "_c", "_r")):
        PARTS["slab_%d%s" % (_k, _n)] = lambda k=_k, s=_s: slab(k, s)
PARTS.update({"cloud_%d" % k: (lambda k=k: cloud(k)) for k in range(5)})
PARTS.update({"shard_%d" % k: (lambda k=k: shard(k)) for k in range(4)})


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args:
            continue
        m = make()
        m.soft = False
        if n.startswith(("slab", "lip", "wake", "bait", "carcass", "blot", "cloud", "shard", "stone")):
            m.extra["true_shade"] = True
        g = m.g
        for ax in range(3):                                            # nothing may be cut off at the edge of its box
            for side in (0, -1):
                if np.take(g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_gb_worm_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
