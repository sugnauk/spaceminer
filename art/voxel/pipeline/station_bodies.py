"""The solid body of each great station: one lopsided shape per style, packed
with districts edge to edge, that the docks of spacedock.py plug into.

    python3 art/voxel/pipeline/station_bodies.py [shape ...]

Shapes (world units from the station's centre, x east, y south as in the game):
Every shape is a few large blocks at their own heights, parted by lit canals,
each with big set pieces standing square on it (Angus on the first five: "free
port and colony are the best", the two that already read that way).

    colony     the Wrench: a long yard with a housing block over one end
    colony_b   the Half Moon: a D with a bite out of its back
    concord    the Nautilus: chambers winding out from the temple, larger and larger
    clans      the Hulk: a dead warship cut into bays, a yard welded to its flank
    swarm      the Claw: a hive of uneven cells with two unequal horns
    free_port  the Comb: hexagonal town blocks at different heights

Writes the body as tiles, vx_xs_<shape>_body_<i> (one sheet of a whole body
would pass the 16384 limit), and godot/src/stations/station_shapes.gd: where
the docks and tower sit, tile places, tram lines and the solid circles.
Angus, Dec 2026: "less symmetrical", "more interesting details", "proper
shapes, not huge spaces in between".
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from spacedock import LOOKS, Piece, ring  # noqa: E402

TAU = math.tau
U = 2.4                 # world units a voxel
K = 2.6                 # scale the game draws tiles at (exchange_dock BODY_K)
DECK, PODIUM = 14, 24   # heights in voxels
# dock half widths, in the order of exchange_dock.DOCKS: XL, M, S, X, traffic
DOCK_W = (246, 160, 150, 70, 160)

# docks: (bearing, x, y) of the middle of each dock's inner edge
SHAPES = {
    "colony": dict(style="colony", tower=(-150, -40), docks=((0, 340, 40), (-90, 130, -210), (180, -430, -310), (180, -430, 200), (90, -130, 300)), seed=3,
                   mix="abcdabbeca"),
    "colony_b": dict(style="colony", tower=(-190, -60), docks=((0, 130, -230), (0, 130, 225), (225, -370, -350), (180, -520, 90), (90, -130, 505)), seed=9,
                     mix="cabaecdab"),
    "concord": dict(style="concord", tower=(0, 0), docks=((-12, 560, -119), (-90, 0, -500), (210, -390, -225), (150, -345, 199), (90, 0, 345)), seed=5,
                    mix="cfdaebg"),
    "clans": dict(style="clans", tower=(120, -200), docks=((0, 400, -150), (-90, 200, -430), (-90, -330, -70), (90, 330, 220), (90, -190, 220)), seed=7,
                  mix="gdbea"),
    "swarm": dict(style="swarm", tower=(40, -10), docks=((0, 375, 0), (-60, 160, -310), (180, -350, 40), (-110, -70, -330), (90, 60, 325)), seed=11, mix="hiajcb"),
    "free_port": dict(style="free_port", tower=(0, 0), docks=((0, 445, 0), (-60, 225, -390), (180, -590, -260), (120, -375, 130), (90, 150, 420)), seed=13,
                      mix="abaeacabd"),
}


class Body(Piece):
    def __init__(self, shape, x0, x1, y0, y1):
        d = SHAPES[shape]
        self.shape, self.d = shape, d
        self.placed, self.small = [], []        # the districts and small blocks that stand on it
        self.ox, self.oy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
        super().__init__(d["style"], int((x1 - x0) / U / 2) * 2, int((y1 - y0) / U / 2) * 2, 74, K, d["seed"], U)
        # world coordinates (y south)
        self.X, self.Y = self.x * U + self.ox, -self.y * U + self.oy

    def box(self, x0, x1, y0, y1):
        return (self.X > x0) & (self.X < x1) & (self.Y > y0) & (self.Y < y1)

    def wdisc(self, x, y, r):
        return np.hypot(self.X - x, self.Y - y) < r

    def hexa(self, x, y, r):
        """Hexagon with flat faces east and west, r to a face."""
        a = np.arctan2(self.Y - y, self.X - x)
        return np.hypot(self.X - x, self.Y - y) * np.cos(np.mod(a + TAU / 12, TAU / 6) - TAU / 12) < r

    def along(self, x, y, deg):
        """(distance out, across) from a point along a bearing."""
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        return (self.X - x) * c + (self.Y - y) * s, -(self.X - x) * s + (self.Y - y) * c

    def vox(self, x, y):
        """World point to this grid's centred voxel coordinates."""
        return (x - self.ox) / U, -(y - self.oy) / U


