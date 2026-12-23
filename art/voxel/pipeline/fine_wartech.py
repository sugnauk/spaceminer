"""WarTech Arms' wider range in the fine style (fine_kit.py): six warships
after the shapes of real combat aircraft and three that belong only in space,
under WarTech's own names and marks. Every one has parts that work
(fine_works.py): guns that spin, wings that swing, bays that open, racks that
empty.
Units are hull voxels, x forward, port +y.

  tusker      S  tank buster: straight wings, two engines on its back, one gun
  stiletto    S  dash interceptor: a manned missile with blades for wings
  broadsword  M  heavy interceptor: wide flat back, wings that swing
  cataphract  M  assault gunship: stepped bubbles, lift fans, rocket pods
  warhammer   L  heavy bomber: long swept wings, eight engines in pairs
  bombard     L  missile ship: a flying boat with six launch tubes on its back
  partisan    S  duellist: a needle between two charged tines, four burners
  poleaxe     L  assault bomber: a hammerhead of launch cells, bare reactors
  culverin    L  siege ship: a coil gun as long as the hull, lopsided round it
"""
import numpy as np

from fine_works import Rig as Hull
from fine_small import cargo

G, G2, G1, P, LT, R, R2 = "steel2", "war_gun2", "war_gun", "steel", "radiator", "war_red", "war_red2"
EDGE = {G2: "war_gun", G: P, P: LT, R2: R}


def nacelle(m, x0, x1, y, z, r, mat=G, lip=R, band=R2, bell=5.0, key=True):
    """Round engine pod: lipped intake with a fan inside, bell behind."""
    L = x1 - x0
    m.loft([(x0, r * 0.8, z - r * 0.8, z, z + r * 0.8), (x0 + L * 0.3, r, z - r, z, z + r), (x1 - L * 0.2, r, z - r, z, z + r),
            (x1, r * 0.9, z - r * 0.9, z, z + r * 0.9)], mat, yc=y, top=2, bot=2)
    q = np.hypot((m.AY if y else m.Y) - y, m.Z - z)
    m.fill((m.X > x1 - 1.3) & (m.X < x1 + 0.4) & (q < r * 0.98), lip)
    m.fill((m.X > x1 - 2.6) & (m.X < x1 + 0.5) & (q < r * 0.74), "empty")
    a = np.arctan2(m.Z - z, (m.AY if y else m.Y) - y)
    m.fill((np.abs(m.X - x1 + 3.0) < 0.6) & (q < r * 0.76), "dark")
    m.fill((np.abs(m.X - x1 + 2.8) < 0.6) & (q < r * 0.76) & (np.mod(np.floor(a / (np.pi / 7)), 2) == 0), P)
    m.fill((m.X > x1 - 3.4) & (m.X < x1 - 0.8) & (q < r * 0.22), LT)
    m.bell(x0 - bell + 1, y, z, r * 0.84, bell, band=band, key=key)


def missile(m, x0, x1, y, z, r=0.9, mat=LT, tip=R, fins=True):
    m.tube((x0, y, z), (x1, y, z), r, mat)
    m.tube((x1, y, z), (x1 + r * 2.6, y, z), r, tip, r2=0.2)
    m.tube((x0, y, z), (x0 + 0.8, y, z), r, "dark")
    if fins:
        f = (m.X > x0) & (m.X < x0 + r * 3)
        m.fill(f & (np.abs(m.AY - y) < r * 2.3) & (np.abs(m.Z - z) < 0.4), G)
        m.fill(f & (np.abs(m.AY - y) < 0.4) & (np.abs(m.Z - z) < r * 2.3), G)


def number(m, rows, x, y, px=0.6):
    m.decal(rows, x, y, "stencil", px=px)


SEVEN = ["#####", "....#", "...#.", "..#..", "..#..", "..#.."]
TWO = ["####.", "....#", "..##.", ".#...", "#....", "#####"]
NINE = [".###.", "#...#", ".####", "....#", "...#.", ".##.."]


def tusker():
    """All gun: a blunt armoured tub built round one huge rotary cannon,
    with straight wings and both engines carried high out of harm's way."""
    m = Hull(90, 76, 28, 0.48)
    # straight wings with drooped tips
    wing = [(8, 4), (5, 33), (2, 36.4), (-5, 36.4), (-8, 33), (-10, 4)]
    m.prism(wing, 4.4, 7.4, G2, bevel=1.0, under=1.0)
    for a, b in ((8, 19.4), (20.6, 32)):
        m.prism([(5.0, a), (4.0, b), (-2.4, b), (-2.4, a)], 5, 8.4, G1, bevel=0.8, trim=G, tw=0.7)
        m.cut(m.rect(-9.6, -3.2, a, b), 1, G2)
        m.sheet(m.rect(-9, -3.6, a + 0.5, b - 0.5), G, 1)
    d = m.dist(wing)
    m.ink((d > 0) & (d < 1.2) & (m.x2 > 3) & (m.a2 > 8), R)
    m.prism([(3, 34.4), (2, 36.8), (-7, 36.8), (-9, 34.4)], 3, 9.6, P, bevel=0.8, trim=R, tw=0.7)
    # wheel fairings and stores under the wing
    m.loft([(-14, 1.0, 4, 5, 6), (-8, 2.6, 2, 5, 8.6), (6, 2.8, 1.6, 5, 8.8), (12, 1.6, 3, 5, 7)], G, yc=13.4, top=2.4, bot=2.4)
    m.rack("vx_wk_tusker_msl", [(2.2 - (y - 18) * 0.2, y, 3.2) for y in (28.6, 23.6, 18.6)],
           lambda p: missile(m, p[0] - 7.2, p[0] + 7.2, p[1], p[2], 1.05), drive="missile", under=True)
    # the tub
    m.loft([(-40, 2.0, 6, 8.4, 10.6), (-30, 4.2, 4.4, 8, 12.6), (-12, 6.2, 2.4, 7.4, 14), (8, 7.0, 1.4, 7, 14), (22, 6.4, 1.2, 7, 12.6),
            (31, 4.8, 1.8, 6.4, 10.4), (36, 3.4, 2.6, 6, 8.8)], G2, top=2.5, bot=2.6)
    # bolted bathtub round the pilot
    m.sheet(m.dist([(30, 3.4), (26, 5.4), (8, 6.8), (6, 6.8), (6, 4.4), (26, 3.2)]), P, 1, trim=G, tw=0.6)
    for x in (9, 13, 17, 21):
        m.ink((np.abs(m.x2 - x) < 0.35) & (np.abs(m.a2 - 5.4) < 0.35), "dark")
    m.sheet(m.dist([(35.6, 0), (35, 2.2), (30, 4.0), (28.6, 0)]), R, 1, trim=R2, tw=0.6)
    # rotary cannon: seven barrels in a collar
    m.tube((30, 0, 4.6), (37.6, 0, 4.6), 3.4, G, yside=False)
    m.tube((36.6, 0, 4.6), (38, 0, 4.6), 3.6, R, yside=False)

    def barrels():
        for k in range(6):
            a = k * np.pi / 3
            y, z = 2.2 * np.cos(a), 4.6 + 2.2 * np.sin(a)
            m.tube((36, y, z), (44.6, y, z), 0.8, LT if k % 3 == 0 else P, yside=False)
            m.tube((44, y, z), (44.8, y, z), 0.5, "lamp_red_dim", yside=False)
        m.tube((36, 0, 4.6), (43, 0, 4.6), 1.2, "gunmetal2", yside=False)
        for x in (39.4, 42.4):
            m.tube((x, 0, 4.6), (x + 0.8, 0, 4.6), 2.4, G, yside=False)
    m.part("vx_wk_tusker_gun", (40.4, 0, 4.6), barrels, move="spin", axis="x", drive="fire", rate=34.0)
    m.anchor("muzzle", 44, 0)
    m.canopy([(8, 2.8, 11, 13, 15.6), (14, 4.2, 10, 12.4, 18.6), (21, 4.0, 9, 11.4, 17.2), (27, 2.6, 8, 10, 12.4), (30, 0.8, 7, 9, 9.8)], P, bows=(13.6, 22), rim=0.8)
    m.anchor("seat", 17, 0)
    # spine and engine shoulders
    m.prism([(6, 0), (5, 3), (-10, 5), (-30, 4.4), (-36, 2), (-36, 0)], 10, 15.4, G, bevel=1.2, trim=P, tw=0.8)
    m.prism([(-12, 3), (-13, 9), (-27, 9), (-29, 3)], 12, 16.6, G2, bevel=1.0)
    nacelle(m, -30, -9, 9.6, 17.4, 6.0, mat=G1)
    q = np.hypot(m.AY - 9.6, m.Z - 17.4) < 6.4
    for x in (-13.5, -25.5):
        m.paint(q & (np.abs(m.X - x) < 0.8), P, only=(G1,))
    m.sheet(m.rect(-23.5, -16, 7.6, 11.6), "orange", 1)
    m.vent(-6, 4, 0, 1.8, slat=P, step=0.96)
    # tailplane with two square fins
    m.prism([(-33, 0), (-34, 19.6), (-42, 19.6), (-42, 0)], 7.0, 9.6, G, bevel=0.8, trim=P, tw=0.8)
    m.fin([(-31, 6), (-36, 20.6), (-43, 20.6), (-43.6, 6)], 18.8, 0, 1.6, G1, trim=G, tw=0.6, tip=R, tiph=3.4)
    number(m, SEVEN, 0.6, 26.2)
    m.anchor("door", 2, -7.5)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(-1.5, 36.0, -39)
    cargo(m, [(-6, 14), (-6, 24), (-22, 4)])
    return m


