"""Optimus Heavy Industries' wider range in the fine style (fine_works.py):
yellow slabs over black iron, each built round one honest machine that eats
rock. Four burn it with one great laser that is part of the hull; the Dragline
and the Derrick dig, so they carry no laser (`dig` in content.py).
Units are hull voxels, x forward, port +y.

  badger     S  tunneller: a turning face of six lasers that meet in one point
  quarryman  M  stone cutter: two hull arms that sweep a laser each across the face
  mattock    M  war miner: a laser lance that drives out between armoured cheeks
  dragline   L  open-cast digger: a bucket wheel on a long boom
  cauldron   L  smelter: a crucible that turns and fires its heat down a barrel
  derrick    XL drill rig: four claws that grip a rock and a core drill
"""
import numpy as np

from fine_large import ports
from fine_small import cargo
from fine_works import Rig

Yl, Y2, I, I2 = "opt_yellow", "opt_yellow2", "opt_iron", "opt_iron2"
S, S2, BM = "steel", "steel2", "bare_metal"
LZ, LH = "helix_glow", "engine_hot"      # laser light, and the heart of it
EDGE = {Yl: "hazard", I2: I}


def slab(m, pts, z0, z1, bevel=1.4):
    return m.prism(pts, z0, z1, Yl, bevel=bevel, trim=Y2, tw=0.9)


def cab(m, x0, x1, w, z, h=6.0, y=0.0):
    """Wheelhouse: iron frame, raked glass, a yellow hard-hat roof."""
    p = [(x1, 0), (x1, w * 0.68), (x1 - 2.4, w), (x0, w), (x0, 0)]
    m.prism(p, z - 1, z + h, I2, bevel=0.4)
    d = m.dist(p)[:, :, None]
    g = (d > -0.3) & (d < 1.4) & (m.Z > z + 1.2) & (m.Z < z + h - 0.8) & (m.X > x0 + 2)
    m.paint(g, "glass", only=(I2,))
    m.paint(g & (np.mod(np.floor(m.X + m.Y), 6) < 2), "engine_dim", only=("glass",))
    m.paint(g & (np.mod(m.AY + 0.4, w * 0.62) < 0.8) & (m.X > x1 - 1.6), I2, only=("glass", "engine_dim"))
    m.prism([(px + (1.2 if px == x1 else 0), py + (0.9 if py else 0)) for px, py in p], z + h - 0.4, z + h + 1.9, Yl, bevel=0.9, trim=Y2, tw=0.8)
    for q in (0.3, 0.75):
        for s in (1, -1):
            m.lamp(x1 - 0.4, w * q * s, "lamp_amber", 0.6)
    m.anchor("seat", (x0 + x1) / 2, 0)


