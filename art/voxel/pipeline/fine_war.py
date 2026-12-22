"""Your own faction's warships in the fine style (fine_kit.py); built and
exported by fine_fleets.py. A working navy: faceted white armour over dark
steel, orange marks and hull bars, open machinery between the plates, blue
engines and radar everywhere. Units are old voxels, x forward, port +y.
"""
import numpy as np

from fine_kit import Hull

W, W2, S, S2, G, G2 = "white", "white2", "steel", "steel2", "gunmetal", "gunmetal2"
OR, OR2, GL, HZ, HK = "orange", "orange2", "engine_dim", "hazard", "hazard_k"


def armour(m, pts, z0, z1, bevel=1.4, under=0.8, stripe=None, mat=W, tw=0.8, both=True):
    """Bevelled armour slab with a grey rim, and an orange band across it."""
    m.prism(pts, z0, z1, mat, bevel=bevel, under=under, trim=S, tw=tw, both=both)
    if stripe is not None:
        d = m.dist(pts, both)
        for x, w in stripe:
            m.ink((d > tw) & (np.abs(m.x2 - x) < w), OR, only=(mat, S))
            m.paint((d > -0.3)[:, :, None] & (np.abs(m.X - x) < w) & (m.Z > z0 + under) & (m.Z < z1), OR, only=(mat, S))


def plates(m, x0, x1, y0, y1, n, mat=W, gap=0.9, rake=0.0):
    """A row of thin overlapping plates between machinery gaps, both sides."""
    L = (x1 - x0) / n
    for k in range(n):
        a, b = x0 + k * L + gap / 2, x0 + (k + 1) * L - gap / 2
        c = min(1.2, (y1 - y0) * 0.25)
        m.sheet(m.dist([(b, y0), (b - rake, y1 - c), (b - c - rake, y1), (a - rake, y1), (a, y0)]), mat, 1, trim=S, tw=0.5)


def ports(m, z, x0, x1, y0=0.0, gap=5, step=1.2, on=2, only=(W, W2, S, S2, G), mat="window"):
    m.paint((np.abs(m.Z - z) < 0.45) & (np.mod(np.floor(m.X / step), gap) < on) & (m.X > x0) & (m.X < x1) & (m.AY > y0), mat, only=only)


def tower(m, x0, x1, w, z, h=5.0, tiers=1, mat=W):
    """Bridge: raked slab with a wraparound window and an orange cap."""
    for k in range(tiers):
        a, b, ww, zz = x0 + 1.4 * k, x1 - 2.4 * k, w * (1 - 0.2 * k), z + h * k
        pts = [(b, 0), (b, ww * 0.55), (b - ww * 0.45, ww), (a, ww), (a, 0)]
        m.prism(pts, zz - 1, zz + h, mat, bevel=0.7, trim=S, tw=0.7)
        d = m.dist(pts)
        rim = ((d < 0.9) & (d > -0.2) & (m.x2 > a + (b - a) * 0.3))[:, :, None]
        m.paint(rim & (m.Z > zz + h * 0.34) & (m.Z < zz + h * 0.76), "glass", only=(mat, S))
        m.paint(rim & (m.Z > zz + h * 0.44) & (m.Z < zz + h * 0.70) & (np.mod(np.floor((m.X + m.AY) / 1.1), 4) != 0), "window", only=("glass",))
        m.sheet(m.rect(a + 0.9, a + (b - a) * 0.36, -1, ww * 0.62), OR, 1)


def radar(m, x, y, z, h, w=2.6):
    """Lattice mast with a flat panel and a dish."""
    m.tube((x, y, z), (x, y, z + h), 0.55, S2, yside=False)
    m.fill((np.abs(m.X - x) < 0.6) & (np.abs(m.Y - y) < w) & (np.abs(m.Z - z - h * 0.72) < 0.9), S)
    m.fill((np.abs(m.X - x - 0.6) < 0.4) & (np.abs(m.Y - y) < w - 0.6) & (np.abs(m.Z - z - h * 0.72) < 0.5), GL)
    m.fill((np.abs(m.X - x) < 0.5) & (np.abs(m.Y - y) < 0.5) & (np.abs(m.Z - z - h) < 0.5), "lamp_red")


def turret(m, x, y, z, r, L, n=2, fwd=1, mat=W):
    """Angular turret: ring, wedge housing with an orange roof bar."""
    yy = m.AY if y else m.Y
    u, v = (m.X - x) * fwd, np.abs(yy - y)
    m.fill((np.hypot(u, v) < r * 1.12) & (m.Z > z - 3) & (m.Z < z + 0.7), S2)
    body = (u > -r) & (u < r * 0.9) & (v < r * 0.9 - np.maximum(u - r * 0.1, 0) * 0.45)
    top = z + r * 0.85 - np.maximum(u, 0) * 0.5
    m.fill(body & (m.Z > z) & (m.Z < top), mat)
    m.fill(body & (m.Z > z) & (m.Z < z + 1.0), G)
    m.fill(body & (np.abs(u + r * 0.55) < r * 0.16) & (m.Z > z + 1.4) & (m.Z < top), OR)
    off = [0.0] if n == 1 else ([r * 0.36, -r * 0.36] if n == 2 else [r * 0.5, 0.0, -r * 0.5])
    for s in off:
        q = max(0.6, r * 0.2)
        m.tube((x, y + s, z + r * 0.42), (x + fwd * L, y + s, z + r * 0.42), q, G, yside=bool(y))
        m.tube((x + fwd * r * 0.7, y + s, z + r * 0.42), (x + fwd * (r * 0.7 + L * 0.2), y + s, z + r * 0.42), q * 1.5, S2, yside=bool(y))
        m.tube((x + fwd * (L - max(1.4, L * 0.1)), y + s, z + r * 0.42), (x + fwd * L, y + s, z + r * 0.42), q * 1.45, S2, yside=bool(y))
        for t in ((1, -1) if y else (1,)):
            m.anchor("muzzle", x + fwd * L, (y + s) * t)


