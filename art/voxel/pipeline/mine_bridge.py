"""The stone bridge to a mine in Haven, and the miners' things on it
(godot/src/planets/mine_bridge.gd). It runs along x and is seen from the south.
Units are the game's own 1.5; the walking side of the deck is TOP above the
foot of its model.

    python3 mine_bridge.py [name ...]     then import in Godot

  deck_0 .. 3   64 long and as wide as the roadway: slabs, joints and moss
  edge          the iron beam under a side, 64 long
  rail_0 .. 1   two posts and the rails between them, 64 long
  pier          a pier and the feet of its two arches, only its south face
  arch_l, arch_r   the arches on either side of it, up to the next pier's
  gate          one pillar of the gate, with a lantern on its east and west side
  beam          what lies across the two
  cart, cart_full, cart_1   an ore cart, along x: empty, loaded, half unloaded
  ore           what falls off one
  block         the wedge under a parked cart's wheel
  kettle        the miners' stove, with a pot on it
  board         the board where they count the days
"""
import math

import numpy as np

import finer
from finer import noise3

LONG, WIDE = 64, 144
TOP = 4.0
SLABS = ("mb_slab1", "mb_slab2", "mb_slab3", "mb_slab4", "mb_slab5")


def new(x, y, z, f=0.5):
    m = finer.Model(x, y, z, f)
    m.book = "span"
    m.soft = False
    return m


def noise2(shape, scale, seed):
    return noise3((shape[0], shape[1], 2), scale, seed)[:, :, 0]


def deck(k):
    """Courses of long slabs along the bridge, each set down a little higher or
    lower than the next. A slab that runs on into the next length looks the
    same in every one, so they can lie in any order."""
    m = new(LONG, WIDE, 7)
    X, Y, Z = m._grid()
    x, y = X[:, 0, 0], Y[0, :, 0]
    m.fill(np.broadcast_to(Z < 1.5, m.g.shape), "mb_joint")
    n = noise2(m.g.shape, 9, 20 + k)
    fine = noise2(m.g.shape, 3, 40 + k)
    edge = np.clip((32 - np.abs(x)) / 9.0, 0, 1)[:, None]           # nothing reaches over the end of a length
    rng = np.random.default_rng(7)
    rows, v = [], -WIDE / 2.0
    while v < WIDE / 2.0 - 4:
        w = min(rng.choice((14, 16, 18, 20)), WIDE / 2.0 - v)
        rows.append((v, v + w))
        v += w
    for i, (a, b) in enumerate(rows):
        off = (0, 13, 22)[i % 3]
        cuts = [-32 + off] if off else [-32]
        own = np.random.default_rng(100 + i * 17 + k * 1009)
        cuts += [cuts[0] + 32 + own.integers(-5, 6)]
        ends = [-64 + cuts[1]] + cuts + [cuts[0] + 64]
        for j in range(3):
            x0, x1 = ends[j], ends[j + 1]
            across = j == 0 or j == 2 or not off
            tone = np.random.default_rng((900 + i) if j != 1 else (100 + i * 17 + k * 1009 + 5))
            if not off:
                tone = np.random.default_rng(100 + i * 17 + k * 1009 + 5 + j)
            c = SLABS[int(tone.integers(5))]
            h = 3.0 + 0.5 * int(tone.integers(0, 3))
            X2, Y2 = np.meshgrid(x, y, indexing="ij")
            dx, dy = np.minimum(X2 - x0, x1 - X2), np.minimum(Y2 - a, b - Y2)
            if not across:
                pass
            d = np.minimum(dx, dy) - 0.7 * (fine * edge + 0.5 * (1 - edge)) * 1.3
            on = d > 0.3
            if not on.any():
                continue
            m.col(on, 1.5, h, c)
            m.col(on & (d > 0.9), h - 0.5, h + 0.5, c)
            m.col(on & (d < 1.4) & (fine > 0.62) & (edge > 0.2), h - 0.5, h, "mb_worn")
            other = SLABS[(SLABS.index(c) + 1) % 5]
            m.col(on & (d > 0.9) & (n * edge > 0.66), h, h + 0.5, other)            # weather, not paint
            m.col(on & (d > 1.6) & (fine * edge > 0.86), h, h + 0.5, 0)             # pits
            if tone.random() < 0.3 and j == 1:                                       # one cracked right across
                q = X2 - (x0 + x1) / 2 - (Y2 - (a + b) / 2) * tone.uniform(-0.8, 0.8) - (fine - 0.5) * 7
                m.col(on & (np.abs(q) < 0.45), h - 0.5, h + 0.6, "mb_joint")
    moss = noise2(m.g.shape, 26, 60 + k) * 0.62 + noise2(m.g.shape, 7, 61 + k) * 0.38
    side = np.abs(y)[None, :] / (WIDE / 2.0)
    want = (moss + 0.10 * side ** 2) * edge + 0.4 * (1 - edge)
    top = m.heights() * 0.5
    on = want > 0.63
    m.col(on, np.maximum(top - 0.5, 0), top, "mb_moss")
    m.col(want > 0.665, top, top + 0.5, "mb_moss")
    m.col((want > 0.69) & (fine > 0.45), top + 0.5, top + 1.0, "mb_moss2")
    return m