def stiletto():
    """A manned missile: one needle, one engine, and wings so short and sharp
    they are only there to turn it."""
    m = Hull(100, 46, 28, 0.46)
    # stub blades
    wing = [(-4, 5), (-12, 19.6), (-19, 19.6), (-20, 5)]
    m.prism(wing, 5.6, 7.6, P, bevel=0.6, under=0.6, trim=R, tw=1.0)
    m.ink((np.abs(m.x2 + 15.6) < 0.35) & (m.dist(wing) > 1), "dark")
    # wingtip tanks with little fins
    m.loft([(-30, 0.8, 5.6, 6.6, 7.6), (-24, 1.9, 4.6, 6.6, 8.6), (-8, 2.1, 4.4, 6.6, 8.8), (0, 1.3, 5.2, 6.6, 8), (4, 0.4, 6, 6.6, 7.2)], G1, yc=20.4, top=2, bot=2)
    m.paint((m.AY > 17) & (m.X > -3), R, only=(G1,))
    m.paint((m.AY > 18) & (np.abs(m.X + 13) < 0.8), LT, only=(G1,))
    m.fill((m.X > -30) & (m.X < -25) & (np.abs(m.Z - 6.6) < 0.5) & (np.abs(m.AY - 20.4) < 2.4), G)
    # needle
    m.loft([(-42, 5.2, 2.4, 8, 13.6), (-28, 6.0, 1.6, 7.8, 14), (-6, 5.4, 1.6, 7.6, 13.4), (10, 4.6, 2.2, 7.4, 12.6), (24, 3.4, 3.4, 7, 10.6),
            (36, 2.0, 4.8, 7, 9), (45, 0.7, 6.2, 7, 7.8), (49, 0.35, 6.6, 7, 7.5)], G1, top=2.1, bot=2.1)
    m.paint((m.X > 30) & (m.X < 40), "dark", only=(G1,))
    m.paint((m.X > 40), R, only=(G1,))
    m.paint((np.abs(m.X - 27.6) < 0.8), R, only=(G1,))
    m.paint((m.Z < 5.2) & (m.X < 28), G2, only=(G1,))
    # cheek intakes with shock cones
    m.loft([(-26, 1.6, 4, 7.4, 10.6), (-12, 3.2, 3.2, 7.4, 11.4), (3, 3.4, 3.2, 7.4, 11.4)], G, yc=5.6, top=2.6, bot=2.6)
    q = np.hypot((m.AY - 6) / 0.86, m.Z - 7.4)
    m.fill((m.X > 1.6) & (m.X < 4) & (q < 4.4) & (m.AY > 4.6), P, only_solid=True)
    m.fill((m.X > 0.4) & (m.X < 4) & (q < 3.2) & (m.AY > 4.6), "dark", only_solid=True)
    m.tube((-1, 6.4, 7.4), (7.4, 6.2, 7.4), 2.0, LT, r2=0.3)
    # razor spine
    m.prism([(4, 0), (3, 1.8), (-14, 2.8), (-36, 3.2), (-41, 2), (-41, 0)], 11, 16.2, G, bevel=1.0, trim=P, tw=0.7)
    m.sheet(m.rect(-26, 2, -1, 0.9), R, 1)
    m.sheet(m.rect(-34, -27.5, -1, 2.0), "orange", 1)
    m.canopy([(3, 2.2, 10, 12.4, 15), (9, 3.2, 9, 12, 17), (16, 3.0, 8, 11, 15.6), (23, 1.9, 7, 9.6, 11.8), (27, 0.7, 6, 8.6, 9.4)], P, bows=(8.4, 17), rim=0.7)
    m.anchor("seat", 13, 0)
    # tee tail, high and razor thin
    m.fin([(-27, 12), (-38, 24.6), (-45.6, 24.6), (-43, 12)], 0, 0, 1.8, G1, trim=G, tw=0.7)
    m.prism([(-35.6, 0), (-41, 11.6), (-45.6, 11.6), (-46, 0)], 24.2, 26.0, P, trim=R, tw=0.9)
    # vulcan slot and one long missile a side on the belly shoulders
    m.barrel(16, 29, 3.6, 4.4, 0.95, hot="lamp_red_dim")
    m.rack("vx_wk_stiletto_msl", [(-6, 12.4, 4.0)], lambda p: missile(m, p[0] - 11, p[0] + 11, p[1], p[2], 1.1), drive="missile", under=True)
    # the engine is half the ship
    m.vent(-38, -30, 3.8, 5.6, slat=P, step=0.92)
    m.tube((-43.6, 0, 8), (-39, 0, 8), 6.2, G, yside=False)
    m.bell(-49, 0, 8, 6.0, 7.0, band=R2)
    m.decal(TWO, -6, 0, "stencil", px=0.0 + 0.5, only=(G,))
    m.anchor("door", 4, -6)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(-9, 21.4, -44.4)
    cargo(m, [(-24, 6), (-12, 10), (0, 6)])
    return m