def ram(m, a, b, r):
    """Hydraulic ram: fat sleeve, bright rod."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    m.tube(tuple(a), tuple(a + (b - a) * 0.58), r, I)
    m.tube(tuple(a + (b - a) * 0.5), tuple(b), r * 0.55, BM)
    m.tube(tuple(a + (b - a) * 0.55), tuple(a + (b - a) * 0.61), r * 1.2, "hazard")


def thruster(m, x, y, z, r, L):
    m.tube((x, y, z), (x + L, y, z), r, I2, yside=bool(y))
    for q in (0.12, 0.8):
        m.tube((x + L * q, y, z), (x + L * q + 2.0, y, z), r + 0.8, Yl, yside=bool(y))
    m.bell(x - r * 1.05, y, z, r * 0.94, r * 1.2, band="copper")


def hopper(m, x0, x1, w, z, depth=5):
    """Open ore bin with a heap in it."""
    r = m.rect(x0, x1, -1, w)
    m.cut(r, int(depth / m.f), "dark")
    hump = 0.4 + 0 * m.x2           # a heap of lumps, highest in the middle
    rng = np.random.default_rng(7)
    for _ in range(int((x1 - x0) * w / 3)):
        x, y, q = rng.uniform(x0, x1), rng.uniform(-w, w), rng.uniform(1.4, 3.4)
        up = 2.8 * (1 - abs(y) / w) * (1 - abs(2 * x - x0 - x1) / (x1 - x0)) + q * 0.5
        hump = np.maximum(hump, up + q * 0.6 - np.maximum(np.abs(m.x2 - x) * 0.7, np.abs(m.y2 - y) * 0.7) ** 1.5)
    m.fill(r[:, :, None] & (m.Z > z - depth - 1) & (m.Z < (z - depth + np.maximum(hump, 0.3))[:, :, None]), "ore_grey")
    m.ink(r & ((np.sin(m.x2 * 0.9 + 1) + np.sin(m.y2 * 1.1 + m.x2 * 0.3) > 1.45)), "opt_yellow2", only=("ore_grey",))
    m.ink((m.dist([(x1 + 1, 0), (x1 + 1, w + 1), (x0 - 1, w + 1), (x0 - 1, 0)]) > 0) & ~r, "hazard")
    m.ink((m.dist([(x1 + 1, 0), (x1 + 1, w + 1), (x0 - 1, w + 1), (x0 - 1, 0)]) > 0) & ~r & (np.mod(np.floor((m.x2 + m.a2) / 1.8), 2) == 0), "hazard_k")


def lens(m, x, y, z, r, L, both=True):
    """The mouth of a mining laser along x: finned sleeve, clamps, lit glass."""
    yy = m.AY if both else m.Y
    q, t = np.hypot(yy - y, m.Z - z), np.arctan2(m.Z - z, yy - y)
    m.fill((m.X > x - L) & (m.X < x) & (q < r), I2)
    m.fill((m.X > x - L * 0.92) & (m.X < x - L * 0.45) & (q < r + 0.9) & (np.mod(np.floor(m.X / 1.2), 2) == 0), S2)
    m.fill((m.X > x - L * 0.38) & (m.X < x - L * 0.2) & (q < r + 1.1), Yl)
    m.fill((m.X > x - L * 0.2) & (m.X < x + 1.4) & (q < r + 1.5) & (q > r - 1.2) & (np.mod(t + 0.4, np.pi / 2) < 0.8), S)
    m.fill((m.X > x - 1.6) & (m.X < x + 0.4) & (q < r - 0.9), "empty")
    m.fill((m.X > x - 2.4) & (m.X < x - 0.6) & (q < r - 0.9), LZ)
    m.fill((m.X > x - 2.4) & (m.X < x + 0.4) & (q < r * 0.36), LH)


def badger():
    m = Rig(88, 62, 34, 0.46)
    zc, R = 14.0, 13.4
    q, a = np.hypot(m.Y, m.Z - zc), np.arctan2(m.Z - zc, m.Y)
    # a squat barrel of a hull, armour in overlapping hoops
    m.loft([(-36, 9, 5, 13, 21), (-28, 13, 2, 13, 25), (0, 14.4, 1, 13.6, 27), (18, 14.0, 1, 14, 27)], I2, top=2.4, bot=2.4)
    for x0, x1, r in ((-27, -17, 14.4), (-15.4, -5.4, 15.2), (-3.8, 6.2, 15.8), (7.8, 18.4, 16.2)):
        on = (m.X > x0) & (m.X < x1) & (q < r) & (q > r - 3) & (m.Z > 5)
        m.fill(on, Yl)
        m.fill(on & ((m.X < x0 + 0.9) | (m.X > x1 - 0.9)), Y2)
        m.fill((m.X > x0 + 1.6) & (m.X < x0 + 2.5) & (q < r + 0.5) & (q > r - 1) & (m.Z > 6) & (np.mod(np.floor(a / 0.09), 4) == 0), S)
    m.chevrons((m.x2 > 10) & (m.x2 < 16) & (m.a2 < 15), w=2.2)
    # shoulders with gripper pads that brace the tunnel walls
    for x in (-10.4, 2.6):
        m.fill((np.abs(m.X - x) < 3.4) & (m.AY > 14) & (m.AY < 20) & (np.abs(m.Z - 12) < 4), I)
        m.fill((np.abs(m.X - x) < 4.4) & (m.AY > 19) & (m.AY < 22) & (np.abs(m.Z - 12) < 6), Yl)
        m.fill((np.abs(m.X - x) < 4.4) & (m.AY > 21.4) & (m.AY < 23) & (np.abs(m.Z - 12) < 6) & (np.mod(np.floor(m.X / 1.1), 2) == 0), S2)

    def face():
        # a mirror hollowed out of the nose, six lasers round its rim
        x0, r = 18.4, q / 13.0
        m.fill((m.X > x0) & (m.X < x0 + 2.2 + 6.0 * r ** 2) & (q < 13.4), S2)
        skin = (m.X > x0 + 0.9 + 6.0 * r ** 2) & (m.X < x0 + 2.3 + 6.0 * r ** 2) & (q < 13)
        m.fill(skin, "white2")
        sp = np.mod(a, np.pi / 6)
        m.fill(skin & (np.minimum(sp, np.pi / 6 - sp) * q < 0.5), I)
        m.fill(skin & (np.abs(q - 8) < 0.5), I)
        m.fill((m.X > x0) & (m.X < x0 + 9.4) & (q < 16.2) & (q > 12.8), Yl)
        m.fill((m.X > x0 + 8) & (m.X < x0 + 9.8) & (q < 16.4) & (q > 12.4), "hazard")
        for k in range(6):
            t = k * np.pi / 3 + 0.26
            c, n = np.cos(t), np.sin(t)
            for a0, b0, rr, mat in (((x0 + 4, 14.4), (x0 + 13, 11.0), 2.5, I2), ((x0 + 7.4, 13.2), (x0 + 9.2, 12.5), 3.1, Yl), ((x0 + 12.4, 11.2), (x0 + 13.6, 10.8), 1.7, LZ)):
                m.tube((a0[0], a0[1] * c, zc + a0[1] * n), (b0[0], b0[1] * c, zc + b0[1] * n), rr, mat, yside=False)
        m.fill((q < 4.4) & (m.X > x0) & (m.X < x0 + 9), I2)
        m.fill((q < 5.2) & (m.X > x0 + 5) & (m.X < x0 + 7), Yl)
        m.fill((q < 3.4) & (m.X > x0 + 8) & (m.X < x0 + 10), LZ)
    m.part("vx_wk_badger_face", (20, 0, zc), face, move="spin", axis="x", drive="mine", rate=5.0, base=0.02, side=True, mouth=m.mouth((13, 0, 0)))
    cab(m, -23, -9, 7.0, 25, 5)
    m.sheet(m.rect(-34, -29, -1, 4), "orange", 1)
    thruster(m, -35, 14, 11, 6.0, 14)
    m.tube((-33, 7, 22), (-37, 9, 28), 1.8, I)
    m.barrel(4, 22, 20.6, 22, 1.4)
    m.anchor("muzzle", 31, 0)
    m.anchor("door", -14, -15)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(2, 21, -36)
    cargo(m, [(-20, 6), (-8, 7), (6, 7)])
    return m


def quarryman():
    m = Rig(124, 104, 36, 0.55)
    # broad flat back, hopper amidships, twin tracks of machinery
    slab(m, [(22, 0), (22, 14), (14, 20), (-34, 20), (-42, 14), (-42, 0)], 5, 17, 2.0)
    m.prism([(28, 0), (28, 9), (22, 15), (-44, 15), (-46, 9), (-46, 0)], 1, 8, I2, bevel=1.0, under=1.6)
    for x in (-32, -20, -8, 4):
        m.prism([(x + 4.6, 19), (x + 4, 24), (x - 4, 24), (x - 4.6, 19)], 4, 14, I, bevel=1.0, trim=Yl, tw=0.8)
        m.vent(x - 2.6, x + 2.6, 20.4, 23, slat=S2)
    hopper(m, -29, -2, 11, 17)
    cab(m, 6, 24, 8.0, 17, 6)
    m.chevrons(m.rect(12, 20, 10, 18), w=2.4)
    # shoulders
    sx, sy = 16, 24
    m.prism([(20, 14), (20, 29), (14, 32), (0, 30), (-6, 20), (0, 14)], 2.4, 13, I2, bevel=1.4, trim=Yl, tw=1.0)
    dq = np.hypot(m.X - sx, m.AY - sy)
    # the hull's own shoulders run on into two arms, a laser in each
    def arm():
        pts = [(7, 15), (24, 13.4), (40, 12), (50, 12.6), (50, 23.4), (38, 28), (24, 31), (8, 30)]
        m.prism(pts, 5, 19, Yl, bevel=2.2, under=2.0, trim=Y2, tw=0.9)
        d = m.dist(pts)
        m.paint((d > -0.5)[:, :, None] & (m.Z < 9) & (m.X > 6), I2, only=(Yl, Y2))
        m.ink((np.hypot(m.x2 - sx, m.a2 - sy) < 5.6) & (np.hypot(m.x2 - sx, m.a2 - sy) > 3.8), "hazard")
        m.fill((dq < 3.0) & (m.Z > 18) & (m.Z < 20.6), S)
        m.vent(27, 37, 17, 25, slat=I2, gap=LZ, step=1.4)
        m.chevrons((m.x2 > 42) & (m.x2 < 49) & (d > 0.6), w=2.0)
        lens(m, 60, 18, 12, 5.0, 13)
    m.pair("vx_wk_quarryman_arm", (sx, sy, 12), arm, flip=("sweep", "amp"), move="turn", axis="z", drive="mine", sweep=0.0, amp=0.15, wave=2.4, side=True, mouth=m.mouth((44, -6, 0)))
    # dust chute between the arms
    m.prism([(38, 0), (38, 5), (28, 9), (28, 0)], 3, 11, I2, bevel=0.8)
    m.fill((m.X > 34) & (m.X < 39) & (m.AY < 4) & (m.Z > 4.4) & (m.Z < 9), "empty")
    thruster(m, -48, 7.4, 10, 6.4, 16)
    thruster(m, -44, 21, 8, 5.0, 14)
    m.sheet(m.rect(-41, -34, 8, 17), "orange", 1)
    m.barrel(18, 36, 11, 18.6, 1.4)
    m.anchor("muzzle", 58, 0)
    m.anchor("door", 0, -20)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 30, 0)
    m.nav(-20, 23, -46)
    cargo(m, [(-26, 14), (-10, 14), (4, 14)])
    return m


def mattock():
    m = Rig(128, 84, 36, 0.55)
    # two armoured cheeks with a gun trench between them
    ch = [(44, 7), (47, 13), (38, 24), (10, 30), (-20, 31), (-36, 26), (-42, 14), (-42, 6)]
    slab(m, ch, 3, 17, 2.4)
    slab(m, [(34, 10), (28, 19), (6, 24), (-18, 25), (-28, 20), (-28, 9), (20, 8)], 16, 21, 1.6)
    m.paint((m.Z < 8) & (m.AY > 6), I2, only=(Yl, Y2))
    m.chevrons(m.dist([(44, 9), (45, 13), (37, 22), (31, 22), (38, 12), (38, 9)]) > 0, w=2.4)
    for x in (18, 8, -2, -12):
        m.ink((np.abs(m.x2 - x + (m.a2 - 17) * 0.4) < 0.7) & (m.a2 > 11) & (m.a2 < 23), I2)
    m.prism([(30, 0), (30, 9), (-44, 9), (-44, 0)], 2, 11, I2, bevel=0.8)
    m.fill((m.AY < 6.4) & (m.X > -24) & (m.Z > 10), "empty")
    for x in (-10, 6, 22):
        m.fill((np.abs(m.X - x) < 1.6) & (m.AY < 7.4) & (m.Z > 10) & (m.Z < 21), I)
        m.fill((np.abs(m.X - x) < 0.8) & (m.AY < 7.6) & (m.Z > 20) & (m.Z < 22.4), "hazard")

    def lance():
        r = np.hypot(m.Y, m.Z - 14.4)
        m.fill((m.X > -22) & (m.X < 34) & (r < 3.6), BM)
        m.fill((m.X > -22) & (m.X < 34) & (r < 3.7) & (np.mod(np.floor((m.X + 60) / 4), 3) == 0), S2)
        m.fill((m.X > -24) & (m.X < -18) & (r < 5.2), I)
        for x in (-12, -4, 4, 12, 20):
            m.fill((np.abs(m.X - x) < 1.5) & (r < 5.0), I)
            m.fill((np.abs(m.X - x) < 0.6) & (r < 5.3), LZ)
        k = np.clip((m.X - 28) / 10, 0, 1)
        m.fill((m.X > 28) & (m.X < 46) & (r < 4.0 + 2.2 * k), Yl)
        m.fill((m.X > 33) & (m.X < 35) & (r < 6.4), I)
        lens(m, 56, 0, 14.4, 6.0, 17, both=False)
    m.part("vx_wk_mattock_lance", (10, 0, 14.4), lance, move="slide", drive=["mine"], out=[10, 0, 0], amp=[1.6, 0, 0], wave=14.0, mouth=m.mouth((47, 0, 0)))
    # breech and cab behind
    slab(m, [(-22, 0), (-22, 8.6), (-40, 8.6), (-40, 0)], 10, 24, 1.6)
    cab(m, -38, -23, 6.6, 24, 5.4)
    m.pad(-6, 17.6, 5, 22, I, "hazard")
    m.sheet(m.rect(-40, -33, 13, 22), "orange", 1)
    thruster(m, -50, 9, 9, 6.4, 14)
    thruster(m, -46, 23, 9, 5.6, 14)
    m.barrel(24, 50, 17, 12, 2.2, hot="ember")
    m.anchor("muzzle", 60, 0)
    m.anchor("door", 0, -29)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-10, 30, -50)
    cargo(m, [(-24, 16), (0, 24), (16, 20)])
    return m


def dragline():
    m = Rig(158, 88, 46, 0.72)
    # hull: a long tray of machinery with walkways
    slab(m, [(10, 0), (10, 26), (2, 33), (-54, 33), (-62, 26), (-62, 0)], 6, 21, 2.2)
    m.prism([(20, 0), (20, 14), (8, 24), (-62, 24), (-66, 16), (-66, 0)], 1, 10, I2, bevel=1.2, under=2.0)
    ports(m, 16, 6, -52, 4, (Yl, Y2), 26, on=3)
    m.paint((np.abs(m.Z - 11) < 0.8) & (m.AY > 30), "hazard_k", only=(Yl,))
    hopper(m, -50, -16, 21, 21, 6)
    m.fill((np.abs(m.X + 33) < 1.4) & (m.AY < 22) & (m.Z > 14) & (m.Z < 22.4), I)
    # belt from the boom into the hopper
    m.prism([(38, 0), (38, 5), (-14, 5), (-14, 0)], 18, 24, I2, bevel=0.4)
    m.ink((m.a2 < 3.6) & (m.x2 > -14) & (m.x2 < 38), "ore_grey")
    m.ink((m.a2 < 3.6) & (m.x2 > -14) & (m.x2 < 38) & (np.mod(np.floor(m.x2 * 0.9), 5) == 0), "dark")
    # twin booms, braced, with rams from the shoulders
    m.prism([(12, 0), (12, 22), (-10, 22), (-10, 0)], 20, 27, I, bevel=1.4, trim=Yl, tw=1.2)
    m.tube((4, 14, 24), (52, 10.6, 21), 3.4, Yl)
    for x in (12, 22, 32):
        y = 14 - (x - 4) * 0.07
        m.tube((x, y, 24), (x + 9, 5, 21), 1.0, S2)
        m.tube((x, y, 24), (x + 0.1, 5, 21), 1.0, S2)
    ram(m, (6, 22, 23), (40, 14, 23), 2.2)
    wx, wz, R = 52.0, 21.0, 17.0

    def wheel():
        d, t = np.hypot(m.X - wx, m.Z - wz), np.arctan2(m.Z - wz, m.X - wx)
        m.fill((d < R) & (d > R - 3.4) & (m.AY < 5.6), Yl)
        m.fill((d < R + 0.4) & (d > R - 1.4) & (m.AY < 6.4) & (m.AY > 4.6), I)
        sp = np.mod(t, np.pi / 4)
        m.fill((np.minimum(sp, np.pi / 4 - sp) * np.maximum(d, 1) < 1.3) & (d < R - 2) & (m.AY < 4), S)
        m.fill((d < 4.4) & (m.AY < 7), I2)
        m.fill((d < 2.4) & (m.AY < 7.8), "hazard")
        for k in range(8):       # buckets with bright teeth
            u = k * np.pi / 4 + 0.2
            c, s = np.cos(u), np.sin(u)
            r, v = (m.X - wx) * c + (m.Z - wz) * s, -(m.X - wx) * s + (m.Z - wz) * c
            box = (r > R - 1) & (r < R + 4.4) & (v > -3.4) & (v < 2.4 - (r - R) * 0.3) & (m.AY < 6.8)
            m.fill(box, I2)
            m.fill(box & (m.AY < 5.6) & (v > -1.8) & (r > R + 0.8), "empty")
            m.fill((r > R + 3.4) & (r < R + 6) & (v > 0.0) & (v < 2) & (m.AY < 6.8) & (np.mod(np.floor((m.Y + 40) / 1.4), 2) == 0), "white2")
    m.part("vx_wk_dragline_wheel", (wx, 0, wz), wheel, move="spin", axis="y", drive="mine", rate=3.2, base=0.0, side=True)
    # bridge to one side, like the real ones
    m.prism([(14, -30), (14, -16), (-4, -16), (-4, -30)], 20, 27, Yl, bevel=1.2, trim=Y2, tw=1.0, both=False)
    p = m.rect(-3, 13, -29, -17, both=False)
    m.fill(p[:, :, None] & (m.Z > 26) & (m.Z < 33), I2)
    m.paint((m.Z > 28) & (m.Z < 32) & (m.X > 0) & (m.Y < -16) & (m.Y > -30), "glass", only=(I2,))
    m.paint((m.Z > 28) & (m.Z < 32) & (np.mod(np.floor(m.X + m.Y), 5) == 0), "engine_dim", only=("glass",))
    m.prism([(15, -31), (15, -15), (-5, -15), (-5, -31)], 32.6, 35.4, Yl, bevel=1.0, trim=Y2, tw=1.0, both=False)
    m.anchor("seat", 6, -22)
    # counterweight and engines
    slab(m, [(-52, 0), (-52, 24), (-60, 24), (-60, 0)], 20, 28, 1.6)
    m.chevrons(m.rect(-59, -53, 0, 22), w=3.0)
    m.sheet(m.rect(-12, -6, 24, 31), "orange", 1)
    m.pad(-14, 27.5, 4.6, 22.4, I, "hazard")
    thruster(m, -70, 10, 12, 8.0, 16)
    thruster(m, -66, 27, 11, 6.4, 14)
    m.barrel(4, 28, 27, 14, 2.0)
    m.anchor("muzzle", 72, 0)
    m.anchor("door", -30, -33)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 20, 0)
    m.nav(-20, 32, -68)
    cargo(m, [(-44, 26), (-28, 26), (-6, 20)])
    return m


def cauldron():
    m = Rig(146, 92, 46, 0.68)
    # two furnace hulls joined at the stern
    fb = [(40, 18), (44, 26), (38, 37), (-40, 38), (-50, 32), (-50, 14), (-26, 14)]
    slab(m, fb, 3, 19, 2.4)
    m.paint((m.Z < 8) & (m.AY > 12), I2, only=(Yl, Y2))
    for x0, x1 in ((-36, -18), (-14, 4), (8, 26)):
        m.prism([(x1, 21), (x1, 34), (x0, 34), (x0, 21)], 18, 23, I, bevel=1.4, trim=Y2, tw=1.0)
        r = m.rect(x0 + 2.4, x1 - 2.4, 23.6, 31.4)
        m.cut(r, 3, "furnace")
        m.sheet(r & (np.mod(np.floor(m.x2 / 1.3), 3) == 0), I2, 3)
        m.fill((np.abs(m.X - (x0 + x1) / 2) < 5) & (m.AY > 37) & (m.AY < 39.4) & (np.abs(m.Z - 13) < 2.6), I2)
        m.paint((np.abs(m.X - (x0 + x1) / 2) < 4.2) & (m.AY > 37) & (np.abs(m.Z - 13) < 1.9) & (np.mod(np.floor((m.X + 80) / 1.3), 3) != 0), "ember", only=(I2,))
    m.chevrons(m.dist([(38, 20), (42, 26), (37, 35), (30, 35), (30, 20)]) > 0, w=3.0)
    # stern block with the bridge
    slab(m, [(-24, 0), (-24, 17), (-52, 17), (-52, 0)], 3, 27, 2.0)
    cab(m, -45, -28, 10, 27, 6.6)
    m.prism([(-22, 0), (-22, 16), (-26, 16), (-26, 0)], 2, 16, I2)
    cx, cz, R = 6.0, 21.0, 15.0
    # floor pan under the crucible, bow lip
    m.prism([(30, 0), (30, 19), (-26, 19), (-26, 0)], 1, 5, I2, bevel=0.8)
    # trunnion posts
    m.fill((np.abs(m.X - cx) < 5) & (m.AY > 17.4) & (m.AY < 21.6) & (m.Z > 4) & (m.Z < 27), I)
    m.fill((np.hypot(m.X - cx, m.Z - cz) < 5.4) & (m.AY > 18) & (m.AY < 22.4), Yl)
    m.fill((np.hypot(m.X - cx, m.Z - cz) < 3) & (m.AY > 18) & (m.AY < 23.6), S)

    def pot():
        d = np.hypot(m.X - cx, m.Y)
        r = R - np.clip(12 - m.Z, 0, 6) * 0.7
        m.fill((d < r) & (m.Z > 6.4) & (m.Z < 29), I2)
        for z in (11, 19, 27.4):
            m.fill((d < R + 0.9) & (d > R - 2) & (np.abs(m.Z - z) < 1.1), Yl if z > 12 else I)
        m.fill((np.mod(np.floor(np.arctan2(m.Y, m.X - cx) / 0.13), 4) == 0) & (d < R + 1.3) & (d > R - 1) & (np.abs(m.Z - 19) < 0.7), S)
        m.fill((d < R - 2.6) & (m.Z > 25.4), "empty")
        t = np.sin(m.X * 0.8 + np.sin(m.Y * 0.6) * 2)
        pool = (d < R - 2.6) & (m.Z > 24) & (m.Z < 25.5)
        m.fill(pool, "furnace")
        m.fill(pool & (t > -0.2), "molten")
        m.fill(pool & (t < -0.86), "ember")
        # the barrel the heat goes down
        b = np.hypot(m.Y, m.Z - 17.5)
        k = np.clip((m.X - cx - 10) / 24, 0, 1)
        m.fill((m.X > cx + 10) & (m.X < 46) & (b < 8.4 - 2.4 * k) & (d > R - 3), Yl)
        m.fill((m.X > cx + 13) & (m.X < 44) & (b < 8.8 - 2.4 * k) & (np.mod(np.floor(m.X / 2.4), 3) == 0) & (d > R), I)
        m.paint((m.X > cx + 16) & (m.X < 42) & (m.AY < 3) & (m.Z > 17.5) & (np.mod(np.floor(m.X / 2.4), 3) == 1), "molten", only=(Yl,))
        m.fill((d < R + 4) & (d > R - 1) & (m.X > cx) & (m.AY < 11) & (np.abs(m.Z - 17.5) < 7.4), I2)
        lens(m, 60, 0, 17.5, 7.4, 17, both=False)
    m.part("vx_wk_cauldron_pot", (cx, 0, cz), pot, move="aim", axis="z", arc=0.3, drive="mine", mouth=m.mouth((55, 0, -3.5)))
    # an open bow under the barrel: cheeks that run on from the furnaces
    m.prism([(52, 13), (55, 17), (50, 27), (38, 30), (38, 14)], 4, 14, I, bevel=1.8, under=1.4, trim=Yl, tw=1.0)
    for x in (-32, -40):
        m.tube((x, 29, 18), (x - 3, 31, 34), 2.6, I)
        m.tube((x - 2, 30.2, 28), (x - 2.4, 30.4, 30), 3.2, Yl)
        m.fill((np.hypot(m.X - x + 3, m.AY - 31) < 1.7) & (m.Z > 32) & (m.Z < 34.4), "ember")
    m.sheet(m.rect(-51, -46, 2, 13), "orange", 1)
    m.pad(-9.5, 0, 0.1, 3, I)
    thruster(m, -58, 9, 12, 8.0, 14)
    thruster(m, -56, 27, 11, 7.2, 14)
    m.barrel(20, 44, 36, 14, 1.9, hot="ember")
    m.anchor("muzzle", 62, 0)
    m.anchor("door", 0, -37)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 30, 0)
    m.nav(-10, 37, -58)
    cargo(m, [(-34, 20), (-6, 20), (14, 20)])
    return m


def derrick():
    m = Rig(208, 122, 56, 0.95)
    # drilling ship: a long deck, a tower laid along it, pipe racks each side
    slab(m, [(16, 0), (16, 30), (6, 40), (-70, 40), (-84, 30), (-84, 0)], 6, 24, 3.0)
    m.prism([(30, 0), (30, 20), (10, 30), (-84, 30), (-90, 20), (-90, 0)], 1, 11, I2, bevel=1.6, under=2.4)
    ports(m, 18, 6, -72, 10, (Yl, Y2), 30, on=3, h=0.6)
    ports(m, 13, 5, -72, 10, (Yl, Y2), 30, on=2, h=0.6)
    m.fill((m.AY < 12) & (m.X > -52) & (m.X < 32) & (m.Z > 14), "empty")
    m.ink((m.a2 < 12) & (m.x2 > -52) & (m.x2 < 14), "dark")
    # lattice tower on its side, over the string
    for x in np.arange(-48, 30, 12.0):
        m.fill((np.abs(m.X - x) < 1.4) & (m.AY < 13) & (m.Z > 32) & (m.Z < 35), Yl)
        m.fill((np.abs(m.X - x) < 1.4) & (m.AY > 10.6) & (m.AY < 13.4) & (m.Z > 12) & (m.Z < 35), Yl)
        m.tube((x, 12, 33.6), (x + 12, 0.8, 33.6), 0.9, S2)
    m.fill((m.X > -50) & (m.X < 34) & (np.abs(m.AY - 12) < 1.5) & (m.Z > 32) & (m.Z < 35.4), Yl)
    # pipe racks: stacked drill pipe
    for k, y in enumerate((18, 22.4, 26.8, 31.2)):
        m.tube((-46, y, 26), (2, y, 26), 2.0, S if k % 2 else S2)
        m.fill((np.hypot(m.AY - y, m.Z - 26) < 1.2) & (m.X > 1) & (m.X < 3), "dark")
    for x in (-38, -22, -6):
        m.fill((np.abs(m.X - x) < 1.6) & (m.AY > 15.4) & (m.AY < 34) & (m.Z > 22) & (m.Z < 29.4), "hazard")
    zc = 23.0

    def string():
        r, t = np.hypot(m.Y, m.Z - zc), np.arctan2(m.Z - zc, m.Y)
        m.fill((m.X > -50) & (m.X < 62) & (r < 3.6), BM)
        for x in (-30, -12, 6, 24, 42):
            m.fill((np.abs(m.X - x) < 2) & (r < 5), S2)
        m.fill((m.X > -50) & (m.X < -40) & (r < 9.4), I)
        m.fill((m.X > -47) & (m.X < -43) & (r < 10.4) & (np.mod(t, np.pi / 4) < 0.5), "hazard")
        # tricone bit
        for k in range(3):
            u = k * 2 * np.pi / 3 + 0.5
            y, z = 5.4 * np.cos(u), zc + 5.4 * np.sin(u)
            w = np.clip(1 - (m.X - 62) / 16, 0, 1)
            p = np.hypot(m.Y - y * (0.5 + 0.5 * w), m.Z - zc - (z - zc) * (0.5 + 0.5 * w))
            m.fill((m.X > 60) & (m.X < 77) & (p < 5.6 * w ** 0.6 + 0.5), I2)
            m.fill((m.X > 62) & (m.X < 78) & (p < 5.6 * w ** 0.6 + 1.4) & (np.mod(np.floor(m.X / 1.9), 3) == 0) & (np.mod(t * 9, 2 * np.pi) < 3.4), "white2")
        m.fill((m.X > 54) & (m.X < 62) & (r < 7.4), Yl)
    m.part("vx_wk_derrick_string", (6, 0, zc), string, move="spin", axis="x", drive="mine", rate=7.0, base=0.0)
    # the claws: two a side, that shut round a rock

    def claw():
        m.fill((np.hypot(m.X - 22, m.AY - 34) < 8) & (m.Z > 11) & (m.Z < 28), I)
        for a, b, r in (((22, 34, 20), (52, 50, 20), 5.4), ((52, 50, 20), (78, 42, 20), 4.6), ((78, 42, 20), (92, 26, 20), 3.6)):
            m.tube(a, b, r, Yl)
        m.tube((92, 26, 20), (97, 16, 20), 3.2, "white2", r2=0.8)
        for x, y, r in ((52, 50, 6.6), (78, 42, 5.8)):
            m.fill((np.hypot(m.X - x, m.AY - y) < r) & (m.Z > 13) & (m.Z < 27), I2)
            m.fill((np.hypot(m.X - x, m.AY - y) < r * 0.5) & (m.Z > 26) & (m.Z < 28.6), "hazard")
        ram(m, (28, 26, 26), (58, 42, 26), 2.6)
        for k in range(3):
            m.tube((60 + k * 7, 44 - k * 2.6, 20), (58 + k * 7, 38 - k * 2.6, 20), 2.0, S2, r2=0.8)
    m.pair("vx_wk_derrick_claw", (22, 34, 20), claw, flip=("sweep",), move="turn", axis="z", drive=["mine", "tractor"], sweep=-0.2, side=True)
    # accommodation block and bridge aft
    slab(m, [(-56, 0), (-56, 22), (-80, 22), (-80, 0)], 23, 38, 2.0)
    for z in (28, 32):
        m.paint((np.abs(m.Z - z) < 0.9) & (m.X > -82) & (m.X < -54) & (m.AY < 24) & (np.mod(np.floor((m.X + m.AY) / 1.9), 3) < 2), "window", only=(Yl, Y2))
    cab(m, -76, -57, 15, 38, 8)
    m.sheet(m.dist([(-62, 26), (-62, 37), (-76, 37), (-76, 26)]) > 0, I2, 1)
    dd = np.hypot(m.x2 + 69, m.a2 - 31.5)
    m.ink((dd < 5) & (dd > 3.8), "hazard")
    m.sheet(m.rect(8, 15, 18, 28), "orange", 1)
    m.pad(-52, 33, 5.6, 26, I, "hazard")
    m.pad(6, 34, 5.6, 26, I, "hazard")
    thruster(m, -96, 14, 15, 10.4, 20)
    thruster(m, -92, 34, 14, 8.4, 18)
    m.barrel(8, 34, 25, 12, 2.4)
    m.anchor("muzzle", 80, 0)
    m.anchor("door", -30, -40)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 40, 0)
    m.nav(-20, 39, -94)
    cargo(m, [(-60, 26), (-30, 36), (0, 36)])
    m.resize(0.71)
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (badger, quarryman, mattock, dragline, cauldron, derrick)}
USED = {
    "badger": (30, dict(dirt=1.5, chips=1.5, rust=1.2)), "quarryman": (60, dict(dirt=1.5, chips=1.5, rust=1.2)),
    "mattock": (60, dict(dirt=1.3, chips=1.6, rust=1.0)), "dragline": (90, dict(dirt=1.5, chips=1.4, rust=1.3)),
    "cauldron": (80, dict(dirt=1.6, chips=1.3, rust=1.2)), "derrick": (120, dict(dirt=1.4, chips=1.3, rust=1.2)),
}