def edge():
    m = new(LONG, 12, 30)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 5)
    m.box(-32, -4, 2, 32, 4, 25, "mb_iron")
    m.box(-32, -5, 22, 32, 5, 26, "mb_iron2")                       # the flanges
    m.box(-32, -5, 0, 32, 5, 3, "mb_iron2")
    m.box(-32, -5, 26, 32, 5, 26.5, "mb_iron4")
    for x in range(-28, 32, 8):                                     # stiffeners, and the rivets down them
        m.box(x - 0.75, -5, 3, x + 0.75, -4, 22, "mb_iron3")
        for z in range(5, 22, 3):
            for s in (-1, 1):
                m.dot(x + s * 2.2, -4.2, z, "mb_iron4", 0.6)
    for x in range(-30, 32, 4):
        m.dot(x, -5.2, 24, "mb_iron4", 0.6)
        m.dot(x, -5.2, 1.5, "mb_iron4", 0.6)
    skin = m.g > 0
    for z in (3, 25.5):                                              # rust, where water sits and where it runs down from a rivet
        m.fill(skin & (Y < -3.4) & (np.abs(Z - z) < 1.2) & (n > 0.60), "mb_rust")
    rng = np.random.default_rng(12)
    for i in range(7):
        x, l = -28 + 8 * int(rng.integers(0, 8)) + 2.2 * int(rng.choice((-1, 1))), rng.uniform(4, 13)
        m.fill(skin & (Y < -3.4) & (np.abs(X - x) < 0.6) & (Z < 21) & (Z > 21 - l), "mb_rust")
    return m


def rail(k):
    m = new(LONG, 12, 28)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 70 + k)
    for z in (7.5, 14):
        m.box(-32, -1, z, 32, 1, z + 2, "mb_iron3")
        m.box(-32, -1, z + 1.5, 32, 1, z + 2, "mb_iron")
    for x in (-16, 16):
        m.box(x - 4.5, -4.5, 0, x + 4.5, 4.5, 2, "mb_iron3")
        m.block(x - 3.5, -3.5, 0, x + 3.5, 3.5, 20, "mb_iron2", 0.6)
        m.box(x - 2, -4, 4, x + 2, -3, 17, "mb_iron")
        for z in (8.5, 15):
            m.box(x - 4.25, -2, z - 1.5, x + 4.25, 2, z + 1.5, "mb_iron3")
        m.block(x - 4.75, -4.75, 19.5, x + 4.75, 4.75, 21, "mb_cap2", 0.6)
        m.block(x - 4.25, -4.25, 21, x + 4.25, 4.25, 22.5, "mb_cap", 0.8)
        m.block(x - 3, -3, 22.5, x + 3, 3, 23.5, "mb_cap", 0.8)
    s = m.g > 0
    m.fill(s & (n > 0.76) & (Z < 19), "mb_rust")
    m.fill(s & (n > 0.72) & (Z > 19), "mb_cap2")
    if k:                                                            # moss up the foot of one, a dent in a rail
        m.fill(s & (np.abs(X - 16) < 5) & (Z < 2 + n * 5), "mb_moss")
        m.box(-3, -1, 14, 1.5, 1, 16, 0)
        m.bar((-3, 0, 15), (-1, -0.6, 13.6), 0.9, "mb_iron3")
        m.bar((1.5, 0, 15), (-1, -0.6, 13.6), 0.9, "mb_iron3")
    return m


