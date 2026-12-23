"""The Hillback, in loose parts the game poses itself (godot/src/art/limbs.gd,
strung together by godot/src/planets/giants/hill_body.gd).

A long-legged beast with a piece of the plain growing on its back. Asleep it
is a hill. One half of the shell is modelled, in three lapping lengths, and
mirrored for the other side: the two halves part along the spine when it is
angry. Coordinates are the body's own, in world voxels: +x its front, z up.

    shell_f/m/r[_x]  the left half of the shell: front, middle, rear (_x: torn)
    core             what is under it: skin, sap and a line of bone
    chest, rump      the body between the legs
    thigh, shin[_x], foot      a leg. The kneecap is on the shin (_x: gone)
    neck, tail, tuft           lengths of neck and tail, and the tail's end
    head[_s], mask[_x], horn[_x], jaw    _s: eyes shut
    fin_0..1         the bone blades along the spine
    boulder_0..1     stones grown into its back; it throws them
    crag_0..1[_c|_r] standing rocks out on the plain (_c cracked, _r rubble)
    turf_0..3, chip_0..2   what comes off it
    bank_0..2        the turf round it while it sleeps
    bed, print, scar, wreck, post, sap    the marks it leaves, and the hunt's own

Style (Angus: the Stiltwalker and the Storm ray are the bar): dark hide in few
tones, long lines that run on from part to part, slim limbs, pale bone, and
one glow, its sap. The grass takes the country's own colours.

    python3 art/voxel/pipeline/giant_hill.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_worm import tube

HIDE, HIDE2, RIM, SKIN, SAP, SAP2 = "hb_hide", "hb_hide2", "hb_rim", "hb_skin", "hb_sap", "hb_sap2"
BONE, GUM = "st_tooth", "gb_gum"
G1, G2, G3, TIP = "ter_grass1", "ter_grass2", "ter_grass3", "ter_tip"

# the shell, in the body's own coordinates
LX, WY, RIM_Z, TOP = 90.0, 63.0, 36.0, 54.0
PART_Z = 31.0                      # what height the shell's parts stand on
PART_Y = 33.0                      # ... and how far out their middle is
SECT = {"f": 59.0, "m": 0.0, "r": -59.0}
RIDGES = (0.42, 0.86, 1.24)        # long ridges down each side, either end to the other


def streaks(m, on, w, a=HIDE, b=HIDE2, c=RIM):
    w = np.broadcast_to(w, m.g.shape)
    m.fill(on, a)
    m.fill(on & (w > 0.35), b)
    m.fill(on & (w > 1.1), c)


def veins(m, on, seed, wide=1.0, scale=15):
    n = noise3(m.g.shape, scale, seed) + noise3(m.g.shape, scale * 0.4, seed + 1) * 0.3
    v = np.abs(n - 0.65)
    m.fill(on & (v < 0.05 * wide), SAP2)
    m.fill(on & (v < 0.022 * wide), SAP)


def turf(m, on, seed):
    n = noise3(m.g.shape, 11, seed) + (noise3(m.g.shape, 2.2, seed + 1) - 0.5) * 0.35
    m.fill(on, G1)
    m.fill(on & (n > 0.56), G2)
    m.fill(on & (n < 0.36), G3)
    r = np.random.default_rng(seed).random(m.g.shape)
    m.fill(on & (r > 0.93), TIP)


# ------------------------------------------------------------------ the shell


def shell(sec, torn=False):
    m = V.Model(62, 67, 62)
    X, Y, Z = m._grid()
    x, y, z = X + SECT[sec], Y + PART_Y, Z + PART_Z
    up = np.maximum(z - RIM_Z, 0)
    # highest over the shoulders, running out long and low behind
    high = TOP * (1.0 - 0.30 * np.clip((24 - x) / 114.0, 0, 1) ** 1.5 - 0.16 * np.clip((x - 24) / 66.0, 0, 1) ** 2)
    wide = WY * (1.0 - 0.14 * np.clip((10 - x) / 100.0, 0, 1) ** 1.6)
    q = (np.abs(x / LX) ** 2.7 + np.abs(y / wide) ** 2.25 + (up / high) ** 2.15) ** (1 / 2.25)
    B = np.arctan2(np.maximum(y, 0) / WY, up / TOP)                       # 0 on the spine, 1.57 at the rim
    lines = np.zeros(np.broadcast(x, y, z).shape)
    for r in RIDGES:                                                     # they lean towards the spine at both ends
        c = r * (1.0 - 0.2 * np.clip((np.abs(x) - 30) / 60, 0, 1))
        lines = lines + np.exp(-((B - c) / 0.05) ** 2)
    # each length of shell lifts at its rear, over the next
    f0 = {"f": 29.0, "m": -30.0, "r": -92.0}[sec]
    edge = f0 + 5.0 * np.cos(B * 7.3) * (B > 0.2)                        # the edge runs to a point on each ridge
    lift = np.clip((f0 + 26 - x) / 26, 0, 1) ** 2 * (0.075 if sec != "r" else 0.0)
    out = 1.0 + lift + 0.03 * lines
    on = (q < out) & (q > 0.875) & (z > RIM_Z - 3.5) & (y > 0) & (x > edge)
    if sec != "f":                                                       # tucked in under the one before
        tuck = f0 + (63.0 if sec == "m" else 66.0)
        on &= x < tuck
    rng = np.random.default_rng(11)
    n = noise3(m.g.shape, 26, 5 + ord(sec)) + (noise3(m.g.shape, 7, 9) - 0.5) * 0.4
    # the flank: hide in long slanting laps, a pale edge to each
    slant = (x + 16 * np.sin(B * 1.6) + 200) / 14.5
    lap = slant - np.floor(slant)
    on2 = on & ~((B > 0.9) & (q > out - 0.028 * lap))
    streaks(m, on2, np.sin(B * 21) + (n - 0.5) * 2.2)
    flank = on2 & (B > 0.95)
    m.fill(flank & (lap < 0.10) & (q > out - 0.05), HIDE2)
    m.fill(flank & (lap < 0.10 * np.clip((B - 1.16) / 0.25, 0, 1)) & (q > out - 0.05), BONE)
    m.fill(flank & (lap >= 0.10) & (lap < 0.2) & (q > out - 0.05), RIM)
    m.fill(on2 & (lines > 0.55), HIDE2)
    # and one of bone that runs the whole length of it, from the neck to the tail
    mid = np.abs(B - RIDGES[1] * (1.0 - 0.2 * np.clip((np.abs(x) - 30) / 60, 0, 1)))
    m.fill(on2 & (mid < 0.036) & (q > out - 0.05), BONE)
    m.fill(on2 & (mid >= 0.036) & (mid < 0.06) & (q > out - 0.05), RIM)
    # one long pale line all round the rim
    scal = RIM_Z - 3.2 + 1.6 * np.abs(np.sin((x + 3) / 7.2))
    m.fill(on2 & (z < scal), 0)
    m.fill((m.g > 0) & (z < RIM_Z + 1.6) & (q > 0.93), BONE)
    m.fill((m.g > 0) & (z >= RIM_Z + 1.6) & (z < RIM_Z + 3.0), RIM)
    lip = on2 & (x < edge + 2.6) & (q > out - 0.05)
    if sec != "r":
        m.fill(lip & (B > 0.16), BONE)
        m.fill(on2 & (x >= edge + 2.6) & (x < edge + 4.6) & (B > 0.16), RIM)
    # turf over the top of it, its edge hanging in long blades
    hang = rng.random(m.g.shape[0]) ** 2.4 * 0.42 + 0.2 * np.sin(np.arange(m.g.shape[0]) * 0.17) + 0.12 * np.sin(np.arange(m.g.shape[0]) * 0.071 + 1)
    line = 0.62 + 0.14 * (n - 0.6) + hang[:, None, None] - 0.18 * np.clip((np.abs(x) - 58) / 30, 0, 1)
    thick = 0.020 + 0.026 * noise3(m.g.shape, 9, 31) + 0.014 * (rng.random(m.g.shape[:2])[:, :, None] > 0.6)
    n2 = noise3(m.g.shape, (30), 37)
    bare = ((mid < 0.10) & (n2 > 0.3)) | ((lines > 0.3) & (B > 0.3) & (n2 > 0.46)) | (n2 + 0.25 * np.sin(B * 9 + x * 0.05) > 0.80)
    # it stops short of the lip: the pale edge shows, one long curve over the back
    keep = x > edge + (6.0 if sec != "r" else 0.0)
    grown = (q >= out - 0.012) & (q < out + thick * np.clip((line - B) * 6 + 0.25, 0, 1)) & (B < line) & (y > 0) & (z > RIM_Z + 2) & ~bare & keep
    if sec != "f":
        grown &= x < tuck - 6
    turf(m, grown, 41)
    if torn:                                                             # broken open: jagged plate round raw skin
        h = (x - SECT[sec]) / 25.0
        d = np.sqrt(h ** 2 + ((B - 0.74) / 0.52) ** 2) + (noise3(m.g.shape, 8, 21) - 0.5) * 0.75
        gone = d < 0.86
        m.fill(gone & (q > 0.93), 0)
        raw = gone & (m.g > 0)
        m.fill(raw, SKIN)
        m.fill(raw & (noise3(m.g.shape, 6, 24) > 0.62), GUM)
        veins(m, raw, 25, 1.5)
        rim = (d >= 0.86) & (d < 0.98) & (m.g > 0) & (q > 0.93)
        m.fill(rim, HIDE2)
        m.fill(rim & (q > out - 0.03) & (q < out + 0.01), BONE)
    return m


def core(_=None):
    """The back under the shell: skin in folds, sap shining in it, a chain of
    bone down the middle. Middle line at z = 20."""
    m = V.Model(62, 62, 36)
    X, Y, Z = m._grid()
    r = np.sqrt((Y / 28.0) ** 2 + ((Z - 4) / 24.0) ** 2) + 0.012 * np.sin(X * 1.1)
    on = np.broadcast_to((r < 1) & (np.abs(X) < 30), m.g.shape)
    m.fill(on, SKIN)
    m.fill(on & (noise3(m.g.shape, 9, 3) > 0.6), GUM)
    veins(m, on, 7, 1.9)
    for x in range(-24, 30, 12):
        m.bar((x + 4, 0, 26.5), (x - 4, 0, 29), 3.4, BONE, r2=2.2)
        for s in (-1, 1):
            tube(m, [(x, 0, 27), (x - 3, s * 12, 26), (x - 6, s * 22, 18)], [2.2, 1.6, 0.7], BONE, n=9)
    return m


# ------------------------------------------------------------------- the body


def barrel(front):
    """Half of the body, x from -44 to 44 in its own box; foot at z = 0."""
    m = V.Model(89, 92, 43)
    X, Y, Z = m._grid()
    x = X if front else -X                                               # grows to the end that shows
    t = np.clip((x + 44) / 88, 0, 1)
    ry = (42 - 15 * t ** 2.4) if front else (41 - 20 * t ** 1.8)
    rz = 24.5 - (6 if front else 9) * t ** 2
    zc = 25 + (4 if front else 6) * t ** 2
    B = np.arctan2(np.abs(Y), Z - zc)
    q = np.sqrt((Y / ry) ** 2 + ((Z - zc) / rz) ** 2)
    ribs = 0.045 * np.exp(-((np.sin((X * 0.9 + 14 * B) * 0.23)) / 0.22) ** 2) * (B > 0.9)
    end = np.sqrt(np.maximum(1 - np.clip((x - 24) / 20, 0, 1) ** 2, 0))
    on = (q < (1 + ribs) * end) & (x > -44) & (x < 44)
    n = noise3(m.g.shape, 12, 51)
    streaks(m, on, np.sin(B * 15) + (n - 0.5) * 2)
    m.fill(on & (ribs > 0.03) & (q > 0.97 * end), HIDE2)
    belly = on & (B > 2.45)
    m.fill(belly, SKIN)
    m.fill(belly & (np.sin(X * 0.8) > 0.6), HIDE2)
    if front:                                                            # a breastbone, and pale ribs sweeping back from it
        for s in (-1, 1):
            for k in range(3):
                x0 = 34 - k * 15
                tube(m, [(x0 + 2, s * 7, 6 + k * 0.5), (x0 - 6, s * (24 + 4 * k), 11), (x0 - 16, s * (33 + 3.5 * k), 27)], [2.2, 2.6, 0.9], BONE, n=18)
    return m


def leg(m, L, prof, seed, ax=None):
    """A limb along x from 0 to L about z = ax: prof(t) -> (half width, half height)."""
    X, Y, Z = m._grid()
    x = X + m.sx / 4.0 - 7.0
    t = np.clip(x / L, 0, 1)
    w, h = prof(t)
    a = np.arctan2(Y, Z - ax)
    q = np.sqrt((Y / w) ** 2 + ((Z - ax) / h) ** 2 + (np.clip(-x, 0, 99) / 6.0) ** 2 + (np.clip(x - L, 0, 99) / 5.0) ** 2)
    q = q - 0.05 * np.maximum(np.cos(a * 5 + 1.3 * np.sin(t * 5)), 0) ** 3
    on = q < 1
    n = noise3(m.g.shape, 10, seed)
    streaks(m, on, np.sin(a * 6 + 2.2 * np.sin(t * 4)) + (n - 0.5) * 1.9)
    return x, a, q, on, t


TH, SH = 48.0, 50.0                # thigh and shin, joint to joint


def thigh(_=None):
    m = V.Model(62, 34, 38)
    ax = 18.0
    x, a, q, on, t = leg(m, TH, lambda t: (13.5 - 6.0 * t ** 1.2 + 1.5 * np.sin(t * math.pi), 15.5 - 7.0 * t ** 1.1 + 2 * np.sin(t * math.pi)), 61, ax)
    # grass has crept down it from the shell
    n = noise3(m.g.shape, 6, 63)
    r = np.random.default_rng(6).random(m.g.shape[:2])[:, :, None]
    ring = (q >= 0.98) & (q < 1.0 + 0.14 * (1 - t) + 0.08 * r) & (np.abs(a) < 0.95 * (1 - 0.8 * t) + 0.5 * (n - 0.5))
    turf(m, ring & (t < 0.82), 64)
    for x0, w in ((38.0, 1.5),):                                          # a pale line round it above the knee
        m.fill(on & (np.abs(x - x0 - 3 * np.cos(a)) < w) & (q > 0.86), BONE)
        m.fill(on & (np.abs(x - x0 - 3 * np.cos(a) - 2.2) < 0.9) & (q > 0.86), RIM)
    return m


def shin(torn=False):
    m = V.Model(68, 30, 38)
    ax = 14.0
    x, a, q, on, t = leg(m, SH, lambda t: (8.6 - 3.0 * np.sin(np.clip(t * 1.25, 0, 1) * math.pi) + 0.4 * t, 9.2 - 3.0 * np.sin(np.clip(t * 1.2, 0, 1) * math.pi)), 71, ax)
    bx = m.sx / 4.0 - 7.0                                                 # where x = 0 stands in the box
    if not torn:                                                         # the kneecap: a shield of bone with a long spur swept up
        X, Y, Z = m._grid()
        d = np.sqrt(((x - 1) / 11.0) ** 2 + (Y / 9.5) ** 2 + ((Z - ax - 5) / 9.0) ** 2)
        cap = (d < 1) & (Z > ax - 2 + 0.35 * np.abs(Y))
        m.fill(cap, BONE)
        edge = np.broadcast_to(np.abs(Z - (ax - 2 + 0.35 * np.abs(Y))) < 1.2, m.g.shape) & cap
        m.fill(edge, RIM)
        tube(m, [(2 - bx, 0, ax + 11), (-3 - bx, 0, ax + 15), (-6.2 - bx, 0, ax + 21)], [4.2, 2.8, 0.6], BONE, n=14)
        tube(m, [(10 - bx, 0, ax + 9), (22 - bx, 0, ax + 6.5), (36 - bx, 0, ax + 5.4)], [3.2, 2.0, 0.7], BONE, n=16)        # runs on down the shin
    else:
        X, Y, Z = m._grid()
        d = np.sqrt(((x - 2) / 12.0) ** 2 + (Y / 10.5) ** 2 + ((Z - ax - 5) / 10.0) ** 2) + (noise3(m.g.shape, 6, 74) - 0.5) * 0.4
        raw = on & (d < 1.0)
        m.fill(raw & (d < 0.95) & (q > 0.8), SKIN)
        veins(m, raw & (q > 0.6), 75, 2.2, 9)
        for k, y in enumerate((-6, -1, 5)):
            m.bar((9 - bx, y, ax + 6), (13 + k * 2 - bx, y * 1.1, ax + 9), 2.0, BONE, r2=0.6)
    m.fill(on & (np.abs(x - 43 - 2.0 * np.cos(a * 4)) < 1.5) & (q > 0.8), BONE)
    m.fill(on & (np.abs(x - 45.6 - 2.0 * np.cos(a * 4)) < 1.0) & (q > 0.8), RIM)
    return m


def foot():
    """Spread like the foot of a tree: a pad and five long root claws."""
    m = V.Model(56, 48, 17)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 81)
    q = np.sqrt((X / 11.5) ** 2 + (Y / 11.0) ** 2) + np.clip(Z - 3, 0, 99) * 0.034
    on = (q < 1) & (Z < 14)
    a = np.arctan2(Y, X)
    streaks(m, on, np.sin(a * 9) + (n - 0.5) * 2)
    for ang, L in ((0.0, 25), (0.62, 23), (-0.62, 23), (1.5, 17), (-1.5, 17), (2.75, 14), (-2.75, 14)):
        v = np.array((math.cos(ang), math.sin(ang), 0))
        o = v * 5
        tube(m, [o + (0, 0, 9), o + v * L * 0.45 + (0, 0, 6.0), o + v * L * 0.75 + (0, 0, 3.0)], [5.4, 4.4, 3.4], HIDE, n=14)
        tube(m, [o + v * L * 0.5 + (0, 0, 9.0), o + v * L * 0.28 + (0, 0, 11.0)], [1.7, 1.0], HIDE2, n=6)
        if abs(ang) < 2:
            tube(m, [o + v * L * 0.66 + (0, 0, 4.6), o + v * L * 0.86 + (0, 0, 2.6), o + v * L * 1.0 + (0, 0, 0.9)], [3.4, 2.4, 0.7], BONE, n=9)
    m.fill(np.broadcast_to(Z < 0, m.g.shape), 0)
    return m


# ----------------------------------------------------------- neck, head, tail


def neck():
    """A length of neck, lapped by the next like the rings of the body; its
    middle line at z = 24. Grass hangs from it in a mane."""
    m = V.Model(40, 54, 56)
    X, Y, Z = m._grid()
    ax = 27.0
    a = np.arctan2(Y, Z - ax)
    B = np.abs(a)
    f = np.clip((14 - X) / 28, 0, 1)
    R = np.sqrt((Y / 0.94) ** 2 + (Z - ax) ** 2)
    top = 17.0 + 3.2 * f ** 1.4 + 0.8 * np.maximum(np.cos(a * 7), 0) ** 3
    rear = -13 - 3 * np.cos(a * 5) ** 2 * (B < 1.9)
    dome = np.sqrt(np.maximum(1 - np.clip((np.abs(X) - 7) / 12.0, 0, 1) ** 2, 0))        # both ends round, for the bends
    m.fill((np.abs(X) < 19) & (R < (15.8 + 0.5 * np.sin(X * 1.7)) * dome), HIDE2)
    m.fill((m.g > 0) & (np.sin(a * 11) > 0.3), HIDE)
    veins(m, (m.g > 0) & (R > 9), 85, 0.6, 24)
    on = (X < 15) & (X > rear) & (R < top) & (R > 12) & (B < 2.5)
    n = noise3(m.g.shape, 9, 83)
    streaks(m, on, np.sin(a * 12) + (n - 0.5) * 1.8)
    m.fill(on & (X < rear + 1.5) & (R > top - 2.4), BONE)
    m.fill(on & (X >= rear + 1.5) & (X < rear + 2.8), RIM)
    # the mane: thick on the crest, long wet-looking locks down either side
    r = np.random.default_rng(8)
    lock = r.random(m.g.shape[0]) ** 1.6
    fall = 0.45 + 0.85 * lock[:, None, None] + 0.18 * np.sin(X * 0.9)
    thick = 3.4 * np.clip((fall - B) * 2.0, 0, 1) * (0.55 + 0.6 * r.random(m.g.shape[:1])[:, None, None])
    mane = (R >= top - 0.6) & (R < top + thick) & (B < fall) & (X < 13) & (X > rear + 3.4)
    turf(m, mane, 87)
    return m


def tail():
    """A length of tail; the game makes each smaller than the last."""
    m = V.Model(44, 36, 40)
    X, Y, Z = m._grid()
    ax = 18.0
    a = np.arctan2(Y, Z - ax)
    B = np.abs(a)
    f = np.clip((16 - X) / 32, 0, 1)
    R = np.hypot(Y, Z - ax)
    top = 13.6 - 3.0 * f + 2.4 * np.clip((f - 0.55) / 0.45, 0, 1) ** 2 + 0.9 * np.maximum(np.cos(a * 6), 0) ** 4
    on = (np.abs(X) < 19) & (R < top * np.sqrt(np.maximum(1 - np.clip((X - 8) / 12.0, 0, 1) ** 2, 0)))
    n = noise3(m.g.shape, 9, 91)
    streaks(m, on, np.sin(a * 10) + (n - 0.5) * 1.8)
    m.fill(on & (X < -17) & (R > top - 2.6) & (B < 2.4), BONE)
    m.fill(on & (X >= -17) & (X < -15.4) & (R > top - 2.6) & (B < 2.4), RIM)
    m.fill(on & (B > 2.4), HIDE2)
    tube(m, [(-4, 0, ax + 10), (-9, 0, ax + 15), (-16, 0, ax + 19.5)], [3.4, 2.4, 0.5], BONE, n=12)
    return m


def tuft():
    """The end of the tail: a club of bone in a spray of long grass."""
    m = V.Model(74, 46, 46)
    ax = 22.0
    tube(m, [(33, 0, ax), (18, 0, ax), (6, 0, ax)], [8.2, 6.4, 7.0], HIDE)
    X, Y, Z = m._grid()
    R = np.hypot(Y, Z - ax)
    m.fill((m.g > 0) & (np.abs(X - 14) < 1.4) & (R > 4), BONE)
    r = np.random.default_rng(9)
    for i in range(70):                                                  # blades, long and falling
        a, L, w = r.uniform(0, math.tau), r.uniform(20, 42), r.uniform(0.25, 1.0)
        v = np.array((0, math.cos(a), math.sin(a)))
        o = np.array((10 - r.uniform(0, 6), 0, ax)) + v * 4
        mat = (G1, G2, G3, TIP)[r.choice(4, p=(0.36, 0.3, 0.22, 0.12))]
        tube(m, [o, o + v * 8 * w + (-L * 0.4, 0, 1), o + v * 14 * w + (-L, 0, -1)], [1.9, 1.5, 0.5], mat, n=9)
    for a in (0.6, 2.2, 3.9, 5.4):
        v = np.array((0, math.cos(a), math.sin(a)))
        tube(m, [np.array((8, 0, ax)) + v * 4, np.array((-2, 0, ax)) + v * 11, np.array((-13, 0, ax)) + v * 13], [3.4, 2.6, 0.5], BONE, n=10)
    return m


HX = 34.0                          # the skull's joint with the neck stands this far behind the middle of its box
HZ = 22.0                          # ... and this high


def head(shut=False):
    """A long wedge of a skull running down into a hooked beak."""
    m = V.Model(80, 46, 42)
    X, Y, Z = m._grid()
    x = X + HX                                                           # 0 at the neck, 70 at the tip
    z = Z - HZ
    t = np.clip(x / 68, 0, 1)
    w = np.interp(t, (0, 0.18, 0.38, 0.62, 0.85, 1), (14, 18.5, 16.5, 10.5, 7.0, 1.5))
    hi = np.interp(t, (0, 0.2, 0.45, 0.7, 0.88, 1), (13, 15, 11, 8.6, 7.4, 1.5))
    lo = np.interp(t, (0, 0.2, 0.45, 0.7, 1), (12, 9, 5.5, 4.0, 3.0))
    drop = np.interp(t, (0, 0.6, 0.85, 1), (0, -1.0, -3.0, -8.5))        # the beak hooks down
    zz = z - drop
    h = np.where(zz > 0, hi, lo)
    q = (np.abs(Y / w) ** 2.3 + np.abs(zz / h) ** 2.3) ** (1 / 2.3)
    on = (q < 1) & (x > -4) & (x < 68)
    n = noise3(m.g.shape, 9, 101)
    a = np.arctan2(Y, zz)
    streaks(m, on, np.sin(np.abs(a) * 9 + t * 3) + (n - 0.5) * 1.7)
    # a bridge of bone from the brow down to the beak, one long blade
    ridge = on & (np.abs(Y) < 1.8 + 5.2 * np.clip((x - 26) / 32, 0, 1) ** 1.3) & (zz > hi * 0.45)
    m.fill(ridge, BONE)
    m.fill(on & (x > 47 + 0.25 * np.abs(zz) + 2.0 * np.sin(np.abs(a) * 6)), BONE)
    m.fill(on & (x > 45 + 2.0 * np.sin(np.abs(a) * 6)) & (x < 47 + 2.0 * np.sin(np.abs(a) * 6)), RIM)
    for s in (-1, 1):
        # cheekbones: a line from the beak's corner back under the horn
        tube(m, [(48 - HX, s * 8.0, HZ - 3.5), (32 - HX, s * 14.0, HZ - 3.0), (15 - HX, s * 18.5, HZ + 0.5), (1 - HX, s * 17.0, HZ + 6)], [1.2, 2.2, 2.8, 1.6], BONE, n=26)
        # the eyes: two long slits, set deep
        for x0, y0, z0, L in ((27, 13.8, 5.2, 5.6), (17.5, 17.2, 5.8, 3.6)):
            dd = ((x - x0) / L) ** 2 + ((z - z0 - (x - x0) * 0.24) / 2.6) ** 2
            side = (np.sign(Y) == s) & (np.abs(Y) > y0 - 6)
            m.fill(on & side & (dd < 1.9), RIM)
            if not shut:
                m.fill(on & side & (dd < 0.86), SAP)
            else:
                m.fill(on & side & (np.abs(z - z0 - (x - x0) * 0.24) < 0.5) & (dd < 1.2), SAP2)
        m.dot(55 - HX, s * 5.6, HZ + 1.6, RIM, 1.6)                      # nostrils
    # the roof of the mouth
    m.fill(on & (zz < -lo * 0.55) & (np.abs(Y) < w * 0.78) & (x > 10) & (x < 60), 0)
    roof = on & (zz < -lo * 0.3) & (np.abs(Y) < w * 0.78) & (x > 8) & (x < 60) & (m.g > 0)
    m.fill(roof, GUM)
    m.fill(roof & (np.abs(Y) < 3.4) & (x < 30), SAP2)
    m.fill(roof & (np.abs(Y) < 1.6) & (x < 26), SAP)
    for i in range(9):                                                   # teeth down both sides
        x0 = 16 + i * 4.6
        y0 = float(np.interp(x0 / 68, (0.18, 0.38, 0.62, 0.85), (18.5, 16.5, 10.5, 7.0))) * 0.80
        for s in (-1, 1):
            k = 1.0 if i % 2 else 0.72
            m.bar((x0 - HX, s * y0, HZ - 3), (x0 + 1.2 - HX, s * y0 * 0.96, HZ - 3 - 6.5 * k), 1.9, BONE, r2=0.5)
    return m


JX = 28.0


def jaw():
    """The lower jaw. Its hinge is at x = -JX, z = 12; a beard of grass."""
    m = V.Model(64, 38, 30)
    X, Y, Z = m._grid()
    x = X + JX
    t = np.clip(x / 54, 0, 1)
    w = np.interp(t, (0, 0.15, 0.5, 0.85, 1), (13, 15, 10.5, 6.0, 1.2))
    top = 15.5 + 1.2 * t + 3.0 * np.clip((t - 0.86) / 0.14, 0, 1)
    low = np.interp(t, (0, 0.3, 0.8, 1), (7.5, 8.5, 11.0, 14.5))
    on = (np.abs(Y) < w) & (Z < top) & (Z > low + 4.5 * (np.abs(Y) / w) ** 2.4) & (x > -5) & (x < 54)
    n = noise3(m.g.shape, 8, 111)
    streaks(m, on, np.sin(Y * 0.9 + t * 3) + (n - 0.5) * 1.7)
    floor = on & (np.abs(Y) < w - 2.4) & (Z > top - 2.0) & (x < 48)
    m.fill(floor & (Z > top - 1.0), 0)
    m.fill(floor & (Z <= top - 1.0), GUM)
    m.fill(on & (x > 42), BONE)
    m.fill(on & (np.abs(Y) > w - 1.6) & (Z > top - 1.4), BONE)
    tube(m, [(-JX + 6, 0, 15), (-JX + 22, 0, 17.5), (-JX + 38, 0, 16.5)], [5.0, 4.6, 1.8], GUM, n=14)
    m.fill((m.g == V.M[GUM]) & (np.abs(Y) < 0.8) & (Z > 16), SAP2)
    for i in range(8):
        x0 = 9 + i * 4.6
        y0 = float(np.interp(x0 / 54, (0.15, 0.5, 0.85), (15, 10.5, 6.0))) - 1.4
        for s in (-1, 1):
            m.bar((x0 - JX, s * y0, 14), (x0 + 1.0 - JX, s * y0, 14 + 6.6 * (0.75 if i % 2 else 1)), 1.8, BONE, r2=0.5)
    r = np.random.default_rng(12)
    for i in range(46):
        x0 = r.uniform(2, 34)
        y0 = r.uniform(-1, 1) * float(np.interp(x0 / 54, (0, 0.15, 0.5, 0.85), (12, 14, 10, 6))) * 0.7
        L = r.uniform(4, 9.5) * (1 - 0.4 * abs(x0 - 16) / 18)
        m.bar((x0 - JX, y0, 11.5), (x0 - 2 - JX, y0, max(0.7, 10.5 - L)), 1.2, (G1, G2, G3, TIP)[r.choice(4, p=(0.36, 0.3, 0.22, 0.12))], r2=0.4)
    return m


def mask(state=0):
    """The brow: three long plates of bone and stone laid back over the skull
    like a crest, their edges running out to points. x = 0 at the neck joint."""
    m = V.Model(76, 66, 36)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 10, 121)
    B = np.abs(Y)
    for k, (x0, x1, w0, w1, z0, z1) in enumerate(((-34, 6, 14, 30, 13.5, 24), (-20, 18, 11, 23, 10.5, 18.5), (-6, 33, 4.0, 15.5, 7.0, 14.0))):
        t = np.clip((x1 - X) / (x1 - x0), 0, 1)                          # 0 at its front, 1 at the points behind
        w = w0 + (w1 - w0) * t ** 0.8
        z = z0 + (z1 - z0) * t ** 1.25 - 0.30 * np.maximum(B - 3, 0) ** 1.22 * (1 - 0.35 * t)
        for c in (0.0, 0.42, 0.84):                                      # ridges, fanning out from the front
            z = z + (1.6 if c else 2.2) * np.exp(-((B / np.maximum(w, 1) - c) / 0.10) ** 2)
        rear = x0 + 8.5 * (0.5 - 0.5 * np.cos(B / np.maximum(w, 1) * math.tau / 0.42)) + 7.0 * (B / np.maximum(w, 1)) ** 3
        on = (X < x1) & (X > rear) & (B < w) & (Z < z) & (Z > z - 3.2)
        streaks(m, on, np.sin(B / np.maximum(w, 1) * 17) + (n - 0.5) * 1.8)
        m.fill(on & ((X < rear + 1.7) | (B > w - 1.7)) & (Z > z - 2.4), BONE)
        m.fill(on & (X >= rear + 1.7) & (X < rear + 3.0) & (B < w - 1.7), RIM)
        m.fill(on & (B < 1.3 * (1 - t * 0.5)) & (Z > z - 1.3), BONE)
        if k == 0:                                                       # grass seeded on the last one
            g = (X < 0) & (X > rear + 5) & (B < w - 5) & (Z >= z - 0.4) & (Z < z + 1.1 + 2.0 * np.random.default_rng(5).random(m.g.shape[:2])[:, :, None] ** 2) & (n > 0.42)
            turf(m, g, 125)
    if state:                                                            # split: the front plate gone, cracks shining in the rest
        cut = -4 + 9 * noise3(m.g.shape, 7, 131) + 0.3 * B
        m.fill(X > cut, 0)
        end = (m.g > 0) & (X > cut - 1.8)
        m.fill(end, SKIN)
        v = np.abs(noise3(m.g.shape, 11, 133) - 0.5)
        m.fill((m.g > 0) & (v < 0.035), SAP2)
        m.fill((m.g > 0) & (v < 0.016), SAP)
    return m


def horn(stump=False):
    """One long horn: out, forward and up at the tip. Its root stands at the
    middle of the box's -y side, z = 12."""
    m = V.Model(76, 50, 32)
    y0 = -22.0
    pts = [(-22, y0, 13), (-27, y0 + 14, 14.5), (-20, y0 + 30, 13.5), (0, y0 + 40, 11), (20, y0 + 38, 12), (35, y0 + 28, 20)]
    rs = [8.6, 8.0, 6.6, 5.0, 3.2, 0.7]
    p = np.asarray(pts, float)
    t = np.linspace(0, len(p) - 1, 70)
    q = np.stack([np.interp(t, range(len(p)), p[:, k]) for k in range(3)], 1)
    for _ in range(26):
        q[1:-1] = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
    r = np.interp(t, range(len(p)), rs)
    last = 24 if stump else 69
    for i in range(last):
        u = i / 69
        ring = 0.55 * (0.5 + 0.5 * math.sin(i * 1.15)) * (1 - u)
        mat = HIDE2 if i < 9 else BONE
        if i >= 9 and math.sin(i * 1.15) < -0.72 and u < 0.62:
            mat = RIM
        m.bar(q[i], q[i + 1], r[i] + ring, mat, r2=r[i + 1] + ring)
    if stump:
        for k in range(5):
            v = np.array((math.cos(k * 1.3) * 3.6, 0, math.sin(k * 1.3) * 3.6))
            m.bar(q[last - 1] + v, q[last - 1] + v + (2.5, 5 + k % 3 * 2, 0), 1.7, BONE, r2=0.5)
        m.bar(q[last - 2], q[last] + (0.4, 1.0, 0), 4.0, SAP2)
        m.bar(q[last - 1], q[last] + (0.6, 1.8, 0), 2.6, SAP)
    return m


