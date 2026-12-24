"""Galaxy at Large: the GROUND round the great pieces of the stations, criminal
bases and warships: each stands on a paving of its own, in the stuff it is made
of, that runs out stone by stone into the deck. Exported through wonders.py.

vx_wo_ground_KIND lies flat under the piece (stations/deck_wonders.gd
draw_ground, baked with the floor). wonder_ground.json, written by
godot/tools/wonder_ground.gd, says which tiles round a piece are level and
free, so the paving ends at walls, steps, shops and tram tracks.

A row of GROUND: how the floor is cut (a cutter below), its materials with how
often each comes, what is between the stones, how far it runs (tiles), its book
and what lies on it."""
import json
import math
import os

import numpy as np

import voxlib as V

HERE = os.path.dirname(os.path.abspath(__file__))
FREE = json.load(open(os.path.join(HERE, "wonder_ground.json")))
S = 16                                                     # voxels in a tile


def h(a, b=0, k=0):
    """A number from 0 to 1 for a pair of whole numbers, always the same."""
    a, b = np.asarray(a, dtype=np.int64), np.asarray(b, dtype=np.int64)
    n = (a * 374761393 + b * 668265263 + k * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65536.0


# ------------------------------------------------------------------ cutters
# Each takes the plan (X east, Y north, voxels from the middle of the piece)
# and gives (stone a, stone b, joint, its middle x, its middle y, a free 0..1
# across the stone for its grain).

def slabs(w, d, push=0.5, gap=1):
    def cut(X, Y):
        r = np.floor(Y / d)
        x = X / w + r * push
        c = np.floor(x)
        fx, fy = (x - c) * w, Y - r * d
        return c, r, (fx < gap) | (fy < gap), (c + 0.5 - r * push) * w, (r + 0.5) * d, fy / d
    return cut


def planks(w, d):
    """Boards lying east to west, each row starting where it likes."""
    def cut(X, Y):
        r = np.floor(Y / d)
        x = X / w + h(r, 0, 5)
        c = np.floor(x)
        fx, fy = (x - c) * w, Y - r * d
        return c, r, (fx < 1) | (fy < 1), (c + 0.5 - h(r, 0, 5)) * w, (r + 0.5) * d, fy / d
    return cut


def cobbles(size, odd=0.8, gap=0.9, flat=1.0):
    """Stones of no shape in particular; flat below 1 makes them long."""
    def cut(X, Y):
        gx, gy = X / size, Y / (size * flat)
        ix, iy = np.floor(gx), np.floor(gy)
        best, second = np.full(X.shape, 1e9), np.full(X.shape, 1e9)
        a, b, mx, my = (np.zeros(X.shape) for _ in range(4))
        for j in (-1, 0, 1):
            for i in (-1, 0, 1):
                cx, cy = ix + i, iy + j
                px = cx + 0.5 + (h(cx, cy, 1) - 0.5) * odd
                py = cy + 0.5 + (h(cx, cy, 2) - 0.5) * odd
                q = np.hypot((gx - px) * size, (gy - py) * size * flat)
                near = q < best
                second = np.where(near, best, np.minimum(second, q))
                a, b, mx, my = (np.where(near, n, o) for n, o in ((cx, a), (cy, b), (px * size, mx), (py * size * flat, my)))
                best = np.where(near, q, best)
        return a, b, second - best < gap * 1.5, mx, my, np.clip(best / size, 0, 1)
    return cut


def hexes(size):
    def cut(X, Y):
        w, d = size, size * 0.86
        r = np.round(Y / d)
        c = np.round(X / w - (r % 2) * 0.5)
        a, b, best, second = c, r, np.full(X.shape, 1e9), np.full(X.shape, 1e9)
        for j in (-1, 0, 1):
            for i in (-1, 0, 1):
                rr, cc = r + j, c + i
                q = np.hypot(X - (cc + (rr % 2) * 0.5) * w, Y - rr * d)
                near = q < best
                second = np.where(near, best, np.minimum(second, q))
                a, b, best = np.where(near, cc, a), np.where(near, rr, b), np.where(near, q, best)
        return a, b, second - best < 1.7, (a + (b % 2) * 0.5) * w, b * d, best / size
    return cut


def scales(w, d):
    """Rows of round scales, each lying over the row north of it."""
    def cut(X, Y):
        R = w * 0.5 + 0.5
        a, b, t = np.zeros(X.shape), np.zeros(X.shape), np.zeros(X.shape)
        done = np.zeros(X.shape, bool)
        r0 = np.ceil((Y - R) / d)
        for k in range(0, int(2 * R / d) + 2):
            r = r0 + k
            c = np.round(X / w - (r % 2) * 0.5)
            q = np.hypot(X - (c + (r % 2) * 0.5) * w, Y - r * d) / R
            hit = (q <= 1.0) & ~done
            a, b, t = np.where(hit, c, a), np.where(hit, r, b), np.where(hit, q, t)
            done |= hit
        return a, b, (t > 1.0 - 1.3 / R) | ~done, (a + (b % 2) * 0.5) * w, b * d, t
    return cut


def rings(deep, long, squash=0.72, gap=1.0):
    """Round and round the piece."""
    def cut(X, Y):
        q = np.hypot(X, Y / squash)
        r = np.floor(q / deep)
        n = np.maximum(6, np.round(math.tau * (r + 0.5) * deep / long))
        an = np.arctan2(Y / squash, X) / math.tau * n + (r % 2) * 0.5
        c = np.floor(an)
        m = (c + 0.5 - (r % 2) * 0.5) / n * math.tau
        side = np.minimum(an - c, c + 1 - an) * math.tau * q / n
        return np.mod(c, n), r, (q - r * deep < gap) | (side < gap * 0.5), np.cos(m) * (r + 0.5) * deep, np.sin(m) * (r + 0.5) * deep * squash, q / deep - r
    return cut


def weave(n):
    """Bands of three that go over and under each other."""
    def cut(X, Y):
        a, b = np.floor(X / n), np.floor(Y / n)
        over = np.mod(a + b, 2) == 0
        u = np.where(over, Y - b * n, X - a * n)
        s = np.floor(u / (n / 3.0))
        return a * 3 + np.where(over, 0, s), b * 3 + np.where(over, s, 0), u - s * (n / 3.0) < 1, (a + 0.5) * n, (b + 0.5) * n, np.where(over, 0.0, 1.0)
    return cut


def jigsaw(n):
    """Square mats with a knob on two sides."""
    def cut(X, Y):
        a, b = np.floor(X / n), np.floor(Y / n)
        for dx, dy in ((1, 0), (0, 1)):
            for i, j in ((0, 0), (-dx, -dy)):
                kx, ky = np.floor(X / n) + i, np.floor(Y / n) + j
                cx, cy = (kx + (1.0 if dx else 0.5)) * n + (1.5 if dx else 0), (ky + (1.0 if dy else 0.5)) * n + (1.5 if dy else 0)
                knob = np.hypot(X - cx, Y - cy) < n * 0.19
                a, b = np.where(knob, kx, a), np.where(knob, ky, b)
        edge = np.zeros(X.shape, bool)
        edge[1:, :] |= (a[1:, :] != a[:-1, :]) | (b[1:, :] != b[:-1, :])
        edge[:, 1:] |= (a[:, 1:] != a[:, :-1]) | (b[:, 1:] != b[:, :-1])
        return a, b, edge, (a + 0.5) * n, (b + 0.5) * n, np.zeros(X.shape)
    return cut


def drift(size):
    """No stones: patches of loose stuff with soft edges."""
    def cut(X, Y):
        n = np.sin(X / size + 2.0 * np.sin(Y / size * 0.7)) + np.sin(Y / size * 1.3 + 1.6 * np.sin(X / size * 0.6 + 1))
        g = np.floor(X / 4), np.floor(Y / 4)
        return np.floor(n * 1.6), np.zeros(X.shape), np.zeros(X.shape, bool), g[0] * 4 + 2, g[1] * 4 + 2, (n + 2) / 4
    return cut


# ----------------------------------------------------------- what lies on it

def speck(mats, often, tall=1, only_joint=False, big=1):
    """Single bits strewn over it: pebbles, petals, sparks."""
    def lay(top, up, X, Y, on, gap, D):
        gx, gy = np.floor(X / big), np.floor(Y / big)
        pick = (h(gx, gy, 31) < often) & on & (gap if only_joint else True)
        for i, m in enumerate(mats):
            w = pick & (np.floor(h(gx, gy, 32) * len(mats)) == i)
            top[w] = m
            up[w] = tall
    return lay


def tufts(mats, often, size=5.0, tall=1):
    """Moss or grass in patches, thickest in the joints."""
    def lay(top, up, X, Y, on, gap, D):
        n = np.sin(X / size + 1.7 * np.sin(Y / size)) * np.sin(Y / (size * 1.2) + 1.1 * np.sin(X / size * 0.8 + 2))
        r = h(X.astype(int), Y.astype(int), 41)
        w = on & (n + np.where(gap, 0.35, 0.0) + 0.5 * (r - 0.5) > 1.0 - often)
        for i, m in enumerate(mats):
            k = w & (np.floor(h(X.astype(int), Y.astype(int), 42) * len(mats)) == i)
            top[k] = m
        up[w] = np.where(r[w] > 0.75, tall + 1, tall)
    return lay


def discs(mats, n, r0, r1, seed, rim=None):
    """A few round things: lily pads, coins, stepping stones, puddles."""
    def lay(top, up, X, Y, on, gap, D):
        rnd = np.random.RandomState(seed)
        put, tries = [], 0
        while len(put) < n and tries < 4000:
            tries += 1
            x, y, r = rnd.uniform(X.min(), X.max()), rnd.uniform(Y.min(), Y.max()), rnd.uniform(r0, r1)
            q = np.hypot(X - x, Y - y)
            if not on[q < r + 1].all() or any(math.hypot(x - a, y - b) < r + c + 2 for a, b, c in put):
                continue
            put.append((x, y, r))
            m = mats[rnd.randint(len(mats))]
            top[q < r] = m
            up[q < r] = 1
            if rim:
                top[(q < r) & (q > r - 1.2)] = rim
    return lay


def stars(mat, n, seed):
    def lay(top, up, X, Y, on, gap, D):
        rnd = np.random.RandomState(seed)
        for _ in range(n):
            x, y, r = round(rnd.uniform(X.min(), X.max())), round(rnd.uniform(Y.min(), Y.max())), rnd.choice([1, 2, 2, 3])
            w = on & (((np.abs(X - x) < 0.6) & (np.abs(Y - y) < r + 0.6)) | ((np.abs(Y - y) < 0.6) & (np.abs(X - x) < r + 0.6)))
            top[w] = mat
    return lay


# kind: (cutter, [(material, how often)], joint, (east-west, north-south) in tiles, book, [what lies on it])
GROUND = {
    # --- the Concord's stations
    "shuttle": (slabs(20, 14, 0.5), [("ter_conc", 3), ("ter_conc2", 4), ("ter_rego2", 2), ("ter_scorch", 0.3)], "ter_soil", (7.6, 5.6), "ads",
        [tufts(("ter_grass1", "ter_grass2", "ter_tip"), 0.32, 9.0), speck(("ad_yellow", "ad_white"), 0.004, 2)]),
    "spire": (cobbles(7, 0.9), [("ter_basalt", 5), ("rock3", 3), ("ad_maroon", 1.4), ("ad_rust", 1.2), ("ad_orange", 0.5), ("ad_teal", 0.35)], "ter_scorch", (7.6, 5.2), "ads", []),
    "berg": (cobbles(22, 0.95, 0.8), [("ice_blue", 5), ("ice_white", 2), ("ice_deep", 2)], "ice_deep", (7.0, 5.4), "kraken",
        [tufts(("ice_top", "ice_white"), 0.24, 11.0)]),
    "veil": (hexes(11), [("oru_indigo2", 5), ("oru_indigo", 4), ("ad_teal", 0.7), ("ad_plum", 0.9), ("ad_navy", 2)], "ad_night", (7.2, 5.2), "ads",
        [speck(("ad_cyan", "ad_lilac"), 0.004)]),
    "pendulum": (slabs(18, 12, 0.33), [("ter_sand", 4), ("ivory2", 3), ("fabric_oat2", 3)], "ter_dirt2", (7.4, 5.2), "ads",
        [tufts(("ter_sand", "ad_sand", "fabric_oat"), 0.5, 13.0)]),
    "flaps": (slabs(12, 12, 0.0), [("fabric_oat2", 1), ("ad_maroon", 1)], "ter_soil", (8.0, 5.2), "ads", []),
    "vault": (slabs(24, 16, 0.5), [("ivory2", 3), ("fabric_oat2", 4), ("ter_conc", 1.5)], "gold2", (7.8, 5.6), "ads",
        [discs(("gold",), 26, 1.6, 2.6, 5, "gold2")]),
    # --- the clans' and the free ports'
    "anchor": (planks(40, 7), [("wood_warm2", 4), ("bark", 3), ("ter_dirt2", 3), ("bark2", 2)], "ter_soil", (7.8, 5.6), "ads",
        [tufts(("ter_moss", "ter_grass3"), 0.22, 8.0)]),
    "turbine": (rings(9, 20), [("hdeck", 3), ("hdeck2", 4), ("steel2", 2), ("rusty", 1.2)], "floor2", (7.8, 5.8), "ads",
        [speck(("bare_metal",), 0.01, 1, False, 2)]),
    "cascade": (slabs(12, 6, 0.5), [("ad_rust", 3), ("rust2", 4), ("rusty", 4), ("ter_dirt", 1)], "ter_soil", (8.2, 5.4), "ads",
        [tufts(("ad_pine", "ad_green", "ad_teal"), 0.36, 7.0), speck(("ad_pink", "ad_white"), 0.003, 2)]),
    "longship": (cobbles(6, 0.9, 0.8), [("ter_rego3", 3), ("ter_gravel", 3), ("ad_grey", 2), ("ter_dust", 2), ("ad_silver", 1)], "ter_sand", (7.4, 5.4), "ads",
        [tufts(("ter_sand", "ad_sand"), 0.42, 14.0), speck(("ad_white", "ad_coral"), 0.003, 2, False, 2)]),
    "printer": (slabs(16, 16, 0.0), [("ter_conc", 4), ("ter_conc2", 3), ("ter_rego2", 2), ("corv_navy", 0.6)], "ad_navy", (7.6, 5.4), "ads", []),
    "lantern": (cobbles(11, 0.7, 1.0, 0.75), [("rock1", 4), ("rock2", 4), ("rock4", 3)], "ter_soil", (7.6, 5.2), "ads",
        [speck(("gold", "ad_yellow"), 0.012, 1, False, 1), tufts(("rock3", "ter_dirt2"), 0.2, 9.0)]),
    "reeds": (cobbles(9, 0.85), [("oru_stone", 4), ("oru_stone3", 3), ("oru_plum2", 2), ("oru_lilac2", 0.8)], "ad_pine", (7.0, 5.6), "ads",
        [tufts(("ad_teal", "ad_green", "ad_pine"), 0.36, 8.0), speck(("ad_pink", "ad_lilac"), 0.003, 2)]),
    "lens": (scales(16, 7), [("ad_navy", 4), ("ad_blue", 1.2), ("ad_sky", 0.7), ("ad_grey", 1.6), ("corv_navy", 4)], "gold2", (7.0, 5.4), "ads", []),
    "toys": (jigsaw(18), [("ad_coral", 2), ("ad_yellow", 2), ("ad_sky", 2), ("fabric_sage", 3), ("fabric_oat", 3), ("ad_lilac", 1.5)], "ter_dirt2", (7.4, 5.4), "ads", []),
    "relic": (cobbles(20, 0.9, 1.1), [("ter_basalt", 4), ("ad_coal", 4), ("ad_grey", 2)], "ad_night", (7.4, 5.4), "ads",
        [speck(("ad_cyan",), 0.16, 1, True, 3), tufts(("ad_pine", "ad_teal"), 0.18, 9.0)]),
    "scope": (rings(12, 24), [("ad_navy", 5), ("corv_navy", 4), ("ad_coal", 1.5)], "ad_night", (7.8, 5.6), "ads", [stars("ad_yellow", 34, 4), stars("ad_white", 40, 9)]),
    # --- the Swarm's
    "comb": (hexes(13), [("vn_resin2", 4), ("vn_slime", 3), ("vn_resin", 1.6), ("vn_egg2", 1.4)], "vn_deep", (7.6, 5.4), "nest", [speck(("vn_resin3",), 0.004, 1, False, 2)]),
    "loom": (weave(12), [("oru_plum2", 6), ("oru_plum", 3), ("vn_heart2", 2), ("vn_bone2", 1.2), ("oru_plum3", 3)], "vn_deep", (7.6, 5.0), "nest", []),
    "geode": (cobbles(10, 0.95), [("vn_shell2", 5), ("vn_shell", 4), ("vn_edge", 2), ("vn_vat", 1.5), ("vn_vat2", 0.15)], "vn_deep", (7.6, 5.6), "nest", [speck(("vn_vat2",), 0.006, 2, False, 2)]),
    "honey": (scales(20, 9), [("vn_shell2", 4), ("vn_flesh", 3), ("vn_flesh2", 4)], "vn_rim", (7.6, 5.4), "nest",
        [discs(("vn_resin", "vn_resin2"), 13, 3, 9, 6, "vn_resin3")]),
    "nautilus": (scales(14, 6), [("vn_tendon", 3), ("vn_bone2", 3), ("vn_tendon2", 5), ("vn_ridge", 1.4)], "vn_flesh", (7.8, 5.4), "nest", []),
    # --- the criminal bases
    "lamptree": (slabs(22, 13, 0.4), [("steel2", 2), ("ad_rust", 1.6), ("blue2", 0.9), ("olive", 1.6), ("hdeck2", 3), ("ivory2", 0.9), ("ochre2", 1.4)], "ter_scorch", (5.6, 4.2), "ads",
        [speck(("bare_metal",), 0.006, 1, False, 1)]),
    "still": (slabs(11, 7, 0.5), [("copper", 2), ("rust2", 3), ("ter_dirt", 3), ("rusty", 3), ("teal2", 0.8)], "ter_soil", (6.0, 4.4), "ads",
        [discs(("ochre",), 5, 2.5, 6, 8, "ochre2")]),
    "dragon": (scales(18, 8), [("rust2", 3), ("ad_maroon", 3), ("opt_iron", 3), ("rusty", 3), ("ad_orange", 0.6)], "ter_scorch", (6.0, 4.4), "ads", []),
    "ride": (rings(14, 26, 0.8), [("ad_maroon", 3), ("fabric_oat2", 3)], "ter_soil", (5.6, 4.8), "ads",
        [speck(("ad_yellow", "ad_sky", "ad_pink", "ad_white", "ad_lime"), 0.018, 1, False, 2)]),
    # --- the warships and war bases
    "flame": (slabs(16, 11, 0.5), [("ter_conc", 4), ("ter_conc2", 4), ("corv_navy", 0.7), ("ter_rego3", 2)], "ad_navy", (6.6, 5.0), "ads", []),
    "cannon": (drift(9), [("ter_grass1", 3), ("ter_grass2", 3), ("ter_grass3", 3)], "ter_grass3", (5.6, 4.6), "ads",
        [tufts(("ter_tip", "ter_grass2", "ad_green"), 0.4, 6.0), discs(("ter_conc", "ter_rego3"), 13, 4, 6.5, 2, "ter_conc2"), speck(("ad_white", "ad_yellow", "ad_pink", "ad_sky"), 0.012, 2)]),
    "anemone": (cobbles(8, 0.9), [("vn_flesh3", 3), ("vn_flesh", 4), ("vn_tendon2", 2), ("vn_shell2", 3), ("vn_bone2", 1)], "vn_deep", (6.4, 5.0), "nest",
        [speck(("vn_bone", "vn_vat2", "vn_egg"), 0.012, 2, False, 2)]),
    "drum": (rings(11, 22), [("vn_tendon2", 3), ("vn_bone2", 3), ("vn_flesh3", 2), ("vn_heart2", 2)], "vn_deep", (6.2, 4.8), "nest", []),
    "prow": (cobbles(5, 0.95), [("ter_scorch", 4), ("smoke", 4), ("rock3", 3), ("ad_rust", 0.4)], "smoke_dark", (6.4, 4.8), "ads",
        [discs(("ad_silver", "hdeck", "ad_white", "steel2"), 24, 1.6, 4.4, 7, "opt_iron2"), speck(("ad_orange", "ad_yellow"), 0.006, 1)]),
    "organ": (slabs(14, 14, 0.0), [("opt_iron2", 1), ("ochre2", 1)], "ter_scorch", (6.4, 4.8), "ads", []),
}
CHECKED = ("flaps", "organ", "ride")                       # two colours, turn about


def ground(kind):
    cutter, mats, joint, (rx, ry), book, on_top = GROUND[kind]
    free = FREE[kind]
    nx, ny = int(rx + 1.5), int(ry + 1.5)
    m = V.Model(2 * nx * S, 2 * ny * S, 5)
    m.book = book
    X, Y = np.meshgrid(np.arange(m.sx) + 0.5 - m.cx, np.arange(m.sy) + 0.5 - m.cy, indexing="ij")
    a, b, gap, mx, my, _t = cutter(X, Y)

    def reach(x, y, rag):
        """How far out, 1 at the edge: a wobbly round, never a clean oval."""
        an = np.arctan2(y, x)
        k = sum(map(ord, kind))
        wob = 0.07 * np.sin(3 * an + k) + 0.05 * np.sin(5 * an + k * 1.7) + 0.03 * np.sin(9 * an + k * 0.6)
        q = (np.abs(x / (rx * S)) ** 2.6 + np.abs(y / (ry * S)) ** 2.6) ** (1 / 2.6)
        return q + wob + rag

    def open_(x, y):
        """Is that point on a tile that may be paved?"""
        rows = free["rows"]
        tx = np.floor(free["at"][0] + x / S).astype(int) + len(rows[0]) // 2
        ty = np.floor(free["at"][1] - y / S).astype(int) + len(rows) // 2
        g = np.array([[c == "#" for c in r] for r in rows])
        ok = (tx >= 0) & (ty >= 0) & (tx < g.shape[1]) & (ty < g.shape[0])
        return ok & g[np.clip(ty, 0, g.shape[0] - 1), np.clip(tx, 0, g.shape[1] - 1)]

    # whole stones, thinning out towards the edge; never over a wall or a step
    loose = (h(a, b, 11) - 0.5) * 0.16
    if cutter.__qualname__.startswith("drift"):
        loose = (h(np.floor(X / 3), np.floor(Y / 3), 11) - 0.5) * 0.3
    on = (reach(mx, my, loose) < 0.97) & open_(X, Y)
    D = reach(X, Y, 0)
    top = np.full(X.shape, "", dtype=object)
    up = np.zeros(X.shape, int)
    if kind in CHECKED:
        pick = np.mod(a + b, 2) * 0.5 + 0.25
    else:
        pick = h(a, b, 21)
    if cutter.__qualname__.startswith("drift"):
        pick = h(np.floor(X / 2), np.floor(Y / 2), 22)
    total = float(sum(w for _, w in mats))
    lo = 0.0
    for name, w in mats:
        top[on & (pick >= lo) & (pick < lo + w / total + 1e-9)] = name
        lo += w / total
    top[on & gap] = joint
    up[on] = 1
    up[on & gap] = 0
    for lay in on_top:
        lay(top, up, X, Y, on, gap, D)
    top[~on] = ""
    Z = np.arange(m.sz)[None, None, :]
    for name in set(top[on].ravel()):
        m.fill((top == name)[:, :, None] & (Z <= up[:, :, None]), name)
    return m


MODELS = {"vx_wo_ground_" + k: (lambda k=k: ground(k)) for k in GROUND}
