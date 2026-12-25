"""Galaxy at Large: the hand-drawn decks of the two ships in fine_classics.py
(vx_sk_<ship>_*). Same rules as ship_decks_large.py; plans in
godot/src/stations/ship_decks_classics.gd. Both decks lie inside the outline
of their hull.

| Ship | What she is | Her own pieces |
|---|---|---|
| margrave | a ballroom | piano, band, supper, mirror, candles; tailor; the long gun, its shells, wells under the turrets, drones, cots |
| turbot | a fish and chip shop, for the look of it | fryer, ice, booth; pots, tank, rail and spuds in one prong, spares and a bike in the other, a scope in the point of each; smoker, cells; the turret's well, drive, trap (the hidden hold, open), cots |
"""
import math

from ship_decks_cut import cots, polar
from ship_decks_kit import (K, M, CRV, TID, Deck, bear, bench, book, bottles, chair, checks, crate, cushion, deck, frame, front, grain, hold, jars,
                            lantern, line3, model, mug, np, plate, rod, rug, table, toolwall, vice)

SHAPES = {
    "margrave": (33, [("magazine", 4, 10), ("magazine", 4, 9), ("magazine", 1, 8), ("crew", 3, 8), ("crew", 3, 7), ("crew", 2, 6),
                      ("workdeck", 2, 6), ("workdeck", 4, 5), ("workdeck", 2, 4), ("bridge", 1, 4), ("bridge", 4, 3), ("bridge", 1, 2),
                      ("hab", 3, 2), ("hab", 3, 1), ("cargo", 1, 1), ("cargo", 4, 0)]),
    "turbot": (29, [("workdeck", 2, 11), ("workdeck", 2, 10), ("workdeck", 2, 9), ("workdeck", 2, 8), ("workdeck", 2, 7), ("bridge", 3, 6, 1),
                    ("hab", 1, 5, 1), ("hab", 3, 4, 1), ("hab", 2, 4), ("workdeck", 2, 4), ("workdeck", 2, 5), ("cargo", 1, 6), ("cargo", 2, 8)]),
}


# ================================================================ the Margrave


def rooms(at, kind):
    """A room that widens as the hull does: every part of it."""
    return np.logical_or.reduce([q for k, q in at.items() if k.rstrip("0123456789") == kind])


def flight(d, x0, y0, x1, y1, base, seam, line):
    """The floor of a bridge that stands among other rooms."""
    q = d.area(x0, y0, x1, y1)
    c = (x0 + x1) / 2
    d.put(q, base)
    d.plates(q, (c - 2.2, c, c + 2.2) if x1 - x0 > 5 else (c,), (y1 - 1.6,), seam)
    d.put(q & (np.abs(np.abs(d.X - c) - 1.1) < 0.05), line)


def margrave_deck():
    """The long gun lies down the middle of her as far as the bridge. Aft of
    that is a sprung floor laid as one great star."""
    d, at, _ = deck(SHAPES["margrave"], "corv_navy")
    d.nose = d.fore = 0                                                        # (rooms ahead of the bridge)
    n = grain(d, 401)
    for kind, base in (("magazine", "gunmetal2"), ("workdeck", "floor3")):
        q = rooms(at, kind)
        d.put(q, base)
        d.plates(q, tuple(range(3, 31, 3)), (4.0, 7.0, 19.6, 22.4), "dark")
        d.put(q & (n > 0.988), "ivory2")
    for x in (12.6, 13.9, 19.1, 20.4):                                         # rails for the shell trolleys, both sides of the gun
        d.put(d.area(x - 0.06, 1, x + 0.06, 24.6) & (rooms(at, "magazine") | rooms(at, "workdeck")), "steel2", 1)
    c = rooms(at, "crew")
    d.put(c, "corv_navy")
    u, v = np.mod(d.X, 1.0) - 0.5, np.mod(d.Y, 1.0) - 0.5
    d.put(c & (np.abs(u) + np.abs(v) < 0.09), "gold2")
    d.put(c & (np.abs(np.abs(u) + np.abs(v) - 0.5) < 0.025), "blue2")
    for x0, x1 in ((11.9, 14.8), (18.2, 21.1)):
        rug(d, x0, 10.2, x1, 16.4, "red2", "gold2", 0.1)
    q = d.area(14.6, 0, 18.4, 24.4) & (rooms(at, "magazine") | c | rooms(at, "workdeck"))      # the gun's trench
    d.put(q, "umbra_black2")
    d.put(q & (np.abs(np.abs(d.X - 16.5) - 1.75) < 0.1), "gold2", 1)
    d.put(q & (np.abs(np.abs(d.X - 16.5) - 1.45) < 0.06), "teal_glow")
    b = rooms(at, "bridge")                                                    # a drone bay either side of the bridge
    d.put(b, "hdeck2")
    d.plates(b, (4, 7, 10, 23, 26, 29), (27.0, 29.4), "dark")
    for x0 in (4.6, 7.4, 23.6, 26.4):
        frame(d, x0, 26.6, x0 + 2.4, 30.3, 0.08, "gold2")
    edge = b & ((d.X < 4.9 - (d.Y - 25) * 0.34) | (d.X > 28.1 + (d.Y - 25) * 0.34))
    d.put(edge, "hazard")
    d.put(edge & (np.mod(d.X + d.Y, 0.6) < 0.3), "hazard_k")
    flight(d, 11, 24, 22, 31, "corv_navy", "umbra_black2", "gold2")
    h = rooms(at, "hab")
    row = np.floor(d.Y / 0.42)
    d.put(h, "wood_warm2")
    d.put(h & (np.mod(np.floor((d.X + row * 0.42) / 0.84) + row, 2) == 0), "wood_warm")
    d.put(h & (np.mod(d.Y, 0.42) < 0.035), "bark")
    r, a = polar(d, 16.5, 34.2)
    star = r < 2.35 * (0.5 + 0.5 * np.abs(np.abs(np.mod(a, 45) - 22.5) / 22.5) ** 1.6)
    d.put(h & (r < 2.75), "bark")
    d.put(h & (r < 2.62), "ivory2")
    d.put(h & star, "corv_navy")
    d.put(h & star & (np.mod(a + 22.5, 45) < 22.5), "gold2")
    d.put(h & (r < 0.5), "ivory2")
    d.put(h & (r < 0.36), "red2")
    d.put(h & (np.abs(r - 2.68) < 0.04), "gold2")
    for x0, x1 in ((2.2, 6.6), (26.0, 30.6)):
        rug(d, x0, 33.1, x1, 36.6, "red2", "gold2", 0.1)
    hold(d, rooms(at, "cargo"), 37, 42, ((0, 38, 7, 4), (26, 38, 7, 4)), "hdeck2", "dark", "gold2", 403)
    return d


