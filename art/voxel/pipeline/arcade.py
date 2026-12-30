"""The arcade corner and the pool table (godot/src/arcade/): old machines you
can play, stood here and there in stations and cities. Run from the repo root:

    python3 art/voxel/pipeline/arcade.py [names...] [--fast]

| model | what |
|---|---|
| vx_ar_swarm | SWARM WATCH: a tall upright, black and violet, rows of green bugs |
| vx_ar_rock | LOOSE ROCK: a round-shouldered upright, navy and white, a dial instead of a stick |
| vx_ar_hull | BULKHEAD: a square upright in worn red, a wall of coloured plates |
| vx_ar_haul | LONG HAUL: a table to sit at, the screen lying under its glass |
| vx_ar_pool, vx_ar_pool_set | the pool table with a game under way, and with the balls racked |
| vx_ar_cues | the cue rack that stands by it |

The lit parts use the dim lamp colours: the bright ones wash out to white this
small. Built like props.py: fine voxels, x = east, +y = north, a person is 40 tall.
The uprights face south; their screens lean well back, so that the on-foot
camera, which looks down, can see what is on them.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from atelier import model, rr_mask, slab  # noqa: E402
from walls import lights  # noqa: E402

BUG = ("x.x", "xxx", "x.x")
SHIP = (".x.", "xxx")


def dots(m, where, pic, u0, v0, mat, u, v):
    """A little picture on a screen: a letter is one voxel, the top row first."""
    for r, row in enumerate(pic):
        for c, ch in enumerate(row):
            if ch == "x":
                m.fill(where & (np.floor(u) == u0 + c) & (np.floor(v) == v0 + len(pic) - 1 - r), mat)


def cabinet(side, trim, body="gunmetal2", shoulder=0, wide=10):
    """An upright without its screen's picture: returns the model, where the
    screen's glass is and its own two directions (across, up)."""
    m = model(2 * wide + 6, 26, 50)
    x, y, z = m._grid()
    ax = np.abs(x)
    screen_y = -7 + (z - 22) * 0.75                              # it leans back a good way
    front = np.where(z < 17, -6, np.where(z < 21, -10.5, np.where(z < 36, screen_y, -5)))
    deep = np.where(z > 44 - shoulder, 10 - (z - 44 + shoulder) * 0.9, 10) if shoulder else 10
    body_ = (y >= front) & (y <= deep) & (z < 46)
    m.fill((ax <= wide - 1) & body_ & (z >= 2), body)
    m.fill((ax <= wide - 2) & (y >= -4) & (y <= 9) & (z < 2), "dark")
    cheek = (ax > wide - 1) & (ax <= wide + 1) & (y >= np.where((z >= 21) & (z < 36), front - 3.2, front - 1.2)) & (y <= deep + 0.6) & (z >= 1) & (z < 47)
    m.fill(cheek, side)
    m.fill(cheek & (z >= 9) & (z < 12), trim)                   # two stripes that climb to the front
    m.fill(cheek & (z >= 13) & (z < 14), trim)
    glass = (ax < wide - 2) & (z >= 22) & (z < 36) & (y >= screen_y) & (y < screen_y + 2)
    m.fill((ax < wide - 1) & (z >= 21) & (z < 37) & (y >= screen_y) & (y < screen_y + 1), "dark")
    m.fill(glass, "umbra_black")
    # the lit sign over it
    m.fill((ax < wide - 1) & (y < -4) & (y > -6.6) & (z >= 38) & (z < 45), "dark")
    m.fill((ax < wide - 2) & (y < -5) & (y > -7.4) & (z >= 39) & (z < 44), trim)
    # coin door: a sunk panel with two lit slots
    m.fill((ax < 5) & (y < -5) & (z >= 5) & (z < 14), 0)
    m.fill((ax < 5) & (y >= -5) & (y < -4) & (z >= 5) & (z < 14), "steel2")
    for s in (-2.5, 2.5):
        m.fill((np.abs(x - s) < 1) & (y < -4) & (y > -6) & (z >= 9) & (z < 12), "lamp_red_dim")
    return m, glass, x, z