PERIOD = 192.0
DROP = 86.0          # how far down a pier goes in its model
NECK = 21.0          # half a pier


def under(x):
    """How far the stone goes down below the beam at x from a pier's middle."""
    a = np.abs(x)
    u = np.clip((a - NECK) / (PERIOD / 2 - NECK), 0, 1)
    return np.where(a < NECK, 999.0, 13 + 58 * (1 - np.sqrt(np.clip(1 - (1 - u) ** 2, 0, 1))))


def stones(m, x0):
    """The south face: courses of cut stone, and a ring of longer ones round the arch."""
    X, Y, Z = m._grid()
    x = X[:, 0, 0] + x0
    d = under(x)[:, None, None]
    down = DROP - Z                                                  # below the beam
    n = noise3(m.g.shape, 7, 200 + int(x0))
    f = noise3(m.g.shape, 2.4, 210 + int(x0))
    flare = np.where(np.abs(x) < NECK, 0, 0)[:, None, None]
    face = -1.0 - flare
    m.fill((down < d) & (Y > face), "mb_joint")
    course = np.floor(down / 7.0)
    inrow = down - course * 7.0
    shift = (course % 2) * 9.0 + (course % 3) * 2.0
    u = np.mod(x[:, None, None] + shift + 900, 18.0)
    cell = np.floor((x[:, None, None] + shift + 900) / 18.0) * 7 + course * 13
    lay = (inrow > 0.7) & (u > 0.7) & (down < d - 0.6)
    pick = np.mod(np.floor(np.abs(np.sin(cell * 12.9898) * 43758.5453)), 7)
    proud = 0.5 * np.mod(pick, 3)
    on = np.broadcast_to(lay & (Y > face - 1.0 - proud), m.g.shape)
    for i, c in enumerate(("mb_gate", "mb_gate4", "mb_gate", "mb_slab2", "mb_gate4", "mb_slab4", "mb_gate2")):
        m.fill(on & np.broadcast_to(pick == i, m.g.shape), c)
    ring = np.broadcast_to((np.abs(x)[:, None, None] > NECK) & (down < d) & (down > d - 7), m.g.shape)
    m.fill(ring & (Y > face - 2.6), "mb_gate2")
    m.fill(ring & (Y > face - 2.6) & (np.mod(x[:, None, None] + 900, 8.0) < 0.7), "mb_joint")
    m.fill((m.g > 0) & (f > 0.86) & (Y < 1), 0)
    m.fill((m.g > 0) & (n > 0.66) & (down > 24), "mb_moss")
    m.fill((m.g > 0) & (n > 0.76) & (down > 34), "mb_moss2")
    return m


def pier(part):
    x0 = {"pier": 0.0, "arch_l": -64.0, "arch_r": 64.0}[part]
    m = new(LONG, 12, DROP)
    stones(m, x0)
    if part == "pier":
        X, Y, Z = m._grid()
        c = np.abs(X) < NECK + 2.5
        m.fill(c & (np.abs(Z - (DROP - 15)) < 1.6) & (Y > -4.5), "mb_gate2")         # a string course where it starts
        m.fill(c & (np.abs(Z - (DROP - 17.5)) < 1.0) & (Y > -3.6), "mb_gate3")
    return m


def lantern(m, x, y, z, out):
    """Hung from a bracket on the side `out` (-1 west, 1 east)."""
    m.bar((x, y, z + 13), (x + 6 * out, y, z + 13), 0.7, "mb_iron3")
    m.bar((x, y, z + 8), (x + 4 * out, y, z + 13), 0.6, "mb_iron3")
    c = x + 6 * out
    m.bar((c, y, z + 13), (c, y, z + 10), 0.5, "mb_iron3")
    m.block(c - 2.75, y - 2.75, z + 8.5, c + 2.75, y + 2.75, z + 10, "mb_iron3", 0.8)
    m.block(c - 1.75, y - 1.75, z + 10, c + 1.75, y + 1.75, z + 10.8, "mb_iron", 0.5)
    m.box(c - 2, y - 2, z + 1, c + 2, y + 2, z + 8.5, "mb_lamp")
    m.box(c - 1, y - 2, z + 2.5, c + 1, y + 2, z + 6.5, "mb_lamp2")
    for a in (-2.25, 2.25):
        for b in (-2.25, 2.25):
            m.bar((c + a, y + b, z), (c + a, y + b, z + 9), 0.4, "mb_iron3")
    m.block(c - 2.75, y - 2.75, z, c + 2.75, y + 2.75, z + 1, "mb_iron3", 0.8)