def broadsword():
    """Fleet interceptor: two engines set wide apart with a flat back between
    them, long wings on great pivots and a pair of upright fins."""
    m = Hull(144, 106, 32, 0.57)
    # swung wings
    wing = [(9, 17), (-9, 50.4), (-15.4, 51.4), (-19, 49.6), (-15, 17)]

    def swung():
        m.prism(wing, 7.4, 10.4, G1, bevel=1.0, under=1.0)
        d = m.dist(wing)
        m.ink((d > 0) & (d < 1.3) & (m.x2 + m.a2 * 0.54 > 14), R)
        m.cut((np.abs(m.x2 + m.a2 * 0.32 - 1.2) < 0.4) & (d > 1), 1, "dark")
        m.ink((np.abs(m.x2 + m.a2 * 0.12 + 9.4) < 0.4) & (d > 0.4), "dark")
        for q in (0, 3.6):
            m.ink((np.abs(m.a2 - 42 - q) < 1.0) & (d > 1.4), LT if q else R)
    m.pair("vx_wk_broadsword_wing", (-3, 18.4, 8.9), swung, flip=("sweep",), move="turn", axis="z", drive="thrust", sweep=-0.5, under=True)
    # gloves the wings slide into
    gl = [(36, 5), (22, 12), (8, 20), (2, 22.6), (-26, 22.6), (-36, 17), (-36, 0), (36, 0)]
    m.prism(gl, 5, 13, G2, bevel=2.2, under=1.6)
    m.prism([(20, 14.6), (7, 22), (2, 24), (4, 19)], 7, 11.4, P, bevel=0.8, trim=R, tw=0.8)
    piv = np.hypot(m.x2 + 3, m.a2 - 18.4)
    m.sheet(piv < 4.4, G, 1)
    m.ink((piv < 4.4) & (piv > 3.5), P)
    m.ink(piv < 1.2, "dark")
    # two square-shouldered engine trunks
    m.prism([(20, 7.4), (17.4, 15.6), (-20, 16.6), (-52, 15.4), (-56, 14), (-56, 5.6), (-10, 5.6)], 2, 15.4, G1, bevel=2.0, under=2.0, trim=G, tw=0.9)
    m.fill((m.X > 14.4) & (m.X < 21) & (m.AY > 8.4) & (m.AY < 14.6) & (m.Z > 4) & (m.Z < 13.4), "empty")
    m.fill((m.X > 13.4) & (m.X < 14.6) & (m.AY > 8.2) & (m.AY < 14.8) & (m.Z > 3.8) & (m.Z < 13.6), "dark")
    for x in (-6, -30):
        m.cut((np.abs(m.x2 - x) < 0.5) & (m.a2 > 6) & (m.a2 < 16), 1, G2)
    m.vent(-26, -12, 8.4, 13, slat=G, step=1.14)
    m.vent(-48, -36, 8.4, 13, slat=G, step=1.14)
    # flat pancake back with an airbrake
    m.prism([(-6, 0), (-6, 6), (-58, 6), (-62, 4), (-62, 0)], 7, 13.4, G2, bevel=0.8)
    m.sheet(m.dist([(-34, 0), (-34, 4.4), (-50, 4.4), (-52, 0)]), "orange", 1, trim="orange2", tw=0.8)
    # long nose
    m.loft([(-20, 4.4, 7, 11, 15.4), (0, 6.4, 3, 9, 17), (22, 6.4, 2.4, 8.4, 16.4), (42, 5.2, 3, 8, 13.8), (56, 3.4, 4.6, 7.8, 11), (66, 1.4, 6.4, 7.8, 9.2), (70.6, 0.5, 7.2, 7.8, 8.4)],
           G1, top=2.2, bot=2.2)
    m.paint((m.X > 57.4) & (m.AY < 6), "dark", only=(G1,))
    m.paint((np.abs(m.X - 56.4) < 1.0) & (m.AY < 6), R, only=(G1,))
    m.paint((np.abs(m.Z - 7.8) < 0.5) & (m.X > 18) & (m.X < 56) & (m.AY < 8), R, only=(G1,))
    m.canopy([(12, 3.2, 13, 15.4, 18), (19, 4.8, 12, 14.8, 21.4), (30, 4.8, 11, 13.6, 21), (40, 3.8, 9, 12, 16.6), (47, 1.8, 8, 10.4, 12.4), (50, 0.7, 8, 10, 10.8)],
             P, bows=(19.4, 28.6, 39), rim=0.8)
    m.anchor("seat", 34, 0)
    m.sheet(m.rect(-14, 11, -1, 1.5), R, 1)
    # upright fins and tailerons
    m.fin([(-34, 13), (-47, 29.6), (-56, 29.6), (-59, 13)], 11.6, 0.1, 1.9, G1, trim=G, tw=0.8, tip=R, tiph=4.6)
    m.prism([(-40, 16), (-55, 32), (-62, 32.6), (-62, 16)], 6, 8.6, P, bevel=0.8, trim=G, tw=0.9)
    m.ink((np.abs(m.x2 + m.a2 * 0.9 + 28.6) < 1.0) & (m.a2 > 18) & (m.a2 < 30), R)
    # long missiles tucked under the gloves, noses showing
    m.rack("vx_wk_broadsword_msl", [(18, 18.6, 4.4), (17, 24.2, 4.4)], lambda p: missile(m, p[0] - 10.5, p[0] + 10.5, p[1], p[2], 1.4), drive="missile", under=True)
    m.barrel(36, 52, 6.2, 5.0, 1.2, hot="lamp_red_dim")
    for s in (1, -1):
        m.anchor("muzzle", 30, 18.6 * s)
    m.bell(-65, 10.6, 8.6, 6.0, 9.0, band=R2)
    number(m, NINE, -12, 32, 0.75)
    m.anchor("door", 14, -7)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -4, 0)
    m.nav(-12.6, 50.2, -60)
    cargo(m, [(-30, 10), (-10, 11), (6, 12)])
    return m


