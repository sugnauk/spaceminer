"""Galaxy at Large: the hand-drawn decks of Umbra's five medium bombers and
spy planes (vx_sk_<ship>_*). Same rules as ship_decks.py, which builds them;
plans in godot/src/stations/ship_decks_night.gd. Stealth hulls have no
galley to cook in, so each has a counter with something hot on it (brew).

| Ship | What she is | Her own pieces |
|---|---|---|
| nightjar | a pirate radio station | booth, records, sofa, drum, mast, amps, rack |
| blackcap | a photographer's darkroom | table, prints, enlarger, camera, film, needle |
| hawkmoth | a night garden kept for moths | bower, moonlamp, beds, pond, eggs, cases |
| duskwing | a campsite, indoors | fire, tent_a, tent_b, canoe, bay_a, bay_b, bay_c, line |
| strix | a model maker's den, for planning raids in small | village, paints, kits, owls, shelf |
"""

from ship_decks import K, M, S, cushion, front, line3, model, np, rod, rr_mask
from ship_decks_medium import bear, book, bush, cot, frame, mug
from ship_decks_quiet import counter
from ship_decks_small import blob, grain, hazard, small, tread

UMB = S["umb"]


# ================================================================ the Nightjar


def nightjar_deck():
    """Carpet off a theatre floor, cables taped down in the way of
    everything, and the show's name where the bombs go out."""
    d = small(17, 21, "umbra_black2")
    br = d.area(0, 0, 17, 5)
    d.plates(br, (4.5, 8.5, 12.5), (3.4,), "umbra_black", "war_gun2")
    hab = d.area(0, 5, 17, 10)
    d.planks(hab, ("bark", "bark2", "bark2"), "umbra_black", 10, "x", 7)
    q = d.area(2.3, 6.1, 7.7, 9.6, 0.25)
    d.put(q, "umbra_violet", 1)
    e = np.hypot(d.X - 4.7, (d.Y - 9.9) * 1.1)
    for k, c in ((2.9, "neon_pink2"), (2.4, "ochre2"), (1.9, "oru_lilac"), (1.4, "red_dark")):
        d.put(q & (e < k), c, 1)
        d.put(q & (e < k - 0.28), "umbra_violet", 1)
    q = np.hypot((d.X - 12.5) / 2.4, (d.Y - 8.05) / 1.55) < 1
    d.put(q, "red_dark", 1)
    d.put(q & (np.hypot((d.X - 12.5) / 2.4, (d.Y - 8.05) / 1.55) > 0.93), "ochre2")
    d.put(q & (np.abs(np.sin(d.X * 4.4 + np.sin(d.Y * 5) * 1.6) * np.sin(d.Y * 6)) > 0.93), "ochre2")
    wd = d.area(0, 10, 17, 17)
    d.put(wd, "war_gun2")
    d.plates(wd, (4.6, 12.6), (13.4,), "umbra_black2", "hdeck")
    q = d.area(1.7, 11.5, 4.5, 16.2, 0.2)                                       # the crew's end: a long striped runner
    d.put(q, "umbra_violet", 1)
    for k, c in enumerate(("oru_lilac", "ochre2", "neon_pink2", "umbra_black", "oru_lilac", "fabric_rust")):
        d.put(q & (np.abs(d.Y - 12.0 - k * 0.74 - 0.12 * np.sin(d.X * 2.4)) < 0.16), c, 1)
    q = d.area(13.1, 11.9, 16.6, 15.2, 0.3)
    d.put(q, "umbra_black2")
    d.put(q & (np.mod(d.X * 4, 1) < 0.2), "war_gun2")
    d.put(q & ~d.area(13.2, 12.0, 16.5, 15.1, 0.25), "ochre2")
    c = np.hypot(d.X - 8.5, d.Y - 13.7)
    d.put(wd & (c < 2.85), "umbra_black")
    d.put(wd & (c < 2.85) & (c > 2.7), "umbra_violet")
    for k in range(12):
        t = np.radians(k * 30 + 9)
        d.put(np.hypot(d.X - 8.5 - 2.5 * np.cos(t), d.Y - 13.7 - 2.5 * np.sin(t)) < 0.09, "ochre2")
    for pts, col in ((((6.3, 8.3), (7.6, 8.7), (7.9, 9.9), (8.1, 10.4), (6.9, 11.6)), "umbra_black"), (((6.4, 7.9), (7.9, 8.5), (8.2, 9.9)), "neon_pink2")):
        for p0, p1 in zip(pts, pts[1:]):
            d.put(d.line(p0[0], p0[1], p1[0], p1[1], 0.045), col, 1)
    for x, y in ((7.0, 8.5), (7.75, 9.4)):
        d.put(d.area(x - 0.14, y - 0.2, x + 0.2, y + 0.16), "ivory2", 1)
    ho = d.area(0, 17, 17, 21)
    d.put(ho, "hdeck2")
    d.plates(ho, (6.05, 10.95), (19.0,), "dark", "hdeck")
    d.text("NIGHTRADIO", 6.65, 18.4, 2, "oru_lilac")
    for x0 in (4.04, 11.04):
        frame(d, x0, 18.0, x0 + 1.92, 20.0, 0.06, "umbra_violet")
    hazard(d, d.area(7.0, 20.7, 10.0, 20.96), "ivory2")
    d.outline([(0, 2, 5), (2, 5, 4), (5, 10, 2), (17, 21, 4)])
    d.wear(ho & (d.h == 0), "hdeck", 16, 3, 0.4)
    return d


def booth():
    """The desk she goes out from: two decks, a mixer with every light up, a
    microphone on an arm, and a sign that says to be quiet."""
    m = model(132, 60, 44)
    X, Y = K.xy(m)
    t = (np.abs(X) < 60) & (Y > -8 - (np.abs(X) / 60.0) ** 2 * 16) & (Y < 15 - (np.abs(X) / 60.0) ** 2 * 14)
    m.g[t, 0:14] = M["umbra_black"]
    m.g[t, 14:16] = M["bark"]
    m.g[t & ~K.erode(t, 1), 15] = M["umbra_violet"]
    for x in (-34, 30):                                                       # turntables
        y = -5
        m.box(x - 11, y - 8, 16, x + 12, y + 9, 18, "gunmetal2")
        rod(m, x - 1, y, 7.4, 18, 19, "umbra_black2")
        rod(m, x - 1, y, 5, 18, 19, "war_gun2")
        rod(m, x - 1, y, 2.4, 18, 20, "neon_pink" if x < 0 else "ochre")
        line3(m, (x + 9, y + 6, 20), (x + 3, y - 3, 20), "steel", r=0.7)
    m.box(-15, -7, 16, 14, 10, 19, "gunmetal2")
    rnd = np.random.RandomState(4)
    for i in range(9):
        x = -13 + i * 3
        m.box(x, -5, 19, x + 1, 3, 20, "dark")
        m.box(x - 0.5, -4 + rnd.randint(6), 19, x + 1.5, -2 + rnd.randint(6), 21, "ivory2")
        m.box(x, 5, 19, x + 1, 8, 20, ("teal_glow", "gold", "neon_red2")[rnd.randint(3)])
    line3(m, (18, 8, 16), (20, 4, 34), "steel2", r=0.9)
    line3(m, (20, 4, 34), (4, -8, 33), "steel2", r=0.9)
    m.ellipsoid((3, -9, 31), (3, 3, 4), "umbra_black2")
    m.ellipsoid((3, -9, 34), (2.4, 2.4, 1.4), "steel")
    m.box(-56, 3, 14, -48, 9, 28, "umbra_black2")
    front(m, -55, -49, 17, 26, "war_gun2")
    m.box(47, -4, 16, 55, 4, 22, "red2")
    m.box(48, -5, 17, 54, -3, 21, "ivory")
    mug(m, -20, -10, 16, "ochre2")
    cushion(m, -7, 17, 7, 29, 8, 12, "umbra_violet", r=4)                      # the presenter's chair
    rod(m, 0, 23, 2, 0, 8, "steel2")
    return m


def records():
    """Four thousand records, in an order only one person knows."""
    m = model(130, 26, 54)
    m.box(-62, -3, 0, 62, 10, 50, "bark2")
    rnd = np.random.RandomState(21)
    cols = ("red2", "ivory2", "teal2", "ochre2", "umbra_violet", "war_gun2", "oru_lilac", "fabric_rust", "neon_pink2", "corv_navy")
    for r in range(4):
        z = 2 + r * 12
        for c in range(6):
            x0 = -60 + c * 20.3
            front(m, x0, x0 + 18, z, z + 10, "dark")
            if (r, c) == (1, 3):                                              # a radio lives here
                front(m, x0 + 2, x0 + 16, z + 1, z + 9, "wood_warm", proud=2)
                front(m, x0 + 10, x0 + 14, z + 3, z + 7, "lamp_amber", proud=3)
                continue
            x = x0
            while x < x0 + 17:
                w = rnd.randint(1, 3)
                if rnd.rand() < 0.93:
                    front(m, x, x + w, z, z + rnd.randint(8, 10), cols[rnd.randint(len(cols))], proud=1)
                x += w
    for x, c in ((-48, "neon_pink2"), (-8, "ochre2"), (30, "teal2")):          # sleeves shown off on top
        m.box(x, 2, 50, x + 11, 4, 54, c)
    front(m, 41, 53, 27, 39, "red2", proud=3)
    front(m, 44, 50, 30, 36, "umbra_black", proud=4)
    return m


