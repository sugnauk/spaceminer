"""Galaxy at Large: the hand-drawn decks of six large liners, explorers and
carriers (vx_sk_<ship>_*). Same rules as ship_decks_large.py; plans in
godot/src/stations/ship_decks_liners.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| sojourn | a grand hotel | desk, cart, borne, dining, buffet; shop, laundry, linen |
| albatross | a street of little houses | house_a to d, lamppost, fountain, cafe, clock; shop, halfbuilt, planks |
| condor | a cinema | screen, seats, popcorn, projector; shop, editing, miniature |
| seneschal | a fairground | carousel, fairorgan, hoopla, candy; shop, horse, dodgem |
| palatine | a billiards hall | billiards, cues, board, settle; shop, slate, cuelathe |
| paragon | an art gallery | paintings, mobile, plinths, viewing; shop, easel, bronze, canvases |
"""
from ship_decks_kit import (CRV, HAL, HLX, K, M, WAR, bear, bench, book, bridge, bush, chair, checks, cot, cushion, deck, frame, front, grain, hold, jars, line3, model, mug, np, plate, rod, rug, stool, table, toolwall, vice)

SHAPES = {
    "sojourn": (19, [("nose", 2, 6), ("bridge", 3, 6), ("hall", 5, 6), ("hab", 4, 2), ("hab", 7, 0), ("crew", 6, 5), ("workdeck", 6, 5), ("cargo", 5, 5)]),
    "albatross": (17, [("nose", 2, 4), ("bridge", 3, 4), ("garden", 4, 4), ("hall", 9, 5), ("hab", 7, 0), ("crew", 8, 5), ("workdeck", 6, 0), ("cargo", 7, 4)]),
    "condor": (17, [("nose", 2, 5), ("bridge", 3, 5), ("hab", 7, 0), ("workdeck", 6, 0), ("crew", 9, 6), ("cargo", 6, 0)]),
    "seneschal": (19, [("nose", 2, 6), ("bridge", 3, 6), ("hab", 8, 1), ("crew", 6, 0), ("workdeck", 9, 0), ("cargo", 9, 0), ("hall", 4, 7)]),
    "palatine": (17, [("nose", 2, 5), ("bridge", 3, 5), ("hab", 10, 4), ("crew", 6, 0), ("workdeck", 7, 0), ("cargo", 7, 0), ("hall", 7, 6)]),
    "paragon": (19, [("nose", 2, 5), ("bridge", 3, 5), ("hab", 8, 3), ("crew", 8, 0), ("workdeck", 10, 0), ("cargo", 10, 0)]),
}


def polar(d, x, y):
    return np.hypot(d.X - x, d.Y - y), np.degrees(np.arctan2(d.Y - y, d.X - x))


def herringbone(d, q, a, b, seam, k=5):
    u, v = d.u // k, d.v // k
    s = np.mod(u - v, 8)
    d.put(q, a)
    d.put(q & (s < 4), b)
    d.put(q & (((s == 0) & (d.u % k == 0)) | ((s == 4) & (d.v % k == 0))), seam)


# ================================================================ the Sojourn


def sojourn_deck():
    """Marble in the lobby, a carpet you could lose a shoe in."""
    d, at, top = deck(SHAPES["sojourn"], "ivory2")
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hall"]
    checks(d, h, "ivory2", "ivory", 16)
    r, a = polar(d, 9.5, 8.1)
    star = r < 1.5 * (0.55 + 0.45 * np.abs(np.mod(a, 45) - 22.5) / 22.5)
    d.put(h & (r < 1.65), "gold2")
    d.put(h & (r < 1.57), "ivory")
    d.put(h & star, "red2")
    d.put(h & star & (np.mod(a, 45) < 22.5), "gold2")
    for q, y0, y1 in ((at["hab"], 10, 14), (at["hab2"], 14, 21)):
        d.put(q, "red2")
        dx, dy = np.abs(np.mod(d.X + 0.5, 1.0) - 0.5), np.abs(np.mod(d.Y, 1.0) - 0.5)
        d.put(q & (np.abs(np.hypot(dx, dy) - 0.33) < 0.03), "gold2")
        d.put(q & (dx + dy < 0.1), "gold")
        d.put(q & (dx + dy > 0.86), "rust2")
    frame(d, 0.2, 14.2, 18.8, 20.8, 0.1, "gold2")
    par = d.area(7.4, 15.9, 11.6, 19.6, 0.3)                                    # a square to dance on
    herringbone(d, par, "wood_warm", "wood_warm2", "bark")
    frame(d, 7.4, 15.9, 11.6, 19.6, 0.1, "gold2", 0.3)
    c = at["crew"]
    d.put(c, "corv_navy")
    d.put(c & (np.mod(d.X, 0.75) < 0.06), "gold2")
    d.put(c & d.area(8.6, 21, 10.4, 27), "red2", 1)
    d.put(c & (np.abs(np.abs(d.X - 9.5) - 0.8) < 0.04), "gold")
    w = at["workdeck"]
    checks(d, w, "ivory2", "teal2", 10)
    hold(d, at["cargo"], 33, 38, ((5, 34, 3, 3), (11, 34, 3, 3)), "floor3", "dark", "gold2", 21)
    return d


def reception():
    """Reception. The bell works. So does the captain, nights."""
    m = model(104, 46, 74)
    m.box(-48, 12, 0, 48, 20, 70, "bark")
    m.box(-50, 10, 68, 50, 21, 72, "gold2")
    for i in range(9):
        for j in range(4):
            x, z = -42 + i * 9.6, 32 + j * 9
            front(m, x, x + 7, z, z + 7, "bark2")
            if (i * 5 + j * 3) % 4:
                front(m, x + 3, x + 3, z + 2, z + 5, "gold", proud=1)
                front(m, x + 2, x + 4, z + 1, z + 2, ("red", "ivory")[(i + j) % 2], proud=1)
    m.box(-46, -18, 0, 46, -4, 20, "wood_warm2")
    m.box(-48, -20, 20, 48, -3, 23, "bark")
    for k in range(6):
        front(m, -42 + k * 15, -32 + k * 15, 4, 16, "wood_warm", proud=1)
        front(m, -38 + k * 15, -36 + k * 15, 8, 12, "gold2", proud=2)
    m.box(-46, -21, 1, 46, -20, 3, "gold2")
    rod(m, -6, -13, 3, 23, 24, "gold2")
    m.ellipsoid((-6, -13, 25), (2.8, 2.8, 2.4), "gold")
    m.box(8, -16, 23, 28, -7, 25, "ivory")
    m.box(17, -16, 24, 18, -7, 25.6, "red2")
    rod(m, -34, -11, 3, 23, 25, "gold2")
    rod(m, -34, -11, 1, 25, 32, "gold2")
    m.ellipsoid((-34, -11, 34), (6, 4, 4), "atlas_green")
    rod(m, 38, -11, 3.4, 23, 29, "ivory")
    bush(m, ((38, -11, 33, 5),), 4, ("neon_pink", "red", "leaf2"))
    return m


def luggage():
    """A birdcage cart: hat boxes, a cello case, something with a customs
    seal nobody mentions."""
    m = model(68, 44, 62)
    m.box(-28, -16, 5, 28, 16, 8, "red2")
    m.box(-29, -17, 4, 29, 17, 6, "gold2")
    for x in (-24, 24):
        for y in (-13, 13):
            rod(m, x, y, 3, 0, 4, "umbra_black")
            rod(m, x, y, 1.2, 8, 48, "gold")
    for y in (-13, 13):
        for k in range(-24, 25, 2):
            m.ellipsoid((k, y, 48 + 8 * np.cos(k * np.pi / 50)), (1.6, 1.4, 1.4), "gold")
    line3(m, (0, -13, 56), (0, 13, 56), "gold", r=1.2)
    for b in ((-22, -10, 8, 0, 10, 19, "bark"), (-20, -8, 19, -2, 8, 28, "corv_navy"), (3, -11, 8, 22, 3, 22, "rust2"), (4, 5, 8, 20, 11, 34, "umbra_black")):
        m.box(*b)
        front(m, (b[0] + b[3]) / 2 - 2, (b[0] + b[3]) / 2 + 2, b[5] - 4, b[5] - 3, "gold", proud=1)
    rod(m, 12, -4, 7, 22, 28, "ivory")
    rod(m, 12, -4, 7.4, 26, 28, "neon_pink2")
    return m


def borne():
    """The round settee with a palm in the middle, for waiting on."""
    m = model(116, 112, 72)
    rod(m, 0, 0, 40, 0, 7, "bark2")
    rod(m, 0, 0, 40, 7, 12, "atlas_green2")
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    a = np.degrees(np.arctan2(gy, gx))
    m.fill((r < 40) & (np.mod(a, 60) < 60.0 / np.maximum(r, 5)) & (gz > 10) & (gz < 12), "bark2")
    m.fill((r < 20) & (gz < 25), "atlas_green")
    m.fill((r < 20) & (r > 17.6) & (gz > 24) & (gz < 27), "gold2")
    m.fill((r < 14) & (gz < 27) & (gz > 24), "ter_dirt2")
    line3(m, (0, 0, 24), (2, 1, 50), "bark", r=2.4)
    for k in range(10):
        t = np.radians(k * 36 + 9)
        p = (2, 1, 50)
        for j in range(1, 6):
            q = (2 + j * 5.4 * np.cos(t), 1 + j * 5.4 * np.sin(t), 52 + 6 * np.sin(j * 0.75) - j * 2.4)
            line3(m, p, q, ("leaf2", "leaf3", "leaf1")[k % 3], r=1.9 - j * 0.2)
            p = q
    return m


def dining(seed):
    """White cloth, too many forks."""
    def make():
        m = model(104, 96, 36)
        X, Y = K.xy(m)
        a = np.arctan2(Y, X)
        for z in range(3, 16):
            m.g[np.hypot(X, Y) < 22 + (16 - z) * 0.18 + 1.2 * np.cos(a * 9), z] = M["ivory" if z > 4 else "ivory2"]
        for k in range(4):
            t = np.radians(45 + k * 90)
            x, y = 13 * np.cos(t), 13 * np.sin(t)
            plate(m, x, y, 16, ("ochre", "rusty", "leaf3", "red2")[(k + seed) % 4], "gold2")
            rod(m, x * 0.5 + 4, y * 0.55, 1.4, 16, 21, "red2")
            chair(m, 36 * np.cos(t), 33 * np.sin(t), ("red2", "corv_navy")[seed % 2], (0, 0, 2, 2)[k], 11)
        rod(m, 0, 0, 2.6, 16, 18, "gold2")
        if seed % 2:
            for dx in (-3, 0, 3):
                rod(m, dx, 0, 0.9, 18, 25, "ivory")
                rod(m, dx, 0, 0.8, 25, 27, "fire_yellow")
            m.box(-4, -1, 18, 4, 1, 19, "gold")
        else:
            bush(m, ((0, 0, 23, 5),), 5, ("red", "neon_pink", "leaf2"))
        return m
    return make


