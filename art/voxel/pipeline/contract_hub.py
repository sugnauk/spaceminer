"""Galaxy at Large: CONTRACT HUB kit (stations/contract_hub.gd). Where crews
pick up work: a wall of live screens, a hologram table with the job turning
over it, and the kit people bring. Fine voxels, axes and livery rules as in
showroom.py ("orange" and "orange2" take the shop's livery).

Run from the repo root:
    python3 art/voxel/pipeline/contract_hub.py [names...] [--fast]

vx_ch_wall_map     back wall, 120 wide: a star chart between job screens
vx_ch_wall_den     back wall: a neon sign, servers, shelves of odd trophies
vx_ch_wall_wanted  back wall: a row of wanted faces, a kill count, lockers
vx_ch_table        round hologram table; its lens is TABLE_BED up
vx_ch_holo_*       what turns over it: world, ship, base, skull (a target)
vx_ch_desk         the fixer's console, screens floating over it
vx_ch_desk_low     the dispatcher's console, for the side of the stage
vx_ch_stand        a tall table to lean on: drinks, a slate, a small hologram
vx_ch_servers      a rack of blinking servers trailing cable
vx_ch_guns         a gun case stood open: rifles, magazines, a helmet
vx_ch_bench        a kit bench: a rifle in pieces, charges, a med pack
vx_ch_bike         a hunter's hover bike on its stand
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V as F  # noqa: E402
from street import text  # noqa: E402

TABLE_BED = 9
TAU = math.tau
WALL_W, WALL_H = 120, 30
FONT = {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01111 10000 10000 10000 10000 10000 01111", "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "I": "111 010 010 010 010 010 111", "J": "00111 00010 00010 00010 00010 10010 01100",
    "N": "10001 11001 11001 10101 10011 10011 10001", "O": "01110 10001 10001 10001 10001 10001 01110",
    "R": "11110 10001 10001 11110 10100 10010 10001", "S": "01111 10000 10000 01110 00001 00001 11110",
    "T": "11111 00100 00100 00100 00100 00100 00100", "W": "10001 10001 10001 10101 10101 11011 10001",
    "X": "10001 10001 01010 00100 01010 10001 10001"}


def grid(m):
    return m._grid()


def words(m, s, x, z, y, mat, px=0.5, deep=0.5):
    """Letters px world voxels a dot, on the south face at y, left to right."""
    for ch in s:
        rows = FONT[ch].split() if ch in FONT else ["000"] * 7
        for r, bits in enumerate(rows):
            for c, b in enumerate(bits):
                if b == "1":
                    m.box(x + c * px, y - deep, z + (6 - r) * px, x + (c + 1) * px, y, z + (7 - r) * px, mat)
        x += (len(rows[0]) + 1) * px
    return x


def width(s, px=0.5):
    return sum((len(FONT[c].split()[0]) if c in FONT else 3) + 1 for c in s) * px - px


def screen(m, x0, x1, z0, z1, y, glow, bg="umbra_black2"):
    """A panel standing off the wall: dark glass, a lit rim, corner clamps."""
    m.box(x0 - 0.5, y, z0 - 0.5, x1 + 0.5, y + 1.5, z1 + 0.5, "gunmetal2")
    m.box(x0, y - 0.5, z0, x1, y, z1, glow)
    m.box(x0 + 0.5, y - 0.5, z0 + 0.5, x1 - 0.5, y, z1 - 0.5, bg)
    for x in (x0 - 0.5, x1 - 0.5):
        for z in (z0 - 0.5, z1 - 0.5):
            m.box(x, y - 1, z, x + 1, y, z + 1, "steel2")
    return y - 0.5


def face(m, cx, z0, y, main, dim, seed, h=9.0):
    """A head and shoulders on a screen, bracketed like a gunsight."""
    X, Y, Z = grid(m)
    rnd = random.Random(seed)
    on = (Y > y - 0.5) & (Y < y)
    u, w = (X - cx) / h, (Z - z0) / h
    jaw = rnd.uniform(0.17, 0.22)
    head = (u / jaw) ** 2 + ((w - 0.62) / 0.25) ** 2 < 1
    body = (np.abs(u) < 0.42 - np.clip(w - 0.1, 0, 1) * 0.9) & (w > 0) & (w < 0.36)
    m.fill(on & body, dim)
    m.fill(on & head, main)
    kind = seed % 5
    if kind == 0:                                              # a visor
        m.fill(on & head & (np.abs(w - 0.64) < 0.06), "umbra_black2")
    elif kind == 1:                                            # horns
        m.fill(on & (np.abs(np.abs(u) - 0.2 - (w - 0.75) * 0.25) < 0.045) & (w > 0.72) & (w < 1), main)
        m.fill(on & head & (np.abs(np.abs(u) - 0.08) < 0.04) & (np.abs(w - 0.64) < 0.05), "umbra_black2")
    elif kind == 2:                                            # a mohawk and a scar
        m.fill(on & (np.abs(u) < 0.06) & (w > 0.8) & (w < 1.02), main)
        m.fill(on & head & (np.abs(np.abs(u) - 0.08) < 0.04) & (np.abs(w - 0.66) < 0.04), "umbra_black2")
        m.fill(on & head & (np.abs(u - 0.05 - (w - 0.6) * 0.3) < 0.025) & (w < 0.62), "umbra_black2")
    elif kind == 3:                                            # a respirator
        m.fill(on & head & (w < 0.56), dim)
        m.fill(on & head & (np.abs(np.abs(u) - 0.09) < 0.05) & (np.abs(w - 0.67) < 0.05), "umbra_black2")
    else:                                                      # long hair
        m.fill(on & (np.abs(np.abs(u) - 0.2) < 0.05) & (w > 0.32) & (w < 0.76), dim)
        m.fill(on & head & (np.abs(np.abs(u) - 0.08) < 0.04) & (np.abs(w - 0.64) < 0.04), "umbra_black2")


def brackets(m, x0, x1, z0, z1, y, mat, n=2.0):
    for x, s in ((x0, 1), (x1, -1)):
        for z, t in ((z0, 1), (z1, -1)):
            m.box(min(x, x + s * n), y - 0.5, min(z, z + t * 0.5), max(x, x + s * n), y, max(z, z + t * 0.5), mat)
            m.box(min(x, x + s * 0.5), y - 0.5, min(z, z + t * n), max(x, x + s * 0.5), y, max(z, z + t * n), mat)


def readout(m, x0, x1, z0, z1, y, mat, dim, seed):
    """Rows of figures with a bar here and there."""
    rnd = random.Random(seed)
    z = z1 - 1.0
    while z > z0:
        if rnd.random() < 0.3:
            m.box(x0, y - 0.5, z, x1, y, z + 0.5, dim)
            m.box(x0, y - 0.5, z, x0 + (x1 - x0) * rnd.uniform(0.2, 0.9), y, z + 0.5, mat)
        else:
            text(m, x0, x1 - rnd.uniform(0, (x1 - x0) * 0.4), z, y - 0.5, dim if rnd.random() < 0.6 else mat, rnd.randint(0, 9999), 0.5)
        z -= 1.5


def backing(seed, trim="neon_cyan"):
    """The bare wall: ribbed dark plate, conduits, a lit skirting, a fascia."""
    m = F.Model(WALL_W, 10, WALL_H)
    m.soft = False
    h = WALL_W / 2
    rnd = random.Random(seed)
    m.box(-h, 2, 0, h, 5, WALL_H, "umbra_black")
    X, Y, Z = grid(m)
    m.fill((Y > 2) & (Y < 2.5) & (np.mod(X + h, 7.5) < 0.5) & (m.g > 0), "umbra_black2")
    m.box(-h, 0.5, 0, h, 2, 2.5, "gunmetal2")
    m.box(-h, 0, 1, h, 0.5, 1.5, trim)
    for z, c in ((27, "gunmetal"), (28.2, "copper"), (25.9, "gunmetal2")):
        m.bar((-h, 1.4, z), (h, 1.4, z), 0.55, c)
    for x in np.arange(-h + 5, h, 11):
        m.box(x, 0.4, 25, x + 1, 2, 29.4, "steel2")
    for _ in range(12):                                        # loose cable between the clamps
        x = rnd.uniform(-h + 2, h - 14)
        m.sag((x, 1.2, 26), (x + rnd.uniform(6, 13), 1.2, 26), rnd.uniform(1, 3), 0.3, rnd.choice(("dark", "war_red2", "blue2", "olive2")))
    m.box(-h, 0, 29, h, 5, WALL_H, "gunmetal2")
    m.box(-h, -0.5, 29, h, 0, 29.5, "orange")
    return m


def build_wall_map():
    m = backing(3)
    X, Y, Z = grid(m)
    y = screen(m, -25, 25, 4, 25, 0, "neon_cyan")                   # the star chart
    on = (Y > y - 0.5) & (Y < y) & (np.abs(X) < 24) & (Z > 5) & (Z < 24)
    m.fill(on & ((np.mod(X + 60, 6) < 0.5) | (np.mod(Z, 6) < 0.5)), "engine_halo")
    d = np.hypot(X + 9, Z - 14)
    m.fill(on & (d < 5.6), "blue2")
    land = np.sin(X * 0.9 + 1) + np.sin(Z * 1.1 + X * 0.4) > 0.5
    m.fill(on & (d < 5.6) & land, "helix_cyan")
    m.fill(on & (np.abs(d - 5.6) < 0.3), "helix_cyan")
    e = np.hypot((X + 9) / 11, (Z - 14 - (X + 9) * 0.25) / 2.6)
    m.fill(on & (np.abs(e - 1) < 0.06) & ~((d < 5.6) & (Z > 14 + (X + 9) * 0.25)), "neon_cyan2")
    pts = [(-5, 17), (4, 20), (11, 15.5), (17, 18.5), (20, 9)]
    for a, b in zip(pts, pts[1:]):
        m.bar((a[0], y - 0.2, a[1]), (b[0], y - 0.2, b[1]), 0.3, "neon_amber")
    for x, z in pts[1:-1]:
        m.dot(x, y - 0.2, z, "helix_white", 0.7)
    brackets(m, 17.5, 22.5, 6.5, 11.5, y, "neon_red", 1.5)
    m.dot(20, y - 0.2, 9, "neon_red", 0.9)
    readout(m, 3, 12, 6, 11.5, y, "neon_cyan", "neon_cyan2", 5)
    for side in (-1, 1):                                       # each side: a face, a list, a small map
        for k, (w, glow, main, dim) in enumerate(((11, "neon_pink", "neon_pink", "neon_pink2"), (14, "neon_cyan2", "neon_cyan", "neon_cyan2"))):
            cx = side * (33.5 + k * 15.5)
            x0, x1 = cx - w / 2, cx + w / 2
            y = screen(m, x0, x1, 11.5, 25, 0, glow)
            if k == 0:
                face(m, cx, 12.5, y, main, dim, 2 + (side + 1) // 2, 11)
                brackets(m, x0 + 1, x1 - 1, 12.5, 24, y, "helix_white", 1.5)
            else:
                readout(m, x0 + 1, x1 - 1, 12.5, 24, y, main, dim, 11 + side)
            y = screen(m, x0, x1, 4, 10, 0, dim)
            readout(m, x0 + 1, x1 - 1, 5, 9.5, y, main, dim, 21 + side + k)
    return m


def neon(m, pts, mat, y, r=0.55):
    for a, b in zip(pts, pts[1:]):
        m.bar((a[0], y, a[1]), (b[0], y, b[1]), r, mat)


def build_wall_den():
    m = backing(9, "neon_pink")
    X, Y, Z = grid(m)
    # the sign: JOBS in a tube frame, a gunsight either side
    s, px = "JOBS", 1.5
    w = width(s, px)
    m.box(-w / 2 - 4, 0.5, 11, w / 2 + 4, 2, 25, "umbra_violet")
    m.box(-w / 2 - 3.5, 0, 11.5, w / 2 + 3.5, 0.5, 24.5, "umbra_black2")
    words(m, s, -w / 2, 12.6, -0.5, "neon_pink", px, 0.5)
    fx, fz0, fz1 = w / 2 + 5, 10, 26
    neon(m, [(-fx + 2, fz0), (fx, fz0), (fx, fz1 - 2), (fx - 2, fz1), (-fx, fz1), (-fx, fz0 + 2), (-fx + 2, fz0)], "neon_violet", -0.2, 0.45)
    for sx in (-1, 1):
        cx = sx * (w / 2 + 12)
        r = np.hypot(X - cx, Z - 18)
        on = (Y > -0.6) & (Y < 0.4)
        m.fill(on & (np.abs(r - 4.4) < 0.45), "neon_cyan")
        m.fill(on & (((np.abs(X - cx) < 0.4) | (np.abs(Z - 18) < 0.4)) & (r > 2.4) & (r < 6.2)), "neon_cyan")
        m.fill(on & (r < 0.9), "neon_red")
        y = screen(m, cx - 5, cx + 5, 4, 9.5, 0, "neon_cyan2")
        readout(m, cx - 4, cx + 4, 5, 9, y, "neon_cyan", "neon_cyan2", 31 + sx)
    # shelves of trophies and gear under violet strips
    rnd = random.Random(12)
    for sx in (-1, 1):
        x0, x1 = (-58, -39) if sx < 0 else (39, 58)
        for z in (4, 11, 18):
            m.box(x0, -2.5, z - 0.5, x1, 2, z, "gunmetal")
            m.box(x0, -2.5, z - 1, x1, -2, z - 0.5, "neon_violet")
            m.box(x0, 1.5, z, x1, 2, z + 5.5, "umbra_violet")
            x = x0 + 1
            while x < x1 - 3:
                k = rnd.randint(0, 4)
                if k == 0:                                      # a helmet
                    m.ellipsoid((x + 1.8, -0.4, z + 1.9), (1.8, 1.7, 2), rnd.choice(("white2", "opt_iron", "olive", "war_red")))
                    m.box(x + 0.6, -2.2, z + 1.4, x + 3, -1.4, z + 2.4, rnd.choice(("neon_cyan", "neon_amber", "umbra_black")))
                    x += 4.6
                elif k == 1:                                    # data cores
                    for q in range(3):
                        m.box(x + q * 1.4, -1.6, z, x + q * 1.4 + 1, 0.6, z + 3.4, "umbra_black2")
                        m.box(x + q * 1.4, -1.9, z + 2, x + q * 1.4 + 1, -1.4, z + 2.8, rnd.choice(("neon_cyan", "neon_pink", "neon_amber")))
                    x += 5
                elif k == 2:                                    # a jar with something in it
                    m.cylinder((x + 1.4, -0.4, z), 1.4, 4, "z", rnd.choice(("teal2", "green_glow_dim")))
                    m.dot(x + 1.4, -1.4, z + 2, "green_glow", 0.7)
                    m.cylinder((x + 1.4, -0.4, z + 4), 1.5, 0.6, "z", "steel2")
                    x += 3.8
                elif k == 3:                                    # a strongbox
                    m.block(x, -2, z, x + 4.5, 0.8, z + 3, "opt_iron2", 0.4, "opt_iron")
                    m.box(x + 1.8, -2.3, z + 1, x + 2.8, -1.8, z + 2, "lamp_green")
                    x += 5.5
                else:                                           # a pistol on a stand
                    m.box(x, -0.8, z + 2.6, x + 4, 0.2, z + 3.8, "gunmetal")
                    m.box(x + 2.6, -0.8, z + 1, x + 3.8, 0.2, z + 2.8, "wood_warm2")
                    m.box(x + 1.4, -0.4, z, x + 2, 0, z + 2.6, "steel2")
                    x += 5
    return m


def build_wall_wanted():
    m = backing(5, "neon_red2")
    X, Y, Z = grid(m)
    s, px = "WANTED", 1.0
    w = width(s, px)
    for k in range(6):                                          # six faces, one struck out, one in the sights
        cx = -50 + k * 20
        big = k in (2, 3)
        x0, x1 = cx - (9 if big else 7.5), cx + (9 if big else 7.5)
        z1 = 15.5 if big else 23.5
        hot = k == 3
        glow = "neon_red" if hot else "neon_red2" if k in (0, 5) else "neon_amber" if big else "neon_amber2"
        main = "neon_red" if hot else "neon_amber"
        dim = "neon_red2" if hot else "neon_amber2"
        y = screen(m, x0, x1, 4, z1, 0, glow)
        face(m, cx - 2.5, 7.5, y, main, dim, k + (0 if k != 3 else 3), z1 - 8.5)
        readout(m, cx + 2.6, x1 - 1, 9.5, z1 - 1, y, main, dim, 41 + k)
        for q in range(3):                                     # what they are worth
            m.box(x0 + 1.5 + q * 2.6, y - 0.5, 5, x0 + 3.3 + q * 2.6, y, 6.5, "helix_white" if q < 1 + k % 4 else dim)
        if k == 1:
            neon(m, [(x0 + 1.5, 6), (x1 - 1.5, z1 - 2)], "neon_red", y - 0.3)
            neon(m, [(x0 + 1.5, z1 - 2), (x1 - 1.5, 6)], "neon_red", y - 0.3)
        if hot:
            brackets(m, x0 + 0.8, cx + 2.2, 7.2, z1 - 0.8, y, "helix_white", 2)
    m.box(-w / 2 - 2, 0, 16.6, w / 2 + 2, 1, 25.4, "umbra_black2")
    words(m, s, -w / 2, 17.5, 0, "neon_red", px, 0.5)
    return m


def build_table():
    """A drum on a dark plinth, a ring of consoles, a lens that projects."""
    m = F.Model(44, 44, TABLE_BED + 3)
    m.soft = False
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    a = np.mod(np.arctan2(Y, X) / TAU, 1)
    m.fill((r < 15) & (Z < 1), "umbra_black2")
    m.fill((np.abs(r - 14.6) < 0.5) & (Z < 1), "neon_cyan")
    m.fill((r < 12.5 + (Z - 1) * 0.35) & (Z > 1) & (Z < 6), "gunmetal2")
    m.fill((r > 12) & (np.mod(a * 16, 1) < 0.22) & (Z > 1.5) & (Z < 5.5) & (m.g > 0), "neon_cyan2")
    oct_ = np.maximum(r * np.cos((np.mod(a * 8, 1) - 0.5) * TAU / 8), 0)
    m.fill((oct_ < 20) & (Z > 6) & (Z < 8.5), "gunmetal")
    m.fill((oct_ < 20) & (oct_ > 19.4) & (Z > 7) & (Z < 7.6), "neon_cyan")
    m.fill((oct_ < 19.6) & (Z > 8.5) & (Z < 9), "steel2")
    seg = np.mod(a * 8, 1)
    pan = (oct_ < 18.8) & (oct_ > 13.4) & (seg > 0.09) & (seg < 0.91) & (Z > 8.5) & (Z < 9)
    m.fill(pan, "umbra_black2")
    k = np.floor(a * 8).astype(int)
    m.fill(pan & (np.abs(oct_ - 17.6) < 0.4) & (seg > 0.18) & (seg < 0.3 + 0.12 * (k % 4)), "neon_cyan")
    m.fill(pan & (np.abs(oct_ - 16.2) < 0.3) & (seg > 0.18) & (seg < 0.75), "neon_cyan2")
    m.fill(pan & (np.abs(oct_ - 14.9) < 0.4) & (seg > 0.55) & (seg < 0.78), "neon_pink")
    m.fill(pan & (k % 3 == 1) & (np.abs(oct_ - 14.9) < 0.4) & (seg > 0.2) & (seg < 0.36), "neon_amber")
    m.fill((r < 13) & (Z > 7.5), 0)
    m.fill((r < 13) & (Z > 7) & (Z < 7.5), "umbra_black2")
    for q in (12, 8.4, 4.6):
        m.fill((np.abs(r - q) < 0.3) & (Z > 7) & (Z < 7.5), "neon_cyan" if q > 11 else "neon_cyan2")
    m.fill((r < 2) & (Z > 7) & (Z < 8), "helix_cyan")
    m.cylinder((15.8, -10.2, 9), 1.0, 2, "z", "ivory")          # someone's coffee
    return m


def _holo(sx, sy, sz):
    m = F.Model(sx, sy, sz)
    m.soft = False
    return m


def build_holo_world():
    """A planet drawn in light: land, a grid, an orbit and the target."""
    m = _holo(34, 34, 26)
    X, Y, Z = grid(m)
    z = Z - 13
    r = np.sqrt(X ** 2 + Y ** 2 + z ** 2)
    shell = np.abs(r - 9) < 0.45
    lat = np.arcsin(np.clip(z / 9, -1, 1))
    lon = np.arctan2(Y, X)
    lines = (np.abs(np.mod(lat / (TAU / 16) + 0.5, 1) - 0.5) < 0.09) | (np.abs(np.mod(lon / (TAU / 12), 1) - 0.5) < 0.05)
    m.fill(shell, "engine_halo")
    land = np.sin(lon * 3 + 1) + np.sin(lat * 5 + lon * 2) + np.sin(lon * 5 - lat * 3) * 0.6 > 0.45
    m.fill(shell & lines, "neon_cyan2")
    m.fill(shell & land, "helix_cyan")
    m.fill(shell & land & lines, "neon_cyan")
    q = np.hypot(X, Y)
    m.fill((np.abs(q - 14.5) < 0.35) & (np.abs(z - X * 0.25) < 0.4), "neon_cyan")
    m.block(13, -1, 16, 15.6, 1, 17.6, "helix_white", 0.4)
    m.bar((6, -5, 17), (9, -8, 22), 0.35, "neon_red")
    m.dot(9.3, -8.3, 22.6, "neon_red", 1.3)
    return m


def build_holo_ship():
    """A freighter in light, its engine picked out."""
    m = _holo(40, 18, 14)
    m.block(-13, -3, 4, 8, 3, 8, "engine_halo", 1)
    m.bar((8, 0, 6), (17, 0, 6), 3, "neon_cyan2", r2=1)
    for x in (-10, -4.5, 1):
        m.block(x, -6, 3.5, x + 4.4, 6, 8.5, "neon_cyan2", 0.6)
        m.box(x + 1.8, -6.3, 3.5, x + 2.4, 6.3, 9, "neon_cyan")
    m.block(9, -1.6, 8, 13, 1.6, 9.6, "helix_cyan", 0.6)
    for y in (-4, 4):
        m.cylinder((-17, y, 6), 2, 5, "x", "neon_red2")
        m.cylinder((-17.6, y, 6), 1.4, 1, "x", "neon_red")
    brackets(m, -19, -11, 1, 11, -7, "neon_red", 2)
    return m


def build_holo_base():
    """A compound on a patch of ground, the way in marked."""
    m = _holo(32, 32, 16)
    X, Y, Z = grid(m)
    q = np.maximum(np.abs(X), np.abs(Y))
    g = 1.6 + np.sin(X * 0.35) + np.cos(Y * 0.4 + 1)
    m.fill((q < 15) & (np.abs(Z - g) < 0.4) & ((np.mod(X + 40, 3) < 0.5) | (np.mod(Y + 40, 3) < 0.5)), "engine_halo")
    for x0, y0, x1, y1, h, c in ((-10, -2, -1, 9, 7, "neon_cyan2"), (1, 1, 9, 9, 5, "neon_cyan2"), (-8, -10, 0, -5, 4, "neon_cyan2"), (4, -8, 10, -3, 9, "neon_pink2")):
        m.box(x0, y0, 2, x1, y1, 2 + h, "engine_halo")
        for x in (x0, x1 - 0.5):
            for y in (y0, y1 - 0.5):
                m.box(x, y, 2, x + 0.5, y + 0.5, 2 + h, "neon_cyan")
        m.box(x0, y0, 1.6 + h, x1, y1, 2 + h, c)
        m.box(x0 + 1, y0 + 1, 1.6 + h, x1 - 1, y1 - 1, 2 + h, "engine_halo")
    m.dot(7, -5.5, 13, "neon_red", 1.4)
    for a, b in (((-14, -13), (-3, -13)), ((-3, -13), (2, -7)), ((2, -7), (4, -6))):
        m.bar((a[0], a[1], 3.4), (b[0], b[1], 3.4), 0.4, "neon_amber")
    return m


def build_holo_mark():
    """A bounty: a helmeted head in the sights."""
    m = _holo(26, 26, 24)
    X, Y, Z = grid(m)
    head = (X / 5) ** 2 + (Y / 5.4) ** 2 + ((Z - 15) / 6) ** 2
    m.fill(head < 1, "neon_pink2")
    m.fill((head < 1) & (np.mod(Z, 2) < 0.5), "neon_pink")
    m.fill((np.abs(head - 1) < 0.24) & (Y < -1) & (np.abs(Z - 15.5) < 1.4), "helix_cyan")
    m.fill(((X / 10) ** 2 + (Y / 5) ** 2 + ((Z - 4) / 6) ** 2 < 1) & (Z > 3), "neon_pink2")
    m.fill(((X / 10) ** 2 + (Y / 5) ** 2 + ((Z - 4) / 6) ** 2 < 1) & (Z > 3) & (np.mod(Z, 2) < 0.5), "neon_pink")
    r = np.hypot(X, Y)
    m.fill((np.abs(r - 11.5) < 0.35) & (np.abs(Z - 13) < 0.3), "neon_red")
    for k in range(4):
        a = k * TAU / 4
        m.bar((math.cos(a) * 9.5, math.sin(a) * 9.5, 13), (math.cos(a) * 12.4, math.sin(a) * 12.4, 13), 0.4, "neon_red")
    return m


def build_desk():
    """The fixer's console: an angled slab with a lit edge, three screens
    floating over it, a slate, a stack of credit chips, a drink."""
    m = F.Model(52, 22, 22)
    m.soft = False
    X, Y, Z = grid(m)
    bow = -7 + (np.abs(X) / 25) ** 2 * 6                         # the front bows toward you
    slab = (np.abs(X) < 25) & (Y > bow) & (Y < bow + 11)
    base = (np.abs(X) < 23.4) & (Y > bow + 1.4) & (Y < bow + 9.6)
    m.fill(base & (Z < 7), "umbra_black")
    m.fill(base & (Y < bow + 1.9) & (Z > 1) & (Z < 6.5) & (np.mod(X + 60, 4) < 0.5), "gunmetal")
    m.fill(base & (Y < bow + 1.9) & (Z > 1) & (Z < 1.5), "neon_pink")
    m.fill(base & (Y < bow + 1.9) & (Z > 3) & (Z < 5.5) & (np.abs(X) < 5), "umbra_black2")
    m.fill(slab & (Z > 7) & (Z < 9), "gunmetal2")
    m.fill(slab & (Y < bow + 0.6) & (Z > 7.5) & (Z < 8.2), "neon_cyan")
    m.fill(slab & (Z > 8.5) & (Z < 9) & (Y > bow + 0.6) & (Y < bow + 10.4), "umbra_black2")
    m.fill(slab & (Z > 8.5) & (Z < 9) & (np.abs(Y - bow - 1.8) < 0.3) & (np.mod(X + 60, 9) < 6), "neon_cyan2")
    for cx, w, g, c, seed in ((-13, 11, "neon_pink", "neon_pink", 3), (1, 14, "neon_cyan", "neon_cyan", 5), (15, 10, "neon_violet", "neon_violet", 7)):
        y = -7 + (cx / 25) ** 2 * 6 + 7.6
        dim = {"neon_pink": "neon_pink2", "neon_cyan": "neon_cyan2", "neon_violet": "umbra_violet"}[c]
        m.bar((cx, y, 9), (cx, y, 11), 0.4, "steel2")
        z0 = 11
        for x0, x1, z1, z2 in ((cx - w / 2, cx + w / 2, z0, z0 + 0.5), (cx - w / 2, cx + w / 2, z0 + 8, z0 + 8.5),
                               (cx - w / 2, cx - w / 2 + 0.5, z0, z0 + 8.5), (cx + w / 2 - 0.5, cx + w / 2, z0, z0 + 8.5)):
            m.box(x0, y, z1, x1, y + 0.5, z2, g)
        m.box(cx - w / 2 + 0.5, y + 0.2, z0 + 0.5, cx + w / 2 - 0.5, y + 0.6, z0 + 8, "umbra_black2")
        readout(m, cx - w / 2 + 1.5, cx + w / 2 - 1.5, z0 + 1, z0 + 7.5, y + 0.4, c, dim, seed)
    m.block(-22, -1.5, 9, -18, 3, 9.6, "steel2", 0.4)
    m.box(-21.5, -1, 9.5, -18.5, 2.5, 10, "neon_cyan")
    for k, n in enumerate((3, 5, 2)):
        for q in range(n):
            m.cylinder((6.5 + k * 1.8, -5, 9 + q * 0.5), 0.8, 0.45, "z", "corv_gold" if q % 2 else "corv_gold2")
    m.cylinder((21.5, 0, 9), 1, 2.6, "z", "neon_pink2")
    m.cylinder((21.5, 0, 11.4), 1.1, 0.4, "z", "helix_cyan")
    return m


def build_desk_low():
    """The dispatcher's console: a sloped panel of keys, two screens."""
    m = F.Model(28, 16, 21)
    m.soft = False
    X, Y, Z = grid(m)
    m.box(-12, -4, 0, 12, 5, 7, "umbra_black")
    m.box(-12.5, -4.4, 0, 12.5, -3.9, 0.8, "neon_cyan")
    m.fill((np.abs(X) < 13) & (np.abs(Y) < 6.4) & (Z > 7) & (Z < 8.6 + Y * 0.12), "gunmetal")
    for x in np.arange(-11, 11, 2):
        for y in (-4.5, -2.5):
            m.box(x, y, 7.6, x + 1.2, y + 1, 9, ("neon_cyan2", "neon_pink2", "steel2", "neon_amber")[int(x + y * 2) % 4])
    for cx, c, d in ((-6.5, "neon_cyan", "neon_cyan2"), (6.5, "neon_amber", "neon_amber2")):
        m.bar((cx, 3, 8), (cx, 3, 11), 0.5, "steel2")
        y = screen(m, cx - 5.5, cx + 5.5, 11, 19, 2.5, c)
        readout(m, cx - 4.5, cx + 4.5, 12, 18.5, y, c, d, int(cx * 3) + 50)
    return m