def sofa():
    """The long sofa where the guests sit, more patched than not; a crate of
    singles for a table."""
    m = model(136, 84, 28)
    m.box(-54, 16, 0, 54, 38, 8, "umbra_black")
    for i, (c, w) in enumerate((("fabric_rust", 34), ("fabric_rust", 34), ("ochre2", 34))):
        cushion(m, -53 + i * 35.6, 15, -53 + i * 35.6 + w, 32, 8, 13, c, r=3)
    cushion(m, -56, 31, 56, 40, 8, 23, "fabric_rust", r=3)
    cushion(m, -58, 14, -51, 38, 6, 18, "fabric_rust", r=3)
    cushion(m, 51, 14, 58, 38, 6, 18, "fabric_rust", r=3)
    m.box(-40, 30, 20, -28, 32, 23, "teal2")
    cushion(m, 26, 22, 39, 31, 13, 19, "umbra_violet", r=3)
    cushion(m, -48, 20, -36, 30, 13, 17, "oru_lilac", r=3)
    m.box(-22, -20, 0, 18, 0, 13, "wood_warm2")
    m.box(-21, -19, 13, 17, -1, 14, "bark2")
    rnd = np.random.RandomState(6)
    for x in range(-19, 2):
        m.box(x, -17, 12, x + 1, -3, 14 + rnd.randint(3), ("red2", "ivory2", "teal2", "ochre2", "oru_lilac")[rnd.randint(5)])
    m.box(3, -18, 14, 17, -2, 15, "ivory2")
    mug(m, 7, -7, 15, "red2")
    mug(m, 13, -13, 15, "teal2")
    cushion(m, 36, -26, 52, -10, 0, 9, "umbra_violet", r=6)                    # a pouffe
    cushion(m, 40, -22, 48, -14, 9, 10, "ochre2", r=3)
    line3(m, (-44, -16, 0), (-40, -10, 1), "ochre2", r=1)                       # a guitar on its back
    m.ellipsoid((-42, -20, 2), (8, 7, 3), "wood_warm")
    m.ellipsoid((-37, -10, 2), (6, 5, 3), "wood_warm")
    rod(m, -39, -14, 2.4, 4, 5.4, "dark")
    line3(m, (-34, -5, 4), (-26, 9, 4), "bark2", r=1.1)
    return m


def drum():
    """The bomb bay: eight on a carousel, like records in a changer. Each
    has a track name chalked on it."""
    m = model(118, 118, 36)
    X, Y = K.xy(m)
    r, a = np.hypot(X, Y), np.degrees(np.arctan2(Y, X))
    m.g[(r < 56) & (r > 51), 0:5] = M["umbra_black"]
    m.g[(r < 56) & (r > 54.6), 4] = M["umbra_violet"]
    m.g[(r < 16), 0:15] = M["gunmetal2"]
    m.g[(r < 16) & (r > 14), 14] = M["umbra_violet"]
    gx, gy, gz = m._grid()
    for k in range(8):
        t = np.radians(k * 45 + 22)
        c, s = np.cos(t), np.sin(t)
        u, v = gx * c + gy * s, -gx * s + gy * c
        w = np.where(u > 38, 7 * np.sqrt(np.clip((50 - u) / 12.0, 0, 1)), 7)
        q = np.hypot(v, gz - 11)
        if k == 5:                                                            # one gone, its cradle open
            m.fill((np.abs(v) < 8) & (u > 18) & (u < 48) & (gz < 3), "gunmetal2")
            m.fill((np.abs(v) > 6) & (np.abs(v) < 8) & (u > 18) & (u < 48) & (gz < 9) & (np.mod(u, 14) < 4), "ochre2")
            continue
        m.fill((q < w) & (u > 17) & (u < 50), "war_gun")
        m.fill((q < w + 0.4) & (u > 34) & (u < 37), ("neon_pink2", "ochre2", "umbra_violet", "ivory2")[k % 4])
        m.fill((q < w) & (u > 44), "umbra_black2")
        m.fill((np.abs(v) < 5) & (gz > 16.6) & (u > 23) & (u < 31) & (np.mod(u, 3) < 1) & (q < w + 0.8), "ivory2")
    rod(m, 0, 0, 9, 15, 22, "steel2")
    rod(m, 0, 0, 5, 22, 26, "umbra_violet")
    rod(m, 0, 0, 2.6, 26, 28, "neon_pink")
    return m


def mast():
    """The transmitter: valves as big as jars, warm enough to dry socks on.
    Two are drying."""
    m = model(70, 78, 58)
    m.box(-28, -16, 0, 28, 30, 20, "umbra_black")
    m.box(-28, -16, 18, 28, 30, 20, "gunmetal2")
    front(m, -24, 0, 5, 15, "war_gun2")
    for x in (-20, -11):
        front(m, x, x + 7, 7, 13, "ivory2", proud=1)
        line3(m, (x + 3, -19, 8), (x + 5, -19, 12), "red", r=0.5)
    for i, x in enumerate((6, 12, 18, 24)):
        front(m, x, x + 2, 9, 11, ("teal_glow", "gold", "neon_red2", "teal_glow")[i], proud=1)
    for x, y, h in ((-17, -4, 17), (0, 2, 21), (17, -4, 15), (-13, 18, 20), (14, 20, 18)):
        rod(m, x, y, 6, 20, 23, "brass")
        rod(m, x, y, 5, 23, 20 + h, "orange")
        for z in range(25, 18 + h, 4):
            rod(m, x, y, 5.4, z, z + 1, "steel2")
        m.ellipsoid((x, y, 20 + h), (5, 5, 3), "lamp_amber")
        rod(m, x, y, 1.4, 21 + h, 24 + h, "steel")
    line3(m, (-28, -14, 47), (28, -14, 47), "steel2", r=0.7)
    m.box(-28, -15, 20, -26, -13, 48, "steel2")
    m.box(26, -15, 20, 28, -13, 48, "steel2")
    for x, c in ((-19, "red2"), (-9, "ochre2")):
        m.box(x, -16, 36, x + 5, -13, 47, c)
        m.box(x, -18, 34, x + 5, -13, 38, c)
    return m


def rack():
    """Everybody's good coat, and a crate of tapes."""
    m = model(56, 26, 50)
    for x in (-24, 22):
        m.box(x, 0, 0, x + 2, 2, 46, "steel2")
        m.box(x, -8, 0, x + 2, 10, 2, "steel2")
    line3(m, (-23, 1, 45), (23, 1, 45), "steel", r=0.9)
    for i, (x, h, c) in enumerate(((-20, 30, "red2"), (-13, 24, "teal2"), (-6, 33, "ochre2"), (2, 26, "ivory2"), (10, 30, "umbra_violet"), (17, 22, "neon_pink2"))):
        m.box(x - 2, -6, 42 - h, x + 3, 8, 42, c)
        m.box(x, -1, 42, x + 1, 3, 46, "steel")
        m.box(x - 2, -7, 42 - h + 8, x + 3, -5, 42 - h + 10, "umbra_black2" if i % 2 else "ivory2")
    return m


def amps():
    """A wall of speakers somebody carried in one at a time."""
    m = model(116, 28, 58)
    gx, gy, gz = m._grid()
    for x0, x1, z0, z1, c in ((-54, -26, 0, 26, "umbra_black2"), (-52, -29, 26, 48, "wood_warm2"), (-24, 8, 0, 20, "wood_warm2"), (-22, 4, 20, 46, "umbra_black2"), (10, 36, 0, 30, "umbra_black2"),
                              (12, 30, 30, 44, "red_dark"), (38, 54, 0, 22, "wood_warm2"), (39, 52, 22, 34, "gunmetal2")):
        m.box(x0, -3, z0, x1, 9, z1, c)
        cx, cz, r = (x0 + x1) / 2.0, (z0 + z1) / 2.0, min(x1 - x0, z1 - z0) / 2.0 - 2.4
        q = np.hypot(gx - cx, gz - cz)
        f = (gy > -5) & (gy < -2)
        m.fill(f & (q < r), "steel2")
        m.fill(f & (q < r - 1.2), "dark")
        m.fill((gy > -5) & (gy < -2) & (q < r * 0.4), "war_gun2")
    for i, x in enumerate((-20, -15, -10, -5)):
        m.box(x, -4, 44, x + 2, -2, 46, "neon_pink" if i % 2 else "ochre")
    m.ellipsoid((22, 2, 47), (4, 4, 4), "ochre")                               # a cactus that likes bass
    rod(m, 45, 2, 4, 34, 38, "ochre2")
    m.ellipsoid((45, 2, 42), (3.4, 3.4, 6), "leaf2")
    return m


def brew_radio():
    """Coffee, all night, and a jar for requests."""
    m = counter(model(94, 30, 46), "bark", "neon_pink")
    m.box(-36, -2, 15, -24, 6, 27, "red2")
    front(m, -34, -26, 17, 22, "dark", sink=1)
    rod(m, -30, 0, 3, 15, 20, "glass")
    for i, (x, y) in enumerate(((-18, 0), (-12, -3), (-10, 3), (-4, 0), (2, -2))):
        mug(m, x, y, 15, ("ivory", "red2", "teal2", "ochre2", "oru_lilac")[i])
    rod(m, 13, 0, 4.4, 15, 25, "glass")
    for z in (16, 18, 20):
        m.box(11, -2, z, 15, 2, z + 1, "ivory" if z % 4 else "ochre")
    for i in range(8):
        m.box(-38 + i * 7, 6, 28, -33 + i * 7, 9, 33 + i % 3, ("red2", "ochre2", "ivory2")[i % 3])
    return m


# ================================================================ the Blackcap


def blackcap_deck():
    """Black tile and safe-light red. Fixer has been spilt here, more than
    once, and has bleached little islands."""
    d = small(9, 31, "umbra_black2")
    d.plates(d.area(0, 0, 9, 5), (2.2, 4.5, 6.8), (3.4,), "umbra_black", "war_gun2")
    hab = d.area(0, 5, 9, 10)
    d.put(hab, "war_gun2")
    h = np.mod(np.floor(d.Y * 2.6), 2) * 0.5                                    # brick-laid cork
    d.put(hab, "fabric_rust")
    d.put(hab & (grain(d, 3) > 0.7), "bark")
    d.put(hab & ((np.mod(d.X * 1.3 + h, 1) < 0.04) | (np.mod(d.Y * 2.6, 1) < 0.08)), "bark2")
    q = d.area(0.6, 6.5, 4.3, 9.3, 0.1)                                        # a contact sheet for a rug
    d.put(q, "umbra_black", 1)
    for i in range(6):
        for j in range(4):
            x, y = 0.75 + i * 0.585, 6.72 + j * 0.62
            d.put(d.area(x, y, x + 0.49, y + 0.44), ("ivory2", "hdeck3", "war_gun2", "hdeck", "ivory2")[(i * 3 + j * 2) % 5], 1)
            d.put(np.hypot(d.X - x - 0.12 - (i % 3) * 0.1, d.Y - y - 0.16) < 0.09, "umbra_black2" if (i + j) % 2 else "hdeck3")
    d.put(q & (np.abs(np.hypot((d.X - 2.7) / 0.42, (d.Y - 8.15) / 0.36) - 1) < 0.12), "red2")
    wd = d.area(0, 10, 9, 19)
    d.put(wd, "umbra_black2")
    d.put(wd & ((np.floor(d.X * 2) + np.floor(d.Y * 2)) % 2 == 0), "umbra_black")
    for x, y, a, b in ((2.6, 12.9, 0.5, 0.2), (2.9, 13.4, 0.2, 0.12), (5.8, 12.6, 0.35, 0.16)):
        d.put(wd & blob(d, x, y, a, b), "hdeck3")
    d.put(wd & (np.abs(d.Y - 14.7) < 0.05), "neon_red2")
    ho = d.area(0, 19, 9, 31)
    d.put(ho, "hdeck2")
    d.plates(ho, (1.05, 4.5, 7.95), (22.9, 27.1), "dark", "hdeck")
    for x0 in (0.04, 8.04):
        frame(d, x0, 23.0, x0 + 0.92, 27.0, 0.05, "red2")
    e = d.area(2.6, 21.0, 6.4, 29.4, 0.3)
    d.put(e, "umbra_black2")
    d.put(e & ~d.area(2.7, 21.1, 6.3, 29.3, 0.28), "red2")
    hazard(d, d.area(3.0, 30.7, 6.0, 30.96), "ivory2")
    d.wear(ho & (d.h == 0), "hdeck", 16, 6, 0.4)
    return d


