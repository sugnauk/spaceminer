"""Galaxy at Large: MUSEUM kit (stations/museum_hall.gd), the hall at your home
base that shows what you have found.

Run from the repo root:
    python3 art/voxel/pipeline/museum.py [names...] [--fast]

World voxels at twice the detail (finer.py): a floor tile is 16 x 16, x =
east, +y = NORTH, z = up; the camera sees tops and SOUTH faces.

Every room piece is built once per look (STYLES), as vx_mu_<look>_<piece>:
floor, inlay (a brass line's crossing), wall (north, 30 high), wall_pic (with
a picture lamp), low (south), side; case (a table case), steps (a stepped display against a wall), rack and
rack_end (the ships' shelves: one column of five, and what stands between two
makers), dais_<n>_<w m e> (the giants' stage, back row first), story and
story_main (a niche for one story), post, screen (cards and flags hang on
it), bench, desk (the curator's), frames (cards), stand; stage (the
skeleton's, not in the hall any more).

vx_mu_ship_<hull>  a hull at the size of a toy (museum_ships.py)
vx_mu_cradle, vx_mu_lamp_<on off>, vx_mu_medal_<0..3>  a story's chapters; none, bronze, silver, gold

vx_mu_bone_<part>  the leviathan's skeleton in PARTS, each cut down to what it
                 fills; "mid" is where its middle is from the whole's, voxels
                 east and north. vx_mu_bone_rods_w, _e: the brass that holds it up
vx_mu_deep_<k>   what each giant of space left you, on blocks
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


RACK_Y = (-16, -8, 0, 8, 16)
RACK_Z = (5, 10, 15, 20, 25)
RACK_W = 18


def rack(s, w=RACK_W, end=False):
    """The ships' shelves: a column of five places; or the upright between two makers."""
    m = finer.Model(3 if end else w, 44, 34 if end else 27)
    m.soft = False
    w = 3 if end else w
    for i, (y, z) in enumerate(zip(RACK_Y, RACK_Z)):
        if end:
            m.box(-1.5, y - 5, 0, 1.5, 22, z + 3, s["case2"])
            m.box(-1.5, y - 5, z + 2.5, 1.5, y + 4, z + 3, s["edge"])
            m.box(-0.5, y - 5.5, z - 1, 0.5, y - 5, z + 1.5, s["lamp"])
            continue
        m.box(-w / 2, y - 4, 0, w / 2, 22, z, s["case"])
        m.box(-w / 2, y - 4, z - 0.5, w / 2, 22, z, s["top"])
        m.box(-w / 2, y - 4, z - 0.5, w / 2, y - 3.5, z, s["edge"])
        m.box(-w / 2, y - 4.5, z - 2, w / 2, y - 4, z - 1.5, s["lamp"])
        m.box(-w / 2 + 0.5, y - 3, z - 0.5, w / 2 - 0.5, y + 3.5, z, s["bed"])
    if end:
        m.box(-1.5, 18, 28, 1.5, 22, 33, s["case2"])
        m.dot(0, 19, 33, "gold", 1.2)
    return m


DAIS_D, DAIS_W, DAIS_Z = 50, 104, (27, 15, 3)


def dais(s, row, part):
    """A third of one row of the giants' stage, 0 at the back and highest."""
    m = finer.Model(DAIS_W, DAIS_D + 2, 29)
    m.soft = False
    X, Y = K.xy(m)
    h = DAIS_Z[row]
    e = {"w": -1, "m": 0, "e": 1}[part]
    out = X * e if e else X * 0 - 99
    r = 12.0                                             # its outer corners are round
    sy = {0: 1, 2: -1}.get(row, 0)
    cut = (out > DAIS_W / 2 - r) & (Y * sy > DAIS_D / 2 - r) & (np.hypot(out - DAIS_W / 2 + r, Y * sy - DAIS_D / 2 + r) > r) if sy else np.zeros(X.shape, bool)

    def on(g):
        q = (Y > -DAIS_D / 2 + g) & (Y < DAIS_D / 2 - (g if row == 0 else 0)) & (out < DAIS_W / 2 - g)
        c = (out > DAIS_W / 2 - r) & (Y * sy > DAIS_D / 2 - r) & (np.hypot(out - DAIS_W / 2 + r, Y * sy - DAIS_D / 2 + r) > r - g) if sy else cut
        return q & ~c
    m.col(on(1), 0, h - 0.5, s["stage"])
    m.col(on(1) & ~on(1.5), h - 2, h - 1.2, s["lamp"])
    m.col(on(0.5), h - 1, h, s["stage2"])
    m.col(on(0.5) & ~on(1.2), h - 1, h, s["edge"])
    m.col(on(3) & ~on(3.8), h - 0.5, h, s["edge"])
    m.col(on(3.8), h - 0.5, h, s["sand"])                # dark, so the figures stand out
    if h > 5:                                            # panels along the riser
        for x in np.arange(-DAIS_W / 2 + 6.5, DAIS_W / 2, 13):
            if abs(x) < DAIS_W / 2 - 8 or not e:
                m.box(x - 5, -DAIS_D / 2 + 0.5, 1.5, x + 5, -DAIS_D / 2 + 1, h - 3, s["case2"])
    return m


