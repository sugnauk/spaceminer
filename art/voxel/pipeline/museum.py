"""Galaxy at Large: MUSEUM kit (stations/museum.gd), the hall at your home
base that shows what you have found.

Run from the repo root:
    python3 art/voxel/pipeline/museum.py [names...] [--fast]

World voxels at twice the detail (finer.py): a floor tile is 16 x 16, x =
east, +y = NORTH, z = up; the camera sees tops and SOUTH faces.

Every room piece is built once per look (STYLES), as vx_mu_<look>_<piece>:
floor, inlay (a brass line's crossing), wall (north, 30 high), wall_pic (with
a picture lamp), low (south), side; stage (the skeleton's), case (a table
case), steps_ore and steps_ship (stepped displays against a wall), pillar,
bench, desk (the curator's), frames (cards on the wall), stand.

vx_mu_bone_<n>   the leviathan's skeleton in SECTIONS parts, west to east, all
                 with the same middle, so the game puts them at one point
vx_mu_ore_<n>    a specimen of raw ore n (RES in content.json) on its block
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
K = finer.K

STYLES = {
    # pale stone and oak
    "day": dict(floor="ivory", floor2="atlas_cream", joint="ivory2", line="brass", wall="helix_white", wall2="helix_white2", foot="wood_warm", rail="wood_warm2",
                case="helix_white", case2="helix_white2", top="wood_warm", bed="fabric_oat", edge="brass", stage="helix_white2", stage2="ivory", sand="ter_basalt", lamp="lamp_white"),
    # black stone and brass
    "night": dict(floor="ter_basalt", floor2="gunmetal", joint="gunmetal2", line="brass", wall="corv_navy", wall2="corv_navy2", foot="umbra_black", rail="brass",
                  case="gunmetal2", case2="umbra_black", top="umbra_black", bed="corv_navy", edge="brass", stage="umbra_black", stage2="gunmetal2", sand="ter_basalt", lamp="lamp_amber"),
    # parquet, green walls and dark wood
    "old": dict(floor="wood_warm", floor2="ochre2", joint="wood_warm2", line="brass", wall="atlas_green2", wall2="atlas_green", foot="wood_warm2", rail="brass",
                case="wood_warm2", case2="bark", top="wood_warm", bed="red2", edge="brass", stage="wood_warm2", stage2="bark", sand="ter_basalt", lamp="lamp_amber"),
}


def floor(s, k=0):
    m = V.Model(32, 32, 3)
    m.extra["fine"] = 0.5
    X, Y, _ = np.broadcast_arrays(*m._grid())
    x, y = X[:, :, 0], Y[:, :, 0]
    top = np.full(x.shape, M[s["floor"]])
    if s["floor"] == "wood_warm":                        # herringbone parquet
        u, v = np.floor((x + 16) / 4).astype(int), np.floor((y + 16) / 4).astype(int)
        across = ((u - v) % 4) < 2
        plank = np.where(across, v * 3 + (u - v) // 4, u * 5 + (u - v) // 4)
        top = np.where(plank % 3 == 0, M[s["floor2"]], top)
        seam = np.where(across, (y % 4) < 1, (x % 4) < 1)
        top = np.where(seam, M[s["joint"]], top)
    else:                                                # one slab a tile
        rnd = np.random.default_rng(5 + k)
        n = finer.noise3((32, 32, 1), 7.0, 5 + k)[:, :, 0]
        top = np.where(n > 0.66, M[s["floor2"]], top)
        for _ in range(1 + k):                           # a vein or two through the stone
            a, b = rnd.uniform(-14, 14), rnd.uniform(-0.9, 0.9)
            top = np.where(np.abs(y - a - b * x - 1.6 * np.sin(x * 0.35 + a)) < 0.6, M[s["joint"]], top)
        top = np.where((x < -15) | (y < -15), M[s["joint"]], top)
    m.g[:, :, :2] = M[s["joint"]]
    m.g[:, :, 2] = top
    m.g[:, :, 1] = top
    return m


def inlay(s, kind):
    """The brass line round the hall's middle: h, v, or a corner (ne nw se sw)."""
    m = floor(s, 0)
    X, Y, _ = np.broadcast_arrays(*m._grid())
    x, y = X[:, :, 0], Y[:, :, 0]
    e, w = kind in ("h", "ne", "se"), kind in ("h", "nw", "sw")
    n, t = kind in ("v", "ne", "nw"), kind in ("v", "se", "sw")
    on = np.zeros(x.shape, bool)
    for o in (0, 5):
        a = np.abs(np.abs(y) - o) < (1.6 if o == 0 else 0.6)
        b = np.abs(np.abs(x) - o) < (1.6 if o == 0 else 0.6)
        if kind == "h":
            on |= a
        elif kind == "v":
            on |= b
        else:
            sx, sy = (1 if e else -1), (1 if n else -1)
            for q in ((0,) if o == 0 else (-5, 5)):
                th = 1.6 if o == 0 else 0.6
                on |= (np.abs(y * sy - q) < th) & (x * sx > q - th)
                on |= (np.abs(x * sx - q) < th) & (y * sy > q - th)
    m.g[on, 2] = M[s["line"]]
    return m


