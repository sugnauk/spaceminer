"""Corvane Systems' wider range in the fine style (fine_works.py): stately navy
and gold command ships, each built round one thing that moves.
Units are hull voxels, x forward, port +y.

  halyard      S  courier: a forked hull with a drone catapult down the middle
  castellan    M  escort: a keep with a ring of guns that turns round it
  consul       M  command gunship: a tail of gold vanes that fans out
  chamberlain  M  drone hospital: two great arms round an open dock
  seneschal    L  carrier: a revolver with six drones in its chambers
  palatine     L  battlecruiser: a gun halo turning round the citadel
"""
import numpy as np

from fine_large import AU, AU2, N, N2, ports
from fine_small import cargo, drone
from fine_works import Rig

W, G, G2, P, TG = "white2", "gunmetal", "gunmetal2", "steel2", "teal_glow"
EDGE = {N: "blue2", N2: N}


def engine(m, x, y, z, r, L=22):
    """Navy pod with a gold collar, bell behind."""
    m.loft([(x, r * 0.95, z - r, z, z + r), (x + L * 0.55, r, z - r, z, z + r), (x + L, r * 0.45, z - r * 0.4, z, z + r * 0.45)], N, yc=y, top=2.5, bot=2.5)
    near = np.hypot((m.AY if y else m.Y) - y, m.Z - z) < r + 1
    m.paint(near & (np.abs(m.X - x - L * 0.5) < 0.9), AU, only=(N,))
    m.paint(near & (m.X > x + L * 0.82), W, only=(N,))
    m.bell(x - r * 1.05, y, z, r * 0.93, r * 1.2, band=AU2)


def tower(m, x, z, k=1.0, y=0.0):
    """Command tower: two glazed galleries under gold eaves."""
    for i in range(2):
        s = k * (1 - 0.24 * i)
        a = z + i * 4.6 * k
        q = [(x + 8 * s, y), (x + 6.4 * s, y + 3.6 * s), (x + 1 * s, y + 5.6 * s), (x - 7 * s, y + 5.6 * s), (x - 9 * s, y + 3 * s), (x - 9 * s, y)]
        m.prism(q, a - 1, a + 3.6 * k, N2, bevel=0.6)
        d = m.dist(q)[:, :, None]
        g = (d > -0.3) & (d < 1.5) & (m.Z > a + 0.9 * k) & (m.Z < a + 2.8 * k)
        m.paint(g, "glass", only=(N2,))
        m.paint(g & (np.mod(np.floor((m.X + m.AY) / 1.3), 4) == 0), W, only=("glass",))
        m.paint(g & (np.mod(np.floor((m.X - m.AY) / 1.3), 5) == 1), "engine_dim", only=("glass",))
        m.prism([(px + (0.8 if px > x else -0.8), py + (0.8 if py > y else 0)) for px, py in q], a + 3.2 * k, a + 4.2 * k, AU, bevel=0.4)
        m.sheet(m.dist(q) > 0.8, N, 1)


