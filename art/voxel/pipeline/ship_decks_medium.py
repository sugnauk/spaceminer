"""Galaxy at Large: the hand-drawn decks of the medium ships (vx_sk_<ship>_*).
Same rules as ship_decks.py, which builds them; plans in
godot/src/stations/ship_decks_medium.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| packhorse | a freight yard with a kitchen | slab (table), office, gantry, box (a container the crew sleep in), cot_a, cot_b, fork, pallets |
| lodestar | the ore catcher | eye (the pit under the tractor ring), geode (table), tub, washing, game, cot_a..c, hopper, hopper_e, belt |
| scrapjaw | a breaker's yard | fan (table), arcade, podbed, wreck, press, piles, claw |
| lifeline | a small hospital | nook (sofa), cards, cot_a, cot_b, theatre, tank, litters, scrub |
"""

from ship_decks import (HLX, K, M, S, Deck, body, cushion, door, front, leaves, line3, mirrored, model, noise, np, rod, rr_mask,
                        shell)
from ship_decks_small import blob, bunk, grain, hazard, small, tread

OPT, ATL = S["opt"], S["atl"]


def frame(d, x0, y0, x1, y1, w, mat, r=0.0, up=None):
    q = d.area(x0, y0, x1, y1, r) & ~d.area(x0 + w, y0 + w, x1 - w, y1 - w, max(0.0, r - w))
    d.put(q, mat, up)
    return q


def cot(s, fr, sheet, cover, stripe, extra=None, fold=8):
    m = model(36, 66, 36)
    bunk(m, s, 14, 30, fr, sheet, cover, stripe, fold)
    if extra:
        extra(m)
    return m


def bush(m, blobs, seed, mats=("leaf1", "leaf2", "leaf3")):
    """Leafy balls, each (x, y, z, size)."""
    leaves(m, [((x, y, z), (k, k, k * 0.8)) for x, y, z, k in blobs], seed, mats)


def stool(m, x, y, mat, h=11, r=6):
    rod(m, x, y, 2, 0, h - 2, "steel2")
    rod(m, x, y, r, h - 2, h, mat)


def mug(m, x, y, z, mat="ivory"):
    rod(m, x, y, 2.1, z, z + 4, mat)
    rod(m, x, y, 1.2, z + 3, z + 4, "bark2")


# ================================================================ the Packhorse


def packhorse_deck():
    """A freight yard: bays with numbers, lock sockets, tyre marks. The
    kitchen floor is old conveyor belt, laid edge to edge."""
    d = small(11, 26, "hdeck2")
    br = d.area(0, 0, 11, 5)
    d.planks(br, ("wood_warm2", "bark"), "bark2", 10, "x", 3)
    d.put(d.area(4.3, 3.6, 6.7, 4.6, 0.15), "atlas_green2", 1)
    hab = d.area(0, 5, 11, 9)
    d.put(hab, "bark2")
    d.put(hab & (d.v % 24 < 2), "umbra_black")
    d.put(hab & (d.v % 24 > 1) & (d.v % 4 == 0), "dark")
    for x, y in ((1.2, 6.6), (4.4, 7.9), (7.0, 8.3), (9.4, 6.5)):
        d.put(hab & (d.v % 24 > 3) & (np.abs(d.X - x) < 0.35) & (np.abs(d.Y - y) < 0.35), "atlas_green2")
    of = d.area(7.7, 5.0, 11, 7.6)                                               # carpet in the office corner
    d.put(of, "olive")
    d.put(of & (np.mod(d.X + d.Y, 0.5) < 0.06), "olive2")
    d.put(d.area(7.62, 5, 7.7, 7.68) | d.area(7.62, 7.6, 11, 7.68), "brass")
    ho = d.area(0, 9, 11, 26)
    d.put(ho, "hdeck2")
    d.plates(ho, (1.5, 4.0, 7.0, 9.5), (10.9, 13.1, 15.4, 17.2, 19.3, 21.6, 23.9), "dark", "hdeck")
    lane = d.area(3.55, 9, 7.45, 26)
    d.put(lane, "floor3")
    tread(d, lane, "hdeck2")
    n = grain(d, 4)
    for x0, x1, name in ((0, 3, "A"), (8, 11, "B")):
        q = d.area(x0 + 0.06, 11.0, x1 - 0.06, 17.0)
        d.put(q & (n > 0.2), "atlas_green2")
        frame(d, x0 + 0.06, 11.0, x1 - 0.06, 17.0, 0.07, "atlas_cream2")
        for k in range(3):
            y = 11 + k * 2
            d.put(d.area(x0 + 0.06, y - 0.03, x1 - 0.06, y + 0.03), "atlas_cream2")
            d.text(name + "124"[k], x0 + 0.75, y + 0.55, 4, "atlas_cream2", n > 0.25)
        for i in range(4):
            for j in range(4):
                x, y = x0 + 0.12 + i * 0.92, 11.1 + j * 1.95
                d.put(d.area(x - 0.08, y - 0.08, x + 0.08, y + 0.08), "steel2", 1)
                d.put(d.area(x - 0.04, y - 0.03, x + 0.04, y + 0.03), "dark", -1)
    for x in (4.45, 6.35):                                                    # the truck turns in the same place every time
        q = np.abs(d.X - x - 1.5 * np.clip((d.Y - 18.5) / 2.4, 0, 1) ** 2 * (d.Y < 22)) < 0.12
        d.put(lane & q & (d.v % 6 < 4) & (n > 0.3), "soot")
    d.put(ho & (d.h == 0) & blob(d, 9.4, 21.4, 0.5, 0.3), "grime")
    hazard(d, d.area(3.6, 25.6, 7.4, 25.96), "atlas_cream")
    hazard(d, d.area(0, 17.5, 11, 17.7), "ochre")
    d.wear(ho & (d.h == 0), "hdeck", 40, 9, 0.8)
    d.wear(ho & (d.h == 0), "rust_streak", 14, 2, 0.4)
    return d


def slab():
    """The kitchen table is a container door on two oil drums: its lock bars,
    its number, breakfast for four."""
    m = model(112, 62, 30)
    X, Y = K.xy(m)
    for x in (-26, 26):
        rod(m, x, 2, 9, 0, 13, "rusty")
        for z in (3, 9):
            rod(m, x, 2, 9.6, z, z + 1, "bark2")
    t = (np.abs(X) < 42) & (np.abs(Y - 2) < 14)
    m.g[t, 13:16] = M["atlas_green"]
    m.g[t & (np.floor(X + 100) % 8 < 2), 15] = M["atlas_green2"]
    for y in (-6, 10):
        m.box(-41, y - 1, 16, 41, y + 1, 17, "steel2")
        m.box(-5, y - 2, 16, 4, y + 2, 18, "steel")
    m.g[shell(t), 13:16] = M["atlas_cream2"]
    for x, y, c in ((-30, 5, "ivory"), (-14, -3, "ivory"), (14, 6, "ivory"), (31, -2, "ivory")):
        rod(m, x, y, 5, 16, 18, c)
        rod(m, x, y, 3.4, 17, 18.6, "ochre2" if x < 0 else "wood_warm")
    m.ellipsoid((-14, -3, 19), (2.2, 2, 1.6), "gold")
    rod(m, 0, 2, 4.4, 16, 24, "blue2")
    rod(m, 0, 2, 3, 24, 25.6, "ivory")
    for x, y, c in ((-22, -5, "red2"), (22, -3, "ivory"), (7, 9, "ochre")):
        mug(m, x, y, 16, c)
    for x, y, c in ((-24, -21, "atlas_cream2"), (3, -22, "red2"), (28, -20, "atlas_cream2"), (-50, 3, "ochre"), (50, 0, "atlas_cream2")):
        stool(m, x, y, c)
    return m


def office():
    """Dispatch: a desk under a board of keys and dockets, a fan, a fern."""
    m = model(92, 50, 48)
    body(m, ATL, -40, -6, 0, 40, 14, 15, "wood_warm2", "wood_warm", r=0)
    for x0, x1 in ((-38, -20), (20, 38)):
        for z in (2, 8):
            door(m, ATL, x0, x1, z, z + 5)
    m.box(-41, 14, 0, 41, 18, 44, "wood_warm2")
    front(m, -39, 39, 18, 42, "ter_sand")
    for i in range(11):
        x = -36 + i * 6.8
        z = 33 - (i * 5 % 4)
        front(m, x, x + 5, z, z + 7, ("ivory", "atlas_cream", "ochre", "ivory")[i % 4])
        front(m, x + 1, x + 4, z + 3, z + 4, "bark2")
        if i % 3:
            front(m, x + 1, x + 3, 22, 26, "brass", proud=1)
            front(m, x + 1, x + 2, 20, 22, ("red", "blue2")[i % 2], proud=1)
    m.box(-12, 4, 15, 10, 8, 30, "gunmetal2")
    front(m, -10, 8, 18, 28, "window_dim")
    for i in range(4):
        front(m, -8, 2 + i * 5 % 7, 19 + i * 2.4, 20 + i * 2.4, "lamp_amber")
    m.box(-9, -4, 15, 7, 1, 16.5, "ivory2")
    m.box(-35, -3, 15, -20, 7, 18, "ivory")
    m.box(-33, -4, 18, -21, 6, 20, "atlas_cream2")
    rod(m, 28, 6, 5, 15, 20, "copper")
    bush(m, ((28, 6, 27, 9), (23, 2, 23, 5), (34, 3, 24, 5)), 5)
    mug(m, 15, 0, 15, "red2")
    rod(m, 0, -16, 3, 0, 9, "gunmetal")
    cushion(m, -8, -23, 8, -9, 9, 13, "bark", r=4)
    m.box(-7, -24, 12, 7, -21, 22, "bark")
    return m


