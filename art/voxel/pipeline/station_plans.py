"""The inside of each great station: one walkable deck cut to the same outline
as its body seen from space (station_bodies.py), so the two always agree.

    python3 art/voxel/pipeline/station_plans.py [shape ...] [--png DIR]

The hall at the foot of the tower stands where the tower does, a street runs
to every dock at the bearing the dock has outside, the big set pieces packed
on the roof (gardens, dry docks, dishes, vats) stand in the same places, and
the shops fill the districts between the streets. Free ground is built up
with housing blocks and squares. K world units outside are one floor tile.

Writes godot/src/stations/station_plans.gd: for each shape
    size   [tiles east, tiles south]; tile (0, 0) is at world `at` outside
    rows   one string per tile row: " " space, "#" hull wall, "O" the tower
           hall, "=" street, "-" the tram line down its middle, "+" a dock's
           threshold, "a".."e" district floor (DISTRICTS), "q" crew quarters,
           "B" a housing block, "x" a yard between them, shut, "M" a landmark's footprint
    shops  zone id: [column, row, "n" (opens south) or "s" (opens north)]
    docks  in the order of exchange_dock.DOCKS: [x, y, bearing in degrees]
    marks  landmarks [kind, x, y, w, h] in tiles
    blocks housing [x, y, w, h, storeys] (the ground its height hides included), squares [x, y, w, h, district], trams (the
           lines in tiles, from the tower out)
"""
import json
import math
import os
import re
import sys
from collections import deque

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import station_bodies as S  # noqa: E402
import station_layouts as OWN  # noqa: E402
import voxlib as V  # noqa: E402

K = 5.5                        # the tower, streets and dry docks come out at a person's scale
SW, SD = 8, 5                  # a shop's width and depth (exchange.gd SHOP_W, SHOP_D)
HALL = 112.0                   # radius of the tower hall outside
STREET = 22.0                  # half width of a street
DISTRICTS = ["hub", "food", "gear", "ship", "yard"]
# each district's shops: those that open south (shop_items.gd ZONES row "n"),
# then those that open north ("s")
SHOPS = {
    "hub": (["contracts", "hidden"], ["yard", "law"]),
    "food": (["cafe", "noodles", "grill", "bar"], ["food2", "rations"]),
    "gear": (["threads", "barber", "armour", "guns"], ["helmets", "pharmacy"]),
    "ship": (["outfit", "outfit2", "paint"], ["fleet", "modules"]),
    "yard": (["systems", "ordnance", "gear"], ["haulers", "bots", "decor"]),
}
COURT = 9.0                    # radius of a landmark's court (deck_courts.gd R)
AISLE = 5                      # clear floor in front of a row of shops
# what each district wants to stand by: a dock (index) or a landmark
WANT = {
    "concord": dict(hub=1, food="f", gear=2, ship=0, yard="d"),
    "clans": dict(hub=2, food=3, gear=1, ship=0, yard="g"),
    "swarm": dict(hub=2, food="i", gear=4, ship=0, yard="j"),
    "free_port": dict(hub=1, food=4, gear=2, ship=0, yard="d"),
    "colony": dict(hub=1, food=4, gear=2, ship=0, yard="d"),
    "colony_b": dict(hub=0, food=3, gear=2, ship=1, yard="d"),
}
# room kept beside a cramped dock for the lifts to the ships at it: x, y, width, depth
LIFTS = {"swarm": [(79, 81, 7, 9)]}
# station_bodies.py stamps that read as a landmark from space
MARKS = {"t": "garden", "d": "drydock", "e": "dish", "f": "court", "g": "breakers", "h": "hatchery", "i": "vats", "j": "cradle"}
SKIP = {("clans", "d", 0), ("colony", "t", 0)}      # no room for it among the shops


# what is built on free ground: [width, depth, storeys]; squares have none
SQUARES = [(12, 8, 0), (9, 7, 0), (12, 8, 0), (9, 7, 0), (9, 6, 0), (8, 6, 0)]
BLOCKS = [(18, 7, 5), (13, 8, 4), (11, 6, 5), (14, 6, 3), (9, 6, 4), (8, 5, 3), (6, 5, 4), (7, 4, 2), (5, 4, 3), (4, 3, 2), (4, 3, 1), (3, 3, 1)]


