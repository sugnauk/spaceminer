"""Galaxy at Large: the hand-drawn decks of four large working ships
(vx_sk_<ship>_*). Same rules as ship_decks.py, which builds them; shapes and
shared machines in ship_decks_kit.py, plans in
godot/src/stations/ship_decks_large.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| dreadminer | the miners' allotment and its vegetable show | beds, canes, show, shed, canteen, scarecrow; wheel, shop, mill |
| forge | a glassblower's | supper, vases, pane; furnace, marver, floats, shop |
| tender | a signal box | levers, stove, booth, signals; cradle, spares, shop, handcar |
| harrow | a climbing hall | wall, mats, camp, ropes; packing, shop, winch, ledges |
"""
from ship_decks_kit import (CRV, K, M, OPT, anvil, barrel, bear, bench, book, books, boxes, bridge, chair, checks, cot, crate, cushion, deck, drillpress, frame, front, grain, grinder, hazard, hoist, hold, lantern, lathe, line3, model, mug, np, plate, press, rod, rug, shelves, shell, table, toolwall, trays, tread, vice)

SHAPES = {
    "dreadminer": (21, [("nose", 2, 6), ("bridge", 3, 6), ("hab", 9, 0), ("crew", 6, 0), ("workdeck", 8, 0), ("cargo", 8, 1)]),
    "forge": (11, [("nose", 2, 1), ("bridge", 3, 1), ("hab", 7, 0), ("crew", 5, 0), ("workdeck", 7, 0), ("cargo", 8, 0)]),
    "tender": (15, [("nose", 2, 3), ("bridge", 3, 3), ("hab", 7, 0), ("crew", 5, 0), ("workdeck", 7, 0), ("cargo", 7, 0)]),
    "harrow": (17, [("nose", 2, 4), ("bridge", 3, 4), ("hab", 7, 0), ("crew", 5, 0), ("workdeck", 7, 0), ("cargo", 7, 4)]),
}

# ================================================================ the Dreadminer


def dreadminer_deck():
    """Garden one side, canteen the other. The soil came up from eleven
    different moons and every row is labelled."""
    d, at, top = deck(SHAPES["dreadminer"], "hdeck2")
    n = grain(d, 3)
    bridge(d, at, "opt_iron", "dark", "opt_yellow2")
    g = at["hab"] & (d.X < 9.6)
    d.put(g, "ter_moss")
    d.put(g & (n > 0.7), "ter_grass1")
    d.put(g & (n > 0.94), "ter_grass2")
    for y in (8.6, 11.3):                                                     # boards to walk on
        d.planks(d.area(0, y, 9.6, y + 0.75), ("wood_warm2", "wood_warm"), "bark2", 8, "y", 3)
    d.planks(d.area(4.5, 6.1, 5.2, 14), ("wood_warm", "wood_warm2"), "bark2", 8, "x", 5)
    c = at["hab"] & (d.X >= 9.6)
    checks(d, c, "opt_yellow2", "opt_iron", 16)
    d.put(c & (d.X < 9.72), "wood_warm", 1)
    d.put(c & (np.abs(d.X - 10.5) < 0.75) & (n > 0.93), "hdeck3")
    cr = at["crew"]
    d.planks(cr, ("wood_warm2", "bark", "wood_warm2"), "bark2", 8, "x", 11)
    for x, a, b in ((3.6, "red2", "ochre"), (17.4, "teal2", "ivory2")):
        rug(d, x - 2.6, 16.1, x + 2.6, 18.6, a, b, 0.3, "ivory2")
    w = at["workdeck"]
    d.put(w, "hdeck2")
    tread(d, w & (np.abs(d.X - 10.5) > 4.6), "hdeck")
    r = np.hypot(d.X - 10.5, d.Y - 24.3)
    a = np.degrees(np.arctan2(d.Y - 24.3, d.X - 10.5))
    d.put(w & (r < 3.5 + 0.35 * (np.mod(a, 24) < 12)), "opt_iron2")
    d.put(w & (r < 3.35) & (r > 3.2), "opt_yellow")
    d.put(w & (r < 3.1), "ter_sand")
    d.put(w & (r < 3.1) & (n > 0.75), "ter_dirt2")
    d.put(w & (r < 3.1) & (np.mod(r, 0.35) < 0.05), "ter_dirt")
    d.plates(w & (r > 3.9), (4.0, 17.0), (22.6, 26.4), "dark", "hdeck3")
    ho = at["cargo"]
    hold(d, ho, 28, 36, ((1, 29, 5, 6), (15, 29, 5, 6)), "hdeck2", "dark", "opt_yellow", 9)
    q = ((d.X - 10.5) / 1.5) ** 2 + ((d.Y - 33.2) / 1.7) ** 2 < 1               # a stag beetle, for luck
    d.put(ho & q, "opt_yellow")
    d.put(ho & (np.hypot((d.X - 10.5) / 1.1, (d.Y - 31.4) / 0.7) < 1), "opt_yellow")
    d.put(ho & q & ((np.abs(d.X - 10.5) < 0.05) | (np.abs(d.Y - 32.1) < 0.05)), "opt_iron2")
    for s in (-1, 1):
        e = np.hypot((d.X - 10.5 - s * 0.75), (d.Y - 30.35) * 0.8)
        d.put(ho & (np.abs(e - 0.72) < 0.13) & ((d.X - 10.5) * s > 0.35) & (d.Y < 31.0), "opt_yellow")
        for y in (32.4, 33.2, 34.0):
            d.put(ho & d.line(10.5 + s * 1.3, y, 10.5 + s * 2.4, y + 0.45, 0.14), "opt_yellow")
    return d


def leek(m, x, y, z, k=1.0, lying=False):
    if lying:
        m.cylinder((x - 26 * k, y, z + 4 * k), 4 * k, 26 * k, "x", "ivory", r2=3.6 * k)
        m.cylinder((x, y, z + 4 * k), 4 * k, 12 * k, "x", "leaf3", r2=5 * k)
        for s in (-1, 0, 1):
            line3(m, (x + 10 * k, y, z + 4 * k), (x + 30 * k, y + s * 9 * k, z + 3 * k), "leaf2", r=1.7 * k)
        return
    rod(m, x, y, 1.6 * k, z, z + 5 * k, "ivory")
    for s in (-1, 0, 1):
        line3(m, (x, y, z + 5 * k), (x + s * 4 * k, y + (s == 0) * 2, z + 12 * k), "leaf2" if s else "leaf3", r=0.9 * k)


def bed(m, x0, y0, x1, y1, h=7):
    m.box(x0, y0, 0, x1, y1, h, "wood_warm2")
    m.box(x0 + 2, y0 + 2, h - 1, x1 - 2, y1 - 2, h, "ter_dirt")
    X, Y = K.xy(m)
    m.g[(X > x0 + 2) & (X < x1 - 2) & (Y > y0 + 2) & (Y < y1 - 2) & (np.floor(Y) % 5 == 0), h - 1] = M["ter_soil"]
    for x in (x0, x1 - 2):
        for y in (y0, y1 - 2):
            m.box(x, y, 0, x + 2, y + 2, h + 2, "wood_warm")


def beds():
    """Leeks in one, cabbages in the other, a robin on the spade."""
    m = model(136, 74, 34)
    bed(m, -64, -32, -4, 32)
    bed(m, 6, -32, 64, 32)
    for i in range(6):
        for j in range(5):
            leek(m, -56 + i * 9, -24 + j * 12, 7, 1.0 + (i * 7 + j * 3) % 4 * 0.12)
    for i in range(4):
        for j in range(4):
            x, y = 15 + i * 13, -24 + j * 15
            m.ellipsoid((x, y, 9), (6, 6, 3), "leaf1")
            m.ellipsoid((x, y, 11), (4.4, 4.4, 4), ("leaf3", "leaf2", "leaf3")[(i + j) % 3])
    line3(m, (60, -26, 7), (60, -26, 28), "wood_warm", r=1)
    m.box(56, -27, 26, 64, -25, 28, "wood_warm")
    m.ellipsoid((58, -26, 31), (2.4, 1.8, 2), "bark")
    m.box(57, -28, 29, 59, -27, 31, "rust")
    return m


