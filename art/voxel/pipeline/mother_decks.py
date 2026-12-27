"""Aboard the motherships and war bases (stations/mother_deck.gd). What stands
on their decks: landing pads, the ship's core, drives, broadside guns,
columns, stalls, homes, a ship on the slip, the war table and the bridge.
Concord citadel (white, gold, straight) and Rustbanner scrap town here; the
Vharr's grown pieces are in mother_hive.py.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/mother_decks.py [concord|rust] [piece ...]

Out: vx_md_<fleet>_<piece>. Fine voxels (finer.py), written in world voxels:
a floor tile is 16 x 16, x = east, +y = NORTH, z = up; the camera sees tops
and SOUTH faces. A sheet may be 16384 wide at most, so the ship on the slip is
two halves (ribs, ribs_e) and the crane a tower and a jib (crane, crane_jib):
JOINS in mother_deck.gd says where the second one goes.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
from depth import STYLES, name_seed  # noqa: E402
from finer import K, KI, V  # noqa: E402

M = V.M
ST = {"concord": "white", "rust": "clan"}
CLOTH = {"concord": ("banner", "gold2"), "rust": ("olive", "ochre2")}
# old iron: where it has rubbed bare, and where the wet has run
WORN = {"rusty": "rust_streak", "olive": "olive2", "ochre2": "rusty", "gunmetal": "gunmetal2", "rust_streak": "rusty", "bark": "bark2", "ochre": "ochre2"}

# ------------------------------------------------------------------ helpers


def grid(m):
    return np.broadcast_arrays(*m._grid())


def disc(m, x, y, r, z0, z1, mat, r0=0.0):
    """A round slab, or a ring from r0 to r."""
    X, Y = m.xy()
    d = np.hypot(X - x, Y - y)
    return m.col((d <= r) & (d >= r0), z0, z1, mat)


def ell(m, a, b, z0, z1, mat, a0=0.0, b0=0.0, x=0.0, y=0.0):
    X, Y = m.xy()
    on = np.hypot((X - x) / a, (Y - y) / b) <= 1
    if a0:
        on &= np.hypot((X - x) / a0, (Y - y) / b0) >= 1
    return m.col(on, z0, z1, mat)


def pipe(m, pts, r, mat, clamp=None):
    """A pipe or cable through these points, with a collar at every bend."""
    for a, b in zip(pts, pts[1:]):
        m.bar(a, b, r, mat)
    if clamp:
        for p in pts[1:-1]:
            m.dot(p[0], p[1], p[2], clamp, r + 0.45)


def bolts(m, pts, mat, r=0.5):
    for x, y, z in pts:
        m.dot(x, y, z, mat, r)


def lamp(m, x, y, z, mat="lamp_amber", case="gunmetal", w=1.5):
    """A lamp on a south face at y: a hood over it, the light set in."""
    m.box(x - w - 0.5, y - 1, z - 1.5, x + w + 0.5, y, z + 1.5, case)
    m.box(x - w, y - 1, z - 1, x + w, y - 0.5, z + 1, mat)
    m.box(x - w - 0.5, y - 2, z + 1, x + w + 0.5, y, z + 1.5, case)


def dial(m, x, y, z, r=1.5, face="ivory", rim="brass", hand="war_red"):
    m.cylinder((x, y - 1, z), r + 0.5, 1, "y", rim)
    m.cylinder((x, y - 1, z), r, 0.5, "y", face)
    m.bar((x, y - 1, z), (x + r * 0.6, y - 1, z + r * 0.5), 0.3, hand)


def wheel(m, x, y, z, r, mat, spoke=None, w=1.0):
    """A hand wheel facing south."""
    X, Y, Z = m._grid()
    d = np.hypot(X - x, Z - z)
    on = (Y > y - w) & (Y < y)
    m.fill((d < r) & (d > r - 1) & on, mat)
    for k in range(3):
        a = math.pi / 2 + k * math.tau / 3
        m.bar((x, y - w / 2, z), (x + (r - 0.5) * math.cos(a), y - w / 2, z + (r - 0.5) * math.sin(a)), 0.35, spoke or mat)
    m.dot(x, y - w / 2, z, spoke or mat, 0.9)


def aged(m, seed, much=0.36, run=0.3):
    """Rubbed patches with clean edges, and rust that has run down from rims:
    no speckle, it only makes noise at this size."""
    n = F.noise3(m.g.shape, 9, seed)
    streak = F.noise3((m.sx, m.sy, max(3, m.sz // 5)), 3.2, seed + 1)
    streak = np.repeat(streak, 6, axis=2)[:, :, :m.sz]
    was = m.g.copy()
    for a, b in WORN.items():
        on = was == M[a]
        m.g[on & (n > 1 - much)] = M[b]
        if a in ("gunmetal", "olive", "ochre2", "ochre"):
            m.g[on & (streak > 1 - run) & (n < 0.5)] = M["rust_streak"]
    return m


def fit(m):
    """Cut the empty border off, the same on both sides, so that the middle stays the middle."""
    on = m.g.any(axis=2)
    for ax in (0, 1):
        i = np.nonzero(on.any(axis=1 - ax))[0]
        k = min(i[0], on.shape[ax] - 1 - i[-1])
        if k:
            m.g = m.g[k:-k] if ax == 0 else m.g[:, k:-k]
            on = m.g.any(axis=2)
    m.sx, m.sy = m.g.shape[:2]
    m.cx, m.cy = m.sx / 2.0, m.sy / 2.0
    return m


def done(m, f, seed, soft=True, **kw):
    if f == "rust":
        aged(m, seed, **kw)
    m.soft = soft
    return m


def crate(m, x, y, z, w, d, h, mat, trim):
    m.box(x, y, z, x + w, y + d, z + h, mat)
    for a in (x, x + w - 0.5):
        m.box(a, y, z, a + 0.5, y + 0.5, z + h, trim)
        m.box(a, y, z + h - 0.5, a + 0.5, y + d, z + h, trim)
    for b in (z, z + h - 0.5):
        m.box(x, y, b, x + w, y + 0.5, b + 0.5, trim)


# ================================================================= harbour

PAD = [(-52, -16), (-40, -27), (40, -27), (52, -16), (52, 16), (40, 27), (-40, 27), (-52, 16)]


def pad(f):
    """A low landing pad, painted for the fleet; your ship stands on it."""
    m = V.Model(108, 58, 4)
    X, Y = m.xy()
    m.polygon(PAD, 0, 1.5, "rock2" if f == "concord" else "rusty")
    ins = m.g[:, :, 0] > 0
    # distance to the edge of the pad
    edge = np.minimum(np.minimum(52 - np.abs(X), 27 - np.abs(Y)), (52 + 27 - 11 - np.abs(X) * 11 / 12 - np.abs(Y) + 6.6 - 11 + 1.1) * 0.737)
    top = lambda on, mat: m.col(ins & on, 1, 1.5, mat)
    if f == "concord":
        for k in range(-52, 53, 13):                     # stone-grey plates, a groove between them
            m.col(ins & (np.abs(X - k) < 0.3), 1, 1.5, "rock3")
        for q in (-9, 9):
            m.col(ins & (np.abs(Y - q) < 0.3), 1, 1.5, "rock3")
        r = np.hypot(X, Y)
        top((r > 14) & (r < 16), "ivory")
        top((r > 17) & (r < 17.6), "gold2")
        for k in range(12):
            a = k * math.tau / 12
            u, w = X * math.cos(a) + Y * math.sin(a), -X * math.sin(a) + Y * math.cos(a)
            top((u > 17.5) & (u < (21 if k % 3 == 0 else 19)) & (np.abs(w) < 0.6), "gold2")
        for s in (1, -1):                                # where the nose goes: chevrons
            for k in range(3):
                u = X * s - 24 - k * 5
                top((np.abs(u + np.abs(Y) * 0.8) < 1.2) & (np.abs(Y) < 6), "ivory2" if k else "gold2")
        top((np.abs(np.abs(Y) - 20.5) < 0.6) & (np.abs(X) < 38) & (np.floor(X / 4) % 2 == 0), "ivory2")
        for x in (-32, 32):                              # floor hatches: fuel and power
            for y in (-14.5, 14.5):
                m.box(x - 4, y - 2.5, 1, x + 4, y + 2.5, 1.5, "gunmetal")
                m.box(x - 3.5, y - 2, 1, x + 3.5, y + 2, 1.5, "ore_grey")
                m.box(x - 1, y - 0.5, 1, x + 1, y + 0.5, 1.5, "gunmetal2")
    else:
        for k in range(-52, 52, 13):                     # laid out of old plates, no two alike
            for q in (-27, -9, 9):
                rr = random.Random(k * 31 + q)
                sel = (X >= k) & (X < k + 13) & (Y >= q) & (Y < q + 18)
                c = rr.choice(["rusty", "rust_streak", "olive", "gunmetal", "ochre2", "rusty"])
                top(sel, c)
                if rr.random() < 0.35:                   # chequer plate
                    top(sel & ((np.floor(X) + np.floor(Y)) % 3 == 0) & (np.floor(X * 2) % 2 == 0), WORN[c])
                m.col(ins & sel & ((X < k + 0.5) | (Y < q + 0.5)), 1, 1.5, "soot")
                for a in (k + 1.5, k + 11.5):
                    for b in (q + 1.5, q + 9, q + 16.5):
                        if rr.random() < 0.85:
                            m.col(ins & (np.hypot(X - a, Y - b) < 0.6), 1.5, 2, "steel2")
        cross = (np.abs(np.abs(X) - np.abs(Y) * 1.6 - 6) < 1.3) & (np.abs(X) < 34)
        top(cross & (F.noise3((m.sx, m.sy, 2), 4, 5)[:, :, 0] < 0.66), "ochre")     # paint, worn through
        for x, y, w, d, c in ((-22, 12, 9, 6, "olive"), (17, -19, 8, 7, "gunmetal"), (30, 6, 7, 5, "rusty")):
            m.box(x, y, 1.5, x + w, y + d, 2, c)          # patches welded on
            m.col(K.ring_of_rect(m, x, y, x + w, y + d, 0.5), 1.5, 2, "soot")
    n = F.noise3((m.sx, m.sy, 2), 11, 8)[:, :, 0]         # burnt by every landing
    burnt = np.hypot(X / 19, Y / 10) + (n - 0.5) * 0.9
    m.col(ins & (burnt < 0.42), 1, 1.5, "soot" if f == "rust" else "rock3")
    rim = ins & (edge < 2)
    m.col(rim, 1, 2, "gold2" if f == "concord" else "hazard")
    if f == "rust":
        m.col(rim & ((np.floor(X) + np.floor(Y)) % 6 < 3), 1.5, 2, "hazard_k")
    else:
        m.col(rim & (edge > 0.9), 1.5, 2, "ivory2")
    for x, y in PAD + [(0, -26), (0, 26)]:
        x, y = x * 0.94, y * 0.9
        disc(m, x, y, 2.2, 1, 2.5, "gunmetal")
        disc(m, x, y, 1.5, 2, 3, "teal_glow" if f == "concord" else "furnace")
        disc(m, x, y, 0.6, 2.5, 3, "gunmetal2")
    return done(m, f, 4, soft=False, much=0.3)


def crane(f):
    """Harbour crane: the tower and its cab (the jib is its own model)."""
    m = V.Model(20, 20, 68)
    m.block(-9, -8, 0, 9, 8, 4, "gunmetal", 1)
    m.box(-9, -8, 4, 9, 8, 5, "soot")
    K.hazard(m, K.ring_of_rect(m, -9, -8, 9, 8, 1.5))
    c = 0
    at = lambda sx, sy, z: (c + sx * (6 - 2.6 * (z - 5) / 52), sy * (5.5 - 2 * (z - 5) / 52), z)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.bar(at(sx, sy, 4.5), at(sx, sy, 57), 1.0, "ochre2")
            m.block(at(sx, sy, 5)[0] - 1.8, sy * 5.5 - 1.8, 5, at(sx, sy, 5)[0] + 1.8, sy * 5.5 + 1.8, 7, "gunmetal", 0.5)
    for i, z in enumerate(range(8, 56, 8)):              # lattice, all four sides
        for sy in (-1, 1):
            m.bar(at(-1, sy, z), at(1, sy, z), 0.5, "ochre2")
            m.bar(at(-1 if i % 2 else 1, sy, z), at(1 if i % 2 else -1, sy, z + 8), 0.45, "ochre")
        for sx in (-1, 1):
            m.bar(at(sx, -1, z), at(sx, 1, z), 0.5, "ochre2")
    for x in (c - 1.2, c + 1.2):                         # the way up
        m.bar((x, -1, 5), (x, -1, 56), 0.35, "steel2")
    for z in range(7, 56, 2):
        m.box(c - 1, -1.4, z, c + 1, -0.8, z + 0.5, "steel2")
    m.cylinder((c, 0, 55), 6.5, 2, "z", "gunmetal")      # turntable
    m.block(-8, -5.5, 57, 7, 5, 66, "ochre", 1)          # cab
    m.block(-8.5, -6, 66, 7.5, 5.5, 67, "ochre2", 1)
    m.box(-6.5, -6, 60, 5.5, -5, 65, "soot")
    m.box(-6, -5.6, 60.5, 5, -5.1, 64.5, "window_dim")
    for x in (-2.5, 1):
        m.box(x, -6, 60, x + 0.5, -5, 65, "soot")
    m.box(-4, -5.4, 60.5, -2.7, -5, 63, "gunmetal2")     # someone in it
    m.box(-7, -6, 58, 6, -5.4, 59, "hazard")
    bolts(m, [(x, -5.7, 58) for x in range(-7, 8, 2)], "gunmetal2", 0.4)
    return done(m, f, 9)


def crane_jib(f):
    """The jib, its cables and the hook. Its foot is 28 voxels up the tower, whose middle is at x = -17."""
    up = 28
    m = V.Model(58, 14, 50)
    for y in (-3, 3):
        m.bar((-27, y, 68 - up), (27, y, 69 - up), 0.75, "rusty")
    m.bar((-26, 0, 73 - up), (25, 0, 71.5 - up), 0.7, "rusty")
    for i, x in enumerate(range(-25, 25, 4)):
        for y in (-3, 3):
            m.bar((x, y, 68.4 - up), (x + 2, 0, 72.5 - up), 0.4, "ochre2")
            m.bar((x + 2, 0, 72.5 - up), (x + 4, y, 68.6 - up), 0.4, "ochre")
        m.bar((x, -3, 68.4 - up), (x + 4, 3, 68.4 - up), 0.4, "ochre2")
    m.bar((-17.5, 0, 72 - up), (-17.5, 0, 77.5 - up), 0.9, "gunmetal")
    m.dot(-17.5, 0, 77.6 - up, "red_glow", 0.8)
    m.bar((-17.5, 0, 77 - up), (23, 0, 71.5 - up), 0.35, "steel2")
    m.bar((-17.5, 0, 77 - up), (-27, 0, 70 - up), 0.35, "steel2")
    m.block(-28.5, -4.5, 60 - up, -23, 4.5, 68 - up, "soot", 0.5)            # counterweights
    for z in (62, 64.5):
        m.box(-28.5, -4.6, z - up, -23, -4.1, z + 0.5 - up, "rusty")
    m.block(17, -4, 66 - up, 23, 4, 68 - up, "gunmetal", 0.5)                # trolley
    for y in (-1.2, 1.2):
        m.bar((20, y, 38 - up), (20, y, 67 - up), 0.35, "steel2")
    m.block(17.5, -2.5, 34 - up, 22.5, 2.5, 38 - up, "hazard", 0.5)
    m.box(17.4, -2.6, 35.5 - up, 22.6, -2, 36.5 - up, "hazard_k")
    m.bar((20, 0, 34 - up), (20, 0, 32 - up), 0.8, "steel2")
    for k in range(9):
        a, b = (math.pi * (0.5 - (k + q) / 6.5) for q in (0, 1))
        m.bar((20 + 2.2 * math.cos(a), 0, 30.4 - up + 2.0 * math.sin(a)), (20 + 2.2 * math.cos(b), 0, 30.4 - up + 2.0 * math.sin(b)), 0.75, "steel2")
    m.dot(27, 0, 70.4 - up, "red_glow", 0.8)
    return done(m, f, 9)


def ribs_whole():
    """A ship half cut up on the slip: keel, ribs and the plates left on her."""
    m = V.Model(158, 62, 46)
    k_of = lambda x: 1.0 - (abs(x) / 78.0) ** 2.4
    for x in range(-72, 72, 18):                         # keel blocks: stacked timbers
        for z, w in ((0, 9), (2, 7.5)):
            m.box(x, -w, z, x + 6, w, z + 2, "bark")
            m.box(x, -w, z + 1.5, x + 6, w, z + 2, "bark2")
            for a in (x, x + 3):
                m.box(a, -w - 0.01, z, a + 0.5, -w + 0.5, z + 2, "bark2")
    m.box(-76, -1, 4, 74, 1, 8, "rusty")                 # the keel is an I-beam
    m.box(-76, -3, 4, 74, 3, 5, "rusty")
    m.box(-76, -3, 7.5, 74, 3, 8.5, "rust_streak")
    for x in range(-74, 74, 3):
        bolts(m, [(x, -2.3, 8.5), (x, 2.3, 8.5)], "gunmetal", 0.4)
    for i, x in enumerate(range(-66, 70, 11)):
        k = k_of(x)
        w, h = 27 * k + 3, 32 * k + 7
        last = None
        for t in range(0, 181, 4):
            a = math.radians(t)
            p = (x, -w * math.cos(a), 8 + h * math.sin(a) * (0.9 if t > 90 else 1.0))
            gone = i in (5, 6) and 40 < t < 140          # cut away amidships
            if last and not gone and not was:
                mat = "rust_streak" if i % 3 else "gunmetal"
                m.bar(last, p, 1.0, mat)                 # a web and two flanges
                for s in (-1, 1):
                    m.bar((x + s, last[1], last[2]), (x + s, p[1], p[2]), 0.5, "rusty" if i % 3 else "steel2")
            if last and gone != was:                     # the cut still shows bright
                m.dot(p[0], p[1], p[2], "bare_metal", 1.3)
            last, was = p, gone
    X, Y, Z = grid(m)
    k = np.clip(1.0 - (np.abs(X) / 78.0) ** 2.4, 0, 1)
    d = np.hypot(Y / (27 * k + 3), (Z - 8) / (32 * k + 7))
    ang = np.arctan2(Z - 8, Y)
    for q in (0.42, 1.05, math.pi - 1.05, math.pi - 0.42):                   # stringers along her
        m.fill((np.abs(X) < 67) & (np.abs(ang - q) < 0.022) & (np.abs(d - 0.97) < 0.03) & ~((np.abs(X - 2) < 15) & (np.abs(q - 1.57) < 0.9)), "gunmetal", only_empty=True)
    rnd = random.Random(5)
    skin = (d > 0.965) & (d < 1.025)
    n = F.noise3(m.g.shape, 7, 6)
    for _ in range(24):                                  # what plating is left
        x0 = rnd.randint(-6, 5) * 11
        a0 = rnd.choice([0.1, 0.4, 0.72, math.pi - 0.4, math.pi - 0.72, math.pi - 1.05])
        mat = rnd.choice(["olive", "rusty", "ochre2", "gunmetal", "rusty"])
        w = rnd.choice([11, 11, 9])
        on = skin & (X > x0) & (X < x0 + w) & (ang > a0) & (ang < a0 + 0.32) & (Z > 8.5)
        m.fill(on & (n < 0.66), mat, only_empty=True)
        m.fill(on & ((X < x0 + 0.5) | (ang < a0 + 0.02)) & (m.g == M[mat]), "soot")
        m.fill(on & (np.floor(X * 2) % 4 == 0) & (np.abs(ang - a0 - 0.05) < 0.02) & (m.g == M[mat]), "steel2")
    m.cylinder((-77, 0, 16), 6, 9, "x", "gunmetal", r2=8)                    # her last thruster
    for x, r in ((-77, 6.8), (-73, 7.6)):
        m.cylinder((x, 0, 16), r, 1, "x", "rusty")
    m.cylinder((-77.5, 0, 16), 5, 3, "x", "soot")
    m.cylinder((-77.5, 0, 16), 2, 2.5, "x", "rock1")
    m.block(-12, -7, 8, 2, 7, 18, "soot", 1)             # her reactor, bare
    for x in (-11, -8, -5, -2):
        m.box(x, -7.6, 9, x + 0.8, -7, 17, "gunmetal")
        m.box(x + 1.1, -7.2, 10.5, x + 2.4, -6.5, 15.5, "ember")
    m.block(-9, -4, 18, -1, 4, 19.5, "gunmetal", 1)
    pipe(m, [(-5, 0, 19), (-5, 0, 23), (6, 3, 23), (6, 3, 9)], 0.8, "copper", "brass")
    for x, y in ((-30, -26), (8, -27), (44, -22)):       # cutters' gas bottles and lamps
        m.box(x, y, 0, x + 7, y + 5, 1, "gunmetal")
        for a, c in ((1.8, "ochre2"), (4.6, "olive")):
            m.cylinder((x + a, y + 2.5, 1), 1.3, 6, "z", c)
            m.cylinder((x + a, y + 2.5, 7), 0.7, 1, "z", "brass")
        m.sag((x + 2, y + 1.5, 7), (x - 4, y + 3, 0.6), 1, 0.45, "war_red")
        m.bar((x + 6.4, y + 4, 0), (x + 6.4, y + 4, 16), 0.45, "steel2")
        m.block(x + 2.5, y + 2, 15, x + 10, y + 5, 19, "gunmetal", 0.5)
        m.box(x + 3, y + 1.6, 15.5, x + 9.5, y + 3, 18.5, "lamp_amber")
    return aged(m, 12, 0.34)


_SLIP = []


def ribs(f, east=False):
    if not _SLIP:
        _SLIP.append(ribs_whole())
    m = V.Model(79, 62, 46)
    n = m.sx
    m.g[:] = _SLIP[0].g[n:] if east else _SLIP[0].g[:n]
    m.soft = False
    m.whole = True                                       # the halves meet: keep their width
    return m


# =================================================================== works


def core_base(f):
    m = V.Model(66, 48, 44)
    X, Y = m.xy()
    if f == "concord":
        disc(m, 0, 0, 23.5, 0, 2.5, "rock2")
        disc(m, 0, 0, 23, 2.5, 3, "rock3")
        disc(m, 0, 0, 21, 3, 6, "ivory2")
        a = np.arctan2(Y, X)
        r = np.hypot(X, Y)
        disc(m, 0, 0, 20.6, 5, 6, "ivory", r0=18)
        m.col((r > 18) & (r < 21) & (np.abs(np.sin(a * 6)) < 0.045), 5.5, 6, "rock2")            # twelve stones
        disc(m, 0, 0, 17.5, 5.5, 6, "gold2", r0=16.6)
        disc(m, 0, 0, 16.6, 5.5, 6, "rock2", r0=10)
        m.col((r > 10.5) & (r < 16) & (np.abs(np.sin(a * 12)) > 0.55), 5.5, 6, "gunmetal")       # a grating over the works
        m.col((r > 21) & (r < 23) & (np.abs(np.sin(a * 9)) < 0.12), 2.5, 3.5, "teal_glow_dim")
        for z, q in ((6, 10), (8, 9), (10, 8)):
            disc(m, 0, 0, q, z, z + 2, "ivory2")
            disc(m, 0, 0, q, z + 1, z + 1.5, "gold2", r0=q - 0.6)
        m.cylinder((0, 0, 12), 5.5, 30, "z", "teal_glow_dim")                                    # the column of light
        m.cylinder((0, 0, 12), 3, 30.5, "z", "teal_glow")
        for k in range(8):                                                                       # held in ribs of gold
            q = (k + 0.5) * math.tau / 8
            m.bar((6 * math.cos(q), 6 * math.sin(q), 12), (6 * math.cos(q), 6 * math.sin(q), 41), 0.5, "gold2")
        for z in (12, 21.5, 31, 40):
            disc(m, 0, 0, 6.8, z, z + 1, "gold2", r0=5.2)
        disc(m, 0, 0, 7.4, 41, 42.5, "ivory2", r0=5)                                             # open at the top: you look down into it
        disc(m, 0, 0, 7.4, 42, 43, "gold2", r0=6.4)
        for k in range(4):                                                                       # four masts round it
            q = math.pi / 4 + k * math.pi / 2
            x, y = 17 * math.cos(q), 14 * math.sin(q)
            m.block(x - 3, y - 3, 6, x + 3, y + 3, 8, "rock2", 0.5)
            m.block(x - 2.2, y - 2.2, 8, x + 2.2, y + 2.2, 30, "ivory2", 0.8)
            m.box(x - 1.2, y - 2.3, 11, x + 1.2, y - 1.6, 28, "rock2")
            m.box(x - 0.5, y - 2.3, 12, x + 0.5, y - 1.4, 27, "lamp_amber")
            for z in (15.5, 19.5, 23.5):
                m.box(x - 1.2, y - 2.4, z, x + 1.2, y - 1.6, z + 0.5, "gold2")
            m.block(x - 3, y - 3, 30, x + 3, y + 3, 31, "gold2", 0.5)
            m.block(x - 2.4, y - 2.4, 31, x + 2.4, y + 2.4, 32.5, "ivory2", 0.5)
            m.dot(x, y, 33, "teal_glow", 1.0)
            pipe(m, [(x * 0.86, y * 0.86, 29), (x * 0.6, y * 0.6, 34), (x * 0.36, y * 0.36, 36)], 0.6, "copper", "gold2")
        for s, x in ((1, -31), (-1, 31)):                                                        # control desks
            x0, x1 = sorted((x, x + s * 6))
            m.block(x0 + 0.5, -19.5, 0, x1 - 0.5, -8.5, 1.5, "rock2", 0.5)
            m.block(x0, -20, 1.5, x1, -8, 7.5, "ivory2", 0.8)
            m.box(x0, -20.1, 5.5, x1, -7.9, 6, "gold2")
            for y in (-18.5, -14.5, -10.5):
                m.box(x0 + 1, y - 0.5, 7.5, x1 - 1, y + 2, 8, "gunmetal2")
                m.box(x0 + 1.5, y, 7.5, x1 - 2.5, y + 1.5, 8.5, "cyan_dim")
                m.dot(x1 - 1.7, y + 0.8, 8, "lamp_amber" if y < -12 else "lamp_green", 0.5)
            m.box(x0 + 1.5, -20.3, 2.5, x1 - 1.5, -19.8, 4.5, "rock2")
        return done(m, f, 5)
    # rust: a blast furnace with a flywheel standing over it
    m.block(-26, -14, 0, 26, 18, 4, "soot", 1)
    m.block(-25.5, -13.5, 4, 25.5, 17.5, 5, "gunmetal", 1)
    K.hazard(m, K.ring_of_rect(m, -25.5, -13.5, 25.5, 17.5, 1.5))
    m.cylinder((0, 3, 5), 16, 20, "z", "rusty", r2=12)
    m.cylinder((0, 3, 25), 12, 8.5, "z", "gunmetal", r2=8)
    a = np.arctan2(Y - 3, X)
    for z in (5, 11.5, 18, 24.5):                        # hoops, bolted
        r = 16.6 - (z - 5) * 0.2
        disc(m, 0, 3, r + 0.3, z, z + 1.5, "ochre2", r0=r - 2)
        bolts(m, [((r + 0.3) * math.cos(q), 3 + (r + 0.3) * math.sin(q), z + 0.75) for q in np.arange(24) * math.tau / 24], "gunmetal", 0.55)
    X3, Y3, Z3 = m._grid()
    r3 = np.hypot(X3, Y3 - 3)
    seam = np.abs(np.sin(a * 5 + 0.3))[:, :, None] < 0.045
    m.fill(seam & (r3 > 15.4 - (Z3 - 5) * 0.2) & (Z3 > 5) & (Z3 < 25), "soot", only_solid=True)
    m.fill((np.abs(np.sin(a * 6))[:, :, None] < 0.16) & (Z3 > 27) & (Z3 < 31.5) & (r3 > 7.4), "ember", only_solid=True)
    disc(m, 0, 3, 8.6, 33, 34, "rusty", r0=6.4)
    disc(m, 0, 3, 6.5, 32.5, 33.5, "molten")
    m.block(-8, -16, 5, 8, -8, 18, "gunmetal", 1)        # its mouth, an arch of brick
    arch = (np.hypot(X3 / 5.5, np.maximum(Z3 - 11, 0) / 5) < 1) & (Z3 > 5.5) & (np.abs(X3) < 5.5)
    ring = (np.hypot(X3 / 7.2, np.maximum(Z3 - 11, 0) / 6.6) < 1) & (Z3 > 5) & (np.abs(X3) < 7.2)
    m.fill(ring & (Y3 < -15.5) & (Y3 > -16.6), "rust_streak")
    q3 = np.floor(np.where(Z3 > 11, np.arctan2(Z3 - 11, X3) * 5, Z3 * 0.7))
    m.fill(ring & (Y3 < -15.5) & (Y3 > -16.6) & (q3 % 2 == 0), "rusty")
    m.fill(arch & (Y3 < -12), 0)
    m.fill(arch & (Y3 < -11.5) & (Y3 > -12.5), "furnace")
    m.fill(arch & (Y3 < -12) & (Z3 < 8.5 + np.sin(X3 * 1.3) * 0.8) & (Y3 > -15), "molten")
    for x in (-3.5, 0, 3.5):
        m.bar((x, -16, 5.5), (x, -16, 14), 0.45, "soot")
    m.box(-5, -23, 0, 5, -14, 2.5, "soot")               # the run the slag goes down
    m.box(-2, -23.5, 1.5, 2, -14, 2.5, "molten")
    for x in (-2.5, 2):
        m.box(x, -23.5, 1.5, x + 0.5, -14, 3.5, "gunmetal")
    for s in (-1, 1):                                    # stoves, piped over the top
        x = s * 22
        m.cylinder((x, 8, 5), 4, 24, "z", "gunmetal")
        m.ellipsoid((x, 8, 29), (4, 4, 2.5), "gunmetal")
        for z in (9, 15, 21, 27):
            disc(m, x, 8, 4.5, z, z + 1, "ochre2", r0=3)
        pipe(m, [(x, 8, 30), (x, 8, 36), (s * 6, 8, 36), (s * 4, 6, 33)], 1.1, "copper", "brass")
        lamp(m, x, 4.2, 18)
        dial(m, x, 4.2, 12.5)
    for x in (12.5, 15.5):                               # a ladder up her side
        m.bar((x, -9.5, 5), (x - 3, -5.5, 27), 0.4, "steel2")
    for k in range(9):
        t = k / 9 + 0.05
        m.bar((12.5 - 3 * t, -9.5 + 4 * t, 5 + 22 * t), (15.5 - 3 * t, -9.5 + 4 * t, 5 + 22 * t), 0.4, "steel2")
    m.ellipsoid((-19, -9, 5), (4, 3, 3.4), "soot")       # coal and a shovel
    bolts(m, [(-21, -10, 7), (-18, -11, 7), (-17, -8, 8), (-20, -8, 8)], "gunmetal2", 0.9)
    m.bar((-14, -11, 5), (-13, -8.5, 14), 0.45, "bark")
    m.block(-15.3, -12, 5, -12.7, -10.6, 8, "steel2", 0.5)
    return done(m, f, 7)


def core(f):
    """The part that turns: Concord's rings, the clans' flywheel."""
    if f == "concord":
        m = V.Model(40, 40, 6)
        X, Y = m.xy()
        a = np.arctan2(Y, X)
        r = np.hypot(X, Y)
        disc(m, 0, 0, 17, 1, 4, "gold2", r0=13.5)
        disc(m, 0, 0, 16.2, 1.5, 4.5, "ivory2", r0=14.3)
        disc(m, 0, 0, 15.8, 4, 5, "ivory", r0=14.7)
        m.col((r > 14.7) & (r < 15.8) & (np.abs(np.sin(a * 18)) < 0.3), 4.5, 5, "rock2")
        m.col((r > 13) & (r < 14.2) & (np.sin(a * 24) > 0.2), 1.5, 3, "gold2")                 # teeth
        for k in range(6):
            q = k * math.tau / 6
            c, s = math.cos(q), math.sin(q)
            u, w = X * c + Y * s, -X * s + Y * c
            m.col((np.abs(u - 15.3) < 3) & (np.abs(w) < 2.2), 0.5, 5, "ivory2")
            m.col((np.abs(u - 15.3) < 2.4) & (np.abs(w) < 1.6), 5, 5.5, "gold2")
            m.col((np.abs(u - 15.3) < 1.7) & (np.abs(w) < 0.9), 4.5, 6, "teal_glow")
        return done(m, f, 1, soft=False)
    m = V.Model(40, 40, 8)
    X, Y = m.xy()
    a = np.arctan2(Y, X)
    disc(m, 0, 0, 18, 2, 5.5, "rusty", r0=13)
    disc(m, 0, 0, 18.4, 2.5, 4, "gunmetal", r0=17)
    disc(m, 0, 0, 17.2, 5.5, 6, "ochre2", r0=15.6)
    disc(m, 0, 0, 13.8, 5.5, 6, "ochre2", r0=13)
    for k in range(5):
        q = k * math.tau / 5
        c, s = math.cos(q), math.sin(q)
        m.bar((3 * c, 3 * s, 4), (13.5 * c, 13.5 * s, 4), 2.0, "gunmetal", 1.1)
        m.bar((3 * c, 3 * s, 5.4), (13 * c, 13 * s, 4.8), 0.5, "steel2")
    for k in range(24):                                  # the teeth it is turned by
        q = k * math.tau / 24
        u, w = X * math.cos(q) + Y * math.sin(q), -X * math.sin(q) + Y * math.cos(q)
        m.col((u > 17.5) & (u < 19.6) & (np.abs(w) < 1.1), 2.5, 5, "steel2")
        if k % 2:
            m.dot(14.7 * math.cos(q), 14.7 * math.sin(q), 5.6, "steel2", 0.6)
    disc(m, 0, 0, 5, 1, 6.5, "gunmetal")
    disc(m, 0, 0, 5, 6, 7, "ochre2", r0=3.4)
    disc(m, 0, 0, 2.6, 6, 7.5, "molten")
    for k in range(6):
        m.dot(4.2 * math.cos(k * math.tau / 6), 4.2 * math.sin(k * math.tau / 6), 7.2, "steel2", 0.5)
    return done(m, f, 10, soft=False)


def engine(f):
    """One of the drives, lying east to west with its burner aft (west)."""
    s = STYLES[ST[f]]
    rust = f == "rust"
    trim = "ochre2" if rust else "gold2"
    m = V.Model(46, 32, 28)
    X, Y, Z = m._grid()
    m.block(-18, -10, 0, 18, 10, 2.5, s["dark"], 1)
    m.block(-17, -9, 2.5, 17, 9, 4, "gunmetal", 1)
    for x in (-15, 9):                                   # cradles
        m.box(x, -11, 2, x + 5, 11, 9, s["trim"] if rust else "rock2")
        m.box(x + 1.5, -11.5, 2, x + 3.5, 11.5, 11, s["body"])
        bolts(m, [(x + 0.8, -11.2, z) for z in (4, 7)] + [(x + 4.2, -11.2, z) for z in (4, 7)], "steel2", 0.5)
    m.cylinder((-17, 0, 14), 10, 32, "x", s["body"])
    ang = np.arctan2(Z - 14, -Y)
    r = np.hypot(Y, Z - 14)
    body = (r > 9.4) & (X > -16) & (X < 14)
    m.fill(body & (np.abs(np.sin(ang * 4)) < 0.05), "soot" if rust else "rock2", only_solid=True)             # seams along it
    for x in (-13, -5, 3, 11):                           # bands with their lugs
        m.cylinder((x, 0, 14), 10.8, 2, "x", trim)
        m.cylinder((x + 0.5, 0, 14), 11.3, 1, "x", s["dark"])
        for k in range(12):
            q = k * math.tau / 12 + 0.26
            m.dot(x + 1, 11.2 * math.cos(q), 14 + 11.2 * math.sin(q), trim, 0.7)
    fins = (X > -11) & (X < -5) & (ang > 0.95) & (ang < 2.2) & (r < 12) & (r > 9)
    m.fill(fins & (np.floor(X * 2) % 3 == 0), "gunmetal")
    m.cylinder((-22, 0, 14), 11, 6, "x", "gunmetal", r2=9)                                                      # the bell, ringed
    for x, q in ((-22, 11.3), (-19.5, 10.6), (-17.5, 10)):
        m.cylinder((x, 0, 14), q, 0.5, "x", "heat_gold" if not rust else "heat_blue")
    m.fill((X < -18) & (r < 9.6 + (X + 22) * -0.2), 0)
    m.cylinder((-19, 0, 14), 9, 1, "x", "soot")
    m.cylinder((-19.5, 0, 14), 7.5, 1, "x", "furnace" if rust else "teal_glow_dim")
    m.cylinder((-21, 0, 14), 3.5, 3, "x", "molten" if rust else "teal_glow", r2=5)
    m.cylinder((15, 0, 14), 7.5, 2, "x", "gunmetal")
    m.cylinder((17, 0, 14), 6, 4, "x", "gunmetal", r2=3.5)
    for k in range(8):
        q = k * math.tau / 8
        m.dot(17.2, 6.7 * math.cos(q), 14 + 6.7 * math.sin(q), "steel2", 0.6)
    for y in (-6, 0, 6):                                 # feed pipes over the top
        pipe(m, [(18, y * 0.7, 14 + 2), (20, y, 20), (18, y, 25), (4, y * 0.8, 25.4), (3, y * 0.75, 23)], 0.8, "copper", "brass")
    m.sink(-11, -6, 11.5, 17.5, -10.4, 0.8, "soot")      # an eye into the fire
    m.box(-10.5, -9.8, 12, -6.5, -9.2, 17, "window_dim")
    m.box(-8.8, -10.2, 12, -8.3, -9.4, 17, "gunmetal")
    m.block(12, -15, 0, 21, -9, 11, s["body"], 0.5)      # its desk
    m.box(12.5, -14.5, 11, 20.5, -9.5, 11.5, trim)
    m.sink(13, 20, 6, 10.5, -15, 0.5, "dark")
    dial(m, 15, -14.4, 8.3)
    dial(m, 18.4, -14.4, 8.3, 1.0)
    for x, c in ((13.8, "lamp_amber"), (16.5, "green_glow_dim"), (19.2, "lamp_amber")):
        m.dot(x, -15, 4.5, c, 0.55)
    m.bar((16.5, -11, 11.5), (17.5, -12, 14.5), 0.4, "steel2")
    m.dot(17.5, -12, 14.8, "war_red", 0.8)
    return done(m, f, 15)


# ==================================================================== guns


def gun(f, south=False):
    """A broadside gun on its turntable, breech to the room, barrels out."""
    s = STYLES[ST[f]]
    con = f == "concord"
    trim = "gold2" if con else "ochre2"
    m = V.Model(40, 64, 30)
    X, Y = m.xy()
    a = np.arctan2(Y + 8, X)
    r = np.hypot(X, Y + 8)
    disc(m, 0, -8, 19, 0, 2, s["dark"])
    disc(m, 0, -8, 19, 1.5, 3, trim, r0=17.4)
    m.col((r > 17.4) & (r < 19) & (np.abs(np.sin(a * 16)) < 0.35), 2.5, 3, s["dark"])                         # degrees
    disc(m, 0, -8, 17, 1.5, 2, "soot", r0=14.5)
    m.col((r > 14.5) & (r < 16.6) & (np.sin(a * 30) > 0), 2, 2.5, "steel2")                                    # the rack it turns on
    disc(m, 0, -8, 14.3, 2, 4, s["body"])
    disc(m, 0, -8, 13.6, 3.5, 4, s["dark"], r0=13)
    m.block(-12, -20, 4, 12, 2, 8.5, s["body"], 1)
    for x in (-9, 9):
        for y in (-18, -9, 0):
            m.dot(x, y, 8.6, "steel2", 0.6)
    for sx in (-1, 1):                                   # cheeks: thick plate, a pin through it
        x0, x1 = sorted((sx * 9, sx * 12))
        m.box(x0, -16, 8, x1, 3, 18, s["body"])
        m.box(x0, -13, 18, x1, 0, 20.5, s["body"])
        m.box(x0, -13, 20.5, x1, 0, 21, trim)
        for y0, y1 in ((-16, -13), (0, 3)):
            m.box(x0, y0, 17.5, x1, y1, 18, trim)
        m.box(x0 + 0.8, -16.3, 9.5, x1 - 0.8, -15.8, 16.5, s["dark"])
        m.cylinder((sx * 12 - (0 if sx > 0 else 1), -6, 15), 3, 1, "x", trim)
        m.cylinder((sx * 12.5 - (0 if sx > 0 else 1), -6, 15), 1.3, 1, "x", "steel2")
    for x in ((-5, 5) if con else (0,)):
        r = 3.3 if con else 5.8
        body = "ivory2" if con else "gunmetal"
        m.cylinder((x, -18, 15), r, 48, "y", body, r2=r - (0.5 if con else 0.8))
        m.cylinder((x, -14, 15), r + 1, 14, "y", body, r2=r + 0.4)                                               # the sleeve it slides back in
        for y in (0, 12, 22):
            m.cylinder((x, y, 15), r + 0.8, 2, "y", trim)
            m.cylinder((x, y + 0.5, 15), r + 1.1, 1, "y", "hazard" if not con and y == 12 else s["dark"])
        m.cylinder((x, 27, 15), r + 0.9, 3.5, "y", "gunmetal")                                                   # muzzle brake
        for y in (28, 29.2):
            m.cylinder((x, y, 15), r + 1.2, 0.5, "y", "soot")
        m.cylinder((x, 28.5, 15), r - 1.2, 2.5, "y", "teal_glow_dim" if con else "soot")
        w = r + 1
        m.block(x - w, -24, 15 - w, x + w, -14, 15 + w, "gunmetal" if con else "rusty", 1)                       # breech
        if con:                                          # gold only along its edges
            m.col(K.ring_of_rect(m, x - w, -24, x + w, -14, 0.5), 15 + w - 0.5, 15 + w, trim)
            m.box(x - 1.5, -22, 15 + w - 0.5, x + 1.5, -16, 15 + w, "gunmetal2")
        else:
            m.box(x - w, -24, 15 + w - 0.5, x + w, -14, 15 + w, trim)
        m.cylinder((x, -25, 15), r - 0.2, 1.2, "y", "steel2")
        m.cylinder((x, -25.4, 15), r - 1.4, 0.6, "y", "brass")
        wheel(m, x, -25.4, 15, r - 0.8, "brass", "steel2", 0.8)
        for u in (-1, 1):
            m.dot(x + u * (w - 0.8), -24.1, 15 + w - 1.6, "steel2", 0.55)
            m.dot(x + u * (w - 0.8), -24.1, 15 - w + 1.6, "steel2", 0.55)
    for x in ((0,) if con else (-7.4, 7.4)):             # recoil rams
        m.bar((x, -14, 11 if con else 19), (x, 8, 11 if con else 19), 1.3, "gunmetal")
        m.bar((x, 8, 11 if con else 19), (x, 13, 11 if con else 19), 0.8, "bare_metal")
    m.block(-18, -26, 0, -13, -19, 5, s["dark"], 0.5)    # the layer's seat, sight and wheel
    m.block(-17.8, -25.5, 5, -13.2, -20.5, 6.5, "bark", 0.5)
    m.block(-17.8, -26.5, 5, -13.2, -25.5, 11, "bark", 0.5)
    m.bar((-15.5, -18, 5), (-15.5, -17, 14), 0.8, "gunmetal")
    wheel(m, -15.5, -18, 13, 3.2, "brass", "steel2")
    m.bar((-14, -20, 19), (-14, -11, 20), 1.0, "gunmetal")
    m.dot(-14, -20.4, 19, "cyan" if con else "lamp_amber", 0.8)
    if not con:
        for x in (-10.5, 10.5):
            pipe(m, [(x, -12, 21), (x * 0.75, -4, 25), (x * 0.55, 4, 23), (x * 0.45, 9, 20)], 0.75, "copper", "brass")
    if south:
        m.g = m.g[:, ::-1].copy()
    return done(m, f, 18)


def shells(f):
    con = f == "concord"
    s = STYLES[ST[f]]
    trim = "gold2" if con else "ochre2"
    m = V.Model(18, 24, 18)
    m.block(-8, -11, 0, 8, 11, 1.5, s["dark"], 0.5)
    for x in (-7.5, 7.5):
        for y in (-10, 0, 10):
            m.block(x - 0.75, y - 0.75, 1.5, x + 0.75, y + 0.75, 15.5, s["trim"] if con else "rusty", 0.4)
        for z in (6.5, 11.5, 15.5):
            m.bar((x, -10, z), (x, 10, z), 0.45, trim)
    for z in (6.5, 11.5):
        for y in (-7, 7):
            m.bar((-7.5, y, z - 0.2), (7.5, y, z - 0.2), 0.5, trim)
    for z, n in ((4, 3), (9.2, 3), (14, 2)):
        for k in range(n):
            x = (k - (n - 1) / 2) * 4.9
            m.cylinder((x, -10, z), 2.2, 12, "y", "brass" if con else "gunmetal")
            m.cylinder((x, -10.5, z), 2.5, 0.8, "y", "brass" if con else "steel2")
            m.cylinder((x, -10.8, z), 1.0, 0.6, "y", "copper")
            m.cylinder((x, 1, z), 2.4, 1, "y", "copper")
            m.cylinder((x, 2, z), 2.2, 8, "y", "ivory" if con else "hazard", r2=0.5)
            m.cylinder((x, 4.4, z), 1.95, 0.8, "y", "corv_navy" if con else "war_red2")
    return done(m, f, 21)


# ================================================================== street


def column(f):
    """Taller and heavier than a station's: these hold up a warship."""
    m = V.Model(20, 16, 58)
    if f == "concord":
        m.block(-9, -7, 0, 9, 7, 3, "rock2", 1)
        m.block(-8.4, -6.4, 3, 8.4, 6.4, 4, "rock3", 1)
        m.block(-8, -6, 4, 8, 6, 8.5, "ivory2", 1)
        m.box(-8.1, -6.1, 7, 8.1, 6.1, 7.5, "gold2")
        for x in (-5, 5):                                # a pair of fluted shafts
            m.block(x - 2.8, -4, 8.5, x + 2.8, 4, 47, "ivory2", 1)
            for u in (-1.8, 1.8):
                m.box(x + u - 0.3, -4.1, 11, x + u + 0.3, -3.5, 45, "rock4")
            m.box(x - 1, -4.1, 11, x + 1, -3.4, 45, "rock2")
            m.box(x - 0.5, -4.1, 12, x + 0.5, -3.2, 44, "lamp_amber")
            for z in (20.5, 28, 35.5):
                m.box(x - 1, -4.2, z, x + 1, -3.4, z + 0.5, "gold2")
        m.box(-2, -1.5, 8.5, 2, 2, 47, "gunmetal")
        for z in range(11, 46, 4):
            m.box(-2, -1.8, z, 2, -1.2, z + 1, "gunmetal2")
        pipe(m, [(0.8, -2, 9), (0.8, -2, 47)], 0.45, "copper")
        for z in (17, 33):                               # collars
            m.block(-8.2, -5, z, 8.2, 5, z + 2.5, "gold2", 0.5)
            m.box(-8.3, -5.1, z + 1, 8.3, 5.1, z + 1.5, "ivory2")
            bolts(m, [(x, -5.1, z + 1.2) for x in (-6.8, -3.2, 3.2, 6.8)], "gold2", 0.6)
        m.block(-8, -6, 46.5, 8, 6, 48, "gold2", 0.5)
        m.block(-8.8, -6.8, 48, 8.8, 6.8, 50, "ivory2", 0.5)
        m.block(-9.5, -7.5, 50, 9.5, 7.5, 56.5, "ore_grey", 1)
        m.box(-9.6, -7.6, 51, 9.6, 7.6, 51.5, "gold2")
        for x in range(-8, 8, 4):                        # lit coffers in the head
            m.sink(x + 0.5, x + 3.5, 52.5, 55, -7.5, 0.5, "window_dim")
        m.paint_top(K.ring_of_rect(m, -8, -6, 8, 6, 0.5), "gold2")
        m.paint_top(K.ring_of_rect(m, -5, -3.2, 5, 3.2, 0.5), "rock4")
        return done(m, f, 24)
    m.block(-8.5, -7, 0, 8.5, 7, 2, "soot", 0.5)         # girders, pipes and a mast lamp
    m.block(-7.5, -5.5, 2, 7.5, 5.5, 4, "gunmetal", 0.5)
    for x in (-6.5, 6.5):
        bolts(m, [(x, y, 4) for y in (-4.5, 4.5)], "steel2", 0.7)
    for x in (-6, 4):                                    # H-beams
        m.box(x, -4, 4, x + 2, -3, 54, "rusty")
        m.box(x, 3, 4, x + 2, 4, 54, "rusty")
        m.box(x + 0.75, -3, 4, x + 1.25, 3, 54, "rust_streak")
        bolts(m, [(x + 1, -4, z) for z in range(6, 54, 3)], "steel2", 0.4)
    for i, z in enumerate(range(5, 50, 9)):
        m.bar((-5, -3, z), (5, -3, z + 8), 0.6, "ochre2")
        m.bar((5, -2, z), (-5, -2, z + 8), 0.6, "gunmetal")
        m.box(-6, -3.6, z + 8, 6, -2.6, z + 9, "gunmetal")
    m.bar((-1.5, 2.5, 4), (-1.5, 2.5, 54), 1.5, "copper")
    m.bar((1.8, 2.5, 4), (1.8, 2.5, 54), 0.8, "steel2")
    for z in (14, 30, 46):
        disc(m, -1.5, 2.5, 2.1, z, z + 1, "brass")
    m.block(-8, -6, 52, 8, 6, 55, "gunmetal", 0.5)
    m.block(-8.5, -6.5, 55, 8.5, 6.5, 56, "rusty", 0.5)
    bolts(m, [(x, y, 56.2) for x in (-7, -2.3, 2.3, 7) for y in (-5, 5)], "steel2", 0.6)
    m.block(-6, -7, 21, 4, -4, 32, "olive", 0.5)         # a fuse box, its door ajar
    m.sink(-5, 3, 22.5, 30.5, -7, 1, "soot")
    for k, c in enumerate(("ochre2", "war_red", "ochre2", "steel2")):
        m.box(-4.4 + k * 1.9, -6.6, 27, -3.2 + k * 1.9, -5.8, 29.5, c)
        m.dot(-3.8 + k * 1.9, -6.2, 25, "lamp_green" if k != 1 else "lamp_amber", 0.5)
    m.box(3, -9, 22.5, 3.5, -7, 30.5, "olive2")
    m.sag((-5, -6, 21), (-6, -4, 8), 1, 0.4, "soot")
    m.bar((6, -4, 50), (7, -6, 50), 0.5, "steel2")       # the lamp on its arm, caged
    m.bar((7, -6, 50), (7, -6, 43), 0.4, "steel2")
    m.block(5, -7.5, 42, 9, -4.5, 43, "gunmetal", 0.5)
    m.block(5.5, -7.2, 38, 8.5, -4.8, 42, "lamp_amber", 0.5)
    for x in (5.3, 7, 8.7):
        m.box(x - 0.25, -7.7, 37.5, x + 0.25, -7.2, 42, "gunmetal")
    return done(m, f, 25)


