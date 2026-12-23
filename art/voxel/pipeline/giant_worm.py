"""The Great worm, in loose parts the game poses itself (godot/src/art/limbs.gd).

It is never drawn as frames: the game strings `vx_gb_worm_ring_*` along a
curve, hangs four jaws on a head at the front and turns every part any way
it needs. So each part here is drawn once, lying along x (its front at +x),
its back at +z, and its joint at the height PIVOT below.

    ring_a to ring_d a length of body: lapping shell over a soft pale core.
                     Packed close (STEP) only shell shows; pull them apart
                     and the core comes out between: that is where it hurts.
    ring_x           the same with its shell shot away
    ring_k           the same with domed ends, for a sharp bend
    head             the collar and the gullet, teeth in rings, a hot throat
    jaw, jaw_x       one of four; the four close to a point. jaw_x: broken
    blade_0..4       fins of the sail down its back: whole, bitten, snapped, bent, split
    frill, _b, _c, _x  one of the nine blades of its crown, hinged behind the head:
                     laid back it is armour, spread it is a sun. frill_x: torn
    tusk             one of four, between the jaws
    tail, scythe     the last length, and one blade of the fan at its end
    harpoon          what a hunter left in it
    shard_0..3       plates knocked off, spine_0/1 a spine on its own

Style (Angus: the Stiltwalker and the Storm ray are the bar): two or three
deep tones, long lines that run on from part to part, pale bone at the edges
and one glow. Then: "more epic, more grandiose and bigger". The ring of teeth
and the colours stay: its armour (giant_suits.py) is made of them.
Then: the spikes were "too consistent and perfect" for a beast that lives in
sandstorms. So no two are alike (`rng`, `cut`), and `worn` chips and scours
every part that has bone on it.

    python3 art/voxel/pipeline/giant_worm.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3

HIDE, HIDE2, RIM, SHEEN, CRUST = "wm_hide", "wm_hide2", "wm_rim", "wm_sheen", "wm_crust"
SKIN, SKIN2, GUM, GUM2 = "wm_skin", "wm_skin2", "wm_gum", "wm_gum2"
BONE, BONE2, BONE3 = "wm_bone", "wm_bone2", "wm_bone3"
GLOW, HOT, DIM = "wm_glow", "wm_hot", "wm_dim"
WEB, WEB2, IRON, RUST = "wm_web", "wm_web2", "wm_iron", "wm_rust"
AX = 40.0                      # height of the body's middle line in ring, head and tail
R0 = 31.0                      # its shell, before a plate's own swell
# the plates round its back: [angle of the middle, half its width]
PLATES = ((0.0, 0.33), (0.70, 0.35), (1.40, 0.33), (2.02, 0.27))
BELLY = 2.30


Q = 0.75                       # the body's voxels are this much coarser than a finer.Model's:
                               # its parts are too big for one sheet else


class Body(V.Model):
    """A model of the body: sizes and places in world voxels all the same."""

    def __init__(self, sx, sy, sz):
        super().__init__(sx * Q, sy * Q, sz * Q)
        self.extra["fine"] = 0.5 / Q

    def _grid(self):
        x, y, z = super()._grid()
        return x / Q, y / Q, z / Q

    def fill(self, mask, mat, **kw):
        return super().fill(np.broadcast_to(mask, self.g.shape), mat, **kw)

    def bar(self, a, b, r, mat, r2=None):
        return super().bar(np.asarray(a, float) * Q, np.asarray(b, float) * Q, r * Q, mat, r2=None if r2 is None else r2 * Q)


def polar(m, ax=AX):
    X, Y, Z = m._grid()
    return X, np.arctan2(Y, Z - ax), np.hypot(Y, Z - ax)


def worn(m, seed, bite=0.30, bone_only=True):
    """What a life in sandstorms does: edges chipped and pitted, bone scoured
    in streaks along the way the wind takes it (x), sand left in the pits."""
    g = m.g
    p = np.pad(g > 0, 1)
    near = sum(p[1 + a:p.shape[0] - 1 + a, 1 + b:p.shape[1] - 1 + b, 1 + c:p.shape[2] - 1 + c].astype(int)
               for a, b, c in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)))
    bone = np.isin(g, [V.M[q] for q in (BONE, BONE2, BONE3)])
    skin = (g > 0) & (near < 6)
    n = noise3(g.shape, 5, seed)
    big = noise3(g.shape, 13, seed + 1)
    edge = skin & (near < 5) & (bone if bone_only else True)
    g[edge & (n > 1.0 - bite) & (big > 0.42)] = 0                      # chips off the edges
    streak = noise3((g.shape[0] // 4 + 1, g.shape[1], g.shape[2]), 2.2, seed + 2).repeat(4, axis=0)[:g.shape[0]]
    top = bone & skin & (g > 0)
    g[top & (streak > 0.66) & (g == V.M[BONE])] = V.M[BONE2]
    g[top & (streak > 0.72) & (g == V.M[BONE2])] = V.M[BONE3]
    g[top & (big > 0.68) & (n > 0.55)] = V.M[CRUST]
    pit = top & (n > 0.80) & (big > 0.3)
    g[pit] = V.M[BONE3]


def one_piece(g):
    """Drop the scraps that wear and tear left hanging in the air."""
    left = g > 0
    best = np.zeros_like(left)
    while left.sum() > best.sum():
        on = np.zeros_like(left)
        on[tuple(np.argwhere(left)[0])] = True
        size = 0
        while on.sum() > size:                                         # flood, a step every way at a time
            size = on.sum()
            for ax in range(3):
                q = np.pad(on, [(1, 1) if a == ax else (0, 0) for a in range(3)])
                on = on | (left & (q.take(range(2, q.shape[ax]), ax) | q.take(range(q.shape[ax] - 2), ax)))
        if size > best.sum():
            best = on
        left = left & ~on
    g[(g > 0) & ~best] = 0


def tube(m, pts, rs, mat, n=22, cut=1.0, seed=0):
    """A smooth taper through the points. mat: a colour, or a list of them
    from root to tip. cut: where it has snapped off, 1 a whole one."""
    pts = np.asarray(pts, float)
    t = np.linspace(0, len(pts) - 1, n)
    q = np.stack([np.interp(t, range(len(pts)), pts[:, k]) for k in range(3)], 1)
    for _ in range(2):
        q[1:-1] = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
    r = np.interp(t, range(len(pts)), rs)
    if cut < 1.0:                                                      # a jagged stump: splinters round a dark middle
        e = max(1, int(cut * (n - 1)))
        d = (q[e] - q[e - 1]) / max(1e-6, np.linalg.norm(q[e] - q[e - 1]))
        rng = np.random.default_rng(seed + 7)
        for _ in range(5):
            o = rng.normal(0, 1, 3)
            o = (o - d * (o @ d))
            o = o / max(1e-6, np.linalg.norm(o)) * r[e] * 0.55
            m.bar(q[e] + o - d * 2, q[e] + o + d * r[e] * rng.uniform(0.3, 1.7), r[e] * 0.42, BONE3, r2=0.4)
        m.bar(q[e] - d, q[e] + d * 0.6, r[e] * 0.7, SKIN2)
        n = e + 1
    for i in range(n - 1):
        m.bar(q[i], q[i + 1], r[i], mat if isinstance(mat, str) else mat[min(len(mat) - 1, int(t[i] / (len(pts) - 1) * len(mat)))], r2=r[i + 1])


OLD = [BONE3, BONE3, BONE2, BONE2, BONE, BONE]          # a horn: dark at the root, pale at its point


def plates(m, X, A, R, on, x_rear, seed, sheen=0.62):
    """Colours a plated shell: worn bright along the crest, sand in the grooves.
    on: the voxels; x_rear: how far each stands from its plate's rear edge."""
    B = np.abs(A)
    n = noise3(m.g.shape, 9, seed)
    fine = np.broadcast_to(np.sin(A * 21.0 + n * 4.0) + (n - 0.5) * 1.6, on.shape)
    m.fill(on, HIDE)
    m.fill(on & (fine > 0.55), HIDE2)
    u = side_of(B)
    m.fill(on & (np.abs(u) < 0.34) & (n > 1 - sheen) & (x_rear > 2.5), SHEEN)
    edge = (np.abs(u) > 0.86)
    m.fill(on & edge, RIM)
    m.fill(on & (np.abs(u) > 0.95) & (n > 0.46), CRUST)


