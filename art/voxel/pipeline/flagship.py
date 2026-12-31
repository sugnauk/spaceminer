"""Galaxy at Large: FLAGSHIP STORES kit (planets/flagship.gd). The big
walk-in stores on open ground at the outposts: a gun house's hall with its
firing lanes and the local gunsmith's forge, and a ship maker's yard with a
hull half built under a travelling crane.

Run from the repo root:
    python3 art/voxel/pipeline/flagship.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. "orange" and
"orange2" take the store's livery (the draw's tint slot). Floors are one
piece each, laid out in tiles from their north-west corner to match the
layouts in flagship.gd (ARMS, YARD); their floor level is CH voxels up and
the raised stage STAGE more.

| Model | Size | What |
|---|---|---|
| vx_fs_floor_arms | 448x272x14 | gun hall floor: stage, runner, range, forge |
| vx_fs_floor_yard | 608x416x14 | ship yard floor: stage, lanes, build berth |
| vx_fs_wall_guns, _ammo, _plain | 64x10x52 | back wall bays of the gun hall |
| vx_fs_wall_sign | 192x12x58 | its middle, behind the sign |
| vx_fs_wall_yard, _yard_v2 | 64x10x46 | back wall bays of the yard |
| vx_fs_side, _low | 8x64x30 / 14 | side walls |
| vx_fs_glass | 8x64x16 | glass partition inside |
| vx_fs_window | 72x14x20 | front show window |
| vx_fs_rail | 64x6x14 | the yard's front rail |
| vx_fs_pylon | 18x18x62 | lit pylon by an entrance |
| vx_fs_plinth | 96x64x14 | the centrepiece's stepped plinth |
| vx_fs_revolver | 92x16x44 | the centrepiece: a giant revolver |
| vx_fs_carousel | 46x24x36 | rifles stood round a post |
| vx_fs_booth | 112x14x20 | firing line, three lanes |
| vx_fs_target, _v2 | 14x4x26 | targets on their rails |
| vx_fs_forge | 52x30x46 | the gunsmith's forge |
| vx_fs_anvil | 22x14x14 | anvil with a barrel on it |
| vx_fs_lathe | 46x18x22 | boring lathe |
| vx_fs_barrels | 34x12x28 | rack of gun barrels |
| vx_fs_stand | 248x172x9 | a small ship's oval stand |
| vx_fs_gantry | 176x18x70 | the crane's bridge and legs |
| vx_fs_trolley | 16x16x30 | its trolley and hook, a hull plate on it |
| vx_fs_frame | 92x58x24 | a ship half built (drawn at a small hull's scale) |
| vx_fs_cradle | 30x12x14 | the stocks under it |
| vx_fs_welder, _v2 | 30x18x40 | welding robot, two poses |
| vx_fs_plates | 34x24x16 | hull plates in a stack |
| vx_fs_engine | 40x26x26 | an engine on its trolley |
| vx_fs_desk | 72x16x16 | sales desk |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
CH = 6                    # floor thickness under the paving
STAGE = 4                 # a stage's height (surface_gen.gd DAIS_H)
T = 16


# =================================================================== floors


class Floor:
    """A big floor painted in tile coordinates from its north-west corner."""

    def __init__(self, w, d):
        self.w, self.d = w, d
        self.m = V.Model(w * T, d * T, CH + STAGE + 1)
        x = (np.arange(w * T) + 0.5) / T
        y = (np.arange(d * T)[::-1] + 0.5) / T            # tiles south of the back wall
        self.X, self.Y = np.meshgrid(x, y, indexing="ij")
        self.px = np.arange(w * T)[:, None] * np.ones((1, d * T), int)
        self.py = (np.arange(d * T)[::-1])[None, :] * np.ones((w * T, 1), int)
        self.top = np.full((w * T, d * T), CH - 1)
        self.mat = np.full((w * T, d * T), M["floor2"])
        self.rnd = np.random.RandomState(w * 7 + d)

    def rect(self, x0, y0, x1, y1):
        return (self.X > x0) & (self.X < x1) & (self.Y > y0) & (self.Y < y1)

    def oval(self, cx, cy, rx, ry):
        return np.hypot((self.X - cx) / rx, (self.Y - cy) / ry)

    def paint(self, on, mat):
        self.mat[on] = M[mat]

    def tones(self, cell, seed):
        """A random number 0..1 for each cell (arrays of cell ids)."""
        h = (cell[0] * 73856093) ^ (cell[1] * 19349663) ^ (seed * 83492791)
        return ((h % 1000003) * 7919 % 10007) / 10007.0

    def slabs(self, on, w, h, mats, joint, seed=1, brick=False):
        px, py = self.px, self.py
        row = py // h
        qx = px + (row % 2) * (w // 2) if brick else px
        r = self.tones((qx // w, row), seed)
        for i, mt in enumerate(mats):
            self.mat[on & (r >= i / len(mats)) & (r < (i + 1) / len(mats))] = M[mt]
        self.mat[on & ((qx % w == 0) | (py % h == 0))] = M[joint]

    def herring(self, on, mats, joint):
        a = (self.px // 6) % 2 == 0
        s = np.where(a, self.px + self.py, self.px - self.py + 9999 * 4)
        k = s // 4
        r = self.tones((k, self.px // 6), 5)
        for i, mt in enumerate(mats):
            self.mat[on & (r >= i / len(mats)) & (r < (i + 1) / len(mats))] = M[mt]
        self.mat[on & ((self.px % 6 == 0) | (s % 4 == 0) & (self.px % 2 == 0))] = M[joint]

    def frame(self, x0, y0, x1, y1, w, mat):
        """A painted line w voxels wide just inside a rectangle."""
        k = w / T
        self.paint(self.rect(x0, y0, x1, y1) & ~self.rect(x0 + k, y0 + k, x1 - k, y1 - k), mat)

    def trench(self, x0, y0, x1, y1, bed="gunmetal2", glow="window_dim"):
        """A sunk service channel under a grate."""
        on = self.rect(x0, y0, x1, y1)
        self.top[on] = 1
        self.paint(on, bed)
        long_x = (x1 - x0) > (y1 - y0)
        p, q = (self.px, self.py) if long_x else (self.py, self.px)
        mid = (y0 + y1 if long_x else x0 + x1) * T / 2
        self.paint(on & (np.abs(q - mid + 0.5) < 2) & (p % 20 < 13), glow)
        self.paint(on & (np.abs(q - mid + 0.5) > 3) & (np.abs(q - mid + 0.5) < 5), "copper")
        bars = on & (p % 4 == 0)
        self.top[bars] = CH - 1
        self.paint(bars, "gunmetal")

    def raise_stage(self, x0, y0, x1, y1):
        on = self.rect(x0, y0, x1, y1)
        self.top[on] = CH - 1 + STAGE
        # the lit riser along its south edge and the livery nosing on top
        e = 3.0 / T
        nose = self.rect(x0, y1 - e, x1, y1)
        self.paint(nose, "orange")
        self.paint(self.rect(x0, y1 - e / 3, x1, y1), "orange2")

    def done(self, risers=()):
        g = self.m.g
        for z in range(self.m.sz):
            g[:, :, z][self.top > z] = M["floor2"]
        ix, iy = np.indices(self.top.shape)
        g[ix, iy, self.top] = self.mat
        for x0, x1, y1 in risers:                         # light strips let into a stage's south face
            j = (self.d - y1) * T
            for i in range(int(x0 * T) + 3, int(x1 * T) - 4):
                if i % 9 < 6:
                    g[i, int(j), CH + 1] = M["window_dim"]
        return self.m


def build_floor_arms():
    """28 x 17: range (0-7), hall (7-21) with its stage, forge (21-28)."""
    f = Floor(28, 17)
    every = f.rect(0, 0, 28, 17)
    f.slabs(every, 32, 32, ("floor3", "floor", "floor3", "floor3"), "dark", 3)
    # hall: herringbone timber round a stone inlay, a border of dark steel
    f.herring(f.rect(7, 5, 21, 17), ("wood_warm2", "bark", "wood_warm2", "wood_warm"), "bark2")
    f.frame(7, 5, 21, 17, 10, "war_gun2")
    f.frame(7.3, 5.3, 20.7, 16.7, 2, "orange2")
    # the runner from the doors to the stage, edged in brass
    f.paint(f.rect(12.4, 5, 15.6, 17), "brass")
    run = f.rect(12.55, 5, 15.45, 17)
    f.paint(run, "orange2")
    dia = (np.abs((f.px - 14 * T) % 24 - 12) + np.abs(f.py % 24 - 12)) < 4
    f.paint(run & dia, "orange")
    # the medallion under the centrepiece
    o = f.oval(14, 9.6, 4.6, 3.3)
    f.paint(o < 1, "war_gun2")
    f.paint((o < 0.97) & (o > 0.93), "brass")
    a = np.arctan2((f.Y - 9.6) / 3.3, (f.X - 14) / 4.6)
    f.paint((o < 0.9) & (np.floor(a / (math.pi / 12)) % 2 == 0), "war_gun")
    f.paint((o < 0.9) & (o > 0.86), "orange")
    # stage
    st = f.rect(7, 0, 21, 5)
    f.slabs(st, 16, 16, ("war_gun", "war_gun2", "war_gun"), "umbra_black", 9)
    f.paint(st & (np.abs(f.px % 16 - 8) + np.abs(f.py % 16 - 8) < 3), "orange2")
    f.raise_stage(7, 0, 21, 5)
    # range: packed sand down the lanes, rubber mats at the line
    sand = f.rect(0.4, 0.6, 6.8, 10.4)
    r = f.rnd.random_sample(f.X.shape)
    f.paint(sand, "ter_dirt")
    f.paint(sand & (r < 0.3), "ter_dirt2")
    f.paint(sand & (r > 0.93), "ter_gravel")
    for x in (2.5, 4.7):
        f.paint(f.rect(x - 0.06, 0.6, x + 0.06, 10.4), "ter_paint")
    for y in (3.0, 5.5, 8.0):
        f.paint(f.rect(0.4, y - 0.05, 6.8, y + 0.05), "ter_conc2")
    mat = f.rect(0.4, 10.4, 6.8, 13)
    f.paint(mat, "floor2")
    f.paint(mat & (f.py % 4 == 0), "floor3")
    f.paint(f.rect(0.4, 11.7, 6.8, 11.85), "hazard")
    # forge: fire brick, scorched round the hearth
    br = f.rect(21.2, 0, 28, 17)
    f.slabs(br, 14, 7, ("rusty", "rust2", "rusty", "ter_dirt2"), "soot", 4, brick=True)
    sc = np.hypot(f.X - 25.6, (f.Y - 3.6) * 1.2) + 0.7 * r
    f.paint(br & (sc < 3.0), "ter_scorch")
    f.paint(br & (sc < 2.2), "soot")
    f.trench(21.7, 6.4, 27.5, 7.2, "soot", "ember")
    f.trench(0.4, 13.0, 6.8, 13.8)
    f.trench(7.6, 15.6, 12.0, 16.4)
    f.trench(16.0, 15.6, 20.4, 16.4)
    return f.done([(7, 21, 5)])


def build_floor_yard():
    """38 x 26: the stage across the back, two ship berths, the build berth."""
    f = Floor(38, 26)
    every = f.rect(0, 0, 38, 26)
    f.slabs(every, 48, 48, ("hdeck2", "hdeck", "hdeck2", "hdeck3"), "floor", 3)
    r = f.rnd.random_sample(f.X.shape)
    for cx, cy, rr in ((21, 12, 1.0), (24, 22, 1.3), (5.5, 17.4, 0.8), (31, 23.5, 1.2), (20, 7, 0.7)):     # oil and tyre marks
        f.paint((np.hypot(f.X - cx, f.Y - cy) < rr + 0.4 * r) & (r < 0.75), "floor3")
    f.frame(0, 4, 38, 26, 14, "floor")
    f.frame(0.35, 4.35, 37.65, 25.65, 3, "orange")
    # a painted way in from the doors to the desk, with arrows
    for x0, y0, x1, y1 in ((23.4, 5, 23.6, 26), (24.95, 5, 25.15, 26)):
        f.paint(f.rect(x0, y0, x1, y1), "orange")
    way = f.rect(23.6, 5, 24.95, 26)
    f.paint(way & ((f.py + np.abs(f.px - int(24.27 * T))) % 40 < 7), "orange2")
    # a berth painted under each ship on show, its ramp to the south
    for cx in (6.6, 17.8):
        b = (cx - 5.1, 5.4, cx + 5.1, 22.4)
        f.slabs(f.rect(*b), 32, 32, ("floor3", "floor", "floor3"), "dark", 12)
        f.frame(*b, 3, "orange")
        for k in range(3):
            y = 20.7 + k * 0.6
            f.paint((abs(f.Y - y - abs(f.X - cx) * 0.45) < 0.1) & (abs(f.X - cx) < 1.1), "orange2")
    # lounge: timber deck
    ln = f.rect(9.8, 22.5, 14.6, 25.0)
    f.herring(ln, ("wood_warm2", "bark", "wood_warm2", "wood_warm"), "bark2")
    f.frame(9.8, 22.5, 14.6, 25.0, 3, "brass")
    # build berth: hazard border, a scorched pit floor, crane rails
    f.paint(f.rect(25.4, 5.2, 37.2, 25.0), "floor2")
    hz = f.rect(25.4, 5.2, 37.2, 25.0) & ~f.rect(25.75, 5.55, 36.85, 24.65)
    f.paint(hz, "hazard_k")
    f.paint(hz & ((f.px + f.py) % 16 < 8), "hazard")
    pit = f.rect(27.2, 6.4, 35.4, 23.8)
    f.slabs(pit, 24, 24, ("floor", "floor3", "floor2"), "dark", 8)
    f.paint(pit & (np.hypot((f.X - 31.3) / 4.0, (f.Y - 15) / 8.6) + 0.25 * r < 0.75), "ter_scorch")
    for x in (26.45, 36.15):
        f.paint(f.rect(x - 0.3, 5.6, x + 0.3, 24.6), "dark")
        f.paint(f.rect(x - 0.09, 5.6, x + 0.09, 24.6), "bare_metal")
        f.top[f.rect(x - 0.09, 5.6, x + 0.09, 24.6)] = CH
    f.trench(17.0, 4.8, 22.6, 5.5)
    f.trench(1.4, 4.8, 6.6, 5.5)
    f.trench(7.0, 25.0, 22.4, 25.6)
    # stage
    st = f.rect(0, 0, 38, 4)
    f.slabs(st, 32, 16, ("floor3", "floor", "floor3"), "dark", 9)
    for i in range(5, 38, 6):
        f.paint(st & (np.abs(f.px - i * T) + np.abs(f.py - 30) < 9), "orange2")
        f.paint(st & (np.abs(f.px - i * T) + np.abs(f.py - 30) < 5), "orange")
    f.raise_stage(0, 0, 38, 4)
    return f.done([(0, 38, 4)])


# ==================================================================== walls


def _bay(h, body, dark, w=64):
    m = V.Model(w, 10, h + 2)
    b = w / 2
    m.box(-b, 1, 0, b, 5, h, body)
    m.box(-b, -1, 0, b, 1, 4, dark)
    m.box(-b, -2, h - 5, b, 5, h, dark)
    m.box(-b, -2, h - 6, b, -1, h - 5, "orange")
    return m


def _pier(m, x, h, w=6):
    m.box(x, -4, 0, x + w, 5, h, "gunmetal2")
    m.box(x, -4, 0, x + w, -3, 6, "gunmetal")
    m.box(x, -5, h - 8, x + w, -3, h - 2, "gunmetal")
    m.box(x + w / 2 - 1, -5, 9, x + w / 2 + 1, -4, h - 12, "window_dim")


def _rifle(m, x, z, y, kind):
    """A long gun hung level on a wall: a side view two cells deep."""
    body = ("war_gun", "opt_iron", "gunmetal", "olive2")[kind % 4]
    stock = ("wood_warm", "wood_warm2", "war_gun2", "ochre2")[kind % 4]
    m.box(x, y, z + 1, x + 7, y + 2, z + 4, stock)
    m.box(x, y, z, x + 3, y + 2, z + 2, stock)
    m.box(x + 7, y, z + 1, x + 16, y + 2, z + 4, body)
    m.box(x + 8, y, z - 2, x + 10, y + 2, z + 1, body)
    m.box(x + 12, y, z - 2 - kind % 2, x + 14, y + 2, z + 1, "steel2")
    m.box(x + 16, y, z + 2, x + 24 + kind % 3, y + 1, z + 3, "bare_metal")
    m.box(x + 16, y, z + 1, x + 20, y + 2, z + 3, stock if kind % 2 else body)
    if kind % 3 != 1:
        m.box(x + 9, y, z + 4, x + 14, y + 1, z + 6, "dark")
        m.box(x + 14, y, z + 4, x + 15, y + 1, z + 6, "cyan_dim")


def build_wall_guns():
    m = _bay(50, "war_gun2", "gunmetal2")
    m.box(-28, 0, 7, 28, 2, 42, "wood_warm2")
    for z in range(9, 42, 3):
        m.box(-28, 0, z, 28, 1, z + 1, "bark2")
    m.box(-28, -1, 6, 28, 1, 7, "brass")
    m.box(-28, -1, 41, 28, 1, 42, "window_dim")
    for r, z in enumerate((12, 21, 30)):
        for c, x in enumerate((-27, 1)):
            _rifle(m, x, z, -1, r * 2 + c)
            m.box(x + 5, -2, z - 4 + 1, x + 13, -1, z - 1, "stencil") if r == 0 else None
    _pier(m, -32, 52, 4)
    _pier(m, 28, 52, 4)
    return KR.finish(m, seed=5, dapple=0.05, light=0.3)


def build_wall_ammo():
    m = _bay(50, "war_gun2", "gunmetal2")
    rnd = random.Random(4)
    for z in (6, 15, 24, 33):
        m.box(-28, -2, z, 28, 1, z + 1, "steel2")
        m.box(-28, -3, z, 28, -2, z + 1, "orange")
        x = -27
        while x < 24:
            w = rnd.choice((4, 5, 6, 8))
            h = rnd.choice((4, 5, 6, 7))
            t = rnd.choice(("olive", "war_red2", "ochre2", "corv_navy", "olive2", "gunmetal", "orange2"))
            if rnd.random() < 0.25:                    # shells stood in a row
                for k in range(0, w, 2):
                    m.box(x + k, -1, z + 1, x + k + 1, 0, z + h, "brass")
                    m.box(x + k, -1, z + h, x + k + 1, 0, z + h + 1, "copper")
            else:
                m.box(x, -1, z + 1, x + w, 1, z + 1 + h, t)
                m.box(x + 1, -2, z + 3, x + w - 1, -1, z + 4, "stencil")
            x += w + 1
    m.box(-28, -1, 42, 28, 1, 43, "window_dim")
    _pier(m, -32, 52, 4)
    _pier(m, 28, 52, 4)
    # the ladder that runs along the shelves
    for x in (10, 16):
        m.box(x, -4, 2, x + 1, -3, 44, "brass")
    for z in range(5, 43, 4):
        m.box(10, -4, z, 17, -3, z + 1, "brass")
    return KR.finish(m, seed=6, dapple=0.05, light=0.3)


def build_wall_plain():
    """Range and forge ends: blast plate with sandbags' worth of scars."""
    m = _bay(44, "gunmetal2", "dark")
    rnd = random.Random(8)
    for x in (-32, -11, 10):
        m.box(x + 1, 0, 5, x + 20, 1, 37, "gunmetal")
        for z in (7, 34):
            for d in (3, 17):
                m.box(x + d, -1, z, x + d + 1, 0, z + 1, "bare_metal")
    for _ in range(26):
        x, z = rnd.randint(-30, 29), rnd.randint(6, 30)
        m.box(x, 0, z, x + rnd.choice((1, 2)), 1, z + 1, "bare_metal")
    m.box(-32, -1, 38, 32, 0, 39, "orange2")
    return KR.finish(m, seed=7, dapple=0.08, light=0.3)