def fin(k):
    """A blade of bone standing out of the turf: broad at its foot, one long
    curve swept back to the point, a dark line following it."""
    m = V.Model(56, 14, 42)
    h = (36, 27)[k]
    X, Y, Z = m._grid()
    u = np.clip(Z / h, 0, 1)
    fore = 13 - 34 * u ** 1.9                                            # leading and trailing edge
    aft = -9 - 13.0 * u ** 1.1
    aft = np.minimum(aft + 7.0 * np.sin(u * math.pi) ** 1.5, fore)
    mid, half = (fore + aft) / 2, np.maximum((fore - aft) / 2, 0.01)
    e = np.abs(X - mid) / half
    on = (e < 1) & (np.abs(Y) < 0.6 + 2.6 * (1 - u) * np.sqrt(np.maximum(1 - e ** 2, 0))) & (Z < h) & (Z >= 0)
    m.fill(on, BONE)
    g = (X - aft) / np.maximum(fore - aft, 0.01)
    m.fill(on & (np.abs(g - 0.62) < 0.07) & (u < 0.8), RIM)
    m.fill(on & (np.abs(g - 0.30) < 0.05) & (u < 0.55), HIDE2)
    m.fill(on & np.broadcast_to(Z < 4 + 5 * g, on.shape), HIDE)
    r = np.random.default_rng(14 + k)
    for _ in range(26):
        x, y = r.uniform(-11, 16), r.uniform(-4.5, 4.5)
        m.bar((x, y, 0), (x - 1.5, y, r.uniform(3, 8)), 1.0, (G1, G2, G3, TIP)[r.integers(4)], r2=0.4)
    return m


