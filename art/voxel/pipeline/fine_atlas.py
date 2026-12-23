"""Atlas Haulage's wider range in the fine style (fine_works.py): freight green
and cream over dark steel, round and hard-worn, each with one moving piece that
handles its cargo. Units are hull voxels, x forward, port +y.

  drover      S   courier: six canisters on a drum that turns to hand one out
  bullock     M   tug: a cable drum as wide as the hull, and engines to match
  percheron   M   warship: a freighter whose cargo lids slide off its missiles
  dray        L   flatbed: a crane that rolls along the deck
  teamster    L   road train: two wagons that swing behind the tractor
  clydesdale  XL  heavy lifter: four pairs of arms that close round its tanks
"""
import numpy as np

from fine_small import cargo, drum
from fine_works import Rig

G, G2, C, C2 = "atlas_green", "atlas_green2", "atlas_cream", "atlas_cream2"
S, S2, I, I2 = "steel", "steel2", "gunmetal2", "gunmetal"
AM = "lamp_amber"
EDGE = {G2: G, G: "atlas_cream2", I: S2}


def can(m, x0, x1, y, z, r, col, band, end=S2):
    """A round-ended canister lying along x."""
    q = np.hypot(m.Y - y, m.Z - z)
    e = np.maximum(0, np.maximum(x0 + r * 0.5 - m.X, m.X - (x1 - r * 0.5)))
    on = np.hypot(q, e * 1.6) < r
    m.fill(on, col)
    L = x1 - x0
    for t in (0.22, 0.78):
        m.fill((np.abs(m.X - x0 - L * t) < 0.9) & (q < r + 0.5), end)
    m.paint(on & (np.abs(m.X - (x0 + x1) / 2) < L * 0.1), band, only=(col,))
    return on


def engine(m, x, y, z, r, L, col=G):
    """Fat round engine: green cowl, cream band, steel throat."""
    ys = bool(y)
    m.tube((x, y, z), (x + L, y, z), r, col, yside=ys)
    m.tube((x + L, y, z), (x + L + r * 0.7, y, z), r, C, r2=r * 0.62, yside=ys)
    n = x + L + r * 0.7             # a dark intake with a steel fan
    q, t = np.hypot((m.AY if ys else m.Y) - y, m.Z - z), np.arctan2(m.Z - z, (m.AY if ys else m.Y) - y)
    m.fill((m.X > n - 2.4) & (m.X < n + 0.2) & (q < r * 0.5), "dark")
    m.fill((m.X > n - 2.4) & (m.X < n - 1.0) & (q < r * 0.5) & (np.mod(t, np.pi / 3) < 0.45), S)
    m.fill((m.X > n - 2.4) & (m.X < n + 0.4) & (q < r * 0.16), "orange")
    m.tube((x + L * 0.52, y, z), (x + L * 0.72, y, z), r + 0.6, C, yside=ys)
    m.tube((x, y, z), (x + L * 0.14, y, z), r + 0.6, S2, yside=ys)
    m.bell(x - r * 1.05, y, z, r * 0.92, r * 1.2, band="copper")


def cabin(m, st, col=G, roof=C, seat=None, bows=()):
    """Round truck cab: a lofted head with a wraparound screen."""
    m.loft(st["body"], col, top=2.5, bot=2.6)
    m.canopy(st["glass"], C2, bows=bows, rim=0.9)
    m.anchor("seat", *seat)


def bumper(m, x, w, z, r=2.6):
    """Striped fender round the bow."""
    on = (np.abs(m.Z - z) < r) & (m.X > x - 6) & (m.X < x + 1.4)
    m.paint(on, "hazard_k", only=(G, G2, C, C2, I, S2))
    m.paint(on & (np.mod(np.floor((m.AY + m.Z) / 2.2), 2) == 0), "hazard", only=("hazard_k",))


