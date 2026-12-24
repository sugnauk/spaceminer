"""Galaxy at Large: the hand-drawn decks of six large bombers and siege ships
(vx_sk_<ship>_*). Same rules as ship_decks_large.py; plans in
godot/src/stations/ship_decks_bombers.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| warhammer | a chapel, its organ made of bomb casings | organ, refectory, votives; shop, voicing, bellows, bell |
| bombard | firework makers | supper, dragon, rockets; shop, stars, wheel, mortars |
| poleaxe | a log cabin | hearth, logtable, woodpile; axes, sawmill, canoe |
| culverin | a mini golf course | windmill, pond, clubhouse, volcano, loop; clubs, borer |
| nocturne | a fortune teller | ball, zodiac, samovar, cabinet; orrery, shop |
| cormorant | a stage magician | stage, conjuring, trunks; sawbox, tank, shop, doves |
"""
from ship_decks_kit import (K, M, UMB, WAR, bear, bench, blob, book, books, bridge, chair, checks, cot, crate, cushion, deck, frame, front, grain, hazard, hold, jars, lantern, line3, model, mug, np, plate, rod, rug, shelves, table, toolwall, tread, trays, vice)

SHAPES = {
    "warhammer": (15, [("nose", 2, 5), ("bridge", 3, 5), ("hall", 6, 5), ("hab", 8, 0), ("workdeck", 7, 0), ("crew", 7, 5), ("cargo", 8, 5)]),
    "bombard": (17, [("nose", 2, 6), ("bridge", 3, 6), ("hall", 4, 6), ("hab", 7, 0), ("crew", 5, 0), ("workdeck", 9, 0), ("cargo", 14, 4)]),
    "poleaxe": (17, [("nose", 2, 4), ("bridge", 3, 4), ("hab", 4, 1), ("hall", 9, 7), ("crew", 5, 0), ("workdeck", 7, 0), ("hall", 2, 5), ("cargo", 8, 0)]),
    "culverin": (17, [("nose", 2, 4), ("bridge", 3, 4), ("hab", 11, 4), ("crew", 5, 0), ("workdeck", 7, 0), ("hall", 8, 4), ("cargo", 6, 0)]),
    "nocturne": (17, [("nose", 2, 6), ("bridge", 3, 5), ("hab", 6, 1), ("workdeck", 5, 0), ("cargo", 3, 2)]),
    "cormorant": (17, [("nose", 2, 5), ("bridge", 3, 5), ("hab", 6, 3), ("crew", 5, 1), ("workdeck", 8, 0), ("cargo", 7, 0)]),
}


def polar(d, x, y):
    return np.hypot(d.X - x, d.Y - y), np.degrees(np.arctan2(d.Y - y, d.X - x))


# ================================================================ the Warhammer


def warhammer_deck():
    """Flagstones and a labyrinth: walk it before every raid, slowly."""
    d, at, top = deck(SHAPES["warhammer"], "floor3")
    n = grain(d, 21)
    bridge(d, at, "floor3", "dark", "war_red2")
    for q in (at["hall"], at["hab"]):
        row = np.floor(d.Y * 1.25)
        off = (row % 2) * 0.45
        d.put(q, "ter_conc2")
        d.put(q & (np.mod(row * 5 + np.floor((d.X + off) / 0.9) * 3, 7) < 2), "ter_conc")
        d.put(q & ((np.mod(d.Y * 1.25, 1) < 0.05) | (np.mod(d.X + off, 0.9) < 0.04)), "hdeck")
    r, a = polar(d, 7.5, 8.2)
    d.put(at["hall"] & (r < 2.25), "ivory2")
    ring = np.floor(r / 0.22)
    path = np.mod(r, 0.22) < 0.05
    gap = np.abs(np.mod(a + ring * 97, 360) - 180) < 14 / np.maximum(r, 0.4)
    spoke = (np.abs(np.mod(a + 45, 90) - 45) < 2.2 / np.maximum(r, 0.3)) & (np.mod(ring, 3) == 0)
    d.put(at["hall"] & (r < 2.25) & (r > 0.4) & ((path & ~gap) | spoke), "war_red2")
    d.put(at["hall"] & (r < 0.36), "gold2")
    rug(d, 7.7, 12.9, 13.9, 14.6, "war_red2", "gold2", 0.1, "ivory2")
    d.put(d.area(1.9, 14.9, 9.1, 17.6) & (n > 0.93), "hdeck")
    w = at["workdeck"]
    d.planks(w, ("bark", "wood_warm2", "bark"), "bark2", 9, "x", 4)
    d.put(w & (np.hypot((d.X - 7.5) / 3.4, (d.Y - 22.7) / 1.5) < 1) & (n > 0.86), "brass")
    d.put(w & (np.hypot(d.X - 12.6, d.Y - 22.8) < 1.9) & (np.hypot(d.X - 12.6, d.Y - 22.8) > 1.8), "ochre2")
    c = at["crew"]
    d.planks(c, ("wood_warm2", "bark"), "bark2", 8, "y", 6)
    rug(d, 6.75, 27.7, 8.25, 32.0, "war_red2", "gold2", 0.1)
    hold(d, at["cargo"], 33, 41, ((5, 34, 2, 6), (8, 34, 2, 6)), "floor3", "dark", "war_red", 12)
    return d


def pipe(m, x, y, r, h, mat="olive", z=12):
    """An organ pipe that was a bomb: body, tip, the mouth it sings through."""
    rod(m, x, y, r * 0.6, z, z + 4, "brass")
    rod(m, x, y, r, z + 4, h - 3, mat)
    for k in range(3):
        rod(m, x, y, r - k * r * 0.28, h - 3 + k, h - 2 + k, mat)
    front(m, x - r * 0.6, x + r * 0.6, z + 9, z + 12, "umbra_black", proud=0)
    front(m, x - r * 0.6, x + r * 0.6, z + 12, z + 13, "brass", proud=0)
    rod(m, x, y, r + 0.3, h - 7, h - 5, "war_red2")


def organ():
    """Thirty-one casings, none of them armed. The low C was a two-tonner."""
    m = model(214, 58, 74)
    m.box(-100, 6, 0, 100, 26, 12, "bark")
    m.box(-102, 4, 12, 102, 26, 14, "gold2")
    for s in (-1, 1):
        for k, (r, h) in enumerate(((8, 73), (7, 68), (6, 62), (5, 56), (4, 50))):
            pipe(m, s * (90 - k * 13.4), 16, r, h, ("olive", "olive2")[k % 2])
    for k in range(9):
        x = (k - 4) * 6.4
        pipe(m, x, 15, 2.9, 62 - abs(k - 4) * 4, "steel")
    m.box(-34, 24, 14, 34, 27, 40, "bark2")
    m.box(-26, -10, 0, 26, 4, 16, "wood_warm2")                                # the console
    m.box(-28, -12, 16, 28, 4, 18, "bark")
    for t, (y, z) in enumerate(((-11, 18), (-7, 21), (-3, 24))):
        m.box(-20, y, z, 20, y + 5, z + 1, "ivory")
        X, Y = K.xy(m)
        q = (np.abs(X) < 20) & (Y > y + 2) & (Y < y + 5)
        m.g[q & (np.floor(X) % 4 == 0), z] = M["umbra_black"]
        for s in (-1, 1):
            for j in range(3):
                rod(m, s * (23 + j * 1.6), y + 1 + j, 0.9, z, z + 2, ("ivory", "red2", "gold")[j])
    m.box(-12, 1, 26, 12, 3, 38, "ivory")
    for k in range(4):
        front(m, -10, 10, 28 + k * 2.4, 28 + k * 2.4, "gunmetal")
    m.box(-18, -27, 9, 18, -18, 12, "wood_warm")
    for x in (-17, 14):
        m.box(x, -26, 0, x + 3, -19, 9, "bark")
    for x in (-31, 31):
        lantern(m, x, -6, 13, "fire_yellow", "gold2")
        rod(m, x, -6, 2, 0, 13, "gunmetal2")
    return m


def refectory():
    """One table, two benches. Grace is said by whoever cooked."""
    m = model(216, 90, 32)
    table(m, -100, -15, 100, 15, 15, "wood_warm2", "bark", "bark2", 1)
    m.box(-100, -3, 14, 100, 3, 15.5, "war_red2")
    for s in (-1, 1):
        m.box(-94, s * 30 - 5, 7, 94, s * 30 + 5, 10, "wood_warm2")
        for x in (-84, -2, 80):
            m.box(x, s * 30 - 4, 0, x + 4, s * 30 + 4, 7, "bark")
    for k, x in enumerate((-80, -46, -10, 28, 66)):
        plate(m, x, -9, 15, ("ochre", "rusty", "leaf3", "ochre2", "red2")[k])
        plate(m, x + 12, 9, 15, ("leaf3", "ochre", "rusty", "ochre", "ochre2")[k])
        mug(m, x + 8, -9, 15, "gunmetal")
    for x in (-60, 10, 48):
        for dx, h in ((-3, 8), (0, 11), (3, 6)):
            rod(m, x + dx, 0, 1.2, 15, 15 + h, "ivory")
            rod(m, x + dx, 0, 0.8, 15 + h, 17 + h, "fire_yellow")
    m.ellipsoid((-28, 1, 17), (6, 4, 4), "ochre2")
    return m


def votives():
    """A candle for every name on the rail."""
    m = model(28, 100, 40)
    for k, (x, z) in enumerate(((6, 24), (0, 17), (-6, 10))):
        m.box(x - 3, -44, z - 2, x + 3, 44, z, "gunmetal")
        for i in range(12):
            y = -41 + i * 7.4
            h = 3 + (i * 5 + k * 3) % 4
            rod(m, x, y, 1.9, z, z + h, ("ivory", "red2", "ivory")[(i + k) % 3])
            if (i * 7 + k) % 5:
                rod(m, x, y, 0.9, z + h, z + h + 2, "fire_yellow")
    for y in (-40, 38):
        m.box(-8, y, 0, 9, y + 2, 22, "gunmetal2")
    return m


