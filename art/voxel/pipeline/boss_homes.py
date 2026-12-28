#!/usr/bin/env python3
"""The outlaws' homes from space (godot/src/careers/strongholds.gd): Ivy Sorrow's
hollow rock, Dax Hollow's dark ship, the Tinman's smelter, the Gravekeeper's
wreck and Orrin Vale's office. Two pictures of each, a whole one while they are
alive and one for afterwards, with the way in at the middle.

    python3 art/voxel/pipeline/boss_homes.py [ivy dax tinman keeper vale]

Writes godot/assets/deep/home_<key>_on.webp and _off.webp, a texel a game unit
over deep_hunts.gd SCALE. South, the side you see, is where every door is.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numba as nb  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image, ImageFilter  # noqa: E402

import scene3d as s3  # noqa: E402
from scene3d import Frame, M, Scene, _pick, mat, vn  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/deep")
NX, NY, NZ = 540, 470, 240
W, H = 520, 440
TILT = 47.0

for k, c, *e in (("iv1", "#5a4650"), ("iv2", "#463640"), ("iv3", "#6f5862"), ("in1", "#2c1c22"), ("in2", "#1d1216"), ("in3", "#3a262d"),
                 ("bone", "#cfc4ae"), ("bone2", "#a99c84"), ("box1", "#7a5233"), ("box2", "#5c3b25"), ("petal", "#c22b45"), ("petal2", "#f0e6e0"), ("petal3", "#e8a8b8"),
                 ("blood", "#ff3048", 1.0), ("lamp", "#ffb85c", 1.0), ("lamp2", "#ffe2a8", 1.0),
                 ("dx1", "#343b46"), ("dx2", "#282e38"), ("dx3", "#414a57"), ("dxi", "#12161c"), ("dxs", "#8d97a4"), ("cy", "#48e4ff", 1.0), ("cyd", "#1c5a70"),
                 ("wr1", "#3f6fc0"), ("wr2", "#2d5296"), ("pay", "#f0c23a"), ("wlamp", "#dcefff", 1.0),
                 ("sl1", "#4c423c"), ("sl2", "#3a322e"), ("sl3", "#5d524a"), ("slx", "#241e1b"), ("hot1", "#ffb53a", 1.0), ("hot2", "#ff7a1e", 1.0), ("hot3", "#ffe08a", 1.0), ("cool", "#a03a16", 0.35),
                 ("bk1", "#7a4632"), ("bk2", "#613626"), ("bk3", "#8d5640"), ("ir1", "#4b4a4c"), ("ir2", "#38383b"), ("ir3", "#605f62"), ("cl1", "#d0702c"), ("cl2", "#a45420"), ("ingot", "#b9c0c8"), ("ingot2", "#8f979f"),
                 ("gk1", "#46545a"), ("gk2", "#354248"), ("gk3", "#586970"), ("soul", "#74ffc0", 1.0), ("sould", "#2c7a5c", 0.4), ("bell1", "#c08a34"), ("bell2", "#8d6224"), ("bell3", "#e0b45a"), ("bx1", "#5f7a5a"), ("bx2", "#48604a"), ("bx3", "#7a5a3a"),
                 ("vr1", "#6a6672"), ("vr2", "#56525e"), ("vr3", "#7e7a86"), ("vw1", "#d8d2c6"), ("vw2", "#bdb6a8"), ("vk1", "#2e2a36"), ("vk2", "#221f29"), ("vio", "#b07cff", 1.0), ("viod", "#4a3470", 0.2), ("vg", "#c9a04a"), ("warm", "#ffd592", 1.0), ("green", "#5f9a54"), ("green2", "#47773f")):
    mat(k, c, e[0] if e else 0.0)


@nb.njit(cache=True, parallel=True)
def _rock(G, c, rad, m, deep, amp, sc, seed, step, pits, flat):
    lo = np.maximum(np.floor(c - rad * 1.4), 0).astype(np.int64)
    hi = np.minimum(np.ceil(c + rad * 1.4), np.array(G.shape)).astype(np.int64)
    for x in nb.prange(lo[0], hi[0]):
        for y in range(lo[1], hi[1]):
            for z in range(lo[2], hi[2]):
                p = np.array((x + 0.5 - c[0], y + 0.5 - c[1], z + 0.5 - c[2]))
                if p[2] > flat:
                    continue
                u, v, w = p[0] / rad[0], p[1] / rad[1], p[2] / rad[2]
                n = 0.6 * vn(x / sc, y / sc, z / sc, seed) + 0.28 * vn(x * 2.3 / sc, y * 2.3 / sc, z * 2.3 / sc, seed + 1) + 0.12 * vn(x * 6 / sc, y * 6 / sc, z * 6 / sc, seed + 2)
                n = 0.55 * n + 0.45 * (math.floor(n * step) + 0.5) / step       # it broke in steps
                r = 1.0 + amp * (n - 0.5) * 2
                for i in range(pits.shape[0]):
                    q = pits[i]
                    f = math.sqrt((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2) / q[3]
                    if f < 1.8:
                        r += q[3] / rad[0] * 0.24 * (math.exp(-((f - 1) / 0.2) ** 2) - 1.25 * max(0.0, 1 - f ** 2.4))
                d = math.sqrt(u * u + v * v + w * w)
                if d < r:
                    G[x, y, z] = _pick(m, x, y, z, 11.0, seed) if d > r - 7.0 / rad[0] else _pick(deep, x, y, z, 8.0, seed)


class Home(Scene):
    def __init__(s, seed):
        super().__init__(NX, NY, NZ)
        s.r = np.random.default_rng(seed)

    def rock(s, c, rad, m, deep, amp=0.16, sc=62.0, seed=3, pits=26, flat=999.0, step=7.0):
        P = []
        while len(P) < pits:
            v = s.r.normal(0, 1, 3)
            v /= np.linalg.norm(v)
            if v[2] > -0.2:
                P.append([*(v * np.array(rad)), 5 + 26 * s.r.random() ** 2.6])
        _rock(s.g, np.array(c, float), np.array(rad, float), s._m(m), s._m(deep), amp, sc, seed, step, np.array(P or [[0, 0, -900, 1.0]], float), flat)

    def box(s, c, half, m, yaw=0.0, pitch=0.0, roll=0.0, rough=0.0, mode=0, pw=14.0):
        s.blob(c, half, m, f=Frame((0, 0, 0), yaw, pitch, roll), pw=pw, rough=rough, mode=mode)

    def top(s, x, y):
        """The highest thing standing at x, y."""
        q = np.nonzero(s.g[int(x), int(y)])[0]
        return int(q[-1]) + 1 if len(q) else 0

    def face(s, x, z, y0=0):
        """How far north you get from the south at x, z."""
        q = np.nonzero(s.g[int(x), y0:, int(z)])[0]
        return y0 + int(q[0]) if len(q) else NY

    def lamp(s, x, y, z, h, glow, col, r=46.0, k=1.6, post="ir2"):
        s.bar((x, y, z), (x, y, z + h), 1.1, post)
        s.blob((x, y, z + h + 2.5), 3.0, glow, pw=5)
        s.bar((x, y, z + h + 6), (x, y, z + h + 7), 2.4, post)
        s.light((x, y - 5, z + h + 3), r, col, k)

    def coffin(s, c, yaw, m=("box1", "box2", "box1"), pitch=0.0, k=1.0, trim="bone"):
        f = Frame(c, yaw, pitch)
        for a, b, w in ((-15, -5, 5.0), (-5, 6, 7.0), (6, 15, 5.0)):
            s.blob(f.p((a + b) / 2 * k, 0, 0), ((b - a) / 2 * k + 0.8, w * k, 4.5 * k), m, f=f, pw=12)
        s.blob(f.p(1 * k, 0, 4.6 * k), (8 * k, 0.9, 0.9), trim, f=f, pw=8)
        s.blob(f.p(4 * k, 0, 4.6 * k), (0.9, 4 * k, 0.9), trim, f=f, pw=8)

    def plates(s, x0, x1, y0, y1, z, m, n, h=(1.0, 3.0), size=(5, 16)):
        """Panels, hatches and boxes on a flat top."""
        for i in range(n):
            a, b = size[0] + (size[1] - size[0]) * s.r.random(2)
            x, y = x0 + a + (x1 - x0 - 2 * a) * s.r.random(), y0 + b * .6 + (y1 - y0 - 1.2 * b) * s.r.random()
            s.box((x, y, z), (a, b * .6, h[0] + (h[1] - h[0]) * s.r.random()), m[i % len(m)])

    def turn(s, x, y, prof, m, inner=0.0):
        """Turned on a lathe: prof is [(z, radius)] from the bottom up; inner: how thick, for a hollow one."""
        X, Y = np.meshgrid(np.arange(NX) + 0.5 - x, np.arange(NY) + 0.5 - y, indexing="ij")
        d, m = np.hypot(X, Y), s._m(m)
        for z in range(int(prof[0][0]), int(prof[-1][0]) + 1):
            r = np.interp(z, [q[0] for q in prof], [q[1] for q in prof])
            on = (d <= r) & (d >= r - inner if inner else True)
            s.g[:, :, z][on] = m[s.r.choice(3, on.sum(), p=(.6, .22, .18))]


# ------------------------------------------------------------------ the five

C = np.array((NX / 2.0, NY / 2.0, 0.0))


def ivy(alive):
    """A dead rock with its south side dug open: rows of graves on the ledge before it, a lantern each."""
    s = Home(5)
    cx, cy = C[0], C[1] + 40
    rock, in_ = ("iv1", "iv3", "iv2"), ("in1", "in3", "in2")
    s.rock((cx, cy + 22, 74), (196, 92, 100), rock, in_, amp=0.20, seed=4)
    s.rock((cx - 120, cy - 40, 50), (74, 72, 66), rock, in_, amp=0.22, seed=21, pits=5)
    s.rock((cx + 126, cy - 34, 50), (78, 70, 58), rock, in_, amp=0.22, seed=33, pits=5)
    s.rock((cx, cy - 96, 30), (168, 88, 40), rock, in_, amp=0.10, seed=9, pits=0, flat=20)
    # the mouth: she dug, and dug, and shored it up with coffin boards
    mz = 52
    for i in range(16):
        t = i / 15.0
        s.blob((cx + 7 * math.sin(t * 5), cy - 172 + 150 * t, mz + 14 - 6 * t), (58 - 16 * t, 16, 66 - 22 * t), 0, rough=6)
    s.g[int(cx) - 54:int(cx) + 54, : int(cy) - 52, 51:120] = 0
    for i, y in enumerate((cy - 60, cy - 34, cy - 8)):
        w, h = 54 - 7 * i, 62 - 8 * i
        for sd in (-1, 1):
            s.bar((cx + sd * w, y, 44), (cx + sd * (w - 5), y, mz + h), 4.2, ("box1", "box2", "box1"))
        s.bar((cx - w - 4, y, mz + h), (cx + w + 4, y, mz + h + 2), 4.2, ("box1", "box2", "box1"))
        for sd in (-1, 1):
            s.lamp(cx + sd * (w - 13), y - 4, 48, 12, "blood" if alive else "lamp", "#ff3048" if alive else "#ffb85c", 60, 2.4)
    # her mask over it, in boards and bone
    if alive:
        y, mz = cy - 68, mz + 16
        s.blob((cx, y, mz + 58), (20, 5, 17), ("petal", "red2", "petal"), pw=3)
        for sd in (-1, 1):
            s.tube([(cx + sd * 11, y, mz + 70), (cx + sd * 24, y - 1, mz + 82), (cx + sd * 20, y - 2, mz + 99)], [5, 3.6, 1.0], ("bone", "bone2", "bone"))
            s.blob((cx + sd * 8, y - 5, mz + 61), (4.4, 2.5, 2.6), "blood")
            s.bar((cx + sd * 5, y - 5, mz + 48), (cx + sd * 6, y - 6, mz + 42), 1.6, "bone")
        s.light((cx, y - 22, mz + 60), 70, "#ff3048", 1.8)
    for y in (cy - 36, cy - 6, cy + 14):
        s.light((cx, y, 72), 90, "#ff2840" if alive else "#ffb45a", 3.4 if alive else 2.8)
    s.light((cx, cy - 92, 84), 120, "#ff2840" if alive else "#ffb45a", 1.4)
    # the graves
    n = 0
    for row, y in enumerate((cy - 92, cy - 118, cy - 143)):
        for x in range(-126, 127, 28):
            x += 7 * (row % 2) + s.r.integers(-3, 4)
            if abs(x) < 25 or abs(x) > 142 - 20 * row:
                continue
            X, z = cx + x, 51
            if s.g[int(X), int(y), 48] == 0 or s.top(X, y + 14) > 74:
                continue
            s.g[int(X) - 12:int(X) + 13, int(y) - 14:int(y) + 20, 51:75] = 0
            n += 1
            if alive and n % 3:                                    # opened: a hole, a heap, a box dragged out
                s.box((X, y, 47), (6.5, 12, 7), 0)
                s.box((X, y, 40), (6.5, 12, 1.5), "in2")
                s.blob((X + 11, y + 2, 51), (5, 10, 6), ("in3", "iv2", "in1"), rough=2)
            else:
                s.blob((X, y, 50.5), (7.5, 13, 4), ("in3", "iv2", "iv1"), rough=1.5)
                if not alive:                                      # filled in, and somebody has been
                    for k in range(22):
                        a, b = s.r.normal(0, 3.6), s.r.normal(0, 6)
                        s.blob((X + a, y + b, 54.4), 1.5, ("petal", "petal2", "petal3", "petal2")[k % 4])
            s.box((X, y + 16, 57), (5.5, 1.8, 8), ("bone", "bone2", "ter_rego1"), roll=s.r.uniform(-9, 9) if alive else 0)
            if not alive or n % 4 == 0:
                s.lamp(X - 9, y + 13, 51, 7, "lamp", "#ffb85c", 34, 1.5)
    if alive:
        for x, y, z, a in ((-92, -170, 57, 24), (74, -176, 57, -38), (120, -150, 58, 70)):
            s.coffin((cx + x, cy + y + 14, z), a)
    else:                                                          # a path, and posts with a rope along it
        for y in range(int(cy) - 158, int(cy) - 70, 7):
            s.box((cx + s.r.integers(-3, 4), y, 51), (15, 2.6, 1.2), ("ter_rego1", "ter_rego3", "ter_rego2"))
        for sd in (-1, 1):
            for y in range(int(cy) - 158, int(cy) - 80, 24):
                s.lamp(cx + sd * 21, y, 51, 9, "lamp2", "#ffe2a8", 40, 1.3)
    return s, (cx, cy - 78, 60)


def dax(alive):
    """A long freighter with every light cut. Her hold stands open and what he runs off her glows in it."""
    s = Home(8)
    cx, cy, z0 = C[0], C[1] + 10, 60
    hull = ("dx1", "dx3", "dx2")
    s.box((cx, cy, z0 + 20), (205, 52, 34), hull, pw=16)
    s.box((cx - 10, cy + 6, z0 + 54), (176, 36, 14), hull)
    s.box((cx - 216, cy, z0 + 18), (34, 34, 26), hull, pw=5)                # her nose, and the bridge on it
    s.box((cx - 204, cy, z0 + 48), (20, 24, 12), hull, pw=8)
    s.box((cx + 214, cy, z0 + 20), (26, 62, 42), ("dx2", "dx1", "dx2"))      # the engines
    for y in (-42, 0, 42):
        s.bar((cx + 226, cy + y, z0 + 24), (cx + 238, cy + y, z0 + 24), 13, ("steel2", "dx3", "gunmetal"), r2=18)
        s.bar((cx + 236, cy + y, z0 + 24), (cx + 246, cy + y, z0 + 24), 12, "soot")
    # boxes along her back
    cols = [("fabric_rust", "rusty", "rust2"), ("wr2", "blue2", "wr2"), ("olive", "olive2", "olive"), ("ochre2", "ochre", "ochre2"), ("dx3", "dx1", "dx3")]
    for i, x in enumerate(range(-172, 176, 27)):
        for j, y in enumerate((-15, 9, 33)):
            if (i * 7 + j * 3) % 8 == (0 if alive else 9):
                continue
            q = s.r.uniform(-5, 5) if alive else 0
            s.box((cx + x, cy + y, z0 + 78), (12, 10.5, 10), cols[(i * 5 + j * 2) % 5], yaw=q)
            for k in (-6, 0, 6):
                s.box((cx + x + k, cy + y - 10.4, z0 + 78), (0.8, 0.8, 9), "dxi", yaw=q)
    # ribs and plates down her side, a stripe, her number
    y = cy - 52
    for x in range(-196, 200, 14):
        s.box((cx + x, y, z0 + 20), (1.6, 2.6, 33), ("dx3", "dx1", "dx3"))
    s.box((cx, y - 1, z0 + 46), (203, 1.8, 3), ("rusty", "rust_streak", "rusty") if alive else ("wr1", "wr2", "wr1"))
    for i in range(46):
        a = s.r.uniform(-195, 195)
        s.box((cx + a, y - 0.5, z0 + s.r.uniform(-8, 40)), (s.r.uniform(3, 9), 2, s.r.uniform(2, 5)), hull)
    for i in range(20):                                                      # tally marks: the ones he took
        if alive:
            X = cx - 176 + (i // 5) * 26 + (i % 5) * 4
            if i % 5 == 4:
                s.bar((X - 18, y - 3, z0 + 26), (X - 2, y - 3, z0 + 38), 1.0, "helix_white2")
            else:
                s.box((X, y - 3, z0 + 32), (0.9, 1.2, 6), "helix_white2")
    # the hold, open
    s.box((cx, cy - 30, z0 + 16), (58, 40, 28), 0)
    s.box((cx, cy - 26, z0 - 10), (58, 34, 3), ("dx3", "dx1", "dx2"))
    s.box((cx, cy + 9, z0 + 14), (58, 2, 26), ("dxi", "dx2", "dxi"))
    for sd in (-1, 1):
        s.box((cx + sd * 61, y - 2, z0 + 14), (4, 6, 29), ("hazard", "hazard_k", "hazard"))
        s.box((cx + sd * 88, y - 7, z0 + 14), (25, 2.5, 26), ("dx3", "dx1", "dx3"))   # its doors, slid aside
        for k in range(4):
            s.box((cx + sd * (72 + 11 * k), y - 10, z0 + 14), (1.4, 1.4, 24), "dx2")
    s.box((cx, y - 2, z0 + 42), (66, 6, 4), ("hazard", "hazard_k", "hazard"))
    s.box((cx, y - 28, z0 - 13), (46, 28, 2.5), ("dx3", "steel2", "dx1"), roll=0, pitch=0)      # the ramp out of it
    for x in range(-40, 41, 10):
        s.box((cx + x, y - 28, z0 - 10), (1.0, 26, 1.0), "hazard" if x in (-40, 40) else "dx2")
    r = s.r
    if alive:
        for i in range(17):                                                  # cable, out of everything and into there
            x0 = cx + r.uniform(-48, 48)
            x1 = cx + r.uniform(-210, 210)
            up = i % 3 == 0
            P = [(x0, cy - 14, z0 + r.uniform(-4, 30)), (x0 + (x1 - x0) * .12, y - 14 - 20 * r.random(), z0 - 6 - 6 * r.random()), (x0 + (x1 - x0) * .6, y - 12 - 40 * r.random(), z0 - 12 - 26 * r.random()), (x1, y - 3, z0 + (44 if up else 6))]
            m = ("cy", "rusty", "ochre", "blue2", "dxi")[i % 5]
            s.tube(P, 1.7 if m != "cy" else 1.3, m)
        for x in range(-50, 51, 20):
            s.box((cx + x, cy + 6, z0 + 14), (1.6, 1.2, 20), "cy")
        for x, z in ((-34, 0), (0, 4), (34, 0)):
            s.light((cx + x, cy - 34, z0 + 12 + z), 84, "#48e4ff", 4.2)
        s.light((cx, y - 36, z0 + 12), 130, "#48e4ff", 2.8)
        for x in range(-180, 190, 44):                                       # her dead windows
            s.box((cx + x, y - 2, z0 + 10), (7, 1.6, 2.4), "dxi")
        s.box((cx - 242, cy - 6, z0 + 26), (6, 18, 4), "dxi")
        s.box((cx + 150, y - 4, z0 + 24), (4, 3, 4), "red_glow")
        s.light((cx + 150, y - 12, z0 + 26), 40, "#ff2a3a", 1.8)
    else:
        for x in range(-184, 190, 23):
            if abs(x) > 116:
                s.box((cx + x, y - 2, z0 + 10), (7, 1.6, 2.6), "warm")
                s.light((cx + x, y - 14, z0 + 8), 30, "#ffd592", 0.8)
        s.box((cx - 228, cy - 22, z0 + 32), (12, 12, 4), "warm")
        for x in (-46, -16, 16, 46):
            s.box((cx + x, cy + 5, z0 + 30), (9, 2, 2), "wlamp")
            s.light((cx + x, cy - 26, z0 + 22), 70, "#dcefff", 1.7)
        for x in (-64, 64):                                                  # wardens' blue
            s.lamp(cx + x, y - 10, z0 + 44, 8, "heat_blue", "#5a9cff", 10, 0.1)
            s.blob((cx + x, y - 10, z0 + 55), 5, "lamp_blue")
            s.light((cx + x, y - 18, z0 + 55), 74, "#4aa8ff", 2.6)
        for x, n in ((-150, 0), (150, 1)):                                    # and their badge on her side
            s.blob((cx + x, y - 3, z0 + 26), (15, 2.4, 15), ("wr1", "wr2", "wr1"), pw=3)
            s.blob((cx + x, y - 5, z0 + 26), (9, 1.6, 9), "helix_white", pw=1.2)
        for x in range(-34, 35, 17):                                         # what they keep in the hold
            s.box((cx + x, cy - 10, z0 + 1), (7, 7, 8), ("steel2", "steel", "steel2") if x % 2 else ("wr2", "wr1", "wr2"))
        for sd in (-1, 1):
            for k in range(3):
                s.lamp(cx + sd * 44, y - 8 - 20 * k, z0 - 11, 6, "wlamp", "#dcefff", 34, 1.2)
        s.tube([(cx + 170, cy, z0 + 66), (cx + 170, cy, z0 + 106)], 2, "steel2")
        s.blob((cx + 170, cy, z0 + 110), (17, 17, 4), ("helix_white", "steel", "helix_white"))
        s.blob((cx + 170, cy, z0 + 114), (13, 13, 4), "steel2")
    return s, (cx, y - 8, z0 + 8)


def tinman(alive):
    """A blockhouse of brick and plate sunk in a hill of its own slag, its furnace door the way in."""
    s = Home(12)
    cx, cy = C[0], C[1] + 24
    s.rock((cx, cy, 44), (212, 160, 60), ("sl1", "sl3", "sl2"), ("slx", "sl2", "slx"), amp=0.17, seed=11, pits=10, flat=22, sc=44)
    z = 65
    brick = ("bk1", "bk3", "bk2")
    iron = ("ir1", "ir3", "ir2")
    s.box((cx, cy + 14, z + 34), (118, 58, 38), brick)
    s.box((cx, cy + 14, z + 74), (124, 64, 5), iron)
    for zz in range(z + 6, z + 70, 6):                                        # courses
        s.box((cx, cy - 44, zz), (118, 1.0, 0.8), "bk2")
    for x in range(-110, 111, 22):
        s.box((cx + x, cy - 46, z + 34), (4.4, 4.5, 38), iron)
        for zz in range(8, 72, 9):
            s.blob((cx + x, cy - 51, z + zz), 1.4, "ir3")
    s.box((cx - 76, cy + 20, z + 84), (30, 34, 12), iron)
    s.box((cx + 74, cy + 24, z + 82), (34, 30, 8), brick)
    s.plates(cx - 40, cx + 40, cy - 30, cy + 66, z + 79, [iron, ("ir2",) * 3, ("rusty", "rust2", "ir1")], 26)
    for x, y, h, w in ((-88, 40, 66, 15), (-52, 46, 92, 17), (92, 38, 74, 16)):   # its stacks
        s.turn(cx + x, cy + y, [(z + 66, w), (z + 70 + h, w * .78)], brick)
        for zz in (0.3, 0.62, 0.95):
            s.turn(cx + x, cy + y, [(z + 70 + h * zz, w * 1.02), (z + 73 + h * zz, w * 1.02)], iron)
        s.turn(cx + x, cy + y, [(z + 54 + h, w * .56), (z + 71 + h, w * .56)], 0)
        s.turn(cx + x, cy + y, [(z + 50 + h, w * .56), (z + 60 + h, w * .56)], "slx" if alive else "hot1")
        if not alive:
            s.light((cx + x, cy + y - 8, z + 86 + h), 60, "#ff9a3a", 2.2)
    # the door: a furnace mouth, its two leaves open
    y = cy - 46
    s.blob((cx, y + 10, z + 20), (38, 26, 42), 0, pw=3.2)
    s.box((cx, y + 32, z + 24), (40, 3, 40), "hot2" if alive else "hot1")
    s.box((cx, y + 27, z + 6), (40, 6, 14), "hot1" if alive else "hot3")
    for x in range(-32, 33, 11):
        s.bar((cx + x, y + 20, z), (cx + x, y + 20, z + 60), 2.2, "ir2")
    for i in range(23):
        a = math.pi * i / 22
        s.box((cx + 42 * math.cos(a), y - 4, z + 22 + 40 * math.sin(a)), (6, 7, 6), iron, pitch=0)
    for sd in (-1, 1):
        s.box((cx + sd * 42, y - 4, z + 10), (6, 7, 14), iron)
        f = 22 * sd
        s.box((cx + sd * 56, y - 20, z + 26), (3.2, 19, 30), ("ir2", "ir1", "ir2"), yaw=-f)
        for q in (8, 26, 44):
            s.box((cx + sd * 55, y - 20, z + q), (4.6, 19, 2), ("hazard", "hazard_k", "rusty"), yaw=-f)
    s.light((cx, y - 8, z + 24), 120, "#ff8a2a", 3.4)
    s.light((cx, y - 58, z + 26), 130, "#ff7a1e", 1.7)
    # slag: it ran out of the walls and down, and some of it still does
    r = s.r
    for k, (x0, x1, w) in enumerate(((-24, -70, 9), (22, 58, 8), (-100, -168, 7), (102, 160, 8), (60, 116, 5), (-62, -124, 5))):
        P = [(cx + x0, y - 4, z + 1), (cx + x0 * .8 + x1 * .2 + r.uniform(-8, 8), y - 34, z), (cx + (x0 + x1) / 2 + r.uniform(-14, 14), y - 66, z - 1), (cx + x1, y - 104, z - 8)]
        s.tube(P, [w * 1.3, w * 1.5, w * 1.7, w * 2], ("slx", "sl2", "slx"), rough=2)
        live = k < 2 or alive and k < 4
        s.tube([(a, b, c + w * 1.1) for a, b, c in P], [w * .7, w * .6, w * .55, w * .2], ("hot1", "hot2", "hot1") if live else ("cool", "slx", "cool"))
        if live:
            for a, b, c in P[:3]:
                s.light((a, b, c + 16), 44, "#ff7a1e", 1.8)
    if alive:                                                                 # half a yard, melted where it stands
        for x, yy, a in ((-168, 0, 18), (166, -8, -24)):
            s.bar((cx + x, cy + yy - 30, 60), (cx + x, cy + yy - 30, 132), 4, iron)
            s.bar((cx + x, cy + yy + 34, 60), (cx + x + a * .2, cy + yy + 34, 120), 4, iron)
            s.tube([(cx + x, cy + yy - 36, 132), (cx + x + a * .3, cy + yy, 128), (cx + x + a, cy + yy + 34, 112)], [5, 5, 3], ("rusty", "ir1", "rust2"))
            s.tube([(cx + x, cy + yy - 34, 130), (cx + x - a, cy + yy - 48, 106), (cx + x - a * 1.4, cy + yy - 52, 72)], [4, 3, 6], ("rusty", "cool", "ir2"))
        for i in range(70):
            a, b = r.uniform(-190, 190), r.uniform(-150, -58)
            if abs(a) > 34 and s.g[int(cx + a), int(cy + b), 60]:
                s.box((cx + a, cy + b, 67), (r.uniform(2, 9), r.uniform(1.5, 4), r.uniform(1.5, 5)), (("rusty", "rust2", "ir2"), iron, ("steel2", "ir3", "ir2"))[i % 3], yaw=r.uniform(0, 180), pitch=r.uniform(-30, 30))
    else:                                                                    # stacked, swept, and under Clan colours
        for x, n in ((-150, 4), (-116, 3), (120, 3), (154, 4)):
            for k in range(n):
                for j in range(3):
                    s.box((cx + x + (0 if k % 2 else 2), cy - 82 + j * 9, 68 + k * 5), (13, 3.6, 2.2), ("ingot", "ingot2", "ingot") if x < 0 else ("bell1", "bell2", "bell3"))
        for x in (-128, 128):
            s.bar((cx + x, y - 10, 62), (cx + x, y - 10, z + 82), 1.8, "ir2")
            for k in range(24):
                s.box((cx + x + (1 + k) * (1 if x < 0 else -1), y - 10 + 2.6 * math.sin(k * .5), z + 62 - 2 * (k % 24 > 18)), (0.9, 1.1, 16 - 0.25 * k), ("cl1", "cl2", "cl1") if k < 9 or k > 14 else "bone")
        for x in (-92, -48, 48, 92):
            s.lamp(cx + x, y - 34, 66, 14, "lamp2", "#ffdca0", 56, 1.7)
        s.box((cx + 74, y - 74, 74), (22, 7, 7), ("wood_warm", "wood_warm2", "wood_warm"))       # where they sell it
        s.box((cx + 74, y - 74, 98), (26, 13, 2), ("cl1", "cl2", "cl1"), roll=0)
        for sd in (-1, 1):
            s.bar((cx + 74 + sd * 24, y - 84, 66), (cx + 74 + sd * 24, y - 84, 98), 1.3, "ir2")
    return s, (cx, y - 10, z + 14)


def keeper(alive):
    """A wreck's ribs, boxes stacked in every berth, and the bell hung where her bridge was."""
    s = Home(17)
    cx, cy, z = C[0], C[1] + 6, 62
    hull = ("gk1", "gk3", "gk2")
    # the hull: a long shell, broken open along the south and over the middle
    s.bar((cx - 170, cy + 20, z + 18), (cx + 178, cy + 20, z + 18), 66, hull, r2=60, flat=1.35)
    s.bar((cx - 172, cy + 20, z + 18), (cx + 180, cy + 20, z + 18), 60, 0, r2=54, flat=1.35)
    s.box((cx + 6, cy - 48, z + 34), (152, 62, 62), 0)
    s.rock((cx + 4, cy + 30, z + 74), (88, 70, 46), 0, 0, amp=0.35, sc=20, seed=6, pits=0)
    s.box((cx, cy + 8, z - 22), (196, 62, 5), ("gk2", "gk1", "gk2"))
    s.blob((cx - 176, cy + 20, z + 18), (56, 62, 46), hull, pw=2.4)                 # bow
    s.box((cx + 190, cy + 20, z + 18), (30, 56, 42), ("gk2", "gk1", "gk2"))
    for y in (-12, 20, 52):
        s.bar((cx + 210, cy + y, z + 18), (cx + 240, cy + y, z + 18), 13, ("gk3", "steel2", "gk2"), r2=16)
        s.bar((cx + 232, cy + y, z + 18), (cx + 246, cy + y, z + 18), 12, "soot")
    for x in range(-150, 176, 25):                                                  # ribs
        if abs(x) < 30:
            continue
        P = [(cx + x, cy - 48, z - 20), (cx + x + 3, cy - 52, z + 24), (cx + x + 5, cy - 34, z + 56 - abs(x) * .03), (cx + x + 6, cy + 2, z + 72)]
        s.tube(P, [4.6, 4.2, 3.6, 2.8], ("gk3", "gk1", "steel2"))
    for q in range(60):
        a = s.r.uniform(-170, 180)
        s.box((cx + a, cy + s.r.uniform(30, 74), z + s.r.uniform(48, 62) - abs(a) * .02), (s.r.uniform(4, 12), s.r.uniform(3, 7), 3), (hull, ("gk2",) * 3, ("rusty", "gk1", "gk2"))[q % 3])
    # the berths, and who lies in them
    y = cy + 34
    for x in range(-140, 170, 24):
        if abs(x) < 46:
            continue
        for k in range(3):
            s.box((cx + x, y + 2, z - 12 + 21 * k), (10.5, 16, 1.6), ("gk2", "ir2", "gk2"))
            if alive or k < 3:
                s.coffin((cx + x, y - 2, z - 5 + 21 * k), 90, (("box1", "box2", "box1"), ("bx1", "bx2", "bx1"), ("bx3", "box2", "bx3"))[(x // 24 + k) % 3], k=0.92, trim="soul" if alive else "bell3")
        s.box((cx + x - 12, y - 8, z + 16), (1.6, 4, 40), "ir2")
    # the bell in its frame, over the way in
    by = cy + 4
    for sd in (-1, 1):
        s.bar((cx + sd * 44, by - 10, z - 18), (cx + sd * 31, by, z + 92), 5, ("box1", "box2", "bx3"))
        s.bar((cx + sd * 44, by + 26, z - 18), (cx + sd * 31, by + 10, z + 92), 5, ("box1", "box2", "bx3"))
    s.bar((cx - 42, by + 5, z + 92), (cx + 42, by + 5, z + 92), 6.5, ("box1", "box2", "bx3"))
    bell = ("bell2", "bell1", "rusty") if alive else ("bell1", "bell3", "bell1")
    s.turn(cx, by, [(z + q, r0) for q, r0 in ((26, 31), (30, 31), (31, 27.5), (36, 24), (44, 20.5), (56, 18), (68, 16.5), (76, 14), (81, 9), (84, 5), (89, 4))], bell)
    s.turn(cx, by, [(z + 26, 26), (z + 40, 18), (z + 60, 14)], 0)
    s.bar((cx, by, z + 24), (cx, by, z + 40), 2, "ir2")
    s.blob((cx, by, z + 24), 6, ("ir1", "ir3", "ir2"))
    for zz in (44, 66):
        s.turn(cx, by, [(z + zz, 21.5 if zz == 44 else 18), (z + zz + 1, 21.5 if zz == 44 else 18)], "bell3", inner=4)
    # the deck before it: rows of markers with a dead man's helmet on each
    s.box((cx, cy - 92, z - 26), (150, 44, 5), ("gk2", "gk1", "ir2"), rough=0)
    r = s.r
    for yy in range(int(cy) - 128, int(cy) - 54, 18):
        for x in range(-136, 140, 20):
            if abs(x) < 24:
                continue
            X, Y = cx + x + r.uniform(-3, 3), yy + r.uniform(-3, 3)
            s.bar((X, Y, z - 22), (X, Y, z - 10), 1.2, "box2")
            s.blob((X, Y, z - 5), 5.6, (("helix_white2", "gk3", "helix_white2"), ("rust", "rust2", "rust"), ("blue2", "blue", "blue2"), ("ochre", "ochre2", "ochre"))[r.integers(4)])
            s.blob((X, Y - 4, z - 5.5), (4, 2.6, 2.4), "sould" if alive else "glass")
            if r.random() < (0.5 if alive else 0.32):
                s.blob((X + 6, Y - 5, z - 18), (1.4, 1.4, 3), "soul" if alive else "lamp")
                s.light((X + 6, Y - 10, z - 12), 22, "#74ffc0" if alive else "#ffb85c", 1.3)
    glow, gc = ("soul", "#5cf0ac") if alive else ("lamp2", "#ffc878")
    s.light((cx, by - 22, z + 20), 110, gc, 2.8)
    for x in (-110, 110):
        s.light((cx + x, cy + 4, z + 10), 100, gc, 1.7 if alive else 1.3)
    s.light((cx, cy - 104, z + 20), 130, gc, 0.9)
    for sd in (-1, 1):
        for k in range(4):
            s.lamp(cx + sd * 19, cy - 124 + 24 * k, z - 21, 9, glow, gc, 40, 1.4)
    for yy in range(int(cy) - 130, int(cy) - 10, 8):
        s.box((cx, yy, z - 20.5), (14, 3, 0.8), ("gk3", "steel2", "gk3"))
    if not alive:                                                                   # patched, and tended
        for x in range(-150, 176, 50):
            s.box((cx + x, cy + 44, z + 66), (18, 12, 2), ("steel", "bare_metal", "steel2"))
            s.lamp(cx + x, cy + 20, z + 60, 5, "lamp2", "#ffc878", 44, 1.2)
        for i in range(120):
            a, b = r.uniform(-140, 140), r.uniform(-132, -52)
            if abs(a) > 16:
                s.blob((cx + a, cy + b, z - 20), (1.8, 1.8, 1.4), ("green", "green2", "petal2", "petal3")[i % 4])
    return s, (cx, by - 20, z + 6)


def vale(alive):
    """A neat little office on a rock of its own: one door, a brass plate, and every blind down."""
    s = Home(23)
    cx, cy = C[0], C[1] + 26
    s.rock((cx, cy - 6, 40), (190, 146, 58), ("vr1", "vr3", "vr2"), ("vk1", "vk2", "vk1"), amp=0.15, seed=15, pits=12, flat=22, sc=50)
    z = 63
    wall, dark = ("vw1", "vw1", "vw2"), ("vk1", "vk1", "vk2")
    s.box((cx, cy - 34, z), (150, 92, 3), ("st_haze", "steel", "steel2"), pw=10)            # paving
    for x in range(-144, 145, 16):
        s.box((cx + x, cy - 34, z + 3), (0.7, 92, 0.6), "steel2")
    for y in range(-120, 56, 16):
        s.box((cx, cy + y, z + 3), (148, 0.7, 0.6), "steel2")
    s.box((cx, cy + 18, z + 36), (104, 44, 34), wall)
    s.box((cx, cy + 18, z + 4), (107, 47, 4), dark)
    s.box((cx, cy + 18, z + 72), (112, 51, 4), dark)
    s.box((cx, cy + 18, z + 77), (108, 47, 2), ("vg",) * 3)
    s.box((cx, cy + 22, z + 90), (62, 32, 14), wall)                                           # his own floor, up there
    s.box((cx, cy + 22, z + 106), (67, 36, 3), dark)
    s.plates(cx - 58, cx + 58, cy - 8, cy + 54, z + 109, [("steel2", "steel", "steel2"), dark, ("bare_metal", "steel", "steel2")], 12, h=(1, 5))
    for sd in (-1, 1):
        s.plates(cx + (64 if sd > 0 else -106), cx + (106 if sd > 0 else -64), cy - 20, cy + 58, z + 79, [("steel2", "steel", "steel2"), dark], 7, h=(2, 6), size=(5, 11))
    s.tube([(cx + 84, cy + 36, z + 78), (cx + 84, cy + 36, z + 124)], 1.6, "steel2")
    s.blob((cx + 84, cy + 34, z + 126), (13, 4, 13), ("vw1", "vw2", "vw1"))
    y = cy - 26
    glass = "viod" if alive else "warm"
    for x in (-86, -64, -42, 42, 64, 86):                                                      # windows, floor to ceiling
        s.box((cx + x, y - 0.6, z + 36), (9, 1.6, 25), "vk2")
        s.box((cx + x, y - 1.6, z + 36), (7.4, 1.6, 23.4), glass)
        if alive:                                                                              # blinds
            for k in range(-22, 23, 4):
                s.box((cx + x, y - 3, z + 36 + k), (7.4, 1.0, 1.1), ("vk1", "oru_plum3", "vk1"))
            s.box((cx + x, y - 2.6, z + 13), (7.4, 1.2, 1.4), "vio")
        else:
            s.box((cx + x, y - 3, z + 36), (0.8, 1.2, 23), "vk2")
            s.light((cx + x, y - 22, z + 22), 52, "#ffd592", 1.5)
        s.box((cx + x, y - 5, z + 8), (9, 4, 5), dark)                                       # a planter under each
        for k in range(16):
            s.blob((cx + x + s.r.uniform(-7, 7), y - 5 + s.r.uniform(-2, 2), z + 15 + s.r.uniform(-1, 4)), 2.3, ("green", "green2", "green")[k % 3])
    for x in range(-48, 49, 16):
        s.box((cx + x, cy - 9.6, z + 90), (6.4, 1.6, 9), glass if x % 32 else ("vio" if alive else "warm"))
    s.light((cx, cy - 26, z + 92), 60, "#b07cff" if alive else "#ffd592", 1.4)
    # the door
    s.box((cx, y - 8, z + 32), (25, 9, 31), dark)
    s.box((cx, y - 14, z + 28), (16, 10, 26), 0)
    s.box((cx, y - 3, z + 28), (16, 2, 26), "vio" if alive else "warm")
    for sd in (-1, 1):
        s.box((cx + sd * 8.4, y - 5.6, z + 28), (7.2, 1.4, 25), ("vk2", "vk1", "vk2")) if alive else s.box((cx + sd * 18, y - 20, z + 28), (1.6, 8, 25), ("vk1", "vk2", "vk1"))
        s.blob((cx + sd * 2.6, y - 7.6, z + 28), (1, 1, 5), "vg")
        s.bar((cx + sd * 21, y - 19, z + 3), (cx + sd * 21, y - 19, z + 62), 3.2, ("vw1", "vw2", "vw1"))
    s.box((cx, y - 12, z + 64), (31, 15, 3), dark)
    s.box((cx, y - 27, z + 64), (24, 1.2, 2.2), "vg")
    for k in range(3):
        s.box((cx, y - 24 - 6 * k, z + 6 - 2 * k), (24 + 3 * k, 6, 2), ("vw2", "vw1", "vw2"))
    s.box((cx, y - 78, z + 3.4), (13, 50, 1), ("petal", "red2", "petal") if alive else ("wr2", "blue2", "wr2"))
    for sd in (-1, 1):
        for k in range(5):
            s.lamp(cx + sd * 22, y - 44 - 20 * k, z + 3, 10, "vio" if alive else "lamp2", "#b07cff" if alive else "#ffdca0", 48, 1.6, post="vk2")
    s.light((cx, y - 24, z + 30), 80, "#b07cff" if alive else "#ffd592", 2.6)
    # two berths for people who are expected
    for sd in (-1, 1):
        s.turn(cx + sd * 98, cy - 88, [(z + 3, 30), (z + 4, 30)], ("vk1", "vk2", "vk1"))
        for i in range(24):
            a = TAU * i / 24
            s.box((cx + sd * 98 + 26 * math.cos(a), cy - 88 + 26 * math.sin(a), z + 5), (2, 2, 1), "vg" if i % 2 else "vw1")
    if alive:
        for sd in (-1, 1):                                                                    # a car that is always waiting
            s.box((cx + sd * 98, cy - 88, z + 12), (20, 9, 5), ("umbra_black", "vk2", "umbra_black"), pw=5)
            s.box((cx + sd * 98, cy - 88, z + 18), (11, 7.5, 4), ("glass", "umbra_black2", "glass"), pw=4)
            s.box((cx + sd * 98 + 18, cy - 96, z + 12), (2, 1.5, 1.2), "red_glow")
    else:                                                                                     # his files, out on the step for whoever is in them
        for i in range(9):
            x = (-56, -44, -32, 36, 48, 60, -50, 42, 54)[i]
            s.box((cx + x, y - 34 - 11 * (i // 6), z + 8 + 0 * i), (5, 4, 5), ("box1", "box2", "wood_warm"))
            s.box((cx + x, y - 34 - 11 * (i // 6), z + 14), (4, 3, 1), "petal2")
        s.box((cx - 98, cy - 74, z + 12), (17, 4, 3), ("wood_warm", "wood_warm2", "wood_warm"))
        s.box((cx + 98, cy - 74, z + 12), (17, 4, 3), ("wood_warm", "wood_warm2", "wood_warm"))
        s.bar((cx - 66, y - 60, z), (cx - 66, y - 60, z + 40), 1.6, "vk2")
        s.box((cx - 66, y - 61, z + 38), (16, 1.6, 9), ("vw1", "vw1", "vw2"))
        for k in (-4, 0, 4):
            s.box((cx - 66, y - 63, z + 38 + k), (11, 0.8, 0.8), "vk1")
    return s, (cx, y - 16, z + 18)


TAU = math.tau
HOMES = {"ivy": ivy, "dax": dax, "tinman": tinman, "keeper": keeper, "vale": vale}


def bake(key):
    for name in ("on", "off"):
        s, door = HOMES[key](name == "on")
        t = math.radians(TILT)
        view = (door[0], door[1] + door[2] * math.tan(t))                  # the way in is the middle of the picture
        view = (view[0], view[1] + 26 / math.cos(t))                       # or a little under it: there is more behind than before
        a = np.asarray(s.render(None, 1, view, (W, H), (-0.55, -0.35, 0.75), (1.42, 1.38, 1.32), (0.20, 0.23, 0.33), (0.14, 0.16, 0.24), bloom=0.4, tilt=TILT))
        flat = np.asarray(s.render(None, 1, view, (W, H), amb=(3, 3, 3), fill=(3, 3, 3), bloom=0.0, tilt=TILT))
        hit = Image.fromarray(((flat.max(axis=2) > 2) * 255).astype(np.uint8))
        m = hit.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
        Image.fromarray(np.dstack([a, np.asarray(m)])).save("%s/home_%s_%s.webp" % (OUT, key, name), quality=90, method=5)
        print(key, name, "the way in at", s.spot(*door))


if __name__ == "__main__":
    for k in sys.argv[1:] or HOMES:
        bake(k)