# what a station's own layout may build with instead ("houses"); a
# fourth number is how many of them there are: the ones that stand where they are seen, with room for a banner on them
HOUSES = {
    "": BLOCKS,
    "rows": [(12, 7, 3, 3), (9, 6, 4, 2), (26, 5, 2), (18, 5, 2), (18, 5, 1), (12, 5, 2), (8, 4, 2), (6, 4, 2), (5, 4, 1), (4, 3, 1), (3, 3, 1)],                       # long low terraces
    "towers": [(9, 6, 5, 3), (7, 7, 5), (6, 6, 5), (7, 6, 4), (6, 5, 4), (5, 5, 5), (5, 4, 4), (5, 4, 3), (4, 3, 2), (4, 3, 1), (3, 3, 1)],         # tall, apart
    "sheds": [(8, 7, 4, 3), (10, 6, 3, 3), (16, 11, 1), (12, 9, 1), (18, 8, 2), (10, 7, 1), (8, 6, 2), (6, 5, 1), (4, 4, 1), (4, 3, 1), (3, 3, 1)],               # big flat works
    "heap": [(7, 5, 5, 3), (6, 5, 3), (5, 4, 1), (7, 4, 4), (4, 4, 2), (5, 3, 5), (4, 3, 3), (3, 3, 2), (3, 3, 1)],                              # small ones, any height
}


def hidden(n):
    """Tiles of floor a house n storeys high hides behind it (45 wu a storey,
    seen from 42 degrees off the zenith)."""
    return math.ceil(n * 34.0 / 24.0) if n else 0


def grow(m, n=1):
    for _ in range(n):
        p = np.pad(m, 1)
        m = m | p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2]
    return m


def shrink(m, n=1):
    return ~grow_out(~m, n)


def grow_out(m, n):
    for _ in range(n):
        p = np.pad(m, 1, constant_values=True)
        m = m | p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2]
    return m


def reach(free, start):
    seen = np.zeros_like(free)
    q = deque([start])
    seen[start] = True
    while q:
        r, c = q.popleft()
        for a, b in ((r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)):
            if 0 <= a < free.shape[0] and 0 <= b < free.shape[1] and free[a, b] and not seen[a, b]:
                seen[a, b] = True
                q.append((a, b))
    return seen


def fits(bad, w, h):
    """Every (row, col) where a w x h rectangle holds nothing bad."""
    f = np.zeros((bad.shape[0] + 1, bad.shape[1] + 1), int)
    f[1:, 1:] = bad.cumsum(0).cumsum(1)
    return (f[h:, w:] - f[:-h, w:] - f[h:, :-w] + f[:-h, :-w]) == 0


def fits_at(free, n):
    """The tiles covered by some free n x n square."""
    out = np.zeros_like(free)
    for r, c in np.argwhere(fits(~free, n, n)):
        out[r:r + n, c:c + n] = True
    return out


def stack(ids, cols):
    """Rows of shops, those facing south first: [[zone, x, y, side]], depth."""
    out, y = [], 0
    south, north = [[q[i:i + cols] for i in range(0, len(q), cols)] for q in ids]
    for row in south:
        out += [[z, i * SW, y, "n"] for i, z in enumerate(row)]
        y += SD + AISLE
    y += (2 if south else AISLE) if north else 0
    for row in north:
        out += [[z, i * SW, y, "s"] for i, z in enumerate(row)]
        y += SD + AISLE
    return out, y - (AISLE if north else 0)


def bodies(shape, _made={}):
    if shape not in _made:
        _made[shape] = S.body(shape)
    return _made[shape]


def inside(shape, x, y):
    """A hall's shape: [half width, half depth, power], 2 being round, 8 square."""
    a, b, n = shape
    return (np.abs(x) / a) ** n + (np.abs(y) / b) ** n < 1


def settle(hard, walk, shops, at):
    """The nearest place to `at` where a hand-drawn group of shops fits: each
    with two tiles of floor behind and in front; the street may come up to it."""
    H, W = hard.shape
    bad = hard | walk
    ok = np.ones((H, W), bool)
    for _, dx, dy, side in shops:
        for b, x, y, w, h in ((bad, dx, dy - 2, SW, SD + 4), (hard, dx, dy + SD if side == "n" else dy - AISLE, SW, AISLE)):
            f = fits(b, w, h)
            q = np.zeros((H, W), bool)
            r0, r1, c0, c1 = max(0, -y), min(H, f.shape[0] - y), max(0, -x), min(W, f.shape[1] - x)
            q[r0:r1, c0:c1] = f[r0 + y:r1 + y, c0 + x:c1 + x]
            ok &= q
    ok = np.argwhere(ok)
    if not len(ok):
        return None
    r, c = ok[int(np.argmin(np.hypot(ok[:, 0] - at[1], ok[:, 1] - at[0])))]
    return int(r), int(c)