def stick(m, cx, ball="war_red"):
    x, y, z = m._grid()
    m.fill((np.hypot(x - cx, y + 8.5) < 0.9) & (z >= 21) & (z < 24), "bare_metal")
    m.fill((np.hypot(x - cx, y + 8.5) < 1.6) & (z >= 24) & (z < 26.5), ball)


def buttons(m, xs, mats):
    x, y, z = m._grid()
    for cx, mat in zip(xs, mats):
        m.fill((np.hypot(x - cx, y + 8.5) < 1.1) & (z >= 21) & (z < 22), mat)


def sign(m, pic, mat, u0):
    """A picture on the lit sign."""
    x, y, z = m._grid()
    face = (y > -8.4) & (y < -7)
    for r, row in enumerate(pic):
        for c, ch in enumerate(row):
            if ch == "x":
                m.fill(face & (np.floor(x) == u0 + c) & (np.floor(z) == 42 - r), mat)


def swarm():
    m, gl, u, v = cabinet("umbra_violet", "oru_lilac", "umbra_black2")
    for r, mat in enumerate(("neon_pink2", "lamp_green_dim", "lamp_green_dim")):
        for c in range(3 if r == 0 else 4):
            dots(m, gl, ("x.x", ".x.") if r else ("xxx", "x.x"), -7 + c * 4 + (2 if r == 0 else 0), 33 - r * 3, mat, u, v)
    dots(m, gl, ("x",), 1, 25, "lamp_white", u, v)
    dots(m, gl, SHIP, 0, 22, "neon_cyan2", u, v)
    sign(m, ("x.x.x.x", ".xxxxx.", "x.x.x.x"), "lamp_green_dim", -4)
    stick(m, -5, "lamp_green_dim")
    buttons(m, (2, 5.5), ("lamp_red_dim", "neon_amber2"))
    return lights(m, (0, -9))


def rock():
    m, gl, u, v = cabinet("corv_navy", "helix_white", "corv_navy2", shoulder=9, wide=11)
    ring = ((".xxx.", "x...x", "x...x", ".xxx."), (".xx.", "x..x", ".xx."), ("xx", "xx"))
    dots(m, gl, ring[0], -8, 31, "helix_white", u, v)
    dots(m, gl, ring[1], 3, 32, "helix_white", u, v)
    dots(m, gl, ring[1], 4, 23, "helix_white", u, v)
    dots(m, gl, ring[2], -6, 24, "helix_white", u, v)
    dots(m, gl, (".x.", "x.x"), -1, 27, "neon_amber2", u, v)
    dots(m, gl, ("..x", ".x."), 2, 30, "neon_amber2", u, v)
    sign(m, ("..xx..x", ".xxxx..", "..xx.x."), "corv_navy", -4)
    x, y, z = m._grid()
    d = np.hypot(x + 5, y + 8.5)
    m.fill((d < 2.8) & (z >= 21) & (z < 23), "bare_metal")                 # the dial
    m.fill((d < 1.4) & (z >= 23) & (z < 24), "helix_white")
    buttons(m, (2.5, 6.5), ("neon_amber2", "lamp_red_dim"))
    return lights(m, (0, -9))


def hull():
    m, gl, u, v = cabinet("war_red", "opt_yellow", "gunmetal")
    x, y, z = m._grid()
    for r, mat in enumerate(("neon_red2", "neon_amber2", "lamp_green_dim", "neon_cyan2")):
        for c in range(4):
            if (r, c) not in ((3, 1), (3, 2), (2, 2)):
                m.fill(gl & (np.floor(u) >= -8 + c * 4) & (np.floor(u) < -5 + c * 4) & (np.floor(v) == 34 - r * 2), mat)
    dots(m, gl, ("x",), 1, 26, "lamp_white", u, v)
    dots(m, gl, ("xxxxx",), -3, 23, "helix_white", u, v)
    sign(m, ("xx.xx.xx", ".xx.xx.x", "xx.xx.xx"), "war_red", -4)
    m.fill((np.hypot(x, y + 8.5) < 2.4) & (z >= 21) & (z < 23), "bare_metal")           # the ball you roll
    m.fill((np.hypot(x, y + 8.5) < 1.7) & (z >= 22) & (z < 24), "ivory")
    buttons(m, (-6, 6), ("lamp_red_dim", "lamp_red_dim"))
    soot = np.random.RandomState(7).rand(m.sx, m.sy, m.sz) < 0.12          # worn at the foot
    m.fill((m.g > 0) & (z < 6) & soot, "rust")
    return lights(m, (0, -9))


