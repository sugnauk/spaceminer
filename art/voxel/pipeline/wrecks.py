"""Wrecks that belong to nobody, adrift in space: what a fight leaves, the
derelicts you wash down with the salvage laser, loose pieces of hull. Run from
the repo root, then import in Godot:

    python3 art/voxel/pipeline/wrecks.py [large medium small chunk_0 ...]

vx_wreck_large    a patrol ship, 72 long, broken in two behind her bow
vx_wreck_medium   a round-backed freighter, her nose gone and her hold open
vx_wreck_small    a courier with one wing left; the other floats beside her
vx_wreck_chunk_0  a bent plate, _1 a snapped girder, _2 a piece of ribbed hull

Each ship is drawn whole (fine_kit.Hull), worn like a working one, then torn():
towards a break the plates go first, then the decks, and the frames last. All
lengths are world voxels, two cells each. The "fire" anchors are where embers
still glow.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import fine_wear  # noqa: E402
import finer  # noqa: E402
import voxlib as V  # noqa: E402
from fine_kit import Hull  # noqa: E402

M = V.M
F = 0.5
COLD = ("dark", "gunmetal2", "soot", "dark")               # a bell with no fire in it


def noise(m, scale, seed):
    return finer.noise3(m.g.shape, scale / F, seed)


def inside(g, n):
    """Cells at least n deep in the hull, sideways and up and down."""
    o = np.pad(g != 0, n)
    out = o.copy()
    for ax in (1, 2):
        for s in range(1, n + 1):
            out &= np.roll(o, s, ax) & np.roll(o, -s, ax)
    return out[n:-n, n:-n, n:-n]


def torn(m, at, keep_aft, seed, reach=9.0, slope=0.0, frames=3.0, decks=(3.5, 8.0)):
    """Break the ship across at x = at and keep one side of it."""
    n = noise(m, 5.0, seed) * 0.65 + noise(m, 1.8, seed + 1) * 0.35
    s = (at + slope * m.Y + (n - 0.5) * 9.0 - m.X) * (1 if keep_aft else -1)      # how far in from the tear
    was = m.g != 0
    deep = inside(m.g, 2)
    frame = np.mod(m.X, frames) < 0.9
    ring = was & ~inside(m.g, 4)
    deck = np.zeros(was.shape, bool)
    for z in decks:
        deck |= np.abs(m.Z - z) < 0.5
    bulk = np.mod(m.X + 1.5, frames * 3) < 0.6
    m.g[s < 0] = 0
    # rooms: nothing but decks and bulkheads behind the skin
    room = was & deep & (s < reach * 1.5) & (s >= 0)
    m.g[room] = 0
    m.g[room & bulk & (n < 0.62)] = M["gunmetal2"]
    m.g[room & deck & (s > (n - 0.3) * 5)] = M["steel2"]
    # skin: gone in patches towards the tear, the frames behind it stay
    gone = was & ~deep & (s >= 0) & (n + 0.62 * np.clip(1 - s / reach, 0, 1) > 0.80)
    m.g[gone] = 0
    bones = ring & frame & (s > -2.6 * n) & (s < reach) & (m.g == 0)
    m.g[bones] = M["gunmetal"]
    edge = (m.g != 0) & ~bones & (s < reach * 1.4) & was & ~deep
    m.g[edge & (n + 0.55 * np.clip(1 - s / reach, 0, 1) > 0.77)] = M["soot"]
    # the last heat in it: a few spots down in the break
    hot = room & deck & (s < 3.5) & (n > 0.60) & (m.g != 0)
    m.g[hot] = M["ember"]
    return m


def hole(m, x, y, z, r, seed):
    """Something went in here: a ragged hole, soot round it, a deck showing."""
    n = noise(m, 2.2, seed)
    d = np.sqrt((m.X - x) ** 2 + (m.Y - y) ** 2 + ((m.Z - z) * 1.1) ** 2) + (n - 0.5) * r * 1.1
    m.g[(d < r * 1.35) & (m.g != 0) & m.shell()] = M["soot"]
    m.g[d < r] = 0
    m.g[(d < r) & (np.abs(m.Z - z + r * 0.6) < 0.5)] = M["gunmetal2"]
    m.g[(d < r) & (np.mod(m.X, 2) < 0.6) & (np.abs(m.Z - z + r * 0.6) < 1.1)] = M["steel2"]


def put(dst, src, x, y, yaw=0.0, roll=0.0, pitch=0.0, z=0.0):
    """Set one model into another, turned; gives back where a point goes."""
    c, s = math.cos(yaw), math.sin(yaw)
    dx, dy = dst.X - x, dst.Y - y
    u, v = dx * c + dy * s, -dx * s + dy * c
    w = dst.Z - z - roll * v - pitch * u
    u, v, w = np.broadcast_arrays(u, v, w)
    i, j, k = (np.floor(q).astype(int) for q in (u / F + src.cx, v / F + src.cy, w / F))
    ok = (i >= 0) & (i < src.sx) & (j >= 0) & (j < src.sy) & (k >= 0) & (k < src.sz)
    got = np.zeros(dst.g.shape, np.uint8)
    got[ok] = src.g[i[ok], j[ok], k[ok]]
    dst.g[got != 0] = got[got != 0]
    return lambda a, b: (x + a * c - b * s, y + a * s + b * c)


def scrap(m, seed, box, n=8, mats=("steel2", "gunmetal", "steel", "soot")):
    """Small torn bits that hang in the gap."""
    rnd = np.random.default_rng(seed)
    x0, x1, y0, y1 = box
    for i in range(n):
        x, y, z = rnd.uniform(x0, x1), rnd.uniform(y0, y1), rnd.uniform(1.5, 6)
        a, w = rnd.uniform(0, math.pi), rnd.uniform(0.7, 1.9)
        u = (m.X - x) * math.cos(a) + (m.Y - y) * math.sin(a)
        v = -(m.X - x) * math.sin(a) + (m.Y - y) * math.cos(a)
        m.fill((np.abs(u) < w) & (np.abs(v) < w * 0.6) & (np.abs(m.Z - z - u * 0.4) < 0.5), mats[i % len(mats)], only_empty=True)


def finish(m, name, seed, embers=()):
    n = noise(m, 7.0, seed)
    m.g[(n > 0.80) & m.shell() & (m.g != M["ember"])] = M["soot"]
    occ = np.nonzero((m.g != 0).any(axis=(0, 1)))[0]
    m.g = np.pad(m.g[:, :, occ[0]:occ[-1] + 1], ((0, 0), (0, 0), (0, 1)))       # onto its lowest cell, one empty layer over it
    m.sz = m.g.shape[2]
    m.anchors = {}
    h = m.heights()
    for x, y in embers:                                    # on the nearest metal
        i, j = np.nonzero(h)
        q = np.argmin((i * F + 0.25 - m.cx * F - x) ** 2 + (j * F + 0.25 - m.cy * F - y) ** 2)
        a, b = i[q], j[q]
        for da, db in ((0, 0), (1, 0), (0, 1), (-1, 0), (1, 1)):
            if 0 <= a + da < m.sx and 0 <= b + db < m.sy and h[a + da, b + db]:
                m.g[a + da, b + db, h[a + da, b + db] - 1] = M["furnace" if da == db == 0 else "ember"]
        m.anchor("fire", (a + 0.5 - m.cx) * F, (b + 0.5 - m.cy) * F)
    m.extra["true_shade"] = True
    man = m.export(name, blend=False, preview=False)
    print("%-18s %d x %d x %d" % (name, man["w"], man["h"], man["depth"]))


# ---------------------------------------------------------------- the ships


def patrol(seed):
    """72 long, 28 over the sponsons: slab armour on a dark keel, one gun, a
    bridge aft, three engines."""
    m = Hull(84, 34, 26, F)
    m.loft([(-35, 9, 1, 5, 11), (-20, 10.5, 0.5, 5, 12), (14, 10, 0.5, 5, 12), (28, 6.5, 1.5, 5, 10), (36, 1.6, 3.5, 5, 7)], "gunmetal2", top=5, bot=3)
    side = [(-34, 0), (-34, 8), (-29, 11), (15, 11), (27, 7.2), (35, 2), (35, 0)]
    m.prism(side, 2.5, 9, "steel2", bevel=1.2, under=1.4)
    for a, b, w0, w1, mat in ((-33, -22, 10, 11, "steel"), (-20.6, -7, 11, 11, "radiator"), (-5.6, 5, 11, 11, "steel"), (6.4, 17, 11, 10.4, "radiator"), (18.4, 34, 9.6, 1.8, "steel")):
        m.prism([(a, 0), (a, w0 - 0.4), (b, w1 - 0.4), (b, 0)], 8, 13, mat, bevel=1.3, trim="steel2", tw=0.8)
    for a, b in ((-8, 2), (3.4, 13)):                      # sponsons
        m.prism([(a, 9), (a, 13), (a + 1.4, 14.2), (b - 2.6, 14.2), (b, 11.8), (b, 9)], 2, 8, "war_gun2", bevel=1.0, under=1.2, trim="steel2", tw=0.6)
    m.sheet(m.rect(20, 22.4, -1, 10), "war_red2", 1)
    m.sheet(m.rect(-31, -29.4, -1, 11), "war_red2", 1)
    m.prism([(-25, 0), (-25, 5), (-22, 6), (-11, 6), (-7, 3), (-7, 0)], 12, 16.5, "radiator", bevel=1.0, trim="steel2", tw=0.7)      # bridge
    m.prism([(-22, 0), (-22, 3.6), (-13.5, 3.6), (-11, 1.6), (-11, 0)], 16, 20, "steel", bevel=0.9, trim="steel2", tw=0.6)
    m.paint((m.X > -14.5) & (m.X < -10) & (m.Z > 17) & (m.Z < 18.6), "dark", only=("steel", "steel2"))
    m.paint((m.X > -12) & (m.X < -6) & (m.Z > 13.6) & (m.Z < 15), "dark", only=("radiator", "steel2"))
    m.tube((-19, 2, 19), (-19, 2, 24), 0.4, "steel2", yside=False)
    d = np.hypot(m.X - 11, m.Y)                             # the gun, looking the wrong way
    m.fill((d < 4.6) & (m.Z > 12) & (m.Z < 13.8), "gunmetal")
    u, v = (m.X - 11) * 0.82 + m.Y * 0.57, np.abs(-(m.X - 11) * 0.57 + m.Y * 0.82)
    m.fill((u > -3.6) & (u < 3.2) & (v < 3.2 - np.maximum(u, 0) * 0.4) & (m.Z > 13) & (m.Z < 16.4 - np.maximum(u, 0) * 0.5), "war_gun2")
    for q in (-1, 1):
        x, y = 11 + 2 * 0.82 - q * 1.3 * 0.57, 2 * 0.57 + q * 1.3 * 0.82
        m.tube((x, y, 14.8), (x + 8 * 0.82, y + 8 * 0.57, 14.8 - (0 if q > 0 else 1.4)), 0.7, "steel2", yside=False)
    for x in (-3.5, 23.5):
        m.vent(x - 1.6, x + 1.6, 2.0, 6.0)
    m.paint((np.abs(m.Z - 6) < 0.5) & (np.mod(np.floor(m.X / 1.2), 5) < 2) & (m.X < 30), "dark", only=("steel2", "gunmetal2"))
    for y in (0, 6.4):
        m.bell(-39.5, y, 6, 3.0, 5.5, glow=COLD, rim="gunmetal2")
    fine_wear.busy(m, seed, 60)
    fine_wear.wear(m, seed, dirt=1.5, chips=1.5, rust=1.3, soot=0.8)
    return m


def large():
    m = Hull(90, 46, 26, F)
    aft = patrol(41)
    hole(aft, -29, 4, 12, 2.6, 412)
    hole(aft, -2, -9, 11, 2.2, 413)
    torn(aft, 4, True, 414, 10.0, -0.25, decks=(3.5, 7.0, 10.5))
    a = put(m, aft, -4, -4, 0.06, 0.08)
    bow = patrol(42)
    hole(bow, 25, -2, 11, 2.0, 416)
    torn(bow, 5, False, 417, 9.0, -0.25, decks=(3.5, 7.0, 10.5))
    b = put(m, bow, 4, 9, -0.3, -0.15, 0.0, 1.5)
    m.tube((4, -2, 3), (11, -9, 5), 0.7, "gunmetal", yside=False)
    m.tube((1, 6, 2), (8, 10, 6), 0.5, "steel2", yside=False)
    m.tube((9, -14, 2), (15, -18, 3), 0.8, "gunmetal", yside=False)
    put(m, plate(10, 7, 7, "radiator"), 10, -15.5, 0.6, 0.25, 0.1, 1)
    scrap(m, 418, (4, 14, -14, 4), 9)
    finish(m, "vx_wreck_large", 419, [a(-29, 4), a(-2, -9), a(2, 3), a(1, -4), b(9, 2), b(25, -2), b(8, -5)])


def medium():
    """A freighter, 40 long: round back, hold doors, a cab on the shoulder."""
    m = Hull(48, 24, 22, F)
    m.loft([(-18, 6.4, 1, 5.5, 10), (-14, 8, 0.5, 5.5, 11.5), (10, 8, 0.5, 5.5, 11.5), (17, 6, 1.4, 5.4, 10), (20, 2.6, 3, 5.4, 8)], "ochre2", top=2.6, bot=3)
    m.paint((m.AY > 6.3) & (np.abs(m.Z - 6) < 1.1), "ivory2")
    m.paint((m.Z < 3), "gunmetal")
    m.paint(np.mod(m.X, 5.5) < 0.6, "gunmetal2")
    for x in (-7, 0.5, 8):                                  # hold doors along her back
        r = m.rect(x - 3, x + 3, -1, 4.6)
        m.sheet(r, "steel2", 2)
        m.ink(m.rect(x - 2.4, x + 2.4, -1, 4.0), "steel")
        m.ink(m.rect(x - 3, x + 3, -1, 0.3), "dark")
        m.ink(r & (np.abs(m.a2 - 4.2) < 0.5) & (np.mod(np.floor(m.x2), 2) == 0), "hazard")
    m.prism([(-16, 0), (-16, 3.4), (-12.4, 3.4), (-11, 2), (-11, 0)], 10, 14.6, "ivory2", bevel=0.8, trim="steel2", tw=0.6)
    m.paint((m.X > -14.5) & (m.Z > 12) & (m.Z < 13.4) & (m.X < -10.5), "dark", only=("ivory2", "steel2"))
    m.tube((-15, 1.6, 14), (-15, 1.6, 18), 0.35, "steel2", yside=False)
    m.tube((-15, 7, 4), (8, 7.8, 4), 0.8, "pipe")
    m.bell(-23, 3.8, 5.5, 2.9, 6, glow=COLD, rim="gunmetal2")
    fine_wear.busy(m, 51, 24)
    fine_wear.wear(m, 51, dirt=1.6, chips=1.5, rust=1.6, soot=0.9)
    hole(m, -2, 7, 7, 3.0, 512)
    torn(m, 11, True, 513, 8.0, 0.3, 2.75, decks=(3.0,))
    out = Hull(48, 32, 20, F)
    a = put(out, m, 0, 1.5, 0.1, 0.1)
    for x, y, z, w, c in ((17.5, 4, 1, 0.5, "teal2"), (19, -3.5, 3, -0.7, "rust2")):           # her load, drifting out
        put(out, crate(c), x, y, w, 0.2, 0.15, z)
    put(out, plate(8, 6, 9, "ochre2"), 15, -10, 0.9, 0.3, 0.15, 1)
    out.tube((14, 8, 2), (21, 11, 4), 0.55, "gunmetal", yside=False)
    scrap(out, 514, (12, 22, -8, 10), 6)
    finish(out, "vx_wreck_medium", 515, [a(-10, 1.5), a(-2, 6), a(9, 1), a(8, -4)])


def small():
    m = Hull(24, 20, 14, F)
    m.loft([(-9, 2.2, 1, 3, 5), (-5, 3, 0.5, 3, 5.6), (3, 2.7, 0.5, 3, 5.4), (9, 0.8, 1.6, 2.6, 3.6)], "ivory2", top=2.4, bot=2.6)
    m.paint((np.abs(m.X + 4) < 0.8), "teal2")
    m.paint((m.Z < 1.8), "gunmetal")
    m.canopy([(1, 1.2, 4, 4.6, 5.6), (3.5, 1.6, 4, 4.6, 6.6), (6, 0.8, 3, 3.4, 4.6)], "steel2")
    wing = [(2, 2), (-2.4, 8), (-5.6, 8), (-6, 2)]
    m.prism(wing, 2, 3.5, "ivory2", bevel=0.5, trim="teal2", tw=0.6)
    m.bell(-11.4, 0, 3, 2.0, 3.6, glow=COLD, rim="gunmetal2")
    fine_wear.wear(m, 61, dirt=1.2, chips=1.6, rust=0.7, soot=0.9, pitch=4.0)
    loose = Hull(14, 12, 5, F)                               # the wing that came off
    loose.g[:] = 0
    loose.prism([(4, -3), (-0.4, 3), (-3.6, 3), (-4, -3)], 1, 2.5, "ivory2", bevel=0.5, trim="teal2", tw=0.6, both=False)
    loose.g[(noise(loose, 1.6, 62) > 0.55) & (loose.Y < -1.4)] = 0
    m.g[(m.Y < -2.7) & (m.g != 0)] = 0
    hole(m, 0, -2.6, 4, 1.5, 611)
    torn(m, 6.5, True, 612, 4.0, 0.0, 1.5, decks=(2.5,))
    out = Hull(24, 18, 14, F)
    a = put(out, m, -1, 1, 0.3, 0.2)
    put(out, loose, 5.5, -5, 0.8, 0.35, 0.1, 0.5)
    out.tube((7, 4, 2), (10, 6.4, 3), 0.4, "gunmetal", yside=False)
    scrap(out, 613, (4, 10, -3, 5), 5)
    finish(out, "vx_wreck_small", 614, [a(-6, 0), a(0, -2)])


# ------------------------------------------------------------- loose pieces


def plate(w, d, seed, mat):
    """A piece of plating with ribs on its back and nothing straight about its edge."""
    m = Hull(w + 3, d + 3, 4, F)
    n = noise(m, 2.6, seed)
    e = np.maximum(np.abs(m.X) / (w / 2), np.abs(m.Y) / (d / 2)) + (n - 0.5) * 0.55
    on = (e < 1)
    m.fill(on & (np.abs(m.Z - 2.25) < 0.5), mat)
    m.fill(on & (np.abs(m.Z - 1.25) < 0.5) & (np.mod(m.X, 3) < 0.7) & (e < 0.85), "gunmetal")
    m.fill(on & (m.Z > 2.4) & (m.Z < 3) & ((np.mod(m.X + 1.5, 4) < 0.5) | (np.abs(m.Y - 0.5) < 0.3)), "steel2", only_solid=True)
    m.fill(on & (e > 0.9) & (n > 0.5) & (m.Z > 1.5), "soot")
    return m


def crate(col):
    m = Hull(8, 5, 5, F)
    m.fill((np.abs(m.X) < 3) & (m.AY < 1.75) & (m.Z < 3.5), col)
    m.fill((np.abs(m.X) < 3) & (m.AY < 1.75) & (m.Z < 3.5) & ((m.AY > 1.4) | (m.Z > 3)) & (np.mod(m.X, 1) < 0.5), "gunmetal2")
    m.fill((np.abs(np.abs(m.X) - 2.75) < 0.3) & (m.AY < 1.75) & (m.Z < 3.5), "gunmetal")
    return m


def chunk(k):
    m = Hull(14, 12, 9, F)
    if k == 0:
        put(m, plate(10.5, 7.5, 71, "radiator"), 0, 0, 0.4, 0.25, 0.14, 1)
        m.sheet((np.abs(m.x2 * 0.92 + m.y2 * 0.39 + 3) < 0.8), "war_red2", 1)
    elif k == 1:
        g = Hull(14, 5, 5, F)
        g.fill((np.abs(g.X) < 6) & (g.AY < 1.9) & ((g.Z < 1) | (np.abs(g.Z - 3.5) < 0.5)), "steel2")
        g.fill((np.abs(g.X) < 6) & (g.AY < 0.5) & (g.Z < 3.5), "gunmetal")
        g.g[(np.hypot(np.mod(g.X, 3) - 1.5, g.Z - 2) < 0.8) & (g.AY < 1)] = 0
        g.fill((np.abs(g.X) < 6) & (g.AY > 1.4) & (g.AY < 1.9) & (g.Z > 3.4) & (np.mod(g.X, 1.5) < 0.5), "steel", only_solid=True)
        n = noise(g, 1.6, 72)
        g.g[np.abs(g.X) > 6.4 - n * 2.6] = 0
        g.g[(g.X > 2.8) & (g.Y < -0.4) & (g.Z > 2)] = 0
        put(m, g, 0, 0, -0.55, 0.0, 0.14, 1)
    else:
        r = np.hypot(m.X, m.Z + 2.5) + 0
        n = noise(m, 2.4, 73)
        on = (r < 8) & (np.abs(m.Y) < 4.6 - n * 2.2) & (np.abs(m.X) < 6.6 - n * 2)
        m.fill(on & (r > 7.1), "steel")
        m.fill(on & (r > 7.6) & (np.abs(m.Y - 1) < 0.8), "war_red2")
        m.fill(on & (r > 5.8) & (r < 7.3) & (np.mod(m.Y, 2.5) < 0.8), "gunmetal")
        m.fill(on & (r > 5.3) & (r < 5.9) & (np.mod(m.Y, 2.5) < 0.8), "steel2")
        m.g[(n > 0.62) & (r > 7)] = 0
        m.fill((m.g != 0) & (n > 0.56) & (r > 7), "soot")
    finish(m, "vx_wreck_chunk_%d" % k, 710 + k, [(-4.2, -0.8)] if k == 2 else [])


MODELS = {"large": large, "medium": medium, "small": small, "chunk_0": lambda: chunk(0), "chunk_1": lambda: chunk(1), "chunk_2": lambda: chunk(2)}

if __name__ == "__main__":
    for q in sys.argv[1:] or MODELS:
        MODELS[q]()
