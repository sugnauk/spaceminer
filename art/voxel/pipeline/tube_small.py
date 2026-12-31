"""The layouts of the small stations: no tube, a few places joined by streets
you walk. tube_plans.py builds them (run that one). Each area is laid out from
strips by tube_medium.py's _room; its docstring says how.

A small station has these of its own:
    places   name on the map, on the wall, what is there; kind (tube_deck.gd KINDS), quarter
             (tube_plans.py QUARTERS), x, y, tiles wide, strips
    ways     the streets: [tiles wide, [points]]
    island   the round the landmark stands on, where that is out in a street: [x, y, radius]
    extra    spots by hand: [area, kind, x, y, w, h], in tiles of that area
    rails    a line along a street that old rails follow
K is twice as coarse as for the stations with a tube: the same hull, half as far across.

In the plan "foot" says there is no line, "+" in rows is street, "ways" the streets
again (walk_deck.gd hangs lamps along them).
"""
import math
import random

import numpy as np

import tube_medium as T

K = 4.4
FAR = 24                       # how far from where you walk anything is built, tiles
EDGE = 2                       # ground between a street and an area that is part of the street
T.WALL["foot"] = (1, 1, 1, 1)
SWARM = T.SWARM


def station(body, seed, look, grown, places, ways, sights, big=T.BIG, extra=(), **more):
    lay = dict(body=body, seed=seed, look=look, grown=grown, big=big, sights=[list(s) for s in sights], ways=ways, foot=True, K=K,
               shops={}, stores={}, raised={}, spots={}, areas=[], names=[], kinds=[], quarters=[], neon=(0.1, 0.08))
    for i, (names, kind, quarter, x, y, wide, strips) in enumerate(places):
        w, h = T._room(lay, i, "foot", wide, strips)
        lay["areas"].append((x, y, w, h))
        lay["names"].append(list(names))
        lay["kinds"].append(kind)
        lay["quarters"].append(quarter)
    for i, *spot in extra:                              # what stands where the strips leave a floor bare
        lay["spots"][i].append(tuple(spot))
    lay.update(more)
    return lay


DOCK = [(9, [(0, "@lifts")]), (11, [(0, "outfit outfit2 systems gear ordnance")]), (18, [(0, "@showfloor"), (30, "fleet modules yard @service")])]
FLOOR = [(29, [(33, "@trade"), (0, "contracts hidden haulers law @lounge")])]

