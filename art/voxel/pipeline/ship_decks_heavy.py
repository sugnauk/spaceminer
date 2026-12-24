"""Galaxy at Large: the hand-drawn decks of seven large haulers, salvagers and
miners (vx_sk_<ship>_*). Same rules as ship_decks_large.py; plans in
godot/src/stations/ship_decks_heavy.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| stevedore | a bowling alley | pins, balls, shoes, booth; shop, setter, turning |
| dray | a flower market | stall_a to c, trike, breakfast; shop, glasshouse, buckets |
| teamster | a skate park | halfpipe, funbox, sofa pit; shop, deckpress, ramp |
| dredger | an antiques barn | banquet, curios, armour, horn, rugs; shop, harpsichord, dresser |
| capstan | a tattoo parlour | flash, chair, counter; shop, plate, drum |
| dragline | a fossil dig | skeleton, drawers, digtable; shop, block, jackets, skull |
| cauldron | a chili kitchen | range, strings, bar, peppers; shop, cauldron, copper |
"""
from ship_decks_kit import (ATL, K, M, OPT, TID, bear, bench, book, books, bridge, bush, chair, checks, cot, crate, cushion, deck, frame, front, grain, hazard, hold, jars, line3, model, mug, np, plate, rod, rug, shelves, stool, table, toolwall, trays, vice)

SHAPES = {
    "stevedore": (15, [("nose", 2, 3), ("bridge", 3, 3), ("hab", 7, 0), ("crew", 5, 0), ("workdeck", 6, 0), ("cargo", 13, 0)]),
    "dray": (19, [("nose", 2, 5), ("bridge", 3, 5), ("hab", 7, 1), ("crew", 6, 0), ("workdeck", 8, 0), ("cargo", 16, 0)]),
    "teamster": (17, [("nose", 2, 4), ("bridge", 3, 4), ("hab", 6, 0), ("crew", 5, 0), ("hall", 3, 7), ("workdeck", 8, 4), ("cargo", 7, 4), ("hall", 2, 7), ("cargo", 13, 5)]),
    "dredger": (19, [("nose", 2, 5), ("bridge", 3, 5), ("hab", 7, 0), ("crew", 5, 0), ("workdeck", 6, 0), ("cargo", 7, 0)]),
    "capstan": (19, [("nose", 2, 6), ("bridge", 3, 6), ("hab", 6, 1), ("workdeck", 6, 0), ("cargo", 6, 0)]),
    "dragline": (17, [("nose", 2, 4), ("bridge", 3, 4), ("hab", 8, 3), ("crew", 6, 0), ("workdeck", 10, 0), ("cargo", 13, 0)]),
    "cauldron": (19, [("nose", 2, 5), ("bridge", 3, 5), ("hab", 8, 0), ("crew", 5, 0), ("workdeck", 6, 0), ("cargo", 6, 0)]),
}


def polar(d, x, y):
    return np.hypot(d.X - x, d.Y - y), np.degrees(np.arctan2(d.Y - y, d.X - x))


# ================================================================ the Stevedore


def stevedore_deck():
    """Two lanes of real maple, waxed by whoever lost."""
    d, at, top = deck(SHAPES["stevedore"], "floor3")
    n = grain(d, 121)
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hab"]
    d.put(h, "teal2")
    for i in range(60):                                                       # the carpet every alley has
        x, y, t = (i * 3.77) % 15, 5.1 + (i * 1.93) % 6.8, i * 0.9
        c = ("neon_pink", "gold", "ivory", "blue2")[i % 4]
        d.put(h & (d.line(x, y, x + 0.3 * np.cos(t), y + 0.3 * np.sin(t), 0.06) if i % 3 else (np.abs(np.hypot(d.X - x, d.Y - y) - 0.13) < 0.035)), c)
    for y in (8.75, 10.45):
        ln = d.area(3.4, y - 0.62, 14.9, y + 0.62)
        d.put(d.area(3.4, y - 0.82, 14.9, y + 0.82), "umbra_black2")
        d.planks(ln, ("wood_warm", "ochre2", "wood_warm"), "wood_warm2", 5, "x", int(y * 7))
        d.put(ln & (np.abs(d.X - 4.9) < 0.04), "umbra_black")
        for k in range(5):
            d.put(ln & (np.abs(d.Y - y - (k - 2) * 0.2) < 0.045) & (np.abs(d.X - 7.3 + abs(k - 2) * 0.22) < 0.14), "bark2")
    c = at["crew"]
    d.planks(c, ("wood_warm2", "bark"), "bark2", 9, "x", 13)
    r, a = polar(d, 7.5, 14.9)
    d.put(c & (r < 1.5), "umbra_black2", 1)
    for x, y in ((7.15, 14.5), (7.65, 14.4), (7.5, 14.85)):
        d.put(c & (np.hypot(d.X - x, d.Y - y) < 0.15), "teal")
    w = at["workdeck"]
    d.put(w, "floor3")
    d.plates(w, (3, 6, 9, 12), (20,), "dark", "hdeck2")
    hazard(d, d.area(5.0, 19.0, 10.0, 22.4) & ~d.area(5.15, 19.15, 9.85, 22.25), "ochre")
    hold(d, at["cargo"], 23, 36, ((0, 24, 5, 10), (10, 24, 5, 10)), "floor3", "dark", "copper", 71)
    ho = at["cargo"]
    for i in range(4):                                                        # ten pins, down the middle
        for j in range(i + 1):
            x, y = 7.5 + (j - i / 2.0) * 0.95, 31.6 - i * 0.9
            d.put(ho & (np.hypot(d.X - x, d.Y - y) < 0.3), "ivory")
            d.put(ho & (np.abs(np.hypot(d.X - x, d.Y - y) - 0.17) < 0.045), "red2")
    return d


def pin(m, x, y, z, k=1.0, lying=False):
    if lying:
        m.ellipsoid((x, y, z + 2 * k), (4.4 * k, 2 * k, 2 * k), "ivory")
        m.ellipsoid((x + 5 * k, y, z + 2 * k), (2.4 * k, 1.3 * k, 1.3 * k), "ivory")
        return
    for t in range(int(13 * k)):
        u = t / (13.0 * k)
        rod(m, x, y, k * (1.4 + 1.3 * np.sin(np.pi * min(1, u * 1.35 + 0.12))) if u < 0.72 else k * 1.5, z + t, z + t + 1, "red" if 0.55 < u < 0.7 else "ivory")


def pins(down):
    def make():
        m = model(60, 60, 44)
        for i in range(4):
            for j in range(i + 1):
                k = i * (i + 1) // 2 + j
                if down and k in (1, 2, 4, 7):
                    if k in (2, 7):
                        pin(m, -14 + i * 7, (j - i / 2.0) * 8, 0, 1.0, True)
                    continue
                pin(m, -14 + i * 7, (j - i / 2.0) * 8, 0, 1.15)
        for y in (-25, 23):
            m.box(-22, y, 0, 26, y + 2, 26, "teal2")
        m.box(22, -25, 0, 26, 25, 30, "umbra_black2")
        m.box(8, -26, 28, 27, 26, 40, "red2")
        front(m, 9, 26, 31, 37, "ivory", proud=1)
        for k in range(3):
            front(m, 11 + k * 5, 13 + k * 5, 32, 36, ("red", "teal", "gold")[k], proud=2)
        return m
    return make


def ballrack():
    """The return. The purple one has no thumb hole; do not ask."""
    m = model(34, 92, 26)
    m.box(-11, -42, 0, 11, 42, 10, "umbra_black2")
    m.box(-12, -43, 9, 12, 43, 12, "copper")
    m.box(-8, -39, 11, 8, 39, 12, "empty")
    for k, c in enumerate(("red", "teal", "umbra_violet", "corv_navy", "neon_pink", "ochre")):
        y = -33 + k * 13
        m.ellipsoid((0, y, 15), (6, 6, 6), c)
        for dx, dy in ((-1, -1), (1.4, -1), (0, 1.4)):
            m.ellipsoid((dx, y + dy, 21), (0.8, 0.8, 0.8), "umbra_black")
    return m


def shoes():
    """Shoes on the left, regrets on the right."""
    m = model(128, 40, 62)
    shelves(m, -60, 60, 6, 18, (18, 30, 42), "wood_warm2", "bark")
    cols = ("red2", "teal2", "ivory", "ochre", "corv_navy")
    for i, z in enumerate((18, 30, 42)):
        for k in range(11):
            x = -56 + k * 10.4
            c = cols[(k * 3 + i) % 5]
            for s in (0, 4):
                m.box(x + s, 7, z, x + s + 3, 14, z + 3, c)
                m.box(x + s, 11, z + 3, x + s + 3, 14, z + 5, c)
                m.box(x + s, 6, z, x + s + 3, 7, z + 1, "ivory")
    m.box(-60, -16, 0, 60, -4, 18, "teal2")
    m.box(-62, -18, 18, 62, -3, 21, "copper")
    for k in range(6):
        front(m, -56 + k * 20, -42 + k * 20, 4, 14, "gunmetal", proud=1)
    m.box(28, -14, 21, 46, -5, 30, "gunmetal2")                                 # the till
    front(m, 30, 44, 23, 27, "lamp_green")
    pin(m, -48, -10, 21, 1.1)
    for x, c in ((-20, "red2"), (-10, "red2")):
        m.box(x, -14, 21, x + 6, -6, 24, c)
        m.box(x, -9, 24, x + 6, -6, 27, c)
    mug(m, 8, -10, 21, "ochre")
    return m


def alley_booth():
    m = model(92, 92, 34)
    for s in (-1, 1):
        cushion(m, -38, min(s * 28, s * 18), 38, max(s * 28, s * 18), 0, 12, "red2", r=3)
        cushion(m, -38, min(s * 37, s * 28), 38, max(s * 37, s * 28), 0, 24, "red2", r=3)
        for x in (-20, 0, 20):
            m.box(x, min(s * 28, s * 19), 11, x + 1, max(s * 28, s * 19), 12.5, "ivory2")
    table(m, -30, -12, 30, 12, 15, "ivory2", "copper", "copper", 3)
    plate(m, -18, -4, 15, "ochre", "red2")
    plate(m, 14, 5, 15, "rusty", "red2")
    for x, y, c in ((-6, 5, "red"), (2, -6, "teal"), (24, -6, "ochre")):
        rod(m, x, y, 2.4, 15, 21, c)
        rod(m, x, y, 0.5, 21, 25, "ivory")
    m.box(-28, 4, 15, -18, 10, 16, "ivory")
    return m


def alley_shop():
    """A pin takes four hours. A bad mood takes one frame."""
    m = model(168, 34, 58)
    bench(m, -80, -10, 80, 12, 17, "wood_warm2", "gunmetal2", "teal2")
    m.box(-80, 13, 20, 80, 15, 55, "teal2")
    for z in (30, 43):
        m.box(-78, 6, z - 2, 6, 14, z, "bark")
    for k in range(8):
        pin(m, -72 + k * 10, 10, 30, 0.95)
    for k, c in enumerate(("red", "ochre", "umbra_violet", "teal", "corv_navy", "neon_pink")):
        m.ellipsoid((-70 + k * 13, 9, 48), (4.6, 4.6, 4.6), c)
    toolwall(m, 14, 80, 12, 24, 54, "bark", 41, ("copper", "ochre", "ivory2"))
    vice(m, 62, -3, 17, "teal2")
    m.ellipsoid((-54, -2, 23), (6, 6, 6), "corv_navy")                           # drilling a ball
    rod(m, -54, -2, 7, 17, 19, "steel")
    m.cylinder((-30, -2, 22), 3.4, 30, "x", "wood_warm", r2=2)
    m.box(-34, -6, 17, -30, 3, 27, "gunmetal")
    m.box(0, -6, 17, 4, 3, 27, "gunmetal")
    trays(m, 14, -5, 17, ("steel", "copper", "brass"), 8)
    return m