def part(wall, low, cap):
    """A tile of partition between two rooms side by side, seen end on."""
    m = model(8, 32, 44)
    m.box(-3, -16, 0, 3, 16, 42, wall)
    m.box(-4, -16, 0, 4, 16, 9, low)
    m.box(-4, -16, 40, 4, 16, 44, cap)
    return m


def gun():
    """Four tiles of the long gun: the barrel, a coil to a tile, the cradle."""
    m = model(104, 128, 50)
    m.box(-44, -64, 0, 44, 64, 5, "gunmetal2")
    for y in range(-48, 64, 32):
        for s in (-1, 1):
            m.box(s * 32 - 6, y - 8, 5, s * 32 + 6, y + 8, 22, "corv_navy")
            m.box(s * 32 - 7, y - 9, 20, s * 32 + 7, y + 9, 23, "gold2")
    m.cylinder((0, -64, 25), 17, 128, "y", "gunmetal")
    for k, y in enumerate(range(-48, 64, 32)):
        m.cylinder((0, y - 7, 25), 23, 14, "y", "steel2")
        m.cylinder((0, y - 2, 25), 23.8, 4, "y", "gold2")
        m.box(-2, y + 9, 40, 2, y + 23, 43, "teal_glow")
    for s in (-1, 1):
        m.cylinder((s * 21, -64, 38), 2.6, 128, "y", "copper")
        m.cylinder((s * 40, -64, 9), 3, 128, "y", "red2")
    return m


def well(ring, wall, lamp):
    """The drum under a turret: its rollers, its shell lift, its ladder."""
    m = model(120, 120, 60)
    X, Y = K.xy(m)
    r, a = np.hypot(X, Y), np.degrees(np.arctan2(Y, X))
    m.g[r < 56, 0:5] = M["gunmetal2"]
    m.g[(r < 56) & (r > 50), 5:9] = M["hazard"]
    m.g[(r < 56) & (r > 50) & (np.mod(a, 24) < 12), 5:9] = M["hazard_k"]
    m.g[r < 46, 5:38] = M[wall]
    m.g[(r < 46) & (r > 44) & (np.mod(a, 30) < 4), 5:38] = M["gunmetal2"]
    m.g[r < 49, 38:44] = M[ring]
    m.g[(r < 49) & (np.mod(a, 15) < 7), 42:44] = M["steel2"]
    m.g[r < 40, 40:44] = 0
    m.g[r < 40, 39] = M["gunmetal2"]
    m.g[r < 18, 39:52] = M["gunmetal"]
    m.g[r < 20, 46:49] = M[ring]
    m.g[(r < 38) & (r > 35), 40] = M[lamp]
    for s in (-1, 1):
        m.box(s * 28 - 5, -14, 40, s * 28 + 5, 14, 50, "gunmetal2")             # the twin breeches
        m.cylinder((s * 28, -20, 47), 4, 40, "y", "steel2")
    m.box(-11, -49, 5, 11, -44, 36, "gunmetal2")                               # the way up
    for x in (-8, 8):
        m.box(x - 1, -52, 5, x + 1, -50, 44, "steel")
    for z in range(8, 44, 5):
        m.box(-8, -52, z, 8, -50, z + 1, "steel")
    front(m, -4, 4, 28, 32, lamp, proud=1)
    return m


def shells():
    """Six rounds racked along the side, noses to the bow."""
    m = model(46, 112, 58)
    m.box(-20, -54, 0, 20, 54, 4, "gunmetal2")
    for y in (-46, 0, 46):
        for x in (-20, 17):
            m.box(x, y - 3, 4, x + 3, y + 3, 56, "corv_navy")
        for z in (6, 30):
            m.box(-20, y - 3, z - 2, 20, y + 3, z, "gold2")
    for z in (15, 40):
        for x in (-9, 9):
            m.cylinder((x, -48, z), 8, 66, "y", "gunmetal")
            m.cylinder((x, -46, z), 8.4, 4, "y", "gold2")
            m.cylinder((x, 6, z), 8.4, 4, "y", "red2")
            for k in range(26):
                m.cylinder((x, 18 + k, z), 8 * math.sqrt(1 - (k / 27.0) ** 2), 1, "y", "steel2" if k < 20 else "gold2")
    return m


def piano():
    """White, full size, and bolted down since the second battle."""
    m = model(106, 92, 62)
    X, Y = K.xy(m)
    body = (np.abs(X + 6) < 40) & (Y > -20) & (Y < 34 - np.clip((X + 6) / 46, 0, 1) ** 1.5 * 40)
    m.g[body, 14:25] = M["ivory"]
    m.g[body, 24] = M["gold2"]
    m.box(-46, -30, 14, 34, -20, 20, "ivory")
    m.box(-43, -31, 20, 31, -22, 21, "ivory2")
    for k in range(37):
        if k % 7 not in (2, 6):
            m.box(-42 + k * 2, -26, 21, -41 + k * 2, -22, 22, "dark")
    for x, y in ((-40, -16), (26, -16), (-30, 26)):
        rod(m, x, y, 2.4, 0, 14, "gold2")
    for k in range(20):                                                       # the lid, up
        m.box(-44, 30 - k * 0.6, 25 + k * 1.5, 14 - k * 0.5, 33 - k * 0.6, 27 + k * 1.5, "ivory" if k < 19 else "gold2")
    m.box(-22, -20, 25, 8, -18, 33, "ivory2")
    front(m, -18, 4, 27, 31, "umbra_black", proud=1)
    cushion(m, -18, -44, 6, -33, 0, 11, "red2", r=2)
    m.box(-17, -43, 0, 5, -34, 7, "gold2")
    return m


