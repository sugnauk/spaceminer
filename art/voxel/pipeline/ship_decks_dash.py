"""Galaxy at Large: the hand-drawn decks of seven more small ships
(vx_sk_<ship>_*). Same rules as ship_decks.py, which builds them; plans in
godot/src/stations/ship_decks_dash.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| talon | a sign painter's shop between races | panel (half painted), pots, stool |
| swift | a surf shack | boards, lounger, cooler |
| vesper | a quiet room for tea | tea, screen, bonsai |
| gemini | shared by twins, with a line down the middle | cot_a, tidy (hers), cot_b, mess (his) |
| barnacle | a diver's boat | dory (bed), suit, pool, shells |
| outrider | the night shift | snacks, desk, cones |
| gaff | a raider's haul | chest, barrel, perch, winch, cot |
"""

from ship_decks import K, M, S, cushion, front, line3, model, np, rod, rr_mask
from ship_decks_medium import cot, mug
from ship_decks_small import blob, checks, grain, hazard, small, tread

# ================================================================ the Talon


def talon_deck():
    """Bare plate gone over with whatever was left in the tin: flames licking
    back from the seat, a chequered end, drips and ring marks everywhere."""
    d = small(7, 11, "war_gun2")
    al = d.area(0, 0, 7, 11)
    d.plates(al, (1.5, 5.5), (5.0, 7.4, 10.0), "war_gun", "hdeck")
    a = np.abs(d.X - 3.5)
    lick = 8.6 + 0.9 * np.cos(a * 5.2) - a * 0.9
    for k, c in ((0.0, "red2"), (0.42, "rust"), (0.84, "ochre"), (1.2, "ivory2")):
        d.put(al & (d.Y > 4.2) & (a < 1.5 - k * 0.7) & (d.Y < lick - k), c)
    d.put(al & (a < 1.52) & (np.abs(d.Y - lick) < 0.05), "war_gun")
    checks(d, d.area(0, 9.95, 7, 10.7), "ivory2", "war_gun", 11)
    rnd = np.random.RandomState(8)
    for i in range(34):                                                       # drips
        x, y = (rnd.uniform(0.2, 2.0) if i % 2 else rnd.uniform(5.0, 6.8)), rnd.uniform(5.6, 9.6)
        c = ("red2", "blue2", "ochre", "ivory2", "teal", "neon_pink2")[i % 6]
        d.put(np.hypot(d.X - x, d.Y - y) < rnd.uniform(0.03, 0.11), c)
    for x, y in ((5.4, 8.7), (1.7, 9.2), (6.3, 6.0)):
        d.put(d.ring(x, y, 0.13, 0.17), "ivory2")
    d.wear(al & (d.h == 0), "hdeck", 14, 3, 0.4)
    return d


def panel():
    """Somebody's wing on two trestles, a tiger half finished on it."""
    m = model(58, 112, 34)
    X, Y = K.xy(m)
    for y in (-34, 32):
        for x in (-20, 18):
            line3(m, (x, y - 5, 0), (x, y, 16), "wood_warm2", r=1.1)
            line3(m, (x, y + 5, 0), (x, y, 16), "wood_warm2", r=1.1)
        m.box(-23, y - 1, 15, 23, y + 2, 18, "wood_warm")
    w = (np.abs(X + Y * 0.12) < 21 - np.maximum(Y - 14, 0) * 0.32) & (np.abs(Y) < 50)
    m.g[w, 18:20] = M["ivory2"]
    m.g[w & ~K.erode(w, 1), 18:20] = M["steel"]
    done = w & (Y > -8 + 4 * np.sin(X * 0.4)) & K.erode(w, 2)
    m.g[done, 19] = M["rust"]
    m.g[done & (np.mod(Y + 5 * np.sin(X * 0.32), 9) < 2.6) & (np.abs(X) > 4), 19] = M["war_gun"]
    for x in (-7, 7):                                                         # its eyes
        e = np.hypot(X - x, (Y - 22) * 1.4) < 3.4
        m.g[e & w, 19] = M["ochre"]
        m.g[(np.abs(X - x) < 1) & (np.abs(Y - 22) < 2), 19] = M["war_gun"]
    m.g[(np.abs(X) < 3.4 - np.abs(Y - 13) * 0.6), 19] = M["neon_pink2"]
    m.g[w & (Y < -10) & (np.mod(Y + 5 * np.sin(X * 0.32), 9) < 1) & K.erode(w, 3), 19] = M["hdeck2"]
    rod(m, 13, -30, 4, 20, 25, "steel2")
    rod(m, 13, -30, 3, 24, 25.4, "rust")
    line3(m, (13, -30, 25), (6, -22, 29), "wood_warm", r=0.7)
    return m


def pots():
    """Forty tins and the colour of every ship on the pad down their sides."""
    m = model(66, 34, 40)
    m.box(-31, -9, 0, 31, 12, 12, "war_gun2")
    front(m, -29, 29, 2, 10, "war_gun")
    m.box(-32, -10, 12, 32, 13, 14, "wood_warm")
    m.box(-31, 9, 14, 31, 13, 28, "wood_warm2")
    m.box(-31, 3, 25, 31, 13, 27, "wood_warm")
    C = ("red2", "rust", "ochre", "teal", "blue2", "neon_pink2", "ivory2", "olive", "umbra_violet")
    for i in range(9):
        x = -27 + i * 6.7
        rod(m, x, 8, 2.8, 27, 33, "steel2")
        rod(m, x, 8, 2.1, 32, 33.4, C[i])
        front(m, int(x) - 1, int(x) + 1, 29, 32, C[i])
        if i % 3 != 1:
            rod(m, x + 1, -2, 3, 14, 20, "steel")
            rod(m, x + 1, -2, 2.2, 19, 20.4, C[(i * 4 + 2) % 9])
            front(m, int(x), int(x) + 2, 15, 19, C[(i * 4 + 2) % 9])
    for i, x in enumerate((-21, -19, -17, 6, 8)):
        line3(m, (x, 1, 14), (x + i % 3 - 1, 4, 24), "wood_warm", r=0.6)
        m.box(x - 1, 3, 23, x + 1, 5, 26, C[i])
    return m