# --------------------------------------------------------------------- stones


def rockface(m, on, seed):
    """Dark plain-stone, scored in long lines by old ice."""
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 13, seed)
    w = np.sin((Z * 0.9 + X * 0.35 + 9 * n) * 0.8) + (noise3(m.g.shape, 5, seed + 1) - 0.5) * 1.2
    m.fill(on, "ter_basalt")
    m.fill(on & np.broadcast_to(w > 0.55, on.shape), HIDE)
    m.fill(on & np.broadcast_to(w > 1.15, on.shape), "ter_gravel")
    m.fill(on & (noise3(m.g.shape, 4, seed + 2) > 0.8), "ter_moss")


def boulder(k):
    m = V.Model((40, 34)[k], (34, 30)[k], (30, 24)[k])
    X, Y, Z = m._grid()
    R = ((17, 14.5, 14), (14, 12.5, 11))[k]
    n = noise3(m.g.shape, 13, 151 + k)
    q = (np.abs(X / R[0]) ** 2.8 + np.abs(Y / R[1]) ** 2.8 + np.abs((Z - R[2] * 0.93) / R[2]) ** 2.8) ** (1 / 2.8) + (n - 0.5) * 0.32
    on = q < 0.98
    rockface(m, on, 153 + k)
    turf(m, (q < 1.05 + 0.05 * noise3(m.g.shape, 5, 7)) & (Z > R[2] * 1.62 + 9 * (n - 0.5) + 0.25 * Y), 155 + k)
    m.fill(np.broadcast_to(Z < 0, m.g.shape), 0)
    return m


