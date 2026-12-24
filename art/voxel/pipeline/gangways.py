"""Galaxy at Large: GANGWAYS (vx_gw_<maker>_<part>): the way in and out of
every walkable ship, in moving parts: the stern door, the ramp or stairs
behind it, its rails, and the sliding or swinging doors between the rooms.
Colours and shapes are the maker's own (ship_cabin.py S).

Run from the repo root:
    python3 art/voxel/pipeline/gangways.py [names, makers or parts...] [--fast]

How each maker's opens (godot/src/art/gangway.gd moves the parts):

| Maker | Stern door | Down to the ground | Between rooms |
|---|---|---|---|
| opt | the tailgate is the door | falls open, its second half flips over | a slab sinks into the sill |
| war | toothed blast doors | three armour plates shoot out and drop | toothed halves |
| hlx | rounded white shells | four floating treads, one by one | halves with a round window |
| atl | a roller shutter | a wooden plank slides out and tips | a barn door on a rail |
| crv | navy doors swing out | carpeted stairs, then handrails | glazed halves |
| umb | a slanted seam parts | black plates unfold like an accordion | slanted halves |
| tid | one round-cornered door | a copper gangplank, rope rails | a porthole door swings |
| hal | crimson and brass doors | the deck runs out and sinks into stairs | a pair of saloon doors |
| oru | the Oruun's: as hal | plum and gold doors | stairs of plum and gold | a pair of saloon doors |
| ths | the Thessil's: as tid, dark green and copper outside | a copper gangplank, roped rails | a leaf door swings |

Fine voxels (32 to a tile), x = east, +y = north, z = up. The way in is 96
wide, the deck 12 up and the ground 64 out. A part that hangs on a hinge has
it at its north edge; a "run" (slides out from under the deck) lies along x,
its inboard end at +x; half a door reaches from the middle seam (-x) out.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import model  # noqa: E402
from ship_cabin import S, front, paint, raise_top, oruun, thessil  # noqa: E402

M = V.M
OPEN = 96            # the way in
DOOR = 34            # how tall the stern door stands
IN_H = 22            # and a door between rooms, on top of the deck


def grid(m):
    return np.broadcast_arrays(*m._grid())


def back(m, x0, x1, z0, z1, mat, proud=0):
    """front(), for the north face: what you see of a door from aboard."""
    m.g = m.g[:, ::-1].copy()
    front(m, x0, x1, z0, z1, mat, proud=proud)
    m.g = m.g[:, ::-1].copy()


def both(m, *a, **k):
    front(m, *a, **k)
    back(m, *a, **k)


def under(m, mask, mat):
    """Colour the lowest voxel of each column: a hatch's outside, when it is shut."""
    for i, j in zip(*np.nonzero(mask)):
        z = np.nonzero(m.g[i, j])[0]
        if len(z):
            m.g[i, j, z[0]] = M[mat]


# ================================================================ ramps


def opt_gate(s, half):
    """Half a tailgate: tread plate above, hull plate and hazard below."""
    n = 32
    m = model(92, n + 2, 8)
    X, Y = K.xy(m)
    full = (np.abs(X) < 44) & (np.abs(Y) < n / 2)
    m.fill(full[:, :, None] & (grid(m)[2] < 5), s["k"])
    v = np.floor(Y + 16).astype(int)
    paint(m, full, "steel2")
    raise_top(m, full & (np.abs(X) < 36) & (np.mod(np.abs(X) + Y, 8) < 2.4), 1, "steel")
    edge = full & (np.abs(X) > 37)
    paint(m, edge, s["t"])
    paint(m, edge & (np.mod(X + Y, 12) < 6), s["t2"])
    raise_top(m, full & (np.abs(X) > 42), 2, s["a"])
    under(m, full, s["a"])
    under(m, full & ((np.abs(np.abs(X) - 22) < 1) | (np.abs(np.abs(Y) - 13) < 1)), s["k2"])
    if half == 0:
        under(m, full & (np.abs(Y) < 5) & (np.abs(X) < 36) & (np.mod(X + Y, 14) < 7), s["t2"])
        for x in (-30, 0, 30):                                  # hinge knuckles
            m.box(x - 5, n / 2 - 3, 1, x + 5, n / 2, 6, "steel")
    else:
        paint(m, full & (v < 4), s["t"])
        paint(m, full & (v < 4) & (np.mod(X, 12) < 6), s["t2"])
        for x in (-26, 26):
            under(m, full & (np.abs(X - x) < 6) & (np.abs(Y) < 4), s["light"])
    return m