def build_wall_sign():
    """The middle of the gun hall's back wall: dark panelling with a stepped
    crown and hooded lamps that wash down the sign."""
    m = V.Model(192, 12, 62)
    m.box(-96, 0, 0, 96, 6, 50, "war_gun2")
    for i, (w, z) in enumerate(((88, 53), (72, 56), (52, 59))):
        m.box(-w, 0, 50, w, 6, z, "gunmetal2")
        m.box(-w, -1, z - 1, w, 0, z, "brass")
    m.box(-96, -1, 0, 96, 1, 5, "gunmetal2")
    for x in range(-94, 92, 12):
        m.box(x, -1, 6, x + 10, 0, 22, "wood_warm2")
        m.box(x + 1, -2, 8, x + 9, -1, 20, "bark")
        m.box(x + 4, -2, 13, x + 6, -1, 15, "brass")
    m.box(-96, -2, 22, 96, 0, 24, "orange2")
    m.box(-96, -2, 23, 96, -1, 24, "window_dim")
    for x in (-96, 90):
        _pier(m, x, 54)
    return KR.finish(m, seed=8, dapple=0.05, light=0.3)


def _yardwall(v):
    m = _bay(44, "steel2", "gunmetal2")
    for x in range(-31, 32, 3):                           # corrugated sheet
        m.box(x, 0, 4, x + 1, 1, 38, "gunmetal")
    if v == 0:                                            # factory windows, some lit
        m.box(-22, -1, 12, 22, 1, 34, "gunmetal2")
        rnd = random.Random(3)
        for i in range(6):
            for k in range(3):
                x, z = -21 + i * 7, 13 + k * 7
                m.box(x, -1, z, x + 6, 0, z + 6, rnd.choice(("window_dim", "glass", "window_dim", "solar")))
    else:                                                 # pipes and a valve board
        for k, mt in enumerate(("copper", "pipe", "orange2")):
            z = 12 + k * 7
            m.box(-32, -2, z, 32, 0, z + 3, mt)
            for x in (-20, 0, 20):
                m.box(x, -3, z - 1, x + 3, 0, z + 4, "gunmetal2")
        m.box(-8, -3, 10, 8, -1, 32, "dark")
        for i in range(3):
            for k in range(3):
                m.box(-6 + i * 5, -4, 13 + k * 6, -3 + i * 5, -3, 16 + k * 6, ("lamp_green_dim", "window_dim", "steel")[(i + k) % 3])
    _pier(m, -32, 46, 4)
    _pier(m, 28, 46, 4)
    return KR.finish(m, seed=11 + v, dapple=0.08, light=0.3)


