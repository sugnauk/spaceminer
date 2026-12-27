"""Galaxy at Large: the hand-drawn decks of the last fourteen small ships
(vx_sk_<ship>_*). Same rules as ship_decks.py, which builds them; plans in
godot/src/stations/ship_decks_slim.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| tusker | a boxing gym | bag, bell, irons |
| stiletto | a darts lane | board, rail |
| partisan | a storm chaser's kite loft | kites, coil |
| halyard | a post office | holes (pigeonholes), sacks |
| petrel | a bird watcher's hide | nests, scope |
| tern | an ice cream parlour | freezer, cone |
| starling | a silent disco | ball, decks |
| flint | a library where nobody talks | shelf, games table, cot |
| badger | a beekeeper's shed | hive, jars, cot |
| drover | a bakery on a round | oven, trays, cot |
| limpet | a potter's studio | wheel, kiln, pots, cot |
| cuttle | a printing shop | press, prints (drying), cot |
| mistral | a card room | table, bar, cot |
| cruiser | a first home, on moving day | bed, boxes, crate, garden chair |
"""

from ship_decks import K, M, S, cushion, front, line3, model, np, rod, rr_mask
from ship_decks_medium import cot, mug
from ship_decks_small import blob, checks, grain, hazard, small, tread
from cards import top as games_top

TAU = np.pi * 2

# ================================================================ the Tusker


def tusker_deck():
    """Canvas over boards, taped at the seams, with one corner in each colour."""
    d = small(3, 12, "war_gun2")
    al = d.area(0, 0, 3, 12)
    d.plates(al, (1.5,), (5.0, 10.0), "war_gun", "hdeck")
    q = d.area(0.12, 5.2, 2.88, 9.8, 0.1)
    d.put(q, "fabric_oat2", 1)
    d.put(q & (grain(d, 4) > 0.88), "fabric_oat")
    for a, c in ((0.0, "red2"), (0.09, "ivory2"), (0.18, "blue2")):
        d.put(q & ~d.area(0.12 + a + 0.05, 5.2 + a + 0.05, 2.88 - a - 0.05, 9.8 - a - 0.05, 0.08) & d.area(0.12 + a, 5.2 + a, 2.88 - a, 9.8 - a, 0.1), c, 1)
    d.put(d.ring(1.5, 7.5, 0.62, 0.7), "red2", 1)
    d.put(np.hypot(d.X - 1.5, d.Y - 7.5) < 0.18, "red2", 1)
    d.put(q & (d.X + 9.8 - d.Y < 1.0), "red2")
    d.put(q & (3 - d.X + d.Y - 5.2 < 1.0), "blue2")
    for x, y, r in ((1.0, 8.6, 0.12), (1.9, 6.6, 0.08), (2.1, 8.1, 0.1), (0.9, 6.3, 0.07)):
        d.put(blob(d, x, y, r, r * 0.7, 0.2), "fabric_rust")
    hazard(d, d.area(0, 11.72, 3, 11.96), "ochre", "war_gun2")
    d.wear(al & (d.h == 0), "hdeck", 8, 3, 0.3)
    return d


def bag():
    """Heavier than she is, and patched where she always hits it."""
    m = model(28, 36, 54)
    m.box(-9, 8, 0, 9, 14, 3, "gunmetal2")
    m.box(-2, 9, 0, 2, 13, 50, "gunmetal")
    line3(m, (0, 11, 49), (0, -3, 49), "gunmetal", r=1.6)
    line3(m, (0, 11, 36), (0, 2, 48), "gunmetal2", r=1)
    line3(m, (0, -3, 48), (0, -3, 41), "steel", r=0.8)
    rod(m, 0, -3, 7, 9, 40, "red2")
    rod(m, 0, -3, 6, 40, 42, "red_dark")
    for z in (15, 34):
        rod(m, 0, -3, 7.5, z, z + 2, "bark2")
    m.box(-4, -11, 22, 4, -8, 29, "fabric_oat2")
    line3(m, (-4, -11, 22), (4, -11, 29), "ivory", r=0.5)
    return m


def bell():
    """A brass bell, a stool, a bucket, and gloves hung up by the laces."""
    m = model(30, 46, 46)
    m.box(-11, 10, 0, 12, 14, 40, "wood_warm2")
    m.box(-12, 9, 38, 13, 15, 41, "wood_warm")
    m.ellipsoid((-5, 7, 31), (5, 4, 5), "brass")
    m.box(-10, 5, 26, 0, 9, 28, "gold2")
    line3(m, (-5, 5, 26), (-5, 4, 19), "red2", r=0.6)
    for x, z in ((5, 26), (9, 23)):
        line3(m, (7, 9, 36), (x, 8, z + 4), "ivory2", r=0.5)
        m.ellipsoid((x, 6, z), (3.2, 3.4, 4), "red2")
        m.box(x - 2, 4, z + 3, x + 2, 8, z + 5, "ivory")
    rod(m, 0, -9, 6.4, 9, 12, "blue2")
    for x, y in ((-4, -13), (4, -13), (0, -4)):
        line3(m, (x * 1.3, y, 0), (x * 0.7, y, 9), "steel2", r=0.9)
    rod(m, 9, 0, 3.6, 0, 7, "steel")
    rod(m, 9, 0, 2.7, 6, 7.4, "teal2")
    m.box(-4, -12, 12, 4, -6, 14, "ivory")
    return m


def irons():
    """Two hand weights, one hand missing."""
    m = model(28, 34, 16)
    m.box(-10, -13, 0, 10, 13, 4, "war_gun")
    for y, r in ((-7, 5), (6, 6)):
        m.box(-7, y - 1, 5, 7, y + 1, 8, "steel")
        for s in (-1, 1):
            for x in range(4):
                m.ellipsoid((s * (6 + x * 0.6), y, 7), (1.6, r * 0.8, r * 0.8), "gunmetal2")
            m.box(s * 8 - 0.5, y - 2, 6, s * 8 + 0.5, y + 2, 9, "red2")
    return m


# ================================================================ the Stiletto


def stiletto_deck():
    """One long lane, a line to stand behind, and the best score so far."""
    d = small(3, 13, "war_gun2")
    al = d.area(0, 0, 3, 13)
    d.plates(al, (2.5,), (5.0, 11.95), "war_gun", "hdeck")
    lane = d.area(0.1, 5.1, 1.86, 11.4, 0.06)
    d.planks(lane, ("wood_warm", "wood_warm2", "ochre2"), "bark2", 7, "y", 6)
    d.put(lane & ~d.area(0.18, 5.18, 1.78, 11.32, 0.05), "war_red2", 1)
    d.put(d.area(0.18, 9.7, 1.78, 9.82), "ivory2", 1)
    for y, w in ((7.0, 0.3), (7.9, 0.45), (8.8, 0.6)):
        d.put(d.area(0.98 - w, y, 0.98 + w, y + 0.05), "ochre", 1)
    d.text("180", 0.53, 10.2, 2, "ivory2")
    for y in (0.0, 0.35, 0.7):                                                # arrow heads, up the lane
        d.put(lane & (np.abs(d.Y - 5.75 - y - np.abs(d.X - 0.98) * 0.7) < 0.06) & (np.abs(d.X - 0.98) < 0.5), "war_red2", 1)
    d.wear(al & (d.h == 0), "hdeck", 8, 8, 0.3)
    return d


def board():
    """The board, a lamp over it, chalk sums, and the wall that got the rest."""
    m = model(44, 20, 58)
    m.box(-20, 3, 0, 20, 8, 50, "wood_warm2")
    for x in range(-20, 20, 8):
        m.box(x, 2.4, 0, x + 1, 4, 50, "bark2")
    m.box(-21, 1, 0, 21, 8, 5, "bark2")
    cx, cz = -4, 28
    for x in range(-20, 12):
        for z in range(12, 45):
            r = np.hypot(x + 0.5 - cx, z + 0.5 - cz)
            if r > 15.6:
                continue
            k = int((np.arctan2(z + 0.5 - cz, x + 0.5 - cx) / TAU * 20 + 20.5) % 20) % 2
            c = "soot" if r > 13.4 else ("red2" if k else "atlas_green") if r > 11.8 or 6.4 < r < 8 else ("ivory" if k else "soot") if r > 3 else "atlas_green" if r > 1.4 else "red2"
            m.box(x, 0, z, x + 1, 3, z + 1, c)
    for x, z, c in ((-6, 35, "helix_cyan"), (-3, 34, "helix_cyan"), (14, 40, "red2")):
        line3(m, (x, 0, z), (x + 1, -7, z + 1), "steel", r=0.6)
        m.box(x - 1, -9, z, x + 3, -6, z + 3, c)
    m.box(12, 1, 14, 20, 4, 32, "soot")
    m.box(11, 0.6, 32, 21, 4, 34, "wood_warm")
    for i in range(5):
        m.box(13, 0.6, 16 + i * 3, 15 + (i * 5) % 4, 1.4, 17 + i * 3, "ivory")
    m.box(-16, -5, 48, 8, 4, 51, "gunmetal")
    m.box(-15, -4, 47, 7, 2, 48, "lamp_amber")
    return m