def halyard():
    m = Rig(98, 58, 28, 0.46)
    # two prongs
    prong = [(46, 6), (40, 10), (18, 14), (-14, 16.6), (-30, 14), (-34, 4), (-10, 4), (20, 4.6), (44, 4.6)]
    m.prism(prong, 4, 13, N, bevel=1.8, under=2.0, trim=AU, tw=0.9)
    m.prism([(38, 6.4), (18, 11.4), (-8, 13.4), (-12, 8), (14, 6.6)], 12, 14.8, N2, bevel=0.9, trim=AU2, tw=0.7)
    m.paint((np.abs(m.Z - 8.4) < 0.5) & (np.mod(np.floor(m.X / 1.2), 4) < 2) & (m.X > -26) & (m.X < 30) & (m.AY > 9), "window", only=(N,))
    # catapult between them
    m.prism([(44, 0), (44, 4.6), (-20, 4.6), (-20, 0)], 5, 8.4, G2)
    m.ink((m.a2 > 3.2) & (m.a2 < 4.0) & (m.x2 > -18) & (m.x2 < 43), TG)
    m.ink((m.a2 < 2.2) & (np.mod(np.floor(m.x2 / 1.4), 3) == 0) & (m.x2 > -18) & (m.x2 < 43), P)

    def sled():
        m.prism([(-1, 0), (-2, 3.4), (-17, 3.4), (-17, 0)], 8.6, 10.6, AU2, bevel=0.5, trim=AU, tw=0.7)

    def rider():
        drone(m, -9, 0, 11, 12)
        m.fill((np.abs(m.X + 9) < 1.0) & (m.AY < 7.4) & (np.abs(m.Z - 12.4) < 0.7), W)
    m.part("vx_wk_halyard_sled", (-9, 0, 10), sled, name="sled", move="slide", drive="launch", out=[66, 0, 0])
    m.part("vx_wk_halyard_drone", (-9, 0, 12), rider, of="sled", move="still", drone=0)
    # bridge arch astern of the catapult
    m.loft([(-40, 6, 4, 9, 15), (-30, 9, 3, 9, 19), (-22, 8, 3.4, 10, 19), (-17, 5, 8, 13, 17)], N2, top=2.4, bot=2.4)
    m.canopy([(-31, 3.4, 15, 17, 20.6), (-26, 4.8, 14, 17, 22.4), (-20, 4.4, 13, 16, 21), (-15.4, 2.4, 13, 15, 17.4)], AU, bows=(-27, -21), rim=0.8)
    m.anchor("seat", -23, 0)
    m.sheet(m.rect(-38, -33, -1, 3.4), "orange", 1)
    m.fin([(-26, 14), (-38, 26), (-45, 26), (-44, 12)], 11, 0.35, 1.7, N, trim=AU, tw=0.9)
    engine(m, -41, 13, 9, 4.6, 18)
    m.bell(-46, 0, 9, 4.4, 6, band=AU2)
    m.barrel(28, 45, 12.4, 7, 1.0, hot=TG)
    m.anchor("door", -4, -15)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-22, 16, -44)
    cargo(m, [(-20, 9), (-6, 10), (10, 9)])
    return m