def _side(h, glass=False):
    m = V.Model(8, 64, h + 2)
    if glass:
        m.box(-2, -32, 0, 2, 32, 4, "gunmetal2")
        m.box(-1, -32, 4, 1, 32, h - 1, "glass")
        m.box(-2, -32, h - 1, 2, 32, h, "brass")
        for y in (-32, -11, 10, 30):
            m.box(-2, y, 0, 2, y + 2, h, "gunmetal")
    else:
        m.box(-3, -32, 0, 3, 32, h, "gunmetal2")
        m.box(-3, -32, h - 2, 3, 32, h, "gunmetal")
        m.box(-1, -32, h - 1, 1, 32, h, "orange2")
        for y in (-32, -2, 28):
            m.box(-4, y, 0, 4, y + 4, h + 1, "gunmetal")
    return KR.finish(m, seed=3, dapple=0.06, light=0.3)


def build_window():
    """A front show window seen from the street: a lit box under glass with
    guns on stands in it."""
    m = F.Model(72, 14, 21)
    m.soft = False
    m.box(-36, -6, 0, 36, 6, 6, "gunmetal2")
    m.box(-36, -6.5, 1, 36, -6, 2, "window_dim")
    m.box(-36, -6.5, 4.5, 36, -6, 6, "orange")
    m.box(-35, -5, 6, 35, 5, 6.5, "red_dark")
    for x in (-36, -12.5, 11.5, 35):
        m.box(x, -6, 6, x + 1, 6, 20, "gunmetal")
    m.box(-36, 5, 6, 36, 6, 20, "wood_warm2")
    m.box(-36, 4.5, 18.5, 36, 5, 19, "lamp_white")
    m.box(-36, 3, 19, 36, 6.5, 20.5, "gunmetal2")
    m.box(-36, -6.5, 19.5, 36, -5.5, 20.5, "brass")
    for i, cx in enumerate((-24, 0, 23)):                 # a long gun on a stand in each bay
        x = cx - 9
        c = ("war_gun", "bare_metal", "opt_iron")[i]
        s = ("wood_warm", "war_red2", "wood_warm2")[i]
        for d in (4, 13):
            m.box(x + d, -0.5, 6.5, x + d + 1, 0.5, 11, "brass")
        m.box(x, -0.75, 10, x + 5, 0.75, 13, s)
        m.box(x + 5, -0.75, 11, x + 12, 0.75, 13.5, c)
        m.box(x + 6.5, -0.5, 8.5, x + 8, 0.5, 11, c)
        m.box(x + 9, -0.5, 8, x + 10.5, 0.5, 11, "dark")
        m.bar((x + 12, 0, 12.5), (x + 19, 0, 12.5), 0.6, "bare_metal")
        m.box(x + 6, -0.5, 13.5, x + 10, 0.5, 14.5, "dark")
        for k in range(6):                                # a glint in the glass
            m.box(cx - 8 + k * 0.5, -6, 15 - k, cx - 7.5 + k * 0.5, -5.5, 16 - k, "helix_white")
    return m


