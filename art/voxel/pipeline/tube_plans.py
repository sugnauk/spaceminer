"""The great stations with a tube: five separate areas (a medium one: three) inside the same outline as
its body seen from space (station_bodies.py), joined by a ring line instead of
streets. The scale is stretched (K) so the ride between two areas means
something; the ground between them is housing, machinery and sights you pass.

    python3 art/voxel/pipeline/tube_plans.py [names...] [--png DIR]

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
    yards, street, road, walks: only where the layout says "grown" (which of GROWTH)
    quarters what the ground round each stop is: one of QUARTERS; between them BETWEEN (tube_courts.gd, tube_hold.gd, tube_burrows.gd ...)
    yards  small places people use between the houses: [kind, x, y, w, h] (tube_yards.gd, tube_courts.gd)
    street what stands along the way: [x, y, 0 a lamp, 1 a tub, 2 a tree, 3 a planter or 4 a bench]
    road   its paving, two tiles deep: [x, y, tiles long]
    walks  where somebody strolls: [from x, to x, y]
    kinds  what each area is (tube_deck.gd KINDS); "port" is a hangar stop with the
           ship shops in it, for a station of three stops
    names  what they are called here: [on the map, on the wall, what is there]
    court  the middle of the round the station's landmark stands in (deck_courts.gd)
    squares, tower  as in station_plans.py: where a festival or a cup is held
    (a layout's "between" names its own streets far from any stop, where BETWEEN has one for all)
    own    a station that dresses the streets it shares with another its own way (tube_terraces.gd)
    foot   a small station (tube_small.py): no line and no stops, you walk
    ways   its streets: [tiles wide, [[x, y], ...]]
    look, seed  the houses beside the line (houses.gd)
    rows   one string per tile row: " " space or hull nobody comes near, "h" that
           hull where the map needs its outline, ":" streets or roofs, "r" the track bed,
           "B" a block, "S" a sight, "+" a street you walk (tube_small.py); inside the areas "=" paving, "P" a platform's
           edge (no wall), "a".."e" the raised floor of area 0 to 4
"""
import json
import math
import os
import random
import re
import sys
from concurrent.futures import ProcessPoolExecutor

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
# plain housing, packed close (the stations without "grown")
HOUSES = [(5, 13, 13), (4, 11, 12), (4, 8, 12), (3, 9, 10), (3, 6, 9), (2, 7, 7), (2, 4, 6), (1, 5, 5), (1, 3, 4)]
# homes grown along streets that run roughly east and west, PITCH tiles apart: what may stand there
# (kind, tiles deep with what it hides, narrowest, widest, how often). A tall one needs the street behind it kept clear
PITCH = 9
HOMES = [(1, 4, 3, 6, 2), (2, 5, 3, 7, 3), (2, 6, 4, 6, 1), (3, 7, 4, 6, 2), (4, 8, 3, 4, 1), (-2, 6, 5, 5, 11), (-1, 9, 5, 5, 4)]
YARDS = {"cafe": 7, "washing": 5, "garden": 6, "stall": 6, "green": 6, "work": 6}      # small open places between them, and how wide
YARD = 5                       # tiles deep
MARKET = 26                    # how far from a stop's area its own streets go, tiles
# "grown" says which of these: Kepler's streets, or the courts of a trading port, where wide open places
# (each for its own part of the station, QUARTERS) take the room of every third house
GROWTH = {
    "streets": {"pitch": PITCH, "homes": HOMES, "yards": YARDS, "yard": YARD, "every": 3, "chance": 0.5},
    "courts": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (-4,), "green": 0.95, "clear": 3,
               "homes": [(1, 4, 3, 5, 1), (2, 5, 3, 6, 3), (2, 6, 4, 6, 3), (3, 7, 3, 6, 4), (-2, 6, 5, 5, 12)],
               "yards": {"spice": 9, "silk": 8, "rugs": 8, "dyers": 9, "tea": 9, "scales": 9, "bales": 9, "crates": 9, "pool": 9, "orchard": 9, "vines": 8},
               # homes for the ground the rows leave, deepest first (kind, wide, deep)
               "infill": [(3, 5, 7), (3, 4, 7), (-2, 5, 6), (-2, 5, 6), (2, 6, 6), (2, 4, 6), (2, 4, 5), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
               # small ones for the corners left over: how wide, how deep
               "corners": {"stall": (6, 5), "cart": (5, 3), "stack": (6, 3), "grove": (6, 3)}},
    # the barracks, smithies and mess yards of a clan station
    "hold": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (), "green": 0.95, "clear": 3,
             "homes": [(1, 4, 3, 6, 1), (2, 5, 3, 6, 3), (2, 6, 4, 7, 3), (3, 7, 3, 7, 4), (-2, 6, 5, 5, 11), (-1, 9, 5, 5, 3)],
             "yards": {"feast": 9, "smithy": 9, "shells": 8, "scrap": 9, "colours": 8, "beds": 9, "pines": 9, "spring": 9},
             "infill": [(3, 5, 7), (3, 4, 7), (-2, 5, 6), (2, 6, 6), (2, 4, 6), (2, 4, 5), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
             "corners": {"trader": (6, 4), "roast": (5, 3), "coal": (6, 3), "grove": (6, 3)}},
    # the burrows of a hive: cells in heaps, and what its broods tend between them
    "burrows": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (), "green": 0.95, "clear": 3,
                "homes": [(1, 4, 3, 5, 2), (2, 5, 3, 6, 3), (2, 6, 4, 6, 2), (3, 7, 3, 5, 2), (-2, 6, 5, 5, 12), (-1, 9, 5, 5, 4)],
                "yards": {"brood": 9, "swap": 9, "sap": 8, "husks": 8, "caps": 9, "fronds": 8, "seep": 9},
                "infill": [(3, 4, 7), (-2, 5, 6), (2, 5, 6), (2, 4, 6), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
                "corners": {"feeder": (5, 3), "eggs": (6, 3), "sprout": (6, 3)}},
    # the bankers' and the idlers' streets of a rich Concord station (Highbank, Aurora)
    "terraces": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (-4,), "green": 0.95, "clear": 3,
                 "homes": [(1, 4, 3, 6, 1), (2, 5, 3, 6, 3), (2, 6, 4, 7, 3), (3, 7, 3, 6, 4), (-2, 6, 5, 5, 12)],
                 "yards": {"tables": 9, "books": 8, "tailor": 8, "music": 9, "chess": 8, "fountain": 9, "topiary": 9, "roses": 8, "mirror": 9},
                 "infill": [(3, 5, 7), (3, 4, 7), (-2, 5, 6), (2, 6, 6), (2, 4, 6), (2, 4, 5), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
                 "corners": {"florist": (6, 4), "kiosk": (5, 3), "bower": (6, 3)}},
    # an ice cutter's town, kept warm (Glacier)
    "snug": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (), "green": 0.95, "clear": 3,
             "homes": [(1, 4, 3, 6, 2), (2, 5, 3, 7, 3), (2, 6, 4, 7, 3), (3, 7, 3, 6, 3), (-2, 6, 5, 5, 10), (-1, 9, 5, 5, 2)],
             "yards": {"broth": 9, "wool": 8, "fish": 8, "cuts": 9, "steam": 9, "firs": 9, "hothouse": 9, "beds": 9},
             "infill": [(3, 5, 7), (3, 4, 7), (-2, 5, 6), (2, 6, 6), (2, 4, 6), (2, 4, 5), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
             "corners": {"trader": (6, 4), "roast": (5, 3), "blocks": (6, 3), "grove": (6, 3)}},
    # the claims round a mine (Ember)
    "claims": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (), "green": 0.95, "clear": 3,
               "homes": [(1, 4, 3, 6, 2), (2, 5, 3, 6, 3), (2, 6, 4, 7, 3), (3, 7, 3, 7, 3), (-2, 6, 5, 5, 11), (-1, 9, 5, 5, 3)],
               "yards": {"canteen": 9, "smithy": 9, "orecart": 9, "assay": 8, "outfitter": 8, "beds": 9, "cacti": 9, "spring": 9},
               "infill": [(3, 5, 7), (3, 4, 7), (-2, 5, 6), (2, 6, 6), (2, 4, 6), (2, 4, 5), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
               "corners": {"roast": (5, 3), "heap": (6, 3), "grove": (6, 3)}},
    # the independents' towns (Haven, Eidolon, Crossroads, Narrows)
    "wards": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (), "green": 0.95, "clear": 3,
              "homes": [(1, 4, 3, 6, 2), (2, 5, 3, 6, 3), (2, 6, 4, 7, 3), (3, 7, 3, 6, 3), (-2, 6, 5, 5, 12), (-1, 9, 5, 5, 3)],
              "yards": {"spice": 9, "silk": 8, "rugs": 8, "tea": 9, "scales": 9, "bales": 9, "crates": 9, "play": 9, "vigil": 9, "archive": 9, "camp": 9, "waiting": 9, "pool": 9, "orchard": 9, "vines": 8, "allot": 9},
              "infill": [(3, 5, 7), (3, 4, 7), (-2, 5, 6), (2, 6, 6), (2, 4, 6), (2, 4, 5), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
              "corners": {"cart": (5, 3), "stack": (6, 3), "grove": (6, 3)}},
    # the Vharr's working stations (Keth, Silith, Vharr Gate)
    "broods": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (), "green": 0.95, "clear": 3,
               "homes": [(1, 4, 3, 5, 2), (2, 5, 3, 6, 3), (2, 6, 4, 6, 2), (3, 7, 3, 5, 2), (-2, 6, 5, 5, 12), (-1, 9, 5, 5, 4)],
               "yards": {"brood": 9, "swap": 9, "sap": 8, "husks": 8, "taps": 9, "shards": 9, "inspect": 9, "caps": 9, "fronds": 8, "seep": 9},
               "infill": [(3, 4, 7), (-2, 5, 6), (2, 5, 6), (2, 4, 6), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
               "corners": {"feeder": (5, 3), "eggs": (6, 3), "sprout": (6, 3)}},
    # the clans' working stations (Anvil, Cinder, Foundry)
    "forge": {"pitch": 9, "yard": 7, "every": 1, "chance": 0.8, "neon": (), "green": 0.95, "clear": 3,
              "homes": [(1, 4, 3, 6, 2), (2, 5, 3, 6, 3), (2, 6, 4, 7, 3), (3, 7, 3, 7, 4), (-2, 6, 5, 5, 11), (-1, 9, 5, 5, 3)],
              "yards": {"feast": 9, "smithy": 9, "plates": 9, "boiler": 8, "hearth": 9, "frames": 9, "shells": 8, "colours": 8, "beds": 9, "pines": 9, "spring": 9},
              "infill": [(3, 5, 7), (3, 4, 7), (-2, 5, 6), (2, 6, 6), (2, 4, 6), (2, 4, 5), (2, 3, 5), (1, 4, 4), (1, 3, 4)],
              "corners": {"trader": (6, 4), "roast": (5, 3), "coal": (6, 3), "grove": (6, 3)}},
}
BETWEEN = {"courts": "court", "hold": "barracks", "burrows": "burrow", "terraces": "mews", "snug": "cabins", "claims": "claims", "forge": "lanes", "broods": "warren"}      # what the ground far from any stop is
# Which places each part of a station has, and how much of what is built there they may take, gardens and trade
# (the rest is homes; the corners get what the rows leave of it): Angus's 60 % homes, 20 % market, 20 % garden
GARDENS = ("pool", "orchard", "vines", "grove", "beds", "pines", "spring", "caps", "fronds", "seep", "sprout",
           "fountain", "topiary", "roses", "mirror", "bower", "steam", "firs", "hothouse", "cacti", "allot")
