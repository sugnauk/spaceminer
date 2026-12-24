"""Galaxy at Large: what the large ships' hand-drawn decks share: the shape of
each deck, and the machines and furniture their own pieces are put together
from. No models of its own; ship_decks_large.py and the files after it use it.

SHAPES must match `size` and `rooms` of the plans in
godot/src/stations/ship_decks_large.gd: [columns, [kind, rows, columns left
out either side]...]. 32 voxels to the tile everywhere.
"""
from ship_decks import (K, M, S, Deck, body, cushion, door, front, leaves, line3, mirrored, model, np, rod, rr_mask, shell)  # noqa: F401
from ship_decks_medium import bear, book, bush, cot, frame, mug, stool  # noqa: F401
from ship_decks_small import blob, checks, grain, hazard, tread  # noqa: F401

OPT, WAR, HLX, ATL, CRV, UMB, TID, HAL = (S[k] for k in ("opt", "war", "hlx", "atl", "crv", "umb", "tid", "hal"))


def deck(shape, base):
    """(the deck to paint, {room: its area}, {room: its first row}). A second
    room of a kind is named kind2, and so on."""
    cols, rooms = shape
    d = Deck(cols, sum(r[1] for r in rooms), base)
    at, top, y, spans = {}, {}, 0, []
    for kind, n, *ins in rooms:
        ins, east = ins[0], ins[-1]                                           # columns left out, port and starboard
        k, i = kind, 2
        while k in at:
            k, i = "%s%d" % (kind, i), i + 1
        at[k], top[k] = d.area(ins, y, cols - east, y + n), y
        spans.append((y, y + n, ins, east))
        y += n
    d.outline(spans)
    return d, at, top


def bridge(d, at, base, seam, line=None, kind="plates"):
    q = at["nose"] | at["bridge"]
    d.put(q, base)
    c = d.cols * 0.5
    if kind == "fan":
        ang = np.degrees(np.arctan2(d.Y - 0.5, d.X - c))
        r = np.hypot(d.X - c, d.Y - 0.5)
        d.put(q & (np.abs(np.mod(ang, 30)) < 1.8 / np.maximum(r, 0.4)), seam)
        d.put(q & ((np.abs(r - 2.1) < 0.03) | (np.abs(r - 3.7) < 0.03)), seam)
    elif kind == "boards":
        d.planks(q, (base, base, seam), "bark2", 8, "y", 3)
    else:
        d.plates(q, (c - 2.2, c, c + 2.2), (3.4,), seam)
    if line:
        d.put(q & (np.abs(np.abs(d.X - c) - 1.1) < 0.05), line)


def hold(d, q, y0, y1, bays, base="hdeck2", seam="dark", mark="ochre", worn=9):
    """A hold floor: plates, each bay framed, a scuffed way down the middle."""
    d.put(q, base)
    d.plates(q, [x for x in range(2, d.cols, 4)], [y for y in np.arange(y0 + 2.4, y1, 3.1)], seam, "hdeck")
    for x, y, w, h in bays:
        frame(d, x + 0.04, y + 0.02, x + w - 0.04, y + h - 0.02, 0.07, mark)
    d.wear(q & (d.h == 0), "hdeck", worn * 3, worn, 0.6)
    n = grain(d, worn)
    d.put(q & (np.abs(d.X - d.cols * 0.5) < 0.7 + 0.2 * np.sin(d.Y * 2)) & (n > 0.88), "hdeck3")


def rug(d, x0, y0, x1, y1, a, b, r=0.15, fringe=None):
    d.put(d.area(x0, y0, x1, y1, r), a, 1)
    frame(d, x0 + 0.12, y0 + 0.12, x1 - 0.12, y1 - 0.12, 0.09, b, r)
    if fringe:
        q = (d.area(x0 - 0.1, y0, x0, y1) | d.area(x1, y0, x1 + 0.1, y1)) & (d.v % 4 < 2)
        d.put(q, fringe)


def boxes(m, rows):
    for r in rows:
        m.box(*r)


# ================================================================ furniture


