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
| vx_wo_rink_floor, _stag, _lights, _bench, vx_wo_skater, _v2, _v3, _v4 | Hearthmoor: an ice rink in the show floor round a beast carved out of ice |
| vx_wo_boat, _v2, _v3 | paper boats with candles in them |
| vx_wo_chess, _chess_v2, _chess_v3, _bot_a, _bot_b | two old robots over a board; the game goes on between your visits |
| vx_wo_snowbot, _snowbot_s | robots somebody built out of snow |
| vx_wo_wheel_garden, _stand, _f0 to _f3, _foam, vx_wo_lotus, _v2 | Bankside: a lantern wheel that lifts the river into a garden of basins |
| vx_wo_canary, _mouse_forge | small finds of Shaftside and Anvilgate |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import voxlib as V  # noqa: E402
import wonders_cities  # noqa: E402
import wonders_stations  # noqa: E402
import wonders_decks
import wonder_kit as kit  # noqa: E402
from wonder_kit import Fine, crown, finish, grid, limb, noise, water_flower  # noqa: E402

TAU = math.tau


# ---------------------------------------------------------- the moon garden

def moon_base():
    """An island of moon rock and moss, open to the sky, water running off it."""
    m = Fine(176, 96, 30)
    X, Y, Z = grid(m)
    n = noise(m, 9, 5)
    n2 = noise(m, 3.4, 8)
    d = np.hypot(X / 82.0, Y / 43.0)
    top = 20 * np.clip(1.25 - d, 0, 1) ** 0.75 + (n - 0.5) * 13
    on = (d + (n - 0.5) * 0.24 < 0.97) & (Z < np.minimum(top + 3, 21))
    m.fill(on, "ter_rego2")
    m.fill(on & (n2 > 0.6), "ter_rego1")
    m.fill(on & (n2 < 0.33), "oru_stone")
    m.fill(on & (Z < 3), "oru_indigo")
    h = m.heights()[:, :, None] * 0.5
    crust = on & (Z > h - 2)
    m.fill(crust & (n > 0.44), "leaf2")
    m.fill(crust & (n > 0.44) & (n2 > 0.52), "ter_grass2")
    m.fill(crust & (n > 0.56) & (n2 > 0.62), "ter_tip")
    rnd = random.Random(4)
    for s in (-1, 1):                                          # two rills down the front
        x0 = s * 60
        for y in np.arange(-46, -8, 0.5):
            w = 4 + 1.6 * math.sin(y * 0.3)
            xc = x0 + 4 * math.sin(y * 0.19 + s)
            col = (np.abs(X - xc) < w) & (np.abs(Y - y) < 0.3)
            zt = max(2.0, 15 * (1 - ((-8 - y) / 38.0) ** 1.4))
            m.g[col & (Z > zt)] = 0
            m.fill(col & (Z <= zt) & (Z > zt - 2), "liq_lit")
    for _ in range(26):                                        # flowers and glow caps
        a, k = rnd.uniform(0, TAU), rnd.uniform(0.72, 0.92)
        x, y = math.cos(a) * 82 * k, math.sin(a) * 43 * k
        i, j = int((x + 88) * 2), int((y + 48) * 2)
        k = int(m.heights()[i, j])
        hh = k * 0.5
        if hh < 4 or V.LIQ0 <= int(m.g[i, j, k - 1]) < V.LIQ0 + 12:
            continue
        c = rnd.choice(("neon_pink", "oru_glow", "helix_glow", "oru_lilac"))
        m.box(x - 0.5, y - 0.5, hh, x + 0.5, y + 0.5, hh + 3, "ter_grass3")
        m.ellipsoid((x, y, hh + 4), (2.1, 2.1, 1.5), c)
    return m


def moon_tree():
    """An old tree on a mound, leaning out over the water in tiers of blossom
    that hangs in strings, and little lanterns somebody has tied in it."""
    m = Fine(148, 88, 104)
    X, Y, Z = grid(m)
    n = noise(m, 7, 3)
    n1 = noise(m, 2.3, 9)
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
            crown(m, rnd, ((*c, r),), ("oru_plum2", "oru_plum", "oru_lilac2" if k % 2 else "oru_orchid", "oru_lilac" if k % 2 else "ad_lilac", ("oru_pale", "ad_lilac", "ad_cream")[(k + j) % 3]), 0.8)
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
                for q in (-0.7, 0.7):
                    m.dot(x + q * (1.2 - u) + rnd.uniform(-0.2, 0.2), y + 0.4, z + 0.5 + q * 0.4, "oru_pale" if u > 0.75 else ("ad_lilac" if u > 0.4 else "oru_orchid"), 0.62)
    for x, y, z in ((-30, -16, 38), (16, -16, 48), (38, -14, 38), (-14, -18, 48), (-55, -6, 28)):
        m.box(x, y, z + 5, x, y, z + 14, "corv_gold2")
        m.ellipsoid((x, y, z), (3.6, 3.6, 4.4), "neon_amber")
        m.box(x - 2, y - 2, z + 4, x + 2, y + 2, z + 5, "corv_gold2")
        m.box(x - 1, y - 1, z - 6, x + 1, y + 1, z - 4, "corv_gold2")
    return m


