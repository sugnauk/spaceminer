"""Galaxy at Large: the desert relay of the main story, act 2, where the
stolen song wakes a Great worm (planets/giants/relay_hunt.gd).

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/singing_relay.py [piece ...]

| Model | What |
|---|---|
| vx_rl_mast, _x | a miners' radio mast with Vharr growth up its legs; bent off short |
| vx_rl_dish, _x | its dish, held open by bone claws (stands on the mast, turns); fallen in the sand |
| vx_rl_throat, _x | a grown throat that passes the song on: a ribbed stalk and a trumpet; the stump of one |
| vx_rl_horn | the trumpet of a broken one, lying there |
| vx_rl_cradle | the claw at the foot of the mast that holds the shard |
| vx_rl_shard | the shard of Oruun glass their copy is sung from |

Everything Vharr here is dark hide in few tones, long lines, pale chipped
bone and one red light; no two claws alike.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V, noise3  # noqa: E402

HIDE, HIDE2, RIM = "red_dark", "umbra_black", "umbra_black2"
FLESH, BONE, BONE2 = "red2", "ivory2", "fabric_oat2"
MAST_H = 70.0                    # where the dish stands on it


def limb(m, pts, rs, mat, n=26):
    """A smooth taper through the points; mat may be a list, root to tip."""
    pts = np.asarray(pts, float)
    t = np.linspace(0, len(pts) - 1, n)
    q = np.stack([np.interp(t, range(len(pts)), pts[:, k]) for k in range(3)], 1)
    for _ in range(3):
        q[1:-1] = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
    r = np.interp(t, range(len(pts)), rs)
    for i in range(n - 1):
        m.bar(q[i], q[i + 1], r[i], mat if isinstance(mat, str) else mat[int(i / (n - 1) * len(mat))], r2=r[i + 1])
    return q, r


def claw(m, a, b, bend, r, seed, cut=1.0):
    """A bone thorn from a to b; cut < 1 is a snapped one."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    mid = (a + b) / 2 + np.asarray(bend, float)
    e = a + (b - a) * cut
    mid = a + (mid - a) * cut
    limb(m, [a, mid, e], [r, r * 0.75, 0.5 if cut >= 1 else r * 0.5], [BONE2, BONE, BONE], 14)
    if cut < 1:
        rng = np.random.default_rng(seed)
        for _ in range(3):
            o = rng.normal(0, r * 0.3, 3)
            m.bar(e + o, e + o + (e - mid) * rng.uniform(0.1, 0.3), r * 0.25, BONE2, r2=0.3)


def weather(m, seed):
    """Dark patches in the hide, sand in the low folds, chipped bone."""
    n = noise3(m.g.shape, 9, seed)
    n2 = noise3(m.g.shape, 4, seed + 1)
    Z = m._grid()[2]
    hide = m.g == V.M[HIDE]
    m.fill(hide & (n > 0.56), HIDE2)
    m.fill(np.isin(m.g, [V.M[HIDE], V.M[HIDE2]]) & (Z < 1.5 + 5 * n) & (n2 > 0.55), "ter_dirt2")
    m.fill(np.isin(m.g, [V.M[BONE]]) & (n2 > 0.62), BONE2)
    steel = np.isin(m.g, [V.M["steel2"], V.M["steel"]])
    m.fill(steel & (n > 0.6), "rusty")
    m.fill(steel & (n2 > 0.72), "gunmetal")