def canes():
    """Beans up a row of tents made of canes, and three pumpkins under them."""
    m = model(136, 60, 50)
    bed(m, -64, -24, 64, 24)
    for x in range(-54, 60, 18):
        for s in (-1, 1):
            line3(m, (x, s * 16, 7), (x, 0, 44), "wood_warm", r=0.8)
            for k in range(6):
                t = k / 6.0
                m.ellipsoid((x + (k % 2) * 4 - 2, s * 16 * (1 - t), 9 + 36 * t), (4, 3, 3), ("leaf1", "leaf2", "leaf3")[k % 3])
                if k in (2, 4):
                    m.box(x + 2, s * 16 * (1 - t) - 1, 4 + 36 * t, x + 3, s * 16 * (1 - t), 10 + 36 * t, "red")
    line3(m, (-56, 0, 44), (56, 0, 44), "wood_warm", r=0.8)
    for x, y, r in ((-44, -17, 7), (-8, -18, 9), (28, -17, 6)):
        m.ellipsoid((x, y, 7 + r * 0.7), (r, r * 0.9, r * 0.75), "ochre")
        X, Y = K.xy(m)
        m.paint_top((np.hypot(X - x, Y - y) < r) & (np.abs(np.mod(np.degrees(np.arctan2(Y - y, X - x)), 45) - 22) < 5), "ochre2")
        rod(m, x, y, 1.2, 7 + r * 1.3, 10 + r * 1.4, "leaf1")
    return m


def show():
    """The show table: first prize to the leek, which needed two people."""
    m = model(112, 60, 34)
    table(m, -52, -14, 52, 16, 15, "wood_warm")
    m.box(-52, -15, 6, 52, -14, 15, "ivory")
    m.box(-50, -12, 15, 50, 14, 16, "ivory")
    for x in range(-48, 50, 12):
        front(m, x, x + 5, 6, 8, "red2")
    leek(m, -16, 4, 16, 1.25, True)
    m.ellipsoid((24, 5, 23), (10, 9, 7.5), "ochre")
    X, Y = K.xy(m)
    m.paint_top((np.hypot(X - 24, Y - 5) < 9.4) & (np.abs(np.mod(np.degrees(np.arctan2(Y - 5, X - 24)), 40) - 20) < 4), "ochre2")
    rod(m, 24, 5, 1.6, 30, 33, "leaf1")
    m.cylinder((38, -4, 20), 4, 12, "x", "leaf2")
    for x, c in ((-30, "red"), (20, "blue2"), (42, "gold")):                   # rosettes
        gx, gy, gz = m._grid()
        m.fill((np.hypot(gx - x, gz - 11) < 4) & (gy > -17.5) & (gy < -14), c)
        m.fill((np.hypot(gx - x, gz - 11) < 1.6) & (gy > -18.5) & (gy < -14), "ivory")
        front(m, x - 3, x - 1, 3, 8, c, proud=1)
        front(m, x + 1, x + 3, 3, 8, c, proud=1)
    m.box(-48, -11, 16, -38, -4, 17, "ivory2")                                 # the judge's card and glasses
    m.box(-46, -9, 17, -40, -8, 18, "dark")
    chair(m, -20, 23, "red2", 2)
    return m


def shed():
    """The shed: half potting bench, half somewhere to be left alone."""
    m = model(72, 60, 58)
    m.box(-32, 18, 0, 32, 22, 52, "atlas_green2")
    for x in (-32, 28):
        m.box(x, -14, 0, x + 4, 22, 46, "atlas_green2")
    gx, gy, gz = m._grid()
    m.fill((np.floor(gx + 40) % 6 == 0) & (gy > 17) & (gy < 23) & (gz < 52), "atlas_green", only_solid=True)
    m.fill((gy > 2) & (gy < 24) & (np.abs(gx) < 35) & (np.abs(gz - (44 + (gy - 2) * 0.45)) < 1.5), "rusty")
    m.fill((gy > 2) & (gy < 24) & (np.abs(gx) < 35) & (np.abs(gz - (44 + (gy - 2) * 0.45)) < 1.5) & (np.floor(gx + 40) % 8 < 1), "bark2")
    table(m, -27, -2, 8, 18, 16, "wood_warm2", r=1)
    for i in range(5):
        x = -23 + i * 6.4
        rod(m, x, 10, 2.8, 16, 21, "rust")
        if i != 2:
            m.ellipsoid((x, 10, 23), (3, 3, 2.6), "leaf3")
    m.box(-24, 0, 16, -12, 5, 18, "ter_dirt")
    m.box(-4, 0, 16, 4, 5, 20, "ivory")
    line3(m, (13, 14, 0), (15, 17, 34), "wood_warm", r=1)
    m.box(11, 12, 0, 18, 14, 6, "steel")
    line3(m, (21, 14, 0), (21, 17, 34), "wood_warm", r=1)
    for x in (18, 20, 22, 24):
        m.box(x, 13, 0, x + 0.9, 14, 5, "steel")
    m.box(12, -10, 0, 27, 4, 8, "fabric_oat2")
    cushion(m, 12, -10, 27, 4, 8, 12, "red2")
    rod(m, -20, -9, 5, 0, 9, "steel2")
    line3(m, (-15, -9, 4), (-7, -11, 10), "steel2", r=1.2)
    return m


def canteen():
    """One long table, nineteen enamel plates, the urn, and the sauce nobody
    admits to finishing."""
    m = model(210, 82, 32)
    table(m, -92, -14, 92, 14, 15, "wood_warm", "opt_iron2", "wood_warm2")
    for s in (-1, 1):
        m.box(-90, s * 29 - 6, 7, 90, s * 29 + 6, 10, "wood_warm2")
        for x in (-80, 0, 78):
            m.box(x, s * 29 - 4, 0, x + 4, s * 29 + 4, 7, "opt_iron2")
    foods = ("ochre", "rusty", "leaf3", "ochre2", "bark")
    for i in range(9):
        x = -80 + i * 20
        for s in (-1, 1):
            if (i, s) in ((4, 1), (7, -1)):
                continue
            plate(m, x, s * 8.5, 15, foods[(i * 3 + s) % 5], "opt_yellow" if i % 3 == 0 else "ivory")
        if i % 2:
            mug(m, x + 9, (i % 4 - 2) * 4, 15, ("red2", "teal2", "ivory")[i % 3])
    rod(m, 2, 0, 7, 15, 29, "steel")
    rod(m, 2, 0, 4, 29, 31, "brass")
    m.box(1, -9, 17, 4, -6, 20, "brass")
    for x, c in ((-34, "red"), (-29, "ochre"), (44, "red"), (49, "bark2")):
        rod(m, x, 0, 1.8, 15, 21, c)
        rod(m, x, 0, 1, 21, 23, "ivory")
    m.box(-62, -3, 15, -50, 3, 19, "ochre2")
    m.box(62, -3, 15, 74, 3, 17, "ivory2")
    m.ellipsoid((-40, 29, 13), (5, 5, 3.4), "opt_yellow")                      # a hard hat, on a bench
    m.box(20, -33, 10, 34, -25, 12, "blue2")
    return m


def scarecrow():
    """She scares the drones off the beans."""
    m = model(44, 22, 60)
    line3(m, (0, 2, 0), (0, 2, 44), "wood_warm2", r=1.4)
    line3(m, (-18, 2, 33), (18, 2, 33), "wood_warm2", r=1.2)
    m.box(-8, -3, 18, 8, 6, 36, "opt_yellow")
    m.box(-8, -4, 25, 8, 7, 27, "ivory")
    m.box(-19, -1, 29, -8, 4, 35, "opt_yellow")
    m.box(8, -1, 29, 19, 4, 35, "opt_yellow")
    m.box(-7, -2, 8, -1, 5, 18, "blue2")
    m.box(1, -2, 8, 7, 5, 18, "blue2")
    m.ellipsoid((0, 1, 43), (6, 5.6, 6.4), "fabric_oat")
    front(m, -3, -2, 43, 45, "dark")
    front(m, 2, 3, 43, 45, "dark")
    front(m, -2, 2, 39, 40, "red2")
    m.ellipsoid((0, 2, 49), (8, 8, 5), "opt_yellow2")
    m.box(-2, -8, 48, 2, -5, 52, "lamp_amber")
    for x in (-22, 19):
        m.box(x, 0, 30, x + 3, 3, 34, "ochre")
    return m


