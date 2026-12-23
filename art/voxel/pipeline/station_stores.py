"""Galaxy at Large: the BIG STORES of a great station (stations/station_stores.gd):
a gun hall and an armour hall in the shopping arcade, cut from pale stone,
walnut and brass where the outposts' stores (flagship.py) are plate and
timber. In the gun hall a rifle as long as a car comes apart into its pieces
and goes together again, and the house's guns ride past on a rail along the
back wall; in the armour hall suits ride round a track, and in the middle of
it two arms put one together on a stand.

Run from the repo root:
    python3 art/voxel/pipeline/station_stores.py [names...] [--fast]

Grid, floors and livery as in flagship.py ("orange" and "orange2" take the
store's tint). The rifle's pieces share one origin line: station_stores.gd
RIFLE says where each stands when it is whole and when it is apart. The arm's
joints are turned any way (voxel.gd put_limb): they lie along x from their
pivot at the west end.

| Model | What |
|---|---|
| vx_ss_floor_guns, _suits | the two floors (28 x 17 and 32 x 19 tiles) |
| vx_ss_wall, _v2 | back wall bay: fluted stone; with a lit shelf niche |
| vx_ss_wall_sign | its middle, behind the sign |
| vx_ss_wall_rail | back wall bay with the rail the guns ride on |
| vx_ss_hanger | what a gun hangs from on that rail |
| vx_ss_side, _low, _glass | side walls, glass partition |
| vx_ss_window_guns, _suits | front show windows |
| vx_ss_column | lit column by an entrance |
| vx_ss_ring | ring lamp that hangs over a centrepiece |
| vx_ss_plinth | long stepped plinth |
| vx_ss_rifle_stock, _body, _bolt, _mag, _guard, _barrel, _scope, _round | the rifle in pieces |
| vx_ss_line | firing line, three places, with its control desk |
| vx_ss_holo, _v2, _pad | targets of light, and what throws them |
| vx_ss_engrave, _drawers, _stockrack | engraver's bench, wall of drawers, stocks and barrels |
| vx_ss_arm_foot, _upper, _fore, _hand | a robot arm by its joints |
| vx_ss_track, _disc | oval track, and the disc a suit rides on |
| vx_ss_dais, _gantry | the stand where a suit is put together, the frame over it |
| vx_ss_bath, _dip | plating bath, and the plates that go down into it |
| vx_ss_cutter, _beam | cutting table, and the bridge that runs along it |
| vx_ss_capes | rail of capes |
| vx_ss_island | glass island: gauntlets, belts and visors on velvet |
| vx_ss_bench | padded round bench with a tree in it |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import flagship as FS  # noqa: E402
import flagship_halls as FH  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

TAU = math.tau
STONE = ("fabric_oat2", "fabric_oat2", "ter_conc", "ivory2")


class Model(F.Model):
    """finer.Model whose fill takes a mask that leaves an axis out."""

    def fill(self, mask, mat, **kw):
        return super().fill(np.broadcast_to(mask, self.g.shape), mat, **kw)


def _plan(m):
    """x and y of each column."""
    X, Y, _z = m._grid()
    return np.broadcast_to(X[:, :, 0], (m.sx, m.sy)), np.broadcast_to(Y[:, :, 0], (m.sx, m.sy))


# =================================================================== floors


def _star(f, cx, cy, rx, ry, n, a, b, line="brass"):
    """An inlaid compass star in an oval, a ring round it."""
    o = f.oval(cx, cy, rx, ry)
    t = np.arctan2((f.Y - cy) / ry, (f.X - cx) / rx)
    f.paint(o < 1, "war_gun2")
    f.paint((o < 0.985) & (o > 0.955), line)
    f.paint((o < 0.93), a)
    tip = 0.42 + 0.5 * (1 - np.abs(((t / TAU * n) % 1) * 2 - 1))
    f.paint(o < tip, b)
    f.paint((o < tip + 0.018) & (o > tip), line)
    f.paint((o < 0.4) & (o > 0.37), line)


def _marble(f, on, seed):
    """Big pale slabs, a dark vein here and there."""
    f.slabs(on, 32, 32, STONE, "ochre2", seed)
    wave = f.px * 0.7 + f.py * 1.1 + 9 * np.sin(f.px * 0.09) + 6 * np.sin(f.py * 0.13 + 2)
    cell = f.tones((f.px // 32, f.py // 32), seed + 1)
    f.paint(on & (cell > 0.66) & (np.abs(wave % 47 - 20) < 0.9), "bark")
    dia = (np.abs((f.px + 16) % 32 - 16) + np.abs((f.py + 16) % 32 - 16)) < 4
    f.paint(on & dia, "war_gun2")


def build_floor_guns():
    """28 x 17: firing line (0-7), hall (7-21) with its stage, engraver (21-28)."""
    f = FS.Floor(28, 17)
    _marble(f, f.rect(0, 0, 28, 17), 3)
    hall = f.rect(7, 4.6, 21, 17)
    f.frame(7, 4.6, 21, 17, 8, "war_gun2")
    f.frame(7.2, 4.8, 20.8, 16.8, 2, "brass")
    # the way in: a carpet in the house's colour
    f.paint(f.rect(12.3, 12.6, 15.7, 17), "brass")
    run = f.rect(12.42, 12.6, 15.58, 17)
    f.paint(run, "orange2")
    k = (f.py + np.abs(f.px - 14 * FS.T)) % 28
    f.paint(run & (k < 3), "orange")
    f.paint(run & (k > 13) & (k < 14.5), "brass")
    _star(f, 14, 9.0, 5.9, 3.9, 16, "wood_warm2", "fabric_oat2")
    # stage: dark walnut in long boards
    st = f.rect(0, 0, 28, 4.6)
    f.slabs(st, 44, 8, ("bark", "wood_warm2", "bark", "wood_warm2"), "bark2", 9, brick=True)
    f.raise_stage(0, 0, 28, 4.6)
    # firing line: dark rubber, lanes let into it in light
    r = f.rect(0.4, 5.2, 6.8, 16.6)
    f.slabs(r, 16, 16, ("war_gun2", "gunmetal2", "war_gun2"), "umbra_black", 8)
    for x in (1.5, 3.6, 5.7):
        f.paint(f.rect(x - 0.72, 5.6, x - 0.66, 12.2), "cyan_dim")
        f.paint(f.rect(x + 0.66, 5.6, x + 0.72, 12.2), "cyan_dim")
        ln = f.rect(x - 0.66, 5.6, x + 0.66, 12.2)
        f.paint(ln & (f.py % 16 == 0) & (f.px % 4 < 2), "cyan_dim")
    f.paint(f.rect(0.4, 13.0, 6.8, 13.15), "brass")
    # engraver: herringbone oak, a rug at the bench
    e = f.rect(21.2, 5.2, 27.6, 16.6)
    f.herring(e, ("wood_warm2", "wood_warm", "bark", "wood_warm2"), "bark2")
    f.frame(21.2, 5.2, 27.6, 16.6, 3, "brass")
    rug = f.rect(22.4, 11.4, 26.8, 15.4)
    f.paint(rug, "orange2")
    f.frame(22.4, 11.4, 26.8, 15.4, 3, "fabric_oat")
    d = np.abs(f.px % 20 - 10) + np.abs(f.py % 20 - 10)
    f.paint(f.rect(22.75, 11.75, 26.45, 15.05) & (d < 6), "orange")
    f.paint(f.rect(22.75, 11.75, 26.45, 15.05) & (d < 2.5), "fabric_oat")
    f.trench(7.8, 15.8, 11.8, 16.4, "gunmetal2", "lamp_amber")
    f.trench(16.2, 15.8, 20.2, 16.4, "gunmetal2", "lamp_amber")
    return f.done([(0, 28, 4.6)])


def build_floor_suits():
    """32 x 19: packs and capes (0-6.6), hall (6.6-25.4) with the track, workshop (25.4-32)."""
    f = FS.Floor(32, 19)
    _marble(f, f.rect(0, 0, 32, 19), 5)
    f.frame(6.6, 4.4, 25.4, 19, 8, "war_gun2")
    f.frame(6.8, 4.6, 25.2, 18.8, 2, "brass")
    # under the track: walnut boards bent round it
    o = f.oval(16, 10.9, 8.7, 5.7)
    f.paint(o < 1, "brass")
    ring = np.floor(o * 30).astype(int)
    t = np.arctan2((f.Y - 10.9) / 5.7, (f.X - 16) / 8.7) / TAU
    seg = np.floor((t + ring * 0.137) * 26).astype(int)
    tone = f.tones((ring, seg), 4)
    for i, mt in enumerate(("bark", "wood_warm2", "wood_warm", "wood_warm2")):
        f.paint((o < 0.985) & (tone >= i / 4) & (tone < (i + 1) / 4), mt)
    f.paint((o < 0.985) & (((o * 30) % 1 < 0.13) | (((t + ring * 0.137) * 26) % 1 < 0.03)), "bark2")
    _star(f, 16, 10.9, 4.7, 2.95, 12, "corv_navy2", "fabric_oat2")
    f.paint(f.rect(14.2, 16.6, 17.8, 19), "brass")
    run = f.rect(14.32, 16.6, 17.68, 19)
    f.paint(run, "orange2")
    f.paint(run & ((f.py + np.abs(f.px - 16 * FS.T)) % 28 < 3), "orange")
    st = f.rect(6.6, 0, 25.4, 4.4)
    f.slabs(st, 44, 8, ("bark", "wood_warm2", "bark", "wood_warm2"), "bark2", 9, brick=True)
    f.raise_stage(6.6, 0, 25.4, 4.4)
    # packs and capes: deep carpet
    g = f.rect(0.4, 0.6, 6.4, 18.6)
    f.paint(g, "corv_navy")
    f.paint(g & ((f.px + f.py) % 12 == 0), "corv_navy2")
    f.paint(g & ((f.px - f.py) % 12 == 0), "corv_navy2")
    f.frame(0.4, 0.6, 6.4, 18.6, 3, "brass")
    f.frame(0.75, 0.95, 6.05, 18.25, 2, "orange")
    # workshop: white tile, steel round what is wet and hot
    w = f.rect(25.6, 0, 32, 19)
    f.slabs(w, 12, 12, ("ter_conc", "ter_conc2", "ter_conc", "steel"), "steel2", 7)
    f.paint(f.rect(26.0, 1.0, 31.6, 5.4), "floor3")
    f.paint(f.rect(26.0, 1.0, 31.6, 5.4) & (f.px % 6 == 0) & (f.py % 6 < 4), "steel2")
    f.paint(f.rect(26.0, 7.6, 31.6, 11.9), "floor3")
    f.paint(f.rect(26.0, 7.6, 31.6, 11.9) & (f.px % 6 == 0) & (f.py % 6 < 4), "steel2")
    f.frame(26.0, 7.6, 31.6, 11.9, 2, "hazard")
    f.frame(26.0, 1.0, 31.6, 5.4, 2, "hazard")
    f.trench(26.0, 5.9, 31.6, 6.6, "gunmetal2", "cyan_dim")
    f.trench(7.6, 17.7, 13.0, 18.3, "gunmetal2", "lamp_amber")
    f.trench(19.0, 17.7, 24.4, 18.3, "gunmetal2", "lamp_amber")
    return f.done([(6.6, 25.4, 4.4)])


# ==================================================================== walls


def _stonebay(w=64, h=52):
    """Fluted pale stone on a dark foot, brass at the top."""
    m = V.Model(w, 10, h + 4)
    b = w // 2
    m.box(-b, 0, 0, b, 5, h, "atlas_cream2")
    m.box(-b, -1, 0, b, 1, 5, "war_gun2")
    m.box(-b, -2, 5, b, 1, 6, "brass")
    for x in range(-b + 1, b, 4):
        m.box(x, 0, 6, x + 1, 1, h - 6, "ivory2")
        m.box(x + 2, 0, 6, x + 3, 1, h - 6, "fabric_oat2")
    m.box(-b, -2, h - 6, b, 5, h, "ivory2")
    m.box(-b, -3, h - 7, b, -1, h - 6, "lamp_amber")
    m.box(-b, -3, h - 3, b, -2, h - 2, "brass")
    m.box(-b, -3, h, b, 5, h + 1, "atlas_cream")
    return m


def _halfcolumns(m, w=64, h=52):
    b = w // 2
    for x in (-b, b - 4):
        m.box(x, -3, 0, x + 4, 5, h + 1, "ivory2")
        m.box(x + 1, -4, 8, x + 3, -3, h - 8, "atlas_cream")
        m.box(x, -4, 0, x + 4, -3, 7, "war_gun2")
        m.box(x, -4, h - 7, x + 4, -3, h, "orange2")


def build_wall():
    m = _stonebay()
    m.box(-22, -1, 12, 22, 1, 42, "brass")                   # a framed panel in the store's colour
    m.box(-21, -2, 13, 21, 1, 41, "orange2")
    for x in range(-20, 20, 5):
        m.box(x, -2, 14, x + 1, -1, 40, "orange")
    _halfcolumns(m)
    return KR.finish(m, seed=5, dapple=0.04, light=0.35)


def build_wall_niche():
    m = _stonebay()
    rnd = random.Random(6)
    m.box(-25, -1, 9, 25, 1, 44, "brass")
    m.box(-24, -2, 10, 24, 0, 43, "wood_warm2")
    for z in (10, 21, 32):
        m.box(-24, -3, z, 24, 0, z + 1, "wood_warm")
        m.box(-24, -3, z + 10, 24, -2, z + 11, "lamp_amber")
        x = -22
        while x < 18:
            k = rnd.random()
            if k < 0.35:                                       # a box of rounds, a lid ajar
                m.box(x, -3, z + 1, x + 7, 0, z + 5, rnd.choice(("war_red2", "olive", "corv_navy", "orange2")))
                m.box(x + 1, -4, z + 2, x + 6, -3, z + 4, "stencil")
                x += 9
            elif k < 0.7:                                      # rounds stood up
                for i in range(4):
                    m.box(x + i * 2, -2, z + 1, x + i * 2 + 1, -1, z + 6 + i % 2, "brass")
                    m.box(x + i * 2, -2, z + 6 + i % 2, x + i * 2 + 1, -1, z + 7 + i % 2, "copper")
                x += 9
            else:                                              # a cup, a case
                m.box(x, -2, z + 1, x + 4, 0, z + 2, "gold2")
                m.box(x + 1, -2, z + 2, x + 3, 0, z + 5, "gold")
                m.box(x, -2, z + 5, x + 4, 0, z + 7, "gold")
                x += 6
    _halfcolumns(m)
    return KR.finish(m, seed=6, dapple=0.04, light=0.35)


def build_wall_sign():
    m = _stonebay(192, 56)
    for i, (w, z) in enumerate(((84, 59),)):
        m.box(-w, 0, 56, w, 5, z, "ivory2")
        m.box(-w, -1, z - 1, w, 0, z, "brass")
    m.box(-90, -2, 9, 90, 0, 27, "bark")                       # walnut drawers under the sign
    for x in range(-88, 88, 11):
        for z in (10, 16, 22):
            m.box(x, -3, z, x + 10, -2, z + 5, "wood_warm2")
            m.box(x + 4, -4, z + 2, x + 6, -3, z + 3, "brass")
    m.box(-92, -4, 27, 92, 0, 29, "ivory")
    for x in (-96, 90):
        m.box(x, -4, 0, x + 6, 5, 60, "ivory2")
        m.box(x + 2, -5, 8, x + 4, -4, 50, "lamp_amber")
        m.box(x, -5, 0, x + 6, -4, 6, "war_gun2")
        m.box(x, -5, 53, x + 6, -4, 58, "orange2")
    return KR.finish(m, seed=8, dapple=0.04, light=0.35)


def build_wall_rail():
    """Dark felt behind glass-bright lamps; the guns pass in front of it."""
    m = _stonebay()
    m.box(-32, -1, 8, 32, 1, 45, "brass")
    m.box(-32, -1, 9, 32, 0, 44, "corv_navy2")
    m.box(-32, 0, 9, 32, 1, 44, "corv_navy2")
    for x in range(-30, 32, 8):
        m.box(x, -1, 10, x + 1, 0, 43, "corv_navy")
    m.box(-32, -5, 40, 32, -1, 42, "gunmetal")                 # the rail
    m.box(-32, -6, 42, 32, -1, 43, "bare_metal")
    for x in range(-32, 32, 4):
        m.box(x, -6, 40, x + 2, -5, 42, "gunmetal2")
    m.box(-32, -3, 10, 32, -1, 11, "lamp_amber")
    m.box(-32, -4, 8, 32, -1, 10, "ivory2")
    return KR.finish(m, seed=9, dapple=0.03, light=0.35)


def build_hanger():
    m = Model(24, 6, 16)
    m.soft = False
    m.block(-3, -1.5, 13, 3, 1.5, 16, "orange", 1)
    m.box(-0.5, -0.5, 8, 0.5, 0.5, 13, "bare_metal")
    m.box(-8, -0.5, 7.5, 8, 0.5, 8.5, "brass")
    for x in (-8, 7):
        m.box(x, -0.5, 4, x + 1, 0.5, 8, "brass")
        m.box(x, -1.5, 3.5, x + 1, 0.5, 4.5, "brass")
    return m


def build_side(h):
    m = V.Model(8, 64, h + 4)
    m.box(-3, -32, 0, 3, 32, h, "ivory2")
    m.box(-4, -32, 0, 4, 32, 4, "war_gun2")
    m.box(-4, -32, h, 4, 32, h + 1, "fabric_oat2")
    m.box(-1, -32, h + 1, 1, 32, h + 2, "brass")
    for y in (-32, 29):
        m.box(-4, y, 0, 4, y + 3, h + 2, "atlas_cream2")
        m.box(-2, y, h + 2, 2, y + 3, h + 3, "lamp_amber")
    return KR.finish(m, seed=3, dapple=0.04, light=0.35)


def build_glass():
    m = V.Model(8, 64, 24)
    m.box(-2, -32, 0, 2, 32, 5, "wood_warm2")
    m.box(-3, -32, 5, 3, 32, 6, "brass")
    m.box(-1, -32, 6, 0, 32, 19, "glass")
    m.box(-2, -32, 19, 2, 32, 21, "brass")
    for y in (-32, -1, 30):
        m.box(-2, y, 0, 2, y + 2, 21, "brass")
    return KR.finish(m, seed=3, dapple=0.04, light=0.35)


def _window():
    m = Model(72, 16, 25)
    m.soft = False
    m.block(-36, -7, 0, 36, 7, 7, "ivory2", 0.5)
    m.box(-36, -7.5, 0, 36, 7, 2, "war_gun2")
    m.box(-36, -7.5, 5.5, 36, -7, 6.5, "brass")
    for x in range(-34, 34, 4):
        m.box(x, -7.3, 2.5, x + 2, -7, 5, "atlas_cream")
    m.box(-35, -6, 7, 35, 6, 7.5, "orange2")
    for x in (-36, -12.5, 11.5, 35):
        m.box(x, -7, 7, x + 1, 7, 22, "brass")
    m.box(-36, 6, 7, 36, 7, 22, "wood_warm2")
    m.box(-36, 5.5, 20.5, 36, 6, 21, "lamp_white")
    m.box(-36, 4, 21.5, 36, 7.5, 23, "ivory2")
    m.box(-36, -7.5, 21.5, 36, -6.5, 22.5, "brass")
    return m


def _glint(m, cx, z, y=-7):
    for k in range(7):
        m.box(cx - 9 + k * 0.5, y, z - k, cx - 8.5 + k * 0.5, y + 0.5, z + 1 - k, "helix_white")


def _longgun(m, x, y, z, body, stock, k):
    """A long gun facing south, its butt at x."""
    m.box(x, y - 0.75, z, x + 5, y + 0.75, z + 3, stock)
    m.box(x + 4, y - 0.75, z + 1, x + 7, y + 0.75, z + 3, stock)
    m.box(x + 7, y - 0.75, z + 0.5, x + 14, y + 0.75, z + 3.5, body)
    m.box(x + 8, y - 0.5, z - 2, x + 9.5, y + 0.5, z + 1, stock)
    m.box(x + 11, y - 0.5, z - 2.5 - k % 2, x + 13, y + 0.5, z + 1, "gunmetal2")
    m.box(x + 14, y - 0.75, z + 1, x + 18, y + 0.75, z + 3, stock if k % 2 else body)
    m.bar((x + 18, y, z + 2.2), (x + 22 + k % 3, y, z + 2.2), 0.6, "bare_metal")
    m.box(x + 8, y - 0.5, z + 3.5, x + 13, y + 0.5, z + 5, "war_gun2")
    m.box(x + 13, y - 0.5, z + 3.8, x + 13.5, y + 0.5, z + 4.8, "cyan_dim")


def build_window_guns():
    m = _window()
    for i, cx in enumerate((-24, 0, 23)):
        for d in (-5, 5):
            m.bar((cx + d, 1, 7.5), (cx + d, 1, 12), 0.6, "brass")
        _longgun(m, cx - 11, 0, 12, ("atlas_green", "war_gun", "ivory2")[i], ("wood_warm", "wood_warm2", "atlas_green2")[i], i)
        m.block(cx + 4, -5, 7.5, cx + 9, -2, 9.5, "bark", 0.5)                      # its box of rounds
        for k in range(4):
            m.box(cx + 4.5 + k, -4.5, 9.5, cx + 5 + k, -2.5, 10.5, "brass")
        _glint(m, cx, 18)
    return m


def build_window_suits():
    m = _window()
    for i, cx in enumerate((-24, 0, 23)):
        b, t = FH.SHELLS[(i * 2 + 1) % 6]
        m.bar((cx - 5, 1, 7.5), (cx - 5, 1, 9), 1.2, "brass")
        FH._breastplate(m, cx - 5, -1, 9, b, t, "cyan_dim", 0.8)
        m.bar((cx + 5.5, 0, 7.5), (cx + 5.5, 0, 10), 0.9, "brass")
        FH._helm(m, cx + 5.5, 0, 10, FH.SHELLS[i * 2][0], ("fire_yellow", "cyan", "lamp_red")[i], 0.8)
        _glint(m, cx, 19)
    return m


def build_column():
    m = Model(20, 20, 58)
    X, Y = _plan(m)
    d, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.block(-9, -9, 0, 9, 9, 4, "war_gun2", 1.5)
    m.block(-8, -8, 4, 8, 8, 6, "brass", 1.5)
    flute = 6.2 + 0.5 * np.cos(a * 12)
    m.col(d < flute, 6, 40, "ivory2")
    m.col((d < flute) & (np.cos(a * 12) < -0.3), 6, 40, "atlas_cream2")
    m.col(d < 7.4, 8, 10, "orange")
    m.col(d < 7.4, 34, 37, "orange")
    m.col(d < 7.0, 37, 38, "brass")
    m.block(-8.5, -8.5, 40, 8.5, 8.5, 43, "ivory2", 2)
    m.block(-9, -9, 43, 9, 9, 44.5, "brass", 2)
    m.col(d < 6.4, 44.5, 52, "lamp_amber")
    m.col((d < 6.8) & (np.abs(np.sin(a * 3)) < 0.22), 44.5, 53, "brass")
    m.col(d < 7.2, 52, 54, "brass")
    m.col(d < 3, 54, 56, "ivory2")
    return m


def build_ring():
    """A hoop of lamps on four wires, 100 voxels across."""
    m = Model(112, 74, 10)
    m.soft = False
    X, Y = _plan(m)
    o, a = np.hypot(X / 52, Y / 33), np.arctan2(Y / 33, X / 52)
    m.col((np.abs(o - 0.96) < 0.028), 2, 5, "brass")
    m.col((np.abs(o - 0.96) < 0.018) & (np.floor(a / (math.pi / 32)) % 2 == 0), 0.5, 2, "lamp_white")
    for k in range(4):
        t = math.pi / 4 + k * math.pi / 2
        m.dot(50 * math.cos(t), 31.6 * math.sin(t), 6, "gunmetal2", 1.6)
    return m


# =============================================================== the gun hall


def _steps(m, tiers):
    X, Y = _plan(m)
    for rx, ry, z0, z1, mt, edge in tiers:
        # a long shape with round ends
        d = np.hypot(np.maximum(np.abs(X) - (rx - ry), 0), Y)
        m.col(d < ry, z0, z1, mt)
        m.col((d < ry) & (d > ry - 1), z1 - 0.5, z1, edge)
    return X, Y


def build_plinth():
    m = Model(152, 60, 14)
    m.soft = False
    X, Y = _steps(m, ((74, 28, 0, 3, "war_gun2", "brass"), (69, 23.5, 3, 6, "fabric_oat2", "brass"), (64, 19, 6, 9, "bark", "orange")))
    d = np.hypot(np.maximum(np.abs(X) - 45.5, 0), Y)
    m.col((d < 24.0) & (d > 23.2) & (np.floor(X / 3) % 2 == 0), 1, 2, "lamp_amber")
    m.col((np.abs(Y) < 6) & (np.abs(X) < 60), 8.5, 9, "war_gun2")
    m.col((np.abs(Y) < 1) & (np.abs(X) < 58) & (np.floor(X / 2) % 3 < 2), 8.5, 9, "cyan")
    for x in (-48, -16, 16, 48):                               # what holds the pieces up
        m.block(x - 3, -4, 9, x + 3, 4, 11.5, "gunmetal2", 1)
        m.bar((x, 0, 11), (x, 0, 12.5), 2, "helix_glow")
    return m


def build_rifle_stock():
    m = Model(40, 10, 26)
    X, Y, Z = m._grid()
    # a thumbhole stock in walnut
    top, low = 19 + 0 * X, np.interp(X, (-18, 2, 16), (1, 6, 13))
    m.fill((X > -18) & (X < 16) & (Z < top) & (Z > low) & (np.abs(Y) < 3 - 0.12 * np.abs(Z - 12)), "wood_warm")
    m.fill(np.hypot((X - 4) / 5.5, (Z - 13) / 2.6) < 1, 0)
    grain = (Z + 1.6 * np.sin(X * 0.35) + X * 0.18) % 3.2 < 0.6
    m.fill(grain & (np.abs(Y) > 1.8), "wood_warm2", only_solid=True)
    m.box(-20, -3, 0.5, -17, 3, 19.5, "dark")                 # butt pad
    m.box(-17, -3.1, 1, -16.2, 3.1, 19.3, "brass")
    m.block(-12, -2.6, 19, 2, 2.6, 22, "bark", 1)              # cheek rest
    m.box(-9, -1, 18, -8, 1, 20, "bare_metal")
    m.box(-2, -1, 18, -1, 1, 20, "bare_metal")
    m.box(14, -3, 12, 19, 3, 20, "war_gun")
    m.box(16, -3.3, 14, 17, 3.3, 18, "brass")
    return m


def build_rifle_body():
    m = Model(52, 12, 30)
    X, Y, Z = m._grid()
    m.block(-24, -4, 12, 22, 4, 22, "orange", 1)
    m.box(-24, -3, 21, 22, 3, 23, "war_gun")
    for x in np.arange(-22, 21, 3):                             # the sight rail
        m.box(x, -3, 23, x + 1.5, 3, 24, "war_gun")
    m.box(-24, -4.4, 11, 22, 4.4, 13, "war_gun2")
    m.box(-2, -4.6, 16, 13, -3, 20.5, "gunmetal2")              # ejection port
    m.box(0, -4.2, 17, 11, -3.4, 19.5, "bare_metal")
    m.box(-22, -4.5, 14.5, -5, -3.8, 20, "orange2")
    for k in range(5):                                           # engraving: a brass leaf
        x = -20 + k * 3
        m.bar((x, -4.4, 15.5 + k % 2), (x + 2.2, -4.4, 18.5 - k % 2), 0.45, "brass")
    m.box(-21, -4.8, 14.8, -6, -4.3, 15.2, "brass")
    m.box(-21, -4.8, 19.3, -6, -4.3, 19.7, "brass")
    for x in (-23, 16, 20):
        m.bar((x, -4.6, 13), (x, 4.6, 13), 0.8, "bare_metal")
    # grip, guard, trigger
    m.fill((np.abs(Y) < 2.6) & (Z < 12) & (Z > 1) & (X > -20 - (12 - Z) * 0.35) & (X < -13 - (12 - Z) * 0.35), "wood_warm")
    m.fill((np.abs(Y) < 3) & (Z < 10) & (Z > 3) & (X > -19 - (12 - Z) * 0.35) & (X < -14 - (12 - Z) * 0.35) & (np.floor(Z + X) % 2 == 0), "wood_warm2", only_solid=True)
    for t in np.linspace(math.pi, TAU, 22):
        m.dot(-6.5 + 6 * math.cos(t), 0, 11.5 + 6 * math.sin(t), "war_gun", 0.9)
    m.bar((-6, 0, 11), (-7.6, 0, 7), 0.8, "brass")
    m.box(2, -3.4, 8, 14, 3.4, 11, "war_gun")                   # magazine well
    m.box(3, -2.4, 7.5, 13, 2.4, 11, 0)
    m.block(20, -3.4, 13, 25, 3.4, 21, "war_gun", 1.5)
    return m


def build_rifle_bolt():
    m = Model(34, 10, 10)
    m.bar((-14, 0, 5), (12, 0, 5), 2.4, "bare_metal")
    m.bar((12, 0, 5), (15, 0, 5), 1.7, "brass")
    for x in (-12, -4, 4):
        m.bar((x, 0, 5), (x + 2, 0, 5), 2.9, "steel")
    m.bar((-9, -2, 5), (-9, -4.6, 4), 0.8, "bare_metal")         # its handle
    m.dot(-9, -4.4, 3.6, "war_gun", 1.4)
    return m


def build_rifle_mag():
    m = Model(16, 8, 24)
    X, Y, Z = m._grid()
    bend = (18 - Z) ** 2 * 0.012
    m.fill((np.abs(X - bend) < 5) & (np.abs(Y) < 2.4) & (Z > 1) & (Z < 18), "war_gun")
    m.fill((np.abs(X - bend) < 5.6) & (np.abs(Y) < 2.8) & (Z > 0) & (Z < 2), "orange2")
    for k in range(3):
        m.fill((np.abs(X - bend - 0.3) < 4) & (Y < -2) & (Y > -2.8) & (Z > 4 + k * 4.4) & (Z < 6 + k * 4.4), "gunmetal")
    m.bar((-3.5, 0, 19), (2.5, 0, 19), 1.4, "brass")             # the top round
    m.bar((2.5, 0, 19), (5.5, 0, 19), 1.2, "copper", r2=0.4)
    return m


def build_rifle_guard():
    m = Model(40, 12, 16)
    X, Y, Z = m._grid()
    a = np.arctan2(Z - 7, Y)
    r = np.hypot(Y, Z - 7)
    six = 5.0 / np.maximum(np.cos((a + math.pi / 6) % (math.pi / 3) - math.pi / 6), 0.5)
    m.fill((np.abs(X) < 18) & (r < six) & (r > 3), "orange")
    slot = (np.abs((X + 18) % 7 - 3.5) < 2) & (np.abs(X) < 17)
    m.fill(slot & (r > 3) & (np.abs(Z - 7) < 1.5), "dark", only_solid=True)
    m.fill(slot & (r > 3) & (np.abs(Z - 11) < 0.8), "dark", only_solid=True)
    m.box(-18, -2.6, 11.5, 18, 2.6, 13, "war_gun")
    for x in np.arange(-17, 17, 3):
        m.box(x, -2.6, 13, x + 1.5, 2.6, 14, "war_gun")
    for x in (-18.5, 17):
        m.fill((X > x) & (X < x + 1.5) & (r < six + 0.4) & (r > 3), "brass")
    return m


def build_rifle_barrel():
    m = Model(74, 10, 12)
    X, Y, Z = m._grid()
    m.bar((-34, 0, 6), (28, 0, 6), 2.3, "bare_metal")
    a = np.arctan2(Z - 6, Y)
    m.fill((X > -18) & (X < 24) & (np.hypot(Y, Z - 6) > 1.9) & (np.cos(a * 6) > 0.4), "steel2", only_solid=True)
    m.bar((-36, 0, 6), (-31, 0, 6), 3.0, "war_gun")
    m.bar((27, 0, 6), (36, 0, 6), 3.6, "war_gun")                # muzzle brake
    for x in (28.5, 31, 33.5):
        m.box(x, -4, 5, x + 1.2, 4, 7.5, "dark", only_solid=True)
    m.bar((35.5, 0, 6), (37, 0, 6), 1.8, "dark")
    m.bar((26, 0, 6), (27, 0, 6), 3.0, "brass")
    return m


def build_rifle_scope():
    m = Model(46, 12, 16)
    m.bar((-14, 0, 9), (12, 0, 9), 2.7, "war_gun")
    m.bar((10, 0, 9), (20, 0, 9), 3.2, "war_gun", r2=4.6)
    m.bar((20, 0, 9), (21, 0, 9), 4.8, "brass")
    m.bar((20.6, 0, 9), (21.6, 0, 9), 3.8, "cyan")
    m.bar((-21, 0, 9), (-14, 0, 9), 4.0, "war_gun")
    m.bar((-22, 0, 9), (-21, 0, 9), 3.1, "cyan_dim")
    m.bar((0, 0, 9), (0, 0, 14), 2.2, "gunmetal")                # turrets
    m.bar((0, 0, 13), (0, 0, 14.4), 2.5, "brass")
    m.bar((0, 0, 9), (0, -5, 9), 2.0, "gunmetal")
    for x in (-9, 7):
        m.box(x, -3, 0, x + 3, 3, 7, "orange2")
        m.box(x, -3.4, 7, x + 3, 3.4, 9, "orange")
        m.dot(x + 1.5, -3.4, 5, "bare_metal", 0.8)
    return m


def build_rifle_round():
    m = Model(18, 6, 6)
    m.bar((-7, 0, 3), (2.5, 0, 3), 1.8, "brass")
    m.bar((-7.6, 0, 3), (-6.8, 0, 3), 2.1, "gold")
    m.bar((2.5, 0, 3), (4, 0, 3), 1.8, "brass", r2=1.2)
    m.bar((4, 0, 3), (8, 0, 3), 1.2, "copper", r2=0.3)
    return m


def build_line():
    """Three places at the firing line, screens between them, a desk to set the targets."""
    m = Model(112, 16, 28)
    for i in range(4):
        x = -53 + i * 34.5
        m.block(x, -7, 0, x + 2, 7, 5, "war_gun2", 0.5)
        m.box(x + 0.5, -6, 5, x + 1.5, 6, 23, "glass")
        for y in (-6.5, 5.5):
            m.box(x, y, 5, x + 2, y + 1, 24, "brass")
        m.box(x, -6.5, 23, x + 2, 6.5, 24.5, "brass")
        m.box(x + 0.5, -7.2, 6, x + 1.5, -6.6, 22, "lamp_amber")
    for i in range(3):
        x = -50 + i * 34.5
        m.box(x, -3, 9, x + 30, 5, 11, "ivory2")
        m.box(x, -3.5, 9, x + 30, -3, 11, "brass")
        m.box(x + 1, 3, 0, x + 29, 5, 9, "wood_warm2")
        for k in range(5):
            m.box(x + 2 + k * 5.6, 2.8, 1, x + 5 + k * 5.6, 3, 8, "bark")
        _longgun(m, x + 5, 1.5, 11.6, ("atlas_green", "war_gun", "ivory2")[i], ("wood_warm", "wood_warm2", "atlas_green2")[i], i)
        m.box(x + 1, -2, 11, x + 4, 1, 13, "bark")
        m.box(x + 1.5, -1.5, 13, x + 3.5, 0.5, 13.5, "brass")
    m.box(-5, -4.5, 11, 5, -3, 16, "gunmetal2")                  # the target desk's screen
    m.box(-4.4, -4.8, 11.6, 4.4, -4.4, 15.4, "cyan_dim")
    m.box(-3, -5, 13, -1, -4.7, 14, "cyan")
    m.box(1, -5, 12.4, 3, -4.7, 14.4, "cyan")
    return m


def _scan(m):
    """A thing of light: every third layer left out."""
    for z in range(m.sz):
        if z % 3 == 2:
            m.g[:, :, z] = 0
    return m


def build_holo(v):
    m = Model(20, 10, 34)
    m.soft = False
    a, b = ("cyan_dim", "cyan") if v == 0 else ("neon_red2", "neon_red")
    m.block(-2.6, -2.4, 24, 2.6, 2.4, 30, a, 1.5)
    m.box(-2.2, -2.8, 26, 2.2, -2.2, 27.6, b)
    m.block(-4.5, -2.4, 13, 4.5, 2.4, 23.5, a, 1.5)
    m.block(-1.6, -3, 17, 1.6, -2, 20, b, 0.5)
    for s in (-1, 1):
        m.block(s * 2.4 - 1.7, -1.8, 1, s * 2.4 + 1.7, 1.8, 13, a, 1)
        m.block(s * 6 - 1.4, -1.6, 13, s * 6 + 1.4, 1.6, 23, a, 1)
        m.block(s * 5.6 - 2, -2, 21, s * 5.6 + 2, 2, 24.4, b, 1)
    if v:
        m.bar((-7, -3, 15), (7, -3, 19), 1.0, b)
    else:                                                         # behind a shield
        m.block(-8, -4, 6, 1, -3, 21, b, 1)
        m.block(-6.5, -4.4, 8, -0.5, -2.6, 19, 0, 1)
    return _scan(m)


def build_holo_pad():
    m = Model(20, 14, 4)
    X, Y = _plan(m)
    o = np.hypot(X / 9, Y / 6)
    m.col(o < 1, 0, 1.5, "gunmetal2")
    m.col(o < 0.82, 1, 2, "brass")
    m.col(o < 0.68, 1.5, 2.5, "helix_glow")
    return m


def build_engrave():
    """The engraver's bench: a gun in a padded vice, a glass on an arm, brass and tools."""
    m = Model(70, 26, 34)
    m.block(-33, -10, 11, 33, 11, 13.5, "wood_warm", 1)
    m.box(-33, -10.5, 11, 33, -10, 13, "brass")
    for s in (-1, 1):
        x0 = s * 23 - 9
        m.block(x0, -8, 0, x0 + 18, 10, 11, "bark", 0.5)
        for z in (1.5, 4.8, 8):
            m.box(x0 + 1, -8.6, z, x0 + 17, -7.8, z + 2.6, "wood_warm2")
            m.box(x0 + 7.5, -9.2, z + 1, x0 + 10.5, -8.5, z + 1.6, "brass")
    m.box(-33, 9, 13, 33, 11, 28, "wood_warm2")                   # board of tools behind
    m.box(-33, 8.6, 27, 33, 11.4, 28.5, "brass")
    rnd = random.Random(3)
    for k in range(17):
        x = -30 + k * 3.7
        h = rnd.choice((4, 6, 8))
        m.box(x, 8, 24 - h, x + 0.8, 9, 24, "bare_metal")
        m.box(x - 0.3, 7.8, 21, x + 1.1, 9, 25, rnd.choice(("war_red2", "wood_warm", "orange", "corv_gold2")))
    for x in (-8, 7):                                               # the vice
        m.block(x - 1.5, -5, 13.5, x + 1.5, 1, 18, "gunmetal", 0.5)
        m.box(x - 1.5, -4.5, 18, x + 1.5, 0.5, 19, "war_red2")
    _longgun(m, -12, -2, 19, "ivory2", "wood_warm", 1)
    for k in range(4):
        m.box(-4 + k * 1.6, -3, 20 + k % 2, -3.2 + k * 1.6, -2.6, 20.8 + k % 2, "gold")
    m.bar((18, 3, 13.5), (16, 1, 24), 0.8, "brass")                 # the glass
    m.bar((16, 1, 24), (6, -3, 27), 0.8, "brass")
    X, Y, Z = m._grid()
    d = np.hypot(X - 4, (Y + 4) * 1.2)
    m.fill((d < 4.4) & (np.abs(Z - 27) < 0.8), "brass")
    m.fill((d < 3.4) & (np.abs(Z - 27) < 0.8), "glass")
    for x, y in ((-28, -6), (-24, -4), (-27, -1)):                  # tray of plates
        m.box(x, y, 13.5, x + 4, y + 3, 14.2, "gold2")
        m.box(x + 1, y + 1, 14.2, x + 3, y + 2, 14.6, "gold")
    m.block(24, -6, 13.5, 29, -2, 17, "ivory", 1)
    m.box(25.5, -5, 17, 27.5, -3, 17.5, "bark2")
    m.bar((30, 5, 13.5), (30, 5, 24), 0.7, "brass")
    m.block(26, 2, 24, 33, 7, 27, "orange", 1.5)
    m.box(27, 2.5, 23.5, 32, 6.5, 24, "lamp_white")
    return m