def haul():
    """The one you sit at: the screen lies in the top of a low table."""
    m = model(34, 44, 24)
    x, y, z = m._grid()
    slab(m, rr_mask(m, -9, -7, 9, 7, 3), 0, 2, "dark")
    slab(m, rr_mask(m, -7, -5, 7, 5, 2), 2, 14, "wood_warm2")
    slab(m, rr_mask(m, -15, -11, 15, 11, 3), 14, 18, "wood_warm")
    slab(m, rr_mask(m, -15, -11, 15, 11, 3), 15, 16, "teal")
    slab(m, rr_mask(m, -13, -9, 13, 9, 2), 17, 18, "gunmetal")
    glass = (np.abs(x) < 11) & (np.abs(y) < 8) & (z >= 17) & (z < 18)
    m.fill(glass, "umbra_black")
    track = [(-9, 4), (-8, 4), (-7, 4), (-6, 4), (-5, 4), (-4, 4), (-4, 3), (-4, 2), (-4, 1), (-4, 0), (-3, 0), (-2, 0), (-1, 0), (0, 0), (1, 0), (2, 0), (3, 0), (3, -1), (3, -2), (3, -3)]
    for i, (cx, cy) in enumerate(track):
        m.fill(glass & (np.floor(x) == cx) & (np.floor(y) == cy), "helix_white" if i == len(track) - 1 else ("neon_amber2" if i % 3 else "neon_cyan2"))
    for cx, cy, mat in ((7, 4, "lamp_green_dim"), (-7, -4, "neon_pink2")):
        m.fill(glass & (np.floor(x) >= cx) & (np.floor(x) < cx + 2) & (np.floor(y) >= cy) & (np.floor(y) < cy + 2), mat)
    for s in (-1, 1):                                           # a panel and a stool at either end
        m.fill((np.abs(x) < 6) & (y * s > 10) & (y * s < 14) & (z >= 12) & (z < 15), "gunmetal2")
        m.fill((np.hypot(x + 3 * s, y - 12.5 * s) < 1.2) & (z >= 15) & (z < 18), "war_red")
        m.fill((np.hypot(x - 2 * s, y - 12.5 * s) < 1.2) & (z >= 15) & (z < 16), "neon_amber2")
        d = np.hypot(x, y - 18 * s)
        m.fill((d < 3) & (z < 1), "gunmetal2")
        m.fill((d < 1.2) & (z < 9), "bare_metal")
        m.fill((d < 3.6) & (z >= 9) & (z < 11), "fabric_rust")
    return lights(m, (0, 0))


BALLS = ("opt_yellow", "blue", "war_red", "umbra_violet", "copper", "atlas_green", "red_dark", "umbra_black", "opt_yellow", "blue", "war_red", "umbra_violet", "copper", "atlas_green", "red_dark")


def ball(m, cx, cy, z0, mat, stripe=False):
    cx, cy = int(cx), int(cy)
    m.box(cx, cy, z0, cx + 2, cy + 2, z0 + 2, mat)
    if stripe:
        m.box(cx, cy, z0, cx + 2, cy + 1, z0 + 2, "ivory")