def wheel():
    """The job: one ring of the digging wheel, flat on blocks, half its
    teeth new. The old ones are in the bucket."""
    m = model(176, 176, 34)
    X, Y = K.xy(m)
    r, a = np.hypot(X, Y), np.degrees(np.arctan2(Y, X))
    for k in range(6):
        t = np.radians(k * 60 + 15)
        m.box(np.cos(t) * 52 - 8, np.sin(t) * 52 - 8, 0, np.cos(t) * 52 + 8, np.sin(t) * 52 + 8, 5, "wood_warm2")
    m.g[(r < 62) & (r > 42), 5:15] = M["opt_yellow"]
    m.g[(r < 60) & (r > 44) & (np.mod(a, 20) < 1.6), 14] = M["opt_iron2"]
    m.g[(r < 63) & (r > 61), 5:16] = M["opt_iron"]
    m.g[(r < 43.4) & (r > 41.4), 5:16] = M["opt_iron"]
    for k in range(16):
        t = np.radians(k * 22.5)
        c, s = np.cos(t), np.sin(t)
        u, v = X * c + Y * s, -X * s + Y * c
        new = 3 <= k <= 11
        if k == 12:
            continue
        w = 8 - np.clip((u - 62) / 22.0, 0, 1) * 5.5
        if not new:
            w = np.where(u < 74, w, 0)
        q = (u > 58) & (u < 84) & (np.abs(v) < w)
        m.g[q, 6:14] = M["steel" if new else "rusty"]
        m.g[q & (np.abs(v) < 1.6), 14] = M["white2" if new else "rust2"]
        m.g[(u > 54) & (u < 64) & (np.abs(v) < 9), 5:17] = M["opt_iron2"]
        for vv in (-5, 5):
            m.g[(np.hypot(u - 58, v - vv) < 1.6), 17] = M["brass"]
    for k in range(6):                                                        # tools left in the middle of it
        rod(m, -22 + k * 7, -14, 2.4, 0, 3, ("steel", "brass")[k % 2])
    m.box(-26, 4, 0, 0, 20, 11, "red2")
    m.box(-26, 4, 9, 0, 20, 11, "steel2")
    line3(m, (8, 24, 1), (26, -4, 1), "steel", r=1.4)
    barrel(m, 20, 14, 9, 12, "steel2", "opt_iron2", 0, "dark")
    for x, y in ((17, 12), (23, 15), (19, 18)):
        m.box(x - 2, y - 2, 10, x + 2, y + 2, 15, "rusty")
    return m


def drill_shop():
    """The long bench: drill heads in a row, small to unreasonable."""
    m = model(190, 34, 50)
    bench(m, -92, -10, 92, 12, 17, "wood_warm", "opt_iron2", "opt_yellow2")
    toolwall(m, -92, -10, 13, 22, 46, "opt_iron", 4, ("opt_yellow", "red2", "opt_yellow"))
    m.box(-8, 13, 20, 92, 15, 48, "opt_iron")
    gx, gy, gz = m._grid()
    x = -2
    for k in range(6):                                                        # drill heads
        r = 3 + k * 1.3
        x += r
        cone = np.clip((44 - gz) / 24.0, 0, 1) * r
        q = (np.hypot(gx - x, gy - 10) < cone) & (gz > 20 + (5 - k) * 1.5) & (gz < 45)
        m.fill(q, "steel2")
        m.fill(q & (np.mod(gz * 1.2 + np.degrees(np.arctan2(gy - 10, gx - x)) / 40, 5) < 2), ("gold2", "steel", "copper")[k % 3])
        x += r + 3
    vice(m, -80, -2, 17, "opt_yellow2")
    trays(m, -64, -7, 17, ("gold", "steel", "copper", "red2", "brass"))
    m.box(-18, -6, 17, 6, 6, 18, "blue2")
    m.box(-14, -3, 18, 2, -2, 19, "ivory")
    m.cylinder((14, 0, 21), 4, 26, "x", "steel2", r2=1)
    lantern(m, 48, 4, 17)
    mug(m, 56, -4, 17, "opt_yellow")
    return m


def mill():
    """The east side: a lathe with a shaft in it, a pillar drill, the press."""
    m = model(64, 200, 54)
    lathe(m, 2, 78, "opt_yellow2")
    drillpress(m, 12, 38, "opt_yellow2")
    press(m, 6, -2, "opt_yellow", 50)
    anvil(m, 4, -44)
    line3(m, (0, -46, 18), (10, -40, 20), "wood_warm", r=0.9)
    grinder(m, 8, -78, "red2")
    return m


def hoist_():
    m = model(76, 34, 60)
    hoist(m, -26, 0, 54, "opt_yellow", 40)
    m.box(8, -5, 28, 20, 5, 38, "steel2")
    return m


# ================================================================ the Forge


def forge_deck():
    """Dark slate, because the light should come from the glass. Under the
    pane in the crew room the floor has colours of its own."""
    d, at, top = deck(SHAPES["forge"], "hdeck")
    n = grain(d, 8)
    bridge(d, at, "opt_iron2", "dark", "opt_yellow2", "fan")
    h = at["hab"]
    d.put(h, "hdeck")
    row = np.floor(d.Y * 2)
    d.put(h & (np.mod(d.Y * 2, 1) < 0.08), "umbra_black2")
    d.put(h & (np.mod(d.X + (row % 2) * 0.5, 1.0) < 0.04), "umbra_black2")
    d.put(h & (np.mod(row * 5 + np.floor(d.X + (row % 2) * 0.5) * 3, 7) < 1.5), "hdeck2")
    r = np.hypot(d.X - 3.4, d.Y - 8.9)                                        # a rug like a glass flower
    a = np.arctan2(d.Y - 8.9, d.X - 3.4)
    for k, c in enumerate(("teal2", "ivory2", "corv_navy", "teal2")):
        d.put(h & (r < 2.55 - k * 0.5 + 0.16 * np.cos(a * 8)), c, 1)
    cr = at["crew"]
    d.planks(cr, ("bark", "wood_warm2"), "bark2", 7, "y", 9)
    for i in range(9):
        for j in range(5):
            x, y = 3.35 + i * 0.5 + (j % 2) * 0.12, 13.5 + j * 0.55
            q = (np.abs(d.X - x) / 0.24 + np.abs(d.Y - y) / 0.27) < 1
            d.put(cr & q, ("red2", "ochre", "teal2", "corv_navy", "umbra_violet", "atlas_green")[(i * 2 + j * 3) % 6])
    w = at["workdeck"]
    d.put(w, "umbra_black2")
    bx, by = np.mod(d.X * 2.5 + np.floor(d.Y * 5) % 2 * 0.5, 1), np.mod(d.Y * 5, 1)
    d.put(w & (bx > 0.07) & (by > 0.14), "rust2")
    d.put(w & (bx > 0.07) & (by > 0.14) & (np.mod(np.floor(d.X * 2.5) * 7 + np.floor(d.Y * 5) * 3, 5) < 1.6), "rusty")
    q = np.hypot(d.X - 3.0, d.Y - 20.6)
    d.put(w & (q < 2.5) & (n > 0.25 + q * 0.28), "soot")
    for i in range(46):                                                       # spilt drops of glass
        x, y = 1 + (i * 3.71) % 9.4, 18.6 + (i * 1.93) % 5.2
        d.put(w & (np.hypot(d.X - x, d.Y - y) < 0.045), ("teal", "ochre", "red", "ivory")[i % 4], 1)
    hold(d, at["cargo"], 24, 32, ((0, 25, 3, 5), (8, 25, 3, 5)), "opt_iron", "umbra_black2", "opt_yellow2", 5)
    ho = at["cargo"]
    r = np.hypot(d.X - 5.5, d.Y - 28.2)
    a = np.degrees(np.arctan2(d.Y - 28.2, d.X - 5.5))
    d.put(ho & (r < 1.9) & (r > 1.75), "ochre")
    d.put(ho & (r < 1.5 + 0.35 * np.abs(np.mod(a, 45) - 22.5) / 22.5 - 0.4), "ochre")
    d.put(ho & (r < 0.55), "opt_iron")
    return d


def vase(m, x, y, z, k, mat, lip="ivory", shape=0):
    """Blown glass: a belly, a neck, a lip."""
    if shape == 0:
        m.ellipsoid((x, y, z + 5 * k), (4.4 * k, 4.4 * k, 5 * k), mat)
        rod(m, x, y, 1.8 * k, z + 8 * k, z + 13 * k, mat)
        rod(m, x, y, 2.6 * k, z + 13 * k, z + 14 * k + 0.5, lip)
    elif shape == 1:
        for t in range(int(12 * k)):
            rod(m, x, y, (1.6 + 2.8 * (t / (12 * k)) ** 2) * k, z + t, z + t + 1, mat if t % 4 else lip)
    else:
        m.ellipsoid((x, y, z + 4.6 * k), (4.6 * k, 4.6 * k, 4.6 * k), mat)
        m.box(x - 2 * k, y - 4 * k, z + 6 * k, x - 0.5 * k, y - 2.4 * k, z + 8 * k, "ivory")


