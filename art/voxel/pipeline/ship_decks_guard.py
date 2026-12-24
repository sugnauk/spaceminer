"""Galaxy at Large: the hand-drawn decks of the medium warships and Corvane's
three escorts (vx_sk_<ship>_*). Same rules as ship_decks.py, which builds
them; plans in godot/src/stations/ship_decks_guard.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| lancer | a bike garage with a fighter round it | block (table), juke, chest, bike_a, bike_b, cot_a, cot_b |
| broadsword | a fencing hall | tea, foils, missiles, dummy, cups, cot_a, cot_b |
| cataphract | a gunship run by a dog | mess, sarge, agility, kitbags, cot_a, cot_b |
| castellan | a clockmaker's, round the works of her gun ring | dial (table), clocks, works, gears, cot_a, cot_b |
| consul | a dining car | booths, bar, wine, council, luggage, cot_a, cot_b |
| chamberlain | a hospital for drones | sewing, drawers, dock, ward, waiting, cot_a, cot_b |
"""

from ship_decks import K, M, S, cushion, front, line3, model, np, rod, rr_mask
from ship_decks_medium import bear, book, bush, cot, frame, mug
from ship_decks_small import blob, grain, hazard, small, tread

WAR, CRV = S["war"], S["crv"]


def cog(m, x, y, r, z0, z1, mat, hub="brass", teeth=None, turn=0.0):
    """A gear lying flat."""
    X, Y = K.xy(m)
    e, a = np.hypot(X - x, Y - y), np.degrees(np.arctan2(Y - y, X - x)) + turn
    n = teeth or max(8, int(r * 1.3))
    q = (e < r - 1.6) | ((e < r + 0.8) & (np.mod(a * n / 360.0, 1) < 0.5))
    if r > 9:
        q &= (e > r * 0.72) | (e < r * 0.3) | (np.mod(a, 72) < 16)
    m.g[q, z0:z1] = M[mat]
    m.g[e < r * 0.22, z0:z1 + 1] = M[hub]


def drone_toy(m, x, y, z, r, mat, eye="teal_glow", bandage=False):
    """A small round drone, looking at you."""
    m.ellipsoid((x, y, z + r * 0.8), (r, r * 0.9, r * 0.8), mat)
    m.box(x - r - 2, y - 1, z + r * 0.6, x - r + 1, y + 2, z + r * 1.1, "gunmetal2")
    m.box(x + r - 1, y - 1, z + r * 0.6, x + r + 2, y + 2, z + r * 1.1, "gunmetal2")
    yy = y - r * 0.9
    m.box(x - r * 0.45, yy - 0.5, z + r * 0.6, x + r * 0.45, yy + 2, z + r * 1.15, "dark")
    m.box(x - r * 0.25, yy - 1, z + r * 0.75, x + r * 0.25, yy + 1, z + r * 1.0, eye)
    if bandage:
        gx, gy, gz = m._grid()
        q = ((gx - x) / r) ** 2 + ((gy - y) / (r * 0.9)) ** 2 + ((gz - z - r * 0.8) / (r * 0.8)) ** 2 < 1.12
        m.fill(q & (np.abs(gx - x + (gy - y) * 0.6) < 1.8) & (gz > z + r), "ivory")


# ================================================================ the Lancer


def lancer_deck():
    """Garage concrete, painted by people who race: a start line, a grid
    slot for each bike, and two black arcs nobody will own up to."""
    d = small(13, 20, "hdeck2")
    d.put(d.area(0, 0, 13, 5), "floor3")
    d.plates(d.area(0, 0, 13, 5), (3.2, 6.5, 9.8), (3.4,), "dark", "hdeck2")
    hab = d.area(0, 5, 13, 9)
    d.put(hab, "umbra_black2")
    chk = (np.floor(d.X * 2) + np.floor(d.Y * 2)) % 2 == 0
    d.put(hab & chk, "war_gun2")
    q = d.area(5.4, 6.2, 9.0, 8.8)                                            # a finish flag for a rug
    d.put(q, "ivory", 1)
    d.put(q & ((np.floor(d.X * 3.33 + 0.02) + np.floor(d.Y * 3.33 + np.sin(d.X * 2.2) * 0.35)) % 2 == 0), "umbra_black2")
    d.put(q & ((d.X < 5.5) | (d.X > 8.9)), "red2")
    wd = d.area(0, 9, 13, 16)
    n = grain(d, 5)
    d.put(wd, "hdeck2")
    d.plates(wd, (6.5,), (14.9,), "dark", "hdeck")
    for x0 in (1.2, 7.9):
        frame(d, x0, 10.7, x0 + 4.0, 14.5, 0.09, "ivory2")
    d.put(d.area(1.2, 10.7, 5.2, 14.5) & (np.abs(np.mod(d.X + d.Y, 1.2) - 0.6) < 0.05), "war_red2")
    d.text("1", 0.55, 11.0, 4, "war_red")
    d.text("2", 12.15, 11.0, 4, "war_red")
    q = d.area(5.6, 14.9, 7.5, 15.5)
    d.put(q, "ivory")
    d.put(q & ((np.floor(d.X * 5) + np.floor(d.Y * 5)) % 2 == 0), "umbra_black2")
    for cx, r in ((9.8, 3.6), (9.6, 3.05)):
        e = np.hypot(d.X - cx, d.Y - 17.4)
        d.put((d.Y > 13.6) & (d.X < 9.6) & (np.abs(e - r) < 0.1) & (n > 0.25), "dark")
    d.put(wd & blob(d, 10.0, 14.2, 0.6, 0.25), "soot")
    ho = d.area(0, 16, 13, 20)
    d.put(ho, "hdeck2")
    d.plates(ho, (2.05, 6.5, 10.95), (17.9,), "dark", "hdeck")
    d.text("LANCER", 4.75, 18.1, 3, "ivory2")
    frame(d, 0.04, 18.0, 1.96, 20.0, 0.06, "war_red2")
    frame(d, 11.04, 18.0, 12.96, 20.0, 0.06, "war_red2")
    hazard(d, d.area(5.0, 19.7, 8.0, 19.96), "ochre")
    d.wear(ho & (d.h == 0), "hdeck", 14, 3, 0.5)
    return d


def block():
    """Eight cylinders that came second at Gilt Hollow, with a sheet of
    glass on top; two bench seats out of a racer."""
    m = model(112, 84, 28)
    X, Y = K.xy(m)
    m.box(-22, -10, 0, 22, 12, 10, "steel2")
    for x in range(-18, 20, 10):
        for y in (-7, 7):
            rod(m, x, y, 4, 10, 14, "war_red2")
            rod(m, x, y, 2.2, 14, 15, "steel")
    m.box(-26, -2, 6, 26, 4, 13, "gunmetal")
    g = rr_mask(m, -32, -15, 32, 17, 5)
    m.g[g & ~K.erode(g, 1), 15:17] = M["steel2"]
    for x, y in ((-28, -11), (28, -11), (-28, 13), (28, 13)):
        rod(m, x, y, 1.6, 0, 16, "steel2")
    m.g[g & ((X + Y) % 2 < 1), 16] = M["glass"]
    m.box(-20, -9, 17, -6, 2, 18, "wood_warm2")
    q = np.hypot(X + 13, Y + 3) < 5
    m.g[q, 18] = M["ochre2"]
    m.g[q & (np.hypot(X + 13, Y + 3) < 4) & ((X * 3 + Y * 5) % 7 < 2), 18] = M["red2"]
    mug(m, 6, -7, 17, "red2")
    mug(m, 18, 6, 17, "ivory")
    m.box(2, 5, 17, 11, 12, 18, "ivory")
    for y0 in (-38, 24):
        m.box(-28, y0, 0, 28, y0 + 13, 5, "steel2")
        for x in (-27, 1):
            cushion(m, x, y0, x + 26, y0 + 13, 5, 10, "war_red", r=3)
            for k in range(4, 24, 5):
                m.box(x + k, y0 + 2, 10, x + k + 1, y0 + 11, 11, "ivory2")
    return m


