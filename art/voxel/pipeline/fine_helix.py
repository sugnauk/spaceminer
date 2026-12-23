"""Helix Dynamics' wider range in the fine style (fine_works.py): gloss white
over grey bellies with cyan trim, each with one moving piece that does its
job. Units are hull voxels, x forward, port +y.

  petrel      S  scout: glider wings that sweep back when it boosts
  tern        S  warship: a lance whose two prongs part as it charges
  kingfisher  M  rescue: a padded beak that closes round a lifepod
  heron       M  surveyor: a dish of four petals that opens to scan
  albatross   L  deep-range explorer: a turning ring of cabins
  condor      L  twin-hulled observatory: a great telescope on a cradle
"""
import numpy as np

from fine_large import ports
from fine_medium import dish
from fine_small import cargo, pod
from fine_works import Rig

W, W2, CY, D = "helix_white", "helix_white2", "helix_cyan", "corv_navy"
S, S2, GL = "steel", "steel2", "helix_glow"
EDGE = {D: "blue2", W2: W}


def body(m, st, belt, y=0.0, top=2.5, bot=2.3):
    """A curved white hull: grey underneath, a cyan line at `belt`."""
    on = m.loft(st, W, yc=y, top=top, bot=bot)
    m.paint(on & (m.Z < belt - 1.6), W2, only=(W,))
    m.paint(on & (np.abs(m.Z - belt) < 0.55), CY, only=(W, W2))
    return on


def plank(m, pts, z0, z1, trim=1.3, edge=D):
    """Wing: white skin on a dark edge, a cyan line just inside it."""
    m.prism(pts, z0, z1, edge, bevel=1.1, under=1.1)
    d = m.dist(pts)
    m.sheet(np.where(d > trim, d - trim, -1.0), W, 1)
    m.ink((d > trim + 1.2) & (d < trim + 2.0), CY, only=(W, W2))
    return d


def solar(m, r):
    m.cut(r, 1, D)
    m.ink(r, "solar")
    m.ink(r & ((np.mod(m.x2, 2.6) < 0.5) | (np.mod(m.a2, 2.6) < 0.5)), "solar_line")


def seams(m, xs, w):
    for x in xs:
        m.cut((np.abs(m.x2 - x) < 0.4) & (m.a2 < w), 1, D)


def petrel():
    m = Rig(84, 78, 28, 0.44)
    # root gloves that the wings turn in
    m.prism([(14, 3), (8, 10), (-6, 12.5), (-16, 10), (-24, 4)], 6, 11, W2, bevel=1.4, under=1.6, trim=CY, tw=0.8)
    # flat strakes ahead of them, for the guns
    m.prism([(27, 3), (23, 11.6), (8.6, 12.4), (8.6, 3)], 6, 10.6, W, bevel=0.7, under=1.4, trim=CY, tw=0.6)

    def wing():
        pts = [(5, 8), (1.5, 24), (-1, 36.5), (-4.6, 37.2), (-6.4, 24), (-8, 8)]
        d = plank(m, pts, 7.4, 10.4, 0.9)
        solar(m, (d > 2.0) & (m.a2 > 13) & (m.a2 < 32) & (m.x2 < 0.5))
        m.fill((np.hypot(m.X + 2.4, m.AY - 10) < 3.4) & (m.Z > 7) & (m.Z < 11.6), S2)
        m.fill((np.hypot(m.X + 2.4, m.AY - 10) < 1.7) & (m.Z > 11) & (m.Z < 12.6), CY)
        m.tube((-7.5, 36.8, 9), (2.5, 36.8, 9), 1.5, CY, r2=0.6)
    m.pair("vx_wk_petrel_wing", (-2.4, 10, 9), wing, flip=("sweep",), move="turn", axis="z", drive=["boost"], sweep=-0.62)
    body(m, [(-36, 3.4, 4, 9, 13), (-24, 5.8, 2.4, 9, 16), (-6, 6.6, 2, 9, 17), (10, 5.6, 2.6, 9, 16), (24, 3.8, 4, 8.6, 13), (35, 1.8, 6.4, 8.6, 10.6), (39.5, 0.6, 7.6, 8.6, 9.6)], 8.6)
    seams(m, (-4, -20, 26), 6)
    m.canopy([(4, 3.2, 10, 14.5, 17), (9, 4.0, 9, 14, 19.4), (15, 3.8, 8, 12.4, 17.8), (22, 2.2, 8, 10.6, 13.4), (25, 0.8, 7, 9.6, 10.6)], W2, bows=(9, 16), rim=0.7)
    m.anchor("seat", 12, 0)
    # belly camera and shoulder intakes
    m.tube((26, 0, 5.6), (31, 0, 4.6), 2.4, D, yside=False)
    m.tube((30.6, 0, 4.7), (31.8, 0, 4.5), 1.7, GL, yside=False)
    m.prism([(-3, 3), (-3, 7), (-26, 7), (-28, 3)], 12, 17.4, W, bevel=1.6, trim=CY, tw=0.7)
    m.fill((m.X > -4.4) & (m.X < -2.6) & (np.abs(m.AY - 5) < 1.5) & (np.abs(m.Z - 14.4) < 1.6), "empty")
    m.fin([(-23, 14), (-33, 25), (-38, 25), (-36, 14)], 4.6, 0.5, 1.1, W, trim=W2, tw=0.6, tip=CY, tiph=2.4)
    m.sheet(m.rect(-21, -16, -1, 2.4), "orange", 1)
    m.bell(-41, 4.0, 11, 3.8, 6.0, shell=S2, band=W2)
    m.barrel(6, 20, 8.4, 5.2, 0.8, sleeve=W2, brake=CY, hot=GL)
    m.anchor("door", -8, -7)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-12, 11, -36)
    cargo(m, [(-20, 5), (-10, 5), (2, 5)])
    return m