def buffet():
    """Under every silver dome, the same stew."""
    m = model(156, 32, 44)
    m.box(-74, -8, 0, 74, 12, 17, "bark")
    m.box(-76, -10, 17, 76, 13, 19, "ivory")
    for k in range(7):
        front(m, -70 + k * 20.4, -54 + k * 20.4, 3, 14, "wood_warm2", proud=1)
        front(m, -63 + k * 20.4, -61 + k * 20.4, 8, 10, "gold", proud=2)
    for k, x in enumerate((-58, -30, -2)):
        rod(m, x, 0, 10, 19, 21, "steel")
        m.ellipsoid((x, 0, 21), (9, 8.4, 9), "ivory2")
        rod(m, x, 0, 1.6, 29, 32, "gold")
    for j in range(3):                                                        # the cake
        rod(m, 28, 1, 11 - j * 3, 20 + j * 5, 25 + j * 5, "ivory")
        rod(m, 28, 1, 11.3 - j * 3, 20 + j * 5, 21 + j * 5, "neon_pink")
    m.ellipsoid((28, 1, 36), (2, 2, 2), "red")

    for k, c in enumerate(("atlas_green2", "red2", "atlas_green2", "ochre2")):
        rod(m, 46 + k * 7, 3, 2.4, 19, 28, c)
        rod(m, 46 + k * 7, 3, 1, 28, 33, c)
    return m


def hotel_shop():
    """Bells, door knobs, silver, one hundred and four keys to forty doors."""
    m = model(136, 34, 58)
    bench(m, -64, -10, 64, 12, 17, "wood_warm2", "bark2", "red2")
    m.box(-64, 13, 20, 64, 15, 55, "red2")
    m.box(-65, 12, 54, 65, 15, 56, "gold2")
    for k in range(12):
        x = -58 + (k % 6) * 10
        z = 28 + (k // 6) * 13
        front(m, x, x, z, z + 7, ("gold", "steel")[k % 2], proud=2)
        front(m, x - 1, x + 2, z + 5, z + 9, ("gold", "steel")[k % 2], proud=2)
    toolwall(m, 6, 64, 12, 24, 53, "bark", 19, ("red2", "gold2", "ivory2"))
    for k in range(4):
        m.ellipsoid((-54 + k * 10, -2, 19), (3.6, 3.6, 4), "gold")
    vice(m, 40, -3, 17, "red2")
    m.box(-12, -7, 17, 6, 5, 18, "ivory")
    for k in range(5):
        line3(m, (-10 + k * 3.2, -5, 18.4), (-10 + k * 3.2, 3, 18.4), "steel", r=0.6)
    m.box(14, -4, 17, 26, 4, 22, "bark")
    return m


def laundry():
    """The drum: four hundred towels an hour, or one very clean engineer."""
    m = model(118, 70, 62)
    gx, gy, gz = m._grid()
    m.box(-52, -20, 0, 18, 28, 52, "ivory2")
    m.box(-54, -22, 50, 20, 29, 54, "gold2")
    r = np.hypot(gx + 17, gz - 25)
    m.fill((r < 21) & (gy > -24) & (gy < -18), "gold2")
    m.fill((r < 18) & (gy > -25) & (gy < -10), "empty")
    m.fill((r < 18) & (gy > -14) & (gy < -10), "teal2")
    m.fill((r < 17) & (gy > -14) & (gy < -10) & (gz < 25 + 3 * np.sin(gx * 0.5)), "liq_water")
    for k, c in enumerate(("ivory", "red2", "ivory", "corv_navy")):
        m.ellipsoid((-26 + k * 7, -15, 19 + (k % 2) * 7), (5, 3, 4), c)
    front(m, 6, 14, 40, 46, "lamp_amber")
    for z in (28, 34):
        front(m, 8, 12, z, z + 3, "red", proud=1)
    line3(m, (12, 20, 54), (12, 20, 61), "copper", r=3)
    m.box(26, -14, 4, 54, 14, 22, "fabric_oat2")                                 # the basket
    m.box(28, -12, 20, 52, 12, 23, "ivory")
    m.ellipsoid((36, 0, 23), (8, 9, 6), "ivory")
    m.ellipsoid((45, -3, 23), (7, 7, 5), "red2")
    for x in (29, 51):
        for y in (-11, 11):
            rod(m, x, y, 2.2, 0, 4, "dark")
    return m


def linen():
    """Folded to the thumb's width, all of it."""
    m = model(48, 100, 52)
    m.box(-18, -46, 0, 18, 46, 3, "bark2")
    for z in (3, 19, 35):
        m.box(-18, -46, z, 18, 46, z + 2, "wood_warm2")
        for k in range(6):
            y = -42 + k * 15
            c = ("ivory", "red2", "ivory", "teal2", "ivory", "corv_navy")[(k + z) % 6]
            for j in range(3):
                m.box(-15, y, z + 2 + j * 3, 14, y + 11, z + 4 + j * 3, c)
                m.box(-15, y, z + 4 + j * 3, 13, y + 11, z + 5 + j * 3, "ivory2")
    for y in (-46, 44):
        m.box(-18, y, 0, -15, y + 2, 50, "wood_warm2")
        m.box(15, y, 0, 18, y + 2, 50, "wood_warm2")
    return m


# ================================================================ the Albatross


def albatross_deck():
    """Cobbles down the middle, doorsteps scrubbed, a park at the top end and
    a square at the bottom."""
    d, at, top = deck(SHAPES["albatross"], "ter_conc2")
    n = grain(d, 81)
    bridge(d, at, "helix_white2", "hdeck3", "helix_cyan", "fan")

    def cobbles(q, a="ter_gravel", b="ter_conc", seam="hdeck"):
        row = np.floor(d.Y * 4)
        x = d.X * 4 + (row % 2) * 0.5
        d.put(q, a)
        d.put(q & (np.mod(np.floor(x) * 7 + row * 5, 6) < 2), b)
        d.put(q & (np.hypot(np.mod(x, 1) - 0.5, np.mod(d.Y * 4, 1) - 0.5) > 0.56), seam)

    g = at["garden"]
    d.put(g, "ter_grass1")
    d.put(g & (n > 0.7), "ter_grass2")
    path = np.abs(np.hypot((d.X - 8.5) / 1.5, d.Y - 7.0) - 1.2) < 0.26
    d.put(g & (path | (np.abs(d.X - 8.5) < 0.42) & (np.abs(d.Y - 7) > 1.2)), "ter_gravel")
    for i in range(50):
        x, y = 4.2 + (i * 3.17) % 8.6, 5.3 + (i * 1.31) % 3.5
        d.put(g & (np.hypot(d.X - x, d.Y - y) < 0.05) & ~path, ("neon_pink", "ivory", "gold")[i % 3], 1)
    h = at["hall"]
    d.put(h, "ter_conc2")
    d.plates(h, (6, 7, 10, 11), np.arange(9.5, 18, 0.5), "ter_conc")
    cobbles(h & (np.abs(d.X - 8.5) < 1.0))
    d.put(h & (np.abs(np.abs(d.X - 8.5) - 1.04) < 0.05), "ivory2", 1)
    q = at["hab"]
    cobbles(q)
    r, a = polar(d, 8.5, 21.6)
    d.put(q & (r < 2.2) & (r > 2.05), "ivory2")
    d.put(q & (r < 2.05), "ter_conc2")
    d.put(q & (r < 2.05) & (np.mod(a, 30) < 1.6 / np.maximum(r, 0.3)), "ter_conc")
    c = at["crew"]
    d.planks(c, ("wood_warm", "wood_warm2", "wood_warm"), "bark", 7, "y", 23)
    rug(d, 7.4, 26.6, 9.6, 32.2, "teal2", "ivory", 0.3, "ivory")
    w = at["workdeck"]
    d.planks(w, ("wood_warm2", "wood_warm"), "bark", 9, "x", 29)
    d.put(w & (np.hypot((d.X - 8.5) / 3.4, (d.Y - 36.6) / 1.4) < 1) & (n > 0.75), "ter_sand")
    hold(d, at["cargo"], 39, 46, ((4, 40, 3, 5), (10, 40, 3, 5)), "hdeck3", "hdeck", "helix_cyan", 25)
    return d


def house(wall, roof, trim, dr, seed):
    """Everyone aboard has a front door. What is behind it is their business."""
    def make():
        m = model(76, 78, 78)
        gx, gy, gz = m._grid()
        m.box(-29, -20, 0, 29, 34, 38, wall)
        m.box(-30, -21, 0, 30, 34, 3, "ter_conc2")
        h = 38 + (30 - np.abs(gx)) * 0.72
        m.fill((np.abs(gx) < 29) & (gy > -20) & (gy < 34) & (gz >= 38) & (gz < h), wall)
        rf = (np.abs(gx) < 33) & (gy > -25) & (gy < 35) & (gz >= h - 1) & (gz < h + 2.4)
        m.fill(rf, roof)
        m.fill(rf & (np.mod(np.floor(gy), 5) == 0), "bark2")
        m.fill((np.abs(gx) < 34) & (gy > -26) & (gy < -23) & (gz >= h - 3) & (gz < h + 2.4), trim)
        s = -1 if seed % 2 else 1
        front(m, s * 13 - 6, s * 13 + 6, 3, 23, trim, proud=1)
        front(m, s * 13 - 5, s * 13 + 5, 3, 22, dr, proud=1)
        front(m, s * 13 + 3, s * 13 + 3, 11, 12, "gold", proud=2)
        front(m, s * 13 - 2, s * 13 + 2, 16, 20, "lamp_amber", proud=1)
        for x, z in ((-s * 12, 10), (0, 42)):
            front(m, x - 8, x + 8, z - 1, z + 14, trim, proud=1)
            front(m, x - 6, x + 6, z + 1, z + 12, "lamp_amber", proud=1)
            front(m, x, x, z + 1, z + 12, trim, proud=1)
            front(m, x - 6, x + 6, z + 6, z + 6, trim, proud=1)
        x = -s * 12
        m.box(x - 9, -26, 6, x + 9, -21, 9, "bark")
        rnd = np.random.RandomState(seed)
        for k in range(8):
            m.ellipsoid((x - 7 + k * 2, -24, 10 + rnd.randint(2)), (1.6, 1.6, 1.6), ("neon_pink", "red", "gold", "leaf2", "leaf3")[rnd.randint(5)])
        m.box(s * 13 - 7, -28, 0, s * 13 + 7, -21, 2, "ter_conc2")
        m.box(-s * 20 - 4, 14, 50, -s * 20 + 4, 22, 68, "rust2")
        m.box(-s * 20 - 5, 13, 66, -s * 20 + 5, 23, 69, "ter_conc2")
        rod(m, -s * 20, 18, 2, 69, 72, "rusty")
        return m
    return make


def lamppost():
    m = model(24, 24, 72)
    rod(m, 0, 0, 4, 0, 4, "atlas_green2")
    rod(m, 0, 0, 1.6, 4, 54, "atlas_green2")
    rod(m, 0, 0, 3, 52, 54, "atlas_green2")
    rod(m, 0, 0, 4.4, 54, 63, "lamp_amber")
    rod(m, 0, 0, 5.6, 63, 65, "atlas_green2")
    rod(m, 0, 0, 3, 65, 68, "atlas_green2")
    line3(m, (-7, 0, 46), (7, 0, 46), "atlas_green2", r=0.9)
    return m


def fountain():
    """The square's fountain. Coins in it from every port but home."""
    m = model(116, 112, 58)
    for r, z0, z1, c in ((46, 0, 9, "ter_conc2"), (47, 8, 10, "ivory2")):
        rod(m, 0, 0, r, z0, z1, c)
    rod(m, 0, 0, 41, 5, 10, "empty")
    rod(m, 0, 0, 41, 0, 7, "liq_water")
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    m.fill((gz > 6) & (gz < 7) & ((np.abs(r - 18) < 0.8) | (np.abs(r - 30) < 0.8)), "ivory")
    rod(m, 0, 0, 6, 0, 26, "ivory2")
    for k in range(7):
        rod(m, 0, 0, 10 + k * 1.7, 22 + k, 23 + k, "ter_conc2")
    rod(m, 0, 0, 19, 28, 29, "liq_water")
    rod(m, 0, 0, 3, 28, 42, "ivory2")
    m.ellipsoid((0, 0, 46), (5, 5, 5), "copper")
    for k in range(8):
        t = np.radians(k * 45)
        for j in range(12):
            u = j / 11.0
            R = 19 + 12 * u
            m.ellipsoid((R * np.cos(t), R * np.sin(t), 29 + 5 * u - 27 * u * u), (1.1, 1.1, 1.4), "teal")
    for k in range(9):
        m.ellipsoid((36 * np.cos(k * 2.2), 35 * np.sin(k * 2.2), 7), (1.3, 1.3, 0.8), ("gold", "copper")[k % 2])
    return m


def cafe():
    """Two tables on the pavement under an awning; the galley is indoors."""
    m = model(140, 100, 64)
    gx, gy, gz = m._grid()
    for x in (-62, 60):
        rod(m, x, 34, 1.4, 0, 48, "ivory")
    z0 = 48 + (gy - 10) * 0.32
    q = (np.abs(gx) < 64) & (gy > 8) & (gy < 42) & (np.abs(gz - z0) < 1.3)
    m.fill(q, "ivory")
    m.fill(q & (np.mod(gx, 16) < 8), "teal2")
    m.fill((np.abs(gx) < 64) & (gy > 6) & (gy < 9) & (gz > 43 - 2.4 * np.abs(np.sin(gx * 0.2))) & (gz < 49), "teal2")
    for k, x in enumerate((-32, 32)):
        rod(m, x, -10, 15, 13, 15, "ivory2")
        rod(m, x, -10, 2, 0, 13, "gunmetal2")
        rod(m, x, -10, 7, 0, 1, "gunmetal2")
        mug(m, x - 6, -6, 15, "teal2")
        mug(m, x + 7, -13, 15, "red2")
        plate(m, x + 2, -3, 15, "ochre")
        chair(m, x - 24, -12, "ochre", 1)
        chair(m, x + 24, -12, "ochre", 3)
    return m


def clock():
    """The town clock. Always four minutes behind the bridge, on purpose."""
    m = model(44, 44, 116)
    m.box(-15, -15, 0, 15, 15, 8, "ter_conc2")
    m.box(-11, -11, 8, 11, 11, 70, "rust2")
    for z in range(10, 70, 5):
        front(m, -11, 11, z, z, "bark2")
    m.box(-14, -14, 68, 14, 14, 72, "ivory2")
    m.box(-13, -13, 72, 13, 13, 96, "rust2")
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gz - 84)
    f = (gy < -12) & (gy > -15)
    m.fill(f & (r < 11), "gold2")
    m.fill(f & (r < 9.4), "ivory")
    m.fill((gy < -13) & (gy > -16) & (np.abs(gx) < 0.8) & (gz > 83) & (gz < 92), "umbra_black")
    m.fill((gy < -13) & (gy > -16) & (np.abs(gz - 84 + gx * 0.4) < 0.8) & (gx > -6) & (gx < 1), "umbra_black")
    for k in range(16):
        m.box(-15 + k, -15 + k, 96 + k, 15 - k, 15 - k, 97 + k, "teal2")
    front(m, -4, 4, 8, 22, "bark")
    return m


