"""Galaxy at Large: the hand-drawn decks of four medium working ships
(vx_sk_<ship>_*). Same rules as ship_decks.py, which builds them; plans in
godot/src/stations/ship_decks_work.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| bullock | a tug: one reel of cable and a snug bar | snug, reel, heater (boots drying), hook, tyres, cot_a, cot_b |
| percheron | a ranch house with missiles in the floor | trestle, porch, tack, cells, bales, cot_a, cot_b |
| quarryman | a stone cutter's yard | oven, table, saw, slices, cart, cot_a, cot_b |
| mattock | a colliery band and a war laser | snap (table), lance, band, canary, cot_a, cot_b |
"""

from ship_decks import K, M, S, body, cushion, front, line3, model, noise, np, rod, rr_mask, shell
from ship_decks_medium import bear, book, cot, frame, mug, stool
from ship_decks_small import blob, grain, hazard, small, tread

ATL, OPT = S["atl"], S["opt"]


def drum(m, x0, x1, y, z, r, mat):
    """A cylinder lying east to west (z may be under the deck)."""
    gx, gy, gz = m._grid()
    m.fill((gx >= x0) & (gx < x1) & (np.hypot(gy - y, gz - z) < r), mat)


# ================================================================ the Bullock


def bullock_deck():
    """Tar, rope and brass. The working deck is planked like a quay; the
    cable has worn a groove in it."""
    d = small(7, 24, "bark2")
    br = d.area(0, 0, 7, 5)
    d.planks(br, ("bark2", "wood_warm2"), "umbra_black", 7, "x", 2)
    hab = d.area(0, 5, 7, 9)
    d.put(hab, "red_dark")                                                    # pub carpet
    u, v = np.mod(d.X * 1.6, 1) - 0.5, np.mod(d.Y * 1.6 + (np.floor(d.X * 1.6) % 2) * 0.5, 1) - 0.5
    d.put(hab & (np.abs(u) + np.abs(v) < 0.3), "atlas_green2")
    d.put(hab & (np.abs(u) + np.abs(v) < 0.12), "gold2")
    d.put(d.area(0, 5, 3, 6.3), "bark2")
    d.put(d.area(0, 5, 3, 6.3) & (d.v % 7 == 0), "umbra_black")
    d.put(d.area(0, 6.28, 3, 6.36), "brass")
    wd = d.area(0, 9, 7, 14)
    d.planks(wd, ("wood_warm2", "bark", "wood_warm2"), "bark2", 11, "y", 9)
    n = grain(d, 3)
    d.put(wd & (np.abs(d.X - 3.1) < 1.8) & (n > 0.5 + np.abs(d.Y - 11.9) * 0.14), "soot")
    frame(d, 0.95, 10.25, 5.25, 13.55, 0.1, "ochre")
    ho = d.area(0, 14, 7, 24)
    d.put(ho, "hdeck2")
    d.plates(ho, (2.05, 4.95), (15.7, 18.2, 21.1), "dark", "hdeck")
    lane = d.area(2.05, 14, 4.95, 24)
    d.put(lane, "floor3")
    tread(d, lane, "hdeck")
    d.put((d.Y > 13.6) & (np.abs(d.X - 3.1 - 0.25 * np.sin(d.Y * 0.8)) < 0.09), "dark")               # the cable's groove
    for x0 in (0.04, 5.04):
        frame(d, x0, 16.0, x0 + 1.92, 21.0, 0.06, "atlas_cream2")
    d.put(ho & blob(d, 1.2, 22.8, 0.7, 0.4), "grime")
    hazard(d, d.area(2.1, 23.7, 4.9, 23.96), "atlas_cream")
    d.wear(ho & (d.h == 0), "rust_streak", 22, 3, 0.5)
    return d


def snug():
    """The smallest pub in the belt: a corner bench, a barrel for a table, a
    dartboard with a photograph on it."""
    m = model(110, 82, 40)
    X, Y = K.xy(m)
    L = ((X < -32) & (np.abs(Y + 2) < 34)) | ((Y > 18) & (Y < 34) & (X < 30))
    L &= X > -50
    m.g[L, 0:9] = M["bark"]
    m.g[K.erode(L, 1), 9:12] = M["red2"]
    m.g[K.erode(L, 1) & ((np.floor(X + 60) % 12 < 1) | (np.floor(Y + 60) % 12 < 1)), 11] = M["red_dark"]
    bk = ((X < -46) & (X > -51) & (np.abs(Y + 2) < 34)) | ((Y > 31) & (Y < 36) & (X < 30) & (X > -51))
    m.g[bk, 9:23] = M["bark"]
    m.g[bk, 22] = M["brass"]
    for x, y in ((-10, -2), (22, 2)):
        for z in range(0, 14):
            rod(m, x, y, 9.6 + 1.6 * np.sin(z / 14.0 * 3.14), z, z + 1, "wood_warm2" if z not in (2, 3, 10, 11) else "steel2")
        rod(m, x, y, 12.4, 14, 16, "wood_warm")
        rod(m, x, y, 11.4, 15, 16, "wood_warm2")
    for x, y, c in ((-15, 2, "ochre"), (-6, -6, "ochre"), (18, 6, "ochre"), (27, 0, "bark2")):
        rod(m, x, y, 2.4, 16, 21, c)
        rod(m, x, y, 2.4, 20, 22, "ivory")
    rod(m, -5, 5, 3, 16, 17, "ivory")
    rod(m, 21, -5, 2, 16, 19, "brass")
    rod(m, 21, -5, 1, 19, 21, "lamp_amber")
    stool(m, 22, -24, "red2", 10)
    stool(m, -12, -29, "red2", 10)
    m.box(-22, 34, 22, -2, 37, 39, "umbra_black2")                           # darts, on the back of the bench
    for k, c in enumerate(("ivory2", "red2", "ivory2", "atlas_green", "red2")):
        gx, gy, gz = m._grid()
        m.fill((np.hypot(gx + 12, gz - 30.5) < 8 - k * 1.7) & (gy >= 33) & (gy < 34), c)
    front(m, -11, -7, 31, 35, "ivory", proud=1)
    line3(m, (-14, 31, 28), (-13, 34, 29), "ochre", r=0.6)
    return m


