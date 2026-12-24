"""What the Thessil grow for you: Sprig, the Bloom pack, and what their work
puts in space and on their desk (godot/src/careers/thessil_jobs.gd,
factions/kith.gd). Colours: the "thessil" book. Run from the repo root:

    python3 art/voxel/pipeline/thessil_things.py [names or name starts]

| model | what |
|---|---|
| vx_bot_sprig, _walk0..3, _look0..1, _cheer0..1, _work0..1, _blink | the companion: a pack animal grown from a seed, on four root legs, two baskets |
| vx_th_bloom0..3 | the Bloom pack: shut as you carry it, then planted and opening |
| vx_th_graft0..2 | the Mender graft on its steel plate: a cutting, rooted, grown |
| vx_thessil_boat | the little boat their healers and growers fly |
| vx_th_rock0..2 | a dead rock, the same rock with a seed in it, and in leaf |
| vx_th_seed | a winged seed on its way to one |
| vx_th_wander0..2 | a ripe seed pod that has wandered off, its sails swaying |
| vx_th_fold | the nursery: a ring of trellis with lamps, open at the front |
| vx_th_garden, _top | a garden in space: beds under copper ribs, in two slabs |
| vx_th_blight0..1 | a clot of blight, breathing |
| vx_th_desk, vx_th_glasshouse, vx_th_pot, _v2 | their envoy's place in the quarter |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
from finer import mat_id  # noqa: E402

TAU = 2 * math.pi


def model(x, y, z):
    m = finer.Model(x, y, z)
    m.book = "thessil"
    m.soft = False
    return m


def grid(m):
    return np.broadcast_arrays(*m._grid())


def splat(m, p, mat):
    """Set the cells these points (N x 3, world voxels) fall in."""
    i = np.floor((np.asarray(p, float) + (m.sx / 4.0, m.sy / 4.0, 0.0)) * 2).astype(int)
    ok = ((i >= 0) & (i < (m.sx, m.sy, m.sz))).all(axis=1)
    i = i[ok]
    m.g[i[:, 0], i[:, 1], i[:, 2]] = mat[ok] if isinstance(mat, np.ndarray) else mat_id(mat)


def leaf(m, a, b, w, mats=("th_deep", "th_deep2", "th_lime"), tip=None, lift=0.0, thick=1, side=None, full=0.42):
    """A leaf from its stem a to its point b, w to each side, arched up by lift.
    mats: blade, shade between the veins, rib. full: where along it is widest."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = max(8, int(np.linalg.norm(b - a) * 5))
    d = (b - a) / max(np.linalg.norm(b - a), 1e-6)
    s = np.cross(d, (0, 0, 1.0)) if side is None else np.asarray(side, float)
    s = s / max(np.linalg.norm(s), 1e-6)
    up = np.cross(s, d)
    k = max(3, int(w * 5))
    t, u = np.meshgrid(np.linspace(0, 1, n), np.linspace(-1, 1, 2 * k + 1), indexing="ij")
    wide = np.where(t < full, np.sin(np.minimum(t / full, 1) * math.pi / 2) ** 0.7, np.clip(np.cos((t - full) / (1 - full) * math.pi / 2), 0, 1) ** 0.8) * w
    p = a + (b - a) * t[..., None] + s * (u * wide)[..., None] + up * (np.sin(t * math.pi) * lift - np.abs(u) * 0.12 * wide)[..., None]
    vein = np.mod(t * n / 7.0 - np.abs(u) * 1.1, 1.0) < 0.3
    c = np.where(vein, mat_id(mats[1]), mat_id(mats[0]))
    c = np.where(np.abs(u) * wide < 0.42, mat_id(mats[2]), c)
    if tip:
        c = np.where(t > 0.84, mat_id(tip), c)
    for q in range(thick):
        splat(m, (p - up * 0.45 * q).reshape(-1, 3), c.reshape(-1))


def ball(m, c, r, mat, squash=1.0):
    x, y, z = grid(m)
    m.fill((x - c[0]) ** 2 + (y - c[1]) ** 2 + ((z - c[2]) / squash) ** 2 < r * r, mat)


def line(m, pts, r, mat, r2=None):
    n = len(pts) - 1
    r2 = r if r2 is None else r2
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        m.bar(p, q, r + (r2 - r) * i / n, mat, r2=r + (r2 - r) * (i + 1) / n)


def flower(m, c, r, n=6, lift=0.35, open_=1.0, turn=0.0, mats=("th_petal", "th_petal2", "th_bloom"), end=None):
    """Petals round a lit heart. open_ 0 (a bud) .. 1 (flat out)."""
    c = np.asarray(c, float)
    for i in range(n):
        a = turn + TAU * i / n
        o = np.array((math.cos(a), math.sin(a), 0.0))
        tip = c + o * r * (0.25 + 0.75 * open_) + (0, 0, r * (1.15 - 0.95 * open_))
        leaf(m, c + o * 0.6, tip, r * 0.42, (mats[0], mats[1], mats[0]), end, lift=-r * lift * open_, side=(-o[1], o[0], 0), full=0.6)
    ball(m, c + (0, 0, 0.5), max(0.9, r * 0.24), mats[2])


# ================================================================ Sprig


