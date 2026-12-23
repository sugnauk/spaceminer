"""The crawlers of a convoy job (godot/src/planets/convoy.gd): long low land
trains on four tracks, nose to the east.

    vx_cv_<look>_lead       a gun on the roof, the drive housing on its flank
    vx_cv_<look>_haul, _haul_empty      an open bed, loaded and not
    vx_cv_<look>_cage, _cage_open       a barred box, locked and not
    vx_cv_wreck_<lead|haul|cage>        burnt out
                            looks: "pir" (pirate scrap), "corp" (a company's)
    vx_cv_tracks_<0..3>     the running gear under all of them, treads moving
    vx_cv_gun               the lead crawler's roof gun, on its own swivel
    vx_cv_drive             the drive housing when it has blown
    vx_cv_fall_<0..3>       rocks: propped on the ledge, falling, down, cleared
    vx_cv_charge            a charge for burying; vx_cv_buried: all you see of it
    vx_cv_meds              what the driver begs you to leave
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402
import props as P  # noqa: E402
from settlement import patch  # noqa: E402

M = V.M
LOOKS = {
    "pir": {"body": ("rusty", "rust2", "olive2"), "trim": "ochre", "deck": "gunmetal", "glow": "lamp_red", "glass": "glass", "bar": "steel2", "tarp": ("fabric_rust", "banner")},
    "corp": {"body": ("ivory2", "ivory", "ivory2"), "trim": "corv_navy", "deck": "steel2", "glow": "lamp_white", "glass": "cyan_dim", "bar": "corv_gold2", "tarp": ("corv_navy", "corv_navy2")},
}
SY = 54


def model(h=40):
    return V.Model(104, SY, h)


def loaf(m, x0, x1, ry, z0, z1, p=3.4, nose=0.0):
    """A body with its corners worn off: a superellipse, not a box."""
    X, Y, Z = m._grid()
    cx, rx = (x0 + x1) / 2, (x1 - x0) / 2
    zz = (Z - z0) / (z1 - z0)
    lean = nose * np.clip(zz, 0, 1) * np.clip((X - cx) / rx, 0, 1)
    return (np.abs((X - cx + lean) / rx) ** p + np.abs(Y / ry) ** p + np.clip(zz, 0, None) ** p <= 1) & (Z >= z0)


def chassis(m, L):
    X, Y, Z = m._grid()
    on = loaf(m, -49, 48, 15, 8, 15, 5)
    m.fill(on, "gunmetal2")
    m.fill(on & (np.abs(np.mod(X, 12) - 6) < 0.6), "grime")
    for y in (-15, 15):                                          # a running board either side, and its lamps
        m.box(-44, y - 1.5, 13, 42, y + 1.5, 14.4, L["deck"])
        for x in range(-38, 40, 19):
            m.dot(x, y + math.copysign(1.6, y), 13.6, "lamp_amber", 0.8)
    m.bar((-49, 0, 11), (-52, 0, 10), 1.8, "steel2")
    m.bar((48, 0, 10), (51, 0, 9), 2.2, "steel2")
    # a plough bent up at the ends
    b = (np.abs(X - 49.5 + (Y / 13) ** 2 * 3) < 1.1) & (np.abs(Y) < 19) & (Z > 4) & (Z < 12)
    m.fill(b, L["trim"])
    m.fill(b & (np.mod(Y + Z, 6) < 2.4), "hazard_k")


def cab(m, L, look, seed):
    """The driver's end: a rounded brow, a band of glass, lamps on the roof."""
    X, Y, Z = m._grid()
    on = loaf(m, 17, 46, 15.5, 12, 32, 3.2, 7)
    patch(m, on, L["body"], seed, 7.0)
    out = on & ~loaf(m, 18.2, 44.8, 14.3, 12, 30.8, 3.2, 7)
    band = (Z > 20.5) & (Z < 26.5)
    m.fill(out & band & (X > 25), L["glass"])
    ang = np.arctan2(Y, X - 27)
    m.fill(out & band & (np.abs(np.mod(ang + 0.26, 0.52) - 0.26) < 0.045), "gunmetal2")
    m.fill(out & (np.abs(Z - 17.4) < 1.1), L["trim"])
    m.fill(out & (np.abs(Z - 27) < 0.5), "gunmetal2")
    for y in (-11, -7.5, 7.5, 11):
        m.bar((44.5, y, 15), (46.8, y, 15), 1.5, "gunmetal")
        m.dot(46.6, y, 15, "lamp_white", 1.1)
    m.bar((32, -9, 32), (32, 9, 32), 1.7, "gunmetal2")           # one long lamp over the brow (round ones look like eyes)
    m.bar((33.6, -8, 32), (33.6, 8, 32), 0.6, "lamp_amber")
    for y in (-9, 9):
        m.bar((32, y, 29), (32, y, 32), 1.0, "steel2")
    # hatch with a step, a whip aerial, a pipe up the back
    d = np.hypot(X - 25, Y - 4)
    m.fill((d < 4.4) & (Z > 30.5) & (Z < 33), "gunmetal")
    m.fill((d < 3.2) & (Z > 32) & (Z < 33.4), L["deck"])
    m.bar((20, -11, 26), (18, -12, 36.5), 0.35, "steel")
    m.dot(18, -12, 36.5, L["glow"], 0.8)
    for y in (-13.5, 13.5):
        m.bar((16, y, 14), (16, y, 30), 1.4, "gunmetal")
        m.bar((16, y, 30), (14.6, y, 32.4), 1.6, "soot")
    if look == "pir":                                            # welded plates and a rag off the aerial
        for x, y, w in ((37, -15.4, 9), (24, -15.8, 7)):
            m.box(x - w / 2, y - 0.5, 13, x + w / 2, y + 1.2, 19.5, "steel2")
            for q in (-w / 2 + 1, w / 2 - 1):
                m.dot(x + q, y - 0.6, 18.4, "dark", 0.5)
        m.fill((X > 11) & (X < 18.2) & (np.abs(Y + 12 - 0.7 * np.sin(X * 0.8)) < 0.5) & (np.abs(Z - 34.5) < 2.8 - (18.2 - X) * 0.22), "banner")
    else:
        m.fill(on & (np.abs(Y) < 2.2) & (X > 20) & (Z > 29), "corv_gold")
    rust = V.noise3(m.g.shape, 4.0, seed + 40)
    m.fill(out & (rust > 0.74) & (Z < 20), "rust_streak" if look == "pir" else "grime")