def crag(k, state=0):
    """A stack of leaning slabs, taller than a hauler. state 1: split by a
    charge; 2: thrown down."""
    m = V.Model(72, 58, 54)
    X, Y, Z = m._grid()
    rng = np.random.default_rng(160 + k)
    n = noise3(m.g.shape, 15, 161 + k)
    on = np.zeros(m.g.shape, bool)
    lean = (0.16, -0.12)[k]
    slabs = [(-14, 3, 17, 13, 45), (6, -1, 16, 14, 51), (20, 5, 11, 11, 33), (-2, 11, 18, 9, 30), (-26, 8, 9, 9, 22)]
    for i, (x, y, rx, ry, h) in enumerate(slabs):
        if k:
            x = -x
        if state == 2:
            h = 9 + rng.random() * 9
            x, y, rx, ry = x * 1.25, y * 1.2, rx * 1.1, ry * 1.1
        u = np.clip(Z / h, 0, 1.3)
        cx, cy = x + lean * Z, y - 0.05 * Z
        q = (np.abs((X - cx) / (rx * (1 - 0.26 * u))) ** 3.4 + np.abs((Y - cy) / (ry * (1 - 0.2 * u))) ** 3.4) ** (1 / 3.4) + (n - 0.5) * 0.26
        roof = h - 0.30 * np.abs(X - cx) * (1 if i % 2 else 0.6) - 0.16 * (Y - cy) + 4 * (n - 0.5)
        on |= (q < 1) & (Z < roof)
    if state == 1:
        for s in (-1, 1):                                                # it has jumped apart
            c = np.abs(X - 3 * s - (n - 0.5) * 22 - 0.28 * s * Z) < 1.0 + Z * 0.045
            on &= ~(c & (Z > 5))
        on &= ~((Z > 40) & (X > 9) & (n > 0.45))
    rockface(m, on, 163 + k)
    tops = np.zeros(on.shape, bool)
    tops[:, :, 1:] = on[:, :, :-1] & ~on[:, :, 1:]
    grass = tops & (Z > 8) & (noise3(m.g.shape, 9, 167) > 0.45)
    if state != 2:
        for _ in range(3):
            turf(m, grass, 168)
            grass = np.pad(grass, ((0, 0), (0, 0), (1, 0)))[:, :, :-1] & (rng.random(on.shape) > 0.45)
    if state:                                                            # rubble round its foot
        for _ in range(26 if state == 2 else 12):
            a, d = rng.random() * math.tau, rng.uniform(0.75, 1.0)
            s = rng.uniform(1.6, 5.0 if state == 2 else 3.6)
            p = (math.cos(a) * 31 * d * (1 - s / 40), math.sin(a) * 24 * d * (1 - s / 30), s * 0.45)
            m.dot(*p, "ter_basalt" if rng.random() < 0.6 else HIDE, s)
        m.fill(np.broadcast_to(Z < 0, m.g.shape), 0)
    return m