def band():
    """Four chairs, four stands. The cello has its own seat belt."""
    m = model(160, 72, 58)
    m.box(-76, -30, 0, 76, 32, 5, "wood_warm2")
    front(m, -76, 76, 1, 4, "gold2")
    for k in range(4):
        x, y = -55 + k * 37, 14 - abs(k - 1.5) * 5
        chair(m, x, y, "red2", 0, 15)
        rod(m, x, y - 19, 0.9, 5, 24, "gold2")
        m.box(x - 6, y - 20, 24, x + 6, y - 18, 32, "bark")
        front(m, x - 4, x + 4, 26, 31, "ivory", proud=1)
    for z, r in ((13, 8), (25, 6.5), (19, 5)):                                  # the cello, left on the second chair
        m.ellipsoid((-18, 5, 15 + z), (r, 3, r), "rusty")
    m.box(-19, 3, 42, -17, 5, 56, "bark2")
    rod(m, 56, 8, 8, 15, 23, "copper")                                         # and a drum on the last
    rod(m, 56, 8, 8.6, 22, 23.6, "ivory")
    return m


def supper():
    """A tower of glasses, a swan of ice, and one plate of sandwiches that
    everyone is guarding."""
    m = model(150, 50, 62)
    table(m, -72, -20, 72, 20, 18, "ivory", "gold2", "gold2", 2)
    m.box(-71, -19, 4, 71, 19, 17, "ivory2")
    for k in range(19):
        front(m, -70 + k * 7.6, -68 + k * 7.6, 4, 16, "ivory")
    for t in range(5):
        c = 4 - t
        for i in range(-c, c + 1):
            for j in range(-c, c + 1):
                if abs(i) + abs(j) <= c:
                    rod(m, -40 + i * 4, j * 3.6, 1.5, 18 + t * 5, 22 + t * 5, "gold" if (i + j) % 2 else "ivory2")
    m.ellipsoid((14, 2, 24), (11, 6, 6), "helix_white2")
    line3(m, (22, 2, 26), (27, 2, 38), "helix_white2", r=2)
    line3(m, (27, 2, 38), (21, 2, 41), "ivory", r=1.6)
    for y in (-10, 10):
        plate(m, 40, y, 18, "ochre2", "gold2")
        plate(m, 54, y, 18, "red2", "gold2")
        plate(m, -66, y, 18, "ochre", "gold2")
    bottles(m, 64, 0)
    return m


def mirror():
    """Long enough for a gown and its owner's opinion of it."""
    m = model(60, 14, 48)
    m.box(-28, 2, 6, 28, 6, 45, "gold2")
    front(m, -24, 24, 10, 41, "aqua", proud=1)
    for k in range(12):
        front(m, -14 + k, -11 + k, 13 + k * 2, 16 + k * 2, "ivory", proud=2)
    m.ellipsoid((0, 3, 44), (8, 3, 3), "gold")
    return m


def candles():
    """Real wax. The engineers have stopped asking."""
    m = model(36, 36, 62)
    rod(m, 0, 0, 8, 0, 3, "gold2")
    rod(m, 0, 0, 1.8, 3, 48, "gold2")
    for a in range(5):
        x, y = 11 * math.cos(a * 1.2566), 11 * math.sin(a * 1.2566)
        line3(m, (0, 0, 38), (x, y, 44), "gold2", r=1)
        rod(m, x, y, 1.6, 44, 52, "ivory")
        rod(m, x, y, 1, 52, 55, "fire_yellow")
    rod(m, 0, 0, 1.6, 48, 56, "ivory")
    rod(m, 0, 0, 1, 56, 59, "fire_yellow")
    return m


def tailor():
    """Ball gowns, dress uniforms, and a lot of gold thread."""
    m = model(196, 40, 62)
    bench(m, -96, -10, 30, 12, 17, "wood_warm", "bark2", "corv_navy")
    m.box(-96, 13, 20, 30, 15, 58, "bark")
    for k in range(8):                                                        # bolts of cloth
        c = ("red2", "corv_navy", "gold2", "ivory", "umbra_violet", "teal2", "neon_pink2", "blue2")[k]
        for t in range(2):
            m.cylinder((-88 + k * 14, 6, 34 + t * 13), 4.4, 10, "x", c if not t else ("ivory", "red2", "teal2", "gold2")[k % 4])
    m.box(-70, -5, 17, -48, 4, 22, "umbra_black")                              # the sewing machine
    m.box(-56, -4, 22, -50, 3, 32, "umbra_black")
    m.box(-70, -4, 29, -50, 3, 33, "umbra_black")
    m.box(-70, -4, 22, -67, 3, 30, "gold2")
    m.box(-44, -7, 17, -14, 6, 18, "red2")
    for x, c, t in ((46, "red2", "gold2"), (66, "corv_navy", "ivory"), (86, "ivory", "gold2")):    # and three who never move
        rod(m, x, 0, 6, 0, 2, "bark2")
        for z in range(28):
            rod(m, x, 0, 9 - z * 0.2 if c != "corv_navy" else 5, 3 + z, 4 + z, t if z in (1, 2, 26) else c)
        m.ellipsoid((x, 0, 37), (6, 4, 8), c)
        front(m, x, x, 32, 42, t, proud=1)
        rod(m, x, 0, 1.6, 43, 48, "wood_warm")
        m.ellipsoid((x, 0, 50), (3, 3, 4), "wood_warm")
    return m