def cloth_wave(X, Z):
    return -1.2 * np.sin(Z * 0.22 + X * 0.35) - 0.3


def banner(f):
    """The fleet's colours on a standard."""
    a, b = CLOTH[f]
    con = f == "concord"
    m = V.Model(20, 8, 50)
    X, Y, Z = grid(m)
    pole = "gold2" if con else "steel2"
    disc(m, 0, 1, 3.6, 0, 1.5, "rock2" if con else "soot")
    disc(m, 0, 1, 2.6, 1.5, 2.5, pole if con else "gunmetal")
    m.bar((0, 1.4, 2), (0, 1.4, 47), 0.7, pole)
    m.bar((-9, 1.4, 45.3), (9, 1.4, 45.3), 0.6, pole)
    for x in (-9.2, 9.2):
        m.dot(x, 1.4, 45.3, pole, 1.0)
    if con:
        m.bar((0, 1.4, 47), (0, 1.4, 49.4), 1.2, "gold2", 0.2)
    else:                                                # a gear for a finial
        m.cylinder((0, 0.9, 47.6), 2, 1, "y", "ochre2")
        m.cylinder((0, 0.8, 47.6), 0.8, 1.2, "y", "soot")
    rag = np.random.default_rng(3).random(40) * 5
    x1 = X[:, 0, 0]
    foot = 11.5 + np.abs(x1) * 0.95 if con else 13 + rag[np.floor(x1 / 1.5).astype(int) + 8]
    foot = foot[:, None, None]
    skin = (np.abs(X) < 8) & (Z < 45) & (Z > foot) & (np.abs(Y - cloth_wave(X, Z)) < 0.5)
    if not con:
        skin &= ~((np.hypot((X + 4) / 1.5, (Z - 19) / 2.4) < 1) | (np.hypot((X - 5) / 1, (Z - 40) / 1.4) < 1))              # holes
    m.fill(skin, a)
    m.fill(skin & ((np.abs(X) > 6.8) | (Z < foot + 1.5)), b)                                                                  # hem
    m.fill(skin & (np.abs(np.abs(X) - 5.8) < 0.25), b)
    m.fill(skin & (cloth_wave(X, Z) > 0.55) & (m.g == M[a]), "atlas_green2" if con else "olive2")                            # shade in the folds
    u, w = X, Z - 31
    if con:
        on = (np.abs(np.hypot(u, w) - 4.3) < 0.6) | ((np.abs(u) < 0.55) & (w < 3) & (w > -7)) | ((np.abs(w + np.abs(u) * 0.9 - 2.4) < 0.6) & (np.abs(u) < 3))
    else:
        on = (np.abs(np.abs(u) - np.abs(w)) < 0.9) & (np.abs(w) < 5)
        on |= np.abs(np.hypot(u, w) - 2.6) < 0.6
        m.fill(skin & (np.abs(X - 2.5) < 2.3) & (np.abs(Z - 18) < 2.2), "rust_streak")                                       # a patch, stitched
        m.fill(skin & (np.abs(np.maximum(np.abs(X - 2.5) / 2.3, np.abs(Z - 18) / 2.2) - 1) < 0.14) & (np.floor(X + Z) % 2 == 0), "ochre2")
    m.fill(skin & on, "gold" if con else "ochre")
    for x in range(-7, 8, 2):                            # rings along the bar
        m.dot(x, 1.0, 45, pole, 0.8)
    if con:
        for x in (-8.4, 8.4):                            # cords and tassels
            m.bar((x, 1, 45), (x, 0.6, 36), 0.3, "gold")
            m.bar((x, 0.6, 36), (x, 0.6, 33), 0.4, "gold2", 0.9)
    return done(m, f, 27, soft=False, run=0.0, much=0.0)


