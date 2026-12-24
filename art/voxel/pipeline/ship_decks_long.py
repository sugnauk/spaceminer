"""Galaxy at Large: the hand-drawn decks of four long, narrow medium ships
(vx_sk_<ship>_*). Same rules as ship_decks.py, which builds them; plans in
godot/src/stations/ship_decks_long.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| heron | a map maker's studio | lightbox (table), pigeon, relief, plotter, globe, cot_a, cot_b |
| kingfisher | a lifeboat station | oilskins, dory (table), honours, pod, cocoa, basket, cot_a, cot_b |
| floe | a hunting lodge with a sauna and a harpoon gun | supper, sauna, harpoon, irons, cod, skis, cot_a, cot_b |
| aurelia | a weaver's studio | tray (low table), loom, spools, vats, yarn, cot_a, cot_b |
"""

from ship_decks import K, M, S, cushion, front, line3, model, noise, np, rod, rr_mask
from ship_decks_medium import bear, book, cot, frame, mug
from ship_decks_small import blob, grain, small, tread

HLX, TID, HAL = S["hlx"], S["tid"], S["hal"]


def heights(X, Y, seed=0.0):
    """Hills, 0 to 1, for maps of one kind and another."""
    a, b = X + seed, Y - seed
    z = np.sin(a * 1.1 + np.sin(b * 0.7) * 1.6) + 0.7 * np.sin(b * 1.7 + a * 0.6) + 0.45 * np.sin(a * 2.9 - b * 2.1)
    return (z + 2.15) / 4.3


# ================================================================ the Heron


def heron_deck():
    """Herringbone, and one blue runner from the bridge to the ramp marked
    off like a scale bar. The survey deck is painted with contour lines."""
    d = small(7, 30, "ter_sand")
    e, f = np.mod(d.X + d.Y, 0.9), np.mod(d.X - d.Y, 0.9)
    k = np.mod(np.floor((d.X + d.Y) / 0.9) + np.floor((d.X - d.Y) / 0.9), 2) == 0
    wood = d.area(0, 0, 7, 14)
    d.put(wood, "fabric_oat")
    d.put(wood & k, "ter_sand")
    s = np.where(k, np.mod(d.X + d.Y, 0.225), np.mod(d.X - d.Y, 0.225))
    d.put(wood & ((s < 0.032) | (e < 0.032) | (f < 0.032)), "wood_warm")
    wd = d.area(0, 14, 7, 22)
    d.put(wd, "st_slate")
    z = heights(d.X, d.Y, 3.0) * 11
    d.put(wd & (z > 7), "st_teal2")
    d.put(wd & (z < 3.2), "corv_navy")
    lv = np.abs(z - np.round(z))
    d.put(wd & (lv < 0.055), "fabric_sage")
    d.put(wd & (lv < 0.1) & (np.mod(np.round(z), 4) == 0), "ivory2")
    for x in range(1, 7):
        d.put(wd & (np.abs(d.X - x) < 0.02) & (np.mod(d.Y, 0.25) < 0.12), "hdeck3")
    for y in range(15, 22):
        d.put(wd & (np.abs(d.Y - y) < 0.02) & (np.mod(d.X, 0.25) < 0.12), "hdeck3")
    for x, y in ((0.9, 20.7), (6.2, 15.6), (5.9, 20.4)):
        d.put(wd & ((np.abs(np.abs(d.X - x) - np.abs(d.Y - y)) < 0.05) & (np.abs(d.X - x) < 0.2)), "red2", 1)
    ho = d.area(0, 22, 7, 30)
    d.put(ho, "hdeck3")
    d.plates(ho, (2.05, 4.95), (24.0, 27.1, 28.6), "hdeck", "helix_white2")
    for x0 in (0.04, 5.04):
        frame(d, x0, 24.0, x0 + 1.92, 27.0, 0.06, "teal2")
    d.text("N", 5.8, 28.05, 3, "teal2")
    d.put(ho & (np.abs(d.X - 5.4) < 0.18 * (d.Y - 28.0) / 0.9) & (d.Y > 28.0) & (d.Y < 28.9), "red2")
    for y0, y1 in ((5, 10), (10, 14), (22, 30)):                                # the scale bar
        q = d.area(3.2, y0, 4.2, y1)
        d.put(q, "corv_navy", 1)
        d.put(q & ((np.abs(d.X - 3.27) < 0.03) | (np.abs(d.X - 4.13) < 0.03)), "ivory2")
        d.put(q & (d.X < 3.6) & (np.mod(d.Y, 1) < 0.5) & (d.X > 3.36), "ivory2")
        d.put(q & (d.X > 3.6) & (np.mod(d.Y, 1) >= 0.5) & (d.X < 3.84) & (d.X > 3.6), "ivory2")
    for x, y, a in ((1.7, 9.2, 0.3), (5.0, 12.9, -0.4)):                       # dropped sheets
        u, v = (d.X - x) * np.cos(a) + (d.Y - y) * np.sin(a), (d.Y - y) * np.cos(a) - (d.X - x) * np.sin(a)
        q = (np.abs(u) < 0.42) & (np.abs(v) < 0.3)
        d.put(q, "ivory", 1)
        zz = heights(u * 5, v * 5, x) * 6
        d.put(q & (np.abs(zz - np.round(zz)) < 0.13), "teal2")
    d.wear(ho & (d.h == 0), "hdeck2", 16, 3, 0.5)
    return d


def sheet(m, x0, y0, x1, y1, z, seed, line="teal2", ground="ivory", sea=None):
    """A map lying flat."""
    X, Y = K.xy(m)
    q = (X >= x0) & (X < x1) & (Y >= y0) & (Y < y1)
    m.g[q, z] = M[ground]
    h = heights(X * 0.16, Y * 0.16, seed) * 7
    if sea:
        m.g[q & (h < 2.8), z] = M[sea]
    m.g[q & (np.abs(h - np.round(h)) < 0.13), z] = M[line]


def lightbox():
    """The light table is also the dinner table: maps under the plates,
    tea rings on two continents."""
    m = model(96, 84, 28)
    X, Y = K.xy(m)
    for x in (-32, 28):
        for y in (-14, 14):
            m.box(x, y - 2, 0, x + 4, y + 2, 13, "wood_warm2")
    m.box(-38, -18, 11, 38, 18, 15, "wood_warm")
    m.box(-35, -15, 14, 35, 15, 16, "helix_white")
    sheet(m, -34, -13, -2, 14, 15, 1.0, "teal2", "helix_white", "st_haze")
    sheet(m, 0, -14, 33, 11, 15, 6.0, "rusty", "ivory", "fabric_sage")
    m.g[(np.abs(X - 12) < 14) & (np.abs(Y - 3 - X * 0.2) < 0.8), 16] = M["red2"]
    for x, y in ((-24, 6), (20, -7)):
        e = np.hypot(X - x, Y - y)
        m.g[(e < 3.6) & (e > 2.6), 16] = M["wood_warm2"]
    mug(m, -14, -7, 16, "red2")
    mug(m, 28, 6, 16, "teal2")
    rod(m, -29, -8, 3.6, 16, 17, "ivory2")
    m.ellipsoid((-29, -8, 18), (2.6, 2, 1.4), "ochre2")
    m.box(-4, 8, 16, 1, 13, 21, "corv_navy")                                   # pencils
    for x, c in ((-3, "gold"), (-1, "red2"), (0, "ivory")):
        m.box(x, 10, 21, x + 1, 11, 25, c)
    line3(m, (36, 16, 15), (24, 8, 26), "brass", r=0.9)                        # lamp on an arm
    rod(m, 24, 8, 4, 22, 26, "teal2")
    rod(m, 24, 8, 3, 21, 22, "lamp_amber")
    for x, y, c in ((-20, -31, "teal2"), (12, -32, "fabric_rust"), (-20, 31, "fabric_sage"), (14, 32, "gold2")):
        for a, b in ((-6, -6), (5, -6), (-6, 5), (5, 5)):
            m.box(x + a, y + b, 0, x + a + 2, y + b + 2, 9, "wood_warm2")
        cushion(m, x - 7, y - 7, x + 7, y + 7, 9, 12, c, r=3)
    return m