def build_rail():
    m = F.Model(64, 6, 14)
    for x in (-32, -11, 10, 30):
        m.block(x, -1.5, 0, x + 2, 1.5, 12, "gunmetal", 0.5)
        m.box(x + 0.5, -1.6, 9, x + 1.5, -1, 10.5, "lamp_amber")
    for z in (4, 7.5):
        m.box(-32, -0.5, z, 32, 0.5, z + 1, "steel2")
    m.box(-32, -1, 10.5, 32, 1, 12, "orange")
    m.box(-32, -2, 0, 32, 2, 1.5, "hazard_k")
    for x in range(-32, 32, 6):
        m.box(x, -2, 0, x + 3, 2, 1.5, "hazard")
    return m


def build_pylon():
    m = F.Model(18, 18, 64)
    m.block(-8, -8, 0, 8, 8, 5, "gunmetal2", 1.5)
    m.block(-6, -6, 5, 6, 6, 54, "gunmetal2", 1.5)
    for x in (-6, 4.5):
        m.box(x, -7, 5, x + 1.5, -5.5, 54, "brass")
    m.box(-4, -6.5, 9, 4, -5.5, 50, "orange2")
    for z in range(11, 48, 6):                            # chevrons climbing it
        for k in range(8):
            h = 3 - abs(k - 3.5)
            m.box(-4 + k, -7, z + h * 0.7, -3 + k, -6.4, z + 2 + h * 0.7, "orange")
    m.block(-7.5, -7.5, 54, 7.5, 7.5, 58, "gunmetal", 1.5)
    m.box(-6, -8, 55, 6, -7, 57, "window_dim")
    m.block(-3, -3, 58, 3, 3, 62, "lamp_amber", 1.5)
    return m


# =============================================================== the gun hall


def build_plinth():
    """Two oval steps, a ring of light and a turntable collar."""
    m = F.Model(96, 66, 14)
    m.soft = False
    X, Y = m._grid()[0][:, :, 0], m._grid()[1][:, :, 0]
    X, Y = np.broadcast_to(X, (m.sx, m.sy)), np.broadcast_to(Y, (m.sx, m.sy))
    a = np.arctan2(Y / 30, X / 45)
    for rx, ry, z0, z1, mt in ((47, 32, 0, 3, "gunmetal2"), (43, 28.5, 3, 6, "war_gun2"), (36, 23, 6, 8.5, "war_gun")):
        o = np.hypot(X / rx, Y / ry)
        m.col(o < 1, z0, z1, mt)
        m.col((o < 1) & (o > 1 - 2.2 / rx), z1 - 0.5, z1, "brass")
    o = np.hypot(X / 45, Y / 30.2)
    m.col((np.abs(o - 1) < 0.02) & (np.floor(a / (math.pi / 30)) % 2 == 0), 2.5, 3.5, "fire_yellow")
    o = np.hypot(X / 43, Y / 28.5)
    m.col((o < 1.0) & (o > 0.97) & (np.floor(a / (math.pi / 24)) % 3 != 0), 4, 5, "window_dim")
    o = np.hypot(X / 30, Y / 18.5)
    m.col((o < 1) & (np.floor(a / (math.pi / 16)) % 2 == 0), 8, 8.5, "orange2")
    m.col((o < 0.35), 8.5, 11, "gunmetal2")
    m.col((o < 0.26), 11, 13, "brass")
    return m