def side_of(B):
    """Where in its plate a place lies: -1 .. 1 across it."""
    u = np.full(np.broadcast(B).shape, 9.0)
    for c, h in PLATES:
        q = (B - c) / h
        u = np.where(np.abs(q) < np.abs(u), q, u)
    return u


def core(m, x0, x1, r, seed, ax=AX):
    """Soft pale skin in folds, hot veins under it."""
    X, A, R = polar(m, ax)
    fold = 1.1 * np.sin(X * 1.3)
    on = (X > x0) & (X < x1) & (R < r + fold)
    m.fill(on, SKIN)
    m.fill(on & np.broadcast_to(np.sin(X * 1.3) < -0.35, on.shape), SKIN2)
    n = noise3(m.g.shape, 22, seed) + noise3(m.g.shape, 9, seed + 1) * 0.3
    v = np.abs(n - 0.65)
    m.fill(on & (v < 0.034), DIM)
    m.fill(on & (v < 0.022), HOT)
    m.fill(on & (v < 0.011), GLOW)
    m.fill(on & (R < r - 5), GUM2)                                     # where it is cut across: flesh, not fire
    m.fill(on & (R < r - 5) & (np.sin(R * 0.9 + n * 5) > 0.5), GUM)


def horn(m, x, a, r, k, lean=1.0, mats=OLD, rng=None):
    """A bone horn growing out at angle a round the back, swept to the tail.
    rng: no two alike then: length, lean, a twist to one side, or snapped."""
    side, cut = 0.0, 1.0
    if rng is not None:
        k *= rng.uniform(0.62, 1.22)
        lean *= rng.uniform(0.55, 1.35)
        a += rng.uniform(-0.12, 0.12)
        x += rng.uniform(-3.0, 3.0)
        side = rng.uniform(-6.0, 6.0) * k
        cut = rng.uniform(0.34, 0.66) if rng.random() < 0.34 else 1.0
    v = np.array((0, math.sin(a), math.cos(a)))
    w = np.array((0, math.cos(a), -math.sin(a))) * side
    o = np.array((x, 0, AX)) + v * r
    tube(m, [o - v * 5, o + v * 7 * k + (-3 * lean * k, 0, 0), o + v * 14 * k + w * 0.5 + (-12 * lean * k, 0, 0), o + v * 16 * k + w + (-24 * lean * k, 0, 0)],
         [4.6 * k, 3.9 * k, 2.5 * k, 0.5], mats, cut=cut, seed=int(abs(x * 31 + a * 97)))
    m.bar(o - v * 4, o + v * 2.0 * k, 6.0 * k, HIDE2, r2=4.6 * k)


