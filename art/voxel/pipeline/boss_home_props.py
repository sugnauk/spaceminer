"""What stands or drifts round the outlaws' homes (godot/src/careers/strongholds.gd,
godot/src/onfoot/home_folk.gd): Sanna Kroll's road signs, the pump that takes their
place, and ships the Glass Marshal has shot.

    python3 boss_home_props.py [name ...]     then import in Godot

  sign_0 .. 3   road markers, their boards wrenched round to point the wrong way
  sign_ok       one that was put right, with a pump on its board
  pump          a fuel pump under a small roof
  buoy, _ok     a lamp to steer by: Greenwing's false one, and a true one
  holed_0, 1    a freighter with one clean hole right through her
"""
import json
import math
import sys

import numpy as np

import scene3d as s3
from giant_ray import Fine

V = s3.voxlib
POSTS = [[(0, 34, "atlas_green", 18), (0, 24, "ochre", 162)], [(5, 31, "atlas_green", 200)], [(-4, 36, "blue2", 150), (0, 27, "red2", 20), (0, 18, "atlas_green", 215)], [(8, 26, "ochre", 30), (0, 17, "blue2", 170)]]
MATS = ("atlas_green", "blue2", "red2", "ochre")


def board(m, c, yaw, col, tip=6.0, tilt=0.0):
    """An arrow board: a plank with a point, white lines on it."""
    X, Y, Z = m._grid()
    a = math.radians(yaw)
    u, v = (X - c[0]) * math.cos(a) + (Y - c[1]) * math.sin(a), -(X - c[0]) * math.sin(a) + (Y - c[1]) * math.cos(a)
    w = Z - c[2] - u * tilt
    on = np.broadcast_to((np.abs(v) < 1.0) & (u > -7) & (np.abs(w) < np.where(u < 13, 3.6, 3.6 * (1 - (u - 13) / tip))) & (u < 13 + tip), m.g.shape)
    m.fill(on, col)
    m.fill(on & (np.abs(w) < 0.8) & (u > -4) & (u < 12) & ((u % 5) < 3.6), "helix_white")


def sign(k):
    m = Fine(52, 52, 44, 0.75)
    lean = (3, -5, 2, 6)[k]
    m.bar((0, 0, 0), (lean, 0, 38), 1.6, "wood_warm2")
    for a in range(5):
        m.bar((3 * math.cos(a * 1.3), 3 * math.sin(a * 1.3), 0), (2.4 * math.cos(a * 1.3), 2.4 * math.sin(a * 1.3), 2.2), 2.0, ("rock2", "rock1", "rock2")[a % 3])
    for i, (tilt, z, col, yaw) in enumerate(POSTS[k]):
        board(m, (lean * z / 38, -1.6, z), yaw, col, tilt=tilt / 30.0)
        m.bar((lean * z / 38, -3, z + 1), (lean * z / 38, 1, z + 1), 0.7, "steel2")
    return m


def sign_ok():
    m = Fine(34, 12, 38, 0.75)
    for x in (-10, 10):
        m.bar((x, 0, 0), (x, 0, 33), 1.2, "steel2")
    m.box(-15, -1.2, 18, 15, 1.2, 34, "helix_white")
    m.box(-14, -2, 19, 14, -1, 33, "atlas_green")
    m.box(-10.5, -2.8, 20.4, -4, -1.8, 31, "helix_white")        # a pump
    m.box(-9, -3.6, 26, -5.5, -2.6, 29.4, "atlas_green")
    m.bar((-3.4, -2.4, 29.6), (-1.2, -2.4, 27), 0.7, "helix_white")
    m.bar((-1.2, -2.4, 27), (-1.2, -2.4, 22.4), 0.7, "helix_white")
    m.box(1.6, -2.8, 25, 6.6, -1.8, 27, "helix_white")           # and an arrow, the right way
    for k in range(6):
        m.box(6.6 + k * .75, -2.8, 22.3 + k * .62, 7.4 + k * .75, -1.8, 29.7 - k * .62, "helix_white")
    m.box(-15, -2, 34, 15, 2, 35.4, "steel2")
    m.box(-12, -2.6, 35.2, 12, 1, 36.4, "lamp_amber")
    return m


