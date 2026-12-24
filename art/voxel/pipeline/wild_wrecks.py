"""Ships that came down in the wild (godot/src/planets/wildsites/wrecks.gd).

    python3 wild_wrecks.py [name ...]     then import in Godot

Each ship is drawn once, whole, as a shape along its own length (ship()), and
section() cuts a length out of it: torn ends, bare frames where the plates went,
decks inside, soot, and the earth it pushed up. So the pieces of one wreck belong
together.  `vx_ww_<ship>_<piece>`:

    war     a grey escort, wedge shaped     bow, mid, stern
    haul    a round-backed freighter        bow, mid, stern
    fast    a white courier with wings      nose, tail
    barge   a spine with cargo racks        head, rack, tug
    post    a mail boat, on her nose        tail (it stands up)
    old     a keel and ribs from long ago   keel
    box_0..2, pod, bell                     what fell off them
"""
import math
import random
import sys

import numpy as np

import finer as V
from crashed_ship import soot
from settlement import patch


# length, plates, band, height of the middle over the ground
SHIPS = {
    "war": (250, ("war_gun2", "war_gun2", "war_gun"), "war_red2", 7),
    "haul": (250, ("steel", "steel2", "steel"), "teal2", 6),
    "fast": (170, ("white2", "white2", "ivory2"), "banner", 7),
    "barge": (240, ("ochre2", "ochre2", "opt_yellow2"), "opt_iron", 6),
}


def outline(k, s):
    """Half width and half height at s (0 the nose, 1 the stern), and how square."""
    if k == "war":
        w = 5 + 33 * np.clip(s / 0.62, 0, 1) ** 0.75
        return w, 5 + 21 * np.clip(s / 0.5, 0, 1) ** 0.7, 3.2
    if k == "haul":
        t = np.sqrt(np.clip(1 - (1 - np.clip(s / 0.3, 0, 1)) ** 2.4, 0, 1))
        e = 1 - 0.3 * np.clip((s - 0.86) / 0.14, 0, 1)
        return 2 + 27 * t * e, 2 + 27 * t * e, 2.5
    if k == "fast":
        t = np.clip(np.sin(math.pi * np.clip(s * 0.86 + 0.02, 0, 1)), 0, 1) ** 0.6
        return 1 + 15 * t, 1 + 15 * t, 2.1
    t = np.clip(s / 0.12, 0, 1) ** 0.5
    return 4 + 11 * t, 4 + 9 * t, 5.0