def blade(kind=0):
    """One fin of the sail down its back: bone, hooked to the tail. No two of
    them have had the same life. 0: whole. 1: its tip gone, a bite out of the
    front. 2: snapped off half way. 3: thin and bent back. 4: broad, split."""
    m = Body(76, 18, 52)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 8, 71 + kind)
    flat = noise3(m.g.shape, 7, 171 + kind)[:, :1, :]                  # the same right through it
    z0 = 5.0
    tall = (45.0, 43.0, 40.0, 41.0, 35.0)[kind]
    bow = (33.0, 27.0, 24.0, 44.0, 20.0)[kind]
    wide = (17.0, 18.0, 19.0, 12.5, 23.0)[kind]
    s = np.clip((Z - z0) / tall, 0, 1)
    c = 16.0 - bow * s ** (1.6, 1.3, 1.5, 1.25, 1.8)[kind]
    w = wide * (1 - s) ** 0.75 + 0.7
    w = w * (1 + 0.16 * np.sin(s * 11 + kind * 2.1) * (flat - 0.2))    # its edges wander
    q = (X - c) / w
    side = (0.0, 2.0, -1.0, 3.5, -2.5)[kind] * s ** 2                  # and it isn't straight
    th = (4.6 * (1 - s) ** 0.8 + 0.9) * np.sqrt(np.clip(1 - q * q, 0, 1)) + 0.3
    grow = np.sin((X - c) * 0.5 + s * (9.0 + kind) + n * 1.5)          # it grew in layers
    on = (np.abs(q) < 1) & (Z > 0.7) & (Z < z0 + tall) & (np.abs(Y - side) < th)
    if kind == 1:
        on &= Z < z0 + tall * 0.72 + 9 * (flat - 0.5) + X * 0.22
        on &= np.hypot(X - 12.5, Z - 23) > 6.2 + 5 * (flat - 0.5)
    elif kind == 2:
        on &= Z < z0 + tall * 0.44 + 15 * (flat - 0.5) - X * 0.25
    elif kind == 4:
        on &= np.abs(X - 2.0 + (Z - 22) * 0.42 + 4 * (flat - 0.5)) > np.clip((Z - 14) * 0.13, 0, 2.6)
        on &= Z < z0 + tall * 0.86 + 8 * (flat - 0.5)
    elif kind == 0:
        on &= np.hypot(X + 9.5, Z - 30) > 3.4 + 4 * (flat - 0.5)
    tone = s + (n - 0.5) * 0.42 - 0.12 * q
    m.fill(on, BONE3)
    m.fill(on & (tone > 0.34), BONE2)
    m.fill(on & (tone > 0.70), BONE)
    m.fill(on & (tone < 0.12), HIDE2)
    m.fill(on & (np.abs(grow) < 0.14) & (tone > 0.15) & (tone < 0.85), BONE3)
    crack = np.abs(noise3(m.g.shape, 15, 271 + kind)[:, :1, :] - 0.5) < 0.016
    m.fill(on & crack & (Z > 9), HIDE2)
    worn(m, 300 + kind, 0.36)
    return m


def harpoon():
    """What a hunter left in it: rusted in, its cable still on. It stands
    along z, the wound at the foot."""
    m = Body(44, 20, 40)
    m.bar((8, 0, 1), (2, 0, 34), 1.8, IRON)
    m.bar((5, 0, 18), (2, 0, 34), 2.1, RUST)
    m.bar((2.4, 0, 32), (1.7, 0, 36), 3.4, IRON)
    m.bar((8, 0, 1.5), (7.6, 0, 4), 5.0, GUM, r2=3.0)
    tube(m, [(2, 0, 33), (-2, 2, 30), (-5, 3, 23), (-6, 4, 15), (-8, 4, 9)], [1.2] * 5, RUST, n=26)
    return m


def tusk(broken=False):
    """One of four that stand between the jaws. Root at x = -28."""
    m = Body(70, 14, 28)
    bend = [(-30, 0, 8), (-16, 0, 14), (2, 0, 18), (16, 0, 14), (31, 0, 5)] if not broken else [(-30, 0, 8), (-17, 1, 13), (-2, 1, 20), (12, 0, 21), (27, 0, 17)]
    tube(m, bend, [5.8, 5.3, 4.0, 2.5, 0.5], OLD, n=30, cut=0.62 if broken else 1.0, seed=3)
    m.bar((-31, 0, 7.6), (-19, 0, 12.6), 6.6, HIDE2, r2=6.3)
    m.bar((-19.4, 0, 12.4), (-16.4, 0, 13.8), 6.5, BONE3)
    worn(m, 330 + broken, 0.34)
    return m


