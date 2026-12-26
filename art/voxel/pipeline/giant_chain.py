"""The Chain, a jellyfish that is a hundred of them on one long body, in loose
parts (godot/src/galaxy/deep/chain_body.gd puts them together):

    bell             the near half of a small bell. x from its rim to its top
    gut, gut_hot     what glows in one, pink or pale; gut_x a burst one
    sting_0, _1      what hangs under a bell, along x: four threads with beads;
                     sting_x the same, dead
    stem             a length of its body, along y (art/bent.gd bends it)
    tuft_0, _1       a length of its tail with seven little bells round it, along y
    head_f, head_b   its one great bell in two halves, as the Ship eater's
    heart, heart_x   what glows in that, and burst
    collar           where the body comes into the great bell
    finger           one of the arms in its mouth, along y (bent)
    pearl            a drop of light, what it spits and what it gives
    rag_0, _1        scraps of its skin

The bells are drawn as glass (voxel.gd `glass`). World voxels.

    python3 art/voxel/pipeline/giant_chain.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import noise3
from giant_leviathan import egg, tube
from giant_ray import Fine
from giant_worm import one_piece
from voxlib import M

SKINS = ("ch_skin", "ch_skin2", "ch_skin3", "ch_skin4")
STEM = 200.0
FINGER = 150.0
STING = 112.0


def shell(R, H, low, cell, ribs, front, thick, ribw, seed):
    m = Fine(H + low + 4, 2 * R + 6, R + 4, cell)
    X, Y, Z = m._grid()
    z = Z if front else Z - (R + 4)
    x = X + (H + low + 4) / 2 - low - 2
    t = x / H
    n = noise3(m.g.shape, 13, seed)
    r, th = np.hypot(Y, z), np.arctan2(z, Y)
    f = np.abs(np.cos(th * ribs / 2))
    k = np.clip(t, 0, 1)
    Ro = R * (1 - k ** 2.1) ** (1 / 2.1) * (1 - 0.13 * np.exp(-k / 0.10)) - np.where(t < 0, (t * H) ** 2 * 0.03, 0)      # drawn in at its mouth
    Ro = Ro * (1 + 0.05 * (f - 0.6) * np.clip((1 - t) * 2.5, 0, 1))
    hang = -low * np.abs(np.sin(th * ribs / 2)) ** 0.7
    slope = k ** 1.1 / np.maximum((1 - k ** 2.1) ** (1 - 1 / 2.1), 0.06) * R / H
    wall = thick * np.sqrt(1 + np.minimum(slope ** 2, 40))
    on = (r < Ro) & (r > Ro - wall) & (x > hang) & (t < 1)
    q = np.clip(t + (n - 0.5) * 0.4, 0, 0.999)
    for i, c in enumerate(SKINS):
        m.fill(on & (q >= i / 4) & (q < (i + 1) / 4), c)
    w = np.arccos(np.clip(f, 0, 1)) * 2 / ribs * r
    m.fill(on & (w < ribw * (1.15 - 0.7 * t)), "ch_rib" if front else "ch_rib2")
    great = R > 100                                       # its lip is thicker, and pale all the way round
    m.fill(on & (x < hang + (9.0 if great else low * 0.55 + 1.5)) & (n > (0.12 if great else 0.40)), "ch_pale")
    return m


def gut(hot, dead=False):
    m = Fine(44, 38, 36, 0.85)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 9, 11 + hot), noise3(m.g.shape, 3.4, 14 + hot)
    z = Z - 18
    d = np.sqrt((X / 19) ** 2 + (Y / 15.5) ** 2 + (z / 15.5) ** 2) + 0.24 * (n - 0.5)
    fold = np.abs(np.cos(np.arctan2(z, Y) * 4 + X * 0.06))
    on = d < 0.95 - 0.07 * (fold < 0.25)
    if dead:
        on &= (d > 0.55) & (n < 0.62)
        m.fill(on, "ch_dead")
        m.fill(on & (q > 0.6), "ch_dead2")
        return m
    m.fill(on, "ch_glow" if hot else "ch_gut2")
    m.fill(on & (fold > (0.30 if hot else 0.45)), "ch_hot" if hot else "ch_gut")
    core = np.sqrt(((X - 1) / 8) ** 2 + (Y / 6) ** 2) < 1
    m.fill(on & core & (z > 6), "ch_hot" if hot else "ch_glow")
    return m


def sting(no, dead=False):
    """Threads that hang from the body, their root glowing between two flaps."""
    L = STING
    m = Fine(L + 6, 66, 34, 0.85)
    X, Y, Z = m._grid()
    r = np.random.default_rng(30 + no)
    x0 = -L / 2
    for i in range(4):
        y0, side, z0 = -12 + i * 8, r.uniform(-15, 15) + (i - 1.5) * 8, 17 + r.uniform(-3, 3)
        l = L * (1.0 if i == no + 1 else r.uniform(0.58, 0.92))
        P = [(x0 + 2 + l * v, np.clip(y0 + side * v * v + 7.0 * math.sin(v * 6.5 + i * 1.7 + no) * v, -29, 29), np.clip(z0 + 6 * math.sin(v * 5 + i * 2.1) * v, 4, 30)) for v in np.linspace(0, 1, 14)]
        tube(m, P, [2.5, 2.3, 2.1, 2.0, 1.9, 1.8, 1.7, 1.6, 1.5, 1.4, 1.3, 1.2, 1.1, 1.0], ("ch_dead2" if dead else "ch_th2" if i % 2 else "ch_th"), 44)
        if not dead:
            for k in (5, 8, 11, 13):
                egg(m, P[k], (2.5, 2.5, 2.5), "ch_bead")
    if not dead:
        for s in (-1, 1):
            d = np.sqrt(((X - x0 - 13) / 13) ** 2 + ((Y - s * (8 + (X - x0) * 0.45)) / 5) ** 2 + ((Z - 15) / 5) ** 2)
            m.fill(d < 1, "ch_leaf2" if s > 0 else "ch_leaf")
        egg(m, (x0 + 10, 0, 17), (10, 7.5, 7.5), "ch_gut")
        egg(m, (x0 + 11, 0, 21), (6.5, 4.2, 4.8), "ch_hot")
    return m


def stem():
    """Its body, swollen between one bell and the next."""
    L = STEM
    m = Fine(32, L + 4, 32, 0.9)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 9, 40), noise3(m.g.shape, 3.6, 41)
    a = np.arctan2(Z - 16, X)
    ro = 11.5 + 1.3 * np.cos(Y / L * math.tau * 6) + 1.5 * (n - 0.5)
    on = (np.abs(Y) < L / 2) & (np.hypot(X, Z - 16) < ro)
    m.fill(on, "ch_stem")
    m.fill(on & (n > 0.56), "ch_stem2")
    m.fill(on & (n < 0.38), "ch_stem3")
    m.fill(on & (np.cos(a * 3 + Y * 0.10) > 0.93), "ch_th2")
    return m


def tuft(no):
    """Little bells crowded round a length of tail, each open at its mouth so that its light shows."""
    L = 78.0
    m = Fine(84, L + 6, 60, 0.95)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 50 + no)
    m.fill((np.abs(Y) < L / 2) & (np.hypot(X, Z - 26) < 5.5 + 2 * (n - 0.5)), "ch_stem")
    for i in range(7):
        a = i * 2.4 + no * 0.9
        u = np.array((math.cos(a), 0.30 * math.sin(i * 1.7), abs(math.sin(a)) * 0.9 + 0.12))
        u /= np.linalg.norm(u)
        R = 10.5 + 2.6 * math.sin(i * 2.3 + no)
        c = np.array((0, -L / 2 + 9 + i * 10, 26)) + u * 10
        px, py, pz = X - c[0], Y - c[1], Z - c[2]
        x = px * u[0] + py * u[1] + pz * u[2]
        r = np.sqrt(np.maximum(px ** 2 + py ** 2 + pz ** 2 - x ** 2, 0))
        t = np.clip(x / (R * 1.5), 0, 1)
        Ro = R * np.sqrt(1 - t ** 2.2)
        on = (x > 0) & (x < R * 1.5) & (r < Ro)
        rib = np.cos(np.arctan2(py * u[2] - pz * u[1], px * u[1] - py * u[0] + 1e-6) * 5) > 0.72
        m.fill(on & (r > Ro - 1.6) & (rib | (n < 0.30) | (x < 2.4)), "ch_skin4" if i % 2 else "ch_skin")
        m.fill(on & (np.sqrt(((x - R * 0.72) / (R * 0.62)) ** 2 + (r / (R * 0.66)) ** 2) < 1), "ch_gut" if (i + no) % 3 else "ch_glow")
        m.fill(on & (np.sqrt(((x - R * 0.85) / (R * 0.45)) ** 2 + (r / (R * 0.42)) ** 2) < 1), "ch_hot")
        tip = c - u * R * 0.9 + np.array((3 * math.sin(i), 4 * math.cos(i * 2), 0))
        m.bar(c, tip, 0.9, "ch_th2")
        egg(m, tip, (1.9, 1.9, 1.9), "ch_bead")
    return m


def heart(dead=False):
    """Hot where you look into its mouth (-x), duller behind."""
    m = Fine(104, 96, 90, 1.0)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 15, 60), noise3(m.g.shape, 5, 61)
    z = Z - 45
    d = np.sqrt((X / 48) ** 2 + (Y / 43) ** 2 + (z / 43) ** 2) + 0.28 * (n - 0.5) + 0.08 * (q - 0.5)
    fold = np.abs(np.cos(np.arctan2(z, Y) * 5 + X * 0.05 + 2 * n))
    on = d < 0.95 - 0.06 * (fold < 0.2)
    if dead:
        on &= (d > 0.6) & (n < 0.6)
        m.fill(on, "ch_dead")
        m.fill(on & (q > 0.58), "ch_dead2")
        return m
    m.fill(on, "ch_gut2")
    m.fill(on & (fold > 0.38), "ch_gut")
    m.fill(on & (X < -4) & (fold > 0.62), "ch_glow")
    m.fill(on & (np.hypot(Y, z) < 20 + 6 * (n - 0.5)) & (X < 6), "ch_hot")
    m.fill(on & (z > 26) & (np.hypot(X + 8, Y) < 17), "ch_glow")
    m.fill(on & (z > 26) & (np.hypot(X + 8, Y) < 9), "ch_hot")
    return m


GOLD = {"ch_gut2": "ch_gold2", "ch_gut": "ch_gold", "ch_glow": "ch_gold", "ch_hot": "ch_gold3"}


def gold(m):
    """The same, to be shot: gold where it was pink."""
    was = m.g.copy()
    for a, b in GOLD.items():
        m.g[was == M[a]] = M[b]
    return m


def collar():
    m = Fine(70, 60, 58, 0.95)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 11, 65)
    a = np.arctan2(Z - 29, Y)
    ro = np.interp(X, (-34, -10, 16, 34), (26, 20, 14, 11)) * (1 + 0.10 * np.cos(a * 7 + X * 0.06))
    on = (np.hypot(Y, Z - 29) < ro + 3 * (n - 0.5)) & (np.abs(X) < 34)
    m.fill(on, "ch_stem")
    m.fill(on & (n > 0.56), "ch_stem2")
    m.fill(on & (n < 0.38), "ch_stem3")
    m.fill(on & (np.cos(a * 7 + X * 0.06) > 0.86), "ch_th2")
    return m


def finger():
    """Two arms from one root, the second shorter; each ends in a white light."""
    L = FINGER
    m = Fine(52, L + 4, 28, 0.85)
    X, Y, Z = m._grid()
    Y = -Y                                                 # (bent() lays a model down from its far end)
    n = noise3(m.g.shape, 9, 70)
    for s, l in ((-1, 1.0), (1, 0.78)):
        t = np.clip((Y + L / 2) / (L * l), 0, 1)
        x = X - s * (3 + 17 * t ** 1.3 + 3 * np.sin(t * 8 + s))
        z = Z - 14 - s * 3 * np.sin(t * 6)
        a = np.arctan2(z, x)
        ro = np.interp(t, (0, 0.3, 0.8, 0.93, 0.965, 1), (8.2, 7.4, 3.9, 2.7, 5.2, 2.0)) + 1.1 * (n - 0.5)
        on = (np.abs(Y) < L / 2) & (Y + L / 2 < L * l) & (np.hypot(x, z) < ro)
        m.fill(on, "ch_stem")
        m.fill(on & (n > 0.54), "ch_stem2")
        m.fill(on & (n < 0.36), "ch_stem3")
        m.fill(on & (np.cos(a * 3 + Y * 0.07) > 0.90), "ch_th2")
        m.fill(on & (t > 0.93), "ch_tip")
    return m


def pearl():
    m = Fine(22, 22, 20, 0.8)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 80)
    d = np.sqrt(X ** 2 + Y ** 2 + (Z - 10) ** 2) + 2.0 * (n - 0.5)
    m.fill(d < 8.8, "ch_gut")
    m.fill((d < 8.8) & (n > 0.42), "ch_glow")
    m.fill((d < 8.8) & (n > 0.56), "ch_hot")
    return m


def rag(no):
    m = Fine(30, 24, 14, 0.8)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 95 + no)
    a = np.arctan2(Y, X)
    on = (np.hypot(X, Y * 1.2) < 11 + 3 * np.sin(a * (3 + no) + no) + 3 * (n - 0.5)) & (np.abs(Z - 6 - 0.03 * X * Y) < 1.5)
    m.fill(on, "ch_skin2")
    m.fill(on & (n > 0.55), "ch_skin4")
    m.fill(on & (np.abs(Y - 2) < 1.2), "ch_rib")
    return m


PARTS = {"bell": lambda: shell(40, 47, 6, 0.85, 10, True, 2.0, 1.5, 3), "gut": lambda: gut(0), "gut_hot": lambda: gut(1), "gut_x": lambda: gut(0, True),
         "sting_0": lambda: sting(0), "sting_1": lambda: sting(1), "sting_x": lambda: sting(0, True), "stem": stem, "tuft_0": lambda: tuft(0), "tuft_1": lambda: tuft(1),
         "head_f": lambda: shell(130, 150, 18, 1.26, 18, True, 3.4, 2.4, 5), "head_b": lambda: shell(130, 150, 18, 1.26, 18, False, 3.4, 2.4, 5),
         "heart": heart, "gut_au": lambda: gold(gut(0)), "heart_au": lambda: gold(heart()), "heart_x": lambda: heart(True), "collar": collar, "finger": finger, "pearl": pearl, "rag_0": lambda: rag(0), "rag_1": lambda: rag(1)}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        m.book = "chain"
        if n.split("_")[0] in ("gut", "heart", "tuft"):
            m.extra["true_shade"] = True
        if n in ("bell", "head_f", "head_b", "heart", "gut", "gut_hot", "gut_au", "heart_au", "collar"):
            one_piece(m.g)
        m.export("vx_dp_chain_" + n, blend=slow, preview=slow)
        if n == "pearl":
            m.export("vx_find_chainpearl", blend=slow, preview=slow)              # the one you carry off
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), flush=True)


if __name__ == "__main__":
    main()
