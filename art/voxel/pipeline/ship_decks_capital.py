"""Galaxy at Large: the hand-drawn decks of the six capital ships
(vx_sk_<ship>_*). Same rules as ship_decks_large.py; plans in
godot/src/stations/ship_decks_capital.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| leviathan | a public swimming bath | board, loungers, kiosk, cabins, chairlift; shop, house, cutter |
| bastion | a castle's great hall | hearth, roundtable, throne, banner_a to c; shop, trebuchet, gate |
| monarch | a palace of giant chess | king to pawn, table, trophies; shop, carving, blanks |
| worldbreaker | a football ground | goal_w, goal_e, terrace, score, balls, changing; shop, keeper, roller |
| derrick | a frontier saloon | bar, piano, poker, tub, horse; shop, wagon |
| clydesdale | an aquarium | reef, tank_a, tank_b, jelly, touch, table; shop, sub, pump |
"""
from ship_decks_kit import (ATL, CRV, K, M, OPT, WAR, bear, bench, blob, book, books, bridge, chair, cot, cushion, deck, frame, front, grain, hazard, hold, jars, line3, model, mug, np, plate, rod, rug, shelves, stool, table, toolwall, trays, vice)

SHAPES = {
    "leviathan": (21, [("nose", 2, 6), ("bridge", 3, 6), ("hab", 10, 0), ("crew", 7, 0), ("workdeck", 9, 0), ("cargo", 14, 0), ("bay", 16, 0), ("engine", 3, 0)]),
    "bastion": (21, [("nose", 2, 6), ("bridge", 3, 6), ("hab", 10, 0), ("crew", 7, 0), ("workdeck", 9, 0), ("cargo", 10, 0), ("bay", 15, 0), ("engine", 2, 0)]),
    "monarch": (21, [("nose", 2, 6), ("bridge", 3, 6), ("hab", 12, 0), ("crew", 8, 0), ("workdeck", 9, 0), ("cargo", 10, 0), ("bay", 18, 0), ("engine", 2, 0)]),
    "worldbreaker": (21, [("nose", 2, 6), ("bridge", 3, 6), ("hab", 13, 0), ("crew", 8, 0), ("workdeck", 9, 0), ("cargo", 10, 0), ("bay", 17, 0), ("engine", 2, 0)]),
    "derrick": (21, [("nose", 2, 6), ("bridge", 3, 6), ("hab", 8, 0), ("crew", 6, 0), ("workdeck", 8, 0), ("cargo", 17, 0)]),
    "clydesdale": (21, [("nose", 2, 6), ("bridge", 3, 6), ("hall", 2, 8), ("hab", 7, 0), ("hall", 5, 8), ("crew", 7, 0), ("hall", 4, 8), ("workdeck", 7, 0), ("hall", 5, 8), ("cargo", 8, 0), ("hall", 2, 8), ("bay", 12, 0)]),
}


def ring(d, x, y, r, w=0.06):
    return np.abs(np.hypot(d.X - x, d.Y - y) - r) < w


def bay(d, at, y0, y1, mark, seed):
    """The shuttle bay: a lit centre line, a pad either side, tyre marks; and
    the engine room's gratings aft of it."""
    q = at["bay"]
    n = grain(d, seed)
    d.put(q, "hdeck")
    d.plates(q, (3.5, 7.0, 14.0, 17.5), tuple(np.arange(y0 + 3, y1, 3)), "umbra_black2", "hdeck2")
    for x in (3.5, 17.5):
        cy = (y0 + y1) / 2.0
        d.put(q & ring(d, x, cy, 2.6, 0.09), mark)
        d.put(q & ring(d, x, cy, 2.3, 0.035), mark)
        d.put(q & (np.abs(d.X - x) < 0.07) & (np.abs(d.Y - cy) < 1.5), mark)
        d.put(q & (np.abs(d.Y - cy) < 0.07) & (np.abs(d.X - x) < 1.5), mark)
    for x in (7.6, 13.4):
        d.put(q & (np.abs(d.X - x) < 0.09) & (np.mod(d.Y, 1.2) < 0.8), mark)
    d.put(q & (np.abs(np.abs(d.X - 10.5) - 0.5) < 0.05) & (np.mod(d.Y, 1.0) < 0.55), "ivory2")
    d.put(q & (n > 0.975), "soot")
    if "engine" in at:
        e = at["engine"]
        d.put(e, "dark")
        d.grate(e, step=6)
        hazard(d, d.area(0, y1, 21, y1 + 0.16), mark)


# ================================================================ the Leviathan


