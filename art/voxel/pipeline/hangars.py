"""Galaxy at Large: HANGAR kit (vx_hg_<style>_<piece>) and LIFT kit
(vx_lf_<style>_<piece>), in fine voxels, in each region's own style. Hangars
are laid out by godot/src/stations/hangar.gd, lifts by stations/lift_car.gd.

Run from the repo root:
    python3 art/voxel/pipeline/hangars.py [style or piece or style/piece...]

| Style | Key | Where |
|---|---|---|
| Aurelian Concord | white | pale stone plates, white frames, blue lines, cyan light |
| Rustbanner Clans | clan | patched iron, olive and ochre, red lines, amber light |
| Vharr Swarm | hive | black resin, violet ribs, red seams that glow |
| Free Port | gilt | navy plates, gold frames, amber light |
| Colonies, your own hangar | yard | steel plates, bone frames, yellow lines, soft light |
| Syndicate, frontier, dens | dark | gunmetal, red lines, few lamps |

Hangar pieces: plate, plate_v2, plate_v3 (2 x 2 tile deck plates of the bays:
plain, tie-downs and a hatch, worn and stained), tile, tile_v2 (one tile, for
the odd cells), walk, walk_v2, walk_v3 (the walkway), line (its guide line),
bed, bed_v2 (the 2 x 2 dark landing bed under a ship), rim (its lit edge, on
the south; turned for the others), corner (its bracket), haz (the threshold),
pad (the round pad for small ships), div, div_v2 (the wall between two bays),
pillar, tower (service scaffold between bays), truss, truss_v2, truss_v3,
wall, wall_v2, wall_v3 (the machinery wall beside the lifts), and the space
door: frame, slat_0..3.

Lift pieces: back (floor, rear and side walls of the car), front (portal,
header and sign, open in the middle), door_0..5 (its two leaves, shut to
open), shaft_0, shaft_1 (west and east half of one storey of the shaft's back wall, seen while you ride),
car (the open platform you ride on), post (the call post beside it), cargo
(the platform of a dock's cargo lift, 5 x 4 tiles, striped), cargo_wall (a
storey of the north wall of its shaft), cargo_rail (the rail round the
opening, open to the south), rescue (the board behind a rescue desk).

A floor tile is 16 x 16 world voxels, two cells each (manifest "fine": 0.5).
x = east, +y = NORTH, z = up; the camera sees tops and SOUTH (-y) faces.
"""
import glob
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import base_depth as BD  # noqa: E402
import docking as DK  # noqa: E402
from finer import K, KL, V, noise3  # noqa: E402
from voxlib import SOURCE  # noqa: E402

M = V.M
line3 = KL.line3

# f, f2, f3: bay plate, seam, second plate tone; b, b2: landing bed; w, w2,
# w3: walkway; t: painted lines; l, l2: light, dim light; a, a2, a3: panels
# (face, shade, accent); k, k2: structure, gaps; s: stains
S = {
    "white": dict(f="ivory2", f2="steel2", f3="helix_white2", b="hdeck", b2="gunmetal2", w="ivory2", w2="steel2", w3="hdeck3", grime=0.0,
                  t="blue2", l="cyan", l2="cyan_dim", a="white", a2="white2", a3="blue2", k="steel2", k2="gunmetal2", s="hdeck2"),
    "clan": dict(f="hdeck2", f2="grime", f3="rusty", b="floor2", b2="soot", w="bark2", w2="grime", w3="rusty",
                 t="red2", l="lamp_amber", l2="window_dim", a="olive2", a2="opt_iron2", a3="ochre2", k="rusty", k2="soot", s="rust_streak"),
    "hive": dict(f="umbra_black", f2="dark", f3="umbra_black2", b="umbra_black2", b2="red_dark", w="floor3", w2="umbra_black", w3="umbra_violet",
                 t="umbra_violet", l="umbra_seam", l2="red_glow_dim", a="umbra_violet", a2="umbra_black", a3="red2", k="umbra_black2", k2="dark", s="red_dark"),
    "gilt": dict(f="corv_navy2", f2="umbra_black", f3="corv_navy", b="umbra_black", b2="corv_navy2", grime=0.3, w="bark2", w2="umbra_black2", w3="wood_warm2",
                 t="gold2", l="lamp_amber", l2="window_dim", a="corv_navy", a2="corv_navy2", a3="gold", k="gold2", k2="umbra_black2", s="umbra_black2"),
    "yard": dict(f="hdeck2", f2="floor2", f3="hdeck", b="floor3", b2="floor", w="ter_conc2", w2="hdeck2", w3="hdeck",
                 t="opt_yellow2", l="lamp_white", l2="window_dim", a="ivory2", a2="steel2", a3="teal2", k="gunmetal", k2="dark", s="grime"),
    "dark": dict(f="floor3", f2="umbra_black", f3="war_gun2", b="floor", b2="soot", w="war_gun2", w2="floor2", w3="gunmetal2",
                 t="war_red2", l="lamp_red", l2="lamp_red_dim", a="war_gun", a2="gunmetal2", a3="war_red", k="gunmetal2", k2="dark", s="soot"),
}


def model(x, y, z, soft=False):
    m = V.Model(x, y, z)
    m.soft = soft
    return m


def flat(m, mask, z0, z1, mat):
    m.col(mask, z0, z1, mat)