def dark_table():
    """The round table, buried in prints, a lens for a paperweight."""
    m = model(94, 92, 26)
    rod(m, 0, 0, 6, 0, 13, "umbra_black2")
    rod(m, 0, 0, 25, 13, 15, "wood_warm2")
    X, Y = K.xy(m)
    rnd = np.random.RandomState(12)
    for i, (x, y) in enumerate(((-15, 6), (-4, 12), (9, 9), (14, -4), (2, -14), (-12, -9), (-2, 0))):
        z = 15 + (i % 2)
        m.box(x - 6, y - 4, z, x + 5, y + 4, z + 1, "ivory")
        m.box(x - 5, y - 3, z, x + 4, y + 3, z + 1, ("war_gun2", "hdeck3", "hdeck", "umbra_black2")[rnd.randint(4)])
        m.box(x - 4 + i % 5, y - 1, z, x - 1 + i % 5, y + 1, z + 1, "ivory2")
    rod(m, 6, 1, 4, 16, 21, "umbra_black")
    rod(m, 6, 1, 3, 20, 21, "teal_glow_dim")
    mug(m, -17, -2, 15, "red2")
    mug(m, 17, 7, 15, "ivory")
    for x, y, c in ((-35, 3, "red2"), (34, 5, "umbra_violet"), (-9, -36, "umbra_violet"), (14, 35, "red2")):
        rod(m, x, y, 2, 0, 8, "steel2")
        cushion(m, x - 8, y - 7, x + 8, y + 7, 8, 12, c, r=5)
    return m


def prints():
    """Prints on a line, still wet: a carrier, a face at a window, a moon,
    somebody's dog."""
    m = model(136, 20, 52)
    line3(m, (-64, 0, 47), (0, 0, 43), "ivory2", r=0.5)
    line3(m, (0, 0, 43), (64, 0, 47), "ivory2", r=0.5)
    m.box(-66, -1, 0, -64, 2, 50, "steel2")
    m.box(64, -1, 0, 66, 2, 50, "steel2")
    gx, gy, gz = m._grid()
    for i in range(7):
        x = -58 + i * 17.2
        z1 = 43 - (3 - abs(i - 3)) * 0.8
        h = 17 if i % 3 else 21
        m.box(x, -1, z1 - h, x + 14, 0.5, z1, "ivory")
        front(m, x + 1, x + 13, z1 - h + 2, z1 - 2, ("war_gun2", "dark", "hdeck3")[i % 3], proud=1)
        cx, cz = x + 7, z1 - h / 2.0
        f = (gy > -4) & (gy < -1)
        if i % 4 == 0:
            m.fill(f & (np.hypot(gx - cx, gz - cz) < 4), "ivory2")
            m.fill(f & (np.hypot(gx - cx - 1.6, gz - cz - 1) < 2.6), "hdeck3")
        elif i % 4 == 1:
            m.fill(f & (np.abs(gz - cz) < 2 - np.abs(gx - cx) * 0.2 + 0.6) & (np.abs(gx - cx) < 5), "ivory2")
            m.fill(f & (np.abs(gx - cx) < 1) & (gz > cz) & (gz < cz + 4), "ivory2")
        elif i % 4 == 2:
            m.fill(f & (np.hypot(gx - cx, gz - cz - 1) < 3), "hdeck3")
            m.fill(f & (np.abs(gx - cx) < 4) & (gz < cz - 2) & (gz > cz - 6), "hdeck3")
        else:
            m.fill(f & (np.hypot((gx - cx) / 1.6, gz - cz) < 2.4), "ivory2")
            m.fill(f & (np.hypot(gx - cx - 3, gz - cz - 3) < 1.8), "ivory2")
        for px in (x + 2, x + 11):
            m.box(px, -2, z1 - 1, px + 1, 1, z1 + 2, "red2")
    return m


def enlarger():
    """The darkroom: three trays under a red lamp, the enlarger, a tap that
    drips."""
    m = model(60, 140, 50)
    m.box(-24, -66, 0, 22, 66, 13, "umbra_black")
    m.box(-25, -67, 13, 23, 67, 15, "steel2")
    for k, (y, c) in enumerate(((-52, "red2"), (-26, "ivory2"), (0, "corv_navy"))):
        m.box(-18, y - 9, 15, 16, y + 10, 18, c)
        m.box(-16, y - 7, 16, 14, y + 8, 18, "liq_water" if k == 2 else "gunmetal2")
        m.box(-9 + k * 3, y - 4, 17, 4 + k * 3, y + 5, 18, "ivory")
        m.box(-7 + k * 3, y - 2, 17, 2 + k * 3, y + 3, 18, ("hdeck3", "hdeck", "war_gun2")[k])
    m.box(-14, 24, 15, 14, 48, 17, "ivory")
    m.box(-10, 46, 15, -6, 50, 46, "steel")
    m.box(-9, 30, 34, -1, 47, 38, "steel2")
    rod(m, -1, 33, 6, 30, 42, "umbra_black2")
    rod(m, -1, 33, 4, 26, 30, "red2")
    rod(m, -1, 33, 2, 25, 26, "lamp_white")
    for y, c in ((54, "atlas_green2"), (59, "bark"), (64, "ivory2")):
        rod(m, 10, y, 2.6, 15, 23, c)
        rod(m, 10, y, 1.2, 23, 25, "ivory")
    line3(m, (-22, -30, 15), (-22, -30, 36), "steel2", r=0.8)
    line3(m, (-22, -30, 36), (-8, -30, 37), "steel2", r=0.8)
    rod(m, -6, -30, 5, 34, 38, "red")
    return m


def camera():
    """The big camera, down out of its window for cleaning: a lens you could
    sit in, looking at the ceiling."""
    m = model(92, 92, 44)
    m.box(-36, -32, 0, 36, 34, 4, "umbra_black")
    for x, y in ((-34, -30), (28, -30), (-34, 26), (28, 26)):
        m.box(x, y, 4, x + 6, y + 6, 14, "red2")
    c = rr_mask(m, -30, -26, 30, 30, 5)
    m.g[c, 10:22] = M["war_gun"]
    m.g[c & ~K.erode(c, 1), 20:22] = M["steel2"]
    rod(m, 0, 2, 24, 22, 28, "umbra_black2")
    X, Y = K.xy(m)
    r = np.hypot(X, Y - 2)
    m.g[(r < 23) & (r > 20), 28:32] = M["steel"]
    m.g[(r < 20), 27:28] = M["umbra_black"]
    m.g[(r < 19), 26:30] = M["corv_navy"]
    m.g[(r < 14), 28:31] = M["umbra_violet"]
    m.g[(r < 9), 29:32] = M["blue2"]
    m.g[(np.hypot(X + 7, Y - 9) < 3.4), 30:33] = M["ivory"]
    m.g[(np.hypot(X + 2, Y - 13) < 1.5), 30:33] = M["ivory"]
    for k in range(12):
        t = np.radians(k * 30)
        m.box(21.5 * np.cos(t) - 1, 2 + 21.5 * np.sin(t) - 1, 31, 21.5 * np.cos(t) + 1, 4 + 21.5 * np.sin(t), 33, "red2" if k == 9 else "dark")
    front(m, -24, -6, 13, 18, "ivory2", proud=1)
    m.box(38, -20, 0, 45, -4, 9, "ochre2")
    m.box(38, -20, 9, 45, -12, 11, "ivory")
    return m


def light_table():
    """The light table: strips of film, a loupe, one frame ringed in red."""
    m = model(92, 62, 26)
    for x in (-36, 32):
        for y in (-18, 16):
            m.box(x, y, 0, x + 4, y + 4, 14, "steel2")
    m.box(-40, -22, 13, 40, 24, 17, "umbra_black")
    m.box(-36, -18, 16, 36, 20, 18, "ivory")
    for i, (y, x0, x1) in enumerate(((13, -32, 20), (5, -28, 30), (-4, -33, 8), (-13, -20, 32))):
        m.box(x0, y - 3, 18, x1, y + 4, 19, "umbra_black2")
        for x in range(x0 + 2, x1 - 5, 8):
            m.box(x, y - 1, 18, x + 6, y + 2, 19, ("fabric_rust", "bark", "ochre2")[(x + i) % 3])
        for x in range(x0 + 1, x1, 3):
            m.box(x, y - 3, 18, x + 1, y - 2, 19, "ivory2")
    X, Y = K.xy(m)
    r = np.hypot(X - 13, Y - 5.5)
    m.g[(r < 7) & (r > 5.4), 19] = M["red"]
    rod(m, 20, -5, 4, 18, 23, "umbra_black")
    rod(m, 20, -5, 3, 22, 23, "steel")
    return m


def needle():
    """One bomb, the length of the bay, so thin it hardly has a shadow."""
    m = model(56, 214, 34)
    gx, gy, gz = m._grid()
    for y in (-72, -10, 52):
        m.box(-18, y, 0, 18, y + 7, 5, "umbra_black")
        m.box(-9, y, 5, -6, y + 7, 14, "red2")
        m.box(6, y, 5, 9, y + 7, 14, "red2")
    r = np.hypot(gx, gz - 13)
    w = 8.5 * np.sqrt(np.clip((104 - gy) / 90.0, 0, 1))
    m.fill((r < w) & (gy > -94) & (gy < 104), "war_gun")
    m.fill((r < w + 0.4) & (np.abs(gy - 30) < 2), "red2")
    m.fill((r < w) & (gy > 82), "ivory2")
    m.fill((r < 5) & (gy > -98) & (gy <= -94), "umbra_violet")
    for dx, dz in ((1, 0), (0, 1)):
        u, v = (gx, gz - 13) if dx else (gz - 13, gx)
        m.fill((np.abs(v) < 1) & (np.abs(u) < 17 - np.clip((gy + 74) * 0.6, 0, 30)) & (gy > -94) & (gy < -46) & (gz > 3), "umbra_black2")
    for k in range(6):                                                         # what it has seen, in stickers
        m.fill((r < w + 0.5) & (gz > 16) & (np.hypot(gx - (2 if k % 2 else -2), gy + 40 - k * 8) < 2), ("ivory", "red2", "ochre")[k % 3])
    return m