def cells(p):
    """The block each column belongs to (-1: the shape has none)."""
    X, Y = p.X, p.Y
    lab = np.full(X.shape, -1)
    if p.shape == "concord":
        # chambers of a shell, each a little longer than the last
        a = np.mod(np.degrees(np.arctan2(Y, X)) - 45 + np.hypot(X, Y) * 0.05, 360)
        lab = np.searchsorted([0, 62, 120, 174, 224, 270, 316], a) % 7
        lab = np.where(lab == 0, 7, lab)
    elif p.shape == "clans":
        lab = np.searchsorted([-400, -170, 70, 250], X)            # the hull's bays
        yard = (Y < -72) & (X > -120)
        lab = np.where(yard, 5 + (X > 110) + 0 * lab, lab)
    elif p.shape == "swarm":
        seeds = np.array(SWARM_CELLS, float)
        wob = 14 * np.sin(X / 47.0) + 10 * np.sin(Y / 31.0 + X / 90.0)
        d = np.stack([np.hypot(X + wob - q[0], Y - wob - q[1]) - q[2] for q in seeds])
        lab = np.argmin(d, axis=0)
    return lab


SWARM_CELLS = ((40, -10, 40), (235, -130, 0), (230, 170, 0), (-150, 200, 0), (-230, -130, 0), (10, -270, 0))
RISE = {"concord": (0, 0, 8, 2, 10, 4, 8, 0), "clans": (0, 6, 0, 8, 2, 8, 3, 0), "swarm": (0, 7, 3, 8, 5, 0)}


def cell_edges(p, lab, n):
    e = np.zeros(lab.shape, bool)
    for ax in (0, 1):
        for q in range(1, n + 1):
            e |= (np.roll(lab, q, ax) != lab) | (np.roll(lab, -q, ax) != lab)
    return e


def outline(p):
    """The shape's plan, and its raised tiers as (mask, height)."""
    X, Y, box = p.X, p.Y, p.box
    tiers = []
    s = p.shape
    if s == "colony":
        m = box(-430, 340, -210, 300) & (X + Y < 560) & (X - Y > -660)
        m |= box(-430, -40, -470, -100) & (X + Y > -820)
        tiers = [(box(-410, -60, -450, -190), 20), (box(150, 320, 170, 285), 18)]
    elif s == "colony_b":
        r = np.hypot(X - 120, Y)
        m = (r < 640) & (X < 130) & (np.abs(Y) < 505) & (X > -520)
        m &= ~p.wdisc(-420, -470, 150)
        tiers = [((r > 420) & (r < 600) & (Y > 120), 20), ((r < 200) & (Y > -40), 18)]
    elif s == "concord":
        a = np.degrees(np.arctan2(Y, X))
        t = np.mod(a - 45, 360) / 360.0
        R = np.hypot(X, Y)
        edge = 300 + 320 * t
        m = R < edge
        m &= X + Y < 700                                     # the shell's lip, cut square
    elif s == "clans":
        # the old warship: a long hull with a blunt bow west, engines east
        half = np.interp(X, [-660, -560, -380, 300, 420], [18, 92, 150, 150, 118])
        m = (np.abs(Y - 80) < half) & (X > -660) & (X < 420)
        m |= box(-110, 400, -430, 0) & (X - Y < 800) & (X + Y > -480)
        for y in (0, 80, 160):
            m |= box(415, 455, y - 30, y + 30) & (y > 90)
    elif s == "swarm":
        w = 1 + 0.035 * np.cos(np.arctan2(Y, X) * 14)
        m = (X / 390.0) ** 2 + (Y / 335.0) ** 2 < w
        # horns: a great one sweeping over the north-west, a short one south
        for cx, cy, r, a0, a1, w0 in ((-330, -130, 270, 165, 300, 115), (-250, 190, 190, 80, 190, 85)):
            a = np.degrees(np.arctan2(Y - cy, X - cx)) % 360
            t = np.clip((a1 - a) / (a1 - a0), 0, 1) if cy < 0 else np.clip((a - a0) / (a1 - a0), 0, 1)
            ok = (a >= a0) & (a <= a1)
            m |= ok & (np.abs(np.hypot(X - cx, Y - cy) - r) < w0 * (1 - t) ** 0.6 * 0.75 + 6)
    else:
        m = np.zeros(X.shape, bool)
        for i, (x, y, z) in enumerate(((0, 0, 24), (300, 0, 14), (150, -260, 20), (-150, -260, 14), (-300, 0, 18), (150, 260, 14), (-450, -260, 22), (-150, 260, 16))):
            m |= p.hexa(x, y, 154)
            if z > DECK:
                tiers.append((p.hexa(x, y, 138), z))
    if p.shape in RISE:
        lab = cells(p)
        gap = cell_edges(p, lab, 4)
        for i in np.unique(lab):
            z = RISE[p.shape][i % 8 if p.shape != "swarm" else i]
            if z:
                tiers.append(((lab == i) & ~gap, DECK + z))
    # necks: every dock grows out of solid hull as wide as itself
    for (deg, x, y), w in zip(p.d["docks"], DOCK_W):
        u, v = p.along(x, y, deg)
        m |= (u > -170) & (u < 6) & (np.abs(v) < w + np.clip(-u, 0, 60) * 0.5)
    return m, tiers


STAMPS = {}


