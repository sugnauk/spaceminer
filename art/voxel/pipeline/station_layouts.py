"""The layouts of the great stations, drawn by hand: stations of one faction
share a hull (station_bodies.py), and what stands inside it is each one's own.
station_plans.py reads this, checks that everything fits and can be reached,
and writes the plans.

A layout, in tiles of the shape's plan (station_plans.py --png DIR draws it):
    shape   the hull it is in
    idea    the station in a line
    hall    the tower hall: half width, half depth, power (2 round, 8 square)
    lanes   side streets: [points], half width
    groups  shops: district, [zone, x, y, side] from lane(), steps() ..., and
            where the group goes (its first corner; it takes the nearest room)
    squares open ground with something on it: middle x, y, width, depth
    houses  the housing on the ground nobody needs (station_plans.py HOUSES)

The hull, docks, avenues, big landmarks and the court of the station's own
landmark (deck_courts.gd) are the same as ever: a layout works round them.
A shop's side is fixed ("n" opens south): shop_items.gd ZONES.
"""
SW, SD = 8, 5
NORTH = {"contracts", "hidden", "cafe", "noodles", "grill", "bar", "threads", "barber", "armour", "guns", "outfit", "outfit2", "paint", "systems", "ordnance", "gear"}


def side(z):
    return "n" if z in NORTH else "s"


def row(ids, gap=0):
    """Side by side; a gap of so many tiles between them."""
    return [[z, i * (SW + gap), 0, side(z)] for i, z in enumerate(ids.split())]


def steps(ids, dx, dy):
    """One after another, each so far on from the last."""
    out = [[z, i * dx, i * dy, side(z)] for i, z in enumerate(ids.split())]
    x0, y0 = min(q[1] for q in out), min(q[2] for q in out)
    return [[z, x - x0, y - y0, s] for z, x, y, s in out]


def lane(north, south, width=7, shift=0, gap=0):
    """Two rows facing each other across a lane or, wider, a market place."""
    a = row(north, gap)
    b = [[z, x + shift, y + SD + width, s] for z, x, y, s in row(south, gap)]
    x0 = min(q[1] for q in a + b)
    return [[z, x - x0, y, s] for z, x, y, s in a + b]