def gate():
    m = new(52, 40, 90)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 8, 300)
    f = noise3(m.g.shape, 2.4, 301)
    m.block(-16, -18, 0, 16, 18, 5, "mb_gate3", 1.0)
    m.block(-15, -17, 5, 15, 17, 7, "mb_gate4", 1.0)
    z, i = 7.0, 0
    rng = np.random.default_rng(3)
    while z < 78:                                                    # courses, a dark band under each
        m.block(-13, -15, z, 13, 15, z + 1.5, "mb_gate3", 1.0)
        m.block(-14, -16, z + 1.5, 14, 16, z + 11, ("mb_gate", "mb_gate2", "mb_slab2")[int(rng.integers(3))], 1.0)
        for s in ((-1, 1) if i % 2 else (0,)):                       # upright joints
            x = s * 6.5
            m.box(x - 0.4, -16.5, z + 1.5, x + 0.4, -15.4, z + 11, "mb_joint")
            m.box(-14.5, x - 0.4, z + 1.5, -13.4, x + 0.4, z + 11, "mb_joint")
            m.box(13.4, x - 0.4, z + 1.5, 14.5, x + 0.4, z + 11, "mb_joint")
        z += 11
        i += 1
    m.block(-15.5, -17.5, z, 15.5, 17.5, z + 2, "mb_gate3", 1.0)
    m.block(-17, -19, z + 2, 17, 19, z + 6, "mb_gate2", 1.0)
    s = m.g > 0
    m.fill(s & (f > 0.84) & (np.maximum(np.abs(X) / 14.0, np.abs(Y) / 16.0) > 0.93) & (Z > 6), 0)
    m.fill((m.g > 0) & (n > 0.70) & (Z < 34), "mb_moss")
    m.fill((m.g > 0) & (n > 0.80) & (Z < 24), "mb_moss2")
    lantern(m, -14, -4, 32, -1)
    lantern(m, 14, -4, 32, 1)
    m.box(-6, -16.8, 34, 6, -15.6, 46, "mb_iron3")                   # an iron plate with the mine's mark: two picks
    for a, b in (((-3.6, 36.4), (3.6, 43.6)), ((3.6, 36.4), (-3.6, 43.6))):
        m.bar((a[0], -17, a[1]), (b[0], -17, b[1]), 0.6, "mb_cap")
        s = 1 if b[0] > 0 else -1
        m.bar((b[0] - 2.6 * s, -17, b[1] + 0.9), (b[0] + 1.2 * s, -17, b[1] - 2.6), 0.7, "mb_iron4")
    return m


def beam():
    m = new(26, WIDE + 36, 18)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 9, 320)
    half = WIDE / 2.0 + 14
    m.box(-9, -half, 0, 9, half, 10, "mb_gate4")
    m.box(-9, -half, 4.5, 9, half, 5.2, "mb_gate3")
    m.box(-10.5, -half - 1.5, 10, 10.5, half + 1.5, 12.5, "mb_cap2")
    m.box(-9.5, -half - 0.5, 12.5, 9.5, half + 0.5, 14.5, "mb_cap")
    for y in np.arange(-half + 8, half, 20):                         # iron straps
        m.box(-11, y - 2, 0, 11, y + 2, 13, "mb_iron3", only_solid=True)
        m.box(-10.2, y - 1.6, 14, 10.2, y + 1.6, 15.2, "mb_iron")
        for x in (-8, 0, 8):
            m.dot(x, y, 15.4, "mb_iron4", 0.7)
    s = m.g > 0
    m.fill(s & (Z > 12.4) & (n > 0.68), "mb_cap2")
    m.fill(s & (Z > 14) & (n > 0.80), "mb_moss")
    return m


