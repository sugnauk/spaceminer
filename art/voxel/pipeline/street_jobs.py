"""What a street job in a capital city leaves about (godot/src/planets/street_jobs.gd).

    vx_sj_spill_<0..2>   a stall's crates and sacks pulled down across the way
    vx_sj_bag            a courier's satchel, dropped
    vx_sj_case           the case that changes hands
    vx_sj_eye            how a mark feels, over their head: calm, wary, sure
    vx_sj_drop           where you can jump down off a terrace
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402
import props as P  # noqa: E402


def spill(k):
    """Crates off their stack, a burst sack and what was in it."""
    m = V.Model(46, 34, 18)
    body = [("wood_warm2", "rust2"), ("steel2", "gunmetal"), ("olive", "olive2")][k]
    a = [18, -31, 40][k]
    P.crate(m, [-10, 9, -4][k], [3, -4, -5][k], 17, 15, 0, 13, body[0], body[1], a, "slat")
    P.crate(m, [9, -9, 12][k], [-5, 5, 4][k], 12, 11, 0, 10, "ochre2", "gunmetal2", -a * 1.4, "cross")
    P.crate(m, [-9, 10, -3][k], [2, -4, -6][k], 9, 8, 13, 8, body[1], "gunmetal2", a + 34, "case")
    P.sack(m, [4, 1, -14][k], [8, 9, 6][k], 6, 5, 8, "fabric_oat2", "rust2")
    # a lid come off, and the goods all over the floor
    P.block(m, [15, -16, 3][k], [7, -7, 11][k], 11, 9, 0, 1.6, body[0], a * 2.2, soft=0.5)
    rng = np.random.default_rng(40 + k)
    for _ in range(26):
        x, y = rng.uniform(-20, 20), rng.uniform(-14, 14)
        r = rng.uniform(0.9, 1.7)
        m.dot(x, y, r * 0.8, ("ember", "opt_yellow", "leaf2", "red2")[int(rng.integers(4))], r)
    return m


def bag():
    m = V.Model(16, 12, 12)
    X, Y, Z = m._grid()
    m.fill(np.abs(X / 6.2) ** 3 + np.abs(Y / 3.8) ** 3 + np.abs((Z - 3.6) / 3.9) ** 3 <= 1, "bark")
    m.fill(np.abs(X / 6.4) ** 3 + np.abs((Y + 0.7) / 3.8) ** 3 + np.abs((Z - 5.2) / 2.6) ** 3 <= 1, "wood_warm")
    m.box(-0.9, -4.8, 3, 0.9, -4, 5.5, "brass")
    m.sag((-5.4, 0.5, 6), (5.4, 0.5, 6), -4.4, 0.6, "bark2")
    m.dot(3.6, -4.3, 4.6, "cyan", 0.6)
    return m


def case():
    m = V.Model(14, 8, 12)
    m.block(-5.5, -2, 0, 5.5, 2, 7.5, "steel2", 1, top="steel")
    m.box(-5.5, -2.2, 3.4, 5.5, 2.2, 4.1, "gunmetal")
    for x in (-3.2, 3.2):
        m.box(x - 0.6, -2.7, 3, x + 0.6, -2, 5, "brass")
    m.bar((-1.8, 0, 7.5), (-1.8, 0, 9), 0.5, "dark")
    m.bar((1.8, 0, 7.5), (1.8, 0, 9), 0.5, "dark")
    m.bar((-1.8, 0, 9), (1.8, 0, 9), 0.6, "dark")
    m.box(-1, -2.4, 5.6, 1, -2, 6.4, "red_glow")
    return m


def eye(glow, dim):
    """An eye that opens as they grow sure: a lidded lozenge standing on edge."""
    m = V.Model(16, 4, 11)
    X, Y, Z = m._grid()
    z = Z - 5
    lid = np.abs(z) - 4.2 * np.clip(1 - (np.abs(X) / 7.2) ** 1.6, 0, 1)
    m.fill((lid <= 0) & (np.abs(Y) < 1), "dark")
    m.fill((lid <= 0) & (lid > -1.1) & (np.abs(Y) < 1.4), glow)
    m.fill((X ** 2 + z ** 2 < 5.2) & (np.abs(Y) < 1.6), glow)
    m.fill((X ** 2 + z ** 2 < 1.4) & (np.abs(Y) < 1.9), dim)
    m.soft = False
    return m


def drop():
    """Two chevrons pointing down over the edge."""
    m = V.Model(16, 5, 14)
    X, Y, Z = m._grid()
    for z0 in (3, 8):
        d = np.abs(Z - z0 - np.abs(X) * 0.75)
        m.fill((d < 1.2) & (np.abs(X) < 6.5) & (np.abs(Y) < 1), "cyan")
    m.soft = False
    return m


MODELS = {
    "vx_sj_spill_0": lambda: spill(0),
    "vx_sj_spill_1": lambda: spill(1),
    "vx_sj_spill_2": lambda: spill(2),
    "vx_sj_bag": bag,
    "vx_sj_case": case,
    "vx_sj_eye_0": lambda: eye("cyan", "cyan_dim"),
    "vx_sj_eye_1": lambda: eye("lamp_amber", "ember"),
    "vx_sj_eye_2": lambda: eye("red_glow", "red_glow_dim"),
    "vx_sj_drop": drop,
}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith(w) for w in want):
            MODELS[n]().export(n, blend=False, preview=True)
            print("built", n)


if __name__ == "__main__":
    main()