def cataphract():
    """Assault gunship: gunner below, pilot above, eight troopers behind, and
    two great lift fans so it can stop dead over a landing pad."""
    m = Hull(118, 92, 36, 0.52)
    # drooping stub wings that carry fans and rockets
    m.prism([(10, 8), (6, 26), (-14, 26), (-20, 8)], 8.4, 13, G2, bevel=1.4, under=1.2, trim=G, tw=1.0)
    # lift fans
    rr = np.hypot(m.X + 5, m.AY - 30)
    an = np.arctan2(m.AY - 30, m.X + 5)
    m.fill((rr < 14.6) & (np.abs(m.Z - 11) < 3.6 - np.maximum(rr - 13, 0)), G1)
    m.fill((rr < 14.4) & (rr > 12.8) & (m.Z > 13.4) & (m.Z < 15), P)
    m.fill((rr < 11.4) & (m.Z > 0), "empty")
    m.fill((rr < 11.6) & (np.abs(m.Z - 8.4) < 0.5), "dark")

    def fan():
        w = np.mod(an + rr * 0.035, 2 * np.pi / 5)
        m.fill((rr < 11.2) & (rr > 2) & (w < 0.62) & (np.abs(m.Z - 12.4 - (w - 0.31) * 2.4) < 0.7), P)
        m.fill((rr < 11.2) & (rr > 9.6) & (w < 0.62) & (np.abs(m.Z - 12.4 - (w - 0.31) * 2.4) < 0.7), R)
        m.fill((rr < 3.4) & (np.abs(m.Z - 12.6) < 2.6 - rr * 0.3), G)
        m.fill((rr < 1.6) & (np.abs(m.Z - 14.4) < 1.0), R)
    m.pair("vx_wk_cataphract_fan", (-5, 30, 12.6), fan, flip=("rate",), move="spin", axis="z", drive="thrust", rate=26.0, base=0.3)
    m.ink((np.hypot(m.x2 + 5, m.a2 - 30) > 12.8) & (np.hypot(m.x2 + 5, m.a2 - 30) < 14) & (m.x2 > 5) & (m.a2 > 8), R)
    # rocket pods and long missiles outboard
    for y, x1 in ((17.6, 20), (42.4, 11)):
        m.tube((x1 - 17, y, 6.4), (x1, y, 6.4), 3.0, G)
        m.tube((x1 - 0.8, y, 6.4), (x1 + 0.2, y, 6.4), 3.1, P)
        for a in range(6):
            m.fill((m.X > x1 - 1.4) & (np.hypot(m.AY - y - 1.8 * np.cos(a * 1.047), m.Z - 6.4 - 1.8 * np.sin(a * 1.047)) < 0.66) & (m.X < x1 + 1), "lamp_red_dim" if a % 2 else "dark")
        m.tube((x1 - 14, y, 6.4), (x1 - 12.6, y, 6.4), 3.2, R)
        for s in (1, -1):
            m.anchor("muzzle", x1, y * s)
    m.prism([(-3, 40), (-3, 44.4), (-10, 44.4), (-10, 40)], 7, 12, G2, bevel=0.6)
    # troop cabin
    m.loft([(-34, 5.6, 7, 11, 18), (-22, 9.4, 3, 10, 22), (-4, 11, 1.4, 10, 23), (14, 10.4, 1.4, 9.6, 21.4), (26, 7.6, 2.4, 9, 17), (36, 5.0, 3.6, 8.6, 13), (43, 2.6, 5, 8.4, 10.8)],
           G1, top=2.7, bot=2.6)
    m.paint((m.Z < 6) & (m.AY < 13), G2, only=(G1,))
    m.paint((np.abs(m.X + 3) < 5.4) & (m.Z > 5) & (m.Z < 16.6) & (m.AY > 8) & (m.AY < 11.6), G, only=(G1, G2))
    m.paint((np.abs(np.abs(m.X + 3) - 5.4) < 0.5) & (m.Z > 5) & (m.Z < 17) & (m.AY > 8) & (m.AY < 11.6), R, only=(G1, G, G2))
    m.paint((np.abs(m.Z - 13.4) < 1.0) & (np.abs(np.mod(m.X, 3.6) - 1.8) < 1.1) & (m.X > -8) & (m.X < 2) & (m.AY > 8) & (m.AY < 11.6), "window", only=(G,))
    # stepped bubbles
    m.canopy([(23, 3.4, 10, 13, 16), (28, 4.6, 8, 11.6, 17.4), (34, 4.4, 7, 10, 15.8), (40, 2.6, 6, 9, 12), (44, 0.8, 6, 8.4, 9.6)], P, bows=(28.6, 36), rim=0.8, top=2.0)
    m.canopy([(10, 3.6, 17, 20, 23), (15, 5.0, 15, 18.6, 25.4), (21, 4.8, 14, 17.4, 24.4), (27, 2.8, 12, 15.6, 19.4), (30, 1.0, 11, 14.6, 16)], P, bows=(15.4, 22), rim=0.8, top=2.0)
    m.anchor("seat", 20, 0)
    # chin turret

    def chin():
        m.loft([(33, 2.6, 0.4, 3, 5.4), (38, 3.6, 0, 3, 6), (43, 2.4, 0.8, 3, 5)], G, top=2, bot=2)
        m.barrel(41, 54, 1.5, 3.2, 1.0, hot="lamp_red_dim")
    m.part("vx_wk_cataphract_chin", (38, 0, 3), chin, move="aim", axis="z", drive="fire", arc=0.7, under=True)
    # armoured engine deck
    m.prism([(9, 0), (8, 5), (4, 8.4), (-22, 8.4), (-29, 5), (-29, 0)], 19, 26.6, G, bevel=1.8, trim=P, tw=0.9)
    m.vent(-19, -8, 2.6, 6.8, slat=P, step=1.04)
    m.fill((m.X > 5.4) & (m.X < 10) & (m.AY > 1.4) & (m.AY < 5.4) & (m.Z > 20.6) & (m.Z < 25), "dark", only_solid=True)
    m.sheet(m.rect(-5, 3.4, -1, 5.4), "orange", 1)
    m.sheet(m.rect(-19, -7, -1, 1.3), R, 1)
    # tail boom, fin and shoulder thrusters
    m.loft([(-55, 1.8, 11, 13.4, 16), (-46, 3.0, 9.4, 13, 16.6), (-28, 5.4, 7, 12, 18.6)], G1, top=2.4, bot=2.4)
    for x in (-36, -46):
        m.paint((np.abs(m.X - x) < 0.9) & (m.AY < 6), R if x == -46 else P, only=(G1,))
    m.fin([(-42, 14), (-52, 32), (-57.6, 32), (-57, 13)], 0, 0, 2.2, G1, trim=G, tw=0.9, tip=R, tiph=4.4)
    m.prism([(-45, 1), (-50, 15.4), (-56, 15.4), (-56, 1)], 12.6, 14.8, P, bevel=0.6, trim=R, tw=0.9)
    m.loft([(-38, 3.6, 10, 14.4, 18.6), (-24, 4.6, 9.4, 14.4, 19.4), (-10, 3.0, 11, 14.6, 18.4)], G, yc=10.6, top=2.2, bot=2.2)
    m.bell(-43, 10.6, 14.4, 4.2, 6.0, band=R2)
    number(m, SEVEN, -13, 11.6, 0.6)
    m.anchor("door", -3, -11.5)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -3, 0)
    m.nav(-5, 44.2, -56)
    cargo(m, [(-20, 5), (-10, 6), (4, 6)])
    return m