def pipe_shop():
    """Where a casing learns to sing: pipes by size, reeds, a tuning fork as
    long as your arm."""
    m = model(190, 34, 62)
    bench(m, -90, -10, 34, 12, 17, "wood_warm2", "bark2", "bark")
    m.box(-90, 13, 20, 90, 15, 56, "bark")
    gx, gy, gz = m._grid()
    for k in range(14):
        h = 30 - k * 1.7
        m.fill((np.hypot(gx + 84 - k * 7.6, gy - 11) < 2.9 - k * 0.09) & (gz > 53 - h) & (gz < 53), ("copper", "steel", "brass")[k % 3])
    toolwall(m, 28, 88, 12, 24, 54, "bark2", 5, ("war_red", "ochre", "ivory2"))
    vice(m, 20, -3, 17, "war_red2")
    for k, r in enumerate((5, 4, 3)):
        m.cylinder((-72 + k * 14, -3, 17 + r), r, 11, "x", ("copper", "olive", "brass")[k])
    trays(m, -26, -6, 17, ("brass", "copper", "steel", "ivory2"), 7)
    line3(m, (8, -4, 18), (8, 6, 18), "steel", r=0.7)
    for k in range(4):                                                        # tall ones, waiting
        rod(m, 48 + k * 11, 5, 4.4 - k * 0.4, 0, 48 - k * 7, ("olive", "copper", "olive2", "steel")[k])
        rod(m, 48 + k * 11, 5, 2.6, 48 - k * 7, 49 - k * 7, "umbra_black")
    return m


def voicing():
    """The next pipe, laid on trestles, its mouth half cut."""
    m = model(186, 66, 44)
    for x in (-58, 48):
        for y in (-18, 14):
            line3(m, (x, y * 1.2, 0), (x + 4, y * 0.5, 14), "wood_warm", r=1.8)
        m.box(x - 2, -18, 13, x + 8, 18, 16, "wood_warm2")
    m.cylinder((-72, 0, 27), 13, 124, "x", "olive")
    m.cylinder((-60, 0, 27), 13.6, 5, "x", "war_red2")
    m.cylinder((38, 0, 27), 13.6, 5, "x", "war_red2")
    m.cylinder((52, 0, 27), 12, 14, "x", "brass", r2=5)
    m.cylinder((-80, 0, 27), 7, 8, "x", "gunmetal")
    for a, b in ((0, 1), (1, 0)):
        m.box(-90, -14 * a - 1.5 * b, 27 - 14 * b - 1.5 * a, -76, 14 * a + 1.5 * b, 27 + 14 * b + 1.5 * a, "olive2")
    m.box(8, -9, 37, 26, 7, 42, "empty")
    m.box(8, -9, 36, 26, 7, 37, "umbra_black")
    m.box(4, -9, 38, 8, 7, 41, "brass")
    m.box(-34, -24, 0, -14, -14, 8, "war_gun")
    line3(m, (-32, -4, 41), (-12, -6, 41), "ochre", r=1.2)
    return m


def bellows():
    """The lungs. Two novices and a motor that does not believe in God."""
    m = model(72, 116, 42)
    m.box(-28, -52, 0, 28, 52, 6, "bark")
    for k in range(7):
        i = (k % 2) * 3
        m.box(-26 + i, -48 + i, 6 + k * 4, 26 - i, 20 - i, 10 + k * 4, ("bark2", "fabric_rust")[k % 2])
    m.box(-28, -50, 34, 28, 22, 37, "wood_warm2")
    frame_ = ((-28, -50, 37, 28, -46, 38), (-28, 18, 37, 28, 22, 38))
    for b in frame_:
        m.box(*b, "brass")
    m.box(-9, -20, 37, 9, -8, 41, "gunmetal")
    m.cylinder((0, 34, 20), 9, 18, "y", "brass", r2=5)
    m.box(-18, 28, 6, 18, 48, 14, "war_gun")
    rod(m, 14, 38, 3, 14, 20, "lamp_red")
    return m


def bell():
    """She was a nose cone. She is a perfect F sharp."""
    m = model(92, 60, 70)
    for x in (-38, 34):
        m.box(x, -6, 0, x + 5, 6, 60, "bark")
        m.box(x - 2, -20, 0, x + 7, 20, 5, "bark2")
        line3(m, (x + 2, -18, 4), (x + 2, 0, 34), "bark2", r=1.6)
    m.box(-42, -5, 58, 43, 5, 64, "bark")
    for z in range(30):
        t = z / 30.0
        rod(m, 0, 0, 25 - 13 * t ** 0.6 - 4 * t ** 4, 20 + z, 21 + z, "brass" if z not in (3, 4, 22) else "gold2")
    rod(m, 0, 0, 20, 20, 21, "umbra_black")
    rod(m, 0, 0, 5, 50, 58, "gunmetal")
    rod(m, 0, 0, 3.6, 13, 20, "gunmetal")
    line3(m, (0, -2, 13), (0, -8, 2), "fabric_oat", r=0.8)
    return m


# ================================================================ the Bombard


def bombard_deck():
    """Bursts on every floor. The workshop is bare boards, swept hourly, and
    nobody wears nails in their boots."""
    d, at, top = deck(SHAPES["bombard"], "floor3")
    n = grain(d, 31)
    bridge(d, at, "floor3", "dark", "war_red2")

    def burst(q, x, y, R, cols, seed):
        r, a = polar(d, x, y)
        rnd = np.random.RandomState(seed)
        for k in range(26):
            ang = k * 360 / 26.0 + rnd.uniform(-3, 3)
            L = R * rnd.uniform(0.72, 1)
            da = np.abs(np.mod(a - ang + 180, 360) - 180) * np.pi / 180 * r
            c = cols[k % len(cols)]
            d.put(q & (da < 0.035) & (r > R * 0.16) & (r < L) & (np.mod(r * 5, 1) < 0.7), c)
            d.put(q & (da < 0.09) & (np.abs(r - L) < 0.09), c)
        d.put(q & (r < R * 0.1), "ivory")

    d.put(at["hall"], "corv_navy")
    burst(at["hall"], 8.5, 7.2, 1.7, ("gold", "neon_pink", "ivory"), 1)
    h = at["hab"]
    d.planks(h, ("umbra_black2", "bark2"), "umbra_black", 9, "x", 12)
    burst(h, 4.2, 13.0, 2.4, ("gold", "red", "ochre"), 2)
    burst(h, 12.6, 13.2, 2.6, ("teal", "neon_pink", "ivory"), 3)
    c = at["crew"]
    checks(d, c, "war_red2", "bark2", 16)
    w = at["workdeck"]
    d.planks(w, ("wood_warm", "wood_warm2", "wood_warm"), "bark", 8, "x", 5)
    for x, y, k in ((4.3, 25.6, "red2"), (12.0, 24.9, "teal2"), (8.4, 27.6, "ochre"), (14.2, 27.6, "umbra_violet")):
        d.put(w & (np.hypot(d.X - x, d.Y - y) < 1.0) & (n > 0.55 + np.hypot(d.X - x, d.Y - y) * 0.42), k)
    hazard(d, d.area(0, 21.75, 17, 21.9) & w, "war_red", "ivory2")
    hold(d, at["cargo"], 30, 44, ((4, 31, 3, 6), (10, 31, 3, 6)), "floor3", "dark", "war_red", 8)
    burst(at["cargo"], 8.5, 40.6, 2.3, ("war_red", "ochre2"), 6)
    return d


def fw_supper():
    """Supper on a low round table, cushions, paper lanterns on a pole."""
    m = model(140, 116, 62)
    rod(m, 0, 0, 34, 7, 10, "war_red2")
    rod(m, 0, 0, 31, 9, 10, "bark")
    rod(m, 0, 0, 12, 0, 7, "bark2")
    for k in range(6):
        t = np.radians(k * 60 + 12)
        cushion(m, 50 * np.cos(t) - 10, 44 * np.sin(t) - 9, 50 * np.cos(t) + 10, 44 * np.sin(t) + 9, 0, 6, ("teal2", "ochre", "neon_pink2", "ivory2", "blue2", "red2")[k], r=4)
        plate(m, 24 * np.cos(t), 24 * np.sin(t), 10, ("ochre", "red2", "leaf3")[k % 3], ("ivory", "teal2")[k % 2])
    rod(m, 0, 0, 8, 10, 15, "gunmetal2")
    rod(m, 0, 0, 7, 14, 16, "rust2")
    rod(m, 0, 0, 3, 14, 17, "leaf3")
    for x in (-62, 62):
        rod(m, x, 40, 3, 0, 2, "gunmetal2")
        rod(m, x, 40, 1.3, 2, 56, "wood_warm2")
    line3(m, (-62, 40, 55), (62, 40, 55), "umbra_black", r=0.7)
    for k, x in enumerate((-46, -23, 0, 23, 46)):
        c = ("red", "lamp_amber", "neon_pink", "lamp_amber", "red")[k]
        for z in range(13):
            rod(m, x, 40, 3.4 + 4.4 * np.sin(np.pi * (z + 1) / 14), 38 + z, 39 + z, c if z % 4 else "ochre2")
    return m