def castellan():
    m = Rig(118, 92, 38, 0.54)
    # shield-shaped hull
    body = [(56, 0), (52, 8), (38, 20), (16, 32), (-12, 38), (-34, 34), (-46, 22), (-46, 0)]
    m.prism(body, 3, 14, N, bevel=2.6, under=3.0, trim=AU, tw=1.3)
    for a in (0.75, 0.55):
        d = m.dist([(x * a - 2, y * a) for x, y in body])
        m.cut((d > 0) & (d < 0.6), 1, "dark")
    for x, y in ((40, 9), (34, 15), (27, 20.6), (19, 25.6)):
        m.ink((np.abs(m.x2 - x + (m.a2 - y) * 0.9) < 0.9) & (np.abs(m.a2 - y) < 3.4), AU)
    ports(m, 8.4, 5, -40, 40, (N,), 16)
    # keep: a stepped drum under a dome
    rr = np.hypot(m.X + 4, m.Y)
    m.fill((rr < 26) & (m.Z > 10) & (m.Z < 16), N2)
    m.fill((rr < 26) & (rr > 24.6) & (m.Z > 13) & (m.Z < 17), AU2)
    m.fill((rr < 13.6) & (m.Z > 14) & (m.Z < 24), N)
    an = np.arctan2(m.Y, m.X + 4)
    m.paint((rr > 12) & (rr < 14) & (np.abs(m.Z - 21.6) < 1.1) & (np.mod(an + 0.1, np.pi / 7) > 0.09), "glass", only=(N,))
    m.paint((rr > 12) & (rr < 14) & (np.abs(m.Z - 21.6) < 1.1) & (np.mod(np.floor(an * 5), 4) == 1), "engine_dim", only=("glass",))
    m.fill((rr < 14.4) & (np.abs(m.Z - 23.8) < 0.7), AU)
    m.fill((rr ** 2 + ((m.Z - 24) * 1.35) ** 2 < 12.4 ** 2) & (m.Z > 24), N2)
    m.paint((rr < 12.6) & (m.Z > 24.4) & (np.mod(an + 0.08, np.pi / 4) < 0.16), AU, only=(N2,))
    m.fill((rr < 2.4) & (m.Z > 32) & (m.Z < 35), AU)

    def guns():
        m.fill((rr < 24) & (rr > 15) & (m.Z > 16.6) & (m.Z < 21), N)
        m.fill((rr < 24.6) & (rr > 23) & (m.Z > 18) & (m.Z < 21.6), AU)
        m.fill((rr < 16.4) & (rr > 15) & (m.Z > 18) & (m.Z < 21.6), AU2)
        for k in range(6):
            a = k * np.pi / 3
            c, s = np.cos(a), np.sin(a)
            u, v = (m.X + 4) * c + m.Y * s, -(m.X + 4) * s + m.Y * c
            m.fill((u > 15.6) & (u < 25.6) & (np.abs(v) < 4.4 - np.maximum(u - 21, 0) * 0.3) & (m.Z > 18) & (m.Z < 24.4), W if k % 3 == 0 else G)
            m.fill((u > 17) & (u < 21) & (np.abs(v) < 2) & (m.Z > 23) & (m.Z < 25.4), TG)
            for o in (-1.9, 1.9):
                q = np.hypot(v - o, m.Z - 21.4)
                m.fill((u > 24) & (u < 36) & (q < 0.95), G2)
                m.fill((u > 33.4) & (u < 36.4) & (q < 1.4), AU2)
    m.part("vx_wk_castellan_ring", (-4, 0, 21), guns, move="spin", axis="z", drive="fire", rate=3.4, base=0.08, tips=m.ring(36, 6))
    m.anchor("seat", 8, 0)
    # engines tucked astern, tail bastions
    for y, z in ((12, 9), (27, 9)):
        engine(m, -50, y, z, 6.2 if y == 12 else 5.0, 20)
    m.fin([(-30, 14), (-42, 28), (-50, 28), (-48, 12)], 33, 0.15, 2.0, N, trim=AU, tw=1.0)
    m.sheet(m.rect(-41, -34, 6, 14), "orange", 1)
    m.barrel(40, 57, 10, 9, 1.6, hot=TG)
    m.anchor("door", 6, -35)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-12, 37, -50)
    cargo(m, [(-28, 22), (-8, 26), (14, 22)])
    return m