GLASS = ("teal", "ochre", "red", "corv_navy", "gold", "atlas_green", "ivory", "umbra_violet")


def glass_supper():
    """A glass table on a cooled lump of furnace slag; every cup on it was a
    second."""
    m = model(116, 104, 30)
    X, Y = K.xy(m)
    m.ellipsoid((0, 0, 3), (17, 13, 10), "umbra_black2")
    m.ellipsoid((5, 4, 6), (8, 6, 7), "atlas_green2")
    t = np.hypot(X, Y * 1.15) < 33 + 1.5 * np.cos(np.arctan2(Y, X) * 5)
    m.g[t, 14:16] = M["teal2"]
    m.g[t & (np.mod(np.hypot(X + 9, Y - 5), 9) < 1.4), 15] = M["teal"]
    m.g[shell(t), 14:17] = M["teal_glow_dim"]
    for k, (x, y) in enumerate(((-20, -10), (20, -10), (-18, 13), (19, 13))):
        plate(m, x, y, 16, ("ochre", "rusty", "leaf3", "ochre2")[k], ("ivory", "corv_navy", "red2", "gold2")[k])
        rod(m, x + 7, y + 2, 1.6, 16, 21, GLASS[k])
    vase(m, 0, 2, 16, 0.9, "red", "gold", 0)
    for s in (-1, 1):
        line3(m, (0, 2, 26), (s * 4, 2, 29), "leaf2", r=0.7)
    for x, y, f, c in ((-44, -4, 1, "teal2"), (44, 2, 3, "red2"), (-4, 42, 0, "ochre"), (4, -42, 2, "corv_navy")):
        chair(m, x, y, c, f)
    return m


def vases():
    """The good shelf. Nobody dusts it but her."""
    m = model(124, 24, 56)
    shelves(m, -58, 58, -4, 11, (5, 21, 37), "opt_iron2", "umbra_black2")
    rnd = np.random.RandomState(4)
    for z in (5, 21, 37):
        x = -52
        i = 0
        while x < 52:
            k = 0.75 + rnd.rand() * 0.25
            vase(m, x, 1, z, k, GLASS[rnd.randint(8)], GLASS[rnd.randint(8)], (i + z) % 3)
            x += 11.6
            i += 1
        front(m, -56, 56, z - 1, z, "lamp_amber")
    return m


def pane():
    """A stained window on a stand, a miner with the sun behind her."""
    m = model(100, 16, 64)
    gx, gy, gz = m._grid()
    f = np.abs(gy - 2) < 2
    m.box(-44, -3, 0, -38, 8, 4, "opt_iron2")
    m.box(38, -3, 0, 44, 8, 4, "opt_iron2")
    pan = f & (np.abs(gx) < 42) & (gz > 4) & (gz < 60)
    m.fill(pan, "opt_iron2")
    inn = f & (np.abs(gx) < 40) & (gz > 6) & (gz < 58)
    a, r = np.degrees(np.arctan2(gz - 34, gx)), np.hypot(gx, gz - 34)
    m.fill(inn, "corv_navy")
    m.fill(inn & (np.mod(a, 24) < 12), "teal2")
    m.fill(inn & (r < 21), "gold")
    m.fill(inn & (r < 17), "fire_orange")
    m.fill(inn & (gz < 20 + 5 * np.sin(gx * 0.15)), "red2")
    m.fill(inn & (gz < 14 + 4 * np.sin(gx * 0.2 + 2)), "umbra_violet")
    m.fill(inn & (np.abs(gx) < 6 - (gz - 20) * 0.05) & (gz > 14) & (gz < 36), "ochre2")
    m.fill(inn & (np.hypot(gx, gz - 40) < 5), "fabric_oat")
    m.fill(inn & (np.hypot(gx, gz - 42) < 6) & (gz > 42), "red")
    m.fill(inn & (np.abs(gz - 32 - (gx - 4) * 1.1) < 1.4) & (gx > 3) & (gx < 18), "ivory")
    lead = (np.mod(a, 12) < 14.0 / np.maximum(r, 5)) | (np.abs(r - 21) < 0.7)
    m.fill(inn & lead & (r > 21) & (gz > 24), "umbra_black2")
    return m


def furnace():
    """The furnace never goes out: a brick dome with three mouths, and a pot
    of colour in each."""
    m = model(132, 124, 60)
    X, Y = K.xy(m)
    gx, gy, gz = m._grid()
    r = np.hypot(X, Y)
    m.g[r < 54, 0:3] = M["hdeck"]
    e = (gx / 48.0) ** 2 + (gy / 48.0) ** 2 + (np.maximum(gz - 14, 0) / 34.0) ** 2
    m.fill((e < 1) & (gz > 0), "rust2")
    br = (np.mod(gz, 5) < 1) | (np.mod(np.degrees(np.arctan2(gy, gx)) + np.floor(gz / 5) % 2 * 7, 14) < 1.4)
    m.fill((e < 1) & (e > 0.9) & br, "bark2")
    for z in (12, 27):
        m.fill((e < 1.06) & (e > 0.8) & (np.abs(gz - z) < 1.4), "opt_iron2")
    for deg in (270, 212, 328):
        t = np.radians(deg)
        u, v = gx * np.cos(t) + gy * np.sin(t), -gx * np.sin(t) + gy * np.cos(t)
        arch = (np.abs(v) < 10) & (gz > 12) & (gz < 24 + 5 * np.sqrt(np.clip(1 - (v / 10) ** 2, 0, 1)))
        m.fill(arch & (u > 34) & (u < 52), "opt_iron2")
        inn = (np.abs(v) < 7.6) & (gz > 14) & (gz < 22 + 5 * np.sqrt(np.clip(1 - (v / 7.6) ** 2, 0, 1)))
        m.fill(inn & (u > 34), "empty")
        m.fill(inn & (u > 32) & (u < 40), "fire_yellow")
        m.fill(inn & (u > 32) & (u < 42) & (gz < 18), "fire_orange")
        m.box(52 * np.cos(t) - 6, 52 * np.sin(t) - 4, 3, 52 * np.cos(t) + 6, 52 * np.sin(t) + 4, 13, "steel2")
    rod(m, 0, 8, 9, 42, 60, "opt_iron")
    rod(m, 0, 8, 10, 52, 55, "opt_yellow2")
    for deg, c in ((20, "teal2"), (90, "ochre"), (155, "red2")):
        t = np.radians(deg)
        barrel(m, 54 * np.cos(t), 50 * np.sin(t), 7, 10, "steel2", "opt_iron2", 0, c)
    return m


def marver():
    """The steel slab she rolls it on, pipes in their rack, one still with a
    bubble on the end, glowing."""
    m = model(128, 76, 40)
    table(m, -50, -18, 26, 14, 16, "steel2", "opt_iron2", "steel", 1)
    m.box(-46, -14, 15, 22, 10, 16, "steel")
    line3(m, (-44, -4, 19), (4, -4, 19), "steel2", r=0.9)
    m.ellipsoid((10, -4, 21), (8, 6, 5), "fire_orange")
    m.ellipsoid((7, -4, 21), (6, 5, 4.6), "fire_yellow")
    for k, c in enumerate(("teal", "red", "gold", "ivory", "corv_navy")):
        m.box(-44 + k * 9, 4, 16, -38 + k * 9, 9, 17, c)
    for x in (32, 56):
        m.box(x, -14, 0, x + 3, 12, 22, "wood_warm2")
    for k in range(5):
        y = -11 + k * 5
        line3(m, (28, y, 23), (62, y, 23), "steel", r=0.7)
        if k != 2:
            m.ellipsoid((30, y, 23), (2.6, 2, 2), GLASS[k * 2 % 8])
    m.box(-34, -36, 7, 6, -26, 10, "wood_warm2")
    for x in (-32, 0):
        m.box(x, -34, 0, x + 3, -28, 7, "opt_iron2")
    rod(m, 40, -26, 8, 0, 11, "wood_warm2")
    rod(m, 40, -26, 6.6, 10, 11, "liq_water")
    line3(m, (40, -26, 10), (50, -34, 17), "wood_warm", r=0.8)
    return m