def scythe(broken=False):
    """One blade of the fan its tail ends in. Root at x = 30, up is +z."""
    m = Body(74, 18, 46)
    tube(m, [(31, 0, 7), (16, 0, 18), (-2, 0, 32), (-18, 0, 38), (-33, 0, 33)] if not broken else [(31, 0, 7), (17, 1, 20), (3, 2, 31), (-12, 2, 33), (-28, 2, 26)],
         [6.6, 6.1, 4.6, 2.8, 0.5], OLD, n=34, cut=0.58 if broken else 1.0, seed=5)
    worn(m, 340 + broken, 0.34)
    return m


def ring(kind):
    """a to d: lengths of shell, each with its own chipped plates and uneven
    horns. k: domed ends. x: shell shot away."""
    rng = np.random.default_rng({"a": 11, "b": 26, "c": 37, "d": 45}.get(kind, 5))
    m = Body(72 if kind == "k" else 62, 100, 86 if kind == "k" else 88)
    X, A, R = polar(m)
    core(m, -25, 16, 29.5, 3)
    B = np.abs(A)
    back = B < BELLY
    u = side_of(B)
    U = np.clip(np.abs(u), 0, 1)
    # each plate: domed across, lifting to a point at the rear that laps the next
    long = np.zeros(B.shape)                                           # no plate is as long as the next
    for c, half in PLATES:
        for s in (-1, 1):
            long = np.where((np.abs(B - c) < half) & (np.sign(A) == s), rng.uniform(-4.0, 1.8), long)
    long = np.where(B < PLATES[0][1], rng.uniform(-3.5, 1.5), long)
    nick = noise3((1,) + m.g.shape[1:], 6, 60 + ord(kind))             # their edges chipped
    rear = -12.0 - 9.0 * (1 - U ** 1.7) - long * (1 - U) + 7.0 * np.clip(nick - 0.60, 0, 1) * 2.4
    f = np.clip((13.0 - X) / 32.0, 0, 1)
    top = R0 + 3.9 * np.sqrt(1 - U ** 2) * (0.35 + 0.65 * f) + 4.6 * f ** 1.4 - 1.4 * (U > 0.9)
    top = top + 1.7 * np.exp(-(u / 0.13) ** 2) * f                     # a keel down the middle of each
    on = back & (X < 13) & (X > rear) & (R < top) & (R > top - 6.0)
    plates(m, X, A, R, on, X - rear, 5)
    m.fill(on & (R < top - 4.8), RIM)
    lip = on & (X < rear + 3.4) & (R > top - 4.0)
    m.fill(lip, BONE3)
    m.fill(on & (X < rear + 2.1) & (R > top - 3.4) & (U < 0.72), BONE2)
    m.fill(on & (X < rear + 1.7) & (R > top - 3.0) & (U < 0.42), BONE)
    m.fill(on & (X >= rear + 3.4) & (X < rear + 4.8), RIM)
    # broad pale scutes under it, a dark seam between
    und = (B >= BELLY) & (X < 13) & (X > -16) & (R < R0 + 2.6 * f + 0.6) & (R > 26)
    m.fill(und, SKIN)
    m.fill(und & (X < -13), SKIN2)
    m.fill(und & (X < -14.6), HIDE2)
    m.fill(und & (B < BELLY + 0.07), RIM)
    # it breathes: a slit in each flank with the fire behind it
    for s in (-1, 1):
        q = np.hypot((X + 1.0) / 6.0, (A - s * 1.71) / 0.055)
        slit = (q < 1.5) & (R > R0 - 4) & (R < top + 0.5)
        m.fill(slit & (m.g > 0), RIM)
        deep = (q < 1) & (R > R0 - 4)
        m.fill(deep & (R > R0 - 1), 0)
        m.fill(deep & (R <= R0 - 1) & (m.g > 0), HOT)
        m.fill(deep & (q < 0.45) & (R <= R0 - 1) & (m.g > 0), GLOW)
    if kind in "abcd":
        spots = {"a": ((-1.40, 0.9), (1.40, 0.7), (0.70, 0.55)), "b": ((-0.70, 0.95), (0.70, 0.75), (-2.02, 0.6), (2.02, 0.7)),
                 "c": ((-1.40, 0.6), (1.40, 1.0), (-0.36, 0.5), (2.02, 0.6)), "d": ((0.70, 1.0), (-2.02, 0.75), (-1.05, 0.5))}[kind]
        for a, k in spots:
            horn(m, -7, a, 33 if abs(a) < 1.9 else 31, k, 0.9, rng=rng)
        worn(m, 400 + ord(kind), 0.34)
    elif kind == "k":                                                  # at a sharp bend: both ends are domes of shell, no way in
        D = np.sqrt(np.where(X > 0, X, np.minimum(X + 9, 0) * 1.35) ** 2 + R ** 2)
        dome = (D < 34.0) & (D > 28)
        plates(m, X, A, R, dome, X * 0 + 9, 5, 0.4)
        e = 20.0 - 9.0 * (1 - U ** 1.7)                                # one more lap of plates, their points towards the head
        top2 = 35.4 + 1.6 * np.sqrt(1 - U ** 2)
        lap = back & (X > 0) & (X < e) & (D < top2) & (D > 32) & (X > 6)
        plates(m, X, A, R, lap, X * 0 + 9, 6)
        m.fill(lap & (X > e - 2.6), BONE3)
        m.fill(lap & (X > e - 1.6) & (U < 0.6), BONE2)
    else:                                                              # shot away: jagged stumps round raw flesh
        n = noise3(m.g.shape, 11, 21)
        gone = (B < 1.85 + (n - 0.5) * 0.9) & (R > 29.4 + (n - 0.5) * 2.2)
        m.fill(gone, 0)
        raw = (B < 2.0) & (m.g > 0) & (R > 26.6) & (X < 12) & (X > -19)
        m.fill(raw, GUM)
        q = np.abs(noise3(m.g.shape, 20, 33) + noise3(m.g.shape, 8, 34) * 0.3 - 0.65)
        m.fill(raw & (n > 0.6), GUM2)
        m.fill(raw & (q < 0.07), DIM)
        m.fill(raw & (q < 0.045), HOT)
        m.fill(raw & (q < 0.022), GLOW)
        rng = np.random.default_rng(4)
        for a in (-1.75, -1.3, -0.85, -0.2, 0.3, 0.75, 1.2, 1.7):
            v = np.array((0, math.sin(a), math.cos(a)))
            o = np.array((-13 + rng.random() * 19, 0, AX)) + v * 27
            m.bar(o, o + v * (5 + rng.random() * 6) + (-3, 0, 0), 4.0, HIDE2, r2=0.8)
    return m


