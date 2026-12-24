"""Towed freight (godot/src/careers/freight.gd): the containers that swing
behind a hauler and the yard they wait at. Run from the repo root:

    python3 art/voxel/pipeline/freight.py [dry cold tank ore frame yard]

vx_fr_box_<kind>   a container, coupler at both ends, nose along +x: dry (ribbed
                   steel), cold (white, with its cooling plant), tank (a tank in
                   a frame), ore (an open hopper), frame (machinery, strapped)
vx_fr_yard         the slip they wait in: a lit truss with four berths
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from orbital import bars, box, fbm, lamp, model, rod, wear  # noqa: E402

L, W, H = 28, 12, 11          # half a container's size
MID = 14


def start():
    m, p = model(76, 34, 34)
    return m, p


def posts(m, p, mat="steel"):
    """Uprights for a container with no walls of its own."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.fill(rod(p, (sx * (L - 1), sy * (W - 1), MID - H + 1), (sx * (L - 1), sy * (W - 1), MID + H - 1), 1.1), mat)


def ends(m, p, seed, col="orange"):
    """Corner castings, the tow bars and lamps every container has."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                m.fill(box(p, (sx * (L - 1), sy * (W - 1), MID + sz * (H - 1)), (2.2, 2.2, 2.2), 0.6), "steel2")
            m.fill(rod(p, (sx * L, sy * 7, MID - 4), (sx * (L + 6), 0, MID - 4), 1.1), "steel")
        m.fill(box(p, (sx * (L + 6), 0, MID - 4), (1.8, 2.6, 2.6), 0.8), col)
    for sy in (-1, 1):
        lamp(m, p, (-L + 1, sy * (W - 1), MID + H + 0.6), True, "lamp_red", r=1.2)
        lamp(m, p, (L - 1, sy * (W - 1), MID + H + 0.6), True, "lamp_amber", r=1.2)
    wear(m, p, seed)


def dry():
    m, p = start()
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    s = box(p, (0, 0, MID), (L, W, H), 0.8)
    m.fill(s, "blue2")
    rib = np.abs((x + 60) % 4 - 2) < 1.0
    m.carve(s & rib & ((np.abs(y) > W - 1) | (z > MID + H - 1)) & (np.abs(x) < L - 3))
    m.fill(s & rib & (np.abs(y) <= W - 1) & (z <= MID + H - 1), "blue")
    top = z > MID + H - 2.2
    m.fill(s & top & (np.abs(x + 9) < 7) & (np.abs(y) < 7) & (m.g != 0), "white2")
    m.fill(s & top & (np.abs(x + 9) < 5) & (np.abs(y) < 1.2) & (m.g != 0), "orange")
    m.fill(s & (np.abs(x) > L - 2.4), "steel2")
    m.fill(rod(p, (-L - 0.6, -4, 6), (-L - 0.6, -4, 22), 0.8) | rod(p, (-L - 0.6, 4, 6), (-L - 0.6, 4, 22), 0.8), "bare_metal")
    ends(m, p, 3)
    return m


def cold():
    m, p = start()
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    s = box(p, (-3, 0, MID), (L - 3, W, H), 1.6)
    m.fill(s, "white")
    m.fill(s & (np.abs((x + 60) % 11 - 5.5) > 5.0), "white2")
    m.fill(s & (np.abs(z - MID) < 1.6), "helix_cyan" if "helix_cyan" in V.M else "blue")
    plant = box(p, (L - 4, 0, MID), (4, W - 1, H - 1), 0.8)
    m.fill(plant, "gunmetal")
    for sy in (-5, 5):
        d = np.hypot(x - (L - 4), y - sy)
        m.carve((d < 3.2) & (z > MID + H - 3))
        m.fill((d < 3.2) & (np.abs(z - (MID + H - 3.2)) < 0.8), "soot")
        m.fill((d < 3.2) & (np.abs(z - (MID + H - 2.4)) < 0.7) & ((np.abs(x - (L - 4)) < 0.6) | (np.abs(y - sy) < 0.6)), "steel")
    m.fill(box(p, (-10, 0, MID + H), (8, 3, 0.9), 0.4), "radiator")
    for k in range(3):
        m.fill(rod(p, (14, -9 + k * 2.2, MID + H + 0.3), (L - 7, -9 + k * 2.2, MID + H + 0.3), 0.7), "copper")
    ends(m, p, 4, "jet_blue")
    return m


def tank():
    m, p = start()
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    r = np.hypot(y, z - MID)
    prof = 10.6 * np.sqrt(np.clip(1 - (np.maximum(np.abs(x) - 17, 0) / 8) ** 2, 0, 1))
    s = (r <= prof) & (np.abs(x) < 25)
    m.fill(s, "bare_metal")
    m.fill(s & (np.abs(np.abs(x) - 11) < 1.0), "steel2")
    m.fill(s & (np.abs(x) < 4), "opt_yellow2")
    m.fill(s & (np.abs(x) < 4) & ((y + x + 60) % 6 < 2.4), "hazard_k")
    m.fill(box(p, (0, 0, MID + 11), (3, 3, 1.6)), "war_red")
    m.fill(rod(p, (-17, 0, MID + 11.4), (17, 0, MID + 11.4), 0.8), "copper")
    for sy in (-1, 1):
        for sz in (-1, 1):
            m.fill(rod(p, (-L, sy * (W - 1), MID + sz * (H - 1)), (L, sy * (W - 1), MID + sz * (H - 1)), 1.3), "atlas_green")
        for k in (-L, -9, 9, L):
            m.fill(rod(p, (k, sy * (W - 1), MID - H + 1), (k, sy * (W - 1), MID + H - 1), 1.1), "atlas_green2")
    for k in (-L, L):
        for sz in (-1, 1):
            m.fill(rod(p, (k, 1 - W, MID + sz * (H - 1)), (k, W - 1, MID + sz * (H - 1)), 1.1), "atlas_green2")
    ends(m, p, 5)
    return m


def ore():
    m, p = start()
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    lean = 0.28 * (z - MID - H)
    s = (np.abs(x) < L + lean * 0.7) & (np.abs(y) < W + lean) & (np.abs(z - MID) < H - 1)
    m.fill(s, "rust")
    m.fill(s & (np.abs((x + 60) % 9 - 4.5) > 3.4), "opt_iron")
    m.carve((np.abs(x) < L - 2 + lean * 0.7) & (np.abs(y) < W - 2 + lean) & (z > MID - H + 4))
    heap = MID + 3.5 + 6 * fbm(np.stack([x, y, 0 * z], -1) / 5 + 9, 61, 2) - 0.02 * y ** 2
    ore_ = (np.abs(x) < L - 2 + lean * 0.7) & (np.abs(y) < W - 2 + lean) & (z > MID - H + 3) & (z < heap)
    n = fbm(p / 2.4 + 5, 62, 1)
    m.fill(ore_, "rock2")
    m.fill(ore_ & (n > 0.5), "rock3")
    m.fill(ore_ & (n > 0.68), "corv_gold")
    m.fill((np.abs(z - (MID + H - 1.6)) < 1.0) & (np.abs(x) < L) & (np.abs(y) < W) & ((np.abs(x) > L - 2.5) | (np.abs(y) > W - 2.5)), "opt_yellow2")
    for k in (-10, 10):
        m.fill(rod(p, (k, 1 - W, MID + H - 1), (k, W - 1, MID + H - 1), 1.0), "steel")
    posts(m, p)
    ends(m, p, 6)
    return m


def frame():
    m, p = start()
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    m.fill(box(p, (0, 0, MID - H + 1), (L, W, 1.8), 0.6), "gunmetal2")
    m.fill((np.abs(z - (MID - H + 2.4)) < 0.8) & (np.abs(x) < L - 2) & (np.abs(y) < W - 1) & ((x + 60) % 6 < 1.2), "steel2")
    r = np.hypot(y, z - MID + 1)
    m.fill((r < 8.4) & (x > -2) & (x < 19), "opt_iron")
    m.fill((r < 9.2) & (np.abs((x + 60) % 7 - 3) < 1.0) & (x > -2) & (x < 19), "brass")
    m.fill((r < 5) & (x >= 19) & (x < 24), "gunmetal")
    m.fill((r < 3) & (x >= 22) & (x < 24.6), "jet_blue")
    m.fill(box(p, (-15, -4, MID - 3), (7, 6, 5.5)), "orange")
    m.fill(box(p, (-15, -4, MID + 3), (5, 4, 1.2)), "gunmetal")
    m.fill(box(p, (-14, 7, MID - 5), (5, 3.4, 3.4)), "white2")
    for k in (-20, -9, 4, 14):
        a = np.maximum(np.abs(y) / (W - 0.5), 0)
        arc = MID - 1 + 10.5 * np.sqrt(np.clip(1 - a ** 2, 0, 1))
        m.fill((np.abs(x - k) < 0.8) & (np.abs(z - arc) < 0.9) & (np.abs(y) < W), "hazard")
    posts(m, p)
    ends(m, p, 7)
    return m


def yard():
    """Four slips on one spine, seen from above; the train is pulled out along +x."""
    m, p = model(230, 170, 34)
    bars(m, p, (-96, -78, 12), (-96, 78, 12), 6.0, 13, "steel", 1.3)
    for y in (-66, -22, 22, 66):
        bars(m, p, (-90, y, 12), (100, y, 12), 3.4, 15, "radiator", 1.0)
        m.fill(box(p, (100, y, 12), (4, 6, 6)), "orange")
        for k in range(6):
            lamp(m, p, (-70 + k * 30, y, 18), True, "lamp_amber" if k % 2 else "lamp_white" if "lamp_white" in V.M else "lamp_amber", r=1.5)
        m.fill(box(p, (-72, y, 14), (6, 7, 5)), "gunmetal")
        m.fill(box(p, (-72, y, 19.4), (4, 5, 1)), "hazard")
    m.fill(box(p, (-99, 0, 17), (11, 20, 11), 2), "white2")
    m.fill(box(p, (-88, 0, 21), (1.2, 15, 3)), "glass")
    m.fill(box(p, (-99, 0, 28.5), (7, 14, 1.2)), "gunmetal")
    for y in (-46, 46):
        m.fill(box(p, (-99, y, 16), (8, 9, 7), 1.4), "blue2")
        m.fill(box(p, (-99, y, 23.4), (5, 6, 1)), "steel2")
    m.fill(rod(p, (-102, 10, 28), (-102, 10, 33), 0.9), "steel")
    lamp(m, p, (-102, 10, 32.4), True, "lamp_red", r=1.3)
    wear(m, p, 8)
    return m


MODELS = {"vx_fr_box_" + f.__name__: f for f in (dry, cold, tank, ore, frame)}
MODELS["vx_fr_yard"] = yard


def main():
    for n in [a for a in sys.argv[1:] if not a.startswith("--")] or list(MODELS):
        n = n if n in MODELS else ("vx_fr_yard" if n == "yard" else "vx_fr_box_" + n)
        m = MODELS[n]()
        man = m.export(n)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