def root(m, seed, a0, turns, z1, r0, reach, legs=0.0):
    """A root out of the sand and up round the mast."""
    rng = np.random.default_rng(seed)
    pts, rs = [], []
    pts.append((math.cos(a0 - 0.5) * (reach + 5), math.sin(a0 - 0.5) * (reach + 5), 0.0))
    rs.append(r0 * 1.15)
    for i in range(7):
        k = i / 6.0
        a = a0 + turns * k * math.tau
        rad = reach + (5.5 - reach) * k ** 0.9 + rng.uniform(-0.8, 0.8)
        pts.append((math.cos(a) * rad, math.sin(a) * rad, 3 + (z1 - 3) * k))
        rs.append(r0 * (1 - 0.72 * k))
    q, r = limb(m, pts, rs, HIDE, 60)
    for i in range(8, 58, 1):                                        # a lit vein down its outer side
        if i % 9 < 6:
            o = np.array([q[i][0], q[i][1], 0.0])
            o /= max(1e-6, np.linalg.norm(o))
            m.dot(*(q[i] + o * r[i] * 0.95), "red_glow" if i % 9 in (2, 3) else "red_glow_dim", 0.62)
    for i in range(6, 56, 7):                                        # thorns, none like the last
        o = np.array([q[i][0], q[i][1], 0.0])
        o /= max(1e-6, np.linalg.norm(o))
        o = o + rng.normal(0, 0.35, 3) + np.array([0, 0, 0.5])
        claw(m, q[i] + o * r[i] * 0.6, q[i] + o * (r[i] + rng.uniform(2.5, 6.0)), (0, 0, rng.uniform(0.4, 1.6)), 1.0, seed + i, 1.0 if rng.random() > 0.25 else 0.55)


def frame(m, z0, z1, w0, w1, top_open=False, bend=(0, 0)):
    """A lattice of four legs, narrowing, with braces that zigzag."""
    def at(k, z):
        t = (z - z0) / (z1 - z0)
        w = w0 + (w1 - w0) * t
        x, y = [(-1, -1), (1, -1), (1, 1), (-1, 1)][k]
        return np.array([x * w + bend[0] * t * t, y * w + bend[1] * t * t, z])
    zs = np.linspace(z0, z1, 6)
    for k in range(4):
        for a, b in zip(zs, zs[1:]):
            m.bar(at(k, a), at(k, b), 1.15, "steel")
    for i, (a, b) in enumerate(zip(zs, zs[1:])):
        for k in range(4):
            j = (k + 1) % 4
            m.bar(at(k, b), at(j, b), 0.7, "steel2")
            m.bar(at(k if i % 2 else j, a), at(j if i % 2 else k, b), 0.6, "steel2")


def mast(broken=False):
    m = V.Model(52, 52, 74 if not broken else 50)
    X, Y, Z = m._grid()
    q = np.hypot(X / 17.0, Y / 15.0)
    m.fill((q < 1) & (Z < 2.0), "ter_conc2")
    m.fill((q < 1) & (Z >= 1.5) & (Z < 2.0) & (q > 0.9), "hazard")
    m.fill((q < 1) & (q > 0.9) & (Z >= 1.5) & (Z < 2) & (np.sin(np.arctan2(Y, X) * 14) > 0), "hazard_k")
    if not broken:
        frame(m, 2, MAST_H, 9.5, 3.4)
        m.block(-4.4, -4.4, MAST_H - 1.5, 4.4, 4.4, MAST_H + 1, "gunmetal", top="steel2")
        m.sag((5, 3, 64), (9, 8, 10), 5, 0.55, "hazard_k")
        m.sag((-5, 3, 58), (-8, 8, 8), 7, 0.55, "copper")
    else:
        frame(m, 2, 30, 9.5, 7.0, bend=(5, -3))
        for k, (a, b) in enumerate((((11, 4, 30), (17, 8, 42)), ((-1, 4, 30), (-3, 9, 37)), ((11, -9, 30), (19, -8, 34)), ((-1, -9, 30), (3, -8, 45)))):
            m.bar(a, b, 1.0, "steel", r2=0.6)
            m.bar(b, (np.array(b) + [2.5, 1, 1.5 - k]), 0.5, "steel2", r2=0.3)
        m.sag((9, 4, 29), (12, 14, 2), 3, 0.55, "hazard_k")
    # the miners' own box of switches, long dead, and their sign
    m.block(-16, 3.5, 2, -9.5, 9.5, 11, "opt_yellow2", r=0.8, top="opt_yellow")
    m.box(-15, 9.0, 5, -10.5, 9.6, 9.5, "gunmetal2")
    m.dot(-14, 9.8, 8.4, "lamp_red_dim" if broken else "lamp_red", 0.6)
    m.box(-12.6, 9.4, 6.2, -11.2, 9.9, 8.8, "steel2")
    if not broken:
        root(m, 11, 0.7, 1.15, 66, 3.4, 16)
        root(m, 23, 3.0, 0.9, 50, 2.9, 15)
        root(m, 37, 4.9, 1.0, 40, 2.6, 17)
    else:
        root(m, 11, 0.7, 0.5, 26, 3.4, 16)
        root(m, 23, 3.0, 0.45, 20, 2.9, 15)
        root(m, 37, 4.9, 0.3, 13, 2.6, 17)
        m.g[np.isin(m.g, [V.M["red_glow"], V.M["red_glow_dim"]])] = V.M[FLESH]
    weather(m, 5)
    return m