def pump():
    m = Fine(44, 34, 54, 0.75)
    m.box(-20, -11, 0, 20, 11, 2.6, "steel2")
    m.box(-20, -11, 1.4, 20, -10, 2.7, "hazard")
    for sd in (-1, 1):
        m.bar((sd * 17, 6, 2), (sd * 17, 6, 44), 1.4, "gunmetal2")
        x = sd * 7.5
        m.box(x - 5, -4, 2.6, x + 5, 4, 24, "atlas_green" if sd < 0 else "red2")
        m.box(x - 5.6, -4.6, 22, x + 5.6, 4.6, 24.4, "steel2")
        m.box(x - 3.6, -4.8, 15, x + 3.6, -3.6, 20.6, "gunmetal2")
        m.box(x - 2.8, -5.2, 16, x + 2.8, -4.4, 19.6, "lamp_amber")
        m.box(x - 3.6, -4.6, 5, x + 3.6, -3.6, 12, "helix_white")
        P = [(x + sd * 5, 0, 18), (x + sd * 8.4, -3, 11), (x + sd * 8, -4, 6), (x + sd * 6.4, -3, 13)]     # its hose
        for a, b in zip(P, P[1:]):
            m.bar(a, b, 0.9, "gunmetal2")
        m.box(x + sd * 5.2 - 1, -4, 13, x + sd * 5.2 + 1.2, -1.6, 17, "steel2")
    m.box(-21, -13, 44, 21, 13, 46.6, "helix_white")
    m.box(-21.6, -13.6, 44.6, 21.6, -12.4, 48, "atlas_green")
    m.box(-21.6, 12.4, 44.6, 21.6, 13.6, 48, "atlas_green")
    for x in (-12, 0, 12):
        m.box(x - 3, -9, 43, x + 3, -6, 44.2, "lamp_amber")
    return m


def buoy(true):
    """A lamp to steer by, on a drum with three legs: Greenwing's, patched up out of scrap, or the settlers' own."""
    m = Fine(34, 34, 48, 0.75)
    skin, glow = (("helix_white", "red2"), "lamp_amber") if true else (("rust2", "gunmetal2"), "green_glow")
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill(np.broadcast_to((r < 9.5) & (np.abs(Z - 13) < 8), m.g.shape), skin[0])
    m.fill(np.broadcast_to((r < 10) & (np.abs(Z - 13) < 2.4), m.g.shape), skin[1])
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        m.bar((8 * math.cos(a), 8 * math.sin(a), 8), (15 * math.cos(a), 15 * math.sin(a), 2), 1.5, "steel2")
        m.bar((7 * math.cos(a), 7 * math.sin(a), 21), (4 * math.cos(a), 4 * math.sin(a), 32), 1.0, "steel2")
    m.fill(np.broadcast_to((r < 6) & (np.abs(Z - 36) < 5), m.g.shape), glow)
    m.fill(np.broadcast_to((r < 7.4) & (np.abs(Z - 31) < 1.2), m.g.shape), "steel2")
    m.fill(np.broadcast_to((r < 7.6 - (Z - 41) * 1.4) & (Z > 41) & (Z < 46), m.g.shape), skin[1])
    return m


def holed(k):
    """A ship of the game, dead: her lights out, and a hole you could look through from side to side."""
    name, at, r, yaw = (("vx_ship_mule", (0.56, 0.5), 9.0, 58), ("vx_ship_packhorse", (0.44, 0.5), 10.0, 118))[k]
    man = json.load(open(V.os.path.join(V.OUT, name + ".json")))
    g = s3.model(name).astype(np.uint8)
    f = man["fine"]
    m = Fine(g.shape[0] * f, g.shape[1] * f, g.shape[2] * f, f)
    m.g[:] = g[: m.g.shape[0], : m.g.shape[1], : m.g.shape[2]]
    X, Y, Z = m._grid()
    a = math.radians(yaw)
    w, h = g.shape[0] * f, g.shape[2] * f
    top = np.nonzero(m.g.any(axis=(0, 1)))[0][-1] * f
    d = np.array((math.cos(a) * .35, math.sin(a) * .35, -1.0))          # down through her at a slant: you see it from above
    d /= np.linalg.norm(d)
    p = np.array(((at[0] - 0.5) * w, 0.0, top))
    q = [X - p[0], Y - p[1], Z - p[2]]
    t = sum(a_ * b_ for a_, b_ in zip(q, d))
    rad = np.sqrt(sum((a_ - t * b_) ** 2 for a_, b_ in zip(q, d)))
    rad = np.broadcast_to(rad, m.g.shape)
    solid = m.g > 0
    m.g[solid & (rad < r + 1.8)] = V.M["st_haze"]                       # the edge ran like glass
    m.g[solid & (rad < r + 0.9)] = V.M["heat_blue"]
    m.g[rad < r] = 0
    return m


PARTS = {"buoy": lambda: buoy(False), "buoy_ok": lambda: buoy(True), "sign_ok": sign_ok, "pump": pump, "holed_0": lambda: holed(0), "holed_1": lambda: holed(1)}
PARTS.update({"sign_%d" % k: (lambda k=k: sign(k)) for k in range(4)})


def main():
    for n, make in PARTS.items():
        if sys.argv[1:] and n not in sys.argv[1:]:
            continue
        m = make()
        m.soft, m.under = False, None
        m.extra["true_shade"] = True
        m.export("vx_hm_" + n, blend=False, preview=False)
        print("built", n, m.g.shape, flush=True)


if __name__ == "__main__":
    main()
