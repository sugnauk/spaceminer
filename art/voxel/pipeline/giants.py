"""Designs for the giant beasts (not in the game yet): one for each kind of
country, each hidden in the land and then up and fighting, with you beside it.

    python3 art/voxel/pipeline/giants.py out_dir [names...] [--hidden|--up] [--draft]

| Beast | Country | What it does |
|---|---|---|
| hillback | plains, savanna | the hill you are standing by gets up |
| stilt | forest, jungle | some of the trunks are its legs |
| ray | high rock, ash | never lands; drags lightning under it |
| kraken | frozen lakes | hunts under the ice, arms come up round you |
| worm | desert, badlands | the sand worm many times over; turns the ground to a pit |
| crab | lava fields | wades in the lava with a volcano on its back |

Scenes are drawn with scene3d.py; when one is chosen its parts move to a model
script of their own, split up so legs, plates and arms can be hit and lost.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from scene3d import M, Frame, Scene, aim, mat, noise2, smooth  # noqa: E402

# a few stuffs of their own
mat("g_hide", "#6f6452")
mat("g_hide2", "#665b4b")
mat("g_hide3", "#7a6f5c")
mat("g_acid", "#b4ff2e", 1.4)
mat("g_stone", "#7d7b74")
mat("g_stone2", "#72706a")
mat("g_stone3", "#88867e")
mat("g_bone", "#d8cba8")
mat("g_bone2", "#b8a884")
mat("g_gum", "#a8323a")
mat("g_gum2", "#7c1f2c")
mat("g_eye", "#ffb22e", 1.5)
mat("g_bark", "#523f2f")
mat("g_bark2", "#48372a")
mat("g_bark3", "#5c4836")
mat("g_lich", "#a9b78a")
mat("g_ray", "#27364f")
mat("g_ray2", "#223049")
mat("g_ray3", "#2e3f5c")
mat("g_edge", "#5f7ea6")
mat("g_volt", "#7fe3ff", 1.5)
mat("g_volt2", "#2f9fe0", 1.1)
mat("g_volt3", "#e9fbff", 1.8)
mat("g_belly", "#b9c4cf")
mat("k_skin", "#4a2f78")
mat("k_skin2", "#40286a")
mat("k_skin3", "#5a3a8c")
mat("k_rim", "#9a78c4")
mat("k_pale", "#d9a9c9")
mat("k_pale2", "#b57fae")
mat("k_glow", "#3cf0d0", 1.4)
mat("k_beak", "#2a2430")
mat("i_ice", "#a9d0e4")
mat("i_ice2", "#96c2da")
mat("i_ice3", "#c4e0ec")
mat("i_deep", "#5b93b8")
mat("i_deep2", "#35648f")
mat("i_deep3", "#1d3f69")
mat("i_water", "#0d2440")
mat("i_water2", "#12305285"[:7])
mat("i_snow", "#e6edf2")
mat("i_snow2", "#d3dee8")
mat("c_shell", "#1f4a4c")
mat("c_shell2", "#153436")
mat("c_shell3", "#2f6a67")
mat("c_leg", "#d99a2b")
mat("c_leg2", "#b0741c")
mat("c_rim", "#c4632a")
mat("v_shell", "#3d3b45")
mat("v_shell2", "#35333d")
mat("v_shell3", "#47454f")
mat("v_rim", "#6c6974")
mat("v_dark", "#1d1b22")
mat("v_red", "#96301f")
mat("v_red2", "#86281b")
mat("v_red3", "#a63a24")
mat("v_tip", "#e0c9a0")
mat("l_hot", "#ffb52e", 1.05)
mat("l_mid", "#f2641a", 0.85)
mat("l_deep", "#b32c0a", 0.6)
mat("l_crust", "#3a1a14", 0.05)
mat("l_crust2", "#241414", 0.0)

HIDE = ("g_hide", "g_hide3", "g_hide2")
STONE = ("g_stone", "g_stone3", "g_stone2")
BONE = ("g_bone", "g_bone", "g_bone2")
GUM = ("g_gum", "g_gum", "g_gum2")
GRASS = ("ter_grass1", "ter_grass2", "ter_grass3")
SOIL = ("ter_dirt", "ter_dirt", "ter_dirt2")
BARK = ("g_bark", "g_bark3", "g_bark2")


def top_of(s, x, y):
    c = np.nonzero(s.g[int(x), int(y)])[0]
    return int(c[-1]) + 1 if len(c) else 0


def scatter(s, names, n, seed, keep=lambda x, y: True, z=None, k=1.0):
    r = np.random.default_rng(seed)
    nx, ny = s.g.shape[:2]
    for _ in range(n):
        x, y = r.random() * nx, r.random() * ny
        if keep(x, y):
            nm = names[int(r.random() * len(names))]
            s.stamp(nm, x, y, None if z is None else z, yaw=r.random() * 360, k=k)


def debris(s, c, n, spread, up, mats, seed, size=(1.5, 5.0)):
    """Clods in the air and on the ground round c."""
    r = np.random.default_rng(seed)
    for _ in range(n):
        a, q = r.random() * math.tau, spread * (0.45 + 0.75 * r.random())
        z = c[2] + up * r.random() ** 1.6
        b = size[0] + (size[1] - size[0]) * r.random() ** 2
        s.blob((c[0] + math.cos(a) * q, c[1] + math.sin(a) * q, z), (b, b * 0.8, b * 0.8), mats[int(r.random() * len(mats))], pw=3, rough=1.0)


def crater(s, c, r0, r1, h, m, seed=1, lumps=40):
    """A thrown-up ring of ground."""
    rng = np.random.default_rng(seed)
    for i in range(lumps):
        a = i * math.tau / lumps + rng.random() * 0.1
        q = r0 + (r1 - r0) * rng.random()
        b = h * (0.55 + 0.6 * rng.random())
        x, y = c[0] + math.cos(a) * q, c[1] + math.sin(a) * q
        s.blob((x, y, s.at(x, y) - b * 0.2), (b * 1.5, b * 1.2, b), m, Frame((0, 0, 0), math.degrees(a)), pw=2.6, rough=2.5)


def eye(s, p, r, glow="g_eye", col="#ffb22e", reach=60, k=1.2):
    s.blob(p, r, glow)
    s.light((p[0], p[1], p[2]), reach, col, k)


# --------------------------------------------------------------- hillback


def plate(s, p, A, r, m, edge, pw=3.2, lip=1.5):
    """One clean scute: a rim in a second tone showing all round it."""
    r = np.asarray(r, float)
    s.blob(p, r + (lip, lip, -r[2] * 0.25), edge, A, pw=pw)
    s.blob(p, r, m, A, pw=pw, sc=14)


def hillback(s, o, yaw, up):
    """A thing like a tortoise with a hill grown on it."""
    lift = 92 if up else -6
    f = Frame(o, yaw, 6 if up else 0, 0)
    c = f.p(0, 0, lift)
    R = np.array((156, 118, 80.0))
    if up:
        s.blob(f.p(0, 0, lift + 2), (138, 98, 30), HIDE, f, pw=2.4)
        for x, sd in ((90, 1), (90, -1), (-86, 1), (-86, -1)):       # four pillars, scales in rings
            reach = 26 if (x > 0) == (sd > 0) else -8              # mid stride
            hip = f.p(x, sd * 76, lift + 2)
            kn, ft = f.p(x + 12 + reach * 0.5, sd * 100, lift - 34), f.p(x + 4 + reach, sd * 104, 0)
            ft[2] = s.at(ft[0], ft[1]) + 6
            s.tube([hip, kn, ft], [38, 31, 27], HIDE)
            face = math.radians(yaw)
            for t in (0.0, 0.24, 0.48, 0.72):
                q = kn + (ft - kn) * t
                for a in range(-3, 4):
                    aa = face + (a + (0.5 if round(t / 0.24) % 2 else 0)) * 0.52
                    v = np.array((math.cos(aa), math.sin(aa), 0))
                    plate(s, q + v * (30 - 4 * t), aim(v), (4, 7, 8.5), STONE, "g_hide2", lip=1)
            s.blob(ft + (0, 0, 1), (34, 34, 12), HIDE, pw=2.4)
            for a in range(-2, 3):
                aa = face + a * 0.5
                v = np.array((math.cos(aa), math.sin(aa), 0))
                s.blob(ft + v * 31 + (0, 0, -2), (10, 7.5, 8), "g_bone", aim(v), pw=2.4)
        s.tube([f.p(-136, 0, lift), f.p(-184, 10, lift - 24), f.p(-218, 26, lift - 40)], [26, 17, 9], HIDE)
    # the shell: a smooth hill, ringed by two courses of great stone scutes
    s.blob(c, R, STONE, f, pw=2.2, sc=16, cut=(-9, 9, -9, 9, -0.12, 9))
    s.blob(c + (0, 0, 4), R * (0.985, 0.98, 1.0), GRASS, f, pw=2.2, rough=2, sc=30, cut=(-9, 9, -9, 9, 0.3, 9))
    for n, q, z, r, tip in ((18, 0.84, 0.44, (24, 21, 9), 0.62), (17, 0.985, 0.08, (24, 24, 12), 0.05)):
        for i in range(n):
            a = (i + (0.5 if n == 17 else 0)) * math.tau / n
            ca, sa = math.cos(a), math.sin(a)
            p = f.p(R[0] * q * ca, R[1] * q * sa, lift + R[2] * z)
            nrm = f.d(ca * (1 - tip) / R[0] * 100, sa * (1 - tip) / R[1] * 100, tip)
            d = f.d(ca, sa, -tip * 1.0 - 0.5)
            A = aim(d, nrm + (0, 0, 0.35))
            plate(s, p, A, r, STONE, "g_hide2", pw=3.4, lip=2)
            s.blob(p + A @ np.array((-2, 0, r[2] * 0.72)), (r[0] * 0.55, r[1] * 0.55, r[2] * 0.45), "g_stone3", A, pw=2.6)
    # one line of standing rocks down the spine
    for x, b in ((98, 17), (52, 24), (0, 29), (-54, 24), (-100, 17)):
        z = lift + R[2] * math.sqrt(max(0.05, 1 - (x / R[0]) ** 2))
        A = Frame((0, 0, 0), yaw, 58)
        s.blob(f.p(x, 0, z + b * 0.35), (b * 1.35, b * 0.62, b * 0.8), STONE, A, pw=3.0, rough=1.2, sc=14)
        s.blob(f.p(x, 0, z + b * 0.35) + A.R @ np.array((b * 0.7, 0, 0)), (b * 0.62, b * 0.48, b * 0.62), "g_stone3", A, pw=3.0)
    if up:                                                          # roots and earth hanging off the rim
        r = np.random.default_rng(3)
        for i in range(34):
            a = i * math.tau / 34
            p = f.p(R[0] * 0.98 * math.cos(a), R[1] * 0.98 * math.sin(a), lift - 6)
            L = 12 + r.random() * 24
            s.bar(p, p - (0, 0, L), 2.4, "bark", r2=0.8)
            if i % 3 == 0:
                s.blob(p - (0, 0, L + 8 + r.random() * 26), 2.5 + r.random() * 3, "ter_dirt")
    for nm, x, y, k in (("vx_ter_tree_0", -26, 44, 1.0), ("vx_ter_tree_0_v3", 40, 44, 0.85), ("vx_ter_tree_0_v3", -78, -36, 0.85), ("vx_ter_tree_0", -84, 34, 0.8), ("vx_ter_bush", 14, -48, 1), ("vx_ter_bush_v2", -28, -56, 1), ("vx_ter_bush", 74, -34, 0.8)):
        p = f.p(x, y, 0)
        s.stamp(nm, p[0], p[1], top_of(s, p[0], p[1]) - 5, yaw=x * 3, k=k)
    # neck and head
    if up:
        s.tube([f.p(116, 0, lift + 4), f.p(162, -2, lift + 18), f.p(204, -4, lift + 14)], [52, 42, 36], HIDE)
        for k in range(5):
            q = f.p(138 + k * 14, -2, lift + 50 - k * 1.5)
            plate(s, q, aim(f.d(1, 0, -0.05)), (8, 21 - k, 6), STONE, "g_hide2")
        h = Frame(f.p(218, -4, lift + 20), yaw - 6, 20, k=1.25)
        gape = 34
    else:
        h = Frame(f.p(172, -8, 12), yaw - 6, -4, k=1.12)
        gape = 1
    k0 = h.k
    b = lambda q, r, m, g=h, **kw: s.blob(g.p(*q), np.asarray(r, float) * k0, m, g, **kw)  # noqa: E731
    j = Frame(h.p(10, 0, -12), yaw - 6, (20 if up else -4) - gape, k=k0)
    # skull: a clean wedge, wide at the cheeks, down to a hooked beak
    b((2, 0, 2), (44, 38, 30), HIDE, pw=2.5)
    b((36, 0, -1), (38, 27, 19), HIDE, pw=2.7)
    b((28, 0, -8), (42, 25, 8), HIDE, j, pw=2.8)
    if up:
        b((26, 0, -1), (37, 20, 4), "g_gum", j, pw=2.8)
        b((28, 0, -14), (38, 22, 6), "g_gum2", pw=2.8)
        s.tube([j.p(0, 0, 4), j.p(26, 0, 7), j.p(50, 0, 6)], [9 * k0, 8 * k0, 4 * k0], "g_gum")
        for sd in (-1, 1):
            for k in range(5):
                s.bar(j.p(14 + k * 10, sd * (22 - k * 1.8), 0), j.p(15 + k * 10, sd * (22 - k * 1.8), 10), 3.6, "g_bone", r2=1)
                s.bar(h.p(26 + k * 9, sd * (24 - k * 2), -13), h.p(27 + k * 9, sd * (24 - k * 2), -23), 3.6, "g_bone", r2=1)
    s.tube([h.p(48, 0, 13), h.p(72, 0, 9), h.p(83, 0, -4), h.p(82, 0, -20)], [17 * k0, 14 * k0, 9 * k0, 2], "g_bone")
    s.tube([j.p(56, 0, -6), j.p(70, 0, -2), j.p(74, 0, 8)], [11 * k0, 8 * k0, 2], "g_bone2")
    # the ram: three overlapping plates of stone, moss only on the last
    A = lambda pt: Frame((0, 0, 0), yaw - 6, (20 if up else -4) + pt)  # noqa: E731
    for q, r, pt in (((40, 0, 18), (15, 21, 7), -10), ((22, 0, 27), (18, 29, 8), -4), ((-4, 0, 33), (24, 34, 9), 4)):
        plate(s, h.p(*q), A(pt), np.array(r) * k0, STONE, "g_hide2", pw=3.2, lip=2.5)
    s.blob(h.p(-8, 0, 42), np.array((19, 25, 4)) * k0, GRASS, A(4), rough=1)
    for sd in (-1, 1):
        s.tube([h.p(-6, sd * 30, 26), h.p(-18, sd * 56, 30), h.p(4, sd * 76, 24), h.p(36, sd * 74, 18), h.p(52, sd * 62, 20)], [15 * k0, 13 * k0, 10 * k0, 6 * k0, 1.5], STONE, n=40)
        for k in range(1, 5):                                       # growth rings
            P, R2 = smooth([h.p(-6, sd * 30, 26), h.p(-18, sd * 56, 30), h.p(4, sd * 76, 24), h.p(36, sd * 74, 18)], [15 * k0, 13 * k0, 10 * k0, 6 * k0], 21)
            i = k * 4
            s.blob(P[i], (2.4, R2[i] + 1.6, R2[i] + 1.6), "g_hide2", aim(P[i + 1] - P[i - 1]))
        b((30, sd * 26, 7), (13, 7, 10), "v_dark")
        eye(s, h.p(33, sd * 30, 7), np.array((6.5, 4, 5.5)) * k0, reach=60, k=1)
        s.blob(h.p(35, sd * 33.5, 7), np.array((2, 2, 5)) * k0, "v_dark", h)
        s.blob(h.p(28, sd * 28, 17), np.array((18, 9, 5)) * k0, STONE, A(-14), pw=3)
    if not up:                                                      # one eye open, on the side you are not looking at
        q = h.p(40, -22, 0)
        q[2] = top_of(s, q[0], q[1])
        s.blob(q, (15, 11, 6), "g_bark2", h)
        eye(s, q + (1, -2, 3), (9, 6, 5), reach=50, k=1.4)
        s.blob(q + (1.5, -5, 6), (2.4, 3.4, 4), "v_dark")
    return f


def scene_hillback(up):
    s = Scene(700, 820, 310)
    nx, ny = 700, 820
    H = 14 + noise2(nx, ny, 90, 3) * 12 + noise2(nx, ny, 22, 4) * 3
    o = (330, 440, 0)
    X, Y = np.mgrid[0:nx, 0:ny]
    if up:                                                          # the hole it left
        a = math.radians(-48)
        u, v = (X - 318) * math.cos(a) + (Y - 452) * math.sin(a), -(X - 318) * math.sin(a) + (Y - 452) * math.cos(a)
        q = np.hypot(u / 165, v / 125) + (noise2(nx, ny, 14, 8) - 0.5) * 0.16
        H = np.where(q < 1, np.maximum(4, H - 12 * np.clip((1 - q) * 5, 0, 1)), H + 7 * np.exp(-((q - 1.06) / 0.07) ** 2))
    s.ground(H, GRASS, "ter_dirt")
    if up:
        m = (q < 1.1)
        n = noise2(nx, ny, 5, 2)
        for x, y in zip(*np.nonzero(m)):
            h = int(s.H[x, y])
            s.g[x, y, max(0, h - 2):h] = M["ter_dirt"] if n[x, y] > 0.42 else M["ter_dirt2"]
    s.ny = ny
    far = lambda x, y: abs(x - 330) + abs(y - 440) > 330 or not up and math.hypot(x - 330, y - 440) > 215  # noqa: E731
    clear = lambda x, y: far(x, y) and math.hypot(x - 452, y - 196) > 75 and math.hypot(x - 516, y - 236) > 60 and y > 60  # noqa: E731
    scatter(s, ["vx_fl_c_tuft", "vx_fl_c_petals", "vx_fl_c_clover", "vx_fl_c_tuft_v2", "vx_fl_c_petals", "vx_ter_grass"], 260, 1, lambda x, y: math.hypot(x - 330, y - 440) > (195 if up else 150) and math.hypot(x - 452, y - 196) > 52)
    scatter(s, ["vx_ter_bush", "vx_ter_boulder_0", "vx_ter_boulder_1", "vx_ter_tree_0", "vx_fl_birch"], 42, 6, clear)
    hillback(s, (322, 452, 12), -48, up)
    if up:
        s.you(452, 196, 112, legs="walk0")
    else:
        s.you(516, 236, 160)
    return s, dict(view=(385, 470 if up else 400), sunc=(1.6, 1.42, 1.12), haze=("#c9d6c0", 0.16, 60))


# -------------------------------------------------------------- stiltwalker


def stilt_leg(s, hip, knee, shin, foot, r=13, claw=True, spear=False):
    """A leg that passes for a trunk: two clean lengths of bark, a pale knot
    at each joint, a root foot (or a point)."""
    hip, knee, shin, foot = (np.asarray(q, float) for q in (hip, knee, shin, foot))
    side = np.cross(knee - hip, (0, 0, 1.0))
    side = side / max(np.linalg.norm(side), 1e-6)
    rng = np.random.default_rng(int(abs(foot[0] * 7 + foot[1])))
    bow = side * (rng.random() * 12 - 6)
    pts = [hip, (hip + knee) / 2 + (0, 0, 13) + bow, knee, (knee * 0.55 + shin * 0.45) + bow, shin, (shin + foot) / 2 - bow * 0.7 + (0, 0, 4), foot]
    rs = [r * 1.25, r * 0.86, r * 1.22, r * 0.78, r * 0.98, r * 0.62, 1.6 if spear else r * 0.85]
    P, Q = smooth(pts, rs, 90)
    for i in range(89):
        s.bar(P[i], P[i + 1], Q[i], BARK, r2=Q[i + 1], sc=9, rough=0.9)
    for k in range(7):                                              # ropes of root wound along it
        a0, tw = k * 0.9, 0.018 * (1 if k % 2 else -1)
        pts2 = []
        for i in range(3, 86, 4):
            d = P[i + 1] - P[i]
            d = d / np.linalg.norm(d)
            v = np.cross(d, (0.3, 1, 0.2))
            v = v / np.linalg.norm(v)
            w = np.cross(d, v)
            a = a0 + tw * i
            pts2.append(P[i] + (v * math.cos(a) + w * math.sin(a)) * Q[i] * 0.86)
        s.tube(pts2, np.interp(np.linspace(0, 1, len(pts2)), (0, 0.4, 1), (3.6, 3.0, 1.2 if spear else 2.6)), ("g_bark3", "g_bark", "g_bark2")[k % 3], n=60)
    for i, k in ((30, 1.0), (60, 0.9)):                             # pale scars where it bends: the places to hit
        d = P[i + 1] - P[i - 1]
        A = aim(d)
        s.blob(P[i], (r * 0.62, Q[i] * 1.13, Q[i] * 1.13), PALE, A, pw=2.6, rough=2.0, sc=9)
        s.blob(P[i], (r * 0.2, Q[i] * 1.24, Q[i] * 1.24), "g_bark2", A, rough=1.4)
        v = np.array((side[0], side[1], 0.7)) * (1 if i == 30 else -1)
        s.tube([P[i], P[i] + v * 20, P[i] + v * 27 + d * 4], [5, 3, 0.9], BARK, n=8)
    for i in range(6, 30, 2):                                       # moss lying along the top of the thigh
        s.blob(P[i] + (0, 0, Q[i] * 0.86), (7, Q[i] * 0.72, 3.4), MOSS, aim(P[i + 1] - P[i]), rough=2.2, sc=9)
    for i in (12, 19, 25):
        q = P[i] + side * Q[i] * 0.8
        s.bar(q, q - (0, 0, 22 + rng.random() * 26), 1.5, "leaf2", r2=0.8)
    if spear:
        s.tube(P[74:], np.append(Q[74:89] + 0.7, 1.4), "g_bone", n=26)
    elif claw:
        for k in range(6):
            a = k * math.tau / 6 + 0.3
            v = np.array((math.cos(a), math.sin(a), 0))
            u = 24 + 10 * (k % 2)
            s.tube([foot + (0, 0, 20), foot + v * 12 + (0, 0, 8), foot + v * u * 0.7 + (-v[1] * 4, v[0] * 4, 3), foot + v * u + (0, 0, -3)], [8, 6, 4, 1.4], BARK, n=14)


PALE = ("g_lich2", "g_lich2", "g_lich3")
MOSS = ("leaf2", "ter_moss", "leaf2")
mat("g_lich2", "#c6c39c")
mat("g_lich3", "#b7b48c")


def stilt(s, o, yaw, up):
    Z = 176 if up else 204
    f = Frame(o, yaw, -4 if up else 0)
    g = Frame(o, yaw)
    if up:                                                          # six, evenly round it
        for x, y, hx, spear in ((178, 104, 34, True), (128, -128, 34, False), (4, 182, 4, False), (-8, -182, 4, False), (-156, 124, -26, False), (-160, -118, -26, False)):
            hip = f.p(hx, 24 if y > 0 else -24, Z)
            ft = g.p(x, y, 0)
            ft[2] = s.at(ft[0], ft[1])
            kn, sh = g.p(x * 0.58, y * 0.62, Z + (62 if x > -100 else 26)), g.p(x * 0.9, y * 0.93, 96)
            if spear:
                kn, sh, ft = g.p(104, 84, Z + 74), g.p(178, 92, 112), g.p(206, 84, 5)
            stilt_leg(s, hip, kn, sh, ft, 14, spear=spear)
            if spear:
                crater(s, ft, 15, 24, 7, "ter_dirt", 5, 14)
                debris(s, ft + (0, 0, 8), 18, 32, 34, ("ter_dirt", "ter_path"), 3, (1.8, 4.6))
    else:                                                          # drawn together: one great old trunk
        for i in range(8):
            a = i * math.tau / 8 + 0.2
            q = Frame(o, 0)
            ft = q.p(math.cos(a) * 52, math.sin(a) * 52, 0)
            ft[2] = s.at(ft[0], ft[1])
            s.tube([q.p(math.cos(a) * 15, math.sin(a) * 15, Z), q.p(math.cos(a + 0.2) * 24, math.sin(a + 0.2) * 24, 120), q.p(math.cos(a) * 31, math.sin(a) * 31, 46), ft], [14, 15, 16, 10], BARK, n=30, sc=12)
            v = np.array((math.cos(a), math.sin(a), 0))
            s.tube([ft + (0, 0, 12), ft + v * 16 + (0, 0, 5), ft + v * 32], [9, 6, 1.6], BARK, n=9)
            s.blob(q.p(math.cos(a + 0.1) * 29, math.sin(a + 0.1) * 29, 92), (17, 17, 9), PALE, pw=2.4)
    # body: a waist, and an abdomen roofed in seven overlapping plates
    s.blob(f.p(14, 0, Z - 4), (52, 34, 24), BARK, f, sc=12)
    s.blob(f.p(-62, 0, Z), (68, 44, 32), BARK, f, sc=12)
    for k in range(7):                                              # back to front, each lapping the one behind
        x = -118 + k * 23
        w = (24, 36, 44, 46, 42, 36, 30)[k]
        z = Z + (6, 14, 20, 22, 20, 15, 11)[k]
        A = Frame((0, 0, 0), yaw, 14)
        plate(s, f.p(x, 0, z), A, (22, w, 15), BARK, PALE, pw=2.7, lip=3)
        s.blob(f.p(x - 2, 0, z + 11), (15, w * 0.3, 8), MOSS, A, pw=2.4, rough=1, sc=12)
        for sd in (-1, 1):
            s.tube([f.p(x - 8, sd * w * 0.8, z + 5), f.p(x - 22, sd * (w + 8), z + 9), f.p(x - 34, sd * (w + 9), z + 18)], [5, 3.6, 1], PALE, n=8)
    rng = np.random.default_rng(11)
    if not up:                                                      # a crown pulled over its back
        for k in range(46):
            a, q = rng.random() * math.tau, 88 * math.sqrt(rng.random())
            p = f.p(-8 + math.cos(a) * q * 1.15, math.sin(a) * q, Z + 38 + 26 * (1 - (q / 88) ** 2))
            s.blob(p, (22, 22, 16), ("leaf1", "leaf3", "leaf2"), rough=6, sc=5)
    # head: a smooth pale mask, four eyes a side in one curve, split jaws
    h = Frame(f.p(88 if up else 44, 0, Z + (6 if up else -4)), yaw, -12 if up else -8, k=1.35 if up else 1.1)
    k0 = h.k
    b = lambda q, r, m, **kw: s.blob(h.p(*q), np.asarray(r, float) * k0, m, h, **kw)  # noqa: E731
    s.tube([f.p(44, 0, Z), h.p(-20, 0, 2)], [24, 22 * k0], BARK, n=8, sc=12)
    b((0, 0, -4), (32, 29, 18), BARK, pw=2.5, sc=12)
    b((4, 0, 3), (32, 26, 17), PALE, pw=2.5, sc=20)
    b((6, 0, 17), (24, 3, 5), "g_bark2", pw=2.4)                      # a crest line down the mask
    for sd in (-1, 1):
        s.tube([h.p(-10, sd * 19, 14), h.p(-24, sd * 34, 32), h.p(-22, sd * 50, 52), h.p(-6, sd * 60, 66)], [7, 6, 4.4, 1.2], BARK, n=20)      # antlers, a matched pair
        s.tube([h.p(-24, sd * 35, 33), h.p(-44, sd * 40, 44), h.p(-54, sd * 52, 54)], [4.6, 3.6, 1], BARK, n=10)
        s.tube([h.p(-22, sd * 49, 51), h.p(-40, sd * 60, 62)], [3.8, 1], BARK, n=6)
        for i, (x, y, z, r) in enumerate(((33, 8, 5, 2.6), (28, 16, 9, 6.0), (16, 24, 8, 3.4), (18, 11, 17, 2.4))):
            if not up and i != 1:
                continue
            q = h.p(x, sd * y, z)
            s.blob(q, (r + 2.4) * k0, "g_bark2")
            eye(s, q + h.d(2.6, sd * 0.8, 2.2) * k0, r * k0, reach=44, k=0.6)
        if up:
            J = [h.p(22, sd * 16, -8), h.p(50, sd * 32, -10), h.p(76, sd * 27, -16), h.p(90, sd * 7, -24)]
            s.tube(J, [11, 11, 8, 1.6], BARK, n=26, sc=12)
            P, R2 = smooth(J, [11, 11, 8, 1.6], 26)
            for i in (9, 13, 17, 21):
                s.bar(P[i], P[i] + h.d(0.25, -sd, 0) * 15, 3.6, "g_bone", r2=0.9)
            s.tube(P[19:], np.linspace(R2[19] + 0.6, 1.6, len(P[19:])), "g_bone", n=10)
    if up:
        b((26, 0, -11), (11, 11, 8), "g_gum")
        for k in range(5):
            q = h.p(30 + (k % 2) * 7, (k - 2) * 5, -19)
            s.bar(q, q - (0, 0, 18 + (k * 13) % 22), 1.4, PALE, r2=0.7)


def scene_stilt(up):
    nx, ny = 760, 960
    s = Scene(nx, ny, 340)
    for a, b in (("ter_grass1", "#3a6b34"), ("ter_grass2", "#447a39"), ("ter_grass3", "#2d5830"), ("ter_tip", "#7fb04a"), ("ter_moss", "#4c7a36"), ("ter_dirt", "#5a4028"), ("ter_dirt2", "#46301f"),
                 ("leaf1", "#2f8038"), ("leaf2", "#1f6032"), ("leaf3", "#62b03e"), ("ter_flower", "#f06aa0")):
        mat(a, b)
    s.ground(12 + noise2(nx, ny, 80, 13) * 10 + noise2(nx, ny, 18, 14) * 3, ("ter_grass3", "ter_grass3", "ter_moss"), "ter_dirt2", sc=60)
    c = (370, 480)
    you = (486, 262) if up else (478, 372)
    near = lambda x, y, r: math.hypot(x - c[0], y - c[1]) < r or math.hypot(x - you[0], y - you[1]) < 46  # noqa: E731
    scatter(s, ["vx_fl_c_moss", "vx_fl_c_clover", "vx_fl_c_litter", "vx_fl_fern", "vx_fl_c_buttons", "vx_fl_c_moss"], 260, 21, lambda x, y: not near(x, y, 60))
    scatter(s, ["vx_fl_jungle", "vx_fl_jungle", "vx_fl_palm", "vx_ter_tree_0", "vx_fl_bamboo"], 40, 25, lambda x, y: not near(x, y, 285 if up else 130) and not (abs(x - 420) < 210 and y < 330) and y > 80)
    stilt(s, (c[0], c[1], 14), -52, up)
    s.you(you[0], you[1], 128 if up else 145, legs="walk0" if up else "idle")
    return s, dict(view=(392, 560 if up else 562), sunc=(1.55, 1.45, 1.1), amb=(0.3, 0.42, 0.42), haze=("#9fc7a8", 0.2, 70))


# --------------------------------------------------------------- storm ray


def bolt(s, a, b, r, seed, branch=3, light=True):
    rng = np.random.default_rng(seed)
    a, b = np.array(a, float), np.array(b, float)
    n = 9
    L = np.linalg.norm(b - a)
    P = [a + (b - a) * t + (rng.normal(0, L * 0.05, 3) if 0 < t < 1 else 0) for t in np.linspace(0, 1, n)]
    for i in range(n - 1):
        s.bar(P[i], P[i + 1], r * 1.5, "g_volt2")
    for i in range(n - 1):
        s.bar(P[i], P[i + 1], r, "g_volt3")
    for k in range(branch):
        i = 2 + int(rng.random() * (n - 4))
        q = P[i] + rng.normal(0, 1, 3) * L * 0.13 - (0, 0, L * 0.12)
        m = (P[i] + q) / 2 + rng.normal(0, L * 0.03, 3)
        s.bar(P[i], m, r * 0.7, "g_volt")
        s.bar(m, q, r * 0.6, "g_volt2", r2=0.5)
    if light:
        s.light(b + (0, 0, 10), 120, "#7fd8ff", 2.6)
        s.light((a + b) / 2, 110, "#7fd8ff", 1.0)


def ray(s, o, yaw):
    f = Frame(o, yaw, 0, -7)
    span = 212

    def wing(y):
        """Along the span: leading and trailing edge, height, thickness."""
        t = abs(y) / span
        lead = 74 * (1 - t ** 1.7) + 12 * math.sin(t * math.pi) - 62 * t ** 2.4
        trail = -78 * (1 - t) ** 0.8 - 76 * t ** 1.4 + 26 * math.sin(t * math.pi) - 10 * t
        z = 46 * t ** 1.9 - 16 * math.sin(t * math.pi) + (9 * math.sin(t * 5))
        return lead, min(trail, lead - 4), z, 21 * (1 - t) ** 1.25 + 2.6
    for y in np.arange(-span, span + 0.1, 1.5):
        a, b, z, th = wing(y)
        for k in range(10):
            t0, t1 = k / 10, (k + 1) / 10
            r0 = th * (math.sin(math.pi * min(1, 0.16 + t0 * 0.84)) ** 0.7) + 1.4
            r1 = th * (math.sin(math.pi * min(0.985, 0.16 + t1 * 0.84)) ** 0.7) + 1.4
            p, q = f.p(a + (b - a) * t0, y, z), f.p(a + (b - a) * t1, y, z)
            s.bar(p - (0, 0, 2.4), q - (0, 0, 2.4), r0, "g_belly", r2=r1, flat=1.0)
            s.bar(p, q, r0, ("g_ray", "g_ray3", "g_ray2"), r2=r1, sc=9)
    # leading edge rimmed, a row of blade fins down the back
    for sd in (-1, 1):
        E = [f.p(wing(y * sd)[0], y * sd, wing(y * sd)[2] + 1) for y in np.linspace(12, span, 18)]
        s.tube(E, np.linspace(7, 2, 18), ("g_ray3", "st_haze", "g_ray3"), rough=1)
        for i, y in enumerate(np.linspace(40, span - 12, 9)):       # trailing barbs
            a, b, z, th = wing(y)
            s.tube([f.p(b + 6, sd * y, z), f.p(b - 14, sd * (y + 5), z + 1), f.p(b - 34 + i, sd * (y + 16), z + 7)], [5, 3.6, 1], ("g_ray2", "g_ray", "g_ray2"))
        # ribs under the hide, and between them storm veins that fork and thin
        def on(y, u):
            a, b, z, th = wing(y)
            return f.p(a + (b - a) * u, sd * y, z + th * (math.sin(math.pi * min(0.985, 0.16 + u * 0.84)) ** 0.7) + 1.2)
        for u0, u1, far in ((0.1, 0.3, 0.98), (0.3, 0.56, 0.93), (0.52, 0.84, 0.84)):
            L = [on(16 + (span * far - 16) * t, u0 + (u1 - u0) * t ** 1.4) for t in np.linspace(0, 1, 15)]
            s.tube([p - (0, 0, 1.4) for p in L], np.linspace(8, 2.4, 15), ("g_ray3", "g_edge", "g_ray3"), n=80, sc=16)
            s.tube([p + (0, 0, 3.0) for p in L], np.linspace(3.2, 1.0, 15), "g_volt2", n=120)
            s.tube([p + (0, 0, 4.6) for p in L], np.linspace(1.9, 0.7, 15), "g_volt3", n=120)
            for k, t0 in enumerate((0.2, 0.38, 0.56, 0.74)):           # each forks back towards the trailing edge
                pts = [on(16 + (span * far - 16) * (t0 + 0.16 * t), u0 + (u1 - u0) * t0 ** 1.4 + 0.15 * t) for t in np.linspace(0, 1, 6)]
                s.tube([p + (0, 0, 1.4) for p in pts], np.linspace(2.1, 0.7, 6), "g_volt2", n=26)
        L = [on(y, 0.03) for y in np.linspace(30, span - 4, 16)]       # a hard bright leading edge
        s.tube(L, np.linspace(6, 1.8, 16), "g_edge", n=80)
    # head: broad and blunt, two scoops, jaw full of baleen that glows
    s.blob(f.p(62, 0, 2), (46, 44, 22), ("g_ray", "g_ray3", "g_ray2"), f, pw=2.4, rough=2)
    s.blob(f.p(92, 0, -9), (18, 32, 9), "g_volt2", f, pw=2.6)
    plate(s, f.p(90, 0, 6), f, (24, 38, 13), ("g_ray", "g_ray3", "g_ray"), "g_edge", pw=2.8)
    s.blob(f.p(64, 0, 17), (18, 26, 9), ("g_ray3", "g_ray3", "g_ray"), f, pw=2.6)
    for k in range(-5, 6):
        s.bar(f.p(107 - abs(k) * 1.4, k * 6, 0), f.p(110 - abs(k) * 1.4, k * 6.2, -17), 2.2, BONE, r2=1)
    s.blob(f.p(88, 0, -20), (22, 34, 6), "g_belly", f, pw=2.6)
    for sd in (-1, 1):
        s.tube([f.p(76, sd * 38, 0), f.p(112, sd * 50, -4), f.p(144, sd * 42, -12), f.p(156, sd * 26, -16)], [16, 13, 8, 2], ("g_ray", "g_ray3", "g_ray2"), rough=1)
        s.blob(f.p(82, sd * 40, 12), (12, 9, 9), "g_ray2", f)
        eye(s, f.p(92, sd * 41, 15), (8, 3.2, 5), "g_volt3", "#8fe0ff", 60, 1.2)
        s.blob(f.p(76, sd * 42, 23), (13, 8, 4), "g_ray3", Frame((0, 0, 0), yaw, -18), pw=2.8)
        s.tube([f.p(40, sd * 20, 20), f.p(12, sd * 26, 38), f.p(-22, sd * 30, 48)], [6, 4.5, 1.2], ("g_ray3", "st_haze", "g_ray3"))
    for k in range(8, -1, -1):                                      # a clean ridge of lapping plates, a low keel on it
        w = 21 - k * 1.5
        plate(s, f.p(44 - k * 15, 0, 19 - k * 1.4), Frame((0, 0, 0), yaw, 10), (13, w, 7), "g_ray3", "g_edge", pw=3)
    s.tube([f.p(56, 0, 24), f.p(20, 0, 27), f.p(-30, 0, 22), f.p(-84, 0, 12)], [2, 4, 4, 2], "g_edge", n=40)
    # tail: a long whip with a fork of live wire
    T = [f.p(-70, 0, 0), f.p(-130, 6, 8), f.p(-196, -10, 20), f.p(-262, 10, 36), f.p(-318, 40, 50)]
    s.tube(T, [15, 10, 7, 4.6, 2.6], ("g_ray", "g_ray3", "g_ray2"), n=50)
    P, Q = smooth(T, [15, 10, 7, 4.6, 2.6], 60)
    for i in range(4, 56, 5):
        s.blob(P[i], (2.4, Q[i] + 1.2, Q[i] + 1.2), "g_volt" if i % 10 == 4 else "g_edge", aim(P[i + 1] - P[i - 1]))
    for sd in (-1, 1):
        s.tube([P[56], P[56] + f.d(-22, sd * 16, 6), P[56] + f.d(-46, sd * 20, 14)], [4, 3, 0.9], "g_edge", n=12)
    return f


def scene_ray(up):
    nx, ny = 820, 1000
    s = Scene(nx, ny, 300)
    for a, b in (("rock1", "#6a6460"), ("rock2", "#56504e"), ("rock3", "#474244"), ("rock4", "#7d7672")):
        mat(a, b)
    n = noise2(nx, ny, 70, 33)
    H = 10 + np.floor(n * 3.4) * 9 + noise2(nx, ny, 26, 34) * 3        # stepped bare rock
    s.ground(H, ("rock2", "rock1", "rock2"), "rock3", sc=80)
    c, z = (400, 540), 176
    you = (500, 300) if up else (432, 432)
    clear = lambda x, y: math.hypot(x - you[0], y - you[1]) > 55  # noqa: E731
    scatter(s, ["vx_fl_c_chips", "vx_fl_c_dry", "vx_fl_lichen"], 80 if up else 70, 31, clear)
    scatter(s, ["vx_ter_boulder_0_ash", "vx_ter_boulder_1_ash", "vx_fl_dead", "vx_fl_shards"], 36 if up else 20, 38, clear)
    if up:
        f = ray(s, (c[0], c[1], z), -58)
        r = np.random.default_rng(8)
        # the strikes: from its hanging feelers to the ground
        for i, (x, y, gx, gy) in enumerate(((40, 60, 74, 78), (30, -64, 60, -92), (-20, 26, 10, 10), (-40, -100, -30, -128), (-46, 112, -40, 150), (70, 0, 128, -20))):
            a = f.p(x, y, -14)
            m = f.p(x - 6, y, -62)
            e = f.p(gx, gy, 0)
            e[2] = 0
            s.tube([a, a * 0.5 + m * 0.5 + r.normal(0, 5, 3), m], [4, 3, 2], ("g_ray3", "g_volt2", "g_ray"), n=14)
            s.blob(m, 4, "g_volt3")
            gd = np.array((e[0] + (m[0] - e[0]) * 0.2, e[1], 0))
            gd[2] = s.at(gd[0], gd[1])
            bolt(s, m, gd, 1.5 if i != 5 else 2.1, 50 + i, 2, light=i in (0, 1, 3, 5))
            crater(s, gd, 9, 15, 4, ("ter_scorch", "rock3", "ter_scorch"), i, 10)
            s.blob(gd, (9, 9, 2.5), "g_volt")
            debris(s, gd + (0, 0, 6), 16, 24, 30, ("rock3", "g_volt", "rock2"), 60 + i, (1.2, 3.2))
        s.you(you[0], you[1], 122, legs="walk0")
    else:
        before = s.g.copy()
        ray(s, (c[0] - 108, c[1] - 10, z), -58)
        s.shadow = s.g.copy()
        s.g = before
        s.lights = []
        s.you(you[0], you[1], 118)
        k = s.g > 0
        s.shadow[k] = s.g[k]
        for x, y in ((372, 470), (520, 392), (330, 380)):
            q = np.array((x, y, s.at(x, y) + 2.0))
            for i in range(3):
                bolt(s, q + (i * 5 - 5, 0, 2), q + (i * 14 - 14, 6 - i * 5, 12), 0.6, i + x, 1, False)
            s.light(q + (0, 0, 8), 60, "#7fd8ff", 1.6)
    return s, dict(view=(408, 625 if up else 445), sunc=(2.7, 2.55, 2.45) if not up else (1.15, 1.12, 1.25), amb=(0.3, 0.36, 0.5) if up else (0.16, 0.22, 0.36), fill=(0.3, 0.34, 0.44) if up else (0.12, 0.15, 0.22), haze=("#8a93a8", 0.14, 50))


# -------------------------------------------------------------- ice kraken

KRAK = ("k_skin", "k_skin3", "k_skin2")
ICE = ("i_ice", "i_ice3", "i_ice2")


def tentacle(s, pts, r0, r1, inward, seed=0, n=64):
    """An arm with its suckers turned towards inward (a point or a list)."""
    P, R = smooth(pts, np.linspace(r0, r1, len(pts)), n)
    for i in range(n - 1):
        s.bar(P[i], P[i + 1], R[i], KRAK, r2=R[i + 1], sc=6, rough=0.8)
    for i in range(1, n - 1, 1):
        d = P[i + 1] - P[i - 1]
        d = d / np.linalg.norm(d)
        w = np.asarray(inward(i / n) if callable(inward) else inward, float) - P[i]
        w = w - d * (w @ d)
        w = w / max(np.linalg.norm(w), 1e-6)
        sdv = np.cross(d, w)
        s.blob(P[i] + w * R[i] * 0.42, (R[i] * 0.5, R[i] * 0.7, R[i] * 0.72), ("k_pale2", "k_pale", "k_pale2"), aim(d, w), mode=0)
        if i % 2 == 0 and R[i] > 2.4:
            for sd in (-1, 1):
                q = P[i] + w * R[i] * 0.98 + sdv * sd * R[i] * 0.42
                s.blob(q, (R[i] * 0.34, R[i] * 0.34, R[i] * 0.2), "k_pale", np.column_stack([d, sdv, w]))
                s.blob(q + w * R[i] * 0.16, R[i] * 0.14, "k_skin2")
        if i % 5 == seed % 5 and R[i] > 3:                          # lights down its back
            s.blob(P[i] - w * R[i] * 0.95, R[i] * 0.24, "k_glow")
    return P, R


def under_ice(s, shapes, z, seed=4):
    """What swims below, showing dark through the ice: shapes are capsules
    [(x0, y0, x1, y1, r0, r1)]."""
    nx, ny = s.g.shape[:2]
    X, Y = np.mgrid[0:nx, 0:ny].astype(np.float32)
    D = np.full((nx, ny), 1e6, np.float32)
    for x0, y0, x1, y1, r0, r1 in shapes:
        vx, vy = x1 - x0, y1 - y0
        t = np.clip(((X - x0) * vx + (Y - y0) * vy) / max(vx * vx + vy * vy, 1e-6), 0, 1)
        D = np.minimum(D, np.hypot(X - x0 - t * vx, Y - y0 - t * vy) - (r0 + (r1 - r0) * t))
    D += (noise2(nx, ny, 9, seed) - 0.5) * 7 + (np.random.default_rng(1).random((nx, ny)) - 0.5) * 5
    ice = np.isin(s.g[:, :, z - 1], [M[q] for q in ICE])
    for lim, m in ((13, "i_deep"), (4, "i_deep2"), (-5, "i_deep3")):
        w = ice & (D < lim)
        s.g[:, :, z - 1][w] = M[m]
        s.g[:, :, z - 2][w] = M[m]


def crack(s, x, y, a, L, z, rng, w=1.6, depth=0):
    while L > 0:
        st = 7 + rng.random() * 12
        a += rng.normal(0, 0.32)
        x2, y2 = x + math.cos(a) * st, y + math.sin(a) * st
        s.bar((x, y, z - 0.5), (x2, y2, z - 0.5), w, "i_snow", mode=2)
        s.bar((x, y, z - 0.5), (x2, y2, z - 0.5), w * 0.4, "i_deep3", mode=2)
        if depth < 2 and rng.random() < 0.16:
            crack(s, x2, y2, a + rng.choice((-1, 1)) * (0.5 + rng.random() * 0.5), L * 0.5, z, rng, w * 0.75, depth + 1)
        x, y, L = x2, y2, L - st


def ice_hole(s, x, y, r, z, seed, n=13):
    """Black water, and the slabs it threw up round the edge."""
    nx, ny = s.g.shape[:2]
    X, Y = np.mgrid[0:nx, 0:ny]
    a = np.arctan2(Y - y, X - x)
    q = np.hypot(X - x, Y - y) / (r * (1 + 0.09 * np.sin(a * 5 + seed) + 0.07 * np.sin(a * 9 + seed * 2)))
    m = q < 1
    s.g[m, z - 9:] = 0
    w = noise2(nx, ny, 6, seed)
    for i, j in zip(*np.nonzero(m)):
        s.g[i, j, z - 10] = M["i_water"] if w[i, j] < 0.66 else M["i_deep3"]
    s.H[m] = z - 9
    rng = np.random.default_rng(seed)
    for k in range(n):
        b = k * math.tau / n + rng.random() * 0.3
        out = np.array((math.cos(b), math.sin(b), 0.0))
        p = np.array((x, y, z)) + out * r * (1.02 + rng.random() * 0.14)
        f = Frame((0, 0, 0), math.degrees(b), 24 + rng.random() * 34, rng.random() * 24 - 12)
        L = r * (0.22 + rng.random() * 0.2)
        wd = L * (0.7 + rng.random() * 0.5)
        s.blob(p + (0, 0, L * 0.42), (L, wd, 6.5), "i_ice2", f, pw=6)
        s.blob(p + (0, 0, L * 0.42) - f.R @ np.array((0, 0, 3.6)), (L * 0.98, wd * 0.98, 3.0), "i_deep", f, pw=6)
        s.blob(p + (0, 0, L * 0.42) + f.R @ np.array((0, 0, 4.6)), (L * 0.95, wd * 0.95, 3.4), "i_snow", f, pw=6)
    debris(s, (x, y, z), int(r * 0.7), r * 1.25, r * 0.7, ("i_ice3", "i_snow", "i_ice"), seed, (1.3, 4.4))


def scene_kraken(up):
    nx, ny = 780, 960
    s = Scene(nx, ny, 260)
    z = 26
    s.ground(np.full((nx, ny), z), ICE, "i_deep", sc=44, seed=9)
    X, Y = np.mgrid[0:nx, 0:ny]
    c = (380, 520)
    you = (470, 300) if up else (410, 440)
    snow = noise2(nx, ny, 58, 12) * 0.7 + noise2(nx, ny, 13, 15) * 0.3
    snow = snow + np.clip((np.hypot((X - 390) / 1.1, Y - 480) - 330) / 260, 0, 1)
    for lim, h in ((0.63, 1), (0.7, 2), (0.78, 4), (0.88, 7)):       # drifts
        m = snow > lim
        s.H[m] = z + h
        s.g[m, z - 1:z + h] = M["i_snow"]
    m = (snow > 0.63) & (noise2(nx, ny, 6, 3) > 0.6)
    ii, jj = np.nonzero(m)
    s.g[ii, jj, s.H[ii, jj].astype(int) - 1] = M["i_snow2"]
    rng = np.random.default_rng(7)
    for k in range(4):
        crack(s, rng.random() * nx, rng.random() * ny, rng.random() * 6, 160, z, rng, 1.2, 1)
    far = lambda x, y: math.hypot(x - 390, y - 470) > 335  # noqa: E731
    scatter(s, ["vx_fl_snowpine", "vx_fl_snowpine_v2", "vx_ter_boulder_0_snow", "vx_ter_boulder_1_snow"], 60, 41, far)
    scatter(s, ["vx_fl_c_frost", "vx_fl_c_frost_v2"], 70, 42, lambda x, y: snow[int(x), int(y)] > 0.7)
    if not up:
        b = (c[0] + 6, c[1] - 26)
        sh = [(b[0], b[1] + 40, b[0] + 30, b[1] + 150, 74, 40), (b[0], b[1] + 40, b[0], b[1] - 20, 74, 56)]
        for i, a0 in enumerate((-2.9, -2.45, -2.0, -1.55, -1.1, -0.65, -0.2)):
            x, y, a, r = b[0], b[1], a0, 25.0
            for k in range(9):
                a += 0.17 * math.sin(k * 0.9 + i * 1.7)
                x2, y2 = x + math.cos(a) * 36, y + math.sin(a) * 34
                sh.append((x, y, x2, y2, r, r * 0.86))
                x, y, r = x2, y2, r * 0.86
        under_ice(s, sh, z)
        for sd in (-1, 1):
            q = np.array((b[0] + sd * 40, b[1] + 6, z - 0.5))
            s.blob(q, (13, 9, 1.4), "k_glow", mode=2)
            s.blob(q, (4, 8, 1.6), "i_deep3", mode=2)
            s.light(q + (0, 0, 9), 70, "#3cf0d0", 1.3)
        for k in range(8):
            crack(s, you[0], you[1], k * math.tau / 8 + 0.3, 74, z, rng, 1.5)
        s.you(you[0], you[1], -70)
        return s, dict(view=(400, 480), sunc=(1.25, 1.22, 1.2), amb=(0.34, 0.42, 0.56), haze=("#dfeaf2", 0.1, 40))
    # up through the ice
    under_ice(s, [(c[0], c[1], c[0] + 10, c[1] + 40, 128, 120)] + [(c[0], c[1], x, y, 60, 20) for x, y in ((190, 420), (240, 300), (560, 400), (600, 560), (170, 600))], z)
    for k in range(16):
        a = k * math.tau / 16
        if k % 2 == 0:
            crack(s, c[0] + math.cos(a) * 110, c[1] + math.sin(a) * 96, a, 170, z, rng, 2.2, 1)
    ice_hole(s, c[0], c[1], 118, z, 3, 20)
    holes = [((196, 402), 36, 5), ((300, 300), 32, 6), ((590, 420), 36, 7), ((600, 610), 30, 8), ((160, 610), 32, 9)]
    for (x, y), r, sd in holes:
        for k in range(5):
            crack(s, x, y, k * math.tau / 5 + sd, r + 40, z, rng, 1.6, 1)
        ice_hole(s, x, y, r, z, sd, 11)
    # the head: a tall mantle leaning back, a brow, eyes like lamps, a beak
    f = Frame((c[0], c[1], z - 8), -72)
    s.tube([f.p(8, 0, 0), f.p(2, 0, 50), f.p(-28, 0, 104), f.p(-66, 0, 142), f.p(-98, 0, 158)], [62, 68, 58, 38, 8], KRAK, n=40, rough=3, sc=9)
    # the mantle armoured in old ice: a ridge of plates and spines down it
    P, R2 = smooth([f.p(8, 0, 0), f.p(2, 0, 50), f.p(-28, 0, 104), f.p(-66, 0, 142), f.p(-98, 0, 158)], [62, 68, 58, 38, 8], 60)
    for i in range(16, 58, 6):
        d = P[min(i + 1, 59)] - P[i - 1]
        A = aim(d, f.d(1, 0, 0.6))
        r = R2[i]
        plate(s, P[i] + A @ np.array((0, 0, r * 0.82)), A, (r * 0.34, r * 0.5, r * 0.3), ("k_skin3", "k_skin3", "k_skin"), "k_rim", pw=2.8, lip=2.5)
        for sd in (-1, 1):
            v = A @ np.array((0, sd * 0.86, 0.5))
            q = P[i] + v * r * 0.94
            s.tube([q, q + v * r * 0.3 + d / np.linalg.norm(d) * r * 0.16, q + v * r * 0.42 + d / np.linalg.norm(d) * r * 0.5], [r * 0.17, r * 0.12, 1], ("i_ice", "i_ice3", "i_ice2"), n=10)
    for sd in (-1, 1):                                              # broad fins either side of the crown
        for k in range(7):
            t = k / 6
            root = f.p(-34 - 52 * t, sd * (44 - 26 * t), 112 + 40 * t)
            tip = f.p(-26 - 66 * t, sd * (112 - 52 * t), 126 + 50 * t)
            s.bar(root, tip, 5.0 - t, "k_rim", r2=2)
            if k:
                for u in np.linspace(0, 1, 26):
                    a1, b1 = pr * (1 - u) + root * u, pt * (1 - u) + tip * u
                    s.bar(a1, a1 + (b1 - a1) * (0.93 - 0.16 * math.sin(math.pi * u)), 2.2, ("k_pale2", "k_pale2", "k_skin3"), sc=14, mode=1)
            pr, pt = root, tip
        # eyes deep under a horned brow, slit upright
        s.blob(f.p(44, sd * 36, 48), (26, 24, 22), KRAK, f)
        s.blob(f.p(66, sd * 46, 50), (17, 18, 16), "umbra_black", f)
        s.blob(f.p(70, sd * 48, 54), (15, 15, 14), "k_glow", f)
        s.light(f.p(76, sd * 50, 64), 100, "#3cf0d0", 1.4)
        s.blob(f.p(80, sd * 51, 62), (9, 3.4, 9), "umbra_black", f)
        s.tube([f.p(26, sd * 76, 62), f.p(44, sd * 58, 80), f.p(64, sd * 28, 72), f.p(78, sd * 12, 56)], [8, 10, 9, 3], ("k_skin3", "k_skin3", "k_skin"), n=24)
        s.tube([f.p(38, sd * 64, 66), f.p(48, sd * 92, 84), f.p(66, sd * 104, 112)], [11, 8, 1.4], ("i_ice", "i_ice3", "i_ice2"), n=20)
    n = noise2(nx, ny, 22, 77)[:, :, None] * 0.6 + noise2(ny, 260, 22, 78)[None] * 0.6                 # mottled, paler up the ridge
    sk = np.isin(s.g, [M[q] for q in KRAK])
    s.g[sk & (n > 0.74)] = M['k_skin3']
    for k in range(7):                                              # lights in two rows beside the ridge
        i = 14 + k * 5
        for sd in (-1, 1):
            A = aim(P[i + 1] - P[i - 1], f.d(1, 0, 0.6))
            s.blob(P[i] + A @ np.array((0, sd * 0.66, 0.72)) * R2[i], 4.4 - k * 0.3, "k_glow")
    s.blob(f.p(62, 0, 18), (22, 28, 23), GUM, f)
    s.tube([f.p(62, 0, 40), f.p(88, 0, 34), f.p(98, 0, 12)], [19, 15, 2], "k_beak")
    s.tube([f.p(62, 0, -2), f.p(86, 0, 0), f.p(92, 0, 12)], [17, 11, 2], "k_beak")
    s.tube([f.p(72, 0, 47), f.p(90, 0, 41), f.p(101, 0, 24)], [6, 5, 2], "g_bone2")
    # arms: each comes up through its own hole
    C = np.array((c[0], c[1], 60.0))
    Y0 = np.array((you[0], you[1], 40.0))
    tentacle(s, [(196, 402, 6), (186, 396, 70), (196, 392, 134), (240, 380, 168), (290, 362, 160), (300, 350, 122), (276, 350, 104)], 21, 3, C, 1)
    tentacle(s, [(300, 300, 6), (290, 286, 60), (312, 270, 108), (356, 262, 120), (398, 266, 96), (424, 276, 58), (438, 284, 34)], 19, 4, Y0, 2)          # reaching for you
    tentacle(s, [(590, 420, 6), (606, 410, 72), (600, 400, 142), (588, 376, 190), (556, 352, 200), (522, 336, 176), (524, 330, 146)], 22, 3, Y0 + (0, 0, 40), 3)     # over you, coming down
    tentacle(s, [(600, 610, 6), (620, 612, 64), (640, 610, 120), (626, 606, 164), (590, 600, 172), (574, 596, 146), (590, 594, 132)], 18, 3, C, 4)
    tentacle(s, [(160, 610, 6), (146, 612, 64), (120, 610, 112), (128, 606, 156), (166, 602, 166), (186, 600, 140), (172, 600, 122)], 18, 3, C, 5)
    for sd in (-1, 1):                                              # two hauling it out over the edge
        tentacle(s, [f.p(40, sd * 60, 8), f.p(92, sd * 86, 42), f.p(138, sd * 96, 30), f.p(168, sd * 78, 22), f.p(196, sd * 84, 22), f.p(214, sd * 104, 22)], 20, 4, lambda t: f.p(150, sd * 90, -90), 6)
    s.you(you[0], you[1], 78, legs="walk1")
    return s, dict(view=(396, 560), sunc=(1.3, 1.24, 1.2), amb=(0.34, 0.42, 0.58), haze=("#dfeaf2", 0.08, 40))


# ------------------------------------------------------------ the great worm


def scene_worm(up):
    """The sand worm grown old: the same animal, many times over."""
    nx, ny = 780, 960
    s = Scene(nx, ny, 330)
    X, Y = np.mgrid[0:nx, 0:ny].astype(float)
    c = np.array((330.0, 430.0))
    base = 26 + noise2(nx, ny, 120, 51) * 16 + noise2(nx, ny, 34, 52) * 4
    base = base + 1.15 * np.sin((X * 0.45 + Y + 34 * noise2(nx, ny, 80, 53)) * 0.27)              # wind ripples
    SH, RIM, UN = ("w_shell", "w_shell2", "w_shell"), "w_rim", ("fabric_oat2", "fabric_oat2", "w_under")
    if up:
        q = np.hypot((X - c[0] - 20) / 1.12, Y - c[1])
        a = np.arctan2(Y - c[1], X - c[0])
        pit = np.clip(1 - q / 262, 0, 1)
        base = base - 58 * pit ** 1.2 + 13 * np.exp(-((q - 262) / 26) ** 2)
        base = base + 4.2 * np.sin(a * 4 + q * 0.07) * np.clip(pit * 6, 0, 1)      # sand sliding round and in
        d = np.hypot(X - 620, Y - 650)
        base = base + 17 * np.exp(-((d - 62) / 22) ** 2)
    else:
        P, _ = smooth([(40, 330, 0), (190, 400, 0), (320, 520, 0), (470, 560, 0), (600, 470, 0)], 1, 70)      # its wake
        D = np.min([np.hypot(X - x, Y - y) - 0.0 * k for k, (x, y, _z) in enumerate(P)], axis=0)
        K = np.argmin([np.hypot(X - x, Y - y) for x, y, _z in P], axis=0) / 70.0
        base = base + (16 + 46 * K ** 1.6) * np.exp(-(D / (34 + 14 * K)) ** 2)
        base = base - 7 * np.exp(-((D - 78) / 18) ** 2)
    s.ground(base, ("ter_sand", "w_sand2", "ter_sand"), "ter_dirt", sc=70)
    you = (480, 226) if up else (372, 330)
    clear = lambda x, y: (np.hypot(x - 340, y - 430) > 300 if up else np.min(np.hypot(P[:, 0] - x, P[:, 1] - y)) > 95) and math.hypot(x - you[0], y - you[1]) > 60  # noqa: E731
    scatter(s, ["vx_fl_c_dry", "vx_fl_c_twigs", "vx_fl_c_dry_v2"], 60, 53, clear)
    scatter(s, ["vx_ter_boulder_0_sand", "vx_ter_boulder_1_sand", "vx_fl_cactus", "vx_fl_yucca"], 26, 58, clear)
    if not up:
        for k in range(14, 69, 3):                                  # only the tips of its back show
            q, d = P[k], P[min(k + 1, 69)] - P[k - 1]
            d = d / np.linalg.norm(d)
            z = s.at(q[0], q[1])
            b = 5 + 9 * (k / 69)
            s.tube([(q[0], q[1], z - 6), (q[0] - d[0] * b, q[1] - d[1] * b, z + b * 1.4), (q[0] - d[0] * b * 2.4, q[1] - d[1] * b * 2.4, z + b * 2.2)], [b * 0.62, b * 0.45, 1], "g_bone", n=9)
        q = P[-1]
        debris(s, (q[0], q[1], s.at(q[0], q[1])), 34, 52, 34, ("ter_sand", "w_sand2"), 4, (2, 6))
        s.you(you[0], you[1], 60)
        return s, dict(view=(380, 470), px=2, sunc=(1.7, 1.45, 1.1), haze=("#e2c79a", 0.14, 60))

    def body(pts, rs, n, seed):
        """Ringed in lapping shell, bone keels, pale underneath."""
        P, R = smooth(pts, rs, 200)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
        for i in range(199):
            s.bar(P[i], P[i + 1], R[i] * 0.93, UN, r2=R[i + 1] * 0.93, sc=14)
        for k in range(n):
            i = min(int(np.searchsorted(L, (k + 0.5) / n * L[-1])), 198)
            d = P[min(i + 2, 199)] - P[max(i - 2, 0)]
            d = d / np.linalg.norm(d)
            bk = np.array((-0.9, 0.28, 0.0)) if d[2] > 0.5 else np.array((-0.25 * d[0], 0.2, 1.0))      # which way its back faces
            A = aim(d, bk)
            r, w = R[i], L[-1] / n
            s.blob(P[i] - d * w * 0.1, (w * 0.62, r * 1.03, r * 1.03), "w_rim", A, pw=3.4, cut=(-9, 9, -9, 9, -0.5, 9))
            s.blob(P[i] + d * w * 0.1, (w * 0.5, r * 1.07, r * 1.07), SH, A, pw=3.6, sc=18, cut=(-9, 9, -9, 9, -0.46, 9))
            for a in (-1.15, -0.4, 0.4, 1.15):
                v = A @ np.array((0, math.sin(a), math.cos(a)))
                p = P[i] + v * r * 0.98
                s.tube([p, p + v * 11 - d * 7, p + v * 17 - d * 21], [6, 4.6, 1.2], "g_bone", n=7)
        return P, R
    # far back it dives in again; near you it stands up out of the pit
    body([(470, 650, 10), (494, 656, 76), (546, 658, 118), (600, 654, 88), (624, 650, 10)], [30, 33, 34, 32, 28], 9, 2)
    crater(s, np.array((472, 650, 0)), 40, 54, 11, ("ter_sand", "w_sand2", "ter_sand"), 7, 22)
    top = [(312, 470, -30), (296, 486, 50), (294, 488, 120), (318, 468, 186), (348, 424, 226), (376, 376, 232)]
    P, R = body(top, [56, 55, 52, 49, 46, 44], 15, 1)
    crater(s, np.array((304, 474, 0)), 66, 88, 17, ("ter_sand", "w_sand2", "ter_sand"), 3, 26)
    # the mouth: four jaws thrown wide round rings of teeth, facing you
    d = np.array((0.34, -0.86, 0.2))
    A = aim(d)
    p = P[-1]
    g = lambda x, y, z: p + A @ np.array((x, y, z), float)  # noqa: E731
    s.blob(g(0, 0, 0), (24, 50, 50), SH, A, pw=3, sc=18)
    s.blob(g(14, 0, 0), (13, 47, 47), "w_rim", A, pw=3.4)
    s.blob(g(22, 0, 0), (9, 42, 42), "g_gum", A, pw=3.4)
    s.blob(g(28, 0, 0), (8, 31, 31), "g_gum2", A, pw=3.4)
    s.blob(g(33, 0, 0), (8, 19, 19), "v_dark", A, pw=3.4)
    for n, q0, q1, r in ((22, 40, 27, 3.4), (15, 29, 17, 3.0)):
        for k in range(n):
            a = k * math.tau / n
            v = np.array((0, math.cos(a), math.sin(a)))
            s.bar(g(*(v * q0 + (29, 0, 0))), g(*(v * q1 + (42, 0, 0))), r, "g_bone", r2=0.8)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2 + 0.2
        v = np.array((0, math.cos(a), math.sin(a)))
        t0 = np.array((0, -math.sin(a), math.cos(a)))
        J = [g(*(v * 40 + (8, 0, 0))), g(*(v * 78 + (34, 0, 0))), g(*(v * 104 + (62, 0, 0))), g(*(v * 88 + (98, 0, 0)))]
        Q, S = smooth(J, [25, 21, 14, 2], 40)
        for i in range(39):
            s.bar(Q[i] + A @ (v * 5), Q[i + 1] + A @ (v * 5), S[i], SH, r2=S[i + 1], sc=18)
            s.bar(Q[i] - A @ (v * 3), Q[i + 1] - A @ (v * 3), S[i] * 0.86, "g_gum", r2=S[i + 1] * 0.86)
        s.tube(Q[28:] + A @ (v * 3), np.linspace(S[28] + 1.5, 1.5, 12), "g_bone", n=20)
        for i in (9, 15, 21, 27):
            for sd in (-1, 1):
                e = Q[i] + A @ (t0 * sd * S[i] * 0.72)
                s.bar(e, e + A @ (-v * 15 + (4, 0, 0)), 3.6, "g_bone", r2=0.9)
    debris(s, np.array((318, 440, 24.0)), 46, 130, 60, ("ter_sand", "w_sand2", "ter_dirt"), 9, (2, 7))
    s.you(you[0], you[1], 118, legs="walk0")
    return s, dict(view=(392, 545), sunc=(1.7, 1.45, 1.1), haze=("#e2c79a", 0.1, 60))


mat("w_shell", "#8a4529")
mat("w_shell2", "#7d3d25")
mat("w_rim", "#4d2a1e")
mat("w_under", "#a8946f")
mat("w_sand2", "#cdb486")


# ------------------------------------------------------------ volcano crab


def lava(s, mask, z, seed=2):
    """Molten rock with a broken crust: hot along the cracks."""
    nx, ny = s.g.shape[:2]
    a = noise2(nx, ny, 34, seed) + noise2(nx, ny, 12, seed + 1) * 0.5
    b = noise2(nx, ny, 30, seed + 2) + noise2(nx, ny, 10, seed + 3) * 0.5
    v = np.minimum(np.abs(a - 0.75), np.abs(b - 0.75)) + (np.random.default_rng(seed).random((nx, ny)) - 0.5) * 0.02
    T = np.full((nx, ny), M["l_crust2"], np.uint16)
    T[v < 0.17] = M["l_crust"]
    T[v < 0.085] = M["l_deep"]
    T[v < 0.045] = M["l_mid"]
    T[v < 0.016] = M["l_hot"]
    s.g[mask, z - 3:] = 0
    up = mask & (v >= 0.085)
    s.g[mask, z - 4] = T[mask]
    s.g[up, z - 3] = T[up]
    s.H[mask] = z - 3


def smoke(s, p, n, rise, spread, seed, m=("smoke", "smoke_dark", "soot"), lean=(0.5, 0.35)):
    rng = np.random.default_rng(seed)
    for k in range(n):
        t = k / n
        r = 7 + spread * t ** 0.8
        q = np.array(p) + (lean[0] * rise * t + rng.normal(0, 5 + 10 * t), lean[1] * rise * t + rng.normal(0, 4 + 8 * t), rise * t)
        s.blob(q, (r, r, r * 0.85), m, rough=r * 0.32, sc=7)
        if t < 0.35:
            s.blob(q - (0, 0, r * 0.7), r * 0.55, ("fire_deep", "fire_orange", "fire_red"), rough=2)


def basalt(s, c, R, hgt, cell, falls, seed, crater_r=22):
    """A cone built of standing basalt columns, stepped like organ pipes, with
    molten rock dropping from step to step down the given bearings."""
    nx, ny = s.g.shape[:2]
    x0, x1, y0, y1 = int(c[0] - R - 6), int(c[0] + R + 6), int(c[1] - R - 6), int(c[1] + R + 6)
    X, Y = np.mgrid[x0:x1, y0:y1] + 0.5
    pts = []
    for i in range(-20, 21):
        for j in range(-20, 21):
            pts.append((c[0] + (i + 0.5 * (j % 2)) * cell, c[1] + j * cell * 0.866))
    pts = np.array([q for q in pts if math.hypot(q[0] - c[0], q[1] - c[1]) < R])
    D = np.stack([(X - q[0]) ** 2 + (Y - q[1]) ** 2 for q in pts])
    k = np.argmin(D, axis=0)
    D2 = np.sqrt(np.partition(D, 1, axis=0)[:2])
    gap = (D2[1] - D2[0]) < 1.5
    rng = np.random.default_rng(seed)
    for n, q in enumerate(pts):
        dx, dy = q[0] - c[0], q[1] - c[1]
        r = math.hypot(dx, dy)
        h = hgt * max(0.06, 1 - r / R) ** 0.92 + rng.random() * 9
        a = math.atan2(dy, dx)
        hot = r > crater_r * 0.8 and any(abs(math.remainder(a - f - 0.25 * math.sin(r * 0.05), math.tau)) * r < cell * 0.62 for f in falls)
        if r < crater_r:
            h = hgt * 0.66
        m = (k == n) & (np.hypot(X - q[0], Y - q[1]) < cell * 0.86)
        z0 = int(c[2] - 24)
        z1 = int(c[2] + h - (5 if hot else 0))
        tone = ("v_shell", "v_shell3", "v_shell2")[n % 3]
        for mm, a1, b1, mt in ((m, z0, z1, "v_shell2"), (m & ~gap, z0, z1, tone), (m & ~gap, z1, z1 + 2, "v_rim" if not hot else "l_mid"), (m & gap, z0, z1 - 3, "v_dark")):
            if hot or r < crater_r:
                mt = {"v_dark": "l_deep"}.get(mt, "l_mid") if r >= crater_r else "l_hot"
            i, j = np.nonzero(mm)
            for z in range(a1, b1):
                s.g[i + x0, j + y0, z] = M[mt]
        if hot:                                                    # brighter down the middle of each fall
            i, j = np.nonzero(m & (np.hypot(X - q[0], Y - q[1]) < cell * 0.26))
            s.g[i + x0, j + y0, z0:z1 + 2] = M["l_hot"]
        if m.any() and not hot and r >= crater_r and r < crater_r + cell:
            i, j = np.nonzero(m & ~gap)
            s.g[i + x0, j + y0, z1 + 2:z1 + 9 + int(rng.random() * 9)] = M["v_shell3"]


SHL, CRM = ("v_shell", "v_shell3", "v_shell2"), ("v_red", "v_red3", "v_red2")


def crab_limb(s, a, b, r, up=(0, 0, 1), spikes=3, m=CRM):
    """One armoured length: a clean spindle with a dark plate along the top."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    L = np.linalg.norm(d)
    A = aim(d, up)
    c = (a + b) / 2
    s.blob(c, (L / 2 + r * 0.35, r, r * 1.12), m, A, pw=2.8, sc=20)
    s.blob(c + A @ np.array((0, 0, r * 0.34)), (L / 2 - 1, r * 0.86, r * 0.98), SHL, A, pw=2.8, sc=20, cut=(-9, 9, -9, 9, 0.12, 9))
    for k in range(spikes):
        q = c + A @ np.array((L * (-0.28 + 0.56 * k / max(1, spikes - 1)), 0, r * 1.15))
        s.bar(q, q + A @ np.array((r * 0.35, 0, r * 0.95)), r * 0.4, "v_shell3", r2=0.9)
    return A