def shell():
    """One round for the long gun, on its trolley. It is this ship's second
    longest thing."""
    m = model(56, 150, 48)
    for y in (-50, 0, 46):
        m.box(-17, y - 3, 6, 17, y + 3, 13, "gunmetal2")
        for x in (-16, 16):
            m.cylinder((x - 2, y, 5), 5, 4, "x", "dark")
    m.cylinder((0, -64, 26), 14, 92, "y", "gunmetal")
    for y, c in ((-62, "gold2"), (-20, "gold2"), (20, "red2")):
        m.cylinder((0, y, 26), 14.6, 5, "y", c)
    for k in range(34):
        m.cylinder((0, 28 + k, 26), 14 * math.sqrt(1 - (k / 36.0) ** 2), 1, "y", "steel2" if k < 27 else "gold2")
    for x in (-5, 0, 5):
        m.box(x - 1, -48, 39, x + 1, -34, 41, "ivory")
    return m


def drone():
    """One of the four, on its cradle, ready to go."""
    m = model(100, 76, 34)
    X, Y = K.xy(m)
    m.box(-34, -16, 0, 34, 16, 5, "gunmetal2")
    for k in range(9):
        m.box(-34 + k * 8, -17, 1, -30 + k * 8, 17, 4, "hazard" if k % 2 else "hazard_k")
    for x in (-22, 18):
        m.box(x - 3, -10, 5, x + 3, 10, 11, "steel2")
    for z in range(11, 25):
        s = 1 - abs(z - 17) / 11.0
        q = (np.abs(Y) < (X + 44) * 0.36 * s + 1) & (X > -44) & (X < 34)
        m.g[q, z] = M["ivory" if z > 14 else "corv_navy"]
        m.g[q & (np.abs(X - 6) < 3), z] = M["gold2"]
    for s in (-1, 1):
        m.cylinder((26, s * 13, 17), 6, 18, "x", "gunmetal")
        m.cylinder((42, s * 13, 17), 4.6, 3, "x", "helix_glow")
        m.box(-10, s * 20 - 1.5, 14, 30, s * 20 + 1.5, 18, "gold2")
    m.box(-24, -4, 22, -10, 4, 25, "helix_glow")
    up = model(76, 100, 34)                                                    # nose to the bow
    up.g[:] = np.rot90(m.g, -1, (0, 1))
    return up


# ================================================================ the Turbot


def turbot_deck():
    """A cold store in one prong and a garage in the other, the way between
    them past the old cargo door; bunks and boards aft of that, checked tiles
    in the shop, and the cockpit out on her cheek."""
    d, at, _ = deck(SHAPES["turbot"], "wood_warm2")
    d.nose = d.fore = 0
    n = grain(d, 411)
    d.gone |= d.area(12, 0, 17, 9)                                             # open space between the prongs
    q = d.area(7, 0, 12, 9)                                                    # the cold store: white tiles, a drain, frost
    d.put(q, "ivory")
    d.put(q & ((np.mod(d.X, 0.5) < 0.035) | (np.mod(d.Y, 0.5) < 0.035)), "steel2")
    d.put(q & (n > 0.95), "aqua")
    d.grate(d.area(10.5, 3.6, 10.8, 8.2), "steel2", "dark", 4)
    q = d.area(17, 0, 22, 9)                                                   # the garage: plates, oil, a marked bay
    d.put(q, "floor3")
    d.plates(q, (19.0, 21.0), (2.0, 4.0, 6.0, 8.0), "dark")
    d.put(q & (n > 0.98), "rust2")
    d.put(d.ring(19.4, 7.2, 0, 0.42, 1.5) | d.ring(18.5, 7.7, 0, 0.18), "dark")
    frame(d, 18.7, 5.2, 20.7, 8.2, 0.08, "ochre2")
    q = d.area(7, 9, 22, 10)                                                    # past the cargo door
    d.put(q, "floor3")
    d.plates(q, tuple(range(8, 22, 2)), (), "dark")
    e = d.area(12, 9, 17, 9.35)
    d.put(e, "hazard")
    d.put(e & (np.mod(d.X + d.Y, 0.6) < 0.3), "hazard_k")
    b = d.area(6, 10, 25, 13)
    d.put(b, "wood_warm2")
    d.planks(b, ("wood_warm2", "wood_warm"), "bark2", 8, "x", 6)
    rug(d, 13.2, 11.0, 17.0, 12.7, "teal2", "ivory2", 0.15)
    flight(d, 25, 8, 28, 13, "teal2", "atlas_green2", "ivory2")
    h = rooms(at, "hab")
    k = 0.5
    t = (np.floor(d.X / k) + np.floor(d.Y / k)) % 2 == 0
    d.put(h, "ivory2")
    d.put(h & t, "teal2")
    d.put(h & ((np.mod(d.X, k) < 0.03) | (np.mod(d.Y, k) < 0.03)), "ter_conc")
    d.put(h & (n > 0.985), "ochre2")
    q = d.area(14.5, 13, 20.0, 15.2) & h
    d.put(q, "bark")
    d.planks(q, ("bark", "wood_warm2"), "bark2", 8, "x", 5)
    q = d.area(25, 13, 28, 17)                                                 # the way out to the cockpit
    d.put(q, "teal2")
    d.plates(q, (26.5,), (15.0,), "atlas_green2")
    d.put(q & (np.abs(np.abs(d.X - 26.5) - 1.1) < 0.05), "ivory2")
    w = d.area(4, 19, 25, 23) & rooms(at, "workdeck")
    d.put(w, "floor3")
    d.plates(w, (7, 9, 14.5, 20), (21.0,), "dark")
    d.put(w & (n > 0.98), "rust2")
    d.grate(d.area(5.4, 22.55, 23.6, 22.95) & w, "steel2", "dark", 4)
    hold(d, rooms(at, "cargo"), 23, 26, ((8, 24, 5, 2), (16, 24, 5, 2)), "hdeck2", "dark", "teal2", 413)
    for x, y in ((12.5, 10), (12.5, 13), (26.5, 13), (14.5, 19), (14.5, 23)):   # a mat either side of every door
        q = d.area(x - 0.62, y - 1.0, x + 0.62, y + 1.15)
        d.put(q, "ochre")
        d.put(q & (np.abs(d.X - x) > 0.52), "ivory")
        d.put(q & (np.abs(d.X - x) < 0.44) & (np.mod(d.Y - y + np.abs(d.X - x) * 0.8, 0.5) < 0.16), "ivory")
    return d