def wear(m, s, z, seed, much=0.5):
    """Stains and scuffs in the top layer z of a floor."""
    much *= s.get("grime", 1.0)
    if much <= 0:
        return
    X, Y = K.xy(m)
    n = noise3((m.sx, m.sy, 1), 9, seed)[:, :, 0]
    fine = np.random.default_rng(seed).random((m.sx, m.sy))
    k = int(z * 2)
    top = (m.heights() == k + 1) & (m.g[:, :, k] == M[s["f"]])
    m.g[top & (n > 0.82 - 0.12 * much) & (fine < 0.55), k] = M[s["f3"]]
    m.g[top & (n < 0.10 + 0.10 * much) & (fine < 0.7), k] = M[s["s"]]


# ================================================================ the floor


def plate(s, v):
    """32 x 32: four big plates with a sunk seam round each."""
    m = model(32, 32, 2)
    X, Y = K.xy(m)
    full = np.ones_like(X, bool)
    flat(m, full, 0, 1, s["f2"])
    split = [0, 1, 2][v]
    if split == 0:                                       # one long, two square
        parts = [(-16, 0, 16, 16), (-16, -16, 0, 0), (0, -16, 16, 0)]
    elif split == 1:
        parts = [(-16, -16, 16, 16)]
    else:
        parts = [(-16, -16, -5, 16), (-5, -16, 16, 5), (-5, 5, 16, 16)]
    for i, (x0, y0, x1, y1) in enumerate(parts):
        r = (X > x0 + 0.5) & (X < x1 - 0.5) & (Y > y0 + 0.5) & (Y < y1 - 0.5)
        flat(m, r, 1, 1.5, s["f"] if (i + v) % 3 else s["f3"])
        for x in (x0 + 2, x1 - 2):                       # bolts in the corners
            for y in (y0 + 2, y1 - 2):
                flat(m, np.hypot(X - x, Y - y) < 0.8, 1, 1.5, s["k2"])
    if v == 1:                                           # tie-down rings and a hatch
        for x, y in ((-11, 11), (11, 11), (-11, -11), (11, -11)):
            d = np.hypot(X - x, Y - y)
            flat(m, d < 2.6, 0, 1, s["k2"])
            m.g[d < 2.6, 2] = 0
            flat(m, (np.abs(d - 1.6) < 0.5), 1, 1.5, "bare_metal")
        h = (np.abs(X) < 6) & (np.abs(Y) < 5)
        flat(m, h, 1, 1.5, s["k"])
        flat(m, K.ring_of_rect(m, -6, -5, 6, 5), 1, 1.5, s["k2"])
        flat(m, h & (np.abs(X) < 4) & (np.floor(Y * 1.0) % 2 == 0), 1, 1.5, s["f2"])
    if v == 2:                                           # stencil bars, a cable channel
        c = (np.abs(Y + 9) < 1.4) & (X > -4) & (X < 15)
        flat(m, c, 1, 1.5, s["k2"])
        flat(m, c & (np.abs(Y + 9) < 0.6), 1, 1.5, s["a3"])
    wear(m, s, 1, 5 + v, [0.2, 0.3, 1.0][v])
    return m


def tile(s, v):
    m = model(16, 16, 2)
    X, Y = K.xy(m)
    flat(m, np.ones_like(X, bool), 0, 1, s["f2"])
    flat(m, (np.abs(X) < 7.5) & (np.abs(Y) < 7.5), 1, 1.5, s["f3"] if v else s["f"])
    if v:
        g = (np.abs(X) < 5) & (np.abs(Y) < 5)
        flat(m, g, 1, 1.5, s["k2"])
        flat(m, g & (np.floor(X) % 2 == 0), 1, 1.5, s["k"])
    wear(m, s, 1, 21 + v, 0.4)
    return m


def walk(s, v):
    """The walkway: long narrow treads, quieter than the bays."""
    m = model(16, 16, 2)
    X, Y = K.xy(m)
    flat(m, np.ones_like(X, bool), 0, 1, s["w2"])
    for i, (y0, y1) in enumerate(((-8, 0), (0, 8))):
        r = (np.abs(X) < 7.75) & (Y > y0 + 0.25) & (Y < y1 - 0.25)
        flat(m, r, 1, 1.5, s["w"])
        if v == 1 and i == 0:
            flat(m, r & (np.abs(Y - (y0 + y1) / 2.0) < 1.6) & (np.abs(X) < 5) & (np.floor(X + 0.5) % 2 == 0), 1, 1.5, s["w2"])
    if v == 2:
        d = np.hypot(X, Y)
        flat(m, d < 4, 1, 1.5, s["w3"])
        flat(m, np.abs(d - 3.4) < 0.5, 1, 1.5, s["k2"])
    return m


def line(s):
    """The guide line along the walkway: a lit thread between two painted bands."""
    m = walk(s, 0)
    X, Y = K.xy(m)
    flat(m, np.abs(Y) < 3, 1, 1.5, s["w2"])
    flat(m, (np.abs(np.abs(Y) - 2) < 0.6), 1, 1.5, s["t"])
    flat(m, (np.abs(Y) < 0.5) & (np.abs(X) < 5), 1, 1.5, s["l"])
    return m


