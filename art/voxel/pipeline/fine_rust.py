"""Rust Clan warships in the fine style (fine_kit.py); built and exported by
fine_fleets.py. Nothing matches and everything is welded: freight boxes,
stolen plates, saw-toothed rams, cages, stacks, a skull flag, green fire in
the engines. Units are old voxels, x forward, port +y.
"""
import numpy as np

import voxlib as V
from fine_kit import Hull, SKULL

RU, RU2, OL, OL2, OC, OC2 = "rusty", "rust2", "olive", "olive2", "ochre", "ochre2"
I, I2, S, S2, B, HZ, HK = "opt_iron", "opt_iron2", "steel", "steel2", "bare_metal", "hazard", "hazard_k"
GL, GD, DK = "green_glow", "green_glow_dim", "dark"
HOT = ("rust_halo", "rust_ring", "green_glow", "engine_hot")
COATS = (RU, OL, OC, RU2, S2, OL2, RU, OL, "opt_iron", OC2)
BOXES = ("blue2", "war_red2", OL, "orange2", OC, "steel2", "corv_navy", RU, "atlas_green", "heat_gold")


def quilt(m, region, seed, cell=(7.0, 5.0), only=None, coats=COATS):
    """Repaint a hull as patchwork: every plate from another ship, with a
    dark weld between and a rivet in the corners."""
    rng = np.random.default_rng(seed)
    cx, cy = cell
    row = np.floor((m.Y + m.Z * 0.9) / cy).astype(int)
    shift = (np.mod(row * 0.37, 1) * cx)
    col = np.floor((m.X + shift) / cx).astype(int)
    pick = rng.integers(0, len(coats), (97,))
    k = pick[np.mod(col * 31 + row * 17, 97)]
    u, v = np.mod(m.X + shift, cx), np.mod(m.Y + m.Z * 0.9, cy)
    s = m.shell() & region
    if only:
        s &= np.isin(m.g, [V.M[o] for o in only])
    ids = np.array([V.M[c] for c in coats], m.g.dtype)
    m.g[s] = ids[k][s]
    m.g[s & ((u < m.f) | (v < m.f))] = V.M[I2]
    m.g[s & (np.abs(u - 1.2) < m.f * 0.6) & (np.abs(v - 1.2) < m.f * 0.6)] = V.M[S]


def box(m, x0, x1, y0, y1, z0, z1, c, along="x", both=True):
    """Corrugated freight box with corner posts."""
    y = m.AY if both else m.Y
    r = (m.X > x0) & (m.X < x1) & (y > y0) & (y < y1) & (m.Z > z0) & (m.Z < z1)
    m.fill(r, c)
    u = m.X if along == "x" else y
    dx, dy = np.minimum(m.X - x0, x1 - m.X), np.minimum(y - y0, y1 - y)
    side = r & (np.minimum(dx, dy) < m.f) & (np.mod(np.floor((m.X + y) / m.f), 3) == 0)
    m.fill(side, "empty")
    top = r & (m.Z > z1 - m.f) & (np.mod(np.floor(u / m.f), 3) == 0) & (dx > 1) & (dy > 1)
    m.fill(top, "empty")
    m.fill(r & (dx < 0.9) & (dy < 0.9), S2)
    m.fill(r & ((dx < 0.6) | (dy < 0.6)) & ((m.Z > z1 - 0.7) | (m.Z < z0 + 0.7)), S2)


def ram(m, pts, z0, z1, teeth=5, both=True):
    """Hazard-striped plough with welded teeth along its edge."""
    m.prism(pts, z0, z1, S2, bevel=min(2.0, (z1 - z0) / 3), trim=B, tw=0.8)
    d = m.dist(pts)
    m.chevrons(d > 1.0, w=2.2)
    p = [q for q in pts]
    out = [(a, b) for a, b in zip(p, p[1:]) if a[1] >= 0 and b[0] <= a[0] and b[1] >= a[1]]
    for (a, b) in out:
        L = np.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(L / 3.2))
        nx, ny = (b[1] - a[1]) / L, -(b[0] - a[0]) / L
        for i in range(n):
            t = (i + 0.5) / n
            x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            zc = (z0 + z1) / 2
            m.tube((x - nx, y - ny, zc), (x + nx * 2.6, y + ny * 2.6, zc), 1.2, B, r2=0.3)


def stack(m, x, y, z0, z1, r=1.3, both=True, lean=-1.5):
    """Smoking pipe with a glow down it."""
    m.tube((x, y, z0), (x + lean, y, z1), r, I2, yside=both)
    m.tube((x + lean * 0.6, y, z0 + (z1 - z0) * 0.6), (x + lean * 0.7, y, z0 + (z1 - z0) * 0.72), r + 0.5, RU, yside=both)
    yy = m.AY if both else m.Y
    q = np.hypot(m.X - x - lean, yy - y)
    m.fill((q < r * 0.6) & (m.Z > z1 - 1.4) & (m.Z < z1 + 0.5), "empty")
    m.fill((q < r * 0.6) & (m.Z > z1 - 2.2) & (m.Z < z1 - 1.2), "ember")


def cab(m, x0, x1, w, z0, z1, c=OL, cage=True):
    """Truck cab: slab walls, a slit of green light, a roll cage on top."""
    pts = [(x1, 0), (x1, w * 0.72), (x1 - w * 0.4, w), (x0, w), (x0, 0)]
    m.prism(pts, z0, z1, c, bevel=0.8, trim=RU2, tw=0.7)
    d = m.dist(pts)
    lit = ((d < 0.9) & (d > -0.3) & (m.x2 > x0 + (x1 - x0) * 0.4))[:, :, None]
    h = z1 - z0
    m.paint(lit & (m.Z > z0 + h * 0.42) & (m.Z < z0 + h * 0.74), GL, only=(c, RU2))
    m.paint(lit & (m.Z > z0 + h * 0.42) & (m.Z < z0 + h * 0.74) & (np.mod(np.floor((m.X + m.AY) / 0.9), 4) == 0), I2)
    if cage:
        for x in (x0 + 0.8, (x0 + x1) / 2, x1 - w * 0.42):
            m.fill((np.abs(m.X - x) < 0.45) & (m.AY < w * 0.8) & (m.Z > z1 + 0.8) & (m.Z < z1 + 1.7), S2)
            m.fill((np.abs(m.X - x) < 0.45) & (np.abs(m.AY - w * 0.76) < 0.45) & (m.Z > z1 - 1) & (m.Z < z1 + 1.7), S2)
        m.fill((m.X > x0) & (m.X < x1 - w * 0.3) & (np.abs(m.AY - w * 0.76) < 0.45) & (m.Z > z1 + 0.8) & (m.Z < z1 + 1.7), S2)