def setter():
    """The setter, out for service. Ten cups, a chain, a temper."""
    m = model(150, 96, 60)
    for x in (-62, 58):
        for y in (-36, 34):
            m.box(x, y, 0, x + 4, y + 4, 54, "copper")
    for y in (-36, 34):
        m.box(-62, y, 50, 62, y + 4, 54, "copper")
    m.box(-62, -36, 50, -58, 38, 54, "copper")
    m.box(58, -36, 50, 62, 38, 54, "copper")
    m.box(-50, -28, 24, 34, 30, 28, "gunmetal")
    for i in range(4):
        for j in range(i + 1):
            x, y = -40 + i * 18, 1 + (j - i / 2.0) * 15
            rod(m, x, y, 6, 22, 31, "steel")
            rod(m, x, y, 4.4, 26, 31, "umbra_black")
            if (i + j * 2) % 3:
                pin(m, x, y, 9, 1.0)
                rod(m, x, y, 1.4, 22, 34, "ivory")
    gx, gy, gz = m._grid()
    r = np.hypot(gx - 46, gz - 30)
    a = np.degrees(np.arctan2(gz - 30, gx - 46))
    m.fill((np.abs(gy + 26) < 3) & (r < 15 + 1.6 * (np.mod(a, 20) < 10)), "copper")
    m.fill((np.abs(gy + 26) < 3) & (r < 11) & (r > 5) & (np.mod(a, 72) > 16), "empty")
    m.box(40, -10, 0, 58, 24, 22, "teal2")
    m.box(-56, -46, 0, -38, -38, 9, "red2")
    return m


# ================================================================ the Dray


def dray_deck():
    """Wet cobbles and petals. Every hold she has ever run smells of lilies."""
    d, at, top = deck(SHAPES["dray"], "hdeck2")
    n = grain(d, 131)
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hab"]
    row = np.floor(d.Y * 3.2)
    x = d.X * 3.2 + (row % 2) * 0.5
    d.put(h, "ter_conc2")
    d.put(h & (np.mod(np.floor(x) * 5 + row * 3, 7) < 3), "ter_gravel")
    d.put(h & ((np.mod(x, 1) < 0.09) | (np.mod(d.Y * 3.2, 1) < 0.11)), "hdeck")
    rnd = np.random.RandomState(7)
    for i in range(170):
        px, py = rnd.uniform(1.2, 17.8), rnd.uniform(5.7, 11.8)
        d.put(h & (np.hypot((d.X - px) / 1.5, d.Y - py) < 0.05), ("neon_pink", "ivory", "red", "gold", "leaf3")[i % 5])
    for px, py in ((6.6, 10.2), (12.6, 8.4)):
        d.put(blob(d, px, py, 0.7, 0.28), "liq_puddle")
    c = at["crew"]
    d.planks(c, ("wood_warm", "wood_warm2"), "bark", 8, "y", 71)
    rug(d, 7.2, 13.6, 11.8, 17.2, "atlas_green2", "ivory", 0.3, "ivory")
    for i in range(18):
        t = i * 0.349
        px, py = 9.5 + 1.75 * np.cos(t), 15.4 + 1.3 * np.sin(t)
        d.put(c & (np.hypot(d.X - px, d.Y - py) < 0.13), ("neon_pink", "gold", "ivory")[i % 3], 1)
        d.put(c & (np.hypot(d.X - px, d.Y - py) < 0.045), "ochre2", 1)
    w = at["workdeck"]
    d.put(w, "ter_conc")
    d.plates(w, (3.2, 6.4, 9.6, 12.8, 16), (20.6, 23.2), "hdeck")
    d.put(w & (n > 0.94), "ter_dirt2")
    d.put(w & (np.hypot((d.X - 9.6) / 3.6, (d.Y - 22.6) / 1.9) + (n - 0.5) * 0.5 < 0.9), "ter_dirt")
    hold(d, at["cargo"], 26, 42, ((0, 27, 7, 8), (12, 27, 7, 8)), "hdeck2", "dark", "atlas_cream", 73)
    ho = at["cargo"]
    r, a = polar(d, 9.5, 38.2)                                                 # a daisy, four tiles wide
    d.put(ho & (r < 2.1 * np.abs(np.cos(np.radians(a * 6))) ** 0.5) & (r > 0.4), "ivory2")
    d.put(ho & (r < 0.65), "ochre")
    return d


def blob(d, x, y, a, b, k=0.25):
    return ((d.X - x) / a) ** 2 + ((d.Y - y) / b) ** 2 + k * np.sin(d.X * 9 + d.Y * 7) < 1


def bucket(m, x, y, z, mats, seed, r=6, h=9, spread=8):
    """A zinc bucket of one kind of flower."""
    for t in range(h):
        rod(m, x, y, r - 1.4 + 1.4 * t / h, z + t, z + t + 1, "steel" if t != h - 2 else "steel2")
    rnd = np.random.RandomState(seed)
    m.ellipsoid((x, y, z + h + 3), (spread * 0.8, spread * 0.8, 4), "leaf2")
    for _ in range(15):
        a, q = rnd.uniform(0, 6.28), spread * np.sqrt(rnd.rand())
        m.ellipsoid((x + q * np.cos(a), y + q * np.sin(a), z + h + 6 + rnd.uniform(0, 4)), (1.9, 1.9, 1.7), mats[rnd.randint(len(mats))])


FLOWERS = (("red", "red"), ("neon_pink", "ivory"), ("gold", "ochre"), ("ivory", "ivory"), ("umbra_violet", "neon_pink"), ("fire_orange", "gold"), ("teal", "ivory"), ("blue", "umbra_violet"))


def stall(cloth, seed):
    def make():
        m = model(128, 74, 70)
        gx, gy, gz = m._grid()
        for x in (-56, 54):
            rod(m, x, 20, 1.4, 0, 54, "wood_warm")
        m.box(-54, -2, 0, 54, 20, 14, "wood_warm2")
        m.box(-54, -18, 0, 54, -2, 7, "wood_warm")
        for k in range(6):
            bucket(m, -45 + k * 18, 9, 14, FLOWERS[(k * 3 + seed) % 8], seed * 10 + k)
            bucket(m, -45 + k * 18, -10, 7, FLOWERS[(k * 5 + seed + 2) % 8], seed * 20 + k)
        z0 = 54 + (gy - 18) * 0.3
        q = (np.abs(gx) < 58) & (gy > 14) & (gy < 34) & (np.abs(gz - z0) < 1.4)
        m.fill(q, "ivory")
        m.fill(q & (np.mod(gx, 14) < 7), cloth)
        m.fill((np.abs(gx) < 58) & (gy > 12) & (gy < 15) & (gz > 49 - 2.6 * np.abs(np.sin(gx * 0.22))) & (gz < 54), cloth)
        m.box(-8, -20, 1, 8, -18, 7, "umbra_black2")
        front(m, -6, 6, 3, 5, "ivory", proud=0)
        return m
    return make