def wheel(m, x, y, r=5.0):
    X, Y, Z = m._grid()
    q = np.hypot(X - x, Z - r)
    a = np.arctan2(Z - r, X - x)
    side = np.abs(Y - y) < 1.1
    m.fill(side & (q < r) & (q > r - 1.4), "mb_iron3")
    m.fill(side & (q < r - 1.2) & (q > r - 2.0), "mb_iron")
    m.fill((np.abs(Y - y) < 0.7) & (q < r - 1.6) & (np.abs(np.sin(a * 3)) < 0.32), "mb_wood3")
    m.fill((np.abs(Y - y) < 1.7) & (q < 1.5), "mb_iron4")


def cart(load):
    """Along x, its shafts to the east. load 0 .. 2."""
    m = new(56, 28, 28)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 400 + load)
    for x in (-9, 9):
        m.bar((x, -11, 5), (x, 11, 5), 0.9, "mb_iron3")
    for s in (-1, 1):
        m.box(-17, s * 6 - 1, 6, 17, s * 6 + 1, 8, "mb_wood3")
        m.bar((16, s * 6, 7), (26, s * 5, 9.5), 0.9, "mb_wood")          # the shafts you pull it by
    m.bar((26, -5.5, 9.5), (26, 5.5, 9.5), 0.8, "mb_iron3")
    m.box(-17, -9.5, 8, 17, 9.5, 9.5, "mb_wood3")
    m.box(-17, -9.5, 9.5, 17, 9.5, 18, "mb_wood")
    m.box(-15.5, -8, 9.5, 15.5, 8, 19, 0)
    for z in (12.2, 15.2):                                           # the gaps between its boards
        m.box(-17.5, -10, z, 17.5, 10, z + 0.5, "mb_wood3", only_solid=True)
    m.box(-17.5, -10, 17.5, 17.5, 10, 19, "mb_wood2")
    m.box(-15.5, -8, 17, 15.5, 8, 20, 0)
    for x in (-17.2, -6, 6, 17.2):
        for s in (-1, 1):
            m.box(x - 1, s * 9.9 - 0.6, 7, x + 1, s * 9.9 + 0.6, 19.5, "mb_iron3")
            m.dot(x, s * 10.6, 17.8, "mb_iron4", 0.6)
            m.dot(x, s * 10.6, 10.5, "mb_iron4", 0.6)
    s = m.g > 0
    m.fill(s & np.isin(m.g, [finer.M["mb_wood"]]) & (n > 0.68), "mb_wood2")
    m.box(-15.5, -8, 9.5, 15.5, 8, 11, "mb_ore3", only_empty=True) if load else None
    if load:
        rng = np.random.default_rng(410)
        hi = {1: 13.0, 2: 19.0}[load]
        lumps(m, rng, 70, 14.0, 6.6, lambda x, y: 10.5 + (hi - 10.5) * (1 if load == 2 else np.clip(0.5 - x / 20.0, 0, 1)) + (4.0 if load == 2 else 1.5) * max(0, 1 - (x / 14.0) ** 2) * max(0, 1 - (y / 8.0) ** 2))
    for x in (-9, 9):
        for y in (-11.3, 11.3):
            wheel(m, x, y)
    return m


def lumps(m, rng, count, rx, ry, top):
    """Broken ore: flat-sided pieces heaped up."""
    X, Y, Z = m._grid()
    for i in range(count):
        x, y = rng.uniform(-rx, rx), rng.uniform(-ry, ry)
        r = rng.uniform(1.5, 3.2)
        z = top(x, y) - r * rng.uniform(0.1, 0.8)
        ax = rng.normal(size=(5, 3))
        ax /= np.linalg.norm(ax, axis=1)[:, None]
        cut = tuple(slice(max(0, int((c - r - 1 + h) * 2)), max(0, int((c + r + 1 + h) * 2))) for c, h in ((x, m.sx / 4.0), (y, m.sy / 4.0), (z, 0)))
        q = np.zeros(m.g[cut].shape)
        for a in ax:
            q = np.maximum(q, np.abs((np.broadcast_to(X, m.g.shape)[cut] - x) * a[0] + (np.broadcast_to(Y, m.g.shape)[cut] - y) * a[1] + (np.broadcast_to(Z, m.g.shape)[cut] - z) * a[2]))
        on = (q < r * 0.78) & (np.broadcast_to(Z, m.g.shape)[cut] > 0)
        m.g[cut][on] = finer.M[("mb_ore", "mb_ore2", "mb_ore3", "mb_ore", "mb_ore")[int(rng.integers(5))]]


