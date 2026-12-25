"""Galaxy at Large: the DOORS BETWEEN A SHIP'S ROOMS (vx_gw_<maker>_<s|b><part>):
wide frames built into the partition and the parts that move in them. A maker
has one family with two sizes: `s` for small and medium ships (a way 1.5 tiles
wide in a frame of 3 tiles), `b` for large ones (2.25 tiles in a frame of 5).

Run from the repo root:
    python3 art/voxel/pipeline/ship_ways.py [makers or models...] [--fast]

| Maker | Small ships | Big ships |
|---|---|---|
| opt | a cog on each post lowers two slabs into the sill | two hazard doors on toothed racks, driven by big cogs |
| war | the bolt turns, toothed halves slam back | the lock turns, a wedge drops, the shoulders slam aside |
| hlx | four louvres turn edge on and sink | shells slide one behind the other |
| hal | swing doors that open away from you | a brass lift gate folds, crimson doors behind it part |
| atl | plank doors roll aside along a rail | slatted curtains wind up on a drum in each post |
| crv | a gold star turns, glazed doors glide | eight glazed panels fold like a screen |
| umb | cut corner to corner: one half sinks, one slides | a jagged seam unzips, band after band |
| tid | hand wheels spin, riveted leaves swing | clips turn, wheels spin, thick doors part |
| oru | a row of gold pipes sinks in a wave | the same from the middle out, a pipe organ |
| ths | two great leaves turn away from you | petals fall open to the sides |

The parts are moved by godot/src/art/gangway_kits.gd WAYS. Fine voxels (32 to
a tile), x = east, y = north, z = up. The frame stands on the ground, 12 under
the deck; moving parts have their foot on the deck.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import model  # noqa: E402
from gangways import both, grid  # noqa: E402
from ship_cabin import DECK, S, WALL, body, cut_top, front, oruun, paint, raise_top, thessil  # noqa: E402

M = V.M
H = 22                                   # how tall a door stands over the deck
OUT = {"s": 24, "b": 36}                 # half the opening
HALF = {"s": 48, "b": 80}                # half the frame
TOP = WALL + 4


def pair(m, x0, x1, *a, **k):
    """front() on both posts: x0 to x1 out from the middle."""
    front(m, x0, x1, *a, **k)
    front(m, -x1, -x0, *a, **k)


def frame(s, z):
    """What every frame shares: two posts deep enough to hold a door, the sill
    with its track, a lamp strip along the way's edges."""
    o, w = OUT[z], HALF[z]
    m = model(2 * w, 18, TOP + 4)
    X, Y = K.xy(m)
    for q in (-1, 1):
        a, b = sorted((q * o, q * w))
        body(m, s, a, -7, 0, b, 7, TOP, s["a"], top=s["a2"], r=3, soft=2)
    m.box(-o, -7, 0, o, 7, DECK, s["k2"])
    way = np.abs(X) < o
    paint(m, way, s["k"])
    paint(m, way & (np.abs(np.abs(Y) - 6) < 0.6), s["t"])
    paint(m, way & (np.abs(Y) < 2.1), "dark")                     # the track
    paint(m, way & (np.abs(np.abs(Y) - 2.6) < 0.6), "steel2")
    front(m, -o, o, 5, 7, s["glow"])
    pair(m, o, w, DECK, DECK + 2, s["k2"])
    # the pocket's mouth: a dark slot with a bright lip
    Xs, Ys, Z = grid(m)
    m.fill((np.abs(Xs) > o) & (np.abs(Xs) < o + 1.1) & (Z >= DECK) & (Z < TOP - 1), s["t"], only_solid=True)
    m.fill((np.abs(Xs) > o) & (np.abs(Xs) < o + 1.1) & (np.abs(Ys) < 2.6) & (Z >= DECK) & (Z < DECK + H), "dark", only_solid=True)
    return m


# ================================================================ Optimus


def opt_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    # gearbox: the cover is off, the cog runs in a dark well
    c = o + (12 if z == "s" else 17)
    r = 9 if z == "s" else 13
    Xs, Ys, Z = grid(m)
    well = (np.abs(np.abs(Xs) - c) < r) & (Z > DECK + 1) & (Z < TOP - 3) & (Ys < -4)
    m.fill(well, 0)
    m.fill((np.abs(np.abs(Xs) - c) < r) & (Z > DECK + 1) & (Z < TOP - 3) & (Ys > -4) & (Ys < -3), "dark", only_solid=True)
    # corner bolts and hazard cap
    paint(m, (A > o + 2) & (A < w - 1) & (np.abs(Y) < 5) & (np.mod(np.floor(X + Y), 10) < 5), s["t"])
    paint(m, (A > o + 2) & (A < w - 1) & (np.abs(Y) < 5) & (np.mod(np.floor(X + Y), 10) >= 5), s["k"])
    paint(m, (A > o + 5) & (A < w - 4) & (np.abs(Y) < 2.4), "steel2")
    if z == "b":
        # a ram's housing and lamps on the outer half of each post
        pair(m, w - 13, w - 3, DECK + 4, TOP - 6, s["k"], proud=1)
        for k in range(DECK + 6, TOP - 8, 4):
            pair(m, w - 11, w - 5, k, k + 2, s["k2"])
        raise_top(m, (np.abs(A - (w - 8)) < 3) & (np.abs(Y) < 3), 2, "steel")
        raise_top(m, (np.abs(A - (w - 8)) < 2) & (np.abs(Y) < 2), 1, s["light"])
    else:
        raise_top(m, (np.abs(A - (w - 5)) < 2) & (np.abs(Y) < 2), 2, s["light"])
    return m


def cog(s, r, teeth):
    """A cog lying against the post, its face to the south."""
    n = int(2 * r + 6)
    m = model(n, 5, n)
    X, Y, Z = grid(m)
    z = Z - n / 2
    d = np.hypot(X, z)
    a = np.arctan2(z, X)
    t = np.cos(a * teeth) > 0
    m.fill((d < r - 1.6) | ((d < r + 1.2) & t), "steel2")
    m.fill((d < r - 2.6) & (Y < 0), "steel", only_solid=True)
    m.fill((d < r - 3.6) & (d > r * 0.42) & (np.cos(a * 4) > 0.25), 0)
    m.fill((d < r * 0.42) & (Y < 0), s["t"], only_solid=True)
    m.fill(d < 1.6, "dark", only_solid=True)
    return m


def opt_slab(s, i):
    """Half the height of the way, all of its width: the lower drops first."""
    m = model(50, 8, 14)
    m.box(-24, -2 - i * 0, 0, 24, 2, 11, s["k"])
    both(m, -23, 23, 1, 10, s["a"], proud=1)
    if i == 0:
        for x in range(-24, 24, 8):
            for k in range(6):
                both(m, x + k, x + k + 4, 2 + k, 3 + k, s["t"])
                both(m, x + k + 4, x + k + 8, 2 + k, 3 + k, "dark")
    else:
        both(m, -16, 16, 3, 8, "glass")
        both(m, -1, 1, 3, 8, s["k"])
        for x in (-20, 19):
            both(m, x, x + 1, 2, 3, "steel")
            both(m, x, x + 1, 8, 9, "steel")
    X, Y = K.xy(m)
    paint(m, (np.abs(X) < 24) & (np.abs(Y) < 2), s["t"] if i else "steel2")
    return m