def moon_statue():
    """The gardener who planted it, in stone: an old suit sitting with its
    helmet off beside it, a lamp in its lap that is still lit."""
    m = Fine(46, 40, 58)
    X, Y, Z = grid(m)
    n = noise(m, 3, 21)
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
    """A round dais in two steps of jointed stone: a dark star chart let into
    it, a groove for each world, the hours and the constellations in brass."""
    m = Fine(152, 152, 12)
    X, Y, Z = grid(m)
    q = np.hypot(X, Y)
    a = np.arctan2(Y, X) * 72 / TAU                              # seventy-two parts of the round
    n = noise(m, 7, 3)
    m.fill((q < 75) & (Z < 3), "ter_conc2")
    m.fill((q < 72) & (Z < 6), "ter_conc")
    for r, z0, z1 in ((75, 0, 3), (72, 3, 6)):                   # joints between the stones, each course broken over the last
        j = np.abs((a / 3 + (0.5 if z0 else 0)) % 1 - 0.5) * 3 * q * TAU / 72 < 0.3
        m.fill(j & (q < r) & (q > r - 5) & (Z >= z0) & (Z < z1), "rock1")
    m.fill((np.abs(q - 74.5) < 0.5) & (Z >= 2.5) & (Z < 3), "corv_gold2")
    m.fill((q < 71.5) & (q > 70.5) & (Z >= 5.5) & (Z < 6), "corv_gold2")
    m.fill((q < 68) & (Z < 8), "corv_navy2")
    m.fill((q < 68) & (Z >= 7) & (Z < 8) & (n > 0.6), "corv_navy")
    m.fill((np.abs(q - 68.5) < 1.5) & (Z < 8.5), "corv_gold2")
    m.fill((np.abs(q - 68.5) < 0.6) & (Z < 9), "corv_gold")
    lid = (Z > 7.5) & (Z < 8)
    for r in (22, 34, 47, 61):                                   # a groove, a rail each side of it
        m.fill((np.abs(q - r) < 0.8) & (Z > 7) & (Z < 8), 0)
        m.fill((np.abs(q - r) < 0.8) & (Z > 6.5) & (Z < 7), "umbra_black")
        m.fill((np.abs(np.abs(q - r) - 1.4) < 0.55) & lid, "corv_gold2")
    arc = q * TAU / 72
    m.fill((np.abs(a - np.round(a)) * arc < 0.3) & (q > 64.5) & (q < 66.5) & lid, "corv_gold2")
    m.fill((np.abs(a / 6 - np.round(a / 6)) * 6 * arc < 0.55) & (q > 63.5) & (q < 67) & lid, "corv_gold")
    m.fill((np.abs(q - 67) < 0.3) & lid, "corv_gold2")
    rnd = random.Random(8)
    for _ in range(420):                                         # stars, most of them faint
        t, r = rnd.uniform(0, TAU), rnd.uniform(16, 63)
        if min(abs(r - g) for g in (22, 34, 47, 61)) > 2.5:
            m.box(math.cos(t) * r, math.sin(t) * r, 7.6, math.cos(t) * r + 0.45, math.sin(t) * r + 0.45, 7.9, rnd.choice(("solar_line", "blue2", "blue2", "ad_silver")))
    for k in range(11):                                          # and figures drawn between the bright ones
        t, r = k * TAU / 11 + 0.2, (28, 40.5, 54)[k % 3]
        p = None
        for i in range(rnd.randint(4, 6)):
            e = (math.cos(t) * r, math.sin(t) * r, 7.75)
            if p:
                m.bar(p, e, 0.3, "solar_line")
            m.box(e[0] - 0.7, e[1] - 0.7, 7.5, e[0] + 0.7, e[1] + 0.7, 8, "ad_cream")
            p = e
            t += rnd.uniform(4, 8) / r
            r = min(max(r + rnd.uniform(-4, 4), (25, 37.5, 51)[k % 3]), (31, 43.5, 57)[k % 3])
    for k in range(12):                                          # a stud on the step at each hour, four of them lamps
        t = k * TAU / 12 + TAU / 24
        x, y = math.cos(t) * 73.2, math.sin(t) * 73.2
        if k % 3 == 1:
            m.cylinder((x, y, 3), 1.8, 1.5, "z", "corv_gold2")
            m.ellipsoid((x, y, 5), (1.2, 1.2, 1.2), "oru_glow")
        else:
            m.dot(x, y, 3, "corv_gold", 0.8)
    m.fill((q < 13) & (Z < 9.5), "corv_gold2")
    m.fill((q < 12) & (Z < 11), "opt_iron2")
    m.fill((q < 12) & (q > 11) & (Z >= 10.5) & (Z < 11), "corv_gold")
    for k in range(16):
        t = k * TAU / 16
        m.dot(math.cos(t) * 12.4, math.sin(t) * 12.4, 9.6, "steel", 0.6)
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
    """The column: a fluted shaft through stacked gears, a collar for every
    arm, the cup that holds the sun."""
    m = Fine(44, 44, 72)
    X, Y, Z = grid(m)
    q, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((q < 4.5 + 0.35 * np.sign(np.sin(a * 12))) & (Z < 71), "corv_gold2")
    m.fill((q < 4.2) & (Z < 71), "steel2")
    m.cylinder((0, 0, 0), 9.5, 2, "z", "corv_gold2")
    m.cylinder((0, 0, 2), 8, 2.5, "z", "corv_gold")
    m.cylinder((0, 0, 4.5), 6.5, 1, "z", "corv_gold2")
    _gear(m, 6, 9, 17, 36, "corv_gold2", 6, 6)
    m.fill((np.abs(q - 14.6) < 0.4) & (Z > 8.5) & (Z < 9), "corv_gold")
    _gear(m, 12, 14.5, 12, 28, "copper", 5, 5)
    _gear(m, 25, 27, 10, 24, "copper", 5, 5)
    _gear(m, 35, 36.5, 8.5, 20, "steel", 5, 4)
    for x, y, r, teeth, z in ((13, 9, 5, 14, 12), (-13, 7, 6, 16, 12), (11, -11, 4, 12, 6)):      # small ones in mesh with them, on their own pins
        w, b = np.hypot(X - x, Y - y), np.arctan2(Y - y, X - x)
        m.fill((w < r + 0.9 * (np.sin(b * teeth) > 0)) & (Z > z) & (Z < z + 2), "corv_gold")
        m.fill((w < r - 1.4) & (w > 1.8) & (np.sin(b * 4) > -0.5) & (Z > z) & (Z < z + 2), 0)
        m.fill((w < 0.9) & (Z < z + 3), "steel")
    for z in (20, 30, 40, 50):                                   # collars: a race between two lips
        m.fill((q < 7) & (Z > z - 2) & (Z < z + 4), "corv_gold2")
        m.fill((q < 8) & (((Z > z - 0.5) & (Z < z + 0.5)) | ((Z > z + 2) & (Z < z + 3))), "corv_gold")
        m.fill((q < 7.4) & (Z > z + 0.5) & (Z < z + 2) & (np.sin(a * 14) > 0), "bare_metal")
    m.cylinder((0, 0, 55), 5.5, 1, "z", "corv_gold")
    m.cylinder((0, 0, 56), 5, 10, "z", "corv_gold2", r2=10)
    m.fill((Z > 57) & (Z < 65.5) & (q > 5 + (Z - 56) * 0.5 - 0.7) & (q < 5.4 + (Z - 56) * 0.5) & (np.sin(a * 9) > 0.55), "umbra_black")
    m.cylinder((0, 0, 66), 11, 1, "z", "corv_gold")
    m.cylinder((0, 0, 67), 10, 1.5, "z", "corv_gold2")
    return m