def warhammer():
    """Heavy bomber: a plain grey spar of a hull between enormous swept wings,
    with eight engines slung ahead of them in pairs."""
    m = Hull(152, 100, 34, 0.62)
    wing = [(30, 5), (24, 9), (-27, 46.4), (-33, 48), (-38, 46.6), (-19, 14), (-20, 5)]
    d = m.dist(wing)
    hz = 12.6 + np.clip(d * 0.42, 0, 3.4)
    m.prism(wing, 9.4, hz, G1, under=1.2)
    m.ink((d > 0) & (d < 1.5) & (m.x2 + m.a2 * 0.98 > 10), P)
    m.cut((np.abs(m.x2 + m.a2 * 0.86 - 13) < 0.5) & (d > 1.6), 1, "dark")
    for a, b in ((11, 21.6), (23.4, 34)):
        f = (m.a2 > a) & (m.a2 < b) & (d > 0.6) & (m.x2 + m.a2 * 0.8 < 0)
        m.cut(f & ((np.abs(m.a2 - a) < 0.6) | (np.abs(m.a2 - b) < 0.6)), 1, "dark")
        m.ink(f & (np.abs(m.x2 + m.a2 * 0.8 + 1.6) < 0.5), "dark")
    for q in (0, 5):
        m.ink((np.abs(m.a2 - 37 - q) < 1.5) & (d > 1.8), R)
    # engine pairs on pylons
    for y, x1 in ((17.4, 28), (32.6, 13)):
        m.prism([(x1 - 4, y - 1), (x1 - 4, y + 1), (x1 - 22, y + 1), (x1 - 22, y - 1)], 6, 13, G, bevel=0.6)
        for o in (-3.5, 3.5):
            nacelle(m, x1 - 15, x1, y + o, 6.2, 3.5, mat=G, lip=R, bell=4.4)
    # spar: long, slab sided, blunt nosed
    m.loft([(-68, 1.8, 9.4, 12.4, 15.6), (-54, 4.6, 6.4, 11.4, 17.4), (-28, 7.0, 3.4, 10.8, 19), (16, 7.4, 2.8, 10.6, 19.4), (46, 7.2, 2.8, 10.4, 19.2), (60, 6.0, 3.6, 10, 16.8), (69, 3.6, 5.4, 9.8, 13.4), (73.4, 1.2, 7.6, 9.8, 11.2)],
           G2, top=3.0, bot=3.0)
    m.paint((m.Z < 8) & (m.AY < 9), G, only=(G2,))
    m.paint((np.abs(m.Z - 8.2) < 0.6) & (m.AY < 9) & (m.X < 60), R, only=(G2, G))
    m.paint((m.X > 65) & (m.AY < 7), "dark", only=(G2, G))
    m.paint((np.abs(m.X - 64) < 1.0) & (m.AY < 7), R, only=(G2, G))
    # flight deck: a stepped row of panes, not a bubble
    m.loft([(40, 4.6, 15, 18, 20.4), (48, 5.8, 13, 17, 23.4), (55, 5.6, 11, 15.6, 22.2), (62, 4, 9, 13, 16)], G2, top=2.6, bot=3)
    b = (m.X > 46) & (m.X < 62) & (m.Z > 17.4) & (m.Z < 21.4) & (m.AY < 7)
    m.paint(b, "glass", only=(G2,))
    m.paint(b & (np.mod(np.arctan2(m.Y, m.X - 44) + 0.08, 0.42) < 0.09), P, only=("glass",))
    m.paint(b & (m.Z > 19.6) & (m.Y > -1) & (m.Y < 3), "engine_dim", only=("glass",))
    m.anchor("seat", 53, 0)
    # bay doors, dorsal walkway and gun mounts
    for i, (x0, x1) in enumerate(((-20, 2), (5, 27))):
        r = m.rect(x0, x1, -1, 4.8)
        roof = float(m.top()[r].max())

        def doors():
            m.sheet(r, G1, 1)
            m.ink(r & ((m.x2 < x0 + 1) | (m.x2 > x1 - 1) | (m.a2 > 4.0)), R)
            m.ink(r & (m.a2 < 0.5), "dark")
            for q in (0.25, 0.5, 0.75):
                m.ink(r & (np.abs(m.x2 - x0 - (x1 - x0) * q) < 0.4), "dark")
        m.pair("vx_wk_warhammer_door%d" % i, ((x0 + x1) / 2, 2.4, roof), doors, flip=("out",), move="slide", drive="missile", out=[0, -6.6, -1.2])
        # the bay under them: two rows of bombs, noses forward
        inside = (m.X > x0 + 1) & (m.X < x1 - 1) & (m.AY < 4.2)
        m.fill(inside & (m.Z > roof - 5.4) & (m.Z < roof + (1 if m.bare else -0.8)), "empty")
        m.fill(inside & (np.abs(m.Z - roof + 5.6) < 0.5), "dark")
        for x in (x0 + 2, x0 + 12):
            missile(m, x, x + 5.6, 2.1, roof - 3.0, 1.5)
        m.anchor("muzzle", (x0 + x1) / 2, 0)
    m.pad(35, 0, 4.4, 20.6)
    m.sheet(m.rect(-36, -26, -1, 4), "orange", 1)
    m.ink(m.rect(-31.6, -30.4, -1, 4), "orange2")
    # tail
    m.fin([(-44, 15), (-59, 32.6), (-68, 32.6), (-68, 14)], 0, 0, 2.4, G1, trim=P, tw=1.0, tip=R, tiph=5)
    m.prism([(-50, 0), (-65, 23), (-71, 23.6), (-70, 0)], 12, 15, G1, bevel=0.8, trim=P, tw=1.0)
    m.tube((-73.6, 1.2, 11.4), (-67, 1.2, 11.4), 0.7, "gunmetal")
    m.barrel(58, 71, 6.4, 6.4, 1.2, hot="lamp_red_dim")
    m.paint((np.abs(m.Z - 13.6) < 0.6) & (m.AY > 5) & (m.X > -24) & (m.X < 40) & (np.mod(np.floor(m.X / 1.24), 4) < 2), "window", only=(G2,))
    number(m, TWO, -8, 24, 0.9)
    m.anchor("door", 38, -7.5)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-31.6, 46.6, -69)
    cargo(m, [(-24, 5), (-8, 14), (10, 10)])
    return m


def bombard():
    """Missile ship: a deep flying-boat hull that crouches on square wings,
    a rack of engines behind the bridge and six huge tubes on its back."""
    m = Hull(158, 86, 46, 0.7)
    # square wings with end plates
    wing = [(16, 6), (12, 37), (-24, 37), (-34, 6)]
    m.prism(wing, 7, 12.6, G1, bevel=1.8, under=1.6, trim=G, tw=1.4)
    m.ink((np.abs(m.a2 - 29.4) < 1.4) & (m.dist(wing) > 2.4), R)
    for x in (-3, -15):
        m.cut((np.abs(m.x2 - x) < 0.5) & (m.dist(wing) > 2) & (m.a2 > 9), 1, "dark")
    m.vent(-14, -4, 13, 25, slat=G, step=1.4)
    m.prism([(20, 36), (14, 41), (-28, 41), (-38, 36)], 2, 15.6, G2, bevel=2.0, under=2.0, trim=R, tw=1.1)
    # boat hull: knuckled, deep keel, high bow
    m.loft([(-72, 2.6, 9, 14, 18), (-52, 6.4, 5, 12, 20), (-22, 9.6, 1.8, 11, 21), (16, 10.6, 0.6, 10.6, 21.6), (46, 9.0, 1, 10.6, 21), (62, 5.6, 4, 12, 18.4), (73, 1.8, 8, 13, 15.6), (77, 0.5, 11, 13, 14)],
           G2, top=3.0, bot=1.6)
    m.paint((m.Z < 6.4) & (m.AY < 12), R2, only=(G2,))
    m.paint((np.abs(m.Z - 7) < 0.7) & (m.AY < 12), LT, only=(G2, R2))
    m.paint((np.abs(m.Z - 13) < 0.7) & (np.mod(np.floor(m.X / 1.4), 4) < 2) & (m.AY > 5) & (m.X > -44) & (m.X < 58), "window", only=(G2,))
    # bridge: raked wheelhouse
    m.prism([(62, 0), (60, 3.4), (54, 6.6), (38, 7.4), (35, 5), (35, 0)], 18, 26.4 - np.maximum(m.x2 - 54, 0) * 0.7, G1, bevel=1.4, trim=G, tw=0.9)
    b = (m.Z > 19.6) & (m.Z < 24.8) & (m.X > 44) & (m.AY < 8)
    m.paint(b, "glass", only=(G1, G, G2))
    m.paint(b & (np.mod(np.arctan2(m.Y, m.X - 42) + 0.12, 0.4) < 0.1), P, only=("glass",))
    m.paint(b & (m.Y > 0.4) & (m.Y < 2.6), "engine_dim", only=("glass",))
    m.anchor("seat", 54, 0)
    m.mast(38, 0.3, 7)
    # engine rack: four a side, fanned on a cross beam
    m.prism([(32, 0), (33, 26), (24, 27), (22, 0)], 19.6, 24.4, G, bevel=1.2, under=1.0, trim=P, tw=0.9)
    for k, y in enumerate((9.6, 16.4, 23.2, 30.0)):
        nacelle(m, 17 - k * 1.3, 37 - k * 1.6, y, 23.4 - k * 0.5, 3.7, mat=G1, lip=R, bell=4.6)
    # six launch tubes in three pairs, raised to fire over the bridge
    for x in (-40, -20, 0):
        m.prism([(x + 13, 0), (x + 11, 9.6), (x - 7, 9.6), (x - 9, 0)], 17, 23, G2, bevel=1.2, trim=G, tw=0.9)
        a, c = np.array([x - 8, 5.0, 23.0]), np.array([x + 13, 5.0, 32.0])
        m.tube(a, c, 4.5, P)
        for q in (0.05, 0.5, 0.93):
            p = a + (c - a) * q
            m.tube(p, p + (c - a) * 0.055, 4.9, R if q > 0.9 else G2)
        e = c + (c - a) * 0.01
        m.tube(c - (c - a) * 0.09, e, 3.6, "empty")
        for s in (1, -1):
            m.anchor("muzzle", x + 13, 5 * s)
    way = np.array([0.919, 0, 0.394])

    def nose(p):
        c = np.array(p)
        m.tube(c - way * 2.4, c, 3.0, LT)
        m.tube(c, c + way * 3.6, 3.0, R, r2=0.5)
    m.rack("vx_wk_bombard_nose", [(x + 14.4, 5.0, 32.7) for x in (0, -20, -40)], nose, drive="missile")
    # tail: one enormous fin carrying the tailplane
    m.fin([(-48, 18), (-62, 43), (-74, 43), (-74, 16)], 0, 0, 3.4, G1, trim=G, tw=1.4)
    m.paint((m.X < -50) & (m.AY < 2.4) & (m.Z > 32) & (m.Z < 36), R, only=(G1,))
    m.prism([(-58, 0), (-68, 27), (-76, 28), (-77, 0)], 41.6, 44.6, G1, bevel=0.9, trim=R, tw=1.3)
    m.sheet(m.dist([(-66, 9), (-69, 17), (-73.6, 17), (-73, 9)]), "orange", 1)
    m.barrel(56, 70, 7.4, 8.4, 1.6, hot="lamp_red_dim")
    m.pad(3, 24, 4.8, 13.6)
    # cruise thrusters either side of the sternpost
    m.loft([(-66, 4, 7, 12, 17), (-52, 5, 6, 12, 18), (-36, 3, 8, 12, 16)], G, yc=9.6, top=2.2, bot=2.2)
    m.bell(-72, 9.6, 12, 5.0, 8, band=R2)
    m.anchor("door", 30, -10)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-4, 40.2, -75.4)
    cargo(m, [(-26, 14), (-12, 18), (8, 16)])
    return m


