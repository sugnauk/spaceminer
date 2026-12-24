"""Galaxy at Large: the hand-drawn decks of the small ships (vx_sk_<ship>_*).
Same rules as ship_decks.py, which builds them; plans in
godot/src/stations/ship_decks_small.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| skiff | third-hand first ship, slept in | hammock, stove, junk |
| sparrow | stripped for speed | pod (sleeper), desk (the wing she flies on, cups) |
| prospector | a camper for one with a pan | cot, dinette, finds, sluice |
| cutter | drill workshop | bits (bench), cot, lunch, spare (drill), slurry |
| mule | a trucker's home | sleeper, diner, juke, shelf_w, shelf_e, trolley |
| pilgrim | two pilots, two drones, tea | cot, tea, cradle_a, cradle_b |
| kestrel | one pilot between scrambles | tally, missiles, chair, belts |
| hound | a hunter, a cell and a dog | board, dog, desk |
"""

from ship_decks import (HLX, WAR, K, M, S, Deck, body, cushion, cut_top, door, front, line3, mirrored, model, noise, np,
                        paint, rod, rr_mask, shell)

OPT, ATL, CRV = S["opt"], S["atl"], S["crv"]


def checks(d, mask, a, b, k=8):
    d.put(mask, a)
    d.put(mask & ((d.u // k + d.v // k) % 2 == 0), b)


def grain(d, seed):
    return np.random.RandomState(seed).rand(*d.c.shape)


def hazard(d, mask, a="ochre", b="hazard_k", k=3):
    d.put(mask, b)
    d.put(mask & (np.mod((d.X + d.Y) * k, 1) < 0.5), a)


def tread(d, mask, mat, step=8):
    """Little raised dashes, turned every other row."""
    a = (d.u // step + d.v // step) % 2 == 0
    p, q = d.u % step, d.v % step
    d.put(mask & ((a & (p == q)) | (~a & (p == step - 1 - q))) & (p > 1) & (p < step - 1), mat, 1)


def blob(d, x, y, a, b, k=0.3):
    return ((d.X - x) / a) ** 2 + ((d.Y - y) / b) ** 2 + k * np.sin(d.X * 9 + d.Y * 7) < 1


def small(cols, rows, base, nose=2, bridge=3):
    d = Deck(cols, rows, base)
    d.nose, d.fore = nose, nose + bridge
    return d


def bunk(m, s, w, l, frame, sheet, cover, stripe, fold=8):
    """A made-up cot, pillow to the north."""
    X, Y = K.xy(m)
    body(m, s, -w, -l, 0, w, l, 8, frame, r=3)
    m.box(-w, l - 3, 0, w, l, 19, frame)
    cushion(m, -w + 1, -l + 1, w - 1, l - 3, 7, 12, sheet, r=3)
    cushion(m, -w + 3, l - 15, w - 3, l - 4, 11, 16, "ivory2", r=3)
    q = rr_mask(m, -w, -l, w, l - 18, 3)
    m.g[q, 10:14] = M[cover]
    m.g[q & (np.floor(Y + 60) % 12 < 2), 13] = M[stripe]
    m.g[q & (Y > l - 18 - fold), 14] = M[sheet]
    return X, Y


# ================================================================ the Skiff


def skiff_deck():
    """Nobody has ever had the money to do this floor twice the same way."""
    d = small(3, 7, "floor3", 1, 2)
    al = d.area(0, 0, 3, 7)
    for x0, y0, x1, y1, c, t in ((0, 1, 1.4, 2.6, "opt_yellow2", None), (1.4, 1, 3, 3.1, "hdeck2", "hdeck"), (0, 2.6, 1.4, 4.2, "hdeck", "hdeck3"),
                                 (1.4, 3.1, 3, 4.5, "rusty", None), (0, 4.2, 1.1, 6.2, "hdeck2", None), (1.1, 4.5, 3, 5.7, "hdeck2", "hdeck3"), (0, 5.7, 3, 7, "floor3", "hdeck2")):
        q = d.area(x0, y0, x1, y1)
        d.put(q, c)
        if t:
            tread(d, q, t)
        d.put(q & ~d.area(x0 + 0.04, y0 + 0.04, x1 - 0.04, y1 - 0.04), "dark")
        d.bolts([(x0 + 0.13, y0 + 0.13), (x1 - 0.13, y0 + 0.13), (x0 + 0.13, y1 - 0.13), (x1 - 0.13, y1 - 0.13)])
    rug = d.area(1.05, 3.55, 1.98, 5.55, 0.1)                                # a runner cut from a cargo blanket
    d.put(rug, "blue2", 1)
    d.put(rug & (d.v % 16 < 3), "ochre")
    d.put(rug & (d.v % 16 == 8), "ivory2")
    d.put(d.line(1.9, 2.0, 2.35, 2.5, 0.12) | d.line(1.95, 2.45, 2.35, 2.05, 0.12), "ivory2")          # tape
    hazard(d, d.area(0.05, 6.72, 2.95, 6.98))
    d.put(blob(d, 2.5, 5.9, 0.35, 0.2), "grime")
    d.wear(al & (d.h == 0), "rust_streak", 16, 4, 0.3)
    return d


def hammock():
    """Slung from the ribs: striped canvas, a pillow, a paperback, bulbs."""
    m = model(32, 76, 44)
    X, Y = K.xy(m)
    for y in (-36, 34):
        m.box(-14, y, 0, -11, y + 3, 40, "opt_iron2")
        line3(m, (-12, y + 1, 34), (0, y * 0.8, 21), "ivory2", r=0.8)
    half = 12.5 * np.sqrt(np.clip(1 - (Y / 31.0) ** 2, 0, 1)) ** 0.6
    sag = 9 + 11 * (Y / 30.0) ** 2 + 4 * (X / 12.0) ** 2
    for i, j in zip(*np.nonzero((np.abs(X) < half) & (np.abs(Y) < 30))):
        k = int(sag[i, j])
        m.g[i, j, k:k + 2] = M["fabric_rust" if int(X[i, j] + 40) % 6 < 3 else "ivory"]
    m.ellipsoid((0, 19, 16), (8, 6, 4), "ivory")
    q = (np.abs(X) < half - 1) & (Y < 4) & (Y > -24)
    for i, j in zip(*np.nonzero(q)):
        k = int(sag[i, j]) + 2
        m.g[i, j, k:k + 2] = M["olive" if int(Y[i, j] + 60) % 9 else "olive2"]
    m.box(2, 6, 14, 8, 11, 16, "teal")
    m.box(2.6, 6.6, 15, 7.4, 10.4, 16.6, "ivory")
    for i in range(9):
        y = -32 + i * 8
        m.box(-14, y, 38 - (i % 4 in (1, 2)) * 2, -12, y + 2, 41 - (i % 4 in (1, 2)) * 2, "lamp_amber" if i % 2 else "lamp_white")
    line3(m, (-13, -34, 40), (-13, 35, 40), "dark", r=0.6)
    return m


def stove():
    """Breakfast on an ore crate: a coil ring, an egg on, a mug, a tin."""
    m = model(32, 30, 34)
    X, Y = K.xy(m)
    m.box(-12, -9, 0, 12, 10, 13, "wood_warm2")
    for z in (2, 7):
        front(m, -12, 12, z, z + 4, "wood_warm")
    front(m, -9, 5, 7, 11, "opt_yellow2")
    m.box(-13, -10, 13, 13, 11, 15, "steel2")
    rod(m, -4, -1, 7, 15, 17, "gunmetal")
    rod(m, -4, -1, 6, 17, 18, "ember")
    rod(m, -4, -1, 6.4, 18, 20, "dark")
    rod(m, -4, -1, 5.2, 19, 20, "gunmetal2")
    rod(m, -4, -1, 3.8, 19, 20.6, "ivory")
    rod(m, -3, -1, 1.6, 20, 21.6, "gold")
    line3(m, (2, -4, 20), (9, -9, 21), "bark2")
    rod(m, 8, 5, 2.4, 15, 20, "red2")
    rod(m, 8, 5, 1.5, 19, 20, "bark2")
    m.box(-11, 7, 15, -6, 10, 22, "olive")
    m.box(-2, 7, 15, 3, 10, 24, "ochre")
    return m


def junk():
    """Everything he owns that isn't bolted on: a red toolbox, a fan with a
    bent blade, a bucket of ore he swears is good."""
    m = model(30, 46, 28)
    m.box(-12, 4, 0, 10, 16, 10, "red")
    m.box(-12, 4, 6, 10, 16, 7, "red_dark")
    m.box(-6, 9, 10, 4, 11, 13, "steel")
    m.box(-11, 3, 7, -8, 4, 9, "steel")
    m.box(5, 3, 7, 8, 4, 9, "steel")
    rod(m, -4, -9, 8, 0, 12, "gunmetal")
    rod(m, -4, -9, 6.6, 10, 12, "dark")
    for x, y, c in ((-7, -11, "gold2"), (-2, -7, "rock2"), (-3, -12, "gold"), (-7, -6, "rock3"), (0, -10, "gold2")):
        m.ellipsoid((x, y, 12), (3, 3, 3), c)
    rod(m, 8, -16, 3, 0, 14, "ivory2")
    rod(m, 8, -16, 1.6, 14, 15, "red2")
    return m


# ================================================================ the Sparrow


def sparrow_deck():
    """Bare white panels, holes drilled in them to save weight, a racing
    stripe and her number."""
    d = small(5, 8, "hdeck3", 1, 2)
    al = d.area(0, 0, 5, 8)
    d.put(al, "ter_conc2")
    d.plates(al, (1.3, 3.7), (3.0, 4.7, 6.3), "hdeck2", "ivory2")
    for x0, y0, x1, y1 in ((0.12, 3.2, 1.2, 4.6), (3.8, 3.2, 4.9, 4.6), (0.12, 4.8, 1.2, 6.2), (3.8, 4.8, 4.9, 6.2), (0.12, 6.4, 1.2, 7.9), (3.8, 6.4, 4.9, 7.9)):
        q = d.area(x0, y0, x1, y1, 0.1)
        d.put(q & (np.hypot(d.u % 10 - 4.5, d.v % 10 - 4.5) < 2.7), "dark", -1)
    s = d.X - 2.5 - 0.35 * np.sin((d.Y - 1) * 0.55)                          # it sweeps a little
    d.put(al & (np.abs(s) < 0.62), "ivory")
    d.put(al & (s > -0.46) & (s < 0.1), "helix_cyan")
    d.put(al & (s > 0.2) & (s < 0.3), "blue2")
    d.text("07", 2.0, 5.15, 3, "ivory")
    d.put(d.area(1.4, 7.75, 3.6, 7.95) & ((d.u // 5 + d.v // 3) % 2 == 0), "dark")
    d.wear(al & (d.h == 0), "hdeck2", 14, 3, 0.4)
    return d


def pod():
    """A sleeper no bigger than it must be: a white shell, its lid slid back."""
    m = model(38, 78, 32)
    X, Y = K.xy(m)
    p = rr_mask(m, -16, -37, 16, 37, 15)
    m.g[p, 0:12] = M["helix_white2"]
    m.g[K.erode(p, 1), 12:14] = M["ivory2"]
    m.g[shell(p), 4:6] = M["helix_cyan"]
    inn = rr_mask(m, -11, -32, 11, 32, 10)
    m.g[inn, 8:14] = 0
    m.g[inn, 8] = M["fabric_oat"]
    m.g[shell(inn), 12] = M["helix_glow"]
    m.ellipsoid((0, 21, 11), (8, 6, 3.4), "ivory")
    q = K.erode(inn, 1) & (Y < 10)
    m.g[q, 9:12] = M["blue2"]
    m.g[q & (Y > 5), 11:13] = M["ivory"]
    m.g[q & (np.abs(X + Y * 0.25) < 1.3), 11] = M["helix_cyan"]
    lid = rr_mask(m, -14, -35, 14, -8, 13)
    hh = 16 + 6 * np.sqrt(np.clip(1 - (X / 15.0) ** 2, 0, 1))
    for i, j in zip(*np.nonzero(lid)):
        k = int(hh[i, j])
        edge = Y[i, j] > -10 or abs(X[i, j]) > 12.4
        if edge or int(Y[i, j] + 80) % 9 == 0:
            m.g[i, j, 13 if edge else k - 1:k] = M["helix_white2"]
        elif (int(X[i, j]) + int(Y[i, j])) % 2:
            m.g[i, j, k - 1] = M["glass"]
    m.box(-5, 33, 13, 5, 36, 17, "gunmetal")
    front(m, -4, 4, 14, 16, "cyan")
    return m


def trophies():
    """The wing she flies on, in a clamp to be sanded thinner; her cups, a
    stopwatch, a helmet."""
    m = model(36, 68, 34)
    X, Y = K.xy(m)
    body(m, HLX, -15, -32, 0, 12, 32, 12, "ivory2", "helix_white2", r=5, rim="helix_cyan")
    w = (np.abs(X + 2 + Y * 0.28) < 7.5 - np.abs(Y - 2) * 0.14) & (np.abs(Y - 2) < 19)
    m.g[w, 15:17] = M["helix_cyan"]
    m.g[w & (np.abs(X + 2 + Y * 0.28) < 2), 17] = M["ivory"]
    m.g[w & (Y > 14), 17] = M["red"]
    for y in (-8, 10):
        m.box(-6, y, 12, 1, y + 3, 15, "gunmetal2")
    for x, y, k, c in ((-9, 26, 3.2, "gold"), (-1, 27, 2.6, "steel"), (6, 26, 2.2, "gold2")):
        rod(m, x, y, k * 0.8, 12, 14, "dark")
        rod(m, x, y, 1, 14, 18, c)
        rod(m, x, y, k, 18, 23, c)
        rod(m, x, y, k - 1, 22, 23, "dark")
    m.ellipsoid((-4, -24, 17), (7, 7, 6.6), "helix_white")
    m.box(-9, -32, 15, 1, -29, 19, "glass")
    m.box(-5, -28, 23, -3, -19, 24, "red")
    rod(m, 8, -14, 2.4, 12, 14, "gold2")
    rod(m, 8, -14, 1.6, 13, 14.6, "ivory")
    m.box(4, -26, 12, 11, -19, 13, "ivory")
    return m


# ================================================================ the Prospector


def prospector_deck():
    """Orange lino gone pale where one man walks; sand off every moon."""
    d = small(5, 11, "hdeck2")
    br = d.area(0, 0, 5, 5)
    d.put(br, "hdeck2")
    tread(d, br, "hdeck")
    d.put(d.area(1.8, 3.6, 3.2, 4.6, 0.2), "bark2", 1)
    hab = d.area(0, 5, 5, 8)
    d.put(hab, "fabric_rust")
    a, b = d.u % 16 - 8, d.v % 16 - 8
    d.put(hab & (np.abs(np.abs(a) + np.abs(b) - 7) < 1), "bark2")
    d.put(hab & (np.abs(a) + np.abs(b) < 3), "ochre")
    n = grain(d, 5)
    d.put(hab & (np.abs(d.X - 2.5) < 0.42) & (n > 0.6), "ter_sand")
    rug = ((d.X - 4.05) / 0.86) ** 2 + ((d.Y - 7.1) / 0.72) ** 2              # a hide by the table
    d.put(hab & (rug + 0.16 * np.sin(np.arctan2(d.Y - 7.1, d.X - 4.05) * 5) < 1), "bark", 1)
    ho = d.area(0, 8, 5, 11)
    d.put(ho, "floor3")
    tread(d, ho, "hdeck2")
    d.plates(ho, (1.0, 4.0), (9.6,), "dark", "hdeck2")
    d.put(ho & (n > 0.35 + np.abs(d.X - 3.0) * 0.3 + (10.9 - d.Y) * 0.12), "ter_sand")
    d.put(d.area(1.1, 10.7, 3.9, 10.95) & (np.mod((d.X + d.Y) * 3, 1) < 0.5), "opt_yellow")
    for i in range(6):                                                       # dusty boot prints up from the ramp
        y = 10.4 - i * 0.62
        q = ((d.X - 2.38 - (i % 2) * 0.26) / 0.07) ** 2 + ((d.Y - y) / 0.13) ** 2 < 1
        d.put(q, "wood_warm" if y > 8 else "ter_sand")
    d.wear(ho & (d.h == 0), "rusty", 12, 6, 0.3)
    return d


def p_cot():
    """His cot: a red check blanket, a hat on the post, a lamp to read by."""
    m = model(36, 66, 34)
    X, Y = bunk(m, OPT, 14, 30, "wood_warm2", "ivory2", "red2", "bark2")
    q = rr_mask(m, -14, -30, 14, 12, 3)
    m.g[q & (np.floor(X + 60) % 9 < 2), 13] = M["bark2"]
    m.g[q & (np.floor(X + 60) % 9 < 2) & (np.floor(Y + 60) % 12 < 2), 13] = M["ochre"]
    rod(m, 9, 28, 6, 19, 20, "wood_warm")                                    # the hat
    m.ellipsoid((9, 28, 21), (3.6, 3.6, 3.6), "wood_warm")
    m.box(5.6, 24.4, 20, 12.4, 25, 21, "dark")
    m.box(-12, 27, 19, -8, 31, 26, "brass")
    m.box(-11.4, 26.6, 21, -8.6, 27.4, 25, "lamp_amber")
    m.box(-15, -34, 0, -6, -31, 9, "bark2")
    m.box(-4, -34, 0, 5, -31, 8, "bark")
    return m


def dinette():
    """A table for one and whoever turns up: a map held down by samples."""
    m = model(56, 48, 30)
    X, Y = K.xy(m)
    rod(m, 0, 2, 3, 0, 13, "opt_iron")
    t = np.hypot(X, (Y - 2) * 1.12) < 16
    m.g[t, 13:15] = M["wood_warm"]
    m.g[shell(t), 13:15] = M["wood_warm2"]
    mp = (np.abs(X + 3 + Y * 0.2) < 8.5) & (np.abs(Y - 2) < 8)
    m.g[mp, 15] = M["ivory2"]
    m.g[mp & (np.abs(np.hypot(X + 5, Y - 3) - 4) < 0.7), 15] = M["blue2"]
    m.g[mp & (np.abs(Y - 1 + X * 0.6) < 0.6), 15] = M["red"]
    for x, y, c in ((-9, 8, "crystal"), (3, -5, "gold"), (-12, -3, "rock3")):
        m.ellipsoid((x, y, 16), (2.6, 2.4, 2.8), c)
    rod(m, 9, 7, 3.4, 15, 22, "blue2")                                       # enamel coffee pot
    rod(m, 9, 7, 2, 22, 23, "ivory")
    line3(m, (12, 6, 18), (15, 4, 22), "blue2")
    rod(m, 9, -4, 2, 15, 19, "ivory")
    rod(m, 9, -4, 1.2, 18, 19, "bark2")
    for x, y, c in ((-20, -8, "opt_yellow2"), (18, -13, "rusty")):
        rod(m, x, y, 2, 0, 7, "opt_iron2")
        rod(m, x, y, 6, 7, 10, c)
        rod(m, x, y, 4.4, 9, 10, "bark2")
    return m


def finds():
    """His best finds on a shelf, each with its paper label."""
    m = model(32, 22, 40)
    m.box(-14, 4, 0, 14, 8, 36, "opt_iron")
    for z in (2, 13, 24):
        m.box(-14, -5, z, 14, 6, z + 2, "wood_warm2")
        front(m, -14, 14, z, z + 1, "wood_warm")
    for i, (x, z, r, c) in enumerate(((-9, 6, 4, "rock2"), (2, 6, 5, "rusty"), (10, 5, 3, "steel"), (-9, 18, 3.4, "crystal"), (-1, 17, 3, "gold"), (8, 18, 4, "oru_lilac"),
                                      (-8, 29, 4, "teal_glow_dim"), (3, 28, 3, "red"), (10, 28, 2.6, "rock_ice"))):
        m.ellipsoid((x, 0, z), (r, 3.4, r), c)
        front(m, x - 1, x + 2, z - z % 11 + (2 if z < 12 else 1), z - z % 11 + 3, "ivory", proud=1)
    m.box(-2, -4, 28, -1, -3, 34, "teal_glow")
    m.box(-6, -4, 28, -5, -3, 36, "teal_glow")
    return m


def sluice():
    """The washing trough: water over riffles, gravel, gold in the last one."""
    m = model(34, 66, 26)
    X, Y = K.xy(m)
    body(m, OPT, -13, -31, 0, 14, 31, 14, "opt_yellow2", r=0)
    inn = rr_mask(m, -10, -28, 11, 28, 2)
    m.g[inn, 6:14] = 0
    m.g[inn, 6:10] = M["liq_river"]
    n = noise(m, 4)
    m.g[inn & (n > 0.25) & (Y > 8), 9:11] = M["rock2"]
    m.g[inn & (n > 0.7) & (Y > 8), 11] = M["rock3"]
    m.g[inn & (n > 0.72) & (Y <= 8), 10] = M["rock4"]
    m.g[inn & (np.floor(Y + 60) % 9 == 0), 9:12] = M["opt_iron"]
    m.g[inn & (n > 0.72) & (Y < -14), 10] = M["gold"]
    line3(m, (-12, 33, 0), (-12, 29, 22), "copper", r=1.3)
    line3(m, (-12, 29, 22), (1, 22, 20), "copper", r=1.3)
    rod(m, 1, 22, 1.8, 11, 19, "liq_river")
    pan = np.hypot(X - 1, Y + 20) < 9                                        # the pan, left across it
    m.g[pan, 14] = M["steel2"]
    m.g[shell(pan), 15] = M["steel"]
    m.g[(np.hypot(X - 2, Y + 21) < 5) & (n > 0.4), 15] = M["ter_sand"]
    m.g[(np.hypot(X - 2, Y + 21) < 3) & (n > 0.6), 15] = M["gold"]
    return m


# ================================================================ the Cutter


def cutter_deck():
    """Rubber mats and rock dust; the drill's paint has come off on the floor."""
    d = small(5, 13, "floor3")
    br = d.area(0, 0, 5, 5)
    d.put(br, "floor3")
    d.put(br & (d.v % 6 == 0), "floor2")
    hab = d.area(0, 5, 5, 8)
    d.put(hab, "olive2")
    d.put(hab & (np.hypot(d.u % 8 - 3.5, d.v % 8 - 3.5) < 1.6), "olive", 1)
    d.put(hab & (np.abs(d.X - 2.5 + np.clip(d.Y - 6.6, 0, 2) * 0.72) < 0.4), "opt_iron2")
    wd = d.area(0, 8, 5, 11)
    d.put(wd, "hdeck2")
    tread(d, wd, "hdeck")
    d.grate(d.area(1.75, 9.15, 4.0, 10.65), step=5)
    q = d.area(1.62, 9.02, 4.13, 10.78, 0.12) & ~d.area(1.75, 9.15, 4.0, 10.65)
    hazard(d, q, "opt_yellow")
    ho = d.area(0, 11, 5, 13)
    d.put(ho, "floor3")
    d.plates(ho, (1.0, 4.0), (12.2,), "dark", "hdeck2")
    d.text("DRY", 1.55, 12.2, 3, "opt_yellow2")
    n = grain(d, 9)
    d.put((wd | ho) & (d.h == 0) & (n > 0.62 + np.abs(d.Y - 10.9) * 0.14), "rock2")
    d.put(d.area(0, 5, 5, 8) & (d.h == 0) & (n > 0.93), "rock2")
    d.wear(wd & (d.h == 0), "opt_yellow2", 10, 5, 0.6)
    hazard(d, d.area(1.05, 12.75, 3.95, 12.97), "opt_yellow")
    return d


def bits():
    """The bit bench: a wall of drill bits by size, one gap; a grinder and
    the one from the gap on the vice."""
    m = model(68, 28, 48)
    body(m, OPT, -31, -8, 0, 31, 9, 16, "opt_iron", "steel2", r=0)
    door(m, OPT, -29, -11, 2, 14)
    door(m, OPT, 11, 29, 2, 14)
    m.box(-32, 7, 16, 32, 11, 44, "opt_yellow2")
    front(m, -30, 30, 18, 42, "opt_iron2")
    for i in range(9):
        x = -27 + i * 6.6
        r = 1.2 + i * 0.22
        if i == 6:
            front(m, x - 2, x + 2, 24, 40, "opt_iron")
            continue
        for z in range(24, 41):
            k = max(0.7, r * min(1.0, (z - 21) / 8.0))
            m.box(x - k, 5, z, x + k, 7, z + 1, "steel" if z % 3 else "gunmetal2")
        m.box(x - 1.5, 5, 40, x + 1.5, 7, 43, "opt_yellow")
    rod(m, -20, -1, 4, 16, 22, "opt_yellow2")
    for x in (-27, -14):
        m.box(x, -5, 16, x + 3, 3, 25, "gunmetal")
    m.box(4, -4, 16, 14, 3, 20, "gunmetal")
    line3(m, (0, -1, 22), (22, -1, 22), "steel", r=2.2)
    line3(m, (22, -1, 22), (26, -1, 22), "opt_yellow", r=2.4)
    m.box(28, -2, 16, 31, 1, 27, "opt_iron2")
    m.box(20, -6, 26, 30, 1, 28, "lamp_white")
    return m


def c_cot():
    """Her cot, boots still on the end of it."""
    m = model(36, 66, 30)
    X, Y = bunk(m, OPT, 14, 30, "opt_iron", "fabric_oat", "olive2", "opt_yellow2", 5)
    m.g[rr_mask(m, -14, -30, 14, 12, 3) & (noise(m, 3) > 0.96), 13] = M["rock2"]
    for x in (-10, 0):
        m.box(x, -30, 14, x + 7, -20, 17, "dark")
        m.box(x, -25, 17, x + 7, -20, 24, "rusty")
        m.box(x + 1.5, -23.5, 23, x + 5.5, -21.5, 24, "dark")
    m.ellipsoid((6, 6, 16), (7, 6, 4.4), "opt_yellow")                       # hard hat, lamp still on
    m.box(3.5, -0.8, 15, 8.5, 1, 18, "lamp_white")
    return m


def lunch():
    """Lunch on a powder crate: a tin box, a flask, a radio with its aerial."""
    m = model(34, 40, 40)
    m.box(-13, -12, 0, 12, 12, 12, "red2")
    m.box(-13, -12, 10, 12, 12, 13, "red_dark")
    front(m, -9, 8, 3, 9, "ivory2")
    front(m, -6, 5, 5, 7, "red2")
    m.box(-10, -8, 13, 2, 0, 17, "steel")
    m.box(-9, -7, 16, 1, -1, 17, "wood_warm")
    m.box(-9, -4, 16, 1, -3, 17.6, "leaf3")
    rod(m, 8, -5, 2.4, 13, 22, "blue2")
    rod(m, 8, -5, 1.8, 22, 25, "ivory")
    m.box(-9, 4, 13, 7, 9, 22, "opt_yellow2")
    front(m, -7, -2, 15, 20, "dark")
    front(m, 0, 5, 17, 20, "lamp_amber")
    line3(m, (6, 8, 22), (11, 9, 37), "steel", r=0.6)
    rod(m, -6, -16, 3.6, 0, 9, "opt_iron")
    return m


def spare():
    """The spare drill head on its trestles, half its yellow paint gone."""
    m = model(74, 40, 40)
    gx, gy, gz = m._grid()
    for x in (-22, 14):
        m.box(x, -13, 0, x + 5, 13, 5, "opt_iron")
        m.box(x, -13, 5, x + 5, -9, 11, "opt_iron")
        m.box(x, 9, 5, x + 5, 13, 11, "opt_iron")
    rad = np.where(gx < -14, 13.0, 13.0 * np.clip((32 - gx) / 46.0, 0, 1))
    d2 = np.hypot(gy, gz - 18)
    ang = np.arctan2(gz - 18, gy)
    core = (d2 < rad) & (gx > -26) & (gx < 32)
    m.fill(core, "steel2")
    groove = np.mod(gx * 0.11 + ang / (2 * np.pi) * 2, 1.0)
    m.fill(core & (d2 > rad - 2.6) & (groove < 0.34), "dark")
    m.fill(core & (d2 > rad - 1.6) & (groove >= 0.34) & (groove < 0.48), "steel")
    m.fill(core & (gx < -14) & (d2 > 10) & (np.mod(gx, 6) < 3), "opt_yellow2")
    m.fill((d2 < 8) & (gx > -32) & (gx <= -26), "gunmetal")
    m.fill((d2 < 4) & (gx > -36) & (gx <= -32), "brass")
    m.fill((np.abs(gx + 20) < 1.4) & (d2 < 15.4) & (d2 > 12.4) & (gz > 16), "ochre")            # the lifting strap
    m.box(-21.5, -1.5, 32, -18.5, 1.5, 37, "steel")
    return m


def slurry():
    """What the drill coughs up: a sight glass of brown water, a pump."""
    m = model(30, 58, 36)
    X, Y = K.xy(m)
    m.box(-12, -27, 0, 12, 27, 4, "opt_iron")
    for y in (-13, 13):
        rod(m, 0, y, 11, 4, 26, "liq_murk" if y < 0 else "opt_yellow2")
        for z in (4, 24):
            rod(m, 0, y, 12, z, z + 3, "opt_iron2")
        rod(m, 0, y, 9, 27, 28, "liq_murk" if y < 0 else "opt_yellow2")
        if y > 0:
            rod(m, 0, y, 4, 27, 30, "gunmetal")
            m.box(-1, y - 5, 30, 1, y + 5, 31.5, "red")
    m.g[(np.hypot(X, Y + 13) < 9) & (noise(m, 8) > 0.9), 28] = M["ivory2"]
    line3(m, (-8, 12, 30), (-8, -12, 30), "copper", r=1.6)
    line3(m, (-8, 12, 26), (-8, 12, 30), "copper", r=1.6)
    line3(m, (-8, -12, 26), (-8, -12, 30), "copper", r=1.6)
    return m


# ================================================================ the Mule


def mule_deck():
    """A truck: rubber in the cab, green check lino behind it, ply in the box."""
    d = small(7, 14, "atlas_green2")
    br = d.area(0, 0, 7, 5)
    d.put(br, "bark2")
    d.put(br & (d.u % 5 == 0), "dark")
    d.put(d.area(2.6, 3.7, 4.4, 4.6, 0.12), "olive2", 1)
    hab = d.area(0, 5, 7, 8)
    checks(d, hab, "atlas_cream", "atlas_green", 12)
    n = grain(d, 6)
    d.put(hab & (np.abs(d.X - 3.0) < 0.5) & (n > 0.72), "atlas_cream2")
    d.put(d.area(0.1, 6.35, 2.2, 7.0, 0.1), "fabric_rust", 1)
    d.put(d.area(0.1, 6.35, 2.2, 7.0, 0.1) & (d.u % 9 < 2), "ochre")
    ho = d.area(0, 8, 7, 14)
    d.planks(ho, ("ter_sand", "wood_warm", "ter_sand"), "wood_warm2", 21, "y", 5)
    d.put(ho & (n > 0.93), "wood_warm2")
    for x in (1.12, 5.88):
        r = d.area(x - 0.09, 8.3, x + 0.09, 13.9)
        d.put(r, "steel2", 1)
        d.put(r & (d.v % 10 < 4), "dark", 0)
    d.text("LOAD", 2.72, 11.2, 3, "atlas_green2")
    d.text("LEVEL", 2.55, 12.05, 3, "atlas_green2")
    d.wear(d.area(2, 9, 5, 14), "bark2", 14, 9, 1.1)
    d.put(ho & (np.minimum(np.abs(d.X - 2.7), np.abs(d.X - 4.3)) < 0.1) & (d.Y > 12.6) & (n > 0.45), "soot")   # tyre marks
    hazard(d, d.area(2.05, 13.72, 4.95, 13.97), "atlas_cream")
    return d


def sleeper():
    """The sleeper behind the cab: a box bed, check curtains tied back, a
    string of cards from home."""
    m = model(70, 34, 50)
    X, Y = K.xy(m)
    m.box(-33, -13, 0, 33, 14, 10, "wood_warm2")
    for x in (-31, -9, 13):
        door(m, ATL, x, x + 18, 1, 9)
    m.box(-33, 11, 10, 33, 14, 44, "wood_warm")
    m.box(-33, -13, 10, -30, 14, 44, "wood_warm")
    m.box(30, -13, 10, 33, 14, 44, "wood_warm")
    cushion(m, -29, -11, 29, 10, 10, 15, "ivory2", r=3)
    q = rr_mask(m, -10, -12, 29, 11, 3)
    m.g[q, 14:17] = M["atlas_green"]
    m.g[q & ((np.floor(X + 60) % 10 < 3) ^ (np.floor(Y + 60) % 10 < 3)), 16] = M["atlas_cream"]
    cushion(m, -28, -7, -17, 8, 14, 19, "ivory", r=3)
    m.ellipsoid((-14, 4, 18), (3.4, 3, 3.6), "bark")                         # a bear
    m.ellipsoid((-14, 2, 21.6), (2.4, 2.2, 2.4), "bark")
    m.box(-33, -13, 42, 33, 14, 46, "wood_warm2")
    m.g[(np.abs(X) < 29) & (Y > -12) & (Y < 10), 42:46] = 0                  # no roof: you see in
    line3(m, (-32, -12, 44), (32, -12, 44), "brass")
    for x0, x1 in ((-30, -22), (23, 30)):
        for x in range(x0, x1):
            m.box(x, -13 + x % 2, 16, x + 1, -11 + x % 2, 43, "red2" if x % 4 < 2 else "ivory")
    for i, c in enumerate(("ivory", "ochre", "teal", "ivory", "red", "gold")):
        front(m, -20 + i * 7, -15 + i * 7, 32 - (i % 3 == 1) * 2, 38 - (i % 3 == 1) * 2, c)
    front(m, 24, 28, 28, 32, "lamp_amber", proud=1)
    return m


def diner():
    """The counter: red stools, pie under glass, coffee always on."""
    m = model(74, 52, 34)
    X, Y = K.xy(m)
    c = rr_mask(m, -33, -2, 33, 18, 9)
    m.g[c, 0:15] = M["ivory2"]
    for z in (3, 6, 9):
        m.g[shell(c), z] = M["red2"]
    m.g[c, 15:18] = M["steel"]
    m.g[K.erode(c, 2), 17] = M["atlas_cream"]
    m.g[K.erode(c, 2) & (noise(m, 6) > 0.94), 17] = M["steel2"]
    for x in (-22, 0, 22):
        rod(m, x, -14, 5, 0, 1.6, "steel2")
        rod(m, x, -14, 1.8, 1, 9, "steel")
        rod(m, x, -14, 7, 9, 11, "steel")
        rod(m, x, -14, 6.4, 11, 13, "red")
    rod(m, -14, 7, 6, 18, 20, "ivory")                                       # cherry pie, a slice out
    rod(m, -14, 7, 5, 20, 22, "ochre2")
    gx, gy, gz = m._grid()
    m.fill((np.hypot(gx + 14, gy - 7) < 4) & (gz >= 21) & (gz < 22), "red2")
    m.g[(np.hypot(X + 14, Y - 7) < 5.4) & (X > -14) & (Y < 7) & (X + 14 > -(Y - 7) * 0.6), 20:24] = 0
    m.box(10, 4, 18, 22, 14, 30, "steel2")
    front(m, 12, 20, 20, 25, "dark", sink=1)
    m.box(14, 1, 18, 19, 6, 23, "bark2")
    m.box(12, 8, 30, 20, 12, 31, "lamp_amber")
    for x, y, cc in ((-3, 3, "ivory"), (28, 6, "ivory"), (2, 9, "ivory")):
        rod(m, x, y, 2.1, 18, 22, cc)
        rod(m, x, y, 1.3, 21, 22, "bark2")
    for x, cc in ((-28, "red"), (-25, "gold")):
        rod(m, x, 9, 1.3, 18, 24, cc)
    return m


def juke():
    """The jukebox he took as payment. It plays four songs."""
    m = model(30, 24, 46)
    X, Y = K.xy(m)
    gx, gy, gz = m._grid()
    arch = (np.abs(gx) < 12) & (gy > -7) & (gy < 8) & ((gz < 28) | (np.hypot(gx, gz - 28) < 12))
    m.fill(arch, "wood_warm")
    m.fill(arch & (np.hypot(gx, np.maximum(gz - 28, 0)) > 9.4) & (gy < -5), "neon_amber")
    m.fill(arch & (np.abs(np.hypot(gx, np.maximum(gz - 28, 0)) - 8.4) < 1) & (gy < -5), "red")
    front(m, -7, 7, 22, 34, "dark")
    for i in range(4):
        front(m, -6, 6, 23 + i * 2.6, 24 + i * 2.6, ("ivory", "gold", "ivory", "neon_pink")[i])
    front(m, -7, 7, 4, 18, "brass")
    for x in range(-6, 7, 3):
        front(m, x, x + 1, 4, 18, "bark2")
    front(m, -8, 8, 19, 21, "ivory", proud=2)
    front(m, 3, 7, 19, 21, "red", proud=2)
    return m


def shelf():
    """Racks down the side of the box: parcels in every size, strapped in,
    a guitar and a pot plant going somewhere."""
    import random
    m = model(34, 124, 40)
    rnd = random.Random(12)
    for y in (-59, -21, 18, 56):
        m.box(-14, y, 0, -11, y + 3, 32, "steel2")
        m.box(9, y, 0, 12, y + 3, 22, "steel2")
    for z, x1 in ((3, 12), (17, 12)):
        m.box(-14, -59, z, x1, 59, z + 2, "atlas_green")
    cols = ("wood_warm", "wood_warm", "ochre2", "ivory2", "atlas_green2", "wood_warm", "blue2")
    for z in (5, 19):
        y = -55.0
        while y < 52:
            a = rnd.randint(9, 17)
            if z == 19 and -8 < y < 12:
                y += 10
                continue
            h, c, x0 = rnd.randint(7, 11) + (z > 9) * 2, rnd.choice(cols), rnd.randint(-13, -9)
            x1 = rnd.randint(5, 11)
            y1 = min(y + a, 56)
            m.box(x0, y, z, x1, y1 - 1, z + h, c)
            m.box(x0, (y + y1) / 2 - 1, z + h - 1, x1, (y + y1) / 2 + 1, z + h, "fabric_oat" if c != "ivory2" else "red2")
            m.box(x1 - 5, y + 2, z + h - 0.9, x1 - 1, y + 5, z + h, "ivory")
            y += a + rnd.randint(0, 2)
    m.ellipsoid((-2, -3, 21), (7, 7, 2.4), "wood_warm")                      # the guitar
    m.ellipsoid((-2, 7, 21), (5, 5, 2.4), "wood_warm")
    rod(m, -2, 0, 2, 22, 23.6, "dark")
    m.box(-3, 10, 21, -1, 15, 23, "bark2")
    for y in (-40, 38):
        line3(m, (-12, y, 33), (11, y, 33), "red", r=0.9)
    return m


def trolley():
    """The sack truck, half unloaded."""
    m = model(34, 40, 40)
    m.box(-10, -8, 1, 10, 4, 3, "steel2")
    for x in (-10, 8):
        line3(m, (x + 1, 5, 2), (x + 1, 12, 36), "red", r=1.2)
        m.cylinder((x - 1, 8, 4), 4, 4, "x", "dark")
    line3(m, (-9, 12, 36), (9, 12, 36), "dark", r=1.4)
    for z in (12, 24):
        line3(m, (-9, 7 + z * 0.14, z), (9, 7 + z * 0.14, z), "red", r=0.8)
    m.box(-9, -8, 3, 9, 5, 14, "wood_warm")
    m.box(-1, -8.6, 3, 1, 5, 14.6, "fabric_oat")
    m.box(-7, -6, 14, 8, 6, 23, "wood_warm")
    front(m, -4, 4, 16, 21, "ivory")
    front(m, -2, 2, 17, 20, "red")
    return m


# ================================================================ the Pilgrim


def pilgrim_deck():
    """Dark parquet and a navy runner with gold ends; the drones' floor is
    felt, so they never scratch."""
    d = small(5, 12, "bark2")
    for y0, y1 in ((0, 5), (5, 8)):
        q = d.area(0, y0, 5, y1)
        d.planks(q, ("bark2", "wood_warm2", "bark2"), "umbra_black", 6, "y", 8 + y0, slant=1.0 if y0 else 0.0)
        if y0:
            r = q & (np.floor(d.X * 2) % 2 == 0)
            d.planks(r, ("bark2", "wood_warm2", "bark2"), "umbra_black", 6, "y", 12, slant=-1.0)
    run = d.area(2.08, 5.05, 2.92, 7.95)
    d.put(run, "corv_navy", 1)
    d.put(run & (np.abs(np.abs(d.X - 2.5) - 0.33) < 0.03), "corv_gold")
    d.put(run & (np.abs(np.abs(d.X - 2.5) + np.abs(np.mod(d.Y, 0.8) - 0.4) - 0.2) < 0.03), "corv_gold")
    ho = d.area(0, 8, 5, 12)
    d.put(ho, "floor3")
    d.plates(ho, (1.55, 3.45), (), "corv_gold2")
    for x in (0.75, 4.25):
        q = d.area(x - 0.7, 9.1, x + 0.7, 11.0, 0.2)
        d.put(q, "corv_navy2", 1)
        d.put(q & ~d.area(x - 0.64, 9.16, x + 0.64, 10.94, 0.16), "corv_gold")
    aisle = d.area(1.6, 8, 3.4, 12)
    d.put(aisle & (d.v % 16 == 0), "floor2")
    c = np.hypot(d.X - 2.5, d.Y - 10.0)
    ang = np.degrees(np.arctan2(d.Y - 10.0, d.X - 2.5))
    d.put(aisle & (np.abs(c - 0.68) < 0.03), "corv_gold")                      # a compass rose
    d.put(aisle & (c < 0.62) & (np.abs(np.mod(ang + 45, 90) - 45) < (0.62 - c) * 34), "corv_gold")
    d.put(aisle & (c < 0.4) & (np.abs(np.mod(ang, 90) - 45) < (0.4 - c) * 40), "corv_gold2")
    d.put(d.area(1.6, 11.8, 3.4, 11.92), "corv_gold")
    d.wear(ho & (d.h == 0), "hdeck", 10, 4, 0.4)
    return d


def g_cot():
    m = model(36, 66, 34)
    X, Y = bunk(m, CRV, 14, 30, "wood_warm2", "ivory", "corv_navy", "corv_gold2", 9)
    q = rr_mask(m, -14, -30, 14, 3, 3)
    m.g[q & (np.hypot(X, Y + 13) < 7), 13] = M["corv_gold"]
    m.g[q & (np.hypot(X, Y + 13) < 5), 13] = M["corv_navy2"]
    m.box(-13, 27, 19, 13, 30, 22, "corv_gold2")
    m.box(8, 24, 19, 12, 28, 26, "brass")
    m.box(8.6, 23.6, 21, 11.4, 24.6, 25, "lamp_amber")
    m.box(-10, 25, 22, -4, 28, 28, "ivory2")
    m.box(-9, 24.6, 23, -5, 25.4, 27, "teal2")
    return m


def tea():
    """A low table and two floor cushions: whoever is not flying makes tea."""
    m = model(58, 50, 26)
    X, Y = K.xy(m)
    r = np.hypot(X / 27.0, Y / 23.0)
    m.g[r < 1, 0] = M["fabric_oat2"]
    m.g[(r < 1) & (np.floor(r * 9) % 3 == 0), 0] = M["corv_navy2"]
    for x, y, c, c2 in ((-17, -4, "corv_gold2", "ochre"), (17, -3, "red2", "fabric_rust")):
        cushion(m, x - 8, y - 9, x + 8, y + 8, 1, 6, c, r=4)
        m.g[(np.hypot(X - x, Y - y) < 2), 5] = M[c2]
    for x in (-7, 5):
        for y in (-7, 9):
            m.box(x, y, 1, x + 2, y + 2, 7, "bark2")
    t = rr_mask(m, -9, -9, 9, 13, 3)
    m.g[t, 7:9] = M["wood_warm"]
    m.g[shell(t), 7:9] = M["wood_warm2"]
    m.ellipsoid((0, 5, 12), (4.4, 4.4, 3.6), "gunmetal")
    rod(m, 0, 5, 1, 15, 17, "brass")
    line3(m, (4, 4, 11), (7, 3, 14), "gunmetal")
    for x in (-5, 5):
        rod(m, x, -4, 2.2, 9, 11, "ivory")
        rod(m, x, -4, 1.4, 10, 11, "ochre")
    rod(m, -18, 17, 3.4, 1, 6, "corv_navy")                                   # a little pine in a pot
    m.ellipsoid((-18, 17, 11), (5, 4.4, 4.4), "pine2")
    m.ellipsoid((-15, 16, 14), (3.4, 3, 2.6), "pine1")
    return m


def cradle(v=0):
    """A drone at rest in its cradle, plugged in: one long, one round."""
    m = model(48, 62, 38)
    X, Y = K.xy(m)
    gx, gy, gz = m._grid()
    for x in (-19, 16):
        m.box(x, -26, 1, x + 3, 26, 5, "corv_gold2")
        for y in (-22, 16):
            m.box(x, y, 5, x + 3, y + 6, 13, "gunmetal2")
            m.box(x, y, 12, x + 3, y + 6, 14, "corv_gold")
    if v == 0:
        m.ellipsoid((0, 0, 15), (13, 25, 9), "corv_navy")
        hull = m.g == M["corv_navy"]
        m.g[hull & (np.abs(gx) < 2.4)] = M["ivory"]
        m.g[hull & (np.abs(gy - 6) < 1)] = M["corv_gold"]
        m.ellipsoid((0, -21, 15), (6, 6, 5), "dark")
        m.ellipsoid((0, -24.6, 15), (3, 2.6, 3), "cyan")
        for s in (-1, 1):
            m.box(s * 9 - 4 + s * 5, -2, 15, s * 9 + 4 + s * 5, 12, 18, "corv_navy2")
            m.box(s * 9 - 3 + s * 5, 10, 14, s * 9 + 3 + s * 5, 14, 19, "gunmetal")
        m.box(-2, 16, 22, 2, 24, 28, "corv_gold")
    else:
        m.ellipsoid((0, -2, 16), (16, 16, 9), "ivory2")
        hull = m.g == M["ivory2"]
        rr = np.hypot(gx, gy + 2)
        m.g[hull & (np.abs(rr - 11) < 1)] = M["corv_navy"]
        m.g[hull & (rr < 5)] = M["corv_navy"]
        rod(m, 0, -2, 3, 23, 27, "lamp_amber")
        m.box(-3, -20, 13, 3, -16, 18, "dark")
        m.box(-2, -21, 14, 2, -19, 17, "lamp_green")
        for a in (35, 145, 215, 325):                                         # folded arms
            c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
            line3(m, (c * 12, -2 + s * 12, 18), (c * 19, -2 + s * 23, 15), "gunmetal", r=1.6)
            m.box(c * 19 - 2, -4 + s * 23, 10, c * 19 + 2, s * 23, 16, "corv_gold")
    line3(m, (0, 24, 12), (0, 30, 3), "dark", r=1.2)
    m.box(-4, 26, 0, 4, 31, 8, "gunmetal")
    front(m, -2, 2, 4, 6, "lamp_green")
    return m


# ================================================================ the Kestrel


def kestrel_deck():
    """Black deck, red arrows: out of the chair and into the seat in four
    seconds. The marks count the times it was needed."""
    d = small(5, 12, "floor")
    al = d.area(0, 0, 5, 12)
    d.put(al, "floor2")
    d.put(al & ((d.u + d.v) % 32 == 0), "floor")
    d.put(al & ((d.u - d.v) % 32 == 0), "floor")
    w = 0.95 - np.clip(d.Y - 5, 0, 6) * 0.03
    lane = al & (np.abs(d.X - 2.5) < w) & (d.Y > 4.8)
    d.put(lane, "floor3")
    d.put(al & (np.abs(np.abs(d.X - 2.5) - w) < 0.035) & (d.Y > 4.8), "war_red")
    for i, y in enumerate((9.7, 8.5, 7.3, 6.1)):
        k = 0.08 + i * 0.03
        d.put(lane & (np.abs(d.Y - y - np.abs(d.X - 2.5) * 0.9) < k), "war_red" if i > 1 else "war_red2")
    d.put(d.area(3.55, 6.3, 4.95, 8.35, 0.1), "umbra_black", 1)               # the mat the chair stands on
    d.put(d.area(3.55, 6.3, 4.95, 8.35, 0.1) & ((d.u % 6 == 0) | (d.v % 6 == 0)), "floor")
    q = d.area(0.05, 6.1, 1.35, 9.85) & ~d.area(0.13, 6.18, 1.27, 9.77)
    hazard(d, q)
    d.text("ARMED", 1.68, 10.35, 2, "war_red")
    hazard(d, d.area(1.05, 11.72, 3.95, 11.97))
    n = grain(d, 2)
    d.put(al & (d.Y > 10.6) & (n > 0.55 + (11.9 - d.Y) * 0.32), "soot")
    d.wear(al & (d.h == 0), "bare_metal", 22, 8, 0.5)
    return d


def tally():
    """Kills chalked on a scrap of somebody's wing, in fives."""
    m = model(32, 14, 40)
    m.box(-13, 2, 6, 13, 6, 36, "war_gun2")
    for x, z0 in ((-13, 30), (9, 6)):
        front(m, x, x + 4, z0, z0 + 6, "soot")
    front(m, -11, 11, 31, 34, "war_red")
    for r, z in enumerate((24, 17, 10)):
        for i in range(2 if r < 2 else 1):
            x = -10 + i * 11
            for k in range(4):
                front(m, x + k * 2, x + k * 2 + 1, z, z + 5, "ivory")
            for k in range(8):
                front(m, x - 1 + k, x + k, z + k * 0.6, z + k * 0.6 + 1, "ivory")
    front(m, 2, 3, 10, 15, "ivory")
    front(m, 4, 5, 10, 15, "ivory")
    m.box(-12, 0, 4, 12, 4, 6, "gunmetal")
    m.box(-4, -1, 6, 0, 1, 7, "ivory")
    return m


def missiles():
    """Four missiles on the loading sled, nose to the bow, one with a name."""
    m = model(42, 116, 36)
    gx, gy, gz = m._grid()
    for y in (-46, -4, 38):
        m.box(-18, y, 0, 18, y + 5, 6, "gunmetal2")
        m.box(-18, y, 6, -15, y + 5, 26, "war_gun")
        m.box(15, y, 6, 18, y + 5, 20, "war_gun")
    m.box(-18, -50, 2, -15, 48, 5, "war_red2")
    for x, z, c, s in ((-9, 12, "ivory2", 0), (8, 12, "war_gun", 3), (-9, 25, "war_gun", -2), (7, 24, "ivory2", 1)):
        d2 = np.hypot(gx - x, gz - z)
        y = gy - s
        m.fill((d2 < 5.4) & (y > -40) & (y < 32), c)
        m.fill((d2 < 5.4 * np.sqrt(np.clip((50 - y) / 18.0, 0, 1))) & (y >= 32) & (y < 50), "war_red")
        m.fill((d2 < 5.5) & (np.abs(y - 28) < 1.4), "ochre")
        m.fill((d2 < 5.5) & (np.abs(y + 18) < 1), "dark")
        m.fill((d2 < 4) & (y > -45) & (y <= -40), "dark")
        for a in range(4):
            c2, s2 = np.cos(np.pi / 4 + a * np.pi / 2), np.sin(np.pi / 4 + a * np.pi / 2)
            along = (gx - x) * c2 + (gz - z) * s2
            off = np.abs(-(gx - x) * s2 + (gz - z) * c2)
            m.fill((off < 0.8) & (along > 3) & (along < 5 + np.clip(-26 - y, 0, 4)) & (y > -40) & (y < -24), "war_red2")
    h = m.heights()
    X, Y = K.xy(m)
    for k, y in enumerate((14, 10, 6, 2, -2)):                               # chalk, "FOR IVY" near enough
        paint(m, (np.abs(X - 7 + (k % 2)) < 2.2) & (np.abs(Y - y) < 1) & (h > 26), "war_red")
    return m


def chair():
    """The ready chair: he sleeps in it, suit on, helmet where his hand is."""
    m = model(44, 62, 34)
    X, Y = K.xy(m)
    m.box(-10, -14, 0, 10, 12, 4, "gunmetal2")
    for i in range(12):                                                       # back, tipped away to the north
        cushion(m, -11, 6 + i, 11, 12 + i, 8 + i, 14 + i, "bark2", r=3)
    cushion(m, -11, -13, 11, 9, 5, 12, "bark2", r=3)
    m.g[(np.abs(X) < 9) & (np.floor(Y + 60) % 6 == 0) & (Y < 6) & (Y > -12), 11] = M["dark"]
    cushion(m, -9, -27, 9, -15, 6, 10, "bark2", r=3)
    cushion(m, -8, 16, 8, 23, 24, 28, "war_red2", r=3)
    for x in (-15, 11):
        cushion(m, x, -12, x + 4, 9, 8, 16, "bark2", r=1.5)
        m.box(x, -10, 15, x + 4, 7, 16, "war_red2")
    q = rr_mask(m, -9, -14, 13, 4, 3)
    m.g[q, 12:14] = M["olive2"]
    m.g[q & ((X + Y) % 9 < 1.5), 13] = M["olive"]
    m.ellipsoid((-17, -18, 6), (5.6, 5.6, 6), "war_gun")
    m.box(-21, -25, 3, -13, -22, 8, "lamp_red")
    m.box(-18, -21, 11, -16, -14, 12, "war_red")
    rod(m, 17, -20, 4.4, 0, 9, "gunmetal")
    rod(m, 17, -20, 1.8, 9, 13, "ivory")
    rod(m, 17, -20, 1.1, 12, 13, "bark2")
    return m


def belts():
    """Cannon belts folding down into their box, and the box of empties."""
    m = model(32, 60, 34)
    X, Y = K.xy(m)
    m.box(-11, -4, 0, 13, 27, 18, "war_gun")
    m.g[(np.abs(X - 1) < 9.6) & (Y > -2) & (Y < 25), 10:18] = 0
    for r in range(4):
        for k in range(8):
            x = -8 + k * 2.4
            m.box(x, 0 + r * 6, 9 + (k + r) % 3, x + 1.6, 5 + r * 6, 12 + (k + r) % 3, "brass")
            m.box(x, 4.4 + r * 6, 10 + (k + r) % 3, x + 1.6, 5.6 + r * 6, 11.4 + (k + r) % 3, "war_red")
    for k in range(9):
        z = 13 + 13 * np.sin(k / 8.0 * 3.1)
        m.box(-6, 12 + k * 1.8, z, 6, 13.2 + k * 1.8, z + 2, "brass")
    front(m, -9, 11, 3, 8, "war_red2")
    m.box(-10, -26, 0, 11, -8, 9, "olive2")
    m.g[(np.abs(X - 0.5) < 8.6) & (Y > -24) & (Y < -10), 5:9] = 0
    n = noise(m, 2)
    q = (np.abs(X - 0.5) < 8.6) & (Y > -24) & (Y < -10)
    m.g[q, 5] = M["brass"]
    m.g[q & (n > 0.5), 6] = M["copper"]
    m.g[q & (n > 0.75), 7] = M["brass"]
    return m


# ================================================================ the Hound


def hound_deck():
    """Drain and grating by the cell, dog hair and boot marks everywhere else."""
    d = small(5, 10, "floor3")
    al = d.area(0, 0, 5, 10)
    d.put(al, "floor3")
    d.plates(al, (2.0,), (3.4, 6.95, 8.6), "dark", "hdeck2")
    d.put(d.area(0, 5, 2.02, 7), "ter_conc")
    d.put(d.area(0, 5, 2.02, 7) & (grain(d, 3) > 0.9), "floor3")
    d.grate(d.area(0.6, 7.03, 1.5, 7.3), step=4)
    d.put(d.area(2.04, 5.05, 2.12, 7.0), "ochre")
    rug = d.area(3.35, 6.95, 4.95, 8.75, 0.2)                                 # the dog's rug
    d.put(rug, "fabric_rust", 1)
    d.put(rug & ~d.area(3.45, 7.05, 4.85, 8.65, 0.16), "ivory2")
    a, b = d.X - 4.15, d.Y - 7.85
    d.put(rug & (np.abs(np.abs(a) + np.abs(b) - 0.5) < 0.04), "ochre")
    n = grain(d, 11)
    d.put(rug & (n > 0.9), "bark")
    for i in range(7):                                                       # paw prints, wherever he went
        x, y = 2.9 + 0.3 * np.sin(i * 1.4), 9.6 - i * 0.62
        for ox, oy, r in ((0, 0.04, 0.05), (-0.07, -0.05, 0.028), (0, -0.085, 0.028), (0.07, -0.05, 0.028)):
            d.put(np.hypot(d.X - x - ox, d.Y - y - oy) < r, "bark2")
    hazard(d, d.area(1.05, 9.72, 3.95, 9.97), "war_red")
    d.wear(al & (d.h == 0), "bare_metal", 18, 5, 0.4)
    return d


def board():
    """Who she is after: faces, prices, red string, two crossed out."""
    m = model(34, 12, 42)
    m.box(-15, 1, 8, 15, 5, 40, "bark2")
    front(m, -14, 14, 10, 39, "wood_warm")
    for i, (x, z, c) in enumerate(((-12, 28, "ivory"), (-3, 27, "ivory2"), (6, 29, "ivory"), (-11, 14, "ivory2"), (-1, 13, "ivory"), (7, 15, "ivory2"))):
        front(m, x, x + 7, z, z + 9, c, proud=1)
        front(m, x + 2, x + 5, z + 4, z + 8, ("bark", "umbra_violet", "olive2", "rusty", "blue2", "bark")[i], proud=1)
        front(m, x + 1, x + 6, z + 1, z + 2, "dark")
        if i in (1, 3):
            for k in range(7):
                front(m, x + k, x + k + 1, z + 1 + k, z + 2 + k, "red", proud=1)
                front(m, x + 6 - k, x + 7 - k, z + 1 + k, z + 2 + k, "red")
    for a, b in (((-9, 36), (9, 37)), ((9, 37), (3, 21)), ((3, 21), (-8, 36))):
        for k in range(24):
            t = k / 23.0
            front(m, a[0] + (b[0] - a[0]) * t, a[0] + (b[0] - a[0]) * t + 0.9, a[1] + (b[1] - a[1]) * t, a[1] + (b[1] - a[1]) * t + 0.9, "red")
    return m


def dog():
    """The hound herself, asleep on her bed, and her bowl."""
    m = model(50, 48, 24)
    X, Y = K.xy(m)
    bed = rr_mask(m, -19, -15, 19, 17, 13)
    m.g[bed, 0:8] = M["war_red2"]
    m.g[K.erode(bed, 1), 8] = M["war_red2"]
    inn = K.erode(bed, 6)
    m.g[inn, 4:9] = 0
    m.g[inn, 3] = M["fabric_oat"]
    fur, dk = "wood_warm", "bark2"
    m.ellipsoid((2, 3, 8), (11, 8, 6), fur)                                   # curled up: back, haunch, neck
    m.ellipsoid((9, -1, 8), (6.4, 6.4, 5.4), fur)
    m.ellipsoid((-7, 0, 8), (6, 6, 5), fur)
    m.g[(np.hypot(X - 2, (Y - 5) * 1.6) < 9), 13:15] = np.where(m.g[(np.hypot(X - 2, (Y - 5) * 1.6) < 9), 13:15] > 0, M[dk], 0)
    m.ellipsoid((-7, -7, 9), (5, 4.4, 4), fur)                                # head on her paws
    m.ellipsoid((-1.4, -9, 7.6), (4.4, 2.8, 2.8), "ter_sand")
    m.ellipsoid((2.6, -9, 8), (1.3, 1.3, 1.3), "dark")
    m.ellipsoid((-10, -4, 11), (2.6, 3.4, 2.2), dk)                           # ears
    m.ellipsoid((-7, -11, 9), (2.6, 1.6, 3), dk)
    m.box(-11, -5, 9, -9, -1, 13, "red")
    for a in range(12):                                                       # tail round her nose
        t = np.radians(-10 - a * 9)
        m.ellipsoid((2 + 14 * np.cos(t), 1 + 11 * np.sin(t), 6), (1.8, 1.8, 1.8), dk if a > 8 else fur)
    rod(m, 19, -18, 4.6, 0, 5, "steel")
    rod(m, 19, -18, 3.4, 4, 5, "rusty")
    m.box(-22, -20, 0, -13, -18, 2.4, "ivory")                                # a bone
    for x in (-23, -13):
        m.ellipsoid((x, -19, 1.4), (1.8, 2.4, 1.8), "ivory")
    return m


def desk():
    """Case files, handcuffs, a lamp bent low, noodles gone cold."""
    m = model(40, 62, 34)
    X, Y = K.xy(m)
    body(m, WAR, -17, -28, 0, 10, 28, 14, "war_gun", "gunmetal", r=3, rim="war_red2")
    for i, (x, y, c) in enumerate(((-8, -8, "wood_warm"), (-7, -7, "ivory"), (-9, 4, "wood_warm"), (1, -2, "ivory2"))):
        m.box(x, y, 14 + i * 0.6, x + 8, y + 10, 15 + i * 0.6, c)
    m.box(-6, -5, 16, -2, -1, 17.6, "bark")
    for y in (-18, -13):
        q = np.abs(np.hypot(X + 2, Y - y) - 2.4) < 0.9
        m.g[q, 14:16] = M["steel"]
    rod(m, -11, -21, 4, 14, 19, "ivory")
    rod(m, -11, -21, 3, 18, 19.6, "gold")
    line3(m, (-9, -21, 20), (-3, -25, 23), "bark2", r=0.6)
    rod(m, -13, 23, 2.6, 14, 16, "dark")
    line3(m, (-13, 23, 16), (-11, 21, 28), "gunmetal2")
    line3(m, (-11, 21, 28), (-3, 12, 26), "gunmetal2")
    rod(m, -2, 11, 4, 22, 26, "war_red2")
    rod(m, -2, 11, 3, 21, 22, "lamp_amber")
    m.g[(np.hypot(X + 2, Y - 8) < 7) & (m.heights() == 14), 13] = M["steel"]
    m.box(2, 16, 14, 8, 25, 21, "war_gun2")                                   # the scanner, listening
    front(m, 3, 7, 16, 19, "lamp_red")
    rod(m, 15, -2, 1.6, 0, 8, "gunmetal2")
    rod(m, 15, -2, 5, 8, 11, "war_red2")
    return m


PIECES = {
    "skiff": {"hammock": hammock, "stove": stove, "junk": junk},
    "sparrow": {"pod": pod, "trophies": trophies},
    "prospector": {"cot": p_cot, "dinette": dinette, "finds": finds, "sluice": sluice},
    "cutter": {"bits": bits, "cot": c_cot, "lunch": lunch, "spare": spare, "slurry": slurry},
    "mule": {"sleeper": sleeper, "diner": diner, "juke": juke, "shelf": shelf, "shelf_e": lambda: mirrored(shelf()), "trolley": trolley},
    "pilgrim": {"cot": g_cot, "tea": tea, "cradle_a": cradle, "cradle_b": lambda: cradle(1)},
    "kestrel": {"tally": tally, "missiles": missiles, "chair": chair, "belts": belts},
    "hound": {"board": board, "dog": dog, "desk": desk},
}
DECKS = {"skiff": skiff_deck, "sparrow": sparrow_deck, "prospector": prospector_deck, "cutter": cutter_deck, "mule": mule_deck,
         "pilgrim": pilgrim_deck, "kestrel": kestrel_deck, "hound": hound_deck}
