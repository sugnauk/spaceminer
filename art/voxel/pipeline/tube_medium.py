"""The layouts of the medium stations: three stops each. tube_plans.py builds
them (run that one); here each area is laid out from strips, so that a station
fits on a screen.

A room is [tiles wide, strips], a strip [tiles deep, cells], a cell [tiles wide
or 0 for an even share, what stands in it]: shops by their zone id (those in
NORTH along the back wall, the rest along the front), and with an @ the rest:
    lifts, showfloor, service, yard, lounge, green, market   tube_rooms.gd
    trade    the ore market          court   the station's landmark
    square   festivals and cups      store_X   the big store of X
Shops stand evenly apart; too many for their cell is an error.

A stop is (x, y, way, straight before, after, how far its area sits off the
middle): 180 has its area to the south of the line, 0 north, 90 east, -90 west.
"""
NORTH = {"haulers", "law", "contracts", "hidden", "cafe", "noodles", "grill", "bar", "threads", "barber", "armour", "guns", "outfit", "outfit2",
         "paint", "systems", "ordnance", "gear"}
BIG = ["systems", "modules", "armour", "pharmacy", "law"]
SWARM = ["armour", "guns", "pharmacy", "law", "bar", "modules"]
FIXED = {"court": 22, "square": 26, "trade": 31, "games": 9, "quarter": 11}      # how wide those are, whatever the cell; games: left clear for a pool table; quarter: the lift to the Oruun homes
STORES = {"armour": (32, 19), "guns": (28, 17)}
WALL = {180: (1, 9, 1, 1), 0: (1, 1, 1, 6), 90: (5, 1, 1, 1), -90: (1, 1, 6, 1)}      # kept clear inside: west, north, east, south