def pigeon():
    """Six centuries of charts, rolled, and a duster."""
    m = model(88, 26, 52)
    m.box(-42, -4, 0, 42, 10, 46, "wood_warm2")
    rnd = np.random.RandomState(4)
    for r in range(4):
        for c in range(9):
            x, z = -40 + c * 9, 4 + r * 10.4
            front(m, x, x + 8, z, z + 9, "bark2", sink=1)
            for a, b in ((2, 2), (5.6, 2.2), (3.8, 5.6)):
                if rnd.rand() < 0.8:
                    gx, gy, gz = m._grid()
                    q = np.hypot(gx - x - a, gz - z - b)
                    y0 = -6 - rnd.randint(0, 4)
                    m.fill((q < 2) & (gy > y0) & (gy < 0), ("ivory", "ivory2", "fabric_oat", "st_haze", "ivory")[rnd.randint(5)])
                    m.fill((q < 0.8) & (gy > y0) & (gy < y0 + 1.4), "bark")
    m.box(-43, -5, 46, 43, 11, 48, "wood_warm")
    for x, c in ((-34, "red2"), (-28, "corv_navy"), (-25, "teal2")):
        m.box(x, 0, 48, x + 3, 8, 50, c)
    rod(m, 26, 3, 5, 48, 50, "brass")
    line3(m, (34, -7, 1), (30, -4, 40), "wood_warm", r=0.8)
    return m


def relief():
    """The planet they are on this month, a hand high: mountains in cork and
    plaster, a sea of blue resin, flags where the ship has been."""
    m = model(116, 172, 46)
    X, Y = K.xy(m)
    for x in (-46, 40):
        for y in (-70, 0, 64):
            m.box(x, y, 0, x + 6, y + 6, 10, "steel2")
    m.box(-52, -78, 8, 52, 78, 14, "helix_white2")
    m.box(-52, -78, 11, 52, 78, 12, "teal2")
    m.box(-49, -75, 13, 49, 75, 15, "liq_water")
    h = heights(X * 0.055, Y * 0.045, 1.3)
    h += 0.16 * heights(X * 0.2, Y * 0.2, 5) - 0.08
    ins = (np.abs(X) < 49) & (np.abs(Y) < 75)
    top = np.round((h - 0.42) * 46).astype(int)
    n = noise(m, 7)
    for i, j in zip(*np.nonzero(ins & (top > 0))):
        t = min(26, top[i, j])
        for z in range(t):
            m.g[i, j, 15 + z] = M["wood_warm" if z < t - 1 else ("ter_sand" if t < 3 else "ter_moss" if t < 9 + n[i, j] * 3 else "ter_rego2" if t < 16 + n[i, j] * 3 else "ivory")]
    edge = ins & (top <= 0) & (top > -3)
    m.g[edge, 14] = M["liq_ice"]
    ht = m.heights()
    for x, y, c in ((-20, 40, "red2"), (14, 8, "red2"), (-28, -22, "gold"), (26, -52, "red2")):
        i, j = int(x + 58), int(y + 86)
        z = ht[i, j]
        m.box(x, y, z, x + 1, y + 1, z + 9, "steel")
        m.box(x + 1, y, z + 5, x + 7, y + 1, z + 9, c)
    m.box(30, 58, 15, 47, 73, 17, "ivory")                                      # plaster, brushes
    rod(m, 40, 66, 4, 17, 23, "steel2")
    for k in (-2, 0, 2):
        line3(m, (40 + k, 66, 23), (40 + k * 2, 68, 31), "wood_warm", r=0.6)
    return m