def brew_photo():
    """A beaker of coffee on a burner, clearly labelled, ever since."""
    m = counter(model(94, 30, 46), "steel2", "neon_red2")
    rod(m, -30, 0, 5, 15, 18, "gunmetal2")
    rod(m, -30, 0, 1.6, 18, 20, "heat_blue")
    rod(m, -30, 0, 5, 20, 26, "glass")
    rod(m, -30, 0, 4, 21, 24, "bark2")
    m.box(-34, -6, 22, -27, -4, 25, "ivory")
    front(m, -33, -28, 23, 24, "red", proud=7)
    for x, y, c in ((-16, 1, "ivory"), (-9, -2, "red2"), (18, 0, "ivory2")):
        mug(m, x, y, 15, c)
    for i in range(6):
        rod(m, -36 + i * 9, 7, 2.8, 28, 34, ("bark", "atlas_green2", "ivory2")[i % 3])
        rod(m, -36 + i * 9, 7, 1.4, 34, 36, "dark")
    m.box(-2, -4, 15, 10, 4, 18, "ochre2")
    m.box(0, -3, 18, 8, 3, 19, "ivory")
    return m


# ================================================================ the Hawkmoth


def hawkmoth_deck():
    """Moss in the seams and petals nobody sweeps; the moth herself is
    painted across the hold in silver and dusk."""
    d = small(9, 23, "umbra_black2")
    d.plates(d.area(0, 0, 9, 5), (2.2, 4.5, 6.8), (3.4,), "umbra_black", "war_gun2")
    n = grain(d, 8)
    hab = d.area(0, 5, 9, 10)
    d.planks(hab, ("bark2", "war_gun2", "bark2"), "umbra_black", 9, "x", 9)
    q = blob(d, 2.9, 7.75, 2.5, 1.75, 0.12)                                     # a moss rug, grown
    d.put(q, "leaf1", 1)
    d.put(q & (n > 0.5), "leaf2", 1)
    d.put(q & (n > 0.86), "ivory2", 1)
    wd = d.area(0, 10, 9, 15)
    d.put(wd, "war_gun2")
    s = np.floor(d.Y * 2.2)
    d.put(wd & ((np.mod(d.X * 1.5 + s * 0.37, 1) < 0.07) | (np.mod(d.Y * 2.2, 1) < 0.1)), "olive2")
    for x in range(8):
        for y in range(9):
            if (x * 7 + y * 5) % 11 < 3:
                d.put((np.hypot((d.X - 0.8 - x * 1.03 - (y % 3) * 0.2), (d.Y - 6 - y * 0.97)) < 0.05) & (d.Y > 5) & (d.Y < 15), "oru_lilac" if (x + y) % 2 else "neon_pink2", 1)
    ho = d.area(0, 15, 9, 23)
    d.put(ho, "umbra_black2")
    d.plates(ho, (2.05, 6.95), (18.9,), "umbra_black", "war_gun2")
    X = np.abs(d.X - 4.5)                                                      # the moth
    Y = d.Y - 18.9
    top = np.interp(X, (0.1, 0.8, 1.7, 2.35), (-0.9, -1.45, -1.8, -1.72))
    bot = np.interp(X, (0.1, 1.2, 1.9, 2.2, 2.35), (0.5, 0.2, -0.35, -1.0, -1.72))
    up = (X > 0.1) & (X < 2.35) & (Y > top) & (Y < bot + 0.05 * np.sin(X * 12))
    lo = np.hypot((X - 0.85) / 0.85, (Y - 0.85) / 0.95) < 1
    d.put(ho & up, "hdeck3")
    d.put(ho & up & (np.abs(np.mod(Y - X * 0.55, 0.62) - 0.3) < 0.07), "umbra_violet")
    d.put(ho & lo, "umbra_violet")
    d.put(ho & (np.hypot((X - 0.85) / 0.5, (Y - 0.9) / 0.55) < 1), "neon_pink2")
    d.put(ho & (np.hypot((X - 0.85) / 0.24, (Y - 0.9) / 0.28) < 1), "umbra_black")
    d.put(ho & (np.hypot((X - 1.35) / 0.26, (Y + 0.75) / 0.26) < 1), "ivory2")
    d.put(ho & (np.hypot((X - 1.35) / 0.14, (Y + 0.75) / 0.14) < 1), "umbra_black")
    d.put(ho & (np.hypot(X / 0.24, (Y - 0.1) / 1.45) < 1), "ivory2")
    d.put(ho & (np.hypot(X / 0.24, (Y - 0.1) / 1.45) < 1) & (np.mod(Y, 0.24) < 0.07), "hdeck")
    d.put(ho & (np.abs(X - 0.1 - (-Y - 1.3) * 0.7) < 0.04) & (Y < -1.3) & (Y > -2.1), "ivory2")
    for x0 in (0.04, 7.04):
        frame(d, x0, 17.0, x0 + 1.92, 20.0, 0.05, "umbra_violet")
    d.wear(ho & (d.h == 0), "war_gun2", 10, 3, 0.3)
    return d


def flowers(m, pts, cols, seed, z0):
    rnd = np.random.RandomState(seed)
    for i, (x, y, h) in enumerate(pts):
        line3(m, (x, y, z0), (x + rnd.uniform(-2, 2), y, z0 + h), "leaf2", r=0.6)
        c = cols[i % len(cols)]
        zz = z0 + h
        for a in range(5):
            t = a * 1.257 + i
            m.ellipsoid((x + 2.2 * np.cos(t), y + 2.2 * np.sin(t), zz), (1.7, 1.7, 1.1), c)
        m.ellipsoid((x, y, zz + 1), (1.1, 1.1, 1.1), "gold")


def bower():
    """A bench built round a small tree that blooms at midnight; moths asleep
    in it, like leaves."""
    m = model(112, 104, 56)
    X, Y = K.xy(m)
    r, a = np.hypot(X, Y), np.degrees(np.arctan2(Y, X))
    m.g[(r < 20), 0:8] = M["umbra_black"]
    m.g[(r < 18), 7:9] = M["bark2"]
    rng = (r < 42) & (r > 24) & ~((a > -120) & (a < -62)) & ~((a > 20) & (a < 60))
    m.g[rng, 0:7] = M["bark"]
    for k, (a0, a1, c) in enumerate(((-60, -22, "umbra_violet"), (-20, 18, "leaf2"), (62, 100, "oru_lilac"), (102, 140, "umbra_violet"), (142, 180, "fabric_sage"), (-180, -122, "oru_lilac"))):
        q = K.erode(rng & (a > a0) & (a < a1), 1)
        m.g[q, 7:10] = M[c]
        m.g[K.erode(q, 1), 10] = M[c]
    line3(m, (0, 2, 8), (-2, 3, 22), "bark", r=2.6)
    line3(m, (-2, 3, 20), (-10, 6, 32), "bark", r=1.6)
    line3(m, (-2, 3, 20), (7, 3, 33), "bark", r=1.6)
    bush(m, [(-11, 7, 35, 9), (8, 5, 37, 10), (-2, 11, 41, 8), (0, 0, 33, 6)], 5, ("leaf1", "leaf2", "leaf1"))
    for i, (x, y, z) in enumerate(((-15, 1, 39), (-6, 3, 42), (5, -3, 41), (12, 1, 44), (15, 8, 41), (-3, 10, 48), (4, 9, 47), (-12, 11, 43))):
        m.ellipsoid((x, y, z), (2, 2, 1.4), "ivory" if i % 3 else "neon_pink")
    for x, y, z, c in ((-8, -2, 38, "oru_lilac"), (9, -5, 37, "ochre2"), (2, 5, 46, "ivory2")):
        for s in (-1, 1):
            m.ellipsoid((x + s * 2.4, y, z), (2.6, 1.8, 0.9), c)
        m.box(x - 0.5, y - 2, z, x + 0.5, y + 2, z + 1.5, "bark2")
    m.box(28, 26, 0, 38, 36, 10, "bark2")
    mug(m, 33, 31, 10, "oru_lilac")
    return m


def moonlamp():
    """The moon they steer by: a lamp like a full one, with half a dozen
    visitors that won't be told."""
    m = model(54, 40, 54)
    rod(m, 0, 4, 9, 0, 3, "umbra_black")
    rod(m, 0, 4, 2, 3, 16, "brass")
    m.ellipsoid((0, 4, 29), (14, 12, 14), "ivory")
    for x, y, z, r in ((-5, -6, 33, 3), (4, -7, 26, 4), (6, -4, 36, 2), (-7, -4, 24, 2)):
        m.ellipsoid((x, y, z), (r, 2, r), "ivory2")
    for x, y, z, s, c in ((-17, -4, 35, 3, "umbra_violet"), (15, -8, 32, 2.6, "bark"), (3, -10, 42, 3, "bark"), (-8, -10, 20, 2.4, "umbra_violet"), (19, 0, 22, 2, "bark")):
        for k in (-1, 1):
            m.ellipsoid((x + k * s * 0.8, y, z + 0.8), (s, 1, s * 0.8), c)
        m.ellipsoid((x, y - 0.5, z), (0.8, 1.2, s * 0.8), "ivory2")
    return m


def beds():
    """Night flowers down one wall, moonflower to foxglove; a can, a trowel."""
    m = model(54, 138, 48)
    m.box(-21, -64, 0, 18, 64, 11, "bark")
    m.box(-22, -65, 10, 19, 65, 12, "umbra_black2")
    m.box(-19, -62, 9, 16, 62, 12, "bark2")
    rnd = np.random.RandomState(31)
    bush(m, [(-10, y, 14 + i % 3 * 2, 7 + i % 2 * 2) for i, y in enumerate(range(-54, 60, 17))], 2)
    pts = [(rnd.uniform(-12, 13), y, rnd.randint(7, 18)) for y in np.linspace(-58, 56, 15)]
    flowers(m, pts, ("ivory", "neon_pink", "oru_lilac", "ivory"), 3, 12)
    for y in (-30, 24):                                                        # foxgloves
        line3(m, (-11, y, 12), (-9, y, 40), "leaf2", r=0.8)
        for k in range(7):
            m.ellipsoid((-8 + (k % 2), y - 2, 20 + k * 3), (2.8 - k * 0.2, 2.4, 1.5), "umbra_violet" if y < 0 else "neon_pink2")
    rod(m, 9, 58, 5, 12, 20, "teal2")
    line3(m, (9, 53, 17), (9, 45, 22), "teal2", r=1)
    return m