def porch():
    """Round every door of hers: a bright frame with a lit arrow over it."""
    m = model(48, 20, 50)
    for s in (-1, 1):
        x0, x1 = (9, 20) if s > 0 else (-20, -9)
        m.box(x0, -7, 0, x1, 8, 42, "ivory")
        m.box(x0, -8, 0, x1, 9, 5, "rusty")
        front(m, x0 + 3, x1 - 3, 7, 38, "lamp_amber", proud=1)
        m.box(x0 + 3, -5, 42, x1 - 3, 6, 43, "lamp_amber")
    m.box(-20, -7, 36, 20, 8, 46, "rusty")
    m.box(-21, -8, 45, 21, 9, 47, "ivory")
    for k in range(6):                                                        # the arrow: this way
        front(m, -k - 1, k + 1, 38 + k, 39 + k, "lamp_amber", proud=2)
    return m


def scope():
    """In the very point of each prong: a window, and a sight for its gun."""
    m = model(30, 18, 40)
    m.box(-13, 2, 0, 13, 8, 12, "teal2")
    m.box(-12, 4, 12, 12, 8, 30, "gunmetal2")
    front(m, -9, 9, 15, 27, "aqua", proud=1)
    front(m, -9, 9, 20, 21, "gunmetal2", proud=1)
    front(m, -1, 1, 15, 27, "gunmetal2", proud=1)
    for s in (-1, 1):
        m.cylinder((s * 5, -6, 14), 2.4, 10, "y", "steel2")
        front(m, s * 9 - 1, s * 9 + 1, 4, 7, "lamp_amber", proud=1)
    m.box(-12, 3, 30, 12, 8, 33, "rusty")
    return m


def smoker():
    """Kippers by the hour. The alarm over it was taken down long ago."""
    m = model(66, 48, 72)
    m.box(-28, -18, 0, 28, 18, 5, "gunmetal2")
    m.box(-27, -16, 5, 27, 17, 46, "rusty")
    m.box(-29, -18, 45, 29, 18, 49, "gunmetal2")
    m.box(-22, -17, 18, 22, -12, 42, "fire_orange")
    for k in range(6):
        front(m, -20 + k * 7, -16 + k * 7, 24, 38, "bark2" if k % 2 else "ochre", proud=2)
    front(m, -22, 22, 38, 40, "steel2", proud=2)
    front(m, -20, 20, 8, 14, "dark", proud=1)
    front(m, -16, 14, 9, 11, "fire_yellow", proud=2)
    for x in (-24, 23):
        front(m, x, x + 1, 8, 44, "copper", proud=2)
    rod(m, 14, 6, 6, 49, 70, "gunmetal")
    rod(m, 14, 6, 7, 62, 65, "copper")
    m.box(-24, -8, 49, -2, 10, 57, "wood_warm")
    m.box(-22, -6, 57, -4, 8, 58, "bark")
    return m


def cells():
    """Three tall fuel cells, two of them hers."""
    m = model(68, 60, 60)
    m.box(-30, -24, 0, 30, 24, 5, "gunmetal2")
    for x, y, c in ((-16, -6, "teal2"), (15, -6, "teal2"), (0, 13, "ochre2")):
        rod(m, x, y, 13, 5, 46, "steel2")
        rod(m, x, y, 13.8, 10, 15, c)
        rod(m, x, y, 13.8, 34, 39, c)
        rod(m, x, y, 9, 46, 51, "gunmetal")
        rod(m, x, y, 4, 51, 55, "copper")
        front(m, int(x) - 2, int(x) + 2, 19, 31, "helix_glow", proud=1)
    for x in (-16, 15):
        m.box(x - 2, -21, 18, x + 2, -18, 32, "helix_glow")
        line3(m, (x, -6, 53), (0, 13, 53), "copper", r=1.6)
    line3(m, (27, -20, 8), (27, 20, 40), "red2", r=1.6)
    return m


def gate():
    """The cargo door between the prongs, seen from inside. It sticks."""
    m = model(168, 14, 46)
    m.box(-80, -4, 0, 80, 4, 42, "ivory2")
    m.box(-80, -5, 40, 80, 5, 44, "teal2")
    m.box(-52, -5, 0, 52, 2, 37, "gunmetal2")
    for z in range(2, 34, 4):
        m.box(-48, -6, z, 48, 0, z + 3, "steel2")
    front(m, -48, 48, 14, 17, "rusty", proud=1)
    for k in range(12):
        front(m, -48 + k * 8, -44 + k * 8, 2, 5, "hazard", proud=1)
    for s in (-1, 1):
        front(m, s * 62 - 5, s * 62 + 5, 24, 32, "lamp_amber", proud=1)
        front(m, s * 62 - 7, s * 62 + 7, 8, 18, "teal2", proud=1)
        m.box(s * 72 - 2, -6, 0, s * 72 + 2, -3, 40, "copper")
    return m


def prong_gun():
    """The gun along the inside of a prong: cradle, breech, a long barrel."""
    m = model(26, 212, 30)
    m.box(-9, -104, 6, 9, -34, 22, "gunmetal2")
    m.box(-10, -100, 20, 10, -40, 24, "rusty")
    for y in (-96, -72, -48):
        m.box(-11, y, 4, 11, y + 6, 25, "gunmetal")
    m.cylinder((0, -34, 15), 5, 128, "y", "steel2")
    for y in (-30, 6, 42):
        m.cylinder((0, y, 15), 7, 8, "y", "gunmetal2")
    m.cylinder((0, 86, 15), 8, 14, "y", "gunmetal")
    m.cylinder((0, 99, 15), 4, 3, "y", "lamp_amber")
    return m