def stamps(style):
    """District art cut from the ring pieces: height map crops."""
    if style in STAMPS:
        return STAMPS[style]
    cuts = {"a": ((-66, -24, -22, 35), (-23, 23, -22, 35), (24, 66, -22, 35)),
            "b": ((-68, -29, -21, 27), (-16, 21, -22, 33), (25, 68, -22, 36)),
            "c": ((-31, 31, -21, 35), (34, 68, -21, 35))}
    if style == "swarm":
        cuts = {"a": ((-66, -10, -28, 38),), "b": ((-50, -18, -12, 24), (18, 50, -12, 24)), "c": ((-21, 21, -15, 27),)}
    out = {}
    for kind, boxes in cuts.items():
        g = ring(style, kind, True)
        out[kind] = []
        for x0, x1, y0, y1 in boxes:
            i0, j0 = int(x0 + g.m.cx), int(y0 + g.m.cy)
            c = g.g[i0:int(x1 + g.m.cx), j0:int(y1 + g.m.cy), 17:]
            top = int(np.nonzero(c.any(axis=(0, 1)))[0].max()) + 1
            out[kind].append(c[:, :, :top].copy())
    out["d"], out["e"] = [drydock(style)], [dishes(style)]
    if style == "concord":
        out["f"], out["g"] = [forum(style)], []
    elif style == "clans":
        out["g"] = [breakers(style)]
    elif style == "swarm":
        out["h"], out["i"], out["j"] = [hatchery(style)], [pools(style)], [cradle(style)]
    STAMPS[style] = out
    return out


def drydock(style):
    """A ship on the stocks: ribs, half its plates on, under two gantries."""
    p = Piece(style, 84, 46, 34, 2.0, 77)
    x, y = p.x, p.y
    p.slab(p.rect(-42, 42, -23, 23), 0, 2, "dark", top="deck2")
    p.hazard(p.rim(p.rect(-42, 42, -23, 23), 2))
    half = np.interp(x, [-34, -20, 18, 34], [7, 11, 10, 3])
    hull = (np.abs(y) < half) & (np.abs(x) < 34)
    p.slab(hull, 3, 6, "metal2")
    p.slab(hull & (np.mod(np.floor(x + 50), 5) < 1.5), 6, 14, "metal")
    p.slab(hull & (np.abs(y) > half - 1.5) & (np.mod(np.floor(x + 50), 5) < 2), 6, 16, "metal")
    p.slab(hull & (x < -4) & (np.abs(y) > half - 2), 5, 15, "hull", top="alt")
    p.slab(hull & (x < -14), 12, 17, "hull", rim="trim", bevel=True)
    p.slab(p.rect(-26, -18, -4, 4), 16, 21, "alt", top="glass")
    for s in (-6, 6):
        p.slab(p.rect(-40, -32, s - 3, s + 3), 5, 12, "dark", top="trim2")
    for cx in (-6, 20):
        for s in (1, -1):
            p.slab(p.rect(cx - 1.5, cx + 1.5, *sorted((s * 21, s * 18))), 2, 24, "trim")
        p.slab(p.rect(cx - 1.5, cx + 1.5, -21, 21), 24, 27, "trim", top="trim2")
        p.slab(p.rect(cx - 3, cx + 3, 3, 9), 20, 29, "dark", top="lit")
    p.boxes(26, 41, -21, -9, 2, 2, 6, 3)
    p.boxes(26, 41, 11, 21, 2, 2, 6, 3)
    p.greeble(p.rect(-40, 24, 14, 21), 14, size=(2, 5), tall=4)
    p.greeble(p.rect(-40, 24, -21, -14), 14, size=(2, 5), tall=4)
    return p.g


def dishes(style):
    """A listening post: one great dish, two small, a stand of masts."""
    p = Piece(style, 60, 54, 44, 2.0, 78)
    p.slab(p.rect(-30, 30, -27, 27), 0, 3, "hull", rim="trim")
    p.plates(p.rect(-29, 29, -26, 26), 9, 7)
    p.slab(p.disc(-8, 3, 9), 3, 9, "dark", top="metal2")
    p.dish(-8, 3, 18, 8)
    p.dish(20, -15, 7, 4)
    p.dish(20, 16, 6, 7)
    for x, y, n in ((26, 0, 26), (22, 4, 18), (-26, -22, 22), (-20, -24, 14)):
        p.mast(x, y, n)
    p.slab(p.rect(8, 18, -6, 4), 3, 11, "alt", rim="trim", bevel=True)
    p.greeble(p.rect(-28, 12, -26, -17), 16, size=(2, 5), tall=5)
    return p.g