def missiles(m, x0, x1, y0, y1, both=True, step=2.0):
    """Block of launch cells, covers in white, a few open."""
    r = m.rect(x0, x1, y0, y1, both)
    y = m.a2 if both else m.y2
    m.cut(r, 1, G2)
    c = r & (np.mod(m.x2 - x0, step) > 0.5) & (np.mod(y - y0, step) > 0.5)
    k = (np.floor((m.x2 - x0) / step) * 7 + np.floor((y - y0) / step) * 5) % 6
    m.sheet(c & (k != 0), W2, 1)
    m.ink(c & (k == 0), "dark")
    m.ink(c & (k == 3), OR)


def bell(m, x, y, z, r, L=5.0, key=True):
    m.bell(x, y, z, r, L, shell=G, band=OR2 if r > 2.6 else S2, key=key)


def gun(m, x0, x1, y, z, r=1.0):
    m.barrel(x0, x1, y, z, r, mat=G, sleeve=S2, brake=G2, hot="laser")


def cockpit(m, st, bows=()):
    m.canopy(st, S2, bows=bows, rim=0.5)


def fighter():
    """Stub wings, twin guns, one big fin: the navy's hammer."""
    m = Hull(25, 21, 12, 0.36)
    armour(m, [(2, 1.6), (-1, 7), (-3, 9.4), (-8.6, 9.6), (-9, 6), (-8, 1.6)], 3.2, 5.8, 0.6, 0.4, ((-6.6, 0.7),), tw=0.45)
    m.loft([(-9, 2.6, 1.6, 4, 7), (-3, 3.0, 1.2, 4, 7.8), (4, 2.0, 1.6, 4, 6.6), (9.4, 1.0, 2.6, 4, 5.2), (11.4, 0.5, 3.2, 4, 4.6)], W, top=3, bot=3)
    m.paint((m.Z < 3) & (m.AY < 3.2), S2, only=(W,))
    m.paint((m.X > 8.6), OR, only=(W, S2))
    cockpit(m, [(-2, 1.1, 6, 6.8, 8.6), (1.4, 1.6, 5.4, 6.2, 9.0), (5, 1.0, 5, 5.6, 6.8), (7, 0.4, 4.6, 5, 5.4)], (1.2,))
    m.fin([(-10.4, 6.6), (-4.4, 6.6), (-8.4, 11.2), (-10.8, 11.2)], 2.0, 0.35, 0.8, W, trim=S, tw=0.4, tip=OR, tiph=1.6)
    gun(m, -1, 8.4, 4.4, 3.4, 0.7)
    m.vent(-7.6, -3.6, 0.6, 1.8, slat=S2, step=0.72)
    bell(m, -12.0, 1.8, 4.2, 1.8, 3.2)
    m.nav(-6, 8.6, -8.8)
    return m


def interceptor():
    """Two engines with a pilot between, swept flat for speed."""
    m = Hull(31, 23, 12, 0.38)
    armour(m, [(5, 3), (-3, 8.4), (-6, 10.6), (-12, 10.6), (-11, 6), (-9, 3)], 3.2, 5.4, 0.6, 0.4, ((-9.4, 0.7),), tw=0.45)
    m.prism([(3, 3.2), (1, 6.4), (-11, 7.0), (-12, 3.2)], 2.4, 7.4, W, bevel=1.0, under=0.6, trim=S, tw=0.5)
    m.fill((m.X > 1) & (m.X < 3.4) & (np.abs(m.AY - 4.8) < 1.2) & (m.Z > 3.2) & (m.Z < 6.4), "dark", only_solid=True)
    m.loft([(-11, 1.8, 2, 4.4, 7), (-2, 2.4, 1.6, 4.4, 7.8), (6, 1.5, 2.4, 4.4, 6.2), (14.6, 0.35, 3.8, 4.4, 4.8)], W, top=2.8, bot=2.8)
    m.paint((m.X > 9), OR, only=(W,))
    cockpit(m, [(-1, 1.2, 6, 7, 9.0), (3, 1.5, 5.4, 6.2, 8.8), (7, 0.8, 5, 5.4, 6.4), (9, 0.4, 4.6, 5, 5.2)], (2.4,))
    m.fin([(-13, 7), (-6, 7), (-11, 11.4), (-13.4, 11.4)], 5.6, 0.0, 0.8, W, trim=S, tw=0.4, tip=OR, tiph=1.4)
    gun(m, 1, 11.4, 2.4, 3.0, 0.7)
    m.vent(-9.4, -3.4, 4.0, 5.8, slat=S2, gap=GL, step=0.76)
    bell(m, -15.2, 4.9, 4.8, 2.5, 4)
    m.nav(-8, 9.8, -10.4)
    return m