LAYOUTS = {
    # A listening post at the edge of the Gulf: one street, the great dish at the end of it
    "farwatch": station(
        "colony", 107, "neon", "courts",
        [(["Warden's Dock", "The Warden's Dock", "Your ship · shipworks"], "port", "wharf", 14, 106, 62, DOCK),
         (["Night Watch", "Night Watch", "Food · armour · guns"], "food", "court", 92, 84, 60,
          [(11, [(0, "cafe noodles bar")]), (19, [(0, "@court @lounge")]), (16, [(0, "@square"), (0, "armour guns")]), (10, [(0, "pharmacy rations")])]),
         (["Listening Floor", "The Listening Floor", "Contracts · ore and cargo"], "exchange", "bazaar", 10, 66, 75, FLOOR)],
        [[8, [(48, 58), (48, 66)]], [8, [(8, 101), (88, 101)]], [8, [(86, 68), (86, 146)]], [6, [(86, 76), (156, 76)]], [6, [(76, 142), (86, 142)]], [6, [(86, 152), (86, 142)]],
         [7, [(20, 58), (84, 58), (86, 68)]]],
        [("array", 27, 14, 40, 38), ("masts", 112, 152, 36, 20), ("garden", 22, 156, 44, 14)]),
    # The last light before the dark: a diggers' camp round the open dig
    "pale_reach": station(
        "colony_b", 109, "ice", "courts",
        [(["Archfoot Dock", "Archfoot Dock", "Your ship · shipworks"], "port", "wharf", 36, 131, 62, DOCK),
         (["Diggers' Pot", "The Diggers' Pot", "Food · armour · guns"], "food", "bazaar", 99, 74, 46,
          [(11, [(0, "cafe noodles bar")]), (16, [(0, "@market")]), (11, [(0, "armour guns")]), (10, [(0, "pharmacy rations")])]),
         (["Arch Floor", "The Arch Floor", "Contracts · relics and cargo"], "exchange", "court", 48, 40, 75, FLOOR),
         (["Camp Green", "The Camp Green", "Festivals and card cups"], "shops", "court", 11, 80, 34, [(24, [(0, "@square")]), (14, [(0, "@green")])])],
        [[8, [(50, 76), (94, 76), (94, 123), (50, 123), (50, 76)]], [7, [(73, 123), (73, 131)]], [7, [(84, 76), (84, 70)]], [6, [(94, 100), (99, 100)]], [6, [(44, 100), (50, 100)]],
         [6, [(72, 76), (72, 123)]]],
        [("dig", 55, 81, 34, 37), ("beacon", 66, 6, 40, 30), ("garden", 112, 146, 30, 24)], island=[72, 100, 10]),
    # A dead company's plant that people moved into: one hall, the shops in its machine bays
    "abandoned_works": station(
        "colony", 103, "rust", "courts",
        [(["Long Hall", "The Long Hall", "Everything under one roof"], "port", "wharf", 10, 82, 160,
          [(11, [(50, "cafe noodles bar"), (52, "outfit outfit2 systems gear ordnance"), (0, "armour guns")]),
           (21, [(50, "@market @court"), (52, "@showfloor"), (0, "@square @lounge")]),
           (29, [(50, "@trade @lounge"), (52, "fleet modules yard @lifts"), (0, "contracts hidden haulers law @lounge pharmacy rations")])])],
        [[7, [(90, 82), (90, 72), (14, 72)]], [7, [(48, 72), (48, 60)]], [7, [(60, 150), (60, 160), (150, 160), (150, 150)]]],
        [("presses", 10, 12, 32, 38), ("cooling", 54, 12, 32, 42), ("drydock", 74, 166, 60, 13), ("breakers", 16, 158, 36, 18), ("garden", 106, 74, 60, 6)],
        extra=[(0, "service", 56, 46, 23, 11), (0, "lounge", 80, 46, 23, 11)]),
    # Where the Swarm raises its young: burrows round one warm pool
    "broodfall": station(
        "swarm", 113, "hive", "burrows",
        [(["Nest Landing", "The Nest Landing", "Your ship · shell fitters"], "port", "trade", 152, 56, 64, DOCK),
         (["Feeding Hollow", "The Feeding Hollow", "Food · armour · guns"], "food", "nursery", 122, 127, 64,
          [(11, [(0, "cafe noodles grill bar")]), (14, [(0, "@market @lounge")]), (11, [(0, "armour guns")]), (10, [(0, "helmets pharmacy food2 rations bots")])]),
         (["Brood Floor", "The Brood Floor", "Contracts · ore and cargo"], "exchange", "trade", 73, 72, 75, FLOOR)],
        [[8, [(152, 66), (150, 70), (150, 92), (138, 114)]], [8, [(164, 100), (160, 108), (138, 114), (112, 112), (98, 103)]], [8, [(138, 114), (140, 128)]], [6, [(190, 100), (190, 166)]]],
        [("nursery", 122, 40, 26, 24), ("cradle", 202, 104, 24, 28), ("vats", 66, 112, 28, 28), ("hatchery", 86, 148, 26, 16), ("vats", 197, 140, 24, 26)], big=SWARM, island=[134, 114, 12]),
    # Ore from the Grinding Belts: a street along the old rails, from the bow to the shaft
    "ironwake": station(
        "clans", 127, "rust", "hold",
        [(["Belt Dock", "The Belt Dock", "Your ship · shipworks"], "port", "yards", 54, 98, 62, DOCK),
         (["Grindstone", "The Grindstone", "Food · armour · guns · clothes"], "food", "mess", 142, 84, 72,
          [(11, [(0, "cafe noodles grill bar")]), (19, [(0, "@court @square")]), (11, [(0, "armour guns threads barber")]), (10, [(0, "helmets pharmacy food2 rations bots")])]),
         (["Weigh House", "The Weigh House", "Contracts · ore and cargo"], "exchange", "yards", 142, 42, 75, [(29, [(0, "contracts hidden haulers law @lounge"), (33, "@trade")])])],
        [[9, [(116, 116), (124, 114), (133, 102), (134, 84), (140, 78), (215, 78)]], [6, [(134, 100), (142, 100)]], [6, [(116, 130), (142, 130)]]],
        [("shaft", 220, 62, 23, 32), ("breakers", 217, 104, 26, 26), ("winding", 164, 14, 36, 22), ("bins", 222, 30, 20, 24), ("bins", 24, 112, 24, 18)],
        rails=[(116, 116), (124, 114), (133, 102), (134, 84), (140, 78), (219.5, 78)]),
}