def build_stand():
    """A tall table to stand round."""
    m = F.Model(18, 18, 20)
    m.soft = False
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    m.fill((r < 5) & (Z < 0.8), "gunmetal2")
    m.fill((np.abs(r - 4.8) < 0.4) & (Z < 0.8), "neon_pink")
    m.cylinder((0, 0, 0.8), 1.2, 8.4, "z", "steel2")
    m.fill((r < 8) & (Z > 9.2) & (Z < 10.4), "umbra_black")
    m.fill((r < 8) & (r > 7.4) & (Z > 9.6) & (Z < 10.1), "neon_pink")
    m.cylinder((0, 0.6, 10.4), 1.6, 0.6, "z", "gunmetal")
    q = np.sqrt(X ** 2 + (Y - 0.6) ** 2 + (Z - 15.4) ** 2)             # a little world over the lens
    m.fill(q < 2.3, "neon_cyan2")
    m.fill((q < 2.3) & (np.sin(X * 1.7 + 1) + np.sin(Z * 2 + Y) > 0.4), "neon_cyan")
    m.fill((np.abs(np.hypot(X, Y - 0.6) - 3.8) < 0.3) & (np.abs(Z - 15.4 - X * 0.3) < 0.3), "neon_pink")
    for x, y, c in ((-4.6, -3, "neon_cyan"), (4.8, -2.6, "neon_amber"), (3.4, 5, "neon_pink")):
        m.cylinder((x, y, 10.4), 0.9, 2.2, "z", "helix_white2")
        m.cylinder((x, y, 12), 0.8, 0.8, "z", c)
    m.box(-3, -6.4, 10.4, 1.4, -3.8, 10.9, "steel2")
    m.box(-2.6, -6, 10.9, 1, -4.2, 11.2, "neon_cyan2")
    return m