def sprig(pose="", k=0):
    """A seed that learned to walk: root legs, a mossy back between two baskets,
    a long gentle head that noses about, fronds where a mane would be."""
    m = model(46, 26, 29)
    x, y, z = grid(m)
    ay = np.abs(y)
    hop = 0.5 if pose == "walk" and k % 2 else 0.0
    cz = 9.6 + hop
    # legs: two joints and a root foot, crossing pairs
    for i, (lx, s) in enumerate(((5.4, 1), (5.4, -1), (-6.0, 1), (-6.0, -1))):
        up = fwd = 0.0
        if pose == "walk":
            ph = TAU * (k / 4.0 + (0.0 if i in (0, 3) else 0.5))
            up, fwd = max(0.0, math.sin(ph)) * 2.0, math.cos(ph) * 2.2
        hip = (lx * 0.9, s * 3.0, cz - 1.0)
        knee = (lx + (0.9 if lx > 0 else -1.6) + fwd * 0.4, s * 4.5, 5.0 + up * 0.6 + hop)
        foot = (lx + (0.3 if lx > 0 else -0.2) + fwd, s * 4.6, 1.0 + up)
        m.bar(hip, knee, 1.9, "th_bark", r2=1.3)
        m.bar(knee, foot, 1.25, "th_bark", r2=0.95)
        m.bar((knee[0], knee[1] + s * 0.7, knee[2] + 0.5), (foot[0], foot[1] + s * 0.5, foot[2] + 1), 0.55, "th_bark2")
        for q in (-0.7, 0.1, 0.9):
            m.bar(foot, (foot[0] + math.cos(q) * 2.2, foot[1] + s * 0.4 + math.sin(q) * 1.6, 0.5 + up), 0.65, "th_bark2", r2=0.4)
    # body: a long husk, pale under, moss over the back
    r = (x / 9.4) ** 2 + (y / 4.7) ** 2 + ((z - cz) / 4.3) ** 2
    lump = finer.noise3(m.g.shape, 5, 7)
    m.fill(r < 1, "th_bark")
    m.fill((r < 1) & (np.mod(x * 0.42 + ay * 0.12, 1) < 0.2) & (z < cz + 2), "th_bark2")
    m.fill((r < 1) & (z < cz - 2.2), "th_oat2")
    back = (r < 1.12 + lump * 0.28) & (z > cz + 1.4 + lump * 1.2) & (r > 0.7)
    m.fill(back, "th_deep")
    m.fill(back & (lump > 0.55), "th_lime2")
    m.fill(back & (lump < 0.32), "th_deep2")
    # baskets either side, woven, on a strap of copper over the back
    m.fill((np.abs(x + 1.2) < 0.8) & (r < 1.38) & (r > 0.95) & (z > cz - 1), "th_copper")
    for s in (-1, 1):
        q = (np.abs(x + 1.4) / 4.0) ** 3 + ((y - s * 6.0) / 2.3) ** 4 < 1
        b = q & (z > cz - 2.8) & (z < cz + 1.4)
        weave = np.mod(np.floor((x + 40) / 1.0) + np.floor(z / 1.0), 2) < 1
        m.fill(b, "th_oat2")
        m.fill(b & weave, "th_terra")
        m.fill(q & (np.abs(z - cz - 1.4) < 0.3), "th_terra2")
        m.fill((np.abs(x + 1.4) < 3.0) & (np.abs(y - s * 6.0) < 1.5) & (z > cz + 0.8) & (z < cz + 1.7), "th_bark2")
        for j, (fx, c) in enumerate(((-3.6, "th_lime2"), (-1.6, "th_petal"), (0.4, "th_terra"), (-0.6, "th_lime"))):
            ball(m, (fx + 0.5 * s, s * 6.0 + (0.6 if j % 2 else -0.5), cz + 1.9), 0.95, c)
        leaf(m, (-3.0, s * 6.0, cz + 1.8), (-5.6, s * 7.6, cz + 4.4), 0.9, ("th_lime", "th_lime2", "th_lime"), None, 0.5, 1)
    # tail: a curl of fern
    wag = {"cheer": 1.6 * (1 if k else -1), "walk": 0.8 * (1 if k in (1, 2) else -1)}.get(pose, 0.3)
    leaf(m, (-8.4, 0, cz + 0.5), (-15.0, wag * 1.6, cz + 5.5), 2.1, ("th_deep", "th_deep2", "th_copper"), "th_petal", 1.0, 2)
    leaf(m, (-8.4, 0.6, cz), (-13.6, 3.2 + wag, cz + 1.8), 1.5, ("th_lime2", "th_deep2", "th_copper"), None, 0.8, 2)
    leaf(m, (-8.4, -0.6, cz), (-13.6, -3.2 + wag, cz + 1.8), 1.5, ("th_lime2", "th_deep2", "th_copper"), None, 0.8, 2)
    # neck and head, turned as one
    yaw = {0: 0.7, 1: -0.7}[k] if pose == "look" else 0.0
    down = {"work": -5.6 + 0.6 * k, "cheer": 1.6, "walk": -0.4}.get(pose, 0.0)
    c, s_ = math.cos(yaw), math.sin(yaw)
    hx0, hz = 12.2, cz + 5.2 + down
    m.bar((7.0, 0, cz + 0.6), (hx0 - 1.0, 0, hz - 0.6), 2.7, "th_bark", r2=2.2)
    X, Y = (x - hx0) * c + y * s_, -(x - hx0) * s_ + y * c
    skull = (X / 4.0) ** 2 + (Y / 3.7) ** 2 + ((z - hz) / 3.2) ** 2 < 1
    snout = ((X - 3.2) / 3.4) ** 2 + (Y / 2.7) ** 2 + ((z - hz + 1.0) / 2.0) ** 2 < 1
    head = skull | snout
    m.fill(head, "th_lime2")
    m.fill(head & (lump > 0.62), "th_deep")
    m.fill(head & (z < hz - 1.3), "th_cream2")
    m.fill(snout & (X > 5.6), "th_terra2")
    m.fill(snout & (X > 3.0) & (np.abs(z - hz + 1.6) < 0.27), "th_dark2")
    for s in (-1, 1):
        e = np.sqrt((X - 1.5) ** 2 + (Y - s * 2.6) ** 2 + (z - hz - 1.7) ** 2)
        m.fill(e < 1.75, "th_deep2")
        if pose == "blink":
            m.fill((e < 1.85) & (Y * s + 0.5 * X > 3.2) & (np.abs(z - hz - 1.5) < 0.3), "th_dark2")
        else:
            m.fill((e < 1.85) & (Y * s + 0.5 * X > 3.2), "th_eye")
            m.fill((e < 1.95) & (Y * s + 0.5 * X > 3.5) & (np.hypot(X - 2.4, (Y - s * 3.6) * 0.8) < 1.15) & (np.abs(z - hz - 1.7) < 0.95), "dark")
    at = lambda px, py, pz: (hx0 + px * c - py * s_, px * s_ + py * c, hz + pz)  # noqa: E731
    perk = {"cheer": 2.2, "walk": -0.8, "work": 0.4}.get(pose, 0.0)
    for s in (-1, 1):          # long leaf ears
        leaf(m, at(-2.2, s * 2.2, 1.0), at(-5.4, s * 7.4, 0.8 + perk), 1.4, ("th_deep", "th_deep2", "th_lime"), "th_petal", 0.8, 2)
    leaf(m, at(-2.0, 0, 2.4), at(-6.4, 0, 6.4 + perk * 0.6), 1.2, ("th_lime", "th_lime2", "th_copper"), "th_petal", 0.5, 2, side=(s_, c, 0))
    for s in (-1, 1):          # feelers it finds things with
        t = at(8.4, s * 1.8, 0.2 + (0.8 if pose in ("work", "look") else 0.0))
        m.bar(at(5.8, s * 0.8, -0.2), t, 0.4, "th_lime")
        ball(m, t, 0.8, "th_bloom")
    # one flower rides on its back
    flower(m, (3.6, 0, cz + 4.8), 1.9, 5, 0.3, 1.0 if pose == "cheer" else 0.75)
    m.extra["facing"] = "+x"
    m.extra["eye_z"] = 14
    m.anchor("lights", 9, 0)
    return m