def joiner_shop():
    """Doors, sashes, eleven colours of front door paint."""
    m = model(196, 34, 60)
    bench(m, -94, -10, 94, 12, 17, "wood_warm", "bark", "teal2")
    m.box(-94, 13, 20, 94, 15, 57, "wood_warm2")
    for k in range(5):                                                        # doors, leaning
        x = -90 + k * 15
        c = ("red2", "teal2", "ochre", "corv_navy", "atlas_green")[k]
        m.box(x, 9, 20, x + 12, 13, 52, c)
        for z in (23, 37):
            front(m, x + 2, x + 9, z, z + 10, "ivory2" if z == 37 else c, proud=1)
        front(m, x + 9, x + 10, 34, 36, "gold", proud=2)
    toolwall(m, -10, 50, 12, 24, 56, "bark", 23)
    jars(m, 54, 92, 10, 30, 4, 3, ("red", "teal", "ochre", "blue", "ivory", "atlas_green"))
    m.box(52, 6, 28, 94, 14, 30, "bark")
    vice(m, -64, -3, 17, "teal2")
    for k in range(3):
        m.box(-46 + k * 22, -6, 17, -28 + k * 22, 6, 19, "ivory")
        m.box(-43 + k * 22, -4, 17, -38 + k * 22, 4, 19.4, "teal")
        m.box(-36 + k * 22, -4, 17, -31 + k * 22, 4, 19.4, "teal")
    line3(m, (30, -4, 19), (58, -4, 19), "ochre", r=1.6)
    return m


def halfbuilt():
    """The next one. There is a cook joining at Halcyon."""
    m = model(120, 96, 84)
    m.box(-44, -34, 0, 44, 34, 5, "wood_warm2")
    X, Y = K.xy(m)
    m.g[(np.abs(X) < 44) & (np.abs(Y) < 34) & (np.floor(X) % 9 == 0), 4] = M["bark"]
    for x in (-42, -14, 14, 39):
        m.box(x, 30, 5, x + 3, 33, 44, "wood_warm")
        if x != -14:
            m.box(x, -33, 5, x + 3, -30, 44, "wood_warm")
    for y in (-12, 10):
        for x in (-42, 39):
            m.box(x, y, 5, x + 3, y + 3, 44, "wood_warm")
    for y in (-33, 30):
        m.box(-43, y, 42, 43, y + 3, 46, "wood_warm")
    for x in (-42, 39):
        m.box(x, -33, 42, x + 3, 33, 46, "wood_warm")
    for x in (-28, 0, 26):
        line3(m, (x, 31, 45), (x, 0, 70), "wood_warm", r=1.5)
        line3(m, (x, -31, 45), (x, 0, 70), "wood_warm", r=1.5)
    line3(m, (-32, 0, 71), (30, 0, 71), "bark", r=1.8)
    m.box(-41, 28, 5, -2, 30, 42, "ivory")                                      # boarded one side
    for z in range(8, 42, 5):
        front(m, -41, -3, z, z, "ivory2")
    m.box(18, -20, 5, 34, -8, 14, "blue2")
    line3(m, (50, -34, 0), (44, 0, 62), "ochre", r=1.3)
    line3(m, (58, -34, 0), (52, 0, 62), "ochre", r=1.3)
    for k in range(7):
        t = (k + 0.5) / 7.0
        line3(m, (50 - 6 * t, -34 + 34 * t, 62 * t), (58 - 6 * t, -34 + 34 * t, 62 * t), "steel", r=0.9)
    return m


def planks():
    m = model(40, 116, 28)
    for z in range(4):
        for k in range(4 - z % 2):
            x = -16 + k * 8 + (z % 2) * 4
            m.box(x, -54 + (k * 5 + z * 3) % 7, z * 6 + 2, x + 7, 48 + (k * 3 + z) % 8, z * 6 + 6, ("wood_warm", "wood_warm2", "ochre2")[(k + z) % 3])
        for y in (-36, 30):
            m.box(-18, y, z * 6, 18, y + 3, z * 6 + 2, "bark2")
    return m


# ================================================================ the Condor


def condor_deck():
    """Carpet the colour of the best seats, a beam of light painted down it."""
    d, at, top = deck(SHAPES["condor"], "hdeck2")
    bridge(d, at, "helix_white2", "hdeck3", "helix_cyan", "fan")
    h = at["hab"]
    d.put(h, "red2")
    dx, dy = np.abs(np.mod(d.X, 1) - 0.5), np.abs(np.mod(d.Y, 1) - 0.5)
    fan = np.hypot(np.mod(d.X, 1) - 0.5, np.mod(d.Y, 1))
    d.put(h & (np.mod(fan * 6, 2) < 0.35), "gold2")
    d.put(h & (dx + dy < 0.06), "gold")
    w = at["workdeck"]
    d.put(w, "hdeck")
    checks(d, w & (d.X < 8), "hdeck", "umbra_black2", 16)
    r, a = polar(d, 12.4, 15.4)
    d.put(w & (np.abs(r - 2.35) < 0.04) & (np.mod(a, 12) < 7), "ivory")
    d.put(w & (np.abs(d.X - 12.4) < 0.3) & (np.abs(d.Y - 17.5) < 0.04), "ochre")
    c = at["crew"]
    d.planks(c, ("wood_warm2", "bark"), "bark2", 8, "y", 33)
    rug(d, 7.7, 19.4, 9.3, 26.2, "umbra_black2", "gold2", 0.1)
    for k in range(5):                                                        # a red carpet, with stars in it
        x, y = 8.5, 20.4 + k * 1.2
        rr, aa = polar(d, x, y)
        s = rr < 0.36 * (0.45 + 0.55 * np.abs(np.mod(aa + 90, 72) - 36) / 36)
        d.put(c & s, "gold")
    hold(d, at["cargo"], 27, 33, ((0, 28, 4, 3), (13, 28, 4, 3)), "hdeck3", "hdeck", "helix_cyan", 35)
    ho = at["cargo"]                                                          # countdown leader
    r, a = polar(d, 8.5, 29.9)
    d.put(ho & (r < 1.75), "ivory2")
    d.put(ho & (r < 1.75) & (a > -90) & (a < 40), "hdeck3")
    d.put(ho & ((np.abs(r - 1.7) < 0.05) | (np.abs(r - 1.35) < 0.03)), "umbra_black2")
    d.put(ho & (r < 1.75) & ((np.abs(d.X - 8.5) < 0.03) | (np.abs(d.Y - 29.9) < 0.03)), "umbra_black2")
    d.text("4", 8.02, 29.24, 6, "umbra_black")
    return d


def screen():
    """Tonight: 'The Long Way Back to Callisto'. Tomorrow: the same."""
    m = model(206, 30, 77)
    gx, gy, gz = m._grid()
    m.box(-98, 6, 0, 98, 13, 16, "bark2")
    m.box(-80, 6, 16, 80, 9, 70, "umbra_black")
    q = (np.abs(gx) < 76) & (gy > 4) & (gy < 8) & (gz > 18) & (gz < 67)
    m.fill(q, "corv_navy")                                                    # a rising planet, a ship, two people
    m.fill(q & (gz < 44 + 5 * np.sin(gx * 0.05)), "umbra_violet")
    m.fill(q & (np.hypot(gx - 22, gz - 40) < 22), "neon_pink2")
    m.fill(q & (np.hypot(gx - 26, gz - 43) < 17), "fire_orange")
    m.fill(q & (np.hypot(gx - 29, gz - 45) < 11), "fire_yellow")
    m.fill(q & (gz < 30 + 4 * np.sin(gx * 0.09 + 1) + 3 * np.sin(gx * 0.23)), "umbra_black2")
    for x, h in ((-34, 19), (-26, 17)):
        m.fill(q & (np.abs(gx - x) < 3) & (gz > 26) & (gz < 26 + h), "umbra_black")
        m.fill(q & (np.hypot(gx - x, gz - 28 - h) < 3.6), "umbra_black")
    line = q & (np.abs(gz - 56 - (gx + 50) * 0.18) < 1.2) & (gx > -66) & (gx < -40)
    m.fill(line, "ivory")
    for k in range(24):
        x, z = -72 + (k * 37) % 144, 50 + (k * 13) % 16
        m.fill(q & (np.abs(gx - x) < 0.8) & (np.abs(gz - z) < 0.8), "ivory")
    fold = 1 + 1.6 * np.sin(gx * 0.7)
    for s in (-1, 1):
        m.fill((np.abs(gx - s * 86) < 13) & (gy > fold) & (gy < fold + 5) & (gz > 6) & (gz < 70), "red2")
        m.fill((np.abs(gx - s * 86) < 13) & (gy > fold) & (gy < fold + 2) & (gz > 6) & (gz < 70) & (np.sin(gx * 0.7) < -0.5), "red")
    m.box(-100, 1, 69, 100, 12, 74, "gold2")
    for k in range(20):
        front(m, -95 + k * 10, -93 + k * 10, 70, 72, "lamp_amber", proud=1)
    return m