def build_servers():
    m = F.Model(14, 12, 29)
    m.soft = False
    rnd = random.Random(4)
    m.block(-6, -3, 0, 6, 5, 26, "umbra_black", 0.5, "gunmetal2")
    for z in np.arange(1.5, 24.5, 2.6):
        m.box(-5.2, -3.5, z, 5.2, -3, z + 2, "gunmetal2")
        for x in np.arange(-4.6, 1.6, 1):
            m.box(x, -3.7, z + 0.6, x + 0.5, -3.4, z + 1.4, "dark")
        for x in (2.2, 3.2, 4.2):
            m.box(x, -4, z + 0.6, x + 0.6, -3.4, z + 1.2, rnd.choice(("lamp_green", "neon_amber", "neon_cyan", "neon_pink", "gunmetal")))
    for x in (-6.5, 6):
        m.box(x, -3.5, 0, x + 0.5, -3, 26, "neon_violet")
    m.block(-4, -1, 26, 2, 4, 28, "steel2", 0.5)
    for k, c in enumerate(("war_red2", "blue2", "dark")):
        m.bar((3 + k, 0, 26), (5.4 + k * 0.4, -4.4, 0.6), 0.45, c)
    return m


def _rifle(m, x, y, z, body, glow, long=15.0):
    """A rifle stood on its stock against a rack, muzzle up."""
    m.box(x - 0.8, y - 0.6, z, x + 0.8, y + 0.6, z + long * 0.28, "wood_warm2")
    m.box(x - 0.9, y - 0.7, z + long * 0.28, x + 0.9, y + 0.7, z + long * 0.66, body)
    m.box(x - 0.4, y - 0.4, z + long * 0.66, x + 0.4, y + 0.4, z + long, "bare_metal")
    m.box(x + 0.9, y - 0.5, z + long * 0.36, x + 2.1, y + 0.5, z + long * 0.46, "dark")
    m.box(x - 0.4, y - 0.95, z + long * 0.42, x + 0.4, y - 0.6, z + long * 0.6, glow)