def tern():
    m = Rig(100, 66, 30, 0.46)
    # forward-swept wings off a slim dart of a hull
    d = plank(m, [(-8, 5), (4, 20), (15, 31), (10, 32), (-8, 24), (-22, 14), (-30, 5)], 6.6, 10.6)
    m.ink((d > 3.6) & (np.abs(m.x2 - m.a2 * 0.9 + 14) < 1.1), CY, only=(W,))
    m.ink((d > 1.4) & (m.a2 > 26), CY, only=(W, W2))
    m.tube((-8, 31, 8.6), (22, 31, 8.6), 1.6, S2)
    for x in (-2, 6, 14):
        m.tube((x, 31, 8.6), (x + 1.4, 31, 8.6), 2.3, CY)
    m.barrel(8, 28, 31, 8.6, 1.3, sleeve=W2, brake=CY, hot=GL)
    body(m, [(-34, 6.0, 3, 9, 14), (-20, 8.6, 1.6, 9, 17), (-4, 8.4, 1.6, 9, 17.4), (8, 6.6, 2.4, 9, 16), (18, 4.6, 4, 8.6, 13)], 8.6)
    seams(m, (-14, -24), 8)
    # the lance: a glowing spine between two prongs
    m.fill((m.X > 14) & (m.X < 26) & (np.hypot(m.Y, m.Z - 8.6) < 3.4), S2)
    m.fill((m.X > 25) & (m.X < 45) & (np.hypot(m.Y, m.Z - 8.6) < 1.0), GL)
    m.fill((m.X > 25) & (m.X < 45) & (np.hypot(m.Y, m.Z - 8.6) < 1.7) & (np.mod(np.floor(m.X / 1.2), 4) == 0), S)
    m.anchor("muzzle", 49, 0)

    def prong():
        m.prism([(20, 2.2), (47, 2.0), (49, 3.2), (42, 6.0), (18, 8.0), (14, 6)], 5, 12.4, W, bevel=1.3, under=1.3, trim=CY, tw=0.8)
        m.fill((m.X > 22) & (m.X < 46) & (m.AY > 1.8) & (m.AY < 2.9) & (np.abs(m.Z - 8.6) < 2), "gunmetal2")
        for x in (24, 30, 36, 42):
            m.fill((np.abs(m.X - x) < 1.1) & (m.AY > 1.7) & (m.AY < 7.8 - (x - 18) * 0.14) & (m.Z > 4.6) & (m.Z < 13.2), D)
            m.fill((np.abs(m.X - x) < 0.5) & (m.AY > 1.7) & (m.AY < 8 - (x - 18) * 0.14) & (m.Z > 12) & (m.Z < 13.6), GL)
    m.pair("vx_wk_tern_prong", (18, 5, 8.6), prong, flip=("out",), move="slide", drive=["charge", "fire"], out=[1.5, -4.2, 0], side=True)
    m.canopy([(-8, 3.4, 11, 15, 17.4), (-3, 4.3, 10, 14.6, 20.4), (4, 4.0, 9, 13, 18.6), (11, 2.4, 8, 11.6, 14.6), (15, 0.9, 8, 10.6, 11.6)], W2, bows=(-3, 5), rim=0.7)
    m.anchor("seat", 0, 0)
    m.prism([(-10, 0), (-10, 3), (-14, 5), (-28, 5), (-32, 3), (-32, 0)], 15, 19.6, W, bevel=1.4, trim=CY, tw=0.8)
    m.vent(-26, -15, 0, 3.4, gap=GL, step=1.0)
    m.sheet(m.rect(-31.4, -28, -1, 2), "orange", 1)
    m.fin([(-18, 14), (-32, 27), (-38, 27), (-34, 14)], 7.4, 0.34, 1.2, W, trim=D, tw=0.6, tip=CY, tiph=3)
    m.bell(-43, 7.0, 9.4, 5.2, 9.0, shell=S2, band=W2)
    m.anchor("door", -8, -9)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(2, 21, -33)
    cargo(m, [(-24, 6), (-16, 6), (-6, 6)])
    return m