def seats():
    """The stalls. Third from the left has the good spring."""
    m = model(202, 38, 30)
    for k in range(8):
        x = -84 + k * 24
        m.box(x - 9, -10, 3, x + 9, 6, 8, "bark2")
        cushion(m, x - 8, -8, x + 8, 9, 8, 12, "red", r=3)
        cushion(m, x - 9, -15, x + 9, -8, 5, 25, "red2", r=3)
        front(m, x - 1, x + 1, 19, 21, "gold", proud=1)
    for k in range(9):
        x = -96 + k * 24
        m.box(x - 2, -13, 0, x + 2, 8, 15, "bark")
        m.box(x - 2, -13, 15, x + 2, 8, 16, "gold2")
    return m


def popcorn():
    m = model(56, 40, 66)
    m.box(-18, -12, 9, 18, 12, 28, "red2")
    m.box(-19, -13, 27, 19, 13, 30, "gold2")
    for x in (-18, 16):
        for y in (-12, 10):
            m.box(x, y, 30, x + 2, y + 2, 52, "gold")
    m.box(-15, -9, 30, 15, 9, 39, "ivory")
    rnd = np.random.RandomState(2)
    for _ in range(40):
        m.ellipsoid((rnd.uniform(-14, 14), rnd.uniform(-8, 8), 39), (2, 2, 1.8), ("ivory", "ochre", "ivory")[rnd.randint(3)])
    rod(m, 4, 0, 5, 44, 50, "copper")
    for k in range(5):
        m.box(-20 + k, -14 + k, 52 + k, 20 - k, 14 - k, 53 + k, "red" if k % 2 else "ivory")
    m.cylinder((0, -15, 7), 7, 3, "y", "gunmetal2")
    m.cylinder((0, 12, 7), 7, 3, "y", "gunmetal2")
    front(m, -12, 12, 14, 22, "ivory", proud=1)
    front(m, -9, 9, 17, 19, "red", proud=1)
    line3(m, (18, 0, 24), (26, 0, 28), "gold", r=1)
    return m


def projector():
    """Older than the ship. Louder, too."""
    m = model(60, 80, 62)
    for s in (-1, 1):
        line3(m, (s * 14, -18, 0), (0, 0, 26), "gunmetal2", r=2)
    line3(m, (0, 22, 0), (0, 0, 26), "gunmetal2", r=2)
    m.box(-8, -22, 26, 8, 16, 42, "atlas_green2")
    m.cylinder((0, 16, 35), 5, 12, "y", "gunmetal")
    m.cylinder((0, 27, 35), 4, 2, "y", "helix_glow")
    m.box(-6, -34, 28, 6, -22, 40, "gunmetal2")
    gx, gy, gz = m._grid()
    for y, z in ((6, 51), (-16, 51)):
        r = np.hypot(gy - y, gz - z)
        m.fill((r < 10) & (np.abs(gx) < 3), "steel")
        m.fill((r < 8) & (r > 3) & (np.abs(gx) < 2), "umbra_black")
        m.fill((r < 2.4) & (np.abs(gx) < 4), "brass")
    front(m, -4, 4, 30, 33, "lamp_red")
    m.box(14, 6, 0, 26, 22, 4, "bark")
    for k in range(3):
        rod(m, 20, 14, 7, 4 + k * 3, 6 + k * 3, "steel")
    return m


def reel_shop():
    """Reels, splicers, a wall of tins. The one marked DO NOT is a wedding."""
    m = model(188, 34, 60)
    bench(m, -90, -10, 90, 12, 17, "steel2", "gunmetal2", "teal2")
    m.box(-90, 13, 20, 90, 15, 58, "umbra_black2")
    gx, gy, gz = m._grid()
    for k in range(9):
        x, z = -80 + (k % 5) * 17 + (k // 5) * 8, 33 + (k // 5) * 15
        r = np.hypot(gx - x, gz - z)
        a = np.degrees(np.arctan2(gz - z, gx - x))
        m.fill((r < 7.4) & (gy > 9) & (gy < 13), ("steel", "brass", "red2")[k % 3])
        m.fill((r < 5.6) & (r > 2.4) & (np.mod(a, 72) < 44) & (gy > 8) & (gy < 13), "umbra_black")
    toolwall(m, 10, 60, 12, 24, 56, "gunmetal2", 27, ("teal2", "ochre", "ivory2"))
    for z in range(8):
        rod(m, 72 + (z % 2), 4, 9, 18 + z * 4, 21 + z * 4, ("steel", "brass", "steel2", "red2")[z % 4])
    for k in range(2):
        rod(m, -66 + k * 34, -1, 7.4, 18, 20, "steel")
        rod(m, -66 + k * 34, -1, 5, 20, 21, "umbra_black")
    m.box(-56, -4, 17, -42, 3, 25, "atlas_green2")
    front(m, -53, -45, 19, 23, "helix_glow", proud=1)
    line3(m, (-60, -6, 19), (-38, -6, 19), "bark2", r=0.6)
    vice(m, 24, -3, 17, "teal2")
    m.box(-14, -6, 17, 6, 4, 18, "ivory")
    return m


def editing():
    """The cutting table: four plates, one small bright window, opinions."""
    m = model(130, 62, 50)
    table(m, -58, -22, 58, 20, 16, "gunmetal", "gunmetal2", "steel", 1)
    for x in (-42, -18, 18, 42):
        rod(m, x, -7, 10, 16, 18, "steel")
        rod(m, x, -7, 7.4, 18, 20, "umbra_black2")
        rod(m, x, -7, 2, 20, 22, "brass")
    m.box(-17, 4, 16, 17, 16, 46, "bark2")
    front(m, -14, 14, 25, 43, "umbra_violet")
    front(m, -14, 14, 25, 31, "umbra_black2")
    front(m, 1, 9, 33, 40, "fire_orange")
    front(m, -9, -6, 28, 37, "umbra_black")
    line3(m, (-42, -15, 17), (42, -15, 17), "bark", r=0.6)
    for k in range(5):
        line3(m, (30 + k * 5, 16, 40), (31 + k * 5, 15, 17), ("bark", "umbra_black2")[k % 2], r=0.6)
    m.box(28, 14, 40, 54, 17, 42, "wood_warm")
    return m


def miniature():
    """A moon two metres across, a ship on a wire, and a very patient camera.
    Half the survey footage in the archive was shot here."""
    m = model(150, 124, 78)
    gx, gy, gz = m._grid()
    table(m, -56, -12, 56, 50, 12, "wood_warm2", "bark2", None, 1)
    z0 = 14 + 4 * np.sin(gx * 0.09) * np.cos(gy * 0.11) + 2 * np.sin(gx * 0.24 + gy * 0.13)
    for x, y, r in ((-28, 20, 13), (18, 34, 10), (30, 8, 7), (-6, 2, 6)):
        q = np.hypot(gx - x, gy - y)
        z0 = z0 - 5 * np.clip(1 - (q / r) ** 2, 0, 1) + 3.4 * np.exp(-((q - r) / 2.0) ** 2)
    b = (np.abs(gx) < 55) & (gy > -11) & (gy < 49)
    m.fill(b & (gz < z0 + 1) & (gz > 10), "ter_conc2")
    m.fill(b & (gz < z0 + 1) & (gz > z0 - 1) & (np.random.RandomState(4).rand(m.sx, m.sy)[:, :, None] > 0.7), "ivory2")
    m.box(-62, 49, 0, 62, 52, 66, "umbra_black")
    for k in range(40):
        x, z = -58 + (k * 47) % 116, 22 + (k * 19) % 42
        front(m, x, x, z, z, "ivory")
    m.fill((gy > 47) & (gy < 50) & (np.hypot(gx - 34, gz - 50) < 8), "teal")
    for x in (-58, 58):
        rod(m, x, 44, 1.4, 0, 74, "steel2")
    line3(m, (-58, 44, 73), (58, 44, 73), "steel2", r=1)
    line3(m, (-6, 26, 73), (-6, 26, 42), "steel", r=0.5)
    m.box(-18, 23, 36, 6, 29, 40, "ivory2")
    m.box(-10, 17, 37, -4, 35, 39, "red2")
    m.box(6, 24, 37, 10, 28, 39, "helix_glow")
    for s in (-1, 0, 1):
        line3(m, (-6 + s * 14, -46 + abs(s) * -4, 0), (-6, -40, 30), "wood_warm", r=1.4)
    m.box(-13, -48, 30, 1, -32, 42, "umbra_black")
    m.cylinder((-6, -32, 36), 4, 7, "y", "gunmetal")
    for y in (-46, -36):
        m.cylinder((-9, y, 48), 6, 6, "x", "umbra_black2")
    rod(m, 50, -36, 6, 0, 2, "gunmetal2")
    rod(m, 50, -36, 1.3, 2, 50, "steel2")
    m.box(42, -38, 48, 56, -28, 60, "gunmetal2")
    m.box(43, -28, 49, 55, -27, 59, "lamp_amber")
    return m


# ================================================================ the Seneschal


def seneschal_deck():
    """Trampled grass, sawdust, painted boards, a ticket under every foot."""
    d, at, top = deck(SHAPES["seneschal"], "wood_warm2")
    n = grain(d, 101)
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hab"]
    d.put(h, "ter_grass1")
    d.put(h & (n > 0.7), "ter_grass2")
    r, a = polar(d, 9.5, 9.3)
    tr = (r < 3.3 + 0.3 * np.sin(np.radians(a * 5))) | (np.abs(d.X - 9.5 + 1.0 * np.sin(d.Y)) < 0.9) | (np.abs(d.Y - 11.8 + 0.3 * np.sin(d.X)) < 0.6)
    d.put(h & tr, "ter_sand")
    d.put(h & tr & (n > 0.75), "ter_dirt2")
    d.put(h & (r < 2.75), "corv_navy")
    d.put(h & (r < 2.75) & (r > 2.6), "gold2")
    for i in range(36):
        x, y = 1.4 + (i * 4.91) % 16.2, 5.6 + (i * 2.17) % 7.0
        d.put(h & d.area(x, y, x + 0.13, y + 0.07), ("neon_pink", "ivory", "gold", "teal")[i % 4], 1)
    c = at["crew"]
    st = np.floor((d.X + 0.5) * 1.0) % 2 == 0
    d.put(c, "ivory2")
    d.put(c & st, "red2")
    d.put(c & d.area(7.4, 13.8, 11.6, 18.4, 0.4), "corv_navy", 1)
    frame(d, 7.55, 13.95, 11.45, 18.25, 0.09, "gold2", 0.3)
    w = at["workdeck"]
    d.planks(w, ("wood_warm2", "bark", "wood_warm2"), "bark2", 10, "x", 39)
    for i in range(70):
        x, y = 4.5 + (i * 2.93) % 9.5, 21.5 + (i * 1.71) % 5.4
        d.put(w & (np.hypot(d.X - x, d.Y - y) < 0.04 + (i % 4) * 0.02), ("red", "gold", "teal", "ivory", "corv_navy", "neon_pink")[i % 6])
    hold(d, at["cargo"], 28, 37, ((0, 29, 5, 5), (14, 29, 5, 5)), "floor3", "dark", "corv_gold2", 45)
    d.put(at["hall"], "corv_navy")
    d.put(at["hall"] & (np.mod(d.Y, 1.0) < 0.5) & (np.abs(d.X - 9.5) < 1.6), "ivory2")
    d.put(at["hall"] & (np.mod(d.Y, 1.0) >= 0.5) & (np.abs(d.X - 9.5) < 1.6), "red2")
    return d


def pony(m, x, y, z, ang, coat, saddle, k=1.0, pole=None):
    """A carousel horse, mid leap."""
    c, s = np.cos(ang), np.sin(ang)

    def P(u, v, w):
        return (x + (u * c - v * s) * k, y + (u * s + v * c) * k, z + w * k)

    for u in range(-7, 8):
        m.ellipsoid(P(u, 0, 14 + abs(u) * 0.05), (2.6 * k, 2.6 * k, (3.8 - abs(u) * 0.08) * k), coat)
    line3(m, P(6, 0, 15), P(11, 0, 23), coat, r=2.4 * k)
    line3(m, P(11, 0, 23), P(16, 0, 20), coat, r=1.8 * k)
    for t in range(6):
        m.ellipsoid(P(5 + t * 1.1, 0, 18.5 + t * 1.5), (1.4 * k, 1.1 * k, 1.8 * k), "gold")
    line3(m, P(-7, 0, 16), P(-14, 0, 9), "gold", r=1.6 * k)
    for u, du in ((5, 6), (-5, -6)):
        for v in (-2, 2):
            line3(m, P(u, v, 11), P(u + du * (0.7 if v > 0 else 1.0), v, 4 + (v > 0) * 2), coat, r=1.2 * k)
    m.ellipsoid(P(-0.5, 0, 17), (4 * k, 3.4 * k, 1.9 * k), saddle)
    if pole:
        rod(m, x, y, 1, 0, pole, "gold")


def carousel():
    """Eight horses, one missing. The missing one is downstairs being
    repainted."""
    m = model(188, 184, 84)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy)
    a = np.degrees(np.arctan2(gy, gx))
    m.fill((r < 84) & (gz < 5), "red2")
    m.fill((r < 84) & (gz > 4) & (gz < 6), "wood_warm")
    m.fill((r < 84) & (gz > 4) & (gz < 6) & (np.mod(a, 15) < 40.0 / np.maximum(r, 20)), "wood_warm2")
    m.fill((r > 81) & (r < 85) & (gz < 7), "gold2")
    m.fill((r < 25) & (gz < 46), "ivory")
    seg = np.mod(np.floor(np.mod(a, 360) / 30), 2)
    m.fill((r < 25) & (r > 21) & (gz > 8) & (gz < 44) & (seg == 0), "corv_navy")
    m.fill((r < 26) & (np.mod(a, 30) < 5) & (gz > 6) & (gz < 46), "gold")
    m.fill((r < 25.6) & (r > 24) & (np.abs(gz - 27) < 7) & (np.abs(np.mod(a, 30) - 17) < 8), "helix_glow")
    for z in range(22):                                                       # the crown, small enough to see past
        R = 34 - z * 1.45
        q = (r < R) & (gz >= 46 + z) & (gz < 47 + z)
        m.fill(q & (seg == 0), "red")
        m.fill(q & (seg == 1), "ivory")
    m.fill((r < 37) & (r > 31) & (gz > 41 - 3 * np.abs(np.sin(np.radians(a * 6)))) & (gz < 47), "gold2")
    rod(m, 0, 0, 2, 68, 76, "gold")
    m.ellipsoid((0, 0, 78), (4, 4, 4), "gold")
    for k in range(12):
        t = np.radians(k * 30)
        m.ellipsoid((37 * np.cos(t), 37 * np.sin(t), 45), (1.6, 1.6, 1.6), "lamp_amber")
    coats = ("ivory", "umbra_black2", "ivory", "ochre2", "teal2", "ivory", "neon_pink2")
    for k in range(8):
        t = np.radians(k * 45 + 10)
        x, y = 59 * np.cos(t), 59 * np.sin(t)
        if k == 6:
            rod(m, x, y, 1, 5, 44, "gold")
            continue
        pony(m, x, y, 9 + (k % 3) * 3, t + np.pi / 2, coats[k % 7], ("red", "corv_navy", "red", "teal")[k % 4], 1.25, 46)
    for k in range(4):
        t = np.radians(k * 90 + 32)
        line3(m, (33 * np.cos(t), 33 * np.sin(t), 45), (59 * np.cos(t - 0.38), 59 * np.sin(t - 0.38), 45), "gold2", r=0.9)
    return m