HA = 47.0                      # its middle line's height
HB = -32.0                     # the head's back end, from its model's middle


def head():
    """Collar, lip and gullet. The mouth is at +x. Four tusks stand
    between the jaws, and the crown (the frill parts) hinges behind them."""
    m = Body(68, 94, 94)
    X, A, R = polar(m, HA)
    x = X - HB                                                         # 0 at its back end
    B = np.abs(A)
    core(m, HB - 1, HB + 16, 29.5, 3, HA)
    t = np.clip(x / 44, 0, 1)
    u = np.abs(((A * 8 / math.tau) % 1) - 0.5) * 2                     # eight plates all the way round: 1 at a plate's middle
    u = 1 - u
    U = np.clip(u, 0, 1)
    top = 36.5 + 3.2 * np.sin(t * math.pi) - 2.0 * t + 2.8 * np.sqrt(1 - U ** 2 * 0.98) + 1.6 * np.exp(-(u / 0.13) ** 2)
    front = 42.0 + 2.4 * np.cos(A * 4 + math.pi)                       # its rim dips where a jaw hinges
    on = (x > 3) & (x < front) & (R < top)
    n = noise3(m.g.shape, 9, 5)
    m.fill(on, HIDE)
    m.fill(on & (np.sin(A * 21 + n * 4) + (n - 0.5) * 1.6 > 0.55), HIDE2)
    m.fill(on & (U < 0.32) & (n > 0.45), SHEEN)
    m.fill(on & (U > 0.88), RIM)
    m.fill(on & (U > 0.95) & (n > 0.46), CRUST)
    for i, x0 in enumerate((3, 16, 29)):                               # three lapping collars, each edge in points
        e = x0 + 5.0 * U ** 1.7
        st = on & (x > e) & (x < x0 + 13) & (R > top - 0.1 - 3.4 * np.clip((x - x0) / 13, 0, 1))
        m.fill(st, 0)
        solid = on & (m.g > 0) & (R > top - 4.4)
        m.fill(solid & (x > e) & (x < e + 2.6), BONE3)
        m.fill(solid & (x > e) & (x < e + 1.7) & (U < 0.7), BONE2)
        m.fill(solid & (x > e) & (x < e + 1.2) & (U < 0.4), BONE)
        m.fill(solid & (x > e - 2.2) & (x <= e), RIM)
    m.fill(on & (x > front - 2.4) & (R > 31), RIM)
    m.fill(on & (x > front - 1.2) & (R > 34), BONE3)
    # the mouth, stepping down to a hot throat
    for x0, x1, r, r1, wall in ((37, 60, 31.5, 23.5, GUM), (28, 37, 23.5, 16.5, GUM), (18, 28, 16.5, 10.5, GUM2)):
        m.fill((x > x0) & (R < r), 0)
        m.fill((x > x0 - 9) & (x <= x0) & (R < r), wall)
        m.fill((x > x0 - 9) & (R < r1), 0)
    m.fill((x > 6) & (x <= 18) & (R < 10.5), DIM)
    m.fill((x > 9) & (R < 9.5), 0)
    m.fill((x > 6) & (x <= 9) & (R < 9.5), HOT)
    m.fill((x > 6) & (x <= 9) & (R < 7.5 + 2 * np.sin(A * 5)), GLOW)
    inner = (m.g == V.M[GUM]) | (m.g == V.M[GUM2])
    m.fill(inner & (np.sin(A * 28) > 0.55), GUM2)
    v = np.abs(np.sin(A * 6 + np.sin(R * 0.35) * 0.8))
    m.fill(inner & (v < 0.10), DIM)
    m.fill(inner & (v < 0.045), HOT)
    lot = np.random.default_rng(52)
    for n_, q0, q1, z0, z1, r in ((24, 31.5, 19, 35, 52, 2.2), (18, 23.5, 12.5, 26, 39, 1.9), (13, 16.5, 7.5, 17, 28, 1.6), (8, 10.0, 4.5, 9, 17, 1.3)):
        for k in range(n_):
            a = k * math.tau / n_ + n_
            v = np.array((0, math.cos(a), math.sin(a)))
            o = np.array((HB, 0, HA))
            j = (1.0 if k % 2 else 0.78) * lot.uniform(0.72, 1.12)
            if lot.random() < 0.07:
                continue
            tube(m, [o + v * (q0 + 0.9) + (z0, 0, 0), o + v * (q0 - 2.2 * j) + ((z0 + z1) / 2 + 1.5, 0, 0), o + v * (q0 + (q1 - q0) * j) + (z0 + (z1 - z0) * j, 0, 0)],
                 [r, r * 0.85, 0.4], [BONE2, BONE, BONE], n=9)
    worn(m, 370, 0.26)
    return m


