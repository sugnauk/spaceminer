"""Galaxy at Large: SHIP CABIN kit (vx_sc_<maker>_<piece>), the inside of
every walkable ship in fine voxels, in its maker's own style. Laid out by
godot/src/stations/ship_layout.gd, which picks the maker from the hull's
`brand` (a joint ship has the lead maker's bridge and hold and the partner's
crew quarters).

Run from the repo root:
    python3 art/voxel/pipeline/ship_cabin.py [names, makers or pieces...] [--fast]

| Maker | Key | Inside |
|---|---|---|
| Optimus Heavy Industries | opt | iron and hazard yellow, bolted frames, tread plate, work lamps |
| WarTech Arms | war | gunmetal armour plate cut at the corners, red stripes, olive bedding |
| Helix Dynamics | hlx | rounded white shells, cyan light lines, sage and oat fabric |
| Atlas Haulage | atl | freight green and cream, wooden deck and counters, canvas and straps |
| Corvane Systems | crv | navy panels rimmed in gold, a carpet down the aisle, dark wood |
| Umbra Works | umb | matte black facets, thin violet seams, nothing left out |
| Tidewright Yards | tid | a tug's cabin: rounded teal lockers, copper pipe and rims, ochre canvas |
| Halcyon Coachworks | hal | a liner's: crimson lacquer edged in brass, ivory seats, parquet |
| the Oruun | oru | plum lacquer edged in gold, pale stone underfoot, oat cloth, round gold light |
| the Thessil | ths | grown: leaf panels bound in copper, wooden boards, oat cloth, pink light (book "thessil") |

Pieces: floor, floor_v2 (worn), hall (the aisle), hold, hold_v2, wall (a
partition, facing south), wall_v2 (a screen), wall_v3 (stowage and a wall lamp),
hatch, door (its leaf, shut), side (the lining along the hull; turned for the east side), post (a
frame with a lamp on it), nose, ramp, engine, helm, seat, crew_seat, bench,
bunk, locker, tiny_locker, galley, fridge, med_station, med_bed, jump_seat,
cell, console (flight deck), plant, rug, table (the
mess, _v2 with cards on it). vx_sc_food_1 to _4 is what stands in
the fridge.

Twice the world's voxel resolution (manifest "fine": 0.5): a deck tile is
32 x 32, the deck 12 thick and a person 40 tall. x = east, +y = NORTH, z =
up; the camera sees tops and SOUTH (-y) faces, so what matters is a piece's
top and its south side. Footprints match the old vx_int_* pieces.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import fine_kit as FK  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import leaves, model, rr_mask, turn  # noqa: E402

M = V.M
line3 = KL.line3
DECK = 12           # deck thickness
WALL = 34           # top of the partitions, from the hangar floor

# a, a2: main panels; k, k2: structure; t, t2: trim; light: small lamps;
# glow: larger lit areas; cloth, cloth2: seats; bed, bed2: blanket; top,
# top2: counters; f, f2, f3: deck plate, seam, raised detail; h, h2: hold deck
S = {
    "opt": dict(a="opt_yellow2", a2="opt_iron", k="opt_iron2", k2="dark", t="opt_yellow", t2="hazard_k", light="lamp_amber",
                glow="window_dim", cloth="rusty", cloth2="bark2", bed="fabric_rust", bed2="opt_yellow2", top="steel2", top2="steel",
                f="hdeck2", f2="floor2", f3="hdeck", h="floor3", h2="floor2", shape="chunky"),
    "war": dict(a="war_gun", a2="war_gun2", k="gunmetal2", k2="dark", t="war_red", t2="war_red2", light="lamp_red",
                glow="lamp_red_dim", cloth="umbra_black", cloth2="war_red2", bed="olive2", bed2="olive", top="gunmetal", top2="steel2",
                f="floor3", f2="floor2", f3="hdeck2", h="floor", h2="umbra_black", shape="angular"),
    "hlx": dict(a="helix_white2", a2="ivory2", k="steel2", k2="gunmetal2", t="helix_cyan", t2="teal2", light="helix_glow",
                glow="cyan_dim", cloth="fabric_oat", cloth2="fabric_oat2", bed="fabric_sage", bed2="ivory", top="ivory2", top2="helix_white2",
                f="ter_conc2", f2="hdeck", f3="hdeck3", h="hdeck3", h2="hdeck2", shape="round"),
    "atl": dict(a="atlas_green", a2="atlas_green2", k="gunmetal", k2="dark", t="atlas_cream", t2="atlas_cream2", light="lamp_amber",
                glow="window_dim", cloth="wood_warm", cloth2="wood_warm2", bed="fabric_oat", bed2="atlas_green", top="wood_warm", top2="wood_warm2",
                f="wood_warm2", f2="bark2", f3="wood_warm", h="hdeck2", h2="olive2", shape="box"),
    "crv": dict(a="corv_navy", a2="corv_navy2", k="gunmetal2", k2="dark", t="corv_gold", t2="corv_gold2", light="lamp_amber",
                glow="window_dim", cloth="ivory", cloth2="ivory2", bed="corv_navy", bed2="corv_gold2", top="wood_warm2", top2="bark2",
                f="bark2", f2="umbra_black", f3="wood_warm2", h="floor3", h2="corv_navy2", shape="panel"),
    "umb": dict(a="umbra_black", a2="war_gun2", k="umbra_black", k2="umbra_black2", t="umbra_violet", t2="umbra_violet", light="umbra_seam",
                glow="umbra_violet", cloth="gunmetal2", cloth2="umbra_black", bed="umbra_violet", bed2="gunmetal2", top="war_gun2", top2="umbra_violet",
                f="floor", f2="umbra_black2", f3="floor3", h="floor2", h2="umbra_black2", shape="facet"),
    "tid": dict(a="teal2", a2="gunmetal", k="gunmetal2", k2="dark", t="copper", t2="rusty", light="lamp_amber",
                glow="window_dim", cloth="ochre", cloth2="bark2", bed="atlas_green2", bed2="copper", top="wood_warm2", top2="copper",
                f="floor3", f2="floor2", f3="teal2", h="hdeck2", h2="floor2", shape="round"),
    "hal": dict(a="red2", a2="ivory2", k="bark2", k2="dark", t="brass", t2="gold2", light="lamp_amber",
                glow="window_dim", cloth="ivory", cloth2="ivory2", bed="red2", bed2="brass", top="wood_warm", top2="brass",
                f="wood_warm2", f2="bark2", f3="wood_warm", h="floor3", h2="bark2", shape="round"),
    "ths": dict(a="th_deep2", a2="wood_warm2", k="th_bark", k2="th_bark2", t="th_copper", t2="th_copper2", light="th_bloom",
                glow="th_bloom", cloth="th_oat", cloth2="th_oat2", bed="th_deep", bed2="th_lime2", top="wood_warm", top2="th_copper",
                f="wood_warm2", f2="th_bark2", f3="wood_warm", h="wood_warm2", h2="th_bark2", shape="round"),
    "oru": dict(a="oru_plum", a2="oru_indigo", k="oru_plum3", k2="oru_indigo2", t="gold", t2="gold2", light="oru_glow",
                glow="oru_glow2", cloth="fabric_oat", cloth2="fabric_oat2", bed="oru_indigo", bed2="gold2", top="wood_warm", top2="gold",
                f="oru_stone3", f2="oru_stone2", f3="oru_stone", h="oru_stone", h2="oru_plum3", shape="round"),
}
# what every maker shares (screens, bare steel) as the Thessil have it
THS_SWAP = {"cyan": "th_bloom", "cyan_dim": "th_petal2", "steel": "th_copper", "steel2": "th_copper2", "teal": "th_sage", "teal2": "th_sage2",
            "gunmetal": "th_bark", "gunmetal2": "th_bark2", "engine": "th_bloom", "engine_ring": "th_petal", "engine_halo": "th_petal2",
            "engine_rim": "th_petal2", "engine_dim": "th_petal2"}


# and as the Oruun have it: every screen of theirs is gold
ORU_SWAP = {"cyan": "oru_glow", "cyan_dim": "oru_glow2", "steel": "oru_lilac2", "steel2": "oru_plum2", "teal": "oru_lilac", "teal2": "oru_plum2",
            "gunmetal": "oru_indigo", "gunmetal2": "oru_indigo2", "engine": "oru_glow", "engine_ring": "oru_glow", "engine_halo": "oru_glow2",
            "engine_rim": "oru_glow2", "engine_dim": "oru_glow2"}


def recolour(m, table):
    """Swap materials in a finished piece by name."""
    swap = np.arange(256, dtype=m.g.dtype)
    for a, b in table.items():
        swap[M[a]] = M[b]
    m.g = swap[m.g]
    return m


def oruun(m):
    """A finished piece in the Oruun's own colours."""
    return recolour(m, ORU_SWAP)