def flag(m, x, y, z, h, w, s=1):
    """Black banner with a skull, stiff in the solar wind."""
    m.tube((x, y, z), (x, y, z + h), 0.6, S2, yside=False)
    f = (m.X < x) & (m.X > x - w) & (np.abs(m.Y - y - np.sin((m.X - x) * 0.8) * 0.7) < max(0.5, m.f)) & (m.Z > z + h * 0.35) & (m.Z < z + h)
    m.fill(f, HK)
    q = np.hypot(m.X - x + w * 0.45, m.Z - z - h * 0.7)
    m.fill(f & (q < h * 0.2), "stencil")


def gun(m, x0, x1, y, z, r=1.0, mat="gunmetal"):
    m.barrel(x0, x1, y, z, r, mat=mat, sleeve=RU2, brake=S2, hot=GL)


def bell(m, x, y, z, r, L=5.0, key=True):
    m.bell(x, y, z, r, L, shell=I2, lip=RU, band=OC2, glow=HOT, key=key, rim=GD)


def lights(m, x, y, xt):
    for s, c in ((1, "lamp_red"), (-1, "lamp_green")):
        m.lamp(x, y * s, c, 0.6)
        m.anchor("lights", x, y * s)
    m.lamp(xt, 0, GL, 0.6)
    m.anchor("lights", xt, 0)


def ports(m, z, x0, x1, y0=0, gap=5, step=1.3):
    m.paint((np.abs(m.Z - z) < 0.45) & (np.mod(np.floor(m.X / step), gap) < 2) & (m.X > x0) & (m.X < x1) & (m.AY > y0), GL)


def fighter():
    """A cage with a seat in it, bolted between two stolen engines."""
    m = Hull(27, 21, 12, 0.36)
    m.prism([(3, 0), (2, 8.4), (-5, 9.6), (-7, 8.6), (-6, 0)], 3.4, 5.0, OL2, bevel=0.4, trim=RU, tw=0.6)
    m.loft([(-10, 1.8, 1.4, 4, 7), (-4, 2.4, 1, 4, 7.6), (4, 2.2, 1.2, 4, 7), (9, 1.4, 2, 4, 5.4)], OC, top=3, bot=3)
    quilt(m, m.AY < 9, 3, (3.4, 2.8), only=(OC, OL2))
    cab(m, -1.4, 5.0, 2.0, 6, 9.2, RU)
    for y, r in ((5.0, 2.2),):
        m.tube((-10, y, 4.6), (2.4, y, 4.6), r, RU)
        for x in (-8, -4.6, -1.2):
            m.tube((x, y, 4.6), (x + 0.9, y, 4.6), r + 0.35, S2)
        m.tube((2.0, y, 4.6), (3.6, y, 4.6), r, I2, r2=1.0)
    m.fin([(-10, 5), (-5, 5), (-8, 10), (-10.6, 10)], 8.8, 0.0, 0.9, OL, trim=RU, tw=0.5)
    gun(m, 2, 12.4, 4.0, 2.8, 0.6)
    m.tube((8.6, 0, 4), (12.6, 0, 4), 1.0, B, r2=0.3, yside=False)
    bell(m, -13, 5.0, 4.6, 2.2, 3.4)
    lights(m, -6, 8.8, -9.4)
    return m


def interceptor():
    """A rocket with a saddle: one fat booster each side of a ladder frame
    and skids welded on for ramming."""
    m = Hull(31, 23, 12, 0.38)
    for y, r in ((5.4, 3.2),):
        m.tube((-11.4, y, 5), (3, y, 5), r, OC)
        m.tube((3, y, 5), (9, y, 5), r, RU, r2=0.8)
        for x in (-9, -5, -1, 2.2):
            m.tube((x, y, 5), (x + 1.0, y, 5), r + 0.35, I2)
        m.chevrons((np.abs(m.a2 - y) < 1.6) & (m.x2 > -7.6) & (m.x2 < -5.2), w=1.2)
    m.prism([(12, 0), (12, 1.0), (8, 2.2), (-11, 2.2), (-11, 0)], 2.6, 7.0, S2, bevel=0.6, trim=RU, tw=0.5)
    cab(m, -2.6, 4.4, 1.9, 7, 10.0, OL)
    m.prism([(4, 7.8), (1, 10.6), (-9, 10.6), (-10, 8.6), (-4, 7.8)], 2.6, 4.4, S2, bevel=0.4, trim=B, tw=0.5)
    gun(m, 4, 13.4, 1.9, 3.6, 0.7)
    stack(m, -7, 1.4, 6, 10.4, 0.8)
    bell(m, -15, 5.6, 5, 3.0, 4)
    lights(m, 0, 10, -10.4)
    return m


def raider():
    """A freight truck gone bad: slab cab, grapple on the bonnet, a cage of
    loot on the bed, three engines that never matched."""
    m = Hull(47, 31, 20, 0.42)
    m.prism([(17, 0), (17, 4.6), (13, 7.4), (-18, 7.4), (-20, 6), (-20, 0)], 1.4, 9, OL, bevel=1.0, under=1.0)
    m.prism([(6, 5), (2, 12.6), (-15, 14.4), (-18, 12), (-17, 5)], 3, 7.0, RU, bevel=0.8)
    quilt(m, m.Z < 20, 8, (5.0, 3.6), only=(OL, RU))
    cab(m, 0, 11.6, 5.0, 9, 14.8, OC)
    m.decal(SKULL, -1.4 + 7, 0, "stencil", px=0.42, dark=HK)
    # bed of loot behind bars
    m.cut(m.rect(-15, -2, -1, 5.6), 6, I2)
    for x0, x1, y0, y1, z, c in ((-14, -9.6, 0.6, 5, 9, "orange2"), (-9, -3, 0.4, 5.2, 8, "blue2"), (-14, -8, -5, -0.4, 8, "war_red2"), (-7.4, -3, -5, -0.6, 10, OC)):
        box(m, x0, x1, y0, y1, 5, z + 2, c, both=False)
    for x in (-15, -8.4, -2):
        m.fill((np.abs(m.X - x) < 0.5) & (m.AY < 6.6) & (m.Z > 13) & (m.Z < 14), S2)
        m.fill((np.abs(m.X - x) < 0.5) & (np.abs(m.AY - 6.2) < 0.5) & (m.Z > 8) & (m.Z < 14), S2)
    ram(m, [(20, 0), (20, 2.4), (15, 8.4), (11, 8.4), (13, 0)], 2.4, 7.4)
    gun(m, 8, 23, 3.4, 9.6, 1.0)
    m.barrel(-2, 11, 10.6, 8.2, 0.9, mat="gunmetal", sleeve=OC2, hot=GL)
    bell(m, -23, 9.8, 5.4, 3.4, 5)
    bell(m, -22.6, 0, 6, 2.8, 5)
    stack(m, -17, 4.6, 7, 15.4, 1.0)
    flag(m, -16.6, 0, 9, 10, 6)
    lights(m, -9, 13.0, -18.4)
    return m