def dragon():
    """Festival dragon, paper and split cane, for when they get home."""
    m = model(176, 84, 62)
    pts = []
    for k in range(60):
        t = k / 59.0
        pts.append((-70 + 118 * t, 17 * np.sin(t * 9), 26 + 9 * np.sin(t * 9 + 1)))
    for k, (x, y, z) in enumerate(pts):
        r = 4 + 6 * min(1, k / 26.0)
        m.ellipsoid((x, y, z), (3, r, r), ("red", "red", "gold", "red2")[(k // 2) % 4])
        if k % 3 == 0:
            m.ellipsoid((x, y, z + r), (1.6, 1.4, 3), "gold")
        if k % 15 == 7:
            rod(m, x, y, 1.2, 0, z - r + 1, "wood_warm")
            rod(m, x, y, 5, 0, 1, "gunmetal2")
    x, y, z = pts[-1]
    m.box(x - 6, y - 13, z - 8, x + 12, y + 13, z + 10, "red")
    m.box(x + 10, y - 10, z - 7, x + 27, y + 10, z + 2, "gold")
    m.box(x + 11, y - 8, z - 3, x + 28, y + 8, z - 1, "umbra_black")
    for s in (-1, 1):
        m.ellipsoid((x + 8, y + s * 9, z + 11), (5, 4, 4), "ivory")
        m.ellipsoid((x + 11, y + s * 9, z + 13), (2, 2, 2), "umbra_black")
        line3(m, (x, y + s * 9, z + 10), (x - 14, y + s * 16, z + 24), "gold", r=1.8)
        line3(m, (x + 24, y + s * 7, z), (x + 32, y + s * 20, z - 10), "gold", r=0.9)
        for j in range(4):
            m.ellipsoid((x - 6 - j * 2, y + s * (12 + j), z - 4 + j * 5), (4, 3, 4), ("teal", "ochre")[j % 2])
    rod(m, x + 4, y, 1.4, 0, z - 8, "wood_warm")
    rod(m, x + 4, y, 6, 0, 1, "gunmetal2")
    return m


def rocket(m, x, y, z, h, r, mat, tip):
    rod(m, x, y, r, z, z + h, mat)
    for k in range(int(r * 2)):
        rod(m, x, y, r + 0.8 - k * 0.5, z + h + k, z + h + k + 1, tip)
    rod(m, x, y, r + 0.2, z + 3, z + 5, tip)


def rockets():
    """The good ones, on show. Not for lighting indoors, Tomas."""
    m = model(150, 30, 70)
    m.box(-72, -6, 0, 72, 12, 9, "bark")
    m.box(-73, -7, 9, 73, 12, 11, "war_red2")
    m.box(-72, 10, 11, 72, 13, 64, "umbra_black2")
    c = (("red", "gold"), ("teal", "ivory"), ("neon_pink", "ochre"), ("blue2", "red"), ("gold", "teal2"), ("ivory", "red"), ("umbra_violet", "gold"), ("atlas_green", "ivory"))
    for k in range(8):
        x = -62 + k * 17.7
        line3(m, (x, 4, 11), (x, 4, 28), "wood_warm", r=0.9)
        rocket(m, x, 3, 26, 20 + (k * 5) % 9, 4.6, *c[k])
        front(m, x - 4, x + 4, 3, 7, "ivory2", proud=1)
    return m


def fw_shop():
    """Colour is only metal: copper for blue, strontium for red. Weighed on a
    brass balance, mixed with a feather."""
    m = model(196, 34, 60)
    bench(m, -94, -10, 94, 12, 17, "wood_warm2", "bark2", "bark")
    m.box(-94, 13, 18, 94, 15, 57, "bark2")
    for z in (30, 43):
        m.box(-92, 6, z - 2, 92, 14, z, "wood_warm2")
        jars(m, -90, 90, 10, z, z, 3, ("red", "teal", "gold", "blue", "ivory", "atlas_green", "neon_pink", "ochre"))
    rod(m, -50, 0, 5, 17, 18, "brass")
    rod(m, -50, 0, 1, 18, 28, "brass")
    line3(m, (-60, 0, 27), (-40, 0, 27), "brass", r=0.7)
    for x in (-60, -40):
        rod(m, x, 0, 4, 20, 21, "brass")
    for k, c in enumerate(("red", "teal", "gold", "ivory", "neon_pink")):
        rod(m, -22 + k * 13, -3, 5, 17, 20, "ivory2")
        rod(m, -22 + k * 13, -3, 4, 20, 21, c)
    for k in range(5):
        m.ellipsoid((50 + k * 9, -2, 21), (4, 4, 4), ("bark", "ivory2", "bark", "ochre2", "bark")[k])
        rod(m, 50 + k * 9, -2, 0.8, 24, 28, "ivory")
    m.box(-88, -7, 17, -72, 4, 20, "ivory")
    return m


def stars():
    """Stars, drying in rows. Every bead is two seconds of somebody's sky."""
    m = model(150, 78, 24)
    table(m, -70, -32, 70, 32, 14, "wood_warm", "bark", "bark2", 1)
    cols = ("red", "gold", "teal", "neon_pink", "ivory", "atlas_green")
    for i in range(3):
        for j in range(2):
            x0, y0 = -66 + i * 45, -29 + j * 30
            m.box(x0, y0, 14, x0 + 42, y0 + 27, 16, "bark2")
            for a in range(9):
                for b in range(5):
                    rod(m, x0 + 4 + a * 4.3, y0 + 4 + b * 4.8, 1.5, 15, 17, cols[i * 2 + j])
    return m


def cwheel():
    """The great wheel: nine rockets and a bearing off a dead turret."""
    m = model(120, 44, 112)
    gx, gy, gz = m._grid()
    for x in (-34, 31):
        line3(m, (x, -14, 0), (x * 0.1, 2, 58), "wood_warm2", r=2.2)
        line3(m, (x, 16, 0), (x * 0.1, 8, 58), "wood_warm2", r=2.2)
        m.box(x - 3, -18, 0, x + 6, 20, 4, "bark")
    r = np.hypot(gx, gz - 58)
    a = np.degrees(np.arctan2(gz - 58, gx))
    f = (gy > -4) & (gy < 0)
    m.fill(f & (np.abs(r - 45) < 2), "ochre2")
    m.fill(f & (np.abs(r - 28) < 1.4), "ochre2")
    m.fill(f & (r < 45) & (np.abs(np.mod(a, 40) - 20) * r < 90), "wood_warm")
    m.fill((gy > -7) & (gy < 2) & (r < 8), "gunmetal")
    m.fill((gy > -9) & (gy < -6) & (r < 4), "brass")
    for k in range(9):
        t = np.radians(k * 40)
        c, s = np.cos(t), np.sin(t)
        line3(m, (45 * c + 9 * s, -5, 58 + 45 * s - 9 * c), (45 * c - 9 * s, -5, 58 + 45 * s + 9 * c), ("red", "teal", "neon_pink")[k % 3], r=3.4)
        line3(m, (45 * c - 9 * s, -5, 58 + 45 * s + 9 * c), (45 * c - 11 * s, -5, 58 + 45 * s + 11 * c), "gold", r=2.6)
    return m


def mortars():
    """Tubes in sand, big ones at the back, for shells the size of melons."""
    m = model(84, 124, 40)
    m.box(-36, -56, 0, 36, 56, 12, "bark")
    m.box(-33, -53, 11, 33, 53, 12, "ter_sand")
    for i in range(3):
        for j in range(4):
            x, y = -22 + i * 22, -40 + j * 27
            h = 34 - i * 5
            rod(m, x, y, 9 - i * 1.4, 8, h, ("war_gun", "olive", "war_red2")[i])
            rod(m, x, y, 7 - i * 1.4, h - 1, h, "umbra_black")
            if (i * 3 + j * 5) % 4 == 1:
                m.ellipsoid((x, y, h + 1), (6, 6, 5), "bark2")
                rod(m, x, y, 1, h + 5, h + 8, "ivory")
    return m


# ================================================================ the Poleaxe


def poleaxe_deck():
    """Split boards, bearskin that is really a rug with ambition, sawdust."""
    d, at, top = deck(SHAPES["poleaxe"], "bark")
    n = grain(d, 41)
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hab"]
    d.planks(h, ("wood_warm", "wood_warm2", "wood_warm"), "bark2", 13, "x", 3)
    q = blob(d, 12.4, 7.75, 1.7, 0.85, 0.25)
    d.put(h & q, "bark2", 1)
    rug(d, 2.6, 6.6, 6.6, 8.5, "red2", "umbra_black2", 0.05, "ivory2")
    for k in range(5):
        d.put(d.area(2.8 + k * 0.8, 6.8, 2.86 + k * 0.8, 8.3) | d.area(2.8, 6.85 + k * 0.36, 6.4, 6.89 + k * 0.36), "umbra_black2")
    ha = at["hall"]
    d.put(ha, "ter_moss")                                                     # the trail aft
    d.put(ha & (n > 0.75), "ter_grass1")
    path = np.abs(d.X - 8.5 - 0.5 * np.sin(d.Y * 0.9)) < 0.72
    d.put(ha & path, "ter_dirt2")
    d.put(ha & path & (n > 0.8), "ter_dirt")
    for k in range(13):
        y = 9.5 + k * 0.68
        x = 8.5 + 0.5 * np.sin(y * 0.9)
        d.put(ha & (np.hypot((d.X - x) / 0.52, (d.Y - y) / 0.24) < 1), "wood_warm2", 1)
        d.put(ha & (np.abs(np.hypot((d.X - x) / 0.52, (d.Y - y) / 0.24) - 0.6) < 0.12), "bark", 1)
    c = at["crew"]
    d.planks(c, ("wood_warm2", "bark"), "bark2", 11, "x", 8)
    rug(d, 6.4, 19.6, 10.6, 21.9, "atlas_green2", "ivory2", 0.1, "ivory2")
    w = at["workdeck"]
    d.planks(w, ("wood_warm2", "wood_warm2", "wood_warm"), "bark", 11, "y", 13)
    d.put(w & (np.hypot((d.X - 8.6) / 5.5, (d.Y - 27.4) / 2.0) + (n - 0.5) * 0.9 < 0.85), "ter_sand")
    d.put(at["hall2"], "bark")
    d.planks(at["hall2"], ("bark", "wood_warm2"), "bark2", 11, "x", 15)
    hold(d, at["cargo"], 32, 40, ((0, 33, 5, 4), (12, 33, 5, 4)), "floor3", "dark", "war_red", 14)
    q = np.abs(d.X - 8.5) < 0.9 * (1 - np.mod(d.Y - 34.2, 1.05) / 1.05) + 0.12   # a painted pine
    d.put(d.area(6.5, 34.2, 10.5, 38.4) & q, "atlas_green")
    d.put(d.area(8.3, 38.4, 8.7, 39.0), "bark")
    return d


def hearth():
    """River stone, carried up a rock at a time. The crossed axes are real."""
    m = model(140, 46, 96)
    gx, gy, gz = m._grid()
    m.box(-44, -4, 0, 44, 20, 44, "rock2")
    m.box(-26, 2, 44, 26, 20, 92, "rock2")
    rnd = np.random.RandomState(9)
    for _ in range(170):
        x, z = rnd.uniform(-44, 44), rnd.uniform(0, 92)
        if z > 44 and abs(x) > 25:
            continue
        m.fill((np.hypot((gx - x) / 1.4, gz - z) < rnd.uniform(2, 3.6)) & (gy < 6), ("rock1", "rock3", "ter_conc2", "ter_gravel")[rnd.randint(4)], only_solid=True)
    arch = (np.abs(gx) < 20) & (gz > 3) & (gz < 19 + 7 * np.sqrt(np.clip(1 - (gx / 20) ** 2, 0, 1)))
    m.fill(arch & (gy < 12), "empty")
    m.fill(arch & (gy >= 11) & (gy < 14), "soot")
    m.box(-50, -8, 40, 50, 18, 45, "wood_warm2")
    m.box(-34, -18, 0, 34, -2, 3, "rock1")
    for x, a in ((-8, 3), (4, -4), (0, 0)):
        line3(m, (x - 9, 4 + a, 5), (x + 9, 2 - a, 7), "bark", r=2)
    for x, h, c in ((-7, 9, "fire_orange"), (0, 13, "fire_yellow"), (6, 8, "fire_orange"), (-2, 7, "fire_yellow")):
        for z in range(h):
            rod(m, x, 4, (1 - z / h) * 4 + 0.6, 7 + z, 8 + z, c)
    for s in (-1, 1):
        line3(m, (-13 * s, 0, 54), (13 * s, 0, 82), "wood_warm", r=1.3)
        m.box(min(8 * s, 16 * s), -2, 74, max(8 * s, 16 * s), 1, 84, "steel")
    lantern(m, -40, 2, 45)
    rod(m, 38, 4, 3, 45, 53, "blue2")
    # logs, stacked beside
    for r_ in range(4):
        for c_ in range(2):
            m.cylinder((53 + c_ * 8, -8, 4 + r_ * 7.4), 3.7, 22, "y", "bark")
            m.cylinder((53 + c_ * 8, -9, 4 + r_ * 7.4), 2.9, 2, "y", "wood_warm")
    return m


def logtable():
    m = model(136, 80, 30)
    gx, gy, gz = m._grid()
    m.fill((np.abs(gx) < 52) & (np.hypot(gy, (gz - 15) * 1.5) < 14) & (gz < 15), "bark")
    m.fill((np.abs(gx) < 52) & (np.abs(gy) < 14) & (gz >= 14) & (gz < 16), "wood_warm")
    X, Y = K.xy(m)
    m.g[(np.abs(X) < 52) & (np.abs(Y) < 13) & (np.abs(np.mod(Y + 1.5 * np.sin(X * 0.08), 5) - 2) < 0.6), 15] = M["wood_warm2"]
    for x in (-36, 34):
        m.box(x - 3, -10, 0, x + 3, 10, 6, "bark2")
    for k, x in enumerate((-32, 0, 30)):
        plate(m, x, -6, 16, ("rusty", "ochre", "red2")[k], "gunmetal")
        for y in (-27, 27):
            rod(m, x + (3 if y > 0 else -2), y, 8, 0, 10, "bark")
            rod(m, x + (3 if y > 0 else -2), y, 7, 9, 10, "wood_warm")
            rod(m, x + (3 if y > 0 else -2), y, 3, 9, 10.5, "wood_warm2")
    rod(m, 16, 5, 6, 16, 23, "blue2")                                          # the enamel coffee pot
    rod(m, 16, 5, 4, 23, 25, "blue2")
    line3(m, (22, 5, 18), (26, 5, 23), "blue2", r=1)
    for x in (-16, 40, -44):
        mug(m, x, 6, 16, "ivory")
    return m


def woodpile():
    """Split, stacked, dated. A burner needs two winters."""
    m = model(150, 36, 46)
    rnd = np.random.RandomState(6)
    for x in (-70, 66):
        m.box(x, -8, 0, x + 4, 12, 40, "wood_warm2")
    for r_ in range(5):
        for k in range(16):
            x = -61 + k * 8 + (r_ % 2) * 4
            if x > 62 or (r_ == 4 and 5 < k < 9):
                continue
            m.cylinder((x, -10 + rnd.randint(0, 3), 4 + r_ * 7.2), 3.9, 22, "y", ("bark", "bark2")[rnd.randint(2)])
            m.cylinder((x, -11 + rnd.randint(0, 2), 4 + r_ * 7.2), 3, 3, "y", ("wood_warm", "ochre2", "wood_warm2")[rnd.randint(3)])
    m.box(-64, -6, 0, 64, 10, 2, "bark")
    return m


def axes():
    """Felling, splitting, throwing, and the one that is only for looking at."""
    m = model(184, 34, 58)
    bench(m, -88, -10, 88, 12, 17, "wood_warm", "bark", "bark2")
    m.box(-88, 13, 20, 88, 15, 55, "bark")
    for z in (28, 40, 52):
        m.box(-88, 12, z, 88, 13, z + 1, "bark2")
    for k in range(7):
        x = -78 + k * 14
        front(m, x, x + 1, 26, 51, "wood_warm", proud=2)
        front(m, x - 6, x + 1, 43, 51, "steel", proud=3)
        front(m, x - 7, x - 6, 42, 52, "ivory2", proud=3)
        front(m, x + 2, x + 3, 45, 49, ("war_red", "gunmetal")[k % 2], proud=3)
    line3(m, (22, 9, 44), (80, 9, 44), "steel", r=0.6)                           # the long saw
    for x in range(22, 80, 3):
        front(m, x, x + 1, 38, 44, "steel", proud=3)
    for x in (18, 82):
        front(m, x - 1, x + 2, 36, 50, "wood_warm", proud=4)
    vice(m, 70, -3, 17, "war_red2")
    line3(m, (-74, -4, 18), (-42, 2, 18), "wood_warm", r=1.2)
    m.box(-44, -5, 17, -36, 6, 21, "steel")
    rod(m, -14, 0, 5, 17, 22, "gunmetal2")
    rod(m, -14, 0, 4, 21, 22, "ochre2")
    crate(m, 10, -5, 32, 5, 17, 6, "wood_warm2", "bark")
    m.box(44, -4, 17, 56, 4, 20, "ter_conc2")
    return m


def sawmill():
    """The mill: one trunk on the carriage, a blade as tall as she is."""
    m = model(240, 92, 66)
    gx, gy, gz = m._grid()
    for y in (-20, 16):
        m.box(-112, y, 0, 112, y + 5, 7, "gunmetal2")
        m.box(-112, y + 1, 7, 112, y + 4, 9, "steel")
    for x in (-80, -30, 60):
        m.box(x, -26, 9, x + 6, 26, 12, "war_red2")
    m.cylinder((-104, 0, 25), 13.4, 196, "x", "bark")
    m.cylinder((-106, 0, 25), 12, 200, "x", "wood_warm")
    m.cylinder((-107, 0, 25), 7, 202, "x", "wood_warm2")
    m.cylinder((-108, 0, 25), 3, 204, "x", "wood_warm")
    m.fill((gx > 6) & (gx < 96) & (gz > 29) & (gz < 45) & (np.abs(gy) < 15), "empty")
    m.fill((gx > 6) & (gx < 94) & (gz > 28) & (gz < 30) & (np.abs(gy) < 13), "wood_warm")
    r = np.hypot(gx - 4, gz - 38)
    a = np.degrees(np.arctan2(gz - 38, gx - 4))
    m.fill((np.abs(gy + 22) < 1.5) & (r < 28 + 1.8 * (np.mod(a, 12) < 6)) & (gz > 6), "steel")
    m.fill((np.abs(gy + 22) < 3) & (r < 7), "war_red2")
    m.box(-14, 26, 0, 24, 42, 34, "war_red")
    m.box(-16, 25, 34, 26, 43, 37, "umbra_black2")
    front(m, -8, 18, 14, 26, "hazard_k")
    line3(m, (4, -20, 38), (4, 30, 30), "gunmetal", r=2)
    for k in range(3):                                                        # planks off it
        m.box(34 + k, -42 + k * 2, k * 3, 104 - k, -30 + k * 2, k * 3 + 2, ("wood_warm", "ochre2", "wood_warm")[k])
    return m


def canoe():
    """Cedar strip. She swears she will find a planet with a river."""
    m = model(66, 176, 40)
    gx, gy, gz = m._grid()
    for y in (-40, 40):
        m.box(-22, y - 3, 11, 22, y + 3, 14, "wood_warm2")
        for x in (-20, 17):
            m.box(x, y - 3, 0, x + 3, y + 3, 11, "bark")
    t = np.clip(1 - (gy / 82) ** 2, 0, 1) ** 0.62
    w, keel = 20 * t, 13 + 9 * (np.abs(gy) / 82) ** 4
    lip = 28 + 6 * (np.abs(gy) / 82) ** 4
    k = np.clip((gz - keel) / 15.0, 0, 1) ** 0.5
    hull = (np.abs(gx) < w * k + 0.6) & (gz >= keel) & (gz < lip) & (np.abs(gy) < 82)
    m.fill(hull, "wood_warm")
    m.fill(hull & (np.floor(gz) % 4 == 0), "wood_warm2")
    m.fill(hull & (np.abs(gx) < w * k - 2.2) & (gz > keel + 3), "empty")
    m.fill(hull & (gz > lip - 2) & (np.abs(gx) > w * k - 2.4), "bark")
    for y in (-52, 0, 50):
        m.box(-17 if y == 0 else -13, y - 2, 25, 17 if y == 0 else 13, y + 2, 27, "bark")
    line3(m, (-6, -34, 28), (5, 34, 28), "ochre", r=1.1)
    m.box(1, 28, 27.4, 9, 48, 29, "red2")
    return m


# ================================================================ the Culverin


def culverin_deck():
    """Nine holes, or five and a bunk room. Turf over armour plate."""
    d, at, top = deck(SHAPES["culverin"], "floor3")
    n = grain(d, 51)
    bridge(d, at, "floor3", "dark", "war_red2")

    def turf(q):
        d.put(q, "ter_grass1")
        d.put(q & (np.mod(np.floor(d.X * 2) + np.floor(d.Y * 2), 2) == 0), "ter_grass2")

    def green(shapes):
        q = np.zeros(d.c.shape, bool)
        for s in shapes:
            q |= d.area(*s, 0.12)
        rim = q.copy()
        for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
            rim |= np.roll(np.roll(q, dx, 1), dy, 0)
        d.put(rim & ~q, "ivory", 1)
        d.put(q, "atlas_green")
        d.put(q & (n > 0.86), "atlas_green2")

    def cup(x, y):
        d.put(np.hypot(d.X - x, d.Y - y) < 0.12, "umbra_black", -1)

    h = at["hab"]
    d.put(h, "ter_conc2")
    d.plates(h, (5.5, 7, 8.5, 10, 11.5), (6.5, 8, 9.5, 11, 12.5, 14, 15.5), "ter_conc")
    t1 = d.area(4, 9.0, 8.1, 16) | d.area(9.6, 6.6, 13, 16)
    turf(t1)
    green(((4.5, 9.5, 5.7, 15.2), (4.5, 14.0, 7.6, 15.2), (6.5, 11.5, 7.6, 15.2)))
    cup(7.05, 11.95)
    green(((10.2, 7.4, 12.5, 8.5), (11.3, 7.4, 12.5, 14.9), (10.2, 13.7, 12.5, 14.9)))
    cup(10.6, 14.3)
    d.put(blob(d, 12.0, 11.2, 0.95, 0.85, 0.15) & at["hab"], "liq_water")
    c = at["crew"]
    d.put(c, "blue2")
    q = (np.abs(np.mod(d.X * 1.2 + d.Y * 1.2, 2) - 1) < 0.06) | (np.abs(np.mod(d.X * 1.2 - d.Y * 1.2, 2) - 1) < 0.06)
    d.put(c & q, "ivory2")
    d.put(c & (np.mod(np.floor(d.X * 1.2 + d.Y * 1.2) + np.floor(d.X * 1.2 - d.Y * 1.2), 4) == 0), "red2")
    w = at["workdeck"]
    d.put(w, "floor3")
    tread(d, w & (np.abs(d.X - 8.5) < 6.2) & (d.Y > 23.2), "hdeck")
    frame(d, 2.2, 23.2, 14.8, 27.4, 0.09, "war_red2")
    h2 = at["hall"]
    turf(h2)
    path = d.area(8.0, 28, 9.0, 36)
    d.put(path, "ter_conc2")
    d.put(path & (np.mod(d.Y, 0.9) < 0.05), "ter_conc")
    green(((4.4, 29.0, 7.5, 30.3), (4.4, 29.0, 5.6, 35.4), (4.4, 34.2, 7.5, 35.4)))
    cup(7.1, 34.8)
    green(((9.5, 29.2, 12.6, 35.2),))
    d.put(blob(d, 11.6, 30.0, 0.6, 0.4, 0.2), "ter_sand")
    cup(11.05, 32.2)
    hold(d, at["cargo"], 36, 42, ((0, 37, 4, 3), (13, 37, 4, 3)), "floor3", "dark", "war_red", 15)
    return d


def windmill():
    """The windmill. It has beaten the captain for six years."""
    m = model(84, 60, 92)
    gx, gy, gz = m._grid()
    for z in range(52):
        k = 19 - z * 0.16
        q = (np.maximum(np.abs(gx), np.abs(gy)) < k) & (np.abs(gx) + np.abs(gy) < k * 1.45) & (gz >= z) & (gz < z + 1)
        m.fill(q, "ivory" if z % 9 else "ivory2")
    m.fill((np.abs(gx) < 6.5) & (gy < 9) & (gz < 11 + 3 * np.sqrt(np.clip(1 - (gx / 6.5) ** 2, 0, 1))), "umbra_black")
    for k in range(13):
        rod(m, 0, 0, 15 - k * 1.15, 52 + k, 53 + k, "red2" if k % 3 else "red")
    for s in (-1, 1):
        front(m, s * 9 - 3, s * 9 + 3, 26, 34, "window_dim")
    front(m, -4, 4, 20, 26, "corv_navy")
    m.cylinder((0, -20, 46), 2.4, 8, "y", "bark")
    for k in range(4):
        t = np.radians(22 + k * 90)
        c, s = np.cos(t), np.sin(t)
        for j in range(8, 40):
            x, z = j * c, 46 + j * s
            m.fill((np.hypot(gx - x, gz - z) < 1) & (np.abs(gy + 21) < 1), "bark")
            if j > 12:
                w_ = 7
                for i in range(1, w_):
                    m.fill((np.hypot(gx - x + i * s, gz - z - i * c) < 0.8) & (np.abs(gy + 21) < 0.8), ("ivory", "red2")[(j // 4 + i // 3) % 2])
    return m


def pondbridge():
    """The water hole: a humped bridge, a flag, three lost balls."""
    m = model(84, 84, 44)
    gx, gy, gz = m._grid()
    z0 = 12 * np.sqrt(np.clip(1 - (gy / 38) ** 2, 0, 1))
    b = (np.abs(gx) < 12) & (np.abs(gy) < 38)
    m.fill(b & (gz < z0 + 1) & (gz > z0 - 3), "atlas_green")
    m.fill(b & (np.abs(gx) > 10) & (gz < z0 + 5) & (gz > z0 - 4), "red2")
    m.fill(b & (np.abs(gx) > 10) & (gz < z0 + 10) & (gz > z0 + 8), "red")
    m.fill(b & (np.abs(gx) > 10) & (np.mod(gy + 38, 12) < 2) & (gz < z0 + 10) & (gz > z0), "red2")
    for x, y, c in ((-26, 8, "ivory"), (24, -12, "neon_pink"), (28, 14, "ochre")):
        m.ellipsoid((x, y, 1), (1.8, 1.8, 1.6), c)
    for x, y in ((-28, -14), (30, 24), (-24, 26)):
        for j in range(5):
            line3(m, (x + j * 1.6, y, 0), (x + j * 2.4 - 2, y + 1, 12 + (j * 5) % 7), "leaf2", r=0.8)
    return m


def flag(m, x, y, c, z=0):
    rod(m, x, y, 0.9, z, z + 34, "ivory")
    m.box(x + 1, y - 1, z + 25, x + 13, y + 1, z + 34, c)


def clubhouse():
    """The nineteenth hole: a bar table under a striped umbrella."""
    m = model(116, 108, 74)
    X, Y = K.xy(m)
    rod(m, 0, 0, 23, 13, 15, "ivory2")
    rod(m, 0, 0, 2, 0, 50, "steel")
    rod(m, 0, 0, 9, 0, 2, "gunmetal2")
    a = np.arctan2(Y, X)
    for k in range(12):
        q = (np.hypot(X, Y) < 35 - k * 2.7) & (np.hypot(X, Y) > 28 - k * 2.7)
        w = np.mod(np.degrees(a), 60) < 30
        m.g[q & w, 50 + k] = M["red2"]
        m.g[q & ~w, 50 + k] = M["ivory"]
    rod(m, 0, 0, 2, 60, 66, "gold")
    for k in range(4):
        t = np.radians(45 + k * 90)
        plate(m, 15 * np.cos(t), 15 * np.sin(t), 15, ("ochre", "red2", "leaf3", "ochre2")[k])
        chair(m, 40 * np.cos(t), 38 * np.sin(t), ("atlas_green2", "ochre")[k % 2], (0, 0, 2, 2)[k])
    return m


def volcano():
    """Up the ramp, in at the top, out who knows where."""
    m = model(92, 92, 50)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    a = np.arctan2(gy, gx)
    h = 36 * np.clip(1 - (r - 8) / 32.0, 0, 1) ** 1.3 + 2 * np.sin(a * 7) * (r > 9)
    m.fill((gz < h) & (r < 40), "rock1")
    n = np.random.RandomState(3).rand(m.sx, m.sy)[:, :, None]
    m.fill((gz < h) & (r < 40) & (n > 0.7), "rock2")
    m.fill((r < 7) & (gz > 26), "empty")
    m.fill((r < 7) & (gz > 26) & (gz < 31), "fire_orange")
    for t in (0.6, 2.4, 4.0, 5.4):
        q = (np.abs(np.mod(a - t + np.pi + 0.15 * np.sin(r * 0.4), 2 * np.pi) - np.pi) * r < 2.4) & (gz < h + 1) & (gz > h - 2)
        m.fill(q & (r > 6) & (r < 34), "fire_orange")
        m.fill(q & (r > 6) & (r < 20), "fire_yellow")
    ramp = (np.abs(gx) < 6) & (gy < -8) & (gy > -44)
    zr = (gy + 44) * 0.92
    m.fill(ramp & (gz < zr), "ter_conc2")
    m.fill(ramp & (gz < zr) & (gz > zr - 1.4), "atlas_green")
    m.fill(ramp & (np.abs(gx) > 4.6) & (gz < zr + 2), "ivory")
    return m


def loop():
    """The loop, a barrel hoop and faith."""
    m = model(64, 100, 70)
    gx, gy, gz = m._grid()
    r = np.hypot(gy, gz - 30)
    t = np.arctan2(gy, 30 - gz) / (2 * np.pi)
    x0 = t * 18
    m.fill((np.abs(gx - x0) < 7) & (r > 26) & (r < 28.6), "atlas_green")
    m.fill((np.abs(np.abs(gx - x0) - 7) < 1.3) & (r > 23.6) & (r < 29), "red")
    for y in (-40, 40):
        m.box(-9, min(y, 0) if y < 0 else 0, 0, 9, max(y, 0) if y > 0 else 0, 2, "atlas_green")
    m.box(-22, 26, 0, -19, 29, 40, "gunmetal2")
    m.box(19, 26, 0, 22, 29, 40, "gunmetal2")
    m.box(-22, 26, 38, 22, 29, 41, "gunmetal2")
    flag(m, 22, -38, "ochre")
    return m


def clubs():
    """Clubs, all home made: breech blocks for heads, ramrods for shafts."""
    m = model(184, 34, 56)
    bench(m, -88, -10, 88, 12, 17, "steel2", "war_gun", "war_gun2")
    m.box(-88, 13, 20, 88, 15, 54, "war_gun2")
    for k in range(10):
        x = -80 + k * 9
        front(m, x, x + 1, 26, 51, "steel", proud=2)
        front(m, x, x + 1, 44, 51, ("red2", "ochre", "teal2", "umbra_black")[k % 4], proud=3)
        front(m, x - 1, x + 4, 23, 27, ("gunmetal", "brass", "copper")[k % 3], proud=3)
    toolwall(m, 16, 88, 12, 24, 53, "war_gun", 9, ("war_red", "ochre", "ivory2"))
    vice(m, 74, -3, 17, "war_red2")
    line3(m, (40, -5, 19), (70, -5, 22), "steel", r=1)
    m.box(36, -8, 17, 42, -1, 22, "brass")
    for k in range(12):
        m.ellipsoid((-78 + k * 5, -3 + (k % 3) * 3, 19), (2, 2, 2), ("ivory", "neon_pink", "ochre", "teal")[k % 4])
    m.box(-12, -6, 17, 10, 6, 20, "atlas_green")
    rod(m, 4, 0, 1.6, 19, 20, "umbra_black")
    return m


def borer():
    """The siege gun's spare barrel in the boring mill. A day to the inch."""
    m = model(250, 74, 52)
    for x in (-108, -30, 48):
        m.box(x, -20, 0, x + 26, 20, 12, "war_gun")
    m.box(-120, -22, 12, 120, 22, 16, "steel2")
    m.box(-120, -18, 16, -88, 18, 46, "war_red2")
    m.box(-121, -20, 44, -87, 20, 48, "war_gun")
    front(m, -114, -94, 24, 38, "gunmetal2")
    front(m, -110, -104, 30, 34, "lamp_green")
    m.cylinder((-88, 0, 32), 17, 8, "x", "steel")
    m.cylinder((-80, 0, 32), 14, 44, "x", "gunmetal")
    m.cylinder((-36, 0, 32), 12, 60, "x", "war_gun")
    m.cylinder((24, 0, 32), 10.6, 34, "x", "gunmetal")
    m.cylinder((54, 0, 32), 13, 12, "x", "war_gun2")
    m.cylinder((62, 0, 32), 6.5, 6, "x", "umbra_black")
    for x in (-34, 20):
        m.box(x, -15, 16, x + 7, 15, 27, "war_red2")
    m.cylinder((62, 0, 32), 3, 42, "x", "steel")
    m.box(92, -13, 16, 114, 13, 40, "war_red2")
    rod(m, 103, -17, 6, 28, 30, "steel")
    X, Y = K.xy(m)
    m.g[(np.hypot(X - 66, Y + 28) < 10) & ((X * 3 + Y * 5) % 7 < 2), 0] = M["steel"]
    return m


# ================================================================ the Nocturne


def nocturne_deck():
    """A sky on the floor and the signs around it. The hold is behind the
    curtain and was always going to be."""
    d, at, top = deck(SHAPES["nocturne"], "umbra_black2")
    n = grain(d, 61)
    bridge(d, at, "umbra_black2", "umbra_violet", None, "fan")
    h = at["hab"]
    d.put(h, "corv_navy")
    d.put(h & (n > 0.997), "ivory")
    d.put(h & (n < 0.002), "gold")
    r, a = polar(d, 5.0, 8.3)
    for r0, r1, c in ((2.55, 2.62, "gold2"), (1.95, 2.0, "gold2"), (1.0, 1.04, "gold2")):
        d.put(h & (r > r0) & (r < r1), c)
    d.put(h & (r > 2.0) & (r < 2.55) & (np.mod(a, 30) < 1.1), "gold2")
    for k in range(12):
        t = np.radians(k * 30 + 15)
        x, y = 5.0 + 2.28 * np.cos(t), 8.3 + 2.28 * np.sin(t)
        q = np.hypot(d.X - x, d.Y - y)
        d.put(h & (q < 0.15) & ((q > 0.1) | (k % 3 == 0) | (np.abs(d.X - x) < 0.03 * (k % 2 + 0.2))), ("gold", "ivory", "neon_pink")[k % 3])
    rug(d, 11.0, 8.2, 15.6, 10.2, "umbra_violet", "gold2", 0.2, "gold2")
    w = at["workdeck"]
    d.put(w, "umbra_black")
    d.plates(w, (3, 6, 11, 14), (13.6,), "umbra_black2", "war_gun2")
    r, a = polar(d, 5.6, 13.9)
    for k in range(4):
        d.put(w & (np.abs(r - 0.8 - k * 0.42) < 0.03), "umbra_violet")
    hold(d, at["cargo"], 16, 19, ((2, 17, 5, 2), (10, 17, 5, 2)), "umbra_black", "umbra_black2", "umbra_violet", 3)
    return d


def ball():
    """Sit. Cross her palm. She already knows about the fuel gauge."""
    m = model(110, 108, 40)
    X, Y = K.xy(m)
    rod(m, 0, 0, 25, 0, 15, "umbra_violet")
    a = np.arctan2(Y, X)
    q = (np.hypot(X, Y) < 27 + 1.6 * np.cos(a * 11)) & (np.hypot(X, Y) > 21)
    for z in range(2, 15):
        m.g[q, z] = M["umbra_violet" if z > 4 else "gold2"]
    m.g[np.hypot(X, Y) < 27 + 1.6 * np.cos(a * 11), 15] = M["umbra_violet"]
    m.g[(np.abs(np.hypot(X, Y) - 20) < 0.8), 15] = M["gold"]
    rod(m, 0, 3, 7, 16, 19, "gold2")
    m.ellipsoid((0, 3, 26), (8.4, 8.4, 8.4), "helix_glow")
    m.ellipsoid((-1, 1, 27), (6, 6.8, 6), "cyan_dim")
    for k in range(5):
        m.box(-16 + k * 7, -15 + abs(k - 2), 16, -11 + k * 7, -7 + abs(k - 2), 17, ("ivory", "red2", "ivory", "gold", "ivory")[k])
    for x, y, f, c in ((0, 42, 0, "red2"), (-38, -20, 1, "corv_gold2"), (38, -20, 3, "corv_gold2")):
        chair(m, x, y, c, f, 11)
    for x in (-18, 18):
        rod(m, x, 12, 1.4, 16, 23, "ivory")
        rod(m, x, 12, 0.9, 23, 25, "fire_yellow")
    return m


def zodiac():
    """The great wheel off a fairground. It lands where it means to."""
    m = model(110, 18, 84)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gz - 42)
    a = np.degrees(np.arctan2(gz - 42, gx))
    f = (gy > 0) & (gy < 5)
    m.box(-7, 5, 0, 7, 8, 42, "bark2")
    m.fill(f & (r < 39), "corv_navy")
    seg = np.floor(np.mod(a, 360) / 30).astype(int)
    for k, c in enumerate(("red2", "umbra_violet", "teal2", "ochre2") * 3):
        m.fill(f & (r < 36) & (r > 16) & (seg == k), c)
    m.fill((gy > -1) & (gy < 5) & (np.abs(r - 37.5) < 1.8), "gold2")
    m.fill((gy > -1) & (gy < 5) & (np.abs(r - 16) < 1), "gold2")
    m.fill((gy > -1) & (gy < 2) & (np.mod(a, 30) < 60.0 / np.maximum(r, 6)) & (r > 16) & (r < 37), "gold2")
    for k in range(12):
        t = np.radians(k * 30 + 15)
        x, z = 27 * np.cos(t), 42 + 27 * np.sin(t)
        q = np.hypot(gx - x, gz - z)
        m.fill((gy > -2) & (gy < 1) & (((q < 5) & (q > 3.2)) | ((np.abs(gx - x) < 0.8) & (q < 6)) if k % 2 else ((np.abs(gx - x) + np.abs(gz - z) < 5.4) & (np.abs(gx - x) + np.abs(gz - z) > 2.4))), "ivory")
        m.fill((gy > -3) & (gy < 0) & (np.hypot(gx - 37.5 * np.cos(t), gz - 42 - 37.5 * np.sin(t)) < 1.6), "lamp_amber")
    m.fill(f & (r < 14) & (r > 9), "gold")
    m.fill((gy > -2) & (gy < 5) & (r < 9), "gold2")
    m.fill((gy > -3) & (gy < 0) & (np.hypot(gx - 3, gz - 44) < 7) & (r < 8), "ivory")
    return m


def samovar():
    """Tea first. The leaves come after."""
    m = model(84, 30, 50)
    table(m, -38, -10, 38, 11, 17, "bark2", "umbra_black", "gold2", 1)
    m.box(-34, -8, 3, 34, 8, 6, "umbra_black2")
    for z in range(16):
        rod(m, -14, 1, 4.5 + 4.5 * np.sin(np.pi * z / 15), 19 + z, 20 + z, "gold2" if z % 7 else "gold")
    rod(m, -14, 1, 5, 17, 19, "brass")
    rod(m, -14, 1, 3, 35, 39, "red2")
    front(m, -15, -13, 23, 25, "steel", proud=3)
    for k in range(4):
        rod(m, 4 + k * 8, -3 + (k % 2) * 5, 3.4, 17, 18, "ivory")
        rod(m, 4 + k * 8, -3 + (k % 2) * 5, 2.2, 18, 21, ("teal2", "red2", "ivory", "umbra_violet")[k])
    jars(m, -34, -24, 4, 17, 2, 2)
    return m


def cabinet():
    """Tarot by the drawer, herbs by the bunch, and an eye that is glass."""
    m = model(100, 28, 72)
    shelves(m, -46, 46, -6, 11, (22, 36, 50), "bark2", "umbra_black2")
    m.box(-46, -7, 0, 46, 10, 20, "bark")
    for i in range(6):
        for j in range(2):
            front(m, -44 + i * 15, -32 + i * 15, 3 + j * 8, 9 + j * 8, "bark2", proud=1)
            front(m, -39 + i * 15, -37 + i * 15, 6 + j * 8, 7 + j * 8, "gold", proud=2)
    jars(m, -42, 4, 0, 22, 3, 3, ("teal", "umbra_violet", "ochre", "red2", "ivory"))
    books(m, 8, 42, -4, 7, 22, 8, ("umbra_violet", "red2", "corv_navy", "gold2"))
    books(m, -42, -10, -4, 7, 36, 18, ("bark", "umbra_violet", "teal2", "red2"))
    m.ellipsoid((2, 0, 41), (4, 4, 5), "ivory")                                 # a phrenology head
    rod(m, 2, 0, 3, 36, 38, "ivory2")
    m.ellipsoid((18, 0, 41), (5, 5, 5), "teal_glow_dim")
    jars(m, 28, 42, 0, 36, 9, 2)
    for k in range(6):
        m.ellipsoid((-38 + k * 15, -5, 46), (3, 2, 4), ("leaf1", "leaf3", "ochre2")[k % 3])
    for k, x in enumerate((-34, -12, 12, 34)):
        rod(m, x, 0, 2.6, 50, 53 + (k * 3) % 5, "ivory")
        rod(m, x, 0, 1, 53 + (k * 3) % 5, 56 + (k * 3) % 5, "fire_yellow")
    return m


def orrery():
    """She times the bombing runs on it. Seven worlds, all to scale, one of
    them late."""
    m = model(152, 120, 60)
    gx, gy, gz = m._grid()
    rod(m, 0, 0, 20, 0, 5, "umbra_black2")
    rod(m, 0, 0, 14, 5, 9, "gold2")
    rod(m, 0, 0, 3, 9, 34, "brass")
    m.ellipsoid((0, 0, 38), (8, 8, 8), "fire_yellow")
    m.ellipsoid((0, 0, 38), (6, 6, 8.6), "gold")
    for k, (R, ang, z, s, c) in enumerate(((18, 40, 30, 2.6, "copper"), (27, 200, 28, 3.6, "teal"), (37, 310, 26, 4.2, "red"), (48, 120, 24, 6.5, "ochre"), (57, 235, 20, 5, "umbra_violet"))):
        q = np.abs(np.hypot(gx, gy * (57 / 50.0 if R > 50 else 1.0)) - R) < 0.9
        m.fill(q & (gz >= z - 9) & (gz < z - 8), "brass")
        t = np.radians(ang)
        x, y = R * np.cos(t), R * np.sin(t) * (50 / 57.0 if R > 50 else 1.0)
        line3(m, (0, 0, z - 8), (x, y, z - 8), "gold2", r=1)
        rod(m, x, y, 0.8, z - 8, z, "brass")
        m.ellipsoid((x, y, z), (s, s, s), c)
        if k == 3:
            m.fill((np.abs(np.hypot(gx - x, gy - y) - 10) < 1.4) & (np.abs(gz - z) < 0.8), "ivory2")
    for deg in (45, 135, 225, 315):
        t = np.radians(deg)
        line3(m, (0, 0, 4), (34 * np.cos(t), 30 * np.sin(t), 0), "umbra_black2", r=2)
    return m


def crystal_shop():
    """Lens grinding by day. By night, also lens grinding."""
    m = model(164, 34, 56)
    bench(m, -78, -10, 78, 12, 17, "war_gun2", "umbra_black", "umbra_black2")
    m.box(-78, 13, 20, 78, 15, 53, "umbra_black2")
    gx, gy, gz = m._grid()
    for k in range(6):
        x, R = -68 + k * 15, 6.4 - (k % 3)
        q = np.hypot(gx - x, gz - 40)
        m.fill((q < R) & (gy > 9) & (gy < 13), "gold2")
        m.fill((q < R - 1.6) & (gy > 8) & (gy < 13), ("cyan_dim", "helix_glow", "umbra_violet")[k % 3])
    toolwall(m, 20, 78, 12, 24, 52, "umbra_black", 13, ("umbra_violet", "gold2", "ivory2"))
    rod(m, -50, -1, 9, 17, 20, "gunmetal")                                      # the wheel
    rod(m, -50, -1, 7, 20, 21, "ter_conc2")
    m.ellipsoid((-46, -3, 23), (4, 4, 3), "helix_glow")
    for k, c in enumerate(("helix_glow", "umbra_violet", "neon_pink", "teal_glow_dim")):
        x = -24 + k * 12
        rod(m, x, 0, 4, 17, 19, "gold2")
        for z in range(9):
            rod(m, x, 0, 3 - z * 0.3, 19 + z, 20 + z, c)
    vice(m, 34, -3, 17, "umbra_violet")
    return m


# ================================================================ the Cormorant


def cormorant_deck():
    """Diamonds down the aisle to the stage; under the workshop boards, one
    trapdoor that everyone pretends not to see."""
    d, at, top = deck(SHAPES["cormorant"], "umbra_black2")
    bridge(d, at, "umbra_black2", "umbra_violet")
    h = at["hab"]
    a, b = np.floor(d.X * 1.4 + d.Y * 1.4), np.floor(d.X * 1.4 - d.Y * 1.4)
    d.put(h, "umbra_black")
    d.put(h & (np.mod(a + b, 2) == 0) & (np.mod(a, 2) == 0), "red2")
    d.put(h & (np.mod(a + b, 2) == 0) & (np.mod(a, 2) == 1), "ivory2")
    c = at["crew"]
    d.put(c, "corv_navy")
    for i in range(30):
        x, y = 1.4 + (i * 4.37) % 14.2, 11.5 + (i * 2.13) % 4.2
        q = np.abs(d.X - x) + np.abs(d.Y - y) + 1.6 * np.minimum(np.abs(d.X - x), np.abs(d.Y - y))
        d.put(c & (q < 0.17), ("gold", "ivory")[i % 2])
    w = at["workdeck"]
    d.planks(w, ("bark2", "umbra_black2", "bark2"), "umbra_black", 9, "x", 7)
    r, an = polar(d, 8.5, 20.3)
    d.put(w & (r < 2.9), "red2")
    d.put(w & (r < 2.9) & (np.mod(an, 20) < 10), "ivory2")
    d.put(w & (np.abs(r - 2.9) < 0.07), "gold2")
    d.put(w & (r < 2.1), "umbra_black2")
    t = d.area(13.2, 21.4, 14.8, 22.9)
    d.planks(t, ("bark", "bark2"), "umbra_black", 9, "y", 3)
    frame(d, 13.2, 21.4, 14.8, 22.9, 0.05, "gold2")
    d.put(np.hypot(d.X - 14.55, d.Y - 22.15) < 0.09, "gold")
    hold(d, at["cargo"], 24, 31, ((0, 25, 4, 4), (13, 25, 4, 4)), "umbra_black", "umbra_black2", "umbra_violet", 7)
    for i, (x, y) in enumerate(((6.7, 27.8), (8.5, 27.8), (10.3, 27.8))):       # pick a card
        q = d.area(x - 0.6, y - 0.95, x + 0.6, y + 0.95, 0.12)
        d.put(q, ("umbra_violet", "ivory", "umbra_violet")[i])
        frame(d, x - 0.53, y - 0.88, x + 0.53, y + 0.88, 0.04, "gold2", 0.1)
        if i == 1:
            u, v = (d.X - x) / 0.32, (y - d.Y) / 0.32
            d.put(q & (((np.hypot(np.abs(u) - 0.5, v - 0.35) < 0.56) & (v > 0.2)) | ((np.abs(u) < (v + 1.1) * 0.74) & (v <= 0.36))), "red")
    return d


def stage():
    """Curtain, footlights, the cabinet. She has never once told the crew how."""
    m = model(212, 66, 75)
    gx, gy, gz = m._grid()
    m.box(-100, -26, 0, 100, 30, 8, "bark")
    X, Y = K.xy(m)
    m.g[(np.abs(X) < 99) & (np.abs(Y - 2) < 27) & (np.floor(Y) % 8 == 0), 7] = M["bark2"]
    m.box(-100, -28, 6, 100, -26, 9, "gold2")
    fold = 24 + 2.4 * np.sin(gx * 0.55)
    m.fill((np.abs(gx) < 98) & (gy > fold) & (gy < fold + 3) & (gz > 8) & (gz < 64), "red2")
    m.fill((np.abs(gx) < 98) & (gy > fold) & (gy < fold + 3) & (gz > 8) & (gz < 64) & (np.sin(gx * 0.55) < -0.6), "red")
    for s in (-1, 1):
        q = (np.abs(gx - s * 86) < 13 - 7 * np.exp(-((gz - 34) / 9.0) ** 2)) & (np.abs(gy - 10 - 2 * np.sin(gx * 0.8)) < 2) & (gz > 8) & (gz < 64)
        m.fill(q, "red")
        m.fill(q & (np.abs(gz - 34) < 1.6), "gold")
        m.box(s * 97 - 3, 4, 0, s * 97 + 3, 30, 68, "gold2")
    scal = 65 - 7 * np.abs(np.sin(gx * 0.105))
    m.fill((np.abs(gx) < 98) & (gy > 5) & (gy < 9) & (gz > scal) & (gz < 70), "red")
    m.fill((np.abs(gx) < 98) & (gy > 4) & (gy < 9) & (gz > scal - 1.4) & (gz < scal), "gold")
    m.box(-101, 4, 68, 101, 12, 73, "gold2")
    for k in range(9):
        x = -80 + k * 20
        m.box(x - 4, -27, 8, x + 4, -22, 11, "gunmetal2")
        m.box(x - 3, -22, 9, x + 3, -21, 12, "lamp_amber")
    m.box(-34, -2, 8, -6, 18, 56, "umbra_violet")                               # the cabinet, swords and all
    m.box(-35, -3, 55, -5, 19, 59, "gold2")
    m.box(-35, -3, 8, -5, 19, 11, "gold2")
    front(m, -21, -20, 11, 55, "gold2")
    for z, y in ((24, -10), (34, -8), (45, -11)):
        line3(m, (-46, 6, z), (6, 6, z + 3), "steel", r=0.9)
        line3(m, (-50, 6, z), (-46, 6, z), "gold", r=1.8)
    for x, z in ((-27, 50), (-13, 38), (-27, 20)):
        front(m, x - 2, x + 2, z, z + 2, "gold")
        front(m, x - 1, x + 1, z - 2, z + 4, "gold")
    rod(m, 40, 4, 9, 8, 25, "umbra_black2")                                     # hat on a stand
    rod(m, 40, 4, 10, 25, 27, "red2")
    rod(m, 40, 4, 9, 27, 28, "umbra_black")
    rod(m, 40, 4, 5.6, 28, 38, "umbra_black")
    rod(m, 40, 4, 5.8, 29, 31, "red")
    for s in (-1, 1):
        m.ellipsoid((40 + s * 2, 4, 42), (1.5, 1.4, 5), "ivory")
    return m


def conjuring():
    """The table where everyone eats, and nobody keeps their watch."""
    m = model(116, 90, 34)
    rod(m, 0, 0, 28, 13, 15, "red2")
    rod(m, 0, 0, 26, 14, 15, "atlas_green2")
    rod(m, 0, 0, 5, 0, 13, "bark2")
    for k in range(7):
        t = np.radians(200 + k * 22)
        x, y = 15 * np.cos(t), 15 * np.sin(t)
        m.box(x - 3, y - 4, 15, x + 3, y + 4, 16, "ivory")
        m.box(x - 1, y - 1, 15.4, x + 1, y + 1, 16, ("red", "umbra_black")[k % 2])
    for k in range(3):
        rod(m, -8 + k * 9, 7, 3.4, 15, 21, "copper")
    m.ellipsoid((-14, -2, 17), (2, 2, 2), "red")
    plate(m, 18, 6, 15, "ochre")
    mug(m, -18, 10, 15, "umbra_violet")
    for x, y, f, c in ((-44, 0, 1, "umbra_violet"), (44, 0, 3, "umbra_violet"), (-16, -36, 2, "gold2"), (18, -36, 2, "gold2")):
        chair(m, x, y, c, f)
    return m


def trunks():
    """Trunks with labels from cities that say they never came."""
    m = model(96, 50, 44)
    for x0, y0, w, dp, z, h, c in ((-42, -14, 44, 30, 0, 18, "bark"), (6, -10, 36, 26, 0, 15, "corv_navy"), (-36, -10, 32, 22, 18, 14, "red2")):
        m.box(x0, y0, z, x0 + w, y0 + dp, z + h, c)
        for x in (x0, x0 + w - 3):
            m.box(x, y0 - 1, z, x + 3, y0 + dp, z + h + 1, "gold2")
        front(m, x0 + w // 2 - 2, x0 + w // 2 + 2, z + h - 7, z + h - 3, "gold", proud=1)
        for k in range(3):
            front(m, x0 + 6 + k * 9, x0 + 11 + k * 9, z + 3 + k, z + 7 + k, ("ivory", "teal", "ochre")[k], proud=1)
    for k in range(10):                                                       # the endless scarf
        m.ellipsoid((8 + k * 3.4, -8 - 6 * np.sin(k * 0.7), 16 - k * 1.4 if k < 6 else 6), (2.6, 2, 2), ("red", "gold", "teal", "neon_pink", "blue")[k % 5])
    rod(m, 24, 2, 6, 15, 16, "umbra_black")
    rod(m, 24, 2, 4, 16, 23, "umbra_black")
    return m


def sawbox():
    """Sawing the engineer in half. She has asked twice when it is her turn to
    hold the saw."""
    m = model(166, 66, 50)
    for s, x0 in ((-1, -72), (1, 8)):
        table(m, x0, -18, x0 + 64, 18, 15, "bark2", "gold2", "gold2", 1)
        m.box(x0 + 2, -14, 15, x0 + 62, 14, 34, "red2")
        m.box(x0 + 2, -15, 32, x0 + 62, 15, 35, "gold2")
        m.box(x0 + 5, -12, 34, x0 + 59, 12, 36, "red")
        for k in range(3):
            q = x0 + 15 + k * 17
            front(m, q - 3, q + 3, 20, 28, "gold", proud=0)
            front(m, q - 1, q + 1, 21, 27, "umbra_violet", proud=0)
    m.ellipsoid((-74, 0, 27), (5, 5, 5), "fabric_oat")
    m.ellipsoid((-76, 0, 30), (5, 5, 4), "rust2")
    for y in (-5, 5):
        m.box(72, y - 2, 20, 80, y + 3, 28, "umbra_black")
    gx, gy, gz = m._grid()
    m.box(-3, -26, 24, 3, 26, 44, "empty")
    m.fill((np.abs(gx) < 1) & (np.abs(gy) < 28) & (gz > 25) & (gz < 38), "steel")
    m.fill((np.abs(gx) < 1) & (np.abs(gy) < 28) & (gz > 23) & (gz < 26) & (np.floor(gy) % 4 < 2), "steel")
    for y in (-30, 27):
        m.box(-2, y, 26, 2, y + 3, 40, "wood_warm")
    return m


def tank():
    """The water escape. Two minutes and eleven seconds, once."""
    m = model(72, 72, 88)
    m.box(-26, -26, 0, 26, 26, 10, "umbra_black2")
    m.box(-28, -28, 8, 28, 28, 11, "gold2")
    m.box(-22, -22, 11, 22, 22, 62, "aqua")
    m.box(-20, -20, 58, 20, 20, 60, "liq_water")
    for x in (-24, 21):
        for y in (-24, 21):
            m.box(x, y, 11, x + 3, y + 3, 66, "gold2")
    for b in ((-25, -25, 64, 25, -21), (-25, 21, 64, 25, 25), (-25, -21, 64, -21, 21), (21, -21, 64, 25, 21)):
        m.box(b[0], b[1], 64, b[3], b[4], 68, "gold2")
    for k in range(9):
        m.ellipsoid((0, -23, 58 - k * 4), (1.6, 1.2, 2.4), ("steel", "gunmetal")[k % 2])
    m.box(-4, -25, 20, 4, -22, 27, "brass")
    line3(m, (28, 20, 0), (28, 20, 66), "steel2", r=1.2)
    for z in range(8, 64, 9):
        line3(m, (28, 12, z), (28, 20, z), "steel2", r=1)
    line3(m, (28, 12, 0), (28, 12, 66), "steel2", r=1.2)
    return m


def magic_shop():
    """False bottoms made while you wait. Forty locks, one hairpin."""
    m = model(192, 34, 58)
    bench(m, -92, -10, 92, 12, 17, "bark", "umbra_black", "umbra_black2")
    m.box(-92, 13, 20, 92, 15, 55, "umbra_violet")
    for k in range(12):
        x = -84 + k * 9
        z = 30 + (k % 2) * 13
        front(m, x - 2, x + 3, z, z + 5, ("brass", "steel", "gold")[k % 3], proud=2)
        front(m, x - 1, x - 1, z + 5, z + 8, "steel", proud=2)
        front(m, x + 2, x + 2, z + 5, z + 8, "steel", proud=2)
        front(m, x, x + 1, z + 1, z + 3, "umbra_black", proud=2)
    toolwall(m, 28, 92, 12, 24, 54, "umbra_black", 17, ("red", "gold2", "ivory2"))
    m.box(-80, -6, 17, -56, 6, 28, "corv_navy")                                  # a box in a box in a box
    m.box(-78, -4, 27, -58, 4, 29, "gold2")
    m.box(-75, -3, 28, -61, 3, 30, "umbra_black")
    for k in range(4):
        rod(m, -38 + k * 13, -1, 4.4, 17, 18, "steel")
        rod(m, -38 + k * 13, -1, 2.8, 17, 18.5, "bark")
    line3(m, (18, -5, 18), (38, -1, 18), "umbra_black", r=1)
    line3(m, (36, -1.4, 18), (40, -0.6, 18), "ivory", r=1.1)
    vice(m, 54, -3, 17, "umbra_violet")
    m.box(68, -6, 17, 86, 5, 19, "ivory")
    return m


def doves():
    """The only crew with a contract."""
    m = model(56, 48, 74)
    rod(m, 0, 0, 12, 0, 2, "gold2")
    rod(m, 0, 0, 1.8, 2, 26, "gold2")
    rod(m, 0, 0, 17, 26, 28, "gold2")
    gx, gy, gz = m._grid()
    r, a = np.hypot(gx, gy), np.degrees(np.arctan2(gy, gx))
    R = np.where(gz < 50, 16, 16 * np.sqrt(np.clip(1 - ((gz - 50) / 17.0) ** 2, 0, 1)))
    m.fill((np.abs(r - R) < 0.9) & (np.mod(a, 30) < 260.0 / np.maximum(R, 4) / 3) & (gz > 28) & (gz < 67), "gold2")
    m.fill((np.abs(r - 16) < 0.9) & (np.abs(gz - 50) < 1), "gold")
    rod(m, 0, 0, 2.4, 66, 70, "gold")
    line3(m, (-14, 0, 38), (14, 0, 38), "bark", r=0.8)
    for x, s in ((-6, 1), (6, -1)):
        m.ellipsoid((x, 0, 42), (3, 3, 3.4), "ivory")
        m.ellipsoid((x + s * 1.4, -1, 46), (2, 2, 2), "ivory")
        m.box(x + s * 3, -2, 45.6, x + s * 3 + 1, 0, 46.6, "ochre")
    return m


def ucot(cover, stripe, extra=None, fold=6):
    return lambda: cot(UMB, "umbra_black2", "ivory2", cover, stripe, extra, fold)


def wcot(fr, cover, stripe, extra=None, fold=6):
    return lambda: cot(WAR, fr, "ivory2", cover, stripe, extra, fold)


PIECES = {
    "warhammer": {"organ": organ, "refectory": refectory, "votives": votives, "shop": pipe_shop, "voicing": voicing, "bellows": bellows, "bell": bell,
                  "cot_a": wcot("bark", "war_red2", "gold2", None), "cot_b": wcot("bark", "olive2", "ivory2", book, 5)},
    "bombard": {"supper": fw_supper, "dragon": dragon, "rockets": rockets, "shop": fw_shop, "stars": stars, "wheel": cwheel, "mortars": mortars,
                "cot_a": wcot("umbra_black2", "red2", "gold2"), "cot_b": wcot("umbra_black2", "teal2", "ivory", book, 5), "cot_c": wcot("umbra_black2", "ochre", "red2", bear, 8)},
    "poleaxe": {"hearth": hearth, "logtable": logtable, "woodpile": woodpile, "shop": axes, "mill": sawmill, "canoe": canoe,
                "cot_a": wcot("bark", "red2", "umbra_black2"), "cot_b": wcot("bark", "atlas_green2", "ivory2", bear, 5), "cot_c": wcot("bark", "ochre2", "bark", book, 8)},
    "culverin": {"windmill": windmill, "bridge": pondbridge, "club": clubhouse, "volcano": volcano, "loop": loop, "shop": clubs, "borer": borer,
                 "cot_a": wcot("war_gun", "atlas_green2", "ivory"), "cot_b": wcot("war_gun", "red2", "ivory2", book, 5)},
    "nocturne": {"ball": ball, "zodiac": zodiac, "samovar": samovar, "cabinet": cabinet, "orrery": orrery, "shop": crystal_shop,
                 "cot_a": ucot("umbra_violet", "gold2"), "cot_b": ucot("corv_navy", "ivory2", book, 5)},
    "cormorant": {"stage": stage, "table": conjuring, "trunks": trunks, "sawbox": sawbox, "tank": tank, "shop": magic_shop, "doves": doves,
                  "cot_a": ucot("red2", "gold2"), "cot_b": ucot("umbra_violet", "ivory2", bear, 5)},
}
DECKS = {"warhammer": warhammer_deck, "bombard": bombard_deck, "poleaxe": poleaxe_deck, "culverin": culverin_deck, "nocturne": nocturne_deck, "cormorant": cormorant_deck}
