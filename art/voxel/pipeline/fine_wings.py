"""Four ships that are all wing: the Scythe, a pirate's black raider hung on
armour plates; Halcyon's Sirocco, a racer with a crescent of a wing; and
WarTech's two split fighters, whose wings open when a fight starts (drive
"fight" in godot/src/art/ship_parts.gd). The Katar's outer blocks slide off on
rails, the Glaive's stacked blades scissor apart on one pivot a side.
"""
import numpy as np

import fine_halcyon as HC
import fine_wartech as WT
from fine_crews import FIRE
from fine_kit import SKULL, Hull, pchip
from fine_small import cargo
from fine_works import Rig

BLACK, BONE, RED, IRON, STEEL, PALE = "war_gun2", "ivory", "war_red", "gunmetal", "steel", "steel2"


def plate(m, pts, top, th, mat, trim=None, bevel=1.4, tw=1.0):
    """Armour slab whose top follows top(|y|)."""
    z = top(m.a2)
    m.prism(pts, z - th, z, mat, bevel=bevel, under=1.2, trim=trim, tw=tw)


def strip(y0, y1, aft, fore):
    """Outline of a wing between two spans, its edges given over the span."""
    ys = np.linspace(y0, y1, 6)
    return [(fore(y), y) for y in ys] + [(aft(y), y) for y in ys[::-1]]


def curve(pts, n=7):
    """Rounded outline through (x, y) corners."""
    t = np.arange(len(pts))
    u = np.linspace(0, len(pts) - 1, n * (len(pts) - 1) + 1)
    p = np.asarray(pts, float)
    return list(zip(pchip(t, p[:, 0], u), pchip(t, p[:, 1], u)))


def sweep(m, st, mat, top=2.2, bot=2.2):
    """loft() whose middle wanders: stations (x, y middle, half width, z
    bottom, z widest, z top), both sides at once. Returns its mask."""
    st = np.asarray(st, float)
    x = m.X[:, 0, 0]
    yc, hw, z0, zm, z1 = (pchip(st[:, 0], st[:, k], x)[:, None, None] for k in range(1, 6))
    on = (x >= st[:, 0].min()) & (x <= st[:, 0].max())
    dy = np.abs(m.AY - yc) / np.maximum(hw, 1e-3)
    up = m.Z >= zm
    dz = np.where(up, (m.Z - zm) / np.maximum(z1 - zm, 1e-3), (zm - m.Z) / np.maximum(zm - z0, 1e-3))
    p = np.where(up, top, bot)
    q = (dy ** p + dz ** p <= 1) & on[:, None, None]
    m.fill(q, mat)
    return q


# ---------------------------------------------------------------- the Scythe