def juke():
    """A jukebox with one record in it."""
    m = model(40, 24, 50)
    gx, gy, gz = m._grid()
    q = (np.abs(gx) < 17) & (gy > -6) & (gy < 9) & (np.where(gz > 28, np.hypot(gx, gz - 28), 0) < 17)
    m.fill(q, "wood_warm2")
    f = (gy > -7) & (gy <= -5)
    e = np.where(gz > 28, np.hypot(gx, gz - 28), np.abs(gx))
    m.fill(f & (e < 16) & (e > 13.4) & (gz > 2), "neon_amber")
    m.fill(f & (e < 13.4) & (e > 11.6) & (gz > 2), "neon_red2")
    m.fill(f & (e < 10) & (gz > 24), "dark")
    m.fill(f & (np.hypot(gx, (gz - 32) * 1.4) < 8), "umbra_black2")
    m.fill(f & (e < 10) & (gz > 38), "lamp_amber")
    m.fill(f & (np.hypot(gx, (gz - 32) * 1.4) < 3.4), "red")
    m.fill(f & (np.hypot(gx, (gz - 32) * 1.4) < 1.2), "ivory")
    m.fill(f & (np.abs(gx) < 10) & (gz > 4) & (gz < 20) & (np.mod(gx + 20, 5) < 2), "neon_red2")
    m.fill(f & (np.abs(gx) < 11) & (gz > 20) & (gz < 24), "ivory")
    return m


def chest():
    """The good tools, in a red chest, with a radio; nobody lends from it."""
    m = model(92, 28, 46)
    m.box(-42, -5, 0, 42, 10, 24, "war_red2")
    for x in (-41, -13, 15):
        for z in (3, 10, 17):
            front(m, x, x + 26, z, z + 6, "war_red", proud=1)
            front(m, x + 8, x + 18, z + 4, z + 5, "steel", proud=2)
    m.box(-43, -6, 24, 43, 11, 26, "steel2")
    m.box(-42, 7, 26, 42, 10, 44, "war_gun")
    gx, gy, gz = m._grid()
    for k, x in enumerate(range(-36, 12, 8)):                                  # spanners, by size
        h = 14 - k * 1.4
        front(m, x, x + 2, 40 - h, 40, "steel", proud=2)
        front(m, x - 1, x + 3, 38, 42, "steel", proud=2)
    m.box(16, -1, 26, 34, 6, 36, "ivory2")
    front(m, 18, 25, 28, 34, "dark", proud=1)
    front(m, 27, 32, 31, 34, "lamp_amber", proud=1)
    line3(m, (32, 3, 36), (39, 3, 44), "steel", r=0.6)
    rod(m, -30, 1, 3, 26, 32, "ochre")
    return m


def bike(done):
    """A hover bike seen from above, nose to port."""
    m = model(118, 80, 38)
    gx, gy, gz = m._grid()
    base = 6 if done else 14
    if not done:                                                              # up on the lift
        m.box(-40, -14, 0, 40, 14, 3, "gunmetal2")
        m.box(-34, -3, 3, 34, 3, 12, "steel2")
        m.box(-44, -11, 11, 40, 11, 14, "ochre")
    else:
        for x in (-30, 28):
            m.box(x, -12, 0, x + 4, 12, 6, "gunmetal2")
    body_ = "war_red" if done else "bare_metal"
    c = np.clip((gx + 54) / 40.0, 0, 1) * np.clip((56 - gx) / 26.0, 0, 1)
    w = 3 + 9 * np.sqrt(c)
    m.fill((np.abs(gy) < w * 0.7) & (gz >= base) & (gz < base + 8) & (np.abs(gx) < 53), "gunmetal")
    if done:
        m.fill((np.abs(gy) < w) & (gz >= base + 4) & (gz < base + 13 - np.abs(gy) * 0.4) & (gx > -53) & (gx < -4), body_)
        m.fill((np.abs(gy) < 2) & (gz >= base + 4) & (gz < base + 14) & (gx > -53) & (gx < -4), "ivory")
        m.fill((np.abs(gy) < w * 0.9) & (gz >= base + 4) & (gz < base + 12) & (gx > 26) & (gx < 53), body_)
        m.fill((np.hypot(gx + 40, gy) < 5) & (gz >= base + 11) & (gz < base + 13), "ivory")
    else:
        m.fill((np.abs(gy) < 8) & (gz >= base + 5) & (gz < base + 12) & (gx > -30) & (gx < -4) & (np.mod(gx, 6) < 3), "steel")
        m.fill((np.abs(gy) < 5) & (gz >= base + 6) & (gz < base + 14) & (gx > -28) & (gx < -6), "copper")
        line3(m, (-46, 0, base + 5), (-28, 0, base + 9), "steel2", r=2)
        line3(m, (-6, 9, base + 7), (20, 13, base + 4), "red2", r=1)
        line3(m, (-6, -9, base + 7), (16, -14, base + 3), "teal2", r=1)
    cushion(m, -2, -6, 26, 6, base + 6, base + 13, "bark" if done else "umbra_black2", r=3)
    line3(m, (-10, -15, base + 13), (-10, 15, base + 13), "steel", r=1.2)
    for s in (-1, 1):
        line3(m, (-10, s * 13, base + 13), (-6, s * 17, base + 13), "umbra_black2", r=1.6)
        m.fill((np.hypot(gy - s * 15, gz - base - 4) < 5.4) & (gx > 22) & (gx < 50), "steel2" if done else "gunmetal2")
        m.fill((np.hypot(gy - s * 15, gz - base - 4) < 3.6) & (gx >= 48) & (gx < 52), "heat_blue" if done else "soot")
    if not done:                                                              # the rest of it, on a sheet
        m.box(-52, -38, 0, -6, -20, 1, "blue2")
        bits = [(-46, -30, 5, "war_red2"), (-34, -28, 4, "steel"), (-24, -32, 3, "copper"), (-14, -27, 4, "brass")]
        for x, y, r, mt in bits:
            rod(m, x, y, r, 1, 4, mt)
            rod(m, x, y, r * 0.4, 3, 4, "dark")
        rod(m, 24, -29, 6, 0, 9, "war_red2")
        rod(m, 24, -29, 6.6, 8, 10, "umbra_black2")
    return m


# ================================================================ the Broadsword


def broadsword_deck():
    """Dark boards and one white strip, fourteen paces long, chalked at the
    guard lines. Everyone aboard has a scar and a story about it."""
    d = small(9, 29, "bark2")
    d.put(d.area(0, 0, 9, 5), "floor3")
    d.plates(d.area(0, 0, 9, 5), (2.2, 4.5, 6.8), (3.4,), "dark", "hdeck2")
    hab = d.area(0, 5, 9, 12)
    k = np.floor(d.X * 1.25) + np.floor(d.Y * 1.25)                            # basket parquet
    s = np.where(k % 2 == 0, np.mod(d.X, 0.2), np.mod(d.Y, 0.2))
    d.put(hab, "bark")
    d.put(hab & (k % 2 == 0), "wood_warm2")
    d.put(hab & (s < 0.032), "bark2")
    q = d.area(0.5, 6.4, 4.0, 8.8, 0.12)
    d.put(q, "war_red2", 1)
    d.put(q & ~d.area(0.62, 6.52, 3.88, 8.68, 0.1), "ochre")
    wd = d.area(0, 12, 9, 21)
    d.planks(wd, ("bark", "bark2", "bark"), "umbra_black2", 9, "y", 7)
    p = d.area(3.55, 13.1, 5.45, 20.7)
    d.put(p, "ivory2", 1)
    d.put(p & ((d.X < 3.63) | (d.X > 5.37)), "war_red2")
    for y, c in ((13.9, "war_red2"), (16.0, "corv_navy"), (16.9, "umbra_black2"), (17.8, "corv_navy"), (19.9, "war_red2")):
        d.put(p & (np.abs(d.Y - y) < 0.045), c)
    n = grain(d, 6)
    d.put(p & (n > 0.42 + np.abs(np.abs(d.Y - 16.9) - 1.0) * 0.5), "ter_conc2")          # scuffed where they meet
    ho = d.area(0, 21, 9, 29)
    d.put(ho, "hdeck2")
    d.plates(ho, (1.05, 4.5, 7.95), (23.7, 27.1), "dark", "hdeck")
    for x0 in (0.04, 8.04):
        frame(d, x0, 24.0, x0 + 0.92, 27.0, 0.05, "war_red2")
    c = (d.X - 4.5)                                                           # a sword down the hold floor
    d.put(ho & (np.abs(c) < 0.16) & (d.Y > 23.2) & (d.Y < 26.6 - np.abs(c) * 2), "steel2")
    d.put(ho & (np.abs(c) < 0.03) & (d.Y > 23.2) & (d.Y < 26.2), "hdeck")
    d.put(d.area(3.9, 23.0, 5.1, 23.2), "ochre")
    d.put(d.area(4.4, 22.4, 4.6, 23.0), "war_red2")
    hazard(d, d.area(3.0, 28.7, 6.0, 28.96), "ochre")
    d.wear(ho & (d.h == 0), "hdeck", 18, 8, 0.5)
    return d