def wall(s, pic=False, look=0):
    m = finer.Model(16, 10, 34)
    m.soft = False
    m.box(-8, 0, 0, 8, 5, 32, s["wall2"])
    m.box(-8, -1, 0, 8, 0, 32, s["wall"])
    m.box(-8, -2, 0, 8, 0, 7, s["foot"])                 # the foot, panelled
    m.box(-7, -2.5, 1.5, 7, -2, 5.5, s["rail"] if s["rail"] != "brass" else s["foot"])
    m.box(-6.5, -2.5, 2, 6.5, -2, 5, s["foot"])
    m.box(-8, -2.5, 7, 8, 0, 8, s["rail"])               # the rail on it
    m.box(-8, -2, 27, 8, 0, 28, s["edge"])               # picture rail
    m.box(-8, -3, 28, 8, 5, 32, s["wall2"])              # cornice
    m.box(-8, -3.5, 30, 8, 5, 31, s["wall"])
    m.box(-8, -3.5, 31.5, 8, 5, 32, s["edge"])
    m.box(-8, -2.5, 28.5, 8, -2, 29, s["lamp"])          # light washing down the wall
    m.box(-8, -1.5, 8, -7.5, 0, 27, s["wall2"])          # the panel's edge
    m.box(7.5, -1.5, 8, 8, 0, 27, s["wall2"])
    if pic:
        m.box(-3, -5, 25.5, 3, -3.5, 26.5, s["edge"])
        m.box(-2.5, -4.5, 25, 2.5, -3.5, 25.5, "lamp_amber")
        m.bar((0, -1, 27), (0, -4, 26.2), 0.5, s["edge"])
    return m


def low(s):
    m = finer.Model(16, 6, 10)
    m.soft = False
    m.box(-8, -3, 0, 8, 3, 7, s["foot"])
    m.box(-8, -3, 7, 8, 3, 8, s["wall"])
    m.box(-8, -3, 2, 8, -2.5, 2.5, s["edge"])
    m.box(-8, 2.5, 8, 8, 3, 8.5, s["edge"])
    return m


def side(s):
    m = finer.Model(6, 16, 10)
    m.soft = False
    m.box(-3, -8, 0, 3, 8, 7, s["foot"])
    m.box(-3, -8, 7, 3, 8, 8, s["wall"])
    m.box(2.5, -8, 8, 3, 8, 8.5, s["edge"])
    return m


def pill(m, w, d):
    """Columns of a stadium w x d."""
    X, Y = K.xy(m)
    h = (w - d) / 2.0
    return lambda g=0.0: np.hypot(X - np.clip(X, -h, h), Y) <= d / 2.0 - g


STAGE = (188, 66)


