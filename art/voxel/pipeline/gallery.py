"""Shooting galleries (godot/src/arcade/gallery*.gd). Run from the repo root:

    python3 art/voxel/pipeline/gallery.py [names...] [--fast]

| model | what |
|---|---|
| vx_sg_back | a city stall's inside: three steps with a chain along each, a painted sky behind |
| vx_sg_front | its counter and side walls: drawn over the targets |
| vx_sg_sign_0 to _3 | the neon name over it |
| vx_sg_hauler, _raider, _plate, _gold, _friend | the tin targets, facing south on a stick |
| vx_sg_rifle | the stall's air rifle, lying on the counter |
| vx_sg_fence_0, _1 | an outpost's fence with what stops the shots behind it: timber and sacks, pipe and hull plates |
| vx_sg_can_C_F | a can (C: 0 red, 1 teal, 2 yellow), upright and tumbling (F: eighths of a turn) |
| vx_sg_crate | a crate of spare cans |

Same blocks as the player's armour (0.75 of a world unit), x = east, +y =
north, z = up, a person is 40 tall. STEPS is gallery.gd's ROWS.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from atelier import model  # noqa: E402
from walls import lights  # noqa: E402

W = 64                                      # half the stall's width
STEPS = [(0, 14), (11, 26), (22, 40)]       # each step's south edge and top; the chain runs 4 further north
FONT = {
    "A": "01110 10001 10001 11111 10001 10001 10001", "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111", "H": "10001 10001 10001 11111 10001 10001 10001",
    "L": "10000 10000 10000 10000 10000 10000 11111", "N": "10001 11001 11001 10101 10011 10011 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
    "R": "11110 10001 10001 11110 10100 10010 10001", "S": "01111 10000 10000 01110 00001 00001 11110",
    "T": "11111 00100 00100 00100 00100 00100 00100", "U": "10001 10001 10001 10001 10001 10001 01110",
    "Y": "10001 10001 01010 00100 00100 00100 00100", " ": "00000 " * 7}


def stars(m, where, seed, share=0.012):
    x = np.random.RandomState(seed).rand(*m.g.shape)
    m.fill(where & (x < share), "pr_cream")
    m.fill(where & (x > 1 - share * 0.5), "pr_ice")


def back():
    m = model(136, 80, 82)
    x, y, z = m._grid()
    ax = np.abs(x)
    m.fill((ax < W - 1) & (y > -34) & (y < 37) & (z < 2), "wood_warm2")
    m.fill((ax < W - 1) & (y > -34) & (y < 0) & (z >= 1) & (z < 2) & (np.floor(x) % 9 == 0), "umbra_black2")
    skin = [("pr_navy", "pr_blue"), ("pr_plum", "pr_violet"), ("pr_night", "pr_navy")]
    for i, (y0, top) in enumerate(STEPS):
        low = STEPS[i - 1][1] if i else 2
        body = (ax < W - 2) & (y >= y0) & (y < 37) & (z >= low - 1) & (z < top)
        m.fill(body, skin[i][0])
        face = body & (y < y0 + 1)
        # a painted ridge along the foot of each: far hills, clouds, haze
        ridge = low + 3.5 + 2.6 * np.sin(x * 0.11 + i * 2.0) + 1.6 * np.sin(x * 0.27 + i)
        m.fill(face & (z < ridge), skin[i][1])
        stars(m, face & (z >= ridge + 1), 3 + i)
        m.fill((ax < W - 2) & (y >= y0) & (y < y0 + 1.5) & (z >= top - 1.5) & (z < top), "brass")
        m.fill((ax < W - 2) & (y >= y0 + 1.5) & (z >= top - 1) & (z < top) & (y < y0 + 11), "umbra_black2")
        m.fill((ax < W - 8) & (np.abs(y - y0 - 4) < 1) & (z >= top - 1) & (z < top), "bare_metal")      # the chain
        m.fill((ax < W - 8) & (np.abs(y - y0 - 4) < 1) & (z >= top - 1) & (z < top) & (np.floor(x) % 3 == 0), "umbra_black")
    # the sky at the back: a ringed planet
    wall = (ax < W - 2) & (y >= 32) & (y < 36) & (z >= 38) & (z < 78)
    m.fill(wall, "pr_night")
    face = wall & (y < 33)
    glow = np.sin(x * 0.05 + 1) * 5 + 50
    m.fill(face & (z < glow), "pr_navy")
    stars(m, face, 9, 0.02)
    px, pz = -22, 62
    r = np.hypot(x - px, (z - pz) * 0.95)
    m.fill(face & (r < 11), "pr_coral")
    m.fill(face & (r < 11) & (np.floor((z + x * 0.2) / 2.5) % 3 == 0), "pr_maroon")
    m.fill(face & (r < 11) & (x + z * 0.6 > px + pz * 0.6 + 7), "pr_maroon")
    q = np.hypot((x - px) / 2.0 + (z - pz) * 0.12, (z - pz + (x - px) * 0.22) * 1.9)
    m.fill(face & (q > 8.4) & (q < 10) & ~((r < 11) & (z > pz - (x - px) * 0.22)), "pr_sand")
    m.fill(face & (np.hypot(x - 30, z - 66) < 4.2), "pr_ice")
    m.fill(face & (np.hypot(x - 31.6, z - 67) < 3.3), "pr_silver")
    m.fill((ax < W) & (y >= 31) & (y < 37) & (z >= 78) & (z < 81), "brass")
    m.fill((ax < W - 4) & (y >= 30) & (y < 31.5) & (z >= 78) & (z < 80.5) & (np.floor(x) % 8 < 2), "lamp_amber")
    return lights(m, (-30, 10), (30, 10))


def front():
    m = model(136, 80, 86)
    x, y, z = m._grid()
    ax = np.abs(x)
    # the counter: panels between brass studs, a red cloth over a wooden top
    m.fill((ax < W - 1) & (y > -33) & (y < -23) & (z < 18), "pr_navy")
    f = (ax < W - 1) & (y < -32) & (y > -34) & (z >= 1) & (z < 17)
    pan = np.floor((x + 200) / 12) % 2 == 0
    m.fill(f & pan, "pr_maroon")
    m.fill(f & ~pan, "pr_cream")
    m.fill((ax < W - 1) & (y < -32) & (y > -34.6) & ((z < 2) | ((z >= 15) & (z < 17))), "brass")
    m.fill((ax < W) & (y > -36) & (y < -22) & (z >= 18) & (z < 20), "wood_warm")
    m.fill((ax < W) & ((y < -35) | (y > -23)) & (y > -36) & (y < -22) & (z >= 18) & (z < 20), "wood_warm2")
    m.fill((ax < 46) & (y > -34) & (y < -24) & (z >= 20) & (z < 20.9), "fabric_rust")
    # on it: a tin of pellets, a brass bell
    m.fill((np.hypot(x - 38, y + 29) < 3.2) & (z >= 21) & (z < 24), "bare_metal")
    m.fill((np.hypot(x - 38, y + 29) < 2.4) & (z >= 23) & (z < 24), "umbra_black")
    d = np.hypot(np.hypot(x + 40, y + 29), z - 21)
    m.fill((d < 3.4) & (z >= 21), "brass")
    m.fill((np.hypot(x + 40, y + 29) < 0.8) & (z >= 24) & (z < 26), "umbra_black")
    # the side walls, higher towards the back, a neon line along the edge
    h = 32 + (y + 34) * 0.74
    side = (ax >= W - 10) & (ax < W) & (y > -34) & (y < 37)
    m.fill(side & (z < h), "pr_navy")
    m.fill(side & (ax >= W - 1.2) & (z < h - 3) & (np.floor((y + 40) / 8) % 2 == 0), "pr_plum")
    m.fill(side & (z >= h - 2) & (z < h), "umbra_black2")
    m.fill(side & (np.abs(ax - W + 5) < 1.2) & (z >= h - 1.4) & (z < h + 0.2), "neon_pink")
    south = side & (y < -33) & (y > -35)
    m.fill(side & (y < -32.6) & (z < h), "pr_plum")
    m.fill((np.abs(ax - W + 5) < 3) & (y < -33.4) & (y > -35) & (z >= 4) & (z < 27), "pr_void")
    # a row of bulbs down each front edge, the best scores on a slate
    m.fill((np.abs(ax - W + 5) < 1.1) & (y < -33.4) & (y > -35.4) & (z >= 5) & (z < 27) & (np.floor(z) % 5 < 2), "lamp_amber")
    del south
    return lights(m, (-46, -34), (46, -34))


def sign(text, a, b):
    n = len(text) * 6 - 1
    m = model(2 * n + 14, 10, 26)
    x, y, z = m._grid()
    ax = np.abs(x)
    m.fill((ax < n + 6) & (np.abs(y - 1) < 2) & (z >= 3) & (z < 23), "umbra_black")
    rim = (ax < n + 6) & (np.abs(y - 1) < 3) & (z >= 3) & (z < 23) & ((ax > n + 4.6) | (z < 4.4) | (z >= 21.6))
    m.fill(rim, b)
    for s in (-1, 1):
        m.fill((np.abs(x - s * n * 0.7) < 1.2) & (np.abs(y - 1) < 1.2) & (z < 4), "bare_metal")
    for i, c in enumerate(text):
        rows = FONT[c].split()
        for r in range(7):
            for k in range(5):
                if rows[r][k] == "1":
                    x0 = -n + (i * 6 + k) * 2
                    m.fill((x > x0) & (x < x0 + 2) & (y > -3) & (y < 0) & (z >= 18 - r * 2 - 0.1) & (z < 20 - r * 2), a)
    return lights(m, (0, -8))


def tin(draw, w=26, h=26):
    """A flat tin shape on a stick: draw(x, z) gives [(mask, material)...], z from the stick's top."""
    m = model(w, 8, h)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 0.9) & (np.abs(y) < 0.9) & (z < 6), "bare_metal")
    for mask, mat in draw(x, z - 10):
        m.fill(mask & (np.abs(y) < 1.6), mat)
    return m