def leviathan_deck():
    """The baths. The water is ballast; swimming in it was somebody's idea,
    and the somebody has a plaque."""
    d, at, top = deck(SHAPES["leviathan"], "hdeck2")
    n = grain(d, 201)
    bridge(d, at, "floor3", "dark", "atlas_cream")
    h = at["hab"]
    d.put(h, "ivory2")
    d.put(h & ((d.u % 8 == 0) | (d.v % 8 == 0)), "atlas_cream2")
    d.put(h & (np.mod(d.u // 8 * 3 + d.v // 8 * 5, 11) == 0), "teal2")
    pool = d.area(3.6, 7.6, 16.4, 12.2, 0.6)
    d.put(d.area(3.1, 7.1, 16.9, 12.7, 0.8), "corv_navy")
    d.put(d.area(3.25, 7.25, 16.75, 12.55, 0.7), "ivory")
    d.put(d.area(3.45, 7.45, 16.55, 12.35, 0.65) & ((d.u // 4 + d.v // 4) % 2 == 0), "teal2")
    d.put(pool, "liq_lit")
    for y in (8.75, 9.9, 11.05):                                              # lane ropes
        d.put(pool & (np.abs(d.Y - y) < 0.055), "ivory")
        d.put(pool & (np.abs(d.Y - y) < 0.055) & (np.mod(d.X, 0.7) < 0.35), "red")
    for x0 in (3.25, 16.3):
        for y in (8.2, 9.3, 10.5, 11.6):
            d.put(d.area(x0, y - 0.25, x0 + 0.45, y + 0.25), "atlas_green", 1)
    for x, y, a, b in ((2.0, 9.2, 0.5, 0.25), (17.6, 12.3, 0.6, 0.3), (11.4, 14.4, 0.8, 0.2)):
        d.put(blob(d, x, y, a, b), "liq_puddle")
    c = at["crew"]
    d.planks(c, ("wood_warm", "ochre2", "wood_warm2"), "bark", 8, "y", 203)
    rug(d, 7.4, 17.0, 13.6, 20.6, "teal2", "ivory", 0.4, "ivory2")
    r = np.hypot((d.X - 10.5) / 1.3, d.Y - 18.8)
    d.put(c & (np.abs(np.mod(r, 0.5) - 0.25) < 0.05) & (r < 1.2), "ivory", 1)
    w = at["workdeck"]
    d.put(w, "ter_conc2")
    d.plates(w, (3.5, 7, 10.5, 14, 17.5), (25, 28), "ter_conc")
    frame(d, 5.6, 24.6, 15.4, 29.6, 0.12, "atlas_green", 0.4)
    d.put(w & (n > 0.965), "soot")
    hold(d, at["cargo"], 31, 45, ((0, 32, 7, 13), (14, 32, 7, 13)), "hdeck2", "dark", "atlas_cream", 205)
    ho = at["cargo"]
    for k in range(3):
        d.put(ho & (np.abs(d.Y - 38 - k * 0.7 - 0.22 * np.sin(d.X * 3.4)) < 0.11) & (np.abs(d.X - 10.5) < 2.2), "atlas_green")
    bay(d, at, 45, 61, "atlas_cream2", 207)
    return d


def board():
    """Three metres. Form is judged from the loungers, loudly."""
    m = model(60, 130, 64)
    for x in (-14, 12):
        for y in (20, 54):
            line3(m, (x, y, 0), (x, y, 44), "steel", r=1.6)
    m.box(-16, 16, 42, 16, 58, 45, "atlas_green")
    m.box(-8, -58, 45, 8, 52, 47, "ivory")
    m.box(-8, -58, 47, 8, -20, 47.6, "teal2")
    for y in (18, 56):
        line3(m, (-15, y, 45), (-15, y, 58), "steel", r=0.9)
        line3(m, (15, y, 45), (15, y, 58), "steel", r=0.9)
    for x in (-15, 15):
        line3(m, (x, 18, 58), (x, 56, 58), "steel", r=0.9)
    for x in (-6, 6):
        line3(m, (x, 60, 0), (x, 58, 56), "steel", r=0.9)
    for k in range(7):
        m.box(-6, 58, 5 + k * 6, 6, 60, 7 + k * 6, "steel")
    return m


def loungers():
    m = model(150, 70, 30)
    for k, c in enumerate(("red2", "teal2", "ochre")):
        x = -48 + k * 48
        for dx in (-12, 10):
            for y in (-24, 22):
                m.box(x + dx, y, 0, x + dx + 2, y + 2, 9, "ivory")
        m.box(x - 13, -28, 8, x + 13, 10, 10, "ivory")
        cushion(m, x - 12, -27, x + 12, 10, 9, 13, c, r=2)
        gx, gy, gz = m._grid()
        m.fill((np.abs(gx - x) < 12) & (gy > 8) & (gy < 27) & (np.abs(gz - 11 - (gy - 8) * 0.62) < 2.4), c)
        for y in (-20, -10, 0):
            m.box(x - 12, y, 12, x + 12, y + 3, 14, "ivory2")
    m.box(-26, -4, 0, -22, 0, 8, "ivory")
    rod(m, -24, -2, 7, 8, 9, "ivory")
    rod(m, -24, -2, 2, 9, 14, "fire_orange")
    line3(m, (-24, -2, 14), (-21, -2, 18), "red", r=0.5)
    m.ellipsoid((24, -16, 7), (8, 8, 7), "ivory")                               # a beach ball
    gx, gy, gz = m._grid()
    a = np.degrees(np.arctan2(gy + 16, gx - 24))
    m.fill((np.hypot(np.hypot(gx - 24, gy + 16), gz - 7) < 8.4) & (np.mod(a, 120) < 60), "red", only_solid=True)
    return m


def baths_kiosk():
    """Tickets, towels, chips. The chips fund the towels."""
    m = model(150, 56, 72)
    m.box(-60, -4, 0, 60, 24, 24, "ivory")
    m.box(-62, -8, 24, 62, 24, 27, "atlas_green")
    m.box(-60, 20, 27, 60, 24, 60, "atlas_cream2")
    for x in (-60, 57):
        m.box(x, -2, 27, x + 3, 22, 60, "ivory")
    gx, gy, gz = m._grid()
    z0 = 60 + (gy - 4) * 0.25
    q = (np.abs(gx) < 66) & (gy > -14) & (gy < 26) & (np.abs(gz - z0) < 1.6)
    m.fill(q, "ivory")
    m.fill(q & (np.mod(gx, 16) < 8), "atlas_green")
    for i in range(8):
        for j in range(3):
            if (i + j) % 2 == 0:
                front(m, -58 + i * 15, -46 + i * 15, 2 + j * 7, 8 + j * 7, "teal2")
    for k, c in enumerate(("teal2", "red2", "ivory", "ochre", "teal2")):        # towels
        m.box(-54 + k * 13, 8, 27, -43 + k * 13, 20, 33 + (k * 3) % 5, c)
    m.box(16, 2, 27, 30, 12, 36, "red2")
    for k in range(5):
        m.box(17 + k * 2.6, 3 + (k % 3) * 2, 36, 18.6 + k * 2.6, 5 + (k % 3) * 2, 41, "ochre")
    m.box(38, 0, 27, 54, 12, 37, "steel")
    front(m, 40, 52, 30, 35, "lamp_amber")
    front(m, -14, 14, 46, 55, "corv_navy", proud=1)
    front(m, -11, 11, 48, 53, "ivory", proud=2)
    return m


def cabins():
    """Changing cabins. Number four sticks, so sing."""
    m = model(262, 40, 60)
    for k in range(6):
        x = -122 + k * 41
        c = ("red2", "teal2", "ochre", "corv_navy", "atlas_green", "rust2")[k]
        m.box(x, -4, 0, x + 38, 16, 50, "ivory")
        front(m, x + 5, x + 33, 3, 42, c, proud=0)
        for j in range(6):
            front(m, x + 5, x + 33, 6 + j * 6, 6 + j * 6, "ivory", proud=1)
        front(m, x + 28, x + 30, 20, 23, "brass", proud=2)
        gx, gy, gz = m._grid()
        m.fill((gx > x - 1) & (gx < x + 39) & (gy > -7) & (gy < 18) & (gz > 49) & (gz < 57 - np.abs(gx - x - 19) * 0.35), c)
        if k == 3:
            m.box(x + 9, -8, 28, x + 18, -6, 40, "red")
    return m


def lifeguard():
    m = model(50, 56, 66)
    for x in (-15, 12):
        for y in (-12, 14):
            line3(m, (x, y * 1.4, 0), (x * 0.8, y * 0.6, 40), "ivory", r=1.5)
    for k in range(4):
        m.box(-14 + k, -16 + k * 2, 8 + k * 8, 13 - k, -14 + k * 2, 10 + k * 8, "ivory")
    m.box(-13, -9, 38, 12, 11, 41, "ivory")
    m.box(-13, 9, 41, 12, 12, 58, "red")
    m.box(-4, 8, 46, 3, 9.4, 54, "ivory")
    m.box(-8, 8, 48.5, 7, 9.4, 51.5, "ivory")
    m.box(-15, -9, 46, -12, 11, 48, "red")
    m.box(11, -9, 46, 14, 11, 48, "red")
    gx, gy, gz = m._grid()
    r = np.hypot(gx - 17, gz - 22)
    m.fill((np.abs(gy + 14) < 2) & (np.abs(r - 6) < 2), "ivory")
    m.fill((np.abs(gy + 14) < 2) & (np.abs(r - 6) < 2) & (np.mod(np.degrees(np.arctan2(gz - 22, gx - 17)), 90) < 30), "red")
    return m


def container_shop():
    m = model(230, 34, 60)
    bench(m, -112, -10, 112, 12, 17, "wood_warm", "gunmetal2", "atlas_green2")
    m.box(-112, 13, 20, 112, 15, 57, "atlas_green2")
    toolwall(m, -110, -20, 12, 24, 56, "bark", 211, ("red2", "ochre", "atlas_cream"))
    toolwall(m, 60, 112, 12, 24, 56, "bark", 213, ("red2", "ochre", "atlas_cream"))
    m.box(-14, 9, 26, 54, 14, 54, "ivory2")                                     # the plan of the house
    for a, b in (((-8, 30), (48, 30)), ((-8, 48), (48, 48)), ((-8, 30), (-8, 48)), ((48, 30), (48, 48)), ((14, 30), (14, 48)), ((30, 39), (48, 39))):
        line3(m, (a[0], 8.6, a[1]), (b[0], 8.6, b[1]), "corv_navy", r=0.8)
    vice(m, -80, -3, 17, "atlas_green2")
    trays(m, -60, -5, 17, ("brass", "steel", "copper"), 8)
    for k, c in enumerate(("red2", "teal2", "ochre", "ivory", "atlas_green")):   # paint
        rod(m, -14 + k * 13, -1, 5, 17, 26, "steel")
        rod(m, -14 + k * 13, -1, 4, 25, 26.6, c)
    m.box(62, -6, 17, 92, 4, 21, "wood_warm")
    m.box(70, -4, 21, 84, 2, 25, "red2")
    return m


def boxhouse():
    """A forty-foot container, on its way to being a cottage. The buyer
    wanted a porch. Everybody wants a porch."""
    m = model(262, 126, 58)
    gx, gy, gz = m._grid()
    X, Y = K.xy(m)
    out = (np.abs(X) < 122) & (np.abs(Y - 14) < 44)
    inn = (np.abs(X) < 118) & (np.abs(Y - 14) < 40)
    m.g[out, 0:4] = M["gunmetal2"]
    m.g[out & ~inn, 4:44] = M["atlas_green"]
    rib = (np.floor(X / 4) % 2 == 0)
    m.g[out & ~inn & rib, 4:44] = M["atlas_green2"]
    m.g[inn, 4] = M["wood_warm"]
    m.g[inn & (np.floor(Y) % 7 == 0), 4] = M["bark"]
    m.g[out & ~inn, 43] = M["atlas_cream"]
    m.box(-22, -26, 4, -19, 54, 40, "ivory")                                    # a wall inside
    m.box(-22, 0, 4, -19, 18, 34, "empty")
    for x0, x1 in ((-96, -62), (34, 74)):                                       # windows, a door
        m.box(x0, -32, 14, x1, -24, 34, "empty")
        m.box(x0 - 2, -31, 12, x1 + 2, -29, 14, "ivory")
        m.box(x0 - 2, -31, 34, x1 + 2, -29, 36, "ivory")
        m.box((x0 + x1) / 2 - 1, -30, 14, (x0 + x1) / 2 + 1, -28, 34, "ivory")
    m.box(-10, -32, 4, 14, -24, 38, "empty")
    m.box(-12, -31, 4, -10, -28, 40, "ivory")
    m.box(14, -31, 4, 16, -28, 40, "ivory")
    m.box(-40, -58, 0, 50, -31, 4, "wood_warm")                                  # the porch
    for x in range(-36, 50, 8):
        m.box(x, -58, 3, x + 1, -31, 4.4, "bark")
    for x in (-38, 46):
        line3(m, (x, -56, 4), (x, -56, 30), "ivory", r=1.4)
    m.box(-100, 22, 4, -52, 50, 12, "wood_warm2")                                # a bed, a stove, a sink
    cushion(m, -98, 23, -54, 49, 11, 16, "ivory2", r=3)
    m.box(-80, 23, 14, -53, 49, 17, "red2")
    m.box(20, 38, 4, 96, 52, 20, "ivory")
    m.box(18, 37, 19, 98, 53, 22, "wood_warm2")
    m.box(30, 41, 20, 44, 50, 23, "steel")
    m.box(74, 40, 21, 92, 51, 23, "umbra_black")
    rod(m, 60, 4, 13, 14, 16, "wood_warm")
    rod(m, 60, 4, 2, 4, 14, "wood_warm2")
    stool(m, 82, 4, "ochre", 14, 7)
    m.box(100, -20, 4, 114, 16, 30, "gunmetal")                                  # the wall still coming off
    return m


def plasma():
    m = model(56, 60, 60)
    m.box(-14, 0, 0, 16, 22, 28, "red2")
    m.box(-15, -1, 27, 17, 23, 30, "atlas_cream")
    front(m, -10, 12, 14, 24, "umbra_black", proud=1)
    front(m, -8, -4, 16, 22, "lamp_green", proud=2)
    front(m, 0, 10, 17, 19, "lamp_amber", proud=2)
    for x in (-10, 12):
        rod(m, x, 26, 5, 0, 50, "atlas_green2" if x < 0 else "steel2")
        rod(m, x, 26, 2, 50, 56, "brass")
    line3(m, (-10, 0, 10), (-20, -18, 2), "umbra_black", r=1)
    line3(m, (-20, -18, 2), (6, -24, 2), "umbra_black", r=1)
    line3(m, (6, -24, 2), (16, -22, 3), "copper", r=1.8)
    return m


# ================================================================ the Bastion


def bastion_deck():
    """Flagstones cut from the first rock she broke. Rushes, dog hair, one
    dropped lance."""
    d, at, top = deck(SHAPES["bastion"], "hdeck2")
    n = grain(d, 221)
    bridge(d, at, "opt_iron", "dark", "opt_yellow2")

    def flags(q, a, b, c, k):
        row = np.floor(d.Y * k)
        x = d.X * k * 0.8 + np.mod(row * 0.37, 1)
        d.put(q, a)
        t = np.mod(np.floor(x) * 7 + row * 5, 6)
        d.put(q & (t < 2), b)
        d.put(q & (t == 4), c)
        d.put(q & ((np.mod(x, 1) < 0.07) | (np.mod(d.Y * k, 1) < 0.09)), "umbra_black2")

    h = at["hab"]
    flags(h, "rock3", "ter_gravel", "rock2", 1.3)
    d.put(d.area(9.4, 5, 11.6, 15), "war_red2")
    frame(d, 9.4, 4.9, 11.6, 15.1, 0.12, "gold2")
    for r, c in ((3.5, "war_red2"), (3.3, "gold2"), (3.15, "war_red2")):
        d.put(h & (np.hypot(d.X - 10.5, d.Y - 10.9) < r), c)
    c = at["crew"]
    d.planks(c, ("bark", "wood_warm2"), "bark2", 10, "x", 223)
    rug(d, 7.3, 17.2, 13.7, 20.6, "corv_navy", "gold2", 0.2, "ivory2")
    for sx in (-1, 1):                                                        # two lions, or two dogs
        x, y = 10.5 + sx * 1.3, 18.9
        q = (np.hypot((d.X - x) / 0.75, (d.Y - y) / 0.38) < 1) | (np.hypot(d.X - x - sx * 0.7, d.Y - y + 0.42) < 0.32)
        for k in (-0.5, 0.45):
            q |= (np.abs(d.X - x - k) < 0.1) & (d.Y > y) & (d.Y < y + 0.72)
        d.put(q, "gold2", 1)
    w = at["workdeck"]
    flags(w, "hdeck2", "hdeck", "ter_conc", 0.8)
    d.put(w & (n > 0.95) & (np.hypot((d.X - 10.5) / 5, (d.Y - 27) / 2.6) < 1), "ochre2")
    hold(d, at["cargo"], 31, 41, ((0, 32, 6, 8), (15, 32, 6, 8)), "hdeck2", "dark", "opt_yellow", 225)
    ho = at["cargo"]
    u, v = np.abs(d.X - 10.5), d.Y - 35.8                                       # her shield
    sh = (u < 1.9) & (v > -2) & (u < 1.9 * np.sqrt(np.clip(1 - np.clip(v, 0, 9) / 2.7, 0, 1)))
    d.put(ho & sh, "opt_yellow")
    s2 = (u < 1.7) & (v > -1.8) & (u < 1.72 * np.sqrt(np.clip(1 - np.clip(v, 0, 9) / 2.45, 0, 1)))
    d.put(ho & s2, "war_red2")
    d.put(ho & s2 & (np.abs(d.X - 10.5) < 0.16), "opt_yellow")
    d.put(ho & s2 & (np.abs(v + 0.4) < 0.16), "opt_yellow")
    bay(d, at, 41, 56, "opt_yellow2", 227)
    return d


def greathearth():
    """You could roast an ox. They roast whatever the galley will not
    identify."""
    m = model(200, 50, 78)
    gx, gy, gz = m._grid()
    m.box(-88, 0, 0, 88, 22, 66, "rock3")
    row = np.floor(gz / 8)
    m.fill((gy < 1) & (gy > -1) & ((np.mod(gz, 8) < 1) | (np.mod(gx + row * 9, 20) < 1)), "rock2", only_solid=True)
    m.box(-92, -4, 0, 92, 4, 4, "rock2")
    m.box(-90, -3, 52, 90, 22, 57, "bark")
    arch = (np.abs(gx) < 56) & (gz < 26 + 18 * np.sqrt(np.clip(1 - (gx / 56) ** 2, 0, 1))) & (gz > 3) & (gy < 18)
    m.fill(arch, "empty")
    m.fill(arch & (gy > 15), "soot", only_solid=False)
    for k in range(9):
        x = -40 + k * 10
        m.cylinder((x, 6 + (k % 3) * 3, 6), 3, 16, "x", "bark" if k % 2 else "wood_warm2")
        m.ellipsoid((x, 8, 12 + (k * 5) % 6), (5, 3.4, 8), "fire_orange")
        m.ellipsoid((x + 2, 7, 10 + (k * 3) % 5), (3, 2.6, 6), "fire_yellow")
    line3(m, (-52, 4, 30), (52, 4, 30), "gunmetal", r=1.2)
    m.ellipsoid((0, 4, 30), (17, 6, 7), "rust2")
    for x in (-52, 52):
        line3(m, (x, 4, 3), (x, 4, 32), "gunmetal", r=1.6)
    for x, c in ((-72, "war_red2"), (72, "corv_navy")):                          # shields over it
        m.ellipsoid((x, -1, 40), (9, 3, 11), c)
        front(m, x - 1, x + 1, 30, 50, "gold2", proud=1)
    for k, c in enumerate(("gold", "steel", "gold2", "steel")):
        x = -36 + k * 24
        rod(m, x, 6, 4, 57, 60, c)
        rod(m, x, 6, 1.6, 60, 64, c)
        rod(m, x, 6, 4, 64, 71, c)
    return m


def roundtable():
    """Nobody sits at the head. Three of them have measured."""
    m = model(210, 200, 30)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    a = np.degrees(np.arctan2(gy, gx))
    rod(m, 0, 0, 22, 0, 13, "bark2")
    m.fill((r < 62) & (gz > 12) & (gz < 16), "wood_warm2")
    t = (gz > 14) & (gz < 16)
    m.fill(t & (r < 62) & (np.mod(np.floor((a + 180) / 30), 2) == 0), "bark")
    m.fill(t & (np.abs(r - 60) < 1.6), "gold2")
    m.fill(t & (np.abs(r - 26) < 1), "gold2")
    m.fill(t & (r < 25), "war_red2")
    m.fill(t & (r < 21 * np.abs(np.cos(np.radians(a * 4))) + 3), "gold2")
    for k in range(12):
        u = np.radians(k * 30 + 15)
        c, s = np.cos(u), np.sin(u)
        if k % 3 != 2:
            plate(m, 46 * c, 46 * s, 16, ("ochre", "rusty", "red2")[k % 3], "steel")
        rod(m, 36 * np.cos(u + 0.2), 36 * np.sin(u + 0.2), 2, 16, 21, "gold" if k % 2 else "steel")
        x, y = 79 * c, 77 * s
        rod(m, x, y, 9, 0, 11, "bark2")
        rod(m, x, y, 9.4, 9, 12, ("war_red2", "corv_navy", "atlas_green2", "ochre2")[k % 4])
    m.ellipsoid((6, 6, 20), (13, 9, 5), "rust2")                                 # what was roasted
    m.ellipsoid((-12, -8, 18), (5, 5, 3), "leaf2")
    for x, y in ((-14, 10), (12, -14)):
        rod(m, x, y, 1, 16, 26, "ivory")
        rod(m, x, y, 0.8, 26, 28, "fire_yellow")
    return m


def throne():
    m = model(76, 60, 78)
    m.box(-32, -24, 0, 32, 26, 5, "rock2")
    m.box(-26, -16, 5, 26, 26, 9, "rock3")
    m.box(-17, -8, 9, 17, 18, 20, "bark")
    cushion(m, -13, -8, 13, 12, 19, 24, "war_red2", r=3)
    m.box(-17, 12, 9, 17, 18, 62, "bark")
    front(m, -12, 12, 26, 54, "war_red2", proud=1)
    front(m, -3, 3, 34, 44, "gold", proud=2)
    front(m, -6, 6, 38, 40, "gold", proud=2)
    for s in (-1, 1):
        m.box(min(s * 13, s * 19), -8, 20, max(s * 13, s * 19), 14, 29, "bark")
        m.ellipsoid((s * 16, -8, 30), (4, 4, 4), "gold2")
        rod(m, s * 15, 15, 2.4, 62, 72, "gold2")
        m.ellipsoid((s * 15, 15, 73), (3.4, 3.4, 3.4), "gold")
    m.box(-13, 13, 62, 13, 17, 67, "gold2")
    return m


def hallbanner(a, b, k):
    def make():
        m = model(56, 14, 78)
        gx, gy, gz = m._grid()
        line3(m, (-22, 0, 74), (22, 0, 74), "gold2", r=1.6)
        q = (np.abs(gx) < 18) & (np.abs(gy) < 1) & (gz < 74) & (gz > 18 + 10 * (1 - np.abs(gx) / 18.0) * -1 + 8)
        m.fill(q, a)
        m.fill(q & (np.abs(np.abs(gx) - 15.5) < 1), b)
        z = 50
        if k == 0:                                                            # a hammer
            m.fill(q & (((np.abs(gx) < 2) & (np.abs(gz - z) < 14)) | ((np.abs(gx) < 9) & (np.abs(gz - z - 9) < 4))), b)
        elif k == 1:                                                          # a tower
            m.fill(q & (np.abs(gx) < 8) & (np.abs(gz - z) < 11), b)
            m.fill(q & (np.abs(gx) < 8) & (gz > z + 7) & (np.mod(gx + 8, 5.4) < 2), a)
            m.fill(q & (np.abs(gx) < 2.4) & (gz < z - 3) & (gz > z - 11), a)
        else:                                                                 # a drill, rampant
            m.fill(q & (np.abs(gx) < (z + 14 - gz) * 0.4) & (np.abs(gz - z) < 13), b)
            m.fill(q & (np.mod(gz + gx * 0.7, 7) < 2) & (np.abs(gx) < (z + 14 - gz) * 0.4) & (np.abs(gz - z) < 13), a)
        return m
    return make


def armoury():
    m = model(230, 34, 62)
    bench(m, -112, -10, 112, 12, 17, "bark", "opt_iron2", "war_red2")
    m.box(-112, 13, 20, 112, 15, 60, "bark2")
    gx, gy, gz = m._grid()
    for k in range(5):                                                        # shields, being painted
        x = -98 + k * 23
        q = (np.abs(gx - x) < 9 * np.sqrt(np.clip(1 - np.clip(38 - gz, 0, 99) / 15.0, 0, 1))) & (gz < 53) & (gz > 24)
        c, e = (("war_red2", "gold2"), ("corv_navy", "ivory2"), ("atlas_green2", "gold2"), ("ivory2", "ivory2"), ("wood_warm2", "wood_warm2"))[k]
        m.fill(q & (gy > 9) & (gy < 13), c)
        if k < 3:
            m.fill(q & (gy > 8) & (gy < 10) & ((np.abs(gx - x) < 1.6) if k == 0 else (np.abs(gz - 42 + (gx - x) * 0.7) < 2) if k == 1 else (np.abs(gz - 42) < 2)), e)
    toolwall(m, 16, 112, 12, 24, 58, "bark", 229, ("war_red2", "ochre", "opt_yellow2"))
    for k in range(3):
        line3(m, (-20 + k * 10, 8, 20), (-14 + k * 10, 10, 58), "steel", r=1)
        m.box(-23 + k * 10, 6, 24, -13 + k * 10, 9, 26, "gold2")
    m.ellipsoid((-80, -1, 22), (6, 6, 7), "steel")
    front(m, -84, -76, 22, 23, "umbra_black")
    m.box(-60, -6, 17, -30, 5, 19, "steel2")
    vice(m, 40, -3, 17, "war_red2")
    trays(m, 58, -5, 17, ("war_red2", "gold2", "corv_navy", "ivory"), 8)
    rod(m, 6, -1, 5, 17, 25, "opt_iron")
    return m


def trebuchet():
    """It works. They were asked, politely, to stop proving it."""
    m = model(230, 116, 69)
    for y in (-34, 30):
        m.box(-96, y, 6, 96, y + 6, 12, "wood_warm2")
        for x in (-80, 72):
            rod_ = 8
            m.cylinder((x, y + (10 if y > 0 else -4), rod_), rod_, 5, "y", "bark")
            m.cylinder((x, y + (12 if y > 0 else -6), rod_), 3, 3, "y", "gunmetal")
        line3(m, (-46, y + 3, 12), (0, y + 3, 58), "wood_warm", r=2.6)
        line3(m, (46, y + 3, 12), (0, y + 3, 58), "wood_warm", r=2.6)
        line3(m, (-24, y + 3, 33), (24, y + 3, 33), "wood_warm2", r=2)
    for x in (-90, -30, 30, 84):
        m.box(x, -34, 7, x + 6, 36, 11, "wood_warm")
    m.cylinder((0, 0, 58), 3, 74, "y", "gunmetal")
    line3(m, (-104, 0, 20), (52, 0, 66), "wood_warm", r=3.4)                      # the arm
    for k in range(5):
        x = -80 + k * 26
        m.ellipsoid((x, 0, 20 + (x + 104) * 0.295), (2, 5, 5), "gunmetal")
    m.box(36, -16, 26, 66, 18, 52, "opt_yellow2")                                 # the weight: ore
    m.box(38, -14, 50, 64, 16, 54, "rock2")
    for x, y in ((44, -6), (56, 4), (48, 8)):
        m.ellipsoid((x, y, 54), (6, 6, 4), "rock3")
    front(m, 38, 64, 30, 32, "umbra_black")
    front(m, 38, 64, 46, 48, "umbra_black")
    line3(m, (-104, 0, 20), (-84, -8, 13), "fabric_oat", r=0.8)
    line3(m, (-104, 0, 20), (-84, 8, 13), "fabric_oat", r=0.8)
    m.ellipsoid((-78, 0, 17), (8, 8, 7), "rock2")
    return m


def portcullis():
    m = model(120, 24, 66)
    for x in (-54, 50):
        m.box(x, -8, 0, x + 6, 8, 4, "wood_warm2")
    gx, gy, gz = m._grid()
    q = (np.abs(gx) < 48) & (gz > 4) & (gz < 62)
    m.fill(q & (np.abs(gy) < 1.6) & (np.mod(gx + 48, 13) < 3.4) & (gz > 6), "gunmetal")
    m.fill(q & (np.abs(gy + 1) < 1.6) & (np.mod(gz, 12) < 3) & (gz > 12), "gunmetal2")
    for k in range(8):
        for z in range(24, 62, 12):
            m.ellipsoid((-46.4 + k * 13, -3, z + 1.5), (1.4, 1, 1.4), "rust2")
        m.box(-48 + k * 13, -1.6, 2, -45 + k * 13, 1.6, 7, "rust2")
    for x in (-56, 50):
        m.box(x, -3, 0, x + 6, 3, 64, "wood_warm")
    m.box(-56, -3, 61, 56, 3, 65, "wood_warm")
    return m


# ================================================================ the Monarch


def monarch_deck():
    """Eight by eight, a tile a square. The staff play it on Fridays; the
    drones play it the rest of the week."""
    d, at, top = deck(SHAPES["monarch"], "hdeck2")
    n = grain(d, 241)
    bridge(d, at, "crv_navy" if "crv_navy" in M else "corv_navy", "umbra_black2", "gold2")
    h = at["hab"]
    d.planks(h, ("wood_warm2", "bark"), "bark2", 8, "y", 243)
    x0, y0, k = 5.3, 6.6, 1.3
    b = d.area(x0, y0, x0 + 8 * k, y0 + 7 * k)
    d.put(d.area(x0 - 0.45, y0 - 0.45, x0 + 8 * k + 0.45, y0 + 7 * k + 0.45), "corv_navy")
    frame(d, x0 - 0.3, y0 - 0.3, x0 + 8 * k + 0.3, y0 + 7 * k + 0.3, 0.1, "gold2")
    i, j = np.floor((d.X - x0) / k).astype(int), np.floor((d.Y - y0) / k).astype(int)
    d.put(b, "ivory2")
    d.put(b & ((i + j) % 2 == 1), "umbra_black2")
    vein = np.abs(np.sin(d.X * 3.1 + 1.7 * np.sin(d.Y * 2.3) + d.Y)) < 0.035
    d.put(b & vein & ((i + j) % 2 == 0), "ter_conc2")
    d.put(b & vein & ((i + j) % 2 == 1), "hdeck2")
    d.put(b & ((np.mod(d.X - x0, k) < 0.03) | (np.mod(d.Y - y0, k) < 0.03)), "gold2")
    c = at["crew"]
    d.put(c, "corv_navy")
    u, v = np.mod(d.X * 1.25, 1) - 0.5, np.mod(d.Y * 1.25, 1) - 0.5
    d.put(c & (np.abs(u) + np.abs(v) < 0.1), "gold2")
    d.put(c & (np.abs(np.abs(u) + np.abs(v) - 0.5) < 0.03), "umbra_violet")
    rug(d, 7.2, 19.0, 13.8, 23.4, "red2", "gold2", 0.3, "ivory2")
    w = at["workdeck"]
    d.planks(w, ("wood_warm", "wood_warm2", "ochre2"), "bark", 10, "x", 245)
    q = np.hypot((d.X - 10.5) / 4.4, (d.Y - 29.6) / 2.4)
    d.put(w & (q < 1) & (n > 0.35 + q * 0.5), "ivory2")
    d.put(w & (q < 1.2) & (n > 0.97), "wood_warm")
    hold(d, at["cargo"], 34, 44, ((0, 35, 6, 9), (15, 35, 6, 9)), "hdeck2", "dark", "gold2", 247)
    ho = at["cargo"]
    x, y = 10.5, 39.4                                                         # a crown
    cr = (np.abs(d.X - x) < 1.6) & (d.Y < y + 0.9) & (d.Y > y - 0.9 + 1.1 * np.abs(np.mod((d.X - x + 1.6) / 0.8, 1) - 0.5) * 2 * 0.9)
    d.put(ho & cr, "gold2")
    d.put(ho & (np.abs(d.X - x) < 1.6) & (np.abs(d.Y - y - 0.6) < 0.09), "corv_navy")
    for t in range(5):
        d.put(ho & (np.hypot(d.X - x + 1.6 - t * 0.8, d.Y - y + 1.0) < 0.16), "gold2")
    bay(d, at, 44, 62, "gold2", 249)
    return d


CHESS = {
    "pawn": (34, [(0, 11), (3, 11), (5, 8), (8, 5), (20, 4), (22, 7), (24, 4)]),
    "rook": (46, [(0, 14), (4, 14), (6, 10), (9, 7), (30, 7), (32, 11), (44, 11)]),
    "bishop": (54, [(0, 13), (4, 13), (6, 9), (9, 6), (30, 4), (33, 8), (35, 5)]),
    "queen": (62, [(0, 15), (4, 15), (7, 10), (10, 7), (36, 5), (40, 9), (42, 6), (54, 10)]),
    "king": (70, [(0, 15), (4, 15), (7, 11), (10, 8), (36, 6), (40, 10), (42, 7), (54, 11)]),
}


def piece(m, kind, x, y, mat, trim, z0=0, k=1.0):
    H, prof = CHESS[kind]
    zs = [p[0] * k for p in prof]
    rs = [p[1] * k for p in prof]
    for z in range(int(zs[-1]) + 1):
        rod(m, x, y, float(np.interp(z, zs, rs)), z0 + z, z0 + z + 1, mat)
    rod(m, x, y, rs[1] + 0.3, z0 + zs[1] - 1, z0 + zs[1], trim)
    top = z0 + zs[-1]
    if kind == "pawn":
        m.ellipsoid((x, y, top + 5 * k), (7 * k, 7 * k, 7 * k), mat)
    elif kind == "rook":
        rod(m, x, y, 7 * k, top - 4 * k, top + 1, "empty")
        for a in range(6):
            t = np.radians(a * 60 + 30)
            m.box(x + 10 * k * np.cos(t) - 2 * k, y + 10 * k * np.sin(t) - 2 * k, top, x + 10 * k * np.cos(t) + 2 * k, y + 10 * k * np.sin(t) + 2 * k, top + 4 * k, mat)
    elif kind == "bishop":
        m.ellipsoid((x, y, top + 9 * k), (7 * k, 7 * k, 11 * k), mat)
        m.ellipsoid((x, y, top + 20 * k), (2 * k, 2 * k, 2 * k), trim)
        line3(m, (x + 1 * k, y - 7 * k, top + 8 * k), (x + 6 * k, y - 5 * k, top + 15 * k), trim, r=1.2 * k)
    elif kind == "queen":
        for a in range(8):
            t = np.radians(a * 45)
            m.ellipsoid((x + 9 * k * np.cos(t), y + 9 * k * np.sin(t), top + 1.6), (2.2 * k, 2.2 * k, 3 * k), trim)
        m.ellipsoid((x, y, top + 3 * k), (5 * k, 5 * k, 4 * k), mat)
        m.ellipsoid((x, y, top + 8 * k), (2 * k, 2 * k, 2 * k), trim)
    elif kind == "king":
        rod(m, x, y, 11.4 * k, top - 2, top, trim)
        m.ellipsoid((x, y, top + 2), (8 * k, 8 * k, 4 * k), mat)
        m.box(x - 1.5 * k, y - 1.5 * k, top + 4 * k, x + 1.5 * k, y + 1.5 * k, top + 15 * k, trim)
        m.box(x - 5 * k, y - 1.5 * k, top + 8 * k, x + 5 * k, y + 1.5 * k, top + 11 * k, trim)


def knight(m, x, y, mat, trim, z0=0, k=1.0, face=1):
    for z, r in ((0, 13), (1, 13), (2, 13), (3, 13), (4, 12), (5, 11), (6, 10), (7, 9), (8, 9), (9, 9), (10, 9)):
        rod(m, x, y, r * k, z0 + z * k, z0 + (z + 1) * k, mat)
    rod(m, x, y, 13.3 * k, z0 + 3 * k, z0 + 4 * k, trim)
    f = face
    line3(m, (x - 2 * f * k, y, z0 + 12 * k), (x - 5 * f * k, y, z0 + 32 * k), mat, r=7 * k)
    line3(m, (x - 5 * f * k, y, z0 + 32 * k), (x + 0 * f * k, y, z0 + 42 * k), mat, r=7 * k)
    line3(m, (x + 0 * f * k, y, z0 + 42 * k), (x + 13 * f * k, y, z0 + 33 * k), mat, r=5 * k)
    for s in (-3, 3):
        line3(m, (x - 3 * f * k, y + s * k, z0 + 46 * k), (x - 3 * f * k, y + s * k, z0 + 54 * k), mat, r=1.8 * k)
    line3(m, (x - 11 * f * k, y, z0 + 20 * k), (x - 8 * f * k, y, z0 + 48 * k), trim, r=2 * k)
    m.ellipsoid((x + 4 * f * k, y - 6 * k, z0 + 42 * k), (1.8 * k, 1.4 * k, 1.8 * k), trim)


SIDE = {"w": ("ivory", "gold2"), "b": ("red2", "gold2")}


def chessman(kind, side, bases=None):
    def make():
        m = model(40, 40, 86)
        if kind == "knight":
            knight(m, 0, 0, *SIDE[side])
        else:
            piece(m, kind, 0, 0, *SIDE[side])
        return m
    return make


def chesstable():
    """The small board, for people."""
    m = model(100, 60, 34)
    table(m, -22, -18, 22, 18, 15, "bark", "bark2", "gold2", 2)
    X, Y = K.xy(m)
    q = (np.abs(X) < 15) & (np.abs(Y) < 15)
    m.g[q, 15] = M["ivory2"]
    m.g[q & ((np.floor((X + 15) / 3.75) + np.floor((Y + 15) / 3.75)) % 2 == 1), 15] = M["umbra_black2"]
    for i, (x, y, s) in enumerate(((-11, -5, "ivory"), (-3, 1, "umbra_black"), (4, -9, "ivory"), (9, 5, "umbra_black"), (-7, 9, "umbra_black"), (1, -3, "ivory"))):
        rod(m, x, y, 1.6, 16, 20 + i % 3, s)
        m.ellipsoid((x, y, 21 + i % 3), (1.4, 1.4, 1.4), s)
    chair(m, -36, 0, "red2", 3)
    chair(m, 36, 0, "corv_navy", 1)
    return m


def trophies():
    m = model(200, 28, 72)
    shelves(m, -94, 94, -6, 11, (4, 24, 44), "bark", "corv_navy")
    m.box(-96, -8, 64, 96, 12, 67, "gold2")
    for i, z in enumerate((4, 24, 44)):
        for k in range(8):
            x = -82 + k * 23.4
            c = ("gold", "steel", "copper", "gold2")[(k * 3 + i) % 4]
            j = (k + i * 2) % 4
            if j == 0:
                rod(m, x, 1, 5, z, z + 3, "umbra_black2")
                rod(m, x, 1, 1.4, z + 3, z + 7, c)
                for t in range(7):
                    rod(m, x, 1, 2 + t * 0.7, z + 7 + t, z + 8 + t, c)
                for s in (-1, 1):
                    line3(m, (x + s * 5, 1, z + 13), (x + s * 7, 1, z + 9), c, r=0.9)
            elif j == 1:
                piece(m, ("queen", "king", "rook")[i], x, 1, *SIDE["w" if k % 2 else "b"], z0=z, k=0.21)
            elif j == 2:
                m.box(x - 7, 0, z, x + 7, 6, z + 13, "ivory")
                front(m, x - 5, x + 5, z + 2, z + 11, c, proud=0)
            else:
                books(m, x - 8, x + 8, -4, 7, z, 60 + k + i)
    return m


def turner_shop():
    """Every piece on that board came off this bench. Two came back."""
    m = model(230, 34, 62)
    bench(m, -112, -10, 112, 12, 17, "wood_warm", "gunmetal2", "corv_navy")
    m.box(-112, 13, 20, 112, 15, 60, "corv_navy")
    for z in (28, 44):
        m.box(-110, 6, z - 2, 6, 14, z, "gold2")
    for k, kind in enumerate(("pawn", "rook", "bishop", "queen", "king", "pawn", "rook", "queen")):
        piece(m, kind, -102 + k * 14, 9, *SIDE["w"], z0=28, k=0.2)
        piece(m, ("king", "pawn", "queen", "bishop")[k % 4], -102 + k * 14, 9, *SIDE["b"], z0=44, k=0.19)
    toolwall(m, 14, 112, 12, 24, 58, "bark", 251, ("gold2", "red2", "ivory2"))
    m.box(-88, -7, 17, -36, 5, 20, "atlas_green2")                                # a small lathe
    m.box(-88, -6, 20, -78, 4, 30, "atlas_green2")
    for t in range(28):
        rod(m, 0, 0, 0.1, 0, 0.1, "empty")
        r = 2 + 1.8 * abs(np.sin(t * 0.42))
        m.cylinder((-76 + t, -1, 26), r, 1.4, "x", "ivory")
    m.box(-47, -4, 20, -42, 2, 29, "atlas_green2")
    for k in range(6):
        line3(m, (-24 + k * 6, -5, 18), (-22 + k * 6, 5, 18), "wood_warm2", r=1)
        m.box(-22.8 + k * 6, 3, 17, -21 + k * 6, 8, 19, "steel")
    knight(m, 30, 0, "wood_warm", "wood_warm2", 17, 0.36)
    vice(m, 56, -3, 17, "corv_navy")
    trays(m, 76, -5, 17, ("ivory", "umbra_black", "gold2"), 8)
    return m


def carving():
    """The replacement white knight, one ear in."""
    m = model(130, 110, 112)
    m.box(-34, -30, 0, 34, 30, 7, "wood_warm2")
    knight(m, 0, 0, "ivory", "ivory2", 7, 1.65)
    gx, gy, gz = m._grid()
    m.fill((gx < -14) & (gz > 10) & (gz < 58) & (np.abs(gy) < 17) & (gx > -26), "ivory2")   # still block
    for z in range(16, 58, 9):
        m.fill((gx < -13) & (np.abs(gz - z) < 0.8) & (gx > -27), "wood_warm", only_solid=True)
    for x in (-54, 48):                                                       # the scaffold
        for y in (-40, 36):
            line3(m, (x, y, 0), (x, y, 62), "steel2", r=1.2)
        m.box(x - 5, -42, 40, x + 6, 40, 42, "wood_warm")
        for z in (14, 27):
            line3(m, (x, -40, z), (x, 36, z), "steel2", r=0.9)
    line3(m, (-54, 38, 62), (48, 38, 62), "steel2", r=1.1)
    m.box(-56, -24, 42, -48, -14, 49, "red2")
    line3(m, (50, -10, 44), (50, 6, 44), "wood_warm2", r=1.1)
    m.box(47, 4, 42, 53, 10, 47, "umbra_black2")
    return m


def blanks():
    m = model(90, 64, 40)
    for k, (x, y, h, c) in enumerate(((-28, 12, 30, "ivory2"), (0, 14, 34, "umbra_black2"), (28, 12, 28, "ivory2"), (-16, -12, 22, "umbra_black2"), (14, -12, 24, "ivory2"))):
        m.box(x - 11, y - 11, 0, x + 11, y + 11, h, c)
        rod(m, x, y, 8, h, h + 0.9, "wood_warm")
        rod(m, x, y, 1.4, h, h + 1.4, "umbra_black")
    return m


# ================================================================ the Worldbreaker


def worldbreaker_deck():
    """Five a side. The rock crew have not lost at home since the refit."""
    d, at, top = deck(SHAPES["worldbreaker"], "hdeck2")
    n = grain(d, 261)
    bridge(d, at, "opt_iron", "dark", "opt_yellow2")
    h = at["hab"]
    d.put(h, "ter_conc2")
    d.put(h & (d.u % 32 == 0), "ter_conc")
    p = d.area(3.4, 6.6, 17.6, 17.6, 0.15)
    band = np.floor(d.X - 3.4) % 2 == 0
    d.put(p, "leaf2")
    d.put(p & band, "atlas_green")
    d.put(p & (n > 0.9), "leaf3")
    d.put(p & (n < 0.05), "atlas_green2")
    d.put(p & (np.hypot((d.X - 4.6) / 0.8, (d.Y - 12.1) / 1.3) < n + 0.3), "ter_dirt2")
    d.put(p & (np.hypot((d.X - 16.4) / 0.8, (d.Y - 12.1) / 1.3) < n + 0.3), "ter_dirt2")
    L = (0.045, "ivory")
    frame(d, 3.8, 7.0, 17.2, 17.2, 0.09, L[1])
    d.put(p & (np.abs(d.X - 10.5) < L[0]) & (d.Y > 7) & (d.Y < 17.2), L[1])
    d.put(p & ring(d, 10.5, 12.1, 1.7, L[0]), L[1])
    d.put(p & (np.hypot(d.X - 10.5, d.Y - 12.1) < 0.13), L[1])
    for s in (-1, 1):
        gx = 10.5 + s * 6.7
        d.put(p & ring(d, gx, 12.1, 3.2, L[0]) & ((d.X - gx) * s < 0), L[1])
        d.put(p & (np.hypot(d.X - gx + s * 2.2, d.Y - 12.1) < 0.11), L[1])
        for y in (7.0, 17.2):
            d.put(p & ring(d, gx, y, 0.5, L[0]) & (d.X > 3.8) & (d.X < 17.2) & (d.Y > 7) & (d.Y < 17.2), L[1])
    c = at["crew"]
    d.put(c, "opt_iron2")
    d.planks(c, ("wood_warm2", "bark"), "bark2", 9, "x", 263)
    rug(d, 7.2, 20.2, 13.8, 24.4, "opt_yellow2", "umbra_black2", 0.2, "ivory2")
    for k in range(5):
        d.put(d.area(7.8 + k * 1.24, 20.5, 8.3 + k * 1.24, 24.1), "red2", 1)
    w = at["workdeck"]
    d.put(w, "ter_conc")
    d.plates(w, (3.5, 7, 10.5, 14, 17.5), (29, 32), "ter_conc2")
    frame(d, 6.6, 28.4, 14.4, 33.4, 0.12, "opt_yellow", 0.4)
    d.put(w & (n > 0.97), "soot")
    hold(d, at["cargo"], 35, 45, ((0, 36, 8, 9), (13, 36, 8, 9)), "hdeck2", "dark", "opt_yellow", 265)
    ho = at["cargo"]
    d.put(ho & (np.hypot(d.X - 10.5, d.Y - 40.6) < 1.5), "ivory2")
    d.put(ho & ring(d, 10.5, 40.6, 1.5, 0.05), "umbra_black2")
    for k in range(6):
        t = np.radians(k * 72 - 90)
        x, y = (10.5, 40.6) if k == 5 else (10.5 + 1.25 * np.cos(t), 40.6 + 1.25 * np.sin(t))
        q = np.hypot(d.X - x, d.Y - y) < (0.42 if k == 5 else 0.36)
        d.put(ho & q & (np.hypot(d.X - 10.5, d.Y - 40.6) < 1.5), "umbra_black2")
        if k < 5:
            d.put(ho & d.line(10.5, 40.6, x, y, 0.05), "umbra_black2")
    bay(d, at, 45, 62, "opt_yellow2", 267)
    return d


def goal(s):
    def make():
        m = model(44, 116, 58)
        a, b = (-14, 14) if s < 0 else (14, -14)
        for y in (-48, 48):
            line3(m, (b, y, 0), (b, y, 46), "ivory", r=1.7)
            line3(m, (a, y, 0), (a, y, 30), "ivory2", r=1)
            line3(m, (a, y, 30), (b, y, 46), "ivory2", r=1)
        line3(m, (b, -48, 46), (b, 48, 46), "ivory", r=1.7)
        line3(m, (a, -48, 30), (a, 48, 30), "ivory2", r=1)
        line3(m, (a, -48, 1), (a, 48, 1), "ivory2", r=1)
        for y in range(-42, 48, 6):
            line3(m, (a, y, 0), (a, y, 30), "ter_conc2", r=0.5)
            line3(m, (a, y, 30), (b, y, 46), "ter_conc2", r=0.5)
        for z in range(6, 30, 6):
            line3(m, (a, -48, z), (a, 48, z), "ter_conc2", r=0.5)
        return m
    return make


def terrace():
    """Bring your own tin."""
    m = model(262, 60, 40)
    for k in range(3):
        m.box(-124, -22 + k * 15, 0, 124, -7 + k * 15, 7 + k * 8, "ter_conc2")
        m.box(-124, -22 + k * 15, 6 + k * 8, 124, -20 + k * 15, 7.6 + k * 8, "opt_yellow2")
        for i in range(14):
            if (i * 5 + k * 3) % 7 == 0:
                continue
            x = -118 + i * 17.4
            c = ("opt_yellow2", "umbra_black2")[(i + k) % 2]
            m.box(x, -16 + k * 15, 7 + k * 8, x + 11, -9 + k * 15, 11 + k * 8, c)
            m.box(x, -9 + k * 15, 7 + k * 8, x + 11, -7 + k * 15, 18 + k * 8, c)
    m.box(-60, -15, 11, -46, -11, 13, "red2")
    rod(m, 30, -13, 2, 15, 20, "teal2")
    return m


def scoreboard():
    m = model(150, 16, 74)
    for x in (-50, 46):
        m.box(x, 0, 0, x + 4, 5, 34, "opt_iron2")
    m.box(-66, -2, 30, 66, 6, 70, "umbra_black")
    m.box(-68, -3, 68, 68, 6, 72, "opt_yellow2")
    front(m, -60, -36, 58, 64, "opt_yellow2")
    front(m, 36, 60, 58, 64, "red2")
    seg = {"3": "abcdg", "1": "bc"}

    def digit(x, c, mat):
        on = seg[c]
        for s, r in (("a", (0, 12, 53, 55)), ("g", (0, 12, 44, 46)), ("d", (0, 12, 35, 37)), ("b", (10, 12, 44, 55)), ("c", (10, 12, 35, 46))):
            if s in on:
                front(m, x + r[0], x + r[1], r[2], r[3], mat, proud=1)

    digit(-54, "3", "lamp_amber")
    digit(40, "1", "lamp_amber")
    front(m, -12, 12, 58, 63, "lamp_green")
    front(m, -2, 2, 48, 51, "lamp_amber")
    front(m, -2, 2, 38, 41, "lamp_amber")
    return m


def ballbag():
    m = model(58, 50, 30)
    for x, y, z in ((-12, 6, 7), (4, 10, 7), (14, -4, 7), (-2, -8, 7), (2, 2, 17), (-20, -10, 7)):
        m.ellipsoid((x, y, z), (7, 7, 7), "ivory")
        for a, b, c in ((0, 0, 6), (5, -2, 2), (-5, -2, 2), (0, -6, 1), (0, 5, 3)):
            m.ellipsoid((x + a, y + b, z + c), (2.2, 2.2, 2.2), "umbra_black")
    return m


def lockerbench():
    """The changing room. Someone's lucky sock is structural."""
    m = model(200, 34, 60)
    m.box(-94, 6, 0, 94, 12, 54, "opt_iron")
    m.box(-94, -8, 9, 94, 6, 12, "wood_warm")
    for x in (-90, -30, 30, 86):
        m.box(x, -7, 0, x + 4, 5, 9, "opt_iron2")
    for k in range(8):
        x = -82 + k * 23.4
        front(m, x - 1, x + 1, 47, 49, "brass", proud=2)
        a, b = (("opt_yellow2", "umbra_black2"), ("red2", "ivory"))[k == 7]
        front(m, x - 7, x + 7, 28, 45, a, proud=2)
        front(m, x - 10, x - 7, 37, 44, a, proud=2)
        front(m, x + 7, x + 10, 37, 44, a, proud=2)
        front(m, x - 1, x + 1, 31, 41, b, proud=3)
        for s in (-5, 1):
            m.box(x + s, -6, 0, x + s + 4, 2, 4, ("umbra_black2", "red2", "teal2")[k % 3])
    m.box(-94, 4, 53, 94, 13, 56, "opt_yellow2")
    return m


def robo_shop():
    m = model(230, 34, 60)
    bench(m, -112, -10, 112, 12, 17, "steel2", "opt_iron2", "opt_yellow2")
    m.box(-112, 13, 20, 112, 15, 57, "opt_iron")
    toolwall(m, -110, 0, 12, 24, 56, "umbra_black2", 271, ("opt_yellow2", "red2", "ivory2"))
    for k in range(3):                                                        # spare hands
        x = 18 + k * 20
        m.box(x - 5, 9, 32, x + 5, 13, 44, ("red2", "opt_yellow2", "ivory")[k])
        for f in range(4):
            front(m, x - 6 + f * 3.4, x - 4.4 + f * 3.4, 44, 50, ("red2", "opt_yellow2", "ivory")[k], proud=0)
        front(m, x + 6, x + 8, 34, 40, ("red2", "opt_yellow2", "ivory")[k], proud=0)
    m.box(80, 8, 26, 110, 14, 54, "ivory2")
    for a, b in (((84, 32), (104, 46)), ((84, 46), (94, 38))):
        line3(m, (a[0], 7.4, a[1]), (b[0], 7.4, b[1]), "red2", r=0.9)
    m.ellipsoid((-86, -1, 24), (7, 7, 7), "ivory")
    for a, b, c in ((0, 0, 6), (5, -3, 2), (-5, -3, 2), (0, -6, -1)):
        m.ellipsoid((-86 + a, -1 + b, 24 + c), (2.4, 2.4, 2.4), "umbra_black")
    rod(m, -86, -1, 5, 17, 19, "steel")
    vice(m, -50, -3, 17, "opt_yellow2")
    m.box(-28, -6, 17, 2, 4, 23, "gunmetal")
    front(m, -24, -10, 19, 22, "lamp_green")
    trays(m, 16, -5, 17, ("steel", "copper", "brass", "red2"), 8)
    line3(m, (64, -2, 18), (96, 1, 18), "steel", r=2)
    m.ellipsoid((64, -2, 19), (4, 4, 3), "opt_yellow2")
    return m


def keeper():
    """Eight tonnes of loader, now a goalkeeper. It saves everything,
    including once the referee."""
    m = model(210, 100, 76)
    for s in (-1, 1):
        m.box(s * 16 - 9, -14, 0, s * 16 + 9, 18, 7, "umbra_black2")
        m.box(s * 16 - 5, -4, 6, s * 16 + 5, 8, 24, "opt_iron")
        m.ellipsoid((s * 16, 1, 17), (8, 8, 5), "opt_yellow2")
    m.box(-20, -8, 22, 20, 14, 30, "opt_iron2")
    m.box(-26, -12, 30, 26, 18, 54, "opt_yellow")
    m.box(-22, -13, 34, 22, -11, 50, "red2")
    front(m, -2, 2, 37, 48, "ivory", proud=1)
    m.box(-10, -8, 54, 10, 10, 66, "opt_iron")
    front(m, -7, 7, 58, 61, "teal_glow_dim", proud=1)
    for s in (-1, 1):
        m.ellipsoid((s * 32, 2, 48), (9, 9, 9), "opt_iron")
        line3(m, (s * 36, 0, 48), (s * 62, -6, 40), "opt_yellow2", r=5)
        line3(m, (s * 62, -6, 40), (s * 82, -16, 48), "opt_iron2", r=4)
        m.box(s * 88 - 11, -26, 40, s * 88 + 11, -10, 58, "red2" if s < 0 else "gunmetal")
        for f in range(4):
            m.box(s * 88 - 11 + f * 6, -24, 58, s * 88 - 7 + f * 6, -13, 68, "red2" if s < 0 else "gunmetal")
    line3(m, (20, 16, 44), (60, 34, 4), "red", r=1)                               # wires out of the back
    line3(m, (12, 16, 40), (62, 38, 4), "teal", r=1)
    m.box(56, 28, 0, 84, 46, 22, "opt_iron2")
    front(m, 60, 80, 8, 19, "lamp_green", proud=1)
    m.box(-88, 24, 0, -62, 42, 10, "red2")
    return m


def roller():
    m = model(110, 60, 50)
    m.cylinder((-20, 0, 14), 14, 40, "y", "steel2")
    m.cylinder((-20, 0, 14), 4, 44, "y", "opt_yellow2")
    for y in (-22, 22):
        line3(m, (-20, y, 14), (20, y * 0.6, 20), "opt_yellow2", r=2)
    m.box(12, -14, 10, 44, 14, 26, "atlas_green")
    m.box(10, -12, 24, 28, 12, 28, "umbra_black2")
    line3(m, (40, 0, 26), (46, 0, 40), "steel", r=1.4)
    for x in (16, 40):
        for y in (-16, 16):
            m.cylinder((x, y, 8), 8, 5, "y", "umbra_black")
    return m


# ================================================================ the Derrick


def derrick_deck():
    """Boards, sawdust, and one bullet hole that is really a dropped drill
    bit, whatever they tell you."""
    d, at, top = deck(SHAPES["derrick"], "hdeck2")
    n = grain(d, 281)
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hab"]
    d.planks(h, ("wood_warm2", "wood_warm", "bark"), "bark2", 10, "x", 283)
    d.put(h & (n > 0.93) & (np.hypot((d.X - 10.5) / 9, (d.Y - 9) / 3) < 1), "ochre2")
    for x, y, r in ((13.6, 9.8, 1.7), (18.2, 10.3, 1.5)):
        q = np.hypot(d.X - x, d.Y - y)
        d.put(h & (q < r), "ochre2")
        d.put(h & (q < r) & (np.mod(q, 0.4) < 0.08), "bark")
    d.put(d.area(9.6, 11.6, 11.4, 12.9), "rust2")
    frame(d, 9.6, 11.6, 11.4, 12.9, 0.07, "ochre")
    c = at["crew"]
    d.planks(c, ("bark", "wood_warm2"), "bark2", 8, "y", 285)
    # a hide, more or less a cow's
    u, v = (d.X - 10.5) / 2.6, (d.Y - 16.2) / 1.45
    hide = np.hypot(u, v) + 0.16 * np.cos(np.arctan2(v, u) * 4 + np.pi) + 0.05 * np.sin(np.arctan2(v, u) * 9) < 0.95
    d.put(c & hide, "ivory2")
    d.put(c & hide & (np.sin(d.X * 2.3 + 1) * np.cos(d.Y * 2.9) + 0.4 * np.sin(d.X * 5.1 + d.Y * 3) > 0.35), "bark")
    w = at["workdeck"]
    d.put(w, "ter_dirt2")
    d.put(w & (n > 0.6), "ter_dirt")
    for y in (21.9, 24.6):                                                     # wheel ruts
        d.put(w & (np.abs(d.Y - y - 0.1 * np.sin(d.X * 0.8)) < 0.12), "bark2")
    d.put(w & (n > 0.955), "ochre")
    hold(d, at["cargo"], 27, 44, ((0, 28, 6, 14), (15, 28, 6, 14)), "hdeck2", "dark", "opt_yellow", 287)
    ho = at["cargo"]
    q = np.hypot((d.X - 10.5) / 1.25, (d.Y - 36) / 1.5)                          # a horseshoe, open end up
    d.put(ho & (np.abs(q - 1) < 0.17) & ((d.Y > 35.2) | (np.abs(d.X - 10.5) > 0.86)) & (d.Y > 34.7), "ochre")
    for k in range(6):
        t = np.radians(-10 + k * 40)
        d.put(ho & (np.hypot(d.X - 10.5 - 1.25 * np.cos(t), d.Y - 36 - 1.5 * np.sin(t)) < 0.08), "umbra_black2")
    return d


def longbar():
    """Ore dust taken at the assay price. Hats checked, drills too."""
    m = model(262, 70, 60)
    m.box(-120, 20, 0, 120, 30, 57, "bark")                                      # the back bar
    m.box(-122, 18, 56, 122, 31, 59, "gold2")
    front(m, -30, 30, 26, 52, "gold2", proud=1)
    front(m, -27, 27, 28, 50, "ivory2", proud=2)
    for i in range(20):
        front(m, -20 + i * 2, -19 + i * 2, 30 + i, 31 + i, "ivory", proud=2)
    for z in (28, 42):
        for s in (-1, 1):
            m.box(min(s * 34, s * 118), 13, z - 2, max(s * 34, s * 118), 20, z, "wood_warm2")
            jars(m, min(s * 36, s * 116), max(s * 36, s * 116), 16, z, int(z + 5 * s), 2, ("ochre", "red2", "teal2", "atlas_green2", "ivory", "rust2"))
    m.box(-120, -14, 0, 120, 0, 18, "wood_warm2")
    m.box(-124, -18, 18, 124, 3, 21, "rust2")
    for k in range(9):
        front(m, -116 + k * 26, -94 + k * 26, 4, 15, "bark", proud=1)
    line3(m, (-120, -18, 4), (120, -18, 4), "brass", r=1)
    for x, c in ((-90, "ochre"), (-58, "ochre"), (4, "teal2"), (38, "ochre"), (84, "red2")):
        rod(m, x, -8, 2.6, 21, 27, c)
        rod(m, x, -8, 2.6, 27, 28, "ivory")
    m.box(56, -12, 21, 70, -2, 23, "brass")                                      # the gold scale
    rod(m, 63, -7, 0.9, 23, 34, "brass")
    line3(m, (56, -7, 33), (70, -7, 33), "brass", r=0.8)
    for x in (56, 70):
        rod(m, x, -7, 3, 27, 28, "brass")
    for k in range(6):
        stool(m, -100 + k * 40, -28, "red2", 13, 7)
    return m


def piano():
    """Honky-tonk by neglect. Middle C is a doorbell."""
    m = model(92, 60, 58)
    m.box(-38, 4, 0, 38, 24, 46, "bark")
    m.box(-40, 2, 45, 40, 26, 48, "wood_warm2")
    m.box(-38, -8, 18, 38, 6, 23, "bark")
    gx, gy, gz = m._grid()
    k = (np.abs(gx) < 35) & (gy > -7) & (gy < 3) & (gz > 22) & (gz < 24)
    m.fill(k, "ivory")
    m.fill(k & (np.mod(gx, 5) < 1.6) & (gy > -3), "umbra_black")
    front(m, -30, -6, 28, 42, "wood_warm2", proud=1)
    front(m, 6, 30, 28, 42, "wood_warm2", proud=1)
    m.box(-10, 0, 26, 10, 4, 38, "ivory")
    for x in (-26, 24):
        rod(m, x, 0, 1, 26, 34, "ivory")
        rod(m, x, 0, 0.8, 34, 36, "fire_yellow")
    for x in (-34, 31):
        m.box(x, -7, 0, x + 4, -3, 18, "bark2")
    rod(m, 18, 14, 3, 48, 55, "ochre")
    rod(m, 0, -20, 8, 0, 12, "bark2")
    rod(m, 0, -20, 8.6, 11, 14, "red2")
    return m


def poker():
    m = model(112, 104, 30)
    rod(m, 0, 0, 27, 12, 15, "bark")
    rod(m, 0, 0, 24, 14, 15.6, "atlas_green2")
    rod(m, 0, 0, 4, 0, 12, "bark2")
    rod(m, 0, 0, 12, 0, 2, "bark2")
    for k in range(5):
        t = np.radians(k * 72 + 18)
        c, s = np.cos(t), np.sin(t)
        for j in range(3):
            m.box(16 * c + j * 2.4 - 4, 16 * s - 2, 15, 16 * c + j * 2.4 - 1.8, 16 * s + 2, 16 + j * 0.4, "ivory")
        rod(m, 12 * np.cos(t + 0.6), 12 * np.sin(t + 0.6), 1.6, 15, 17 + k % 3, ("red", "gold", "corv_navy")[k % 3])
        t2 = np.radians(k * 72 - 18)
        x, y = 41 * np.cos(t2), 38 * np.sin(t2)
        rod(m, x, y, 7.4, 0, 10, "bark2")
        rod(m, x, y, 7.8, 9, 12, ("red2", "ochre2")[k % 2])
    for x, y in ((0, 2), (3, -2), (-3, -1)):
        m.ellipsoid((x, y, 16.4), (2.4, 2.4, 1.6), "gold")
    return m


def tub():
    """Bath, one credit. Clean water, two."""
    m = model(90, 60, 46)
    gx, gy, gz = m._grid()
    q = np.hypot(gx / 1.5, gy)
    m.fill((q < 19) & (gz < 24), "wood_warm2")
    m.fill((q < 19) & (q > 17.4) & (np.mod(np.degrees(np.arctan2(gy, gx / 1.5)), 14) < 2) & (gz < 24), "bark")
    for z in (5, 19):
        m.fill((q < 19.8) & (q > 17) & (np.abs(gz - z) < 1.2), "gunmetal")
    m.fill((q < 16.5) & (gz > 18), "empty")
    m.fill((q < 16.5) & (gz > 17) & (gz < 19), "liq_lit")
    rnd = np.random.RandomState(5)
    for _ in range(26):
        t, r = rnd.uniform(0, 6.28), 14 * np.sqrt(rnd.rand())
        m.ellipsoid((r * 1.5 * np.cos(t), r * np.sin(t), 20), (3, 2.6, 2.4), "ivory")
    m.ellipsoid((-12, 2, 25), (3, 3, 2.4), "gold")
    m.ellipsoid((-9, 2, 28), (2, 2, 2), "gold")
    line3(m, (30, -10, 0), (30, -10, 40), "wood_warm", r=1.2)
    line3(m, (30, 12, 0), (30, 12, 40), "wood_warm", r=1.2)
    m.box(29, -12, 26, 32, 14, 40, "red2")
    return m


def wagon_shop():
    m = model(230, 34, 60)
    bench(m, -112, -10, 112, 12, 17, "wood_warm2", "opt_iron2", "opt_yellow2")
    m.box(-112, 13, 20, 112, 15, 57, "bark2")
    gx, gy, gz = m._grid()
    for k in range(3):                                                        # wheels hung up
        x = -92 + k * 34
        r = np.hypot(gx - x, gz - 40)
        a = np.degrees(np.arctan2(gz - 40, gx - x))
        f = (gy > 8) & (gy < 12)
        m.fill(f & (np.abs(r - 13) < 1.8), ("wood_warm", "red2", "ochre")[k])
        m.fill(f & (r < 12) & (np.abs(np.mod(a + 22.5, 45) - 22.5) < 60.0 / np.maximum(r, 3)), "wood_warm")
        m.fill(f & (r < 3), "gunmetal")
    toolwall(m, 6, 112, 12, 24, 56, "bark", 291, ("opt_yellow2", "red2", "ochre"))
    for k in range(5):
        line3(m, (-88 + k * 4, -6, 18), (-84 + k * 4, 5, 18), "wood_warm", r=1.1)
    m.box(-56, -7, 17, -20, 5, 20, "bark")                                       # a saddle in for stitching
    m.ellipsoid((-38, -1, 24), (13, 6, 6), "rust2")
    m.ellipsoid((-49, -1, 29), (4, 5, 4), "rust2")
    line3(m, (-30, -6, 22), (-28, -8, 12), "bark2", r=1.2)
    vice(m, 24, -3, 17, "opt_yellow2")
    trays(m, 44, -5, 17, ("brass", "copper", "steel", "brass"), 8)
    rod(m, 96, -1, 5, 17, 25, "copper")
    return m


def wagon():
    """The stage from the first dig. She will roll again; there is nowhere
    to roll to."""
    m = model(220, 100, 72)
    gx, gy, gz = m._grid()

    def wheel(x, y, R):
        r = np.hypot(gx - x, gz - R)
        a = np.degrees(np.arctan2(gz - R, gx - x))
        f = np.abs(gy - y) < 2
        m.fill(f & (np.abs(r - R + 1.6) < 1.7), "ochre")
        m.fill(f & (r < R - 2) & (np.abs(np.mod(a, 36) - 18) < 80.0 / np.maximum(r, 4)), "ochre2")
        m.fill((np.abs(gy - y) < 3.4) & (r < 3.4), "gunmetal")

    wheel(-44, -30, 19)
    wheel(44, -30, 15)
    wheel(-44, 28, 19)
    m.box(-58, -20, 14, 54, 20, 18, "bark")
    m.box(-40, -19, 18, 36, 19, 52, "red2")
    m.box(-44, -22, 50, 40, 22, 54, "bark")
    m.box(-40, -20, 18, 36, -18, 24, "ochre2")
    front(m, -10, 8, 20, 49, "rust2", proud=1)
    front(m, 4, 6, 33, 36, "brass", proud=2)
    for a, b in ((-34, -16), (14, 32), (-7, 5)):
        front(m, a, b, 36, 47, "umbra_black", proud=2)
        front(m, a, b, 46, 47, "ivory2", proud=3)
    for k, (c, h) in enumerate((("wood_warm2", 9), ("teal2", 7), ("bark2", 10))):    # baggage
        m.box(-36 + k * 24, -12, 54, -16 + k * 24, 12, 54 + h, c)
        front(m, -28 + k * 24, -25 + k * 24, 54, 54 + h, "ochre2", proud=1)
    m.box(38, -16, 26, 58, 16, 30, "bark")
    m.box(54, -16, 14, 60, 16, 26, "bark")
    line3(m, (58, 0, 14), (98, 0, 8), "wood_warm2", r=2)
    m.box(40, 24, 0, 48, 32, 15, "wood_warm")                                    # one wheel off, on blocks
    q = np.hypot((gx - 78), (gy - 26))
    m.fill((np.abs(q - 13) < 1.8) & (gz < 4), "ochre")
    m.fill((q < 12) & (gz < 4) & (np.abs(np.mod(np.degrees(np.arctan2(gy - 26, gx - 78)), 36) - 18) < 80.0 / np.maximum(q, 4)), "ochre2")
    return m


def horse():
    """A mechanical horse, coin operated, coin long gone."""
    m = model(112, 60, 66)
    m.box(-30, -18, 0, 30, 20, 8, "opt_yellow2")
    front(m, -10, 10, 2, 6, "umbra_black")
    rod(m, 0, 0, 4, 8, 22, "steel")
    m.ellipsoid((-2, 0, 32), (22, 9, 10), "wood_warm2")
    line3(m, (16, 0, 36), (28, 0, 52), "wood_warm2", r=6)
    line3(m, (28, 0, 53), (42, 0, 47), "wood_warm2", r=4.6)
    for s in (-3, 3):
        line3(m, (26, s, 57), (26, s, 63), "wood_warm2", r=1.6)
    line3(m, (12, 0, 44), (23, 0, 59), "umbra_black", r=2.2)
    line3(m, (-24, 0, 36), (-36, 0, 22), "umbra_black", r=2.6)
    for x, d_ in ((-14, -8), (12, 10)):
        for s in (-1, 1):
            line3(m, (x, s * 6, 26), (x + d_, s * 7, 13), "wood_warm2", r=2.8)
            line3(m, (x + d_, s * 7, 13), (x + d_ * 2, s * 7, 14), "bark2", r=2.4)
    m.box(-12, -9, 40, 8, 9, 43, "red2")
    m.ellipsoid((-10, 0, 44), (4, 8, 4), "red2")
    line3(m, (38, -4, 46), (8, -6, 44), "ochre", r=0.7)
    return m


# ================================================================ the Clydesdale


def clydesdale_deck():
    """Between the tanks. The tanks are cargo; the fish are not on the
    manifest."""
    d, at, top = deck(SHAPES["clydesdale"], "hdeck2")
    n = grain(d, 301)
    bridge(d, at, "floor3", "dark", "atlas_cream")

    def sea(q, seed):
        d.put(q, "liq_lit")
        d.put(q & (np.abs(np.sin(d.X * 2.2 + 1.3 * np.sin(d.Y * 1.7 + seed)) + 0.5 * np.sin(d.Y * 3.1)) < 0.05), "teal")

    def fish(q, x, y, L, t, a, b):
        u = (d.X - x) * np.cos(t) + (d.Y - y) * np.sin(t)
        v = -(d.X - x) * np.sin(t) + (d.Y - y) * np.cos(t)
        body = (u / L) ** 2 + (v / (L * 0.42)) ** 2 < 1
        tail = (u < -L * 0.8) & (u > -L * 1.45) & (np.abs(v) < (-u - L * 0.7) * 0.75)
        d.put(q & (body | tail), a)
        d.put(q & body & (np.mod(u / L + 9, 0.6) < 0.2), b)
        d.put(q & (np.hypot(u - L * 0.6, v + L * 0.1) < 0.05), "umbra_black")

    k = 0
    for name in ("hall", "hall2", "hall3", "hall4", "hall5"):                     # glass floors over the pipes
        q = at[name]
        d.put(q, "hdeck")
        rows = np.where(q.any(1))[0]
        y0, y1 = d.Y[rows[0], 0], d.Y[rows[-1], 0]
        for y in np.arange(np.floor(y0), np.ceil(y1), 1.0):
            pane = d.area(8.3, y + 0.12, 12.7, y + 0.95) & q
            sea(pane, k)
            k += 1
        for j in range(max(1, int(y1 - y0))):
            y = y0 + 0.6 + j
            fish(q & ~(np.mod(d.Y, 1) < 0.12), 9.2 + (j * 1.37) % 2.6, y, 0.34 + 0.1 * (j % 2), (0.3, 2.8, -0.4)[j % 3], ("fire_orange", "gold", "neon_pink")[j % 3], "ivory")
    h = at["hab"]
    d.put(h, "corv_navy")
    d.put(h & (np.abs(d.Y - 10.4 - 0.35 * np.sin(d.X * 1.3)) < 0.05), "teal2")
    d.put(h & (np.abs(d.Y - 8.6 - 0.35 * np.sin(d.X * 1.3 + 1)) < 0.05), "teal2")
    d.put(h & (np.abs(d.Y - 12.4 - 0.35 * np.sin(d.X * 1.3 + 2)) < 0.05), "teal2")
    d.put(h & (np.hypot(d.X - 10.5, d.Y - 10.4) < 2.1), "ivory2")
    d.put(h & (np.hypot(d.X - 10.5, d.Y - 10.4) < 1.95), "ter_sand")
    c = at["crew"]
    d.planks(c, ("wood_warm2", "fabric_oat2", "wood_warm"), "bark", 8, "y", 303)
    rug(d, 7.4, 21.0, 13.6, 24.4, "teal2", "ivory2", 0.8, None)
    t = np.arctan2(d.Y - 22.7, (d.X - 10.5) / 1.6)
    r = np.hypot((d.X - 10.5) / 1.6, d.Y - 22.7)
    d.put(c & (r < 0.7 + 0.5 * np.cos(t * 5 + 1.57)), "fire_orange", 1)             # a starfish
    w = at["workdeck"]
    d.put(w, "ter_conc2")
    d.plates(w, (3.5, 7, 14, 17.5), (33.5,), "ter_conc")
    well = d.area(6.9, 31.4, 14.1, 36.2, 1.0)                                     # the wet dock
    d.put(d.area(6.6, 31.1, 14.4, 36.5, 1.2), "ochre")
    d.put(d.area(6.75, 31.25, 14.25, 36.35, 1.1), "umbra_black2")
    sea(well, 9)
    d.put(blob(d, 5.6, 35, 0.8, 0.3) | blob(d, 15.6, 33.4, 0.6, 0.3), "liq_puddle")
    hold(d, at["cargo"], 42, 50, ((0, 43, 9, 7), (12, 43, 9, 7)), "hdeck2", "dark", "atlas_cream", 305)
    d.put(at["cargo"] & (n > 0.99), "atlas_cream2")
    bay(d, at, 52, 64, "atlas_cream2", 307)
    return d


def little_fish(m, x, y, z, c, s=1.0, face=1):
    m.ellipsoid((x, y, z), (4.4 * s, 1.4 * s, 2.6 * s), c)
    m.ellipsoid((x - face * 5 * s, y, z), (1.6 * s, 1, 2.8 * s), c)
    m.ellipsoid((x + face * 2.6 * s, y - 1.2 * s, z + 0.6 * s), (0.7, 0.7, 0.7), "umbra_black")
    m.ellipsoid((x + face * 0.4 * s, y - 1.0 * s, z), (0.7 * s, 0.9 * s, 2.4 * s), "ivory")


def corals(m, x, y, z, seed, h=14, n=6):
    rnd = np.random.RandomState(seed)
    mats = ("neon_pink", "fire_orange", "umbra_violet", "gold", "red", "leaf3")
    for i in range(n):
        a, b = x + rnd.uniform(-12, 12), y + rnd.uniform(-5, 5)
        c = mats[rnd.randint(6)]
        k = rnd.randint(3)
        if k == 0:
            m.ellipsoid((a, b, z + 3), (5, 4, 4), c)
        elif k == 1:
            for _ in range(4):
                line3(m, (a, b, z), (a + rnd.uniform(-6, 6), b + rnd.uniform(-2, 2), z + rnd.uniform(h * 0.5, h)), c, r=1.1)
        else:
            for q in range(3):
                line3(m, (a + q * 2, b, z), (a + q * 3 - 2 + rnd.uniform(-2, 2), b, z + rnd.uniform(h * 0.8, h * 1.5)), "leaf3", r=0.8)


def walltank(seed, mats):
    """A tank in the wall. The light goes out at ten; they complain."""
    def make():
        m = model(196, 34, 66)
        m.box(-94, -6, 0, 94, 14, 14, "umbra_black2")
        m.box(-94, -6, 52, 94, 14, 60, "umbra_black2")
        m.box(-96, -8, 58, 96, 15, 61, "copper")
        m.box(-94, 10, 14, 94, 14, 52, "liq_lit")
        m.box(-94, -4, 14, 94, 10, 17, "ter_sand")
        for x in (-94, -32, 30, 91):
            m.box(x, -6, 14, x + 3, 12, 52, "copper")
        for k in range(5):
            corals(m, -76 + k * 38, 5, 16, seed * 10 + k, 15, 5)
        rnd = np.random.RandomState(seed)
        for k in range(11):
            little_fish(m, -84 + k * 16.4, 2 + rnd.uniform(-2, 3), rnd.uniform(28, 47), mats[k % len(mats)], rnd.uniform(0.8, 1.5), 1 if (k * 7) % 3 else -1)
        front(m, -20, 20, 54, 57, "teal_glow_dim")
        for x in (-60, 60):
            front(m, x - 9, x + 9, 5, 10, "brass", proud=1)
        return m
    return make


def reef():
    """The open tank, middle of the room. Gerald is the big one. Do not feed
    Gerald; Gerald has an arrangement."""
    m = model(150, 146, 46)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    m.fill((r < 60) & (gz < 20), "copper")
    m.fill((r < 60) & (gz < 17) & (gz > 3), "corv_navy")
    m.fill((r < 60) & (r > 57) & (gz < 15) & (gz > 5) & (np.mod(np.degrees(np.arctan2(gy, gx)), 20) < 10), "teal2")
    m.fill((r < 55) & (gz > 12), "empty")
    m.fill((r < 55) & (gz > 11) & (gz < 13), "liq_lit")
    for k in range(7):
        t = k * 0.9
        corals(m, 38 * np.cos(t), 38 * np.sin(t), 12, 90 + k, 9, 4)
    for x, y, s in ((0, 4, 13), (12, -8, 9), (-13, -4, 9)):
        m.ellipsoid((x, y, 14), (s, s * 0.8, s * 0.9), "rock3")
    corals(m, 0, 2, 24, 131, 14, 7)
    for k in range(8):
        t = np.radians(k * 45 + 10)
        x, y = 27 * np.cos(t), 25 * np.sin(t)
        c = ("fire_orange", "gold", "neon_pink", "ivory")[k % 4]
        line3(m, (x - 3 * np.sin(t), y + 3 * np.cos(t), 14), (x + 3 * np.sin(t), y - 3 * np.cos(t), 14), c, r=1.8)
    line3(m, (-24, -34, 14), (4, -42, 14), "umbra_violet", r=4)                    # Gerald
    line3(m, (4, -42, 14), (24, -36, 14), "umbra_violet", r=2.4)
    m.ellipsoid((-26, -32, 15), (6, 5.4, 4), "umbra_violet")
    m.ellipsoid((-29, -35, 18), (1.2, 1.2, 1.2), "gold")
    return m


def jelly():
    m = model(56, 56, 88)
    rod(m, 0, 0, 20, 0, 10, "umbra_black2")
    rod(m, 0, 0, 21, 8, 10, "copper")
    rod(m, 0, 0, 20, 74, 82, "umbra_black2")
    rod(m, 0, 0, 21, 74, 76, "copper")
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    m.fill((r < 18) & (r > 15) & (gy > 4) & (gz > 9) & (gz < 74), "liq_violet")
    for k in range(4):
        t = np.radians(45 + k * 90)
        line3(m, (19 * np.cos(t), 19 * np.sin(t), 9), (19 * np.cos(t), 19 * np.sin(t), 75), "copper", r=1)
    for x, y, z, s, c in ((-5, -4, 58, 7, "neon_pink"), (6, -2, 40, 6, "teal_glow_dim"), (-4, -5, 26, 5, "ivory")):
        m.ellipsoid((x, y, z), (s, s, s * 0.7), c)
        for q in range(5):
            line3(m, (x - s * 0.7 + q * s * 0.35, y, z - 1), (x - s * 0.7 + q * s * 0.35 + (1.4 if q % 2 else -1.4), y - 1, z - s * 2), c, r=0.6)
    return m


def shellbench():
    """You may touch these. They have been told."""
    m = model(130, 60, 34)
    m.box(-50, -16, 0, 50, 18, 13, "copper")
    m.box(-48, -14, 10, 48, 16, 14, "empty")
    m.box(-48, -14, 9, 48, 16, 11, "liq_lit")
    m.box(-48, 4, 10, 48, 16, 12, "ter_sand")
    gx, gy, gz = m._grid()
    for x, y, c in ((-34, 6, "fire_orange"), (4, -4, "red"), (32, 8, "umbra_violet")):
        r = np.hypot(gx - x, gy - y)
        a = np.arctan2(gy - y, gx - x)
        m.fill((r < 5 + 5 * np.cos(a * 5)) & (gz > 11) & (gz < 14), c)
    for x, y in ((-14, 2), (18, 3), (42, -6)):
        m.ellipsoid((x, y, 13), (4, 3, 3), "umbra_black")
        for t in range(8):
            line3(m, (x, y, 13), (x + 6 * np.cos(t * 0.8), y + 5 * np.sin(t * 0.8), 17), "umbra_black", r=0.5)
    m.box(-44, 18, 14, -16, 20, 28, "ivory")
    front(m, -40, -20, 18, 25, "teal2", proud=0)
    return m


def fishtable():
    """Supper is vegetarian. It seemed right."""
    m = model(170, 92, 28)
    table(m, -64, -14, 64, 14, 15, "wood_warm", "copper", "teal2", 5)
    for k, x in enumerate((-46, -16, 16, 46)):
        plate(m, x, (-5, 5)[k % 2], 15, ("leaf3", "ochre", "rusty", "leaf2")[k], "ivory")
        for y in (-30, 30):
            stool(m, x, y, ("teal2", "fire_orange")[(k + (y > 0)) % 2], 11, 8)
    rod(m, 0, 0, 6, 15, 22, "teal")
    rod(m, 0, 0, 5, 21, 23, "liq_lit")
    m.ellipsoid((1, 0, 23), (2, 1.2, 1), "fire_orange")
    mug(m, 30, 6, 15, "ivory2")
    return m


def dive_shop():
    """Helmets, hoses, patches. The brass one is for show and for Gerald."""
    m = model(230, 34, 62)
    bench(m, -112, -10, 112, 12, 17, "wood_warm", "gunmetal2", "teal2")
    m.box(-112, 13, 20, 112, 15, 59, "teal2")
    for z in (30, 45):
        m.box(-110, 5, z - 2, -4, 14, z, "bark")
    gx, gy, gz = m._grid()
    for k in range(5):
        x = -98 + k * 21
        c = ("brass", "copper", "ivory", "brass", "red2")[k]
        m.ellipsoid((x, 8, 38), (7, 6, 7), c)
        m.fill((np.hypot(gx - x, gz - 38) < 4) & (gy < 4) & (gy > 1), "umbra_black")
        m.fill((np.abs(np.hypot(gx - x, gz - 38) - 4.4) < 1) & (gy < 4) & (gy > 0.6), "gold2")
        rod(m, x, 8, 6, 30, 33, c)
    for k in range(6):
        m.cylinder((-98 + k * 17, 9, 50), 4, 8, "x", ("red2", "ochre", "teal", "ivory", "ochre", "red2")[k])
    toolwall(m, 4, 112, 12, 24, 58, "bark", 311, ("ochre", "red2", "teal"))
    m.ellipsoid((-70, -1, 25), (9, 8, 8), "brass")
    m.fill((np.hypot(gx + 70, gz - 25) < 4.6) & (gy < -6), "umbra_black", only_solid=True)
    line3(m, (-54, -3, 18), (-24, 2, 18), "umbra_black", r=1.6)
    line3(m, (-24, 2, 18), (-20, -5, 18), "umbra_black", r=1.6)
    vice(m, 20, -3, 17, "teal2")
    trays(m, 40, -5, 17, ("brass", "copper", "red2", "steel"), 8)
    rod(m, 92, -1, 5, 17, 26, "ochre")
    return m


def sub():
    """The little yellow one was taken. This is the little orange one."""
    m = model(216, 112, 74)
    m.ellipsoid((0, 0, 30), (78, 27, 24), "fire_orange")
    gx, gy, gz = m._grid()
    m.fill((np.abs(gz - 30) < 2.2), "ivory", only_solid=True)
    m.fill((gx < -58) & (gz > 6), "gunmetal", only_solid=True)
    rod(m, 6, 0, 15, 50, 62, "fire_orange")
    rod(m, 6, 0, 16, 60, 63, "ivory")
    rod(m, 6, 0, 11, 62, 65, "steel")
    line3(m, (-12, 0, 52), (-12, 0, 70), "steel", r=1.2)
    line3(m, (-12, 0, 70), (-4, 0, 70), "steel", r=1.2)
    for x in (-34, 0, 34):
        q = np.hypot(gx - x, gz - 33)
        m.fill((q < 9) & (gy < 0), "brass", only_solid=True)
        m.fill((q < 6.4) & (gy < 0), "teal_glow_dim", only_solid=True)
    r = np.hypot(gy, gz - 30)
    a = np.degrees(np.arctan2(gz - 30, gy))
    m.fill((np.abs(gx + 84) < 2) & (r < 19) & (np.mod(a, 90) < 34), "brass")
    m.cylinder((-80, 0, 30), 4, 10, "x", "brass")
    for s in (-1, 1):
        m.box(-72, min(s * 20, s * 40), 28, -54, max(s * 20, s * 40), 31, "ivory")
        line3(m, (60, s * 12, 16), (88, s * 16, 14), "gunmetal", r=2.4)
        line3(m, (88, s * 16, 14), (96, s * 8, 14), "steel", r=1.8)
    m.ellipsoid((76, 0, 36), (5, 8, 6), "lamp_amber")
    for x in (-44, 40):                                                       # the cradle
        m.box(x - 5, -40, 0, x + 5, 40, 6, "gunmetal2")
        for s in (-1, 1):
            line3(m, (x, s * 38, 4), (x, s * 21, 18), "ochre", r=2.6)
    return m


def pump():
    m = model(96, 52, 64)
    m.box(-40, -16, 0, 40, 18, 5, "gunmetal2")
    for x, c in ((-22, "teal2"), (6, "copper")):
        rod(m, x, 4, 12, 5, 42, c)
        m.ellipsoid((x, 4, 42), (12, 12, 8), c)
        rod(m, x, 4, 12.6, 16, 18, "brass")
        rod(m, x, 4, 2, 48, 56, "brass")
    line3(m, (-22, 4, 56), (6, 4, 56), "brass", r=2)
    line3(m, (6, 4, 56), (32, 4, 56), "brass", r=2)
    line3(m, (32, 4, 56), (32, 4, 6), "brass", r=2)
    gx, gy, gz = m._grid()
    m.fill((np.hypot(gx + 8, gz - 34) < 6) & (np.abs(gy + 9) < 2), "ivory")
    m.fill((np.abs(np.hypot(gx - 32, gz - 26) - 8) < 1.4) & (np.abs(gy + 1) < 1.6), "red")
    line3(m, (24, 1, 26), (40, 1, 26), "red", r=1)
    line3(m, (-8, -11, 34), (-5, -11, 38), "red", r=0.7)
    return m


def lin(s, fr, cover, stripe, extra=None, fold=6):
    return lambda: cot(s, fr, "ivory2", cover, stripe, extra, fold)


PIECES = {
    "leviathan": {"board": board, "loungers": loungers, "kiosk": baths_kiosk, "cabins": cabins, "chairlift": lifeguard, "shop": container_shop, "house": boxhouse, "cutter": plasma,
                  "cot_a": lin(ATL, "wood_warm2", "teal2", "ivory2"), "cot_b": lin(ATL, "wood_warm2", "atlas_green2", "atlas_cream2", book, 5), "cot_c": lin(ATL, "wood_warm2", "red2", "ivory2", bear, 8)},
    "bastion": {"hearth": greathearth, "roundtable": roundtable, "throne": throne, "banner_a": hallbanner("war_red2", "gold2", 0), "banner_b": hallbanner("corv_navy", "ivory2", 1), "banner_c": hallbanner("opt_yellow2", "umbra_black2", 2),
                "shop": armoury, "trebuchet": trebuchet, "gate": portcullis,
                "cot_a": lin(OPT, "bark", "war_red2", "gold2"), "cot_b": lin(OPT, "bark", "corv_navy", "ivory2", book, 5), "cot_c": lin(WAR, "bark", "atlas_green2", "ochre", bear, 8)},
    "monarch": dict([("%s_%s" % (k, s), chessman(k, s)) for k in ("king", "queen", "bishop", "knight", "rook", "pawn") for s in "wb"],
                    table=chesstable, trophies=trophies, shop=turner_shop, carving=carving, blanks=blanks,
                    cot_a=lin(CRV, "bark", "corv_navy", "gold2"), cot_b=lin(CRV, "bark", "red2", "ivory2", book, 5), cot_c=lin(CRV, "bark", "umbra_violet", "gold2", None, 8)),
    "worldbreaker": {"goal_w": goal(-1), "goal_e": goal(1), "terrace": terrace, "score": scoreboard, "balls": ballbag, "changing": lockerbench, "shop": robo_shop, "keeper": keeper, "roller": roller,
                     "cot_a": lin(OPT, "opt_iron2", "opt_yellow2", "umbra_black2"), "cot_b": lin(OPT, "opt_iron2", "red2", "ivory2", book, 5), "cot_c": lin(OPT, "opt_iron2", "atlas_green2", "ivory2", bear, 8)},
    "derrick": {"bar": longbar, "piano": piano, "poker": poker, "tub": tub, "shop": wagon_shop, "wagon": wagon, "horse": horse,
                "cot_a": lin(OPT, "bark", "rust2", "ivory2"), "cot_b": lin(OPT, "bark", "ochre2", "red2", bear, 5), "cot_c": lin(OPT, "bark", "teal2", "ochre", book, 8)},
    "clydesdale": {"reef": reef, "tank_a": walltank(3, ("fire_orange", "gold", "neon_pink")), "tank_b": walltank(8, ("teal", "umbra_violet", "ivory", "red")), "jelly": jelly, "touch": shellbench, "table": fishtable, "shop": dive_shop, "sub": sub, "pump": pump,
                   "cot_a": lin(ATL, "copper", "teal2", "ivory2"), "cot_b": lin(ATL, "copper", "corv_navy", "fire_orange", bear, 5), "cot_c": lin(ATL, "copper", "ochre", "ivory2", book, 8)},
}
DECKS = {"leviathan": leviathan_deck, "bastion": bastion_deck, "monarch": monarch_deck, "worldbreaker": worldbreaker_deck, "derrick": derrick_deck, "clydesdale": clydesdale_deck}
