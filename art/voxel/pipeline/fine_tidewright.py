"""Tidewright Yards' wider range in the fine style (fine_works.py): salvage and
harbour craft in teal and copper over dark iron, round as pebbles, each with
one moving piece. Units are hull voxels, x forward, port +y.

  limpet    S  wrecker: a domed shell with a ring of cutters running round it
  cuttle    S  courier: a soft long hull between two fins that ripple as it flies
  trawler   M  salvager: two booms that swing out with magnets on their ends
  floe      M  warship: an icebreaker built round one harpoon gun
  dredger   L  scrapper: a crane that turns its claw to the wreck
  capstan   L  hauler: a horseshoe hull round one great winch
"""
import numpy as np

from fine_atlas import can
from fine_small import cargo
from fine_works import Rig
from fine_yards import ball

T, T2, C, V, O = "teal2", "teal", "copper", "ivory", "ochre"
K, K2, S, S2, B, AM = "gunmetal2", "gunmetal", "steel", "steel2", "bare_metal", "lamp_amber"
EDGE = {T2: T, K: S2}


def hull(m, st, belt, top=2.2, bot=2.2, hoops=(), y=0.0):
    """Round teal hull with a copper line and hoops, iron below."""
    on = m.loft(st, T, yc=y, top=top, bot=bot)
    m.paint(on & (m.Z < belt - 3), T2, only=(T,))
    m.paint(on & (np.abs(m.Z - belt) < 0.9), C, only=(T, T2))
    for x in hoops:
        m.paint(on & (np.abs(m.X - x) < 0.9), C, only=(T, T2))
    return on


def rivets(m, mask, every=4.0):
    m.ink(mask & (np.mod(m.x2, every) < m.f) & (np.mod(m.a2, every) < m.f), B)


def house(m, x, z, r, y=0.0):
    """Tidewright's round pilothouse: ivory ball, glass front, copper brim."""
    ball(m, x, y, z, r, V, yside=False)
    q = (m.X - x) ** 2 + (m.Y - y) ** 2 + (m.Z - z) ** 2 <= r * r
    m.paint(q & (m.Z > z - r * 0.3) & (m.X > x - r * 0.25), "glass")
    m.paint(q & (m.Z > z + r * 0.62), V)
    m.paint(q & (np.abs(m.Z - z - r * 0.62) < 0.7), C)
    m.paint(q & (np.abs(np.abs(m.Y - y) - r * 0.45) < 0.55) & (m.X > x - r * 0.25) & (m.Z < z + r * 0.6), "brass")
    m.paint(q & (m.X > x + r * 0.2) & (m.Y - y > -r * 0.2) & (m.Y - y < r * 0.24) & (m.Z > z) & (m.Z < z + r * 0.4), "engine_dim")
    m.paint(q & (m.Z < z - r * 0.3) & (m.Z > z - r * 0.3 - 1.4), C)
    m.anchor("seat", x, y)


def tyre(m, x, y, z, r):
    """A fender hung on the side."""
    q = np.hypot(m.X - x, m.Z - z)
    m.fill((q < r) & (q > r * 0.45) & (np.abs(m.AY - y) < 1.5), "dark")
    m.fill((q < r * 0.45) & (np.abs(m.AY - y) < 0.7), K)