def build_revolver():
    """The centrepiece: a Hammer .50 as long as a car, on its turntable pole."""
    m = F.Model(92, 16, 44)
    m.soft = False
    z = 28.5                                              # bore line
    X, Y, Z = m._grid()
    # barrel, rib and underlug
    m.bar((2, 0, z), (45, 0, z), 3.6, "bare_metal")
    m.bar((45, 0, z), (45.6, 0, z), 2.2, "dark")
    m.box(0, -1.3, z + 3, 44, 1.3, z + 5, "war_gun")
    for x in np.arange(3, 42, 4):
        m.box(x, -1.5, z + 3.6, x + 2, 1.5, z + 4.4, "dark")
    m.box(41, -0.8, z + 5, 44, 0.8, z + 8, "war_red")                         # the blade sight
    m.bar((2, 0, z - 5.6), (36, 0, z - 5.6), 2.4, "war_gun")
    m.bar((36, 0, z - 5.6), (37, 0, z - 5.6), 1.5, "brass")
    m.box(2, -1.6, z - 5, 36, 1.6, z - 2, "bare_metal")
    for x in np.arange(6, 34, 5):
        m.box(x, -3.8, z - 1, x + 2.5, -3.2, z + 1, "war_gun")
    # frame round the drum
    m.box(-20, -3, z + 6.5, 4, 3, z + 9.5, "war_gun")
    m.box(0, -3.5, z - 9, 4, 3.5, z + 9, "war_gun")
    m.box(-24, -3.5, z - 9, -17, 3.5, z + 9.5, "war_gun")
    m.box(-24, -3, z - 12, 4, 3, z - 8, "war_gun")
    m.box(-20, -3.6, z + 7.5, 2, -2.9, z + 8, "brass")
    # the drum: six flutes, a brass rim of cartridges
    m.bar((-16.5, 0, z - 1), (-0.5, 0, z - 1), 7.6, "bare_metal")
    for k in range(6):
        a = k * math.pi / 3
        cy, cz = 7.8 * math.cos(a), z - 1 + 7.8 * math.sin(a)
        m.bar((-12, cy, cz), (0, cy, cz), 1.7, 0)
        cy, cz = 4.6 * math.cos(a + 0.52), z - 1 + 4.6 * math.sin(a + 0.52)
        m.bar((-17.2, cy, cz), (-15.5, cy, cz), 1.8, "brass")
    for x in (-15, -3):
        on = (np.abs(X - x) < 0.6) & (np.abs(np.hypot(Y, Z - z + 1) - 7.3) < 0.6)
        m.fill(on, "brass", only_solid=True)
    # hammer, trigger, guard
    m.bar((-24, 0, z + 5), (-30, 0, z + 11), 1.6, "bare_metal")
    m.box(-32, -1.5, z + 10, -28, 1.5, z + 12, "war_gun")
    m.box(-24, -2, z + 9.5, -20, 2, z + 11, "dark")
    for a in np.linspace(math.pi, 2 * math.pi, 26):
        m.dot(-10 + 7 * math.cos(a), 0, z - 12 + 8 * math.sin(a), "brass", 1.0)
    m.bar((-9, 0, z - 12), (-11, 0, z - 18), 0.9, "bare_metal")
    # grip: warm wood in a steel strap, a brass medallion
    pts = [(-24, z - 8), (-18, z - 12), (-25, z - 27), (-33, z - 28), (-37, z - 25), (-30, z - 10), (-29, z + 1), (-24, z + 4)]
    for y0, y1, mt, grow in ((-2.6, 2.6, "wood_warm", 0), (-0.7, 0.7, "war_gun", 1.0)):
        cx, cz = np.mean([p[0] for p in pts]), np.mean([p[1] for p in pts])
        ps = [(cx + (p[0] - cx) * (1 + grow * 0.07), cz + (p[1] - cz) * (1 + grow * 0.05)) for p in pts]
        inside = np.zeros(np.broadcast_shapes(X.shape, Z.shape), bool)
        XX, ZZ = np.broadcast_to(X, inside.shape), np.broadcast_to(Z, inside.shape)
        j = len(ps) - 1
        for i in range(len(ps)):
            (xi, zi), (xj, zj) = ps[i], ps[j]
            inside ^= ((zi > ZZ) != (zj > ZZ)) & (XX < (xj - xi) * (ZZ - zi) / (zj - zi + 1e-9) + xi)
            j = i
        m.fill(inside & (Y > y0) & (Y < y1), mt)
    for i in range(9):
        t = i / 8.0
        m.box(-30 - 4 * t, -3, z - 9 - 15 * t, -25 - 4 * t, -2.5, z - 8.5 - 15 * t, "wood_warm2")
        m.box(-30 - 4 * t, 2.5, z - 9 - 15 * t, -25 - 4 * t, 3, z - 8.5 - 15 * t, "wood_warm2")
    for s in (-1, 1):
        m.bar((-28, s * 2.6, z - 6), (-28, s * 3.2, z - 6), 1.8, "brass")
        m.bar((-21, s * 3.4, z + 4), (-21, s * 4, z + 4), 1.0, "brass")
        m.bar((-21, s * 3.4, z - 6), (-21, s * 4, z - 6), 1.0, "brass")
    # the pole it turns on
    m.bar((-4, 0, 0), (-4, 0, z - 11), 1.8, "brass")
    m.bar((14, 0, 0), (14, 0, z - 7), 1.2, "brass")
    m.box(-6, -2, 0, 16, 2, 1.5, "gunmetal2")
    return m


def build_carousel():
    """A free-standing rack: five long guns upright in a timber stand."""
    m = F.Model(46, 24, 36)
    m.block(-21, -8, 0, 21, 8, 3, "gunmetal2", 3)
    m.box(-20, -8.4, 1, 20, -7.5, 1.8, "window_dim")
    m.block(-20, -7, 3, 20, 7, 4, "orange2", 3)
    m.box(-20, 3, 4, 20, 5.5, 29, "wood_warm2")             # the back board, planked
    for x in range(-20, 20, 5):
        m.box(x, 2.8, 4, x + 0.6, 3.2, 29, "bark2")
    m.box(-21, 2, 28, 21, 6, 30, "brass")
    for x in (-21, 19):
        m.box(x, 1, 3, x + 2, 6, 32, "gunmetal")
        m.box(x, 1, 32, x + 2, 6, 33, "orange")
    m.box(-19, -1, 19.5, 19, 3, 21, "wood_warm")            # the notched rail they lean in
    for k in range(5):
        x = -15.5 + k * 7.5
        b = ("war_gun", "opt_iron", "gunmetal", "olive2", "white2")[k]
        t = ("wood_warm", "ivory2", "ochre2", "olive", "gunmetal2")[k]
        m.box(x - 1.7, -5, 4, x + 1.7, -2, 6, "dark")
        m.box(x - 1.5, -5, 5, x + 1.5, -2, 11, t)           # stock
        m.box(x - 1, -4.5, 11, x + 1, -2, 13, b)
        m.box(x - 1.6, -4.5, 13, x + 1.6, -1.5, 20, b)      # receiver
        m.box(x + 1.6, -4, 14, x + 3.2, -2, 17, "steel2")   # magazine
        m.box(x - 2.6, -4, 14.5, x - 1.6, -2.5, 19, "dark") # sight
        m.box(x - 2.6, -4, 18.5, x - 1.6, -2.5, 19, "cyan_dim")
        m.box(x - 1.1, -3.5, 20, x + 1.1, -1, 25, t if k % 2 == 0 else b)
        m.box(x - 0.5, -2.7, 25, x + 0.5, -1.3, 31 + k % 2, "bare_metal")
    return m


def build_booth():
    """The firing line: three benches between ribbed blast screens."""
    m = F.Model(112, 14, 22)
    for i in range(4):
        x = -54 + i * 35
        m.block(x, -6, 0, x + 3, 6, 20, "gunmetal2", 0.5)
        m.box(x, -6.4, 2, x + 3, -6, 18, "orange2")
        m.box(x + 1, -6.8, 4, x + 2, -6.3, 16, "window_dim")
        m.box(x - 0.5, -6, 19, x + 3.5, 6, 21, "gunmetal")
    for i in range(3):
        x = -51 + i * 35
        m.box(x, -3, 7, x + 32, 4, 9, "wood_warm2")
        m.box(x, -3.5, 7, x + 32, -3, 9, "brass")
        m.box(x + 1, 2, 0, x + 31, 4, 7, "gunmetal2")
        g = ("war_gun", "olive2", "opt_iron")[i]
        m.box(x + 9, 0, 9, x + 14, 1.5, 10.5, "wood_warm")
        m.box(x + 14, 0, 9, x + 20, 1.5, 11, g)
        m.box(x + 20, 0.4, 10, x + 26, 1.2, 10.8, "bare_metal")
        m.block(x + 3, -1, 9, x + 6.5, 2, 11.5, "war_red2", 0.5)                # rounds, ear muffs
        m.box(x + 3.5, -0.5, 11.5, x + 6, 1.5, 12, "brass")
        m.box(x + 27.5, -1, 9, x + 30, 1, 10, "orange")
    return m


