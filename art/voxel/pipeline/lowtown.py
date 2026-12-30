"""Lowtown's two landmarks (godot/src/planets/city_lowtown.gd).

    vx_ltn_kettle     the Kettle: the great soup pot of the Bends on its brick
                     hearth, with the cook's steps, ladle and hoist
    vx_ltn_lung       an air tank of the Lungs: moss under glass, a fan on top
    vx_ltn_moss       a bed of the moss that goes into them
    vx_ltn_moss_v2

    python3 art/voxel/pipeline/lowtown.py [name ...]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402

BRICKS = ("rust2", "rusty", "bark", "rust2", "rust_streak")


def _bricks(m, on, z0, z1, seed=3):
    """Courses of brick on a round body: every brick its own shade, dark joints."""
    X, Y, Z = m._grid()
    a = np.arctan2(Y, X)
    rng = np.random.default_rng(seed)
    course = np.floor((Z - z0) / 3.0).astype(int)
    k = np.floor((a + np.pi) / (2 * np.pi) * 56 + (course % 2) * 0.5).astype(int) % 56
    shade = rng.integers(0, len(BRICKS), (40, 56))
    body = on & (Z >= z0) & (Z < z1)
    pick = shade[np.broadcast_to(np.clip(course, 0, 39), k.shape), k]
    for i, b in enumerate(BRICKS):
        m.fill(body & (pick == i), b)
    m.fill(body & (((Z - z0) % 3.0) < 0.5), "soot", only_solid=True)


def kettle():
    m = V.Model(92, 88, 62)
    X, Y, Z = m._grid()
    R = np.hypot(X, Y)
    m.fill((R < 40) & (Z < 1.5), "opt_iron2")                                  # a slab, and the hearth
    _bricks(m, (R < 36) & (R > 18), 1.5, 15)
    m.fill((R < 36.6) & (R > 20) & (Z >= 15) & (Z < 16.5), "rock2")
    m.fill((R <= 18) & (Z >= 1.5) & (Z < 9), "furnace")
    for ang in (-150, -122, -90, -58, -30):                                    # fire doors, embers behind bars
        u = np.radians(ang)
        c, s = np.cos(u), np.sin(u)
        side = np.abs(-X * s + Y * c)
        out = X * c + Y * s
        arch = (out > 26) & (side < 5) & (Z >= 3) & (Z < 9 + np.sqrt(np.clip(25 - side ** 2, 0, None)) * 0.6)
        m.fill(arch, 0)
        m.fill(arch & (out < 32) & (Z < 6.5), "fire_orange")
        m.fill(arch & (out < 31) & (Z >= 6.5), "fire_deep")
        m.fill(arch & (out > 33) & (out < 34.2) & ((side % 2.5) < 0.7), "opt_iron2")
    # the pot: a round belly, brass bands with rivets, a rolled lip
    belly = 33.5 - 11.0 * np.clip((30 - Z) / 16.0, 0, 1) ** 2 - 4.0 * np.clip((Z - 36) / 12.0, 0, 1) ** 2
    pot = (R < belly) & (Z >= 14) & (Z < 47)
    m.fill(pot, "copper")
    m.fill(pot & (((np.degrees(np.arctan2(Y, X)) + 180) % 30) < 1.1) & (R > belly - 0.7), "rust2")
    for z in (22, 39):
        m.fill((R < belly + 0.9) & (R > belly - 2) & (np.abs(Z - z) < 1.3), "brass")
        for i in range(36):
            t = np.radians(i * 10)
            r = float(33.5 - 11.0 * np.clip((30 - z) / 16.0, 0, 1) ** 2 - 4.0 * np.clip((z - 36) / 12.0, 0, 1) ** 2) + 1.0
            m.dot(r * np.cos(t), r * np.sin(t), z, "gold", 0.7)
    m.fill((R < 32) & (R > 27) & (Z >= 45) & (Z < 48.5), "brass")
    m.fill((R < 28) & (Z >= 42) & (Z < 50), 0)
    # the soup, with a lazy swirl of oil and plenty in it
    n = V.noise3((m.sx, m.sy, 1), 9, 5)[:, :, :1]
    sw = np.sin(np.arctan2(Y, X) * 2 + R * 0.35 + n * 5)
    soup = (R < 28) & (Z >= 40) & (Z < 44)
    m.fill(soup, "opt_yellow2")
    m.fill(soup & (sw > 0.35), "opt_yellow")
    m.fill(soup & (sw < -0.75), "rust")
    rng = np.random.default_rng(12)
    for i in range(46):
        r, t = 25 * np.sqrt(rng.random()), rng.random() * 6.28
        x, y = r * np.cos(t), r * np.sin(t)
        what = i % 5
        if what == 0:
            m.ellipsoid((x, y, 44), (2.6, 2.0, 1.4), "ivory")                  # dumplings
            m.dot(x, y, 45.3, "ivory2", 0.7)
        elif what == 1:
            m.fill((np.hypot(X - x, Y - y) < 1.9) & (Z >= 43.5) & (Z < 44.7), "rust")      # carrot
            m.dot(x, y, 44.6, "orange", 0.9)
        elif what == 2:
            m.bar((x - 1.6, y, 44.2), (x + 1.6, y + 1.2, 44.4), 0.6, "leaf3")  # spring onion
        elif what == 3:
            m.ellipsoid((x, y, 44), (2.2, 2.2, 1.0), "wood_warm2")             # mushroom
            m.dot(x, y, 44.9, "wood_warm", 1.0)
        else:
            m.dot(x, y, 44.2, "leaf2", 1.0)
    # the cook's stand on the west side: posts, boards, rail and ladder
    for x, y in ((-44, -14), (-44, 12), (-35, -15), (-35, 13)):
        m.box(x, y, 0, x + 1.8, y + 1.8, 37 if x > -40 else 46, "bark")
    m.box(-45, -15, 35, -31, 15, 36.5, "wood_warm2")
    for y in range(-15, 15, 3):
        m.box(-45, y, 36.5, -31, y + 2.5, 37, "wood_warm")
    m.box(-45, -14, 45, -43.8, 14, 46, "wood_warm")
    m.box(-45, -14, 41, -43.8, 14, 41.8, "bark")
    for z in range(3, 36, 4):
        m.box(-44, -17, z, -35, -16, z + 1, "wood_warm")
    for x in (-45, -35):
        m.box(x, -17.4, 0, x + 1.4, -15.8, 42, "wood_warm2")
    m.bar((-30, 2, 47), (-2, -4, 43), 0.9, "steel")                            # the ladle, left in the pot
    m.ellipsoid((-1, -4, 43.6), (4.2, 3.8, 1.8), "steel")
    m.bar((-41, 4, 53), (-30, 2, 47), 1.0, "wood_warm2")
    # a gantry over the pot with a lamp and a net of dumplings
    m.bar((36, 26, 0), (36, 26, 60), 1.4, "opt_iron")
    m.bar((-36, 26, 0), (-36, 26, 60), 1.4, "opt_iron")
    m.bar((-37, 26, 59), (37, 26, 59), 1.4, "opt_iron")
    for x, c in ((-24, "neon_amber2"), (-8, "neon_pink2"), (8, "neon_amber2"), (24, "neon_pink2")):      # paper lanterns
        m.bar((x, 26, 55), (x, 26, 58), 0.4, "dark")
        m.ellipsoid((x, 26, 51.5), (3.4, 3.4, 4), c)
        m.fill((np.hypot(X - x, Y - 26) < 2.2) & ((np.abs(Z - 55.4) < 0.6) | (np.abs(Z - 47.6) < 0.6)), "dark")
    # the flue up the back
    m.bar((22, 34, 8), (22, 34, 54), 4.0, "opt_iron")
    for z in (18, 32, 46):
        m.fill((np.hypot(X - 22, Y - 34) < 4.8) & (np.abs(Z - z) < 0.9), "brass")
    m.fill((np.hypot(X - 22, Y - 34) < 2.8) & (Z > 50), 0)
    for x, y in ((38, -18), (41, -11), (39, -4)):                              # logs, a crate of greens
        m.bar((x - 5, y, 2.6), (x + 3, y, 2.6), 2.4, "bark")
        m.fill((np.abs(X - (x + 3.2)) < 0.5) & (np.hypot(Y - y, Z - 2.6) < 1.8), "wood_warm")
    return m


def lung():
    m = V.Model(42, 42, 70)
    X, Y, Z = m._grid()
    R = np.hypot(X, Y)
    a = np.degrees(np.arctan2(Y, X)) + 180
    m.fill((R < 20) & (Z < 3), "gunmetal")
    m.fill((R < 18.5) & (Z >= 3) & (Z < 11), "steel2")
    m.fill((R < 19) & (R > 15) & (Z >= 10) & (Z < 12), "brass")
    n = V.noise3((m.sx, m.sy, m.sz), 7, 9)
    # moss under glass: a lit column, greener where it grows thick
    core = (R < 16.2) & (Z >= 12) & (Z < 46)
    m.fill(core, "leaf1")
    m.fill(core & (n > 0.52), "leaf3")
    m.fill(core & (n > 0.68), "ter_tip")
    m.fill(core & (n < 0.33), "green_glow_dim")
    m.fill(core & (n < 0.2), "green_glow")
    rib = (R < 17.6) & (R > 15) & (Z >= 12) & (Z < 46)
    m.fill(rib & ((a % 45) < 5), "steel")
    m.fill(rib & (np.abs(Z - 29) < 1.1), "steel")
    m.fill((R < 19) & (R > 12) & (Z >= 45) & (Z < 48), "brass")
    m.fill((R < 18 - np.clip(Z - 50, 0, 9) * 0.6) & (Z >= 47) & (Z < 58), "steel2")
    m.fill((R < 18.4 - np.clip(Z - 50, 0, 9) * 0.6) & (R > 11) & (Z >= 48) & (Z < 58) & ((a % 30) < 3), "steel")
    m.fill((R < 13) & (Z >= 57) & (Z < 62), "gunmetal")                         # the fan in its ring
    m.fill((R < 11) & (Z >= 58) & (Z < 62), 0)
    m.fill((R < 11) & (Z >= 57) & (Z < 58), "teal_glow_dim")
    m.fill((R < 10.6) & (Z >= 58.5) & (Z < 60.5) & (((a + R * 3) % 60) < 26), "radiator")
    m.fill((R < 2.8) & (Z >= 57) & (Z < 62), "brass")
    m.bar((17, -6, 6), (20, -6, 6), 1.8, "pipe")                                # valves, a gauge, a lamp
    m.box(-5, -20, 4, 5, -17, 10.5, "gunmetal2")
    m.box(-4, -20.5, 5, 0, -19.8, 9, "green_glow")
    m.fill((np.hypot(X - 2.8, Z - 7.2) < 1.7) & (np.abs(Y + 20) < 0.7), "white2")
    m.bar((-17, 4, 3), (-17, 4, 50), 1.4, "copper")
    m.bar((16, 9, 3), (16, 9, 50), 1.4, "copper")
    return m


def moss(k):
    m = V.Model(46, 24, 20)
    X, Y, Z = m._grid()
    m.block(-21, -9.5, 0, 21, 9.5, 6, "gunmetal", 1.5)
    m.block(-20, -8.5, 5, 20, 8.5, 6.5, "ter_soil", 1)
    m.box(-21.4, -10, 3.2, 21.4, -9.3, 4.4, "teal_glow_dim")
    rng = np.random.default_rng(70 + k)
    n = V.noise3((m.sx, m.sy, 1), 6, 30 + k)
    lumps = np.zeros((m.sx, m.sy, 1))
    for _ in range(11):
        x, y = rng.uniform(-16, 16), rng.uniform(-5.5, 5.5)
        r, h = rng.uniform(4, 7), rng.uniform(3, 6.5)
        lumps = np.maximum(lumps, h * np.sqrt(np.clip(1 - ((X[:, :, :1] - x) ** 2 + (Y[:, :, :1] - y) ** 2) / r ** 2, 0, None)))
    on = (np.abs(X) < 19.6) & (np.abs(Y) < 8) & (Z >= 6) & (Z < 6.6 + lumps + n)
    m.fill(on, "pine1")
    m.fill(on & (n > 0.45), "leaf2")
    m.fill(on & (n > 0.62), "leaf1")
    m.fill(on & (n < 0.3), "pine2")
    for _ in range(7):                                                         # small pale caps, a few alight
        x, y = rng.uniform(-17, 17), rng.uniform(-7, 5)
        i, j = int((x + m.sx * m.f / 2) / m.f), int((y + m.sy * m.f / 2) / m.f)
        z = 6.6 + float(lumps[i, j, 0])
        m.bar((x, y, z), (x, y, z + 3), 0.6, "ivory2")
        m.ellipsoid((x, y, z + 3.4), (1.9, 1.9, 1.2), ("ivory", "teal_glow", "ivory")[int(rng.integers(3))])
    for x in (-20, 20):                                                        # the mist pipe over it
        m.bar((x, 7, 6), (x, 7, 14), 0.7, "copper")
    m.bar((-20, 7, 14), (20, 7, 14), 0.7, "copper")
    for x in range(-15, 16, 6):
        m.dot(x, 6.4, 13.4, "brass", 0.9)
    return m


MODELS = {"vx_ltn_kettle": kettle, "vx_ltn_lung": lung, "vx_ltn_moss": lambda: moss(0), "vx_ltn_moss_v2": lambda: moss(1)}


def main():
    want = sys.argv[1:]
    for n in MODELS:
        if not want or n in want:
            m = MODELS[n]()
            if n == "vx_ltn_kettle":                       # it never turns: keep only what the camera sees
                V.export_cut(m, n, cuts=7, only_seen=True)
            else:
                V.save(m, n)
            print("built", n)


if __name__ == "__main__":
    main()