def gantry(side):
    """The yard crane, one half (a texture holds no wider): a beam from wall
    to wall on wheels, its trolley left over bay B with the hook down."""
    m = model(178, 28, 50)
    k = 87.5 * side                                                          # x of the ship's middle is -k here
    x = side * 78
    m.box(x - 5, -13, 0, x + 5, 13, 5, "dark")
    for y in (-9, 9):
        m.box(x - 3, y - 2, 5, x + 3, y + 2, 36, "opt_yellow2")
    for z in range(8, 34, 9):
        line3(m, (x, -8, z), (x, 8, z + 8), "ochre", r=0.8)
    m.box(-88, -6, 36, 88, 6, 44, "opt_yellow2")
    m.box(-88, -7, 43, 88, 7, 45, "opt_yellow")
    front(m, -88, 88, 38, 39, "ochre")
    for x in range(-88, 88, 16):
        front(m, x, x + 6, 40, 42, "dark")
    if side < 0:
        return m
    m.box(84 - k, -11, 40, 108 - k, 11, 49, "atlas_green2")
    front(m, 90 - k, 95 - k, 42, 45, "lamp_amber")
    for x in (93, 99):
        line3(m, (x - k, -9, 20), (x - k, -9, 40), "steel", r=0.7)
    m.box(90 - k, -12, 16, 102 - k, -6, 21, "red2")
    line3(m, (96 - k, -9, 16), (96 - k, -9, 11), "steel", r=1.4)
    line3(m, (96 - k, -9, 11), (91 - k, -9, 10), "steel", r=1.4)
    return m


def box():
    """The bunkhouse: a container nobody claimed, its lid cut off, papered
    inside, a window sawn in one end and lights strung round."""
    m = model(106, 150, 40)
    X, Y = K.xy(m)
    al = (np.abs(X) < 50) & (np.abs(Y) < 72)
    m.g[al, 0:2] = M["wood_warm"]
    m.g[al & (np.floor(Y + 100) % 7 == 0), 1] = M["bark"]
    rug_ = ((X - 14) / 22.0) ** 2 + ((Y + 4) / 34.0) ** 2
    for k, c in enumerate(("red2", "ivory2", "atlas_green", "ochre", "red2")):
        m.g[rug_ < 1 - k * 0.2, 2] = M[c]
    m.box(-51, 68, 0, 51, 73, 34, "rusty")                                    # the north end
    m.box(-51, -73, 0, -46, 73, 28, "rusty")
    m.box(46, 26, 0, 51, 73, 28, "rusty")
    m.box(46, -73, 0, 51, -34, 28, "rusty")
    m.box(-51, -73, 0, 51, -69, 13, "rusty")
    for x in range(-48, 50, 8):
        front(m, x, x + 3, 2, 11, "fabric_rust")
    q = np.zeros_like(al)
    q |= (np.abs(X) < 51) & (Y > 68) & (Y < 73) | (X < -46) & (X > -51) & (np.abs(Y) < 73)
    q |= (X > 46) & (X < 51) & ((Y > 26) | (Y < -34)) & (np.abs(Y) < 73)
    m.g[q & (np.floor(X + Y + 200) % 9 < 1), 27] = M["bark2"]
    for x in range(-45, 46):                                                  # paper: faded stripes
        m.box(x, 67, 8, x + 1, 68, 33, "atlas_cream2" if x % 8 < 5 else "atlas_green")
    m.box(-45, 66, 4, 46, 68, 8, "wood_warm2")
    m.box(2, 66, 15, 28, 68, 30, "bark")
    m.box(4, 65.6, 17, 26, 67, 28, "blue2")
    m.box(14, 65.4, 17, 16, 67, 28, "bark")
    for x0 in (0, 25):
        m.box(x0, 65, 14, x0 + 5, 67, 31, "red2")
    for i in range(12):
        x = -44 + i * 8
        m.box(x, 65, 34 - (i % 4 in (1, 2)) * 2, x + 2, 67, 37 - (i % 4 in (1, 2)) * 2, "lamp_amber")
    m.box(18, 50, 2, 44, 66, 14, "wood_warm2")                               # a chest with a record player on it
    front(m, 20, 42, 4, 12, "wood_warm")
    m.box(20, 52, 14, 36, 64, 17, "red2")
    rod(m, 27, 58, 5, 17, 18, "umbra_black")
    rod(m, 27, 58, 1.6, 17, 18.6, "ochre")
    rod(m, 41, 57, 2.4, 14, 22, "brass")
    rod(m, 41, 57, 4, 22, 27, "lamp_amber")
    m.box(24, -66, 2, 45, -48, 9, "atlas_green2")
    m.box(26, -64, 9, 40, -52, 12, "fabric_oat")
    for y, c in ((-60, "red2"), (-54, "bark"), (-46, "bark")):
        m.box(4, y, 2, 14, y + 4, 6, c)
    return m


def fork():
    """The little fork truck, tines down, a dog-eared seat."""
    m = model(56, 96, 46)
    m.box(-15, -22, 5, 15, 20, 16, "opt_yellow2")
    m.box(-15, -34, 5, 15, -20, 21, "opt_yellow")
    front(m, -11, 11, 8, 17, "dark")
    front(m, -13, -9, 17, 20, "lamp_red")
    front(m, 9, 13, 17, 20, "lamp_red")
    hz = np.arange(-15, 15)
    for x in hz:
        front(m, x, x + 1, 5, 7, "ochre" if (x + 60) % 6 < 3 else "dark")
    for x in (-19, 13):
        for y in (-22, 12):
            m.cylinder((x, y, 6), 6, 6, "x", "dark")
    cushion(m, -8, -16, 8, -1, 16, 20, "bark", r=3)
    m.box(-8, -19, 18, 8, -15, 28, "bark")
    line3(m, (0, 12, 16), (0, 5, 25), "gunmetal", r=1)
    q = np.abs(np.hypot(*(np.array(K.xy(m)) - np.array([0, 4]).reshape(2, 1, 1))) - 4.4) < 1
    m.g[q, 25] = M["dark"]
    for x in (-10, 8):
        m.box(x, 21, 1, x + 3, 25, 42, "gunmetal")
        m.box(x, 25, 1, x + 4, 46, 3, "steel")
    for z in (12, 38):
        m.box(-12, 22, z, 13, 26, z + 3, "gunmetal2")
    for x in (-13, 11):
        for y in (-17, 15):
            m.box(x, y, 16, x + 2, y + 2, 38, "opt_iron")
    for y in (-17, 15):
        m.box(-13, y, 38, 13, y + 2, 40, "opt_iron")
    for x in (-13, 11):
        m.box(x, -17, 38, x + 2, 17, 40, "opt_iron")
    rod(m, 6, -16, 2.4, 40, 44, "lamp_amber")
    return m


def pallets():
    """Empty pallets stacked the way a tired person stacks them, straps on a
    hook, a broom."""
    m = model(52, 60, 40)
    X, Y = K.xy(m)
    for i in range(5):
        a = (0.0, 0.08, -0.05, 0.14, -0.1)[i]
        u, v = X * np.cos(a) + (Y - 2) * np.sin(a), (Y - 2) * np.cos(a) - X * np.sin(a)
        q = (np.abs(u) < 18) & (np.abs(v) < 20)
        z = i * 5
        m.g[q & (np.abs(np.abs(v) - 17) < 3) | q & (np.abs(v) < 2), z:z + 3] = M["bark"]
        m.g[q & (np.floor(u + 60) % 7 < 5), z + 3:z + 5] = M["wood_warm" if i % 2 else "ter_sand"]
    q = np.abs(np.hypot(X + 4, Y + 1) - 7) < 1.8
    m.g[q, 25:27] = M["ochre"]
    q = np.abs(np.hypot(X - 3, Y - 5) - 6) < 1.6
    m.g[q, 27:29] = M["red2"]
    line3(m, (20, -20, 1), (21, 14, 34), "wood_warm", r=0.9)
    m.box(15, -24, 0, 25, -19, 5, "ochre")
    return m


# ================================================================ the Lodestar