def rail():
    """Today's catch, hung up by the tail. The biggest one is still arguing."""
    m = model(38, 116, 62)
    for y in (-52, 50):
        for x in (-14, 12):
            m.box(x, y, 0, x + 2, y + 2, 54, "steel2")
        m.box(-14, y, 52, 14, y + 2, 55, "steel")
    m.box(-1, -52, 53, 1, 52, 56, "steel")
    for k, (c, belly, r) in enumerate((("steel2", "ivory", 7), ("neon_pink2", "ivory2", 6), ("blue2", "ivory", 9), ("steel2", "ivory", 6.5))):
        y = -38 + k * 25
        m.box(-0.5, y, 48, 0.5, y + 1, 54, "dark")
        for t in range(10):                                                    # the tail, up
            m.box(-1, y - t * 0.6, 38 + t, 1, y + t * 0.6 + 1, 39 + t, c)
        m.ellipsoid((0, y, 23), (r * 0.72, r, 17), c)
        m.ellipsoid((-2, y, 20), (r * 0.6, r * 0.8, 13), belly)
        m.box(-r, y - 2, 10, -r + 3, y - 0, 12, "dark")
    m.box(-15, -50, 0, 15, 50, 3, "steel2")
    m.box(-13, -48, 3, 13, 48, 3.6, "aqua")
    return m


def lobsters():
    """The tank. They have names, so nobody orders them."""
    m = model(80, 40, 42)
    m.box(-36, -15, 0, 36, 15, 12, "gunmetal2")
    m.box(-37, -16, 11, 37, 16, 14, "steel2")
    m.box(-35, -14, 14, 35, 14, 32, "aqua")
    front(m, -33, 33, 15, 17, "ochre", proud=1)
    for x, z, c in ((-22, 19, "red2"), (2, 23, "rusty"), (22, 19, "red2")):
        front(m, x - 6, x + 5, z, z + 3, c, proud=1)
        front(m, x + 5, x + 9, z + 2, z + 5, c, proud=1)
        front(m, x - 9, x - 6, z + 1, z + 4, c, proud=1)
        m.ellipsoid((x, 1, 32), (7, 3, 1.6), c)                               # seen through the top of the water
        for s in (-1, 1):
            m.ellipsoid((x + 9, 1 + s * 4, 32), (3, 2, 1.4), c)
    for x in (-34, 34):
        for y in (-13, 13):
            m.box(x - 1.5, y - 1.5, 12, x + 1.5, y + 1.5, 35, "steel2")
    m.box(-20, 11, 32, -8, 16, 39, "teal2")
    line3(m, (-8, 13, 36), (6, 10, 33), "ivory", r=1)
    return m


def spuds():
    """Four sacks and a peeler that takes fingers as payment."""
    m = model(76, 44, 44)
    rnd = np.random.RandomState(8)
    for x, y, c in ((-26, 6, "ochre2"), (-10, 9, "ochre"), (-20, -9, "ochre")):
        m.ellipsoid((x, y, 9), (9, 8, 10), c)
        m.ellipsoid((x, y, 17), (6, 5, 4), c)
        for _ in range(7):
            m.ellipsoid((x + rnd.uniform(-4, 4), y + rnd.uniform(-3, 3), 20), (2.4, 2, 1.8), "bark")
    rod(m, 18, 2, 13, 4, 24, "steel2")
    rod(m, 18, 2, 14, 22, 25, "teal2")
    rod(m, 18, 2, 11, 24, 25.6, "dark")
    for _ in range(12):
        m.ellipsoid((18 + rnd.uniform(-7, 7), 2 + rnd.uniform(-7, 7), 26), (2.6, 2.2, 1.8), "ochre2")
    for x, y in ((10, -7), (26, -7), (18, 12)):
        rod(m, x, y, 2, 0, 5, "gunmetal2")
    m.box(10, -18, 0, 28, -10, 9, "teal2")                                     # the bucket they go in
    m.box(12, -17, 8, 26, -11, 10, "gold2")
    return m


def pots():
    """Two crab pots, stacked, and the net nobody has untangled."""
    m = model(40, 42, 44)
    for z in (0, 17):
        m.box(-14, -13, z, 14, 13, z + 2, "bark2")
        for x in range(-14, 15, 7):
            for y in (-13, 12):
                m.box(x - 0.5, y, z, x + 0.5, y + 1, z + 15, "wood_warm")
        for y in range(-13, 14, 6):
            for x in (-14, 13):
                m.box(x, y - 0.5, z, x + 1, y + 0.5, z + 15, "wood_warm")
        for y in range(-13, 14, 4):
            m.box(-14, y, z + 14, 14, y + 1, z + 16, "wood_warm")
        for x in range(-14, 15, 7):
            m.box(x - 0.5, -13, z + 14, x + 0.5, 13, z + 16, "bark2")
    m.ellipsoid((0, 0, 6), (7, 6, 4), "red2")
    m.ellipsoid((5, -4, 35), (8, 7, 4), "teal2")
    for x, y, c in ((-7, 5, "fire_orange"), (8, 6, "ivory")):
        m.ellipsoid((x, y, 37), (4, 4, 4), c)
    return m