def story(s, w=20, main=False):
    """A niche in the long screen for one story: a ledge for what is left of
    it, a brass plate, and a rail under it for a lamp a chapter."""
    top = 30 if main else 26
    m = finer.Model(w, 10, top + 2)
    m.soft = False
    a = w / 2.0
    m.box(-a, -3, 0, a, 4, top, s["wall2"])
    m.box(-a, -4, 0, a, 4, 7, s["foot"])
    m.box(-a, -4.5, 6.5, a, -3, 7.5, s["edge"] if main else s["rail"])
    m.box(-a, -4, top - 2, a, 4, top, s["foot"])
    m.box(-a, -4.5, top - 0.5, a, 4, top, s["edge"])
    X, Y, Z = np.broadcast_arrays(*m._grid())
    arch = (np.abs(X) < a - 2.5) & (Z > 10) & (Z < top - 8) | (np.hypot(X, (Z - (top - 8)) * (a - 2.5) / 4.5) < a - 2.5) & (Z >= top - 8)
    rim = (np.abs(X) < a - 1.5) & (Z > 9) & (Z < top - 8) | (np.hypot(X, (Z - (top - 8)) * (a - 1.5) / 5.5) < a - 1.5) & (Z >= top - 8)
    m.fill(rim & (Y < -3) & (Y > -4), s["edge"])
    m.fill(arch & (Y < 2.5), 0)
    m.fill(arch & (Y > 2) & (Y < 3), s["bed"])
    m.box(-a + 3, 1.5, 10, a - 3, 2, 10.5, s["lamp"])
    m.box(-a + 2.5, -4, 9, a - 2.5, 2.5, 10, s["top"])
    m.box(-4.5, -4.5, 1.5, 4.5, -4, 4.5, "brass")
    m.box(-4, -5, 2, 4, -4.5, 4, "gold2")
    return m


def post(s):
    m = finer.Model(4, 11, 36)
    m.soft = False
    m.box(-1.5, -4.5, 0, 1.5, 4.5, 32, s["case2"])
    m.box(-2, -5, 0, 2, 5, 3, s["foot"])
    m.box(-2, -5, 31, 2, 5, 32.5, s["edge"])
    m.dot(0, 0, 33.6, "lamp_amber", 1.6)
    return m


def screen(s):
    """Where the cards and the flags hang."""
    m = finer.Model(112, 10, 34)
    m.soft = False
    m.box(-55, -2, 0, 55, 2, 32, s["wall"])
    m.box(-56, -3, 0, 56, 3, 5, s["foot"])
    m.box(-56, -3, 5, 56, 3, 5.5, s["edge"])
    m.box(-56, -2.5, 30, 56, 2.5, 32, s["foot"])
    m.box(-56, -3, 31.5, 56, 3, 32, s["edge"])
    for x in (-56, 4, 54.5):
        m.box(x, -2.5, 0, x + 1.5, 2.5, 32, s["case2"])
    return m


def cradle():
    """Every hull has one, with its name plate, and waits in it or not."""
    m = finer.Model(8, 8, 3)
    m.soft = False
    for x in (-3, 3):
        m.box(x - 0.5, -1.5, 0, x + 0.5, 2.5, 1, "brass")
        m.box(x - 0.5, -1.5, 1, x + 0.5, -1, 1.5, "gold2")
        m.box(x - 0.5, 2, 1, x + 0.5, 2.5, 1.5, "gold2")
    m.box(-3, 0, 0, 3, 1, 0.5, "brass")
    m.box(-2.5, -3.5, 0, 2.5, -2.5, 1, "gold2")
    return m


def lamp(on):
    m = finer.Model(3, 3, 3)
    m.soft = False
    m.box(-1.5, -1, 0, 1.5, 1, 3, "brass")
    m.box(-1, -1.5, 0.5, 1, -0.5, 2.5, "lamp_amber" if on else "umbra_black")
    return m