def leafy(m, x, y, z, r, rnd, tones, n=9):
    """A clump of leaves: small overlapping blades, light above, dark below."""
    for _ in range(n):
        a, q = rnd.random() * math.tau, rnd.uniform(0.3, 1.0) * r
        dz = rnd.uniform(-0.6, 0.8) * r
        p = (x + q * math.cos(a), y + q * math.sin(a) * 0.8, z + dz)
        m.bar((x, y, z - r * 0.4), p, 0.4, tones[1])
        m.ellipsoid(p, (rnd.uniform(0.7, 1.2), rnd.uniform(0.6, 1.0), 0.7), tones[0] if dz > 0 else tones[1])


def garden(f):
    """Something green: hydroponics, or a tub of weeds and tomatoes."""
    rnd = random.Random(name_seed(f + "garden"))
    m = V.Model(30, 22, 26)
    if f == "concord":
        m.block(-12.5, -8.5, 0, 12.5, 8.5, 1.5, "rock2", 1)
        m.block(-13, -9, 1.5, 13, 9, 7, "ivory2", 1.5)
        m.box(-11, -7, 6, 11, 7, 7, 0)
        m.box(-11, -7, 5, 11, 7, 6, "bark2")
        for x in range(-10, 11, 4):
            m.sink(x - 1.5, x + 1.5, 3, 4.5, -9, 0.5, "window_dim")
        m.box(-13.1, -9.1, 5.5, 13.1, 9.1, 6, "gold2")
        for x in (-12, 12):                              # a grow light on two posts
            m.bar((x, 5, 7), (x, 5, 23), 0.5, "gold2")
        m.block(-12.5, 3.6, 22.5, 12.5, 6.4, 24, "ivory2", 0.5)
        m.box(-11, 3.4, 22, 11, 6, 22.5, "lamp_white")
        for row, y in enumerate((-5, -0.5, 4)):          # rows: herbs, lettuce, vines
            for i in range(6):
                x = -9 + i * 3.6 + rnd.uniform(-0.3, 0.3)
                if row == 0:
                    leafy(m, x, y, 8.3, 1.7, rnd, ("leaf3", "leaf1"), 8)
                    if i % 2:
                        m.dot(x, y - 1.2, 9.6, "lamp_amber" if i == 3 else "ivory", 0.6)
                elif row == 1:
                    for k in range(8):
                        a = k * math.tau / 8 + i
                        m.bar((x, y, 6.5), (x + 1.7 * math.cos(a), y + 1.5 * math.sin(a), 10.4), 0.6, "leaf1" if k % 2 else "leaf3")
                else:
                    m.bar((x, y, 6), (x + 0.4, y + 0.6, 19), 0.35, "bark")
                    for z in (10, 13, 16, 18.5):
                        leafy(m, x, y, z, 1.6, rnd, ("leaf1", "leaf2"), 5)
                        if rnd.random() < 0.6:
                            m.dot(x + rnd.uniform(-1, 1), y - 1.5, z - 0.5, "war_red", 0.8)
        return done(m, f, 30)
    for x, c in ((-7, "olive"), (7, "ochre2")):          # cut-down fuel drums
        m.cylinder((x, 0, 0), 6.4, 9, "z", c)
        for z in (2.5, 5.5):
            disc(m, x, 0, 6.9, z, z + 0.8, c, r0=5.6)
        disc(m, x, 0, 6.8, 8.5, 9.2, "rusty", r0=5.8)
        disc(m, x, 0, 5.6, 7.5, 9.5, 0)
        disc(m, x, 0, 5.9, 6, 8, "bark2")
        m.box(x - 2, -6.9, 3.6, x + 2, -5.9, 5.2, "hazard" if x > 0 else "ivory2")
    for i in range(9):                                   # weeds and a palm in one, tomatoes in the other
        a = i * math.tau / 9
        q = (-7 + 6.5 * math.cos(a), 5.0 * math.sin(a), 15 + 3 * math.sin(i * 2.1))
        mid = (-7 + 3 * math.cos(a), 2.4 * math.sin(a), 19 + 2 * math.sin(i * 2.1))
        m.bar((-7, 0, 13), mid, 0.6, "leaf2")
        m.bar(mid, q, 0.9, "leaf1", 0.3)
        m.bar((mid[0], mid[1] - 0.4, mid[2] + 0.5), (q[0], q[1] - 0.4, q[2] + 0.5), 0.35, "leaf3")
    m.bar((-7, 0, 7), (-7, 0, 15), 1.2, "bark", 0.9)
    for z in (9, 11, 13):
        disc(m, -7, 0, 1.5, z, z + 0.5, "bark2")
    for x, y in ((4, -2), (7, 2), (10, -1.5)):
        m.bar((x, y, 7), (x, y, 21), 0.35, "steel2")
        for z in (11, 14, 17, 20):
            leafy(m, x, y, z, 2.0, rnd, ("leaf3" if z > 16 else "leaf1", "leaf2"), 7)
            m.dot(x + rnd.uniform(-1.4, 1.4), y - 1.8, z - 0.8, "war_red" if rnd.random() < 0.7 else "ochre", 0.9)
    return done(m, f, 31, much=0.3)