def hauler(x, z):
    hull = (np.abs(x) < 9) & (np.abs(z) < 2.6)
    return [(hull, "pr_silver"), ((np.abs(x + 1.5) < 5.5) & (z >= 1) & (z < 5), "pr_teal"), ((np.abs(x + 1.5) < 5.5) & (z >= 1) & (z < 5) & (np.floor(x + 20) % 4 == 0), "pr_night"),
            ((x >= 5) & (x < 11 - np.abs(z) * 0.8) & (np.abs(z) < 3.4), "pr_white"), ((x > 7) & (x < 9) & (z > 0) & (z < 2), "pr_cyan"),
            ((x < -8) & (x > -11) & (np.abs(z) < 1.8), "pr_orange"), (hull & (z < -1.4), "pr_grey")]


def raider(x, z):
    s = np.abs(z)
    return [((x > -9) & (x < 10) & (s < (10 - x) * 0.32), "pr_red"), ((x > -9) & (x < -2) & (s > 3) & (s < 7.5) & (x < 1 - s), "pr_maroon"), ((x > -6) & (x < 8) & (s < 0.9), "pr_cream"),
            ((x > 1) & (x < 5) & (s < 1.5), "pr_night"), ((x <= -8) & (x > -10.5) & (s < 2), "pr_yellow")]


