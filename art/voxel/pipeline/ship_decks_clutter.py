"""Galaxy at Large: what gathers on any large ship (vx_sk_large_<piece>): the
machines of a workshop and what people leave lying about. A plan sets one down
as `large_<piece>` (godot/src/stations/ship_decks_*.gd); helpers and rules are
in ship_decks_kit.py. What makes a ship herself is never in here.
"""
from ship_decks_kit import (anvil, barrel, bench, books, bottles, boxes, bush, crate, cushion, drillpress, front, grinder, hoist, jars, lantern, lathe, line3, model, mug, np, press, rod, shelves, table, tablesaw, toolwall, trays, vice)


def solo(size, draw, *args, **kw):
    """A machine of the kit standing by itself."""
    def make():
        m = model(*size)
        draw(m, *args, **kw)
        return m
    return make


def boots():
    m = model(44, 22, 18)
    m.box(-20, -7, 0, 20, 8, 1, "bark2")
    for k, c in enumerate(("bark", "umbra_black", "ochre2", "olive2")):
        x = -18 + k * 9.5
        for s in (0, 4):
            m.box(x + s, -5, 1, x + s + 3, 5, 4, c)
            m.box(x + s, 1, 4, x + s + 3, 5, 11 if k != 2 else 7, c)
    return m


def kitbags():
    m = model(62, 40, 26)
    for x, y, a, c in ((-14, 4, 0, "olive"), (10, 6, 0, "red2"), (0, -9, 0, "blue2")):
        m.ellipsoid((x, y, 8), (14, 8, 8), c)
        for k in (-6, 6):
            m.box(x + k - 1, y - 8, 2, x + k + 1, y + 8, 17, "bark2")
        line3(m, (x - 6, y - 2, 16), (x + 6, y - 2, 16), "bark", r=1)
    return m


def plant(kind):
    def make():
        m = model(40, 40, 62)
        pot = ("rust2", "ivory2", "blue2")[kind]
        for z in range(12):
            rod(m, 0, 0, 7 + z * 0.22, z, z + 1, pot)
        rod(m, 0, 0, 8, 11, 12, "ter_dirt2")
        if kind == 0:                                                         # a fig
            line3(m, (0, 0, 12), (2, 1, 34), "bark", r=1.3)
            bush(m, ((2, 1, 40, 12), (-6, -3, 34, 9), (7, 3, 48, 9)), 3)
        elif kind == 1:                                                       # sword leaves
            for k in range(11):
                dx, dy = ((k * 37) % 17) - 8, ((k * 53) % 13) - 6
                line3(m, (dx * 0.3, dy * 0.3, 12), (dx * 1.4, dy * 1.4, 34 + (k * 7) % 16), ("leaf1", "leaf2", "leaf3")[k % 3], r=1.5)
        else:                                                                 # a low, wide one in flower
            bush(m, ((0, 0, 19, 13), (-7, 4, 17, 8), (7, -4, 17, 8)), 7)
            for k in range(9):
                m.ellipsoid(((k * 7) % 21 - 10, (k * 11) % 19 - 9, 26 + k % 3), (1.7, 1.7, 1.7), ("neon_pink", "ivory", "gold")[k % 3])
        return m
    return make


def crates():
    m = model(66, 48, 34)
    crate(m, -30, -4, -4, 20, 0, 15)
    crate(m, 0, -2, 22, 20, 0, 13, "olive", "olive2")
    crate(m, -26, 0, -8, 16, 15, 11, "wood_warm2", "bark2")
    crate(m, -10, -20, 8, -6, 0, 9, "teal2", "gunmetal2")
    boxes(m, ((-6, -18, 9, 4, -8, 10, "ivory2"),))
    return m


def trolley():
    m = model(48, 32, 34)
    m.box(-20, -10, 3, 20, 10, 24, "red2")
    m.box(-21, -11, 24, 21, 11, 26, "umbra_black2")
    for z in (6, 12, 18):
        front(m, -18, 18, z, z + 4, "red", proud=1)
        front(m, -8, 8, z + 2, z + 3, "steel", proud=1)
    for x in (-17, 17):
        for y in (-7, 7):
            rod(m, x, y, 2.4, 0, 3, "dark")
    trays(m, -18, -2, 26, ("steel", "brass"), 7)
    line3(m, (2, -6, 26.6), (17, -3, 26.6), "steel", r=0.8)
    line3(m, (3, 4, 26.6), (15, 6, 26.6), "ochre", r=1)
    return m


def lamp():
    m = model(34, 34, 60)
    rod(m, 0, 0, 7, 0, 2, "gunmetal2")
    rod(m, 0, 0, 1.2, 2, 42, "brass")
    for z in range(13):
        rod(m, 0, 0, 13 - z * 0.5, 40 + z, 41 + z, "lamp_amber" if z in (0, 1) else "fabric_oat")
    return m