def crab_claw(s, p, ang, k, gape, flip):
    """A claw seen flat on: ang turns it on the picture, flip which side the
    thumb is."""
    ax, uy, n = np.array((1.0, 0, 0)), np.array((0, 0.743, 0.669)), np.array((0, -0.669, 0.743))
    a = math.radians(ang)
    U = ax * math.cos(a) + uy * math.sin(a)
    V = (-ax * math.sin(a) + uy * math.cos(a)) * flip
    B = np.column_stack([U, V, n])
    g = lambda x, y, z=0.0: p + B @ (np.array((x, y, z), float) * k)  # noqa: E731
    s.blob(g(-4, 0), 19 * k, SHL)                                    # wrist, a glow in the joint
    s.blob(g(0, 0), np.array((4, 21, 20)) * k, "l_mid", B)
    s.blob(g(-9, 0), np.array((3, 20, 19)) * k, "v_shell3", B)
    s.blob(g(44, 0), np.array((47, 38, 24)) * k, CRM, B, pw=2.5, sc=22)
    # fixed finger
    F = [g(70, -16), g(104, -30), g(138, -26), g(162, -4)]
    s.tube(F, np.array((25, 20, 13, 2)) * k, CRM, n=34, sc=22)
    # thumb, hinged and thrown open
    c, sn = math.cos(gape), math.sin(gape)
    h = lambda x, y, z=0.0: g(72 + x * c - y * sn, 20 + x * sn + y * c, z)  # noqa: E731
    T = [h(0, 0), h(32, 9), h(64, 5), h(88, -14)]
    s.tube(T, np.array((19, 16, 10, 2)) * k, CRM, n=30, sc=22)
    for J, r, lo, side in ((F, (25, 20, 13, 2), 22, 1), (T, (19, 16, 10, 2), 19, -1)):      # ivory tips, saw teeth inside
        P, R = smooth(J, np.array(r) * k, 34)
        s.tube(P[lo + 3:], R[lo + 3:] + 0.8, "v_tip", n=26)
        for i in range(8, lo + 3, 4):
            d = P[i + 1] - P[i - 1]
            w = np.cross(n, d / np.linalg.norm(d)) * flip * side
            s.bar(P[i] + w * R[i] * 0.75, P[i] + w * (R[i] + 9 * k), 5 * k, "v_tip", r2=1)
        for i in range(4, lo + 2, 5):                               # and spikes out
            d = P[i + 1] - P[i - 1]
            w = -np.cross(n, d / np.linalg.norm(d)) * flip * side
            s.bar(P[i] + w * R[i] * 0.8, P[i] + w * (R[i] + 10 * k), 5 * k, "v_shell3", r2=1)
    # the dark shield over the palm, seams alight
    s.blob(g(38, 0, 7), np.array((39, 31, 20)) * k, "l_deep", B, pw=2.8)
    s.blob(g(38, 0, 8), np.array((36.5, 28.5, 21)) * k, SHL, B, pw=2.8, sc=22)
    for x in (22, 48):
        s.bar(g(x, -27, 26), g(x + 5, 27, 26), 1.8 * k, "l_mid", mode=2)
        s.bar(g(x, -27, 22), g(x + 5, 27, 22), 1.8 * k, "l_mid", mode=2)
    s.blob(g(72, 19, 12), np.array((11, 11, 13)) * k, "v_shell3", B, pw=2.4)
    s.blob(g(72, 19, 22), np.array((4.5, 4.5, 4)) * k, "l_deep", B)