FL = 74.0                      # a blade of the crown, hinge to tip


def frill(kind=0, torn=False):
    """One blade of the crown: a long bone rib with skin either side, fire in
    its veins. Laid back along the neck it is armour; spread, nine of them
    make a sun behind its head. Hinge at x = -38, the outside at +z. kind: 0
    whole, 1 its tip snapped, 2 bent and ragged."""
    m = Body(90, 72, 26)
    X, Y, Z = m._grid()
    x = X + 38
    t = np.clip(x / FL, 0, 1)
    mid = 8.0 + 5.0 * np.sin(t * 2.4) ** 2                             # it curves up, then out
    half = 8.0 + 24.0 * t ** 0.9
    q = np.abs(Y) / half
    end = 60.0 - 13.0 * np.sin(np.clip(q, 0, 1) * math.pi) ** 1.0 + 1.5 * np.sin(Y * 0.9)       # scalloped between ribs
    ragged = noise3((1,) + m.g.shape[1:2] + (1,), 7, 95 + kind)
    end = end - (6.0, 11.0, 17.0)[kind] * ragged * (0.4 + 0.6 * np.sin(np.clip(q, 0, 1) * math.pi))
    end = end * np.where(Y > 0, 1.0, (0.93, 0.82, 0.9)[kind])
    end = np.where(q > 0.8, end + (q - 0.8) * 18, end)
    sag = mid - 3.4 * np.sin(np.clip(q, 0, 1) * math.pi)
    on = (x > 2) & (x < end) & (q < 1) & (np.abs(Z - sag) < 1.15)
    n = noise3(m.g.shape, 13, 91)
    m.fill(on, WEB)
    m.fill(on & (np.sin(q * 15 + n * 2) > 0.45), WEB2)
    m.fill(on & (x > end - 3.0), RIM)
    vein = np.abs(np.sin(q * 7.5 + 0.5 * np.sin(x * 0.16) + n * 1.2))
    m.fill(on & (vein < 0.16) & (x > 7) & (x < end - 6), DIM)
    m.fill(on & (vein < 0.09) & (x > 7) & (x < end - 11), HOT)
    m.fill(on & (vein < 0.05) & (x > 7) & (x < 34), GLOW)
    if kind:                                                           # worn through here and there
        thin = noise3(m.g.shape, 8, 191 + kind)[:, :, :1] + 0 * Z
        m.fill((thin > (0, 0.84, 0.78)[kind]) & (x > 22) & on, 0)
    if torn:
        hole = noise3(m.g.shape, 12, 97)[:, :, :1] + 0 * Z
        cut = 24 + 34 * noise3(m.g.shape, 9, 98)[:, :, :1] + 0 * Z
        m.fill((hole > 0.60) | (x > cut), 0)
        m.fill((m.g > 0) & (x > cut - 2.4), GUM)
    tip = 40 if torn else FL + 4
    bent = (0.0, 2.0, -7.0)[kind]
    P = [(q_ - 38, bent * max(0.0, q_ / FL) ** 2, 8.0 + 5.0 * math.sin(min(1, q_ / FL) * 2.4) ** 2 + (0 if q_ < 55 else (q_ - 55) * -0.12)) for q_ in np.linspace(-1, tip, 7)]
    rr = np.interp(np.linspace(-1, tip, 7), [-1, 12, 45, FL + 4], [5.2, 4.4, 2.9, 0.6])
    tube(m, P, list(rr), [HIDE2, BONE3, BONE3, BONE2, BONE2, BONE, BONE] if not torn else [HIDE2, BONE3, BONE3, BONE2], n=34, cut=0.72 if kind == 1 and not torn else 1.0, seed=kind)
    worn(m, 350 + kind, 0.30)
    return m