def build_target(v):
    m = F.Model(14, 4, 28)
    m.box(-0.5, -0.5, 0, 0.5, 0.5, 28, "gunmetal")
    m.box(-6, -0.5, 25, 6, 0.5, 26, "steel2")
    if v:                                                 # rings
        X, _Y, Z = m._grid()
        d = np.hypot(X, Z - 16)
        for r, mt in ((6.5, "stencil"), (5.2, "war_red"), (3.8, "stencil"), (2.4, "war_red"), (1.1, "fire_yellow")):
            m.fill((d < r) & (np.abs(_Y + 0.8) < 0.5), mt)
    else:                                                 # a pirate's outline
        m.box(-4.5, -1, 5, 4.5, 0, 16, "stencil")
        m.box(-6, -1, 10, 6, 0, 16, "stencil")
        m.box(-2.5, -1, 16, 2.5, 0, 23, "stencil")
        m.box(-3.5, -1.5, 6, 3.5, -1, 15, "war_gun2")
        m.box(-2, -1.5, 17, 2, -1, 22, "war_gun2")
        m.box(-1, -2, 11, 1, -1.5, 13, "war_red")
        for x, z in ((2, 8), (-3, 13), (1, 19), (-1.5, 9)):
            m.box(x, -2, z, x + 0.5, -1.5, z + 0.5, "bare_metal")
    return m


def build_forge():
    m = F.Model(54, 32, 48)
    rnd = random.Random(5)
    m.block(-26, -12, 0, 26, 14, 14, "rock3", 1)
    for z in np.arange(0, 14, 2.5):                       # coursed stone
        x = -26 + (rnd.random() * 3)
        while x < 25:
            w = rnd.choice((4, 5, 6.5))
            m.box(x, -12.5, z, min(26, x + w - 0.5), -11.5, z + 2, rnd.choice(("rock1", "rock2", "rock4", "rock2")))
            x += w
    m.box(-20, -9, 11, 10, 10, 15, 0)                     # the hearth
    m.box(-20, -9, 11, 10, 10, 11.5, "ember")
    for _ in range(170):
        x, y = rnd.uniform(-19, 9), rnd.uniform(-8, 9)
        h = rnd.uniform(0.8, 3.0)
        m.box(x, y, 11.5, x + rnd.choice((1, 1.5, 2)), y + 1.5, 11.5 + h, rnd.choice(("fire_orange", "fire_deep", "soot", "fire_yellow", "fire_red", "soot")))
    m.box(-21, -10, 14, 11, -9, 15, "gunmetal")
    m.box(-18, -6, 13.5, 0, -5, 14.5, "fire_yellow")      # a barrel heating in it
    m.box(0, -6, 13.5, 14, -5, 14.5, "bare_metal")
    m.box(14, -10, 14, 25, 12, 15, "wood_warm2")
    m.block(15.5, -8, 15, 23, 0, 21, "gunmetal2", 1.5)     # quench tub
    m.box(17, -6.5, 20, 21.5, -1.5, 21.1, "liq_water")
    # hood and chimney
    for k in range(9):
        i = k * 1.8
        m.box(-21 + i, 1 + i * 0.35, 24 + k * 1.5, 11 - i, 13, 25.5 + k * 1.5, "copper" if k % 3 else "brass")
    m.box(-22, 0, 22.5, 12, 14, 24.5, "gunmetal2")
    m.box(-20, 1, 22, 10, 13, 22.5, "ember")
    for x in (-21, 10):
        m.box(x, 11, 14, x + 1.5, 13, 23, "gunmetal")
    m.block(-9, 6, 36, -1, 13, 46, "copper", 2)
    m.block(-10, 5.5, 45, 0, 13.5, 47, "gunmetal2", 2)
    # bellows
    m.block(-26, -6, 14, -21, 4, 19, "wood_warm", 1.5)
    for z in (15, 16.5, 18):
        m.box(-26, -6.5, z, -21, -5.5, z + 0.5, "bark2")
    return m


def build_anvil():
    m = F.Model(22, 14, 16)
    m.block(-6, -5, 0, 6, 5, 6, "bark", 2)
    m.box(-6, -5.3, 1.5, 6, 5.3, 2.5, "gunmetal")
    m.box(-4, -2.5, 6, 4, 2.5, 8, "gunmetal2")
    m.box(-6, -3, 8, 6, 3, 11, "gunmetal")
    m.box(-6, -3, 10.5, 6, 3, 11, "bare_metal")
    m.bar((6, 0, 10), (10.5, 0, 10.3), 1.8, "gunmetal", r2=0.6)
    m.bar((-8, 0.5, 11.8), (3, -0.5, 11.8), 0.8, "fire_yellow")
    m.bar((3, -0.5, 11.8), (9, -1.4, 11.8), 0.8, "bare_metal")
    m.box(-3, -4.5, 11, 1, -3, 13, "steel2")
    return m


def build_lathe():
    m = F.Model(46, 18, 24)
    m.block(-22, -6, 0, -12, 7, 9, "olive2", 1)
    m.block(12, -6, 0, 22, 7, 9, "olive2", 1)
    m.box(-22, -4, 9, 22, 6, 11, "gunmetal2")
    for y in (-3, 3.5):
        m.box(-20, y, 11, 21, y + 1.5, 12, "bare_metal")
    m.block(-22, -5, 11, -11, 6, 21, "olive", 1.5)
    m.box(-20, -5.5, 13, -13, -4.9, 16, "dark")
    m.box(-19, -6, 14, -17.5, -5.4, 15, "lamp_green")
    m.box(-16, -6, 14, -14.5, -5.4, 15, "lamp_amber")
    m.bar((-11, 0.5, 16.5), (-8, 0.5, 16.5), 3.4, "bare_metal")
    m.bar((-8, 0.5, 16.5), (16, 0.5, 16.5), 1.1, "steel")
    m.block(15, -3, 12, 20, 4, 19, "olive", 1)
    m.block(0, -5, 12, 6, 4, 15.5, "opt_iron", 0.5)
    m.box(2, -2, 15.5, 4, 0, 17, "brass")
    m.bar((3, -6, 14), (3, -5, 14), 2, "bare_metal")
    for i in range(14):                                   # swarf
        a = i * 2.4
        m.box(3 + 5 * math.cos(a), -1 + 2.5 * math.sin(a), 11, 4 + 5 * math.cos(a), 2.5 * math.sin(a), 11.6 + (i % 3) * 0.5, "heat_gold" if i % 2 else "bare_metal")
    m.box(-22, -6.4, 7, 22, -5.9, 8, "orange2")
    return m


def build_barrels():
    m = F.Model(34, 12, 30)
    for x in (-16, 14):
        m.box(x, -4, 0, x + 2, 5, 24, "wood_warm2")
    m.box(-16, -4, 0, 16, 5, 3, "wood_warm2")
    m.box(-16, 0, 16, 16, 2, 18, "wood_warm")
    m.box(-16, -0.5, 16.5, 16, 0, 17.5, "brass")
    for i in range(10):
        x = -12.5 + i * 2.8
        h = 22 + (i * 5) % 6
        m.bar((x, -2.5, 3), (x, 0, h), 0.9 + 0.35 * (i % 2), ("bare_metal", "heat_blue", "war_gun", "heat_gold")[i % 4])
        m.dot(x, 0, h + 0.3, "dark", 0.5)
    return m