def table(m, x0, y0, x1, y1, h, top, leg="gunmetal2", trim=None, r=3):
    for x in (x0 + 2, x1 - 5):
        for y in (y0 + 2, y1 - 5):
            m.box(x, y, 0, x + 3, y + 3, h - 2, leg)
    q = rr_mask(m, x0, y0, x1, y1, r)
    m.g[q, h - 2:h] = M[top]
    if trim:
        m.g[shell(q), h - 2:h] = M[trim]


def plate(m, x, y, z, food="ochre", dish="ivory"):
    rod(m, x, y, 3.6, z, z + 1, dish)
    rod(m, x, y, 2.3, z + 1, z + 2, food)


def chair(m, x, y, mat, face=0, h=10):
    """face: 0 south, 1 east, 2 north, 3 west; the back is behind you."""
    m.box(x - 5, y - 5, 0, x + 5, y + 5, h - 2, "bark2")
    cushion(m, x - 6, y - 6, x + 6, y + 6, h - 2, h + 1, mat, r=2)
    dx, dy = ((0, 5), (-5, 0), (0, -5), (5, 0))[face]
    m.box(min(x + dx - 6, x + 6) if not dx else x + dx - 1, min(y + dy - 6, y + 6) if not dy else y + dy - 1, h,
          x + 6 if not dx else x + dx + 1, y + 6 if not dy else y + dy + 1, h + 9, mat)


def barrel(m, x, y, r, h, mat="wood_warm", hoop="gunmetal", z=0, top="bark2"):
    for k in range(int(h)):
        rod(m, x, y, r - 1.8 * abs(k / h - 0.5) * 2, z + k, z + k + 1, mat)
    for k in (2, h - 4):
        rod(m, x, y, r - 0.2, z + k, z + k + 2, hoop)
    rod(m, x, y, r - 3, z + h - 1, z + h, top)


