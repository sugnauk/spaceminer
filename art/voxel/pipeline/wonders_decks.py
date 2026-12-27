"""Galaxy at Large: the WONDERS of the criminal bases, motherships and war
bases (see wonders.py, which exports these with the rest). Smaller than a
station's, since the decks are narrow: about four tiles by three.

| Model | What |
|---|---|
| vx_wo_lamptree_mast, _lamp_0 to _5 | Gallows Rock: a ship's mast hung with lamps off other people's ships |
| vx_wo_still_pot, _brew_0 to _3 | Slake's Kitchens: a copper still, its glass column bubbling |
| vx_wo_dragon_body, _fire_0 to _3 | Splitrock: a dragon welded out of hull plates, wound round a mast |
| vx_wo_ride_floor, _roof, _0 to _3 | The Last Call: the liner's carousel |
| vx_wo_flame_basin, _fire_0 to _3, _boat | Concord mothership: the flame for ships that didn't come home |
| vx_wo_cannon_gun, _bird_0, _1 | Concord war base: the first siege gun, gone to flower |
| vx_wo_anemone_foot, _0 to _7 | Vharr mothership: something that sways with nobody near it |
| vx_wo_drum_shell, _arm_0 to _3 | Vharr war base: a drum that beats itself |
| vx_wo_prow_hull, _flag_0 to _3 | Rustbanner mothership: a Concord prow, brought home on chains |
| vx_wo_organ_case, _puff_0 to _2 | Rustbanner war base: an organ made of exhaust pipes |
"""
import math
import random

import numpy as np

import finer as F
import voxlib as V
from wonder_kit import Fine, GREENS, TAU, bloom, grid, joints, limb, noise, studs, trail, tuft
from wonders_stations import _grown_foot, _nest


def _round(m, rx, ry, h, top, side="opt_iron", rim="steel"):
    """A low round step to stand on."""
    X, Y, Z = grid(m)
    r = np.hypot(X / rx, Y / ry)
    m.fill((r < 1) & (Z < h), side)
    m.fill((r < 0.95) & (Z >= h - 1) & (Z < h), top)
    m.fill((r < 1) & (r > 0.94) & (Z >= h - 1) & (Z < h + 1), rim)
    if hasattr(m, "bar"):                                        # bolts and plate joints round a fine one
        joints(m, (r < 1) & (r > 0.96) & (Z < h), rx, ry, 24)
        studs(m, rx * 0.97, ry * 0.97, h + 1, 24, "bare_metal", 0.7, 0.5)
    return r


def _link(m, c, r, w, axis, mat):
    """One link of chain: a ring round c that lies across `axis`."""
    for k in range(10):
        a, b = k * TAU / 10, (k + 1) * TAU / 10
        p, q = [(r * math.cos(t), r * math.sin(t)) for t in (a, b)]
        turn = {"x": lambda u: (0, *u), "y": lambda u: (u[0], 0, u[1]), "z": lambda u: (*u, 0)}[axis]
        limb(m, np.add(c, turn(p)), np.add(c, turn(q)), w, w, mat)


def _flame(sx, sz, f, tones, n=3):
    """A flame in one of four shapes, hot heart to the front."""
    m = V.Model(sx, sx, sz + 2)
    X, Y, Z = grid(m)
    R = sx / 2 - 2.5
    for k, c in zip((1.0, 0.72, 0.42), tones):
        for i in range(n):
            a = i * TAU / n + f * TAU / 4
            top = sz * k * (0.72 + 0.28 * math.sin(f * TAU / 4 + i * 2.2))
            cx = 0.3 * R * math.cos(a) + 1.3 * np.sin(Z / 4.5 + f * TAU / 4 + i)
            cy = 0.3 * R * math.sin(a) - R * (1 - k) * 0.7
            w = R * 0.75 * k * np.clip(1 - Z / top, 0, 1) ** 0.6
            m.fill(np.hypot(X - cx, Y - cy) < w, c)
    return m


# ------------------------------------------------ Gallows Rock: the lamp tree

ARMS = ((-31, -2, 74), (-19, -9, 58), (-6, -12, 84), (9, -12, 64), (21, -7, 80), (32, -2, 60))


def lamptree_mast():
    """A mast cut off some freighter, stepped in a drum of anchor chain, with
    yards at every height to hang things from."""
    m = Fine(80, 58, 108)
    X, Y, Z = grid(m)
    r = _round(m, 38, 26, 4, "umbra_black", "opt_iron", "rust")
    m.fill((r < 0.9) & (Z >= 3) & (Z < 4) & ((np.floor(X) + np.floor(Y)) % 6 == 0), "opt_iron2")
    for k in range(3):                                           # chain, flaked down round the foot
        for i in range(40 - k * 6):
            a = i * TAU / (40 - k * 6)
            R = 25 - k * 3.6
            p = (R * math.cos(a), R * 0.66 * math.sin(a), 5.6 + k * 2.6)
            _link(m, p, 2.3, 0.9, "z" if i % 2 else ("x" if abs(math.cos(a)) > 0.7 else "y"), ("opt_iron2", "steel2", "rust")[(i * 7 + k) % 3])
    limb(m, (0, 4, 4), (0, 4, 102), 4.4, 2.0, "steel2")
    m.fill((np.hypot(X, Y - 4) < 5.4) & (Z > 8) & (Z % 22 < 2), "ad_orange")
    for x, y, z in ARMS:
        limb(m, (0, 4, z + 9), (x, y, z + 14), 1.8, 1.2, "opt_iron")
        limb(m, (0, 4, z - 3), (x * 0.55, y * 0.5 + 2, z + 11), 1.0, 0.8, "rust")
        for q in range(5):                                       # links, turned a quarter each
            _link(m, (x, y, z + 5.2 + q * 1.8), 0.9, 0.35, "y" if q % 2 else "x", "steel")
        m.sag((0, 4, z + 13), (x, y, z + 15), 3, 0.3, "umbra_black")      # its wire
        m.cylinder((x * 0.55, y * 0.5 + 2, z + 11), 1.6, 1.4, "z", "corv_gold2")
    m.ellipsoid((0, 4, 103), (3, 3, 2.5), "corv_gold2")
    for z in (22, 44, 66, 88):                                   # a bolted collar at each band, rungs between
        for a in range(8):
            m.dot(5.6 * math.cos(a * TAU / 8), 4 + 5.6 * math.sin(a * TAU / 8), z + 1, "bare_metal", 0.6)
    for z in range(12, 98, 4):
        for s in (-1, 1):
            limb(m, (0, 4, z), (s * (6.5 - z * 0.025), 2, z), 0.45, 0.45, "opt_iron2")
    m.most = 40
    return m