# =========================================================== the Bloom pack


def bloom(stage=0):
    """stage 0: shut, a bud in a copper-bound gourd. 1..3: planted, opening."""
    m = model(34, 34, 26)
    x, y, z = grid(m)
    q = np.hypot(x, y)
    a = np.arctan2(y, x)
    prof = np.interp(z, [0, 1, 4, 8, 10.4, 11.4], [3.4, 4.4, 5.4, 4.8, 3.9, 3.7])
    pot = (q < prof) & (z < 11.4)
    m.fill(pot, "th_bark")
    m.fill(pot & (np.mod(a * 14 / TAU, 1) < 0.16), "th_bark2")
    for h, w in ((2.0, 0.5), (8.6, 0.5), (11.0, 0.45)):
        m.fill((q < prof + 0.55) & (np.abs(z - h) < w), "th_copper")
    front = pot & (x > 3) & (((np.abs(y) < 0.8) & (np.abs(z - 5.3) < 2.3)) | ((np.abs(y) < 2.3) & (np.abs(z - 5.3) < 0.8)))
    m.fill(front, "th_bloom")
    m.fill((q < 3.2) & (z > 9.4) & (z < 11.6), "th_bark2")
    m.bar((-3.9, -3.0, 9.0), (-5.4, 0, 12.4), 0.6, "th_terra")      # the strap you carry it by
    m.bar((-3.9, 3.0, 9.0), (-5.4, 0, 12.4), 0.6, "th_terra")
    if stage:      # roots take hold
        for i in range(7):
            b = TAU * i / 7 + 0.2
            r = 5.4 + 1.4 * stage + (i % 3) * 0.8
            line(m, [(math.cos(b) * 4, math.sin(b) * 4, 2.6), (math.cos(b) * r * 0.75, math.sin(b) * r * 0.75, 1.6), (math.cos(b + 0.25) * r, math.sin(b + 0.25) * r, 0.5)], 0.9, "th_bark", 0.45)
    o = (0.0, 0.3, 0.7, 1.0)[stage]
    for i in range(6):          # green outside the petals
        b = TAU * (i + 0.5) / 6
        l_ = 5.0 + 5.2 * o
        leaf(m, (math.cos(b) * 2.6, math.sin(b) * 2.6, 10.8), (math.cos(b) * l_, math.sin(b) * l_, 13.4 - 2.2 * o), 1.5 + 0.5 * o, ("th_deep", "th_deep2", "th_lime"), None, 0.9, 2)
    if stage == 0:
        m.fill((q < np.interp(z, [11, 13, 16, 19, 20.5], [2.4, 3.4, 3.0, 1.4, 0.0])) & (z > 11) & (z < 20.5), "th_petal")
        tw = np.mod(a * 3 / TAU * 2 + z * 0.16, 1)
        m.fill((q < np.interp(z, [11, 13, 16, 19, 20.5], [2.4, 3.4, 3.0, 1.4, 0.0])) & (z > 11) & (z < 20.5) & (tw < 0.2), "th_petal2")
        m.fill((q < 1.3) & (z > 18.4) & (z < 20.5), "th_cream")
    else:
        flower(m, (0, 0, 11.6), 5.4 + 4.6 * o, 8, 0.12, 0.25 + 0.65 * o, 0.2, ("th_petal", "th_petal2", "th_petal2"), "th_cream2")
        flower(m, (0, 0, 12.6), 3.6 + 2.6 * o, 6, 0.12, 0.1 + 0.55 * o, 0.0, ("th_petal2", "th_petal", "th_petal2"))
        ball(m, (0, 0, 13.6), 1.4 + 0.9 * o, "th_eye" if stage < 3 else "th_bloom")
    return m


def graft(stage=2):
    """The Mender graft: a gourd that took root through a hole in a steel
    mounting plate (the plate is oruun.py mount()). stage 0: a cutting, 1:
    rooted, 2: grown, with its light open."""
    m = model(26, 26, 24)
    x, y, z = grid(m)
    edge = np.maximum(np.maximum(np.abs(x), np.abs(y)), (np.abs(x) + np.abs(y)) * 0.68)
    m.fill((edge < 11.4) & (z < 2.6), "gunmetal2")
    m.fill((edge < 11.4) & (edge > 10.6) & (z > 0.6) & (z < 2.0), "steel2")
    m.fill((edge < 10.6) & (z < 3.0), "steel2")
    m.fill((edge < 10.0) & (z > 2.4) & (z < 3.0), "gunmetal")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.fill((np.hypot(x - sx * 7.3, y - sy * 7.3) < 1.0) & (z < 3.5), "steel")
    hole = np.hypot(x, y + 0.6) < 4.9 + 0.5 * np.sin(np.arctan2(y, x) * 5)
    m.fill(hole & (z > 1.4) & (z < 3.0), "empty")
    lump = finer.noise3(m.g.shape, 4, 23)
    moss = hole & (z < 1.6 + lump * 1.6)
    m.fill(moss, "th_deep2")
    m.fill(moss & (lump > 0.52), "th_lime2")
    m.fill(moss & (lump > 0.66), "th_lime")
    k = (0.45, 0.75, 1.0)[stage]
    for i in range((3, 6, 8)[stage]):          # roots over the rim and down into the steel
        b = TAU * i / (3, 6, 8)[stage] + 0.35
        r = (6.2 + (i % 3) * 0.9) * k
        a = (math.cos(b), math.sin(b))
        line(m, [(a[0] * 2.4 * k, a[1] * 2.4 * k, 7.4 * k), (a[0] * r * 0.72, a[1] * r * 0.72, 5.4 * k + 0.8), (math.cos(b + 0.14) * r, math.sin(b + 0.14) * r, 3.2)], 1.25 * k, "th_terra", 0.6)
    cz = 9.4 * k + 0.6
    r3 = np.sqrt((x / (4.6 * k)) ** 2 + (y / (4.6 * k)) ** 2 + ((z - cz) / (5.4 * k)) ** 2)
    body = r3 < 1
    m.fill(body, "th_deep")
    m.fill(body & (np.mod(np.arctan2(y, x) * 8 / TAU, 1) < 0.2), "th_deep2")
    top = cz + 4.4 * k
    for ring, n, l_, h in ((0, 6, 8.6, 0.6), (1, 5, 6.4, 2.4)):
        for i in range(n if stage else 3):
            b = TAU * (i + 0.5 * ring) / n + 0.3
            o = np.array((math.cos(b), math.sin(b)))
            leaf(m, (o[0] * 1.6 * k, o[1] * 1.6 * k, top - 1.6 + ring * k), (o[0] * l_ * k, o[1] * l_ * k, top + h * k), 1.3 * k, ("th_lime2", "th_deep2", "th_lime") if i % 2 else ("th_deep", "th_deep2", "th_lime"), "th_lime", 0.8, 2)
    ball(m, (2.6 * k, -3.4 * k, cz + 1.6), 1.1 * k, "th_lime")      # a side bud
    if stage:
        ball(m, (0, 0, top + 1.7 * k), 2.7 * k, "th_petal2" if stage == 1 else "th_petal")
        if stage == 2:
            ball(m, (0.4, -0.9, top + 3.3), 1.3, "fire_white")
    return m