def rail():
    """Somewhere to put a drink down between throws."""
    m = model(28, 76, 30)
    m.box(-9, -34, 14, 4, 34, 17, "wood_warm")
    m.box(-9, -34, 12, -7, 34, 14, "bark2")
    for y in (-28, 0, 27):
        m.box(-8, y, 0, -5, y + 2, 14, "gunmetal2")
        line3(m, (-7, y + 1, 5), (2, y + 1, 13), "gunmetal2", r=0.8)
    mug(m, -2, 24, 17, "war_red")
    mug(m, -3, 6, 17, "ivory")
    m.box(-6, -12, 17, 2, -2, 18, "red2")
    for i in range(3):
        line3(m, (-4, -4 - i * 3, 19), (2, -5 - i * 3, 19), "steel", r=0.6)
        m.box(-5, -5 - i * 3, 18, -3, -3 - i * 3, 21, "helix_cyan")
    rod(m, -2, -24, 4.4, 17, 20, "fabric_oat")
    for x, y in ((-3, -25), (-1, -23), (-2, -22), (0, -25)):
        m.ellipsoid((x, y, 20), (1.4, 1.4, 1.2), "ochre")
    return m


# ================================================================ the Partisan


def partisan_deck():
    """Black rubber, because of the lightning, and the lightning."""
    d = small(3, 13, "war_gun2")
    al = d.area(0, 0, 3, 13)
    tread(d, d.area(0, 5, 3, 13), "war_gun")
    d.plates(al, (), (5.0, 11.0), "gunmetal", "hdeck")
    rnd = np.random.RandomState(9)

    def bolt(x, y, a, n, w):
        for _ in range(n):
            x2, y2 = x + np.sin(a) * 0.36 + rnd.uniform(-0.2, 0.2), y + 0.34
            q = d.line(x, y, x2, y2, w)
            d.put(q & al, "opt_yellow")
            d.put(d.line(x, y, x2, y2, w * 0.45) & al, "ivory")
            if w > 0.07 and rnd.rand() < 0.55:
                bolt(x2, y2, a + rnd.choice((-1, 1)) * 0.8, 3, w * 0.5)
            x, y = x2, y2
    bolt(1.4, 5.1, 0.05, 17, 0.12)
    for x, y in ((0.5, 9.9), (2.45, 7.1)):
        d.put(d.ring(x, y, 0.3, 0.34), "opt_yellow2")
        d.put(d.ring(x, y, 0.12, 0.15), "opt_yellow2")
    hazard(d, d.area(0.0, 12.7, 3, 12.95), "opt_yellow2")
    return d


def kites():
    """You fly one into a cloud on a copper wire. That's the whole method."""
    m = model(34, 104, 46)
    X, Y = K.xy(m)
    m.box(-15, -48, 0, -12, 48, 4, "wood_warm2")
    for y in (-46, 0, 44):
        m.box(-15, y, 0, -12, y + 2, 42, "wood_warm")
    m.box(-15, -46, 40, -12, 46, 42, "wood_warm")
    for y0, r, z0, a, b in ((-26, 17, 20, "red2", "ivory2"), (17, 21, 19, "teal2", "opt_yellow")):
        for i, j in zip(*np.nonzero(np.abs(Y - y0) + np.abs(X) * 1.6 < r)):
            u, v = X[i, j], Y[i, j] - y0
            z = int(z0 - u * 0.9)
            m.g[i, j, z:z + 2] = M["wood_warm" if abs(u) < 0.7 or abs(v) < 0.7 else a if (u > 0) == (v > 0) else b]
        for k in range(4):
            x, y = 9 + (k % 2) * 3, y0 - 2 - k * 3
            m.box(x - 2, y, 6 - k, x + 2, y + 2, 8 - k, a)
        line3(m, (8, y0, 12), (12, y0 - 14, 3), "copper", r=0.6)
    rod(m, 3, -44, 4, 0, 9, "copper")
    rod(m, 3, -44, 5, 0, 1.4, "wood_warm2")
    rod(m, 3, -44, 5, 9, 10.4, "wood_warm2")
    return m


def coil():
    """What came down the wire, kept in a jar. It hums when you're lying."""
    m = model(34, 34, 56)
    m.box(-12, -12, 0, 12, 12, 9, "gunmetal2")
    front(m, -9, 9, 3, 7, "war_gun")
    for i in range(3):
        front(m, -7 + i * 5, -5 + i * 5, 4, 6, ("lamp_red", "opt_yellow", "lamp_green")[i], proud=1)
    rod(m, 0, 0, 5, 9, 32, "copper")
    for z in range(10, 32, 3):
        rod(m, 0, 0, 5.8, z, z + 1, "rust2")
    m.ellipsoid((0, 0, 37), (9.4, 9.4, 4.6), "steel")
    m.ellipsoid((0, 0, 40), (5, 5, 3), "helix_white2")
    rnd = np.random.RandomState(4)
    for a in (0.4, 1.9, 3.5, 5.1):
        p = np.array([6 * np.cos(a), 6 * np.sin(a), 40.0])
        for k in range(4):
            q = p + (2.4 * np.cos(a) + rnd.uniform(-1.6, 1.6), 2.4 * np.sin(a) + rnd.uniform(-1.6, 1.6), rnd.uniform(-1, 4.4))
            line3(m, tuple(p), tuple(q), "jet_pale" if k < 2 else "jet_blue", r=0.6)
            p = q
    return m


# ================================================================ the Halyard


def halyard_deck():
    """Navy lino, a brass line to queue behind, postmarks from everywhere."""
    d = small(3, 13, "corv_navy2")
    al = d.area(0, 0, 3, 13)
    checks(d, d.area(0, 5, 3, 13), "corv_navy2", "corv_navy", 16)
    d.put(d.area(0.0, 7.9, 3, 7.98), "corv_gold", 1)
    for i, (x, y, r, c) in enumerate(((0.8, 5.8, 0.42, "red2"), (1.9, 6.9, 0.5, "ivory2"), (1.2, 8.8, 0.45, "teal2"), (1.7, 10.1, 0.5, "red2"), (1.1, 11.6, 0.42, "ivory2"))):
        e = np.hypot(d.X - x, d.Y - y)
        d.put((np.abs(e - r) < 0.03) | (np.abs(e - r * 0.66) < 0.02), c)
        d.put((np.abs(np.mod(d.Y - y + 0.05 * np.sin((d.X - x) * 14), 0.12) - 0.06) < 0.018) & (np.abs(d.Y - y) < 0.2) & (d.X > x + r) & (d.X < x + r + 0.6) & al, c)
        d.put(d.area(x - 0.16, y - 0.04, x + 0.16, y + 0.04), c)
    rnd = np.random.RandomState(6)
    for i in range(9):                                                        # letters that got away
        x, y, a = rnd.uniform(0.5, 2.5), rnd.uniform(5.4, 12.6), rnd.uniform(0, 3)
        u, v = (d.X - x) * np.cos(a) + (d.Y - y) * np.sin(a), (d.Y - y) * np.cos(a) - (d.X - x) * np.sin(a)
        q = (np.abs(u) < 0.2) & (np.abs(v) < 0.14)
        d.put(q, "ivory")
        d.put(q & (np.abs(v - 0.13 + np.abs(u) * 0.6) < 0.02), "fabric_oat2")
        d.put(q & (u > 0.1) & (v < -0.03), "red2")
    return d


