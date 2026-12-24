"""Galaxy at Large: the hand-drawn decks of the Oruun's two ships
(vx_sk_<ship>_*). Same rules as ship_decks.py, which builds them; plans in
godot/src/stations/ship_decks_oruun.gd. Their cabin kit is "oru" in
ship_cabin.py.

| Ship | What she is | Her own pieces |
|---|---|---|
| cantor | a room to practise in, for one | cradle (bed), harp (glass bells), tubes (the songs it carries), scores, desk, tea |
| chorale | a choir with a hold | hearth, stalls (a bench under bells), heart (the ring's voice), tines_a, tines_b, shell (berth), robes, coils, bench, scores, organ, mats |
"""
import math

from ship_cabin import S
from ship_decks import Deck, K, M, front, line3, model, np, part, rod, rr_mask
from ship_decks_small import grain

ORU = S["oru"]


def stone(d, q, seed):
    """Pale violet flags in long courses, with a little sparkle in them."""
    n = grain(d, seed)
    d.put(q, "oru_stone3")
    row = np.floor(d.Y * 2).astype(int)
    d.put(q & ((row * 7 + np.floor(d.X * 0.8 + row * 0.37).astype(int) * 5) % 4 == 0), "oru_stone")
    d.put(q & ((np.mod(d.Y * 2, 1) < 0.07) | (np.mod(d.X * 0.8 + row * 0.37, 1) < 0.035)), "oru_stone2")
    d.put(q & (n > 0.985), "oru_lilac")


def boards(d, q, seed, along="y"):
    d.planks(q, ("wood_warm2", "wood_warm", "wood_warm2"), "bark2", 8, along, seed)


def ripples(d, q, x, y, step, r1, mats=("gold", "gold2"), r0=0.0):
    """A note spreading over the floor: gold rings let into it, fainter as they go."""
    r = np.hypot(d.X - x, d.Y - y)
    k = np.floor(r / step)
    on = q & (np.mod(r, step) < 0.055) & (r > max(step * 0.5, r0)) & (r < r1)
    d.put(on, mats[0])
    d.put(on & (k > r1 / step * 0.55), mats[1])


def written(d, q, x, y0, y1, seed, mat="gold", w=0.5):
    """A line of their writing down the deck: notes hung on a thread."""
    d.put(q & (np.abs(d.X - x) < 0.02) & (d.Y > y0) & (d.Y < y1), mat)
    k = np.random.RandomState(seed)
    y = y0 + 0.15
    while y < y1 - 0.1:
        o, r = k.uniform(-w, w) * 0.5, k.choice((0.05, 0.075, 0.1))
        d.put(q & (np.hypot(d.X - x - o, d.Y - y) < r), mat)
        d.put(q & (np.abs(d.Y - y) < 0.018) & (d.X > min(x, x + o)) & (d.X < max(x, x + o)), mat)
        y += k.uniform(0.2, 0.34)


# ================================================================ shapes


def ball(m, c, r, mat, only=None):
    gx, gy, gz = m._grid()
    r = (r, r, r) if np.isscalar(r) else r
    q = ((gx - c[0]) / r[0]) ** 2 + ((gy - c[1]) / r[1]) ** 2 + ((gz - c[2]) / r[2]) ** 2 <= 1
    m.fill(q if only is None else q & only, mat)


def light(m, x, y, z, r=3.0):
    """A round lamp with gold caps."""
    ball(m, (x, y, z), r, "oru_glow")
    gx, gy, gz = m._grid()
    q = (gx - x) ** 2 + (gy - y) ** 2 + (gz - z) ** 2 <= r * r
    m.fill(q & (np.abs(gz - z) > r - 1), "gold")
    m.fill(q & (np.abs(gz - z) < 0.6), "fire_white")


def lobe(m, pts, r, tip="oru_pale"):
    """One lobe of a crest: plum, then lilac, then a pale tip."""
    n = len(pts) - 1
    for i in range(n):
        line3(m, pts[i], pts[i + 1], ("oru_plum", "oru_lilac2", tip)[min(2, i + 3 - n)], r=max(0.7, r * (1 - i / (n + 0.6))))