# ================================================================ in space


def boat():
    """Six metres of grown hull: a husk of bark and copper with a leaf roof, a
    round window, two short leaf vanes and a pink engine."""
    m = model(86, 74, 34)
    x, y, z = grid(m)
    ay = np.abs(y)
    prof = np.interp(x, [-31, -26, -12, 6, 20, 30, 35], [6.0, 8.6, 11.6, 12.0, 9.6, 5.0, 0.5])
    hi = np.interp(x, [-31, -26, -12, 6, 20, 30, 35], [5.0, 7.6, 9.8, 10.0, 8.0, 4.4, 0.5])
    cz = 13.0
    r = (ay / prof) ** 2.3 + (np.abs(z - cz) / hi) ** 2.3
    hull = (r < 1) & (x > -31) & (x < 35)
    lump = finer.noise3(m.g.shape, 9, 3)
    m.fill(hull, "th_terra")
    m.fill(hull & (lump > 0.62), "th_terra2")
    plank = np.mod(np.arctan2(z - cz, ay) * 5.2 + 0.2, 1)
    m.fill(hull & (plank < 0.13), "th_bark2")                              # strakes
    m.fill(hull & (z < cz - 4), "th_bark")
    m.fill(hull & (z < cz - 4) & (plank < 0.13), "th_bark2")
    for q in (-26, -14, 12, 24):
        m.fill((r < 1.13) & (np.abs(x - q) < 1.0), "th_copper")
        m.fill((r < 1.13) & (np.abs(x - q) < 0.4), "th_copper2")
    # the leaf roof: scales lapping back over the shoulders
    roof = (r < 1.16) & (r > 0.72) & (z > cz + 2.0 + ay * 0.10) & (x > -24) & (x < 8)
    u = np.mod(x / 6.4 + np.abs(np.mod(y / 6.0, 1) - 0.5) * 1.2, 1)
    m.fill(roof, "th_deep")
    m.fill(roof & (u < 0.22), "th_dark")
    m.fill(roof & (u > 0.84), "th_lime2")
    # window over the bow
    win = (r < 1.05) & (r > 0.6) & (x > 13.4) & (x < 22.6) & (z > cz + 1.6)
    m.fill(win, "glass")
    m.fill(win & (ay < 0.6), "th_copper")
    m.fill((r < 1.12) & (r > 0.6) & (z > cz + 1.0) & (np.abs(np.abs(x - 18) - 5.0) < 0.6), "th_copper")
    # keel lamp and a healer's flower on each flank
    m.fill((r < 1.08) & (r > 0.8) & (np.abs(z - cz + 4.6) < 0.6) & (np.mod(x, 8) < 3) & (x > -22) & (x < 22), "th_bloom")
    m.fill((np.hypot(x + 4, (z - cz + 0.4)) < 3.0) & (r < 1.12) & (r > 0.7) & (ay > 8), "th_cream")
    m.fill((np.hypot(x + 4, (z - cz + 0.4)) < 3.0) & (r < 1.16) & (r > 0.7) & (ay > 8) & ((np.abs(x + 4) < 0.8) | (np.abs(z - cz + 0.4) < 0.8)), "th_bloom")
    # vanes: a pair each side, a small one on the tail
    for s in (-1, 1):
        leaf(m, (2, s * 10, cz + 1), (-15, s * 33, cz + 5), 6.4, ("th_deep", "th_deep2", "th_copper"), "th_lime", 2.6, 3)
        leaf(m, (-20, s * 7, cz), (-35, s * 20, cz - 1), 4.4, ("th_deep2", "th_dark", "th_copper"), "th_lime2", 1.6, 3)
        m.bar((3, s * 8, cz), (0, s * 13, cz + 1.4), 1.8, "th_copper", r2=1.2)
        m.bar((25, s * 5, cz - 3), (34, s * 9.5, cz - 5), 1.4, "th_bark", r2=0.9)     # arms it holds on with
        m.bar((34, s * 9.5, cz - 5), (40, s * 5, cz - 5.4), 0.95, "th_copper", r2=0.5)
        m.dot(-34.4, s * 19.5, cz - 0.6, "lamp_green" if s < 0 else "lamp_red", 0.8)
    leaf(m, (-19, 0, cz + 8), (-34, 0, cz + 18), 4.0, ("th_deep", "th_deep2", "th_copper"), "th_petal", 1.0, 3, side=(0, 1, 0))
    # engine: a trumpet flower in copper
    d = np.hypot(y, z - cz)
    m.fill((x < -29) & (x > -36) & (d < 4.2 + (-29 - x) * 0.35) & (d > 3.0 + (-29 - x) * 0.3), "th_copper")
    m.fill((x < -29.5) & (x > -36) & (d < 3.2 + (-29 - x) * 0.3) & (d > 2.2), "th_petal2")
    m.fill((x < -30) & (x > -33) & (d < 2.6), "th_bloom")
    m.extra["facing"] = "+x"
    m.anchor("engine", -36, 0)
    m.anchor("lights", 34, 0)
    return m


