"""Under the casino (godot/src/stations/casino_vault.gd): the staff floor of the
Perihelion, for the heist. Run from the repo root, then a Godot import:

    python3 art/voxel/pipeline/casino_vault.py [names or name starts]

The same navy, brass and wine as the hall (casino.py). South is -y.

| model | what |
|---|---|
| vx_cav_door_0..1 | the round door of the strongroom, shut |
| vx_cav_door_open_0..1 | swung out on its hinge |
| vx_cav_boxes, vx_cav_boxes_v2 | a tile of the wall of deposit boxes |
| vx_cav_cash, vx_cav_gold, vx_cav_chips | a steel table with money on it |
| vx_cav_table | one that has been emptied |
| vx_cav_chutes_0..2 | the chutes from the tables upstairs and the trough they fill |
| vx_cav_desk | a counting desk |
| vx_cav_bars, vx_cav_bars_side | a tile of the cage |
| vx_cav_pallet_0..1 | a pallet of notes, and one of bars |
| vx_cav_trolley | a trolley of notes |
| vx_cav_bag | a bag, full |
| vx_cav_staff | the door staff use, up in the hall |
| vx_cav_prep | a bench in the kitchens |
| vx_cav_dock | the cargo door to the ships |
| vx_cav_wall, vx_cav_wall_low, vx_cav_top | the walls, and what is over them |
| vx_cav_tile_0..1, vx_cav_deck_0..1 | floors: the counting floor, the working rooms |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from casino import chips  # noqa: E402
from festivals import grid, new, strips  # noqa: E402
from thessil_things import ball  # noqa: E402

TAU = math.tau
NOTES = ("st_moss3", "atlas_green", "atlas_green2")


def notes(m, x, y, z, nx, ny, nz, seed=1):
    """Bundles of notes in paper bands, stacked unevenly."""
    r = random.Random(seed)
    for i in range(nx):
        for j in range(ny):
            for k in range(nz - r.randrange(2)):
                a, b, c = x + i * 5.5, y + j * 3.5, z + k * 2
                m.box(a, b, c, a + 5, b + 3, c + 1.5, r.choice(NOTES))
                m.box(a + 2, b, c, a + 3, b + 3, c + 1.5, "ivory")


def bars(m, x, y, z, n, rows=3):
    """Gold, a layer shorter each time."""
    for k in range(rows):
        for i in range(n - k):
            a = x + i * 4.5 + k * 2.2
            m.box(a, y, z + k * 2.5, a + 4, y + 8, z + k * 2.5 + 2, "gold" if (i + k) % 2 else "corv_gold")


def table(load):
    m = new(50, 24, 40)
    for sx in (-22, 20.5):
        for sy in (-10, 8.5):
            m.box(sx, sy, 0, sx + 1.5, sy + 1.5, 10, "gunmetal")
    m.box(-23, -11, 9, 23, 11, 10, "gold2")
    m.box(-22.5, -10.5, 9.5, 22.5, 10.5, 11, "umbra_black")
    if load == "cash":
        notes(m, -20, -8, 11, 7, 4, 5, 3)
    elif load == "gold":
        bars(m, -20, -9, 11, 9)
        bars(m, -18, 1, 11, 8)
    elif load == "chips":
        r = random.Random(8)
        for i in range(10):
            for j in range(3):
                chips(m, -18 + i * 4, -6 + j * 5.5, 11, r.randint(4, 12), r.choice(("red", "ivory", "teal", "gold", "corv_navy")))
    else:
        notes(m, -18, -6, 11, 1, 1, 2, 4)
    return m


R = 25.0                          # of the way through the round door


def door(is_open):
    m = new(80, 64, 64)
    x, y, z = grid(m)
    r = np.hypot(x, z - R)
    y0 = 14.0                     # the face of the wall it is set in
    m.fill((np.abs(x) < 38) & (y > y0) & (y < y0 + 14) & (z < 58), "corv_navy2")
    m.fill((np.abs(x) < 38) & (y > y0 - 1) & (y < y0 + 14) & (z >= 56) & (z < 58.5), "gold2")
    for sx in (-34, 31):
        m.box(sx, y0 - 1, 0, sx + 3, y0, 56, "gold2")
    m.fill((r < R + 4) & (y > y0 - 3) & (y <= y0 + 14) & (z >= 0), "gold2")
    m.fill((r < R + 3.2) & (r > R + 1) & (y > y0 - 3.6) & (y <= y0 - 3), "gold")
    m.fill((r < R) & (z >= 1), "empty")
    m.fill((r < R) & (y > y0 - 3) & (y < y0 + 14) & (z < 1), "gunmetal2")
    if not is_open:
        m.fill((r < R) & (y > y0 - 1) & (y < y0 + 5), "steel2")
        m.fill((r < R - 1.5) & (r > R - 4) & (y > y0 - 2) & (y < y0), "steel")
        m.fill((r < 15) & (y > y0 - 2.5) & (y < y0), "gunmetal2")
        m.fill((r < 15) & (r > 13.8) & (y > y0 - 3) & (y < y0), "gold2")
        for i in range(12):
            q = i * TAU / 12
            ball(m, ((R - 2.8) * math.cos(q), y0 - 2.2, R + (R - 2.8) * math.sin(q)), 1.3, "gold")
        r2 = np.hypot(x, z - R)
        m.fill((np.abs(r2 - 9) < 1) & (y > y0 - 6) & (y < y0 - 4), "brass")
        m.bar((0, y0 - 6, R), (0, y0 - 1, R), 1.8, "gold2")
        for i in range(5):
            q = i * TAU / 5 + 0.3
            m.bar((0, y0 - 5, R), (9 * math.cos(q), y0 - 5, R + 9 * math.sin(q)), 0.8, "brass")
        m.box(17, y0 - 2.5, R - 3, 21, y0 - 1, R + 3, "umbra_black")
        m.box(18, y0 - 3, R - 1, 20, y0 - 2, R + 1, "lamp_red")
        return m
    a = math.radians(-66)                                    # swung out to the west
    hx, hy = -R - 1, y0 - 3
    u = (x - hx) * math.cos(a) + (y - hy) * math.sin(a) - R
    v = -(x - hx) * math.sin(a) + (y - hy) * math.cos(a)
    q = np.hypot(u, z - R)
    m.fill((q < R) & (np.abs(v) < 3.5), "steel2")
    m.fill((q < R - 1.5) & (q > R - 4) & (np.abs(v) < 4.5), "steel")
    m.fill((q < R - 4) & (v > 3) & (v < 5), "gunmetal2")
    m.fill((np.abs(q - 13) < 0.8) & (v > 3) & (v < 5.6), "gold2")
    for i in range(10):                                       # its bolts, drawn back
        t = i * TAU / 10
        uu, zz = (R - 0.5) * math.cos(t), R + (R - 0.5) * math.sin(t)
        if zz > 2:
            m.fill((np.hypot(u - uu, z - zz) < 1.7) & (np.abs(v) < 1.7), "gold")
    m.bar((hx, hy, 6), (hx, hy, 2 * R - 6), 2, "brass")
    return m


def boxes(seed):
    m = new(16, 8, 46)
    r = random.Random(seed)
    m.box(-8, -3, 0, 8, 4, 44, "umbra_black")
    for k in range(7):
        for i in range(2):
            x, z = -7.6 + i * 8, 3 + k * 5.7
            m.box(x, -3.5, z, x + 7.2, -3, z + 5, "steel2" if r.random() < 0.75 else "steel")
            m.box(x + 5, -4, z + 2, x + 6, -3.5, z + 3, "gold")
            if r.random() < 0.08:
                m.box(x + 1, -4, z + 2, x + 2, -3.5, z + 3, "lamp_green")
    m.box(-8, -4, 0, 8, -3, 2, "gold2")
    m.box(-8, -4, 43.5, 8, 4, 45.5, "gold2")
    return m


def chutes():
    m = new(126, 26, 56)
    x, y, z = grid(m)
    m.box(-60, -10, 0, 60, 8, 11, "gunmetal2")
    for i in range(12):
        m.box(-58 + i * 10, -10.5, 2, -51 + i * 10, -10, 9, "corv_navy2")
    m.box(-61, -11, 11, 61, 9, 13, "gold2")
    m.box(-59, -9, 11.5, 59, 7, 13, "st_ink")
    r = random.Random(3)
    for i in range(760):
        a, b = r.uniform(-57, 57), r.uniform(-7.5, 5.5)
        c = 11.5 + r.uniform(0, 1.5) + 2.2 * max(0.0, 1 - min(abs(a - q) for q in (-40, 0, 40)) / 12)
        m.fill((np.hypot(x - a, y - b) < 1.3) & (np.abs(z - c) < 0.5), r.choice(("red", "ivory", "teal", "gold", "corv_navy")))
    for cx in (-40, 0, 40):
        m.bar((cx, 8, 26), (cx, 8, 52), 4, "brass")
        m.bar((cx, 8, 27), (cx, 0, 19), 4, "brass")
        for zz in (28, 40, 51):
            m.fill((np.hypot(x - cx, y - 8) < 5) & (np.abs(z - zz) < 1), "gold2")
        m.box(cx - 2, 3, 32, cx + 2, 4.5, 38, "lamp_amber")
    return m


def desk():
    m = new(46, 20, 34)
    m.box(-21, -8, 0, -18, 8, 10, "bark2")
    m.box(18, -8, 0, 21, 8, 10, "bark2")
    m.box(-22, -9, 10, 22, 9, 11, "gold2")
    m.box(-21.5, -8.5, 10.5, 21.5, 8.5, 12, "st_moss2")
    r = random.Random(5)
    for i in range(5):
        for j in range(2):
            chips(m, -17 + i * 4, -4 + j * 5, 12, r.randint(2, 7), r.choice(("red", "ivory", "teal", "gold", "corv_navy")))
    notes(m, 5, -6, 12, 2, 3, 3, 7)
    m.box(-3, 5, 12, 3, 7, 16, "gunmetal")                    # the counting machine
    m.box(-2, 4.5, 13, 2, 5, 15, "lamp_green")
    m.bar((18, 6, 12), (18, 6, 22), 0.6, "brass")
    m.box(13, 3, 21, 19, 7, 23, "brass")
    m.box(13.5, 3.5, 20.5, 18, 6.5, 21, "lamp_amber")
    return m


def cage(side):
    m = new(16, 16, 42) if not side else new(6, 18, 42)
    for i in range(4):
        q = -6 + i * 4
        m.bar((0, q, 0), (0, q, 39), 0.6, "brass") if side else m.bar((q, 0, 0), (q, 0, 39), 0.6, "brass")
    for z in (0, 19, 38):
        m.box(-1, -8, z, 1, 8, z + 1.5, "gold2") if side else m.box(-8, -1, z, 8, 1, z + 1.5, "gold2")
    return m


def pallet(gold):
    m = new(34, 24, 30)
    for y in (-9, -1, 7):
        m.box(-15, y, 0, 15, y + 2, 2, "bark2")
    m.box(-15, -9, 2, 15, 9, 3, "wood_warm2")
    if gold:
        bars(m, -13.5, -8, 3, 6, 4)
        bars(m, -13.5, 0.5, 3, 6, 4)
    else:
        notes(m, -13.5, -7.5, 3, 5, 4, 9, 9)
    return m


def trolley():
    m = new(32, 20, 26)
    for x in (-11, 9):
        for y in (-6, 5):
            ball(m, (x, y, 1.5), 1.4, "gunmetal")
    m.box(-14, -8, 3, 12, 8, 4.5, "steel2")
    for y in (-8, 7):
        m.box(12, y, 3, 13, y + 1, 20, "steel")
    m.box(12, -8, 19, 13, 8, 20.5, "steel")
    notes(m, -13, -7, 4.5, 4, 4, 5, 12)
    return m


def bag():
    m = new(18, 12, 12)
    x, y, z = grid(m)
    m.fill((np.abs(x / 7) ** 3 + np.abs(y / 4) ** 3 + np.abs((z - 3.5) / 3.6) ** 3) < 1, "st_ink2")
    m.fill((np.abs(x) < 4.5) & (np.abs(y) < 1.4) & (z > 5) & (z < 8), "atlas_green")
    m.fill((np.abs(np.abs(x) - 4) < 0.6) & (z > 1) & (z < 7.4) & (np.abs(y) < 4.2) & (np.abs(y) > 1.6), "bark2")
    return m


def staff():
    """Two leaves with round windows, in a brass frame against the hall's wall."""
    m = new(36, 8, 38)
    m.box(-15, -1, 0, 15, 2, 34, "umbra_black")
    m.box(-15, -2, 0, -13, 2, 34, "gold2")
    m.box(13, -2, 0, 15, 2, 34, "gold2")
    m.box(-15, -2, 32, 15, 2, 34, "gold2")
    x, y, z = grid(m)
    for s in (-1, 1):
        m.fill((np.abs(x - s * 6.4) < 6) & (y > -1.6) & (y < 0) & (z < 31), "corv_navy")
        d = np.hypot(x - s * 6.4, z - 22)
        m.fill((d < 3.4) & (y > -2) & (y < 0), "gold2")
        m.fill((d < 2.4) & (y > -2.2) & (y < 0), "lamp_amber")
        m.box(s * 6.4 - 5, -2, 2, s * 6.4 + 5, -1.6, 7, "brass")
        m.box(s * 1.8 - 0.5, -2.4, 13, s * 1.8 + 0.5, -1.6, 17, "gold")
    return m