def opt_leaf(s, side):
    m = model(38, 9, H + 3)
    q = -1 if side else 1
    m.box(-18, -3, 0, 18, 3, H, s["k"])
    both(m, -17, 17, 1, H - 1, s["a"], proud=1)
    X, Y, Z = grid(m)
    face = np.abs(Y) > 2.6
    chev = np.mod(np.floor(X + np.abs(Z - H / 2) * 1.0), 12) < 6
    band = (X < -4) & (np.abs(X) < 17) & face & (Z > 1) & (Z < H - 1)
    m.fill(band & chev, s["t"], only_solid=True)
    m.fill(band & ~chev, "dark", only_solid=True)
    both(m, 2, 12, 12, 18, "glass")
    both(m, 2, 12, 3, 9, s["k"])
    both(m, 4, 10, 5, 7, s["k2"])
    both(m, -18, -16, 0, H, "steel2", proud=1)
    A, B = K.xy(m)
    paint(m, (np.abs(A) < 18) & (np.abs(B) < 2), s["t"])
    return m


def rack(s):
    """The toothed bar on a door's face: it runs out over the post."""
    m = model(42, 5, 7)
    m.box(-21, -1, 0, 21, 1, 3, "steel2")
    X, Y, Z = grid(m)
    m.fill((np.mod(np.floor(X), 5) < 3) & (np.abs(Y) < 1) & (Z < 5), "steel")
    return m


# ================================================================ Wartech


def war_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    Xs, Ys, Z = grid(m)
    a = np.abs(Xs)
    # armour laid back in steps away from the way
    for i, d in enumerate((3, 9, 15) if z == "s" else (4, 14, 24, 34)):
        cut = (a > o + d) & (a < o + d + 5) & (Ys < -4) & (Z > DECK + 2) & (Z < TOP - 3) & (np.abs(Z - (DECK + 13)) < 9)
        lean = (Z - DECK) * 0.35
        m.fill(cut & (a > o + d + lean * 0.6) & (a < o + d + 3 + lean * 0.6), s["t"] if i == 0 else s["k2"], only_solid=True)
    paint(m, (A > o + 2) & (np.abs(Y) < 1.2) & (A < w - 3), s["k2"])
    paint(m, (A > o + 3) & (A < o + 8) & (np.abs(Y) < 4), s["t"])
    for x in ((w - 7,) if z == "s" else (o + 14, w - 9)):          # recoil cylinders let into the cap
        cyl = (np.abs(A - x) < 4) & (np.abs(Y) < 5)
        cut_top(m, cyl, 2, "dark")
        raise_top(m, cyl & (np.abs(Y) < 2), 3, "steel2")
        raise_top(m, cyl & (np.abs(Y) < 1), 1, "steel")
    pair(m, w - 6, w - 3, TOP - 9, TOP - 5, s["light"], proud=1)
    return m


def war_leaf(s, side):
    m = model(30, 9, H + 3)
    X, Y, Z = grid(m)
    m.fill((X > -12) & (X < 12) & (np.abs(Y) < 3) & (Z < H), s["a"])
    tooth = np.mod(np.floor(Z / 5.5), 2) == side
    m.fill((X > -15) & (X < -12) & (np.abs(Y) < 3) & (Z < H) & tooth, s["a2"])
    m.fill((X < -9) & ~tooth, 0)
    both(m, -7, 11, 2, 8, s["a2"], proud=1)
    both(m, -7, 11, 14, 20, s["a2"], proud=1)
    both(m, -9, 12, 10, 12, s["t"])
    both(m, 5, 8, 16, 18, s["light"])
    A, B = K.xy(m)
    paint(m, np.abs(B) < 1, s["t"])
    return m


def bolt(s, r):
    """The lock: a disc with a bar across it."""
    n = 2 * r + 4
    m = model(n, 5, n)
    X, Y, Z = grid(m)
    z = Z - n / 2
    d = np.hypot(X, z)
    m.fill(d < r, s["k"])
    m.fill((d < r) & (d > r - 1.5), s["t"], only_solid=True)
    m.fill((np.abs(z) < r * 0.3) & (d < r + 1), "steel")
    m.fill((np.abs(z) < 0.9) & (np.abs(X) < r * 0.6) & (Y < -1), s["light"], only_solid=True)
    return m


def wedge_edge(X, Z):
    """Where the wedge of the big door ends: half its width at each height."""
    return 33 - Z * 1.7


def war_wedge(s):
    m = model(74, 9, H + 3)
    X, Y, Z = grid(m)
    e = wedge_edge(X, Z)
    body_ = (np.abs(X) < e) & (np.abs(Y) < 3) & (Z < 17)
    m.fill(body_, s["a2"])
    m.fill(body_ & (np.abs(X) > e - 2.4), s["t"])
    f = body_ & (np.abs(Y) > 2)
    m.fill(f & (np.abs(X) < e - 6) & (Z > 2) & (Z < 11), s["k"])
    m.fill(f & (np.abs(X) < e - 8) & (np.mod(np.floor(Z), 3) == 1) & (Z > 2) & (Z < 11), s["k2"])
    return m


def war_shoulder(s, side):
    """The rest of the way: leans over the wedge."""
    m = model(38, 9, H + 3)
    X, Y, Z = grid(m)
    x = X + 18                             # out from the seam
    b = (x > np.maximum(0, wedge_edge(x, Z) * (Z < 17))) & (x < 36) & (np.abs(Y) < 3) & (Z < H)
    m.fill(b, s["a"])
    f = b & (np.abs(Y) > 2)
    e = wedge_edge(x, Z)
    m.fill(f & (Z < 17) & (x < e + 2), s["k2"])
    m.fill(f & (x > e + 6) & (x > 14) & (x < 33) & (Z > 3) & (Z < 18), s["a2"])
    m.fill(f & (Z > 18) & (Z < 20), s["t"])
    m.fill(f & (x > 28) & (x < 31) & (Z > 8) & (Z < 14), s["light"])
    A, B = K.xy(m)
    paint(m, (np.abs(B) < 2) & (np.mod(np.floor(A), 9) < 4), s["t"])
    return m


# ================================================================ Helix


def hlx_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    Xs, Ys, Z = grid(m)
    a = np.abs(Xs)
    # the post swells out of the wall in one soft curve
    h = TOP - 1 - np.clip((a - o - 6) / (w - o - 6), 0, 1) ** 2 * (TOP - WALL - 1)
    m.fill((a > o) & (Z > h), 0)
    paint(m, A > o + 1, s["a"])
    paint(m, (A > o + 4) & (A < w - 2) & (np.abs(Y) < 0.6), "cyan_dim")
    pair(m, o + 5, w - 3, DECK + 5, DECK + 6, s["t"])
    pair(m, o + 5, w - 3, TOP - 12, TOP - 11, s["a2"])
    c = o + (13 if z == "s" else 23)
    for r, mat in ((6.4, s["t"]), (5, "dark"), (3.6, "cyan_dim"), (2, "helix_glow")):      # the eye that sees you come
        m.fill((np.hypot(a - c, Z - DECK - 12) < r) & (Ys < -5.5), mat, only_solid=True)
    if z == "b":
        for x in (o + 10, o + 36):
            pair(m, x, x + 2, DECK + 7, TOP - 13, s["glow"])
    return m


def louvre(s):
    m = model(14, 6, H + 2)
    X, Y, Z = grid(m)
    lens = np.abs(Y) < 2.2 * np.sqrt(np.clip(1 - (X / 6.2) ** 2, 0, 1)) + 0.3
    m.fill((np.abs(X) < 6) & lens & (Z < H), s["a"])
    m.fill((np.abs(X) < 1.1) & lens & (Z > 3) & (Z < H - 3), s["light"], only_solid=True)
    m.fill((np.abs(X) < 6) & lens & (np.abs(Z - 2.5) < 0.6), s["t"], only_solid=True)
    A, B = K.xy(m)
    paint(m, np.abs(A) < 6, "ivory")
    paint(m, np.abs(A) < 2, s["t"])
    return m