def spares():
    """Parts for ships she isn't, on a shelf down the side."""
    m = model(38, 98, 56)
    for z in (2, 22, 42):
        m.box(-15, -44, z, 15, 44, z + 2, "steel2")
    for y in (-44, -1, 42):
        for x in (-15, 13):
            m.box(x, y, 0, x + 2, y + 2, 54, "rusty")
    for y, z, c, r in ((-28, 11, "copper", 8), (22, 32, "teal2", 8)):
        m.cylinder((-12, y, z + 2), r, 24, "x", "gunmetal")
        m.cylinder((-6, y, z + 2), r + 0.8, 4, "x", c)
        m.cylinder((5, y, z + 2), r + 0.8, 4, "x", c)
    for y0, y1, z, h, c in ((-12, 6, 4, 14, "ochre2"), (14, 36, 4, 11, "blue2"), (-38, -20, 24, 12, "red2"), (-14, 4, 24, 13, "ivory2"), (10, 24, 44, 5, "red2")):
        m.box(-11, y0, z, 11, y1, z + h, c)
        m.box(-11, (y0 + y1) / 2 - 1, z, 11, (y0 + y1) / 2 + 1, z + h + 0.6, "bark2")
    m.cylinder((0, -40, 47), 5, 42, "y", "steel")                              # a landing leg, and a fan
    m.cylinder((0, -38, 47), 6, 6, "y", "hazard")
    rod(m, 0, 33, 9, 44, 47, "gunmetal2")
    rod(m, 0, 33, 3, 47, 49, "copper")
    return m


def bike():
    """A jet bike, won at cards, up on the stand. Two seats, one mirror."""
    m = model(46, 96, 42)
    m.box(-15, -16, 0, 15, 16, 3, "gunmetal2")
    for y in (-10, 8):
        m.box(-3, y, 3, 3, y + 4, 11, "steel2")
    m.cylinder((0, -40, 16), 7, 36, "y", "gunmetal2")                          # the engine, aft
    m.cylinder((0, -42, 16), 7.8, 5, "y", "copper")
    m.cylinder((0, -43, 16), 5, 2, "y", "fire_orange")
    m.ellipsoid((0, 12, 18), (8, 30, 7), "rusty")
    m.ellipsoid((0, 14, 21), (4, 27, 6), "ivory")
    cushion(m, -6, -22, 6, 4, 22, 27, "bark", r=3)
    for s in (-1, 1):
        m.box(s * 13 - 3, -34, 12, s * 13 + 3, -8, 18, "teal2")                # vanes
        m.box(s * 9 - 4, -28, 14, s * 9 + 4, -20, 16, "steel2")
        line3(m, (s * 3, 16, 25), (s * 12, 9, 31), "steel", r=1)
        m.box(s * 13 - 3, 7, 30, s * 13 + 3, 10, 33, "dark")
        m.box(s * 10 - 1.5, 26, 12, s * 10 + 1.5, 44, 16, "steel2")
    m.box(-4, 37, 18, 4, 41, 22, "lamp_amber")
    return m


def fish(m, x, y, z, mat="steel", s=1):
    m.ellipsoid((x, y, z), (5, 2.2, 1.8), mat)
    for k in range(3):
        m.box(x + s * (5 + k) - 0.5, y - 1 - k * 0.6, z - 0.5, x + s * (5 + k) + 0.5, y + 1 + k * 0.6, z + 0.6, mat)
    m.box(x - s * 3, y - 1.5, z + 1, x - s * 3 + 0.8, y - 0.7, z + 2, "dark")


def fryer():
    """Two vats and a heated window. The board has said "cod off" for a year."""
    m = model(168, 46, 74)
    m.box(-80, -16, 0, 80, 8, 20, "ivory")
    for k in range(20):
        front(m, -80 + k * 8, -77 + k * 8, 3, 13, "teal2")
    m.box(-81, -17, 18, 81, 9, 21, "steel")
    for x in (-58, -28):
        m.box(x - 12, -11, 20, x + 12, 4, 21.4, "gunmetal2")
        m.box(x - 10, -9, 20, x + 10, 2, 21.8, "ochre")
        rnd = np.random.RandomState(x + 90)
        for _ in range(14):
            a, b = rnd.uniform(-9, 7), rnd.uniform(-8, 0)
            m.box(x + a, b, 21, x + a + 3, b + 1.2, 23, "gold2")
        line3(m, (x + 8, 2, 23), (x + 14, 8, 33), "steel", r=1)
    m.box(-8, -12, 21, 36, 6, 36, "aqua")                                      # the window, and what is in it
    m.box(-9, -13, 34, 37, 7, 37, "steel2")
    for k in range(4):
        m.ellipsoid((-1 + k * 10, -9, 25), (4.4, 3, 2.4), "ochre2")
    m.box(-6, -12, 31, 34, -11, 33, "fire_orange")
    for k, c in enumerate(("red2", "ochre", "ivory", "bark2")):
        rod(m, 46 + k * 7, -8, 2.2, 21, 28, c)
        rod(m, 46 + k * 7, -8, 0.9, 28, 31, c)
    m.box(50, -2, 21, 74, 6, 27, "ivory2")                                     # yesterday's news, for wrapping
    m.box(-80, 14, 0, 80, 18, 62, "ivory2")
    m.box(-62, 12, 38, 62, 15, 62, "umbra_black2")
    for r in range(4):
        for x0, w in ((-56, 26), (-24, 8), (4, 30), (42, 10)):
            front(m, x0, x0 + w - (r * 5 % 7), 57 - r * 5, 58 - r * 5, "ivory" if r != 1 else "red2", proud=1)
    m.box(-34, 11, 63, 34, 15, 72, "teal2")
    m.ellipsoid((-4, 9, 68), (16, 2, 4), "ochre")
    for k in range(6):
        m.box(11 + k, 9, 67 - k * 0.7, 12 + k, 11, 69 + k * 0.7, "ochre")
    return m


def ice():
    """What the manifest says is aboard, on ice, for anyone who asks."""
    m = model(96, 52, 34)
    m.box(-44, -20, 0, 44, 20, 15, "steel2")
    m.box(-45, -21, 13, 45, 21, 17, "ivory")
    X, Y = K.xy(m)
    n = np.random.RandomState(4).rand(m.sx, m.sy)
    q = (np.abs(X) < 42) & (np.abs(Y) < 18)
    m.g[q, 16:18] = M["ivory2"]
    m.g[q & (n > 0.5), 18] = M["aqua"]
    m.g[q & (n > 0.8), 18:20] = M["ivory"]
    for r in range(3):
        for k in range(5):
            fish(m, -33 + k * 16 + r % 2 * 3, -11 + r * 11, 20, ("steel", "neon_pink2", "steel2")[r], 1 if r % 2 else -1)
    m.ellipsoid((32, 0, 20), (9, 9, 2.4), "bark")                              # the namesake, flat and unimpressed
    m.ellipsoid((29, -3, 22.4), (1.4, 1.4, 1), "ochre")
    m.ellipsoid((29, 2, 22.4), (1.4, 1.4, 1), "ochre")
    return m