# ================================================================== the yard

STAND = (248, 172)


def build_stand():
    """A small ship's stand: an oval deck of plates behind a raised, lit rim."""
    m = V.Model(STAND[0], STAND[1], 10)
    X, Y = m.xy()
    a = np.arctan2(Y / (STAND[1] / 2.0), X / (STAND[0] / 2.0))

    def oval(inset):
        return np.hypot(X / (STAND[0] / 2.0 - inset), Y / (STAND[1] / 2.0 - inset))
    ring = [(0, 3, "gunmetal2"), (6, 7, "gunmetal"), (13, 5, "hdeck2")]
    for inset, h, mt in ring:
        on = oval(inset) < 1
        m.g[on] = 0
        for z in range(h):
            m.g[on, z] = M["gunmetal2" if z < h - 1 else mt]
    seg = np.floor(a / (math.pi / 40)).astype(int)
    rim = (oval(6) < 1) & (oval(13) >= 1)
    m.g[rim & (seg % 8 == 0), 6] = M["dark"]
    m.g[(oval(8) < 1) & (oval(10) >= 1), 6] = M["orange"]
    m.g[(oval(10) < 1) & (oval(12) >= 1) & (seg % 2 == 0), 6] = M["fire_yellow"]
    m.g[(oval(2) < 1) & (oval(4) >= 1) & (seg % 4 != 0), 2] = M["orange2"]
    deck = oval(13) < 1
    xi, yi = np.floor(X).astype(int), np.floor(Y).astype(int)
    m.g[deck & ((xi % 16 == 0) | (yi % 16 == 0)), 4] = M["floor"]
    odd = ((xi // 16) + (yi // 16)) % 2 == 0
    m.g[deck & odd & (xi % 16 != 0) & (yi % 16 != 0), 4] = M["hdeck"]
    m.g[deck & (oval(26) < 1) & (oval(28) >= 1), 4] = M["orange2"]
    m.g[(np.abs(Y) < 1) & (np.abs(X) < 84) & (xi % 12 < 7), 4] = M["ter_paint"]
    return m


def build_gantry():
    m = V.Model(176, 18, 72)
    for s in (-1, 1):
        x = s * 78
        for y in (-7, 5):                                 # A-frame legs on bogies
            for z in range(4, 58):
                q = y * (1 - z / 90.0)
                m.box(x - 2, q, z, x + 2, q + 2, z + 1, "orange" if (z // 6) % 2 or z > 30 else "hazard_k")
        m.box(x - 5, -9, 0, x + 5, 9, 5, "gunmetal2")
        for y in (-7, 4):
            m.box(x - 3, y, 0, x + 3, y + 3, 2, "bare_metal")
        for z in (18, 38):
            m.box(x - 1, -5, z, x + 1, 5, z + 2, "gunmetal")
        m.box(x - 6, -6, 34, x - 6 + 12, 4, 44, "gunmetal2") if s > 0 else None      # the driver's cab
        if s > 0:
            m.box(x - 5, -7, 38, x + 5, -6, 43, "window_dim")
    for y in (-5, 3):                                     # two trussed girders
        m.box(-86, y, 58, 86, y + 2, 60, "orange2")
        m.box(-86, y, 66, 86, y + 2, 68, "orange")
        for x in range(-85, 85, 10):
            for k in range(6):
                xx = x + (k if (x // 10) % 2 else 9 - k) + 0
                m.box(xx, y, 60 + k, xx + 2, y + 1, 61 + k, "gunmetal")
    for x in range(-80, 84, 20):
        m.box(x, -3, 67, x + 2, 3, 68, "steel2")
    for x in range(-70, 72, 28):
        m.box(x, -6, 57, x + 6, -4, 59, "lamp_white")
    return KR.finish(m, seed=4, dapple=0.05, light=0.3)


def build_trolley():
    m = F.Model(28, 18, 34)
    m.block(-7, -5, 28, 7, 5, 32, "gunmetal2", 1)
    m.box(-4, -5.4, 29, 4, -5, 31, "window_dim")
    for x in (-4, 4):
        m.box(x - 0.25, -0.25, 12, x + 0.25, 0.25, 28, "dark")
    m.block(-5, -2, 10, 5, 2, 13, "hazard", 0.5)
    for x, y in ((-9, -5), (9, -5), (-9, 5), (9, 5)):
        m.bar((0, 0, 10), (x, y, 4), 0.35, "dark")
    m.block(-12, -7, 1, 12, 7, 3.5, "orange2", 2)           # the plate it carries
    m.box(-11, -6, 3, 11, 6, 3.6, "orange")
    for x in (-10, 9):
        for y in (-5, 4.5):
            m.dot(x, y, 3.8, "bare_metal", 0.6)
    return m


def build_frame():
    """The Kestrel as she stands on the stocks: her nose plated in primer,
    ribs and stringers amidships, the engines already in."""
    import fine_hulls
    src = fine_hulls.kestrel()
    g = src.g
    sx, sy, sz = g.shape
    solid = g > 0
    p = np.pad(solid, 1)
    inner = p[2:, 1:-1, 1:-1] & p[:-2, 1:-1, 1:-1] & p[1:-1, 2:, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 1:-1, 2:] & p[1:-1, 1:-1, :-2]
    p = np.pad(inner, 1)
    inner = p[1:-1, 2:, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 1:-1, 2:] & p[1:-1, 1:-1, :-2] & inner
    shell = solid & ~inner
    xs = np.nonzero(solid.any(axis=(1, 2)))[0]
    x0, x1 = xs[0], xs[-1]
    f = (np.arange(sx) - x0) / float(x1 - x0)              # 0 stern, 1 nose
    F3 = np.broadcast_to(f[:, None, None], g.shape)
    I, J, K = np.indices(g.shape)
    out = np.zeros_like(g)
    rough = ((J * 7 + K * 5) % 9) / 9.0 * 0.05             # a ragged edge to the plating
    nose = solid & (F3 > 0.70 + rough)
    stern = solid & (F3 < 0.20 - rough * 0.6)
    mid = ~nose & ~stern
    rib = shell & mid & (I % 14 < 3)
    string = shell & mid & ((J % 16 < 2) | (K % 18 < 2))
    tops = np.argmax(solid[:, :, ::-1], axis=2)
    base = solid & mid & (K <= 8) & (I % 2 == 0)
    out[base] = M["gunmetal2"]
    out[string] = M["steel2"]
    out[rib] = M["bare_metal"]
    out[rib & (I % 14 == 0)] = M["gunmetal"]
    # plates going on: a few panels already riveted over the ribs
    cell = ((I // 14) * 31 + (J // 14) * 17) % 7
    out[shell & mid & (cell == 0) & (K > 8)] = M["ochre2"]
    out[shell & mid & (cell == 3) & (K > 8)] = M["olive2"]
    out[stern] = g[stern]
    out[nose] = g[nose]
    prim = nose & shell & (((I // 12) + (J // 12)) % 3 != 0) & ~np.isin(g, [M["glass"], M["cyan"], M["lamp_red"], M["lamp_green"], M["lamp_white"]])
    out[prim] = np.where(((I // 12) + (J // 12)) % 3 == 1, M["ochre2"], M["rusty"])[prim]
    # looms of cable and a reactor showing between the ribs
    c = sy // 2
    q = mid & solid & (np.abs(J - c) < 7) & (K > 8) & (K < sz * 0.45)
    out[q & (F3 > 0.32) & (F3 < 0.46)] = M["engine_dim"]
    for d, mt in ((-10, "copper"), (-13, "war_red"), (11, "helix_cyan")):
        out[mid & solid & (np.abs(J - c - d) < 1) & (K > 9) & (K < 12)] = M[mt]
    del tops
    m = F.Model(sx / 2.0, sy / 2.0, sz / 2.0)
    m.soft = False
    m.g = out
    return m


def build_cradle():
    m = F.Model(30, 12, 16)
    m.block(-14, -5, 0, 14, 5, 3, "gunmetal2", 1)
    for x in range(-13, 13, 6):
        m.box(x, -5.4, 0.5, x + 3, -4.9, 2.5, "hazard")
    for s in (-1, 1):
        m.bar((s * 10, 0, 3), (s * 12, 0, 13), 1.6, "orange")
        m.block(s * 12 - 2.5, -3, 12, s * 12 + 2.5, 3, 14, "dark", 0.5)
    m.block(-4, -3, 3, 4, 3, 9, "steel2", 1)
    m.block(-6, -4, 9, 6, 4, 11, "dark", 1)
    return m


def build_welder(v):
    m = F.Model(34, 20, 42)
    m.block(-15, -8, 0, 1, 8, 4, "gunmetal2", 2)
    m.box(-14, -8.4, 1, 0, -7.9, 3, "hazard")
    m.bar((-7, 0, 4), (-7, 0, 10), 5, "gunmetal")
    m.bar((-7, 0, 9), (-7, 0, 11), 5.6, "orange2")
    e = (-9.5, 0, 28) if v == 0 else (-5, 0, 30)
    h = (6, 0, 34) if v == 0 else (9, 0, 28)
    tip = (13, 0, 24) if v == 0 else (14, 0, 17)
    m.bar((-7, 0, 11), e, 3.2, "orange", r2=2.6)
    m.bar((e[0], -4, e[2]), (e[0], 4, e[2]), 3.4, "gunmetal2")
    m.bar(e, h, 2.4, "orange", r2=1.8)
    m.bar((h[0], -3, h[2]), (h[0], 3, h[2]), 2.4, "gunmetal2")
    m.bar(h, tip, 1.3, "bare_metal", r2=0.7)
    m.dot(*tip, "jet_white", 1.0)
    m.sag((-10, 3.5, 11), (h[0], 2.5, h[2]), 4, 0.6, "dark")
    return m


def build_plates():
    m = F.Model(36, 26, 18)
    for x in (-13, 11):
        m.box(x, -11, 0, x + 3, 11, 2.5, "wood_warm2")
    rnd = random.Random(2)
    z = 2.5
    for i in range(7):
        dx, dy = rnd.uniform(-1.2, 1.2), rnd.uniform(-1, 1)
        m.block(-15 + dx, -10 + dy, z, 15 + dx, 10 + dy, z + 1.5, ("bare_metal", "steel2", "ochre2", "steel2", "orange2", "bare_metal", "ochre2")[i], 1)
        z += 2
    for x in (-8, 7):
        m.box(x, -11.3, 2.5, x + 1, 11.3, z + 0.3, "hazard_k")
    return m


def build_engine():
    m = F.Model(42, 26, 28)
    m.block(-18, -9, 2, 18, 9, 5, "gunmetal2", 1)
    for x in (-14, 12):
        for y in (-9, 7):
            m.bar((x, y, 2), (x, y + 2, 2), 2.2, "dark")
    for x in (-10, 8):
        m.box(x, -7, 5, x + 3, 7, 9, "orange2")
    m.bar((-12, 0, 15), (10, 0, 15), 8, "opt_iron")
    for x in (-10, -4, 2, 8):
        m.bar((x, 0, 15), (x + 1.5, 0, 15), 8.8, "bare_metal")
    m.bar((10, 0, 15), (16, 0, 15), 7, "heat_gold", r2=5.5)
    m.bar((-19, 0, 15), (-12, 0, 15), 9.4, "heat_blue", r2=7)
    m.bar((-19.4, 0, 15), (-15, 0, 15), 6.6, "engine_dim")
    m.bar((-19.6, 0, 15), (-16, 0, 15), 2.4, "engine_ring")
    for a in range(6):
        c, s = math.cos(a), math.sin(a)
        m.bar((-8, 8.6 * c, 15 + 8.6 * s), (9, 8.6 * c, 15 + 8.6 * s), 0.8, ("copper", "brass", "war_red")[a % 3])
    return m


def build_desk():
    m = F.Model(72, 18, 18)
    m.block(-35, -7, 0, 35, 5, 10, "gunmetal2", 3)
    for x in np.arange(-31, 30, 4):
        m.box(x, -7.4, 1.5, x + 2.5, -6.9, 8, "wood_warm2")
    m.block(-36, -8, 10, 36, 6, 11.5, "ivory2", 3)
    m.box(-33, -7.6, 9, 33, -7, 9.8, "orange")
    m.box(-33, -7.4, 0.5, 33, -6.9, 1, "window_dim")
    for x in (-22, 20):                                   # terminals
        m.box(x, -1, 11.5, x + 3, 1, 13, "dark")
        m.box(x - 3, -0.5, 13, x + 6, 0.5, 17, "dark")
        m.box(x - 2.5, 0.4, 13.5, x + 5.5, 0.9, 16.5, "cyan_dim")
        m.box(x - 2.5, -1, 13.5, x + 5.5, -0.4, 16.5, "gunmetal")
    # a model ship between them
    m.bar((0, 0, 11.5), (0, 0, 14), 0.6, "brass")
    m.bar((-5, 0, 15), (6, 0, 15), 1.4, "orange", r2=0.6)
    m.box(-4, -5, 14.6, 0, 5, 15.2, "stencil")
    m.box(-6, -1.5, 14.4, -4.5, 1.5, 15.6, "dark")
    return m


MODELS = {
    "vx_fs_floor_arms": build_floor_arms, "vx_fs_floor_yard": build_floor_yard,
    "vx_fs_wall_guns": build_wall_guns, "vx_fs_wall_ammo": build_wall_ammo, "vx_fs_wall_plain": build_wall_plain,
    "vx_fs_wall_sign": build_wall_sign, "vx_fs_wall_yard": lambda: _yardwall(0), "vx_fs_wall_yard_v2": lambda: _yardwall(1),
    "vx_fs_side": lambda: _side(30), "vx_fs_side_low": lambda: _side(14), "vx_fs_glass": lambda: _side(16, True),
    "vx_fs_window": build_window, "vx_fs_rail": build_rail, "vx_fs_pylon": build_pylon,
    "vx_fs_plinth": build_plinth, "vx_fs_revolver": build_revolver, "vx_fs_carousel": build_carousel,
    "vx_fs_booth": build_booth, "vx_fs_target": lambda: build_target(0), "vx_fs_target_v2": lambda: build_target(1),
    "vx_fs_forge": build_forge, "vx_fs_anvil": build_anvil, "vx_fs_lathe": build_lathe, "vx_fs_barrels": build_barrels,
    "vx_fs_stand": build_stand, "vx_fs_gantry": build_gantry, "vx_fs_trolley": build_trolley, "vx_fs_frame": build_frame,
    "vx_fs_cradle": build_cradle, "vx_fs_welder": lambda: build_welder(0), "vx_fs_welder_v2": lambda: build_welder(1),
    "vx_fs_plates": build_plates, "vx_fs_engine": build_engine, "vx_fs_desk": build_desk,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n == "vx_fs_" + a for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        man = MODELS[n]().export(n, blend=not fast, preview=not fast)
        print(n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