def crest(m, x, y, z, s=1.0):
    """Three lobes swept north from a point."""
    lobe(m, [(x, y, z), (x, y + 5 * s, z + 8 * s), (x, y + 10 * s, z + 13 * s), (x, y + 15 * s, z + 15 * s)], 3.0 * s)
    for k in (-1, 1):
        lobe(m, [(x + 5 * k * s, y, z - 1), (x + 8 * k * s, y + 5 * s, z + 5 * s), (x + 11 * k * s, y + 9 * s, z + 8 * s), (x + 13 * k * s, y + 12 * s, z + 9 * s)], 2.3 * s)


def bell(m, x, y, z, r, h, mat):
    """A glass bell hung by its crown at height z."""
    gx, gy, gz = m._grid()
    t = np.clip((z - gz) / h, 0, 1)
    w = r * (0.3 + 0.55 * np.sqrt(t) + 0.25 * t ** 4)
    d = np.hypot(gx - x, gy - y)
    q = (gz <= z) & (gz > z - h) & (d < w)
    m.fill(q, mat)
    m.fill(q & (gz < z - h + 1.4), "gold")
    m.fill(q & (np.abs(gx - x + w * 0.45) < 0.7) & (t > 0.3) & (t < 0.8), "fire_white")
    m.fill((d < 1) & (gz > z - 1) & (gz < z + 1.5), "gold")


def fork(m, x, y, z, h, w, mat="gold", r=1.0):
    line3(m, (x, y, z), (x, y, z + h * 0.3), mat, r=r)
    for s in (-1, 1):
        line3(m, (x, y, z + h * 0.3), (x + s * w, y, z + h * 0.42), mat, r=r)
        line3(m, (x + s * w, y, z + h * 0.42), (x + s * w, y, z + h), mat, r=r)


def cushion(m, x, y, r, mat, rim, z=0):
    rod(m, x, y, r - 1, z, z + 2, mat)
    rod(m, x, y, r, z + 2, z + 6, mat)
    rod(m, x, y, r - 1, z + 6, z + 8, mat)
    X, Y = K.xy(m)
    d = np.hypot(X - x, Y - y)
    m.g[(d < r) & (d > r - 1.1), z + 4] = M[rim]
    m.g[d < 1.6, z + 7] = M[rim]


# ================================================================ the Cantor


def cantor_deck():
    """One note, struck where the pilot sits, runs the length of the ship in
    gold; the line of song on the hold floor is the last one it delivered."""
    d = Deck(9, 13, "oru_stone3")
    d.X = d.X - 2                                                     # (drawn from the hold's port side: the wing rooms lie either side)
    br = d.area(0, 0, 5, 5)
    d.put(br, "oru_indigo")
    ripples(d, br, 2.5, 1.7, 0.62, 4.0)
    hab = d.area(-2, 5, 7, 10)
    stone(d, hab, 4)
    ripples(d, hab, 2.5, 1.7, 0.62, 9.0, r0=3.3)
    rug = d.area(1.55, 6.5, 3.55, 9.35, 0.95)
    d.put(rug, "oru_indigo", 1)
    d.put(rug & ~d.area(1.64, 6.59, 3.46, 9.26, 0.88), "gold", 1)
    d.put(rug & ~d.area(1.8, 6.75, 3.3, 9.1, 0.73) & d.area(1.72, 6.67, 3.38, 9.18, 0.8), "oru_lilac2", 1)
    wave = 0.32 * np.sin((d.Y - 6.9) * 5.2) * np.sin((d.Y - 6.9) / 2.05 * math.pi)
    d.put(rug & (d.Y > 6.95) & (d.Y < 8.9) & (np.abs(np.abs(d.X - 2.55) - np.abs(wave)) < 0.045), "oru_lilac", 1)
    ho = d.area(0, 10, 5, 13)
    stone(d, ho, 9)
    d.put(ho & (np.abs(d.X - 2.5) < 0.72), "oru_plum3")
    d.put(ho & (np.abs(np.abs(d.X - 2.5) - 0.72) < 0.04), "gold", 1)
    written(d, ho, 2.5, 10.9, 12.9, 3)
    for x0, x1, y0, y1 in ((0, 0.1, 10, 13), (4.9, 5, 10, 13), (-2, -1.9, 5, 10), (6.9, 7, 5, 10)):
        d.put(d.area(x0, y0, x1, y1), "gold2", 1)
    for x in (-0.75, 5.75):                                           # a carpet in either wing
        q = d.area(x - 1.0, 6.45, x + 1.0, 9.55, 0.3)
        d.put(q, "oru_plum2", 1)
        d.put(q & ~d.area(x - 0.92, 6.53, x + 0.92, 9.47, 0.24), "gold", 1)
        d.put(q & ~d.area(x - 0.8, 6.65, x + 0.8, 9.35, 0.16) & d.area(x - 0.86, 6.59, x + 0.86, 9.41, 0.2), "oru_lilac2", 1)
    d.wear(ho & (d.h == 0), "oru_stone2", 10, 3, 0.3)
    d.X = d.X + 2
    d.outline([(0, 5, 3), (10, 13, 2)])
    return d