def wares(m, kind, x, y, z, rnd):
    """One tray of goods, 5 wide and 5 deep."""
    m.block(x - 2.4, y - 2.4, z, x + 2.4, y + 2.4, z + 0.8, "bark", 0.4)
    m.box(x - 1.9, y - 1.9, z + 0.5, x + 1.9, y + 1.9, z + 0.8, "bark2")
    z += 0.8
    if kind in ("fruit", "greens", "bread"):
        c = {"fruit": ("war_red", "furnace_", "ochre"), "greens": ("leaf3", "leaf1", "atlas_green"), "bread": ("wood_warm", "ochre", "wood_warm")}[kind]
        for a in (-1.3, 0, 1.3):
            for b in (-1.2, 0.2, 1.4):
                q = rnd.choice(c).replace("furnace_", "rust")
                m.ellipsoid((x + a, y + b, z + 0.6), (0.9, 0.8, 0.9), q)
        m.ellipsoid((x + 0.5, y + 0.3, z + 1.6), (0.9, 0.8, 0.9), c[0])
    elif kind == "jars":
        for a, q in ((-1.4, "brass"), (0, "teal2"), (1.4, "rust")):
            for b in (-1, 0.9):
                m.cylinder((x + a, y + b, z), 0.65, 2 + (b > 0), "z", q)
                m.cylinder((x + a, y + b, z + 2 + (b > 0)), 0.45, 0.5, "z", "ivory2")
    elif kind == "cloth":
        for k, q in enumerate(("corv_navy", "war_red2", "fabric_oat2")):
            m.block(x - 1.9, y - 1.6, z + k, x + 1.9, y + 1.6, z + k + 0.9, q, 0.4)
    elif kind == "parts":
        m.cylinder((x - 0.9, y - 1, z + 1.3), 1.3, 0.8, "y", "steel2")
        m.cylinder((x - 0.9, y - 1.2, z + 1.3), 0.5, 1.2, "y", "soot")
        m.bar((x + 1, y - 1.4, z + 0.5), (x + 1.4, y + 1.4, z + 0.5), 0.5, "copper")
        m.block(x - 1.6, y + 0.4, z, x + 0.4, y + 1.8, z + 1.8, "ochre2", 0.4)
        m.dot(x + 1.3, y - 0.6, z + 1.3, "brass", 0.8)
    elif kind == "lamps":
        for a in (-1, 1):
            m.cylinder((x + a, y, z), 0.9, 0.6, "z", "gunmetal")
            m.cylinder((x + a, y, z + 0.6), 0.7, 1.4, "z", "lamp_amber")
            m.cylinder((x + a, y, z + 2), 0.9, 0.5, "z", "gunmetal")
    elif kind == "stew":
        m.cylinder((x, y, z), 2, 2.4, "z", "gunmetal")
        m.cylinder((x, y, z + 2), 1.6, 0.5, "z", "rust")
        m.bar((x + 0.5, y, z + 2), (x + 2, y + 0.8, z + 4.4), 0.35, "bark")