def stage(s, part):
    """The skeleton's stage: a long low stadium of stone with a bed of sand the
    beast was dug out of, a brass rope round it. In three parts across."""
    w, d = STAGE
    m = finer.Model(w, d, 14)
    p = pill(m, w, d)
    m.col(p(0), 0, 3, s["stage"])
    m.col(p(0) & ~p(0.6), 1.5, 2.2, s["lamp"])
    m.col(p(2), 3, 5, s["stage2"])
    m.col(p(2) & ~p(3), 4.5, 5, s["edge"])
    X, Y = K.xy(m)
    n = finer.noise3((m.sx, m.sy, 1), 26.0, 3)[:, :, 0] + 0.35 * finer.noise3((m.sx, m.sy, 1), 9.0, 4)[:, :, 0]
    rise = np.clip(5.5 - np.maximum(0, 0), 0, 9) + 2.6 * n * np.clip((d / 2 - 4 - np.hypot(X - np.clip(X, -(w - d) / 2, (w - d) / 2), Y)) / 7.0, 0, 1)
    m.col(p(4), 4.5, rise, s["sand"])
    rnd = random.Random(8)
    for _ in range(46):                                  # stones and shards in the bed
        a, b = rnd.uniform(-w / 2 + 8, w / 2 - 8), rnd.uniform(-d / 2 + 7, d / 2 - 7)
        r = rnd.uniform(0.7, 1.9)
        m.dot(a, b, 6.6, rnd.choice(["ter_rego2", "rock2", "rock3"]), r)
    for i in range(18):                                  # posts and rope
        u = i / 18.0 * (2 * (w - d) + math.pi * d)
        h = (w - d)
        r = d / 2 - 1.4
        if u < h:
            x, y = -h / 2 + u, -r
        elif u < h + math.pi * d / 2:
            a = (u - h) / (d / 2)
            x, y = h / 2 + r * math.sin(a), -r * math.cos(a)
        elif u < 2 * h + math.pi * d / 2:
            x, y = h / 2 - (u - h - math.pi * d / 2), r
        else:
            a = (u - 2 * h - math.pi * d / 2) / (d / 2)
            x, y = -h / 2 - r * math.sin(a), r * math.cos(a)
        m.bar((x, y, 3), (x, y, 8.6), 0.55, s["edge"])
        m.dot(x, y, 9.2, "gold", 0.95)
    # a plate on the front
    m.box(-15, -d / 2 - 0.0, 0.5, 15, -d / 2 + 2.4, 5.5, "brass")
    m.box(-14, -d / 2 - 0.0, 1.2, 14, -d / 2 + 0.6, 4.8, "gold2")
    return cut(m, part, 3)


def cut(m, part, n):
    """Keep one of n slices across, in place."""
    e = np.linspace(0, m.sx, n + 1).astype(int)
    a, b = max(0, e[part] - 1), min(m.sx, e[part + 1] + 1)      # one cell over its neighbours, so no seam shows
    a -= (b - a) % 2
    out = finer.Model((b - a) / 2, m.sy / 2, m.sz / 2)
    out.g = m.g[a:b].copy()
    out.soft = False
    out.extra["mid"] = (a + b) / 4.0 - m.sx / 4.0         # its middle, voxels east of the whole's
    return out


def case(s):
    """A table case: a lit bed under a brass frame."""
    m = finer.Model(36, 20, 26)
    m.block(-17, -9, 0, 17, 9, 1.5, s["case2"], 1)
    m.block(-16, -8, 1.5, 16, 8, 8, s["case"], 1)
    m.box(-14, -8.5, 3, 14, -8, 6.5, s["case2"])
    m.box(-5, -8.8, 3.8, 5, -8.2, 5.8, "brass")
    m.block(-17, -9, 8, 17, 9, 10, s["top"], 1)
    m.box(-15.5, -7.5, 9.5, 15.5, 7.5, 10.5, s["bed"])
    m.box(-15.5, 6.8, 10, 15.5, 7.5, 10.5, s["lamp"])
    for x in (-16, 16):
        for y in (-8, 8):
            m.bar((x, y, 10), (x, y, 22), 0.5, s["edge"])
        m.bar((x, -8, 22), (x, 8, 22), 0.5, s["edge"])
    for y in (-8, 8):
        m.bar((-16, y, 22), (16, y, 22), 0.5, s["edge"])
    return m


STEP_Z = (6, 12, 18)
STEP_Y = (-9, -1, 7)


def steps(s, w):
    """Three broad steps against a wall, a line of light under each lip."""
    m = finer.Model(w, 28, 24)
    m.soft = False
    for (y, z) in zip(STEP_Y, STEP_Z):
        m.box(-w / 2, y - 4, 0, w / 2, 13, z, s["case"])
        m.box(-w / 2, y - 4, z - 1.5, w / 2, y - 3.5, z - 1, s["lamp"])
        m.box(-w / 2, y - 4, z - 0.5, w / 2, 13, z, s["top"])
        m.box(-w / 2, y - 4, z - 0.5, w / 2, y - 3.5, z, s["edge"])
        m.box(-w / 2 + 1, y - 3, z - 0.5, w / 2 - 1, y + 3.5, z, s["bed"])
    for x in (-w / 2, w / 2 - 1.5):
        for (y, z) in zip(STEP_Y, STEP_Z):
            m.box(x, y - 4, 0, x + 1.5, y + 4, z + 1, s["case2"])
    return m