def consul():
    m = Rig(132, 104, 36, 0.55)
    # a long gold-edged spear
    m.loft([(-44, 7, 4, 10, 17), (-20, 10.6, 2, 9, 19), (8, 10, 2, 9, 18.6), (34, 7, 3, 8.6, 15.4), (54, 3.4, 5, 8.4, 11.6), (65, 0.6, 7.4, 8.4, 9.4)], N, top=2.6, bot=2.4)
    m.paint((np.abs(m.Z - 8.8) < 0.7) & (m.AY < 13) & (m.X > -40), AU, only=(N,))
    m.paint((m.X > 55) & (m.AY < 6), W, only=(N,))
    m.paint((m.Z < 6) & (m.AY < 13), N2, only=(N,))
    # shoulder gauntlets: a big gun each, white cheeks
    m.prism([(30, 9), (24, 19), (4, 24), (-18, 22), (-24, 9)], 4, 14, N2, bevel=1.8, under=1.8, trim=AU, tw=1.1)
    m.prism([(27, 14), (20, 20), (2, 23), (-4, 18), (8, 14)], 13, 17, W, bevel=1.0, trim=AU, tw=0.8)
    m.barrel(18, 50, 18, 9, 2.6, sleeve=AU2, hot=TG)
    for x in (30, 35, 40):
        m.tube((x, 18, 9), (x + 1.4, 18, 9), 3.0, AU)
    # the tail: three vanes a side, folded back like a closed fan
    for i, (a, L) in enumerate(((0.16, 44), (0.38, 48), (0.62, 44))):
        z0 = 9.4 + i * 2.6
        px, py = -16, 9 + i * 1.2

        def vane():
            c, s = np.cos(a), np.sin(a)
            u = -(m.X - px) * c + (m.AY - py) * s
            v = (m.X - px) * s + (m.AY - py) * c
            hw = np.interp(u, [-2, 8, 30, L - 4, L], [2.4, 3.2, 6.4, 5.0, 0.4])
            on = (u > -2) & (u < L)
            m.fill(on & (np.abs(v) < hw) & (np.abs(m.Z - z0) < 0.95), N if i != 1 else N2)
            m.fill(on & (np.abs(v) < hw) & (np.abs(v) > hw - 1.1) & (np.abs(m.Z - z0) < 1.15), AU)
            m.fill(on & (np.abs(v) < 0.8) & (np.abs(m.Z - z0) < 1.5), AU2)
            for q in (0.45, 0.6, 0.75):
                m.fill((np.abs(u - L * q) < 1.0) & (np.abs(v) < hw - 1.6) & (np.abs(m.Z - z0 - 0.6) < 0.8), TG)
        m.pair("vx_wk_consul_vane%d" % i, (px, py, z0), vane, flip=("sweep",), move="turn", axis="z", drive=["charge", "scan"], sweep=round(0.14 + 0.24 * i, 2))
    piv = np.hypot(m.x2 + 16, m.a2 - 10)
    m.sheet((piv < 4) & (m.top() > 15), AU2, 1)
    # tower and bow glass
    tower(m, 6, 18.4, 0.95)
    m.anchor("seat", 6, 0)
    m.canopy([(28, 2.4, 13, 14.6, 16.6), (35, 3.4, 11, 13.6, 17.6), (43, 2.6, 9, 11.6, 14.6), (49, 0.8, 8, 10, 11)], AU, bows=(35,), rim=0.7)
    m.sheet(m.rect(-22, -13, -1, 4), "orange", 1)
    engine(m, -50, 0, 10.6, 6.8, 22)
    engine(m, -36, 17, 6.4, 4.8, 20)
    m.anchor("door", 0, -22)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -4, 0)
    m.nav(-10, 22.4, -52)
    cargo(m, [(-30, 6), (-10, 14), (12, 14)])
    return m


