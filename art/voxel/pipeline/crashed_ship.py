"""The capital ship that came down (planets/big_gen.gd lays it out,
crashed_ship.gd plays it): a warship in two halves on open ground.

    vx_dw_deck_<0..4>       a deck plate, 48 units: whole, worn, holed, grate, buckled
    vx_dw_hull_<0..2>       the far side of the hull standing up behind the deck
    vx_dw_low_<0..2>        what is left of the near side: low, torn
    vx_dw_rib               a bare frame, curving in over the deck
    vx_dw_roof_<0..3>       top of the stern: armour, a dorsal gun, a vent, the bridge
    vx_dw_bow, _engine      the nose, buried; an engine bell
    vx_dw_bulk              a bulkhead with its door gone
    vx_dw_reactor, _off     the leaking core; the same once it is shut down
    vx_dw_valve, _console, _recorder, _bunks, _pipe, _gun, _chunk_<0..2>
    vx_dw_heap_<0..2>       wreckage over the side hatch: whole, half, gone
    vx_dw_tent_<p|c>, _sled the two crews' camps
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402
import settlement as S  # noqa: E402

M = V.M
HULL = ("war_gun2", "war_gun", "gunmetal")            # a grey navy ship with a rust red band
TRIM = "war_red2"


def soot(m, seed, k=0.62, scale=9.0):
    n = V.noise3(m.g.shape, scale, seed)
    keep = np.isin(m.g, V.KEEP)
    m.fill((m.g > 0) & ~keep & (n > k), "soot")
    m.fill((m.g > 0) & ~keep & (n < 0.3) & (V.noise3(m.g.shape, 4.0, seed + 1) > 0.62), "rust_streak")


def tear(m, seed, top, rough=7.0):
    """Rip the upper edge: nothing on this ship ends in a straight line."""
    _X, _Y, Z = m._grid()
    n = V.noise3(m.g.shape, 7.0, seed)[:, :, :1] * 0.7 + V.noise3(m.g.shape, 2.2, seed + 3)[:, :, :1] * 0.3
    cut = top - rough + n * rough * 2.0
    m.g[(Z > cut)] = 0
    ed = (Z > cut - 1.0) & (m.g > 0)
    m.fill(ed & (n > 0.5), "steel2")


def deck(k):
    m = V.Model(33, 33, 4)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.box(-16.4, -16.4, 0, 16.4, 16.4, 2.5, "gunmetal2")
    for i in range(2):
        for j in range(2):
            x, y = -16 + i * 16, -16 + j * 16
            c = ("hdeck", "hdeck2", "hdeck", "hdeck3")[(i * 2 + j + k) % 4]
            m.box(x + 0.4, y + 0.4, 2, x + 15.6, y + 15.6, 3, c)
            for q in ((x + 1.6, y + 1.6), (x + 14.4, y + 1.6), (x + 1.6, y + 14.4), (x + 14.4, y + 14.4)):
                m.dot(q[0], q[1], 3, "steel2", 0.6)
    n = V.noise3(m.g.shape, 6.0, 70 + k)
    m.fill((Z > 2) & (m.g > 0) & (n > 0.7), "grime")
    if k == 1:
        m.fill((np.abs(Y - 9) < 1) & (Z > 2) & (m.g > 0) & (n < 0.6), "hazard")
    if k == 2:                                          # burnt through: cables and frames below
        d = np.hypot(X + 2, Y - 1) + (n - 0.5) * 11
        m.g[(d < 9) & (Z > 1)] = 0
        m.fill((d < 9) & (Z < 1), "soot")
        m.fill((d < 10.4) & (d > 9) & (m.g > 0), "steel2")
        for q in (-5, 1, 5):
            m.bar((q, -9, 1.2), (q + 2, 10, 1.4), 0.5, ("red_dark", "copper", "dark")[q % 3])
    if k == 3:
        a = (np.abs(X) < 11) & (np.abs(Y) < 11)
        m.g[a & (Z > 1)] = 0
        m.fill(a & (Z < 1), "dark")
        m.fill(a & ((np.mod(X, 2.5) < 0.8) | (np.mod(Y, 5) < 0.8)) & (Z > 1.6) & (Z < 2.6), "steel2")
    if k == 4:
        m.fill((np.abs(X * 0.6 + Y - 2 + (n - 0.5) * 6) < 1.2) & (Z > 1.4), 0)
        m.fill((np.abs(X * 0.6 + Y - 4.4 + (n - 0.5) * 6) < 1.2) & (Z > 2) & (Z < 3.6), "steel2")
    soot(m, 90 + k, 0.72)
    m.soft = False
    return m


def hull(k):
    """Seen from inside: frames, lockers, pipes, a lit strip long dead."""
    m = V.Model(33, 16, 46)
    rnd = random.Random(k)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    lean = (Z / 40.0) ** 2 * 7.0                          # it curves in overhead
    on = (Y > 1.5 - lean) & (Y < 5.5 - lean)
    S.patch(m, on, HULL, 11 + k, 9.0, (0.36, 0.72))
    m.fill((Y > 5.0 - lean) & (Y < 6.2 - lean) & (np.mod(Z, 9) > 0.5), "war_gun")
    m.fill((Y > 5.0 - lean) & (Y < 6.4 - lean) & (Z > 24) & (Z < 29), TRIM)
    for x in (-15.5, 0, 15.5):
        m.fill((np.abs(X - x) < 1.3) & (Y > -1.5 - lean) & (Y < 3 - lean), "gunmetal2")
        for z in np.arange(4, 40, 5.0):
            m.dot(x, -1.6 - (z / 40) ** 2 * 7, z, "steel2", 0.6)
    for z in (8, 27):
        m.fill((np.abs(Z - z) < 0.9) & (Y > 0 - lean) & (Y < 2 - lean), "steel2")
    if k == 0:
        for x in (-12, -7, 4, 9):
            m.block(x, -3.5, 1, x + 4.2, 2, 18, rnd.choice(("steel2", "blue2", "steel2")), 0.5)
            m.box(x + 0.8, -4, 12, x + 3.4, -3.4, 15, "dark")
            m.dot(x + 3.4, -3.8, 9, "brass", 0.5)
    if k == 1:
        for i, z in enumerate((13, 17, 21)):
            m.bar((-17, -0.6 - i * 0.7, z), (17, -0.6 - i * 0.7, z + (i == 1)), 1.1, ("copper", "pipe", "red_dark")[i])
        m.bar((6, -1.2, 17), (6, -4, 0), 1.0, "pipe")
        m.dot(6, -3.0, 12, "red", 1.7)
    if k == 2:
        m.block(-10, -3, 6, 9, 2, 19, "gunmetal", 1)
        for i in range(3):
            m.box(-8.6 + i * 6, -3.6, 9, -4 + i * 6, -2.6, 16, ("dark", "teal_glow_dim", "dark")[i])
        m.sag((9, -2, 18), (16, -3, 6), 6, 0.45, "dark")
    m.fill((np.abs(Z - 33) < 0.8) & (Y > -1 - lean) & (Y < 1.6 - lean) & (np.abs(X) < 12), "ivory2")
    soot(m, 120 + k, 0.62)
    tear(m, 130 + k, 39, 6)
    m.soft = False
    return m


def low(k):
    m = V.Model(33, 14, 18)
    rnd = random.Random(40 + k)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    on = np.abs(Y + 1 - Z * 0.12) < 2.3
    S.patch(m, on, HULL, 21 + k, 8.0, (0.36, 0.7))
    m.fill(on & (Y < -1.6 + Z * 0.12) & (Z > 3) & (Z < 6.5), TRIM)
    for x in (-15.5, 0, 15.5):
        m.fill((np.abs(X - x) < 1.2) & (np.abs(Y + 1 - Z * 0.12) < 3.4), "gunmetal2")
    tear(m, 150 + k, (12, 9, 14)[k], 5)
    for i in range(9):
        m.dot(rnd.uniform(-15, 15), rnd.uniform(-6, -3), rnd.uniform(0.3, 1.5), rnd.choice(("ter_soil", "rock4", "gunmetal", "soot")), rnd.uniform(1, 2.6))
    soot(m, 160 + k, 0.6)
    m.soft = False
    return m


def rib():
    m = V.Model(12, 60, 60)
    pts = [(0, 26 - 34 * t ** 2.2, 2 + 52 * math.sin(t * 1.5)) for t in np.linspace(0, 1, 16)]
    for a, b in zip(pts, pts[1:]):
        m.bar(a, b, 2.4, "gunmetal")
        m.bar((a[0], a[1] - 2.2, a[2] - 1.2), (b[0], b[1] - 2.2, b[2] - 1.2), 1.1, "steel2")
    for a in pts[1::2]:
        m.dot(2.4, a[1], a[2], "dark", 0.9)
        m.dot(-2.4, a[1], a[2], "dark", 0.9)
    m.sag(pts[-1], (3, -14, 30), 3, 0.45, "dark")
    m.sag(pts[-3], (-3, 6, 24), 4, 0.4, "copper")
    soot(m, 7, 0.6)
    m.soft = False
    return m


def roof(k):
    """A slice of the stern 66 units long and 290 deep, seen from above."""
    m = V.Model(45, 196, 62)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    prof = 24 + 15 * np.sqrt(np.maximum(0, 1 - (Y / 97.0) ** 2))      # a long shallow back, falling to the sides
    side = np.abs(Y) < 97
    shell = side & (Z < prof) & (Z > prof - 4 - 26 * (np.abs(Y) > 92))
    S.patch(m, shell, HULL, 31 + k, 13.0, (0.38, 0.72))
    rnd = random.Random(60 + k)
    y = -92.0
    while y < 90:                                          # plates of every size, some proud, some gone
        w = rnd.uniform(9, 20)
        x = -22.0
        while x < 21:
            l_ = rnd.uniform(9, 24)
            x1, y1 = min(22.0, x + l_), min(92, y + w)
            on = (X > x + 0.4) & (X < x1 - 0.4) & (Y > y + 0.4) & (Y < y1 - 0.4)
            r = rnd.random()
            if r < 0.5:
                m.fill(on & (Z >= prof) & (Z < prof + 0.8), rnd.choice(("war_gun2", "war_gun2", "war_gun", "gunmetal", "steel2")))
            elif r < 0.6:
                m.fill(on & (Z >= prof - 1) & (Z < prof + 0.4), "soot")
            x = x1
        y += w
    band = (np.abs(np.abs(Y) - 52) < 5) & (Z > prof - 0.6) & (Z < prof + 1.4)
    m.fill(band & (m.g > 0), TRIM)
    keel = (np.abs(Y) < 9) & (Z < prof + 4) & (Z > prof - 1)
    m.fill(keel, "war_gun")
    m.fill((np.abs(Y) < 9) & (Z < prof + 4) & (Z > prof + 3) & (np.mod(X, 11) < 0.8), "gunmetal2")
    top = 39.0
    if k == 1:                                             # a dorsal gun, its barrels hanging
        d = np.hypot(X, Y + 34)
        m.fill((d < 17) & (Z < top + 4) & (Z > top - 6), "gunmetal2")
        m.fill((np.hypot(X, (Y + 34) * 1.15) < 13) & (Z < top + 12 - d * 0.25) & (Z > top), "war_gun2")
        for s in (-1, 1):
            m.bar((s * 5, -44, top + 7), (s * 6 + 3, -78, top - 4 + s), 2.2, "gunmetal")
            m.bar((s * 6 + 2.6, -73, top - 2.4 + s), (s * 6 + 3, -79, top - 4.4 + s), 3, "steel2")
    if k == 2:                                             # vents and radiators, one bank torn out
        for y0 in (-40, -18, 14, 34):
            m.fill((np.abs(X) < 16) & (np.abs(Y - y0) < 7) & (Z < prof + 3) & (Z > prof - 1), "steel2")
            m.fill((np.abs(X) < 14.5) & (np.abs(Y - y0) < 5.6) & (Z < prof + 3.4) & (Z > prof) & (np.mod(X, 3) > 1), "radiator")
    if k == 3:                                             # the bridge, its glass blown out
        X1 = np.abs(X) / 18
        q = X1 ** 3 + (np.abs(Y - 6) / 34) ** 3
        m.fill((q < 1) & (Z < top + 13) & (Z > top - 4), "war_gun2")
        m.fill((q < 0.7) & (Z < top + 20) & (Z > top + 12), "war_gun")
        m.fill((q < 1.04) & (q > 0.8) & (Z > top + 6) & (Z < top + 10), "dark")
        m.fill((q < 1.04) & (q > 0.8) & (Z > top + 6) & (Z < top + 10) & (np.mod(X + Y, 9) < 2), "window_dim")
        m.fill((q < 0.72) & (q > 0.5) & (Z > top + 14) & (Z < top + 17), "window_dim")
        V.antenna(m, -9, 18, top + 18, top + 22)
    n = V.noise3(m.g.shape, 16.0, 200 + k) * 0.7 + V.noise3(m.g.shape, 5.0, 210 + k) * 0.3
    m.g[(n > 0.78)] = 0                                    # shell holes; the dark shows through
    m.fill((n > 0.735) & (m.g > 0), "soot")
    m.fill((n > 0.755) & (m.g > 0) & (V.noise3(m.g.shape, 3.0, 5) > 0.66), "steel2")
    soot(m, 220 + k, 0.7, 14.0)
    low_ = 14
    m.g[:, :, :low_ * 2] = 0
    m.soft = False
    return m


def bow():
    """The nose, ploughed under: armour folded back like a tin lid."""
    m = V.Model(84, 170, 40)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    q = np.clip((X + 42) / 80, 0, 1)
    ry = 20 + 62 * np.sqrt(q)
    rz = 12 + 24 * np.sqrt(q)
    on = (Y / ry) ** 2 + (Z / rz) ** 2 < 1
    inn = (Y / (ry - 4)) ** 2 + (Z / (rz - 4)) ** 2 < 1
    S.patch(m, on & ~inn, HULL, 71, 12.0, (0.36, 0.72))
    m.fill(on & ~inn & (np.abs(np.mod(X + np.abs(Y) * 0.4, 15)) < 0.8), "gunmetal2")
    m.fill(on & ~inn & (np.abs(np.abs(Y) - ry * 0.6) < 4) & (Z > 6), TRIM)
    n = V.noise3(m.g.shape, 15.0, 72) * 0.65 + V.noise3(m.g.shape, 5.0, 73) * 0.35
    m.g[(n + 0.3 * np.clip((X + 6) / 48, 0, 1) > 0.74) & (Z > 2)] = 0
    rnd = random.Random(8)
    for i in range(80):                                    # earth thrown up round it
        a = rnd.uniform(-1.9, 1.9)
        r = rnd.uniform(0.9, 1.15)
        x = -38 + 34 * (1 - math.cos(a)) * r
        y = 70 * math.sin(a) * r * (0.55 + 0.45 * abs(math.sin(a)))
        m.dot(x, np.clip(y, -80, 80), rnd.uniform(0, 3), rnd.choice(("ter_soil", "ter_dirt", "rock2", "rock4", "ter_soil")), rnd.uniform(3, 6.5))
    for y in (-40, -14, 16, 42):
        m.bar((18, y, 4), (40, y * 1.05, 26), 1.8, "gunmetal")
    soot(m, 74, 0.62, 12.0)
    m.soft = False
    return m


def engine():
    m = V.Model(58, 60, 58)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    r = np.hypot(Y, Z - 26)
    R = 13 + 13 * np.clip((X + 26) / 46, 0, 1) ** 0.6
    on = (r < R) & (r > R - 3.2) & (X > -8) & (X < 24)
    S.patch(m, on, ("steel2", "gunmetal", "war_gun2"), 81, 8.0)
    m.fill((r < 15) & (X > -27) & (X < -6), "war_gun")
    for i in range(12):
        a = i * math.tau / 12
        c, s = math.cos(a), math.sin(a)
        m.bar((-26, 16 * c, 26 + 16 * s), (-6, 16.5 * c, 26 + 16.5 * s), 1.4, "copper" if i % 3 else "pipe")
    for x in (0, 9, 18):
        m.fill((np.abs(X - x) < 0.9) & (r < R + 1.2) & (r > R - 1), "gunmetal2")
    m.fill((r < R - 3.2) & (X > -7) & (X < -4), "soot")
    m.fill((r < 7) & (X > -5) & (X < -2), "ember")
    n = V.noise3(m.g.shape, 9.0, 82)
    m.g[(n > 0.73) & (X > 6)] = 0
    for s in (-1, 1):
        m.bar((-14, s * 12, 14), (-10, s * 20, 0), 3, "gunmetal")
    soot(m, 83, 0.6)
    m.soft = False
    return m


def bulk():
    m = V.Model(12, 62, 40)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    on = np.abs(X) < 2.6
    S.patch(m, on, HULL, 91, 8.0)
    m.fill((np.abs(X) < 3.6) & ((np.abs(np.abs(Y) - 13) < 2) | (np.abs(np.abs(Y) - 28) < 2)), "gunmetal2")
    m.fill((np.abs(X) < 3.8) & (np.abs(Z - 29) < 1.6) & (np.abs(Y) < 14), "hazard")
    m.g[(np.abs(Y) < 11.4) & (Z < 27.4)] = 0
    for s in (-1, 1):
        m.fill((np.abs(X) < 3.4) & (np.abs(Y - s * 21) < 4) & (Z > 9) & (Z < 20), "steel2")
        m.dot(-3.4, s * 21, 23, "lamp_red_dim", 1)
        m.dot(3.4, s * 21, 23, "lamp_red_dim", 1)
    soot(m, 92, 0.6)
    tear(m, 93, 35, 5)
    m.soft = False
    return m


def reactor(on=True):
    m = V.Model(70, 60, 54)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    d = np.hypot(X, Y)
    n = V.noise3(m.g.shape, 7.0, 101)
    m.fill((d < 27) & (Z < 4), "gunmetal2")
    m.fill((d < 25) & (d > 22) & (Z < 6), "hazard")
    m.fill((d < 25) & (d > 22) & (Z < 6) & (np.mod(np.arctan2(Y, X), math.pi / 8) < math.pi / 16), "hazard_k")
    vessel = (d < 13) & (Z > 3) & (Z < 42)
    m.fill(vessel & (d > 10), "steel2")
    m.fill((d < 10) & (Z > 3) & (Z < 42), "umbra_seam" if on else "dark")
    crack = (np.abs(np.mod(np.arctan2(Y, X) * 2 + np.sin(Z * 0.3) * 0.5, math.pi) - 1.2) < 0.2 + n * 0.25) & (d > 9.6)
    m.fill(vessel & crack & (Z > 8) & (Z < 38), "umbra_seam" if on else "soot")
    for z in (7, 18, 29, 40):
        m.fill((d < 15) & (d > 10) & (np.abs(Z - z) < 1.7), "gunmetal")
        m.fill((d < 15.4) & (d > 14) & (np.abs(Z - z) < 1.7) & (np.mod(np.arctan2(Y, X), math.pi / 6) < 0.14), "brass")
    m.fill((d < 13 - (Z - 42) * 0.9) & (Z >= 42) & (Z < 50), "gunmetal")
    for i in range(5):
        a = i * math.tau / 5 + 0.4
        c, s = math.cos(a), math.sin(a)
        if i == 2:                                         # one feed has burst
            m.bar((c * 14, s * 14, 33), (c * 20, s * 19, 30), 2, "copper")
            m.dot(c * 21, s * 20, 29.5, "umbra_seam" if on else "soot", 2.4)
            continue
        m.bar((c * 13, s * 13, 33), (c * 24, s * 22, 26), 2, "copper")
        m.bar((c * 24, s * 22, 26), (c * 25, s * 23, 3), 2, "copper")
    m.box(-34, -3, 0, -14, 3, 3, "pipe")
    m.box(14, -4, 0, 34, 2, 3, "pipe")
    soot(m, 102, 0.72)
    return m


def valve():
    m = V.Model(22, 18, 28)
    m.block(-8, -4, 0, 8, 6, 14, "gunmetal", 1.5, top="steel2")
    m.bar((0, -4, 17), (0, 2, 17), 1.4, "steel2")
    X, Y, Z = np.broadcast_arrays(*m._grid())
    r = np.hypot(X, Z - 17)
    m.fill((np.abs(Y + 5) < 1.1) & (r < 7.4) & (r > 5.4), "red")
    for i in range(3):
        a = i * math.pi / 3
        m.bar((-6 * math.cos(a), -5, 17 - 6 * math.sin(a)), (6 * math.cos(a), -5, 17 + 6 * math.sin(a)), 0.6, "red2")
    m.dot(6, -4.4, 10, "lamp_amber", 1)
    m.box(-6.5, -4.5, 3, 1, -3.8, 8, "hazard")
    m.bar((-7, 3, 6), (-10.5, 3, 0), 1.2, "copper")
    m.bar((7, 3, 6), (10.5, 3, 0), 1.2, "copper")
    return m


def console():
    m = V.Model(36, 20, 24)
    m.block(-15, -3, 0, 15, 7, 10, "gunmetal", 1.5)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.fill((np.abs(X) < 15) & (Y > -6) & (Y < 5) & (np.abs(Z - 11 - (Y + 6) * 0.35) < 0.9), "steel2")
    for i, c in enumerate(("dark", "teal_glow_dim", "dark", "neon_amber2")):
        m.box(-13 + i * 6.8, 3, 14, -7.6 + i * 6.8, 5, 21, c)
        m.box(-13.6 + i * 6.8, 4.4, 13, -7 + i * 6.8, 6.4, 22, "gunmetal2")
    rnd = random.Random(4)
    for i in range(22):
        m.dot(rnd.uniform(-13, 13), rnd.uniform(-5, 1), 12.4 + rnd.uniform(0, 1.4), rnd.choice(("lamp_red_dim", "ivory2", "dark", "lamp_green_dim")), 0.6)
    soot(m, 112, 0.66)
    return m


def recorder():
    """An orange drum in a crash cage, still blinking."""
    m = V.Model(28, 20, 28)
    m.block(-11, -6, 0, 11, 7, 4, "gunmetal", 1)
    for x in (-10, 10):
        for y in (-5, 6):
            m.bar((x, y, 3), (x, y, 25), 1.0, "steel2")
        m.bar((x, -5, 25), (x, 6, 25), 1.0, "steel2")
    for y in (-5, 6):
        m.bar((-10, y, 25), (10, y, 25), 1.0, "steel2")
    m.bar((-7, 0, 13), (7, 0, 13), 6, "orange")
    for x in (-5, 5):
        m.bar((x - 0.6, 0, 13), (x + 0.6, 0, 13), 6.5, "ivory")
    m.box(-3, -6.6, 11, 3, -5.4, 15, "dark")
    m.dot(0, -6.6, 13, "lamp_red", 1.2)
    m.sag((-10, 6, 20), (-13, 8, 2), 3, 0.5, "dark")
    return m


def bunks():
    m = V.Model(40, 22, 30)
    for x in (-18, 18):
        for y in (-7, 8):
            m.bar((x, y, 0), (x, y, 27), 0.9, "steel2")
    for z, c in ((5, "fabric_sage"), (18, "fabric_oat2")):
        m.box(-18, -7, z - 1, 18, 8, z, "gunmetal")
        m.block(-17, -6, z, 17, 7, z + 2.4, "ivory2", 1)
        m.block(-9, -6.4, z + 1, 17, 7.4, z + 3.2, c, 1)
        m.block(-16.4, -3, z + 2, -11, 4, z + 4.4, "ivory", 1.4)
    m.block(20 - 7, -9, 0, 19, -7, 8, "red_dark", 0.8)
    soot(m, 114, 0.74)
    return m


def pipe():
    """A main spar down across the break: the way over it."""
    m = V.Model(80, 18, 20)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.box(-39, -6, 4, 39, 6, 6, "gunmetal")
    for s in (-1, 1):
        m.box(-39, s * 6 - 1, 2, 39, s * 6 + 1, 8, "war_gun2")
    for x in np.arange(-36, 37, 9.0):
        m.box(x, -6, 5, x + 1.4, 6, 6.8, "steel2")
    m.bar((-39, 8, 5), (39, 8, 6), 1.3, "copper")
    soot(m, 115, 0.6)
    m.soft = False
    return m


def gun():
    """One of its turrets, thrown clear."""
    m = V.Model(76, 40, 34)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    u, w = (X + 16) * 0.92 - (Z - 11) * 0.38, (X + 16) * 0.38 + (Z - 11) * 0.92
    m.fill(((u / 17) ** 2 + (Y / 15) ** 2 < 1) & (w > -4) & (w < 9 - np.abs(u) * 0.2), "war_gun2")
    m.fill(((u / 19) ** 2 + (Y / 17) ** 2 < 1) & (w > -9) & (w < -3), "gunmetal2")
    m.fill(((u / 17.3) ** 2 + (Y / 15.3) ** 2 < 1) & (w > 0) & (w < 2.4), TRIM)
    for s in (-1, 1):
        m.bar((-4, s * 6, 15), (34, s * 7, 4 + s * 1.5), 2.5, "gunmetal")
        m.bar((27, s * 6.9, 6 + s * 1.5), (35, s * 7.1, 3.8 + s * 1.5), 3.3, "steel2")
    soot(m, 116, 0.6)
    m.soft = False
    return m


def chunk(k):
    m = V.Model((40, 30, 48)[k], (28, 24, 22)[k], (24, 18, 20)[k])
    rnd = random.Random(120 + k)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    a = (0.5, -0.4, 0.2)[k]
    u = X * math.cos(a) + Z * math.sin(a)
    w = -X * math.sin(a) + Z * math.cos(a)
    m.fill((np.abs(u) < m.sx * 0.19) & (np.abs(Y) < m.sy * 0.18) & (np.abs(w - 6 - (Y / 9) ** 2 * 1.5) < 1.6), "war_gun2")
    for q in (-6, 1, 8):
        m.fill((np.abs(u - q) < 0.9) & (np.abs(Y) < m.sy * 0.17) & (w > 2) & (w < 5), "gunmetal")
    if k != 1:
        m.fill((np.abs(u) < 40) & (m.g == M["war_gun2"]) & (np.abs(Y - 3) < 1.6), TRIM)
    n = V.noise3(m.g.shape, 7.0, 124 + k)
    m.g[n > 0.7] = 0
    for i in range(8):
        m.dot(rnd.uniform(-12, 12), rnd.uniform(-8, 8), rnd.uniform(0.2, 1.6), rnd.choice(("soot", "gunmetal", "ter_soil", "rock4")), rnd.uniform(1, 2.6))
    m.sag((-6, -3, 7), (8, -8, 1), 1.5, 0.45, "copper")
    soot(m, 127 + k, 0.6)
    m.soft = False
    return m


def heap(k):
    m = V.Model(62, 40, 34)
    rnd = random.Random(140)
    top = (25, 14, 5)[k]
    for i in range((26, 15, 9)[k]):
        x, y = rnd.uniform(-22, 22), rnd.uniform(-11, 11)
        if k == 2 and abs(x) < 15:
            x = math.copysign(rnd.uniform(17, 24), x)
        z = rnd.uniform(2, max(3.0, top * (1 - (abs(x) / 30) ** 2)))
        a, b, c = rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.6, 0.6)
        ln = rnd.uniform(5, 11 if k < 2 else 6)
        x = float(np.clip(x, -29 + ln, 29 - ln))
        if i % 3:
            X, Y, Z = np.broadcast_arrays(*m._grid())
            u = (X - x) * math.cos(a) + (Y - y) * math.sin(a)
            v = -(X - x) * math.sin(a) + (Y - y) * math.cos(a)
            m.fill((np.abs(u) < ln * 0.8) & (np.abs(v) < ln * 0.55) & (np.abs(Z - z - c * u) < 0.9), rnd.choice(("war_gun2", "war_gun", "steel2", "gunmetal", TRIM)))
        else:
            m.bar((x - a * ln, y - b * ln * 0.7, max(1, z - c * ln)), (x + a * ln, y + b * ln * 0.7, max(1, z + c * ln)), rnd.uniform(1, 1.8), rnd.choice(("gunmetal", "copper", "steel2")))
    soot(m, 143, 0.6)
    m.soft = False
    return m


def tent(who):
    """A crew's shelter off the side of a sled: pirates in orange, Clan in green."""
    m = V.Model(58, 44, 36)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    c, c2 = ("fabric_rust", "orange2") if who == "p" else ("fabric_sage", "atlas_green")
    ridge = 25 - 2.2 * np.sin((X + 24) / 48 * math.pi)     # canvas sags between the poles
    h = ridge - np.abs(Y - 3) * 1.12
    on = (np.abs(X) < 24) & (Y > -16) & (np.abs(Z - h) < 0.9) & (Z > 0)
    m.fill(on, c)
    m.fill(on & (np.abs(np.mod(X, 12) - 6) < 1.4), c2)
    m.fill((np.abs(X - 23) < 0.6) & (Z < h) & (Y > 3), c)
    for x in (-24, 0, 24):
        m.bar((x, 3, 0), (x, 3, 27), 0.8, "bark")
        m.bar((x, -16, 0), (x, -13, 7), 0.6, "bark")
    for i in range(3):
        m.block(-18 + i * 9, 2, 0, -11 + i * 9, 9, 6 + i % 2 * 3, ("steel2", "ochre2", "olive")[i], 0.8)
    m.bar((9, -4, 20), (9, -4, 16), 0.3, "dark")
    m.dot(9, -4, 14, "lamp_amber", 1.8)
    m.soft = False
    return m


