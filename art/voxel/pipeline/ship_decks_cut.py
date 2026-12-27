"""Galaxy at Large: the hand-drawn decks of the six ships cut like stones
(fine_cut.py; vx_sk_<ship>_*). Same rules as ship_decks_large.py; plans in
godot/src/stations/ship_decks_cut.gd. Every room lies inside the outline of
its hull: narrow at the bridge, out into the roots of the wings behind it.

| Ship | What she is | Her own pieces |
|---|---|---|
| merlin | a falconer's loft | perch (and the falcon on it), lures, cot |
| goshawk | a perfumer's | organ (of bottles), table, tea; well (the turret, folded), still, cots |
| gyrfalcon | an ice rink in the dark | skates, cocoa, table, fir, lamps; shop, resurfacer, cots |
| buckler | a painter of coats of arms | shields, easel, cot |
| mace | a village smithy | forge, table, shoes; hammer, shop, cots |
| claymore | a distillery | hearth, longtable, casks; still_a, still_b, safe, tun, shop, cots |
"""
import math

from ship_decks_capital import bay
from ship_decks_kit import (K, M, UMB, WAR, barrel, bear, bench, book, bridge, chair, cot, deck, frame, front, grain, hold, jars, lantern, leaves,
                            line3, model, mug, np, plate, rod, rug, shelves, table, toolwall, vice)

SHAPES = {
    "merlin": (7, [("nose", 2, 2), ("bridge", 3, 2), ("hab", 4, 0), ("cargo", 3, 1)]),
    "goshawk": (13, [("nose", 2, 4), ("bridge", 3, 3), ("hab", 5, 1), ("workdeck", 5, 0), ("cargo", 4, 3)]),
    "gyrfalcon": (21, [("nose", 2, 6), ("bridge", 3, 4), ("hab", 10, 0), ("crew", 7, 0), ("workdeck", 9, 0), ("cargo", 8, 0), ("bay", 15, 0), ("engine", 2, 0)]),
    "buckler": (7, [("nose", 2, 2), ("bridge", 3, 2), ("hab", 4, 0), ("cargo", 3, 1)]),
    "mace": (17, [("nose", 2, 5), ("bridge", 3, 3), ("hab", 5, 0), ("crew", 4, 0), ("workdeck", 4, 1), ("cargo", 3, 4)]),
    "claymore": (21, [("nose", 2, 6), ("bridge", 3, 4), ("hab", 11, 0), ("crew", 7, 0), ("workdeck", 9, 0), ("cargo", 14, 0)]),
}


def polar(d, x, y):
    return np.hypot(d.X - x, d.Y - y), np.degrees(np.arctan2(d.Y - y, d.X - x))


def facets(d, q, mats, seam, step=1.6):
    """Plates cut on the slant, as the hull is."""
    a, b = np.floor((d.X + d.Y * 0.6) / step), np.floor((d.X - d.Y * 0.6) / step)
    d.put(q, mats[0])
    d.put(q & (np.mod(a + b, 2) == 0), mats[1])
    for k in (d.X + d.Y * 0.6, d.X - d.Y * 0.6):
        d.put(q & (np.mod(k / step, 1) < 0.035 / step), seam)


# ================================================================ the Merlin


def merlin_deck():
    """Straw on dark boards, a glove's width of clean floor round the perch."""
    d, at, _ = deck(SHAPES["merlin"], "umbra_black2")
    n = grain(d, 301)
    bridge(d, at, "umbra_black2", "umbra_violet")
    h = at["hab"]
    d.planks(h, ("bark2", "bark", "bark2"), "umbra_black", 8, "y", 5)
    r, _ = polar(d, 1.7, 7.5)
    d.put(h & (r < 1.15) & (n > 0.35 + r * 0.45), "ochre2", 1)
    d.put(h & (r < 1.3) & (n > 0.985), "ivory", 1)
    rug(d, 3.55, 6.6, 5.6, 8.3, "umbra_violet", "gold2", 0.15)
    facets(d, at["cargo"], ("umbra_black2", "umbra_black"), "war_gun2")
    for x in (1, 5):
        frame(d, x + 0.04, 11.04, x + 0.96, 11.96, 0.06, "umbra_violet")
    return d


def falcon(m, x, y, z, hood="red2"):
    """She sits upright, hooded, and hears everything."""
    m.ellipsoid((x, y, z + 7), (4.4, 4.0, 7.5), "gunmetal")
    m.ellipsoid((x, y - 2.2, z + 7), (3.2, 2.6, 6), "ivory2")
    for k in range(4):
        front(m, x - 2 + k % 2, x - 1 + k % 2, z + 3 + k * 2.4, z + 4 + k * 2.4, "gunmetal2")
    for s in (-1, 1):
        m.ellipsoid((x + s * 3.8, y + 0.8, z + 6), (1.5, 3, 6.4), "gunmetal2")
        m.box(x + s * 1.6 - 0.6, y - 1.5, z - 1, x + s * 1.6 + 0.6, y + 0.5, z + 1, "gold")
    m.box(x - 1.6, y + 2, z - 6, x + 1.6, y + 4, z + 3, "gunmetal2")
    m.ellipsoid((x, y - 0.4, z + 16.5), (3.2, 3.2, 3.2), hood)
    m.box(x - 0.8, y - 4.6, z + 15, x + 0.8, y - 2.8, z + 17, "gold")
    rod(m, x, y, 0.8, z + 19, z + 23, "gold2")


def perch():
    """A bow perch in a tray of straw, a bowl, one bell."""
    m = model(68, 52, 56)
    rod(m, 0, 0, 23, 0, 3, "bark")
    rod(m, 0, 0, 21, 2, 4, "ochre2")
    rod(m, 0, 0, 2.2, 3, 26, "gunmetal2")
    m.cylinder((-15, 0, 27), 3, 30, "x", "fabric_sage")
    for x in (-16, 14):
        m.cylinder((x, 0, 27), 3.6, 2, "x", "gold2")
    falcon(m, -2, 0, 31)
    line3(m, (3, -2, 29), (12, -3, 18), "red2", r=0.7)
    m.ellipsoid((12, -3, 16), (1.6, 1.6, 1.6), "gold")
    rod(m, 13, -13, 5, 4, 7, "steel2")
    rod(m, 13, -13, 4, 6, 7.4, "liq_water")
    return m


def lures():
    """Gloves, hoods and a lure on a string, everything on its own nail."""
    m = model(92, 26, 52)
    bench(m, -43, -8, 43, 9, 16, "bark", "umbra_black", "umbra_black2")
    m.box(-43, 9, 16, 43, 11, 49, "umbra_black2")
    m.box(-43, 8, 47, 43, 12, 50, "umbra_violet")
    for k, c in enumerate(("bark", "ochre2")):                                 # gloves
        x = -35 + k * 13
        front(m, x - 3, x + 3, 28, 40, c, proud=3)
        for i in range(4):
            front(m, x - 3 + i * 2, x - 3 + i * 2, 23 - abs(i - 1.5), 28, c, proud=2)
        front(m, x - 4, x + 4, 39, 42, "umbra_violet", proud=3)
    for k, c in enumerate(("red2", "teal2", "gold2", "umbra_violet")):         # hoods, a plume each
        x = -9 + k * 9
        m.ellipsoid((x, 6, 34), (3, 3, 3.4), c)
        front(m, x, x, 37, 42, "ivory", proud=2)
    m.ellipsoid((32, 5, 28), (3.4, 2.4, 6), "red2")                             # the lure
    line3(m, (32, 6, 34), (37, 6, 44), "ivory2", r=0.6)
    for k in range(5):
        rod(m, -32 + k * 5, 1, 1.8, 16, 20 + k % 3, ("ivory", "brass")[k % 2])
    m.box(6, -4, 16, 20, 5, 18, "ivory")
    m.box(8, -2, 17.4, 9, 4, 18.4, "bark2")
    return m