QUARTERS = {"wharf": (("scales", "bales", "crates", "stack", "stall") + GARDENS, 0.18, 0.21),
            "bazaar": (("spice", "silk", "rugs", "tea", "stall", "cart") + GARDENS, 0.18, 0.22),
            "court": (("dyers", "tea", "rugs", "cart") + GARDENS, 0.22, 0.18),
            "yards": (("smithy", "scrap", "coal", "trader") + GARDENS, 0.17, 0.20),
            "mess": (("feast", "shells", "trader", "roast") + GARDENS, 0.17, 0.20),
            "barracks": (("feast", "smithy", "colours", "trader", "roast", "coal") + GARDENS, 0.20, 0.18),
            "nursery": (("brood", "sap", "eggs", "feeder") + GARDENS, 0.18, 0.20),
            "trade": (("swap", "husks", "feeder") + GARDENS, 0.18, 0.20),
            "burrow": (("brood", "husks", "sap", "eggs") + GARDENS, 0.22, 0.18),
            "bank": (("chess", "books", "kiosk", "florist") + GARDENS, 0.20, 0.18),
            "arcade": (("tables", "tailor", "books", "florist", "kiosk") + GARDENS, 0.17, 0.21),
            "dusk": (("tables", "music", "chess", "kiosk") + GARDENS, 0.20, 0.19),
            "mews": (("tables", "music", "tailor", "books", "florist") + GARDENS, 0.22, 0.17),
            "shelf": (("cuts", "blocks", "fish", "trader") + GARDENS, 0.17, 0.20),
            "thaw": (("broth", "wool", "fish", "trader", "roast") + GARDENS, 0.18, 0.21),
            "cabins": (("wool", "broth", "cuts", "roast", "blocks") + GARDENS, 0.21, 0.18),
            "diggings": (("orecart", "smithy", "assay", "heap") + GARDENS, 0.17, 0.20),
            "canteens": (("canteen", "outfitter", "assay", "roast") + GARDENS, 0.17, 0.21),
            "claims": (("canteen", "smithy", "outfitter", "orecart", "roast", "heap") + GARDENS, 0.20, 0.18),
            "ironworks": (("plates", "smithy", "boiler", "coal") + GARDENS, 0.17, 0.20),
            "alehouse": (("feast", "trader", "roast") + GARDENS, 0.17, 0.21),
            "ashfield": (("hearth", "boiler", "coal") + GARDENS, 0.18, 0.20),
            "feasting": (("feast", "hearth", "colours", "roast") + GARDENS, 0.18, 0.21),
            "keels": (("frames", "shells", "smithy", "coal") + GARDENS, 0.17, 0.20),
            "rivets": (("feast", "frames", "trader", "roast") + GARDENS, 0.17, 0.21),
            "lanes": (("hearth", "boiler", "feast", "trader", "roast") + GARDENS, 0.21, 0.18),
            "tapping": (("taps", "husks", "sap", "feeder") + GARDENS, 0.18, 0.20),
            "broodward": (("brood", "sap", "eggs", "feeder") + GARDENS, 0.18, 0.20),
            "glasswalk": (("shards", "swap", "feeder") + GARDENS, 0.18, 0.20),
            "horns": (("swap", "shards", "husks", "feeder") + GARDENS, 0.18, 0.20),
            "customs": (("inspect", "swap", "feeder") + GARDENS, 0.18, 0.20),
            "sapclaw": (("sap", "swap", "eggs", "feeder") + GARDENS, 0.18, 0.20),
            "warren": (("brood", "husks", "sap", "eggs") + GARDENS, 0.22, 0.18),
            "pithead": (("crates", "stack", "play") + GARDENS, 0.20, 0.17),
            "hamlet": (("play", "tea", "cart") + GARDENS, 0.21, 0.17),
            "marketside": (("silk", "tea", "cart", "play") + GARDENS, 0.18, 0.21),
            "vigils": (("vigil", "archive") + GARDENS, 0.20, 0.19),
            "lodgings": (("tea", "archive", "vigil", "cart") + GARDENS, 0.20, 0.18),
            "caravans": (("camp", "crates", "bales", "stack") + GARDENS, 0.17, 0.21),
            "crossing": (("camp", "tea", "rugs", "cart") + GARDENS, 0.20, 0.18),
            "lanebazaar": (("spice", "silk", "rugs", "tea", "cart") + GARDENS, 0.18, 0.21),
            "queues": (("waiting", "crates", "scales", "stack") + GARDENS, 0.17, 0.20),
            "tollside": (("waiting", "tea", "cart") + GARDENS, 0.21, 0.18)}