def corvette():
    """A press-gang ship: a great iron jaw on a rail to clamp a prize, the
    cab hiding behind it."""
    m = Hull(59, 33, 22, 0.44)
    m.prism([(9, 0), (8, 7.0), (4, 9.4), (-20, 10.4), (-25, 8.4), (-25, 0)], 1.6, 10.4, RU, bevel=1.4, under=1.4)
    m.prism([(-6, 8), (-8, 14.6), (-20, 15.4), (-23, 13), (-23, 8)], 3, 9.0, OL, bevel=1.0, under=1.0)
    quilt(m, m.Z < 22, 11, (5.6, 4.0), only=(RU, OL))
    # clamp: rails, ring jaw with teeth inside
    for y in (4.0,):
        m.tube((4, y, 7), (17, y, 7), 1.2, S2)
    m.fill((np.abs(m.X - 9.5) < 1.2) & (m.AY < 6.4) & (m.Z > 5) & (m.Z < 9.4), HZ)
    q = np.hypot(m.X - 19.6, m.Y * 0.92)
    a = np.arctan2(m.Y * 0.92, m.X - 19.6)
    jaw = (q < 9.6) & (q > 6.4) & (np.abs(a) > 0.5)
    m.fill(jaw & (m.Z > 3.4) & (m.Z < 11), S2)
    m.fill(jaw & (m.Z > 10.4) & (m.Z < 11.6) & (np.mod(np.floor(a / 0.26), 2) == 0), HZ)
    m.fill(jaw & (m.Z > 10.4) & (m.Z < 11.6) & (np.mod(np.floor(a / 0.26), 2) == 1), HK)
    for t in np.arange(0.7, 3.2, 0.5):
        c, s = np.cos(t), np.sin(t)
        m.tube((19.6 + 6.8 * c, 7.2 * s, 7), (19.6 + 3.6 * c, 3.9 * s, 7), 1.2, B, r2=0.3)
    cab(m, -7, 3, 4.8, 10.4, 16.4, OC)
    m.decal(SKULL, -2.0, 0, "stencil", px=0.44, dark=HK)
    # gun tubs on the shoulders
    m.tube((-10.4, 11.6, 8), (-10.4, 11.6, 12.4), 3.2, I2)
    gun(m, -10, 1, 11.6, 11.4, 1.1)
    for x in (-13, -18):
        stack(m, x, 4.0, 9, 17.4 - (x + 18) * 0.3, 1.2)
    m.vent(-22, -11, 6.0, 8.6, slat=S2, gap=GD, step=0.88)
    bell(m, -29.4, 6.2, 6, 4.2, 6)
    flag(m, -20, 0, 10, 11, 7)
    lights(m, 1, 6, -23.4)
    return m


def frigate():
    """A tugboat with ideas: high wheelhouse, huge outboard engines and two
    siege guns off some better ship."""
    m = Hull(77, 39, 28, 0.49)
    m.prism([(32, 0), (32, 5), (26, 9.6), (-26, 11), (-32, 9), (-32, 0)], 1.4, 12, OL, bevel=1.6, under=2.0)
    m.prism([(20, 0), (18, 7), (-24, 8.6), (-28, 7), (-28, 0)], 11, 16.6, RU, bevel=1.2)
    m.prism([(4, 9), (0, 13), (-28, 13), (-28, 9)], 5, 9.4, I2, bevel=0.8)
    quilt(m, m.Z < 28, 21, (6.4, 4.8), only=(OL, RU))
    ports(m, 6.6, -24, 24, 6)
    # outboard engines
    m.loft([(-32, 5.4, 2, 9, 16), (-24, 6.2, 1.4, 9, 17), (-8, 6.0, 1.6, 9, 16.6), (-2, 4.0, 3.4, 9, 13.4)], OL, yc=13.0, top=3.0, bot=2.8)
    near = np.abs(m.AY - 13) < 7
    for x in (-27, -19, -11):
        m.paint(near & (np.abs(m.X - x) < 1.0), S2, only=(OL,))
        m.paint(near & (np.abs(m.X - x - 1.4) < 0.5), HZ, only=(OL,))
    m.vent(-25.4, -20.6, 10.6, 15.4, slat=S2, gap=GD, step=0.98, axis="y")
    bell(m, -38, 13.0, 9, 5.4, 7)
    bell(m, -37.6, 0, 7.4, 4.4, 6)
    # wheelhouse, tyres down the bow
    cab(m, -3, 9, 5.6, 16.6, 23.4, OC)
    m.decal(SKULL, 3.4, 0, "stencil", px=0.49, dark=HK)
    for x in (6, 13, 20):
        m.tube((x, 11.6, 6), (x + 2.2, 11.6, 6), 2.4, HK)
        m.tube((x - 0.1, 11.6, 6), (x + 2.3, 11.6, 6), 1.1, OL2)
    ram(m, [(34.6, 0), (34.6, 3.6), (28, 10.6), (22, 10.6), (26, 0)], 2, 9.6)
    gun(m, 10, 38, 4.2, 14.0, 1.7)
    m.tube((-8, 12.6, 16), (-8, 12.6, 19.4), 3.0, I2)
    gun(m, -8, 4, 12.6, 18.0, 1.2)
    for x in (-10, -16):
        stack(m, x, 5.0, 14, 25 + (x + 10) * 0.4, 1.4)
    box(m, -27, -19, -6.4, 6.4, 16.4, 20.4, "blue2", both=False)
    flag(m, -21, 0, 19, 8.6, 8)
    lights(m, -20, 18.4, -30)
    return m