def tea():
    """Tea after a bout: a low lacquer table, a proper pot, a plaster tin."""
    m = model(98, 72, 26)
    m.box(-29, -12, 0, 29, 12, 9, "war_red2")
    m.box(-31, -14, 9, 31, 14, 12, "umbra_black2")
    m.box(-31, -14, 11, 31, -13, 12, "ochre")
    m.box(-31, 13, 11, 31, 14, 12, "ochre")
    m.ellipsoid((0, 1, 16), (6, 5, 4.4), "teal2")
    rod(m, 0, 1, 1.4, 20, 22, "gold2")
    line3(m, (6, 1, 15), (11, 1, 19), "teal2", r=1.1)
    for x, y in ((-18, 6), (-14, -7), (16, -7), (20, 6)):
        rod(m, x, y, 3.4, 12, 13, "ivory2")
        rod(m, x, y, 2.2, 13, 16, "teal2")
        rod(m, x, y, 1.4, 15, 16, "ochre")
    m.box(-29, -6, 12, -22, 0, 16, "ivory")
    front(m, -27, -24, 13, 15, "red")
    m.box(-26, -4, 16, -25, -2, 17, "red")
    for x, y, c in ((-20, -28, "war_red"), (8, -29, "ochre"), (-6, 28, "corv_navy"), (22, 27, "war_red")):
        cushion(m, x - 9, y - 7, x + 9, y + 7, 0, 5, c, r=3)
    line3(m, (34, -26, 1), (40, 24, 1), "steel", r=0.7)                         # somebody's sabre, on the floor
    rod(m, 34.4, -22, 3, 0, 3, "brass")
    return m


def foils():
    """Eleven blades and one empty peg."""
    m = model(76, 22, 54)
    m.box(-35, 5, 4, 35, 8, 50, "wood_warm2")
    front(m, -35, 35, 47, 49, "ochre", proud=1)
    front(m, -35, 35, 4, 6, "ochre", proud=1)
    gx, gy, gz = m._grid()
    for k in range(12):
        x = -30 + k * 5.4
        front(m, x - 1, x + 1, 38, 39, "brass", proud=4)
        if k == 7:
            continue
        L = (30, 28, 31)[k % 3]
        front(m, x - 0.5, x + 0.5, 36 - L, 36, "steel", proud=3)
        m.fill((np.hypot(gx - x, gz - 37) < (2.4 if k % 3 else 3)) & (gy > 0) & (gy < 5), ("brass", "steel2", "ochre")[k % 3])
        front(m, x - 0.8, x + 0.8, 39, 45, ("war_red", "umbra_black2", "corv_navy")[k % 3], proud=3)
    return m


def missiles():
    """Two of the four, each as long as the hall, in cradles; the ivory one
    has a name on it."""
    m = model(48, 184, 34)
    gx, gy, gz = m._grid()
    for y in (-74, -24, 26, 70):
        m.box(-21, y, 0, 21, y + 8, 8, "gunmetal2")
        m.box(-21, y, 7, 21, y + 8, 9, "war_red2")
    for x, z, c, t in ((-10, 15, "ivory2", "war_red"), (10, 15, "war_gun", "ochre")):
        r = np.hypot(gx - x, gz - z)
        k = 7.4 * np.sqrt(np.clip((88 - gy) / 34.0, 0, 1))
        m.fill((r < k) & (gy > -80) & (gy < 88), c)
        for y in (-60, -6, 44):
            m.fill((r < k + 0.6) & (gy > y) & (gy < y + 4), t)
        m.fill((r < k) & (gy > 72), t)
        for y0, y1, w in ((-80, -62, 12), (8, 26, 10)):
            m.fill((np.abs(gz - z) < 1) & (np.abs(gx - x) < w) & (gy > y0) & (gy < y1 - np.abs(gx - x)), "steel2")
            m.fill((np.abs(gx - x) < 1) & (np.abs(gz - z) < w) & (gz > z) & (gy > y0) & (gy < y1 - np.abs(gz - z)), "steel2")
        m.fill((r < 5) & (gy > -84) & (gy <= -80), "soot")
    for k in range(5):
        m.box(-13, 14 + k * 5, 22, -8, 16 + k * 5, 23, "corv_navy")
    return m


def dummy():
    """The dummy. It has lost every bout."""
    m = model(40, 40, 58)
    rod(m, 0, 2, 12, 0, 4, "wood_warm2")
    rod(m, 0, 2, 2.4, 4, 18, "wood_warm")
    m.ellipsoid((0, 2, 28), (8, 6, 11), "fabric_oat")
    front(m, -1, 1, 18, 38, "bark", proud=1)
    m.ellipsoid((0, 0, 47), (5.4, 5.4, 6), "fabric_oat")
    m.box(-4, -6, 44, 4, -4, 50, "steel2")
    line3(m, (-15, 0, 33), (15, 0, 33), "wood_warm", r=1.7)
    gx, gy, gz = m._grid()
    r = np.hypot(gx, gz - 28)
    m.fill((r < 5) & (gy > -5.4) & (gy < -3) & (r > 3), "war_red")
    m.fill((r < 1.6) & (gy > -5.4) & (gy < -3), "war_red")
    line3(m, (3, -14, 24), (1, -4, 30), "steel", r=0.6)
    for x, z in ((-5, 22), (4, 36), (-3, 35)):
        front(m, x, x + 3, z, z + 1, "gold2", proud=1)
    return m


def cups():
    """The cups, and the towel over the one she won't talk about."""
    m = model(72, 26, 46)
    m.box(-33, -2, 0, 33, 10, 16, "bark")
    m.box(-34, -3, 16, 34, 11, 18, "wood_warm2")
    m.box(-28, 4, 18, 28, 11, 27, "bark")
    for x, y, z, k, c in ((-24, 0, 18, 1.0, "gold2"), (-9, 0, 18, 0.7, "steel"), (8, 0, 18, 0.9, "brass"), (24, 0, 18, 0.7, "steel"), (-17, 7, 27, 1.1, "gold"), (3, 7, 27, 1.2, "steel"), (19, 7, 27, 1.0, "ivory")):
        rod(m, x, y, 3 * k, z, z + 2, "bark2")
        rod(m, x, y, 1.1 * k, z + 2, z + 5 * k, c)
        for t in range(int(7 * k)):
            rod(m, x, y, (2.2 + t * 0.4) * k, z + 5 * k + t, z + 6 * k + t, c)
    m.box(14, 2, 34, 25, 12, 39, "ivory")
    for x in (-31, 2):
        front(m, x, x + 29, 3, 14, "wood_warm2")
    return m


# ================================================================ the Cataphract


def cataphract_deck():
    """Plate you can hose down, and a line of paw prints in yellow paint
    from the door paint job, all the way to the ramp and back."""
    d = small(5, 24, "floor3")
    d.put(d.area(0, 0, 5, 5), "floor3")
    tread(d, d.area(0, 0, 5, 5), "hdeck2")
    hab = d.area(0, 5, 5, 10)
    d.put(hab, "olive2")
    d.put(hab & (d.u % 24 == 0), "umbra_black2")
    q = d.area(3.1, 6.4, 4.95, 9.0, 0.3)                                       # his rug
    d.put(q, "war_red2", 1)
    d.put(q & (np.floor(d.X * 3) % 2 == 0), "ochre2")
    d.put(q & (np.floor(d.Y * 3) % 2 == 0) & (np.floor(d.X * 3) % 2 == 1), "bark2")
    cr = d.area(0, 10, 5, 14)
    d.planks(cr, ("bark", "wood_warm2"), "bark2", 8, "x", 5)
    ho = d.area(0, 14, 5, 24)
    d.put(ho, "hdeck2")
    d.plates(ho, (1.05, 3.95), (16.7, 21.2), "dark", "hdeck")
    lane = d.area(1.05, 14, 3.95, 24)
    d.put(lane, "floor2")
    tread(d, lane, "hdeck")
    for x0 in (0.03, 4.03):
        frame(d, x0, 17.0, x0 + 0.94, 21.0, 0.05, "war_red2")
    q = d.area(1.2, 21.55, 3.8, 22.6)
    d.h[q] = 0
    d.put(q, "opt_yellow")
    d.put(d.area(1.25, 21.6, 3.75, 22.55), "umbra_black2")
    d.text("DOG 1", 1.58, 21.77, 2, "opt_yellow")
    for k in range(38):                                                       # his rounds
        y = 9.4 + k * 0.36
        x = 2.5 + 0.55 * np.sin(k * 0.45) + (0.13 if k % 2 else -0.13)
        if 13.8 < y < 14.8 or 9.8 < y < 10.6 or 21.3 < y < 22.8:
            continue
        q = np.hypot((d.X - x), (d.Y - y) * 1.1) < 0.07
        for a in (-0.09, 0.0, 0.09):
            q |= np.hypot(d.X - x - a, d.Y - y + 0.11 - abs(a) * 0.4) < 0.034
        d.put(q, "opt_yellow", 0)
    hazard(d, d.area(1.05, 23.7, 3.95, 23.96), "ochre")
    d.wear(ho & (d.h == 0), "hdeck", 12, 5, 0.4)
    return d