def booth():
    """Two benches and a table that has heard every plan twice."""
    m = model(118, 78, 34)
    for s in (-1, 1):
        x = s * 42
        m.box(x - 11, -30, 0, x + 11, 30, 8, "bark2")
        cushion(m, x - 11, -30, x + 11, 30, 8, 12, "red2", r=2)
        m.box(x + (7 if s > 0 else -11), -31, 8, x + (11 if s > 0 else -7), 31, 27, "red2")
        m.box(x + (7 if s > 0 else -11), -31, 27, x + (11 if s > 0 else -7), 31, 29, "ivory")
    table(m, -22, -26, 22, 26, 18, "ivory", "steel2", "teal2", 2)
    for x, y in ((-13, -12), (13, 12), (-13, 13)):
        m.box(x - 6, y - 4, 18, x + 6, y + 4, 19, "ivory2")
        for k in range(5):
            m.box(x - 5 + k * 2, y - 3 + k % 3, 19, x - 4 + k * 2, y + 1 + k % 3, 21, "gold2")
        m.ellipsoid((x, y + 1, 21), (4, 2, 1.6), "ochre2")
    mug(m, 13, -13, 18, "ivory")
    rod(m, 0, 0, 1.8, 18, 25, "red2")
    rod(m, 3, 4, 1.6, 18, 23, "bark2")
    m.box(-4, -8, 18, 4, -4, 18.8, "corv_navy")                                # cards, dealt but not mentioned
    return m


def drive():
    """The engine, and the parts of three others that make it go like that."""
    m = model(132, 72, 62)
    m.box(-60, -24, 0, 60, 26, 6, "gunmetal2")
    m.cylinder((-52, 2, 28), 20, 104, "x", "gunmetal")
    for x, c in ((-52, "copper"), (-30, "steel2"), (-8, "copper"), (14, "teal2"), (36, "copper"), (50, "steel2")):
        m.cylinder((x, 2, 28), 21.6, 5, "x", c)
    m.box(-24, -22, 24, -10, -14, 40, "helix_glow")
    m.box(-26, -21, 22, -8, -15, 24, "steel")
    m.box(-26, -21, 40, -8, -15, 42, "steel")
    for a, b, c in (((-44, -16, 38), (4, -20, 44), "red2"), ((4, -20, 44), (44, -14, 36), "red2"), ((-48, -10, 44), (20, -8, 50), "ochre"), ((22, -18, 14), (50, -20, 24), "copper"),
                    ((-46, -20, 14), (-20, -22, 10), "copper")):
        line3(m, a, b, c, r=1.8)
    m.box(20, -20, 24, 34, -16, 34, "hazard")                                   # a patch, and the patch on the patch
    m.box(24, -21, 22, 31, -17, 28, "ivory2")
    for z in range(3):
        m.box(40, -26, 6 + z * 0, 52, -20, 14, "red2")
    line3(m, (28, -27, 7), (44, -29, 7), "steel", r=1.2)
    rod(m, 2, 2, 5, 46, 58, "gunmetal2")
    rod(m, 2, 2, 6, 55, 57, "copper")
    return m


def trap():
    """A plate of the deck, tipped back. There is no hold under there."""
    m = model(80, 74, 40)
    m.box(-34, -30, 0, 34, 24, 3, "gunmetal2")
    m.box(-30, -26, 0, 30, 20, 3.2, "empty")
    m.box(-30, -26, 0, 30, 20, 1, "umbra_black2")
    for x, y, c in ((-18, -14, "wood_warm"), (4, -14, "wood_warm2"), (-18, 6, "wood_warm2"), (6, 7, "wood_warm")):
        crate(m, x - 9, y - 8, x + 10, y + 8, 0, 3, c)
    m.box(-22, 3, 3, -14, 8, 5, "neon_pink2")
    m.box(16, -20, 1, 28, -10, 5, "gold")
    for k in range(30):                                                       # the lid, on its hinge
        m.box(-32, 22 + k * 0.3, 3 + k, 32, 25 + k * 0.3, 4 + k, "hazard" if k in (0, 1, 28, 29) else "hdeck2")
    line3(m, (31, 0, 3), (31, 28, 24), "steel", r=1)
    return m


PIECES = {
    "margrave": {"piano": piano, "band": band, "supper": supper, "mirror": mirror, "candles": candles, "tailor": tailor, "shell": shell, "drone": drone, "gun": gun, "shells": shells,
                 "well": lambda: well("gold2", "corv_navy", "lamp_blue"), "part": lambda: part("corv_navy", "gunmetal2", "gold2"),
                 **cots(CRV, ("bark", "ivory", "corv_navy", "gold2", None, 6), ("bark", "ivory", "red2", "gold2", book, 5))},
    "turbot": {"fryer": fryer, "ice": ice, "booth": booth, "drive": drive, "trap": trap, "gate": gate, "gun": prong_gun, "rail": rail, "tank": lobsters,
               "spuds": spuds, "pots": pots, "spares": spares, "bike": bike, "scope": scope, "porch": porch, "smoker": smoker, "cells": cells,
               "well": lambda: well("rusty", "ivory2", "lamp_amber"), "part": lambda: part("ivory2", "teal2", "rusty"),
               **cots(TID, ("wood_warm2", "ivory2", "teal2", "ivory", None, 6), ("wood_warm2", "ivory2", "rusty", "ochre", bear, 7))},
}
DECKS = {"margrave": margrave_deck, "turbot": turbot_deck}