def trike():
    """The delivery trike. Bell, basket, no brakes to speak of."""
    m = model(100, 60, 48)
    gx, gy, gz = m._grid()

    def wheel(x, y, R):
        r = np.hypot(gx - x, gz - R)
        a = np.degrees(np.arctan2(gz - R, gx - x))
        m.fill((np.abs(gy - y) < 1.2) & (r < R) & (r > R - 2), "umbra_black")
        m.fill((np.abs(gy - y) < 0.7) & (r < R - 2) & (np.mod(a, 45) < 100.0 / np.maximum(r, 3) / 2), "steel")

    wheel(-32, 0, 11)
    wheel(20, -20, 9)
    wheel(20, 20, 9)
    m.box(2, -17, 11, 42, 17, 21, "atlas_green")
    m.box(0, -18, 20, 43, 18, 22, "atlas_cream")
    line3(m, (-32, 0, 11), (-20, 0, 24), "red2", r=1.4)
    line3(m, (-20, 0, 24), (2, 0, 14), "red2", r=1.4)
    line3(m, (-32, 0, 11), (0, 0, 12), "red2", r=1.4)
    line3(m, (-20, 0, 24), (-22, 0, 31), "steel", r=1)
    m.box(-28, -4, 30, -17, 4, 33, "bark")
    line3(m, (0, 0, 22), (-4, 0, 34), "steel", r=1)
    line3(m, (-6, -11, 35), (-6, 11, 35), "steel", r=1.1)
    for k in range(6):
        bucket(m, 9 + (k % 3) * 13, -8 + (k // 3) * 16, 18, FLOWERS[k], 40 + k, 5, 6, 6.5)
    return m


def breakfast():
    """Coffee among the stock. The tablecloth is a customs form."""
    m = model(112, 100, 34)
    rod(m, 0, 0, 24, 13, 15, "atlas_cream")
    rod(m, 0, 0, 22, 14, 15.5, "ivory")
    rod(m, 0, 0, 3, 0, 13, "atlas_green2")
    rod(m, 0, 0, 10, 0, 2, "atlas_green2")
    bucket(m, 0, 1, 15, ("ivory", "gold", "neon_pink"), 77, 4, 6, 6)
    for k in range(4):
        t = np.radians(20 + k * 90)
        plate(m, 16 * np.cos(t), 16 * np.sin(t), 15, ("ochre", "rusty")[k % 2], "atlas_green2")
        t2 = np.radians(k * 90)
        chair(m, 40 * np.cos(t2), 37 * np.sin(t2), ("atlas_green2", "ochre")[k % 2], (3, 0, 1, 2)[k])
    return m


def florist_shop():
    """Ribbon by the mile, wire, wax, and a drawer of cards already signed."""
    m = model(200, 34, 60)
    bench(m, -96, -10, 96, 12, 17, "wood_warm", "atlas_green2", "atlas_green")
    m.box(-96, 13, 20, 96, 15, 57, "atlas_green2")
    line3(m, (-92, 9, 48), (0, 9, 48), "steel", r=0.8)
    for k in range(9):                                                        # ribbon
        m.cylinder((-90 + k * 10, 9, 48), 4.6, 7, "x", ("red", "ivory", "gold", "teal", "neon_pink", "umbra_violet", "blue", "ochre", "red2")[k])
    for k in range(9):
        front(m, -87 + k * 10, -85 + k * 10, 30 + (k * 3) % 6, 45, ("red", "ivory", "gold", "teal", "neon_pink", "umbra_violet", "blue", "ochre", "red2")[k], proud=1)
    toolwall(m, 8, 60, 12, 24, 56, "bark", 43, ("red2", "ochre", "atlas_cream"))
    for k in range(3):                                                        # drying, heads down
        m.ellipsoid((68 + k * 11, 8, 33), (4.4, 3, 5), FLOWERS[k + 3][0])
        line3(m, (68 + k * 11, 9, 38), (68 + k * 11, 9, 52), "leaf2", r=1)
    m.box(-70, -7, 17, -38, 5, 18, "fabric_oat")                                 # one half wrapped
    line3(m, (-64, -1, 19), (-48, -1, 20), "leaf2", r=1.6)
    for k in range(7):
        m.ellipsoid((-46 + (k % 3) * 3, -4 + (k * 5) % 8, 20), (2.2, 2.2, 2), ("red", "ivory")[k % 2])
    for k in range(4):
        rod(m, -22 + k * 11, 0, 3.4, 17, 25 - k, ("ivory2", "teal2", "rust2", "steel")[k])
    vice(m, 40, -3, 17, "atlas_green2")
    return m


def glasshouse():
    """The propagator: a greenhouse small enough to argue with."""
    m = model(150, 104, 62)
    gx, gy, gz = m._grid()
    m.box(-66, -44, 0, 66, 44, 12, "rust2")
    for z in (3, 7):
        front(m, -66, 66, z, z, "ter_conc2")
    m.box(-62, -40, 11, 62, 40, 12, "ter_dirt2")
    rnd = np.random.RandomState(8)
    for i in range(8):
        for j in range(3):
            x, y = -54 + i * 15.4, -28 + j * 27
            k = rnd.randint(3)
            if k == 0:
                bush(m, ((x, y, 18, 7),), i * 3 + j)
                for _ in range(5):
                    m.ellipsoid((x + rnd.uniform(-5, 5), y + rnd.uniform(-5, 5), 24), (1.8, 1.8, 1.6), ("neon_pink", "red")[i % 2])
            elif k == 1:
                for s in range(4):
                    line3(m, (x, y, 12), (x + rnd.uniform(-5, 5), y + rnd.uniform(-5, 5), 25), "leaf2", r=0.8)
                    m.ellipsoid((x + rnd.uniform(-5, 5), y + rnd.uniform(-5, 5), 27), (2.4, 2.4, 2), ("gold", "ivory", "umbra_violet")[j])
            else:
                bush(m, ((x, y, 16, 6),), i + j, ("leaf3", "leaf2", "leaf3"))
    for x in (-66, -22, 22, 64):                                              # the frame only; the glass is out
        for y in (-44, 42):
            m.box(x, y, 12, x + 2, y + 2, 38, "ivory")
        line3(m, (x + 1, -43, 38), (x + 1, 0, 58), "ivory", r=1)
        line3(m, (x + 1, 43, 38), (x + 1, 0, 58), "ivory", r=1)
    for y in (-44, 42):
        m.box(-66, y, 37, 66, y + 2, 39, "ivory")
    m.box(-66, -1, 57, 66, 1, 59, "ivory")
    return m


def buckets():
    m = model(44, 150, 40)
    m.box(-16, -70, 0, 16, 70, 4, "wood_warm2")
    m.box(0, -70, 4, 16, 70, 11, "wood_warm")
    for k in range(7):
        bucket(m, 8, -60 + k * 20, 11, FLOWERS[(k * 3 + 1) % 8], 60 + k)
        bucket(m, -9, -56 + k * 19, 4, FLOWERS[(k * 5) % 8], 70 + k, 5, 7, 6.5)
    return m


# ================================================================ the Teamster


def teamster_deck():
    """Smooth concrete, scuffs, wax, and paint that says who was here."""
    d, at, top = deck(SHAPES["teamster"], "ter_conc")
    n = grain(d, 141)
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hab"]
    d.put(h, "ter_conc2")
    d.plates(h, (4.2, 8.5, 12.8), (8,), "ter_conc")
    for i, (x, y, L, t, c) in enumerate(((2, 9.6, 5, 0.1, "teal"), (7.6, 7.4, 4.2, 0.5, "neon_pink"), (12, 9.8, 4, -0.2, "gold"))):
        u = (d.X - x) * np.cos(t) + (d.Y - y) * np.sin(t)
        v = -(d.X - x) * np.sin(t) + (d.Y - y) * np.cos(t)
        for k in range(3):
            d.put(h & (u > 0) & (u < L - k * 0.3) & (np.abs(v - 0.3 * np.sin(u * 2 + i) - k * 0.17) < 0.055), (c, "ivory", "umbra_black2")[k])
    c = at["crew"]
    checks(d, c, "umbra_black2", "ivory2", 16)
    rug(d, 6.2, 12.6, 10.8, 15.2, "red2", "gold", 0.1, "ivory2")
    for k in ("hall", "hall2"):
        d.put(at[k], "ter_conc")
        d.put(at[k] & (np.abs(d.X - 8.5) < 0.05) & (np.mod(d.Y, 0.6) < 0.35), "gold")
    w = at["workdeck"]
    d.planks(w, ("wood_warm", "wood_warm2", "ochre2"), "bark", 10, "x", 83)
    d.put(w & (np.hypot((d.X - 8.2) / 3.0, (d.Y - 24.4) / 1.6) < 1) & (n > 0.76), "ivory2")
    hold(d, at["cargo"], 27, 34, ((4, 28, 3, 5), (10, 28, 3, 5)), "hdeck2", "dark", "atlas_cream", 81)
    hold(d, at["cargo2"], 36, 49, ((5, 37, 2, 11), (10, 37, 2, 11)), "hdeck2", "dark", "atlas_cream", 85)
    ho = at["cargo2"]
    for k, cc in enumerate(("teal", "neon_pink", "gold")):                       # a run of arrows down the train
        for y in (38.4, 41.4, 44.4):
            d.put(ho & (np.abs(d.Y - y - k * 0.42 + np.abs(d.X - 8.5) * 0.8) < 0.13) & (np.abs(d.X - 8.5) < 1.1), cc)
    return d


def halfpipe():
    """Nine tiles of plywood and nerve. Riders by the airlock wait their
    turn."""
    m = model(262, 100, 46)
    gx, gy, gz = m._grid()
    t = np.clip((np.abs(gx) - 62) / 48.0, 0, 1)
    z0 = 2 + 36 * (1 - np.sqrt(np.clip(1 - t ** 2, 0, 1)))
    z0 = np.where(np.abs(gx) > 110, 38, z0)
    b = (np.abs(gx) < 128) & (np.abs(gy) < 40)
    m.fill(b & (gz < z0), "wood_warm2")
    m.fill(b & (gz < z0) & (gz >= z0 - 1.6), "wood_warm")
    m.fill(b & (gz < z0) & (gz >= z0 - 1.6) & (np.mod(np.abs(gx), 24) < 1), "bark")
    m.fill((np.abs(np.abs(gx) - 109) < 1.6) & (np.abs(gy) < 40) & (np.abs(gz - 38) < 1.8), "steel")
    for s in (-1, 1):
        for y in (-39, 38):
            line3(m, (s * 126, y, 38), (s * 126, y, 45), "gunmetal", r=0.9)
        line3(m, (s * 126, -39, 45), (s * 126, 38, 45), "gunmetal", r=0.9)
    q = b & (gz < z0) & (gz >= z0 - 1.2)
    for x, c, R in ((-38, "teal", 17), (8, "neon_pink", 20), (46, "gold", 13)):       # paint
        r = np.hypot(gx - x, (gy + 4) * 1.1)
        a = np.arctan2(gy + 4, gx - x)
        m.fill(q & (r < R * (0.75 + 0.25 * np.cos(a * 5))), c)
        m.fill(q & (np.abs(r - R * (0.75 + 0.25 * np.cos(a * 5))) < 1.2), "umbra_black2")
    front(m, -126, 126, 0, 2, "bark2")
    m.box(-14, 14, 5, 12, 21, 7, "red")                                         # one left where it stopped
    for x in (-9, 8):
        m.box(x - 1, 13, 2, x + 1, 22, 5, "ivory")
    return m


def skater(m, x, y, z, c, ang=0.0):
    m.box(x - 13, y - 3.6, z + 3, x + 13, y + 3.6, z + 5, c)
    for dx in (-8, 8):
        for dy in (-3, 3):
            m.ellipsoid((x + dx, y + dy, z + 1.6), (1.6, 1.2, 1.6), "ivory")


def pit():
    """The sofa pit, a cable drum for a table, a telly with one channel."""
    m = model(150, 100, 34)
    m.box(-66, 26, 0, 66, 44, 8, "bark2")
    for k, c in enumerate(("teal2", "red2", "ochre2")):
        cushion(m, -65 + k * 44, 24, -23 + k * 44, 36, 7, 13, c, r=3)
        cushion(m, -65 + k * 44, 35, -23 + k * 44, 45, 5, 24, c, r=3)
    cushion(m, -66, -14, -52, 24, 3, 13, "teal2", r=3)
    cushion(m, -72, -14, -63, 24, 3, 22, "teal2", r=3)
    rod(m, 0, 0, 24, 10, 13, "wood_warm")
    rod(m, 0, 0, 12, 3, 10, "wood_warm2")
    rod(m, 0, 0, 24, 0, 3, "wood_warm")
    rod(m, 0, 0, 4, 12, 13.5, "umbra_black")
    for x, y, c in ((-13, 6, "red"), (10, 10, "teal"), (15, -7, "ochre")):
        rod(m, x, y, 2.2, 13, 19, c)
    m.box(-14, -14, 13, 2, -4, 15, "ivory2")
    for k in range(3):
        m.ellipsoid((-10 + k * 4, -9, 15), (2, 3, 1.4), "ochre")
    skater(m, 40, -22, 0, "neon_pink")
    m.ellipsoid((50, 4, 6), (9, 9, 6), "umbra_violet")
    m.ellipsoid((50, 7, 11), (7, 5, 5), "umbra_violet")
    return m


def boards():
    """Every deck anyone aboard has snapped, and four that nobody has."""
    m = model(150, 14, 56)
    m.box(-70, 2, 14, 70, 5, 54, "umbra_black2")
    gx, gy, gz = m._grid()
    cols = (("red", "ivory"), ("teal", "gold"), ("umbra_black", "neon_pink"), ("ochre", "red2"), ("blue", "ivory"), ("atlas_green", "gold"), ("neon_pink", "teal"), ("ivory", "red"))
    for k, (a, b) in enumerate(cols):
        x = -60 + k * 17
        e = (np.abs(gx - x) < 5) & (np.hypot(np.maximum(np.abs(gz - 34) - 12, 0), gx - x) < 5.4) & (gy > -1) & (gy < 2)
        m.fill(e, a)
        m.fill(e & (np.abs(np.mod(gz + (gx - x) * (k % 3 - 1), 9) - 4) < 1.6), b)
        if k in (2, 5):
            m.fill(e & (np.abs(gz - 34 - (gx - x) * 0.6) < 1.8), "empty")
        for z in (25, 43):
            front(m, x - 3, x + 3, z, z + 1, "steel", proud=1)
    return m


def skate_shop():
    """Seven plies, eight bolts, no warranty."""
    m = model(130, 34, 58)
    bench(m, -62, -10, 62, 12, 17, "wood_warm", "gunmetal2", "teal2")
    m.box(-62, 13, 20, 62, 15, 55, "ivory2")
    cols = ("red", "teal", "gold", "neon_pink", "ivory", "blue")
    for i in range(3):
        for k in range(6):
            x, z = -56 + k * 9, 28 + i * 9
            m.cylinder((x, 9, z), 3.2, 3, "y", cols[(k + i * 2) % 6])
            m.cylinder((x, 8, z), 1.1, 2, "y", "steel")
    toolwall(m, 2, 62, 12, 24, 54, "umbra_black2", 47, ("neon_pink", "gold", "teal"))
    m.box(-46, -5, 21, -18, 3, 23, "wood_warm2")
    m.box(-46, -5, 23, -18, 3, 24, "red")
    for x in (-42, -26):
        m.box(x, -6, 17, x + 4, 4, 21, "steel")
    vice(m, 38, -3, 17, "teal2")
    for k in range(4):
        rod(m, -6 + k * 9, 0, 3.4, 17, 23 - k, cols[k])
    return m


def deckpress():
    """The press. Glue, maple, forty tonnes, go and have lunch."""
    m = model(84, 60, 64)
    for x in (-34, 28):
        m.box(x, -16, 0, x + 6, 18, 60, "red2")
    m.box(-36, -18, 52, 36, 20, 60, "red2")
    m.box(-36, -18, 0, 36, 20, 8, "red2")
    m.box(-28, -14, 8, 28, 16, 18, "ter_conc2")
    for k in range(7):
        m.box(-26, -13, 18 + k * 2, 26, 14, 20 + k * 2, ("wood_warm", "ochre2", "neon_pink", "wood_warm2", "teal")[k % 5])
    m.box(-28, -14, 32, 28, 16, 40, "ter_conc2")
    rod(m, 0, 1, 7, 40, 52, "steel")
    m.box(-9, -20, 53, 9, -17, 59, "ivory")
    front(m, -7, 7, 54, 58, "umbra_black")
    front(m, 0, 4, 55, 57, "red")
    return m


def ramp():
    """The next quarter pipe, ribs up."""
    m = model(136, 96, 46)
    gx, gy, gz = m._grid()
    t = np.clip((gx + 40) / 84.0, 0, 1)
    z0 = 3 + 36 * (1 - np.sqrt(np.clip(1 - t ** 2, 0, 1)))
    for y in (-36, -12, 12, 34):
        m.fill((gx > -52) & (gx < 56) & (np.abs(gy - y) < 1.8) & (gz < z0) & (gz > z0 * 0.0), "wood_warm2")
        m.fill((gx > 10) & (gx < 48) & (np.abs(gy - y) < 1.8) & (gz > 5) & (gz < z0 - 6), "empty")
    for x in range(-48, 56, 13):
        zz = 3 + 36 * (1 - np.sqrt(max(0, 1 - np.clip((x + 40) / 84.0, 0, 1) ** 2)))
        m.box(x, -36, max(0, zz - 3), x + 3, 36, zz, "ochre2")
    m.fill((gx > -52) & (gx < 4) & (gy > -37) & (gy < 14) & (gz < z0 + 1) & (gz > z0 - 1), "wood_warm")
    m.box(-60, -44, 0, -48, -30, 10, "red2")
    line3(m, (20, 20, 40), (34, 24, 41), "gunmetal", r=1.6)
    return m


# ================================================================ the Dredger


def dredger_deck():
    """Four carpets deep. She sells none of it."""
    d, at, top = deck(SHAPES["dredger"], "floor3")
    n = grain(d, 151)
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hab"]
    d.planks(h, ("bark", "wood_warm2", "bark"), "bark2", 10, "x", 91)

    def persian(q, x0, y0, x1, y1, a, b, c):
        d.put(d.area(x0, y0, x1, y1) & q, a, 1)
        for i, w in enumerate((0.1, 0.24, 0.34)):
            frame(d, x0 + w, y0 + w, x1 - w, y1 - w, 0.05, (b, c, b)[i])
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        u, v = np.abs(d.X - cx) / (x1 - x0), np.abs(d.Y - cy) / (y1 - y0)
        inn = d.area(x0 + 0.42, y0 + 0.42, x1 - 0.42, y1 - 0.42)
        d.put(inn & (u + v < 0.3), b)
        d.put(inn & (u + v < 0.22), c)
        d.put(inn & (u + v < 0.1), a)
        d.put(inn & (u + v > 0.36) & (np.mod(d.u // 3 + d.v // 3, 4) == 0) & (np.mod(d.u // 3, 3) == 0), b)
        d.put((d.area(x0 - 0.12, y0, x0, y1) | d.area(x1, y0, x1 + 0.12, y1)) & (d.v % 4 < 2), "ivory2")

    persian(h, 0.8, 7.0, 7.4, 11.2, "red2", "ochre2", "corv_navy")
    persian(h, 10.6, 6.6, 15.6, 9.4, "corv_navy", "ivory2", "red2")
    persian(h, 13.6, 8.8, 18.4, 11.4, "atlas_green2", "ochre2", "rust2")
    c = at["crew"]
    d.planks(c, ("wood_warm2", "bark"), "bark2", 8, "y", 93)
    persian(c, 6.4, 13.0, 12.6, 16.0, "rust2", "ivory2", "teal2")
    w = at["workdeck"]
    d.planks(w, ("bark", "wood_warm2"), "bark2", 12, "x", 95)
    d.put(w & (n > 0.97), "gold2")
    for x, y, a in ((8.4, 20.2, 1.8), (14.6, 20.6, 1.2)):
        d.put(blob(d, x, y, a, 1.1) & w, "fabric_oat2")
        d.put(blob(d, x, y, a, 1.1) & w & (n > 0.93), "bark")
    hold(d, at["cargo"], 23, 30, ((0, 24, 8, 5), (11, 24, 8, 5)), "floor3", "dark", "copper", 97)
    return d


def banquet():
    """Seats eight, no two chairs from the same century, or the same wreck."""
    m = model(200, 124, 44)
    X, Y = K.xy(m)
    table(m, -72, -20, 72, 20, 15, "bark", "bark2", "gold2", 4)
    m.g[(np.abs(X) < 66) & (np.abs(Y) < 7), 14] = M["ivory2"]
    for i, x in enumerate((-52, -18, 18, 52)):
        for s in (-1, 1):
            plate(m, x, s * 13, 15, ("ochre", "rusty", "leaf3", "red2")[(i + (s > 0)) % 4], ("ivory", "corv_navy", "gold2", "teal2")[(i * 2 + (s > 0)) % 4])
            rod(m, x + 7, s * 12, 1.3, 15, 20, ("teal", "red", "ivory", "ochre")[i])
    for x in (-34, 34):                                                       # candelabra
        rod(m, x, 0, 3, 15, 17, "gold")
        rod(m, x, 0, 0.9, 17, 28, "gold")
        for dx in (-6, 0, 6):
            line3(m, (x, 0, 22), (x + dx, 0, 26), "gold", r=0.7)
            rod(m, x + dx, 0, 1, 26, 32, "ivory")
            rod(m, x + dx, 0, 0.8, 32, 34, "fire_yellow")
    seat = ("red2", "teal2", "ochre2", "umbra_violet", "corv_navy", "rust2", "atlas_green2", "ivory2")
    for i, x in enumerate((-50, -16, 18, 52)):
        chair(m, x, 36, seat[i], 0, 10 + i % 2)
        chair(m, x, -36, seat[i + 4], 2, 10 + (i + 1) % 2)
    m.box(-94, -8, 0, -80, 8, 11, "bark2")                                      # the good chair
    cushion(m, -95, -9, -79, 9, 9, 13, "red2", r=2)
    m.box(-98, -10, 0, -94, 10, 34, "gold2")
    front(m, -98, -94, 30, 34, "gold")
    return m


def curios():
    """A wall of things with stories. The stories are extra."""
    m = model(196, 28, 80)
    shelves(m, -94, 94, -6, 11, (4, 22, 40, 57), "bark", "bark2")
    for x in (-32, 30):
        m.box(x, -6, 0, x + 2, 11, 68, "bark")
    gx, gy, gz = m._grid()
    m.ellipsoid((-80, 1, 12), (7, 6, 7), "blue2")                                # a globe
    m.fill((np.hypot(np.hypot(gx + 80, gy - 1), gz - 12) < 7.4) & (np.sin(gx * 0.9 + gz * 0.7) > 0.3) & (gy < 2), "leaf3", only_solid=True)
    rod(m, -80, 1, 4, 4, 6, "gold2")
    books(m, -68, -36, -4, 7, 4, 60)
    for k in range(4):                                                        # masks
        x = -22 + k * 14
        m.ellipsoid((x, 1, 12), (4.4, 2, 6), ("gold", "ivory", "red2", "teal2")[k])
        front(m, x - 2, x - 1, 13, 14, "umbra_black")
        front(m, x + 1, x + 2, 13, 14, "umbra_black")
    for k in range(3):
        rod(m, 42 + k * 18, 1, 5, 4, 15, ("teal", "umbra_violet", "ochre")[k])
        rod(m, 42 + k * 18, 1, 2, 15, 18, ("teal", "umbra_violet", "ochre")[k])
    for k in range(5):
        for t in range(9):
            rod(m, -84 + k * 11, 1, 1.6 + 2 * np.sin(np.pi * t / 8.0), 22 + t, 23 + t, ("corv_navy", "ivory", "rust2")[k % 3])
    m.box(-20, -3, 22, 4, 6, 34, "wood_warm2")                                  # a music box, a ship in a bottle
    front(m, -17, 1, 25, 31, "gold2")
    m.cylinder((10, 1, 27), 4.6, 16, "x", "teal_glow_dim")
    m.box(13, -1, 26, 22, 3, 28, "bark")
    books(m, 36, 58, -4, 7, 22, 61, ("bark", "red2", "atlas_green2"))
    rod(m, 76, 1, 6, 22, 24, "brass")
    m.ellipsoid((76, 1, 30), (6, 5, 6), "ivory2")
    for k in range(8):
        m.box(-88 + k * 7, -3, 40, -83 + k * 7, 5, 40 + 5 + (k * 5) % 7, ("copper", "teal2", "ivory2", "bark")[k % 4])
    m.ellipsoid((0, 1, 46), (9, 4, 6), "rock3")
    m.ellipsoid((0, -2, 46), (5, 3, 3.6), "neon_pink2")
    for k in range(4):
        rod(m, 40 + k * 13, 1, 3, 40, 50 - k * 2, ("gold2", "steel", "red2", "teal2")[k])
    for x, c in ((-70, "ivory"), (-10, "umbra_black"), (56, "copper")):               # busts on top
        m.box(x - 5, -2, 57, x + 5, 6, 60, "ter_conc2")
        m.ellipsoid((x, 2, 63), (5, 3.4, 4), c)
        m.ellipsoid((x, 1, 70), (3.6, 3.6, 4.6), c)
    return m


def armour():
    """Nobody is in it. The cook checks."""
    m = model(40, 34, 66)
    m.box(-12, -10, 0, 12, 10, 4, "bark")
    for x in (-5, 5):
        m.box(x - 3, -5, 4, x + 3, 3, 7, "steel")
        rod(m, x, 0, 2.8, 6, 24, "steel")
        m.ellipsoid((x, -1, 15), (3.6, 3.6, 2.6), "gold2")
    m.box(-8, -4, 22, 8, 5, 29, "steel2")
    m.ellipsoid((0, 0, 36), (9, 6, 9), "steel")
    front(m, 0, 0, 30, 43, "gold2")
    for s in (-1, 1):
        m.ellipsoid((s * 10, 0, 42), (4.6, 4.6, 4), "steel")
        line3(m, (s * 11, 0, 40), (s * 12, -3, 26), "steel", r=2.2)
    m.ellipsoid((0, 0, 50), (4.6, 5, 5.6), "steel")
    front(m, -3, 3, 50, 51, "umbra_black")
    for k in range(5):
        m.ellipsoid((0, 2 + k, 56 + k * 1.2), (1.6, 2, 2.4), "red")
    line3(m, (13, -5, 4), (13, -5, 62), "bark", r=1)
    m.box(12, -8, 50, 14, -2, 62, "steel")
    return m


def horn():
    """Shellac, brass, and a waltz with a hole in it."""
    m = model(56, 52, 66)
    m.box(-14, -12, 0, 14, 14, 22, "bark")
    m.box(-15, -13, 21, 15, 15, 24, "wood_warm2")
    front(m, -10, 10, 5, 17, "wood_warm2", proud=1)
    rod(m, -1, 0, 10, 24, 26, "umbra_black")
    rod(m, -1, 0, 3, 25, 27, "red2")
    line3(m, (9, 9, 24), (10, 11, 36), "gold2", r=1.4)
    for t in range(16):
        u = t / 15.0
        x, y, z = 10 - 6 * u, 11 - 15 * u, 36 + 11 * u
        R = 2 + 13 * u ** 1.8
        gx, gy, gz = m._grid()
        q = ((gx - x) ** 2 + (gy - y) ** 2 + (gz - z) ** 2 < R * R) & (np.abs(-6 * (gx - x) - 15 * (gy - y) + 11 * (gz - z)) < 14)
        m.fill(q, "gold" if t < 14 else "gold2")
        if t > 9:
            q = ((gx - x) ** 2 + (gy - y) ** 2 + (gz - z) ** 2 < (R - 2) ** 2) & (np.abs(-6 * (gx - x) - 15 * (gy - y) + 11 * (gz - z)) < 14)
            m.fill(q, "bark2")
    return m


def rugs():
    m = model(104, 48, 32)
    for x, y, z, c, e in ((-6, -10, 7, "red2", "ochre"), (0, 6, 7, "corv_navy", "ivory2"), (-3, -2, 19, "atlas_green2", "rust2")):
        m.cylinder((x - 40, y, z), 7, 84, "x", c)
        for k in range(6):
            m.cylinder((x - 34 + k * 14, y, z), 7.4, 2, "x", e)
        m.cylinder((x - 42, y, z), 5, 2, "x", e)
        m.cylinder((x - 43, y, z), 2.4, 2, "x", c)
    return m


def reclaim_shop():
    """French polish, horsehair, four hundred escutcheons."""
    m = model(196, 34, 60)
    bench(m, -94, -10, 94, 12, 17, "wood_warm2", "bark2", "copper")
    m.box(-94, 13, 20, 94, 15, 57, "bark")
    for i in range(3):
        for k in range(9):
            x, z = -88 + k * 9, 27 + i * 10
            front(m, x, x + 5, z, z + 5, ("gold", "copper", "steel", "brass")[(k * 3 + i) % 4], proud=1)
            front(m, x + 2, x + 3, z + 1, z + 3, "umbra_black", proud=1)
    toolwall(m, 0, 62, 12, 24, 56, "bark2", 53, ("red2", "ochre", "teal2"))
    jars(m, 66, 92, 10, 32, 14, 3, ("ochre2", "rust2", "bark2", "ochre"))
    m.box(64, 6, 30, 94, 14, 32, "bark2")
    m.box(-74, -7, 17, -44, 5, 19, "gold2")                                      # a frame being gilded
    m.box(-70, -4, 17, -48, 2, 20, "wood_warm2")
    rod(m, -30, 0, 5, 17, 24, "copper")
    rod(m, -14, -1, 4, 17, 21, "ivory")
    line3(m, (-4, -4, 18), (16, 0, 18), "ochre", r=1)
    vice(m, 40, -3, 17, "copper")
    trays(m, 50, -5, 17, ("brass", "copper", "steel"), 7)
    return m


def harpsichord():
    """Out of a liner that burned. Two octaves back so far."""
    m = model(112, 116, 62)
    gx, gy, gz = m._grid()
    X, Y = K.xy(m)
    edge = np.where(Y < -20, 26, 26 - (Y + 20) * 0.62)
    body_ = (X > -26) & (X < edge) & (Y > -36) & (Y < 48)
    for x, y in ((-22, -30), (22, -30), (-20, 40)):
        rod(m, x, y, 2.4, 0, 16, "gold2")
    m.g[body_, 16:26] = M["rust2"]
    m.g[body_ & ~((X > -23) & (X < edge - 3) & (Y > -20) & (Y < 45)), 26] = M["gold2"]
    inn = (X > -23) & (X < edge - 3) & (Y > -18) & (Y < 45)
    m.g[inn, 22:27] = 0
    m.g[inn, 21] = M["ochre2"]
    m.g[inn & (np.floor(X) % 3 == 0), 22] = M["steel"]
    m.g[inn & (np.abs(np.hypot(X + 6, Y - 6) - 5) < 1), 21] = M["gold"]
    k = (np.abs(X) < 22) & (Y > -36) & (Y < -24)
    m.g[k, 21:27] = 0
    m.g[k, 21] = M["ivory"]
    m.g[k & (np.floor(X) % 3 == 0), 21] = M["umbra_black"]
    m.g[k & (X > 6), 21] = M["bark2"]
    line3(m, (18, 10, 24), (30, 0, 52), "bark", r=1.2)
    m.box(-46, -10, 0, -34, 14, 12, "wood_warm2")                               # the missing keys, in order
    for j in range(6):
        m.box(-45, -8 + j * 3.4, 12, -35, -6 + j * 3.4, 13, "ivory")
    stool(m, 0, -48, "red2", 11, 7)
    return m


def dresser():
    m = model(112, 40, 70)
    m.box(-46, -14, 0, 46, 14, 26, "bark")
    m.box(-48, -16, 25, 48, 15, 28, "wood_warm2")
    for i in range(3):
        for j in range(2):
            if i == 1 and j == 1:
                m.box(-14, -24, 14, 14, -13, 22, "wood_warm2")
                m.box(-12, -22, 16, 12, -14, 22, "empty")
                m.box(-12, -22, 16, 12, -14, 18, "red2")
                continue
            front(m, -43 + i * 30, -17 + i * 30, 3 + j * 11, 11 + j * 11, "wood_warm2", proud=1)
            front(m, -32 + i * 30, -29 + i * 30, 6 + j * 11, 8 + j * 11, "gold", proud=2)
    gx, gy, gz = m._grid()
    r = np.hypot(gx / 1.2, gz - 46)
    m.fill((r < 21) & (gy > 8) & (gy < 12) & (gz > 27), "gold2")
    m.fill((r < 18) & (gy > 6) & (gy < 10) & (gz > 27), "ivory2")
    m.fill((r < 18) & (gy > 6) & (gy < 9) & (np.abs(gx - gz + 40) < 3) & (gz > 27), "ivory")
    rod(m, -36, -4, 4, 28, 34, "teal2")
    m.box(24, -8, 28, 40, 2, 32, "umbra_violet")
    return m


# ================================================================ the Capstan


def capstan_deck():
    """Black and white, scrubbed. The rest of the ship is less so."""
    d, at, top = deck(SHAPES["capstan"], "floor3")
    n = grain(d, 161)
    bridge(d, at, "floor3", "dark", "copper")
    h = at["hab"]
    checks(d, h, "umbra_black2", "ivory2", 16)
    d.planks(h & (d.X > 11.6), ("wood_warm2", "bark"), "bark2", 8, "y", 5)
    d.put(h & (np.abs(d.X - 11.6) < 0.06), "copper", 1)
    w = at["workdeck"]
    d.put(w, "floor3")
    d.grate(d.area(4.6, 12.4, 9.1, 16.4, 0.4), step=6)
    frame(d, 4.4, 12.2, 9.3, 16.6, 0.12, "ochre", 0.4)
    d.put(w & (n > 0.985), "copper")
    hold(d, at["cargo"], 17, 23, ((0, 18, 8, 4), (11, 18, 8, 4)), "floor3", "dark", "copper", 99)
    ho = at["cargo"]
    x, y = 9.5, 20.4                                                          # an anchor, of course
    ank = (np.abs(d.X - x) < 0.1) & (np.abs(d.Y - y) < 1.4)
    ank |= (np.abs(d.Y - y + 0.85) < 0.09) & (np.abs(d.X - x) < 0.5)
    ank |= np.abs(np.hypot(d.X - x, d.Y - y + 1.65) - 0.24) < 0.09
    r = np.hypot(d.X - x, (d.Y - y - 0.3) * 1.0)
    ank |= (np.abs(r - 1.0) < 0.12) & (d.Y > y + 0.45)
    d.put(ho & ank, "copper")
    return d


def flash():
    """Pick one. No, not that one, that one is the captain's."""
    m = model(188, 12, 66)
    m.box(-90, 1, 12, 90, 5, 64, "bark2")
    m.box(-91, 0, 62, 91, 5, 65, "copper")
    gx, gy, gz = m._grid()
    f = (gy > -1) & (gy < 1)
    for k in range(12):
        i, j = k % 6, k // 6
        x, z = -75 + i * 30, 26 + j * 23
        m.fill(f & (np.abs(gx - x) < 12) & (np.abs(gz - z) < 10), "fabric_oat")
        g = f & (np.abs(gx - x) < 11) & (np.abs(gz - z) < 9)
        u, v = gx - x, gz - z
        if k % 6 == 0:                                                        # a heart
            m.fill(g & ((np.hypot(np.abs(u) - 2.6, v - 1.6) < 3.2) | ((np.abs(u) < (v + 6) * 0.72) & (v < 2))), "red")
            m.fill(g & (np.abs(v + u * 0.2) < 1), "gold")
        elif k % 6 == 1:                                                      # a swallow
            m.fill(g & (np.abs(v - 3 + np.abs(u) * 0.55) < 1.6), "corv_navy")
            m.fill(g & (np.hypot(u, v * 0.6) < 2.4), "red2")
        elif k % 6 == 2:                                                      # an anchor
            m.fill(g & ((np.abs(u) < 1) | (np.abs(np.hypot(u, v) - 6) < 1) & (v < -1) | (np.abs(v - 4) < 0.8) & (np.abs(u) < 4)), "corv_navy")
        elif k % 6 == 3:                                                      # a comet
            m.fill(g & (np.abs(v - u * 0.5) < 2.6 - (u + 9) * 0.0) & (u < 3) & (np.mod(v - u * 0.5, 2) < 1.1), "teal2")
            m.fill(g & (np.hypot(u - 4.6, v - 2.4) < 3), "gold")
        elif k % 6 == 4:                                                      # a rose
            r = np.hypot(u, v - 1)
            m.fill(g & (r < 5.4), "red")
            m.fill(g & (r < 5.4) & (np.sin(r * 2.2 + np.arctan2(v - 1, u) * 2) > 0.4), "rust2")
            m.fill(g & (np.abs(u) < 0.8) & (v < -4), "leaf2")
        else:                                                                 # a ship under sail
            m.fill(g & (np.abs(v + 4.4) < 1.6) & (np.abs(u) < 7 + (v + 4) * 1.2), "bark")
            m.fill(g & (v > -2) & (v < 7) & (u > -5) & (u < 5 - (v + 2) * 0.5), "teal")
            m.fill(g & (np.abs(u) < 0.6) & (v > -3), "bark2")
    return m


def tattoo():
    """The chair: out of a dentist's, by way of a wreck. It hurts less than
    the stories."""
    m = model(110, 92, 60)
    rod(m, 0, 0, 13, 0, 3, "gunmetal2")
    rod(m, 0, 0, 5, 3, 12, "steel")
    cushion(m, -18, -11, 12, 11, 12, 17, "red2", r=3)
    gx, gy, gz = m._grid()
    m.fill((gx > 8) & (gx < 32) & (np.abs(gy) < 10) & (np.abs(gz - 16 - (gx - 8) * 0.62) < 2.6), "red2")
    m.fill((gx > 30) & (gx < 40) & (np.abs(gy) < 6) & (np.abs(gz - 32 - (gx - 30) * 0.4) < 2.6), "red2")
    m.box(-38, -8, 8, -18, 8, 12, "red2")
    for s in (-1, 1):
        m.box(-8, min(s * 12, s * 17), 19, 14, max(s * 12, s * 17), 22, "umbra_black2")
    rod(m, 34, 30, 7, 0, 2, "gunmetal2")
    rod(m, 34, 30, 1.2, 2, 50, "steel")
    line3(m, (34, 30, 50), (6, 6, 52), "steel", r=1)
    rod(m, 4, 4, 6, 46, 52, "copper")
    rod(m, 4, 4, 5, 45, 46, "lamp_amber")
    table(m, -34, 22, -4, 38, 17, "steel", "gunmetal2", None, 1)
    for k, c in enumerate(("umbra_black", "red", "teal", "gold", "blue")):
        rod(m, -30 + k * 5.4, 33, 1.8, 17, 21, c)
    line3(m, (-26, 26, 18), (-14, 27, 18), "copper", r=1.2)
    line3(m, (-14, 27, 18), (-6, 24, 12), "umbra_black", r=0.5)
    stool(m, -16, -30, "umbra_black", 11, 7)
    return m


def parlour_table():
    m = model(112, 92, 30)
    table(m, -36, -14, 36, 14, 15, "copper", "gunmetal2", "brass", 3)
    for x, y, c in ((-22, -5, "ochre"), (2, 5, "red2"), (24, -4, "leaf3")):
        plate(m, x, y, 15, c)
    mug(m, -10, 6, 15, "umbra_black2")
    mug(m, 14, -7, 15, "teal2")
    m.box(-32, 3, 15, -20, 11, 16, "ivory")
    for x, y, c in ((-20, 28, "red2"), (18, 28, "umbra_black2"), (-20, -28, "umbra_black2"), (18, -28, "red2")):
        stool(m, x, y, c, 11, 8)
    return m


def ink_shop():
    """Needles, coils, ink she burns herself from old charts."""
    m = model(196, 34, 58)
    bench(m, -94, -10, 94, 12, 17, "steel2", "gunmetal2", "copper")
    m.box(-94, 13, 20, 94, 15, 55, "umbra_black2")
    for z in (30, 42):
        m.box(-92, 6, z - 2, -10, 14, z, "copper")
        jars(m, -90, -12, 10, z, z + 9, 3, ("umbra_black", "red", "teal", "blue", "gold", "umbra_violet", "atlas_green", "neon_pink", "ivory"))
    toolwall(m, 0, 94, 12, 24, 54, "bark2", 59, ("copper", "red2", "ivory2"))
    for k in range(3):
        x = -76 + k * 18
        m.box(x, -5, 17, x + 11, 3, 19, "gunmetal")
        m.box(x + 1, -4, 19, x + 4, 2, 26, "copper")
        m.box(x + 6, -4, 19, x + 9, 2, 26, "copper")
        m.box(x, -2, 26, x + 11, 0, 27, "steel")
    m.box(-14, -7, 17, 12, 5, 18, "fabric_oat")
    line3(m, (-8, -4, 18.5), (6, 2, 18.5), "corv_navy", r=0.7)
    line3(m, (-4, 3, 18.5), (4, -5, 18.5), "red", r=0.7)
    vice(m, 34, -3, 17, "copper")
    m.cylinder((58, -2, 22), 5, 16, "x", "brass")
    return m


def drum():
    """The capstan itself. Everybody aboard has signed it, in ink that does
    not come off either."""
    m = model(150, 124, 62)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    a = np.degrees(np.arctan2(gy, gx))
    rod(m, 0, 0, 52, 0, 5, "gunmetal2")
    m.fill((np.abs(r - 50) < 2.4) & (gz > 3) & (gz < 9), "copper")
    m.fill((r < 48) & (r > 43) & (np.mod(a, 12) < 6) & (gz > 4) & (gz < 9), "steel2")
    for z in range(5, 40):
        u = (z - 5) / 35.0
        rod(m, 0, 0, 34 - 12 * np.sin(np.pi * u), z, z + 1, "bark" if z % 12 else "copper")
    m.fill((gz > 11) & (gz < 25) & (np.abs(r - (36 - 12 * np.sin(np.pi * (gz - 5) / 35.0))) < 3), "steel")
    m.fill((gz > 11) & (gz < 25) & (np.abs(r - (36 - 12 * np.sin(np.pi * (gz - 5) / 35.0))) < 3) & (np.mod(gz * 40 + a * 1.0, 160) < 30), "steel2")
    rod(m, 0, 0, 36, 40, 46, "bark")
    rod(m, 0, 0, 37, 42, 44, "copper")
    rod(m, 0, 0, 30, 45, 47, "wood_warm2")
    ink = (gz > 45) & (gz < 47)
    for k, (deg, c) in enumerate(((10, "corv_navy"), (70, "red"), (130, "teal2"), (190, "corv_navy"), (250, "red"), (310, "umbra_violet"))):
        t = np.radians(deg)
        q = np.hypot(gx - 19 * np.cos(t), gy - 19 * np.sin(t))
        m.fill(ink & (q < 6) & ((q > 4) if k % 2 else (np.abs(gx - 19 * np.cos(t)) + np.abs(gy - 19 * np.sin(t)) < 5)), c)
    rod(m, 0, 0, 8, 46, 52, "copper")
    for k in range(4):
        t = np.radians(22 + k * 90)
        line3(m, (34 * np.cos(t), 34 * np.sin(t), 43), (62 * np.cos(t), 56 * np.sin(t), 43), "wood_warm", r=2.4)
    line3(m, (24, -20, 15), (64, -34, 4), "steel", r=2)
    line3(m, (64, -34, 4), (72, -56, 3), "steel", r=2)
    return m


def inkplate():
    """A hull plate, engraved. The wreck's name, her dates, everyone aboard."""
    m = model(100, 60, 60)
    gx, gy, gz = m._grid()
    for x in (-38, 34):
        line3(m, (x, -18, 0), (x + 2, 8, 54), "wood_warm2", r=1.8)
        line3(m, (x, 24, 0), (x + 2, 8, 54), "wood_warm2", r=1.8)
    m.box(-44, -12, 12, 44, -4, 15, "wood_warm2")
    p = (np.abs(gx) < 40) & (np.abs(gy + 4 - (gz - 15) * 0.22) < 1.5) & (gz > 15) & (gz < 54)
    m.fill(p, "hdeck2")
    s = (gy + 4 - (gz - 15) * 0.22 < -0.4)
    r = np.hypot(gx + 14, gz - 34)
    m.fill(p & s & (np.abs(r - 13) < 1.2), "copper")
    m.fill(p & s & (r < 10) & (np.abs(np.sin(np.arctan2(gz - 34, gx + 14) * 4)) > 0.7), "copper")
    for k in range(6):
        m.fill(p & s & (np.abs(gz - 48 + k * 5.4) < 1) & (gx > 6) & (gx < 34 - (k * 7) % 11), "ivory2")
    m.box(-20, -26, 0, 4, -14, 10, "red2")
    line3(m, (22, -8, 16), (34, -14, 16), "copper", r=1.2)
    return m


# ================================================================ the Dragline


def dragline_deck():
    """Sand where you dig, chalk grid, string. Mind the string."""
    d, at, top = deck(SHAPES["dragline"], "hdeck2")
    n = grain(d, 171)
    bridge(d, at, "opt_iron", "dark", "opt_yellow2")
    h = at["hab"]
    d.planks(h, ("wood_warm2", "bark", "wood_warm2"), "bark2", 9, "x", 103)
    q = ((d.X - 9.2) / 3.9) ** 2 + ((d.Y - 7.9) / 1.75) ** 2 < 1
    d.put(h & q, "atlas_green2")
    q2 = ((d.X - 9.2) / 3.75) ** 2 + ((d.Y - 7.9) / 1.6) ** 2 < 1
    d.put(h & q & ~q2, "gold2")
    c = at["crew"]
    d.put(c, "opt_iron")
    checks(d, c & (np.abs(d.X - 8.5) < 3.4), "rust2", "ochre2", 16)
    w = at["workdeck"]
    d.put(w, "hdeck")
    pit = d.area(3.2, 21.6, 12.4, 27.8, 0.5)
    d.put(pit, "ter_sand")
    d.put(pit & (n > 0.7), "ter_dirt2")
    for x in np.arange(4.2, 12.4, 2.0):
        d.put(pit & (np.abs(d.X - x) < 0.025), "ivory")
    for y in np.arange(22.6, 27.8, 2.0):
        d.put(pit & (np.abs(d.Y - y) < 0.025), "ivory")
    frame(d, 3.2, 21.6, 12.4, 27.8, 0.12, "wood_warm", 0.5, 1)

    def bone(x, y, L, t):
        u = (d.X - x) * np.cos(t) + (d.Y - y) * np.sin(t)
        v = -(d.X - x) * np.sin(t) + (d.Y - y) * np.cos(t)
        d.put(pit & (np.abs(u) < L) & (np.abs(v) < 0.055), "ivory")
        for s in (-1, 1):
            d.put(pit & (np.hypot(u - s * L, np.abs(v) - 0.07) < 0.1), "ivory")

    for x, y, L, t in ((4.4, 26.6, 0.42, 0.5), (5.6, 27.2, 0.3, -0.3), (11.2, 26.8, 0.5, 1.0), (11.6, 22.6, 0.3, 0.1), (4.2, 22.8, 0.35, 1.3)):
        bone(x, y, L, t)
    d.plates(w & ~pit, (2, 14.4), (20.6, 28.4), "dark", "hdeck2")
    hold(d, at["cargo"], 29, 42, ((0, 30, 5, 10), (12, 30, 5, 10)), "hdeck2", "dark", "opt_yellow", 101)
    ho = at["cargo"]
    for k in range(4):                                                        # tracks of something with three toes
        x, y = 8.5 + (0.6 if k % 2 else -0.6), 39.6 - k * 2.2
        for t in (-0.6, 0, 0.6):
            d.put(ho & d.line(x, y, x + 0.62 * np.sin(t), y - 0.72 * np.cos(t), 0.17), "ochre2")
        d.put(ho & (np.hypot(d.X - x, d.Y - y - 0.1) < 0.24), "ochre2")
    return d


def skeleton():
    """Dug out of a moon that never had an ocean. She was a swimmer. Nobody
    has explained that yet."""
    m = model(236, 78, 66)
    for x in (-40, 34):
        rod(m, x, 0, 9, 0, 3, "gunmetal2")
        rod(m, x, 0, 1.5, 3, 40, "gunmetal")
    pts = []
    for k in range(64):
        t = k / 63.0
        x = -104 + 178 * t
        z = 33 + 9 * np.sin(np.pi * (t * 1.15 - 0.1)) - 16 * max(0, 0.32 - t) - 10 * max(0, t - 0.9)
        y = 7 * np.sin(t * 5.5)
        pts.append((x, y, z))
        s = 1.4 + 2.4 * np.sin(np.pi * np.clip(t * 1.1, 0, 1)) ** 0.8
        if k % 2 == 0:
            m.ellipsoid((x, y, z), (1.6, s, s), "ivory")
            m.box(x - 0.8, y - 0.8, z, x + 0.8, y + 0.8, z + s + 2.6, "ivory2")
        else:
            m.ellipsoid((x, y, z), (1.4, 1.3, 1.3), "fabric_oat2")
    for k in range(20, 48, 3):                                                # ribs
        x, y, z = pts[k]
        w = 15 * np.sin(np.pi * (k - 17) / 34.0) + 3
        for s in (-1, 1):
            p = (x, y, z)
            for j in range(1, 6):
                a = j / 5.0 * 2.4
                q = (x + j * 0.7, y + s * w * np.sin(a), z - w * 0.95 * (1 - np.cos(a)) * 0.75)
                line3(m, p, q, "ivory", r=1.1)
                p = q
    for k, L in ((20, 25), (46, 31)):                                         # paddles
        x, y, z = pts[k]
        for s in (-1, 1):
            for f in range(4):
                line3(m, (x + f * 2, y + s * 8, z - 9), (x - 9 + f * 5 - 6, y + s * (8 + L - abs(f - 1.5) * 3), z - 17), "ivory" if f % 2 else "ivory2", r=1.4)
    x, y, z = pts[-1]
    m.ellipsoid((x + 9, y, z + 2), (10, 7.4, 6.4), "ivory")                       # the skull, all jaw
    m.box(x + 13, y - 4.4, z - 2, x + 38, y + 4.4, z + 3, "ivory")
    line3(m, (x + 2, y, z - 6), (x + 36, y - 2, z - 11), "ivory2", r=2.2)
    line3(m, (x + 2, y, z - 6), (x + 36, y + 3, z - 11), "ivory2", r=2.2)
    for k in range(7):
        for s in (-1, 1):
            m.box(x + 16 + k * 3, y + s * 4 - 0.6, z - 5, x + 17 + k * 3, y + s * 4 + 0.6, z - 2, "ivory")
    for s in (-1, 1):
        m.ellipsoid((x + 10, y + s * 6, z + 4), (3, 2.4, 2.6), "umbra_black")
    return m


def drawers():
    """Teeth, toes, things that might be stones. Labelled with confidence."""
    m = model(150, 32, 62)
    m.box(-70, -8, 0, 70, 12, 30, "bark")
    m.box(-72, -10, 29, 72, 12, 32, "wood_warm2")
    for i in range(7):
        for j in range(4):
            x, z = -68 + i * 19.6, 2 + j * 7
            front(m, x, x + 17, z, z + 5, "wood_warm2", proud=1)
            front(m, x + 7, x + 10, z + 2, z + 3, "brass", proud=2)
    m.box(-66, 9, 32, 66, 12, 60, "umbra_black2")
    m.box(-68, 0, 58, 68, 12, 60, "bark")
    gx, gy, gz = m._grid()
    for k, (x, c) in enumerate(((-52, "rust2"), (-26, "rock3"), (2, "ochre2"), (30, "ter_conc2"), (54, "rust2"))):
        m.ellipsoid((x, 1, 38), (9, 5, 7), c)
        r = np.hypot(gx - x, gz - 39)
        a = np.arctan2(gz - 39, gx - x)
        f = (gy < 0) & (gy > -5)
        if k % 2 == 0:                                                        # ammonites
            m.fill(f & (r < 6) & (np.sin(r * 2.4 - a) > 0), "ivory", only_solid=True)
        else:                                                                 # a fern
            m.fill(f & ((np.abs(gx - x) < 0.8) | (np.abs(np.mod(gz + np.abs(gx - x) * 0.7, 4) - 2) < 0.8)) & (r < 7), "umbra_black2", only_solid=True)
    for x in (-40, 0, 42):
        front(m, x - 5, x + 5, 56, 57, "lamp_amber", proud=0)
    return m


def digtable():
    """Lunch, by strict agreement, stays this end."""
    m = model(150, 96, 30)
    table(m, -56, -17, 56, 17, 15, "wood_warm", "opt_iron2", "bark", 2)
    for x, y, c in ((-42, -8, "ochre"), (-22, 8, "rusty"), (-14, -9, "red2")):
        plate(m, x, y, 15, c)
    mug(m, -32, 6, 15, "opt_yellow2")
    mug(m, -4, 7, 15, "red2")
    m.box(8, -14, 15, 50, 14, 16, "ivory2")
    for k in range(5):
        line3(m, (13 + k * 7, -9 + (k * 5) % 6, 17), (17 + k * 7, 3 + (k * 7) % 6, 17), "ivory", r=1.2)
        for e in ((13 + k * 7, -9 + (k * 5) % 6), (17 + k * 7, 3 + (k * 7) % 6)):
            m.ellipsoid((e[0], e[1], 17), (1.9, 1.9, 1.6), "ivory")
    m.box(28, 9, 16, 40, 12, 17, "opt_yellow")
    for i, x in enumerate((-40, -4, 32)):
        for y in (-34, 34):
            crate(m, x - 9, y - 8, x + 9, y + 8, 0, 11, ("wood_warm2", "olive")[i % 2], "bark")
    return m


def dig_shop():
    """Picks from the size of a door to the size of an eyelash."""
    m = model(186, 34, 60)
    bench(m, -90, -10, 90, 12, 17, "wood_warm", "opt_iron2", "opt_yellow2")
    m.box(-90, 13, 20, 90, 15, 57, "bark2")
    for k in range(8):
        x = -80 + k * 11
        L = 27 - k * 3
        front(m, x, x + 1, 50 - L, 50, "wood_warm", proud=2)
        front(m, x - 6 + k * 0.6, x + 7 - k * 0.6, 49, 51, "steel", proud=3)
        front(m, x - 7 + k * 0.6, x - 6 + k * 0.6, 47, 50, "steel", proud=3)
    toolwall(m, 14, 90, 12, 24, 56, "opt_iron", 67, ("opt_yellow2", "red2", "ivory2"))
    for k in range(7):                                                        # brushes in a pot
        line3(m, (-70 + k, 0, 22), (-76 + k * 2.4, 2, 34), ("wood_warm", "red2", "ochre")[k % 3], r=0.6)
        m.ellipsoid((-76 + k * 2.4, 2, 35), (1.3, 1.3, 2), "fabric_oat")
    rod(m, -67, 0, 5, 17, 24, "ivory2")
    m.box(-52, -7, 17, -18, 6, 19, "ter_sand")
    m.ellipsoid((-35, 0, 20), (12, 5, 4), "rust2")
    m.ellipsoid((-33, -2, 22), (8, 3, 3), "ivory")
    rod(m, -4, 4, 1, 17, 34, "steel")
    line3(m, (-4, 4, 34), (-18, -1, 32), "steel", r=0.8)
    rod(m, -20, -1, 4, 30, 32, "teal")
    vice(m, 24, -3, 17, "opt_yellow2")
    trays(m, 42, -5, 17, ("ivory", "ter_sand", "ivory2", "rust2"), 8)
    return m


def digblock():
    """Eleven tonnes of mudstone with somebody's face coming out of it."""
    m = model(176, 116, 62)
    gx, gy, gz = m._grid()
    m.box(-76, -48, 0, 76, 48, 5, "wood_warm2")
    n = 6 * np.sin(gx * 0.07 + 1) + 5 * np.sin(gy * 0.1) + 3 * np.sin(gx * 0.19 + gy * 0.16)
    e = (gx / 72.0) ** 4 + (gy / 45.0) ** 4 + (gz / (40.0 + n * 0.6)) ** 4
    m.fill((e < 1) & (gz > 4), "rust2")
    for z in (11, 17, 26, 33):
        m.fill((e < 1) & (np.abs(gz - z - 0.6 * np.sin(gx * 0.1)) < 1), "rock2")
    rnd = np.random.RandomState(5).rand(m.sx, m.sy)[:, :, None]
    m.fill((e < 1) & (gz > 24) & (rnd > 0.8), "ochre2")
    cut = ((gx + 6) / 54.0) ** 2 + ((gy + 10) / 31.0) ** 2 < 1                  # the bay they have cut
    m.fill(cut & (gz > 24 + (gy + 40) * 0.09), "empty")
    m.fill(cut & (gz > 22 + (gy + 40) * 0.09) & (gz < 24 + (gy + 40) * 0.09), "ter_sand", only_solid=True)
    m.ellipsoid((-28, -6, 28), (19, 13, 10), "ivory")                            # skull
    m.box(-12, -13, 23, 34, 0, 31, "ivory")
    m.box(-14, -16, 19, 32, -11, 24, "ivory2")
    for k in range(9):
        m.box(-8 + k * 4.6, -14, 21, -5.4 + k * 4.6, -11, 27, "ivory")
    m.ellipsoid((-26, -17, 32), (5, 4, 4), "umbra_black")
    m.ellipsoid((-38, -14, 27), (3.4, 4, 3), "umbra_black")
    m.ellipsoid((29, -11, 30), (2.4, 2, 1.6), "umbra_black")
    for k in range(4):
        m.ellipsoid((-52 - k * 5, 4 + k * 5, 27 + k), (3, 4, 4), "ivory2")
    line3(m, (40, -28, 27), (52, -36, 34), "wood_warm", r=1)
    m.box(38, -30, 26, 42, -25, 29, "steel")
    for x, y in ((-70, -52), (70, -52), (70, 50)):
        rod(m, x, y, 5, 0, 2, "gunmetal2")
        rod(m, x, y, 1.2, 2, 46, "steel2")
        m.box(x - 5, y - 4, 44, x + 5, y + 4, 52, "opt_yellow2")
        front(m, x - 4, x + 4, 45, 51, "lamp_amber")
    return m


def jackets():
    """Plaster jackets: bones in bed, waiting."""
    m = model(56, 150, 36)
    for k, (y, L, c) in enumerate(((-52, 17, "ivory"), (-10, 21, "ivory2"), (36, 25, "ivory"))):
        m.box(-22, y - L, 0, 22, y + L - 4, 3, "wood_warm2")
        m.ellipsoid((0, y, 12), (17, L - 2, 10), c)
        m.ellipsoid((3, y + 5, 15), (12, L * 0.6, 9), c)
        for j in range(3):
            q = y - L * 0.55 + j * L * 0.5
            gx, gy, gz = m._grid()
            m.fill((np.abs(gy - q - gx * 0.1) < 1.2) & (gz > 3), "fabric_oat2", only_solid=True)
        for s in range(3):
            m.box(-5 + s * 4, y - 4, 22, -3 + s * 4, y + 3 - s, 25, "red")
    return m


def bigskull():
    """The type specimen. She named it after her mother, who is thrilled."""
    m = model(104, 82, 66)
    m.box(-34, -22, 0, 34, 24, 10, "bark")
    m.box(-36, -24, 9, 36, 26, 12, "opt_yellow2")
    front(m, -10, 10, 3, 7, "brass", proud=1)
    m.ellipsoid((-10, 2, 36), (22, 17, 17), "ivory")
    m.ellipsoid((18, 2, 31), (24, 11, 9), "ivory")
    m.ellipsoid((14, 2, 18), (24, 10, 4), "ivory2")
    for k in range(8):
        for s in (-1, 1):
            line3(m, (4 + k * 4.4, 2 + s * 8, 24), (4 + k * 4.4, 2 + s * 9, 18 - (k % 3)), "ivory", r=1.1)
    for s in (-1, 1):
        m.ellipsoid((0, 2 + s * 14, 38), (6, 6, 6), "umbra_black")
        line3(m, (-8, 2 + s * 11, 48), (12, 2 + s * 19, 62), "fabric_oat2", r=2.8)
        for t in range(7):
            u = np.radians(-60 + t * 40)
            m.ellipsoid((-27 - 3 * np.cos(u), 2 + s * 14 * abs(np.sin(u * 0.5 + 1)), 42 + 13 * np.sin(u)), (3, 3, 3), "ivory2")
    line3(m, (34, 2, 38), (42, 2, 52), "fabric_oat2", r=2.4)
    return m


# ================================================================ the Cauldron


def cauldron_deck():
    """Terracotta, scrubbed nightly, and one heat mark nobody will discuss."""
    d, at, top = deck(SHAPES["cauldron"], "hdeck2")
    n = grain(d, 181)
    bridge(d, at, "opt_iron", "dark", "opt_yellow2")
    h = at["hab"]
    d.put(h, "rust2")
    d.put(h & (np.mod(np.floor(d.X * 1.5) * 3 + np.floor(d.Y * 1.5) * 5, 7) < 2), "rusty")
    d.put(h & ((np.mod(d.X * 1.5, 1) < 0.05) | (np.mod(d.Y * 1.5, 1) < 0.05)), "ochre2")
    dx, dy = np.abs(np.mod(d.X * 1.5 + 0.5, 1) - 0.5), np.abs(np.mod(d.Y * 1.5 + 0.5, 1) - 0.5)
    d.put(h & (dx + dy < 0.2), "corv_navy")
    d.put(h & (dx + dy < 0.1), "ivory")
    c = at["crew"]
    st = np.floor(d.Y * 3).astype(int)
    for k, cc in enumerate(("red2", "ochre", "teal2", "rust2", "ivory2")):
        d.put(c & (np.mod(st, 5) == k), cc)
    d.put(c & (np.abs(d.X - 9.5) > 3.4), "bark")
    d.planks(c & (np.abs(d.X - 9.5) > 3.4), ("bark", "wood_warm2"), "bark2", 8, "x", 111)
    w = at["workdeck"]
    d.put(w, "opt_iron2")
    d.plates(w, (3.2, 6.4, 12.6, 15.8), (20.8,), "umbra_black2", "hdeck")
    r, a = polar(d, 9.5, 21.4)
    d.put(w & (np.hypot((d.X - 9.5) / 2.9, (d.Y - 21.3) / 2.1) < 1) & (n > 0.4), "soot")
    d.put(w & (np.hypot((d.X - 9.5) / 3.0, (d.Y - 21.3) / 2.2) < 1.04) & (np.hypot((d.X - 9.5) / 3.0, (d.Y - 21.3) / 2.2) > 1), "ochre")
    hold(d, at["cargo"], 24, 30, ((0, 25, 6, 4), (13, 25, 6, 4)), "hdeck2", "dark", "opt_yellow", 113)
    ho = at["cargo"]
    t = np.clip((d.X - 7.6) / 3.8, 0, 1)                                         # one painted chili
    mid = 27.6 + 0.9 * (t - 0.4) ** 2 * 3
    d.put(ho & (d.X > 7.6) & (d.X < 11.4) & (np.abs(d.Y - mid) < 0.62 * (1 - t) ** 0.6 * np.minimum(1, t * 9)), "red2")
    d.put(ho & (d.X > 6.9) & (d.X < 7.8) & (np.abs(d.Y - 28.0 + (d.X - 7.0) * -0.1) < 0.1), "leaf2")
    return d


def chili(m, x, y, z, c="red", L=6, up=False):
    s = 1 if up else -1
    for k in range(L):
        m.ellipsoid((x + (k * k) * 0.05, y, z + s * k), (1.5 - k * 0.16, 1.4 - k * 0.15, 0.9), c)
    m.ellipsoid((x, y, z - s), (1.1, 1.1, 1), "leaf2")


def crange():
    """Four pots: mild, honest, hot, and the one with the lid chained."""
    m = model(196, 44, 66)
    m.box(-92, -12, 0, 92, 18, 18, "opt_iron2")
    m.box(-94, -14, 18, 94, 19, 21, "steel")
    m.box(-94, 14, 21, 94, 19, 62, "corv_navy")
    for z in range(24, 62, 6):
        front(m, -93, 93, z, z, "ivory2")
    for x in range(-88, 92, 8):
        front(m, x, x, 21, 61, "ivory2")
    for i in range(22):
        for j in range(6):
            if (i + j) % 3 == 0:
                front(m, -86 + i * 8, -83 + i * 8, 26 + j * 6, 28 + j * 6, ("ochre", "teal")[(i // 2 + j) % 2])
    for k, x in enumerate((-66, -22, 22, 66)):
        for t in range(18):
            rod(m, x, 0, 13 + 2 * np.sin(np.pi * t / 17.0), 23 + t, 24 + t, ("copper", "gunmetal", "copper", "umbra_black2")[k])
        rod(m, x, 0, 14.6, 40, 42, ("brass", "steel", "brass", "steel2")[k])
        rod(m, x, 0, 12.4, 39, 43, "empty")
        if k == 3:
            rod(m, x, 0, 14, 41, 44, "umbra_black2")
            rod(m, x, 0, 3, 44, 47, "red")
            line3(m, (x - 14, 0, 45), (x + 14, 0, 45), "steel", r=0.9)
        else:
            rod(m, x, 0, 12.6, 38, 40, ("fire_orange", "rust2", "red")[k])
            for j in range(7):
                m.ellipsoid((x + 9 * np.cos(j * 2.4), 8 * np.sin(j * 1.9), 40), (1.6, 1.6, 0.8), ("ochre", "leaf2", "red2")[j % 3])
            line3(m, (x + 4, 2, 40), (x + 11, 7, 54), "wood_warm", r=1)
        front(m, x - 14, x + 14, 4, 15, "opt_iron", proud=1)
        front(m, x - 10, x + 10, 6, 11, "fire_orange", proud=1)
        front(m, x - 9, x + 9, 13, 14, "steel", proud=2)
    return m


def strings():
    """Drying. By smell you could find this ship in the dark, through a
    bulkhead."""
    m = model(150, 26, 66)
    for x in (-68, 66):
        rod(m, x, 0, 6, 0, 2, "opt_iron2")
        rod(m, x, 0, 1.6, 2, 62, "wood_warm2")
    line3(m, (-68, 0, 61), (66, 0, 61), "wood_warm2", r=1.4)
    cols = ("red", "red2", "fire_orange", "red", "gold", "red2", "red", "atlas_green")
    for k in range(8):
        x = -56 + k * 16
        L = 36 + (k * 7) % 12
        line3(m, (x, 0, 60), (x, 0, 60 - L), "fabric_oat2", r=0.6)
        for j in range(0, L - 4, 3):
            for s in range(3):
                a = j * 1.3 + s * 2.1
                chili(m, x + 3 * np.cos(a), 3 * np.sin(a), 58 - j, cols[k], 5)
    return m


def cbar():
    """The long bar. First bowl free, second bowl brave."""
    m = model(262, 76, 34)
    m.box(-122, -4, 0, 122, 18, 16, "teal2")
    m.box(-124, -10, 16, 124, 20, 19, "wood_warm")
    X, Y = K.xy(m)
    for k in range(15):
        front(m, -118 + k * 16, -106 + k * 16, 3, 13, ("ochre", "ivory2", "red2")[k % 3], proud=1)
    for k in range(7):
        x = -102 + k * 34
        rod(m, x, 2, 6, 19, 22, ("corv_navy", "ivory", "red2", "teal")[k % 4])
        rod(m, x, 2, 5, 21, 23, ("rust2", "fire_orange", "rusty")[k % 3])
        m.ellipsoid((x + 1, 2, 23), (2, 2, 0.9), "ivory")
        stool(m, x, -24, ("red", "ochre", "teal2")[k % 3], 12, 8)
    for x in (-84, -14, 54):                                                    # sauces
        for j, c in enumerate(("red", "fire_orange", "atlas_green")):
            rod(m, x + j * 5, 13, 1.8, 19, 26, c)
            rod(m, x + j * 5, 13, 0.9, 26, 29, "umbra_black")
    rod(m, 18, 12, 5, 19, 31, "teal")                                           # milk, for the brave
    rod(m, 18, 12, 4.4, 19, 27, "ivory")
    m.box(86, 6, 19, 102, 16, 21, "wood_warm2")
    m.ellipsoid((94, 11, 23), (6, 4, 4), "ochre")
    return m


def peppers():
    """The nursery: two rows, sorted by who has cried."""
    m = model(150, 40, 44)
    m.box(-70, -14, 0, 70, 14, 12, "wood_warm2")
    m.box(-67, -11, 11, 67, 11, 12, "ter_dirt2")
    rnd = np.random.RandomState(15)
    cols = ("red", "fire_orange", "gold", "red", "umbra_violet", "red")
    for i in range(6):
        for y in (-5, 6):
            x = -56 + i * 22 + (4 if y > 0 else 0)
            bush(m, ((x, y, 20, 7), (x + 2, y, 26, 5)), i * 7 + (y > 0))
            for _ in range(7):
                chili(m, x + rnd.uniform(-7, 7), y - 4 + rnd.uniform(-3, 2), rnd.uniform(17, 28), cols[i], 5)
        m.box(-60 + i * 22, -16, 6, -52 + i * 22, -14, 10, "ivory")
    return m


def copper_shop():
    """Planishing hammers, rivets, a ladle for scale."""
    m = model(200, 34, 60)
    bench(m, -96, -10, 96, 12, 17, "wood_warm2", "opt_iron2", "opt_yellow2")
    m.box(-96, 13, 20, 96, 15, 57, "opt_iron")
    gx, gy, gz = m._grid()
    for k in range(7):                                                        # pans by size
        R = 9 - k
        x = -84 + sum(20 - 2 * j for j in range(k))
        r = np.hypot(gx - x, gz - 38)
        m.fill((r < R) & (gy > 9) & (gy < 13), "copper")
        m.fill((r < R - 1.6) & (gy > 8) & (gy < 11), "rust2" if k % 2 else "brass")
        front(m, x - 1, x + 1, 38 + R, 54, "gunmetal", proud=1)
    toolwall(m, 28, 96, 12, 24, 56, "bark2", 73, ("opt_yellow2", "red2", "ivory2"))
    for t in range(12):
        rod(m, -66, -1, 8 + t * 0.2, 17 + t, 18 + t, "copper")
    rod(m, -66, -1, 8.6, 26, 30, "empty")
    m.box(-44, -5, 17, -34, 4, 23, "gunmetal")
    m.ellipsoid((-39, -1, 24), (4, 4, 4), "steel")
    line3(m, (-24, -4, 19), (-6, 0, 19), "wood_warm", r=1)
    m.box(-28, -7, 17, -23, -1, 21, "steel")
    vice(m, 14, -3, 17, "opt_yellow2")
    trays(m, 32, -5, 17, ("copper", "brass", "steel", "copper"), 8)
    m.ellipsoid((78, -1, 20), (7, 6, 4), "steel")
    return m


def bigpot():
    """The big one, down from the smelter for tinning. It feeds a port."""
    m = model(168, 124, 72)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    for deg in (45, 135, 225, 315):
        t = np.radians(deg)
        line3(m, (40 * np.cos(t), 40 * np.sin(t), 0), (32 * np.cos(t), 32 * np.sin(t), 22), "opt_iron2", r=3)
    prof = 46 * np.sqrt(np.clip(1 - ((gz - 48) / 36.0) ** 2, 0, 1))
    m.fill((r < prof) & (gz > 12) & (gz < 50), "copper")
    m.fill((r < prof) & (gz > 12) & (gz < 50) & (np.abs(np.mod(gz, 12) - 6) < 0.8), "rust2")
    m.fill((np.abs(r - 47) < 3) & (gz > 48) & (gz < 52), "brass")
    m.fill((r < prof - 4) & (gz > 18), "empty")
    m.fill((r < 43) & (gz > 17) & (gz < 26) & (r < prof - 2), "steel")
    m.fill((r < 43) & (gz > 25) & (gz < 26) & (np.sin(np.arctan2(gy, gx) * 3) > 0.2) & (r < prof - 2), "ivory2")
    a = np.degrees(np.arctan2(gy, gx))
    m.fill((np.abs(r - 45) < 2) & (np.mod(a, 15) < 3) & (gz > 44) & (gz < 47), "brass")
    for s in (-1, 1):
        q = np.hypot(gx - s * 54, gz - 44)
        m.fill((np.abs(q - 8) < 2) & (np.abs(gy) < 3), "gunmetal")
    line3(m, (58, -48, 0), (42, -30, 54), "ochre", r=1.3)
    line3(m, (68, -42, 0), (52, -24, 54), "ochre", r=1.3)
    for k in range(6):
        t = (k + 0.6) / 6.6
        line3(m, (58 - 16 * t, -48 + 18 * t, 54 * t), (68 - 16 * t, -42 + 18 * t, 54 * t), "steel", r=0.9)
    m.box(-78, -44, 0, -60, -28, 12, "red2")
    line3(m, (-62, -34, 10), (-38, -20, 50), "umbra_black", r=1)
    m.box(-80, 10, 0, -62, 34, 4, "wood_warm2")
    for k in range(4):
        m.box(-78, 12 + k * 5.4, 4, -64, 16 + k * 5.4, 8, "steel")
    return m


def lin(s, fr, cover, stripe, extra=None, fold=6):
    return lambda: cot(s, fr, "ivory2", cover, stripe, extra, fold)


PIECES = {
    "stevedore": {"pins_a": pins(False), "pins_b": pins(True), "balls": ballrack, "shoes": shoes, "booth": alley_booth, "shop": alley_shop, "setter": setter,
                  "cot_a": lin(TID, "gunmetal2", "teal2", "ivory2"), "cot_b": lin(TID, "gunmetal2", "red2", "ochre", book, 5)},
    "dray": {"stall_a": stall("red2", 1), "stall_b": stall("teal2", 4), "stall_c": stall("ochre", 6), "trike": trike, "table": breakfast, "shop": florist_shop, "glasshouse": glasshouse, "buckets": buckets,
             "cot_a": lin(ATL, "wood_warm2", "atlas_green2", "atlas_cream2"), "cot_b": lin(ATL, "wood_warm2", "neon_pink2", "ivory2", bear, 5)},
    "teamster": {"pipe": halfpipe, "pit": pit, "boards": boards, "shop": skate_shop, "press": deckpress, "ramp": ramp,
                 "cot_a": lin(ATL, "bark", "umbra_black2", "neon_pink"), "cot_b": lin(ATL, "bark", "teal2", "gold", None, 9), "cot_c": lin(ATL, "bark", "ochre", "umbra_black2", bear, 5)},
    "dredger": {"banquet": banquet, "curios": curios, "armour": armour, "horn": horn, "rugs": rugs, "shop": reclaim_shop, "harpsichord": harpsichord, "dresser": dresser,
                "cot_a": lin(TID, "bark", "red2", "gold2"), "cot_b": lin(TID, "bark", "corv_navy", "ivory2", book, 5), "cot_c": lin(TID, "bark", "rust2", "ochre", None, 8)},
    "capstan": {"flash": flash, "chair": tattoo, "table": parlour_table, "shop": ink_shop, "drum": drum, "plate": inkplate,
                "cot_a": lin(TID, "gunmetal2", "umbra_black2", "red2"), "cot_b": lin(TID, "gunmetal2", "red2", "ivory2", book, 5)},
    "dragline": {"skeleton": skeleton, "drawers": drawers, "table": digtable, "shop": dig_shop, "block": digblock, "jackets": jackets, "skull": bigskull,
                 "cot_a": lin(OPT, "opt_iron2", "ochre2", "bark"), "cot_b": lin(OPT, "opt_iron2", "rust2", "ivory2", bear, 5), "cot_c": lin(OPT, "opt_iron2", "olive", "ochre", book, 8)},
    "cauldron": {"range": crange, "strings": strings, "bar": cbar, "peppers": peppers, "shop": copper_shop, "pot": bigpot,
                 "cot_a": lin(OPT, "opt_iron2", "red2", "ochre"), "cot_b": lin(OPT, "opt_iron2", "teal2", "ivory2", book, 5), "cot_c": lin(OPT, "opt_iron2", "ochre", "red2", None, 8)},
}
DECKS = {"stevedore": stevedore_deck, "dray": dray_deck, "teamster": teamster_deck, "dredger": dredger_deck, "capstan": capstan_deck, "dragline": dragline_deck, "cauldron": cauldron_deck}