def _lamp(k):
    """Six lamps off six ships, no two of a shape."""
    m = Fine(18, 18, 22, "ads")
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    if k == 0:                                                   # a starboard light in its cage
        m.fill((r < 4) & (Z >= 4) & (Z < 13), "ad_green")
        m.fill((np.abs(r - 5) < 0.8) & (Z >= 3) & (Z < 14) & (np.abs(np.sin(np.arctan2(Y, X) * 2)) < 0.4), "steel")
        m.fill((r < 5.8) & (((Z >= 1) & (Z < 3)) | ((Z >= 13) & (Z < 16))), "steel2")
    elif k == 1:                                                 # a red wreck beacon, square
        m.fill((np.abs(X) < 5) & (np.abs(Y) < 5) & (Z >= 3) & (Z < 12), "ad_red")
        m.fill((np.abs(X) < 6) & (np.abs(Y) < 6) & (((Z >= 1) & (Z < 3)) | ((Z >= 12) & (Z < 14))), "ad_coal")
        m.fill((np.abs(X) + np.abs(Y) < 8 - (Z - 14) * 1.4) & (Z >= 14), "ad_coal")
        m.fill((np.abs(X) < 1.0) & (np.abs(Y) < 5.6) & (Z >= 3) & (Z < 12), "ad_coal")
    elif k == 2:                                                 # a brass cabin lantern
        m.fill((r < 3.4) & (Z >= 3) & (Z < 11), "ad_yellow")
        m.fill((r < 5) & (Z < 3), "corv_gold2")
        m.fill((r < 6.4 - (Z - 11) * 1.1) & (Z >= 11) & (Z < 17), "corv_gold2")
        for a in range(4):
            limb(m, (4.4 * math.cos(a * TAU / 4 + 0.8), 4.4 * math.sin(a * TAU / 4 + 0.8), 2), (4.4 * math.cos(a * TAU / 4 + 0.8), 4.4 * math.sin(a * TAU / 4 + 0.8), 12), 0.7, 0.7, "corv_gold")
    elif k == 3:                                                 # a searchlight, looking down at you
        d = -Y * 0.8 - (Z - 9) * 0.6
        q = np.sqrt(np.clip(X ** 2 + Y ** 2 + (Z - 9) ** 2 - d ** 2, 0, None))
        m.fill((q < 6.5) & (np.abs(d) < 5), "opt_iron2")
        m.fill((q < 5.2) & (d >= 3.4) & (d < 5.4), "ad_ice")
        m.box(-0.6, -0.6, 14, 0.6, 0.6, 18, "steel")
    elif k == 4:                                                 # a round porthole, still lit
        q = np.hypot(X, Z - 9)
        m.fill((q < 7.6) & (np.abs(Y) < 2.4), "steel2")
        m.fill((q < 5.6) & (Y < -1.2) & (Y > -2.8), "ad_sky")
        m.fill((q < 5.6) & (Y < -1.2) & (Y > -2.8) & ((np.abs(X) < 0.7) | (np.abs(Z - 9) < 0.7)), "steel")
    else:                                                        # a hazard bar off a loader
        m.fill((np.abs(X) < 8) & (np.abs(Y) < 3) & (Z >= 5) & (Z < 11), "ad_orange")
        m.fill((np.abs(X) < 8.6) & (np.abs(Y) < 3.4) & (Z >= 3) & (Z < 5), "ad_coal")
        m.fill((np.abs(X) < 8.6) & (np.abs(Y) < 3.4) & (Z >= 5) & (Z < 11) & (np.floor(X / 3) % 2 == 0), "ad_coal")
        m.box(-0.6, -0.6, 11, 0.6, 0.6, 18, "steel")
    m.box(-0.6, -0.6, 15, 0.6, 0.6, 20, "steel")
    if k in (0, 2):                                              # a wick or a coil inside, seen through the glass
        m.fill((np.abs(r - (4 if k == 0 else 3.4)) < 0.5) & (Z >= 4) & (Z < 12) & (Z % 2.5 < 0.5), "ad_teal" if k == 0 else "ad_orange")
    if k in (1, 5):
        for x in (-5, 5):
            for z in ((2, 13) if k == 1 else (4,)):
                m.dot(x, -6 if k == 1 else -3.6, z, "ad_silver", 0.6)
    if k == 3:                                                   # cooling fins and a yoke
        m.fill((q < 7) & (q > 5) & (d < 1) & (d > -5) & (d % 1.5 < 0.7), "steel")
    if k == 4:
        for a in range(10):
            m.dot(6.6 * math.cos(a * TAU / 10), -2.6, 9 + 6.6 * math.sin(a * TAU / 10), "corv_gold", 0.6)
    return m


# ---------------------------------------------- Slake's Kitchens: the still


def still_pot():
    """A copper still on a firebox, its long neck bent over to a glass column
    of coils, and a keg to catch what comes."""
    m = Fine(92, 50, 92)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < 44) & (np.abs(Y) < 22) & (Z < 4) & (np.abs(X) + np.abs(Y) < 60), "opt_iron")
    m.fill((np.abs(X) < 42) & (np.abs(Y) < 20) & (Z >= 3) & (Z < 4) & (np.abs(X) + np.abs(Y) < 57) & ((np.floor(X) + np.floor(Y)) % 4 == 0), "opt_iron2")
    q = np.hypot(X + 20, Y)
    m.fill((q < 17) & (Z >= 4) & (Z < 18), "ad_coal")
    m.fill((q < 17.6) & (((Z >= 4) & (Z < 6)) | ((Z >= 16) & (Z < 18))), "steel2")
    m.fill((np.abs(X + 20) < 7) & (Y < -12) & (Z >= 7) & (Z < 15), "umbra_black")
    m.fill((np.abs(X + 20) < 6) & (Y < -14) & (Z >= 7) & (Z < 9 + 4 * np.abs(np.sin(X * 1.1))), "ad_orange")
    m.fill((np.abs(X + 20) < 7) & (Y < -15.4) & (Z >= 7) & (Z < 15) & (X % 2 < 0.5), "steel2")
    R = np.interp(np.arange(m.sz), [18, 22, 34, 44, 52, 58, 64], [15, 19, 20, 15, 8, 6, 5])
    Rz = R[np.clip(np.floor(Z).astype(int), 0, m.sz - 1)]
    m.fill((q < Rz) & (Z >= 18) & (Z < 66), "copper")
    m.fill((q < Rz + 0.9) & (Z >= 18) & (Z < 66) & (np.isin(np.floor(Z), (22, 23, 40, 41, 55))), "corv_gold2")
    for k in range(16):                                          # rivets round the shoulder
        a = k * TAU / 16
        m.box(-20 + 19.6 * math.cos(a) - 0.5, 19.6 * math.sin(a) - 0.5, 31, -20 + 19.6 * math.cos(a) + 0.8, 19.6 * math.sin(a) + 0.8, 32.4, "corv_gold")
    pts = [(-20, 0, 64), (-19, 0, 74), (-12, 0, 82), (0, 0, 83), (12, 0, 78), (22, 0, 70)]
    for i in range(len(pts) - 1):
        limb(m, pts[i], pts[i + 1], 5 - i * 0.45, 4.6 - i * 0.45, "copper")
    for i in range(1, len(pts) - 1):
        x, y, z = pts[i]
        m.ellipsoid((x, y, z), (3.0, 5.6 - i * 0.45, 5.4 - i * 0.45), "corv_gold2")
    c = np.hypot(X - 22, Y)                                      # the column's ends and stays; the brew goes in between
    for z0 in (18, 64):
        m.fill((c < 11) & (Z >= z0) & (Z < z0 + 5), "corv_gold2")
    m.fill((c < 8) & (Z >= 4) & (Z < 18), "steel2")
    for a in (0.6, 2.54, 3.9, 5.5):
        limb(m, (22 + 10.4 * math.cos(a), 10.4 * math.sin(a), 20), (22 + 10.4 * math.cos(a), 10.4 * math.sin(a), 66), 0.8, 0.8, "corv_gold")
    limb(m, (22, -8, 14), (34, -11, 16), 1.8, 1.6, "copper")    # the tap, over a keg
    k = np.hypot(X - 36, Y + 11)
    m.fill((k < 7 - 0.06 * (Z - 9) ** 2 / 2) & (Z >= 4) & (Z < 14), "ad_brown")
    m.fill((k < 7.4) & np.isin(np.floor(Z), (5, 12)), "steel2")
    m.fill((k < 5) & (Z >= 12) & (Z < 14), "ad_lime")
    for x, y, h, col in ((37, 8, 9, "ad_teal"), (33, 14, 12, "ad_green"), (39, 1, 7, "ad_violet")):
        b = np.hypot(X - x, Y - y)
        m.fill((b < 2.8) & (Z >= 4) & (Z < 4 + h), col)
        m.fill((b < 1.2) & (Z >= 4 + h) & (Z < 8 + h), col)
    bricky = (q < 17) & (q > 15.5) & (Z >= 6) & (Z < 16) & ((np.abs(X + 20) > 7) | (Y > -12))
    row = np.floor(Z / 2)
    t = np.arctan2(Y, X + 20) * 17 / 4.2 + 0.5 * (row % 2)       # the firebox is brick
    m.fill(bricky, "ad_rust")
    m.fill(bricky & ((np.floor(t) * 7 + row * 5) % 11 > 6), "ad_brown")
    m.fill(bricky & ((Z % 2 < 0.5) | (t % 1 < 0.13)), "ad_coal")
    m.fill((q < Rz) & (q > Rz - 1.2) & (Z >= 18) & (Z < 60) & (noise(m, 1.6, 3) > 0.68), "ad_rust")      # beaten by hand
    m.cylinder((-8, -15, 30), 3.2, 1.6, "y", "corv_gold2")       # a pressure dial
    m.cylinder((-8, -16, 30), 2.5, 1.0, "y", "ad_cream")
    limb(m, (-8, -16.6, 30), (-6.6, -16.6, 31.4), 0.35, 0.3, "ad_red")
    for z in (20.5, 66.5):                                       # bolts in the column's flanges
        for a in range(12):
            m.dot(22 + 11 * math.cos(a * TAU / 12), 11 * math.sin(a * TAU / 12), z, "corv_gold", 0.7)
    for x, y in ((-40, -18), (40, -18), (-40, 18), (40, 18)):
        m.dot(x, y, 4.2, "bare_metal", 0.9)
    m.fill((k < 7.2) & (k > 5.5) & (Z >= 4) & (Z < 14) & (np.abs(np.sin(np.arctan2(Y + 11, X - 36) * 9)) < 0.12), "ad_bark")      # staves
    m.most = 40
    return m


