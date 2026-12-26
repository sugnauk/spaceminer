"""The Hillback, in loose parts the game poses itself (godot/src/art/limbs.gd,
strung together by godot/src/planets/giants/hill_body.gd).

A heavy beast with a piece of the plain growing on its back. Asleep it
is a hill. One half of the shell is modelled, in three lapping lengths, and
mirrored for the other side: the two halves part along the spine when it is
angry. Coordinates are the body's own, in world voxels: +x its front, z up.

    shell_f/m/r[_x]  the left half of the shell: front, middle, rear (_x: torn)
    ground_f/m/r[_x] the piece of the plain it carries, on top of each length
    core             what is under it: skin, sap and a line of bone
    chest, rump      the body between the legs
    thigh, shin[_f|_x], foot   a leg. _f: a front one, its knee cracked; _x: broken
    neck, tail, tuft           lengths of neck and tail, and the tail's end
    head[_s], mask[_x], horn[_x], jaw    _s: eyes shut
    fin_0..1         the bone blades along the spine
    plate[_x]        the great scutes on the spine, to be broken from up there
    boulder_0..1     stones grown into its back; it throws them
    crag_0..1[_c|_r] standing rocks out on the plain (_c cracked, _r rubble)
    turf_0..3, chip_0..2   what comes off it
    tree, bush, bush_v2        what grows on it
    bank_0..2        the turf round it while it sleeps; knoll_0..2 further up it
    bed, print, scar, wreck, post, sap    the marks it leaves, and the hunt's own
    blob, pool_0..1  hot sap it spits, and where that lies

Style (Angus: the Stiltwalker and the Storm ray are the bar): dark hide in few
tones, long lines that run on from part to part, pale bone, and one glow, its
sap. He then asked for strong legs, real ground on its back and the head of a
snapping turtle with horns. Its grass and trees are
green in every country.

    python3 art/voxel/pipeline/giant_hill.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

import flora
import nature
from finer import V, noise3
from giant_worm import tube

HIDE, HIDE2, RIM, SKIN, SAP, SAP2 = "hb_hide", "hb_hide2", "hb_rim", "hb_skin", "hb_sap", "hb_sap2"
BONE, GUM = "st_tooth", "gb_gum"
# its own grass is green in every country (Angus: better than the yellow);
# what lies on the plain itself has the country's colours.
G1, G2, G3, TIP = "hb_turf", "banner", "st_moss3", "hb_tip"
LAND = ("ter_grass1", "ter_grass2", "ter_grass3", "ter_tip")
PLATE, MOSS = "gb_hide", "st_moss3"

# the shell, in the body's own coordinates
LX, WY, RIM_Z, TOP = 90.0, 63.0, 36.0, 54.0
PART_Z = 31.0                      # what height the shell's parts stand on
PART_Y = 33.0                      # ... and how far out their middle is
SECT = {"f": 59.0, "m": 0.0, "r": -59.0}
RIDGES = (0.42, 1.02, 1.28)        # long ridges down each side, either end to the other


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


def turf(m, on, seed, land=False):
    g1, g2, g3, tip = LAND if land else (G1, G2, G3, TIP)
    n = noise3(m.g.shape, 11, seed) + (noise3(m.g.shape, 2.2, seed + 1) - 0.5) * 0.35
    m.fill(on, g1)
    m.fill(on & (n > 0.56), g2)
    m.fill(on & (n < 0.36), g3)
    r = np.random.default_rng(seed).random(m.g.shape)
    m.fill(on & (r > 0.93), tip)


# ------------------------------------------------------------------ the shell


def shell(sec, torn=False):
    m = V.Model(62, 78, 62)
    X, Y, Z = m._grid()
    x, y, z = X + SECT[sec], Y + PART_Y, Z + PART_Z
    up = np.maximum(z - RIM_Z, 0)
    # highest over the shoulders, running out long and low behind
    high = TOP * (1.0 - 0.30 * np.clip((24 - x) / 114.0, 0, 1) ** 1.5 - 0.16 * np.clip((x - 24) / 66.0, 0, 1) ** 2)
    wide = WY * (1.0 - 0.14 * np.clip((10 - x) / 100.0, 0, 1) ** 1.6)
    q = (np.abs(x / LX) ** 2.7 + np.abs(y / wide) ** 2.25 + (up / high) ** 2.15) ** (1 / 2.25)
    B = np.arctan2(np.maximum(y, 0) / WY, up / TOP)                       # 0 on the spine, 1.57 at the rim
    # the sides: a row of broad scutes, and under it the ones round the rim, a
    # keel down each and its end standing out in a point, like a snapping turtle's
    full = np.broadcast(x, y, z).shape
    rel, ring, seam, keel = np.zeros(full), np.zeros(full), np.zeros(full, bool), np.zeros(full, bool)
    for b0, b1, wide_, rise, off in ((0.50, 1.13, 59 / 2.0, 0.050, 0.0), (1.13, 1.60, 59 / 4.0, 0.034, 0.0)):
        low = b1 > 1.2
        k = (x + 29.5) / wide_ + off
        u = (k - np.floor(k) - 0.5) * 2
        v = np.clip((B - b0) / (b1 - b0), 0, 1)
        d = (np.abs(u) ** 5 + np.abs(2 * v - 1) ** 5) ** 0.2                 # 0 in its middle, 1 at the seam
        here = (B >= b0) & (B < b1)
        kl = np.exp(-(u / (0.16 if low else 0.10)) ** 2) * v
        up_ = rise * np.sqrt(np.maximum(1 - np.minimum(d, 1) ** 4, 0)) + kl * (0.050 if low else 0.040) + (0.050 * v ** 2 if low else 0)
        old = (np.abs(u) ** 3 + np.abs((v - 0.25) * 1.33) ** 3) ** (1 / 3.0)   # it has grown out from its top edge, a ring a year
        rel = np.where(here, up_, rel)
        ring = np.where(here, old, ring)
        seam = np.where(here, d > 0.93, seam)
        keel = np.where(here, (kl > (0.62 if low else 0.60)), keel)
    # each length of shell lifts at its rear, over the next
    f0 = {"f": 29.0, "m": -30.0, "r": -92.0}[sec]
    edge = f0 + 5.0 * np.cos(B * 7.3) * (B > 0.2)                        # the edge runs to a point on each ridge
    lift = np.clip((f0 + 26 - x) / 26, 0, 1) ** 2 * (0.075 if sec != "r" else 0.0)
    out = 1.0 + lift + rel
    on = (q < out) & (q > 0.875) & (z > RIM_Z - 3.5) & (y > 0) & (x > edge)
    if sec != "f":                                                       # tucked in under the one before
        tuck = f0 + (63.0 if sec == "m" else 66.0)
        on &= x < tuck
    rng = np.random.default_rng(11)
    n = noise3(m.g.shape, 26, 5 + ord(sec)) + (noise3(m.g.shape, 7, 9) - 0.5) * 0.4
    on2 = on
    streaks(m, on2, np.sin(B * 21) + (n - 0.5) * 2.2)
    flank = on2 & (B > 0.50)
    wob = ring + 0.10 * (noise3(m.g.shape, 7, 12) - 0.5)
    m.fill(flank, HIDE)
    m.fill(flank & (wob < 0.62), PLATE)
    m.fill(flank & (np.sin(wob * 34) > 0.45) & (q > out - 0.05), HIDE2)
    m.fill(flank & (n > 0.66) & (q > out - 0.03), MOSS)                  # damp, and old
    m.fill(flank & seam & (q > out - 0.06), RIM)
    m.fill(flank & keel & (q > out - 0.022), HIDE2)
    point = flank & keel & (B > 1.40)
    m.fill(point, BONE)                                                  # worn pale only at the points
    # the rim is cut into those points
    saw = RIM_Z - 3.4 + 4.6 * np.abs(((x + 29.5) / (59 / 4.0)) % 1.0 - 0.5) * 2
    m.fill(on2 & (z < saw), 0)
    lip = on2 & (x < edge + 2.4) & (q > out - 0.05) & (m.g > 0)
    if sec != "r":
        m.fill(lip, HIDE2)
        m.fill(on2 & (m.g > 0) & (x >= edge + 2.4) & (x < edge + 4.0) & (B > 0.16), RIM)
    mid = np.abs(B - 0.86)
    # turf over the top of it, its edge hanging in long blades
    hang = rng.random(m.g.shape[0]) ** 2.4 * 0.42 + 0.2 * np.sin(np.arange(m.g.shape[0]) * 0.17) + 0.12 * np.sin(np.arange(m.g.shape[0]) * 0.071 + 1)
    line = 0.50 + 0.10 * (n - 0.6) + 0.25 * hang[:, None, None] - 0.18 * np.clip((np.abs(x) - 58) / 30, 0, 1)
    thick = 0.020 + 0.026 * noise3(m.g.shape, 9, 31) + 0.014 * (rng.random(m.g.shape[:2])[:, :, None] > 0.6)
    n2 = noise3(m.g.shape, (30), 37)
    bare = ((mid < 0.10) & (n2 > 0.3)) | (n2 + 0.25 * np.sin(B * 9 + x * 0.05) > 0.80)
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


GZ = 68.0                          # what height the ground's parts stand on


def lie(x, y):
    """The lie of the land on its back: [how far out 0..1 at the edge, height].
    hill_body.gd has the same sums."""
    y = np.abs(y)
    out = (np.abs(x / 82.0) ** 2.6 + np.abs(y / 50.0) ** 2.6) ** (1 / 2.6)
    high = TOP * (1.0 - 0.30 * np.clip((24 - x) / 114.0, 0, 1) ** 1.5 - 0.16 * np.clip((x - 24) / 66.0, 0, 1) ** 2)
    hills = 3.6 * np.sin(x * 0.062 + 0.6) * np.cos(y * 0.07) + 2.6 * np.sin(x * 0.11 - y * 0.09 + 2.0)
    return out, RIM_Z + high * (1.17 - 0.17 * out ** 2) + hills


def ground(sec, torn=False):
    """A length of the plain it carries, cut from the rest: grass, dark earth
    with roots in it, clay, and the bedrock it broke off with."""
    m = V.Model(62, 62, 52)
    X, Y, Z = m._grid()
    x, y, z = X + SECT[sec], Y + 27.0, Z + GZ
    shp = m.g.shape
    out, top = lie(x, y)
    two = noise3(shp, 9, 301 + ord(sec))[:, :, :1]                       # flat noise: the same all the way down
    fine = noise3(shp, 3.2, 302)[:, :, :1]
    edge = 0.97 + 0.10 * (two - 0.5) + 0.05 * (fine - 0.5)
    deep = top - z                                                       # how far under the grass
    # the cut face leans in as it goes down, and steps back at each layer
    face = edge - 0.007 * np.maximum(deep, 0) - 0.030 * (deep > 3.4) - 0.022 * (deep > 11 + 3 * two) + 0.045 * (noise3(shp, 6, 303) - 0.5)
    on = np.broadcast_to((y > 0) & (np.abs(X) < 29.6), shp) & (out < face) & (z < top) & (deep < 26)
    m.fill(on, "ter_dirt2")
    m.fill(on & (noise3(shp, 5, 304) > 0.60), "ter_soil")
    clay = on & (deep > 11 + 3 * two)
    band = np.sin(z * 1.5 + 2.2 * two + x * 0.05)
    m.fill(clay, "ter_dirt2")
    m.fill(clay & (band > 0.55), "ter_soil")
    rock = on & (deep > 17 + 5 * two)
    m.fill(rock, "ter_basalt")
    m.fill(rock & (band > 0.6), "ter_gravel")
    r = np.random.default_rng(310 + ord(sec))
    stones = on & (noise3(shp, 3.4, 306) > 0.80) & (deep > 4)
    m.fill(stones, "ter_gravel")
    # grass on top; a trodden path winding along it, bare earth, a rock or two
    path = np.abs(y - 23 - 9 * np.sin(x * 0.045 + 0.4)) + 5 * (fine - 0.5)
    skin = on & (deep < 2.6 + 1.6 * fine)
    turf(m, skin, 311)
    m.fill(skin & (path < 3.6), "ter_dirt2")
    m.fill(skin & (path < 2.0) & (fine > 0.45), "ter_soil")
    m.fill(skin & (noise3(shp, 12, 312)[:, :, :1] > 0.74), "ter_dirt2")

    def at(px, py):
        return float(lie(np.array(px + SECT[sec]), np.array(py))[1]) - GZ

    def far(px, py):
        return float(lie(np.array(px + SECT[sec]), np.array(py))[0])
    for _ in range(9):                                                   # rock showing through
        px, py, s = r.uniform(-27, 27), r.uniform(4, 44), r.uniform(1.6, 4.4)
        if far(px, py) < 0.9:
            for k in range(3):
                m.dot(px + r.uniform(-s, s), py - 27 + r.uniform(-s, s) * 0.7, at(px, py) + 0.1, ("ter_basalt", "ter_gravel", HIDE)[k], s * r.uniform(0.5, 1.0))
    for _ in range(420):                                                 # standing grass, longest in drifts
        px, py = r.uniform(-28, 28), r.uniform(1.5, 48)
        f = far(px, py)
        if f > 0.93:
            continue
        drift = 0.5 + 0.5 * math.sin((px + SECT[sec]) * 0.16 + 2 * math.sin(py * 0.13))
        L = 1.6 + 5.0 * drift ** 2 * r.uniform(0.5, 1.0)
        b = at(px, py) - 0.5
        m.bar((px, py - 27, b), (px + r.uniform(-1.6, 0.6), py - 27 + r.uniform(-1, 1), b + L), 0.75, (G1, G2, G3, TIP)[r.choice(4, p=(0.25, 0.3, 0.2, 0.25))], r2=0.35)
    # over the edge: grass falling, roots hanging out of the cut
    for _ in range(150):
        ang = r.uniform(0, math.pi / 2) if sec != "m" else r.uniform(1.0, math.pi / 2)
        gx = 82 * max(math.cos(ang), 0) ** (2 / 2.6) * (-1 if sec == "r" else 1)
        if sec == "m":
            gx *= r.choice((-1, 1))
        gy = 50 * math.sin(ang) ** (2 / 2.6)
        px = gx - SECT[sec]
        if abs(px) > 28 or gy < 1:
            continue
        nx, ny = gx / 82 ** 2 * 50, gy / 50.0
        k = 1.0 / max(math.hypot(nx, ny), 0.1)
        nx, ny = nx * k, ny * k
        b = at(px * 0.99, gy)
        if r.random() < 0.72:
            L = r.uniform(2, 6.5) if r.random() < 0.7 else r.uniform(9, 20)
            m.bar((px - nx * 2, gy - 27 - ny * 2, b + 0.4), (px + nx * 1.6, gy - 27 + ny * 1.6, b - 1), 1.0, G2, r2=0.9)
            m.bar((px + nx * 1.6, gy - 27 + ny * 1.6, b - 1), (px + nx * 1.4, gy - 27 + ny * 1.4, b - L), 0.9, (G1, G2, G3, TIP)[r.integers(4)], r2=0.35)
        else:
            L = r.uniform(6, 15)
            tube(m, [(px - nx * 4, gy - 27 - ny * 4, b - 4), (px + nx * 0.6, gy - 27 + ny * 0.6, b - 5 - L * 0.4), (px + r.uniform(-3, 3), gy - 27 - ny * 1.0, b - 4 - L)], [1.5, 1.0, 0.4], "bark", n=9)
    m.fill(np.broadcast_to((y <= 0) | (np.abs(X) > 29.6), shp), 0)
    if torn:                                                             # half of it has fallen away
        h = X / 25.0
        gone = np.sqrt(h ** 2 + ((np.arctan2(y / WY, np.maximum(z - RIM_Z, 1) / TOP) - 0.80) / 0.50) ** 2) + (noise3(shp, 8, 21) - 0.5) * 0.75 < 0.98
        m.fill(gone, 0)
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


TH, SH = 38.0, 38.0                # thigh and shin, joint to joint


def leg(m, L, ws, hs, seed, ax, back, folds):
    """A limb along x from 0 to L about z = ax. ws, hs: half width and half
    height at even steps down it. folds: [(where, how far it reaches, how deep)],
    creases of skin round a joint."""
    X, Y, Z = m._grid()
    x = X + m.sx / 4.0 - back
    t = np.clip(x / L, 0, 1)
    u = t * (len(ws) - 1)
    k = np.minimum(u.astype(int), len(ws) - 2)
    f = u - k
    f = f * f * (3 - 2 * f)                                              # muscle swells and falls, it has no corners
    w = np.take(ws, k) * (1 - f) + np.take(ws, k + 1) * f
    h = np.take(hs, k) * (1 - f) + np.take(hs, k + 1) * f
    a = np.arctan2(Y, Z - ax)
    q = np.sqrt((Y / w) ** 2 + ((Z - ax) / h) ** 2 + (np.clip(-x, 0, 99) / (back - 1.0)) ** 2 + (np.clip(x - L, 0, 99) / 6.0) ** 2)
    n = noise3(m.g.shape, 10, seed)
    crease = np.zeros(m.g.shape)
    for c, reach, deep in folds:                                         # they sag a little at the back
        ring = 0.5 + 0.5 * np.sin((x - c + 2.2 * np.cos(a + 0.6) + 2.4 * (n - 0.5)) * 1.25)
        crease = np.maximum(crease, deep * ring ** 5 * np.clip(1.3 - np.abs(x - c) / reach, 0, 1))
    # scales: rows of them, each lapping the next one down
    row = x / 6.4
    r = np.floor(row)
    v = np.abs(((a * 3.1 + 0.5 * (r % 2)) % 1.0) - 0.5) * 2              # 0 in a scale's middle, 1 at its side
    down = row - r
    tip = down + 0.45 * v ** 2
    scale = np.where(tip < 1.0, 0.055 * tip, 0.0) * np.clip(1 - crease * 14, 0, 1)
    size = 1.0 + scale - crease
    on = q < size
    m.fill(on, HIDE)
    m.fill(on & (n + 0.25 * (noise3(m.g.shape, 3, seed + 1) - 0.5) > 0.56), PLATE)
    m.fill(on & (np.abs(a) > 2.1 + 0.8 * (n - 0.5)), HIDE2)              # darker on the inside
    m.fill(on & (q > size - 0.10) & (tip > 0.72) & (tip < 1.0) & (crease < 0.03), HIDE2)
    m.fill(on & (q > size - 0.10) & (tip >= 1.0) & (crease < 0.03), RIM)
    m.fill(on & (crease > 0.045), RIM)
    return x, a, q, on, t


def thigh(_=None):
    """Shoulder or haunch: a great mass of muscle, narrowing to the joint."""
    m = V.Model(60, 60, 62)
    ax = 29.0
    leg(m, TH, (24.0, 25.5, 22.5, 18.0, 16.5), (25.0, 27.0, 23.0, 18.0, 16.5), 61, ax, 12.0, [(34.0, 8.0, 0.07)])
    return m


def shin(state=0):
    """state 0: a hind leg, hide all over; 1: a front one, its knee split along
    a sore that shines; 2: that knee broken open."""
    m = V.Model(64, 46, 48)
    ax, back = 22.0, 16.0
    x, a, q, on, t = leg(m, SH, (16.6, 17.4, 15.2, 12.6, 13.4), (16.8, 18.6, 15.8, 12.8, 13.6), 71, ax, back, [(1.0, 9.0, 0.06), (38.0, 7.0, 0.07)])
    bx = m.sx / 4.0 - back                                               # where x = 0 stands in the box
    X, Y, Z = m._grid()
    if state == 1:
        n = noise3(m.g.shape, 5, 73)
        d = np.sqrt(((x - 3) / 17.0) ** 2 + (Y / 16.0) ** 2)
        gap = np.abs(Y + 5.0 * np.sin(x * 0.36) + 5 * (n - 0.5))         # the crack, zigzag down the middle, and two off it
        side = np.minimum(np.abs(x - 8 - 0.55 * np.abs(Y) + 4 * (n - 0.5)), np.abs(x + 4 + 0.45 * np.abs(Y) + 4 * (n - 0.5)))
        run = np.minimum(gap * (1 + 0.004 * (x - 3) ** 2), side + 0.16 * np.abs(Y) + 0.4) + 3.0 * np.clip(d - 0.7, 0, 9) * 3
        skin = on & (q > 0.80) & (Z > ax) & (d < 1)
        m.fill(skin & (run < 4.4), RIM)
        m.fill(skin & (run < 3.2), SKIN)
        m.fill(skin & (run < 2.4), SAP2)
        m.fill(skin & (run < 1.5), SAP)
    if state == 2:
        d = np.sqrt(((x - 3) / 17.0) ** 2 + (Y / 16.5) ** 2 + ((Z - ax - 9) / 14.0) ** 2) + (noise3(m.g.shape, 6, 74) - 0.5) * 0.4
        raw = on & (d < 1.0)
        m.fill(raw & (q > 0.90), 0)
        raw &= m.g > 0
        m.fill(raw & (q > 0.6), SKIN)
        veins(m, raw & (q > 0.6), 75, 2.2, 9)
        for k, y in enumerate((-6, -1, 5)):
            m.bar((8 - bx, y * 1.5, ax + 11), (13 + k * 2 - bx, y * 1.6, ax + 17), 2.6, BONE, r2=0.8)
    return m


def foot():
    """A tortoise's: the leg spreads into it, a heel behind, five short thick
    toes in front with worn claws that dig in."""
    m = V.Model(66, 56, 28)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 81)
    up = np.clip((Z - 2) / 20.0, 0, 1)
    cx = -1.5 * up
    q = np.sqrt(((X - cx) / (20.0 - 5.0 * up ** 0.8)) ** 2 + (Y / (19.0 - 4.4 * up ** 0.8)) ** 2) + np.clip(2 - Z, 0, 9) * 0.03 + np.clip(Z - 19, 0, 9) ** 2 * 0.02
    a = np.arctan2(Y, X - cx)
    fold = 0.05 * (0.5 + 0.5 * np.sin((Z + 1.5 * np.cos(a * 2) + 2 * (n - 0.5)) * 1.3)) ** 4 * (Z > 9)
    on = (q < 1 - fold) & (Z < 25)
    m.fill(on, HIDE)
    m.fill(on & (n > 0.58), HIDE2)
    m.fill(on & (fold > 0.03) & (q > 0.9), RIM)
    for ang, L in ((0.0, 23), (0.42, 22), (-0.42, 22), (0.86, 19.5), (-0.86, 19.5)):
        v = np.array((math.cos(ang), math.sin(ang), 0))
        o = v * 7
        tube(m, [o + (0, 0, 13), o + v * L * 0.36 + (0, 0, 9.5), o + v * L * 0.66 + (0, 0, 6.2)], [7.4, 6.8, 5.4], HIDE, n=16)
        for k in range(2):                                               # a scale over each joint of the toe
            c = o + v * L * (0.30 + 0.24 * k) + (0, 0, 14.0 - 3.2 * k)
            tube(m, [c, c + v * 3.4 + (0, 0, -1.0)], [3.4 - 0.5 * k, 2.6 - 0.4 * k], HIDE2, n=5)
        tube(m, [o + v * L * 0.62 + (0, 0, 7.4), o + v * L * 0.84 + (0, 0, 5.6), o + v * L * 1.00 + (0, 0, 1.0)], [3.9, 3.0, 0.9], BONE, n=12)
        tube(m, [o + v * L * 0.60 + (0, 0, 7.4), o + v * L * 0.70 + (0, 0, 6.8)], [4.6, 4.2], RIM, n=5)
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
    """A snapping turtle's: as wide as it is long, thick with muscle behind
    the eyes, and a blunt beak that hooks down over the lower one."""
    m = V.Model(80, 66, 44)
    X, Y, Z = m._grid()
    x = X + HX                                                           # 0 at the neck, 68 at the tip
    z = Z - HZ
    t = np.clip(x / 66, 0, 1)
    P = (0, 0.12, 0.30, 0.50, 0.68, 0.84, 0.95, 1)
    w = np.interp(t, P, (20, 26, 28.5, 25, 18.5, 13.0, 9.0, 4.0))
    hi = np.interp(t, P, (15, 18, 18.5, 17, 14, 11, 8.5, 5.0))
    lo = np.interp(t, P, (10, 9, 7, 6, 5.5, 5.5, 7, 6))
    drop = np.interp(t, (0, 0.8, 0.92, 1), (0, 0, -2.0, -8.0))
    zz = z - drop
    h = np.where(zz > 0, hi, lo)
    q = (np.abs(Y / w) ** 2.5 + np.abs(zz / h) ** 2.5) ** (1 / 2.5)
    n = noise3(m.g.shape, 9, 101)
    a = np.arctan2(Y, zz)
    # thick scales over the cheeks, smaller towards the beak
    sc = np.abs(np.sin(x * 0.42 + 0.6 * np.sin(np.abs(a) * 5))) * np.abs(np.sin(np.abs(a) * 6.5 + 0.5 * np.floor(x * 0.42 / math.pi)))
    on = (q < 0.965 + 0.05 * sc * (t < 0.7)) & (x > -4) & (x < 67)
    streaks(m, on, np.sin(np.abs(a) * 7 + t * 4) * 0.7 + (n - 0.5) * 1.6)
    m.fill(on & (sc < 0.10) & (t < 0.62) & (q > 0.93), RIM)
    # the beak: one hood of bone, its edge running back along the mouth
    edge = 47 + 4.0 * np.cos(a * 3) + 2.0 * np.sin(np.abs(a) * 7)
    beak = on & (x > edge)
    m.fill(beak, BONE)
    m.fill(on & (x > edge - 2.2) & (x <= edge), RIM)
    m.fill(beak & (np.abs(np.sin(np.abs(a) * 5 + x * 0.05)) < 0.10) & (x < 61), RIM)
    m.fill(on & (np.abs(zz + lo * 0.62) < 1.9) & (np.abs(Y) > w * 0.66) & (x > 14), BONE)
    for s in (-1, 1):
        # a heavy brow over each eye, and a ridge from it back to the horn
        tube(m, [(52 - HX, s * 10.5, HZ + 11.0), (44 - HX, s * 17.0, HZ + 13.8), (34 - HX, s * 21.5, HZ + 14.0), (18 - HX, s * 22.5, HZ + 14.5)], [2.0, 3.6, 3.8, 3.0], HIDE2, n=26)
        tube(m, [(51 - HX, s * 12.0, HZ + 12.2), (43 - HX, s * 18.6, HZ + 15.0), (33 - HX, s * 23.0, HZ + 15.0)], [1.0, 1.8, 1.2], BONE, n=20)
        # one eye, small for the size of it, looking out from under
        ex, ey, ez = 42.5, 18.8, 7.8
        d = np.sqrt((x - ex) ** 2 + (Y - s * ey) ** 2 + (z - ez) ** 2)
        m.fill(d < 5.8, RIM)
        fore = (x - ex) * 0.75 + (Y * s - ey) * 0.75 + (z - ez) * 0.35   # the side it looks out of
        if shut:
            m.fill((d < 5.8) & (np.abs(z - ez) < 0.5) & (fore > 0), SAP2)
        else:
            m.fill((d < 6.1) & (fore > 2.6), SAP)
            m.fill((d < 6.4) & (fore > 2.6) & (np.abs((x - ex) - (Y * s - ey)) < 1.1), RIM)
        for k in range(4):                                               # fleshy points along its cheek
            m.bar((26 - k * 7 - HX, s * (26 - 0.6 * k), HZ - 1), (22 - k * 7 - HX, s * (31.0 - 0.6 * k), HZ - 4), 2.6, HIDE2, r2=0.6)
        m.dot(63 - HX, s * 3.6, HZ + 4.2, RIM, 1.7)                      # nostrils
    # the roof of the mouth, and the cutting edge round it
    inside = on & (np.abs(Y) < w - 4.0) & (x > 8) & (x < 61)
    m.fill(inside & (zz < -lo * 0.30), 0)
    roof = inside & (zz < 0.5) & (m.g > 0)
    m.fill(roof, GUM)
    m.fill(roof & (np.abs(Y) < 4.5) & (x < 34), SAP2)
    m.fill(roof & (np.abs(Y) < 2.2) & (x < 30), SAP)
    return m


JX = 28.0


def jaw():
    """The lower jaw: a scoop with a cutting edge of bone and a point that
    shuts inside the hook. Its hinge is at x = -JX, z = 12."""
    m = V.Model(64, 62, 32)
    X, Y, Z = m._grid()
    x = X + JX
    t = np.clip(x / 53, 0, 1)
    w = np.interp(t, (0, 0.15, 0.35, 0.6, 0.85, 1), (20, 25, 24.5, 18.5, 10.5, 2.5))
    top = 15.5 + 1.0 * t + 5.0 * np.clip((t - 0.84) / 0.16, 0, 1)
    low = np.interp(t, (0, 0.3, 0.8, 1), (4.5, 4.5, 8.0, 12.5))
    on = (np.abs(Y) < w) & (Z < top) & (Z > low + 7.0 * (np.abs(Y) / w) ** 2.6) & (x > -5) & (x < 53)
    n = noise3(m.g.shape, 8, 111)
    streaks(m, on, np.sin(np.abs(Y) * 0.7 + t * 3) + (n - 0.5) * 1.7)
    floor = on & (np.abs(Y) < w - 3.4) & (Z > top - 3.5) & (x < 46)
    m.fill(floor & (Z > top - 2.5), 0)
    m.fill(floor & (Z <= top - 2.5), GUM)
    lip = 36 + 3.0 * np.cos(Y * 0.35)
    m.fill(on & (x > lip) & (m.g != V.M[GUM]), BONE)
    m.fill(on & (x > lip - 2) & (x <= lip) & (m.g != V.M[GUM]), RIM)
    m.fill(on & (np.abs(Y) > w - 3.4) & (Z > top - 3.0), BONE)
    tube(m, [(-JX + 6, 0, 13), (-JX + 20, 0, 15.5), (-JX + 36, 0, 14.5)], [7.5, 7.0, 2.6], GUM, n=16)
    m.fill((m.g == V.M[GUM]) & (np.abs(Y) < 1.0) & (Z > 16), SAP2)
    for s in (-1, 1):                                                    # chin barbels
        for k in range(4):
            m.bar((8 + k * 8 - JX, s * (17 - k * 2.6), 7 + k * 0.5), (5 + k * 8 - JX, s * (20 - k * 2.6), 1.5), 2.2, HIDE2, r2=0.6)
    return m


def mask(state=0):
    """The brow: three long plates of bone and stone laid back over the skull
    like a crest, their edges running out to points. x = 0 at the neck joint."""
    m = V.Model(86, 68, 36)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 10, 121)
    B = np.abs(Y)
    for k, (x0, x1, w0, w1, z0, z1) in enumerate(((-24, 10, 19, 31, 15.5, 23), (-9, 25, 13.5, 24, 14.5, 19.5), (8, 41, 5.0, 14.5, 9.0, 15.5))):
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
            g = (X < 4) & (X > rear + 5) & (B < w - 5) & (Z >= z - 0.4) & (Z < z + 1.1 + 2.0 * np.random.default_rng(5).random(m.g.shape[:2])[:, :, None] ** 2) & (n > 0.42)
            turf(m, g, 125)
    if state:                                                            # split: the front plate gone, cracks shining in the rest
        cut = 6 + 9 * noise3(m.g.shape, 7, 131) + 0.3 * B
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
    m = V.Model(78, 62, 36)
    y0 = -22.0
    pts = [(-22, y0, 13), (-27, y0 + 14, 14.5), (-20, y0 + 30, 13.5), (0, y0 + 40, 11), (20, y0 + 38, 12), (35, y0 + 28, 20)]
    rs = [11.5, 10.8, 9.0, 6.8, 4.2, 0.8]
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
            v = np.array((math.cos(k * 1.3) * 5.0, 0, math.sin(k * 1.3) * 5.0))
            m.bar(q[last - 1] + v, q[last - 1] + v + (2.5, 5 + k % 3 * 2, 0), 1.7, BONE, r2=0.5)
        m.bar(q[last - 2], q[last] + (0.4, 1.0, 0), 5.6, SAP2)
        m.bar(q[last - 1], q[last] + (0.6, 1.8, 0), 3.8, SAP)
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


def plate(torn):
    """A great scute on the spine, bedded in the turf: a keel down its middle
    that ends in a point behind, a ring a year, worn pale at the edge. Broken,
    only its rim is left, round a hollow with sap in it. Turf line at z = 6."""
    m = V.Model(56, 48, 26)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 9, 151)
    u = np.clip((X + 23) / 44.0, 0, 1)                                   # 0 at the point behind, 1 at its front edge
    wide = 16.5 * np.minimum(1.0, 1.55 * u ** 0.85) * np.sqrt(np.clip(1 - np.clip((u - 0.80) / 0.20, 0, 1) ** 3 * 0.55, 0, 1)) + 0.9 * np.sin(X * 0.9)
    d = np.maximum(np.abs(Y) / np.maximum(wide, 0.01), 0)                 # 0 on the keel, 1 at the edge
    keel = np.exp(-(Y / (2.6 + 0.05 * np.abs(X))) ** 2)
    fall = np.clip((19 - X) / 38.0, 0, 1)                                # it climbs towards its point
    top = 7.0 + 5.5 * np.sqrt(np.clip(1 - d ** 2.4, 0, 1)) + (2.0 + 5.0 * fall) * keel + 0.8 * (n - 0.5)
    on = np.broadcast_to((d < 1) & (X > -23) & (X < 21), m.g.shape) & (Z < top) & (Z >= 0)
    r = np.sqrt(((X + 8) / 32.0) ** 2 + (Y / 18.5) ** 2) + 0.05 * (n - 0.5)     # rings from the point
    skin_ = on & (Z > top - 2.2)
    m.fill(on, HIDE)
    m.fill(skin_, PLATE)
    m.fill(skin_ & (np.sin(r * 30) > 0.5), HIDE2)
    m.fill(skin_ & np.broadcast_to((d > 0.86) & (n > 0.34), on.shape), BONE)
    m.fill(skin_ & np.broadcast_to(keel > 0.72, on.shape), BONE)
    m.fill(skin_ & np.broadcast_to((keel > 0.45) & (keel < 0.62), on.shape), RIM)
    if torn:
        jag = np.sqrt((X / 17.0) ** 2 + (Y / 13.0) ** 2) + (noise3(m.g.shape, 6, 153)[:, :, :1] - 0.5) * 0.55
        hole = np.broadcast_to(jag < 0.92, on.shape)
        bowl = 3.0 + 4.0 * np.clip(jag, 0, 1) ** 2
        m.fill(on & hole & (Z > bowl), 0)
        raw = on & hole & (Z > bowl - 2.4) & (Z <= bowl)
        m.fill(raw, SKIN)
        m.fill(raw & (noise3(m.g.shape, 5, 154) > 0.6), GUM)
        veins(m, raw, 155, 2.6, 9)
        m.fill(on & np.broadcast_to((jag >= 0.92) & (jag < 1.02), on.shape) & (m.g > 0), BONE)
    rg = np.random.default_rng(156)
    for _ in range(64):                                                  # grass up against it
        a = rg.uniform(0, 2 * math.pi)
        x, y = 1 + 21.5 * math.cos(a), 16.5 * math.sin(a) * (0.75 + 0.25 * math.cos(a))
        m.bar((x, y, 2), (x + rg.uniform(-2, 2), y + rg.uniform(-1, 1), rg.uniform(7, 11)), 1.0, (G1, G2, G3, TIP)[rg.integers(4)], r2=0.4)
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
            turf(m, grass, 168, True)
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


def bank(k, land=True):
    """Turf banked up against it while it sleeps, one length of the ring."""
    m = V.Model(66, 40, 22)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 13, 191 + k)[:, :, :1]
    r = np.random.default_rng(193 + k).random(m.g.shape[:2])[:, :, None]
    d = np.sqrt((X / 30.0) ** 2 + ((Y - 3 * np.sin(X * 0.1 + k)) / 15.0) ** 2) + (n - 0.5) * 0.45
    h = 14.0 * np.clip(1 - np.maximum(d, 0) ** 1.7, 0, 1) * (0.7 + 0.6 * n) + 1.6 * r * (d < 0.96)
    on = np.broadcast_to((Z < h) & (h > 0.7), m.g.shape)
    turf(m, on, 195 + k, land)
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
    turf(m, on & out & (Z > h - 1.6), 205, True)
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
    m.fill(on, LAND[2])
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


def pool(k):
    """Sap it has spat, lying in the grass: a dark skin sets round the rim and
    in rafts over it, what is still hot shows between them and bubbles."""
    m = V.Model(82, 72, 10)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 11, 140 + k)
    fine = noise3(m.g.shape, 4.0, 150 + k)
    r = np.sqrt((X / 35.0) ** 2 + (Y / 30.0) ** 2) + (n - 0.5) * 0.62
    m.fill((Z < 2.6 - 1.6 * np.clip(r, 0, 1)) & (r < 0.92), HIDE2)
    m.fill((Z < 3.0) & (r < 0.84) & (r > 0.70), HIDE)                    # the lip it has set into
    m.fill((Z < 2.0) & (r < 0.74), SAP2)
    raft = noise3(m.g.shape, 7.5, 160 + k)
    m.fill((Z < 2.0) & (r < 0.62) & (np.abs(raft - 0.5) < 0.045), SAP)   # hottest along the cracks
    m.fill((Z < 3.0) & (r < 0.70) & (raft > 0.60) & (fine > 0.36), SKIN)
    rng = np.random.default_rng(170 + k)
    for i in range(7):
        a, q = rng.uniform(0, math.tau), rng.uniform(0.05, 0.5)
        x, y, w = math.cos(a) * q * 35, math.sin(a) * q * 30, rng.uniform(2.2, 4.2)
        d = np.sqrt((X - x) ** 2 + (Y - y) ** 2 + ((Z - 1.5) * 1.1) ** 2)
        m.fill(d < w, SAP2)
        m.fill((d < w) & (Z > 1.5 + w * 0.45), SAP)
    return m


def blob():
    """... and on its way there: a lump of it, half set, a string of drops behind."""
    m = V.Model(46, 26, 26)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5.0, 181)
    r = np.sqrt(((X - 8) / 11.5) ** 2 + (Y / 9.5) ** 2 + ((Z - 12.5) / 9.5) ** 2) + (n - 0.5) * 0.5
    m.fill(r < 0.86, SAP2)
    m.fill((r < 0.86) & (n > 0.62), SKIN)
    m.fill((r < 0.86) & (np.abs(n - 0.46) < 0.05), SAP)
    tube(m, [(0, 0, 12.5), (-9, 1, 13.5), (-17, -1, 12)], [5.0, 2.8, 0.9], SAP2, n=14)
    for x, y, z, w in ((-19, 2, 14, 1.7), (-12, -5, 9, 1.5), (-15, 4, 16, 1.2)):
        m.fill((X - x) ** 2 + (Y - y) ** 2 + (Z - z) ** 2 < w * w, SAP)
    return m


PARTS = {"core": core, "chest": lambda: barrel(True), "rump": lambda: barrel(False), "thigh": thigh, "shin": shin, "shin_f": lambda: shin(1), "shin_x": lambda: shin(2), "foot": foot,
         "neck": neck, "tail": tail, "tuft": tuft, "head": head, "head_s": lambda: head(True), "jaw": jaw, "mask": mask, "mask_x": lambda: mask(1), "horn": horn, "horn_x": lambda: horn(True),
         "print": foot_mark, "scar": scar, "wreck": wreck, "post": post, "post_x": lambda: post(1), "sap": sap, "blob": blob, "pool_0": lambda: pool(0), "pool_1": lambda: pool(1)}
for _s in SECT:
    PARTS["shell_" + _s] = lambda s=_s: shell(s)
    PARTS["shell_%s_x" % _s] = lambda s=_s: shell(s, True)
    PARTS["ground_" + _s] = lambda s=_s: ground(s)
    PARTS["ground_%s_x" % _s] = lambda s=_s: ground(s, True)
for _k in range(2):
    PARTS["fin_%d" % _k] = lambda k=_k: fin(k)
    PARTS["boulder_%d" % _k] = lambda k=_k: boulder(k)
    PARTS["bed_%d" % _k] = lambda k=_k: bed(k)
    for _s, _n in enumerate(("", "_c", "_r")):
        PARTS["crag_%d%s" % (_k, _n)] = lambda k=_k, s=_s: crag(k, s)
PARTS.update({"turf_%d" % k: (lambda k=k: chunk(k)) for k in range(4)})
PARTS.update({"bank_%d" % k: (lambda k=k: bank(k)) for k in range(3)})
GREEN = {"leaf1": "banner", "leaf2": "atlas_green2", "leaf3": "hb_turf", "ter_tip": "hb_tip", "ter_grass1": "hb_turf", "ter_grass2": "banner", "ter_grass3": "st_moss3",
         "pine1": "atlas_green2", "pine2": "atlas_green2"}


def green(m):
    """A plant of the country's, in the beast's own green."""
    g = m.g.copy()
    for a, b in GREEN.items():
        m.g[g == V.M[a]] = V.M[b]
    return m


PARTS.update({"plate": lambda: plate(False), "plate_x": lambda: plate(True)})
PARTS.update({"tree": lambda: green(flora.acacia()), "bush": lambda: green(nature.bush(0)), "bush_v2": lambda: green(nature.bush(1))})
PARTS.update({"knoll_%d" % k: (lambda k=k: bank(k, False)) for k in range(3)})
PARTS.update({"chip_%d" % k: (lambda k=k: chip(k)) for k in range(3)})
STANDS = ("tree", "bush", "crag", "boulder", "bank", "knoll", "bed", "print", "scar", "wreck", "post", "sap", "pool", "turf", "chip")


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