def kingfisher():
    m = Rig(132, 98, 42, 0.6)
    # high wing with a fat engine at each tip
    plank(m, [(6, 10), (2, 40), (-14, 40), (-20, 10)], 21, 26)
    # one rounded hull from tail to tip; forward of the seam it is the beak
    line = [(-48, 5, 8, 14, 20), (-36, 11, 3, 13, 26), (-16, 16.5, 1, 12.6, 30), (4, 17.2, 1, 12.4, 30), (18, 16.4, 1.2, 12, 27.4),
            (30, 14.4, 2, 12, 23.4), (42, 11.4, 3.2, 12, 20.4), (53, 7.4, 5.4, 12, 17.4), (61, 3.6, 8, 12, 14.8), (65, 1.0, 10.6, 12, 13.2)]
    seam, belt = 28.0, 12.0
    was = m.g.copy()
    nose = m.loft([(x, w * 0.8 - 0.6, z0 + 2.4, z, z1 - 2.8) for x, w, z0, z, z1 in line], W, top=2.5, bot=2.3)
    m.g = was
    hull = body(m, line, belt)
    m.g[hull & (m.X > seam - 0.7)] = 0
    # the throat: a lit cradle the pod is drawn into
    throat = nose & (m.X > 20) & (m.X < seam)
    m.fill(throat, "empty")
    m.fill(throat & (m.X < 21.4), "orange")
    m.fill(throat & (m.X < 21.6) & (np.hypot(m.Y, m.Z - 12) < 5) & (np.hypot(m.Y, m.Z - 12) > 3), GL)
    m.paint(hull & (m.X > seam - 2) & (m.X < seam - 0.6), D, only=(W, W2, CY))
    # red star and bands
    seams(m, (-8, -30), 15)
    for a in (0, np.pi / 3, 2 * np.pi / 3):
        u = (m.x2 + 13) * np.cos(a) + m.y2 * np.sin(a)
        v = -(m.x2 + 13) * np.sin(a) + m.y2 * np.cos(a)
        m.ink((np.abs(u) < 7.4) & (np.abs(v) < 1.7), "war_red")
    m.keep |= np.hypot(m.x2 + 13, m.y2) < 10
    m.paint((np.abs(m.Z - 17.6) < 1.5) & (m.AY > 9) & (m.X > -32) & (m.X < 14) & (np.mod(np.floor((m.X + 60) / 2), 3) < 2), "glass", only=(W,))
    m.paint((np.abs(m.Z - 17.2) < 0.7) & (m.AY > 9) & (m.X > -32) & (m.X < 14) & (np.mod(np.floor((m.X + 60) / 2), 6) < 1), "window", only=("glass",))
    m.canopy([(1, 8.4, 20, 28, 30.4), (7, 9.8, 19, 26.4, 33), (14, 9.4, 17, 24.4, 31), (20, 7, 16, 22.6, 27.4), (25.4, 3.4, 16, 21, 24.4)], W2, bows=(7, 15), rim=0.8)
    m.anchor("seat", 11, 0)

    def beak():
        """Half the nose: the hull's own skin, padded inside."""
        on = hull & (m.X > seam) & (m.AY > 0.35)
        shell = on & ~nose
        m.fill(shell, W)
        m.paint(shell & (m.Z < belt - 1.6), W2, only=(W,))
        m.paint(shell & (np.abs(m.Z - belt) < 0.55), CY, only=(W, W2))
        m.paint(shell & (m.X < seam + 1.3), D, only=(W, W2, CY))
        m.fill(shell & (m.X > 58), CY)
        for x in (38, 48):
            m.paint(shell & (np.abs(m.X - x) < 0.5) & (m.Z > belt), D, only=(W,))
        m.paint(shell & (np.abs(m.X - 43) < 1.2) & (m.Z > belt + 1.6), "war_red", only=(W,))
        # pads and a strip of lights on the inside of the skin
        near = np.zeros_like(nose)
        k = int(round(1.4 / m.f))
        near[:, k:] |= ~nose[:, :-k]
        near[:, :-k] |= ~nose[:, k:]
        pad = nose & near & (m.X > seam + 1) & (m.X < 57) & (m.AY > 1.2)
        m.fill(pad, "orange")
        m.fill(pad & (np.mod(np.floor(m.X / 1.6), 4) == 0), D)
        m.fill(pad & (np.abs(m.Z - belt) < 0.7), GL)
    m.pair("vx_wk_kingfisher_beak", (seam, 13.4, 12), beak, flip=("sweep",), move="turn", axis="z", drive=["tractor", "salvage"], sweep=-0.5, side=True)
    pod(m, -24, 6, 40, 22, 6.4, W, W2, bands=((-20, -17.6, CY), (-4, -1.6, CY)), nose=CY)
    m.bell(-30, 40, 22, 6.2, 7.6, shell=S2, band=W2)
    m.bell(-53, 0, 14, 5.2, 7.6, shell=S2, band=W2)
    m.fin([(-36, 20), (-48, 38), (-56, 38), (-50, 18)], 7, 0.22, 1.5, W, trim=W2, tw=0.7, tip="war_red", tiph=4)
    m.sheet(m.rect(-35, -28, -1, 4), "orange", 1)
    m.barrel(6, 24, 20, 8, 1.1, sleeve=W2, brake=CY, hot=GL)
    m.tube((-2, 14, 8), (10, 20, 8), 2.0, W2)
    m.anchor("door", -12, -17)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 44, 0)
    m.nav(-6, 39, -47)
    cargo(m, [(-28, 8), (-14, 10), (4, 10)])
    return m