def build_drawers():
    """Wall of small drawers with a ladder on a rail: every spring and screw."""
    m = Model(64, 14, 48)
    m.block(-31, -4, 0, 31, 6, 46, "bark", 0.5)
    rnd = random.Random(9)
    for i in range(10):
        for k in range(8):
            x, z = -30 + i * 6, 4 + k * 5
            m.box(x, -4.6, z, x + 5.4, -3.8, z + 4.4, rnd.choice(("wood_warm", "wood_warm2", "wood_warm")))
            m.box(x + 1, -5, z + 2.6, x + 4.4, -4.4, z + 3.6, "fabric_oat")
            m.box(x + 2.2, -5.2, z + 1, x + 3.2, -4.4, z + 1.8, "brass")
    m.box(-28, -7, 14, -23, -4, 18, "wood_warm")                  # one left open
    m.box(-27.5, -6.6, 16, -23.5, -4.4, 18.2, "bare_metal")
    m.box(-32, -5, 0, 32, 6, 3, "war_gun2")
    m.box(-32, -5.5, 44.5, 32, 6, 47, "ivory2")
    m.bar((-31, -7, 43.5), (31, -7, 43.5), 0.7, "brass")
    for x in (12, 19):
        m.bar((x, -11 + 0, 0), (x, -7, 44), 0.8, "wood_warm")
    for z in np.arange(4, 42, 4.5):
        y = -11 + 4 * z / 44
        m.box(12, y - 1, z, 19, y + 0.6, z + 1, "wood_warm2")
    return m