def partisan():
    """A blade gripped by its engines: a thin needle cabin with two long
    forward tines, and four burners on crossed struts behind it."""
    m = Hull(100, 66, 28, 0.46)
    # tines: long curved blades standing clear of the hull, charged between
    tine = [(48, 9.4), (30, 14.6), (6, 17.4), (-14, 15), (-22, 9), (-14, 8.4), (-4, 12.4), (8, 13.4), (28, 11.4)]

    def tines():
        m.prism(tine, 7.4, 12.6, G1, bevel=1.4, under=1.4)
        d = m.dist(tine)
        m.ink((d > 0) & (d < 1.0) & (m.a2 > 13 - np.maximum(m.x2 - 14, 0) * 0.16), R)
        m.prism([(20, 13.4), (4, 16), (-10, 14.4), (-4, 13.6), (6, 14.4)], 10, 14.2, P, bevel=0.8, trim=G, tw=0.6)
        for x in (4, 12, 20):
            m.tube((x, 11.8, 10), (x + 1.4, 11.8, 10), 1.6, P)
            m.fill((np.abs(m.X - x - 0.7) < 0.6) & (m.AY > 9.8) & (m.AY < 12.2) & (np.abs(m.Z - 10) < 1.0), "lamp_red")
    m.pair("vx_wk_partisan_tine", (13, 13, 10), tines, move="slide", drive="charge", out=[9.0, 0, 0], under=True)
    for s in (1, -1):
        m.anchor("muzzle", 47, 9.4 * s)
    # needle
    m.loft([(-30, 3.6, 5, 10, 15), (-16, 5.2, 3.4, 9.6, 16), (0, 4.8, 3.8, 9.4, 15.4), (16, 3.6, 5, 9.2, 13.4), (30, 2.0, 6.6, 9, 11.2), (41, 0.5, 8.2, 8.9, 9.6)], G2, top=1.8, bot=1.8)
    m.paint((m.X > 31) & (m.AY < 4), R, only=(G2,))
    m.paint((np.abs(m.Z - 9.4) < 0.45) & (m.AY < 7) & (m.X > -26) & (m.X < 30), R, only=(G2,))
    m.canopy([(-2, 2.6, 11, 13.4, 16.4), (5, 3.6, 10, 13, 18), (13, 3.2, 9, 12, 16), (21, 1.9, 8, 10.6, 12.6), (25, 0.7, 8, 10, 10.6)], P, bows=(5, 14), rim=0.7)
    m.anchor("seat", 9, 0)
    # open reactor between needle and burners: red core in a cage
    m.tube((-34, 0, 11), (-24, 0, 11), 3.4, "lamp_red", yside=False)
    m.tube((-34, 0, 11), (-24, 0, 11), 2.4, "ember", yside=False)
    for x in (-34, -30.4, -26.8):
        m.tube((x, 0, 11), (x + 1.2, 0, 11), 5.2, G, yside=False)
    m.prism([(-6, 0), (-7, 2.4), (-22, 3.6), (-25, 3), (-25, 0)], 13, 18.4, G, bevel=1.2, trim=P, tw=0.7)
    m.sheet(m.rect(-21.5, -14, -1, 2.0), "orange", 1)
    m.sheet(m.rect(-13, -7, -1, 0.8), R, 1)
    # crossed struts and four burners: upper pair out wide, lower pair tucked in
    for y, z in ((19, 21), (12.6, 4.6)):
        m.tube((-28, 3, 11), (-36, y, z), 1.8, G)
        m.tube((-34, 3, 11), (-41, y, z), 1.2, P)
    for y, z, r in ((19, 21, 4.4), (12.6, 4.6, 3.6)):
        m.loft([(-44, r * 0.95, z - r, z, z + r), (-36, r, z - r, z, z + r), (-28, r * 0.7, z - r * 0.7, z, z + r * 0.7), (-20, 0.4, z - 0.4, z, z + 0.4)], G1, yc=y, top=2, bot=2)
        m.paint((np.hypot(m.AY - y, m.Z - z) < r + 1) & (m.X > -26), R, only=(G1,))
        m.paint((np.hypot(m.AY - y, m.Z - z) < r + 1) & (np.abs(m.X + 36) < 0.8), P, only=(G1,))
        m.bell(-49, y, z, r * 0.95, 6, band=R2)
    # swept radiator vanes on the wide burners
    m.prism([(-30, 22), (-38, 31.4), (-46, 32.4), (-43, 22)], 20, 22, "radiator", trim=R, tw=0.8)
    m.ink((np.mod(np.floor((m.x2 + m.a2 * 0.6) / 1.4), 3) == 0) & (m.dist([(-30, 22), (-38, 31.4), (-46, 32.4), (-43, 22)]) > 1), "dark")
    m.anchor("door", -10, -6)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(-43.5, 31, -34)
    cargo(m, [(-18, 5), (-10, 5), (0, 5)])
    return m