def prep():
    """A steel kitchen bench: pans, a board of greens, plates to go up."""
    m = new(38, 18, 24)
    m.box(-17, -6, 9, 17, 6, 10.5, "steel2")
    m.box(-17, -6.5, 10, 17, 6.5, 11, "steel")
    m.box(-16, -5, 3, 16, 5, 4, "gunmetal2")
    for x in (-16, 14):
        for y in (-5, 3.5):
            m.box(x, y, 0, x + 2, y + 1.5, 9, "gunmetal")
    x, y, z = grid(m)
    for cx, cy, r, h, col, fill in ((-12, 1.5, 3.4, 4, "gunmetal2", "lamp_amber"), (-4.6, 2, 2.8, 3, "brass", "atlas_green2")):
        d = np.hypot(x - cx, y - cy)
        m.fill((d < r) & (z > 11) & (z < 11 + h), col)
        m.fill((d < r - 0.8) & (z > 11 + h - 1) & (z < 11 + h), fill)
        m.box(cx + r - 0.5, cy - 0.5, 12.5, cx + r + 2.5, cy + 0.5, 13.5, "umbra_black")
    m.box(1, -4, 11, 8, 2, 11.6, "brass")
    for i, c in enumerate(("atlas_green", "atlas_green2", "red", "atlas_green")):
        ball(m, (2.4 + i * 1.6, -1 + (i % 2) * 1.4, 12.2), 0.9, c)
    for i in range(3):
        d = np.hypot(x - 13, y - (-3 + i * 3.4))
        m.fill((d < 2.2) & (z > 11) & (z < 13.5 - i * 0.5), "ivory")
    for i in range(3):
        m.fill((np.hypot(x + 10 - i * 9, y) < 2.6) & (z > 4) & (z < 7), ("steel2", "brass", "ivory")[i])
    return m