def limpet():
    m = Rig(86, 78, 38, 0.48)
    q = np.hypot(m.X, m.Y)
    t = np.arctan2(m.Y, m.X)
    # skirt, then the shell: ridges from the crown to the brim
    # (cut back underneath: the ring is drawn under the shell in flight)
    m.fill((q < 27 - np.maximum(0, 10.4 - m.Z) * 1.1) & (m.Z > 3) & (m.Z < 10.6), K)
    dome = (q / 29.0) ** 2 + (np.maximum(m.Z - 8, 0) / 21.0) ** 2
    ridge = np.mod(t / (2 * np.pi) * 14 + 0.25, 1.0)
    m.fill((dome < 1) & (m.Z >= 10.4), T)
    m.paint((dome < 1) & (m.Z >= 10.4) & (ridge < 0.24) & (q > 11), T2, only=(T,))
    m.paint((dome < 1) & (m.Z >= 10.4) & (np.abs(ridge - 0.62) < 0.05) & (q > 11), C, only=(T,))
    for z in (14.5, 21.4):
        m.paint((dome < 1) & (np.abs(m.Z - z) < 0.6), C, only=(T, T2))
    house(m, 5, 26, 9.4)

    def cutters():
        a = np.mod(t / (2 * np.pi) * 6, 1.0)
        ring = (q > 28) & (q < 34.4)
        m.fill(ring & (np.abs(m.Z - 8.4) < 2.6), O)
        m.fill(ring & (np.abs(m.Z - 8.4) < 2.7) & (np.mod(t / (2 * np.pi) * 36, 1.0) < 0.42) & (q > 30.4), K)
        m.fill(ring & (q > 33.4) & (np.abs(m.Z - 8.4) < 1.0), C)
        for k in range(6):
            b = k * np.pi / 3 + np.pi / 6
            x, y = 34.4 * np.cos(b), 34.4 * np.sin(b)
            r = np.hypot(m.X - x, m.Y - y)
            m.fill((r < 3.6) & (np.abs(m.Z - 8.4) < 3.6), S2)
            m.fill((r < 2.6) & (m.Z > 8) & (m.Z < 13), K)
            m.fill((r < 1.7) & (m.Z > 11) & (m.Z < 13.6), "engine")
    m.part("vx_wk_limpet_ring", (0, 0, 8.4), cutters, move="spin", axis="z", drive=["salvage"], rate=4.0, base=0.03, under=True)
    # two stubby engines out of the back
    m.tube((-39, 9, 14), (-20, 9, 16), 5.6, T2)
    m.tube((-33, 9, 14.4), (-30, 9, 14.8), 6.2, C)
    m.bell(-43, 9, 14, 5.4, 6, shell=C)
    m.sheet(m.rect(-19, -13, -1, 5), "orange", 1)
    m.barrel(18, 41, 13, 13.4, 1.2, hot=AM)
    m.anchor("door", -4, -28)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 30, 0)
    m.nav(-6, 25, -30)
    cargo(m, [(-14, 8), (-6, 14), (4, 16)])
    return m


def cuttle():
    m = Rig(104, 72, 32, 0.5)

    def fin():
        pts = [(26, 9), (20, 20), (6, 28), (-14, 31), (-32, 27), (-42, 16), (-38, 8)]
        d = m.dist(pts)
        z = 12.0 + 0.9 * np.sin(m.X * 0.32)
        on = (d > 0)[:, :, None] & (np.abs(m.Z - z) < 1.25)
        m.fill(on, T2)
        spine = np.mod(m.X * 0.9 + m.AY * 0.55, 7.0) < 1.3
        m.fill(on & spine, C)
        m.fill(on & (d < 2.0)[:, :, None], "engine_dim")
        m.fill(on & (d < 0.9)[:, :, None], "engine")
    m.pair("vx_wk_cuttle_fin", (-8, 9, 12), fin, flip=("amp", "sweep"), move="turn", axis="x", drive=["thrust", "boost"], sweep=-0.1, amp=0.34, wave=5.0, side=True)
    # soft long body: broad behind the eyes, tapering to a tail
    hull(m, [(-46, 5, 8, 12, 17), (-34, 9.6, 5, 12, 21), (-10, 12.4, 3, 12, 24), (12, 13, 2.6, 12, 25), (28, 11, 3.6, 12, 23), (40, 7.6, 5.4, 11.6, 19), (48, 3, 8, 11.4, 14.4)], 11.0)
    w = np.sin(m.x2 * 0.5 + np.sin(m.a2 * 0.55) * 1.9)
    m.ink((w > 0.62) & (m.x2 < 8) & (m.a2 > 2.4), T2, only=(T,))
    m.sheet(m.rect(-34, 6, -1, 1.7), C, 1)
    # big side eyes for windows, a visor between them
    for s in (1, -1):
        ball(m, 24, 9.4 * s, 15.6, 5.4, V, yside=False)
        e = (m.X - 24) ** 2 + (m.Y - 9.4 * s) ** 2 + (m.Z - 15.6) ** 2
        m.paint((e < 30) & (np.hypot(m.X - 25.4, m.Z - 16.4) < 3.9) & (m.AY > 9.4), "glass")
        m.paint((e < 30) & (np.hypot(m.X - 25.4, m.Z - 16.4) < 1.4) & (m.AY > 9.4), "engine")
    m.canopy([(12, 6, 20, 23, 27), (18, 7.4, 19, 22, 28.6), (26, 6.4, 17, 20, 26.4), (33, 3.4, 15, 18, 21.6)], C, bows=(18, 26), rim=0.8)
    m.anchor("seat", 21, 0)
    # lamps under the chin, engines tucked beside the tail
    m.fill((np.hypot(m.AY - 3, m.Z - 11) < 1.5) & (m.X > 43) & (m.X < 48.6), "lamp_white")
    m.tube((-42, 6.4, 13), (-26, 7.4, 13), 4.4, T2)
    m.tube((-38, 6.4, 13), (-36, 6.5, 13), 5.0, C)
    m.bell(-47, 6.4, 13, 4.4, 5.4, shell=C)
    m.barrel(14, 44, 13.6, 8, 1.1, hot=AM)
    m.tube((8, 12, 8), (18, 13.6, 8), 1.7, T2)
    m.anchor("door", 4, -13)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(6, 12, -44)
    cargo(m, [(-24, 5), (-12, 6), (0, 6)])
    return m