def mess_box():
    """Dinner off an ammunition crate: soup from one pot, five spoons."""
    m = model(78, 72, 26)
    m.box(-22, -11, 0, 22, 13, 14, "olive")
    m.box(-23, -12, 12, 23, 14, 15, "olive2")
    front(m, -14, 14, 4, 9, "ochre")
    front(m, -12, 12, 5, 8, "olive2")
    rod(m, 0, 2, 7, 15, 23, "gunmetal")
    rod(m, 0, 2, 5.8, 22, 23, "ochre")
    for x, y in ((-1, 3), (2, 0), (-3, 0)):
        rod(m, x, y, 1.2, 22, 24, "red2" if x > 0 else "ivory2")
    line3(m, (4, 4, 22), (12, 8, 27), "steel", r=0.7)
    for x, y in ((-16, 7), (-15, -6), (15, -6), (16, 7)):
        rod(m, x, y, 3.4, 15, 18, "steel2")
        rod(m, x, y, 2.6, 17, 18, "ochre2")
    for x, y, c in ((-30, 2, "olive2"), (31, -2, "war_gun"), (-7, -25, "war_gun"), (8, 27, "olive2")):
        m.box(x - 7, y - 6, 0, x + 7, y + 6, 9, c)
        m.box(x - 7, y - 6, 8, x + 7, y + 6, 10, "gunmetal2")
        m.box(x - 5, y - 4, 10, x + 5, y + 4, 11, "bark")
    return m


def sarge():
    """Sergeant. Ears up, one eye open, on a bed with his rank on it."""
    m = model(58, 74, 30)
    X, Y = K.xy(m)
    bed_ = rr_mask(m, -23, -14, 23, 26, 9)
    m.g[bed_, 0:8] = M["olive"]
    m.g[K.erode(bed_, 5), 4:8] = 0
    m.g[K.erode(bed_, 5), 2:5] = M["ochre2"]
    m.g[bed_ & ~K.erode(bed_, 2), 6:8] = M["olive2"]
    for k in range(3):
        m.g[bed_ & (np.abs(X) < 6) & (np.abs(Y + 13 + np.abs(X) * 0.5 - k * 2) < 0.6), 7] = M["gold"]
    m.ellipsoid((3, 11, 10), (13, 9, 6.4), "ochre")                             # curled round
    m.ellipsoid((6, 13, 12), (9, 6, 5.4), "bark2")
    m.ellipsoid((-9, 3, 11), (6, 5.4, 5), "ochre")
    m.ellipsoid((-12, -2, 9.6), (3.4, 4, 3), "bark2")
    m.box(-13.4, -7, 9, -11, -5, 11, "dark")
    for s in (-13, -6):
        m.box(s, 4, 14, s + 3, 7, 19, "bark2")
    m.box(-13, -0.5, 13, -12, 1, 14, "dark")
    m.box(-8, -0.5, 13, -7, 1, 14, "lamp_amber")
    line3(m, (14, 8, 9), (0, -3, 8), "ochre", r=2)
    m.box(-12, 6, 8, -5, 8, 10, "war_red")
    for x, c, w in ((-14, "steel", "liq_water"), (4, "steel", "bark")):
        rod(m, x, -26, 5.4, 0, 4, c)
        rod(m, x, -26, 4, 3, 5, w)
    m.ellipsoid((18, -24, 3), (3, 3, 3), "red")
    return m


def agility():
    """A hoop, two poles and a very chewed glove."""
    m = model(34, 96, 42)
    gx, gy, gz = m._grid()
    e = np.hypot(gx, gz - 24)
    m.fill((np.abs(e - 13.5) < 1.9) & (np.abs(gy - 20) < 2), "opt_yellow")
    m.fill((np.abs(e - 13.5) < 1.9) & (np.abs(gy - 20) < 2) & (np.mod(np.degrees(np.arctan2(gz - 24, gx)), 60) < 30), "war_red")
    m.box(-12, 14, 0, -9, 26, 12, "gunmetal2")
    m.box(9, 14, 0, 12, 26, 12, "gunmetal2")
    for y, z in ((-8, 10), (-34, 14)):
        for x in (-13, 11):
            m.box(x, y - 3, 0, x + 2, y + 3, z + 3, "gunmetal2")
        for k in range(5):
            m.box(-12 + k * 4.8, y, z, -7.2 + k * 4.8, y + 2, z + 2, "ivory" if k % 2 else "war_red")
    m.box(-2, -24, 0, 5, -18, 3, "bark")
    return m


def kitbags():
    """Four kitbags, four helmets, one of them his."""
    m = model(34, 104, 36)
    for k, (y, c) in enumerate(((36, "olive"), (12, "war_gun"), (-12, "olive2"), (-34, "bark"))):
        r = 10 if k < 3 else 7
        m.ellipsoid((0, y, r), (r, r, r * 1.1), c)
        rod(m, 0, y, 4, 0, 3, c)
        m.box(-2, y - r - 1, 5, 2, y - r + 2, 16, "fabric_oat")
        h = 2 * r + 2
        m.ellipsoid((0, y, h), (7.4 if k < 3 else 5, 8 if k < 3 else 5.4, 5), "gunmetal" if k != 1 else "war_red2")
        if k == 3:
            for s in (-6, 3):
                m.box(s, y, h + 1, s + 3, y + 2, h + 8, "gunmetal")
    return m


# ================================================================ the Castellan


def castellan_deck():
    """Navy and brass, laid out like the back of a watch: the seams are
    arcs, and they all lead to the works."""
    d = small(7, 24, "corv_navy2")
    fr = d.area(0, 0, 7, 12)
    d.planks(fr, ("bark", "wood_warm2"), "bark2", 8, "y", 3)
    hab = d.area(0, 5, 7, 9)
    d.put(hab, "corv_navy")
    e = np.hypot(d.X - 1.9, d.Y - 7.55)
    a = np.degrees(np.arctan2(d.Y - 7.55, d.X - 1.9))
    for r in np.arange(2.2, 7, 0.62):
        d.put(hab & (np.abs(e - r) < 0.03), "corv_gold2")
    d.put(hab & (e > 2.2) & (np.mod(a, 15) < 26 / np.maximum(e, 1) / 10), "corv_gold2")
    d.put(hab & (e < 1.75), "ivory2")
    d.put(hab & (e < 1.75) & (e > 1.62), "corv_gold")
    d.put(hab & (e < 1.58) & (e > 1.38) & (np.mod(a, 30) < 5), "corv_navy")
    d.put(hab & (e < 1.55) & (e > 1.48) & (np.mod(a, 6) < 2), "corv_navy")
    wd = d.area(0, 12, 7, 18)
    d.put(wd, "floor3")
    e = np.hypot(d.X - 3.5, d.Y - 15.35)
    a = np.degrees(np.arctan2(d.Y - 15.35, d.X - 3.5))
    d.put(wd & (np.mod(np.floor(e / 0.5) + np.floor(a / 30), 2) == 0), "floor2")
    d.put(wd & (np.abs(np.mod(e, 0.5) - 0.02) < 0.03), "dark")
    d.put(wd & (e < 2.35) & (e > 2.2), "corv_gold2", 1)
    d.put(wd & (e < 2.2) & (e > 2.02) & (np.mod(a, 15) < 7), "corv_gold2")
    ho = d.area(0, 18, 7, 24)
    d.put(ho, "hdeck2")
    d.plates(ho, (2.05, 4.95), (19.8, 22.1), "dark", "hdeck")
    lane = d.area(2.05, 18, 4.95, 24)
    d.put(lane, "corv_navy2")
    c = np.hypot(np.mod(d.X - 2.05, 0.72) - 0.36, np.mod(d.Y, 0.72) - 0.36)
    d.put(lane & (np.abs(c - 0.26) < 0.03), "corv_gold2")
    d.put(lane & (c < 0.05), "corv_gold2")
    for x0 in (0.04, 5.04):
        frame(d, x0, 20.0, x0 + 1.92, 22.0, 0.06, "corv_gold2")
    d.wear(ho & (d.h == 0), "hdeck", 8, 3, 0.4)
    return d