def forum(style):
    """Concord: a colonnaded court round a gilded dome, a pool before it."""
    p = Piece(style, 66, 54, 40, 2.0, 79)
    x, y = p.x, p.y
    p.slab(p.rect(-32, 32, -26, 26), 0, 4, "hull", top="alt", rim="trim")
    p.slab(p.rect(-29, 29, -23, 23), 4, 6, "hull", top="hull", rim="alt")
    for i in range(-28, 29, 7):
        for s in (-1, 1):
            p.slab(p.rect(i - 1.3, i + 1.3, *sorted((s * 23.5, s * 20.5))), 6, 13, "alt")
    for s in (-1, 1):
        p.slab(p.rect(-30, 30, *sorted((s * 24.5, s * 19.5))), 13, 16, "hull", top="trim")
    p.slab(p.disc(12, 0, 17), 6, 14, "hull", rim="trim", bevel=True)
    p.slab(p.disc(12, 0, 14.5), 14, 18, "alt", rim="trim2")
    p.dome(12, 0, 13, 18, 13, "trim", 10, "trim2")
    p.slab(p.disc(12, 0, 3), 29, 36, "hull", top="glow")
    p.slab(p.rect(-27, -8, -10, 10), 6, 8, "alt", rim="trim")
    p.top(p.rect(-25, -10, -8, 8), "glow2")
    p.top(p.disc(-17.5, 0, 3), "glow")
    for cx, cy in ((-23, 15), (-12, 15), (-23, -15), (-12, -15)):
        p.dome(cx, cy, 3.2, 6, 6, "leaf3")
    return p.g


def breakers(style):
    """Clans: a ship half cut up for scrap, a furnace that eats the plates."""
    p = Piece(style, 78, 50, 38, 2.0, 80)
    x, y = p.x, p.y
    p.slab(p.rect(-39, 39, -25, 25), 0, 2, "dark", top="deck2")
    p.hazard(p.rim(p.rect(-39, 39, -25, 25), 2))
    half = np.interp(x, [-35, -26, 0, 8], [4, 9, 11, 11])
    hull = (np.abs(y - 6) < half) & (x > -35) & (x < 8)
    p.slab(hull, 3, 7, "metal2")
    p.slab(hull & (np.abs(y - 6) > half - 2) & (x < -2), 7, 15, "war_red2")
    p.slab(hull & (x < -10), 13, 17, "war_red2", rim="metal", bevel=True)
    p.slab(p.rect(-24, -16, 2, 10), 17, 22, "hull", top="glass")
    for i in range(-8, 8, 4):                             # bare ribs where it is cut
        p.slab(hull & (np.abs(x - i) < 0.9), 7, 16, "metal")
    p.top(hull & (np.abs(x + 9) < 1.2), "ember")
    m = p.rect(18, 36, -4, 21)
    p.slab(m, 2, 17, "hull", rim="trim", bevel=True)
    p.pit(p.rect(21, 33, 4, 17), 12, "furnace")
    for cy in (0, 0.01):
        p.slab(p.disc(23, 0, 3.4), 17, 33, "dark", top="trim")
        p.slab(p.disc(31, 0, 3.4), 17, 28, "dark", top="trim")
    for s in (0, 1):                                      # sorted scrap
        for i, mat in enumerate(("rusty", "metal2", "war_red2", "ochre2", "olive2")):
            q = p.rect(-36 + i * 15, -24 + i * 15, -23, -10)
            p.slab(p.rim(q), 2, 6, "metal")
            p.greeble(p.inset(q, 1), 12, (mat, "metal2", mat), (2, 5), 6, None)
    for cx in (10,):
        p.slab(p.rect(cx, cx + 3, 20, 23) | p.rect(cx, cx + 3, -9, -6), 2, 26, "trim")
        p.slab(p.rect(cx, cx + 3, -9, 23), 26, 29, "trim", top="trim2")
        p.slab(p.rect(cx - 2, cx + 5, 3, 9), 20, 31, "dark", top="lit")
    return p.g


def hatchery(style):
    """Vharr: one great brood dome, split open over what glows inside."""
    p = Piece(style, 50, 50, 46, 2.0, 81)
    x, y = p.x, p.y
    p.slab(p.disc(0, 0, 24.5), 0, 4, "dark", rim="trim2")
    p.dome(0, 0, 20, 3, 27, "hull", 12, "trim")
    a = np.arctan2(y, x)
    slit = (np.abs(np.sin(a * 1.5 + 0.4)) * p.r < 2.6) & (p.r < 17)
    p.pit(slit, 17, "glow")
    p.slab(p.disc(0, 0, 5), 17, 33, "trim2", top="glow", rim="alt")
    for k in range(9):
        t = TAU * k / 9 + 0.2
        p.dome(math.cos(t) * 21.5, math.sin(t) * 21.5, 3, 3, 12, "ivory2", 0)
    return p.g