def scythe():
    m = Hull(138, 112, 43, .62)
    span = [8, 22, 38, 52]
    lead, tail = [12, 2, 4, 16], [-40, -36, -24, -6]

    def top(y):
        return 27 - np.clip((y - 12) / 38, 0, 1.2) ** 1.25 * 17

    def fore(y):
        return np.interp(y, span, lead)

    def aft(y):
        return np.interp(y, span, tail)

    # a dark frame under the armour, then three plates a side with the frame showing between
    plate(m, strip(8, 50, lambda y: aft(y) + 3, lambda y: fore(y) - 3), lambda y: top(y) - 2.4, 5, IRON, bevel=.6)
    front = np.interp(m.a2, span, lead)
    for y0, y1, c, th in ((10, 23, BLACK, 9), (25, 37, IRON, 8), (39, 51.5, BLACK, 7)):
        p = strip(y0, y1, aft, fore)
        plate(m, p, top, th, c, trim=PALE if c == BLACK else None, bevel=1.8)
        d = m.dist(p)
        edge = m.x2 > front - 3.0
        m.ink((d > 0) & edge, BONE)
        m.ink((d > 0) & (m.x2 > front - 4.4) & ~edge, "dark")
    # sunk vents, salvaged plates, and jacks over each joint
    m.vent(-26, -14, 12.5, 20.5, slat=PALE, step=1.24)
    m.sheet(m.rect(-18, -7, 27.5, 34.5), "rusty", 1)
    m.sheet(m.rect(-8, 1, 41.5, 47), "olive2", 1)
    m.sheet(m.rect(-6, -1, 13, 20), RED, 1)
    for y, xs in ((24, (-20, -6)), (38, (-14, 0))):
        for x in xs:
            m.tube((x, y - 4.5, top(y - 4.5) + 1.2), (x, y + 4.5, top(y + 4.5) + 1.2), 1.5, PALE)
            m.tube((x, y - 4.5, top(y - 4.5) + 1.2), (x, y, top(y) + 1.2), 2.1, IRON)
    # a gun pod on each wing tip
    m.loft([(-20, 2.4, 8, 11, 14), (-10, 4.4, 5, 11, 17), (12, 4.4, 5, 11, 17), (22, 3, 7, 11, 15)], BLACK, yc=49.5, top=3.4, bot=3)
    m.paint((np.abs(m.X - 14) < 1) & (m.AY > 44), RED, only=(BLACK,))
    m.paint((np.abs(m.X + 8) < .8) & (m.AY > 44.5), PALE, only=(BLACK,))
    m.barrel(18, 44, 49.5, 11, 2.2, hot="lamp_red_dim")
    m.bell(-26, 49.5, 11, 3.2, 7, glow=FIRE, rim="ember")
    # the deep engine body
    m.loft([(-52, 11, 8, 19, 29), (-34, 14.5, 5, 19, 34), (-10, 14, 5, 19, 34), (8, 10.5, 8, 19, 30), (18, 7.5, 11, 19, 27)], BLACK, top=3.2, bot=2.8)
    m.prism([(6, 0), (4, 6), (-8, 10), (-38, 10.5), (-46, 7), (-46, 0)], 30, 35.5, IRON, bevel=1.6, trim=PALE, tw=1.0)
    m.vent(-40, -30, 1.5, 8, slat=PALE, step=1.24)
    m.sheet(m.rect(-26, -13, -1, 6.6), BLACK, 1)
    m.decal(SKULL, -19.5, 0, BONE, px=.85, dark="soot")
    m.tube((-6, 0, 34), (-6, 0, 38), 5, BLACK, yside=False)
    m.tube((-6, 0, 37.4), (-6, 0, 39.4), 3.6, PALE, yside=False)
    m.tube((-4, 2, 37.8), (11, 2, 38.6), 1.1, IRON)
    # a thick neck: collars, side pipes, spine
    m.tube((10, 0, 20), (40, 0, 17.5), 7.4, IRON, yside=False)
    for x in (16, 22, 28, 34):
        m.tube((x, 0, 20 - (x - 10) * .083), (x + 2.2, 0, 19.8 - (x - 10) * .083), 8.4, PALE if x % 12 == 4 else BLACK, yside=False)
    m.tube((6, 8, 21), (40, 8, 18), 1.7, "rusty")
    m.tube((6, 7, 15), (40, 7, 13), 1.4, PALE)
    m.prism([(38, 0), (38, 2.6), (8, 3.6), (8, 0)], 25, 29.5, BLACK, bevel=1, trim=PALE, tw=.8)
    # the head: a hooded bridge with two lit windows over a hooked bone beak
    m.loft([(32, 8, 9, 16, 25), (42, 11.5, 7, 16, 27.5), (52, 9.6, 7.5, 15, 24.5), (60, 5.6, 8.5, 13.5, 19), (66.5, 2.6, 9.5, 12.5, 15)], BLACK, top=2.8, bot=2.6)
    m.prism([(67.5, 0), (66, 4), (54, 11), (42, 14.5), (34, 13.5), (34, 0)], 10, 14.6, IRON, bevel=1.4, under=2, trim=BONE, tw=1.3)
    m.loft([(56, 5.4, 6.4, 11, 15), (63, 3.6, 4.6, 9.6, 14.4), (68, 1.4, 3.4, 6.4, 10.4)], BONE, top=2.2, bot=2.2)

    def eye(g):
        return (m.X > 45 - g) & (m.X < 61 + g) & (m.AY > 2.2 - g) & (m.Z > 17.2 - g) & (m.Z < 17.6 + (62 - m.X) * .36 + g)
    m.paint(eye(1.1), PALE, only=(BLACK,))
    m.paint(eye(0), "ember", only=(PALE,))
    m.paint(eye(0) & (np.abs(m.X - 52) < .6), PALE, only=("ember",))
    m.paint(eye(0) & (m.X > 54) & (m.X < 57), "fire_orange", only=("ember",))
    m.sheet(m.rect(34, 56, -1, 1.4), RED, 1)
    m.barrel(54, 68, 8.6, 9.6, 1.2, hot="lamp_red_dim")
    m.fin([(-30, 30), (-46, 42.4), (-55, 42.4), (-50, 28)], 9, .35, 2, BLACK, trim=BONE, tw=1.2)
    m.bell(-66, 0, 19, 8.6, 15, glow=FIRE, rim="ember")
    m.bell(-60, 13.5, 18, 5, 13, glow=FIRE, rim="ember")
    m.nav(0, 50, -48)
    m.anchor("seat", 48, 0)
    m.anchor("door", -14, -14)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-30, 12), (-12, 12), (2, 9)])
    m.edges({BLACK: IRON}, 1.0)
    return m