def chunk(k):
    """A sod torn off it: grass on top, roots and earth below."""
    s = (8.5, 6.5, 5.0, 3.6)[k]
    m = V.Model(26, 24, 18)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 171 + k)
    q = np.sqrt((X / s) ** 2 + (Y / (s * 0.85)) ** 2 + ((Z - 7) / (s * 0.6)) ** 2) + (n - 0.5) * 0.6
    on = q < 1
    m.fill(on, "ter_soil")
    m.fill(on & (n > 0.55), "ter_dirt2")
    turf(m, on & (Z > 7.5), 172 + k)
    r = np.random.default_rng(170 + k)
    for _ in range(7 - k):
        a = r.random() * math.tau
        m.bar((math.cos(a) * s * 0.5, math.sin(a) * s * 0.5, 6), (math.cos(a) * s * 0.7, math.sin(a) * s * 0.7, 6 - s * 0.7), 0.5, "bark")
    return m


def chip(k):
    """A flake of shell or brow: hide one side, a pale edge."""
    w = (9, 6.5, 4.5)[k]
    m = V.Model(26, 24, 12)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 181 + k)
    z = 6 - (X * X + Y * Y) * 0.03
    on = (np.hypot(X * (0.8 + 0.25 * k), Y) < w * (0.7 + 0.6 * n)) & (np.abs(Z - z) < 1.6)
    streaks(m, on, np.sin(Y * 1.3) + (n - 0.5) * 2)
    m.fill(on & (X < -w * 0.4), BONE)
    return m