APART = (13, 13)              # tiles from one garden to the next, or one market
ROWS = 1.1                    # of that share, what the rows along the streets may take: a little over, as not every place fits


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
        "body": "free_port", "seed": 11, "look": "sand", "grown": "courts", "neon": (0.2, 0.12), "quarters": ["wharf", "bazaar", "bazaar", "bazaar", "wharf"], "big": ["modules", "haulers", "law", "pharmacy", "grill"],
        "names": [["Hangar", "Arrivals quay", "Your ship · every dock"], ["Open Exchange", "The Open Exchange", "Contracts · ore and cargo"], ["Silk Row", "Silk Row", "Clothes · armour · guns · supplies"],
                  ["Lantern Market", "The Lantern Market", "Food and drink"], ["Chandlers' Quay", "Chandlers' Quay", "Ships · fitters · auctions"]],
        "stops": [(207, 337, 180, -1, 48, 46), (82, 92, -90, -1, 34, 34), (245, 103, 0, -1, 76, 76), (400, 145, 0, -1, 44, 44), (397, 246, 90, -1, 34, 36)],
        "via": [[(153, 306), (98, 225)], [(98, 42), (140, 72)], [(326, 106), (342, 128)], [(468, 164), (458, 196), (412, 206)], [(388, 318), (330, 352), (286, 346)]],
        "areas": [(169, 340, 76, 32), (21, 66, 58, 52), (181, 62, 128, 38), (366, 104, 68, 38), (400, 215, 73, 62)],
        "open": [],
        "sights": [
            [0, "drydock", 140, 216, 20, 36], [0, "garden", 100, 150, 18, 32],
            [1, "berths", 100, 18, 40, 20],
            [2, "slip", 320, 56, 38, 24], [2, "slip", 292, 114, 32, 20],
            [3, "dish", 430, 160, 20, 26],
            [4, "reactor", 340, 296, 30, 26], [4, "tower", 262, 300, 20, 26], [4, "dish", 300, 304, 24, 26],
        ],
        "shops": {
            1: {"contracts": (3, 3, "n"), "hidden": (14, 3, "n"), "haulers": (25, 3, "n"), "law": (38, 3, "n")},
            2: {"threads": (36, 3, "n"), "barber": (47, 3, "n"),
                "helmets": (34, 23, "s"), "bots": (44, 23, "s"), "decor": (54, 23, "s"), "pharmacy": (64, 23, "s"), "food2": (76, 23, "s"), "rations": (86, 23, "s")},
            3: {"cafe": (4, 3, "n"), "noodles": (20, 3, "n"), "grill": (36, 3, "n"), "bar": (54, 3, "n")},
            4: {"outfit": (6, 3, "n"), "outfit2": (17, 3, "n"), "paint": (28, 3, "n"), "systems": (43, 3, "n"), "gear": (54, 3, "n"), "ordnance": (64, 3, "n"),
                "fleet": (22, 54, "s"), "modules": (40, 54, "s"), "yard": (58, 54, "s")},
        },
        "stores": {2: {"guns": (2, 16, 28, 17), "armour": (95, 16, 32, 19)}},
        "raised": {0: [(3, 9, 70, 9), (3, 19, 33, 11), (40, 19, 33, 11)], 1: [(1, 1, 50, 10), (1, 12, 31, 27), (1, 40, 50, 11)],
                   2: [(1, 1, 126, 11), (1, 15, 31, 21), (33, 19, 62, 10), (95, 15, 32, 21)], 3: [(1, 1, 66, 10), (1, 12, 66, 19)], 4: [(4, 1, 68, 11), (8, 15, 64, 33), (18, 51, 54, 10)]},
        "spots": {0: [("lounge", 3, 20, 32, 9), ("service", 40, 20, 32, 9)], 1: [("trade", 2, 12, 29, 27), ("market", 2, 40, 48, 10)],
                  2: [("lounge", 2, 2, 32, 9), ("green", 58, 1, 34, 11), ("lounge", 94, 2, 32, 9), ("promenade", 34, 12, 60, 7)], 3: [("market", 2, 12, 36, 18)], 4: [("showfloor", 10, 16, 60, 31), ("house", 36, 1, 7, 4)]},
        "plots": {},
        "court": (1, 42, 26), "square": (3, 41, 14, 24, 14),
        "lifts": [(12, 13), (25, 13), (38, 13), (51, 13), (64, 13)],
    },
    # where careers start: three stops, homes in between
    "kepler": {
        "body": "colony", "seed": 5, "grown": "streets", "neon": (0.04, 0.14), "kinds": ["port", "shops", "exchange"], "big": ["systems", "modules", "armour", "pharmacy", "law"],
        "names": [["Ring Docks", "The Ring Docks", "Your ship · shipworks"], ["Town Market", "Town Market", "Food · clothes · armour · guns"], ["Pilots' Hall", "The Pilots' Hall", "Contracts · ore and cargo"]],
        "stops": [(200, 292, 180, -1, 54, 54), (90, 115, 0, -1, 62, 64), (267, 203, 90, -1, 28, 28)],
        "via": [[(96, 266), (50, 212), (22, 150)], [(184, 140), (236, 152)], [(264, 268)]],
        "areas": [(162, 295, 76, 58), (43, 66, 94, 46), (270, 183, 58, 40)],
        "open": [],
        "sights": [
            [0, "garden", 62, 152, 24, 32], [0, "tower", 104, 214, 20, 26], [0, "dish", 34, 246, 24, 26],
            [1, "berths", 196, 92, 44, 26], [1, "drydock", 196, 164, 36, 20],
            [2, "breakers", 222, 226, 30, 26],
        ],
        "shops": {
            0: {"outfit": (5, 23, "n"), "outfit2": (16, 23, "n"), "paint": (27, 23, "n"), "systems": (38, 23, "n"), "gear": (51, 23, "n"), "ordnance": (62, 23, "n"),
                "fleet": (5, 50, "s"), "modules": (16, 50, "s"), "yard": (30, 50, "s")},
            1: {"cafe": (4, 3, "n"), "noodles": (15, 3, "n"), "grill": (26, 3, "n"), "bar": (37, 3, "n"), "threads": (49, 3, "n"), "barber": (60, 3, "n"), "armour": (71, 3, "n"), "guns": (84, 3, "n"),
                "food2": (5, 33, "s"), "rations": (19, 33, "s"), "pharmacy": (33, 33, "s"), "helmets": (50, 33, "s"), "bots": (65, 33, "s"), "decor": (80, 33, "s")},
            2: {"contracts": (6, 3, "n"), "hidden": (19, 3, "n"), "haulers": (32, 3, "n"), "law": (45, 3, "n")},
        },
        "stores": {},
        "raised": {0: [(3, 9, 70, 9), (3, 21, 70, 25), (3, 47, 70, 10)], 1: [(1, 1, 92, 11), (1, 13, 92, 17), (3, 31, 88, 9)], 2: [(5, 1, 52, 10), (5, 12, 31, 27)]},
        "spots": {0: [("showfloor", 4, 32, 68, 14), ("service", 41, 48, 32, 9)], 1: [("market", 30, 13, 60, 17)], 2: [("trade", 6, 12, 29, 27)]},
        "plots": {},
        "court": (2, 46, 25), "square": (1, 3, 14, 24, 14),
        "lifts": [(12, 13), (25, 13), (38, 13), (51, 13), (64, 13)],
    },
    # the fortress capital: a dead warship, from its bow to the yard welded on its flank
    "clan_hold": {"body": "clans", "seed": 23, "look": "rust", "grown": "hold", "neon": (0.0, 0.0), "quarters": ["yards", "mess", "mess", "mess", "yards"], "kinds": ["hangar", "exchange", "shops", "food", "sales"],
        "big": ["armour", "guns", "pharmacy", "helmets", "law", "grill", "modules"],
        "names": [["Muster Deck", "The Muster Deck", "Your ship · every dock"], ["War Table", "The War Table", "Contracts · ore and cargo"], ["Iron Row", "Iron Row", "Armour · guns · supplies"], ["Long Table", "The Long Table", "Food and drink"], ["Prize Yard", "The Prize Yard", "Ships · fitters · paint"]],
        "stops": [(318, 258, 180, -1, 60, 58), (97, 232, -90, -1, 28, 26), (315, 118, -90, -1, 54, 42), (380, 57, 0, -1, 30, 46), (408, 152, 90, -1, 34, 32)],
        "via": [[(222, 246), (170, 262), (122, 272)], [(122, 190), (180, 190), (240, 190), (296, 186)], [], [(440, 72), (424, 100)], [(424, 208), (446, 232), (420, 262)]],
        "areas": [(264, 261, 108, 40), (34, 206, 60, 52), (256, 64, 56, 108), (346, 12, 82, 42), (411, 120, 72, 62)],
        "open": [],
        "sights": [[0, "drydock", 236, 265, 20, 36], [0, "breakers", 130, 216, 34, 26], [0, "dish", 160, 274, 26, 24],
        [1, "banners", 124, 172, 108, 9], [1, "breakers", 196, 200, 32, 26],
        [2, "slip", 266, 14, 38, 24], [3, "slip", 444, 60, 34, 34], [4, "reactor", 452, 234, 32, 28], [4, "tower", 382, 214, 22, 26]],
        "shops": {1: {"contracts": (3, 3, "n"), "hidden": (14, 3, "n"), "haulers": (25, 3, "n"), "law": (37, 3, "n")},
        2: {"threads": (3, 3, "n"), "barber": (14, 3, "n"), "helmets": (3, 40, "s"), "pharmacy": (15, 40, "s"), "food2": (27, 40, "s"), "rations": (37, 40, "s"), "bots": (4, 82, "s")},
        3: {"cafe": (4, 3, "n"), "noodles": (17, 3, "n"), "grill": (30, 3, "n"), "bar": (44, 3, "n")},
        4: {"outfit": (6, 3, "n"), "outfit2": (17, 3, "n"), "paint": (28, 3, "n"), "systems": (43, 3, "n"), "gear": (53, 3, "n"), "ordnance": (63, 3, "n"), "fleet": (20, 54, "s"), "modules": (38, 54, "s"), "yard": (58, 54, "s")}},
        "stores": {2: {"armour": (3, 13, 32, 19), "guns": (3, 56, 28, 17)}},
        "raised": {0: [(3, 9, 102, 9), (3, 20, 34, 18), (39, 20, 30, 18), (71, 20, 34, 18)], 1: [(1, 1, 48, 10), (1, 13, 33, 30), (36, 13, 13, 30), (1, 45, 48, 6)], 2: [(1, 1, 48, 34), (1, 39, 48, 37), (1, 81, 48, 25)], 3: [(1, 1, 80, 10), (1, 12, 56, 24), (59, 12, 22, 24)], 4: [(6, 1, 65, 11), (8, 15, 63, 33), (16, 51, 55, 10)]},
        "spots": {0: [("lounge", 4, 22, 32, 14), ("service", 72, 22, 32, 14)], 1: [("trade", 3, 14, 29, 27), ("yard", 37, 14, 11, 28), ("market", 2, 45, 46, 6)], 2: [("lounge", 24, 2, 24, 9), ("green", 3, 90, 44, 14)], 3: [("market", 3, 13, 52, 22)], 4: [("showfloor", 10, 16, 60, 31), ("gate", 36, 1, 7, 4)]},
        "plots": {}, "court": (3, 70, 24), "square": (0, 42, 22, 24, 14), "lifts": [(14, 13), (34, 13), (54, 13), (74, 13), (94, 13)]},
    # the heart of the Swarm: its body and both its claws, with open space between the claws
    "vharr_hive": {"body": "swarm", "seed": 31, "look": "hive", "grown": "burrows", "neon": (0.0, 0.0), "quarters": ["trade", "nursery", "trade", "trade", "nursery"], "kinds": ["hangar", "food", "shops", "exchange", "sales"],
        "big": ["armour", "guns", "pharmacy", "law", "bar", "modules"],
        "names": [["Landing Maw", "The Landing Maw", "Your ship · every dock"], ["Feeding Pools", "The Feeding Pools", "Food and drink"], ["Shell Terraces", "The Shell Terraces", "Armour · guns · supplies"], ["Speaking Hollow", "The Speaking Hollow", "Contracts · ore and cargo"], ["Growing Sheds", "The Growing Sheds", "Ships · fitters"]],
        "stops": [(318, 325, 180, -1, 44, 46), (154, 366, 180, -1, 28, 28), (140, 62, 0, -1, 52, 54), (300, 113, 0, -1, 34, 34), (387, 206, 90, -1, 32, 34)],
        "via": [[(228, 340)], [(96, 330), (80, 282), (44, 224), (20, 164), (36, 96)], [(214, 88), (240, 108)], [(362, 126), (384, 150)], [(388, 276), (382, 312)]],
        "areas": [(278, 328, 82, 40), (124, 369, 58, 31), (98, 22, 84, 37), (268, 66, 64, 44), (390, 176, 72, 62)],
        "open": [],
        "sights": [[0, "hatchery", 236, 300, 26, 24], [0, "vats", 290, 290, 28, 20], [2, "cradle", 214, 118, 22, 32], [2, "hatchery", 246, 126, 26, 24], [3, "vats", 352, 84, 26, 20], [3, "cradle", 340, 150, 24, 34], [4, "hatchery", 402, 262, 28, 26], [4, "vats", 344, 262, 28, 22]],
        "shops": {1: {"cafe": (3, 7, "n"), "noodles": (15, 7, "n"), "grill": (27, 7, "n"), "bar": (41, 7, "n")},
        2: {"armour": (5, 3, "n"), "guns": (24, 3, "n"), "helmets": (3, 23, "s"), "pharmacy": (20, 23, "s"), "food2": (39, 23, "s"), "rations": (56, 23, "s"), "bots": (72, 23, "s")},
        3: {"contracts": (4, 3, "n"), "hidden": (18, 3, "n"), "haulers": (33, 3, "n"), "law": (48, 3, "n")},
        4: {"outfit": (6, 3, "n"), "outfit2": (18, 3, "n"), "systems": (36, 3, "n"), "gear": (48, 3, "n"), "ordnance": (60, 3, "n"), "fleet": (20, 54, "s"), "modules": (38, 54, "s"), "yard": (58, 54, "s")}},
        "stores": {},
        "raised": {0: [(3, 9, 76, 9), (3, 20, 50, 17), (55, 20, 24, 17)], 1: [(1, 6, 56, 9), (1, 17, 56, 13)], 2: [(1, 1, 82, 9), (1, 12, 82, 8), (1, 22, 82, 8)], 3: [(1, 1, 62, 9), (1, 11, 33, 27), (38, 11, 25, 27)], 4: [(4, 1, 67, 10), (8, 14, 63, 34), (16, 51, 55, 10)]},
        "spots": {0: [("lounge", 4, 22, 24, 13), ("service", 30, 22, 22, 13), ("market", 56, 21, 22, 15)], 1: [("market", 2, 17, 54, 12)], 2: [("green", 44, 2, 38, 8), ("promenade", 2, 12, 80, 7)], 3: [("trade", 3, 11, 29, 27)], 4: [("showfloor", 10, 16, 60, 31)]},
        "plots": {}, "court": (3, 50, 24), "lifts": [(11, 13), (26, 13), (41, 13), (56, 13), (71, 13)]},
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