def bench(s):
    m = finer.Model(36, 12, 9)
    m.block(-17, -5, 5, 17, 5, 7.5, "fabric_oat" if s is not STYLES["old"] else "red2", 2)
    for x in (-10, 0, 10):
        m.dot(x, 0, 7.5, s["edge"], 0.6)
    m.block(-16, -4, 3.5, 16, 4, 5, s["top"], 1)
    for x in (-13, 13):
        m.box(x - 1, -4, 0, x + 1, 4, 4, s["edge"])
    return m


def desk(s):
    """The curator's desk: a curved front, a lamp, a guest book, tickets."""
    m = finer.Model(52, 26, 24)
    X, Y = K.xy(m)
    r = np.hypot(X, (Y - 20) * 1.0)
    on = (r < 31) & (r > 21) & (Y < 8) & (np.abs(X) < 24)
    m.col(on, 0, 12, s["case"])
    m.col(on & (r > 30.2), 0, 12, s["foot"])
    m.col(on & (r > 30.4), 5.5, 6.2, s["edge"])
    m.col((r < 32) & (r > 20.5) & (Y < 9) & (np.abs(X) < 25), 12, 13.5, s["top"])
    m.col((r < 32) & (r > 31.4) & (Y < 9) & (np.abs(X) < 25), 12.4, 13, s["edge"])
    m.box(-5, -8, 13.5, 5, -3, 14.5, "red2")              # the guest book, open
    m.box(-4.5, -7.6, 14, 4.5, -3.4, 15, "ivory")
    m.box(-0.2, -7.6, 14.5, 0.3, -3.4, 15, "ivory2")
    for i in range(4):
        m.box(1, -7 + i, 14.5, 4, -6.6 + i, 15, "gunmetal")
    m.bar((13, -4, 13.5), (13, -4, 21), 0.6, "brass")
    m.bar((13, -4, 21), (13, -4, 23.4), 3.4, "atlas_green", 1.6)
    m.bar((13, -4, 20.4), (13, -4, 20.9), 2.6, "lamp_amber")
    for i, c in enumerate(("teal2", "orange", "gold")):    # leaflets
        m.box(-17 + i * 3, -5 + i * 0.9, 13.5, -14.6 + i * 3, -3 + i * 0.9, 15.5 + i % 2, c)
    return m


def pillar(s):
    m = finer.Model(16, 16, 40)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    m.col(r < 7.5, 0, 2, s["foot"])
    m.col(r < 6.6, 2, 4, s["edge"])
    a = np.arctan2(Y, X)
    m.col(r < 5.2 + 0.4 * np.cos(a * 12), 4, 35, s["wall"])
    m.col(r < 6.4, 35, 36.5, s["edge"])
    m.col(r < 7.5, 36.5, 39, s["wall2"])
    m.col((r < 7) & (r > 5.9), 34.4, 35, "lamp_amber")
    return m


def stand(s):
    """A round stand, 9 high, a light under its lip."""
    m = finer.Model(20, 20, 10)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    m.col(r < 9.5, 0, 1.5, s["case2"])
    m.col(r < 7.8, 1.5, 8, s["case"])
    m.col(r < 8.2, 7, 7.5, s["lamp"])
    m.col(r < 9.3, 7.5, 9, s["top"])
    m.col((r < 9.3) & (r > 8.7), 8, 8.5, s["edge"])
    m.box(-3.5, -8.6, 3, 3.5, -7, 5.5, "brass")
    return m