def washing():
    """Somebody's week, drying."""
    m = model(150, 14, 60)
    for x in (-70, 70):
        rod(m, x, 0, 5, 0, 2, "gunmetal2")
        rod(m, x, 0, 1.4, 2, 56, "steel2")
    line3(m, (-70, 0, 54), (70, 0, 54), "ivory2", r=0.6)
    for x, w, h, c in ((-60, 15, 24, "red2"), (-40, 10, 30, "blue2"), (-26, 20, 18, "ivory"), (0, 14, 26, "olive"), (20, 6, 13, "ochre"), (29, 6, 13, "ochre"), (42, 19, 27, "teal2")):
        m.box(x, -1, 54 - h, x + w, 1, 54, c)
        front(m, x + 2, x + 3, 53, 55, "wood_warm", proud=1)
        front(m, x + w - 3, x + w - 2, 53, 55, "wood_warm", proud=1)
        front(m, x, x + w, 54 - h, 55 - h, "ivory2")
    return m


def bookcase():
    m = model(58, 22, 56)
    shelves(m, -26, 26, -6, 9, (4, 17, 30), "wood_warm2", "bark2")
    for i, z in enumerate((4, 17, 30)):
        books(m, -23, 8 + i * 5, -4, 6, z, 30 + i)
    jars(m, 14, 24, 0, 4, 5)
    rod(m, -12, 0, 4, 41, 47, "rust2")
    bush(m, ((-12, 0, 50, 6),), 2)
    return m


def sofa(mat="red2", w=44):
    m = model(w * 2 + 12, 44, 30)
    m.box(-w, -14, 2, w, 14, 8, "bark2")
    cushion(m, -w + 8, -15, 0, 8, 8, 13, mat, r=3)
    cushion(m, 1, -15, w - 8, 8, 8, 13, mat, r=3)
    cushion(m, -w, 7, w, 17, 4, 24, mat, r=4)
    for s in (-1, 1):
        cushion(m, min(s * w, s * (w - 9)), -15, max(s * w, s * (w - 9)), 14, 3, 17, mat, r=3)
    cushion(m, -w + 11, 1, -w + 23, 9, 13, 21, "ochre", r=3)
    m.box(6, -15, 13, 26, 9, 14, "ivory2")
    m.box(8, -15, 13.4, 24, 9, 14, "teal2")
    return m


def drums():
    m = model(58, 44, 32)
    for x, y, c in ((-15, 6, "blue2"), (6, 8, "red2"), (-5, -9, "ochre2")):
        barrel(m, x, y, 9, 25, c, c, 0, "gunmetal2")
        rod(m, x + 3, y - 2, 1.6, 25, 26, "steel")
    m.box(16, -12, 0, 27, -2, 11, "olive")                                    # a jerrycan
    m.box(18, -9, 11, 25, -5, 13, "dark")
    return m


def coil():
    m = model(46, 40, 14)
    gx, gy, gz = m._grid()
    r = np.hypot(gx + 3, gy)
    for k, a in enumerate((16, 15, 13.6)):
        m.fill((r < a) & (r > a - 8) & (gz >= k * 3) & (gz < k * 3 + 3), ("fabric_oat", "fabric_oat2", "fabric_oat")[k])
    line3(m, (10, -8, 2), (20, -16, 1), "fabric_oat2", r=1.4)
    return m


def notice():
    """Rotas, warnings, a lost glove."""
    m = model(52, 8, 48)
    m.box(-24, 0, 18, 24, 3, 46, "wood_warm2")
    m.box(-22, -1, 20, 22, 0, 44, "fabric_oat2")
    for x, z, w, h, c in ((-20, 33, 10, 9, "ivory"), (-8, 31, 7, 11, "ochre"), (2, 35, 12, 7, "ivory"), (-19, 22, 8, 8, "teal2"), (-8, 21, 12, 8, "ivory"), (7, 22, 6, 10, "red2"), (15, 26, 6, 14, "ivory")):
        m.box(x, -2, z, x + w, -1, z + h, c)
        for k in range(2, h - 2, 2):
            if c == "ivory":
                front(m, x + 1.5, x + w - 2, z + k, z + k, "gunmetal")
    return m


def armchair(mat="atlas_green2"):
    m = model(44, 44, 32)
    m.box(-14, -13, 2, 14, 13, 8, "bark2")
    cushion(m, -9, -15, 9, 9, 8, 13, mat, r=3)
    cushion(m, -16, 6, 16, 16, 4, 27, mat, r=5)
    for s in (-1, 1):
        cushion(m, min(s * 16, s * 9), -14, max(s * 16, s * 9), 12, 3, 17, mat, r=3)
    cushion(m, -6, 1, 7, 8, 13, 21, "ochre", r=3)
    return m


def radio():
    m = model(46, 26, 40)
    m.box(-20, -8, 0, 20, 9, 18, "wood_warm2")
    for x in (-18, 1):
        front(m, x, x + 16, 3, 15, "wood_warm", proud=1)
        front(m, x + 7, x + 8, 8, 10, "brass", proud=2)
    m.box(-14, -5, 18, 8, 6, 30, "bark")
    front(m, -12, -1, 20, 28, "fabric_oat2")
    front(m, 1, 6, 24, 28, "lamp_amber")
    front(m, 1, 3, 20, 22, "brass", proud=1)
    line3(m, (6, 4, 30), (16, 5, 40), "steel", r=0.6)
    mug(m, 14, -2, 18, "red2")
    return m