def dockdoor():
    """The cargo door to the ships: ribbed steel between striped posts."""
    m = new(48, 10, 44)
    x, y, z = grid(m)
    m.fill((np.abs(x) < 19) & (y > -1) & (y < 2) & (z < 36), "steel2")
    m.fill((np.abs(x) < 19) & (y > -1.6) & (y < 0) & (z < 36) & (z % 4 < 1), "gunmetal")
    post = (np.abs(x) >= 19) & (np.abs(x) < 23) & (y > -3) & (y < 3) & (z < 38)
    m.fill(post, "umbra_black")
    m.fill(post & ((x + z) % 8 < 4) & (z < 20), "gold")
    m.fill((np.abs(x) < 23) & (y > -3) & (y < 3) & (z >= 36) & (z < 41), "gunmetal2")
    for cx in (-15, 15):
        m.box(cx - 2, -3.6, 37.4, cx + 2, -3, 39.4, "lamp_amber")
    m.box(-7, -1.7, 20, 7, -1, 27, "umbra_black")
    for i, c in enumerate(("lamp_green", "lamp_green", "lamp_green")):
        m.box(-5 + i * 4, -2, 22, -3 + i * 4, -1.6, 25, c)
    m.box(-4, -2.4, 3, 4, -1.6, 4.5, "gold2")
    return m