def bowl(m, c, n, r, depth):
    """A dish: a shell round the axis n from c, metal outside, dark inside."""
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = np.asarray(n, float) / np.linalg.norm(n)
    dx, dy, dz = X - c[0], Y - c[1], Z - c[2]
    h = dx * n[0] + dy * n[1] + dz * n[2]
    rad = np.sqrt(np.maximum(dx * dx + dy * dy + dz * dz - h * h, 0))
    want = depth * (rad / r) ** 2
    lip = noise3(m.g.shape, 7, 61)
    on = (rad < r * (0.93 + 0.1 * lip)) & (h > want - 1.3) & (h < want + 0.5)
    m.fill(on, "steel2")
    m.fill(on & (h > want - 0.1), "gunmetal2")
    ang = np.arctan2(dy - n[1] * h, dx - n[0] * h)
    m.fill(on & (np.abs(np.sin(ang * 5)) < 0.1) & (rad > 2), "steel")
    m.fill(on & (np.abs(rad - r * 0.55) < 0.45), "red_glow_dim")
    m.fill(on & (rad > r * 0.9), "steel")
    return n


def dish(broken=False):
    m = V.Model(52, 52, 46)
    c = np.array([0.0, 0.0, 12.0]) if not broken else np.array([0.0, 2.0, 7.0])
    n = np.array([0.0, 0.66, 0.75]) if not broken else np.array([0.35, 0.25, 0.9])
    if not broken:
        m.bar((0, 0, 0), (0, -2, 11), 2.6, "gunmetal")
        m.bar((-4, -1, 4), (4, -1, 4), 1.4, "steel2")
    n = bowl(m, c, n, 18.0, 6.5)
    tip = c + n * 15
    u = np.cross(n, [1.0, 0, 0])
    u /= np.linalg.norm(u)
    w = np.cross(n, u)
    rng = np.random.default_rng(8)
    for k in range(3):
        a = k * math.tau / 3 + 0.4
        m.bar(c + (u * math.cos(a) + w * math.sin(a)) * 14 + n * 4.5, tip, 0.55, "steel")
    if not broken:
        m.dot(*tip, FLESH, 2.4)
        m.dot(*(tip + n * 1.6), "red_glow", 1.7)
    # what holds it: hide over the back, bone fingers over the lip
    for k, (a, ln, cut) in enumerate(((0.2, 11, 1), (1.15, 15, 1), (2.0, 8, 0.6), (3.05, 14, 1), (4.0, 10, 1), (5.2, 16, 1))):
        d = u * math.cos(a) + w * math.sin(a)
        if broken and k in (1, 3):
            cut = 0.45
        limb(m, [c - n * 2.5, c + d * 11 - n * 0.6, c + d * 18.5 + n * 5], [3.0, 2.2, 1.5], HIDE)
        claw(m, c + d * 18.3 + n * 5, c + d * (15.5 + rng.uniform(-2, 2)) + n * (7 + ln), d * 4.2, 1.5, 70 + k, cut)
    if broken:
        m.g[np.isin(m.g, [V.M["red_glow"], V.M["red_glow_dim"]])] = V.M[FLESH]
    weather(m, 15)
    return m


