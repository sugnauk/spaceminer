"""The Ship eater, a giant jellyfish, in loose parts (godot/src/galaxy/deep/
eater_body.gd puts them together):

    bell_f, bell_b   its bell in two halves, the one you look through and the
                     one behind what is in it. x from its rim to its top; the
                     halves meet at the foot of bell_f and the top of bell_b
    lobe_0, _1       its stomach, left and right; lobe_x a burst one
    hub              where its mouth arms come together, under the bell
    long_a, long_b   an arm, its root and its tip (art/bent.gd bends them)
    mouth_0, _1      a frilled mouth arm, along y
    thin             a thread as long as an arm
    hair_0..2        a tuft of the threads round its rim, hanging along -x
    knot, knot_x     the light in an arm that you shoot at, and the stump
    grip             the end of an arm wound round a wreck
    glob, rag_0, _1  what it spits, and scraps of its skin

The bell is drawn as glass (voxel.gd `glass`): the less of the palette's metal
a colour has, the more of what is behind it shows. World voxels.

    python3 art/voxel/pipeline/giant_shipeater.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_leviathan import egg, tube
from giant_ray import Fine
from giant_worm import one_piece

R, H, LOW = 130.0, 146.0, 16.0          # the bell: half as wide as it is, how tall, how far its lobes hang
CELL = 1.2
RIBS = 24
LONG = 150.0                            # half an arm
MOUTH = 190.0
THIN = 170.0


def bell(front):
    m = Fine(H + LOW + 4, 2 * R + 6, R + 4, CELL)
    X, Y, Z = m._grid()
    z = Z if front else Z - (R + 4)
    x = X + (H + LOW + 4) / 2 - LOW - 2
    t = x / H
    n = noise3(m.g.shape, 13, 5)
    r, th = np.hypot(Y, z), np.arctan2(z, Y)
    f = np.abs(np.cos(th * RIBS / 2))
    k = np.clip(t, 0, 1)
    Ro = R * (1 - k ** 2.2) ** (1 / 2.2) * (1 - 0.06 * np.exp(-k / 0.08)) - np.where(t < 0, (t * H) ** 2 * 0.045, 0)
    Ro = Ro * (1 + 0.045 * (f - 0.6) * np.clip((1 - t) * 2.5, 0, 1))
    hang = -LOW * (1 - 0.95 * (1 - np.abs(np.cos(th * RIBS / 2 + math.pi / 2)) ** 0.7))       # its lobes, between the ribs
    slope = k ** 1.2 / np.maximum((1 - k ** 2.2) ** (1 - 1 / 2.2), 0.06) * R / H
    thick = 3.4 * np.sqrt(1 + np.minimum(slope ** 2, 40))
    on = (r < Ro) & (r > Ro - thick) & (x > hang) & (t < 1)
    q = np.clip(t * 1.05 + (n - 0.5) * 0.3, 0, 0.999)
    for i, c in enumerate(("je_skin", "je_skin2", "je_skin3", "je_skin4")):
        m.fill(on & (q >= i / 4) & (q < (i + 1) / 4), c)
    m.fill(on & (n > 0.72), "je_skin2")
    w = np.arccos(np.clip(f, 0, 1)) * 2 / RIBS * r                             # how far from the nearest rib
    m.fill(on & (w < 2.6 * (1.15 - 0.75 * t)), "je_rib" if front else "je_rib2")
    m.fill(on & (np.abs(t - 0.10) < 0.012), "je_rib2")
    m.fill(on & (x < hang + 4.2), "je_bead")
    m.fill(on & (x < hang + 2.0) & (n > 0.5), "je_lamp")
    return m


def lobe(no, dead=False):
    """Folds of stomach, the brightest in four horseshoes; it lies along y, x to the top."""
    s = -1 if no == 0 else 1
    m = Fine(96, 104, 58, 0.95)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 16, 20 + no), noise3(m.g.shape, 5, 30 + no)
    d = np.sqrt((X / 42) ** 2 + (Y / 47) ** 2 + ((Z - 27) / 25) ** 2) + 0.30 * (n - 0.5) + 0.10 * (q - 0.5)
    fold = np.abs(np.sin(X * 0.13 + 2.6 * n + Y * 0.05) * np.cos(Y * 0.10 - 2.0 * n))
    on = d < 0.92 - 0.10 * (fold < 0.16)
    if dead:
        on &= d > 0.60
        on &= n < 0.60
        m.fill(on, "je_dead")
        m.fill(on & (q > 0.60), "je_dead2")
        m.fill(on & (q < 0.30), "je_arm2")
        return m
    m.fill(on, "je_gut")
    m.fill(on & (fold > 0.30), "je_gut2")
    m.fill(on & (fold > 0.68), "je_glow")
    m.fill(on & (fold < 0.10), "je_arm2")
    for a0, cx in ((0.2, 14), (0.2, -20)):
        P = [(cx + 13 * math.cos(v) * 1.0, s * 6 + 25 * math.sin(v) * 1.0, 45 + 3 * math.cos(v)) for v in np.linspace(-2.3 + a0, 2.3 + a0, 12)]
        tube(m, P, [3.0, 5, 6, 6.6, 7, 7, 7, 7, 6.6, 6, 5, 3.0], "je_glow", 50)
        tube(m, [(a, b, c + 3.2) for a, b, c in P], [1, 2, 2.8, 3.2, 3.6, 3.6, 3.6, 3.6, 3.2, 2.8, 2, 1], "je_hot", 50)
    return m


def hub():
    m = Fine(64, 84, 74, 0.9)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 12, 7), noise3(m.g.shape, 4, 8)
    a = np.arctan2(Z - 36, Y)
    r = np.hypot(Y, Z - 36)
    ro = np.interp(X, (-32, -18, 0, 18, 32), (16, 27, 33, 38, 30)) * (1 + 0.12 * np.cos(a * 8 + X * 0.05))
    on = (r < ro + 4 * (n - 0.5)) & (np.abs(X) < 31)
    m.fill(on, "je_flesh")
    m.fill(on & (n > 0.58), "je_flesh2")
    m.fill(on & (n < 0.36), "je_flesh3")
    m.fill(on & (np.cos(a * 8 + X * 0.05) < -0.72), "je_gut")
    m.fill(on & (r < 15) & (X < -20), "je_glow")
    return m


def long(half):
    """An arm: dark, ringed, a row of small red lights along its upper side."""
    L = LONG * 2
    m = Fine(26, LONG + 4, 24, 0.72)
    X, Y, Z = m._grid()
    Y = Y + (half - 0.5) * LONG
    t = np.clip((Y + L / 2) / L, 0, 1)
    r = np.interp(t, (0, 0.12, 0.5, 0.88, 1), (9.6, 8.0, 6.0, 3.6, 0.9))
    n, q = noise3(m.g.shape, 9, 40 + half), noise3(m.g.shape, 3.4, 44 + half)
    ring = np.sin(Y * 1.15)
    rad = np.hypot(X, Z - 11)
    on = (np.abs(Y) < L / 2) & (rad < r + 0.55 * ring + 0.8 * (q - 0.5))
    m.fill(on, "je_arm")
    m.fill(on & (n > 0.58), "je_arm3")
    m.fill(on & (n < 0.38), "je_arm2")
    m.fill(on & (ring < -0.72), "je_arm2")
    m.fill(on & (Z < 11) & (np.abs(X) < r * 0.62) & (ring > 0.1), "je_flesh2")          # suckers' side
    for i in range(int(L / 17)):
        y = -L / 2 + 14 + i * 17
        if abs(y - (half - 0.5) * LONG) < LONG / 2 + 3:
            u = float(np.interp((y + L / 2) / L, (0, 0.12, 0.5, 0.88, 1), (9.6, 8.0, 6.0, 3.6, 0.9)))
            for s in (-1, 1):
                egg(m, (s * u * 0.52, y - (half - 0.5) * LONG, 11 + u * 0.80), (u * 0.34, u * 0.42, u * 0.36), "je_lamp" if (i + (s > 0)) % 3 else "je_bead")
    return m


def mouth(no):
    """A ribbon with a thick middle and an edge that ruffles."""
    L = MOUTH
    m = Fine(66, L + 4, 40, 0.86)
    X, Y, Z = m._grid()
    t = np.clip((Y + L / 2) / L, 0, 1)
    n, q = noise3(m.g.shape, 10, 50 + no), noise3(m.g.shape, 3, 52 + no)
    r = np.interp(t, (0, 0.25, 0.7, 1), (10, 9, 5.5, 1.2))
    on = (np.abs(Y) < L / 2) & (np.hypot(X, Z - 19) < r + 1.6 * (n - 0.5))
    m.fill(on, "je_flesh")
    m.fill(on & (n > 0.58), "je_flesh2")
    m.fill(on & (n < 0.38), "je_flesh3")
    W = np.interp(t, (0, 0.12, 0.45, 0.8, 1), (8, 24, 28, 17, 2)) * (0.86 + 0.14 * np.sin(Y * 0.41 + no * 2 + (X > 0) * 1.4))
    a = np.abs(X) / np.maximum(W, 1)
    z = 19 + (a ** 1.4) * 13 * np.sin(Y * 0.34 + no * 1.7 + (X > 0) * 2.1) + a * 3 * np.sin(Y * 0.9)
    frill = (np.abs(Y) < L / 2) & (a < 1) & (np.abs(Z - z) < 1.7 + 1.0 * (1 - a))
    m.fill(frill, "je_flesh2", only_empty=True)
    m.fill(frill & (a > 0.45) & (np.hypot(X, Z - 19) > r), "je_frill2")
    m.fill(frill & (a > 0.74), "je_frill")
    m.fill(frill & (a > 0.90) & (q > 0.56), "je_bead")
    return m


def thin():
    L = THIN
    m = Fine(9, L + 4, 9, 0.62)
    X, Y, Z = m._grid()
    t = np.clip((Y + L / 2) / L, 0, 1)
    r = 2.7 - 1.9 * t + 0.35 * np.sin(Y * 0.8)
    on = (np.abs(Y) < L / 2) & (np.hypot(X, Z - 4.4) < r)
    m.fill(on, "je_arm3")
    m.fill(on & (np.sin(Y * 0.27) > 0.86), "je_lamp")
    return m


def hair(no):
    L = (74.0, 96.0, 60.0)[no]
    m = Fine(L + 4, 42, 16, 0.72)
    r = np.random.default_rng(70 + no)
    for i in range(6):
        y, z, l, p = -17 + i * 6.8, 8 + r.uniform(-4, 4), L * r.uniform(0.62, 1.0), r.uniform(0, 6)
        P = [(L / 2 - l * v, y + 3.0 * math.sin(v * 7 + p) * (0.3 + v), z + 2.4 * math.cos(v * 6 + p)) for v in np.linspace(0, 1, 12)]
        tube(m, P, [1.5, 1.45, 1.4, 1.3, 1.25, 1.2, 1.1, 1.0, 0.95, 0.85, 0.75, 0.6], "je_thread" if i % 3 else "je_thread2", 40)
        egg(m, P[-1], (1.5, 1.5, 1.5), "je_bead")
    return m


def knot(dead):
    """A swelling right round an arm, lying along y."""
    m = Fine(42, 48, 42, 0.72)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 8, 80), noise3(m.g.shape, 3.4, 81)
    z = Z - 21
    a = np.arctan2(z, X)
    r = np.hypot(X, z)
    ro = 19 * np.sqrt(np.clip(1 - (Y / 23) ** 2, 0, 1)) + 1.6 * (n - 0.5)
    rib = np.cos(a * 5) > 0.55 - 0.012 * np.abs(Y)
    if dead:
        on = (r < ro * 0.62) & (n < 0.62)
        m.fill(on, "je_dead")
        m.fill(on & (q > 0.58), "je_dead2")
        return m
    on = r < ro + 1.6 * rib
    m.fill(on, "je_lamp")
    m.fill(on & (q > 0.50), "je_fire")
    m.fill(on & (np.abs(Y) < 11) & (np.cos(a * 5) < -0.35), "je_hot")
    m.fill(on & rib, "je_arm")
    m.fill(on & rib & (n > 0.56), "je_arm3")
    m.fill(on & (np.abs(Y) > 18.5), "je_arm2")
    return m


def grip():
    """The end of an arm wound round a wreck that lies along x: what shows of it from above."""
    m = Fine(84, 100, 54, 0.8)
    for i in range(3):
        P = [(-26 + 24 * i + 9 * v, 43 * math.sin(v * 1.62), 46 * math.cos(v * 1.62) - 1) for v in np.linspace(-1, 1, 14)]
        r = (7.2, 6.2, 4.8)[i]
        tube(m, P, [r] * 14, "je_arm", 60)
        tube(m, [(a - r * 0.55, b, c - 1.5) for a, b, c in P], [r * 0.6] * 14, "je_arm2", 60)
        tube(m, [(a + r * 0.45, b * 1.01, c + 0.8) for a, b, c in P], [r * 0.6] * 14, "je_arm3", 60)
        for k in range(2, 12, 3):
            a, b, c = P[k]
            egg(m, (a, b * 1.10, c * 1.10 + 1.5), (2.4, 2.6, 2.4), "je_lamp" if (k + i) % 2 else "je_bead")
    return m


def glob():
    m = Fine(22, 22, 20, 0.8)
    n = noise3(m.g.shape, 5, 90)
    X, Y, Z = m._grid()
    d = np.sqrt(X ** 2 + Y ** 2 + (Z - 10) ** 2) + 3.4 * (n - 0.5)
    m.fill(d < 8.6, "je_gut2")
    m.fill((d < 8.6) & (n > 0.52), "je_glow")
    m.fill((d < 8.6) & (n > 0.66), "je_hot")
    return m


def rag(no):
    m = Fine(30, 24, 14, 0.8)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 95 + no)
    a = np.arctan2(Y, X)
    on = (np.hypot(X, Y * 1.2) < 11 + 3 * np.sin(a * (3 + no) + no) + 3 * (n - 0.5)) & (np.abs(Z - 6 - 0.03 * X * Y) < 1.5)
    m.fill(on, "je_skin")
    m.fill(on & (n > 0.55), "je_skin3")
    m.fill(on & (np.abs(Y - 2) < 1.2), "je_rib")
    return m


PARTS = {"bell_f": lambda: bell(True), "bell_b": lambda: bell(False), "lobe_0": lambda: lobe(0), "lobe_1": lambda: lobe(1), "lobe_x": lambda: lobe(1, True), "hub": hub,
         "long_a": lambda: long(0), "long_b": lambda: long(1), "mouth_0": lambda: mouth(0), "mouth_1": lambda: mouth(1), "thin": thin,
         "hair_0": lambda: hair(0), "hair_1": lambda: hair(1), "hair_2": lambda: hair(2), "knot": lambda: knot(False), "knot_x": lambda: knot(True),
         "grip": grip, "glob": glob, "rag_0": lambda: rag(0), "rag_1": lambda: rag(1)}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        m.book = "shipeater"
        if n.split("_")[0] in ("lobe", "hub", "knot"):
            m.extra["true_shade"] = True
        if n in ("bell_f", "bell_b", "hub", "lobe_0", "lobe_1"):
            one_piece(m.g)
        m.export("vx_dp_eater_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), flush=True)


if __name__ == "__main__":
    main()
