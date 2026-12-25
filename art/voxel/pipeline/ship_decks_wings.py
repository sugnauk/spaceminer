"""Galaxy at Large: the hand-drawn decks of the four ships in fine_wings.py
(vx_sk_<ship>_*). Same rules as ship_decks_large.py; plans in
godot/src/stations/ship_decks_wings.gd. The rooms run out into the wings, as
far as the hull is thick enough to stand up in.

| Ship | What she is | Her own pieces |
|---|---|---|
| sirocco | a picnic, indoors | hamper (on its rug), horn (a gramophone), cooler, cot |
| scythe | the court that shares out the prize | court, scales, dock, haul, hooks, plates, reactor, table, cots |
| katar | a knife thrower's practice room | wheel, knives, cot |
| glaive | a barber's | chair, mirror, pole, cot |

Each has a porch too: a lit frame that sets her doors off from the walls.
"""
import math

from ship_decks_cut import facets
from ship_decks_kit import (HAL, K, M, WAR, barrel, bench, bottles, bridge, chair, cot, cushion, deck, frame, front, grain, grinder, hold, jars, lantern,
                            leaves, line3, model, mug, np, plate, rod, rug, stool, table, toolwall, vice)

SHAPES = {
    "sirocco": (11, [("nose", 2, 4), ("bridge", 3, 3), ("hab", 2, 1), ("hab", 3, 0), ("cargo", 3, 2)]),
    "scythe": (15, [("nose", 2, 6), ("bridge", 3, 5), ("hab", 2, 5), ("hab", 5, 6), ("crew", 1, 5), ("crew", 1, 4), ("crew", 3, 0), ("workdeck", 3, 0),
                    ("cargo", 1, 0), ("cargo", 1, 1), ("cargo", 1, 2)]),
    "katar": (11, [("nose", 2, 4), ("bridge", 3, 4), ("hab", 1, 2), ("hab", 5, 0), ("cargo", 3, 0)]),
    "glaive": (9, [("nose", 2, 3), ("bridge", 3, 3), ("hab", 1, 2), ("hab", 1, 1), ("hab", 4, 0), ("cargo", 3, 1)]),
}


def both(at, kind):
    """All the rooms of a kind as one: a room that widens in steps."""
    q = at[kind].copy()
    for k in at:
        if k != kind and k.rstrip("0123456789") == kind:
            q |= at[k]
    return q


# ================================================================ the Sirocco


def sirocco_deck():
    """Parquet laid in a herringbone, a lawn of a carpet under the picnic."""
    d, at, _ = deck(SHAPES["sirocco"], "wood_warm2")
    bridge(d, at, "bark2", "wood_warm", "brass", "fan")
    h = both(at, "hab")
    d.put(h, "wood_warm")
    v = np.where(np.floor(d.X * 1.5) % 2 == 0, d.Y + d.X, d.Y - d.X)            # herringbone
    d.put(h & (np.mod(v, 0.3) < 0.15), "wood_warm2")
    d.put(h & (np.mod(v, 0.15) < 0.028), "bark")
    d.put(h & (np.mod(d.X * 1.5, 1) < 0.04), "bark")
    frame(d, 0.12, 7.1, 10.88, 9.9, 0.06, "brass")
    lawn = d.area(0.7, 7.3, 4.3, 9.75, 0.7)
    n = grain(d, 411)
    d.put(lawn, "ter_moss", 1)
    d.put(lawn & (n > 0.7), "ter_grass1", 1)
    d.put(lawn & (n > 0.985), "ivory", 1)
    hold(d, both(at, "cargo"), 10, 13, ((2, 12, 1, 1), (8, 12, 1, 1)), "bark2", "dark", "brass", 7)
    d.put(d.area(5.42, 5, 5.58, 13) & ~h, "brass")
    return d