def _more():
    """The stations of three stops, from their own file (tube_medium.py), and those without a tube (tube_small.py)."""
    import tube_medium
    import tube_small
    LAYOUTS.update(tube_medium.LAYOUTS)
    LAYOUTS.update(tube_small.LAYOUTS)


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


def packed(lay, rng, used, g, area):
    """Blocks side by side over all the ground."""
    H, W = used.shape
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
    return blocks, {}


def grown(lay, rng, used, g, area):
    """A neighbourhood along bending streets: blocks, and what lies between them."""
    way = GROWTH[lay["grown"]]
    PITCH, HOMES, YARDS, YARD = way["pitch"], way["homes"], way["yards"], way["yard"]

    def here(x, y):
        """Which part of the station this is: what its nearest stop is for, or the ground between."""
        for (ax, ay, aw, ah), k in zip(lay["areas"], lay["quarters"]):
            if ax - MARKET <= x < ax + aw + MARKET and ay - MARKET <= y < ay + ah + MARKET:
                return k
        return lay.get("between") or BETWEEN[lay["grown"]]
    built = {k: {"home": 1.0, "garden": 0.0, "trade": 0.0} for k in QUARTERS}

    def room_for(k, x, y, part=1.0):
        """Whether this part of the station has fewer places like k than its share."""
        if "quarters" not in lay:
            return True
        q = here(x, y)
        names, green, trade = QUARTERS[q]
        sort, share = ("garden", green) if k in GARDENS else ("trade", trade)
        for o, ox, oy, ow, oh in yards:              # one garden or market in sight, then homes, not one behind another
            dx, dy = abs(ox + ow / 2 - x), abs(oy + oh - y)
            if dx < APART[0] and dy < APART[1] and (o in GARDENS) == (k in GARDENS) or o == k and dx < 28 and dy < 20:
                return False
        return k in names and built[q][sort] < part * share / (1 - green - trade) * built[q]["home"]

    def lack(k, x, y):
        """How much of its share the sort of k has here, to give the one with least a turn."""
        if "quarters" not in lay:
            return 0
        q = here(x, y)
        return built[q]["garden"] / QUARTERS[q][1] if k in GARDENS else built[q]["trade"] / QUARTERS[q][2]

    def count(sort, x, y, tiles):
        if "quarters" in lay:
            built[here(x, y)][sort] += tiles
    blocks, yards, street, road, walks = [], [], [], [], []
    low, more = lay.get("neon", (0.3, 0.55))
    H, W = used.shape
    front = np.full(W, -9)           # how far south each column is built
    last = {}
    for base in range(7, H + PITCH, PITCH):
        foot_of = np.full(W, base)
        c, off, turn, since = rng.randrange(5), rng.choice((-1, 0, 1)), 3, rng.randrange(4)
        while c < W - 3:
            turn -= 1
            if turn <= 0:                                     # the street bends a little every few houses
                off, turn = max(-1, min(2, off + rng.choice((-1, 1)))), rng.randint(2, 4)
            foot = base + off
            foot_of[c:] = foot
            if foot > H:
                break

            def fits(w, h):
                return c + w <= W and foot >= h and not used[foot - h:foot, c:c + w].any() and front[c:c + w].max() + 2 <= foot - h
            if since > way["every"] and rng.random() < way["chance"]:
                kinds = [k for k in YARDS if fits(YARDS[k], YARD) and room_for(k, c + YARDS[k] / 2, foot, ROWS)]
                if kinds:
                    k = min(kinds, key=lambda q: (lack(q, c + YARDS[q] / 2, foot), last.get(q, -1), rng.random()))      # the one not seen for longest
                    last[k] = len(yards)
                    yards.append([k, c, foot - YARD, YARDS[k], YARD])
                    count("garden" if k in GARDENS else "trade", c + YARDS[k] / 2, foot, YARDS[k] * YARD)
                    used[foot - YARD:foot, c:c + YARDS[k]] = True
                    front[c:c + YARDS[k]] = foot
                    c, since = c + YARDS[k], 0
                    continue
            neon = rng.random() < (low + (1.0 - foot / H) * more) * 0.5
            can = []
            for kind, h, a, b, n in HOMES if not neon else [(q[0], q[2], q[1], q[1], 1) for q in NEON if q[0] in way.get("neon", (-3, -4, -5))]:
                w = next((w for w in range(rng.randint(a, b), a - 1, -1) if fits(w, h)), 0)
                # nothing tall just south of an area: it would hide its floor
                # nor before a small place, whose people would stand on its roof
                if kind == -4 and "corners" in way and any(q[1] < c + w and q[1] + q[3] > c and q[2] + q[4] > foot - h - 5 for q in yards):
                    continue
                if w and not (kind in (-1, -3, -4, -5) and "court" in lay and area[max(0, foot - 15):foot, c:c + w].any()) and not (blocks and blocks[-1][4] == kind and kind > 0):
                    can += [(kind, w, h)] * n
            if not can:
                c += 1
                continue
            kind, w, h = rng.choice(can)
            used[foot - h:foot, c:c + w] = True
            g[foot - h:foot, c:c + w] = "B"
            blocks.append([c, foot - h, w, h, kind])
            count("home", c + w / 2, foot, w * h)
            front[c:c + w] = foot
            since += 1
            c += w + (rng.choice((1, 1, 2, 3)) if rng.random() < 0.4 else 0)       # an alley now and then
        # the paved way before the doors, somebody on it here and there, a lamp where it suits
        c = 0
        while c < W:
            y = int(foot_of[c])
            e = c
            # only before a door, or across a gap between two
            while e < W and foot_of[e] == y and y + 2 < H and not used[y:y + 2, e].any() and (front[max(0, e - 1):e + 2] == y).any():
                e += 1
            if e - c >= 3:
                road.append([c, y + 1, e - c])
                for x in range(c + rng.randint(1, 6), e, rng.randint(12, 17)):
                    street.append([x, y + 1, 0])
                if e - c > 6 and rng.random() < 0.55:
                    walks.append([c + 1, e - 1, y + 2])
            c = max(e, c + 1)
    # green where nothing found room
    free = used.copy()
    for x, y, w in road:
        free[y:y + 2, x:x + w] = True
    clear = way.get("clear", 4)
    if "corners" in way:
        for x, y, w, h, kind in blocks:        # what stands behind a tower would show on top of it
            if kind in (-1, -4):
                free[max(0, y - 5):y, x:x + w] = True
        lines = list(range(3, H - 4))
        rng.shuffle(lines)                       # all over the station, not from the north until a share is used up
        for n in lines:
            x = 1 + n * 7 % 5
            while x < W - 8:
                def open_(w, d):
                    return x + w < W and n + d + 2 < H and not free[n - 1:n + d + 1, x - 1:x + w + 1].any()
                can = [q for q, (w, d) in way["corners"].items() if room_for(q, x + w / 2, n) and open_(w, d)]
                homes = [q for q in way["infill"] if open_(q[1], q[2])]
                if can:
                    q = min(can, key=lambda q: (lack(q, x + 3, n), -way["corners"][q][1], last.get(q, -1), rng.random()))
                    w, d = way["corners"][q]
                    last[q] = len(yards)
                    yards.append([q, x, n, w, d])
                    count("garden" if q in GARDENS else "trade", x + w / 2, n, w * d)
                elif homes:
                    kind, w, d = rng.choice([q for q in homes if q[2] == homes[0][2]])
                    g[n:n + d, x:x + w] = "B"
                    blocks.append([x, n, w, d, kind])
                    count("home", x + w / 2, n, w * d)
                else:
                    x += 1
                    continue
                free[n:n + d, x:x + w] = True
                x += w + rng.randint(1, 3)
        blocks.sort(key=lambda b: b[1] + b[3])    # the dealer of houses wants them from north to south
    for y in range(4, H - 1):
        for x in range(2, W - 2):
            if not free[y + 1 - clear:y + 1, x - 2:x + 2].any() and rng.random() < way.get("green", 0.7):
                street.append([x, y, rng.choice((1, 2, 2, 3, 4))])
                free[max(0, y - 3):y + 3, max(0, x - 3):x + 4] = True
    return blocks, {"yards": yards, "street": street, "road": road, "walks": walks}