JL = 96.0                      # a jaw from hinge to point
JZ = 5.0                       # the mouth's middle line stands this far above the model's foot
JH = -50.0                     # its hinge, from the model's middle


def jaw(kind=0, broken=False):
    """A quarter of a long closed beak: it opens like a petal."""
    m = Body(120, 66, 58)
    X, Y, Z = m._grid()
    x = X - JH
    t = np.clip(x / JL, 0, 1)
    z = Z - JZ
    A = np.arctan2(Y, z)
    R = np.hypot(Y, z)
    B = np.abs(A)
    ro = 37.0 * np.clip(1 - t ** 2.3, 0, 1) ** 0.74 + 0.8 + 2.6 * np.exp(-((t - 0.24) / 0.16) ** 2)     # its brow swells, then it runs to a point
    th = 10.0 * (1 - t) ** 0.7 + 2.0
    half = 0.745 - 0.12 * t
    lap = 14.0 + 3.0 * (B / 0.7) ** 1.5 * 3                            # plates down its back, their edges swept
    row = (x + 9.0 * (B / 0.7) ** 1.6) / 15.0
    k = row - np.floor(row)                                            # 0 at a plate's front, 1 at its rear... they lap to the tip
    ridge = 4.4 * np.exp(-(A / 0.13) ** 2) * (1 - t * 0.55) + 1.6 * np.exp(-((B - 0.42) / 0.07) ** 2) * (1 - t)
    scale = 2.6 * (1 - k) * (1 - t) * (x < 78)
    on = (x > -5) & (x < JL) & (B < half) & (R < ro + ridge + scale) & (R > ro - th)
    knob = (x < 8) & (x > -8) & ((X - JH) ** 2 + (R - 30) ** 2 < 66) & (B < 0.6)
    on = on | knob
    n = noise3(m.g.shape, 9, 8)
    m.fill(on, HIDE)
    m.fill(on & (np.sin(A * 21 + n * 4) + (n - 0.5) * 1.6 > 0.55), HIDE2)
    m.fill(on & (n > 0.52) & ((B < 0.10) | (np.abs(B - 0.42) < 0.06)), SHEEN)
    outer = on & (R > ro + ridge + scale - 2.6) & (x < 78)
    m.fill(outer & (k < 0.09), BONE3)
    m.fill(outer & (k > 0.90), RIM)
    m.fill(outer & (k > 0.80) & (k < 0.9) & (n > 0.5), CRUST)
    inn = on & (R < ro - th * 0.5)
    m.fill(inn, GUM)
    m.fill(inn & (np.sin(x * 0.6 + B * 9) > 0.5), GUM2)
    face = on & (R < ro - th + 1.7) & (x > 9)
    vein = np.abs(B - 0.24 * (1 - t) - 0.05 * np.sin(x * 0.22))        # the fire runs up the inside, and forks
    m.fill(face & (B < 0.075) & (x < 80), DIM)
    m.fill(face & (vein < 0.045) & (x < 60), DIM)
    m.fill(face & (vein < 0.022) & (x < 52), HOT)
    m.fill(face & (B < 0.05) & (x < 74), HOT)
    m.fill(face & (B < 0.026) & (x < 66), GLOW)
    m.fill(on & (B > half - 0.05) & (R > ro - th * 0.52), BONE3)       # bone along its edges
    m.fill(on & (B > half - 0.03) & (R > ro - th * 0.40), BONE2)
    m.fill(on & (t > 0.76 + 0.1 * (n - 0.5)), BONE3)                   # and the last of it is all bone
    m.fill(on & (t > 0.83 + 0.1 * (n - 0.5)), BONE2)
    m.fill(on & (t > 0.90), BONE)
    rng = np.random.default_rng(81 + kind * 9)
    row_ = ((0.08, 0.21, 0.29, 0.47, 0.63), (0.13, 0.25, 0.42, 0.51))[kind]
    for i, w in enumerate(row_):                                       # hooks down its keel, swept back, no two alike
        r0 = 37.0 * (1 - w ** 2.3) ** 0.74 + 3.0
        g = (1.05 - 0.45 * w) * rng.uniform(0.6, 1.2)
        y = rng.uniform(-3.5, 3.5)
        up = rng.uniform(5.5, 9.0)
        o = np.array((w * JL + JH, y * 0.5, r0 + JZ))
        tube(m, [o + (4 * g, 0, -3), o + (0, 0, 4 * g), o + (-9 * g, y * 0.4, up * g), o + (-18 * g * rng.uniform(0.7, 1.15), y, (up + rng.uniform(-2, 1.5)) * g)], [4.6 * g, 3.8 * g, 2.3 * g, 0.5], OLD, n=18,
             cut=0.5 if rng.random() < 0.3 else 1.0, seed=i)
    for i, w in enumerate(np.linspace(0.10, 0.84, 10)):                # teeth, longest half way up
        r0 = 37.0 * (1 - w ** 2.3) ** 0.74 - 4.0 * (1 - w) ** 0.7 - 1.2
        for s in (-1, 1):
            if rng.random() < 0.09:                                    # one gone
                continue
            g = (0.95 + 0.95 * math.sin(w * math.pi)) * (1.0 if i % 2 else 0.72) * rng.uniform(0.7, 1.18)
            a = s * (0.745 - 0.12 * w - 0.12)
            p = np.array((w * JL + JH, math.sin(a) * r0, math.cos(a) * r0 + JZ))
            into = np.array((0.55, -math.sin(a) * 0.55, -math.cos(a)))
            reach = min(12.5 * g, r0 * 0.62)
            tube(m, [p - into * 2, p + into * reach * 0.5, p + into * reach + (2.0, 0, 0)], [2.4 * g, 1.8 * g, 0.4], [BONE2, BONE, BONE], n=11, cut=0.55 if rng.random() < 0.12 else 1.0, seed=i)
    worn(m, 360 + kind, 0.30)
    if broken:
        n = noise3(m.g.shape, 10, 12)
        cut = 40 + 14 * n + np.abs(Y) * 0.35
        m.fill(x > cut, 0)
        end = (m.g > 0) & (x > cut - 3.6)
        m.fill(end, GUM)
        m.fill(end & (n > 0.5), HOT)
        m.fill(end & (n > 0.62), GLOW)
        q = np.abs(noise3(m.g.shape, 13, 14) - 0.5)                     # cracks running back from the break
        m.fill((m.g > 0) & (q < 0.02) & (x > 12), DIM)
    return m