def lead(look):
    L = LOOKS[look]
    m = model()
    X, Y, Z = m._grid()
    chassis(m, L)
    cab(m, L, look, 3)
    # crew box, lower than the cab and round shouldered
    on = loaf(m, -34, 16, 15, 13, 27, 3.6)
    patch(m, on, L["body"], 11, 9.0)
    m.fill(on & (np.abs(np.mod(X + 4, 14) - 7) < 0.6), "gunmetal2")
    m.fill(on & (np.abs(Z - 18) < 0.9) & ~loaf(m, -33, 15, 14, 13, 26, 3.6), L["trim"])
    for x in (-25, -11, 3):                                      # shutters they fire through
        for y in (-1, 1):
            m.bar((x - 3, y * 14.8, 21.5), (x + 3, y * 14.8, 21.5), 1.3, "gunmetal2")
            m.bar((x - 2.4, y * 15.4, 21.5), (x + 2.4, y * 15.4, 21.5), 0.6, "lamp_amber")
    d = np.hypot(X + 9, Y)
    m.fill((d < 9) & (Z > 25) & (Z < 28.5), "gunmetal2")       # the ring the gun sits on
    m.fill((d < 8) & (d > 6.4) & (Z > 28) & (Z < 29), "brass")
    # the drive: ribs, two hot vents, the part to shoot
    on = loaf(m, -50, -31, 13, 12, 25, 3)
    m.fill(on, "gunmetal")
    m.fill(on & (np.mod(X, 3) < 1), "gunmetal2")
    for y in (-13.5, 13.5):
        m.bar((-46, y, 17), (-36, y, 17), 3.4, "copper")
        for x in np.arange(-45, -36, 2.4):
            m.bar((x, y, 17), (x + 0.5, y, 17), 3.9, "gunmetal2")
        m.bar((-46.8, y, 17), (-45.6, y, 17), 2.6, "ember")
    for x in (-44, -38):
        dd = np.hypot(X - x, Y)
        m.fill((dd < 3.6) & (Z > 24) & (Z < 26.4), "gunmetal2")
        m.fill((dd < 2.8) & (Z > 25) & (Z < 26.8), "ember")
        m.fill((dd < 3.4) & (np.mod(Y, 1.6) < 0.5) & (Z > 25.8) & (Z < 27.2), "gunmetal2")
    return m