def build_guns():
    m = F.Model(26, 13, 27)
    m.soft = False
    m.box(-12, -2, 0, 12, 5, 25, "opt_iron2")
    m.box(-11, -2.1, 1.5, 11, 3.5, 24, 0)
    m.box(-11, 3, 1.5, 11, 3.6, 24, "umbra_black")
    m.box(-11, -1.5, 23.3, 11, -1, 24, "neon_amber")
    m.box(-12.4, -2.4, 0, 12.4, -1.9, 1.2, "hazard")
    for k in range(4):
        _rifle(m, -9 + k * 4.4, 1, 1.6, ("gunmetal", "olive", "opt_iron", "war_red")[k], ("neon_cyan", "neon_amber", "neon_pink", "neon_red")[k], 14 + k % 2 * 2)
    m.box(-11, 0, 8, 7.4, 0.5, 8.8, "steel2")
    m.box(7, -1, 9.4, 11, 3, 10, "steel2")
    m.box(7, -1, 16, 11, 3, 16.6, "steel2")
    m.ellipsoid((9, 0.8, 12.2), (1.9, 1.8, 2.1), "white2")
    m.box(7.6, -1.4, 11.6, 10.4, -0.6, 12.8, "neon_cyan")
    for x in (7.6, 9.4):
        m.box(x, -0.4, 16.6, x + 1.2, 1.4, 19.4, "gunmetal2")
        m.box(x, -0.7, 18.8, x + 1.2, 1.4, 19.4, "brass")
    m.block(7, -1.5, 1.5, 11, 2.8, 6, "olive", 0.4, "olive2")
    text(m, 7.6, 10.4, 3.5, -2, "stencil", 3, 0.7)
    m.box(-15 + 2.2, -5.6, 0.6, -12, -2, 25, "opt_iron")               # the doors, folded back
    m.box(12, -5.6, 0.6, 12.8, -2, 25, "opt_iron")
    return m