def rock(stage):
    m = model(74, 68, 58)
    x, y, z = grid(m)
    n1, n2 = finer.noise3(m.g.shape, 26, 11), finer.noise3(m.g.shape, 8, 12)
    r = np.sqrt((x / 29) ** 2 + (y / 25) ** 2 + ((z - 23) / 18) ** 2)
    dent = 0.32 * np.exp(-(((x - 4) / 12) ** 2 + ((y + 2) / 11) ** 2 + ((z - 41) / 9) ** 2))
    s = 0.72 + 0.42 * n1 + 0.10 * n2 - dent
    body = r < s
    m.fill(body, "rock2")
    skin = body & (r > s - 0.10)
    m.fill(skin & (n2 > 0.62), "th_bark")
    m.fill(skin & (n2 < 0.3), "th_bark2")
    if stage == 0:
        return m
    rng = np.random.default_rng(4)
    top = np.where(body.any(axis=2), body.shape[2] - 1 - np.argmax(body[:, :, ::-1], axis=2), -1)

    def ground(px, py):
        i, j = int((px + m.sx / 4) * 2), int((py + m.sy / 4) * 2)
        return top[i, j] / 2.0 if 0 <= i < m.sx and 0 <= j < m.sy and top[i, j] > 30 else None
    # roots run out over it from the hollow, and moss follows them
    c = (4.0, -2.0)
    reach = 13.0 if stage == 1 else 27.0
    moss = skin & (z > 22) & (np.hypot(x - c[0], y - c[1]) < reach * (0.5 + 0.75 * n2) * (0.45 if stage == 1 else 1.0))
    m.fill(moss, "th_deep2")
    m.fill(moss & (n2 > 0.5), "th_deep")
    m.fill(moss & (n2 > 0.64), "th_lime2")
    for i in range(6 if stage == 1 else 10):
        a, px, py = TAU * i / (6.0 if stage == 1 else 10.0) + 0.3, c[0], c[1]
        for q in range(int(reach)):
            a += rng.uniform(-0.25, 0.25)
            px, py = px + math.cos(a), py + math.sin(a)
            h = ground(px, py)
            if h is None:
                break
            ball(m, (px, py, h + 0.3), 1.3 - 0.9 * q / reach, "th_terra" if q < 5 else "th_bark")
    h0 = ground(*c) or 36.0
    if stage == 1:
        m.bar((c[0], c[1], h0), (c[0] + 0.6, c[1], h0 + 6), 0.9, "th_lime2")
        for a in (0.4, 2.5, 4.4):
            leaf(m, (c[0] + 0.5, c[1], h0 + 4), (c[0] + math.cos(a) * 7, c[1] + math.sin(a) * 7, h0 + 7.5), 2.2, ("th_lime", "th_lime2", "th_cream"), None, 1.4, 2)
        ball(m, (c[0] + 0.6, c[1], h0 + 7), 1.2, "th_bloom")
        return m
    # in leaf: one bent tree, ferns and flowers in its shade
    trunk = [(c[0], c[1], h0 - 1), (c[0] - 2, c[1], h0 + 5), (c[0] - 1, c[1] + 1, h0 + 10), (c[0] + 2, c[1] + 1, h0 + 14)]
    line(m, trunk, 2.4, "th_bark", 1.3)
    for i in range(11):
        a = i * 2.4
        b = trunk[3] if i % 3 else trunk[2]
        l_ = 11 + (i % 4) * 1.6
        leaf(m, b, (b[0] + math.cos(a) * l_, b[1] + math.sin(a) * l_, b[2] + 1.5 - (i % 3) * 2.2), 3.4,
             [("th_deep", "th_deep2", "th_lime"), ("th_lime2", "th_deep2", "th_lime"), ("th_deep", "th_dark", "th_copper")][i % 3], "th_petal" if i % 4 == 0 else None, 2.6, 2)
    for i in range(26):
        a, d = rng.uniform(0, TAU), rng.uniform(7, 24)
        px, py = c[0] + math.cos(a) * d, c[1] + math.sin(a) * d * 0.85
        h = ground(px, py)
        if h is None:
            continue
        if i % 4 == 0:
            m.bar((px, py, h), (px, py, h + 2.2), 0.5, "th_lime2")
            flower(m, (px, py, h + 2.4), 2.3, 5, 0.3, 0.9, a)
        else:
            for q in range(4):
                b = a + q * TAU / 4
                leaf(m, (px, py, h), (px + math.cos(b) * 4, py + math.sin(b) * 4, h + 2.6), 1.1, (("th_deep", "th_deep2", "th_lime"), ("th_lime2", "th_deep2", "th_lime"))[i % 2], None, 1.2, 1)
    return m


def seed():
    m = model(26, 22, 14)
    ball(m, (5, 0, 6), 2.6, "th_copper")
    ball(m, (6, 0, 6.4), 1.8, "th_bloom")
    leaf(m, (4, 0.8, 6), (-10, 7, 7.5), 2.6, ("th_lime", "th_lime2", "th_cream"), None, 1.0, 2)
    leaf(m, (4, -0.8, 6), (-10, -7, 7.5), 2.6, ("th_lime", "th_lime2", "th_cream"), None, 1.0, 2)
    m.extra["facing"] = "+x"
    return m


def wander(k):
    """A seed pod as big as a shuttle, ripe and off on its own."""
    m = model(72, 72, 40)
    x, y, z = grid(m)
    cz = 17
    r = np.sqrt((x / 13.5) ** 2 + (y / 9.5) ** 2 + ((z - cz) / 9) ** 2)
    a = np.arctan2(z - cz, y)
    rib = np.abs(np.mod(a * 8 / TAU, 1) - 0.5)
    husk = r < 1.0 - 0.10 * (rib < 0.12)
    m.fill(husk, "th_oat")
    m.fill(husk & (finer.noise3(m.g.shape, 6, 5) > 0.6), "th_oat2")
    m.fill(husk & (rib > 0.40), "th_terra")
    m.fill(husk & (rib < 0.12), "th_bloom")               # lit seams: it is ripe
    m.fill(husk & (x > 10.5), "th_copper")
    m.fill(husk & (x < -10), "th_deep2")
    sw = (0.0, 1.0, -1.0)[k]
    for i, (b, l_, w) in enumerate(((2.25, 30, 6.4), (-2.25, 30, 6.4), (1.45, 23, 5.0), (-1.45, 23, 5.0))):
        s = 1 if b > 0 else -1
        b += 0.11 * sw * s
        leaf(m, (-6 if i < 2 else 2, s * 6, cz + 4), (math.cos(b) * l_, math.sin(b) * l_, cz + 9 + 2.4 * sw), w,
             ("th_deep", "th_deep2", "th_copper") if i < 2 else ("th_lime2", "th_deep2", "th_copper"), "th_petal", 4.0, 2)
    for i in range(5):                                   # roots trail behind
        q = (i - 2) * 2.0
        line(m, [(-11, q * 0.7, cz - 1), (-18, q * 1.3 + sw * 0.6, cz - 3), (-25, q * 1.5 - sw, cz - 2), (-31 + abs(q), q * 2 + sw * 1.5, cz - 4)], 0.9, "th_terra", 0.4)
    m.extra["facing"] = "+x"
    return m