def medal(n):
    """A plaque: nothing yet, bronze, silver, gold."""
    a, b = (("gunmetal", "gunmetal2"), ("copper", "rust2"), ("steel", "helix_white2"), ("gold", "gold2"))[n]
    m = finer.Model(8, 3, 6)
    m.soft = False
    m.box(-4, -0.5, 0, 4, 1, 4.5, "umbra_black")
    X, Y, Z = np.broadcast_arrays(*m._grid())
    r = np.hypot(X, Z - 2.7)
    m.fill((r < 2.2) & (Y < 0), a)
    if n:
        m.fill((r < 1.2) & (Y < -0.5), b)
    for x in (-3.2, 3.2):
        m.dot(x, -0.5, 2.7, a, 0.5)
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

PARTS = ("ribs", "neck", "near_fin", "far_fin", "back", "tail", "fluke", "jaw", "skull", "antlers")
BONES = ("ivory2", "fabric_oat2", "ter_path")
SPINE = ((-52, -5, 32), (-42, 1, 35), (-28, 8, 39), (-10, 10, 40), (10, 5, 36), (28, -2, 31), (45, -5, 25), (57, -1, 19), (67, 5, 15), (74, 11, 14))
AT = {"neck": 0.20, "ribs": 0.47, "back": 0.70, "tail": 0.9}       # where along it each length ends


def curve(pts, n):
    """n points evenly along a smooth line through pts."""
    p = np.asarray(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        for u in np.linspace(0, 1, 40, endpoint=False):
            a, b, c, d = p[i - 1:i + 3]
            out.append(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    out = np.array(out + [p[-2]])
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))]
    k = np.linspace(0, s[-1], n)
    return np.stack([np.interp(k, s, out[:, i]) for i in range(3)], 1)


def taper(m, pts, r0, r1, mats, n=26, belly=0.0):
    """A bone through pts, r0 thick to r1; mats run from its foot to its tip."""
    q = curve(pts, n)
    for i in range(n - 1):
        u, w = i / (n - 1.0), (i + 1) / (n - 1.0)
        r = [r0 + (r1 - r0) * k + belly * math.sin(math.pi * k) for k in (u, w)]
        m.bar(q[i], q[i + 1], r[0], mats[min(len(mats) - 1, int(u * len(mats)))], r[1])
    return q