def destroyer():
    """An anchor thrown at stars: a mass driver built of salvaged hoops with
    a harpoon the width of the ship in its throat."""
    m = Hull(97, 41, 26, 0.51)
    m.prism([(14, 0), (12, 7), (2, 11), (-36, 13), (-42, 10), (-42, 0)], 1.4, 13, RU, bevel=1.6, under=2.0)
    m.prism([(-8, 10), (-11, 17), (-34, 19.4), (-39, 16), (-38, 10)], 3, 10.4, OL, bevel=1.2, under=1.4)
    quilt(m, m.Z < 26, 5, (6.6, 5.0), only=(RU, OL))
    ports(m, 6.4, -36, 6, 9)
    # driver: rails, hoops growing toward the muzzle, green coils
    for y, z in ((3.2, 9.4), (3.2, 15.0)):
        m.fill((m.X > -8) & (m.X < 38) & (np.abs(m.AY - y) < 0.9) & (np.abs(m.Z - z) < 0.9), S2)
    for k, x in enumerate(np.arange(-4, 37, 6.6)):
        q = np.hypot(m.Y, m.Z - 12.2)
        c = (OC, RU, S2, OL, OC, RU, OC)[k]
        m.fill((np.abs(m.X - x) < 1.6) & (q < 7.0) & (q > 4.4), c)
        m.fill((np.abs(m.X - x) < 0.6) & (q < 7.6) & (q > 5.0), I2)
        m.fill((np.abs(m.X - x - 2.4) < 0.6) & (q < 5.8) & (q > 4.4), GL)
    m.tube((-6, 0, 12.2), (42, 0, 12.2), 1.7, B, yside=False)
    for (x0, y0, x1, y1) in ((47.6, 0, 42, 5.0), (42, 5.0, 38.4, 9.4)):
        m.tube((x0, y0, 12.2), (x1, y1, 12.2), 2.0, B, r2=1.4)
    m.tube((40, 0, 12.2), (48, 0, 12.2), 2.6, B, r2=0.4, yside=False)
    m.anchor("muzzle", 48, 0)
    # bridge offset on one side, a crate stack on the other
    m.prism([(-12, 1), (-12, 9), (-24, 9), (-24, 1)], 13, 20.4, OC, bevel=1.0, trim=RU2, tw=0.7, both=False)
    m.paint((m.Z > 16) & (m.Z < 18.4) & (m.X > -13.4) & (m.X < -11) & (m.Y > 1.6) & (m.Y < 8.6), GL)
    m.paint((m.Z > 16) & (m.Z < 18.4) & (m.X > -22) & (m.X < -13) & (m.Y > 8) & (np.mod(np.floor(m.X / 1.0), 4) > 0), GL)
    box(m, -23, -12, -9.4, -1, 13, 17.4, "orange2", both=False)
    box(m, -22, -15, -8.6, -2, 17.4, 21, OL, both=False)
    m.decal(SKULL, -30, 0, "stencil", px=0.8, dark=HK)
    for x, y in ((-14, 14.4), (-26, 15.8)):
        m.tube((x, y, 9), (x, y, 13.4), 3.0, I2)
        gun(m, x, x + 14, y, 12.2, 1.2)
    stack(m, -37, 5, 11, 22, 1.5)
    stack(m, -33, 7, 11, 19, 1.2)
    bell(m, -47.4, 9.0, 7, 4.8, 7)
    bell(m, -47, 0, 7.4, 4.2, 6)
    flag(m, -26, 5, 19, 6.8, 7)
    lights(m, -28, 17.4, -40)
    return m


def hauler():
    """A freight train that lost its track: a green cab, two rows of stolen
    boxes on a spine, an engine house big enough for two ships."""
    m = Hull(111, 45, 34, 0.54)
    m.prism([(38, 0), (38, 4), (-34, 4), (-34, 0)], 3, 12, S2, bevel=0.8)
    m.fill((m.X > -34) & (m.X < 36) & (m.AY < 13) & (np.abs(m.Z - 5) < 0.9) & (np.mod(np.floor(m.X / 1.6), 4) == 0), I2)
    rng = np.random.default_rng(4)
    for i, x in enumerate((20, 9, -2, -13, -24)):
        for s in (1, -1):
            c = BOXES[rng.integers(len(BOXES))]
            y0, y1 = (4.4, 12.6) if s > 0 else (-12.6, -4.4)
            box(m, x, x + 10.2, y0, y1, 5.4, 14.6, c, both=False)
            if rng.random() < 0.8:
                box(m, x + 0.4, x + 9.6, y0 + 0.4, y1 - 0.4, 14.6, 22.0 if rng.random() < 0.7 else 18, BOXES[rng.integers(len(BOXES))], both=False)
    for x in (19.4, 8.4, -2.6, -13.6):       # lashings
        m.fill((np.abs(m.X - x) < 0.5) & (np.abs(m.AY - 8.5) < 5.0) & (m.Z > 22) & (m.Z < 23), HZ)
        m.fill((np.abs(m.X - x) < 0.5) & (np.abs(m.AY - 13.0) < 0.5) & (m.Z > 4) & (m.Z < 23), HZ)
    m.fill((m.X > -26) & (m.X < 34) & (m.AY < 1.6) & (np.abs(m.Z - 16) < 0.8), S2)
    # cab: rounded, slab roof, bull bar
    m.loft([(31, 11, 2, 9, 23), (40, 12, 1.6, 9, 24), (48, 9.4, 2.4, 9, 19), (53, 5, 4, 8.6, 13)], OL, top=3.4, bot=3.0)
    quilt(m, m.X > 30, 9, (6, 4.6), only=(OL,), coats=(OL, OL, OL2, OL, OC, OL))
    m.paint((m.Z > 14.4) & (m.Z < 17.6) & (m.X > 38) & (np.mod(np.floor((m.X + m.AY) / 1.08), 5) > 0), GL, only=(OL, OL2, OC))
    m.sheet(m.dist([(46, 0), (45, 5), (36, 8), (34, 8), (34, 0)]), OC, 1, trim=RU2, tw=0.8)
    m.decal(SKULL, 40, 0, "stencil", px=0.7, dark=HK)
    ram(m, [(55, 0), (54.4, 4), (49, 10.6), (44, 12.6), (44, 0)], 1.6, 8.4)
    gun(m, 24 - 4, 34, 18.6, 9.0, 1.2)
    m.prism([(26, 11), (24, 20.6), (16, 20.6), (14, 11)], 5, 9.6, RU, bevel=1.0, trim=OC, tw=0.7)
    # engine house
    m.prism([(-26, 0), (-27, 14), (-31, 21), (-48, 22), (-51, 19), (-51, 0)], 1.4, 17, OL2, bevel=2.0, under=2.0)
    m.prism([(-32, 0), (-33, 11), (-47, 12), (-48, 0)], 16, 24, RU, bevel=1.4)
    quilt(m, m.X < -25, 14, (6.6, 5), only=(OL2, RU))
    m.chevrons(m.rect(-50.4, -47.6, 0, 20), w=2.2, fwd=-1)
    m.vent(-45, -35, 14, 19.4, slat=S2, gap=GD, step=1.08)
    ports(m, 8.4, -46, -30, 18)
    for y, z, r in ((5.4, 7.4, 5.0), (15.4, 8.4, 5.6), (10.4, 16.4, 3.6)):
        bell(m, -55.2, y, z, r, 7)
    for x in (-36, -42):
        stack(m, x, 7.0, 22, 32, 1.8)
    flag(m, -34, 0, 23, 10, 9)
    m.tube((33, 9, 20), (31, 9, 30), 0.5, S2)
    lights(m, 33, 11, -49)
    return m