def section(k, a, b, seed, wide=54, high=46, roll=0.0, bare=0.35, open_a=True, open_b=True):
    """The length from a to b (0 to 1) of ship k, rolled on its side by `roll`."""
    L, plates, band, zc = SHIPS[k]
    m = V.Model(int((b - a) * L) + 26, wide * 2, high)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    s = (a + b) / 2 + X / L
    sh = m.g.shape
    n = V.noise3(sh, 13.0, seed) * 0.65 + V.noise3(sh, 4.0, seed + 1) * 0.35
    c, q = math.cos(roll), math.sin(roll)
    y, z = Y * c + (Z - zc) * q, (Z - zc) * c - Y * q
    w, h, p = outline(k, s)
    d = np.abs(y / w) ** p + np.abs(z / h) ** p
    di = np.abs(y / np.maximum(w - 2.4, 0.4)) ** p + np.abs(z / np.maximum(h - 2.4, 0.4)) ** p
    ends = np.ones(sh, bool)
    ragged = (n - 0.5) * 34 / L
    if open_a:
        ends &= s > a + ragged + 0.012
    if open_b:
        ends &= s < b - ragged - 0.012
    ends &= (s > 0.0) & (s < 1.0)
    skin = (d < 1) & (di >= 1) & ends
    inside = (di < 1) & ends
    patch(m, skin, plates, seed + 2, 11.0, (0.36, 0.7))
    along = s * L
    row = np.floor((y / w + 1) * 3.5)                                 # plates of uneven length, laid like bricks
    m.fill(skin & (np.mod(along + row * 7.3, 19) < 0.6) & (z > 0), "gunmetal2")
    pick = np.mod(np.floor((along + row * 7.3) / 19) * 7 + row * 5, 11)
    m.fill(skin & (pick == 3) & (z > 0) & (np.mod(along + row * 7.3, 19) >= 0.6), plates[2] if k != "haul" else "radiator")
    # what makes each ship itself
    if k == "war":
        m.fill(skin & (np.abs(np.abs(y) - w * 0.62) < 2.6) & (z > 0), band)
        spine = (np.abs(y) < 7) & (z > h - 3) & (z < h + 4) & ends & (s > 0.22) & (s < 0.93)
        m.fill(spine, "war_gun")
        m.fill(spine & (np.mod(along, 12) < 1), "gunmetal2")
        house = (np.abs(y) / 15) ** 3 + (np.abs(along - 0.70 * L) / 21) ** 3
        m.fill((house < 1) & (z > h - 4) & (z < h + 9) & ends, "war_gun2")
        m.fill((house < 0.6) & (z > h + 8) & (z < h + 14) & ends, "war_gun")
        m.fill((house < 1.05) & (house > 0.75) & (z > h + 4) & (z < h + 7) & ends, "window_dim")
        for at, yy in ((0.34, 0), (0.50, 15), (0.50, -15)):            # her turrets
            r = np.hypot(along - at * L, y - yy)
            m.fill((r < 8) & (z > h * 0.85 - 3) & (z < h + 6 - r * 0.25) & ends, "gunmetal")
            for t in (-2.4, 2.4):
                m.fill((np.abs(y - yy - t) < 1.1) & (np.abs(z - h - 3) < 1.1) & (along < at * L - 4) & (along > at * L - 21) & ends, "steel2")
    if k == "haul":
        m.fill(skin & (np.abs(z - h * 0.42) < 2.4), band)
        for i in range(4):                                            # hold doors along the back
            at = (0.36 + i * 0.13) * L
            on = skin & (np.abs(along - at) < 12) & (np.abs(y) < 13) & (z > 0)
            m.fill(on, "ivory2" if i % 2 else "steel2")
            m.fill(on & ((np.abs(np.abs(along - at) - 12) < 0.9) | (np.abs(np.abs(y) - 12.2) < 0.9) | (np.abs(y) < 0.6)), "opt_yellow2")
        for i in range(3):
            m.fill(skin & (np.hypot(along - (0.13 + i * 0.05) * L, z - h * 0.05) < 2.2) & (np.abs(y) > 4), "dark")
    if k == "fast":
        m.fill(skin & (np.abs(y) < 3.4) & (z > 0), band)
        m.fill(skin & (np.mod(along, 40) < 3) & (z > 0), band)
        m.fill(skin & (s > 0.12) & (s < 0.21) & (z > h * 0.45), "dark")
        sweep = (s - 0.50) * L - np.abs(y) * 0.75
        wing = (np.abs(y) > 8) & (np.abs(y) < 46 + n * 5) & (sweep > 0) & (sweep < 34 - np.abs(y) * 0.38) & (np.abs(z + 1 - np.abs(y) * 0.05) < 1.8)
        wing &= ends & ~((y > 26) & (n > 0.42))
        patch(m, wing, plates, seed + 5, 9.0)
        m.fill(wing & (sweep < 3), band)
        m.fill(wing & (np.mod(np.abs(y), 11) < 0.7), "gunmetal2")
        fin = (np.abs(y) < 1.4) & (z > 0) & (z < h + 20) & (s > 0.74 + z / 260) & (s < 0.92 + z / 900) & ends
        m.fill(fin, "white2")
        m.fill(fin & (z > h + 10), band)
    if k == "barge":
        m.fill(skin & (np.mod(along + np.abs(z) * 0.8, 26) < 4) & (np.abs(y) > w - 3), "gunmetal")
        house = (s < 0.16) & (s > 0.03) & (np.abs(y) < 13) & (z > h - 4) & (z < h + 14) & ends
        m.fill(house, "ivory2")
        m.fill(house & (z > h + 6) & (z < h + 11) & ((np.abs(y) > 11.6) | (s < 0.036) | (s > 0.154)), "window_dim")
        m.fill(house & (z > h + 13), "ochre2")
        for i in range(5):                                            # racks of boxes to both sides
            at = (0.27 + i * 0.125) * L
            for t in (-1, 1):
                if (i * 2 + t + seed) % 5 == 0:
                    continue
                box = (np.abs(along - at) < 12.5) & (np.abs(y - t * 25) < 9.5) & (np.abs(z + 1) < 9.5) & ends
                col = ("rust2", "teal2", "steel2", "banner", "ochre")[(i * 3 + t) % 5]
                m.fill(box, col)
                m.fill(box & (np.mod(along, 3) < 1) & ((np.abs(y - t * 25) > 8.6) | (z > 7.6)), "gunmetal2" if col != "steel2" else "radiator")
            for zz in (-7, 9):
                m.fill((np.abs(along - at - 15) < 1.4) & (np.abs(y) < 36) & (np.abs(z - zz) < 1.3) & ends, "gunmetal")
            m.fill((np.abs(along - at - 15) < 1.4) & (np.abs(np.abs(y) - 35.5) < 1.2) & (z < 10) & ends, "gunmetal")
    if k != "barge" and b > 0.97:                                       # engines, cold
        for yy, rr in {"war": ((-20, 9), (0, 10), (20, 9)), "haul": ((-9, 8), (9, 8)), "fast": ((0, 9),)}[k]:
            r = np.hypot(y - yy, z - 1)
            x1 = along - 0.985 * L
            m.fill((r < rr + x1 * 0.15) & (r > rr - 2.6 + x1 * 0.15) & (x1 > -2) & (x1 < 11), "gunmetal")
            m.fill((r < rr - 2) & (x1 > -2) & (x1 < 3), "soot")
            m.fill((r < 3) & (x1 > 0) & (x1 < 4), "ember")
    if k == "barge" and b > 0.97:
        blk = (np.abs(y) < 24) & (np.abs(z) < 13) & (s > 0.86) & (s < 0.985)
        patch(m, blk, ("gunmetal", "war_gun2", "steel2"), seed + 6, 8.0)
        m.fill(blk & (np.mod(along, 9) < 1.2) & (z > 11), "radiator")
        for yy in (-13, 13):
            r = np.hypot(y - yy, z)
            m.fill((r < 11) & (r > 8) & (s > 0.98), "steel2")
            m.fill((r < 8) & (s > 0.975) & (s < 0.99), "soot")
    # plates off towards the tears: frames and decks stand in the open
    near = np.zeros(sh)
    if open_a:
        near = np.maximum(near, 1 - (s - a) * L / 38)
    if open_b:
        near = np.maximum(near, 1 - (b - s) * L / 38)
    near = np.clip(near, 0, 1)
    hole = V.noise3(sh, 15.0, seed + 7) * 0.75 + V.noise3(sh, 4.0, seed + 8) * 0.25 + near * bare * 1.5
    gone = skin & (hole > 0.88) & (Z > 3)
    frame = np.mod(along, 11) < 2
    m.fill(gone, 0)
    m.fill(skin & (hole > 0.83) & ~gone, "soot")
    m.fill(gone & frame, "gunmetal")
    m.fill(gone & (np.mod(row, 4) == 0), "steel2")
    for zz, col in ((-2, "gunmetal2"), (10, "deck2")):
        m.fill(inside & (np.abs(z - zz) < 0.8) & (n < 0.62 if zz > 0 else True), col)
    m.fill(inside & (np.mod(along, 33) < 1.2) & (n < 0.66), "war_gun")
    rnd = random.Random(seed)
    for _ in range(9):                                                # what was stowed on those decks
        x0, y0 = rnd.uniform(-m.sx / 2 + 14, m.sx / 2 - 14), rnd.uniform(-14, 14)
        on = inside & (np.abs(X - x0) < 3.4) & (np.abs(y - y0) < 3) & (z > -1.4) & (z < 5)
        m.fill(on, rnd.choice(("opt_iron", "rust2", "ochre2", "teal2", "red_dark")))
    for _ in range(4):
        x0 = (rnd.choice((-1, 1)) * (m.sx / 2 - 15)) if open_a and open_b else (m.sx / 2 - 15) * (1 if open_b else -1)
        y0 = rnd.uniform(-0.6, 0.6) * wide * 0.5
        if (inside[int((x0 + m.sx / 2) * inside.shape[0] / m.sx), :, :]).any():
            m.sag((x0, y0, zc + 9), (x0 + rnd.uniform(-7, 7), y0 + rnd.uniform(-8, 8), 2), 2, 0.5, rnd.choice(("copper", "dark", "red_dark")))
    m.fill((m.g > 0) & (V.noise3(sh, 9.0, seed + 9) + near * 0.35 > 0.98), "soot")
    m.fill((m.g > 0) & (z < -1) & (V.noise3(sh, 6.0, seed + 11) > 0.62), "rust_streak")
    bank(m, seed + 10, mats=BURNT)
    return m