def build_stockrack():
    """Stocks in a dozen woods, and barrels stood in a stand."""
    m = Model(48, 16, 34)
    m.block(-23, -7, 0, 23, 7, 3, "war_gun2", 1)
    m.box(-22, -6, 3, 22, 6, 4, "orange2")
    for x in (-23, 21):
        m.box(x, 0, 3, x + 2, 5, 32, "brass")
    m.box(-22, 2, 26, 22, 4, 28, "wood_warm2")
    woods = ("wood_warm", "bark", "ochre2", "wood_warm2", "ivory2", "bark2")
    for k in range(6):                                              # stocks hung butt down
        x = -18.5 + k * 4.6
        m.box(x - 1.6, -1, 8, x + 1.6, 2, 15, woods[k])
        m.box(x - 1.1, -0.6, 15, x + 1.1, 1.6, 23, woods[k])
        m.box(x - 1.6, -1, 7, x + 1.6, 2, 8, "dark")
        m.box(x - 1, -0.8, 23, x + 1, 1.8, 26, "bare_metal")
    for k in range(6):
        x = 11 + (k % 3) * 3.6
        y = -4 + (k // 3) * 4
        m.bar((x, y, 4), (x, y, 26 + (k * 5) % 7), 1.1, ("bare_metal", "steel2", "war_gun")[k % 3])
    m.block(8, -6.5, 8, 21.5, 2, 10, "brass", 1)
    return m


# ============================================================== the robot arm


def build_arm_foot():
    m = Model(22, 20, 16)
    X, Y = _plan(m)
    d = np.hypot(X, Y)
    m.col(d < 9, 0, 2, "war_gun2")
    m.col(d < 7.6, 2, 5, "ivory2")
    m.col((d < 8) & (d > 7), 3, 4, "orange")
    m.col(d < 5.6, 5, 8, "gunmetal")
    for s in (-1, 1):
        m.block(-4, s * 4 - 1.2, 6, 4, s * 4 + 1.2, 15, "ivory2", 1)
        m.bar((0, s * 4, 12), (0, s * 5.8, 12), 2.2, "brass")
    return m


def _joint(m, x, z, r, w, mt="brass"):
    m.bar((x, -w, z), (x, w, z), r, mt)
    m.bar((x, -w - 0.6, z), (x, w + 0.6, z), r * 0.55, "gunmetal2")


def build_arm_upper():
    """From x = 0 to 24; pivot at (0, 0, 5)."""
    m = Model(60, 10, 10)
    m.block(1, -2.4, 2.4, 23, 2.4, 7.6, "ivory2", 0.5)
    m.box(4, -2.8, 3.6, 20, 2.8, 4.4, "orange")
    m.box(3, -1.4, 7.4, 21, 1.4, 8.4, "gunmetal2")
    m.sag((2, -2.6, 7.6), (22, -2.6, 7.6), -1.2, 0.5, "dark")
    _joint(m, 0, 5, 3.4, 3)
    _joint(m, 24, 5, 3.0, 2.6)
    return m


def build_arm_fore():
    """From x = 0 to 22; pivot at (0, 0, 4)."""
    m = Model(56, 8, 8)
    m.block(1, -1.8, 2.2, 14, 1.8, 5.8, "ivory2", 0.5)
    m.bar((13, 0, 4), (21, 0, 4), 1.3, "bare_metal")
    m.box(3, -2.1, 3.4, 12, 2.1, 4.2, "orange")
    _joint(m, 22, 4, 1.9, 1.8, "gunmetal")
    return m


def build_arm_hand():
    """Three fingers pointing along x; pivot at (0, 0, 4)."""
    m = Model(28, 8, 8)
    m.bar((0, 0, 4), (4, 0, 4), 2.2, "gunmetal")
    m.bar((3.6, 0, 4), (4.4, 0, 4), 2.5, "brass")
    for a in range(3):
        c, s = math.cos(a * TAU / 3 + 0.5), math.sin(a * TAU / 3 + 0.5)
        m.bar((4, c * 1.8, 4 + s * 1.8), (7.5, c * 2.8, 4 + s * 2.8), 0.7, "bare_metal")
        m.bar((7.5, c * 2.8, 4 + s * 2.8), (10.5, c * 1.2, 4 + s * 1.2), 0.6, "bare_metal")
    m.bar((4, 0, 4), (5.4, 0, 4), 0.9, "helix_glow")
    return m


# ============================================================ the armour hall


def build_track():
    """An oval belt, 228 x 136 voxels, its slats running round it; open in the middle."""
    m = Model(232, 140, 7)
    m.soft = False
    X, Y = _plan(m)
    rx, ry = 114.0, 68.0
    o = np.hypot(X / rx, Y / ry)
    a = np.arctan2(Y / ry, X / rx)
    # the belt's own line: 14 voxels in from its rim all the way round
    d = (1 - o) * rx * ry / np.maximum(np.hypot(ry * np.cos(a), rx * np.sin(a)), 1e-6)
    band = (d > 0) & (d < 28)
    m.col(band, 0, 3, "war_gun2")
    m.col(band & ((d < 3) | (d > 25)), 3, 4.5, "ivory2")
    m.col(band & (((d > 2.4) & (d < 3)) | ((d > 25) & (d < 25.6))), 4, 5, "brass")
    m.col(band & (d >= 3) & (d <= 25), 3, 3.5, "gunmetal")
    m.col(band & (d >= 3) & (d <= 25) & (np.floor(a / TAU * 150) % 2 == 0), 3, 3.5, "gunmetal2")
    m.col(band & (np.abs(d - 14) < 1), 3, 3.5, "brass")
    m.col(band & (np.abs(d - 0.6) < 0.7) & (np.floor(a / TAU * 90) % 2 == 0), 1, 2.5, "lamp_amber")
    m.col(band & (np.abs(d - 1.5) < 0.8) & (np.floor(a / TAU * 90) % 9 == 0), 4.5, 5.5, "lamp_amber")
    return m


def build_disc():
    m = Model(24, 20, 5)
    m.soft = False
    X, Y = _plan(m)
    o = np.hypot(X / 11, Y / 8.6)
    m.col(o < 1, 0, 2, "ivory2")
    m.col((o < 1) & (o > 0.88), 1.5, 2.5, "brass")
    m.col((o < 0.84) & (o > 0.74), 2, 2.5, "helix_glow")
    m.col(o < 0.72, 2, 2.5, "orange2")
    return m


def build_dais():
    m = Model(116, 66, 12)
    m.soft = False
    X, Y = _plan(m)
    a = np.arctan2(Y / 30, X / 54)
    for rx, ry, z0, z1, mt in ((55, 31, 0, 3, "war_gun2"), (49, 27, 3, 6, "fabric_oat2"), (22, 15, 6, 9, "bark")):
        o = np.hypot(X / rx, Y / ry)
        m.col(o < 1, z0, z1, mt)
        m.col((o < 1) & (o > 1 - 2.2 / rx), z1 - 0.5, z1, "brass")
    o = np.hypot(X / 52, Y / 29)
    m.col((np.abs(o - 1) < 0.02) & (np.floor(a / (math.pi / 36)) % 2 == 0), 2.5, 3.5, "lamp_amber")
    o = np.hypot(X / 17, Y / 11.5)
    m.col((o < 1) & (o > 0.86), 8.5, 9.5, "helix_glow")
    m.col(o < 0.8, 8.5, 9, "gunmetal2")
    o = np.hypot(X / 40, Y / 23)
    m.col((np.abs(o - 1) < 0.03) & (np.floor(a / (math.pi / 20)) % 2 == 0), 5.5, 6, "orange")
    return m


def build_gantry():
    """The frame over the stand: two legs, a bridge the pieces come down from."""
    m = V.Model(96, 14, 84)                                   # too tall and wide for the finer grid
    for s in (-1, 1):
        x = s * 40
        m.box(x - 5, -6, 0, x + 5, 6, 5, "war_gun2")
        m.box(x - 5, -7, 2, x + 5, -6, 3, "brass")
        m.box(x - 3, -4, 5, x + 3, 4, 70, "ivory2")
        m.box(x - 4, -3, 5, x + 4, 3, 70, "ivory2")
        m.box(x - 1, -5, 8, x + 1, -4, 64, "lamp_amber")
        for z in (20, 42):
            m.box(x - 5, -5, z, x + 5, 5, z + 2, "brass")
        for k in range(12):                                     # a brace into the bridge
            m.box(x - s * k - 2, -1, 57 + k, x - s * k + 2, 1, 60 + k, "brass")
    m.box(-46, -5, 70, 46, 5, 76, "ivory2")
    m.box(-44, -6, 71, 44, -5, 75, "orange2")
    m.box(-43, -7, 73, 43, -6, 74, "brass")
    m.box(-47, -6, 76, 47, 6, 77, "brass")
    for x in range(-30, 31, 6):
        m.box(x - 1, -2, 69, x + 1, 2, 70, "lamp_white")
    for x in (-24, -8, 8, 24):                                  # reels on top
        m.box(x - 4, -2, 77, x + 4, 2, 81, "gunmetal")
        for s in (-1, 1):
            m.box(x + s * 4 - 1, -3, 77, x + s * 4 + 1, 3, 82, "brass")
    return m


def build_bath():
    """The plating bath: a glazed tank of glowing blue, its pumps and gauges."""
    m = Model(72, 36, 26)
    m.soft = False
    m.block(-34, -14, 0, 34, 15, 18, "ivory2", 2)
    m.block(-31, -11, 5, 31, 12, 19, 0, 2)
    m.block(-31, -11, 4, 31, 12, 14, "liq_coolant", 2)
    m.box(-34, -14.5, 0, 34, 15, 2.5, "war_gun2")
    X, Y, Z = m._grid()
    rim = (np.abs(X) < 34) & (Y > -14) & (Y < 15) & ~((np.abs(X) < 31) & (Y > -11) & (Y < 12)) & (Z > 17.5) & (Z < 19)
    m.fill(rim, "brass")
    m.box(-28, -14.4, 6, 28, -13, 14, "cyan_dim")                  # the window in its side
    for x in (-14, 0, 14):
        m.box(x - 0.7, -14.7, 5, x + 0.7, -13.8, 15, "brass")
    m.box(-28.6, -14.7, 5, 28.6, -13.8, 6, "brass")
    m.box(-28.6, -14.7, 14, 28.6, -13.8, 15, "brass")
    for k in range(9):
        m.dot(-25 + k * 6.3, -14.4, 8 + (k * 5) % 5, "helix_glow", 0.7)
    for s in (-1, 1):                                               # masts the plates ride on
        m.block(s * 33 - 2, 9, 18, s * 33 + 2, 13, 25, "gunmetal", 0.5)
    return m


def build_dip():
    """Plates wired to a bar; the bar goes up and down."""
    m = Model(72, 10, 30)
    m.soft = False
    m.bar((-33, 0, 27), (33, 0, 27), 1.3, "bare_metal")
    m.block(-6, -2.5, 25, 6, 2.5, 29.5, "orange", 1)
    for i, x in enumerate((-22, -8, 8, 22)):
        b = ("gold", "bare_metal", "copper", "gold")[i]
        for s in (-3, 3):
            m.bar((x + s, 0, 19), (x + s, 0, 27), 0.35, "copper")
        m.block(x - 5, -1.5, 8, x + 5, 1.5, 19, b, 1.5)
        m.block(x - 3.5, -1.2, 3, x + 3.5, 1.2, 8, b, 1)
        m.box(x - 3.5, -2, 12, x - 0.6, -1.4, 17, "gold2" if b == "gold" else "steel2")
        m.box(x + 0.6, -2, 12, x + 3.5, -1.4, 17, "gold2" if b == "gold" else "steel2")
    return m


def build_cutter():
    """Cutting table: a sheet with half a suit's plates already cut out of it."""
    m = Model(78, 40, 16)
    m.soft = False
    m.block(-37, -17, 0, 37, 17, 10, "ivory2", 1.5)
    m.box(-37, -17.5, 0, 37, 17, 2, "war_gun2")
    m.box(-35, -17.6, 5, 35, -17, 7, "orange")
    m.block(-34, -14, 10, 34, 14, 11, "gunmetal2", 1)
    m.box(-31, -12, 11, 31, 12, 12, "bare_metal")
    X, Y, _ = m._grid()
    X2, Y2 = _plan(m)
    for cx, cy, w, h in ((-23, 4, 6, 6), (-23, -7, 5, 3), (-10, 5, 5, 5), (-9, -6, 6, 4), (3, 4, 6, 6)):
        d = np.maximum(np.abs(X2 - cx) / w, np.abs(Y2 - cy) / h) + 0.35 * np.minimum(np.abs(X2 - cx) / w, np.abs(Y2 - cy) / h)
        m.col(d < 1.1, 11, 12, "ember")
        m.col(d < 0.98, 11, 12, "steel2" if cx < -5 else "bare_metal")
        if cx < -20:
            m.col(d < 1.1, 11, 12, "dark")
    for y in (-15.5, 14.5):                                          # rails for the bridge
        m.box(-35, y, 10, 35, y + 1, 13, "brass")
    m.block(-37, 14, 10, -30, 17, 15, "gunmetal2", 0.5)
    m.box(-36, 13.6, 11.5, -31, 14.2, 14, "cyan")
    return m


def build_cutter_beam():
    m = Model(16, 40, 16)
    m.soft = False
    for s in (-1, 1):
        m.block(-4, s * 15.5 - 2, 0, 4, s * 15.5 + 2, 9, "orange", 0.5)
    m.block(-3.5, -17, 8, 3.5, 17, 13, "ivory2", 1)
    m.box(-1, -17, 13, 1, 17, 13.6, "brass")
    m.box(-3.8, -17.4, 9.5, 3.8, -16.8, 11.5, "lamp_amber")
    return m


def build_capes():
    """A rail of capes, hung in folds."""
    m = Model(60, 14, 34)
    m.soft = False
    for x in (-28, 26):
        m.block(x, -5, 0, x + 2, 5, 2, "brass", 0.5)
        m.bar((x + 1, 0, 2), (x + 1, 0, 31), 1, "brass")
        m.dot(x + 1, 0, 32, "gold", 1.6)
    m.bar((-27, 0, 30), (27, 0, 30), 0.8, "brass")
    X, Y, Z = m._grid()
    cols = (("war_red2", "war_red"), ("corv_navy2", "corv_navy"), ("ivory2", "ivory"), ("atlas_green2", "atlas_green"), ("umbra_black", "umbra_violet"))
    for i, (a, b) in enumerate(cols):
        cx = -21 + i * 10.5
        w = 2.4 + (29 - Z) * 0.085
        fold = 1.3 * np.sin((X - cx) * 1.9 + 0.05 * Z)
        on = (np.abs(X - cx) < w) & (Z > 4 + (i % 2)) & (Z < 28) & (np.abs(Y - fold) < 1.2)
        m.fill(on, a)
        m.fill(on & (np.sin((X - cx) * 1.9 + 0.05 * Z) < -0.35), b)
        m.fill(on & (Z < 6 + i % 2), "brass")
        m.box(cx - 3, -1.5, 27, cx + 3, 1.5, 29, "gunmetal")
        m.box(cx - 0.5, -2, 27.4, cx + 0.5, -1.3, 28.6, "gold")
    return m


def build_island():
    """A walnut island under glass."""
    m = Model(60, 26, 18)
    m.block(-28, -11, 0, 28, 11, 11, "wood_warm2", 2)
    m.box(-26, -11.6, 0, 26, 11, 2, "war_gun2")
    for x in np.arange(-24, 24, 8):
        m.box(x, -11.5, 3, x + 7, -10.8, 9, "wood_warm")
        m.box(x + 2.5, -12, 6, x + 4.5, -11.3, 6.8, "brass")
    m.block(-28.5, -11.5, 11, 28.5, 11.5, 12, "brass", 2)
    m.block(-26, -9, 11.5, 26, 9, 12.5, "corv_navy2", 1)
    for i, x in enumerate((-20, -7, 7, 20)):
        b, t = FH.SHELLS[i]
        if i % 2 == 0:                                             # a pair of gauntlets
            for s in (-1, 1):
                m.block(x + s * 3 - 2, -5, 12.5, x + s * 3 + 2, 2, 14.5, b, 1)
                m.block(x + s * 3 - 2.4, 2, 12.5, x + s * 3 + 2.4, 5, 15, t, 1)
                for k in range(3):
                    m.box(x + s * 3 - 1.8 + k * 1.3, -7, 12.5, x + s * 3 - 0.8 + k * 1.3, -5, 13.5, "dark")
        else:                                                       # a visor and a belt
            m.block(x - 5, 1, 12.5, x + 5, 5, 15, b, 1.5)
            m.box(x - 4, 0.6, 13, x + 4, 1.4, 14.5, "fire_yellow" if i == 1 else "cyan")
            m.block(x - 5, -6, 12.5, x + 5, -3, 13.5, "bark", 1)
            m.block(x - 1.5, -6.4, 12.5, x + 1.5, -2.6, 14, "gold", 0.5)
    return m


def build_bench():
    m = Model(44, 34, 40)
    X, Y = _plan(m)
    d = np.hypot(X / 19, Y / 14.5)
    m.col(d < 1, 0, 2, "war_gun2")
    m.col(d < 1, 2, 5.5, "wood_warm2")
    m.col(d < 1.02, 5.5, 8, "orange2")
    a = np.arctan2(Y, X)
    m.col((d < 1.02) & (np.abs((a / TAU * 14) % 1 - 0.5) > 0.44), 7.5, 8, "orange")
    m.col(d < 0.52, 0, 12, "ivory2")
    m.col((d < 0.54) & (d > 0.44), 11.5, 12.5, "brass")
    m.col(d < 0.44, 11, 12, "ter_soil")
    m.bar((0, 0, 11), (0.6, 0, 22), 1.1, "bark")
    rnd = random.Random(4)
    X3, Y3, Z3 = m._grid()
    for k in range(9):
        t = k * 2.4
        r = 4.2 if k else 0
        cx, cy, cz = r * math.cos(t), r * math.sin(t), 25 + (k % 3) * 3.4
        q = np.hypot(np.hypot((X3 - cx) / 4.6, (Y3 - cy) / 4.4), (Z3 - cz) / 3.4)
        m.fill(q < 1, ("leaf1", "leaf2", "leaf3")[k % 3])
    n = F.noise3(m.g.shape, 3, 5)
    leaf = np.isin(m.g, [V.M["leaf1"], V.M["leaf2"], V.M["leaf3"]])
    m.g[leaf & (n > 0.72)] = 0
    for _ in range(26):
        t, z = rnd.random() * TAU, 23 + rnd.random() * 10
        m.dot(7 * math.cos(t), 7 * math.sin(t), z, "ter_flower", 0.7)
    return m


P = "vx_ss_"
MODELS = {
    "floor_guns": build_floor_guns, "floor_suits": build_floor_suits,
    "wall": build_wall, "wall_v2": build_wall_niche, "wall_sign": build_wall_sign, "wall_rail": build_wall_rail, "hanger": build_hanger,
    "side": lambda: build_side(26), "side_low": lambda: build_side(12), "glass": build_glass,
    "window_guns": build_window_guns, "window_suits": build_window_suits, "column": build_column, "ring": build_ring,
    "plinth": build_plinth, "rifle_stock": build_rifle_stock, "rifle_body": build_rifle_body, "rifle_bolt": build_rifle_bolt, "rifle_mag": build_rifle_mag,
    "rifle_guard": build_rifle_guard, "rifle_barrel": build_rifle_barrel, "rifle_scope": build_rifle_scope, "rifle_round": build_rifle_round,
    "line": build_line, "holo": lambda: build_holo(0), "holo_v2": lambda: build_holo(1), "holo_pad": build_holo_pad,
    "engrave": build_engrave, "drawers": build_drawers, "stockrack": build_stockrack,
    "arm_foot": build_arm_foot, "arm_upper": build_arm_upper, "arm_fore": build_arm_fore, "arm_hand": build_arm_hand,
    "track": build_track, "disc": build_disc, "dais": build_dais, "gantry": build_gantry,
    "bath": build_bath, "dip": build_dip, "cutter": build_cutter, "cutter_beam": build_cutter_beam,
    "capes": build_capes, "island": build_island, "bench": build_bench,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        man = MODELS[n]().export(P + n, blend=not fast, preview=not fast)
        print(P + n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