def repair():
    """A wrecker: yellow tow truck of the void with two jointed arms, a
    spool of cable and a workshop on its back."""
    m = Hull(69, 39, 28, 0.47)
    m.prism([(20, 0), (19, 7), (14, 10), (-22, 11), (-28, 9), (-28, 0)], 1.6, 11, OC, bevel=1.4, under=1.6)
    quilt(m, m.Z < 28, 17, (6, 4.4), only=(OC,), coats=(OC, OC, OC2, HZ, RU, OC))
    m.chevrons(m.rect(12, 18.6, 0, 8), w=2.0)
    cab(m, 0, 10, 5.4, 11, 17.4, OC)
    # workshop: open bay with a glowing hull plate on the bench
    m.prism([(-3, 0), (-3, 8), (-22, 8.6), (-24, 7), (-24, 0)], 10, 16.4, RU, bevel=0.6, trim=S2, tw=0.9)
    bay = m.rect(-21, -6, -1, 6)
    m.cut(bay, 9, I2)
    m.fill(m.rect(-18, -9, -1, 2.6)[:, :, None] & (m.Z > 11) & (m.Z < 13.4), S2)
    m.ink(m.rect(-15, -12, -1, 1.8), GL)
    m.ink(m.rect(-20, -18, 3, 5.4), "orange")
    m.ink(m.rect(-10, -8, 3.4, 5.4), "war_red")
    # arms: shoulder drum, two booms, ram, weld head
    for (p, q, w) in (((-4, 12.6, 11), (10, 16.6, 19), 2.0), ((10, 16.6, 19), (25.4, 10.4, 11), 1.6)):
        m.tube(p, q, w, HZ)
    m.tube((-4, 12.4, 6), (-4, 12.4, 13.4), 3.8, I)
    m.tube((-4, 12.4, 13), (-4, 12.4, 14.4), 2.2, S)
    m.tube((10, 15.0, 19), (10, 18.4, 19), 2.6, I)
    m.tube((-1, 11.4, 14), (8, 14.4, 21), 0.9, B)
    m.tube((24, 10.6, 11.4), (29, 10.2, 8.4), 2.2, I)
    m.tube((28, 10.2, 9), (32, 10.0, 7.0), 1.2, S, r2=0.5)
    m.fill((np.abs(m.X - 32) < 0.9) & (np.abs(m.AY - 10) < 0.9) & (np.abs(m.Z - 7) < 0.9), GL)
    for x, y in ((32, 10), (6, 18)):
        for s in (1, -1):
            m.anchor("repair", x, y * s)
    m.barrel(12, 25, 0, 9.6, 1.2, mat="gunmetal", sleeve=OC2, hot=GL)
    # cable spools
    for x in (-26.4,):
        m.fill((np.hypot(m.X - x, m.Z - 14) < 3.0) & (m.AY < 7), RU2)
        m.fill((np.hypot(m.X - x, m.Z - 14) < 4.0) & (np.abs(m.AY - 7) < 0.7), OC)
        m.fill((np.hypot(m.X - x, m.Z - 14) < 4.0) & (m.AY < 0.5), OC)
    m.prism([(-12, 10), (-14, 15.4), (-26, 15.4), (-28, 12), (-28, 10)], 3, 9.4, OL, bevel=1.0, trim=RU, tw=0.7)
    m.vent(-25, -16, 11, 14, slat=S2, gap=GD, step=0.94)
    bell(m, -34.4, 6.2, 6.4, 4.6, 7)
    stack(m, -20, 6.8, 14, 23.4, 1.2)
    lights(m, -2, 9.4, -26)
    return m