def reel():
    """The reel. Four kilometres of cable, one brake, and a sign."""
    m = model(132, 108, 60)
    gx, gy, gz = m._grid()
    for x in (-60, 52):
        m.box(x, -30, 0, x + 8, 30, 14, "atlas_green2")
        for z in range(14, 30):
            k = 30 - (z - 14) * 1.4
            m.box(x, -k, z, x + 8, k, z + 1, "atlas_green")
    r = np.hypot(gy, gz - 10)
    m.fill((gx > -46) & (gx < 46) & (r < 36), "steel2")
    lay = np.mod(gx + 100, 5)
    ang = np.arctan2(gz - 10, gy)
    m.fill((gx > -46) & (gx < 46) & (r < 36) & (r > 33) & (lay < 1.4), "gunmetal2")
    m.fill((gx > -46) & (gx < 46) & (r < 36) & (r > 34) & (lay >= 2) & (np.mod(ang * 14 + gx, 3) < 1), "steel")
    m.fill((gx > 12) & (gx < 40) & (r < 39) & (r > 35) & (lay >= 1), "steel2")                         # a part layer, wound badly
    m.fill((gx > 12) & (gx < 40) & (r < 39) & (r > 37.6) & (lay >= 2) & (np.mod(ang * 14 + gx, 3) < 1), "steel")
    for x0, x1 in ((-52, -46), (46, 52)):
        m.fill((gx >= x0) & (gx < x1) & (r < 45), "opt_yellow2")
        m.fill((gx >= x0) & (gx < x1) & (r < 45) & (r > 41), "ochre")
        m.fill((gx >= x0) & (gx < x1) & (r < 38) & (r > 14) & (np.mod(np.degrees(ang), 45) < 20), "dark")
    m.box(-64, -44, 0, -52, -32, 22, "red2")                                  # the brake
    line3(m, (-58, -38, 22), (-58, -48, 38), "steel", r=1.2)
    m.ellipsoid((-58, -48, 39), (2.6, 2.6, 2.6), "red")
    line3(m, (26, -38, 14), (30, -52, 1), "steel2", r=1.8)
    return m