def pond():
    """A pond the size of a table, for them to drink at; lilies, a stone,
    one fat goldfish."""
    m = model(104, 84, 24)
    X, Y = K.xy(m)
    e = np.hypot(X / 44.0, Y / 32.0) + 0.05 * np.sin(np.arctan2(Y, X) * 5)
    m.g[e < 1, 0:5] = M["hdeck"]
    m.g[e < 0.86, 1:5] = 0
    m.g[e < 0.88, 0:4] = M["liq_water"]
    rnd = np.random.RandomState(7)
    for k in range(26):
        t = k * 0.2417
        r = 0.93
        m.ellipsoid((44 * r * np.cos(t), 32 * r * np.sin(t), 5), (4 + rnd.rand() * 2, 3.4 + rnd.rand() * 1.6, 3 + rnd.rand() * 2), ("hdeck3", "hdeck", "steel2", "leaf1")[rnd.randint(4)])
    for x, y, r in ((-18, 9, 6), (-9, 15, 4.4), (15, -11, 6), (23, -5, 4), (-24, -4, 4)):
        q = (np.hypot(X - x, Y - y) < r) & ~((np.abs(Y - y) < (X - x) * 0.4) & (X > x))
        m.g[q, 4] = M["leaf2"]
    for x, y, c in ((-18, 9, "neon_pink"), (15, -11, "ivory")):
        for a in range(6):
            m.ellipsoid((x + 2.6 * np.cos(a), y + 2.6 * np.sin(a), 7), (1.8, 1.8, 1.4), c)
        m.ellipsoid((x, y, 8), (1.4, 1.4, 1.4), "gold")
    m.ellipsoid((2, 2, 4), (5, 2, 1.3), "orange")
    m.box(-5, 1, 4, -2, 4, 5, "orange")
    for y in (17, 22, 26):
        line3(m, (30, y, 4), (32 + y % 3, y, 20), "leaf2", r=0.7)
        rod(m, 31 + y % 3, y, 1.4, 15, 21, "bark")
    return m


def eggs():
    """The bay on the port side: five round bombs in nests of straw, dusty
    violet. They do look like eggs. Nobody laughs."""
    m = model(54, 134, 30)
    m.box(-21, -62, 0, 19, 62, 4, "umbra_black")
    for x in (-22, 17):
        m.box(x, -63, 0, x + 3, 63, 9, "gunmetal2")
        m.box(x, -63, 8, x + 3, 63, 10, "umbra_violet")
    rnd = np.random.RandomState(5)
    for i, (x, y, r) in enumerate(((-3, 47, 14), (3, 21, 12.5), (-4, -3, 14), (3, -28, 12.5), (-2, -50, 11))):
        for k in range(26):
            t = rnd.uniform(0, 6.28)
            x0, y0 = x + r * 1.02 * np.cos(t), y + r * 1.02 * np.sin(t)
            if abs(x0) < 17 and abs(y0) < 60:
                line3(m, (x0, y0, 5), (np.clip(x0 - 7 * np.sin(t), -16, 15), y0 + 7 * np.cos(t), 6 + rnd.randint(4)), "ochre2", r=0.7)
        m.ellipsoid((x, y, 13), (r * 0.86, r * 0.95, 11), "umbra_violet" if i % 2 else "oru_lilac")
        for k in range(12):
            t, u = rnd.uniform(0, 6.28), rnd.uniform(0.1, 0.85)
            px, py = x + r * 0.8 * u * np.cos(t), y + r * 0.9 * u * np.sin(t)
            m.ellipsoid((px, py, 13 + 10.6 * np.sqrt(1 - u * u)), (1.2, 1.2, 0.9), "ivory2")
        rod(m, x, y, 2.4, 23, 26, "steel")
    return m


def cases():
    """The bench's other half: wings under glass, all of them found, none of
    them caught; a silk moth spinning on a frame."""
    m = model(120, 24, 52)
    m.box(-57, 0, 0, 57, 9, 15, "umbra_black")
    m.box(-58, -3, 15, 58, 10, 17, "bark")
    gx, gy, gz = m._grid()
    for i, (x, z, w, h) in enumerate(((-46, 34, 11, 13), (-22, 36, 11, 11), (1, 33, 10, 14), (24, 37, 11, 10))):
        front(m, x - w, x + w, z - h, z + h, "wood_warm2", proud=0)
        m.box(x - w, 4, z - h, x + w, 9, z + h, "wood_warm2")
        front(m, x - w + 2, x + w - 2, z - h + 2, z + h - 2, "ivory2", proud=5)
        f = (gy > -3) & (gy < 1)
        c, c2 = (("umbra_violet", "gold2"), ("ochre2", "umbra_black2"), ("teal2", "ivory"), ("neon_pink2", "umbra_black2"))[i]
        dx = np.abs(gx - x)
        m.fill(f & (np.hypot((dx - 4) / 4.4, (gz - z - 2) / 4.2) < 1), c)
        m.fill(f & (np.hypot((dx - 3) / 3.2, (gz - z + 4) / 3.6) < 1), c)
        m.fill(f & (np.hypot(dx - 4.4, gz - z - 2) < 1.6), c2)
        m.fill(f & (dx < 0.9) & (np.abs(gz - z) < 6), "bark2")
    m.box(38, 2, 17, 56, 5, 40, "wood_warm")
    front(m, 41, 53, 20, 37, "ivory", sink=0, proud=1)
    for z in range(21, 37, 2):
        front(m, 41, 53, z, z + 1, "hdeck3", proud=2)
    m.ellipsoid((47, -1, 29), (4, 3, 5), "ivory")
    for x, c in ((-44, "teal2"), (-36, "red2"), (-10, "ochre2"), (12, "umbra_violet")):
        rod(m, x, -1, 2.4, 17, 21, c)
        rod(m, x, -1, 3, 17, 18, "bark2")
        rod(m, x, -1, 3, 21, 22, "bark2")
    return m


def cocoon_silk(cover):
    """A bed spun in silk, open at one side."""
    m = model(40, 72, 36)
    X, Y = K.xy(m)
    e = np.hypot(X / 16.5, Y / 32.0)
    m.g[e < 1, 0:6] = M["bark2"]
    m.g[(e < 0.86), 6:9] = M["ivory"]
    m.g[(e < 0.82) & (Y < 6), 9:12] = M[cover]
    m.g[(e < 0.82) & (np.abs(Y - 6) < 2), 9:13] = M["ivory2"]
    cushion(m, -8, 12, 8, 23, 9, 13, "ivory", r=4)
    top = 12 + 11 * np.clip((X + 14) / 26.0, 0, 1) * np.sqrt(np.clip(1 - (Y / 33.0) ** 2, 0, 1))
    ring = (e < 1) & (e > 0.84)
    for i, j in zip(*np.nonzero(ring)):
        k = int(top[i, j])
        m.g[i, j, 6:k] = M["ivory2" if (i + j * 2) % 7 < 5 else "ivory"]
    return m


def brew_garden():
    """Nectar tea from the garden, hung to dry; honey."""
    m = counter(model(94, 30, 46), "bark", "umbra_violet")
    m.ellipsoid((-29, 0, 19), (6.4, 6, 5), "teal2")
    line3(m, (-23, 0, 19), (-18, 0, 23), "teal2", r=1.1)
    rod(m, -29, 0, 1.4, 23, 26, "ochre")
    rod(m, -9, 0, 4, 15, 22, "glass")
    rod(m, -9, 0, 3.2, 16, 20, "lamp_amber")
    for x, y, c in ((3, -1, "ivory"), (9, 2, "oru_lilac"), (17, -1, "ivory")):
        rod(m, x, y, 2.8, 15, 18, c)
        rod(m, x, y, 1.6, 17, 18, "ochre")
    for i in range(8):                                                         # bunches, drying
        x = -36 + i * 7.6
        m.box(x, 5, 35, x + 1, 6, 39, "bark2")
        m.ellipsoid((x, 5, 32), (2.4, 2, 3.4), ("leaf2", "oru_lilac", "leaf1", "neon_pink2")[i % 4])
    return m


# ================================================================ the Duskwing