def frames(s):
    """Seven playing cards in a long frame."""
    m = finer.Model(60, 5, 22)
    m.soft = False
    m.box(-30, 0, 0, 30, 2, 21, s["rail"] if s["rail"] != "brass" else s["foot"])
    m.box(-29, -0.5, 1, 29, 0, 20, s["edge"])
    m.box(-28.3, -1, 1.7, 28.3, 0, 19.3, 0)
    m.box(-28.3, 0, 1.7, 28.3, 0.5, 19.3, s["bed"])
    cards = [("red", "gold"), ("corv_navy", "cyan"), ("ivory", "red"), ("teal2", "ivory"), ("gold2", "ivory"), ("umbra_violet", "gold"), ("ivory", "corv_navy")]
    for i, (a, b) in enumerate(cards):
        x = -24 + i * 8
        m.box(x - 3, -0.5, 5, x + 3, 0.5, 15.5, "ivory")
        m.box(x - 2.5, -0.5, 5.5, x + 2.5, 0, 15, a)
        m.box(x - 0.5, -0.5, 7, x + 0.5, 0, 14, b)            # a ship, nose up
        m.box(x - 1.5, -0.5, 7.5, x + 1.5, 0, 9.5, b)
        m.box(x - 2, -0.5, 13.5, x - 1.5, 0, 14.5, b)
    return m


# ------------------------------------------------------------ the leviathan

SECTIONS = 5
BONES = ("ivory", "ivory2", "fabric_oat2")


