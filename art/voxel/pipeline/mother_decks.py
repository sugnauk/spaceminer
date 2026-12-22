"""Galaxy at Large: aboard the motherships and war bases (stations/mother_deck.gd).
What stands on their decks: landing pads, the ship's core, drives, broadside
guns, columns, stalls, homes, brood pods, a ship on the slip, the war table and
the bridge. One look per fleet: Concord citadel (white, gold, straight),
Vharr hive (grown, black and violet, red light), Rustbanner scrap town.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/mother_decks.py [concord|vharr|rust] [piece ...] [--fast]

Out: vx_md_<fleet>_<piece>. Same grid as interior.py: a floor tile is 16 x 16
voxels, x = east, +y = NORTH, z = up; the camera sees tops and SOUTH faces.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from depth import STYLES, name_seed  # noqa: E402

M = V.M
line3 = KL.line3
ST = {"concord": "white", "vharr": "hive", "rust": "clan"}
CLOTH = {"concord": ("banner", "gold2"), "vharr": ("umbra_violet", "red_glow_dim"), "rust": ("olive", "ochre2")}


def rnd_for(f, n):
    return random.Random(name_seed(f + n))


def done(m, seed, dapple=0.14, light=0.4, **kw):
    return KR.finish(m, seed=seed, dapple=dapple, light=light, **kw)


def rivets(m, pts, z, mat):
    for x, y in pts:
        K.vox(m, x, y, z, mat)


def tube(m, pts, mat, r=1.0):
    """A pipe, cable or limb through 3D points."""
    for a, b in zip(pts, pts[1:]):
        line3(m, a, b, mat, r=r)


def crate(m, x, y, z, w, d, h, mat, trim):
    m.box(x, y, z, x + w, y + d, z + h, mat)
    m.box(x, y, z + h - 1, x + w, y + 1, z + h, trim)
    m.box(x, y, z, x + 1, y + 1, z + h, trim)
    m.box(x + w - 1, y, z, x + w, y + 1, z + h, trim)


# ================================================================= harbour


def pad(f):
    """A low landing pad, painted for the fleet; your ship stands on it."""
    s = STYLES[ST[f]]
    m = V.Model(108, 58, 4)
    X, Y = K.xy(m)
    if f == "vharr":
        a = np.arctan2(Y * 1.9, X)
        r = np.hypot(X, Y * 1.9)
        edge = 50 + 2.5 * np.sin(a * 5) + 1.5 * np.sin(a * 9 + 1)
        m.g[r < edge, 0:2] = M["umbra_black"]
        m.g[(r < edge) & (r > edge - 5), 0:3] = M["umbra_violet"]
        for k in range(12):                      # veins to the middle
            t = k * math.tau / 12
            for q in range(18, 46):
                x = q * math.cos(t + 0.08 * math.sin(q * 0.4))
                y = q * math.sin(t + 0.08 * math.sin(q * 0.4)) / 1.9
                K.vox(m, x, y, 1, "red_glow_dim" if q % 3 else "red_dark")
        m.g[(r < 14), 1] = M["red_dark"]
        return done(m, 3)
    pts = [(-52, -16), (-40, -27), (40, -27), (52, -16), (52, 16), (40, 27), (-40, 27), (-52, 16)]
    m.polygon(pts, 0, 2, "rock2" if f == "concord" else "rusty")
    ins = m.g[:, :, 0] > 0
    if f == "concord":
        lane = ins & (np.abs(Y) < 1.2) & (np.floor(X / 5) % 2 == 0)
        m.g[lane, 1] = M["gold2"]
        for k in (1, -1):
            m.g[ins & (np.abs(Y - k * 20) < 1), 1] = M["ivory2"]
            m.g[ins & (np.abs(X - k * 40) < 1) & (np.abs(Y) < 20), 1] = M["ivory2"]
        ring = ins & (np.abs(np.hypot(X, Y) - 15) < 1.1)
        m.g[ring, 1] = M["ivory"]
    else:
        for k in range(-52, 52, 13):             # laid out of old plates, no two alike
            for q in (-27, -9, 9):
                rr = random.Random(k * 31 + q)
                sel = ins & (X >= k) & (X < k + 13) & (Y >= q) & (Y < q + 18)
                m.g[sel, 1] = M[rr.choice(["rusty", "rust_streak", "olive", "gunmetal", "ochre2", "rusty"])]
                m.g[sel & ((X < k + 1) | (Y < q + 1)), 1] = M["soot"]
        m.g[ins & (np.abs(np.abs(X) - np.abs(Y) * 1.6 - 6) < 1.4) & (np.abs(X) < 34), 1] = M["ochre"]
    rim = ins & ~np.roll(ins, 2, 0) | ins & ~np.roll(ins, -2, 0) | ins & ~np.roll(ins, 2, 1) | ins & ~np.roll(ins, -2, 1)
    m.g[rim, 1] = M["hazard" if f == "rust" else "gold2"]
    for x, y in pts + [(0, -26), (0, 26)]:
        x, y = x * 0.94, y * 0.9
        m.box(x - 1.5, y - 1.5, 1, x + 1.5, y + 1.5, 3, s["dark"])
        K.vox(m, x, y, 2, s["glow"] if f == "rust" else "teal_glow")
    return done(m, 4, dapple=0.2)


def crane(f):
    """Harbour crane with a hook over the dock (Rustbanner's)."""
    s = STYLES[ST[f]]
    m = V.Model(58, 20, 78)
    KI.round_box(m, -26, -8, 0, -8, 8, 5, "gunmetal")
    K.hazard(m, K.ring_of_rect(m, -26, -8, -8, 8))
    for x in (-23, -12):
        for y in (-5, 5):
            line3(m, (x, y, 5), (-17.5 + (x + 17.5) * 0.45, y * 0.5, 62), s["trim"], r=0.6)
    for z in range(8, 60, 7):
        k = 1 - (z - 5) / 57 * 0.55
        line3(m, (-17.5 - 5.5 * k, -5 * k, z), (-17.5 + 5.5 * k, -5 * k, z + 6), "ochre2")
    m.box(-25, -5, 56, -10, 5, 66, "ochre")
    KI.face_cells(m, -22, -13, 60, 64, "window_dim", j=5)
    for y in (-3, 3):                            # the jib
        line3(m, (-26, y, 68), (27, y, 70), s["body"], r=0.6)
    for x in range(-24, 26, 6):
        line3(m, (x, -3, 68), (x + 3, 3, 70), "ochre2")
    line3(m, (-18, 0, 77), (24, 0, 70), "steel2")
    line3(m, (-18, 0, 66), (-18, 0, 77), "steel2", r=0.6)
    crate(m, -29, -5, 60, 6, 10, 7, "soot", "rusty")
    line3(m, (20, 0, 38), (20, 0, 69), "steel2")
    m.box(17, -2, 34, 23, 2, 38, "hazard")
    line3(m, (18, 0, 30), (22, 0, 30), "steel2", r=0.6)
    K.vox(m, 26, 0, 72, "red_glow")
    return done(m, 9, dapple=0.2)


def ribs(f):
    """A ship half cut up on the slip: keel, ribs and the plates left on her."""
    m = V.Model(158, 62, 46)
    for x in range(-72, 72, 18):                 # keel blocks
        m.box(x, -9, 0, x + 6, 9, 4, "bark")
        m.box(x, -9, 0, x + 6, -8, 4, "bark2")
    m.box(-76, -3, 4, 74, 3, 8, "rusty")
    for i, x in enumerate(range(-66, 70, 11)):
        k = 1.0 - (abs(x) / 78.0) ** 2.4
        w, h = 27 * k + 3, 32 * k + 7
        for t in range(0, 181, 3):
            a = math.radians(t)
            if i in (5, 6) and 40 < t < 140:     # cut away amidships
                continue
            y, z = -w * math.cos(a), 8 + h * math.sin(a) * (0.9 if t > 90 else 1.0)
            m.box(x - 1, y - 1, z - 1, x + 1, y + 1, z + 1, "rust_streak" if i % 3 else "gunmetal")
    rnd = random.Random(5)
    X, Y, Z = m._grid()
    k = np.clip(1.0 - (np.abs(X) / 78.0) ** 2.4, 0, 1)
    d = np.hypot(Y / (27 * k + 3), (Z - 8) / (32 * k + 7))
    for _ in range(26):                          # what plating is left
        x0 = rnd.randint(-6, 5) * 11 - 0
        y0 = rnd.choice([-24, -16, 6, 14, 20])
        mat = rnd.choice(["olive", "rusty", "ochre2", "gunmetal", "rusty"])
        w = rnd.randint(7, 11)
        m.fill((d > 0.93) & (d < 1.02) & (Z > 8 + rnd.randint(0, 6)) & (X > x0) & (X < x0 + w) & (Y > y0) & (Y < y0 + 9), mat, only_empty=True)
    m.cylinder((-77, 0, 16), 8, 8, "x", "soot", r2=6)
    m.cylinder((-78, 0, 16), 5, 2, "x", "rock1")
    m.box(-12, -8, 8, 2, 8, 18, "soot")          # her reactor, bare
    KI.face_cells(m, -10, 0, 11, 15, "ember", j=23)
    for x, y in ((-30, -26), (8, -27), (44, -22)):   # cutters' lamps and gear
        m.box(x, y, 0, x + 7, y + 5, 4, "ochre2")
        line3(m, (x + 3, y + 3, 4), (x + 3, y + 3, 16), "steel2")
        m.box(x + 1, y + 1, 16, x + 6, y + 4, 18, "lamp_amber")
    return done(m, 12, dapple=0.24, light=0.35)


# =================================================================== works


def core_base(f):
    s = STYLES[ST[f]]
    if f == "vharr":                             # a nest of roots and arteries; the heart sits in it
        m = V.Model(66, 48, 34)
        m.ellipsoid((0, 0, 0), (30, 21, 8), "umbra_black")
        m.ellipsoid((0, 0, 9), (19, 13, 7), "red_dark")
        rnd = random.Random(3)
        for k in range(11):
            a = k * math.tau / 11 + 0.2
            x, y = math.cos(a), math.sin(a)
            tube(m, [(31 * x, 22 * y, 1), (25 * x, 17 * y, 9 + rnd.random() * 5), (17 * x, 11 * y, 8)], "umbra_violet", r=1.4)
            if y > 0.1:                          # ribs hold it from behind
                tube(m, [(27 * x, 19 * y, 4), (25 * x, 18 * y, 20), (17 * x, 14 * y, 32)], "umbra_black2", r=1.4)
                line3(m, (17 * x, 14 * y, 31), (15 * x, 13 * y, 33), "red_glow_dim")
        for x in (-12, -4, 5, 13):
            tube(m, [(x, -20, 1), (x * 0.9, -15, 7), (x * 0.6, -10, 10)], "red_glow_dim")
        return done(m, 6)
    m = V.Model(66, 48, 44)
    if f == "concord":
        KI.disc_slab(m, 0, 0, 23.5, 0, 3, "rock2")
        KI.disc_slab(m, 0, 0, 21, 3, 6, "ivory2")
        KI.disc_slab(m, 0, 0, 21, 5, 6, "ivory", r0=18)
        KI.disc_slab(m, 0, 0, 17.5, 5, 6, "gold2", r0=16)
        m.cylinder((0, 0, 6), 6, 36, "z", "teal_glow_dim")
        m.cylinder((0, 0, 6), 3, 36, "z", "teal_glow")
        for z, r in ((6, 10), (10, 8)):
            KI.disc_slab(m, 0, 0, r, z, z + 3, "ivory2")
            KI.disc_slab(m, 0, 0, r, z + 2, z + 3, "gold2", r0=r - 1.5)
        for k in range(4):                       # four masts round it
            a = math.pi / 4 + k * math.pi / 2
            x, y = 17 * math.cos(a), 14 * math.sin(a)
            m.box(x - 2, y - 2, 5, x + 2, y + 2, 30, "ivory2")
            m.box(x - 2, y - 2, 12, x + 2, y - 1, 26, "rock2")
            m.box(x - 0.6, y - 2, 13, x + 0.6, y - 1, 25, "lamp_amber")
            m.box(x - 3, y - 3, 30, x + 3, y + 3, 32, "gold2")
        for x in (-28, 24):                      # control desks
            KI.round_box(m, x, -20, 0, x + 6, -8, 8, "ivory2")
            m.box(x + 1, -19, 7, x + 5, -9, 8, "cyan_dim")
        return done(m, 5, dapple=0.1)
    # rust: a blast furnace with a flywheel standing over it
    KI.round_box(m, -26, -14, 0, 26, 18, 5, "soot")
    K.hazard(m, K.ring_of_rect(m, -26, -14, 26, 18))
    m.cylinder((0, 3, 5), 16, 20, "z", "rusty", r2=12)
    m.cylinder((0, 3, 25), 12, 9, "z", "gunmetal", r2=8)
    for z in (9, 16, 23):
        r = 16.6 - (z - 5) * 0.2
        KI.disc_slab(m, 0, 3, r, z, z + 1, "ochre2", r0=r - 2)
    KI.disc_slab(m, 0, 3, 6.5, 33, 34, "molten")
    m.box(-7, -16, 5, 7, -8, 17, "gunmetal")     # its mouth
    m.box(-5, -16, 6, 5, -12, 15, "furnace")
    m.box(-4, -16, 6, 4, -14, 10, "molten")
    m.box(-5, -23, 0, 5, -14, 3, "soot")
    m.box(-2, -23, 2, 2, -14, 3, "ember")
    for x in (-24, 20):
        m.cylinder((x + 2, 8, 5), 4, 26, "z", "gunmetal")
        KI.disc_slab(m, x + 2, 8, 4.6, 14, 16, "ochre2")
        tube(m, [(x + 2, 8, 30), (x + 2, 8, 36), (0, 8, 36)], "copper", r=1.0)
    return done(m, 7, dapple=0.22)


def core(f):
    """The part that moves: rings, a heart, a flywheel."""
    if f == "concord":
        m = V.Model(40, 40, 6)
        KI.disc_slab(m, 0, 0, 17, 1, 4, "gold2", r0=13.5)
        KI.disc_slab(m, 0, 0, 16.2, 3, 5, "ivory", r0=14.3)
        for k in range(6):
            a = k * math.tau / 6
            x, y = 15.4 * math.cos(a), 15.4 * math.sin(a)
            m.box(x - 2, y - 2, 0, x + 2, y + 2, 5, "ivory2")
            m.box(x - 1, y - 1, 4, x + 1, y + 1, 5, "teal_glow")
        return m
    if f == "vharr":
        m = V.Model(34, 28, 32)
        m.ellipsoid((-3, 0, 14), (11, 10, 13), "red_dark")
        m.ellipsoid((6, 1, 16), (9, 9, 11), "red_dark")
        x, y, z = m._grid()
        n = np.sin(x * 0.7 + np.sin(z * 0.45) * 2) + np.sin(z * 0.6 + y * 0.5)
        m.fill(np.broadcast_to(n > 1.25, m.g.shape), "red_glow", only_solid=True)
        m.fill(np.broadcast_to(np.abs(n + 0.6) < 0.16, m.g.shape), "red_glow_dim", only_solid=True)
        for p in ([(-6, 1, 24), (-9, 3, 29), (-14, 4, 31)], [(4, 2, 25), (5, 4, 30), (13, 4, 31)], [(-1, 0, 26), (-1, 1, 31)]):
            tube(m, p, "umbra_violet", r=1.6)
        return done(m, 8, dapple=0.1)
    m = V.Model(40, 40, 8)
    KI.disc_slab(m, 0, 0, 18, 2, 6, "rusty", r0=13)
    KI.disc_slab(m, 0, 0, 18, 5, 6, "ochre2", r0=16)
    for k in range(5):
        a = k * math.tau / 5
        line3(m, (0, 0, 4), (15 * math.cos(a), 15 * math.sin(a), 4), "gunmetal", r=1.2)
    for k in range(18):
        a = k * math.tau / 18
        x, y = 18.4 * math.cos(a), 18.4 * math.sin(a)
        m.box(x - 1, y - 1, 2, x + 1, y + 1, 6, "steel2")
    KI.disc_slab(m, 0, 0, 5, 1, 7, "gunmetal")
    KI.disc_slab(m, 0, 0, 2.4, 6, 8, "molten")
    return done(m, 10, dapple=0.2)


def engine(f):
    """One of the drives, lying east to west with its burner aft (west)."""
    s = STYLES[ST[f]]
    m = V.Model(46, 32, 28)
    if f == "vharr":
        for x in range(-20, 20):                 # a gland, ringed like a grub
            r = 10 + 2.4 * math.sin(x * 0.75) - max(0, x - 8) * 0.45
            m.cylinder((x, 0, 12), r, 1, "x", "umbra_violet" if math.sin(x * 0.75) > 0.7 else "umbra_black")
        m.cylinder((-23, 0, 12), 9, 5, "x", "red_dark")
        m.cylinder((-23, 0, 12), 6, 3, "x", "red_glow")
        for x in (-12, -3, 6):
            m.ellipsoid((x, -9, 13), (2.4, 3, 4), "red_glow_dim")
            for y in (-12, 11):
                tube(m, [(x, y * 0.6, 6), (x + 2, y, 1)], "umbra_black2", r=1.2)
        return done(m, 14)
    m.box(-18, -10, 0, 18, 10, 4, s["dark"])
    for x in (-15, 9):
        m.box(x, -11, 3, x + 5, 11, 10, s["trim"] if f == "rust" else "rock2")
    m.cylinder((-17, 0, 14), 10, 32, "x", s["body"])
    m.cylinder((-22, 0, 14), 11, 6, "x", "gunmetal", r2=9)
    m.cylinder((-23, 0, 14), 7, 4, "x", "furnace" if f == "rust" else "teal_glow_dim")
    m.cylinder((-23, 0, 14), 3.5, 5, "x", "molten" if f == "rust" else "teal_glow")
    for x in (-13, -5, 3, 11):
        m.cylinder((x, 0, 14), 11, 2, "x", s["trim"] if f == "rust" else "gold2")
    m.cylinder((15, 0, 14), 7, 6, "x", "gunmetal", r2=4)
    for y in (-6, 0, 6):                         # feed pipes over the top
        tube(m, [(17, y, 12), (19, y, 24), (4, y * 0.8, 25)], "copper", r=0.8)
    KI.face_cells(m, -11, -7, 12, 16, "window_dim", j=6)
    m.box(12, -14, 0, 21, -8, 12, s["body"])     # its desk
    m.box(13, -14, 6, 20, -13, 11, "dark")
    for x in (14, 16, 18):
        K.vox(m, x, -13.5, 8, "lamp_amber" if x != 16 else "green_glow_dim")
    return done(m, 15, dapple=0.2 if f == "rust" else 0.1)


# ==================================================================== guns


def gun(f, south=False):
    """A broadside gun on its turntable, breech to the room, barrels out."""
    s = STYLES[ST[f]]
    d = -1 if south else 1
    m = V.Model(40, 64, 30)

    def B(x0, y0, z0, x1, y1, z1, mat):
        a, b = sorted((y0 * d, y1 * d))
        m.box(x0, a, z0, x1, b, z1, mat)

    KI.disc_slab(m, 0, -8 * d, 19, 0, 2, s["dark"])
    KI.disc_slab(m, 0, -8 * d, 19, 1, 3, s["trim"] if f != "concord" else "gold2", r0=17)
    KI.disc_slab(m, 0, -8 * d, 14, 2, 4, s["body"])
    if f == "vharr":                             # a throat that spits
        m.ellipsoid((0, -9 * d, 12), (13, 13, 10), "umbra_black")
        m.ellipsoid((0, -14 * d, 14), (8, 8, 9), "red_dark")
        for y in range(-4, 30):
            r = 7.5 - y * 0.11 + (1.1 if y % 6 < 2 else 0)
            m.cylinder((0, y * d - 0.5, 15), r, 1, "y", "umbra_violet" if y % 6 < 2 else "umbra_black")
        for y in (28, 30):
            m.cylinder((0, y * d - 0.5, 15), 5, 2, "y", "red_glow")
        for x in (-9, 9):
            tube(m, [(x, -18 * d, 6), (x * 1.5, -14 * d, 14), (x * 0.8, -2 * d, 18)], "umbra_violet", r=1.4)
            m.ellipsoid((x, -16 * d, 12), (3, 4, 4), "red_glow_dim")
        return done(m, 17)
    B(-12, -20, 4, 12, 2, 9, s["body"])
    for x in (-12, 9):                           # cheeks
        B(x, -16, 9, x + 3, 4, 20, s["body"])
        B(x, -16, 19, x + 3, 4, 21, s["trim"] if f == "rust" else "gold2")
    for x in ((-5, 5) if f == "concord" else (0,)):
        r = 3.6 if f == "concord" else 6.2
        y0, y1 = sorted((-18 * d, 30 * d))
        m.cylinder((x, y0, 15), r, y1 - y0, "y", "ivory2" if f == "concord" else "gunmetal")
        B(x - r - 1, -24, 15 - r - 1, x + r + 1, -14, 15 + r + 1, "gunmetal" if f == "concord" else "rusty")
        B(x - 1.5, -25, 13, x + 1.5, -23, 17, "brass")
        for y in (4, 14, 24):
            a = min(y * d, (y + 3) * d)
            m.cylinder((x, a, 15), r + 1, 3, "y", "gold2" if f == "concord" else ("ochre2" if y != 14 else "hazard"))
        a = min(29 * d, 31 * d)
        m.cylinder((x, a, 15), r - 1.4, 3, "y", "teal_glow_dim" if f == "concord" else "soot")
    B(-17, -26, 0, -13, -18, 13, s["body"])      # the layer's seat and wheel
    KI.ring_xz(m, -15, 15, 2, 4, *sorted((-20 * d, -19 * d)), "brass")
    if f == "rust":
        for x in (-10, 10):
            tube(m, [(x, -12 * d, 20), (x * 0.6, 0, 26), (x * 0.5, 10 * d, 22)], "copper", r=0.8)
        rivets(m, [(x, y * d) for x in (-10.5, 10.5) for y in (-14, -8, -2, 3)], 21, "steel2")
    return done(m, 18, dapple=0.22 if f == "rust" else 0.1)


def shells(f):
    s = STYLES[ST[f]]
    m = V.Model(18, 24, 18)
    if f == "vharr":
        m.ellipsoid((0, 0, 0), (8.5, 11, 5), "umbra_black")
        for x, y, r in ((-3, -5, 4), (3, -2, 4.4), (-2, 4, 4), (3.5, 6, 3.4)):
            m.ellipsoid((x, y, 6), (r, r, r + 2), "red_dark")
            m.ellipsoid((x, y - 1, 9), (r * 0.5, r * 0.5, 3), "red_glow_dim")
        return done(m, 20)
    m.box(-8, -11, 0, 8, 11, 2, s["dark"])
    for y in (-11, 10):
        for x in (-8, 7):
            m.box(x, y, 0, x + 1, y + 1, 15, s["trim"])
    for z, n in ((4, 3), (9, 3), (13, 2)):
        for k in range(n):
            x = (k - (n - 1) / 2) * 5
            m.cylinder((x, -10, z), 2.3, 15, "y", "brass" if f == "concord" else "gunmetal")
            m.cylinder((x, 5, z), 2.3, 6, "y", "ivory" if f == "concord" else "hazard", r2=0.6)
            K.vox(m, x, -9.5, z, "gold2")
    return done(m, 21)


# ================================================================== street


def column(f):
    """Taller and heavier than a station's: these hold up a warship."""
    s = STYLES[ST[f]]
    m = V.Model(20, 16, 58)
    if f == "vharr":
        for z in range(57):
            k = abs(z / 56.0 - 0.45)
            r = 3.4 + 12 * k ** 2.1 + (0.8 if z % 7 < 2 else 0)
            x, y = m.xy()
            sel = np.hypot((x - 1.4 * math.sin(z * 0.13)) / min(r, 9.4), y / min(r, 7.4)) < 1
            m.g[sel, z] = M["umbra_violet" if z % 7 < 2 else "umbra_black"]
        for z in range(10, 46, 9):
            m.ellipsoid((1.4 * math.sin(z * 0.13), -4, z), (1.6, 2.2, 3), "red_glow_dim")
        return done(m, 23)
    if f == "concord":
        KI.round_box(m, -9, -7, 0, 9, 7, 4, "rock2", r=0)
        KI.round_box(m, -8, -6, 4, 8, 6, 9, "ivory2")
        for x in (-5, 5):                        # a pair of shafts
            m.box(x - 2.6, -4, 9, x + 2.6, 4, 48, "ivory2")
            m.box(x - 1, -4, 12, x + 1, -3, 45, "rock2")
            m.box(x - 0.5, -4, 14, x + 0.5, -3, 43, "lamp_amber")
        m.box(-2, -2, 9, 2, 2, 48, "gunmetal")
        for z in (20, 34):
            m.box(-8, -5, z, 8, 5, z + 2, "gold2")
        KI.round_box(m, -8, -6, 46, 8, 6, 50, "gold2", r=0)
        KI.round_box(m, -9.5, -7.5, 50, 9.5, 7.5, 57, "ore_grey")
        m.paint_top(K.ring_of_rect(m, -8, -6, 8, 6), "gold2")
        KI.face_cells(m, -7, 7, 52, 54, "window_dim", j=1)
        return done(m, 24, dapple=0.1)
    m.box(-8, -7, 0, 8, 7, 3, "soot")            # girders, pipes and a mast lamp
    for x in (-6, 4):
        m.box(x, -4, 3, x + 2, 4, 54, "rusty")
    for z in range(4, 50, 8):
        line3(m, (-5, -3, z), (5, -3, z + 7), "ochre2")
        line3(m, (5, -3, z), (-5, -3, z + 7), "gunmetal")
    m.box(-3, 1, 3, 0, 4, 54, "copper")
    m.box(-8, -6, 52, 8, 6, 56, "gunmetal")
    m.box(-6, -7, 22, 4, -4, 31, "olive")
    m.box(-5, -7, 23, 3, -6, 30, "ochre2")
    m.box(-3, -8, 25, 1, -6, 28, "soot")
    line3(m, (7, -5, 50), (7, -6, 42), "steel2")
    m.box(5, -7, 38, 9, -4, 42, "lamp_amber")
    return done(m, 25, dapple=0.24)


def banner(f):
    """The fleet's colours on a standard."""
    a, b = CLOTH[f]
    m = V.Model(20, 8, 50)
    s = STYLES[ST[f]]
    pole = {"concord": "gold2", "vharr": "umbra_violet", "rust": "steel2"}[f]
    KI.disc_slab(m, 0, 1, 3.6, 0, 3, s["dark"])
    line3(m, (0, 1, 2), (0, 1, 47), pole, r=0.6)
    line3(m, (-9, 1, 45), (9, 1, 45), pole)
    rnd = random.Random(name_seed(f))
    for x in range(-8, 8):
        end = {"concord": 12 + abs(x + 0.5) * 0.9, "vharr": 10 + (x * 5 % 7), "rust": 13 + rnd.randint(0, 5)}[f]
        for z in range(int(end), 45):
            y = 0.5 - 1.2 * math.sin(z * 0.22 + x * 0.35)
            K.vox(m, x + 0.5, y, z, b if abs(x + 0.5) > 6.6 or z < end + 2 else a)

    def ink(x, z):
        K.vox(m, x + 0.5, -0.5 - 1.2 * math.sin(z * 0.22 + x * 0.35) + 0.4, z, b)
    for x in range(-5, 5):
        for z in range(25, 38):
            u, w = x + 0.5, z - 31
            on = {"concord": abs(math.hypot(u, w) - 4) < 0.9 or (abs(u) < 0.8 and w < 3),
                  "vharr": abs(abs(u) - 2.6 - 0.05 * w * w) < 0.8 or (abs(u) < 1 and abs(w) < 2),
                  "rust": abs(abs(u) - abs(w)) < 1.2 and abs(w) < 5}[f]
            if on:
                ink(x, z)
    return done(m, 27, dapple=0.1)


def garden(f):
    """Something green: hydroponics, a bed of hive growths, a tub of weeds."""
    rnd = rnd_for(f, "garden")
    m = V.Model(30, 22, 26)
    if f == "vharr":
        m.ellipsoid((0, 0, 0), (13, 9.5, 5), "umbra_black")
        for _ in range(13):                      # stalks with a lit bulb
            x, y = rnd.uniform(-10, 10), rnd.uniform(-6, 6)
            h = rnd.uniform(9, 21)
            q = (x + rnd.uniform(-3, 3), y - 1, h)
            tube(m, [(x, y, 3), (x + 0.6, y, h * 0.6), q], "umbra_violet")
            m.ellipsoid(q, (1.8, 1.8, 2.2), rnd.choice(["red_glow_dim", "umbra_violet", "red_glow"]))
        return done(m, 29)
    if f == "concord":
        KI.round_box(m, -13, -9, 0, 13, 9, 7, "ivory2")
        m.paint_top(K.ring_of_rect(m, -13, -9, 13, 9), "gold2")
        m.box(-11, -7, 5, 11, 7, 7, "bark")
        KI.face_cells(m, -10, 10, 3, 4, "lamp_amber", j=2)
        leaf = ("leaf1", "leaf2")
    else:
        for x in (-7, 7):                        # cut-down fuel drums
            m.cylinder((x, 0, 0), 6.6, 9, "z", "olive" if x < 0 else "ochre2")
            KI.disc_slab(m, x, 0, 7, 3, 4, "rusty", r0=5.6)
            KI.disc_slab(m, x, 0, 5.4, 8, 9, "bark")
        leaf = ("leaf1", "leaf2")
    for _ in range(34 if f == "concord" else 22):
        x, y = rnd.uniform(-10, 10), rnd.uniform(-6, 6) if f == "concord" else rnd.uniform(-4, 4)
        h = rnd.uniform(10, 17) if f == "concord" else rnd.uniform(11, 21)
        line3(m, (x, y, 6), (x + rnd.uniform(-2, 2), y + rnd.uniform(-2, 1), h), leaf[1])
        m.ellipsoid((x, y, h), (rnd.uniform(1.4, 2.6), rnd.uniform(1.4, 2.4), rnd.uniform(1.4, 2.2)), rnd.choice(leaf))
        if rnd.random() < 0.25:
            K.vox(m, x, y - 1.6, int(h), "gold2" if f == "concord" else "furnace")
    return done(m, 30)


def stall(f, v):
    """A market stall of the fleet's own kind."""
    a, b = CLOTH[f]
    rnd = random.Random(name_seed(f) + v)
    m = V.Model(42, 24, 38)
    if f == "vharr":                             # an open shell with things in it
        for t in range(0, 181, 2):
            q = math.radians(t)
            for y in range(-2, 9):
                r = 1 - (y - 9) ** 2 * 0.0012
                m.box(-18 * math.cos(q) * r - 1, y - 0.5, 30 * math.sin(q) * r, -18 * math.cos(q) * r + 1, y + 0.5, 30 * math.sin(q) * r + 1.5, "umbra_black" if y % 3 else "umbra_violet")
        m.ellipsoid((0, -4, 2), (17, 6, 7), "umbra_black2")
        for x in range(-13, 14, 5):
            m.ellipsoid((x, -5, 9), (2.3, 2.6, rnd.uniform(2, 4)), rnd.choice(["red_glow_dim", "umbra_violet", "red_dark"] if v else ["red_glow_dim", "ivory2", "red_dark"]))
        for x in (-8, 0, 8):
            tube(m, [(x, 0, 27), (x, -1, 20)], "umbra_violet")
            m.ellipsoid((x, -1, 19), (1.8, 1.8, 2.2), "red_glow_dim")
        return done(m, 33 + v)
    wood = "ivory2" if f == "concord" else ["rusty", "olive", "ochre2"][v]
    KI.round_box(m, -17, -9, 0, 17, -1, 9, wood, r=0)
    m.box(-18, -10, 8, 18, 0, 10, "gold2" if f == "concord" else "bark")
    for x in range(-16, 16, 4):
        m.box(x, -9, 2, x + 0.6, -8, 8, "rock2" if f == "concord" else "soot")
    for x in range(-15, 15, 4):                  # the goods
        k = rnd.choice(["furnace", "ochre2", "olive", "brass", "ivory2", "copper", "steel2"])
        if rnd.random() < 0.5:
            crate(m, x, -8, 10, 3, 4, rnd.randint(2, 4), k, "bark" if f == "rust" else "gold2")
        else:
            m.ellipsoid((x + 1.5, -5, 11), (1.6, 2, 2), k)
    post = "gold2" if f == "concord" else "steel2"
    for x in (-18, 17):
        m.box(x, -9, 0, x + 1, -8, 27, post)
        m.box(x, 8, 0, x + 1, 9, 33, post)
    for x in range(-20, 20):                     # awning, falling to the south, patched on the clans'
        c = a if (x // 4) % 2 else b
        if f == "rust":
            c = [("olive", "ochre2"), ("rusty", "gunmetal"), ("bark", "olive")][v][(x // rnd.choice([4, 5, 7])) % 2]
        for y in range(-12, 11):
            z = 30 + y * 0.28 - (0.8 if f == "rust" and x % 7 < 2 else 0)
            K.vox(m, x + 0.5, y + 0.5, int(z), c)
        for z in range(24 + (x % 3 if f == "rust" else 0), 27):
            K.vox(m, x + 0.5, -11.5, z, c)
    for x in range(-15, 16, 6):
        K.vox(m, x, -8.5, 25, "lamp_amber")
        K.vox(m, x, -8.5, 24, "lamp_amber")
    m.box(-12, 5, 0, 12, 9, 22, "gunmetal" if f == "rust" else "rock2")   # shelves behind
    for z in (6, 13, 20):
        m.box(-12, 4, z, 12, 6, z + 1, wood)
        for x in range(-10, 11, 4):
            m.box(x, 4, z + 1, x + 2, 6, z + 3 + rnd.randint(0, 2), rnd.choice(["furnace", "brass", "copper", "ivory2"]))
    return done(m, 36 + v, dapple=0.2 if f == "rust" else 0.1)


def home(f, v):
    """Where people live: a shack out of ship plate, or a hive cell."""
    rnd = random.Random(name_seed(f) + v * 3)
    m = V.Model(56, 34, 46)
    if f == "vharr":
        x, y, z = m._grid()
        for cx, w, h in (((-10, 15, 34), (12, 13, 26)) if v == 0 else ((8, 17, 36), (-15, 11, 24))):
            for k in range(int(h)):              # ringed cells, a round door each
                r = w * math.sqrt(max(0.0, 1 - (k / h) ** 2.2)) + (0.9 if k % 5 < 2 else 0)
                sel = np.hypot((x - cx) / max(r, 0.1), (y - 3) / max(r * 0.8, 0.1))[:, :, 0] < 1
                m.g[sel, k] = M["umbra_violet" if k % 5 < 2 else "umbra_black"]
            m.fill(np.broadcast_to((np.hypot((x - cx) / 5.0, (z - 8) / 8.5) < 1) & (y < 3) & (y > -13), m.g.shape), "red_dark", only_solid=True)
            m.fill(np.broadcast_to((np.hypot((x - cx) / 3.4, (z - 7) / 6.5) < 1) & (y < 3) & (y > -13), m.g.shape), "red_glow_dim", only_solid=True)
            for q in (-5, 1, 6):
                m.ellipsoid((cx + q, -5 + abs(q) * 0.3, h * 0.66), (1.5, 3, 1.8), "red_glow_dim", only_solid=True)
        return done(m, 40 + v)
    skin = ["rusty", "olive", "ochre2"][v]
    KI.round_box(m, -25, -9, 0, 25, 15, 22, skin, r=0)
    for x in range(-25, 25, rnd.choice([5, 6])):     # cladding out of whatever came to hand
        c = rnd.choice([skin, skin, "gunmetal", "rust_streak", "bark"])
        z0 = rnd.randint(0, 6)
        m.box(x, -10, z0, x + 5, -9, 22, c)
        m.box(x, -10, z0, x + 0.6, -9, 22, "soot")
    m.box(-28, -13, 22, 28, 16, 24, "gunmetal")
    X, Y = K.xy(m)
    m.paint_top((np.floor(X) % 3 == 0) & (Y > -14) & (Y < 16), "soot")
    for _ in range(5):                           # roof patches
        x, y = rnd.randint(-24, 14), rnd.randint(-11, 6)
        m.box(x, y, 24, x + rnd.randint(7, 11), y + 7, 25, rnd.choice(["olive", "rusty", "ochre2", "rust_streak"]))
    dx = [-16, 4, -4][v]                         # door
    m.box(dx, -11, 0, dx + 9, -9, 16, "bark2")
    m.box(dx + 1, -11, 0, dx + 8, -10, 15, "bark")
    K.vox(m, dx + 7, -11, 7, "brass")
    wx = [4, -18, 11][v]
    m.box(wx - 1, -11, 7, wx + 11, -10, 16, "soot")
    m.box(wx, -11, 8, wx + 10, -10, 15, "lamp_amber" if v != 1 else "window_dim")
    m.box(wx + 4.5, -11, 8, wx + 5.4, -10, 15, "soot")
    line3(m, (dx + 4, -10, 20), (dx + 4, -13, 19), "steel2")
    m.box(dx + 3, -14, 17, dx + 6, -12, 19, "lamp_amber")
    if v == 0:                                   # a second room on top, chimney, washing
        KI.round_box(m, -20, -4, 24, 2, 12, 37, "ochre2", r=0)
        m.box(-22, -7, 37, 4, 13, 39, "rusty")
        m.box(-14, -5, 27, -6, -4, 34, "lamp_amber")
        m.cylinder((16, 8, 24), 2.4, 18, "z", "gunmetal")
        KI.disc_slab(m, 16, 8, 3.6, 40, 42, "soot")
        line3(m, (4, -8, 36), (26, -8, 33), "steel2")
        for x in range(7, 25, 4):
            m.box(x, -9, 26, x + 2.6, -8, 34, rnd.choice(["olive", "ochre", "ivory2", "war_red"]))
    elif v == 1:                                 # water tank and a dish
        m.cylinder((-14, 5, 24), 7, 13, "z", "rusty")
        KI.disc_slab(m, -14, 5, 7.6, 29, 31, "ochre2", r0=5)
        m.cylinder((-14, 5, 37), 7, 4, "z", "gunmetal", r2=1)
        line3(m, (14, 6, 24), (14, 6, 36), "steel2", r=0.6)
        m.ellipsoid((14, 3, 38), (7, 2.4, 6), "steel2")
        m.ellipsoid((14, 1.4, 38), (5, 1.6, 4), "gunmetal")
        K.vox(m, 14, -0.5, 38, "red_glow")
    else:                                        # a cockpit for a skylight, and a ladder
        m.ellipsoid((6, 3, 24), (14, 9, 9), "gunmetal")
        m.ellipsoid((8, 1, 26), (11, 8, 8), "window_dim")
        for x in (0, 8, 15):
            m.box(x, -9, 24, x + 1, 12, 35, "gunmetal", only_solid=True)
        for x in (-24, -20):
            line3(m, (x, -13, 0), (x, -13, 28), "steel2")
        for z in range(3, 28, 3):
            line3(m, (-24, -13, z), (-20, -13, z), "steel2")
    return done(m, 44 + v, dapple=0.26, light=0.35)


def pod(f, v):
    """Brood pods, lit from inside; one is empty."""
    m = V.Model(30, 26, 32)
    x, y, z = m._grid()
    m.ellipsoid((0, 1, 0), (13, 10, 5), "umbra_black")
    h, r = [(28, 9), (23, 8), (17, 9)][v]
    d = ((x - 0) / r) ** 2 + ((y - 1) / (r * 0.9)) ** 2 + ((z - h * 0.52) / (h * 0.5)) ** 2
    if v < 2:
        m.fill(d <= 1, "red_dark")
        m.fill((d <= 1) & (np.abs(np.sin(np.arctan2(y - 1, x) * 3 + z * 0.12)) < 0.3), "umbra_violet")
        m.fill((d <= 1) & (y < 0) & (np.hypot(x / 5, (z - h * 0.5) / (h * 0.32)) < 1), "red_glow_dim")
        q = np.hypot((x + 1) / 2.4, (z - h * 0.48) / (h * 0.2)) < 1      # something curled up in it
        m.fill((d <= 1) & (y < 0) & (q | (np.hypot(x - 1.4, z - h * 0.66) < 2.2)), "umbra_black")
        m.ellipsoid((0, 1, h - 1), (3, 3, 3), "umbra_violet")
    else:                                        # split open and left
        m.fill((d <= 1) & (d > 0.62) & (z < h * 0.7 + 2.5 * np.sin(np.arctan2(y, x) * 5)), "umbra_black")
        m.fill((d <= 0.8) & (z < 6), "red_dark")
        m.fill((d <= 0.62) & (z < 7), "red_glow_dim")
        for a in (0.3, 2.2, 3.9, 5.2):
            tube(m, [(8 * math.cos(a), 1 + 7 * math.sin(a), 11), (13 * math.cos(a), 1 + 10 * math.sin(a), 8)], "umbra_violet", r=1.2)
    for a in range(7):
        t = a * math.tau / 7
        tube(m, [(9 * math.cos(t), 1 + 7 * math.sin(t), 6), (13.5 * math.cos(t), 1 + 10.5 * math.sin(t), 0)], "umbra_violet")
    return done(m, 50 + v, dapple=0.1)


def table(f):
    """A table with two seats; people sit at its west and east ends."""
    s = STYLES[ST[f]]
    m = V.Model(32, 14, 14)
    top = {"concord": "ivory2", "vharr": "umbra_black", "rust": "bark"}[f]
    seat = {"concord": "banner", "vharr": "red_dark", "rust": "olive"}[f]
    KI.disc_slab(m, 0, 0, 2.2, 0, 9, s["dark"])
    if f == "rust":                              # a cable drum
        KI.disc_slab(m, 0, 0, 5, 0, 1, "bark2")
        KI.disc_slab(m, 0, 0, 4, 1, 8, "bark2")
    KI.disc_slab(m, 0, 0, 6.4, 8, 10, top)
    KI.disc_slab(m, 0, 0, 6.4, 9, 10, {"concord": "gold2", "vharr": "umbra_violet", "rust": "rusty"}[f], r0=5.4)
    for x in (-11.5, 11.5):
        KI.disc_slab(m, x, 0, 3.4, 0, 4, s["dark"])
        KI.disc_slab(m, x, 0, 3.9, 4, 6, seat)
    m.box(-3, -2, 10, -1, 0, 13, "brass" if f != "vharr" else "red_glow_dim")
    m.box(2, 1, 10, 4, 3, 12, "ivory" if f != "vharr" else "red_dark")
    return done(m, 54)


# ================================================================= command


def war_table(f):
    """The front, laid out on a table (the hologram is its own model)."""
    s = STYLES[ST[f]]
    m = V.Model(72, 42, 18)
    X, Y = K.xy(m)
    r = np.hypot(X / 33.0, Y / 18.0)
    if f == "vharr":
        m.ellipsoid((0, 0, 0), (34, 19.5, 14), "umbra_black")
        m.g[:, :, 13:] = 0
        for k in range(10):
            a = k * math.tau / 10
            tube(m, [(35 * math.cos(a), 20 * math.sin(a), 0), (31 * math.cos(a), 17 * math.sin(a), 11), (26 * math.cos(a), 14 * math.sin(a), 15)], "umbra_violet", r=1.4)
        sel = np.hypot(X / 26.0, Y / 13.5) < 1
        m.g[sel, 10:14] = 0
        m.g[sel, 9] = M["red_dark"]
        rnd = random.Random(2)
        for _ in range(26):                      # hills and hollows grown in jelly
            m.ellipsoid((rnd.uniform(-20, 20), rnd.uniform(-9, 9), 9), (rnd.uniform(1.5, 4), rnd.uniform(1.5, 3), rnd.uniform(1, 3)), rnd.choice(["red_glow_dim", "umbra_violet", "red_dark"]))
        return done(m, 60)
    if f == "concord":
        m.polygon([(33 * math.cos(math.pi / 8 + k * math.pi / 4) * 1.06, 18 * math.sin(math.pi / 8 + k * math.pi / 4) * 1.06) for k in range(8)], 0, 3, "rock2")
        m.g[r < 0.78, 3:11] = M["ivory2"]
        m.g[r < 1.0, 10:13] = M["ivory2"]
        m.g[(r < 1.0) & (r > 0.9), 12] = M["gold2"]
        m.g[r < 0.84, 12] = M["corv_navy2"]
    else:                                        # two hatch covers on engine blocks
        m.box(-27, -11, 0, -10, 11, 10, "gunmetal")
        m.box(9, -11, 0, 27, 11, 10, "rusty")
        m.box(-33, -17, 10, 0, 17, 13, "rusty")
        m.box(0, -16, 10, 33, 18, 13, "olive")
        K.hazard(m, K.ring_of_rect(m, -33, -17, 33, 17))
        m.paint_top(K.rect_mask(m, -28, -13, 28, 13), "soot")
    ins = (m.g[:, :, 12] > 0) & ((r < 0.8) if f == "concord" else (np.abs(X) < 27) & (np.abs(Y) < 12))
    ix, iy = np.floor(X) % 8 == 0, np.floor(Y) % 8 == 0
    grid = ins & ((ix & iy) | ((ix | iy) & (np.floor(X + Y) % 4 == 0)))
    m.g[grid, 12] = M["teal_glow_dim" if f == "concord" else "ember"]
    rnd = random.Random(6)
    for _ in range(16):                          # counters for the fleets
        a, q = rnd.random() * math.tau, rnd.uniform(0.15, 0.68)
        x, y = 33 * q * math.cos(a), 17 * q * math.sin(a)
        side = rnd.choice(["gold2", "red_glow_dim", "olive"]) if f == "concord" else rnd.choice(["furnace", "brass", "steel2", "olive"])
        m.box(x - 1, y - 1, 13, x + 1, y + 1, 15 if rnd.random() < 0.6 else 16, side)
    if f == "rust":
        m.box(20, 6, 13, 24, 10, 17, "brass")
        line3(m, (-24, 8, 13), (-14, 10, 13), "ivory2")
    for x in range(-20, 21, 10):
        KI.face_cells(m, x - 2, x + 2, 5, 8, s["glow"] if f == "rust" else "teal_glow_dim", j=int(m.cy - 14))
    return done(m, 61, dapple=0.1, keep=("cyan_dim", "teal_glow_dim", "ember"))


def holo(f):
    """The hologram over the table: the systems and the lanes between them."""
    a, b = {"concord": ("teal_glow", "teal_glow_dim"), "vharr": ("red_glow", "red_glow_dim"), "rust": ("furnace", "ember")}[f]
    foe = "red_glow" if f != "vharr" else "lamp_amber"
    m = V.Model(56, 30, 18)
    rnd = random.Random(11)
    pts = []
    while len(pts) < 10:
        p = (rnd.uniform(-24, 24), rnd.uniform(-11, 11), rnd.uniform(3, 14))
        if math.hypot(p[0] / 25, p[1] / 12) < 1 and all(math.dist(p, q) > 9 for q in pts):
            pts.append(p)
    for i, p in enumerate(pts):
        for q in sorted(pts, key=lambda o: math.dist(p, o))[1:2 + i % 2]:
            line3(m, p, q, b)
        m.ellipsoid(p, (1.7, 1.7, 1.7), foe if i % 4 == 1 else a)
    for t in range(0, 360, 3):
        if t % 30 < 21:
            K.vox(m, 26 * math.cos(math.radians(t)), 13 * math.sin(math.radians(t)), 1, b)
    return m


def helm(f):
    """A bridge station looking east through the glass; its crew sits to the
    west of it."""
    s = STYLES[ST[f]]
    m = V.Model(28, 40, 26)
    if f == "vharr":
        m.ellipsoid((4, 0, 0), (8, 17, 13), "umbra_black")
        for y in (-11, -4, 4, 11):
            m.ellipsoid((0, y, 10), (3, 2.6, 2.6), "red_glow_dim")
            tube(m, [(7, y, 8), (11, y * 1.1, 17), (6, y * 1.1, 24)], "umbra_violet", r=1.2)
            m.ellipsoid((5.5, y * 1.1, 23), (1.8, 1.6, 1.8), "red_glow")
        m.ellipsoid((-9, 0, 2), (4.5, 4.5, 4), "umbra_violet")
        return done(m, 64)
    KI.round_box(m, 0, -18, 0, 10, 18, 9, s["body"], r=0)
    for y in range(-18, 18):                     # sloping desk
        for k in range(4):
            K.vox(m, 0.5 + k * 1.0 + 1, y + 0.5, 9 + k // 2, s["body"])
    m.box(5, -18, 9, 10, 18, 13, s["body"])
    g1, g2 = ("cyan_dim", "teal_glow_dim") if f == "concord" else ("ember", "green_glow_dim")
    for y in (-14, -3, 8):
        m.box(1, y - 1, 9, 4, y + 6, 10, "dark")
        m.box(1, y, 10, 4, y + 5, 11, g1 if y != -3 else g2)
        m.box(8, y - 2, 13, 9.5, y + 7, 23, "gunmetal")
        m.box(7, y - 1, 14, 8, y + 6, 22, g2 if y != -3 else g1)
    m.box(0, -18, 7, 1, 18, 9, "gold2" if f == "concord" else "ochre2")
    KI.face_cells(m, 2, 8, 3, 7, s["dark"], j=2)
    K.vox(m, 5, -17.5, 5, s["glow"])
    KI.disc_slab(m, -9, 0, 1.8, 0, 5, "gunmetal")    # the seat
    KI.round_box(m, -13, -4, 5, -5, 4, 7, "banner" if f == "concord" else "bark", r=0)
    m.box(-13, -4, 7, -11, 4, 16, "banner" if f == "concord" else "bark")
    if f == "rust":
        KI.disc_slab(m, 6, -10, 3, 13, 14, "brass")
        tube(m, [(9, 14, 12), (12, 15, 18), (12, 15, 25)], "copper")
    return done(m, 65, dapple=0.2 if f == "rust" else 0.1)


def dais(f):
    """The low step the admiral's chair stands on."""
    s = STYLES[ST[f]]
    m = V.Model(56, 44, 5)
    X, Y = K.xy(m)
    r = np.hypot(X, Y * 1.25)
    if f == "vharr":
        a = np.arctan2(Y, X)
        r = r + 1.6 * np.sin(a * 7)
    m.g[r < 27, 0:2] = M[s["dark"]]
    m.g[r < 24, 2:4] = M[s["slab"][0] if f != "concord" else "ore_grey"]
    if f == "concord":
        m.g[r < 14, 3] = M["corv_navy"]
    m.g[(r < 27) & (r > 25.5), 1] = M["gold2" if f == "concord" else s["dim"]]
    m.g[(r < 24) & (r > 22.4), 3] = M[s["trim"] if f != "concord" else "gold2"]
    m.g[(np.abs(r - 15) < 0.8), 3] = M[s["inlay"]]
    if f == "rust":
        K.hazard(m, (r < 24) & (r > 21.5))
    return done(m, 67)


def chair(f):
    """The admiral's chair, facing east."""
    m = V.Model(24, 24, 36)
    if f == "vharr":                             # a throne of ribs
        m.ellipsoid((0, 0, 0), (10, 10, 6), "umbra_black")
        m.box(-5, -6, 4, 6, 6, 9, "red_dark")
        for k in range(-3, 4):
            tube(m, [(-7, k * 1.6, 5), (-9, k * 2.3, 20), (-6, k * 3.1, 34 - abs(k) * 3)], "umbra_violet" if k % 2 else "umbra_black", r=1.2)
        for y in (-7, 7):
            tube(m, [(-6, y, 8), (3, y, 11), (8, y, 8)], "umbra_violet", r=1.4)
        m.ellipsoid((-7, 0, 25), (1.6, 2, 3), "red_glow")
        return done(m, 68)
    c = "banner" if f == "concord" else "bark"
    fr = "gold2" if f == "concord" else "rusty"
    KI.disc_slab(m, 0, 0, 7, 0, 2, "gunmetal")
    KI.disc_slab(m, 0, 0, 3, 2, 6, "gunmetal")
    KI.round_box(m, -7, -7, 6, 7, 7, 10, c, r=0)
    m.box(-8, -7, 8, -5, 7, 28, c)
    m.box(-9, -8, 6, -7, 8, 30, fr)
    m.box(-8, -4, 28, -6, 4, 33, fr)
    for y in (-9, 7):
        m.box(-6, y, 10, 7, y + 2, 15, fr)
        m.box(2, y, 15, 7, y + 2, 16, "cyan_dim" if f == "concord" else "ember")
    if f == "rust":                              # antlers of old exhausts
        for y in (-7, 7):
            tube(m, [(-8, y, 26), (-9, y * 1.35, 31), (-8, y * 1.5, 35)], "copper", r=1.0)
        KI.disc_slab(m, -7, 0, 2, 33, 35, "brass")
    else:
        m.box(-9.5, -2, 33, -5, 2, 35, "ivory")
        K.vox(m, -6, 0, 34, "teal_glow")
    return done(m, 69)


def glass(f, side=False):
    """The bridge's windows toward the camera: a sill, posts and a pane."""
    s = STYLES[ST[f]]
    m = V.Model(4, 16, 13) if side else V.Model(16, 4, 13)
    post = {"concord": "ivory2", "vharr": "umbra_black", "rust": "rusty"}[f]
    pane = {"concord": "cyan_dim", "vharr": "red_dark", "rust": "window_dim"}[f]
    a, b = (2, 8) if side else (8, 2)
    m.box(-a, -b, 0, a, b, 5, post)
    m.box(-a, -b, 4, a, b, 5, "gold2" if f == "concord" else s["trim"])
    if side:
        m.box(-1, -8, 5, 1, -6, 12, post)
        m.box(-0.6, -6, 5, 0.6, 8, 6, pane)
    else:
        m.box(-8, -1, 5, -6, 1, 12, post)
        m.box(-6, -0.6, 5, 8, 0.6, 6, pane)
    m.box(-(0.6 if side else 8), -(8 if side else 0.6), 11, 0.6 if side else 8, 8 if side else 0.6, 12, post)
    return done(m, 70)


PIECES = {
    "pad": pad, "core_base": core_base, "core": core, "engine": engine,
    "gun": gun, "gun_s": lambda f: gun(f, True), "shells": shells,
    "column": column, "banner": banner, "garden": garden,
    "table": table, "war_table": war_table, "holo": holo, "helm": helm, "dais": dais, "chair": chair,
    "glass": glass, "glass_side": lambda f: glass(f, True),
}
for _v in range(3):
    PIECES["stall_%d" % _v] = lambda f, v=_v: stall(f, v)
ONLY = {"rust": {"crane": crane, "ribs": ribs, **{"home_%d" % v: (lambda f, v=v: home(f, v)) for v in range(3)}},
        "vharr": {**{"home_%d" % v: (lambda f, v=v: home(f, v)) for v in range(2)}, **{"pod_%d" % v: (lambda f, v=v: pod(f, v)) for v in range(3)}},
        "concord": {}}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    args = [a for a in args if not a.startswith("--")]
    fleets = [a for a in args if a in ST] or list(ST)
    want = [a for a in args if a not in ST]
    for f in fleets:
        for n, fn in {**PIECES, **ONLY[f]}.items():
            if want and n not in want:
                continue
            m = fn(f)
            man = m.export("vx_md_%s_%s" % (f, n), blend=not fast, preview=not fast)
            print(f, n, "%dx%dx%d" % (m.sx, m.sy, m.sz), man["w"], man["h"])


if __name__ == "__main__":
    main()