# ------------------------------------------------------- the marks it leaves


def bank(k):
    """Turf banked up against it while it sleeps, one length of the ring."""
    m = V.Model(66, 40, 22)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 13, 191 + k)[:, :, :1]
    r = np.random.default_rng(193 + k).random(m.g.shape[:2])[:, :, None]
    d = np.sqrt((X / 30.0) ** 2 + ((Y - 3 * np.sin(X * 0.1 + k)) / 15.0) ** 2) + (n - 0.5) * 0.45
    h = 14.0 * np.clip(1 - np.maximum(d, 0) ** 1.7, 0, 1) * (0.7 + 0.6 * n) + 1.6 * r * (d < 0.96)
    on = np.broadcast_to((Z < h) & (h > 0.7), m.g.shape)
    turf(m, on, 195 + k)
    m.fill(on & (noise3(m.g.shape, 9, 197 + k) > 0.88), "ter_dirt")
    return m


def bed(half):
    """The hollow it leaves in the plain when it gets up: torn earth."""
    m = V.Model(130, 170, 11)
    X, Y, Z = m._grid()
    x = X + 64
    x = x if half == 0 else -x
    n = noise3(m.g.shape, 17, 201 + half)[:, :, :1] + (noise3(m.g.shape, 5, 203)[:, :, :1] - 0.5) * 0.3
    q = np.sqrt(np.abs(x / 92) ** 2.5 + np.abs(Y / 66) ** 2.5) ** (2 / 2.5) + (n - 0.5) * 0.12
    wall = 9.0 * np.exp(-((q - 1.04) / 0.085) ** 2) * (0.4 + 1.1 * n)
    h = np.where(q < 1.0, 1.2 + wall, wall)
    on = np.broadcast_to((Z < h) & (h > 0.8), m.g.shape)
    m.fill(on, "ter_dirt2")
    w = np.broadcast_to(np.sin((x * 0.25 + Y * 0.9 + 14 * n) * 0.35), m.g.shape)
    m.fill(on & (w > 0.4), "ter_soil")
    m.fill(on & (w < -0.75), "ter_dirt")
    out = np.broadcast_to(q > 1.05, m.g.shape)
    turf(m, on & out & (Z > h - 1.6), 205)
    r = np.random.default_rng(206 + half)
    for _ in range(26):                                                  # roots snapped off short
        a = r.uniform(-1.5, 1.5)
        c, s = math.cos(a), math.sin(a)
        p = np.array(((92 * abs(c) ** 0.8 - 64 if half == 0 else 64 - 92 * abs(c) ** 0.8), 66 * abs(s) ** 0.8 * np.sign(s), 4.0))
        v = np.array((-c if half == 0 else c, -s, 0.2))
        m.bar(p, p + v * r.uniform(5, 12), 1.0, "bark", r2=0.4)
    return m