def cruiser():
    """Two ships welded side by side and a third on top: a green patrol hull,
    a rack of freight down one flank, a crane mast down the other."""
    m = Hull(121, 49, 30, 0.54)
    m.loft([(-52, 13, 2, 8, 15), (-40, 16.4, 0.8, 8, 17), (10, 15.4, 0.8, 8, 17), (34, 10.4, 1.6, 8, 15), (52, 5, 3, 8, 12), (59, 1.6, 5, 8, 10)], OL, top=3.0, bot=2.6)
    m.prism([(30, 0), (28, 8), (18, 11), (-40, 12.4), (-46, 10), (-46, 0)], 15, 21, RU, bevel=1.4)
    quilt(m, m.Z < 30, 31, (7, 5.2), only=(OL, RU))
    ports(m, 8.0, -46, 44, 5, gap=6)
    ports(m, 18.0, -40, 22, 7, gap=5)
    # nose: bone-toothed ram and a sawn barrel
    ram(m, [(57, 0), (56, 3), (46, 8.4), (36, 11.4), (36, 0)], 4, 12.6)
    # port: freight rack
    for i, x in enumerate((8, -3, -14, -25, -36)):
        box(m, x, x + 10, 15.6, 23.6, 4, 12.4, BOXES[(i * 3) % 10], both=False)
        if i % 2 == 0:
            box(m, x + 1, x + 9, 16.2, 23.0, 12.4, 18.4, BOXES[(i * 3 + 4) % 10], both=False)
    m.fill((m.X > -38) & (m.X < 20) & (np.abs(m.Y - 14.6) < 0.9) & (np.abs(m.Z - 13) < 0.9), HZ)
    # starboard: an outrigger engine and its lattice mast
    yy = m.Y + 19.6
    q = np.hypot(yy, m.Z - 8)
    m.fill((m.X > -44) & (m.X < -10) & (q < 5.0), OC)
    for x in (-40, -32, -24, -16):
        m.fill((np.abs(m.X - x) < 0.9) & (q < 5.5), S2)
    m.fill((m.X > -10) & (m.X < 26) & (np.abs(yy) < 2.6) & (np.abs(m.Z - 8) < 2.6) & ((np.abs(yy) > 1.6) & (np.abs(m.Z - 8) > 1.6) | (np.mod(m.X + yy + m.Z, 5.2) < 1.2)), S2)
    m.tube((24, -19.6, 8), (34, -19.6, 8), 2.6, B, r2=0.6, yside=False)
    for x in (12, -4):
        m.fill((np.abs(m.X - x) < 1.2) & (m.Y < -13) & (m.Y > -19) & (np.abs(m.Z - 8) < 1.2), S2)
    m.bell(-50, -19.6, 8, 5.0, 7, shell=I2, lip=RU, band=OC2, glow=HOT, rim=GD, key=False)
    m.fill((m.X < -43) & (m.Y > 14) & (m.Z > -1), "empty")       # the bell is on one side only
    m.anchor("engine", -50, -19.6)
    # bridge tower: a cab stolen from a freighter, skull on the roof
    m.prism([(12, 0), (11, 7), (6, 9), (-10, 9), (-14, 7), (-14, 0)], 20, 25.0, OC, bevel=1.0, trim=RU2, tw=0.9)
    ports(m, 22.8, -10, 10, 4, gap=4)
    m.decal(SKULL, -1, 0, "stencil", px=0.95, dark=HK)
    # gun tubs, none alike
    for x, y, z, L, r in ((32, 0, 15.4, 18, 1.5), (20, 0, 21, 14, 1.3), (-34, 0, 21, 13, 1.4)):
        m.tube((x, y, z - 3), (x, y, z + 2.8), 4.2, I2, yside=False)
        m.tube((x, y, z + 2), (x, y, z + 3.4), 3.0, OC2, yside=False)
        for s in (1.7, -1.7):
            m.tube((x, s, z + 1.4), (x + L, s, z + 1.4), r * 0.8, "gunmetal", yside=False)
            m.tube((x + L - 2, s, z + 1.4), (x + L, s, z + 1.4), r * 1.2, S2, yside=False)
        m.anchor("muzzle", x + L, 0)
    m.tube((-4, 13.0, 15), (-4, 13.0, 19), 3.0, I2)
    gun(m, -4, 9, 13.0, 18.0, 1.3)
    for x, y in ((-20, 6), (-26, 6)):
        stack(m, x, y, 19, 29, 1.7)
    m.vent(-44, -37, 2, 8, slat=S2, gap=GD, step=1.08, axis="y")
    m.prism([(-46, 0), (-46, 13), (-54, 12), (-54, 0)], 2, 14, I2, bevel=1.2, trim=OC, tw=1.0)
    bell(m, -59.6, 6.6, 8, 5.4, 7)
    bell(m, -59.4, 0, 12.0, 3.0, 6)
    flag(m, -15, 0, 24, 6, 8)
    lights(m, -30, 13.6, -52)
    return m


def battleship():
    """The Clan's idea of subtle: a saw-toothed plough the width of the hull,
    broadside guns through cut-out ports, a scrapyard fortress above."""
    m = Hull(145, 59, 40, 0.61)
    base = [(48, 0), (46, 17), (38, 22), (-54, 24), (-64, 20), (-64, 0)]
    m.prism(base, 1, 18, RU, bevel=2.2, under=4.0)
    m.prism([(40, 0), (36, 14), (28, 17), (-48, 18), (-56, 15), (-56, 0)], 17, 24, OL, bevel=1.8)
    quilt(m, m.Z < 40, 41, (8, 6), only=(RU, OL))
    ports(m, 6.4, -58, 40, 16, gap=7)
    # plough
    ram(m, [(70, 0), (68, 4), (54, 18), (44, 25), (40, 25), (44, 0)], 3, 17)
    m.prism([(64, 0), (62, 3), (50, 15), (44, 18), (44, 0)], 16, 21, OC, bevel=1.4, trim=RU2, tw=1.0)
    m.decal(SKULL, 51.6, 0, "stencil", px=1.2, dark=HK)
    # broadside: sponsons with paired guns run out
    for x in (26, 10, -6, -22, -38):
        m.prism([(x + 6, 20), (x + 5, 26.6), (x - 5, 26.6), (x - 6, 20)], 5, 15.4, (OC, S2, OL2, OC, RU2)[int(x) % 5], bevel=1.2, under=1.2, trim=I2, tw=0.8)
        m.fill((np.abs(m.X - x) < 3.6) & (m.AY > 24) & (m.Z > 8) & (m.Z < 13), "dark", only_solid=True)
        for q in (-1.8, 1.8):
            m.tube((x + q, 22, 10.4), (x + q, 28.8, 10.4), 1.2, "gunmetal")
            m.tube((x + q, 27.4, 10.4), (x + q, 29.0, 10.4), 1.6, S2)
    for x in (14, -22):
        for s in (1, -1):
            m.anchor("muzzle", x, 27 * s)
    # fortress: stacked blocks, boxes and cages
    m.prism([(14, 0), (13, 9), (8, 12), (-24, 13), (-30, 10), (-30, 0)], 23, 30, RU, bevel=1.4)
    quilt(m, (m.Z > 23.4), 77, (6, 5), only=(RU,))
    ports(m, 27.0, -26, 12, 5, gap=5)
    cab(m, -8, 9, 7.0, 30, 36.0, OC)
    m.decal(SKULL, 0, 0, "stencil", px=0.61, dark=HK)
    box(m, -22, -11, 1, 9, 29.6, 34.4, "blue2", both=False)
    box(m, -24, -12, -9.6, -1, 29.6, 33, "orange2", both=False)
    box(m, -20, -13, -8.4, -2, 33, 36.6, OL, both=False)
    for x in (-34, -41, -48):
        stack(m, x, 7, 22, 37 + (x + 34) * 0.2, 2.2, lean=-2.4)
    # turrets
    for x, z in ((32, 24), (20, 24.4), (-54, 22)):
        m.tube((x, 0, z - 4), (x, 0, z + 3.4), 6.0, I2, yside=False)
        m.tube((x, 0, z + 2.6), (x, 0, z + 4.6), 4.6, OC, yside=False)
        d = 1 if x > 0 else -1
        for s in (2.4, -2.4):
            m.tube((x, s, z + 2.0), (x + 17 * d, s, z + 2.0), 1.5, "gunmetal", yside=False)
            m.tube((x + 14.4 * d, s, z + 2.0), (x + 17 * d, s, z + 2.0), 2.1, S2, yside=False)
        m.anchor("muzzle", x + 17 * d, 0)
    # cage of prizes aft and engines
    m.prism([(-52, 0), (-52, 22), (-58, 25), (-66, 22), (-66, 0)], 2, 19, I2, bevel=1.8, under=2.0, trim=OC, tw=1.4)
    m.chevrons(m.rect(-64, -60, 0, 21), w=2.4, fwd=-1)
    bell(m, -71.6, 0, 9, 6.0, 7.4)
    bell(m, -71.6, 11.6, 9, 5.2, 7.4)
    bell(m, -71, 20.4, 8, 3.8, 7)
    bell(m, -71, 6.0, 16.2, 2.8, 6, key=False)
    m.anchor("engine", -71, 6)
    m.anchor("engine", -71, -6)
    flag(m, -10, 0, 34, 5.8, 9)
    lights(m, 20, 26, -65)
    return m