def heron():
    m = Rig(148, 104, 50, 0.69)
    zc = 24.0
    r3 = np.hypot(m.Y, m.Z - zc)
    # a string of round modules on a long truss neck
    for k in range(4):
        a = k * np.pi / 2 + np.pi / 4
        y, z = 3.6 * np.cos(a), zc + 3.6 * np.sin(a)
        m.fill((m.X > -26) & (m.X < 40) & (np.hypot(m.Y - y, m.Z - z) < 1.0), S)
    for x in np.arange(-24, 40, 6.0):
        m.fill((np.abs(m.X - x) < 0.8) & (r3 < 5.6) & (r3 > 2.4), S2)
        m.fill((np.abs(m.X - x) < 0.4) & (r3 < 6.0) & (r3 > 4.6), CY)
    m.fill((m.X > -26) & (m.X < 40) & (r3 < 1.4), GL)
    for x, L, r in ((-34, 13, 13.0), (-9, 8, 10.4), (12, 6, 8.4)):
        e = ((m.X - x) / L) ** 2 + (r3 / r) ** 2
        m.fill(e < 1, W)
        m.paint((e < 1) & (m.Z < zc - r * 0.4), W2, only=(W,))
        m.paint((e < 1) & (np.abs(m.X - x) < 1.3), CY, only=(W, W2))
        m.paint((e < 1) & (np.abs(m.Z - zc - 1) < 1.3) & (np.abs(m.X - x) > 2.2) & (np.mod(np.floor(m.X / 1.7), 3) < 2), "glass", only=(W,))
        for q in (-0.5, 0.5):
            m.cut((np.abs(m.x2 - x - L * q) < 0.4) & (m.a2 < r * 0.8), 1, D)
    # solar wings on the middle module, folding outriggers for the engines
    m.tube((-9, 8, zc), (-9, 48, zc), 1.4, S)
    m.prism([(-3, 22), (-3, 30.4), (-15, 30.4), (-15, 22)], zc - 5.6, zc + 5.6, W, bevel=0.6, trim=CY, tw=0.7)
    for y0, y1 in ((10.4, 21), (31.4, 47)):
        p = [(-1, y0), (-1, y1), (-17, y1), (-17, y0)]
        m.prism(p, zc - 1, zc + 1.6, W, bevel=0.6)
        dd = m.dist(p)
        solar(m, (dd > 1.0) & (np.abs(m.x2 + 9) > 0.7))
    # cockpit bubble on the first module
    m.canopy([(8, 4.6, 26, 29.6, 32), (12, 5.4, 25, 29, 35), (16.6, 4.4, 24, 27, 32.4), (20, 2, 23, 25, 27)], W2, bows=(12,), rim=0.7)
    m.anchor("seat", 13, 0)
    # petals: four blades of one dish round the feed horn
    m.fill((m.X > 38) & (m.X < 46) & (r3 < 7.4), W)
    m.fill((m.X > 40) & (m.X < 42) & (r3 < 8.2), CY)
    m.fill((m.X > 45) & (m.X < 60) & (r3 < 1.2), S)
    m.fill((m.X > 58) & (m.X < 62) & (r3 < 2.6), S2)
    m.fill((m.X > 61) & (m.X < 63) & (r3 < 1.8), GL)

    def petal(side):
        """One quarter of the dish: side 0 port and starboard, 1 up, -1 down."""
        def draw():
            u = m.AY if side == 0 else (m.Z - zc) * side        # out from the axis
            v = (m.Z - zc) if side == 0 else m.Y                # across
            t = np.clip((m.X - 45) / 25, 0, 1)
            shape = 5 + 16.0 * np.sin(t * np.pi * 0.62) ** 0.9 - np.abs(v) ** 2 * 0.035
            half = 12.8 * np.sin(np.clip(t * 1.06 + 0.1, 0, 1) * np.pi) ** 0.62
            on = (m.X > 45) & (m.X < 70) & (np.abs(v) < half) & (u > 1)
            m.fill(on & (np.abs(u - shape) < 1.1), W)
            face = on & (u - shape < -0.3) & (u - shape > -1.5)
            m.fill(face, "white2")
            m.fill(face & (np.abs(t - 0.5) < 0.06), "heat_gold")
            m.fill(face & (np.mod(m.X, 4) < 0.6), S)
            m.fill(face & (np.abs(np.abs(v) - 4.4) < 0.4), S)
            m.fill(face & (np.abs(v) < 0.8), GL)
            m.fill(on & (np.abs(u - shape) < 1.3) & (np.abs(v) > half - 1.3), CY)
            m.fill(on & (u - shape > 0.2) & (u - shape < 1.7) & (np.abs(v) < 0.8), D)
            m.fill((m.X > 43) & (m.X < 47.4) & (np.abs(v) < 3) & (u > 4) & (u < 8.4), S2)
        return draw
    m.pair("vx_wk_heron_petal", (45, 6, zc), petal(0), flip=("sweep",), move="turn", axis="z", drive=["scan"], sweep=-0.55, side=True)
    m.part("vx_wk_heron_petal_low", (45, 0, zc - 6), petal(-1), move="turn", axis="y", drive=["scan"], sweep=0.55, side=True)
    m.part("vx_wk_heron_petal_top", (45, 0, zc + 6), petal(1), move="turn", axis="y", drive=["scan"], sweep=-0.55, side=True)
    # tank cluster and engines
    m.tube((-44, 13, zc - 2), (-28, 13, zc - 2), 5.2, W2)
    m.tube((-42, 13, zc - 2), (-40, 13, zc - 2), 5.7, CY)
    m.tube((-32, 13, zc - 2), (-30, 13, zc - 2), 5.7, CY)
    m.fill((m.X > -60) & (m.X < -42) & (r3 < 6), S2)
    m.bell(-54, 13, zc - 2, 5.0, 10.0, shell=S2, band=W2)
    m.bell(-64, 0, zc, 6.6, 9.0, shell=S2, band=W2)
    dish(m, -36, 0, 41, 5.6, (0.3, 0.3), post=6)
    m.sheet(m.rect(-31, -26, -1, 3), "orange", 1)
    m.barrel(0, 24, 7.4, 14, 1.0, sleeve=W2, brake=CY, hot=GL)
    m.tube((-9, 5, 17), (4, 7.4, 14), 1.8, W2)
    m.anchor("door", -30, -13)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 20, 0)
    m.nav(-9, 47, -50)
    cargo(m, [(-36, 7), (-28, 7), (-9, 6)])
    return m