def dial():
    """A tower clock's movement for a table; supper is served at six."""
    m = model(92, 82, 26)
    X, Y = K.xy(m)
    rod(m, 0, 1, 7, 0, 12, "corv_navy")
    rod(m, 0, 1, 12, 0, 3, "corv_gold2")
    cog(m, 0, 1, 25, 12, 14, "corv_gold2", teeth=36)
    cog(m, 8, 5, 10, 14, 15, "copper")
    cog(m, -9, -4, 8, 14, 15, "brass")
    q = np.hypot(X, Y - 1) < 24
    m.g[q & ((X + Y) % 3 < 1), 15] = M["glass"]
    for x, y in ((-15, 9), (15, 10), (16, -9), (-14, -11)):
        rod(m, x, y, 4, 16, 17, "ivory")
        rod(m, x, y, 2.4, 16, 18, "ochre2")
    mug(m, 0, -15, 16, "corv_navy")
    mug(m, 3, 16, 16, "red2")
    rod(m, 0, 1, 3, 15, 18, "gold")
    line3(m, (0, 1, 18), (0, 14, 18), "umbra_black2", r=0.9)
    line3(m, (0, 1, 19), (-7, -3, 19), "umbra_black2", r=0.9)
    for x, y in ((-36, 4), (36, -2), (-12, -33), (13, -32)):
        rod(m, x, y, 2, 0, 9, "corv_gold2")
        rod(m, x, y, 7, 8, 11, "corv_navy")
        rod(m, x, y, 5.6, 11, 12, "red2")
    return m


def clocks():
    """Seven clocks, seven opinions. The cuckoo is out."""
    m = model(88, 24, 56)
    m.box(-42, 6, 0, 42, 10, 48, "bark")
    gx, gy, gz = m._grid()

    def face(x, z, r, rim, h, mi):
        q = np.hypot(gx - x, gz - z)
        f = (gy > 1) & (gy < 6)
        m.fill(f & (q < r), rim)
        m.fill((gy > 0) & (gy <= 1.4) & (q < r - 1.2), "ivory")
        for an, L in ((h, r * 0.45), (mi, r * 0.7)):
            line3(m, (x, 0.4, z), (x + L * np.sin(an), 0.4, z + L * np.cos(an)), "umbra_black2", r=0.5)
    m.box(-40, -1, 0, -24, 8, 52, "wood_warm2")                                # the tall one
    front(m, -36, -28, 6, 28, "umbra_black2")
    rod(m, -32, -2, 2.6, 12, 14, "gold")
    front(m, -32, -31, 14, 28, "gold2", proud=1)
    q = np.hypot(gx + 32, gz - 41)
    m.fill((q < 6.4) & (gy > -3) & (gy < 0), "gold2")
    m.fill((q < 5.2) & (gy > -4) & (gy < 0), "ivory")
    front(m, -32, -31, 41, 45, "dark", proud=4)
    front(m, -32, -28, 41, 42, "dark", proud=4)
    face(-12, 36, 9, "brass", 0.6, 3.2)
    face(6, 40, 5.4, "red2", 2.0, 5.1)
    face(4, 24, 7, "corv_gold", 4.4, 1.0)
    face(-14, 17, 5.6, "steel2", 5.6, 2.4)
    face(20, 17, 6.4, "teal2", 1.2, 4.0)
    m.box(18, 0, 30, 36, 6, 42, "wood_warm")                                    # the cuckoo
    for t in range(8):
        m.box(16 + t, -1, 42 + t, 38 - t, 6, 43 + t, "red2")
    front(m, 23, 31, 32, 40, "ivory", proud=1)
    front(m, 26, 27, 36, 40, "dark", proud=2)
    m.box(25, -6, 43, 29, 0, 46, "gold")
    line3(m, (22, 2, 30), (22, 2, 12), "brass", r=0.5)
    line3(m, (32, 2, 30), (32, 2, 20), "brass", r=0.5)
    m.box(21, 1, 8, 24, 4, 12, "bark2")
    m.box(31, 1, 16, 34, 4, 20, "bark2")
    return m


def works():
    """The works that turn the ring of guns: escapement, mainspring, and a
    train of gears you could lose a boot in. Six breeches point outward."""
    m = model(136, 136, 40)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.degrees(np.arctan2(Y, X))
    m.g[(r < 62) & (r > 54), 0:7] = M["corv_navy"]
    m.g[(r < 62) & (r > 60), 6] = M["corv_gold"]
    m.g[(r < 54.6) & (r > 51) & (np.mod(a, 7.5) < 3.8), 0:7] = M["corv_gold2"]
    m.g[r < 51, 0:1] = M["dark"]
    for k in range(6):                                                        # breeches
        t = np.radians(k * 60 + 30)
        c, s = np.cos(t), np.sin(t)
        u, v = X * c + Y * s, -X * s + Y * c
        m.g[(u > 42) & (u < 65) & (np.abs(v) < 6.4), 5:14] = M["gunmetal2"]
        m.g[(u > 45) & (u < 65) & (np.abs(v) < 4), 14:17] = M["gunmetal"]
        m.g[(u > 40) & (u < 43) & (np.abs(v) < 4), 7:13] = M["corv_gold"]
        m.g[(u > 52) & (u < 55) & (np.abs(v) < 6.8), 6:15] = M["red2"]
    cog(m, 0, 0, 25, 3, 8, "corv_gold2", teeth=30)
    cog(m, 30, 14, 12, 2, 6, "brass", teeth=16, turn=7)
    cog(m, -24, 24, 13, 6, 10, "copper", teeth=18)
    cog(m, -28, -15, 11, 2, 7, "steel2", teeth=14)
    cog(m, 13, -31, 13, 5, 9, "brass", teeth=18, turn=4)
    cog(m, 0, 0, 13, 9, 13, "copper", teeth=18)
    sp = np.mod(r - a / 360.0 * 3.4, 3.4) < 1.3                                 # the mainspring
    m.g[(r < 12) & (r > 3) & sp, 13:18] = M["steel"]
    rod(m, 0, 0, 3.4, 8, 26, "corv_gold")
    line3(m, (-22, 0, 24), (22, 0, 24), "corv_gold2", r=1.8)                    # the balance
    for s in (-1, 1):
        m.ellipsoid((s * 22, 0, 24), (4, 4, 4), "red2")
    m.ellipsoid((0, 0, 27), (2.6, 2.6, 2.6), "red")
    return m


def gears():
    """Spare gears, hung up by size, and the key that winds the ship."""
    m = model(72, 22, 50)
    m.box(-34, 5, 0, 34, 9, 46, "corv_navy2")
    gx, gy, gz = m._grid()
    for x, z, r, c in ((-22, 32, 11, "corv_gold2"), (0, 36, 8, "copper"), (-4, 17, 9, "brass"), (-25, 12, 7, "steel2"), (12, 24, 5, "corv_gold2")):
        q, a = np.hypot(gx - x, gz - z), np.degrees(np.arctan2(gz - z, gx - x))
        f = (gy > 1) & (gy < 5)
        m.fill(f & ((q < r - 1.4) | ((q < r + 0.6) & (np.mod(a * int(r * 1.5) / 360, 1) < 0.5))) & ((q > r * 0.6) | (q < r * 0.28) | (np.mod(a, 90) < 22)), c)
    front(m, 23, 27, 6, 32, "corv_gold", proud=3)                              # the key
    q = np.hypot(gx - 25, gz - 37)
    m.fill((q < 7) & (q > 3.6) & (gy > 1) & (gy < 5), "corv_gold")
    front(m, 27, 32, 7, 10, "corv_gold", proud=3)
    front(m, 27, 31, 13, 16, "corv_gold", proud=3)
    return m


# ================================================================ the Consul