def post(s, h=38):
    """A post at the side of the way in, with a warning lamp on it."""
    m = model(10, 12, h + 4)
    m.box(-3, -4, 0, 3, 4, h - 4, s["a"] if s["shape"] == "chunky" else s["k"])
    m.box(-4, -5, 0, 4, 5, 8, s["k2"])
    m.box(-4, -5, h - 8, 4, 5, h - 4, s["t"])
    m.box(-2, -3, h - 4, 2, 3, h, s["light"])
    m.box(-1, -5, 10, 1, -4, h - 10, "steel")                   # the ram's cylinder
    return m


def ram(s):
    """A hydraulic rod, hinged at its south end."""
    m = model(5, 26, 5)
    m.box(-1, -13, 1, 1, 13, 3, "steel")
    m.box(-2, -13, 0, 2, -8, 4, s["k"])
    return m


def war_plate(s, i):
    """One armour plate of the assault ramp, along x."""
    w = 88 - i * 6
    m = model(26, w + 2, 6)
    X, Y = K.xy(m)
    full = (np.abs(X) < 13) & (np.abs(Y) < w / 2)
    full &= (np.abs(Y) + np.abs(np.minimum(X + 13, 6) - 6) < w / 2)       # its outer corners cut
    m.fill(full[:, :, None] & (grid(m)[2] < 3), s["a"])
    paint(m, full, s["a"])
    raise_top(m, full & (np.abs(Y) < w / 2 - 8) & (np.mod(X + np.abs(Y) * 0.5, 7) < 2), 1, "steel2")
    paint(m, full & (np.abs(np.abs(Y) - (w / 2 - 4)) < 1.2), s["t"])
    paint(m, full & (X < -11), s["t"] if i == 2 else s["a2"])
    for y in (-w / 2 + 9, w / 2 - 9):
        raise_top(m, full & (np.abs(Y - y) < 1.5) & (np.abs(X) < 8), 1, s["light"])
    return m


def tread(s, w=88):
    """A floating step of Helix: a white blade with light round its edge, along x."""
    m = model(18, w + 2, 6)
    X, Y = K.xy(m)
    q = np.maximum(np.abs(X) - 4, 0) ** 2 + np.maximum(np.abs(Y) - (w / 2 - 5), 0) ** 2 < 25
    m.fill(q[:, :, None] & (grid(m)[2] < 3), s["k"])
    paint(m, q, s["a"])
    rim = q & ~K.erode(q, 1)
    m.g[rim, 0:2] = M[s["light"]]
    paint(m, rim, s["t"])
    raise_top(m, K.erode(q, 3) & (np.mod(np.floor(X), 4) < 1), 1, s["a2"])
    paint(m, q & (np.abs(np.abs(Y) - (w / 2 - 12)) < 1) & (np.abs(X) < 4), s["t"])
    return m


