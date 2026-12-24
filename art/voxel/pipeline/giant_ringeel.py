"""The Ring eel in loose parts (godot/src/galaxy/deep/eel_body.gd strings and
turns them), and the lumps of ice it races through.

    ring_c0, c1      a length of body crusted in ice, its vents shut
    ring_p0, p1      the same with the ice gone, still shut
    ring_o0, o1      its vents open: where it can be hurt
    ring_x           vents that have burnt out
    neck             the length its gills stand on, the fire showing between
    gill_l, gill_r   one gill plate, hinged at its front edge
    sail_h0, h1      the ribbon along its back and belly, hot; sail_c0, c1 cold
    vane_l, _r       the long swept vanes behind its head (_h hot, _c cold)
    skull, jaw       a ram of bone over dark hide; a long jaw of needles
    tail_h, tail_c   the last length
    berg_0..5        lumps of ice, the shapes of the game's asteroids; chip_0..2

Style (Angus): dark hide in few tones, long flowing lines, old pale bone, one
hot light; the ice shaped like the asteroids of the game. The design is
ring_eel.py.

    python3 art/voxel/pipeline/giant_ringeel.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

import ice_rocks
from finer import V, noise3
from giant_leviathan import egg, tube
from giant_worm import Body, one_piece, polar

HIDE, HIDE2, HIDE3, EDGE, GROOVE, BELLY, BELLY2 = "re_hide", "re_hide2", "re_hide3", "re_edge", "re_groove", "re_belly", "re_belly2"
BONE, BONE2, BONE3, DIM, GLOW, HOT = "re_bone", "re_bone2", "re_bone3", "re_dim", "re_glow", "re_hot"
MAW, MAW2, ASH, ASH2 = "re_maw", "re_maw2", "re_ash", "re_ash2"
ICE, ICE2, ICE3, ICE4, ICE5 = "re_ice", "re_ice2", "re_ice3", "re_ice4", "re_ice5"
HFIN = [HIDE2, "re_fin1", "re_fin2", "re_fin3", "re_fin4", "re_fin5"]
CFIN = [HIDE2, HIDE, "re_cfin1", "re_cfin2", "re_cfin3", "re_cfin4"]
AX = 46.0                      # the body's middle line above a part's foot
R0 = 33.0
STEP = 24.5                    # between two lengths (eel_body.gd)
SEG = STEP / 3                 # three bands of muscle a length, so the lines run on
MID = 1.45                     # where round it the vents sit, from its back


def bands(X, A, seg=SEG, k=0.58):
    """Which band of muscle a place is in, and how far across it: they bend back
    from the flank, above it and below."""
    b = np.abs(A) - MID
    c = (X * -1 + (np.sqrt(b ** 2 + 0.10) + 0.22 * b - 0.316) * R0 * k) / seg
    n = np.floor(c)
    return n, c - n


def hide(m, on, X, A, R, top, f, seed):
    n = noise3(m.g.shape, 17, seed)
    q = noise3(m.g.shape, 3, seed + 1)
    g = n + 0.22 * (q - 0.5)
    m.fill(on, HIDE)
    m.fill(on & (g > 0.61), HIDE3)
    m.fill(on & (g < 0.37), HIDE2)
    m.fill(on & (f < 0.10) & (R > top - 2.2), GROOVE)
    low = np.abs(A) > 2.35
    m.fill(on & low, BELLY)
    m.fill(on & low & (f < 0.45), BELLY2)
    m.fill(on & (f > 0.86) & (R > top - 1.6) & (np.abs(A) < 2.3), EDGE)


def ring(kind, no=0):
    rng = np.random.default_rng(ord(kind) * 7 + no)
    m = Body(64, 104, 100)
    X, A, R = polar(m, AX)
    N, f = bands(X, A)
    B = np.abs(A)
    m.fill((np.abs(X) < 23) & (R < R0 - 4), HIDE2)
    top = R0 * (0.985 + 0.045 * f)
    on = (N >= -2) & (N <= 1) & (np.abs(X) < 30) & (R < top) & (R > R0 - 11)
    hide(m, on, X, A, R, top, f, 5 + ord(kind) + no)
    if kind in "ox":
        for sd in (-1, 1):
            for k in (-1, 0):
                mid, ln = MID + rng.uniform(-0.07, 0.07), rng.uniform(0.52, 0.66)
                g = 1 - np.clip(np.abs((B - mid) / ln), 0, 1) ** 1.6
                here = on & (N == k) & (A * sd > 0) & (np.abs(B - mid) < ln)
                d = np.abs(f - 0.50)
                m.fill(here & (d < 0.34 * g + 0.08) & (R > R0 - 4), GROOVE if kind == "o" else ASH2)
                slit = here & (d < 0.29 * g + 0.02)
                m.fill(slit & (R > R0 - 1.8), 0)
                deep = slit & (R <= R0 - 1.8)
                m.fill(deep, GLOW if kind == "o" else ASH)
                if kind == "o":
                    m.fill(deep & (d < 0.17 * g - 0.01), HOT)
    elif kind == "p":
        for k in (-1, 0):                                              # a dull red seam: something is hot in there
            g = 1 - np.clip(np.abs((B - MID) / 0.42), 0, 1) ** 1.6
            m.fill(on & (N == k) & (np.abs(f - 0.5) < 0.085 * g) & (B > MID - 0.42) & (B < MID + 0.42) & (R > top - 1.7), DIM)
    if kind == "c":
        big, small = noise3(m.g.shape, 15, 70 + no), noise3(m.g.shape, 6, 80 + no)
        g = 0.72 * big + 0.28 * small - 0.30 - 0.085 * B
        h = np.clip(g * 24, 0, 7.5)
        ice = (np.abs(X) < 18.5 + 6 * (small - 0.5)) & (R < R0 + 0.5 + h) & (R > R0 - 1) & (g > 0)
        m.fill(ice, ICE)
        t = noise3(m.g.shape, 11, 90 + no)
        m.fill(ice & (t > 0.60), ICE3)
        m.fill(ice & (t < 0.38), ICE2)
        m.fill(ice & (h > 5.4) & (R > R0 + h - 1.2), ICE4)
    return m


def neck():
    """Four slots of fire; the gill plates lie over them."""
    m = Body(64, 104, 100)
    X, A, R = polar(m, AX)
    B = np.abs(A)
    m.fill((np.abs(X) < 27) & (R < R0 * 0.95), HIDE2)
    n = noise3(m.g.shape, 12, 4)
    on = (np.abs(X) < 27) & (R < R0 * 0.95) & (R > R0 - 8)
    m.fill(on & (n > 0.55), HIDE)
    k = 1 - np.clip(np.abs((B - 1.45) / 0.86), 0, 1) ** 2
    u = (X + 24.5) / 12.25
    f = u - np.floor(u)
    slot = on & (k > 0) & (np.abs(f - 0.5) < 0.30 * k)
    m.fill(slot, GLOW)
    m.fill(slot & (np.abs(f - 0.5) < 0.13 * k), HOT)
    return m


def gill(side):
    """A curved plate, its front edge on the line x = 12, the body's middle at
    y = 0 (moved over by 26 to fit its box)."""
    m = Body(40, 60, 96)
    X, Y, Z = m._grid()
    y = Y * side + 26
    a = np.arctan2(y, Z - AX)
    R = np.hypot(y, Z - AX)
    e = np.clip(np.sin(np.pi * np.clip((a - 0.42) / 2.05, 0, 1)), 0, 1) ** 0.5
    back = 12 - X
    t = np.clip(back / (21 * e + 0.01), 0, 1.4)
    r = R0 * 0.99 + 2.4 * np.sin(np.clip(t, 0, 1) * 2.2)
    on = (a > 0.42) & (a < 2.47) & (back > 0) & (t < 1) & (np.abs(R - r) < 1.5)
    n = noise3(m.g.shape, 9, 12)
    m.fill(on, HIDE)
    m.fill(on & (n > 0.6), HIDE3)
    m.fill(on & (n < 0.36), HIDE2)
    m.fill(on & (np.abs(t - 0.45) < 0.035), GROOVE)
    m.fill(on & (t > 0.88), EDGE)
    return m


def cloth(m, on, t, ray, seed, hot):
    F = HFIN if hot else CFIN
    n = noise3(m.g.shape, 10, seed)
    k = np.clip(t * 5.6 + (n - 0.5) * 1.1 - 0.30 * (ray > 0.55), 0, 5).astype(int)
    for i in range(6):
        m.fill(on & (k == i), F[i])
    m.fill(on & (ray < 0.16), F[1])
    m.fill(on & (ray < 0.16) & (t > 0.5), F[3])
    m.fill(on & (ray < 0.16) & (t > 0.8), F[4])


def sail(hot, no):
    """Root along x at z = 3; it leans back as it rises, two rays a length."""
    m = Body(72, 9, 46)
    X, Y, Z = m._grid()
    z = Z - 3
    H = (36.0, 32.0)[no]
    x0 = X + z * 0.62
    t = np.clip(z / H, 0, 1.2)
    u = x0 / (STEP / 2)
    ph = u - np.floor(u)
    ray = np.minimum(ph, 1 - ph) * 2
    edge = 1.0 - 0.24 * np.sin(np.pi * ph) ** 0.8
    w = 0.9 * np.sin(x0 * math.tau / STEP) * t
    thick = 1.15 * (1 - 0.5 * t) + 0.8 * (ray < 0.2) * (1 - t * 0.6)
    on = (np.abs(x0) < 13.4) & (z > -2) & (t < edge) & (np.abs(Y - w) < thick)
    cloth(m, on, t / np.maximum(edge, 0.3), ray, 60 + no, hot)
    return m


def vane(side, hot):
    """Hinge at x = 44, y = -side * 34: a bone spar swept back, webbed behind."""
    m = Body(110, 84, 18)
    X, Y, Z = m._grid()
    x, y = 44 - X, Y * side + 34
    s = np.clip(y / 66, 0, 1)
    lead = 58 * s ** 1.25                                                 # how far back its front edge is
    L = 40 * (1 - s) ** 0.5 * (0.35 + 0.65 * np.clip(s * 4, 0, 1)) + 6     # how deep the web is
    u = s * 6
    ph = u - np.floor(u)
    ray = np.minimum(ph, 1 - ph) * 2
    t = (x - lead) / L
    edge = 1 - 0.22 * np.sin(np.pi * ph)
    z0 = 7 + 3.0 * np.sin(s * 2.6)
    on = (y > 0) & (y < 66) & (t > 0) & (t < edge) & (np.abs(Z - z0) < 1.2 + 0.7 * (ray < 0.2))
    cloth(m, on, np.clip(0.12 + 0.9 * t / np.maximum(edge, 0.3), 0, 1), ray, 71, hot)
    P = [(44 - 58 * q ** 1.25, side * (66 * q - 34), 7 + 3.0 * math.sin(q * 2.6)) for q in np.linspace(0, 1, 12)]
    tube(m, P, np.interp(np.linspace(0, 1, 12), (0, 0.3, 1), (4.6, 3.6, 0.9)), [BONE2, BONE, BONE, BONE], 40)
    egg(m, (45, side * -34, 7), (7, 6.5, 6), HIDE)
    return m


SK = 30.0                      # a head's own unit, in voxels
SX = -33.0                     # where in its model the neck ends


def skull():
    """Hinge at (SX + 0.3 SK, 0, 24): hide, and a ram of bone along the top."""
    m = Body(118, 76, 68)
    X, Y, Z = m._grid()
    s = SK
    x, y, z = (X - SX) / s, Y / s, (Z - 24) / s
    n, q = noise3(m.g.shape, 14, 3), noise3(m.g.shape, 3, 4)
    xs = (-0.35, 0.2, 0.7, 1.2, 1.8, 2.3, 2.62)
    W = np.interp(x, xs, (0.92, 0.95, 0.86, 0.66, 0.50, 0.39, 0.22))
    T = np.interp(x, xs, (1.02, 0.95, 0.80, 0.60, 0.46, 0.36, 0.20))
    inside = (x > -0.4) & (x < 2.62)
    r = np.abs(y / W) ** 2.3 + np.abs(z / T) ** 2.3
    head = inside & (r < 1) & (z > -0.28)
    m.fill(head, HIDE)
    m.fill(head & (n + 0.2 * (q - 0.5) > 0.6), HIDE3)
    m.fill(head & (n < 0.37), HIDE2)
    m.fill(head & (z < -0.12) & (np.abs(y) < W * 0.80), MAW)
    m.fill(head & (z < -0.12) & (np.abs(y) < W * 0.80) & (np.sin(X * 0.9) > 0.2), MAW2)
    # the ram: one long plate, its edge a smooth line from between the eyes to the snout
    K = np.interp(x, (0.18, 0.5, 0.95, 1.5, 2.1, 2.62), (0.0, 0.52, 0.72, 0.86, 1.05, 1.3))
    r2 = np.abs(y / np.maximum(W * K, 0.01)) ** 2.5 + np.abs((z - T * 0.14) / (T * 1.03)) ** 2.5
    ram = (x > 0.18) & (x < 2.66) & (r2 < 1) & (z > np.interp(x, (0.2, 2.6), (0.28, 0.02)))
    m.fill(ram, BONE)
    m.fill(ram & (n + 0.25 * (q - 0.5) > 0.58), BONE2)
    m.fill(ram & (r2 > 0.80), BONE2)
    g = lambda a, b, c: np.array((SX + a * s, b * s, 24 + c * s))  # noqa: E731
    tube(m, [g(0.15, 0, 0.92), g(0.9, 0, 0.72), g(1.7, 0, 0.51), g(2.45, 0, 0.34), g(2.70, 0, 0.12), g(2.66, 0, -0.16)], [1.2, 2.3, 2.3, 2.9, 3.9, 1.6], BONE, 60)
    for sd in (-1, 1):                                                   # two old cracks, and scratches of ice
        tube(m, [g(0.62, sd * 0.11, 0.90), g(1.0, sd * 0.25, 0.68), g(1.5, sd * 0.21, 0.57), g(2.0, sd * 0.27, 0.42), g(2.3, sd * 0.21, 0.36)], [0.6, 1.1, 1.3, 1.1, 0.6], GROOVE, 50)
        tube(m, [g(1.0, sd * 0.25, 0.68), g(1.14, sd * 0.42, 0.56), g(1.06, sd * 0.55, 0.42)], [1.0, 1.0, 0.6], GROOVE, 20)
        egg(m, g(0.74, sd * 0.74, 0.26), (0.36 * s, 0.17 * s, 0.20 * s), GROOVE)
        egg(m, g(0.80, sd * 0.81, 0.28), (0.22 * s, 0.12 * s, 0.12 * s), GLOW)
        egg(m, g(0.86, sd * 0.86, 0.28), (0.12 * s, 0.08 * s, 0.07 * s), HOT)
        tube(m, [g(2.1, sd * 0.38, 0.16), g(1.5, sd * 0.56, 0.32), g(0.92, sd * 0.78, 0.50), g(0.35, sd * 0.90, 0.60), g(-0.30, sd * 0.92, 0.72)], [1.0, 2.6, 4.2, 3.4, 0.8], [BONE2, BONE, BONE, BONE, BONE2], 60)
        for i in range(11):
            a = 0.62 + 1.92 * i / 10
            w = np.interp(a, xs, (0.92, 0.95, 0.86, 0.66, 0.50, 0.39, 0.22)) * 0.86
            ln = (0.48 if i % 3 == 1 else 0.27) * (0.8 + 0.03 * i)
            k = 1.7 if i % 3 == 1 else 1.25
            tube(m, [g(a, sd * w, -0.16), g(a + 0.05, sd * w * 1.08, -0.20 - ln * 0.5), g(a - 0.07, sd * w * 0.96, -0.20 - ln)], [k, k * 0.8, 0.45], [BONE2, BONE, BONE], 10)
    egg(m, g(0.30, 0, -0.10), (0.24 * s, 0.50 * s, 0.24 * s), GLOW, only=z < -0.02)
    return m


def jaw():
    """Hinge at (SX + 0.2 SK, 0, 24); longer than the skull, full of needles."""
    m = Body(122, 66, 50)
    X, Y, Z = m._grid()
    s = SK
    x, y, z = (X - SX) / s, Y / s, (Z - 24) / s
    n, q = noise3(m.g.shape, 13, 13), noise3(m.g.shape, 3, 14)
    xs, ws, hs = (0.0, 0.6, 1.2, 1.9, 2.5, 2.8), (0.84, 0.78, 0.60, 0.46, 0.38, 0.18), (0.58, 0.48, 0.36, 0.28, 0.24, 0.10)
    W, T = np.interp(x, xs, ws), np.interp(x, xs, hs)
    on = (x > -0.05) & (x < 2.8) & (np.abs(y / W) ** 2.3 + np.abs(z / T) ** 2.3 < 1) & (z < 0.14)
    m.fill(on, HIDE)
    m.fill(on & (n + 0.2 * (q - 0.5) > 0.6), HIDE3)
    m.fill(on & (n < 0.37), HIDE2)
    m.fill(on & (z < -T * 0.62) & (np.abs(y) < W * 0.5), BONE2)
    m.fill(on & (z < -T * 0.70) & (np.abs(y) < W * 0.4), BONE)
    mo = on & (z > -0.02) & (np.abs(y) < W * 0.74)
    m.fill(mo, MAW)
    m.fill(mo & (np.sin(X * 0.7 + np.cos(Y * 0.2)) > 0.25), MAW2)
    m.fill(mo & (x < 1.15) & (np.abs(y) < W * 0.5 * (1.2 - x)), DIM)
    m.fill(mo & (x < 0.85) & (np.abs(y) < W * 0.5 * (0.9 - x)), GLOW)
    m.fill(mo & (x < 0.45) & (np.abs(y) < W * 0.3), HOT)
    g = lambda a, b, c: np.array((SX + a * s, b * s, 24 + c * s))  # noqa: E731
    for sd in (-1, 1):
        for i in range(13):
            a = 0.62 + 2.08 * i / 12
            w = np.interp(a, xs, ws) * 0.88
            ln = (0.52 if i % 3 == 1 else 0.30) * (0.85 + 0.03 * i)
            k = 1.7 if i % 3 == 1 else 1.25
            tube(m, [g(a, sd * w, 0.08), g(a + 0.05, sd * w * 1.10, 0.10 + ln * 0.5), g(a - 0.07, sd * w * 0.98, 0.12 + ln)], [k, k * 0.8, 0.45], [BONE2, BONE, BONE], 10)
    return m


def tail(hot):
    """Runs out from the last length to a point, a fin above and below it. Drawn a little
    larger than it is made, for its sheet's sake."""
    m = Body(96, 52, 70)
    X, A, R = polar(m, 35.0)
    x = 45 - X
    t = np.clip(x / 88, 0, 1)
    N, f = bands(X, A, SEG, 0.4)
    top = (R0 * 0.62 * (1 - t) ** 0.9 + 0.9) * (0.98 + 0.05 * f)
    on = (x > 0) & (x < 88) & (R < top)
    hide(m, on, X, A, R, top, f, 88)
    X, Y, Z = m._grid()
    z = np.abs(Z - 35)
    base = R0 * 0.62 * (1 - t) ** 0.9
    h = 12 * (1 - t) ** 0.35 * np.clip((1 - t) * 6, 0, 1)
    ph = (x - z * 0.7) / 9.0
    ph = ph - np.floor(ph)
    ray = np.minimum(ph, 1 - ph) * 2
    e = h * (1 - 0.25 * np.sin(np.pi * ph))
    u = (z - base) / np.maximum(e, 0.1)
    fin = (x > 1) & (x < 88) & (u > -0.3) & (u < 1) & (np.abs(Y) < 1.3)
    cloth(m, fin & ~on, np.clip(u, 0, 1), ray, 77, hot)
    return m