def orrery_sun():
    """The sun, grained and spotted, in two graduated hoops."""
    m = Fine(64, 64, 64)
    X, Y, Z = grid(m)
    z = Z - 32
    n, f = noise(m, 6, 2), noise(m, 2.2, 4)
    r = np.sqrt(X ** 2 + Y ** 2 + z ** 2)
    on = r < 16 + 0.5 * (f > 0.62)
    w = f * 0.6 + n * 0.4
    m.fill(on, "ad_orange")
    m.fill(on & (w > 0.44), "fire_orange")
    m.fill(on & (w > 0.52), "ad_yellow")
    m.fill(on & (w > 0.66), "ad_cream")
    m.fill(on & (n < 0.27) & (f < 0.6), "ad_rust")               # its spots
    for tilt, R, mat, mat2 in ((0.55, 29, "corv_gold", "corv_gold2"), (-0.9, 23, "corv_gold2", "copper")):
        c, s = math.cos(tilt), math.sin(tilt)
        u, h = X * c + z * s, -X * s + z * c
        q, a = np.hypot(u, Y), np.arctan2(Y, u) / TAU
        m.fill((np.abs(q - R) < 1.1) & (np.abs(h) < 1.3), mat)
        m.fill((np.abs(q - R) < 1.5) & (np.abs(np.abs(h) - 1.0) < 0.3), mat2)             # a lip along each edge
        m.fill((q > R) & (q < R + 1.2) & (np.abs(h) < 0.7) & ((a * 72) % 1 < 0.3), "umbra_black")
        m.fill((np.abs(q - R) < 1.9) & (np.abs(h) < 1.7) & (np.abs((a * 4) % 1 - 0.5) < 0.03), "steel")
    m.fill((np.hypot(X, Y) < 1.6) & (z < -15), "corv_gold2")
    return m


def _arm(L, k):
    """Points east, the collar in the middle: two rails with lattice between,
    a turned weight at the short end."""
    m = Fine(L * 2 + 6, 13, 9)
    X, Y, Z = grid(m)
    q = np.hypot(X, Y)
    m.fill((q < 6) & (Z < 5), "corv_gold2")
    m.fill((q < 6.4) & (((Z > 0.5) & (Z < 1.5)) | ((Z > 3.5) & (Z < 4.5))), "corv_gold")
    end = L - 1
    for s in (-1, 1):
        m.bar((4, s * 2.2, 2), (end, s * 0.9, 2), 0.6, "corv_gold2")
        m.bar((-4, s * 1.8, 2), (-15, s * 1.2, 2), 0.6, "corv_gold2")
    m.bar((4, 0, 4.6), (L * 0.85, 0, 2.4), 0.5, "corv_gold")
    for i, x in enumerate(range(7, int(end), 3)):                # the lattice
        y = 2.2 - 1.3 * x / L
        m.bar((x, y * (1 if i % 2 else -1), 2), (x + 3, -y * (1 if i % 2 else -1), 2), 0.36, "corv_gold2")
        if i % 2 == 0 and x < L * 0.8:
            m.bar((x, 0, 2), (x, 0, 4.6 - 2.2 * x / (L * 0.85)), 0.36, "steel")
    R = 4 + k * 0.4
    m.ellipsoid((-17, 0, 3), (R, R, 3.6), "corv_gold2")
    m.fill((np.abs(X + 17) < 0.5) & (((X + 17) / R) ** 2 + (Y / R) ** 2 + ((Z - 3) / 3.6) ** 2 < 1.2), "corv_gold")
    m.cylinder((L, 0, 0), 2.4, 4, "z", "corv_gold2")
    m.cylinder((L, 0, 4), 1.4, 3, "z", "steel")
    return m


def _world(r, seed, paint, ring=None):
    """One of the worlds on its pin. `paint(m, on, lat, n, f)` colours it: lat
    -1 to 1 from pole to pole, n and f the broad and the fine noise."""
    s = int(r * 2 + (r * 2.2 if ring else 4))
    m = Fine(s, s, int(r * 2 + 4))
    X, Y, Z = grid(m)
    z = Z - r - 2
    q = np.sqrt(X ** 2 + Y ** 2 + z ** 2)
    paint(m, q < r, z / r, noise(m, r * 0.6, seed), noise(m, r * 0.22, seed + 1))
    if ring:
        d, w = np.hypot(X, Y) / r, z + X * 0.28
        for lo, hi, mat in ring:
            m.fill((d > lo) & (d < hi) & (np.abs(w) < 0.4), mat)
    m.box(-0.8, -0.8, 0, 0.8, 0.8, 3, "corv_gold")
    return m


def orrery_p0():
    """The small burnt one: dark plains, a few cracks still lit."""
    def paint(m, on, lat, n, f):
        m.fill(on, "ad_rust")
        m.fill(on & (n * 0.6 + f * 0.4 > 0.52), "ad_brown")
        m.fill(on & (n < 0.36), "ad_maroon")
        m.fill(on & (np.abs(f - 0.5) < 0.025), "ad_orange")
    return _world(6.0, 3, paint)


def orrery_p1():
    """Home: seas with shallows round the land, cloud, two caps of ice."""
    def paint(m, on, lat, n, f):
        h = n * 0.72 + f * 0.28
        m.fill(on, "ad_navy")
        m.fill(on & (h > 0.42), "ad_blue")
        m.fill(on & (h > 0.49), "ad_teal")
        m.fill(on & (h > 0.52), "ad_green")
        m.fill(on & (h > 0.6), "ad_olive")
        m.fill(on & (h > 0.68), "ad_sand")
        m.fill(on & (np.abs(lat) > 0.86 + 0.1 * (f - 0.5)), "ad_ice")
        m.fill(on & (np.abs(f - 0.5 + 0.25 * np.sin(lat * 7)) < 0.025), "ad_silver")
    return _world(9.0, 5, paint)


def orrery_p2():
    """The banded giant with its rings, a storm in the south."""
    def paint(m, on, lat, n, f):
        b = np.sin(lat * 11 + (n - 0.5) * 2.2 + (f - 0.5) * 1.4)
        m.fill(on, "ad_sand")
        m.fill(on & (b > 0.35), "ad_cream")
        m.fill(on & (b < -0.45), "ad_brown")
        m.fill(on & (np.abs(b) < 0.12), "ad_rust")
        X, Y, _ = grid(m)
        for a in (0.4, 0.4 + math.pi):
            d = np.hypot((X * -math.sin(a) + Y * math.cos(a)) / 3.4, (lat + 0.32) * 12.5 / 1.9)
            m.fill(on & (X * math.cos(a) + Y * math.sin(a) > 0) & (d < 1), "ad_rust")
            m.fill(on & (X * math.cos(a) + Y * math.sin(a) > 0) & (d < 0.55), "ad_coral")
    return _world(12.5, 7, paint, ((1.3, 1.42, "ad_brown"), (1.45, 1.6, "ad_sand"), (1.6, 1.66, "ad_bark"), (1.66, 1.8, "ad_cream"), (1.85, 1.92, "ad_sand")))