SELLS = {"concord": (("fruit", "greens", "bread"), ("jars", "cloth", "jars"), ("lamps", "parts", "jars")),
         "rust": (("parts", "lamps", "parts"), ("stew", "bread", "jars"), ("cloth", "greens", "lamps"))}


def stall(f, v):
    """A market stall of the fleet's own kind."""
    a, b = CLOTH[f]
    con = f == "concord"
    if con and v == 1:
        b = "ivory2"
    rnd = random.Random(name_seed(f) + v)
    m = V.Model(42, 26, 38)
    X, Y = m.xy()
    wood = "ivory2" if con else ["rusty", "olive", "ochre2"][v]
    trim = "gold2" if con else "bark"
    m.block(-17, -9, 0, 17, -1, 1, "rock2" if con else "soot", 0.5)
    m.block(-16.5, -8.5, 1, 16.5, -1, 9, wood, 0.5)
    for i, x in enumerate(range(-16, 16, 4)):            # panels, or whatever boards there were
        if con:
            m.sink(x + 0.7, x + 3.3, 2.5, 7, -8.5, 0.5, "rock4")
            m.box(x + 1.7, -8.5, 3.5, x + 2.3, -8.1, 6, "gold2")
        else:
            m.box(x, -8.8, 1 + rnd.randint(0, 1), x + 3.6, -8.4, 8.5, rnd.choice([wood, "bark", "rust_streak", "gunmetal"]))
            bolts(m, [(x + 0.8, -8.9, 7.5), (x + 2.8, -8.9, 2.8)], "steel2", 0.4)
    m.block(-18, -10, 9, 18, 0, 10, trim, 0.5)
    m.box(-17.5, -9.5, 9.5, 17.5, -0.5, 10, "wood_warm2" if con else "bark2")
    for i, x in enumerate((-14.5, -8.7, -2.9, 2.9, 8.7, 14.5)):
        wares(m, SELLS[f][v][i % 3], x, -5, 10, rnd)
    m.block(15.4, -3.4, 10, 17.4, -1, 13, "brass", 0.5)  # scales, or the till
    post = "gold2" if con else "steel2"
    for x in (-17.5, 17.5):
        m.bar((x, -8.7, 0), (x, -8.7, 27), 0.6, post)
        m.bar((x, 8.6, 0), (x, 8.6, 32.5), 0.6, post)
        m.bar((x, -8.7, 21), (x, -4, 28), 0.4, post)
    sagging = 1.1 * np.sin((X + 17.5) / 35 * math.pi) * (1.0 if not con else 0.5)
    roof = 30 + Y * 0.28 - sagging * np.cos(np.clip(Y / 11, -1, 1) * 1.4)
    if con:
        stripe = np.where(np.floor((X + 20) / 4) % 2 == 0, M[a], M[b])
    else:                                                # sewn from three old sheets
        q = [("olive", "ochre2", "bark"), ("rusty", "gunmetal", "fabric_oat2"), ("bark", "olive", "rust_streak")][v]
        cuts = np.array([-13, -6, 1, 7, 13])
        stripe = np.array([M[c] for c in (q[0], q[1], q[0], q[2], q[1], q[0])])[np.searchsorted(cuts, X + np.sin(Y * 0.3) * 0.6)]
        seam = np.abs(X[..., None] + (np.sin(Y * 0.3) * 0.6)[..., None] - cuts).min(axis=-1) < 0.3
        stripe = np.where(seam & (np.floor(Y) % 2 == 0), M["ivory2"], stripe)
    cover = (np.abs(X) < 20) & (Y > -12) & (Y < 11)
    if not con:
        cover &= ~(np.hypot((X - 9 + v * 7) / 1.6, (Y - 3) / 1.2) < 1)
    _, _, Z = grid(m)
    on = cover[:, :, None] & (Z > (roof - 1)[:, :, None]) & (Z < roof[:, :, None])
    m.g[on] = np.broadcast_to(stripe[:, :, None], on.shape)[on]
    lobe = 26.4 - 1.6 * np.abs(np.sin((X + 20) / 4 * math.pi)) ** 0.7 - (0.7 * np.sin(X * 1.7) if not con else 0)       # scalloped edge
    hang = (np.abs(X) < 20) & (Y > -12.5) & (Y < -11.5)
    on = hang[:, :, None] & (Z > (lobe - 1.2)[:, :, None]) & (Z < 27)
    m.g[on] = np.broadcast_to(stripe[:, :, None], on.shape)[on]
    m.bar((-17, -9.4, 25), (17, -9.4, 25), 0.35, "soot")
    for x in range(-15, 16, 6):
        m.bar((x, -9.4, 25), (x, -9.4, 24), 0.3, "soot")
        m.dot(x, -9.4, 23.4, "lamp_amber", 0.95)
    m.block(-12, 5, 0, 12, 9, 22, "gunmetal" if not con else "rock2", 0.5)                                               # shelves behind
    for z in (1, 7.5, 14):
        m.box(-11, 4.9, z, 11, 7.5, z + 5.5, 0)
        m.box(-11, 7, z, 11, 7.6, z + 5.5, "soot" if not con else "rock3")
        m.box(-11.5, 4.4, z - 0.5, 11.5, 7.5, z, wood)
        for i, x in enumerate(range(-10, 10, 3)):
            c = rnd.choice(["rust", "brass", "copper", "ivory2", "teal2", "war_red2"])
            h = rnd.choice([2, 2.5, 3, 3.5])
            if (i + int(z)) % 3 == 0:
                crate(m, x, 5, z, 2.4, 1.8, h, "wood_warm2", "bark2")
            else:
                m.cylinder((x + 1.2, 6, z), 1.0, h, "z", c)
                m.cylinder((x + 1.2, 6, z + h), 0.6, 0.6, "z", "ivory2")
    return done(m, f, 36 + v, soft=False, much=0.3)


