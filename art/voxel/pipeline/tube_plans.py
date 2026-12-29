"""The great stations with a tube: five separate areas (a medium one: three) inside the same outline as
its body seen from space (station_bodies.py), joined by a ring line instead of
streets. The scale is stretched (K) so the ride between two areas means
something; the ground between them is housing, machinery and sights you pass.

    python3 art/voxel/pipeline/tube_plans.py [--png DIR]

Writes godot/src/stations/tube_plans.gd (tube_deck.gd reads it), for each station:
    size   [tiles east, tiles south]; tile (0, 0) is at world `at` outside
    line   the middle of the track, a closed loop in tiles, LINE_STEP apart
    stops  [how far along the line (tiles), x, y, side]; side 1: the platform is to
           the right of a train that runs the way of the line. In the order of areas
    areas  [x, y, w, h] in tiles, in the order of tube_deck.gd AREAS
    lifts  a lift for each dock, in the order of exchange_dock.DOCKS: [x, y]
    shops  zone id: [column, row, "n" (opens south) or "s" (opens north)], and
           [wide, deep] after it where it isn't the usual 8 x 5 (big: which are 10 wide, the rest 8 x 6)
    spots  things tube_deck.gd builds inside an area: [kind, x, y, w, h]
    sights and beside the line: [kind, x, y, w, h]
    stores zone id: [x, y, w, h], a big store (station_stores.gd), its front to the south
    plots  kept clear for a big store: [area, x, y, w, h]
    blocks what fills the ground by the line: [x, y, w, h, kind], kind 1 to 5 a
           house that many storeys high, below 0 a neon block (TOWERS); the ground
           its height hides is included
    kinds  what each area is (tube_deck.gd KINDS); "port" is a hangar stop with the
           ship shops in it, for a station of three stops
    names  what they are called here: [on the map, on the wall, what is there]
    court  the middle of the round the station's landmark stands in (deck_courts.gd)
    squares, tower  as in station_plans.py: where a festival or a cup is held
    look, seed  the houses beside the line (houses.gd)
    rows   one string per tile row: " " space or hull nobody comes near, "h" that
           hull where the map needs its outline, ":" roofs, "r" the track bed,
           "B" a block, "S" a sight; inside the areas "=" paving, "P" a platform's
           edge (no wall), "a".."e" the raised floor of area 0 to 4
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import station_bodies as S  # noqa: E402
import voxlib as V  # noqa: E402

K = 2.2
SW, SD = 8, 5                  # a shop (exchange.gd SHOP_W, SHOP_D)
LINE_STEP = 2.0
BED = 2.9                      # half the track bed, tiles: two tracks
SEEN = (18, 18)                # how far from the line you can see, tiles east-west and north-south
# neon blocks (tube_deck.gd TOWERS): kind, tiles wide, tiles deep with what they hide
NEON = [(-1, 5, 9), (-2, 5, 6), (-3, 5, 9), (-4, 4, 7), (-5, 5, 10)]
HOUSES = [(5, 13, 13), (4, 11, 12), (4, 8, 12), (3, 9, 10), (3, 6, 9), (2, 7, 7), (2, 4, 6), (1, 5, 5), (1, 3, 4)]

LAYOUTS = {
    "concord_prime": {
        "body": "concord",
        # x, y, way of the line there, side of its platform, straight track before and after
        "stops": [(190, 304, 180, -1, 40, 42), (86, 188, -90, -1, 28, 26), (196, 80, 0, -1, 66, 72), (350, 118, 0, -1, 32, 34), (396, 231, 90, -1, 34, 34)],
        # the way from each stop to the next
        "via": [[(108, 312), (62, 300), (46, 262), (72, 234)], [(96, 130), (112, 98)], [(286, 83), (304, 104)], [(412, 140), (414, 172)], [(376, 284), (320, 294), (268, 292)]],
        "areas": [(146, 307, 86, 34), (24, 165, 59, 46), (128, 39, 140, 38), (318, 73, 66, 42), (399, 200, 73, 62)],
        "open": [(0, 0.16, 0.8)],       # leg, from, to: nothing but space on the far side of the track
        "sights": [
            [0, "berths", 16, 246, 24, 62],
            [1, "dish", 107, 118, 24, 26], [1, "dish", 70, 92, 24, 26], [1, "dish", 132, 104, 24, 26],
            [2, "slip", 246, 85, 32, 18], [2, "slip", 278, 46, 38, 20],
            [3, "garden", 421, 126, 18, 32], [3, "garden", 387, 150, 18, 30],
            [4, "reactor", 300, 262, 30, 26], [4, "tower", 336, 258, 20, 26],
        ],
        "shops": {
            1: {"contracts": (4, 3, "n"), "hidden": (16, 3, "n"), "haulers": (28, 3, "n"), "law": (40, 3, "n")},
            2: {"threads": (38, 3, "n"), "barber": (50, 3, "n"),
                "helmets": (38, 23, "s"), "bots": (49, 23, "s"), "decor": (60, 23, "s"), "pharmacy": (71, 23, "s"), "food2": (82, 23, "s"), "rations": (93, 23, "s")},
            3: {"cafe": (4, 3, "n"), "noodles": (18, 3, "n"), "grill": (40, 3, "n"), "bar": (54, 3, "n")},
            4: {"outfit": (6, 3, "n"), "outfit2": (17, 3, "n"), "paint": (28, 3, "n"), "systems": (43, 3, "n"), "gear": (54, 3, "n"), "ordnance": (64, 3, "n"),
                "fleet": (22, 54, "s"), "modules": (40, 54, "s"), "yard": (58, 54, "s")},
        },
        # big stores (station_stores.gd), open to the south: x, y, w, h
        "stores": {2: {"guns": (3, 16, 28, 17), "armour": (106, 16, 32, 19)}},
        # raised floor in each area: x, y, w, h
        "raised": {0: [(3, 9, 80, 9), (3, 21, 34, 11), (49, 21, 34, 11)], 1: [(1, 1, 52, 11), (1, 15, 33, 29), (37, 15, 14, 29)],
                   2: [(1, 1, 138, 11), (1, 15, 33, 21), (36, 19, 66, 10), (104, 15, 35, 21)], 3: [(1, 1, 64, 11), (3, 15, 60, 19)], 4: [(4, 1, 68, 11), (8, 15, 64, 33), (18, 51, 54, 10)]},
        "spots": {0: [("lounge", 4, 22, 32, 9), ("service", 50, 22, 32, 9)], 1: [("trade", 3, 16, 29, 27), ("yard", 38, 16, 12, 27)],
                  2: [("lounge", 2, 2, 32, 9), ("green", 62, 1, 40, 11), ("lounge", 105, 2, 32, 9), ("promenade", 36, 12, 66, 7)], 3: [("market", 4, 15, 58, 19)], 4: [("showfloor", 10, 16, 60, 31), ("gate", 36, 1, 7, 4)]},
        "plots": {3: (4, 15, 58, 19), 4: (30, 16, 40, 31)},
        "lifts": [(15, 13), (29, 13), (43, 13), (57, 13), (71, 13)],
    },
    # the open market: the widest ring, the trade floor in the west wing, dry docks inside the ring
    "free_port": {
        "body": "free_port", "seed": 11, "big": ["modules", "haulers", "law", "pharmacy", "grill"],
        "names": [["Hangar", "Arrivals quay", "Your ship · every dock"], ["Open Exchange", "The Open Exchange", "Contracts · ore and cargo"], ["Silk Row", "Silk Row", "Clothes · armour · guns · supplies"],
                  ["Lantern Market", "The Lantern Market", "Food and drink"], ["Chandlers' Quay", "Chandlers' Quay", "Ships · fitters · auctions"]],
        "stops": [(207, 337, 180, -1, 48, 46), (82, 92, -90, -1, 34, 34), (245, 103, 0, -1, 76, 76), (400, 145, 0, -1, 44, 44), (397, 246, 90, -1, 34, 36)],
        "via": [[(153, 306), (98, 225)], [(98, 42), (140, 72)], [(326, 106), (342, 128)], [(468, 164), (458, 196), (412, 206)], [(388, 318), (330, 352), (286, 346)]],
        "areas": [(164, 340, 86, 34), (12, 62, 67, 60), (175, 62, 140, 38), (360, 96, 80, 46), (400, 215, 73, 62)],
        "open": [],
        "sights": [
            [0, "drydock", 140, 216, 20, 36], [0, "garden", 100, 150, 18, 32],
            [1, "berths", 100, 18, 40, 20],
            [2, "slip", 320, 56, 38, 24], [2, "slip", 292, 114, 32, 20],
            [3, "dish", 430, 160, 20, 26],
            [4, "reactor", 340, 296, 30, 26], [4, "tower", 262, 300, 20, 26], [4, "dish", 300, 304, 24, 26],
        ],
        "shops": {
            1: {"contracts": (4, 3, "n"), "hidden": (17, 3, "n"), "haulers": (30, 3, "n"), "law": (43, 3, "n")},
            2: {"threads": (38, 3, "n"), "barber": (50, 3, "n"),
                "helmets": (38, 23, "s"), "bots": (49, 23, "s"), "decor": (60, 23, "s"), "pharmacy": (71, 23, "s"), "food2": (82, 23, "s"), "rations": (93, 23, "s")},
            3: {"cafe": (4, 3, "n"), "noodles": (20, 3, "n"), "grill": (48, 3, "n"), "bar": (64, 3, "n")},
            4: {"outfit": (6, 3, "n"), "outfit2": (17, 3, "n"), "paint": (28, 3, "n"), "systems": (43, 3, "n"), "gear": (54, 3, "n"), "ordnance": (64, 3, "n"),
                "fleet": (22, 54, "s"), "modules": (40, 54, "s"), "yard": (58, 54, "s")},
        },
        "stores": {2: {"guns": (3, 16, 28, 17), "armour": (106, 16, 32, 19)}},
        "raised": {0: [(3, 9, 80, 9), (3, 21, 34, 11), (49, 21, 34, 11)], 1: [(1, 1, 58, 11), (1, 15, 33, 29), (1, 47, 58, 12)],
                   2: [(1, 1, 138, 11), (1, 15, 33, 21), (36, 19, 66, 10), (104, 15, 35, 21)], 3: [(1, 1, 78, 11), (3, 15, 74, 21)], 4: [(4, 1, 68, 11), (8, 15, 64, 33), (18, 51, 54, 10)]},
        "spots": {0: [("lounge", 4, 22, 32, 9), ("service", 50, 22, 32, 9)], 1: [("trade", 3, 16, 29, 27), ("market", 2, 48, 56, 10)],
                  2: [("lounge", 2, 2, 32, 9), ("green", 62, 1, 40, 11), ("lounge", 105, 2, 32, 9), ("promenade", 36, 12, 66, 7)], 3: [("market", 4, 16, 38, 19)], 4: [("showfloor", 10, 16, 60, 31), ("house", 36, 1, 7, 4)]},
        "plots": {},
        "court": (1, 47, 29), "square": (3, 49, 18, 24, 14),
        "lifts": [(15, 13), (29, 13), (43, 13), (57, 13), (71, 13)],
    },
    # where careers start: three stops, homes in between
    "kepler": {
        "body": "colony", "seed": 5, "neon": (0.04, 0.14), "kinds": ["port", "shops", "exchange"], "big": ["systems", "modules", "armour", "pharmacy", "law"],
        "names": [["Ring Docks", "The Ring Docks", "Your ship · shipworks"], ["Town Market", "Town Market", "Food · clothes · armour · guns"], ["Pilots' Hall", "The Pilots' Hall", "Contracts · ore and cargo"]],
        "stops": [(200, 292, 180, -1, 54, 54), (90, 115, 0, -1, 62, 64), (267, 203, 90, -1, 28, 28)],
        "via": [[(96, 266), (50, 212), (22, 150)], [(184, 140), (236, 152)], [(264, 268)]],
        "areas": [(150, 295, 100, 64), (30, 56, 120, 56), (270, 180, 70, 46)],
        "open": [],
        "sights": [
            [0, "garden", 62, 152, 24, 32], [0, "tower", 104, 214, 20, 26], [0, "dish", 34, 246, 24, 26],
            [1, "berths", 196, 92, 44, 26], [1, "drydock", 196, 164, 36, 20],
            [2, "breakers", 222, 226, 30, 26],
        ],
        "shops": {
            0: {"outfit": (6, 23, "n"), "outfit2": (21, 23, "n"), "paint": (36, 23, "n"), "systems": (51, 23, "n"), "gear": (66, 23, "n"), "ordnance": (81, 23, "n"),
                "fleet": (8, 55, "s"), "modules": (26, 55, "s"), "yard": (44, 55, "s")},
            1: {"cafe": (4, 3, "n"), "noodles": (18, 3, "n"), "grill": (32, 3, "n"), "bar": (46, 3, "n"), "threads": (64, 3, "n"), "barber": (78, 3, "n"), "armour": (92, 3, "n"), "guns": (106, 3, "n"),
                "food2": (10, 41, "s"), "rations": (27, 41, "s"), "pharmacy": (44, 41, "s"), "helmets": (67, 41, "s"), "bots": (84, 41, "s"), "decor": (101, 41, "s")},
            2: {"contracts": (8, 3, "n"), "hidden": (24, 3, "n"), "haulers": (40, 3, "n"), "law": (56, 3, "n")},
        },
        "stores": {},
        "raised": {0: [(3, 9, 94, 9), (3, 21, 94, 12), (3, 35, 94, 14), (4, 52, 53, 10), (63, 52, 34, 10)], 1: [(1, 1, 118, 11), (2, 15, 116, 19), (6, 37, 108, 11)], 2: [(6, 1, 62, 11), (7, 15, 33, 29)]},
        "spots": {0: [("showfloor", 8, 35, 84, 14), ("service", 64, 53, 32, 9)], 1: [("market", 40, 15, 58, 19)], 2: [("trade", 9, 16, 29, 27)]},
        "plots": {},
        "court": (2, 54, 29), "square": (1, 8, 17, 24, 14),
        "lifts": [(22, 13), (36, 13), (50, 13), (64, 13), (78, 13)],
    },
}
KINDS = ["hangar", "exchange", "shops", "food", "sales"]


def curve(a, mids, b, da, db):
    """Through all of them, leaving a along da and reaching b along db."""
    p = [np.array(q, float) for q in [a] + mids + [b]]
    p = [p[0] - da * np.linalg.norm(p[1] - p[0]) * 0.8] + p + [p[-1] + db * np.linalg.norm(p[-1] - p[-2]) * 0.8]
    out = []
    for i in range(1, len(p) - 2):
        # centripetal: no loops where the points crowd
        t = [0.0]
        for k in range(3):
            t.append(t[-1] + max(np.linalg.norm(p[i + k] - p[i + k - 1]) ** 0.5, 1e-6))
        for u in np.linspace(t[1], t[2], 40, endpoint=False):
            A = [(t[k + 1] - u) / (t[k + 1] - t[k]) * p[i - 1 + k] + (u - t[k]) / (t[k + 1] - t[k]) * p[i + k] for k in range(3)]
            B = [(t[k + 2] - u) / (t[k + 2] - t[k]) * A[k] + (u - t[k]) / (t[k + 2] - t[k]) * A[k + 1] for k in range(2)]
            out.append((t[2] - u) / (t[2] - t[1]) * B[0] + (u - t[1]) / (t[2] - t[1]) * B[1])
    return out


def ring(lay):
    """The loop resampled evenly, where the stops are along it, and which leg
    each point is on and how far through."""
    way = [np.array([math.cos(math.radians(s[2])), math.sin(math.radians(s[2]))]) for s in lay["stops"]]
    at = [np.array(s[:2], float) for s in lay["stops"]]
    n = len(at)
    pts, mark = [], []
    for i in range(n):
        j = (i + 1) % n
        mark.append(len(pts))
        pts += [at[i] + way[i] * u for u in np.arange(0, lay["stops"][i][5], 1.0)]
        pts += curve(at[i] + way[i] * lay["stops"][i][5], lay["via"][i], at[j] - way[j] * lay["stops"][j][4], way[i], way[j])
        pts += [at[j] - way[j] * u for u in np.arange(lay["stops"][j][4], 0, -1.0)]
    pts = np.array(pts)
    d = np.hypot(*(np.vstack([pts[1:], pts[:1]]) - pts).T)
    cum = np.concatenate([[0], np.cumsum(d)])
    loop = np.vstack([pts, pts[:1]])
    m = int(round(cum[-1] / LINE_STEP))
    s = np.arange(m) * cum[-1] / m
    line = np.stack([np.interp(s, cum, loop[:, k]) for k in range(2)], 1)
    stops = [cum[q] for q in mark]
    leg = np.searchsorted(np.array(stops), s, side="right") - 1
    ends = stops[1:] + [cum[-1]]
    part = np.array([(s[k] - stops[leg[k]]) / (ends[leg[k]] - stops[leg[k]]) for k in range(m)])
    return line, stops, cum[-1], leg, part


def plan(name):
    lay = LAYOUTS[name]
    p, m, _ = S.body(lay["body"])
    x0, y0 = float(p.X.min()), float(p.Y.min())
    W, H = int(np.ptp(p.X) / K) + 1, int(np.ptp(p.Y) / K) + 1
    xs, ys = (np.arange(W) + 0.5) * K + x0, (np.arange(H) + 0.5) * K + y0
    ii = np.clip(((xs - p.X[0, 0]) / S.U).round().astype(int), 0, m.shape[0] - 1)
    jj = np.clip(((p.Y[0, 0] - ys) / S.U).round().astype(int), 0, m.shape[1] - 1)
    hull = m[np.ix_(ii, jj)].T
    line, stops, L, leg, part = ring(lay)
    X, Y = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
    dist, who = np.full(hull.shape, 1e9), np.zeros(hull.shape, int)
    seen = np.zeros_like(hull)
    for i, (px, py) in enumerate(line):
        d = np.hypot(X - px, Y - py)
        who = np.where(d < dist, i, who)
        dist = np.minimum(dist, d)
        seen |= (np.abs(X - px) < SEEN[0]) & (np.abs(Y - py) < SEEN[1])
    g = np.full(hull.shape, " ")
    g[hull] = "h"
    area = np.zeros_like(hull)
    shops, spots, plots, stores = {}, [], [], {}
    for i, (ax, ay, aw, ah) in enumerate(lay["areas"]):
        if not hull[ay:ay + ah, ax:ax + aw].all():
            raise SystemExit("%s: area %d leaves the hull" % (name, i))
        if dist[ay:ay + ah, ax:ax + aw].min() < BED:
            raise SystemExit("%s: area %d is on the track" % (name, i))
        area[ay:ay + ah, ax:ax + aw] = True
        seen[max(0, ay - SEEN[1]):ay + ah + SEEN[1], max(0, ax - SEEN[0]):ax + aw + SEEN[0]] = True
    for _, x, y, w, h in [q[1:] for q in lay["sights"]]:
        seen[max(0, y - 14):y + h + 14, max(0, x - 14):x + w + 14] = True
    seen &= hull
    # space beside an open stretch
    nxt = np.roll(line, -1, 0) - line
    right = (X - line[who][..., 0]) * -nxt[who][..., 1] + (Y - line[who][..., 1]) * nxt[who][..., 0]
    void = np.zeros_like(hull)
    for k, a, b in lay["open"]:
        void |= (leg[who] == k) & (part[who] > a) & (part[who] < b) & (right < 0) & (dist < 60)
    seen &= ~void
    bed = (dist < BED + 0.4) & ~area
    sights = [list(q[1:]) for q in lay["sights"]]
    used = ~seen | bed | area
    for kind, x, y, w, h in sights:
        if bed[y:y + h, x:x + w].any():
            raise SystemExit("%s: %s is on the track" % (name, kind))
        used[y:y + h, x:x + w] = True
    # keep a tile clear by the bed and the areas, so nothing touches a train
    keep = (dist < BED + 1.2) | (np.pad(area, 1)[2:, 1:-1] | np.pad(area, 1)[:-2, 1:-1] | np.pad(area, 1)[1:-1, 2:] | np.pad(area, 1)[1:-1, :-2])
    used |= keep
    rng = random.Random(name)
    blocks = []
    for r in range(H):
        for c in range(W):
            if used[r, c]:
                continue
            # neon where the shops and the food are, plain homes toward the docks
            north = 1.0 - r / H
            low, more = lay.get("neon", (0.3, 0.55))
            pool = NEON if rng.random() < low + north * more else HOUSES
            for kind, w, h in rng.sample(pool, len(pool)) + HOUSES[-4:]:
                # nothing tall just south of an area: it would hide its floor
                if kind < 0 and "court" in lay and area[max(0, r + h - 15):r, c:c + w].any():
                    continue
                if r + h <= H and c + w <= W and not used[r:r + h, c:c + w].any():
                    used[r:r + h, c:c + w] = True
                    g[r:r + h, c:c + w] = "B"
                    blocks.append([c, r, w, h, kind])
                    break
    g[seen & (g == "h")] = ":"
    for _, x, y, w, h in sights:
        g[y:y + h, x:x + w] = "S"
    g[bed] = "r"
    for i, (ax, ay, aw, ah) in enumerate(lay["areas"]):
        g[ay:ay + ah, ax:ax + aw] = "="
        for x, y, w, h in lay["raised"][i]:
            g[ay + y:ay + y + h, ax + x:ax + x + w] = "abcde"[i]
        for z, (x, y, side) in lay["shops"].get(i, {}).items():
            w, h = (10 if z in lay["big"] else 8, 6) if "big" in lay else (SW, SD)
            shops[z] = [ax + x, ay + y, side] + ([w, h] if "big" in lay else [])
            if x < 0 or x + w > aw or y + h > ah:
                raise SystemExit("%s: %s leaves its area" % (name, z))
        for z, (x, y, w, h) in lay["stores"].get(i, {}).items():
            stores[z] = [ax + x, ay + y, w, h]
            if x < 0 or x + w > aw or y + h > ah:
                raise SystemExit("%s: the big %s store leaves its area" % (name, z))
        spots += [[k, ax + x, ay + y, w, h] for k, x, y, w, h in lay["spots"][i]]
        if i in lay["plots"]:
            x, y, w, h = lay["plots"][i]
            plots.append([i, ax + x, ay + y, w, h])
        edge = np.zeros_like(hull)
        edge[ay:ay + ah, ax:ax + aw] = dist[ay:ay + ah, ax:ax + aw] < BED + 1.0
        g[edge] = "P"
    hx, hy = lay["areas"][0][:2]
    side = [s[3] for s in lay["stops"]]
    extra = {"body": lay["body"], "kinds": lay.get("kinds", KINDS), "names": lay.get("names", []), "look": lay.get("look", "neon"), "seed": lay.get("seed", 7)}
    if "court" in lay:
        i, x, y = lay["court"]
        ax, ay = lay["areas"][i][:2]
        extra.update(court=[ax + x, ay + y], paths=[])
    if "square" in lay:
        i, x, y, w, h = lay["square"]
        ax, ay = lay["areas"][i][:2]
        # a festival hangs its strings south of the "tower"
        extra.update(squares=[[ax + x, ay + y, w, h, i]], tower=[ax + x + w / 2, ay + y + h / 2 - 7.5], trams=[])
    return {**extra, "size": [W, H], "at": [round(x0, 1), round(y0, 1)], "loop": round(L, 2),
            "line": [[round(float(a), 2), round(float(b), 2)] for a, b in line],
            "stops": [[round(float(s), 2), q[0], q[1], side[i]] for i, (s, q) in enumerate(zip(stops, lay["stops"]))],
            "areas": [list(a) for a in lay["areas"]], "lifts": [[hx + a, hy + b] for a, b in lay["lifts"]],
            "shops": shops, "spots": spots, "sights": sights, "plots": plots, "stores": stores, "blocks": blocks,
            "docks": [[round((x - x0) / K, 2), round((y - y0) / K, 2), deg] for deg, x, y in S.SHAPES[lay["body"]]["docks"]],
            "rows": ["".join(r).rstrip() for r in g]}


HEAD = '''extends RefCounted
## Written by art/voxel/pipeline/tube_plans.py: don't edit by hand.
## The stations whose areas are joined by a tube. What the letters and lists
## mean is in that script's docstring.
const K := %.1f                 # world units outside to a floor tile
const PLANS := {
'''
COL = {" ": (9, 12, 20), "h": (40, 44, 60), ":": (70, 78, 100), "r": (255, 90, 90), "B": (24, 28, 44), "S": (70, 120, 90), "=": (150, 160, 184), "P": (255, 255, 255),
       "a": (150, 120, 40), "b": (50, 100, 150), "c": (150, 60, 100), "d": (150, 100, 40), "e": (40, 130, 110)}


def png(name, q, folder):
    from PIL import Image, ImageDraw
    s = 5
    im = Image.fromarray(np.array([[COL[c] for c in r.ljust(q["size"][0])] for r in q["rows"]], np.uint8)).resize((q["size"][0] * s, q["size"][1] * s), 0)
    dr = ImageDraw.Draw(im)
    for c, r, w, h, k in q["blocks"]:
        dr.rectangle((c * s, r * s, (c + w) * s - 1, (r + h) * s - 1), outline=(200, 80, 200) if k < 0 else (80, 90, 120))
    for z, (c, r, *_) in q["shops"].items():
        dr.rectangle((c * s, r * s, (c + SW) * s - 1, (r + SD) * s - 1), fill=(230, 160, 90), outline=(0, 0, 0))
        dr.text((c * s + 2, r * s + 8), z, fill=(0, 0, 0))
    for k, c, r, w, h in q["spots"] + q["sights"] + [[z] + v for z, v in q["stores"].items()]:
        dr.rectangle((c * s, r * s, (c + w) * s, (r + h) * s), outline=(255, 255, 120))
        dr.text((c * s + 4, r * s + 4), k, fill=(255, 255, 255))
    for x, y in q["lifts"]:
        dr.rectangle((x * s - 6, y * s - 6, x * s + 6, y * s + 6), fill=(255, 255, 255))
    im.save(os.path.join(folder, "tube_%s.png" % name))


def main():
    args = sys.argv[1:]
    folder = args[args.index("--png") + 1] if "--png" in args else ""
    with open(os.path.join(V.REPO, "godot", "src", "stations", "tube_plans.gd"), "w") as f:
        f.write(HEAD % K)
        for name in LAYOUTS:
            q = plan(name)
            at = [s[0] for s in q["stops"]] + [q["loop"]]
            print(name, q["size"], "blocks", len(q["blocks"]), "legs", [round(b - a) for a, b in zip(at, at[1:])], {c: sum(r.count(c) for r in q["rows"]) for c in ":rB="})
            f.write('\t"%s": %s,\n' % (name, json.dumps(q)))
            if folder:
                png(name, q, folder)
        f.write("}\n")


if __name__ == "__main__":
    main()