def consul_deck():
    """The carpet of a very good train. The crest is woven in; so is a wine
    stain, by now."""
    d = small(7, 27, "corv_navy2")
    fr = d.area(0, 0, 7, 15)
    d.planks(fr, ("bark", "bark2", "bark"), "umbra_black2", 9, "x", 6)
    for y0, y1 in ((5, 11), (11, 15), (15, 20)):
        q = d.area(2.75, y0, 4.35, y1)
        d.put(q, "red_dark", 1)
        d.put(q & ((d.X < 2.87) | (d.X > 4.23)), "corv_gold2")
        u, v = (d.X - 3.55) / 0.42, (np.mod(d.Y, 0.9) - 0.45) / 0.36
        d.put(q & (np.abs(np.abs(u) + np.abs(v) - 1) < 0.14), "corv_gold2")
        d.put(q & (np.abs(u) + np.abs(v) < 0.34), "corv_navy")
    wd = d.area(0, 15, 7, 20) & ~d.area(2.75, 15, 4.35, 20)
    d.put(wd, "ivory2")                                                       # marble
    d.put(wd & ((np.floor(d.X * 1.43) + np.floor(d.Y * 1.43)) % 2 == 0), "corv_navy2")
    d.put(wd & (np.abs(np.sin(d.X * 2.1 + np.sin(d.Y * 2.7) * 1.3)) < 0.05), "hdeck3")
    d.put(d.area(0, 15, 7, 20) & (np.hypot((d.X - 3.5) / 2.5, (d.Y - 17.9) / 1.6) < 1), "red_dark", 1)
    d.put(d.area(0, 15, 7, 20) & (np.abs(np.hypot((d.X - 3.5) / 2.5, (d.Y - 17.9) / 1.6) - 0.95) < 0.03), "corv_gold")
    ho = d.area(0, 20, 7, 27)
    d.put(ho, "hdeck2")
    d.plates(ho, (2.05, 4.95), (21.8, 24.1), "dark", "hdeck")
    lane = d.area(2.05, 20, 4.95, 27)
    d.planks(lane, ("bark", "wood_warm2"), "bark2", 10, "y", 4)
    d.put(d.area(2.05, 20, 2.13, 27) | d.area(4.87, 20, 4.95, 27), "corv_gold2")
    for x0 in (0.04, 5.04):
        frame(d, x0, 22.0, x0 + 1.92, 24.0, 0.06, "corv_gold2")
    d.put(blob(d, 3.1, 9.6, 0.22, 0.14), "umbra_black2")
    d.wear(ho & (d.h == 0), "hdeck", 8, 5, 0.4)
    return d


def booths():
    """Two tables by the window: white cloth, a lamp each, high red seats
    back to back."""
    m = model(84, 156, 34)
    X, Y = K.xy(m)
    for k, y in enumerate((38, -38)):
        for s in (-1, 1):                                                     # seats north and south of the table
            y0 = y + s * 26
            m.box(-38, y0 - 8, 0, 34, y0 + 8, 8, "bark")
            cushion(m, -37, y0 - 7, 34, y0 + 7, 8, 12, "red2", r=2)
            b = y0 + s * 8
            m.box(-38, min(b, b + s * 3), 0, 35, max(b, b + s * 3), 25, "corv_navy")
            m.box(-38, min(b, b + s * 3), 24, 35, max(b, b + s * 3), 26, "corv_gold")
        m.box(-36, y - 12, 14, 28, y + 12, 16, "ivory")
        front_y = y - 13
        m.box(-36, front_y, 8, 28, front_y + 1, 16, "ivory2")
        m.box(8, y - 2, 0, 12, y + 2, 14, "corv_gold2")
        rod(m, -28, y, 2.6, 16, 18, "corv_gold")
        rod(m, -28, y, 1, 18, 23, "corv_gold")
        for t in range(6):
            rod(m, -28, y, 5 - t * 0.5, 22 + t, 23 + t, "red" if t < 1 else "lamp_amber")
        for x, yy in ((-8, 7), (-8, -7), (16, 7), (16, -7)):
            if k and x > 0 and yy > 0:
                continue
            rod(m, x, y + yy, 4, 16, 17, "ivory2")
            rod(m, x, y + yy, 2.6, 16, 18, "ochre2" if k else "red2")
            rod(m, x + 6, y + yy, 1, 16, 21, "glass")
            rod(m, x + 6, y + yy, 1.6, 19, 21, "red_dark")
    m.box(8, -34, 16, 20, -27, 17, "ivory")                                    # the chess game
    X2 = (np.floor(X / 2) + np.floor(Y / 2)) % 2 == 0
    m.g[(X >= 8) & (X < 20) & (Y >= -34) & (Y < -27) & X2, 16] = M["umbra_black2"]
    return m


def bar_car():
    """The bar: green marble, brass rail, a wall of bottles, and stools
    bolted down for when the vanes shut."""
    m = model(82, 156, 48)
    m.box(32, -70, 0, 38, 72, 40, "bark")
    rnd = np.random.RandomState(8)
    for z in (12, 24, 36):
        m.box(26, -68, z - 2, 38, 70, z, "wood_warm2")
        for y in range(-65, 68, 6):
            if rnd.rand() < 0.86:
                c = ("teal2", "ochre", "red2", "atlas_green", "ivory2", "corv_gold")[rnd.randint(6)]
                rod(m, 30, y, 2, z, z + 5, c)
                rod(m, 30, y, 0.9, z + 5, z + 8, "gold2" if rnd.rand() < 0.4 else c)
    X, Y = K.xy(m)
    c = (X > -8) & (X < 10) & (np.abs(Y) < 60) | ((X > -8) & (X < 30) & (Y > 48) & (Y < 62))
    m.g[c, 0:16] = M["corv_navy"]
    m.g[c, 16:19] = M["atlas_green2"]
    m.g[c & (np.abs(np.sin(X * 0.2 + np.sin(Y * 0.16) * 2)) < 0.1), 18] = M["ivory2"]
    m.g[c & ~K.erode(c, 1), 17:19] = M["corv_gold"]
    line3(m, (-11, -58, 5), (-11, 58, 5), "corv_gold", r=1.1)
    for y in (-46, -20, 6, 32):
        rod(m, -24, y, 4, 0, 1, "corv_gold2")
        rod(m, -24, y, 1.6, 0, 11, "corv_gold2")
        rod(m, -24, y, 6.4, 11, 14, "red2")
    rod(m, 1, -42, 4, 19, 27, "steel2")                                        # shaker, glasses, cloche
    rod(m, 1, -42, 2.6, 27, 30, "steel")
    for y in (-28, -22, 10):
        rod(m, -1, y, 1, 19, 23, "glass")
        rod(m, -1, y, 2.2, 23, 26, "ochre" if y != 10 else "red2")
    m.ellipsoid((1, 26, 19), (7, 7, 6), "steel")
    rod(m, 1, 26, 1, 25, 27, "gold")
    return m


def wine():
    """The cellar: sixty bottles and two casks, all diplomatic gifts."""
    m = model(88, 26, 50)
    m.box(-42, -4, 0, 42, 10, 46, "bark2")
    gx, gy, gz = m._grid()
    f = (gy > -6) & (gy < -3)
    for i in range(7):
        for j in range(6):
            x, z = -36 + i * 7.6 + (j % 2) * 3.2, 5 + j * 7
            if x > 14 or (i * 5 + j * 3) % 11 == 0:
                continue
            q = np.hypot(gx - x, gz - z)
            m.fill(f & (q < 3), "wood_warm2")
            m.fill((gy > -8) & (gy < -3) & (q < 2), ("atlas_green2", "red2", "atlas_green2", "gold2")[(i + j) % 4])
    for z in (12, 34):
        q = np.hypot(gx - 29, gz - z)
        m.fill((gy > -8) & (gy < 8) & (q < 11), "wood_warm")
        m.fill((gy > -8.6) & (gy < 8) & (q < 11.4) & (q > 9.4), "gunmetal2")
        m.fill((gy > -9) & (gy < -7) & (np.abs(np.mod(gx, 4)) < 1) & (q < 9.4), "wood_warm2")
        m.box(28, -12, z - 6, 30, -8, z - 3, "brass")
    m.box(-43, -5, 46, 43, 11, 48, "wood_warm2")
    return m