def lounge():
    """A low table, magazines, last night's mugs."""
    m = model(64, 42, 18)
    table(m, -28, -16, 28, 16, 10, "wood_warm", "bark2", "wood_warm2", 5)
    for x, y, c in ((-20, -8, "red2"), (-16, -4, "ivory"), (6, 2, "teal2")):
        m.box(x, y, 10, x + 12, y + 9, 11, c)
        m.box(x + 2, y + 2, 10.4, x + 8, y + 4, 11, "ivory2")
    mug(m, 20, -8, 10, "ochre")
    mug(m, -4, -10, 10)
    return m


def weights():
    m = model(76, 46, 34)
    m.box(-8, -18, 9, 8, 16, 12, "umbra_black")
    for y in (-15, 12):
        m.box(-6, y, 0, 6, y + 2, 9, "steel2")
    for x in (-16, 13):
        m.box(x, 8, 0, x + 3, 11, 26, "steel2")
    m.cylinder((-32, 9, 25), 1.2, 64, "x", "steel")
    for x, c in ((-31, "red2"), (-27, "gunmetal"), (24, "gunmetal"), (28, "red2")):
        m.cylinder((x, 9, 25), 8 if c == "red2" else 6, 3, "x", c)
    m.box(16, -18, 0, 32, -8, 3, "teal2")
    return m


def ladder():
    """Leant on the bulkhead since the last job."""
    m = model(30, 24, 62)
    for x in (-9, 9):
        line3(m, (x, -8, 0), (x, 8, 60), "ochre", r=1.4)
    for k in range(8):
        t = (k + 0.7) / 8.4
        line3(m, (-9, -8 + 16 * t, 60 * t), (9, -8 + 16 * t, 60 * t), "steel", r=1)
    return m


def spares():
    """A rack of boxes, every one labelled, half of them truly."""
    m = model(72, 26, 58)
    shelves(m, -33, 33, -8, 9, (4, 20, 36), "steel2", "gunmetal2")
    cols = ("ochre2", "teal2", "red2", "ivory2", "blue2", "olive")
    for i, z in enumerate((4, 20, 36)):
        x = -30
        k = i
        while x < 24:
            w = 11 + (k * 5) % 7
            m.box(x, -6, z, x + w - 1, 6, z + 7 + (k * 3) % 5, cols[(k * 5 + i) % 6])
            front(m, x + 2, x + w - 4, z + 2, z + 4, "ivory", proud=1)
            x += w + 1
            k += 1
    return m


def broom():
    m = model(34, 20, 46)
    rod(m, 7, -1, 6, 0, 10, "blue2")
    rod(m, 7, -1, 4.6, 9, 10, "liq_puddle")
    line3(m, (7, 0, 6), (3, 6, 44), "wood_warm", r=1)
    m.box(-15, -2, 0, -3, 2, 6, "ochre")
    line3(m, (-9, 0, 6), (-6, 6, 42), "wood_warm2", r=1)
    return m


def cooler():
    m = model(26, 24, 48)
    m.box(-8, -7, 0, 8, 8, 26, "ivory2")
    front(m, -4, 4, 14, 20, "gunmetal2")
    front(m, -1, 0, 17, 19, "blue", proud=2)
    rod(m, 0, 0, 7, 26, 42, "teal")
    rod(m, 0, 0, 4, 42, 44, "blue2")
    return m


def workbench():
    m = model(108, 32, 50)
    bench(m, -50, -10, 50, 11, 17, "wood_warm")
    toolwall(m, -50, 50, 12, 22, 47, "bark", 8)
    vice(m, -34, -3, 17)
    trays(m, 4, -4, 17, ("steel", "brass", "copper", "red2"), 8)
    lantern(m, -10, 5, 17)
    return m


PIECES = {
    "large": {
        "boots": boots, "kitbags": kitbags, "fig": plant(0), "leaves": plant(1), "flowers": plant(2), "crates": crates, "trolley": trolley, "lamp": lamp,
        "washing": washing, "bookcase": bookcase, "sofa": sofa, "sofa_b": lambda: sofa("teal2", 38), "drums": drums, "coil": coil, "notice": notice,
        "armchair": armchair, "armchair_b": lambda: armchair("rusty"), "radio": radio, "lounge": lounge, "weights": weights, "ladder": ladder,
        "spares": spares, "broom": broom, "cooler": cooler, "workbench": workbench,
        "lathe": solo((56, 40, 34), lathe, 0, 0), "drill": solo((34, 28, 48), drillpress, 0, 0), "press": solo((40, 24, 54), press, 0, 0),
        "press_b": solo((40, 24, 50), press, 0, 0, "blue2", 46), "anvil": solo((34, 24, 20), anvil, 0, 0), "grinder": solo((26, 16, 28), grinder, 0, 0),
        "bottles": solo((24, 18, 34), bottles, 0, 0), "saw": solo((42, 36, 26), tablesaw, 0, 0), "hoist": solo((76, 34, 58), hoist, -14, 0)},
}
DECKS = {}