def home(f, v):
    """Where people live: a shack out of ship plate."""
    rnd = random.Random(name_seed(f) + v * 3)
    m = V.Model(58, 36, 46)
    X, Y = m.xy()
    skin = ["rusty", "olive", "ochre2"][v]
    m.box(-25.5, -9.5, 0, 25.5, 15, 1.5, "soot")
    m.box(-25, -9, 0, 25, 15, 22, skin)
    x = -25
    while x < 25:                                        # cladding out of whatever came to hand
        w = min(rnd.choice([4, 5, 6.5]), 25 - x)
        c = rnd.choice([skin, skin, "gunmetal", "rust_streak", "bark"])
        z0 = rnd.choice([1.5, 1.5, 2.5, 4])
        m.box(x, -9.8, z0, x + w, -9, 22, c)
        if rnd.random() < 0.45:                          # corrugated
            for u in np.arange(x + 0.5, x + w, 1.0):
                m.box(u, -10.3, z0, u + 0.5, -9.7, 21, c)
        elif rnd.random() < 0.5:                         # in two lengths, one over the other
            m.box(x, -10.3, 12, x + w, -9.7, 22, rnd.choice([c, "rusty", "olive"]))
            m.box(x, -10.3, 12, x + w, -9.7, 12.5, "soot")
        m.box(x, -10.0, z0, x + 0.5, -9.4, 22, "soot")
        bolts(m, [(x + 1.4, -10.2, z) for z in (z0 + 1.5, 20)] + [(x + w - 1, -10.2, z) for z in (z0 + 1.5, 20)], "steel2", 0.4)
        x += w
    m.box(-28, -13, 22, 28, 16, 23, "gunmetal")          # tin roof, ridged, over rafters
    for u in range(-26, 27, 6):
        m.box(u, -12.5, 21, u + 1, -9, 22, "bark")
    roof = K.rect_mask(m, -28, -13, 28, 16)
    m.col(roof & (np.floor(X * 2) % 4 < 2), 23, 23.5, "gunmetal")
    m.col(roof & (np.floor(X * 2) % 4 >= 2), 22.5, 23, "soot")
    for _ in range(5):                                   # patches
        a, b, c = rnd.randint(-24, 14), rnd.randint(-11, 6), rnd.choice(["olive", "rusty", "ochre2", "rust_streak"])
        w = rnd.randint(7, 11)
        m.box(a, b, 23, a + w, b + 7, 24, c)
        m.col(K.ring_of_rect(m, a, b, a + w, b + 7, 0.5), 23.5, 24, WORN.get(c, "soot"))
        bolts(m, [(p, q, 24.1) for p in (a + 1, a + w - 1) for q in (b + 1, b + 6)], "steel2", 0.4)
    dx = [-16, 4, -4][v]                                 # door: a hatch off a ship
    m.box(dx - 0.5, -11, 0, dx + 9.5, -9, 17, "bark2")
    m.box(dx + 0.5, -11.2, 0.5, dx + 8.5, -10.4, 16, "bark")
    for z in (3, 8, 13):
        m.box(dx + 0.5, -11.5, z, dx + 8.5, -11, z + 1, "gunmetal")
    m.cylinder((dx + 4.5, -11.6, 12), 1.8, 0.7, "y", "brass")
    m.cylinder((dx + 4.5, -11.8, 12), 1.2, 0.6, "y", "window_dim")
    m.dot(dx + 7.4, -11.6, 7, "brass", 0.7)
    m.box(dx, -14, 0, dx + 9, -11, 0.8, "wood_warm2")    # a mat, and boots by it
    m.box(dx + 0.5, -13.5, 0.5, dx + 8.5, -11.5, 1, "fabric_rust")
    m.block(dx + 10, -12.6, 0, dx + 11.2, -11, 2.2, "soot", 0.4)
    m.block(dx + 11.8, -12.6, 0, dx + 13, -11, 2.2, "soot", 0.4)
    wx = [4, -18, 11][v]
    m.box(wx - 1, -11, 7, wx + 11, -10, 16, "soot")
    m.box(wx, -11.2, 8, wx + 10, -10.6, 15, "lamp_amber" if v != 1 else "window_dim")
    m.box(wx + 4.75, -11.4, 8, wx + 5.25, -10.6, 15, "soot")
    m.box(wx, -11.4, 11.3, wx + 10, -10.6, 11.8, "soot")
    for u in (0, 7.6):                                   # curtains, and a box of herbs
        m.box(wx + u, -11.3, 10, wx + u + 2.4, -10.8, 15, "fabric_rust" if v != 1 else "fabric_oat2")
    m.block(wx - 0.5, -13, 5, wx + 10.5, -11, 7, "bark", 0.5)
    for k in range(6):
        leafy(m, wx + 0.8 + k * 1.75, -12, 7.6, 1.0, rnd, ("leaf3", "leaf1"), 5)
    m.bar((dx + 4.5, -10, 20), (dx + 4.5, -13.2, 20), 0.4, "steel2")
    m.cylinder((dx + 4.5, -13.2, 18.6), 1.9, 1.2, "z", "gunmetal", r2=0.6)
    m.dot(dx + 4.5, -13.2, 18.2, "lamp_amber", 1.1)
    if v == 0:                                           # a second room on top, chimney, washing
        m.block(-20, -4, 23, 2, 12, 37, "ochre2", 0.5)
        for u in np.arange(-19.5, 2, 1.5):
            m.box(u, -4.4, 24, u + 0.5, -3.9, 36.5, "ochre2")
        m.box(-22, -7, 37, 4, 13, 38, "rusty")
        m.col(K.rect_mask(m, -22, -7, 4, 13) & (np.floor(X * 2) % 4 < 2), 38, 38.5, "rusty")
        m.box(-15, -5, 26, -5, -4, 35, "soot")
        m.box(-14, -5.2, 27, -6, -4.6, 34, "lamp_amber")
        m.box(-10.25, -5.4, 27, -9.75, -4.6, 34, "soot")
        m.box(-14, -5.4, 30.4, -6, -4.6, 30.9, "soot")
        m.cylinder((16, 8, 23), 2.3, 18, "z", "gunmetal")
        for z in (28, 34):
            disc(m, 16, 8, 2.8, z, z + 0.8, "rusty")
        m.cylinder((16, 8, 41.5), 3.6, 2, "z", "soot", r2=1)
        m.bar((3.5, -8, 24), (3.5, -8, 36.5), 0.4, "steel2")
        m.bar((26.5, -8, 23), (26.5, -8, 34.5), 0.4, "steel2")
        m.sag((3.5, -8, 36), (26.5, -8, 34), 1.4, 0.3, "steel2")
        for k, c in enumerate(("olive", "ochre", "ivory2", "war_red2", "fabric_sage")):
            u = 5.6 + k * 4
            z = 34.6 - 0.35 * k * (1 if k < 3 else 0.9)
            h = (7, 5, 8, 6, 5)[k]
            m.box(u, -8.3, z - h, u + 3, -7.7, z, c)
            if k in (1, 3):                              # a shirt has sleeves
                m.box(u - 0.8, -8.3, z - 2.5, u + 3.8, -7.7, z, c)
            m.dot(u + 0.5, -8.2, z, "bark", 0.5)
            m.dot(u + 2.5, -8.2, z, "bark", 0.5)
    elif v == 1:                                         # water tank and a dish
        for u in (-19, -9):
            for w in (1, 9):
                m.bar((u, w, 23), (u, w, 26), 0.7, "gunmetal")
        m.cylinder((-14, 5, 26), 7, 11, "z", "rusty")
        for z in (27, 31, 35):
            disc(m, -14, 5, 7.5, z, z + 0.8, "ochre2", r0=6)
        for k in range(16):
            q = k * math.tau / 16
            m.bar((-14 + 7 * math.cos(q), 5 + 7 * math.sin(q), 26), (-14 + 7 * math.cos(q), 5 + 7 * math.sin(q), 37), 0.35, "rust_streak")
        m.cylinder((-14, 5, 37), 7.6, 4, "z", "gunmetal", r2=0.8)
        pipe(m, [(-14, -2.4, 28), (-14, -4, 27), (-14, -10.8, 24), (-14, -10.8, 17)], 0.6, "copper", "brass")
        m.bar((14, 6, 23), (14, 6, 36), 0.9, "steel2")
        m.bar((14, 6, 26), (10, 9, 23.5), 0.4, "steel2")
        m.bar((14, 6, 26), (18, 9, 23.5), 0.4, "steel2")
        X3, Y3, Z3 = m._grid()
        rr = np.hypot((X3 - 14) / 7, (Z3 - 38) / 6)
        bowl = 5.5 - 3.2 * rr ** 2
        m.fill((rr < 1) & (Y3 > bowl - 0.9) & (Y3 < bowl), "steel2")
        m.fill((rr < 1) & (rr > 0.9) & (Y3 > bowl - 1.4) & (Y3 < bowl), "ochre2")
        for u, w in ((-5, 0), (5, 0), (0, 4.5)):
            m.bar((14 + u, 3, 38 + w), (14, -1, 38), 0.35, "steel2")
        m.dot(14, -1.2, 38, "red_glow", 0.9)
    else:                                                # a cockpit for a skylight, and a ladder
        m.ellipsoid((6, 3, 24), (14, 9, 8), "gunmetal")
        m.ellipsoid((7, 1.6, 25), (11.5, 8.4, 8), "window_dim")
        X3, Y3, Z3 = m._grid()
        shell = (((X3 - 7) / 12.1) ** 2 + ((Y3 - 1.6) / 9) ** 2 + ((Z3 - 25) / 8.6) ** 2 < 1) & (Z3 > 23)
        for u in (-1.5, 4, 9.5, 15):
            m.fill(shell & (np.abs(X3 - u) < 0.5), "gunmetal")
        m.fill(shell & (np.abs(Y3 - 1.6) < 0.45), "gunmetal")
        m.box(17, -1, 23, 21, 7, 25, "olive")
        for u in (-24, -20):
            m.bar((u, -13.4, 0), (u, -13.4, 28), 0.45, "steel2")
        for z in np.arange(2.5, 27, 2.5):
            m.bar((-24, -13.4, z), (-20, -13.4, z), 0.4, "steel2")
        m.block(-22, 2, 23.5, -15, 8, 25.5, "bark", 0.5)                                                                  # a chair and a parasol up there
        m.bar((-18, 10, 23), (-18, 9, 34), 0.45, "steel2")
        m.cylinder((-18, 9, 33), 6, 3, "z", "fabric_rust", r2=0.6)
        for k in range(8):
            q = k * math.tau / 8
            m.bar((-18, 9, 36), (-18 + 5.8 * math.cos(q), 9 + 5.8 * math.sin(q), 33.4), 0.45, "fabric_oat2")
    return done(m, f, 44 + v, soft=False)