def bed(m, L, seed):
    X, Y, Z = m._grid()
    m.block(-47, -15.5, 14, 13, 15.5, 16.5, L["deck"], 4)
    for x in np.arange(-44, 12, 4):
        m.box(x, -15, 16, x + 0.5, 15, 16.8, "gunmetal2")
    for y in (-15, 15):                                          # hoops of the side rail
        for x in np.arange(-44, 12, 9):
            m.bar((x, y, 15), (x, y, 21), 0.8, L["bar"])
        m.bar((-45, y, 21), (12, y, 21), 0.9, L["bar"])
    m.bar((-46, -13, 21), (-46, 13, 21), 0.9, L["bar"])
    del X, Y, Z, seed


def haul(look, full=True):
    L = LOOKS[look]
    m = model()
    chassis(m, L)
    cab(m, L, look, 5)
    bed(m, L, 1)
    if not full:
        P.crate(m, -40, 6, 8, 7, 16, 6, "wood_warm2", "rust2", 14, "slat")
        for x, y in ((-20, -4), (-6, 7), (4, -8)):
            m.bar((x, y, 17.4), (x + 7, y + 2, 17.4), 0.6, "fabric_oat2")
        return m
    tone = [("atlas_green", "atlas_green2"), ("ochre2", "gunmetal2"), ("steel2", "gunmetal"), ("olive", "olive2")]
    for i, (x, y, w, d, h, a) in enumerate(((-38, -6, 13, 15, 12, 3), (-37, 8, 14, 10, 9, -4), (-22, 5, 14, 16, 14, 2), (-23, -9, 12, 9, 8, -6), (-6, -5, 15, 17, 11, 4), (-7, 9, 12, 8, 10, -3), (7, 2, 9, 18, 13, 1))):
        c = tone[(i * 3 + 1) % 4]
        P.crate(m, x, y, w, d, 16.5, h, c[0], c[1], a, ("slat", "case", "cross")[i % 3])
    # a tarp thrown over the back half, lashed down
    X, Y, Z = m._grid()
    top = 31.5 - 0.012 * (X + 30) ** 2 - 0.028 * Y ** 2 + 0.7 * np.sin(X * 0.5 + Y * 0.2)
    on = (X > -46) & (X < -14 + 1.5 * np.sin(Y * 0.6)) & (np.abs(Y) < 16) & (np.abs(Z - top) < 0.9) & (Z > 16)
    m.fill(on, L["tarp"][0])
    m.fill(on & (np.sin(X * 0.5 + Y * 0.2) < -0.4), L["tarp"][1])
    for x in (-40, -30, -20):
        for q in np.arange(-15, 15, 0.7):
            m.dot(x, q, 31.8 - 0.012 * (x + 30) ** 2 - 0.028 * q * q + 0.7 * math.sin(x * 0.5 + q * 0.2) + 0.7, "fabric_oat2", 0.5)
    return m