def gunship():
    """A flying gun mount: side sponsons with cannon, a chin turret, rocket
    boxes over the shoulders."""
    m = Hull(37, 27, 16, 0.4)
    m.prism([(12, 0), (10, 3.6), (4, 5), (-13, 5), (-15, 4), (-15, 0)], 1.8, 9.6, S2, bevel=1.0, under=0.8)
    armour(m, [(15, 0), (13, 2.8), (8, 4.6), (2, 5.4), (1, 0)], 3, 9.8, 1.4, 0.8, ((12.6, 0.8),), tw=0.6)
    armour(m, [(0, 0), (0, 5.4), (-6, 5.4), (-6, 0)], 3, 10.6, 1.0, tw=0.6)
    armour(m, [(-7, 0), (-7, 5.4), (-13, 4.8), (-13, 0)], 3, 10, 1.0, tw=0.6)
    armour(m, [(5, 5.4), (3, 11), (-1, 12.6), (-12, 12.6), (-14, 10.6), (-13, 5.4)], 3.6, 8.6, 1.2, 0.8, ((-9.6, 0.9),), tw=0.6)
    gun(m, 0, 18.2, 8.6, 5.6, 1.2)
    m.prism([(0, 6.6), (0, 11), (-7, 11), (-7, 6.6)], 8, 11.4, S2, bevel=0.5)
    for y in (7.8, 9.8):
        m.fill((m.X > -1.4) & (np.hypot(m.AY - y, m.Z - 9.8) < 0.75), OR, only_solid=True)
    m.ink(m.rect(-6.4, -0.8, 7.2, 10.4) & (np.mod(np.floor(m.x2 / 0.8), 3) == 0), G)
    cockpit(m, [(-0.6, 2.2, 8, 9.4, 13), (4, 2.8, 7, 9, 13.2), (8.6, 1.8, 6.4, 7.6, 10), (11.4, 0.7, 6, 7, 7.6)], (3.4, 7.4))
    m.barrel(8, 18.2, 0, 3.6, 1.0, hot="laser")
    m.tube((6, 0, 1), (6, 0, 4), 2.6, G, yside=False)
    m.vent(-12.4, -7.6, 1, 3.6, slat=S2, gap=GL, step=0.8)
    m.fin([(-17, 8), (-11, 8), (-15, 14.4), (-17.4, 14.4)], 10.6, 0.0, 0.9, W, trim=S, tw=0.5, tip=OR, tiph=1.8)
    bell(m, -18.4, 8.6, 6, 3.0, 5)
    bell(m, -18.2, 0, 6, 2.8, 4.6)
    m.nav(-7, 12.0, -14.4)
    return m


def corvette():
    """A wedge that means it: layered prow plates, four engines, one gun."""
    m = Hull(51, 27, 18, 0.42)
    m.prism([(20, 0), (18, 2.4), (-2, 7.6), (-20, 9), (-21, 0)], 1.6, 8, S2, bevel=1.0, under=1.2)
    armour(m, [(25.4, 0), (24, 1.2), (12, 4.8), (10, 0)], 3, 8.8, 1.6, 1.0, ((18, 0.9),), tw=0.6)
    armour(m, [(9, 0), (11, 5.0), (2, 7.4), (0, 0)], 3, 10.2, 1.6, 1.0, tw=0.6)
    armour(m, [(-1, 0), (1, 7.6), (-10, 9.6), (-11, 0)], 3, 11.0, 1.6, 1.0, tw=0.6)
    armour(m, [(-3, 7), (-9, 12.6), (-20, 13), (-20, 7)], 2.4, 8.0, 1.2, 0.8, ((-15, 1.0),), tw=0.6)
    m.vent(-19, -12, 1.4, 6, slat=S2, gap=G2, step=0.84)
    tower(m, -10, 0, 3.8, 11, 4.2)
    radar(m, -8, 0, 15, 2.6, 2.4)
    turret(m, 7, 0, 10, 2.5, 11.4)
    missiles(m, -19, -11, 8.4, 11.6, step=1.6)
    ports(m, 5.4, -18, 14, 4)
    m.fin([(-23, 7), (-15, 7), (-20.4, 14), (-23.4, 14)], 11.6, 0.0, 0.9, W, trim=S, tw=0.5, tip=OR, tiph=2)
    bell(m, -25.4, 9.8, 5.2, 2.8, 5)
    bell(m, -25.4, 3.2, 5.6, 3.0, 5)
    m.nav(-8, 11.2, -20.4)
    return m