def poleaxe():
    """Heavy bomber: a wide armoured hammerhead full of launch cells, driven
    by a naked reactor spine and four great engine blocks at the far end."""
    m = Hull(152, 100, 40, 0.68)
    # head: a broad slab, notched in the middle, cheeks swept forward
    head = [(52, 0), (52, 7), (62, 13), (70, 30), (72, 42), (64, 47.4), (46, 47.4), (34, 40), (28, 22), (22, 12), (22, 0)]
    m.prism(head, 4, 19, G2, bevel=3.4, under=3.4)
    for p in ([(58, 15), (64.6, 29), (52, 29), (42, 24), (38, 15)], [(65, 31), (67, 41), (62, 44.4), (48, 44.4), (40, 38.6), (38, 31)]):
        m.prism(p, 17, 21.8, G1, bevel=1.4, trim=G, tw=1.0)
    d = m.dist(head)
    m.ink((d > 0) & (d < 2.2) & (m.x2 > 53) & (m.a2 > 9), R)
    # launch cells: four square mouths a side in the hammer's face
    for y, x in ((17, 64.4), (24, 67.6), (31, 70.4), (38, 71.6)):
        r = (m.X > x - 6) & (np.abs(m.AY - y) < 2.7)
        m.fill(r & (np.abs(m.Z - 11.5) < 4.0), P, only_solid=True)
        m.fill(r & (np.abs(m.AY - y) < 2.0) & (np.abs(m.Z - 11.5) < 3.2), "empty")
        m.fill((np.abs(m.X - x + 5.4) < 0.8) & (np.abs(m.AY - y) < 2.0) & (np.abs(m.Z - 11.5) < 3.2), "lamp_red")
        for s in (1, -1):
            if y in (17, 31):
                m.anchor("muzzle", x, y * s)
    # cell hatches on top, two rows, one red
    for i, (x, y) in enumerate(((46, 19.5), (53, 22), (46, 35.5), (54, 35.5))):
        q = (np.abs(m.x2 - x) < 2.6) & (np.abs(m.a2 - y) < 3.0)
        m.sheet(q, R if i in (1, 2) else P, 1)
        m.ink(q & (np.abs(m.x2 - x) < 0.5), "dark")
    # hammer ends
    m.prism([(74, 45), (66, 49.4), (42, 49.4), (32, 44), (46, 44)], 2, 13, G, bevel=1.8, under=1.8, trim=R, tw=1.0)
    # bridge: an armoured wedge set back in the notch
    m.loft([(12, 6.6, 8, 14, 24), (26, 9.6, 5, 14, 28), (40, 9.4, 4, 13, 27), (51, 5.6, 5, 12, 20.6), (57, 2.0, 8, 12, 15)], G1, top=2.6, bot=2.4)
    b = (m.X > 34) & (m.X < 54) & (m.Z > 20.6) & (m.Z < 24.6) & (m.AY < 10)
    m.paint(b, "glass", only=(G1,))
    m.paint(b & (np.mod(np.arctan2(m.Y, m.X - 30) + 0.1, 0.36) < 0.09), P, only=("glass",))
    m.paint(b & (m.Y > 0.6) & (m.Y < 3.4), "engine_dim", only=("glass",))
    m.anchor("seat", 42, 0)
    m.sheet(m.rect(14, 24, -1, 4.4), "orange", 1)
    m.pad(6, 0, 4.6, 24.0)
    # spine: four longerons round glowing cells, ribbed like a ladder
    m.loft([(-46, 5, 6, 13, 20), (12, 5, 6, 13, 20)], "dark", top=2.2, bot=2.2)
    for i, x in enumerate((-34, -22, -10)):
        def cell():
            q, a = np.hypot(m.Y, m.Z - 13), np.arctan2(m.Z - 13, m.Y)
            on = np.abs(m.X - x) < 4.2
            m.fill(on & (q < 7.0), "lamp_red")
            m.fill(on & (q < 6.0), "ember")
            m.fill(on & (q < 8.6) & (np.mod(a + (m.X - x) * 0.06, np.pi / 3) < 0.42), G2)
            m.fill(on & (q > 7.6) & (q < 8.6) & (np.mod(a + (m.X - x) * 0.06, 2 * np.pi / 3) < 0.42), P)
        for q in (-6.0, 4.4):
            m.tube((x + q, 0, 13), (x + q + 1.6, 0, 13), 9.4, G, yside=False)
        m.part("vx_wk_poleaxe_cell%d" % i, (x, 0, 13), cell, move="spin", axis="x", drive="thrust", rate=-9.0 if i == 1 else 9.0, base=0.2)
    for z in (17.6, 8.4):
        m.tube((-48, 10, z), (16, 10, z), 1.6, P)
    # radiator wings off the spine, glowing at the root
    rad = [(6, 9), (-2, 30), (-30, 34), (-40, 9)]
    m.prism(rad, 12, 14.6, "radiator", trim=G, tw=1.6)
    dr = m.dist(rad)
    m.ink((dr > 1.6) & (np.mod(np.floor(m.a2 / 1.36), 3) == 0), "dark")
    m.ink((dr > 1.6) & (m.a2 < 14) & (np.mod(np.floor(m.a2 / 1.36), 3) == 1), "lamp_red_dim")
    for x in (-4, -18, -32):
        m.tube((x, 7, 13), (x - 2, 29, 13), 1.5, G1)
    # engine blocks: two high and close, two low and wide
    m.prism([(-42, 0), (-44, 20), (-54, 24), (-62, 22), (-62, 0)], 5, 24, G2, bevel=2.4, under=2.4, trim=G, tw=1.2)
    for y, z, r, x in ((9.4, 22, 7.6, -66), (23.4, 11, 7.6, -62)):
        m.loft([(x, r * 0.95, z - r, z, z + r), (x + 14, r, z - r, z, z + r), (x + 26, r * 0.6, z - r * 0.5, z, z + r * 0.5)], G1, yc=y, top=3, bot=3)
        for q in (4, 12):
            m.paint((np.abs(m.X - x - q) < 1.0) & (np.abs(m.AY - y) < r + 0.5) & (m.Z > z - r - 1) & (m.Z < z + r + 1), R if q == 12 else P, only=(G1,))
        m.bell(x - 8, y, z, r * 0.92, 9, band=R2)
    m.paint((np.abs(m.Z - 8) < 0.7) & (m.AY > 44) & (np.mod(np.floor(m.X / 1.36), 4) < 2) & (m.X < 66), "window", only=(G,))
    m.anchor("door", 18, -11.5)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(44, 48.6, -60)
    cargo(m, [(-24, 14), (-10, 14), (30, 14)])
    return m