def cage(look, shut=True):
    L = LOOKS[look]
    m = model()
    X, Y, Z = m._grid()
    chassis(m, L)
    cab(m, L, look, 7)
    m.block(-47, -15.5, 14, 13, 15.5, 16.5, L["deck"], 4)
    # hoops from side to side, bars between, a roof plate down the middle
    for x in np.arange(-45, 13, 4.2):
        if not shut and -28 < x < -14:
            continue
        q = np.hypot(Y / 14.5, (Z - 16) / 15.5)
        m.fill((np.abs(q - 1) < 0.075) & (np.abs(X - x) < 0.75) & (Z > 16), L["bar"])
    for z, y in ((22, 13.4), (27, 10.2)):
        for s in (-1, 1):
            m.bar((-45, s * y, z), (-28 if s < 0 and not shut else 12, s * y, z), 0.6, L["bar"])
            if s < 0 and not shut:
                m.bar((-14, s * y, z), (12, s * y, z), 0.6, L["bar"])
    r = (np.abs(Y) < 4) & (X > -45) & (X < 13) & (Z > 30.4) & (Z < 32)
    m.fill(r, L["body"][0])
    m.fill(r & (np.mod(X, 9) < 0.6), "gunmetal2")
    for x in (-45, 12.6):
        m.fill((np.hypot(Y / 14.5, (Z - 16) / 15.5) < 1) & (np.abs(X - x) < 0.8) & (Z > 16), L["body"][1])
    # benches, blankets
    for y in (-10, 10):
        m.block(-43, y - 2, 16.5, 10, y + 2, 19, "wood_warm2", 1)
    for x, y, c in ((-34, 10, "fabric_oat2"), (-8, -10, "fabric_sage"), (2, 10, "fabric_rust")):
        m.block(x - 4, y - 2.4, 18.5, x + 4, y + 2.4, 20, c, 1.5)
    if shut:                                                     # the door in the south side and its lock
        m.block(-28, -16, 16, -14, -14, 28, L["bar"], 0.6)
        for x in np.arange(-26, -15, 2.4):
            m.box(x, -16.4, 17.5, x + 1.3, -13.6, 27, 0)
        m.block(-23, -17.4, 20, -18, -15.4, 24, "gunmetal2", 0.8)
        m.dot(-20.5, -17.4, 22, "lamp_red", 1.0)
    else:
        m.bar((-28, -15, 16), (-28, -15, 28), 1, L["bar"])
        for z in (17, 22, 27.5):                                 # the door hanging out over the ground
            m.bar((-28, -15, z), (-34, -25, z), 0.8, L["bar"])
        for q in np.linspace(0.2, 1, 5):
            m.bar((-28 - 6 * q, -15 - 10 * q, 17), (-28 - 6 * q, -15 - 10 * q, 27.5), 0.6, L["bar"])
    return m


def wreck(kind):
    m = {"lead": lead, "haul": haul, "cage": cage}[kind]("pir")
    g = m.g
    n = V.noise3(g.shape, 12.0, len(kind) * 7 + ord(kind[0]))
    k = V.noise3(g.shape, 4.0, 9)
    _X, _Y, Z = m._grid()
    solid = g > 0
    was = g.copy()
    m.fill(solid, "soot")
    m.fill(solid & (k > 0.56), "gunmetal2")
    m.fill(solid & (k < 0.3), "rusty")
    m.fill((was == M["steel2"]) & (n > 0.4), "grime")
    q = n * 0.7 + k * 0.3 + 0.007 * Z
    m.fill(solid & (q > 0.79) & (k > 0.6), "fire_deep")
    g[solid & (q > 0.81) & (Z > 14)] = 0
    return m


def tracks(f):
    """Four pods, wheels inside a belt; f walks the treads on by a quarter."""
    m = model(18)
    X, Y, Z = m._grid()
    for cx in (-29, 28):
        for y in (-19.5, 19.5):
            dx = np.clip(np.abs(X - cx) - 9.5, 0, None)
            q = np.hypot(dx, Z - 7.2)
            on = (q < 7) & (np.abs(Y - y) < 5)
            m.fill(on, "dark")
            belt = on & (q > 5.4)
            m.fill(belt, "gunmetal2")
            # cleats run back along the bottom and forward along the top
            run = np.where(Z > 7.2, X + f, X - f)
            m.fill((q < 7.8) & (q >= 6.2) & (np.abs(Y - y) < 4.6) & (np.mod(run, 4) < 1.7), "steel2")
            side = (np.abs(np.abs(Y - y) - 5) < 0.5)
            for wx in (-9.5, -3.2, 3.2, 9.5):
                d = np.hypot(X - cx - wx, Z - 6.4)
                m.fill(side & (d < 3.1), "rusty")
                m.fill(side & (d < 1.1), "brass")
                a = np.arctan2(Z - 6.4, X - cx - wx)
                m.fill(side & (d < 2.7) & (d > 1.2) & (np.mod(a + f * 0.25, math.pi / 2) < 0.45), "gunmetal2")
            m.block(cx - 13, y - 5.6, 14.2, cx + 13, y + 5.6, 15.6, "steel2", 3)       # mudguard
            m.fill((np.abs(Y - y) < 5.6) & (np.abs(X - cx) < 13) & (Z > 15) & (Z < 16) & (V.noise3(m.g.shape, 4.0, 3) > 0.5), "ter_dirt")
            m.bar((cx, y * 0.45, 9), (cx, y * 0.85, 8), 2.0, "gunmetal")
    return m