# ================================================================ the Goshawk


def goshawk_deck():
    """Tiles the colour of plums in the parlour; round the well, a ring you do
    not step in while the light is on."""
    d, at, _ = deck(SHAPES["goshawk"], "umbra_black2")
    bridge(d, at, "umbra_black2", "umbra_violet", None, "fan")
    h = at["hab"]
    d.put(h, "oru_plum2")
    d.put(h & ((d.u % 16 == 0) | (d.v % 16 == 0)), "umbra_black")
    d.put(h & ((d.u // 16 + d.v // 16) % 4 == 0) & ((d.u % 16 > 5) & (d.u % 16 < 11) & (d.v % 16 > 5) & (d.v % 16 < 11)), "gold2")
    rug(d, 7.6, 7.0, 11.4, 9.2, "st_wine", "gold2", 0.2, "gold2")
    w = at["workdeck"]
    facets(d, w, ("umbra_black2", "war_gun2"), "umbra_black")
    r, a = polar(d, 6.5, 12.55)
    d.put(w & (r < 1.95), "umbra_black")
    d.put(w & (np.abs(r - 1.95) < 0.07), "umbra_violet")
    d.put(w & (r > 1.45) & (r < 1.85) & (np.mod(a, 30) < 9), "ochre2")
    hold(d, at["cargo"], 15, 19, ((3, 17, 2, 2), (8, 17, 2, 2)), "umbra_black", "umbra_black2", "umbra_violet", 31)
    return d


SCENTS = ("ochre", "neon_pink2", "teal", "umbra_violet", "gold", "red2", "leaf2", "ivory", "oru_lilac")


def organ():
    """What a perfumer calls an organ: every scent within arm's reach, in
    tiers, lowest notes at the bottom."""
    m = model(104, 34, 62)
    m.box(-48, -4, 0, 48, 14, 16, "bark2")
    m.box(-49, -8, 14, 49, 14, 17, "umbra_black")
    for t in range(4):
        z, y = 17 + t * 9, 1 + t * 3
        m.box(-46, y, 16, 46, 14, z, "bark")
        m.box(-46, y - 1, z - 2, 46, y, z, "gold2")
        for k in range(15 - t % 2):
            x = -42 + k * 6 + (t % 2) * 3
            c = SCENTS[(k * 2 + t * 5) % len(SCENTS)]
            rod(m, x, y + 1.4, 1.9, z, z + 5 + (k + t) % 2, c)
            rod(m, x, y + 1.4, 0.9, z + 5, z + 8, "gold" if k % 3 else "ivory")
    for x in (-46, 46):
        lantern(m, x, -4, 17, "window", "gold2")
    m.box(-12, -6, 17, 12, 0, 18, "ivory")                                     # blotters, fanned
    for k in range(5):
        line3(m, (0, -4, 18), (-10 + k * 5, -1, 20), "ivory", r=0.6)
    for x in (-34, 24):
        front(m, x, x + 10, 4, 11, "umbra_black2", proud=1)
        front(m, x + 4, x + 6, 7, 8, "gold", proud=2)
    return m


def scent_table():
    """Four chairs and a rule: no scent at the table while anyone eats."""
    m = model(112, 98, 34)
    rod(m, 0, 0, 25, 14, 17, "bark2")
    rod(m, 0, 0, 25.6, 15, 16, "gold2")
    rod(m, 0, 0, 23, 16, 17, "oru_plum")
    rod(m, 0, 0, 5, 0, 14, "gold2")
    rod(m, 0, 0, 13, 0, 2, "gold2")
    for x, y, f, c in ((-41, 0, 1, "st_wine"), (41, 0, 3, "st_wine"), (0, -38, 2, "umbra_violet"), (0, 38, 0, "umbra_violet")):
        chair(m, x, y, c, f, 11)
    rod(m, 0, 2, 3, 17, 22, "teal")
    leaves(m, [((0, 2, 26), (5, 5, 5))], 5, ("oru_lilac", "leaf2", "neon_pink2"))
    for x, y in ((-15, 4), (14, -5)):
        plate(m, x, y, 17, "ochre2")
    mug(m, -5, -15, 17, "ivory")
    mug(m, 7, 15, 17, "gold2")
    return m


def tea():
    """Something hot to drink, and a tap that whistles."""
    m = model(92, 26, 46)
    bench(m, -43, -8, 43, 9, 17, "umbra_black", "umbra_black2", "bark2")
    for z in range(12):
        rod(m, -24, 1, 5 + 2.4 * math.sin(math.pi * z / 11), 17 + z, 18 + z, "copper")
    rod(m, -24, 1, 2, 29, 32, "gold")
    line3(m, (-18, 0, 24), (-11, -2, 28), "copper", r=1.1)
    for k in range(4):
        mug(m, -4 + k * 7, -2 + (k % 2) * 4, 17, ("ivory", "oru_lilac", "gold2", "teal2")[k])
    shelves(m, 24, 42, 1, 9, (20, 31), "bark2", "umbra_black2")
    jars(m, 27, 40, 4, 20, 4, 2)
    jars(m, 27, 40, 4, 31, 7, 2)
    return m


def well():
    """The turret asleep under its doors: barrels folded, a ring to turn on,
    a lift as wide as the hatch in the roof."""
    m = model(108, 100, 46)
    X, Y = K.xy(m)
    r, a = np.hypot(X, Y), np.degrees(np.arctan2(Y, X))
    m.g[r < 45, 0:3] = M["umbra_black2"]
    m.g[(r < 45) & (r > 38), 3] = M["war_gun2"]
    m.g[(r < 44) & (r > 39) & (np.mod(a, 12) < 6), 3:5] = M["steel2"]
    m.g[r < 36, 3:6] = M["gunmetal2"]
    m.g[(np.abs(r - 36) < 1.2), 3:7] = M["umbra_violet"]
    for z in range(16):                                                       # the house, all slopes
        k = 24 - max(z - 7, 0) * 1.5
        q = (np.abs(X + 3) + np.abs(Y) * 0.8 < k * 1.28) & (np.abs(Y) < k)
        m.g[q, 6 + z] = M["war_gun" if z > 8 else "umbra_black"]
    m.box(-12, -3, 21, 4, 3, 24, "umbra_violet")
    m.box(10, -5, 12, 14, 5, 16, "umbra_seam")
    for y in (-10, 10):
        m.cylinder((8, y, 16), 3.4, 24, "x", "gunmetal")
        m.cylinder((26, y, 16), 4.2, 4, "x", "steel2")
        m.cylinder((32, y, 16), 2, 4, "x", "umbra_seam")
    for s in (-1, 1):                                                         # the lift's four legs
        for t in (-1, 1):
            rod(m, s * 29, t * 29, 3, 0, 34, "steel2")
            rod(m, s * 29, t * 29, 3.6, 30, 34, "umbra_violet")
    return m


def alembic():
    """A copper still for flowers. Roses go in; something that opens doors
    comes out."""
    m = model(96, 60, 58)
    m.box(-44, -20, 0, 44, 20, 6, "bark2")
    m.box(-44, -20, 5, 44, 20, 7, "umbra_black")
    rod(m, -22, 0, 15, 7, 12, "gunmetal2")
    rod(m, -22, 0, 12, 9, 11, "fire_orange")
    for z in range(22):
        rod(m, -22, 0, 15 * math.sqrt(max(0.0, 1 - ((z - 9) / 15.0) ** 2)) + 1, 13 + z, 14 + z, "copper")
    for z in range(8):
        rod(m, -22, 0, 5 + 3 * math.sin(math.pi * z / 7), 35 + z, 36 + z, "copper")
    rod(m, -22, 0, 16.4, 21, 23, "gold2")
    line3(m, (-22, 0, 44), (4, 0, 42), "copper", r=2.4)
    line3(m, (4, 0, 42), (18, 0, 30), "copper", r=2)
    rod(m, 22, 0, 11, 7, 32, "bark")
    for z in (11, 27):
        rod(m, 22, 0, 11.6, z, z + 2, "gold2")
    rod(m, 22, 0, 9.4, 31, 32, "liq_water")
    line3(m, (22, -11, 14), (22, -16, 11), "copper", r=1.2)
    rod(m, 22, -16, 3.4, 7, 13, "teal_glow_dim")
    leaves(m, [((-38, -12, 12), (6, 6, 4)), ((40, 12, 12), (5, 6, 5))], 4, ("neon_pink2", "red2", "leaf2"))
    return m


# ================================================================ the Gyrfalcon


def gyrfalcon_deck():
    """The rink takes the whole width of the ship. She freezes it with the
    cold her engines have to hide somewhere."""
    d, at, _ = deck(SHAPES["gyrfalcon"], "umbra_black2")
    n = grain(d, 321)
    bridge(d, at, "umbra_black2", "umbra_violet", None, "fan")
    h = at["hab"]
    d.planks(h, ("bark2", "bark"), "umbra_black", 9, "x", 3)
    ice = d.area(3.4, 7.3, 17.6, 13.7, 2.6)
    d.put(d.area(3.2, 7.1, 17.8, 13.9, 2.8), "umbra_violet")
    d.put(d.area(3.28, 7.18, 17.72, 13.82, 2.7), "ivory2")
    d.put(ice, "rock_ice")
    d.put(ice & (n > 0.82), "helix_white")
    for x, c in ((8.0, "blue2"), (13.0, "blue2"), (10.5, "red2")):
        d.put(ice & (np.abs(d.X - x) < 0.06), c)
    r, _ = polar(d, 10.5, 10.5)
    d.put(ice & (np.abs(r - 1.25) < 0.045), "blue2")
    d.put(ice & (r < 0.1), "red2")
    rnd = np.random.RandomState(7)
    for _ in range(46):                                                       # skated all night: long curves, a few eights
        x, y, q, s = rnd.uniform(4.5, 16.5), rnd.uniform(8, 13), rnd.uniform(0.7, 2.6), rnd.uniform(0, 360)
        k, t = polar(d, x, y)
        d.put(ice & (np.abs(k - q) < 0.017) & (np.mod(t - s, 360) < rnd.uniform(60, 170)), "ivory")
    c = at["crew"]
    d.put(c, "corv_navy")
    d.put(c & (n > 0.994), "ivory")
    rug(d, 7.6, 17.0, 13.4, 20.4, "umbra_violet", "ivory2", 0.2, "ivory2")
    w = at["workdeck"]
    facets(d, w, ("umbra_black2", "war_gun2"), "umbra_black", 2.1)
    q = d.area(7.2, 25.3, 14.0, 29.4, 0.3)
    d.put(q & ~d.area(7.32, 25.42, 13.88, 29.28, 0.25), "umbra_violet")
    d.put(d.area(9.6, 22, 11.4, 25.3) & (np.mod(d.Y * 2 + np.abs(d.X - 10.5), 1) < 0.28), "umbra_violet")
    hold(d, at["cargo"], 31, 39, ((0, 32, 5, 7), (16, 32, 5, 7)), "umbra_black", "umbra_black2", "umbra_violet", 33)
    bay(d, at, 39, 54, "umbra_violet", 34)
    return d


def skate(m, x, y, z, boot):
    m.box(x - 2, y - 5, z + 2, x + 2, y + 4, z + 5, boot)
    m.box(x - 2, y, z + 5, x + 2, y + 4, z + 10, boot)
    m.box(x - 0.6, y - 6, z, x + 0.6, y + 5, z + 2, "steel")


def skates():
    """Skates by size, a counter, a bell. She has every size but yours."""
    m = model(184, 38, 60)
    m.box(-88, 6, 0, 88, 17, 56, "umbra_black2")
    for t in range(4):
        z = 5 + t * 12
        m.box(-86, 1, z - 2, 86, 8, z, "bark")
        for k in range(17):
            if (k * 7 + t * 3) % 11:
                skate(m, -80 + k * 10, 2, z, ("ivory", "red2", "umbra_black", "teal2", "ivory2")[(k + t) % 5])
    m.box(-89, 0, 54, 89, 18, 58, "umbra_violet")
    front(m, -60, 60, 55, 57, "umbra_seam")
    m.box(-50, -15, 0, 50, -6, 17, "bark2")
    m.box(-52, -17, 16, 52, -5, 19, "umbra_black")
    front(m, -50, 50, 3, 4, "umbra_violet")
    rod(m, 30, -11, 2.6, 19, 21, "gold")
    skate(m, -22, -10, 19, "ivory")
    skate(m, -15, -10, 19, "ivory")
    m.box(-4, -14, 19, 12, -7, 20, "ivory")
    return m


def cocoa():
    """A cart, a copper of cocoa that is never allowed to go out, too many
    marshmallows."""
    m = model(84, 48, 72)
    for x in (-26, 22):
        m.cylinder((x, -14, 7), 7, 3, "y", "gold2")
        m.cylinder((x, -14, 7), 5, 3, "y", "bark")
    m.box(-34, -12, 6, 34, 14, 19, "red2")
    m.box(-36, -14, 18, 36, 16, 21, "bark")
    for x in (-33, 32):
        rod(m, x, 10, 1.4, 21, 58, "gold2")
    gx, gy, gz = m._grid()
    for z in range(8):
        q = (np.abs(gx) < 38 - z * 2) & (gy > -14 + z) & (gy < 18 - z * 0.5) & (np.floor(gz) == 56 + z)
        m.fill(q & (np.mod(np.floor(gx + 40) // 8, 2) == 0), "ivory")
        m.fill(q & (np.mod(np.floor(gx + 40) // 8, 2) == 1), "red2")
    rod(m, -14, 2, 9, 21, 32, "copper")
    rod(m, -14, 2, 8, 31, 32.5, "bark2")
    for x, y in ((-17, 0), (-11, 4), (-13, -2)):
        m.ellipsoid((x, y, 33), (1.8, 1.8, 1.4), "ivory")
    for k in range(5):
        mug(m, 4 + (k % 3) * 8, -5 + (k // 3) * 9, 21, ("ivory", "red2", "teal2", "ivory2", "gold2")[k])
    front(m, -20, 20, 10, 14, "ivory", proud=1)
    lantern(m, 28, -8, 21, "window", "gold2")
    return m


def rink_table():
    """Two chairs, two cups, somebody's mittens."""
    m = model(92, 46, 34)
    rod(m, 0, 0, 17, 14, 17, "bark")
    rod(m, 0, 0, 17.6, 15, 16, "umbra_violet")
    rod(m, 0, 0, 3, 0, 14, "gunmetal2")
    rod(m, 0, 0, 10, 0, 2, "gunmetal2")
    chair(m, -33, 0, "umbra_violet", 1, 11)
    chair(m, 33, 0, "umbra_violet", 3, 11)
    mug(m, -7, -4, 17, "red2")
    mug(m, 8, 3, 17, "ivory")
    for x in (-1, 4):
        m.ellipsoid((x, 9, 18), (2.4, 3.4, 1.6), "red2")
    lantern(m, 0, -11, 17, "window", "gold2")
    return m


def fir():
    """A small tree with lamps in it, all year."""
    m = model(48, 44, 78)
    rod(m, 0, 0, 10, 0, 11, "umbra_violet")
    rod(m, 0, 0, 11, 9, 12, "gold2")
    rod(m, 0, 0, 2, 11, 24, "bark")
    n = np.random.RandomState(11)
    for t in range(5):
        r, z = 19 - t * 3.4, 18 + t * 11
        for k in range(13):
            rod(m, 0, 0, r * (1 - k / 13.0) + 1, z + k, z + k + 1, "pine1" if (k + t) % 3 else "pine2")
        for k in range(7 - t):
            a = n.uniform(0, 6.28)
            m.ellipsoid((r * 0.86 * math.cos(a), r * 0.86 * math.sin(a), z + 2), (1.7, 1.7, 1.7), ("window", "red", "gold", "helix_glow")[k % 4])
    m.ellipsoid((0, 0, 75), (2.4, 2.4, 2.4), "fire_yellow")
    return m


def lamps():
    """A pole and a string of lamps along the boards of the rink."""
    m = model(188, 14, 52)
    for x in (-88, 0, 88):
        rod(m, x, 0, 4, 0, 3, "gunmetal2")
        rod(m, x, 0, 1.6, 3, 48, "bark2")
        rod(m, x, 0, 2.4, 46, 49, "gold2")
    for s in (-1, 0):
        for k in range(1, 12):
            t = k / 12.0
            z = 46 - 30 * t * (1 - t)
            x = s * 88 + 88 * t
            m.box(x - 4, -0.6, z, x + 4, 0.6, z + 1.2, "umbra_black")
            if k % 2:
                m.ellipsoid((x, 0, z - 2), (1.9, 1.9, 2.2), ("window", "helix_glow", "neon_pink")[k // 2 % 3])
    return m


def grindshop():
    """Blades sharpened while you wait. Also the ship's."""
    m = model(228, 34, 58)
    bench(m, -112, -10, 112, 12, 17, "bark", "umbra_black", "umbra_black2")
    m.box(-112, 13, 20, 112, 15, 55, "umbra_black2")
    m.box(-112, 12, 53, 112, 16, 56, "umbra_violet")
    toolwall(m, -108, -30, 12, 24, 52, "bark2", 23, ("umbra_violet", "gold2", "ivory2"))
    for k in range(9):                                                        # blades on their hooks, small to large
        x, w = -18 + k * 10, 3 + k * 0.3
        front(m, x - 1, x + 1, 50 - 8 - k * 2.2, 50, "steel", proud=1)
        front(m, x - w / 2, x + w / 2, 48, 50, "gold2", proud=2)
    m.box(78, 4, 24, 108, 12, 48, "bark2")
    jars(m, 80, 106, 3, 30, 5, 2.4)
    for x in (-84, -56):                                                      # two wheels, wet and dry
        m.box(x - 8, -5, 17, x + 8, 6, 20, "gunmetal")
        m.cylinder((x - 2, 0, 27), 8, 4, "x", "ter_conc2")
        m.cylinder((x - 5, 0, 27), 2, 10, "x", "steel")
    skate(m, -36, -2, 17, "red2")
    vice(m, 2, -3, 17, "umbra_violet")
    skate(m, 2, -3, 23, "ivory")
    for k in range(4):
        m.box(30 + k * 11, -5, 17, 38 + k * 11, 4, 19 + k % 2, ("ivory", "teal2", "ochre2", "ivory2")[k])
    return m


def resurfacer():
    """It goes round once an hour and everyone stops to watch."""
    m = model(150, 92, 66)
    for x in (-42, 34):
        for y in (-38, 28):
            m.cylinder((x, y, 13), 13, 10, "y", "umbra_black")
            m.cylinder((x, y - 1 if y < 0 else y + 1, 13), 6, 10, "y", "steel2")
    m.box(-66, -28, 8, 62, 28, 22, "umbra_black2")
    for z in range(22):                                                       # the snow tank, tipped forward
        k = max(0, z - 12) * 1.3
        m.box(-12 + k * 0.3, -29, 22 + z, 62 - k, 29, 23 + z, "ivory" if z < 18 else "umbra_violet")
    m.box(-8, -24, 40, 46, 24, 45, "helix_white")
    m.box(-66, -30, 20, -10, 30, 24, "umbra_violet")
    m.box(-34, -12, 24, -18, 12, 31, "st_wine")                                # the best seat aboard
    m.box(-22, -12, 28, -17, 12, 44, "st_wine")
    line3(m, (-52, 0, 24), (-44, 0, 40), "steel", r=1.4)
    gx, gy, gz = m._grid()
    m.fill((np.abs(np.hypot(gx + 43, gy) - 8) < 1.2) & (np.abs(gz - 41) < 1.2), "umbra_black")
    m.box(-72, -32, 0, -62, 32, 9, "gunmetal2")
    m.box(-74, -34, 0, -70, 34, 4, "ochre2")
    for y in (-22, 18):
        m.box(60, y, 26, 64, y + 5, 31, "window")
    front(m, 0, 40, 28, 34, "umbra_violet")
    front(m, 4, 36, 30, 32, "gold2")
    rod(m, -58, 22, 1.2, 24, 50, "steel2")
    m.ellipsoid((-58, 22, 52), (3, 3, 3), "neon_amber")
    return m


# ================================================================ the Buckler


def buckler_deck():
    """Paint on the boards in every colour a house can have on its arms."""
    d, at, _ = deck(SHAPES["buckler"], "floor3")
    bridge(d, at, "floor3", "dark", "war_red2")
    h = at["hab"]
    d.planks(h, ("wood_warm2", "bark", "wood_warm2"), "bark2", 8, "y", 9)
    q = d.area(0.7, 6.6, 3.2, 8.7, 0.1)
    d.put(q, "fabric_oat", 1)
    rnd = np.random.RandomState(4)
    for k in range(60):
        x, y, r = rnd.uniform(0.8, 3.5), rnd.uniform(6.6, 8.8), rnd.uniform(0.02, 0.09)
        d.put(h & (np.hypot(d.X - x, d.Y - y) < r), ("red2", "blue2", "gold", "leaf1", "ivory", "umbra_violet")[k % 6])
    c = at["cargo"]
    d.plates(c, (2.2, 4.8), (10.4,), "dark", "hdeck2")
    x, y = np.abs(d.X - 3.5), d.Y - 10.6                                      # a small shield, quartered
    q = c & (x < 0.62) & (y > -0.7) & (y < 0.8 - x * x * 2.2)
    d.put(q, "ivory2")
    d.put(q & ((d.X > 3.5) ^ (y > 0)), "war_red2")
    for x in (1, 5):
        frame(d, x + 0.04, 11.04, x + 0.96, 11.96, 0.06, "ochre")
    return d


def scutcheon(m, x, z, w, a, b, sign):
    """A shield on the wall: field, second colour, and what is on it."""
    gx, gy, gz = m._grid()
    u, v = (gx - x) / w, (gz - z) / w
    q = (np.abs(u) < 1) & (v < 1.05) & (v > -1.3 + np.abs(u) ** 2.2 * 1.15)
    f = (gy > 5) & (gy < 9)
    m.fill(q & f, a)
    two = dict(bend=np.abs(u + v) < 0.42, pale=np.abs(u) < 0.33, fess=np.abs(v) < 0.34, chevron=np.abs(v + 0.1 + np.abs(u) * 0.8) < 0.26,
               quarter=(u > 0) ^ (v > 0), cross=(np.abs(u) < 0.2) | (np.abs(v) < 0.2), disc=np.hypot(u, v) < 0.5, plain=u > 9)[sign]
    m.fill(q & f & two, b)
    m.fill(((np.abs(u) < 1.12) & (v < 1.17) & (v > -1.46 + np.abs(u) ** 2.2 * 1.15)) & ~q & (gy > 6) & (gy < 9), "gold2")


def shields():
    """Ten houses, two of them real."""
    m = model(92, 22, 60)
    m.box(-44, 8, 0, 44, 10, 57, "bark")
    m.box(-45, 6, 0, 45, 11, 4, "bark2")
    m.box(-45, 7, 55, 45, 11, 58, "bark2")
    rows = (("red2", "ivory", "bend"), ("blue2", "gold", "chevron"), ("ivory", "red2", "cross"), ("umbra_black", "gold", "disc"), ("atlas_green2", "ivory", "pale"),
            ("gold", "red2", "fess"), ("ivory2", "blue2", "quarter"), ("umbra_violet", "ivory", "chevron"), ("red2", "gold", "disc"), ("teal2", "ivory", "bend"))
    for k, (a, b, s) in enumerate(rows):
        scutcheon(m, -34 + (k % 5) * 17, 42 - (k // 5) * 24, 6.2, a, b, s)
    return m


STIRRED = ((25.6, 11), (31.2, 17))


def easel():
    """The next one, half painted, the arm that helps, and the stool she paints it from."""
    m = model(80, 56, 62)
    for x in (-24, 6):
        line3(m, (x, 6, 0), (-9, 10, 52), "wood_warm", r=1.6)
    line3(m, (-9, 22, 0), (-9, 11, 50), "wood_warm", r=1.6)
    m.box(-26, 1, 17, 8, 8, 20, "wood_warm2")
    gx, gy, gz = m._grid()
    u, v = (gx + 9) / 14.0, (gz - 37) / 14.0
    q = (np.abs(u) < 1) & (v < 1.05) & (v > -1.25 + np.abs(u) ** 2.2 * 1.1) & (gy > 1) & (gy < 6)
    m.fill(q, "ivory")
    m.fill(q & (v > 0.35), "war_red2")
    m.fill(q & (np.abs(v + 0.15 + np.abs(u) * 0.8) < 0.2) & (u < 0.35), "gold")
    rod(m, 26, -8, 6, 0, 2, "steel2")
    rod(m, 26, -8, 1.6, 2, 12, "steel2")
    rod(m, 26, -8, 7, 12, 14, "red2")
    m.box(17, 8, 0, 34, 20, 13, "bark")
    for k, c in enumerate(("red", "blue", "gold", "leaf2", "ivory", "umbra_violet")):
        rod(m, 20 + (k % 3) * 5.6, 11 + (k // 3) * 6, 2.3, 13, 17, "steel")
        rod(m, 20 + (k % 3) * 5.6, 11 + (k // 3) * 6, 1.6, 16, 17.6, c)
    for x, y in STIRRED:                                                      # paint that must not settle
        line3(m, (x, y, 17), (x + 1.4, y, 25), "wood_warm", r=0.6)
    # the arm she built for the long lines, clamped to the ledge
    m.box(5, -2, 15, 11, 2, 21, "gunmetal2")
    line3(m, (8, -1, 21), (14, -1, 40), "steel", r=1.2)
    m.cylinder((14, -1, 40), 2.4, 3, "y", "gold2")
    line3(m, (13, -2, 40), (-3, -2, 34), "steel2", r=1)
    line3(m, (-3, -2, 34), (-5, 0, 32), "bark2", r=0.8)
    m.box(-6, -1, 30, -4, 1, 32, "gold")
    return m


# ================================================================ the Mace


def mace_deck():
    """Bricks by the fire, cobbles in the yard, horseshoe prints from a horse
    nobody will own up to."""
    d, at, _ = deck(SHAPES["mace"], "floor3")
    n = grain(d, 341)
    bridge(d, at, "floor3", "dark", "war_red2")
    h = at["hab"]
    d.planks(h, ("wood_warm2", "bark", "wood_warm2"), "bark2", 9, "x", 11)
    q = d.area(9.2, 5, 17, 9.95) & h
    row = np.floor(d.Y * 5)
    x = d.X * 2.4 + (row % 2) * 0.5
    d.put(q, "rusty")
    d.put(q & (np.mod(np.floor(x) * 7 + row * 3, 5) < 2), "rust2")
    d.put(q & ((np.mod(d.Y * 5, 1) < 0.17) | (np.mod(x, 1) < 0.08)), "bark2")
    d.put(q & (n > 0.988), "ember")
    d.put(d.area(9.1, 5, 9.2, 10), "steel2", 1)
    rug(d, 1.6, 6.5, 7.4, 9.4, "war_red2", "gold2", 0.15)
    c = at["crew"]
    d.planks(c, ("bark", "wood_warm2"), "bark2", 8, "y", 13)
    rug(d, 6.6, 10.8, 10.4, 13.2, "olive2", "ivory2", 0.12)
    w = at["workdeck"]
    row = np.floor(d.Y * 3.2)
    u = np.mod(d.X * 3 + (row % 2) * 0.5, 1) - 0.5
    v = np.mod(d.Y * 3.2, 1) - 0.5
    d.put(w, "hdeck")
    d.put(w & (np.abs(u) ** 3 + np.abs(v) ** 3 < 0.09), "ter_conc")
    d.put(w & (np.abs(u) ** 3 + np.abs(v) ** 3 < 0.09) & (np.mod(np.floor(d.X * 3 + (row % 2) * 0.5) * 5 + row * 3, 7) < 2), "ter_conc2")
    for k in range(5):
        r, a = polar(d, 8.1 + (k % 2) * 0.8, 14.7 + k * 0.62)
        d.put(w & (r < 0.2) & (r > 0.12) & (np.abs(a - 90) > 40), "steel2", 1)
    hold(d, at["cargo"], 18, 21, ((4, 19, 3, 2), (10, 19, 3, 2)))
    return d


def forge():
    """The hood is off a freighter's engine and the draught comes from hers."""
    m = model(150, 50, 82)
    m.box(-52, -16, 0, 34, 20, 18, "rusty")
    X, Y = K.xy(m)
    for z in range(0, 18, 4):
        front(m, -52, 34, z + 3, z + 4, "bark2")
        for k in range(11):
            x = -50 + k * 8 + (z // 4 % 2) * 4
            front(m, x, x, z, z + 3, "bark2")
    m.box(-54, -18, 17, 36, 22, 20, "gunmetal2")
    n = np.random.RandomState(5).rand(m.sx, m.sy)
    q = (np.abs(X + 14) < 24) & (np.abs(Y) < 11)
    m.g[q, 18:21] = M["umbra_black"]
    m.g[q & (n > 0.3), 20:22] = M["ember"]
    m.g[q & (n > 0.62), 20:24] = M["fire_orange"]
    m.g[q & (n > 0.86), 21:27] = M["fire_yellow"]
    for z in range(24):                                                       # the hood
        k = z * 1.1
        m.box(-46 + k, 4 + z * 0.2, 46 + z, 20 - k, 22, 47 + z, "war_gun" if z % 8 else "war_red2")
    m.box(-22, 8, 69, -4, 22, 81, "gunmetal2")
    for x in (-50, 30):
        m.box(x, 14, 20, x + 4, 22, 48, "gunmetal2")
    line3(m, (-30, -6, 23), (-58, -14, 21), "steel2", r=1.3)                     # one iron in
    line3(m, (-24, -4, 23), (-31, -6, 23), "fire_white", r=1.4)
    rod(m, 56, 2, 13, 0, 17, "bark")                                          # the trough
    for z in (4, 13):
        rod(m, 56, 2, 13.6, z, z + 2, "steel2")
    rod(m, 56, 2, 11.4, 16, 17.4, "liq_water")
    for k in range(3):
        line3(m, (40 + k * 4, 16, 20), (40 + k * 4, 18, 44 - k * 3), "steel", r=0.9)
    return m


def smith_table():
    """A door with legs on. The bread board is an ingot."""
    m = model(148, 98, 34)
    table(m, -46, -18, 46, 18, 17, "wood_warm2", "gunmetal2", "steel2", 1)
    X, Y = K.xy(m)
    for x in (-30, 28):
        m.g[(np.abs(X - x) < 3) & (np.abs(Y) < 17), 16] = M["gunmetal"]
    for x, y, f in ((-24, -32, 2), (20, -32, 2), (-24, 32, 0), (20, 32, 0), (-60, 0, 1), (60, 0, 3)):
        chair(m, x, y, "war_red2", f, 11)
    for x, y in ((-26, -9), (18, -9), (-26, 9), (20, 9)):
        plate(m, x, y, 17, "ochre2", "steel")
    m.box(-9, -4, 17, 6, 4, 20, "steel2")
    m.ellipsoid((-2, 0, 22), (6, 3.4, 3), "ochre")
    for x, y in ((-14, -11), (32, 6), (-36, 3), (8, 11)):
        mug(m, x, y, 17, "copper")
    lantern(m, 34, -2, 17, "window", "gunmetal2")
    return m


def shoe(m, x, z, r, mat, y=2):
    gx, gy, gz = m._grid()
    q = np.hypot((gx - x) * 1.15, gz - z)
    m.fill((q < r) & (q > r * 0.58) & (gz < z + r * 0.62) & (gy > y) & (gy < y + 3), mat)


def shoes():
    """One for every ship she ever rammed and came home from."""
    m = model(118, 16, 56)
    m.box(-56, 4, 6, 56, 7, 53, "bark")
    m.box(-57, 3, 51, 57, 8, 54, "bark2")
    for k in range(14):
        shoe(m, -48 + (k % 7) * 16, 38 - (k // 7) * 19, 6.6, ("steel", "rust2", "gunmetal", "steel2", "gold2")[(k * 3) % 5], 2)
    return m


def hammer():
    """A power hammer. The whole crew sleeps on the other side of the wall."""
    m = model(92, 64, 84)
    m.box(-32, -22, 0, 34, 24, 6, "gunmetal2")
    m.box(2, -12, 6, 32, 20, 60, "war_red2")
    m.box(-26, -10, 50, 34, 18, 66, "war_red2")
    m.box(-27, -11, 63, 35, 19, 67, "war_gun")
    rod(m, -14, 2, 9, 60, 80, "gunmetal")
    rod(m, -14, 2, 9.8, 74, 77, "gold2")
    rod(m, -14, 2, 5, 34, 52, "steel")
    m.box(-22, -7, 27, -6, 11, 36, "gunmetal")
    m.box(-24, -9, 6, -4, 13, 18, "gunmetal")
    m.box(-22, -7, 18, -6, 11, 21, "steel2")
    m.box(-34, -2, 21, -10, 4, 24, "fire_orange")
    m.box(-22, -2, 21, -8, 4, 24.4, "fire_yellow")
    front(m, 8, 26, 34, 46, "ivory2", proud=1)
    front(m, 12, 22, 38, 40, "war_red", proud=2)
    m.box(4, -22, 6, 20, -13, 9, "ochre")
    hz = m._grid()
    m.fill((np.abs(hz[1] + 11.5) < 1) & (hz[0] > 2) & (hz[0] < 32) & (hz[2] > 8) & (hz[2] < 16) & (np.mod(hz[0] + hz[2], 8) < 4), "ochre")
    return m


def smith_shop():
    """Maces, mostly. A few gates, to keep a hand in."""
    m = model(182, 34, 60)
    bench(m, -88, -10, 88, 12, 17, "wood_warm2", "gunmetal2", "war_red2")
    m.box(-88, 13, 20, 88, 15, 57, "bark")
    gx, gy, gz = m._grid()
    for k in range(6):                                                        # her namesakes, by weight
        x, r = -78 + k * 15, 3.6 + k * 0.45
        front(m, x - 1, x, 24, 44, ("bark2", "gunmetal2")[k % 2], proud=2)
        m.ellipsoid((x - 0.5, 10, 46), (r, r, r), "steel2")
        for a in range(6):
            t = a * math.pi / 3
            m.ellipsoid((x - 0.5 + math.cos(t) * (r + 1), 9, 46 + math.sin(t) * (r + 1)), (1.2, 1.2, 1.2), "steel")
    toolwall(m, 16, 86, 12, 24, 54, "bark2", 29, ("war_red2", "ochre", "ivory2"))
    vice(m, -60, -3, 17, "war_red2")
    line3(m, (-40, -2, 18), (-12, 0, 18), "steel", r=1.2)
    m.ellipsoid((-10, 0, 20), (4, 4, 4), "fire_orange")
    for k in range(5):
        shoe(m, 6 + k * 13, 21, 4, "steel", -4)
    m.box(70, -5, 17, 84, 5, 25, "bark2")
    return m


# ================================================================ the Claymore


def claymore_deck():
    """A woven rug the length of the hall, peat ash by the fire, and gutters
    in the still room so that nothing is wasted."""
    d, at, _ = deck(SHAPES["claymore"], "floor3")
    n = grain(d, 351)
    bridge(d, at, "floor3", "dark", "war_red2")
    h = at["hab"]
    d.planks(h, ("wood_warm2", "bark", "wood_warm2", "bark"), "bark2", 11, "x", 15)
    q = d.area(4.6, 7.8, 16.4, 14.6, 0.1)                                      # the sett: green, navy, a red line, a gold one
    d.put(q, "atlas_green2", 1)
    a, b = np.mod(d.X, 1.7), np.mod(d.Y, 1.7)
    weave = (d.u + d.v) % 2 == 0
    for m0, w0, c in ((0.0, 0.62, "corv_navy"), (0.95, 0.12, "red2"), (1.3, 0.07, "gold2")):
        d.put(q & (a > m0) & (a < m0 + w0) & weave, c)
        d.put(q & (b > m0) & (b < m0 + w0) & ~weave, c)
        d.put(q & (a > m0) & (a < m0 + w0) & (b > m0) & (b < m0 + w0), c)
    d.put((d.area(4.45, 7.8, 4.6, 14.6) | d.area(16.4, 7.8, 16.55, 14.6)) & (d.v % 4 < 2), "gold2")
    q = d.area(11.4, 5, 18.4, 7.1)
    d.put(q, "ter_conc")
    d.plates(q, (12.6, 13.9, 15.2, 16.6, 17.6), (6.1,), "hdeck")
    d.put(q & (n > 0.93), "soot")
    c = at["crew"]
    d.planks(c, ("bark", "wood_warm2"), "bark2", 9, "y", 17)
    rug(d, 7.6, 18.0, 13.4, 21.4, "corv_navy", "gold2", 0.15, "gold2")
    w = at["workdeck"]
    d.put(w, "ter_conc2")
    d.plates(w, tuple(range(2, 21, 3)), (24.9, 26.9, 28.9, 30.9), "ter_conc")
    d.grate(d.area(5.6, 30.6, 15.4, 31.1), "copper", "dark", 4)
    for x in (6.8, 12.2):
        r, _ = polar(d, x, 28.2)
        d.put(w & (np.abs(r - 1.75) < 0.05), "copper")
    d.put(w & (n > 0.985), "ochre2")
    hold(d, at["cargo"], 32, 46, ((0, 33, 5, 8), (16, 33, 5, 8)), worn=37)
    k = d.X - 10.5                                                            # the ship's own blade, let into the floor
    s = d.Y - 34.4
    q = at["cargo"] & (((np.abs(k) < 0.34) & (s > 1.9) & (s < 8.6)) | ((np.abs(k) < (9.6 - s) * 0.34) & (s >= 8.6) & (s < 9.6)))
    d.put(q, "steel2")
    d.put(q & (np.abs(k) < 0.06), "war_red2")
    d.put(at["cargo"] & (np.abs(k) < 1.5) & (np.abs(s - 1.8 + np.abs(k) * 0.35) < 0.15), "gold2")
    d.put(at["cargo"] & (np.abs(k) < 0.13) & (s > 0) & (s < 1.7), "bark2")
    d.put(at["cargo"] & (np.hypot(k, s) < 0.26), "gold2")
    return d


def great_hearth():
    """Peat, a black pot, and two swords that settled an argument once each."""
    m = model(188, 44, 84)
    stone = np.random.RandomState(6)
    m.box(-88, -6, 0, 88, 20, 60, "ter_conc")
    for z in range(0, 60, 7):
        for x in range(-88, 88, 13):
            front(m, x + (z // 7 % 2) * 6, x + (z // 7 % 2) * 6 + 11, z + 1, z + 6, ("ter_conc2", "rock3", "ter_conc", "rock2")[stone.randint(4)])
    m.box(-92, -11, 58, 92, 20, 64, "bark2")
    m.box(-40, -8, 4, 40, 15, 44, "empty")
    m.box(-40, 13, 4, 40, 16, 44, "soot")
    m.box(-44, -12, 0, 44, 14, 4, "rock2")
    for k in range(7):
        m.box(-26 + k * 8, -3 + k % 2 * 4, 4, -19 + k * 8, 5 + k % 2 * 4, 9, "bark2")
    for k in range(16):
        x, y, z = stone.uniform(-24, 24), stone.uniform(-2, 8), stone.uniform(6, 13)
        m.ellipsoid((x, y, z), (3, 3, 4.5), ("ember", "fire_orange", "fire_yellow")[k % 3])
    rod(m, 0, 2, 1, 30, 44, "gunmetal2")
    m.ellipsoid((0, 2, 25), (10, 8, 8), "umbra_black")
    rod(m, 0, 2, 7, 30, 32, "gunmetal2")
    m.box(-52, 6, 64, 52, 20, 83, "bark")
    for s in (-1, 1):                                                         # crossed, and a targe over them
        line3(m, (-s * 38, 4, 66), (s * 30, 4, 81), "steel", r=1.5)
        line3(m, (s * 22, 3, 76), (s * 26, 3, 82), "gold", r=1.3)
    m.cylinder((0, 2, 75), 9, 3, "y", "bark2")
    m.cylinder((0, 0, 75), 3, 3, "y", "gold2")
    for x in (-72, 72):
        lantern(m, x, 0, 64, "window", "gunmetal2")
        rod(m, x * 0.86, 2, 3, 64, 71, "copper")
    return m


def longtable():
    """Two crews, one table, and a cask at the end of it that is on nobody's
    list."""
    m = model(232, 104, 46)
    table(m, -92, -19, 84, 19, 18, "bark", "bark2", "gold2", 1)
    X, Y = K.xy(m)
    m.g[(np.abs(X + 4) < 86) & (np.abs(Y) < 6), 17] = M["corv_navy"]
    m.g[(np.abs(X + 4) < 86) & (np.abs(np.abs(Y) - 5) < 0.7), 17] = M["gold2"]
    for k in range(5):
        for y, f in ((-34, 2), (34, 0)):
            chair(m, -76 + k * 36, y, "war_red2" if k % 2 else "atlas_green2", f, 11)
            s = 1 if y > 0 else -1
            plate(m, -76 + k * 36, s * 12, 18, ("ochre", "ochre2", "red2")[k % 3])
            mug(m, -66 + k * 36, s * 13, 18, "copper")
    for x in (-48, 32):
        for t in (-5, 0, 5):
            rod(m, x + t, 0, 1.2, 18, 25 + (t == 0) * 3, "ivory")
            rod(m, x + t, 0, 0.8, 25 + (t == 0) * 3, 27 + (t == 0) * 3, "fire_yellow")
    m.ellipsoid((-8, 0, 21), (10, 5, 4), "ochre2")                             # the pie
    m.box(92, -12, 0, 112, 12, 12, "bark2")                                    # and the cask on its cradle
    for k in range(22):
        m.cylinder((91 + k, 0, 24), 11 + 2 * math.sin(math.pi * k / 21), 1, "x", "steel2" if k in (4, 17) else "wood_warm")
    m.cylinder((89, 0, 18), 1.4, 3, "x", "gold")
    return m


def casks(n=3):
    """Laid down, chalked and left alone. The angels have had their share of
    the top row."""
    w = 26
    m = model(n * w + 8, 40, 62)
    for t in range(2):
        for k in range(n - t):
            x = (k - (n - 1 - t) / 2.0) * w
            z = 13 + t * 23
            for j in range(30):
                m.cylinder((x, -16 + j, z), 10 + 2.2 * math.sin(math.pi * j / 29), 1, "y", "steel2" if j in (3, 4, 25, 26) else ("wood_warm2" if (j // 7) % 2 else "wood_warm"))
            m.cylinder((x, -16.6, z), 8.6, 1.4, "y", "bark")
            front(m, x - 4, x + 4, z - 1, z + 1, "ivory2")
            front(m, x - 2, x + 2, z + 3, z + 4, "ivory2")
            front(m, x - 1, x + 1, z - 6, z - 4, "brass", proud=2)
    for x in (-(n * w) // 2, (n * w) // 2 - 3):
        m.box(x, -14, 0, x + 3, 14, 6, "bark2")
    return m


def still(s, r, high):
    """A swan neck. s: which way it leans, 1 to starboard."""
    m = model(136, 80, 78)
    x = -s * (64 - r)
    rod(m, x, 0, r + 3, 0, 10, "rusty")
    for z in (3, 7):
        rod(m, x, 0, r + 3.4, z, z + 1, "bark2")
    m.box(x - 9, -r - 5, 1, x + 9, -r + 2, 9, "gunmetal2")
    front(m, x - 6, x + 6, 3, 7, "fire_orange")
    for z in range(high):
        t = (z - high * 0.42) / (high * 0.62)
        rod(m, x, 0, r * math.sqrt(max(0.0, 1 - t * t * 0.86)), 10 + z, 11 + z, "copper")
    rod(m, x, 0, r + 0.8, 10 + int(high * 0.4), 12 + int(high * 0.4), "gold2")
    top = 10 + high
    for z in range(34):
        rod(m, x, 0, 10 - z * 0.17, top - 4 + z, top - 3 + z, "copper" if z % 11 else "gold2")
    line3(m, (x, 0, top + 28), (x + s * 46, 2, top + 20), "copper", r=3.4)
    line3(m, (x + s * 46, 2, top + 20), (x + s * 62, 4, 12), "copper", r=2.6)
    rod(m, x + s * 64, 4, 7, 0, 14, "bark")
    rod(m, x + s * 64, 4, 7.6, 10, 12, "gold2")
    rod(m, x - 4, -r + 6, 5, 28, 32, "gold2")
    return m


def safe():
    """The spirit safe: brass, glass, two locks, and two people who hold a key
    each and are not speaking."""
    m = model(92, 32, 42)
    m.box(-44, -10, 0, 44, 14, 14, "bark2")
    m.box(-38, -8, 14, 38, 12, 17, "gold2")
    m.box(-36, -6, 17, 36, 10, 34, "aqua")
    for x in (-37, -13, 11, 35):
        m.box(x, -7, 16, x + 2.4, 11, 35, "gold2")
    m.box(-39, -9, 34, 39, 13, 38, "gold2")
    for x in (-24, 0, 24):
        rod(m, x, 0, 5, 17, 25, "ochre")
    for x in (-6, 4):
        front(m, x, x + 3, 28, 32, "steel", proud=2)
    return m


def mashtun():
    """Barley, hot water and somebody's undivided attention."""
    m = model(100, 92, 58)
    rod(m, 0, 0, 40, 0, 26, "wood_warm2")
    X, Y = K.xy(m)
    a = np.degrees(np.arctan2(Y, X))
    r = np.hypot(X, Y)
    m.g[(r < 40) & (r > 38) & (np.mod(a, 9) < 1), 0:26] = M["bark2"]
    for z in (4, 20):
        rod(m, 0, 0, 41, z, z + 2, "copper")
    rod(m, 0, 0, 36, 23, 26.5, "empty")
    rod(m, 0, 0, 36, 22, 24, "ochre2")
    n = np.random.RandomState(9).rand(m.sx, m.sy)
    m.g[(r < 36) & (n > 0.75), 24] = M["ivory2"]
    m.box(-40, -3, 26, 40, 3, 30, "gunmetal2")
    rod(m, 0, 0, 4, 24, 50, "copper")
    rod(m, 0, 0, 7, 44, 52, "war_red2")
    line3(m, (0, 0, 46), (0, 44, 46), "copper", r=2)
    line3(m, (-34, -10, 25), (-42, -26, 50), "wood_warm", r=1.4)               # the paddle
    return m


def cooperage():
    """Staves, hoops and a man called Hoops, no relation."""
    m = model(228, 34, 60)
    bench(m, -112, -10, 112, 12, 17, "wood_warm2", "bark2", "war_red2")
    m.box(-112, 13, 20, 112, 15, 57, "bark")
    toolwall(m, -108, -36, 12, 24, 54, "bark2", 31, ("war_red2", "ochre", "ivory2"))
    gx, gy, gz = m._grid()
    for k in range(5):
        x, r = -18 + k * 18, 5 + k * 0.9
        q = np.hypot(gx - x, gz - 42)
        m.fill((np.abs(q - r) < 1.1) & (gy > 9) & (gy < 13), ("steel", "copper")[k % 2])
    for k in range(9):
        m.box(78 + k * 3.6, 6, 18, 80.6 + k * 3.6, 12, 50 - k % 3 * 2, ("wood_warm", "wood_warm2")[k % 2])
    barrel(m, -84, 0, 8, 19, z=17)
    for k in range(6):
        t = math.radians(k * 60)
        line3(m, (-46 + 7 * math.cos(t), 7 * math.sin(t), 17), (-46 + 10 * math.cos(t), 10 * math.sin(t) * 0.8, 34), "wood_warm", r=1.4)
    rod(m, -46, 0, 8.4, 20, 22, "steel2")
    vice(m, -8, -3, 17, "war_red2")
    for k in range(5):                                                        # a row to taste, purely for the label
        rod(m, 20 + k * 10, -2, 2.6, 17, 24, ("ochre", "ochre2", "copper", "gold2", "ochre")[k])
        rod(m, 20 + k * 10, -2, 1.1, 24, 27, "bark2")
    m.box(68, -6, 17, 78, 2, 18, "ivory")
    return m


def cots(maker, *rows):
    """cot_a, cot_b...: (frame, sheet, cover, stripe, what lies on it, how far it is folded)."""
    return {"cot_" + "abc"[k]: (lambda r=r: cot(maker, *r)) for k, r in enumerate(rows)}


def feather(m):
    line3(m, (-6, -8, 15), (4, 2, 17), "ivory", r=1)
    line3(m, (-2, -4, 16), (4, 2, 17), "gunmetal", r=1.2)


PIECES = {
    "merlin": {"perch": perch, "lures": lures, "cot": lambda: cot(UMB, "bark2", "ivory2", "umbra_violet", "gold2", feather, 6)},
    "goshawk": {"organ": organ, "table": scent_table, "tea": tea, "well": well, "still": alembic,
                **cots(UMB, ("umbra_black2", "ivory2", "st_wine", "gold2", None, 6), ("umbra_black2", "ivory2", "umbra_violet", "ivory2", book, 5))},
    "gyrfalcon": {"skates": skates, "cocoa": cocoa, "table": rink_table, "fir": fir, "lamps": lamps, "shop": grindshop, "resurfacer": resurfacer,
                  **cots(UMB, ("umbra_black2", "ivory", "umbra_violet", "ivory2", None, 6), ("umbra_black2", "ivory", "blue2", "ivory", book, 5),
                         ("umbra_black2", "ivory", "red2", "ivory", bear, 8))},
    "buckler": {"shields": shields, "easel": easel, "cot": lambda: cot(WAR, "bark", "ivory2", "war_red2", "gold2", None, 6)},
    "mace": {"forge": forge, "table": smith_table, "shoes": shoes, "hammer": hammer, "shop": smith_shop,
             **cots(WAR, ("bark", "ivory2", "war_red2", "ivory2", None, 6), ("bark", "ivory2", "olive2", "ochre", bear, 5))},
    "claymore": {"hearth": great_hearth, "longtable": longtable, "casks": casks, "casks_b": lambda: casks(2), "still_a": lambda: still(1, 32, 30), "still_b": lambda: still(-1, 27, 26), "safe": safe, "tun": mashtun, "shop": cooperage,
                 **cots(WAR, ("bark", "ivory2", "atlas_green2", "gold2", None, 6), ("bark", "ivory2", "corv_navy", "red2", book, 5), ("bark", "ivory2", "war_red2", "gold2", bear, 8))},
}
DECKS = {"merlin": merlin_deck, "goshawk": goshawk_deck, "gyrfalcon": gyrfalcon_deck, "buckler": buckler_deck, "mace": mace_deck, "claymore": claymore_deck}