def stool():
    m = model(24, 24, 18)
    rod(m, 0, 0, 2, 0, 10, "gunmetal2")
    rod(m, 0, 0, 7, 0, 2, "gunmetal")
    rod(m, 0, 0, 8, 10, 13, "red2")
    for x, y, c in ((-3, 2, "ochre"), (4, -2, "teal"), (1, 5, "ivory2")):
        rod(m, x, y, 1.5, 12, 13.3, c)
    return m


# ================================================================ the Swift


def swift_deck():
    """Sand that never quite sweeps out, a boardwalk, and the sea painted
    down one side of it."""
    d = small(5, 10, "ter_sand")
    al = d.area(0, 0, 5, 10)
    n = grain(d, 4)
    d.put(al & (n > 0.86), "ivory2")
    d.put(al & (n < 0.08), "wood_warm")
    br = d.area(0, 0, 5, 5)
    d.planks(br, ("fabric_oat", "ivory2", "fabric_oat"), "wood_warm2", 9, "x", 3)
    sea = d.X - 3.55 - 0.22 * np.sin(d.Y * 2.1) - 0.08 * np.sin(d.Y * 6)
    ho = d.area(0, 5, 5, 10)
    d.put(ho & (sea > 0), "teal")
    d.put(ho & (sea > 0.45), "teal2")
    d.put(ho & (sea > 0.95), "blue2")
    d.put(ho & (np.abs(sea) < 0.07), "ivory", 1)
    d.put(ho & (sea > 0.2) & (np.abs(np.mod(sea * 2.1 + 0.2 * np.sin(d.Y * 5), 1) - 0.5) < 0.05), "ice_blue")
    walk = ho & (np.abs(d.X - 2.45) < 0.62)
    d.put(walk, "wood_warm", 1)
    d.put(walk & (np.mod(d.Y * 4, 1) < 0.1), "bark2", 0)
    for x, y in ((0.55, 8.6), (1.35, 6.1)):                                    # starfish
        t = np.arctan2(d.Y - y, d.X - x)
        d.put(np.hypot(d.X - x, d.Y - y) < 0.11 + 0.07 * np.cos(t * 5), "fabric_rust", 1)
    for i in range(5):
        q = ((d.X - 1.1 - (i % 2) * 0.24) / 0.07) ** 2 + ((d.Y - 9.4 + i * 0.5) / 0.12) ** 2 < 1
        d.put(q, "wood_warm")
    return d


def boards():
    """Three boards for three kinds of wave she has never had time for."""
    m = model(40, 108, 34)
    X, Y = K.xy(m)
    for y in (-34, 30):
        m.box(-17, y, 0, 17, y + 3, 5, "wood_warm2")
        for x in (-17, -6, 5, 15):
            m.box(x, y, 5, x + 2, y + 3, 15, "wood_warm")
    for x0, ln, a, b in ((-11, 50, "helix_cyan", "ivory"), (0, 44, "ochre", "red2"), (11, 38, "neon_pink2", "ivory2")):
        half = 4.6 * np.sqrt(np.clip(1 - np.abs(Y / ln) ** 2.6, 0, 1))
        q = np.abs(X - x0) < half
        m.g[q, 12:14] = M[a]
        m.g[q & (np.abs(X - x0) < 1), 13] = M[b]
        m.g[q & (np.abs(np.mod(Y + X, 26) - 13) < 2.4), 13] = M[b]
        m.box(x0, -ln + 6, 14, x0 + 1, -ln + 11, 19, b)
    return m