def gun():
    m = V.Model(44, 22, 14)
    X, Y, Z = m._grid()
    m.fill(np.abs((X + 3) / 8.5) ** 3 + np.abs(Y / 7.5) ** 3 + np.abs((Z - 4.5) / 5.5) ** 3 <= 1, "gunmetal")
    m.block(-1, -9, 0, 6, 9, 9, "steel2", 1.5)
    m.block(-3, -7, 0, 5.4, 7, 9.5, 0, 1)
    m.fill(np.abs((X + 3) / 7) ** 3 + np.abs(Y / 5.5) ** 3 + np.abs((Z - 5) / 4.6) ** 3 <= 1, "gunmetal")
    m.bar((3, 0, 5.5), (18, 0, 5.5), 1.6, "gunmetal2")
    m.bar((5, 0, 5.5), (12, 0, 5.5), 2.4, "steel2")
    m.bar((17.6, 0, 5.5), (20, 0, 5.5), 2.2, "dark")
    m.block(-6, 5, 2, 1, 10, 8, "olive2", 1)
    m.dot(4.6, -4, 7.5, "lamp_red", 1.0)
    return m


def drive():
    """The housing peeled open and still burning."""
    m = V.Model(28, 36, 20)
    X, Y, Z = m._grid()
    n = V.noise3(m.g.shape, 5.0, 8)
    q = np.abs(X / 10) ** 3 + np.abs(Y / 13) ** 3 + np.abs(Z / 13) ** 3
    m.fill((q < 1.05) & (q > 0.5) & (n < 0.58), "soot")
    m.fill((q < 0.7) & (n > 0.35), "gunmetal2")
    m.fill((q < 0.6) & (n > 0.5), "fire_deep")
    m.fill((q < 0.5) & (n > 0.58), "fire_yellow")
    for a in range(7):
        t = a * math.tau / 7 + 0.3
        m.bar((math.cos(t) * 6, math.sin(t) * 9, 7), (math.cos(t) * 11, math.sin(t) * 15, 13 + 2 * (a % 2)), 1.0, "rusty")
    return m


def fall(k):
    """0 a heap held back by props; 1 the lot in the air; 2 across the road; 3 shoved aside."""
    m = V.Model(74 if k else 70, 62 if k > 1 else 32, 34 if k < 2 else 26)
    X, Y, Z = m._grid()
    rnd = random.Random(21)
    n = V.noise3(m.g.shape, 5.0, 90 + k)
    spots = []
    if k == 0:
        for i in range(9):
            spots.append(((i % 5 - 2) * 11 + rnd.uniform(-2, 2) + (5 if i > 4 else 0), rnd.uniform(-1, 5), 6 + (i > 4) * 9, rnd.uniform(6, 8.5)))
    elif k == 1:
        for i in range(12):
            spots.append((rnd.uniform(-29, 29), rnd.uniform(-9, 9), rnd.uniform(6, 26), rnd.uniform(3.4, 7)))
    elif k == 2:
        for i in range(17):
            y = rnd.uniform(-24, 24)
            spots.append((rnd.gauss(0, 9) + y * 0.2, y, rnd.uniform(2, 6) + max(0, 9 - abs(y) * 0.45), rnd.uniform(5.5, 9)))
    else:
        for i in range(15):
            y = rnd.choice((-1, 1)) * rnd.uniform(17, 26)
            spots.append((rnd.uniform(-27, 27), y, rnd.uniform(1, 4), rnd.uniform(3, 6)))
    for i, (x, y, z, r) in enumerate(spots):
        on = np.abs((X - x) / r) ** 2.7 + np.abs((Y - y) / (r * 0.85)) ** 2.7 + np.abs((Z - z) / (r * 0.8)) ** 2.7 < 0.7 + n * 0.55
        c = ("rock1", "rock2", "rock4")[i % 3]
        m.fill(on, c)
        m.fill(on & (n > 0.62), "rock3")
    if k == 0:                                                   # trunks and a cable hold it: cut that
        for x in (-22, -8, 8, 22):
            m.bar((x, -12, 0), (x + 1, -5, 17), 1.4, "bark")
        m.bar((-27, -8, 11), (27, -8, 12), 1.5, "wood_warm2")
        m.sag((-27, -9, 13), (27, -9, 14), 2, 0.6, "steel")
        m.block(-3, -12, 9, 3, -8, 14, "opt_yellow2", 1)
        m.dot(0, -12.2, 11.5, "lamp_amber", 1.1)
    m.soft = False
    return m


