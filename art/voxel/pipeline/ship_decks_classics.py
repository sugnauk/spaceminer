"""Galaxy at Large: the hand-drawn decks of the two ships in fine_classics.py
(vx_sk_<ship>_*). Same rules as ship_decks_large.py; plans in
godot/src/stations/ship_decks_classics.gd. Both decks lie inside the outline
of their hull.

| Ship | What she is | Her own pieces |
|---|---|---|
| margrave | a ballroom | piano, band, supper, mirror, candles; tailor, shell, drone, cots |
| turbot | a fish and chip shop, for the look of it | fryer, ice, booth; drive, trap (the hidden hold, open), cots |
"""
import math

from ship_decks_cut import cots, polar
from ship_decks_kit import (K, M, CRV, TID, Deck, bear, bench, book, bottles, bridge, chair, checks, crate, cushion, deck, frame, front, grain, hold, jars,
                            lantern, line3, model, mug, np, plate, rod, rug, table, toolwall, vice)

SHAPES = {
    "margrave": (29, [("nose", 2, 10), ("bridge", 3, 9), ("hab", 3, 8), ("hab", 4, 7), ("hab", 4, 6), ("crew", 3, 5), ("crew", 3, 4),
                      ("workdeck", 4, 3), ("workdeck", 3, 2), ("cargo", 4, 1), ("cargo", 5, 0)]),
    "turbot": (17, [("nose", 2, 5), ("bridge", 3, 5), ("hab", 1, 2), ("hab", 1, 1), ("hab", 4, 0), ("workdeck", 2, 0), ("workdeck", 2, 1),
                    ("cargo", 1, 2), ("cargo", 2, 3)]),
}


# ================================================================ the Margrave


def rooms(at, kind):
    """A room that widens as the hull does: every part of it."""
    return np.logical_or.reduce([q for k, q in at.items() if k.rstrip("23") == kind])


def margrave_deck():
    """A sprung floor laid as one great star, and a carpet nobody may cross in
    boots."""
    d, at, _ = deck(SHAPES["margrave"], "corv_navy")
    n = grain(d, 401)
    bridge(d, at, "corv_navy", "umbra_black2", "gold2")
    h = rooms(at, "hab")
    row = np.floor(d.Y / 0.42)
    d.put(h, "wood_warm2")
    d.put(h & (np.mod(np.floor((d.X + row * 0.42) / 0.84) + row, 2) == 0), "wood_warm")
    d.put(h & (np.mod(d.Y, 0.42) < 0.035), "bark")
    r, a = polar(d, 14.5, 11.3)
    star = r < 2.75 * (0.5 + 0.5 * np.abs(np.abs(np.mod(a, 45) - 22.5) / 22.5) ** 1.6)
    d.put(h & (r < 3.3), "bark")
    d.put(h & (r < 3.15), "ivory2")
    d.put(h & star, "corv_navy")
    d.put(h & star & (np.mod(a + 22.5, 45) < 22.5), "gold2")
    d.put(h & (r < 0.55), "ivory2")
    d.put(h & (r < 0.4), "red2")
    d.put(h & (np.abs(r - 3.22) < 0.04), "gold2")
    for x0, x1 in ((6.25, 10.2), (18.8, 22.75)):
        rug(d, x0, 12.15, x1, 15.6, "red2", "gold2", 0.1)
    c = rooms(at, "crew")
    d.put(c, "corv_navy")
    u, v = np.mod(d.X, 1.0) - 0.5, np.mod(d.Y, 1.0) - 0.5
    d.put(c & (np.abs(u) + np.abs(v) < 0.09), "gold2")
    d.put(c & (np.abs(np.abs(u) + np.abs(v) - 0.5) < 0.025), "blue2")
    rug(d, 11.4, 17.6, 17.6, 21.4, "ivory2", "gold2", 0.2)
    w = rooms(at, "workdeck")
    d.put(w, "floor3")
    d.plates(w, tuple(range(4, 28, 3)), (24.4, 26.8), "dark")
    for x in (13.0, 16.0):                                                      # the shell hoist's rails, aft to the magazine
        d.put(d.area(x - 0.08, 22, x + 0.08, 38), "steel2", 1)
    d.put(w & (n > 0.988), "ivory2")
    hold(d, rooms(at, "cargo"), 29, 38, ((0, 33, 7, 5), (22, 33, 7, 5)), "hdeck2", "dark", "gold2", 403)
    for x in (13.0, 16.0):
        d.put(d.area(x - 0.08, 29, x + 0.08, 38), "steel2", 1)
    return d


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
    """Checked tiles in the shop, boards behind the counter, and a square of
    deck in the back that sounds hollow."""
    d, at, _ = deck(SHAPES["turbot"], "wood_warm2")
    n = grain(d, 411)
    bridge(d, at, "teal2", "atlas_green2", "ivory2")
    h = rooms(at, "hab")
    k = 0.5
    t = (np.floor(d.X / k) + np.floor(d.Y / k)) % 2 == 0
    d.put(h, "ivory2")
    d.put(h & t, "teal2")
    d.put(h & ((np.mod(d.X, k) < 0.03) | (np.mod(d.Y, k) < 0.03)), "ter_conc")
    d.put(h & (n > 0.985), "ochre2")
    d.put(d.area(9.0, 5, 15, 7.6) & h, "bark")
    d.planks(d.area(9.0, 5, 15, 7.6) & h, ("bark", "wood_warm2"), "bark2", 8, "x", 5)
    w = rooms(at, "workdeck")
    d.put(w, "floor3")
    d.plates(w, (3.5, 8.5, 13.5), (13.0,), "dark")
    d.put(w & (n > 0.98), "rust2")
    d.grate(d.area(1.4, 14.0, 15.6, 14.5), "steel2", "dark", 4)
    hold(d, rooms(at, "cargo"), 15, 18, ((3, 16, 4, 2), (10, 16, 4, 2)), "hdeck2", "dark", "teal2", 413)
    return d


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
    "margrave": {"piano": piano, "band": band, "supper": supper, "mirror": mirror, "candles": candles, "tailor": tailor, "shell": shell, "drone": drone,
                 **cots(CRV, ("bark", "ivory", "corv_navy", "gold2", None, 6), ("bark", "ivory", "red2", "gold2", book, 5))},
    "turbot": {"fryer": fryer, "ice": ice, "booth": booth, "drive": drive, "trap": trap,
               **cots(TID, ("wood_warm2", "ivory2", "teal2", "ivory", None, 6), ("wood_warm2", "ivory2", "rusty", "ochre", bear, 7))},
}
DECKS = {"margrave": margrave_deck, "turbot": turbot_deck}