def _room(lay, i, way, wide, strips):
    """Lays area i out; returns its size."""
    def need(ok, *what):
        if not ok:
            raise SystemExit("%s, area %d: no room for %s" % (lay["body"], i, what))
    left, top, right, bottom = WALL[way]
    y = top
    raised, spots, shops = lay["raised"].setdefault(i, []), lay["spots"].setdefault(i, []), lay["shops"].setdefault(i, {})
    lay["stores"].setdefault(i, {})
    for deep, cells in strips:
        room = wide - left - right - 2 * (len(cells) - 1)
        share = (room - sum(c[0] for c in cells)) // max(1, sum(not c[0] for c in cells))
        x = left
        for w, what in cells:
            w = w or share
            raised.append((x, y, w, deep))
            ids = [z for z in what.split() if z[0] != "@"]
            at = [z[1:] for z in what.split() if z[0] == "@"]
            back, front = [z for z in ids if z in NORTH], [z for z in ids if z not in NORTH]
            for row, yy, side in ((back, y + 2, "n"), (front, y + deep - 7, "s")):
                if row:
                    sizes = [10 if z in lay["big"] else 8 for z in row]
                    gap = (w - sum(sizes)) / (len(row) + 1)
                    need(gap >= 0.7, row)
                    a = x + gap
                    for z, s in zip(row, sizes):
                        shops[z] = (int(round(a)), yy, side)
                        a += s + gap
            y0, y1 = y + (10 if back else 1), y + deep - (9 if front else 1)
            h = y1 - y0
            loose = sum(q not in FIXED for q in at)
            free = w - 2 - sum(FIXED.get(q, 0) for q in at)
            a = x + 1
            for q in at:
                d = FIXED.get(q) or free // max(1, loose)
                if q == "lifts":
                    lay["lifts"] = [(round(x + w * (j + 0.5) / 5), y + 4) for j in range(5)]
                elif q == "court":
                    need(h >= 17, q)
                    lay["court"] = (i, a + 11, (y0 + y1) // 2)
                elif q == "square":
                    need(h >= 14, q)
                    lay["square"] = (i, a + 1, (y0 + y1) // 2 - 7, 24, 14)
                elif q == "trade":
                    need(h >= 27, q)
                    spots.append((q, a, y0 + (h - 27) // 2, 29, 27))
                elif q.startswith("store_"):
                    sw, sd = STORES[q[6:]]
                    need(h >= sd and d >= sw, q)
                    lay["stores"][i][q[6:]] = (a + (d - sw) // 2, y0, sw, sd)
                else:
                    need(h >= 5 and d >= 5, q)
                    spots.append((q, a, y0, d, h))
                a += d
            x += w + 2
        y += deep + 2
    return wide, y - 2 + bottom


def station(body, seed, look, grown, quarters, kinds, names, stops, via, rooms, sights, big=BIG, **more):
    lay = dict(body=body, seed=seed, look=look, grown=grown, quarters=quarters, kinds=kinds, names=names, via=via, big=big, sights=[list(s) for s in sights],
               shops={}, stores={}, raised={}, spots={}, plots={}, areas=[], stops=[], open=[], neon=(0.1, 0.08))
    for i, (x, y, way, before, after, off) in enumerate(stops):
        w, h = _room(lay, i, way, *rooms[i])
        lay["areas"].append({180: (x - w // 2 + off, y + 3, w, h), 0: (x - w // 2 + off, y - 3 - h, w, h),
                             90: (x + 3, y - h // 2 + off, w, h), -90: (x - 3 - w, y - h // 2 + off, w, h)}[way])
        lay["stops"].append((x, y, way, -1, before, after))
    lay.update(more)
    return lay


LAYOUTS = {
    # The bank of the core worlds: strongrooms by the line, an arcade of the best shops
    "highbank": station(
        "concord", 41, "glass", "terraces", ["bank", "arcade", "bank"], ["port", "shops", "exchange"],
        [["Vault Dock", "The Vault Dock", "Your ship · shipworks"], ["Gilt Arcade", "The Gilt Arcade", "Clothes · armour · guns · food"], ["Counting Floor", "The Counting Floor", "Contracts · ore and cargo"]],
        [(215, 322, 180, 50, 50, 0), (215, 72, 0, 62, 62, 0), (392, 190, 90, 34, 34, 0)],
        [[(112, 274), (78, 196), (112, 118)], [(326, 104)], [(342, 282)]],
        [(96, [(9, [(0, "@lifts")]), (12, [(0, "outfit outfit2 paint systems gear ordnance")]), (24, [(30, "fleet modules @service"), (0, "yard @showfloor")])]),
         (104, [(11, [(0, "threads barber armour guns"), (0, "cafe noodles grill bar")]), (19, [(0, "@lounge @court @square")]), (10, [(0, "helmets bots decor pharmacy food2 rations")])]),
         (62, [(11, [(0, "contracts hidden")]), (29, [(33, "@trade"), (20, "@lounge")]), (17, [(0, "haulers law @green")])])],
        [(0, "vaults", 96, 200, 30, 34), (0, "garden", 100, 147, 18, 32), (1, "vaults", 274, 94, 30, 16), (2, "vaults", 324, 235, 34, 22), (2, "berths", 400, 226, 38, 26)],
        own="highbank"),
    # Where the core worlds go to do nothing: falls of light over still water
    "aurora": station(
        "concord", 43, "glass", "terraces", ["dusk", "arcade", "dusk"], ["port", "food", "exchange"],
        [["Veil Landing", "The Veil Landing", "Your ship · shipworks"], ["Lightfall Terrace", "The Lightfall Terrace", "Cafés · clinic"], ["Long Dusk", "The Long Dusk Rooms", "Contracts · clothes · guns · cargo"]],
        [(384, 226, 90, 42, 42, 0), (94, 190, -90, 36, 36, 0), (216, 70, 0, 66, 66, 0)],
        [[(352, 300), (262, 268), (180, 280), (118, 262)], [(112, 112)], [(322, 96), (376, 150)]],
        [(78, [(11, [(0, "outfit outfit2 paint systems gear ordnance")]), (9, [(0, "@lifts")]), (24, [(0, "@showfloor")]), (18, [(0, "fleet modules yard @service")])]),
         (56, [(11, [(0, "cafe noodles grill bar")]), (20, [(0, "@court @market")]), (20, [(0, "@green pharmacy food2 rations")])]),
         (110, [(11, [(0, "threads barber armour guns"), (0, "contracts hidden")]), (29, [(0, "@square @lounge"), (50, "@trade @green")]), (10, [(0, "helmets bots decor"), (0, "haulers law")])])],
        [(0, "lightfall", 217, 283, 44, 24), (0, "garden", 282, 238, 34, 26), (1, "lightfall", 124, 103, 30, 28), (2, "garden", 282, 41, 34, 24), (2, "lightfall", 326, 131, 28, 28)],
        own="aurora"),
    # They bring the ring's ice in by the shipload and cut it to size
    "glacier": station(
        "concord", 47, "ice", "snug", ["shelf", "shelf", "thaw"], ["port", "exchange", "shops"],
        [["Shelf Dock", "The Shelf Dock", "Your ship · shipworks"], ["Cold Exchange", "The Cold Exchange", "Contracts · ice and cargo"], ["The Thaw", "The Thaw", "Hot food · warm clothes · guns"]],
        [(108, 214, -90, 40, 40, 0), (250, 60, 0, 42, 42, 0), (300, 250, 180, 56, 56, 0)],
        [[(134, 122), (178, 100)], [(330, 88), (362, 140), (410, 178), (388, 232)], [(214, 274), (174, 296), (128, 286)]],
        [(76, [(9, [(0, "@lifts")]), (12, [(0, "outfit outfit2 paint systems gear ordnance")]), (18, [(0, "@showfloor")]), (18, [(0, "fleet modules yard @service")])]),
         (72, [(11, [(0, "contracts hidden haulers law")]), (29, [(33, "@trade"), (0, "@square")])]),
         (92, [(22, [(0, "cafe noodles @lounge"), (28, "@court"), (0, "grill bar @lounge")]),
               (24, [(0, "threads barber @green food2 rations"), (0, "armour guns @market helmets bots"), (26, "@lounge decor pharmacy")])])],
        [(0, "iceworks", 150, 120, 34, 24), (0, "garden", 159, 51, 30, 24), (1, "iceworks", 353, 83, 32, 28), (1, "dish", 414, 141, 24, 26), (1, "iceworks", 358, 168, 30, 24),
         (2, "garden", 195, 297, 30, 22), (2, "iceworks", 139, 254, 28, 28)],
        neon=(0, 0)),
    # A mine with a town in it: the line runs along the Cut
    "ember": station(
        "concord", 53, "rust", "claims", ["diggings", "canteens", "diggings"], ["port", "shops", "exchange"],
        [["Claim Dock", "The Claim Dock", "Your ship · shipworks"], ["Warm Seam", "The Warm Seam", "Canteens · clothes · guns"], ["The Cut", "The Cut", "Contracts · ore and cargo"]],
        [(214, 78, 0, 52, 52, 0), (396, 186, 90, 48, 48, 0), (168, 300, 180, 38, 38, 0)],
        [[(308, 100), (372, 108)], [(388, 280), (330, 304), (270, 262), (226, 284)], [(92, 268), (104, 196), (76, 150), (118, 98)]],
        [(92, [(12, [(0, "outfit outfit2 paint systems gear ordnance")]), (18, [(0, "@showfloor")]), (18, [(0, "@service fleet modules yard")]), (9, [(0, "@lifts")])]),
         (64, [(34, [(0, "cafe noodles grill bar @market food2 rations pharmacy")]), (20, [(0, "@court @green")]), (26, [(0, "threads barber armour guns @lounge helmets bots decor")])]),
         (80, [(29, [(33, "@trade"), (0, "contracts hidden haulers law @lounge")]), (18, [(0, "@square @lounge")])])],
        [(0, "thecut", 315, 109, 42, 34), (1, "breakers", 271, 294, 32, 26), (2, "thecut", 111, 216, 40, 36), (2, "breakers", 37, 149, 30, 28), (2, "drydock", 129, 101, 20, 36)],
        neon=(0, 0)),
    # The clans' smelters: plate and bar for every hull they build
    "anvil": station(
        "clans", 59, "rust", "forge", ["ironworks", "alehouse", "ironworks"], ["port", "shops", "exchange"],
        [["Slag Dock", "The Slag Dock", "Your ship · shipworks"], ["Works Lane", "The Works Lane", "Armour · guns · canteens"], ["Smelter Floor", "The Smelter Floor", "Contracts · ore and cargo"]],
        [(378, 68, 0, 54, 54, 0), (330, 236, 180, 70, 70, 0), (106, 232, -90, 28, 28, 0)],
        [[(454, 92), (450, 170), (438, 218)], [(214, 266), (160, 284), (124, 284)], [(140, 186), (210, 204), (282, 190), (286, 100)]],
        [(100, [(12, [(0, "outfit outfit2 paint systems gear ordnance")]), (18, [(34, "@service"), (0, "@showfloor")]), (9, [(0, "fleet modules yard")]), (9, [(0, "@lifts")])]),
         (130, [(36, [(36, "@store_armour"), (0, "guns threads barber cafe noodles grill bar @market @square helmets pharmacy food2 rations bots")])]),
         (66, [(11, [(0, "contracts hidden")]), (29, [(33, "@trade"), (0, "@court")]), (9, [(0, "haulers law")])])],
        [(0, "smelter", 432, 26, 40, 34), (0, "smelter", 456, 190, 28, 30), (1, "boilers", 207, 211, 38, 26), (2, "breakers", 164, 211, 34, 26), (2, "smelter", 294, 130, 40, 34), (2, "slip", 262, 50, 34, 28)],
        own="anvil", neon=(0, 0)),
    # Built on ground that never went out
    "cinder": station(
        "clans", 61, "rust", "forge", ["ashfield", "ashfield", "feasting"], ["port", "exchange", "food"],
        [["Ash Landing", "The Ash Landing", "Your ship · shipworks"], ["Fire Floor", "The Fire Floor", "Contracts · ore and cargo"], ["Feast Ground", "The Feast Ground", "One long table · armour · guns"]],
        [(230, 238, 180, 46, 46, 0), (322, 122, -90, 34, 34, 0), (404, 150, 90, 50, 50, 0)],
        [[(150, 258), (108, 228), (134, 192), (220, 196), (306, 190)], [(340, 56), (384, 52)], [(384, 236), (318, 222)]],
        [(84, [(9, [(0, "@lifts")]), (12, [(0, "outfit outfit2 paint systems gear ordnance")]), (27, [(0, "@showfloor fleet modules yard")])]),
         (62, [(11, [(0, "contracts hidden")]), (29, [(33, "@trade"), (20, "@yard")]), (18, [(0, "haulers law @lounge")])]),
         (76, [(12, [(0, "cafe noodles grill bar")]), (34, [(0, "@court @market")]), (24, [(0, "@square @green")]), (28, [(0, "threads barber armour guns @lounge helmets pharmacy food2 rations bots")])])],
        [(0, "burning", 65, 213, 34, 30), (0, "burning", 164, 204, 40, 24), (1, "boilers", 348, 60, 34, 26), (1, "tower", 295, 42, 24, 28), (2, "burning", 331, 150, 38, 32), (2, "reactor", 404, 225, 32, 28), (2, "breakers", 345, 243, 30, 26)],
        own="cinder", neon=(0, 0)),
    # Where the clans' hulls are laid down, some in layers
    "foundry": station(
        "clans", 67, "rust", "forge", ["keels", "rivets", "keels"], ["port", "shops", "exchange"],
        [["Slipways", "The Slipways", "Your ship · every ship shop"], ["Rivet Row", "Rivet Row", "Food · armour · guns"], ["Keel Office", "The Keel Office", "Contracts · ore and cargo"]],
        [(190, 226, 180, 66, 66, 0), (330, 62, 0, 46, 46, 0), (416, 204, 90, 34, 34, 0)],
        [[(84, 232), (74, 214), (110, 190), (200, 184), (270, 170), (268, 96)], [(444, 74), (452, 120), (420, 146)], [(396, 270), (330, 286), (284, 240)]],
        [(130, [(9, [(0, "@lifts")]), (33, [(0, "outfit outfit2 paint systems gear ordnance @showfloor fleet modules yard"), (30, "@service")])]),
         (88, [(11, [(0, "cafe noodles grill bar threads barber armour guns")]), (19, [(0, "@square @court @lounge")]), (10, [(0, "helmets pharmacy food2 rations bots")])]),
         (64, [(11, [(0, "contracts hidden"), (0, "@lounge")]), (29, [(33, "@trade"), (0, "@yard")]), (17, [(0, "haulers law")])])],
        [(0, "slip", 28, 214, 38, 28), (0, "slip", 210, 190, 44, 26), (1, "drydock", 279, 90, 20, 36), (1, "slip", 396, 77, 36, 30), (2, "breakers", 342, 246, 32, 26), (2, "printers", 279, 200, 36, 26), (2, "slip", 423, 242, 38, 30)],
        own="foundry", neon=(0, 0)),
    # Where the hives' resin is drawn off, pressed and sent out
    "keth": station(
        "swarm", 71, "hive", "broods", ["tapping", "broodward", "tapping"], ["port", "food", "exchange"],
        [["Shell Dock", "The Shell Dock", "Your ship · shell fitters"], ["Loom Gallery", "The Loom Gallery", "Food · armour · guns"], ["Resin Floor", "The Resin Floor", "Contracts · ore and cargo"]],
        [(394, 190, 90, 44, 44, 0), (276, 300, 180, 52, 52, 0), (238, 140, 0, 36, 36, 0)],
        [[(390, 286)], [(204, 292), (158, 262), (150, 206), (168, 150)], [(318, 122), (380, 132)]],
        [(64, [(11, [(0, "outfit outfit2 systems gear ordnance")]), (9, [(0, "@lifts")]), (22, [(0, "@showfloor")]), (18, [(0, "fleet modules yard @service")])]),
         (96, [(12, [(0, "cafe noodles grill bar armour guns")]), (20, [(0, "@market @court"), (34, "@green")]), (10, [(0, "helmets pharmacy food2 rations bots")])]),
         (66, [(11, [(0, "contracts hidden"), (0, "@lounge")]), (29, [(33, "@trade"), (26, "@lounge haulers law")])])],
        [(0, "resin", 356, 244, 32, 28), (1, "resin", 226, 265, 34, 26), (1, "vats", 116, 206, 28, 26), (1, "resin", 160, 196, 34, 28), (2, "cradle", 299, 137, 24, 34), (2, "resin", 332, 85, 34, 28), (2, "vats", 397, 118, 30, 22)],
        big=SWARM, own="keth", neon=(0, 0)),
    # They grow glass here, and nobody raises their voice
    "silith": station(
        "swarm", 73, "hive", "broods", ["glasswalk", "horns", "glasswalk"], ["port", "shops", "exchange"],
        [["Glass Landing", "The Glass Landing", "Your ship · shell fitters"], ["Horn Terraces", "The Horn Terraces", "Food · armour · guns"], ["Quiet Floor", "The Quiet Floor", "Contracts · ore and cargo"]],
        [(318, 298, 180, 44, 44, 0), (140, 62, 0, 50, 50, 0), (330, 146, 0, 38, 38, 0)],
        [[(226, 308), (152, 268), (136, 206), (40, 176), (22, 128), (46, 84)], [(214, 96), (262, 144)], [(412, 166), (424, 226), (396, 290)]],
        [(84, [(9, [(0, "@lifts")]), (12, [(0, "outfit outfit2 systems gear ordnance")]), (22, [(0, "@showfloor"), (32, "@service")]) , (9, [(0, "fleet modules yard")])]),
         (84, [(10, [(0, "cafe noodles grill bar armour guns")]), (8, [(0, "@promenade")]), (10, [(0, "helmets pharmacy food2 rations bots")])]),
         (68, [(11, [(0, "contracts hidden"), (0, "@green")]), (29, [(33, "@trade"), (26, "@court")]), (9, [(0, "haulers law")])])],
        [(0, "glassbeds", 222, 264, 40, 28), (0, "glassbeds", 150, 180, 34, 34), (1, "glassbeds", 242, 103, 34, 18), (2, "glassbeds", 386, 190, 30, 34), (2, "cradle", 430, 240, 24, 34), (2, "glassbeds", 354, 260, 32, 26)],
        big=SWARM, own="silith", neon=(0, 0)),
    # Whoever comes to the Vharr comes through here, and is looked at
    "vharr_gate": station(
        "swarm", 79, "hive", "broods", ["customs", "sapclaw", "customs"], ["port", "food", "exchange"],
        [["Customs Maw", "The Customs Maw", "Your ship · where outsiders land"], ["Sap Claw", "The Sap Claw", "Food and drink"], ["Weighing Floor", "The Weighing Floor", "Contracts · cargo · armour · guns"]],
        [(388, 224, 90, 44, 44, 0), (154, 366, 180, 28, 28, 0), (246, 152, 0, 54, 54, 0)],
        [[(380, 306), (320, 332), (238, 334)], [(98, 338), (100, 296), (146, 256), (150, 204), (180, 162)], [(346, 150)]],
        [(70, [(9, [(0, "@lifts")]), (12, [(0, "outfit outfit2 systems gear ordnance")]), (20, [(0, "@showfloor")]), (18, [(0, "@service fleet modules yard")])]),
         (58, [(20, [(0, "cafe noodles grill bar @market")])]),
         (96, [(11, [(0, "contracts hidden haulers law"), (24, "armour guns")]), (29, [(33, "@trade"), (0, "@court @lounge")]), (10, [(0, "helmets pharmacy food2 rations bots")])])],
        [(0, "scanner", 346, 200, 34, 30), (0, "scanner", 337, 336, 34, 20), (0, "vats", 262, 298, 28, 26), (1, "vats", 158, 216, 28, 26), (1, "scanner", 187, 167, 36, 26), (2, "hatchery", 342, 116, 34, 24), (2, "cradle", 329, 158, 24, 34), (2, "scanner", 393, 147, 30, 26)],
        big=SWARM, own="vharr_gate", neon=(0, 0)),
    # A mining town that stayed: the shaft in the middle of it
    "haven": station(
        "colony", 83, "sand", "wards", ["pithead", "hamlet", "marketside"], ["port", "exchange", "shops"],
        [["Pithead Dock", "The Pithead Dock", "Your ship · shipworks"], ["Shaft Floor", "The Shaft Floor", "Contracts · ore and cargo"], ["Haven Square", "Haven Square", "Every shop front in town"]],
        [(272, 214, 90, 42, 42, 0), (134, 300, 180, 52, 54, 0), (90, 76, 0, 56, 56, 0)],
        [[(262, 286), (226, 306)], [(58, 282), (52, 244), (70, 190), (34, 146), (20, 104)], [(166, 104), (178, 150), (236, 152)]],
        [(76, [(9, [(0, "@lifts")]), (11, [(0, "outfit outfit2 paint systems gear ordnance")]), (20, [(0, "@showfloor")]), (18, [(0, "fleet modules yard @service")])]),
         (92, [(29, [(33, "@trade"), (0, "contracts hidden haulers law @lounge")]), (12, [(0, "@green"), (0, "@market")])]),
         (104, [(11, [(0, "cafe noodles grill bar threads barber armour guns")]), (20, [(0, "@market @games @square @court @green")]), (10, [(0, "helmets bots decor pharmacy food2 rations")])])],
        [(0, "shaft", 205, 257, 40, 32), (1, "shaft", 78, 203, 36, 34), (1, "garden", 97, 261, 26, 30), (2, "garden", 17, 163, 24, 26), (2, "breakers", 196, 162, 32, 28), (2, "garden", 134, 116, 26, 24)],
        own="haven", between="hamlet", neon=(0, 0)),
    # What the Order looks after, and lodgings for those who come to look
    "eidolon": station(
        "colony", 89, "neon", "wards", ["vigils", "lodgings", "vigils"], ["port", "shops", "exchange"],
        [["Fold Landing", "The Fold Landing", "Your ship · shipworks"], ["Lodging Hall", "The Lodging Hall", "Food · armour · guns"], ["Order's House", "The Order's House", "Contracts · relics and cargo"]],
        [(84, 190, -90, 40, 40, 0), (124, 70, 0, 40, 40, 0), (264, 204, 90, 36, 36, 0)],
        [[(66, 108)], [(172, 96), (146, 138), (138, 194), (176, 236), (210, 196), (236, 152)], [(252, 284), (196, 316), (112, 302)]],
        [(76, [(9, [(0, "@lifts")]), (12, [(0, "outfit outfit2 systems gear ordnance")]), (18, [(0, "@showfloor")]), (18, [(0, "fleet modules yard @service")])]),
         (92, [(11, [(0, "cafe noodles bar armour guns")]), (18, [(0, "@square @lounge @green")]), (10, [(0, "pharmacy rations")])]),
         (66, [(11, [(0, "contracts hidden"), (0, "@lounge")]), (29, [(33, "@trade"), (0, "@court")]), (17, [(0, "haulers law @green")])])],
        [(1, "fold", 152, 170, 30, 40), (1, "fold", 197, 130, 26, 28), (2, "fold", 149, 277, 40, 30), (2, "garden", 69, 301, 30, 28), (2, "dish", 218, 316, 26, 26), (2, "garden", 270, 260, 28, 26)],
        own="eidolon", between="lodgings", neon=(0, 0)),
    # Four lanes meet here, and nobody is from here
    "crossroads": station(
        "colony_b", 97, "neon", "wards", ["caravans", "crossing", "lanebazaar"], ["port", "exchange", "shops"],
        [["Four Lanes Dock", "The Four Lanes Dock", "Your ship · shipworks"], ["Halfway Floor", "The Halfway Floor", "Contracts · ore and cargo"], ["Long Market", "The Long Market", "Food · clothes · armour · guns"]],
        [(188, 388, 180, 46, 46, 0), (82, 230, -90, 36, 36, 0), (204, 112, 90, 64, 64, 0)],
        [[(104, 356), (76, 300)], [(112, 140), (138, 72), (174, 34), (198, 34)], [(206, 220), (150, 262), (150, 306), (214, 334), (250, 370)]],
        [(76, [(9, [(0, "@lifts")]), (12, [(0, "outfit outfit2 paint systems gear ordnance")]), (16, [(0, "@showfloor")]), (18, [(0, "fleet modules yard @service")])]),
         (64, [(11, [(0, "contracts hidden"), (0, "@lounge")]), (29, [(33, "@trade"), (20, "@yard")]), (17, [(0, "haulers law @lounge")])]),
         (78, [(28, [(0, "cafe noodles grill bar @market food2 rations pharmacy")]), (19, [(0, "@court @square @quarter @green")]), (28, [(0, "threads barber armour guns @lounge helmets bots decor")])])],
        [(1, "lanes", 110, 161, 34, 30), (1, "berths", 86, 90, 28, 30), (2, "lanes", 214, 224, 40, 28), (2, "tower", 166, 285, 24, 26), (2, "garden", 239, 318, 28, 24), (2, "garden", 106, 271, 30, 26)],
        own="crossroads", between="crossing"),
    # One way through, and somebody at it who has all day
    "narrows": station(
        "colony_b", 101, "rust", "wards", ["queues", "tollside", "queues"], ["port", "shops", "exchange"],
        [["Toll Dock", "The Toll Dock", "Your ship · shipworks"], ["Queue Street", "Queue Street", "Food · armour · guns"], ["Customs Hall", "The Customs Hall", "Contracts · held cargo"]],
        [(206, 72, 0, 44, 44, 0), (214, 250, 90, 56, 56, 0), (150, 398, 180, 34, 34, 0)],
        [[(268, 100), (262, 160), (222, 176)], [(218, 340), (206, 386)], [(82, 346), (64, 262), (66, 180), (104, 110), (140, 80)]],
        [(80, [(12, [(0, "outfit outfit2 systems gear ordnance")]), (9, [(0, "fleet modules yard")]), (20, [(0, "@showfloor"), (20, "@service")]), (9, [(0, "@lifts")])]),
         (72, [(11, [(0, "cafe noodles bar")]), (20, [(0, "@market @court")]), (11, [(0, "armour guns"), (0, "@lounge")]), (18, [(0, "@square @green")]), (10, [(0, "pharmacy rations")])]),
         (80, [(29, [(33, "@trade"), (0, "contracts hidden haulers law @lounge")])])],
        [(0, "tolls", 234, 122, 24, 26), (1, "tolls", 179, 323, 28, 34), (2, "cargo", 28, 250, 28, 44), (2, "cargo", 81, 297, 34, 28), (2, "tolls", 71, 198, 28, 34), (2, "cargo", 90, 139, 24, 36), (2, "tolls", 121, 100, 26, 24)],
        own="narrows", between="tollside", neon=(0, 0)),
}