def hamper():
    """The rug, the hamper, and lunch for one more than there are seats."""
    m = model(100, 70, 32)
    X, Y = K.xy(m)
    q = (np.abs(X) < 45) & (np.abs(Y) < 31)
    m.g[q, 0:1] = M["ivory"]
    m.g[q & ((np.floor(X / 6) % 2 == 0) ^ (np.floor(Y / 6) % 2 == 0)), 0:1] = M["red2"]
    m.g[q & (np.floor(X / 6) % 2 == 0) & (np.floor(Y / 6) % 2 == 0), 0:1] = M["red_dark"]
    m.g[(np.abs(X) < 47) & (np.abs(Y) < 31) & (np.abs(X) > 45) & (np.floor(Y) % 3 == 0), 0:1] = M["ivory2"]
    m.box(8, 6, 1, 36, 24, 13, "ochre2")                                        # the hamper, lid up
    for z in range(2, 13, 2):
        front(m, 8, 36, z, z, "wood_warm")
    m.box(8, 22, 13, 36, 25, 27, "ochre2")
    m.box(10, 21, 15, 34, 23, 25, "red2")
    m.box(10, 8, 11, 34, 22, 13, "ivory")
    for x, c in ((13, "teal2"), (18, "red2"), (31, "atlas_green")):
        rod(m, x, 15, 2, 12, 20, c)
        rod(m, x, 15, 1, 20, 23, "brass")
    m.box(21, 10, 13, 28, 19, 16, "f_crust")
    for x, y, c in ((-30, 12, "f_tomato"), (-12, -6, "f_butter"), (14, -14, "f_berry"), (-28, -18, "f_herb")):
        plate(m, x, y, 1, c)
    for x, y in ((-20, 2), (2, -20), (28, -4)):
        mug(m, x, y, 1, "ivory2")
    rod(m, -4, 14, 9, 1, 3, "wood_warm")                                         # a cake, one slice gone
    rod(m, -4, 14, 7, 3, 9, "f_cream")
    rod(m, -4, 14, 7.2, 5, 6, "f_berry")
    m.box(-3, 5, 3, 4, 13, 10, "empty")
    return m


def horn():
    """A gramophone on a cabinet of records: the horn is off a ship."""
    m = model(56, 40, 62)
    m.box(-22, -10, 0, 22, 12, 20, "wood_warm2")
    m.box(-23, -11, 19, 23, 13, 21, "brass")
    for k in range(17):
        front(m, -20 + k * 2, -20 + k * 2, 3, 15, ("red2", "ivory", "dark", "teal2", "ochre")[k * 3 % 5])
    rod(m, -6, 0, 10, 21, 24, "dark")
    rod(m, -6, 0, 3, 24, 25, "red2")
    line3(m, (10, 6, 22), (12, 4, 38), "brass", r=1.4)
    for k in range(18):
        t = k / 17.0
        rod(m, 10 - t * 8, 3 - t * 7, 2 + 13 * t ** 1.8, 36 + k, 37 + k, "brass" if k < 16 else "gold2")
    rod(m, 2, -4, 12.5, 52, 54, "red2")
    rod(m, 3, -3, 4, 50, 54, "dark")
    return m


def cooler():
    """Champagne on ice, and a shelf of cups she would rather you noticed."""
    m = model(92, 26, 56)
    bench(m, -43, -8, 43, 9, 17, "wood_warm", "bark2", "wood_warm2")
    m.box(-43, 9, 17, 43, 11, 52, "red2")
    m.box(-43, 8, 50, 43, 12, 53, "brass")
    m.box(-40, 5, 32, 40, 10, 34, "brass")
    for x, h, r in ((-33, 12, 3), (-21, 9, 2.4), (-9, 14, 3.4), (5, 9, 2.4), (18, 11, 3), (31, 13, 3)):
        rod(m, x, 7, r, 34, 35, "bark2")
        rod(m, x, 7, 0.9, 35, 34 + h * 0.45, "gold")
        rod(m, x, 7, r, 34 + h * 0.45, 34 + h, "gold")
        rod(m, x, 7, r - 1, 33 + h, 34 + h, "gold2")
    rod(m, -26, 0, 8, 17, 27, "steel")
    rod(m, -26, 0, 7, 25, 27, "ice_blue")
    for x, y, c in ((-29, 1, "atlas_green2"), (-23, -1, "atlas_green2")):
        rod(m, x, y, 2, 24, 31, c)
        rod(m, x, y, 1.2, 31, 35, "gold2")
    for k in range(5):
        x = -8 + k * 6
        rod(m, x, 0 + (k % 2) * 3, 0.7, 17, 21, "glass")
        rod(m, x, 0 + (k % 2) * 3, 1.7, 21, 24, "f_honey")
    return m