def shell_leaf(s, i):
    """One of three shells of half a door; the first carries the lit edge."""
    m = model(16, 5, H + 2)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < 7) & (np.abs(Y) < 1) & (Z < H), s["a"])
    m.fill((X > 4) & (np.abs(X) < 7) & (Z < H), s["a2"], only_solid=True)
    m.fill((X < 4.5) & (X > -5.5) & (Z > 9) & (Z < 18) & ((X + 1) ** 2 / 26 + (Z - 13.5) ** 2 / 20 < 1), "glass", only_solid=True)
    m.fill((np.abs((X + 1) ** 2 / 26 + (Z - 13.5) ** 2 / 20 - 1.15) < 0.2), s["t"], only_solid=True)
    m.fill(np.abs(Z - 4.5) < 0.6, s["t"], only_solid=True)
    if i == 0:
        m.fill((X < -5) & (Z < H), s["light"], only_solid=True)
    A, B = K.xy(m)
    paint(m, np.abs(A) < 7, "ivory" if i else s["t"])
    return m


# ================================================================ Halcyon


def hal_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    Xs, Ys, Z = grid(m)
    a = np.abs(Xs)
    # panelling with a brass bead, fluted brass columns by the way
    for x0, x1 in (((o + 9, w - 2),) if z == "s" else ((o + 10, o + 25), (o + 28, w - 2))):
        pair(m, x0, x1, DECK + 3, TOP - 7, s["t2"], proud=1)
        pair(m, x0 + 1, x1 - 1, DECK + 4, TOP - 8, "red2")
        c = (x0 + x1) / 2.0                          # a tall lit pane in a brass arch
        pane = (np.abs(a - c) < 3.4) & (Z > DECK + 6) & (Z < TOP - 12) | (np.hypot(a - c, Z - TOP + 12) < 3.4)
        m.fill((Ys < -6) & (np.abs(a - c) < 4.6) & (Z > DECK + 5) & (Z < TOP - 12) | (Ys < -6) & (np.hypot(a - c, Z - TOP + 12) < 4.6), s["t"], only_solid=True)
        m.fill((Ys < -6) & pane, "window", only_solid=True)
        m.fill((Ys < -6) & pane & (np.abs(a - c) < 0.6), s["t"], only_solid=True)
    col = (a > o + 1) & (a < o + 8)
    m.fill(col & (Ys < -4) & (Z >= DECK) & (Z < TOP - 2), s["t2"], only_solid=True)
    m.fill(col & (Ys < -4) & (np.mod(np.floor(a - o), 2) == 0) & (Z > DECK + 3) & (Z < TOP - 5), s["t"], only_solid=True)
    paint(m, (A > o + 9) & (A < w) & (np.abs(Y) < 4.5), "wood_warm")
    paint(m, (A > o + 9) & (A < w) & (np.abs(np.abs(Y) - 4.6) < 0.6), s["t"])
    ball = np.hypot(A - (o + 4.5), Y)
    paint(m, ball < 4.5, s["t"])
    raise_top(m, ball < 3.2, 1, "ivory")
    raise_top(m, ball < 2.4, 2, "lamp_amber")
    return m


def swing(s):
    """Hinged at its west edge."""
    m = model(26, 7, H + 2)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < 12) & (np.abs(Y) < 1.6) & (Z < H), "red2")
    r = np.hypot(X, Z - 14)
    rim = (np.abs(X) > 10.6) | (Z < 1.5) | (Z > H - 1.5)
    m.fill(rim & (np.abs(X) < 12) & (np.abs(Y) < 2.4) & (Z < H), s["t"])
    m.fill((r < 5.6) & (np.abs(Y) < 2.4), s["t"])
    m.fill((r < 4.2) & (np.abs(Y) < 2.4), "window")
    m.fill((np.abs(X) < 0.6) & (r < 4.2) & (np.abs(Y) < 2.4), s["t"])
    m.box(-9, -2, 2, 9, 2, 5, s["t2"], only_solid=False)            # the kick plate
    m.box(8, -3, 8, 9, 3, 13, "ivory")
    return m


def hal_leaf(s):
    m = model(38, 6, H + 2)
    m.box(-18, -2, 0, 18, 2, H, "red2")
    X, Y, Z = grid(m)
    f = (np.abs(Y) > 1) & (Z < H)
    d = np.hypot(X + 18, Z - 1)                          # half a sun, whole when the doors meet
    ray = np.mod(np.floor(np.arctan2(Z - 1, X + 18) / 0.2), 2) == 0
    m.fill(f & (d > 9) & (d < 30) & ray & (Z > 2) & (Z < H - 2) & (X < 16), s["t"], only_solid=True)
    m.fill(f & (d < 8), s["t"], only_solid=True)
    m.fill(f & (d < 6), "window", only_solid=True)
    both(m, -18, 18, 0, 2, s["t"])
    both(m, -18, 18, H - 2, H, s["t"])
    A, B = K.xy(m)
    paint(m, (np.abs(A) < 18) & (np.abs(B) < 2), s["t"])
    return m


def bar(s, n):
    """One bar of the lift gate, lying along x."""
    m = model(n + 2, 3, 4)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < n / 2) & (np.abs(Y) < 1) & (Z < 2), s["t"])
    m.fill((np.abs(np.abs(X) - n / 2 + 1) < 1) | (np.abs(X) < 1), s["t2"], only_solid=True)
    return m


def stile(s):
    """The gate's leading post, with its handle."""
    m = model(5, 5, H + 2)
    m.box(-1, -1, 0, 1, 1, H, s["t"])
    m.box(-1, -2, 8, 1, -1, 13, "ivory")
    return m


# ================================================================ partitions


def panel(s):
    """The wall between the frames: a dark foot, a face and a cap, to work on."""
    m = model(32, 16, WALL + 6)
    m.box(-16, -4, 0, 16, 5, WALL, s["k"])
    front(m, -16, 16, DECK + 3, WALL - 3, s["a"])
    front(m, -16, 16, DECK, DECK + 2, s["k2"])
    m.box(-16, -5, WALL - 3, 16, 6, WALL, s["a"])
    front(m, -16, 16, WALL - 4, WALL - 3, s["glow"])
    X, Y = K.xy(m)
    paint(m, (Y < -4) | (Y > 5), s["t"])
    return m


def pipe(m, y, z, r, mat, x0=-16, x1=16):
    X, Y, Z = grid(m)
    m.fill((X > x0) & (X < x1) & (np.hypot(Y - y, Z - z) < r), mat)


def opt_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    if v == 0:                                  # the ship's own pipes, run along the bay between two ribs
        m.fill((np.abs(X) < 13) & (Y < -1) & (Z > DECK + 3) & (Z < WALL - 4), 0)
        for z, r, mat in ((DECK + 6, 2.2, "copper"), (DECK + 11, 1.7, "steel2"), (DECK + 15, 1.7, s["t"])):
            pipe(m, -3, z, r, mat, -13, 13)
            m.fill((np.abs(X - 5) < 1.2) & (np.hypot(Y + 3, Z - z) < r + 0.9), "steel")
        d = np.hypot(X + 6, Z - DECK - 11)
        m.fill((d < 4) & (Y < -4) & (Y > -7), "steel2")
        m.fill((d < 3) & (Y < -6), "window")
    else:                                       # tread plate with a tool board
        front(m, -13, 13, DECK + 4, WALL - 6, s["k"], proud=1)
        for x, h, mat in ((-10, 9, "steel"), (-6, 7, s["t"]), (-2, 10, "steel"), (3, 8, "rusty"), (8, 10, "steel")):
            front(m, x, x + 1, WALL - 8 - h, WALL - 8, mat, proud=2)
            front(m, x - 1, x + 2, WALL - 10, WALL - 8, mat, proud=2)
    front(m, -16, -13, DECK, WALL - 1, s["a"], proud=2)
    front(m, 13, 16, DECK, WALL - 1, s["a"], proud=2)
    paint(m, np.abs(B - 0.5) < 3.6, "steel2")
    pipe(m, -1.4, WALL + 1, 1.6, "copper")
    pipe(m, 2.4, WALL + 1, 1.6, s["k"])
    for x in (-15, 13):
        m.box(x, -4, WALL, x + 2, 5, WALL + 3, s["t"])
    return m