def thessil(m):
    """A finished piece in the Thessil's own colours."""
    m.book = "thessil"
    swap = np.arange(256, dtype=m.g.dtype)
    for a, b in THS_SWAP.items():
        swap[M[a]] = M[b]
    m.g = swap[m.g]
    return m


# ================================================================ helpers


def plan(m, s, x0, y0, x1, y1, r=None):
    """Footprint of a body in the maker's shape: cut, rounded or square corners."""
    X, Y = K.xy(m)
    full = (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1)
    w = min(x1 - x0, y1 - y0)
    sh = s["shape"]
    if sh == "round":
        return rr_mask(m, x0, y0, x1, y1, min(r or 4, w / 2.0))
    if sh in ("angular", "facet"):
        c = min(r or (3 if sh == "angular" else 5), w / 2.0)
        dx = np.minimum(X - x0, x1 - X)
        dy = np.minimum(Y - y0, y1 - Y)
        return full & (dx + dy >= c)
    return full


def shell(mask):
    """The outer ring of a 2D mask."""
    return mask & ~K.erode(mask, 1)


def body(m, s, x0, y0, z0, x1, y1, z1, mat, top=None, r=None, rim=None, soft=1):
    """A cabinet in the maker's shape: its top edge bevelled off, `rim` a trim
    line round the top."""
    p = plan(m, s, x0, y0, x1, y1, r)
    z = np.arange(m.sz)
    m.g[np.ix_(range(m.sx), range(m.sy), (z >= z0) & (z < z1 - soft))] = np.where(
        p[:, :, None], M[mat], m.g[:, :, (z >= z0) & (z < z1 - soft)])
    inner = K.erode(p, 1) if soft else p
    for k in range(int(z1 - soft), int(z1)):
        m.g[inner, k] = M[top or mat]
    if rim:
        m.g[shell(p), int(z1 - soft) - 1] = M[rim]
    if s["shape"] == "chunky" and x1 - x0 > 12:
        X, Y = K.xy(m)                                   # corner posts stand proud of the panels
        for cx in (x0 + 1.5, x1 - 1.5):
            post = (np.abs(X - cx) < 1.6) & (Y < y0 + 2) & (Y > y0 - 1.1)
            for k in range(int(z0), int(z1)):
                m.g[post, k] = M[s["k"]]
    return p


def front(m, x0, x1, z0, z1, mat, sink=0, proud=0):
    """Work the south face: colour the front voxel of every (x, z) in a
    rectangle, after sinking it or laying something proud of it."""
    X = np.arange(m.sx) + 0.5 - m.cx
    for i in np.nonzero((X >= x0) & (X <= x1))[0]:
        for k in range(max(0, int(z0)), min(m.sz, int(z1))):
            col = np.nonzero(m.g[i, :, k])[0]
            if not len(col):
                continue
            j = col[0]
            if sink:
                m.g[i, j:j + sink, k] = 0
                j = min(j + sink, m.sy - 1)
            for q in range(proud):
                if j - 1 - q >= 0:
                    m.g[i, j - 1 - q, k] = M[mat]
            m.g[i, j, k] = M[mat]