def frigate():
    """Blunt hammer head, slim waist, square engine block: an escort built
    round its missiles."""
    m = Hull(65, 31, 24, 0.46)
    m.prism([(20, 0), (20, 5), (-14, 5.6), (-14, 0)], 2, 11, S2, bevel=0.8, under=1.0)
    m.fill((m.X > 0) & (m.X < 12) & (np.abs(m.AY - 5.4) < 1.0) & (np.abs(m.Z - 6) < 1.4) & (np.mod(np.floor(m.X / 0.92), 3) != 0), "pipe")
    armour(m, [(31, 0), (30, 4), (26, 9.6), (17, 11), (14, 8), (14, 0)], 2.4, 10.4, 1.8, 1.4, ((22, 1.2),), tw=0.8)
    armour(m, [(26, 0), (24, 5), (16, 6.4), (15, 0)], 9.6, 13.4, 1.4, tw=0.8)
    armour(m, [(11, 0), (11, 6.4), (2, 7.4), (2, 0)], 4, 13, 1.4, 1.0, tw=0.8)
    armour(m, [(1, 0), (1, 7.4), (-10, 8.4), (-10, 0)], 4, 14, 1.4, 1.0, tw=0.8)
    armour(m, [(-8, 4), (-10, 11.6), (-14, 14.4), (-26, 14.4), (-28, 12), (-28, 0), (-8, 0)], 2, 12.4, 1.8, 1.4, ((-23, 1.2),), tw=0.8)
    missiles(m, 3, 10, 0, 5.4, step=1.84)
    missiles(m, -21, -13, 8.6, 12.2, step=1.84)
    tower(m, -9.4, 1, 4.8, 14, 4.4, 1)
    radar(m, -7, 0, 18, 4.4, 3.4)
    turret(m, 20.6, 0, 13, 2.8, 11.6)
    turret(m, -19, 0, 12.2, 2.6, 11, fwd=-1)
    gun(m, 2, 14, 10, 7.4, 1.0)
    ports(m, 7.4, -26, 28, 5)
    m.vent(-27, -24.6, 1.4, 12, slat=S2, gap=GL, step=0.92, axis="y")
    m.prism([(-27, 0), (-27, 11), (-30, 11), (-30, 0)], 3, 11.4, G, bevel=0.8)
    bell(m, -32.4, 4.2, 6.6, 3.6, 5)
    bell(m, -32.2, 10.0, 6.6, 2.4, 5)
    m.nav(-16, 13.4, -27)
    return m


def destroyer():
    """A rail gun with a navy attached: open rails down the whole bow, blast
    armour in pairs along the flanks."""
    m = Hull(93, 35, 24, 0.5)
    m.prism([(28, 0), (28, 4), (0, 6), (-36, 7), (-40, 0)], 2, 11, S2, bevel=0.8, under=1.0)
    # rail gun
    m.fill((m.X > -6) & (m.X < 46) & (np.abs(m.AY - 2.4) < 1.1) & (np.abs(m.Z - 9.4) < 2.4), S)
    m.fill((m.X > -6) & (m.X < 45) & (m.AY < 1.4) & (np.abs(m.Z - 9.4) < 0.7), GL)
    for x in np.arange(6, 44, 6.4):
        m.fill((np.abs(m.X - x) < 1.5) & (m.AY < 4.6) & (m.Z > 5.6) & (m.Z < 13.2), G)
        m.fill((np.abs(m.X - x) < 0.7) & (m.AY < 5.0) & (m.Z > 5.2) & (m.Z < 13.6), OR)
        m.fill((np.abs(m.X - x - 2.4) < 0.5) & (m.AY < 3.8) & (m.Z > 11.4) & (m.Z < 12.2), GL)
    m.prism([(46.4, 1.0), (45, 4.4), (40, 5.4), (39, 1.0)], 5, 13.8, W, bevel=1.0, under=0.8, trim=S, tw=0.7)
    m.anchor("muzzle", 46, 0)
    # flank blast plates, stepped wider aft
    for x1, y in ((30, 9.6), (19, 11.4), (8, 13.4), (-3, 15.2), (-14, 16.6)):
        armour(m, [(x1, 5), (x1 - 1, y - 2.4), (x1 - 3.4, y), (x1 - 9.6, y), (x1 - 9.6, 5)], 3, 11.6, 1.4, 1.2, tw=0.7)
        m.sheet(m.rect(x1 - 7.6, x1 - 3.4, y - 4.6, y - 1.6), OR if x1 in (30, 8, -14) else S2, 1)
        gun(m, x1 - 4, x1 + 5, y - 2.2, 5.0, 0.8) if x1 in (19, -3) else None
    armour(m, [(-4, 0), (-4, 6.4), (-26, 7.4), (-28, 0)], 9, 15.4, 1.2, tw=0.8)
    tower(m, -22, -9, 5.0, 15.4, 4.4, 1)
    radar(m, -19, 0, 19.4, 3.4, 3.4)
    turret(m, -31, 0, 12.4, 2.7, 11.6, fwd=-1)
    missiles(m, -27, -24, 0, 6.0, step=1.5)
    armour(m, [(-25, 6), (-27, 13.6), (-41, 13.6), (-42, 0), (-27, 0)], 2, 12, 1.6, 1.4, ((-37, 1.2),), tw=0.8)
    m.vent(-35.6, -28.6, 8, 12, slat=S2, gap=GL, step=1.0)
    ports(m, 7.4, -40, 26, 5)
    bell(m, -46.4, 4.4, 6.6, 3.8, 6)
    bell(m, -46, 10.4, 6.6, 2.7, 6)
    m.nav(-20, 15.4, -41)
    return m