def culverin():
    """Siege ship: one enormous coil gun with a ship built round it. The bridge
    hangs off the port side, the ammunition drum off the starboard."""
    m = Hull(156, 88, 44, 0.7)
    zc = 15.0
    # the gun: two armoured rails with an open, glowing bore between them
    rail = [(74, 5.4), (70, 11.4), (52, 13), (-30, 13), (-36, 9), (-36, 3.6), (70, 3.6)]
    m.prism(rail, 9, 21, G1, bevel=2.0, under=2.0, trim=G, tw=1.0)
    m.ink((np.abs(m.dist(rail) - 0.5) < 0.6) & (m.a2 < 5) & (m.x2 > -20), R)
    m.fill((np.abs(m.Y) < 3.0) & (m.X > -34) & (m.X < 66) & (np.abs(m.Z - 11) < 1.4), "dark")
    m.fill((np.abs(m.Y) < 1.2) & (m.X > -34) & (m.X < 66) & (np.abs(m.Z - 13) < 1.0), "lamp_red_dim")

    def bore():
        m.fill((np.abs(m.Y) < 1.9) & (m.X > -19) & (m.X < 66) & (np.abs(m.Z - 16.6) < 0.9), "lamp_red")
        m.fill((np.abs(m.Y) < 1.0) & (m.X > -19) & (m.X < 66) & (np.abs(m.Z - 17.2) < 1.0), "ember")
    m.part("vx_wk_culverin_bore", (23.5, 0, 16.6), bore, move="fill", axis="x", drive="charge")
    # coils: heavy hoops that clamp the rails, growing toward the breech
    for k, x in enumerate((60, 46, 32, 18, 4, -10)):
        def coil():
            r = 11.0 + k * 0.75
            q, a = np.hypot(m.Y, m.Z - zc), np.arctan2(m.Z - zc, m.Y)
            dx = np.abs(m.X - x)
            m.fill((dx < 2.4) & (q < r + 2.2) & (q > r - 2.2), G2)
            m.fill((np.abs(dx - 2.4) < 0.7) & (q < r + 1.2) & (q > r - 1.4), "lamp_red")
            # six magnets clamped round the hoop, every other one red
            near = np.abs(np.mod(a + np.pi / 6, np.pi / 3) - np.pi / 6) * r
            m.fill((dx < 3.6) & (near < 2.9) & (q < r + 3.6) & (q > r - 2.4), G)
            m.fill((dx < 2.4) & (near < 2.1) & (q < r + 4.4) & (q > r), P)
            m.fill((dx < 1.6) & (near < 1.4) & (q < r + 4.8) & (q > r) & (np.mod(np.floor((a + np.pi / 6) / (np.pi / 3)), 2) == 0), R)
        m.part("vx_wk_culverin_coil%d" % k, (x, 0, zc), coil, move="spin", axis="x", drive="charge", rate=-15.0 if k % 2 else 15.0, base=0.06)
    # muzzle: forked jaws
    m.prism([(77, 6.4), (74, 15), (64, 17), (56, 12.4), (58, 5)], 7, 23, G2, bevel=2.4, under=2.4, trim=R, tw=1.1)
    m.anchor("muzzle", 77, 0)
    # breech and reactor: a caged sphere
    m.prism([(-22, 0), (-24, 15), (-34, 20), (-44, 18), (-48, 0)], 4, 24, G2, bevel=2.6, under=2.6, trim=G, tw=1.2)
    m.fill((m.X + 41) ** 2 + m.Y ** 2 + (m.Z - 21) ** 2 < 12.6 ** 2, "dark")

    def reactor():
        s2 = (m.X + 41) ** 2 + m.Y ** 2 + (m.Z - 21) ** 2
        m.fill(s2 < 13.4 ** 2, "dark")
        m.fill((s2 < 13.4 ** 2) & (s2 > 12 ** 2) & (np.abs(m.Z - 21) > 1.5) & (np.mod(np.arctan2(m.Y, m.X + 41) + 0.12, np.pi / 4) > 0.24), "ember")
        m.fill((s2 < 14.4 ** 2) & (np.mod(np.arctan2(m.Y, m.X + 41) + 0.12, np.pi / 4) < 0.24), G)
        m.fill((s2 < 14.8 ** 2) & (np.abs(m.Z - 21) < 1.5), P)
        m.fill((np.hypot(m.X + 41, m.Y) < 5) & (m.Z > 30) & (m.Z < 36), G1)
        m.ink(np.hypot(m.x2 + 41, m.y2) < 3, R)
    m.part("vx_wk_culverin_core", (-41, 0, 21), reactor, move="spin", axis="z", drive="charge", rate=8.0, base=0.12, ground=round(17 * 1.5, 1))
    # port side: the bridge on its own arm
    m.prism([(20, 12), (14, 26), (-2, 26), (-8, 12)], 11, 18, G, bevel=1.4, under=1.4, both=False)
    br = [(44, 28), (40, 34), (24, 38.6), (-14, 38.6), (-24, 33), (-22, 24), (28, 22)]
    m.prism(br, 6, 22 - np.maximum(m.x2 - 22, 0) * 0.42, G1, bevel=2.2, under=2.6, trim=G, tw=1.0, both=False)
    m.prism([(28, 26), (26, 34), (8, 36), (2, 32), (4, 25)], 19, 27.4, G2, bevel=1.8, trim=P, tw=0.9, both=False)
    b = (m.Z > 22) & (m.Z < 25.4) & (m.X > 9) & (m.Y > 22)
    m.paint(b, "glass", only=(G2, P))
    m.paint(b & (np.mod(m.X + m.Y, 4.2) < 0.9), P, only=("glass",))
    m.paint((m.Y > 36) & (np.abs(m.Z - 13) < 0.8) & (np.mod(np.floor(m.X / 1.4), 4) < 2) & (m.X < 22) & (m.X > -14), "window", only=(G1,))
    m.sheet((m.x2 > -17) & (m.x2 < -6) & (m.y2 > 27) & (m.y2 < 34), "orange", 1)
    m.anchor("seat", 20, 30)
    m.mast(-3, 30, 7)
    # starboard side: the ammunition drum
    an = np.arctan2(m.Z - 15, m.Y + 28)
    q = np.hypot(m.Y + 28, m.Z - 15)

    def drum():
        m.tube((-22, -28, 15), (14, -28, 15), 9.6, G1, yside=False)
        # eight shells ride in flutes round it, noses forward
        for i in range(8):
            y, z = -28 + 9.8 * np.cos(i * np.pi / 4), 15 + 9.8 * np.sin(i * np.pi / 4)
            m.tube((-19, y, z), (9, y, z), 2.3, LT if i % 2 else P, yside=False)
            m.tube((9, y, z), (15.4, y, z), 2.3, R, r2=0.5, yside=False)
        for x in (-22, -10.4, 1.2):
            m.tube((x, -28, 15), (x + 1.8, -28, 15), 11.6, G, yside=False)
            m.fill((m.X > x) & (m.X < x + 1.8) & (q < 12.2) & (q > 10) & (np.mod(an, np.pi / 2) < 0.5), R)
        m.fill((m.X > 13) & (m.X < 17) & (q < 4), G)
    m.part("vx_wk_culverin_drum", (-3, -28, 15), drum, move="spin", axis="x", drive="fire", rate=7.0)
    m.prism([(10, -12), (6, -19), (-12, -19), (-18, -12)], 11, 19, G, bevel=1.2, both=False)
    # three main engines round the reactor, on splayed arms
    m.prism([(-34, 12), (-44, 32), (-60, 34), (-58, 10)], 9, 17, G2, bevel=1.8, under=1.8, trim=G, tw=1.2)
    m.loft([(-66, 7.6, 5, 13, 21), (-52, 8, 4.6, 13, 21.4), (-38, 4, 8, 13, 18)], G1, yc=30, top=2.4, bot=2.4)
    m.paint((np.abs(m.X + 52) < 1.2) & (m.AY > 21), R, only=(G1,))
    m.bell(-74, 30, 13, 7.4, 9, band=R2)
    m.prism([(-50, 0), (-50, 10), (-64, 10), (-64, 0)], 5, 21, G1, bevel=2, under=2, trim=P, tw=1.0)
    m.bell(-73, 0, 13, 7.6, 10, band=R2)
    m.barrel(56, 82, 14, 11, 1.6, hot="lamp_red_dim")
    m.pad(-32, 14, 4.2, 24.0)
    m.anchor("door", 4, 39)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-52, 37, -63)
    cargo(m, [(-26, 14), (-12, 14), (8, 14)])
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (tusker, stiletto, broadsword, cataphract, warhammer, bombard, partisan, poleaxe, culverin)}
USED = {
    "tusker": (70, dict(dirt=1.4, chips=1.5, rust=1.1)), "stiletto": (40, dict(dirt=1.0, chips=1.2, rust=0.5)),
    "broadsword": (90, dict(dirt=1.1, chips=1.2, rust=0.6)), "cataphract": (100, dict(dirt=1.4, chips=1.5, rust=1.1)),
    "partisan": (50, dict(dirt=1.0, chips=1.2, rust=0.5)), "poleaxe": (150, dict(dirt=1.2, chips=1.3, rust=0.9)),
    "culverin": (140, dict(dirt=1.3, chips=1.3, rust=1.0)),
    "warhammer": (130, dict(dirt=1.2, chips=1.2, rust=0.8)), "bombard": (150, dict(dirt=1.3, chips=1.3, rust=1.4)),
}
