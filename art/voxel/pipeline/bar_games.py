"""What people play in bars (godot/src/arcade/): darts and arm wrestling. Run
from the repo root:

    python3 art/voxel/pipeline/bar_games.py [names...] [--fast]

| model | what |
|---|---|
| vx_bg_darts | the dartboard in its open cabinet on a stand, a strip light along the top, slates in the doors |
| vx_bg_oche | the mat you throw from, flat on the floor: its brass line is where you stand |
| vx_bg_dart_0, _1 | a dart in the board, its flight towards you: yours (blue), theirs (red) |
| vx_bg_wrestle | the arm wrestling table: a bolted steel top, two elbow pads, two pin pads |
| vx_bg_pin | a pin pad lit up: somebody's hand is down |

Same blocks as the player's armour (0.75 of a world unit), x = east, +y =
north, z = up, a person is 40 tall. The board leans back (LEAN), so that the
on-foot camera, which looks down, sees it nearly round.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from atelier import model, rr_mask, slab  # noqa: E402
from walls import lights  # noqa: E402

LEAN = 0.34                # how far back the board goes for each voxel up
MID = 38.0                 # its bull's height, a standing person's eyes
FACE = -3.0                # and how far north its face is there
R = {"bull": 1.6, "ring": 3.3, "t0": 8.6, "t1": 10.4, "d0": 14.6, "d1": 16.4, "out": 19.5}      # the rings, from the middle; dart_board.gd has the same


def darts():
    m = model(60, 34, 66)
    x, y, z = m._grid()
    ax = np.abs(x)
    face = FACE + (z - MID) * LEAN
    slope = np.sqrt(1 + LEAN * LEAN)
    r = np.hypot(x, (z - MID) * slope)
    a = np.degrees(np.arctan2(x, (z - MID))) % 360             # clockwise from the top
    seg = np.floor(((a + 9) % 360) / 18).astype(int)
    # the stand: two posts on long feet, a rail between them
    for s in (-1, 1):
        post = (np.abs(x - s * 17) < 1.6) & (y > face + 5) & (y < face + 8.2) & (z < 62)
        m.fill(post & (z >= 2), "wood_warm2")
        m.fill((np.abs(x - s * 17) < 2.6) & (y > -13) & (y < 11) & (z < 2), "wood_warm2")
        m.fill((np.abs(x - s * 17) < 2.6) & ((np.abs(y + 12) < 1.1) | (np.abs(y - 10) < 1.1)) & (z < 3), "brass")
    m.fill((ax < 16) & (y > face + 5) & (y < face + 7) & (z >= 9) & (z < 12), "wood_warm")
    # the cabinet's back, with a rim
    box = (ax < 21) & (np.abs(z - MID) < 20.5)
    m.fill(box & (y > face + 2.4) & (y < face + 5.2), "wood_warm")
    m.fill(box & ((ax > 19.4) | (np.abs(z - MID) > 19)) & (y > face - 0.8) & (y < face + 5.2), "wood_warm2")
    m.fill((ax < 19.4) & (np.abs(z - MID) < 19) & (y > face + 1.6) & (y < face + 2.6), "st_ink")
    # the board
    on = (r < R["out"] - 0.8) & (y >= face) & (y < face + 2.6)
    m.fill(on, "umbra_black")
    skin = on & (y < face + 1.4)
    even = seg % 2 == 0
    play = skin & (r < R["d1"])
    m.fill(play & even, "umbra_black2")
    m.fill(play & ~even, "ivory2")
    hot = play & (((r >= R["d0"]) & (r < R["d1"])) | ((r >= R["t0"]) & (r < R["t1"])))
    m.fill(hot & even, "war_red")
    m.fill(hot & ~even, "atlas_green")
    m.fill(skin & (r < R["ring"]), "atlas_green")
    m.fill(skin & (r < R["bull"]), "war_red")
    # the doors, open flat to either side: a slate each, with the score in chalk
    for s in (-1, 1):
        d = (np.abs(x - s * 25.5) < 3.8) & (np.abs(z - MID) < 14)
        m.fill(d & (y > face + 1) & (y < face + 3), "wood_warm2")
        inner = (np.abs(x - s * 25.5) < 2.9) & (np.abs(z - MID) < 13) & (y > face) & (y < face + 1.6)
        m.fill(inner, "st_ink2")
        rs = np.random.RandomState(5 + s)
        for k in range(7):
            w = rs.randint(2, 5)
            m.fill(inner & (y < face + 1.0) & (np.floor(z) == int(MID) + 10 - k * 3) & (np.floor(x - s * 25.5) >= -2) & (np.floor(x - s * 25.5) < -2 + w), "ivory")
    # a brass strip light along the top edge, clear of the board
    m.fill((ax < 21) & (z >= MID + 20) & (z < MID + 22) & (y > FACE + 6) & (y < FACE + 12), "wood_warm2")
    m.fill((ax < 13) & (z >= MID + 22) & (z < MID + 25) & (y > FACE + 7) & (y < FACE + 11), "brass")
    m.fill((ax < 12) & (z >= MID + 22) & (z < MID + 24) & (y > FACE + 6) & (y < FACE + 7.5), "lamp_amber")
    return lights(m, (0, -9))


def oche():
    m = model(34, 74, 2)
    x, y, z = m._grid()
    slab(m, rr_mask(m, -14, -36, 14, 36, 2), 0, 1, "fabric_rust")
    slab(m, rr_mask(m, -12.4, -34.4, 12.4, 34.4, 1), 0, 1, "umbra_black2")
    ax = np.abs(x)
    m.fill((ax < 12.4) & (np.abs(y + 14) < 1.1) & (z < 1), "brass")            # the line you stand behind
    for k in range(3):
        m.fill((ax < 0.6) & (np.abs(y - (-8 + k * 14)) < 3) & (z < 1), "fabric_oat2")
    return m


def dart(mat, mat2):
    """In the board: along +x, the flight at its -x end."""
    m = model(16, 8, 8)
    x, y, z = m._grid()
    r = np.hypot(y, z - 4)
    m.fill((r < 0.8) & (x > 3) & (x < 6), "bare_metal")
    m.fill((r < 1.2) & (x > -1) & (x <= 3), "brass")
    m.fill((r < 0.8) & (x > -4) & (x <= -1), "umbra_black2")
    fin = (x > -7) & (x <= -3)
    m.fill(fin & (np.abs(y) < 1.1) & (np.abs(z - 4) < 2.1), mat)
    m.fill(fin & (np.abs(z - 4) < 1.1) & (np.abs(y) < 2.1), mat2)
    return m


def pads(m, lit=""):
    x, y, z = m._grid()
    for s in (-1, 1):
        pad = (np.abs(x) < 4.6) & (np.abs(y - s * 12) < 2.4)
        m.fill(pad & (z >= 19) & (z < 22), "gunmetal2")
        m.fill(pad & (z >= 22) & (z < 23), lit or "war_red")


def wrestle():
    """Stood at, not sat at: a pedestal off some machine, a bolted plate, a
    padded square under each elbow, a peg for each free hand."""
    m = model(44, 40, 26)
    x, y, z = m._grid()
    d = np.hypot(x, y)
    m.fill((d < 12) & (z < 2), "gunmetal2")
    m.fill((d < 12) & (d > 10) & (z >= 2) & (z < 3), "opt_yellow2")
    for k in range(8):
        q = k * np.pi / 4 + 0.39
        m.fill((np.hypot(x - 10 * np.cos(q), y - 10 * np.sin(q)) < 1.1) & (z >= 2) & (z < 4), "bare_metal")
    m.fill((d < 5) & (z >= 2) & (z < 15), "gunmetal")
    m.fill((d < 6) & (((z >= 5) & (z < 7)) | ((z >= 11) & (z < 13))), "steel2")
    slab(m, rr_mask(m, -11, -16, 11, 16, 3), 14, 16, "gunmetal2")
    slab(m, rr_mask(m, -12, -17, 12, 17, 3), 16, 19, "wood_warm")
    slab(m, rr_mask(m, -12, -17, 12, 17, 3) & ~rr_mask(m, -10.5, -15.5, 10.5, 15.5, 2), 16, 19, "steel2")
    grain = (np.floor(y) % 5 == 0) & (np.abs(x) < 10) & (np.abs(y) < 15) & (z >= 18) & (z < 19)
    m.fill(grain & (m.g > 0), "wood_warm2")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.fill((np.abs(x - sx * 9.5) < 1) & (np.abs(y - sy * 14.5) < 1) & (z >= 18) & (z < 20), "bare_metal")
    for s in (-1, 1):                                           # yours is west: elbow south of the middle
        pad = (np.abs(x - s * 5) < 3.4) & (np.abs(y - s * 4) < 3.4)
        m.fill(pad & (z >= 19) & (z < 20), "umbra_black2")
        q = np.hypot(x - s * 9.5, y + s * 11)
        m.fill((q < 1.2) & (z >= 19) & (z < 25), "bare_metal")
        m.fill((q < 1.8) & (z >= 23) & (z < 25), "war_red")
    pads(m)
    return lights(m, (0, 0))


def pin():
    m = model(14, 10, 6)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 4.6) & (np.abs(y) < 2.4) & (z < 1), "lamp_amber")
    return lights(m, (0, 0))


MODELS = {"vx_bg_darts": darts, "vx_bg_oche": oche, "vx_bg_dart_0": lambda: dart("blue", "ca_sky"), "vx_bg_dart_1": lambda: dart("war_red", "red_dark"),
          "vx_bg_wrestle": wrestle, "vx_bg_pin": pin}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
