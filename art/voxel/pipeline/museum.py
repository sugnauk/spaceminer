"""Galaxy at Large: MUSEUM kit (stations/museum_hall.gd), the hall at your home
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

vx_mu_bone_<part>  the leviathan's skeleton in PARTS, each cut down to what it
                 fills; "mid" is where its middle is from the whole's, voxels
                 east and north. vx_mu_bone_rods_w, _e: the brass that holds it up
vx_mu_fossil_<k> small fossils out of the digs, on blocks
vx_mu_dug_<part>  the same part (or fossil) lying in the pit it is found in
vx_mu_pit_<0-3>  a dig on open ground: marked out, then opened layer by layer
vx_mu_flag_<fac>  a flag from a mothership you helped to bring down
vx_mu_card_<who> a Broadside rival's card in a brass frame, on the wall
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
    """A long picture frame for the rivals' cards (card())."""
    m = finer.Model(60, 5, 22)
    m.soft = False
    m.box(-30, 0, 0, 30, 2, 21, s["rail"] if s["rail"] != "brass" else s["foot"])
    m.box(-29, -0.5, 1, 29, 0, 20, s["edge"])
    m.box(-28.3, -1, 1.7, 28.3, 0, 19.3, 0)
    m.box(-28.3, 0, 1.7, 28.3, 0.5, 19.3, s["bed"])
    for x in range(-24, 25, 8):                          # a hook for each
        m.box(x - 0.5, -0.5, 16.5, x + 0.5, 0, 17, "brass")
    return m


# ------------------------------------------------------------ the leviathan

PARTS = ("ribs", "neck", "tail", "near_paddle", "hips", "far_paddle", "jaw", "tail_tip", "skull")
BONES = ("ivory", "ivory2", "fabric_oat2")


def skeleton(only=None):
    """An old sea beast swimming west over the sand: a long jaw full of teeth,
    a rib cage you could walk in, four paddles, a tail that sweeps round."""
    m = finer.Model(178, 78, 52)
    m.soft = False
    A, B, C = BONES

    def on_(part):
        return only is None or only == part

    def spine(t):                                        # 0 at the skull, 1 at the tail's tip
        x = -46 + 122 * t
        y = 5.0 * math.sin(t * 5.0) + (0 if t < 0.6 else -34 * (t - 0.6) ** 1.7)
        z = 31 + 8.5 * math.sin(min(t, 0.62) / 0.62 * math.pi) - 24 * max(0.0, t - 0.52) ** 1.15
        return np.array((x, y, z))

    n = 46
    for i in range(n):
        t = i / (n - 1.0)
        if not on_("neck" if t < 0.12 else "ribs" if t < 0.52 else "hips" if t < 0.63 else "tail" if t < 0.83 else "tail_tip"):
            continue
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
    for i in range(13 if on_("ribs") else 0):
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
            if not on_("hips" if t > 0.5 else "near_paddle" if sgn < 0 else "far_paddle"):
                continue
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
    if on_("skull"):
        m.fill(on & (np.abs(y0) < half) & (Z < dome) & (Z > base), A)
        m.fill(on & (np.abs(y0) < half) & (Z < dome) & (Z > base) & (np.abs(y0) < 0.6) & (u > 0.35), B)
    for sgn in (-1, 1):
        for (uu, yy, r1, r2) in ((0.36, 5.4, 3.5, 2.5), (0.13, 4.3, 3.2, 2.1), (0.78, 2.4, 2.0, 0.9)) if on_("skull") else ():
            # eyes, the openings behind them, nostrils
            hole = ((X - (s0[0] - uu * 38)) / r1) ** 2 + ((y0 - sgn * yy) / r2) ** 2 < 1
            m.fill(hole & (Z > base + 1.4), 0)
            m.fill(hole & (Z > base) & (Z <= base + 1.4), "bark2", only_solid=True)
        if on_("skull"):
            m.bar((s0[0] - 0.52 * 38, s0[1] + sgn * 5.6, s0[2] - 3.4), (s0[0] - 0.04 * 38, s0[1] + sgn * 7.4, s0[2] - 1.4), 1.2, B)   # the cheek bone
        jaw0 = np.array((s0[0] - 1.0, s0[1] + sgn * 7.4, s0[2] - 4.5))
        jaw1 = np.array((s0[0] - 36.0, s0[1] + sgn * 1.8, s0[2] - 17.0))
        if on_("jaw"):
            m.bar(jaw0 + np.array((0, 0, 3.5)), jaw0, 1.7, B)
            m.bar(jaw0, jaw1, 1.9, A, 1.4)
        for j in range(15):
            f = 0.2 + j * 0.055
            p = jaw0 + (jaw1 - jaw0) * f
            if on_("jaw"):
                m.bar(p + np.array((0, 0, 1)), p + np.array((-0.6, 0, 4.4 - 1.4 * abs(f - 0.6) * 2)), 0.75, "helix_white", 0.3)
            uu = 0.40 + j * 0.041
            hw = (8.6 * (1 - (uu - 0.32) / 0.68) ** 0.8 * 0.74 + 2.3) - 0.7
            bz = s0[2] - 2.6 - 2.6 * uu
            if uu < 0.99 and on_("skull"):
                m.bar((s0[0] - uu * 38, s0[1] + sgn * hw, bz + 0.6), (s0[0] - uu * 38 - 0.4, s0[1] + sgn * hw, bz - 3.6), 0.8, "helix_white", 0.3)
    if on_("jaw"):
        m.bar((s0[0] - 35.5, s0[1] - 1.8, s0[2] - 17), (s0[0] - 35.5, s0[1] + 1.8, s0[2] - 17), 1.5, A)
    # brass rods hold it up
    for t in (0.03, 0.2, 0.36, 0.52, 0.72, 0.9):
        if not on_("rods_w" if t < 0.5 else "rods_e"):
            continue
        p = spine(t)
        m.bar((p[0], p[1], 0), (p[0], p[1], p[2] - 1.5), 0.6, "brass", only_empty=True)
    return m