def foot_mark():
    """One footprint, as long as a man is tall, its rim squeezed up."""
    m = V.Model(56, 48, 5)
    X, Y, Z = m._grid()
    q = np.hypot(X / 12.5, Y / 12.0)
    for ang, L in ((0.0, 25), (0.62, 23), (-0.62, 23), (1.5, 17), (-1.5, 17), (2.75, 14), (-2.75, 14)):
        v = np.array((math.cos(ang), math.sin(ang)))
        t = np.clip((X * v[0] + Y * v[1]) / L, 0, 1)
        q = np.minimum(q, np.hypot(X - v[0] * L * t, Y - v[1] * L * t) / (5.0 - 2.6 * t))
    n = noise3(m.g.shape, 6, 211)[:, :, :1]
    h = np.where(q < 1, 0.9, 2.6 * np.exp(-((q - 1.25) / 0.22) ** 2) * (0.5 + n))
    on = np.broadcast_to((Z < h) & (h > 0.6), m.g.shape)
    m.fill(on, G3)
    m.fill(on & np.broadcast_to(q < 1.0, m.g.shape), "ter_dirt")
    m.fill(on & np.broadcast_to(q < 0.72, m.g.shape), "ter_dirt2")
    m.fill(on & np.broadcast_to((q >= 1.0) & (n > 0.55), m.g.shape), "ter_dirt")
    return m


def scar():
    """A long furrow where a horn went through the ground."""
    m = V.Model(120, 26, 8)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 12, 215)[:, :, :1]
    t = np.clip((X + 57) / 114, 0, 1)
    c = 5 * np.sin(t * 2.6 - 0.6)
    w = 1.0 + 5.5 * np.sin(t * math.pi) ** 0.7
    q = np.abs(Y - c) / w
    h = np.where(q < 0.8, 0.9, 6.5 * np.exp(-((q - 1.2) / 0.32) ** 2) * (0.4 + n) * np.sin(t * math.pi) ** 0.5)
    on = np.broadcast_to((Z < h) & (h > 0.7), m.g.shape)
    m.fill(on, "ter_dirt2")
    m.fill(on & np.broadcast_to(q < 0.8, m.g.shape), "ter_soil")
    m.fill(on & (noise3(m.g.shape, 5, 217) > 0.6), "ter_dirt")
    return m