def plan(name):
    lay = LAYOUTS[name]
    K = lay.get("K", globals()["K"])
    p, m, _ = S.body(lay["body"])
    x0, y0 = float(p.X.min()), float(p.Y.min())
    W, H = int(np.ptp(p.X) / K) + 1, int(np.ptp(p.Y) / K) + 1
    xs, ys = (np.arange(W) + 0.5) * K + x0, (np.arange(H) + 0.5) * K + y0
    ii = np.clip(((xs - p.X[0, 0]) / S.U).round().astype(int), 0, m.shape[0] - 1)
    jj = np.clip(((p.Y[0, 0] - ys) / S.U).round().astype(int), 0, m.shape[1] - 1)
    hull = m[np.ix_(ii, jj)].T
    docks = [[round((x - x0) / K, 2), round((y - y0) / K, 2), deg] for deg, x, y in S.SHAPES[lay["body"]]["docks"]]
    if lay.get("foot"):
        import tube_small
        return tube_small.plan(name, lay, hull, [round(x0, 1), round(y0, 1)], docks)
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
    blocks, between = (grown if lay.get("grown") else packed)(lay, rng, used, g, area)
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
    if "own" in lay:
        extra["own"] = lay["own"]
    if "quarters" in lay:
        extra.update(quarters=lay["quarters"], grown=lay["grown"])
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
            "shops": shops, "spots": spots, "sights": sights, "plots": plots, "stores": stores, "blocks": blocks, **between,
            "docks": docks,
            "rows": ["".join(r).rstrip() for r in g]}