# ================================================================ the Scythe


def scythe_deck():
    """Boards off other people's decks: no two rooms the same wood, and a
    line on the court's floor that the accused does not step over."""
    d, at, _ = deck(SHAPES["scythe"], "war_gun2")
    n = grain(d, 421)
    bridge(d, at, "war_gun2", "gunmetal2", None)
    h = both(at, "hab")
    d.put(h, "hdeck2")
    d.grate(h & (np.abs(d.X - 7.5) < 0.62) & (d.Y > 7))
    d.put(h & (np.abs(np.abs(d.X - 7.5) - 0.66) < 0.04) & (d.Y > 7), "ivory2")
    d.put(h & (n > 0.97), "rusty")
    c = both(at, "crew")
    d.planks(c, ("bark2", "bark", "wood_warm2"), "dark", 8, "x", 5)
    d.put(c & (np.abs(d.Y - 15.35) < 0.04) & (np.abs(d.X - 7.5) < 3.0), "ivory2")
    rug(d, 5.5, 13.1, 9.5, 15.1, "war_red", "ivory2", 0.12, "ivory2")
    w = at["workdeck"]
    d.put(w, "hdeck")
    d.plates(w, (3, 6, 9, 12), (18.4,), "dark", "hdeck2")
    d.put(w & (n > 0.955), "grime")
    d.put(w & (np.abs(d.Y - 17.9) < 0.05) & (np.mod(d.X, 0.5) < 0.3), "war_red")
    hold(d, both(at, "cargo"), 20, 23, ((0, 20, 2, 1), (13, 20, 2, 1), (1, 21, 2, 1), (12, 21, 2, 1)), "hdeck2", "dark", "war_red", 23)
    return d


def court():
    """The bench: a prow sawn off a freighter, three chairs, a hammer."""
    m = model(140, 44, 60)
    m.box(-60, -4, 0, 60, 10, 24, "bark2")
    m.box(-62, -7, 23, 62, 12, 26, "wood_warm2")
    for x in range(-56, 57, 14):
        front(m, x, x + 10, 4, 19, "bark", proud=1)
        front(m, x + 1, x + 9, 5, 18, "bark2", proud=1)
    front(m, -60, 60, 21, 22, "gold2", proud=2)
    for x, h, c in ((-34, 44, "war_red"), (0, 54, "ivory2"), (34, 44, "war_red")):
        m.box(x - 9, 14, 0, x + 9, 19, h, "bark")
        m.box(x - 7, 13, 14, x + 7, 15, h - 3, c)
        rod(m, x - 9, 16, 1.8, h, h + 3, "gold")
        rod(m, x + 9, 16, 1.8, h, h + 3, "gold")
    m.ellipsoid((0, 4, 30), (4, 4, 4.4), "ivory")                                # whoever chaired it last
    for s in (-1, 1):
        m.box(s * 1.6 - 0.8, -0.6, 29, s * 1.6 + 0.8, 1.5, 31, "dark")
    m.box(-22, 0, 26, -14, 3, 29, "wood_warm")
    m.cylinder((-24, 1.5, 28), 2.6, 7, "x", "gunmetal")
    m.box(16, -3, 26, 34, 8, 28, "ivory2")
    m.box(24, -3, 28, 25, 8, 28.6, "bark2")
    lantern(m, -48, 2, 26)
    lantern(m, 48, 2, 26)
    return m