def flare(m, base, ax, r0, r1, ln, seed, lit=True):
    """The trumpet: a flared shell with ribs and a torn lip, open along ax."""
    X, Y, Z = np.broadcast_arrays(*m._grid())
    ax = np.asarray(ax, float) / np.linalg.norm(ax)
    dx, dy, dz = X - base[0], Y - base[1], Z - base[2]
    h = dx * ax[0] + dy * ax[1] + dz * ax[2]
    rad = np.sqrt(np.maximum(dx * dx + dy * dy + dz * dz - h * h, 0))
    u = np.cross(ax, [1.0, 0, 0])
    u /= np.linalg.norm(u)
    w = np.cross(ax, u)
    a = np.arctan2(dx * w[0] + dy * w[1] + dz * w[2], dx * u[0] + dy * u[1] + dz * u[2])
    k = np.clip(h / ln, 0, 1.3)
    want = r0 + (r1 - r0) * k ** 2.1
    rag = 0.93 + 0.07 * np.sin(a * 5 + seed) + 0.05 * np.sin(a * 11 + seed * 2)
    on = (h > -1) & (h < ln * rag)
    rib = 0.7 * np.maximum(0, np.cos(a * 9)) ** 3
    shell = on & (rad < want + rib) & (rad > want - 1.5)
    m.fill(shell, HIDE)
    m.fill(shell & (rad < want - 0.8), FLESH)
    m.fill(shell & (rib > 0.45) & (rad > want), BONE2)
    m.fill(shell & (h > ln * rag - 1.6), BONE)
    m.fill(on & (h < ln * 0.42) & (h > ln * 0.3) & (rad < want - 1), "red_glow" if lit else RIM)
    m.fill(on & (h > ln * 0.42) & (rad < want - 1.4) & (rad > want - 2.2) & (np.sin(h * 2.4) > 0.75) & lit, "red_glow_dim")
    return ax, u, w


def throat(broken=False):
    m = V.Model(50, 50, 76 if not broken else 34)
    rng = np.random.default_rng(3)
    for k in range(5):                                                # its feet, dug in
        a = k * math.tau / 5 + 0.35 + rng.uniform(-0.2, 0.2)
        ln = rng.uniform(15, 20)
        d = np.array([math.cos(a), math.sin(a), 0])
        limb(m, [d * 3 + [0, 0, 13], d * ln * 0.55 + [0, 0, 8.5], d * ln * 0.9 + [0, 0, 1.5], d * (ln + 3) + [0, 0, 0]], [4.2, 3.0, 2.0, 0.9], HIDE)
        claw(m, d * ln * 0.55 + [0, 0, 10], d * ln * 0.75 + [0, 0, rng.uniform(15, 20)], d * 2, 1.2, 30 + k, 1 if k % 3 else 0.55)
    line = [(0, -1, 8), (1, -5, 22), (0, -7, 36), (0, -4, 47), (0, 1, 54)]
    if broken:
        line = line[:2] + [(2, -6, 25)]
    q, r = limb(m, line, [7.2, 5.0, 3.8, 3.6, 4.3] if not broken else [7.2, 5.6, 5.0], HIDE, 40 if not broken else 22)
    for i in range(3, len(q) - 2, 3):                                  # rings of gristle, veins that glow with the song
        d = q[i + 1] - q[i - 1]
        d /= np.linalg.norm(d)
        m.bar(q[i] - d * 0.55, q[i] + d * 0.55, r[i] + 0.8, HIDE2)
        if i % 9 == 3:
            m.bar(q[i + 1] - d * 0.3, q[i + 1] + d * 0.3, r[i + 1] + 0.35, FLESH)
    if not broken:
        for s in (-1, 1):
            for i in range(4, len(q) - 3):
                m.dot(q[i][0] + s * r[i] * 0.75, q[i][1] + r[i] * 0.8, q[i][2], "red_glow" if i % 6 < 2 else "red_glow_dim", 0.85)
        flare(m, (0, -1, 53), (0.05, 0.62, 0.6), 4.0, 17.0, 20.5, 1.0)
        for k, (x, y, z, h, cut) in enumerate(((0, -11, 38, 9, 1), (3, -9, 27, 7, 1), (-3, -9, 45, 8, 0.6), (1, -6, 55, 11, 1))):
            claw(m, (x, y + 2, z), (x * 1.6, y - 6, z + h), (0, -1.5, -1), 1.3, 50 + k, cut)
    else:
        e = q[-1]
        for k in range(9):                                             # torn, not cut
            a = k * math.tau / 9
            o = np.array([math.cos(a), math.sin(a) * 0.9, 0]) * 4.2
            m.bar(e + o, e + o * rng.uniform(1.0, 1.5) + [0, 0, rng.uniform(2, 8)], 1.3, HIDE if k % 3 else FLESH, r2=0.4)
        m.bar(e, e + [0, 0, 1.2], 3.4, FLESH)
    weather(m, 25)
    return m