def lapidary():
    """A gem cutter's table: what the eye brings in, before and after."""
    m = model(92, 60, 42)
    X, Y = K.xy(m)
    for x in (-36, 31):
        m.box(x, -11, 0, x + 5, 13, 12, "atlas_green2")
    m.box(-39, -13, 12, 39, 15, 15, "wood_warm2")
    m.box(-39, -13, 14, 39, -11, 15, "brass")
    gx, gy, gz = m._grid()
    m.box(-18, -6, 15, 0, 12, 18, "steel2")                                     # the wheel in its trough
    m.box(-16, -4, 16, -2, 10, 18, "liq_water")
    r = np.hypot(gx + 9, gz - 24)
    m.fill((r < 9) & (np.abs(gy - 3) < 1.6), "hdeck3")
    m.fill((r < 9) & (r > 7.6) & (np.abs(gy - 3) < 1.6), "white2")
    m.fill((r < 2.4) & (np.abs(gy - 3) < 3.6), "brass")
    m.box(1, 0, 15, 5, 6, 27, "atlas_green")
    for x, y, hgt, w in ((-29, 5, 18, 5), (-33, 0, 11, 4), (-24, 1, 9, 3.4), (-30, -4, 7, 3)):       # rough crystal
        for z in range(hgt):
            k = w * min(1, (hgt - z) / 6.0)
            q = np.abs(X - x - z * 0.12) + np.abs(Y - y) * 1.1 < k
            m.g[q, 15 + z] = M["umbra_violet" if (z + int(x)) % 5 else "oru_lilac"]
    m.box(9, -9, 15, 36, 12, 17, "bark2")                                       # cut stones, sorted
    for i in range(5):
        for j in range(4):
            c = ("teal_glow", "gold", "red", "oru_lilac")[j]
            x, y = 11 + i * 5, -7 + j * 5
            m.box(x, y, 17, x + 3, y + 3, 18, "ivory2")
            if (i * 3 + j) % 7:
                m.box(x + 0.5, y + 0.5, 18, x + 2.5, y + 2.5, 20, c)
    line3(m, (-20, 13, 15), (-16, 10, 38), "brass", r=0.9)
    line3(m, (-16, 10, 38), (-9, 3, 40), "brass", r=0.9)
    rod(m, -8, 2, 3.4, 37, 40, "atlas_green")
    rod(m, -8, 2, 2.6, 36, 37, "lamp_amber")
    rod(m, -8, -23, 2, 0, 9, "steel2")
    rod(m, -8, -23, 6, 9, 11, "ochre")
    return m


def lodestar_deck():
    """Slate and cream tiles where they live; round the eye, the deck is
    scoured bright in rings by everything that has been dragged in."""
    d = small(15, 28, "floor3")
    br = d.area(0, 0, 15, 5)
    d.put(br, "olive2")
    ang = np.degrees(np.arctan2(d.Y + 1.0, d.X - 7.5))
    rad = np.hypot(d.X - 7.5, d.Y + 1.0)
    d.put(br & (np.floor(ang / 9) % 2 == 0), "atlas_green2")
    d.put(br & (np.abs(rad - 4.6) < 0.05), "atlas_cream2")
    n = grain(d, 11)
    hab = d.area(0, 5, 15, 9)
    d.put(hab, "hdeck3")                                                      # broken slate, no two stones alike
    rnd = np.random.RandomState(6)
    px, py = rnd.rand(130) * 15, 5 + rnd.rand(130) * 4
    dist = np.sort(np.stack([np.hypot(d.X[160:288] - a, (d.Y[160:288] - b) * 1.2) for a, b in zip(px, py)]), axis=0)
    which = np.argmin(np.stack([np.hypot(d.X[160:288] - a, (d.Y[160:288] - b) * 1.2) for a, b in zip(px, py)]), axis=0)
    c = np.array([M["hdeck3"], M["ter_conc2"], M["hdeck2"], M["hdeck3"]])[which % 4]
    d.c[160:288] = np.where(dist[1] - dist[0] < 0.05, M["bark2"], c)
    dk = d.area(10.4, 5.9, 15, 9)                                             # duckboards round the tub
    d.planks(dk, ("wood_warm", "ter_sand", "wood_warm"), "bark", 5, "x", 8)
    d.put(d.area(10.32, 5.9, 10.4, 9), "bark", 1)
    for x, y in ((9.9, 8.2), (9.5, 8.6), (9.0, 8.4)):                         # wet feet
        d.put(((d.X - x) / 0.07) ** 2 + ((d.Y - y) / 0.13) ** 2 < 1, "liq_puddle")
    cr = d.area(0, 9, 15, 12)
    d.planks(cr, ("wood_warm2", "wood_warm2", "bark"), "bark2", 8, "x", 12)
    for x0, x1, a, b in ((1.0, 4.6, "atlas_green", "atlas_cream2"), (10.2, 14.0, "fabric_rust", "ochre")):
        q = d.area(x0, 10.9, x1, 11.7, 0.08)
        d.put(q, a, 1)
        d.put(q & (np.abs(np.mod(d.X * 1.6, 1) - 0.5) + np.abs(d.Y - 11.3) < 0.32), b)
    wd = d.area(0, 12, 15, 21)
    d.put(wd, "floor3")
    e = np.hypot(d.X - 7.5, d.Y - 16.6)
    a2 = np.degrees(np.arctan2(d.Y - 16.6, d.X - 7.5))
    d.put(wd & (np.floor((e - 2.5) / 0.9) % 2 == 0), "floor2")
    d.put(wd & (np.abs(np.mod(a2 + 7, 45) - 22.5) * e < 1.5) & (e > 2.5), "dark")
    d.put(wd & (n > 0.55 + (e - 2.6) * 0.16) & (np.floor(e * 14) % 3 == 0), "steel2")
    q = wd & (e > 2.72) & (e < 3.02)
    d.put(q, "hazard_k")
    d.put(q & (np.mod(a2, 16) < 8), "ochre")
    d.put(wd & (n > 0.9) & (e < 5.2), "ter_gravel")
    ho = d.area(0, 21, 15, 28)
    d.put(ho, "olive2")
    d.plates(ho, (4.05, 5.9, 9.1, 10.95), (22.7, 26.4), "dark", "olive")
    lane = d.area(5.9, 21, 9.1, 28)
    d.put(lane, "floor3")
    tread(d, lane, "hdeck2")
    for x0 in (0.05, 11.0):
        frame(d, x0, 23.0, x0 + 3.95, 26.0, 0.07, "atlas_cream2")
    hazard(d, d.area(5.95, 27.6, 9.05, 27.96), "atlas_cream")
    d.wear((wd | ho) & (d.h == 0), "hdeck", 50, 4, 0.7)
    return d


def eye():
    """The eye: a pit through the deck under the tractor ring, copper coils
    round it, and rock turning slowly in the light."""
    m = model(178, 178, 26)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.degrees(np.arctan2(Y, X))
    m.g[(r < 84) & (r > 58), 0:8] = M["atlas_green2"]
    m.g[(r < 82) & (r > 61), 8:10] = M["atlas_green"]
    m.g[(np.abs(r - 60) < 2), 8:12] = M["atlas_cream2"]
    m.g[(np.abs(r - 83) < 1.4), 6:9] = M["atlas_cream2"]
    for k in range(12):                                                      # coils, each with its clamp
        th = np.radians(k * 30 + 15)
        cx, cy = 71 * np.cos(th), 71 * np.sin(th)
        u, v = (X - cx) * np.cos(th) + (Y - cy) * np.sin(th), -(X - cx) * np.sin(th) + (Y - cy) * np.cos(th)
        q = (np.abs(u) < 9.5) & (np.abs(v) < 10)
        m.g[q, 10:15] = M["copper"]
        m.g[q & (np.floor(v + 40) % 3 == 0), 14] = M["bark2"]
        m.g[(np.abs(u) < 11) & (np.abs(v) < 2), 10:17] = M["gunmetal"]
        if k % 3 == 0:
            m.g[(np.hypot(u, v) < 2), 17:19] = M["lamp_amber"]
    well = r < 58
    m.g[well, 0] = M["umbra_black"]
    sw = np.mod(a + r * 3.1, 120)
    m.g[well & (sw < 50), 0] = M["blue2"]
    m.g[well & (sw < 26), 0] = M["teal2"]
    m.g[well & (sw < 9), 0] = M["cyan_dim"]
    m.g[(r < 15) & (np.mod(a + r * 8, 90) < 45), 1] = M["helix_glow"]
    m.g[well & (r > 53), 0:3] = M["dark"]
    rnd = np.random.RandomState(9)
    for k in range(34):
        th, q = rnd.rand() * 6.28, 16 + rnd.rand() * 32
        z = 4 + rnd.rand() * 12
        s = 1.8 + rnd.rand() * (4.6 if k % 4 == 0 else 2.2)
        m.ellipsoid((q * np.cos(th), q * np.sin(th), z), (s * 1.2, s, s * 0.9), ("rock2", "rock3", "rusty", "gold2", "crystal", "rock4")[k % 6])
    for s in (-1, 1):                                                        # where the belts take over
        m.box(min(s * 56, s * 88), -9, 6, max(s * 56, s * 88), 9, 12, "gunmetal")
        m.box(min(s * 56, s * 88), -7, 12, max(s * 56, s * 88), 7, 13, "dark")
    return m