def pool(racked=False):
    """Two and a half by one and a quarter metres of cloth, a warm wooden rim,
    six pockets sunk right through and brass at the corners."""
    m = model(84, 54, 26)
    x, y, z = m._grid()
    L, W = 38, 22                                               # half the outside
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.fill((np.abs(x - sx * 30) < 3.2) & (np.abs(y - sy * 15) < 3.2) & (z < 11), "wood_warm2")
            m.fill((np.abs(x - sx * 30) < 3.8) & (np.abs(y - sy * 15) < 3.8) & (z >= 1) & (z < 3), "brass")
    slab(m, rr_mask(m, -L + 2, -W + 2, L - 2, W - 2, 3), 9, 14, "wood_warm2")
    slab(m, rr_mask(m, -L, -W, L, W, 4), 14, 20, "wood_warm")
    slab(m, rr_mask(m, -L, -W, L, W, 4), 14, 15, "brass")
    l, w = L - 4, W - 4                                         # the cushions' outer edge
    m.fill((np.abs(x) < l) & (np.abs(y) < w) & (z >= 17), 0)
    cloth = (np.abs(x) < l) & (np.abs(y) < w)
    m.fill(cloth & (z >= 16) & (z < 17), "atlas_green")
    rail = cloth & ((np.abs(x) > l - 2) | (np.abs(y) > w - 2))
    m.fill(rail & (z >= 17) & (z < 19), "atlas_green2")
    for sx in (-1, 0, 1):
        for sy in (-1, 1):
            d = np.hypot(x - sx * (l - 0.5), y - sy * (w + (0.8 if sx == 0 else -0.5)))
            m.fill((d < 4.4) & (z >= 18), "brass")
            m.fill((d < 4.4) & (z >= 20), 0)
            m.fill((d < 3.2) & (z >= 13), 0)
            m.fill((d < 3.2) & (z >= 12) & (z < 13), "dark")
    for k in range(1, 4):                                       # the ivory marks along the rim
        for sx in (-1, 1):
            for sy in (-1, 1):
                m.fill((np.abs(x - sx * k * 8.5) < 0.9) & (np.abs(y - sy * (W - 1.8)) < 0.9) & (z >= 19) & (z < 20), "ivory")
    m.fill((np.abs(x + 17) < 0.5) & (np.abs(y) < w - 2) & (z >= 16) & (z < 17), "teal2")
    if racked:
        i = 0
        for r in range(5):
            for c in range(r + 1):
                ball(m, 12 + r * 2, -1 - r + c * 2, 17, BALLS[(i * 7 + 3) % 15], i % 2)
                i += 1
        ball(m, -18, -1, 17, "helix_white")
    else:
        for i, (cx, cy) in enumerate(((20, 6), (14, -8), (25, -3), (-4, 9), (6, 2), (-24, -9), (-12, 4), (27, 11), (9, 12))):
            ball(m, cx, cy, 17, BALLS[i], i > 5)
        ball(m, -19, -4, 17, "helix_white")
        for k in range(40):                                     # a cue left lying over the rim
            t = k / 39.0
            cx, cy = -34 + 26 * t, -20 + 13 * t
            m.fill((np.abs(x - cx) < 0.8) & (np.abs(y - cy) < 0.8) & (np.abs(z - 20.5) < 0.6), "wood_warm2" if t < 0.35 else ("ivory2" if t < 0.96 else "blue2"))
    return lights(m, (0, 0))


def cues():
    """A small stand of cues, chalk on its foot."""
    m = model(20, 14, 38)
    x, y, z = m._grid()
    slab(m, rr_mask(m, -8, -4, 8, 4, 2), 0, 3, "wood_warm2")
    slab(m, rr_mask(m, -8, -4, 8, 4, 2), 2, 3, "brass")
    for s in (-7, 7):
        m.fill((np.abs(x - s) < 1) & (np.abs(y - 1) < 1) & (z < 22), "wood_warm2")
    m.fill((np.abs(x) < 8) & (np.abs(y - 1) < 2) & (z >= 19) & (z < 22), "wood_warm")
    for k, cx in enumerate((-4.5, -1.5, 1.5, 4.5)):
        if k != 2:                                              # somebody has one
            q = (np.abs(x - cx) < 0.8) & (np.abs(y + 0.4) < 0.8)
            m.fill(q & (z >= 3) & (z < 15), ("umbra_black", "red_dark", "", "corv_navy")[k])
            m.fill(q & (z >= 15) & (z < 34), "ivory2")
            m.fill(q & (z >= 34) & (z < 35), "blue2")
    m.box(2, -3, 3, 4, -1, 5, "blue")
    return lights(m, (0, 0))


MODELS = {"vx_ar_swarm": swarm, "vx_ar_rock": rock, "vx_ar_hull": hull, "vx_ar_haul": haul, "vx_ar_pool": pool, "vx_ar_pool_set": lambda: pool(True), "vx_ar_cues": cues}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