def wreck():
    """A survey crawler trodden flat."""
    m = V.Model(92, 62, 20)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 18, 221)[:, :, :1]
    crush = np.exp(-((X - 4) / 19.0) ** 2 - ((Y + 2) / 17.0) ** 2)
    z = 9.5 + 5.0 * n - 11 * crush + 0.06 * X
    on = np.broadcast_to((np.abs(X) < 33 + 4 * n) & (np.abs(Y) < 17 + 3 * n) & (Z < z) & (Z > z - 2.6), m.g.shape)
    m.fill(on, "opt_yellow2")
    m.fill(on & np.broadcast_to(np.abs(Y) > 13.5, m.g.shape), "opt_iron")
    m.fill(on & np.broadcast_to((np.abs(X - 22) < 6) & (np.abs(Y) < 11), m.g.shape), "glass")
    m.fill(on & (noise3(m.g.shape, 7, 223) > 0.68), "rusty")
    m.fill(on & np.broadcast_to(crush > 0.5, m.g.shape), "opt_iron2")
    for i, (x, y, tilt) in enumerate(((-24, -23, 2), (0, -25, 0), (25, -22, 3), (-22, 24, 1), (4, 25, 3), (27, 22, 0))):
        m.bar((x, y - 1.6, 3 + tilt), (x + tilt, y + 1.6, 3.5), 5.4, "dark")          # wheels splayed out
        m.bar((x, y - 2.0, 3 + tilt), (x + tilt, y + 2.0, 3.5), 2.2, "steel2")
    m.bar((-33, 6, 7), (-43, 14, 15), 0.9, "steel2")
    m.bar((-12, 0, 10), (-16, -6, 18), 0.7, "steel")
    m.fill(np.broadcast_to(Z < 0, m.g.shape), 0)
    return m


def post(state=0):
    """The call: a great horn slung in a frame of poles, with a bellows. A
    rival's voice, to anything on this plain. state 1: trodden to bits."""
    m = V.Model(56, 44, 52)
    if state:
        r = np.random.default_rng(231)
        for _ in range(12):
            a, x, y, L = r.random() * math.pi, r.uniform(-15, 15), r.uniform(-11, 11), r.uniform(5, 11)
            m.bar((x - math.cos(a) * L, y - math.sin(a) * L * 0.8, 1.4), (x + math.cos(a) * L, y + math.sin(a) * L * 0.8, 1.6 + r.uniform(0, 3)), 1.2, "bark2")
        tube(m, [(-9, -5, 2.5), (0, -8, 3), (8, -4, 3.5)], [1.6, 3.0, 4.6], BONE)
        return m
    for x, y in ((-13, 12), (13, 12), (-13, -12), (13, -12)):
        m.bar((x, y, 0), (x * 0.18, y * 0.18, 42), 1.35, "bark2")
    m.bar((-9.2, 8.5, 13), (9.2, 8.5, 13), 1.0, "bark")
    m.bar((-9.2, -8.5, 13), (9.2, -8.5, 13), 1.0, "bark")
    tube(m, [(-19, 0, 35), (-11, 0, 28), (2, 0, 25.5), (15, 0, 30), (22, 0, 38)], [1.6, 2.8, 4.4, 6.2, 8.6], BONE, n=40)
    X, Y, Z = m._grid()
    d = np.sqrt((X - 23) ** 2 + Y ** 2 + (Z - 39.5) ** 2)
    m.fill((m.g == V.M[BONE]) & (d < 7.0), RIM)
    for u, r in (((-11, 0, 28), 3.6), ((3, 0, 25.6), 5.2)):
        m.bar((u[0] - 1, 0, u[2]), (u[0] + 1, 0, u[2]), r, "brass")
        m.bar((u[0], 0, u[2]), (0, 0, 40), 0.5, "steel2")
    m.block(-23, -5, 14, -13, 5, 24, "fabric_rust", r=2, top="bark")
    for z in (16, 19, 22):
        m.box(-23.4, -5.4, z, -12.6, 5.4, z + 0.8, "bark2", only_solid=True)
    m.bar((-18, 0, 24), (-19, 0, 34), 0.8, "steel2")
    for k in range(5):                                                   # strips of red cloth, so you find it again
        a = k * 1.3
        m.bar((math.cos(a) * 2.5, math.sin(a) * 2.5, 41), (math.cos(a) * 6, math.sin(a) * 6, 33 - k), 0.8, "banner" if k % 2 else "fabric_rust", r2=0.5)
    m.dot(0, 0, 43.5, "lamp_amber", 1.2)
    return m


def sap():
    m = V.Model(26, 20, 4)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4.5, 88)
    r = np.broadcast_to(np.sqrt((X / 11.0) ** 2 + (Y / 8.0) ** 2) + (n - 0.5) * 0.9, m.g.shape)
    m.fill(np.broadcast_to(Z < 1.6, m.g.shape) & (r < 0.72), SKIN)
    m.fill(np.broadcast_to(Z < 1.6, m.g.shape) & (r < 0.55), SAP2)
    m.fill(np.broadcast_to(Z < 2.1, m.g.shape) & (r < 0.3), SAP)
    return m


PARTS = {"core": core, "chest": lambda: barrel(True), "rump": lambda: barrel(False), "thigh": thigh, "shin": shin, "shin_x": lambda: shin(True), "foot": foot,
         "neck": neck, "tail": tail, "tuft": tuft, "head": head, "head_s": lambda: head(True), "jaw": jaw, "mask": mask, "mask_x": lambda: mask(1), "horn": horn, "horn_x": lambda: horn(True),
         "print": foot_mark, "scar": scar, "wreck": wreck, "post": post, "post_x": lambda: post(1), "sap": sap}
for _s in SECT:
    PARTS["shell_" + _s] = lambda s=_s: shell(s)
    PARTS["shell_%s_x" % _s] = lambda s=_s: shell(s, True)
for _k in range(2):
    PARTS["fin_%d" % _k] = lambda k=_k: fin(k)
    PARTS["boulder_%d" % _k] = lambda k=_k: boulder(k)
    PARTS["bed_%d" % _k] = lambda k=_k: bed(k)
    for _s, _n in enumerate(("", "_c", "_r")):
        PARTS["crag_%d%s" % (_k, _n)] = lambda k=_k, s=_s: crag(k, s)
PARTS.update({"turf_%d" % k: (lambda k=k: chunk(k)) for k in range(4)})
PARTS.update({"bank_%d" % k: (lambda k=k: bank(k)) for k in range(3)})
PARTS.update({"chip_%d" % k: (lambda k=k: chip(k)) for k in range(3)})
STANDS = ("crag", "boulder", "bank", "bed", "print", "scar", "wreck", "post", "sap", "turf", "chip")


def make(n):
    slow = "--fast" not in sys.argv
    m = PARTS[n]()
    m.soft = False
    if n.startswith(STANDS):
        m.extra["true_shade"] = True
    say = []
    for ax in range(3):                                                  # nothing may be cut off at the edge of its box
        for side in (0, -1):
            if np.take(m.g, side, axis=ax).any() and not (ax == 2 and side == 0):
                say.append("touches the edge of its box (axis %d, side %d)" % (ax, side))
    try:
        m.export("vx_gb_hill_" + n, blend=slow, preview=slow)
    except SystemExit as e:                                              # too wide: say so, or the pool waits for ever
        say.append(str(e))
    print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), *say, flush=True)


def main():
    import multiprocessing
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    with multiprocessing.Pool(4) as pool:
        pool.map(make, [n for n in PARTS if not args or n in args], chunksize=1)


if __name__ == "__main__":
    main()