def tail():
    """The last length: the fan of scythes hinges at its end."""
    m = Body(78, 84, 84)
    X, A, R = polar(m)
    x = 36 - X                                                         # 0 at its front, growing to the tip
    t = np.clip(x / 70, 0, 1)
    B = np.abs(A)
    u = side_of(B)
    U = np.clip(np.abs(u), 0, 1)
    body = 29.0 * (1 - t) ** 0.72 + 5.0
    row = (x - 6.0 * (1 - U ** 1.7)) / 14.0
    k = row - np.floor(row)
    top = body + (2.6 * np.sqrt(1 - U ** 2) + 2.6 * k) * (1 - t * 0.7)
    on = (x > 0) & (x < 72) & (R < top)
    plates(m, X, A, R, on, x * 0 + 9, 5)
    m.fill(on & (k > 0.86) & (R > top - 2.4), BONE3)
    m.fill(on & (k > 0.92) & (U < 0.5) & (R > top - 2.4), BONE2)
    m.fill(on & (k < 0.09), RIM)
    m.fill(on & (B > BELLY), SKIN)
    m.fill(on & (B > BELLY) & (k < 0.16), SKIN2)
    lot = np.random.default_rng(64)
    for s in (-1, 1):
        for q, g in ((14, 0.8), (-4, 0.65)):
            horn(m, q, s * 0.8, 29.0 * (1 - (36 - q) / 70) ** 0.72 + 5, g, rng=lot)
    worn(m, 380, 0.32)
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


def blot():
    """Its blood in the sand: a flat splash, still glowing in the middle."""
    m = V.Model(26, 20, 4)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4.5, 88)
    r = np.sqrt((X / 11.0) ** 2 + (Y / 8.0) ** 2) + (n - 0.5) * 0.9
    r = np.broadcast_to(r, m.g.shape)
    top = np.broadcast_to(Z < 1.6, m.g.shape)
    m.fill(top & (r < 0.72), GUM)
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


PARTS = {"ring_%s" % q: (lambda q=q: ring(q)) for q in "abcdkx"}
PARTS.update({"head": head, "tusk": tusk, "scythe": scythe, "harpoon": harpoon, "frill": frill, "frill_x": lambda: frill(2, True), "frill_b": lambda: frill(1), "frill_c": lambda: frill(2),
              "tusk_x": lambda: tusk(True), "scythe_x": lambda: scythe(True),
         "jaw": jaw, "jaw_b": lambda: jaw(1), "jaw_x": lambda: jaw(0, True), "tail": tail, "spine_0": lambda: loose_spine(0), "spine_1": lambda: loose_spine(1)})
PARTS.update({"blade_%d" % k: (lambda k=k: blade(k)) for k in range(5)})
PARTS.update({"stone": stone, "blot": blot, "mount": mount, "bait": bait, "carcass": carcass})
for _k in range(2):
    for _s, _n in enumerate(("", "_c", "_r")):
        PARTS["slab_%d%s" % (_k, _n)] = lambda k=_k, s=_s: slab(k, s)
PARTS.update({"shard_%d" % k: (lambda k=k: shard(k)) for k in range(4)})


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args:
            continue
        m = make()
        m.soft = False
        m.book = "worm"
        if n.startswith(("slab", "bait", "carcass", "blot", "shard", "stone")):
            m.extra["true_shade"] = True
        g = m.g
        if n.startswith(("frill", "blade", "tusk", "scythe")):
            one_piece(g)
        for ax in range(3):                                            # nothing may be cut off at the edge of its box
            for side in (0, -1):
                if np.take(g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_gb_worm_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