def chamberlain():
    m = Rig(126, 100, 36, 0.55)
    # a broad crescent, open at the bow
    cr = [(20, 13), (30, 24), (26, 32), (8, 36), (-16, 34), (-38, 24), (-46, 10), (-46, 0), (-14, 0), (-8, 9)]
    m.prism(cr, 4, 16, N, bevel=2.2, under=2.4, trim=AU, tw=1.2)
    m.prism([(14, 19), (20, 26), (4, 31), (-16, 29), (-32, 20), (-38, 8), (-38, 0), (-20, 0), (-15, 12)], 15, 19.4, W, bevel=1.2, trim=AU, tw=0.9)
    ports(m, 10, 5, -44, 28, (N,), 12)
    m.paint((np.abs(m.Z - 7) < 0.6) & (m.AY < 20) & (m.X > -14) & (m.X < 20), TG, only=(N,))
    # the dock in its lap: a lit floor and a sick drone on it
    m.prism([(20, 0), (20, 12), (-10, 9), (-15, 0)], 4, 7.4, G2, bevel=0.6)
    m.ink((np.mod(np.floor((m.x2 + m.a2) / 1.7), 4) == 0) & (m.a2 > 6) & (m.a2 < 11) & (m.x2 > -8) & (m.x2 < 19), TG)
    drone(m, 5, 0, 8.4, 20)
    m.fill((np.abs(m.X - 6.4) < 1.4) & (m.AY < 8) & (np.abs(m.Z - 10) < 0.8), P)
    # arms: shoulder on the horn, forearm, three-fingered hand
    sx, sy = 24, 27

    def arm():
        m.fill((np.hypot(m.X - sx, m.AY - sy) < 5.6) & (m.Z > 14) & (m.Z < 21), AU)
        m.fill((np.hypot(m.X - sx, m.AY - sy) < 3) & (m.Z > 20) & (m.Z < 23), G)
        a, b, c = np.array([sx, sy, 17.6]), np.array([43, 29, 17.6]), np.array([53, 16, 14])
        for p, q, r, mat in ((a, b, 3.0, W), (b, c, 2.4, N2)):
            m.tube(tuple(p), tuple(q), r, mat)
            e = p + (q - p) * 0.3
            m.tube(tuple(e), tuple(e + (q - p) * 0.08), r + 0.6, AU)
        m.fill((np.hypot(m.X - 43, m.AY - 29) < 4.2) & (m.Z > 14) & (m.Z < 21), G)
        m.fill((np.hypot(m.X - 43, m.AY - 29) < 2.0) & (m.Z > 20) & (m.Z < 22.4), TG)
        for tip in ((57, 9, 12), (50, 7.6, 12), (60, 14.6, 11)):
            m.tube(tuple(c), tip, 1.3, AU2, r2=0.6)
        m.fill((m.X - 53) ** 2 + (m.AY - 16) ** 2 + (m.Z - 14) ** 2 < 9, G2)
    m.pair("vx_wk_chamberlain_arm", (sx, sy, 17.6), arm, flip=("sweep",), move="turn", axis="z", drive=["tractor", "salvage"], sweep=-0.55)
    tower(m, -24, 19, 1.15)
    m.anchor("seat", -22, 0)
    m.pad(-4, 24, 5, 20.4, N2, AU)
    m.sheet(m.rect(-37, -34, 2, 9), "orange", 1)
    engine(m, -50, 7.6, 10, 6.6, 20)
    engine(m, -44, 22, 9, 4.8, 18)
    m.barrel(24, 40, 34, 9, 1.3, sleeve=AU2, hot=TG)
    m.anchor("door", -4, -35)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 30, 0)
    m.nav(8, 35.6, -52)
    cargo(m, [(-28, 16), (-14, 24), (6, 26)])
    return m