def fairorgan():
    """Runs off punched cards and spite. Knows nine tunes."""
    m = model(150, 36, 80)
    m.box(-68, -4, 0, 68, 14, 60, "ivory2")
    m.box(-70, -6, 0, 70, 14, 12, "corv_navy")
    m.box(-70, -6, 12, 70, 14, 15, "gold2")
    for k in range(17):
        x = -56 + k * 7
        h = 28 + abs(k - 8) * 2
        rod(m, x, -4, 2.6, 15, 15 + h, ("gold", "brass")[k % 2])
        front(m, x - 1, x + 1, 19, 21, "umbra_black", proud=0)
    gx, gy, gz = m._grid()
    m.fill((np.abs(gx) < 70) & (gy > -6) & (gy < 14) & (gz >= 58) & (gz < 62 + 12 * np.cos(gx * 0.022) ** 2 + 2 * np.sin(gx * 0.4)), "red2")
    m.fill((np.abs(gx) < 70) & (gy > -7) & (gy < -4) & (np.abs(gz - 61) < 1.4), "gold")
    m.fill((np.hypot(gx, gz - 67) < 6) & (gy > -8) & (gy < 0), "gold")
    for s in (-1, 1):
        m.box(s * 64 - 5, -9, 15, s * 64 + 5, 4, 54, "teal2")
        m.box(s * 64 - 6, -10, 52, s * 64 + 6, 5, 55, "gold2")
        m.cylinder((s * 44, -10, 7), 7, 4, "y", "ivory")
        m.cylinder((s * 44, -11, 7), 5, 2, "y", "red2")
    for k in range(13):
        m.ellipsoid((-60 + k * 10, -7, 57), (1.3, 1.3, 1.3), "lamp_amber")
    return m


def hoopla():
    """Three hoops a credit. The good prize is glued down."""
    m = model(136, 100, 72)
    gx, gy, gz = m._grid()
    for x in (-52, 50):
        for y in (-28, 28):
            m.box(x, y, 0, x + 2, y + 2, 50, "ivory")
    m.box(-52, -30, 0, 52, -22, 16, "teal2")
    m.box(-54, -32, 16, 54, -20, 18, "ivory")
    for k in range(9):
        front(m, -50 + k * 12, -45 + k * 12, 1, 15, "ivory", proud=0)
    z0 = 52 + (gy + 0) * 0.22
    q = (np.abs(gx) < 56) & (gy > 10) & (gy < 34) & (np.abs(gz - z0) < 1.4)
    m.fill(q, "ivory")
    m.fill(q & (np.mod(gx, 14) < 7), "teal")
    m.fill((np.abs(gx) < 56) & (gy > 8) & (gy < 11) & (gz > 48 - 3 * np.abs(np.sin(gx * 0.22))) & (gz < 56), "teal2")
    for i in range(3):
        m.box(-46, -4 + i * 11, 0, 46, 5 + i * 11, 8 + i * 6, ("red2", "ivory2", "red2")[i])
        for k in range(6):
            x, y, z = -39 + k * 15.6, i * 11, 8 + i * 6
            j = (k * 5 + i * 2) % 5
            if j == 0:
                bear2 = ("bark", "neon_pink", "teal2")[i]
                m.ellipsoid((x, y, z + 4), (3.6, 3, 4), bear2)
                m.ellipsoid((x, y, z + 10), (3, 2.8, 2.8), bear2)
            elif j == 1:
                rod(m, x, y, 3.4, z, z + 7, "teal")
                m.ellipsoid((x, y, z + 3), (1.6, 1.2, 1.2), "fire_orange")
            elif j == 2:
                rod(m, x, y, 2, z, z + 10, "gold")
            elif j == 3:
                m.box(x - 3, y - 2, z, x + 3, y + 2, z + 8, "corv_navy")
            else:
                m.ellipsoid((x, y, z + 4), (4, 4, 4), ("red", "ivory")[i % 2])
    for k in range(3):
        r = np.hypot(gx + 30 - k * 26, gy + 26)
        m.fill((np.abs(r - 4) < 1) & (gz > 17) & (gz < 20), ("red", "ochre", "red")[k])
    return m


def candy():
    m = model(64, 46, 66)
    m.box(-24, -14, 8, 24, 14, 24, "neon_pink2")
    m.box(-26, -16, 23, 26, 16, 26, "ivory")
    for x in (-15, 15):
        m.cylinder((x, -17, 8), 8, 4, "y", "gold2")
        m.cylinder((x, -18, 8), 2, 2, "y", "red2")
    rod(m, -9, 0, 10, 26, 32, "steel")
    rod(m, -9, 0, 8, 29, 33, "empty")
    m.ellipsoid((-9, 0, 31), (6, 6, 3), "neon_pink")
    for k, c in enumerate(("neon_pink", "teal", "ivory")):
        x = 6 + k * 7
        rod(m, x, 5, 0.8, 26, 34, "wood_warm")
        m.ellipsoid((x, 5, 40), (4.4, 4.4, 6), c)
    for x in (-23, 23):
        rod(m, x, 12, 1, 26, 56, "gold")
    gx, gy, gz = m._grid()
    q = (np.abs(gx) < 28) & (gy > 6) & (gy < 18) & (np.abs(gz - 57) < 1.4)
    m.fill(q, "ivory")
    m.fill(q & (np.mod(gx, 10) < 5), "neon_pink")
    return m


def fair_shop():
    """Eighty years of gold leaf and other people's horses."""
    m = model(200, 34, 60)
    bench(m, -96, -10, 96, 12, 17, "wood_warm2", "corv_navy", "red2")
    m.box(-96, 13, 20, 96, 15, 58, "corv_navy")
    jars(m, -92, -20, 10, 34, 6, 3, ("red", "teal", "gold", "blue", "ivory", "neon_pink", "atlas_green"))
    jars(m, -92, -20, 10, 47, 7, 3, ("gold", "red", "ivory", "teal", "umbra_violet"))
    for z in (32, 45):
        m.box(-94, 6, z, -18, 14, z + 2, "bark")
    toolwall(m, 34, 96, 12, 24, 56, "bark", 29, ("red2", "gold2", "teal2"))
    for k, c in enumerate(("ivory", "umbra_black2", "ochre2")):                 # heads off, drying
        x = -8 + k * 14
        m.box(x - 5, 11, 26, x + 5, 14, 46, "wood_warm2")
        line3(m, (x, 9, 30), (x, 5, 42), c, r=3)
        line3(m, (x, 5, 42), (x, -1, 38), c, r=2.2)
        for t in range(4):
            m.ellipsoid((x, 9 - t, 35 + t * 3), (1.2, 1.4, 1.8), "gold")
    for k in range(5):
        rod(m, -84 + k * 11, -2, 4, 17, 21, "steel")
        rod(m, -84 + k * 11, -2, 3, 20, 21, ("red", "gold", "teal", "ivory", "corv_navy")[k])
        line3(m, (-84 + k * 11, -2, 20), (-81 + k * 11, 2, 28), "wood_warm", r=0.6)
    m.box(-20, -7, 17, 6, 5, 18, "gold")
    vice(m, 60, -3, 17, "red2")
    return m