def albatross():
    m = Rig(176, 92, 88, 1.0)
    zc = 42.0
    r3, an = np.hypot(m.Y, m.Z - zc), np.arctan2(m.Z - zc, m.Y)
    # the spine: engine block aft, storerooms, a long slim bow
    m.loft([(-70, 11, 30, zc, 54), (-56, 15, 26, zc, 58), (-38, 14, 28, zc, 56), (-26, 9, 33, zc, 51)], W, top=2.8, bot=2.8)
    m.loft([(18, 7, 35, zc, 49), (30, 12, 29, zc, 55), (48, 12.6, 29, zc, 55), (62, 8.4, 33, zc, 50), (74, 3, 38.6, zc, 45), (79, 0.8, 41, zc, 43)], W, top=2.4, bot=2.4)
    m.paint(m.Z < zc - 6, W2, only=(W,))
    m.paint(np.abs(m.Z - zc) < 0.9, CY, only=(W,))
    m.paint((np.abs(m.Z - zc - 5) < 1.2) & (np.mod(np.floor((m.X + 90) / 2.4), 3) < 2) & (np.abs(m.X - 40) < 20), "glass", only=(W,))
    m.paint((np.abs(m.Z - zc - 5) < 1.0) & (np.mod(np.floor((m.X + 90) / 2.4), 3) < 2) & (np.abs(m.X + 52) < 12), "window", only=(W,))
    seams(m, (-46, -60, 34, 50), 14)
    m.fill((m.X > -28) & (m.X < 20) & (r3 < 5.4), S2)
    for a, b, r0, r1 in ((-32, -12.6, 13, 11.6), (4.6, 26, 11.6, 10.4)):       # it swells to meet the hub
        t = np.clip((m.X - a) / (b - a), 0, 1)
        on = (m.X > a) & (m.X < b) & (r3 < r0 + (r1 - r0) * t)
        m.fill(on, W)
        m.paint(on & (m.Z < zc - 5), W2, only=(W,))
        m.paint(on & (np.abs(m.Z - zc) < 0.9), CY, only=(W, W2))
    m.paint((np.abs(np.abs(m.X + 4) - 9.4) < 0.9) & (r3 < 13), D, only=(W, W2, CY))

    def ring():
        # eight cabins joined into a wheel, four spokes with lifts
        on = np.abs(m.X + 4) < 9.6
        m.fill(on & (r3 < 38) & (r3 > 29.4), W)
        m.fill((np.abs(m.X + 4) < 11) & (r3 < 39) & (r3 > 36), W2)
        m.fill((np.abs(np.abs(m.X + 4) - 10) < 1.2) & (r3 < 39.4) & (r3 > 28.6), W)
        m.fill((np.abs(np.abs(m.X + 4) - 10) < 1.4) & (np.abs(r3 - 34) > 3.8) & (r3 < 39.4) & (r3 > 28.6), CY)
        m.fill((np.abs(np.abs(m.X + 4) - 10.4) < 0.9) & (np.abs(r3 - 34) < 1.1) & (np.mod(np.floor(an * 34 / 2.2), 3) < 2), "window")
        seg = np.mod(an, np.pi / 4)
        gap = np.minimum(seg, np.pi / 4 - seg) * r3
        m.fill((np.abs(m.X + 4) < 11.4) & (r3 < 39.8) & (r3 > 28) & (gap < 1.4), D)
        skin = (r3 > 36.6)
        far = gap > 4
        m.fill(skin & far & (np.abs(m.X + 4) < 6.4) & (np.mod(np.floor(np.mod(an, np.pi / 4) * 38 / 2.3), 3) < 2) & (np.abs(np.abs(m.X + 4) - 4) < 1.6), "glass", only_solid=True)
        m.fill(skin & (gap > 11) & (np.abs(m.X + 4) < 1.3), GL, only_solid=True)
        inn = r3 < 30.4
        m.fill(inn & (gap > 5) & (np.abs(m.X + 4) < 7) & (r3 > 29), "window", only_solid=True)
        q = np.mod(an + np.pi / 4, np.pi / 2)
        sp = np.minimum(q, np.pi / 2 - q) * np.maximum(r3, 1)
        m.fill((np.abs(m.X + 4) < 3.4) & (sp < 3.2) & (r3 < 31), W2)
        m.fill((np.abs(m.X + 4) < 1.4) & (sp < 3.6) & (r3 < 31), CY)
        m.fill((np.abs(m.X + 4) < 8) & (r3 < 11.6), W)
        m.fill((np.abs(m.X + 4) < 5.4) & (r3 < 12.2) & (r3 > 9) & (np.mod(an, np.pi / 6) < 0.3), D)
        m.fill((np.abs(np.abs(m.X + 4) - 7) < 1) & (r3 < 12.4), CY)
    m.part("vx_wk_albatross_ring", (-4, 0, zc), ring, move="spin", axis="x", drive="idle", rate=0.32, base=1.0)
    # bridge on the bow, dish and radiators aft
    m.canopy([(42, 7, 48, 54, 57), (48, 8.4, 47, 53, 61), (56, 7.4, 45, 50, 57.6), (64, 4.4, 43, 47, 51), (68, 1.6, 42, 45, 46.6)], W2, bows=(48, 57), rim=1.2)
    m.anchor("seat", 52, 0)
    dish(m, -52, 0, 68, 10, (0.3, 0.2), post=9)
    m.prism([(-38, 12), (-42, 38), (-60, 40), (-62, 12)], zc - 1.6, zc + 1.8, D, bevel=0.8)
    d = m.dist([(-38, 12), (-42, 38), (-60, 40), (-62, 12)])
    m.ink(d > 1.6, "radiator")
    m.ink((d > 1.6) & (np.mod(m.a2, 4.4) < 1), CY)
    m.sheet(m.rect(-42, -34, -1, 5), "orange", 1)
    m.bell(-82, 10, zc - 5, 8.2, 14.0, shell=S2, band=W2)
    m.bell(-80, 0, zc + 8, 6.4, 12.0, shell=S2, band=W2)
    m.pad(33, 0, 4.4, 54.6, S2, CY)
    m.barrel(34, 58, 15, 36, 1.7, sleeve=W2, brake=CY, hot=GL)
    m.tube((34, 10, 37), (42, 15, 36), 2.6, W2)
    m.anchor("door", 26, -12)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 30, 0)
    m.nav(-54, 38, -76)
    cargo(m, [(-60, 6), (-48, 6), (32, 5)])
    m.resize(0.88)
    return m