def seneschal():
    m = Rig(152, 92, 46, 0.68)
    # two armoured flanks either side of the revolver
    fl = [(58, 10), (52, 22), (34, 32), (-20, 37), (-46, 33), (-52, 16), (-40, 12), (30, 12)]
    m.prism(fl, 4, 21, N, bevel=2.8, under=3.0, trim=AU, tw=1.5)
    m.prism([(40, 17), (28, 27), (-16, 32), (-38, 29), (-42, 19), (20, 17)], 20, 24.4, N2, bevel=1.4, trim=AU, tw=1.1)
    ports(m, 10, 6, -46, 48, (N,), 14, on=3)
    ports(m, 15.4, 5, -46, 48, (N,), 14)
    for x in (20, 4, -12, -28):
        m.ink((np.abs(m.x2 - x + (m.a2 - 24) * 0.5) < 0.8) & (m.a2 > 19) & (m.a2 < 32), AU)
    # keel and launch trough: a lit channel running out of the bow
    m.prism([(68, 0), (66, 6), (56, 11.6), (-48, 12), (-48, 0)], 1, 9, N2, bevel=1.4, under=1.0, trim=AU2, tw=1.0)
    m.ink((m.a2 > 6.4) & (m.a2 < 7.8) & (m.x2 > 22) & (m.x2 < 60), TG)
    m.ink((m.a2 < 5) & (m.x2 > 24) & (m.x2 < 64) & (np.mod(np.floor((m.x2 + m.a2 * 1.2) / 2.0), 5) == 0), AU)
    zc, R = 21.0, 11.6

    def drum():
        q, a = np.hypot(m.Y, m.Z - zc), np.arctan2(m.Z - zc, m.Y)
        m.fill((m.X > -22) & (m.X < 18) & (q < 14.4), G2)
        for k in range(6):
            y, z = R * np.cos(k * np.pi / 3), zc + R * np.sin(k * np.pi / 3)
            p = np.hypot(m.Y - y, m.Z - z)
            m.fill((m.X > -21) & (m.X < 19) & (p < 6.0), N if k % 2 else W)
            m.fill((m.X > -20) & (m.X < 21) & (p < 4.4), "empty")
            m.fill((m.X > -19) & (m.X < -17) & (p < 5.0), TG)
            # its drone, nose out
            m.fill((m.X > -16) & (m.X < 16) & (p < 3.0), W)
            m.fill((m.X > 15) & (m.X < 21) & (p < 3.0 - (m.X - 15) * 0.36), AU)
            m.fill((m.X > 18.6) & (m.X < 21.4) & (p < 1.2), "helix_glow")
            m.fill((np.abs(m.X - 4) < 9) & (p < 6.4) & (q > R + 3.6), G2)
            m.fill((np.abs(m.X - 4) < 7.6) & (p < 4.6) & (q > R + 1), "empty")
            m.fill((np.abs(m.X - 4) < 7.6) & (p < 3.0), AU if k % 2 else W)
        for x in (-22, -9, 13):
            m.fill((np.abs(m.X - x) < 1.3) & (q < 17.4) & (q > 15), AU)
        m.fill((m.X > 17) & (m.X < 21) & (q < 3.6), AU)
    m.part("vx_wk_seneschal_drum", (-2, 0, zc), drum, move="spin", axis="x", drive="launch", rate=2.6, base=0.05)
    # frames that carry it
    q = np.hypot(m.Y, m.Z - zc)
    m.fill((np.abs(m.X + 26) < 2.6) & (q < 18.4), N2)
    m.fill((np.abs(m.X + 26) < 1.0) & (q < 19.2) & (q > 16), AU)
    m.prism([(-26, 0), (-26, 11), (-40, 13), (-48, 10), (-48, 0)], 8, 32, N, bevel=2.2, trim=AU, tw=1.3)
    tower(m, -38, 32, 1.25)
    m.anchor("seat", -38, 0)
    m.sheet(m.rect(-36, -28, 21, 28), "orange", 1)
    m.pad(22, 23, 4.8, 25.2, N2, AU)
    engine(m, -62, 0, 13, 8.8, 24)
    engine(m, -60, 24, 12, 8.2, 26)
    m.barrel(46, 70, 15, 13, 1.9, sleeve=AU2, hot=TG)
    m.anchor("door", 26, -34)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-20, 36.4, -64)
    cargo(m, [(-32, 24), (-10, 26), (14, 24)])
    return m