def drover():
    m = Rig(100, 62, 38, 0.5)
    zc = 17.0
    # spine, and two booms that hold the cab to the engines round the drum
    m.fill((m.X > -26) & (m.X < 20) & (np.hypot(m.Y, m.Z - zc) < 3.4), S2)
    m.tube((-32, 19.4, 11), (24, 17.4, 11), 2.7, G2)
    m.tube((-20, 19, 11), (10, 18.2, 11), 3.2, G)
    m.tube((-8, 18.8, 11), (-2, 18.7, 11), 3.7, "hazard")
    m.prism([(27, 0), (27, 17), (18, 20.6), (12, 20.6), (15, 0)], 7, 15, G2, bevel=1.6, under=1.6)
    cabin(m, dict(body=[(14, 11, 6, 15, 26), (21, 13, 3.4, 14, 29), (31, 12.4, 2.4, 13, 27), (40, 9, 3.4, 11, 20), (46, 4.4, 6, 10, 14)],
                  glass=[(24, 7.6, 18, 21.6, 30.4), (30, 9.8, 14, 18.6, 30), (37, 8.4, 11, 14.8, 24), (43, 5, 9, 12, 16.6), (45.4, 2, 9, 11, 13)]), seat=(31, 0), bows=(30, 37))
    m.sheet(m.rect(15.4, 23, -1, 7), C, 1)
    bumper(m, 44, 9, 7.4)
    # stern
    m.loft([(-42, 13, 5, 14, 24), (-36, 17, 3.4, 14, 28), (-24, 16, 3.6, 14, 28), (-20, 12, 6, 15, 25)], G, top=2.8, bot=2.6)
    m.sheet(m.rect(-38, -25, -1, 8), C, 1)
    m.vent(-35, -28, 1.6, 6.4, step=1.0)

    def drumful():
        for k in range(6):
            a = k * np.pi / 3
            can(m, -17, 11, 9.6 * np.cos(a), zc + 9.6 * np.sin(a), 4.7, (C, "orange", C, G, C, S)[k], (G, C, "orange", C, G2, "orange")[k])
        for x in (-14.4, 8.4):
            r = np.hypot(m.Y, m.Z - zc)
            m.fill((np.abs(m.X - x) < 1.2) & (r < 8), I)
            m.fill((np.abs(m.X - x) < 1.2) & (r < 14.4) & (r > 13), I)
    m.part("vx_wk_drover_drum", (-3, 0, zc), drumful, move="spin", axis="x", drive=["tractor", "salvage"], rate=1.6, base=0.03)
    engine(m, -40, 18.6, 11, 6.4, 13)
    m.bell(-47, 0, 13, 5.4, 6, shell=S2, band=C)
    m.fin([(-26, 26), (-36, 35), (-43, 35), (-40, 24)], 9, 0.2, 1.5, G2, trim=C, tw=0.8, tip="orange", tiph=2)
    m.barrel(22, 40, 16.4, 9, 1.2, hot=AM)
    m.anchor("door", 18, -15)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(20, 18, -42)
    cargo(m, [(-14, 6), (-3, 6), (8, 6)])
    return m


