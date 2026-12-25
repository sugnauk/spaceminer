"""Galaxy at Large: SERVICE ROBOTS (stations/service_bots.gd): the staff of
your base and the visitors to its museum. People-sized, on wheels, tracks or a
hover skirt, so they roll and need no steps.

Run from the repo root:
    python3 art/voxel/pipeline/service_bots.py [names...] [--fast]

World voxels at twice the detail (finer.py), facing +x. Each kind is two
models, so its head can turn on its own:

  vx_sb_<kind>        the body, standing on its middle
  vx_sb_<kind>_w      the body at work, arms out (kinds that work)
  vx_sb_<kind>_head   the head; manifest "neck": how high it sits, voxels

ambrose   the museum's curator: a dark tail coat, brass collar, a monocle
smith     the ship workshop's engineer: tracks, a welding mask, one big arm
grower    the garden's: a green can with a rose, a leaf on its head
clerk     the hire hall's desk: a waistcoat and a paper-strip printer
porter    visitor: a freight loader on its day off, with a cap
lamp      visitor: thin and tall with a lamp for a head
dome      visitor: a barrel with a glass dome
box       visitor: small, a crate with a screen for a face
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402

K = finer.K


def body(h=24):
    m = finer.Model(28, 24, h)
    X, Y = K.xy(m)
    return m, X, Y, np.hypot(X, Y)


def skirt(m, r, z, dark="gunmetal", rim="steel"):
    """A hover base with a line of light under it."""
    X, Y = K.xy(m)
    d = np.hypot(X, Y)
    m.col(d < r - 1, 0, 0.5, "cyan")
    m.col(d < r, 0.5, z, dark)
    m.col((d < r + 0.5), z - 0.5, z, rim)


def tracks(m, w, L, h=4.5, dark="umbra_black"):
    X, Y, Z = m._grid()
    for s in (-1, 1):
        q = np.hypot(np.maximum(np.abs(X) - L, 0), Z - h / 2)
        t = np.abs(Y - s * w)
        m.fill((q < h / 2) & (t < 1.6), dark)
        m.fill((q < h / 2) & (q > h / 2 - 0.6) & (t < 1.6) & (np.floor(X) % 2 < 1), "gunmetal2")
        for x in (-L, 0, L):
            m.fill((np.hypot(X - x, Z - h / 2) < 1.2) & (t < 1.9), "steel")


def arm(m, s, sh, el, ha, mat, joint="steel", r=1.1):
    """Shoulder, elbow, hand; s: -1 right, 1 left."""
    f = [(p[0], p[1] * s, p[2]) for p in (sh, el, ha)]
    m.bar(f[0], f[1], r, mat)
    m.bar(f[1], f[2], r * 0.85, mat)
    m.dot(*f[0], joint, r * 1.25)
    m.dot(*f[1], joint, r * 1.05)
    m.dot(*f[2], joint, r * 1.05)


def eyes(m, x, z, gap, mat="cyan", r=0.8, two=True):
    for y in ((-gap, gap) if two else (0,)):
        m.box(x - 0.5, y - r, z - r, x + 0.5, y + r, z + r, mat)


# ------------------------------------------------------------------ the staff


def ambrose(work=False):
    m, X, Y, d = body(24)
    skirt(m, 5, 2, "umbra_black", "brass")
    for i in range(20):                                  # the coat, narrow at the waist
        z = 2 + i * 0.5
        r = 4.6 - 1.5 * np.sin(min(1, i / 13.0) * 1.57) + (0.9 if i > 15 else 0)
        m.col(np.hypot(X / 0.9, Y) < r, z, z + 0.5, "corv_navy")
    for i in range(14):                                  # the shirt front, and its buttons
        z = 12 + i * 0.5
        r = 3.6 + 0.9 * np.sin(i / 13.0 * 2.6)
        on = np.hypot(X / 0.82, Y) < r
        m.col(on, z, z + 0.5, "corv_navy")
        m.col(on & (X > 1.2) & (np.abs(Y) < 0.6 + i * 0.13), z, z + 0.5, "ivory")
    for z in (13.5, 15.5):
        m.box(2.4, -0.3, z, 3.6, 0.3, z + 0.5, "brass")
    m.box(2.6, -1.2, 17.8, 4, 1.2, 18.8, "red")          # a bow tie
    m.col(d < 2.4, 19, 20, "brass")
    m.col(d < 1.4, 20, 21, "steel")
    for (x0, y0) in ((-5.5, -2.5), (-5.5, 0.5)):         # the tails
        m.box(x0, y0, 4, x0 + 2, y0 + 2, 11, "corv_navy2")
    if work:
        arm(m, 1, (0, 4.4, 17), (2.5, 6, 13.5), (6, 4.2, 15.5), "corv_navy", "brass")
        arm(m, -1, (0, 4.4, 17), (2, 6, 13), (6, 4, 13), "corv_navy", "brass")
    else:
        for s in (-1, 1):
            arm(m, s, (0, 4.4, 17), (1.5, 5.8, 13), (5, 2.2, 12.5), "corv_navy", "brass")
        m.box(5, -2.5, 11.8, 5.5, 2.5, 16, "brass")      # the catalogue
        m.box(4.5, -2, 12.2, 5, 2, 15.6, "teal_glow")
    return m


def ambrose_head():
    m = finer.Model(14, 14, 12)
    X, Y, Z = m._grid()
    q = (X / 4.2) ** 2 + (Y / 3.7) ** 2 + ((Z - 4.6) / 4.6) ** 2
    m.fill(q < 1, "ivory")
    m.fill((q < 1) & (Z > 7), "brass")                   # a bald brass crown
    m.fill((q < 1) & (np.abs(Z - 7) < 0.3), "ochre2")
    m.fill((q < 1) & (X > 2.2) & (np.abs(Z - 4.8) < 1.5) & (np.abs(Y) < 2.9), "umbra_black")
    m.box(3, 0.9, 4.2, 4.1, 2.1, 5.4, "cyan")
    m.box(3, -2.1, 4.2, 4.1, -0.9, 5.4, "cyan")
    for a in np.linspace(0, 6.28, 14):                   # the monocle and its chain
        m.dot(4.2, -1.5 + 1.9 * np.cos(a), 4.8 + 1.9 * np.sin(a), "brass", 0.45)
    m.bar((4, -3.2, 4), (2, -3.6, 0.5), 0.3, "brass")
    m.box(3.4, -1.8, 1.8, 4.2, 1.8, 2.3, "ivory2")
    return m


def smith(work=False):
    m, X, Y, d = body(26)
    tracks(m, 5.2, 4)
    m.block(-5, -4.2, 3, 5, 4.2, 7, "gunmetal", 1)
    m.block(-4.5, -5.4, 7, 4, 5.4, 17, "orange", 1.5)
    m.block(3.5, -3.6, 8, 5, 3.6, 14.5, "bark", 0.5)     # a leather apron, tools in it
    m.box(4.5, -3, 8.5, 5.5, 3, 11, "bark2")
    for y, c in ((-2.2, "steel"), (-0.4, "red"), (1.6, "steel2")):
        m.bar((5.3, y, 10), (5.3, y, 13), 0.5, c)
    m.block(-7, -3.6, 8, -4.5, 3.6, 16.5, "gunmetal2", 1)  # bottles on its back
    for y in (-2, 2):
        m.bar((-7, y, 7), (-7, y, 17), 1.5, "steel" if y < 0 else "red2")
    m.box(-4.5, -5.5, 15, 4, 5.5, 15.5, "hazard")
    m.col(d < 2.2, 17, 18.5, "gunmetal")
    if work:
        arm(m, 1, (0, 6, 15), (3, 8, 12), (8, 5, 13), "gunmetal", "steel", 1.5)
        arm(m, -1, (0, 6.2, 15), (4, 7.5, 15), (8.5, 3.4, 13.5), "orange", "steel", 1.9)
        m.bar((8.5, -3.4, 13.5), (11, -2, 12), 0.9, "steel2")
        m.dot(11.4, -1.8, 11.6, "lamp_blue", 0.8)
    else:
        arm(m, 1, (0, 6, 15), (0.5, 7.6, 10.5), (3.5, 7, 8), "gunmetal", "steel", 1.5)
        arm(m, -1, (0, 6.2, 15), (0.5, 8, 10.5), (4, 7.4, 8), "orange", "steel", 1.9)
        m.bar((4, -7.4, 8), (8, -7.4, 9.5), 0.8, "steel")   # a spanner
        m.box(7.5, -8.4, 9, 9.5, -6.4, 10.5, "steel2")
    return m


def smith_head():
    m = finer.Model(14, 14, 12)
    m.block(-3.4, -3.6, 0.5, 2.6, 3.6, 7, "orange", 1)
    m.block(1.6, -3.9, 0, 4, 3.9, 7.5, "gunmetal2", 1)     # the welding mask
    m.box(3.5, -2.6, 3.2, 4.5, 2.6, 5.4, "lamp_amber")
    m.box(3.7, -2.9, 5.4, 4.4, 2.9, 6, "steel")
    for s in (-1, 1):
        m.bar((1, s * 3.6, 5), (1, s * 4.6, 5), 1.1, "steel")
    m.box(-2, -0.6, 7, 1, 0.6, 8, "hazard")
    m.bar((-2.6, 2.4, 7), (-2.6, 2.4, 10.5), 0.3, "steel")
    m.dot(-2.6, 2.4, 10.8, "lamp_red", 0.6)
    return m


def grower(work=False):
    m, X, Y, d = body(24)
    skirt(m, 5.4, 2.5, "bark2", "atlas_green")
    m.col(d < 5.2, 2.5, 14, "atlas_green")
    m.col(d < 5.4, 5, 5.5, "brass")
    m.col(d < 5.4, 12.5, 13, "brass")
    m.col(d < 4.4, 14, 15.5, "atlas_green2")
    m.col(d < 1.6, 15.5, 17, "brass")
    m.box(4.4, -2.4, 6.5, 5.6, 2.4, 11.5, "ivory")       # the water gauge
    m.box(5, -1.8, 7, 5.8, 1.8, 9.6, "cyan")
    m.block(-7, -3, 6, -4.4, 3, 11, "wood_warm", 0.5)    # a basket behind, seedlings in it
    for y, h in ((-2, 14), (0, 15.5), (2, 13.5)):
        m.bar((-5.8, y, 11), (-5.8, y, h), 0.4, "leaf2")
        m.dot(-5.8, y, h, "leaf1", 1.1)
    hand = (8, 3.5, 12.5) if work else (4.5, 6.4, 7)
    arm(m, 1, (0, 5.2, 12.5), (2.5, 7.2, 9.5), hand, "gunmetal", "brass", 0.9)
    arm(m, -1, (0, 5.2, 12.5), (2.5, 7, 9), (6, 6, 8.5), "gunmetal", "brass", 0.9)
    if work:                                             # pouring
        m.bar((8, 3.5, 12.5), (11, 3.5, 11), 0.7, "brass")
        m.bar((11, 3.5, 11), (11.3, 3.5, 10.8), 1.3, "brass")
        for i in range(4):
            m.dot(11.3, 2.7 + i * 0.5, 9.5 - i * 1.7 % 5, "cyan", 0.4)
    return m


def grower_head():
    m = finer.Model(12, 12, 14)
    X, Y, Z = m._grid()
    q = (X / 3.7) ** 2 + (Y / 4) ** 2 + ((Z - 3) / 3.4) ** 2
    m.fill(q < 1, "ivory")
    m.fill((q < 1) & (X > 1.8) & (np.abs(Z - 3.2) < 1.3) & (np.abs(Y) < 3), "umbra_black")
    eyes(m, 3.4, 3.2, 1.5, "lamp_green", 0.7)
    m.bar((0, 0, 6), (-0.3, 0, 9), 0.4, "leaf2")          # its leaves
    for s in (-1, 1):
        m.bar((-0.3, 0, 8.6), (0.2, s * 2.8, 10.4), 1.1, "leaf1", 0.3)
    return m


def clerk(work=False):
    m, X, Y, d = body(24)
    skirt(m, 4.8, 2.5, "gunmetal", "steel")
    m.col(d < 2.2, 2.5, 7, "steel")
    m.block(-3, -4.6, 7, 3.2, 4.6, 16.5, "ivory", 1)
    m.block(-3.2, -4.8, 7, 3.4, 4.8, 13.5, "teal2", 1)   # a waistcoat
    m.box(2.8, -0.8, 7, 3.6, 0.8, 13.5, "ivory")
    for z in (8.5, 10.5, 12.5):
        m.box(3.3, -1.6, z, 3.8, -1, z + 0.5, "brass")
    m.col(d < 1.6, 16.5, 18, "steel")
    for s in (-1, 1):
        arm(m, s, (0, 5.2, 15), (1.5, 6.2, 11), (6 + (s if work else 0), 3.6, 11.5 + (1 if work and s > 0 else 0)), "ivory2", "steel", 1.0)
    return m


def clerk_head():
    m = finer.Model(12, 12, 10)
    m.block(-2.8, -4, 0.5, 2.8, 4, 6.5, "ivory", 1)
    m.box(2.2, -3.2, 1.8, 3.2, 3.2, 5.6, "umbra_black")
    eyes(m, 3, 4, 1.6, "lamp_amber", 0.7)
    m.box(2.6, -1.4, 2.2, 3.4, 1.4, 2.8, "lamp_amber")
    m.box(1.8, -4.2, 6, 4.6, 4.2, 6.6, "teal2")           # an eyeshade
    m.box(-1, -4.4, 2.5, 1, -3.8, 5, "steel")
    m.box(-1, 3.8, 2.5, 1, 4.4, 5, "steel")
    return m


# -------------------------------------------------------------- the visitors


def porter():
    m, X, Y, d = body(24)
    tracks(m, 4.6, 3.6, 4)
    m.block(-4.4, -3.4, 3, 4.4, 3.4, 6, "gunmetal", 1)
    m.block(-4, -5, 6, 3.6, 5, 15.5, "ochre", 1.5)
    m.box(-4, -5.1, 9, 3.6, 5.1, 9.5, "gunmetal")
    m.box(3.2, -3, 11, 4, 3, 13, "ivory")
    m.box(3.4, -2.4, 11.6, 4.2, 1.4, 12.2, "gunmetal")
    m.col(d < 1.8, 15.5, 17, "steel")
    arm(m, 1, (0, 5.6, 14), (0, 7, 10), (3.5, 5, 8.5), "gunmetal2", "steel", 1.2)
    arm(m, -1, (0, 5.6, 14), (0, 7, 10), (3.5, 5, 8.5), "gunmetal2", "steel", 1.2)
    m.box(3, -6, 7.4, 6, -4, 8.4, "red2")                # the leaflet
    return m


def porter_head():
    m = finer.Model(12, 12, 9)
    m.block(-3, -3.4, 0.5, 2.6, 3.4, 5.5, "ochre2", 1)
    m.box(2, -2.8, 1.8, 3, 2.8, 4.2, "umbra_black")
    eyes(m, 2.9, 3, 1.4, "cyan", 0.7)
    m.block(-3.2, -3.6, 5, 2.8, 3.6, 7, "corv_navy", 1)    # a cap
    m.box(2.4, -3, 5, 4.6, 3, 5.5, "corv_navy2")
    m.box(2.6, -0.8, 5.6, 3.2, 0.8, 6.6, "brass")
    return m


def lamp():
    m, X, Y, d = body(24)
    skirt(m, 4.6, 1.8, "umbra_violet", "brass")
    for i in range(30):
        z = 1.8 + i * 0.5
        m.col(d < 3.4 - 1.9 * np.sin(min(1.0, i / 20.0) * 1.57) + (0.08 * max(0, i - 20)), z, z + 0.5, "umbra_violet")
    m.col(d < 3, 14.5, 15.5, "brass")
    m.bar((0, 0, 15.5), (0, 0, 20), 0.6, "brass")
    for s in (-1, 1):
        arm(m, s, (0, 2.6, 14.5), (-1.5, 4, 10.5), (-3, 1.2, 8), "brass", "ivory", 0.6)   # hands behind its back
    return m


def lamp_head():
    m = finer.Model(14, 14, 10)
    X, Y = K.xy(m)
    d = np.hypot(X, Y)
    for i in range(9):
        m.col(d < 5.4 - i * 0.42, 1.5 + i * 0.5, 2 + i * 0.5, "ivory")
    m.col((d < 5.6) & (d > 4.8), 1.5, 2, "brass")
    m.col(d < 3.2, 0.5, 1.5, "lamp_amber")
    m.col(d < 0.8, 6, 7, "brass")
    m.box(3.6, -2, 2.2, 5.2, -1, 3.4, "umbra_black")
    m.box(3.6, 1, 2.2, 5.2, 2, 3.4, "umbra_black")
    return m


def dome():
    m, X, Y, d = body(20)
    skirt(m, 5.6, 2.2, "gunmetal", "steel")
    m.col(d < 5.4, 2.2, 13, "helix_white")
    for z in (4.5, 11.5):
        m.col(d < 5.6, z, z + 0.5, "red")
    a = np.arctan2(Y, X)
    m.col((d < 5.6) & (d > 5) & (np.abs(a) < 0.7), 6, 10.5, "helix_white2")
    m.box(5, -2, 7.8, 5.9, 2, 8.4, "gunmetal")
    m.box(5, -2, 6.8, 5.9, 0, 7.2, "red")
    m.col(d < 5.8, 13, 14, "steel")
    for s in (-1, 1):
        arm(m, s, (0, 5.8, 11), (1.5, 7, 8), (4.5, 6, 6.5), "steel2", "red", 0.8)
    return m


def dome_head():
    m = finer.Model(14, 14, 9)
    X, Y, Z = m._grid()
    q = np.sqrt((X / 5) ** 2 + (Y / 5) ** 2 + (Z / 5.8) ** 2)
    m.fill(q < 1, "teal2")
    m.fill((q < 1) & (np.abs(Y) < 0.4), "helix_white2")
    m.fill((q < 1.02) & (X > 2.6) & (np.abs(Z - 2.4) < 1.6) & (np.abs(Y) < 2.6), "umbra_black")
    m.fill((np.hypot(Y, Z - 2.4) < 1.2) & (X > 3) & (X < 5.2), "cyan")
    m.box(-0.5, -0.5, 5.5, 0.5, 0.5, 7, "steel")
    m.dot(0, 0, 7.3, "lamp_green", 0.6)
    return m


def box():
    m, X, Y, d = body(16)
    for x in (-3, 3):
        for s in (-1, 1):
            m.bar((x, s * 3.4, 1.6), (x, s * 4.8, 1.6), 1.6, "umbra_black")
            m.bar((x, s * 4.6, 1.6), (x, s * 5, 1.6), 0.7, "orange")
    m.block(-4.6, -3.6, 2, 4.6, 3.6, 7, "orange", 1)
    m.box(-4.7, -3.7, 4, 4.7, 3.7, 4.5, "ivory")
    m.box(4, -1.4, 4.8, 4.9, 1.4, 6.2, "gunmetal")
    m.col(d < 1.4, 7, 8.5, "steel")
    m.block(-6, -2, 4, -4.4, 2, 9, "teal2", 0.5)          # a school bag
    return m


def box_head():
    m = finer.Model(12, 12, 10)
    m.block(-2.6, -4, 0.5, 2.6, 4, 7, "ivory", 1)
    m.box(2, -3.2, 1.6, 3, 3.2, 6, "umbra_black")
    eyes(m, 2.9, 4.2, 1.5, "lamp_green", 0.8)
    m.box(2.5, -1.2, 2.4, 3.2, 1.2, 2.9, "lamp_green")
    m.bar((0, 0, 7), (0, 0, 9), 0.3, "steel")
    m.dot(0, 0, 9.2, "orange", 0.6)
    return m


NECK = {"ambrose": 20.5, "smith": 18, "grower": 16.5, "clerk": 17.5, "porter": 16.5, "lamp": 19, "dome": 14, "box": 8}
MODELS = {}
for _k in NECK:
    MODELS["vx_sb_" + _k] = globals()[_k]
    if _k in ("ambrose", "smith", "grower", "clerk"):
        MODELS["vx_sb_%s_w" % _k] = lambda f=globals()[_k]: f(True)
    MODELS["vx_sb_%s_head" % _k] = globals()[_k + "_head"]


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n, fn in MODELS.items():
        if want and not any(a in n for a in want):
            continue
        m = fn()
        if n.endswith("_head"):
            m.extra["neck"] = NECK[n.split("_")[2]]
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