def plank(s):
    """The horse box ramp of Atlas: boards across, battens to stop a crate, along x."""
    m = model(68, 90, 9)
    X, Y = K.xy(m)
    full = (np.abs(X) < 33) & (np.abs(Y) < 43)
    m.fill(full[:, :, None] & (grid(m)[2] < 4), s["k"])
    u = np.floor(X + 33).astype(int)
    paint(m, full, "wood_warm")
    paint(m, full & (u // 6 % 3 == 1), "wood_warm2")
    paint(m, full & (u % 6 == 0), "bark2")
    paint(m, full & (np.abs(np.mod(u * 7 + np.floor(Y), 23) - 3) < 0.6), "wood_warm2")
    raise_top(m, full & (u % 12 == 4) & (np.abs(Y) < 32), 1, "wood_warm2")
    raise_top(m, full & (np.abs(Y) > 37), 3, s["a"])
    paint(m, full & (np.abs(Y) > 37) & (np.mod(u, 16) < 2), s["t"])
    paint(m, full & (X < -29) & (np.abs(Y) <= 37), "steel")
    return m


def stairs(s):
    """Corvane's flight: four steps edged in gold, a carpet down the middle, along x."""
    m = model(66, 90, 14)
    X, Y = K.xy(m)
    for i in range(4):                                           # i 0: the top step, inboard
        x1 = 32 - i * 16
        h = 11 - i * 3
        r = (X < x1) & (X >= x1 - 16) & (np.abs(Y) < 43)
        m.fill(r[:, :, None] & (grid(m)[2] < h), s["a"])
        paint(m, r, s["f3"])
        paint(m, r & (np.abs(Y) < 26), "ivory2")
        paint(m, r & (np.abs(Y) < 22), "red2")
        paint(m, r & (X < x1 - 14), s["t"])
        paint(m, r & (np.abs(Y) > 40), s["t"])
        raise_top(m, r & (np.abs(np.abs(Y) - 34) < 1.2) & (np.abs(X - x1 + 8) < 3), 1, s["light"])
    return m


def umb_blade(s, i):
    """A black plate of the accordion, hinged at its north edge."""
    m = model(92, 18, 5)
    X, Y = K.xy(m)
    w = 43 - (0 if i < 3 else np.clip(-Y, 0, 8) * 0.9)
    full = (np.abs(X) < w) & (np.abs(Y) < 8)
    m.fill(full[:, :, None] & (grid(m)[2] < 2), s["k"])
    paint(m, full, "floor3" if i % 2 else "gunmetal2")
    paint(m, full & (np.abs(np.mod(X + (Y if i % 2 else -Y) + 200, 28) - 14) < 1), s["k2"])
    seam = full & (Y < -6.5)
    raise_top(m, seam & (np.abs(X) < 40), 1, s["t"])
    paint(m, full & (np.abs(X) > w - 2), s["t"])
    under(m, full, s["a2"])
    under(m, full & (np.abs(X) > w - 3), s["t"])
    return m


def tid_plank(s):
    """A tug's gangplank: a copper frame, grating, cleats and rollers, along x."""
    m = model(68, 82, 8)
    X, Y = K.xy(m)
    full = (np.abs(X) < 33) & (np.abs(Y) < 38)
    m.fill(full[:, :, None] & (grid(m)[2] < 3), "gunmetal2")
    u = np.floor(X + 33).astype(int)
    paint(m, full, "floor3")
    paint(m, full & ((u % 4 == 0) | (np.floor(Y) % 4 == 0)), "steel2")
    raise_top(m, full & (u % 13 == 6) & (np.abs(Y) < 30), 1, "wood_warm2")
    raise_top(m, full & (np.abs(Y) > 34), 2, s["t"])
    raise_top(m, full & (np.abs(Y) < 34) & ((X < -30) | (np.abs(X) < 1)), 1, s["t"])
    for y in (-28, 28):
        m.box(-33, y - 5, 0, -29, y + 5, 4, "dark")
    return m


def hal_step(s, i):
    """A step of the grand stair, wider the lower it is, along x: a block, its foot in the ground."""
    w = 80 + i * 4
    m = model(18, w + 2, 14)
    X, Y = K.xy(m)
    full = (np.abs(X) < 8) & (np.abs(Y) < w / 2)
    m.fill(full[:, :, None] & (grid(m)[2] < 12), s["a"])
    paint(m, full, "wood_warm")
    paint(m, full & (np.mod(np.floor(Y) + np.floor(X + 8) // 4 * 7, 14) < 1), "wood_warm2")
    paint(m, full & (np.abs(Y) < 24), "ivory2")
    paint(m, full & (np.abs(Y) < 21), s["a"])
    paint(m, full & (X < -6), s["t"])
    m.box(-8, -w / 2, 5, -7, w / 2, 6, s["t2"])
    paint(m, full & (np.abs(Y) > w / 2 - 3), s["t"])
    for y in (-w / 2 + 5, w / 2 - 5):
        raise_top(m, full & (np.abs(Y - y) < 1.6) & (np.abs(X) < 1.6), 1, s["light"])
    return m


def rail(s, kind):
    """A handrail for one side, along x, standing on its south edge: it lies
    flat on the steps until they are out."""
    m = model(62, 6, 18)
    top = {"rope": "ochre", "brass": "brass", "gold": s["t"]}[kind]
    for x in (-28, -10, 10, 28):
        m.box(x - 1, -1, 0, x + 1, 1, 14, "wood_warm2" if kind == "rope" else s["t"])
        if kind == "brass":
            m.box(x - 2, -2, 13, x + 2, 2, 17, s["t"])
        elif kind == "gold":
            m.box(x - 1, -1, 14, x + 1, 1, 16, s["light"])
    X, Y, Z = grid(m)
    if kind == "rope":                                           # it hangs between the posts
        for a, b in ((-28, -10), (-10, 10), (10, 28)):
            u = (X - (a + b) / 2) / ((b - a) / 2)
            sag = 13 - 4 * (1 - u ** 2)
            m.fill((np.abs(u) <= 1) & (np.abs(Z - sag) < 1.1) & (np.abs(Y) < 1.1), top)
    else:
        m.box(-30, -1, 11, 30, 1, 13, top)
        if kind == "gold":
            m.box(-28, 0, 3, 28, 1, 10, "glass")
    return m


# ================================================================ stern doors


def half_base(s, t=6):
    """Half a stern door: seam at the west end, outboard to the east."""
    m = model(50, t + 4, DOOR + 2)
    m.box(-24, -t / 2, 0, 24, t / 2, DOOR, s["a"])
    m.box(-24, -t / 2, 0, 24, t / 2, 2, s["k2"])
    m.box(-24, -t / 2, DOOR - 1, 24, t / 2, DOOR, s["a2"])
    return m


def war_half(s, side):
    m = half_base(s)
    X, Y, Z = grid(m)
    tooth = np.mod(np.floor(Z / 8), 2) == side                   # teeth that close into the other half's gaps
    m.fill((X < -20) & (np.abs(Y) < 3) & ~tooth & (Z < DOOR), 0)
    both(m, -24, 24, 14, 17, s["t"])
    both(m, -16, 20, 4, 11, s["a2"], proud=1)
    both(m, -16, 20, 20, 30, s["k"], proud=1)
    both(m, -8, 12, 23, 27, s["k2"])
    both(m, -19, -17, 0, DOOR - 1, s["k2"])
    both(m, 14, 18, 24, 26, s["light"])
    Xs, _ = K.xy(m)
    paint(m, (np.abs(Xs) < 24) & (np.mod(np.floor(Xs), 10) < 4), s["t"])
    return m


def hlx_half(s, side):
    m = half_base(s, 7)
    X, Y, Z = grid(m)
    m.fill((X - 0 < -15) & ((X + 15) ** 2 + (Z - DOOR + 9) ** 2 > 81) & (Z > DOOR - 9), 0)       # a rounded shoulder at the seam
    both(m, -23, -22, 2, DOOR - 9, s["light"])
    both(m, -18, 23, 9, 10, s["t"])
    for q in (-1, 1):
        f = (Y * q > 2) & (Y * q < 4)
        r = np.hypot(X, Z - 20)
        m.fill(f & (r < 8), s["t"], only_solid=True)
        m.fill(f & (r < 6.4), "glass", only_solid=True)
        m.fill(f & (r < 6.4) & (np.abs(X + Z - 20) < 1.5), "window", only_solid=True)
    Xs, _ = K.xy(m)
    paint(m, (Xs > -14) & (np.abs(Xs - 5) < 8), s["t"])
    return m


def crv_half(s, side):
    m = half_base(s, 5)
    both(m, -22, 22, 3, 4, s["t"])
    both(m, -22, 22, DOOR - 4, DOOR - 3, s["t"])
    both(m, -22, -21, 3, DOOR - 3, s["t"])
    both(m, 21, 22, 3, DOOR - 3, s["t"])
    both(m, -16, 16, 17, 27, "window")
    both(m, -1, 1, 17, 27, s["t"])
    both(m, -16, 16, 7, 13, s["a2"], proud=1)
    both(m, -20, -18, 13, 19, s["t"], proud=1)
    Xs, _ = K.xy(m)
    paint(m, np.abs(Xs) < 24, s["t2"])
    paint(m, (np.abs(Xs) < 24) & (np.mod(np.floor(Xs), 8) < 2), s["t"])
    return m


def umb_half(s, side):
    """The seam runs aslant: one half overhangs, the other lies back."""
    m = model(66, 8, DOOR + 2)
    X, Y, Z = grid(m)
    lean = (Z - DOOR / 2) * (0.42 if side else -0.42)
    m.fill((X > -24 + lean) & (X < 24) & (np.abs(Y) < 2.6) & (Z < DOOR), s["a"])
    line = np.abs(X + 23 - lean) < 1.1
    m.fill(line & (np.abs(Y) < 3.4) & (Z < DOOR) & (Z > 1), s["t"], only_solid=True)
    facet = np.abs(X - 2 + lean) < 0.8
    m.fill(facet & (np.abs(Y) > 1.5), s["k2"], only_solid=True)
    m.fill((X > 2 - lean) & (np.abs(Y) > 1.5) & (Z < DOOR - 2), s["a2"], only_solid=True)
    Xs, _ = K.xy(m)
    paint(m, np.abs(Xs - 12) < 4, s["t"])
    return m


def hal_half(s, side):
    m = half_base(s, 6)
    both(m, -24, -22, 0, DOOR, s["t"])
    both(m, -24, 24, DOOR - 4, DOOR - 2, s["t"])
    both(m, -24, 24, 2, 4, s["t"])
    X, Y, Z = grid(m)
    for q in (-1, 1):
        f = (Y * q > 1.8) & (Y * q < 4)
        r = np.hypot(X, (Z - 20) * 0.9)
        m.fill(f & (r < 9), s["t"], only_solid=True)
        m.fill(f & (r < 7.4), "window", only_solid=True)
        m.fill(f & (r < 7.4) & ((np.abs(X) < 0.6) | (np.abs(Z - 20) < 0.6)), s["t"], only_solid=True)
    both(m, -19, -17, 11, 18, "ivory", proud=1)
    Xs, _ = K.xy(m)
    paint(m, np.abs(Xs) < 24, s["t"])
    paint(m, (np.abs(Xs) < 22) & (np.mod(np.floor(Xs), 6) < 4), s["a"])
    return m


def shutter(s):
    """Atlas: a roller shutter across the whole way in."""
    m = model(OPEN + 2, 10, DOOR + 2)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < 47) & (np.abs(Y) < 2) & (Z < DOOR), s["a"])
    slat = np.mod(np.floor(Z), 4)
    m.fill((np.abs(X) < 47) & (np.abs(Y) < 3) & (slat < 2.5) & (Z < DOOR), s["a"])
    m.fill((np.abs(X) < 47) & (np.abs(Y) < 2) & (slat > 2.5) & (Z < DOOR), s["k2"], only_solid=True)
    band = (Z > 12) & (Z < 24)
    m.fill(band & (np.abs(X) < 47) & (slat < 2.5), s["t"], only_solid=True)
    m.fill(band & (np.abs(np.mod(X + Z, 24) - 12) < 5) & (np.abs(X) < 34) & (slat < 2.5), s["a2"], only_solid=True)
    m.box(-47, -4, DOOR - 3, 47, 4, DOOR, "steel")
    m.box(-7, -5, DOOR - 4, 7, 5, DOOR - 1, s["t"])
    return m


def tid_door(s):
    """Tidewright: one round-cornered door with copper round it and two portholes."""
    m = model(OPEN + 2, 10, DOOR + 2)
    X, Y, Z = grid(m)
    q = np.maximum(np.abs(X) - 38, 0) ** 2 + np.maximum(Z - (DOOR - 9), 0) ** 2 < 81
    q &= (np.abs(X) < 47) & (Z < DOOR)
    m.fill(q & (np.abs(Y) < 3), s["a"])
    q2 = np.maximum(np.abs(X) - 35, 0) ** 2 + np.maximum(Z - (DOOR - 12), 0) ** 2 < 81
    q2 &= (np.abs(X) < 44) & (Z < DOOR - 3) & (Z > 3)
    m.fill(q & ~q2 & (np.abs(Y) < 4), s["t"])
    for x in (-22, 22):
        r = np.hypot(X - x, Z - 20)
        m.fill((r < 8) & (np.abs(Y) < 4), s["t"])
        m.fill((r < 6) & (np.abs(Y) < 4), "window")
    r = np.hypot(X, Z - 18)
    m.fill((r < 6) & (r > 4) & (np.abs(Y) < 4.6), "steel")                          # the wheel
    m.fill((r < 5) & ((np.abs(X) < 1) | (np.abs(Z - 18) < 1)) & (np.abs(Y) < 4.6), "steel")
    Xs, _ = K.xy(m)
    paint(m, (np.abs(Xs) < 38) & (np.mod(np.floor(Xs), 16) < 2), "gunmetal")
    return m


# ================================================================ between rooms


def in_slab(s):
    m = model(18, 10, IN_H + 2)
    m.box(-8, -3, 0, 8, 3, IN_H, s["k"])
    both(m, -7, 7, 2, IN_H - 2, s["a"], proud=1)
    both(m, -7, 7, 8, 12, s["t2"])
    for x in range(-7, 7, 4):
        both(m, x, x + 2, 8, 12, s["t"])
    X, Y = K.xy(m)
    paint(m, (np.abs(X) < 8) & (np.abs(Y) < 2), s["t"])
    return m


def in_half(s, side):
    m = model(10 if s["shape"] != "facet" else 20, 8, IN_H + 2)
    X, Y, Z = grid(m)
    sh = s["shape"]
    if sh == "facet":
        lean = (Z - IN_H / 2) * (0.3 if side else -0.3)
        m.fill((X > -4 + lean) & (X < 4) & (np.abs(Y) < 2) & (Z < IN_H), s["a2"])
        m.fill((np.abs(X + 3.4 - lean) < 0.8) & (np.abs(Y) < 2.6) & (Z < IN_H), s["t"], only_solid=True)
        return m
    m.fill((np.abs(X) < 4) & (np.abs(Y) < 2) & (Z < IN_H), s["a"])
    if sh == "angular":
        tooth = np.mod(np.floor(Z / 5), 2) == side
        m.fill((X < -2) & ~tooth, 0)
        both(m, -4, 4, 9, 12, s["t"])
        both(m, 0, 3, 15, 19, s["k2"])
    elif sh == "round":
        for q in (-1, 1):
            r = np.hypot(X + 4, Z - 13)
            f = Y * q > 0.5
            m.fill(f & (r < 6), s["t"], only_solid=True)
            m.fill(f & (r < 4.8), "glass", only_solid=True)
        both(m, -4, -3, 1, 6, s["light"])
    else:
        both(m, -3, 3, 8, 19, "glass")
        both(m, -4, -3, 1, IN_H - 1, s["t"])
        both(m, -4, 4, 5, 6, s["t"])
    Xs, _ = K.xy(m)
    paint(m, np.abs(Xs) < 4, s["t"])
    return m


def in_barn(s):
    """Atlas: planks in a frame, hung from a rail in front of the wall."""
    m = model(22, 6, IN_H + 6)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < 10) & (np.abs(Y) < 1.5) & (Z < IN_H + 1), "wood_warm")
    m.fill((np.abs(X) < 10) & (np.mod(np.floor(X), 5) == 0), "wood_warm2", only_solid=True)
    brace = np.abs(np.abs(X) * 1.2 - np.abs(Z - 11) * 1.1) < 1.3
    m.fill((brace | (np.abs(X) > 8) | (Z < 2) | (np.abs(Z - 11) < 1) | (Z > IN_H - 2)) & (np.abs(Y) < 2) & (np.abs(X) < 10) & (Z < IN_H + 1), s["a"])
    for x in (-6, 6):
        m.box(x - 1, -2, IN_H, x + 1, 2, IN_H + 5, "steel")
    return m


def in_leaf(s, w, key):
    """A door on a hinge at its west edge."""
    m = model(w + 2, 6, IN_H + 2)
    X, Y, Z = grid(m)
    h = w / 2
    m.fill((np.abs(X) < h) & (np.abs(Y) < 1.6) & (Z < IN_H), s["a"])
    m.fill(((np.abs(X) > h - 1.2) | (Z < 1.5) | (Z > IN_H - 1.5)) & (np.abs(Y) < 2.2) & (np.abs(X) < h) & (Z < IN_H), s["t"])
    r = np.hypot(X, Z - 14)
    big = 4.6 if key == "tid" else 2.8
    m.fill((r < big) & (np.abs(Y) < 2.2), s["t"])
    m.fill((r < big - 1.2) & (np.abs(Y) < 2.2), "window")
    m.box(h - 3, -3, 8, h - 2, 3, 11, "steel" if key == "tid" else "ivory")
    return m


PARTS = {
    "opt": {"gate_a": lambda s: opt_gate(s, 0), "gate_b": lambda s: opt_gate(s, 1), "post": post, "ram": ram, "in": in_slab},
    "war": {"half_a": lambda s: war_half(s, 0), "half_b": lambda s: war_half(s, 1),
            "plate_0": lambda s: war_plate(s, 0), "plate_1": lambda s: war_plate(s, 1), "plate_2": lambda s: war_plate(s, 2),
            "in_a": lambda s: in_half(s, 0), "in_b": lambda s: in_half(s, 1)},
    "hlx": {"half": lambda s: hlx_half(s, 0), "tread": tread, "in": lambda s: in_half(s, 0)},
    "atl": {"shutter": shutter, "plank": plank, "post": post, "in": in_barn},
    "crv": {"half": lambda s: crv_half(s, 0), "stairs": stairs, "rail": lambda s: rail(s, "gold"), "in": lambda s: in_half(s, 0)},
    "umb": {"half_a": lambda s: umb_half(s, 0), "half_b": lambda s: umb_half(s, 1),
            "blade_0": lambda s: umb_blade(s, 0), "blade_1": lambda s: umb_blade(s, 1), "blade_2": lambda s: umb_blade(s, 2), "blade_3": lambda s: umb_blade(s, 3),
            "in_a": lambda s: in_half(s, 0), "in_b": lambda s: in_half(s, 1)},
    "tid": {"door": tid_door, "plank": tid_plank, "rail": lambda s: rail(s, "rope"), "in": lambda s: in_leaf(s, 16, "tid")},
    "hal": {"half": lambda s: hal_half(s, 0), "step_0": lambda s: hal_step(s, 0), "step_1": lambda s: hal_step(s, 1),
            "step_2": lambda s: hal_step(s, 2), "step_3": lambda s: hal_step(s, 3), "rail": lambda s: rail(s, "brass"),
            "in": lambda s: in_leaf(s, 8, "hal")},
}
PARTS["oru"] = {p: (lambda s, f=f: oruun(f(s))) for p, f in PARTS["hal"].items()}


def ths_out(m):
    """What shows outside: Tidewright's part in the hull's green and copper."""
    m.book = "thessil"
    for a, b in {"teal": "th_dark", "teal2": "th_dark2", "copper": "th_copper", "copper2": "th_copper2", "cyan": "th_bloom", "cyan_dim": "th_petal2"}.items():
        if a in V.M:
            m.g[m.g == V.M[a]] = V.M[b]
    return m


THS_OUT = dict(S["ths"], a="th_dark", a2="th_dark2", k="gunmetal", k2="gunmetal2", f="steel2", f2="gunmetal2", f3="steel", h="steel2", h2="gunmetal2", top="steel")
PARTS["ths"] = {p: (lambda s, f=f: ths_out(f(THS_OUT))) for p, f in PARTS["tid"].items()}
PARTS["ths"]["in"] = lambda s: thessil(PARTS["tid"]["in"](s))
MODELS = {"vx_gw_%s_%s" % (b, p): (lambda f=f, s=S[b]: f(s)) for b, ps in PARTS.items() for p, f in ps.items()}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or n.split("_")[2] in want or n.split("_", 3)[3] in want]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