def fold():
    """The nursery: a hoop of trellis lying flat in space, open at the front (+x)."""
    m = model(178, 178, 21)
    x, y, z = grid(m)
    d, a = np.hypot(x, y), np.arctan2(y, x)
    shut = np.abs(a) > 0.5
    ring = (np.hypot(d - 80, z - 9) < 3.0) & shut
    m.fill(ring, "th_bark")
    m.fill(ring & (np.mod(a * 40 / TAU + z * 0.12, 1) < 0.3), "th_bark2")
    m.fill((np.hypot(d - 80, z - 9) < 3.6) & shut & (np.mod(a * 20 / TAU, 1) < 0.06), "th_copper")
    m.fill((np.hypot(d - 71, z - 6) < 1.2) & shut, "th_copper2")
    for i in range(44):
        b = 0.5 + (TAU - 1.0) * (i + 0.5) / 44
        c, s = math.cos(b), math.sin(b)
        m.bar((71 * c, 71 * s, 6), (80 * c, 80 * s, 9), 0.7, "th_copper")
        t = b + 0.14 * (1 if i % 2 else -1)
        l_ = 13 if i % 3 else 17
        leaf(m, (80 * c, 80 * s, 11), ((80 - l_) * math.cos(t), (80 - l_) * math.sin(t), 13), 4.0, (("th_deep", "th_deep2", "th_lime"), ("th_lime2", "th_deep2", "th_copper"), ("th_deep2", "th_dark", "th_lime2"))[i % 3], None, 2.0, 1)
        if i % 5 == 2:
            flower(m, (78 * c, 78 * s, 12.6), 4.4, 6, 0.2, 0.85, b)
    for s in (-1, 1):                                    # two lamp posts mark the way in
        c, q = 80 * math.cos(0.5), s * 80 * math.sin(0.5)
        ball(m, (c, q, 9), 4.6, "th_copper")
        m.bar((c, q, 12), (c, q, 16), 1.0, "th_bark")
        ball(m, (c, q, 17.6), 2.8, "th_bloom")
    return m


GARDEN_CUT = 25          # world voxels: a sheet can't hold its full height (thessil_jobs.gd GARDEN_CUT)


def part(m, z0, z1):
    """The slab of a model between two heights, set down on the ground."""
    m.g = m.g[:, :, int(z0 * 2):int(z1 * 2)].copy()
    m.sz = m.g.shape[2]
    return m


def garden():
    """Beds of food and medicine under copper ribs, on a keel of bark."""
    m = model(150, 78, 60)
    x, y, z = grid(m)
    ay = np.abs(y)
    w = np.interp(np.abs(x), [0, 40, 60, 68], [24, 22, 14, 3])
    d = np.interp(np.abs(x), [0, 40, 60, 68], [17, 15, 9, 3])
    hull = (np.abs(x) < 68) & ((ay / w) ** 2.4 + (np.clip(20 - z, 0, None) / d) ** 2.4 < 1) & (z < 20)
    lump = finer.noise3(m.g.shape, 8, 9)
    m.fill(hull, "th_terra2")
    m.fill(hull & (np.mod(z + lump, 3.6) < 0.7), "th_bark2")
    m.fill(hull & (z > 17.4), "th_copper")
    soil = hull & (ay < w - 2.4) & (np.abs(x) < 62) & (z > 17.4)
    m.fill(soil & (z > 18.2), 0)
    m.fill(soil & (z < 19), "th_bark2")
    path = soil & ((ay < 1.8) | (np.abs(np.abs(x) - 21) < 1.6)) & (z < 19)
    m.fill(path, "th_oat2")
    rng = np.random.default_rng(8)
    kinds = [("th_deep", "th_deep2", "th_lime"), ("th_lime", "th_lime2", "th_cream"), ("th_teal", "th_teal2", "th_lime"), ("th_lime2", "th_deep2", "th_copper")]
    for bx in range(3):
        for s in (-1, 1):
            x0, kind = -42 + 42 * bx, kinds[(bx * 2 + (s > 0)) % 4]
            for i in np.arange(-16.5, 17, 5.5):
                for j in (6.0, 12.5):
                    px, py = x0 + i + rng.uniform(-1, 1), s * j + rng.uniform(-0.8, 0.8)
                    if abs(py) > np.interp(abs(px), [0, 40, 60, 68], [24, 22, 14, 3]) - 4.5:
                        continue
                    h = 18.6
                    up = rng.uniform(3.5, 6.5)
                    for q in range(5):
                        b = q * TAU / 5 + px
                        leaf(m, (px, py, h), (px + math.cos(b) * 4.4, py + math.sin(b) * 4.4, h + up), 1.4, kind, None, 1.6, 1)
                    if (bx + int(i * 2)) % 3 == 0:
                        flower(m, (px, py, h + up + 1), 2.6, 5, 0.3, 0.9, px)
                    elif rng.random() < 0.4:
                        ball(m, (px, py, h + up * 0.7), 1.3, "th_eye" if s > 0 else "th_petal")
    line(m, [(0, 0, 18), (-2, 0, 27), (1, 1, 34)], 2.6, "th_bark", 1.6)              # the old tree in the middle
    for i in range(14):
        a = i * 2.4
        l_ = 13 + (i % 4) * 2
        leaf(m, (0, 0, 33 + i % 3), (math.cos(a) * l_, math.sin(a) * l_, 35 - (i % 3) * 3), 4.0, kinds[i % 2 * 3], "th_petal" if i % 5 == 0 else None, 3.6, 2)
    for q in (-58, -40, -21, 21, 40, 58):               # the ribs
        rw = float(np.interp(abs(q), [0, 40, 60, 68], [24, 22, 14, 3]))
        pts = [(q, math.cos(b) * rw, 18 + math.sin(b) * rw * 1.05) for b in np.linspace(0, math.pi, 15)]
        line(m, pts, 1.15, "th_copper")
        for s in (-1, 1):
            ball(m, (q, s * rw, 18), 2.0, "th_copper2")
        ball(m, (q, 0, 18 + rw * 1.05), 1.5, "th_bloom")
    line(m, [(-58, 0, 33), (-40, 0, 41), (-21, 0, 43)], 0.8, "th_copper2")
    line(m, [(58, 0, 33), (40, 0, 41), (21, 0, 43)], 0.8, "th_copper2")
    m.fill(hull & (np.abs(z - 12) < 0.7) & (np.mod(x, 9) < 4), "th_bloom")
    return m