def table(f):
    """A table with two seats; people sit at its west and east ends."""
    con = f == "concord"
    m = V.Model(32, 14, 14)
    top = "ivory2" if con else "bark"
    seat = "banner" if con else "olive"
    if con:
        disc(m, 0, 0, 3.4, 0, 1, "rock2")
        disc(m, 0, 0, 1.2, 1, 8, "gold2")
        for z, r in ((1, 2.4), (7.5, 2.8)):
            disc(m, 0, 0, r, z, z + 0.8, "gold2")
        disc(m, 0, 0, 6.4, 8.5, 9.5, "ivory2")
        disc(m, 0, 0, 6.4, 9, 9.5, "gold2", r0=5.8)
        disc(m, 0, 0, 5.8, 9.5, 10, "ivory2")
    else:                                                # a cable drum
        disc(m, 0, 0, 5.4, 0, 1.2, "bark2")
        disc(m, 0, 0, 3.6, 1.2, 8.5, "bark")
        X, Y = m.xy()
        a = np.arctan2(Y, X)
        m.col((np.abs(np.sin(a * 7)) < 0.18) & (np.hypot(X, Y) < 3.6), 1.2, 8.5, "bark2")
        disc(m, 0, 0, 3.9, 4, 5, "gunmetal")
        disc(m, 0, 0, 6.4, 8.5, 10, "bark")
        m.col((np.hypot(X, Y) < 6.4) & (np.abs(np.mod(X + 0.3 * Y, 2.2) - 1.1) < 0.28), 9.5, 10, "bark2")
        disc(m, 0, 0, 6.4, 9, 10, "rusty", r0=5.8)
        disc(m, 0, 0, 1.2, 9.5, 10, "gunmetal")
    for x in (-11.5, 11.5):
        disc(m, x, 0, 2.8, 0, 0.8, "gunmetal")
        if con:
            disc(m, x, 0, 1.1, 0.8, 4, "gold2")
            disc(m, x, 0, 3.4, 3.5, 4.2, "gold2")
        else:                                            # an oil can, a cushion on it
            disc(m, x, 0, 3, 0, 4.2, "ochre2" if x > 0 else "rusty")
            disc(m, x, 0, 3.3, 1.5, 2, "gunmetal", r0=2.5)
        m.ellipsoid((x, 0, 5.1), (3.9, 3.9, 1.4), seat)
        m.dot(x, 0, 6.4, "gold2" if con else "ochre2", 0.7)
    m.cylinder((-2, -1, 10), 1.1, 2.4, "z", "brass")     # a pot, two cups, a plate
    m.cylinder((-2, -1, 12.4), 0.6, 0.6, "z", "brass" if con else "rusty")
    m.bar((-1, -1, 11), (0.2, -1, 12), 0.35, "brass")
    for x, y in ((3.6, 1.2), (-3.8, 2)):
        disc(m, x, y, 1.1, 10, 10.5, "ivory2")
        m.cylinder((x, y, 10.5), 0.7, 1.2, "z", "ivory" if con else "steel2")
        m.cylinder((x, y, 11.2), 0.4, 0.5, "z", "bark2")
    disc(m, 1.5, -3, 1.6, 10, 10.5, "ivory" if con else "gunmetal")
    m.ellipsoid((1.5, -3, 10.8), (0.9, 0.8, 0.7), "wood_warm")
    return done(m, f, 54, soft=False, much=0.25)


# ================================================================= command


def war_table(f):
    """The front, laid out on a table (the hologram is its own model)."""
    con = f == "concord"
    m = V.Model(72, 42, 18)
    X, Y = m.xy()
    r = np.hypot(X / 33.0, Y / 18.0)
    n = F.noise3((m.sx, m.sy, 2), 16, 4)[:, :, 0]
    if con:
        eight = lambda k: [(33 * math.cos(math.pi / 8 + i * math.pi / 4) * k, 18 * math.sin(math.pi / 8 + i * math.pi / 4) * k) for i in range(8)]
        m.polygon(eight(1.06), 0, 1.5, "rock2")
        m.polygon(eight(1.0), 1.5, 2.5, "rock3")
        m.col(r < 0.78, 2.5, 11, "ivory2")
        m.col((r < 0.80) & (r > 0.70), 8.5, 9, "gold2")
        a = np.arctan2(Y / 18.0, X / 33.0)
        m.col((r < 0.785) & (r > 0.72) & (np.abs(np.sin(a * 10)) < 0.2), 2.5, 8.5, "rock4")
        for k in range(20):                              # lit slots round its foot
            q = (k + 0.5) * math.tau / 20
            x, y = 25.6 * math.cos(q), 13.9 * math.sin(q)
            if y < 0:
                m.box(x - 1.2, y - 0.8, 4, x + 1.2, y + 1.2, 6.5, "gunmetal2")
                m.box(x - 0.8, y - 0.8, 4.5, x + 0.8, y + 0.4, 6, "teal_glow_dim")
        m.col(r < 1.0, 10, 12.5, "ivory2")
        m.col((r < 1.01) & (r > 0.96), 11, 11.5, "gold2")
        m.col((r < 0.97) & (r > 0.9), 12.5, 13, "gold2")
        m.col(r < 0.9, 12, 12.5, "corv_navy2")
        z = 12.5
        for k in range(10):                              # a keypad at every place
            q = k * math.tau / 10
            x, y = 31.2 * math.cos(q), 16.9 * math.sin(q)
            m.box(x - 1.3, y - 0.6, 12.5, x + 1.3, y + 0.6, 13.3, "gunmetal2")
            for u in (-0.8, 0, 0.8):
                m.dot(x + u, y, 13.2, "cyan_dim" if u else "lamp_amber", 0.35)
        ins = r < 0.88
        grid_c, land, line = "teal_glow_dim", "corv_navy", "gold2"
    else:                                                # two hatch covers on engine blocks
        for x0, x1, c in ((-27, -10, "gunmetal"), (9, 27, "rusty")):
            m.block(x0, -11, 0, x1, 11, 10, c, 0.5)
            for x in np.arange(x0 + 2, x1 - 2, 4):       # cylinder heads
                m.cylinder((x + 1, -12, 6), 1.6, 1, "y", "steel2")
                m.cylinder((x + 1, -12.4, 6), 0.8, 0.6, "y", "soot")
                m.box(x + 0.6, -11.6, 1, x + 1.4, -11, 4.5, "gunmetal2")
            m.box(x0, -11.4, 8.5, x1, -11, 9.2, "ochre2")
        m.block(-33, -17, 10, 0, 17, 12.5, "rusty", 1.5)
        m.block(0.5, -16, 10, 33, 18, 12.5, "olive", 1.5)
        for x in (-31.5, -1.5, 2, 31.5):
            bolts(m, [(x, y, 12.6) for y in range(-14, 16, 4)], "steel2", 0.5)
        edge = K.ring_of_rect(m, -33, -17, 33, 17, 1)
        m.paint_top(edge & ((np.floor(X) + np.floor(Y)) % 4 < 2), "hazard")
        m.paint_top(edge & ((np.floor(X) + np.floor(Y)) % 4 >= 2), "hazard_k")
        m.box(-28, -13, 12.5, 28, 13, 13, "bark")                                            # the chart, on hide
        m.col(K.rect_mask(m, -28, -13, 28, 13) & ((n > 0.7) | (np.abs(np.abs(X) - 14) < 0.25) | (np.abs(Y) < 0.25)), 12.5, 13, "bark2")
        z = 13
        ins = K.rect_mask(m, -27, -12, 27, 12)
        grid_c, land, line = "ochre2", "bark2", "ochre"
        m.block(21, 7, 13, 24.5, 10.5, 16.5, "brass", 0.8)                                   # weights, a mug, a knife
        m.cylinder((-24, 9, 13), 1.4, 3, "z", "steel2")
        m.cylinder((-24, 9, 15.5), 0.9, 0.6, "z", "bark2")
        m.bar((-25, -9.6, 13.4), (-21, -8.6, 13.4), 0.5, "bark")
        m.bar((-21, -8.6, 13.4), (-16.5, -7.5, 13.4), 0.45, "bare_metal")
    m.col(ins & ((np.abs(np.mod(X, 6) - 3) < 0.28) | (np.abs(np.mod(Y, 6) - 3) < 0.28)) & (np.floor((X + Y) * 2) % 4 < 2), z - 0.5, z, grid_c)
    m.col(ins & (n > 0.6), z - 0.5, z, land)
    m.col(ins & (np.abs(n - 0.6) < 0.018), z - 0.5, z, line)
    rnd = random.Random(6)
    spots = []
    while len(spots) < 15:                               # counters: ships of both sides, on their stands
        a, q = rnd.random() * math.tau, rnd.uniform(0.1, 0.72)
        p = (31 * q * math.cos(a), 15 * q * math.sin(a))
        if all(math.dist(p, o) > 4.4 for o in spots):
            spots.append(p)
    for i, (x, y) in enumerate(spots):
        side = (("gold", "war_red", "gold")[i % 3]) if con else (("furnace_", "brass", "steel2")[i % 3]).replace("furnace_", "rust")
        disc(m, x, y, 1.3, z, z + 0.5, "gunmetal2")
        m.box(x - 0.25, y - 0.25, z, x + 0.25, y + 0.25, z + 1.8, "gunmetal2")
        s = 1 if side != "war_red" else -1
        m.bar((x - 1.6 * s, y, z + 2.2), (x + 1.8 * s, y, z + 2.2), 0.85, side, 0.3)
        m.bar((x - 1.2 * s, y - 1.4, z + 2.1), (x - 1.2 * s, y + 1.4, z + 2.1), 0.4, side)
    return done(m, f, 61, soft=False, much=0.3)


def holo(f):
    """The hologram over the table: the systems and the lanes between them."""
    a, b = {"concord": ("teal_glow", "teal_glow_dim"), "rust": ("furnace", "ember"), "vharr": ("red_glow", "red_glow_dim")}[f]
    foe = "red_glow" if f != "vharr" else "lamp_amber"
    m = V.Model(56, 30, 18)
    X, Y, Z = m._grid()
    rnd = random.Random(11)
    pts = []
    while len(pts) < 10:
        p = (rnd.uniform(-24, 24), rnd.uniform(-11, 11), rnd.uniform(3, 14))
        if math.hypot(p[0] / 25, p[1] / 12) < 1 and all(math.dist(p, q) > 9 for q in pts):
            pts.append(p)
    for i, p in enumerate(pts):
        for q in sorted(pts, key=lambda o: math.dist(p, o))[1:2 + i % 2]:
            m.bar(p, q, 0.36, b)
        m.bar((p[0], p[1], 1), p, 0.3, b)                # a stalk down to its place on the map
        m.dot(p[0], p[1], p[2], foe if i % 4 == 1 else a, 1.5)
        d = np.hypot(X - p[0], (Y - p[1]) * 1.25)        # ringed like a planet
        m.fill((np.abs(d - 2.7) < 0.3) & (np.abs(Z - p[2]) < 0.3), foe if i % 4 == 1 else b)
    t = np.degrees(np.arctan2(Y / 13, X / 26))
    d = np.hypot(X / 26, Y / 13)
    m.fill((np.abs(d - 1) < 0.018) & (Z < 1) & (np.mod(t, 30) < 21), b)
    m.fill((np.abs(d - 0.9) < 0.014) & (Z < 0.5) & (np.mod(t, 6) < 2), b)
    m.soft = False
    return m