def belt():
    """Conveyor from the eye to a hopper, rocks riding on it."""
    m = model(100, 34, 26)
    X, Y = K.xy(m)
    for x in (-40, 0, 38):
        m.box(x - 2, -12, 0, x + 2, 12, 8, "gunmetal2")
    b = (np.abs(X) < 48) & (np.abs(Y) < 12)
    m.g[b, 8:12] = M["atlas_green2"]
    m.g[b & (np.abs(Y) < 9), 12] = M["dark"]
    m.g[b & (np.abs(Y) < 9) & (np.floor(X + 100) % 6 == 0), 12] = M["gunmetal"]
    front(m, -46, 46, 9, 11, "atlas_cream2")
    for x, y, s, c in ((-38, 2, 5, "rock2"), (-24, -3, 3.4, "gold2"), (-13, 3, 4.4, "rusty"), (1, -1, 5.4, "rock3"), (14, 4, 3, "crystal"), (22, -3, 4, "rock2"), (37, 1, 5, "rock4")):
        m.ellipsoid((x, y, 12 + s * 0.6), (s * 1.1, s, s * 0.8), c)
    return m


def hopper():
    """A crusher with ore heaped in it, a ladder and a dial."""
    m = model(84, 92, 54)
    X, Y = K.xy(m)
    p = rr_mask(m, -34, -36, 34, 40, 10)
    for z in range(0, 34):
        q = rr_mask(m, -34 + max(0, 12 - z) * 0.9, -36 + max(0, 12 - z), 34 - max(0, 12 - z) * 0.9, 40 - max(0, 12 - z), 10)
        m.g[q, z] = M["atlas_green" if z % 11 else "atlas_green2"]
    m.g[shell(p), 32:36] = M["atlas_cream2"]
    inn = K.erode(p, 4)
    m.g[inn, 22:36] = 0
    h = 25 + 9 * np.cos(np.clip(np.hypot(X - 6, Y - 4) / 40.0, 0, 1) * 1.57)
    n = noise(m, 3)
    for i, j in zip(*np.nonzero(inn)):
        m.g[i, j, 20:int(h[i, j])] = M["rock2" if n[i, j] < 0.6 else "rock3"]
    rnd = np.random.RandomState(5)
    for k in range(26):
        x, y = rnd.uniform(-26, 26), rnd.uniform(-28, 32)
        s = rnd.uniform(2, 5.4)
        m.ellipsoid((x, y, 26 + 9 * np.cos(min(1, np.hypot(x - 6, y - 4) / 40.0) * 1.57)), (s, s * 0.9, s * 0.8), ("rock3", "rusty", "gold", "rock4", "crystal", "gold2")[k % 6])
    for z in range(3, 32, 5):
        front(m, -24, -12, z, z + 1, "steel", proud=2)
    for x in (-25, -12):
        front(m, x, x + 1, 1, 33, "steel2", proud=2)
    front(m, 6, 18, 14, 26, "ivory", proud=1)
    front(m, 11, 13, 19, 24, "red", proud=2)
    front(m, -4, 2, 6, 10, "dark")
    return m


def geode():
    """The mess table: half a geode the size of a car, sawn flat and set on
    a cradle. It lights the room at night."""
    m = model(122, 72, 26)
    X, Y = K.xy(m)
    a = np.arctan2((Y - 4) * 1.75, X)
    e = np.hypot(X, (Y - 4) * 1.75) / (43 + 2.6 * np.sin(a * 5) + 1.8 * np.sin(a * 11 + 1))
    for z in range(3, 16):
        m.g[e < 0.72 + 0.28 * np.sqrt((z - 3) / 13.0), z] = M["rock2" if z % 4 else "rock3"]
    n = noise(m, 8)
    for e0, c in ((1.0, "rock3"), (0.9, "ivory2"), (0.84, "oru_lilac"), (0.72, "umbra_violet"), (0.6, "oru_lilac"), (0.5, "umbra_violet")):
        m.g[e < e0, 15] = M[c]
    m.g[(e < 0.84) & (n > 0.88), 15] = M["ivory"]
    m.g[e < 0.42, 11:16] = 0                                                  # the hollow, under glass
    m.g[e < 0.42, 11] = M["umbra_violet"]
    m.g[(e < 0.42) & (n > 0.55), 12:14] = M["oru_lilac"]
    m.g[(e < 0.38) & (n > 0.86), 14] = M["ivory"]
    for x in (-24, 20):
        m.box(x, -14, 0, x + 6, 22, 4, "bark")
    for x, y in ((-31, 6), (-22, -7), (27, -5), (31, 11)):
        rod(m, x, y, 4.4, 16, 17, "ivory")
        rod(m, x, y, 3, 16, 18, "ochre2")
    for x, y, c in ((-27, 15, "red2"), (22, 16, "atlas_green"), (12, -10, "ivory")):
        mug(m, x, y, 16, c)
    for x, y, c in ((-33, -23, "atlas_green"), (-8, -28, "ochre"), (18, -27, "atlas_green"), (-54, 2, "ochre"), (53, 6, "atlas_green")):
        stool(m, x, y, c, 10)
    return m


def tub():
    """An old hopper, polished, full of hot water: towels, a duck, a tray."""
    m = model(104, 88, 30)
    X, Y = K.xy(m)
    r = np.hypot(X, (Y - 2) * 1.12)
    a = np.degrees(np.arctan2(Y - 2, X))
    m.g[r < 41, 0:15] = M["copper"]
    m.g[(r < 41) & (np.floor(a / 9) % 2 == 0), 1:14] = M["rusty"]
    for z in (3, 11):
        m.g[(r < 42.4) & (r > 39), z:z + 2] = M["steel2"]
    m.g[r < 42.4, 14:16] = M["wood_warm"]
    m.g[(r < 42.4) & (np.mod(a, 18) < 1.4), 15] = M["bark"]
    m.g[r < 35, 8:16] = 0
    m.g[r < 35, 8:11] = M["liq_river"]
    n = noise(m, 5)
    foam = (r < 35) & (np.sin(X * 0.21 + Y * 0.12) + np.cos(Y * 0.27 - X * 0.05) + n * 0.6 > 1.5)
    m.g[foam, 11] = M["ivory"]
    m.ellipsoid((-12, 8, 12.6), (3.4, 2.6, 2.2), "gold")
    m.ellipsoid((-9.4, 8, 15.4), (1.8, 1.8, 1.8), "gold")
    m.box(-8, 7.4, 15, -6, 8.6, 16, "orange2")
    m.box(-7, -25, 14, 14, -14, 17, "wood_warm2")                             # a tray across the edge
    mug(m, 0, -19, 17, "red2")
    mug(m, 8, -20, 17, "ivory")
    for i, c in enumerate(("ivory", "atlas_green", "ivory2")):
        m.box(34, -42, i * 4, 50, -30, i * 4 + 4, c)
        m.box(34, -43, i * 4 + 3, 50, -42, i * 4 + 4, "atlas_cream2")
    m.box(-22, -44, 0, 0, -39, 3, "wood_warm2")
    m.box(-22, -44, 0, 0, -33, 5, "wood_warm")
    line3(m, (36, 26, 0), (36, 26, 26), "copper", r=1.4)
    line3(m, (36, 26, 26), (24, 18, 24), "copper", r=1.4)
    return m


def washing():
    """Overalls and one enormous jumper on a line."""
    m = model(80, 14, 44)
    for x in (-38, 36):
        m.box(x, -1, 0, x + 2, 1, 40, "wood_warm2")
    line3(m, (-37, 0, 38), (37, 0, 38), "ivory2", r=0.7)
    for x0, x1, z0, c, c2 in ((-32, -20, 12, "blue2", "ochre"), (-16, 2, 20, "red2", "ivory"), (6, 13, 26, "ivory", None), (16, 23, 26, "ochre", None), (26, 34, 15, "atlas_green", "atlas_cream")):
        m.box(x0, -1, z0, x1, 1, 38, c)
        if c2:
            for z in range(z0 + 4, 36, 8):
                m.box(x0, -1.4, z, x1, 1, z + 2, c2)
        if z0 < 16:
            m.box((x0 + x1) / 2 - 1, -2, z0, (x0 + x1) / 2 + 1, 2, z0 + 11, 0)
    m.box(-18, -1, 28, -15, 1, 34, "red2")
    m.box(1, -1, 28, 5, 1, 34, "red2")
    return m