def court_of(key):
    """Where a station's landmark stands (deck_courts.gd COURTS)."""
    src = open(os.path.join(V.REPO, "godot", "src", "stations", "deck_courts.gd")).read()
    q = re.search(r'"%s": \["(\w+)", Vector2\((\d+), (\d+)\)\]' % key, src)
    return int(q.group(2)), int(q.group(3))


def plan(shape, key=""):
    """The deck of a shape; with a key, that station's own layout of it (station_layouts.py)."""
    own_ = OWN.LAYOUTS[key] if key else {}
    p, m, trams = bodies(shape)
    d = S.SHAPES[shape]
    x0, y0 = float(p.X.min()), float(p.Y.min())
    W, H = int(np.ptp(p.X) / K) + 1, int(np.ptp(p.Y) / K) + 1
    xs, ys = (np.arange(W) + 0.5) * K + x0, (np.arange(H) + 0.5) * K + y0
    ii = np.clip(((xs - p.X[0, 0]) / S.U).round().astype(int), 0, m.shape[0] - 1)
    jj = np.clip(((p.Y[0, 0] - ys) / S.U).round().astype(int), 0, m.shape[1] - 1)
    deck = m[np.ix_(ii, jj)].T
    X, Y = np.meshgrid(xs, ys)
    tx, ty = d["tower"]
    hall_ = own_.get("hall", (HALL / K, HALL / K, 2))
    hall = inside(hall_, (X - tx) / K, (Y - ty) / K)
    start = (int((ty - y0) / K), int((tx - x0) / K))
    inner = shrink(deck)
    inner &= reach(inner, start)              # the Claw's horns hang outside: closed
    street, rail = np.zeros_like(deck), np.zeros_like(deck)
    for deg, x, y in d["docks"]:
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        k = (x - c * 62, y - s * 62)
        for (ax, ay), (bx, by) in (((tx, ty), k), (k, (x, y))):
            L = max(math.hypot(bx - ax, by - ay), 1.0)
            u = ((X - ax) * (bx - ax) + (Y - ay) * (by - ay)) / L
            v = (-(X - ax) * (by - ay) + (Y - ay) * (bx - ax)) / L
            on = (u > -9) & (u < L + 9)
            street |= on & (np.abs(v) < STREET)
            rail |= on & (np.abs(v) < K * 0.5)
    lane = np.zeros_like(deck)
    for pts, half in own_.get("lanes", []):       # its side streets, in tiles
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = max((bx - ax) ** 2 + (by - ay) ** 2, 1e-6)
            u = np.clip((((X - x0) / K - ax) * (bx - ax) + ((Y - y0) / K - ay) * (by - ay)) / n, 0, 1)
            lane |= np.hypot((X - x0) / K - ax - u * (bx - ax), (Y - y0) / K - ay - u * (by - ay)) < half
    street &= inner & ~hall
    hall &= inner
    avenue = street.copy()
    street |= lane & inner & ~hall
    walk = street | hall
    hard = ~inner
    marks = []
    seen = {}
    for kind, i, x, y, a, b in p.placed:
        if kind == "c":
            kind = "t" if i == 0 and shape != "swarm" else "c"
        n = seen.get(kind, 0)
        seen[kind] = n + 1
        if kind not in MARKS or (shape, kind, n) in SKIP:
            continue
        c0, r0 = int(round((x - a / 2 - x0) / K)), int(round((y - b / 2 - y0) / K))
        w, h = int(round(a / K)), int(round(b / K))
        fp = np.zeros_like(deck)
        fp[r0:r0 + h, c0:c0 + w] = True
        if (fp & (avenue | hall | ~inner)).any():
            fp &= inner & ~avenue & ~hall
        street &= ~fp
        walk &= ~fp
        marks.append([MARKS[kind], c0, r0, w, h, fp])
        hard |= fp
    # ------------------------------------------------------------- shops
    shops, parts = {}, []
    todo = [(n, SHOPS[n]) for n in ("ship", "yard", "food", "gear", "hub")] if not key else []
    if key:
        cx, cy = court_of(key)
        hard |= np.hypot((X - x0) / K - cx, (Y - y0) / K - cy) < COURT + 1.0      # the landmark's court stays as it is
    keep = np.zeros_like(deck)
    for x, y, w, h in LIFTS.get(shape, []) if key else []:
        keep[y:y + h, x:x + w] = True
    hard |= keep
    for name, at_, near_ in own_.get("groups", []):
        q = settle(hard, walk, at_, near_)
        if q is None:
            raise SystemExit("%s: no room for %s" % (key, at_))
        r, c = q
        off = math.hypot(c - near_[0], r - near_[1])
        if off > 3:
            print("  %s: %s stands %d tiles off, at %d, %d" % (key, at_[0][0], off, c, r))
        for z, dx, dy, side in at_:
            shops[z] = [c + dx, r + dy, side]
            parts.append((DISTRICTS.index(name), r + dy - (0 if side == "n" else AISLE), c + dx, SW, SD + AISLE))
        for _, dx, dy, side in at_:
            hard[r + dy - (1 if side == "n" else AISLE):r + dy + SD + (AISLE if side == "n" else 1), c + dx:c + dx + SW] = True
    while todo:
        name, ids = todo.pop(0)
        want = WANT[shape][name]
        if isinstance(want, int):
            _, wx, wy = d["docks"][want]
        else:
            q = [t for t in marks if t[0] == MARKS[want]] or [t for t in marks if t[0] == "drydock"]
            wx, wy = ((q[0][1] + q[0][3] / 2) * K + x0, (q[0][2] + q[0][4] / 2) * K + y0) if q else (tx, ty)
        best = None
        for cols in range(1, max(len(ids[0]), len(ids[1])) + 1):
            at_, h = stack(ids, cols)
            w = max(q[1] for q in at_) + SW
            for r, c in np.argwhere(fits(hard | walk, w, h)):
                cx, cy = (c + w / 2) * K + x0, (r + h / 2) * K + y0
                e = 0.5 * math.hypot(cx - wx, cy - wy) + 0.9 * math.hypot(cx - tx, cy - ty) + (h + w) * 3 + abs(h - w)
                if best is None or e < best[0]:
                    best = (e, int(r), int(c), w, h, at_)
        if best is None:
            if len(ids[0]) + len(ids[1]) <= 1:
                raise SystemExit("%s: no room for %s" % (shape, ids))
            cut = [(len(q) + 1) // 2 for q in ids]
            if min(len(q) for q in ids) == 0 or max(cut) == max(len(q) for q in ids) == 1:
                cut = [cut[0], 0] if ids[0] and ids[1] else cut
            todo[:0] = [(name, [ids[0][:cut[0]], ids[1][:cut[1]]]), (name, [ids[0][cut[0]:], ids[1][cut[1]:]])]
            continue
        _, r, c, w, h, at_ = best
        for z, dx, dy, side in at_:
            shops[z] = [c + dx, r + dy, side]
        parts.append((DISTRICTS.index(name), r, c, w, h))
        hard[r:r + h, c:c + w] = True
    unit = np.zeros_like(deck)
    for c, r, _ in shops.values():
        unit[r:r + SD, c:c + SW] = True
    # -------------------------------------------------- districts by street
    own = np.full(deck.shape, 9)
    left = inner & ~walk
    R, C = np.indices(deck.shape)
    while left.any():
        a = reach(left, tuple(np.argwhere(left)[0]))
        left &= ~a
        inn = [q for q in parts if a[q[1]:q[1] + q[4], q[2]:q[2] + q[3]].any()]
        if not inn:
            continue
        D = [np.hypot(np.maximum(np.maximum(q[1] - R, R - q[1] - q[4] + 1), 0), np.maximum(np.maximum(q[2] - C, C - q[2] - q[3] + 1), 0)) for q in inn]
        own[a] = np.array([q[0] for q in inn])[np.argmin(D, axis=0)][a]
    mark = np.zeros_like(deck)
    for q in marks:
        mark |= q[5]
    # ---------------------------------------------- housing and squares
    solid = ~inner | unit | mark
    blocks, squares = [], []
    yard = np.zeros_like(deck)
    for q in parts:
        yard[q[1]:q[1] + q[4], q[2]:q[2] + q[3]] = True
    open_ = inner & ~walk & ~grow(unit | mark | walk, 2) & ~yard & ~keep
    built = np.zeros_like(deck)
    rng = np.random.default_rng(d["seed"] * 101)
    # squares by the streets and the shops, a few houses among them, and on all
    # the ground nobody needs the station's own mass: housing wall to wall,
    # tallest against the hull. The hull is true, the way round it is short.
    near = grow(walk | unit, 5)
    for cx, cy, w, h in own_.get("squares", []):
        ok = np.argwhere(fits(~open_ | built, w, h))
        if len(ok):
            r, c = (int(v) for v in ok[int(np.argmin(np.hypot(ok[:, 0] + h / 2 - cy, ok[:, 1] + w / 2 - cx)))])
            if math.hypot(c + w / 2 - cx, r + h / 2 - cy) > 6:
                print("  %s: a square stands at %d, %d, not %d, %d" % (key, c + w / 2, r + h / 2, cx, cy))
            built[r:r + h, c:c + w] = True
            squares.append([c, r, w, h, int(own[r + h // 2, c + w // 2])])
    if key and not any(q[2] >= 12 and q[3] >= 8 for q in squares):
        raise SystemExit("%s: needs a square of 12 x 8 for festivals and cups" % key)
    for w, h, _ in SQUARES if not own_.get("squares") else []:
        ok = np.argwhere(fits(~open_ | grow(built, 3), w, h))
        if len(ok):
            r, c = (int(v) for v in ok[int(np.argmin([rng.random() * 0.2 - near[r:r + h, c:c + w].mean() for r, c in ok]))])
            built[r:r + h, c:c + w] = True
            squares.append([c, r, w, h, int(own[r + h // 2, c + w // 2])])
    need = grow(walk, 4) | grow(unit, 4) | grow(mark, 3) | grow(built, 2) | yard | keep
    rim = grow(~inner, 9)
    mass = np.zeros_like(deck)
    seen_from = need & ~yard & inner
    for w, h, n, *most in HOUSES[own_.get("houses", "")]:
        hh = h + hidden(n)
        while not most or most[0] > 0:
            ok = np.argwhere(fits(~inner | need | mass, w, hh))
            if not len(ok):
                break
            if most:
                most[0] -= 1
                near_ = [min(math.hypot(r + hh - b[1] - b[3], c + w / 2 - b[0] - b[2] / 2) for b in blocks) if blocks else 60 for r, c in ok]
                sc = [-4 * seen_from[r + hh:r + hh + 3, c:c + w].mean() - min(d, 40) / 40 + rng.random() * 0.1 for (r, c), d in zip(ok, near_)]
            else:
                sc = [-rim[r:r + hh, c:c + w].mean() - 0.004 * r + rng.random() * 0.1 for r, c in ok]
            r, c = (int(v) for v in ok[int(np.argmin(sc))])
            mass[r:r + hh, c:c + w] = True
            blocks.append([c, r, w, hh, n])
    solid |= mass
    # yards between them that lead nowhere are roofed over
    walls = solid | ~inner
    wide = fits_at(~walls, 3)
    gap = inner & ~need & ~mass & ~wide
    solid |= gap & grow(mass, 2)
    if not reach(~solid, start)[~solid & need].all():
        solid &= ~gap
    # everything you can stand on must be reached with room to pass
    free = ~grow_out(solid, 0)
    seen_ = reach(free, start)
    for z, (c, r, side) in shops.items():
        q = (r + SD, c + SW // 2) if side == "n" else (r - 1, c + SW // 2)
        if not seen_[q]:
            raise SystemExit("%s: you can't walk to %s" % (shape, z))
    lost = free & ~seen_
    # ------------------------------------------------------------- write
    g = np.full(deck.shape, " ")
    g[deck] = "#"
    for i in range(5):
        g[inner & (own == i)] = "abcde"[i]
    g[inner & (own == 9)] = "q"
    g[street] = "="
    g[hall] = "O"
    g[rail & street] = "-"
    g[(lost | (gap & solid)) & (g != "#")] = "x"
    docks = []
    for deg, x, y in d["docks"]:
        cs, sn = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        u, v = (X - x) * cs + (Y - y) * sn, -(X - x) * sn + (Y - y) * cs
        g[street & (u > -26) & (np.abs(v) < STREET)] = "+"
        docks.append([round((x - x0) / K, 2), round((y - y0) / K, 2), deg])
    for q in marks:
        g[q[5]] = "M"
    for c, r, w, h, _ in blocks:
        g[r:r + h, c:c + w] = "B"
    lines = [[[round((a - x0) / K, 2), round((b - y0) / K, 2)] for a, b in t] for t in trams]
    out = {"size": [W, H], "at": [round(x0, 1), round(y0, 1)], "tower": [round((tx - x0) / K, 2), round((ty - y0) / K, 2)],
            "shops": shops, "docks": docks, "marks": [q[:5] for q in marks], "blocks": blocks, "squares": squares, "trams": lines,
            "rows": ["".join(r) for r in g], "hall": [round(v, 2) for v in hall_]}
    near_ = [(int(cx - COURT - 1), int(cy - COURT - 1), int(2 * COURT + 3), int(2 * COURT + 3))] if key else []
    roomy(out, LIFTS.get(shape, []) + near_ if key else [])
    return out


HEAD = '''extends RefCounted
## Written by art/voxel/pipeline/station_plans.py: don't edit by hand.
## The inside of each great station, one deck cut to the outline its body has
## in space. What the letters and lists mean is in that script's docstring.
const K := %.1f                 # world units outside to a floor tile
const DISTRICTS := %s
const DISTRICTS_KEYS := "abcde"
const PLANS := {
'''
COL = {" ": (9, 12, 20), "#": (96, 110, 140), "O": (190, 200, 224), "=": (112, 122, 146), "-": (255, 214, 110), "+": (230, 190, 60),
       "a": (40, 80, 120), "b": (120, 86, 30), "c": (120, 50, 80), "d": (120, 64, 34), "e": (34, 100, 80), "q": (44, 50, 70), "x": (60, 64, 80), "B": (20, 22, 34), "M": (150, 210, 150)}


# shops whose fittings fill their back wall from side to side: they only get deeper
FITTED = {"contracts", "barber", "threads", "cafe", "noodles", "grill", "bar"}
MORE = 2                       # tiles a shop may gain, each way
FRONT = 5                      # clear floor left before it


def roomy(q, keep=()):
    """Give each shop more floor where nothing is in the way: whole rows get
    deeper together, those at a row's end also wider. A shop that grew carries
    its width and depth: [column, row, side, wide, deep]."""
    rows = q["rows"]
    H, W = len(rows), len(rows[0])
    ground = np.array([[c in "abcdeq" for c in r] for r in rows])
    way = np.array([[c in "abcdeq=-+O" for c in r] for r in rows])
    for x, y, w, h in [s[:4] for s in q["squares"]] + list(keep):
        ground[y:y + h, x:x + w] = False
        way[y:y + h, x:x + w] = False
        if w >= 12 and h >= 8:                 # a festival spills out over its square's edge
            ground[max(0, y - 3):y + h + 4, max(0, x - 3):x + w + 3] = False
    box = {z: [s[0], s[1], SW, SD] for z, s in q["shops"].items()}
    side = {z: s[2] for z, s in q["shops"].items()}

    def taken(but):
        t = np.zeros((H, W), bool)
        for z, (x, y, w, h) in box.items():
            if z not in but:
                t[y:y + h, x:x + w] = True
        return t

    def clear(a, x0, y0, x1, y1):
        return x0 >= 0 and y0 >= 0 and x1 <= W and y1 <= H and a[y0:y1, x0:x1].all()

    groups = []                  # neighbours in a row
    for z in sorted(box, key=lambda k: (side[k], box[k][1], box[k][0])):
        last = groups[-1] if groups else None
        if last and side[last[-1]] == side[z] and box[last[-1]][1] == box[z][1] and box[last[-1]][0] + SW == box[z][0]:
            last.append(z)
        else:
            groups.append([z])
    for _ in range(MORE):
        for gr in groups:
            t = taken(gr)
            x0, y, _, h = box[gr[0]]
            x1 = box[gr[-1]][0] + SW
            n = side[gr[0]] == "n"
            new = (y + h, y + h + 1) if n else (y - 1, y)
            front = (y + h + 1, y + h + 1 + FRONT) if n else (y - 1 - FRONT, y - 1)
            if clear(ground & ~t, x0, new[0], x1, new[1]) and clear(way & ~t, x0, front[0], x1, front[1]):
                for z in gr:
                    box[z][1] -= 0 if n else 1
                    box[z][3] += 1
    for _ in range(MORE):
        for gr in groups:
            for z, d in ((gr[0], -1), (gr[-1], 1)):
                x, y, w, h = box[z]
                if z in FITTED or w >= SW + MORE:
                    continue
                t = taken([z])
                a = (x - 1, x) if d < 0 else (x + w, x + w + 1)
                past = (a[0] - 3, a[0]) if d < 0 else (a[1], a[1] + 3)      # and a way round it
                n = side[z] == "n"
                y0, y1 = (y, y + h + FRONT) if n else (y - FRONT, y + h)
                if clear(ground & ~t, a[0], y, a[1], y + h) and clear(way & ~t, a[0], y0, a[1], y1) and clear(way & ~t, past[0], y, past[1], y + h):
                    box[z][0] -= 1 if d < 0 else 0
                    box[z][2] += 1
    for z, (x, y, w, h) in box.items():
        q["shops"][z] = [x, y, side[z]] + ([w, h] if (w, h) != (SW, SD) else [])


def png(shape, q, folder):
    from PIL import Image, ImageDraw
    s = 9
    im = Image.fromarray(np.array([[COL[c] for c in r] for r in q["rows"]], np.uint8)).resize((q["size"][0] * s, q["size"][1] * s), 0)
    dr = ImageDraw.Draw(im)
    for z, (c, r, side, *more) in q["shops"].items():
        w, h = more or (SW, SD)
        dr.rectangle((c * s, r * s, (c + w) * s - 1, (r + h) * s - 1), fill=(230, 160, 90), outline=(0, 0, 0))
        dr.text((c * s + 4, r * s + (28 if side == "n" else 4)), z, fill=(0, 0, 0))
    for c, r, w, h, _ in q["squares"]:
        dr.rectangle((c * s, r * s, (c + w) * s - 1, (r + h) * s - 1), outline=(255, 255, 255))
    for k, c, r, w, h in q["marks"]:
        dr.text((c * s + 4, r * s + 4), k, fill=(0, 0, 0))
    im.save(os.path.join(folder, "plan_%s.png" % shape))


def main():
    path = os.path.join(V.REPO, "godot", "src", "stations", "station_plans.gd")
    args = sys.argv[1:]
    folder = args.pop(args.index("--png") + 1) if "--png" in args else ""
    want = [a for a in args if a != "--png"] or list(S.SHAPES) + list(OWN.LAYOUTS)
    own = [a for a in want if a in OWN.LAYOUTS]
    want = [a for a in want if a in S.SHAPES]
    out = os.path.join(os.path.dirname(path), "layouts")
    os.makedirs(out, exist_ok=True)
    for key in own:
        q = plan(OWN.LAYOUTS[key]["shape"], key)
        q["shape"] = OWN.LAYOUTS[key]["shape"]
        print(key, q["shape"], "blocks", len(q["blocks"]), "squares", len(q["squares"]))
        if folder:
            png(key, q, folder)
        with open(os.path.join(out, key + ".json"), "w") as f:
            f.write("{\n" + ",\n".join("%s: %s" % (json.dumps(k), json.dumps(v)) for k, v in q.items()) + "\n}\n")
    new = {}
    for s in want:
        new[s] = plan(s)
        flat = "".join(new[s]["rows"])
        print(s, new[s]["size"], "floor", sum(c not in " #BM" for c in flat), "blocks", len(new[s]["blocks"]), "squares", len(new[s]["squares"]))
        if folder:
            png(s, new[s], folder)
    have = {}
    if os.path.exists(path):
        for k, v in re.findall(r'^\t"(\w+)": (\{.*\}),$', open(path).read(), re.M):
            have[k] = json.loads(v)
    have.update(new)
    with open(path, "w") as f:
        f.write(HEAD % (K, json.dumps(DISTRICTS)) + "".join('\t"%s": %s,\n' % (k, json.dumps(have[k])) for k in S.SHAPES if k in have) + "}\n")


if __name__ == "__main__":
    main()