def plate(x, z):
    r = np.hypot(x, z)
    return [(r < 7.2, "pr_white"), (r < 5.4, "pr_red"), (r < 3.5, "pr_white"), (r < 1.8, "pr_red")]


def gold(x, z):
    r = np.hypot(x - 4, z)
    tail = (x > -11) & (x < 4) & (np.abs(z) < 0.6 + (x + 11) * 0.26)
    return [(tail, "pr_orange"), (tail & (np.abs(z) < (x + 7) * 0.2), "gold"), (r < 4.9, "gold"), (r < 3.2, "lamp_amber"), (r < 1.4, "pr_white")]


def friend(x, z):
    hull = (np.hypot(x / 1.9, z) < 4.6)
    return [(hull, "pr_white"), (hull & (np.abs(z) < 0.9), "pr_green"), (hull & (x > 4) & (z > 0.8), "pr_cyan"), ((x < -5) & (x > -10) & (z > 0) & (z < 6) & (x + z < -2), "pr_green"),
            ((x < -8) & (x > -10.5) & (np.abs(z) < 1.4), "pr_ice")]


def rifle():
    m = model(44, 12, 6)
    x, y, z = m._grid()
    m.fill((x > -19) & (x < -8) & (np.abs(y + (x + 8) * 0.12) < 2.0) & (z < 3), "wood_warm")
    m.fill((x >= -9) & (x < 5) & (np.abs(y) < 1.6) & (z < 3), "wood_warm2")
    m.fill((x >= -7) & (x < 19) & (np.abs(y - 0.8) < 0.9) & (z >= 1) & (z < 3), "bare_metal")
    m.fill((x >= -6) & (x < -1) & (np.abs(y + 2) < 1) & (z < 2), "brass")
    m.fill((x >= 16) & (x < 18) & (np.abs(y - 0.8) < 0.6) & (z >= 3) & (z < 4), "brass")
    return m