def skeleton(only=None):
    """An old Nebula leviathan (galaxy/deep/leviathan.gd) swimming west over
    the sand: the horned mask of a skull, ribs down two thirds of a long body,
    the fingers of the two great fins, a forked fluke. The same animal as the
    bones you fly in through (nebula_places.py reef)."""
    m = finer.Model(186, 92, 72)
    m.soft = False
    A, B, C = BONES
    on_ = lambda part: only is None or only == part  # noqa: E731
    n = 48
    S = curve(SPINE, n)

    def frame(i):
        d = S[min(i + 1, n - 1)] - S[max(i - 1, 0)]
        d = d / np.linalg.norm(d)
        side = np.array((-d[1], d[0], 0.0))
        side = side / np.linalg.norm(side)
        return S[i], d, side, np.cross(d, side)

    def part_at(t):
        return next((k for k, e in AT.items() if t < e), "fluke")

    size = lambda t: float(np.interp(t, (0, 0.12, 0.3, 0.6, 1), (0.74, 0.92, 1.0, 0.74, 0.26)))  # noqa: E731
    for i in range(n):                                   # the backbone, with the fins of bone its sail stood on
        t = i / (n - 1.0)
        if not on_(part_at(t)):
            continue
        p, d, side, up = frame(i)
        k = size(t)
        m.bar(p - d * 1.0, p + d * 1.0, 2.5 * k + 0.2, A)
        m.bar(p - d * 0.2, p + d * 0.2, 3.0 * k + 0.2, C)
        h = 9.5 * k * (0.65 + 0.35 * math.sin(min(1, t * 1.5) * math.pi))
        m.bar(p, p + up * h + d * h * 0.45, 1.05 * k, A, 0.5)
        for sg in (-1, 1):
            m.bar(p, p + side * sg * 5.2 * k + d * 1.2, 0.95 * k, B, 0.5)
    for i in range(4, 35, 2):                            # ribs: long hooks, open below
        t = i / (n - 1.0)
        if not on_(part_at(t)):
            continue
        p, d, side, up = frame(i)
        z = 0.62 + 0.42 * math.sin(min(1.0, (t - 0.02) / 0.62) * math.pi) ** 0.8
        z *= 1.0 if t < 0.55 else 1.0 - (t - 0.55) * 1.9
        for sg in (-1, 1):
            v = lambda y, u, x: p + side * sg * y * z + up * u * z + d * x * z  # noqa: E731
            taper(m, [v(1, 0, 0), v(11, 1.5, 0.6), v(18, -6, 2.0), v(19, -16, 4.2), v(13.5, -25, 7)], 1.75 * z, 0.45, (C, B, A, A, A, B) if sg < 0 else (C, C, B, C, C, C), 26, 0.3)
    p, d, side, up = frame(7)                            # the fins: an arm, a wrist, five long fingers
    for sg in (-1, 1):
        if not on_("near_fin" if sg < 0 else "far_fin"):
            continue
        a = p + side * sg * 9 - up * 7
        w = a + np.array((5, sg * 11, -4.0))
        m.bar(p + side * sg * 4 - up * 1, a, 2.2, B, 1.9)
        m.bar(a, w, 2.3, A, 1.8)
        m.dot(w[0], w[1], w[2], B, 2.6)
        for f in range(5):
            g = math.radians(-6 + 17 * f)
            L = (30, 36, 34, 27, 19)[f] * (1.0 if sg < 0 else 0.9)
            u = np.array((math.sin(g + 0.45), sg * math.cos(g + 0.45), 0.0))
            tip = w + u * L + np.array((L * 0.22, 0, -7.0))
            q = taper(m, [w, w + u * L * 0.5 + np.array((0, 0, 1.5)), tip], 1.25, 0.4, (A,), 24)
            for j in (7, 14):
                m.dot(q[j][0], q[j][1], q[j][2], B, 1.55 - j * 0.04)
    if on_("fluke"):
        p, d, side, up = frame(n - 1)
        for sg in (-1, 1):
            for f, L in enumerate((15, 12, 8)):
                u = d * (0.45 + 0.3 * f) + side * sg * (1.0 - 0.28 * f) + up * 0.1
                taper(m, [p, p + u * L * 0.6, p + u * L + d * 4], 1.1, 0.4, (A, A, B), 18)
    # its head: the mask of the living one with the hide gone
    H = S[0] + np.array((3.0, 0, 0.5))
    s = 14.5
    yaw = math.radians(9)
    nose = 0.10                                          # how far it looks down

    def g(x, y, z):
        x, z = x * math.cos(nose) + z * math.sin(nose), z * math.cos(nose) - x * math.sin(nose)
        return H + s * np.array((-x * math.cos(yaw) - y * math.sin(yaw), -x * math.sin(yaw) + y * math.cos(yaw), z))

    if on_("skull"):
        X, Y, Z = m._grid()
        q = np.stack(np.broadcast_arrays(X - H[0], Y - H[1], Z - H[2]), -1) / s
        x1 = -q[..., 0] * math.cos(yaw) - q[..., 1] * math.sin(yaw)
        y1 = -q[..., 0] * math.sin(yaw) + q[..., 1] * math.cos(yaw)
        z1 = q[..., 2]
        x2, z2 = x1 * math.cos(nose) - z1 * math.sin(nose), z1 * math.cos(nose) + x1 * math.sin(nose)
        on = (x2 > -0.12) & (x2 < 2.3)
        half = np.interp(x2, (-0.12, 0.2, 0.6, 1.0, 1.4, 1.8, 2.3), (0.50, 0.70, 0.72, 0.54, 0.42, 0.33, 0.16))
        top = np.interp(x2, (-0.12, 0.3, 0.8, 1.4, 2.3), (0.70, 0.86, 0.76, 0.56, 0.30))
        ay = np.abs(y1) / half
        solid = on & (ay < 1) & (z2 < top * (1 - 0.42 * ay ** 2.6)) & (z2 > 0.02)
        m.fill(solid, A)
        m.fill(solid & (np.abs(np.abs(y1) - half * 0.55) < 0.045) & (x2 > 0.9) & (x2 < 1.95), C)      # grooves down the snout
        for (u, y, a, b, deep) in ((0.10, 0.36, 0.13, 0.13, 0.35), (1.98, 0.14, 0.13, 0.055, 0.2)):
            hole = ((x2 - u) / a) ** 2 + ((np.abs(y1) - y) / b) ** 2 < 1
            m.fill(hole & (z2 > deep + 0.1), 0)
            m.fill(hole & solid & (z2 <= deep + 0.1), "umbra_black", only_solid=True)
        for (u, y, z, a, b, c) in ((0.60, 0.66, 0.36, 0.27, 0.26, 0.19), (1.32, 0.42, 0.30, 0.24, 0.10, 0.07)):       # the eye, and the hollow before it
            d2 = ((x2 - u) / a) ** 2 + ((np.abs(y1) - y) / b) ** 2 + ((z2 - z) / c) ** 2
            m.fill((d2 < 1.35) & solid, "bark2", only_solid=True)
            m.fill((d2 < 1.0) & solid, "umbra_black", only_solid=True)
        taper(m, [g(-0.15, 0, 0.72), g(0.6, 0, 0.88), g(1.4, 0, 0.64), g(2.2, 0, 0.40)], 1.5, 0.9, (B,), 30)          # the ridge
        taper(m, [g(2.1, 0, 0.22), g(2.42, 0, 0.12), g(2.52, 0, -0.10), g(2.48, 0, -0.34)], 2.6, 0.5, (B, A, A), 16)   # the hook of its beak
        for sg in (-1, 1):
            taper(m, [g(-0.1, sg * 0.56, 0.54), g(0.4, sg * 0.74, 0.70), g(1.05, sg * 0.55, 0.52)], 1.6, 0.8, (B, B, A), 20)   # brow
            taper(m, [g(0.0, sg * 0.66, 0.12), g(0.6, sg * 0.80, 0.02), g(1.2, sg * 0.52, 0.04)], 1.0, 0.7, (C,), 20)          # cheek
            taper(m, [g(0.0, sg * 0.58, 0.55), g(-0.2, sg * 0.86, 0.74), g(-0.62, sg * 1.02, 0.86)], 1.9, 0.45, (B, A, A), 18)  # brow horn
            for j in range(8):
                f = j / 7.0
                y = 0.60 - 0.40 * f
                L = (0.50 - 0.18 * f) * (0.86 if j % 2 else 1.0)
                m.bar(g(0.72 + 1.45 * f, sg * y, 0.06), g(0.70 + 1.45 * f, sg * y * 0.96, -L), 1.0 - 0.25 * f, "helix_white", 0.3)
    if on_("antlers"):                                   # swept back over its neck
        for sg in (-1, 1):
            q = taper(m, [g(-0.02, sg * 0.36, 0.70), g(-0.18, sg * 0.50, 1.40), g(-0.62, sg * 0.60, 1.95), g(-1.25, sg * 0.62, 2.25), g(-2.0, sg * 0.45, 2.46)], 2.0, 0.45, (B, B, A, A, A), 50)
            for j, L in ((12, 9), (22, 12), (32, 10), (41, 6)):
                v = np.array((-0.45, sg * 0.35 + 0.35, 0.6))
                taper(m, [q[j], q[j] + v * L * 0.55, q[j] + v * L + np.array((0.12 * L, 0, 0.35 * L))], 1.15, 0.4, (A,), 14)
    if on_("jaw"):
        gape = 0.42
        j_ = lambda x, y, z=0.0: g(x, y, -0.10 - gape * x * 0.55 + z)  # noqa: E731
        for sg in (-1, 1):
            m.bar(g(0.0, sg * 0.62, 0.22), j_(0.0, sg * 0.64), 1.5, B)
            taper(m, [j_(-0.06, sg * 0.64), j_(0.7, sg * 0.60, -0.03), j_(1.5, sg * 0.34, -0.02), j_(2.12, sg * 0.05, 0.05)], 1.9, 1.3, (B, A, A, A, A), 30)
            for j in range(7):
                f = j / 6.0
                y = 0.58 - 0.38 * f
                m.bar(j_(0.68 + 1.3 * f, sg * y, 0.05), j_(0.64 + 1.3 * f, sg * y, 0.42 - 0.1 * f - 0.06 * (j % 2)), 0.9 - 0.2 * f, "helix_white", 0.3)
    for i in (1, 11, 19, 27, 36, 44):                    # brass rods hold it up
        if on_("rods_w" if i < 20 else "rods_e"):
            p = S[i]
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