def plotter():
    """A pen plotter that has been on the same coast since Tuesday; the
    coast has reached the floor."""
    m = model(78, 74, 30)
    m.box(-34, -4, 0, 34, 28, 14, "helix_white2")
    m.box(-34, -4, 12, 34, 28, 14, "steel2")
    m.box(-28, -5, 14, 28, 24, 15, "ivory")
    sheet(m, -28, -5, 28, 24, 14, 9.0, "corv_navy", "ivory", "st_haze")
    X, Y = K.xy(m)
    for y in range(-5, -34, -1):                                               # the sheet runs down and away
        z = max(0, 14 - int((-5 - y) * 1.6)) if y > -14 else (1 if (y // 5) % 2 else 0)
        m.box(-28, y - 1, z, 28, y, z + 1, "ivory")
    top = m.heights()
    h = heights(X * 0.16, Y * 0.16, 9) * 7
    for i, j in zip(*np.nonzero((np.abs(X) < 28) & (Y < -5) & (np.abs(h - np.round(h)) < 0.14) & (top > 0))):
        m.g[i, j, top[i, j] - 1] = M["corv_navy"]
    m.box(-36, 8, 14, -32, 14, 24, "teal2")
    m.box(32, 8, 14, 36, 14, 24, "teal2")
    m.box(-34, 9, 21, 34, 13, 24, "steel")
    m.box(4, 5, 16, 13, 15, 26, "teal2")
    m.box(8, 7, 15, 9, 8, 16, "red")
    front(m, 20, 30, 5, 9, "cyan_dim")
    return m


def globe():
    """A globe being painted: one half is finished. The ladder is short."""
    m = model(66, 70, 62)
    gx, gy, gz = m._grid()
    rod(m, 0, 6, 15, 0, 3, "wood_warm2")
    rod(m, 0, 6, 4, 3, 12, "wood_warm")
    b = gx ** 2 + (gy - 6) ** 2 + (gz - 32) ** 2
    lon = np.arctan2(gx, -(gy - 6))
    h = heights(lon * 2.2, (gz - 32) * 0.11, 2.0)
    m.fill(b < 21 ** 2, "ivory")
    m.fill((b < 21 ** 2) & ((np.abs(np.mod(gz - 32, 7) - 0.5) < 0.6) | (np.abs(np.mod(lon * 5, 2)) < 0.2)), "st_haze")
    paint = (b < 21 ** 2) & (gx + 0.3 * (gz - 32) < 3 + 3 * np.sin(gz * 0.5))
    m.fill(paint, "teal2")
    m.fill(paint & (h > 0.52), "ochre")
    m.fill(paint & (h > 0.66), "fabric_sage")
    r = np.hypot(gx, gz - 32)
    m.fill((r < 25) & (r > 22.4) & (np.abs(gy - 6) < 1.4), "brass")
    for x in (12, 26):
        line3(m, (x, -30, 0), (x, -16, 34), "wood_warm", r=1.1)
    for z in (8, 17, 26):
        m.box(12, -30 + z * 0.41, z, 26, -28 + z * 0.41, z + 2, "wood_warm2")
    for x, c in ((-24, "ochre"), (-15, "fabric_sage"), (-20, "teal2")):
        y = -22 if c != "teal2" else -30
        rod(m, x, y, 3.6, 0, 6, "steel2")
        rod(m, x, y, 2.8, 5, 6, c)
    return m


# ================================================================ the Kingfisher


def kingfisher_deck():
    """Deck paint, renewed every spring: cream and blue forward, orange where
    you run. Salt gets everywhere."""
    d = small(7, 27, "corv_navy")
    fr = d.area(0, 0, 7, 9)
    d.planks(fr, ("ivory2", "ter_conc2", "ivory2"), "hdeck3", 9, "y", 3)
    c = np.maximum(np.abs(d.X - 2.0) / 1.75, np.abs(d.Y - 7.6) / 1.1)
    d.put(d.area(0, 5, 7, 9) & (c < 1), "blue2")
    d.put(d.area(0, 5, 7, 9) & (np.abs(c - 0.92) < 0.045) & (np.mod((d.X + d.Y) * 5, 1) < 0.7), "ivory")
    d.put(d.area(4.4, 5, 7, 9), "blue2")
    d.put(d.area(4.4, 5, 4.5, 9), "ivory")
    q = np.maximum(np.abs(np.mod(d.X, 0.5) - 0.25), np.abs(np.mod(d.Y, 0.5) - 0.25))
    me = d.area(0, 9, 7, 13)
    d.put(me, "ivory2")
    d.put(me & ((np.floor(d.X * 2) + np.floor(d.Y * 2)) % 2 == 0), "fabric_sage")
    d.put(me & (q > 0.235), "hdeck3")
    d.put(d.area(3.0, 9, 3.9, 13), "orange2")
    d.put(d.area(3.0, 9, 3.06, 13) | d.area(3.84, 9, 3.9, 13), "ivory")
    wd = d.area(0, 13, 7, 18)
    d.put(wd, "hdeck2")
    ch = np.mod(d.Y - np.abs(d.X - 3.5) * -0.8, 1.6)
    d.put(wd & (ch < 0.55), "orange2")
    d.put(wd & (ch >= 0.55) & (ch < 0.68), "ivory")
    n = grain(d, 5)
    d.put(wd & (n < 0.06), "hdeck")
    ho = d.area(0, 18, 7, 27)
    d.put(ho, "hdeck2")
    d.plates(ho, (1.95, 5.05), (19.4, 23.1, 25.0), "dark", "hdeck")
    slip = d.area(2.0, 18, 5.0, 27)
    for y0 in np.arange(18, 27, 0.75):
        d.put(d.area(2.0, y0, 5.0, y0 + 0.52), "wood_warm2")
        d.put(d.area(2.0, y0 + 0.52, 5.0, y0 + 0.75), "bark2")
    d.put(slip & (n > 0.88), "wood_warm")
    for x in (2.9, 4.1):
        d.put(d.area(x - 0.09, 18, x + 0.09, 27), "steel2", 1)
        d.put(d.area(x - 0.03, 18, x + 0.03, 27), "steel")
    for x0 in (0.04, 5.04):
        frame(d, x0, 20.0, x0 + 1.92, 23.0, 0.06, "orange2")
    for x, y, a, b in ((5.6, 13.9, 0.6, 0.25), (1.1, 25.6, 0.8, 0.3), (5.9, 25.9, 0.6, 0.3)):
        d.put((d.h == 0) & blob(d, x, y, a, b), "liq_puddle")
    return d


def buoy(m, x, y, z, r=9):
    """A lifebuoy, lying down."""
    X, Y = K.xy(m)
    e = np.hypot(X - x, Y - y)
    a = np.mod(np.degrees(np.arctan2(Y - y, X - x)) + 22, 90)
    q = (e < r) & (e > r * 0.45)
    m.g[q, z:z + 4] = M["orange2"]
    m.g[q & (a < 32), z:z + 4] = M["ivory"]


def oilskins():
    """Four sets on pegs, boots already inside the trousers: twelve seconds
    from bed to deck."""
    m = model(92, 28, 52)
    m.box(-44, 6, 0, 44, 10, 47, "blue2")
    front(m, -44, 44, 40, 42, "ivory")
    front(m, -44, 44, 0, 3, "ivory")
    for k, x in enumerate((-34, -12, 11, 33)):
        h = (0, 2, -3, 1)[k]
        m.box(x - 7, 0, 12 + h, x + 7, 6, 32 + h, "opt_yellow")
        m.box(x - 9, 1, 15 + h, x - 6, 6, 31 + h, "opt_yellow2")
        m.box(x + 6, 1, 15 + h, x + 9, 6, 31 + h, "opt_yellow2")
        front(m, x - 1, x + 1, 13 + h, 32 + h, "bark2")
        front(m, x - 7, x + 7, 18 + h, 20 + h, "ivory")
        m.box(x - 5, 0, 32 + h, x + 5, 6, 36 + h, "opt_yellow2")
        m.ellipsoid((x, 2, 43 + h), (6, 5, 4), "orange" if k != 2 else "ivory")
        front(m, x - 6, x + 6, 41 + h, 42 + h, "dark")
        for s in (-5, 1):
            m.box(x + s, -9, 0, x + s + 4, -1, 3, "dark")
            m.box(x + s, -5, 3, x + s + 4, -1, 11, "opt_yellow2" if k % 2 else "dark")
            m.box(x + s, -5, 10, x + s + 4, -1, 11, "ivory")
    return m


def dory():
    """Their first boat, upside down, with a plank on her: the table."""
    m = model(112, 82, 28)
    gx, gy, gz = m._grid()
    k = np.clip(1 - np.abs(gx / 46.0) ** 2.6, 0, 1)
    w = 17 * k * np.sqrt(np.clip(1 - (gz / 16.0) ** 2, 0, 1))
    hull = (np.abs(gx) < 46) & (np.abs(gy) < w) & (gz < 15)
    m.fill(hull, "blue2")
    m.fill(hull & (np.mod(gz, 4) < 1), "corv_navy")
    m.fill(hull & (gz < 3), "ivory")
    m.fill((np.abs(gx) < 47) & (np.abs(gy) < 1.4) & (gz > 11) & (gz < 16), "orange2")
    m.box(-32, -11, 15, 32, 11, 18, "wood_warm")
    X, Y = K.xy(m)
    m.g[(np.abs(X) < 32) & (np.abs(np.mod(Y + 40, 7.4)) < 1) & (np.abs(Y) < 11), 17] = M["wood_warm2"]
    for x, y, c in ((-24, 5, "blue2"), (-9, -6, "ivory"), (12, 6, "orange2"), (25, -5, "ivory")):
        mug(m, x, y, 18, c)
    rod(m, 2, 1, 4.4, 18, 25, "steel2")                                        # the big teapot
    rod(m, 2, 1, 1.2, 25, 27, "dark")
    line3(m, (6, 1, 20), (10, 1, 25), "steel2", r=1)
    m.box(-22, -8, 18, -13, -2, 19, "ivory")
    m.box(-20, -7, 19, -15, -3, 21, "ochre2")
    for x, y in ((-26, -29), (2, -31), (28, -28), (-10, 30), (20, 30)):
        rod(m, x, y, 7, 0, 8, "wood_warm2")
        buoy(m, x, y, 8)
    return m


def honours():
    """The service board: every launch in gold paint, with room left. The
    bell is rung for each one."""
    m = model(84, 22, 50)
    m.box(-30, 5, 6, 40, 9, 47, "corv_navy")
    for a, b, c, e in ((-30, 40, 45, 47), (-30, 40, 6, 8), (-30, -28, 6, 47), (38, 40, 6, 47)):
        front(m, a, b, c, e, "wood_warm")
    front(m, -12, 22, 40, 43, "gold")
    rnd = np.random.RandomState(8)
    for col in (-25, 7):
        for r in range(8 if col < 0 else 5):
            z = 36 - r * 3.6
            front(m, col, col + 5, z, z + 1.8, "gold")
            front(m, col + 7, col + 14 + rnd.randint(0, 13), z, z + 1.8, "ivory")
    m.box(-41, 3, 34, -33, 9, 37, "wood_warm")
    for z in range(20, 33):
        rod(m, -37, 2, 5.4 - max(0, z - 21) * 0.24, z, z + 1, "brass")
    m.ellipsoid((-37, 2, 19), (1.8, 1.8, 1.8), "gold2")
    line3(m, (-37, 2, 18), (-37, 2, 9), "ivory2", r=0.8)
    return m


def pod():
    """The stretcher pod on its launching cradle, lid up, blanket turned
    down, a bear strapped in for luck."""
    m = model(76, 118, 44)
    gx, gy, gz = m._grid()
    for y in (-36, 22):
        m.box(-27, y, 0, 27, y + 10, 7, "gunmetal2")
        m.box(-27, y, 5, 27, y + 10, 7, "orange2")
    e = np.sqrt((gx / 22.0) ** 2 + (np.where(np.abs(gy) > 28, np.abs(gy) - 28, 0) / 20.0) ** 2 + ((gz - 19) / 14.0) ** 2)
    m.fill((e < 1) & (gz < 20), "helix_white")
    m.fill((e < 1) & (gz > 15) & (gz < 18), "orange2")
    X, Y = K.xy(m)
    ee = np.sqrt((X / 22.0) ** 2 + (np.where(np.abs(Y) > 28, np.abs(Y) - 28, 0) / 20.0) ** 2)
    m.g[ee < 0.8, 14:] = 0
    m.g[ee < 0.8, 13] = M["ivory"]
    m.g[(ee < 0.78) & (Y < 16), 14:16] = M["blue2"]
    m.g[(ee < 0.78) & (Y < 16) & (Y > 8), 15:17] = M["ivory"]
    m.g[(ee < 0.78) & (np.abs(Y + 14) < 2), 16] = M["orange2"]
    m.g[(ee < 0.78) & (np.abs(Y + 30) < 2), 16] = M["orange2"]
    cushion(m, -12, 26, 12, 40, 14, 18, "ivory", r=4)
    m.ellipsoid((0, 20, 18), (4, 4, 3), "ochre")
    m.ellipsoid((0, 26, 20), (3.2, 3.2, 3), "ochre")
    for s in (-3, 3):
        m.ellipsoid((s, 28, 22), (1.3, 1.3, 1.3), "wood_warm")
    m.g[(ee < 1) & (ee >= 0.8), 19] = M["steel2"]
    for y in range(-46, 47):                                                   # the lid, swung up along one side
        k = np.sqrt(max(0, 1 - (max(0, abs(y) - 28) / 20.0) ** 2))
        if k > 0:
            m.box(21, y, 20, 24, y + 1, 20 + 20 * k, "glass")
            m.box(21, y, 18 + 20 * k, 25, y + 1, 21 + 20 * k, "helix_white")
    return m


def cocoa():
    """What comes before the doctor: a cocoa urn, blankets, dry socks."""
    m = model(58, 28, 46)
    m.box(-26, -4, 0, 26, 11, 18, "blue2")
    m.box(-27, -5, 18, 27, 12, 20, "wood_warm")
    for x in (-25, 1):
        front(m, x, x + 24, 2, 16, "corv_navy")
        front(m, x + 11, x + 13, 9, 11, "brass", proud=1)
    rod(m, -15, 3, 7, 20, 36, "copper")
    rod(m, -15, 3, 7.4, 34, 36, "brass")
    rod(m, -15, 3, 2, 36, 39, "bark2")
    line3(m, (-15, -4, 24), (-15, -7, 23), "brass", r=1)
    mug(m, -4, -1, 20, "ivory")
    mug(m, -4, 5, 20, "orange2")
    for k, c in enumerate(("orange2", "ivory", "fabric_sage", "red2", "blue2", "ivory2")):
        m.box(4 + k % 2, -3, 20 + k * 3.4, 25 - k % 3, 10, 23 + k * 3.4, c)
    return m


def basket():
    """The winch basket and forty metres of floating line."""
    m = model(56, 104, 30)
    X, Y = K.xy(m)
    out = rr_mask(m, -18, -14, 18, 46, 10)
    inn = K.erode(out, 3)
    m.g[inn, 0:2] = M["wood_warm2"]
    for z in range(2, 17):
        q = out & ~inn & ((z in (2, 3, 9, 15, 16)) | (np.mod(X + Y, 7) < 2))
        m.g[q, z] = M["orange2" if z > 14 else "steel2"]
    m.g[inn & (Y > 26), 2:6] = M["ivory2"]
    for x, y in ((-15, -8), (15, -8), (-15, 40), (15, 40)):
        line3(m, (x, y, 16), (0, 16, 28), "ivory2", r=0.7)
    rod(m, 0, 16, 3, 26, 29, "red2")
    e = np.hypot(X - 2, Y + 34)
    for k in range(4):
        q = (e < 14 - k % 2) & (e > 6)
        m.g[q, k * 2:k * 2 + 2] = M["gold" if k % 2 else "orange2"]
        m.g[q & (np.mod(e, 3) < 1), k * 2 + 1] = M["ochre"]
    return m


# ================================================================ the Floe


def floe_deck():
    """Pale birch, scrubbed with sand, with a red border somebody's
    grandmother drew. Going aft it gets colder until it is white."""
    d = small(7, 30, "ter_sand")
    fr = d.area(0, 0, 7, 13)
    d.planks(fr, ("ter_sand", "ivory2", "fabric_oat"), "wood_warm", 11, "y", 14)
    hab = d.area(0, 5, 7, 10)
    e = np.minimum(np.minimum(d.X, 7 - d.X), np.minimum(d.Y - 6.0, 10 - d.Y))
    b = hab & (d.Y > 6) & (e > 0.08) & (e < 0.5)
    d.put(b, "red2")
    along = np.where(np.minimum(d.X, 7 - d.X) < np.minimum(d.Y - 6.0, 10 - d.Y), d.Y, d.X)
    u, v = np.mod(along * 1.5, 1) - 0.5, (e - 0.29) * 1.5
    d.put(b & (np.abs(u) + np.abs(v) < 0.22) & ~(np.abs(u) + np.abs(v) < 0.09), "ivory")
    d.put(b & (np.abs(np.abs(u) - np.abs(v)) < 0.05) & (np.abs(u) < 0.27) & (np.abs(u) + np.abs(v) > 0.26), "ivory")
    wd = d.area(0, 13, 7, 22)
    d.put(wd, "st_slate")
    tread(d, wd, "gunmetal2")
    d.plates(wd, (1.5, 5.5), (16.0, 19.0), "dark", "hdeck2")
    d.put(d.area(2.25, 13.9, 4.75, 21.4), "hdeck")
    frame(d, 2.25, 13.9, 4.75, 21.4, 0.09, "copper")
    for x in (2.7, 4.3):
        d.put(d.area(x - 0.09, 14.1, x + 0.09, 21.2), "steel2", 1)
        d.put(d.area(x - 0.03, 14.1, x + 0.03, 21.2), "steel")
    ho = d.area(0, 22, 7, 30)
    d.put(ho, "gunmetal2")
    d.plates(ho, (2.05, 4.95), (24.0, 27.0), "dark", "hdeck2")
    for x0 in (0.04, 5.04):
        frame(d, x0, 24.0, x0 + 1.92, 26.0, 0.06, "copper")
    n = grain(d, 9)
    cold = (d.Y - 15.5) / 15.0 + 0.16 * np.sin(d.X * 2.3 + d.Y) + 0.12 * np.sin(d.Y * 2.7 - d.X * 1.3) + np.abs(d.X - 3.5) * 0.07
    rime = (d.Y > 13) & (d.h == 0)
    d.put(rime & (cold + n * 0.5 > 1.1), "st_haze")
    d.put(rime & (cold + n * 0.32 > 1.12), "white2")
    for k in range(13):                                                        # boots out, boots back
        y = 23.0 + k * 0.53
        x = 3.5 + 0.35 * np.sin(k * 0.7) + (0.17 if k % 2 else -0.17)
        d.put(rime & (((d.X - x) / 0.1) ** 2 + ((d.Y - y) / 0.17) ** 2 < 1), "gunmetal2")
    d.put(fr & (d.h == 0) & blob(d, 3.6, 12.6, 0.5, 0.2), "liq_puddle")
    return d


def supper():
    """Pancakes, cloudberries and coffee by candlelight; painted benches."""
    m = model(98, 78, 28)
    X, Y = K.xy(m)
    m.box(-36, -12, 12, 36, 12, 16, "ivory2")
    m.box(-36, -12, 13, 36, 12, 14, "red2")
    m.g[(np.abs(X) < 36) & (np.abs(Y) < 3.4), 15] = M["red2"]
    m.g[(np.abs(X) < 36) & (np.abs(Y) < 2.4) & (np.mod(np.abs(X) + np.abs(Y), 6) < 1.6), 15] = M["ivory"]
    for x in (-28, 24):
        m.box(x, -8, 0, x + 4, 8, 12, "red2")
    rod(m, -2, 4, 5, 16, 17, "ivory")
    for k in range(5):
        rod(m, -2, 4, 4.2 - k % 2 * 0.5, 17 + k, 18 + k, "ochre2" if k % 2 else "wood_warm")
    rod(m, -2, 4, 1.6, 22, 23, "red2")
    rod(m, 14, 5, 3.2, 16, 19, "blue2")
    rod(m, 14, 5, 2.4, 19, 20, "orange")
    for x, h in ((-16, 5), (-13, 7), (24, 4)):
        rod(m, x, 0, 1.2, 16, 16 + h, "ivory")
        rod(m, x, 0, 0.8, 16 + h, 18 + h, "lamp_amber")
    for x, y in ((-27, 7), (-25, -7), (6, -7), (27, 7)):
        rod(m, x, y, 3.8, 16, 17, "ivory")
        m.ellipsoid((x, y, 17), (2.4, 2, 1), "ochre2")
    mug(m, -14, -8, 16, "blue2")
    mug(m, 18, -8, 16, "red2")
    for y, c in ((-31, "blue2"), (24, "blue2")):
        for x in (-30, 26):
            m.box(x, y, 0, x + 4, y + 8, 8, c)
        m.box(-35, y - 1, 8, 35, y + 9, 11, c)
        for x in range(-28, 30, 14):
            q = np.abs(X - x) + np.abs(Y - y - 4) < 3
            m.g[q, 10] = M["ivory"]
        q = ((X + (12 if y < 0 else -10)) / 13.0) ** 2 + ((Y - y - 4) / 6.5) ** 2 + 0.2 * np.sin(X + Y * 1.3) < 1
        m.g[q, 11:13] = M["ivory2"]
    return m


def sauna():
    """The sauna, lid off: two benches of aspen, a stove full of stones, a
    bucket, a birch whisk, a window onto nothing at all."""
    m = model(108, 88, 46)
    X, Y = K.xy(m)
    out = (np.abs(X) < 50) & (Y > -36) & (Y < 40)
    wall = out & ~((np.abs(X) < 46) & (Y > -36) & (Y < 36)) & ~((X > 40) & (Y < -2))
    m.g[out & ~wall, 0:2] = M["wood_warm"]
    m.g[out & ~wall & (np.mod(X + 60, 6) < 1), 1] = M["bark"]
    for z in range(0, 34):
        q = wall & (z < np.where(Y > 34, 34, 22))
        m.g[q, z] = M["bark" if z % 7 == 0 else ("wood_warm2" if (z // 7) % 2 else "wood_warm")]
    m.g[wall & (Y <= 36), 21] = M["ter_sand"]
    m.g[wall & (Y > 36), 33] = M["ter_sand"]
    for y0, y1, z in ((18, 36, 17), (5, 18, 9)):                              # benches, stepped
        for k in range(int(y0), int(y1), 5):
            m.box(-46, k, z - 2, 18, k + 4, z, "fabric_oat")
        m.box(-46, y0, 0, 18, y0 + 1, z - 2, "wood_warm")
    cushion(m, -34, 20, -8, 33, 17, 19, "ivory", r=3)
    m.box(-34, 25, 18, -8, 27, 20, "red2")
    m.box(24, 14, 2, 45, 35, 20, "gunmetal2")                                   # stove
    m.box(24, 13, 6, 45, 14, 14, "ember")
    for x in range(25, 45, 4):
        m.box(x, 12.5, 5, x + 1, 14, 15, "dark")
    rnd = np.random.RandomState(2)
    for k in range(22):
        m.ellipsoid((rnd.uniform(27, 42), rnd.uniform(17, 32), 21 + rnd.uniform(0, 3)), (3.4, 3, 2.6), ("hdeck3", "steel2", "ter_conc2", "hdeck2")[k % 4])
    rod(m, 40, 33, 3, 20, 45, "dark")
    m.box(22, 6, 0, 47, 8, 9, "wood_warm")                                     # rail
    rod(m, -36, 11, 4.4, 9, 16, "wood_warm2")
    rod(m, -36, 11, 3.4, 14, 15, "liq_water")
    line3(m, (-34, 11, 15), (-26, 9, 20), "fabric_oat", r=0.8)
    for k in range(9):
        a = k * 0.35 - 1.4
        line3(m, (-14, 10, 10), (-6 + 4 * np.cos(a), 10 + 6 * np.sin(a), 11), "ad_green", r=1.5)
    line3(m, (-20, 10, 10), (-13, 10, 10), "bark", r=1.2)
    m.box(-14, 37, 14, 6, 41, 26, "window")                                     # window
    m.box(-15, 36, 13, 7, 37, 14, "fabric_oat")
    return m


def harpoon():
    """The gun is the ship. Breech, slide, and an iron longer than a skiff;
    the line lies in the tub behind."""
    m = model(84, 250, 44)
    gx, gy, gz = m._grid()
    X, Y = K.xy(m)
    for y in (-64, -14, 36):
        m.box(-30, y, 0, 30, y + 12, 8, "gunmetal2")
        m.box(-30, y, 6, 30, y + 12, 8, "copper")
    r = np.hypot(gx, gz - 20)
    m.fill((r < 14) & (gy > -74) & (gy < -20), "teal2")
    m.fill((r < 14) & (gy > -74) & (gy < -20) & (np.mod(gy + 80, 18) < 3), "copper")
    m.fill((r < 11) & (gy >= -20) & (gy < 52), "gunmetal")
    m.fill((r < 12.4) & (gy >= -20) & (gy < 52) & (np.mod(gy + 80, 16) < 4), "steel2")
    m.fill((r < 13) & (gy >= 46) & (gy < 54), "copper")
    for s in (-1, 1):                                                         # recoil cylinders
        q = np.hypot(gx - s * 20, gz - 16)
        m.fill((q < 5.6) & (gy > -60) & (gy < 8), "rusty")
        m.fill((q < 3) & (gy >= 8) & (gy < 44), "steel")
        m.box(s * 20 - 6, 42, 8, s * 20 + 6, 48, 24, "gunmetal2")
    m.fill((r < 4) & (gy >= 50) & (gy < 108), "steel")                         # the iron
    k = np.clip((122 - gy) / 18.0, 0, 1)
    m.fill((np.abs(gx) < 9 * k) & (np.abs(gz - 20) < 3) & (gy > 102) & (gy < 122), "steel2")
    m.fill((np.abs(gx) < 9 * k) & (np.abs(gx) > 9 * k - 2) & (np.abs(gz - 20) < 4) & (gy > 102) & (gy < 122), "white2")
    for s in (-1, 1):
        line3(m, (s * 5, 98, 20), (s * 13, 86, 20), "steel2", r=1.5)
    m.box(-9, -84, 12, 9, -74, 30, "gunmetal2")
    m.box(-3, -88, 16, 3, -84, 26, "red2")
    e = np.hypot(X, Y + 104)                                                  # the line tub
    m.g[e < 19, 0:12] = M["wood_warm2"]
    m.g[e < 16.5, 3:12] = 0
    m.g[(e < 19) & (e >= 18), 3:5] = M["copper"]
    m.g[(e < 16.5) & (e > 5), 3:9] = M["fabric_oat"]
    m.g[(e < 16.5) & (e > 5) & (np.mod(e, 3.2) < 1), 8] = M["wood_warm"]
    line3(m, (10, -98, 10), (0, -86, 14), "fabric_oat", r=1.1)
    line3(m, (0, -86, 32), (-14, 60, 25), "fabric_oat", r=0.9)
    for i, y in enumerate(range(-68, -30, 8)):                                 # one ring for each big one
        m.fill((np.abs(gx) < 3) & (gz > 32) & (r < 14.6) & (gy > y) & (gy < y + 3), "ivory")
    return m


def irons():
    """Spare irons on the wall, a whetstone, a very old photograph."""
    m = model(60, 24, 52)
    m.box(-28, 6, 0, 28, 9, 46, "wood_warm2")
    for z in (12, 34):
        m.box(-28, 1, z, 28, 6, z + 3, "bark")
    for k, x in enumerate((-22, -13, -4, 5)):
        line3(m, (x, 2, 2), (x, 2, 40), "steel2" if k % 2 else "steel", r=1.2)
        for s in (-1, 1):
            line3(m, (x, 2, 48), (x + s * 4, 2, 39), ("steel", "copper")[k % 2], r=1)
    front(m, 12, 26, 22, 34, "gold2", proud=2)
    front(m, 14, 24, 24, 32, "ivory2", proud=3)
    front(m, 16, 19, 24, 30, "bark", proud=4)
    front(m, 20, 23, 24, 29, "bark2", proud=4)
    rod(m, 19, -3, 6, 0, 8, "wood_warm")
    m.cylinder((19, -3, 12), 5, 4, "x", "hdeck3")
    return m


def cod():
    """Cod on drying poles, three rows of it; the heads are for soup."""
    m = model(56, 110, 46)
    rnd = np.random.RandomState(12)
    gx, gy, gz = m._grid()
    for x in (-25, 23):
        m.box(x, -40, 0, x + 2, -38, 40, "wood_warm")
        m.box(x, 42, 0, x + 2, 44, 40, "wood_warm")
        m.box(x, -44, 38, x + 2, 48, 40, "wood_warm")
    for y in (-36, 2, 40):
        m.box(-26, y, 38, 26, y + 2, 41, "wood_warm2")
        for k in range(5):
            x, h = -20 + k * 10, 24 + rnd.randint(0, 6)
            t = 38 - gz                                                       # down from the pole, tail up
            w = np.where(t < 4, 3.4 - t * 0.5, 1.4 + 3.0 * np.sin(np.clip((t - 3) / (h - 3), 0, 1) * 2.7))
            fish = (t > -1) & (t < h) & (np.abs(gx - x) < w) & (gy >= y - 2) & (gy < y)
            m.fill(fish, "fabric_oat")
            m.fill(fish & (np.abs(gx - x) < 0.8), "ter_sand")
            m.fill(fish & (t > h - 4), "steel2")
    m.box(-10, -54, 0, 8, -43, 9, "blue2")
    m.box(-8, -52, 6, 6, -45, 9, "ivory")
    return m


def skis():
    """Skis, a sled, snowshoes."""
    m = model(56, 96, 26)
    for x in (-22, -16):
        m.box(x, -44, 0, x + 4, 38, 2, "red2")
        line3(m, (x + 2, 38, 1), (x + 2, 45, 7), "red2", r=1.8)
        m.box(x, -4, 2, x + 4, 6, 5, "dark")
    for x in (2, 20):
        m.box(x, -34, 0, x + 2, 34, 3, "steel2")
        line3(m, (x + 1, 34, 1), (x + 1, 42, 9), "wood_warm2", r=1.2)
        for y in (-28, 0, 26):
            m.box(x, y, 3, x + 2, y + 3, 9, "wood_warm2")
    for x in range(2, 22, 5):
        m.box(x, -36, 9, x + 4, 34, 11, "wood_warm")
    m.box(2, -20, 11, 22, 8, 18, "fabric_sage")
    m.box(2, -12, 11, 22, -9, 19, "bark")
    m.box(2, 0, 11, 22, 3, 19, "bark")
    m.box(4, 12, 11, 20, 26, 14, "ivory2")
    return m


# ================================================================ the Aurelia


def rug(d, x, y, w, h, a, base, edge, kind, col):
    u, v = (d.X - x) * np.cos(a) + (d.Y - y) * np.sin(a), (d.Y - y) * np.cos(a) - (d.X - x) * np.sin(a)
    q = (np.abs(u) < w) & (np.abs(v) < h)
    d.put(q, base, 1)
    d.put(q & ((np.abs(u) > w - 0.09) | (np.abs(v) > h - 0.09)), edge)
    q &= (np.abs(u) < w - 0.14) & (np.abs(v) < h - 0.14)
    if kind == "wave":
        d.put(q & (np.mod(v * 3 + 0.35 * np.sin(u * 6), 1) < 0.35), col)
    elif kind == "eye":
        e = np.abs(np.mod(u * 1.6 + 0.5, 1) - 0.5) + np.abs(np.mod(v * 1.6 + 0.5, 1) - 0.5)
        d.put(q & (np.mod(e * 4, 1) < 0.4), col)
    else:
        d.put(q & (np.mod(u * 4, 1) < 0.3), col)
    fr = (np.abs(v) < h + 0.08) & (np.abs(v) >= h) & (np.abs(u) < w) & (np.mod(u * 9, 1) < 0.5)
    d.put(fr, "ivory2", 1)


def aurelia_deck():
    """Rugs on rugs. She sheds a little of her own light, so the work deck
    has threads of it, spilled dye, and no straight lines."""
    d = small(7, 30, "bark")
    al = d.area(0, 0, 7, 21)
    d.planks(al, ("bark", "wood_warm2", "bark"), "bark2", 10, "y", 21)
    rug(d, 5.55, 7.6, 1.15, 1.35, 0.12, "teal2", "gold2", "eye", "ivory2")
    rug(d, 2.1, 7.65, 1.75, 1.25, -0.06, "red_dark", "ochre", "eye", "ochre")
    rug(d, 3.75, 9.35, 0.9, 0.5, 0.2, "oru_indigo", "ivory2", "wave", "oru_lilac2")
    rug(d, 3.5, 11.6, 0.95, 1.05, -0.1, "fabric_rust", "ivory2", "stripe", "ivory2")
    for k, c in enumerate(("oru_lilac2", "teal2", "gold2", "neon_red2", "blue2")):
        w = 1.0 + k * 0.22 + 0.5 * np.sin(d.Y * 0.62 + k * 0.5)
        d.put((d.Y > 13) & (np.abs(d.X - w) < 0.045), c, 0)
    for x, y, a, b, c in ((5.7, 14.6, 0.7, 0.4, "blue2"), (6.2, 16.6, 0.5, 0.5, "neon_red2"), (5.2, 17.8, 0.5, 0.3, "ochre"), (4.8, 15.6, 0.2, 0.16, "neon_red2"), (5.1, 19.4, 0.25, 0.2, "blue2")):
        d.put(al & (d.Y > 13) & blob(d, x, y, a, b), c)
    ho = d.area(0, 21, 7, 30)
    d.put(ho, "hdeck2")
    d.plates(ho, (2.05, 4.95), (23.0, 26.1), "dark", "hdeck")
    lane = d.area(2.05, 21, 4.95, 30)
    d.put(lane, "bark2")
    for k in range(-3, 9):                                                     # brass waves let into the lane
        d.put(lane & (np.abs(d.X - 2.2 - k * 0.42 - 0.35 * np.sin(d.Y * 1.1)) < 0.03), "brass")
    for x0 in (0.04, 5.04):
        frame(d, x0, 23.0, x0 + 1.92, 26.0, 0.06, "brass")
    d.wear(ho & (d.h == 0), "hdeck", 12, 3, 0.4)
    return d


def tray():
    """You sit on the floor here: a brass tray, tea in glasses, five
    cushions that don't match, a lute."""
    m = model(110, 88, 28)
    X, Y = K.xy(m)
    for a in (0.5, 1.6, 2.7, 3.7, 4.8, 5.8):
        line3(m, (15 * np.cos(a), 1 + 12 * np.sin(a), 0), (9 * np.cos(a + 0.8), 1 + 8 * np.sin(a + 0.8), 8), "wood_warm2", r=1.2)
    e = np.hypot(X, (Y - 1) * 1.18)
    m.g[e < 25, 8:10] = M["brass"]
    m.g[(e < 25) & (e > 23), 10] = M["gold"]
    a = np.arctan2(Y - 1, X)
    m.g[(e < 21) & (np.abs(e - 15 - 2.2 * np.sin(a * 9)) < 0.9), 9] = M["gold2"]
    m.g[(e < 7) & (e > 5.6), 9] = M["gold2"]
    rod(m, 0, 2, 4, 10, 13, "copper")                                         # samovar
    m.ellipsoid((0, 2, 17), (5.4, 5.4, 5), "copper")
    rod(m, 0, 2, 2.4, 21, 24, "gold2")
    rod(m, 0, 2, 3, 24, 26, "ivory")
    for x, y in ((-14, 6), (-10, -8), (13, 9), (15, -5)):
        rod(m, x, y, 1.8, 10, 14, "ochre")
        rod(m, x, y, 2.6, 10, 11, "ivory")
    rod(m, 4, -11, 3.4, 10, 11, "teal2")
    for k in (-1.5, 1.5):
        m.ellipsoid((4 + k, -11, 12), (1.4, 1.4, 1.2), "wood_warm")
    for x, y, c, t, r in ((-41, 4, "red2", "ochre", 9), (-20, -31, "teal2", "ivory", 10), (14, -33, "oru_indigo", "oru_lilac2", 9), (41, -4, "ochre", "red2", 9), (20, 32, "fabric_rust", "ivory", 10)):
        cushion(m, x - r, y - r + 1, x + r, y + r - 1, 0, 6, c, r=4)
        q = np.abs(X - x) + np.abs(Y - y)
        h = m.heights()
        for i, j in zip(*np.nonzero((q < 6.4) & (q > 4.4))):
            m.g[i, j, h[i, j] - 1] = M[t]
    b = ((X + 28) / 8.0) ** 2 + ((Y - 30) / 6.0) ** 2                          # the lute
    m.g[b < 1, 0:4] = M["wood_warm"]
    m.g[b < 0.12, 3] = M["bark2"]
    line3(m, (-22, 30, 3), (-4, 36, 3), "bark", r=1.1)
    return m


def loom():
    """The loom: threads from the ship's own ribbons, a cloth that shows
    where they've been so far, and a bench worn to one shape."""
    m = model(118, 104, 58)
    X, Y = K.xy(m)
    for x in (-50, 45):
        m.box(x, 18, 0, x + 5, 24, 54, "wood_warm")
        m.box(x, -22, 0, x + 5, -16, 20, "wood_warm")
        m.box(x, -22, 14, x + 5, 22, 18, "wood_warm2")
    m.box(-52, 17, 50, 52, 25, 54, "wood_warm")
    m.cylinder((0, -19, 18), 4, 90, "x", "wood_warm2")
    m.cylinder((0, 21, 44), 3.4, 90, "x", "wood_warm2")
    cols = ("oru_lilac2", "teal2", "ivory", "blue2", "gold2", "neon_red2")
    for i in range(-43, 43):
        c = cols[(i // 3) % 6]
        if i % 3 == 2:
            continue
        for t in range(27):                                                   # warp, climbing to the top beam
            y = -8 + t
            z = 19 + t * 0.9
            m.box(i, y, z, i + 1, y + 1, z + 1.4, c)
    for y in range(-24, -7):                                                  # woven so far
        z = 21 if y > -20 else 21 - (-20 - y) * 2
        m.box(-43, y, z, 43, y + 1, z + 1, "corv_navy")
    for z in range(6, 21):
        m.box(-43, -25, z, 43, -24, z + 1, "corv_navy")
    gx, gy, gz = m._grid()
    f = (gy >= -25) & (gy < -24) & (gz >= 6) & (gz < 21)
    hill = 11 + 3.5 * np.sin(gx * 0.12) + 2 * np.sin(gx * 0.31)
    m.fill(f & (np.abs(gx) < 43) & (gz < hill), "teal2")
    m.fill(f & (np.abs(gx) < 43) & (gz < hill - 3.5), "ochre")
    m.fill(f & (np.hypot(gx - 22, gz - 16) < 3.6), "neon_red2")
    m.fill(f & (np.abs(gx) < 43) & (gz > 17) & (np.mod(gx * 7 + gz * 3, 23) < 1), "ivory")
    T = (Y >= -20) & (Y < -8) & (np.abs(X) < 43)
    wave = np.sin(X * 0.16 + Y * 0.3)
    m.g[T & (wave > 0.4), 21] = M["oru_lilac2"]
    m.g[T & (wave < -0.6), 21] = M["gold2"]
    m.box(-46, -3, 24, 46, 0, 34, "wood_warm2")                                # the beater
    m.box(-43, -4, 26, 43, 1, 32, "steel2")
    m.box(-46, -3, 33, 46, 1, 35, "wood_warm")
    line3(m, (-6, -12, 24), (6, -12, 24), "bark", r=1.6)                       # shuttle
    m.box(-22, -44, 0, -18, -34, 10, "wood_warm2")
    m.box(18, -44, 0, 22, -34, 10, "wood_warm2")
    m.box(-25, -46, 10, 25, -33, 12, "wood_warm")
    cushion(m, -10, -45, 10, -34, 12, 14, "red2", r=3)
    return m


def spools():
    """Every colour she has ever trailed, on pegs."""
    m = model(90, 24, 54)
    m.box(-43, 5, 0, 43, 9, 50, "bark")
    m.box(-44, 4, 49, 44, 10, 51, "brass")
    gx, gy, gz = m._grid()
    cols = ("red2", "orange2", "ochre", "gold", "ad_green", "teal2", "blue2", "corv_navy", "oru_indigo", "oru_lilac2", "neon_red2", "ivory")
    rnd = np.random.RandomState(9)
    for r in range(4):
        for k in range(8):
            if (r, k) in ((1, 5), (3, 2)):
                continue
            x, z = -37 + k * 10.4 + (r % 2) * 1.4, 7 + r * 11.6
            c = cols[(k + r * 5 + rnd.randint(0, 2)) % 12]
            q = np.hypot(gx - x, gz - z)
            R = 4.6 - rnd.randint(0, 3) * 0.7
            m.fill((q < R) & (gy > -4) & (gy < 4), c)
            m.fill((q < 4.9) & (gy > 3) & (gy < 5), "wood_warm")
            m.fill((q < 1.4) & (gy > -6) & (gy < 0), "wood_warm")
            if (r + k) % 3 == 0 and r:
                m.box(x + R - 1, -4, z - 9, x + R, -3, z, c)
    return m


def vats():
    """Dye vats: a big blue, a middling red, a small yellow, and a rail of
    skeins dripping back into the right ones."""
    m = model(64, 130, 48)
    X, Y = K.xy(m)
    for x, y, r, h, c, w in ((2, 34, 24, 18, "blue2", "copper"), (-4, -12, 17, 15, "neon_red2", "wood_warm2"), (8, -44, 12, 11, "gold", "steel2")):
        e = np.hypot(X - x, Y - y)
        m.g[e < r, 0:h] = M[w]
        m.g[(e < r) & (e > r - 1.5), h - 2:h] = M["brass"]
        m.g[e < r - 2.4, h - 3:h] = 0
        m.g[e < r - 2.4, h - 4] = M[c]
        m.g[(e < r - 5) & (np.abs(np.mod(e + X * 0.3, 7) - 3) < 0.6), h - 4] = M["corv_navy" if c == "blue2" else "red_dark" if c == "neon_red2" else "ochre"]
    line3(m, (10, 40, 15), (-8, 18, 32), "wood_warm", r=1.1)
    line3(m, (26, -58, 0), (26, -58, 42), "wood_warm", r=1.3)
    line3(m, (26, 60, 0), (26, 60, 42), "wood_warm", r=1.3)
    line3(m, (26, -60, 42), (26, 62, 42), "wood_warm", r=1.1)
    for k, (y, c) in enumerate(((44, "blue2"), (33, "corv_navy"), (22, "blue2"), (-6, "neon_red2"), (-17, "red2"), (-42, "gold"), (-51, "ochre"))):
        h = 17 + k * 5 % 7
        m.box(24, y - 3.4, 42 - h, 28, y + 3.4, 43, c)
        m.box(24, y - 0.6, 43 - h, 28, y + 0.6, 40, "ivory2" if k % 2 else c)
    return m


def yarn():
    """A basket of wool with the ship's cat in it."""
    m = model(52, 62, 28)
    X, Y = K.xy(m)
    e = np.hypot(X, Y - 6)
    m.g[e < 19, 0:12] = M["wood_warm2"]
    m.g[(e < 19) & (np.mod(np.degrees(np.arctan2(Y - 6, X)), 20) < 9), 3:9] = M["wood_warm"]
    m.g[e < 16, 3:12] = 0
    m.g[(e < 19.6) & (e > 16), 11:13] = M["wood_warm"]
    for x, y, z, r, c in ((-9, 13, 10, 7, "red2"), (6, 17, 9, 6, "teal2"), (11, 6, 9, 6, "ochre"), (-11, 0, 8, 6, "oru_lilac2")):
        m.ellipsoid((x, y, z), (r, r, r * 0.8), c)
    m.ellipsoid((1, 0, 12), (10, 7, 5), "ivory")                               # curled up
    m.ellipsoid((3, 2, 14), (6, 4, 4), "orange2")
    m.ellipsoid((-7, -4, 14), (4.4, 4, 3.8), "ivory")
    for s in (-3, 2):
        m.box(-8 + s, -4, 17, -6 + s, -2, 20, "orange2")
    m.box(-9, -9, 14, -8, -8, 15, "dark")
    m.box(-6, -9, 14, -5, -8, 15, "dark")
    line3(m, (10, -4, 12), (-2, -8, 12), "orange2", r=1.5)
    m.ellipsoid((17, -22, 4), (5, 5, 4.4), "neon_red2")
    line3(m, (12, -22, 1), (-6, -26, 1), "neon_red2", r=0.7)
    line3(m, (-6, -26, 1), (-14, -18, 1), "neon_red2", r=0.7)
    return m


PIECES = {
    "heron": {"lightbox": lightbox, "pigeon": pigeon, "relief": relief, "plotter": plotter, "globe": globe,
              "cot_a": lambda: cot(HLX, "wood_warm", "ivory", "teal2", "ivory", book, 6),
              "cot_b": lambda: cot(HLX, "wood_warm", "ivory", "corv_navy", "gold2", None, 9)},
    "kingfisher": {"oilskins": oilskins, "dory": dory, "honours": honours, "pod": pod, "cocoa": cocoa, "basket": basket,
                   "cot_a": lambda: cot(HLX, "blue2", "ivory", "orange2", "ivory", None, 14),
                   "cot_b": lambda: cot(HLX, "blue2", "ivory", "corv_navy", "ivory", bear, 5)},
    "floe": {"supper": supper, "sauna": sauna, "harpoon": harpoon, "irons": irons, "cod": cod, "skis": skis,
             "cot_a": lambda: cot(TID, "fabric_oat", "ivory", "red2", "ivory", None, 6),
             "cot_b": lambda: cot(TID, "fabric_oat", "ivory", "blue2", "ivory", book, 9)},
    "aurelia": {"tray": tray, "loom": loom, "spools": spools, "vats": vats, "yarn": yarn,
                "cot_a": lambda: cot(HAL, "bark", "ivory", "oru_indigo", "gold2", None, 5),
                "cot_b": lambda: cot(HAL, "bark", "ivory", "red2", "teal2", book, 10)},
}
DECKS = {"heron": heron_deck, "kingfisher": kingfisher_deck, "floe": floe_deck, "aurelia": aurelia_deck}