def cruiser():
    """Broad shoulders and a long armoured neck, batteries fore and aft, a
    tall citadel with radar on every corner."""
    m = Hull(115, 45, 30, 0.53)
    m.prism([(48, 0), (46, 5), (10, 10), (-46, 14), (-50, 0)], 2, 13, S2, bevel=1.0, under=1.6)
    # neck: overlapping chisel plates
    for x1, w, z in ((55, 5.4, 12.4), (44, 7.4, 13.8), (33, 9.0, 15.0), (22, 10.6, 16.0)):
        armour(m, [(x1, 0), (x1 - 1, w * 0.5), (x1 - 5, w), (x1 - 11, w + 0.6), (x1 - 10, 0)], 3, z, 2.0, 1.6, ((x1 - 7, 0.9),) if x1 in (55, 33) else (), tw=0.9)
    # shoulders
    armour(m, [(14, 9), (10, 16), (2, 21), (-12, 22.4), (-13, 9)], 3, 13.4, 2.0, 1.6, ((-3, 1.4),), tw=0.9)
    armour(m, [(-15, 9), (-15, 22.4), (-30, 21), (-32, 9)], 3, 13.0, 2.0, 1.6, tw=0.9)
    armour(m, [(-34, 0), (-34, 19), (-47, 17.4), (-49, 0)], 2.4, 14.6, 2.0, 1.6, ((-41, 1.4),), tw=0.9)
    armour(m, [(12, 0), (11, 9), (-30, 11), (-32, 0)], 10, 18.6, 1.8, tw=1.0)
    m.fill((np.abs(m.X + 14) < 1.0) & (m.AY > 10) & (m.AY < 20) & (m.Z > 4) & (m.Z < 11), GL, only_empty=True)
    missiles(m, -28, -18, 13.4, 19.0, step=2.12)
    m.vent(-9, 2, 12.6, 18, slat=S2, gap=G2, step=1.06)
    tower(m, -22, -4, 7.0, 18.6, 4.4, 2)
    for y in (4.4, -4.4):
        radar(m, -19.6, y, 22.6, 5.4, 2.0)
    m.vent(-30, -24, 1.4, 7.6, slat=S2, gap=GL, step=1.06)
    turret(m, 5.4, 0, 18.4, 3.6, 14)
    turret(m, 24, 0, 15.8, 3.4, 13.6)
    turret(m, 40, 0, 13.6, 2.8, 12.4)
    turret(m, -6, 17, 13.2, 2.7, 9)
    turret(m, -41, 0, 14.4, 3.2, 13, fwd=-1)
    ports(m, 8.4, -46, 50, 5)
    ports(m, 14.6, -28, 8, 7, gap=4)
    m.prism([(-47, 0), (-47, 15), (-51, 15), (-51, 0)], 3, 13, G, bevel=0.8)
    bell(m, -56.4, 5.0, 7.6, 4.4, 7)
    bell(m, -56.4, 13.0, 7.6, 3.4, 7)
    bell(m, -56, 0, 13, 2.2, 6)
    m.nav(-16, 21.0, -48)
    return m


def battleship():
    """Twin-hulled prow with the spinal battery slung between, armour in
    great steps like a glacier."""
    m = Hull(141, 53, 40, 0.61)
    m.prism([(40, 0), (38, 14), (-54, 20), (-62, 0)], 2, 15, S2, bevel=1.2, under=2.4)
    # prow prongs
    for x1, y1, z in ((69, 11.0, 14), (56, 14, 16.4), (43, 17, 18.0)):
        armour(m, [(x1, 4), (x1 - 2, y1 - 3), (x1 - 6, y1), (x1 - 13, y1 + 1), (x1 - 13, 3.4)], 3, z, 2.4, 2.0, ((x1 - 9, 1.2),) if x1 != 56 else (), tw=1.0)
    m.fill((m.X > 24) & (m.X < 62) & (m.AY < 3.4) & (m.Z > 4) & (m.Z < 8), G)
    for y, z in ((1.9, 10),):
        m.tube((24, y, z), (67, y, z), 1.5, G)
        for x in (32, 40, 48, 56):
            m.tube((x, y, z), (x + 2, y, z), 2.1, S2)
        m.tube((63, y, z), (67.4, y, z), 2.1, S2)
        for s in (1, -1):
            m.anchor("muzzle", 67, 6 * s)
    # main steps
    armour(m, [(32, 3), (30, 19), (26, 23), (4, 25), (3, 0), (32, 0)], 3, 17, 2.4, 2.4, tw=1.1)
    armour(m, [(1, 0), (1, 25), (-24, 26), (-25, 0)], 3, 17, 2.4, 2.4, ((-19, 1.6),), tw=1.1)
    armour(m, [(-27, 0), (-27, 26), (-50, 25), (-52, 0)], 3, 17, 2.4, 2.4, tw=1.1)
    armour(m, [(27, 0), (24, 10), (18, 14), (-46, 15), (-50, 0)], 15, 23, 2.0, tw=1.1)
    armour(m, [(8, 0), (6, 8), (0, 10.4), (-36, 10.4), (-40, 0)], 22, 28.6, 1.6, 0.8, ((-34, 1.4),), tw=1.1)
    tower(m, -28, -6, 7.6, 28.6, 4.6, 2)
    radar(m, -24, 0, 36, 3.4, 3.6)
    missiles(m, -21, -2, 17.4, 22.4, step=2.44)
    missiles(m, -46, -30, 17.4, 22.4, step=2.44)
    m.vent(6, 22, 16, 21, slat=S2, gap=G2, step=1.22)
    m.vent(-49, -41, 2, 12, slat=S2, gap=GL, step=1.22, axis="y")
    turret(m, 17, 0, 23, 4.6, 18, 3)
    turret(m, 2.4, 0, 28.6, 3.6, 14, 2)
    turret(m, 36, 9.6, 17.6, 3.4, 14, 2)
    turret(m, -36, 5.4, 28.2, 2.4, 8, 2, fwd=-1)
    ports(m, 9.4, -50, 60, 6, gap=6)
    ports(m, 19.6, -44, 18, 8, gap=5)
    armour(m, [(-53, 0), (-53, 21), (-56, 23), (-63, 21), (-63, 0)], 3, 20, 1.8, 2.0, ((-58, 1.4),), tw=1.1)
    bell(m, -70.4, 5.6, 9, 5.0, 7.6)
    bell(m, -70.4, 16, 9, 4.0, 7.6)
    bell(m, -69.8, 5.4, 17, 2.4, 7)
    m.nav(-4, 24, -62)
    return m