def scales():
    """Every share is weighed twice, by two people who do not like each other."""
    m = model(92, 40, 64)
    rod(m, 0, 0, 11, 0, 4, "bark2")
    rod(m, 0, 0, 9, 4, 6, "gold2")
    rod(m, 0, 0, 2.2, 6, 50, "gold")
    rod(m, 0, 0, 3.4, 48, 52, "gold2")
    line3(m, (-34, 0, 45), (34, 0, 53), "gold", r=1.6)
    for x, z, heap in ((-34, 45, 9), (34, 53, 4)):
        for s in (-1, 1):
            line3(m, (x, 0, z), (x + s * 9, 0, z - 26), "gold2", r=0.6)
        line3(m, (x, 0, z), (x, -9, z - 26), "gold2", r=0.6)
        rod(m, x, 0, 11, z - 28, z - 26, "gold")
        for k in range(heap):
            m.ellipsoid((x + (k * 5) % 13 - 6, (k * 7) % 11 - 5, z - 24 + k % 3), (2.4, 2.4, 1.6), ("gold", "gold2", "ivory", "lamp_red", "teal")[k % 5])
    return m


def dock():
    """Where the accused stands. The rail is worn on the inside."""
    m = model(48, 40, 30)
    m.box(-19, -14, 0, 19, 14, 4, "bark")
    for x in (-19, 16):
        m.box(x, -14, 4, x + 3, 14, 20, "bark2")
        m.box(x - 0.6, -15, 20, x + 3.6, 15, 23, "wood_warm2")
    m.box(-19, -14, 4, 19, -11, 20, "bark2")
    m.box(-20, -15, 20, 20, -10, 23, "wood_warm2")
    for x in range(-14, 15, 7):
        front(m, x, x + 1, 7, 17, "gold2", proud=1)
    return m