def bed(s, v):
    """32 x 32 of the dark landing bed: heat tiles with a drain or a coupling."""
    m = model(32, 32, 2)
    X, Y = K.xy(m)
    flat(m, np.ones_like(X, bool), 0, 1, s["b2"])
    n = np.random.default_rng(7 + v)
    for i in range(4):
        for j in range(4):
            x, y = -12 + 8 * i, -12 + 8 * j
            r = (np.abs(X - x) < 3.75) & (np.abs(Y - y) < 3.75)
            flat(m, r, 1, 1.5, s["b"])
            if n.random() < 0.18:
                flat(m, r & (np.abs(X - x) < 2.6) & (np.abs(Y - y) < 2.6) & (np.floor(X + Y) % 2 == 0), 1, 1.5, s["b2"])
    if v:
        d = np.hypot(X, Y)
        flat(m, d < 6, 1, 1.5, s["k2"])
        flat(m, np.abs(d - 5.4) < 0.6, 1, 1.5, s["t"])
        flat(m, (d < 4.4) & (np.floor((np.arctan2(Y, X) + 3.1416) / 0.524) % 2 == 0), 1, 1.5, s["k"])
        flat(m, d < 1.6, 1, 1.5, s["l2"])
    return m


def rim(s):
    """The bed's south edge: a coaming with a run of light set in it."""
    m = model(16, 16, 3)
    X, Y = K.xy(m)
    flat(m, np.ones_like(X, bool), 0, 1, s["f2"])
    flat(m, (np.abs(X) < 7.75) & (Y < -1), 1, 1.5, s["f"])
    flat(m, Y > 5, 1, 1.5, s["b"])
    c = (Y > -1) & (Y < 5)
    flat(m, c, 1, 2, s["k"])
    flat(m, c & (np.abs(Y - 2) < 1.2), 1.5, 2, s["k2"])
    flat(m, c & (np.abs(Y - 2) < 0.7) & (np.abs(X) < 6.5), 1.5, 2, s["l"])
    flat(m, (Y > -5) & (Y < -3), 1, 1.5, s["t"])
    return m


def corner(s):
    """The bracket on a bed's south-west corner: two arms of paint and a stud."""
    m = model(48, 48, 5)
    X, Y = K.xy(m)
    x, y = X + 24, Y + 24
    arm = ((x < 8) & (y < 44)) | ((y < 8) & (x < 44))
    end = ((x < 8) & (x + y < 48)) | ((y < 8) & (x + y < 48))
    flat(m, arm & end, 0, 1, s["k2"])
    flat(m, arm & end & (np.minimum(x, y) > 1) & (np.minimum(x, y) < 7), 0, 1.5, s["t"])
    ch = np.floor((x + y) / 4) % 2 == 0
    flat(m, arm & end & (np.minimum(x, y) > 1) & (np.minimum(x, y) < 7) & (np.maximum(x, y) > 28) & ch, 0, 1.5, s["k2"])
    d = np.hypot(x - 7, y - 7)
    flat(m, d < 6.5, 0, 2.5, s["k"])
    flat(m, d < 5, 2, 3, s["a2"])
    flat(m, d < 2.6, 3, 4, s["l"])
    return m


def haz(s):
    m = model(16, 16, 2)
    X, Y = K.xy(m)
    flat(m, np.ones_like(X, bool), 0, 1, s["k2"])
    band = np.abs(Y) < 5.5
    flat(m, ~band, 1, 1.5, s["f"])
    flat(m, band, 1, 1.5, s["t"])
    flat(m, band & (np.floor((X + Y) / 4) % 2 == 0), 1, 1.5, s["k2"])
    flat(m, np.abs(np.abs(Y) - 6) < 0.5, 1, 1.5, s["k"])
    return m


def pad(s):
    """The round pad small ships stand on: rings, spokes and a lit crown."""
    m = model(160, 160, 4)
    X, Y = K.xy(m)
    d, a = np.hypot(X, Y), np.arctan2(Y, X) + np.pi
    flat(m, d < 80, 0, 1.5, s["k2"])
    flat(m, d < 79, 1, 2, s["k"])
    seg = (a / (2 * np.pi / 32)) % 1.0
    flat(m, (d > 70) & (d < 76) & (seg > 0.12) & (seg < 0.88), 1.5, 2.5, s["l2"])
    flat(m, (d > 71.5) & (d < 74.5) & (seg > 0.2) & (seg < 0.8), 2, 2.5, s["l"])
    big = (a / (2 * np.pi / 8)) % 1.0
    for r0, r1, n, off in ((8, 26, 6, 0.0), (28, 46, 12, 0.5), (48, 67, 16, 0.0)):
        q = (a / (2 * np.pi / n) + off) % 1.0
        edge = np.minimum(q, 1 - q) * 2 * np.pi / n * d
        r = (d > r0) & (d < r1) & (edge > 0.6)
        flat(m, r, 1.5, 2.5, s["b"])
        k = np.floor(a / (2 * np.pi / n) + off).astype(int)
        flat(m, r & (k % 3 == 0) & (d > r0 + 1.5) & (d < r1 - 1.5), 1.5, 2.5, s["f3"])
        flat(m, r & (k % 4 == 1) & (d > r0 + 3) & (d < r1 - 3) & (np.floor(d) % 3 == 0), 2, 2.5, s["b2"])
    flat(m, (d > 58) & (d < 61) & (big > 0.3) & (big < 0.7), 2, 2.5, s["t"])
    # a nose arrow to the north and the coupling in the middle
    arrow = (Y > 30) & (Y < 44) & (np.abs(X) < (44 - Y) * 0.8) & ((Y < 35) | (np.abs(X) > (40 - Y) * 0.8))
    flat(m, arrow, 2, 2.5, s["t"])
    flat(m, d < 7, 1.5, 3, s["a2"])
    flat(m, d < 5, 2.5, 3, s["k2"])
    flat(m, d < 2.5, 2.5, 3, s["l"])
    return m


# =============================================================== the walls