HEAD = '''extends RefCounted
## Written by art/voxel/pipeline/tube_plans.py: don't edit by hand.
## The stations whose areas are joined by a tube. What the letters and lists
## mean is in that script's docstring.
const K := %.1f                 # world units outside to a floor tile
const PLANS := {
'''
COL = {" ": (9, 12, 20), "h": (40, 44, 60), ":": (70, 78, 100), "r": (255, 90, 90), "B": (24, 28, 44), "S": (70, 120, 90), "+": (190, 170, 130), "=": (150, 160, 184), "P": (255, 255, 255),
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


def _plan(name):
    _more()
    try:
        return plan(name)
    except SystemExit as e:                 # one of these would hang the others
        raise RuntimeError(e) from None


def main():
    args = sys.argv[1:]
    _more()
    folder = args[args.index("--png") + 1] if "--png" in args else ""
    want = [a for a in args if a in LAYOUTS] or list(LAYOUTS)
    out = os.path.join(V.REPO, "godot", "src", "stations", "tube_plans.gd")
    with open(out) as f:                     # those not asked for stay as they are
        kept = {m.group(1): m.group(0) for m in re.finditer(r'\t"(\w+)": \{.*\n', f.read())}
    with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as pool:      # two minutes one by one
        plans = dict(zip(want, pool.map(_plan, want)))
    with open(out, "w") as f:
        f.write(HEAD % K)
        for name in LAYOUTS:
            if name not in plans:
                f.write(kept[name])
                continue
            q = plans[name]
            at = [s[0] for s in q["stops"]] + ([q["loop"]] if q["stops"] else [])
            print(name, q["size"], "blocks", len(q["blocks"]), "legs", [round(b - a) for a, b in zip(at, at[1:])], {c: sum(r.count(c) for r in q["rows"]) for c in ":rB="})
            f.write('\t"%s": %s,\n' % (name, json.dumps(q)))
            if folder:
                png(name, q, folder)
        f.write("}\n")


if __name__ == "__main__":
    main()