def holes():
    """A slot for every port on the route. Two have cobwebs, one has a key.
    A brass carriage does the sorting. Below it, along the wall, the parcels
    too big for any of them, and a scale."""
    m = model(34, 100, 58)
    m.box(-15, 36, 0, 15, 46, 48, "wood_warm2")
    m.box(-16, 35, 48, 16, 47, 51, "wood_warm")
    front(m, -15, 15, 0, 5, "corv_gold2")
    C = ("ivory", "red2", "fabric_oat", "teal2", "helix_white2")
    for i in range(5):
        for k in range(5):
            x, z, s = -14 + i * 6, 6 + k * 8, (i * 7 + k * 4) % 7
            m.box(x, 35, z, x + 5, 37, z + 7, "bark2")
            if s < 5:
                m.box(x + (s == 1), 34, z, x + 4, 36, z + 2 + (i + k) % 4, C[s])
    for y, w, l, h, c, t in ((22, 11, 11, 14, "fabric_oat", "red2"), (6, 13, 13, 9, "corv_navy", "corv_gold"), (6, 8, 8, 16, "fabric_oat2", "ivory"),
                             (-12, 11, 14, 12, "red2", "ivory"), (-31, 13, 13, 10, "fabric_oat", "teal2"), (-33, 7, 8, 16, "teal2", "ivory")):
        z = 9 if h == 16 else 0
        m.box(-14, y - l / 2, z, -14 + w * 1.7, y + l / 2, h, c)
        m.box(-14 + w * 0.7, y - l / 2 - 0.4, z, -11 + w * 0.7, y + l / 2, h + 0.4, t)
        m.box(-14, y - 1, h, -14 + w * 1.7, y + 1.4, h + 0.4, t)
        m.box(-10 + w * 0.9, y - l / 2 - 0.6, z + 2, -7 + w * 0.9, y - l / 2 + 1, z + 6, "ivory")
    # the sorter: two brass rails across the slots, a mast, a carriage that puts a letter in each
    m.box(-16, 31, 46, 16, 35, 48, "corv_gold2")
    m.box(-16, 31, 3, 16, 35, 5, "corv_gold2")
    m.box(-1, 32, 5, 1, 34, 46, "corv_gold")
    m.box(-3, 30, 22, 3, 34, 24, "gunmetal")
    m.box(-3, 32, 24, 3, 34, 27, "gunmetal")
    m.box(-2, 30, 24, 2, 32, 28, "ivory")
    m.box(-1, 30, 26, 1, 31, 27, "red2")
    # and the scale: what it weighs is what it costs
    m.box(2, 2, 9, 8, 9, 13, "steel2")
    front(m, 3, 7, 10, 12, "ivory")
    m.box(4, 5, 13, 6, 7, 15, "gunmetal")
    m.box(1, 2, 15, 9, 10, 16, "corv_gold")
    m.box(3, 4, 16, 7, 8, 19, "fabric_oat")
    m.box(4, 4, 19, 6, 8, 19.4, "red2")
    return m


def sacks():
    m = model(34, 44, 26)
    for x, y, r, h, c in ((-5, 8, 8, 13, "fabric_oat2"), (5, -4, 8.4, 11, "fabric_oat"), (-6, -12, 7, 9, "corv_navy")):
        m.ellipsoid((x, y, h * 0.5), (r, r, h * 0.55), c)
        rod(m, x, y, r * 0.55, h * 0.8, h + 1, c)
        rod(m, x, y, r * 0.6, h - 1, h, "corv_gold2")
        for i in range(3):
            m.box(x - 3 + i * 2, y - 2 + i % 2, h, x - 1 + i * 2, y + 1, h + 4 + i % 2 * 2, ("ivory", "red2", "helix_white2")[i])
    return m


# ================================================================ the Petrel


def petrel_deck():
    """Pale boards, and a flock going over them all the way aft."""
    d = small(3, 11, "helix_white2")
    al = d.area(0, 0, 3, 11)
    ho = d.area(0, 5, 3, 11)
    d.planks(ho, ("st_haze2", "helix_white2", "st_haze2"), "st_haze", 9, "x", 5)
    d.plates(d.area(0, 0, 3, 5), (1.5,), (3.4,), "st_haze", "helix_white")
    rnd = np.random.RandomState(14)
    for i in range(15):
        t = i / 14.0
        x, y, s = 1.5 + np.sin(t * 5) * 0.72 + rnd.uniform(-0.2, 0.2), 5.4 + t * 5.0, 0.13 + 0.13 * t
        u, v = np.abs(d.X - x), d.Y - y
        q = (np.abs(v - 0.55 * np.sin(np.clip(u / s, 0, 1) * 2.6) * -s) < 0.05 * (1.4 - u / s)) & (u < s)
        d.put(ho & (q | ((u < 0.03) & (np.abs(v) < s * 0.5))), "corv_navy" if i % 4 else "red2")
    for x, y in ((0.7, 6.2), (2.2, 8.0), (2.5, 6.6)):                           # feathers
        d.put(ho & (np.abs((d.X - x) * 0.5 + (d.Y - y)) < 0.03 + 0.03 * np.cos((d.X - x) * 9)) & (np.abs(d.X - x) < 0.16), "ivory")
    return d


def nests():
    """Boxes for things that hatch late. One is due on Thursday."""
    m = model(34, 86, 48)
    for i, (y, z, c) in enumerate(((26, 22, "red2"), (0, 16, "teal"), (-26, 10, "opt_yellow2"))):
        x = (-3, 1, -2)[i]
        m.box(x - 2, y + 4, 0, x + 2, y + 8, z, "wood_warm2")
        m.box(x - 5, y + 2, 0, x + 5, y + 10, 2, "wood_warm2")
        m.box(x - 8, y - 4, z, x + 8, y + 9, z + 14, "helix_white" if i % 2 else "wood_warm")
        for k in range(6):
            m.box(x - 11 + k * 2, y - 7, z + 13 + k, x + 11 - k * 2, y + 10, z + 15 + k, c)
        for xx in range(-4, 5):
            for zz in range(-4, 5):
                if xx * xx + zz * zz < 17:
                    m.box(x + xx, y - 5, z + 7 + zz, x + xx + 1, y - 3, z + 8 + zz, "bark2")
        line3(m, (x, y - 4, z + 2), (x, y - 8, z + 2), "wood_warm2", r=0.7)
        if i < 2:
            b = "blue" if i else "opt_yellow"
            m.ellipsoid((x, y - 5, z + 7), (2.8, 2.6, 2.8), b)
            m.box(x - 1, y - 9, z + 6, x + 1, y - 7, z + 7, "ochre")
            for q in (-2, 1):
                m.box(x + q, y - 8, z + 8, x + q + 1, y - 7, z + 9, "dark")
    m.ellipsoid((8, -14, 2), (6, 6, 2.6), "ochre2")
    for k in range(3):
        m.ellipsoid((6 + k * 2.4, -15 + k % 2 * 3, 4), (1.7, 1.7, 2.2), "ivory")
    return m


def scope():
    """A long glass, a camp stool, a sketchbook of tails."""
    m = model(30, 46, 38)
    for a in (0.6, 2.7, 4.8):
        line3(m, (7 * np.cos(a), 8 + 7 * np.sin(a), 0), (0, 8, 22), "wood_warm", r=1)
    line3(m, (0, 0, 21), (0, 20, 29), "helix_white", r=2.6)
    line3(m, (0, -4, 20), (0, 1, 22), "gunmetal", r=1.6)
    line3(m, (0, 18, 28), (0, 21, 29.4), "teal", r=3.2)
    m.box(-6, -18, 8, 6, -8, 10, "teal2")
    for s in (-1, 1):
        line3(m, (6 * s, -18, 0), (-6 * s, -8, 8), "steel", r=0.7)
        line3(m, (6 * s, -8, 0), (-6 * s, -18, 8), "steel", r=0.7)
    m.box(-4, -17, 10, 5, -10, 12, "ivory")
    line3(m, (-2, -14, 12), (0, -12, 12), "corv_navy", r=0.5)
    line3(m, (0, -12, 12), (3, -14, 12), "corv_navy", r=0.5)
    return m


# ================================================================ the Tern


def tern_deck():
    """Pink and cream, sticky near the freezer, a dropped cone nobody's forgiven."""
    d = small(3, 13, "helix_white2")
    d.plates(d.area(0, 0, 3, 5), (1.5,), (3.4,), "st_haze", "helix_white")
    ho = d.area(0, 5, 3, 13)
    a = np.floor((d.X + d.Y) * 2.0), np.floor((d.X - d.Y) * 2.0)
    d.put(ho, "ivory")
    d.put(ho & ((a[0] + a[1]) % 2 == 0), "fabric_rust")
    d.put(ho & (((d.X + d.Y) * 2 % 1 < 0.07) | ((d.X - d.Y) * 2 % 1 < 0.07)), "ivory2")
    d.put(ho & ((d.X < 0.1) | (d.X > 2.9)), "teal", 1)
    q = blob(d, 1.75, 10.6, 0.34, 0.24, 0.24)                                 # the cone
    d.put(q, "teal")
    d.put(blob(d, 1.9, 10.5, 0.13, 0.11, 0.2), "ivory")
    d.put((np.abs(d.X - 1.35) < (d.Y - 10.3) * 0.32) & (d.Y > 10.3) & (d.Y < 10.75), "ochre")
    for x, y, c in ((1.2, 7.1, "red2"), (1.9, 8.2, "teal2"), (1.5, 9.2, "opt_yellow"), (1.1, 8.7, "blue"), (2.0, 6.4, "red2")):
        d.put(d.line(x, y, x + 0.09, y + 0.05, 0.06), c)
    return d