def orrery_p3():
    """The ice world: pale plates with blue seams."""
    def paint(m, on, lat, n, f):
        m.fill(on, "solar_line")
        m.fill(on & (n > 0.56), "ad_ice")
        m.fill(on & (n < 0.42), "ad_teal")
        m.fill(on & (np.abs(n - 0.5 + (f - 0.5) * 0.25) < 0.02), "ad_blue")
        m.fill(on & (np.abs(lat) > 0.88), "ad_ice")
    return _world(8.0, 9, paint)


def orrery_moon():
    def paint(m, on, lat, n, f):
        m.fill(on, "ad_silver")
        m.fill(on & (n < 0.45), "ad_grey")
    return _world(3.0, 2, paint)


# ---------------------------------------------------------- the ice rink


def _cut(X, Y, w, h, c):
    """Inside a rectangle with its corners cut off at 45 degrees?"""
    return (np.abs(X) < w) & (np.abs(Y) < h) & (np.abs(X) + np.abs(Y) < w + h - c)


def rink_floor():
    """A sheet of ice frozen over the show floor: pale and hard, scored by
    skates, a low navy board round it, swept snow along the board and a
    little frost on the paving."""
    m = Fine(272, 192, 11, "wonders")
    X, Y, Z = grid(m)
    big, mid, fine = (noise(m, c, s)[:, :, :1] for c, s in ((24, 4), (8, 11), (1.6, 8)))
    q = ((np.abs(X) / 108.0) ** 3.6 + (np.abs(Y) / 66.0) ** 3.6) ** (1 / 3.6)     # a rounded oblong: 1 on its edge
    e = 0.5                                                              # how far outside the ice, in voxels, evenly all round
    out = (q - 1) / np.maximum(np.hypot(np.gradient(q, axis=0), np.gradient(q, axis=1)), 1e-6)
    flat, ice = Z < 1, out < 0
    way = (np.abs(X) < 15) & (Y < 0)
    frost = np.clip(1 - (out + (big - 0.5) * 16) / 22, 0, 1)
    m.fill(flat & ~ice & (fine < frost ** 2 * 0.7), "ri_snow3")
    depth = big + (mid - 0.5) * 0.12
    m.fill(ice & flat, "ri_ice")
    m.fill(ice & flat & (depth > 0.56), "ri_ice2")
    m.fill(ice & flat & (depth < 0.42), "ri_ice3")
    for rx, ry, x0, y0, a0 in ((88, 54, 0, 0, 0), (91, 56, 1, 0, 2), (84, 51, -2, 1, 4), (56, 33, 0, 0, 1), (59, 35, -2, 1, 3), (13, 8, 80, -42, 0), (17, 11, -72, 36, 2), (9, 6, 82, -41, 5)):
        r = np.hypot((X - x0) / rx, (Y - y0) / ry)                       # the lines the skates leave
        ang = np.arctan2(Y - y0, X - x0)
        m.fill(ice & flat & (np.abs(r - 1) < e / ry) & (np.sin(ang * 2 + a0) > -0.5), "ri_line")
    for x0, y0, a, n in ((-60, -30, 0.3, 26), (30, 44, -0.2, 30), (62, 14, 1.1, 20), (-88, 6, 1.4, 18), (4, -48, 0.1, 34)):
        for k in range(n):
            x, y = x0 + k * math.cos(a), y0 + k * math.sin(a) + 0.02 * (k - n / 2) ** 2
            m.fill(flat & ice & (np.abs(X - x) < 0.5) & (np.abs(Y - y) < 0.3), "ri_line")
    m.fill(flat & ice & (out > -1.6), "ri_edge")                            # shadow under the board
    m.fill((out >= 0) & (out < 3) & (Z < 4), "corv_navy")
    m.fill((out >= 1) & (out < 2) & (Z < 5), "corv_gold")
    corner = np.clip((np.abs(X) / 108.0) * (np.abs(Y) / 66.0) * 1.5 - 0.35, 0, 1)
    wide = 5 + 8 * corner + 6 * (big - 0.4) + np.where(Y > 40, 3, 0)          # deepest in the corners, where a broom leaves it
    heap = (2 + 5 * corner + 3 * big) * np.sqrt(np.clip(1 - ((out - 3) / np.maximum(wide, 1)) ** 2, 0, 1))
    bank = (out >= 3) & (Z < heap)
    m.fill(bank, "ri_snow")
    m.fill(bank & (Z < heap - 1.5), "ri_snow2")
    m.g[np.broadcast_to(way & (out >= 0), m.g.shape)] = 0                       # the way in, with a mat to stamp on
    m.fill(way & (out >= 0) & (out < 14) & flat, "corv_navy2")
    m.fill(way & (out >= 0) & (out < 14) & flat & (np.floor(X) % 4 == 0), "corv_gold2")
    return m


