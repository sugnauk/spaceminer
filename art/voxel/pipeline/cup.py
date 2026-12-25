"""The Broadside cup (godot/src/broadside/cup.gd): what a station puts up for
the days it is played there. Run from the repo root:

    python3 art/voxel/pipeline/cup.py [names or name starts]

Brass, navy and warm lamps, the same make as the games tables (cards.py).

| model | what |
|---|---|
| vx_cup_orbit, vx_cup_prow, vx_cup_gate | the trophy, three ways |
| vx_cup_plinth | what it stands on |
| vx_cup_dais_0..2 | the round the final is played on |
| vx_cup_board_0..2 | the board with the eight names |
| vx_cup_string, vx_cup_post | playing cards on a wire, and what it hangs from |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from festivals import grid, new, strips  # noqa: E402
from sixth_ship import tube  # noqa: E402
from thessil_things import ball, line  # noqa: E402

TAU = math.tau


def foot(m, r, z0, mat="gunmetal", line_="gold2"):
    """A round stepped foot that a trophy stands on, up to z0 + 5."""
    x, y, z = grid(m)
    d = np.hypot(x, y)
    m.fill((d < r) & (z >= z0) & (z < z0 + 2), mat)
    m.fill((d < r) & (d > r - 1) & (z >= z0 + 1.5) & (z < z0 + 2.5), line_)
    m.fill((d < r - 1.5) & (z >= z0 + 2) & (z < z0 + 5), "gunmetal2")
    m.fill((d < r - 1.2) & (z >= z0 + 4.5) & (z < z0 + 5), line_)


def lathe(m, zs, rs, mat, inner=None):
    x, y, z = grid(m)
    d = np.hypot(x, y)
    p = np.interp(z, zs, rs)
    on = (z >= zs[0]) & (z < zs[-1]) & (d < p)
    if inner is not None:
        on &= ~((d < p - inner[0]) & (z > inner[1]))
    m.fill(on, mat)
    return on, d


def little_ship(m, c, s, way, mat="gold", trim="ivory", lit="helix_glow"):
    """A small plain spacecraft seen from anywhere: hull, wings, two engines.
    way: +1 nose to +x, -1 to -x, 0 nose up."""
    x, y, z = grid(m)
    if way == 0:
        u, v, w = z - c[2], x - c[0], y - c[1]
    else:
        u, v, w = (x - c[0]) * way, y - c[1], z - c[2]
    u, v, w = u / s, v / s, w / s
    half = np.interp(u, [-6, -5, 1, 5, 8], [1.9, 2.3, 2.1, 1.3, 0.3])
    m.fill((np.abs(u - 1) < 7) & (np.hypot(v, w * 1.25) < half), mat)
    wing = (u > -5.5) & (u < 3.0 - np.abs(v) * 0.75) & (np.abs(v) < 6.6) & (np.abs(w) < 0.62) & (u > -5.5 + np.abs(v) * 0.12)
    m.fill(wing, mat)
    m.fill(wing & (np.abs(np.abs(v) - 6.2) < 0.55), trim)
    m.fill((u > 1.2) & (u < 4.2) & (np.abs(v) < 0.8) & (w > 0.4 if way else np.abs(w) > 0.5) & (np.hypot(v, w * 1.25) < half + 0.35), "corv_navy")
    for q in (-1, 1):
        e = np.hypot(v - q * 2.6, w)
        m.fill((u > -7) & (u < -1.5) & (e < 1.15), "gold2")
        m.fill((u > -7.8) & (u < -6.6) & (e < 0.95), lit)


# ================================================================ the trophy


def orbit():
    """A bowl held in a ring, as a planet is by its orbit; one ship goes round."""
    m = new(36, 38, 40)
    foot(m, 8.5, 0)
    x, y, z = grid(m)
    lathe(m, [5, 8, 11, 14], [3.2, 1.5, 1.4, 2.4], "gold2")
    m.fill((np.hypot(x, y) < 2.6) & (np.abs(z - 9.5) < 0.6), "gold")
    zs = [14, 15.5, 18, 21, 25, 28, 29]
    on, d = lathe(m, zs, [2.5, 5.5, 8.4, 9.8, 10.0, 9.6, 10.6], "gold", (1.3, 17))
    m.fill(on & (np.abs(z - 23) < 1.1) & (d > 8.6), "corv_navy")
    a = np.mod(np.arctan2(y, x) * 12 / TAU, 1)
    m.fill(on & (np.abs(z - 23) < 0.6) & (d > 8.6) & (a < 0.45), "ivory")
    r = np.sqrt(x ** 2 + y ** 2)
    tilt = z - 23 - x * 0.2
    m.fill((np.abs(r - 14.6) < 0.6) & (np.abs(tilt) < 0.5), "gold")
    for s in (-1, 1):
        m.bar((s * 9.6, 0, 23 + s * 1.9), (s * 14.4, 0, 23 + s * 2.9), 0.7, "gold2")
    little_ship(m, (5, -13.6, 25), 0.62, 1, "ivory", "gold")
    return m


def prow():
    """A golden ship standing on her tail, four suits round the foot."""
    m = new(30, 30, 46)
    foot(m, 9.5, 0)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    m.fill((d < 6.4) & (z >= 5) & (z < 11), "corv_navy")
    m.fill((d < 6.8) & (np.abs(z - 10.6) < 0.6), "gold")
    for i in range(8):                                        # the four suits' colours, twice round
        a = -TAU / 4 + (i - 1.5) * TAU / 8
        ball(m, (math.cos(a) * 6.3, math.sin(a) * 6.3, 7.8), 1.1, ("red", "gold", "teal_glow", "ivory")[i % 4])
    for q in range(5):                                        # the thrust she rises on
        a = q * TAU / 5
        tube(m, [(math.cos(a) * 5, math.sin(a) * 5, 11), (math.cos(a) * 2.2, math.sin(a) * 2.2, 14), (0, 0, 20)], 1.0, "gold2", 1.0)
    little_ship(m, (0, 0, 28), 1.55, 0, "gold", "ivory")
    return m


def gate():
    """A ring gate on edge with two ships meeting in it, side to side."""
    m = new(40, 22, 40)
    foot(m, 9, 0)
    x, y, z = grid(m)
    m.fill((np.abs(x) < 3.0 - (z - 5) * 0.2) & (np.abs(y) < 2.2) & (z >= 5) & (z < 11), "gold2")
    r = np.hypot(x, z - 24)
    m.fill((np.abs(r - 13.2) < 1.7) & (np.abs(y) < 2.2), "gold")
    m.fill((np.abs(r - 13.2) < 0.6) & (np.abs(y) < 2.7), "corv_navy")
    a = np.mod(np.arctan2(z - 24, x) * 8 / TAU + 0.5, 1)
    m.fill((np.abs(r - 13.4) < 2.3) & (np.abs(y) < 2.9) & (np.abs(a - 0.5) < 0.12), "gold2")
    m.fill((np.abs(r - 11.4) < 0.4) & (np.abs(y) < 0.8), "helix_glow")
    little_ship(m, (-3.0, -2.5, 28), 0.95, 1, "ivory", "gold")
    little_ship(m, (3.0, -2.5, 20), 0.95, -1, "copper", "gold2", "lamp_amber")
    return m


def plinth():
    """Dark, square-shouldered, a brass line and a light under the lip."""
    m = new(30, 26, 22)
    m.block(-13, -11, 0, 13, 11, 2, "gunmetal", r=2)
    m.block(-11, -9, 2, 11, 9, 18, "corv_navy2", r=2)
    m.block(-11.5, -9.5, 15, 11.5, 9.5, 16, "lamp_amber", r=2)
    m.block(-13, -11, 16, 13, 11, 19, "gunmetal2", r=2)
    m.block(-13, -11, 18, 13, 11, 18.5, "gold2", r=2)
    m.box(-6, -9.6, 6, 6, -9, 12, "gold2")                    # the plate with the winners' names
    for i in range(3):
        m.box(-4.5, -10, 7.4 + i * 1.6, 4.5 - i, -9.4, 8 + i * 1.6, "gunmetal")
    return m


# ================================================================ the place


def suit(x, y, k, s):
    """The mask of a suit about 0, 0, `s` tall and wide: hearts, diamonds, clubs, spades."""
    x, y = x / s * 2, y / s * 2
    if k == 1:
        return np.abs(x) * 1.25 + np.abs(y) < 1
    if k == 2:
        return (np.hypot(x, y - 0.45) < 0.46) | (np.hypot(np.abs(x) - 0.48, y + 0.15) < 0.46) | ((np.abs(x) < 0.12 + (-y) * 0.12) & (y < 0.2) & (y > -1))
    v = y if k == 0 else -y
    v = v + (0 if k == 0 else 0.12)
    heart = (np.hypot(np.abs(x) - 0.44, v - 0.36) < 0.5) | ((np.abs(x) < 0.92 * (v + 1) / 1.25) & (v < 0.25) & (v > -1))
    return heart if k == 0 else heart | ((np.abs(x) < 0.12 + (-y) * 0.12) & (y < 0) & (y > -1))


def dais():
    """Two low steps, a lit edge, and the four suits let into the floor."""
    m = new(128, 78, 6)
    x, y, z = grid(m)
    d = np.hypot(x / 63.0, y / 38.0)
    e = np.hypot(x / 57.0, y / 32.5)
    m.fill((d < 1) & (z < 2), "gunmetal")
    m.fill((d < 1) & (d > 0.975) & (z < 2.5), "gold2")
    m.fill((e < 1.012) & (z >= 1.5) & (z < 3), "lamp_amber")
    m.fill((e < 1) & (z < 4), "corv_navy2")
    m.fill((np.abs(e - 0.955) < 0.02) & (z < 4) & (z > 3), "gold2")
    m.fill((np.abs(e - 0.62) < 0.012) & (z < 4) & (z > 3), "gold2")
    tile = (np.mod(np.floor(x / 6) + np.floor(y / 6), 2) == 0) & (e < 0.92) & (z > 3) & (z < 4)
    m.fill(tile & (e < 0.6), "corv_navy")
    a = np.mod(np.arctan2(y / 32.5, x / 57.0) * 16 / TAU, 1)
    m.fill((e > 0.64) & (e < 0.93) & (a < 0.06) & (z > 3) & (z < 4), "gold2")
    for k, (px, py) in enumerate(((-44, 0), (0, -25.5), (44, 0), (0, 25.5))):
        m.fill(suit(x - px, y - py, k, 10.5) & (z > 3) & (z < 4), ("red", "gold", "teal2", "ivory")[k])
    return m


def board():
    """A great upright board: eight name plates, brass lines that run to the
    middle, a lamp for each who is through."""
    m = new(156, 14, 62)
    x, y, z = grid(m)
    for s in (-1, 1):
        m.block(s * 58 - 6, -6, 0, s * 58 + 6, 6, 3, "gunmetal", r=2)
        m.block(s * 58 - 2.5, -2, 3, s * 58 + 2.5, 2.5, 14, "gunmetal2", r=1)
    m.fill((np.abs(x) < 74) & (np.abs(y) < 3) & (z > 11) & (z < 58) & ((np.maximum(np.abs(x) - 70, 0) + np.maximum(np.abs(z - 34.5) - 19.5, 0)) < 4), "gunmetal")
    face = (np.abs(x) < 71) & (y < -2) & (y > -3) & (z > 14) & (z < 55)
    m.fill(face, "corv_navy2")
    rim = (np.abs(x) < 72) & (np.abs(y + 3) < 0.6) & (z > 13) & (z < 56) & ~((np.abs(x) < 70.8) & (z > 14.2) & (z < 54.8))
    m.fill(rim, "gold2")
    f = (y < -3) & (y > -4)

    def bar_(x0, z0, x1, z1, mat):
        m.fill(f & (x > min(x0, x1)) & (x < max(x0, x1)) & (z > min(z0, z1)) & (z < max(z0, z1)), mat)
    for s in (-1, 1):
        for i in range(4):
            zz = 18.5 + i * 9.4
            bar_(s * 68, zz - 3.2, s * 44, zz + 3.2, "ivory" if (i + (s > 0)) % 4 != 1 else "ivory2")
            bar_(s * 67, zz - 2.2, s * 61, zz + 2.2, ("teal2", "copper", "leaf2", "fabric_rust")[(i + (s > 0) * 2) % 4])
            bar_(s * 59, zz + 0.2, s * 47, zz + 1.2, "gunmetal")
            bar_(s * 59, zz - 1.6, s * 51, zz - 0.8, "steel")
            won = i in (0, 3)
            bar_(s * 44, zz - 0.5, s * 39, zz + 0.5, "lamp_amber" if won else "gold2")
        for i in range(2):
            z0 = 18.5 + i * 18.8
            bar_(s * 40, z0, s * 39, z0 + 9.4, "gold2")
            bar_(s * 40, z0 + 4.2, s * 33, z0 + 5.2, "lamp_amber" if i == 0 else "gold2")
            bar_(s * 33, z0 + 1.4, s * 21, z0 + 8.0, "ivory")
            bar_(s * 31, z0 + 5.0, s * 24, z0 + 6.0, "gunmetal")
            bar_(s * 31, z0 + 3.4, s * 26, z0 + 4.2, "steel")
            bar_(s * 21, z0 + 4.2, s * 17, z0 + 5.2, "gold2")
        bar_(s * 18, 23.0, s * 17, 42.6, "gold2")
        bar_(s * 17, 32.2, s * 11, 33.2, "gold2")
    m.fill((np.hypot(x, z - 33) < 10.5) & f, "gold2")
    m.fill((np.hypot(x, z - 33) < 9.3) & f, "corv_navy")
    cup = (np.abs(x) < np.interp(z, [26, 27.4, 27.5, 29.5, 31, 33, 39], [3.6, 3.6, 0.9, 0.9, 3.0, 4.6, 5.2])) & (z > 26) & (z < 39)
    ear = (np.abs(np.hypot(np.abs(x) - 5.2, z - 35.6) - 2.0) < 0.6)
    m.fill((cup | ear) & (y < -3) & (y > -4.6), "gold")
    for q in range(-6, 7):                                    # lamps along the top
        ball(m, (q * 10.5, -2.6, 58.4), 1.0, "lamp_amber")
    return m


def string():
    """Playing cards pegged to a sagging wire, small lamps between."""
    m = new(114, 8, 24)
    x, y, z = grid(m)
    wire = [(q, 0, 21.5 - 5.0 * (1 - (q / 55.0) ** 2)) for q in range(-55, 56, 5)]
    line(m, wire, 0.55, "gold2")
    ink = ("lamp_red", "gold2", "teal2", "corv_navy")
    for i in range(13):
        q = -48 + i * 8.0
        z0 = 21.5 - 5.0 * (1 - (q / 55.0) ** 2)
        if i % 2:
            ball(m, (q, 0, z0 - 1.2), 1.3, "lamp_amber")
            continue
        lean = (z - z0) * 0.08 * ((i % 4) - 1)
        c = (np.abs(x - q - lean) < 3.5) & (np.abs(y) < 0.6) & (z < z0) & (z > z0 - 10)
        m.fill(c, "ivory" if i % 4 else "corv_navy")
        k = i // 2 % 4
        m.fill(c & suit(x - q - lean, z - z0 + 5.0, k, 6.4), ink[k] if i % 4 else "gold")
    return m


def post():
    """What the strings hang from: a brass pole with a lamp on top."""
    m = new(12, 12, 50)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    m.fill((d < 5) & (z < 2), "gunmetal")
    m.fill((d < 5) & (d > 4) & (z < 2.5), "gold2")
    m.fill((d < 1.2) & (z >= 2) & (z < 43), "gold2")
    for q in (12, 27, 41):
        m.fill((d < 1.9) & (np.abs(z - q) < 0.8), "corv_navy")
    ball(m, (0, 0, 45.5), 2.6, "lamp_amber")
    m.fill((d < 2.9) & (np.abs(z - 43.2) < 0.6), "gold")
    return m


MODELS = {"vx_cup_post": (post, 0), "vx_cup_orbit": (orbit, 0), "vx_cup_prow": (prow, 0), "vx_cup_gate": (gate, 0), "vx_cup_plinth": (plinth, 0),
          "vx_cup_dais": (dais, 3), "vx_cup_board": (board, 3), "vx_cup_string": (string, 0)}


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