def duskwing_deck():
    """Somebody has painted the ground: grass, a path, a stream under a
    plank. It is four days to anywhere she goes."""
    d = small(9, 30, "umbra_black2")
    d.plates(d.area(0, 0, 9, 5), (2.2, 4.5, 6.8), (3.4,), "umbra_black", "war_gun2")
    n = grain(d, 9)
    cm = d.area(0, 5, 9, 12)
    d.put(cm, "leaf1")
    lo = np.sin(d.X * 2.3 + np.sin(d.Y * 1.9) * 1.4) + np.sin(d.Y * 2.9 + np.sin(d.X * 1.3) * 1.7)
    d.put(cm & (lo + n * 0.5 > 0.7), "olive2")
    tuft = (np.mod(d.X * 3.1 + np.floor(d.Y * 3.4) * 0.41, 1) < 0.09) & (np.mod(d.Y * 3.4, 1) < 0.45)
    d.put(cm & tuft & (lo < 0.9), "leaf2", 1)
    path = (np.abs(d.X - 4.75 - 0.5 * np.sin(d.Y * 1.1)) < 0.62 + 0.08 * np.sin(d.Y * 5)) & cm
    d.put(path, "ter_sand")
    d.put(path & (np.sin(d.X * 5 + d.Y * 2) + n * 0.6 > 1.05), "ochre2")
    ring = np.hypot(d.X - 2.7, (d.Y - 7.8) * 1.05)
    d.put(cm & (ring < 1.9 + 0.1 * np.sin(d.X * 6)), "bark2")
    d.put(cm & (ring < 1.8) & (np.sin(d.X * 4.1) * np.sin(d.Y * 3.7) + n * 0.3 > 0.45), "bark")
    d.put(cm & (ring < 0.75), "soot")
    s = d.Y - 9.72 - 0.18 * np.sin(d.X * 1.7)
    st = cm & (np.abs(s) < 0.28)
    d.put(st, "corv_navy")
    d.put(st & (np.abs(s - 0.1 * np.sin(d.X * 4)) < 0.04), "teal2")
    d.put(cm & (np.abs(np.abs(s) - 0.31) < 0.05), "ter_sand")
    pl = d.area(4.2, 9.2, 5.5, 10.2)
    d.put(pl, "wood_warm", 1)
    d.put(pl & (np.mod(d.X, 0.26) < 0.04), "bark2", 1)
    for x, y in ((0.5, 7.0), (7.1, 8.9), (6.3, 6.6), (8.4, 7.2), (3.4, 11.2), (0.4, 9.0)):
        for k in range(3):
            d.put(np.hypot(d.X - x - k * 0.14, d.Y - y - (k % 2) * 0.13) < 0.05, "ivory" if k % 2 else "ochre", 1)
    wd = d.area(0, 12, 9, 21)
    d.put(wd, "war_gun2")
    d.plates(wd, (4.5,), (15.1, 18.1), "umbra_black", "hdeck")
    for y in (13.7, 16.2, 18.7):
        d.put(d.area(5.35, y - 0.95, 8.9, y + 0.95), "umbra_black")
        q = d.area(5.35, y - 0.95, 8.9, y + 0.95) & ~d.area(5.43, y - 0.87, 8.82, y + 0.87)
        d.put(q, "ochre2")
    for i, y in enumerate((13.35, 15.85, 18.35)):
        d.text(("1", "2", "4")[i], 4.8, y, 3, "ochre2")
    ho = d.area(0, 21, 9, 30)
    d.put(ho, "hdeck2")
    d.plates(ho, (2.05, 6.95), (24.9, 27.4), "dark", "hdeck")
    for x0 in (0.04, 7.04):
        frame(d, x0, 24.0, x0 + 1.92, 27.0, 0.06, "ochre2")
    e = np.hypot(d.X - 4.5, d.Y - 25.6)                                         # a compass, for the homesick
    a = np.degrees(np.arctan2(d.Y - 25.6, d.X - 4.5))
    d.put(ho & (np.abs(e - 1.5) < 0.05), "ochre2")
    d.put(ho & (e < 0.35 + 1.0 * np.abs(np.cos(np.radians(a * 2))) ** 5), "ochre2")
    d.put(ho & (e < 0.35 + 1.0 * np.abs(np.cos(np.radians(a * 2))) ** 5) & (np.mod(a, 90) < 45), "umbra_black")
    d.text("N", 4.33, 23.55, 2, "ivory2")
    hazard(d, d.area(3.0, 29.7, 6.0, 29.96), "ochre2")
    d.wear(ho & (d.h == 0), "hdeck", 16, 6, 0.4)
    return d


def log(m, a, b, z, r):
    line3(m, (a[0], a[1], z), (b[0], b[1], z), "bark", r=r)
    for p in (a, b):
        m.ellipsoid((p[0], p[1], z), (r * 0.7, r * 0.7, r * 0.7), "wood_warm")


def camp_fire():
    """The stove, dressed up as a camp fire, stones and all; two logs, a
    pot, and marshmallows on a wire."""
    m = model(114, 104, 34)
    rnd = np.random.RandomState(2)
    for k in range(11):
        t = k * 0.571
        m.ellipsoid((15 * np.cos(t), 14 * np.sin(t), 2.5), (4.4 + rnd.rand(), 3.8 + rnd.rand(), 3.8), ("hdeck3", "hdeck", "steel2")[k % 3])
    for a in (0.3, 1.4, 2.5):
        line3(m, (-10 * np.cos(a), -10 * np.sin(a), 3), (10 * np.cos(a), 10 * np.sin(a), 4), "bark2", r=1.8)
    for x, y, h, c in ((0, 0, 17, "lamp_amber"), (-4, 2, 12, "orange"), (4, -2, 12, "orange"), (2, 4, 10, "orange"), (-2, -4, 9, "lamp_amber")):
        for z in range(h):
            rod(m, x * (1 - z / 30.0), y * (1 - z / 30.0), 3.6 * (1 - z / float(h)) + 0.6, 3 + z, 4 + z, c)
    log(m, (-44, -18), (-41, 20), 5, 5.4)
    log(m, (-18, 42), (22, 40), 5, 5.4)
    log(m, (38, -26), (45, 4), 5, 5)
    m.box(-40, 12, 10, -33, 22, 12, "red2")
    m.box(-4, 34, 10, 8, 46, 12, "ochre2")
    line3(m, (30, 24, 1), (8, 6, 14), "steel2", r=0.6)
    m.ellipsoid((8, 6, 14), (2, 2, 2.2), "ivory")
    rod(m, -20, -28, 6, 0, 8, "gunmetal")
    rod(m, -20, -28, 5, 7, 8.6, "ochre2")
    mug(m, 26, -33, 0, "red2")
    mug(m, 18, -36, 0, "teal2")
    return m


def tent(c, c2, lit):
    """A ridge tent, flap tied back, somebody's boots outside."""
    m = model(56, 86, 44)
    gx, gy, gz = m._grid()
    half = 23 * (1 - gz / 36.0)
    body_ = (np.abs(gx) < half) & (gy > -26) & (gy < 36) & (gz < 34)
    m.fill(body_, c)
    m.fill((np.abs(gx) < half - 2) & (gy > -27) & (gy < 34) & (gz < 31), "umbra_black")
    m.g[np.broadcast_to((np.abs(gx) < half - 2) & (gy > -27) & (gy < 34) & (gz < 31) & (gz > 6), m.g.shape)] = 0
    m.fill(body_ & (np.mod(gy + 26, 21) < 2), c2)
    m.fill((np.abs(gx) < half) & (gy > 34) & (gy < 36) & (gz < 34), c2)
    # the south end stands open: a lit inside, a sleeping bag
    m.fill((np.abs(gx) < half - 2) & (gy > 8) & (gy < 10) & (gz < 30), lit)
    cushion(m, -11, -28, 11, 7, 1, 7, c2, r=4)
    cushion(m, -8, -1, 8, 8, 6, 9, "ivory", r=3)
    m.fill((np.abs(gx) < half + 1) & (np.abs(gx) > half - 6) & (gy > -29) & (gy < -26) & (gz < 30), c2)
    line3(m, (0, -29, 0), (0, -29, 35), "wood_warm", r=0.9)
    for x in (-4, 4):
        m.box(x - 2, -38, 0, x + 2, -32, 3, "bark2")
        m.box(x - 2, -34, 0, x + 2, -31, 7, "bark2")
    return m


def canoe():
    """A canoe. There has not been a river yet, but there might be."""
    m = model(56, 176, 32)
    gx, gy, gz = m._grid()
    w = 17 * np.sqrt(np.clip(1 - (gy / 82.0) ** 2, 0, 1))
    b = 5 + 7 * np.abs(gy / 82.0) ** 3
    hull = (np.abs(gx) < w * np.sqrt(np.clip((gz - b + 3) / 13.0, 0, 1))) & (gz >= b) & (gz < 20 + 5 * np.abs(gy / 82.0) ** 4)
    m.fill(hull, "red2")
    m.fill(hull & (gz >= 17), "wood_warm")
    inner = (np.abs(gx) < (w - 2.4) * np.sqrt(np.clip((gz - b) / 11.0, 0, 1))) & (gz >= b + 3) & (np.abs(gy) < 74)
    m.g[np.broadcast_to(inner, m.g.shape)] = 0
    m.fill((np.abs(gx) < w - 2) & (np.abs(gy) < 72) & (gz >= b + 1) & (gz < b + 3) & (np.mod(gy, 9) < 2), "wood_warm2")
    for y in (-36, 34):
        m.fill((np.abs(gx) < w - 1) & (np.abs(gy - y) < 5) & (gz > 15) & (gz < 18), "ochre2")
    for y in (-52, 48):
        m.box(-19, y, 0, 19, y + 5, 6, "bark2")
    line3(m, (-7, -62, 21), (6, 22, 21), "wood_warm", r=1)
    m.ellipsoid((8, 32, 21), (4, 10, 1.2), "ivory2")
    m.box(-8, 2, 10, 6, 22, 17, "olive")
    m.box(-8, 8, 16, 6, 10, 18, "ochre2")
    return m


def rack_pair(k):
    """A pair of long-range stores in canvas covers: bay two has a cover
    off, bay four's are signed by everybody."""
    m = model(118, 66, 30)
    gx, gy, gz = m._grid()
    for x in (-40, 34):
        m.box(x, -24, 0, x + 6, 24, 6, "gunmetal2")
    for j, dy in enumerate((-12, 12)):
        r = np.hypot(gy - dy, gz - 13)
        w = np.where(gx < -30, 9 * np.sqrt(np.clip((gx + 51) / 21.0, 0, 1)), 9)
        bare = (k, j) == (1, 0)
        m.fill((r < w) & (gx > -51) & (gx < 40), "war_gun" if bare else ("olive2" if k != 2 else "ivory2"))
        if not bare:
            m.fill((r < w + 0.5) & (np.mod(gx + 60, 17) < 2) & (gx > -46) & (gx < 40), "bark2")
        else:
            m.fill((r < w + 0.4) & (np.abs(gx + 26) < 2), "ochre")
            m.fill((r < w + 0.4) & (np.abs(gx - 12) < 1.4), "umbra_violet")
        m.fill((np.abs(gz - 13) < 1) & (np.abs(gy - dy) < 12) & (gx > 38) & (gx < 50), "umbra_black2")
        m.fill((np.abs(gy - dy) < 1) & (np.abs(gz - 13) < 11) & (gx > 38) & (gx < 50), "umbra_black2")
    if k == 2:
        rnd = np.random.RandomState(14)
        for i in range(16):
            x, y = rnd.uniform(-22, 28), rnd.choice((-12, 12)) + rnd.uniform(-3, 3)
            m.box(x, y, 21, x + rnd.randint(3, 7), y + 1, 23, ("red2", "corv_navy", "umbra_violet", "leaf2")[i % 4])
    return m


def washing():
    """Washing and lanterns on the same line."""
    m = model(104, 18, 54)
    for x in (-50, 48):
        m.box(x, 0, 0, x + 2, 2, 52, "wood_warm2")
    line3(m, (-49, 1, 50), (0, 1, 44), "ivory2", r=0.5)
    line3(m, (0, 1, 44), (49, 1, 50), "ivory2", r=0.5)
    for i, (x, w, h, c) in enumerate(((-42, 12, 15, "red2"), (-18, 6, 11, "ivory2"), (-10, 6, 11, "ivory2"), (4, 14, 17, "teal2"), (32, 11, 13, "ochre2"))):
        z = 45 + abs(x) * 0.08
        m.box(x, 0, z - h, x + w, 2, z, c)
        if i in (0, 3):
            m.box(x - 3, 0, z - 6, x + w + 3, 2, z, c)
    for x, c in ((-26, "lamp_amber"), (22, "lamp_amber")):
        rod(m, x, 0, 3, 34, 41, c)
        rod(m, x, 0, 3.4, 41, 42, "umbra_black2")
    return m