def council():
    """The command table: a map of three fleets in enamel, under her own
    vanes in gold, half open. Seven chairs; the eighth was the traitor's."""
    m = model(136, 92, 40)
    X, Y = K.xy(m)
    e = np.hypot(X / 44.0, (Y + 2) / 22.0)
    m.g[e < 0.6, 0:12] = M["corv_navy2"]
    m.g[e < 1, 12:15] = M["bark"]
    m.g[(e < 1) & (e > 0.92), 14:16] = M["corv_gold"]
    m.g[e < 0.9, 15] = M["corv_navy"]
    m.g[(e < 0.9) & (np.abs(np.mod(e * 6, 1) - 0.5) < 0.07), 15] = M["blue2"]
    for x, y, c in ((-24, 3, "red"), (-18, -4, "red"), (-28, -5, "red"), (12, 6, "teal_glow"), (19, 1, "teal_glow"), (4, -9, "gold"), (10, -10, "gold")):
        m.box(x, y, 16, x + 3, y + 2, 18, c)
    for k in range(9):                                                         # the vanes, standing behind
        t = np.radians(18 + k * 18)
        line3(m, (0, 27, 14), (34 * np.cos(t), 27, 14 + 24 * np.sin(t)), "corv_gold" if k % 2 else "corv_gold2", r=1.5)
        m.ellipsoid((35 * np.cos(t), 27, 14 + 25 * np.sin(t)), (2, 1.6, 2), "red2")
    m.ellipsoid((0, 26, 14), (5, 3, 5), "corv_navy")
    for x, y in ((-56, 2), (56, 2), (-34, -30), (-11, -36), (13, -36), (36, -30)):
        m.box(x - 6, y - 6, 0, x + 6, y + 6, 8, "bark")
        cushion(m, x - 6, y - 6, x + 6, y + 6, 8, 11, "red2", r=2)
        if abs(x) > 50:
            s = 1 if x > 0 else -1
            m.box(min(x + s * 6, x + s * 8), y - 6, 0, max(x + s * 6, x + s * 8), y + 6, 24, "corv_navy")
    return m


def luggage():
    """Somebody else's luggage, held for a year in case they ask."""
    m = model(60, 98, 34)
    X, Y = K.xy(m)

    def trunk(x0, y0, z0, x1, y1, z1, c, t):
        m.box(x0, y0, z0, x1, y1, z1, c)
        for y in (y0 + 3, y1 - 5):
            m.box(x0, y, z0, x1, y + 2, z1 + 1, t)
        for x in (x0, x1 - 2):
            for y in (y0, y1 - 2):
                m.box(x, y, z1 - 2, x + 2, y + 2, z1 + 1, "corv_gold")
    trunk(-24, 4, 0, 16, 42, 16, "red_dark", "bark")
    trunk(-20, 10, 16, 8, 34, 26, "corv_navy", "wood_warm2")
    trunk(-22, -40, 0, 8, -4, 13, "wood_warm2", "bark2")
    trunk(14, -34, 0, 26, -8, 18, "teal2", "bark")
    for x, y, c in ((-12, -18, "ivory"), (-16, -30, "red"), (0, -26, "teal2"), (0, 16, "gold")):
        h = m.heights()
        q = (np.abs(X - x) < 3) & (np.abs(Y - y) < 2.4)
        for i, j in zip(*np.nonzero(q)):
            m.g[i, j, h[i, j] - 1] = M[c]
    rod(m, -4, -14, 7, 13, 18, "ivory2")
    rod(m, -4, -14, 7.4, 14, 15, "corv_gold")
    return m


# ================================================================ the Chamberlain


def chamberlain_deck():
    """A children's ward, except the children are drones: soft colours,
    a hopscotch, and a yellow road from the dock to the beds."""
    d = small(9, 26, "ivory2")
    d.put(d.area(0, 0, 9, 5), "corv_navy2")
    d.plates(d.area(0, 0, 9, 5), (2.2, 4.5, 6.8), (3.4,), "umbra_black2", "corv_navy")
    hab = d.area(0, 5, 9, 9)
    d.planks(hab, ("wood_warm", "ter_sand", "wood_warm"), "wood_warm2", 9, "x", 5)
    e = np.hypot(d.X - 2.3, d.Y - 7.5)                                         # a rag rug, in rounds
    for k, c in enumerate(("teal2", "ivory", "red2", "gold", "corv_navy", "ivory", "teal2", "fabric_rust")):
        d.put(hab & (e < 1.95 - k * 0.22), c, 1)
    wd = d.area(0, 9, 9, 17)
    d.put(wd, "ivory2")
    d.put(wd & ((np.floor(d.X * 1.5) + np.floor(d.Y * 1.5)) % 2 == 0), "fabric_sage")
    d.put(wd & ((np.mod(d.X * 1.5, 1) < 0.04) | (np.mod(d.Y * 1.5, 1) < 0.04)), "hdeck3")
    road = (np.abs(d.X - 5.7 - 0.5 * np.sin(d.Y * 1.3)) < 0.2) & (d.Y > 9.8) & (d.Y < 17)
    d.put(wd & road, "gold2")
    d.put(wd & road & (np.mod(d.Y, 0.5) < 0.06), "ochre")
    q = d.area(0.7, 10.6, 5.1, 15.4, 0.4)
    d.put(q, "floor2")
    d.put(q & ~d.area(0.8, 10.7, 5.0, 15.3, 0.35), "corv_gold2")
    d.put(q & (d.h == 0) & blob(d, 1.6, 14.7, 0.4, 0.2), "soot")
    ho = d.area(0, 17, 9, 26)
    d.put(ho, "hdeck3")
    d.plates(ho, (3.05, 5.95), (18.8, 22.1), "hdeck", "hdeck2")
    for x0 in (0.05, 6.05):
        frame(d, x0, 19.0, x0 + 2.9, 22.0, 0.07, "corv_gold2")
    for k, (x, y) in enumerate(((4.5, 18.6), (4.5, 19.3), (4.12, 20.0), (4.88, 20.0), (4.5, 20.7), (4.12, 21.4), (4.88, 21.4), (4.5, 22.1))):
        w = 0.34
        d.put(d.area(x - w, y - 0.32, x + w, y + 0.32), ("red2", "gold2", "teal2", "corv_navy")[k % 4])
        d.put(d.area(x - w + 0.05, y - 0.27, x + w - 0.05, y + 0.27), "ivory2")
    d.wear(ho & (d.h == 0), "hdeck2", 14, 4, 0.4)
    return d


def sewing():
    """The kitchen table is where patients get their faces back: a sewing
    machine, buttons, a toy drone with one eye so far."""
    m = model(98, 78, 34)
    X, Y = K.xy(m)
    for x in (-26, 22):
        m.box(x, -8, 0, x + 4, 10, 13, "corv_navy")
    t = rr_mask(m, -33, -13, 33, 15, 6)
    m.g[t, 13:16] = M["wood_warm"]
    m.g[t & ~K.erode(t, 1), 15] = M["corv_gold"]
    m.box(-28, 2, 16, -10, 10, 18, "umbra_black2")                              # the machine
    m.box(-14, 3, 18, -10, 9, 27, "corv_navy")
    m.box(-27, 4, 24, -10, 8, 28, "corv_navy")
    m.box(-27, 4, 18, -25, 7, 24, "steel")
    rod(m, -14, 6, 1.6, 28, 32, "red2")
    m.box(-26, -9, 16, -8, 2, 17, "red2")
    drone_toy(m, 4, 4, 16, 6.4, "gold", eye="teal_glow")
    for x, y, c in ((16, -4, "red"), (19, -1, "teal2"), (15, 0, "ivory"), (20, -5, "gold"), (18, 2, "corv_navy")):
        rod(m, x, y, 1.1, 16, 17, c)
    mug(m, 25, 8, 16, "red2")
    mug(m, -2, -9, 16, "ivory")
    for x, y, c in ((-20, -29, "teal2"), (8, -31, "red2"), (-14, 31, "gold2"), (16, 31, "corv_navy")):
        m.box(x - 6, y - 5, 0, x + 6, y + 6, 8, "wood_warm2")
        cushion(m, x - 7, y - 6, x + 7, y + 7, 8, 11, c, r=2)
    return m


def drawers():
    """Ninety drawers: eyes, left arms, right arms, voices, courage."""
    m = model(100, 26, 52)
    m.box(-47, -4, 0, 47, 10, 46, "wood_warm2")
    rnd = np.random.RandomState(3)
    for r in range(6):
        for c in range(11):
            x, z = -45 + c * 8.3, 2 + r * 7.3
            col = ("ivory2", "teal2", "ivory2", "gold2", "ivory2", "red2", "fabric_sage")[rnd.randint(7)]
            out = 5 if (r, c) in ((3, 4), (1, 8)) else 1
            front(m, x, x + 7, z, z + 6, col, proud=out)
            front(m, x + 3, x + 4, z + 2, z + 4, "corv_gold", proud=out + 1)
            if out > 1:
                m.box(x + 1, -8, z + 5, x + 6, -5, z + 7, "teal_glow" if r == 3 else "steel")
    m.box(-48, -5, 46, 48, 11, 48, "corv_navy")
    drone_toy(m, -34, 3, 48, 3, "ivory")
    for x, c in ((-10, "red2"), (-6, "gold2"), (4, "teal2")):
        rod(m, x, 3, 2, 48, 51, c)
    return m