def trawler():
    m = Rig(128, 96, 54, 0.68)
    hull(m, [(-50, 14, 6, 14, 22), (-38, 20, 3, 14, 24), (-12, 23, 1.4, 14, 24), (14, 22, 1.4, 14, 25), (34, 17, 2.6, 14, 28), (48, 9.6, 5, 14, 30), (57, 3, 9, 15, 28)], 14, top=3.4, hoops=(-30, -4, 22))
    for x in (-34, -20, -6, 8):
        tyre(m, x, 22.6 if x > -30 else 20.6, 9, 4.2)
    house(m, 24, 30, 11)
    m.fill((np.hypot(m.X - 24, m.Y) < 12.6) & (m.Z > 21) & (m.Z < 25.6), T2)
    m.fill((np.hypot(m.X - 24, m.Y) < 13.2) & (m.Z > 23.6) & (m.Z < 24.8), C)
    # the hold: an open well of scrap
    r = m.rect(-34, -4, -1, 12)
    m.cut(r, 8, "dark")
    rng = np.random.default_rng(5)
    L = rng.random((m.sx // 5 + 2, m.sy // 5 + 2)).repeat(5, 0).repeat(5, 1)[: m.sx, : m.sy]
    m.fill(m.rect(-33, -5, -1, 11)[:, :, None] & (m.Z < (20 + L * 5)[:, :, None]) & (m.Z > 16), S2)
    for lo, mt in ((0.8, "rust"), (0.6, C), (0.42, S), (0.3, "olive")):
        m.ink(m.rect(-33, -5, -1, 11) & (L > lo) & (L < lo + 0.2), mt)
    m.ink((m.dist([(-2, 0), (-2, 14), (-36, 14), (-36, 0)]) > 0) & ~r, "hazard")
    m.ink((m.dist([(-2, 0), (-2, 14), (-36, 14), (-36, 0)]) > 0) & ~r & (np.mod(np.floor((m.x2 + m.a2) / 2), 2) == 0), "hazard_k")
    # posts the booms are hinged on
    m.fill((np.hypot(m.X - 6, m.AY - 16.4) < 3.6) & (m.Z > 20) & (m.Z < 29), K)
    m.tube((6, 16.4, 25.6), (6, 16.4, 27.4), 4.2, C)

    def boom():
        # laid back and up over the hold when they are not at work
        m.tube((6, 16.4, 28), (-14, 20, 45), 2.0, O)
        m.tube((-14, 20, 45), (-33, 22, 49), 1.6, O)
        m.tube((6, 16.4, 28), (-10, 18.4, 36), 1.0, S)
        for q in (0.2, 0.45, 0.7):
            m.tube((6 - 20 * q, 16.4 + 3.6 * q, 28 + 17 * q), (4.6 - 20 * q, 16.7 + 3.6 * q, 29.2 + 17 * q), 2.5, "hazard_k")
        ball(m, -14, 20, 45, 2.9, K)
        ball(m, 6, 16.4, 28, 4.0, K)
        # the magnet
        m.tube((-32, 22, 49), (-32, 22, 43), 0.8, S)
        d = np.hypot(m.X + 32, m.AY - 22)
        m.fill((d < 6.4) & (m.Z > 37) & (m.Z < 43), "war_red2")
        m.fill((d < 6.6) & (m.Z > 36) & (m.Z < 38.4), S)
        m.fill((d < 6.8) & (np.abs(m.Z - 41.4) < 0.8), C)
    m.pair("vx_wk_trawler_boom", (6, 16.4, 27), boom, flip=("sweep",), move="turn", axis="z", drive=["salvage", "tractor"], sweep=1.15, side=True)
    # stern: a gallows and three bells
    m.prism([(-40, 0), (-40, 17), (-50, 15), (-50, 0)], 20, 29, T2, bevel=1.6, trim=C, tw=1.0)
    m.sheet(m.rect(-49, -42, 2, 11), "orange", 1)
    m.bell(-57, 0, 14, 7.4, 9, shell=C)
    m.tube((-52, 18, 13), (-34, 20, 13), 6.6, T2)
    m.tube((-44, 19, 13), (-41, 19.4, 13), 7.3, C)
    m.bell(-57, 18, 13, 6.2, 7, shell=C)
    m.barrel(26, 56, 19, 13, 1.7, hot=AM)
    m.anchor("door", 14, -23)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(16, 22, -52)
    cargo(m, [(-28, 6), (-18, 6), (-8, 6)])
    return m


def floe():
    m = Rig(146, 88, 42, 0.64)
    # icebreaker: deep round hull, a spoon bow plated in bare metal
    hull(m, [(-54, 16, 5, 13, 22), (-40, 23, 2.6, 13, 24), (-6, 26, 1.4, 13, 24), (22, 25, 1.4, 13, 23), (42, 19.6, 2.6, 13, 21), (56, 12, 5, 12, 18), (66, 5, 8, 12, 15)], 13.6, top=3.6, hoops=(-32, -14, 4))
    bow = (m.X > 24 + m.AY * 0.55) & (m.Z < 19)
    m.paint(bow, S, only=(T, T2, C))
    m.paint(bow & (np.mod(m.X + m.AY * 0.9, 9) < 0.9), K, only=(S,))
    m.loft([(18, 28, 8, 12.4, 17), (38, 24, 7.4, 12.4, 17), (54, 15.4, 7, 12, 16.4), (65, 7, 7.6, 11.6, 15), (70, 1.6, 9.4, 11.6, 13.6)], B, top=2.8, bot=2.8)
    m.paint((m.X > 17) & (np.abs(m.Z - 12.2) < 0.9), C, only=(B,))
    # the slot down the deck, with its rails
    slot = m.rect(-30, 62, -1, 7.4)
    m.cut(slot, 9, K)
    m.fill((np.abs(m.AY - 6) < 1.1) & (m.X > -30) & (m.X < 40) & (m.Z > 13) & (m.Z < 17), S2)
    for x in range(-26, 40, 8):
        m.fill((np.abs(m.X - x) < 1.0) & (m.AY < 7.4) & (m.Z > 12) & (m.Z < 15), S2)

    def gun():
        q = np.hypot(m.Y, m.Z - 20.4)
        # breech, barrel and the harpoon standing out of it
        m.fill((m.X > -26) & (m.X < -6) & (q < 6.6), K)
        m.fill((m.X > -24) & (m.X < -20) & (q < 7.3), C)
        m.fill((m.X > -12) & (m.X < -8) & (q < 7.3), C)
        m.fill((m.X > -6) & (m.X < 34) & (q < 4.8), S2)
        for x in (0, 8, 16, 24):
            m.fill((np.abs(m.X - x) < 1.5) & (q < 5.6), O)
        m.fill((m.X > 30) & (m.X < 37) & (q < 6.2), K)
        m.fill((m.X > 34) & (m.X < 37.4) & (q < 4.2), "empty")
        m.fill((m.X > 30) & (m.X < 56) & (q < 1.5), B)
        head = (m.X > 50) & (m.X < 66)
        m.fill(head & (np.abs(m.Z - 20.4) < 1.5) & (m.AY < (66 - m.X) * 0.48) & (m.AY > (56 - m.X) * 0.9), "war_red")
        m.fill(head & (m.AY < 0.9) & (np.abs(m.Z - 20.4) < 2.4 * (66 - m.X) / 16 + 0.4), B)
        m.fill(head & (np.abs(m.Z - 20.4) < 1.5) & (m.AY < (66 - m.X) * 0.48) & (m.AY > (66 - m.X) * 0.48 - 1.1) & (m.AY > (56 - m.X) * 0.9), B)
        # coil of line round the breech
        m.fill((m.X > -19) & (m.X < -13) & (q < 8.2) & (np.mod(np.floor(m.X / 0.9), 2) == 0), "hazard")
    m.part("vx_wk_floe_harpoon", (-10, 0, 20.4), gun, move="slide", drive=["recoil"], out=[-22, 0, 0])
    # gun decks either side, wheelhouse astern of the breech
    m.pad(4, 17, 6.0, 25.6, S2, C)
    m.fill((np.hypot(m.X + 38, m.Y) < 12.4) & (m.Z > 20) & (m.Z < 26), T2)
    m.fill((np.hypot(m.X + 38, m.Y) < 13) & (m.Z > 24.4) & (m.Z < 25.6), C)
    house(m, -38, 29, 10.4)
    m.tube((-50, 21, 13), (-30, 24, 13), 7.4, T2)
    m.tube((-42, 22, 13), (-39, 22.6, 13), 8.1, C)
    m.bell(-57, 21, 13, 7, 8, shell=C)
    m.bell(-61, 6.6, 13, 6, 8, shell=C)
    m.sheet(m.rect(-52, -49, 2, 10), "orange", 1)
    m.barrel(24, 58, 22, 16, 1.9, hot=AM)
    m.anchor("muzzle", 66, 0)
    m.anchor("door", 12, -26)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-6, 25, -56)
    cargo(m, [(-16, 16), (-6, 18), (16, 16)])
    return m


def dredger():
    m = Rig(166, 104, 62, 0.84)
    # two round pontoons with a well between them, joined at the ends
    hull(m, [(-62, 10, 6, 14, 22), (-46, 15, 3, 14, 25), (10, 16, 2, 14, 25), (40, 14, 3, 14, 24), (58, 9, 6, 13, 20), (68, 3, 9, 13, 16)], 14, y=30, hoops=(-36, -12, 12, 36))
    m.prism([(-24, 0), (-24, 28), (-60, 28), (-62, 0)], 4, 24, T2, bevel=2.4, under=2, trim=C, tw=1.4)
    m.prism([(46, 0), (46, 26), (22, 26), (22, 0)], 5, 18, K, bevel=2.0, under=2, trim=C, tw=1.4)
    # scrap bin between the pontoons
    m.fill((m.X > -26) & (m.X < 24) & (m.AY < 18) & (m.Z > 4) & (m.Z < 7), K)
    rng = np.random.default_rng(8)
    L = rng.random((m.sx // 5 + 2, m.sy // 5 + 2)).repeat(5, 0).repeat(5, 1)[: m.sx, : m.sy]
    w = (m.x2 > -24) & (m.x2 < 22) & (m.a2 < 16.4)
    up = 9 + L * 6 + 6 * np.clip(1 - np.hypot(m.x2, m.y2) / 26, 0, 1)
    m.fill(w[:, :, None] & (m.Z > 6) & (m.Z < up[:, :, None]), S2)
    for lo, mt in ((0.82, "rust"), (0.62, C), (0.46, S), (0.34, "olive"), (0.26, "hazard")):
        m.ink(w & (L > lo) & (L < lo + 0.17), mt)
    house(m, 36, 26, 11.4)
    m.fill((np.hypot(m.X - 36, m.Y) < 12.6) & (m.Z > 16) & (m.Z < 21), T2)
    m.fill((np.hypot(m.X - 36, m.Y) < 13.2) & (m.Z > 19) & (m.Z < 20.4), C)
    # turntable astern
    m.fill((np.hypot(m.X + 40, m.Y) < 17) & (m.Z > 23) & (m.Z < 27), K)
    m.ink((np.hypot(m.x2 + 40, m.y2) < 17) & (np.hypot(m.x2 + 40, m.y2) > 15), "hazard")

    def crane():
        cx = -40.0
        d = np.hypot(m.X - cx, m.Y)
        m.fill((d < 13.6) & (m.Z > 27) & (m.Z < 31), C)
        m.fill((d < 12.4) & (m.Z > 31) & (m.Z < 38) & (m.X < cx + 8), O)
        m.fill((d < 12.6) & (m.X < cx - 7) & (m.Z > 30) & (m.Z < 42), K)
        m.fill((np.abs(m.X - cx - 2) < 5) & (np.abs(m.Y - 8.4) < 4) & (m.Z > 36) & (m.Z < 44), O)
        m.fill((np.abs(m.X - cx - 4.6) < 3) & (np.abs(m.Y - 8.4) < 3.4) & (m.Z > 38.4) & (m.Z < 43), "glass")
        # boom of two cheeks, knee, forearm, claw
        for s in (3.4, -3.4):
            m.tube((cx + 2, s, 37), (cx + 32, s, 55), 2.4, O, yside=False)
        for q in (0.25, 0.5, 0.75):
            m.fill((np.abs(m.X - cx - 2 - 30 * q) < 1.4) & (m.AY < 3.6) & (np.abs(m.Z - 37 - 18 * q) < 1.4), K)
        m.tube((cx + 32, -5, 55), (cx + 32, 5, 55), 4.0, K, yside=False)
        m.tube((cx + 32, 0, 55), (cx + 54, 0, 40), 2.6, O, r2=2.0, yside=False)
        m.tube((cx + 6, 0, 33), (cx + 24, 0, 48.6), 1.5, B, yside=False)
        ball(m, cx + 54, 0, 39, 4.4, K, yside=False)
        for k in range(4):
            a = k * np.pi / 2 + np.pi / 4
            x1, y1 = cx + 54 + 8 * np.cos(a), 8 * np.sin(a)
            x2, y2 = cx + 54 + 5.6 * np.cos(a), 5.6 * np.sin(a)
            m.tube((cx + 54, 0, 38), (x1, y1, 32), 1.8, C, yside=False)
            m.tube((x1, y1, 32), (x2, y2, 24), 1.8, B, r2=0.7, yside=False)
    m.part("vx_wk_dredger_crane", (-40, 0, 27), crane, move="aim", axis="z", drive=["salvage", "tractor"])
    m.tube((-62, 30, 14), (-54, 30, 14), 11, C)
    m.bell(-72, 30, 14, 10, 11, shell=C)
    m.bell(-70, 9, 13, 7.4, 9, shell=C)
    m.sheet(m.rect(-60, -57, 2, 12), "orange", 1)
    m.pad(-24, 30, 5.6, 27, S2, C)
    m.barrel(46, 74, 30, 15, 2.0, hot=AM)
    m.anchor("door", 26, -45)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(30, 44, -64)
    cargo(m, [(-14, 10), (0, 10), (14, 10)])
    m.resize(0.86)
    return m


def capstan():
    m = Rig(164, 128, 50, 0.86)
    q = np.hypot(m.X + 6, m.Y)
    t = np.arctan2(m.Y, m.X + 6)
    # horseshoe: a round tube open at the stern, horns running aft
    ringr = np.hypot((q - 45), (m.Z - 15) * 1.15)
    horse = (ringr < 13.4) & ((m.X > -14) | (m.AY > 34))
    m.fill(horse & (m.X > -40), T)
    m.loft([(-62, 8, 6, 15, 23), (-46, 12, 4, 15, 26), (-26, 13, 3.4, 15, 26.6), (-6, 13.2, 3.4, 15, 26.6)], T, yc=45, top=2.1, bot=2.1)
    skin = (m.Z < 40) & (m.g != 0)
    m.paint(skin & (m.Z < 12), T2, only=(T,))
    m.paint(skin & (np.abs(m.Z - 15) < 1.1), C, only=(T, T2))
    for a in np.radians((-75, -45, 45, 75)):
        m.paint(skin & (m.X > -6) & (np.abs(np.mod(t - a + np.pi, 2 * np.pi) - np.pi) < 0.028), C, only=(T, T2))
    m.paint(skin & (np.abs(m.X + 30) < 1.1), C, only=(T, T2))
    m.paint(skin & (np.abs(m.Z - 20) < 1.4) & (q > 48) & (m.X > -8) & (np.mod(t / (2 * np.pi) * 60, 1.0) < 0.55), "window", only=(T,))
    # floor of the well and the bearing
    m.fill((q < 34) & (m.Z > 5) & (m.Z < 8.6), K)
    for k in range(6):
        a = k * np.pi / 3
        m.fill((np.abs(np.sin(t - a)) * q < 2.6) & (np.cos(t - a) > 0) & (q < 40) & (m.Z > 4) & (m.Z < 10), T2)

    def winch():
        r = np.where(m.Z < 26, 20.5 - 3.4 * np.sin(np.clip((m.Z - 9) / 17, 0, 1) * np.pi), 20)
        m.fill((q < 27) & (m.Z > 9) & (m.Z < 12), O)
        m.fill((q < 27.2) & (q > 24) & (m.Z > 9) & (m.Z < 12.2) & (np.mod(t / (2 * np.pi) * 30, 1.0) < 0.5), K)
        m.fill((q < r) & (m.Z > 11) & (m.Z < 27), C)
        m.fill((q < r + 1.6) & (m.Z > 12.4) & (m.Z < 23) & (np.mod(np.floor(m.Z / 0.95), 2) == 0), S2)
        m.fill((q < 25) & (m.Z > 26) & (m.Z < 30), O)
        m.fill((q < 25.2) & (q > 22.6) & (m.Z > 26) & (m.Z < 30.2), C)
        for k in range(8):
            a = k * np.pi / 4
            on = (np.abs(np.sin(t - a)) * q < 1.9) & (np.cos(t - a) > 0)
            m.fill(on & (q < 33) & (q > 9) & (m.Z > 30) & (m.Z < 33.4), V if k % 2 else "hazard")
            m.fill(on & (q > 30) & (q < 33.6) & (m.Z > 29) & (m.Z < 34.6), K)
        m.fill((q < 12) & (m.Z > 29) & (m.Z < 38 - q * 0.3), T)
        m.fill((q < 12.4) & (q > 10.6) & (m.Z > 29) & (m.Z < 35), C)
        m.fill((q < 3.4) & (m.Z > 34) & (m.Z < 40), AM)
    m.part("vx_wk_capstan_winch", (-6, 0, 9), winch, move="spin", axis="z", drive=["tractor", "salvage"], rate=1.8, base=0.04)
    # pilothouse at the crown of the horseshoe
    m.loft([(28, 13, 8, 16, 27), (38, 16, 5, 16, 31), (52, 13, 5, 15, 27), (62, 6, 8, 14, 20)], T, top=2.4)
    m.paint((np.abs(m.Z - 15) < 1.1) & (m.X > 40), C, only=(T,))
    house(m, 45, 30, 11.6)
    m.fill((np.hypot(m.X - 45, m.Y) < 13) & (np.abs(m.Z - 25) < 1.2), C)
    # freight drums slung outside the horns
    for x, a, b in ((-44, V, C), (-20, "rusty", V)):
        for s in (1, -1):
            can(m, x - 10, x + 10, 45 * s, 32, 7.0, a, b)
    m.tube((-66, 45, 15), (-58, 45, 15), 10.4, C)
    m.bell(-75, 45, 15, 9.6, 10, shell=C)
    m.tube((-56, 45, 6), (-44, 45, 6), 3, K)
    m.pad(31, 34, 6.0, 29.4, S2, C)
    m.barrel(28, 62, 26, 13, 2.0, hot=AM)
    m.sheet(m.rect(-60, -57, 40, 50), "orange", 1)
    m.anchor("door", 34, -44)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", -10, 0)
    m.nav(6, 57, -66, 45)
    cargo(m, [(-44, 45), (-20, 45), (18, 40)])
    m.resize(0.7)
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (limpet, cuttle, trawler, floe, dredger, capstan)}
# paint colour and wear for lived_in.finish
USED = {
    "limpet": (57, dict(dirt=1.1, chips=1.0)), "cuttle": (58, dict(dirt=0.7, chips=0.7)), "trawler": (59, dict(dirt=1.1, chips=1.0)),
    "floe": (60, dict(dirt=0.9, chips=1.0)), "dredger": (61, dict(dirt=1.1, chips=1.0)), "capstan": (62, dict(dirt=0.9, chips=0.9)),
}