def fence(kind):
    m = model(144, 76, 44)
    x, y, z = m._grid()
    ax = np.abs(x)
    rs = np.random.RandomState(20 + kind)
    if kind == 0:
        wood = ["pr_brown", "wood_warm2", "pr_bark"]
        for i, px in enumerate((-54, -19, 18, 55)):
            lean = (z - 10) * [0.03, -0.02, 0.04, -0.03][i]
            m.fill((np.abs(x - px - lean) < 2.4) & (np.abs(y + 1) < 2.2) & (z < 22), wood[i % 3])
        for zz, sag, mt in ((20, 0.6, 0), (9, 1.4, 1)):
            dz = z - zz + sag * np.cos(x * 0.085)
            m.fill((ax < 60) & (np.abs(y + (0 if zz == 20 else 2.5)) < (3 if zz == 20 else 1.1)) & (dz >= 0) & (dz < (2.4 if zz == 20 else 3.4)), wood[mt])
            m.fill((ax < 60) & (np.abs(y + (0 if zz == 20 else 2.5)) < 3) & (dz >= 0) & (dz < 3.4) & (np.abs(y) > 0.5) & (rs.rand(*m.g.shape[:1])[:, None, None] < 0.08) & (m.g != 0), wood[2])
        # grain sacks, three high, a little askew
        for row in range(3):
            for i in range(7 - row):
                cx = (i - (6 - row) / 2.0) * 17.5 + rs.uniform(-1, 1)
                cy = 28 + rs.uniform(-1, 1) + row
                e = ((x - cx) / 9.2) ** 4 + ((y - cy) / 6.2) ** 4 + ((z - 5.5 - row * 9.4) / 5.6) ** 4
                m.fill((e < 1) & (z >= 0), ["fabric_oat", "fabric_oat2", "pr_sand"][rs.randint(3)])
                m.fill((e < 1.02) & (e > 0.5) & (np.abs(x - cx - 5.5) < 0.6), "pr_brown")
                for _ in range(2):
                    hx, hz = cx + rs.uniform(-6, 6), 5.5 + row * 9.4 + rs.uniform(-2, 3)
                    m.fill((e < 1.05) & (y < cy) & (np.hypot(x - hx, z - hz) < 0.9), "pr_bark")
    else:
        for px in (-55, -18, 19, 55):
            m.fill((np.hypot(x - px, y + 1) < 1.9) & (z < 21), "rusty")
            m.fill((np.hypot(x - px, y + 1) < 2.8) & (z < 2), "gunmetal")
        for zz in (20, 10):
            m.fill((ax < 61) & (np.hypot(y + 1, z - zz) < 1.7), "pr_rust" if zz == 20 else "steel2")
        m.fill((ax < 58) & (np.abs(y) < 3.2) & (z >= 21) & (z < 22.6), "gunmetal")         # a strip of plate welded along the top
        m.fill((ax < 58) & (np.abs(y) < 3.2) & (z >= 21) & (z < 22.6) & (np.floor(x + 100) % 11 == 0), "gunmetal2")
        # hull plates, propped up
        x0 = -62.0
        for i, w in enumerate((27, 34, 22, 37)):
            top = [33, 27, 36, 30][i]
            f = 26 + (z * 0.22) + (i % 2) * 2
            p = (x > x0) & (x < x0 + w) & (y > f) & (y < f + 2.4) & (z < top) & ~((x > x0 + w - 5) & (z > top - 5 + (x0 + w - x)))
            m.fill(p, ["pr_teal", "steel2", "pr_maroon", "pr_silver"][i])
            m.fill(p & ((x < x0 + 1.4) | (z > top - 1.5) | (x > x0 + w - 1.4)), "gunmetal")
            m.fill(p & (z < 4 + 2 * np.sin(x * 0.7)), "rusty")
            if i in (0, 3):
                m.fill(p & (np.abs(x - x0 - w * 0.5 + (z - 14) * 0.5) < 3), "pr_cream")
            for _ in range(9):
                hx, hz = x0 + rs.uniform(4, w - 4), rs.uniform(8, top - 4)
                m.fill(p & (np.hypot(x - hx, z - hz) < 1.7), "bare_metal")
                m.fill(p & (np.hypot(x - hx, z - hz) < 0.95), "umbra_black")
            m.fill((np.abs(x - x0 - w * 0.5) < 1.2) & (np.abs(y - 36 + z * 0.1) < 1.2) & (z < top - 4), "pr_rust")
            x0 += w + 1.5
    return m