def brew_camp():
    """Beans in tins, and a billy can."""
    m = counter(model(94, 30, 46), "wood_warm2", "lamp_amber")
    rod(m, -29, 0, 6, 15, 24, "steel2")
    line3(m, (-35, 0, 24), (-29, 0, 31), "steel2", r=0.7)
    line3(m, (-29, 0, 31), (-23, 0, 24), "steel2", r=0.7)
    rod(m, -29, 0, 4.8, 23, 24.6, "bark2")
    for i in range(7):
        x = -37 + i * 8.6
        rod(m, x, 7, 2.8, 28, 34, ("red2", "ochre2", "teal2", "red2")[i % 4])
        rod(m, x, 7, 2.9, 30, 32, "ivory2")
    for x, y, c in ((-14, 0, "red2"), (-7, -2, "ivory"), (18, 0, "teal2")):
        mug(m, x, y, 15, c)
    m.ellipsoid((5, 0, 17), (7, 4, 4), "wood_warm")
    m.box(9, -2, 15, 12, 2, 20, "ivory2")
    return m


# ================================================================ the Strix


def strix_deck():
    """Attic boards, old rugs one over the other, and a scatter of very small
    trees that got away."""
    d = small(9, 29, "bark2")
    d.plates(d.area(0, 0, 9, 5), (2.2, 4.5, 6.8), (3.4,), "umbra_black", "war_gun2")
    hab = d.area(0, 5, 9, 13)
    d.planks(hab, ("wood_warm2", "bark", "wood_warm2"), "bark2", 12, "x", 4)
    for x0, y0, x1, y1, a, c, c2 in ((0.5, 6.4, 4.2, 9.0, 0.09, "blue2", "ochre2"), (3.1, 6.9, 5.8, 9.2, -0.12, "red2", "ivory2")):
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        u, v = (d.X - cx) * np.cos(a) + (d.Y - cy) * np.sin(a), -(d.X - cx) * np.sin(a) + (d.Y - cy) * np.cos(a)
        w, h = (x1 - x0) / 2, (y1 - y0) / 2
        q = (np.abs(u) < w) & (np.abs(v) < h) & hab & (d.Y < 9.4)
        d.put(q, c, 1)
        d.put(q & (np.maximum(np.abs(u) / w, np.abs(v) / h) > 0.9), c2)
        d.put(q & (np.abs(np.mod(np.abs(u) + np.abs(v), 0.52) - 0.26) < 0.045) & (np.abs(u) < w * 0.8) & (np.abs(v) < h * 0.75), c2)
    wd = d.area(0, 13, 9, 21)
    d.put(wd, "war_gun2")
    d.plates(wd, (2.95, 6.05), (17.4,), "umbra_black", "hdeck")
    ho = d.area(0, 21, 9, 29)
    d.put(ho, "hdeck2")
    d.plates(ho, (1.05, 7.95), (23.9, 27.1), "dark", "hdeck")
    for x0 in (0.04, 8.04):
        frame(d, x0, 24.0, x0 + 0.92, 27.0, 0.05, "ochre2")
    X, Y = np.abs(d.X - 4.5), d.Y - 25.2                                        # the owl on the hold floor
    f = np.hypot(X / 1.75, Y / 1.55) < 1
    d.put(ho & (f | ((X > 0.75) & (X < 1.5) & (Y < -0.8) & (Y > -1.0 - (X - 0.75) * 1.5))), "ochre2")
    d.put(ho & f & (np.mod(np.hypot(X, Y + 2.2), 0.4) < 0.08) & (Y > 0.35), "umbra_black")
    e = np.hypot(X - 0.68, Y + 0.2)
    d.put(ho & (e < 0.66), "ivory2")
    d.put(ho & (e < 0.42), "umbra_black")
    d.put(ho & (np.hypot(X - 0.6, Y + 0.32) < 0.1), "ivory")
    d.put(ho & (Y > 0.1) & (Y < 0.62) & (X < (0.62 - Y) * 0.4), "ivory2")
    hazard(d, d.area(3.0, 28.7, 6.0, 28.96), "ochre2")
    d.wear(ho & (d.h == 0), "hdeck", 14, 7, 0.3)
    return d


def strix_table():
    """The table by the counter: a game half played, dice, crisps, six
    painted knights against one enormous lizard."""
    m = model(104, 84, 32)
    X, Y = K.xy(m)
    for x, y in ((-26, -10), (24, -10), (-26, 10), (24, 10)):
        m.box(x, y, 0, x + 3, y + 3, 13, "bark2")
    t = rr_mask(m, -33, -16, 33, 17, 3)
    m.g[t, 13:16] = M["wood_warm"]
    b = (X > -19) & (X < 17) & (Y > -10) & (Y < 12)
    m.g[b, 16] = M["leaf1"]
    m.g[b & (np.mod(X + 19, 6) < 1) | b & (np.mod(Y + 10, 6) < 1), 16] = M["olive2"]
    m.ellipsoid((7, 4, 20), (5, 3.4, 3.4), "teal2")                             # the lizard
    m.ellipsoid((2, 3, 24), (2.6, 2, 2), "teal2")
    line3(m, (11, 5, 19), (16, 9, 17), "teal2", r=1)
    m.box(0, 1, 24, 1, 2, 25, "red")
    for i, (x, y) in enumerate(((-14, 7), (-16, 0), (-11, -4), (-8, 2), (-5, -7), (-14, -8))):
        rod(m, x, y, 1.5, 17, 18, "umbra_black")
        rod(m, x, y, 1, 18, 21, "steel")
        m.box(x, y, 21, x + 1, y + 1, 23, ("red2", "gold", "corv_navy")[i % 3])
    for x, y, c in ((20, -5, "red2"), (23, -9, "ivory"), (21, -12, "umbra_violet")):
        m.box(x, y, 16, x + 3, y + 3, 19, c)
    rod(m, 26, 9, 5, 16, 19, "corv_navy")
    rod(m, 26, 9, 4, 18, 20, "ochre")
    mug(m, -27, 10, 16, "red2")
    mug(m, -27, -8, 16, "ivory")
    for x, y, c in ((-20, -32, "umbra_violet"), (10, -33, "ochre2"), (-10, 34, "red2"), (20, 33, "umbra_violet")):
        m.box(x - 6, y - 5, 0, x + 6, y + 5, 8, "bark2")
        cushion(m, x - 7, y - 6, x + 7, y + 6, 8, 11, c, r=2)
    return m