# ---------------------------------------------------------------- the Sirocco

CRIMSON, CRIMSON2, IVORY, BRASS, AMBER = HC.R, HC.R2, HC.V, HC.B, HC.AM


def coach(m, q, belt):
    """Halcyon's two colours on a mask: crimson above, brass line, ivory below."""
    m.paint(q & (m.Z > belt), CRIMSON, only=(IVORY,))
    m.paint(q & (np.abs(m.Z - belt) < .8), BRASS, only=(CRIMSON, IVORY))


def heart(m, x0, x1, z, w=4.6):
    """The raised engine deck behind the seat: brass rim, sunk radiator, orange hatch."""
    n = x1 - x0
    m.prism(curve([(x1, 0), (x1 - n * .1, w * .75), (x1 - n * .45, w), (x0 + n * .1, w * .6), (x0, 0)]), z - 6, z, IVORY, bevel=1.2, trim=BRASS, tw=.8)
    m.vent(x0 + n * .18, x0 + n * .45, .9, w * .62, slat="radiator", step=.96)
    m.sheet(m.rect(x0 + n * .55, x0 + n * .8, -1, w * .55), "orange", 1)


def sirocco():
    m = Hull(116, 78, 32, .5)
    # the crescent: thick at the root, back past the engines to slim tanks
    z = 16.4 - np.clip((m.a2 - 8) / 28, 0, 1) ** 1.4 * 3.4
    p = curve([(24, 6), (14, 15), (-2, 25), (-22, 32.4), (-46, 34.6), (-34, 28), (-26, 20), (-23, 12), (-23, 5)])
    m.prism(p, z - 7 + np.clip((m.a2 - 8) / 28, 0, 1) * 2, z, CRIMSON, bevel=1.6, under=1.4, trim=BRASS, tw=1.1)
    d = m.dist(p)
    m.ink((d > 3.4) & (d < 4.4) & (m.x2 < 12), BRASS)
    m.vent(-15, -4, 12.4, 18.4, slat="radiator", step=.96)
    m.sheet((d > 5.4) & m.rect(-20, -13, 20.6, 25), "orange", 1)
    q = sweep(m, [(-50, 33.4, .8, 10.6, 11.6, 12.6), (-40, 33.2, 2.8, 8.4, 11.4, 14.6), (-26, 31.4, 3.6, 7.4, 11.4, 15.4), (-12, 28.4, 2.6, 8.6, 11.6, 14.6), (-3, 25.6, .8, 11, 11.8, 12.6)], IVORY, 2, 2)
    for x in (-38, -20):
        m.paint(q & (np.abs(m.X - x) < .9), BRASS, only=(IVORY,))
    # two engines, then the slim hull between them
    e = sweep(m, [(-40, 9.6, 5.4, 6, 11.8, 17.6), (-26, 10.4, 6, 5, 11.8, 18.6), (-8, 9.6, 5, 6, 11.6, 17.6), (8, 8, 2, 9, 11.4, 14)], IVORY)
    coach(m, e, 14.4)
    m.paint(e & (np.abs(m.X + 30) < 1), BRASS)
    on = HC.hull(m, [(-44, 2, 9, 13, 17), (-32, 5.6, 6, 13, 22), (-14, 8.6, 3, 12.6, 24), (8, 8.8, 2.8, 12, 22.4), (28, 6.6, 4.4, 11.4, 18), (44, 3.8, 6.6, 11, 14.4), (53, 1.8, 8.4, 10.6, 12.6)], 10.4, top=2.1, bot=2.2)
    m.paint(on & (m.X > 47), BRASS)
    m.sheet(m.rect(26, 47, -1, .9), BRASS, 1)
    m.canopy([(-2, 2.8, 19, 21, 23.6), (5, 4.8, 17, 20, 27), (13, 4.8, 15, 18.6, 25.6), (21, 3.2, 13, 16.4, 20.6), (26, 1.2, 12, 15, 17.2)], BRASS, bows=(5, 14), rim=.7)
    heart(m, -34, -5, 25.4)
    m.bell(-49, 9.8, 11.8, 5.2, 10, shell=BRASS)
    m.barrel(16, 40, 10.4, 8, 1.1, mat=BRASS, hot=AMBER)
    m.nav(-24, 33, -42)
    m.anchor("seat", 11, 0)
    m.anchor("door", -16, -9)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-22, 14), (-10, 14)])
    m.edges(HC.EDGE, 1.0)
    return m