def dreadnought():
    """The flag of your fleet: a moving city block of armour with a forked
    ram, flank bastions, and a gun that needed its own reactor."""
    m = Hull(181, 73, 40, 0.675)
    m.prism([(60, 0), (56, 18), (-76, 30), (-82, 0)], 2, 15, S2, bevel=1.4, under=3.0)
    for x1, y1, z in ((89, 15, 14.6), (74, 19, 17.4), (59, 22, 19.4)):
        armour(m, [(x1, 6), (x1 - 2, y1 - 4), (x1 - 7, y1), (x1 - 15, y1 + 1), (x1 - 15, 4.4)], 3, z, 2.6, 2.4, ((x1 - 10.4, 1.5),) if x1 != 74 else (), tw=1.2)
    # the gun
    m.tube((20, 0, 11), (86, 0, 11), 2.6, G, yside=False)
    for k, x in enumerate(np.arange(46, 84, 6.4)):
        m.tube((x, 0, 11), (x + 2.8, 0, 11), 4.0, W if k % 2 else S2, yside=False)
        m.tube((x + 3.4, 0, 11), (x + 4.4, 0, 11), 3.0, GL, yside=False)
    m.tube((82, 0, 11), (87, 0, 11), 3.6, S2, yside=False)
    m.fill((m.X > 85) & (np.hypot(m.Y, m.Z - 11) < 2.0), "laser")
    m.anchor("muzzle", 86, 0)
    # flank bastions
    for x1, y in ((44, 31), (17, 34.4), (-10, 36), (-37, 36)):
        armour(m, [(x1, 14), (x1 - 1.4, y - 6), (x1 - 7, y), (x1 - 19, y), (x1 - 24.6, y - 3), (x1 - 24.6, 14)], 3, 18, 2.6, 2.8, ((x1 - 21, 1.4),), tw=1.2)
        m.fill((np.abs(m.X - x1 + 26) < 1.0) & (m.AY > 14) & (m.AY < y - 4) & (m.Z > 5) & (m.Z < 13), GL, only_empty=True)
        ports(m, 8, x1 - 22, x1 - 8, y - 4, gap=4)
    # citadel steps
    armour(m, [(50, 0), (46, 12), (38, 17), (-60, 19), (-66, 0)], 14, 23.6, 2.2, tw=1.3)
    armour(m, [(26, 0), (23, 10), (16, 13), (-48, 13.6), (-54, 0)], 22, 29.4, 1.8, 0.8, ((-49, 1.6),), tw=1.2)
    tower(m, -30, -2, 9.0, 29.4, 4.2, 2)
    radar(m, -26, 5, 34, 5, 2.6)
    radar(m, -26, -5, 34, 5, 2.6)
    m.vent(-46, -34, 2, 11, slat=S2, gap=GL, step=1.35)
    m.vent(27, 43, 11, 15.6, slat=S2, gap=G2, step=1.35)
    for x0, x1 in ((-6, 9), (-33, -17)):
        missiles(m, x0, x1, 21.6, 30.4, step=2.7)
    turret(m, 15, 0, 29.4, 4.8, 20, 3)
    turret(m, 36, 0, 23.6, 5.0, 21, 3)
    for x, y, L in ((29, 25, 13), (-51, 26, 12)):
        turret(m, x, y, 18, 4.0, L if x > 0 else 12, 2)
    turret(m, -57, 0, 23.4, 3.8, 15, 2, fwd=-1)
    ports(m, 18.6, -58, 40, 9, gap=5)
    ports(m, 26.0, -46, 20, 7, gap=4)
    armour(m, [(-67, 0), (-67, 30), (-71, 33), (-81, 30), (-81, 0)], 3, 22, 2.2, 2.4, ((-74, 1.8),), tw=1.4)
    for y, r in ((6, 5.4), (17.6, 5.4), (28, 4.2)):
        bell(m, -90, y, 9, r, 9)
    bell(m, -89, 6, 18, 2.8, 8)
    bell(m, -89, 17, 17.6, 2.8, 8)
    m.nav(-24, 34.4, -80)
    return m