def charge(buried):
    m = V.Model(20, 16, 11)
    X, Y, Z = m._grid()
    if buried:
        n = V.noise3(m.g.shape, 3.0, 2)
        m.fill((np.hypot(X / 8, Y / 6.4) < 0.7 + n * 0.5) & (Z < 1.6 + n * 1.4 - np.hypot(X, Y) * 0.15), "ter_soil")
        m.fill((np.hypot(X / 8, Y / 6.4) < 0.5) & (n > 0.6) & (Z < 1.7), "ter_dirt")
        m.bar((3, 1, 0), (3.6, 1, 6), 0.4, "steel")
        m.dot(3.6, 1, 6.3, "lamp_red", 0.9)
        m.soft = False
        return m
    for i, y in enumerate((-3, 0, 3)):
        m.bar((-6, y, 2.4 + (i == 1) * 1.6), (6, y, 2.4 + (i == 1) * 1.6), 2.0, ("war_red2", "war_red", "war_red2")[i])
    for x in (-3.6, 3.6):
        m.fill((np.abs(X - x) < 0.8) & (np.abs(Y) < 5.3) & (Z < 6.4) & (m.g > 0), "dark")
    m.block(-2.6, -2, 5.4, 2.6, 2, 8.4, "gunmetal2", 0.8)
    m.fill((np.abs(X) < 1.7) & (np.abs(Y) < 1.1) & (Z > 8) & (Z < 8.6), "lamp_green")
    m.bar((2, 1, 8), (4, 3, 10), 0.4, "steel")
    return m


def meds():
    m = V.Model(26, 20, 16)
    X, Y, Z = m._grid()
    P.crate(m, -3, 1, 15, 12, 0, 9, "ivory2", "teal2", 8, "case")
    P.crate(m, 6, -4, 9, 8, 0, 6, "ivory", "teal2", -14, "case")
    P.crate(m, -3, 2, 10, 8, 9, 5, "ivory", "teal2", -9, "case")
    m.fill((np.hypot(X + 3, Y - 2) < 2.2) & (Z > 13) & (Z < 14.6), "teal")      # a drop, so it reads as medicine
    m.dot(6, -8, 3.4, "teal_glow", 0.9)
    return m


MODELS = {}
for _l in LOOKS:
    MODELS["vx_cv_%s_lead" % _l] = lambda q=_l: lead(q)
    MODELS["vx_cv_%s_haul" % _l] = lambda q=_l: haul(q)
    MODELS["vx_cv_%s_haul_empty" % _l] = lambda q=_l: haul(q, False)
    MODELS["vx_cv_%s_cage" % _l] = lambda q=_l: cage(q)
    MODELS["vx_cv_%s_cage_open" % _l] = lambda q=_l: cage(q, False)
for _k in ("lead", "haul", "cage"):
    MODELS["vx_cv_wreck_" + _k] = lambda q=_k: wreck(q)
for _k in range(4):
    MODELS["vx_cv_tracks_%d" % _k] = lambda q=_k: tracks(q)
    MODELS["vx_cv_fall_%d" % _k] = lambda q=_k: fall(q)
MODELS.update({"vx_cv_gun": gun, "vx_cv_drive": drive, "vx_cv_charge": lambda: charge(False), "vx_cv_buried": lambda: charge(True), "vx_cv_meds": meds})


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith(w) for w in want):
            MODELS[n]().export(n, blend=False, preview=True)
            print("built", n, flush=True)


if __name__ == "__main__":
    main()