def bullock():
    m = Rig(118, 96, 44, 0.6)
    # a deep round tug hull, blunt at the bow
    m.loft([(-40, 20, 5, 13, 22), (-24, 24, 2, 13, 24), (6, 25, 1.4, 13, 25), (28, 22, 2, 13, 25), (42, 16, 3.4, 13, 22), (49, 8, 6.4, 13, 18)], G, top=3.0, bot=2.4)
    m.paint((np.abs(m.Z - 14) < 1.0) & (m.X < 44), C, only=(G,))
    # rubber fender wrapped round the bow, tyre by tyre
    m.loft([(16, 26, 8, 12.4, 17), (32, 23.6, 7.4, 12.4, 17.4), (45, 17, 7, 12.4, 17.8), (52, 9, 7.6, 12.4, 17.2), (54, 4, 9, 12.4, 16)], I, top=2.4, bot=2.4)
    m.paint((m.X > 15) & (m.Z > 7) & (m.Z < 18) & (np.mod(np.floor((m.X * 0.7 - m.AY) / 3.0), 3) == 0), "hazard", only=(I,))
    # tall wheelhouse set forward, searchlights over it
    m.prism([(34, 0), (32, 11), (12, 13), (8, 11), (8, 0)], 22, 29, C, bevel=1.4, trim=C2, tw=0.9)
    m.canopy([(8, 8, 27, 29, 34.6), (14, 10.4, 27, 29, 37.6), (24, 10.4, 26, 29, 37.4), (30, 7.6, 25, 28, 33.6), (33, 3, 25, 27, 30)], G2, bows=(15, 24), rim=0.9)
    m.sheet(m.rect(9.6, 18, -1, 6.6), G, 1)
    m.anchor("seat", 22, 0)
    m.fill((np.abs(m.X - 12) < 1.4) & (np.abs(m.AY - 8.4) < 1.8) & (m.Z > 34) & (m.Z < 39), S2)
    m.fill((m.X > 13) & (m.X < 14.2) & (np.abs(m.AY - 8.4) < 1.4) & (m.Z > 35.4) & (m.Z < 38.4), "lamp_white")
    # the well in the after deck, and the cable drum that fills it
    cx, cz, R = -17.0, 21.0, 12.6
    m.fill((m.X > cx - 14) & (m.X < cx + 14) & (m.AY < 15.4) & (m.Z > 7), "empty")
    m.fill((m.X > cx - 14) & (m.X < cx + 14) & (m.AY < 15.4) & (m.Z > 6) & (m.Z < 7.2), I2)
    m.prism([(cx + 9, 15), (cx + 6, 19.4), (cx - 6, 19.4), (cx - 9, 15)], 12, 27, G2, bevel=1.4, trim=C, tw=0.9)
    m.fill((np.hypot(m.X - cx, m.Z - cz) < 4.6) & (m.AY > 14.6) & (m.AY < 21), S)
    m.fill((np.hypot(m.X - cx, m.Z - cz) < 2.6) & (m.AY > 14.6) & (m.AY < 22), "hazard")

    def reel():
        r, t = np.hypot(m.X - cx, m.Z - cz), np.arctan2(m.Z - cz, m.X - cx)
        m.fill((r < R - 2.4) & (m.AY < 11.4), "copper")
        m.fill((r < R - 1.7) & (m.AY < 11.4) & (np.mod(np.floor(m.Y / 0.9), 2) == 0), S2)
        m.fill((r < R - 1.6) & (m.AY < 11.4) & (np.mod(t, np.pi / 3) < 0.16), "orange")
        cheek = (r < R + 0.6) & (m.AY > 11.4) & (m.AY < 13.8)
        m.fill(cheek, C)
        m.fill(cheek & (r > R - 1.4), "hazard_k")
        m.fill(cheek & (r > R - 1.4) & (np.mod(t, np.pi / 6) < np.pi / 12), "hazard")
        m.fill((r < R - 3) & (r > 5) & (m.AY > 11.4) & (m.AY < 13.9) & (np.mod(t, np.pi / 3) > 0.45), I)
        m.fill((r < 3) & (m.AY < 15), S)
    m.part("vx_wk_bullock_reel", (cx, 0, cz), reel, move="spin", axis="y", drive=["tractor", "salvage"], rate=3.4, base=0.0)
    # fairlead: the cable runs aft over the stern roller
    m.prism([(-30, 0), (-30, 9), (-41, 9), (-41, 0)], 10, 22, G2, bevel=1.4, trim=C, tw=0.9)
    m.fill((np.hypot(m.X + 41, m.Z - 21) < 2.8) & (m.AY < 7.4), S)
    m.fill((np.hypot(m.X + 41, m.Z - 21) < 3.4) & (m.AY > 7) & (m.AY < 9), "hazard")
    # engines as big as the hull would let them
    m.prism([(4, 20), (0, 34), (-26, 34), (-30, 20)], 8, 19, G2, bevel=1.6, under=2.0)
    engine(m, -40, 34, 14, 11.6, 32)
    for x in (-4, -26):
        m.fill((np.abs(m.X - x) < 1.2) & (np.hypot(m.AY - 34, m.Z - 14) < 12.6), I)
    m.barrel(24, 47, 19, 21, 1.6, hot=AM)
    m.anchor("door", 4, -24)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -44, 0)
    m.nav(-2, 44, -46)
    cargo(m, [(4, 8), (4, 16), (28, 8)])
    return m