def div(s, v):
    """One tile of the wall between two bays (runs north-south): a double
    skin with pipes along the top and a light line on both feet."""
    m = model(14, 16, 24, True)
    hive = s is S["hive"]
    m.box(-6, -8, 0, 6, 8, 2.5, s["k2"])
    m.box(-6.5, -8, 1, 6.5, 8, 1.5, s["l"])
    m.box(-4.5, -8, 2.5, 4.5, 8, 17, s["a2"])
    for x in (-5.5, 4.5):
        m.box(x, -7, 4, x + 1, 7, 15, s["a"])
        m.box(x, -1, 4, x + 1, 1, 15, s["k"])
    m.box(-5.5, -8, 17, 5.5, 8, 18.5, s["k"])
    m.box(-4, -8, 18.5, 4, 8, 19, s["k2"])
    m.cylinder((-2, -8, 19.8), 1.5, 16, "y", s["a3"])
    m.cylinder((1.8, -8, 19.5), 1.1, 16, "y", "copper" if not hive else "red2")
    for y in ((-6, 4) if v == 0 else (-2,)):
        m.box(-4.5, y, 18.5, 4.5, y + 1.5, 21.5, s["k"])
    if v:                                                # a valve wheel and a junction box
        m.box(-3.5, 2, 18.5, 3.5, 7, 22.5, s["a"])
        m.box(-2.5, 3, 22, 2.5, 6, 23, s["k2"])
        m.dot(0, 4.5, 22.8, s["l"], 0.9)
    return m


def pillar(s):
    m = model(22, 20, 72, True)
    m.block(-11, -10, 0, 11, 10, 4, s["k2"], r=3)
    m.block(-10, -9, 4, 10, 9, 7, s["k"], r=3)
    m.block(-7, -7, 7, 7, 7, 62, s["a2"], r=2)
    for x in (-8, 5):                                    # two flanges with a slot between
        m.block(x, -8, 7, x + 3, 7, 62, s["a"], r=1)
    m.box(-3, -8, 12, 3, -6.5, 56, s["k2"])
    m.box(-1, -8.5, 14, 1, -7.5, 54, s["l"])
    for z in (20, 34, 48):
        m.block(-9, -9, z, 9, 8, z + 2.5, s["k"], r=2)
        m.box(-9, -9.5, z + 0.5, 9, -8.5, z + 2, s["t"])
    m.cylinder((9.5, 3, 4), 1.4, 58, "z", s["a3"])
    m.cylinder((-9.5, 3, 4), 1.1, 58, "z", "copper")
    m.block(-11, -10, 61, 11, 10, 69, s["k"], r=3, top=s["a"])
    m.box(-7, -10.5, 63.5, 7, -9.5, 66, s["l2"])
    return m


def tower(s):
    """A service scaffold on the wall between two bays: legs, two decks with
    rails, a ladder, hoses on hooks and a work lamp at each end."""
    m = model(34, 40, 56, True)
    for x in (-15, 13):
        for y in (-18, 16):
            m.box(x, y, 0, x + 2, y + 2, 46, s["k"])
            m.box(x - 1, y - 1, 0, x + 3, y + 3, 2, s["k2"])
    for z in (22, 40):
        m.box(-16, -19, z, 16, 19, z + 1.5, s["a2"])
        X, Y = K.xy(m)
        grid = (np.abs(X) < 14) & (np.abs(Y) < 17) & ((np.floor(X) % 3 == 0) | (np.floor(Y) % 3 == 0))
        m.col((np.abs(X) < 14) & (np.abs(Y) < 17), z + 1, z + 1.5, s["k2"])
        m.col(grid, z + 1, z + 1.5, s["k"])
        for y in (-18.5, 17.5):
            m.box(-16, y, z + 8, 16, y + 1, z + 9, s["t"])
            for x in (-16, -6, 5, 15):
                m.box(x, y, z + 1, x + 1, y + 1, z + 8, s["k"])
    for a, b in (((-14, -18, 3), (13, -18, 21)), ((13, -18, 24), (-14, -18, 39))):
        line3(m, a, b, s["a2"], 0.7)
    for y in np.arange(3, 40, 3):                        # the ladder up its south side
        m.box(5, -20, y, 10, -19, y + 0.8, s["a"])
    m.box(4.5, -20, 0, 5.5, -19, 42, s["k"])
    m.box(9.5, -20, 0, 10.5, -19, 42, s["k"])
    m.block(-12, -10, 23.5, -3, 4, 33, s["a3"], r=1.5, top=s["a"])   # tool chest and a drum
    m.box(-11, -10.5, 26, -4, -9.5, 27, s["k2"])
    m.box(-11, -10.5, 29, -4, -9.5, 30, s["k2"])
    m.cylinder((5, 5, 23.5), 5, 9, "z", s["a"])
    m.cylinder((5, 5, 27), 5.4, 1.5, "z", s["k2"])
    for x, sg in ((-16, -1), (16, 1)):                   # lamps leaning out over both bays
        m.bar((x - sg, 0, 41), (x - sg, 0, 51), 0.9, s["k"])
        m.box(x - 2.5 + sg * 0.0 - 0.5, -5, 50, x + 2 - 0.5 * (sg > 0), 5, 53, s["k2"])
        m.box(x - 1.5, -4, 49.5, x + 1, 4, 50.5, s["l"])
    m.sag((-14, -19, 21), (3, -19, 21), 9, 1.0, "copper")
    m.sag((-10, -19, 21), (0, -19, 21), 5, 0.8, s["a3"])
    return m