def floats():
    """Floats, cooling in the sand before anyone may touch them."""
    m = model(44, 150, 34)
    m.box(-18, -70, 0, 18, 70, 13, "opt_iron2")
    m.box(-15, -67, 12, 15, 67, 13, "ter_sand")
    for x in (-18, 16):
        m.box(x, -70, 12, x + 2, 70, 16, "opt_yellow2")
    rnd = np.random.RandomState(9)
    for k in range(9):
        y, r = -58 + k * 14.5, 4.6 + rnd.rand() * 2.4
        for x in ((-7, 8) if k % 2 else (0,)):
            c = GLASS[(k * 3 + int(x)) % 8]
            m.ellipsoid((x, y, 14 + r * 0.7), (r, r, r), c)
            m.box(x - r * 0.5, y - r * 0.2, 13 + r * 1.55, x - r * 0.1, y + r * 0.3, 14 + r * 1.55, "ivory")
    return m


def glass_shop():
    """Shears, paddles, moulds, wet newspaper."""
    m = model(110, 34, 50)
    bench(m, -52, -10, 52, 12, 17, "bark", "opt_iron2", "opt_yellow2")
    toolwall(m, -52, 52, 13, 22, 46, "umbra_black2", 11, ("wood_warm", "wood_warm2", "opt_yellow"))
    for x, r, h in ((-42, 6, 9), (-28, 5, 12), (-15, 4, 7)):
        rod(m, x, 2, r, 17, 17 + h, "bark2")
        rod(m, x, 2, r - 2, 16 + h, 17 + h, "dark")
    m.box(-4, -6, 17, 12, 4, 20, "ivory2")
    m.box(-2, -4, 20, 10, 2, 21, "steel2")
    vase(m, 24, 2, 17, 1.0, "teal", "gold", 0)
    vase(m, 38, 1, 17, 0.8, "ochre", "ivory", 2)
    return m


# ================================================================ the Tender


def tender_deck():
    """Polished boards you could signal from; the lines run on through the
    ship in brass, and the hold has real points."""
    d, at, top = deck(SHAPES["tender"], "corv_navy2")
    bridge(d, at, "bark2", "umbra_black2", "corv_gold2", "fan")
    h = at["hab"]
    d.planks(h, ("wood_warm2", "wood_warm2", "bark"), "bark2", 7, "x", 3)
    lino = d.area(0, 5, 15, 7.3)
    checks(d, lino, "red2", "bark2", 12)
    d.put(d.area(0, 7.3, 15, 7.38), "brass", 1)
    rug(d, 9.6, 8.4, 14.4, 11.4, "atlas_green2", "corv_gold", 0.2, "ivory2")
    cr = at["crew"]
    d.put(cr, "corv_navy")
    d.put(cr & (np.abs(np.mod(d.X + d.Y, 0.8) - 0.4) < 0.03), "corv_gold2")
    d.put(cr & (np.abs(np.mod(d.X - d.Y, 0.8) - 0.4) < 0.03), "corv_gold2")
    d.planks(cr & (np.abs(d.X - 7.5) < 1.3), ("bark", "wood_warm2"), "bark2", 7, "y", 5)
    w = at["workdeck"]
    d.put(w, "hdeck2")
    d.plates(w, (3.1, 7.5, 11.9), (19.4, 22.0), "dark", "hdeck3")
    r = np.hypot(d.X - 7.5, d.Y - 21.0)                                       # the turntable
    d.put(w & (r < 2.75), "corv_navy2")
    d.put(w & (r < 2.75) & (r > 2.6), "corv_gold")
    d.put(w & (r < 2.6) & (np.mod(d.X, 0.5) < 0.06), "corv_navy")
    ho = at["cargo"]
    n = grain(d, 5)

    def rail(q, dx):                                                         # sleepers in ballast, rails on them
        u = d.X - dx
        d.put(q & (np.abs(u) < 0.95) & (np.mod(d.Y, 0.5) < 0.24), "bark2")
        for s in (-0.55, 0.55):
            d.put(q & (np.abs(u - s) < 0.055), "steel", 1)
    d.put(ho, "ter_gravel")
    d.put(ho & (n > 0.6), "ter_conc2")
    d.put(ho & (n > 0.88), "hdeck2")
    rail(ho, 7.5)
    rail(ho & (d.Y > 26), 7.5 + 2.3 * np.clip((d.Y - 26) / 2.5, 0, 1) ** 2)
    for x0, x1 in ((0, 4), (11, 15)):                                         # platforms
        q = d.area(x0, 24, x1, 31)
        d.put(q, "ter_conc2", 1)
        d.plates(q, (2, 13), (25.6, 27.2, 28.8, 30.4), "hdeck2")
        e = d.area(3.75, 24, 4, 31) if x0 == 0 else d.area(11, 24, 11.25, 31)
        d.put(e, "ivory")
    d.text("MIND THE GAP", 3.35, 24.6, 2, "ochre", None, True)
    return d