def scene_crab(up):
    nx, ny = 800, 960
    s = Scene(nx, ny, 330)
    z = 22
    X, Y = np.mgrid[0:nx, 0:ny]
    edge = 300 + 40 * (noise2(nx, ny, 60, 71) - 0.5) + 22 * np.sin(X / 70.0)
    land = (Y < edge) | (Y > 850 + 40 * noise2(nx, ny, 50, 73))
    H = np.where(land, z + 5 + noise2(nx, ny, 50, 76) * 12 + noise2(nx, ny, 12, 77) * 2, z)
    s.ground(H, ("ter_basalt", "a_ash", "ter_basalt"), "ter_scorch", sc=60)
    # a dark crust in big plates, the melt only in the cracks between
    rng = np.random.default_rng(12)
    pts = rng.random((150, 2)) * (nx, ny)
    wob = noise2(nx, ny, 26, 81) * 26, noise2(nx, ny, 26, 82) * 26
    D = np.stack([np.hypot(X + wob[0] - a, Y + wob[1] - b).astype(np.float32) for a, b in pts])
    P2 = np.partition(D, 1, axis=0)[:2]
    e = P2[1] - P2[0] + (noise2(nx, ny, 9, 83) - 0.5) * 5
    near = np.clip(1 - np.hypot((X - 392) / 200.0, (Y - 500) / 170.0), 0, 1) * 5
    T = np.full((nx, ny), M["l_crust2"], np.uint16)
    T[e < 15] = M["l_crust"]
    T[e < 7.5 + near] = M["l_deep"]
    T[e < 4 + near * 0.6] = M["l_mid"]
    T[e < 1.6 + near * 0.3] = M["l_hot"]
    mask = ~land
    s.g[mask, z - 3:] = 0
    crust = mask & (e >= 7.5 + near)
    s.g[mask, z - 4] = T[mask]
    for q in (3, 2):
        s.g[crust, z - q] = T[crust]
    s.H[mask] = z - 3
    c = (392, 520)
    you = (450, 226) if up else (430, 250)
    clear = lambda x, y: land[int(x), int(y)] and math.hypot(x - you[0], y - you[1]) > 60  # noqa: E731
    scatter(s, ["vx_fl_c_cinder", "vx_fl_c_cinder_v2"], 90, 78, clear)
    scatter(s, ["vx_ter_boulder_0_ash", "vx_ter_boulder_1_ash", "vx_fl_dead"], 26, 79, clear)
    yaw = -90
    lift = 74 if up else -30
    f = Frame((c[0], c[1], z), yaw, 9 if up else 0)
    if up:
        for i, (x, y, kx, ky, fx, fy) in enumerate(((34, 88, 62, 168, 88, 214), (-8, 96, -4, 184, -2, 240), (-50, 86, -74, 164, -104, 214))):      # three a side, fanned
            for sd in (-1, 1):
                a, k1, e1 = f.p(x, sd * y, lift - 4), f.p(kx, sd * ky, lift + 54), f.p(fx, sd * fy, 0)
                e1[2] = z - 8
                s.blob(a + (k1 - a) * 0.12, 17, "l_mid")
                crab_limb(s, a + (k1 - a) * 0.12, k1, 17)
                s.blob(k1, 14, CRM)
                s.blob(k1, (15.5, 5, 15.5), "l_mid", aim(e1 - k1 + (0, 0, 60)))
                s.blob(k1 + (0, 0, 7), (17, 17, 10), SHL, pw=2.6)
                s.bar(k1 + (0, 0, 14), k1 + (sd * 8, 0, 34), 6, "v_shell3", r2=1)
                m = k1 * 0.62 + e1 * 0.38 + np.array((0, 0, 10.0))
                crab_limb(s, k1 + (m - k1) * 0.1, m, 14, up=(e1 - c + (0,) if False else np.array((sd * 1.0, 0, 0.6))), spikes=2)
                s.tube([m, m * 0.5 + e1 * 0.5 + (sd * 3, 0, 4), e1], [12, 8, 2.4], CRM, n=16, sc=20)
                s.tube([m * 0.3 + e1 * 0.7 + (sd * 1, 0, 2), e1], [5.6, 2.6], "v_dark", n=8)
                s.blob((e1[0], e1[1], z - 3), (15, 12, 1.6), "l_mid")
                s.blob((e1[0], e1[1], z - 3), (10, 8, 2), "l_hot")
                s.light((e1[0], e1[1], z + 14), 60, "#ff7a1c", 0.8)
    # the shell: one broad smooth shield, seams alight, a crown of spikes
    R = np.array((92.0, 124, 40))
    if up:
        s.blob(f.p(0, 0, lift - 6), R * (0.94, 0.94, 0.7), CRM, f, pw=2.5, sc=20)
    s.blob(f.p(0, 0, lift), R, SHL, f, pw=2.5, sc=26, cut=(-9, 9, -9, 9, 0.0, 9))
    s.blob(f.p(0, 0, lift), R * (1.03, 1.025, 0.12), "v_rim", f, pw=2.5)
    zs = lambda x, y: R[2] * max(0.0, 1 - abs(x / R[0]) ** 2.5 - abs(y / R[1]) ** 2.5) ** 0.4  # noqa: E731
    for k in range(14):
        a = (k + 0.5) * math.tau / 14
        q = [f.p(R[0] * u * math.cos(a), R[1] * u * math.sin(a), lift + zs(R[0] * u * math.cos(a), R[1] * u * math.sin(a))) for u in np.linspace(0.5, 0.97, 12)]
        for a1, b1 in zip(q, q[1:]):
            s.bar(a1, b1, 2.3, "l_mid", mode=2)
    for k in range(22):
        a = (k + 0.5) * math.tau / 22
        ca, sa = math.cos(a), math.sin(a)
        big = 1.35 if ca > 0.55 else 1.0
        p = f.p(R[0] * 0.98 * ca, R[1] * 0.98 * sa, lift + 2)
        v = f.d(ca, sa, 0.18)
        s.bar(p, p + v * 21 * big, 7.6, "v_shell3", r2=1)
        s.bar(p + v * 12 * big, p + v * 21 * big, 3.9, "v_tip", r2=1)
    b = f.p(-10, 0, lift + 26)
    basalt(s, b, 86, 150, 15.5, (-1.95, -1.15, -2.75, -0.3), 5)
    top = b + (0, 0, 122)
    s.light(top + (0, -8, 26), 130, "#ff8a2a", 1.8)
    if not up:
        smoke(s, top + (0, 0, 4), 12, 80, 11, 6, ("a_smoke", "a_smoke2", "a_smoke"))
        for sd in (-1, 1):                                          # two slits just clear of the melt
            q = f.p(112, sd * 24, 0)
            s.tube([q - (0, 0, 8), q + (0, 0, 10)], [9, 9], SHL, n=8)
            s.blob(q + (0, 0, 14), (11, 10, 9), SHL)
            A = Frame((0, 0, 0), 0, 0, 0)
            s.blob(q + (sd * -1, -9, 16), (6, 3, 2.6), "l_hot", A)
            s.light(q + (0, -16, 18), 40, "#ffcf4a", 1.0)
        for x, y in ((250, 420), (540, 430), (380, 360), (620, 560), (170, 560)):
            s.light((x, y, z + 24), 140, "#ff7a1c", 0.6)
        s.you(you[0], you[1], 96)
        return s, dict(view=(400, 462), sunc=(1.5, 1.3, 1.2), amb=(0.34, 0.34, 0.44), fill=(0.34, 0.31, 0.34), haze=("#5a3a34", 0.08, 60), bloom=0.35)
    smoke(s, top + (0, 0, 14), 20, 78, 24, 6, ("a_smoke", "a_smoke2", "a_smoke"), lean=(0.75, 1.0))
    # face: under the lip of the shell, a furnace behind plated jaws
    s.blob(f.p(84, 0, lift - 10), (24, 44, 22), CRM, f, pw=2.6, sc=20)
    s.blob(f.p(104, 0, lift - 14), (8, 24, 13), "l_hot", f, pw=2.6)
    s.light(f.p(126, 0, lift - 14), 80, "#ff7a1c", 1.6)
    for sd in (-1, 1):
        s.tube([f.p(98, sd * 27, lift - 2), f.p(114, sd * 22, lift - 14), f.p(114, sd * 9, lift - 34)], [11, 10, 3], SHL, n=14, sc=20)
        s.tube([f.p(94, sd * 40, lift - 4), f.p(112, sd * 37, lift - 20), f.p(110, sd * 23, lift - 42)], [11, 9, 2.4], CRM, n=14, sc=20)
        # eyes: slits under horned hoods, tilted in, angry
        s.blob(f.p(100, sd * 27, lift + 15), (15, 17, 12), SHL, f, pw=2.6)
        A = np.column_stack([(1, 0, 0), (0, 0.743, 0.669), (0, -0.669, 0.743)])
        w = math.radians(-24 * -sd)
        A = A @ np.array(((math.cos(w), -math.sin(w), 0), (math.sin(w), math.cos(w), 0), (0, 0, 1)))
        e0 = f.p(112, sd * 27, lift + 17)
        s.blob(e0, (14, 7.5, 5), "v_dark", A)
        s.blob(e0 + A @ np.array((0, 0, 3)), (10.5, 3.7, 4), "l_hot", A)
        s.light(e0 + (0, -14, 8), 46, "#ffcf4a", 1.1)
        s.tube([f.p(104, sd * 18, lift + 25), f.p(112, sd * 38, lift + 34), f.p(110, sd * 54, lift + 50)], [8, 7, 1.2], SHL, n=12)
        s.bar(f.p(111, sd * 48, lift + 44), f.p(110, sd * 54, lift + 50), 3.6, "v_tip", r2=1)
    # arms: the left claw high and open, the right one coming down on you
    for hip, el, w, ang, k, gp, fl in ((f.p(62, -84, lift), np.array((214.0, 418, 104)), np.array((206.0, 384, 150)), 100, 1.12, 0.6, -1),
                                       (f.p(62, 84, lift), np.array((560.0, 424, 148)), np.array((584.0, 392, 160)), -108, 1.22, 0.66, -1)):
        s.blob(hip, 19, "l_mid")
        crab_limb(s, hip + (el - hip) * 0.08, el, 20)
        s.blob(el, 17, SHL)
        s.blob(el, (5, 19, 19), "l_mid", aim(w - hip))
        crab_limb(s, el + (w - el) * 0.05, w, 18, spikes=2)
        crab_claw(s, w, ang, k, gp, fl)
    # bombs: few, clean, each with its tail; one just landed
    for x, y, h, dx, dy in ((292, 330, 128, -0.35, -0.45), (640, 560, 214, 0.7, 0.1), (150, 640, 200, -0.75, 0.3)):
        p = np.array((x, y, h), float)
        for k in range(8, 0, -1):
            q = p - np.array((dx, dy, -1.0)) * k * 8
            s.blob(q, 10.5 - k * 1.1, ("fire_yellow", "fire_yellow", "fire_orange", "fire_orange", "fire_deep", "fire_deep", "fire_red", "fire_red", "fire_red")[k], mode=1)
        s.blob(p, 11, "v_shell2", pw=2.6)
        s.blob(p + (0, -3, 3), 9, "l_mid", pw=2.6)
        s.light(p, 80, "#ff8a2a", 1.0)
    g0 = np.array((300.0, 214, s.at(300, 214)))
    crater(s, g0, 17, 24, 7, ("ter_scorch", "ter_basalt", "ter_scorch"), 3, 14)
    s.blob(g0, (18, 15, 3.4), "l_mid")
    s.blob(g0, (11, 9, 4), "l_hot")
    debris(s, g0 + (0, 0, 8), 14, 26, 40, ("l_mid", "ter_scorch"), 8, (1.8, 4))
    s.light(g0 + (0, 0, 20), 80, "#ff7a1c", 1.6)
    for x, y in ((250, 400), (420, 356), (640, 580), (150, 600)):
        s.light((x, y, z + 24), 140, "#ff7a1c", 0.6)
    s.you(you[0], you[1], 66, legs="walk1")
    return s, dict(view=(392, 545), sunc=(1.6, 1.4, 1.3), amb=(0.36, 0.36, 0.46), fill=(0.38, 0.34, 0.37), haze=("#5a3a34", 0.06, 60), bloom=0.35)


mat("a_smoke", "#6a6468")
mat("a_smoke2", "#7c767a")
mat("a_ash", "#565453")


SCENES = {"hillback": scene_hillback, "stilt": scene_stilt, "ray": scene_ray, "kraken": scene_kraken, "worm": scene_worm, "crab": scene_crab}

if __name__ == "__main__":
    out = sys.argv[1]
    names = [a for a in sys.argv[2:] if not a.startswith("--")] or list(SCENES)
    draft = "--draft" in sys.argv
    for n in names:
        for up in (True, False):
            if ("--up" in sys.argv and not up) or ("--hidden" in sys.argv and up):
                continue
            s, kw = SCENES[n](up)
            size = (1680, 1380) if up else (1000, 620)
            px = kw.pop("px", 3 if up else 2)
            if draft:
                size, px = (size[0] // 3 * 2, size[1] // 3 * 2) if px == 3 else size, 2
            s.render(os.path.join(out, "%s_%s.png" % (n, "up" if up else "hidden")), px=px, size=size, **kw)
            print(n, up, s.g.shape, flush=True)