def percheron():
    m = Rig(140, 92, 42, 0.62)
    # armoured freighter: a long round hull with a ram bow
    m.loft([(-52, 20, 5, 13, 21), (-40, 27, 2.4, 13, 23), (0, 29, 1.6, 13, 24), (28, 26, 2, 13, 24), (46, 18, 3, 12, 21), (60, 8, 5, 11, 16), (66, 3, 7.4, 10.6, 13)], G, top=3.4, bot=2.4)
    m.paint((m.Z < 9) & (m.AY > 8), G2, only=(G,))
    # belt of armour along the waterline, lapping over the bow
    m.loft([(-46, 25, 9, 13.4, 18), (-20, 32, 8, 13.4, 18.6), (18, 31.4, 8, 13.4, 18.6), (40, 23.6, 8, 13, 18), (58, 12.4, 7.4, 12, 16.4), (69, 2.6, 8.6, 11.4, 13.6)], C, top=3.2, bot=3.2)
    m.paint((m.Z > 7) & (m.Z < 19) & (m.AY > 6) & (np.mod(m.X + 60, 14) < 0.8), I, only=(C,))
    m.paint((m.Z < 10.4) & (m.AY > 6), C2, only=(C,))
    m.fill((m.X > 60) & (np.abs(m.Z - 11.6) < 2.6) & (m.g != 0), S)
    # four cells let into the back, two rounds deep, missiles in each
    cells = (24, 6, -12, -30)
    for i, x in enumerate(cells):
        well = (np.abs(m.X - x) < 7.4) & (m.AY > 3) & (m.AY < 19) & (m.Z > 13)
        m.fill(well & (m.g != 0), "empty")
        m.fill((np.abs(m.X - x) < 7.4) & (m.AY > 3) & (m.AY < 19) & (m.Z > 12) & (m.Z < 13.4), "war_red2")
        for dx in (-3.6, 3.6):
            for y in (7, 14.6):
                q = np.hypot(m.X - x - dx, m.AY - y)
                m.fill((q < 3.1) & (m.Z > 13) & (m.Z < 18), I2)
                m.fill((q < 2.3) & (m.Z > 13) & (m.Z < 20.4 - q * 0.9), "war_red")
                m.fill((q < 0.9) & (m.Z > 18) & (m.Z < 21), "lamp_white")

    def lids():
        for x in cells:
            on = (np.abs(m.X - x) < 8.2) & (m.AY > 0.7) & (m.AY < 20)
            top = 26.4 - np.maximum(0, m.AY - 13) ** 1.6 * 0.18
            m.fill(on & (m.Z > top - 3.0) & (m.Z < top), C if x in (24, -12) else G)
            m.fill(on & (m.Z > top - 0.7) & (m.Z < top) & ((np.abs(np.abs(m.X - x) - 7.4) < 0.8) | (m.AY < 1.8) | (m.AY > 19)), C2 if x in (24, -12) else G2)
            for q in (-3.6, 0, 3.6):
                m.fill(on & (np.abs(m.X - x - q) < 0.8) & (m.Z > top - 1) & (m.Z < top + 0.6) & (m.AY > 4) & (m.AY < 16.6), S2)
            m.fill(on & (np.abs(m.X - x) < 5) & (m.AY > 17) & (m.AY < 18.4) & (m.Z > top - 1) & (m.Z < top + 0.5), "hazard")
    m.pair("vx_wk_percheron_lids", (-3, 10, 24), lids, flip=("out",), move="slide", drive=["missile", "charge"], out=[0, -22, -4])
    # keel plate between the lids, turret forward, bridge aft
    m.prism([(46, 0), (43, 9), (35, 12), (34, 0)], 20, 27, G2, bevel=1.4, trim=C, tw=0.9)
    m.pad(39.6, 0, 6.4, 27.6, S2, C)
    m.prism([(-39, 0), (-39, 11), (-43, 15), (-53, 13), (-53, 0)], 19, 29, G2, bevel=1.6, trim=C, tw=0.9)
    m.canopy([(-52, 7, 27, 29, 33), (-48, 10, 27, 29, 36), (-41, 9.4, 26, 29, 35), (-38, 5, 26, 28, 31.6)], C2, bows=(-47, -42), rim=0.9)
    m.anchor("seat", -45, 0)
    engine(m, -56, 12, 12, 8.4, 15)
    engine(m, -52, 31, 13, 8.0, 20)
    m.barrel(30, 63, 22.4, 17, 2.4, hot=AM)
    m.anchor("door", 32, -25)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(20, 30, -56)
    cargo(m, [(24, 10), (6, 10), (-12, 10)])
    return m