# ---------------------------------------------------------------- the split fighters

DARK, GUN, LILAC, LAMP, BAND, GREY = WT.G2, WT.G1, WT.P, WT.LT, WT.R2, WT.G


def fuselage(m):
    """What the two split fighters share: a deep slab hull, seat forward, one
    big engine, two canted fins."""
    m.loft([(-38, 7.4, 6, 14, 21), (-24, 9.4, 4, 14, 23), (0, 9, 4, 13.6, 22.4), (18, 7.6, 4.6, 13, 20), (34, 5, 6.4, 12, 16), (43, 3, 8, 11.8, 14)], GUN, top=3, bot=2.8)
    m.paint((m.X > 35) & (m.AY < 8), RED, only=(GUN,))
    m.paint((np.abs(m.X - 34) < .9) & (m.AY < 8), LILAC, only=(GUN,))
    m.paint((np.abs(m.Z - 12.6) < .5) & (m.X > -34) & (m.X < 34) & (m.AY < 11), RED, only=(GUN,))
    m.canopy([(6, 3, 16, 18.6, 22), (12, 4.8, 15, 18, 25.4), (20, 4.6, 13, 16.6, 23.6), (28, 3, 11, 14.6, 18.4), (33, 1.2, 11, 13.6, 15.4)], LILAC, bows=(12, 20), rim=.8)
    m.prism([(4, 0), (3, 4), (-10, 6.4), (-30, 6.4), (-34, 4), (-34, 0)], 20, 25.6, DARK, bevel=1.4, trim=GREY, tw=.9)
    m.vent(-20, -9, 1.4, 5, slat=GREY, step=1)
    m.sheet(m.rect(-31, -23, -1, 4), "orange", 1)
    m.sheet(m.rect(-7, 3, -1, 1.2), RED, 1)
    m.barrel(24, 46, 5.4, 7, 1.2, hot="lamp_red_dim")
    m.bell(-48, 0, 14, 6.6, 11, band=BAND)
    m.fin([(-22, 20), (-36, 31), (-44, 31), (-41, 19)], 7, .25, 1.9, GUN, trim=GREY, tw=.8, tip=RED, tiph=3)