def village():
    """Tomorrow's job, one to a thousand: a harbour under a hill, every house
    with a light in it, a cotton-wool cloud, and a tiny Strix on a wire."""
    m = model(150, 106, 52)
    X, Y = K.xy(m)
    m.box(-68, -44, 0, 68, 46, 12, "bark2")
    for x in range(-64, 60, 22):
        front(m, x, x + 19, 2, 10, "wood_warm2")
        front(m, x + 8, x + 11, 5, 7, "ochre2", proud=1)
    m.box(-70, -46, 12, 70, 48, 14, "wood_warm")
    b = (np.abs(X) < 66) & (Y > -42) & (Y < 44)
    hgt = np.clip(24 * np.exp(-(((X + 38) / 26.0) ** 2 + ((Y - 20) / 20.0) ** 2)) + 9 * np.exp(-(((X - 6) / 20.0) ** 2 + ((Y - 34) / 12.0) ** 2)) + 1.5 * np.sin(X * 0.2) * np.cos(Y * 0.17), 0, 30)
    sea = b & (Y < -8 + 9 * np.sin(X * 0.05) - np.clip(X, 0, 60) * 0.12)
    for i, j in zip(*np.nonzero(b)):
        if sea[i, j]:
            m.g[i, j, 14] = M["corv_navy" if (i * 3 + j * 5) % 23 else "teal2"]
        else:
            k = 15 + int(hgt[i, j])
            m.g[i, j, 14:k] = M["bark"]
            m.g[i, j, k - 1:k + 1] = M["hdeck3" if hgt[i, j] > 18 else ("leaf2" if (i // 3 + j // 4) % 3 else "leaf1")]
    shore = b & ~sea & (np.abs(Y + 8 - 9 * np.sin(X * 0.05) + np.clip(X, 0, 60) * 0.12) < 3)
    H = m.heights()
    for i, j in zip(*np.nonzero(shore)):
        m.g[i, j, H[i, j] - 1] = M["ter_sand"]
    rnd = np.random.RandomState(17)

    def at(x, y):
        i, j = np.argmin(np.abs(X[:, 0] - x)), np.argmin(np.abs(Y[0] - y))
        return H[i, j]
    for k in range(24):
        x, y = rnd.uniform(-20, 58), rnd.uniform(2, 38)
        z = at(x, y)
        w, h = rnd.randint(4, 7), rnd.randint(4, 9)
        m.box(x, y, z, x + w, y + w, z + h, "ivory2" if k % 3 else "ochre2")
        for q in range(3):
            m.box(x + q * 0.8, y - 0.5, z + h + q, x + w - q * 0.8, y + w + 0.5, z + h + q + 1, "red2" if k % 4 else "corv_navy")
        front_y = y - 1
        m.box(x + 1, front_y, z + 2, x + 2, y + 1, z + 4, "lamp_amber")
        m.box(x + w - 2, front_y, z + 2, x + w - 1, y + 1, z + 4, "lamp_amber")
    for k in range(20):
        x, y = rnd.uniform(-64, -12), rnd.uniform(2, 40)
        z = at(x, y)
        for q in range(5):
            rod(m, x, y, 2.4 - q * 0.45, z + q, z + q + 1, "leaf1")
    m.box(8, -24, 14, 12, 0, 17, "wood_warm2")                                  # a quay, boats, a lighthouse
    m.box(12, -24, 14, 28, -21, 17, "wood_warm2")
    for x, y, c in ((20, -31, "red2"), (-14, -24, "ivory"), (44, -28, "ochre")):
        m.box(x - 5, y - 2, 15, x + 5, y + 2, 17, c)
        m.box(x - 1, y, 17, x, y + 1, 23, "bark")
        m.box(x, y, 18, x + 3, y + 1, 22, "ivory")
    rod(m, -52, -12, 4, 14, 18, "hdeck3")
    for q in range(5):
        rod(m, -52, -12, 2.6 - q * 0.2, 18 + q * 3, 21 + q * 3, "ivory" if q % 2 else "red2")
    rod(m, -52, -12, 2, 33, 36, "lamp_amber")
    for x, y, r in ((-30, -26, 6), (-23, -24, 5), (-37, -24, 4.6)):
        m.ellipsoid((x, y, 43), (r, r * 0.7, 3), "ivory")
    line3(m, (30, 16, 14), (30, 16, 40), "steel", r=0.5)
    m.ellipsoid((30, 14, 41), (2, 6, 1.4), "umbra_black")
    m.box(20, 12, 41, 41, 16, 42, "umbra_black")
    m.box(24, 7, 41, 37, 9, 42, "umbra_black")
    for x, y, c in ((-10, -14, "red"), (24, 12, "red"), (48, 4, "red")):        # pins
        z = at(x, y)
        line3(m, (x, y, z), (x, y, z + 11), "steel", r=0.4)
        rod(m, x, y, 1.8, z + 11, z + 14, c)
    return m


def paints():
    """Paint pots in rainbow order, a lens on an arm, and a dragon with only
    its feet done."""
    m = model(104, 28, 50)
    m.box(-49, -5, 0, 49, 10, 14, "bark")
    m.box(-50, -7, 14, 50, 11, 16, "wood_warm")
    for x in (-46, -22, 20):
        front(m, x, x + 21, 3, 11, "wood_warm2", proud=1)
        front(m, x + 9, x + 12, 6, 8, "ochre2", proud=2)
    cols = ("red2", "red", "orange", "ochre", "gold", "leaf2", "leaf1", "teal2", "blue2", "corv_navy", "umbra_violet", "oru_lilac", "neon_pink2", "ivory", "hdeck3", "umbra_black")
    for r in range(3):
        m.box(-47, 4 + r * 2, 22 + r * 8, 25, 10, 23 + r * 8, "wood_warm2")
        for i in range(12):
            rod(m, -44 + i * 6, 5 + r, 2, 23 + r * 8, 27 + r * 8, cols[(i + r * 5) % 16])
            rod(m, -44 + i * 6, 5 + r, 1.6, 27 + r * 8, 28 + r * 8, "ivory2")
    m.box(-28, -5, 16, 0, 2, 17, "leaf1")
    m.ellipsoid((-13, -1, 23), (5, 3, 4), "hdeck3")                              # the dragon
    line3(m, (-17, -1, 25), (-22, -2, 31), "hdeck3", r=1.4)
    m.ellipsoid((-23, -2, 32), (2.4, 1.6, 1.6), "hdeck3")
    for s in (-1, 1):
        line3(m, (-12, s, 26), (-6, s * 3, 35), "hdeck3", r=1)
    for x in (-16, -10):
        m.box(x, -3, 17, x + 2, -1, 20, "red2")
    line3(m, (38, 6, 16), (40, 5, 36), "steel2", r=1)
    line3(m, (40, 5, 36), (20, -3, 34), "steel2", r=1)
    rod(m, 17, -3, 6, 33, 35, "steel")
    rod(m, 17, -3, 4.6, 32, 36, "lamp_white")
    rod(m, 9, -3, 2.6, 16, 22, "glass")
    for dx in (-1, 0, 1):
        line3(m, (9 + dx, -3, 19), (9 + dx * 3, -3, 29), "wood_warm", r=0.4)
    m.box(30, -4, 16, 40, 2, 18, "ivory")
    return m


def owls():
    """Two bombs, nose to tail on one rail, each with big painted eyes. The
    front one is Marmalade. The other one is Mister Tibbs."""
    m = model(72, 192, 38)
    gx, gy, gz = m._grid()
    for x in (-22, 18):
        m.box(x, -93, 0, x + 4, 93, 4, "gunmetal2")
        m.box(x, -93, 4, x + 4, 93, 5, "steel2")
    for y in range(-91, 90, 18):
        m.box(-26, y, 0, 26, y + 5, 2, "umbra_black")
    for y0, c, c2, eye in ((-46, "ochre2", "bark", "gold"), (47, "war_gun", "ivory2", "teal_glow")):
        m.box(-16, y0 - 22, 4, 16, y0 - 14, 9, "red2")
        m.box(-16, y0 + 12, 4, 16, y0 + 20, 9, "red2")
        v = gy - y0
        r = np.hypot(gx, gz - 18)
        w = np.where(v > 24, 14 * np.sqrt(np.clip(1 - ((v - 24) / 22.0) ** 2, 0, 1)), np.where(v < -16, 14 + (v + 16) * 0.24, 14))
        q = (r < w) & (v > -46) & (v < 46)
        m.fill(q, c)
        m.fill(q & (gz > 20) & (np.mod(np.hypot(gx, (v + 60)), 8) < 2) & (v < 6) & (v > -30), c2)          # feathers
        for s in (-1, 1):
            e = np.hypot(gx - s * 6.5, v - 22)
            up = q & (gz > 24)
            m.fill(up & (e < 6), "ivory")
            m.fill(up & (e < 4), eye)
            m.fill(up & (e < 2), "umbra_black")
        m.fill(q & (gz > 24) & (np.abs(gx) < (36 - v) * 0.35) & (v > 26) & (v < 36), "orange")
        for ang in (0, 1):
            u, t = (gx, gz - 18) if ang == 0 else (gz - 18, gx)
            m.fill((np.abs(t) < 1) & (np.abs(u) < 18) & (v > -48) & (v < -30) & (gz > 4), "umbra_black2")
    return m


def kits():
    """Boxes of kits not yet built, and one that is, finally: a whole
    carrier, on the top where you can see it."""
    m = model(112, 26, 56)
    m.box(-53, 7, 0, 53, 10, 46, "bark2")
    for z in (0, 14, 28, 42):
        m.box(-53, -3, z, 53, 10, z + 2, "wood_warm2")
    rnd = np.random.RandomState(9)
    for z in (2, 16, 30):
        x = -51
        while x < 44:
            w = rnd.randint(12, 24)
            zz = z
            for k in range(rnd.randint(1, 4)):
                h = rnd.randint(3, 5)
                if zz + h > z + 12 or x + w > 52:
                    break
                c = ("red2", "teal2", "ochre2", "ivory2", "corv_navy", "umbra_violet")[rnd.randint(6)]
                front(m, x, x + w, zz, zz + h, c, proud=0)
                m.box(x, -2, zz, x + w, 7, zz + h, c)
                front(m, x + 2, x + 6, zz + 1, zz + h - 1, "ivory" if c != "ivory2" else "red2", proud=1)
                zz += h
            x += w + 1
    m.box(-34, 0, 44, 34, 6, 47, "hdeck3")
    m.box(-40, 1, 46, 40, 5, 48, "hdeck")
    m.box(6, 1, 48, 18, 5, 53, "hdeck3")
    m.box(10, 2, 53, 12, 4, 56, "red2")
    for x in (-30, -20, -10):
        m.box(x, 2, 48, x + 5, 4, 49, "corv_navy")
    return m


def brew_strix():
    """Cocoa, and biscuits hidden behind a sign that says NAILS."""
    m = counter(model(94, 30, 46), "wood_warm", "lamp_amber")
    rod(m, -29, 0, 6, 15, 23, "ivory2")
    rod(m, -29, 0, 6.2, 18, 20, "corv_navy")
    rod(m, -29, 0, 4.8, 22, 23.4, "bark")
    for x, y, c in ((-15, 1, "red2"), (-9, -2, "corv_navy"), (-3, 1, "ochre2"), (3, -2, "red2")):
        mug(m, x, y, 15, c)
        m.box(x - 1, y - 1, 18, x + 1, y + 1, 20, "ivory")
    m.box(11, -3, 15, 23, 5, 24, "steel2")
    front(m, 12, 22, 18, 22, "ivory", proud=1)
    front(m, 14, 20, 19, 20, "umbra_black", proud=2)
    for i in range(7):
        x = -37 + i * 8.6
        rod(m, x, 7, 2.8, 28, 33 + i % 3, ("bark", "ochre2", "ivory2")[i % 3])
    return m


PIECES = {
    "nightjar": {"booth": booth, "records": records, "sofa": sofa, "drum": drum, "mast": mast, "amps": amps, "rack": rack, "brew": brew_radio,
                 "cot_a": lambda: cot(UMB, "umbra_black", "ivory2", "neon_pink2", "ochre2", None, 5),
                 "cot_b": lambda: cot(UMB, "umbra_black", "ivory2", "umbra_violet", "ivory2", book, 9),
                 "cot_c": lambda: cot(UMB, "umbra_black", "ivory2", "ochre2", "umbra_black2", None, 11)},
    "blackcap": {"table": dark_table, "prints": prints, "enlarger": enlarger, "camera": camera, "film": light_table, "needle": needle, "brew": brew_photo,
                 "cot_a": lambda: cot(UMB, "umbra_black", "ivory2", "red2", "umbra_black2", None, 6),
                 "cot_b": lambda: cot(UMB, "umbra_black", "ivory2", "war_gun", "red2", book, 8)},
    "hawkmoth": {"bower": bower, "moonlamp": moonlamp, "beds": beds, "pond": pond, "eggs": eggs, "cases": cases, "brew": brew_garden,
                 "silk_a": lambda: cocoon_silk("umbra_violet"), "silk_b": lambda: cocoon_silk("leaf2")},
    "duskwing": {"fire": camp_fire, "tent_a": lambda: tent("ochre2", "red2", "lamp_amber"), "tent_b": lambda: tent("teal2", "ivory2", "lamp_amber"),
                 "canoe": canoe, "bay_a": lambda: rack_pair(0), "bay_b": lambda: rack_pair(1), "bay_c": lambda: rack_pair(2), "line": washing, "brew": brew_camp},
    "strix": {"game": strix_table, "village": village, "paints": paints, "owls": owls, "kits": kits, "brew": brew_strix,
              "cot_a": lambda: cot(UMB, "bark", "ivory2", "corv_navy", "ochre2", bear, 5),
              "cot_b": lambda: cot(UMB, "bark", "ivory2", "red2", "ivory2", book, 9)},
}
DECKS = {"nightjar": nightjar_deck, "blackcap": blackcap_deck, "hawkmoth": hawkmoth_deck, "duskwing": duskwing_deck, "strix": strix_deck}