def freezer():
    """Eight flavours under glass. The grey one is 'Station'."""
    m = model(34, 104, 40)
    m.box(-15, -48, 0, 3, 48, 17, "helix_white")
    m.box(3, -48, 3, 5, 48, 8, "teal")
    m.box(3, -48, 10, 5, 48, 13, "fabric_rust")
    m.box(-15, -48, 17, 4, 48, 19, "helix_white2")
    C = ("fabric_rust", "ivory", "bark2", "teal", "opt_yellow", "red2", "hdeck3", "atlas_green")
    for i in range(8):
        y = -40 + i * 11.4
        m.box(-11, y - 5, 18, 1, y + 5, 19, "steel2")
        m.ellipsoid((-5, y, 18), (5.4, 4.6, 3.6), C[i])
        m.ellipsoid((-6, y + 1, 20), (2.6, 2.4, 2), C[i])
        if i % 3 == 0:
            line3(m, (-4, y, 21), (0, y + 3, 26), "steel", r=0.7)
    for y in (-47, 46):
        m.box(-14, y, 19, -12, y + 1, 36, "steel")
    m.box(-15, -48, 34, -8, 48, 37, "teal")
    for y in range(-48, 48, 12):
        m.box(-15, y, 34, -8, y + 6, 37.4, "ivory")
        m.box(-9, y, 32, -7, y + 6, 34, "ivory")
        m.box(-9, y + 6, 32, -7, y + 12, 34, "teal")
    return m


def cone():
    """The sign from outside the shop on Meridian. It is not for sale and was not."""
    m = model(28, 28, 60)
    rod(m, 0, 0, 7, 0, 3, "gunmetal2")
    for z in range(3, 34):
        r = 1.6 + (z - 3) * 0.2
        rod(m, 0, 0, r, z, z + 1, "ochre" if z % 5 else "ochre2")
    rod(m, 0, 0, 8.6, 33, 36, "wood_warm")
    m.ellipsoid((0, 0, 40), (8.6, 8.6, 6), "fabric_rust")
    m.ellipsoid((0, 0, 47), (6.8, 6.8, 5), "ivory")
    m.ellipsoid((0, 0, 52), (4, 4, 3), "teal")
    m.ellipsoid((1, 0, 55), (2.4, 2.4, 2.4), "red2")
    return m


# ================================================================ the Starling


def starling_deck():
    """A lit floor in a ship that has to be dark. Nobody outside can hear it either."""
    d = small(5, 12, "umbra_black2")
    al = d.area(0, 0, 5, 12)
    d.plates(al, (1.5, 3.5), (3.4, 5.0, 10.4), "umbra_black", "war_gun2")
    q = d.area(1.0, 5.75, 4.0, 9.75, 0.08)
    d.put(q, "umbra_black", 1)
    rnd = np.random.RandomState(3)
    C = ("umbra_violet", "neon_pink2", "neon_cyan2", "umbra_seam", "umbra_violet", "neon_violet", "corv_navy")
    for i in range(6):
        for j in range(8):
            x, y = 1.06 + i * 0.485, 5.84 + j * 0.485
            c = C[(i * 3 + j * 2 + rnd.randint(2)) % 7]
            d.put(d.area(x, y, x + 0.44, y + 0.44, 0.05), c, 1)
            if c in ("umbra_seam", "neon_violet"):
                d.put(d.area(x + 0.07, y + 0.07, x + 0.37, y + 0.37, 0.05), "oru_lilac", 1)
    for x, y in ((0.5, 6.8), (4.5, 6.2), (0.6, 9.2), (4.4, 10.2), (0.9, 10.7), (3.0, 10.9)):
        d.put(np.hypot(d.X - x, d.Y - y) < 0.07, "oru_pale")
    return d