def wall(high):
    m = new(16, 16, 26)
    m.box(-8, -8, 0, 8, 8, high, "corv_navy2")
    if high > 12:
        m.box(-8, -8.5, 0, 8, -8, 2, "gold2")
        m.box(-6, -8.5, 5, 6, -8, 17, "corv_navy")
        m.box(-6, -8.5, 17, 6, -8, 17.5, "gold2")
        m.box(-6, -8.5, 4.5, 6, -8, 5, "gold2")
    m.box(-8, -8, high - 1, 8, 8, high, "umbra_black")
    m.box(-8, -8, high - 1.5, 8, -7, high, "gold2")
    return m


def top():
    m = new(16, 16, 2)
    m.box(-8, -8, 0, 8, 8, 1.5, "umbra_black")
    m.box(-7, -7, 1, 7, 7, 1.5, "umbra_black2")
    return m


def tile(a, b, line, seed):
    m = new(16, 16, 2)
    x, y, z = grid(m)
    n = np.random.default_rng(seed).random(m.g.shape[:2])[:, :, None] * np.ones_like(z)
    m.fill(z < 1.5, a)
    t = (z >= 1) & (z < 1.5)
    m.fill(t & (n < 0.012), b)
    m.fill(t & ((x > 7.5) | (y > 7.5)), line)
    return m


