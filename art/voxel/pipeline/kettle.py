"""The Kettle in Haven: the miners' things beside the canyon, and the lookout
over it (godot/src/planets/kettle.gd). Units are the game's own 1.5. The canyon
itself is canyon.py's.

    python3 kettle.py [name ...]     then import in Godot

  vx_mb_  cart, cart_full, cart_1   an ore cart, along x: empty, loaded, half unloaded
          ore           what falls off one
          block         the wedge under a parked cart's wheel
          kettle        the miners' stove, with a pot on it
          board         the board where they count the days
  vx_kt_  floor_0 .. 3  the quarters of the lookout's round floor, clockwise from the south east
          walk          the walkway to it
"""
import math

import numpy as np

import finer
from finer import noise3


def new(x, y, z, f=0.5):
    m = finer.Model(x, y, z, f)
    m.book = "span"
    m.soft = False
    return m


def noise2(shape, scale, seed):
    return noise3((shape[0], shape[1], 2), scale, seed)[:, :, 0]





PERIOD = 192.0
DROP = 86.0          # how far down a pier goes in its model
NECK = 21.0          # half a pier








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


def slabs(m, on, X, Y, Z, seed):
    """Plain slabs laid in courses (the lookout's look is still to be agreed)."""
    n = noise3(m.g.shape, 9, seed)
    row = np.floor(Y / 9.0)
    k = np.floor((X + (row % 2) * 8) / 16.0) * 7 + row * 3
    m.fill(on, "mb_slab2")
    for i, c in enumerate(("mb_slab1", "mb_slab3", "mb_slab4")):
        m.fill(on & (k % 5 == i), c)
    m.fill(on & (Z > 6.9) & ((Y % 9.0 < 0.7) | ((X + (row % 2) * 8) % 16.0 < 0.7)), "mb_joint")
    m.fill(on & (Z > 6.9) & (n > 0.70), "mb_slab5")


def floor(sx, sy):
    m = new(160, 160, 10, 1.0)
    X, Y, Z = m._grid()
    x, y = X + 80 * sx, Y + 80 * sy
    r = np.sqrt(x * x + y * y)
    slabs(m, (r < 159.5) & (Z < 8), x + 200, y + 198, Z, 3)
    m.fill((r > 151) & (r < 159.5) & (Z < 9), "mb_slab4")
    return m


def walk():
    m = new(80, 50, 10)
    X, Y, Z = m._grid()
    on = np.broadcast_to(np.abs(Y) < 24.5, m.g.shape)
    slabs(m, on & (Z < 8), X, Y, Z, 5)
    m.fill(on & (np.abs(Y) > 21) & (Z < 9), "mb_slab4")
    return m


PARTS = {"mb_cart": lambda: cart(0), "mb_cart_1": lambda: cart(1), "mb_cart_full": lambda: cart(2), "mb_ore": ore, "mb_block": block, "mb_kettle": kettle, "mb_board": board,
         "kt_walk": walk}
PARTS.update({"kt_floor_%d" % k: (lambda k=k: floor(1 if k in (0, 3) else -1, 1 if k < 2 else -1)) for k in range(4)})

if __name__ == "__main__":
    import sys
    for n in sys.argv[1:] or PARTS:
        export("vx_" + n, PARTS[n]())