def carrier():
    """Angled deck, island to starboard, a catapult lit the length of the
    bow, wings parked nose to tail."""
    m = Hull(111, 51, 32, 0.55)
    base = [(52, 0), (50, 8), (40, 12), (-46, 16), (-50, 0)]
    m.prism(base, 1.4, 11, S2, bevel=1.2, under=3.0)
    ports(m, 6, -46, 44, 6, gap=6)
    deck = [(55, -4), (55, 11), (50, 14), (22, 18), (4, 24), (-34, 24.4), (-50, 20), (-50, -17), (-10, -17), (30, -13), (50, -11)]
    m.prism(deck, 9, 13.6, W, bevel=0.8, under=1.6, trim=S, tw=1.0, both=False)
    d = m.dist(deck, both=False)
    m.ink(d > 1.2, G)
    m.ink((d > 1.2) & (np.mod(np.floor(m.x2 / 1.1), 9) == 0), G2)
    # angled landing strip and catapult
    u = m.y2 - 9 - (m.x2 + 6) * -0.16
    m.ink((d > 1.4) & (np.abs(np.abs(u) - 5.0) < 0.5) & (m.x2 < 30), "stencil")
    m.ink((d > 1.4) & (np.abs(u) < 0.5) & (m.x2 < 30) & (np.mod(np.floor(m.x2 / 2.2), 2) == 0), HZ)
    for y in (6.4, -3.4):
        m.cut((d > 1.4) & (np.abs(m.y2 - y) < 0.7) & (m.x2 > 22) & (m.x2 < 53), 1, GL)
    c = np.floor((m.x2 + np.abs(m.y2 - 1.5)) / 2.2)
    m.ink((d > 1.2) & (m.x2 > 49.6), HZ)
    m.ink((d > 1.2) & (m.x2 > 49.6) & (np.mod(c, 2) == 0), HK)
    # lifts
    for x in (-28, -6, 16):
        r = (np.abs(m.x2 - x) < 5) & (np.abs(m.y2 + 11.4) < 4.4)
        m.cut(r, 2, S2)
        m.ink(r & ((np.abs(m.x2 - x) > 4.2) | (np.abs(m.y2 + 11.4) > 3.6)), HZ)
        m.anchor("bays", x, -11)
    m.anchor("bays", 32, -2)

    def craft(x, y, a):
        ca, sa = np.cos(a), np.sin(a)
        px, py = (m.X - x) * ca + (m.Y - y) * sa, -(m.X - x) * sa + (m.Y - y) * ca
        q = np.abs(py)
        m.fill((q < 1.1 - np.maximum(px, 0) * 0.17) & (np.abs(px) < 4.8) & (m.Z > 14) & (m.Z < 16.6), W)
        m.fill((q < 3.8) & (px < 0.6 - q * 0.6) & (px > -3.4) & (np.abs(m.Z - 14.9) < 0.6), W2)
        m.fill((q < 3.8) & (q > 2.8) & (px < 0.6 - q * 0.6) & (px > -3.4) & (np.abs(m.Z - 14.9) < 0.6), OR)
        m.fill((q < 0.7) & (np.abs(px - 1.4) < 1.1) & (m.Z > 16) & (m.Z < 17.2), "glass")
        m.fill((q < 0.8) & (np.abs(px + 4.8) < 0.6) & (np.abs(m.Z - 15.2) < 0.7), "engine")
    for k in range(5):
        craft(-42 + k * 8.4, -12.2 if k not in (1, 2) else -99, 0.6)
    for x in (30, 40):
        craft(x, 6.4, 0.0)
    craft(34, -4 + 0.6, 0.0)
    for k in range(4):
        craft(-30 + k * 8.4, 19.4, -0.7)
    craft(10, 7.4, -0.16)
    # island
    isl = [(8, -14.6), (6, -21), (-10, -22.4), (-14, -20), (-14, -14.6)]
    m.prism([(12, -13), (10, -22), (-14, -24.4), (-20, -21), (-20, -13)], 5, 14, W, bevel=1.4, under=2.0, trim=S, tw=1.0, both=False)
    for k, (z0, z1, s) in enumerate(((13, 18.6, 1.0), (18, 23.4, 0.82), (23, 27, 0.6))):
        p = [(-3 + (x + 3) * s, -18 + (y + 18) * s) for x, y in isl]
        m.prism(p, z0, z1, W, bevel=0.7, trim=S, tw=0.8, both=False)
        e = m.dist(p, both=False)
        rim = ((e < 0.9) & (e > -0.2))[:, :, None]
        m.paint(rim & (m.Z > z1 - 3.2) & (m.Z < z1 - 1.4), "glass", only=(W, S))
        m.paint(rim & (m.Z > z1 - 2.8) & (m.Z < z1 - 1.6) & (np.mod(np.floor((m.X + m.Y) / 1.1), 4) != 0), "window", only=("glass",))
    m.sheet((np.abs(m.x2 + 6) < 1.6) & (np.abs(m.y2 + 18) < 2.0), OR, 1)
    radar(m, -2, -18, 26.4, 4.6, 3.0)
    radar(m, -9.6, -18.4, 22.4, 6.4, 2.2)
    # guns and side armour
    for x, y, f in ((26, -16.0, 1), (-44, -20.4, 1)):
        m.prism([(x + 5, y + 5), (x + 4, y - 3), (x - 4, y - 3), (x - 5, y + 5)], 4, 11, W, bevel=1.0, under=1.2, trim=S, tw=0.8, both=False)
        q = np.hypot(m.X - x, m.Y - y)
        m.fill((q < 2.8) & (m.Z > 10) & (m.Z < 13.6), W)
        m.fill((q < 3.2) & (np.abs(m.Z - 11) < 0.8), S2)
        for s in (1, -1):
            m.tube((x, y + s, 12.6), (x + 10, y + s, 12.6), 0.7, G, yside=False)
        m.anchor("muzzle", x + 10, y)
    m.barrel(28, 40, 12.6, 6.0, 1.2, hot="laser")
    armour(m, [(-42, 0), (-42, 17), (-46, 19), (-51, 17), (-51, 0)], 2, 12.4, 1.4, 1.6, ((-46.4, 1.2),), tw=0.9)
    bell(m, -55, 5.2, 7, 4.6, 6.4)
    bell(m, -55, 14.4, 7, 3.6, 6.4)
    bell(m, -54.6, 9.8, 11.4, 1.8, 6)
    m.nav(-40, 21.6, -49)
    return m