def near(m, r):
    """Everything within r tiles, as a square."""
    p = np.pad(m, r).astype(int).cumsum(0).cumsum(1)
    p = np.pad(p, ((1, 0), (1, 0)))
    k = 2 * r + 1
    return (p[k:, k:] - p[:-k, k:] - p[k:, :-k] + p[:-k, :-k]) > 0


def plan(name, lay, hull, at, docks):
    import tube_plans as P

    def bad(*what):
        raise SystemExit("%s: %s" % (name, " ".join(map(str, what))))
    H, W = hull.shape
    X, Y = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
    g = np.full(hull.shape, " ")
    g[hull] = "h"
    area, way = np.zeros_like(hull), np.zeros_like(hull)
    for i, (x, y, w, h) in enumerate(lay["areas"]):
        if x < 1 or y < 1 or x + w >= W or y + h >= H or not hull[y:y + h, x:x + w].all():
            bad(lay["names"][i][0], "leaves the hull")
        if area[y:y + h, x:x + w].any():
            bad(lay["names"][i][0], "lies on another")
        area[y:y + h, x:x + w] = True
    for wide, pts in lay["ways"]:
        for a, b in zip(pts, pts[1:]):
            a, b = np.array(a, float), np.array(b, float)
            d = b - a
            t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1]) / max(d @ d, 1e-6), 0, 1)
            way |= np.hypot(X - a[0] - d[0] * t, Y - a[1] - d[1] * t) < wide / 2
    if "island" in lay:
        x, y, r = lay["island"]
        way |= np.hypot(X - x, Y - y) < r
    way |= near(way, EDGE) & near(area, EDGE)            # no slit between a street and the area it runs past
    way &= ~area
    if (way & ~hull).any():
        bad("a street leaves the hull")
    beside = np.zeros_like(hull)
    for k, x, y, w, h in lay["sights"]:
        beside[y:y + h, x:x + w] = True
    seen = hull & (near(way | area, FAR) | near(beside, 9))      # houses round a sight too, not the stars
    used = ~seen | near(way | area, 1)
    sights = []
    for k, x, y, w, h in lay["sights"]:
        if not hull[y:y + h, x:x + w].all() or area[y:y + h, x:x + w].any() or (way[y:y + h, x:x + w].any() and k != "dig"):
            bad(k, "has no room")
        used[y:y + h, x:x + w] = True
        sights.append([k, x, y, w, h])
    ox, oy = lay["areas"][0][:2]
    ways = [[w, [list(p) for p in pts]] for w, pts in lay["ways"]]
    if "island" in lay:
        court = [lay["island"][0], lay["island"][1]]
        lay["court"] = court
    else:
        i, x, y = lay["court"]
        court = [lay["areas"][i][0] + x, lay["areas"][i][1] + y]
    blocks, between = P.grown(lay, random.Random(name), used, g, area | way)
    g[seen & (g == "h")] = ":"
    for k, x, y, w, h in sights:
        g[y:y + h, x:x + w] = "S"
    g[way] = "+"
    shops, spots, stores = {}, [], {}
    for i, (ax, ay, aw, ah) in enumerate(lay["areas"]):
        g[ay:ay + ah, ax:ax + aw] = "="
        for x, y, w, h in lay["raised"][i]:
            g[ay + y:ay + y + h, ax + x:ax + x + w] = "abcde"[i]
        for z, (x, y, side) in lay["shops"][i].items():
            shops[z] = [ax + x, ay + y, side, 10 if z in lay["big"] else 8, 6]
        spots += [[k, ax + x, ay + y, w, h] for k, x, y, w, h in lay["spots"][i]]
    out = {"foot": True, "body": lay["body"], "kinds": lay["kinds"], "names": lay["names"], "look": lay["look"], "seed": lay["seed"], "quarters": lay["quarters"], "grown": lay["grown"],
           "court": court, "paths": [], "ways": ways}
    for k in ("own", "rails", "shown"):
        if k in lay:
            out[k] = lay[k]
    if "square" in lay:
        i, x, y, w, h = lay["square"]
        ax, ay = lay["areas"][i][:2]
        out.update(squares=[[ax + x, ay + y, w, h, i]], tower=[ax + x + w / 2, ay + y + h / 2 - 7.5], trams=[])
    out.update(size=[W, H], at=at, loop=0.0, line=[], stops=[], areas=[list(a) for a in lay["areas"]], lifts=[[ox + a, oy + b] for a, b in lay["lifts"]],
               shops=shops, spots=spots, sights=sights, plots=[], stores=stores, blocks=blocks, **between, docks=docks, rows=["".join(r).rstrip() for r in g])
    return out