def condor():
    m = Rig(164, 98, 58, 0.8)
    # one long wing carrying two slim hulls, six engines hung under it
    d = plank(m, [(20, 0), (18, 20), (10, 40), (2, 48), (-10, 48), (-10, 36), (-14, 20), (-16, 0)], 13, 19, 1.8)
    solar(m, (d > 4.6) & (m.a2 > 37))
    body(m, [(-66, 2.6, 14, 18, 22), (-50, 5.4, 9, 16, 23), (-20, 7.6, 5, 15, 25), (20, 8, 4.6, 15, 25.4), (44, 6.6, 6, 14.6, 23), (58, 4, 9, 14, 19.6), (66, 1.2, 12.4, 14, 16)], 15, y=27)
    m.paint((np.abs(m.Z - 19.2) < 1.0) & (m.AY > 18) & (m.X > -40) & (m.X < 36) & (np.mod(np.floor((m.X + 90) / 1.7), 3) < 2), "window", only=(W,))
    for x in (-36, -22, 32):
        m.cut((np.abs(m.x2 - x) < 0.5) & (np.abs(m.a2 - 27) < 7), 1, D)
    bubble = m.loft([(36, 4, 18, 22, 24), (42, 5, 17, 21, 27.4), (50, 4, 15, 19, 24), (57, 1.6, 14, 17, 19)], "glass", yc=27, top=2.2, bot=4)
    m.paint(bubble & ((np.abs(m.X - 42) < 0.8) | (np.abs(m.X - 49) < 0.8) | (np.abs(m.AY - 27) < 0.6)), W2)
    m.paint(bubble & (np.abs(m.X + m.Y * 0.8 - 26) < 1.6), "engine_dim", only=("glass",))
    m.anchor("seat", 45, 27)
    # tailplane joining the hulls
    plank(m, [(-46, 0), (-46, 30), (-54, 36), (-62, 36), (-60, 0)], 18, 21.6, 1.0)
    m.fin([(-44, 20), (-56, 42), (-65, 42), (-62, 18)], 27, 0.0, 2.0, W, trim=W2, tw=0.9, tip=CY, tiph=5)
    # the cradle and its telescope
    cz = 32.0
    body(m, [(-54, 5, 14, 18, 21), (-40, 7.4, 11, 16.4, 21), (-20, 11.6, 8, 15.4, 21.4), (0, 13.4, 7, 15, 21.4), (18, 10, 8, 14.8, 20.6), (34, 5.4, 10, 14.4, 18.4), (43, 1.4, 13, 14.4, 15.8)], 15, top=3.4)
    rq = np.hypot(m.x2 + 2, m.y2)
    m.fill((rq < 15)[:, :, None] & (m.Z > 16) & (m.Z < 22 - np.maximum(rq - 13, 0)[:, :, None]), W)
    m.ink((rq < 12.4) & (rq > 10.8), GL)
    m.ink((rq < 14) & (rq > 13), D)

    def scope():
        q = np.hypot(m.Y, m.Z - cz)
        rq3 = np.hypot(m.X + 2, m.Y)
        m.fill((rq3 < 10.4) & (m.Z > 21.4) & (m.Z < 24), W2)
        m.fill((np.abs(m.X + 2) < 4.4) & (m.AY > 10) & (m.AY < 13.4) & (m.Z > 21.4) & (m.Z < 36), W)
        m.fill((np.abs(m.X + 2) < 6.4) & (m.AY < 13.4) & (m.Z > 21.4) & (m.Z < 25), W)
        m.fill((np.hypot(m.X + 2, m.Z - cz) < 3) & (m.AY > 9) & (m.AY < 14.6), CY)
        m.fill((m.X > -26) & (m.X < 24) & (q < 9.6), W)
        m.fill((m.X > 22) & (m.X < 40) & (q < 11), W)
        m.fill((m.X > -26) & (m.X < 40) & (q < 11.2) & (m.Z < cz - 5), W2, only_solid=True)
        for x, r in ((-25, 10.4), (-12, 10.3), (8, 10.3), (22, 11.6), (38.6, 12)):
            m.fill((np.abs(m.X - x) < 1.3) & (q < r) & (q > 6), CY)
        m.fill((m.X > 24) & (m.X < 41) & (q < 9.4), "empty")
        m.fill((m.X > 24) & (m.X < 25.6 + q ** 2 * 0.02) & (q < 9.4), "heat_gold")
        m.fill((m.X > 25) & (m.X < 37) & (q < 1.4), S)
        m.fill((np.abs(m.X - 36.5) < 1) & (q < 3), D)
        m.fill((np.abs(m.X - 36.5) < 0.6) & ((m.AY < 0.7) | (np.abs(m.Z - cz) < 0.7)) & (q < 9.8), S)
        m.fill((m.X > 35.4) & (m.X < 36.4) & (q < 2), GL)
        m.fill((m.X > -33) & (m.X < -25) & (q < 6.4), S2)
        m.fill((m.X > -35) & (m.X < -32) & (q < 3.6), GL)
        # finder scope on its shoulder
        s = np.hypot(m.Y, m.Z - cz - 11.4)
        m.fill((m.X > -8) & (m.X < 16) & (s < 2.4), S2)
        m.fill((m.X > 15) & (m.X < 17) & (s < 1.7), GL)
        m.fill((np.abs(np.abs(m.X - 4) - 7) < 1) & (s < 3), D)
    m.part("vx_wk_condor_scope", (-2, 0, 23), scope, move="aim", axis="z", drive="scan", arc=0.7)
    for y in (12, 41):
        pod(m, -20, 6, y, 9, 5.2, W2, D, bands=((-15, -13, CY),))
        m.bell(-27, y, 9, 5.0, 8.0, shell=S2, band=W2)
    m.sheet(m.rect(-58, -50, -1, 4), "orange", 1)
    m.barrel(24, 52, 17, 11, 1.7, sleeve=W2, brake=CY, hot=GL)
    m.tube((22, 24, 11), (30, 17, 11), 2.6, W2)
    m.anchor("door", 0, -34)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 30, 0)
    m.nav(-4, 47, -58)
    cargo(m, [(-36, 27), (-22, 27), (24, 27)])
    m.resize(0.93)
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (petrel, tern, kingfisher, heron, albatross, condor)}
USED = {
    "petrel": (24, dict(dirt=0.7, chips=0.6)), "tern": (28, dict(dirt=0.8, chips=0.8)),
    "kingfisher": (50, dict(dirt=0.8, chips=0.7)), "heron": (40, dict(dirt=0.7, chips=0.6)),
    "albatross": (80, dict(dirt=0.8, chips=0.6)), "condor": (70, dict(dirt=0.7, chips=0.6)),
}