def rink_stag():
    """Carved out of one block of ice and lit from below: the antlered beast
    of the forests outside, head up, one foreleg lifted."""
    m = Fine(74, 40, 116, "wonders")
    X, Y, Z = grid(m)
    ice, pale = "ri_stag", "ri_stag2"
    drift = noise(m, 6, 15)
    m.fill(Z < 9 * np.clip(1.5 - np.hypot(X / 24.0, Y / 13.0), 0, 1) + 2.4 * drift - 0.9, "ri_snow")   # snow banked up round its foot
    k = np.clip((Z - 9) / 12.0, 0, 1)
    m.fill((Z >= 3) & (Z < 18) & _cut(X, Y, 27 - 3 * k, 13 - 2 * k, 6), ice)     # what is left of the block
    m.ellipsoid((-3, 0, 50), (20, 9, 11), ice)                             # body, chest
    m.ellipsoid((12, 0, 53), (11, 9.5, 13), ice)
    m.ellipsoid((-17, 0, 51), (10, 8.6, 11), ice)
    for y, (a, b, c) in ((-5, ((-19, 46), (-24, 32), (-20, 16))), (5, ((-17, 46), (-15, 31), (-12, 16))), (5, ((14, 45), (15, 31), (14, 16))), (-5, ((16, 47), (27, 40), (22, 27)))):
        limb(m, (a[0], y, a[1]), (b[0], y, b[1]), 5.0, 3.0, ice)           # legs
        limb(m, (b[0], y, b[1]), (c[0], y, c[1]), 2.8, 2.0, ice)
        m.ellipsoid((c[0] + 1, y, c[1]), (3, 2.4, 2.2), ice)
    limb(m, (17, 0, 58), (24, -1, 78), 7.5, 5.0, ice)                       # neck, a ruff of icicles under it
    for i in range(9):
        x = 17 + i * 1.1
        limb(m, (x, (-1) ** i * 2, 60 + i * 2), (x + 2.4, (-1) ** i * 2.4, 51 + i * 2.1), 1.7, 0.6, pale)
    limb(m, (23, -1, 80), (35, -3, 77), 5.0, 2.8, ice)                       # head
    m.ellipsoid((22.5, -1, 81), (5.4, 4.8, 5.2), ice)
    for s in (-1, 1):
        limb(m, (19, -1 + s * 4, 83), (15, -1 + s * 9, 86), 1.9, 0.8, ice)    # ears
        p = [(21, -1 + s * 3, 85), (15, -1 + s * 10, 95), (13, -1 + s * 14, 106), (18, -1 + s * 15, 113)]
        for a, b in zip(p, p[1:]):
            limb(m, a, b, 1.9, 1.5, pale)
        for a, b in ((p[1], (24, -1 + s * 11, 102)), (p[2], (6, -1 + s * 16, 111)), (p[1], (6, -1 + s * 12, 99)), (p[0], (29, -1 + s * 5, 94)), (p[2], (22, -1 + s * 17, 108))):
            limb(m, a, b, 1.6, 0.7, pale)
    limb(m, (-26, 0, 55), (-31, 0, 50), 3.0, 1.4, pale)
    m.box(27, -6.5, 79, 28, -5, 80, "corv_navy")                             # an eye
    n = noise(m, 5, 41)
    solid = m.g == V.M[ice]
    top = solid & (np.roll(m.g, -1, 2) == 0)
    m.fill(solid & (np.roll(m.g, 1, 2) == 0) & (Z > 18), "ri_stag3")            # under its belly and jaw
    m.fill(top, pale)                                                     # frost on its back
    m.fill(solid & (Z < 18) & (n > 0.56), "ri_stag3")
    m.fill(solid & (Z < 7), "ri_glow")                                    # the lamp under it
    return m