def skeleton():
    """An old sea beast swimming west over the sand: a long jaw full of teeth,
    a rib cage you could walk in, four paddles, a tail that sweeps round."""
    m = finer.Model(178, 78, 52)
    m.soft = False
    A, B, C = BONES

    def spine(t):                                        # 0 at the skull, 1 at the tail's tip
        x = -46 + 122 * t
        y = 5.0 * math.sin(t * 5.0) + (0 if t < 0.6 else -34 * (t - 0.6) ** 1.7)
        z = 31 + 8.5 * math.sin(min(t, 0.62) / 0.62 * math.pi) - 24 * max(0.0, t - 0.52) ** 1.15
        return np.array((x, y, z))

    n = 46
    for i in range(n):
        t = i / (n - 1.0)
        p, q = spine(t), spine(min(1.0, t + 0.004)) - spine(max(0.0, t - 0.004))
        q = q / np.linalg.norm(q)
        lat = np.array((-q[1], q[0], 0.0))
        k = (1.0 if t < 0.55 else 1.0 - (t - 0.55) * 1.75) * (0.72 + 0.28 * min(1, t * 6))
        k = max(k, 0.24)
        m.bar(p - q * 1.0, p + q * 1.0, 2.2 * k + 0.25, A)                      # the vertebra
        m.bar(p - q * 0.2, p + q * 0.2, 2.6 * k + 0.25, B)
        if i % 1 == 0 and t < 0.95:
            h = (7.0 if 0.08 < t < 0.5 else 4.2) * k
            m.bar(p, p + np.array((1.3 * k, 0, h + 1.5 * k)), 0.95 * k, A, 0.5)   # its spine
            for sgn in (-1, 1):
                m.bar(p, p + lat * sgn * 4.6 * k, 0.8 * k, B, 0.45)
    # ribs
    for i in range(13):
        t = 0.13 + i * 0.030
        p = spine(t)
        big = math.sin((i + 1.6) / 14.6 * math.pi) ** 0.6
        for sgn in (-1, 1):
            pts = []
            for a in np.linspace(0, 1, 12):
                th = a * 2.55
                pts.append(p + np.array((3.5 * a + 0.5, sgn * 14.5 * big * math.sin(th), -13.0 * big * (1 - math.cos(th)))))
            for j, (a, b) in enumerate(zip(pts, pts[1:])):
                m.bar(a, b, 1.25 - j * 0.055, A if j % 5 else B, 1.2 - j * 0.055)
    # paddles
    for (t, size, back) in ((0.17, 1.0, 9), (0.56, 0.74, 7)):
        p = spine(t)
        for sgn in (-1, 1):
            sh = p + np.array((0, sgn * 7, -9 * size))
            m.bar(p + np.array((0, sgn * 2, -2)), sh, 2.0 * size, B, 1.6 * size)
            el = sh + np.array((back * 0.6, sgn * 9, -4)) * size
            m.bar(sh, el, 2.2 * size, A, 1.8 * size)
            for f in range(5):
                d = np.array((0.50 + f * 0.17, sgn * (1.0 - f * 0.13), -0.27))
                d = d / np.linalg.norm(d)
                c = el + np.array((f * 1.1 - 2, 0, 0)) * size
                L = [15, 18, 17, 14, 10][f] * size
                at_ = 0.0
                while at_ < L:
                    seg = (4.2 - at_ * 0.08) * size
                    m.bar(c + d * at_, c + d * (at_ + seg - 1.2 * size), (1.15 - at_ * 0.03) * size, A if int(at_) % 2 else B)
                    at_ += seg
    # skull: a long wedge, hollow eyes, the jaw hanging open
    s0 = spine(0) + np.array((-1, 0, 0))
    X, Y, Z = m._grid()
    u = (s0[0] - X) / 38.0                               # 0 at the back, 1 at the snout
    on = (u >= 0) & (u <= 1)
    half = np.where(u < 0.32, 8.6 * np.sqrt(np.clip(u / 0.32 * 0.75 + 0.25, 0, 1)), 8.6 * (1 - np.clip((u - 0.32) / 0.68, 0, 1)) ** 0.8 * 0.74 + 2.3)
    roof = s0[2] + 5.0 - 7.5 * np.clip(u, 0, 1) ** 1.3 + 1.6 * np.exp(-((u - 0.3) / 0.12) ** 2)
    base = s0[2] - 2.6 - 2.6 * u
    y0 = Y - s0[1]
    dome = roof - (np.abs(y0) / np.maximum(half, 0.1)) ** 2.4 * 4.2
    m.fill(on & (np.abs(y0) < half) & (Z < dome) & (Z > base), A)
    m.fill(on & (np.abs(y0) < half) & (Z < dome) & (Z > base) & (np.abs(y0) < 0.6) & (u > 0.35), B)
    for sgn in (-1, 1):                                  # eyes, the openings behind them, nostrils
        for (uu, yy, r1, r2) in ((0.36, 5.4, 3.5, 2.5), (0.13, 4.3, 3.2, 2.1), (0.78, 2.4, 2.0, 0.9)):
            hole = ((X - (s0[0] - uu * 38)) / r1) ** 2 + ((y0 - sgn * yy) / r2) ** 2 < 1
            m.fill(hole & (Z > base + 1.4), 0)
            m.fill(hole & (Z > base) & (Z <= base + 1.4), "bark2", only_solid=True)
        m.bar((s0[0] - 0.52 * 38, s0[1] + sgn * 5.6, s0[2] - 3.4), (s0[0] - 0.04 * 38, s0[1] + sgn * 7.4, s0[2] - 1.4), 1.2, B)   # the cheek bone
        jaw0 = np.array((s0[0] - 1.0, s0[1] + sgn * 7.4, s0[2] - 4.5))
        jaw1 = np.array((s0[0] - 36.0, s0[1] + sgn * 1.8, s0[2] - 17.0))
        m.bar(jaw0 + np.array((0, 0, 3.5)), jaw0, 1.7, B)
        m.bar(jaw0, jaw1, 1.9, A, 1.4)
        for j in range(15):
            f = 0.2 + j * 0.055
            p = jaw0 + (jaw1 - jaw0) * f
            m.bar(p + np.array((0, 0, 1)), p + np.array((-0.6, 0, 4.4 - 1.4 * abs(f - 0.6) * 2)), 0.75, "helix_white", 0.3)
            uu = 0.40 + j * 0.041
            hw = (8.6 * (1 - (uu - 0.32) / 0.68) ** 0.8 * 0.74 + 2.3) - 0.7
            bz = s0[2] - 2.6 - 2.6 * uu
            if uu < 0.99:
                m.bar((s0[0] - uu * 38, s0[1] + sgn * hw, bz + 0.6), (s0[0] - uu * 38 - 0.4, s0[1] + sgn * hw, bz - 3.6), 0.8, "helix_white", 0.3)
    m.bar((s0[0] - 35.5, s0[1] - 1.8, s0[2] - 17), (s0[0] - 35.5, s0[1] + 1.8, s0[2] - 17), 1.5, A)
    # brass rods hold it up
    for t in (0.03, 0.2, 0.36, 0.52, 0.72, 0.9):
        p = spine(t)
        m.bar((p[0], p[1], 0), (p[0], p[1], p[2] - 1.5), 0.6, "brass", only_empty=True)
    return m


_skel = None


def bone(i):
    global _skel
    if _skel is None:
        _skel = skeleton()
    return cut(_skel, i, SECTIONS)


# ---------------------------------------------------------------- specimens

LOOK = {}                                                # raw ore -> (shape, main, light, dark)