def horse():
    """Number seven. She has been grey, bay, and for one bad week, plaid."""
    m = model(130, 66, 100)
    m.box(-44, -22, 0, 44, 22, 3, "fabric_oat2")
    for x, y, c in ((-30, -14, "red"), (20, 12, "gold"), (34, -10, "teal"), (-8, 15, "ivory")):
        X, Y = K.xy(m)
        m.g[np.hypot((X - x) / 1.4, Y - y) < 3.4, 2] = M[c]
    for x in (-26, 26):
        m.box(x - 2, -16, 3, x + 2, 16, 7, "wood_warm")
    rod(m, 0, 0, 4, 3, 38, "wood_warm")
    pony(m, 0, 0, 7, 0.0, "ivory", "red", 2.9)
    line3(m, (-4, 0, 10), (-4, 0, 96), "gold", r=1.8)
    m.ellipsoid((-21, -7, 48), (7, 2, 8), "ivory2")
    for k in range(3):
        m.ellipsoid((14 + k * 5, -8, 46 + k * 4), (2.4, 1.6, 2.4), ("red", "gold", "teal")[k])
    for k, c in enumerate(("red2", "gold2", "teal2")):
        rod(m, 36 + k * 9, -26 + (k % 2) * 5, 3.6, 0, 6, "steel")
        rod(m, 36 + k * 9, -26 + (k % 2) * 5, 2.8, 5, 6, c)
    return m


def dodgem(c="red2", c2="gold"):
    def make():
        m = model(64, 84, 66)
        gx, gy, gz = m._grid()
        e = np.hypot(gx / 25.0, gy / 36.0)
        m.fill((e < 1) & (gz > 2) & (gz < 9), "umbra_black")
        m.fill((e < 0.92) & (gz > 2) & (gz < 20 - 5 * (gy / 36.0) ** 2), c)
        m.fill((e < 0.92) & (np.abs(gx) < 4) & (gz > 2) & (gz < 20.5 - 5 * (gy / 36.0) ** 2), c2)
        m.fill((np.abs(gx) < 15) & (gy > -20) & (gy < 8) & (gz > 9), "empty")
        m.box(-14, -20, 9, 14, -12, 24, "ivory2")
        m.box(-14, -12, 9, 14, -2, 12, "ivory2")
        m.cylinder((0, 5, 18), 5, 2, "y", "umbra_black2")
        for x in (-13, 13):
            m.ellipsoid((x, 29, 11), (3.6, 3, 3), "lamp_amber")
        line3(m, (0, -30, 12), (0, -30, 62), "steel", r=1)
        m.box(-6, -34, 61, 6, -26, 63, "copper")
        return m
    return make


# ================================================================ the Palatine


def palatine_deck():
    """Dark boards, two pools of green light."""
    d, at, top = deck(SHAPES["palatine"], "bark2")
    n = grain(d, 111)
    bridge(d, at, "bark", "bark2", None, "boards")
    h = at["hab"]
    herringbone(d, h, "bark", "wood_warm2", "bark2")
    for x in (6.35, 10.65):
        rug(d, x - 1.75, 7.3, x + 1.75, 13.2, "corv_navy", "corv_gold2", 0.1, "ivory2")
    c = at["crew"]
    d.put(c, "atlas_green2")
    dx, dy = np.abs(np.mod(d.X, 0.8) - 0.4), np.abs(np.mod(d.Y, 0.8) - 0.4)
    d.put(c & (np.abs(dx + dy - 0.34) < 0.025), "corv_gold2")
    d.put(c & (dx + dy < 0.06), "ivory2")
    w = at["workdeck"]
    d.planks(w, ("wood_warm2", "wood_warm"), "bark", 9, "x", 49)
    d.put(w & (np.hypot((d.X - 7.6) / 3.2, (d.Y - 25.2) / 1.6) < 1) & (n > 0.8), "ivory2")
    hold(d, at["cargo"], 28, 35, ((0, 29, 4, 4), (13, 29, 4, 4)), "floor3", "dark", "corv_gold2", 55)
    ho = at["cargo"]
    cols = ("ochre", "blue2", "red2", "umbra_violet", "rust2", "atlas_green2")   # racked, on the floor
    k = 0
    for i in range(3):
        for j in range(i + 1):
            x, y = 8.5 + (j - i / 2.0) * 1.0, 30.2 + i * 0.88
            q = np.hypot(d.X - x, d.Y - y)
            d.put(ho & (q < 0.45), cols[k])
            d.put(ho & (q < 0.2), "ivory")
            k += 1
    hl = at["hall"]
    herringbone(d, hl, "bark", "wood_warm2", "bark2")
    rug(d, 7.4, 35.6, 9.6, 41.4, "corv_navy", "corv_gold2", 0.1, "ivory2")
    return d


def billiards(seed):
    """Slate from a dead moon, cloth from Halcyon, a lean to the left."""
    def make():
        m = model(84, 156, 30)
        for x in (-29, 24):
            for y in (-62, -3, 57):
                m.box(x, y, 0, x + 5, y + 5, 12, "bark2")
        m.box(-34, -70, 11, 34, 70, 17, "bark")
        m.box(-34, -70, 16, 34, 70, 19, "wood_warm2")
        m.box(-28, -64, 16, 28, 64, 19, "atlas_green")
        m.box(-28, -64, 17, 28, 64, 19, "empty")
        X, Y = K.xy(m)
        for x in (-28, 28):
            for y in (-64, 0, 64):
                rod(m, x, y, 4, 14, 19, "umbra_black")
        for y in (-40, 40):
            m.g[(np.abs(X) < 34) & (np.abs(X) > 31) & (np.abs(Y - y) < 1), 18] = M["ivory"]
            m.g[(np.abs(X) < 34) & (np.abs(X) > 31) & (np.abs(Y + y / 2) < 1), 18] = M["ivory"]
        m.g[(np.abs(Y + 32) < 0.7) & (np.abs(X) < 28), 16] = M["ivory2"]
        cols = ("red", "ochre", "blue", "umbra_violet", "fire_orange", "atlas_green2", "rust2", "umbra_black", "red2", "teal")
        rnd = np.random.RandomState(seed)
        if seed % 2:
            k = 0
            for i in range(4):
                for j in range(i + 1):
                    m.ellipsoid(((j - i / 2.0) * 4.4, 30 + i * 4, 19), (2.2, 2.2, 2.2), cols[k])
                    k += 1
            m.ellipsoid((1, -36, 19), (2.2, 2.2, 2.2), "ivory")
            line3(m, (2, -42, 20), (8, -76, 25), "wood_warm", r=0.9)
        else:
            for k in range(8):
                m.ellipsoid((rnd.uniform(-22, 22), rnd.uniform(-56, 56), 19), (2.2, 2.2, 2.2), cols[k])
            m.ellipsoid((-9, -12, 19), (2.2, 2.2, 2.2), "ivory")
            line3(m, (30, -50, 20), (31, 12, 20), "wood_warm", r=0.9)
        return m
    return make


def cues():
    m = model(86, 16, 58)
    m.box(-40, 0, 4, 40, 5, 54, "bark")
    m.box(-41, -3, 10, 41, 5, 13, "wood_warm2")
    m.box(-41, -3, 40, 41, 5, 43, "wood_warm2")
    m.box(-42, -2, 53, 42, 5, 56, "corv_gold2")
    for k in range(9):
        x = -34 + k * 8.4
        if k == 5:
            continue
        front(m, x, x + 1, 13, 28, ("bark2", "red2", "corv_navy")[k % 3], proud=1)
        front(m, x, x + 1, 28, 50, "wood_warm", proud=1)
        front(m, x, x + 1, 50, 51, "blue", proud=1)
    return m


def scores():
    """The slate. The captain owes the cook a moon."""
    m = model(64, 10, 50)
    m.box(-29, 0, 14, 29, 4, 47, "bark")
    m.box(-26, -1, 17, 26, 1, 44, "umbra_black2")
    for i, x in enumerate((-22, -8, 6)):
        for k in range(4 - i):
            front(m, x + k * 2, x + k * 2, 32, 38, "ivory", proud=0)
        front(m, x, x + 8, 41, 42, "ochre", proud=0)
        for k in range(i + 2):
            front(m, x + k * 2, x + k * 2, 22, 28, "ivory", proud=0)
    for k in range(6):
        front(m, 20, 23, 19 + k * 4, 21 + k * 4, ("red", "ivory")[k % 2], proud=1)
    return m


def settle():
    """Buttoned leather, high back, for being beaten in comfort."""
    m = model(136, 36, 40)
    m.box(-62, -11, 2, 62, 12, 8, "bark2")
    for k in range(3):
        cushion(m, -60 + k * 40.4, -13, -21 + k * 40.4, 5, 8, 13, "rust2", r=3)
    m.box(-62, 5, 8, 62, 13, 32, "rusty")
    m.box(-64, 4, 32, 64, 14, 35, "bark")
    for i in range(12):
        for j in range(2):
            front(m, -56 + i * 10, -55 + i * 10, 18 + j * 8, 19 + j * 8, "corv_gold2")
    for s in (-1, 1):
        cushion(m, min(s * 63, s * 55), -13, max(s * 63, s * 55), 12, 6, 20, "rusty", r=3)
    return m