def war_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    if v == 0:                                  # sloped plates, a slit of red behind them
        for x0 in (-15, 1):
            for k in range(14):
                front(m, x0 + k // 3, x0 + 14, DECK + 4 + k, DECK + 5 + k, s["a2"], proud=2 if k < 11 else 1)
        front(m, -16, 16, DECK + 18, DECK + 19, s["light"])
        front(m, -1, 1, DECK + 3, WALL - 4, s["t"])
    else:                                       # a rack of spare magazines behind a bar
        front(m, -13, 13, DECK + 4, WALL - 5, "dark", sink=2)
        for i, x in enumerate(range(-12, 12, 4)):
            front(m, x, x + 3, DECK + 5, WALL - 9 - (i % 2) * 2, ("olive2", "steel2")[i % 2])
            front(m, x, x + 3, WALL - 11 - (i % 2) * 2, WALL - 9 - (i % 2) * 2, s["t"])
        front(m, -14, 14, DECK + 10, DECK + 12, "steel", proud=2)
    paint(m, np.abs(B - 0.5) < 3.6, s["a2"])
    step = np.mod(np.floor(A + 16), 16)
    raise_top(m, (step > 1) & (step < 14) & (np.abs(B - 0.5) < 3), 2, s["a"])
    paint(m, (step > 3) & (step < 12) & (np.abs(B - 0.5) < 1), s["k2"])
    paint(m, (step > 11) & (step < 14) & (np.abs(B - 0.5) < 3), s["t"])
    return m


def hlx_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    q = ((X / 13.5) ** 4 + ((Z - DECK - 11) / 7.5) ** 4)
    f = Y < -3
    if v == 0:                                  # a soft window with the next room's light in it
        m.fill(f & (q < 1.25), s["t"], only_solid=True)
        m.fill(f & (q < 0.8), "glass", only_solid=True)
        m.fill(f & (q < 0.8) & (Z < DECK + 9), "cyan_dim", only_solid=True)
        m.fill(f & (q < 0.8) & (np.abs(X + Z - DECK - 8) < 1.6), "window", only_solid=True)
    else:                                       # padded panels round a light
        for x in (-16, 0):
            front(m, x + 1, x + 15, DECK + 4, WALL - 5, "ivory2", proud=1)
        front(m, -1, 1, DECK + 5, WALL - 6, s["light"], proud=2)
    # a bed of plants let into the cap
    bed = np.abs(B - 0.5) < 3.2
    cut_top(m, bed & (np.abs(A) < 14), 2, "bark2")
    rnd = np.random.default_rng(5 + v)
    for _ in range(26):
        x, y, r = rnd.uniform(-13, 13), rnd.uniform(-2.4, 3.2), rnd.uniform(1.2, 2.4)
        blob = (X - x) ** 2 + (Y - y) ** 2 + ((Z - WALL - rnd.uniform(0, 1.5)) * 1.1) ** 2 < r * r
        m.fill(blob, ("leaf1", "leaf2", "leaf3")[rnd.integers(3)])
    return m


def hal_wall(s, v):
    m = panel(s)
    A, B = K.xy(m)
    X, Y, Z = grid(m)
    front(m, -16, 16, DECK + 2, DECK + 8, "wood_warm")
    front(m, -16, 16, DECK + 8, DECK + 9, s["t"], proud=1)
    if v == 0:                                  # buttoned velvet over the wainscot
        front(m, -15, 15, DECK + 10, WALL - 5, "red2", proud=1)
        tuft = (np.mod(np.floor(X + 16) + np.floor(Z) * 1, 8) == 0) & (np.mod(np.floor(Z), 4) == 0)
        m.fill(tuft & (Y < -4) & (Z > DECK + 9) & (Z < WALL - 5), s["t"], only_solid=True)
    else:                                       # a wall lamp between two mirrors
        for x in (-14, 5):
            front(m, x, x + 9, DECK + 10, WALL - 5, s["t"], proud=1)
            front(m, x + 1, x + 8, DECK + 11, WALL - 6, "glass")
            for k in range(5):
                front(m, x + 2 + k, x + 3 + k, DECK + 12 + k, DECK + 13 + k, "window")
        front(m, -1, 1, DECK + 9, DECK + 15, s["t"], proud=2)
        front(m, -2, 2, DECK + 15, DECK + 19, "lamp_amber", proud=2)
    paint(m, np.abs(B - 0.5) < 3.6, "wood_warm")
    paint(m, np.abs(np.abs(B - 0.5) - 3.4) < 0.6, "wood_warm2")
    pipe(m, 0.5, WALL + 3, 1.1, s["t"])                       # a brass rail along the top
    for x in (-12, 4):
        m.box(x, 0, WALL, x + 1, 1, WALL + 2, s["t2"])
    return m


# ================================================================ Atlas


def atl_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    # timber posts in steel shoes, lashed with strap
    pair(m, o + 2, w - 1, DECK + 3, TOP - 3, "wood_warm", proud=1)
    for x in range(o + 6, w - 2, 5):
        pair(m, x, x + 1, DECK + 3, TOP - 3, "wood_warm2")
    pair(m, o + 1, w, DECK + 2, DECK + 6, s["a2"], proud=2)
    paint(m, A > o + 1, "wood_warm")
    paint(m, (A > o + 1) & (np.abs(Y) < 1.2), "wood_warm2")
    strap = (A > w - 9) & (A < w - 5)
    paint(m, strap, s["t"])
    pair(m, w - 9, w - 5, DECK + 6, TOP, s["t"], proud=1)
    pair(m, w - 9, w - 5, TOP - 12, TOP - 8, "steel", proud=2)
    if z == "b":                                  # a well for the drum the slats roll up on
        Xs, Ys, Z = grid(m)
        c = o + 15
        well = (np.hypot(np.abs(Xs) - c, Ys + 4) < 9.5) & (Z >= DECK + 1)
        m.fill(well, 0)
        rim = (np.hypot(A - c, Y + 4) < 11.5) & (np.hypot(A - c, Y + 4) >= 9.5)
        paint(m, rim, s["a"])
        raise_top(m, rim, 1, s["a"])
    else:
        paint(m, (A > o + 1) & (A < o + 7) & (np.abs(Y) < 5), s["a"])
        raise_top(m, (np.hypot(A - o - 4, Y) < 2), 2, s["light"])
    return m


def atl_barn(s):
    """Planks in a green frame, hung from two wheels on a rail."""
    m = model(28, 6, H + 4)
    X, Y, Z = grid(m)
    b = (np.abs(X) < 13) & (np.abs(Y) < 1.5) & (Z < H)
    m.fill(b, "wood_warm")
    m.fill(b & (np.mod(np.floor(X), 5) == 0), "wood_warm2")
    f = (np.abs(X) < 13) & (np.abs(Y) < 2.4) & (Z < H)
    m.fill(f & ((np.abs(X) > 10.5) | (Z < 2.5) | (Z > H - 2.5) | (np.abs(np.abs(X) * 0.85 - np.abs(Z - H / 2)) < 1.3)), s["a"])
    m.fill((np.abs(X - 8.5) < 1.1) & (np.abs(Y) < 3) & (Z > 7) & (Z < 14), s["t"])
    return m


def wheel(s, r):
    n = int(2 * r + 3)
    m = model(n, 4, n)
    X, Y, Z = grid(m)
    d = np.hypot(X, Z - n / 2)
    m.fill((d < r) & (np.abs(Y) < 1.2), "steel2")
    m.fill((d < r - 1) & (np.abs(Y) < 1.2) & ((np.abs(X) < 0.8) | (np.abs(Z - n / 2) < 0.8)), "steel")
    return m


def atl_slats(s):
    """A curtain of slats, stiff enough to stand."""
    m = model(38, 6, H + 2)
    X, Y, Z = grid(m)
    q = np.mod(np.floor(X + 18), 4)
    m.fill((np.abs(X) < 18) & (np.abs(Y) < 1.6) & (Z < H), "wood_warm")
    m.fill((q == 3) & (np.abs(Y) > 0.6), 0)
    m.fill((np.abs(X) < 18) & (np.abs(Y) < 1.6) & ((np.abs(Z - 4) < 1) | (np.abs(Z - H + 4) < 1)), s["a"], only_solid=True)
    m.fill((X < -13) & (X > -18) & (np.abs(Y) < 2.6) & (Z < H), s["a"])
    m.fill((X < -15) & (X > -17) & (np.abs(Y) < 3) & (Z > 7) & (Z < 14), s["t"])
    return m


def atl_drum(s):
    m = model(20, 20, H + 6)
    X, Y, Z = grid(m)
    d = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    m.fill((d < 8.6) & (Z < H + 1), "wood_warm")
    m.fill((d > 7) & (np.cos(a * 11) < -0.6), 0)
    m.fill((d < 9) & ((np.abs(Z - 4) < 1) | (np.abs(Z - H + 4) < 1)), s["a"], only_solid=True)
    m.fill((d < 6.4) & (Z >= H + 1) & (Z < H + 2), s["a"])
    m.fill((d < 6.4) & (Z >= H + 2) & (Z < H + 3) & ((np.abs(X) < 1.1) | (np.abs(Y) < 1.1)), s["t"])
    m.fill((d < 2) & (Z >= H + 1) & (Z < H + 5), "steel")
    return m


def atl_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    front(m, -16, 16, DECK + 4, WALL - 4, "wood_warm")
    for z in range(DECK + 8, WALL - 4, 5):
        front(m, -16, 16, z, z + 1, "wood_warm2")
    if v == 0:                                  # nets and coiled line on pegs
        for x, r, mat in ((-8, 5, s["t"]), (5, 4.4, "rusty")):
            d = np.hypot(X - x, Z - DECK - 11)
            m.fill((d < r) & (d > r - 2.2) & (Y < -4) & (Y > -7), mat)
            m.fill((np.abs(X - x) < 1) & (np.abs(Z - DECK - 15) < 1) & (Y < -4) & (Y > -8), "steel")
    else:                                       # manifest board
        front(m, -12, 12, DECK + 6, WALL - 6, s["a"], proud=1)
        for i, x in enumerate((-10, -3, 4)):
            front(m, x, x + 6, DECK + 8, WALL - 8, s["t"], proud=1)
            for z in range(DECK + 9, WALL - 9, 2):
                front(m, x + 1, x + 5 - (z + i) % 3, z, z + 1, "wood_warm2")
    paint(m, np.abs(B - 0.5) < 3.6, "wood_warm")
    paint(m, (np.abs(B - 0.5) < 0.7), "wood_warm2")
    for x in (-12, 4):                          # tie-down cleats
        m.box(x, -1, WALL, x + 7, 1, WALL + 2, s["a2"])
        m.box(x + 2, -1, WALL, x + 5, 1, WALL + 1, "dark")
    return m


# ================================================================ Corvane


def star(X, Z, r):
    a = np.arctan2(Z, X)
    long, short = np.abs(np.cos(a * 2)) ** 3, np.abs(np.sin(a * 2)) ** 3        # eight points, as on a compass
    return np.hypot(X, Z) < r * np.maximum(0.4 + 0.6 * long, 0.4 + 0.36 * short)


def crv_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    Xs, Ys, Z = grid(m)
    a = np.abs(Xs)
    spans = ((o + 7, w - 2),) if z == "s" else ((o + 7, o + 24), (o + 26, w - 2))
    for x0, x1 in spans:
        pair(m, x0, x1, DECK + 3, TOP - 5, s["t"], proud=1)
        pair(m, x0 + 1, x1 - 1, DECK + 4, TOP - 6, s["a2"])
        m.fill((Ys < -6) & star(a - (x0 + x1) / 2, Z - DECK - 13, 6.5), s["t"], only_solid=True)
        m.fill((Ys < -6) & (np.hypot(a - (x0 + x1) / 2, Z - DECK - 13) < 1.6), s["light"], only_solid=True)
    pair(m, o + 1, o + 5, DECK, TOP - 1, s["t2"], proud=1)
    pair(m, o + 2, o + 4, DECK + 3, TOP - 4, s["t"], proud=1)
    paint(m, A > o + 1, s["a"])
    paint(m, (A > o + 3) & (A < w - 2) & (np.abs(np.abs(Y) - 4) < 0.6), s["t"])
    for x0, x1 in spans:
        c = (x0 + x1) / 2
        raise_top(m, star(A - c, Y, 5), 1, s["t"])
    return m


def crv_leaf(s, w):
    """Glazing in gold bars over a navy panel."""
    m = model(w + 2, 7, H + 2)
    h = w / 2
    m.box(-h, -2, 0, h, 2, H, s["a"])
    both(m, -h + 1, h - 1, 9, H - 2, "window")
    both(m, -h + 1, h - 1, 2, 8, s["a2"])
    both(m, -h, h, 8, 9, s["t"])
    both(m, -h, h, H - 2, H, s["t"])
    both(m, -h, -h + 1, 0, H, s["t"])
    both(m, h - 1, h, 0, H, s["t"])
    if w > 14:
        for x in range(int(-h) + 6, int(h) - 2, 6):
            both(m, x, x + 1, 9, H, s["t"])
    X, Y, Z = grid(m)
    m.fill((np.abs(Y) > 1) & (np.abs(X) + np.abs(Z - 5) < 2.6), s["t"], only_solid=True)
    A, B = K.xy(m)
    paint(m, np.abs(A) < h, s["t"])
    return m


def rosette(s):
    m = model(18, 5, 18)
    X, Y, Z = grid(m)
    z = Z - 9
    m.fill((np.hypot(X, z) < 5) & (np.abs(Y) < 1), s["a2"])
    m.fill(star(X, z, 8) & (np.abs(Y) < 1.6), s["t"])
    m.fill((np.hypot(X, z) < 2) & (np.abs(Y) < 2.4), "ivory")
    return m


def crv_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    if v == 0:                                  # shelves of books behind a gold rail
        front(m, -14, 14, DECK + 4, WALL - 5, "dark", sink=2)
        rnd = np.random.default_rng(3)
        for z in (DECK + 4, DECK + 12):
            x = -14
            while x < 13:
                n = int(rnd.integers(1, 3))
                front(m, x, min(14, x + n), z, z + int(rnd.integers(5, 7)), ("red2", "ivory2", "corv_navy", "atlas_green", "wood_warm")[rnd.integers(5)])
                x += n
            front(m, -14, 14, z - 1, z, s["t"], proud=2)
    else:                                       # a star chart in a gold frame
        front(m, -13, 13, DECK + 4, WALL - 5, s["t"], proud=1)
        front(m, -12, 12, DECK + 5, WALL - 6, "corv_navy2")
        for x, z in ((-9, 8), (-5, 13), (0, 9), (4, 14), (9, 10), (7, 7)):
            front(m, x, x + 1, DECK + z, DECK + z + 1, "ivory")
        d = np.hypot(X - 1, Z - DECK - 10)
        m.fill((Y < -4) & (np.abs(d - 5) < 0.5) & (Z < WALL - 6) & (Z > DECK + 4), s["t"], only_solid=True)
    paint(m, np.abs(B - 0.5) < 3.6, "wood_warm2")
    paint(m, (np.abs(np.mod(A, 16) - 8) + np.abs(B - 0.5) < 3), s["t"])
    return m


# ================================================================ Umbra


def umb_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    Xs, Ys, Z = grid(m)
    a = np.abs(Xs)
    # the post falls away from the way in two facets
    fall = (a - o) * 0.35
    m.fill((a > o) & (Z > TOP - fall), 0)
    slope = (a > o + 2) & (Ys < -7 + np.abs(Z - DECK - 13) * 0.25) & (Z > DECK + 1)
    m.fill(slope, 0)
    X, Y = K.xy(m)
    A = np.abs(X)
    paint(m, (A > o + 1) & (Y > 0), s["a"])
    paint(m, (A > o + 1) & (Y <= 0), s["a2"])
    paint(m, (A > o + 1) & (np.abs(Y - (A - o) * 0.25 + 3) < 0.8), s["t"])
    line = np.abs((Z - DECK) * 0.8 + 4 - (a - o)) < 0.9
    m.fill(line & (Ys < 0) & (a > o) & (Z > DECK), s["light"], only_solid=True)
    if z == "b":
        m.fill((np.abs((Z - DECK) * 0.8 + 18 - (a - o)) < 0.9) & (Ys < 0) & (Z > DECK), s["t"], only_solid=True)
    return m


def umb_shard(s, low):
    """The way cut corner to corner."""
    m = model(50, 8, H + 2)
    X, Y, Z = grid(m)
    d = Z - (X + 24) * H / 48.0
    b = (np.abs(X) < 24) & (np.abs(Y) < 2.4) & (Z < H) & ((d < 0) if low else (d >= 0))
    m.fill(b, s["a2"] if low else s["a"])
    m.fill(b & (np.abs(d) < 1.6), s["t"])
    m.fill(b & (np.abs(Y) > 1.4) & (np.abs(d) > 5) & (np.abs(d) < 6), s["k2"])
    A, B = K.xy(m)
    paint(m, (np.abs(A) < 24) & (np.abs(B) < 1) & (np.mod(np.floor(A), 8) < 5), s["t"])
    return m


def umb_band(s, i):
    """One of four bands of half the big door; their ends make a jagged seam."""
    m = model(56, 8, 8)
    X, Y, Z = grid(m)
    end = -18 + (-6 if i % 2 else 6) + (Z - 3) * (0.9 if i % 2 else -0.9)
    b = (X > end) & (X < 18) & (np.abs(Y) < 2.4) & (Z < 5.5)
    m.fill(b, s["a"] if i % 2 else s["a2"])
    m.fill(b & (X < end + 2), s["t"])
    m.fill(b & (np.abs(Y) > 1.4) & (X > end + 6) & (np.abs(Z - 2.5) < 0.6), s["k2"])
    if i == 3:
        A, B = K.xy(m)
        paint(m, np.abs(B) < 1, s["t"])
    return m


def umb_band_w(s, i):
    """The same for the west half: what the east one leaves of the way."""
    m = model(56, 8, 8)
    X, Y, Z = grid(m)
    end = -18 + (6 if i % 2 else -6) + (Z - 3) * (-0.9 if i % 2 else 0.9)      # (drawn mirrored)
    b = (X > end) & (X < 18) & (np.abs(Y) < 2.4) & (Z < 5.5)
    m.fill(b, s["a2"] if i % 2 else s["a"])
    m.fill(b & (X < end + 2), s["t"])
    if i == 3:
        A, B = K.xy(m)
        paint(m, np.abs(B) < 1, s["t"])
    return m


def umb_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    if v == 0:                                  # long facets with a thread of light
        m.fill((Y < -4 + np.abs(Z - DECK - 10) * 0.22) & (Z > DECK + 2) & (Z < WALL - 4), 0)
        front(m, -16, 16, DECK + 3, DECK + 10, s["a2"])
        front(m, -16, 16, DECK + 10, WALL - 4, s["a"])
        m.fill((np.abs(Z - DECK - 5 - (X + 16) * 0.3) < 0.7) & (Y < 0) & (Z < WALL - 4), s["light"], only_solid=True)
    else:                                       # sound baffles
        for x in range(-15, 15, 5):
            for k in range(DECK + 4, WALL - 5):
                q = abs((k - DECK - 4) % 8 - 4)
                front(m, x + q // 2, x + 4 - q // 2, k, k + 1, s["a2"], proud=2)
        front(m, -16, 16, DECK + 3, DECK + 4, s["t"])
    m.fill((Z >= WALL - 1) & (Y > 2 + np.mod(X + 16, 16) * 0.2), 0)
    paint(m, np.abs(B - 0.5) < 3.6, s["a"])
    paint(m, (np.abs(B - 0.5) < 3.6) & (np.mod(A + B, 16) < 8), s["a2"])
    return m


# ================================================================ Tidewright


def rivets(m, s, x0, x1, z, step=4):
    for x in range(int(x0), int(x1), step):
        pair(m, x, x + 1, z, z + 1, s["t"], proud=1)


def tid_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    Xs, Ys, Z = grid(m)
    a = np.abs(Xs)
    # a watertight collar round the way, riveted plate behind it
    pair(m, o + 1, o + 6, DECK, TOP - 1, s["t"], proud=1)
    rivets(m, s, o + 9, w - 1, DECK + 4)
    rivets(m, s, o + 9, w - 1, TOP - 5)
    paint(m, (A > o + 1) & (A < o + 6), s["t"])
    paint(m, (A > o + 7) & (A < w - 2) & (np.abs(Y) < 5), s["a"])
    dogs = (TOP - 10, DECK + 7)
    for k in dogs:                                # the lugs the clips turn on
        pair(m, o + 2, o + 5, k, k + 3, s["t2"], proud=1)
    c = o + 15 if z == "s" else o + 26
    d = np.hypot(a - c, Z - DECK - 12)                  # a pressure gauge
    r = 5 if z == "s" else 7
    m.fill((Ys < -6) & (d < r), s["t"], only_solid=True)
    m.fill((Ys < -6) & (d < r - 1.4), "ivory", only_solid=True)
    m.fill((Ys < -6) & (d < r - 1.4) & (np.abs((a - c) * 0.8 + (Z - DECK - 12) * 0.6) < 0.7) & (Z > DECK + 11), "red", only_solid=True)
    if z == "b":
        pipe2 = (np.abs(A - w + 6) < 2.4)
        raise_top(m, pipe2 & (np.abs(Y) < 6), 2, s["t"])
        pair(m, w - 8, w - 4, DECK, TOP, s["t"], proud=2)
    return m


def tid_leaf(s, w, big):
    """A riveted leaf with a round window; hinged or sliding."""
    m = model(w + 2, 9, H + 2)
    h = w / 2
    t = 3 if big else 2
    X, Y, Z = grid(m)
    b = (np.abs(X) < h) & (np.abs(Y) < t) & (Z < H)
    m.fill(b, s["a"])
    rim = b & ((np.abs(X) > h - 1.5) | (Z < 1.5) | (Z > H - 1.5))
    m.fill(rim, s["t"])
    f = np.abs(Y) < t + 0.6
    d = np.hypot(X + (0 if not big else -7), Z - 13)
    m.fill(f & (d < 6), s["t"])
    m.fill(f & (d < 4.4), "window")
    for x in np.arange(-h + 3, h - 1, 4):
        for k in (3, H - 4):
            m.fill((np.abs(X - x) < 0.6) & (np.abs(Z - k - 0.5) < 0.6) & (np.abs(Y) < t + 0.8), s["t"])
    return m


def handwheel(s, r):
    n = 2 * r + 4
    m = model(n, 5, n)
    X, Y, Z = grid(m)
    z = Z - n / 2
    d = np.hypot(X, z)
    a = np.arctan2(z, X)
    m.fill((np.abs(d - r + 0.8) < 1.1) & (np.abs(Y) < 1.2), "red")
    m.fill((d < r) & (np.abs(np.sin(a * 1.5)) * d < 1) & (np.abs(Y) < 1), "steel")
    m.fill((d < 1.8) & (np.abs(Y) < 2), "steel2")
    return m


def dog(s):
    """A clip that holds the door shut."""
    m = model(12, 4, 6)
    m.box(-5, -1, 1, 5, 1, 4, "steel")
    m.box(-2, -2, 0, 2, 2, 5, s["t2"])
    return m


def tid_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    if v == 0:                                  # two portholes with water light in them
        for x in (-8, 8):
            d = np.hypot(X - x, Z - DECK - 11)
            m.fill((Y < -3) & (d < 6.4), s["t"], only_solid=True)
            m.fill((Y < -3) & (d < 5), "glass", only_solid=True)
            m.fill((Y < -3) & (d < 5) & (Z < DECK + 10 + np.sin(X * 0.8) * 1.2), "teal", only_solid=True)
        front(m, -1, 1, DECK + 3, WALL - 4, s["t"], proud=1)
    else:                                       # copper pipes and a valve
        for x, r in ((-12, 2), (-6, 1.5), (9, 2)):
            m.fill((np.hypot(X - x, Y + 5) < r) & (Z > DECK + 2) & (Z < WALL - 3), "copper")
            m.fill((np.hypot(X - x, Y + 5) < r + 0.8) & (np.abs(Z - DECK - 8) < 1), "steel")
        d = np.hypot(X - 1.5, Z - DECK - 12)
        m.fill((np.abs(d - 4) < 1) & (Y > -8) & (Y < -6), "red")
        m.fill((d < 1.4) & (Y > -8) & (Y < -4), "steel")
        m.fill((d < 4) & ((np.abs(X - 1.5) < 0.7) | (np.abs(Z - DECK - 12) < 0.7)) & (Y > -8) & (Y < -6), "red")
    paint(m, np.abs(B - 0.5) < 3.6, s["a"])
    pipe(m, 0.5, WALL + 1.2, 1.8, "copper")
    for x in (-9, 7):
        m.box(x, -2, WALL, x + 2, 3, WALL + 3, "steel2")
    return m


# ================================================================ the Oruun


def oru_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    Xs, Ys, Z = grid(m)
    a = np.abs(Xs)
    h = TOP - 2 + np.cos((a - o) / (w - o) * np.pi) * 2
    m.fill((a > o) & (Z > h), 0)
    # rings of a song, spreading from the way
    d = np.hypot(a - o, Z - DECK - 11)
    m.fill((Ys < -5) & (a > o + 1) & (np.mod(d, 6) < 1.3) & (d > 5) & (Z > DECK + 2), s["t"], only_solid=True)
    m.fill((Ys < -5) & (a > o + 1) & (d < 4), s["light"], only_solid=True)
    d2 = np.hypot(A - o, Y)
    paint(m, A > o + 1, s["a"])
    paint(m, (A > o + 1) & (np.mod(d2, 6) < 1.2), s["t"])
    paint(m, (A > o + 1) & (d2 < 4), s["light"])
    return m


def oru_pipe(s, w, h, i):
    """One pipe of the row that shuts the way; gold lip, a mouth that glows."""
    m = model(w + 2, 8, h + 3)
    X, Y, Z = grid(m)
    r = w / 2 - 0.2
    b = ((X / r) ** 2 + (Y / 3.2) ** 2 < 1) & (Z < h)
    m.fill(b, s["a"] if i % 2 else s["a2"])
    m.fill(b & (Z > h - 2), s["t"])
    m.fill(b & (np.abs(Z - 5) < 1), s["t"])
    m.fill(b & (np.abs(X) < r - 1.4) & (Z > 7) & (Z < 11) & (np.abs(Y) > 1), s["light"])
    A, B = K.xy(m)
    paint(m, np.hypot(A / r, B / 3.2) < 0.6, "dark")
    return m


def oru_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    if v == 0:                                  # a wave in gold across woven panels
        for q in (0, 5):
            m.fill((Y < -3) & (np.abs(Z - DECK - 8 - q - np.sin(X / 16 * np.pi) * 3) < 0.9), s["t"], only_solid=True)
    else:                                       # small lamps in niches
        for x in (-9, 1, 11):
            d = np.hypot(X - x + 1, (Z - DECK - 11) * 0.7)
            m.fill((Y < -3) & (d < 4.4), s["t"], only_solid=True)
            m.fill((Y < -3) & (d < 3.2), "dark", only_solid=True)
            m.fill((Y < -3) & (np.hypot(X - x + 1, Z - DECK - 9) < 1.9), s["light"], only_solid=True)
    paint(m, np.abs(B - 0.5) < 3.6, s["f3"])
    paint(m, np.abs(B - 0.5 - np.sin(A / 8 * np.pi) * 2) < 0.8, s["t"])
    return m


# ================================================================ the Thessil


def ths_frame(s, z):
    m = frame(s, z)
    o, w = OUT[z], HALF[z]
    X, Y = K.xy(m)
    A = np.abs(X)
    Xs, Ys, Z = grid(m)
    a = np.abs(Xs)
    # a trunk either side: bark in ropes, moss on its shoulder, blossom
    m.fill((a > o + 1) & (Z >= DECK), s["k"], only_solid=True)
    rope = np.mod(np.floor((a - o) * 0.7 + Z * 0.35 + np.sin(Z * 0.3) * 2), 5) < 1
    m.fill(rope & (a > o + 1) & (Z >= DECK), s["k2"], only_solid=True)
    m.fill((a > o + 1) & (Z > TOP - 5 + np.sin(a * 0.7) * 2), "th_deep2", only_solid=True)
    rnd = np.random.default_rng(11)
    for _ in range(14 if z == "s" else 34):
        x, y, r = rnd.uniform(o + 3, w - 3), rnd.uniform(-6, 6), rnd.uniform(1.6, 3)
        m.fill((a - x) ** 2 + (Ys - y) ** 2 + (Z - TOP) ** 2 < r * r, ("th_lime2", "th_deep", "th_sage")[rnd.integers(3)])
    for _ in range(4 if z == "s" else 9):
        x, y = rnd.uniform(o + 4, w - 4), rnd.uniform(-6, 3)
        m.fill((a - x) ** 2 + (Ys - y) ** 2 + (Z - TOP - 1) ** 2 < 3, "th_bloom")
    return m


def leaf_shape(X, Z, w, h):
    """A leaf standing on its stalk, as wide as w, as tall as h."""
    u = np.clip(Z / h, 0, 1)
    return (np.abs(X) < w / 2 * np.sqrt(np.clip(np.sin(np.pi * (0.16 + 0.8 * u)), 0, 1))) & (Z < h)


def ths_swing(s):
    m = model(28, 7, H + 4)
    X, Y, Z = grid(m)
    b = leaf_shape(X, Z, 27, H + 2) & (np.abs(Y - np.abs(X) * 0.1) < 1.6)
    m.fill(b, "th_deep")
    m.fill(b & (np.mod(np.floor(Z - np.abs(X) * 0.8), 5) == 0), "th_lime2")
    m.fill(b & (np.abs(X) < 0.9), "th_copper")
    return m


def ths_petal(s, i):
    m = model(24, 7, H + 6)
    X, Y, Z = grid(m)
    b = leaf_shape(X, Z, 19, H + 2 - i * 2) & (np.abs(Y - np.abs(X) * 0.12) < 1.5)
    m.fill(b, ("th_deep", "th_sage", "th_deep2")[i])
    m.fill(b & (np.mod(np.floor(Z - np.abs(X) * 0.8), 5) == 0), "th_lime2")
    m.fill(b & (np.abs(X) < 0.9), "th_bloom" if i == 0 else "th_copper")
    return m


def ths_wall(s, v):
    m = panel(s)
    X, Y, Z = grid(m)
    A, B = K.xy(m)
    m.fill((Y < -3) & (Z >= DECK + 2) & (Z < WALL - 4), "wood_warm", only_solid=True)
    m.fill((Y < -3) & (Z >= DECK + 2) & (Z < WALL - 4) & (np.mod(np.floor(X + np.sin(Z * 0.4) * 2), 7) == 0), "wood_warm2", only_solid=True)
    rnd = np.random.default_rng(20 + v)
    if v == 0:                                  # a creeper over the wood
        for _ in range(3):
            x0, w, ph = rnd.uniform(-14, 10), rnd.uniform(3, 6), rnd.uniform(0, 6)
            m.fill((Y > -6) & (Y < -3) & (np.abs(X - x0 - np.sin(Z * 0.35 + ph) * w) < 0.8) & (Z > DECK), s["k"])
        for _ in range(22):
            x, z, r = rnd.uniform(-15, 15), rnd.uniform(DECK + 3, WALL - 3), rnd.uniform(1, 2)
            m.fill((X - x) ** 2 + ((Y + 5) * 1.4) ** 2 + (Z - z) ** 2 < r * r, ("th_deep", "th_lime2", "th_sage")[rnd.integers(3)])
    else:                                       # seed lamps on a copper stem
        for x in (-9, 0, 9):
            front(m, x, x + 1, DECK + 5, DECK + 13, "th_copper", proud=1)
            m.fill((X - x - 0.5) ** 2 + (Y + 6) ** 2 + (Z - DECK - 14.5) ** 2 < 6, "th_bloom")
    cut_top(m, (np.abs(B - 0.5) < 3.4), 1, "th_bark2")
    for _ in range(24):
        x, y, r = rnd.uniform(-14, 14), rnd.uniform(-2.4, 3.2), rnd.uniform(1.2, 2.2)
        m.fill((X - x) ** 2 + (Y - y) ** 2 + (Z - WALL) ** 2 < r * r, ("th_deep", "th_lime2", "th_sage", "th_deep2")[rnd.integers(4)])
    return m


PARTS = {
    "opt": {"s_frame": lambda s: opt_frame(s, "s"), "b_frame": lambda s: opt_frame(s, "b"), "s_cog": lambda s: cog(s, 8, 10), "b_cog": lambda s: cog(s, 11, 13),
            "s_low": lambda s: opt_slab(s, 0), "s_high": lambda s: opt_slab(s, 1), "b_leaf": lambda s: opt_leaf(s, 0), "b_rack": rack},
    "war": {"s_frame": lambda s: war_frame(s, "s"), "b_frame": lambda s: war_frame(s, "b"), "s_a": lambda s: war_leaf(s, 0), "s_b": lambda s: war_leaf(s, 1),
            "s_bolt": lambda s: bolt(s, 5), "b_bolt": lambda s: bolt(s, 7), "b_wedge": war_wedge, "b_side": lambda s: war_shoulder(s, 0)},
    "hlx": {"s_frame": lambda s: hlx_frame(s, "s"), "b_frame": lambda s: hlx_frame(s, "b"), "s_vane": louvre,
            "b_edge": lambda s: shell_leaf(s, 0), "b_shell": lambda s: shell_leaf(s, 1)},
    "hal": {"s_frame": lambda s: hal_frame(s, "s"), "b_frame": lambda s: hal_frame(s, "b"), "s_swing": swing,
            "b_leaf": hal_leaf, "b_bar": lambda s: bar(s, 22), "b_stile": stile},
}
PARTS.update({
    "atl": {"s_frame": lambda s: atl_frame(s, "s"), "b_frame": lambda s: atl_frame(s, "b"), "s_barn": atl_barn, "s_wheel": lambda s: wheel(s, 3),
            "b_slats": atl_slats, "b_drum": atl_drum},
    "crv": {"s_frame": lambda s: crv_frame(s, "s"), "b_frame": lambda s: crv_frame(s, "b"), "s_leaf": lambda s: crv_leaf(s, 24), "s_star": rosette,
            "b_fold": lambda s: crv_leaf(s, 9)},
    "umb": {"s_frame": lambda s: umb_frame(s, "s"), "b_frame": lambda s: umb_frame(s, "b"), "s_low": lambda s: umb_shard(s, True), "s_high": lambda s: umb_shard(s, False),
            **{"b_e%d" % i: (lambda s, i=i: umb_band(s, i)) for i in range(4)}, **{"b_w%d" % i: (lambda s, i=i: umb_band_w(s, i)) for i in range(4)}},
    "tid": {"s_frame": lambda s: tid_frame(s, "s"), "b_frame": lambda s: tid_frame(s, "b"), "s_leaf": lambda s: tid_leaf(s, 24, False), "b_leaf": lambda s: tid_leaf(s, 36, True),
            "s_wheel": lambda s: handwheel(s, 5), "b_wheel": lambda s: handwheel(s, 7), "b_dog": dog},
    "oru": {"s_frame": lambda s: oruun(oru_frame(s, "s")), "b_frame": lambda s: oruun(oru_frame(s, "b")),
            **{"s_p%d" % i: (lambda s, i=i: oruun(oru_pipe(s, 8, (22, 20, 17)[i], i))) for i in range(3)},
            **{"b_p%d" % i: (lambda s, i=i: oruun(oru_pipe(s, 9, (24, 23, 20, 16)[i], i))) for i in range(4)}},
    "ths": {"s_frame": lambda s: thessil(ths_frame(s, "s")), "b_frame": lambda s: thessil(ths_frame(s, "b")), "s_swing": lambda s: thessil(ths_swing(s)),
            **{"b_p%d" % i: (lambda s, i=i: thessil(ths_petal(s, i))) for i in range(3)}},
})
for _b, _f in (("opt", opt_wall), ("war", war_wall), ("hlx", hlx_wall), ("hal", hal_wall), ("atl", atl_wall), ("crv", crv_wall), ("umb", umb_wall), ("tid", tid_wall),
               ("oru", lambda s, v: oruun(oru_wall(s, v))), ("ths", lambda s, v: thessil(ths_wall(s, v)))):
    PARTS[_b]["wall_0"] = lambda s, f=_f: f(s, 0)
    PARTS[_b]["wall_1"] = lambda s, f=_f: f(s, 1)
MODELS = {"vx_gw_%s_%s" % (b, p): (lambda f=f, s=S[b]: f(s)) for b, ps in PARTS.items() for p, f in ps.items()}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or n.split("_")[2] in want]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