def game():
    """A long game of cards on a powder crate, played for bolts."""
    m = model(72, 60, 18)
    X, Y = K.xy(m)
    for x, y, c, c2 in ((-24, 2, "fabric_rust", "ochre"), (22, 8, "atlas_green", "atlas_cream2"), (2, -20, "ochre", "bark"), (24, -14, "blue2", "ivory2")):
        cushion(m, x - 9, y - 8, x + 9, y + 8, 0, 5, c, r=4)
        m.g[np.hypot(X - x, Y - y) < 2, 4] = M[c2]
    m.box(-11, -6, 0, 10, 12, 9, "wood_warm2")
    m.box(-12, -7, 9, 11, 13, 11, "wood_warm")
    for x, y, c in ((-8, 6, "ivory"), (-4, 8, "ivory"), (5, 7, "ivory"), (0, -3, "red2"), (3, 1, "ivory"), (-3, 1, "ivory")):
        m.box(x, y, 11, x + 3, y + 4, 11.8, c)
    for x, y in ((-8, -4), (-6, -2), (7, -4), (8, 0)):
        m.box(x, y, 11, x + 1.4, y + 1.4, 12.6, "gold2")
    mug(m, 7, 10, 11, "red2")
    return m


# ================================================================ the Scrapjaw


def scrapjaw_deck():
    """Nothing here started life as floor: airliner carpet, a landing-pad
    letter, road plate, somebody's hull number."""
    d = small(13, 24, "floor3")
    al = d.area(0, 0, 13, 24)
    br = d.area(0, 0, 13, 5)
    d.put(br, "opt_iron2")
    tread(d, br, "hdeck")
    hab = d.area(0, 5, 13, 9)
    d.put(hab, "blue2")                                                       # carpet out of a liner's first class
    u, v = d.u % 20 - 10, d.v % 20 - 10
    d.put(hab & (np.abs(np.hypot(u, v) - 7) < 1), "corv_gold2")
    d.put(hab & (np.hypot(u, v) < 2), "corv_gold2")
    for x0, y0, x1, y1, a, b in ((0, 5, 3.3, 6.7, "ter_conc2", "hdeck3"), (9.6, 6.9, 13, 9, "rusty", "bark2"), (5.4, 7.9, 7.6, 9, "opt_yellow2", None)):
        q = d.area(x0, y0, x1, y1)
        d.put(q, a)
        if b:
            tread(d, q, b)
        frame(d, x0, y0, x1, y1, 0.04, "dark")
        d.bolts([(x0 + 0.14, y0 + 0.14), (x1 - 0.14, y0 + 0.14), (x0 + 0.14, y1 - 0.14), (x1 - 0.14, y1 - 0.14)])
    wd = d.area(0, 9, 13, 16)
    n = grain(d, 7)
    d.put(wd, "floor2")
    d.plates(wd, (2.2, 6.1, 9.3), (11.4, 13.8), "dark", "hdeck2")
    q = d.area(2.9, 10.0, 8.4, 15.3)                                          # the landing-pad H, sawn through
    d.put(q, "hdeck")
    d.put(q & (n > 0.18) & (d.area(3.3, 10.2, 4.0, 15.1) | d.area(7.3, 10.2, 8.0, 15.1) | d.area(4, 12.3, 7.3, 13.0)), "ivory2")
    frame(d, 2.9, 10.0, 8.4, 15.3, 0.05, "dark")
    d.put(wd & blob(d, 5.6, 13.0, 2.9, 2.2, 0.5) & (n > 0.62), "soot")
    for x, y in ((4.1, 11.2), (6.9, 14.2), (5.2, 14.7), (7.7, 11.9)):
        d.put(np.abs(np.hypot(d.X - x, d.Y - y) - 0.16) < 0.035, "ember")
    d.put(wd & (d.h == 0) & (n > 0.965), "steel")
    ho = d.area(0, 16, 13, 24)
    d.put(ho, "hdeck2")
    d.plates(ho, (3.05, 6.3, 9.95), (17.6, 20.1, 22.4), "dark", "hdeck")
    q = d.area(3.3, 16.1, 9.7, 24)
    d.put(q, "opt_yellow2")
    d.put(q & (n > 0.55 + np.abs(d.X - 6.5) * 0.12), "floor3")
    d.put(q & (np.abs(np.mod(d.Y, 1.6) - 0.1) < 0.05), "opt_iron2")
    d.text("SC-41", 4.3, 18.6, 5, "dark", n > 0.2, turned=False)
    for x0 in (0.05, 10.0):
        frame(d, x0, 18.0, x0 + 2.95, 22.0, 0.07, "ochre")
    hazard(d, d.area(5.0, 23.6, 8.0, 23.96), "opt_yellow")
    d.wear(al & (d.h == 0) & (d.Y > 9), "rust_streak", 44, 8, 0.5)
    d.wear(ho & (d.h == 0), "hdeck", 24, 3, 0.7)
    return d


def ejector(m, x, y, side, mat, z=0):
    """An ejector seat bolted down facing the table (side: where its back is)."""
    dx, dy = side
    m.box(x - 6, y - 6, z, x + 6, y + 6, z + 7, "gunmetal2")
    cushion(m, x - 7, y - 7, x + 7, y + 7, z + 7, z + 11, mat, r=2)
    if dx:
        m.box(x + dx * 7 - 2, y - 7, z + 7, x + dx * 7 + 2, y + 7, z + 25, "gunmetal")
        m.box(x + dx * 5 - 1, y - 5, z + 12, x + dx * 5 + 1, y + 5, z + 23, mat)
    else:
        m.box(x - 7, y + dy * 7 - 2, z + 7, x + 7, y + dy * 7 + 2, z + (25 if dy > 0 else 16), "gunmetal")
        if dy > 0:
            m.box(x - 5, y + dy * 5 - 1, z + 12, x + 5, y + dy * 5 + 1, z + 23, mat)
    m.box(x - 7, y - 1, z + 10, x + 7, y + 1, z + 11.6, "ochre")


def fan():
    """Dinner on a jet fan under glass, in four seats that each saved
    somebody's life once."""
    m = model(116, 96, 34)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.degrees(np.arctan2(Y, X))
    m.g[r < 14, 0:12] = M["gunmetal2"]
    m.g[r < 28, 12:16] = M["steel2"]
    q = (r < 26) & (np.mod(a + r * 1.8, 20) < 11)
    m.g[r < 26, 15] = M["dark"]
    m.g[q, 15] = M["steel"]
    m.g[(np.abs(r - 27) < 1.6), 14:17] = M["opt_yellow2"]
    m.g[r < 6, 15:18] = M["red2"]
    m.g[(r < 6) & (np.abs(np.mod(a / 360 * 6.28 * 2 - r * 0.7, 6.28) - 3.1) < 0.7), 17] = M["ivory"]
    for x, y in ((-17, 4), (15, 9), (7, -17)):
        rod(m, x, y, 4.6, 16, 17, "ivory2")
        rod(m, x, y, 3, 16, 18, "ochre2")
    for x, y, c in ((-9, 16, "blue2"), (17, -5, "red2"), (-14, -11, "ivory")):
        mug(m, x, y, 16, c)
    ejector(m, -42, 2, (-1, 0), "olive")
    ejector(m, 42, -4, (1, 0), "red2")
    ejector(m, -13, 37, (0, 1), "ochre")
    ejector(m, 15, -37, (0, -1), "teal2")
    return m


def arcade():
    """Off a pleasure liner: a cabinet still taking money, and one big neon
    letter that never came off its mount."""
    m = model(72, 34, 54)
    m.box(-30, -9, 0, -8, 9, 40, "umbra_violet")
    m.box(-31, -9, 36, -7, 9, 46, "umbra_black2")
    front(m, -28, -10, 38, 44, "neon_pink")
    front(m, -26, -12, 40, 42, "ivory")
    front(m, -27, -11, 20, 33, "umbra_black")
    for x, z, c in ((-25, 30, "leaf3"), (-20, 30, "neon_pink"), (-15, 30, "gold"), (-22, 26, "cyan"), (-17, 23, "ivory")):
        front(m, x, x + 2, z, z + 2, c)
    m.box(-30, -14, 14, -8, -8, 18, "gunmetal")
    rod(m, -24, -11, 1.6, 18, 22, "red")
    for x in (-17, -13):
        rod(m, x, -11, 1.4, 18, 19.4, "gold")
    front(m, -23, -15, 3, 10, "gunmetal2")
    m.box(4, 5, 0, 7, 9, 50, "opt_iron2")
    m.box(27, 5, 0, 30, 9, 50, "opt_iron2")
    for pts in (((8, 14), (8, 46)), ((26, 14), (26, 46)), ((8, 46), (17, 28)), ((26, 46), (17, 28))):
        (x0, z0), (x1, z1) = pts
        line3(m, (x0, 3, z0), (x1, 3, z1), "gunmetal", r=3)
        line3(m, (x0, 0, z0), (x1, 0, z1), "neon_amber", r=1.4)
    m.box(4, -10, 0, 30, 4, 9, "wood_warm2")
    m.box(8, -8, 9, 18, 2, 12, "ivory2")
    rod(m, 24, -3, 3, 9, 16, "copper")
    bush(m, ((24, -3, 20, 5),), 3)
    return m


