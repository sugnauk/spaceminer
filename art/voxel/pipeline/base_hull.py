"""Your home base as seen from space, built from the rooms you own: a roof for
every room, drawn at the same scale as your ship, and the body they stand on.
Laid out by godot/src/stations/base_hull.gd from the rooms inside (home.gd).
Run from the repo root:

    python3 art/voxel/pipeline/base_hull.py [yard|frost|forge|rock ...]

Every home has its own set (vx_roof_<home>_<piece>):
    <room key>   its roof, from the deck up. A room square is CW x CH voxels
    hangar_<n>   a hangar bay's roof with an open well under its landing door
    door_<n><f>  that door's two leaves, f 0 (shut) to 3 (nearly open)
    yard<n>      an open square between the bays; lot<n>: a corner of the works yard
    deck<mask>   half a square of the body, by the sides that join on (base_hull.gd DIRS); 15a, b, c: open deck
All models are 2 world units a voxel.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import spacedock  # noqa: E402
from roof_doors import leaves  # noqa: E402
import voxlib as V  # noqa: E402
from spacedock import Piece  # noqa: E402

TAU = math.tau
CW, CH = 46, 38      # voxels a room square, 2 world units each (base_hull.gd CELL)
SZ, D = 78, 13       # layers worked in; the body is D of them thick, its top level with the flight plane
KEEL = 42            # the body goes on this far under the deck: rooms with lit windows (base_hull.gd THICK is twice D + KEEL)
RISE = 15            # storeys put under every room's roof (base_hull.gd RISE is twice this)
MORE = {"hire": 14, "trophy": 8, "quarters": 8, "paint": 5}      # ... and these stand higher still; no door is ever behind them
FLAT = ("yard0", "yard1", "yard2")      # what stands on the open deck stays low
CUT = 5              # corners taken off every room
# a landing door's half width and half length by bay class, in voxels (base_hull.gd DOOR_R is twice the width)
DOOR = {"s": (15.5, 22), "m": (34, 48), "l": (54, 78), "xl": (84, 118)}

LOOKS = spacedock.LOOKS
LOOKS["yard"] = LOOKS["colony"]
LOOKS["frost"] = LOOKS["concord"]
LOOKS["forge"] = LOOKS["clans"]
# Gallows Rock: tarred iron and old warship plate under red lamps
LOOKS["rock"] = dict(LOOKS["clans"], hull="gunmetal", alt="war_red2", trim="opt_iron2", trim2="ochre2", dark="opt_iron", glow="red_glow",
                     glow2="red_glow_dim", seam="dark", lamp="lamp_red")


def P(style, w, h, seed):
    p = Piece(style, w * CW, h * CH, SZ, 1.0, seed, 2.0)
    p.W, p.H = w * CW / 2 - 1.5, h * CH / 2 - 1.5
    return p


def hall(p, z, mat="hull", rim="trim", ins=1, box=None, lo=D, plates=True):
    b = box or (-p.W, p.W, -p.H, p.H)
    m = p.rect(b[0] + ins, b[1] - ins, b[2] + ins, b[3] - ins)
    p.slab(m, lo, z, mat, rim=rim, bevel=True)
    if plates:
        p.plates(p.inset(m, 2), 11, 8)
    return m


def well(p, cx, cy, hw, hh, z):
    """The shaft under a landing door: a lit pad at the bottom, a marked rim."""
    def box(n):
        return p.rect(cx - hw - n, cx + hw + n, cy - hh - n, cy + hh + n)
    x, y = p.x - cx, p.y - cy
    out = box(6)
    p.pit(out, z)
    p.slab(out, z - 2, z + 1, "hull", top="deck2")
    ring = box(5) & ~box(1.5)
    k = np.floor((x + y + 600) / 3)
    p.top(ring & (np.mod(k, 2) == 0), "hazard")
    p.top(ring & (np.mod(k, 2) == 1), "hazard_k")
    q = box(0)
    p.pit(q, D + 2, "deck2")
    p.top(box(-hw * 0.1) & ~box(-hw * 0.1 - 1.5), "lit")
    p.top(box(-hw * 0.38) & ~box(-hw * 0.38 - 2), "glow2")
    p.top(q & (np.abs(x) < hw * 0.09) & (np.abs(y) < hw * 0.45), "hazard")
    p.top(q & (np.abs(y) < hw * 0.09) & (np.abs(x) < hw * 0.45), "hazard")
    p.top(box(1.5) & ~box(-0.3), "glow2")
    p.lamps([(cx + sx * (hw + 3.2), cy + t * (hh + 3.2)) for sx in (-1, 1) for t in (-1, -0.5, 0, 0.5, 1)]
            + [(cx, cy + s * (hh + 3.2)) for s in (-1, 1)], "lamp_green")


def door(style, cls, f):
    """The two leaves of a landing door, drawn back by f."""
    hw, hh = DOOR[cls]
    p = Piece(style, int(hw * 2) + 2, int(hh * 2) + 2, 5, 1.0, 3, 2.0)
    q, paint = leaves(p.x, p.y, hw, hh, (0.0, 0.34, 0.64, 0.88)[f])
    p.slab(q, 0, 2, "metal2")
    role = {"alt": "metal", "seam": "dark"}
    for m, r in paint:
        p.top(m, role.get(r, r))
    p.export("vx_roof_%s_door_%s%d" % (style, cls, f), 1)


BAY_Z = {"s": 24, "m": 29, "l": 34, "xl": 38}


def r_bay(p, cls):
    (R, L), z = DOOR[cls], BAY_Z[cls]
    hall(p, z, "hull", "trim")
    off = -p.H + L + 6.5 if cls == "s" else 0
    # rails down both sides, machinery in the corners, then the door
    for s in (-1, 1):
        p.slab(p.rect(min(s * (p.W - 6), s * (p.W - 2)), max(s * (p.W - 6), s * (p.W - 2)), -p.H + 3, p.H - 3), z, z + 4, "dark", top="trim2")
    if cls != "s":
        W, H = p.W, p.H
        for s in (-1, 1):                                 # stepped end blocks: machinery one end, power the other
            y0, y1 = sorted((s * (L + 10), s * (H - 3)))
            q = p.rect(-W + 8, W - 8, y0, y1); p.slab(q, z, z + 8, "alt", rim="trim", bevel=True)
            n = int(2 * W / 26)
            for k in range(n):
                x0 = -W + 11 + k * (2 * W - 22) / n; x1 = x0 + (2 * W - 22) / n - 3
                q = p.rect(x0, x1, y0 + 4, y1 - 4)
                if s > 0 and k % 2 == 0: p.solar(q, z + 8)
                elif k % 3 == 1: p.slab(q, z + 8, z + 14, "hull", rim="trim2", bevel=True); p.top(p.inset(q, 3) & (np.mod(np.floor(p.x), 4) < 2), "dim")
                else: p.slab(q, z + 8, z + 11, "dark", rim="metal"); p.greeble(p.inset(q, 2), 10, size=(3, 7), tall=5)
        for k in range(-6, 7):                            # roof beams that run up to the door
            q = p.rect(-W + 8, W - 8, k * 15 - 1.6, k * 15 + 1.6) & ~p.rect(-R - 7, R + 7, -L - 7, L + 7) & (np.abs(p.y) < L + 7)
            p.slab(q, z, z + 5, "trim" if k % 2 else "metal", top="trim2" if k % 2 else "metal2")
        for sx in (-1, 1):                                # tanks, and a control tower on one corner
            for sy in (-1, 1):
                cx, cy = sx * (W - 15), sy * (L - 14 if W - 15 > R + 13 else (L + H + 7) / 2)   # by the door if there is room, or on the end blocks
                if sx > 0 and sy < 0:
                    p.slab(p.ngon(cx, cy, 8, 8, .39), z, z + 18, "hull", rim="trim", bevel=True); p.slab(p.ngon(cx, cy, 10, 8, .39), z + 18, z + 23, "dark", top="hull", rim="trim"); p.g[p.rim(p.ngon(cx, cy, 10, 8, .39)), z + 19:z + 22] = p.c("lit"); p.mast(cx, cy, 3 if cls == "xl" else 10)
                else:
                    p.slab(p.disc(cx, cy, 7), z, z + 9, "alt", rim="trim2"); p.dome(cx, cy, 6, z + 9, 4, "hull", 6, "metal2")
    else:
        q = p.rect(-p.W + 8, p.W - 8, p.H - 13, p.H - 4)
        p.slab(q, z, z + 8, "alt", rim="trim", bevel=True); p.greeble(p.inset(q, 2), 8, size=(2, 6), tall=5)
        p.mast(p.W - 12, p.H - 8, 12)
    well(p, 0, off, R, L, z + 1)
    p.windows(16, z - 2, 4, share=0.6)


def r_core(p):
    z = [(p.W - 1, D, 24, "hull"), (15, 24, 36, "alt"), (11.5, 36, 45, "hull")]
    p.slab(p.rect(-p.W + 1, p.W - 1, -p.H + 1, p.H - 1), D, 18, "dark", rim="metal")
    for r, a, b, m in z:
        q = p.ngon(0, 0, min(r, p.H + 3), 8, 0.39)
        p.slab(q, a, b, m, rim="trim", bevel=True); p.plates(p.inset(q, 2), 9, 7)
    r = p.disc(0, 0, 13)
    p.slab(p.disc(0, 0, 9), 45, 47, "dark", top="glow2")
    p.dome(0, 0, 8, 47, 8, "alt", 8, "glow"); p.greeble(p.disc(0, 0, 20, 16), 8, size=(2, 4), tall=4)
    p.mast(-9, 6, 14)
    p.g[p.rim(p.ngon(0, 0, 11.5, 8, 0.39)), 40:43] = p.c("lit")
    p.windows(16, 36, 4, share=0.75)

def r_armoury(p):
    m = hall(p, 23, "hull", "trim")
    for k in (-1, 1):
        q = p.turned(k * 22, 1, 0, 17, 11)
        p.slab(q, 23, 29, "alt", rim="trim2", bevel=True)
        p.top(p.inset(q, 4) & (np.mod(p.x, 5) < 3), "dim")
    p.slab(p.disc(0, 0, 8), 23, 31, "dark", rim="metal"); p.dome(0, 0, 6, 31, 5, "alt", 6, "metal2")
    for s in (-2, 2):
        p.slab(p.rect(2, 17, s - 1.2, s + 1.2), 33, 35, "metal")
    p.greeble(p.inset(m, 2) & (p.h() == 23), 26, size=(2, 5), tall=4)
    p.windows(15, 22, 4, share=0.5)

def r_range(p):
    m = hall(p, 20, "alt", "trim")
    for q in range(12):
        p.slab(p.rect(-p.W + 3, p.W - 3, -13 + q * 1.0, 13 - q * 1.0), 20 + q // 2, 21 + q // 2, "hull")
    p.top(p.rect(-p.W + 3, p.W - 3, -13, 13) & (np.mod(np.floor(p.x), 11) < 2), "trim")
    p.top(p.rect(-p.W + 8, p.W - 8, -2, 2) & (np.mod(np.floor(p.x), 11) > 3), "lit")
    p.greeble(p.inset(m, 1) & (np.abs(p.y) > 13), 14, size=(2, 4), tall=4); p.windows(15, 19, 4)

def r_workshop(p):
    m = hall(p, 24, "hull", "trim")
    for k in range(6):                                    # saw-tooth roof
        x0 = -p.W + 5 + k * 9
        for q in range(8):
            p.slab(p.rect(x0 + q, x0 + 8, -p.H + 6, 8), 24 + q, 25 + q, "alt")
        p.slab(p.rect(x0 + 7, x0 + 8.5, -p.H + 6, 8), 24, 33, "metal", top="lit" if k % 2 else "dim")
    # a hull part under a travelling crane
    q = p.rect(16, p.W - 4, -p.H + 4, p.H - 4); p.pit(q, 16, "dark2"); p.hazard(p.rim(q, 2))
    p.slab(p.turned(29, 0, 0.15, 9, 5), 16, 23, "metal", rim="trim2", bevel=True); p.slab(p.turned(29, 0, 0.15, 3, 9), 16, 20, "alt")
    for s in (-1, 1):
        p.slab(p.rect(20, 24, s * (p.H - 3) - 2, s * (p.H - 3) + 2), D, 36, "trim")
    p.slab(p.rect(20, 24, -p.H + 1, p.H - 1), 35, 39, "trim", top="trim2"); p.slab(p.rect(18, 26, -4, 4), 32, 41, "dark", top="lit")
    p.greeble(p.rect(-p.W + 3, 14, 9, p.H - 2), 12, size=(2, 6), tall=5); p.windows(15, 23, 4)

def r_paint(p):
    m = hall(p, 26, "alt", "trim")
    for cx, cy, c, t in ((-10, 7, "teal", 40), (2, 8, "ochre", 36), (12, 5, "rust", 43)):
        p.slab(p.disc(cx, cy, 5), 26, t, "hull", rim="metal"); p.g[p.rim(p.disc(cx, cy, 5)), t - 7:t - 3] = V.M[c]
        p.top(p.disc(cx, cy, 3), c)
    q = p.rect(-15, 15, -13, -2); p.slab(q, 26, 30, "dark", rim="metal")
    for k in (-8, 6):
        p.top(p.disc(k, -7.5, 5) & (np.mod(np.floor(np.arctan2(p.y + 7.5, p.x - k) / TAU * 8 + 8), 2) == 0), "metal2")
    p.windows(15, 25, 4)

def r_storage(p, n=0):
    m = hall(p, 18, "dark", "trim", plates=False); p.top(p.inset(m, 2), "deck2")
    p.boxes(-p.W + 4, p.W - 4, -p.H + 4, p.H - 6, 18, 3, 9, 5, 0.12)
    for s in (-1, 1):
        p.slab(p.rect(s * (p.W - 3) - 1.5, s * (p.W - 3) + 1.5, -2 - n * 6, 2 - n * 6), 18, 37, "trim")
    p.slab(p.rect(-p.W + 2, p.W - 2, -2 - n * 6, 2 - n * 6), 36, 39, "trim", top="hazard")

def r_ore(p):
    m = hall(p, 26, "hull", "trim2")
    q = p.rect(-p.W + 4, -8, -12, 12); p.slab(q, 26, 32, "dark", rim="orange"); p.pit(p.inset(q, 2), 29, "rust")
    p.greeble(p.inset(q, 3), 50, ("rock1", "rust", "ore_grey", "rock2"), (2, 5), 5, "rust")
    p.slab(p.rect(-10, 14, -3, 3), 30, 34, "metal", top="metal2"); p.top(p.rect(-10, 14, -1.5, 1.5) & (np.mod(p.x, 5) < 3), "rock1")
    for cx, cy, t in ((20, 6, 62), (34, -5, 52)):
        p.slab(p.disc(cx, cy, 8), 26, t, "dark", rim="orange"); p.slab(p.disc(cx, cy, 9), t - 9, t - 6, "trim2"); p.pit(p.disc(cx, cy, 5), t - 4, "furnace")
    p.greeble(p.inset(m, 2) & (p.h() == 26), 20, size=(2, 5), tall=5); p.windows(15, 25, 4)

def r_quarters(p):
    # homes stepping down to a roof garden
    W, H = p.W, p.H
    hall(p, 19, "hull", "trim")
    q = p.rect(-W + 4, W - 4, -H + 3, 2); p.slab(q, 19, 21, "wood2" if "wood2" in V.M else "alt"); p.garden(p.inset(q, 2), 21, 0.07)
    b = max(1, int(W / 22))
    for k in range(b * 2):
        x0 = -W + 2 + k * (2 * W - 4) / (b * 2); x1 = x0 + (2 * W - 4) / (b * 2) - 1
        t = (33, 27, 38, 29)[k % 4]
        hall(p, t, "alt" if k % 2 else "hull", "trim", 0, (x0, x1, 1, H - 1), 19)
        p.top(p.rect(x0 + 5, x1 - 5, 6, H - 6), "lit" if k % 2 == 0 else "solar")
    p.windows(15, 38, 4, share=0.95)

def r_common(p):
    m = hall(p, 21, "hull", "trim")
    q = p.rect(-p.W + 5, 6, -p.H + 5, p.H - 5); p.slab(q, 21, 25, "metal"); g = p.inset(q, 2)
    p.top(g, "glass"); p.top(g & (np.mod(np.floor(p.x), 9) < 1), "alt"); p.top(g & (np.abs(p.y) < 1), "alt")
    p.top(g & (np.mod(np.floor(p.x / 9) + (p.y > 0), 3) == 0) & (np.mod(np.floor(p.x), 9) > 1) & (np.abs(p.y) > 1), "lit")
    hall(p, 31, "alt", "trim", 0, (10, p.W - 3, -p.H + 4, p.H - 4), 21); p.dish(26, 0, 9, 4); p.windows(15, 30, 4, share=0.8)

def r_hydro(p):
    hall(p, 20, "hull", "trim"); q = p.rect(-p.W + 4, p.W - 4, -p.H + 4, p.H - 4)
    p.slab(q, 20, 21, "deck"); p.garden(q, 21, 0.05); d = np.abs(p.y) / (p.H - 4)
    z = (21 + 15 * np.sqrt(np.clip(1 - d ** 2, 0, 1))).astype(int)
    r = q & ((np.mod(np.floor(p.x + 40), 8) < 1) | (np.abs(p.y) < 1) | (np.abs(np.abs(p.y) - 9) < 0.6))
    i, j = np.nonzero(r); p.g[i, j, z[i, j]] = p.c("alt"); p.g[i, j, z[i, j] - 1] = p.c("metal")
    p.windows(15, 19, 4)

def r_trophy(p):
    hall(p, 27, "alt", "trim"); q = p.ngon(0, 0, 14, 8, 0.39); p.slab(q, 27, 33, "hull", rim="trim", bevel=True); p.top(p.inset(q, 3), "lit")
    p.top(p.inset(q, 3) & ((np.abs(p.x) < 1) | (np.abs(p.y) < 1)), "metal"); p.slab(p.rect(13, 18, 8, 13), 27, 42, "dark", top="ember"); p.windows(15, 32, 4, share=0.9)

def r_museum(p):
    """A long hall under a glass vault, a lantern dome on each corner."""
    hall(p, 22, "hull", "trim")
    b = p.H - 27; q = p.rect(-p.W + 24, p.W - 24, -b, b); p.slab(q, 22, 28, "alt", rim="trim2", bevel=True)
    q = p.rect(-p.W + 28, p.W - 28, 5 - b, b - 5); p.slab(q, 28, 30, "dark", rim="trim")
    q = p.inset(q, 1); d = np.abs(p.y) / (b - 5.5)
    z = (30 + 15 * np.sqrt(np.clip(1 - d ** 2, 0, 1))).astype(int); i, j = np.nonzero(q)
    p.g[i, j, z[i, j]] = p.c("glass"); p.g[i, j, z[i, j] - 1] = p.c("glow2")
    r = q & ((np.mod(np.floor(p.x + 60), 12) < 1.5) | (np.abs(p.y) < 1) | (np.abs(np.abs(p.y) - (b - 5) * 0.6) < 0.6)); i, j = np.nonzero(r)
    p.g[i, j, z[i, j]] = p.c("trim"); p.g[i, j, z[i, j] - 1] = p.c("metal")
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (p.W - 13), sy * (p.H - 13)
            p.slab(p.ngon(x, y, 9, 8, 0.39), 22, 31, "hull", rim="trim", bevel=True); p.g[p.rim(p.ngon(x, y, 9, 8, 0.39)), 25:28] = p.c("lit"); p.dome(x, y, 7, 31, 5, "alt", 8, "trim2")
    p.windows(15, 21, 4, share=0.8)

def r_wings(p):
    """The museum with a wing each side: its long hall between two courts, three little domes along each."""
    side = p.W - 1.5 * CW + 4
    hall(p, 22, "hull", "trim"); b = p.H - 27
    vault(p, -p.W + side + 12, p.W - side - 12, b)
    for sx in (-1, 1):
        x = sx * (p.W - side / 2 - 2)
        p.slab(p.rect(x - 17, x + 17, 8 - p.H, p.H - 8), 22, 27, "alt", rim="trim2", bevel=True)
        for k in (-1, 0, 1):
            lantern(p, x, k * (p.H - 24), 27)
    p.windows(15, 21, 4, share=0.8)

def r_great(p, eye=False):
    """The great hall: a dome as wide as its ring of giants, lanterns round it. With the window, the dome is open at the top."""
    hall(p, 22, "hull", "trim"); q = p.rect(-p.W + 12, p.W - 12, -p.H + 12, p.H - 12); p.slab(q, 22, 27, "alt", rim="trim2", bevel=True)
    a, b = 74, 58; d = np.hypot(p.x / a, p.y / b)
    p.slab(d < 1.08, 27, 31, "dark", rim="trim"); p.g[p.rim(d < 1.08), 28:30] = p.c("lit")
    z = (31 + 20 * np.sqrt(np.clip(1 - d ** 2, 0, 1))).astype(int); i, j = np.nonzero(d < 1)
    p.g[i, j, z[i, j]] = p.c("glass"); p.g[i, j, z[i, j] - 1] = p.c("glow2")
    t = np.arctan2(p.y / b, p.x / a); ribs = (d < 1) & ((np.abs(np.sin(t * 5)) * d * 60 < 5) | (np.abs(d - 0.62) < 0.014)); i, j = np.nonzero(ribs)
    p.g[i, j, z[i, j]] = p.c("trim"); p.g[i, j, z[i, j] - 1] = p.c("metal")
    m = d < (0.34 if eye else 0.14); p.slab(m, 27, 53, "dark", rim="trim2")
    if eye:
        p.top(d < 0.3, "glow"); p.top((d < 0.3) & ((np.abs(np.sin(t * 2.5)) * d * 60 < 1.2) | (np.abs(d - 0.16) < 0.012)), "trim2")
    else:
        p.dome(0, 0, 8, 53, 5, "alt", 8, "trim2")
    for sx in (-1, 1):
        for sy in (-1, 1):
            lantern(p, sx * (p.W - 22), sy * (p.H - 21), 27)
        lantern(p, sx * (p.W - 22), 0, 27)
    p.windows(15, 21, 4, share=0.8)

def lantern(p, x, y, z):
    q = p.ngon(x, y, 9, 8, 0.39); p.slab(q, z, z + 9, "hull", rim="trim", bevel=True); p.g[p.rim(q), z + 3:z + 6] = p.c("lit"); p.dome(x, y, 7, z + 9, 5, "alt", 8, "trim2")

def vault(p, x0, x1, b):
    q = p.rect(x0, x1, -b, b); p.slab(q, 22, 28, "alt", rim="trim2", bevel=True); q = p.rect(x0 + 4, x1 - 4, 5 - b, b - 5); p.slab(q, 28, 30, "dark", rim="trim")
    q = p.inset(q, 1); d = np.abs(p.y) / (b - 5.5); z = (30 + 15 * np.sqrt(np.clip(1 - d ** 2, 0, 1))).astype(int); i, j = np.nonzero(q)
    p.g[i, j, z[i, j]] = p.c("glass"); p.g[i, j, z[i, j] - 1] = p.c("glow2")
    r = q & ((np.mod(np.floor(p.x + 60), 12) < 1.5) | (np.abs(p.y) < 1) | (np.abs(np.abs(p.y) - (b - 5) * 0.6) < 0.6)); i, j = np.nonzero(r)
    p.g[i, j, z[i, j]] = p.c("trim"); p.g[i, j, z[i, j] - 1] = p.c("metal")

def r_hire(p):
    hall(p, 24, "hull", "trim"); hall(p, 38, "alt", "trim", 0, (-18, 4, -14, 14), 24); hall(p, 48, "hull", "trim", 0, (-15, 0, -4, 12), 38)
    p.boxes(7, 19, -14, 14, 24, 2, 8, 4); p.mast(-8, 4, 12); p.windows(15, 48, 4, share=0.8)

def r_obs(p):
    p.slab(p.rect(-p.W + 1, p.W - 1, -p.H + 1, p.H - 1), D, 17, "hull", rim="trim", bevel=True); p.slab(p.disc(0, 0, 16), 17, 21, "dark", rim="trim")
    d = np.hypot(p.x, p.y); z = (21 + 12 * np.sqrt(np.clip(1 - (d / 15) ** 2, 0, 1))).astype(int); i, j = np.nonzero(d < 15); p.g[i, j, z[i, j]] = p.c("glass"); p.g[i, j, z[i, j] - 1] = p.c("glow2")
    a = np.arctan2(p.y, p.x); r = (d < 15) & ((np.abs(np.sin(a * 4)) * d < 2.4) | (np.abs(d - 9) < 0.6)); i, j = np.nonzero(r); p.g[i, j, z[i, j]] = p.c("alt")

def r_cargo(p):
    m = hall(p, 25, "hull", "trim")
    for s in (-1, 1):                                     # two roof hatches and freight waiting by them
        q = p.rect(s * 22 - 17, s * 22 + 17, -22, 16); p.slab(q, 25, 28, "dark", rim="hazard"); p.top(p.inset(q, 2) & (np.mod(np.floor(p.y), 6) < 4), "alt"); p.top(q & (np.abs(p.x - s * 22) < 1), "hazard")
    p.boxes(-p.W + 5, p.W - 5, 19, p.H - 4, 25, 3, 9, 5, 0.1); p.boxes(-p.W + 5, p.W - 5, -p.H + 3, -24, 25, 2, 9, 5, 0.3)
    for s in (-1, 1):
        p.slab(p.rect(s * (p.W - 3) - 1.5, s * (p.W - 3) + 1.5, -4, 1), 25, 41, "trim")
    p.slab(p.rect(-p.W + 2, p.W - 2, -4, 1), 40, 43, "trim", top="trim2"); p.slab(p.rect(8, 18, -6, 3), 37, 45, "dark", top="lit"); p.windows(16, 24, 4)

def r_yard(p):
    p.greeble(p.rect(-p.W + 3, p.W - 3, -p.H + 3, p.H - 3), int(p.W * p.H / 45), size=(3, 8), tall=7)
    for k in range(max(1, int(p.H / 14))):
        cy = -p.H + 12 + k * 22
        p.slab(p.disc(-8, cy, 8), D, 26, "alt", rim="trim"); p.dome(-8, cy, 7, 26, 5, "hull", 6, "metal2"); p.slab(p.disc(9, cy + 3, 6), D, 21, "hull", rim="trim2")


def r_lot(p, n):
    """A quarter of an open plot, for the gaps in the works yard."""
    W, H = p.x.max() - 2, p.y.max() - 2
    if n == 0:
        p.slab(p.disc(0, 0, 6.5), D, 22, "alt", rim="trim")
        p.dome(0, 0, 6, 22, 4, "hull", 6, "metal2")
    elif n == 1:
        p.boxes(-W, W, -H, H, D, 3, 7, 5, 0.15)
    elif n == 2:
        p.slab(p.rect(-W, W, -4, 4), D, 19, "dark", rim="metal")
        p.greeble(p.rect(-W, W, -H, H), 9, size=(2, 5), tall=6)
    else:
        p.solar(p.rect(-W, W, -H, H), D + 1)


def deck(style, mask, n=0):
    """Half a square of the body: rooms under the deck, a lit band and a painted edge on the open sides."""
    w, h = CW // 2, CH // 2
    p = Piece(style, w, h, KEEL + D + 1, 1.0, 7 + mask, 2.0)
    far = np.full(p.x.shape, 99.0)
    side = (w / 2 - p.x, h / 2 - p.y, w / 2 + p.x, h / 2 + p.y)       # in from the east, north, west and south
    for i in range(4):
        if not mask >> i & 1:
            far = np.minimum(far, side[i])
    for i in range(4):                                                # outside corners are cut off
        j = (i + 1) % 4
        if not mask >> i & 1 and not mask >> j & 1:
            far = np.minimum(far, (side[i] + side[j] - CUT - 1) * 0.75)
    c = far > 0
    k = KEEL
    p.slab(c & (far > 6), 0, 5, "dark2")
    p.slab(c & (far > 5), 4, 22, "alt")                               # two steps, each a few storeys
    p.slab(c & (far > 3), 21, 24, "dark", top="metal2")
    p.slab(c & (far > 2), 24, k + 3, "hull")
    storeys(p, 6, 21)
    storeys(p, 25, k + 3)
    p.slab(c & (far > 1), k + 3, k + 9, "dark", top="metal2")
    p.slab(c, k + 8, k + D, "hull", top="deck")
    p.g[c & (far < 1), k + 10] = p.c("glow2")
    p.top(c & (far < 3), "trim")
    p.top(c & (far > 2) & (far < 3), "trim2")
    if mask == 15:                                                    # open deck: plating, a grating, a marked lane
        p.plates(c, 11, 9, alt="deck2", seam="dark", share=0.5)
        if n == 1:
            p.top(p.rect(-8, 8, -6, 6), "dark")
            p.top(p.rect(-7, 7, -5, 5) & (np.mod(np.floor(p.x), 3) < 1), "metal2")
        elif n == 2:
            p.top((np.abs(p.y) < 1) & (np.mod(np.floor(p.x + 60), 8) < 5), "trim2")
        p.dirt(0.6, ("deck", "deck2"))
    p.export("vx_roof_%s_deck%d%s" % (style, mask, "abc"[n] if mask == 15 else ""), 1)


# room -> [what draws it, squares wide, squares deep]
ROOMS = {
    "core": (r_core, 1, 1), "armoury": (r_armoury, 2, 1), "range": (r_range, 2, 1), "workshop": (r_workshop, 2, 1), "paint": (r_paint, 1, 1),
    "storage": (r_storage, 1, 1), "ore": (r_ore, 2, 1), "quarters": (r_quarters, 2, 1), "common": (r_common, 2, 1), "hydro": (r_hydro, 1, 1),
    "trophy": (r_trophy, 1, 1), "museum": (r_museum, 3, 3), "hire": (r_hire, 1, 1), "obs": (r_obs, 1, 1), "cargo": (r_cargo, 2, 2), "yard0": (r_yard, 1, 1),
    "yard1": (r_yard, 1, 1), "yard2": (r_yard, 1, 1),
    "hangar_s": (lambda p: r_bay(p, "s"), 1, 2), "hangar_m": (lambda p: r_bay(p, "m"), 2, 4),
    "hangar_l": (lambda p: r_bay(p, "l"), 3, 6), "hangar_xl": (lambda p: r_bay(p, "xl"), 5, 9),
    "museum_1": (r_wings, 5, 3), "museum_2": (r_great, 5, 5), "museum_3": (lambda p: r_great(p, True), 5, 5),      # with its expansions
}


def storeys(p, z0, z1, share=0.5):
    """Storeys on the outer walls: a floor line, then lit windows two voxels high in groups, with dark ones and
    plain wall between them so it never reads as brickwork."""
    walls = [p.c(o) for o in ("hull", "alt", "dark")]
    u = np.floor(p.x + p.y).astype(int)
    for n, z in enumerate(range(z0, z1 - 4, 7)):
        s = p.g[:, :, z] > 0
        edge = p.rim(s) & np.isin(p.g[:, :, z], walls)
        p.g[edge, z] = p.c("seam")
        room = np.mod(u // 8 * 7919 + (n + 3) * 131, 97) / 97.0
        pane = edge & (np.mod(u, 8) > 0) & (np.mod(u, 8) < 7) & (np.mod(u, 8) != 4)
        for m, mat in ((room < share * 0.6, "lit"), ((room >= share * 0.6) & (room < share), "dim"), ((room >= share) & (room < share + 0.2), "glass")):
            p.g[pane & m, z + 3:z + 5] = p.c(mat)
    ribs = p.rim(p.g[:, :, z0] > 0) & (np.mod(u, 24) == 0)
    p.g[ribs, z0:z1] = np.where(p.g[ribs, z0:z1] > 0, p.c("metal"), 0)


def raise_(p, n):
    """Stand a finished room on n more layers of wall, all with windows."""
    z = D + 3
    p.g = p.m.g = np.concatenate([p.g[:, :, :z], np.repeat(p.g[:, :, z:z + 1], n, axis=2), p.g[:, :, z:]], axis=2)
    p.sz = p.m.sz = p.g.shape[2]
    for a in p.m.anchors.get("blink", []):
        a[2] = round(a[2] + n * 2.0, 2)
    storeys(p, z, z + n)
    p.ledge(z + n, "trim2")


def lift_off(p, name):
    """Take the roof off the body it was built on, corners cut to match."""
    m = np.abs(p.x) - p.x.shape[0] / 2 + np.abs(p.y) - p.x.shape[1] / 2 > -CUT - 1
    p.g[m] = 0
    p.g[:, :, :-D] = p.g[:, :, D:].copy()
    p.g[:, :, -D:] = 0
    p.export(name, 1)


def build(style, only=()):
    for n, (key, (fn, w, h)) in enumerate(ROOMS.items()):
        if only and key not in only:
            continue
        p = P(style, w, h, 40 + n * 13)
        p.slab(np.ones(p.x.shape, bool), 0, D, "dark")
        fn(p)
        if key not in FLAT:
            raise_(p, RISE + MORE.get(key, 0))
        p.dirt(0.7, ("deck", "deck2", "hull", "alt"))
        lift_off(p, "vx_roof_%s_%s" % (style, key))
    if only:
        return
    for n in range(4):
        p = Piece(style, CW // 2, CH // 2, SZ, 1.0, 90 + n, 2.0)
        p.slab(np.ones(p.x.shape, bool), 0, D, "dark")
        r_lot(p, n)
        lift_off(p, "vx_roof_%s_lot%d" % (style, n))
    for mask in range(16):
        for n in range(3 if mask == 15 else 1):
            deck(style, mask, n)
    for cls in DOOR:
        for f in range(4):
            door(style, cls, f)


if __name__ == "__main__":                                # [styles] [--room=museum]: one room's roof only
    rooms = [a[7:] for a in sys.argv[1:] if a.startswith("--room=")]
    for s in [a for a in sys.argv[1:] if not a.startswith("--")] or ("yard", "frost", "forge", "rock"):
        build(s, rooms)