def pools(style):
    """Vharr: open vats in a comb, each brewing something else."""
    p = Piece(style, 52, 46, 20, 2.0, 82)
    p.slab(p.rect(-26, 26, -23, 23) & (np.abs(p.x) + np.abs(p.y) < 40), 0, 4, "dark", rim="trim2")
    k = 0
    for i, cx in enumerate((-16, 0, 16)):
        for cy in ((-9, 9) if i != 1 else (-15, 1, 16)):
            r = 8.4 if (i + k) % 3 else 7.2
            p.slab(p.ngon(cx, cy, r, 6), 2, 8 + k % 3 * 3, "hull", rim="trim", bevel=True)
            p.pit(p.ngon(cx, cy, r - 2, 6), 6 + k % 3 * 3, ("umbra_seam", "glow", "green_glow_dim", "glow2")[k % 4])
            p.top(p.disc(cx + 2, cy - 1, 2.2), "alt")
            k += 1
    for cx, cy in ((-9, 19), (9, -20), (-23, 0), (23, 0)):
        p.dome(cx, cy, 3, 3, 13, "ivory2")
    return p.g


def cradle(style):
    """Vharr: a warship being grown between ribs of bone."""
    p = Piece(style, 70, 40, 34, 2.0, 83)
    x, y = p.x, p.y
    p.slab(p.rect(-34, 34, -19, 19) & (np.abs(x) + np.abs(y) < 47), 0, 3, "dark", rim="trim2", top="deck")
    p.top(p.rect(-32, 32, -3, 3), "glow2")
    half = np.interp(x, [-29, -15, 5, 20, 31], [3, 9, 10, 5, 1])
    body = np.abs(y) < half
    zt = 5 + 13 * np.sqrt(np.clip(1 - (y / np.maximum(half, 1)) ** 2, 0, 1))
    zz = np.arange(p.sz)[None, None, :]
    p.g[(body & (np.abs(x) < 31))[:, :, None] & (zz >= 4) & (zz < zt[:, :, None])] = p.c("umbra_violet")
    p.top(body & (np.mod(np.floor(x + 60), 8) < 2) & (np.abs(x) < 29), "hull")
    p.top(body & (np.abs(y) < 1.2) & (x > -24) & (x < 24), "glow")
    for cx in range(-25, 26, 10):
        for s in (-1, 1):
            for q in range(9):                            # a rib curling in over it
                t = q / 8.0
                yy = s * (17 - 9.5 * t * t)
                p.slab(p.rect(cx - 1.4, cx + 1.4, yy - 1.6, yy + 1.6), int(3 + 20 * t), int(8 + 22 * t), "ivory2")
    return p.g


def pack(p, free):
    """Stand districts side by side wherever they fit, biggest first."""
    st = stamps(p.st)
    rng = p.rng
    pads = []
    order = []
    for rep in range(5):
        for kind in p.d["mix"]:
            order += [(kind, i, rep) for i in range(len(st[kind]))]
    order.sort(key=lambda q: -st[q[0]][q[1]].shape[0] * st[q[0]][q[1]].shape[1] * rng.uniform(0.55, 1.45) * {"g": 4}.get(q[0], 2 if q[0] in "fhij" else 1) * (0.4 if p.shape in RISE else 1) ** q[2])   # one of each before seconds
    h = p.h()
    for kind, i, _ in order:
        s = st[kind][i]
        s = np.rot90(s, int(rng.integers(4)), (0, 1))
        a, b, c = s.shape
        # summed areas: whole footprint free and level
        f = np.zeros((free.shape[0] + 1, free.shape[1] + 1), np.int64)
        f[1:, 1:] = np.cumsum(np.cumsum(free, 0), 1)
        n = f[a:, b:] - f[:-a, b:] - f[a:, :-b] + f[:-a, :-b]
        ok = np.argwhere(n == a * b)
        if not len(ok) and p.shape in RISE:               # try it the other way round
            s = np.rot90(s, 1, (0, 1))
            a, b, c = s.shape
            n = f[a:, b:] - f[:-a, b:] - f[a:, :-b] + f[:-a, :-b]
            ok = np.argwhere(n == a * b)
        if not len(ok):
            continue
        # hug what is already there: fewest free cells just outside
        best, score = None, 1e9
        for q in ok[rng.integers(len(ok), size=60)]:
            i0, j0 = q
            z = h[i0:i0 + a, j0:j0 + b]
            if z.max() != z.min():
                continue
            i1, j1, i2, j2 = max(i0 - 3, 0), max(j0 - 3, 0), min(i0 + a + 3, free.shape[0]), min(j0 + b + 3, free.shape[1])
            sc = f[i2, j2] - f[i1, j2] - f[i2, j1] + f[i1, j1] - a * b
            if sc < score:
                best, score = (i0, j0, int(z.max())), sc
        if best is None:
            continue
        i0, j0, z = best
        cc = min(c, p.sz - 1 - (z - 1))
        t = p.g[i0:i0 + a, j0:j0 + b, z - 1:z - 1 + cc]
        t[s[:, :, :cc] > 0] = s[:, :, :cc][s[:, :, :cc] > 0]
        free[max(i0 - 2, 0):i0 + a + 2, max(j0 - 2, 0):j0 + b + 2] = False
        # what stands where, for the inside (station_plans.py)
        p.placed.append((kind, i, (i0 + a / 2.0 - p.m.cx) * U + p.ox, -(j0 + b / 2.0 - p.m.cy) * U + p.oy, a * U, b * U))
        if kind == "d":
            pads.append((i0 + a / 2.0 - p.m.cx, j0 + b / 2.0 - p.m.cy, z + 8))
    return pads