def ball():
    """Mirrors, a motor, a stand; and under it, headphones for whoever comes."""
    m = model(32, 40, 60)
    m.box(-9, 8, 0, 9, 16, 3, "umbra_black2")
    m.box(-2, 10, 0, 2, 14, 54, "umbra_black")
    line3(m, (0, 12, 53), (0, 0, 53), "umbra_black", r=1.4)
    line3(m, (0, 0, 52), (0, 0, 47), "steel2", r=0.6)
    X, Y = K.xy(m)
    for z in range(28, 48):
        r2 = 90 - (z - 37.5) ** 2
        if r2 > 0:
            q = X ** 2 + Y ** 2 < r2
            k = (np.floor(np.arctan2(Y, X) * 3.2) + z // 3) % 5
            for c, mm in ((0, "helix_white"), (1, "st_haze2"), (2, "oru_lilac"), (3, "st_haze"), (4, "steel")):
                m.g[q & (k == c), z] = M[mm]
    for i, (y, c) in enumerate(((-12, "neon_pink2"), (-4, "neon_cyan2"))):
        for s in (-1, 1):
            m.ellipsoid((s * 5, y, 3), (2, 3, 3), c)
        line3(m, (-5, y, 5), (0, y, 8), "umbra_black", r=0.8)
        line3(m, (0, y, 8), (5, y, 5), "umbra_black", r=0.8)
    return m


def decks():
    """Two turntables, and lights for the bass she can't play out loud."""
    m = model(34, 80, 34)
    m.box(-14, -36, 0, 5, 36, 16, "umbra_black2")
    for i in range(14):
        h = 3 + (i * 7) % 9
        m.box(5, -34 + i * 5, 3, 6, -31 + i * 5, 3 + h, "umbra_seam" if h > 7 else "umbra_violet")
    m.box(-15, -37, 16, 6, 37, 18, "umbra_black")
    X, Y = K.xy(m)
    for y, c in ((-20, "neon_pink"), (20, "neon_cyan")):
        e = np.hypot(X + 5, Y - y)
        m.g[e < 9, 18] = M["war_gun2"]
        m.g[(e < 8.4) & (np.floor(e) % 3 == 0), 18] = M["gunmetal"]
        m.g[e < 2.6, 18:20] = M[c]
        line3(m, (3, y + 9, 20), (-1, y + 3, 19), "steel", r=0.6)
    m.box(-11, -7, 18, 2, 7, 20, "gunmetal2")
    for i in range(4):
        for k in range(3):
            m.box(-9 + k * 4, -5 + i * 3, 20, -7 + k * 4, -4 + i * 3, 21, ("lamp_green", "umbra_seam", "neon_cyan")[k])
    for i, c in enumerate(("red2", "ivory2", "teal2", "umbra_violet")):
        m.box(-14, -34 + i * 3, 18, -12, -32 + i * 3, 27 - i % 2, c)
    return m


# ================================================================ the Flint


def flint_deck():
    """Carpet you can't hear yourself on, and a border of tiny foxes."""
    d = small(7, 11, "umbra_black2")
    al = d.area(0, 0, 7, 11)
    d.plates(d.area(0, 0, 7, 5), (2.3, 4.7), (3.4,), "umbra_black", "war_gun2")
    ha = d.area(0, 5, 7, 9)
    d.planks(ha, ("bark2", "bark", "bark2"), "umbra_black", 8, "x", 7)
    q = d.area(1.4, 5.95, 5.5, 8.35, 0.12)
    d.put(q, "st_wine", 1)
    d.put(q & ~d.area(1.5, 6.05, 5.4, 8.25, 0.1), "gold2", 1)
    b = q & ~d.area(1.85, 6.4, 5.05, 7.9, 0.1) & d.area(1.56, 6.11, 5.34, 8.19, 0.1)
    d.put(b, "umbra_black", 1)
    for i in range(12):
        for y in (6.25, 8.05):
            x = 1.75 + i * 0.315
            d.put(b & (((d.X - x) / 0.09) ** 2 + ((d.Y - y) / 0.04) ** 2 < 1), "rust2", 1)
            d.put(b & (np.hypot(d.X - x - 0.1, d.Y - y + 0.03) < 0.035), "rust2", 1)
            d.put(b & (np.hypot(d.X - x + 0.12, d.Y - y + 0.01) < 0.025), "ivory2", 1)
    u, v = (d.X - 3.45) / 0.9, (d.Y - 7.15) / 0.48
    d.put(q & (np.abs(u) + np.abs(v) < 1), "gold2", 1)
    d.put(q & (np.abs(u) + np.abs(v) < 0.88), "umbra_violet", 1)
    d.put(q & (np.abs(u) + np.abs(v) < 0.45), "gold2", 1)
    d.put(q & (np.abs(u) + np.abs(v) < 0.34), "st_wine", 1)
    ho = d.area(0, 9, 7, 11)
    d.put(ho, "umbra_black2")
    tread(d, ho, "umbra_black")
    d.put(ho & ((np.abs(d.X - 2.2) < 0.03) | (np.abs(d.X - 4.8) < 0.03)), "umbra_violet")
    return d


def shelf():
    """Overdue: all of them."""
    m = model(92, 24, 54)
    m.box(-44, -4, 0, 44, 10, 50, "bark2")
    m.box(-45, -5, 48, 45, 11, 51, "wood_warm2")
    rnd = np.random.RandomState(21)
    C = ("red2", "teal2", "ochre", "corv_navy", "ivory2", "olive", "umbra_violet", "rust2", "atlas_green2", "gold2")
    for k, z in enumerate((3, 18, 33)):
        m.box(-42, -5, z - 2, 42, 8, z, "wood_warm2")
        m.box(-42, -4, z, 42, 0, z + 13, "umbra_black")
        x = -41
        while x < 38:
            w, h = rnd.randint(2, 5), rnd.randint(8, 13)
            if rnd.rand() < 0.08:
                m.ellipsoid((x + 3, -2, z + 3), (3, 2, 3), "brass")
                x += 7
                continue
            c = C[rnd.randint(10)]
            m.box(x, -4, z, x + w, 0, z + h, c)
            m.box(x, -4.6, z + h - 3, x + w, -3, z + h - 2, "gold")
            x += w + (rnd.rand() < 0.15) * 2
        for s in (-14, 14):
            m.box(s, -5, z, s + 1, 6, z + 14, "wood_warm2")
    for x in (24, 32):
        line3(m, (x, -11, 0), (x, -5, 48), "wood_warm", r=0.9)
    for z in range(6, 46, 7):
        line3(m, (24, -11 + z / 8.0, z), (32, -11 + z / 8.0, z), "wood_warm", r=0.8)
    return m


def games():
    """Two armchairs and a game that has been on since the last war."""
    m = model(76, 44, 30)
    for s, c in ((-1, "st_wine"), (1, "atlas_green2")):
        x = 23 * s
        cushion(m, min(x - 9, x + 9), -11, max(x - 9, x + 9), 11, 3, 10, c, r=3)
        m.box(x + (6 if s > 0 else -10), -12, 3, x + (10 if s > 0 else -6), 12, 22, c)
        for y in (-13, 9):
            m.box(x - 9, y, 3, x + 9, y + 4, 14, c)
            m.box(x - 9, y, 14, x + 8, y + 4, 15, "wood_warm2")
        for a in (-8, 6):
            m.box(x + a, -11, 0, x + a + 2, 11, 3, "bark2")
    rod(m, 0, 0, 2, 0, 12, "gunmetal")
    rod(m, 0, 0, 6, 0, 2, "gunmetal2")
    games_top(m, 15, 12, 12)
    return m


def f_bed():
    m = cot(S["umb"] if "umb" in S else S["war"], "umbra_black", "ivory2", "st_wine", "gold2")
    m.box(-6, -14, 14, 3, -6, 16, "teal2")
    m.box(-5, -13, 16, 2, -7, 16.6, "ivory")
    return m


# ================================================================ the Badger


def badger_deck():
    """Duckboards over a flower meadow somebody painted from memory."""
    d = small(5, 11, "opt_iron2")
    d.plates(d.area(0, 0, 5, 5), (2.5,), (3.4,), "opt_iron", "hdeck")
    ha = d.area(0, 5, 5, 8)
    n = np.floor(d.Y * 3.6)
    d.put(ha, "opt_yellow2")
    X6, Y6 = d.X * 3.6 + (n % 2) * 0.5, d.Y * 3.6
    e = np.maximum(np.abs(np.mod(X6, 1) - 0.5) * 1.15, np.abs(np.mod(Y6, 1) - 0.5) * 0.7 + np.abs(np.mod(X6, 1) - 0.5) * 0.6)
    d.put(ha & (e > 0.44), "bark2")
    r = grain(d, 1)
    cell = np.random.RandomState(8).rand(80, 80)[np.floor(Y6).astype(int) % 80, np.floor(X6).astype(int) % 80]
    d.put(ha & (e <= 0.44) & (cell > 0.8), "ochre")
    d.put(ha & (e <= 0.44) & (cell < 0.12), "ochre2")
    ho = d.area(0, 8, 5, 11)
    d.put(ho, "ter_grass3")
    d.put(ho & (r > 0.8), "ter_grass1")
    d.put(ho & (r < 0.1), "ter_moss")
    rnd = np.random.RandomState(11)
    for i in range(46):
        x, y = rnd.uniform(0.1, 4.9), rnd.uniform(8.2, 10.9)
        t = np.arctan2(d.Y - y, d.X - x)
        c = ("ivory", "red2", "umbra_violet", "ter_flower", "blue")[i % 5]
        d.put(ho & (np.hypot(d.X - x, d.Y - y) < 0.08 + 0.04 * np.cos(t * 5)), c)
        d.put(ho & (np.hypot(d.X - x, d.Y - y) < 0.028), "opt_yellow")
    w = ho & (np.abs(d.X - 2.5) < 0.6) & (np.mod(d.Y * 4, 1) < 0.72)
    d.put(w, "wood_warm2", 2)
    return d


def hive():
    """Two hives, a smoker, and more bees than the licence says."""
    m = model(34, 72, 42)
    for y, c, n in ((-18, "ivory", 3), (17, "teal", 2)):
        m.box(-13, y - 12, 0, 9, y + 12, 3, "wood_warm2")
        for k in range(n):
            m.box(-12, y - 11, 3 + k * 8, 8, y + 11, 10 + k * 8, c)
            m.box(-12, y - 11, 10 + k * 8, 8, y + 11, 11 + k * 8, "ivory2")
            m.box(8, y - 3, 5 + k * 8, 9, y + 3, 7 + k * 8, "wood_warm2")
        z = 3 + n * 8
        m.box(-14, y - 13, z, 10, y + 13, z + 3, "wood_warm")
        m.box(8, y - 5, 3, 10, y + 5, 5, "bark2")
    rnd = np.random.RandomState(5)
    for i in range(15):
        x, y, z = rnd.uniform(-10, 14), rnd.uniform(-32, 32), rnd.uniform(20, 38)
        m.box(x, y, z, x + 2, y + 1, z + 1, "opt_yellow")
        m.box(x + 1, y, z, x + 2, y + 1, z + 1, "dark")
    rod(m, -4, 17, 4, 22, 30, "copper")
    line3(m, (-4, 17, 30), (0, 14, 34), "copper", r=1.6)
    return m


def jars():
    """This year's, last year's, and one from a place that isn't there now."""
    m = model(34, 26, 44)
    m.box(-15, 4, 0, 15, 9, 40, "wood_warm2")
    for z in (0, 13, 26, 38):
        m.box(-15, -6, z, 15, 6, z + 2, "wood_warm")
    C = ("fire_yellow", "ochre", "opt_yellow", "ember", "ochre2")
    for k, z in enumerate((2, 15, 28)):
        for i in range(4):
            if (i * 3 + k) % 9 == 5:
                continue
            x = -10.5 + i * 7
            rod(m, x, -1, 2.6, z, z + 6, C[(i + k * 2) % 5])
            rod(m, x, -1, 2.8, z + 6, z + 8, ("red2", "ivory", "teal2")[(i + k) % 3])
            m.box(x - 1, -4, z + 2, x + 2, -3, z + 4, "ivory")
    return m


def b_cot():
    return cot(S["opt"], "wood_warm2", "ivory", "opt_yellow2", "bark2")


# ================================================================ the Drover


def drover_deck():
    """Flour on everything. You can see where the cat walked."""
    d = small(5, 13, "atlas_green2")
    d.plates(d.area(0, 0, 5, 5), (2.5,), (3.4,), "atlas_green", "atlas_cream2")
    ha = d.area(0, 5, 5, 8)
    checks(d, ha, "atlas_cream", "fabric_rust", 12)
    d.put(ha & ((d.u % 12 == 0) | (d.v % 12 == 0)), "atlas_cream2")
    ho = d.area(0, 8, 5, 13)
    d.planks(ho, ("wood_warm", "ochre2", "wood_warm"), "wood_warm2", 10, "y", 9)
    n = grain(d, 5)
    for x, y, a, b in ((1.3, 6.6, 0.8, 0.45), (3.4, 6.9, 0.5, 0.35), (2.4, 8.8, 0.7, 0.4)):
        e = ((d.X - x) / a) ** 2 + ((d.Y - y) / b) ** 2
        d.put((ha | ho) & (n > 0.25 + e * 0.75), "ivory")
    for i in range(9):                                                        # the cat
        x, y = 1.9 + 0.35 * np.sin(i * 0.7) + (i % 2) * 0.16, 8.9 + i * 0.4
        d.put(np.hypot(d.X - x, d.Y - y) < 0.05, "ivory")
        for k in (-1, 0, 1):
            d.put(np.hypot(d.X - x - k * 0.05, d.Y - y + 0.075) < 0.03, "ivory")
    d.put(ho & (np.abs(np.abs(d.X - 2.5) - 1.05) < 0.03), "atlas_green")
    return d


def oven():
    """Brick, wood fired, bolted down, and against at least four regulations."""
    m = model(62, 38, 48)
    m.box(-28, -12, 0, 28, 15, 14, "rust2")
    for z in range(0, 14, 4):
        front(m, -28, 28, z, z + 1, "fabric_oat2")
    front(m, -22, -4, 2, 11, "bark2")
    for x in range(-20, -5, 4):
        m.box(x, -11, 3, x + 3, -8, 6 + x % 3, "wood_warm")
    m.box(-29, -13, 14, 29, 16, 16, "ter_conc")
    X, Y = K.xy(m)
    for z in range(16, 40):
        t = (z - 16) / 24.0
        q = ((X + 4) / 23.0) ** 2 + ((Y - 3) / 13.0) ** 2 < 1 - t ** 2.2
        m.g[q, z] = M["rust2" if (z // 3) % 2 else "fabric_rust"]
        if z % 3 == 0:
            m.g[q & (Y < 0), z] = M["fabric_oat2"]
    for x in range(-13, 6):
        for z in range(17, 30):
            if ((x + 3.5) / 9.0) ** 2 + ((z - 17) / 12.0) ** 2 < 1:
                m.box(x, -13, z, x + 1, 2, z + 1, "dark")
                m.box(x, -11.4, z, x + 1, -9, z + 1, "ember" if z < 21 else "fire_dark")
    for x in (-9, -3, 2):
        m.box(x, -13, 17, x + 3, -10, 20, "fire_yellow" if x == -3 else "fire_orange")
    m.box(-9, 7, 38, -1, 14, 47, "gunmetal")
    m.box(20, -8, 16, 27, 6, 18, "wood_warm")
    m.ellipsoid((23, -1, 20), (4, 6, 3), "ochre")
    line3(m, (26, 10, 16), (26, 12, 44), "wood_warm2", r=0.8)
    m.box(22, 11, 42, 30, 13, 47, "wood_warm")
    return m


def trays():
    """Loaves cooling: round, long, plaited, and one shaped like the ship."""
    m = model(34, 76, 40)
    for y in (-34, 32):
        for x in (-14, 6):
            m.box(x, y, 0, x + 2, y + 2, 36, "steel2")
    rnd = np.random.RandomState(2)
    for z in (5, 18, 31):
        m.box(-14, -34, z, 8, 34, z + 1, "steel")
        for i in range(6):
            y = -28 + i * 11
            c = ("ochre", "wood_warm", "ochre2", "fabric_rust")[rnd.randint(4)]
            if i % 3 == 0:
                m.ellipsoid((-3, y, z + 3), (6, 4.6, 4), c)
                m.box(-6, y, z + 6, 0, y + 1, z + 7, "ivory2")
            elif i % 3 == 1:
                for k in (-1, 1):
                    m.ellipsoid((-3, y + k * 2.4, z + 2.4), (9, 2, 2.6), c)
            else:
                for k in range(5):
                    m.ellipsoid((-10 + k * 3.4, y + (k % 2) * 1.6 - 0.8, z + 2.6), (2.8, 2.8, 2.8), c)
    return m


def d_cot():
    return cot(S["war"], "atlas_green2", "ivory", "fabric_rust", "atlas_cream")


# ================================================================ the Limpet


def limpet_deck():
    """Broken plates set in grout. Waste not."""
    d = small(5, 11, "st_haze")
    d.plates(d.area(0, 0, 5, 5), (2.5,), (3.4,), "gunmetal", "teal2")
    al = d.area(0, 5, 5, 11)
    rnd = np.random.RandomState(17)
    P = np.stack([rnd.uniform(-0.2, 5.2, 260), rnd.uniform(4.8, 11.2, 260)], 1)
    x, y = d.X, d.Y
    f = np.full(x.shape, 9.0)
    s = np.full(x.shape, 9.0)
    who = np.zeros(x.shape, int)
    for i, (a, b) in enumerate(P):
        e = np.hypot(x - a, y - b)
        nw = e < f
        s = np.where(nw, f, np.minimum(s, e))
        who = np.where(nw, i, who)
        f = np.minimum(f, e)
    C = np.array([M[c] for c in ("teal2", "ivory", "blue2", "teal", "st_haze2", "ivory2", "fabric_rust", "corv_navy")])
    rr = np.hypot(P[:, 0] - 2.5, (P[:, 1] - 8.2))
    band = (rr * 2.1).astype(int)
    pick = np.where(band % 4 == 0, 2, np.where(band % 4 == 1, 3, np.where(band % 4 == 2, 1, 0)))
    pick = np.where(rnd.rand(260) < 0.16, rnd.randint(0, 8, 260), pick)
    col = C[pick][who]
    for c in np.unique(col):
        d.c[al & (col == c)] = c
    d.put(al & (s - f < 0.05), "ter_conc2")
    d.put(al & (blob(d, 1.3, 7.2, 0.35, 0.2, 0.3) | blob(d, 1.9, 9.6, 0.2, 0.14, 0.3)), "fabric_oat2", 1)       # slip
    return d


def wheel():
    """The wheel, a bowl half thrown, a bucket of slip, a stool with a history."""
    m = model(38, 60, 32)
    m.box(-14, 0, 0, 14, 24, 11, "wood_warm2")
    m.box(-15, -1, 11, 15, 25, 13, "wood_warm")
    rod(m, 0, 12, 9.6, 13, 15, "steel2")
    for z in range(15, 24):
        r = 3.6 + (z - 15) * 0.42
        rod(m, 0, 12, r, z, z + 1, "fabric_oat2" if z % 3 else "fabric_oat")
    rod(m, 0, 12, 5, 21, 24.4, "wood_warm2")
    for k in range(5):
        m.ellipsoid((-11 + k * 5, 3 + k % 2 * 18, 13), (2, 2, 1), "fabric_oat")
    rod(m, 0, -14, 6, 0, 10, "wood_warm2")
    rod(m, 0, -14, 7, 10, 12, "teal2")
    rod(m, 12, -8, 4.6, 0, 9, "steel")
    rod(m, 12, -8, 3.6, 8, 9.6, "fabric_oat2")
    return m


def kiln():
    """Cone ten by midnight. Don't open it to look."""
    m = model(36, 40, 50)
    rod(m, 0, 2, 14, 0, 4, "gunmetal2")
    rod(m, 0, 2, 13, 4, 32, "helix_white2")
    for z in (8, 18, 28):
        rod(m, 0, 2, 13.6, z, z + 2, "steel2")
    m.ellipsoid((0, 2, 32), (13, 13, 6), "steel")
    rod(m, 0, 2, 3, 37, 42, "gunmetal")
    for z in (13, 23):
        m.box(-2, -14, z, 3, -10, z + 3, "fire_yellow")
        m.box(-3, -13, z - 1, 4, -10, z + 4, "ember")
        m.box(-1, -14, z, 2, -11, z + 3, "fire_white")
    m.box(8, -12, 9, 14, -8, 18, "gunmetal2")
    m.box(9, -13, 14, 13, -11, 17, "lamp_red")
    return m


def pots():
    """Shelves of them, all slightly wrong, which is how you can tell."""
    m = model(34, 26, 46)
    m.box(-15, 5, 0, 15, 9, 42, "st_haze")
    for z in (0, 14, 28):
        m.box(-15, -6, z, 15, 6, z + 2, "wood_warm")
    rnd = np.random.RandomState(6)
    C = ("teal2", "ivory", "blue2", "fabric_rust", "teal", "ochre2", "corv_navy")
    for k, z in enumerate((2, 16, 30)):
        for i in range(3):
            x, c = -9.6 + i * 9.6, C[(i * 2 + k * 3) % 7]
            h, r = rnd.randint(6, 11), rnd.uniform(2.4, 3.8)
            for q in range(h):
                t = q / float(h)
                rod(m, x, 0, r * (0.65 + 0.5 * np.sin(np.pi * (0.15 + 0.75 * t))), z + q, z + q + 1, c if t > 0.35 or i % 2 else "fabric_oat2")
            rod(m, x, 0, r * 0.45, z + h - 1, z + h + 0.4, "bark2")
    return m


def l_cot():
    return cot(S["war"], "teal2", "ivory", "blue2", "st_haze2")


# ================================================================ the Cuttle


def cuttle_deck():
    """Ink. It started as one spill, and then it seemed a shame to stop."""
    d = small(5, 14, "ter_sand")
    d.plates(d.area(0, 0, 5, 5), (2.5,), (3.4,), "teal2", "fabric_oat")
    al = d.area(0, 5, 5, 14)
    d.planks(al, ("fabric_oat2", "ter_sand", "fabric_oat2"), "wood_warm2", 9, "y", 4)
    k = d.X - 2.55, d.Y - 9.2
    q = (k[0] / 0.62) ** 2 + (k[1] / 0.95) ** 2 < 1                              # a cuttlefish, life size for some
    d.put(q & al, "corv_navy2", 0)
    d.put(al & ((k[0] / 0.8) ** 2 + (k[1] / 1.05) ** 2 < 1) & ~q & (np.mod(np.arctan2(k[1], k[0]) * 7, 1) < 0.6), "corv_navy", 0)
    for i in range(8):
        a = (i - 3.5) * 0.17
        for t in np.linspace(0, 1, 13):
            x, y = 2.55 + a * (0.9 + 2.0 * t) + 0.1 * np.sin(t * 8 + i * 2), 10.0 + t * (2.6 - abs(i - 3.5) * 0.24)
            d.put(al & (np.hypot(d.X - x, d.Y - y) < 0.1 * (1.15 - t)), "corv_navy2")
    for s in (-1, 1):
        d.put(np.hypot((k[0] - s * 0.3), (k[1] - 0.55) * 1.4) < 0.13, "ivory")
        d.put((np.abs(k[0] - s * 0.3) < 0.09) & (np.abs(k[1] - 0.55) < 0.03), "corv_navy2")
    for i in range(5):
        d.put(q & (np.abs(k[1] + 0.6 - i * 0.2 - 0.05 * np.sin(k[0] * 9 + i)) < 0.022), "teal2")
    rnd = np.random.RandomState(7)
    for i in range(22):
        x, y = rnd.uniform(0.1, 4.9), rnd.uniform(5.3, 13.6)
        d.put(al & (np.hypot(d.X - x, d.Y - y) < rnd.uniform(0.02, 0.09)), ("corv_navy2", "red2", "teal2")[i % 3])
    return d


def press():
    """Cast iron, one lever, prints anything: bills, ballads, bad news."""
    m = model(42, 60, 50)
    for y in (-13, 11):
        m.box(-13, y, 0, 13, y + 3, 6, "gunmetal2")
        for x in (-12, 9):
            m.box(x, y, 0, x + 3, y + 3, 38, "gunmetal")
        m.box(-12, y, 36, 12, y + 3, 42, "gunmetal2")
    m.box(-12, -27, 14, 12, 26, 17, "steel2")
    m.box(-10, -25, 17, 10, -4, 18.6, "ivory")
    for i in range(5):
        m.box(-7, -9 - i * 3, 18, 7 - (i * 4) % 5, -8 - i * 3, 19.4, "red2" if i == 0 else "corv_navy")
    m.box(-11, -9, 24, 11, 10, 28, "gunmetal2")
    rod(m, 0, 0, 3.4, 28, 40, "steel")
    m.box(-3, -13, 40, 3, 14, 44, "gunmetal")
    m.ellipsoid((0, 0, 45), (4, 4, 4), "brass")
    line3(m, (0, 0, 34), (17, -10, 36), "steel", r=1.2)
    m.ellipsoid((17, -10, 36), (2, 2, 2), "red2")
    rod(m, 0, 20, 7, 17, 19, "corv_navy2")
    return m


def prints():
    """Today's, drying. Mind your head."""
    m = model(30, 104, 54)
    for y in (-49, 47):
        m.box(-12, y, 0, -8, y + 3, 50, "wood_warm2")
    line3(m, (-10, -48, 49), (-10, 48, 49), "ivory2", r=0.7)
    m.box(-13, -48, 0, 4, 48, 11, "wood_warm2")
    m.box(-14, -49, 11, 5, 49, 13, "wood_warm")
    C = ("red2", "corv_navy", "teal2", "ochre", "corv_navy")
    for i in range(5):
        y = -44 + i * 18.4
        for z in range(27, 48):
            t = (47 - z) * 0.42                                               # the sheet swings out, so it can be read from above
            m.box(-10 + t, y, z, -9 + t, y + 14, z + 1, "ivory")
            u = z - 27
            if 11 < u < 18:
                m.box(-9.4 + t, y + 2, z, -8.6 + t, y + 12, z + 1, C[i])
            elif u in (3, 6, 9):
                m.box(-9.4 + t, y + 2, z, -8.6 + t, y + 12 - (u * i) % 5, z + 1, "corv_navy")
    for y, c in ((-38, "red2"), (-24, "corv_navy2"), (-10, "teal2")):
        rod(m, -5, y, 4.4, 13, 18, "steel2")
        rod(m, -5, y, 3.6, 17, 18.4, c)
    for k in range(5):
        m.box(-11, 8, 13 + k, 2, 26, 14 + k, "ivory" if k % 2 else "fabric_oat")
    m.box(-11, 31, 13, 2, 45, 16, "bark2")
    for i in range(3):
        for k in range(4):
            m.box(-10 + i * 4, 32 + k * 3, 16, -8 + i * 4, 34 + k * 3, 17, "steel")
    return m


def c_cot():
    return cot(S["war"], "wood_warm2", "ivory", "corv_navy", "red2")


# ================================================================ the Mistral


def mistral_deck():
    """Racing green baize carpet with the four suits on it. The house always flies."""
    d = small(5, 16, "wood_warm2")
    d.plates(d.area(0, 0, 5, 5), (2.5,), (3.4,), "bark2", "gold2")
    al = d.area(0, 5, 5, 16)
    a = np.floor((d.X + d.Y) * 1.5) + 40, np.floor((d.X - d.Y) * 1.5) + 40
    d.put(al, "atlas_green2")
    d.put(al & ((np.mod((d.X + d.Y) * 1.5, 1) < 0.05) | (np.mod((d.X - d.Y) * 1.5, 1) < 0.05)), "gold2")
    p, q = np.mod((d.X + d.Y) * 1.5, 1) - 0.5, np.mod((d.X - d.Y) * 1.5, 1) - 0.5
    u, v = (p + q) / 1.5, (p - q) / 1.5                                        # from each diamond's middle, in tiles
    kind = (a[0] + a[1] * 2) % 4
    au = np.abs(u)
    heart = (np.hypot(au - 0.06, v + 0.04) < 0.075) | ((au + (v + 0.02) * 0.85 < 0.125) & (v > -0.03))
    dia = au * 1.3 + np.abs(v) < 0.14
    spade = (np.hypot(au - 0.055, v - 0.03) < 0.07) | ((au - (v - 0.0) * 0.85 < 0.11) & (v < 0.03) & (v > -0.14)) | ((au < 0.02) & (v > 0) & (v < 0.14))
    club = (np.hypot(au - 0.065, v - 0.03) < 0.06) | (np.hypot(u, v + 0.06) < 0.06) | ((au < 0.02) & (v > 0) & (v < 0.14))
    d.put(al & (((kind == 0) & heart) | ((kind == 2) & dia)), "red2")
    d.put(al & (((kind == 1) & spade) | ((kind == 3) & club)), "umbra_black")
    d.put(d.area(0, 5, 5, 5.08) | d.area(0, 9.95, 5, 10.05) | d.area(0, 15.8, 5, 15.9), "gold2", 1)
    d.put(al & ((np.abs(d.X - 0.14) < 0.03) | (np.abs(d.X - 4.86) < 0.03)), "gold2", 1)
    return d


def table():
    """Green cloth, five hands dealt, a wheel at the end. Nobody has cheated today."""
    m = model(58, 72, 26)
    X, Y = K.xy(m)
    t = rr_mask(m, -19, -30, 19, 30, 14)
    rod(m, 0, 12, 5, 0, 11, "wood_warm2")
    rod(m, 0, -12, 5, 0, 11, "wood_warm2")
    m.g[t, 11:13] = M["wood_warm2"]
    m.g[t, 13] = M["atlas_green"]
    m.g[t & ~K.erode(t, 3), 13:15] = M["wood_warm"]
    m.g[K.erode(t, 5) & ~K.erode(t, 6), 13] = M["gold2"]
    e = np.hypot(X, Y - 15)
    a = np.floor(np.arctan2(Y - 15, X) / TAU * 18 + 18).astype(int)
    m.g[e < 10.4, 14] = M["wood_warm2"]
    m.g[(e < 9) & (e > 5), 14] = M["umbra_black"]
    m.g[(e < 9) & (e > 5) & (a % 2 == 0), 14] = M["red2"]
    m.g[e < 5, 14] = M["wood_warm"]
    m.g[e < 1.6, 14:17] = M["gold"]
    m.box(6, 18, 15, 7.6, 19.6, 16, "helix_white")
    for x, y, n in ((-11, 0, 2), (11, -2, 2), (-10, -14, 3), (10, -16, 2), (0, -23, 2)):
        for k in range(n):
            m.box(x - 3 + k * 3, y - 2, 14, x - 1 + k * 3, y + 2, 14.6 + k * 0.5, "ivory")
            m.box(x - 3 + k * 3, y, 14, x - 2 + k * 3, y + 1, 15, "red2" if k % 2 else "umbra_black")
    for x, y, c, h in ((-3, -8, "red2", 4), (1, -10, "ivory2", 3), (3, -6, "corv_navy", 5), (-1, -4, "gold", 3), (-13, -5, "red2", 3)):
        rod(m, x, y, 1.6, 14, 14 + h, c)
    for x, y in ((-25, -14), (25, -10), (25, 14)):
        rod(m, x, y, 1.4, 0, 9, "gold2")
        rod(m, x, y, 4, 9, 12, "st_wine")
    return m


def bar():
    """Cut glass, a siphon, and a mirror that makes it twice the ship."""
    m = model(62, 24, 52)
    m.box(-29, -7, 0, 29, 9, 16, "wood_warm2")
    for i in range(5):
        front(m, -27 + i * 11, -18 + i * 11, 2, 14, "bark2")
        front(m, -24 + i * 11, -21 + i * 11, 5, 11, "gold2")
    m.box(-30, -8, 16, 30, 10, 18, "umbra_black")
    m.box(-28, 6, 18, 28, 10, 48, "wood_warm2")
    m.box(-25, 5, 21, 25, 7, 45, "st_haze2")
    for i in range(8):
        m.box(-25 + i * 5, 4.6, 22 + i * 2, -23 + i * 5, 6, 26 + i * 2, "helix_white")
    m.box(-29, 4, 47, 29, 10, 50, "gold2")
    C = ("ochre", "atlas_green", "red2", "ivory2", "teal2", "umbra_violet", "ochre2")
    for i in range(7):
        x = -24 + i * 6
        rod(m, x, 3, 2, 18, 25 + i % 3, C[i])
        rod(m, x, 3, 1, 25, 30 + i % 3, C[i])
    rod(m, 21, -1, 3, 18, 26, "helix_cyan")
    rod(m, 21, -1, 1.4, 26, 31, "steel")
    for x in (-18, -11, -4):
        rod(m, x, -4, 1.8, 20, 24, "helix_white2")
        rod(m, x, -4, 1.2, 23, 24.2, "ochre")
        rod(m, x, -4, 0.7, 18, 20, "helix_white2")
    return m


def m_cot():
    return cot(S["war"], "gold2", "ivory", "atlas_green2", "gold")


# ================================================================ the Cruiser


def cruiser_deck():
    """A first home on moving day: clean pale plates, a bright rug, tape marks
    for the furniture that hasn't come yet and somebody's shoe prints."""
    d = small(3, 14, "helix_white2")
    al = d.area(0, 0, 3, 14)
    d.plates(al, (1.5,), (3.0, 5.0, 10.0, 12.0), "st_haze", "helix_white2")
    ho = d.area(0.06, 5.06, 2.94, 9.94)
    d.planks(ho, ("st_haze2", "helix_white2", "ivory2"), "st_haze", 9, "y", 5)
    rug = d.area(1.02, 5.4, 2.05, 7.6, 0.1)
    d.put(rug, "teal2", 1)
    d.put(rug & (d.v % 20 < 4), "ivory2")
    d.put(rug & (d.v % 20 > 13) & (d.v % 20 < 16), "ochre")
    for x0, y0, x1, y1 in ((0.12, 9.1, 0.9, 9.8),):                        # where the table will go
        q = d.area(x0, y0, x1, y1) & ~d.area(x0 + 0.05, y0 + 0.05, x1 - 0.05, y1 - 0.05)
        d.put(q & ((d.u + d.v) % 9 < 6), "corv_navy")
    for i in range(5):                                                         # in from the ramp, and one step back for the kettle
        d.put(blob(d, 1.42 + 0.16 * (i % 2), 12.6 - i * 0.62, 0.05, 0.1, 0.1), "st_haze")
    hazard(d, d.area(0.05, 13.72, 2.95, 13.96), "helix_cyan", "corv_navy")
    return d


def bed():
    """A mattress on two pallets, made with great care, under a string of lights."""
    m = model(34, 82, 46)
    for y in (-37, -20, -3, 14, 31):
        m.box(-14, y, 0, 14, y + 6, 4, "wood_warm2")
    for x in (-14, -5, 4):
        m.box(x, -38, 4, x + 9, 38, 7, "wood_warm")
    m.box(-13, -36, 7, 13, 36, 14, "ivory2")
    m.box(-14, -37, 11, 14, 14, 16, "teal")
    for y in (-28, -14, 0):
        m.box(-14, y, 16, 14, y + 4, 17, "ivory")
    m.box(-14, 9, 16, 14, 14, 17, "ochre")
    m.ellipsoid((0, 25, 16), (10, 7, 4), "ivory")
    for y in (-38, 36):
        m.box(-16, y, 0, -14, y + 2, 41, "helix_white")
    line3(m, (-15, -37, 40), (-15, 0, 35), "dark", r=0.5)
    line3(m, (-15, 0, 35), (-15, 37, 40), "dark", r=0.5)
    for i in range(9):
        y = -32 + i * 8
        z = int(35 + 5 * (y / 36.0) ** 2)
        m.box(-16, y, z - 3, -13, y + 2, z, "lamp_amber" if i % 2 else "lamp_white")
    return m


def boxes():
    """Everything you own: three boxes, a plant that rode up front, a guitar."""
    m = model(30, 46, 52)
    for x0, y0, z0, x1, y1, z1, c in ((-10, -4, 0, 10, 18, 16, "bark2"), (-8, -20, 0, 9, -6, 12, "wood_warm2"), (-7, 0, 16, 8, 15, 28, "bark2")):
        m.box(x0, y0, z0, x1, y1, z1, c)
        m.box(x0, (y0 + y1) // 2 - 1, z1, x1, (y0 + y1) // 2 + 2, z1 + 0.6, "ivory2")
        m.box((x0 + x1) // 2 - 3, y0 - 0.6, z0 + 5, (x0 + x1) // 2 + 4, y0, z0 + 9, "ivory")
    rod(m, 0, 7, 4, 28, 34, "helix_white")
    for a in range(7):
        t = a * TAU / 7
        line3(m, (0, 7, 34), (6 * np.cos(t), 7 + 5 * np.sin(t), 42 + a % 3 * 2), "atlas_green" if a % 2 else "atlas_green2", r=1.3)
    m.ellipsoid((1, -13, 14), (6, 5, 2.4), "ochre")                             # the guitar, on its back
    m.box(-13, -14, 13, -4, -12, 15, "bark2")
    rod(m, 1, -13, 1.6, 15.6, 16.6, "dark")
    return m


def chair():
    """A folding garden chair and a radio on the floor: the living room, so far."""
    m = model(30, 34, 34)
    for sx in (-10, 9):
        line3(m, (sx, -9, 1), (sx, 9, 15), "steel", r=0.9)
        line3(m, (sx, 9, 1), (sx, -9, 15), "steel", r=0.9)
        line3(m, (sx, -10, 14), (sx, -13, 30), "steel", r=0.9)
    for k in range(6):
        m.box(-9, -9 + k * 3, 14, 9, -7 + k * 3, 15, "teal" if k % 2 else "ivory2")
    for k in range(5):
        m.box(-9, -13, 17 + k * 3, 9, -12, 19 + k * 3, "teal" if k % 2 else "ivory2")
    m.box(-6, 12, 0, 6, 16, 9, "red2")
    front(m, -5, -1, 2, 7, "dark")
    front(m, 1, 5, 4, 7, "lamp_amber")
    line3(m, (5, 14, 9), (9, 14, 20), "steel", r=0.5)
    return m


def crate():
    """An upturned crate for a table: a kettle, one mug, the ship's handbook."""
    m = model(30, 30, 34)
    m.box(-11, -9, 0, 11, 10, 14, "wood_warm2")
    for z in (2, 8):
        front(m, -11, 11, z, z + 4, "wood_warm")
    m.box(-12, -10, 14, 12, 11, 16, "wood_warm")
    rod(m, -5, 3, 4.6, 16, 23, "steel")
    rod(m, -5, 3, 2, 23, 25, "red2")
    line3(m, (-1, 3, 19), (3, 3, 23), "steel", r=0.9)
    rod(m, 6, 5, 2.4, 16, 21, "helix_cyan")
    rod(m, 6, 5, 1.5, 20, 21, "bark2")
    m.box(-6, -8, 16, 5, -2, 18, "ivory")
    m.box(-6, -8, 18, 0, -2, 18.6, "helix_cyan")
    return m


PIECES = {
    "cruiser": {"bed": bed, "boxes": boxes, "crate": crate, "chair": chair},
    "tusker": {"bag": bag, "bell": bell, "irons": irons},
    "stiletto": {"board": board, "rail": rail},
    "partisan": {"kites": kites, "coil": coil},
    "halyard": {"holes": holes, "sacks": sacks},
    "petrel": {"nests": nests, "scope": scope},
    "tern": {"freezer": freezer, "cone": cone},
    "starling": {"ball": ball, "decks": decks},
    "flint": {"shelf": shelf, "games": games, "cot": f_bed},
    "badger": {"hive": hive, "jars": jars, "cot": b_cot},
    "drover": {"oven": oven, "trays": trays, "cot": d_cot},
    "limpet": {"wheel": wheel, "kiln": kiln, "pots": pots, "cot": l_cot},
    "cuttle": {"press": press, "prints": prints, "cot": c_cot},
    "mistral": {"table": table, "bar": bar, "cot": m_cot},
}
DECKS = {"cruiser": cruiser_deck, "tusker": tusker_deck, "stiletto": stiletto_deck, "partisan": partisan_deck, "halyard": halyard_deck, "petrel": petrel_deck,
         "tern": tern_deck, "starling": starling_deck, "flint": flint_deck, "badger": badger_deck, "drover": drover_deck,
         "limpet": limpet_deck, "cuttle": cuttle_deck, "mistral": mistral_deck}