def box(m, x0, x1, y0, y1, z0, z1, col, rib):
    """Freight box with rounded corners and ribs, on one side."""
    e = 1.4
    dx = np.maximum(0, np.maximum(x0 + e - m.X, m.X - x1 + e))
    dy = np.maximum(0, np.maximum(y0 + e - m.Y, m.Y - y1 + e))
    dz = np.maximum(0, np.maximum(z0 + e - m.Z, m.Z - z1 + e))
    on = np.sqrt(dx ** 2 + dy ** 2 + dz ** 2) < e
    m.fill(on, col)
    m.paint(on & (np.mod(m.X - x0, 3.2) < 0.9) & (m.X > x0 + 2) & (m.X < x1 - 2), rib, only=(col,))
    return on


def dray():
    m = Rig(170, 96, 58, 0.8)
    # low flatbed, round at both ends
    m.loft([(-64, 26, 4, 9, 14), (-50, 34, 2, 9, 14), (36, 34, 2, 9, 14), (54, 27, 3, 9, 14.6), (70, 14, 4.6, 9, 13.6), (77, 5, 6.4, 9, 12)], G2, top=4.0, bot=2.4)
    m.paint((np.abs(m.Z - 10) < 1.0) & (m.AY > 6), C, only=(G2,))
    m.ink(m.rect(-46, 36, 28.4, 31.6), S2)
    m.ink(m.rect(-46, 36, 29.6, 30.4), S)
    # the load: boxes, drums and a long pipe rack
    T = ((C, C2), ("orange", "hazard_k"), (G, G2), (S, S2))
    rng = np.random.default_rng(4)
    for i, x in enumerate((-45, -27, -9, 9)):
        for s in (1, -1):
            k = int(rng.integers(4))
            y0, y1 = (1, 13) if s > 0 else (-13, -1)
            box(m, x, x + 17, y0, y1, 13, 26, *T[k])
            if (i + (s > 0)) % 2:
                box(m, x, x + 17, y0, y1, 26.2, 36, *T[(k + 1) % 4])
            y0, y1 = (13.8, 26) if s > 0 else (-26, -13.8)
            if i % 3 == 1:
                for q in (3.4, 12.4):
                    can(m, x, x + 17, s * (13.4 + q), 18.4, 4.6, C, "orange")
            else:
                box(m, x, x + 17, y0, y1, 13, 24, *T[(k + 2) % 4])
    # head: a wide round cab on the bow
    m.loft([(34, 18, 8, 15, 27), (44, 21, 6, 15, 31), (56, 19, 5, 14, 28), (67, 12, 5.4, 12, 20), (73, 5, 7, 11, 14.6)], G, top=2.6, bot=2.6)
    m.sheet(m.dist([(50, 0), (50, 10), (44, 14), (36, 12.4), (36, 0)]), C, 1, trim=C2, tw=1.0)
    m.vent(38, 46, 2, 9, step=1.4)
    m.canopy([(50, 12, 20, 24, 32), (56, 15.6, 17, 21, 31), (63, 13, 13, 17, 25), (69, 8, 11, 13.6, 18), (72.4, 3.4, 9, 12, 14.4)], C2, bows=(56, 63), rim=1.0)
    m.anchor("seat", 58, 0)
    bumper(m, 73, 12, 7.0)

    def gantry():
        x = -20.0
        # legs on the rails, a bow over the load, the trolley and its box
        m.fill((np.abs(m.X - x) < 6.4) & (np.abs(m.AY - 30) < 2.4) & (m.Z > 14) & (m.Z < 19), I)
        for q in (-5, 5):
            m.fill((np.abs(m.X - x - q) < 1.5) & (np.abs(m.AY - 30) < 1.9) & (m.Z > 18) & (m.Z < 46), "hazard")
        e = (m.AY / 32.5) ** 4 + (np.maximum(m.Z - 34, 0) / 16.5) ** 3
        m.fill((np.abs(np.abs(m.X - x) - 5) < 1.7) & (e < 1) & (m.Z > 42.4), "hazard")
        m.fill((np.abs(np.abs(m.X - x) - 5) < 1.8) & (m.Z > 42) & (e < 1.02) & (np.mod(np.floor(m.AY / 3), 2) == 0), "hazard_k")
        m.fill((np.abs(m.X - x) < 7.6) & (np.abs(m.Y - 7) < 6) & (m.Z > 48) & (m.Z < 53.4), C)
        m.fill((np.abs(m.X - x) < 5) & (np.abs(m.Y - 7) < 3.6) & (m.Z >= 53.4) & (m.Z < 55), I)
        for a in (-4, 4):
            m.fill((np.abs(m.X - x - a) < 0.7) & (np.abs(m.Y - 7) < 0.7) & (m.Z > 39) & (m.Z < 48), S)
        m.fill((np.abs(m.X - x) < 6) & (np.abs(m.AY - 31.6) < 1.4) & (np.abs(m.Z - 27) < 1.6), AM)
    m.part("vx_wk_dray_gantry", (-20, 0, 30), gantry, move="slide", drive=["tractor", "salvage"], out=[69, 0, 0])
    engine(m, -66, 12, 11, 8.6, 18)
    engine(m, -62, 32, 11, 8.6, 20)
    m.prism([(-46, 0), (-46, 25), (-60, 22), (-62, 0)], 12, 22, G, bevel=2.0, trim=C, tw=1.0)
    m.sheet(m.rect(-58, -49, 3, 14), "orange", 1)
    m.pad(-54, 0, 6.4, 25.0, S2, C)
    m.barrel(46, 74, 21.4, 12, 2.0, hot=AM)
    m.anchor("door", 40, -26)
    m.edges({G2: G}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(30, 33, -66)
    cargo(m, [(-36, 14), (-18, 14), (0, 14)])
    m.resize(0.9)
    return m


def wagon(m, x0, x1, w, a, b):
    """One wagon of the train: a round tank car on a dark bogie."""
    m.loft([(x0, w * 0.6, 4, 8, 12), (x0 + 5, w * 0.86, 2, 8, 13), (x1 - 5, w * 0.86, 2, 8, 13), (x1, w * 0.6, 4, 8, 12)], I, top=3, bot=2.4)
    m.paint((np.abs(m.Z - 7) < 0.8) & (m.X > x0) & (m.X < x1) & (np.mod(np.floor(m.X / 2), 4) == 0), AM, only=(I,))
    L = (x1 - x0) / 2
    for k, (c, d) in enumerate((a, b)):
        drum(m, x0 + 1 + k * L, x0 + L - 0.4 + k * L, w, 7, 18, 31, c, d, S2)
    for x in (x0 + 1, (x0 + x1) / 2, x1 - 1):
        e = (m.AY / (w + 1.4)) ** 2.5 + (np.maximum(m.Z - 14, 0) / 18.6) ** 2.5
        m.fill((np.abs(m.X - x) < 1.4) & (e < 1) & (e > 0.72) & (m.Z > 11), S2)
        m.ink((np.abs(m.x2 - x) < 1.4) & (np.abs(m.a2 - w * 0.6) < 2.2), "hazard")
    m.ink((np.abs(m.a2) < 1.4) & (m.x2 > x0 + 3) & (m.x2 < x1 - 3), S)


def teamster():
    m = Rig(190, 92, 46, 0.78)
    # tractor: a long-nosed cab between two great engines
    m.loft([(20, 15, 4, 13, 24), (32, 19, 2, 13, 30), (48, 19, 1.6, 13, 31), (62, 16, 2, 12, 25), (78, 12, 3, 11, 20), (87, 7, 5, 10, 15), (91, 2.6, 7, 10, 12)], G, top=2.6, bot=2.6)
    m.paint((np.abs(m.Z - 13) < 0.9) & (m.X > 24), C, only=(G,))
    m.sheet(m.dist([(42, 0), (42, 9), (37, 13), (26, 11), (26, 0)]), C, 1, trim=C2, tw=1.0)
    m.vent(28, 36, 2, 8, step=1.4)
    m.canopy([(43, 11, 24, 26, 35.4), (49, 14, 20, 24, 36), (57, 12.4, 17, 21, 31), (64, 7.4, 15, 18, 25), (67, 3, 14, 17, 20)], C2, bows=(49, 57), rim=1.0)
    m.anchor("seat", 52, 0)
    r = m.rect(69, 83, -1, 5)
    m.cut(r, 2, "dark")
    m.sheet(r & (np.mod(np.floor(m.x2 / 1.6), 2) == 0), S, 2)
    bumper(m, 88, 9, 6.4)
    m.prism([(56, 14), (50, 36), (24, 38), (18, 14)], 9, 19, G2, bevel=1.8, under=2.4, trim=C, tw=1.0)
    engine(m, 12, 35, 15, 11.6, 38)
    for x in (24, 40):
        m.fill((np.abs(m.X - x) < 1.4) & (np.hypot(m.AY - 35, m.Z - 15) < 12.8), I)
    for s in (0,):
        m.tube((27, 12.6, 20), (25, 13.4, 40), 2.0, S)
        m.tube((26, 13, 27), (25.4, 13.3, 36), 2.8, S2)
    # couplings
    m.fill((np.hypot(m.X - 16, m.Y) < 5) & (m.Z > 6) & (m.Z < 13), S)

    def first():
        m.tube((8, 0, 9), (17, 0, 9), 2.4, S2, yside=False)
        m.fill((np.hypot(m.X - 16, m.Y) < 3.4) & (m.Z > 12) & (m.Z < 15), "hazard")
        wagon(m, -36, 9, 15.4, (C, C2), (G, G2))
        m.fill((np.hypot(m.X + 40, m.Y) < 4.6) & (m.Z > 6) & (m.Z < 12), S)
        m.tube((-40, 0, 9), (-34, 0, 9), 2.4, S2, yside=False)

    def second():
        m.tube((-50, 0, 9), (-40, 0, 9), 2.4, S2, yside=False)
        m.fill((np.hypot(m.X + 40, m.Y) < 3.2) & (m.Z > 12) & (m.Z < 15), "hazard")
        wagon(m, -89, -47, 14.6, ("orange", "hazard_k"), (C, C2))
        m.fill((m.X < -88) & (m.X > -91) & (np.abs(m.AY - 7) < 2) & (np.abs(m.Z - 9) < 1.6), "lamp_red")
    m.part("vx_wk_teamster_wagon", (16, 0, 10), first, move="turn", axis="z", drive=["steer"], sweep=0.2, name="first")
    m.part("vx_wk_teamster_tail", (-40, 0, 10), second, move="turn", axis="z", drive=["steer"], sweep=0.24, on="first")
    m.barrel(56, 86, 17.6, 14, 1.9, hot=AM)
    m.anchor("door", 30, -17)
    m.edges({G2: G}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(38, 46, 14)
    cargo(m, [(-6, 6), (-26, 6), (-60, 6)])
    m.resize(0.79)
    return m


def clydesdale():
    m = Rig(208, 124, 60, 0.98)
    zc = 26.0
    # a great spine from the bridge to the engines
    m.prism([(64, 0), (64, 9), (-64, 9), (-64, 0)], 16, 40, G2, bevel=2.4, under=2.4, trim=C, tw=1.4)
    m.ink(m.rect(-60, 60, -1, 3), S2)
    m.ink(m.rect(-60, 60, -1, 3) & (np.mod(np.floor(m.x2 / 2.6), 3) == 0), I)
    m.ink(m.rect(-60, 60, 4.6, 5.8), AM)
    # four tanks down each side
    X = (45, 15, -15, -45)
    cols = ((C, C2, "orange"), (G, G2, C), (C, C2, "orange"), (S, S2, G))
    for k, x in enumerate(X):
        a, b, c = cols[k]
        r = np.sqrt(((m.X - x) / 13.4) ** 2 + ((m.AY - 27) / 17) ** 2 + ((m.Z - zc) / 17) ** 2)
        on = (r < 1) | ((np.abs(m.X - x) < 7) & (np.hypot(m.AY - 27, m.Z - zc) < 16.6))
        m.fill(on, a)
        m.paint(on & (np.abs(m.X - x) < 1.6), c, only=(a,))
        m.paint(on & (m.Z < zc - 5), b, only=(a,))
        d = np.hypot(m.x2 - x, m.a2 - 27)
        m.sheet(np.where(d < 4.6, 4.6 - d, -1.0), S2, 1, trim=S, tw=1.2)
        # cradle under it
        m.fill((np.abs(m.X - x) < 5) & (m.AY > 6) & (m.AY < 30) & (m.Z > 6) & (m.Z < 13), I)

    def arms():
        """Bowed ribs hinged on the spine, a pad on the end of each."""
        for x in X:
            q = np.hypot((m.AY - 27) / 1.12, m.Z - zc)
            t = np.arctan2(m.Z - zc, (m.AY - 27) / 1.12)
            for dx in (-7.6, 7.6):
                rib = (np.abs(m.X - x - dx) < 2.2) & (q > 17.2) & (q < 21.4) & (t < 2.5) & (t > -0.62) & (m.AY > 8)
                m.fill(rib, G)
                m.fill(rib & (q > 20.2), C)
                m.fill(rib & (np.abs(t - 0.75) < 0.12), "hazard")
            m.fill((np.abs(m.X - x) < 10.6) & (q > 16.8) & (q < 21) & (t < -0.36) & (t > -0.66), "hazard_k")
            m.fill((np.abs(m.X - x) < 10.6) & (q > 16.8) & (q < 21) & (t < -0.36) & (t > -0.66) & (np.mod(np.floor((m.X + m.Z) / 2.6), 2) == 0), "hazard")
            m.fill((np.abs(m.X - x) < 9.8) & (np.hypot(m.AY - 9.6, m.Z - 41.6) < 2.8), S)
    m.pair("vx_wk_clydesdale_arms", (0, 9.6, 41.6), arms, flip=("sweep",), move="turn", axis="x", drive=["tractor", "salvage"], sweep=-0.5, side=True)
    # hammerhead bridge
    m.loft([(58, 26, 8, 22, 36), (68, 36, 6, 22, 38), (80, 34, 6, 21, 36), (91, 24, 8, 19, 30), (99, 11, 12, 18, 24)], G, top=3.0, bot=2.6)
    m.paint((np.abs(m.Z - 21) < 1.2) & (m.X > 56), C, only=(G,))
    m.sheet(m.dist([(78, 0), (78, 20), (72, 27), (62, 22), (62, 0)]), C, 1, trim=C2, tw=1.6)
    m.vent(64, 70, 14, 22, step=1.8)
    m.canopy([(70, 13, 34, 37, 45), (78, 17, 32, 35, 47.6), (87, 14, 27, 31, 41), (94, 8, 22, 26, 32), (97, 3, 20, 23, 26)], C2, bows=(78, 87), rim=1.2)
    m.anchor("seat", 80, 0)
    m.paint((np.abs(m.Z - 26) < 1.4) & (m.X > 64) & (m.AY > 24) & (np.mod(np.floor(m.X / 2), 3) < 2), "glass", only=(G,))
    bumper(m, 97, 12, 13, 3.0)
    # engine block
    m.loft([(-92, 34, 8, 22, 36), (-82, 42, 4, 22, 41), (-70, 42, 4, 22, 41), (-62, 26, 8, 22, 38)], G, top=3.2, bot=3.0)
    m.sheet(m.dist([(-66, 0), (-66, 22), (-84, 26), (-84, 0)]), C, 1, trim=C2, tw=1.6)
    m.vent(-80, -70, 12, 20, step=1.8)
    m.sheet(m.rect(-80, -70, 24, 32), "orange", 1)
    engine(m, -91, 34, 22, 13, 14)
    m.bell(-99, 0, 22, 9.6, 11, shell=S2, band=C)
    m.bell(-97, 15, 12, 5.6, 8, shell=S2, band=C)
    m.pad(-75, 0, 8.4, 45, S2, C)
    m.barrel(72, 96, 33, 20, 2.4, hot=AM)
    m.anchor("door", 62, -27)
    m.edges({G2: G}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(74, 36, -92)
    cargo(m, [(45, 20), (15, 20), (-15, 20)])
    m.resize(0.69)
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (drover, bullock, percheron, dray, teamster, clydesdale)}
# paint colour and wear for lived_in.finish
USED = {
    "drover": (51, dict(dirt=1.0, chips=0.9)), "bullock": (52, dict(dirt=1.1, chips=1.0)), "percheron": (53, dict(dirt=0.9, chips=0.9)),
    "dray": (54, dict(dirt=1.0, chips=0.9)), "teamster": (55, dict(dirt=1.0, chips=0.9)), "clydesdale": (56, dict(dirt=0.9, chips=0.8)),
}