def lounger():
    """A striped chair under a paper parasol, and a coconut with a straw."""
    m = model(40, 66, 48)
    X, Y = K.xy(m)
    for x in (-10, 8):
        line3(m, (x, -26, 0), (x, 18, 14), "wood_warm", r=1.1)
        line3(m, (x, 14, 0), (x, 6, 12), "wood_warm2", r=1)
    for i, j in zip(*np.nonzero((np.abs(X + 1) < 9) & (Y > -25) & (Y < 19))):
        z = int(4 + (Y[i, j] + 25) * 0.27)
        m.g[i, j, z:z + 2] = M["teal" if int(X[i, j] + 40) % 6 < 3 else "ivory"]
    cushion(m, -8, 10, 6, 18, 14, 18, "ochre", r=3)
    line3(m, (13, 20, 0), (10, 16, 40), "wood_warm2", r=1)
    e = np.hypot(X - 8, Y - 16)
    for i, j in zip(*np.nonzero((e < 13) & (Y > 5))):
        z = int(43 - e[i, j] ** 2 * 0.05)
        t = int((np.degrees(np.arctan2(Y[i, j] - 16, X[i, j] - 8)) + 180) // 45)
        m.g[i, j, z - 1:z + 1] = M["red2" if t % 2 else "ivory"]
    m.box(9, -14, 0, 18, -5, 8, "wood_warm2")
    m.ellipsoid((13, -9, 11), (4, 4, 4), "bark2")
    rod(m, 13, -9, 2.4, 13, 14.4, "ivory")
    line3(m, (13, -9, 14), (16, -6, 20), "neon_pink2", r=0.6)
    return m


def cooler():
    m = model(34, 26, 24)
    m.box(-14, -8, 0, 14, 9, 14, "red2")
    front(m, -14, 14, 5, 8, "ivory")
    m.box(-15, -9, 14, 15, 10, 17, "ivory")
    m.box(-10, -4, 17, -2, 4, 21, "ochre")                                     # a radio
    front(m, -9, -6, 18, 20, "gunmetal")
    line3(m, (-3, 3, 20), (2, 6, 23), "steel", r=0.5)
    rod(m, 7, 0, 2, 17, 22, "teal")
    rod(m, 11, 3, 2, 17, 22, "teal")
    return m


# ================================================================ the Vesper


def vesper_deck():
    """Straw mats laid the way they should be, black cloth at every edge, and
    a strip of raked gravel nobody may step on."""
    d = small(7, 11, "umbra_black2")
    br = d.area(0, 0, 7, 5)
    d.plates(br, (2.3, 4.7), (3.4,), "umbra_black", "war_gun2")
    ha = d.area(0, 5, 7, 10)
    n = grain(d, 6)
    M_ = ((0, 5, 2.4, 6.2), (2.4, 5, 4.6, 6.2), (4.6, 5, 7, 7.4), (0, 6.2, 1.2, 8.6), (1.2, 6.2, 3.4, 7.4), (3.4, 6.2, 4.6, 8.6),
          (1.2, 7.4, 3.4, 8.6), (4.6, 7.4, 5.8, 10), (5.8, 7.4, 7, 10), (0, 8.6, 2.4, 10), (2.4, 8.6, 4.6, 10))
    for k, (x0, y0, x1, y1) in enumerate(M_):
        q = d.area(x0, y0, x1, y1) & ha
        tall = y1 - y0 > x1 - x0
        d.put(q, "fabric_oat")
        d.put(q & (((d.v if tall else d.u) % 3) == 0), "ter_sand")
        d.put(q & (n > 0.93), "ter_sand")
        e = d.area(x0 + 0.07, y0 + 0.07, x1 - 0.07, y1 - 0.07)
        d.put(q & ~e, "umbra_black", 1)
        d.put(q & ~e & (((d.u + d.v) % 14) < 2), "umbra_violet", 1)
    g = d.area(5.9, 7.7, 6.95, 9.9, 0.2)
    d.put(g, "ivory2")
    d.put(g & (np.mod(np.hypot(d.X - 6.42, (d.Y - 8.8) * 0.8) * 5, 1) < 0.3), "ter_conc2")
    for x, y, r in ((6.35, 8.8, 0.2), (6.6, 9.35, 0.12)):
        d.put(blob(d, x, y, r, r * 0.8, 0.1), "rock2", 2)
    ho = d.area(0, 10, 7, 11)
    d.put(ho, "umbra_black2")
    d.put(d.area(2.2, 10.1, 4.8, 10.18), "umbra_violet")
    return d


def tea():
    """A low black table: an iron pot over a small flame, two cups, one of
    them always for whoever isn't there. Two flat cushions."""
    m = model(62, 86, 26)
    X, Y = K.xy(m)
    for y, c in ((30, "umbra_violet"), (-30, "red_dark")):
        cushion(m, -10, y - 9, 10, y + 9, 0, 4, c, r=5)
        m.g[(np.hypot(X, Y - y) < 1.4), 4] = M["ochre2"]
    t = rr_mask(m, -23, -15, 23, 15, 5)
    m.g[t, 8:10] = M["umbra_black"]
    m.g[t & ~K.erode(t, 1), 9] = M["red_dark"]
    for x in (-18, 15):
        m.box(x, -10, 0, x + 3, 10, 8, "umbra_black2")
    rod(m, 12, 2, 6, 10, 12, "gunmetal")
    rod(m, 12, 2, 3, 12, 13, "ember")
    m.ellipsoid((12, 2, 17), (6.4, 6.4, 4.6), "war_gun")
    rod(m, 12, 2, 2, 21, 23, "gunmetal2")
    line3(m, (17, 2, 18), (21, 1, 21), "war_gun", r=1)
    for x, y in ((-4, 9), (-4, -9)):
        rod(m, x, y, 3, 10, 14, "teal")
        rod(m, x, y, 2.1, 13, 14.2, "leaf2")
    m.box(-18, -3, 10, -12, 3, 11, "wood_warm")
    for i in range(3):
        m.ellipsoid((-16.5 + i * 1.8, -1 + i % 2 * 2, 12), (1.5, 1.5, 1.5), ("ivory", "neon_pink2", "leaf2")[i])
    return m


def screen():
    """Four paper panels: a moon, reeds, and one heron going home."""
    m = model(92, 24, 52)
    for k in range(4):
        x0 = -44 + k * 22
        y0, y1 = (4, -4) if k % 2 else (-4, 4)
        for i in range(22):
            y = int(round(y0 + (y1 - y0) * i / 21.0))
            x = x0 + i
            edge = i in (0, 1, 20, 21)
            m.box(x, y, 0, x + 1, y + 2, 46, "umbra_black" if edge else "ivory2")
            if edge:
                continue
            m.box(x, y, 0, x + 1, y + 2, 4, "umbra_black")
            m.box(x, y, 44, x + 1, y + 2, 46, "umbra_black")
            u = x + 44
            for z in range(4, 44):
                c = None
                if (u - 62) ** 2 + (z - 31) ** 2 < 70:
                    c = "ochre2"
                if z < 13 + 4 * np.sin(u * 0.9) and u % 5 == 2 or z < 8 + 2 * np.sin(u * 0.2):
                    c = "teal2"
                if abs(z - 28 - abs(u - 26) * 0.55) < 1.2 and abs(u - 26) < 9:
                    c = "umbra_violet"
                if c:
                    m.box(x, y, z, x + 1, y + 1, z + 1, c)
    return m


def bonsai():
    """Older than the ship, and it has had better care."""
    m = model(44, 34, 46)
    m.box(-16, -9, 0, 16, 9, 12, "umbra_black2")
    m.box(-17, -10, 12, 17, 10, 14, "umbra_black")
    m.box(-11, -6, 14, 9, 6, 19, "st_teal2")
    m.box(-10, -5, 18, 8, 5, 20, "leaf2")
    line3(m, (-4, 0, 19), (2, 1, 27), "bark", r=1.8)
    line3(m, (2, 1, 27), (-6, 0, 33), "bark", r=1.4)
    line3(m, (2, 1, 27), (9, 0, 31), "bark", r=1.1)
    for x, y, z, r in ((-7, 0, 36, 7), (1, 1, 39, 6), (10, 0, 33, 5.4), (-12, 0, 31, 4)):
        m.ellipsoid((x, y, z), (r, r * 0.8, r * 0.45), "pine1")
        m.ellipsoid((x - 1, y, z + 1.4), (r * 0.7, r * 0.6, r * 0.34), "leaf1")
    m.box(12, -4, 14, 16, -1, 16, "red_dark")
    line3(m, (11, -7, 14), (15, -6, 15), "steel", r=0.6)
    return m


# ================================================================ the Gemini


def gemini_deck():
    """One line of tape from the bridge to the ramp. Hers is swept. His isn't."""
    d = small(7, 11, "hdeck2")
    br = d.area(0, 0, 7, 5)
    d.plates(br, (2.3, 4.7), (3.4,), "hdeck", "hdeck3")
    al = d.area(0, 5, 7, 11)
    a, b = al & (d.X < 3.5), al & (d.X >= 3.5)
    checks(d, a, "corv_navy2", "corv_navy", 16)
    d.put(a & (d.u % 32 == 0) | a & (d.v % 32 == 0), "corv_gold2")
    d.put(b, "wood_warm2")
    d.planks(b, ("wood_warm2", "bark2", "wood_warm"), "bark", 8, "y", 5)
    q = d.area(0.35, 6.0, 2.7, 8.4, 0.1)
    d.put(q, "corv_navy", 1)
    d.put(q & ~d.area(0.47, 6.12, 2.58, 8.28, 0.1), "corv_gold2", 1)
    q = blob(d, 5.2, 7.5, 1.35, 0.95, 0.24)                                    # a rug that was once an animal, or a joke
    d.put(q & b, "fabric_rust", 1)
    d.put(q & b & (np.mod(d.X * 3 + np.sin(d.Y * 6) * 0.4, 1) < 0.35), "war_gun", 1)
    rnd = np.random.RandomState(3)
    for i in range(26):
        x, y = rnd.uniform(3.8, 6.8), rnd.uniform(5.6, 10.8)
        d.put(d.line(x, y, x + rnd.uniform(-0.16, 0.16), y + rnd.uniform(-0.1, 0.1), 0.06), ("ivory2", "red2", "ochre", "teal")[i % 4])
    tape = al & (np.abs(d.X - 3.5 - 0.03 * np.sin(d.Y * 3)) < 0.07)
    d.put(tape, "opt_yellow", 1)
    d.text("7A", 1.2, 9.5, 3, "corv_gold2")
    d.text("7B", 5.2, 9.45, 3, "red2")
    return d


def cot_a():
    m = cot(S["war"], "corv_navy2", "ivory2", "corv_navy", "corv_gold2")
    return m


def cot_b():
    """Not made. Not this week either."""
    m = cot(S["war"], "wood_warm2", "fabric_oat", "red2", "ochre")
    for x, y, z, r, c in ((-6, -8, 15, 9, "red2"), (5, -16, 15, 8, "ochre"), (8, 4, 14, 6, "fabric_oat"), (-9, -24, 13, 6, "teal")):
        m.ellipsoid((x, y, z), (r, r * 0.8, 4.4), c)
    m.box(-4, 14, 14, 6, 20, 16, "war_gun")
    m.box(-3, 15, 16, 5, 19, 16.6, "cyan_dim")
    return m


def tidy():
    """Her end: one plant, one lamp, and model ships in order of size."""
    m = model(64, 24, 42)
    m.box(-30, -7, 0, 30, 9, 14, "corv_navy2")
    front(m, -28, -1, 2, 12, "corv_navy")
    front(m, 1, 28, 2, 12, "corv_navy")
    m.box(-31, -8, 14, 31, 10, 16, "corv_gold2")
    m.box(-30, 5, 16, 30, 9, 38, "corv_navy")
    m.box(-30, -1, 27, 30, 9, 29, "corv_gold2")
    for i in range(5):
        x, r = -24 + i * 10, 2 + i * 0.6
        for dx in range(int(-r * 1.6), int(r * 1.6) + 1):
            h = r * (1 - abs(dx) / (r * 1.8))
            m.box(x + dx, 1 - h, 31, x + dx + 1, 1 + h, 33, "ivory2" if i % 2 else "steel")
        m.box(x, 0, 29, x + 1, 2, 31, "corv_gold")
    for i, c in enumerate(("red2", "teal", "ochre", "blue2", "ivory2", "olive")):
        m.box(-26 + i * 3, 0, 16, -24 + i * 3, 5, 26 - i, c)
    rod(m, 6, 0, 3, 16, 20, "ivory2")
    m.ellipsoid((6, 0, 23), (4, 4, 3.6), "leaf2")
    rod(m, 22, 1, 3, 16, 17, "corv_gold")
    line3(m, (22, 1, 17), (18, 0, 24), "corv_gold", r=0.7)
    rod(m, 18, 0, 3, 23, 26, "lamp_amber")
    return m


def mess():
    """His: a guitar with four strings, a tape machine that never stops, socks, noodles."""
    m = model(64, 34, 40)
    X, Y = K.xy(m)
    m.box(-29, -2, 0, 4, 12, 12, "wood_warm2")
    for z in (3, 8):
        front(m, -29, 4, z, z + 3, "wood_warm")
    m.box(-30, -3, 12, 5, 13, 14, "bark2")
    for i, (x, y, c) in enumerate(((-24, 6, "red2"), (-17, 3, "ivory2"), (-12, 7, "teal"))):
        m.box(x - 3, y - 3, 14, x + 3, y + 3, 17 + i % 3 * 2, c)
    m.box(-8, 0, 14, 6, 10, 18, "steel2")                                      # the tapes are for this
    m.box(-7, 1, 17, 5, 9, 18, "war_gun")
    for x in (-4, 2):
        rod(m, x, 6, 3, 18, 20, "ivory2")
        m.box(x - 3, 5, 19, x + 3, 7, 20, "red2")
        rod(m, x, 6, 1, 19, 20, "dark")
    m.box(-6, 0, 15, -4, 1, 16, "lamp_green")
    m.box(-2, 0, 15, 4, 1, 16, "ivory")
    rod(m, -18, 4, 3, 17, 22, "ivory")
    for i in range(3):
        line3(m, (-19 + i, 4, 22), (-21 + i * 2, 3, 26), "ochre", r=0.6)
    for x, z, r in ((16, 7, 8.4), (16, 17, 6)):                                # the guitar, leaning
        for dz in range(int(-r), int(r) + 1):
            h = (r * r - dz * dz) ** 0.5
            m.box(x - h, 6 + dz // 6, z + dz + 1, x + h, 9 + dz // 6, z + dz + 2, "red2")
    rod(m, 16, 6, 2.6, 13, 15, "dark")
    m.box(15, 9, 22, 18, 11, 37, "bark2")
    m.box(14, 9, 36, 19, 12, 40, "ivory2")
    for x, y, r, c in ((-8, -10, 6, "olive"), (0, -12, 5, "red2"), (7, -9, 5.4, "fabric_oat"), (24, -8, 5, "blue2"), (-20, -11, 5, "ochre")):
        m.ellipsoid((x, y, 2), (r, r * 0.7, 4), c)
    return m


# ================================================================ the Barnacle


def barnacle_deck():
    """Wet boards and copper nails; a chart of one reef, dive by dive."""
    d = small(7, 12, "bark2")
    br = d.area(0, 0, 7, 5)
    d.planks(br, ("st_teal2", "teal2", "st_teal2"), "st_teal2", 10, "x", 4)
    hab = d.area(0, 5, 7, 8)
    d.planks(hab, ("wood_warm2", "bark2", "wood_warm"), "bark", 8, "x", 9)
    d.put(hab & (d.u % 32 == 6) & (d.v % 8 == 4), "copper")
    ho = d.area(0, 8, 7, 12)
    d.put(ho, "st_teal2")
    tread(d, ho, "teal2")
    n = np.sin(d.X * 1.9 + 0.6) + np.sin(d.Y * 2.3) + 0.5 * np.sin((d.X + d.Y) * 3.7)
    ch = d.area(1.7, 8.7, 5.3, 11.2, 0.15)                                     # the reef, painted on the hold floor
    d.put(ch, "ivory2")
    d.put(ch & (n > -0.6), "teal")
    d.put(ch & (n > 0.2), "teal2")
    d.put(ch & (n > 1.0), "blue2")
    d.put(ch & (np.abs(np.mod(n * 2.5, 1) - 0.5) < 0.05), "ivory")
    d.put(ch & ~d.area(1.78, 8.78, 5.22, 11.12, 0.12), "copper")
    for i, (x, y) in enumerate(((2.3, 9.3), (3.1, 9.9), (3.6, 10.6), (4.6, 9.4))):
        for s in (1, -1):
            d.put(d.line(x - 0.1, y - 0.1 * s, x + 0.1, y + 0.1 * s, 0.05), "red2")
    rnd = np.random.RandomState(5)
    for i in range(9):                                                        # puddles where the suit drips
        x, y = rnd.uniform(4.6, 6.7), rnd.uniform(6.2, 7.8)
        d.put(blob(d, x, y, rnd.uniform(0.08, 0.26), rnd.uniform(0.06, 0.16), 0.2) & hab, "st_teal2")
    return d


def dory():
    """She sleeps in the ship's own rowing boat. It rocks."""
    m = model(44, 82, 28)
    X, Y = K.xy(m)
    half = 17 * np.sqrt(np.clip(1 - np.abs(np.where(Y > 0, Y / 39.0, Y / 43.0)) ** 2.4, 0, 1))
    q = np.abs(X) < half
    m.g[q, 2:5] = M["wood_warm2"]
    rim = q & ~K.erode(q, 3)
    m.g[rim, 2:13] = M["teal2"]
    m.g[rim, 13:15] = M["wood_warm"]
    m.g[rim, 5:7] = M["ivory2"]
    inn = K.erode(q, 3)
    m.g[inn, 5:10] = M["fabric_oat"]
    m.ellipsoid((0, 24, 11), (8, 5.4, 3.4), "ivory")
    b = inn & (Y < 14)
    m.g[b, 10:12] = M["blue2"]
    m.g[b & (np.mod(np.floor(Y + 60), 12) < 3), 11] = M["ivory2"]
    m.g[b & (Y > 10), 12] = M["ivory2"]
    for s in (1, -1):
        line3(m, (17 * s, -20, 15), (15 * s, 28, 16), "wood_warm", r=0.9)
    m.box(-3, 34, 13, 3, 38, 22, "brass")
    m.box(-2, 33.4, 15, 2, 34.4, 20, "lamp_amber")
    return m


def suit():
    """The old brass suit on its stand, dripping. It has outlived two owners
    who both wore newer ones."""
    m = model(40, 28, 58)
    m.box(-15, -8, 0, 15, 9, 3, "bark2")
    for x in (-8, 3):
        m.box(x, -4, 3, x + 6, 4, 18, "wood_warm")
        m.box(x - 1, -6, 3, x + 6, 4, 7, "gunmetal2")
    m.box(-10, -5, 17, 11, 5, 34, "wood_warm")
    m.box(-10, -5.6, 21, 11, 5, 23, "bark2")
    for s in (-1, 1):
        line3(m, (10 * s, 0, 32), (15 * s, -2, 19), "wood_warm", r=2.6)
        m.ellipsoid((15 * s, -2, 17), (3, 3, 3), "bark2")
    m.box(-10, -7, 31, 11, 6, 36, "copper")
    m.ellipsoid((0.5, 0, 44), (9.4, 8, 9.4), "brass")
    for x, r in ((0.5, 4),):
        m.box(x - r, -9, 41, x + r, -6, 48, "copper")
        m.box(x - r + 1, -9.6, 42, x + r - 1, -8, 47, "dark")
        m.box(x - r + 1, -9.8, 45, x - r + 3, -8, 47, "ivory")
    m.box(-9, -4, 43, -7, 0, 47, "dark")
    m.box(8, -4, 43, 10, 0, 47, "dark")
    rod(m, 0.5, 0, 2, 52, 55, "copper")
    m.box(-4, -7.4, 25, 5, -5, 30, "gunmetal2")
    return m


def pool():
    """A rock pool in a tin bath: two crabs, an anemone, and a rule about fingers."""
    m = model(60, 46, 24)
    X, Y = K.xy(m)
    t = rr_mask(m, -26, -18, 26, 18, 14)
    m.g[t, 0:14] = M["steel2"]
    m.g[t & ~K.erode(t, 2), 14:16] = M["steel"]
    inn = K.erode(t, 2)
    m.g[inn, 11:16] = 0
    m.g[inn, 10] = M["teal2"]
    m.g[inn & (np.sin(X * 0.5) + np.sin(Y * 0.7 + 1) > 0.7), 10] = M["teal"]
    for x, y, r, c in ((-15, 5, 7, "rock2"), (-7, 9, 5, "rock3"), (14, -7, 6.4, "rock2"), (19, 1, 4, "rock3")):
        m.ellipsoid((x, y, 11), (r, r * 0.8, 5.4), c)
    m.ellipsoid((-15, 5, 17), (3, 3, 2), "neon_pink2")
    for k in range(8):
        a = k * np.pi / 4
        line3(m, (-15, 5, 17), (-15 + 4.6 * np.cos(a), 5 + 4.6 * np.sin(a), 20), "neon_pink2", r=0.6)
    for x, y, c in ((13, -7, "red2"), (2, -4, "rust")):
        z = 17 if x > 5 else 12
        m.ellipsoid((x, y, z), (4, 3, 2), c)
        for s in (-1, 1):
            m.box(x + 4 * s, y - 4, z, x + 4 * s + 2, y - 1, z + 2, c)
            m.box(x + s, y - 3, z + 1, x + s + 1, y - 2, z + 3, "dark")
    m.box(-8, -19.6, 5, 8, -18, 11, "ivory2")
    front(m, -6, 6, 8, 9, "red2")
    return m


def shells():
    m = model(34, 22, 40)
    m.box(-15, 3, 0, 15, 8, 36, "wood_warm2")
    for z in (2, 13, 24, 34):
        m.box(-15, -5, z, 15, 6, z + 2, "wood_warm")
    for x, z, r, c in ((-10, 7, 3.6, "neon_pink2"), (-1, 7, 4, "ivory"), (9, 6, 3, "ochre"), (-9, 18, 4, "ivory2"), (1, 17, 3, "umbra_violet"), (9, 18, 3.6, "fabric_rust"),
                       (-9, 29, 3, "teal"), (0, 29, 4, "ivory"), (10, 28, 3, "neon_pink2")):
        m.ellipsoid((x, -1, z), (r, 3, r * 0.8), c)
        for k in (-1, 1):
            m.box(x + k * r * 0.45, -4, z - r * 0.4, x + k * r * 0.45 + 1, -3, z + r * 0.5, "bark2")
    return m


# ================================================================ the Outrider


def outrider_deck():
    """Blue and white, the way the book says; what the book says nothing
    about is the coffee."""
    d = small(7, 12, "hdeck3")
    al = d.area(0, 0, 7, 12)
    d.plates(al, (2.3, 4.7), (3.4, 8.0, 10.0), "hdeck2", "ivory2")
    ce = d.area(0, 5, 7, 8)
    checks(d, ce, "ivory2", "vk_navy", 16)
    q = d.area(0, 5, 2.4, 8)
    d.put(q, "hdeck")
    tread(d, q, "hdeck2")
    hazard(d, d.area(2.32, 5.0, 2.46, 8.0), "vk_gold", "vk_navy")
    ho = d.area(0, 8, 7, 12)
    d.put(ho & (np.abs(d.X - 3.5) < 0.95), "vk_navy")
    d.put(ho & (np.abs(np.abs(d.X - 3.5) - 0.8) < 0.05), "ivory2")
    for i in range(7):                                                        # a road, or near enough
        d.put(d.area(3.42, 8.2 + i * 0.55, 3.58, 8.5 + i * 0.55), "ivory2")
    d.text("PATROL", 1.35, 10.6, 1, "vk_navy")
    for x, y in ((5.6, 9.1), (5.95, 8.75), (1.3, 9.3)):
        d.put(d.ring(x, y, 0.12, 0.155), "wood_warm2")
    d.wear(al & (d.h == 0), "hdeck2", 12, 4, 0.3)
    return d


def snacks():
    """A box of twelve with five left, a pot that is never off."""
    m = model(62, 24, 40)
    m.box(-29, -7, 0, 29, 9, 15, "vk_navy")
    front(m, -27, -1, 3, 13, "vk_navy2")
    front(m, 1, 27, 3, 13, "vk_navy2")
    m.box(-30, -8, 15, 30, 10, 17, "ivory2")
    m.box(-28, -1, 17, -14, 8, 33, "gunmetal2")
    front(m, -26, -16, 28, 31, "lamp_red", proud=1)
    m.box(-26, -5, 18, -16, 1, 26, "dark")
    rod(m, -21, -2, 3.6, 18, 25, "bark")
    m.box(-9, -6, 17, 13, 6, 19, "neon_pink2")
    m.box(-9, 5, 17, 13, 7, 28, "neon_pink2")
    X, Y = K.xy(m)
    for k, c in enumerate(("bark2", "neon_pink", "ivory", "ochre", "bark2")):
        x, y = -5 + (k % 3) * 7, -3 + (k // 3) * 6
        e = np.hypot(X - x, Y - y)
        m.g[(e < 3) & (e > 0.9), 19:21] = M["wood_warm"]
        m.g[(e < 2.8) & (e > 1.1), 21] = M[c]
    for i in range(3):
        mug(m, 19 + i * 4, -1 + i % 2 * 4, 17, ("ivory", "vk_gold", "teal")[i])
    return m


def desk():
    """Reports in, reports out, and the lamp that shines in people's eyes."""
    m = model(40, 66, 38)
    m.box(-15, -28, 0, 15, 28, 13, "wood_warm2")
    m.box(-16, -29, 13, 16, 29, 15, "wood_warm")
    front(m, -13, 13, 3, 11, "bark2")
    m.box(-12, -4, 15, 4, 12, 20, "vk_navy")
    m.box(-11, 0, 20, 3, 3, 24, "ivory")
    for i in range(4):
        m.box(-10 + i * 3, -3, 19, -8 + i * 3, -1, 21, "ivory2")
    for i in range(9):
        m.box(-12 + (i * 5) % 3, 15 + (i * 3) % 2, 15 + i, -1 + (i * 5) % 3, 26, 16 + i, "ivory2" if i % 3 else "vk_gold")
    rod(m, 9, -20, 4, 15, 17, "gunmetal")
    line3(m, (9, -20, 17), (12, -12, 27), "gunmetal2")
    line3(m, (12, -12, 27), (4, -8, 32), "gunmetal2")
    m.ellipsoid((3, -8, 31), (4.4, 4.4, 3), "vk_navy2")
    rod(m, 3, -8, 3, 27, 29, "lamp_white")
    m.box(-12, -24, 15, -4, -16, 16, "ivory")
    mug(m, 0, -20, 15, "vk_gold")
    m.box(6, 8, 15, 13, 14, 21, "gunmetal")
    rod(m, 9, 11, 1, 21, 27, "steel")
    return m


def cones():
    """Everything you need to close a road that isn't there."""
    m = model(40, 52, 40)
    for i, (x, y) in enumerate(((-9, 14), (6, 17), (9, 2))):
        m.box(x - 5, y - 5, 0, x + 5, y + 5, 2, "war_gun")
        for z in range(14 + (i == 1) * 5):
            r = 4.4 * (1 - z / 21.0)
            rod(m, x, y, r, z + 2, z + 3, "ivory" if 6 <= z < 10 else "rust")
    rod(m, -9, -12, 1.4, 0, 26, "steel2")
    rod(m, -9, -12, 5, 0, 2, "gunmetal")
    for z in range(-7, 8):
        h = min(7, 10 - abs(z))
        m.box(-9 - h, -14, 29 + z, -9 + h, -12, 30 + z, "red2" if abs(z) < 6 and h > 2 else "ivory")
    m.box(-14, -14.6, 28, -4, -13, 31, "ivory")
    m.box(2, -20, 0, 16, -8, 9, "vk_navy")
    m.box(2, -20, 9, 16, -8, 11, "vk_navy2")
    m.box(7, -16, 11, 11, -12, 15, "lamp_blue")
    return m


# ================================================================ the Gaff


def gaff_deck():
    """A black flag for a carpet, a trail of somebody else's money."""
    d = small(7, 13, "bark")
    br = d.area(0, 0, 7, 5)
    d.plates(br, (2.0, 5.1), (3.6,), "war_gun", "rusty")
    hab = d.area(0, 5, 7, 9)
    d.planks(hab, ("bark2", "bark", "wood_warm2"), "war_gun", 9, "y", 12)
    q = d.area(2.05, 5.9, 5.0, 8.3)
    q &= ~((d.Y > 7.9 + 0.2 * np.sin(d.X * 9)))
    d.put(q, "war_gun", 1)
    s = np.hypot((d.X - 3.5) / 0.62, (d.Y - 6.8) / 0.56) < 1                    # the skull on it, badly drawn
    d.put(s | (q & (np.abs(d.X - 3.5) < 0.34) & (np.abs(d.Y - 7.36) < 0.2)), "ivory2", 1)
    for x in (3.24, 3.76):
        d.put(np.hypot(d.X - x, (d.Y - 6.84) * 1.1) < 0.155, "war_gun", 1)
    for k in range(4):
        d.put(d.area(3.24 + k * 0.16, 7.3, 3.28 + k * 0.16, 7.56), "war_gun", 1)
    for a in (1, -1):
        d.put(d.line(2.5, 7.35 - a * 0.42, 4.5, 7.35 + a * 0.42, 0.11) & q & ~s & (np.abs(d.X - 3.5) > 0.36), "ivory2", 1)
    ho = d.area(0, 9, 7, 13)
    d.put(ho, "rusty")
    d.plates(ho, (1.6, 5.4), (11.0,), "war_gun", "rust2")
    n = grain(d, 7)
    d.put(ho & (n > 0.9), "hdeck")
    hazard(d, d.area(2.0, 12.68, 5.0, 12.95), "red2", "war_gun")
    rnd = np.random.RandomState(12)
    for i in range(30):                                                       # coins
        x, y = 3.4 + rnd.normal(0, 0.8), rnd.uniform(8.6, 12.5)
        d.put(np.hypot(d.X - x, d.Y - y) < 0.06, "gold" if i % 3 else "gold2")
    d.wear(ho & (d.h == 0), "war_gun", 14, 5, 0.5)
    return d


def chest():
    """This month's: a chest that won't shut, a clock, a lady in a gilt frame."""
    m = model(56, 40, 40)
    m.box(-22, -10, 0, 8, 8, 13, "wood_warm2")
    for x in (-22, -9, 5):
        m.box(x, -11, 0, x + 3, 9, 14, "brass")
    rnd = np.random.RandomState(2)
    for i in range(26):
        m.ellipsoid((rnd.uniform(-19, 5), rnd.uniform(-8, 5), 14 + rnd.uniform(0, 3)), (2, 2, 1.4), ("gold", "gold2", "ochre", "crystal")[i % 4])
    for z in range(12):
        m.box(-22, 6 + z // 3, 14 + z, 8, 10 + z // 3, 15 + z, "wood_warm2" if z % 6 else "brass")
    m.box(11, 4, 0, 25, 8, 27, "gold2")
    m.box(13, 2.6, 3, 23, 5, 24, "st_teal2")
    m.ellipsoid((18, 3, 16), (3, 1.4, 4), "fabric_oat")
    m.box(14, 2, 4, 22, 4, 11, "red2")
    m.box(15, 2, 18, 21, 4, 21, "bark")
    rod(m, 17, -9, 4.6, 0, 3, "gold2")
    rod(m, 17, -9, 1.4, 3, 9, "gold")
    m.ellipsoid((17, -9, 12), (4.4, 4.4, 4), "gold")
    return m


def barrel():
    """A barrel, two stools, five dice. Knives go on the hook first."""
    m = model(52, 50, 30)
    for z in range(17):
        rod(m, 0, 2, 8.6 + 1.8 * np.sin(np.pi * z / 17), z, z + 1, "war_gun2" if z in (3, 4, 12, 13) else "wood_warm2")
    rod(m, 0, 2, 12.4, 17, 19, "wood_warm")
    for x, y in ((-5, 4), (-2, 0), (3, 5), (5, -1), (1, -4)):
        m.box(x - 1, y - 1, 19, x + 1.4, y + 1.4, 21, "ivory")
        m.box(x, y, 21, x + 0.9, y + 0.9, 21.6, "dark")
    rod(m, -8, -3, 2.4, 19, 24, "steel2")
    rod(m, 8, 7, 1.8, 19, 26, "olive2")
    rod(m, 8, 7, 0.9, 26, 29, "olive2")
    for x, y, c in ((-18, -12, "red_dark"), (18, -13, "bark2")):
        rod(m, x, y, 5, 0, 9, "wood_warm2")
        rod(m, x, y, 6, 9, 11, c)
    return m


def perch():
    """She has flown with four captains and swears like all of them."""
    m = model(26, 24, 50)
    rod(m, 0, 0, 8, 0, 2, "bark2")
    rod(m, 0, 0, 1.4, 2, 28, "wood_warm2")
    m.box(-9, -1, 28, 9, 1, 30, "wood_warm")
    m.ellipsoid((1, 0, 35), (4, 4, 6), "red2")
    m.ellipsoid((1, -1, 42), (3.6, 3.6, 3.4), "red2")
    m.box(-2.4, -2, 32, 0, 4, 38, "blue2")
    m.box(2.6, -2, 32, 5, 4, 38, "blue2")
    m.box(0, 3, 22, 2, 6, 33, "ochre")
    m.box(-1, -5, 41, 0, -4, 43, "ivory")
    m.box(2, -5, 41, 3, -4, 43, "ivory")
    m.box(0, -7, 39, 2, -4, 41, "war_gun")
    rod(m, 7, 0, 2.4, 30, 33, "steel2")
    return m


def g_winch():
    """The reason for the name: four barbs, a drum of cable, a bad smell."""
    m = model(58, 62, 34)
    for x in (-21, 17):
        m.box(x, -14, 0, x + 5, 14, 20, "rusty")
        m.box(x, -9, 20, x + 5, 9, 23, "war_gun2")
    for x in range(-16, 17):
        r = 9 if x % 3 else 8
        for y in range(-10, 11):
            h = (r * r - y * y)
            if h > 0:
                h = h ** 0.5
                m.box(x, y, 13 - h, x + 1, y + 1, 13 + h, "steel2" if x % 3 else "gunmetal")
    line3(m, (0, -9, 14), (2, -20, 4), "steel2", r=1)
    m.box(0, -28, 2, 4, -18, 6, "gunmetal")
    for s in (-1, 1):
        line3(m, (2, -27, 4), (2 + 9 * s, -24, 5), "red2", r=1.4)
        line3(m, (2 + 9 * s, -24, 5), (2 + 11 * s, -18, 5), "red2", r=1.2)
    m.box(22, -5, 8, 25, 5, 18, "red2")
    line3(m, (24, 0, 16), (27, 0, 26), "ochre", r=1)
    m.box(-18, 17, 0, -6, 27, 8, "wood_warm2")
    m.ellipsoid((-12, 22, 9), (5, 4, 3), "fabric_oat")
    return m


def gf_cot():
    """Sailcloth, a fur, and a cutlass where a pillow ought to be."""
    m = cot(S["opt"], "bark2", "fabric_oat", "red_dark", "war_gun")
    X, Y = K.xy(m)
    q = blob_px(X, Y + 12, 12, 15)
    m.g[q, 14:16] = M["wood_warm2"]
    m.g[q & (np.random.RandomState(1).rand(*X.shape) > 0.7), 15] = M["bark2"]
    line3(m, (-9, 10, 16), (8, 24, 17), "steel", r=0.9)
    line3(m, (-9, 10, 17), (-12, 7, 17), "brass", r=1.3)
    return m


def blob_px(X, Y, a, b):
    return (X / a) ** 2 + (Y / b) ** 2 + 0.2 * np.sin(np.arctan2(Y, X) * 6) < 1


PIECES = {
    "talon": {"panel": panel, "pots": pots, "stool": stool},
    "swift": {"boards": boards, "lounger": lounger, "cooler": cooler},
    "vesper": {"tea": tea, "screen": screen, "bonsai": bonsai},
    "gemini": {"cot_a": cot_a, "cot_b": cot_b, "tidy": tidy, "mess": mess},
    "barnacle": {"dory": dory, "suit": suit, "pool": pool, "shells": shells},
    "outrider": {"snacks": snacks, "desk": desk, "cones": cones},
    "gaff": {"cot": gf_cot, "chest": chest, "barrel": barrel, "perch": perch, "winch": g_winch},
}
DECKS = {"talon": talon_deck, "swift": swift_deck, "vesper": vesper_deck, "gemini": gemini_deck, "barnacle": barnacle_deck,
         "outrider": outrider_deck, "gaff": gaff_deck}