def rink_lights():
    """Three slim masts and a string of lamps between them."""
    m = Fine(216, 10, 62)
    for x in (-104, 0, 104):
        m.box(x - 3, -3, 0, x + 3, 3, 3, "corv_navy")
        m.box(x - 1, -1, 3, x + 1, 1, 56, "corv_navy2")
        m.box(x - 2, -2, 54, x + 2, 2, 57, "corv_gold")
    for i in np.arange(-103, 104, 0.5):
        u = (abs(i) % 104) / 104.0
        z = 54 - 14 * math.sin(math.pi * u)
        m.box(i, 0, z, i + 0.5, 0.5, z + 0.5, "st_ink2")
        if abs(i) % 13 == 6:
            m.box(i, 0, z - 1.5, i + 0.5, 0.5, z, "corv_gold")
            m.ellipsoid((i + 0.25, 0.25, z - 3), (1.5, 1.5, 1.9), ("neon_amber", "fire_white", "helix_glow")[int(abs(i) // 13) % 3])
    return m


def rink_bench():
    """A bench by the way in, and a rack of skates in every size."""
    m = Fine(66, 20, 24)
    m.box(-30, -4, 5, -4, 4, 7, "corv_navy")
    m.box(-30, -4, 7, -4, 4, 8, "corv_gold2")
    for x in (-27, -9):
        m.box(x, -3, 0, x + 2, 3, 5, "opt_iron")
    m.box(-22, -3, 8, -15, 2, 10, "ad_coral")                                # a pair of mittens left behind
    m.box(4, 0, 0, 30, 5, 18, "corv_navy2")
    m.box(3, -1, 17, 31, 6, 19, "corv_gold")
    for r in range(2):
        m.box(5, -4, 2 + r * 8, 29, 0, 3 + r * 8, "corv_gold2")
        for k in range(4):
            x, z = 7 + k * 6, 3 + r * 8
            c = ("ad_cream", "ad_red", "ad_teal", "ad_yellow", "ad_pink", "ad_cream", "ad_blue", "ad_lilac")[r * 4 + k]
            m.box(x, -4, z, x + 3, -1, z + 1, "steel")
            m.box(x, -4, z + 1, x + 3, -1, z + 3, c)
            m.box(x, -2, z + 3, x + 3, -1, z + 5, c)
    return m


def _skater(body, scarf, kind):
    """A small robot on skates, facing east, as tall as the people round it:
    gliding on one foot with its arms out, pushing a chair, or in a spin."""
    m = F.Model(30, 22, 24)
    m.box(-2, -2, 0, 4, -1, 1, "steel")                                      # the skate it stands on
    m.box(-1, -2, 1, 1, 0, 6, "steel2")
    if kind == "glide":
        limb(m, (-1, 1, 6), (-7, 1.6, 4), 1.1, 0.9, "steel2")
        m.box(-11, 1, 2, -6, 2, 3, "steel")
    else:
        m.box(-1, 1, 1, 1, 2, 6, "steel2")
        m.box(-2, 1, 0, 4, 2, 1, "steel")
    m.box(-2, -3, 6, 3, 3, 12, body)
    m.box(-3, -3, 11, 3, 3, 13, scarf)
    limb(m, (-3, 1, 12), (-8, 2, 13), 0.9, 0.6, scarf)
    m.box(-3, -3, 13, 3, 3, 18, body)
    m.box(3, -2, 14, 4, 2, 17, "umbra_black")
    for y in (-2, 1):
        m.box(4, y, 15, 5, y + 1, 16, "neon_cyan")
    m.box(-3, -3, 18, 3, 3, 19, scarf)                                         # a woolly hat
    m.box(-2, -2, 19, 2, 2, 20, scarf)
    m.box(-1, -1, 20, 1, 1, 21, "helix_white")
    for s in (-1, 1):
        if kind == "push":
            limb(m, (0, s * 3.4, 10), (7, s * 2.6, 9), 0.9, 0.8, body)
        elif kind == "spin":
            limb(m, (0, s * 3, 11), (0, s * 1.2, 22), 0.9, 0.7, body)
        else:
            limb(m, (0, s * 3.4, 11), (0.6, s * 8.4, 12), 0.9, 0.8, body)
    if kind == "push":
        m.box(7, -3, 0, 13, 3, 1, "steel")
        for y in (-3, 2):
            m.box(7, y, 1, 8, y + 1, 10, "wood_warm2")
            m.box(12, y, 1, 13, y + 1, 5, "wood_warm2")
        m.box(7, -3, 5, 13, 3, 6, "wood_warm")
        m.box(7, -3, 8, 8, 3, 10, "wood_warm")
    return m


def skater():
    return _skater("corv_navy", "ad_red", "glide")


def skater_v2():
    return _skater("ad_cream", "ad_teal", "push")


def skater_v3():
    return _skater("ochre", "ad_lilac", "spin")


def skater_v4():
    return _skater("rust_streak", "ad_yellow", "glide")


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


# ------------------------------------------------------- the lantern wheel

BASINS = ((-6, 6, 25, 20, 44), (36, 0, 27, 22, 29), (76, -7, 27, 22, 14))      # middle, half its size, height of the rim


def wheel_garden():
    """Three stone basins stepping down out of the river, each spilling into
    the next, planted all round: what the wheel lifts runs back through them."""
    m = Fine(214, 78, 66)
    X, Y, Z = grid(m)
    X, Y = X + 0.0, Y + 0.0
    n = noise(m, 8, 31)
    n1 = noise(m, 2.6, 32)
    rnd = random.Random(8)
    for k, (cx, cy, rx, ry, h) in enumerate(BASINS):
        d = ((np.abs(X - cx) / rx) ** 2.6 + (np.abs(Y - cy) / ry) ** 2.6) ** (1 / 2.6)
        a = np.arctan2((Y - cy) / ry, (X - cx) / rx)
        body = (d < 1) & (Z < h)
        course = (Z / 6).astype(int)
        joint = ((Z % 6) < 1) | (np.abs(((a / TAU * 22 + course * 0.5) % 1.0) - 0.5) < 0.035)
        m.fill(body, "oru_stone3")
        m.fill(body & (n1 > 0.55), "oru_stone")
        m.fill(body & joint & (d > 0.93), "oru_indigo")
        m.fill((d < 1.05) & (Z >= h - 3) & (Z < h), "ter_rego1")                # the lip, a band of light under it
        m.fill((d < 1.0) & (d > 0.95) & (Z >= h - 5) & (Z < h - 3), "neon_amber")
        m.fill((d < 1.06) & (Z < 4), "oru_indigo")
        m.fill((d < 0.86) & (Z >= h - 3) & (Z < h), 0)
        m.fill((d < 0.86) & (Z >= h - 5) & (Z < h - 2), "liq_lit")
        moss = (d > 0.9) & (d < 1.06) & (Z < h) & (Z > h - 14 * n ** 1.5 * 1.6) & (n > 0.5)
        m.fill(moss & (m.g > 0), "ad_pine")
        m.fill(moss & (m.g > 0) & (n1 > 0.55), "ad_green")
    for x0, x1, y, z1, z0 in ((-14, 2, -15, 43, 0), (22, 42, -23, 28, 0), (68, 88, -30, 13, 0)):     # sheets over the front lips
        for x in range(x0, x1):
            jag = 0.8 * math.sin(x * 1.7)
            m.fill((np.abs(X - x - 0.5) < 0.6) & (Y < y + 4) & (Y > y - 1.6 + jag) & (Z < z1 - 1), "liq_coolant")
            m.fill((np.abs(X - x - 0.5) < 0.6) & (Y < y + 9) & (Y >= y - 1) & (Z < z1 - 1) & (Z > z1 - 5), "liq_coolant")
            m.fill((np.abs(X - x - 0.5) < 0.6) & (Y < y + 9) & (Y > y - 2) & (Z >= z1 - 1), 0)
            for _ in range(2):                                   # spray where it lands
                fx, fy = x + rnd.uniform(-2, 2), y - rnd.uniform(1.5, 5)
                m.box(fx, fy, 0, fx + 1, fy + 1, 1, rnd.choice(("ad_ice", "ad_sky")))
    for k in range(2):                                          # and the steps between them
        cx, cy, rx, ry, h = BASINS[k]
        h2 = BASINS[k + 1][4]
        x = cx + rx * 0.9
        m.fill((np.abs(Y - cy + 1) < 5.5) & (X > x - 5) & (X < x + 5) & (Z >= h2 - 3) & (Z < h - 1), "liq_coolant")
        m.fill((np.abs(Y - cy + 1) < 5.5) & (X > x - 5) & (X < x + 5) & (Z >= h - 1), 0)
        m.fill((np.abs(Y - cy + 1) < 7) & (X > x + 4) & (X < x + 8) & (Z >= h2 - 2) & (Z < h2 - 1) & (n1 > 0.55), "ad_ice")
    # the trough from the wheel
    m.box(-56, 1, 60, -20, 11, 62, "corv_gold2")
    m.box(-56, 1, 62, -20, 2, 65, "corv_gold2")
    m.box(-56, 10, 62, -20, 11, 65, "corv_gold2")
    m.box(-56, 3, 62, -19, 9, 64, "liq_coolant")
    m.fill((X > -20) & (X < -17) & (Y > 3) & (Y < 10) & (Z > 41) & (Z < 63), "liq_coolant")
    for x in (-50, -30):
        for y in (2, 10):
            m.box(x - 1, y - 1, 0, x + 1, y + 1, 60, "oru_indigo")
    # planting: ferns on the back lips, reeds in the corners, flowers and pads
    G = ("ad_pine", "ad_teal", "ad_green", "ad_lime")          # greens that stay green under a violet sky
    for cx, cy, rx, ry, h in BASINS:
        for _ in range(20):
            a = rnd.uniform(0.25, math.pi - 0.1)
            x, y = cx + math.cos(a) * rx * 0.9, cy + math.sin(a) * ry * 0.88
            L = rnd.uniform(7, 15)
            for _b in range(5):
                b = rnd.uniform(0, TAU)
                p = np.array((x, y, h - 1.0))
                for q in range(1, 5):
                    t = q / 4.0
                    e = np.array((x + math.cos(b) * 6 * t ** 1.5, y + math.sin(b) * 5 * t ** 1.5, h - 1 + L * (1.3 * t - 0.4 * t * t)))
                    limb(m, p, e, 0.9 - 0.3 * t, 0.7 - 0.3 * t, G[3 if q == 4 and rnd.random() < 0.2 else min(2, q - 1)])
                    p = e
        for _ in range(9):                                      # tails of leaf over the front lip
            a = rnd.uniform(math.pi + 0.35, TAU - 0.25)
            x, y = cx + math.cos(a) * rx * 1.03, cy + math.sin(a) * ry * 1.03
            kit.trail(m, rnd, x, y, h, h - rnd.uniform(6, 16))
        for _ in range(6):
            a, q = rnd.uniform(0, TAU), rnd.uniform(0.25, 0.68)
            x, y = cx + math.cos(a) * rx * q, cy + math.sin(a) * ry * q
            r = rnd.uniform(2.6, 4.2)
            m.fill((np.hypot(X - x, Y - y) < r) & (Z >= h - 2) & (Z < h - 1) & ~((X > x) & (np.abs(Y - y) < 0.9)), rnd.choice(("ad_teal", "ad_green")))
        for _ in range(3):
            a, q = rnd.uniform(0, TAU), rnd.uniform(0.3, 0.6)
            water_flower(m, cx + math.cos(a) * rx * q, cy + math.sin(a) * ry * q, h - 1, rnd.choice(("ad_pink", "ad_cream")), 0.8)
    m.g[:, :, -1] = 0
    return m


def lotus():
    m = Fine(14, 14, 10)
    water_flower(m, 0, 0, 1, "ad_pink", 1.15)
    return m


def lotus_v2():
    m = Fine(14, 14, 10)
    water_flower(m, 0, 0, 1, "ad_cream", 1.15)
    return m


WHEEL_R, WHEEL_N, WHEEL_F, AXLE = 40, 12, 4, 38         # its foot is under water


def _wheel(f):
    """The wheel, standing east to west: two brass rims, a bucket with a
    lantern under it at every spoke. f: how far it is on to the next bucket."""
    m = Fine(100, 18, 100)
    X, Y, Z = grid(m)
    c = 50.0
    r, a = np.hypot(X, Z - c), np.arctan2(Z - c, X)
    side = np.abs(np.abs(Y) - 6) < 1.2
    m.fill((np.abs(r - WHEEL_R) < 1.8) & side, "corv_gold2")
    m.fill((np.abs(r - WHEEL_R + 3) < 1.0) & side, "oru_indigo")
    m.fill((np.abs(r - 19) < 1.1) & side, "corv_gold2")
    m.fill((r < 7) & (np.abs(Y) < 8.5), "oru_indigo")
    m.fill((r < 4.6) & (np.abs(Y) < 9), "corv_gold")
    for i in range(WHEEL_N):
        q = -(i + f / WHEEL_F) * TAU / WHEEL_N
        u, w = math.cos(q), math.sin(q)
        along, off = X * u + (Z - c) * w, np.abs(-X * w + (Z - c) * u)
        m.fill((off < 1.0) & (along > 6) & (along < WHEEL_R - 1) & (np.abs(np.abs(Y) - 6) < 0.8), "wood_warm2")
        bx, bz = u * (WHEEL_R + 1), c + w * (WHEEL_R + 1)
        m.fill((np.abs(X - bx) < 5) & (np.abs(Y) < 7) & (Z > bz - 3) & (Z < bz + 3), "wood_warm")          # the bucket hangs level
        m.fill((np.abs(X - bx) < 5) & (np.abs(Y) < 7) & (Z > bz - 3) & (Z < bz + 2) & (np.abs((X - bx) % 2.5) < 0.5), "wood_warm2")       # its staves
        m.fill((np.abs(X - bx) < 5.2) & (np.abs(Y) < 7.2) & (np.abs(Z - bz + 1.5) < 0.4), "opt_iron")
        m.fill((np.abs(X - bx) < 5.6) & (np.abs(Y) < 7.6) & (Z > bz + 2) & (Z < bz + 3.2), "corv_gold2")
        full = u < 0.35 and w > -0.95 and not (w < 0 and u > -0.2)
        m.fill((np.abs(X - bx) < 4) & (np.abs(Y) < 6) & (Z > bz + 1.2) & (Z < bz + 3.2), "liq_coolant" if full else 0)
        lx, lz = u * (WHEEL_R - 9), c + w * (WHEEL_R - 9)
        m.ellipsoid((lx, -7, lz), (3.0, 2.0, 3.4), ("neon_amber", "ad_coral")[i % 2])
        m.fill((np.abs(X - lx) < 1.6) & (np.abs(Y + 7) < 1.6) & (np.abs(np.abs(Z - lz) - 3.2) < 0.7), "oru_indigo")
    m.g[:, :, :(50 - AXLE) * 2] = 0
    return m


def wheel_f0():
    return _wheel(0)


def wheel_f1():
    return _wheel(1)


def wheel_f2():
    return _wheel(2)


def wheel_f3():
    return _wheel(3)


def wheel_stand():
    """What holds it up in front: two legs out of a stone foot to the axle."""
    m = Fine(66, 8, AXLE + 8)
    m.box(-31, -4, 0, -17, 4, 5, "oru_stone3")
    m.box(17, -4, 0, 31, 4, 5, "oru_stone3")
    for s in (-1, 1):
        limb(m, (s * 24, 0, 4), (0, 0, AXLE), 2.6, 2.2, "oru_indigo")
        limb(m, (s * 24, -2, 5), (s * 2, -2, AXLE - 2), 1.0, 1.0, "corv_gold2")
        m.ellipsoid((s * 24, -1, 6), (5, 3, 2.4), "ad_green")
    m.cylinder((0, 0, AXLE), 5, 7, "y", "corv_gold")
    m.ellipsoid((0, -3.4, AXLE), (2.4, 1, 2.4), "neon_amber")
    return m


def wheel_foam():
    """The river breaking round its foot."""
    m = F.Model(92, 40, 2)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 4, 41)
    for k, c in enumerate(("ad_ice", "ad_sky", "ad_teal")):
        d = np.hypot(X / (34 + k * 5), Y / (9 + k * 4))
        m.fill((np.abs(d - 1) < 0.05) & (n > 0.44 + 0.05 * k) & (Z < 1), c)
    return m


def canary():
    """Shaftside: the old gas-warning robot, a tin bird on the open door of
    its cage."""
    m = F.Model(40, 28, 52)
    m.cylinder((0, 0, 0), 9, 2, "z", "wood_warm2")
    limb(m, (0, 0, 2), (0, 0, 20), 1.4, 1.2, "opt_iron")
    m.cylinder((0, 0, 20), 9.5, 2, "z", "brass")
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    bars = np.abs(np.sin(a * 7)) < 0.16
    m.fill((np.abs(r - 9) < 0.8) & bars & (Z > 21) & (Z < 36) & ~((X > 2) & (Y < 0)), "brass")
    dome = np.sqrt(X ** 2 + Y ** 2 + (Z - 36) ** 2)
    m.fill((np.abs(dome - 9) < 0.8) & (bars | (np.abs(Z - 36) < 0.8)) & (Z >= 35.5), "brass")
    m.ellipsoid((0, 0, 46.5), (1.6, 1.6, 1.8), "corv_gold")
    m.box(-5, -1, 27, 5, 0, 28, "wood_warm")                        # an empty perch
    limb(m, (3, -8.5, 22), (15, -12, 22), 0.8, 0.8, "brass")         # the door stands open
    limb(m, (3, -8.5, 34), (15, -12, 34), 0.8, 0.8, "brass")
    for k in range(5):
        limb(m, (3 + k * 3, -8.5 - k * 0.9, 22), (3 + k * 3, -8.5 - k * 0.9, 34), 0.5, 0.5, "brass")
    m.ellipsoid((13, -11.5, 38.5), (4.4, 3.2, 3.6), "ad_yellow")     # the bird
    m.ellipsoid((9.5, -12.5, 42.5), (2.8, 2.6, 2.6), "ad_yellow")
    m.box(6, -13.4, 42, 7, -12, 43, "ad_orange")
    m.ellipsoid((9, -15, 43), (0.8, 0.6, 0.8), "umbra_black")
    limb(m, (16, -11, 39), (21, -10, 42), 1.8, 1.0, "steel2")
    m.ellipsoid((14, -14.4, 38.6), (2.8, 0.8, 2), "steel")
    return m


def mouse_forge():
    """Anvilgate: a forge the size of a shoebox behind the big one, two robots
    no bigger than mice at work in it."""
    m = F.Model(52, 34, 34)
    m.box(-22, 0, 0, 8, 12, 14, "rusty")                             # an ammunition box on its side
    m.box(-20, -1, 2, 6, 9, 12, "umbra_black")
    m.box(-23, -1, 13, 9, 13, 15, "opt_iron")
    m.box(-18, 6, 2, -6, 9, 7, "opt_iron2")
    m.box(-16, 5, 3, -8, 7, 6, "fire_orange")
    m.box(-14, 4, 3, -10, 6, 5, "fire_yellow")
    m.cylinder((-12, 9, 14), 2, 11, "z", "opt_iron2")
    m.cylinder((-12, 9, 24), 2.8, 1.6, "z", "rusty")
    m.cylinder((0, -5, 0), 2.6, 4, "z", "wood_warm2")                # an anvil made of a bolt
    m.box(-3, -7, 4, 3, -3, 6, "steel")
    m.box(-1, -6, 6, 2, -4, 7, "fire_orange")
    for x, y, c, e in ((-7, -6, "brass", "neon_cyan"), (9, -5, "copper", "neon_amber")):
        m.box(x - 2, y - 2, 1.5, x + 2, y + 2, 6, c)
        m.box(x - 2.4, y - 2.4, 6.6, x + 2.4, y + 2.4, 10.4, "steel")
        m.box(x - 1.6, y - 3, 8, x - 0.6, y - 2.2, 9, e)
        m.box(x + 0.6, y - 3, 8, x + 1.6, y - 2.2, 9, e)
        for q in (-1, 1):
            m.ellipsoid((x + q * 2.8, y, 11.4), (1.5, 0.7, 1.5), c)    # round ears
            m.box(x + q * 1.2 - 0.6, y - 1, 0, x + q * 1.2 + 0.6, y + 1, 1.5, "opt_iron2")
    limb(m, (-5, -7, 5), (-2, -6, 11), 0.6, 0.6, "steel")
    m.box(-3.4, -7.4, 10.4, -0.6, -4.6, 12.4, "steel2")
    limb(m, (7, -6, 4), (3, -5.4, 6.5), 0.5, 0.5, "steel")
    for k in range(4):                                               # what they make: tiny horseshoes, in a row
        m.box(15 + (k % 2) * 4, -8 + (k // 2) * 5, 0, 17 + (k % 2) * 4, -6 + (k // 2) * 5, 1.4, "steel")
    return m


MODELS = {"vx_wo_" + n: f for n, f in list(globals().items()) if callable(f) and n in (
    "moon_base", "moon_tree", "moon_statue", "moon_petal", "moon_moth", "moon_moth_f1",
    "orrery_base", "orrery_column", "orrery_sun", "orrery_p0", "orrery_p1", "orrery_p2", "orrery_p3", "orrery_moon",
    "rink_floor", "rink_stag", "rink_lights", "rink_bench", "skater", "skater_v2", "skater_v3", "skater_v4",
    "boat", "boat_v2", "boat_v3", "chess", "chess_v2", "chess_v3", "bot_a", "bot_b", "snowbot", "snowbot_s", "canary", "mouse_forge",
    "wheel_garden", "wheel_stand", "wheel_f0", "wheel_f1", "wheel_f2", "wheel_f3", "wheel_foam", "lotus", "lotus_v2")}
for _k, _r in enumerate((22, 34, 47, 61)):
    MODELS["vx_wo_orrery_arm_%d" % _k] = (lambda r=_r, k=_k: _arm(r, k))


MODELS.update(wonders_cities.MODELS)
MODELS.update(wonders_stations.MODELS)
MODELS.update(wonders_decks.MODELS)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or any(n.startswith("vx_wo_" + a) or n == a for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        if type(m) is kit.Fine:
            kit.aged(m)
        if isinstance(m, F.Model) and m.sx * m.sz > 7000:        # may want slabs
            finish(m, n)
            print(n, "%dx%dx%d, fine" % (m.sx, m.sy, m.sz))
            continue
        m.extra["true_shade"] = True
        m.book = m.book or "ads"
        m.g[:, :, -1] = 0                                        # a full top layer would draw dark
        man = m.export(n, blend=not fast, preview=not fast)
        assert man["w"] * (man["depth"] + 1) <= 16384, (n, man["w"] * man["depth"])
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
