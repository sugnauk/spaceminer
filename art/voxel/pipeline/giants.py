"""Designs for the giant beasts (not in the game yet): one for each kind of
country, each hidden in the land and then up and fighting, with you beside it.

    python3 art/voxel/pipeline/giants.py out_dir [names...] [--hidden|--up] [--draft]

| Beast | Country | What it does |
|---|---|---|
| hillback | plains, savanna | the hill you are standing by gets up |
| stilt | forest, jungle | some of the trunks are its legs |
| ray | high rock, ash | never lands; drags lightning under it |
| kraken | frozen lakes | hunts under the ice, arms come up round you |
| coil | badlands, desert | a ring of its own body shuts you in; splits when cut |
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
mat("g_hide", "#6a6050")
mat("g_hide2", "#544b40")
mat("g_hide3", "#857a67")
mat("g_acid", "#b4ff2e", 1.4)
mat("g_stone", "#7d7b74")
mat("g_stone2", "#64625d")
mat("g_stone3", "#96948b")
mat("g_bone", "#d8cba8")
mat("g_bone2", "#b8a884")
mat("g_gum", "#a8323a")
mat("g_gum2", "#7c1f2c")
mat("g_eye", "#ffb22e", 1.5)
mat("g_bark", "#4b3a2b")
mat("g_bark2", "#382a20")
mat("g_bark3", "#66523c")
mat("g_lich", "#a9b78a")
mat("g_ray", "#27364f")
mat("g_ray2", "#1c2639")
mat("g_ray3", "#364b6b")
mat("g_volt", "#7fe3ff", 1.5)
mat("g_volt2", "#2f9fe0", 1.1)
mat("g_volt3", "#e9fbff", 1.8)
mat("g_belly", "#b9c4cf")
mat("k_skin", "#4a2f78")
mat("k_skin2", "#352158")
mat("k_skin3", "#67459c")
mat("k_pale", "#d9a9c9")
mat("k_pale2", "#b57fae")
mat("k_glow", "#3cf0d0", 1.4)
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
mat("v_shell", "#3a2f30")
mat("v_shell2", "#292122")
mat("v_shell3", "#55423f")
mat("v_red", "#8f2f22")
mat("v_red2", "#6d2019")
mat("v_red3", "#b34a2c")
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


def hillback(s, o, yaw, up):
    """A thing like a tortoise with a hill grown on it."""
    lift = 92 if up else -6
    f = Frame(o, yaw, 7 if up else 0, 0)
    c = f.p(0, 0, lift)
    R = np.array((158, 120, 80.0))
    if up:
        # belly and the soft skirt of hide the legs come out of
        s.blob(f.p(0, 0, lift + 6), (140, 100, 34), HIDE, f, rough=4)
        s.blob(f.p(4, 0, lift - 6), (112, 76, 30), ("g_bone2", "g_hide3", "g_hide"), f, pw=2.6, rough=2)
        # legs: front right lifted over you
        for x, sd, raised in ((92, 1, 0), (84, -1, 1), (-88, 1, 0), (-84, -1, 0), (4, 1, 0), (0, -1, 0)):
            hip = f.p(x, sd * 78, lift + 4)
            if raised:
                kn, ft = f.p(x + 58, sd * 112, lift + 26), f.p(x + 104, sd * 112, lift - 22)
            else:
                kn, ft = f.p(x + 8, sd * 106, lift - 30), f.p(x + 4, sd * 110, 0)
                ft[2] = s.at(ft[0], ft[1]) + 6
            s.tube([hip, kn, ft], [36, 29, 25], HIDE, rough=3)
            d = ft - kn
            d = d / np.linalg.norm(d)
            for t in (-0.25, -0.02, 0.2, 0.42, 0.64, 0.84):                       # folds and scutes down the shin
                q = kn + (ft - kn) * t
                for a in range(5):
                    aa = math.radians(yaw) + (a - 2) * 0.55 + (0 if not raised else 0.1)
                    v = np.array((math.cos(aa), math.sin(aa), 0))
                    s.blob(q + v * (27 - 3 * t), (7, 10, 9), STONE, aim(v), pw=3.2, rough=1.5)
            s.blob(ft + (0, 0, 2), (32, 32, 13), HIDE, rough=2)
            for a in range(5):                                      # nails
                aa = math.radians(yaw) + (a - 2) * 0.5
                v = np.array((math.cos(aa), math.sin(aa), 0))
                s.blob(ft + v * 30 + (0, 0, -3), (9, 7, 9), BONE, aim(v), pw=2.6)
            if raised:
                debris(s, ft - (0, 0, 18), 26, 26, -30, ("ter_dirt", "ter_dirt2", "ter_grass1"), 4, (1.5, 5))
            else:
                crater(s, ft, 34, 44, 8, SOIL, int(x) % 9, 16)
        # tail
        s.tube([f.p(-140, 0, lift), f.p(-184, 10, lift - 26), f.p(-214, 26, lift - 40)], [24, 16, 13], HIDE, rough=2)
        s.blob(f.p(-222, 30, lift - 42), (24, 20, 18), STONE, f, pw=3, rough=4)
    # the shell: stone at the rim, turf over the top
    s.blob(c, R, STONE, f, pw=2.25, rough=5, sc=10, cut=(-9, 9, -9, 9, -0.12, 9))
    n = 15
    for i in range(n):                                              # rim plates like a broken cliff
        a = i * math.tau / n
        ca, sa = math.cos(a), math.sin(a)
        p = f.p(R[0] * 0.97 * ca, R[1] * 0.97 * sa, lift + 6)
        out = f.d(ca, sa, -0.28)
        s.blob(p, (26, 27, 15), STONE, aim(out), pw=4, rough=3, sc=9)
        s.blob(p + out * 14 + (0, 0, -8), (13, 17, 9), ("g_stone2", "g_stone", "g_stone2"), aim(out), pw=4, rough=2)
    # great bosses of rock breaking through the turf along the spine
    s.blob(c + (0, 0, 7), R * (0.965, 0.955, 1.0), GRASS, f, pw=2.2, rough=6, sc=16, cut=(-9, 9, -9, 9, 0.24, 9))
    for x, y, b in ((96, 0, 24), (46, 6, 30), (-12, -4, 34), (-66, 4, 28), (-112, 0, 21), (20, 62, 20), (-40, 66, 22), (26, -62, 20), (-46, -62, 23), (78, 46, 15), (74, -48, 16)):
        z = lift + R[2] * math.sqrt(max(0.05, 1 - (x / R[0]) ** 2 - (y / R[1]) ** 2))
        p = f.p(x, y, z)
        s.blob(p, (b, b * 0.8, b * 0.62), STONE, Frame((0, 0, 0), yaw + x, 20), pw=3.4, rough=4, sc=8)
        s.blob(p + (0, 0, b * 0.36), (b * 0.75, b * 0.6, b * 0.3), GRASS, rough=3)
    if up:                                                          # turf and roots tearing off
        r = np.random.default_rng(3)
        for i in range(70):
            a = r.random() * math.tau
            p = f.p(R[0] * 1.0 * math.cos(a), R[1] * 1.0 * math.sin(a), lift - 4)
            L = 14 + r.random() * 34
            q = p + (r.random() * 8 - 4, r.random() * 8 - 4, -L)
            s.bar(p, q, 2.6, ("bark", "ter_dirt2", "bark2"), r2=0.8, rough=0.8)
            if i % 2 == 0:
                s.blob(q - (0, 0, 4 + r.random() * 34), 2 + r.random() * 4, SOIL, rough=1.4)
    # trees that grew on it
    for nm, x, y, k in (("vx_ter_tree_0", -30, 34, 1.0), ("vx_ter_tree_0_v3", 34, 30, 0.8), ("vx_ter_tree_1", -80, 28, 0.9), ("vx_ter_tree_0_v3", -92, -28, 0.8), ("vx_ter_bush", 10, -40, 1), ("vx_ter_bush", 62, 20, 1), ("vx_ter_bush_v2", -20, -52, 1)):
        p = f.p(x, y, 0)
        s.stamp(nm, p[0], p[1], top_of(s, p[0], p[1]) - 6, yaw=x * 3, k=k)
    # neck and head
    if up:
        neck = [f.p(120, 0, lift + 4), f.p(162, -4, lift + 16), f.p(200, -14, lift + 6)]
        s.tube(neck, [50, 40, 34], HIDE, rough=3)
        for t in range(7):
            q = f.p(134 + t * 11, -2 - t * 1.6, lift + 42 - t * 1.4)
            s.blob(q, (9, 21 - t, 7), STONE, aim(f.d(1, 0, -0.1)), pw=3.2, rough=1.5)
        h = Frame(f.p(218, -4, lift + 20), yaw - 6, 24, k=1.22)
        gape = 40
    else:
        h = Frame(f.p(172, -8, 12), yaw - 6, -4, k=1.1)
        gape = 1
    hk = h.k
    s.blob(h.p(4, 0, 4), np.array((46, 38, 32)) * hk, HIDE, h, pw=2.4, rough=2.5)
    s.blob(h.p(38, 0, 0), np.array((36, 27, 20)) * hk, HIDE, h, pw=2.6, rough=2)
    # lower jaw
    j = Frame(h.p(10, 0, -14), yaw - 8, (24 if up else -4) - gape, k=h.k)
    s.blob(j.p(28, 0, -6), np.array((42, 25, 9)) * hk, HIDE, j, pw=2.8, rough=1.5)
    if up:
        s.blob(j.p(28, 0, 2), np.array((36, 19, 4)) * hk, GUM, j, pw=2.6)
        s.blob(h.p(34, 0, -15), np.array((32, 21, 5)) * hk, GUM, h, pw=2.6)
        s.blob(j.p(26, 0, 6), np.array((24, 10, 5)) * hk, ("g_gum", "k_pale2", "g_gum"), j)
        for k in range(6):
            for sd in (-1, 1):
                s.bar(j.p(14 + k * 9, sd * (23 - k * 1.6), 2), j.p(15 + k * 9, sd * (23 - k * 1.6), 11), 3.2, BONE, r2=1)
        for k in range(26):                                         # moss beard
            x, y = 2 + (k % 9) * 6.4, ((k * 7) % 5 - 2) * 8
            s.bar(j.p(x, y, -10), j.p(x - 4, y, -22 - (k * 5) % 13), 2.7, ("ter_moss", "leaf3", "leaf1"), r2=0.8)
    # the beak and the ram of stone over it
    s.tube([h.p(50, 0, 14), h.p(76, 0, 8), h.p(84, 0, -14)], [17, 13, 3], BONE, rough=1)
    s.blob(h.p(14, 0, 28), np.array((42, 27, 12)) * hk, STONE, Frame((0, 0, 0), yaw - 10, 14 if up else -8), pw=3.6, rough=3)
    s.blob(h.p(44, 0, 20), np.array((18, 24, 9)) * hk, STONE, h, pw=3.4, rough=2)
    s.blob(h.p(0, 0, 40), np.array((28, 24, 5)) * hk, GRASS, h, rough=2)
    for sd in (-1, 1):
        s.tube([h.p(-4, sd * 32, 26), h.p(-14, sd * 58, 30), h.p(10, sd * 74, 22), h.p(38, sd * 70, 18)], [14, 12, 8, 2], STONE, rough=1.5)
        s.blob(h.p(34, sd * 25, 9), np.array((11, 7, 9)) * hk, "g_bark2", h)
        eye(s, h.p(39, sd * 27, 9), 5.4 if up else 4.4)
        s.blob(h.p(34, sd * 28, 18), np.array((17, 9, 5)) * hk, STONE, h, pw=3)
        for k in range(5):
            s.bar(h.p(50 + k * 6, sd * (20 - k * 2.2), -10), h.p(51 + k * 6, sd * (21 - k * 2.2), -20), 3, BONE, r2=1)
    if not up:                                                      # one eye open, on the side you are not looking at
        q = h.p(40, -22, 0)
        q[2] = top_of(s, q[0], q[1])
        s.blob(q, (15, 11, 6), "g_bark2", h)
        eye(s, q + (1, -2, 3), (9, 6, 5), reach=50, k=1.4)
        s.blob(q + (1.5, -5, 6), (2.4, 3.4, 4), "umbra_black")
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
    scatter(s, ["vx_fl_c_tuft", "vx_fl_c_petals", "vx_fl_c_clover", "vx_fl_c_tuft_v2", "vx_ter_grass", "vx_fl_tallgrass"], 420, 1, lambda x, y: math.hypot(x - 330, y - 440) > (195 if up else 150) and math.hypot(x - 452, y - 196) > 52)
    scatter(s, ["vx_ter_bush", "vx_ter_boulder_0", "vx_ter_boulder_1", "vx_ter_tree_0", "vx_fl_birch"], 42, 6, clear)
    hillback(s, (322, 452, 12), -48, up)
    if up:
        s.you(452, 196, 112, legs="walk0")
    else:
        s.you(516, 236, 160)
    return s, dict(view=(385, 470 if up else 400), sunc=(1.6, 1.42, 1.12), haze=("#c9d6c0", 0.16, 60))


# -------------------------------------------------------------- stiltwalker


def stilt_leg(s, pts, r, seed, claw=True):
    """A leg that passes for a trunk: bark, moss, brackets, a root foot."""
    P, R = s.tube(pts, r, BARK, n=26, rough=2.2, sc=4)
    rng = np.random.default_rng(seed)
    for k in range(2, len(P) - 1):
        d = P[k] - P[k - 1]
        d = d / np.linalg.norm(d)
        a = rng.random() * math.tau
        v = np.array((math.cos(a), math.sin(a), 0.5))
        v = v - d * (v @ d)
        v = v / max(np.linalg.norm(v), 1e-6)
        u = rng.random()
        q = P[k] + v * R[k]
        if u < 0.42:                                               # moss on the upper side
            s.blob(P[k] + (0, 0, R[k] * 0.75), (R[k] * 0.9, R[k] * 0.8, R[k] * 0.45), ("leaf2", "ter_moss", "leaf1"), aim(d), rough=2)
        elif u < 0.62:                                             # shelves of fungus
            s.blob(q, (6, 7, 2.2), ("g_lich", "fabric_oat", "g_lich"), pw=2.4)
        elif u < 0.85:                                             # hanging strands
            L = 10 + rng.random() * 26
            s.bar(q, q - (0, 0, L), 1.3, ("leaf1", "leaf3", "leaf2"), r2=0.7)
        elif u < 0.93:
            s.bar(q, q + v * 9 + d * 3, 2.6, BARK, r2=0.8)
    for k in (8, 17):                                              # the joints, ringed and pale
        d = P[k + 1] - P[k]
        s.blob(P[k], (R[k] * 0.9, R[k] * 1.35, R[k] * 1.35), ("g_bark3", "g_lich", "g_bark"), aim(d), rough=1.6)
    if claw:
        f = P[-1]
        for k in range(6):
            a = k * math.tau / 6 + seed
            v = np.array((math.cos(a), math.sin(a), 0))
            s.tube([f + (0, 0, 14), f + v * 14 + (0, 0, 6), f + v * (25 + 5 * (k % 2)) + (0, 0, -3)], [6, 4.6, 1.6], BARK, n=8, rough=1)
    return P, R


def stilt(s, o, yaw, up):
    Z = 176 if up else 208
    f = Frame(o, yaw, -6 if up else 0)
    if up:
        # where each foot stands (own x, y) and how the knee rides above
        feet = [(200, 74), (112, -140), (58, 176), (44, -168), (-66, 176), (-84, -160), (-168, 92), (-176, -70)]
        for i, (x, y) in enumerate(feet):
            hip = f.p(34 - i // 2 * 22, (22 if y > 0 else -22), Z)
            g = Frame(o, yaw)
            ft = g.p(x, y, 0)
            ft[2] = s.at(ft[0], ft[1])
            kn = g.p(x * 0.62, y * 0.62, Z + 58 + (i % 3) * 8)
            sh = g.p(x * 0.94, y * 0.95, 92)
            if i == 0:                                             # this one comes down at you like a spear
                kn, sh, ft = g.p(112, 92, Z + 84), g.p(182, 84, 118), g.p(212, 74, 6)
            stilt_leg(s, [hip, hip * 0.45 + kn * 0.55 + (0, 0, 16), kn, kn * 0.4 + sh * 0.6, sh, ft], [13, 13, 14, 12, 11, 8 if i != 0 else 5], i, claw=i != 0)
            if i == 0:
                crater(s, ft, 16, 26, 7, SOIL, 5, 16)
                debris(s, ft + (0, 0, 8), 40, 40, 52, ("ter_dirt", "ter_dirt2", "bark2"), 3, (1.4, 4.4))
    else:                                                          # legs drawn together: one great old trunk
        for i in range(9):
            a = i * math.tau / 9
            q = 30 + (i % 3) * 7
            g = Frame(o, 0)
            hip, ft = g.p(math.cos(a) * 14, math.sin(a) * 14, Z), g.p(math.cos(a) * q * 1.5, math.sin(a) * q * 1.5, 0)
            ft[2] = s.at(ft[0], ft[1])
            stilt_leg(s, [hip, g.p(math.cos(a + 0.3) * q * 0.8, math.sin(a + 0.3) * q * 0.8, 130), g.p(math.cos(a) * q, math.sin(a) * q, 60), ft], [13, 13, 13, 11], i)
    # body: a bark-plated thorax, a long hung abdomen
    s.blob(f.p(20, 0, Z), (48, 36, 26), BARK, f, rough=3, sc=5)
    s.blob(f.p(-56, 0, Z + 8), (62, 48, 40), BARK, Frame((0, 0, 0), yaw, -22 if up else 0), rough=4, sc=5)
    for k in range(6):                                              # ridged plates over it, edged pale
        q = f.p(-14 - k * 17, 0, Z + 22 + 12 * math.sin(k * 0.6))
        w = 42 - abs(k - 2) * 4.5
        ax = aim(f.d(1, 0, 0.35 - k * 0.12))
        s.blob(q, (14, w + 5, 26), ("g_lich", "g_lich", "fabric_oat"), ax, pw=2.8, rough=1.5)
        s.blob(q + f.d(5, 0, 0.5), (11, w + 1, 25), BARK, ax, pw=2.8, rough=2)
        for sd in (-1, 1):
            s.bar(q + ax @ np.array((0, sd * w * 0.62, 17)), q + ax @ np.array((-14, sd * w * 0.86, 34)), 4, ("g_lich", "fabric_oat", "g_bark3"), r2=1)
    rng = np.random.default_rng(11)
    for k in range(60):                                             # moss and vines hang from its sides
        a = rng.random() * math.tau
        q = f.p(-50 + 60 * math.cos(a), 46 * math.sin(a), Z - 6)
        L = 18 + rng.random() * (44 if up else 26)
        s.bar(q, q - (0, 0, L), 1.8, ("leaf1", "ter_moss", "leaf2"), r2=0.8)
    if not up:                                                      # a crown pulled over its back
        for k in range(46):
            a, q = rng.random() * math.tau, 88 * math.sqrt(rng.random())
            p = f.p(-8 + math.cos(a) * q * 1.15, math.sin(a) * q, Z + 34 + 26 * (1 - (q / 88) ** 2))
            s.blob(p, (22, 22, 16), ("leaf1", "leaf3", "leaf2"), rough=6, sc=5)
    else:
        for k in range(13):
            a, q = rng.random() * math.tau, 34 * math.sqrt(rng.random())
            s.blob(f.p(-60 + math.cos(a) * q * 1.4, math.sin(a) * q, Z + 48), (10, 10, 6), ("leaf1", "leaf3", "leaf2"), rough=4, sc=5)
        for k in range(46):                                         # leaves shaken loose
            a, q = rng.random() * math.tau, 60 + 170 * rng.random()
            s.blob((o[0] + math.cos(a) * q, o[1] + math.sin(a) * q, 30 + rng.random() * 210), (2.2, 1.7, 1), ("leaf3", "leaf1", "ter_tip"))
    # head: a skull of knotted wood, eight eyes, jaws like split branches
    h = Frame(f.p(80 if up else 44, 0, Z + (4 if up else -4)), yaw, -10 if up else -8, k=1.3 if up else 1.1)
    s.blob(h.p(6, 0, 0), np.array((33, 28, 21)) * h.k, ("g_lich", "fabric_oat", "g_bark3"), h, pw=2.5, rough=2.5, sc=4)
    for sd in (-1, 1):
        s.tube([h.p(0, sd * 20, 14), h.p(-10, sd * 34, 34), h.p(4, sd * 46, 52)], [8, 6, 1], BARK, rough=1)
        s.tube([h.p(-8, sd * 20, 14), h.p(-26, sd * 30, 28), h.p(-34, sd * 46, 34)], [4, 3, 1], BARK, rough=1)
        for (x, y, z, r) in ((31, 7, 11, 5), (24, 17, 11, 6.4), (12, 25, 9, 4.6), (20, 8, 20, 3.6)):
            if not up and x != 24:
                continue
            s.blob(h.p(x, sd * y, z), r * h.k + 2, "g_bark2", h)
            eye(s, h.p(x + 2.2, sd * (y + 0.8), z + 2.4), r * h.k, reach=50, k=0.8)
        if up:
            s.tube([h.p(26, sd * 14, -8), h.p(54, sd * 30, -14), h.p(76, sd * 22, -24), h.p(86, sd * 6, -34)], [12, 11, 7, 2], ("g_bark3", "g_lich", "g_bark"), rough=1.4)
            for k in range(4):
                q = h.p(56 + k * 7, sd * (27 - k * 4), -15 - k * 4)
                s.bar(q, q + h.d(4, -sd * 9, -2), 3.4, BONE, r2=1)
            s.tube([h.p(24, sd * 7, -14), h.p(40, sd * 11, -26), h.p(52, sd * 4, -38)], [5, 4, 1.4], BARK)
    if up:
        s.blob(h.p(28, 0, -14), (15, 15, 11), GUM, h)
        for k in range(8):                                          # what it drips
            q = h.p(34 + (k % 3) * 9, (k * 5) % 17 - 8, -24)
            s.bar(q, q - (0, 0, 16 + (k * 13) % 34), 1.2, ("g_lich", "g_lich", "fabric_oat"), r2=0.6)


def scene_stilt(up):
    nx, ny = 760, 960
    s = Scene(nx, ny, 340)
    for a, b in (("ter_grass1", "#3a6b34"), ("ter_grass2", "#447a39"), ("ter_grass3", "#2d5830"), ("ter_tip", "#7fb04a"), ("ter_moss", "#4c7a36"), ("ter_dirt", "#5a4028"), ("ter_dirt2", "#46301f"),
                 ("leaf1", "#2f8038"), ("leaf2", "#1f6032"), ("leaf3", "#62b03e"), ("ter_flower", "#f06aa0")):
        mat(a, b)
    s.ground(12 + noise2(nx, ny, 80, 13) * 10 + noise2(nx, ny, 18, 14) * 3, ("ter_grass3", "ter_dirt2", "ter_soil", "ter_dirt2", "ter_moss"), "ter_dirt2", sc=34)
    c = (370, 480)
    you = (484, 268) if up else (478, 372)
    near = lambda x, y, r: math.hypot(x - c[0], y - c[1]) < r or math.hypot(x - you[0], y - you[1]) < 46  # noqa: E731
    scatter(s, ["vx_fl_c_moss", "vx_fl_c_clover", "vx_fl_c_litter", "vx_fl_fern", "vx_fl_c_buttons", "vx_fl_broad"], 420, 21, lambda x, y: not near(x, y, 60))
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
        # storm veins, branching out along the wing
        for j, (x0, w) in enumerate(((44, 0.9), (12, 0.97), (-22, 0.88), (-50, 0.62))):
            pts = []
            for t in np.linspace(0.07, w, 12):
                y = t * span
                a, b, z, th = wing(y)
                u = 0.2 + j * 0.2
                x = a + (b - a) * (u + 0.05 * math.sin(t * 22 + j * 2))
                thick = th * (math.sin(math.pi * min(0.985, 0.16 + u * 0.84)) ** 0.7) + 1.4
                pts.append(f.p(x, sd * y, z + thick + 0.4))
            s.tube(pts, np.linspace(3.0, 1.2, 12), "g_volt2", n=70)
            s.tube([p + (0, 0, 1.3) for p in pts], np.linspace(1.8, 0.7, 12), "g_volt", n=70)
            for k in (3, 6, 9):
                if k < len(pts) - 1:
                    d = f.d(-1, sd * 0.5, 0) * (22 - k)
                    s.bar(pts[k], pts[k] + d + (0, 0, -1), 1.7, "g_volt2", r2=0.8)
        for k in range(5):                                          # eyespots glowing on the wings
            y = 66 + k * 27
            a, b, z, th = wing(y)
            s.blob(f.p(a + (b - a) * 0.13, sd * y, z + th * 0.55 + 1.5), (4.6 - k * 0.5, 4.6 - k * 0.5, 3), "g_volt")
    # head: broad and blunt, two scoops, jaw full of baleen that glows
    s.blob(f.p(62, 0, 2), (46, 44, 22), ("g_ray", "g_ray3", "g_ray2"), f, pw=2.4, rough=2)
    s.blob(f.p(92, 0, -9), (18, 32, 9), "g_volt2", f, pw=2.6)
    s.blob(f.p(90, 0, 5), (24, 38, 13), ("g_ray2", "g_ray", "g_ray2"), f, pw=2.8, rough=1.5)
    for k in range(-5, 6):
        s.bar(f.p(107 - abs(k) * 1.4, k * 6, 0), f.p(110 - abs(k) * 1.4, k * 6.2, -17), 2.2, BONE, r2=1)
    s.blob(f.p(88, 0, -20), (22, 34, 6), "g_belly", f, pw=2.6)
    for sd in (-1, 1):
        s.tube([f.p(76, sd * 38, 0), f.p(112, sd * 50, -4), f.p(144, sd * 42, -12), f.p(156, sd * 26, -16)], [16, 13, 8, 2], ("g_ray", "g_ray3", "g_ray2"), rough=1)
        s.blob(f.p(82, sd * 40, 12), (12, 9, 9), "g_ray2", f)
        eye(s, f.p(87, sd * 43, 15), 6, "g_volt3", "#8fe0ff", 60, 1.2)
        s.tube([f.p(40, sd * 20, 20), f.p(12, sd * 26, 38), f.p(-22, sd * 30, 48)], [6, 4.5, 1.2], ("g_ray3", "st_haze", "g_ray3"))
    for k in range(9):                                              # ridge of fins
        x = 40 - k * 14
        s.blob(f.p(x, 0, 21 - k * 1.3), (11, 2.6, 13 - k * 0.7), ("g_ray3", "st_haze", "g_ray"), Frame((0, 0, 0), yaw, 38), pw=2)
    # tail: a long whip with a fork of live wire
    T = [f.p(-70, 0, 0), f.p(-130, 6, 8), f.p(-196, -10, 20), f.p(-262, 10, 36), f.p(-318, 40, 50)]
    s.tube(T, [15, 10, 7, 4.6, 2.6], ("g_ray", "g_ray3", "g_ray2"), n=50)
    for k in range(1, 9):
        q = f.p(-80 - k * 25, -3, 14 + k * 4)
        s.blob(q, 3.4, "g_volt")
    return f


def scene_ray(up):
    nx, ny = 820, 1000
    s = Scene(nx, ny, 300)
    for a, b in (("rock1", "#6a6460"), ("rock2", "#56504e"), ("rock3", "#474244"), ("rock4", "#7d7672")):
        mat(a, b)
    n = noise2(nx, ny, 70, 33)
    H = 10 + np.floor(n * 6) * 5 + noise2(nx, ny, 12, 34) * 3        # stepped bare rock
    s.ground(H, ("ter_basalt", "rock2", "ter_rego2", "rock3"), "rock3", sc=30)
    c, z = (400, 540), 176
    you = (500, 300) if up else (432, 432)
    clear = lambda x, y: math.hypot(x - you[0], y - you[1]) > 55  # noqa: E731
    scatter(s, ["vx_fl_c_chips", "vx_fl_c_chips_v2", "vx_fl_c_dry", "vx_fl_lichen", "vx_fl_thorn"], 150 if up else 110, 31, clear)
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
            bolt(s, m, gd, 1.4 if i != 5 else 2.0, 50 + i, light=i in (0, 1, 3, 5))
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
        if depth < 2 and rng.random() < 0.34:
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
        s.blob(p + (0, 0, L * 0.42), (L, L * (0.7 + rng.random() * 0.5), 4.2), ("i_ice2", "i_ice", "i_deep"), f, pw=5, rough=1.6)
        s.blob(p + (0, 0, L * 0.42) + f.R @ np.array((0, 0, 3.4)), (L * 0.92, L * 0.7, 1.8), ("i_snow", "i_snow", "i_snow2"), f, pw=5)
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
    for k in range(9):
        crack(s, rng.random() * nx, rng.random() * ny, rng.random() * 6, 160, z, rng, 1.0, 1)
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
        crack(s, c[0] + math.cos(a) * 110, c[1] + math.sin(a) * 96, a, 190, z, rng, 2.0)
    ice_hole(s, c[0], c[1], 118, z, 3, 20)
    holes = [((196, 402), 36, 5), ((300, 300), 32, 6), ((590, 420), 36, 7), ((600, 610), 30, 8), ((160, 610), 32, 9)]
    for (x, y), r, sd in holes:
        for k in range(6):
            crack(s, x, y, k * math.tau / 6 + sd, r + 60, z, rng, 1.4)
        ice_hole(s, x, y, r, z, sd, 11)
    # the head: a tall mantle leaning back, a brow, eyes like lamps, a beak
    f = Frame((c[0], c[1], z - 8), -72)
    s.tube([f.p(8, 0, 0), f.p(2, 0, 50), f.p(-28, 0, 104), f.p(-66, 0, 142), f.p(-98, 0, 158)], [62, 68, 58, 38, 8], KRAK, n=40, rough=3, sc=9)
    for sd in (-1, 1):
        s.blob(f.p(-60, sd * 38, 118), (40, 26, 7), ("k_skin3", "k_pale2", "k_skin"), Frame((0, 0, 0), -72 + sd * -20, 40, sd * 24), rough=1.5)     # fins
        s.blob(f.p(46, sd * 36, 50), (24, 22, 21), ("k_skin2", "k_skin", "k_skin2"), f, rough=1.5)
        s.blob(f.p(59, sd * 41, 55), (14, 13, 13), "k_glow", f)
        s.light(f.p(76, sd * 48, 66), 110, "#3cf0d0", 1.6)
        s.blob(f.p(70, sd * 44.5, 59), (5, 4, 10), "umbra_black", f)
        s.tube([f.p(28, sd * 58, 64), f.p(52, sd * 44, 80), f.p(68, sd * 22, 74)], [8, 11, 6], KRAK, rough=1)
    n = noise2(nx, ny, 9, 77)[:, :, None] * 0.6 + noise2(ny, 260, 9, 78)[None] * 0.6                 # mottled, paler up the ridge
    sk = np.isin(s.g, [M[q] for q in KRAK])
    s.g[sk & (n > 0.72)] = M['k_skin3']
    s.g[sk & (n > 0.8)] = M['k_pale2']
    for k in range(20):
        a, t = k * 2.4, 0.25 + 0.7 * (k / 20)
        q = f.p(8 - 74 * t + 52 * math.cos(a) * (1 - 0.4 * t), 56 * math.sin(a) * (1 - 0.35 * t), 34 + 110 * t)
        s.blob(q, 3.8, "k_glow")
    s.blob(f.p(62, 0, 18), (20, 26, 21), GUM, f)
    s.tube([f.p(62, 0, 40), f.p(88, 0, 34), f.p(98, 0, 12)], [17, 13, 2], ("umbra_black", "g_bark2", "umbra_black"))
    s.tube([f.p(62, 0, -2), f.p(86, 0, 0), f.p(92, 0, 12)], [15, 9, 2], ("umbra_black", "g_bark2", "umbra_black"))
    # arms: each comes up through its own hole
    C = np.array((c[0], c[1], 60.0))
    Y0 = np.array((you[0], you[1], 40.0))
    tentacle(s, [(196, 402, 6), (186, 396, 70), (196, 392, 134), (240, 380, 168), (290, 362, 160), (300, 350, 122), (276, 350, 104)], 21, 3, C, 1)
    tentacle(s, [(300, 300, 6), (290, 286, 60), (312, 270, 108), (356, 262, 120), (398, 266, 96), (424, 276, 58), (438, 284, 34)], 19, 4, Y0, 2)          # reaching for you
    tentacle(s, [(590, 420, 6), (606, 410, 72), (600, 400, 142), (562, 384, 190), (514, 366, 196), (482, 354, 168), (490, 350, 140)], 22, 3, Y0 + (0, 0, 40), 3)     # over you, coming down
    tentacle(s, [(600, 610, 6), (620, 612, 64), (640, 610, 120), (626, 606, 164), (590, 600, 172), (574, 596, 146), (590, 594, 132)], 18, 3, C, 4)
    tentacle(s, [(160, 610, 6), (146, 612, 64), (120, 610, 112), (128, 606, 156), (166, 602, 166), (186, 600, 140), (172, 600, 122)], 18, 3, C, 5)
    for sd in (-1, 1):                                              # two hauling it out over the edge
        tentacle(s, [f.p(40, sd * 60, 8), f.p(92, sd * 86, 42), f.p(138, sd * 96, 30), f.p(168, sd * 78, 22), f.p(196, sd * 84, 22), f.p(214, sd * 104, 22)], 20, 4, lambda t: f.p(150, sd * 90, -90), 6)
    s.you(you[0], you[1], 78, legs="walk1")
    return s, dict(view=(396, 560), sunc=(1.3, 1.24, 1.2), amb=(0.34, 0.42, 0.58), haze=("#dfeaf2", 0.08, 40))


# ------------------------------------------------------- the coil (centipede)


def scene_coil(up):
    nx, ny = 800, 960
    s = Scene(nx, ny, 270)
    for a, b in (("ter_sand", "#b0653c"), ("ter_dirt", "#94492c"), ("ter_dirt2", "#743622"), ("ter_gravel", "#c08a60"), ("ter_path", "#b87a50"), ("rock1", "#96583c"), ("rock2", "#7e4630"), ("rock3", "#683828"), ("rock4", "#ab6c4c")):
        mat(a, b)
    n = noise2(nx, ny, 90, 51)
    H = 14 + n * 9 + noise2(nx, ny, 15, 52) * 3
    C = np.array((390.0, 460.0))
    X, Y = np.mgrid[0:nx, 0:ny]
    q = np.hypot(X - C[0], Y - C[1])
    if up:
        H = H + 7 * np.exp(-((q - 262) / 16) ** 2) - 6 * np.exp(-((q - 205) / 26) ** 2)
    else:
        H = H + 5 * np.exp(-((q - 205) / 30) ** 2)
    s.ground(H, ("ter_sand", "ter_path", "ter_dirt"), "ter_dirt2", sc=30)
    you = (420, 420)
    clear = lambda x, y: abs(math.hypot(x - C[0], y - C[1]) - 205) > 62 and math.hypot(x - you[0], y - you[1]) > 50 and not (up and math.hypot(x - 420, y - 330) < 80)  # noqa: E731
    scatter(s, ["vx_fl_c_dry", "vx_fl_c_twigs", "vx_fl_c_dry_v2", "vx_fl_thorn"], 240, 53, clear)
    scatter(s, ["vx_ter_boulder_0_sand", "vx_ter_boulder_1_sand", "vx_fl_dead", "vx_fl_yucca"], 40, 58, lambda x, y: math.hypot(x - C[0], y - C[1]) > 275)
    SH = ("c_shell", "c_shell3", "c_shell2")
    LEG = ("c_leg", "c_leg", "c_leg2")
    # the way its body lies: tail outside on the right, once round, then up
    pts = []
    for k in range(27):
        a = math.radians(64 - k * 12.9)
        r = 246 - k * 1.5
        z = 34 + 5 * math.sin(k * 0.9)
        pts.append((C[0] + math.cos(a) * r, C[1] + math.sin(a) * r, z))
    if up:
        pts += [(404, 634, 92), (402, 584, 152), (400, 522, 190), (404, 462, 186), (408, 418, 156)]
        pts = pts[:26] + pts[27:]
    else:
        pts = [(x, y, 9.0 + 5 * math.sin(i * 1.3)) for i, (x, y, z) in enumerate(pts[:25])]
    N = 62 if up else 50
    P, _ = smooth(pts, 1.0, N * 8)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    at = np.linspace(0, L[-1], N)
    Q = np.column_stack([np.interp(at, L, P[:, i]) for i in range(3)])
    cut = 23 if up else -1                                           # where a plate has been shot away
    for i in range(N):
        d = Q[min(i + 1, N - 1)] - Q[max(i - 1, 0)]
        d = d / np.linalg.norm(d)
        t = i / (N - 1)
        w = 33 * min(1, 0.42 + 2.6 * t) * (1 if t < 0.93 else 0.94)
        upv = np.array((0, 0, 1.0))
        if up and i > N - 17:                                       # rearing: its back turns away from you
            b = np.array((C[0], C[1], 60.0)) - Q[i]
            k = min(1, (i - (N - 17)) / 5)
            upv = upv * (1 - k) + np.array((0, 0.25, 0.9)) * k
        A = aim(d, upv)
        p = Q[i]
        s.blob(p, (15, w * 0.8, w * 0.55), ("c_rim", "c_leg2", "v_red3"), A, pw=2.4, rough=1)       # soft flank
        if i == cut + 1:
            continue
        if i in (cut, cut + 2):                                                # torn open: this is where it comes apart
            s.blob(p + A @ np.array((0, 0, w * 0.2)), (13, w * 0.72, w * 0.5), GUM, A, rough=3)
            for k in range(9):
                a = k * 0.4 - 1.6
                e = p + A @ np.array((0, math.sin(a) * w * 0.8, math.cos(a) * w * 0.62))
                s.bar(e, e + A @ np.array((0, math.sin(a) * 6, math.cos(a) * 12)), 3, ("st_acid", "ter_tip", "st_acid"), r2=1)
            debris(s, p + (0, 0, 14), 9, 30, 26, ("c_shell", "c_shell3", "st_acid"), 5, (2, 7))
            s.light(p + (0, -10, 40), 70, "#9ad62c", 1.2)
        else:
            s.blob(p + A @ np.array((-3, 0, w * 0.16)), (20, w * 1.06, w * 0.6), ("c_rim", "c_rim", "c_leg2"), A, pw=3, rough=1, cut=(-9, 9, -9, 9, 0.02, 9))
            s.blob(p + A @ np.array((1, 0, w * 0.2)), (18, w * 1.02, w * 0.63), SH, A, pw=3, rough=1.4, sc=7, cut=(-9, 9, -9, 9, 0.05, 9))
            for sd in (-1, 1):                                      # keels and flank spikes
                s.bar(p + A @ np.array((10, sd * w * 0.36, w * 0.8)), p + A @ np.array((-17, sd * w * 0.42, w * 0.9)), 3, ("c_shell3", "st_beetle2", "c_shell3"), r2=1.4)
                s.bar(p + A @ np.array((-6, sd * w * 0.98, w * 0.3)), p + A @ np.array((-24, sd * w * 1.35, w * 0.4)), 4, ("c_rim", "c_leg", "c_rim"), r2=0.8)
            s.bar(p + A @ np.array((4, 0, w * 0.8)), p + A @ np.array((-20, 0, w * 1.12)), 4.4, ("c_shell3", "c_rim", "c_shell"), r2=1)
        if up:                                                      # legs, in a wave
            ph = i * 0.9
            for sd in (-1, 1):
                sw = math.sin(ph + (0 if sd > 0 else 1.4))
                h0 = p + A @ np.array((0, sd * w * 0.8, -2))
                k1 = p + A @ np.array((6 * sw, sd * (w + 22), 16))
                f1 = p + A @ np.array((13 * sw, sd * (w + 40), -20))
                if i < N - 15:
                    f1[2] = max(s.at(f1[0], f1[1]), 4) + max(0, sw) * 9
                s.bar(h0, k1, 5.4, LEG, r2=4)
                s.bar(k1, f1, 4, LEG, r2=1.2)
        elif i % 4 == 1:
            sd = 1 if i % 8 == 1 else -1
            s.tube([p + A @ np.array((0, sd * w, 4)), p + A @ np.array((6, sd * (w + 14), 13)), p + A @ np.array((9, sd * (w + 24), 2))], [4, 3.6, 1.4], ("ter_gravel", "c_leg2", "ter_gravel"), n=6)
    if not up:                                                      # drifted over: sand on every plate
        g = s.g
        sh = np.isin(g, [M[k] for k in SH + ("c_rim", "c_leg2", "st_beetle2", "v_red3")])
        nz = noise2(nx, ny, 11, 5)[:, :, None] + np.random.default_rng(2).random(g.shape) * 0.16
        g[sh & (nz > 0.42)] = M["rock2"]
        g[sh & (nz > 0.5)] = M["ter_dirt"]
        g[sh & (nz > 0.6)] = M["ter_sand"]
        p = Q[-1]
        for sd in (-1, 1):
            q2 = p + (sd * 15, -30, 22)
            s.blob(q2, (6, 5, 4), "umbra_black")
            s.blob(q2 + (0, -2, 2), (4, 3, 2.6), "st_acid")
        s.you(you[0], you[1], 160)
        return s, dict(view=(392, 490), px=2, sunc=(1.6, 1.36, 1.05), haze=("#d9a884", 0.14, 50))
    # head: a wide shield, pincers, feelers
    d = Q[-1] - Q[-3]
    d = d / np.linalg.norm(d)
    h = aim((0.12, -0.9, -0.42)) * 1.32
    p = Q[-1]
    hp = lambda x, y, z: p + h @ np.array((x, y, z), float)  # noqa: E731
    s.blob(hp(12, 0, -4), np.array((36, 34, 17)) * 1.32, ("c_rim", "v_red3", "c_leg2"), h / 1.32, pw=2.4, rough=1)
    s.blob(hp(14, 0, 8), np.array((44, 42, 16)) * 1.32, SH, h / 1.32, pw=2.6, rough=1.5, sc=7)
    s.blob(hp(-6, 0, 17), np.array((25, 32, 9)) * 1.32, ("c_shell3", "c_shell", "c_shell3"), h / 1.32, pw=2.6, rough=1.5)
    s.blob(hp(46, 0, -8), np.array((13, 20, 11)) * 1.32, GUM, h / 1.32)
    for sd in (-1, 1):
        s.tube([hp(16, sd * 34, -8), hp(52, sd * 58, -8), hp(88, sd * 46, -12), hp(104, sd * 14, -16)], np.array([14, 13, 9, 1.6]) * 1.3, ("c_rim", "c_leg", "c_rim"), n=22, rough=1)
        s.tube([hp(82, sd * 49, -12), hp(98, sd * 30, -15), hp(104, sd * 14, -16)], np.array([6, 4, 1.4]) * 1.3, "umbra_black", n=8)
        for k in range(3):
            q2 = hp(62 + k * 11, sd * (50 - k * 4), -9)
            s.bar(q2, q2 + h @ np.array((5, -sd * 13, 0)), 3.6, ("umbra_black", "umbra_black", "g_bark2"), r2=1)
        s.tube([hp(46, sd * 12, -6), hp(62, sd * 20, -9), hp(70, sd * 7, -12)], np.array([6, 5, 1.2]) * 1.3, BONE, n=8)
        for k, (x, y, r) in enumerate(((44, 22, 6), (36, 32, 5), (25, 38, 4))):
            eye(s, hp(x, sd * y, 17 - k * 1.5), r * 1.3, "g_acid", "#b8ff3a", 70, 1.0)
        s.tube([hp(48, sd * 14, 16), hp(84, sd * 40, 46), hp(116, sd * 84, 52), hp(120, sd * 130, 34)], np.array([4, 3, 2.2, 1]) * 1.3, ("c_rim", "c_leg", "c_rim"), n=26)
    for k in range(10):
        q2 = hp(60 + (k % 3) * 8, (k * 7) % 25 - 12, -16)
        s.bar(q2, q2 - (0, 0, 8 + (k * 11) % 26), 1.5, "g_acid", r2=0.8)
    s.you(436, 322, 104, legs="walk0")
    return s, dict(view=(396, 505), px=3, sunc=(1.6, 1.36, 1.05), haze=("#d9a884", 0.12, 50))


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


def scene_crab(up):
    nx, ny = 800, 960
    s = Scene(nx, ny, 330)
    z = 22
    X, Y = np.mgrid[0:nx, 0:ny]
    edge = 330 + 40 * (noise2(nx, ny, 60, 71) - 0.5) + 26 * np.sin(X / 70.0)
    land = (Y < edge - 20) | (Y > 830 + 40 * noise2(nx, ny, 50, 73)) | (X < 60 + 60 * noise2(nx, ny, 50, 74)) | (X > 720 + 60 * noise2(nx, ny, 50, 75))
    H = np.where(land, z + 5 + noise2(nx, ny, 40, 76) * 12 + noise2(nx, ny, 9, 77) * 4, z)
    s.ground(H, ("ter_basalt", "ter_scorch", "rock3", "ter_basalt"), "ter_scorch", sc=24)
    lava(s, ~land, z)
    c = (392, 520)
    you = (478, 238) if up else (430, 278)
    clear = lambda x, y: land[int(x), int(y)] and math.hypot(x - you[0], y - you[1]) > 48  # noqa: E731
    scatter(s, ["vx_fl_c_cinder", "vx_fl_c_cinder_v2", "vx_fl_c_chips", "vx_fl_shards"], 200, 78, clear)
    scatter(s, ["vx_ter_boulder_0_ash", "vx_ter_boulder_1_ash", "vx_fl_ember", "vx_fl_dead"], 44, 79, clear)
    SH, RD = ("v_shell", "v_shell3", "v_shell2"), ("v_red", "v_red3", "v_red2")
    lift = 62 if up else -44
    yaw = -76
    f = Frame((c[0], c[1], z), yaw, 6 if up else 0)
    if up:
        for i, (x, y) in enumerate(((40, 104), (2, 122), (-40, 118), (-78, 92))):          # legs wading
            for sd in (-1, 1):
                a, k1 = f.p(x * 0.8, sd * y * 0.7, lift - 6), f.p(x * 1.15 + 6, sd * (y + 62), lift + 46 + (i % 2) * 8)
                k2, e = f.p(x * 1.3 + 8, sd * (y + 104), lift - 4), f.p(x * 1.4 + 8, sd * (y + 112), -lift * 0 - 8)
                s.tube([a, k1], [20, 17], SH, n=10, rough=2)
                s.tube([k1, k2, e], [16, 13, 5], RD, n=14, rough=2)
                s.blob(k1, 19, ("v_shell3", "v_shell", "v_red2"), rough=3)
                s.blob(k1 + (0, 0, -3), (20, 20, 4), "l_mid")
                for t in (0.3, 0.65):
                    q = a * (1 - t) + k1 * t
                    s.bar(q + (0, 0, 13), q + (0, 0, 29), 6, SH, r2=1.4)
                s.blob((e[0], e[1], z - 2), (26, 24, 3), ("l_hot", "l_mid", "l_hot"))
                s.light((e[0], e[1], z + 16), 80, "#ff7a1c", 1.0)
    # carapace: a slab of cooled rock, glowing where its plates meet
    s.blob(f.p(0, 0, lift), (104, 128, 38), RD, f, pw=2.6, rough=3, sc=9)
    s.blob(f.p(2, 0, lift + 2), (102, 126, 34), ("l_mid", "l_hot", "l_deep"), f, pw=2.6, cut=(-9, 9, -9, 9, 0.1, 9))
    n = 13
    for k in range(n):
        a = (k / n) * math.tau + 0.2
        p = f.p(78 * math.cos(a), 100 * math.sin(a), lift + 18)
        out = f.d(math.cos(a), math.sin(a) * 0.9, -0.55)
        s.blob(p, (30, 24, 13), SH, aim(out), pw=3.4, rough=3, sc=8)
        s.bar(p + out * 22, p + out * 44 + (0, 0, 12), 9, SH, r2=2, rough=1)
    # the volcano on its back
    b = f.p(-14, 0, lift + 26)
    hgt = 104
    for k in range(26):
        t = k / 25
        s.blob(b + (0, 0, hgt * t), (86 - 60 * t ** 0.8, 90 - 63 * t ** 0.8, 9), SH, rough=7, sc=8)
    rng = np.random.default_rng(4)
    for k in range(11):                                             # buttresses down its sides
        a = k * math.tau / 11 + rng.random() * 0.3
        v = np.array((math.cos(a), math.sin(a), 0))
        s.tube([b + v * 28 + (0, 0, hgt - 6), b + v * 54 + (0, 0, hgt * 0.42), b + v * 88 + (0, 0, 0)], [8, 12, 14], ("v_shell3", "v_shell", "v_red2"), n=14, rough=4)
    top = b + (0, 0, hgt)
    s.blob(top + (0, 0, 3), (21, 21, 14), ("l_hot", "l_hot", "l_mid"))
    for k in range(12):
        a = k * math.tau / 12
        s.blob(top + (math.cos(a) * 25, math.sin(a) * 25, 2 + (k * 5) % 7), (9, 9, 10), SH, rough=3)
    s.light(top + (0, -6, 40), 150, "#ff8a2a", 2.4)
    for k, a in enumerate((-1.9, -1.15, -2.7, -0.2)):                # what runs down it
        v = np.array((math.cos(a), math.sin(a), 0))
        w = np.array((-v[1], v[0], 0))
        P = []
        for u in np.linspace(12, 96, 52):
            q = top + v * u + w * 7 * math.sin(u * 0.09 + k * 2)
            P.append(np.array((q[0], q[1], min(top_of(s, q[0], q[1]), top[2] + 12))))
        for wd, m in ((9, ("l_deep", "l_deep", "l_crust")), (6, ("l_mid", "l_deep", "l_mid")), (3, ("l_hot", "l_mid", "l_hot"))):
            for i, q in enumerate(P):
                s.blob(q, (wd * (0.7 + i / 90), wd * (0.7 + i / 90), 2.4 + (9 - wd) * 0.18), m, rough=1.6, sc=3)
        s.light(P[30] + v * 14 + (0, 0, 16), 80, "#ff7a1c", 1.3)
    if not up:
        smoke(s, top + (0, 0, 14), 13, 90, 12, 6, ("smoke", "vapour2", "smoke"))
        for sd in (-1, 1):                                          # two stalks out of the lava, watching
            q = f.p(118, sd * 27, 0)
            s.tube([q - (0, 0, 8), q + (0, 0, 22)], [6, 5], RD, n=8)
            s.blob(q + (0, 0, 28), (9, 9, 9), SH, rough=1)
            eye(s, q + (1, -6, 31), 5.4, "l_hot", "#ffcf4a", 40, 1)
            s.blob((q[0], q[1], z - 2), (11, 9, 2.5), "l_mid")
        for k in range(20):
            a = k * math.tau / 20
            s.blob((c[0] + math.cos(a) * 98, c[1] + 6 + math.sin(a) * 98, z - 2), (11, 9, 3), ("l_mid", "l_deep", "l_hot"), rough=2)
        for x, y in ((250, 420), (540, 430), (380, 380), (620, 560), (170, 560)):
            s.light((x, y, z + 24), 150, "#ff7a1c", 0.9)
        s.you(you[0], you[1], 110)
        return s, dict(view=(410, 478), sunc=(0.95, 0.84, 0.8), amb=(0.3, 0.28, 0.38), fill=(0.3, 0.26, 0.28), haze=("#5a3a34", 0.12, 60), bloom=0.4)
    smoke(s, top + (0, 0, 22), 26, 96, 30, 6, lean=(0.9, 0.8))
    # face: mouth plates, stalked eyes
    for sd in (-1, 1):
        s.tube([f.p(88, sd * 24, lift + 20), f.p(112, sd * 30, lift + 48), f.p(124, sd * 32, lift + 60)], [9, 7, 7], RD, n=10, rough=1)
        s.blob(f.p(127, sd * 32, lift + 66), 13, SH, rough=1.5)
        eye(s, f.p(135, sd * 33, lift + 70), 8.4, "l_hot", "#ffcf4a", 80, 1.4)
        s.blob(f.p(141.5, sd * 33.5, lift + 72), (3, 3, 7), "umbra_black", f)
        for k in range(3):
            s.tube([f.p(94, sd * (10 + k * 11), lift - 2), f.p(118, sd * (12 + k * 12), lift - 10 - k * 2), f.p(124, sd * (5 + k * 8), lift - 32)], [9, 8, 3], RD, n=9, rough=1)
    s.blob(f.p(98, 0, lift - 14), (15, 32, 15), ("l_hot", "l_mid", "l_hot"), f)
    s.light(f.p(130, 0, lift - 14), 90, "#ff7a1c", 1.6)
    # claws: one high and open, one brought down in front of you

    def claw(w, e, d, upv, open_, big):
        a = f.p(66, 96 * (1 if e[0] < c[0] else -1) * -1, lift + 4)
        s.tube([a, (a + w) / 2 + (0, 0, 22), w], [24, 26, 24], SH, n=16, rough=3)
        s.blob((a + w) / 2 + (0, 0, 22), 29, RD, rough=3)
        A = aim(d, upv)
        g = lambda x, y, zz: w + A @ (np.array((x, y, zz), float) * big)  # noqa: E731
        s.blob(g(0, 0, 0), 25 * big, "l_mid")
        s.blob(g(44, 0, 0), (50 * big, 36 * big, 27 * big), RD, A, pw=2.5, rough=4, sc=9)
        s.blob(g(30, 0, 13), (34 * big, 26 * big, 20 * big), SH, A, pw=2.8, rough=4, sc=8)
        s.tube([g(78, 20, 0), g(112, 30, 0), g(142, 20, 0), g(156, 2, 0)], [q * big for q in (21, 18, 11, 3)], SH, n=18, rough=2)
        B = lambda x, y, zz: g(76 + x * math.cos(open_) + y * math.sin(open_), -18 - x * math.sin(open_) + y * math.cos(open_), zz)  # noqa: E731
        s.tube([B(0, 0, 0), B(34, -10, 0), B(62, -2, 0), B(76, 12, 0)], [q * big for q in (19, 15, 9, 3)], ("v_red3", "v_red", "v_shell3"), n=16, rough=2)
        s.blob(g(76, -2, 0), (13 * big, 13 * big, 12 * big), ("l_hot", "l_mid", "l_hot"), A)
        for k in range(5):
            s.bar(g(94 + k * 11, 20 - k * 1.4, 4), g(95 + k * 11, 5 - k * 0.6, 4), 5.4 * big, BONE, r2=1.6)
            s.bar(B(14 + k * 11, 2, 4), B(15 + k * 11, 14, 4), 4.6 * big, BONE, r2=1.5)
        for k in range(4):
            q = g(12 + k * 22, 0, 26)
            s.bar(q, q + A @ np.array((-6, 0, 17)) * big, 8 * big, SH, r2=2)
        s.light(g(84, 0, 34), 80, "#ff7a1c", 1.4)
    claw(np.array((300.0, 380, 100)), (0, 0), (-0.72, -0.52, -0.46), (0, -0.669, 0.743), 0.55, 1.12)
    claw(np.array((590.0, 402, 128)), (900, 0), (-0.22, -0.73, -0.66), (0, -0.669, 0.743), 0.5, 1.12)
    # bombs, each with a tail of fire, and where they land
    for i, (x, y, h, dx, dy) in enumerate(((300, 330, 150, -0.3, -0.5), (610, 420, 210, 0.7, -0.2), (190, 540, 230, -0.8, 0.2), (520, 330, 176, 0.35, -0.6), (398, 300, 78, -0.1, -0.7), (640, 250, 90, 0.5, -0.6))):
        p = np.array((x, y, h), float)
        for k in range(9):
            q = p - np.array((dx, dy, -1.0)) * k * 8 * (1 if h < 190 else 0.8)
            s.blob(q, 9.5 - k * 0.9, (("fire_yellow", "fire_orange", "fire_yellow"), ("fire_orange", "fire_deep", "fire_orange"), ("fire_red", "smoke_dark", "fire_dark"))[k // 3], rough=2.4, mode=1)
        s.blob(p, 10, ("v_shell2", "l_mid", "v_shell2"), rough=3, sc=4)
        s.light(p, 90, "#ff8a2a", 1.3)
    for x, y in ((330, 262), (590, 230)):
        g0 = np.array((x, y, s.at(x, y)), float)
        crater(s, g0, 14, 22, 7, ("ter_scorch", "l_crust", "ter_basalt"), x, 14)
        s.blob(g0, (16, 14, 4), ("l_hot", "l_mid", "l_hot"))
        debris(s, g0 + (0, 0, 8), 24, 26, 46, ("l_mid", "ter_scorch", "l_hot"), x, (1.4, 4))
        s.light(g0 + (0, 0, 20), 90, "#ff7a1c", 2)
    for x, y in ((250, 420), (420, 372), (640, 580), (150, 600), (400, 700), (600, 700)):
        s.light((x, y, z + 24), 150, "#ff7a1c", 0.8)
    s.you(you[0], you[1], 96, legs="walk1")
    return s, dict(view=(404, 560), sunc=(1.4, 1.18, 1.05), amb=(0.34, 0.32, 0.42), fill=(0.32, 0.28, 0.3), haze=("#5a3a34", 0.12, 60), bloom=0.4)


SCENES = {"hillback": scene_hillback, "stilt": scene_stilt, "ray": scene_ray, "kraken": scene_kraken, "coil": scene_coil, "crab": scene_crab}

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