def build_bench():
    """A kit bench at waist height."""
    m = F.Model(42, 17, 15)
    m.soft = False
    m.block(-20, -7, 7, 20, 7, 9, "opt_iron", 0.6)
    m.box(-20, -7.4, 7.4, 20, -6.9, 8.2, "hazard")
    for x in np.arange(-20, 20, 2.4):
        m.box(x, -7.5, 7.4, x + 1.1, -6.9, 8.2, "hazard_k")
    for x in (-18.5, 15.5):
        m.box(x, -6, 0, x + 3, 6, 7, "gunmetal2")
    m.box(-15, -4, 1, 15, 5, 1.8, "gunmetal")
    for k, (x, c) in enumerate(((-13, "olive"), (-4, "opt_iron2"), (5, "war_red2"))):
        m.block(x, -3.6, 1.8, x + 7.6, 4, 5.6, c, 0.5)
        m.box(x + 3.2, -4, 3.6, x + 4.4, -3.4, 4.6, ("lamp_green", "neon_amber", "neon_red")[k])
    m.block(-17, -5, 9, 2, 4.5, 9.5, "umbra_black", 0.5)                 # a rifle in pieces on a mat
    m.box(-16, -0.6, 9.5, -11.6, 1, 10.8, "wood_warm2")
    m.box(-10.6, -0.8, 9.5, -4.4, 1.2, 11, "gunmetal")
    m.box(-9.6, -1.1, 10, -6, -0.7, 10.5, "neon_cyan")
    m.bar((-3.6, 0.2, 10.2), (1, 0.2, 10.2), 0.55, "bare_metal")
    for x in (-14, -11.5, -9):
        m.box(x, -4, 9.5, x + 1.4, -2, 10.4, "brass")
    m.bar((-5, -3.2, 9.9), (0, -3, 9.9), 0.4, "steel")
    for x in (5, 8):                                                     # breach charges
        m.block(x, -4, 9, x + 2.4, -1, 10.6, "opt_yellow", 0.4)
        m.box(x + 0.8, -2.9, 10.6, x + 1.6, -2.1, 11.2, "neon_red")
    m.block(12, -5, 9, 18, -0.5, 12, "helix_white", 0.5)
    m.box(14.5, -5.3, 9.8, 15.5, -0.5, 12.2, "red")
    m.box(13.5, -5.3, 10.4, 16.5, -4.9, 11.2, "red")
    m.ellipsoid((8, 3, 11), (2.3, 2.2, 2.4), "opt_iron")
    m.box(6.2, 0.4, 10.4, 9.8, 1.4, 11.8, "neon_red")
    return m