def blight(k):
    m = model(34, 34, 34)
    x, y, z = grid(m)
    n = finer.noise3(m.g.shape, 7, 21)
    r = np.sqrt(x ** 2 + y ** 2 + (z - 17) ** 2)
    R = 7.6 + 0.8 * k
    m.fill(r < R + n * 3, "th_bark2")
    m.fill((r < R + n * 3) & (n > 0.55), "th_eye2")
    m.fill((r < R + n * 3) & (r > R - 1) & (np.abs(n - 0.42) < 0.035), "th_eye")
    rng = np.random.default_rng(13)
    for i in range(34):
        v = rng.normal(size=3)
        v /= np.linalg.norm(v)
        l_ = rng.uniform(12, 15) + k
        a, b = v * 7, v * l_
        m.bar((a[0], a[1], a[2] + 17), (b[0], b[1], b[2] + 17), 0.9, "th_eye2", r2=0.4)
        ball(m, (b[0], b[1], b[2] + 17), 1.1, "th_eye" if i % 3 else "th_eye2")
    return m


# ============================================================ the envoy's place


def desk():
    """A potting bench somebody does paperwork at."""
    m = model(88, 26, 26)
    x, y, z = grid(m)
    top = (np.abs(x) < 41 - 2.4 * np.abs(y / 10) ** 3) & (np.abs(y) < 9.6) & (z > 11.4) & (z < 13.4)
    lump = finer.noise3(m.g.shape, 9, 2)
    m.fill(top, "th_terra")
    m.fill(top & (np.mod(y + lump * 3, 3.2) < 0.5), "th_terra2")
    m.fill(top & (np.abs(z - 12.2) < 0.5) & ((np.abs(y) > 9) | (np.abs(x) > 38.5)), "th_copper")
    for q in (-34, -12, 12, 34):
        for s in (-1, 1):
            line(m, [(q + 2, s * 5, 12), (q, s * 7, 7), (q - 1.5 * s, s * 7.6, 0.5)], 1.6, "th_bark", 1.0)
    shelf = (np.abs(x) < 33) & (np.abs(y) < 6) & (np.abs(z - 4.6) < 0.7)
    m.fill(shelf, "th_bark")
    for i, q in enumerate((-26, -18, 16, 25)):
        ball(m, (q, 0, 7.4), 2.6, ("th_copper", "th_teal2", "th_terra", "th_oat")[i], 0.9)
    # papers, a cup, a lamp that is a flower, trays of seedlings
    m.block(-9, -5, 13.3, 1, 3, 14.0, "th_cream")
    for q in (-3.4, -1.8, -0.2, 1.4):
        m.box(-7.5, q, 13.8, -1, q + 0.5, 14.3, "th_oat2")
    m.fill((np.hypot(x - 7, y + 3) < 1.7) & (z > 13.2) & (z < 16.4), "th_copper")
    m.fill((np.hypot(x - 7, y + 3) < 1.2) & (z > 15.8) & (z < 16.6), "th_bark2")
    line(m, [(14, 3, 13), (15, 3, 19), (12, 1, 22.6), (10, 0, 21.6)], 0.7, "th_deep", 0.5)
    for i in range(6):
        a = TAU * i / 6
        leaf(m, (10, 0, 22), (10 + math.cos(a) * 3.4, math.sin(a) * 3.4, 19.4), 1.3, ("th_petal", "th_petal2", "th_bloom"), None, 0.6, 1)
    ball(m, (10, 0, 20.4), 1.3, "th_bloom")
    for x0 in (-31, 26):
        m.block(x0 - 7, -6, 13.3, x0 + 7, 6, 15.6, "th_bark")
        m.fill((np.abs(x - x0) < 6.2) & (np.abs(y) < 5.2) & (z > 14.6) & (z < 15.7), "th_bark2")
        for i in range(8):
            px, py = x0 - 4.6 + 3.1 * (i % 4), -2.6 + 5.2 * (i // 4)
            h = 17.2 + (i * 7 % 5) * 0.7
            m.bar((px, py, 15), (px, py, h), 0.4, "th_lime2")
            for a in (0.5, 2.6, 4.7):
                leaf(m, (px, py, h), (px + math.cos(a + i) * 2.0, py + math.sin(a + i) * 2.0, h + 1.2), 0.8, ("th_lime", "th_lime2", "th_lime"), "th_petal" if i % 3 == 0 else None, 0.4, 1)
    return m


def glasshouse():
    """The back of her room: a wall of shelves and jars under a copper arch, vines over it."""
    m = model(100, 16, 40)
    x, y, z = grid(m)
    ax = np.abs(x)
    arch = 37 - 11 * (ax / 48) ** 2.6
    wall = (ax < 47) & (z < arch) & (y > 2)
    m.fill(wall, "th_oat")
    m.fill(wall & (finer.noise3(m.g.shape, 14, 6) > 0.6), "th_oat2")
    m.fill(wall & (z < 9), "th_terra2")
    m.fill(wall & (z < 9) & (np.mod(x, 8) < 0.6), "th_bark2")
    m.fill((ax < 48) & (np.abs(z - arch) < 1.6) & (y > -1), "th_copper")
    for s in (-1, 1):
        m.fill((np.abs(x - s * 46.5) < 2.2) & (z < arch) & (y > -2), "th_bark")
        m.fill((np.abs(x - s * 16) < 1.4) & (z < arch) & (y > 0), "th_bark")
    # a round window with a green evening behind it
    d = np.hypot(x, z - 21)
    m.fill((d < 12) & (y > 1.4), "th_copper")
    m.fill((d < 10) & (y > 1.0), "th_teal2")
    m.fill((d < 10) & (y > 1.0) & (z < 18.5 + 2 * np.sin(x * 0.4)), "th_dark")
    m.fill((np.hypot(x - 3, z - 25) < 2.2) & (y > 0.9), "th_bloom")
    m.fill((d < 10.4) & (y > 0.6) & ((np.abs(x) < 0.6) | (np.abs(z - 21) < 0.6)), "th_copper")
    rng = np.random.default_rng(3)
    for s in (-1, 1):
        for h in (12, 21, 29):
            m.fill((np.abs(x - s * 31) < 13.5) & (np.abs(z - h) < 0.9) & (y > -4), "th_terra")
            for q in np.arange(-10.5, 11, 5.2):
                px, t = s * 31 + q, rng.integers(0, 4)
                if h + 6 > 37 - 11 * (abs(px) / 48) ** 2.6:
                    continue
                if t < 2:        # jars
                    r_, tall = rng.uniform(1.6, 2.2), rng.uniform(3.6, 5.6)
                    jar = (np.hypot(x - px, y + 0.6) < r_) & (z > h + 0.8) & (z < h + tall)
                    m.fill(jar, ("th_teal", "th_petal", "th_eye", "th_lime")[rng.integers(0, 4)])
                    m.fill(jar & (z > h + tall - 1.2), "th_bark")
                else:
                    ball(m, (px, -0.6, h + 2), 1.9, "th_terra" if t == 2 else "th_copper")
                    for a in np.arange(4) * 1.6:
                        leaf(m, (px, -0.6, h + 3), (px + math.cos(a) * 3.2, -0.6 - abs(math.sin(a)) * 2.6, h + 5.4 + math.sin(a) * 1.5), 1.1, ("th_lime2", "th_deep2", "th_lime"), None, 0.8, 1)
    for i in range(22):        # vines along the arch
        px = -45 + i * 4.3
        top = 37 - 11 * (abs(px) / 48) ** 2.6
        leaf(m, (px, -0.5, top + 1), (px + rng.uniform(-3, 3), -4.5, top - rng.uniform(3, 9)), 2.0, (("th_deep", "th_deep2", "th_lime"), ("th_lime2", "th_deep2", "th_lime"))[i % 2], None, 1.0, 1)
        if i % 5 == 1:
            flower(m, (px, -3.4, top - 1), 2.4, 5, 0.3, 0.9, i)
    return m


def pot(v):
    m = model(30, 30, 50)
    x, y, z = grid(m)
    q = np.hypot(x, y)
    prof = np.interp(z, [0, 2, 8, 12, 14], [5.4, 6.8, 8.6, 7.6, 8.2])
    p = (q < prof) & (z < 14)
    m.fill(p, "th_terra" if v == 0 else "th_teal2")
    m.fill((q < prof + 0.4) & ((np.abs(z - 13.2) < 0.8) | (np.abs(z - 4) < 0.5)), "th_copper")
    m.fill((q < 6.6) & (z > 12.4) & (z < 14.1), "th_bark2")
    if v == 0:
        line(m, [(0, 0, 13), (1, 0, 22), (-1, 1, 30), (0, 0, 35)], 1.5, "th_bark", 0.9)
        for i in range(13):
            a, h = i * 2.4, 26 + i * 0.8
            leaf(m, (0, 0, h), (math.cos(a) * 11, math.sin(a) * 11, h + 4 - (i % 3) * 3), 2.6, (("th_deep", "th_deep2", "th_lime"), ("th_lime2", "th_deep2", "th_copper"))[i % 2], "th_petal" if i % 4 == 0 else None, 2.6, 1)
    else:
        for i in range(12):
            a = i * 2.4
            r = 6 + (i % 4) * 2
            leaf(m, (math.cos(a), math.sin(a), 13), (math.cos(a) * r, math.sin(a) * r, 32 - r * 0.9), 2.0, (("th_teal", "th_teal2", "th_lime"), ("th_deep", "th_dark", "th_lime"))[i % 2], None, 3.0, 1)
        for a in (0.4, 2.6, 4.8):
            m.bar((0, 0, 14), (math.cos(a) * 4, math.sin(a) * 4, 29), 0.5, "th_lime2")
            flower(m, (math.cos(a) * 4, math.sin(a) * 4, 29.5), 3.4, 6, 0.3, 0.85, a)
    return m


def small_bloom():
    """The Bloom pack in flight: the shut bud with its roots tucked in."""
    m = model(12, 12, 12)
    ball(m, (0, 0, 3.4), 3.0, "th_bark")
    for i in range(5):
        a = TAU * i / 5
        c, s = math.cos(a), math.sin(a)
        leaf(m, (c * 2.8, s * 2.8, 2.4), (c * 1.2, s * 1.2, 9.0), 1.5)
    ball(m, (0, 0, 7.0), 2.0, "th_petal")
    ball(m, (0, 0, 9.0), 1.0, "th_bloom")
    return m


def models():
    out = {"vx_bot_sprig": sprig, "vx_bot_sprig_blink": lambda: sprig("blink")}
    for pose, n in {"walk": 4, "look": 2, "cheer": 2, "work": 2}.items():
        for k in range(n):
            out["vx_bot_sprig_%s%d" % (pose, k)] = lambda pose=pose, k=k: sprig(pose, k)
    for i in range(4):
        out["vx_th_bloom%d" % i] = lambda i=i: bloom(i)
    out["vx_boost_bloom"] = bloom
    for i in range(3):
        out["vx_th_graft%d" % i] = lambda i=i: graft(i)
    out["vx_foot_nade_bloom"] = small_bloom
    out["vx_thessil_boat"] = boat
    for i in range(3):
        out["vx_th_rock%d" % i] = lambda i=i: rock(i)
        out["vx_th_wander%d" % i] = lambda i=i: wander(i)
    out["vx_th_seed"] = seed
    out["vx_th_fold"] = fold
    out["vx_th_garden"] = lambda: part(garden(), 0, GARDEN_CUT)
    out["vx_th_garden_top"] = lambda: part(garden(), GARDEN_CUT, 60)
    for i in range(2):
        out["vx_th_blight%d" % i] = lambda i=i: blight(i)
    out["vx_th_desk"] = desk
    out["vx_th_glasshouse"] = glasshouse
    out["vx_th_pot"] = lambda: pot(0)
    out["vx_th_pot_v2"] = lambda: pot(1)
    return out


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in models().items():
        if want and not any(n.startswith(w) or n[3:].startswith(w) for w in want):
            continue
        m = fn()
        m.export(n, blend=False, preview=False)
        print("%-22s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