def haul():
    """This week's prize, before the lawyers."""
    m = model(100, 52, 48)
    for x0, y0, x1, y1, z, h, c in ((-44, 0, -20, 20, 0, 20, "ochre2"), (-16, 4, 8, 22, 0, 16, "atlas_green"), (12, 0, 42, 20, 0, 22, "corv_navy2")):
        m.box(x0, y0, z, x1, y1, z + h, c)
        front(m, x0, x1, z + h - 3, z + h - 2, "steel2", proud=1)
        front(m, (x0 + x1) // 2 - 2, (x0 + x1) // 2 + 2, z + h - 9, z + h - 5, "gold2", proud=1)
    m.box(-12, 8, 16, 5, 20, 28, "helix_white")
    front(m, -9, 2, 20, 21, "helix_cyan", proud=1)
    m.box(-36, -18, 0, -8, -4, 10, "bark")                                      # a chest that would not shut
    for k in range(26):
        m.ellipsoid((-34 + (k * 7) % 25, -16 + (k * 5) % 11, 10 + (k * 3) % 4), (2, 2, 1.6), ("gold", "gold2", "gold", "lamp_red", "ivory", "teal")[k % 6])
    m.box(-37, -5, 9, -7, -2, 22, "bark2")
    m.box(-37, -6, 20, -7, -2, 22, "gold2")
    line3(m, (18, -14, 1), (40, -6, 1), "gold2", r=1.4)
    rod(m, 26, 9, 5, 22, 25, "gold")
    rod(m, 26, 9, 2, 25, 36, "gold")
    rod(m, 26, 9, 6, 36, 42, "gold2")
    cushion(m, 14, -18, 30, -4, 0, 6, "war_red")
    return m


def hooks():
    """Boarding hooks on their wall, each with a coil and somebody's initials."""
    m = model(108, 24, 56)
    m.box(-50, 6, 0, 50, 10, 52, "gunmetal2")
    m.box(-51, 4, 50, 51, 11, 54, "ivory2")
    for k in range(6):
        x = -41 + k * 16.5
        c = ("rusty", "olive2", "war_red", "fabric_oat", "blue2", "ochre2")[k]
        line3(m, (x, 3, 6), (x, 3, 40), "steel2", r=1.0)
        for s in (-1, 1):
            line3(m, (x, 3, 44), (x + s * 5, 3, 41), "steel", r=1.0)
            line3(m, (x + s * 5, 3, 41), (x + s * 5, 3, 36), "steel", r=0.9)
        gx, gy, gz = m._grid()
        r = np.hypot(gx - x, gz - 18)
        m.fill((r < 6.4) & (r > 3) & (gy > -1) & (gy < 3), c)
    m.box(-50, -8, 0, 50, 6, 3, "bark2")
    for x in (-30, 6, 34):
        m.box(x - 8, -6, 3, x + 8, 3, 9, "gunmetal")
        front(m, x - 5, x + 5, 5, 6, "lamp_red_dim", proud=1)
    return m


def plates():
    """The paint shop: she is black because black hides the last ship's name."""
    m = model(108, 40, 50)
    m.box(-48, 8, 0, 48, 13, 44, "war_gun2")
    m.box(-44, 6, 6, 44, 9, 40, "steel2")
    for k, c in enumerate(("ochre", "helix_white", "atlas_green", "corv_navy")):       # names, half painted over
        x = -40 + k * 21
        front(m, x, x + 17, 12, 36, c, proud=1)
        front(m, x + 3, x + 14, 22, 26, "dark", proud=1)
        front(m, x, x + 5 + k * 4, 12, 36, "umbra_black", proud=1)
    for k, c in enumerate(("umbra_black", "umbra_black", "ivory", "war_red")):
        rod(m, -32 + k * 14, -6, 5, 0, 10, "steel2")
        rod(m, -32 + k * 14, -6, 4, 9, 10.6, c)
    m.box(26, -14, 0, 44, 2, 14, "gunmetal")
    rod(m, 35, -6, 5, 14, 22, "rusty")
    line3(m, (35, -10, 20), (20, -14, 2), "dark", r=1.2)
    return m


def reactor():
    """Three ships' power plants, holding hands."""
    m = model(100, 58, 50)
    m.box(-44, -20, 0, 44, 22, 6, "gunmetal2")
    for x, c, r in ((-28, "rusty", 13), (2, "gunmetal", 15), (30, "olive2", 12)):
        rod(m, x, 2, r, 6, 34, c)
        for z in (10, 20, 30):
            rod(m, x, 2, r + 1.2, z, z + 2, "steel2")
        rod(m, x, 2, r - 4, 33, 36, "ember")
        rod(m, x, 2, r - 7, 35, 37, "fire_orange")
    line3(m, (-28, -10, 14), (2, -13, 14), "copper", r=2)
    line3(m, (2, -13, 24), (30, -9, 24), "copper", r=2)
    line3(m, (-28, 2, 38), (2, 2, 40), "steel2", r=2)
    line3(m, (2, 2, 40), (30, 2, 38), "steel2", r=2)
    for x in (-40, 40):
        m.box(x - 3, -20, 6, x + 3, -14, 22, "war_red")
        front(m, x - 1, x + 1, 14, 18, "lamp_amber", proud=1)
    return m


def messtable():
    """A cargo door with legs."""
    m = model(92, 66, 34)
    table(m, -30, -12, 30, 12, 16, "steel2", "gunmetal2", "ochre2")
    X, Y = K.xy(m)
    m.g[(np.abs(X) < 28) & (np.abs(Y) < 10) & (np.mod(X + Y, 12) < 3) & (np.abs(X) > 20), 15] = M["hazard"]
    for x, y, f in ((-17, -23, 2), (17, -23, 2), (-17, 23, 0), (17, 23, 0)):
        chair(m, x, y, ("war_red", "olive2")[(x > 0) ^ (y > 0)], f, 10)
    for x, y, c in ((-18, 4, "f_roast"), (6, -5, "f_chili"), (19, 4, "f_toast")):
        plate(m, x, y, 16, c, "steel")
    for x, y in ((-6, 5), (-22, -5), (12, 6)):
        mug(m, x, y, 16, "rusty")
    return m


# ================================================================ the split fighters


def katar_deck():
    """Bare plate, a lit seam each side where the wings part from the ship,
    and a throwing line with toe marks in it."""
    d, at, _ = deck(SHAPES["katar"], "floor2")
    bridge(d, at, "floor2", "umbra_black", "war_red2")
    h = both(at, "hab")
    facets(d, h, ("floor3", "floor2"), "umbra_black")
    lane = d.area(2.6, 6.2, 8.4, 9.8, 0.1)
    d.put(lane, "bark2")
    d.planks(lane, ("bark", "bark2"), "dark", 7, "x", 9)
    frame(d, 2.6, 6.2, 8.4, 9.8, 0.06, "war_red2")
    d.put(lane & (np.abs(d.Y - 9.3) < 0.05), "ivory2")
    rnd = np.random.RandomState(3)
    for k in range(9):
        x = 4 + rnd.rand() * 3
        d.put(lane & (np.hypot((d.X - x) * 2.2, d.Y - 9.46) < 0.1), "bark2")
    c = at["cargo"]
    hold(d, c, 11, 14, ((0, 13, 1, 1), (10, 13, 1, 1)), "floor", "umbra_black", "war_red", 41)
    seams(d, h | c, (2.0, 9.0), 6)
    return d


def seams(d, q, xs, y0):
    """Where the wing comes away: a joint in the floor, hazard paint beside it."""
    for x in xs:
        d.put(q & (np.abs(d.X - x) < 0.2) & (d.Y > y0) & (np.mod(d.X * 3 + d.Y * 3, 1) < 0.5), "hazard")
        d.put(q & (np.abs(d.X - x) < 0.2) & (d.Y > y0) & (np.mod(d.X * 3 + d.Y * 3, 1) >= 0.5), "hazard_k")
        d.put(q & (np.abs(d.X - x) < 0.05) & (d.Y > y0), "lamp_red_dim")


def wheel():
    """The target: it turns. The outline of the volunteer is painted on."""
    m = model(84, 26, 74)
    for s in (-1, 1):
        line3(m, (s * 30, 6, 0), (s * 6, 6, 40), "gunmetal", r=2.4)
    m.box(-34, 2, 0, 34, 12, 4, "gunmetal2")
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gz - 40)
    disc = (gy > 0) & (gy < 4)
    for q, c in ((31, "bark2"), (29, "ivory2"), (23, "war_red"), (16, "ivory2"), (9, "war_red")):
        m.fill((r < q) & disc, c)
    m.fill((r < 32) & (r > 29.4) & (gy > -1) & (gy < 5), "steel2")
    body = (np.hypot(gx, gz - 57) < 5) | ((np.abs(gx) < 6) & (np.abs(gz - 42) < 10)) | ((np.abs(gz - 49 - np.abs(gx) * 0.5) < 2.4) & (np.abs(gx) < 20)) | ((np.abs(np.abs(gx) - 3 - (32 - gz) * 0.35) < 2.4) & (gz < 33) & (gz > 16))
    m.fill(body & (gy > -0.6) & (gy <= 1), "dark")
    for x, z in ((-12, 58), (11, 60), (-14, 38), (13, 42), (-10, 24), (0, 25), (9, 30), (2, 66)):       # near, and never nearer
        line3(m, (x, 0, z), (x + 0.5, -7, z + 0.5), "steel", r=0.8)
        line3(m, (x + 0.5, -7, z + 0.5), (x + 1, -11, z + 1), "war_red", r=1.2)
    return m