SLIDE = 9.0             # how far the Katar's outer blocks go


def katar():
    m = Rig(104, 76, 33, .5)
    # the inner half of the wing stays on the hull
    m.prism([(14, 8), (10, 16), (4, 18), (-30, 18), (-34, 8)], 7, 19, GUN, bevel=1.6, under=1.6, trim=GREY, tw=.9)
    m.vent(-20, -8, 10.4, 15.4, slat=GREY, step=1)
    m.sheet(m.rect(-3, 5, 10.6, 15.4), RED, 1)
    # what lies between the halves: rails, a hot core and the missiles
    mid = 18.4 + SLIDE / 2
    for x in (-27, 3):
        m.tube((x, 16, 13), (x, 20 + SLIDE, 13), 2.1, LILAC)
        m.tube((x, 16, 13), (x, 18 + SLIDE / 2, 13), 2.9, GREY)
    m.tube((-22, mid, 11), (-6, mid, 11), 3.6, "lamp_red")
    for x in (-23, -18, -13, -8):
        m.tube((x, mid, 11), (x + 1.6, mid, 11), 4.6, GREY)
    WT.missile(m, -4, 16, mid, 13, 1.7)

    def block():
        out = [(22, 18), (20, 25), (10, 29.6), (-24, 32), (-40, 34), (-38, 24), (-34, 17.4), (18, 17.4)]
        m.prism(out, 6, 20, DARK, bevel=2.2, under=2.2, trim=GREY, tw=.9)
        d = m.dist(out)
        m.prism([(10, 21), (8, 26), (-12, 28.4), (-14, 21)], 19, 22.6, GREY, bevel=1, trim=LILAC, tw=.8)
        m.sheet(m.rect(-9, -4, 22, 27), RED, 1)
        m.sheet(m.rect(-2, 0, 22, 27), LAMP, 1)
        m.ink((d > 0) & (d < 1.6) & (m.a2 > 22) & (m.x2 > -22), RED)
        m.cut((np.abs(m.x2 + 19) < .5) & (d > 1), 1, "dark")
        m.vent(-32, -23, 22, 28, slat=GREY, step=1)
        m.barrel(18, 44, 22.4, 13, 2.1, hot="lamp_amber")
        m.bell(-48, 25, 13, 5.6, 12, band=BAND)
    m.pair("vx_wk_katar_wing", (0, 25, 13), block, move="slide", drive=["fight"], out=[0.0, -SLIDE * 1.5, 0.0], hold=[-90, 72, 27], s=-1, flip=("out", "s"))
    fuselage(m)
    WT.number(m, WT.SEVEN, -28.5, 13, .7)
    m.nav(-34, 32, -41)
    m.anchor("seat", 17, 0)
    m.anchor("door", -14, -9)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-24, 13), (-10, 13)])
    m.edges(WT.EDGE, 1.0)
    return m


PIVOT = (-5, 15)        # the Glaive's drum, and how far back both blades lie when shut
SHUT, OPEN = -.74, .38