def heater():
    """The drum heater: six boots, socks on a string, a kettle on top."""
    m = model(88, 30, 44)
    rod(m, -24, 0, 11, 2, 24, "rusty")
    rod(m, -24, 0, 11.6, 8, 10, "bark2")
    rod(m, -24, 0, 11.6, 24, 26, "gunmetal")
    front(m, -30, -18, 10, 18, "ember", sink=1)
    for x in (-28, -24, -20):
        front(m, x, x + 1, 10, 18, "dark")
    line3(m, (-24, 8, 26), (-24, 12, 43), "gunmetal2", r=2.4)
    rod(m, -24, -1, 5, 26, 32, "blue2")
    rod(m, -24, -1, 1.4, 32, 34, "ivory")
    line3(m, (-12, 6, 34), (40, 6, 36), "ivory2", r=0.6)
    for i, c in enumerate(("red2", "ivory", "ochre", "atlas_green", "ivory", "blue2")):
        x = -8 + i * 8
        m.box(x, 5, 26, x + 4, 7, 35, c)
        m.box(x, 3, 26, x + 4, 7, 28, c)
    for i in range(6):
        x = -8 + i * 8
        m.box(x, -9, 0, x + 6, 2, 3, "dark")
        m.box(x, -3, 3, x + 6, 2, 11 - i % 3, ("bark", "rusty", "bark2")[i // 2])
    return m


def hook():
    """The tow hook, as tall as a man, chained down when it isn't pulling."""
    m = model(56, 96, 26)
    X, Y = K.xy(m)
    r = np.hypot(X, Y + 14)
    a = np.degrees(np.arctan2(Y + 14, X))
    q = (r < 22) & (r > 11) & ~((a > 20) & (a < 78))
    q |= (np.abs(X + 5) < 7) & (Y > 0) & (Y < 26)
    m.g[q, 2:12] = M["red2"]
    m.g[K.erode(q, 2), 12:14] = M["red"]
    m.g[q & (noise(m, 5) > 0.93), 11:14] = M["steel2"]
    e = np.hypot(X + 5, Y - 34)
    m.g[(e < 11) & (e > 5), 2:12] = M["steel2"]
    for k in range(9):
        x, y = -20 + k * 5.4, -36 + (k % 2) * 3
        ee = np.hypot((X - x) * (0.8 if k % 2 else 1.3), (Y - y) * (1.3 if k % 2 else 0.8))
        m.g[(ee < 3.6) & (ee > 1.4), 0:3] = M["steel"]
    for y in (-8, 14):
        m.box(-24, y, 0, 24, y + 3, 4, "bark2")
        m.box(-24, y, 13 if y > 0 else 4, 24, y + 3, 15 if y > 0 else 5, "ochre")
    return m


def tyres():
    """Fenders: old rover tyres on a rope, and a coil of the good line."""
    m = model(56, 88, 30)
    X, Y = K.xy(m)
    for x, y, n in ((-6, 22, 3), (8, -4, 2)):
        for k in range(n):
            r = np.hypot(X - x - k % 2 * 2, Y - y)
            m.g[(r < 16) & (r > 7), k * 8:k * 8 + 7] = M["dark"]
            m.g[(r < 15) & (r > 13) & (np.floor(np.degrees(np.arctan2(Y - y, X - x)) / 12) % 2 == 0), k * 8 + 6] = M["gunmetal2"]
            m.g[(r < 10) & (r > 7), k * 8 + 6] = M["gunmetal2"]
    r = np.hypot(X + 8, Y + 28)
    for k in range(4):
        m.g[(r < 13 - k % 2) & (r > 5), k * 3:k * 3 + 3] = M["fabric_oat" if k % 2 else "ter_sand"]
        m.g[(r < 13 - k % 2) & (r > 5) & (np.floor(r) % 3 == 0), k * 3 + 2] = M["wood_warm"]
    return m


# ================================================================ the Percheron


def percheron_deck():
    """Wide farm boards, swept every morning; straw; and in the hold a
    square of armour with a red line round it that nobody steps over."""
    d = small(7, 28, "wood_warm")
    br = d.area(0, 0, 7, 5)
    d.planks(br, ("wood_warm2", "wood_warm"), "bark", 12, "y", 5)
    n = grain(d, 8)
    hab = d.area(0, 5, 7, 9)
    d.planks(hab, ("wood_warm", "ter_sand", "wood_warm"), "bark", 13, "x", 15)
    e = np.maximum(np.abs(d.X - 5.5) / 1.35, np.abs(d.Y - 7.6) / 1.05)          # a hide on the porch side
    d.put(hab & (e + 0.1 * np.sin(np.arctan2(d.Y - 7.6, d.X - 5.5) * 6) < 0.92), "bark", 1)
    d.put(hab & blob(d, 5.1, 7.4, 0.5, 0.36), "ivory2")
    d.put(hab & blob(d, 6.1, 8.0, 0.36, 0.3), "ivory2")
    cr = d.area(0, 9, 7, 12)
    d.planks(cr, ("wood_warm2", "wood_warm2", "wood_warm"), "bark", 10, "x", 25)
    q = d.area(2.9, 9.9, 4.6, 11.7, 0.1)
    d.put(q, "red2", 1)
    d.put(q & (np.abs(np.mod(d.Y * 2.2, 1) - 0.5) + np.abs(np.mod(d.X * 2.2, 1) - 0.5) < 0.3), "ivory2")
    d.put(q & (np.abs(d.Y - 10.8) < 0.08), "corv_navy")
    ho = d.area(0, 12, 7, 28)
    d.put(ho, "hdeck2")
    d.plates(ho, (1.7, 5.3), (13.7, 17.6, 20.4, 23.4, 26.0), "dark", "hdeck")
    d.put(d.area(1.75, 13.75, 5.25, 17.55), "floor2")
    frame(d, 1.8, 13.8, 5.2, 17.5, 0.09, "red2")
    for y0, y1 in ((17.7, 28),):
        lane = d.area(2.1, y0, 4.9, y1)
        d.planks(lane, ("bark", "wood_warm2", "bark"), "bark2", 14, "x", 4)
    for x0 in (0.04, 5.04):
        frame(d, x0, 19.0, x0 + 1.92, 24.0, 0.06, "atlas_cream2")
    seed = ((d.Y > 24) & (n > 0.93 + (28 - d.Y) * 0.012)) | ((d.Y > 17.6) & (n > 0.988))
    straw = np.zeros_like(seed)                                                # stalks, not specks
    for k in range(5):
        a = np.roll(seed & (d.X * 7 % 2 < 1), (k, k // 2), (0, 1)) | np.roll(seed & (d.X * 7 % 2 >= 1), (k // 2, -k), (0, 1))
        straw |= a
    straw &= (d.Y > 17.6) & (d.h == 0)
    d.put(straw, "gold2")
    d.put((d.Y > 24.4) & (d.h == 0) & (n < 0.02), "ochre")
    d.wear(ho & (d.h == 0), "hdeck", 24, 3, 0.6)
    return d


def trestle():
    """Sunday dinner: a check cloth, a roast, benches made from a gate."""
    m = model(100, 78, 26)
    X, Y = K.xy(m)
    t = (np.abs(X) < 38) & (np.abs(Y - 1) < 13)
    for x in (-28, 24):
        m.box(x, -9, 0, x + 4, 12, 13, "bark")
    m.g[t, 13:16] = M["ivory"]
    m.g[t & ((np.floor((X + 90) / 4) % 2 == 0) ^ (np.floor((Y + 90) / 4) % 2 == 0)), 15] = M["red2"]
    m.g[t & (np.floor((X + 90) / 4) % 2 == 0) & (np.floor((Y + 90) / 4) % 2 == 0), 15] = M["fabric_rust"]
    front(m, -38, 38, 10, 14, "ivory")
    m.box(-9, -4, 16, 9, 7, 17, "steel2")
    m.ellipsoid((0, 1, 19), (6.4, 4, 3.4), "ochre2")
    m.ellipsoid((6, 1, 20), (2, 1.4, 1.4), "ivory2")
    for x, y in ((-27, 7), (-24, -6), (20, 8), (27, -5)):
        rod(m, x, y, 4.2, 16, 17, "ivory")
        rod(m, x, y, 2.8, 16, 18, "wood_warm2")
    rod(m, -14, 8, 2.6, 16, 22, "blue2")
    for x, z in ((-15, 24), (-13, 25), (-14, 23)):
        m.ellipsoid((x, 8, z), (1.4, 1.4, 1.4), "ter_flower" if x % 2 else "gold")
    mug(m, 14, -4, 16, "red2")
    mug(m, -17, 1, 16, "ivory")
    for y in (-26, 22):
        for x in (-30, 26):
            m.box(x, y + 1, 0, x + 4, y + 8, 7, "bark")
        for k in range(3):
            m.box(-36, y + k * 3.2, 7, 36, y + 2.6 + k * 3.2, 9, "wood_warm" if k % 2 else "wood_warm2")
    return m


def porch():
    """Two rocking chairs, a banjo and a lantern: the porch, moved indoors."""
    m = model(84, 78, 34)
    for x0, y0, c in ((-22, 6, "atlas_green"), (18, 0, "red2")):
        for x in (x0 - 9, x0 + 7):
            for y in range(-15, 16):
                z = int(y * y / 70)
                m.box(x, y0 + y, z, x + 2, y0 + y + 1, z + 2, "bark")
            m.box(x, y0 - 9, 4, x + 2, y0 - 7, 15, "wood_warm2")
            m.box(x, y0 - 10, 15, x + 2, y0 + 9, 17, "wood_warm")
        m.box(x0 - 8, y0 - 9, 8, x0 + 8, y0 + 8, 10, "wood_warm")
        cushion(m, x0 - 7, y0 - 8, x0 + 7, y0 + 6, 10, 13, c, r=2)
        m.box(x0 - 9, y0 + 8, 8, x0 + 9, y0 + 11, 31, "wood_warm")
        for x in range(int(x0) - 6, int(x0) + 7, 4):
            m.box(x, y0 + 7.4, 12, x + 1.6, y0 + 8, 28, "bark")
    m.box(-7, -14, 0, 3, -4, 9, "wood_warm2")
    rod(m, -2, -9, 3, 9, 11, "gunmetal")
    rod(m, -2, -9, 2.4, 11, 17, "lamp_amber")
    rod(m, -2, -9, 3, 17, 19, "gunmetal")
    X, Y = K.xy(m)
    b = np.hypot(X - 27, Y + 24)                                              # the banjo, set down
    m.g[b < 8, 0:4] = M["brass"]
    m.g[b < 6.6, 3] = M["ivory"]
    line3(m, (22, -20, 4), (0, -30, 4), "bark", r=1.2)
    m.box(-4, -33, 3, 1, -29, 5, "bark2")
    return m


def tack():
    """Tack on the wall for a horse she had as a girl: saddle, bridle, three
    rosettes, a horseshoe the right way up."""
    m = model(62, 20, 46)
    m.box(-29, 5, 0, 29, 8, 42, "ter_sand")
    for x in range(-28, 29, 8):
        front(m, x, x + 1, 1, 41, "bark")
    gx, gy, gz = m._grid()
    m.box(-25, -4, 14, -5, 5, 17, "bark")
    m.fill((np.abs(gx + 15) < 10) & (gz > 16) & (gz < 25 + 0.05 * (gx + 15) ** 2) & (gy > -6) & (gy < 5), "rusty")
    m.fill((np.abs(gx + 15) < 7) & (gz > 7) & (gz < 17) & (gy > -7) & (gy < -5), "rusty")
    front(m, -17, -12, 5, 8, "steel", proud=10)
    r = np.hypot(gx - 8, gz - 30)
    m.fill((r < 6.4) & (r > 3.8) & (gz > 27) & (gy > 3) & (gy < 5.4) | (np.abs(np.abs(gx - 8) - 4.8) < 1.3) & (gz > 23) & (gz < 30) & (gy > 3) & (gy < 5.4), "steel")
    line3(m, (18, 4, 36), (14, 3, 18), "bark2", r=0.8)
    line3(m, (18, 4, 36), (24, 3, 18), "bark2", r=0.8)
    line3(m, (14, 3, 18), (24, 3, 18), "bark2", r=0.8)
    for x, c in ((3, "red2"), (9, "blue2"), (15, "gold")):
        front(m, x - 2, x + 3, 12, 17, c, proud=1)
        front(m, x, x + 1, 14, 15, "ivory", proud=2)
        front(m, x - 1, x, 7, 12, c, proud=1)
        front(m, x + 1, x + 2, 7, 12, c, proud=1)
    return m


def cells():
    """It isn't cargo: eight cells in an armoured block, two lids slid back
    and the noses showing."""
    m = model(112, 122, 24)
    X, Y = K.xy(m)
    b = rr_mask(m, -48, -54, 48, 54, 4)
    m.g[b, 0:11] = M["atlas_green2"]
    m.g[K.erode(b, 2), 11:13] = M["gunmetal2"]
    m.g[shell(b), 9:12] = M["atlas_cream2"]
    for i in range(2):
        for j in range(4):
            x, y = -23 + i * 46, 39 - j * 26
            q = (np.abs(X - x) < 19) & (np.abs(Y - y) < 10.5)
            if (i, j) in ((0, 1), (1, 1), (1, 2)):
                m.g[q, 3:14] = 0
                m.g[q, 3] = M["dark"]
                for k in (-9.5, 9.5):
                    rod(m, x + k, y, 7.6, 3, 8, "ivory2")
                    rod(m, x + k, y, 6, 8, 11, "ivory2")
                    rod(m, x + k, y, 4.6, 11, 14, "red2")
                    rod(m, x + k, y, 2.4, 14, 16, "red")
            else:
                m.g[q, 13:15] = M["atlas_green"]
                m.g[q & (np.abs(np.abs(X - x) - 12) < 1), 15] = M["atlas_green2"]
                m.box(x - 4, y - 2, 15, x + 4, y + 2, 16, "steel2")
                m.g[(np.hypot(X - x - 15, Y - y - 7) < 1.6), 15] = M["teal_glow"]
    for s in (-1, 1):                                                        # the lids that slid
        m.box(min(s * 47, s * 55), -12, 11, max(s * 47, s * 55), 24, 14, "atlas_green")
        m.box(min(s * 47, s * 55), -12, 13, max(s * 47, s * 55), -9, 15, "steel2")
    front(m, -44, 44, 2, 5, "red2")
    return m


def bales():
    """Straw bales nobody has explained, a cat's saucer, a pitchfork."""
    m = model(60, 78, 30)
    n = noise(m, 6)
    h0 = [(-22, -4, 0, 8, 30, 14), (-20, -34, 0, 10, -8, 14), (-18, 2, 14, 8, 26, 26)]
    for x0, y0, z0, x1, y1, z1 in h0:
        m.box(x0, y0, z0, x1, y1, z1, "gold2")
    X, Y = K.xy(m)
    h = m.heights()
    for i, j in zip(*np.nonzero((h > 0) & (n > 0.6))):
        m.g[i, j, h[i, j] - 1] = M["ochre" if n[i, j] < 0.86 else "ivory2"]
    for y0, y1, z in ((-34, -8, 14), (2, 26, 26)):
        for y in (y0 + 6, y1 - 8):
            m.box(-22, y, z - 1, 10, y + 1.4, z + 1, "red2")
    rod(m, 20, -24, 4, 0, 2, "ivory")
    rod(m, 20, -24, 2.8, 1, 2.4, "helix_white")
    line3(m, (18, 28, 0), (14, 12, 28), "wood_warm", r=0.9)
    for k in (-3, 0, 3):
        line3(m, (18 + k, 28, 1), (18 + k, 32, 6), "steel2", r=0.6)
    return m


# ================================================================ the Quarryman


def quarryman_deck():
    """Offcuts. Every floor aboard is laid from the ends of somebody's
    order: marble, slate, and a mosaic of the first rock she cut."""
    d = small(9, 25, "ter_conc2")
    br = d.area(0, 0, 9, 5)
    d.put(br, "hdeck3")
    d.plates(br, (2.3, 4.5, 6.7), (3.6,), "hdeck2")
    hab = d.area(0, 5, 9, 9)
    rnd = np.random.RandomState(5)
    x = 0.0
    while x < 9:                                                              # crazy paving in strips
        w = rnd.choice((0.5, 0.65, 0.85))
        y = 5.0
        while y < 9:
            hgt = rnd.choice((0.4, 0.6, 0.9, 1.2))
            q = hab & d.area(x, y, x + w, y + hgt)
            d.put(q, rnd.choice(("ivory2", "ter_conc2", "hdeck3", "ter_sand", "ivory2", "fabric_sage")))
            y += hgt
        x += w
    edge = np.zeros_like(hab)
    edge[1:, :] |= d.c[1:, :] != d.c[:-1, :]
    edge[:, 1:] |= d.c[:, 1:] != d.c[:, :-1]
    d.put(hab & edge, "hdeck2")
    vein = np.abs(np.sin(d.X * 2.3 + np.sin(d.Y * 3.1) * 1.4 + d.Y)) < 0.03
    d.put(hab & vein & (d.c == M["ivory2"]), "hdeck3")
    c = np.hypot(d.X - 2.6, d.Y - 7.7)
    a = np.arctan2(d.Y - 7.7, d.X - 2.6)
    d.put(hab & (c < 1.95), "bark2")
    ring = np.floor(c * 5)
    d.put(hab & (c < 1.9) & (np.mod(a / 6.283 * (6 + ring * 7), 1) > 0.12) & (np.mod(c * 5, 1) > 0.14), "ochre")
    for k, mt in enumerate(("gold", "ochre", "rusty", "ochre", "teal2", "ivory", "teal2", "ivory", "rusty")):
        d.put(hab & (c < 1.9) & (ring == k) & (d.c == M["ochre"]), mt)
    wd = d.area(0, 9, 9, 15)
    n = grain(d, 4)
    d.put(wd, "floor3")
    d.plates(wd, (2.8, 6.2), (11.6, 13.6), "dark", "hdeck2")
    d.grate(d.area(1.0, 10.1, 6.0, 10.5), step=5)
    d.grate(d.area(1.0, 14.0, 6.0, 14.4), step=5)
    d.put(wd & (d.h == 0) & (n > 0.5 + np.hypot(d.X - 3.5, d.Y - 12.3) * 0.13), "ivory2")
    d.put(wd & (d.h == 0) & blob(d, 5.7, 11.0, 0.7, 0.25), "liq_puddle")
    d.put(wd & (d.h == 0) & blob(d, 1.6, 13.5, 0.6, 0.22), "liq_puddle")
    ho = d.area(0, 15, 9, 25)
    d.put(ho, "hdeck2")
    lane = d.area(3.1, 15, 5.9, 25)
    d.put(ho & ~lane, "opt_iron2")
    d.plates(ho & ~lane, (1.5, 7.5), (16.8, 20.1, 22.4), "dark", "hdeck")
    for y0 in np.arange(15, 25, 0.5):
        q = lane & d.area(3.1, y0, 5.9, y0 + 0.47)
        d.put(q, ("hdeck3", "ter_conc2", "hdeck3", "hdeck2")[int(y0 * 2) % 4])
    for x in (3.6, 5.4):                                                      # rails for the cart
        d.put(ho & (np.abs(d.X - x) < 0.05), "steel", 1)
    for x0 in (0.05, 6.05):
        frame(d, x0, 17.0, x0 + 2.9, 20.0, 0.07, "opt_yellow2")
    d.put((d.Y > 9.2) & (d.h == 0) & (n > 0.985), "ivory2")
    d.wear(ho & (d.h == 0), "hdeck", 24, 6, 0.5)
    hazard(d, d.area(3.0, 24.7, 6.0, 24.96), "opt_yellow")
    return d


def oven():
    """The oven: cut stone, a wood fire, and a loaf coming out."""
    m = model(72, 34, 50)
    gx, gy, gz = m._grid()
    body(m, OPT, -32, -9, 0, 32, 12, 16, "ter_conc2", "ivory2", r=0)
    n = noise(m, 3)
    for z in range(0, 15, 5):
        front(m, -32, 32, z, z + 1, "hdeck3")
        for x in range(-30 + (z // 5 % 2) * 6, 32, 12):
            front(m, x, x + 1, z, z + 5, "hdeck3")
    dome = (((gx + 8) / 22.0) ** 2 + ((gy - 3) / 11.0) ** 2 + ((gz - 16) / 21.0) ** 2 < 1) & (gz >= 16)
    m.fill(dome, "ter_sand")
    m.fill(dome & (np.mod(gx + gz * 2, 9) < 1), "ochre")
    mouth = (np.hypot(gx + 8, (gz - 16) * 0.9) < 9.6) & (gz >= 16) & (gy < 1)
    m.g[np.broadcast_to(mouth, m.g.shape)] = 0
    m.fill((np.hypot(gx + 8, (gz - 16) * 0.9) < 9.6) & (gz >= 16) & (gy >= 1) & (gy < 3), "ember")
    m.fill((np.hypot(gx + 11, (gz - 16) * 1.1) < 5) & (gz >= 16) & (gy >= 0) & (gy < 1), "lamp_amber")
    r = np.hypot(gx + 8, (gz - 16) * 0.9)
    m.fill((r >= 9.6) & (r < 12) & (gz >= 16) & (gy > -9) & (gy < -6), "rusty")
    m.box(-12, 4, 34, -4, 11, 49, "ter_conc2")
    m.box(17, -4, 16, 29, 4, 17, "wood_warm")
    m.ellipsoid((23, 0, 19), (5, 3, 2.6), "ochre2")
    line3(m, (30, -10, 1), (27, 4, 40), "wood_warm", r=0.8)
    for x in (18, 23, 28):
        front(m, x - 4, x, 3, 11, "bark")
        front(m, x - 3, x - 1, 5, 9, "wood_warm")
    return m


def stone_table():
    """The first slice off the best block, on two others; stone benches with
    sheepskins, because stone is cold."""
    m = model(116, 88, 26)
    X, Y = K.xy(m)
    for x in (-22, 14):
        m.box(x, -8, 0, x + 9, 12, 12, "hdeck3")
    a = np.arctan2((Y - 2) * 2, X)
    t = np.hypot(X, (Y - 2) * 2.05) < 38 + 2.4 * np.sin(a * 4) + 1.6 * np.sin(a * 9)
    m.g[t, 12:16] = M["ivory2"]
    m.g[t & (np.abs(np.sin(X * 0.13 + np.sin(Y * 0.21) * 1.6)) < 0.12), 15] = M["hdeck3"]
    m.g[t & (np.abs(np.sin(X * 0.07 - Y * 0.16 + 1)) < 0.06), 15] = M["gold2"]
    for x, y in ((-22, 7), (-20, -7), (19, 8), (24, -4)):
        rod(m, x, y, 4, 16, 17, "teal2")
        rod(m, x, y, 2.8, 16, 18, "ochre2")
    m.box(-7, -3, 16, 9, 5, 17, "wood_warm")
    m.ellipsoid((-1, 1, 18.6), (5, 2.8, 2.4), "ochre2")
    m.box(6, -1, 17, 8, 4, 19, "ivory")
    mug(m, -11, 8, 16, "rusty")
    mug(m, 12, -8, 16, "ivory")
    for y, c in ((-30, "ivory"), (28, "fabric_oat")):
        m.box(-31, y - 6, 0, 31, y + 6, 8, "hdeck3")
        m.box(-31, y - 6, 7, 31, y + 6, 8, "ter_conc2")
        q = ((X + (9 if y < 0 else -12)) / 14.0) ** 2 + ((Y - y) / 8.0) ** 2 + 0.18 * np.sin(X * 1.1 + Y) < 1
        m.g[q, 8:10] = M[c]
    return m


def saw():
    """A block the size of a truck under two laser arms, half of it already
    sliced like bread; the cut still glows."""
    m = model(164, 124, 60)
    gx, gy, gz = m._grid()
    X, Y = K.xy(m)
    m.box(-66, -46, 0, 66, 46, 5, "opt_iron2")
    for i in range(-66, 66, 6):
        front(m, i, i + 3, 1, 4, "opt_yellow")
    n = noise(m, 9)
    blk = (gx > -8) & (gx < 58) & (np.abs(gy) < 36 + 2 * np.sin(gx * 0.3)) & (gz >= 5) & (gz < 33 + np.sin(gx * 0.21) * 2 + np.sin(gy * 0.17) * 2)
    m.fill(blk, "ter_sand")
    m.fill(blk & (np.mod(gz * 1.0 + gx * 0.2 + np.sin(gy * 0.1) * 3, 11) < 2), "ochre")
    m.fill(blk & (np.mod(gx * 0.6 - gy * 0.8 + gz * 0.4, 37) < 1.6), "ivory")
    h = m.heights()
    for i, j in zip(*np.nonzero((X > -8) & (X < 58) & (h > 20) & (n > 0.72))):
        m.g[i, j, h[i, j] - 1] = M["ivory2" if n[i, j] > 0.88 else "ochre"]
    for k, x in enumerate((-16, -26, -36, -47, -58)):                        # slices, leaning more each time
        for z in range(5, 32):
            s = (z - 5) * 0.05 * k
            m.box(x - s, -34, z, x - s + 4, 34, z + 1, "ivory" if (z + k) % 9 else "ochre")
    m.fill((gx > -10) & (gx <= -7) & (np.abs(gy) < 35) & (gz >= 30) & (gz < 34), "ember")
    m.fill((gx > -10) & (gx <= -8) & (np.abs(gy) < 34) & (gz >= 5) & (gz < 30), "lamp_amber")
    for y, s in ((52, 1), (-52, -1)):                                        # the arms
        rod(m, 2, y, 9, 0, 10, "opt_yellow2")
        rod(m, 2, y, 6, 10, 36, "opt_iron")
        line3(m, (2, y, 36), (-6, y - s * 24, 48), "opt_yellow2", r=4)
        line3(m, (-6, y - s * 24, 48), (-9, y - s * 34, 42), "opt_yellow", r=3)
        m.ellipsoid((-6, y - s * 24, 48), (5, 5, 5), "opt_iron")
        line3(m, (-9, y - s * 34, 41), (-9, y - s * 35, 35), "ember", r=0.9)
    return m


def slices():
    """Slabs on edge in a rack, sorted by who will cry when they break."""
    m = model(56, 142, 42)
    m.box(-22, -66, 0, 20, 66, 4, "bark2")
    rnd = np.random.RandomState(6)
    cols = (("ivory", "hdeck3"), ("oru_lilac", "ivory"), ("atlas_green", "ivory2"), ("ter_sand", "ochre"), ("teal2", "gold2"), ("fabric_rust", "ivory2"), ("umbra_black2", "gold"))
    for b in range(3):
        y0 = -62 + b * 43
        m.box(-22, y0 - 2, 4, 20, y0, 24, "bark")
        for k in range(5):
            a, v = cols[(b * 3 + k) % 7]
            hgt = 34 - rnd.randint(0, 9)
            y = y0 + 4 + k * 7
            m.box(-18 + rnd.randint(0, 4), y, 4, 17 - rnd.randint(0, 5), y + 4, hgt, a)
            for z in range(6, hgt, 5):
                x = -14 + (z * 7 + k * 5) % 24
                m.box(x, y, z, x + 6, y + 4, z + 1.4, v)
            m.box(-10 + k * 3, y, hgt - 1, -4 + k * 3, y + 4, hgt, v)
    return m


def cart():
    """The rail cart with the day's rubble and a radio."""
    m = model(72, 84, 34)
    for x in (-25, 21):
        for y in (-22, 18):
            m.cylinder((x, y, 5), 5, 4, "x", "dark")
    m.box(-26, -32, 6, 26, 32, 22, "opt_yellow2")
    m.box(-23, -29, 9, 23, 29, 22, 0)
    m.box(-23, -29, 8, 23, 29, 10, "opt_iron")
    rnd = np.random.RandomState(3)
    for k in range(34):
        x, y, s = rnd.uniform(-18, 18), rnd.uniform(-24, 24), rnd.uniform(3, 7)
        m.box(x - s, y - s * 0.8, 10, min(22, x + s), y + s * 0.8, 17 + rnd.randint(0, 9), ("ter_sand", "ivory2", "ochre", "hdeck3", "ivory")[k % 5])
    m.box(-28, -34, 20, 28, -32, 23, "opt_yellow")
    m.box(-28, 32, 20, 28, 34, 23, "opt_yellow")
    m.box(-28, -34, 20, -26, 34, 23, "opt_yellow")
    m.box(26, -34, 20, 28, 34, 23, "opt_yellow")
    front(m, -10, 10, 10, 17, "dark")
    return m


# ================================================================ the Mattock


def mattock_deck():
    """Armour plate with a lodge room in the middle of it: black and red
    tiles, polished on Fridays."""
    d = small(7, 26, "floor3")
    br = d.area(0, 0, 7, 5)
    d.put(br, "floor3")
    tread(d, br, "hdeck2")
    hab = d.area(0, 5, 7, 9)
    d.put(hab, "red2")
    k = 0.5
    u, v = np.mod(d.X + d.Y, 2 * k) - k, np.mod(d.X - d.Y, 2 * k) - k
    d.put(hab & ((u > 0) ^ (v > 0)), "umbra_black2")
    d.put(hab & ((np.abs(u) < 0.025) | (np.abs(v) < 0.025) | (np.abs(np.abs(u) - k) < 0.025) | (np.abs(np.abs(v) - k) < 0.025)), "ochre2")
    frame(d, 0.0, 6.2, 7.0, 9.0, 0.09, "ochre2")
    n = grain(d, 7)
    wd = d.area(0, 9, 7, 16)
    d.put(wd, "hdeck2")
    d.plates(wd, (1.85, 4.15), (11.2, 13.5), "dark", "hdeck")
    d.put(d.area(1.9, 10.7, 4.1, 15.8), "floor2")
    for x in (2.25, 3.75):
        d.put(d.area(x - 0.05, 10.7, x + 0.05, 15.8), "steel", 1)
    frame(d, 1.9, 10.7, 4.1, 15.8, 0.08, "red2")
    ba = d.area(4.6, 10.6, 7, 14.7)
    d.planks(ba, ("wood_warm2", "wood_warm"), "bark", 8, "x", 6)
    d.put(d.area(4.5, 10.5, 7, 10.6) | d.area(4.5, 10.5, 4.6, 14.8) | d.area(4.5, 14.7, 7, 14.8), "brass", 1)
    ho = d.area(0, 16, 7, 26)
    d.put(ho, "floor3")
    d.plates(ho, (2.05, 4.95), (17.7, 21.1, 23.4), "dark", "hdeck2")
    q = d.area(2.05, 16, 4.95, 26)
    d.put(q, "opt_iron2")
    tread(d, q, "hdeck2")
    d.put(d.area(2.2, 21.55, 4.85, 22.35), "dark")
    d.text("LODGE 12", 2.35, 21.8, 2, "opt_yellow")
    for x0 in (0.04, 5.04):
        frame(d, x0, 18.0, x0 + 1.92, 21.0, 0.06, "opt_yellow2")
    d.put((d.Y > 9) & (d.h == 0) & (n > 0.97), "soot")
    d.wear(ho & (d.h == 0), "rust_streak", 18, 3, 0.5)
    hazard(d, d.area(2.05, 25.7, 4.95, 25.96), "opt_yellow")
    return d


def snap():
    """Snap time: tins, flasks and a carbide lamp on a table made from a
    winding wheel."""
    m = model(100, 84, 26)
    X, Y = K.xy(m)
    r = np.hypot(X, (Y - 1) * 1.05)
    a = np.degrees(np.arctan2(Y - 1, X))
    rod(m, 0, 1, 6, 0, 13, "opt_iron")
    m.g[(r < 27) & (r > 22), 13:17] = M["opt_iron"]
    m.g[(r < 27) & (r > 25), 16] = M["steel2"]
    m.g[(r < 23) & (np.mod(a, 45) < 7 + 60 / np.maximum(r, 4)), 13:16] = M["opt_iron"]
    m.g[r < 6, 13:17] = M["red2"]
    m.g[(r < 25) & (r > 6), 16] = np.where(m.g[(r < 25) & (r > 6), 15] > 0, M["steel2"], M["glass"])
    rod(m, 0, 1, 2.4, 17, 21, "brass")
    rod(m, 0, 1, 1.4, 21, 24, "lamp_amber")
    for x, y, c in ((-16, 6, "steel"), (13, 10, "red2"), (15, -9, "steel")):
        m.box(x - 5, y - 3, 17, x + 5, y + 3, 21, c)
        m.box(x - 4, y - 2, 21, x + 4, y + 2, 22, "wood_warm")
    for x, y, c in ((-9, -13, "teal2"), (4, 17, "red2"), (-14, -5, "ivory")):
        rod(m, x, y, 2.2, 17, 24 if c != "ivory" else 21, c)
    for x, y, c in ((-39, -2, "umbra_black"), (39, 3, "umbra_black"), (-8, 34, "red2"), (10, -32, "red2")):
        m.box(x - 7, y - 6, 0, x + 7, y + 6, 8, "wood_warm2")
        cushion(m, x - 7, y - 6, x + 7, y + 6, 8, 11, c, r=2)
    return m


def lance():
    """The lance on its slide, run in: a barrel of glass rings and copper,
    cheeks of armour, and tallies chalked on it. Not all of them are rock."""
    m = model(66, 162, 48)
    gx, gy, gz = m._grid()
    for x in (-26, 18):
        m.box(x, -72, 0, x + 8, 74, 6, "opt_iron2")
    for y in (-60, -10, 40):
        m.box(-22, y, 4, 22, y + 14, 10, "opt_iron")
    r = np.hypot(gx, gz - 24)
    m.fill((r < 13) & (gy > -74) & (gy < 10), "opt_yellow2")
    m.fill((r < 13) & (gy > -74) & (gy < 10) & (np.mod(gy + 90, 14) < 2), "opt_iron")
    m.fill((r < 8) & (gy >= 10) & (gy < 76), "gunmetal")
    for k in range(6):
        y = 14 + k * 9
        m.fill((r < 12.6) & (gy > y) & (gy < y + 4), "copper")
        m.fill((r < 11) & (gy >= y + 4) & (gy < y + 6), "red")
    m.fill((r < 5) & (gy >= 74) & (gy < 78), "lamp_red")
    for s in (-1, 1):
        q = (np.abs(gx - s * 19) < 4) & (gy > -52) & (gy < 34) & (gz > 6) & (gz < 34 - np.abs(gy + 9) * 0.22)
        m.fill(q, "opt_iron")
        m.fill(q & (gz > 31 - np.abs(gy + 9) * 0.22), "opt_yellow2")
        m.fill(q & (np.mod(gy + gz, 16) < 3) & (gy < -30), "hazard_k")
    for k in range(9):                                                        # tallies
        m.fill((gx > -6 + k % 5 * 2.6) & (gx < -5 + k % 5 * 2.6) & (r < 13.4) & (gz > 34) & (gy > -30 - k // 5 * 12) & (gy < -23 - k // 5 * 12), "ivory")
    m.box(-10, -80, 12, 10, -73, 36, "gunmetal2")
    line3(m, (6, -78, 12), (24, -66, 2), "dark", r=1.8)
    line3(m, (-6, -78, 12), (-24, -60, 2), "red2", r=1.4)
    return m


def band():
    """The lodge band's corner: the big drum with her name on it, a tuba, a
    cornet on its chair, the banner that won at Gilt Hollow."""
    m = model(76, 126, 54)
    gx, gy, gz = m._grid()
    X, Y = K.xy(m)
    m.box(-34, 52, 0, -31, 55, 50, "brass")
    m.box(31, 52, 0, 34, 55, 50, "brass")
    m.box(-33, 53, 46, 33, 55, 49, "brass")
    m.box(-28, 53, 12, 28, 55, 46, "red2")
    front_y = (gy >= 52) & (gy < 53)
    m.fill(front_y & (np.abs(gx) < 28) & (gz > 11) & (gz < 46) & ((np.abs(np.abs(gx) - 25) < 1) | (np.abs(gz - 43) < 1) | (np.abs(gz - 14) < 1)), "gold")
    m.fill(front_y & (np.hypot(gx, gz - 30) < 9), "corv_navy")
    m.fill(front_y & (np.abs(np.abs(gx) - np.abs(gz - 30)) < 1.6) & (np.hypot(gx, gz - 30) < 7.6), "gold")
    for x in range(-26, 27, 4):
        m.box(x, 53, 8, x + 2, 55, 12, "gold")
    r = np.hypot(gx + 9, gz - 19)                                             # the drum, on its side facing you
    d = (r < 18) & (gy > 14) & (gy < 32)
    m.fill(d, "red2")
    m.fill(d & (r > 15.6) & ((gy < 17) | (gy > 29)), "brass")
    m.fill((r < 15.6) & (gy > 13) & (gy < 15), "ivory")
    m.fill((r < 9) & (r > 7) & (gy > 12.6) & (gy < 14), "red2")
    face = (r < 6.4) & (gy > 12.6) & (gy < 14)
    m.fill(face & (np.abs(np.abs(gx + 9) - np.abs(gz - 19)) < 1.3), "bark2")   # two picks, crossed
    m.fill(face & (gz > 22) & (np.abs(np.hypot(gx + 9, gz - 15) - 8) < 1.2), "bark2")
    tb = np.hypot(X - 20, Y + 2)                                              # tuba, bell up
    m.g[tb < 5, 0:14] = M["brass"]
    for z in range(14, 28):
        k = 4 + (z - 14) ** 2 / 24.0
        rod(m, 20, -2, k, z, z + 1, "gold2" if z < 26 else "gold")
    rod(m, 20, -2, 7, 24, 28, "bark2")
    e = np.abs(np.hypot(gx - 20, (gz - 13) * 0.9) - 10)
    m.fill((e < 2.4) & (np.abs(gy + 8) < 2.4), "brass")
    m.box(-22, -36, 0, -6, -20, 9, "wood_warm2")                              # chair and cornet
    m.box(-22, -21, 9, -6, -18, 26, "wood_warm2")
    line3(m, (-20, -28, 11), (-8, -28, 11), "gold", r=1.2)
    rod(m, -8, -28, 3, 10, 13, "gold")
    rod(m, 14, -40, 5, 0, 1.6, "dark")
    line3(m, (14, -40, 1), (14, -38, 24), "gunmetal2", r=0.8)
    m.box(7, -39, 22, 22, -36, 32, "gunmetal2")
    front(m, 8, 21, 23, 31, "ivory")
    for z in (25, 28):
        front(m, 9, 20, z, z + 0.9, "dark", proud=1)
    return m


def canary():
    """Lamps on a rail, brass checks on a board, and the canary, retired."""
    m = model(48, 118, 44)
    m.box(-20, -54, 0, 8, 54, 14, "wood_warm2")
    m.box(-21, -55, 14, 9, 55, 16, "wood_warm")
    for k in range(6):
        y = -46 + k * 9
        rod(m, -8, y, 3.4, 16, 19, "brass")
        rod(m, -8, y, 2.4, 19, 24, "lamp_amber" if k in (1, 4) else "glass")
        rod(m, -8, y, 3.2, 24, 26, "brass")
    rod(m, -5, 26, 11, 16, 18, "brass")
    X, Y = K.xy(m)
    r = np.hypot(X + 5, Y - 26)
    a = np.degrees(np.arctan2(Y - 26, X + 5))
    m.g[(np.abs(r - 10) < 1) & (np.mod(a, 24) < 7), 18:32] = M["brass"]
    for z in range(32, 38):
        k = 10 * np.sqrt(max(0, 1 - ((z - 32) / 6.0) ** 2))
        m.g[(np.abs(r - k) < 1.2) & (np.mod(a, 24) < 7), z] = M["brass"]
    m.ellipsoid((-5, 25, 24), (3.4, 4.6, 3.6), "gold")
    m.ellipsoid((-5, 21, 27), (2.4, 2.4, 2.4), "gold")
    m.box(-6, 17.6, 26, -4, 19.4, 27, "orange2")
    m.box(-12, 43, 16, 4, 52, 20, "red2")
    for k in range(5):
        rod(m, 1, -46 + k * 7, 1.6, 16, 17, "gold")
    return m


PIECES = {
    "bullock": {"snug": snug, "reel": reel, "heater": heater, "hook": hook, "tyres": tyres,
                "cot_a": lambda: cot(ATL, "bark", "ivory2", "corv_navy", "ivory2", None, 5),
                "cot_b": lambda: cot(ATL, "bark", "fabric_oat", "red2", "ochre", book, 9)},
    "percheron": {"trestle": trestle, "porch": porch, "tack": tack, "cells": cells, "bales": bales,
                  "cot_a": lambda: cot(ATL, "wood_warm", "ivory", "blue2", "ivory", bear, 6),
                  "cot_b": lambda: cot(ATL, "wood_warm", "ivory", "atlas_green", "red2", None, 10)},
    "quarryman": {"oven": oven, "table": stone_table, "saw": saw, "slices": slices, "cart": cart,
                  "cot_a": lambda: cot(OPT, "hdeck3", "ivory", "rusty", "ochre", book, 6),
                  "cot_b": lambda: cot(OPT, "hdeck3", "ivory2", "teal2", "ivory", None, 9)},
    "mattock": {"snap": snap, "lance": lance, "band": band, "canary": canary,
                "cot_a": lambda: cot(OPT, "opt_iron", "ivory2", "red2", "umbra_black2", None, 4),
                "cot_b": lambda: cot(OPT, "opt_iron", "ivory2", "olive2", "ochre", bear, 8)},
}
DECKS = {"bullock": bullock_deck, "percheron": percheron_deck, "quarryman": quarryman_deck, "mattock": mattock_deck}