def sled():
    """Salvage lashed down, ready to go."""
    m = V.Model(56, 30, 26)
    for y in (-9, 9):
        m.bar((-25, y, 1.4), (23, y, 1.4), 1.3, "rusty")
        m.bar((23, y, 1.4), (27, y, 5), 1.3, "rusty")
    m.box(-24, -11, 3, 22, 11, 4.4, "bark")
    for x in np.arange(-22, 21, 5.0):
        m.box(x, -11, 4.2, x + 0.6, 11, 4.6, "bark2")
    m.bar((-19, -5, 9), (4, -5, 9), 4.4, "war_gun2")
    m.bar((-19, 5, 9), (-2, 5, 9), 4.4, "copper")
    m.block(7, -8, 4.4, 19, 8, 15, "steel2", 1.5, top="war_red2")
    m.block(-15, -3, 13, -3, 3, 18, "gunmetal", 1)
    for x in (-14, -4, 13):
        m.sag((x, -11, 5), (x, 11, 5), -12, 0.5, "ochre2")
    m.soft = False
    return m


MODELS = {"vx_dw_rib": rib, "vx_dw_bow": bow, "vx_dw_engine": engine, "vx_dw_bulk": bulk, "vx_dw_reactor": reactor, "vx_dw_reactor_off": lambda: reactor(False),
          "vx_dw_valve": valve, "vx_dw_console": console, "vx_dw_recorder": recorder, "vx_dw_bunks": bunks, "vx_dw_pipe": pipe, "vx_dw_gun": gun,
          "vx_dw_tent_p": lambda: tent("p"), "vx_dw_tent_c": lambda: tent("c"), "vx_dw_sled": sled}
for _k in range(5):
    MODELS["vx_dw_deck_%d" % _k] = lambda k=_k: deck(k)
for _k in range(4):
    MODELS["vx_dw_roof_%d" % _k] = lambda k=_k: roof(k)
for _k in range(3):
    MODELS["vx_dw_hull_%d" % _k] = lambda k=_k: hull(k)
    MODELS["vx_dw_low_%d" % _k] = lambda k=_k: low(k)
    MODELS["vx_dw_chunk_%d" % _k] = lambda k=_k: chunk(k)
    MODELS["vx_dw_heap_%d" % _k] = lambda k=_k: heap(k)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith(w) for w in want):
            MODELS[n]().export(n, blend=False, preview=False)
            print("built", n, flush=True)


if __name__ == "__main__":
    main()