def glaive():
    m = Rig(108, 83, 36, .52)
    px, py = PIVOT
    r2 = np.hypot(m.x2 - px, m.a2 - py)

    ca, sa = np.cos(SHUT), np.sin(SHUT)

    def at(a, b):                          # a out along the blade, b towards its front
        return px + a * sa + b * ca, py + a * ca - b * sa
    tx, ty = at(30, 0)

    def blade(z0, c):
        pts = [at(-2, 8), at(12, 8.4), at(26, 6), at(30, 3), at(30, -3), at(26, -6), at(10, -8.4), at(-2, -7)]
        m.prism(pts, z0, z0 + 6.4, c, bevel=1.6, under=1.4, trim=GREY, tw=.9)
        d = m.dist(pts)
        a = (m.x2 - px) * sa + (m.a2 - py) * ca
        b = (m.x2 - px) * ca - (m.a2 - py) * sa
        m.sheet((d > 2) & (a > 10) & (a < 20) & (np.abs(b) < 4), GREY, 1)
        m.ink((d > 1.4) & (a > 21.8) & (a < 23.4), RED)
        m.ink((d > 1.4) & (a > 24.6) & (a < 25.8), LAMP)
        m.ink((d > 0) & (d < 1.5) & (b > 2) & (a > 8), RED)
        m.cut((np.abs(a - 9) < .5) & (d > .8), 1, "dark")
        m.g[(r2 < 7.6), int(z0 / m.f):int((z0 + 7.4) / m.f)] = 0        # it turns round the drum

    def gun(z):
        m.loft([(tx - 13, 2.2, z - 2.4, z, z + 2.4), (tx - 6, 3.4, z - 3.6, z, z + 3.6), (tx + 6, 3.4, z - 3.6, z, z + 3.6), (tx + 11, 2, z - 2.4, z, z + 2.4)], GUN, yc=ty, top=2.6, bot=2.6)
        m.paint((np.abs(m.X - tx - 7) < 1) & (np.abs(m.AY - ty) < 4) & (np.abs(m.Z - z) < 4.4), RED, only=(GUN,))
        m.barrel(tx + 8, tx + 24, ty, z, 1.7, hot="lamp_amber")

    def wing(tag, z0, c, sweep, **how):
        """A blade on the pivot, and the gun on its end, which turns back as far as the blade turns: it always points ahead."""
        n = len(m.works)
        m.pair("vx_wk_glaive_" + tag, (px, py, z0 + 3), lambda: blade(z0, c), move="turn", axis="z", drive=["fight"], sweep=sweep, flip=("sweep",), **how)
        m.pair("vx_wk_glaive_%s_gun" % tag, (tx, ty, z0 + 3), lambda: gun(z0 + 3.2), move="turn", axis="z", drive=["fight"], sweep=-sweep, flip=("sweep",), **how)
        for k, side in enumerate(("l", "r")):
            m.works[n + k]["name"] = m.works[n + 2 + k]["of"] = tag + "_" + side
    wing("low", 6, GUN, OPEN - SHUT, under=True)
    wing("high", 13.4, DARK, .12)
    # the shoulder: engine trunk and the pivot's drum
    m.prism([(12, 7), (9, 15), (0, 19), (-34, 17), (-38, 13), (-38, 7)], 5, 12.6, DARK, bevel=1.6, under=1.6, trim=GREY, tw=.8)
    r = np.hypot(m.X - px, m.AY - py)
    m.fill((r < 7.4) & (m.Z > 4) & (m.Z < 21.6), GREY)
    m.fill((r < 7.4) & (r > 5.8) & (m.Z > 20) & (m.Z < 22.8), LILAC)
    m.fill((r < 2.4) & (m.Z > 20) & (m.Z < 23), RED)
    m.ink((r2 < 5) & (r2 > 3.4), "lamp_red")
    m.bell(-49, 13.4, 12, 5.4, 12, band=BAND)
    m.tube((-38, 13.4, 12), (-18, 13.4, 12), 6, GUN)
    m.paint((np.abs(m.X + 26) < .9) & (m.AY > 8) & (m.AY < 20.4), LILAC, only=(GUN,))
    fuselage(m)
    m.nav(-30, 17, -41)
    m.anchor("seat", 17, 0)
    m.anchor("door", -14, -9)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-26, 13), (4, 12)])
    m.edges(WT.EDGE, 1.0)
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (scythe, sirocco, katar, glaive)}
SPLIT = dict(dirt=0.8, chips=0.9, rust=0.4)
USED = {"scythe": (64, dict(dirt=1.0, chips=1.0, rust=0.5)), "sirocco": (44, dict(dirt=0.5, chips=0.5)), "katar": (70, SPLIT), "glaive": (70, SPLIT)}