def wall(s, v):
    """The machinery wall that frames a lift: 32 wide, as tall as the lift."""
    m = model(32, 14, 62, True)
    m.box(-16, -3, 0, 16, 7, 58, s["a2"])
    m.box(-16, -5, 0, 16, -3, 4, s["k2"])
    m.box(-16, -5.5, 1.5, 16, -4.5, 2.5, s["l2"])
    m.box(-16, -5, 55, 16, 7, 60, s["k"])
    for x in (-16, 14):
        m.box(x, -5, 0, x + 2, -3, 58, s["k"])
    if v == 0:                                           # panels and a grille
        for z0, z1 in ((7, 22), (25, 40), (43, 53)):
            m.box(-12, -4.5, z0, 12, -3, z1, s["a"])
        for z in np.arange(27, 39, 2):
            m.box(-9, -5, z, 9, -4, z + 1, s["k2"])
        m.box(-11, -5, 46, -5, -4, 50, s["l2"])
        m.box(-3, -5, 46, 8, -4, 47, s["a3"])
    elif v == 1:                                         # two tanks in a rack
        m.box(-13, -3, 5, 13, 3, 52, s["k2"])
        for x in (-6.5, 6.5):
            m.cylinder((x, -1, 6), 5, 36, "z", s["a"])
            m.ellipsoid((x, -1, 42), (5, 5, 4), s["a"])
            for z in (12, 34):
                m.cylinder((x, -1, z), 5.6, 2, "z", s["k"])
            m.cylinder((x, -1, 22), 5.3, 5, "z", s["a3"])
            m.bar((x, -1, 45), (x, -1, 54), 1.2, "copper")
    else:                                                # breakers, screens and cable
        m.box(-12, -4.5, 6, 12, -3, 52, s["k2"])
        m.block(-11, -6, 8, 1, -3, 30, s["a"], r=0.5)
        for z in (12, 17, 22):
            m.box(-9, -6.5, z, -1, -5.5, z + 3, s["k"])
            m.dot(-0.2, -6.2, z + 1.5, s["l"], 0.6)
        m.block(-10, -6, 34, 10, -3, 49, s["k"], r=0.5)
        m.box(-9, -6.5, 35, 9, -5.5, 48, s["l2"])
        for x, z in ((-7, 38), (-4, 42), (-1, 40), (2, 44), (5, 41)):
            m.box(x, -7, 36, x + 2, -6, z, s["l"])
        for x, c in ((5, "copper"), (8, s["a3"]), (11, s["a"])):
            m.bar((x, -5.2, 4), (x, -5.2, 33), 1.1, c)
    for k in range(4):                                   # vents along its roof
        m.box(-13 + 7 * k, -2, 60, -9 + 7 * k, 5, 60.5, s["k2"])
    return m


def recoloured(build, swap):
    m = build()
    g = m.g.copy()
    for a, b in swap.items():
        m.g[g == M[a]] = M[b]
    return m


def door_swap(s):
    return {"white": s["a"], "gunmetal": s["a2"] if s is not S["yard"] else "gunmetal", "gunmetal2": s["k2"], "steel": s["a"], "steel2": s["k"],
            "orange": s["t"], "orange2": s["a3"], "lamp_amber": s["l"], "hazard": s["t"], "hazard_k": s["k2"], "teal_glow_dim": s["l2"], "lamp_red": s["l"]}


def truss_swap(s):
    return {"steel2": s["a2"], "opt_iron": s["k"], "gunmetal": s["k2"], "orange2": s["a3"], "lamp_amber": s["l"]}


# =============================================================== the lifts

LW, LD, LH = 44, 26, 62          # the whole lift
OPEN = 14                        # half the opening
TOP = 38                         # its height
DOOR_F = 6


def lift_back(s):
    """The car behind the doors: a lit floor, ribbed walls, a rail."""
    m = model(LW, LD, LH, True)
    m.box(-22, -10, 0, 22, 13, 1.5, s["k2"])
    X, Y = K.xy(m)
    in_ = (np.abs(X) < 15) & (Y > -8) & (Y < 9)
    m.col(in_, 1, 2, s["w3"])
    m.col(in_ & (np.abs(np.abs(X) - 13) < 0.6), 1.5, 2, s["l"])
    m.box(-22, 9, 0, 22, 13, 54, s["a2"])                # rear wall
    for sg in (-1, 1):
        a, b = sorted((sg * 15, sg * 22))
        m.box(a, -8, 0, b, 13, 54, s["a2"])
    for x in np.arange(-13, 12, 5):
        m.box(x, 8, 4, x + 4, 9, 40, s["a"])
    m.box(-14, 7.5, 18, 14, 8.5, 20, s["k"])
    for x in (-15, 14):
        m.box(x, 7.5, 3, x + 1, 9, 44, s["l"])
    m.box(-15, -8, 44, 15, 9, 46, s["k2"])               # the car's roof
    m.box(-22, -10, 46, 22, 13, 54, s["k"])
    # winding gear over the shaft
    m.block(-18, -6, 54, -2, 9, 59, s["a2"], r=1.5, top=s["a"])
    m.cylinder((3, 2, 57), 4, 12, "x", s["k2"])
    m.cylinder((5, 2, 57), 4.6, 1.5, "x", s["a3"])
    m.cylinder((11, 2, 57), 4.6, 1.5, "x", s["a3"])
    return m