def horn():
    m = V.Model(50, 50, 34)
    ax, _u, _w = flare(m, (-12, -3, 7), (1.0, 0.35, 0.28), 4.0, 14.5, 23, 2.0, lit=False)
    limb(m, [(-11, -3, 7), (-17, -6, 5), (-22, -5, 3)], [4.2, 3.6, 2.6], HIDE)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    gone = noise3(m.g.shape, 15, 91)
    m.g[(gone > 0.66) & (X > -4)] = 0                                 # a piece bitten out
    weather(m, 35)
    return m


def cradle():
    m = V.Model(26, 24, 17)
    rng = np.random.default_rng(6)
    m.fill((m._grid()[0] / 9) ** 2 + (m._grid()[1] / 8) ** 2 + ((m._grid()[2] - 1.5) / 4) ** 2 < 1, HIDE)
    for k in range(6):
        a = k * math.tau / 6 + 0.3
        d = np.array([math.cos(a), math.sin(a) * 0.9, 0])
        limb(m, [d * 6 + [0, 0, 3], d * 9.5 + [0, 0, 6]], [2.0, 1.5], HIDE)
        claw(m, d * 9.3 + [0, 0, 6], d * 5.0 + [0, 0, rng.uniform(12, 15.5)], d * 2.4, 1.1, 80 + k, 1 if k != 4 else 0.5)
        m.dot(*(d * 7 + [0, 0, 5]), "red_glow_dim", 0.9)
    weather(m, 45)
    return m


def shard():
    m = V.Model(16, 16, 20)
    X, Y, Z = np.broadcast_arrays(*m._grid())

    def crystal(x, y, h, r, lx, ly, seed):
        cx, cy = x + lx * Z, y + ly * Z
        a = np.arctan2(Y - cy, X - cx)
        k = np.clip(1 - np.maximum(0, Z - h * 0.6) / (h * 0.4), 0, 1)
        six = r * k * (0.90 + 0.1 * np.cos(6 * a + seed))
        on = (np.hypot(X - cx, Y - cy) < six) & (Z < h) & (Z > 0.5)
        m.fill(on, "oru_lilac")
        m.fill(on & (np.sin(6 * a + seed) > 0.2), "oru_pale")
        m.fill(on & (np.hypot(X - cx, Y - cy) < six * 0.42), "oru_glow")
        m.fill(on & (np.abs(np.sin(3 * a + seed)) < 0.22), "oru_glow")
    crystal(0, 0, 18.5, 4.0, 0.06, 0.03, 0.4)
    crystal(-3.4, 1.5, 10.5, 2.4, -0.16, 0.10, 1.4)
    crystal(3.0, 2.2, 8.0, 2.1, 0.22, 0.10, 2.4)
    return m


PIECES = {"mast": mast, "mast_x": lambda: mast(True), "dish": dish, "dish_x": lambda: dish(True), "throat": throat, "throat_x": lambda: throat(True),
          "horn": horn, "cradle": cradle, "shard": shard}


def main():
    for n in sys.argv[1:] or PIECES:
        m = PIECES[n]()
        for ax in range(2):
            for side in (0, -1):
                if np.take(m.g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_rl_" + n)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