def knives():
    """By weight, not by size. The empty clip is the one she carries."""
    m = model(92, 24, 54)
    m.box(-43, 6, 0, 43, 11, 50, "gunmetal2")
    m.box(-44, 4, 48, 44, 12, 51, "war_red")
    for t, (z, ln) in enumerate(((34, 11), (18, 9), (4, 8))):
        m.box(-41, 3, z - 2, 41, 7, z, "steel2")
        for k in range(11):
            if t == 1 and k == 6:
                continue
            x = -36 + k * 7.2
            front(m, x, x, z, z + ln, "steel", proud=2)
            front(m, x - 1, x + 1, z + ln - 4, z + ln, ("war_red", "ochre2", "umbra_black")[(k + t) % 3], proud=2)
    return m


def glaive_deck():
    """Black and white tile as every barber has; swept, mostly."""
    d, at, _ = deck(SHAPES["glaive"], "floor2")
    bridge(d, at, "floor2", "umbra_black", "war_red2")
    h = both(at, "hab")
    d.put(h, "ivory2")
    d.put(h & ((d.u // 16 + d.v // 16) % 2 == 0), "umbra_black")
    d.put(h & ((d.u % 16 == 0) | (d.v % 16 == 0)), "floor3")
    n = grain(d, 431)
    for x, y, c in ((4.5, 8.9, "bark"), (4.1, 9.2, "rusty"), (5.0, 8.6, "bark2")):      # this morning's
        d.put(h & (np.hypot(d.X - x, d.Y - y) < 0.4) & (n > 0.9), c)
    hold(d, at["cargo"], 11, 14, ((1, 13, 1, 1), (7, 13, 1, 1)), "floor", "umbra_black", "war_red", 43)
    for x in (0.55, 8.45):                                                      # the drum her blades turn on comes up through the floor
        d.put(h & d.ring(x, 7.7, 0, 0.42), "gunmetal2")
        d.put(h & d.ring(x, 7.7, 0.3, 0.42) & (np.mod(np.degrees(np.arctan2(d.Y - 7.7, d.X - x)), 40) < 20), "hazard")
    return d


def barberchair():
    """An ejector seat with the pin in. He asks if you want anything off the top."""
    m = model(52, 60, 50)
    rod(m, 0, 0, 13, 0, 2, "steel2")
    rod(m, 0, 0, 4, 2, 13, "steel")
    m.box(-11, -9, 13, 11, 10, 17, "gunmetal")
    cushion(m, -10, -9, 10, 9, 16, 20, "war_red", r=2)
    m.box(-10, 8, 17, 10, 13, 42, "war_red2")
    m.box(-7, 7, 38, 7, 12, 46, "ivory2")
    for s in (-1, 1):
        m.box(s * 13 - 2, -8, 20, s * 13 + 2, 9, 24, "steel")
        m.box(s * 13 - 1, 4, 13, s * 13 + 1, 6, 21, "steel2")
    m.box(-7, -18, 5, 7, -12, 7, "steel2")
    line3(m, (0, -14, 6), (0, -6, 13), "steel", r=1.2)
    m.box(-13, -10, 20, -11, 2, 21, "ivory")
    return m


def mirror():
    """A mirror with lamps round it, combs in blue water, and a price list."""
    m = model(124, 26, 62)
    m.box(-58, -7, 14, 58, 10, 18, "ivory2")
    m.box(-56, -4, 0, 56, 10, 14, "umbra_black")
    for x in range(-52, 53, 21):
        front(m, x, x + 16, 3, 11, "war_gun", proud=1)
        front(m, x + 6, x + 10, 7, 8, "steel", proud=2)
    m.box(-58, 9, 18, 58, 12, 58, "war_red2")
    for x0, x1 in ((-50, -6), (4, 48)):
        m.box(x0, 8, 24, x1, 10, 54, "steel2")
        m.box(x0 + 2, 7, 26, x1 - 2, 9, 52, "glass")
        for k in range(8):                                                      # light sliding over it
            front(m, x0 + 8 + k, x0 + 11 + k, 28 + k * 3, 30 + k * 3, "ice_white")
        for z in range(26, 54, 6):
            for x in (x0, x1 - 2):
                m.box(x, 6, z, x + 2, 9, z + 2, "lamp_white")
    for k, c in enumerate(("blue", "teal", "blue2")):
        rod(m, -44 + k * 9, 1, 2.6, 18, 26, c)
        rod(m, -44 + k * 9, 1, 0.8, 25, 30, "ivory")
    jars(m, 8, 34, 2, 18, 5, 2)
    m.box(38, -4, 18, 50, 3, 20, "ivory")
    m.box(-12, -5, 18, 2, 3, 19, "steel")
    for x in (-9, -5, -1):
        m.box(x - 0.5, -4, 19, x + 0.5, 2, 20, "war_red")
    return m


def pole():
    """Red, white and turning, wherever she lands."""
    m = model(24, 24, 60)
    rod(m, 0, 0, 8, 0, 4, "gunmetal2")
    rod(m, 0, 0, 5, 4, 9, "steel")
    gx, gy, gz = m._grid()
    a = np.arctan2(gy, gx) / math.tau
    r = np.hypot(gx, gy) < 4.6
    s = np.mod(a + gz / 18.0, 1)
    z = (gz > 9) & (gz < 46)
    m.fill(r & z, "ivory")
    m.fill(r & z & (s < 0.33), "red2")
    m.fill(r & z & (s > 0.66), "blue2")
    rod(m, 0, 0, 5.6, 46, 49, "steel")
    m.ellipsoid((0, 0, 52), (4.6, 4.6, 4.6), "lamp_white")
    return m


def novel(m):
    m.box(-2, -10, 14, 6, -3, 15.6, "ochre")


def porch(col, trim, lamp):
    """A frame round a door, two lit posts and a lit lintel: plain to see from across the room."""
    m = model(48, 20, 50)
    for s in (-1, 1):
        x0, x1 = (9, 18) if s > 0 else (-18, -9)
        m.box(x0, -7, 0, x1, 8, 42, col)
        m.box(x0, -8, 0, x1, 9, 5, trim)
        front(m, x0 + 3, x1 - 3, 8, 36, lamp, proud=1)
        m.box(x0 + 3, -5, 42, x1 - 3, 6, 43, lamp)
    m.box(-18, -7, 37, 18, 8, 45, col)
    m.box(-19, -8, 45, 19, 9, 47, trim)
    front(m, -13, 13, 40, 43, lamp, proud=1)
    return m


PIECES = {
    "sirocco": {"porch": lambda: porch("ivory", "brass", "lamp_amber"), "hamper": hamper, "horn": horn, "cooler": cooler, "cot": lambda: cot(HAL, "wood_warm2", "ivory", "red2", "brass", novel, 8)},
    "scythe": {"porch": lambda: porch("ivory2", "war_red", "lamp_amber"), "court": court, "scales": scales, "dock": dock, "haul": haul, "hooks": hooks, "plates": plates, "reactor": reactor, "table": messtable,
               "cot_a": lambda: cot(WAR, "bark2", "fabric_oat", "umbra_black", "ivory2", None, 6), "cot_b": lambda: cot(WAR, "rusty", "ivory2", "olive2", "war_red", novel, 9)},
    "katar": {"porch": lambda: porch("ivory2", "war_red", "aqua"), "wheel": wheel, "knives": knives, "cot": lambda: cot(WAR, "gunmetal", "ivory2", "war_red", "umbra_black", None, 6)},
    "glaive": {"porch": lambda: porch("ivory", "war_red", "aqua"), "chair": barberchair, "mirror": mirror, "pole": pole, "cot": lambda: cot(WAR, "gunmetal", "ivory", "umbra_black", "war_red", novel, 8)},
}
DECKS = {"sirocco": sirocco_deck, "scythe": scythe_deck, "katar": katar_deck, "glaive": glaive_deck}