def lift_front(s):
    """The portal: jambs with light set in them, a deep header with the sign."""
    m = model(LW, 8, LH, True)                           # y -4 (you) .. 4 (the car)
    for sg in (-1, 1):
        a, b = sorted((sg * OPEN, sg * 22))
        m.box(a, -2, 0, b, 3, 54, s["a2"])
        m.box(a + (0 if sg < 0 else 2), -4, 0, b - (2 if sg < 0 else 0), -1, 52, s["a"])
        m.box(min(a, b), -4, 0, max(a, b), -1, 4, s["k2"])
        e = sg * (OPEN + 0.7)
        m.box(min(e - 0.6, e + 0.6), -3, 1, max(e - 0.6, e + 0.6), -1.5, TOP, s["l"])
        for z in (12, 26, 40):
            m.box(min(sg * 17, sg * 22), -4.0, z, max(sg * 17, sg * 22), -3, z + 1, s["k"])
    m.box(-22, -2, TOP, 22, 3, 56, s["a2"])
    m.box(-22, -4, TOP + 1, 22, -1, 55, s["a"])
    m.box(-22, -4, 54, 22, 3, 57, s["k"])
    m.box(-OPEN, -3.5, TOP, OPEN, -1, TOP + 1.5, s["t"])
    m.box(-12, -4, TOP + 4, 12, -3, 52, s["k2"])         # the sign: up and down
    X, Y, Z = m._grid()
    f = (Y < -3) & (Y > -4)
    for x0, up in ((-6, 1), (6, -1)):
        mid = TOP + 9
        h = (Z - mid) * up
        tri = f & (np.abs(X - x0) < (3.5 - h) * 1.05) & (h > -3) & (h < 3.5)
        m.fill(tri, s["l"])
    m.box(-0.5, -4, TOP + 5.5, 0.5, -3.4, TOP + 12.5, s["l2"])
    m.box(-OPEN, -2, 0, OPEN, 3, 1.5, s["k"])            # the sill
    m.box(-OPEN, -1, 1, OPEN, 0, 1.5, s["l2"])
    return m


def lift_door(s, k):
    """Two leaves that slide back behind the jambs."""
    m = model(LW, 3, TOP + 2)
    t = k / (DOOR_F - 1.0)
    for sg in (-1, 1):
        x0 = sg * (OPEN - 0.5) * t
        a, b = sorted((x0, x0 + sg * OPEN))
        lim = 21.5
        a, b = max(a, -lim), min(b, lim)
        m.box(a, -0.5, 1.5, b, 1.5, TOP, s["a2"])
        i0, i1 = a + 1.5, b - 1.5
        m.box(i0, -1.5, 4, i1, 0, 15, s["a"])
        m.box(i0, -1.5, 31, i1, 0, TOP - 2, s["a"])
        m.box(i0, -1.0, 17, i1, 0, 29, s["k2"])          # a window onto the lit car
        m.box(i0 + 1, -1.5, 18, i1 - 1, -0.5, 28, s["l2"])
        e = x0 + sg * 0.6
        m.box(min(x0, e), -1.5, 2, max(x0, e), 0, TOP - 1, s["t"])
    return m


def lift_post(s):
    """The call post: a leaning screen on a stem."""
    m = model(12, 10, 26, True)
    m.block(-5, -4, 0, 5, 4, 2, s["k2"], r=2)
    m.block(-2, -1.5, 2, 2, 2.5, 15, s["a2"], r=1)
    m.box(-0.5, -2, 4, 0.5, -1, 13, s["l"])
    m.block(-5, -3, 14, 5, 3, 24, s["a"], r=1.5)
    m.box(-4, -3.5, 15.5, 4, -2.5, 22.5, s["k2"])
    for z in (16.5, 18.5, 20.5):
        m.box(-3, -4, z, 1.5, -3, z + 1, s["l"])
        m.box(2.2, -4, z, 3.2, -3, z + 1, s["l2"])
    return m


def lift_shaft(s, half):
    """One storey (48 high) of the shaft's back wall, 128 wide, in two halves
    (a texture takes no more)."""
    m = _shaft(s)
    g = m.g[:128] if half == 0 else m.g[128:]
    out = model(64, 16, 48)
    out.g[:] = g
    return out