def levers():
    """Forty levers and the board that says what they did. Red for stop, black
    for points, blue for the drone cradles, white for nobody remembers."""
    m = model(190, 40, 64)
    m.box(-92, 10, 0, 92, 16, 60, "bark")
    m.box(-90, 8, 32, 90, 10, 58, "umbra_black2")
    front(m, -90, 90, 57, 58, "brass")
    front(m, -90, 90, 32, 33, "brass")
    gx, gy, gz = m._grid()
    f = (gy > 7) & (gy < 9)
    for z, x0, x1, c in ((51, -82, 82, "ivory"), (45, -82, 82, "ivory"), (39, -50, 44, "ochre")):
        m.fill(f & (np.abs(gz - z) < 0.8) & (gx > x0) & (gx < x1), c)
    for x in (-50, -8, 30, 44):
        m.fill(f & (np.abs(gz - 48 - (gx - x) * 0.7) < 0.9) & (np.abs(gx - x) < 5), "ivory")
        m.fill(f & (np.abs(gz - 42 - (gx - x - 14) * 0.7) < 0.9) & (np.abs(gx - x - 14) < 5), "ochre")
    for k in range(18):
        x, z = -78 + k * 9.2, (51, 45, 39)[k % 3]
        if z == 39 and not -48 < x < 42:
            z = 45
        m.fill(f & (np.hypot(gx - x, gz - z) < 1.7), ("lamp_red", "lamp_green", "lamp_green")[k * 5 % 3])
    m.box(-92, -12, 0, 92, 8, 8, "corv_navy")
    m.box(-92, -12, 7, 92, 8, 9, "steel2")
    front(m, -90, 90, 2, 6, "corv_navy2")
    cols = ("red", "red", "umbra_black2", "umbra_black2", "blue", "ivory", "umbra_black2", "gold")
    for k in range(30):
        x = -87 + k * 6
        back = k in (3, 4, 11, 17, 18, 19, 26)
        line3(m, (x, 0, 9), (x, 3 if not back else -10, 27 if not back else 25), cols[(k * 5 + k // 7) % 8], r=1.1)
        y1, z1 = (3, 27) if not back else (-10, 25)
        line3(m, (x, y1, z1), (x, y1 + (0.6 if not back else -1.6), z1 + 5), "steel", r=0.9)
        front(m, x - 1, x + 1, 9, 11, "brass", proud=1)
    return m


def coal_stove():
    """A stove, a kettle, a cat who is off duty."""
    m = model(60, 54, 58)
    m.box(-22, -10, 0, 22, 24, 2, "brass")
    m.box(-20, -8, 1, 20, 22, 2, "hdeck")
    rod(m, 0, 10, 11, 4, 24, "gunmetal")
    rod(m, 0, 10, 12, 8, 10, "gunmetal2")
    rod(m, 0, 10, 12, 22, 24, "gunmetal2")
    for x in (-8, 6):
        m.box(x, 4, 2, x + 2, 16, 4, "gunmetal2")
    front(m, -5, 5, 11, 19, "ember", proud=1)
    front(m, -3, 3, 13, 17, "fire_orange", proud=1)
    rod(m, 0, 16, 3.4, 24, 57, "gunmetal2")
    m.ellipsoid((-3, 7, 27), (5, 5, 4), "red2")
    line3(m, (-8, 7, 27), (-12, 6, 30), "red2", r=1)
    line3(m, (-6, 7, 32), (0, 7, 32), "dark", r=0.7)
    rod(m, 18, 14, 6, 2, 12, "corv_navy")
    for x, y in ((16, 13), (20, 15), (18, 17), (17, 11)):
        m.box(x - 1.6, y - 1.6, 11, x + 1.6, y + 1.6, 15, "umbra_black")
    m.ellipsoid((-14, -14, 4), (8, 6, 4), "ochre2")                             # the cat
    m.ellipsoid((-21, -15, 6), (3.6, 3.4, 3.4), "ochre2")
    m.box(-24, -14, 9, -23, -13, 11, "ochre2")
    m.box(-20, -14, 9, -19, -13, 11, "ochre2")
    line3(m, (-7, -14, 2), (-10, -21, 2), "ivory2", r=1.4)
    for k in (-16, -12, -8):
        m.box(k, -19, 5, k + 1, -9, 8.6, "rust2", only_solid=True)
    return m


def booth():
    """First class seats from a carriage that no longer runs, a table on a
    luggage trunk, a chessboard, cocoa."""
    m = model(134, 84, 40)
    for s, x in ((-1, -46), (1, 46)):
        m.box(x - 14, -34, 0, x + 14, 34, 7, "bark")
        for y0 in (-33, -11, 11):
            cushion(m, x - 13, y0, x + 13, y0 + 22, 7, 13, "red2", r=3)
        b = x + s * 10
        m.box(b - 5, -34, 7, b + 5, 34, 27, "red2")
        m.box(b - 5, -34, 25, b + 5, 34, 28, "bark")
        for y0 in (-32, -10, 12):
            m.box(b - 5, y0 + 4, 20, b + 5, y0 + 16, 29, "ivory2")
        for y0 in (-35, 32):
            m.box(x - 13, y0, 7, x + 14, y0 + 3, 18, "bark")
    m.box(-22, -22, 0, 22, 22, 14, "corv_navy")
    for x in (-22, 0, 20):
        m.box(x, -23, 0, x + 2, 23, 15, "bark")
    m.box(-22, -22, 13, 22, 22, 15, "wood_warm2")
    for i in range(8):
        for j in range(8):
            m.box(-10 + i * 2.5, -8 + j * 2.5, 15, -7.6 + i * 2.5, -5.6 + j * 2.5, 16, "ivory" if (i + j) % 2 else "bark2")
    for x, y, c in ((-8, -6, "ivory"), (-3, 0, "ivory"), (2, 4, "umbra_black2"), (7, 9, "umbra_black2"), (4, -3, "ivory")):
        rod(m, x, y, 1, 16, 20, c)
    mug(m, -17, -14, 15, "corv_gold")
    mug(m, 16, 15, 15, "red2")
    m.box(12, -18, 15, 19, -10, 17, "atlas_green2")
    return m


def signals():
    """A semaphore for hanging coats on, its arm at clear."""
    m = model(52, 24, 64)
    m.box(-4, 0, 0, 4, 8, 4, "steel2")
    m.box(-2, 2, 4, 2, 6, 60, "ivory")
    front(m, -2, 2, 20, 28, "umbra_black2")
    rod(m, 0, 4, 2.4, 60, 63, "corv_gold")
    line3(m, (0, 1, 52), (22, 1, 59), "red", r=2.4)
    line3(m, (15, 0, 57), (17, 0, 57.6), "ivory", r=2.4)
    front(m, -6, -3, 50, 54, "lamp_green", proud=1)
    for z, s in ((34, -1), (30, 1)):
        line3(m, (0, 3, z), (s * 9, 1, z + 2), "steel", r=0.8)
    m.box(-15, -4, 12, -5, 4, 33, "corv_navy")
    m.box(-13, -5, 12, -11, -3, 33, "corv_gold")
    m.ellipsoid((10, 0, 30), (5, 4, 3), "corv_navy")
    return m


def drone_on(m, x, y, z, open_=False):
    """One of her six drones: a gold and navy hexagon, four fans."""
    X, Y = K.xy(m)
    u, v = X - x, Y - y
    hx = (np.abs(u) < 26) & (np.abs(u) * 0.5 + np.abs(v) * 0.87 < 26)
    m.g[hx, z:z + 6] = M["corv_navy"]
    m.g[K.erode(hx, 3), z + 6:z + 9] = M["corv_navy2"]
    m.g[shell(hx), z + 3:z + 6] = M["corv_gold"]
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = x + sx * 33, y + sy * 25
            line3(m, (x + sx * 15, y + sy * 12, z + 3), (cx, cy, z + 3), "steel2", r=2)
            r = np.hypot(X - cx, Y - cy)
            m.g[(r < 13) & (r > 11), z:z + 7] = M["corv_gold2"]
            a = np.degrees(np.arctan2(Y - cy, X - cx))
            m.g[(r < 11) & (np.mod(a + r * 3, 72) < 26), z + 3] = M["steel"]
            m.g[r < 3, z + 1:z + 6] = M["gunmetal2"]
    if open_:
        q = (np.abs(u) < 13) & (np.abs(v) < 11)
        m.g[q, z + 4:z + 10] = 0
        m.g[q, z + 3] = M["dark"]
        rnd = np.random.RandomState(2)
        for k in range(12):
            a, b = rnd.randint(-11, 8), rnd.randint(-9, 7)
            m.box(x + a, y + b, z + 4, x + a + 4, y + b + 3, z + 5 + rnd.randint(3), ("copper", "teal2", "red2", "brass", "steel")[k % 5])
        line3(m, (x - 6, y + 6, z + 6), (x + 14, y + 20, z + 12), "red", r=0.8)
        line3(m, (x + 5, y - 5, z + 6), (x - 10, y - 24, z + 3), "teal", r=0.8)
    else:
        m.ellipsoid((x, y, z + 9), (8, 8, 4), "cyan_dim")


def cradle():
    """Cradle four came in for a rattle. It is somebody's teaspoon."""
    m = model(140, 116, 40)
    for s in (-1, 1):
        m.box(-34, s * 17 - 3, 0, 34, s * 17 + 3, 5, "steel2")
        for x in (-32, 28):
            m.box(x, s * 17 - 4, 5, x + 4, s * 17 + 4, 13, "corv_gold2")
    drone_on(m, 0, 0, 13, True)
    m.box(-62, -48, 0, -36, -36, 10, "red2")                                   # the toolbox, the spoon on top
    m.box(-62, -48, 8, -36, -36, 10, "steel2")
    line3(m, (-56, -42, 11), (-46, -42, 11), "ivory", r=0.8)
    m.ellipsoid((-45, -42, 11), (2.4, 1.8, 1), "ivory")
    rod(m, 52, -44, 6, 0, 10, "bark")
    rod(m, 52, -44, 7, 9, 11, "red2")
    return m


def spares():
    """Two more on the rack, asleep, and every fan they ever broke."""
    m = model(46, 176, 62)
    for y in (-84, -2, 80):
        m.box(-18, y, 0, -14, y + 4, 58, "steel2")
        m.box(14, y, 0, 18, y + 4, 40, "steel2")
    for z in (4, 28):
        m.box(-18, -84, z, 18, 84, z + 2, "corv_navy")
        front(m, -18, 18, z, z + 2, "corv_gold")
    X, Y = K.xy(m)
    for y, z in ((-44, 30), (40, 30)):
        r = np.hypot(X, (Y - y) * 0.6)
        m.g[r < 15, z:z + 7] = M["corv_navy2"]
        m.g[(r < 15) & (r > 13), z + 5:z + 8] = M["corv_gold"]
        m.ellipsoid((0, y, z + 8), (6, 8, 4), "ivory2")
    for k, y in enumerate((-70, -52, -34, -16, 10, 28, 46, 66)):
        rod(m, 0, y, 8, 6, 9 + k % 3 * 2, "gunmetal2")
        rod(m, 0, y, 3, 9, 13, ("brass", "steel")[k % 2])
    return m


def tender_shop():
    """Small careful work: lenses, solder, a row of drone eyes."""
    m = model(158, 34, 50)
    bench(m, -76, -10, 76, 12, 17, "wood_warm2", "corv_navy", "corv_navy2")
    toolwall(m, -76, 6, 13, 22, 46, "corv_navy2", 21, ("corv_gold", "red2", "ivory2"))
    m.box(8, 5, 22, 76, 15, 24, "bark")
    m.box(8, 13, 17, 76, 15, 46, "bark")
    m.box(8, 5, 35, 76, 15, 37, "bark")
    for k in range(7):
        rod(m, 14 + k * 9, 9, 3.4, 24, 30, ("ivory2", "corv_navy", "corv_gold2")[k % 3])
        m.box(13 + k * 9, 5, 26, 15 + k * 9, 7, 28, ("teal_glow", "lamp_amber", "lamp_red")[k % 3])
    books(m, 10, 48, 6, 12, 37, 5)
    lantern(m, 60, 9, 37)
    m.box(-22, -5, 17, 2, 6, 19, "atlas_green2")
    rod(m, -10, 0, 5, 19, 22, "corv_gold2")
    line3(m, (-30, 6, 17), (-30, 6, 34), "steel2", r=0.8)
    line3(m, (-30, 6, 34), (-14, -2, 32), "steel2", r=0.8)
    rod(m, -14, -2, 4, 29, 32, "corv_gold")
    vice(m, -64, -2, 17, "red2")
    trays(m, -52, -7, 17, ("brass", "steel", "copper"))
    mug(m, 40, -3, 17, "corv_navy")
    return m


def handcar():
    """The pump trolley. It only goes thirty feet but it goes."""
    m = model(62, 92, 40)
    for x in (-19, 15):
        for y in (-26, 22):
            gx, gy, gz = m._grid()
            m.fill((np.hypot(gy - y, gz - 7) < 7) & (gx > x) & (gx < x + 4), "gunmetal")
            m.fill((np.hypot(gy - y, gz - 7) < 2.4) & (gx > x - 1) & (gx < x + 5), "brass")
    m.box(-22, -38, 11, 22, 38, 14, "wood_warm")
    X, Y = K.xy(m)
    m.g[(np.abs(X) < 22) & (np.abs(Y) < 38) & (np.floor(Y) % 6 == 0), 13] = M["bark"]
    for x in (-5, 3):
        m.box(x, -4, 14, x + 2, 4, 32, "red2")
    line3(m, (0, -28, 28), (0, 28, 36), "red", r=1.6)
    for y, z in ((-28, 28), (28, 36)):
        line3(m, (-14, y, z), (14, y, z), "wood_warm2", r=1.4)
    crate(m, -20, 14, -6, 34, 14, 8)
    lantern(m, 15, -32, 14, "lamp_red", "gunmetal2")
    return m


# ================================================================ the Harrow


def harrow_deck():
    """Mats where you fall, chalk where you did not, and a green line of
    footprints that only goes one way: out of the back."""
    d, at, top = deck(SHAPES["harrow"], "floor3")
    n = grain(d, 6)
    bridge(d, at, "floor3", "dark", "war_red2")
    h = at["hab"]
    d.put(h, "ter_conc")
    d.put(h & (n > 0.8), "ter_gravel")
    d.plates(h, (4.2, 8.5, 12.8), (8.6,), "hdeck")
    d.put(h & (n > 0.5 + np.abs(d.Y - 9.3) * 0.6) & (d.X < 7), "ivory2")       # chalk
    cr = at["crew"]
    d.put(cr, "olive2")
    d.plates(cr, (3.4, 6.8, 10.2, 13.6), (14.6,), "floor2")
    for x in (2.2, 14.8):
        for k in range(6):
            d.put(cr & d.area(x - 1.5, 13.3 + k * 0.5, x + 1.5, 13.55 + k * 0.5), "olive")
    w = at["workdeck"]
    d.planks(w, ("wood_warm2", "wood_warm", "wood_warm2"), "bark", 8, "x", 7)
    frame(d, 0.5, 18.6, 16.5, 23.6, 0.08, "war_red2")
    for x in (4.2, 12.6):
        d.put(w & (np.abs(d.X - x) < 0.04), "ivory2")
    ho = at["cargo"]
    hold(d, ho, 24, 31, ((4, 25, 2, 3), (11, 25, 2, 3)), "floor3", "dark", "war_red", 5)
    lane = d.area(6.9, 24, 10.1, 31)
    d.put(lane, "floor2")
    for y in (24.8, 26.4, 28.0):
        d.put(lane & (np.abs(d.Y - y - 0.55 + np.abs(d.X - 8.5) * 0.7) < 0.12), "lamp_green")
    hazard(d, d.area(7, 30.6, 10, 30.96), "war_red")
    d.text("GO", 7.9, 29.3, 3, "lamp_green")
    return d


def climb():
    """The wall: real rock to look at, bolted-on holds to believe in; three
    ropes, and a bell at the top."""
    m = model(214, 40, 68)
    gx, gy, gz = m._grid()
    lean = 8 + 4 * np.sin(gx * 0.06) + 3 * np.sin(gx * 0.17 + 1) + 2.5 * np.sin(gz * 0.22 + gx * 0.05)
    top = 58 + 4 * np.sin(gx * 0.08 + 2)
    m.fill((np.abs(gx) < 104) & (gy < 17) & (gy > lean - 6) & (gz < top), "rock2")
    n = np.random.RandomState(3).rand(m.sx // 4 + 1, m.sz // 4 + 1)
    nn = np.kron(n, np.ones((4, 4)))[:m.sx, :m.sz][:, None, :]
    m.fill((np.abs(gx) < 104) & (gy < 17) & (gy > lean - 6) & (gz < top) & (nn > 0.72), "rock3")
    m.fill((np.abs(gx) < 104) & (gy < 17) & (gy > lean - 6) & (gz < top) & (nn < 0.16), "rock1")
    rnd = np.random.RandomState(12)
    cols = ("neon_pink", "gold", "teal", "blue", "lamp_green", "red")
    for k in range(66):
        x, z = rnd.uniform(-98, 98), rnd.uniform(5, 54)
        i, zz = int(x + m.cx), int(z)
        col = np.nonzero(m.g[i, :, zz])[0]
        if len(col):
            y = col[0] - m.cy
            r = rnd.uniform(1.6, 2.8)
            m.ellipsoid((x, y, z), (r, 2, r * 0.8), cols[int((x + 100) / 34) % 6])
    for x, c in ((-70, "red"), (-4, "teal"), (62, "ochre")):
        line3(m, (x, -1, 60), (x + 2, -7, 4), c, r=0.8)
        m.box(x - 3, -2, 58, x + 3, 6, 62, "steel2")
        rod(m, x + 3, -10, 5, 0, 2, c)
    rod(m, 88, 0, 3.4, 58, 63, "brass")
    return m


def mats():
    """Crash mats, and someone's chalk bag."""
    m = model(206, 70, 14)
    for k, c in enumerate(("blue2", "war_red2", "blue2")):
        x = -100 + k * 67
        cushion(m, x, -30, x + 65, 30, 0, 7, c, r=4)
        m.box(x + 3, -1, 6, x + 62, 0, 7, "umbra_black2")
    X, Y = K.xy(m)
    m.g[((np.hypot((X + 20) / 13, (Y - 8) / 7) < 1) & ((X * 3 + Y * 7) % 5 < 2)), 6] = M["ivory2"]
    rod(m, 74, -12, 4, 7, 12, "teal2")
    rod(m, 74, -12, 2.6, 11, 12, "ivory")
    return m


def camp():
    """Base camp: a table of ration crates, a brew on, the mountain."""
    m = model(120, 96, 32)
    for x0, y0 in ((-26, -14), (2, -14), (-26, 2), (2, 2)):
        crate(m, x0, y0, x0 + 26, y0 + 14, 0, 13, "olive", "olive2")
    m.box(-28, -15, 13, 30, 17, 15, "wood_warm2")
    m.box(-24, -11, 15, 4, 9, 16, "ivory2")
    X, Y = K.xy(m)
    for k in range(3):
        r = np.hypot((X + 10) * 0.8, Y + 1)
        m.g[(np.abs(r - 3 - k * 2.6) < 0.6) & (X > -24) & (X < 4) & (np.abs(Y) < 10), 15] = M["rust2"]
    line3(m, (-20, -7, 16), (-8, 0, 16), "red", r=0.6)
    rod(m, 14, 2, 4, 15, 18, "gunmetal2")
    rod(m, 14, 2, 3.4, 18, 19, "fire_orange")
    rod(m, 14, 2, 5, 20, 26, "steel")
    rod(m, 14, 2, 4, 25, 26, "bark")
    for x, y in ((22, -9), (24, 10), (4, 12)):
        mug(m, x, y, 15, "war_red2")
    for x, y, c in ((-14, -33, "war_red2"), (16, -33, "olive"), (-14, 34, "olive"), (17, 34, "blue2")):
        rod(m, x, y, 9, 0, 9, c)
        rod(m, x, y, 9, 4, 6, "umbra_black2")
        rod(m, x, y, 7, 9, 10, c)
    m.ellipsoid((46, -20, 8), (10, 8, 8), "ochre")                              # a pack, an axe on it
    m.box(40, -28, 4, 52, -24, 12, "bark2")
    line3(m, (42, -26, 2), (46, -14, 20), "wood_warm", r=0.8)
    line3(m, (42, -13, 20), (52, -15, 20), "steel", r=0.9)
    return m


def ropes():
    """Every rope has a name and a date. The one by itself has retired."""
    m = model(104, 24, 50)
    m.box(-48, 6, 2, 48, 9, 46, "war_gun")
    m.box(-48, 4, 44, 48, 9, 46, "war_red2")
    gx, gy, gz = m._grid()
    for k, c in enumerate(("red", "teal2", "ochre", "blue2", "lamp_green", "neon_pink2", "fabric_oat2")):
        x = -42 + k * 13 + (5 if k == 6 else 0)
        front(m, x - 1, x + 1, 38, 40, "steel", proud=5)
        r = np.hypot((gx - x) * 1.25, (gz - 27) * 0.72)
        m.fill((r < 8.6) & (r > 5) & (gy > 1) & (gy < 6), c)
        m.fill((np.abs(gx - x) < 6) & (np.abs(gz - 32) < 1.6) & (gy > 0) & (gy < 6) & (r < 9.6), "ivory2")
        front(m, x - 3, x + 3, 9, 13, "ivory")
    return m


def ledge():
    """A portaledge: what you sleep in halfway up something."""
    m = model(40, 70, 48)
    m.box(-17, -33, 7, 17, 33, 9, "war_red2")
    for x in (-17, 15):
        m.box(x, -33, 7, x + 2, 33, 10, "steel")
    for y in (-33, 31):
        m.box(-17, y, 7, 17, y + 2, 10, "steel")
    for x in (-12, 9):
        m.box(x, -28, 0, x + 3, -25, 7, "gunmetal2")
        m.box(x, 24, 0, x + 3, 27, 7, "gunmetal2")
    cushion(m, -14, -31, 14, 30, 9, 13, "ochre", r=5)
    for y in range(-26, 14, 7):
        m.box(-14, y, 12, 14, y + 1, 13, "ochre2")
    cushion(m, -11, 17, 11, 28, 12, 16, "ivory2", r=3)
    return m


def packing():
    """The packing table: one canopy laid out flat, half its lines dressed.
    Nobody may talk to the packer."""
    m = model(250, 78, 26)
    table(m, -118, -28, 118, 28, 15, "wood_warm", "war_gun", "war_gun2", 1)
    X, Y = K.xy(m)
    t = np.clip((X + 108) / 130.0, 0, 1)
    fan = (X > -108) & (X < 22) & (np.abs(Y) < 24 * (1 - t) ** 0.6 + 2.5)
    g = np.floor((Y / (24 * (1 - t) ** 0.6 + 2.6) + 1) * 4.5)
    for k in range(9):
        m.g[fan & (g == k), 15:17] = M[("war_red", "ivory")[k % 2]]
    m.g[fan & (np.hypot(X + 108, Y) < 5), 15:17] = M["olive"]
    for k in range(-3, 4):
        line3(m, (22, k * 0.8, 16), (70, k * 3, 16), "ivory2", r=0.5)
    boxes(m, ((70, -13, 15, 92, 13, 23, "olive2"), (72, -11, 21, 90, 11, 24, "olive"), (78, -13, 15, 81, 13, 25, "bark2")))
    m.box(96, -20, 15, 112, -12, 16, "ivory")
    m.box(98, 6, 15, 108, 18, 21, "war_red2")
    line3(m, (30, 18, 15.6), (60, 18, 15.6), "steel", r=0.8)
    return m


def harrow_shop():
    """Harness, buckles, springs: things that have to work once."""
    m = model(150, 34, 52)
    bench(m, -72, -10, 72, 12, 17, "wood_warm2", "war_gun", "war_gun2")
    m.box(-72, 13, 20, 72, 15, 50, "war_gun2")
    gx, gy, gz = m._grid()
    for k in range(6):                                                        # harnesses on hooks
        x = -62 + k * 15
        front(m, x - 1, x + 1, 47, 48, "steel", proud=4)
        q = (np.abs(np.hypot((gx - x) * 1.1, (gz - 36) * 0.62) - 5.6) < 1) & (gy > 9) & (gy < 13)
        m.fill(q, ("war_red", "ochre", "teal2")[k % 3])
        front(m, x - 5, x + 5, 34, 36, "umbra_black2", proud=3)
        front(m, x - 1, x + 1, 34, 36, "steel", proud=4)
    toolwall(m, 28, 72, 12, 22, 48, "war_gun", 31, ("war_red", "ochre", "ivory2"))
    vice(m, 60, -2, 17, "war_red2")
    for k in range(5):
        x = -56 + k * 9
        m.box(x, -6, 17, x + 7, 2, 19, "ivory2")
        rod(m, x + 3.5, -2, 2, 19, 21, ("steel", "brass", "gunmetal")[k % 3])
    rod(m, 14, 0, 5, 17, 24, "ochre")
    rod(m, 14, 0, 2, 24, 25, "dark")
    m.box(28, -7, 17, 46, 4, 22, "gunmetal2")
    m.box(30, -5, 21, 44, 2, 23, "teal2")
    return m


def jump_packs():
    """Jump packs on their stands, checked, checked again."""
    m = model(44, 150, 46)
    for k, y in enumerate((-56, -18, 20, 58)):
        m.box(-10, y - 10, 0, 12, y + 10, 3, "gunmetal2")
        m.box(4, y - 2, 3, 8, y + 2, 30, "steel2")
        m.box(-8, y - 9, 14, 5, y + 9, 34, "war_gun")
        m.box(-9, y - 7, 18, -7, y + 7, 30, "war_red2")
        for s in (-1, 1):
            m.cylinder((-2, y + s * 12, 10), 4.4, 24, "z", "olive")
            m.cylinder((-2, y + s * 12, 5), 3, 5, "z", "soot", r2=4)
            rod(m, -2, y + s * 12, 3, 34, 36, "war_red")
        m.box(-9, y - 2, 31, -6, y + 2, 34, "lamp_green" if k != 2 else "lamp_red")
    return m


PIECES = {
    "dreadminer": {"beds": beds, "canes": canes, "show": show, "shed": shed, "canteen": canteen, "scarecrow": scarecrow,
                   "wheel": wheel, "shop": drill_shop, "mill": mill, "hoist": hoist_,
                   "cot_a": lambda: cot(OPT, "opt_iron2", "ivory2", "opt_yellow2", "ivory", None, 6),
                   "cot_b": lambda: cot(OPT, "opt_iron2", "ivory2", "red2", "ochre", bear, 5),
                   "cot_c": lambda: cot(OPT, "opt_iron2", "ivory2", "atlas_green2", "ivory2", book, 9)},
    "forge": {"supper": glass_supper, "vases": vases, "pane": pane, "furnace": furnace, "marver": marver, "floats": floats, "shop": glass_shop,
              "cot_a": lambda: cot(OPT, "opt_iron2", "ivory2", "teal2", "ivory", None, 6),
              "cot_b": lambda: cot(OPT, "opt_iron2", "ivory2", "rust2", "ochre", book, 5)},
    "tender": {"levers": levers, "stove": coal_stove, "booth": booth, "signals": signals, "cradle": cradle, "spares": spares,
               "shop": tender_shop, "handcar": handcar,
               "cot_a": lambda: cot(CRV, "bark", "ivory", "red2", "corv_gold", None, 6),
               "cot_b": lambda: cot(CRV, "bark", "ivory", "atlas_green2", "ivory", book, 5)},
    "harrow": {"wall": climb, "mats": mats, "camp": camp, "ropes": ropes, "ledge": ledge, "packing": packing, "shop": harrow_shop, "packs": jump_packs},
}
DECKS = {"dreadminer": dreadminer_deck, "forge": forge_deck, "tender": tender_deck, "harrow": harrow_deck}