def infill(p, free):
    """Small buildings in every gap the districts left, down to 6 voxels."""
    rng = p.rng
    for size in (17, 13, 10, 7):
        h = p.h()
        for i in range(0, free.shape[0] - size, 3):
            for j in range(0, free.shape[1] - size, 3):
                a, b = size + int(rng.integers(0, 5)), size - int(rng.integers(0, 3))
                s = np.s_[i:i + a, j:j + b]
                if not free[s].all() or free[s].size < a * b or h[s].max() != h[s].min():
                    continue
                z = int(h[i, j])
                p.small.append((i, j, a, b))
                m = np.zeros(free.shape, bool)
                m[s] = True
                t = z + int(rng.integers(3, 6 + size // 2))
                k = int(rng.integers(6))
                if p.st == "swarm" or k == 5:
                    cx, cy = p.x[s].mean(), p.y[s].mean()
                    p.dome(cx, cy, min(a, b) / 2.0, z, (t - z) * 1.2, "hull" if k % 2 else "alt", 6, "trim")
                    p.top(p.disc(cx, cy, 1.5), "glow2")
                elif k == 4:
                    p.solar(m, z + 1)
                else:
                    p.slab(m, z, t, ("hull", "alt", "hull", "dark")[k], rim=("trim", None, "alt", "trim2")[k], bevel=True)
                    q = p.inset(m, 2)
                    if size > 8:
                        p.plates(q, 7, 6)
                    p.greeble(q, size // 2, size=(2, 5), tall=4)
                free[max(i - 2, 0):i + a + 2, max(j - 2, 0):j + b + 2] = False


def body(shape):
    d = SHAPES[shape]
    p = Body(shape, -760, 640, -640, 640)
    m, tiers = outline(p)
    ii, jj = np.nonzero(m)
    x0, x1 = p.X[ii.min(), 0] - 8, p.X[ii.max(), 0] + 8
    y1, y0 = p.Y[0, jj.min()] + 8, p.Y[0, jj.max()] - 8
    p = Body(shape, x0, x1, y0, y1)
    m, tiers = outline(p)
    # keel, hull and main deck
    p.slab(p.inset(m, 6), 0, 4, "dark2")
    p.slab(p.inset(m, 2), 4, 8, "dark", top="metal2")
    p.slab(m, 6, DECK, "hull", top="deck", rim="trim")
    p.g[p.rim(m), 9] = p.c("glow2")
    for t, z in tiers:
        q = t & p.inset(m, 6)
        p.slab(q, DECK, z, "hull", top="deck", rim="trim", bevel=True)
        p.g[p.rim(q), z - 4] = p.c("dim")
    tx, ty = d["tower"]
    pod = p.wdisc(tx, ty, 150) if p.st in ("concord", "swarm") else p.hexa(tx, ty, 138)
    pod &= p.inset(m, 4)
    p.slab(pod, DECK, PODIUM, "hull", top="deck2", rim="trim", bevel=True)
    p.g[pod, PODIUM:] = 0
    p.plates(p.inset(pod, 3), 11, 9, "deck", "dark2", 0.4)
    p.windows(8, PODIUM, 3, share=0.6)
    deck = p.inset(m, 5)
    p.plates(deck & ~pod & (p.h() >= DECK), 14, 11, "deck2", "dark2", 0.35)
    h = p.h()
    free = deck & (p.inset(m, 7)) & ~pod
    lev = np.ones(h.shape, bool)                          # keep off the steps between tiers
    for ax in (0, 1):
        for q in (1, 2, -1, -2):
            lev &= np.roll(h, q, ax) == h
    free &= lev
    # avenues from the tower to every dock: sunken tram lines, lamps, kerbs
    trams = []
    lamps = []
    for (deg, x, y), w in zip(d["docks"], DOCK_W):
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        # out from the dock square to it, then a bend into the tower
        kx, ky = x - c * 62, y - s * 62
        pts = [(tx, ty), (kx, ky), (x, y)]
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            L = max(math.hypot(bx - ax, by - ay), 1.0)
            u = ((p.X - ax) * (bx - ax) + (p.Y - ay) * (by - ay)) / L
            v = (-(p.X - ax) * (by - ay) + (p.Y - ay) * (bx - ax)) / L
            on = (u > -9) & (u < L + 9) & deck & ~pod
            way = on & (np.abs(v) < 17)
            free &= ~(on & (np.abs(v) < 24))
            p.top(way, "dark2")
            p.top(way & (np.abs(np.abs(v) - 7) < 1.3), "metal")
            p.top(way & (np.abs(v) < 1.3) & (np.mod(u, 17) < 9), "glow2")
            p.top(on & (np.abs(np.abs(v) - 18.5) < 1.7), "trim")
            for q in np.arange(24, L, 58):
                lamps += [p.vox(ax + (bx - ax) * q / L - (by - ay) / L * 21, ay + (by - ay) * q / L + (bx - ax) / L * 21)]
        trams.append([[round(a, 1), round(b, 1)] for a, b in ((tx + (kx - tx) * 0.42, ty + (ky - ty) * 0.42), (kx, ky), (x - c * 8, y - s * 8))])
        # the dock's threshold: a wide hazard apron
        u, v = p.along(x, y, deg)
        ap = deck & (u > -22) & (np.abs(v) < w - 30)
        free &= ~(u > -26) | ~(np.abs(v) < w + 20)
        p.top(ap, "deck2")
        p.hazard(ap & (u > -20) & (u < -14), 4)
    extra(p, m, free)
    weld = pack(p, free)
    infill(p, free)
    rest = free & (p.h() > 0)
    p.greeble(rest, int(rest.sum() / 26), size=(2, 6), tall=6)
    walk = deck & (p.h() == h) & ~pod
    p.greeble(p.inset(walk & free, 1), 160, size=(1, 4), tall=3)
    # the rim: parapet, lamps, tanks and radiators hung on the hull
    rim = p.rim(p.inset(m, 1), 2)
    p.slab(rim, DECK - 1, DECK + 2, "hull", top="trim")
    p.g[rim & (np.mod(np.floor(p.x + p.y), 9) < 1), DECK + 1] = p.c("dark")
    e = np.argwhere(p.rim(m))
    for k in range(0, len(e), 37):
        i, j = e[(k * 7919) % len(e)]
        lamps.append((p.x[i, j] * 0.985, p.y[i, j] * 0.985))
    p.lamps(lamps)
    blink = e[p.rng.integers(len(e), size=14)]
    p.lamps([(p.x[i, j] * 0.99, p.y[i, j] * 0.99) for i, j in blink], "lamp_red" if p.st in ("swarm", "clans") else "lamp_green", True)
    p.dirt(0.9)
    for x, y, z in weld:
        p.m.anchors.setdefault("weld", []).append([round(x * U + p.ox, 1), round(-y * U + p.oy, 1), round(z * U, 1)])
    return p, m, trams


def extra(p, m, free):
    """What only this shape has."""
    X, Y = p.X, p.Y
    if p.shape in RISE:                                       # lit canals between the blocks
        gap = cell_edges(p, cells(p), 4) & p.inset(m, 5) & (p.h() == DECK) & free
        mid = cell_edges(p, cells(p), 2) & gap
        p.top(gap, "trim")
        p.top(mid, {"concord": "glow", "clans": "ember", "swarm": "glow"}[p.shape])
        free &= ~cell_edges(p, cells(p), 5)
    if p.shape == "clans":
        # the dead ship: its last gun turret, a burnt gash with fires in it
        for x in (-470,):
            t = p.wdisc(x, 80, 44) & m
            p.raise_(t, 7, "dark")
            for s in (-12, 12):
                p.raise_(p.box(x - 95, x - 20, 80 + s - 5, 80 + s + 5) & m, 6, "metal2")
            free &= ~p.box(x - 100, x + 50, 34, 126)
        g = (np.abs(Y - 130 - 16 * np.sin(X / 19.0)) < 22 + 8 * np.sin(X / 7.0)) & (X > -150) & (X < -40) & p.inset(m, 6)
        p.pit(g, 8, "soot")
        p.top(g & (np.mod(np.floor(X / 9) * 7 + np.floor(Y / 7) * 5, 6) < 2), "ember")
        free &= ~g
    elif p.shape == "swarm":
        # spines along the back of the horns
        horn = p.inset(m, 5) & (X < -330)
        for i, j in np.argwhere(horn)[::331]:
            p.dome(p.x[i, j], p.y[i, j], 6, DECK, 20, "ivory2", 0)
        free &= ~horn
    elif p.shape == "colony_b":
        # the bite: a broken edge under repair, scaffolds over it
        q = p.wdisc(-420, -470, 176) & p.inset(m, 3)
        p.raise_(q & (np.mod(np.floor(p.x), 6) < 1), 8, "trim")
        p.raise_(q & (np.mod(np.floor(p.y), 6) < 1), 6, "metal2")
        free &= ~q
    elif p.shape == "free_port":
        # canals of light between the town's blocks
        q = p.inset(m, 5) & (p.h() == DECK) & free
        e = np.zeros(q.shape, bool)
        for x, y in ((0, 0), (300, 0), (150, -260), (-150, -260), (-300, 0), (150, 260), (-450, -260), (-150, 260)):
            e |= p.hexa(x, y, 151) & ~p.hexa(x, y, 144)
        p.top(e & q, "glow2")
        free &= ~e
    elif p.shape == "colony":
        # the yard's sorting rails along the south side
        q = p.box(-400, 300, 262, 288) & p.inset(m, 5) & free
        p.top(q & (np.mod(Y, 9) < 2.4), "metal")
        for x in np.arange(-390, 280, 34):
            if p.rng.random() < 0.7:
                t = p.box(x, x + 28, 266, 276) & q
                if t.any() and t.sum() > 30:
                    p.raise_(t, 5, p.L["box"][int(p.rng.integers(len(p.L["box"])))])
        free &= ~q


def solids(p, m):
    """Circles that cover the plan, for collisions."""
    n = 8
    c = m[::n, ::n]
    X, Y = p.X[::n, ::n], p.Y[::n, ::n]
    out_ = np.argwhere(~np.pad(c, 1)) - 1
    step = n * U
    left = c.copy()
    res = []
    I, J = np.indices(c.shape)
    dist = np.min(np.hypot(I[..., None] - out_[:, 0], J[..., None] - out_[:, 1]), axis=2) * step - step * 0.4
    dist[~c] = 0
    while len(res) < 60 and left.sum() > c.sum() * 0.02:
        gain = np.where(dist > 34, 0, -1e9)
        for i, j in np.argwhere(c & (dist > 34))[::3]:
            gain[i, j] = (left & (np.hypot(I - i, J - j) * step < dist[i, j])).sum()
        i, j = np.unravel_index(np.argmax(gain), gain.shape)
        if gain[i, j] < 3:
            break
        res.append([int(X[i, j]), int(Y[i, j]), int(dist[i, j])])
        left &= ~(np.hypot(I - i, J - j) * step < dist[i, j])
    return res


def cut(p, wide=190, air=0):
    """Save the body as tiles trimmed to what they hold, none wider than wide."""
    import copy
    p.m.g = p.g
    ao = p.shade()
    tiles = []
    nx, ny = math.ceil(p.g.shape[0] / wide), math.ceil(p.g.shape[1] / 190)
    anchors = p.m.anchors
    for a in range(nx):
        for b in range(ny):
            i0, i1 = p.g.shape[0] * a // nx, p.g.shape[0] * (a + 1) // nx
            j0, j1 = p.g.shape[1] * b // ny, p.g.shape[1] * (b + 1) // ny
            sub = p.g[i0:i1, j0:j1]
            on = sub.any(axis=2)
            if not on.any():
                continue
            q = copy.copy(p)
            q.g = sub.copy()
            q.m = V.Model(*sub.shape)
            q.m.g = q.g
            q.sz = sub.shape[2]
            cx, cy = (i0 + i1) / 2.0 - p.m.cx, (j0 + j1) / 2.0 - p.m.cy
            q.m.anchors = {}
            u = U / K
            for key in ("lights", "blink"):
                for t in anchors.get(key, []):
                    x, y = t[0] / u, -t[1] / u
                    if i0 <= x + p.m.cx < i1 and j0 <= y + p.m.cy < j1:
                        q.m.anchors.setdefault(key, []).append([round((x - cx) * u, 2), round(-(y - cy) * u, 2)] + t[2:])
            crop = ao[i0:i1, j0:j1]
            q.shade = lambda crop=crop: crop
            i = len(tiles)
            q.export("vx_xs_%s_body_%d" % (p.shape, i), air)
            tiles.append([round(cx * U + p.ox, 1), round(-cy * U + p.oy, 1)])
    return tiles


HEAD = '''extends RefCounted
## Written by art/voxel/pipeline/station_bodies.py: don't edit by hand.
## The great stations' shapes, in world units from the station's centre:
## docks [bearing in degrees, x, y of its inner edge] in the order of
## exchange_dock.DOCKS, tower, tiles (vx_xs_<shape>_body_<i>), tram lines
## from the tower to each dock, dry docks being welded [x, y, height] and the
## solid circles [x, y, radius].
const SHAPES := {
'''


def save(new):
    """Put these shapes' entries into station_shapes.gd."""
    import json
    import re
    path = os.path.join(V.REPO, "godot", "src", "stations", "station_shapes.gd")
    have = {}                                             # read late: shapes can be built side by side
    if os.path.exists(path):
        for k, v in re.findall(r'^\t"(\w+)": (\{.*\}),$', open(path).read(), re.M):
            have[k] = json.loads(v)
    have.update(new)
    with open(path, "w") as f:
        f.write(HEAD + "".join('\t"%s": %s,\n' % (k, json.dumps(have[k])) for k in SHAPES if k in have) + "}\n")


def entry(shape, p, m, trams, tiles):
    return {"docks": [list(q) for q in SHAPES[shape]["docks"]], "tower": list(SHAPES[shape]["tower"]), "tiles": tiles, "trams": trams,
            "weld": p.m.anchors.get("weld", []), "solid": solids(p, m)}


def main():
    new = {}
    V.write_palette()
    for s in sys.argv[1:] or list(SHAPES):
        p, m, trams = body(s)
        new[s] = entry(s, p, m, trams, cut(p))
        print(s, "circles", len(new[s]["solid"]))
    save(new)


if __name__ == "__main__":
    main()
