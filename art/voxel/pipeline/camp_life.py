"""What the other side does until it notices you, in models: soldiers off
their guard, the things they live among, and the bars of a cell with somebody
behind them (godot/src/onfoot/foe_life.gd, godot/src/planets/base_life.gd).

Run from the repo root:
    python3 art/voxel/pipeline/camp_life.py [names or prefixes...]

  vx_off_<look>_<pose>   a trooper of LOOKS (enemies.py) in one of POSES, whole
                         body, no gun: at cards, over a bowl, warming their
                         hands, talking, on one knee at a repair, asleep
                         under a blanket. foe_life.gd POSES lists the same.
  vx_cl_<thing>          fire (a ring of stones, the pot on its tripod), log (a
                         seat for two), cot, siren, breaker (its lever up) and
                         breaker_off, kennel, bowl, screen (a windbreak)
  vx_fo_bars, vx_fo_bars_open   the front of fortress.py cells alone, drawn
                         again over whoever stands behind it

A new crew: add its two plain looks to CREWS and run this for them.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import actions as A  # noqa: E402
import enemies as E  # noqa: E402
import figure as F  # noqa: E402
import folk as K  # noqa: E402
import fortress as FO  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
CREWS = ("bandit", "rust", "wrecker", "guard")
LOOKS = tuple(c + b for c in CREWS for b in ("", "_b"))
# pose -> (legs, arms, whether folk.py puts something in the hands)
POSES = {"sit": ("sit", "sit", False), "cards0": ("sit", "cards0", True), "cards1": ("sit", "cards1", True), "eat0": ("sit", "eat0", True), "eat1": ("sit", "eat1", True),
         "warm": ("sit", "carry", False), "stalk": ("sit", "talk1", False), "talk0": ("idle", "talk0", False), "talk1": ("idle", "talk1", False),
         "fold": ("idle", "fold", False), "point": ("idle", "point", False), "work0": ("kneel", "work0", False), "work1": ("kneel", "work1", False),
         "sleep": ("idle", "clasp", False)}
BLANKETS = {"bandit": ("war_red2", "red_dark"), "rust": ("olive2", "ochre2"), "wrecker": ("gunmetal2", "hazard"), "guard": ("corv_navy2", "teal2")}


def off(look, pose):
    """enemies.py enemy(), but any legs with any arms."""
    legs, arms, holds = POSES[pose]
    d = dict(E.LOOKS[look])
    S.LOOSE[look] = d
    try:
        m, top, ar = S.legs(look, legs), S.torso(look), S.arms(look, arms)
    finally:
        del S.LOOSE[look]
    idle = F.figure("idle")
    if d["sash"]:
        S.sash(top, idle, mat=d["sash"][0], mat2=d["sash"][1])
    E._shoulder_extra(top, idle, d)
    E._wear_extra(top, d)
    E._trophies(top, look, idle)
    getattr(E, "head_" + look)(top)
    g = A.solid(m)
    arm = A.solid(ar)
    if holds:
        held = F.model()
        K._held(held, arms)
        arm = np.where(held.g != 0, held.g, arm)
    drop = F.SIT_DROP if legs in F.LOW else 0

    def low(a, by):
        if not by:
            return a
        out = np.zeros(a.shape, np.uint8)
        out[:, :, :-by] = a[:, :, by:]
        return out
    for part in (low(A.solid(top), drop), low(arm, 0 if arms in F.LOW else drop)):
        g[part != 0] = part[part != 0]
    for slot in ("orange", "orange2"):
        g[g == M[slot]] = M[d["trim"]]
    m.g[:] = g
    return asleep(m.g, look.split("_")[0]) if pose == "sleep" else m


def asleep(g, crew):
    """On their back, a blanket from the feet to the chest."""
    m = A.tip(g, 90)
    a, b = (M[c] for c in BLANKETS[crew])
    out = m.g.copy()
    x0, x1 = 0, int(m.g.shape[0])
    full = np.nonzero((m.g != 0).any(axis=(1, 2)))[0]
    feet_hi = (m.g[full[-1] - 4:full[-1] + 1] != 0).sum() < (m.g[full[0]:full[0] + 5] != 0).sum()
    n = 27                                                          # voxels of them it covers
    rng = range(full[-1] - n, full[-1] + 1) if feet_hi else range(full[0], full[0] + n)
    for i in rng:
        if not x0 <= i < x1:
            continue
        for j in range(m.g.shape[1]):
            col = np.nonzero(m.g[max(0, i - 1):i + 2, max(0, j - 1):j + 2].any(axis=(0, 1)))[0]
            if len(col):
                k = min(int(col[-1]) + 1, m.g.shape[2] - 1)
                out[i, j, :k + 1] = b if (i // 4) % 4 == 0 else a
    m.g = out
    return m


# ------------------------------------------------------------------ things
def fine(x, y, z):
    m = V.Model(x, y, z)
    m.extra["fine"] = 0.5
    return m


def grid(m):
    return np.broadcast_arrays(*m._grid())


def fire():
    m = fine(44, 44, 44)
    x, y, z = grid(m)
    r = np.hypot(x, y)
    m.fill((r < 11) & (z < 1), "soot")
    for k in range(11):
        a = k * math.tau / 11
        c = "gunmetal" if k % 3 else "ter_conc2"
        m.ellipsoid((12.5 * math.cos(a), 12.5 * math.sin(a), 1.5), (3.2, 3.0, 2.8), c)
    for k in range(5):
        a = k * math.tau / 5 + 0.3
        S.seg(m, (8 * math.cos(a), 8 * math.sin(a), 1), (1.5 * math.cos(a), 1.5 * math.sin(a), 6), 1.3, "bark2" if k % 2 else "soot")
    m.fill((r < 5) & (z < 2), "ember")
    m.fill((r < 3) & (z < 3), "molten")
    for k in range(3):
        a = k * math.tau / 3 + math.pi / 6
        S.seg(m, (17 * math.cos(a), 17 * math.sin(a), 0), (0, 0, 38), 0.8, "steel2")
    S.seg(m, (0, 0, 37), (0, 0, 27), 0.5, "gunmetal2")
    m.fill((r < 6) & (z > 17) & (z < 25), "gunmetal2")
    m.fill((r < 6.6) & (z > 24) & (z < 26), "gunmetal")
    m.fill((r < 5) & (z > 23) & (z < 26), "ochre2")
    S.seg(m, (-6, 0, 25), (0, 0, 29), 0.5, "steel2")
    S.seg(m, (6, 0, 25), (0, 0, 29), 0.5, "steel2")
    return m


def log():
    m = fine(16, 38, 12)
    x, y, z = grid(m)
    r = np.hypot(x, z - 5)
    m.fill((r < 5) & (np.abs(y) < 17), "bark2")
    m.fill((r < 5) & (np.abs(y) < 17) & (np.floor(np.arctan2(z - 5, x) * 5) % 3 == 0), "bark")
    m.fill((r < 4) & (np.abs(y) > 16) & (np.abs(y) < 17), "wood_warm")
    m.fill((r < 2) & (np.abs(y) > 16) & (np.abs(y) < 17), "wood_warm2")
    m.box(-6, -13, 0, 6, -11, 2, "bark2")
    m.box(-6, 11, 0, 6, 13, 2, "bark2")
    return m


def cot():
    """Long side along x, the pillow at -x; whoever sleeps on it lies at z 6."""
    m = fine(56, 26, 12)
    for px in (-25, 23):
        for py in (-11, 9):
            m.box(px, py, 0, px + 2, py + 2, 5, "steel2")
    m.box(-26, -11, 4, 26, 11, 5, "gunmetal2")
    m.box(-25, -10, 5, 25, 10, 7, "fabric_oat2")
    for px in range(-24, 25, 6):
        m.box(px, -10, 6, px + 1, 10, 7, "fabric_oat")
    m.box(-25, -8, 7, -16, 8, 9, "ivory2")
    return m


def siren():
    m = fine(26, 26, 78)
    x, y, z = grid(m)
    m.fill((np.hypot(x, y) < 7) & (z < 3), "ter_conc2")
    m.fill((np.hypot(x, y) < 1.8) & (z < 62), "steel2")
    m.box(-4, -5, 24, 4, 5, 36, "hazard")
    m.box(4, -4, 25, 5, 4, 35, "gunmetal2")
    m.box(5, -2, 28, 7, 2, 32, "war_red")
    for s in (1, -1):                                               # two horns, back to back
        for k in range(9):
            r = 1.6 + k * 0.62
            m.fill((np.hypot(y, z - 58) < r) & (np.abs(x - s * (2.5 + k)) < 0.6), "gunmetal" if k < 8 else "steel2")
        m.fill((np.hypot(y, z - 58) < 4.6) & (np.abs(x - s * 10.5) < 0.6), "dark")
    m.fill((np.hypot(x, y) < 3) & (z > 64) & (z < 66), "gunmetal2")
    m.fill((np.hypot(x, y) < 2.6) & (z > 65) & (z < 71), "lamp_red")
    m.fill((np.hypot(x, y) < 3) & (z > 70) & (z < 72), "gunmetal2")
    return m


def breaker(on):
    m = fine(22, 26, 46)
    m.box(-2, -9, 0, 1, -7, 34, "steel2")
    m.box(-2, 7, 0, 1, 9, 34, "steel2")
    m.box(-3, -11, 16, 3, 11, 42, "gunmetal")
    m.box(3, -10, 17, 4, 10, 41, "gunmetal2")
    m.box(3, -11, 38, 4, 11, 40, "hazard")
    z = 30 if on else 21
    m.box(4, -2, 26, 6, 2, 28, "steel2")
    S.seg(m, (5, 0, 27), (8, 0, z + 3 if on else z), 1.0, "war_red")
    m.box(4, 5, 33, 5, 8, 36, "lamp_green" if on else "dark")
    m.box(4, -8, 33, 5, -5, 36, "dark" if on else "lamp_red")
    for y0 in (-6, 0, 5):                                           # cables into the ground
        S.seg(m, (-1, y0, 17), (-6, y0 * 1.3, 0), 0.8, "dark" if y0 else "copper")
    return m


def kennel():
    """Its way in to +x."""
    m = fine(40, 34, 32)
    x, y, z = grid(m)
    m.box(-17, -13, 0, 15, 13, 17, "wood_warm2")
    for k in range(-17, 15, 4):
        m.box(k, -13, 0, k + 1, 13, 17, "bark2")
    m.box(13, -7, 0, 16, 7, 13, 0)
    m.box(-14, -8, 1, 15, 8, 14, "umbra_black")
    m.box(13, -7, 0, 16, 7, 13, 0)
    m.box(12, -7, 0, 13, 7, 13, "umbra_black")
    m.fill((x > -19) & (x < 17) & (np.abs(y) < 16) & (z > 26 - np.abs(y) * 0.72) & (z < 28.6 - np.abs(y) * 0.72), "rusty")
    m.fill((x > -19) & (x < 17) & (np.abs(y) < 16) & (z > 26 - np.abs(y) * 0.72) & (z < 28.6 - np.abs(y) * 0.72) & (np.floor(x) % 3 == 0), "gunmetal")
    m.fill((x > -17) & (x < 15) & (np.abs(y) < 13) & (z > 16) & (z < 26 - np.abs(y) * 0.72), "wood_warm2", )
    m.box(15, -4, 14, 16, 4, 17, "hazard")
    return m


def bowl():
    m = fine(14, 14, 6)
    x, y, z = grid(m)
    r = np.hypot(x, y)
    m.fill((r < 5 - z * 0.1) & (z < 4), "steel2")
    m.fill((r < 3.8) & (z > 1) & (z < 4), "war_red2")
    return m


def screen():
    """A windbreak of tarpaulin between poles, along x."""
    m = fine(100, 10, 44)
    x, y, z = grid(m)
    wave = np.sin(x * 0.32) * 1.3
    top = 38 - 2.4 * np.abs(np.sin((x + 48) * math.pi / 32))
    s = (np.abs(x) < 48) & (np.abs(y - wave) < 0.9) & (z > 3) & (z < top)
    m.fill(s, "olive2")
    m.fill(s & (np.floor((x + 4) / 16) % 3 == 0), "olive")
    m.fill(s & (np.abs(x - 14) < 7) & (np.abs(z - 20) < 6), "fabric_oat2")
    for p in (-48, -16, 16, 47):
        m.box(p, -1, 0, p + 2, 1, 41, "bark2")
    return m


def bars(open_):
    """fortress.py cells(), its front alone: drawn again over whoever is inside."""
    full = FO.cells(open_)
    _x, y, _z = np.broadcast_arrays(*full._grid())
    full.g[y >= -8.9] = 0
    return full


MODELS = {"vx_off_%s_%s" % (k, p): (lambda k=k, p=p: off(k, p)) for k in LOOKS for p in POSES}
MODELS.update({"vx_cl_fire": fire, "vx_cl_log": log, "vx_cl_cot": cot, "vx_cl_siren": siren, "vx_cl_breaker": lambda: breaker(True), "vx_cl_breaker_off": lambda: breaker(False),
               "vx_cl_kennel": kennel, "vx_cl_bowl": bowl, "vx_cl_screen": screen, "vx_fo_bars": lambda: bars(False), "vx_fo_bars_open": lambda: bars(True)})


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    n = 0
    for name, make in MODELS.items():
        if want and not any(name.startswith(w) for w in want):
            continue
        m = make()
        if not m.g.any():
            raise SystemExit("empty model " + name)
        m.export(name, blend=False, preview=False)
        n += 1
    print("built", n)


if __name__ == "__main__":
    main()