def _shaft(s):
    m = model(128, 16, 48)
    m.box(-64, 0, 0, 64, 8, 48, s["k2"])
    for x in np.arange(-64, 64, 16):
        m.box(x + 1, -1, 3, x + 15, 1, 21, s["a2"])
        m.box(x + 1, -1, 25, x + 15, 1, 45, s["a2"])
        if (int(x) // 16) % 3 == 0:
            m.box(x + 3, -2, 6, x + 13, 0, 18, s["a"])
        if (int(x) // 16) % 4 == 1:
            for z in np.arange(28, 43, 2.5):
                m.box(x + 3, -2, z, x + 13, 0, z + 1.2, s["k2"])
    m.box(-64, -4, 0, 64, 2, 3, s["k"])                  # the storey's ring beam, lit
    m.box(-64, -4.5, 1, 64, -3.5, 2, s["l"])
    for x in (-34, 30):                                  # the car's rails
        m.box(x, -7, 0, x + 4, 0, 48, s["k"])
        m.box(x + 1, -8, 0, x + 3, -7, 48, "bare_metal")
    for x, c in ((-50, "copper"), (-46, s["a3"]), (47, s["a"]), (52, "copper")):
        m.bar((x, -3, 0), (x, -3, 48), 1.6, c)
        m.box(x - 2.5, -5, 22, x + 2.5, 0, 24, s["k"])
    m.box(-5, -2, 24, 5, 0, 36, s["t"])                  # the storey's plate
    m.box(-4, -2.5, 25, 4, -1.5, 35, s["k2"])
    m.box(-2.5, -3, 27, 2.5, -2, 28.5, s["l"])
    m.box(-2.5, -3, 31, 2.5, -2, 32.5, s["l"])
    return m


def lift_car(s):
    """The open platform you ride on, 64 x 48, rails on three sides."""
    m = model(68, 52, 24, True)
    X, Y = K.xy(m)
    m.block(-32, -24, 1, 32, 24, 5, s["k2"], r=5)
    m.block(-31, -23, 4, 31, 23, 6, s["k"], r=5)
    inn = (np.abs(X) < 28) & (np.abs(Y) < 20)
    m.col(inn, 5, 6.5, s["w"])
    m.col(inn & ((np.abs(X % 14) < 0.5) | (np.abs(Y % 10) < 0.5)), 6, 6.5, s["w2"])
    ring = K.ring_of_rect(m, -28, -20, 28, 20)
    m.col(ring, 6, 6.5, s["l"])
    d = np.hypot(X, Y)
    m.col(np.abs(d - 11) < 0.8, 6, 6.5, s["t"])
    m.box(-28, -25, 2.5, 28, -23, 4, s["l"])             # light under its front lip
    for sg in (-1, 1):
        x = sg * 30
        m.box(x - 1, -21, 16, x + 1, 22, 18, s["a"])
        for y in (-21, -7, 7, 20):
            m.box(x - 0.8, y, 5, x + 0.8, y + 1.6, 16, s["k"])
        m.box(x - 0.5, -20, 8, x + 0.5, 21, 13, s["a2"])
        a, b = sorted((sg * 14, sg * 31))
        m.box(a, 20.5, 16, b, 22.5, 18, s["a"])
        m.box(a, 21, 8, b, 22, 13, s["a2"])
        m.box(a if sg > 0 else b - 1.5, 21, 5, a + 1.5 if sg > 0 else b, 22.5, 16, s["k"])
    m.block(-13, 18, 5, 13, 23, 12, s["a2"], r=1.5, top=s["a"])   # the drive housing
    m.box(-9, 17.5, 7, 9, 18.5, 10, s["l2"])
    m.block(20, -4, 6, 27, 3, 17, s["a"], r=1.5)         # the control stand
    m.box(21, -5, 11, 26, -3.5, 16, s["l2"])
    return m


CW, CD = 80, 64                 # the cargo lift: five tiles by four


def lift_cargo(s):
    """A dock's cargo lift: a ribbed platform in the dock's own stripes, its
    top level with the floor."""
    if s is S["white"]:                                                # ivory plates would glare
        s = dict(s, f="hdeck", f2="gunmetal2", f3="hdeck3", k2="ivory2")
    m = model(CW, CD, 8)
    X, Y = K.xy(m)
    full = np.ones_like(X, bool)
    m.col((np.abs(X) < 37) & (np.abs(Y) < 29), 0, 3, s["k2"])          # girders
    m.col(full, 3, 7, s["k"])
    m.col(full, 7, 7.5, s["f2"])
    deck = (np.abs(X) < 38.5) & (np.abs(Y) < 30.5)
    m.col(deck, 7, 8, s["f"])
    m.col(deck & (np.abs(Y % 16 - 8) < 0.5), 7.5, 8, s["f2"])          # seams
    m.col(deck & (np.abs(X % 20 - 10) < 0.5), 7.5, 8, s["f2"])
    rib = deck & (np.abs(X) < 30) & (np.abs(Y) < 24) & (np.floor(X / 2) % 2 == 0) & (np.abs(Y % 16 - 8) > 2)
    m.col(rib, 7.5, 8, s["f3"])
    edge = (np.abs(X) > 34) | (np.abs(Y) > 26.5)
    m.col(deck & edge, 7.5, 8, s["t"])                                 # the striped border
    m.col(deck & edge & (np.floor((X + Y) / 4) % 2 == 0), 7.5, 8, s["k2"])
    for x in (-30, 30):                                                # tie-down rings
        for y in (-22, 22):
            m.col(np.abs(np.hypot(X - x, Y - y) - 2) < 0.7, 7.5, 8, "bare_metal")
    m.box(-36, -32, 4.5, 36, -31, 6, s["l"])                           # light under its front lip
    return m


def lift_cargo_wall(s):
    """One storey (48 high) of the shaft's north wall, as wide as the lift."""
    m = model(CW, 8, 48)
    m.box(-40, 0, 0, 40, 4, 48, s["k2"])
    for x in np.arange(-40, 40, 16):
        m.box(x + 1, -1, 5, x + 15, 1, 23, s["a2"])
        m.box(x + 1, -1, 27, x + 15, 1, 46, s["a2"])
    m.box(-40, -3, 0, 40, 1, 3, s["k"])                                # the ring beam, lit
    m.box(-40, -3.5, 1, 40, -2.5, 2, s["l"])
    for x in (-27, 23):                                                # guide rails
        m.box(x, -3, 0, x + 4, 0, 48, s["k"])
        m.box(x + 1, -4, 0, x + 3, -3, 48, "bare_metal")
    for z in np.arange(8, 48, 8):
        m.box(-6, -2, z, 6, 0, z + 2, s["t"] if int(z) % 16 == 0 else s["a"])
    return m


def lift_cargo_rail(s):
    """The rail round the opening on three sides, a lit post at each corner."""
    m = model(CW + 8, CD + 8, 20, True)
    X, Y = K.xy(m)
    lip = ((np.abs(X) > 40) | (np.abs(Y) > 32)) & (np.abs(X) < 43) & (np.abs(Y) < 35)
    m.col(lip, 0, 1.5, s["t"])
    m.col(lip & (np.floor((X + Y) / 4) % 2 == 0), 0, 1.5, s["k2"])
    for sx in (-1, 1):
        for y in (-33.5, 33.5):
            m.block(sx * 41.5 - 2.5, y - 2, 0, sx * 41.5 + 2.5, y + 2, 15, s["a"], r=1)
            m.box(sx * 41.5 - 2, y - 2.5, 3, sx * 41.5 + 2, y + 2.5, 5, s["k2"])
            m.box(sx * 41.5 - 1.5, y - 1.5, 15, sx * 41.5 + 1.5, y + 1.5, 18, s["l"])
        x = sx * 41.5
        for z in (6, 11):
            m.box(x - 0.8, -32, z, x + 0.8, 32, z + 1.5, s["a"])
        for y in (-16, 0, 16):
            m.box(x - 1, y - 1, 0, x + 1, y + 1, 12.5, s["k"])
    for z in (6, 11):
        m.box(-39, 32.7, z, 39, 34.3, z + 1.5, s["a"])
    for x in (-20, 0, 20):
        m.box(x - 1, 32.5, 0, x + 1, 34.5, 12.5, s["k"])
    return m


def rescue_board(s):
    """The board behind a rescue desk: two posts, a panel with a lit cross and
    a lamp over the counter. In the station's own metal."""
    m = model(48, 14, 46, True)
    for sg in (-1, 1):
        a, b = sorted((sg * 19, sg * 23))
        m.box(a, 1, 0, b, 5, 42, s["a2"])
        m.box(min(sg * 18, sg * 24), 0, 0, max(sg * 18, sg * 24), 6, 3, s["k2"])
    m.box(-20, 2, 3, 20, 4.5, 40, s["a2"])
    m.box(-18.5, 1.5, 5, 18.5, 3, 22, s["a"])
    m.box(-18.5, 1.5, 24, 18.5, 3, 39, s["k2"])
    m.box(-18.5, 1, 22.5, 18.5, 2.5, 23.5, "lamp_green")
    m.box(-4.5, 0.5, 30, 4.5, 2, 33, "lamp_green")                     # the cross
    m.box(-1.5, 0.5, 27, 1.5, 2, 36, "lamp_green")
    for sg in (-1, 1):
        for z in (28, 31, 34):
            m.box(min(sg * 8, sg * 16), 1, z, max(sg * 8, sg * 16), 2, z + 1, "lamp_green_dim")
    m.box(-24, -6, 41, 24, 6, 44, s["a"])                              # the canopy
    m.box(-24, -6.5, 41, 24, -5.5, 43, s["t"])
    m.box(-18, -3, 40.5, 18, -1.5, 41, s["l"])
    return m


PIECES = {"plate": lambda s: plate(s, 0), "plate_v2": lambda s: plate(s, 1), "plate_v3": lambda s: plate(s, 2),
          "tile": lambda s: tile(s, 0), "tile_v2": lambda s: tile(s, 1),
          "walk": lambda s: walk(s, 0), "walk_v2": lambda s: walk(s, 1), "walk_v3": lambda s: walk(s, 2), "line": line,
          "bed": lambda s: bed(s, 0), "bed_v2": lambda s: bed(s, 1), "rim": rim, "corner": corner, "haz": haz, "pad": pad,
          "div": lambda s: div(s, 0), "div_v2": lambda s: div(s, 1), "pillar": pillar, "tower": tower,
          "wall": lambda s: wall(s, 0), "wall_v2": lambda s: wall(s, 1), "wall_v3": lambda s: wall(s, 2),
          "truss": lambda s: recoloured(lambda: BD.truss(0), truss_swap(s)), "truss_v2": lambda s: recoloured(lambda: BD.truss(1), truss_swap(s)),
          "truss_v3": lambda s: recoloured(lambda: BD.truss(2), truss_swap(s)),
          "frame": lambda s: recoloured(DK.frame, door_swap(s))}
for _i in range(4):
    PIECES["slat_%d" % _i] = lambda s, i=_i: recoloured(lambda: DK.slat(i), door_swap(s))
LIFTS = {"back": lift_back, "front": lift_front, "post": lift_post, "shaft_0": lambda s: lift_shaft(s, 0), "shaft_1": lambda s: lift_shaft(s, 1), "car": lift_car,
         "cargo": lift_cargo, "cargo_wall": lift_cargo_wall, "cargo_rail": lift_cargo_rail, "rescue": rescue_board}
for _i in range(DOOR_F):
    LIFTS["door_%d" % _i] = lambda s, i=_i: lift_door(s, i)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for st, s in S.items():
        for pre, kit in (("hg", PIECES), ("lf", LIFTS)):
            for p, build in kit.items():
                if want and not any(w in (st, p, st + "/" + p, pre) for w in want):
                    continue
                m = build(s)
                nm = "vx_%s_%s_%s" % (pre, st, p)
                man = DK.put(m, nm)
                if st != "yard":                         # the shapes are the same: keep one style's .vox
                    for f in glob.glob(os.path.join(SOURCE, nm + ".vox")) + glob.glob(os.path.join(SOURCE, nm + "_c[0-9]*.vox")):
                        os.remove(f)
                if isinstance(man, dict):                # (a door's wide pieces print their own line)
                    print(st, p, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"] * (1 + man["depth"]), man["h"])


if __name__ == "__main__":
    main()
