"""Galaxy at Large: WONDERS, the things worth finding that sell nothing: one
great piece per place, and small ones you may only notice the next time.
art/wonders.gd puts the parts together and moves them; planets/city_wonders.gd
and stations/deck_wonders.gd say where they stand.

Run from the repo root:
    python3 art/voxel/pipeline/wonders.py [names...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces. A model may be no wider than 16384 texels (width x height).

| Model | What |
|---|---|
| vx_wo_moon_base, _tree, _statue, _petal, _moth, _moth_f1 | Lowtown: the last tree of the moon in blossom on an island, and its gardener in stone |
| vx_wo_orrery_base, _column, _sun, _arm_0.._3, _p0.._p3, _moon | Concord Prime: a clockwork model of the home system |
| vx_wo_spring_back, _pool, _front, _tip, _tip_f1, _soaker, _soaker_v2, _soaker_f1 | Hearthmoor: a hot spring let into the plaza, with its regulars |
| vx_wo_boat, _v2, _v3 | paper boats with candles in them |
| vx_wo_chess, _chess_v2, _chess_v3, _bot_a, _bot_b | two old robots over a board; the game goes on between your visits |
| vx_wo_snowbot, _snowbot_s | robots somebody built out of snow |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import voxlib as V  # noqa: E402

TAU = math.tau


def grid(m):
    return np.broadcast_arrays(*m._grid())


def limb(m, a, b, r0, r1, mat):
    """A round bar from a to b, r0 thick to r1."""
    X, Y, Z = m._grid()
    a, b = np.asarray(a, float), np.asarray(b, float)
    v = b - a
    t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / max(float(v @ v), 1e-9), 0, 1)
    d = (X - a[0] - t * v[0]) ** 2 + (Y - a[1] - t * v[1]) ** 2 + (Z - a[2] - t * v[2]) ** 2
    m.fill(d <= (r0 + (r1 - r0) * t) ** 2, mat)


# ---------------------------------------------------------- the moon garden

def moon_base():
    """An island of moon rock and moss, open to the sky, water running off it."""
    m = V.Model(176, 96, 30)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 9, 5)
    n2 = F.noise3(m.g.shape, 3.4, 8)
    d = np.hypot(X / 82.0, Y / 43.0)
    top = 20 * np.clip(1.25 - d, 0, 1) ** 0.75 + (n - 0.5) * 13
    on = (d + (n - 0.5) * 0.24 < 0.97) & (Z < np.minimum(top + 3, 21))
    m.fill(on, "ter_rego2")
    m.fill(on & (n2 > 0.6), "ter_rego1")
    m.fill(on & (n2 < 0.33), "oru_stone")
    m.fill(on & (Z < 3), "oru_indigo")
    h = m.heights()[:, :, None]
    crust = on & (Z > h - 2)
    m.fill(crust & (n > 0.44), "leaf2")
    m.fill(crust & (n > 0.44) & (n2 > 0.52), "ter_grass2")
    m.fill(crust & (n > 0.56) & (n2 > 0.62), "ter_tip")
    rnd = random.Random(4)
    for s in (-1, 1):                                          # two rills down the front
        x0 = s * 60
        for y in range(-46, -8):
            w = 4 + 1.6 * math.sin(y * 0.3)
            xc = x0 + 4 * math.sin(y * 0.19 + s)
            col = (np.abs(X - xc) < w) & (np.abs(Y - y) < 0.6)
            zt = max(2.0, 15 * (1 - ((-8 - y) / 38.0) ** 1.4))
            m.g[col & (Z > zt)] = 0
            m.fill(col & (Z <= zt) & (Z > zt - 2), "liq_lit")
    for _ in range(26):                                        # flowers and glow caps
        a, k = rnd.uniform(0, TAU), rnd.uniform(0.72, 0.92)
        x, y = math.cos(a) * 82 * k, math.sin(a) * 43 * k
        i, j = int(x + 88), int(y + 48)
        hh = int(m.heights()[i, j])
        if hh < 4 or V.LIQ0 <= int(m.g[i, j, hh - 1]) < V.LIQ0 + 12:
            continue
        c = rnd.choice(("neon_pink", "oru_glow", "helix_glow", "oru_lilac"))
        m.box(x - 0.5, y - 0.5, hh, x + 0.5, y + 0.5, hh + 3, "ter_grass3")
        m.ellipsoid((x, y, hh + 4), (2.1, 2.1, 1.5), c)
    return m


def moon_tree():
    """An old tree on a mound, leaning out over the water in tiers of blossom
    that hangs in strings, and little lanterns somebody has tied in it."""
    m = V.Model(148, 88, 104)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 7, 3)
    n1 = F.noise3(m.g.shape, 2.3, 9)
    d = np.hypot(X / 40.0, Y / 34.0)
    mound = Z < 13 * np.clip(1.05 - d, 0, 1) ** 0.7 + (n - 0.5) * 5
    m.fill(mound & (d < 1), "ter_grass3")
    m.fill(mound & (d < 1) & (n1 > 0.5), "leaf1")
    m.fill(mound & (d < 1) & (n1 > 0.74), "oru_lilac")           # fallen petals
    m.fill(mound & (d < 1) & (n1 < 0.2), "oru_orchid")
    pond = np.hypot((X - 9) / 17.0, (Y + 17) / 11.5) + (n - 0.5) * 0.5       # a pond before it, stones round it
    m.fill((pond < 1.22) & (d < 1) & (Z < 9), "oru_stone3")
    m.g[(pond < 1.22) & (Z > 9)] = 0
    m.g[(pond < 1.0) & (Z > 7.5)] = 0
    m.fill((pond < 1.0) & (Z > 5) & (Z < 7.6), "liq_lit")
    for x, y in ((3, -20), (14, -13), (18, -20), (8, -24)):    # lily pads, one in flower
        m.fill((np.hypot(X - x, Y - y) < 2.6) & (Z > 7) & (Z < 8.4) & ~((X > x) & (np.abs(Y - y) < 0.8)), "ter_grass2")
    m.ellipsoid((14, -13, 9.5), (1.6, 1.6, 1.6), "neon_pink")
    m.ellipsoid((3, -20, 9.5), (1.6, 1.6, 1.6), "oru_pale")
    for k, (x, y) in enumerate(((-28, -14), (-22, -22), (-14, -27), (-20, -10), (29, -11), (30, -4), (-33, -6), (24, 2))):       # glow caps
        z = 6 + 3 * (k % 3)
        m.box(x - 0.5, y - 0.5, 4, x + 0.5, y + 0.5, 7 + z, "oru_pale")
        m.ellipsoid((x, y, 7 + z), (3.6 - k % 2, 3.6 - k % 2, 2.2), "helix_glow" if k % 2 else "neon_violet")
    # the trunk winds up in two limbs
    pts = [(-4, 0, 8), (-9, 1, 20), (-3, -2, 32), (6, 0, 42), (4, 2, 54)]
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        limb(m, a, b, 6.4 - k * 1.1, 5.3 - k * 1.1, "bark")
        limb(m, (a[0] + 2, a[1] - 2.6, a[2]), (b[0] - 2, b[1] - 2.6, b[2]), 2.6 - k * 0.4, 2.2 - k * 0.4, "wood_warm2")
    for a in range(6):
        t = a * TAU / 6 + 0.4
        limb(m, (-4, 0, 11), (-4 + math.cos(t) * 15, math.sin(t) * 12, 7), 3.2, 1.0, "bark")
    rnd = random.Random(12)
    tips = [(-54, -2, 44), (-48, 8, 50), (-40, -10, 54), (-26, 12, 64), (-12, -4, 78), (4, 12, 86), (16, 0, 84), (28, 12, 72), (36, -8, 62), (50, 2, 54), (-28, -14, 60), (12, 20, 78)]
    for k, p in enumerate(tips):
        f = pts[2] if p[0] < -8 else (pts[3] if p[0] > 8 else pts[4])
        mid = ((f[0] + p[0]) / 2, (f[1] + p[1]) / 2, (f[2] + p[2]) / 2 - 4)
        limb(m, f, mid, 2.7, 1.9, "bark")
        limb(m, mid, p, 1.9, 0.9, "bark2")
    for k, p in enumerate(sorted(tips, key=lambda q: q[2])):   # the blossom, dark under and pale on top
        for j in range(4):
            c = (p[0] + rnd.uniform(-7, 7), p[1] + rnd.uniform(-6, 6), p[2] + rnd.uniform(-3, 4))
            r = rnd.uniform(7.0, 10.5)
            dx, dy, dz = (X - c[0]) / r, (Y - c[1]) / r, (Z - c[2]) / (r * 0.55)
            q = dx * dx + dy * dy + dz * dz + (n1 - 0.5) * 1.05
            on = q < 1
            lit = ("oru_pale", "ad_lilac", "fabric_oat")[(k + j) % 3]
            m.fill(on, "oru_lilac2" if k % 2 else "oru_orchid")
            m.fill(on & (dz < -0.1), "oru_plum")
            m.fill(on & (dz < -0.5), "oru_plum2")
            m.fill(on & (dz > 0.25) & (n1 > 0.36), "oru_lilac" if k % 2 else "ad_pink")
            m.fill(on & (dz > 0.5) & (n1 > 0.46), lit)
    for k in range(46):                                        # strings of it
        a, q = k * 2.399, math.sqrt(rnd.uniform(0.15, 1))
        x, y = math.cos(a) * 58 * q - 5, math.sin(a) * 22 * q
        if abs(x) < 17 and y < 8:                              # leave the trunk in sight
            continue
        z1 = 60 - abs(x) * 0.3
        L = rnd.uniform(9, 25)
        for z in range(int(z1 - L), int(z1)):
            u = (z1 - z) / L
            if rnd.random() < 0.82:
                m.box(x + rnd.randint(-1, 0), y, z, x + 1, y + 1, z + 1, "oru_pale" if u > 0.75 else ("ad_lilac" if u > 0.4 else "oru_orchid"))
    for x, y, z in ((-30, -16, 38), (16, -16, 48), (38, -14, 38), (-14, -18, 48), (-55, -6, 28)):
        m.box(x, y, z + 5, x, y, z + 14, "corv_gold2")
        m.ellipsoid((x, y, z), (3.6, 3.6, 4.4), "neon_amber")
        m.box(x - 2, y - 2, z + 4, x + 2, y + 2, z + 5, "corv_gold2")
        m.box(x - 1, y - 1, z - 6, x + 1, y + 1, z - 4, "corv_gold2")
    return m


def moon_statue():
    """The gardener who planted it, in stone: an old suit sitting with its
    helmet off beside it, a lamp in its lap that is still lit."""
    m = V.Model(46, 40, 58)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 3, 21)
    st = "ter_rego1"
    m.ellipsoid((0, 4, 5), (17, 13, 9), "oru_stone")                # the boulder it sits on
    limb(m, (0, 4, 13), (0, 3, 29), 7.5, 8.5, st)                    # body, bent a little forward
    m.box(-7, 9, 14, 7, 15, 33, "ter_rego2")                         # the air pack
    m.box(-5, 15, 18, 5, 16, 29, "oru_stone2")
    m.ellipsoid((0, 2, 32), (9, 7, 3), "ter_rego2")                  # the open collar
    m.ellipsoid((0, 0, 40), (6, 6.5, 7), st)                         # the head, looking down at the pond
    m.ellipsoid((0, 2, 43), (6.6, 6.4, 5.4), "ter_rego2")
    m.box(-1, -7, 37, 1, -5, 40, st)
    for s in (-1, 1):
        m.box(s * 3 - 1, -7, 41, s * 3 + 1, -5, 41, "oru_stone2")
        limb(m, (s * 4.5, 2, 15), (s * 7, -10, 16), 4.6, 4.0, st)    # thighs, shins, boots
        limb(m, (s * 7, -10, 16), (s * 7, -11, 5), 3.8, 3.6, st)
        m.box(s * 7 - 4, -17, 0, s * 7 + 4, -8, 5, "ter_rego2")
        limb(m, (s * 9, 3, 28), (s * 12, -2, 20), 3.6, 3.2, st)      # arms round the lamp
        limb(m, (s * 12, -2, 20), (s * 4, -9, 21), 3.2, 2.8, st)
        m.fill((np.abs(X - s * 7) < 4.4) & (Y < -6) & (np.abs(Z - 11) < 0.8), "oru_stone2")
    m.box(-3, -12, 19, 3, -7, 20, "corv_gold2")
    m.box(-2, -11, 21, 2, -8, 26, "neon_amber")
    m.box(-3, -12, 27, 3, -7, 28, "corv_gold2")
    m.ellipsoid((17, -4, 5), (5.5, 5.5, 5.5), "ter_rego2")           # the helmet, a plant growing in it
    m.ellipsoid((17, -7, 5), (4, 4, 3.6), "umbra_black")
    m.ellipsoid((17, -9, 5), (2, 2, 2.4), "ter_grass2")
    m.ellipsoid((17, -10, 8), (1.4, 1.4, 1.4), "ad_pink")
    solid = m.g > 0
    top = solid & ~np.roll(solid, -1, 2)                             # moss on the shoulders and the boots
    m.fill(top & (n > 0.6) & (Z > 3) & (Z < 36), "leaf2")
    m.fill(top & (n > 0.68) & (Z < 34), "ter_grass2")
    return m


def moon_petal():
    m = F.Model(4, 4, 3)
    m.dot(0, 0, 1, "ad_pink", 1.1)
    m.dot(1, 0.5, 1.2, "ad_lilac", 0.7)
    return m


def _moth(up):
    m = F.Model(12, 9, 9)
    m.bar((0, -2.5, 3), (0, 2.5, 3), 0.7, "ad_cream")
    for s in (-1, 1):
        z = 6.6 if up else 3.2
        x = 2.6 if up else 5
        for y, r in ((1.4, 2.1), (-1.4, 1.5)):
            m.bar((0, y, 3), (s * x, y + 0.6, z), 0.5, "helix_glow", r2=r)
            m.dot(s * x * 0.8, y + 0.4, 3 + (z - 3) * 0.8 + 0.6, "ad_white", 0.8)
    return m


def moon_moth():
    return _moth(False)


def moon_moth_f1():
    return _moth(True)


# ------------------------------------------------------------- the orrery


def orrery_base():
    """A round dais: a dark star chart let into pale stone, a groove for each
    world, brass figures round the rim."""
    m = V.Model(152, 152, 12)
    X, Y, Z = grid(m)
    q = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    m.fill((q < 75) & (Z < 3), "helix_white2")
    m.fill((q < 72) & (Z < 6), "helix_white")
    m.fill((np.abs(q - 74) < 1) & (Z > 1) & (Z < 3), "corv_gold2")
    m.fill((q < 68) & (Z < 8), "corv_navy")
    m.fill((np.abs(q - 68.5) < 1.6) & (Z < 9), "brass")
    lid = (Z > 7) & (Z < 8)
    for r in (22, 34, 47, 61):
        m.fill((np.abs(q - r) < 1.0) & lid, "corv_gold")
        m.fill((np.abs(q - r) < 2.6) & (np.abs(q - r) >= 1.0) & lid, "corv_navy2")
    tick = np.abs(a * 72 / TAU - np.round(a * 72 / TAU)) * q * TAU / 72 < 0.55
    big = np.abs(a * 12 / TAU - np.round(a * 12 / TAU)) * q * TAU / 12 < 0.9
    m.fill(tick & (q > 64) & (q < 67) & lid, "corv_gold2")
    m.fill(big & (q > 51) & (q < 57) & lid, "corv_gold2")
    m.fill(big & (q > 69) & (q < 72) & (Z > 5) & (Z < 6), "oru_glow2")
    rnd = random.Random(8)
    for _ in range(150):                                       # stars, and lines between some
        t, r = rnd.uniform(0, TAU), rnd.uniform(24, 64)
        x, y = math.cos(t) * r, math.sin(t) * r
        m.fill((np.abs(X - x) < 0.6) & (np.abs(Y - y) < 0.6) & lid & (m.g == V.M["corv_navy"]), rnd.choice(("lamp_white", "helix_glow", "gold")))
    for k in range(4):                                         # steps' lamps
        t = k * TAU / 4 + TAU / 8
        m.fill((np.hypot(X - math.cos(t) * 73, Y - math.sin(t) * 73) < 3) & (Z < 5), "brass")
        m.fill((np.hypot(X - math.cos(t) * 73, Y - math.sin(t) * 73) < 2) & (Z >= 5) & (Z < 7), "oru_glow")
    m.fill((q < 13) & (Z < 11), "corv_gold2")
    m.fill((q < 11) & (Z < 12), "opt_iron2")
    return m


def _gear(m, z0, z1, r, teeth, mat, hole=0.0, spokes=5):
    X, Y, Z = grid(m)
    q = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    edge = r + np.where(np.abs((a * teeth / TAU) % 1 - 0.5) < 0.26, 2.0, 0.0)
    on = (q < edge) & (Z > z0) & (Z < z1)
    if hole:
        on &= (q > r * 0.72) | (q < hole) | (np.abs(np.sin(a * spokes / 2)) * q < 1.6)
    m.fill(on, mat)


def orrery_column():
    """The column: stacked gears, a collar for every arm."""
    m = V.Model(44, 44, 72)
    m.cylinder((0, 0, 0), 9, 6, "z", "corv_gold2")
    m.cylinder((0, 0, 0), 4.5, 71, "z", "brass")
    _gear(m, 5, 9, 17, 22, "corv_gold2", 6)
    _gear(m, 12, 15, 12, 16, "copper", 5)
    for z in (20, 30, 40, 50):
        m.cylinder((0, 0, z - 2), 7, 6, "z", "corv_gold2")
        m.cylinder((0, 0, z), 8, 2, "z", "gold")
    _gear(m, 25, 28, 10, 14, "copper", 5)
    m.cylinder((0, 0, 56), 5, 10, "z", "corv_gold2", r2=10)
    m.cylinder((0, 0, 66), 11, 3, "z", "gold")
    return m


def orrery_sun():
    """The sun in two brass hoops."""
    m = V.Model(64, 64, 64)
    X, Y, Z = grid(m)
    z = Z - 32
    n = F.noise3(m.g.shape, 5, 2)
    r = np.sqrt(X ** 2 + Y ** 2 + z ** 2)
    m.fill(r < 16, "oru_glow")
    m.fill((r < 16) & (n > 0.56), "fire_yellow")
    m.fill((r < 16) & (n > 0.68), "fire_orange")
    m.fill((r < 16) & (n < 0.3), "fire_white")
    for tilt, R, mat, mat2 in ((0.55, 29, "corv_gold", "corv_gold2"), (-0.9, 23, "gold", "copper")):
        c, s = math.cos(tilt), math.sin(tilt)
        u, w = X * c + z * s, -X * s + z * c
        q = np.hypot(u, Y)
        on = (np.abs(q - R) < 1.4) & (np.abs(w) < 1.4)
        m.fill(on, mat)
        m.fill(on & (np.abs((np.arctan2(Y, u) * 24 / TAU) % 1 - 0.5) < 0.12), mat2)
    m.cylinder((0, 0, 0), 2, 17, "z", "gold")
    return m


def _arm(L, k):
    """Points east, the collar in the middle, a weight at the short end."""
    m = V.Model(L * 2 + 6, 13, 9)
    X, Y, Z = grid(m)
    m.fill((np.hypot(X, Y) < 6) & (np.hypot(X, Y) > 0) & (Z < 5), "gold")
    m.box(0, -1, 1, L, 1, 3, "brass")
    m.box(0, 0, 3, L * 0.8, 0, 5, "corv_gold2")                 # its spine
    for x in range(8, int(L * 0.8), 6):
        m.box(x, 0, 2, x + 1, 0, 5, "corv_gold2")
    m.box(-15, -1, 1, 0, 1, 3, "brass")
    m.ellipsoid((-17, 0, 3), (4 + k * 0.4, 4 + k * 0.4, 3.6), "corv_gold2")
    m.cylinder((L, 0, 0), 2.6, 7, "z", "gold")
    return m


def _world(r, mats, seed, ring=None, bands=False):
    s = int(r * 2 + (r * 2.2 if ring else 4))
    m = V.Model(s, s, int(r * 2 + 4))
    X, Y, Z = grid(m)
    z = Z - r - 2
    n = F.noise3(m.g.shape, r * 0.55, seed)
    q = np.sqrt(X ** 2 + Y ** 2 + z ** 2)
    on = q < r
    if bands:
        n = (np.sin(z * 0.9 + (n - 0.5) * 3) + 1) / 2
    m.fill(on, mats[0])
    m.fill(on & (n > 0.5), mats[1])
    m.fill(on & (n > 0.63), mats[2])
    m.fill(on & (np.abs(z) > r * 0.86), mats[3])
    if ring:
        d = np.hypot(X, Y)
        w = z + X * 0.28
        for lo, hi, mat in ((1.32, 1.5, ring[0]), (1.56, 1.9, ring[1])):
            m.fill((d > r * lo) & (d < r * hi) & (np.abs(w) < 0.8), mat)
    m.box(-1, -1, 0, 1, 1, 3, "gold")
    return m


def orrery_p0():
    return _world(6.0, ("ad_rust", "ad_orange", "ad_maroon", "ad_coral"), 3)


def orrery_p1():
    return _world(9.0, ("ad_blue", "ad_green", "ad_lime", "ad_white"), 5)


def orrery_p2():
    return _world(12.5, ("ad_sand", "ad_cream", "ad_coral", "ad_brown"), 7, ("ad_cream", "ad_sand"), True)


def orrery_p3():
    return _world(8.0, ("ad_teal", "ad_ice", "ad_sky", "ad_white"), 9)


def orrery_moon():
    return _world(3.0, ("ad_silver", "ad_grey", "ad_silver", "ad_white"), 2)


# ---------------------------------------------------------- the hot spring


def _rock(m, c, r, seed, snow=True, mats=("rock3", "rock2", "rock1")):
    """A boulder with flat faces, snow lying on it."""
    X, Y, Z = m._grid()
    rnd = random.Random(seed)
    d = np.zeros(np.broadcast(X, Y, Z).shape)
    for _ in range(13):
        a, e = rnd.uniform(0, TAU), rnd.uniform(-0.4, 1.4)
        v = (math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))
        k = rnd.uniform(0.78, 1.0)
        d = np.maximum(d, ((X - c[0]) / r[0] * v[0] + (Y - c[1]) / r[1] * v[1] + (Z - c[2]) / r[2] * v[2]) / k)
    on = d < 1
    n = F.noise3(on.shape, 4, seed)
    m.fill(on, mats[0])
    m.fill(on & (n > 0.5), mats[1])
    m.fill(on & (n > 0.66), mats[2])
    if snow:                                                   # it lies where the stone is nearly level
        h = np.where(on.any(2), on.shape[2] - np.argmax(on[:, :, ::-1], 2), 0)
        flat = np.ones(h.shape, bool)
        for dx, dy in ((4, 0), (-4, 0), (0, 4), (0, -4)):
            flat &= np.abs(np.roll(h, (dx, dy), (0, 1)) - h) < 5
        deep = np.where(flat, 3.0, 0.0)[:, :, None] + (n - 0.5) * 3
        m.fill(on & (Z > h[:, :, None] - deep), "rock_ice")
        m.fill(on & (Z > h[:, :, None] - deep + 1.6), "white2")


def spring_pool():
    """A bath let into the plaza: the plaza's own dark tiles and cyan line run
    up to a low kerb, the water lies below it, and the snow that keeps
    blowing off the rocks thins out over the paving."""
    m = V.Model(236, 176, 18)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 16, 4)[:, :, :1]
    n2 = F.noise3(m.g.shape, 5, 6)[:, :, :1]
    n3 = F.noise3(m.g.shape, 1.3, 7)[:, :, :1]

    def tub(w, h):                                             # a rectangle with round corners
        return (np.abs(X / w) ** 5 + np.abs((Y - 2) / h) ** 5) ** 0.2
    out = np.hypot(X / 116.0, (Y - 6) / 84.0)
    deck = tub(84, 58) < 1
    m.fill(deck & (Z < 1), "deck2")
    m.fill(deck & (Z < 1) & ((np.floor(X) % 16 == 0) | (np.floor(Y) % 16 == 0)), "umbra_black")
    tile = (np.floor(X / 16) * 7 + np.floor(Y / 16) * 13) % 5
    m.fill(deck & (Z < 1) & (tile == 2) & (np.floor(X) % 16 > 0) & (np.floor(Y) % 16 > 0), "corv_navy")
    m.fill(deck & (tub(82.6, 56.6) > 1) & (Z < 2), "cyan_dim")
    wall, water = tub(72, 46), tub(65, 39)
    m.fill((wall < 1) & (Z < 5), "deck2")
    m.fill((wall < 1) & (Z >= 5) & (Z < 6), "rock4")
    m.fill((wall < 1) & (Z >= 5) & (Z < 6) & ((np.floor(X) % 16 == 0) | (np.floor(Y) % 16 == 0)), "rock3")
    m.g[(water < 1) & (Z >= 1)] = 0
    m.fill((water < 1) & (Z < 2), "liq_lit")
    m.fill((tub(66, 40) < 1) & (water >= 1) & (Z > 2) & (Z < 4), "cyan_dim")       # a light under the lip
    ledge = (water < 1) & (tub(57, 31) > 1) & (Y < -8)          # a step to sit on, just under water
    m.fill(ledge & (Z < 2) & (n3 > 0.62), "helix_white2")
    for k in range(3):                                         # steps down into it, a rail each side
        m.box(-13, -46 + k * 5, 1, 13, -42 + k * 5, 4 - k, "wood_warm" if k else "wood_warm2")
    for x in (-16, 16):
        limb(m, (x, -48, 1), (x, -48, 14), 0.9, 0.9, "corv_gold2")
        limb(m, (x, -48, 14), (x, -34, 8), 0.9, 0.9, "corv_gold2")
        limb(m, (x, -34, 8), (x, -34, 1), 0.9, 0.9, "corv_gold2")
    # the snow: deep by the rocks, a dusting of single flakes at its edge
    near = np.clip(1.12 - out, 0, 1) + np.clip((Y - 20) / 150.0, 0, 0.35)
    lie = near + (n - 0.5) * 1.05 + (n2 - 0.5) * 0.3
    lie = lie - np.where(Y < 0, np.clip(1.5 - np.abs(X) / 26.0, 0, 1), 0) * 0.7      # swept before the steps
    free = wall >= 1
    z0 = np.where(deck, 1, 0)
    m.fill(free & (out < 1) & (Z >= z0) & (Z < z0 + 1) & (lie + (n3 - 0.5) * 0.9 > 0.56), "rock_ice")
    m.fill(free & (out < 1) & (lie > 0.72) & (Z < 2 + (lie - 0.72) * 14), "rock_ice")
    m.fill(free & (out < 1) & (lie > 0.86) & (Z > 1) & (Z < 2 + (lie - 0.72) * 14) & (n3 > 0.55), "white2")
    m.fill((wall < 1) & (water >= 1) & (Z >= 6) & (Z < 7.4) & (n + (Y - 10) / 160.0 > 0.6), "rock_ice")
    return m


def spring_back():
    """The bath's back wall in the plaza's stone, and the rocks it was built
    against: the spring comes out hot between them."""
    m = V.Model(176, 50, 58)
    X, Y, Z = grid(m)
    for k, (x, y, r) in enumerate(((-64, 6, (18, 13, 17)), (-42, 9, (20, 13, 27)), (-17, 10, (18, 12, 37)), (18, 10, (20, 12, 42)), (44, 9, (20, 13, 26)), (65, 6, (17, 12, 15)))):
        _rock(m, (x, y, 0), r, 20 + k)
    wall = (np.abs(X) < 74) & (Y > -12) & (Y < -5)
    m.fill(wall & (Z < 11), "deck2")
    m.fill(wall & (Z < 11) & (np.floor(X) % 16 == 0), "umbra_black")
    m.fill(wall & (Z >= 11) & (Z < 13), "rock4")
    m.fill(wall & (Y < -11) & (Z > 7) & (Z < 9), "cyan_dim")
    n = F.noise3(m.g.shape, 5, 9)
    m.fill(wall & (Z >= 13) & (Z < 13 + (n - 0.42) * 14), "rock_ice")
    slot = np.abs(X - 1) < 7
    m.g[slot & (Y < -2) & (Z > 11)] = 0
    m.fill(slot & (Y > -13) & (Y < 4) & (Z >= 11) & (Z < 13), "corv_gold2")
    m.fill((np.abs(X - 1) < 5) & (Y > -14) & (Y < 0) & (Z >= 12) & (Z < 14), "liq_lit")
    m.fill((np.abs(X - 1) < 5) & (Y > -15) & (Y < -12) & (Z < 14), "liq_lit")
    m.fill((np.abs(X - 1) < 4) & (Y > -2) & (Y < 2) & (Z >= 13) & (Z < 27), "liq_lit")
    for x in (-60, 60):                                        # lamps on the wall's ends
        m.box(x - 5, -13, 13, x + 5, -4, 15, "corv_gold2")
        m.box(x - 3, -11, 15, x + 3, -6, 25, "neon_amber")
        for a in (-4, 3):
            m.box(x + a, -12, 15, x + a + 1, -11, 25, "umbra_black")
        m.box(x - 5, -13, 25, x + 5, -4, 27, "umbra_black")
        m.box(x - 4, -12, 27, x + 4, -5, 28.5, "rock_ice")
    return m


def spring_front():
    """On the kerb at the south edge: a folded towel, a tray with a pot and
    two cups."""
    m = V.Model(120, 14, 14)
    m.box(-52, -4, 0, -38, 4, 2, "ad_coral")
    m.box(-52, -4, 2, -38, 4, 3, "ad_cream")
    m.box(-51, -4, 3, -39, 4, 5, "ad_teal")
    m.box(34, -4, 0, 50, 4, 1, "wood_warm")
    m.ellipsoid((39, 0, 4), (3.4, 3.4, 3), "ad_teal")
    m.box(39, 0, 7, 39, 0, 8, "gold")
    for x in (45, 48):
        m.cylinder((x, 1 if x == 45 else -2, 1), 1.4, 2.6, "z", "ad_cream")
    return m


def _tip(down):
    """A length of cane on a pivot: it fills, tips, empties, and knocks."""
    m = F.Model(36, 14, 26)
    for y in (-4, 4):
        m.box(-1.5, y - 1, 0, 1.5, y + 1, 15, "wood_warm2")
    m.bar((0, -5, 13), (0, 5, 13), 0.8, "bark2")
    s = -5.5 if down else 4.5
    a, b = (-14, 0, 13 - s * 0.9), (14, 0, 13 + s)
    m.bar(a, b, 2.4, "ter_tip")
    for t in (0.12, 0.42, 0.74):
        p = [a[i] + (b[i] - a[i]) * t for i in range(3)]
        q = [a[i] + (b[i] - a[i]) * (t + 0.03) for i in range(3)]
        m.bar(p, q, 2.8, "ter_grass2")
    m.bar((13.5, 0, 13 + s * 0.96), (14.6, 0, 13 + s * 1.03), 1.6, "liq_lit")
    m.box(-17, -3, 0, -10, 3, 6, "oru_stone3")
    if down:
        m.bar((15, 0, 13 + s), (16, 0, 0.5), 1.0, "liq_lit")
    return m


def spring_tip():
    return _tip(False)


def spring_tip_f1():
    return _tip(True)


def _soaker(fur, fur2, hat, shut, small=False):
    """A round furry thing up to its chin in the water, facing south."""
    k = 0.72 if small else 1.0
    m = F.Model(34, 40, 28)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 1.6, 7)

    def blob(c, r, mat, rag=0.12):
        d = sum(((q - c[i] * k) / (r[i] * k)) ** 2 for i, q in enumerate((X, Y, Z)))
        m.fill(d + (n - 0.5) * rag < 1, mat)
    blob((0, 8, 0), (13, 12, 8), fur)                          # its back
    blob((0, 8, 1.5), (9, 8, 7.5), fur2)
    blob((0, -4, 6), (9.5, 10, 8.5), fur)                      # the head
    blob((0, -12, 4.5), (6.4, 5.6, 5.2), fur2)                 # a long blunt nose
    blob((0, -16.4, 6.6), (3, 1.8, 1.8), "bark2", 0)
    for s in (-1, 1):
        blob((s * 7.4, 0, 13), (2.4, 1.8, 2.8), fur2, 0)
        if shut:
            m.box((s * 6 - 2) * k, -13.2 * k, 9.4 * k, (s * 6 + 2) * k, -9 * k, 10.2 * k, "bark2")
        else:
            blob((s * 6.4, -10.4, 9.8), (1.5, 1.7, 1.7), "umbra_black", 0)
            blob((s * 6.4 - 0.5, -11.8, 10.6), (0.6, 0.6, 0.6), "ad_white", 0)
        blob((s * 5.2, -13.6, 5.4), (1.6, 1.4, 1.2), "ad_coral", 0)
    if hat == "fruit":
        blob((0, -3, 17), (3.6, 3.6, 3.2), "ad_orange", 0)
        blob((0.6, -3, 20.2), (1.8, 1, 0.8), "leaf3", 0)
    elif hat == "towel":
        m.box(-5.5 * k, -8 * k, 13.6 * k, 5.5 * k, 1 * k, 16.4 * k, "ad_white")
        m.box(-5.5 * k, -5 * k, 13.6 * k, 5.5 * k, -4 * k, 16.6 * k, "ad_coral")
    m.g[(Z < 0.6) & (np.hypot(X / 16, (Y - 2) / 19) > 1)] = 0
    return m


def spring_soaker():
    return _soaker("wood_warm2", "wood_warm", "fruit", False)


def spring_soaker_f1():
    return _soaker("wood_warm2", "wood_warm", "fruit", True)


def spring_soaker_v2():
    return _soaker("bark", "wood_warm2", "towel", True)


def spring_soaker_v3():
    return _soaker("wood_warm", "fabric_oat2", "", False, True)


# ------------------------------------------------------------ small things


def _boat(paper, shade):
    """Folded paper: a hull with high ends, the peak between, a candle."""
    m = F.Model(30, 15, 18)
    X, Y, Z = grid(m)
    u = np.abs(X) / 14.0
    wide = 5.6 * np.clip(1 - u ** 1.7, 0, 1) * (0.55 + 0.45 * np.clip(Z / 6, 0, 1))
    lip = 5 + 5.5 * u ** 2.2
    hull = (np.abs(Y) < wide + 0.5) & (Z < lip) & (u < 1)
    m.fill(hull, paper)
    m.fill(hull & (Z < 1.6), shade)
    m.fill(hull & (np.abs(Z - lip + 0.6) < 0.6), "ad_cream")
    m.g[(np.abs(Y) < wide - 0.8) & (Z > 2.5) & (u < 0.86)] = 0
    peak = (np.abs(Y) < 1.0 + (14 - Z) * 0.14) & (Z < 15 - np.abs(X) * 1.9) & (Z > 2.4)
    m.fill(peak, paper)
    m.fill(peak & (X > 0.4), shade)
    for s in (-1, 1):
        m.cylinder((s * 8.2, 0, 2.5), 1.2, 3.4, "z", "ad_cream")
        m.dot(s * 8.2, 0, 7, "fire_yellow", 1.1)
    return m


def boat():
    return _boat("ad_coral", "ad_red")


def boat_v2():
    return _boat("fabric_oat", "ad_sand")


def boat_v3():
    return _boat("ad_sky", "ad_blue")


def _chess(moves):
    """A barrel with a board on it."""
    m = F.Model(26, 24, 26)
    X, Y, Z = grid(m)
    m.cylinder((0, 0, 0), 8, 14, "z", "teal2")
    for z in (3, 10):
        m.cylinder((0, 0, z), 8.5, 1.2, "z", "steel2")
    m.box(-11, -10, 14, 11, 10, 16, "wood_warm2")
    top = (Z > 15.4) & (Z < 16.2) & (np.abs(X) < 10) & (np.abs(Y) < 9)
    dark = (np.floor((X + 10) / 2.5) + np.floor((Y + 10) / 2.25)) % 2 == 0
    m.fill(top, "ad_cream")
    m.fill(top & dark, "ad_brown")
    for x, y, mat, tall in moves:
        px, py = -8.75 + x * 2.5, -7.9 + y * 2.25
        m.bar((px, py, 16), (px, py, 17.6 + tall), 0.9, mat, r2=0.5)
        m.dot(px, py, 18.2 + tall, mat, 0.8)
    return m


def chess():
    return _chess([(0, 1, "ad_white", 0), (1, 3, "ad_white", 0), (0, 4, "ad_white", 2), (1, 6, "ad_white", 0), (3, 4, "ad_white", 1), (7, 2, "ad_red", 0), (6, 4, "ad_red", 0), (7, 5, "ad_red", 2), (5, 5, "ad_red", 1), (6, 7, "ad_red", 0)])


def chess_v2():
    return _chess([(0, 1, "ad_white", 0), (3, 3, "ad_white", 0), (0, 4, "ad_white", 2), (1, 6, "ad_white", 0), (5, 2, "ad_white", 1), (7, 2, "ad_red", 0), (4, 4, "ad_red", 0), (7, 5, "ad_red", 2), (6, 7, "ad_red", 0)])


def chess_v3():
    return _chess([(0, 4, "ad_white", 2), (5, 6, "ad_white", 1), (3, 3, "ad_white", 0), (7, 5, "ad_red", 2), (4, 4, "ad_red", 0)])


def _bot(body, trim, eye, scarf):
    """An old service robot on a crate, bent over the board, facing east."""
    m = F.Model(26, 24, 44)
    m.block(-9, -7, 0, 5, 7, 11, "wood_warm2", 0.5, "wood_warm")
    for z in (3, 7):
        m.box(-9.3, -7.3, z, 5.3, 7.3, z + 0.6, "bark")
    m.block(-6, -5.5, 11, 4, 5.5, 25, body, 1.5)
    m.block(-6.6, -4, 13, -5.6, 4, 23, trim, 0.5)
    m.box(3.8, -2.5, 15, 4.6, 2.5, 20, "dark")
    m.dot(4.8, -1, 18, "lamp_amber", 0.7)
    m.dot(4.8, 1.2, 18, "lamp_green", 0.7)
    if scarf:
        m.block(-5.5, -5, 24.5, 4.5, 5, 27.5, scarf, 1.5)
        m.box(3.5, -4.5, 18, 5.4, -2, 25, scarf)
    m.cylinder((0, 0, 25), 2, 4, "z", "steel2")
    m.block(-4, -5, 28, 6.5, 5, 37, body, 1.6, trim)
    m.box(6, -3.8, 30.5, 7.2, 3.8, 35, "dark")
    for y in (-2, 2):
        m.dot(7.2, y, 32.8, eye, 1.15)
    m.bar((-1, 0, 37), (-1, 0, 42), 0.5, "steel2")
    m.dot(-1, 0, 42.4, "lamp_red", 0.9)
    for s in (-1, 1):                                          # arms resting on its knees, legs down
        m.bar((-1, s * 6.6, 23), (3, s * 7.4, 16), 1.5, trim)
        m.bar((3, s * 7.4, 16), (9, s * 4.5, 17), 1.3, "steel2")
        m.bar((3, s * 3.5, 11.5), (9, s * 3.5, 10), 1.8, trim)
        m.bar((9, s * 3.5, 10), (9.5, s * 3.5, 1), 1.5, "steel2")
        m.block(7.5, s * 3.5 - 2, 0, 12.5, s * 3.5 + 2, 2.5, trim, 0.5)
    return m


def bot_a():
    return _bot("ochre", "opt_iron", "helix_glow", "ad_red")


def bot_b():
    return _bot("helix_white2", "blue2", "lamp_amber", None)


def _snowbot(k, scarf):
    m = F.Model(30 * k + 4, 24 * k + 4, 44 * k)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 2, 3)

    def ball(z, r):
        d = np.sqrt(X ** 2 + Y ** 2 + ((Z - z * k) * 1.08) ** 2) + (n - 0.5) * 1.2
        m.fill(d < r * k, "helix_white")
        m.fill((d < r * k) & (n < 0.36), "rock_ice")
    ball(8, 9.6)
    ball(20.5, 7.4)
    m.block(-6 * k, -5.5 * k, 26 * k, 6 * k, 5.5 * k, 35 * k, "helix_white", 1)     # a square head: it is a robot
    m.box(-5 * k, -6.4 * k, 29 * k, 5 * k, -5 * k, 33.5 * k, "dark")
    for s in (-1, 1):
        m.dot(s * 2.4 * k, -6.4 * k, 31.2 * k, "ad_orange", 1.2 * k)
        m.bar((s * 6 * k, 0, 22 * k), (s * 13 * k, -2 * k, (28 if s > 0 else 19) * k), 0.8 * k, "steel2")
        m.dot(s * 13.4 * k, -2 * k, (28.5 if s > 0 else 18.6) * k, "hazard", 1.8 * k)
    m.block(-6.6 * k, -6.4 * k, 24.4 * k, 6.6 * k, 6.4 * k, 27 * k, scarf, 1.5)
    m.box(2.5 * k, -7.6 * k, 17 * k, 5 * k, -5.8 * k, 25 * k, scarf)
    m.bar((0, 0, 35 * k), (0, 0, 40 * k), 0.5, "steel2")
    m.dot(0, 0, 41 * k, "lamp_red", 1.0)
    for z in (17, 21):
        m.dot(0, -7.2 * k, z * k, "dark", 0.9 * k)
    return m


def snowbot():
    return _snowbot(1.0, "ad_red")


def snowbot_s():
    return _snowbot(0.6, "ad_teal")


MODELS = {"vx_wo_" + n: f for n, f in list(globals().items()) if callable(f) and n in (
    "moon_base", "moon_tree", "moon_statue", "moon_petal", "moon_moth", "moon_moth_f1",
    "orrery_base", "orrery_column", "orrery_sun", "orrery_p0", "orrery_p1", "orrery_p2", "orrery_p3", "orrery_moon",
    "spring_pool", "spring_back", "spring_front", "spring_tip", "spring_tip_f1", "spring_soaker", "spring_soaker_f1", "spring_soaker_v2", "spring_soaker_v3",
    "boat", "boat_v2", "boat_v3", "chess", "chess_v2", "chess_v3", "bot_a", "bot_b", "snowbot", "snowbot_s")}
for _k, _r in enumerate((22, 34, 47, 61)):
    MODELS["vx_wo_orrery_arm_%d" % _k] = (lambda r=_r, k=_k: _arm(r, k))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or any(n.startswith("vx_wo_" + a) or n == a for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        m.extra["true_shade"] = True
        m.book = "ads"
        m.g[:, :, -1] = 0                                        # a full top layer would draw dark
        man = m.export(n, blend=not fast, preview=not fast)
        assert man["w"] * (man["depth"] + 1) <= 16384, (n, man["w"] * man["depth"])
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