def ore():
    m = new(26, 20, 8)
    lumps(m, np.random.default_rng(420), 16, 9, 6, lambda x, y: 2.2)
    return m


def block():
    m = new(8, 8, 6)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 2.5) & (np.abs(X) < 3) & (Z < 2.5 + X * 0.7), "mb_wood2")
    m.fill((m.g > 0) & (np.abs(Y) > 2), "mb_wood")
    return m


def kettle():
    """An oil drum cut down for a stove."""
    m = new(24, 24, 34)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    n = noise3(m.g.shape, 5, 430)
    m.fill((r < 7.5) & (Z < 14), "mb_iron3")
    for z in (1, 7, 13):
        m.fill((r < 8.1) & (np.abs(Z - z) < 0.6), "mb_iron")
    m.fill((r > 6) & (r < 8.2) & (Y < 0) & (np.abs(X) < 3) & (Z > 2.5) & (Z < 6), "mb_lamp")
    m.fill((r > 7) & (r < 8.2) & (Y < 0) & (np.abs(np.abs(X) - 1.2) < 0.4) & (Z > 2.5) & (Z < 6), "mb_iron3")
    m.fill((m.g == finer.M["mb_iron3"]) & (n > 0.62), "mb_rust")
    m.fill((r < 5) & (Z > 14) & (Z < 21), "mb_iron4")
    m.fill((r < 4.2) & (Z > 19) & (Z < 22), 0)
    m.fill((r < 4.2) & (Z > 18.4) & (Z < 19.6), "mb_wood2")
    m.fill((r < 5.6) & (r > 4.2) & (np.abs(Z - 21) < 0.6), "mb_iron2")
    for s in (-1, 1):
        m.bar((s * 5, 0, 20), (s * 3, 0, 26), 0.5, "mb_iron3")
    m.bar((-3, 0, 26), (3, 0, 26), 0.6, "mb_wood")
    return m


def board():
    """Planks on two posts: strokes in fives, a line through each five."""
    m = new(36, 10, 34)
    for x in (-13, 13):
        m.block(x - 1.5, -1.5, 0, x + 1.5, 1.5, 30, "mb_wood3", 0.5)
    for i, z in enumerate((13, 18.2, 23.4)):
        m.box(-16, -2.6, z, 16, -1.0, z + 4.8, "mb_wood" if i % 2 else "mb_wood2")
    for r, z in enumerate((24.4, 19.2, 14)):
        for g in range(4 if r < 2 else 2):
            x = -14 + g * 7.0
            for i in range(4):
                m.box(x + i * 1.25, -3.2, z, x + i * 1.25 + 0.6, -2.4, z + 3, "white2")
            m.bar((x - 0.6, -3, z + 0.5), (x + 4.6, -3, z + 2.6), 0.35, "white2")
    return m


def export(name, m):
    cells = (m.sx + 2) * (int(m.heights().max()) + 3)
    if cells > finer.MAX_SHEET:
        return finer.export_cut(m, name, cuts=4)
    man = m.export(name, blend=False, preview=False)
    size = man["w"] * man["h"] * (man["depth"] + 1) * 4 / 1e6
    print(name, m.g.shape, "%.1f MB" % size, flush=True)


PARTS = {"deck_%d" % k: (lambda k=k: deck(k)) for k in range(4)}
PARTS.update({"rail_%d" % k: (lambda k=k: rail(k)) for k in range(2)})
PARTS.update({k: (lambda k=k: pier(k)) for k in ("pier", "arch_l", "arch_r")})
PARTS.update({"edge": edge, "gate": gate, "beam": beam, "cart": lambda: cart(0), "cart_1": lambda: cart(1), "cart_full": lambda: cart(2),
              "ore": ore, "block": block, "kettle": kettle, "board": board})

if __name__ == "__main__":
    import sys
    for n in sys.argv[1:] or PARTS:
        export("vx_mb_" + n, PARTS[n]())
