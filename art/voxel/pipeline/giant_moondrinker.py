"""The Moon drinker, a giant jellyfish that sits on a cracked moon and drinks
what is melted inside it, in loose parts (godot/src/galaxy/deep/drinker_body.gd
puts them together):

    dome_f, dome_b   its clear dome in two halves, x from its foot to its top;
                     they meet at the foot of dome_f and the top of dome_b
    melt             what it has drunk, x up from the dome's foot, solid, so it
                     can be drawn full to any height (put_limb's `upto`)
    plate_0, _1      a plate of its black crown: x out and down from the dome
    hub              where its arms come together under it
    arm_a, arm_b     a drinking arm, its upper and lower half, along y
                     (art/bent.gd bends them); stump: what is left of one
    bulge            a swallow on its way up an arm
    tent             a thin arm that hangs from the crown, along y
    curl_0, _1       the same, curled up, for the ones that aren't bent
    glob             a drop of the melt; spout_0.._2 a fountain of it, z up
    slab_0.._2       a piece of the moon's crust, molten underneath
    shard_0, _1      splinters of its crown

The dome is drawn as glass (voxel.gd `glass`). World voxels.

    python3 art/voxel/pipeline/giant_moondrinker.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_leviathan import egg, tube
from giant_ray import Fine
from giant_worm import one_piece

R, H = 122.0, 118.0                     # the dome: half as wide as it is, how tall
ARM = 124.0                             # half a drinking arm
TENT = 210.0
RIBS = 18


def outline(k, r=R):
    return r * (1 - np.clip(k, 0, 1) ** 2.2) ** (1 / 2.2)


def dome(front):
    m = Fine(H + 4, 2 * R + 6, R + 4, 1.2)
    X, Y, Z = m._grid()
    z = Z if front else Z - (R + 4)
    x = X + (H + 4) / 2 - 1
    t = x / H
    n = noise3(m.g.shape, 13, 5)
    r, th = np.hypot(Y, z), np.arctan2(z, Y)
    f = np.abs(np.cos(th * RIBS / 2))
    k = np.clip(t, 0, 1)
    slope = k ** 1.2 / np.maximum((1 - k ** 2.2) ** (1 - 1 / 2.2), 0.06) * R / H
    Ro = outline(k) * (1 + 0.035 * (f - 0.6) * np.clip((1 - t) * 2.5, 0, 1))
    on = (r < Ro) & (r > Ro - 3.0 * np.sqrt(1 + np.minimum(slope ** 2, 40))) & (t > 0) & (t < 1)
    q = np.clip(t * 1.05 + (n - 0.5) * 0.3, 0, 0.999)
    for i, c in enumerate(("md_skin3", "md_skin2", "md_skin")):
        m.fill(on & (q >= i / 3) & (q < (i + 1) / 3), c)
    w = np.arccos(np.clip(f, 0, 1)) * 2 / RIBS * r
    m.fill(on & (t < 0.985) & (w < np.minimum(1.9 * (1.2 - 0.6 * t), r * 0.09)), "md_rib" if front else "md_rib2")
    m.fill(on & (np.abs(t - 0.62) < 0.008) & (n > 0.40), "md_rib2")
    m.fill(on & (t > 0.985), "md_rib2")
    return m


def melt():
    """Heavy, slow and folded: bright where it wells up, crusted where it has cooled."""
    r0 = R * 0.90
    m = Fine(H * 0.93, 2 * r0, 2 * r0, 1.5)
    X, Y, Z = m._grid()
    x, z = X + H * 0.93 / 2, Z - r0
    n, q, w = noise3(m.g.shape, 22, 3), noise3(m.g.shape, 7, 4), noise3(m.g.shape, 3, 6)
    r = np.hypot(Y, z)
    on = r < outline(x / (H * 0.92), r0) * (0.93 + 0.12 * (n - 0.5) + 0.05 * (q - 0.5))
    swirl = np.abs(np.sin(np.arctan2(z, Y) * 3 + x * 0.05 + 7 * n) * np.cos(x * 0.075 - 5 * n + r * 0.03))
    m.fill(on, "md_fire")
    m.fill(on & (swirl > 0.30), "md_glow")
    m.fill(on & (swirl > 0.72) & (q > 0.40), "md_hot")
    m.fill(on & (swirl < 0.13), "md_dim")
    m.fill(on & (swirl < 0.06) & (w > 0.42), "md_crust")
    return m


def plate(no):
    """Two shells of black glass, one lapping over the next, a pale spine down them and light in the seams."""
    m = Fine(122, 66, 46, 0.95)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 11, 20 + no), noise3(m.g.shape, 4, 24 + no)
    x = X + 61
    for (cx, cz, a, b, c, bow) in ((82, 17, 38, 25, 9, 0.010), (42, 24, 44, 31, 11, 0.007)):                      # the lower one first: the upper laps over it
        u, w = (x - cx) / a, (Z - cz + bow * (x - cx) ** 2 * 0.35 + 0.006 * Y ** 2) / c
        v = Y / b
        d = (np.abs(u) ** 2.6 + np.abs(v) ** 2.6 + np.abs(w) ** 2.2) ** (1 / 2.4)
        on = d < 1.0 + 0.14 * (n - 0.5) + 0.04 * (q - 0.5)
        m.fill(on, "md_blk")
        m.fill(on & (n > 0.57), "md_blk3")
        m.fill(on & (n < 0.38), "md_blk2")
        rim = on & (d > 0.90) & (w > -0.35) & (u > -0.2)
        m.fill(rim & (q > 0.35), "md_edge2")
        m.fill(on & (d > 0.97) & (w < -0.05) & (w > -0.5), "md_lamp")
        m.fill(on & (np.abs(Y + 3 * np.sin(x * 0.10 + no)) < 1.5) & (w > 0.35), "md_edge")
        for g in (-1, 1):
            m.fill(on & (np.abs(Y - g * (b * 0.46 + 2.2 * np.sin(x * 0.16 + no * 2 + g))) < 1.0) & (w > 0.25) & (np.abs(u) < 0.78) & (q > 0.34), "md_lamp")
    for i in range(4):
        egg(m, (-61 + 100 + i * 4.6, (-1) ** i * 6.0, 15 - i * 0.6), (2.2, 2.2, 5.0), "md_bead")
    return m


def hub():
    """A dark skirt that narrows down to its arms, the melt showing in its folds."""
    m = Fine(78, 210, 210, 1.55)
    X, Y, Z = m._grid()
    z = Z - 105
    n, q = noise3(m.g.shape, 13, 7), noise3(m.g.shape, 5, 8)
    a, r = np.arctan2(z, Y), np.hypot(Y, z)
    ro = np.interp(X, (-39, -22, 0, 22, 39), (40, 52, 74, 98, 104)) * (1 + 0.07 * np.cos(a * 11 + X * 0.03)) + 6 * (n - 0.5)
    on = (r < ro) & (np.abs(X) < 38) & ~((r < ro - 26) & (X > -10))
    m.fill(on, "md_arm")
    m.fill(on & (n > 0.58), "md_arm3")
    m.fill(on & (n < 0.38), "md_arm2")
    fold = np.cos(a * 11 + X * 0.03) < -0.80
    m.fill(on & fold, "md_dim")
    m.fill(on & fold & (q > 0.42), "md_glow")
    m.fill(on & (r < 34) & (X < -26), "md_hot")
    return m


def arm(half):
    """Half a drinking arm: ribbed, combs down both its sides, the melt climbing a channel along it."""
    L = ARM * 2
    m = Fine(66, ARM + 4, 44, 0.95)
    X, Y, Z = m._grid()
    Y = -Y + (half - 0.5) * ARM                             # (a model's y is up the picture, a line's down)
    t = np.clip((Y + L / 2) / L, 0, 1)                      # 0 at its root, 1 down in the moon
    r = np.interp(t, (0, 0.15, 0.6, 0.9, 1), (17.5, 15, 12.5, 11, 9.0))
    n, q = noise3(m.g.shape, 10, 40 + half), noise3(m.g.shape, 3.6, 44 + half)
    ring = np.sin(Y * 0.62)
    rad = np.hypot(X, (Z - 20) * 1.05)
    ins = np.abs(Y) < L / 2
    on = ins & (rad < r + 1.0 * ring + 1.4 * (q - 0.5))
    m.fill(on, "md_arm")
    m.fill(on & (n > 0.58), "md_arm3")
    m.fill(on & (n < 0.38), "md_arm2")
    m.fill(on & (ring < -0.80), "md_arm2")
    comb = ins & (np.abs(X) > r * 0.7) & (np.abs(X) < r + (7.5 + 4.0 * np.sin(Y * 0.23 + (X > 0) * 2)) * (0.45 + 0.55 * np.sin(t * math.pi))) & (np.abs(Z - 20 - 2.5 * np.sin(Y * 0.5)) < 2.4) & (np.sin(Y * 1.25) > -0.15)
    m.fill(comb, "md_gill2", only_empty=True)
    m.fill(comb & (np.abs(X) > r + 4), "md_gill")
    ch = X - r * 0.42 * np.sin(Y * 0.095)                   # its channel winds down the side you see
    lit = on & (Z > 20) & (np.abs(ch) < 4.0)
    m.fill(lit, "md_lamp")
    m.fill(lit & (np.abs(ch) < 1.9 + 0.8 * (q - 0.5)), "md_vein")
    m.fill(on & (Z > 20) & (np.abs(ch) > 4.0) & (np.abs(ch) < 5.6), "md_arm2")
    for i in range(int(L / 21)):
        y = -L / 2 + 12 + i * 21
        if abs(y - (half - 0.5) * ARM) < ARM / 2:
            u = float(np.interp((y + L / 2) / L, (0, 0.15, 0.6, 0.9, 1), (17.5, 15, 12.5, 11, 9.0)))
            s = -1 if math.sin(y * 0.095) > 0 else 1
            egg(m, (s * u * 0.62, (half - 0.5) * ARM - y, 20 + u * 0.70), (2.3, 3.0, 2.3), "md_bead")
    return m


def stump():
    m = Fine(50, 84, 44, 0.95)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 9, 60), noise3(m.g.shape, 3.6, 61)
    t = (42 - Y) / 84
    rad = np.hypot(X, Z - 20)
    r = np.interp(t, (0, 0.5, 1), (17, 14, 11)) + 2.2 * (q - 0.5)
    on = (rad < r) & (t < 0.86 + 0.26 * (n - 0.5))
    m.fill(on, "md_dead")
    m.fill(on & (n > 0.55), "md_dead2")
    m.fill(on & (n > 0.70), "md_arm3")
    m.fill(on & (rad < r - 4) & (t > 0.70), "md_crust")
    m.fill(on & (rad < r - 6) & (t > 0.74), "md_dim")
    m.fill(on & (np.abs(X - 5 * np.sin(Y * 0.1)) < 2.6) & (Z > 22), "md_crust")
    return m


def bulge():
    """The arm swells and its skin parts over what goes up it."""
    m = Fine(50, 62, 44, 0.95)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 7, 70), noise3(m.g.shape, 3.4, 71)
    r = np.hypot(X, Z - 22)
    ro = 20 * np.clip(1 - (Y / 30) ** 2, 0, 1) ** 0.7 + 1.6 * (q - 0.5)
    on = r < ro
    gap = np.abs(n - 0.5) < 0.10 * np.clip(1.25 - np.abs(Y) / 24, 0, 1)
    m.fill(on, "md_arm")
    m.fill(on & (n > 0.62), "md_arm3")
    m.fill(on & (n < 0.36), "md_arm2")
    m.fill(on & gap, "md_glow")
    m.fill(on & (np.abs(n - 0.5) < 0.045 * np.clip(1.25 - np.abs(Y) / 24, 0, 1)), "md_hot")
    return m


def tent():
    L = TENT
    m = Fine(24, L + 4, 22, 0.95)
    X, Y, Z = m._grid()
    t = np.clip((L / 2 - Y) / L, 0, 1)
    r = np.interp(t, (0, 0.1, 0.5, 0.9, 1), (9.0, 7.8, 5.4, 2.8, 0.9))
    n, q = noise3(m.g.shape, 9, 50), noise3(m.g.shape, 3.4, 51)
    on = (np.abs(Y) < L / 2) & (np.hypot(X, Z - 10) < r + 0.5 * np.sin(Y * 0.9) + 0.8 * (q - 0.5))
    m.fill(on, "md_blk")
    m.fill(on & (n > 0.58), "md_blk3")
    m.fill(on & (n < 0.38), "md_blk2")
    for i in range(int(L / 13)):
        y = -L / 2 + 14 + i * 13
        u = float(np.interp((y + L / 2) / L, (0, 0.1, 0.5, 0.9, 1), (9.0, 7.8, 5.4, 2.8, 0.9)))
        egg(m, ((-1) ** i * u * 0.30, -y, 10 + u * 0.80), (u * 0.36, u * 0.46, u * 0.38), "md_lamp" if i % 3 else "md_bead")
    return m


def curl(no):
    """One of the short arms round its back, hanging down from the crown, its end curled. Its root is at the top of x."""
    m = Fine(116, 64, 30, 0.95)
    s = 1 if no == 0 else -1
    P = [(56, 0, 14), (34, s * 9, 18), (8, s * 13, 18), (-18, s * 7, 15), (-38, s * -5, 12), (-48, s * -17, 11), (-40, s * -26, 12), (-29, s * -21, 14)]
    r = [8.5, 7.6, 6.6, 5.6, 4.6, 3.6, 2.6, 1.3]
    q = tube(m, P, r, ["md_blk", "md_blk3", "md_blk", "md_blk2", "md_blk", "md_blk3"], 44)
    for i in range(4, 42, 4):
        u = float(np.interp(i / 43 * 7, range(8), r))
        egg(m, (q[i][0], q[i][1] + (-1) ** (i // 4) * u * 0.3, q[i][2] + u * 0.80), (u * 0.42, u * 0.40, u * 0.38), "md_lamp" if i % 3 else "md_bead")
    return m


def glob():
    m = Fine(30, 30, 28, 0.85)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 6, 90), noise3(m.g.shape, 3, 91)
    d = np.sqrt(X ** 2 + Y ** 2 + (Z - 14) ** 2) + 4.0 * (n - 0.5)
    on = d < 11.5
    m.fill(on, "md_glow")
    m.fill(on & (q > 0.56), "md_hot")
    m.fill(on & (n < 0.42), "md_fire")
    m.fill(on & (n > 0.60) & (d > 9), "md_crust")
    return m


def spout(no):
    """A fountain of it: a hot foot, ropes of melt flung up, their tips gone dark and falling away."""
    m = Fine(84, 84, 168, 1.35)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 9, 100 + no), noise3(m.g.shape, 4, 104 + no)
    r = np.hypot(X, Y)
    u = Z / 168
    core = r < np.interp(u, (0, 0.10, 0.45, 0.8), (27, 17, 8.5, 0)) + 9 * (n - 0.5)
    m.fill(core, "md_glow")
    m.fill(core & (r < np.interp(u, (0, 0.10, 0.45, 0.8), (17, 10, 4.5, 0))), "md_hot")
    m.fill(core & (n < 0.40), "md_fire")
    g = np.random.default_rng(110 + no)
    for i in range(17):
        a, top, out = g.uniform(0, 6.283), g.uniform(60, 158), g.uniform(12, 37)
        P = [(out * v * math.cos(a), out * v * math.sin(a), max(0.0, top * (1 - (1 - v * 1.35) ** 2))) for v in np.linspace(0, 1, 9)]
        k = g.uniform(2.6, 4.4)
        tube(m, P, [k * 1.5, k * 1.4, k * 1.2, k, k, k * 0.9, k * 0.8, k * 0.6, k * 0.4], ["md_hot", "md_glow", "md_glow", "md_fire", "md_dim"], 24)
        egg(m, P[-1], (k * 0.9, k * 0.9, k * 1.1), "md_fire" if i % 2 else "md_crust")
    for i in range(34):
        a, o, z = g.uniform(0, 6.283), g.uniform(8, 38), g.uniform(20, 162)
        k = g.uniform(1.1, 2.7)
        egg(m, (o * math.cos(a), o * math.sin(a), z), (k, k, k * 1.3), ("md_glow", "md_fire", "md_crust")[i % 3])
    return m


def slab(no):
    m = Fine((78, 62, 50)[no], (58, 54, 44)[no], 40, 1.0)
    X, Y, Z = m._grid()
    n, q = noise3(m.g.shape, 12, 120 + no), noise3(m.g.shape, 4, 124 + no)
    a = np.arctan2(Y, X)
    L, W = m.sx * m.cell / 2 - 3, m.sy * m.cell / 2 - 3
    d = np.hypot(X / L, Y / W) * (1 + 0.13 * np.sign(np.sin(a * (3 + no) + no)) * np.abs(np.sin(a * (3 + no) + no)) ** 0.5) + 0.30 * (n - 0.5)
    top = 30 + 5 * (n - 0.5) + 2 * (q - 0.5)
    low = 6 + 14 * np.clip(d, 0, 1) ** 2 + 5 * (q - 0.5)
    on = (d < 0.90) & (Z < top) & (Z > low)
    m.fill(on, "mg_b")
    m.fill(on & (n > 0.56), "mg_d")
    m.fill(on & (Z > top - 4), "mg_a")
    m.fill(on & (Z > top - 4) & (n > 0.55), "mg_c")
    m.fill(on & (Z < low + 7), "mg_e")
    m.fill(on & (Z < low + 3.5) & (q > 0.40), "md_dim")
    m.fill(on & (Z < low + 3.5) & (q > 0.54), "md_glow")
    return m


def shard(no):
    m = Fine(36, 28, 14, 0.9)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 95 + no)
    a = np.arctan2(Y, X)
    on = (np.hypot(X, Y * 1.25) < 12 + 4 * np.sin(a * (3 + no) + no) + 3 * (n - 0.5)) & (np.abs(Z - 7 - 0.03 * X * Y) < 2.6)
    m.fill(on, "md_blk")
    m.fill(on & (n > 0.55), "md_blk3")
    m.fill(on & (np.abs(Y - 2) < 1.2), "md_edge")
    m.fill(on & (np.abs(Y + 5) < 1.0), "md_lamp")
    return m


PARTS = {"dome_f": lambda: dome(True), "dome_b": lambda: dome(False), "melt": melt, "plate_0": lambda: plate(0), "plate_1": lambda: plate(1), "hub": hub,
         "arm_a": lambda: arm(0), "arm_b": lambda: arm(1), "stump": stump, "bulge": bulge, "tent": tent, "curl_0": lambda: curl(0), "curl_1": lambda: curl(1), "glob": glob,
         "spout_0": lambda: spout(0), "spout_1": lambda: spout(1), "spout_2": lambda: spout(2), "slab_0": lambda: slab(0), "slab_1": lambda: slab(1), "slab_2": lambda: slab(2),
         "shard_0": lambda: shard(0), "shard_1": lambda: shard(1)}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        m.book = "moondrinker"
        if n.split("_")[0] in ("melt", "bulge", "spout", "glob"):
            m.extra["true_shade"] = True
        if n in ("dome_f", "dome_b", "hub", "slab_0", "slab_1", "slab_2"):
            one_piece(m.g)
        m.export("vx_dp_drinker_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), flush=True)


if __name__ == "__main__":
    main()