def palatine():
    m = Rig(154, 95, 46, 0.7)
    # a long blade of a hull, gold ram at the bow
    m.loft([(-60, 10, 5, 13, 21), (-34, 13, 2, 12, 22), (6, 12.6, 2, 11.6, 22), (38, 9, 3, 11, 19), (62, 4.6, 6, 11, 15.4), (75, 0.8, 9, 11, 12.6)], N, top=2.8, bot=2.4)
    m.paint((m.X > 60) & (m.AY < 7), AU, only=(N,))
    m.paint((np.abs(m.Z - 11.6) < 0.8) & (m.AY < 15) & (m.X > -54), AU, only=(N,))
    m.paint((m.Z < 7) & (m.AY < 15), N2, only=(N,))
    ports(m, 15, 5, -50, 46, (N,), 5)
    for x in (54, 48, 42):
        m.ink((np.abs(m.x2 + m.a2 * 0.9 - x) < 0.8) & (m.a2 < 9), AU)
    # swept keel wings under the halo
    m.prism([(20, 9), (2, 30), (-26, 40), (-40, 40), (-34, 9)], 6, 11, N2, bevel=1.4, under=1.4, trim=AU, tw=1.3)
    for y in (18, 25, 32):
        m.ink((np.abs(m.a2 - y) < 0.9) & (m.x2 > -34) & (m.x2 < 10 - (y - 9) * 0.6), W)
    # citadel
    m.prism([(14, 0), (11, 7), (0, 10.6), (-22, 10.6), (-28, 6), (-28, 0)], 20, 30, N2, bevel=1.6, trim=AU, tw=1.1)
    tower(m, -8, 30, 1.35)
    m.anchor("seat", -8, 0)
    m.sheet(m.rect(-40, -31, -1, 5), "orange", 1)
    cx, zc = -8.0, 25.0
    rr, an = np.hypot(m.X - cx, m.Y), np.arctan2(m.Y, m.X - cx)

    def halo():
        dz = np.abs(m.Z - zc)
        m.fill((rr < 38) & (rr > 30) & (dz < 2.8 - np.maximum(rr - 35.6, 0) * 0.8), N)
        m.fill((rr < 38.6) & (rr > 36.8) & (dz < 1.3), AU)
        m.fill((rr < 30.8) & (rr > 29.2) & (dz < 2.0), AU)
        m.fill((rr < 34.6) & (rr > 33.0) & (m.Z > zc + 2) & (m.Z < zc + 3.4) & (np.mod(np.floor(an * 24 / np.pi), 2) == 0), TG)
        for k in range(8):
            t = k * np.pi / 4 + np.pi / 8
            u, v = (m.X - cx) * np.cos(t) + m.Y * np.sin(t), -(m.X - cx) * np.sin(t) + m.Y * np.cos(t)
            m.fill((u > 28) & (u < 39.4) & (np.abs(v) < 5.0) & (m.Z > zc - 3) & (m.Z < zc + 4.4), W if k % 2 else N2)
            m.fill((u > 29) & (u < 38.4) & (np.abs(v) < 1.0) & (m.Z > zc + 3.6) & (m.Z < zc + 5.6), AU)
            for o in (-2.8, 2.8):     # a pair of guns looking straight out
                p = np.hypot(v - o, m.Z - zc - 1.6)
                m.fill((u > 32) & (u < 45.6) & (p < 1.25), G2)
                m.fill((u > 43.4) & (u < 46) & (p < 1.7), AU2)
    m.part("vx_wk_palatine_halo", (cx, 0, zc), halo, move="spin", axis="z", drive=["fire", "charge"], rate=2.2, base=0.1, tips=m.ring(45.8, 8, np.pi / 8))
    # four grips that hold it without touching
    for a in (np.pi / 4, 3 * np.pi / 4):
        c, s = np.cos(a), np.sin(a)
        m.tube((cx + 9 * c, 9 * s, 24), (cx + 25.6 * c, 25.6 * s, 24), 2.2, G)
        m.tube((cx + 24 * c, 24 * s, 24), (cx + 27.4 * c, 27.4 * s, 24), 4.0, AU2)
        m.tube((cx + 27 * c, 27 * s, 24), (cx + 28 * c, 28 * s, 24), 3.0, TG)
    engine(m, -66, 0, 13, 9.4, 26)
    engine(m, -56, 24, 9, 7.6, 24)
    m.barrel(34, 60, 10.4, 13, 2.0, sleeve=AU2, hot=TG)
    m.anchor("door", 20, -12)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-33, 39.6, -70)
    cargo(m, [(-40, 7), (-20, 20), (24, 7)])
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (halyard, castellan, consul, chamberlain, seneschal, palatine)}
USED = {
    "halyard": (44, dict(dirt=0.8, chips=0.9, rust=0.4)), "castellan": (90, dict(dirt=0.9, chips=1.0, rust=0.5)),
    "consul": (70, dict(dirt=0.8, chips=0.9, rust=0.4)), "chamberlain": (90, dict(dirt=0.9, chips=0.9, rust=0.5)),
    "seneschal": (140, dict(dirt=1.0, chips=1.0, rust=0.6)), "palatine": (130, dict(dirt=0.9, chips=1.0, rust=0.5)),
}
