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
}