def export(m, name):
    """One sheet can't hold a long tall model: it is cut into storeys, name_p0,
    _p1 ... The plans set them on each other (STOREYS in wildsites/kit.gd)."""
    if m.soft:
        m.soften()
    m.soft = False
    high = int(m.heights().max()) + 1
    room = V.MAX_SHEET // (m.g.shape[0] + 2) - 2
    if high <= room:
        m.export(name, blend=False, preview=False)
        print("built", name, flush=True)
        return
    n = -(-high // (room - room % 2))
    step = -(-high // n)
    step += step % 2
    whole = m.g
    for i in range(n):
        m.g = whole[:, :, i * step:(i + 1) * step]
        m.sz = m.g.shape[2]
        m.export("%s_p%d" % (name, i), blend=False, preview=False)
    print('storeys "%s": [%d, %.1f],' % (name, n, step / 2), flush=True)


BURNT = ("ter_soil", "ter_scorch", "ter_scorch")                       # the ground a ship slid over


def bank(m, seed, big=6.0, reach=9.0, mats=("ter_rego2", "ter_rego1", "ter_rego1")):
    """The earth it lies in: a low uneven bank all round, highest against the hull."""
    foot = m.g[:, :, :6].any(axis=2)
    r = foot.shape[0] / m.sx
    h = foot.astype(np.float32)
    for _ in range(3):                                                # a soft fall away from it
        k = int(reach * r / 3)
        for ax in (0, 1):
            c = np.cumsum(np.pad(h, [(k + 1, k) if q == ax else (0, 0) for q in (0, 1)]), axis=ax)
            h = (np.take(c, range(2 * k + 1, c.shape[ax]), ax) - np.take(c, range(0, c.shape[ax] - 2 * k - 1), ax)) / (2 * k + 1)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = V.noise3(m.g.shape, 9.0, seed)[:, :, :1] * 0.6 + V.noise3(m.g.shape, 3.0, seed + 1)[:, :, :1] * 0.4
    edge = np.clip(np.minimum(m.sx / 2 - np.abs(X), m.sy / 2 - np.abs(Y)) / 8, 0, 1)
    top = big * np.clip(h * 1.9, 0, 1)[:, :, None] * (0.25 + 1.3 * n) * edge - 0.7
    patch(m, (m.g == 0) & (Z < top), mats, seed + 2, 7.0)
    rnd = random.Random(seed)
    for _ in range(int(m.sx * m.sy / 700)):                           # clods and stones in it
        i, j = rnd.randrange(foot.shape[0]), rnd.randrange(foot.shape[1])
        if 0.15 < h[i, j] < 0.6 and edge[i, j, 0] > 0.6 and not foot[i, j]:
            m.dot(i / r - m.sx / 2, j / r - m.sy / 2, max(0, top[i, j, 0]), rnd.choice(("rock2", "rock3", mats[1])), rnd.uniform(1.2, 2.6))


def war(i):
    return section("war", *((0.0, 0.36), (0.33, 0.66), (0.60, 1.0))[i], 200 + i * 20, 52, 46, (0.16, -0.10, 0.12)[i], (0.32, 0.4, 0.34)[i], i > 0, i < 2)


def haul(i):
    return section("haul", *((0.0, 0.38), (0.35, 0.68), (0.64, 1.0))[i], 300 + i * 20, 40, 42, (0.28, -0.2, 0.34)[i], (0.3, 0.46, 0.34)[i], i > 0, i < 2)


def fast(i):
    return section("fast", *((0.0, 0.46), (0.42, 1.0))[i], 400 + i * 20, (26, 56)[i], 46, (0.2, -0.12)[i], 0.3, i > 0, i < 1)


def barge(i):
    return section("barge", *((0.0, 0.36), (0.36, 0.70), (0.68, 1.0))[i], 500 + i * 20, 44, 40, (0.1, -0.06, 0.14)[i], 0.3, i > 0, i < 2)


def post():
    """A mail boat driven into the ground to the cockpit; her stern is in the air."""
    m = V.Model(76, 66, 104)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    u = Z * 0.95 + X * 0.30                                            # along the ship, from the ground up
    v = X * 0.95 - Z * 0.30 + 8
    n = V.noise3(m.g.shape, 9.0, 601) * 0.7 + V.noise3(m.g.shape, 3.0, 602) * 0.3
    w = 11 + 5 * np.clip(u / 40, 0, 1) - 3 * np.clip((u - 66) / 22, 0, 1)
    d = np.abs(v / w) ** 2.6 + np.abs(Y / w) ** 2.6
    di = np.abs(v / (w - 2.4)) ** 2.6 + np.abs(Y / (w - 2.4)) ** 2.6
    ends = u < 86
    skin = (d < 1) & (di >= 1) & ends
    patch(m, skin, ("ochre2", "ochre2", "ochre"), 603, 10.0)
    m.fill(skin & (np.mod(u, 15) < 0.8), "gunmetal2")
    m.fill(skin & (u > 58) & (u < 64), "ivory2")
    m.fill(skin & (u > 34) & (u < 38), "ivory2")
    hole = (n + np.clip((v + 4) / 40, 0, 1) * 0.2 > 0.71) & (u > 10) & (u < 70)
    m.fill(skin & (n + np.clip((v + 4) / 40, 0, 1) * 0.2 > 0.67) & (u < 74), "soot")
    m.fill(skin & hole, 0)
    m.fill(skin & hole & (np.mod(u, 9) < 1.8), "gunmetal")
    for uu in (22, 46, 68):
        m.fill((di < 1) & (np.abs(u - uu) < 0.9), "deck2")
    for s in (-1, 1):                                                 # stub wings, one bent
        fin = (s * Y > 9) & (s * Y < (33 if s < 0 else 24)) & (u > 52 + s * Y * 0.7) & (u < 80 + s * Y * 0.15) & (np.abs(v - (0 if s < 0 else (Y - 9) * 0.4)) < 1.6)
        patch(m, fin, ("ochre2", "ochre", "ochre2"), 604 + s, 8.0)
        m.fill(fin & (u < 55 + s * Y * 0.7), "ivory2")
    for a, r in ((-7, 6), (7, 6)):
        rr = np.hypot(v, Y - a)
        m.fill((rr < r + (u - 84) * 0.14) & (rr > r - 2.4) & (u > 82) & (u < 94), "gunmetal")
        m.fill((rr < r - 2) & (u > 82) & (u < 87), "soot")
    m.sag((14, -10, 44), (20, -14, 16), 4, 0.5, "copper")
    m.sag((4, -13, 30), (9, -18, 4), 3, 0.5, "dark")
    r = np.hypot(X + 8, Y * 1.05)                                    # the ground she burst open
    a = np.arctan2(Y, X + 8)
    up = (4 + 7 * V.noise3(m.g.shape, 8.0, 608)[:, :, :1]) * np.exp(-((r - 20) / 5.5) ** 2) * (0.75 + 0.25 * np.sin(a * 5))
    patch(m, (m.g == 0) & (Z < up - 0.8), BURNT, 609, 6.0)
    return m


def old():
    """The keel and ribs of something that came down long before anyone lived here."""
    m = V.Model(210, 104, 58)
    rnd = random.Random(700)
    m.bar((-100, 0, 0), (100, 2, 1), 4.2, "rusty")
    m.bar((-100, 0, 3.4), (100, 2, 4.2), 1.6, "opt_iron")
    for i in range(12):
        x = -92 + i * 16.6
        k = math.sin(math.pi * (i + 1.2) / 13.6)
        ry, rz = 18 + 28 * k, 16 + 34 * k
        for s in (-1, 1):
            if (i, s) in ((3, -1), (4, -1), (8, 1), (10, -1)):          # some have gone; a way in between them
                stop = 0.30
            else:
                stop = rnd.uniform(0.78, 1.0) if i % 3 else rnd.uniform(0.55, 0.8)
            pts = []
            for t in np.linspace(0, stop, 12):
                a = t * 2.35
                pts.append((x + 5 * t + rnd.uniform(-0.3, 0.3), s * ry * math.sin(a) ** 0.8 if a < math.pi / 2 else s * ry * math.sin(a), 1 + rz * (1 - math.cos(a)) * 0.62))
            for j, (a, b) in enumerate(zip(pts, pts[1:])):
                r = 2.9 - 1.5 * j / 11
                m.bar(a, b, r, "rusty" if (i + j) % 5 else "opt_iron")
                m.bar((a[0] + r * 0.8, a[1], a[2] + 0.6), (b[0] + r * 0.8, b[1], b[2] + 0.6), r * 0.45, "opt_iron")
    for s, z0, x0, x1 in ((-1, 22, 20, 74), (1, 26, -76, -30), (1, 15, -20, 58)):
        k = 34 if z0 > 20 else 41
        m.bar((x0, s * k, z0), (x1, s * k, z0 + 2), 1.4, "opt_iron")
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = V.noise3(m.g.shape, 8.0, 701)
    m.fill((m.g > 0) & (n > 0.66), "bark")
    m.fill((m.g > 0) & (n < 0.3), "opt_iron2")
    bank(m, 702, 5.0, 12.0)
    return m


def box(i):
    """A cargo box, burst."""
    m = V.Model(46, 30, 26)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    a = (0.12, -0.22, 0.05)[i]
    z = Z * math.cos(a) - X * math.sin(a) + (1, 3, 1)[i]
    x = X * math.cos(a) + Z * math.sin(a)
    n = V.noise3(m.g.shape, 7.0, 720 + i)
    on = (np.abs(x) < 17) & (np.abs(Y) < 9) & (z < 17) & (Z >= 0)
    core = (np.abs(x) < 15.6) & (np.abs(Y) < 7.6) & (z < 15.6)
    col = ("rust2", "teal2", "banner")[i]
    m.fill(on, col)
    m.fill(on & (np.mod(x, 3) < 1), "gunmetal2")
    m.fill(on & ((np.abs(x) > 15.6) | (z > 15.8)) & (np.abs(np.abs(Y) - 8.2) < 0.9), "gunmetal")
    m.fill(core, 0)
    m.fill(on & (n > 0.62) & (Y < 3), 0)
    m.fill(on & (n > 0.57) & (n <= 0.62), "soot")
    rnd = random.Random(730 + i)
    for _ in range(7):
        x0, y0 = rnd.uniform(-12, 17), rnd.uniform(-12, 2)
        m.block(x0 - 2.4, y0 - 2, 0, x0 + 2.4, y0 + 2, rnd.uniform(3, 5), rnd.choice(("wood_warm2", "opt_iron", "ochre2", "ivory2")), 0.4)
    bank(m, 740 + i, 3.0, 5.0)
    return m


def pod():
    """An escape pod with its hatch blown and its chute behind it."""
    m = V.Model(56, 32, 24)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    q = ((X + 12) / 13) ** 2 + (Y / 10) ** 2 + ((Z - 7) / 10) ** 2
    m.fill(q < 1, "ivory2")
    m.fill((q < 1) & (np.abs(X + 12) < 2), "orange")
    m.fill((q < 1) & (np.abs(X + 20) < 1), "gunmetal2")
    m.fill((q < 1.02) & (np.hypot(X + 9, Z - 8) < 5) & (Y < -5), "dark")
    m.fill((q < 1.1) & (np.abs(np.hypot(X + 9, Z - 8) - 5.4) < 0.8) & (Y < -5), "orange")
    m.dot(-14, 0, 18, "lamp_red", 1.2)
    n = V.noise3(m.g.shape, 6.0, 750)
    r = np.hypot((X - 14) / 12, Y / 13)
    m.fill((r < 1 + n * 0.2) & (Z < 1.2 + n * 4.6) & (X > 0), "ivory")
    m.fill((r < 1 + n * 0.2) & (Z < 1.2 + n * 4.6) & (X > 0) & (np.mod(np.arctan2(Y, X - 14), math.pi / 3) < math.pi / 6), "orange")
    for s in (-5, 0, 5):
        m.bar((-1, s * 0.5, 8), (8, s * 1.6, 3), 0.4, "dark")
    bank(m, 751, 3.0, 5.0)
    return m


def bell():
    """An engine torn off whole, on its side."""
    m = V.Model(62, 40, 34)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    r = np.hypot(Y, Z - 12)
    R = 10 + 6 * np.clip((X - 4) / 22, 0, 1) ** 0.7
    n = V.noise3(m.g.shape, 8.0, 760)
    m.fill((r < R) & (r > R - 2.6) & (X > 2) & (X < 27 - n * 6), "steel2")
    m.fill((r < R + 0.8) & (r > R - 1) & (X > 2) & (X < 25) & (np.mod(X, 7) < 1.2), "gunmetal2")
    m.fill((r < 11) & (X > -24) & (X < 3), "war_gun2")
    m.fill((r < 12) & (r > 10) & (X > -24) & (X < 3) & (np.mod(X, 9) < 2), "gunmetal")
    for i in range(9):
        a = i * math.tau / 9
        m.bar((-22, 11.6 * math.cos(a), 12 + 11.6 * math.sin(a)), (2, 11 * math.cos(a), 12 + 11 * math.sin(a)), 0.9, ("copper", "pipe", "opt_iron")[i % 3])
    m.fill((r < 7) & (X > 3) & (X < 6), "ember")
    m.bar((-24, 4, 16), (-29, 7, 4), 1.4, "copper")
    m.sag((-24, -5, 14), (-28, -12, 1), 3, 0.6, "dark")
    soot(m, 761, 0.74)
    bank(m, 762, 4.0, 6.0)
    return m


PARTS = {"war": (war, ("bow", "mid", "stern")), "haul": (haul, ("bow", "mid", "stern")), "fast": (fast, ("nose", "tail")),
         "barge": (barge, ("head", "rack", "tug")), "box": (box, (0, 1, 2)), "post": (post, ()), "old": (old, ()), "pod": (pod, ()), "bell": (bell, ())}


def todo(want=()):
    for k, (fn, names) in PARTS.items():
        for i, n in enumerate(names or (None,)):
            name = "vx_ww_" + k + ("" if n is None else "_%s" % n)
            if not want or k in want or name in want:
                yield name, (lambda f=fn, j=i, a=bool(names): f(j) if a else f())


if __name__ == "__main__":
    for name, make in todo(sys.argv[1:]):
        export(make(), name)
