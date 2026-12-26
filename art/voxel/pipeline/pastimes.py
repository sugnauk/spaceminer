"""Galaxy at Large: the THINGS people have with them in their free time
(godot/src/onfoot/pastimes.gd, godot/src/planets/street_play.gd). Run from the
repo root:

    python3 art/voxel/pipeline/pastimes.py [names...]

vx_pt_case (a lute case open for coins), vx_pt_table (a folding card table),
vx_pt_stool, vx_pt_easel_0.._3 (the picture gets further), vx_pt_hatch (a floor
plate up, cables and a lamp in the hole), vx_pt_tools, vx_pt_ball_0 and _1,
vx_pt_hop (chalk squares). Built at the people's own voxel size.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

M = V.M


def model(x, y, z):
    m = V.Model(x, y, z)
    m.extra["fine"] = 0.5
    return m


def grid(m):
    sx, sy, sz = m.g.shape
    return np.meshgrid(np.arange(sx) + 0.5 - sx / 2, np.arange(sy) + 0.5 - sy / 2, np.arange(sz) + 0.5, indexing="ij")


def put(m, s, mat):
    m.g[s] = M[mat]


def case():
    """Open on the ground, the lid leaning back, a few coins on the lining."""
    m = model(34, 20, 14)
    X, Y, Z = grid(m)
    lute = (np.hypot((X + 7) / 1.1, Y + 2) < 7) | ((X > -4) & (X < 14) & (np.abs(Y + 2) < 3))
    rim = (np.hypot((X + 7) / 1.1, Y + 2) < 6) | ((X > -4) & (X < 13) & (np.abs(Y + 2) < 2))
    put(m, lute & (Z < 4), "bark2")
    put(m, lute & (Z < 4) & (Z > 3), "bark")
    put(m, rim & (Z > 1) & (Z < 4), "war_red2")
    m.g[rim & (Z > 2)] = 0
    for x, y, c in ((-8, -3, "gold"), (-5, 0, "gold"), (-9, 1, "steel"), (0, -2, "gold"), (3, -1, "steel"), (-6, -5, "steel"), (7, -2, "gold"), (-3, -3, "gold")):
        m.box(x, y, 2, x + 2, y + 1, 3, c)
    lid = (np.hypot((X + 7) / 1.1, Z - 5) < 7) | ((X > -4) & (X < 14) & (np.abs(Z - 5) < 3))
    put(m, lid & (Y > 6) & (Y < 8), "bark2")
    put(m, lid & (Y > 6) & (Y < 7) & ((np.hypot((X + 7) / 1.1, Z - 5) < 6) | ((X > -4) & (X < 13) & (np.abs(Z - 5) < 2))), "war_red2")
    m.box(-9, 7.9, 4, -5, 9, 7, "ochre2")
    return m


def table():
    m = model(24, 22, 15)
    X, Y, Z = grid(m)
    top = (np.abs(X) < 11) & (np.abs(Y) < 10) & ~((np.abs(X) > 9) & (np.abs(Y) > 8))
    put(m, top & (Z > 11) & (Z < 13), "wood_warm2")
    put(m, top & (Z > 12) & (Z < 13) & (np.abs(X) < 9) & (np.abs(Y) < 8), "teal2")
    for s in (-1, 1):                                               # crossed legs
        for z in range(12):
            y = s * (z - 6) * 1.3
            for x in (-8, 7):
                m.box(x, int(y), z, x + 1, int(y) + 2, z + 1, "steel2")
    m.box(-8, -1, 5, 8, 1, 6, "steel2")
    for x, y, c in ((-2, -3, "ivory"), (1, 1, "ivory"), (-1, 4, "ivory")):
        m.box(x, y, 13, x + 3, y + 2, 14, c)
        m.box(x + 1, y, 13, x + 2, y + 1, 14, "war_red")
    m.box(3, -6, 13, 6, -4, 15, "corv_navy")                        # the pack
    m.box(3, -6, 14, 6, -4, 15, "gold")
    m.box(-7, 5, 13, -5, 7, 15, "orange2")                          # a mug
    return m


def stool():
    m = model(12, 12, 10)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    put(m, (r < 5.3) & (Z > 7) & (Z < 9), "wood_warm")
    put(m, (r < 5.3) & (r > 4.2) & (Z > 7) & (Z < 9), "wood_warm2")
    put(m, (r < 1.5) & (Z < 7), "steel2")
    put(m, (r < 4.6) & (Z < 1), "gunmetal2")
    return m


def easel(k):
    """A frame on three legs; the picture is a skyline at dusk, seen from its front (+x)."""
    m = model(18, 26, 38)
    for z in range(34):
        lean = -z * 0.12
        for y in (-7, 6):
            m.box(int(3 + lean), int(y * (1.1 - z * 0.012)), z, int(4 + lean), int(y * (1.1 - z * 0.012)) + 1, z + 1, "wood_warm")
        if z < 28:
            m.box(int(-7 + z * 0.22), 0, z, int(-6 + z * 0.22), 1, z + 1, "wood_warm2")
    m.box(1, -11, 12, 5, 11, 13, "wood_warm")
    m.box(1, -10, 13, 2, 10, 30, "ivory2")
    m.box(2, -10, 13, 3, 10, 30, "ivory")
    if k > 0:
        m.box(2, -10, 20, 3, 10, 30, "corv_navy")
        m.box(2, -10, 18, 3, 10, 21, "umbra_violet")
        m.box(2, 3, 25, 3, 6, 28, "ochre2")
    if k > 1:
        for y, h in ((-10, 22), (-7, 26), (-4, 21), (-1, 24), (2, 20), (5, 23), (8, 21)):
            m.box(2, y, 13, 3, min(y + 3, 10), h, "umbra_black")
    if k > 2:
        for i, (y, z) in enumerate(((-9, 19), (-6, 23), (-5, 20), (-6, 16), (0, 21), (0, 17), (3, 17), (6, 20), (6, 16), (9, 18), (-9, 15))):
            m.box(2, y, z, 3, y + 1, z + 1, ("lamp_amber", "neon_pink" if "neon_pink" in M else "war_red", "cyan_dim")[i % 3])
    return m


def hatch():
    m = model(40, 28, 24)
    X, Y, Z = grid(m)
    m.box(-12, -11, 0, 12, 11, 1, "umbra_black")
    m.box(-13, -12, 0, 13, 12, 2, "hazard")
    m.g[(np.abs(X) < 11) & (np.abs(Y) < 10) & (Z > 1)] = 0
    m.box(-11, -10, 1, 11, 10, 2, 0)
    for x in range(-12, 12, 4):
        m.box(x, -12, 1, x + 2, -10, 2, "dark")
        m.box(x, 10, 1, x + 2, 12, 2, "dark")
    m.box(-11, -10, 0, 11, 10, 1, "dark")
    for y, c in ((-7, "copper"), (-4, "war_red2"), (-1, "teal"), (3, "copper"), (6, "opt_iron2")):
        m.box(-11, y, 1, 11, y + 2, 2, c)
    m.box(-3, -8, 1, 3, 7, 3, "gunmetal")
    m.box(-1, -4, 3, 1, -2, 4, "lamp_green")
    m.box(-1, 2, 3, 1, 4, 4, "lamp_amber")
    for z in range(20):                                             # the plate, leaning on its stay
        y = 12 + z * 0.12
        m.box(-12, int(y), z, 12, int(y) + 1, z + 1, "gunmetal" if z % 5 else "gunmetal2")
    m.box(-9, 11, 14, -5, 12, 17, "hazard")
    m.box(15, -6, 0, 18, -3, 8, "opt_yellow")                       # a work lamp on its foot
    m.box(14, -7, 7, 19, -2, 12, "gunmetal2")
    m.box(13, -6, 8, 14, -3, 11, "lamp_white")
    return m


def tools():
    m = model(20, 12, 13)
    m.box(-9, -5, 0, 9, 5, 7, "war_red2")
    m.box(-9, -5, 6, 9, 5, 7, "red_dark")
    m.box(-7, -3, 7, 7, 3, 8, "dark")
    m.box(-8, 4, 7, 8, 6, 12, "war_red2")
    m.box(-5, -2, 7, -3, 0, 11, "steel")
    m.box(0, 0, 7, 1, 2, 12, "hazard")
    m.box(3, -2, 7, 6, -1, 10, "wood_warm")
    m.box(-1, -6, 3, 1, -5, 5, "brass")
    return m


def ball(k):
    m = model(10, 10, 9)
    X, Y, Z = grid(m)
    r = np.sqrt(X ** 2 + Y ** 2 + (Z - 4.5) ** 2)
    put(m, r < 4.4, "ivory")
    a = np.arctan2(Y, X if k == 0 else Z - 4.5)
    put(m, (r < 4.4) & (np.floor(a * 1.6) % 2 == 0), "orange")
    put(m, (r < 4.4) & (np.abs((Z - 4.5) if k == 0 else X) < 0.9), "corv_navy")
    return m


def hop():
    """Chalk on the ground, its first square at the near end (-x)."""
    m = model(122, 40, 1)
    m.book = "spray"
    row = 0
    def square(x, y, chalk):  # noqa: E306
        for a in range(17):
            for b in (0, 1, 15, 16):
                for q in ((x + a, y + b), (x + b, y + a)):
                    if (q[0] * 7 + q[1] * 3) % 13:                      # worn here and there
                        m.box(q[0], q[1], 0, q[0] + 1, q[1] + 1, 1, chalk)
    for two in (0, 0, 1, 0, 1, 0, 0):
        for y in ((-17, 0) if two else (-8,)):
            square(-60 + row * 17, y, ("sp_white", "sp_yellow", "sp_ice")[row % 3])
        row += 1
    return m


MODELS = {"case": case, "table": table, "stool": stool, "hatch": hatch, "tools": tools, "hop": hop}
MODELS.update({"easel_%d" % k: (lambda k=k: easel(k)) for k in range(4)})
MODELS.update({"ball_%d" % k: (lambda k=k: ball(k)) for k in range(2)})


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, make in MODELS.items():
        if not want or n in want:
            make().export("vx_pt_" + n, blend=False, preview=False)
            print(n)


if __name__ == "__main__":
    main()