def helm(f):
    """A bridge station looking east through the glass; its crew sits to the
    west of it."""
    con = f == "concord"
    s = STYLES[ST[f]]
    trim = "gold2" if con else "ochre2"
    m = V.Model(28, 40, 26)
    X, Y, Z = grid(m)
    m.block(0.5, -17.5, 0, 9.5, 17.5, 1.5, s["dark"], 0.5)
    m.fill((X > 0) & (X < 10) & (np.abs(Y) < 18) & (Z > 1.5) & (Z < 9 + np.clip(X - 1, 0, 4) * 0.55), s["body"])              # a sloping desk
    m.fill((X > 5) & (X < 10) & (np.abs(Y) < 18) & (Z > 1.5) & (Z < 12.5), s["body"])
    m.fill((X > 5) & (X < 10) & (np.abs(Y) < 18) & (Z > 12) & (Z < 12.5), trim)
    m.fill((X < 0.6) & (X > 0) & (np.abs(Y) < 18) & (Z > 7.5) & (Z < 9), trim)
    g1, g2 = ("cyan_dim", "teal_glow_dim") if con else ("ember", "green_glow_dim")
    for y0 in (-16, -5, 6):
        a, b = (g1, g2) if y0 != -5 else (g2, g1)
        zs = 9 + np.clip(X - 1, 0, 4) * 0.55
        plate = (X > 1) & (X < 4.6) & (Y > y0) & (Y < y0 + 10) & (Z > zs - 0.6) & (Z < zs + 0.1)
        m.fill(plate, "dark")
        m.fill(plate & (X > 1.5) & (X < 4) & (Y > y0 + 0.8) & (Y < y0 + 5.5) & (np.floor(X * 2) % 2 == 0), a)
        for k in range(6):                               # keys and lamps
            m.dot(1.9 + (k % 2) * 1.4, y0 + 6.8 + (k // 2) * 1.1, 9.8 + (k % 2) * 0.7, ("lamp_amber", "ivory2", b, "ivory2", "lamp_green", "ivory2")[k], 0.45)
        m.bar((8.6, y0 + 5, 12), (8.6, y0 + 5, 15), 0.8, "gunmetal")
        m.block(8, y0 + 0.2, 14, 9.6, y0 + 9.8, 23.5, "gunmetal", 0.4)                                                           # screens
        m.box(7.5, y0 + 0.8, 14.6, 8.2, y0 + 9.2, 23, "dark")
        m.box(7.4, y0 + 1.3, 15.2, 7.9, y0 + 8.7, 22.4, b)
        for z, w in ((16.5, 5), (18, 3.4), (19.5, 6), (21, 4.4)):
            m.box(7.2, y0 + 1.8, z, 7.8, y0 + 1.8 + w, z + 0.6, a)
        m.box(7.9, y0 + 0.2, 23.4, 9.7, y0 + 9.8, 24, trim)
        m.box(8.2, y0 + 0.1, 15, 9.4, y0 + 0.3, 22.5, "gunmetal2")
    m.sink(2, 8, 3, 7, -18, 0.5, s["dark"])              # its end: a hatch and its light
    m.dot(5, -18, 5, s["glow"], 0.7)
    disc(m, -9, 0, 3.2, 0, 0.8, "gunmetal")              # the seat
    disc(m, -9, 0, 1.0, 0.8, 5, "steel2")
    c = "banner" if con else "bark"
    m.block(-13, -4, 5, -5, 4, 7, c, 1)
    m.block(-13.6, -4, 7, -11.6, 4, 15.5, c, 0.8)
    m.block(-13.6, -2.4, 15.5, -11.8, 2.4, 18, c, 0.8)
    for y in (-1.4, 1.4):
        m.box(-11.7, y - 0.25, 7.5, -11.3, y + 0.25, 15, trim)
    for y in (-5, 4):
        m.block(-11.5, y, 8.5, -6, y + 1, 9.5, "gunmetal", 0.4)
        m.box(-11, y + 0.2, 6, -10.2, y + 0.8, 8.5, "gunmetal")
    if not con:
        dial(m, 7.4, -10.4, 14.2, 1.6)
        pipe(m, [(9, 15.4, 12), (12, 16, 14), (12, 16, 25)], 0.7, "copper", "brass")
        m.cylinder((12, 16, 24), 1.6, 1.4, "z", "brass")
    return done(m, f, 65, soft=False)


def dais(f):
    """The low step the admiral's chair stands on."""
    con = f == "concord"
    s = STYLES[ST[f]]
    m = V.Model(56, 44, 5)
    X, Y = m.xy()
    r = np.hypot(X, Y * 1.25)
    a = np.arctan2(Y * 1.25, X)
    m.col(r < 27, 0, 2, s["dark"])
    m.col((r < 27) & (r > 26), 1.5, 2, "gold2" if con else "ember")
    m.col((r < 25.4) & (r > 24.6) & (np.sin(a * 24) > 0.3), 1.5, 2, "teal_glow_dim" if con else "furnace")               # light under the step
    m.col(r < 24, 2, 4, "ore_grey" if con else "rust_streak")
    if con:
        m.col((r < 24) & (r > 14) & (np.abs(np.sin(a * 8)) < 0.035), 3.5, 4, "rock3")
        m.col((np.abs(r - 23) < 0.8), 3.5, 4, "gold2")
        m.col(r < 14, 3.5, 4, "corv_navy")
        m.col(np.abs(r - 14.6) < 0.6, 3.5, 4, "gold2")
        m.col((r < 13) & (np.abs(np.cos(a * 4)) ** 6 * 12.5 > r - 1.5), 3.5, 4, "gold2")                                  # a star of eight points
        m.col((r < 13) & (np.abs(np.cos(a * 4)) ** 9 * 11 > r - 0.5) & (np.sin(a * 8) > 0), 3.5, 4, "ivory2")
        m.col(r < 3, 3.5, 4, "ivory")
    else:
        rnd = random.Random(8)
        for x in range(-24, 24, 8):                      # scrap plate, bolted down
            for y in range(-20, 20, 8):
                c = rnd.choice(["rust_streak", "rusty", "gunmetal", "olive"])
                sel = (X >= x) & (X < x + 8) & (Y >= y) & (Y < y + 8) & (r < 21.4)
                m.col(sel, 3.5, 4, c)
                m.col(sel & ((X < x + 0.5) | (Y < y + 0.5)), 3.5, 4, "soot")
                m.col(sel & (np.hypot(X - x - 1.5, Y - y - 1.5) < 0.6), 4, 4.5, "steel2")
        rim = (r < 24) & (r > 21.4)
        m.col(rim, 3.5, 4, "hazard")
        m.col(rim & ((np.floor(X) + np.floor(Y)) % 6 < 3), 3.5, 4, "hazard_k")
        m.col((r < 12) & (np.abs(np.abs(X) - np.abs(Y) * 1.25) < 1.1), 3.5, 4, "ochre")
        m.col(np.abs(r - 11.4) < 0.9, 3.5, 4, "ochre")
    return done(m, f, 67, soft=False, much=0.3)


def chair(f):
    """The admiral's chair, facing east."""
    con = f == "concord"
    m = V.Model(24, 24, 36)
    c, fr = ("banner", "gold2") if con else ("bark", "rusty")
    X, Y, Z = grid(m)
    disc(m, 0, 0, 7, 0, 1.2, "gunmetal")
    disc(m, 0, 0, 7, 0.8, 1.5, fr, r0=6)
    disc(m, 0, 0, 2.6, 1.5, 6, "gunmetal")
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        m.bar((5.2 * math.cos(a), 5.2 * math.sin(a), 1.5), (1.8 * math.cos(a), 1.8 * math.sin(a), 5), 0.8, "steel2")
    m.block(-7.5, -7.2, 6, 7, 7.2, 7.5, fr, 1)
    m.block(-7, -6.8, 7.5, 7, 6.8, 9.5, c, 1.5)          # a cushion, buttoned
    m.block(-6, -6, 9.5, 6.4, 6, 10, c, 2)
    crown = 29.5 - (np.abs(Y) / 7.5) ** 2.5 * 4          # the back, arched, wings either side
    m.fill((X > -9.2) & (X < -6.6) & (np.abs(Y) < 8) & (Z > 6) & (Z < crown + 1), fr)
    m.fill((X > -7.4) & (X < -5) & (np.abs(Y) < 6.6) & (Z > 9.5) & (Z < crown - 0.8), c)
    m.fill((X > -7) & (X < -3) & (np.abs(Y) > 6.4) & (np.abs(Y) < 8) & (Z > 14) & (Z < crown - 0.5), fr)
    for i, z in enumerate((13, 17, 21, 25)):
        for y in ((-4, 0, 4) if i % 2 else (-2, 2)):
            m.dot(-5, y, z, fr, 0.55)
            m.dot(-9.2, y, z, "gold2" if con else "steel2", 0.55)
    for s in (-1, 1):
        y0, y1 = sorted((s * 7.2, s * 9.2))
        for x in (-5, 4):
            m.box(x, y0 + 0.4, 6.5, x + 1.2, y1 - 0.4, 14, fr)
        m.block(-6.5, y0, 13.5, 7.4, y1, 15, fr, 0.8)
        m.block(-5, y0 + 0.3, 15, 1.5, y1 - 0.3, 15.5, c, 0.5)
        m.box(2.5, y0 + 0.4, 15, 6.6, y1 - 0.4, 15.5, "dark")
        for x, q in ((3.2, "cyan_dim" if con else "ember"), (4.4, "lamp_amber"), (5.6, "cyan_dim" if con else "ember")):
            m.dot(x, s * 8.2, 15.5, q, 0.5)
    if con:
        m.block(-9.6, -2.4, 29.5, -6, 2.4, 32, "ivory", 0.5)
        m.bar((-7.8, 0, 32), (-7.8, 0, 35.4), 1.8, "gold2", 0.3)
        for s in (-1, 1):
            m.bar((-7.8, s * 1.5, 31.5), (-7.8, s * 5.2, 33.4), 1.0, "gold2", 0.3)
        m.dot(-6, 0, 30.8, "teal_glow", 1.0)
    else:                                                # antlers of old exhausts, a hubcap, a bit of fur
        for s in (-1, 1):
            pipe(m, [(-8, s * 5, 25), (-8.6, s * 9, 28.5), (-8.2, s * 10.4, 34.5)], 0.95, "copper", "brass")
            m.bar((-8.6, s * 9, 28.5), (-7, s * 11, 30.5), 0.7, "copper")
        m.cylinder((-9, 0, 31.5), 2.8, 2.6, "x", "brass")
        m.cylinder((-6.6, 0, 31.5), 1.4, 0.8, "x", "rusty")
        m.fill((X > -5.4) & (X < 7.6) & (Y > -6.6) & (Y < -1) & (Z > 9.4) & (Z < 10.6 + np.sin(X * 2.3 + Y * 1.7) * 0.4), "fabric_oat2")
    return done(m, f, 69, soft=False)


def glass(f, side=False):
    """The bridge's windows toward the camera: a sill, posts and a pane."""
    con = f == "concord"
    s = STYLES[ST[f]]
    m = V.Model(16, 4, 13)
    post = "ivory2" if con else "rusty"
    pane = "cyan_dim" if con else "window_dim"
    trim = "gold2" if con else s["trim"]
    m.box(-8, -2, 0, 8, 2, 4.5, post)
    m.box(-8, -2, 0, 8, 2, 1, s["dark"])
    m.box(-8, -2, 4, 8, 2, 5, trim)
    for x0, x1 in ((-6.5, -0.5), (0.5, 6.5)):            # the sill is panelled
        m.sink(x0, x1, 1.5, 3.5, -2, 0.5, "rock4" if con else "gunmetal")
    m.dot(-7.3, -2, 2.6, s["glow"], 0.5)
    if not con:
        bolts(m, [(x, -2, 4.5) for x in range(-7, 8, 2)], "steel2", 0.4)
    m.box(-8, -1.2, 5, -6, 1.2, 12.5, post)
    m.box(-7.5, -1.4, 5.5, -6.5, -1, 11.5, s["dark"])
    m.box(-6, -0.5, 5, 8, 0.5, 5.6, pane)                # a pane so clean it is only its edges
    m.box(-8, -0.75, 11.5, 8, 0.75, 12.5, post)
    m.box(-8, -0.75, 11.5, 8, 0.75, 12, trim)
    m.box(0.8, -0.4, 5, 1.2, 0.4, 11.5, trim)
    if side:                                             # the same wall, run north to south
        g = m.g
        m = V.Model(4, 16, 13)
        m.g[:] = g.transpose(1, 0, 2)[::-1]
    done(m, f, 70, soft=False)
    return m


PIECES = {
    "pad": pad, "core_base": core_base, "core": core, "engine": engine,
    "gun": gun, "gun_s": lambda f: gun(f, True), "shells": shells,
    "column": column, "banner": banner, "garden": garden,
    "table": table, "war_table": war_table, "holo": holo, "helm": helm, "dais": dais, "chair": chair,
    "glass": glass, "glass_side": lambda f: glass(f, True),
}
for _v in range(3):
    PIECES["stall_%d" % _v] = lambda f, v=_v: stall(f, v)
ONLY = {"rust": {"crane": crane, "crane_jib": crane_jib, "ribs": ribs, "ribs_e": lambda f: ribs(f, True),
                 **{"home_%d" % v: (lambda f, v=v: home(f, v)) for v in range(3)}},
        "concord": {}}


def build(f, n):
    m = {**PIECES, **ONLY.get(f, {})}[n](f)
    return m if getattr(m, "whole", False) else fit(m)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    fleets = [a for a in args if a in ST] or list(ST)
    want = [a for a in args if a not in ST]
    for f in fleets:
        for n in {**PIECES, **ONLY[f]}:
            if want and n not in want:
                continue
            m = build(f, n)
            man = m.export("vx_md_%s_%s" % (f, n), blend=False, preview=False)
            print(f, n, "%dx%dx%d" % (m.sx, m.sy, m.sz), man["w"], man["h"])


if __name__ == "__main__":
    main()