def crate(m, x0, y0, x1, y1, z, h, mat="wood_warm", slat="bark"):
    m.box(x0, y0, z, x1, y1, z + h, mat)
    X, Y = K.xy(m)
    q = (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1)
    m.g[q & (np.floor(X) % 5 == 0), int(z + h) - 1] = M[slat]
    front(m, x0, x1, z + h // 2, z + h // 2 + 1, slat)


def lantern(m, x, y, z, glow="lamp_amber", mat="brass", r=3):
    rod(m, x, y, r, z, z + 1, mat)
    rod(m, x, y, r - 1, z + 1, z + 6, glow)
    rod(m, x, y, r, z + 6, z + 8, mat)


def jars(m, x0, x1, y, z, seed, r=2, mats=("red2", "ochre", "teal2", "ivory", "atlas_green", "blue2")):
    rnd = np.random.RandomState(seed)
    x = x0 + r
    while x < x1 - r + 0.5:
        rod(m, x, y, r, z, z + rnd.randint(4, 8), mats[rnd.randint(len(mats))])
        x += r * 2 + 1


def books(m, x0, x1, y0, y1, z, seed, mats=("red2", "teal2", "ochre", "corv_navy", "ivory2", "atlas_green2", "bark")):
    rnd = np.random.RandomState(seed)
    x = x0
    while x < x1 - 1:
        w = rnd.randint(2, 4)
        m.box(x, y0, z, min(x + w - 0.1, x1), y1, z + rnd.randint(6, 10), mats[rnd.randint(len(mats))])
        x += w


def shelves(m, x0, x1, y0, y1, zs, mat, back=None):
    """Upright shelves open to the south."""
    top = zs[-1] + 11
    m.box(x0, y1 - 2, 0, x1, y1, top, back or mat)
    for x in (x0, x1 - 2):
        m.box(x, y0, 0, x + 2, y1, top, mat)
    for z in list(zs) + [top - 1]:
        m.box(x0, y0, z - 2, x1, y1, z, mat)


# ================================================================ workshop


def bench(m, x0, y0, x1, y1, h=17, top="wood_warm", leg="gunmetal2", drawers="war_gun2"):
    table(m, x0, y0, x1, y1, h, top, leg, r=1)
    m.box(x1 - 24, y0 + 2, 3, x1 - 4, y1 - 2, h - 2, drawers)
    for z in (4, 9):
        front(m, x1 - 23, x1 - 5, z, z + 4, leg, proud=1)
        front(m, x1 - 17, x1 - 11, z + 2, z + 3, "steel", proud=1)


def toolwall(m, x0, x1, y, z0, z1, board="bark", seed=1, grips=("red2", "ochre", "teal2")):
    """Tools hung in rows on a board, each over its own outline."""
    m.box(x0, y, z0, x1, y + 2, z1, board)
    rnd = np.random.RandomState(seed)
    x = x0 + 3
    while x < x1 - 6:
        k = rnd.randint(5)
        g = grips[rnd.randint(len(grips))]
        t = z1 - 3
        if k == 0:                                                            # a hammer
            front(m, x + 1, x + 2, t - 13, t, g, proud=2)
            front(m, x - 1, x + 4, t - 3, t, "steel", proud=2)
        elif k == 1:                                                          # a saw
            for j in range(5):
                front(m, x, x + 5 - j, t - 4 - j * 2, t - 2 - j * 2, "steel", proud=1)
            front(m, x, x + 5, t - 3, t, g, proud=2)
        elif k == 2:                                                          # spanners
            for j in range(3):
                front(m, x + j * 2, x + j * 2, t - 12 + j * 2, t, "steel", proud=1)
        elif k == 3:                                                          # a coil
            gx, gy, gz = m._grid()
            r = np.hypot(gx - x - 2, gz - t + 5)
            m.fill((r < 5) & (r > 2.4) & (gy > y - 3) & (gy < y), g)
        else:                                                                 # a driver
            front(m, x + 1, x + 3, t - 5, t, g, proud=2)
            front(m, x + 2, x + 2, t - 12, t - 5, "steel", proud=1)
        x += 8


def vice(m, x, y, z, mat="blue2"):
    boxes(m, ((x - 4, y - 3, z, x + 4, y + 4, z + 3, "gunmetal"), (x - 4, y + 1, z + 3, x + 4, y + 4, z + 8, mat),
              (x - 4, y - 5, z + 3, x + 4, y - 2, z + 8, mat), (x - 4, y - 2, z + 7, x + 4, y + 1, z + 8, "steel")))
    line3(m, (x - 4, y - 8, z + 5), (x + 4, y - 8, z + 5), "steel", r=0.6)


def lathe(m, x, y, mat="atlas_green2", work="steel"):
    """A metal lathe, 48 by 16."""
    boxes(m, ((x - 23, y - 6, 0, x - 10, y + 7, 14, mat), (x + 12, y - 6, 0, x + 23, y + 7, 14, mat), (x - 24, y - 7, 14, x + 24, y + 8, 17, "steel2"),
              (x - 24, y - 6, 17, x - 11, y + 7, 28, mat), (x + 14, y - 3, 17, x + 22, y + 4, 25, mat), (x - 3, y - 7, 17, x + 4, y + 4, 21, "gunmetal")))
    m.cylinder((x - 11, y + 1, 23), 4.6, 3, "x", "steel2")
    m.cylinder((x - 8, y + 1, 23), 2.4, 23, "x", work)
    front(m, x - 21, x - 15, 20, 25, "ivory2", proud=1)
    rod(m, x + 1, y - 8, 1.6, 19, 21, "red")
    X, Y = K.xy(m)
    m.g[(np.hypot(X - x - 5, Y - y + 11) < 5) & ((X * 3 + Y * 5) % 7 < 2), 0] = M["steel"]


def drillpress(m, x, y, mat="teal2"):
    """A pillar drill, 16 by 20."""
    boxes(m, ((x - 7, y - 8, 0, x + 7, y + 8, 3, "gunmetal2"), (x - 6, y - 8, 15, x + 6, y + 3, 17, "steel2")))
    rod(m, x, y + 5, 2, 3, 44, "steel")
    m.box(x - 5, y - 6, 31, x + 5, y + 8, 43, mat)
    front(m, x - 3, x + 3, 36, 40, "ivory2")
    rod(m, x, y - 3, 1.4, 18, 31, "steel")
    line3(m, (x + 5, y - 2, 35), (x + 10, y - 6, 29), "steel", r=0.6)
    m.ellipsoid((x + 10, y - 6, 29), (1.6, 1.6, 1.6), "red")


def anvil(m, x, y, block="bark"):
    rod(m, x, y, 8, 0, 9, block)
    rod(m, x, y, 8.4, 6, 8, "gunmetal2")
    boxes(m, ((x - 4, y - 3, 9, x + 4, y + 3, 13, "gunmetal"), (x - 9, y - 4, 13, x + 8, y + 4, 17, "gunmetal"), (x - 9, y - 4, 16, x + 8, y + 4, 17, "steel2")))
    m.box(x + 8, y - 2, 14, x + 13, y + 2, 17, "steel2")


def grinder(m, x, y, mat="war_red2"):
    rod(m, x, y, 5, 0, 2, "gunmetal2")
    rod(m, x, y, 2, 2, 16, "gunmetal2")
    m.box(x - 5, y - 3, 16, x + 5, y + 4, 23, mat)
    for s in (-8, 6):
        m.cylinder((x + s, y, 20), 5, 3, "x", "ter_conc2")


def press(m, x, y, mat="opt_yellow", h=50):
    """A hydraulic press, 34 by 16."""
    boxes(m, ((x - 16, y - 7, 0, x + 16, y + 7, 9, "gunmetal2"), (x - 16, y - 4, 9, x - 11, y + 4, h, mat), (x + 11, y - 4, 9, x + 16, y + 4, h, mat),
              (x - 17, y - 6, h - 8, x + 17, y + 6, h, mat)))
    rod(m, x, y, 4.4, h - 20, h - 8, "steel")
    m.box(x - 6, y - 5, h - 22, x + 6, y + 5, h - 19, "gunmetal")
    m.box(x - 5, y - 4, 9, x + 5, y + 4, 14, "copper")


def bottles(m, x, y, mats=("teal2", "red2")):
    m.box(x - 9, y + 3, 0, x + 9, y + 6, 26, "gunmetal2")
    for i, c in enumerate(mats):
        rod(m, x - 4.5 + i * 9, y, 4, 0, 27, c)
        rod(m, x - 4.5 + i * 9, y, 2.4, 27, 30, "brass")
    m.box(x - 9, y - 4.4, 13, x + 9, y - 3.6, 15, "steel")


def tablesaw(m, x, y, mat="ochre"):
    """36 by 30."""
    m.box(x - 14, y - 11, 0, x + 14, y + 11, 12, "gunmetal2")
    m.box(x - 18, y - 15, 12, x + 18, y + 15, 15, mat)
    m.box(x - 17, y - 14, 14, x + 17, y + 14, 15, "steel2")
    gx, gy, gz = m._grid()
    m.fill((np.abs(gx - x) < 1) & (np.hypot(gy - y - 2, gz - 13) < 9) & (gz > 14), "steel")
    m.box(x + 7, y - 14, 15, x + 9, y + 14, 18, "steel")


def trays(m, x0, y0, z, mats, w=7):
    for i, c in enumerate(mats):
        x = x0 + i * (w + 1)
        m.box(x, y0, z, x + w, y0 + w, z + 3, "gunmetal2")
        m.box(x + 1, y0 + 1, z + 2, x + w - 1, y0 + w - 1, z + 4, c)


def hoist(m, x, y, h=52, mat="opt_yellow", reach=30):
    """An engine hoist on wheels, its hook hanging `reach` to the east."""
    boxes(m, ((x - 4, y - 12, 1, x + reach, y - 9, 4, mat), (x - 4, y + 9, 1, x + reach, y + 12, 4, mat), (x - 5, y - 12, 1, x, y + 12, 4, mat),
              (x - 4, y - 3, 4, x + 1, y + 3, h, mat), (x - 4, y - 2, h - 4, x + reach + 2, y + 2, h, mat)))
    line3(m, (x + reach, y, h - 4), (x + reach, y, h - 16), "steel2", r=0.7)
    line3(m, (x, y, 22), (x + 16, y, h - 4), "steel", r=1.2)
    for a in (x - 3, x + reach - 2):
        for b in (y - 10.5, y + 10.5):
            rod(m, a, b, 2, 0, 1, "dark")