def near(hexcol, dim=1.0):
    """The plain palette colour nearest to a hex one."""
    c = np.array([int(hexcol[i:i + 2], 16) for i in (1, 3, 5)]) * dim
    best, at = 1e9, 1
    for i in range(1, 184):
        n, h, glow = V.MATERIALS[i][0], V.MATERIALS[i][1], V.MATERIALS[i][2]
        if glow or n.startswith(("orange", "liq", "fire", "jet", "vap")) or "halo" in n or "ring" in n:
            continue
        q = np.array([int(h[j:j + 2], 16) for j in (1, 3, 5)])
        d = float((((q - c) * (0.8, 1.1, 0.8)) ** 2).sum())
        if d < best:
            best, at = d, i
    return at


CRYSTALS = {5, 9, 12, 26, 27, 28, 29, 31, 23, 25, 30}


def ore(i):
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/content.json")
    r = json.load(open(root))["RES"][i]
    col = r.get("col") or r.get("color")
    a, b, c = near(col), near(col, 0.7), near(col, 0.48)
    m = finer.Model(9, 9, 14)
    m.soft = False
    rnd = random.Random(40 + i)
    m.block(-3.5, -3, 0, 3.5, 3, 2, "umbra_black", 0.5)
    m.box(-2, -3.5, 0.5, 2, -3, 1.5, "brass")
    if i in CRYSTALS:
        for k in range(6):
            th = k * 1.05 + rnd.random()
            tilt = 0.0 if k == 0 else 0.45
            h = 9.0 if k == 0 else rnd.uniform(3.5, 6)
            d = np.array((math.cos(th) * tilt, math.sin(th) * tilt, 1.0))
            p = np.array((math.cos(th), math.sin(th), 0)) * (0 if k == 0 else 1.2) + (0, 0, 2)
            m.bar(p, p + d * h * 0.75, 1.3, [a, b, a, c, a, b][k])
            m.bar(p + d * h * 0.75, p + d * h, 1.3, "helix_white2" if k % 3 == 0 else a, 0.2)
    else:
        X, Y, Z = m._grid()
        n = finer.noise3((m.sx, m.sy, m.sz), 4.0, 70 + i)
        d = np.sqrt((X / 3.6) ** 2 + (Y / 3.0) ** 2 + ((Z - 4.8) / 3.5) ** 2) + (n - 0.5) * 0.75
        on = (d < 1) & (Z > 2)
        m.fill(on, "rock2")
        n2 = finer.noise3((m.sx, m.sy, m.sz), 2.6, 170 + i)
        m.fill(on & (n2 > 0.47), b)
        m.fill(on & (n2 > 0.56), a)
        m.fill(on & (n2 < 0.22), "rock1")
    return m


MODELS = {}
for _n, _s in STYLES.items():
    _p = "vx_mu_%s_" % _n
    MODELS.update({_p + "floor": lambda s=_s: floor(s), _p + "floor_v2": lambda s=_s: floor(s, 1), _p + "floor_v3": lambda s=_s: floor(s, 2)})
    for _k in ("h", "v", "ne", "nw", "se", "sw"):
        MODELS[_p + "inlay_" + _k] = lambda s=_s, k=_k: inlay(s, k)
    for _i in range(3):
        MODELS[_p + "stage_%d" % _i] = lambda s=_s, i=_i: stage(s, i)
    MODELS.update({_p + "wall": lambda s=_s: wall(s), _p + "wall_pic": lambda s=_s: wall(s, True), _p + "low": lambda s=_s: low(s), _p + "side": lambda s=_s: side(s),
                   _p + "case": lambda s=_s: case(s), _p + "steps": lambda s=_s: steps(s, 96), _p + "bench": lambda s=_s: bench(s), _p + "desk": lambda s=_s: desk(s),
                   _p + "stand": lambda s=_s: stand(s), _p + "pillar": lambda s=_s: pillar(s), _p + "frames": lambda s=_s: frames(s)})
for _i in range(SECTIONS):
    MODELS["vx_mu_bone_%d" % _i] = lambda i=_i: bone(i)
for _i in range(32):
    MODELS["vx_mu_ore_%d" % _i] = lambda i=_i: ore(i)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in MODELS:
        if want and not any(n.startswith(a if a.startswith("vx_") else "vx_mu_" + a) for a in want):
            continue
        mdl = MODELS[n]()
        man = mdl.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (mdl.sx, mdl.sy, mdl.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
