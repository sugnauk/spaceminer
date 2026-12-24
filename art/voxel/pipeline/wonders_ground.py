"""Galaxy at Large: the GROUND round the great pieces of the stations, criminal
bases and warships: a court of the station's own deck, built in round the foot
of the piece. Exported through wonders.py.

vx_wo_ground_KIND lies flat under the piece (stations/deck_wonders.gd
draw_ground, baked with the floor). From the foot outwards: a joint, a narrow
band inlaid with the piece's own colours, the station's deck laid in a pattern
that suits the piece, and a kerb in the station's trim. Angus: a floor has to
match, so the deck's colours lead and the piece only lends an accent.

wonder_ground.json, written by godot/tools/wonder_ground.gd, has the tiles round
a piece that are level and free (the court is cut clean at walls, steps, shops
and tram tracks), the station's style and the floor it lies on."""
import json
import math
import os

import numpy as np

import voxlib as V

HERE = os.path.dirname(os.path.abspath(__file__))
FREE = json.load(open(os.path.join(HERE, "wonder_ground.json")))
S = 16                                                     # voxels in a tile
WIDE = 40                                                  # of the court, from the foot to its outer edge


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


def courses(deep, long):
    """Stones laid along the foot of the piece, course after course outwards."""
    def cut(X, Y, D):
        r = np.floor(D / deep)
        an = np.arctan2(Y, X) / math.tau
        n = np.maximum(8, np.round((170 + 4.2 * (r + 0.5) * deep) / long * 2))
        u = an * n + (r % 2) * 0.5
        c = np.floor(u)
        side = np.minimum(u - c, c + 1 - u) * (math.tau * np.hypot(X, Y)) / n
        return np.mod(c, n), r, (D - r * deep < 1) | (side < 0.6)
    cut.along = True
    return cut


# The deck of each style of station: its tones with how often each comes, its
# joints and its trim. They are the materials of the floor tiles themselves
# (depth.py, kit_rough.py), so the court is the same stuff as the deck.
DECK = {
    "wood": ([("wood_warm2", 5), ("bark", 4)], "bark2", ("steel2", "gunmetal")),
    "grey": ([("floor3", 5), ("hdeck2", 3), ("floor", 2)], "dark", ("steel2", "gunmetal")),
    "white": ([("rock4", 6), ("ore_grey", 3)], "rock1", ("ivory2", "rock2")),
    "clan": ([("rust_streak", 5), ("rusty", 2), ("grime", 1)], "grime", ("ochre2", "soot")),
    "hive": ([("umbra_black", 6), ("red_dark", 2), ("gunmetal2", 1)], "umbra_black2", ("umbra_violet", "umbra_black2")),
    "gilt": ([("bark", 5), ("wood_warm2", 2)], "bark2", ("corv_gold2", "corv_navy2")),
    "den": ([("grime", 5), ("smoke", 2), ("rust_streak", 1)], "soot", ("rusty", "soot")),
}


def deck_of(place):
    kit = place["kit"]
    if kit in DECK:
        return DECK[kit]
    return DECK["grey" if any(q in place["on"] for q in ("works", "steel", "walk", "hangar")) else "wood"]


# kind: (the models at its foot, how the deck is laid, the inlaid band, how long its pieces are, the book its colours are from)
GROUND = {
    "shuttle": (("shuttle_stand",), courses(8, 30), ("ivory2", "ivory2", "opt_yellow2"), 12, "ads"),
    "spire": (("spire_kiln",), courses(11, 22), ("ad_rust", "ad_maroon", "ochre", "teal2", "ad_orange"), 4, "ads"),
    "longship": (("longship_case",), planks(44, 8), ("ad_navy", "ivory2", "ad_navy", "ad_maroon"), 9, "ads"),
    "loom": (("loom_frame",), weave(15), ("umbra_violet", "vn_heart2", "umbra_violet", "vn_bone2"), 6, "nest"),
}


def foot(names):
    """Where the piece stands: its bottom layers, as a plan with (0, 0) in the middle."""
    import wonders
    pts = set()
    for n in names:
        m = wonders.MODELS["vx_wo_" + n]()
        x, y = np.nonzero((m.g[:, :, :4] > 0).any(axis=2))
        pts |= set(zip((x + 0.5 - m.cx).tolist(), (y + 0.5 - m.cy).tolist()))
    return pts


def away(pts, X, Y):
    """How far each point of the plan is from the foot, its hollows filled in."""
    p = np.array(sorted(pts))
    out = np.full(X.shape, -1e9)
    for i in range(72):                                    # the tight round shape about it, from 72 sides
        a = i * math.tau / 72
        d = np.array([math.cos(a), math.sin(a)])
        out = np.maximum(out, X * d[0] + Y * d[1] - (p @ d).max())
    return out


def ground(kind):
    names, cut, band, piece, book = GROUND[kind]
    place = FREE[kind]
    tones, joint, (trim, edge) = deck_of(place)
    pts = foot(names)
    rx = max(abs(x) for x, _ in pts) + WIDE
    ry = max(abs(y) for _, y in pts) + WIDE
    m = V.Model(int(rx + 2) * 2, int(ry + 2) * 2, 4)
    m.book = book
    X, Y = np.meshgrid(np.arange(m.sx) + 0.5 - m.cx, np.arange(m.sy) + 0.5 - m.cy, indexing="ij")
    D = away(pts, X, Y)

    rows = place["rows"]
    g = np.array([[c == "#" for c in r] for r in rows])
    tx = np.floor(place["at"][0] + X / S).astype(int) + g.shape[1] // 2
    ty = np.floor(place["at"][1] - Y / S).astype(int) + g.shape[0] // 2
    on = (D < WIDE) & (tx >= 0) & (ty >= 0) & (tx < g.shape[1]) & (ty < g.shape[0])
    on &= g[np.clip(ty, 0, g.shape[0] - 1), np.clip(tx, 0, g.shape[1] - 1)]

    # how far in from the edge, up to 4: so the kerb runs round every cut too
    inn, left = np.zeros(X.shape, int), on.copy()
    for _ in range(4):
        inn += left
        q = np.pad(left, 1)
        left = left & q[2:, 1:-1] & q[:-2, 1:-1] & q[1:-1, 2:] & q[1:-1, :-2]

    top = np.full(X.shape, "", dtype=object)
    if getattr(cut, "along", False):
        a, b, gap = cut(X, Y, D - 7)
    else:
        a, b, gap = cut(X, Y)[:3]
    pick, total, lo = h(a, b, 21), float(sum(w for _, w in tones)), 0.0
    for name, w in tones:
        top[(pick >= lo) & (pick <= lo + w / total)] = name
        lo += w / total
    top[gap] = joint
    an = np.floor(np.arctan2(Y, X) * np.hypot(X, Y).mean() / piece).astype(int)
    for i, name in enumerate(band):
        top[(D < 7) & (np.mod(an, len(band)) == i)] = name
    top[(D < 1.5) | ((D >= 5.5) & (D < 7))] = edge
    top[(inn > 0) & (inn <= 3)] = trim
    top[inn == 4] = edge
    top[~on] = ""
    Z = np.arange(m.sz)[None, None, :]
    for name in set(top[on].ravel()):
        m.fill((top == name)[:, :, None] & (Z <= 1), name)
    return m


MODELS = {"vx_wo_ground_" + k: (lambda k=k: ground(k)) for k in GROUND}