def door(m, s, x0, x1, z0, z1, mat=None, handle=True):
    """A cupboard door in the maker's manner."""
    mat = mat or s["a"]
    front(m, x0, x1, z0, z1, s["k2"])
    front(m, x0 + 1, x1 - 1, z0 + 1, z1 - 1, mat, proud=1)
    sh = s["shape"]
    if sh == "chunky":
        for bx in (x0 + 2, x1 - 3):
            for bz in (z0 + 2, z1 - 3):
                front(m, bx, bx + 1, bz, bz + 1, "steel", proud=1)
    elif sh == "panel":
        front(m, x0 + 2, x1 - 2, z1 - 3, z1 - 2, s["t"])
        front(m, x0 + 2, x1 - 2, z0 + 2, z0 + 3, s["t"])
    elif sh == "box":
        front(m, x0 + 1, x1 - 1, (z0 + z1) // 2, (z0 + z1) // 2 + 2, s["t"])
    elif sh == "angular":
        front(m, x0 + 1, x0 + 3, z0 + 1, z1 - 1, s["t"])
    elif sh == "round":
        front(m, x0 + 1, x1 - 1, z0 + 1, z0 + 2, s["t"])
    elif sh == "facet":
        front(m, x0 + 1, x0 + 2, z0 + 1, z1 - 1, s["t"])
    if handle and sh != "facet":
        mid = (z0 + z1) // 2
        front(m, x1 - 4, x1 - 3, mid - 2, mid + 3, "steel" if sh != "panel" else s["t"], proud=1)


def screen(m, s, x0, x1, z0, z1, seed=1, hue="cyan"):
    """A lit screen sunk in the south face: rows of readouts on dark glass."""
    rnd = random.Random(seed)
    front(m, x0 - 1, x1 + 1, z0 - 1, z1 + 1, s["k"], proud=1)
    front(m, x0, x1, z0, z1, "glass", sink=1)
    for z in range(int(z0) + 1, int(z1) - 1, 2):
        a = x0 + 1 + rnd.randint(0, 2)
        while a < x1 - 2:
            b = min(a + rnd.randint(2, 6), x1 - 1)
            front(m, a, b, z, z + 1, hue + "_dim" if rnd.random() < 0.6 else hue)
            a = b + rnd.randint(1, 3)


def paint(m, mask, mat):
    m.paint_top(mask, mat)


def cut_top(m, mask, n, mat=None):
    """Sink columns n voxels."""
    h = m.heights()
    for (i, j) in zip(*np.nonzero(mask & (h > n))):
        m.g[i, j, h[i, j] - n:h[i, j]] = 0
        if mat:
            m.g[i, j, h[i, j] - n - 1] = M[mat]


def raise_top(m, mask, n, mat):
    h = m.heights()
    for (i, j) in zip(*np.nonzero(mask)):
        m.g[i, j, h[i, j]:h[i, j] + n] = M[mat]


def cushion(m, x0, y0, x1, y1, z0, z1, mat, seam=None, r=3):
    p = rr_mask(m, x0, y0, x1, y1, r)
    m.g[p, int(z0):int(z1) - 1] = M[mat]
    m.g[K.erode(p, 1), int(z1) - 1] = M[mat]
    if seam:
        X, _ = K.xy(m)
        m.g[K.erode(p, 1) & (np.abs(np.mod(X - x0, max((x1 - x0) / 2.0, 1)) - 0.5) < 0.6) & (X > x0 + 3) & (X < x1 - 3), int(z1) - 1] = M[seam]


# ================================================================ decks


def deck_tile(s, kind, worn=False):
    m = model(32, 32, DECK + 3)
    X, Y = K.xy(m)
    u, v = np.floor(X + 16).astype(int), np.floor(Y + 16).astype(int)
    hold = kind == "hold"
    f, seam, hi = (s["h"], s["h2"], s["f"]) if hold else (s["f"], s["f2"], s["f3"])
    m.box(-16, -16, 0, 16, 16, DECK, s["k"])
    allv = np.ones((32, 32), bool)
    paint(m, allv, f)
    edge = (u == 0) | (v == 0)
    sh = s["shape"]
    # the ship's skin on the deck's own edge, seen where the deck ends
    m.g[:, 0, 2:DECK - 2] = M[s["a2"]]
    m.g[:, 0, 5:7] = M[s["t2"]]
    if hold:
        # work deck: lashing rails sunk flush, a cleat at each corner
        paint(m, edge, seam)
        if sh in ("chunky", "box"):
            tread = ((u + v) % 8 == 3) & (u % 8 < 4) & (v % 8 < 4) & (u > 2) & (v > 2)
            raise_top(m, tread, 1, hi)
        elif sh == "round":
            paint(m, (u % 16 == 8) & (v > 3) & (v < 29), seam)
        elif sh == "facet":
            paint(m, (u + v) % 32 == 0, seam)
        else:
            paint(m, ((u == 16) | (v == 16)), seam)
        ring = np.hypot(u - 4.5, v - 4.5)
        cut_top(m, ring < 2.6, 1, "dark")
        paint(m, (ring < 2.6) & (np.abs(u - 4.5) < 0.6), "steel")
    elif sh == "chunky":                                # bolted tread plate
        paint(m, edge, seam)
        tread = (((u // 4 + v // 4) % 2 == 0) & (u % 4 == 1) & (v % 4 > 0)) | (((u // 4 + v // 4) % 2 == 1) & (v % 4 == 1) & (u % 4 > 0))
        raise_top(m, tread & (u > 4) & (u < 29) & (v > 4) & (v < 29), 1, hi)
        for c in ((2, 2), (30, 2), (2, 30), (30, 30)):
            raise_top(m, (np.abs(u - c[0]) < 1) & (np.abs(v - c[1]) < 1), 1, "steel2")
    elif sh == "angular":                               # armour plate, cut corners
        d = np.minimum(np.minimum(u, 31 - u) + np.minimum(v, 31 - v), 99)
        paint(m, edge | (d < 5), seam)
        paint(m, (d == 5) & ~edge, hi)
        paint(m, (v == 31) & (u > 6) & (u < 26), hi)
        for q in (12, 16, 20):
            paint(m, (v > 12) & (v < 20) & (u == q), seam)
    elif sh == "round":                                 # big soft panels, a hair line between
        paint(m, edge, seam)
        r = rr_mask(m, -15, -15, 16, 16, 6)
        paint(m, ~r, seam)
        paint(m, shell(r), hi)
    elif sh == "box":                                   # planks
        paint(m, v % 8 == 0, seam)
        for row in range(4):
            j = (row * 13 + 5) % 32
            paint(m, (v // 8 == row) & (u == j), seam)
            paint(m, (v // 8 == row) & (v % 8 > 0) & (u > j) & (u < j + 13), hi if row % 2 else f)
            paint(m, (v % 8 == 3 + row % 3) & (v // 8 == row) & (u % 32 > (j + 4) % 32) & (u % 32 < (j + 16) % 32), seam if row % 2 == 0 else f)
    elif sh == "panel":                                 # parquet: four blocks, laid crosswise
        q = (u // 16 + v // 16) % 2 == 0
        paint(m, (q & (u % 16 > 7)) | (~q & (v % 16 > 7)), hi)
        paint(m, (q & (u % 4 == 0)) | (~q & (v % 4 == 0)), "bark2")
        paint(m, edge, seam)
    elif sh == "facet":                                 # triangles
        paint(m, (u + v >= 32), hi)
        paint(m, edge | (u + v == 32) | (u + v == 31), seam)
    if kind == "hall":
        # the aisle: a runner or a guide line, continuous from tile to tile
        ax = np.abs(X)
        if sh == "chunky":
            paint(m, ax < 12, s["h"])
            cut_top(m, (ax < 11) & (v % 4 < 2), 1, "dark")
            paint(m, (ax >= 12) & (ax < 14), s["t2"])
            paint(m, (ax >= 12) & (ax < 14) & ((u + v) % 8 < 4), s["a"])
        elif sh == "angular":
            paint(m, ax < 12, seam)
            paint(m, (ax >= 11) & (ax < 12), s["t2"])
            paint(m, np.abs(v + ax - 16) < 2, s["t2"])
        elif sh == "round":
            paint(m, (ax >= 12) & (ax < 14), "steel2")
            paint(m, (ax >= 12.9) & (ax < 13.9), "cyan_dim")
        elif sh == "box":
            raise_top(m, ax < 12, 1, "fabric_oat2")
            paint(m, (ax < 12) & (ax > 9), s["a2"])
            paint(m, (ax < 9) & (v % 8 < 2), s["cloth2"])
        elif sh == "panel":
            raise_top(m, ax < 13, 1, "corv_navy")
            paint(m, (ax < 12) & (ax >= 11), s["t2"])
            paint(m, (ax + np.abs(Y) < 6) & (ax + np.abs(Y) > 3), s["t2"])
        elif sh == "facet":
            paint(m, ax < 12, f)
            paint(m, (ax >= 11) & (ax < 12), s["t"])
    if worn:
        # used: a patch riveted over an old hole, scuffs where boots turn
        rnd = random.Random(sh)
        if sh in ("chunky", "box", "angular"):
            p = (np.abs(X - 3) < 8) & (np.abs(Y + 2) < 5) & (X + Y < 9)
            if sh != "box" or hold:
                raise_top(m, p, 1, "hdeck3" if hold else hi)
                raise_top(m, p & (np.abs(np.abs(X - 3) - 6) < 0.6) & (np.abs(np.abs(Y + 2) - 3.5) < 0.6), 1, "steel2")
        for _ in range(3 if sh in ("facet", "round", "panel") else 7):
            cx, cy, a = rnd.uniform(-11, 11), rnd.uniform(-11, 11), rnd.uniform(0, 3.1)
            uu, vv = (X - cx) * math.cos(a) + (Y - cy) * math.sin(a), (Y - cy) * math.cos(a) - (X - cx) * math.sin(a)
            paint(m, (np.abs(uu) < rnd.uniform(1.5, 4)) & (np.abs(vv) < 0.7), seam)
        if hold and sh != "round":
            d = np.hypot(X + 6, (Y - 7) * 1.3)
            paint(m, (d < 5) & (d > 1.6), "grime")
    return m


# ================================================================ structure


def wall(s, v=0):
    """A partition across the ship, 32 long and 12 thick, facing south: a dark
    foot, a panelled face, a padded cap with a light under its lip."""
    m = model(32, 14, WALL + 1)
    m.box(-16, -3, 0, 16, 5, WALL, s["k"])
    m.box(-16, -4, DECK + 4, 16, -3, WALL - 3, s["a2"])
    front(m, -16, 16, DECK, DECK + 3, s["k2"])
    sh = s["shape"]
    lo, hi = DECK + 5, WALL - 5
    if v == 0:
        if sh == "round":
            for x in (-16, 0):
                front(m, x + 1, x + 15, lo, hi, s["a"], proud=1)
            front(m, -16, 16, lo + 3, lo + 4, s["t"])
        elif sh == "box":
            for x in (-16, 0):
                front(m, x + 1, x + 15, lo, hi, s["a"], proud=1)
                front(m, x + 3, x + 13, lo + 2, lo + 7, s["t"], proud=1)
        elif sh == "chunky":
            front(m, -14, 14, lo, hi, s["a2"], proud=1)
            for x in (-16, 13):
                front(m, x, x + 3, DECK, WALL - 2, s["a"], proud=2)
            for x in range(-10, 11, 5):
                front(m, x, x + 1, lo + 1, hi - 1, s["k2"])
        elif sh == "angular":
            front(m, -15, 15, lo, hi, s["a"], proud=1)
            for k in range(8):
                front(m, -12 + k, -8 + k, lo + k, lo + k + 1, s["t"])
        elif sh == "panel":
            for x in (-16, 0):
                front(m, x + 2, x + 14, lo - 1, hi, s["t2"], proud=1)
                front(m, x + 3, x + 13, lo, hi - 1, s["a"])
        else:
            for k in range(hi - lo):
                front(m, -16 + k, 16 - k, lo + k, lo + k + 1, s["a"], proud=1)
            front(m, -16, 16, lo, lo + 1, s["t"])
    elif v == 1:
        front(m, -15, 15, lo - 1, hi + 1, s["a"], proud=1)
        screen(m, s, -11, 4, lo, hi, seed=3)
        for i, x in enumerate((8, 11)):
            for z in (lo + 1, lo + 5, lo + 9):
                front(m, x, x + 2, z, z + 2, ("lamp_green", s["light"], "steel")[(i + z) % 3], proud=1)
    else:
        for x in (-15, 3):
            door(m, s, x, x + 12, lo - 1, hi + 1)
        front(m, -2, 2, lo + 2, hi, s["k"], proud=2)
        front(m, -1, 1, lo + 3, hi - 1, "window" if s["light"] != "umbra_seam" else "umbra_seam", proud=1)
    # the cap
    m.box(-16, -5, WALL - 3, 16, 6, WALL, s["a"] if sh != "chunky" else s["a2"])
    front(m, -16, 16, WALL - 4, WALL - 3, s["glow"])
    X, Y = K.xy(m)
    paint(m, (Y < -4) | (Y > 5), s["t"])
    if sh == "chunky":
        paint(m, (np.abs(Y - 0.5) < 2), s["t2"])
        paint(m, (np.abs(Y - 0.5) < 2) & (np.mod(X + Y, 8) < 4), s["a"])
    elif sh in ("box", "panel"):
        paint(m, (np.abs(Y - 0.5) < 2.6), s["top"])
        paint(m, (np.abs(np.abs(X) - 15.5) < 0.6) & (np.abs(Y - 0.5) < 2.6), s["top2"])
    elif sh == "round":
        paint(m, np.abs(X + 15.5) < 0.6, s["a2"])
    elif sh == "angular":
        paint(m, np.abs(Y - 0.5) < 1.1, s["k2"])
    return m


def hatch(s):
    """The way through a partition: a heavy frame in the maker's shape, a lit
    sill, the door slid back into its pockets."""
    m = model(36, 16, WALL + 5)
    X, Y = K.xy(m)
    for sx in (-1, 1):
        x0, x1 = (8, 17) if sx > 0 else (-17, -8)
        body(m, s, x0, -6, 0, x1, 7, WALL + 4, s["a"], top=s["a2"], r=3, soft=2)
        front(m, x0 + 2, x1 - 2, DECK + 3, DECK + 7, s["t"], proud=1)
        front(m, x0 + 2, x1 - 2, WALL - 10, WALL - 4, s["k2"], sink=1)
        front(m, x0 + 3, x1 - 3, WALL - 9, WALL - 5, "lamp_green_dim" if s["shape"] != "facet" else "umbra_seam")
        edge = 8 if sx > 0 else -9
        m.box(edge, -5, DECK, edge + 1, 6, WALL + 2, s["t"])
        m.box((6 if sx > 0 else -8), -1, DECK, (8 if sx > 0 else -6), 2, WALL - 1, "steel2")       # the leaf's edge
    m.box(-8, -6, 0, 8, 7, DECK, s["k2"])
    paint(m, (np.abs(X) < 8), s["k"])
    paint(m, (np.abs(X) < 8) & ((np.abs(Y + 4.5) < 0.6) | (np.abs(Y - 5.5) < 0.6)), s["t"])
    paint(m, (np.abs(X) < 8) & (np.abs(Y - 0.5) < 1.1), "dark")
    if s["shape"] == "chunky":
        paint(m, (np.abs(X) > 9) & (Y < 6) & (Y > -5) & (np.mod(np.floor(X + Y), 6) < 3), s["t"])
    elif s["shape"] != "facet":
        paint(m, (np.abs(X) > 11) & (np.abs(X) < 14) & (np.abs(Y - 0.5) < 3), s["t"])
    return m


def leaf(s):
    """The door of a bulkhead hatch, shut: it comes up out of the sill."""
    m = model(18, 10, WALL + 1)
    m.box(-8, -3, DECK, 8, 3, WALL, s["k"])
    front(m, -7, 7, DECK + 2, WALL - 2, s["a"], proud=1)
    front(m, -7, 7, DECK + 9, DECK + 12, "hazard_k", proud=1)
    for x in range(-7, 7, 4):
        front(m, x, x + 2, DECK + 9, DECK + 12, "opt_yellow", proud=1)
    front(m, -2, 2, WALL - 7, WALL - 4, "lamp_red", proud=1)
    X, Y = K.xy(m)
    paint(m, (np.abs(X) < 8) & (np.abs(Y) < 1), s["t"])
    return m


def side(s):
    """The lining along the west side of the deck (a tile of it): a padded
    ledge with a light under it, stepping down to the deck."""
    m = model(12, 32, 34)
    X, Y = K.xy(m)
    v = np.floor(Y + 16).astype(int)
    m.box(-6, -16, 0, 0, 16, 32, s["k"])
    m.box(-6, -16, 26, 1, 16, 32, s["a"])
    m.box(0, -16, DECK, 3, 16, 24, s["a2"])
    m.box(3, -16, DECK, 5, 16, DECK + 3, s["k2"])
    sh = s["shape"]
    top = X < 1
    paint(m, (X > 0) & (X < 1), s["t"])
    paint(m, (X >= 1) & (X < 3), s["a2"])
    paint(m, (X >= 2) & (X < 3), s["glow"] if sh not in ("round",) else "cyan_dim")
    if sh == "chunky":
        paint(m, top & (v % 16 < 2), s["k2"])
        paint(m, top & (np.abs(v % 16 - 8) < 1) & (np.abs(X + 3) < 1), "steel")
    elif sh == "angular":
        paint(m, top & (v % 32 < 1), s["k2"])
        paint(m, top & (v > 12) & (v < 20) & (X > -4) & (X < 0) & ((v + np.floor(X)) % 4 < 2), s["t"])
    elif sh == "box":
        paint(m, top & (v % 32 < 1), s["a2"])
        paint(m, top & (X < 0) & (v > 10) & (v < 22), s["t"])
        m.box(-5, -3, 32, 0, 3, 33, "fabric_oat2")                 # a strap over the pad
    elif sh == "panel":
        paint(m, top & (X < 0) & ((v == 2) | (v == 29)), s["t2"])
    elif sh == "facet":
        paint(m, top & (np.abs(v - 16 - X * 2) < 1.2), s["t"])
    else:
        paint(m, top & (v % 32 < 1), "steel2")
    return m


def post(s):
    """A hull frame standing in the lining, its arm reaching in over the deck
    with a work lamp on the end (west side)."""
    m = model(28, 14, 54)
    X, Y = K.xy(m)
    sh = s["shape"]
    m.box(-13, -5, 0, -4, 5, 5, s["k2"])
    body(m, s, -13, -4, 5, -6, 4, 50, s["a"] if sh not in ("chunky",) else s["k"], r=2, soft=1)
    front(m, -12, -7, 18, 26, s["t"], proud=1)
    front(m, -11, -8, 36, 40, s["k2"], sink=1)
    for k in range(17):
        z = 40 + 6 * math.sin(k / 16.0 * 1.57) if sh in ("round", "panel") else 40 + min(k, 7) * 0.9
        m.box(-8 + k, -2, z, -6 + k, 2, z + 3.4, s["a2"] if k % 5 else s["t"])
    m.box(6, -4, 39, 13, 4, 45, s["k"])
    m.box(6, -4, 45, 13, 4, 47, s["a"])
    m.box(7, -3, 38, 12, 3, 40, "lamp_amber" if sh != "facet" else "umbra_seam")
    front(m, 7, 12, 40, 43, "window" if sh != "facet" else "umbra_violet", proud=1)
    if sh == "chunky":
        front(m, -13, -6, 6, 16, s["t"])
        for k in range(6, 16):
            front(m, -13 + (k % 4), -11 + (k % 4), k, k + 1, s["t2"])
    return m


def nose(s):
    """The glazed nose: a tapered deck, a coaming and raked panes in the
    maker's frame, the nose instruments under the glass."""
    m = model(160, 64, 32)
    X, Y = K.xy(m)
    half = 80 - np.clip(Y + 20, 0, 52) / 52.0 * 44.0
    if s["shape"] == "round":
        half = 80 - (np.clip(Y + 20, 0, 52) / 52.0) ** 2 * 46.0
    elif s["shape"] in ("chunky", "box"):
        half = 78 - np.floor(np.clip(Y + 20, 0, 52) / 13.0) * 9.0
    full = (np.abs(X) < half) & (Y < 32)
    for z in range(DECK):
        m.g[full, z] = M[s["k"]]
    u, v = np.floor(X + 80).astype(int), np.floor(Y + 32).astype(int)
    paint(m, full, s["f"])
    paint(m, full & ((u % 32 == 0) | (v % 32 == 0)), s["f2"])
    inner = K.erode(full, 7) | (full & (Y < -27) & (np.abs(X) < half - 7))
    rim = full & ~inner
    for z in range(DECK, 20):
        m.g[rim, z] = M[s["a"]]
    cap = rim & K.erode(full, 1)
    m.g[cap, 20] = M[s["t"]]
    pane = rim & K.erode(full, 2) & ~K.erode(full, 4)
    for z in range(20, 30):
        m.g[pane, z] = M["glass"]
    bars = pane & (np.floor(np.abs(X)) % 24 < 3)
    for z in range(20, 31):
        m.g[bars, z] = M[s["a"]]
    m.g[pane, 30] = M[s["a2"]]
    m.g[full & ~K.erode(full, 1), 4:8] = M[s["t2"]]
    ledge = K.erode(full, 7) & ~K.erode(full, 11) & (Y > -20)
    for z in range(DECK, DECK + 5):
        m.g[ledge, z] = M[s["k"]]
    m.g[ledge & (np.floor(X) % 9 < 3) & (np.floor(Y) % 5 < 3), DECK + 5] = M[s["light"] if s["shape"] != "round" else "cyan"]
    m.g[ledge & (np.floor(X) % 9 == 5) & (np.floor(Y) % 5 < 3), DECK + 5] = M["cyan_dim"]
    # sensor bay: a round hatch in the middle of the nose
    d = np.hypot(X, Y - 2)
    for a, b, c in ((13, 15, s["t"]), (4, 6, s["f2"])):
        paint(m, (d >= a) & (d < b), c)
    paint(m, (d >= 6) & (d < 13) & (np.abs(np.mod(np.degrees(np.arctan2(Y - 2, X)), 45) - 22) < 3), s["f2"])
    return m


def ramp(s):
    """Stern ramp: 96 wide, 64 long, from the deck (north) to the floor."""
    m = model(96, 64, DECK + 9)
    X, Y = K.xy(m)
    t = (Y + 32) / 64.0
    h = np.clip(np.floor(t * DECK) + 1, 1, DECK).astype(int)
    full = np.abs(X) < 44
    zz = np.arange(m.sz)[None, None, :]
    m.g[full[:, :, None] & (zz < h[:, :, None])] = M[s["k"]]
    paint(m, full, "steel2" if s["shape"] != "facet" else "floor3")
    v = np.floor(Y + 32).astype(int)
    raise_top(m, full & (v % 6 < 2) & (np.abs(X) < 36), 1, "steel" if s["shape"] != "facet" else s["t"])
    edge = full & (np.abs(X) >= 37)
    paint(m, edge, s["t"])
    if s["shape"] in ("chunky", "box", "angular"):
        paint(m, edge & (np.mod(np.floor(X) + np.floor(Y), 12) < 6), s["t2"] if s["shape"] != "box" else "hazard_k")
    for y in (-14, 14):
        paint(m, full & (np.abs(Y - y) < 0.6), "dark")
    rail = (np.abs(X) >= 44) & (Y > -26)
    m.g[rail[:, :, None] & (zz < h[:, :, None] + 5)] = M[s["a2"]]
    m.g[rail[:, :, None] & (zz == h[:, :, None] + 5)] = M[s["a"]]
    lamps = rail & (np.abs(np.abs(X) - 45.5) < 1.1) & (v % 16 < 3)
    m.g[lamps[:, :, None] & (zz == h[:, :, None] + 5)] = M[s["light"]]
    m.anchor("top", 0, -28)
    m.anchor("bottom", 0, 28)
    m.extra["rise"] = 6
    return m


def engine(s):
    """Drive unit, nozzle facing south: a real bell in a braced housing."""
    h = FK.Hull(24, 24, 18, f=0.5)
    h.bell(-12, 0, 8.5, 7.0, length=7.0, band=s["t2"], key=False)
    m = model(48, 50, 36)
    g = np.rot90(h.g, 1, (0, 1))
    m.g[:, 0:48, :][g != 0] = g[g != 0]
    X, Y = K.xy(m)
    b = model(48, 50, 36)
    body(b, s, -21, -9, 2, 21, 24, 32, s["a"], top=s["a2"], r=6, rim=s["t"], soft=2)
    m.g[(m.g == 0) & (b.g != 0)] = b.g[(m.g == 0) & (b.g != 0)]
    hts = m.heights()
    roof = (Y > -8) & (hts >= 31)
    cut_top(m, roof & (np.abs(X) < 13) & (Y > -2) & (Y < 18), 2, "dark")
    slat = (np.abs(X) < 13) & (Y > -2) & (Y < 18) & (np.floor(Y) % 4 < 2)
    raise_top(m, slat, 1, "steel2")
    paint(m, (np.abs(X) < 13) & (Y > -2) & (Y < 18) & (np.floor(Y) % 4 == 2), "engine_dim")
    for x in (-17, 17):
        for y in range(-7, 22):
            m.g[(np.abs(X - x) < 1.6) & (np.abs(Y - y) < 0.6), 32:34] = M["copper" if x < 0 else s["t2"]]
        for y in (-2, 8, 18):
            m.box(x - 2.4, y, 31, x + 2.4, y + 2, 35, "steel2")
    return m


# ================================================================ bridge


def helm(s):
    """Flight console: a wide desk wrapped round the pilot, three raised
    screens, throttle, switch rows, a mug left on the end."""
    m = model(88, 28, 28)
    X, Y = K.xy(m)
    p = plan(m, s, -43, -6, 43, 12, 6) & ~((np.abs(X) < 11) & (Y < -3))
    for z in range(0, 14):
        m.g[p if z > 1 else K.erode(p, 1), z] = M[s["a2"] if z > 9 else s["k"]]
    m.g[shell(p), 11] = M[s["t"]]
    front(m, -40, 40, 3, 4, s["glow"])
    paint(m, p, s["k"])
    paint(m, K.erode(p, 1) & (Y > 2), s["a"])
    # the keyboard shelf: lit keys in rows
    keys = K.erode(p, 2) & (Y < 1) & (Y > -5)
    paint(m, keys, s["k2"])
    paint(m, keys & (np.floor(X) % 3 != 0) & (np.floor(Y) % 2 == 0), "steel2")
    for x, c in ((-36, "lamp_red"), (-30, "lamp_amber"), (-24, "lamp_green"), (24, "cyan"), (30, "lamp_amber"), (36, "lamp_green")):
        paint(m, keys & (np.abs(X - x) < 1.6) & (np.floor(Y) == -2), c)
    # screens
    for k, cx in enumerate((-28, 0, 28)):
        w = 12 if k != 1 else 14
        body(m, s, cx - w, 5, 13, cx + w, 11, 27, s["a"], r=2)
        front(m, cx - w + 1, cx + w - 1, 14, 25, "glass", sink=1)
        rnd = random.Random(k)
        for z in range(15, 25, 2):
            a = cx - w + 3 + rnd.randint(0, 3)
            b = cx + w - 3 - rnd.randint(0, 9)
            front(m, a, b, z, z + 1, "cyan" if z % 4 == 3 else "cyan_dim")
        if k == 1:
            for i, z in enumerate((17, 18, 19, 20, 21, 22)):
                front(m, cx + 2, cx + 3 + i % 4 * 2, z, z + 1, "cyan")
        else:
            front(m, cx + 4 * (k - 1), cx + 4 * (k - 1) + 3, 18, 22, s["light"] if s["shape"] != "facet" else "umbra_seam")
        paint(m, (np.abs(X - cx) < w - 1) & (Y > 6) & (Y < 8) & (m.heights() > 24), s["t"])
    # throttle quadrant and a stick
    m.box(13, -5, 13, 19, 1, 15, s["k"])
    m.box(15, -3, 15, 17, -1, 19, "steel")
    m.box(14, -4, 18, 18, 0, 20, s["t"])
    x, y, z = m._grid()
    q = np.hypot(x + 38, y + 1)
    m.fill((q < 2.6) & (z >= 14) & (z < 19), "ivory")
    m.fill((q < 1.6) & (z >= 18) & (z < 19), "bark2")
    m.anchor("use", 0, -18)
    return m


def seat(s, crew=False):
    """Pilot seat facing north; the back is towards you. A deep shell on a
    rail, padded, harness over the top, sticks on the armrests."""
    m = model(26, 28, 36)
    X, Y = K.xy(m)
    w = 8 if crew else 9
    m.box(-3, -4, 0, 3, 9, 3, "steel2")                             # rail
    m.box(-4, -2, 3, 4, 5, 9, s["k"])
    body(m, s, -w, -6, 9, w, 9, 13, s["a2"], r=3)
    cushion(m, -w + 1, -4, w - 1, 8, 12, 15, s["cloth"], s["cloth2"])
    # the shell: tall, narrowing to a headrest
    for z in range(9, 34):
        hw = w - (0 if z < 25 else (z - 25) * 0.55)
        lean = (z - 9) * 0.12
        sh = (np.abs(X) < hw) & (Y > -8 - lean) & (Y < -4 - lean)
        if s["shape"] in ("round", "panel"):
            sh &= ~((np.abs(X) > hw - 1.5) & (Y < -7 - lean))
        m.g[sh, z] = M[s["a"]]
        m.g[(np.abs(X) < hw - 1.6) & (Y >= -4 - lean) & (Y < -2 - lean) & (z > 12), z] = M[s["cloth"]]
    front(m, -w + 3, w - 3, 14, 24, s["a2"], sink=1)
    front(m, -1, 1, 13, 32, s["t"])
    if not crew:
        front(m, -w + 1, w - 1, 25, 27, s["t"])
    front(m, -4, 4, 28, 32, s["cloth2"], proud=1)
    for sx in (-3.5, 3.5):                                           # harness over the shoulders
        m.box(sx - 1, -12, 31, sx + 1, -6, 33, s["t"])
    for sx in (-1, 1):
        x0 = w if sx > 0 else -w - 3
        body(m, s, x0, -6, 11, x0 + 3, 9, 17, s["k"], r=1, soft=0)
        paint(m, (X > x0) & (X < x0 + 3) & (Y > -5) & (Y < 5), s["cloth2"])
        if not crew:
            m.box(x0 + 1, 5, 17, x0 + 2.5, 7, 22, "dark")
            m.box(x0 + 0.5, 4.5, 21, x0 + 3, 7.5, 23, s["t"])
    m.anchor("seat", 0, 2)
    m.extra["facing"] = "-y"
    return m


# ================================================================ cabin


def bench(s):
    """Crafting bench: a counter on drawers, a lit pegboard of tools, a small
    fabricator with its arm, a vice, bins, a part half made."""
    m = model(64, 32, 44)
    X, Y = K.xy(m)
    body(m, s, -31, -5, 0, 31, 14, 15, s["a2"], r=3)
    for x0 in (-29, -9, 13):
        w = 16 if x0 != -9 else 20
        for z in (2, 8):
            door(m, s, x0, x0 + w, z, z + 6, handle=False)
            front(m, x0 + w / 2 - 3, x0 + w / 2 + 3, z + 3, z + 4, "steel", proud=1)
    body(m, s, -32, -8, 15, 32, 14, 18, s["top"], top=s["top"], r=3, rim=s["t"])
    m.box(-31, 10, 17, 31, 14, 42, s["k"])
    front(m, -29, 29, 20, 39, s["k2"], sink=1)
    m.box(-32, 7, 39, 32, 14, 43, s["a"])
    front(m, -28, 28, 39, 40, "window")
    # tools
    tools = [(-26, 25, 36, "steel", s["t"]), (-22, 27, 37, "steel2", "wood_warm"), (-17, 24, 35, "steel", s["a"]), (-13, 28, 37, "steel", "orange"),
             (15, 26, 36, "steel", "wood_warm"), (20, 24, 36, "steel2", s["t"])]
    for x, z0, z1, a, b in tools:
        m.box(x - 1, 9, z0, x + 1, 11, z1, a)
        m.box(x - 1, 8, z0, x + 1, 11, z0 + 5, b)
        m.box(x - 2.5, 9, z1 - 2, x + 2.5, 11, z1, a)
    x, y, z = m._grid()
    coil = np.hypot(x - 26, z - 31)
    m.fill((coil < 4.2) & (coil > 1.8) & (y > 8) & (y < 11), "copper")
    # fabricator: a plate of light under a gantry
    m.box(-9, -4, 18, 9, 8, 20, s["k"])
    paint(m, (np.abs(X) < 7) & (Y > -3) & (Y < 7) & (m.heights() == 20), "cyan_dim")
    paint(m, (np.abs(X) < 7) & (Y > -3) & (Y < 7) & (m.heights() == 20) & ((np.floor(X) % 4 == 0) | (np.floor(Y) % 4 == 0)), "cyan")
    for sx in (-9, 7):
        m.box(sx, 2, 20, sx + 2, 5, 33, s["a"])
    m.box(-9, 2, 32, 9, 5, 35, s["a"])
    m.box(-1, 0, 25, 3, 5, 33, s["t"])
    m.box(0, 1, 22, 2, 3, 25, "cyan")
    m.ellipsoid((-3, 0, 21), (3, 2.4, 2), "copper")
    # vice, bins, a rag
    m.box(-27, -6, 18, -20, 0, 22, "gunmetal")
    m.box(-27, -4, 21, -24, -1, 25, "steel")
    m.box(-22, -4, 21, -20, -1, 25, "steel")
    line3(m, (-30, -3, 23), (-18, -3, 23), "steel2")
    for i, c in enumerate((s["t"], s["a"], "teal")):
        x0 = 13 + i * 6
        body(m, s, x0, -5, 18, x0 + 5, 3, 23, c, r=1, soft=0)
        cut_top(m, (X > x0 + 1) & (X < x0 + 4) & (Y > -4) & (Y < 2), 2, ("steel", "copper", "steel2")[i])
    m.anchor("use", 0, -20)
    return m


def bunk(s):
    """Crew bunk along the side of the ship: a berth in a shell with drawers
    under it, a made bed that has been slept in, a reading lamp, a shelf."""
    m = model(28, 62, 30)
    X, Y = K.xy(m)
    body(m, s, -13, -30, 0, 13, 30, 9, s["a2"], r=4)
    body(m, s, -14, -31, 8, 14, 31, 13, s["a"], r=5, rim=s["t"])
    door(m, s, -10, 10, 1, 8)
    cut_top(m, plan(m, s, -11, -28, 11, 28, 4), 3, s["k"])
    # head end: a shelf over the pillow with its lamp, a book, a photo
    body(m, s, -13, 26, 12, 13, 31, 26, s["a"], r=3, rim=s["t"])
    front(m, -10, 10, 15, 22, s["k2"], sink=2)
    front(m, -8, -3, 15, 20, "red2" if s["shape"] != "facet" else "gunmetal", proud=1)
    front(m, -3, -1, 15, 21, "blue2" if s["shape"] != "facet" else "gunmetal2", proud=1)
    front(m, 3, 8, 16, 21, "window", proud=1)
    m.box(-2, 27, 26, 3, 30, 28, "lamp_amber" if s["shape"] != "facet" else "umbra_seam")
    m.box(-11, 27, 26, -5, 30, 27, "ivory2")
    cushion(m, -11, -28, 11, 25, 10, 14, "ivory", r=3)
    cushion(m, -8, 15, 8, 25, 13, 17, "white", r=3)
    m.g[rr_mask(m, -5, 17, 5, 23, 2), 16] = M["ivory"]
    # the blanket, thrown back at one corner
    bl = rr_mask(m, -12, -29, 12, 13, 3) & ~((X > 2) & (Y > 5 - (X - 2) * 0.6))
    for z in range(13, 16):
        m.g[bl, z] = M[s["bed"]]
    m.g[bl & (Y < -14) & (Y > -20), 15] = M[s["bed2"]]
    m.g[bl & (np.abs(Y + 24) < 0.6), 15] = M[s["bed2"]]
    fold = bl & (Y > 7 - np.maximum(X - 2, 0) * 0.6)
    m.g[fold, 16] = M[s["bed2"]]
    for a, b in ((-6, 0.35), (4, -0.25)):                          # rumples
        m.g[bl & (np.abs(X - a - Y * b) < 1.0) & (Y > -12) & (Y < 5), 16] = M[s["bed"]]
    return m


def locker(s, tiny=False):
    w, h, d = (10, 34, 7) if tiny else (15, 46, 9)
    m = model(w * 2 + 2, d * 2 + 4, h + 4)
    X, Y = K.xy(m)
    body(m, s, -w, -d + 1, 0, w, d + 1, h, s["a2"], top=s["a"], r=3, rim=s["t"])
    if tiny:
        door(m, s, -w + 1, w - 1, 3, h - 3)
        front(m, -4, 4, h - 12, h - 7, s["k2"], sink=1)
    else:
        for x0 in (-w + 1, 0):
            door(m, s, x0, x0 + w - 1, 3, h - 3)
            for z in (h - 12, h - 9):
                front(m, x0 + 3, x0 + 9, z, z + 1, s["k2"], sink=1)
        front(m, -w + 4, -w + 9, 24, 30, "ivory", proud=1)           # a name card
        front(m, -w + 5, -w + 8, 26, 27, s["t2"])
        m.box(-9, -5, h, 3, 4, h + 3, "wood_warm2" if s["shape"] != "facet" else "gunmetal2")   # a kit bag thrown on top
        paint(m, (np.abs(X + 3) < 1) & (Y > -5) & (Y < 4), "fabric_oat2")
    front(m, w - 4, w - 2, h - 6, h - 4, "lamp_green", proud=1)
    return m


def galley(s):
    """Galley: a counter with a hob and a sink, a coffee machine, pans on
    hooks, cupboards with light under them."""
    m = model(64, 26, 46)
    X, Y = K.xy(m)
    x, y, z = m._grid()
    body(m, s, -31, -6, 0, 31, 11, 17, s["a2"], r=3)
    for i, x0 in enumerate((-29, -14, 1, 16)):
        door(m, s, x0, x0 + 13, 2, 16)
        if i == 1:
            front(m, x0 + 2, x0 + 11, 5, 12, "glass", proud=0)       # the oven, something in it
            front(m, x0 + 3, x0 + 10, 5, 7, "ember")
    body(m, s, -32, -9, 17, 32, 11, 20, s["top"], r=3, rim=s["top2"])
    m.box(-31, 8, 19, 31, 11, 45, s["a2"])
    paint(m, (np.abs(Y - 7) < 0.6) & (np.abs(X) < 30) & (m.heights() == 20), s["t"])
    # wall cupboards
    body(m, s, -32, 1, 32, 32, 12, 45, s["a"], r=2, rim=s["t"])
    for x0 in (-30, -10, 10):
        front(m, x0, x0 + 19, 34, 43, s["k2"])
        front(m, x0 + 1, x0 + 18, 35, 42, s["a"])
        front(m, x0 + 8, x0 + 12, 36, 37, "steel", proud=1)
    m.box(-29, 3, 31, 29, 6, 32, "window")
    # hob, a pan and a pot on it
    m.box(-28, -6, 20, -10, 5, 21, "umbra_black")
    for cx, cy in ((-23, -2), (-14, 1)):
        q = np.hypot(X - cx, Y - cy)
        paint(m, (q < 4) & (q > 2.4) & (m.heights() == 21), "ember")
    q = np.hypot(x + 14, y - 1)
    m.fill((q < 4.4) & (z >= 21) & (z < 26), "steel")
    m.fill((q < 3.4) & (z >= 24) & (z < 26), "ochre2")
    m.box(-10, 0, 24, -6, 2, 25, "dark")
    # sink with a tap
    cut_top(m, (X > -4) & (X < 9) & (Y > -5) & (Y < 5) & (m.heights() == 20), 2, "steel2")
    line3(m, (2, 6, 20), (2, 6, 27), "steel", r=0.8)
    line3(m, (2, 6, 27), (2, 1, 27), "steel", r=0.8)
    # coffee machine, mugs, a board with bread
    body(m, s, 13, -2, 20, 21, 7, 31, s["t"], r=2)
    front(m, 14, 20, 22, 26, "dark", sink=2)
    front(m, 15, 17, 28, 30, "lamp_red", proud=1)
    for cx, c in ((16.5, "ivory"), (25, s["a"]), (28.5, "ivory")):
        yy = -4 if cx < 20 else 3
        q = np.hypot(x - cx, y - yy)
        m.fill((q < 1.8) & (z >= 20) & (z < 24), c)
        m.fill((q < 1.0) & (z >= 23) & (z < 24), "bark2")
    m.box(22, -7, 20, 31, -2, 21, "wood_warm" if s["top"] != "wood_warm" else "bark")
    m.ellipsoid((26, -4.5, 22), (3.4, 1.9, 2), "ochre")
    for i, cx in enumerate((-26, -20)):                                # pans hung under the cupboards
        q = np.hypot(x - cx, z - 27)
        m.fill((q < 2.8) & (y >= 6) & (y < 8), ("copper", "steel")[i])
        m.box(cx - 0.6, 6, 29, cx + 0.6, 7.4, 32, "dark")
    return m


def fridge(s):
    """Fridge: a lit cabinet behind a glass front; the food is vx_sc_food_*."""
    m = model(30, 20, 50)
    body(m, s, -14, -8, 0, 14, 9, 48, s["a"], top=s["a2"], r=3, rim=s["t"])
    m.box(-11, -9, 6, 11, 0, 44, "empty")
    m.box(-11, 0, 6, 11, 1, 44, "cyan_dim")
    for zz in (6, 15, 24, 33):                                      # shallow, or their tops hide the food
        m.box(-11, -5, zz, 11, 0, zz + 1, "steel2")
        m.box(-11, -6, zz, 11, -5, zz + 1, "cyan_dim")
    m.box(-11, -6, 43, 11, 0, 44, "lamp_white")
    front(m, -13, 13, 1, 5, s["k"])
    front(m, 9, 11, 16, 30, "steel", proud=2)
    front(m, -12, -11, 6, 44, s["t"])
    return m


def food(n):
    """What stands on the fridge's shelves when n of four are stocked."""
    m = model(30, 20, 50)
    x, y, z = m._grid()
    rnd = random.Random(4)
    cols = ("orange2", "fabric_sage", "red", "gold", "teal", "ivory", "blue2", "ochre")
    for si, zz in enumerate((7, 16, 25, 34)):
        cx = -9.5
        while cx < 7:
            c = cols[rnd.randint(0, 7)]
            hgt = rnd.randint(4, 7)
            r = rnd.choice((1.5, 1.8, 2.2))
            if si < n:
                if rnd.random() < 0.5:
                    q = np.hypot(x - cx, y + 2.6)
                    m.fill((q < r) & (z >= zz) & (z < zz + hgt), c)
                    m.fill((q < 1.0) & (z >= zz + hgt) & (z < zz + hgt + 1), "steel")
                else:
                    m.box(cx - r, -5, zz, cx + r, -1, zz + hgt - 1, c)
                    m.box(cx - r, -5, zz + 1, cx + r, -4, zz + 3, "ivory")
            cx += r * 2 + 1.2
    return m


def med_station(s):
    """Wall med station: a white cabinet with the cross lit, trays of
    medpens, a scanner on its cradle."""
    m = model(30, 20, 44)
    X, Y = K.xy(m)
    c = "helix_white" if s["shape"] != "facet" else s["a"]
    body(m, s, -14, -6, 0, 14, 9, 18, s["a2"], r=3)
    door(m, s, -12, 0, 2, 16)
    door(m, s, 1, 13, 2, 16)
    body(m, s, -15, -8, 18, 15, 9, 21, "steel2", r=3)
    body(m, s, -14, 3, 20, 14, 9, 42, c, top=s["a"], r=2, rim=s["t"])
    front(m, -11, 1, 24, 38, s["k2"], sink=1)
    front(m, -7, -3, 25, 37, "lamp_green_dim", proud=1)
    front(m, -11, 1, 29, 33, "lamp_green_dim", proud=1)
    front(m, -6, -4, 26, 36, "lamp_green")
    front(m, -10, 0, 30, 32, "lamp_green")
    screen(m, s, 4, 12, 28, 38, seed=9)
    for i in range(4):
        m.box(-12 + i * 3, -6, 21, -10.6 + i * 3, 0, 23, ("red", "ivory", "teal", "red")[i])
    m.box(4, -6, 21, 11, 0, 23, "dark")
    m.box(5, -5, 23, 10, -1, 25, c)
    paint(m, (X > 6) & (X < 9) & (Y > -4) & (Y < -2), "cyan")
    return m


def med_bed(s):
    """Med bay bed, long in y: a padded couch in a shell, side lights, the
    scanner arch over the head."""
    m = model(28, 58, 38)
    X, Y = K.xy(m)
    c = "helix_white" if s["shape"] != "facet" else s["a"]
    body(m, s, -8, -20, 0, 8, 20, 8, s["k"], r=4)
    body(m, s, -12, -27, 7, 12, 27, 13, c, r=6, rim="lamp_green_dim")
    cushion(m, -10, -25, 10, 13, 12, 16, "teal2" if s["shape"] != "atl" else s["cloth"], "teal", r=4)
    cushion(m, -7, 14, 7, 23, 12, 18, "ivory", r=3)
    m.g[rr_mask(m, -10, -25, 10, -8, 3), 16] = M["ivory"]
    paint(m, (np.abs(X) < 9) & (np.abs(Y + 10) < 0.6), "ivory2")
    for sx in (-13, 11):
        body(m, s, sx, 8, 0, sx + 2, 16, 36, c, r=1, soft=0)
    m.box(-13, 8, 33, 13, 16, 37, c)
    paint(m, (np.abs(X) < 13) & (np.abs(Y - 12) < 1.1), "cyan")
    front(m, -11, 11, 33, 34, "cyan")
    front(m, -4, 4, 9, 11, "red", proud=1)
    front(m, -1, 1, 8, 12, "red", proud=1)
    return m


def jump_seat(s):
    """Fold-down jump seat with its harness, back to the north wall."""
    m = model(24, 20, 38)
    X, Y = K.xy(m)
    body(m, s, -11, 3, 0, 11, 8, 36, s["a2"], r=2, rim=s["t"])
    cushion(m, -8, -7, 8, 4, 10, 15, s["cloth"], s["cloth2"])
    m.box(-9, -6, 9, 9, 4, 10, s["k"])
    front(m, -8, 8, 15, 32, s["cloth"], proud=2)
    front(m, -8, 8, 23, 24, s["cloth2"])
    for sx in (-6, 4):
        front(m, sx, sx + 2, 15, 33, s["t"], proud=1)
    front(m, -2, 2, 15, 18, "steel", proud=1)
    m.box(-9, 1, 27, -6, 5, 33, s["a"])
    m.box(6, 1, 27, 9, 5, 33, s["a"])
    front(m, 8, 10, 33, 35, s["light"], proud=1)
    return m


def cell(s):
    """Holding cell, two tiles wide: a barred cage with a cot, a drain and a
    lock panel, open to the camera above."""
    m = model(62, 46, 44)
    X, Y = K.xy(m)
    m.box(-30, -22, 0, 30, 22, 1, "floor2")
    paint(m, (np.hypot(X - 14, Y + 4) < 4) & (np.floor(X) % 2 == 0), "dark")
    m.box(-30, 18, 1, 30, 22, 42, s["a2"])
    front(m, -28, 28, 8, 34, s["a"], proud=1)
    for x0 in (-30, 27):
        for y0 in (-22, 19):
            body(m, s, x0, y0, 0, x0 + 3, y0 + 3, 43, s["k"], r=1, soft=0)
    for z in (22, 41):
        m.box(-30, -21.5, z, 30, -19.5, z + 2, s["a"] if z > 30 else s["k"])
        for x0 in (-29.5, 27.5):
            m.box(x0, -20, z, x0 + 2, 20, z + 2, s["a"] if z > 30 else s["k"])
    for x in range(-25, 27, 5):
        m.box(x, -21, 1, x + 1, -20, 41, "steel")
    for y in range(-16, 18, 6):
        for x in (-29, 28):
            m.box(x, y, 1, x + 1, y + 1, 41, "steel")
    m.box(-26, 6, 8, 6, 17, 11, s["k"])
    cushion(m, -26, 6, 6, 17, 11, 14, "olive2")
    cushion(m, -25, 7, -18, 16, 13, 17, "ivory2")
    m.box(-5, -22, 18, 6, -19, 28, s["a"])
    front(m, -3, 4, 20, 26, "dark", sink=1)
    front(m, -1, 2, 22, 25, "lamp_red", proud=1)
    front(m, -30, 30, 0, 2, s["t"])
    return m


def console(s):
    """Flight deck console: a standing desk with a slanted screen."""
    m = model(26, 22, 36)
    body(m, s, -7, -3, 0, 7, 7, 20, s["a2"], r=3)
    front(m, -4, 4, 4, 16, s["t"], proud=1)
    front(m, -3, 3, 5, 15, s["k2"])
    X, Y = K.xy(m)
    for k in range(20, 30):
        p = (np.abs(X) < 12) & (Y > -9 + (k - 20) * 1.1) & (Y < 9)
        m.g[p, k] = M[s["a"]]
    h = m.heights()
    scr = (np.abs(X) < 10) & (Y > -7) & (Y < 3) & (h > 20)
    paint(m, scr, "glass")
    paint(m, scr & (np.floor(Y) % 3 == 0) & (X > -8) & (X < 3), "cyan")
    paint(m, scr & (np.hypot(X - 6, Y + 2) < 2.4), "cyan_dim")
    paint(m, (np.abs(X) < 12) & (Y > 6) & (h > 20), s["t"])
    return m


def plant(s):
    """Something green in a pot the crew have looked after."""
    m = model(20, 20, 40)
    x, y, z = m._grid()
    X, Y = K.xy(m)
    body(m, s, -6, -6, 0, 6, 6, 11, s["t"] if s["shape"] != "facet" else s["a"], r=4)
    paint(m, np.hypot(X, Y) < 4.4, "bark2")
    for k in range(10, 26):
        m.fill((np.hypot(x - math.sin(k * 0.25), y) < 0.9) & (z >= k) & (z < k + 1), "bark")
    n = {"opt": 1, "war": 2, "hlx": 3, "atl": 4, "crv": 5, "umb": 6, "tid": 7, "hal": 8, "ths": 9, "oru": 10}[[k for k in S if S[k] is s][0]]
    leaves(m, [((0, 0, 30), (6, 6, 5)), ((4, -3, 25), (4.6, 4, 3.4)), ((-5, 2, 24), (4, 4.6, 3.4)), ((0, 1, 35), (3.4, 3.4, 2.6))], n, holes=0.22)
    return m


def rug(s):
    """A mat on the cabin floor (two tiles by one and a half)."""
    m = model(68, 46, 3)
    X, Y = K.xy(m)
    p = plan(m, s, -32, -21, 32, 21, 7) if s["shape"] != "round" else ((X / 32.0) ** 2 + (Y / 21.0) ** 2 < 1)
    a, b, c = s["bed"], s["bed2"], s["cloth2"]
    m.g[p, 0] = M[a]
    m.g[shell(p) | (K.erode(p, 1) & ~K.erode(p, 2)), 0] = M[b]
    m.g[K.erode(p, 5) & ~K.erode(p, 7), 0] = M[c]
    if s["shape"] in ("box", "panel", "chunky"):
        d = np.abs(np.mod(X + 8, 16) - 8) + np.abs(Y)
        m.g[K.erode(p, 8) & (d < 7) & (d > 3), 0] = M[b]
    elif s["shape"] == "angular":
        m.g[K.erode(p, 8) & (np.mod(np.abs(X) + np.abs(Y), 14) < 3), 0] = M[c]
    if s["shape"] == "box":                                        # fringe
        m.g[(np.abs(X) > 32) & (np.abs(X) < 34) & (np.abs(Y) < 20) & (np.floor(Y) % 3 == 0), 0] = M[b]
    return m


def table(s, v=0):
    """The mess table with its stools: a meal left half eaten, or a hand of
    cards round a small holo."""
    m = model(64, 40, 24)
    X, Y = K.xy(m)
    x, y, z = m._grid()
    for cx, cy in ((-21, -14), (0, -14), (21, -14), (-14, 14), (13, 14)):
        q = np.hypot(x - cx, y - cy)
        m.fill((q < 4) & (z < 1), s["k2"])
        m.fill((q < 1.4) & (z < 7), "steel2")
        m.fill((q < 5) & (z >= 7) & (z < 9), s["cloth2"])
        m.fill((q < 4) & (z >= 9) & (z < 10), s["cloth"])
    m.box(-14, -3, 0, -9, 3, 14, s["k"])
    m.box(9, -3, 0, 14, 3, 14, s["k"])
    body(m, s, -28, -8, 14, 28, 9, 17, s["top"], r=6, rim=s["t"])
    def disc(cx, cy, r, z0, z1, mat):
        m.fill((np.hypot(x - cx, y - cy) < r) & (z >= z0) & (z < z1), mat)
    for cx, cy in ((-19, -4), (14, 4)):
        disc(cx, cy, 3.4, 17, 18, "ivory")
        disc(cx, cy, 2.0, 18, 19, "ochre" if cx < 0 else "leaf3")
    for cx, cy, c in ((-13, -3, s["t"]), (20, 1, "ivory"), (4, -5, "teal")):
        disc(cx, cy, 1.7, 17, 21, c)
        disc(cx, cy, 0.9, 20, 21, "bark2")
    if v == 0:
        m.box(-5, 1, 17, 5, 6, 19, "wood_warm" if s["top"] != "wood_warm" else "bark")
        m.ellipsoid((0, 3.5, 20), (4, 2, 2.2), "ochre2")
        m.box(22, -6, 17, 26, -3, 18, "red")
    else:
        disc(0, 1, 5, 17, 18, s["k2"])
        disc(0, 1, 3.6, 18, 19, "cyan_dim")
        for i, (cx, cy) in enumerate(((-9, 5), (-6, 6), (8, -5), (10, -3), (-23, 2))):
            m.box(cx, cy, 17, cx + 2.4, cy + 2, 18, ("ivory", "ivory", "red", "ivory", "blue2")[i])
    return m


PIECES = {
    "floor": lambda s: deck_tile(s, "floor"), "floor_v2": lambda s: deck_tile(s, "floor", True),
    "hall": lambda s: deck_tile(s, "hall"),
    "hold": lambda s: deck_tile(s, "hold"), "hold_v2": lambda s: deck_tile(s, "hold", True),
    "wall": wall, "wall_v2": lambda s: wall(s, 1), "wall_v3": lambda s: wall(s, 2),
    "hatch": hatch, "door": leaf, "side": side, "side_e": lambda s: turn(side(s), 2), "post": post, "post_e": lambda s: mirror(post(s)),
    "nose": nose, "ramp": ramp, "engine": engine, "helm": helm, "seat": seat, "crew_seat": lambda s: seat(s, True),
    "bench": bench, "bunk": bunk, "locker": locker, "tiny_locker": lambda s: locker(s, True), "galley": galley,
    "fridge": fridge, "med_station": med_station, "med_bed": med_bed, "jump_seat": jump_seat, "cell": cell,
    "console": console, "plant": plant, "rug": rug, "table": table, "table_v2": lambda s: table(s, 1),
}


def mirror(m):
    m.g = np.ascontiguousarray(m.g[::-1])
    return m


MODELS = {"vx_sc_%s_%s" % (b, p): (lambda f=f, s=s: f(s)) for b, s in S.items() for p, f in PIECES.items()}
MODELS.update({n: (lambda f=f: thessil(f())) for n, f in MODELS.items() if n.startswith("vx_sc_ths_")})
MODELS.update({n: (lambda f=f: oruun(f())) for n, f in MODELS.items() if n.startswith("vx_sc_oru_")})
for _n in range(1, 5):
    MODELS["vx_sc_food_%d" % _n] = lambda n=_n: food(n)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or n.split("_", 3)[-1] in want or n.split("_")[2] in want]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