def carrier():
    """A runway laid down the middle of a container yard: launch strip in
    green light, freight stacked to either side as armour."""
    m = Hull(135, 59, 32, 0.57)
    m.prism([(62, 0), (62, 9), (56, 14), (-58, 26), (-62, 24), (-62, 0)], 1, 9, I2, bevel=1.4, under=3.0)
    m.prism([(52, 13), (50, 28), (-56, 28), (-60, 25), (-60, 13)], 2, 8, S2, bevel=1.0, under=1.6)
    ports(m, 5.0, -54, 48, 20, gap=6)
    # strip
    st = m.rect(-54, 60, -1, 9.4)
    m.fill(st[:, :, None] & (m.Z > 6) & (m.Z < 11), "gunmetal")
    m.ink(st & (m.a2 > 8.4), GL)
    m.ink(st & (m.a2 < 0.7) & (np.mod(np.floor(m.x2 / 2.2), 3) < 2), HZ)
    m.ink(st & (m.a2 > 1) & (m.a2 < 8) & (np.mod(np.floor(m.x2 / 1.14), 6) == 0), "gunmetal2")
    m.chevrons(st & (m.x2 > 50) & (m.a2 < 8), w=2.4)
    # scrap fighters waiting on the strip
    for x, y in ((34, 0), (14, 0), (-8, 0), (-30, 0)):
        m.loft([(x - 5, 1.6, 11, 13, 16), (x, 2.4, 11, 13, 17), (x + 5, 1.2, 11.6, 13, 14.6)], (OC, RU, OL, OC)[int(x) % 4], top=3, bot=3)
        m.tube((x - 6, 4.2, 13), (x + 2.4, 4.2, 13), 1.7, S2)
        m.tube((x + 2.4, 4.2, 13), (x + 4.2, 4.2, 13), 1.7, RU2, r2=0.7)
        m.fill((np.abs(m.X - x + 5.8) < 0.5) & (np.hypot(m.AY - 4.2, m.Z - 13) < 1.2), GL)
        m.fill((np.abs(m.X - x + 1) < 1.2) & (m.AY < 4) & (m.Z > 12) & (m.Z < 14), I2)
        m.sheet((np.abs(m.x2 - x - 1.4) < 1.4) & (m.a2 < 1.4), "glass", 1)
    # the yard: two rows a side, ragged heights
    rng = np.random.default_rng(12)
    for i, x in enumerate(np.arange(-46, 40, 14.4)):
        for s in (1, -1):
            for y0, y1, base in ((10.6, 18.8, 7), (19.4, 27.6, 7)):
                a, b = (y0, y1) if s > 0 else (-y1, -y0)
                z = base
                for lv in range(int(rng.integers(1, 4 if y0 > 15 else 3))):
                    d = rng.uniform(0, 0.8)
                    box(m, x + d, x + 13.2 + d * 0.5, a, b, z, z + 6.4, BOXES[rng.integers(len(BOXES))], both=False)
                    z += 6.4
    for x in (-32, -3.2, 25.6):             # gantries over the strip
        m.fill((np.abs(m.X - x) < 1.2) & (m.AY < 11.6) & (m.Z > 22.6) & (m.Z < 25), HZ)
        m.fill((np.abs(m.X - x) < 1.2) & (np.abs(m.AY - 10.4) < 1.0) & (m.Z > 8) & (m.Z < 25), HZ)
        m.paint((np.abs(m.X - x) < 1.3) & (m.AY < 12) & (m.Z > 22) & (np.mod(np.floor((m.AY + m.X) / 1.7), 2) == 0), HK, only=(HZ,))
        m.fill((np.abs(m.X - x) < 0.8) & (np.abs(m.AY - 6) < 0.8) & (m.Z > 22) & (m.Z < 22.8), GL)
    for x in (-34, -20, -4, 10, 26, 40):
        for s in (1, -1):
            m.anchor("bays", x, 8 * s)
    # prow guns and tower
    for x, y in ((47, 14.6),):
        m.prism([(56, 11), (54, 19), (47, 21), (42, 20), (42, 11)], 7, 14, RU, bevel=1.4, trim=OC, tw=0.9)
        m.tube((47, y, 13), (47, y, 18.4), 4.2, I2)
        m.tube((47, y, 17.6), (47, y, 19.4), 3.0, OC2)
        gun(m, 47, 63, y, 16.8, 1.6)
    m.prism([(-40, -28), (-40, -18), (-54, -18), (-54, -28)], 8, 24, OC, bevel=1.0, trim=RU2, tw=0.9, both=False)
    m.paint((m.Y < -17) & (m.X < -39) & (np.abs(m.Z - 20) < 1.3) & (np.mod(np.floor((m.X + m.Y) / 1.14), 4) > 0), GL, only=(OC, RU2))
    m.decal(SKULL, -47, -23, "stencil", px=0.7, dark=HK)
    flag(m, -52, -23, 23, 8, 8)
    m.prism([(-52, 0), (-52, 14), (-60, 15), (-63, 13), (-63, 0)], 2, 15, OL2, bevel=1.4, trim=OC, tw=1.0)
    m.chevrons(m.rect(-61, -56, 0, 12), w=2.2, fwd=-1)
    bell(m, -67.6, 7.6, 8, 5.4, 7)
    bell(m, -67.4, 0, 8, 3.4, 6)
    stack(m, -55, 12, 13, 27, 1.8)
    lights(m, 50, 17.4, -61.6)
    return m


