"""Energy effects (voxel): the 3D models behind ship abilities, portals and
jumps, in the style of the ship explosions (wreckage.py). Placed by
godot/src/art/energy.gd. Run from the repo root:

    python3 art/voxel/pipeline/energy.py [bolt beam dome ...]

Everything that glows is painted with the fire ramp (paint_heat: soot to white
hot) and recoloured in the game: Voxel.energy() swaps the ramp for one of any
colour, so one lightning bolt serves every ability.

vx_fx_bolt_0..5      a length of lightning along +x (chained end to end)
vx_fx_beam_0..3      a tile of beam: a white core with two strands wound round
vx_fx_jet_0..5       a tile of roaring fire along +x
vx_fx_orb_0..7       a looping ball of plasma
vx_fx_hole_0..7      a black hole: a dark ball in a turning, burning disc
vx_fx_dome_0..7      a dome of force that swells and breaks up
vx_fx_crown_0..7     a ring of standing flames that runs out
vx_fx_shell_0..5     a shield: a ball of glowing cells (loops)
vx_fx_impact_0..5    the patch of a shield that was struck, facing +x
vx_fx_flash_0..2     a muzzle flash, pointing +x
vx_fx_spear_0..3     the ram: a spearhead of force, pointing +x
vx_fx_vortex_0..7    a portal's inside: a stepped well with arms winding in
vx_fx_halo_0..5      a hoop of plasma (the jump tunnel; loops)
vx_fx_exhaust_0..3   a small engine flame, trailing to -x
vx_fx_puff_0..4      a puff of smoke
vx_fx_comet_0..2     a streak of light with its head at +x
vx_fx_round          a laser round, head at +x
vx_fx_star           a small star (a stunned ship sees them)
vx_fx_reticle        a painted target's brackets
vx_fx_link, _claw    the grav hook's chain and grab
vx_fx_rocket, _hunter, _wing, _welder, _mine(_on)   the things ships launch
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from wreckage import fbm, paint_heat, points, spread  # noqa: E402

TAU = 2 * np.pi


def centred(m):
    """Voxel centres with the origin in the middle of the grid."""
    return points(m) - np.array([0, 0, m.sz / 2])


def round_x(p, n, r):
    """Points wrapped on a circle along x, so noise read there tiles in x."""
    a = TAU * p[..., 0] / n
    return np.stack([np.cos(a) * r + 20, np.sin(a) * r + 20], -1)


def cells(d, n, seed, width):
    """The edges of n round cells on a ball: (on an edge, cell number)."""
    c = spread(n, seed)
    dots = np.stack([d @ q for q in c], -1)
    order = np.sort(dots, axis=-1)
    gap = np.arccos(np.clip(order[..., -2], -1, 1)) - np.arccos(np.clip(order[..., -1], -1, 1))
    return gap < width, np.argmax(dots, axis=-1)


# ------------------------------------------------------- lightning and beams


def bolt(k):
    n, w = 40, 16
    m = V.Model(n, w, w)
    p = centred(m)
    rng = np.random.default_rng(100 + k)
    knots = 7
    xs = np.linspace(-n / 2, n / 2, knots)
    way = np.zeros((knots, 3))
    way[:, 0] = xs
    way[1:-1, 1:] = rng.uniform(-5.2, 5.2, (knots - 2, 2))
    way[1:-1, 0] += rng.uniform(-1.8, 1.8, knots - 2)
    lines = [(way[i], way[i + 1], 1.0) for i in range(knots - 1)]
    for _ in range(2):                         # forks
        a = way[rng.integers(1, knots - 2)]
        b = a + np.array([rng.uniform(5, 10), *rng.uniform(-6, 6, 2)])
        lines.append((a, b, 0.55))
    dist = np.full(p.shape[:3], 99.0)
    for a, b, k_ in lines:
        ab = b - a
        t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
        d = np.linalg.norm(p - a - t[..., None] * ab, axis=-1)
        dist = np.minimum(dist, d / k_)
    paint_heat(m, dist < 1.75, 1.12 - 0.27 * dist + 0.1 * np.sin(p[..., 0] * 1.3))
    return m


def beam(k):
    n, w = 32, 20
    m = V.Model(n, w, w)
    p = centred(m)
    r = np.hypot(p[..., 1], p[..., 2])
    puff = fbm(np.concatenate([round_x(p, n, 3.0) + k * 2.0, r[..., None] / 2.5], -1), 111, 2)
    core = r < 3.0
    skin = (r < 3.0 + 2.4 * puff) & (puff > 0.5)
    heat = np.where(core, 1.2, 0.86 - 0.05 * r + 0.5 * (puff - 0.5))
    solid = core | skin
    # two strands wound round it; a quarter turn a frame, half a turn apart
    a = np.arctan2(p[..., 2], p[..., 1])
    for s in (0.0, np.pi):
        q = TAU * p[..., 0] / n - k * TAU / 4 + s
        d = np.hypot(p[..., 1] - 7.6 * np.cos(q), p[..., 2] - 7.6 * np.sin(q))
        strand = d < 1.35
        heat = np.where(strand & ~solid, 0.66 - 0.12 * d, heat)
        solid |= strand
    del a
    paint_heat(m, solid, heat)
    return m


def jet(k):
    n, w, f = 32, 24, 6
    m = V.Model(n, w, w)
    p = centred(m)
    r = np.hypot(p[..., 1], p[..., 2])
    a = TAU * (p[..., 0] / n - k / f)
    q = np.stack([np.cos(a) * 1.25 + 20 + p[..., 2] / 3.4, np.sin(a) * 1.25 + 20 + p[..., 1] / 3.4, r / 5.0 + 9], -1)
    puff = fbm(q, 121, 3)
    edge = 4.0 + 10.5 * np.clip(puff - 0.25, 0, 1)
    solid = (r < edge) & ((puff > 0.3) | (r < 3.0))
    heat = 1.16 - 0.055 * r + 1.3 * (puff - 0.62)
    paint_heat(m, solid, heat)
    return m


def orb(k):
    n, f = 32, 8
    m = V.Model(n, n, n)
    p = centred(m)
    r = np.linalg.norm(p, axis=-1)
    d = p / np.maximum(r, 1e-3)[..., None]
    a = TAU * k / f
    drift = np.array([np.cos(a), np.sin(a), 0.0]) * 0.9
    fold = 1 - np.abs(2 * fbm(d * 2.4 + 20 + drift, 131, 2) - 1)
    # licks of plasma lift off it
    edge = 8.4 + 6.4 * np.clip(fold - 0.45, 0, 1) * 1.8
    solid = r < np.minimum(edge, n / 2 - 0.6)
    heat = 0.86 - 0.05 * np.clip(r - 8.4, 0, 99) + 1.7 * (fold - 0.82)
    paint_heat(m, solid, heat)
    return m


def hole(k):
    n, h, f = 84, 34, 8
    m = V.Model(n, n, h)
    p = centred(m)
    r = np.hypot(p[..., 0], p[..., 1])
    a = np.arctan2(p[..., 1], p[..., 0])
    turn = a * 3 + 5.5 * np.log(np.maximum(r, 1.0)) - TAU * k / f
    q = np.stack([np.cos(turn) * 1.6 + 20, np.sin(turn) * 1.6 + 20, r / 5.0], -1)
    puff = fbm(q, 141, 3)
    thick = np.clip(3.4 - 0.075 * r, 0.6, 3.4) * (0.5 + puff)
    arms = 0.5 + 0.5 * np.cos(turn)
    disc = (r > 12.5) & (r < 30 + 11 * arms) & (np.abs(p[..., 2]) < thick) & (puff + 0.35 * arms > 0.30 + 0.011 * (r - 12))
    heat = 1.0 - 0.024 * (r - 12.5) + 0.5 * (arms - 0.6) + 1.3 * (puff - 0.55)
    paint_heat(m, disc, heat)
    # light bent over the top: a hoop that faces the camera
    hoop = np.hypot(np.hypot(p[..., 0], p[..., 2]) - 13.2, p[..., 1] * 1.3) < 1.5
    paint_heat(m, hoop, np.full(r.shape, 1.0) - 0.25 * (np.abs(p[..., 0]) / 14))
    m.fill(np.linalg.norm(p, axis=-1) < 11.0, "smoke")
    return m


# --------------------------------------------------------- force and shields


def dome(k):
    n, h, f = 100, 50, 8
    u = k / (f - 1)
    m = V.Model(n, n, h)
    p = points(m)
    r = np.linalg.norm(p, axis=-1)
    d = p / np.maximum(r, 1e-3)[..., None]
    big = (n / 2 - 1.5) * (0.3 + 0.7 * (1 - (1 - u) ** 2.0))
    edge, cell = cells(d, 90, 150, 0.075 * (1.15 - 0.5 * u))
    puff = fbm(d * 3.0 + 20, 151, 2)
    lit = np.random.default_rng(152).random(90)[cell]
    skin = np.abs(r - big) < 1.0
    foot = (p[..., 2] < 3.5) & (np.abs(r - big) < 2.4)
    whole = puff > 0.16 + 0.42 * max(0.0, u - 0.35) / 0.65
    solid = ((skin & (edge | (lit > 0.97))) | foot) & whole
    heat = 1.0 - 0.6 * u + 0.35 * (puff - 0.5) + 0.28 * foot - 0.2 * (lit > 0.93) + 0.14 * (1 - d[..., 2])
    paint_heat(m, solid, heat)
    return m


def crown(k):
    n, h, f = 122, 24, 8
    u = k / (f - 1)
    m = V.Model(n, n, h)
    p = points(m)
    a = np.arctan2(p[..., 1], p[..., 0])
    r = np.hypot(p[..., 0], p[..., 1])
    way = np.stack([np.cos(a), np.sin(a), np.zeros_like(a)], -1)
    full = n / 2 - 2
    big = full * (0.24 + 0.72 * (1 - (1 - u) ** 1.8))
    tall = (h - 1) * (1 - 0.72 * u) * np.clip(1.9 * (fbm(way * 9.0 + 30 + u, 161, 2) - 0.22), 0.12, 1.0)
    z = p[..., 2]
    v = np.clip(z / np.maximum(tall, 0.5), 0, 2)
    puff = fbm(np.stack([p[..., 0] / 5, p[..., 1] / 5, z / 6 - 2.0 * u], -1) + 30, 163, 2)
    thick = (3.0 - 1.3 * u) * (1.1 - 0.8 * v) * (0.6 + 0.8 * puff)
    solid = (v < 1) & (np.abs(r - big + 2.0 * v) < thick) & (puff > 0.12 + 0.4 * u)
    heat = 1.16 - 0.62 * v - 0.5 * u + 0.4 * (puff - 0.5)
    paint_heat(m, solid, heat)
    return m


def shell(k):
    n, f = 54, 6
    m = V.Model(n, n, n)
    p = centred(m)
    r = np.linalg.norm(p, axis=-1)
    d = p / np.maximum(r, 1e-3)[..., None]
    edge, cell = cells(d, 34, 170, 0.085)
    ph = np.random.default_rng(171).random(34)[cell]
    wave = 0.5 + 0.5 * np.cos(TAU * (k / f - ph))
    skin = np.abs(r - (n / 2 - 1.5)) < 0.75
    solid = skin & edge
    paint_heat(m, solid, 0.42 + 0.42 * wave + 0.12 * d[..., 2])
    return m


def impact(k):
    """Its middle is the middle of the ship: x runs from 8 to 30 voxels out."""
    f, w = 6, 52
    u = k / (f - 1)
    m = V.Model(22, w, 44)
    p = centred(m)
    p = p + np.array([19.0, 0, 0])
    r = np.linalg.norm(p, axis=-1)
    d = p / np.maximum(r, 1e-3)[..., None]
    off = np.arccos(np.clip(d[..., 0], -1, 1))
    edge, _ = cells(d, 110, 180, 0.07)
    front = 0.22 + 0.72 * u
    skin = np.abs(r - 27.5) < 0.9
    wave = np.exp(-((off - front) / 0.16) ** 2)
    fade = 0.5 + 0.5 * fbm(d * 6 + 20, 181, 2)
    solid = skin & (off < front + 0.12) & ((edge & (off > front - 0.55 + 0.2 * u)) | (wave > 0.72 * fade + 0.3 * u) | (off < 0.2 * (1 - u)))
    paint_heat(m, solid, 0.55 + 0.65 * wave - 0.55 * u + 0.5 * (off < 0.2) * (1 - u))
    m.extra["off"] = round(19.0 * V.VOXEL, 2)
    return m


def flash(k):
    n, w = 22, 16
    m = V.Model(n, w, w)
    p = centred(m)
    x = p[..., 0] + n / 2
    r = np.hypot(p[..., 1], p[..., 2])
    puff = fbm(p / 3.0 + 20 + 5 * k, 191 + k, 2)
    ln = [20.0, 17.0, 11.0][k]
    v = x / ln
    cone = (v < 1) & (r < (2.0 + 3.4 * np.sin(np.clip(v * 1.25, 0, 1) * np.pi)) * (0.6 + 0.8 * puff) * (1 - 0.15 * k))
    a = np.arctan2(p[..., 2], p[..., 1])
    star = (np.abs(x - 3) < 1.4) & (r < 7.4 - 1.5 * k) & (np.abs(np.sin(2 * a)) < 0.34)
    solid = (cone & (puff > 0.18 + 0.16 * k)) | star
    paint_heat(m, solid, 1.22 - 0.62 * v - 0.09 * r - 0.2 * k)
    return m


def spear(k):
    n, w, h, f = 56, 56, 34, 4
    m = V.Model(n, w, h)
    p = centred(m)
    x = n / 2 - 1 - p[..., 0]                  # back from the tip
    # a swept arrowhead: ridged on top, open behind
    wide = 0.5 * x
    high = 0.32 * x
    e = np.abs(p[..., 1]) / np.maximum(wide, 0.6) + np.abs(p[..., 2]) / np.maximum(high, 0.6)
    skin = (x > 0) & (x < 50) & (np.abs(e - 1) * np.minimum(wide, high) < 1.15)
    run = np.mod(x - 14 * k / f, 14) < 3.2
    ridge = (np.abs(p[..., 1]) < 1.2) | (np.abs(p[..., 2]) < 1.2)
    ragged = fbm(p / 4.0 + 30, 201, 2) > 0.2 + 0.011 * x
    solid = skin & (run | ridge | (x < 9)) & ragged
    paint_heat(m, solid, 0.8 - 0.012 * x + 0.24 * run + 0.2 * (x < 5))
    return m


# --------------------------------------------------------- portals and jumps


def vortex(k):
    n, h, f = 118, 28, 8
    m = V.Model(n, n, h)
    p = points(m)
    r = np.hypot(p[..., 0], p[..., 1])
    a = np.arctan2(p[..., 1], p[..., 0])
    R = n / 2 - 1.0
    q = np.clip(r / R, 0, 1)
    steps = 7
    lev = np.floor(np.clip(q, 0, 0.999) ** 0.8 * steps)
    # the lip of each terrace is torn, not a perfect circle
    way = np.stack([np.cos(a) * 2.2 + 20, np.sin(a) * 2.2 + 20, lev * 3.0], -1)
    q2 = np.clip(q + 0.07 * (fbm(way, 211, 2) - 0.5), 0, 0.999)
    t = q2 ** 0.8 * steps
    lev = np.floor(t)
    part = t - lev
    top = 3 + lev * (h - 5) / (steps - 1)
    solid = (p[..., 2] < top) & (p[..., 2] > top - 5) & (r < R)
    turn = 3 * a + 7.0 * np.log(np.maximum(q, 0.03)) - TAU * k / f
    puff = fbm(np.stack([np.cos(turn) * 1.5 + 20, np.sin(turn) * 1.5 + 20, np.log(np.maximum(q, 0.03)) * 4 + 30], -1), 213, 3)
    arm = 0.5 + 0.5 * np.cos(turn)
    # dark treads, burning arms across them, lit lips, a white-hot floor
    heat = 0.02 + 0.62 * arm ** 3 * (0.4 + puff) + 0.75 * (puff - 0.5) + 1.5 * np.clip(0.36 - q, 0, 1) * (0.7 + 0.6 * arm)
    heat = heat + 0.2 * (part > 0.82) + 0.22 * np.clip((q - 0.93) / 0.07, 0, 1)
    wall = solid & (p[..., 2] < top - 1.2)
    heat = np.where(wall, heat * 0.8 - 0.06, heat)
    paint_heat(m, solid, heat)
    return m


def halo(k):
    n, h, f = 196, 16, 6
    m = V.Model(n, n, h)
    p = centred(m)
    a = np.arctan2(p[..., 1], p[..., 0])
    r = np.hypot(p[..., 0], p[..., 1])
    t = TAU * k / f
    mid = 85.0
    # plasma combed round the hoop: long along it, fine across it
    way = np.stack([np.cos(a) * 4.5 + 20, np.sin(a) * 4.5 + 20 + (r - mid) / 3.6, p[..., 2] / 3.6 + 9], -1)
    puff = fbm(way + np.array([np.cos(t), np.sin(t), 0]) * 0.45, 221, 3)
    lump = fbm(np.stack([np.cos(a) * 2.2 + 40, np.sin(a) * 2.2 + 40, np.zeros_like(a)], -1), 223, 2)
    q = np.hypot((r - mid) * np.where(r > mid, 0.6, 1.0), p[..., 2])
    solid = (q < 1.3 + 8.5 * np.clip(puff - 0.42, 0, 1) * (0.4 + 1.2 * lump)) & ((puff > 0.4) | (q < 1.2))
    heat = 0.98 - 0.13 * q + 1.7 * (puff - 0.56)
    # one thin strand wound round it
    w = a * 14 - t
    d = np.hypot(r - mid - 5.6 * np.cos(w), p[..., 2] - 5.6 * np.sin(w))
    strand = (d < 0.95) & (lump > 0.4)
    heat = np.where(strand & ~solid, 0.6, heat)
    solid |= strand
    paint_heat(m, solid, heat)
    return m


def comet(k):
    n, w = 34, 9
    m = V.Model(n, w, w)
    p = centred(m)
    x = n / 2 - 1 - p[..., 0]
    r = np.hypot(p[..., 1], p[..., 2])
    puff = fbm(p / np.array([4.0, 2.0, 2.0]) + 30 + 6 * k, 231 + k, 2)
    solid = (x > 0) & (r < np.minimum(x * 0.9, 3.0 * np.clip(1 - x / 33, 0, 1) ** 0.7 + 0.4)) & (puff > 0.1 + 0.014 * x)
    paint_heat(m, solid, 1.2 - 0.034 * x - 0.1 * r)
    return m


# ---------------------------------------------------- small things that burn


def exhaust(k):
    n, w = 18, 9
    m = V.Model(n, w, w)
    p = centred(m)
    x = n / 2 - p[..., 0]
    r = np.hypot(p[..., 1], p[..., 2])
    ln = [16, 12, 17, 13][k]
    puff = fbm(p / 2.5 + 20 + 7 * k, 241 + k, 2)
    solid = (x < ln) & (r < 3.4 * np.clip(1 - x / ln, 0, 1) ** 0.7 * (0.6 + 0.8 * puff))
    paint_heat(m, solid, 1.2 - 0.95 * x / ln - 0.08 * r)
    return m


def puff_(k):
    n, f = 16, 5
    u = k / (f - 1)
    m = V.Model(n, n, n)
    p = centred(m)
    r = np.linalg.norm(p, axis=-1)
    q = fbm(p / 3.2 + 20, 251, 2)
    solid = (r < (3.2 + 4.6 * u) * (0.55 + 0.9 * q)) & (q > 0.1 + 0.42 * u)
    paint_heat(m, solid, 0.5 - 0.62 * u + 0.5 * (q - 0.5))
    return m


def round_():
    m = V.Model(20, 5, 5)
    p = centred(m)
    r = np.hypot(p[..., 1], p[..., 2])
    x = 10 - p[..., 0]
    solid = r < np.minimum(x * 1.1, 2.3 - 0.06 * x)
    paint_heat(m, solid, 1.25 - 0.035 * x - 0.22 * r)
    return m


def star():
    m = V.Model(11, 11, 5)
    p = centred(m)
    a = np.abs(p)
    solid = ((a[..., 0] + 2.6 * a[..., 1] < 5.4) | (a[..., 1] + 2.6 * a[..., 0] < 5.4)) & (a[..., 2] < 1.6)
    paint_heat(m, solid, 1.1 - 0.09 * np.linalg.norm(p, axis=-1))
    return m


def reticle():
    m = V.Model(60, 60, 6)
    p = centred(m)
    r = np.hypot(p[..., 0], p[..., 1])
    a = np.arctan2(p[..., 1], p[..., 0])
    f = np.mod(a / (TAU / 4), 1.0)
    arc = (np.abs(r - 26) < 1.6) & (f > 0.2) & (f < 0.8)
    lip = (np.abs(r - 26) < 3.0) & ((np.abs(f - 0.2) < 0.02) | (np.abs(f - 0.8) < 0.02))
    b = np.abs(np.mod(a + TAU / 8, TAU / 4) - TAU / 8) * r
    dart = (r > 17) & (r < 25) & (b < (r - 16) * 0.42)
    paint_heat(m, (arc | lip) & (p[..., 2] < 1), np.full(r.shape, 0.62) + 0.25 * lip)
    paint_heat(m, dart, 1.1 - 0.03 * (r - 16))
    return m


def link():
    m = V.Model(12, 9, 9)
    p = centred(m)
    x = np.clip(np.abs(p[..., 0]) - 2.2, 0, 9)
    q = np.hypot(np.hypot(x, p[..., 1]) - 2.7, p[..., 2])
    paint_heat(m, q < 1.2, 0.95 - 0.2 * q)
    return m


# --------------------------------------------------------------- hardware


def claw():
    m = V.Model(22, 24, 12)
    p = centred(m)
    m.cylinder((-10, 0, 6), 3.6, 7, "x", "gunmetal")
    m.cylinder((-10, 0, 6), 4.4, 1.5, "x", "steel2")
    m.cylinder((-3, 0, 6), 3.0, 1.5, "x", "fire_orange")
    for s in (1, -1):
        q = np.hypot(p[..., 0] - 1.0, (p[..., 1] * s) - 1.0)
        a = np.arctan2(p[..., 1] * s - 1.0, p[..., 0] - 1.0)
        jaw = (np.abs(q - 8.2) < 1.5) & (a > 0.15) & (a < 2.7) & (np.abs(p[..., 2]) < 2.2)
        m.fill(jaw, "steel")
        m.fill(jaw & (a < 0.5), "fire_yellow")
    return m


def rocket():
    m = V.Model(20, 9, 9)
    p = centred(m)
    m.cylinder((-8, 0, 4.5), 2.1, 12, "x", "white2")
    m.cylinder((4, 0, 4.5), 2.1, 5, "x", "orange", r2=0.5)
    m.cylinder((-1, 0, 4.5), 2.35, 1.2, "x", "orange")
    fin = (p[..., 0] > -9) & (p[..., 0] < -4) & ((np.abs(p[..., 1]) < 0.7) | (np.abs(p[..., 2]) < 0.7))
    m.fill(fin & (np.hypot(p[..., 1], p[..., 2]) < 4.4), "gunmetal", only_empty=True)
    m.fill((p[..., 0] < -8) & (np.hypot(p[..., 1], p[..., 2]) < 2), "fire_yellow")
    return m


def hunter():
    """The kamikaze drone: a dart with three swept blades and one hot eye."""
    m = V.Model(26, 24, 11)
    p = centred(m)
    m.ellipsoid((0, 0, 5.5), (11, 3.6, 3.2), "gunmetal")
    m.ellipsoid((-1, 0, 7), (7, 2.4, 2.6), "steel2")
    for s in (1, -1):
        y = p[..., 1] * s
        blade = (y > 1) & (y < 11) & (p[..., 0] < 4 - 0.95 * y) & (p[..., 0] > -4 - 0.75 * y) & (np.abs(p[..., 2]) < 1.1)
        m.fill(blade, "steel")
        m.fill(blade & (p[..., 0] > 2.4 - 0.95 * y), "fire_orange")
    m.fill((p[..., 0] > 5) & (np.abs(p[..., 1]) < 1.6) & (p[..., 2] > 0.6) & (m.g != 0), "fire_white")
    m.fill((p[..., 0] < -8) & (np.hypot(p[..., 1], p[..., 2]) < 2.3), "fire_yellow")
    return m


def wing():
    """A combat drone: a small gunship with twin barrels and two engines."""
    m = V.Model(28, 28, 12)
    p = centred(m)
    m.ellipsoid((-1, 0, 6), (9.5, 3.6, 3.4), "steel2")
    m.ellipsoid((3, 0, 8), (4, 2, 2.2), "fire_orange")
    m.box(-7, -9, 5, 1, 9, 6, "steel")
    for s in (1, -1):
        m.cylinder((-9, 9 * s, 6), 2.4, 10, "x", "gunmetal")
        m.cylinder((1, 9 * s, 6), 0.9, 11, "x", "steel2")
        m.fill((np.abs(p[..., 1] - 9 * s) < 2.1) & (p[..., 0] < -8) & (np.abs(p[..., 2]) < 2.0), "fire_yellow")
        m.fill((np.abs(p[..., 1] - 5 * s) < 0.8) & (p[..., 0] > -6) & (p[..., 0] < 0) & (m.g != 0) & (p[..., 2] > 0.4), "fire_deep")
    return m


def welder():
    """A repair drone: a round body, two arms and a hot torch."""
    m = V.Model(18, 16, 12)
    p = centred(m)
    m.ellipsoid((-2, 0, 6), (5, 5, 4.2), "white2")
    m.fill((np.abs(p[..., 2]) < 0.8) & (m.g != 0), "gunmetal")
    m.fill((p[..., 0] > 0.5) & (np.abs(p[..., 1]) < 2) & (p[..., 2] > 0.6) & (m.g != 0), "fire_yellow")
    for s in (1, -1):
        m.box(0, 3.2 * s - 0.8, 4, 6, 3.2 * s + 0.8, 5.5, "steel")
    m.box(5, -3.5, 4, 6.5, 3.5, 5.5, "steel2")
    m.fill((p[..., 0] > 6) & (np.linalg.norm(p - np.array([7.4, 0, -1]), axis=-1) < 1.9), "fire_white")
    return m


def mine(on):
    n = 20
    m = V.Model(n, n, n)
    p = centred(m)
    r = np.linalg.norm(p, axis=-1)
    m.fill(r < 6.2, "gunmetal")
    m.fill((r < 6.2) & (np.abs(p[..., 2]) < 1.2), "steel2")
    m.fill((r < 6.2) & (np.abs(p[..., 2]) < 1.2) & (np.mod(np.floor(np.arctan2(p[..., 1], p[..., 0]) * 3), 2) == 0), "hazard")
    for d in [(1, 0, 0), (0, 1, 0), (0, 0, 1), (0.7, 0.7, 0), (0.7, -0.7, 0), (0.6, 0, 0.8), (-0.6, 0, 0.8), (0, 0.6, 0.8), (0, -0.6, 0.8)]:
        d = np.array(d)
        along = np.abs(p @ d)
        off = np.linalg.norm(p - (p @ d)[..., None] * d, axis=-1)
        m.fill((off < 1.0) & (along > 5) & (along < 9.4), "steel")
        m.fill((off < 1.3) & (along > 8.2) & (along < 9.6), "fire_white" if on else "fire_dark")
    m.fill((r < 6.8) & (p[..., 2] > 4.6), "fire_white" if on else "fire_red")
    return m


LOOPS = {"bolt": (bolt, 6), "beam": (beam, 4), "jet": (jet, 6), "orb": (orb, 8), "hole": (hole, 8), "dome": (dome, 8), "crown": (crown, 8),
         "shell": (shell, 6), "impact": (impact, 6), "flash": (flash, 3), "spear": (spear, 4), "vortex": (vortex, 8), "halo": (halo, 6),
         "comet": (comet, 3), "exhaust": (exhaust, 4), "puff": (puff_, 5)}
ONES = {"round": round_, "star": star, "reticle": reticle, "link": link, "claw": claw, "rocket": rocket, "hunter": hunter, "wing": wing,
        "welder": welder, "mine": lambda: mine(False), "mine_on": lambda: mine(True)}


def main(only=()):
    """All of it, or just the kinds named: bolt dome vortex ..."""
    for name, (fn, n) in LOOPS.items():
        if not only or name in only:
            for k in range(n):
                fn(k).export("vx_fx_%s_%d" % (name, k), blend=False, preview=False)
    for name, fn in ONES.items():
        if not only or name in only:
            fn().export("vx_fx_" + name, blend=False, preview=False)


if __name__ == "__main__":
    main(sys.argv[1:])