def deep(k):
    """What each giant of space left you (careers/deep_hunts.gd), on its plinth:
    a crystal of the Moon worm's, a lamp of the leviathan's, a tooth of the Ring
    eel's in the ice it swam in, the end of one of the Storm cloud ray's
     tails, a room of the nautilus's shell. Each in its beast's own colours."""
    m = finer.Model(13, 11, 14)
    m.soft = False
    m.book = {"moon": "moonworm", "nebula": "leviathan", "ring": "ringeel", "storm": "raycloud", "hole": "nautilus", "sun": "sunmoth", "grave": "shipeater", "wound": "moondrinker", "ram": "oldram", "squat": "squatter"}[k]
    m.block(-6, -4, 0, 6, 4, 2, "umbra_black", 0.5)
    m.box(-2.5, -4.5, 0.5, 2.5, -4, 1.5, "brass")
    X, Y, Z = m._grid()
    if k == "moon":
        for (x, y, dx, dy, h, r) in ((0, 0.5, 0.4, 0.2, 11, 1.9), (-2.4, 0, -1.8, -0.3, 7.5, 1.4), (2.4, -0.3, 2.0, -0.4, 6.5, 1.3), (0.6, -1.4, 0.4, -1.0, 4.5, 1.0)):
            m.bar((x, y, 2), (x + dx * 0.7, y + dy * 0.7, 2 + h * 0.7), r, "cx_b", r)
            m.bar((x + dx * 0.7, y + dy * 0.7, 2 + h * 0.7), (x + dx, y + dy, 2 + h), r, "cx_c", 0.3)
            m.bar((x - r * 0.4, y - r * 0.8, 3), (x + dx * 0.7 - r * 0.4, y + dy * 0.7 - r * 0.8, 2 + h * 0.7), 0.5, "cx_d")
        m.fill((np.hypot(X / 5.0, Y / 3.2) < 1) & (Z > 2) & (Z < 3.2), "mr_c", only_empty=True)
    elif k == "nebula":
        r = np.sqrt((X / 4.6) ** 2 + (Y / 3.2) ** 2 + ((Z - 7.4) / 5.0) ** 2)
        m.fill(r < 1, "le_hide")
        m.fill((r < 1) & (np.sin(Z * 2.2 + np.abs(X) * 0.8) > 0.75), "le_edge")
        q = np.hypot(X / 3.2, (Z - 7.6) / 3.6)
        m.fill((r < 1.0) & (Y < 0) & (q < 1), "le_gold")
        m.fill((r < 1.0) & (Y < 0) & (q < 0.55), "le_hot")
    elif k == "storm":
        pts = [(-1.6, 0.6, 2), (1.4, 0.2, 4.6), (2.2, -0.4, 7.2), (0.2, -0.6, 9.4), (-1.8, 0.0, 11.4), (-1.2, 0.4, 13.4)]
        taper(m, pts, 2.1, 0.5, ("rc_dark", "rc_cloud", "rc_cloud2", "rc_pale"), 40)
        for a, b in zip(pts, pts[1:]):                                           # the light down the front of it
            m.bar((a[0], a[1] - 1.7 + a[2] * 0.09, a[2]), (b[0], b[1] - 1.7 + b[2] * 0.09, b[2]), 0.5, "rc_eye2")
    elif k == "hole":                                                           # a broken piece of the coil, a room still lit in it
        x, z = X * 1.0, Z - 7.6
        rho, phi = np.hypot(x, z) + 1e-6, np.mod(np.arctan2(z, x) + 1.9, math.tau)
        out = 5.6 * np.exp(-0.161 * phi)
        on = (rho < out) & (np.abs(Y) < 2.9 * np.sqrt(np.clip(1 - (rho / out) ** 2.6, 0, 1)) + 0.4)
        m.fill(on, "nt_shell")
        m.fill(on & (np.mod(phi * 2.3 + rho * 0.12, 1) < 0.36), "nt_rust")
        lit = on & (Y < 0) & (np.abs(rho / out - 0.62) < 0.24) & (np.abs(phi - 1.9) < 0.55)
        m.fill(on & (Y < 0) & (np.abs(rho / out - 0.62) < 0.31) & (np.abs(phi - 1.9) < 0.72), "nt_seam")
        m.fill(lit, "nt_glow")
        m.fill(lit & (np.abs(phi - 1.9) < 0.28), "nt_hot")
        m.fill((np.hypot(X / 4.2, Y / 3.0) < 1) & (Z > 2) & (Z < 3.2), "nt_rock", only_empty=True)
    elif k == "sun":                                                            # a torn scrap of its wing, the eye in it
        x, z = X, Z - 7.8
        n = finer.noise3(m.g.shape, 4, 9)
        r = np.hypot(x / 5.6, z / 5.6)
        on = (r < 0.92 + 0.35 * (n - 0.5)) & (np.abs(Y - 0.10 * x * np.sign(x) * 0.3) < 0.7)
        m.fill(on, "sm_a")
        m.fill(on & (r > 0.80 + 0.35 * (n - 0.5)), "sm_band")
        q = np.hypot(x / 4.0, z / 3.0)
        for lim, mat in ((1.0, "sm_eye"), (0.86, "sm_glow"), (0.60, "sm_hot")):
            m.fill(on & (Y < 0.2) & (q < lim), mat)
        m.fill(on & (Y < 0.2) & (np.abs(x) < 0.75 * np.clip(1 - np.abs(z) / 2.7, 0, 1) + 0.12) & (np.abs(z) < 2.6), "sm_eye")
        m.fill((np.hypot(X / 2.4, Y / 2.0) < 1) & (Z > 2) & (Z < 3.4), "sm_c", only_empty=True)
    elif k == "grave":                                                          # a light of its arms, still holding a bit of hull
        m.block(-4.6, -2.6, 2, 4.6, 2.6, 3.4, "steel", 0.3)
        m.block(-3.6, -2.2, 3.4, 1.6, 2.2, 4.4, "steel2", 0.3)
        r = np.sqrt((X / 3.7) ** 2 + (Y / 3.3) ** 2 + ((Z - 8.4) / 4.0) ** 2)
        a = np.arctan2(Y, X)
        m.fill(r < 1, "je_arm2")
        m.fill((r < 1) & (np.cos(a * 5 + 0.8) > -0.25) & (np.abs(Z - 8.4) < 3.0), "je_glow")
        m.fill((r < 1) & (np.cos(a * 5 + 0.8) > 0.45) & (np.abs(Z - 8.4) < 2.2), "je_hot")
        for i in range(26):                                                     # the end of the arm, twice round
            u = i / 25.0
            q = lambda v: (4.4 * math.cos(1.2 + v * 11), 3.0 * math.sin(1.2 + v * 11), 2.6 + 3.2 * v)  # noqa: E731
            m.bar(q(u), q(min(u + 0.04, 1.0)), 0.9 - 0.35 * u, "je_arm3" if i % 5 else "je_bead", 0.9 - 0.35 * u)
        m.bar((0.4, 0, 12.0), (1.4, 0, 13.4), 1.1, "je_arm3", 0.5)
    elif k == "ram":                                                            # a lump of its brow, a whaler's iron still through it
        n = finer.noise3(m.g.shape, 4, 31)
        q = finer.noise3(m.g.shape, 2, 32)
        r = (np.abs(X / 5.4) ** 2.6 + np.abs(Y / 3.2) ** 2.6 + np.abs((Z - 6.6) / 4.7) ** 2.6) ** (1 / 2.6)
        on = (r < 0.94 + 0.45 * (n - 0.5) + 0.14 * (q - 0.5)) & (Z > 2)
        m.fill(on, "om_bone")
        m.fill(on & (n < 0.44), "om_bone2")
        m.fill(on & (q > 0.68), "om_bone3")
        c = np.abs(X - 1.3 * np.sin(Z * 0.9) + 0.6 * np.sin(Z * 2.7) - 0.8)
        m.fill(on & (Y < 0.5) & (c < 0.75), "om_bone4")
        m.fill(on & (Y < 0.5) & (c < 0.42), "om_glow")
        m.bar((-5.8, 0.6, 12.8), (2.0, -0.8, 6.0), 0.55, "om_iron", 0.55)
        m.bar((-3.9, 0.3, 11.2), (-2.9, 0.1, 10.3), 0.95, "om_rust", 0.95)
        m.bar((-6.3, 0.7, 13.2), (-5.6, 0.6, 12.6), 0.9, "om_paint", 0.9)
    elif k == "squat":                                                          # the end of its big claw, still shut on a bit of its ship
        n = finer.noise3(m.g.shape, 3, 41)
        m.block(-3.4, -2.6, 2, 3.4, 2.6, 3.0, "sq_steel2", 0.4)
        m.block(-1.2, -1.2, 9.6, 2.6, 1.0, 13.4, "sq_hull", 0.2)
        m.block(-0.6, -1.4, 11.2, 1.4, 1.0, 12.4, "sq_rust", 0.2)
        r = np.sqrt((X / 4.6) ** 2 + (Y / 2.9) ** 2 + ((Z - 6.2) / 3.9) ** 2)
        palm = (r < 1) & (Z > 2.8)
        m.fill(palm, "sq_red")
        m.fill(palm & (n > 0.58), "sq_red2")
        m.fill(palm & (n < 0.40), "sq_red3")
        taper(m, [(-3.0, 0, 7.4), (-4.4, 0, 9.6), (-3.6, 0, 11.8), (-1.2, 0, 13.4)], 1.9, 0.6, ("sq_red3", "sq_red", "sq_red2", "sq_red2"), 24)
        taper(m, [(3.0, 0, 7.4), (4.6, 0, 9.4), (4.2, 0, 11.4), (2.6, 0, 12.9)], 1.5, 0.5, ("sq_red3", "sq_red", "sq_red2", "sq_red2"), 24)
        claw = np.isin(m.g, [V.M[q] for q in ("sq_red", "sq_red2", "sq_red3")])
        ends = claw & (Z + 0.5 * np.abs(X) < 99) & (Z > 11.6)
        m.g[ends] = V.M["sq_peach"]
        m.g[ends & (Z > 12.6)] = V.M["sq_knob2"]
        m.g[claw & (Z < 4.2)] = V.M["sq_red5"]
        rng = np.random.default_rng(6)
        for i in range(24):                                                     # its knobs
            x, z = rng.uniform(-4.2, 4.2), rng.uniform(4.6, 10.6)
            near = claw & (np.hypot(X - x, Z - z) < 0.62) & (Y < 0)
            m.g[near] = V.M["sq_knob" if i % 3 else "sq_knob2"]
    elif k == "wound":                                                          # a plate of its crown, stuck in a lump of the moon
        n = finer.noise3(m.g.shape, 4, 14)
        q = finer.noise3(m.g.shape, 2, 15)
        on = (np.hypot(X / 5.2, Y / 3.5) < 1.05 - 0.10 * (Z - 2) + 0.3 * (n - 0.5)) & (Z > 2) & (Z < 5.4 + 2.0 * (n - 0.5))
        m.fill(on, "mg_b")
        m.fill(on & (n > 0.55), "mg_a")
        m.fill(on & (n < 0.38), "mg_d")
        m.fill(on & (np.abs(X - 1.5 * np.sin(Z * 1.3)) < 0.5) & (Y < 0), "md_glow")
        x, z = X + 0.10 * (Z - 8), Z - 8.6
        d = (np.abs(x / 3.5) ** 2.6 + np.abs(z / 5.2) ** 2.6) ** (1 / 2.6)
        p = (d < 1) & (np.abs(Y + 0.12 * z) < 1.5 - 0.7 * d)
        m.fill(p, "md_blk")
        m.fill(p & (n > 0.56), "md_blk3")
        m.fill(p & (d > 0.86), "md_edge2")
        m.fill(p & (np.abs(x) < 0.35), "md_edge")
        for g in (-1, 1):
            m.fill(p & (np.abs(x - g * (1.6 + 0.3 * np.sin(z * 1.2 + g))) < 0.34) & (np.abs(z) < 3.9), "md_lamp")
    else:
        n = finer.noise3(m.g.shape, 5, 12)
        on = (np.hypot(X / 5.2, Y / 3.4) < 1.0 - 0.08 * (Z - 2)) & (Z > 2) & (Z < 5.2 + 3.0 * (n - 0.5))
        m.fill(on, "re_ice")
        m.fill(on & (n > 0.56), "re_ice3")
        m.fill(on & (n < 0.42), "re_ice2")
        taper(m, [(-0.8, 0, 3.5), (0.2, 0, 7), (0.6, 0, 10), (-0.6, 0, 13.4)], 2.0, 0.35, ("re_bone2", "re_bone", "re_bone", "re_bone"), 22)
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
        m.fill(on & (np.abs(x) < 0.9 + 0.1 * z) & (np.abs(z) < 2.6), "sm_eye")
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
    for _i in range(3 if _n == "day" else 0):           # with the skeleton, in a city square now
        MODELS[_p + "stage_%d" % _i] = lambda s=_s, i=_i: stage(s, i)
    MODELS.update({_p + "wall": lambda s=_s: wall(s), _p + "wall_pic": lambda s=_s: wall(s, True), _p + "low": lambda s=_s: low(s), _p + "side": lambda s=_s: side(s),
                   _p + "case": lambda s=_s: case(s), _p + "steps": lambda s=_s: steps(s, 96), _p + "bench": lambda s=_s: bench(s), _p + "desk": lambda s=_s: desk(s),
                   _p + "stand": lambda s=_s: stand(s), _p + "pillar": lambda s=_s: pillar(s), _p + "frames": lambda s=_s: frames(s)})
    MODELS.update({_p + "rack": lambda s=_s: rack(s), _p + "rack_end": lambda s=_s: rack(s, end=True), _p + "story": lambda s=_s: story(s), _p + "story_main": lambda s=_s: story(s, 22, True),
                   _p + "post": lambda s=_s: post(s), _p + "screen": lambda s=_s: screen(s)})
    for _i in range(3):
        for _k in "wme":
            MODELS[_p + "dais_%d_%s" % (_i, _k)] = lambda s=_s, i=_i, k=_k: dais(s, i, k)
MODELS.update({"vx_mu_cradle": cradle, "vx_mu_lamp_on": lambda: lamp(True), "vx_mu_lamp_off": lambda: lamp(False)})
for _i in range(4):
    MODELS["vx_mu_medal_%d" % _i] = lambda i=_i: medal(i)
for _k in PARTS + ("rods_w", "rods_e"):
    MODELS["vx_mu_bone_" + _k] = lambda k=_k: bone(k)
for _k in ("moon", "nebula", "ring", "storm", "hole", "sun", "grave", "wound", "ram", "squat"):
    MODELS["vx_mu_deep_" + _k] = lambda k=_k: deep(k)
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