MODELS = {"vx_cav_door": (lambda: door(False), 2), "vx_cav_door_open": (lambda: door(True), 2), "vx_cav_boxes": (lambda: boxes(1), 0), "vx_cav_boxes_v2": (lambda: boxes(4), 0),
          "vx_cav_cash": (lambda: table("cash"), 0), "vx_cav_gold": (lambda: table("gold"), 0), "vx_cav_chips": (lambda: table("chips"), 0), "vx_cav_table": (lambda: table(""), 0),
          "vx_cav_chutes": (chutes, 3), "vx_cav_desk": (desk, 0), "vx_cav_bars": (lambda: cage(False), 0), "vx_cav_bars_side": (lambda: cage(True), 0),
          "vx_cav_pallet_0": (lambda: pallet(False), 0), "vx_cav_pallet_1": (lambda: pallet(True), 0), "vx_cav_trolley": (trolley, 0), "vx_cav_bag": (bag, 0),
          "vx_cav_staff": (staff, 0), "vx_cav_prep": (prep, 0), "vx_cav_dock": (dockdoor, 0), "vx_cav_wall": (lambda: wall(23), 0), "vx_cav_wall_low": (lambda: wall(6), 0), "vx_cav_top": (top, 0),
          "vx_cav_tile_0": (lambda: tile("hdeck2", "hdeck3", "gunmetal", 1), 0), "vx_cav_tile_1": (lambda: tile("hdeck3", "hdeck2", "gunmetal", 2), 0),
          "vx_cav_deck_0": (lambda: tile("gunmetal2", "gunmetal", "umbra_black2", 3), 0), "vx_cav_deck_1": (lambda: tile("gunmetal2", "steel2", "umbra_black2", 4), 0)}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, (fn, cut) in MODELS.items():
        if want and not any(n.startswith(w) or n[7:].startswith(w) for w in want):
            continue
        m = fn()
        if cut:
            while m.sx % (cut * 2):                       # an even strip each
                m.g = np.pad(m.g, ((0, 1), (0, 0), (0, 0)))
                m.sx += 1
            strips(m, n, cut)
        else:
            m.export(n, blend=False, preview=False)
            print("%-24s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