def can(c, f):
    m = model(16, 12, 16)
    x, y, z = m._grid()
    a = f * np.pi / 4
    u, v = x * np.cos(a) + (z - 7) * np.sin(a), -x * np.sin(a) + (z - 7) * np.cos(a)       # across it, along it
    r = np.hypot(u, y)
    on = (r < 3.1) & (np.abs(v) < 4.6)
    m.fill(on, ["pr_red", "pr_teal", "pr_yellow"][c])
    m.fill(on & (np.abs(v - 0.4) < 1.5), ["pr_cream", "pr_white", "pr_maroon"][c])
    m.fill(on & (np.abs(v) > 3.4), "bare_metal")
    m.fill(on & (np.abs(v) > 3.9) & (r < 2), "steel2")
    if f == 0:                             # stands on the ground
        m.g = np.roll(m.g, -int(np.nonzero(m.g.any(axis=(0, 1)))[0][0]), axis=2)
    return m


def crate():
    m = model(30, 24, 20)
    x, y, z = m._grid()
    ax, ay = np.abs(x), np.abs(y)
    box = (ax < 13) & (ay < 9) & (z < 12)
    m.fill(box & ((ax > 11.4) | (ay > 7.4) | (z < 1.5)), "pr_brown")
    m.fill(box & ((ax > 11.4) | (ay > 7.4)) & (np.floor(z) % 4 == 0), "pr_bark")
    m.fill((np.abs(ax - 11.6) < 1.4) & (np.abs(ay - 7.6) < 1.4) & (z < 13), "wood_warm2")
    rs = np.random.RandomState(4)
    for i in range(3):
        for k in range(2):
            cx, cy = -7 + i * 7, -3.6 + k * 7.2
            t = 11 + rs.randint(0, 3)
            c = np.hypot(x - cx, y - cy)
            m.fill((c < 3.1) & (z >= 2) & (z < t), ["pr_red", "pr_teal", "pr_yellow"][rs.randint(3)])
            m.fill((c < 3.1) & (z >= t - 1) & (z < t), "bare_metal")
    return m


MODELS = {"vx_sg_back": back, "vx_sg_front": front, "vx_sg_rifle": rifle, "vx_sg_crate": crate,
          "vx_sg_fence_0": lambda: fence(0), "vx_sg_fence_1": lambda: fence(1)}
for _i, _s in enumerate([("DEAD EYE", "neon_pink", "neon_cyan"), ("STARSHOT", "neon_cyan", "neon_amber"), ("TEN PENNY", "neon_amber", "neon_red"), ("LAST SHOT", "neon_red", "neon_cyan")]):
    MODELS["vx_sg_sign_%d" % _i] = lambda s=_s: sign(*s)
for _n, _f in (("hauler", hauler), ("raider", raider), ("plate", plate), ("gold", gold), ("friend", friend)):
    MODELS["vx_sg_" + _n] = lambda f=_f: tin(f)
for _c in range(3):
    for _k in range(4):
        MODELS["vx_sg_can_%d_%d" % (_c, _k)] = lambda c=_c, f=_k: can(c, f)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        m = MODELS[n]()
        m.book = "prints"                  # the pr_ colours
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