LAYOUTS = {
    "clan_hold": dict(
        shape="clans", idea="The fortress capital: a square muster ground, the armourers drawn up in rank along its west side, barracks behind",
        hall=(20, 19, 9), houses="rows",
        lanes=[([(106, 30), (122, 30)], 2.2)],
        groups=[
            ("gear", lane("threads armour guns", "helmets pharmacy", 9), (107, 8)),
            ("gear", row("barber"), (134, 8)),
            ("hub", lane("contracts hidden", "yard law", 9), (163, 8)),
            ("food", lane("cafe noodles", "food2 rations", 9), (163, 60)),
            ("food", row("grill bar"), (172, 34)),
            ("ship", lane("outfit outfit2 paint", "fleet modules", 9), (92, 92)),
            ("yard", lane("systems ordnance gear", "haulers bots decor", 9), (30, 76)),
        ],
        squares=[(118, 32, 12, 8), (174, 30, 9, 6), (60, 80, 12, 8), (125, 80, 9, 7), (178, 82, 8, 6)]),
    "anvil": dict(
        shape="clans", idea="Smelter town: one long works lane right across the south deck, big flat sheds, the canteens at its end",
        hall=(20.4, 20.4, 2), houses="sheds",
        lanes=[([(30, 96), (47, 86), (92, 86), (134, 86)], 2.4)],
        groups=[
            ("yard", row("systems ordnance gear"), (108, 74)),
            ("yard", row("haulers bots decor"), (108, 91)),
            ("ship", row("outfit outfit2"), (62, 74)),
            ("ship", row("paint"), (40, 76)),
            ("ship", row("fleet modules"), (28, 101)),
            ("food", steps("cafe noodles grill bar", 0, 12), (170, 60)),
            ("food", row("food2 rations"), (112, 108)),
            ("gear", lane("threads barber armour guns", "helmets pharmacy", 12, 8), (105, 8)),
            ("hub", lane("contracts hidden", "yard law", 7), (164, 24)),
        ],
        squares=[(125, 23, 9, 6), (170, 12, 12, 8), (145, 72, 9, 6), (20, 92, 8, 6)]),
    "cinder": dict(
        shape="clans", idea="Foundry folk who eat together: a feast ground round the slag fall in the south-east, everything else in the lanes up to it",
        hall=(23, 18, 2), houses="towers",
        lanes=[([(160, 96), (168, 78), (186, 72)], 2.2), ([(110, 10), (110, 45)], 2.2)],
        groups=[
            ("food", row("cafe noodles"), (166, 62)),
            ("food", row("grill"), (188, 78)),
            ("food", row("bar"), (160, 80)),
            ("food", row("food2 rations"), (184, 105)),
            ("hub", steps("contracts hidden", 0, 12), (114, 8)),
            ("hub", steps("yard law", 0, 12), (114, 34)),
            ("gear", lane("threads barber", "helmets pharmacy", 7), (163, 6)),
            ("gear", row("armour guns"), (165, 32)),
            ("yard", steps("systems ordnance gear", -12, 11), (118, 66)),
            ("yard", steps("haulers bots decor", -10, 11), (124, 100)),
            ("ship", lane("outfit outfit2 paint", "fleet modules", 8), (30, 78)),
        ],
        squares=[(127, 20, 9, 7), (60, 80, 12, 8), (178, 27, 8, 6)]),
    "ironwake": dict(
        shape="clans", idea="A mining camp grown wild in the old hull: crooked alleys down to the bow, shops wherever there was a gap",
        hall=(20.4, 20.4, 2), houses="heap",
        lanes=[([(94, 108), (80, 88), (56, 84), (40, 96), (24, 92)], 2.0), ([(108, 100), (128, 96), (130, 78)], 2.0), ([(162, 66), (186, 74), (190, 96)], 2.0)],
        groups=[
            ("yard", row("systems"), (66, 74)), ("yard", row("ordnance"), (44, 76)), ("yard", row("haulers"), (62, 88)),
            ("yard", row("bots"), (32, 100)), ("yard", row("gear"), (24, 82)), ("yard", row("decor"), (40, 110)),
            ("food", row("bar"), (112, 88)), ("food", row("grill"), (132, 70)), ("food", row("food2"), (112, 104)), ("food", row("noodles"), (122, 82)),
            ("food", row("cafe"), (164, 56)), ("food", row("rations"), (170, 80)),
            ("ship", row("outfit"), (180, 62)), ("ship", row("fleet"), (184, 100)), ("ship", row("outfit2"), (166, 40)), ("ship", row("paint"), (178, 84)), ("ship", row("modules"), (170, 104)),
            ("gear", row("threads barber"), (108, 8)), ("gear", row("armour"), (130, 12)), ("gear", row("guns"), (128, 30)), ("gear", row("helmets pharmacy"), (106, 38)),
            ("hub", row("contracts hidden"), (164, 8)), ("hub", row("yard law"), (170, 28)),
        ],
        squares=[(145, 70, 8, 6), (70, 82, 9, 6), (112, 34, 12, 8), (182, 78, 8, 6), (128, 28, 8, 6)]),
    "foundry": dict(
        shape="clans", idea="The shipyards: the whole bow is one great fitting-out quay, shops down both sides of it; people live up by the tower",
        hall=(18, 21, 4), houses="",
        lanes=[([(18, 86), (100, 86)], 3.2)],
        groups=[
            ("ship", row("outfit outfit2 paint", 2), (24, 75)),
            ("yard", row("systems ordnance", 2), (114, 76)),
            ("yard", row("gear"), (92, 100)),
            ("ship", row("fleet modules", 2), (22, 92)),
            ("yard", row("haulers bots decor", 2), (90, 98)),
            ("food", lane("cafe noodles grill bar", "food2 rations", 14, 8), (103, 8)),
            ("gear", steps("threads barber armour guns", 3, 11), (164, 58)),
            ("gear", row("helmets pharmacy"), (112, 108)),
            ("hub", lane("contracts hidden", "yard law", 14), (164, 8)),
        ],
        squares=[(119, 20, 12, 8), (173, 20, 12, 8), (40, 104, 9, 7), (150, 74, 8, 6)]),
    # ------------------------------------------------ independent, the long yard
    "kepler": dict(
        shape="colony", idea="Where careers start: everything a new pilot needs on two facing rows down the south avenue, homes in tidy terraces",
        hall=(20.4, 20.4, 2), houses="rows",
        lanes=[([(112, 104), (136, 116), (128, 136)], 2.0)],
        groups=[
            ("ship", row("outfit outfit2"), (62, 107)), ("ship", row("paint"), (78, 107)), ("ship", row("fleet modules"), (62, 122)),
            ("gear", row("threads barber"), (34, 107)), ("gear", row("armour guns"), (34, 118)), ("gear", row("helmets pharmacy"), (34, 132)),
            ("food", lane("cafe noodles grill", "food2 rations", 9), (112, 116)), ("food", row("bar"), (90, 72)),
            ("hub", lane("contracts hidden", "yard law", 9), (24, 38)),
            ("yard", lane("systems ordnance gear", "haulers bots decor", 7), (44, 38)),
        ],
        squares=[(68, 135, 12, 8), (14, 45, 9, 6), (126, 128, 9, 6), (32, 12, 9, 7)]),
    "haven": dict(
        shape="colony", idea="An old mining colony: the town square north of the tower has every shop front on it, the rest is homes",
        hall=(24, 17.5, 2), houses="",
        lanes=[([(8, 24), (40, 24), (40, 52)], 2.2)],
        groups=[
            ("hub", row("contracts hidden"), (8, 12)), ("food", row("cafe noodles"), (26, 12)),
            ("hub", row("yard law"), (22, 30)), ("food", row("food2 rations"), (44, 56)), ("food", row("grill bar"), (46, 38)),
            ("gear", lane("threads barber armour guns", "helmets pharmacy", 9, 8), (108, 108)),
            ("ship", lane("outfit outfit2 paint", "fleet modules", 12), (61, 106)),
            ("yard", row("systems ordnance"), (84, 70)), ("yard", row("gear"), (40, 112)), ("yard", row("haulers bots"), (78, 80)), ("yard", row("decor"), (36, 126)),
        ],
        squares=[(16, 24, 12, 8), (72, 118, 9, 6), (42, 136, 9, 6), (126, 122, 8, 6)]),
    "eidolon": dict(
        shape="colony", idea="The relic order's house: a long quiet hall, shops kept apart at the ends of the avenues, tall narrow lodgings between",
        hall=(18, 22, 3), houses="towers",
        lanes=[([(34, 8), (34, 36)], 2.0), ([(116, 102), (116, 140)], 2.0)],
        groups=[
            ("food", steps("cafe noodles grill bar", 0, 12), (8, 4)), ("food", steps("food2 rations", 0, 12), (24, 44)),
            ("gear", steps("threads barber armour", 0, 12), (106, 104)), ("gear", steps("helmets pharmacy", 0, 12), (122, 116)), ("gear", row("guns"), (124, 104)),
            ("hub", row("contracts hidden"), (44, 38)), ("hub", row("yard law"), (44, 52)),
            ("ship", steps("outfit outfit2 paint", -4, 12), (32, 106)), ("ship", row("fleet modules"), (62, 130)),
            ("yard", row("systems ordnance"), (62, 106)), ("yard", row("gear"), (88, 74)), ("yard", row("haulers bots"), (62, 120)), ("yard", row("decor"), (78, 56)),
        ],
        squares=[(130, 134, 12, 8), (18, 138, 9, 6), (18, 44, 9, 6), (96, 82, 8, 6)]),
    "farwatch": dict(
        shape="colony", idea="A listening post with few people: all its shops drawn in round the tower, dark low sheds out to the hull",
        hall=(17.5, 17.5, 2), houses="sheds",
        lanes=[([(28, 74), (28, 96)], 1.8), ([(74, 62), (74, 74)], 2.0)],
        groups=[
            ("hub", row("contracts hidden"), (42, 44)), ("hub", row("yard law"), (42, 57)),
            ("yard", row("systems"), (60, 56)), ("yard", row("ordnance"), (74, 72)), ("yard", row("gear"), (86, 76)), ("yard", row("haulers bots"), (74, 80)), ("yard", row("decor"), (78, 56)),
            ("food", lane("cafe noodles", "food2 rations", 7), (34, 106)), ("food", row("grill bar"), (34, 128)),
            ("ship", row("outfit"), (62, 100)), ("ship", row("outfit2"), (72, 102)), ("ship", row("fleet modules"), (62, 114)), ("ship", row("paint"), (62, 124)),
            ("gear", lane("threads barber", "helmets pharmacy", 7), (24, 14)), ("gear", row("armour guns"), (22, 38)),
        ],
        squares=[(68, 136, 12, 8), (126, 120, 9, 6), (120, 134, 8, 6)]),
    "abandoned_works": dict(
        shape="colony", idea="Squatters in a dead company's works: the shops have set up between its empty sheds, no two in line",
        hall=(21, 19, 6), houses="heap",
        lanes=[([(20, 8), (14, 22), (38, 32), (30, 46)], 1.9), ([(112, 100), (122, 112), (114, 124), (130, 138)], 1.9)],
        groups=[
            ("yard", row("systems"), (112, 106)), ("yard", row("ordnance"), (128, 104)), ("yard", row("haulers"), (118, 130)), ("yard", row("bots"), (128, 122)), ("yard", row("decor"), (106, 120)), ("yard", row("gear"), (132, 134)),
            ("food", row("cafe"), (22, 26)), ("food", row("noodles"), (6, 12)), ("food", row("grill"), (28, 10)), ("food", row("food2"), (18, 34)), ("food", row("bar"), (34, 40)), ("food", row("rations"), (6, 40)),
            ("gear", row("threads"), (46, 40)), ("gear", row("barber armour"), (52, 50)), ("gear", row("helmets"), (78, 58)), ("gear", row("guns"), (76, 74)), ("gear", row("pharmacy"), (104, 82)),
            ("ship", row("outfit"), (38, 108)), ("ship", row("outfit2"), (24, 122)), ("ship", row("fleet"), (40, 126)), ("ship", row("modules"), (62, 112)), ("ship", row("paint"), (74, 106)),
            ("hub", row("contracts hidden"), (64, 122)), ("hub", row("yard law"), (62, 136)),
        ],
        squares=[(18, 50, 12, 8), (78, 134, 9, 6), (30, 136, 8, 6)]),
    # ------------------------------------------------ independent, the half moon
    "crossroads": dict(
        shape="colony_b", idea="A busy junction: a cross street joins the avenues south of the tower, a market the whole length of it",
        hall=(23, 19, 2), houses="",
        lanes=[([(20, 128), (58, 128), (78, 124), (92, 124)], 2.6)],
        groups=[
            ("food", row("cafe noodles grill"), (28, 114)), ("food", row("bar"), (52, 114)), ("food", row("food2 rations"), (34, 134)),
            ("gear", row("helmets pharmacy"), (16, 134)), ("gear", row("threads barber"), (18, 150)), ("gear", row("armour guns"), (40, 150)),
            ("hub", lane("contracts hidden", "yard law", 12), (98, 92)),
            ("ship", row("outfit outfit2 paint"), (92, 64)), ("ship", row("fleet modules"), (98, 78)),
            ("yard", lane("systems ordnance gear", "haulers bots decor", 9), (82, 158)),
        ],
        squares=[(47, 142, 12, 8), (110, 122, 9, 6), (26, 164, 9, 7), (60, 44, 9, 6)]),
    "pale_reach": dict(
        shape="colony_b", idea="The last lamps before the dark: a small hall, shops huddled along the inside of the long west wall",
        hall=(17.5, 17.5, 2), houses="towers",
        lanes=[([(26, 116), (24, 134), (34, 152), (50, 168)], 2.0)],
        groups=[
            ("food", steps("cafe noodles grill bar", 7, 12), (30, 114)), ("food", steps("food2 rations", 7, 12), (12, 128)),
            ("gear", steps("threads barber armour guns", 0, 12), (100, 62)), ("gear", row("helmets pharmacy"), (98, 110)),
            ("hub", row("contracts hidden"), (54, 36)), ("hub", row("yard law"), (52, 50)),
            ("ship", row("outfit outfit2"), (82, 82)), ("ship", row("paint"), (84, 70)), ("ship", row("fleet modules"), (80, 114)),
            ("yard", row("systems ordnance gear"), (84, 162)), ("yard", row("haulers bots decor"), (84, 176)),
        ],
        squares=[(112, 170, 12, 8), (26, 52, 9, 7), (52, 160, 8, 6), (84, 104, 8, 6)]),
    "narrows": dict(
        shape="colony_b", idea="The toll station: a square customs hall, everything in straight ranks on the eastern side, sheds of held cargo on the west",
        hall=(20, 20, 8), houses="sheds",
        lanes=[([(86, 88), (116, 88)], 3.0)],
        groups=[
            ("hub", row("contracts hidden"), (86, 76)), ("hub", row("yard law"), (86, 94)),
            ("ship", row("outfit"), (102, 76)), ("ship", row("outfit2"), (110, 76)), ("ship", row("fleet modules"), (102, 94)), ("ship", row("paint"), (100, 62)),
            ("gear", lane("threads barber armour guns", "helmets pharmacy", 9), (80, 158)),
            ("food", row("cafe noodles"), (36, 106)), ("food", row("grill bar"), (36, 118)), ("food", row("food2 rations"), (36, 132)),
            ("yard", lane("systems ordnance", "haulers bots", 7), (50, 34)), ("yard", row("gear"), (18, 122)), ("yard", row("decor"), (106, 112)),
        ],
        squares=[(44, 148, 12, 8), (112, 124, 9, 6), (20, 54, 9, 7), (30, 146, 8, 6)]),
    # ------------------------------------------------------------ the Concord
    "ember": dict(
        shape="concord", idea="Clan miners settled this one: the mining shops and the diggers' canteens fill the great empty chamber in the north-east",
        hall=(20.4, 20.4, 2), houses="sheds",
        lanes=[([(112, 58), (136, 50), (166, 50), (172, 64)], 2.6)],
        groups=[
            ("yard", row("systems ordnance gear"), (128, 38)), ("yard", row("haulers bots decor"), (132, 56)),
            ("food", row("grill bar"), (156, 38)), ("food", row("cafe noodles"), (120, 22)), ("food", row("food2 rations"), (158, 56)),
            ("ship", row("outfit outfit2 paint"), (92, 50)), ("ship", row("fleet modules"), (92, 64)),
            ("hub", lane("contracts hidden", "yard law", 7), (62, 112)),
            ("gear", lane("threads barber armour", "helmets pharmacy", 9), (113, 114)), ("gear", row("guns"), (68, 134)),
        ],
        squares=[(148, 30, 12, 8), (72, 30, 9, 7), (28, 60, 9, 6), (50, 140, 8, 6)]),
    "glacier": dict(
        shape="concord", idea="Ice haulers: short sheltered courts of shops, one between every two avenues, warm terraces round them",
        hall=(18, 18, 2), houses="rows",
        lanes=[([(50, 106), (62, 130), (76, 130)], 1.9)],
        groups=[
            ("hub", steps("contracts hidden", 0, 12), (72, 32)), ("hub", steps("yard law", 0, 12), (72, 56)),
            ("food", lane("cafe noodles grill bar", "food2 rations", 9, 8), (118, 26)),
            ("ship", lane("outfit outfit2 paint", "fleet modules", 9), (110, 52)),
            ("gear", lane("threads barber", "helmets pharmacy", 9), (62, 110)), ("gear", row("armour guns"), (64, 134)),
            ("yard", row("systems ordnance"), (102, 114)), ("yard", row("gear"), (120, 114)), ("yard", row("haulers bots decor"), (114, 126)),
        ],
        squares=[(140, 38, 12, 8), (26, 58, 9, 7), (100, 106, 9, 6), (46, 134, 8, 6)]),
    "highbank": dict(
        shape="concord", idea="The bankers' station: a square marble hall, shop fronts in even ranks along a broad promenade to the main dock",
        hall=(20, 20, 9), houses="towers",
        lanes=[([(114, 62), (178, 50)], 3.0)],
        groups=[
            ("gear", row("threads barber", 2), (116, 44)), ("gear", row("armour guns", 2), (138, 40)), ("gear", row("helmets pharmacy", 2), (124, 66)),
            ("food", row("cafe noodles", 2), (158, 36)), ("food", row("food2 rations", 2), (148, 62)), ("food", row("grill bar"), (92, 50)),
            ("hub", lane("contracts hidden", "yard law", 12), (62, 114)),
            ("ship", lane("outfit outfit2 paint", "fleet modules", 9), (118, 14)),
            ("yard", lane("systems ordnance gear", "haulers bots decor", 7), (114, 114)),
        ],
        squares=[(131, 28, 12, 8), (72, 28, 9, 7), (70, 140, 9, 6), (98, 64, 8, 6)]),
    "aurora": dict(
        shape="concord", idea="A resort: a wide hall like a ballroom, a crescent of cafes and boutiques round the veil, the working shops out of sight in the south",
        hall=(24, 18, 2), houses="rows",
        lanes=[([(112, 74), (116, 56), (136, 48), (156, 56), (162, 72)], 2.4)],
        groups=[
            ("food", steps("cafe noodles", 10, -5), (114, 38)), ("food", steps("grill bar", 10, 5), (140, 34)), ("food", row("food2"), (128, 54)), ("food", row("rations"), (138, 54)),
            ("gear", row("threads barber"), (94, 50)), ("gear", row("armour guns"), (164, 46)), ("gear", row("pharmacy"), (112, 80)), ("gear", row("helmets"), (166, 62)),
            ("hub", lane("contracts hidden", "yard law", 9), (62, 112)),
            ("ship", row("outfit outfit2 paint"), (113, 114)), ("ship", row("fleet modules"), (118, 128)),
            ("yard", lane("systems ordnance", "haulers bots", 7), (64, 32)), ("yard", row("gear"), (56, 138)), ("yard", row("decor"), (44, 128)),
        ],
        squares=[(138, 18, 12, 8), (98, 62, 8, 6), (30, 60, 9, 7), (128, 108, 9, 6)]),
    # ---------------------------------------------------------------- the Swarm
    "vharr_hive": dict(
        shape="swarm", idea="The heart of the Swarm: cells of shops set close round the hollow, great mounds of burrows behind them",
        hall=(20.4, 20.4, 2), houses="heap",
        lanes=[([(146, 78), (154, 62), (170, 58)], 2.2), ([(140, 102), (150, 118), (146, 134)], 2.2)],
        groups=[
            ("ship", row("outfit"), (142, 64)), ("ship", row("outfit2 paint"), (158, 46)), ("ship", row("fleet modules"), (160, 66)),
            ("food", row("cafe"), (90, 66)), ("food", row("noodles"), (82, 54)), ("food", row("grill"), (92, 44)), ("food", row("bar"), (78, 42)), ("food", row("food2"), (92, 80)), ("food", row("rations"), (82, 80)),
            ("yard", row("systems ordnance"), (134, 110)), ("yard", row("gear"), (152, 104)), ("yard", row("haulers bots"), (134, 124)), ("yard", row("decor"), (152, 120)),
            ("gear", lane("threads barber", "helmets pharmacy", 9), (104, 112)), ("gear", row("armour guns"), (92, 98)),
            ("hub", row("contracts hidden"), (64, 50)), ("hub", row("yard law"), (62, 62)),
        ],
        squares=[(166, 134, 12, 8), (112, 134, 9, 6), (170, 50, 8, 6)]),
    "keth": dict(
        shape="swarm", idea="A hive that makes things: one long gallery of works down the east side, its workers' burrows packed in rows",
        hall=(18, 21, 3), houses="rows",
        lanes=[([(152, 76), (152, 44), (172, 44)], 2.6)],
        groups=[
            ("yard", steps("systems ordnance gear", 0, 12), (140, 42)), ("yard", row("haulers bots"), (158, 50)), ("yard", row("decor"), (158, 64)),
            ("ship", lane("outfit outfit2 paint", "fleet modules", 9), (134, 106)),
            ("hub", lane("contracts hidden", "yard law", 7), (104, 110)),
            ("gear", lane("threads barber", "helmets pharmacy", 12), (84, 46)), ("gear", row("armour guns"), (66, 48)),
            ("food", steps("cafe noodles grill", -9, 0), (76, 90)), ("food", row("bar"), (86, 100)), ("food", row("food2 rations"), (104, 132)),
        ],
        squares=[(144, 134, 12, 8), (92, 58, 9, 6), (172, 58, 8, 6)]),
    "silith": dict(
        shape="swarm", idea="Grown crystal and quiet trade: a wide low hollow, shops in stepped terraces up both northern slopes",
        hall=(23, 18, 2), houses="towers",
        lanes=[([(74, 80), (96, 46)], 2.0)],
        groups=[
            ("gear", steps("threads barber armour guns", 6, -11), (60, 40)), ("gear", steps("helmets pharmacy", 6, -11), (88, 60)),
            ("ship", steps("outfit outfit2 paint", 8, -10), (140, 44)), ("ship", steps("fleet modules", 10, -8), (158, 58)),
            ("yard", lane("systems ordnance", "haulers bots", 7), (134, 108)), ("yard", row("gear"), (136, 136)), ("yard", row("decor"), (150, 130)),
            ("food", row("cafe noodles"), (104, 112)), ("food", row("grill bar"), (104, 124)), ("food", row("food2 rations"), (104, 136)),
            ("hub", row("contracts hidden"), (138, 96)), ("hub", row("yard law"), (164, 74)),
        ],
        squares=[(144, 142, 12, 8), (170, 48, 9, 6), (76, 64, 8, 6)]),
    "broodfall": dict(
        shape="swarm", idea="The breeding grounds: the feeding pools take the whole south-west, and the shops keep to the far side of the hollow",
        hall=(20.4, 20.4, 2), houses="",
        lanes=[([(104, 112), (92, 100), (84, 102)], 2.0)],
        groups=[
            ("food", row("cafe noodles"), (104, 108)), ("food", row("grill bar"), (102, 120)), ("food", row("food2 rations"), (102, 134)),
            ("ship", steps("outfit outfit2", 0, 12), (160, 46)), ("ship", row("paint"), (170, 52)), ("ship", row("fleet modules"), (156, 72)),
            ("gear", row("threads barber armour guns"), (132, 98)), ("gear", row("helmets pharmacy"), (134, 112)),
            ("yard", row("systems ordnance gear"), (132, 124)), ("yard", row("haulers bots decor"), (134, 138)),
            ("hub", steps("contracts hidden", 10, -8), (68, 46)), ("hub", row("yard law"), (84, 64)),
        ],
        squares=[(92, 50, 12, 8), (60, 60, 8, 6), (170, 134, 9, 6)]),
    "vharr_gate": dict(
        shape="swarm", idea="The one place the Swarm trades: a customs row at the main dock, where outsiders shop, and hardly a door open beyond it",
        hall=(20, 19, 6), houses="sheds",
        lanes=[([(146, 74), (178, 74)], 2.6)],
        groups=[
            ("hub", row("contracts hidden"), (144, 62)), ("hub", row("yard law"), (142, 78)), ("ship", row("outfit outfit2"), (160, 62)), ("ship", row("fleet modules"), (160, 78)), ("ship", row("paint"), (148, 48)),
            ("gear", row("threads barber armour"), (134, 96)), ("gear", row("guns"), (144, 108)), ("gear", row("helmets pharmacy"), (150, 134)),
            ("food", lane("cafe noodles", "food2 rations", 9), (84, 46)), ("food", row("grill bar"), (66, 46)),
            ("yard", lane("systems ordnance", "haulers bots", 9), (104, 110)), ("yard", row("gear"), (104, 134)), ("yard", row("decor"), (92, 80)),
        ],
        squares=[(174, 52, 12, 8), (96, 56, 9, 6), (166, 136, 9, 6)]),
}