def build_bike():
    """A long low hover bike nose west: cowl, saddle, pods, a lance rack."""
    m = F.Model(46, 18, 17)
    X, Y, Z = grid(m)
    m.bar((-10, 0, 7), (12, 0, 7), 2.4, "gunmetal2")
    m.fill((((X + 10) / 9.5) ** 2 + (Y / 3.4) ** 2 + ((Z - 8.4) / 3.2) ** 2 < 1), "war_red")
    m.fill((((X + 10) / 9.5) ** 2 + (Y / 3.4) ** 2 + ((Z - 8.4) / 3.2) ** 2 < 1) & (np.abs(Y) < 0.6), "ivory")
    m.bar((-18, 0, 7.8), (-20.4, 0, 7), 1.2, "bare_metal", r2=0.5)
    m.block(-19.6, -1.8, 7.6, -18, 1.8, 8.8, "helix_cyan", 0.3)
    m.bar((-9, -3.6, 13), (-6.5, 0, 11), 0.5, "steel2")
    m.bar((-9, 3.6, 13), (-6.5, 0, 11), 0.5, "steel2")
    m.dot(-9, -3.9, 13, "dark", 0.9)
    m.dot(-9, 3.9, 13, "dark", 0.9)
    m.block(-3, -2.2, 9, 8, 2.2, 10.8, "bark2", 1)
    m.block(6, -2.4, 9, 12, 2.4, 12.4, "bark", 1)
    m.block(9, -2.8, 6, 17, 2.8, 9.6, "war_red2", 1)
    for s in (-1, 1):
        for x0, x1 in ((-15, -6), (6, 17)):
            m.cylinder((x0, s * 5.4, 4.6), 2.2, x1 - x0, "x", "gunmetal")
            m.cylinder((x0 - 0.6, s * 5.4, 4.6), 1.7, 1.2, "x", "umbra_black2")
            m.box(x0 + 2, s * 5.4 - 1.2, 2, x1 - 2, s * 5.4 + 1.2, 2.8, "neon_cyan")
            m.bar(((x0 + x1) / 2, s * 4, 5.4), ((x0 + x1) / 2, 0, 7.4), 0.8, "steel2")
        m.cylinder((17, s * 5.4, 4.6), 1.5, 1.6, "x", "neon_pink")
    m.bar((-5, -4.2, 9), (15, -4.2, 9.6), 0.6, "bare_metal")
    m.box(2, -4.9, 8.6, 9, -3.5, 10.2, "olive2")
    for x in (-10, 11):
        m.bar((x, 0, 5), (x, 0, 0.4), 0.7, "steel2")
        m.box(x - 1.5, -3.5, 0, x + 1.5, 3.5, 0.6, "gunmetal2")
    return m


MODELS = {
    "vx_ch_wall_map": build_wall_map, "vx_ch_wall_den": build_wall_den, "vx_ch_wall_wanted": build_wall_wanted,
    "vx_ch_table": build_table, "vx_ch_holo_world": build_holo_world, "vx_ch_holo_ship": build_holo_ship,
    "vx_ch_holo_base": build_holo_base, "vx_ch_holo_mark": build_holo_mark,
    "vx_ch_desk": build_desk, "vx_ch_desk_low": build_desk_low, "vx_ch_stand": build_stand, "vx_ch_servers": build_servers,
    "vx_ch_guns": build_guns, "vx_ch_bench": build_bench, "vx_ch_bike": build_bike,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_ch_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        mdl = MODELS[n]()
        man = mdl.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (mdl.sx, mdl.sy, mdl.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