def capital():
    """Scrap King: twin siege cannons ripped off a fortress, a turning wheel
    of plunder amidships, a throne tower under the biggest skull of all."""
    m = Hull(151, 65, 40, 0.62)
    m.prism([(40, 0), (38, 15), (30, 21), (-54, 25), (-66, 21), (-66, 0)], 1, 17, OL, bevel=2.2, under=4.0)
    m.prism([(34, 0), (30, 13), (-46, 17), (-56, 14), (-56, 0)], 16, 23.4, RU, bevel=1.8)
    quilt(m, m.Z < 40, 51, (8, 6), only=(OL, RU))
    ports(m, 6.4, -60, 34, 15, gap=7)
    ports(m, 20.0, -50, 26, 10, gap=5)
    # the cannons: cradles, stepped barrels, hoops, green breath
    y, z = 8.6, 12.0
    m.tube((14, y, z), (40, y, z), 7.4, S2)
    m.tube((38, y, z), (72, y, z), 5.2, "gunmetal")
    for k, x in enumerate((18, 25, 32, 39, 46, 53, 60)):
        m.tube((x, y, z), (x + 2.6, y, z), (8.2 if x < 38 else 6.4), (OC, RU, OL)[k % 3])
        m.tube((x + 0.9, y, z), (x + 1.6, y, z), (8.7 if x < 38 else 6.9), I2)
    m.tube((67, y, z), (74.6, y, z), 6.8, S2)
    m.tube((69, y, z), (70.4, y, z), 7.2, HZ)
    m.fill((m.X > 68) & (np.hypot(m.AY - y, m.Z - z) < 4.2), "empty")
    m.fill((m.X > 67) & (m.X < 68.6) & (np.hypot(m.AY - y, m.Z - z) < 4.2), GL)
    m.fill((m.X > 67) & (m.X < 68.8) & (np.hypot(m.AY - y, m.Z - z) < 2.2), "engine_hot")
    for q in (5, 11):
        for s in (1, -1):
            m.anchor("muzzle", 74 if q == 5 else 70, q * s)
    m.fill((m.X > 34) & (m.X < 58) & (m.AY < 3.4) & (np.abs(m.Z - z) < 3) & (np.mod(np.floor(m.X / 2.4), 3) == 0), S2, only_empty=True)
    ram(m, [(54, 15), (50, 22), (38, 27), (30, 27), (32, 15)], 3, 11)
    # wheel of plunder
    wx, wz = -34.0, 24.0
    d = np.hypot(m.X - wx, m.Y)
    a = np.arctan2(m.Y, m.X - wx)
    m.fill((d < 31.0) & (d > 25.4) & (np.abs(m.Z - 13) < 4.6), S2)
    m.fill((d < 31.6) & (d > 29.6) & (np.abs(m.Z - 13) < 1.6), OC)
    seg = np.floor((a + np.pi) / (np.pi / 14)).astype(int) % 28
    for c in range(28):
        sel = (seg == c) & (np.mod((a + np.pi) / (np.pi / 14), 1) > 0.12) & (d < 30.4) & (d > 24.8)
        m.fill(sel & (m.Z > 17) & (m.Z < 22.4 + (c * 7 % 3) * 1.4), BOXES[(c * 3) % 10])
    m.fill((np.abs(m.Z - 13) < 1.8) & (d < 26) & ((np.abs(m.Y) < 1.6) | (np.abs(m.X - wx) < 1.6)), S2, only_empty=True)
    # throne tower
    m.prism([(6, 0), (5, 10), (0, 13), (-20, 13), (-24, 10), (-24, 0)], 22.6, 30, OC, bevel=1.6, trim=RU2, tw=1.0)
    ports(m, 26.4, -22, 5, 6, gap=4)
    cab(m, -14, 2, 8.4, 30, 35.4, RU, cage=False)
    m.decal(SKULL, -5.6, 0, "stencil", px=1.05, dark=HK)
    for s in (1,):
        m.tube((0, 9.4, 29), (6, 15.4, 37), 1.4, "stencil", r2=0.4)        # tusks
        m.tube((-14, 10.4, 29), (-10, 16.4, 36), 1.4, "stencil", r2=0.4)
    for x, z0 in ((18, 23.4),):
        m.tube((x, 0, z0 - 4), (x, 0, z0 + 3.4), 6.0, I2, yside=False)
        m.tube((x, 0, z0 + 2.6), (x, 0, z0 + 4.6), 4.6, OC2, yside=False)
        for s in (2.4, -2.4):
            m.tube((x, s, z0 + 2), (x + 17, s, z0 + 2), 1.5, "gunmetal", yside=False)
    for x in (-42, -50):
        stack(m, x, 7, 22, 36, 2.2, lean=-2.4)
    m.prism([(-56, 0), (-56, 22), (-62, 24), (-69, 21), (-69, 0)], 2, 19, I2, bevel=1.8, under=2.0, trim=OC, tw=1.4)
    m.chevrons(m.rect(-67, -63, 0, 20), w=2.4, fwd=-1)
    bell(m, -75, 0, 9.4, 6.2, 7.6)
    bell(m, -75, 11.4, 9, 5.0, 7.6)
    bell(m, -74.4, 19.4, 8, 3.4, 7)
    flag(m, -22, 0, 29, 10, 10)
    lights(m, -12, 24.0, -68)
    return m


MODELS = {"vx_rust_fighter": fighter, "vx_rust_interceptor": interceptor, "vx_rust_raider": raider, "vx_rust_corvette": corvette,
          "vx_rust_frigate": frigate, "vx_rust_destroyer": destroyer, "vx_rust_cruiser": cruiser, "vx_rust_battleship": battleship,
          "vx_rust_carrier": carrier, "vx_rust_capital": capital, "vx_rust_hauler": hauler, "vx_rust_repair": repair}