def cue_shop():
    """Tips, ferrules, chalk by the brick; ivory that never met an elephant."""
    m = model(186, 34, 58)
    bench(m, -88, -10, 88, 12, 17, "wood_warm2", "bark2", "atlas_green2")
    m.box(-88, 13, 20, 88, 15, 55, "atlas_green2")
    for k in range(8):
        front(m, -82, -22, 26 + k * 3.4, 27 + k * 3.4, ("wood_warm", "bark", "ochre2")[k % 3], proud=2)
        front(m, -82, -66 + k, 26 + k * 3.4, 27 + k * 3.4, ("umbra_black2", "red2", "corv_navy")[k % 3], proud=3)
    toolwall(m, 0, 60, 12, 24, 54, "bark", 31, ("red2", "corv_gold2", "ivory2"))
    for k in range(15):
        i = k % 5
        m.ellipsoid((66 + i * 4.6, 9, 27 + (k // 5) * 9), (2.2, 2.2, 2.2), ("red", "ochre", "blue", "ivory", "umbra_black", "teal", "umbra_violet")[k % 7])
    for z in (24, 33, 42):
        m.box(63, 6, z, 88, 14, z + 1, "bark")
    vice(m, -20, -3, 17, "atlas_green2")
    line3(m, (-40, -3, 23), (0, -3, 23), "wood_warm", r=1)
    for k in range(6):
        m.box(12 + k * 7, -5, 17, 17 + k * 7, 0, 21, ("blue", "teal")[k % 2])
    for k in range(3):
        m.ellipsoid((-70 + k * 9, -3, 20), (3, 3, 3), "ivory")
    return m


def slate():
    """A new bed on the trestles, shimmed with playing cards, never level."""
    m = model(200, 92, 30)
    for x in (-78, -4, 70):
        m.box(x, -32, 12, x + 8, 32, 15, "wood_warm")
        for y in (-28, 24):
            m.box(x + 1, y, 0, x + 7, y + 4, 12, "wood_warm2")
    m.box(-88, -34, 15, 88, 34, 19, "hdeck2")
    X, Y = K.xy(m)
    m.g[(np.abs(X) < 88) & (np.abs(Y) < 34) & ((np.abs(X - 29) < 0.8) | (np.abs(X + 29) < 0.8)), 18] = M["dark"]
    q = (X > -88) & (X < -8 + 3 * np.sin(Y * 0.3)) & (np.abs(Y) < 34)
    m.g[q, 19] = M["atlas_green"]
    m.cylinder((-6, -34, 21), 4, 68, "y", "atlas_green")
    m.box(20, -6, 19, 66, 0, 22, "ochre")
    m.box(41, -5, 21, 45, -1, 22.6, "teal")
    for x, y, c in ((60, 20, "red"), (34, 24, "ivory"), (74, -20, "ochre")):
        m.ellipsoid((x, y, 21), (2.2, 2.2, 2.2), c)
    m.box(-72, -16, 20, -56, -9, 24, "steel2")
    return m


def cuelathe():
    m = model(150, 44, 36)
    m.box(-68, -8, 12, 68, 8, 16, "wood_warm2")
    for x in (-64, 52):
        m.box(x, -10, 0, x + 12, 10, 12, "bark2")
    m.box(-68, -9, 16, -50, 9, 29, "atlas_green2")
    m.box(52, -5, 16, 64, 5, 26, "atlas_green2")
    m.cylinder((-50, 0, 23), 3, 60, "x", "bark2", r2=2.4)
    m.cylinder((10, 0, 23), 2.4, 42, "x", "wood_warm", r2=1.4)
    m.box(-6, -9, 16, 4, 7, 20, "steel")
    line3(m, (-1, -6, 21), (-1, -14, 19), "red2", r=1)
    X, Y = K.xy(m)
    m.g[(np.hypot((X + 2) / 2.0, Y + 13) < 7) & ((X * 3 + Y * 5) % 7 < 2), 0] = M["wood_warm"]
    return m


# ================================================================ the Paragon


def paragon_deck():
    """Pale boards so you look at the walls. In the studio, forty years of
    dripped paint, which one visitor offered to buy."""
    d, at, top = deck(SHAPES["paragon"], "wood_warm")
    bridge(d, at, "floor3", "dark", "corv_gold2")
    h = at["hab"]
    d.planks(h, ("fabric_oat2", "ter_conc2", "fabric_oat2"), "ter_conc", 9, "x", 59)
    r, a = polar(d, 9.5, 10.2)
    d.put(h & (np.abs(r - 1.75) < 0.03), "umbra_black2")
    c = at["crew"]
    d.put(c, "corv_navy")
    rnd = np.random.RandomState(12)                                           # a carpet after somebody famous
    for x, y, w, ht, k in ((0.6, 16.3, 3.4, 1.8, "red2"), (4.6, 13.9, 2.0, 3.0, "ochre"), (4.6, 17.4, 4.4, 3.0, "ivory2"), (10.3, 13.9, 3.6, 2.2, "teal2"), (10.3, 17.0, 1.9, 3.4, "ivory2"), (13.0, 16.8, 5.4, 1.6, "ochre"), (13.0, 19.0, 2.6, 1.6, "red2")):
        d.put(c & d.area(x, y, x + w, y + ht), k)
        frame(d, x, y, x + w, y + ht, 0.07, "umbra_black2")
    w = at["workdeck"]
    d.planks(w, ("wood_warm", "wood_warm2", "wood_warm"), "bark", 10, "x", 61)
    cols = ("red", "teal", "ochre", "ivory", "corv_navy", "neon_pink", "atlas_green", "umbra_violet", "ivory")
    for i in range(420):
        x, y = rnd.normal(6.3, 2.6), rnd.normal(26.8, 1.9)
        s = rnd.uniform(0.02, 0.11)
        d.put(w & (np.hypot(d.X - x, d.Y - y) < s), cols[rnd.randint(9)])
    for i in range(38):
        x, y, t = rnd.normal(6.3, 2.0), rnd.normal(26.8, 1.4), rnd.uniform(0, 6.28)
        L = rnd.uniform(0.5, 1.8)
        d.put(w & d.line(x, y, x + L * np.cos(t), y + L * np.sin(t), 0.06), cols[rnd.randint(9)])
    hold(d, at["cargo"], 31, 41, ((0, 32, 5, 5), (14, 32, 5, 5)), "floor3", "dark", "corv_gold2", 65)
    frame(d, 7.2, 34.0, 11.8, 38.0, 0.12, "corv_gold2")
    d.text("FRAGILE", 7.85, 35.7, 2, "ivory2")
    return d


def canvas(m, x0, x1, z0, z1, y, kind, fr="corv_gold2"):
    """A painting on the wall. kind: what is in it."""
    front_y = y
    m.box(x0, front_y, z0, x1, y + 3, z1, fr)
    X = np.arange(m.sx) + 0.5 - m.cx
    Z = np.arange(m.sz) + 0.5
    j = int(front_y + m.cy) - 1
    xx, zz = np.meshgrid(X, Z, indexing="ij")
    q = (xx > x0 + 2) & (xx < x1 - 2) & (zz > z0 + 2) & (zz < z1 - 2)
    u, v = (xx - x0) / (x1 - x0), (zz - z0) / (z1 - z0)
    s = m.g[:, j, :]

    def p(mask, c):
        s[q & mask] = M[c]
    p(q, "ivory")
    if kind == "sea":
        p(v < 2, "teal2")
        p(v > 0.55, "fabric_oat")
        p(np.hypot((u - 0.65) * 1.6, v - 0.62) < 0.16, "fire_orange")
        p((v < 0.52) & (np.sin(v * 60 + np.sin(u * 9) * 2) > 0.5), "teal")
    elif kind == "grid":
        p((u < 0.3) & (v > 0.6), "red")
        p((u > 0.72) & (v < 0.35), "blue")
        p((u > 0.3) & (u < 0.72) & (v < 0.2), "ochre")
        p((np.abs(u - 0.3) < 0.025) | (np.abs(u - 0.72) < 0.025) | (np.abs(v - 0.6) < 0.035) | (np.abs(v - 0.35) < 0.035), "umbra_black")
    elif kind == "head":
        p(v < 2, "corv_navy")
        p((np.hypot((u - 0.5) * 1.2, (v - 0.6) * 1.0) < 0.21), "fabric_oat")
        p((np.hypot((u - 0.5) * 1.2, (v - 0.74)) < 0.2) & (v > 0.68), "rust2")
        p((np.abs(u - 0.5) < 0.42 - v * 0.6) & (v < 0.36), "red2")
        p((np.abs(np.abs(u - 0.5) - 0.07) < 0.025) & (np.abs(v - 0.6) < 0.02), "umbra_black")
    elif kind == "field":
        p(v < 2, "ochre2")
        p(v > 0.6, "teal")
        p((v < 0.6) & (np.mod(u * 9 + v * 6, 1) < 0.4), "gold")
        p((v < 0.3) & (np.mod(u * 9 + v * 6, 1) < 0.3), "leaf2")
        p(np.hypot((u - 0.2), v - 0.82) < 0.08, "ivory")
    elif kind == "red":
        p(v < 2, "red2")
        p((np.abs(u - 0.5) < 0.36) & (np.abs(v - 0.68) < 0.17), "rust2")
        p((np.abs(u - 0.5) < 0.36) & (np.abs(v - 0.27) < 0.14), "fire_orange")
    elif kind == "night":
        p(v < 2, "corv_navy")
        r = np.hypot((u - 0.68) * 1.3, v - 0.68)
        p(np.sin(r * 44) > 0.2, "blue2")
        p(r < 0.11, "gold")
        p(v < 0.22 + 0.1 * np.sin(u * 8), "umbra_black2")
        p((np.abs(u - 0.2) < 0.06 - (v - 0.2) * 0.07) & (v < 0.85), "atlas_green2")


def paintings():
    """The permanent collection. Two are real. Nobody has said which."""
    m = model(232, 18, 66)
    m.box(-112, 3, 0, 112, 8, 64, "ivory2")
    m.box(-112, 2, 62, 112, 8, 65, "corv_gold2")
    m.box(-112, 2, 0, 112, 8, 3, "ivory")
    for x0, x1, z0, z1, k in ((-106, -64, 18, 52, "sea"), (-56, -30, 16, 54, "head"), (-22, 14, 20, 50, "grid"), (22, 62, 17, 53, "night"), (70, 106, 20, 52, "red")):
        canvas(m, x0, x1, z0, z1, 1, k)
        front(m, (x0 + x1) / 2 - 3, (x0 + x1) / 2 + 3, 10, 12, "corv_gold2", proud=1)
        m.box((x0 + x1) / 2 - 7, -3, 57, (x0 + x1) / 2 + 7, 0, 59, "lamp_amber")
    return m


def mobile():
    """It moves when she turns. That is all the caption says."""
    m = model(140, 124, 84)
    rod(m, 0, 0, 22, 0, 6, "ivory")
    rod(m, 0, 0, 19, 5, 7, "ivory2")
    line3(m, (0, 0, 6), (6, 4, 72), "umbra_black", r=1.5)
    for (a, b) in (((-44, -12, 70), (48, 18, 76)), ((-58, 8, 52), (-24, -30, 58)), ((26, 40, 58), (60, 2, 62))):
        line3(m, a, b, "umbra_black", r=0.9)
    line3(m, (-44, -12, 70), (-44, -12, 55), "umbra_black", r=0.5)
    line3(m, (48, 18, 76), (44, 20, 60), "umbra_black", r=0.5)
    gx, gy, gz = m._grid()
    for x, y, z, a, b, t, c in ((-58, 8, 46, 9, 13, 0.4, "red"), (-24, -30, 50, 13, 8, 1.0, "corv_navy"), (26, 40, 50, 12, 8, 0.2, "ochre"), (60, 2, 54, 7, 14, -0.4, "red"), (0, -40, 34, 0, 0, 0, "red")):
        if not a:
            continue
        u = (gx - x) * np.cos(t) + (gy - y) * np.sin(t)
        v = -(gx - x) * np.sin(t) + (gy - y) * np.cos(t)
        m.fill(((u / a) ** 2 + (v / b) ** 2 + 0.25 * np.sin(u * 0.4) < 1) & (np.abs(gz - z) < 1.2), c)
        line3(m, (x, y, z), (x, y, z + 6), "umbra_black", r=0.5)
    return m


def plinths():
    m = model(150, 40, 74)
    for k, x in enumerate((-52, 0, 52)):
        m.box(x - 12, -10, 0, x + 12, 12, 30, "ivory")
        front(m, x - 5, x + 5, 20, 24, "corv_gold2", proud=0)
        gx, gy, gz = m._grid()
        if k == 0:                                                            # a knot
            for j in range(60):
                t = j / 60.0 * 2 * np.pi
                m.ellipsoid((x + 7 * np.sin(2 * t), 1 + 5 * np.cos(3 * t), 44 + 9 * np.cos(t)), (2.4, 2.4, 2.4), "copper")
        elif k == 1:                                                          # a vase older than ships
            for z in range(26):
                R = 3.5 + 6 * np.sin(np.pi * min(1, (z + 3) / 26.0)) - (2 if z > 21 else 0)
                rod(m, x, 1, R, 30 + z, 31 + z, "umbra_black" if z in (6, 7, 14, 15, 16) else "rust2")
            for s in (-1, 1):
                line3(m, (x + s * 6, 1, 52), (x + s * 11, 1, 46), "rust2", r=1)
        else:                                                                 # something that flies
            line3(m, (x, 1, 30), (x + 2, 1, 40), "gunmetal", r=1.4)
            for j in range(16):
                rod(m, x + 2 + j * 0.15, 1, 3.4 * np.sin(np.pi * (j + 2) / 19.0) + 0.6, 40 + j * 1.6, 42 + j * 1.6, "gold")
    return m


def viewing():
    m = model(92, 32, 16)
    for x in (-34, 30):
        m.box(x, -8, 0, x + 4, 8, 8, "steel")
    cushion(m, -42, -12, 42, 12, 8, 13, "umbra_black2", r=2)
    for x in (-14, 14):
        m.box(x, -12, 12, x + 1, 12, 13, "umbra_black")
    m.box(20, -6, 13, 32, 4, 14, "ivory")
    return m


def studio_table():
    """Dinner, on a door. The paint on it is not food, mostly."""
    m = model(124, 108, 32)
    table(m, -32, -20, 32, 20, 15, "ivory2", "bark", None, 1)
    rnd = np.random.RandomState(3)
    X, Y = K.xy(m)
    for k in range(22):
        q = np.hypot(X - rnd.uniform(-30, 30), Y - rnd.uniform(-18, 18)) < rnd.uniform(0.8, 2.6)
        m.g[q & (np.abs(X) < 31) & (np.abs(Y) < 19), 14] = M[("red", "teal", "ochre", "corv_navy")[k % 4]]
    for x, y, c in ((-18, -8, "ochre"), (4, 9, "red2"), (19, -7, "leaf3")):
        plate(m, x, y, 15, c, "ivory")
    rod(m, -4, -2, 3, 15, 23, "atlas_green2")
    bush(m, ((-4, -2, 27, 5),), 6, ("gold", "ochre", "leaf2"))
    mug(m, 24, 8, 15, "red")
    for x, y, f, c in ((-46, 0, 1, "red"), (46, 0, 3, "corv_navy"), (-18, 38, 0, "ochre"), (18, -38, 2, "teal")):
        chair(m, x, y, c, f)
    return m


def art_shop():
    """Pigments she grinds herself, frames she would rather not discuss."""
    m = model(202, 34, 62)
    bench(m, -98, -10, 98, 12, 17, "wood_warm", "bark2", "bark")
    m.box(-98, 13, 18, 98, 15, 60, "ivory2")
    for z in (30, 43):
        m.box(-96, 7, z - 2, -10, 14, z, "bark")
        jars(m, -94, -12, 10, z, z + 1, 3, ("red", "ochre", "corv_navy", "teal", "umbra_violet", "atlas_green", "rust2", "ivory", "gold"))
    for k in range(4):                                                        # empty frames, nested
        i = k * 5
        for b in ((0, 0, 44, 3), (0, 35, 44, 38), (0, 0, 3, 38), (41, 0, 44, 38)):
            if k < 3:
                front(m, 0 + i + b[0] * (1 - k * 0.24), 0 + i + b[2] * (1 - k * 0.24), 21 + i * 0.7 + b[1] * (1 - k * 0.24), 21 + i * 0.7 + b[3] * (1 - k * 0.24), ("corv_gold2", "bark", "gold")[k], proud=1)
    toolwall(m, 48, 98, 12, 24, 58, "bark", 37, ("red2", "corv_gold2", "teal2"))
    for k in range(3):
        rod(m, -84 + k * 12, 2, 4, 17, 25, ("steel", "ivory", "rust2")[k])
        for j in range(5):
            line3(m, (-84 + k * 12, 2, 24), (-88 + k * 12 + j * 2, 3, 33 + (j * 3) % 4), ("wood_warm", "red2", "ochre")[j % 3], r=0.6)
    rod(m, -34, -2, 8, 17, 19, "ter_conc2")
    rod(m, -34, -2, 5, 19, 20, "blue")
    rod(m, -31, 0, 2.6, 20, 26, "ivory2")
    m.box(-12, -7, 17, 14, 5, 18, "wood_warm2")
    for k, c in enumerate(("red", "ochre", "ivory", "teal", "corv_navy")):
        rod(m, -8 + k * 5, 1 - (k % 2) * 4, 1.8, 18, 19, c)
    vice(m, 72, -3, 17, "teal2")
    return m


def easel():
    """Eight feet of canvas and no plan. Do not ask when it will be ready."""
    m = model(140, 60, 96)
    for s in (-1, 1):
        line3(m, (s * 40, -8, 0), (s * 26, 8, 92), "wood_warm2", r=1.8)
    line3(m, (0, 26, 0), (0, 8, 90), "wood_warm2", r=1.8)
    m.box(-52, -8, 18, 52, 2, 21, "wood_warm")
    m.box(-56, -4, 21, 56, 0, 80, "ivory2")
    X = np.arange(m.sx) + 0.5 - m.cx
    Z = np.arange(m.sz) + 0.5
    xx, zz = np.meshgrid(X, Z, indexing="ij")
    j = int(-4 + m.cy)
    s = m.g[:, j, :]
    q = (np.abs(xx) < 56) & (zz > 21) & (zz < 80)
    s[q] = M["ivory"]
    rnd = np.random.RandomState(8)
    for k in range(17):
        x, z, t = rnd.uniform(-50, 44), rnd.uniform(26, 74), rnd.uniform(-0.8, 0.8)
        u, v = (xx - x) * np.cos(t) + (zz - z) * np.sin(t), -(xx - x) * np.sin(t) + (zz - z) * np.cos(t)
        s[q & (u > 0) & (u < rnd.uniform(16, 44)) & (np.abs(v + 2 * np.sin(u * 0.14)) < rnd.uniform(1.4, 4))] = M[("red", "corv_navy", "teal", "ochre", "umbra_black", "neon_pink2")[k % 6]]
    s[q & (xx > 34) & (zz < 50)] = M["ivory"]
    m.box(-50, -26, 0, -34, -14, 12, "wood_warm2")
    for k, c in enumerate(("red", "teal", "ochre")):
        rod(m, -46 + k * 5, -20, 2, 12, 15, c)
    stool(m, 24, -20, "red2", 14, 7)
    return m


def bronze():
    """The commission, in its scaffold. It is meant to be the crew. It is
    meant to be a wave. It is late."""
    m = model(152, 124, 104)
    gx, gy, gz = m._grid()
    m.box(-40, -32, 0, 40, 32, 8, "bark2")
    m.box(-38, -30, 7, 38, 30, 9, "wood_warm2")
    for k in range(150):
        t = k / 149.0
        a = t * 7.4
        R = 27 * (1 - t) ** 0.7 + 3
        m.ellipsoid((R * np.cos(a), R * 0.8 * np.sin(a), 13 + t * 68), (7 - 4.6 * t, 7 - 4.6 * t, 7 - 3.4 * t), ("copper", "copper", "rust2", "teal2")[(k // 9) % 4] if t < 0.75 else "gold2")
    for x in (-62, 58):
        for y in (-46, 44):
            rod(m, x + 2, y, 1.6, 0, 62, "steel2")
    for y in (-46, 44):
        line3(m, (-60, y, 30), (60, y, 30), "steel2", r=1.1)
        line3(m, (-60, y, 60), (60, y, 60), "steel2", r=1.1)
    m.box(-66, 38, 44, 66, 52, 47, "wood_warm")
    m.box(-68, -50, 30, -54, 50, 33, "wood_warm")
    m.box(34, 42, 47, 46, 50, 54, "red2")
    line3(m, (-61, -46, 0), (-61, 0, 30), "ochre", r=1)
    m.box(48, -30, 0, 66, -14, 14, "gunmetal2")                                   # the welder
    front(m, 51, 63, 8, 12, "lamp_amber")
    line3(m, (56, -14, 8), (28, -8, 22), "umbra_black", r=1)
    return m


def canvases():
    m = model(44, 116, 60)
    m.box(-16, -52, 0, 16, 52, 3, "bark")
    for k in range(9):
        y = -48 + k * 11
        h = 36 + (k * 7) % 19
        m.box(-14, y, 3, 14 - (k * 5) % 9, y + 4, h, ("ivory2", "fabric_oat2", "ivory")[k % 3])
        m.box(-14, y - 1, 3, 14 - (k * 5) % 9, y, h, ("teal2", "red2", "ochre", "corv_navy", "umbra_violet")[k % 5])
        m.box(-16, y + 5, 0, -13, y + 7, 40, "wood_warm2")
        m.box(13, y + 5, 0, 16, y + 7, 40, "wood_warm2")
    return m


def lin(s, fr, cover, stripe, extra=None, fold=6):
    return lambda: cot(s, fr, "ivory", cover, stripe, extra, fold)


PIECES = {
    "sojourn": {"desk": reception, "cart": luggage, "borne": borne, "dine_a": dining(0), "dine_b": dining(1), "buffet": buffet, "shop": hotel_shop, "laundry": laundry, "linen": linen,
                "cot_a": lin(HAL, "bark", "red2", "gold2"), "cot_b": lin(HAL, "bark", "corv_navy", "gold2", book, 5)},
    "albatross": {"house_a": house("ivory", "rust2", "ivory2", "red2", 2), "house_b": house("teal2", "bark", "ivory", "ochre", 3), "house_c": house("ochre", "corv_navy", "ivory", "teal2", 4),
                  "house_d": house("neon_pink2", "hdeck2", "ivory", "corv_navy", 5), "lamppost": lamppost, "fountain": fountain, "cafe": cafe, "clock": clock,
                  "shop": joiner_shop, "half": halfbuilt, "planks": planks,
                  "cot_a": lin(HLX, "helix_white2", "teal2", "ivory2", bear), "cot_b": lin(HLX, "helix_white2", "ochre", "ivory2", book, 5), "cot_c": lin(HLX, "helix_white2", "red2", "ivory2", None, 8)},
    "condor": {"screen": screen, "seats": seats, "popcorn": popcorn, "projector": projector, "shop": reel_shop, "editing": editing, "mini": miniature,
               "cot_a": lin(HLX, "helix_white2", "red2", "gold2"), "cot_b": lin(HLX, "helix_white2", "corv_navy", "ivory2", book, 5)},
    "seneschal": {"carousel": carousel, "organ": fairorgan, "hoopla": hoopla, "candy": candy, "shop": fair_shop, "horse": horse, "dodgem_a": dodgem(), "dodgem_b": dodgem("teal2", "ivory"),
                  "cot_a": lin(CRV, "bark", "corv_navy", "corv_gold2"), "cot_b": lin(CRV, "bark", "neon_pink2", "ivory2", bear, 5)},
    "palatine": {"table_a": billiards(1), "table_b": billiards(2), "cues": cues, "board": scores, "settle": settle, "shop": cue_shop, "slate": slate, "lathe": cuelathe,
                 "cot_a": lin(CRV, "bark", "atlas_green2", "corv_gold2"), "cot_b": lin(CRV, "bark", "red2", "ivory2", book, 5)},
    "paragon": {"table": studio_table, "paintings": paintings, "mobile": mobile, "plinths": plinths, "viewing": viewing, "shop": art_shop, "easel": easel, "bronze": bronze, "canvases": canvases,
                "cot_a": lin(WAR, "umbra_black2", "red2", "ochre"), "cot_b": lin(WAR, "umbra_black2", "ochre", "corv_navy", book, 5), "cot_c": lin(WAR, "umbra_black2", "teal2", "ivory2", None, 8)},
}
DECKS = {"sojourn": sojourn_deck, "albatross": albatross_deck, "condor": condor_deck, "seneschal": seneschal_deck, "palatine": palatine_deck, "paragon": paragon_deck}