def cradle():
    """The pilot's bed: a shell on a gold rim, with the crest at its head."""
    m = model(40, 72, 46)
    X, Y = K.xy(m)
    p = rr_mask(m, -15, -31, 15, 27, 13)
    for z in range(0, 13):
        q = p
        for _ in range(max(0, 3 - z // 2)):
            q = K.erode(q, 1)
        m.g[q, z] = M["oru_plum" if z > 3 else "oru_plum2"]
    m.g[p & ~K.erode(p, 2), 13] = M["gold"]
    q = K.erode(p, 2)
    m.g[q, 10:14] = M["fabric_oat"]
    c = q & (Y < 8)                                                   # the blanket, a line of song sewn down it
    m.g[c, 14] = M["oru_indigo"]
    m.g[c & (Y > 5), 14:16] = M["oru_lilac"]
    m.g[c & (np.abs(X) < 0.6), 14] = M["gold"]
    for i, y in enumerate(range(-25, 4, 4)):
        o = (3, -4, 6, 2, -6, 4, -2, 5)[i]
        m.g[c & (np.hypot(X - o, Y - y) < 1.8), 14] = M["gold"]
        m.g[c & (np.abs(Y - y) < 0.6) & (X > min(0, o)) & (X < max(0, o)), 14] = M["gold"]
    w = rr_mask(m, -10, 13, 10, 23, 5)
    m.g[w, 14:17] = M["fabric_oat2"]
    m.g[K.erode(w, 1), 17] = M["fabric_oat"]
    crest(m, 0, 24, 13, 0.95)
    light(m, -12, 25, 23, 3.2)
    line3(m, (-14, 27, 10), (-14, 27, 26), "gold2", r=0.8)
    return m


def harp():
    """Seven glass bells on a rail over a low chest, a page of music open and
    the mallets where they were put down."""
    m = model(34, 74, 52)
    p = rr_mask(m, -10, -33, 14, 33, 7)
    m.g[p, 0:12] = M["oru_indigo"]
    m.g[p & ~K.erode(p, 1), 3:4] = M["gold2"]
    m.g[p, 12:14] = M["wood_warm"]
    m.g[p & ~K.erode(p, 1), 12:14] = M["gold"]
    for y in (-30, 30):
        line3(m, (9, y, 12), (9, y, 36), "oru_plum", r=2.0)
        line3(m, (9, y, 36), (4, y * 0.93, 46), "oru_lilac2", r=1.5)
        ball(m, (4, y * 0.93, 47), 1.9, "oru_pale")
    line3(m, (9, -30, 40), (9, 30, 40), "gold", r=1.0)
    cols = ("oru_lilac", "oru_glow", "oru_orchid", "oru_pale", "oru_lilac", "oru_glow", "oru_orchid")
    for i in range(7):
        y, h = -24 + i * 8, 20 - i * 1.7
        bell(m, 9, y, 38, 3.9 - i * 0.18, h, cols[i])
    pg = rr_mask(m, -8, -20, 1, -4, 1)
    m.g[pg, 14] = M["fabric_oat"]
    X, Y = K.xy(m)
    m.g[pg & (np.mod(np.floor(Y + 60), 4) == 0) & (np.abs(X + 3.5) < 3), 14] = M["oru_plum"]
    for y, c in ((4, "oru_orchid"), (9, "oru_lilac")):
        line3(m, (-7, y, 14.6), (2, y + 5, 14.6), "wood_warm2", r=0.6)
        ball(m, (2, y + 5, 15), 1.8, c)
    rod(m, -4, 24, 3, 14, 19, "fabric_oat2")
    rod(m, -4, 24, 2, 18, 19, "rust2")
    return m


def tubes():
    """What a courier carries: songs, rolled and capped, each in its own tube."""
    m = model(34, 30, 40)
    m.box(-15, -10, 0, 15, 12, 4, "oru_plum3")
    for x in (-14, 14):
        line3(m, (x, 8, 3), (x, 8, 31), "gold2", r=1.2)
        line3(m, (x, -7, 3), (x, 8, 24), "gold2", r=1.0)
    line3(m, (-14, 8, 24), (14, 8, 24), "gold", r=1.0)
    for i in range(5):
        x, h = -10 + i * 5, (30, 26, 33, 28, 31)[i]
        c = ("oru_lilac", "oru_indigo", "fabric_oat", "oru_orchid", "oru_plum")[i]
        line3(m, (x, -4, 4), (x, 5, h), c, r=2.2)
        line3(m, (x, 5, h), (x, 5.8, h + 3), "gold", r=2.4)
        line3(m, (x, -0.4, 14), (x, 0.4, 16), "gold", r=2.5)
    ball(m, (0, -8, 6), (2, 2, 2), "oru_glow")
    return m


# ================================================================ the Chorale


def chorale_deck():
    """Two notes: the pilot's and the ring's. Where they meet, in the middle
    of the ship, the gold lines cross."""
    d = Deck(11, 23, "oru_stone3")
    d.X = d.X - 2                                                     # (as the Cantor's)
    br = d.area(0, 0, 7, 5)
    d.put(br, "oru_indigo")
    ripples(d, br, 3.5, 1.6, 0.7, 5.0)
    hab = d.area(-2, 5, 9, 10)
    boards(d, hab, 12)
    for x in (-0.2, 7.2):                                             # a round carpet in either wing
        d.put(hab & d.ring(x, 7.95, 0, 1.6), "oru_plum2", 1)
        ripples(d, hab, x, 7.95, 0.33, 1.55, ("oru_lilac2", "oru_plum"))
        d.put(hab & d.ring(x, 7.95, 1.52, 1.6), "gold", 1)
    run = d.area(3.05, 5.3, 4.35, 9.75, 0.3)
    d.put(run, "oru_plum2", 1)
    d.put(run & ~d.area(3.13, 5.38, 4.27, 9.67, 0.25), "gold", 1)
    written(d, run, 3.7, 5.7, 9.4, 8, "oru_lilac")
    ch = d.area(-1, 10, 8, 15)
    stone(d, ch, 5)
    ripples(d, ch, 3.5, 12.95, 0.42, 5.2, r0=1.0)
    d.put(ch & d.ring(3.5, 12.95, 0, 1.18), "oru_plum3")
    d.put(ch & d.ring(3.5, 12.95, 1.1, 1.2), "gold", 1)
    a = np.degrees(np.arctan2(d.Y - 12.95, d.X - 3.5))
    d.put(ch & d.ring(3.5, 12.95, 1.24, 1.62) & (np.mod(a, 30) < 9), "oru_glow2", 1)
    cr = d.area(0, 15, 7, 18)
    boards(d, cr, 23)
    rug = d.area(2.5, 15.55, 4.5, 17.5, 0.9)
    d.put(rug, "oru_indigo", 1)
    d.put(rug & ~d.area(2.6, 15.65, 4.4, 17.4, 0.8), "oru_lilac2", 1)
    d.put(rug & d.ring(3.5, 16.5, 0.35, 0.41), "gold", 1)
    ho = d.area(0, 18, 7, 23)
    stone(d, ho, 14)
    d.put(ho & (np.abs(d.X - 3.5) < 0.95), "oru_plum3")
    d.put(ho & (np.abs(np.abs(d.X - 3.5) - 0.95) < 0.04), "gold", 1)
    written(d, ho, 3.5, 19.1, 22.8, 21)
    d.wear((ho | ch) & (d.h == 0), "oru_stone2", 22, 4, 0.4)
    d.X = d.X + 2
    d.outline([(0, 5, 3), (10, 15, 1), (15, 23, 3)])
    return d


def hearth():
    """The round table everyone eats at, a bowl of light in the middle and
    four cushions on the floor."""
    m = model(72, 66, 26)
    X, Y = K.xy(m)
    for x, y, c, t in ((-25, 8, "oru_orchid", "gold"), (25, 8, "oru_indigo", "oru_lilac"), (-20, -18, "oru_indigo", "oru_lilac"), (20, -18, "oru_orchid", "gold")):
        cushion(m, x, y, 8, c, t)
    rod(m, 0, 2, 9, 0, 3, "oru_plum3")
    rod(m, 0, 2, 5, 3, 12, "oru_plum")
    r = np.hypot(X, Y - 2)
    m.g[r < 16, 12:14] = M["wood_warm"]
    m.g[(r < 16) & (np.mod(np.floor(r), 5) == 0), 13] = M["wood_warm2"]
    m.g[(r < 17) & (r > 15), 12:15] = M["gold"]
    rod(m, 0, 2, 5.4, 14, 16, "oru_plum")
    rod(m, 0, 2, 4.4, 16, 17, "gold")
    light(m, 0, 2, 19, 3.4)
    for x, y in ((-10, 4), (10, 5), (-7, -7), (8, -7)):
        rod(m, x, y, 3, 14, 16, "fabric_oat")
        rod(m, x, y, 2, 15, 16.2, "rust2")
    return m


def stalls():
    """The choir's bench: a curved settle with a row of bells over its back,
    to sing against when the ship is quiet."""
    m = model(44, 84, 54)
    p = rr_mask(m, -9, -38, 17, 38, 8)
    m.g[p, 0:7] = M["oru_plum2"]
    m.g[p & ~K.erode(p, 1), 5:7] = M["gold"]
    q = K.erode(p, 1)
    m.g[q, 7:11] = M["oru_indigo"]
    X, Y = K.xy(m)
    m.g[q & (np.abs(np.mod(Y + 38, 19) - 0.5) < 0.6), 9:11] = M["gold2"]
    b = p & (X > 10)
    m.g[b, 7:24] = M["oru_plum"]
    m.g[b & ~K.erode(b, 1), 22:24] = M["gold"]
    m.g[b & (np.mod(np.floor(Y + 80), 8) < 1), 8:22] = M["oru_plum3"]
    for y in (-35, 35):
        line3(m, (14, y, 20), (14, y, 42), "gold2", r=1.2)
        light(m, 14, y, 44, 3.4)
    line3(m, (14, -35, 41), (14, 35, 41), "gold", r=1.0)
    for i in range(6):
        bell(m, 13, -26 + i * 10.4, 39.5, 3.8 - i * 0.2, 13 - i * 1.0, ("oru_pale", "oru_lilac", "oru_glow", "oru_orchid", "oru_lilac", "oru_pale")[i])
    for y, c in ((-24, "oru_orchid"), (3, "fabric_oat"), (25, "oru_lilac2")):
        w = rr_mask(m, 3, y - 6, 10, y + 6, 3)
        m.g[w, 11:18] = M[c]
    return m


def heart():
    """The ring's voice: two small hoops turned across each other round the
    light the whole shield is tuned to, on a stem in the deck."""
    m = model(80, 56, 76)
    x, y, z = np.broadcast_arrays(*m._grid())
    rod(m, 0, 0, 22, 0, 3, "oru_plum3")
    rod(m, 0, 0, 20, 3, 5, "gold")
    rod(m, 0, 0, 18, 4, 8, "oru_plum2")
    rod(m, 0, 0, 7, 8, 15, "oru_plum")
    cz = 42
    for s in (-1, 1):                                                 # the fork that holds it
        P = [(s * 5, 0, 12), (s * 19, 0, 17), (s * 29, 0, 30), (s * 30, 0, 46), (s * 27, 0, 62), (s * 28, 0, 72)]
        for i, w in enumerate((4.4, 4.2, 3.8, 3.0, 2.0)):
            line3(m, P[i], P[i + 1], "oru_plum" if i < 3 else "oru_lilac" if i < 4 else "oru_pale", r=w)
        m.fill((np.abs(x - s * 29.5) < 5.4) & (np.abs(z - 40) < 1.3) & (np.abs(y) < 5) & (m.g != 0), "gold")
        m.fill((np.abs(x - s * 25) < 4) & (np.hypot(y, z - cz) < 2.4), "gold2")
    rr = np.sqrt(x ** 2 + y ** 2 + (z - cz) ** 2)
    hoop = np.abs(rr - 21.5) < 1.9
    m.fill(hoop & (np.abs(y * 0.94 + (z - cz) * 0.34) < 1.9), "gold")
    m.fill(hoop & (np.abs(y * 0.42 - (z - cz) * 0.9) < 1.7), "oru_lilac")
    m.fill(hoop & (rr < 20.4) & (np.abs(y * 0.42 - (z - cz) * 0.9) < 1.7), "oru_glow")
    ball(m, (0, 0, cz), 10, "oru_glow")
    m.fill((rr < 10.2) & (np.mod(z - cz, 5) < 1), "oru_glow2")
    ball(m, (0, -2, cz + 2), 7.8, "fire_white")
    m.fill((rr < 10.2) & (rr > 9) & (np.abs(x) < 1), "gold")
    return m


def tines(v):
    """A row of standing forks along the wall, longest forward: what the heart
    sings, they answer, and the ring outside with them."""
    m = model(38, 88, 60)
    p = rr_mask(m, -14, -41, 14, 41, 9)
    m.g[p, 0:7] = M["oru_plum2"]
    m.g[p & ~K.erode(p, 1), 5:7] = M["gold"]
    m.g[K.erode(p, 2), 7] = M["oru_plum3"]
    s = -1 if v == 0 else 1                                           # the wall's side
    for i in range(5):
        y = 32 - i * 16
        h = 50 - i * 5
        rod(m, s * 2, y, 5.4, 7, 9, "gold2")
        for k in (-1, 1):
            line3(m, (s * 2, y, 8), (s * 2 + k * 5.4, y, 17), "oru_plum", r=2.0)
            line3(m, (s * 2 + k * 5.4, y, 17), (s * 2 + k * 5.4, y, h - 9), "oru_plum" if i % 2 else "oru_lilac2", r=1.9)
            line3(m, (s * 2 + k * 5.4, y, h - 9), (s * 2 + k * 5.0, y, h), "gold", r=1.5)
        ball(m, (s * 2, y, 22), 2.6, "oru_glow")
        ball(m, (s * 2, y - 0.8, 22.6), 1.6, "fire_white")
    return m


def shell(v=0):
    """A berth like half a shell, its hood drawn over the sleeper's head."""
    m = cradle()
    X, Y = K.xy(m)
    x, y, z = np.broadcast_arrays(*m._grid())
    r = np.sqrt((x / 17.0) ** 2 + ((y - 10) / 23.0) ** 2 + ((z - 10) / 24.0) ** 2)
    hood = (r < 1) & (r > 0.86) & (y > 12 + (z - 10) * 0.5) & (z > 10)
    m.fill(hood, "oru_plum")
    m.fill(hood & (y < 14.4 + (z - 10) * 0.5), "gold")
    m.fill(hood & (np.abs(x) < 1), "oru_lilac2")
    return m


def robes():
    """Three robes on a rail and the chest they come out of."""
    m = model(32, 26, 54)
    m.box(-13, -8, 0, 13, 9, 10, "oru_indigo")
    front(m, -12, 12, 2, 8, "oru_plum2", proud=1)
    front(m, -2, 2, 5, 6, "gold", proud=1)
    m.box(-14, -9, 10, 14, 10, 12, "wood_warm")
    for x in (-13, 13):
        line3(m, (x, 5, 12), (x, 5, 48), "gold2", r=1.0)
    line3(m, (-13, 5, 48), (13, 5, 48), "gold", r=1.0)
    X, Y = K.xy(m)
    for x, c, t in ((-8, "fabric_oat", "gold"), (0, "oru_plum", "gold"), (8, "oru_indigo", "oru_lilac")):
        for k in range(15, 47):
            w = 2.2 + (46 - k) * 0.055 + (0.7 if k > 40 else 0)
            q = (np.abs(X - x) < w) & (np.abs(Y - 5) < 2.6)
            m.g[q, k] = M[c]
            m.g[q & (np.abs(X - x) < 0.6), k] = M[t]
        m.g[(np.abs(X - x) < 4) & (np.abs(Y - 5) < 2.6), 15:17] = M[t]
    return m


def coils():
    """A length of spare ring on its stand, with the light still in it."""
    m = model(58, 34, 50)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.box(-25, -10, 0, 25, 11, 4, "oru_plum3")
    d = np.hypot(x, z + 2)
    ring = (np.abs(d - 30) < 5) & (np.abs(y) < 7) & (z > 3)
    m.fill(ring, "oru_plum")
    m.fill(ring & (np.abs(y) > 5), "oru_plum2")
    m.fill(ring & (d < 27), "gold2")
    m.fill(ring & (d < 26) & (np.abs(y) < 3), "oru_glow")
    m.fill(ring & (d > 33.6) & (np.abs(y) < 4) & (np.mod(np.arctan2(z + 2, x) * 7 / math.pi + 0.18, 1) < 0.36), "oru_glow")
    m.fill(ring & (np.abs(np.abs(x) - 15) < 1.2), "gold")
    for s in (-1, 1):
        line3(m, (s * 23, -8, 3), (s * 25, -7, 14), "gold2", r=1.3)
    m.box(-9, -9, 4, 9, 6, 9, "oru_indigo")
    fork(m, -4, -4, 9, 9, 1.8)
    fork(m, 3, -3, 9, 7, 1.5, "oru_lilac")
    return m


def bench():
    """The tuner's bench: a scale of forks on the board, a scope drawing the
    note, a lamp taken to pieces."""
    m = model(60, 38, 50)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.box(-26, -9, 0, 26, 12, 13, "oru_indigo")
    for a in (-25, -8, 9):
        front(m, a, a + 15, 2, 11, "oru_plum2", proud=1)
        front(m, a + 6, a + 9, 7, 8, "gold", proud=1)
    m.box(-28, -11, 13, 28, 14, 16, "wood_warm")
    front(m, -28, 28, 13, 16, "gold")
    m.box(-28, 10, 16, 28, 14, 44, "oru_plum2")
    m.box(-28, 9, 43, 28, 15, 45, "gold")
    for k in range(6):
        fork(m, -23 + k * 5.4, 8.6, 20, 20 - k * 2, 1.7, "gold" if k % 2 else "oru_pale", 0.7)
    d = np.hypot(x - 17, z - 30)
    m.fill((d < 9) & (y > 6) & (y < 11), "gold")
    m.fill((d < 7.6) & (y > 5) & (y < 11), "oru_indigo2")
    m.fill((d < 7) & (y > 4.6) & (y < 6.2) & (np.abs(z - 30 - 3.6 * np.sin(x * 0.8)) < 1), "oru_glow")
    light(m, -14, -2, 20, 4)
    for q in (-20, -6):
        ball(m, (q, -4, 17), (3, 2, 1.4), "gold2")
    rod(m, 4, -4, 2.6, 16, 21, "fabric_oat")
    rod(m, 12, -5, 1.6, 16, 18, "oru_orchid")
    return m


def scores():
    """A tall case of written songs: rolls, books and one left open."""
    m = model(56, 24, 58)
    m.box(-25, -5, 0, 25, 9, 52, "oru_plum2")
    m.box(-26, -6, 50, 26, 10, 53, "gold")
    m.box(-26, -6, 0, 26, 10, 3, "gold2")
    k = np.random.RandomState(8)
    c = ("oru_lilac", "oru_indigo", "fabric_oat", "oru_orchid", "oru_plum", "gold2")
    for z in (5, 20, 35):
        front(m, -23, 23, z, z + 12, "oru_plum3", proud=1)
        x = -22
        while x < 19:
            w = int(k.randint(2, 5))
            front(m, x, x + w, z, z + int(k.randint(7, 12)), c[k.randint(6)], proud=2)
            x += w + (1 if k.rand() < 0.3 else 0)
        front(m, -24, 24, z - 1, z, "gold", proud=2)
    light(m, -18, 0, 55, 2.6)
    return m


def desk():
    """Where songs get written down: a slanted board under a lamp."""
    m = model(56, 34, 42)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.box(-24, -7, 0, -10, 11, 14, "oru_indigo")
    m.box(10, -7, 0, 24, 11, 14, "oru_indigo")
    for a in (-23, 11):
        front(m, a, a + 12, 2, 12, "oru_plum2", proud=1)
        front(m, a + 4, a + 8, 7, 8, "gold", proud=1)
    m.box(-26, -9, 14, 26, 13, 16, "wood_warm")
    front(m, -26, 26, 14, 16, "gold")
    board = (np.abs(x + 3) < 14) & (y > -7) & (y < 9) & (z >= 16) & (z < 18 + (y + 7) * 0.5)
    m.fill(board, "oru_plum")
    page = board & (np.abs(x + 3) < 11) & (z >= 17 + (y + 7) * 0.5) & (y > -5) & (y < 8)
    m.fill(page, "fabric_oat")
    m.fill(page & (np.mod(np.floor(y + 40), 3) == 0) & (np.abs(x + 3) < 9), "oru_plum")
    line3(m, (18, 8, 16), (18, 8, 32), "gold2", r=0.9)
    line3(m, (18, 8, 32), (10, 3, 34), "gold2", r=0.9)
    light(m, 9, 2, 32, 3.0)
    rod(m, 19, -3, 2.4, 16, 21, "fabric_oat")
    rod(m, -21, 2, 2, 16, 22, "oru_lilac")
    return m


def tea():
    """A low table for two, and the two cushions."""
    m = model(36, 60, 24)
    cushion(m, 0, 20, 8, "oru_indigo", "oru_lilac")
    cushion(m, 0, -20, 8, "oru_orchid", "gold")
    rod(m, 0, 0, 4, 0, 9, "oru_plum")
    rod(m, 0, 0, 10, 9, 11, "wood_warm")
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    m.g[(r < 10.6) & (r > 9), 9:12] = M["gold"]
    light(m, 0, 3, 14, 2.6)
    for x, y in ((-5, -4), (5, -3)):
        rod(m, x, y, 2.4, 11, 14, "fabric_oat")
        rod(m, x, y, 1.4, 13, 14.2, "rust2")
    return m


def organ():
    """Pipes let into the wing's forward wall, tallest in the middle."""
    m = model(60, 30, 62)
    m.box(-26, -6, 0, 26, 11, 18, "oru_plum2")
    front(m, -25, 25, 2, 8, "oru_indigo", proud=1)
    m.box(-27, -8, 16, 27, 11, 18, "gold")
    for i in range(9):
        x, h = -22 + i * 5.5, 54 - abs(i - 4) * 6
        rod(m, x, 5, 2.5, 18, h, ("gold", "oru_lilac")[i % 2])
        rod(m, x, 5, 2.9, h - 2, h, "gold2")
        front(m, int(x) - 1, int(x) + 1, 21, 24, "oru_plum3")
    m.box(-15, -11, 18, 15, -4, 20, "fabric_oat")
    X, Y = K.xy(m)
    m.g[(np.abs(X) < 15) & (Y > -8) & (Y < -4) & (np.mod(np.floor(X + 60), 3) == 0), 19] = M["oru_plum"]
    light(m, -24, -4, 21, 2.6)
    light(m, 24, -4, 21, 2.6)
    return m


def mats():
    """Three cushions in a bow, facing the heart."""
    m = model(72, 30, 14)
    for x, y, c, t in ((-23, 3, "oru_orchid", "gold"), (0, -3, "oru_indigo", "oru_lilac"), (23, 3, "oru_lilac2", "gold")):
        cushion(m, x, y, 8, c, t)
    return m


PIECES = {
    "cantor": {"part": lambda: part(ORU), "cradle": cradle, "harp": harp, "tubes": tubes, "scores": scores, "desk": desk, "tea": tea},
    "chorale": {"part": lambda: part(ORU), "hearth": hearth, "stalls": stalls, "heart": heart, "tines_a": lambda: tines(0), "tines_b": lambda: tines(1),
                "shell": shell, "robes": robes, "coils": coils, "bench": bench, "scores": scores, "organ": organ, "mats": mats},
}
DECKS = {"cantor": cantor_deck, "chorale": chorale_deck}