def bone(part):
    """One part, cut down to the cells it fills."""
    m = skeleton(part)
    f = m.g > 0
    xs, ys = np.nonzero(f.any((1, 2)))[0], np.nonzero(f.any((0, 2)))[0]
    lo = [max(0, int(q[0]) - 1) for q in (xs, ys)]
    hi = [int(q[-1]) + 2 for q in (xs, ys)]
    for i in range(2):                                   # an even number of cells keeps its middle on the grid
        hi[i] += (hi[i] - lo[i]) % 2
    out = finer.Model((hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2, m.sz / 2)
    piece = m.g[lo[0]:hi[0], lo[1]:hi[1]]
    out.g[:piece.shape[0], :piece.shape[1]] = piece
    out.soft = False
    out.extra["mid"] = [(lo[0] + hi[0] - m.sx) / 4.0, (lo[1] + hi[1] - m.sy) / 4.0]
    return out


def low_bone(part):
    """The same part lying down, for the pit it is found in."""
    m = bone(part)
    z0 = int(np.nonzero((m.g > 0).any((0, 1)))[0][0])
    m.g[:, :, :m.sz - z0] = m.g[:, :, z0:].copy()
    m.g[:, :, m.sz - z0:] = 0
    return m


def pit(k):
    """A dig: a string square and flags, then a hole with its spoil round it."""
    m = finer.Model(60, 46, 9)
    m.soft = False
    X, Y = K.xy(m)
    n = finer.noise3((m.sx, m.sy, 1), 5.0, 31)[:, :, 0]
    d = np.hypot(X / 25.0, Y / 18.0) + (n - 0.5) * 0.24
    if k > 0:
        m.col(d < 0.9, 0, 0.5, "ter_dirt2")
        if k > 1:
            m.col(d < 0.72, 0, 0.5, "bark2")
        if k > 2:
            m.col(d < 0.6, 0, 0.5, "umbra_black")
        ring = np.clip(1 - np.abs(d - 1.02) / 0.2, 0, 1)
        h = ring * (0.8 + 1.1 * k) * (0.6 + 0.8 * n)
        for z in range(9):
            m.col((h > z * 0.5) & (d > 0.84), z * 0.5, z * 0.5 + 0.5, "ter_dirt" if z % 2 else "ter_dirt2")
        rnd = random.Random(8)
        for _ in range(16):
            a = rnd.random() * 6.28
            x, y = math.cos(a) * 26 * rnd.uniform(0.94, 1.1), math.sin(a) * 19 * rnd.uniform(0.94, 1.1)
            m.dot(x, y, 1.0 + 0.5 * k, "ter_gravel", rnd.uniform(0.7, 1.4))
    for (x, y) in ((-28, -21), (28, -21), (28, 21), (-28, 21)):
        m.bar((x, y, 0), (x, y, 7), 0.5, "wood_warm")
        m.box(x + 0.5, y - 0.3, 5, x + 3.5, y + 0.3, 7, "orange")
    for (a, b) in (((-28, -21), (28, -21)), ((28, -21), (28, 21)), ((28, 21), (-28, 21)), ((-28, 21), (-28, -21))):
        m.box(min(a[0], b[0]), min(a[1], b[1]), 3, max(a[0], b[0]) + 0.5, max(a[1], b[1]) + 0.5, 3.5, "ivory2")
    return m


def fossil(k, block=True):
    """block: on its plinth, as shown; or as it lay in the ground."""
    m = finer.Model(13, 11, 14)
    m.soft = False
    if block:
        m.block(-6, -4, 0, 6, 4, 2, "umbra_black", 0.5)
        m.box(-2.5, -4.5, 0.5, 2.5, -4, 1.5, "brass")
    X, Y, Z = m._grid()
    if k == "shell":                                     # a coiled shell standing on its edge
        th = np.arctan2(Z - 7.2, X)
        r = np.hypot(X, Z - 7.2)
        turn = np.log(np.maximum(r, 0.4) / 0.5) / 0.30 - th
        on = (r < 5.2) & (np.abs(Y) < 1.2 + 1.2 * (r / 5.2) * np.abs(np.cos(turn / 2)))
        m.fill(on, "ochre")
        m.fill(on & (np.abs(np.sin(turn / 2)) < 0.30), "bark2")
        m.fill(on & (np.abs(np.sin(turn / 2)) >= 0.30) & (np.sin(th * 22) > 0.55), "ivory2")
    elif k == "tooth":
        for i in range(19):
            f = i / 18.0
            m.bar((-1.6 + 3.8 * f * f, 0, 3 + 9.6 * f), (-1.6 + 3.8 * f * f, 0, 3.5 + 9.6 * f), 2.3 * (1 - f) ** 0.7 + 0.3, "bark" if f < 0.22 else "ivory" if i % 4 else "ivory2")
    else:                                                # a slab, split to show the leaf
        m.box(-5, -1.5, 2, 5, 2, 12, "rock2")
        m.box(-5, -1.5, 11, -3, 2, 12, 0)
        m.box(-4.5, -2, 2.5, 4.5, -1.5, 11, "gunmetal2")
        for i in range(17):
            z = 3 + i * 0.5
            m.box(-0.5, -2.5, z, 0.5, -1.5, z + 0.5, "ivory2")
            if i % 4 == 0:
                w = 3.6 * math.sin((i + 2) / 19.0 * math.pi)
                for sgn in (-1, 1):
                    m.bar((0, -2, z), (sgn * w, -2, z + w * 0.45), 0.4, "ivory2")
    return m


RIVALS = {"pip": ("orange", "ivory"), "oda": ("ochre2", "gold"), "sable": ("red", "umbra_black"), "tamsin": ("teal2", "ivory"), "halloran": ("corv_navy", "cyan"),
          "scan": ("umbra_violet", "gold"), "mother": ("gold2", "ivory")}


def card(who):
    """A playing card in a frame: a ship, nose up, in its owner's colours."""
    m = finer.Model(8, 4, 13)
    m.soft = False
    a, b = RIVALS[who]
    i = list(RIVALS).index(who)
    m.box(-4, 0, 0, 4, 1, 12, "brass")
    m.box(-3.5, -0.5, 0.5, 3.5, 0, 11.5, "ivory")
    m.box(-3, -0.5, 1, 3, 0, 11, a)
    w = (1.0, 0.6, 0.85, 0.7, 1.1, 0.5, 0.8)[i]
    for k in range(13):                                                          # the hull widens to its engines
        f = k / 12.0
        r = 0.5 + w * (2.0 * f ** 1.6 if i % 2 else 1.3 * f + (0.9 if f > 0.55 else 0))
        m.box(-min(2.5, r), -1, 9 - k * 0.5, min(2.5, r), -0.5, 9.5 - k * 0.5, b)
    m.box(-0.5, -1, 6, 0.5, -0.5, 7, a)                                          # its canopy
    m.box(-1, -1, 2, 1, -0.5, 2.5, "lamp_amber")
    m.box(-2.5, -1, 9.5, -2, -0.5, 10.5, b)                                      # the corner marks
    m.box(2, -1, 1.5, 2.5, -0.5, 2, b)
    return m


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


FLAGS = {"concord": ("corv_navy", "gold2", "ivory"), "rust": ("ochre2", "bark2", "orange"), "vharr": ("umbra_violet", "red2", "red")}


def flag(k):
    """A war flag on its rod, hung on the wall: torn along the foot, one edge burnt."""
    m = finer.Model(20, 4, 24)
    m.soft = False
    a, b, c = FLAGS[k]
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = finer.noise3((m.sx, 1, m.sz), 5.0, 3 + len(k))[:, :, :]
    fold = np.sin(X * 1.1 + Z * 0.08) * 0.5
    foot = 2.5 + np.repeat(n[:, :, :1], m.sz, 2) * 5.0
    on = (np.abs(X) < 8) & (Z > foot) & (Z < 22) & (np.abs(Y - fold + 0.3) < 0.5)
    m.fill(on, a)
    m.fill(on & (np.abs(X) > 7), b)
    m.fill(on & (Z > 20.5), b)
    x, z = X, Z - 13.2
    r = np.hypot(x, z)
    if k == "concord":                                   # a ring and a star of seven points
        m.fill(on & (np.abs(r - 5) < 0.55), b)
        m.fill(on & (r < 2.0 + 1.9 * np.cos(np.arctan2(x, z) * 7) ** 2), c)
    elif k == "rust":                                    # a cog, split by a cutter's bolt
        m.fill(on & (r < 5.4 - 0.9 * (np.cos(np.arctan2(x, z) * 8) < 0)) & (r > 2.4), c)
        m.fill(on & (np.abs(x + z * 0.5) < 0.8) & (np.abs(z) < 6.5), b)
    else:                                                # an eye with claws
        m.fill(on & (np.abs(z) < 3.2 * np.cos(np.clip(x / 6.2 * 1.57, -1.57, 1.57))) & (np.abs(x) < 6.2), c)
        m.fill(on & (np.abs(x) < 0.9 + 0.1 * z) & (np.abs(z) < 2.6), "umbra_black")
        for s in (-1, 1):
            m.fill(on & (np.abs(x - s * (2.2 + np.abs(z) * 0.35)) < 0.6) & (np.abs(z) > 3.4) & (np.abs(z) < 6.4), c)
    m.fill(on & (n > 0.76) & (X > 2), "umbra_black")      # burnt
    m.fill(on & (n > 0.87) & (X > 2), 0)
    m.bar((-9, 0, 22), (9, 0, 22), 0.8, "brass")
    for s in (-9, 9):
        m.dot(s, 0, 22, "gold", 1.2)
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
for _k in PARTS + ("rods_w", "rods_e"):
    MODELS["vx_mu_bone_" + _k] = lambda k=_k: bone(k)
for _k in PARTS:
    MODELS["vx_mu_dug_" + _k] = lambda k=_k: low_bone(k)
for _k in range(4):
    MODELS["vx_mu_pit_%d" % _k] = lambda k=_k: pit(k)
for _k in ("shell", "tooth", "fern"):
    MODELS["vx_mu_fossil_" + _k] = lambda k=_k: fossil(k)
    MODELS["vx_mu_dug_" + _k] = lambda k=_k: fossil(k, False)
for _k in FLAGS:
    MODELS["vx_mu_flag_" + _k] = lambda k=_k: flag(k)
for _k in RIVALS:
    MODELS["vx_mu_card_" + _k] = lambda k=_k: card(k)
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