def podbed():
    """Two bunks in an escape pod sawn in half, port still glowing."""
    m = model(100, 84, 40)
    X, Y = K.xy(m)
    p = rr_mask(m, -46, -36, 46, 38, 22)
    inn = K.erode(p, 6)
    top = 18 + 12 * np.clip((Y + 10) / 48.0, 0, 1)
    for i, j in zip(*np.nonzero(p & ~inn)):
        m.g[i, j, 0:int(top[i, j])] = M["opt_yellow2" if (int(X[i, j] + 100) // 12) % 2 else "ivory2"]
        m.g[i, j, int(top[i, j]) - 1] = M["gunmetal"]
    m.g[inn, 0:3] = M["bark2"]
    m.g[(np.abs(X) < 14) & (Y < -28), 0:32] = 0                               # the way in
    m.g[(np.abs(X) < 14) & (Y < -28) & (Y > -37), 0:2] = M["ochre"]
    for s, c, c2 in ((-1, "fabric_rust", "ochre"), (1, "teal2", "ivory2")):
        x0, x1 = sorted((s * 11, s * 39))
        q = inn & (X > x0) & (X < x1) & (Y > -24) & (Y < 31)
        m.g[q, 3:10] = M["ivory2"]
        m.g[q & (Y < 14), 9:13] = M[c]
        m.g[q & (Y < 14) & (np.floor(Y + 80) % 10 < 2), 12] = M[c2]
        cushion(m, x0 + 4, 17, x1 - 4, 28, 9, 14, "ivory", r=3)
    m.ellipsoid((27, 6, 14), (6, 7, 4), "bark")                               # a cat, asleep
    m.ellipsoid((23, 1, 15), (3, 3, 3), "bark")
    m.box(21, 1, 17, 22, 2, 19, "bark2")
    m.box(-6, 32, 14, 6, 36, 27, "gunmetal")
    m.box(-4, 31, 16, 4, 33, 25, "helix_glow")
    for i in range(7):
        m.box(-30 + i * 10, 34 - abs(i - 3) * 1.4, 29, -28 + i * 10, 36 - abs(i - 3) * 1.4, 32, "lamp_amber" if i % 2 else "lamp_red")
    return m


def wreck():
    """The job: the front half of somebody's fighter on blocks, skin off one
    side, ribs and wiring out."""
    m = model(130, 172, 52)
    gx, gy, gz = m._grid()
    X, Y = K.xy(m)
    for y in (-54, 20):
        m.box(-30, y, 0, 30, y + 10, 5, "bark")
        for x in (-28, 18):
            m.box(x, y + 1, 5, x + 10, y + 9, 10, "bark2")
    t = np.clip((gy + 74) / 146.0, 0, 1)
    w = 27 * np.sqrt(np.clip(1 - t ** 2.4, 0, 1)) + 1
    h = 15 * np.sqrt(np.clip(1 - t ** 3, 0, 1)) + 1
    hull = ((gx / w) ** 2 + ((gz - 24) / h) ** 2 < 1) & (gy > -74) & (gy < 72)
    skin = hull & (((gx / (w - 2.4)) ** 2 + ((gz - 24) / np.maximum(h - 2.4, 0.6)) ** 2) >= 1)
    m.fill(skin, "helix_white2")
    m.fill(skin & (np.abs(gx + 8) < 3), "red2")
    m.fill(skin & (np.mod(gy, 23) < 1.2), "steel2")
    torn = (gx > 1 + 4 * np.sin(gy * 0.24)) & (gy < 34 + 5 * np.sin(gx * 0.6)) & (gz > 20)
    m.g[np.broadcast_to(hull & torn, m.g.shape)] = 0
    ribs = hull & torn & (np.mod(gy + 74, 17) < 3) & (((gx / (w - 3)) ** 2 + ((gz - 24) / np.maximum(h - 3, 0.6)) ** 2) >= 0.86)
    m.fill(ribs, "opt_iron")
    m.fill(hull & (gx > 1) & (gy < 30) & (gz > 16) & (gz <= 20), "gunmetal2")
    for k, c in enumerate(("red", "gold", "blue2", "orange2")):
        line3(m, (6 + k * 4, -66, 21), (10 + k * 3, 24, 22 + k % 2), c, r=0.9)
    m.box(5, -40, 20, 20, -18, 28, "gunmetal")
    m.box(8, -37, 28, 17, -21, 30, "copper")
    can = (((gx + 2) / 10.0) ** 2 + ((gy - 34) / 21.0) ** 2 + ((gz - 34) / 9.0) ** 2 < 1) & (gz > 33)
    m.fill(can, "glass")
    m.fill(can & (np.abs(gx + 2) < 1), "steel2")
    m.box(-62, -62, 6, -25, -26, 9, "helix_white2")                           # a wing stub and its cut edge
    m.box(-63, -62, 5, -60, -26, 10, "ember")
    m.box(-54, -62, 9, -47, -26, 10, "red2")
    m.box(-50, -58, 0, -42, -50, 6, "bark")
    m.box(36, -10, 0, 58, 22, 2, "helix_white2")                              # the skin that came off, on the floor
    m.box(40, -4, 2, 62, 28, 4, "steel2")
    m.box(43, 2, 4, 50, 28, 5, "red2")
    rod(m, 46, -40, 5, 0, 20, "blue2")                                        # gas bottles
    rod(m, 56, -38, 5, 0, 18, "red2")
    line3(m, (46, -40, 21), (24, -56, 12), "dark", r=0.9)
    return m


def press():
    """The press: scrap in one end, neat bright cubes out of the other."""
    m = model(84, 100, 50)
    X, Y = K.xy(m)
    body(m, OPT, -34, -14, 0, 34, 44, 30, "opt_yellow2", "opt_yellow", r=6)
    m.box(-25, -6, 14, 25, 36, 31, "dark")
    m.g[(np.abs(X) < 25) & (Y > -6) & (Y < 36), 22:32] = 0
    n = noise(m, 2)
    rnd = np.random.RandomState(4)
    for k in range(24):
        x, y = rnd.uniform(-20, 20), rnd.uniform(-2, 24)
        m.box(x - 4, y - 3, 20, x + 4, y + 3, 23 + k % 5, ("steel", "rusty", "red2", "helix_white2", "copper", "blue2")[k % 6])
    m.box(-26, 28, 20, 26, 40, 38, "opt_iron")                                # the ram
    for x in (-14, 14):
        m.cylinder((x, 44, 30), 5, 12, "y", "steel")
    for i in range(-33, 33):
        front(m, i, i + 1, 24, 28, "dark" if (i + 66) % 8 < 4 else "opt_yellow")
    front(m, -14, 14, 3, 21, "dark")
    front(m, 20, 28, 12, 20, "gunmetal2", proud=1)
    front(m, 22, 24, 15, 17, "lamp_red", proud=2)
    front(m, 25, 27, 15, 17, "teal_glow", proud=2)
    for i, (x, y, z, c, c2) in enumerate(((-3, -30, 0, "steel2", "copper"), (17, -36, 0, "copper", "rusty"), (-22, -38, 0, "rusty", "steel"), (6, -36, 14, "helix_white2", "red2"))):
        m.box(x - 7, y - 7, z, x + 7, y + 7, z + 13, c)
        q = (np.abs(X - x) < 7) & (np.abs(Y - y) < 7) & (n > 0.6)
        m.g[q, z + 11:z + 13] = M[c2]
        for k in range(3):
            front(m, x - 7 + k * 5, x - 4 + k * 5, z + 2 + k * 3, z + 5 + k * 3, c2)
    return m


def piles():
    """Sorted: copper, glass, and things too good to melt."""
    m = model(56, 158, 34)
    rnd = np.random.RandomState(12)
    for y0, mats in ((26, ("copper", "copper", "rusty", "gold2")), (-24, ("glass", "teal", "helix_glow", "steel2"))):
        m.box(-24, y0, 0, 24, y0 + 3, 16, "opt_iron")
        m.box(-24, y0 + 44, 0, 24, y0 + 47, 22, "opt_iron")
        m.box(-24, y0, 0, -21, y0 + 46, 18, "opt_iron")
        for k in range(46):
            x, y = rnd.uniform(-17, 21), rnd.uniform(y0 + 7, y0 + 40)
            z = 14 * (1 - np.hypot(x + 6, y - y0 - 26) / 40)
            s = rnd.uniform(2, 5)
            m.box(x - s, y - s * 0.7, 0, x + s, y + s * 0.7, z + s, mats[k % 4])
    m.box(-24, -70, 0, 14, -30, 7, "wood_warm2")                              # the good shelf
    m.box(-22, -66, 7, -6, -50, 17, "red2")
    rod(m, 4, -44, 6, 7, 9, "brass")
    rod(m, 4, -44, 4.6, 8, 15, "helix_glow")
    rod(m, 4, -44, 5, 15, 18, "brass")
    m.ellipsoid((-14, -40, 12), (6, 6, 6), "ivory")
    m.box(-18, -46, 11, -10, -44, 14, "dark")
    m.box(-1, -65, 7, 11, -56, 10, "teal2")
    return m


def claw():
    """The grab on its rail, open over the wreck."""
    m = model(150, 48, 54)
    m.box(-74, -4, 42, 74, 4, 48, "opt_yellow2")
    m.box(-74, -5, 47, 74, 5, 49, "opt_yellow")
    for x in range(-70, 72, 14):
        front(m, x, x + 5, 43, 46, "dark")
    m.box(-75, -9, 0, -67, 9, 4, "dark")
    m.box(-74, -4, 4, -68, 4, 42, "opt_yellow2")
    m.box(28, -10, 40, 58, 10, 53, "opt_iron")
    front(m, 33, 38, 45, 49, "lamp_amber")
    rod(m, 43, 0, 9, 34, 41, "opt_yellow2")
    for k in range(3):
        a = np.radians(90 + k * 120)
        x, y = np.cos(a), np.sin(a)
        line3(m, (43 + x * 7, y * 7, 37), (43 + x * 20, y * 20, 31), "opt_yellow2", r=2.2)
        line3(m, (43 + x * 20, y * 20, 31), (43 + x * 14, y * 14, 22), "steel", r=1.8)
    return m


# ================================================================ the Lifeline


def lifeline_deck():
    """Soft and clean: warm lino in the crew room, sea-green on the ward, and
    one line on the floor from the ramp to the table."""
    d = small(9, 21, "ter_conc2")
    br = d.area(0, 0, 9, 5)
    d.put(br, "hdeck3")
    rad = np.hypot(d.X - 4.5, d.Y - 0.5)
    for r in (1.8, 2.7, 3.6, 4.4):
        d.put(br & (np.abs(rad - r) < 0.03), "hdeck2")
    hab = d.area(0, 5, 9, 10)
    d.planks(hab, ("ter_sand", "wood_warm", "ter_sand"), "wood_warm2", 7, "y", 14)
    rug_ = np.hypot((d.X - 2.2) / 2.0, (d.Y - 8.3) / 1.2)
    d.put(hab & (rug_ < 1), "fabric_sage", 1)
    d.put(hab & (np.abs(rug_ - 0.84) < 0.045), "ivory")
    d.put(hab & (rug_ < 0.74) & (np.abs(np.mod(np.arctan2(d.Y - 8.3, d.X - 2.2) * 6 / 3.1416, 1) - 0.5) < 0.12), "ivory2")
    md = d.area(0, 10, 9, 15)
    d.put(md, "ivory2")
    d.put(md & (np.mod(d.X + 0.5 * np.sin(d.Y * 0.9), 1.5) < 0.04), "ter_conc2")
    d.put(md & (((d.X - 1.5) / 3.3) ** 2 + ((d.Y - 12.8) / 2.5) ** 2 < 1), "teal")
    d.put(md & (np.abs(((d.X - 1.5) / 3.3) ** 2 + ((d.Y - 12.8) / 2.5) ** 2 - 1) < 0.035), "ivory")
    c = np.hypot(d.X - 6.9, d.Y - 13.1)
    d.put(md & (c < 1.75), "hdeck3")
    d.put(md & (np.abs(c - 1.7) < 0.06), "helix_cyan")
    ho = d.area(0, 15, 9, 21)
    d.put(ho, "hdeck3")
    d.plates(ho, (2.05, 6.95), (16.8, 19.1), "hdeck", "ter_conc2")
    q = np.hypot(d.X - 4.5, d.Y - 18.1) < 1.35                                # a cross you can find in smoke
    d.put(q, "ivory")
    d.put(q & (np.hypot(d.X - 4.5, d.Y - 18.1) > 1.25), "red")
    d.put(d.area(4.15, 17.1, 4.85, 19.1) | d.area(3.5, 17.75, 5.5, 18.45), "red")
    ln = d.line(4.5, 21, 4.5, 19.5, 0.13) | d.line(4.5, 16.7, 4.5, 14.2, 0.13) | d.line(4.5, 14.2, 5.1, 13.6, 0.13)
    d.put(ln, "red")
    d.put(d.area(3.05, 20.7, 5.95, 20.96) & (np.mod((d.X + d.Y) * 3, 1) < 0.5), "red2")
    d.wear(ho & (d.h == 0), "hdeck2", 16, 5, 0.4)
    d.wear(md & (d.h == 0), "ter_conc2", 10, 6, 0.3)
    return d


def nook():
    """The corner that gets them through a night: a curved sofa, blankets,
    a teapot, a puzzle half done."""
    m = model(122, 86, 26)
    X, Y = K.xy(m)
    r = np.hypot(X / 1.48, Y - 2)
    a = np.degrees(np.arctan2(Y - 2, X / 1.48))
    so = (r > 25) & (r < 39) & (Y > -5)
    m.g[so, 0:8] = M["ivory2"]
    m.g[so, 8:11] = M["fabric_sage"]
    m.g[so & (np.mod(a, 30) < 1.6), 9:11] = M["ivory2"]
    m.g[so & (r > 34), 8:18] = M["fabric_sage"]
    m.g[so & (r > 37.4), 8:18] = M["helix_white2"]
    q = so & (r < 34) & (a > 100) & (a < 150)                                 # a blanket over one arm of it
    m.g[q, 11] = M["red2"]
    m.g[q & (np.floor(X + 100) % 5 < 2), 11] = M["ivory"]
    for x, y, c in ((-43, 3, "ochre"), (24, 28, "fabric_rust"), (43, 8, "ivory")):
        m.ellipsoid((x, y, 13), (5, 4, 4), c)
    q = so & (r < 34) & (a < -100) & (a > -140)
    m.g[q, 11] = M["red2"]
    m.g[q & (np.floor(X + 100) % 5 < 2), 11] = M["ivory"]
    t = np.hypot(X / 1.4, Y - 4) < 12
    m.g[(np.hypot(X, Y - 4) < 5), 0:9] = M["wood_warm2"]
    m.g[t, 9:11] = M["wood_warm"]
    m.g[shell(t), 9:11] = M["wood_warm2"]
    n = noise(m, 3)
    pz = (np.abs(X - 7) < 8) & (np.abs(Y - 5) < 6) & (n > 0.18)
    m.g[pz, 11] = M["blue2"]
    m.g[pz & (Y < 5 + 2 * np.sin(X * 0.5)), 11] = M["leaf3"]
    m.g[pz & (np.hypot(X - 10, Y - 8) < 2.4), 11] = M["gold"]
    rod(m, -8, 9, 3.6, 11, 17, "helix_white")
    rod(m, -8, 9, 1, 17, 19, "teal")
    mug(m, -11, 0, 11, "teal")
    mug(m, -2, 0, 11, "ivory")
    for x, y, c in ((-14, -26, "ochre"), (18, -27, "teal")):
        rod(m, x, y, 9, 0, 9, c)
        rod(m, x, y, 7, 9, 10, c)
    return m


def cards():
    """Everyone they brought home sends one: a wall of cards and drawings
    over a shelf of herbs."""
    m = model(94, 26, 46)
    m.box(-44, 6, 0, 44, 10, 42, "helix_white2")
    front(m, -42, 42, 16, 40, "wood_warm")
    rnd = np.random.RandomState(7)
    for i in range(13):
        x, z = -40 + i * 6.3, 18 + (i * 7 % 3) * 7 + rnd.randint(0, 2)
        front(m, x, x + 6, z, z + 5, ("ivory", "ochre", "ivory2", "teal", "ivory", "fabric_rust")[i % 6])
        front(m, x + 2, x + 4, z + 2, z + 4, ("red", "blue2", "leaf3", "ivory", "orange2")[i % 5])
    m.box(-44, -7, 0, 44, 7, 11, "ivory2")
    for x in (-42, -14, 14):
        door(m, HLX, x, x + 27, 1, 10)
    for i, x in enumerate((-34, -19, -3, 14, 30)):
        rod(m, x, 0, 4, 11, 16, ("copper", "ivory", "teal", "copper", "ochre")[i])
        bush(m, ((x, 0, 19 + i % 2, 5 + i % 3),), 20 + i, ("leaf2", "leaf3", "ter_flower") if i % 2 else ("leaf1", "leaf2", "leaf3"))
    return m


def theatre():
    """The table: a padded bench in a ring of light, three thin arms folded
    over it, a tray laid out."""
    m = model(104, 104, 62)
    X, Y = K.xy(m)
    rod(m, 0, 0, 9, 0, 12, "steel2")
    body(m, HLX, -13, -33, 12, 13, 33, 15, "helix_white2", r=8)
    cushion(m, -11, -31, 11, 31, 15, 18, "teal", r=7)
    m.box(-11, 2, 17.6, 11, 4, 19, "helix_white2")
    cushion(m, -7, 21, 7, 30, 18, 20, "ivory", r=3)
    q = rr_mask(m, -11, -31, 11, -4, 7)
    m.g[q, 18] = M["ivory"]
    gx, gy, gz = m._grid()
    ring_ = (np.abs(np.hypot(gx, gy - 4) - 25) < 2.6)
    m.fill(ring_ & (gz >= 46) & (gz < 50), "helix_white")
    m.fill((np.abs(np.hypot(gx, gy - 4) - 25) < 1.2) & (gz >= 45) & (gz < 46), "helix_glow")
    m.fill((np.abs(np.hypot(gx, gy - 4) - 25) < 1.0) & (gz >= 50) & (gz < 51), "lamp_white")
    rod(m, 34, 38, 6, 0, 8, "helix_white2")
    line3(m, (34, 38, 8), (34, 38, 48), "steel2", r=2)
    line3(m, (34, 38, 48), (18, 22, 48), "steel2", r=2)
    for x0, y0, x1, y1 in ((-22, 20, -7, 10), (23, -8, 8, -4), (-23, -10, -8, -12)):
        line3(m, (x0, y0, 45), (x0 * 0.9, y0 * 0.9, 34), "helix_white", r=1.5)
        line3(m, (x0 * 0.9, y0 * 0.9, 34), (x1, y1, 26), "helix_cyan", r=1.1)
    body(m, HLX, 26, -38, 0, 46, -14, 13, "helix_white2", "steel", r=4)       # the tray
    for i, c in enumerate(("steel2", "red", "steel2", "teal", "steel2")):
        m.box(29 + i * 3, -34, 13, 31 + i * 3, -20 - i % 2 * 4, 14, c)
    rod(m, -36, -22, 1.2, 0, 34, "steel")                                     # a drip stand
    m.box(-41, -24, 28, -31, -21, 38, "red2")
    line3(m, (-36, -22, 28), (-12, -10, 18), "red2", r=0.6)
    return m


def tank():
    """The healing tank: somebody asleep in green light, bubbles going up."""
    m = model(56, 48, 68)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gy - 2)
    m.fill((r < 21) & (gz < 9), "helix_white2")
    m.fill((r < 22) & (gz >= 7) & (gz < 9), "helix_cyan")
    tube = (r < 17) & (gz >= 9) & (gz < 54)
    m.fill(tube, "teal")
    m.fill(tube & (gy < -11) & (np.abs(gx + 9) < 1.4), "helix_glow")
    m.fill((r < 20) & (gz >= 54) & (gz < 62), "helix_white2")
    m.fill((r < 15) & (gz >= 62) & (gz < 65), "steel2")
    m.fill((r < 20.6) & (gz >= 56) & (gz < 57), "helix_cyan")
    front_y = gy < -9.5
    body_ = ((gx / 5.0) ** 2 + ((gz - 30) / 10.0) ** 2 < 1) | (np.hypot(gx, gz - 43) < 4) | (np.abs(np.abs(gx) - 2.4) < 1.6) & (gz > 13) & (gz < 24)
    m.fill(tube & front_y & body_, "teal2")
    m.fill(tube & front_y & (np.abs(gz - 42) < 1.4) & (np.abs(gx) < 3), "helix_glow")
    rnd = np.random.RandomState(5)
    for k in range(20):
        x, z = rnd.uniform(-12, 12), rnd.uniform(12, 52)
        m.fill(tube & front_y & (np.hypot(gx - x, gz - z) < 0.9 + k % 3 * 0.4), "ivory")
    front(m, -9, 9, 2, 6, "dark")
    front(m, -7, 1, 3, 5, "leaf3")
    front(m, 4, 7, 3, 5, "lamp_amber")
    line3(m, (18, -6, 60), (25, -8, 40), "steel2", r=1.6)
    line3(m, (25, -8, 40), (24, -8, 0), "steel2", r=1.6)
    return m


def litters():
    """Stretchers by the ramp, one unfolded on its wheels, blankets ready."""
    m = model(56, 100, 40)
    X, Y = K.xy(m)
    for y in (-28, 20):
        for x in (-13, 9):
            m.cylinder((x, y, 2.4), 2.4, 3, "x", "dark")
            line3(m, (x + 1, y, 3), (x + 1, y + (8 if y < 0 else -8), 14), "steel2", r=1)
    m.box(-15, -38, 14, 13, 34, 16, "orange2")
    cushion(m, -12, -34, 10, 31, 16, 19, "ivory", r=4)
    q = rr_mask(m, -12, -34, 10, 6, 4)
    m.g[q, 19] = M["red2"]
    m.g[q & (np.abs(X + 1) < 3) & (np.abs(Y + 14) < 8) | q & (np.abs(X + 1) < 8) & (np.abs(Y + 14) < 3), 19] = M["ivory"]
    for y in (-22, 14):
        m.box(-15, y, 18, 13, y + 2, 20, "ochre")
    for x, c in ((17, "orange2"), (21, "ivory2"), (25, "orange2")):          # folded, on edge
        m.box(x - 2, -30, 0, x + 1, 40, 26, c)
        m.box(x - 2, -30, 24, x + 1, 40, 26, "steel2")
    return m


def scrub():
    """The scrub sink: two bowls, towels, a kettle that has no business here."""
    m = model(62, 26, 44)
    body(m, HLX, -28, -9, 0, 28, 9, 15, "helix_white2", "ivory2", r=4, rim="helix_cyan")
    for x in (-26, 0):
        door(m, HLX, x, x + 25, 2, 13)
    X, Y = K.xy(m)
    for x in (-15, 5):
        q = ((X - x) / 8.0) ** 2 + ((Y + 1) / 6.0) ** 2 < 1
        m.g[q, 12:15] = 0
        m.g[q, 12] = M["liq_river"]
        line3(m, (x, 7, 15), (x, 7, 22), "steel", r=1)
        line3(m, (x, 7, 22), (x, 1, 21), "steel", r=1)
    m.box(-28, 8, 15, 28, 11, 40, "helix_white2")
    front(m, -24, 12, 23, 37, "glass")
    front(m, -22, -4, 33, 34, "ivory")
    front(m, 17, 25, 22, 36, "teal")
    front(m, 17, 25, 24, 26, "ivory")
    rod(m, 21, 0, 4, 15, 21, "red2")
    rod(m, 21, 0, 1.4, 21, 23, "dark")
    return m


def bear(m):
    m.ellipsoid((-7, 2, 16), (3.4, 3.4, 4), "bark")
    m.ellipsoid((-7, 4, 20.4), (2.6, 2.6, 2.6), "bark")


def book(m):
    m.box(-2, -12, 14, 8, -4, 15, "ivory")
    m.box(2.6, -12, 15, 3.4, -4, 15.6, "bark2")
    m.box(-9, 27, 19, -4, 31, 27, "brass")


PIECES = {
    "packhorse": {"slab": slab, "office": office, "gantry_a": lambda: gantry(-1), "gantry_b": lambda: gantry(1), "box": box, "fork": fork, "pallets": pallets,
                  "cot_a": lambda: cot(ATL, "wood_warm2", "ivory2", "atlas_green", "atlas_cream", book),
                  "cot_b": lambda: cot(ATL, "bark", "ivory", "red2", "ochre", None, 4)},
    "lodestar": {"eye": eye, "lapidary": lapidary, "belt": belt, "hopper": hopper, "hopper_e": lambda: mirrored(hopper()), "geode": geode, "washing": washing, "game": game, "tub": tub,
                 "cot_a": lambda: cot(ATL, "wood_warm", "ivory2", "atlas_green2", "atlas_cream2", bear),
                 "cot_b": lambda: cot(ATL, "wood_warm", "ivory", "fabric_rust", "ochre", book, 6),
                 "cot_c": lambda: cot(ATL, "wood_warm", "fabric_oat", "blue2", "ivory2", None, 3)},
    "scrapjaw": {"fan": fan, "arcade": arcade, "podbed": podbed, "wreck": wreck, "press": press, "piles": piles, "claw": claw},
    "lifeline": {"nook": nook, "cards": cards, "theatre": theatre, "tank": tank, "litters": litters, "scrub": scrub,
                 "cot_a": lambda: cot(HLX, "helix_white2", "ivory", "teal2", "ivory2", bear),
                 "cot_b": lambda: cot(HLX, "helix_white2", "ivory", "ochre", "fabric_rust", book, 5)},
}
DECKS = {"packhorse": packhorse_deck, "lodestar": lodestar_deck, "scrapjaw": scrapjaw_deck, "lifeline": lifeline_deck}