def dock():
    """The dock: a patient the size of a sofa on a padded cradle, its shell
    off; one long arm holds the lamp, the other a very small screwdriver."""
    m = model(140, 144, 60)
    gx, gy, gz = m._grid()
    X, Y = K.xy(m)
    c = rr_mask(m, -36, -34, 36, 36, 14)
    m.g[c, 0:9] = M["corv_navy"]
    m.g[K.erode(c, 3), 9:12] = M["fabric_sage"]
    m.g[c & ~K.erode(c, 2), 8:10] = M["corv_gold"]
    r = np.sqrt((gx / 27.0) ** 2 + ((gy - 1) / 25.0) ** 2 + ((gz - 20) / 15.0) ** 2)
    m.fill((r < 1) & (gz > 9), "gold2")
    m.fill((r < 1) & (np.abs(gz - 20) < 1.4), "umbra_black2")
    open_ = (gx > -10) & (gx < 20) & (gy > -10) & (gy < 16) & (gz > 27)
    m.g[np.broadcast_to(open_, m.g.shape) & np.broadcast_to(r < 1.05, m.g.shape)] = 0
    m.fill(open_ & (gz < 29), "gunmetal2")
    for x, y, h, mt in ((-6, 10, 4, "copper"), (2, 4, 6, "teal_glow"), (12, 10, 4, "red2"), (12, -4, 3, "brass"), (-4, -5, 3, "steel")):
        rod(m, x, y, 3, 28, 28 + h, mt)
    line3(m, (4, 4, 32), (14, 9, 31), "red", r=0.7)
    line3(m, (0, 3, 32), (-5, -4, 30), "teal2", r=0.7)
    m.box(-14, -28, 14, 14, -22, 24, "umbra_black2")                            # its face, asleep
    front(m, -9, -3, 18, 19, "teal_glow", proud=1)
    front(m, 3, 9, 18, 19, "teal_glow", proud=1)
    for s in (-1, 1):
        m.ellipsoid((s * 32, 0, 14), (7, 10, 5), "gunmetal2")
    m.ellipsoid((-52, -44, 6), (13, 13, 6), "gold2")                            # the shell it came out of
    m.ellipsoid((-52, -44, 9), (10, 10, 5), "gunmetal2")
    for x, y, ex, ey, hx, hy, c in ((-54, 50, -46, 14, -10, 14, "ivory"), (56, 44, 50, 4, 16, 2, "ivory")):
        rod(m, x, y, 10, 0, 6, "corv_navy")
        rod(m, x, y, 6, 6, 14, "corv_gold2")
        line3(m, (x, y, 14), (ex, ey, 46), c, r=3)
        line3(m, (ex, ey, 46), (hx, hy, 48), "corv_gold", r=2.2)
        m.ellipsoid((ex, ey, 46), (4.4, 4.4, 4.4), "corv_navy")
        if x < 0:
            rod(m, hx, hy, 6, 44, 48, "ivory")
            rod(m, hx, hy, 4.6, 43, 44, "lamp_white")
        else:
            line3(m, (hx, hy, 48), (hx - 3, hy, 36), "steel", r=0.8)
    return m


def ward():
    """Three beds, three patients: one asleep, one bandaged, one who is
    better and wants to go."""
    m = model(60, 152, 28)
    for k, (y, cov, body_) in enumerate(((52, "teal2", "ivory"), (2, "red2", "orange2"), (-48, "gold2", "teal"))):
        m.box(-22, y - 20, 0, 24, y + 22, 5, "wood_warm")
        m.box(-22, y + 19, 0, 24, y + 22, 17, "wood_warm2")
        cushion(m, -20, y - 18, 22, y + 18, 5, 8, "ivory", r=3)
        cushion(m, -10, y + 7, 12, y + 17, 8, 11, "ivory2", r=3)
        if k < 2:
            cushion(m, -20, y - 19, 22, y + 1, 7, 11, cov, r=3)
            for x in range(-16, 20, 9):
                m.box(x, y - 15, 11, x + 3, y - 12, 12, "ivory")
            drone_toy(m, 1, y + 6, 9, 7.4, body_, eye="teal_glow_dim" if k == 0 else "teal_glow", bandage=k == 1)
        else:
            cushion(m, -20, y - 19, 4, y - 8, 7, 10, cov, r=3)
            drone_toy(m, 8, y - 2, 12, 7.4, body_, eye="gold")
            line3(m, (17, y, 19), (23, y - 2, 27), "gunmetal2", r=1)
    return m


def waiting():
    """The waiting room: three old drones on a bench with a magazine."""
    m = model(92, 52, 34)
    for x in (-36, 30):
        m.box(x, 2, 0, x + 5, 16, 9, "corv_gold2")
    m.box(-41, 0, 9, 41, 18, 11, "corv_navy")
    m.box(-41, 16, 9, 41, 19, 24, "corv_navy")
    m.box(-41, 16, 23, 41, 19, 25, "corv_gold")
    drone_toy(m, -26, 8, 11, 8, "rusty", eye="lamp_amber")
    drone_toy(m, 0, 8, 11, 6.4, "atlas_green", eye="teal_glow")
    drone_toy(m, 25, 8, 11, 8.4, "steel2", eye="lamp_red", bandage=True)
    m.box(-3, -4, 13, 6, 0, 14, "ivory")
    m.box(1, -4, 14, 2, 0, 15, "red2")
    rod(m, -34, -14, 6, 0, 8, "ochre")
    bush(m, [(-34, -14, 14, 7), (-38, -12, 19, 5), (-30, -15, 18, 5)], 4)
    return m


PIECES = {
    "lancer": {"block": block, "juke": juke, "chest": chest, "bike_a": lambda: bike(True), "bike_b": lambda: bike(False),
               "cot_a": lambda: cot(WAR, "war_gun", "ivory2", "war_red", "ivory", None, 5),
               "cot_b": lambda: cot(WAR, "war_gun", "ivory2", "umbra_black2", "ivory", book, 10)},
    "broadsword": {"tea": tea, "foils": foils, "missiles": missiles, "dummy": dummy, "cups": cups,
                   "cot_a": lambda: cot(WAR, "bark", "ivory", "war_red2", "ochre", None, 4),
                   "cot_b": lambda: cot(WAR, "bark", "ivory", "corv_navy", "ivory", book, 7)},
    "cataphract": {"mess": mess_box, "sarge": sarge, "agility": agility, "kitbags": kitbags,
                   "cot_a": lambda: cot(WAR, "gunmetal2", "ivory2", "olive", "ochre2", None, 4),
                   "cot_b": lambda: cot(WAR, "gunmetal2", "ivory2", "war_red2", "ivory2", bear, 9)},
    "castellan": {"dial": dial, "clocks": clocks, "works": works, "gears": gears,
                  "cot_a": lambda: cot(CRV, "bark", "ivory", "corv_navy", "corv_gold", None, 5),
                  "cot_b": lambda: cot(CRV, "bark", "ivory", "red2", "corv_gold", book, 8)},
    "consul": {"booths": booths, "bar": bar_car, "wine": wine, "council": council, "luggage": luggage,
               "cot_a": lambda: cot(CRV, "corv_navy", "ivory", "red2", "corv_gold", None, 6),
               "cot_b": lambda: cot(CRV, "corv_navy", "ivory", "atlas_green2", "corv_gold", book, 6)},
    "chamberlain": {"sewing": sewing, "drawers": drawers, "dock": dock, "ward": ward, "waiting": waiting,
                    "cot_a": lambda: cot(CRV, "wood_warm", "ivory", "teal2", "gold", None, 8),
                    "cot_b": lambda: cot(CRV, "wood_warm", "ivory", "fabric_rust", "ivory", bear, 5)},
}
DECKS = {"lancer": lancer_deck, "broadsword": broadsword_deck, "cataphract": cataphract_deck,
         "castellan": castellan_deck, "consul": consul_deck, "chamberlain": chamberlain_deck}