def repair():
    """Floating dock: a horseshoe of cranes round a lit cradle, spare plates
    racked down both sides."""
    m = Hull(61, 35, 22, 0.44)
    arm = [(29, 7), (27, 13), (20, 15), (-14, 15), (-18, 12), (-18, 7)]
    m.prism(arm, 2, 10, S2, bevel=1.0, under=1.0)
    armour(m, [(29.4, 6.6), (27, 13), (20, 15), (12, 15), (12, 6.6)], 4, 11.6, 1.4, 0.8, ((16, 1.0),), tw=0.7)
    armour(m, [(-4, 6.6), (-4, 15.4), (-15, 15.4), (-17, 12), (-17, 6.6)], 4, 11.6, 1.4, 0.8, tw=0.7)
    # racks of plate between the armour
    for k, x in enumerate(np.arange(-2, 11, 2.2)):
        m.fill((np.abs(m.X - x) < 0.6) & (m.AY > 8) & (m.AY < 15.4) & (m.Z > 5) & (m.Z < 13.4 - (k % 3)), (W, OR, "helix_cyan", W2, S, OR2)[k % 6])
    m.fill((m.X > -4) & (m.X < 12) & (np.abs(m.AY - 7.4) < 0.7) & (np.abs(m.Z - 12) < 0.7), HZ)
    # cradle: grated floor, work lights, half a fighter on the blocks
    cr = m.rect(-10, 24, -1, 7)
    m.fill(cr[:, :, None] & (m.Z > 2) & (m.Z < 4.4), G)
    m.ink(cr & (np.mod(np.floor(m.x2 / 0.88), 4) == 0), G2)
    m.ink(cr & (np.abs(m.a2 - 5.6) < 0.5), "teal_glow")
    m.loft([(-2, 2.0, 5, 7, 10), (6, 2.6, 4.6, 7, 11), (14, 1.2, 5.6, 7, 8.6)], S2, top=2.4, bot=2.4)
    m.paint((m.AY < 3) & (m.X < 5) & (m.X > -3) & (m.Z > 6), W, only=(S2,))
    m.fill((m.AY < 5) & (m.X > 0) & (m.X < 5) & (np.abs(m.Z - 6.6) < 0.6), W2, only_empty=True)
    m.fill((np.abs(m.X - 9) < 0.5) & (m.AY < 0.6) & (np.abs(m.Z - 11) < 0.6), "engine_hot")
    # cranes
    for x, tip in ((20, (28.4, 5.6)), (2, (8.6, 2.6))):
        m.tube((x, 11, 10), (x, 11, 14.4), 2.0, G)
        m.tube((x, 11, 14), (x + (tip[0] - x) * 0.45, 9.0, 18.6), 1.1, OR)
        m.tube((x + (tip[0] - x) * 0.45, 9.0, 18.6), (tip[0], tip[1], 14.4), 0.9, OR)
        m.tube((tip[0], tip[1], 14.6), (tip[0], tip[1], 11.6), 0.6, S)
        m.fill((np.hypot(m.X - tip[0], m.AY - tip[1]) < 0.8) & (np.abs(m.Z - 11.4) < 0.7), GL)
    for s in (1, -1):
        m.anchor("repair", 30, 6 * s)
    # stern house
    armour(m, [(-12, 0), (-12, 9), (-16, 12), (-25, 12), (-26, 0)], 2, 12.6, 1.4, 1.0, ((-22, 1.2),), tw=0.8)
    tower(m, -20.6, -12, 5.4, 12.6, 4.6)
    radar(m, -18, 0, 17, 3.6, 2.6)
    for s in (1, -1):
        m.sheet((np.abs(m.x2 + 23) < 0.6) & (np.abs(m.y2 - 7 * s) < 2.0), "stencil", 1)
        m.sheet((np.abs(m.x2 + 23) < 2.0) & (np.abs(m.y2 - 7 * s) < 0.6), "stencil", 1)
    gun(m, -14, -4, 10, 13.0, 0.9)
    ports(m, 7, -24, -13, 9)
    bell(m, -30.4, 4.4, 6.4, 3.8, 5.4)
    bell(m, -30, 10, 6, 1.9, 5)
    m.nav(6, 14.6, -25)
    return m


MODELS = {"vx_war_fighter": fighter, "vx_war_interceptor": interceptor, "vx_war_gunship": gunship, "vx_war_corvette": corvette,
          "vx_war_frigate": frigate, "vx_war_destroyer": destroyer, "vx_war_cruiser": cruiser, "vx_war_battleship": battleship,
          "vx_war_dreadnought": dreadnought, "vx_war_carrier": carrier, "vx_war_repair": repair}