def berg(no, small=False):
    """One of the game's asteroids, cast in ice (ice_rocks.py)."""
    r = 9.0 if small else 34.0
    b = r * 2.75
    m = Body(b, b, b)
    g = np.zeros(m.g.shape, np.uint16)
    mats = [V.M[q] for q in (ICE, ICE2, ICE5, ICE3)]
    ice_rocks.cast(g, np.array(g.shape) / 2.0, r * g.shape[0] / b, np.random.default_rng(700 + no), mats, kind=no)
    m.g[g > 0] = g[g > 0]
    return m


PARTS = {"ring_c0": lambda: ring("c", 0), "ring_c1": lambda: ring("c", 1), "ring_p0": lambda: ring("p", 0), "ring_p1": lambda: ring("p", 1),
         "ring_o0": lambda: ring("o", 0), "ring_o1": lambda: ring("o", 1), "ring_x": lambda: ring("x"), "neck": neck,
         "gill_l": lambda: gill(1), "gill_r": lambda: gill(-1), "skull": skull, "jaw": jaw, "tail_h": lambda: tail(True), "tail_c": lambda: tail(False)}
PARTS.update({"sail_%s%d" % (c, k): (lambda c=c, k=k: sail(c == "h", k)) for c in "hc" for k in (0, 1)})
PARTS.update({"vane_%s_%s" % (s, c): (lambda s=s, c=c: vane(1 if s == "l" else -1, c == "h")) for s in "lr" for c in "hc"})
PARTS.update({"berg_%d" % k: (lambda k=k: berg(k)) for k in range(6)})
PARTS.update({"chip_%d" % k: (lambda k=k: berg(k, True)) for k in range(3)})


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        m.soft = False
        m.book = "ringeel"
        if n.split("_")[0] in ("ring", "neck", "skull", "jaw", "tail", "berg", "chip"):
            m.extra["true_shade"] = True
        if n.split("_")[0] in ("sail", "vane", "gill", "berg", "chip"):
            one_piece(m.g)
        for ax in range(3):
            for side in (0, -1):
                if np.take(m.g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_dp_eel_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), flush=True)


if __name__ == "__main__":
    main()