def _brew(f):
    """The column: a coil in green spirit, bubbles going up."""
    m = Fine(24, 24, 44, "ads")
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((r < 8.6) & (Z < 42), "ad_pine")
    m.fill((r < 8.6) & (Z >= 34) & (Z < 42), "ad_teal")
    m.fill((r < 9.2) & (r > 6) & (np.abs(((Z - a * 7 / TAU) % 7) - 3.5) < 1.2) & (Z < 41), "ad_rust")
    rnd = random.Random(4)
    for _ in range(48):
        b, z = rnd.uniform(math.pi, TAU), (rnd.uniform(0, 34) + f * 34 / 4.0 * rnd.choice((1, 1, 2))) % 34
        m.ellipsoid((8.4 * math.cos(b), 8.4 * math.sin(b), z), (b * 7 % 1 * 0.7 + 0.6,) * 3, rnd.choice(("ad_lime", "ad_green", "ad_lime")))
    m.fill((r < 9.2) & (r > 8) & (np.abs(((Z - a * 7 / TAU) % 7) - 4.2) < 0.3) & (Z < 41), "ad_orange")      # a shine on the coil
    return m


# ------------------------------------------------- Splitrock: the scrap dragon


def dragon_body():
    """It goes one and a half times round the mast and comes over the top to
    look at you. Scales of hull plate, a crest of saw blades, headlamps."""
    m = Fine(92, 64, 98)
    X, Y, Z = grid(m)
    r = _round(m, 43, 29, 4, "opt_iron2", "opt_iron", "ad_orange")
    m.fill((r < 0.94) & (Z >= 3) & (Z < 4) & ((X % 12 < 0.5) | (Y % 10 < 0.5)), "umbra_black")
    limb(m, (0, 4, 4), (0, 4, 86), 5, 4, "steel2")
    m.fill((np.hypot(X, Y - 4) < 6.4) & (Z > 4) & (Z % 14 < 2) & (Z < 86), "rust")
    N = 150
    col = ("ad_orange", "ad_rust", "ad_silver", "ad_rust", "ad_orange", "ad_red")
    path = []
    for i in range(N + 1):
        u = i / N
        a = -0.4 + u * TAU * 1.62
        R = 33 - 15 * u
        path.append((R * math.cos(a), 1 + R * 0.72 * math.sin(a), 7 + 62 * u ** 1.15, 1.6 + 6.4 * min(1, u * 1.9) - 1.2 * max(0, u - 0.8) * 5))
    for i in range(N):
        x, y, z, w = path[i]
        x2, y2, z2, w2 = path[i + 1]
        c = col[(i // 5) % 6]
        limb(m, (x, y, z), (x2, y2, z2), w, w2, c)
        if i % 4 == 3 and i > 12:                                # the crest
            limb(m, (x, y, z + w - 1), (x - (x2 - x) * 3, y - (y2 - y) * 3, z + w + 4.4), 1.3, 0.3, "ad_yellow")
    P = np.array(path)
    for i in range(5, N, 5):                                     # where one plate laps the next
        d = P[i + 1, :3] - P[i, :3]
        d = d / np.linalg.norm(d)
        u = (X - P[i, 0]) * d[0] + (Y - P[i, 1]) * d[1] + (Z - P[i, 2]) * d[2]
        q = (X - P[i, 0]) ** 2 + (Y - P[i, 1]) ** 2 + (Z - P[i, 2]) ** 2 - u ** 2
        m.fill((np.abs(u) < 0.45) & (q < (P[i, 3] + 0.6) ** 2), "ad_coal")
    x, y, z, w = path[-1]                                        # neck, up and over to the front
    neck = [(x, y, z), (x * 0.9 - 2, y - 7, z + 9), (-6, -12, 82), (-1, -18, 80)]
    for i in range(3):
        limb(m, neck[i], neck[i + 1], 6.4, 6.4 if i < 2 else 6.8, ("ad_orange", "ad_rust", "ad_orange")[i])
        m.ellipsoid(neck[i + 1], (7, 7, 7), "ad_coal" if i < 2 else "ad_orange")
    hx, hy, hz = 0, -20, 77
    m.ellipsoid((hx, hy, hz + 2), (9, 8, 7), "ad_orange")        # skull
    m.box(hx - 6, hy - 11, hz - 1, hx + 6, hy, hz + 4, "ad_orange")          # snout
    m.box(hx - 6.6, hy - 11.6, hz + 3, hx + 6.6, hy - 4, hz + 5, "ad_rust")
    m.box(hx - 5, hy - 10, hz - 9, hx + 5, hy + 2, hz - 6, "ad_rust")        # jaw, open
    for s in (-1, 1):
        for k in range(3):
            m.box(hx + s * (4.5) - 0.8, hy - 11 + k * 3, hz - 3, hx + s * 4.5 + 0.8, hy - 9.6 + k * 3, hz - 1, "ad_white")
            m.box(hx + s * (4) - 0.8, hy - 9 + k * 3, hz - 6, hx + s * 4 + 0.8, hy - 7.6 + k * 3, hz - 4, "ad_white")
        m.ellipsoid((hx + s * 5.6, hy - 5, hz + 6), (2.6, 2.2, 2.4), "ad_yellow")
        m.ellipsoid((hx + s * 5.6, hy - 3.8, hz + 6.4), (3.2, 2.2, 3.0), "ad_coal")
        limb(m, (hx + s * 6, hy + 3, hz + 6), (hx + s * 14, hy + 11, hz + 17), 2.4, 0.7, "ad_silver")
        limb(m, (hx + s * 8, hy + 1, hz + 1), (hx + s * 15, hy + 6, hz + 2), 2.2, 0.8, "ad_silver")
        m.box(hx + s * 2.6 - 0.8, hy - 12, hz + 1, hx + s * 2.6 + 0.8, hy - 11, hz + 3, "umbra_black")
    for i in range(7, N - 6, 5):                                 # rivets along each plate, a weld on some
        x, y, z, w = path[i]
        d = P[i + 1, :3] - P[i, :3]
        d = d / np.linalg.norm(d)
        s1 = np.cross(d, (0, 0, 1.0))
        s1 = s1 / np.linalg.norm(s1)
        s2 = np.cross(s1, d)
        for b in range(9):
            t = -0.5 + b * TAU / 9
            e = P[i, :3] + (s1 * math.cos(t) + s2 * math.sin(t)) * (w + 0.1)
            m.dot(e[0], e[1], e[2], "ad_grey", 0.55)
    for s in (-1, 1):
        for k in range(3):                                       # slits for breath, whiskers of wire
            limb(m, (hx + s * 8.6, hy + 1 - k * 1.6, hz + 5), (hx + s * 9.2, hy - 0.4 - k * 1.6, hz + 0.5), 0.4, 0.4, "ad_coal")
        m.sag((hx + s * 5.6, hy - 10, hz + 1), (hx + s * 13, hy - 9, hz - 8), 3, 0.35, "ad_silver")
        m.cylinder((hx + s * 5.6, hy - 6.8, hz + 6), 2.0, 0.8, "y", "ad_cream")
    for k in range(5):
        m.dot(hx, hy - 9 + k * 2, hz + 5.2, "ad_silver", 0.6)
    m.most = 40
    return m


# --------------------------------------------------- The Last Call: carousel


def ride_floor():
    m = Fine(84, 84, 12)
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((r < 40) & (Z < 3), "ad_maroon")
    m.fill((r < 40) & (r > 38) & (Z < 4), "corv_gold2")
    m.fill((r < 36) & (Z < 6), "ad_navy")
    m.fill((r < 36) & (r > 34.4) & (Z >= 4) & (Z < 7), "corv_gold2")
    m.fill((r < 34) & (Z >= 5) & (Z < 6), "ad_cream")
    m.fill((r < 34) & (Z >= 5) & (Z < 6) & (np.floor(a / TAU * 16) % 2 == 0), "ad_red")
    m.fill((r < 36.6) & (r > 35) & (Z >= 2) & (Z < 4) & (np.floor(a / TAU * 48) % 2 == 0), "ad_yellow")
    seam = np.abs((a / TAU * 16 + 0.5) % 1 - 0.5) * TAU / 16 * r
    m.fill((r < 34) & (r > 10) & (Z >= 5) & (Z < 6) & (seam < 0.4), "corv_gold2")      # a brass strip between the boards
    m.fill((r < 34) & (r > 10) & (Z >= 5.5) & (Z < 6) & ((r + 0.3) % 6 < 0.5), "ad_maroon")
    m.fill((r < 39.6) & (r > 36.5) & (Z >= 2.5) & (Z < 3.5) & (np.abs(np.sin(a * 30)) < 0.2), "corv_gold2")
    for k in range(32):
        t = (k + 0.5) * TAU / 32
        m.dot(35.2 * math.cos(t), 35.2 * math.sin(t), 7, "ad_yellow", 0.8)
    return m


def ride_roof():
    """The canopy, striped, on a mirrored drum."""
    m = Fine(84, 84, 66)
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((r < 9) & (Z < 44), "ad_navy")
    m.fill((r < 9) & (Z < 44) & (np.floor(a / TAU * 12) % 2 == 0), "ad_silver")
    m.fill((r < 10) & np.isin(np.floor(Z), (0, 1, 20, 21, 42, 43)), "corv_gold2")
    top = 58 - 14 * (np.clip(r, 0, 36) / 36.0) ** 0.8
    st = np.floor(a / TAU * 16) % 2 == 0
    m.fill((r < 36) & (Z < top) & (Z > top - 2.6), "ad_cream")
    m.fill((r < 36) & (Z < top) & (Z > top - 2.6) & st, "ad_red")
    scal = 41 + 2.2 * np.abs(np.sin(a * 8))
    m.fill((r < 36.4) & (r > 34.6) & (Z >= scal) & (Z < 46), "ad_red")
    m.fill((r < 36.4) & (r > 34.6) & (Z >= scal) & (Z < 46) & st, "ad_cream")
    m.fill((r < 37) & (r > 34.6) & (Z >= 45) & (Z < 47), "corv_gold2")
    m.fill((r < 37.4) & (r > 35.6) & (Z >= 45) & (Z < 47) & (np.floor(a / TAU * 40) % 2 == 0), "ad_yellow")
    m.ellipsoid((0, 0, 59), (3, 3, 3), "corv_gold")
    m.box(-0.6, -0.6, 60, 0.6, 0.6, 64, "corv_gold2")
    seam = np.abs((a / TAU * 16 + 0.5) % 1 - 0.5) * TAU / 16 * r
    m.fill((r < 36) & (r > 2) & (Z < top + 0.6) & (Z > top - 1) & (seam < 0.4), "corv_gold2")      # piping on the canvas
    m.fill((r < 36.8) & (r > 34.4) & (np.abs(Z - scal) < 0.45), "corv_gold2")
    m.fill((r < 9.4) & (r > 8.4) & (Z > 2) & (Z < 42) & (np.abs((a / TAU * 12 + 0.5) % 1 - 0.5) < 0.05), "corv_gold2")
    m.fill((r < 9.2) & (r > 8.4) & (np.floor(a / TAU * 12) % 2 != 0) & (Z % 21 > 9) & (Z % 21 < 14) & (np.abs((a / TAU * 12) % 1 - 0.5) < 0.2 - np.abs(Z % 21 - 11.5) * 0.06), "ad_yellow")
    for k in range(40):                                          # bulbs round the rim
        t = (k + 0.5) * TAU / 40
        m.dot(37.2 * math.cos(t), 37.2 * math.sin(t), 46, "ad_yellow", 0.8)
    return m


def _rider(k):
    """What you ride: a koi, a rocket, a grubby little hauler, a leaper. Nose to +x."""
    m = Fine(28, 16, 46, "ads")
    X, Y, Z = grid(m)
    m.box(-0.7, -0.7, 0, 0.7, 0.7, 44, "corv_gold2")
    if k == 0:
        m.ellipsoid((1, 0, 15), (8.5, 3.6, 4.6), "ad_cream")
        n = noise(m, 4, 5)
        m.fill((m.g > 0) & (n > 0.55) & (Z > 13) & (Z < 21) & (np.abs(X) > 1), "ad_orange")
        for s in (-1, 1):
            limb(m, (-6, 0, 15), (-12, 0, 15 + s * 6), 2.0, 0.9, "ad_orange")
            m.box(5, s * 3.0 - 0.6, 16, 6.4, s * 3.0 + 0.6, 17.4, "ad_black")
            limb(m, (1, s * 3, 13), (-3, s * 6, 11), 1.2, 0.6, "ad_orange")
    elif k == 1:
        limb(m, (-8, 0, 15), (5, 0, 15), 4.2, 4.2, "ad_white")
        limb(m, (5, 0, 15), (12, 0, 15), 4.0, 0.8, "ad_red")
        m.fill((np.abs(X - 1) < 2.2) & (Z > 17) & (Z < 20) & (np.abs(Y) < 3) & (m.g > 0), "ad_sky")
        for s in (-1, 1):
            limb(m, (-6, s * 3, 15), (-11, s * 7, 13), 1.6, 0.9, "ad_red")
        limb(m, (-6, 0, 18), (-11, 0, 23), 1.6, 0.9, "ad_red")
        limb(m, (-8, 0, 15), (-12, 0, 15), 2.4, 1.2, "ad_yellow")
    elif k == 2:
        m.box(-9, -4.5, 11, 3, 4.5, 19, "ad_teal")
        m.box(3, -4, 11, 10, 4, 17, "ad_yellow")
        m.box(8, -3, 13.5, 10.6, 3, 16.4, "ad_ice")
        for x in (-7, -1, 6):
            for s in (-1, 1):
                m.ellipsoid((x, s * 4.4, 10.5), (2.3, 1.3, 2.3), "ad_coal")
        m.fill((np.abs(Y) < 4.6) & (X > -9) & (X < 3) & (X % 4 < 0.5) & (Z > 17.6) & (Z < 19), "ad_cream")
    else:
        m.ellipsoid((-1, 0, 16), (7.5, 4, 4.4), "ad_violet")
        limb(m, (4, 0, 17), (9, 0, 22), 3.0, 2.8, "ad_violet")
        m.ellipsoid((10, 0, 22), (3.6, 2.8, 2.6), "ad_lilac")
        for s in (-1, 1):
            limb(m, (5, s * 2, 13), (10, s * 3, 9), 1.5, 1.0, "ad_plum")
            limb(m, (-5, s * 2.4, 14), (-10, s * 3.4, 8), 1.8, 1.0, "ad_plum")
            limb(m, (9, s * 1.6, 24), (5, s * 3, 29), 1.0, 0.6, "ad_pink")
            m.box(11, s * 2.4 - 0.6, 22, 12.4, s * 2.4 + 0.6, 23.4, "ad_yellow")
        limb(m, (-7, 0, 16), (-13, 0, 21), 1.8, 0.7, "ad_pink")
    m.box(-3, -2.6, 19, 2, 2.6, 20.4, "ad_maroon")
    m.fill((np.hypot(X, Y) < 1) & (Z > 22) & ((Z + np.arctan2(Y, X) * 3 / TAU) % 3 < 0.8), "ad_cream")      # a twist up the pole
    m.fill((np.abs(X + 0.5) < 2.6) & (np.abs(Y) < 2.7) & (Z >= 19) & (Z < 20.6) & (np.abs(np.abs(Y) - 2.4) < 0.3), "ad_yellow")
    if k == 0:
        m.fill((m.g == V.M["ad_cream"]) & (Z < 19) & (Z > 11) & (((X + Z * 0.5) % 2 < 0.5) & ((Z - X * 0.5) % 2 < 0.9)), "ad_silver")      # scales
        for s in (-1, 1):
            limb(m, (9, s * 1, 13.5), (11.5, s * 2.4, 11.6), 0.35, 0.25, "ad_orange")
    elif k == 1:
        for x in (-6, -2, 4):
            m.fill((np.abs(X - x) < 0.3) & (np.hypot(Y, Z - 15) > 3.6) & (np.hypot(Y, Z - 15) < 4.4), "ad_grey")
        for s in (-1, 1):
            m.cylinder((1, s * 4, 15), 1.3, 0.8, "y", "ad_sky")
    elif k == 2:
        for x in (-7, -1, 6):
            for s in (-1, 1):
                m.cylinder((x, s * 5.6, 10.5), 1.0, 0.6, "y", "ad_silver")
        for s in (-1, 1):
            m.box(9.8, s * 3 - 0.6, 11.6, 10.6, s * 3 + 0.6, 12.6, "ad_white")
        m.box(-6, -4.8, 13, 0, -4.4, 16, "ad_cream")
    else:
        for i in range(7):
            m.dot(-6 + i * 1.7, (-1) ** i * 1.5, 19.8 - abs(i - 3) * 0.35, "ad_pink", 0.7)
    return m


# ------------------------------------------------ Concord mothership: the flame


def flame_basin():
    """Dark polished stone with a gold line, water to the brim, and three
    lengths of scorched hull standing up out of it like petals."""
    m = Fine(100, 74, 54)
    X, Y, Z = grid(m)
    r, a = np.hypot(X / 47.0, Y / 34.0), np.arctan2(Y / 34.0, X / 47.0)
    m.fill((r < 1) & (Z < 3), "ad_navy")
    m.fill((r < 0.93) & (Z < 8), "ad_coal")
    m.fill((r < 0.93) & (r > 0.86) & (Z >= 7) & (Z < 9), "steel2")
    m.fill((r < 0.935) & (Z >= 4) & (Z < 5), "corv_gold2")
    m.fill((r < 0.86) & (Z >= 5), 0)
    m.fill((r < 0.86) & (Z >= 4) & (Z < 6), "liq_water")
    s = np.hypot(X, Y / 0.8)
    m.fill((s < 14) & (Z < 9), "ad_coal")
    m.fill((s < 14) & (s > 12) & (Z >= 8) & (Z < 10), "corv_gold2")
    m.fill((s < 9) & (Z >= 9) & (Z < 13), "steel2")
    for k, (ang, h) in enumerate(((math.pi / 2, 50), (math.pi / 2 + 1.75, 38), (math.pi / 2 - 1.75, 43))):
        dx, dy = math.cos(ang), math.sin(ang) * 0.85
        u, w = X * dx + Y * dy, -X * dy + Y * dx
        lean = 9 + 0.11 * (Z - 8) + 0.0016 * (Z - 8) ** 2
        wide = 8.5 * np.clip(1 - np.clip((Z - 8) / (h - 6.0), 0, None) ** 2.4, 0, 1)
        blade = (np.abs(u - lean) < 1.6) & (np.abs(w) < wide) & (Z >= 8) & (Z < h)
        m.fill(blade, "steel")
        m.fill(blade & (np.abs(w) > wide - 1.3), "ad_blue")
        m.fill(blade & ((Z % 9 < 0.5) | (np.abs(w) < 0.3)), "ad_grey")
        m.fill((np.abs(u - lean) < 2) & (np.abs(np.abs(w) - 1.6) < 0.4) & (np.abs(w) < wide - 1) & (Z % 9 > 1) & (Z % 3 < 0.7) & (Z >= 9) & (Z < h), "bare_metal")
        m.fill(blade & (noise(m, 4, 7 + k) > 0.62) & (Z > h * 0.55), "ad_coal")
    joints(m, (r < 1) & (r > 0.98) & (Z < 3), 47, 34, 32)
    joints(m, (r < 0.94) & (r > 0.86) & (Z >= 5) & (Z < 9), 43, 31, 32)
    m.fill((r < 0.985) & (r > 0.965) & (Z >= 2) & (Z < 3), "corv_gold2")
    for k in range(48):                                          # a stud for every ship on the roll
        t = k * TAU / 48
        m.dot(44.5 * math.cos(t), 32.2 * math.sin(t), 3, "corv_gold", 0.6)
    m.fill((s < 14.4) & (s > 12) & (Z >= 9.5) & (Z < 10) & (np.abs(np.sin(np.arctan2(Y, X) * 18)) < 0.3), "ad_coal")
    m.most = 40
    return m


def flame_boat():
    """One small light for one ship: a folded hull with a wick in it."""
    m = Fine(14, 10, 10, "ads")
    X, Y, Z = grid(m)
    m.fill((np.abs(Y) < 3.2 - 0.045 * X ** 2) & (np.abs(X) < 6) & (Z < 3 + np.abs(X) * 0.3), "ad_brown")
    m.fill((np.abs(Y) < 1.8 - 0.045 * X ** 2) & (np.abs(X) < 5) & (Z >= 2), 0)
    m.box(-0.8, -0.8, 2, 0.8, 0.8, 5, "ad_yellow")
    m.fill((m.g == V.M["ad_brown"]) & (np.abs(np.abs(Y) - 3 + 0.045 * X ** 2) < 0.5) & (Z > 2 + np.abs(X) * 0.3), "ad_cream")
    m.dot(0, 0, 5.4, "ad_cream", 0.5)
    return m


# ------------------------------------------- Concord war base: the garden gun


def cannon_gun():
    """The first gun the base had, too old to fire, too well liked to scrap."""
    m = Fine(92, 58, 84)
    X, Y, Z = grid(m)
    o = np.maximum(np.maximum(np.abs(X) / 44, np.abs(Y) / 27), (np.abs(X) / 44 + np.abs(Y) / 27) / 1.5)
    m.fill((o < 1) & (Z < 5), "ad_navy")
    m.fill((o < 1) & (o > 0.93) & (Z >= 4) & (Z < 6), "corv_gold2")
    m.fill((o < 0.93) & (o > 0.7) & (Z >= 4) & (Z < 6), "ad_bark")
    m.fill((o < 0.7) & (Z >= 4) & (Z < 5), "ad_coal")
    rnd = random.Random(8)
    for k in range(64):
        a = k * TAU / 64
        q = 0.81 / max(abs(math.cos(a)), abs(math.sin(a)), (abs(math.cos(a)) + abs(math.sin(a))) / 1.5)
        x, y = 44 * q * math.cos(a), 27 * q * math.sin(a)
        tuft(m, rnd, x, y, 5, rnd.uniform(3, 7), 4)
        if k % 3 == 0:
            bloom(m, x, y - 1, 5, rnd.randint(8, 11), rnd.choice(("ad_blue", "ad_yellow", "ad_coral")))
    A, B = np.array((-26.0, 2, 26)), np.array((28.0, -4, 66))    # the barrel, breech to muzzle
    d = (B - A) / np.linalg.norm(B - A)
    u = (X - A[0]) * d[0] + (Y - A[1]) * d[1] + (Z - A[2]) * d[2]
    L = float(np.linalg.norm(B - A))
    q = np.sqrt(np.clip((X - A[0]) ** 2 + (Y - A[1]) ** 2 + (Z - A[2]) ** 2 - u ** 2, 0, None))
    R = np.interp(u, [0, 14, 15, 30, 31, L - 7, L - 6, L], [11.5, 11, 9.6, 9, 8.2, 7.2, 9.4, 9.4])
    m.fill((q < R) & (u >= 0) & (u < L), "steel2")
    for c in (3, 15, 31, L - 6):
        m.fill((q < R + 1.0) & (np.abs(u - c) < 1.4) & (np.abs(u - c) > 0.3), "corv_gold2")
    m.fill((q < 6) & (u > L - 5) & (u < L + 1), "ad_bark")
    m.ellipsoid(tuple(A - d * 3), (6, 6, 6), "steel2")
    m.ellipsoid(tuple(A - d * 9), (3.4, 3.4, 3.4), "corv_gold2")
    for s in (-1, 1):                                            # cheeks and wheels
        limb(m, (-32, s * 13, 9), (4, s * 12, 40), 4.4, 3.4, "ad_bark")
        limb(m, (4, s * 12, 40), (14, s * 13, 10), 3.6, 3.4, "ad_bark")
        w = np.hypot(X - 2, Z - 19)
        side = np.abs(Y - s * 18) < 2.2
        m.fill(side & (w < 14) & (w > 11), "ad_coal")
        m.fill(side & (w < 11.4) & (w > 9.6), "ad_brown")
        m.fill(side & (w < 10) & (np.abs(np.sin(np.arctan2(Z - 19, X - 2) * 4)) * w < 1.2), "ad_brown")
        m.fill((np.abs(Y - s * 18.5) < 3) & (w < 3), "corv_gold2")
    tip = B + d * 1
    for k in range(9):                                           # what it fires now
        a = k * TAU / 9
        e = (tip[0] + 9 * math.cos(a) + 3, tip[1] + 7 * math.sin(a), tip[2] + 7 + 4 * math.sin(k * 2.0))
        e = (min(e[0], 43), e[1], min(e[2], 80))
        limb(m, tuple(tip), e, 0.9, 0.7, "ad_green")
        m.ellipsoid(e, (2.8, 2.8, 2.3), ("ad_coral", "ad_yellow", "ad_pink")[k % 3])
        m.ellipsoid((e[0], e[1] - 1, e[2] + 1.5), (1.0, 1.0, 1.0), "ad_cream")
    for k in range(5):
        t = 0.25 + k * 0.14
        p = A + (B - A) * t
        trail(m, rnd, p[0], p[1] - 9.5, p[2] - 1, p[2] - 9 - rnd.uniform(0, 8))
    v = np.arctan2(Z - A[2] - u * d[2], Y - A[1] - u * d[1])
    m.fill((q < R + 0.1) & (q > R - 1) & (u > 17) & (u < 28) & (np.abs(np.sin(v * 8)) < 0.12), "opt_iron2")      # flutes, plate joints
    m.fill((q < R + 0.1) & (q > R - 1) & (np.abs(u % 9 - 4) < 0.3) & (u > 32) & (u < L - 8), "opt_iron2")
    m.fill((q < 6.6) & (q > 5.6) & (u > L - 1) & (u < L + 0.6) & (np.abs(np.sin(v * 6)) < 0.3), "umbra_black")      # rifling
    for s in (-1, 1):
        for k in range(8):                                       # nails in the tyres, bolts in the cheeks
            t = k * TAU / 8 + 0.4
            m.dot(2 + 12.5 * math.cos(t), s * 20.2, 19 + 12.5 * math.sin(t), "bare_metal", 0.6)
        for t in (0.15, 0.4, 0.65, 0.9):
            m.dot(-32 + 36 * t, s * (13 + 3.8), 9 + 31 * t, "corv_gold", 0.8)
    m.box(-12, -26.8, 1, 12, -26, 3.6, "corv_gold2")             # its name plate
    m.box(-11, -27.2, 1.6, 11, -26.4, 3, "ad_coal")
    m.most = 40
    return m


def _bird(f):
    m = Fine(12, 8, 12, "ads")
    m.ellipsoid((0, 0, 4), (3.4, 2.4, 2.6), "ad_sky")
    m.ellipsoid((2.8, 0, 7 - f), (2.0, 1.8, 1.9), "ad_sky")
    m.box(4.4, -0.5, 6.4 - f, 6, 0.5, 7.4 - f, "ad_orange")
    m.ellipsoid((1.2, 0, 3.4), (2.2, 2.0, 1.8), "ad_cream")
    limb(m, (-3, 0, 4), (-5.4, 0, 5.4 + f), 1.0, 0.7, "ad_blue")
    m.box(3.0, -2.0, 7 - f, 3.8, -1.2, 7.8 - f, "ad_black")
    for s in (-1, 1):                                            # folded wings, and feet
        m.ellipsoid((-0.8, s * 2.1, 4.4), (2.8, 0.7, 1.6), "ad_blue")
        limb(m, (0.4, s * 0.8, 2), (0.6, s * 0.9, 0), 0.3, 0.3, "ad_orange")
    return m


# ---------------------------------------------- Vharr mothership: the anemone


def anemone_foot():
    m = _nest(86, 60, 34)
    _grown_foot(m, 41, 28, 6, 14)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y / 0.8)
    a = np.arctan2(Y, X)
    R = 19 - 0.25 * Z + 0.0125 * (Z - 6) ** 2 + 1.1 * np.sin(a * 11)
    m.fill((r < R) & (Z >= 4) & (Z < 26), "vn_flesh3")
    m.fill((r < R) & (Z >= 4) & (Z < 26) & (np.sin(a * 11) < -0.4), "vn_flesh")
    m.fill((r < R + 1) & (Z >= 24) & (Z < 27), "vn_ridge")
    m.fill((r < R - 6) & (Z >= 25), 0)
    m.fill((r < R - 6) & (Z >= 24) & (Z < 25), "vn_vat")
    for k in range(60):                                          # warts up its side, a fringe at the lip
        t, z = k * 2.4, 6 + (k * 7.3) % 17
        w = 19 - 0.25 * z + 0.0125 * (z - 6) ** 2 + 1.1 * math.sin(t * 11)
        m.dot(w * math.cos(t), 0.8 * w * math.sin(t), z, "vn_vat" if k % 4 == 0 else "vn_ridge", 0.8)
    m.fill((r < R + 1.2) & (r > R - 0.4) & (Z >= 24) & (Z < 27) & (np.sin(a * 44) > 0.5), "vn_flesh2")
    m.most = 40
    return m


def _anemone(f):
    """Its arms: three rings, leaning together the way weed leans in water."""
    m = _nest(96, 76, 64)
    w = f * TAU / 8
    for ring, (n, R, h, out) in enumerate(((15, 17, 34, 20), (11, 11, 45, 12), (6, 5, 53, 5))):
        for i in range(n):
            a = i * TAU / n + ring * 0.3
            p = (R * math.cos(a), R * 0.8 * math.sin(a), 1)
            for q in range(1, 11):
                t = q / 10.0
                sx = 6.5 * t ** 1.6 * math.sin(w - t * 2.4 + a * 0.5)
                sy = 3.0 * t ** 1.6 * math.cos(w - t * 2.0 + a)
                e = ((R + out * t ** 1.5) * math.cos(a) + sx, (R + out * t ** 1.5) * 0.8 * math.sin(a) + sy, 1 + h * (t - 0.16 * t ** 4))
                limb(m, p, e, 2.7 - 1.3 * t, 2.6 - 1.3 * t, "vn_flesh3" if t < 0.35 else "vn_vat" if t < 0.85 else "vn_vat2" if ring != 1 else "vn_yolk")
                p = e
            tip = "vn_vat2" if ring != 1 else "vn_yolk"
            m.ellipsoid(p, (2.0, 2.0, 1.8), tip)
            for u in range(5):                                   # small feelers round each tip
                b = u * TAU / 5 + i
                m.bar(p, (p[0] + 3 * math.cos(b), p[1] + 3 * math.sin(b), p[2] + 1.8), 0.6, tip, 0.35)
    m.most = 40
    return m


# ------------------------------------------------- Vharr war base: the drum


def drum_shell():
    """A kettle of shell on four claws, skin drawn tight over it with cord."""
    m = _nest(92, 66, 48)
    _grown_foot(m, 43, 30, 6, 21)
    X, Y, Z = grid(m)
    r = np.hypot(X / 29.0, Y / 24.0)
    a = np.arctan2(Y / 24.0, X / 29.0)
    bowl = r < np.sqrt(np.clip(1 - ((38 - Z) / 31.0) ** 2, 0, 1))
    m.fill(bowl & (Z >= 9) & (Z < 38), "vn_shell2")
    m.fill(bowl & (Z >= 9) & (Z < 38) & (np.abs(np.sin(a * 7 + Z * 0.1)) < 0.25), "vn_edge")
    m.fill((r < 1.04) & (Z >= 33) & (Z < 37), "vn_bone2")
    m.fill((r < 1.06) & (r > 0.94) & (Z >= 14) & (Z < 34) & (np.abs(np.sin(a * 9 + (Z - 24) * 0.12)) < 0.13), "vn_tendon2")
    m.fill((r < 1.0) & (Z >= 37) & (Z < 39), "vn_tendon")
    m.fill((r < 1.0) & (r > 0.93) & (Z >= 38) & (Z < 40), "vn_bone")
    m.fill((r < 0.62) & (r > 0.55) & (Z >= 38) & (Z < 39), "vn_heart2")
    m.fill((r < 0.55) & (np.abs(np.sin(a * 3)) < 0.22) & (r > 0.2) & (Z >= 38) & (Z < 39), "vn_heart")
    m.fill((r < 0.2) & (Z >= 38) & (Z < 39), "vn_heart")
    for k in range(4):
        b = TAU * (k + 0.5) / 4
        x, y = math.cos(b), math.sin(b)
        limb(m, (22 * x, 18 * y, 24), (34 * x, 25 * y, 18), 4, 3.4, "vn_shell")
        limb(m, (34 * x, 25 * y, 18), (30 * x, 22 * y, 4), 3.4, 2, "vn_edge")
    m.fill((r < 1.045) & (r > 0.98) & (Z >= 33) & (Z < 37) & (np.abs(np.sin(a * 36)) < 0.25), "vn_edge")      # notches where the cord passes
    n = noise(m, 5, 9)
    m.fill((r < 0.92) & (r > 0.63) & (Z >= 38) & (Z < 39) & (np.abs(n - 0.5) < 0.015), "vn_tendon2")      # veins in the skin
    m.fill((r < 0.86) & (r > 0.845) & (Z >= 38) & (Z < 39), "vn_heart2")
    m.fill(bowl & (Z >= 9) & (Z < 33) & (m.g == V.M["vn_shell2"]) & ((Z + 2 * np.sin(a * 7)) % 4 < 0.5), "vn_shell")
    for k in range(18):
        t = k * TAU / 18
        limb(m, (28.5 * math.cos(t), 23.6 * math.sin(t), 38.5), (30.4 * math.cos(t), 25.2 * math.sin(t), 40.4), 0.9, 0.4, "vn_bone")
    m.most = 40
    return m


def _drum_arm(f):
    """A grown arm with a knob of bone, 0 raised to 3 on the skin. Root at -x."""
    m = _nest(56, 14, 70)
    e = ((8, 60), (12, 54), (17, 44), (19, 36))[f]
    j = ((-8, 54), (-6, 52), (-3, 50), (-1, 48))[f]
    limb(m, (-9, 0, 0), (-11, 0, 26), 4.4, 3.6, "vn_flesh")
    limb(m, (-11, 0, 26), (j[0], 0, j[1]), 3.8, 3, "vn_flesh3")
    limb(m, (j[0], 0, j[1]), (e[0], 0, e[1]), 2.8, 2, "vn_ridge")
    m.ellipsoid((j[0], 0, j[1]), (3.8, 3.6, 3.8), "vn_shell2")
    m.ellipsoid((-11, 0, 26), (4.4, 4.4, 4.6), "vn_shell2")
    m.ellipsoid((e[0], 0, e[1]), (5.4, 4.8, 5.0), "vn_bone")
    for t in range(1, 9):                                        # rings of growth, a sinew down the back
        z = t * 2.8
        m.cylinder((-9 - t * 0.2, 0, z), 4.5 - t * 0.08, 0.6, "z", "vn_ridge")
    limb(m, (-13, 0, 2), (-14, 0, 26), 0.7, 0.7, "vn_tendon")
    limb(m, (-14, 0, 28), (j[0] - 2.4, 0, j[1]), 0.7, 0.6, "vn_tendon")
    for t in range(6):                                           # knuckles on the knob
        b = t * TAU / 6
        m.dot(e[0] + 4.6 * math.cos(b), 4.2 * math.sin(b), e[1] + 1.4, "vn_bone2", 1.2)
    return m


# ---------------------------------------- Rustbanner mothership: the prow


def prow_hull():
    """The front third of a Concord cruiser, stood on its broken end, nose up,
    harpoons still in it."""
    m = Fine(84, 58, 110)
    X, Y, Z = grid(m)
    rnd = random.Random(12)
    n = noise(m, 6, 3)
    r = np.hypot(X / 40.0, Y / 27.0)
    m.fill((r < 1) & (Z < 4), "rust")
    m.fill((r < 0.93) & (Z >= 3) & (Z < 4), "opt_iron2")
    m.fill((r < 0.86 - Z * 0.022 + 0.12 * n) & (Z >= 3) & (Z < 15), "ad_coal")               # slag it was set in
    m.fill((r < 0.86 - Z * 0.022 + 0.12 * n) & (Z >= 3) & (Z < 15) & (n > 0.62), "rust")
    cx = 0.10 * (Z - 6)                                          # it leans a little
    t = np.clip((Z - 6) / 92.0, 0, 1)
    wx, wy = 19 * (1 - t ** 2.2) + 0.8, 13 * (1 - t ** 2.0) + 0.8
    q = np.maximum(np.abs(X - cx) / wx, np.maximum(np.abs(Y) / wy, (np.abs(X - cx) / wx + np.abs(Y) / wy) / 1.45))
    hull = (q < 1) & (Z >= 6) & (Z < 99)
    m.fill(hull, "ad_silver")
    m.fill(hull & (Z % 15 < 0.5), "ad_grey")
    m.fill(hull & (np.abs(X - cx) < 2.6) & (Y < 0), "ad_blue")
    m.fill(hull & (Z > 82), "ad_blue")
    m.fill(hull & (np.abs(X - cx) > 5) & (np.abs(X - cx) < 9) & (Y < 0) & (Z > 52) & (Z < 60), "ad_sky")
    far = np.where(np.abs(X - cx) / wx > np.abs(Y) / wy, Y, X - cx)
    m.fill(hull & (np.abs((far + 3.5 * (np.floor(Z / 15) % 2)) % 7 - 3) < 0.3) & (Z < 82), "ad_grey")      # plate joints and rivets
    m.fill(hull & (Z % 15 > 1.2) & (Z % 15 < 1.9) & (far % 1.75 < 0.6) & (Z < 82), "ad_grey")
    m.fill(hull & (np.abs(X - cx) > 2.6) & (np.abs(X - cx) < 3.2) & (Y < 0), "ad_navy")
    m.fill(hull & (Z > 81) & (Z < 82), "ad_white")
    m.fill(hull & (n > 0.655), "ad_rust")
    m.fill(hull & (n > 0.67), "ad_coal")
    f = noise(m, 1.6, 21)
    m.fill(hull & (n > 0.6) & (f > 0.62), "ad_rust")
    m.fill(hull & (Z < 26 + 9 * n) & (n > 0.5), "ad_coal")
    for s in (-1, 1):                                            # stubs of its fins
        w = 13 * (1 - (Z - 18) / 24.0) + 1.2 * (noise(m, 3, 8) - 0.5)
        out = (X - cx) * s - 17
        fin = (out >= 0) & (out < w) & (np.abs(Y) < 1.6) & (Z >= 18) & (Z < 40)
        m.fill(fin, "ad_grey")
        m.fill(fin & ((Z % 6 < 0.5) | (np.abs(out - 5) < 0.3)), "ad_coal")
        m.fill(fin & (out > w - 1), "ad_coal")
    for x, y, z, dx, dz in ((-30, -21, 62, 25, -14), (32, -20, 74, -24, -16), (26, -23, 38, -16, -4)):      # harpoons and their chain
        limb(m, (x, y, z), (x + dx, y + 15, z + dz), 1.5, 1.5, "opt_iron")
        m.ellipsoid((x, y, z), (2.4, 2.4, 2.4), "ad_orange")
        gx = 36 if x > 0 else -36
        for k in range(18):
            u = k / 17.0
            m.ellipsoid((x + (gx * 0.9 - x) * u, y + (-6 - y) * u, z + (6 - z) * u - 9 * math.sin(u * math.pi)), (1.8, 0.6, 1.2) if k % 2 else (0.7, 1.2, 1.9), "steel")
    limb(m, (6, 9, 60), (16, 9, 106), 1.6, 1.3, "ad_brown")                 # the clan's own mast, lashed on
    for z in (66, 76, 86):                                       # rope round the mast and the hull
        x = 6 + (z - 60) * 10 / 46.0
        m.cylinder((x, 9, z), 2.0, 1.6, "z", "ad_cream")
    m.most = 40
    return m


def _prow_flag(f):
    m = Fine(46, 14, 30)
    X, Y, Z = grid(m)
    u = (X + 21) / 42.0
    y0 = 4.0 * u * np.sin(u * 7 - f * TAU / 4)
    cut = np.where(X > 12, np.abs(Z - 14) > (X - 12) * 0.9, True)
    fl = (np.abs(Y - y0) < 0.9) & (X > -21) & (X < 21) & (Z >= 3) & (Z < 25) & cut
    m.fill(fl, "ad_red")
    m.fill(fl & ((Z < 6) | (Z >= 22)), "ad_coal")
    q = np.hypot(X + 5, Z - 14)
    m.fill(fl & (q < 7) & (q > 4.4), "ad_yellow")
    m.fill(fl & (np.abs(X + 5) < 1.2) & (np.abs(Z - 14) < 6), "ad_yellow")
    m.fill(fl & (np.abs(Z - 6.5) < 0.3) | fl & (np.abs(Z - 21.5) < 0.3), "ad_yellow")      # stitched hems, a patch, frayed ends
    m.fill(fl & (np.abs(X - 7) < 2.4) & (np.abs(Z - 17) < 2.2), "ad_maroon")
    m.fill(fl & (X > 18) & (np.floor(Z * 2) % 3 == 0), 0)
    for z in (4.5, 14, 23.5):
        m.dot(-20.5, 0, z, "ad_silver", 0.9)
    return m


# ----------------------------------------- Rustbanner war base: the organ

PIPES = ((-36, 50), (-28, 62), (-20, 72), (-11, 82), (0, 90), (11, 82), (20, 72), (28, 62), (36, 50))


def organ_case():
    """Nine exhausts off nine engines, tuned with a hammer, on a boiler with a
    bench of levers in front."""
    m = Fine(96, 58, 96)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < 46) & (np.abs(Y) < 27) & (Z < 4) & (np.abs(X) + np.abs(Y) < 64), "opt_iron")
    m.fill((np.abs(X) < 44) & (np.abs(Y) < 25) & (Z >= 3) & (Z < 4) & (np.abs(X) + np.abs(Y) < 61) & ((X % 6 < 0.5) | (Y % 6 < 0.5)), "umbra_black")
    for i, (x, h) in enumerate(PIPES):
        R = 3.4 + (h - 50) * 0.035
        q = np.hypot(X - x, Y - 8)
        c = ("ad_rust", "steel", "steel2")[i % 3]
        m.fill((q < R) & (Z >= 22) & (Z < h), c)
        m.fill((q < R - 1.4) & (Z >= h - 5), 0)
        m.fill((q < R + 0.9) & np.isin(np.floor(Z), (28, 29, h - 2, h - 1)) & (q > R - 1.4), "corv_gold2")
        m.fill((q < R + 0.2) & (Y < 8) & (np.abs(X - x) < 2) & (Z >= 32) & (Z < 37), "umbra_black")      # its mouth
        m.fill((q < R) & (Z >= h - 14) & (Z < h - 2) & (noise(m, 4, i) > 0.55), "ad_coal")
    b = np.hypot((Y - 8) / 12.0, (Z - 15) / 11.0)               # the boiler
    m.fill((b < 1) & (np.abs(X) < 42), "ad_maroon")
    m.fill((b < 1.05) & (np.abs(X) < 42) & (np.floor(X + 42) % 14 < 2), "corv_gold2")
    m.fill((b < 1.02) & (np.abs(X) >= 40) & (np.abs(X) < 43), "steel2")
    m.box(-17, -14, 4, 17, -2, 18, "ad_brown")                   # the desk
    m.box(-18, -15, 17, 18, -3, 19, "ad_bark")
    for k in range(15):
        m.box(-15 + k * 2.1, -14.6, 19, -14 + k * 2.1, -9, 20.4, "ad_cream" if k % 2 == 0 else "ad_coal")
    for k in range(6):
        limb(m, (-13 + k * 5.2, -6, 19), (-13 + k * 5.2, -5, 25), 0.8, 0.8, "steel")
        m.ellipsoid((-13 + k * 5.2, -5, 26), (1.6, 1.6, 1.6), ("ad_red", "ad_yellow", "ad_teal")[k % 3])
    m.box(-9, -24, 4, 9, -18, 11, "ad_brown")                    # a stool for whoever feels like it
    m.box(-9.6, -24.6, 11, 9.6, -17.6, 13, "ad_maroon")
    for x in (-32, 0, 32):
        g = np.hypot(X - x, Z - 15) if x else np.full(X.shape, 99.0)
        m.fill((g < 4.4) & (Y < -2) & (Y > -5), "corv_gold2")
        m.fill((g < 3.4) & (Y < -3.4) & (Y > -5.4), "ad_cream")
        m.fill((g < 3) & (np.abs(X - x - (Z - 15)) < 0.8) & (Z >= 15) & (Y < -4) & (Y > -5.8), "ad_red")
    for i, (x, h) in enumerate(PIPES):                           # a welded seam up each pipe, a clamp on the way
        R = 3.4 + (h - 50) * 0.035
        m.fill((np.abs(X - x - R * 0.6) < 0.35) & (Y < 8) & (np.hypot(X - x, Y - 8) < R + 0.4) & (np.hypot(X - x, Y - 8) > R - 1) & (Z >= 38) & (Z < h - 3) & (Z % 1.5 < 1), "opt_iron2")
        for z in (44, h - 9):
            m.cylinder((x, 8, z), R + 0.5, 1, "z", "opt_iron2")
            m.dot(x, 8 - R - 0.6, z, "bare_metal", 0.8)
    for x in range(-41, 42, 14):                                 # rivets along the boiler's hoops
        for t in range(9):
            m.dot(x, 8 - 12.7 * math.sin(math.pi * t / 8), 15 - 11.6 * math.cos(math.pi * t / 8), "corv_gold", 0.7)
    m.fill((np.abs(X) < 17) & (Y < -13) & (Y > -14.6) & (Z >= 4) & (Z < 17) & (X % 5.6 < 0.5), "ad_bark")      # planks of the desk
    for s in (-1, 1):
        m.box(s * 8 - 2.4, -14.8, 7, s * 8 + 2.4, -14, 13, "corv_gold2")      # grilles
        for z in range(5):
            m.box(s * 8 - 2, -15, 7.6 + z, s * 8 + 2, -14.2, 8.1 + z, "umbra_black")
        for y in (-23, -19):
            m.dot(s * 8.4, y, 13.2, "corv_gold", 0.6)
    m.most = 40
    return m


MODELS = {"vx_wo_" + f.__name__: f for f in (
    lamptree_mast, still_pot, dragon_body, ride_floor, ride_roof, flame_basin, flame_boat, cannon_gun,
    anemone_foot, drum_shell, prow_hull, organ_case)}
HOT = ("fire_deep", "fire_orange", "fire_yellow")
for _n, _c, _f in (("lamptree_lamp", 6, _lamp), ("still_brew", 4, _brew), ("ride", 4, _rider), ("cannon_bird", 2, _bird),
                   ("anemone", 8, _anemone), ("drum_arm", 4, _drum_arm), ("prow_flag", 4, _prow_flag),
                   ("dragon_fire", 4, lambda f: _flame(14, 20, f, HOT, 2)), ("flame_fire", 4, lambda f: _flame(20, 34, f, HOT)),
                   ("organ_puff", 3, lambda f: _flame(12, (18, 12, 7)[f], f, ("ad_teal", "ad_sky", "ad_ice"), 2))):
    for _k in range(_c):
        MODELS["vx_wo_%s_%d" % (_n, _k)] = lambda f=_f, k=_k: f(k)
