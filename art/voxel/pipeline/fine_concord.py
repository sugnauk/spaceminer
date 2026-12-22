"""Concord warships in the fine style (fine_kit.py); built and exported by
fine_fleets.py. The old order keeping up appearances: long ivory hulls banded
in gold, swept vanes, rings that turn round the spine, teal light in every
seam, tall bridges. Units are old voxels, x forward, port +y.
"""
import numpy as np

from fine_kit import Hull
from fine_vharr import scythe

W, W2, AU, AU2 = "ivory", "ivory2", "gold", "gold2"
N, N2, S, S2 = "corv_navy", "corv_navy2", "steel", "steel2"
GL, GD = "teal_glow", "teal_glow_dim"
HOT = ("concord_halo", "concord_ring", "teal_glow", "engine_hot")
VANE = (W, W2, AU, GL)


def vane(m, p0, p1, p2, w, z, th, segs=3, edge=1, **kw):
    """Swept vane: ivory plates, a gold leading edge, a lit seam."""
    return scythe(m, p0, p1, p2, w, z, th, segs, edge=edge, plate=W, pal=VANE, **kw)


def hull(m, st, bands=(), top=2.4, bot=2.6, belly=N, zb=None, keel=True):
    """Ivory body on a navy keel, gold bands round it, a lit waterline."""
    b = m.loft(st, W, top=top, bot=bot)
    xs = np.array(sorted(s[0] for s in st))
    zw = np.interp(m.X[:, 0, 0], xs, [s[3] for s in sorted(st)])[:, None, None]
    hw = np.interp(m.X[:, 0, 0], xs, [s[1] for s in sorted(st)])[:, None, None]
    if keel:
        m.paint(b & (m.Z < zw - 1.2), belly)
        m.paint(b & (np.abs(m.Z - zw + 0.8) < 0.42), AU, only=(W, belly))
    for x, w in bands:
        m.paint(b & (np.abs(m.X - x) < w) & (m.Z > zw - 1.2), AU)
        m.paint(b & (np.abs(m.X - x) < w * 0.4) & (m.Z > zw - 1.2), AU2)
    # long shadow panels either side of the spine
    m.paint(b & (m.Z > zw) & (np.abs(m.AY - hw * 0.62) < np.maximum(hw * 0.07, m.f)) & (np.mod(m.X, 9) > 1.2), W2, only=(W,))
    return b


def ports(m, z, x0, x1, y0=0.0, gap=4, step=1.2, only=(W, W2, N), h=0.45, mat=GL):
    m.paint((np.abs(m.Z - z) < h) & (np.mod(np.floor(m.X / step), gap) < 2) & (m.X > x0) & (m.X < x1) & (m.AY > y0), mat, only=only)


def ring(m, x, r, z, w=1.6, t=1.6, pylons=True, k=14, squash=1.0):
    """Upright habitat ring round the hull, gold rims, lit all the way."""
    q = np.hypot(m.Y, (m.Z - z) / squash)
    m.fill((np.abs(m.X - x) < w) & (q < r) & (q > r - t), W)
    for s in (1, -1):
        m.fill((np.abs(m.X - x - s * w) < 0.6) & (q < r + 0.4) & (q > r - t), AU)
    a = np.arctan2(m.Z - z, m.Y)
    m.paint((np.abs(m.X - x) < w * 0.5) & (q > r - 1.0) & (np.mod(np.floor((a + np.pi) / (np.pi / k)), 2) == 0), GL, only=(W,))


def wheel(m, x, r, z, w=3.0, h=3.0, spokes=6, lit=30):
    """Flat ring lying in plan, on spokes."""
    d = np.hypot(m.X - x, m.Y)
    a = np.arctan2(m.Y, m.X - x)
    body = (d < r) & (d > r - w)
    m.fill(body & (np.abs(m.Z - z) < h / 2), W)
    m.fill(((np.abs(d - r) < 0.7) | (np.abs(d - r + w) < 0.7)) & (np.abs(m.Z - z) < h / 2 + 0.5), AU)
    m.fill(body & (np.abs(d - r + w / 2) < w * 0.16) & (np.abs(m.Z - z - h / 2) < 0.6) & (np.mod(np.floor((a + np.pi) / (2 * np.pi) * lit), 2) == 0), GL)
    m.paint((d > r - 0.8) & (d < r + 1) & (np.abs(m.Z - z) < 0.6) & (np.mod(np.floor((a + np.pi) / (2 * np.pi) * lit * 2), 3) == 0), GL)
    for k in range(spokes):
        t = (k + 0.5) * 2 * np.pi / spokes
        u = (m.X - x) * np.cos(t) + m.Y * np.sin(t)
        v = -(m.X - x) * np.sin(t) + m.Y * np.cos(t)
        m.fill((u > 0) & (u < r - w / 2) & (np.abs(v) < 1.0) & (np.abs(m.Z - z) < 1.0), S, only_empty=True)
        m.fill((u > 0) & (u < r - w / 2) & (np.abs(v) < 0.45) & (np.abs(m.Z - z - 1.0) < 0.45), AU, only_empty=True)


def dome(m, x, y, r, z, c="glass"):
    d = np.hypot(m.x2 - x, (m.a2 if y else m.y2) - y)
    m.fill((d < r * 1.25)[:, :, None] & (m.Z > z - 2.4) & (m.Z < z + 0.7), AU)
    m.fill((d < r)[:, :, None] & (m.Z > z) & (m.Z < (z + np.sqrt(np.maximum(r * r - d * d, 0)) * 0.8)[:, :, None]), c)
    if c == "glass":
        m.ink((d < r) & (np.abs(m.x2 - x + ((m.a2 if y else m.y2) - y)) < 0.5), "engine_dim")
    m.ink(d < r * 0.24, GL)


def bridge(m, x0, x1, w, z, tiers=2, h=4.6):
    """Tall stepped bridge with lit galleries and a gold roof."""
    for k in range(tiers):
        a, b, ww = x0 + k * (x1 - x0) * 0.14, x1 - k * (x1 - x0) * 0.10, w * (1 - 0.2 * k)
        zz = z + k * h
        pts = [(b, 0), (b - ww * 0.15, ww * 0.6), (b - ww * 0.7, ww), (a + ww * 0.3, ww), (a, ww * 0.7), (a, 0)]
        m.prism(pts, zz - 1, zz + h - 0.8, W, bevel=0.5)
        d = m.dist(pts)
        rim = ((d < 0.9) & (d > -0.2))[:, :, None]
        m.paint(rim & (m.Z > zz + h * 0.28) & (m.Z < zz + h * 0.62), "glass", only=(W,))
        m.paint(rim & (m.Z > zz + h * 0.28) & (m.Z < zz + h * 0.62) & (np.mod(np.floor((m.X + m.AY) / 1.1), 4) != 0), GL, only=("glass",))
        big = [(x + (0.7 if x > (a + b) / 2 else -0.7), y + (0.7 if y > 0 else 0)) for x, y in pts]
        m.prism(big, zz + h - 1.0, zz + h, AU, bevel=0.4)
        m.sheet(np.where(m.dist(big) > 1.2, 1.0, -1.0), W, 1)


def mast(m, x, y, z, h):
    m.tube((x, y, z), (x, y, z + h), 0.55, AU2, yside=bool(y))
    m.fill((np.abs(m.X - x) < 0.5) & (np.abs((m.AY if y else m.Y) - y) < h * 0.28) & (np.abs(m.Z - z - h * 0.72) < 0.5), AU)
    m.fill((np.abs(m.X - x) < 0.6) & (np.abs((m.AY if y else m.Y) - y) < 0.6) & (np.abs(m.Z - z - h) < 0.6), GL)


def gun(m, x0, x1, y, z, r=1.0):
    m.barrel(x0, x1, y, z, r, mat=S2, sleeve=AU2, brake=S, hot=GL)


def turret(m, x, y, z, r, L, fwd=1):
    """Domed ivory turret with twin barrels."""
    yy = m.AY if y else m.Y
    q = np.hypot(m.X - x, yy - y)
    m.fill((q < r * 1.15) & (m.Z > z - 3) & (m.Z < z + 0.6), AU2)
    m.fill((q < r) & (m.Z > z) & (m.Z < z + r * 0.72 * np.sqrt(np.maximum(1 - (q / r) ** 2, 0)) + 0.6), W)
    m.fill((np.abs(m.X - x + fwd * r * 0.3) < r * 0.24) & (q < r) & (m.Z > z + 0.6) & (m.Z < z + r * 0.8), N, only_solid=True)
    for s in (r * 0.36, -r * 0.36):
        m.tube((x, y + s, z + r * 0.34), (x + fwd * L, y + s, z + r * 0.34), max(0.55, r * 0.2), S2, yside=bool(y))
        m.tube((x + fwd * (L - 1.4), y + s, z + r * 0.34), (x + fwd * L, y + s, z + r * 0.34), max(0.7, r * 0.28), AU, yside=bool(y))
    for s in ((1, -1) if y else (1,)):
        m.anchor("muzzle", x + fwd * L, y * s)


def bell(m, x, y, z, r, L=5.0, key=True):
    m.bell(x, y, z, r, L, shell=S2, lip=AU, band=AU2, glow=HOT, key=key, rim=GD)


def lights(m, x, y, xt):
    m.nav(x, y, xt)


def fighter():
    """A gold-beaked swallow."""
    m = Hull(25, 21, 12, 0.36)
    vane(m, (1, 1.6), (-3, 7.4), (-10.4, 9.8), 2.5, 4.4, 2.8, 3)
    hull(m, [(-9, 1.8, 1.8, 4.2, 7), (-3, 2.6, 1.2, 4.2, 7.8), (4, 1.9, 1.8, 4.2, 6.6), (9, 0.9, 3, 4.2, 5.2), (11.6, 0.35, 3.7, 4.2, 4.6)], ((-6, 0.6),))
    m.canopy([(-2, 1.0, 6, 7, 8.4), (1.4, 1.6, 5.4, 6.4, 8.8), (5, 1.0, 5, 5.6, 6.8), (7, 0.4, 4.6, 5, 5.4)], AU, bows=(1.0,), rim=0.4)
    m.paint((m.X > 8.6) & (m.Z > 3), AU, only=(W, N))
    m.fin([(-9.6, 6.8), (-4, 6.8), (-9, 11.4), (-10.8, 11.4)], 0.0, 0.0, 0.9, W, trim=AU, tw=0.5)
    gun(m, 1, 9.0, 4.0, 3.6, 0.6)
    bell(m, -12.2, 0, 4.4, 2.3, 3.4)
    lights(m, -6, 8.0, -8.6)
    return m


def interceptor():
    """Twin tail booms, a needle between, vanes turned forward like a kite."""
    m = Hull(31, 21, 12, 0.38)
    vane(m, (-6, 1.8), (-7, 8.0), (5.4, 9.4), 2.3, 4.4, 2.8, 3, edge=-1)
    hull(m, [(-11, 1.8, 1.8, 4.2, 7), (-5, 2.4, 1.2, 4.2, 7.8), (3, 1.8, 1.8, 4.2, 6.8), (10, 0.8, 3, 4.2, 5.2), (14.8, 0.3, 3.8, 4.2, 4.6)], ((-8, 0.6), (4, 0.5)))
    m.tube((-12.6, 5.2, 4.4), (-2, 5.2, 4.4), 1.4, W, r2=0.8)
    m.tube((-12.8, 5.2, 4.4), (-11.4, 5.2, 4.4), 1.6, AU)
    m.fill((m.X < -12) & (np.hypot(m.AY - 5.2, m.Z - 4.4) < 0.9), GL)
    m.canopy([(-2, 1.0, 6, 7, 8.6), (1.8, 1.5, 5.4, 6.4, 8.8), (6, 0.9, 5, 5.4, 6.6), (8.4, 0.4, 4.6, 5, 5.2)], AU, bows=(1.4,), rim=0.4)
    gun(m, 2, 12.2, 2.9, 3.2, 0.6)
    bell(m, -15.2, 0, 4.4, 2.4, 4)
    lights(m, -3, 6.6, -10.4)
    return m


def raider():
    """A lancer: split prow like a tuning fork round a teal beam, vanes
    folded back from its shoulders."""
    m = Hull(49, 29, 16, 0.42)
    vane(m, (2, 4), (-4, 12), (-20.6, 13.8), 3.4, 5.6, 4.2, 4)
    vane(m, (-9, 3), (-13, 7), (-22, 8.4), 1.8, 9.0, 2.6, 2, rise=1.4)
    hull(m, [(-20, 3.6, 2, 5.4, 9), (-10, 5.0, 1.2, 5.4, 10.8), (2, 4.6, 1.4, 5.4, 10.4), (9, 3.4, 2.4, 5.4, 9)], ((-15, 0.9), (-2, 0.7)))
    m.prism([(24.6, 1.5), (22, 3.4), (6, 5.0), (4, 1.5)], 3.0, 8.6, W, bevel=1.2, under=1.0, trim=AU, tw=0.7)
    m.fill((m.X > 6) & (m.X < 20) & (m.AY < 1.5) & (np.abs(m.Z - 5.6) < 0.7), GL)
    for x in (9, 13, 17):
        m.fill((np.abs(m.X - x) < 0.6) & (m.AY < 1.7) & (np.abs(m.Z - 5.6) < 1.6), AU2)
    m.canopy([(-8, 2.0, 8, 10, 12.6), (-3, 3.0, 8, 9.6, 13.4), (3, 2.4, 7.6, 9, 11.4), (7, 1.0, 7, 8.2, 9.2)], AU, bows=(-3.4, 1.4), rim=0.6)
    gun(m, 6, 19.4, 6.4, 5.0, 0.9)
    m.anchor("muzzle", 24, 2)
    m.anchor("muzzle", 24, -2)
    ports(m, 6.4, -18, 2, 3)
    bell(m, -24, 3.2, 5.6, 2.7, 5)
    bell(m, -23.6, 0, 9.0, 1.7, 4)
    lights(m, -12, 11.4, -18)
    return m


def corvette():
    """A courier with a crown: slim hull through an upright ring, long nose,
    vanes like a swan's."""
    m = Hull(55, 29, 18, 0.43)
    vane(m, (4, 3.6), (-2, 11), (-19, 13.6), 3.0, 6.0, 4.0, 4)
    hull(m, [(-24, 3.6, 2.4, 6.4, 10), (-13, 5.2, 1.2, 6.4, 12), (0, 5.0, 1.4, 6.4, 12), (11, 3.4, 2.6, 6.4, 10), (20, 1.7, 4.2, 6.4, 8), (27, 0.5, 5.8, 6.4, 7)], ((-9, 0.8), (12, 0.7), (18, 0.5)))
    ring(m, -16.6, 8.6, 7.4, 1.5, 1.8, k=12)
    bridge(m, -7, 4, 3.4, 12, 1, 3.8)
    mast(m, -6, 0, 14.6, 3.0)
    m.paint((m.X > 23.4), AU, only=(W, N))
    gun(m, 8, 22, 3.2, 5.0, 0.8)
    m.anchor("muzzle", 27, 0)
    ports(m, 7.4, -22, 10, 2.4)
    bell(m, -27.4, 3.4, 6.4, 2.9, 5)
    lights(m, -10, 11.2, -22.4)
    return m


def frigate():
    """The Concord's workhorse in dress uniform: two pairs of vanes, a long
    forked bow, three domes of light down the spine."""
    m = Hull(81, 37, 22, 0.47)
    vane(m, (25, 4.4), (20, 14), (5, 17.4), 3.2, 7.0, 4.8, 4)
    vane(m, (-13, 6), (-20, 15), (-37, 17.4), 4.0, 7.0, 5.2, 4)
    hull(m, [(-37, 5.0, 2.4, 7.4, 12), (-24, 7.2, 1.2, 7.4, 14.4), (-4, 6.6, 1.4, 7.4, 14), (12, 6.4, 1.4, 7.4, 13.6), (25, 5.0, 2.4, 7.4, 12), (32, 3.6, 3.6, 7.4, 10.6)],
         ((-30, 1.0), (-9, 0.9), (8, 0.9), (21, 0.8)))
    m.prism([(40.4, 1.6), (37, 3.8), (28, 5.0), (26, 1.6)], 4.4, 10.8, W, bevel=1.2, under=1.0, trim=AU, tw=0.8)
    m.fill((m.X > 28) & (m.X < 37) & (m.AY < 1.6) & (np.abs(m.Z - 7.4) < 0.8), GL)
    m.anchor("muzzle", 40, 2)
    m.anchor("muzzle", 40, -2)
    bridge(m, -25, -11, 4.6, 14.2, 2, 3.4)
    mast(m, -22.6, 0, 20, 1.6)
    dome(m, 0, 0, 2.2, 14.0)
    turret(m, 9.4, 0, 14.0, 2.4, 6)
    turret(m, 19.4, 0, 13.0, 2.2, 6.4)
    gun(m, 18, 32.4, 6.8, 6.6, 1.0)
    # nacelles
    m.loft([(-38, 1.8, 4.4, 6.6, 9), (-30, 2.4, 3.8, 6.6, 9.8), (-16, 1.2, 5, 6.6, 8.4)], W, yc=10.4, top=2.2, bot=2.2)
    m.paint((np.abs(m.AY - 10.4) < 2.6) & (np.abs(m.X + 29) < 0.8), AU, only=(W,))
    m.fill((m.X < -37) & (np.hypot(m.AY - 10.4, m.Z - 6.6) < 1.5), GL)
    ports(m, 8.6, -34, 24, 3.6)
    bell(m, -40.4, 3.8, 7.4, 3.2, 5.4)
    bell(m, -40, 0, 12.0, 1.6, 4)
    lights(m, -26, 15.0, -34.4)
    return m


def destroyer():
    """A sceptre: a long lance of narrowing gold rings, a slim hull, two
    great vanes drawn back like a bow."""
    m = Hull(95, 37, 24, 0.49)
    m.loft([(6, 4.2, 4.4, 8.6, 13.4), (22, 2.6, 6, 8.8, 11.8), (40, 1.4, 7.4, 9, 10.6), (47, 0.6, 8.4, 9, 9.6)], S2, top=2.2, bot=2.2)
    for k, x in enumerate(np.arange(10, 45, 5.6)):
        r = 5.0 - k * 0.52
        q = np.hypot(m.Y, m.Z - 8.9)
        m.fill((np.abs(m.X - x) < 1.7) & (q < r), W)
        m.fill((np.abs(np.abs(m.X - x) - 1.6) < 0.5) & (q < r + 0.5), AU)
        m.fill((np.abs(m.X - x - 2.8) < 0.5) & (q < r - 0.8), GL)
    m.anchor("muzzle", 47, 0)
    m.fill((m.X > 46) & (np.hypot(m.Y, m.Z - 9) < 0.8), GL)
    vane(m, (-6, 6), (-12, 18), (-43, 16.8), 5.0, 7.6, 5.4, 6)
    vane(m, (-24, 5), (-30, 10), (-45, 10.4), 2.4, 12.0, 3.4, 3, rise=1.6)
    hull(m, [(-42, 5.0, 2.6, 8, 13), (-30, 7.2, 1.2, 8, 15.4), (-10, 7.0, 1.4, 8, 15.4), (4, 5.2, 2.4, 8, 14), (10, 4.2, 4, 8.6, 13)], ((-36, 1.0), (-19, 1.0), (0, 1.0)))
    bridge(m, -31, -15, 4.8, 15, 2, 3.4)
    mast(m, -28, 0, 21, 2.4)
    turret(m, -8, 0, 15.2, 2.5, 7)
    turret(m, -10, 5.2, 13.0, 1.9, 6)
    gun(m, 2, 14.4, 6.0, 6.8, 1.0)
    ports(m, 9.4, -38, 4, 3)
    ports(m, 5.0, -36, 0, 3, only=(N,))
    bell(m, -47, 4.0, 7.6, 3.5, 6)
    bell(m, -46.6, 0, 12.6, 1.9, 5)
    lights(m, -20, 13.6, -40)
    return m


def hauler():
    """State freight: a gold-banded spine between four sealed ivory vaults."""
    m = Hull(61, 33, 18, 0.43)
    for x0, x1 in ((2, 20), (-22, -4)):
        pts = [(x1, 3.4), (x1, 13.4), (x1 - 2.4, 15.8), (x0 + 2.4, 15.8), (x0, 13.4), (x0, 3.4)]
        m.prism(pts, 1.6, 12.4, W, bevel=1.4, under=1.0, trim=AU, tw=0.8)
        xm = (x0 + x1) / 2
        m.sheet(m.rect(x0 + 2.4, xm - 0.8, 5.4, 13.4), W2, 1)
        m.sheet(m.rect(xm + 0.8, x1 - 2.4, 5.4, 13.4), W2, 1)
        d = np.hypot(m.x2 - xm, m.a2 - 9.4)
        m.sheet(d < 2.6, AU, 2)
        m.ink(d < 1.7, N)
        m.ink(d < 0.8, GL)
        ports(m, 5.0, x0 + 2, x1 - 2, 14, gap=5)
    m.fill((m.X > -4) & (m.X < 2) & (m.AY < 12) & (np.abs(m.Z - 6) < 1.4), S2)
    hull(m, [(-26, 3.0, 2.4, 6.4, 11), (-12, 3.4, 1.6, 6.4, 13), (14, 3.4, 1.6, 6.4, 13), (22, 4.4, 1.6, 6.4, 13), (27, 3.0, 2.6, 6.4, 10.4), (30.4, 1.0, 4.6, 6.4, 7.8)], ((-24, 0.8), (-1, 1.0), (22, 0.8)))
    m.canopy([(19, 2.6, 10, 12, 14.6), (23, 3.4, 9.6, 11, 15), (27, 2.2, 8, 9.4, 11.4), (29, 0.9, 7, 8, 8.8)], AU, bows=(22.8,), rim=0.6)
    turret(m, -1, 0, 13, 1.8, 5)
    gun(m, 20, 29, 0, 3.2, 0.8)
    mast(m, -20, 0, 11.6, 5)
    bell(m, -30.2, 3.0, 6.4, 2.8, 5)
    m.loft([(-29, 1.6, 4, 6, 8), (-24, 2.2, 3.4, 6, 8.8), (-21, 1.6, 4, 6, 8)], W, yc=9, top=2.2, bot=2.2)
    m.fill((m.X < -28) & (np.hypot(m.AY - 9, m.Z - 6) < 1.3), GL)
    lights(m, 17, 14.6, -25)
    return m


def cruiser():
    """Three hulls and a colonnade: gun pods held out on arches either side
    of a long ivory nave."""
    m = Hull(117, 51, 36, 0.58)
    hull(m, [(-52, 7, 3, 10, 17), (-36, 10, 1.4, 10, 20), (-4, 10, 1.4, 10, 20.4), (20, 8.4, 2, 10, 19), (40, 5.4, 4, 10, 15.4), (54, 2.0, 7.4, 10, 12.4), (58.4, 0.7, 9, 10, 11)],
         ((-44, 1.3), (-22, 1.2), (6, 1.2), (30, 1.0), (42, 0.8)))
    # outer pods
    m.loft([(-26, 2.8, 5, 9, 13), (-14, 4.0, 4, 9, 14), (12, 3.8, 4.2, 9, 13.8), (22, 1.8, 6.4, 9, 11.4), (26, 0.7, 8, 9, 10)], W, yc=21.0, top=2.3, bot=2.3)
    near = np.abs(m.AY - 21) < 4.6
    for x in (-20, -4, 12):
        m.paint(near & (np.abs(m.X - x) < 0.9), AU, only=(W,))
    m.paint(near & (m.Z < 7.4), N, only=(W,))
    ports(m, 10.0, -18, 18, 23)
    for x in (-14, 4):                       # arches
        q = np.hypot((m.AY - 13.6) / 9.0, (m.Z - 8) / 7.4)
        m.fill((np.abs(m.X - x) < 1.8) & (q < 1.0) & (q > 0.76) & (m.Z > 8), W, only_empty=True)
        m.fill((np.abs(np.abs(m.X - x) - 1.7) < 0.6) & (q < 1.06) & (q > 0.9) & (m.Z > 8), AU)
        m.fill((np.abs(m.X - x) < 1.0) & (m.AY > 9) & (m.AY < 19) & (np.abs(m.Z - 8) < 1.0), GL, only_empty=True)
    vane(m, (-30, 8), (-38, 18), (-55, 20), 4.0, 9.0, 5.4, 4)
    vane(m, (34, 5.4), (30, 12), (18, 14.4), 2.6, 9.0, 4.4, 3)
    # nave: deckhouse, two-tier bridge, buttress fins
    m.prism([(16, 0), (13, 5), (6, 6.6), (-36, 6.6), (-40, 5), (-40, 0)], 19, 24.6, W, bevel=1.0, trim=AU, tw=0.9)
    ports(m, 22.0, -37, 12, 3, gap=3)
    bridge(m, -26, -8, 5.2, 24.4, 2, 4.2)
    mast(m, -23, 0, 32, 3.4)
    dome(m, -33, 0, 3.0, 24.4)
    turret(m, 9, 0, 24.4, 3.0, 9)
    turret(m, 24, 0, 18.6, 3.0, 10)
    turret(m, 36, 0, 16.4, 2.6, 8.4)
    turret(m, 6, 21, 13.6, 2.4, 9)
    turret(m, -12, 21, 13.8, 2.4, 9)
    gun(m, 42, 57.6, 2.6, 7.6, 1.2)
    ports(m, 11.4, -48, 40, 4)
    ports(m, 6.0, -46, 34, 4, only=(N,), gap=6)
    bell(m, -58, 4.8, 9.4, 4.3, 7)
    bell(m, -57.4, 0, 15.6, 2.4, 6)
    bell(m, -30.4, 21.0, 9, 2.8, 5)
    lights(m, -14, 24.4, -50)
    return m


def battleship():
    """A cathedral with broadsides: a wheel of light round its waist, four
    great vanes, spires, a fourfold gun deck to the bow."""
    m = Hull(141, 59, 40, 0.61)
    vane(m, (36, 8), (30, 25), (4, 28.6), 6.0, 10.0, 8.0, 6)
    vane(m, (-30, 11), (-38, 26), (-67, 28.4), 6.4, 10.0, 8.0, 6)
    hull(m, [(-64, 9, 3, 11, 19), (-46, 13, 1.4, 11, 23), (-10, 13, 1.2, 11, 24), (22, 12, 1.6, 11, 23), (44, 8.6, 3.4, 11, 19), (56, 6, 5, 11, 16)],
         ((-56, 1.6), (-34, 1.4), (8, 1.4), (30, 1.4), (46, 1.2)), top=2.6)
    # forked prow with the great beam between
    m.prism([(70.4, 2.4), (66, 6.0), (52, 8.4), (46, 2.4)], 6.4, 16.4, W, bevel=1.8, under=1.6, trim=AU, tw=1.1)
    m.fill((m.X > 48) & (m.X < 66) & (m.AY < 2.4) & (np.abs(m.Z - 11) < 1.2), GL)
    for x in (52, 57, 62):
        m.fill((np.abs(m.X - x) < 0.9) & (m.AY < 2.8) & (np.abs(m.Z - 11) < 2.4), AU2)
    m.anchor("muzzle", 70, 3)
    m.anchor("muzzle", 70, -3)
    wheel(m, -12, 25.6, 14.6, 4.0, 3.6, 8, 40)
    # deckhouses and spires
    m.prism([(28, 0), (24, 6), (16, 8.4), (-46, 9), (-52, 7), (-52, 0)], 22, 28, W, bevel=1.2, trim=AU, tw=1.1)
    ports(m, 25.2, -48, 22, 4, gap=3)
    bridge(m, -34, -8, 7.2, 28, 2, 4.8)
    for x, y in ((-40, 6), (-46, 4), (2, 5.4)):
        m.tube((x, y, 27), (x, y, 33), 1.6, W)
        m.tube((x, y, 32.6), (x, y, 38.4), 1.6, AU, r2=0.3)
        m.tube((x, y, 29.6), (x, y, 30.6), 1.9, AU2)
    dome(m, 5, 0, 3.4, 27.8)
    turret(m, 16, 0, 27.8, 3.6, 12)
    turret(m, 33, 0, 21.4, 3.8, 13)
    turret(m, 46, 0, 18.4, 3.0, 11)
    for x, y, z in ((18, 9.4, 20.6), (-24, 10.6, 21.4), (-48, 9.4, 20.4)):
        turret(m, x, y, z, 2.7, 8 if x > -40 else 7)
    ports(m, 13.0, -58, 42, 6, gap=4)
    ports(m, 7.0, -56, 38, 6, only=(N,), gap=6)
    bell(m, -70.4, 4.2, 11, 4.0, 7.4)
    bell(m, -70.4, 12.0, 9.0, 3.6, 7)
    bell(m, -69.8, 5.0, 17.4, 2.2, 6)
    m.loft([(-68, 2.8, 4, 9, 14), (-58, 4.2, 3, 9, 15), (-46, 2.4, 5, 9, 13)], W, yc=12, top=2.2, bot=2.2)
    m.paint((np.abs(m.AY - 12.4) < 4.4) & (np.abs(m.X + 60) < 1.2) & (m.Z < 15), AU, only=(W,))
    lights(m, -38, 23.6, -60)
    return m


def carrier():
    """A processional way for fighters: an open nave between two long wings,
    arches over it, ranks of craft drawn up on a lit deck."""
    m = Hull(131, 61, 32, 0.56)
    # wings
    m.loft([(-60, 7, 2, 9, 18), (-48, 9.4, 1, 9, 20), (30, 9.4, 1, 9, 20), (48, 7.4, 2, 9, 17), (60, 3.6, 4.6, 9, 13), (65, 1.2, 7, 9, 10.6)], W, yc=20, top=2.8, bot=2.6)
    m.paint((m.AY > 9) & (m.Z < 7.6), N, only=(W,))
    m.paint((m.AY > 9) & (np.abs(m.Z - 8.0) < 0.45), AU, only=(W, N))
    for x in (-52, -34, -14, 6, 26, 44):
        m.paint((m.AY > 9) & (np.abs(m.X - x) < 1.2) & (m.Z > 8), AU, only=(W,))
        m.paint((m.AY > 9) & (np.abs(m.X - x) < 0.5) & (m.Z > 8), AU2, only=(AU,))
    ports(m, 11.4, -56, 50, 26, gap=3)
    ports(m, 14.4, -54, 46, 24, gap=5)
    for x in (-24, -4, 16, 36):               # flank hangar mouths
        m.fill((np.abs(m.X - x) < 5) & (m.AY > 27) & (m.Z > 9.4) & (m.Z < 13.6), N2, only_solid=True)
        m.paint((np.abs(m.X - x) < 5) & (m.AY > 26) & (np.abs(m.Z - 13.8) < 0.5), GL, only=(W,))
    # nave deck
    deck = m.rect(-50, 52, -1, 12.6)
    m.fill(deck[:, :, None] & (m.Z > 2) & (m.Z < 7.4), S2)
    m.ink(deck & (m.a2 > 9.6) & (m.a2 < 10.8), GL)
    m.ink(deck & (m.a2 < 0.6), GL)
    m.ink(deck & (np.mod(np.floor(m.x2 / 1.12), 7) == 0) & (m.a2 > 0.8) & (m.a2 < 9), AU2)
    m.chevrons(deck & (m.x2 > 46), a=AU, b=N, w=2.2)
    for x in (30, 14, -2, -18):
        for y in (5.0,):
            m.loft([(x - 5, 1.0, 8.4, 10, 12), (x, 1.5, 8, 10, 12.6), (x + 6, 0.4, 9, 10, 10.8)], W, yc=y, top=2.2, bot=2.2)
            m.prism([(x + 1, y - 3.6), (x - 1, y + 3.6), (x - 4.4, y + 3.8), (x - 3.4, y), (x - 4.4, y - 3.8), (x - 2, y - 3.6)], 9, 10.4, W2)
            m.paint((np.abs(m.X - x - 1.6) < 1.2) & (np.abs(m.AY - y) < 1.2) & (m.Z > 11), "glass", only=(W,))
            m.paint((np.abs(m.X - x + 4.4) < 0.7) & (np.abs(m.AY - y) < 1.2), GL, only=(W,))
    # arches
    for x in (42, 22, 2, -18, -38):
        q = np.hypot(m.Y / 14.4, np.maximum(m.Z - 10, 0) / 12.4)
        m.fill((np.abs(m.X - x) < 1.6) & (q < 1) & (q > 0.84) & (m.Z > 10), W, only_empty=True)
        m.fill((np.abs(np.abs(m.X - x) - 1.6) < 0.6) & (q < 1.04) & (q > 0.88) & (m.Z > 10), AU)
        m.fill((np.abs(m.X - x) < 0.7) & (q < 0.86) & (q > 0.80) & (m.Z > 12), GL)
    # stern basilica
    m.prism([(-34, 0), (-36, 10), (-42, 14), (-58, 14), (-61, 11), (-61, 0)], 6, 22, W, bevel=1.6, trim=AU, tw=1.1)
    ports(m, 17, -58, -36, 8, gap=3)
    bridge(m, -56, -38, 8.0, 22, 1, 4.6)
    mast(m, -52, 0, 26, 5)
    for y, x in ((18, -44), (18, 34)):
        turret(m, x, y, 19.6, 3.0, 8 if x > 0 else 11)
    gun(m, 52, 64, 13.4, 8.4, 1.3)
    for p in ((-8, 0), (-6, 28), (-6, -28), (52, 0)):
        m.anchor("bays", *p)
    bell(m, -65.6, 22.4, 8.6, 4.6, 7)
    bell(m, -65.6, 13.6, 8.6, 3.2, 7)
    bell(m, -65.2, 4.6, 9.4, 4.2, 6)
    lights(m, 10, 26.0, -58)
    return m


def capital():
    """The seat of the Concord under way: a gold-tipped spire laid on its
    side, a wheel of palaces turning at the stern, vanes like open hands."""
    m = Hull(151, 65, 40, 0.62)
    vane(m, (14, 9), (8, 29), (-22, 31.4), 6.4, 11.0, 8.0, 7)
    vane(m, (32, 7), (28, 18), (10, 21), 3.4, 14.0, 5.0, 4, rise=1.6)
    hull(m, [(-72, 8, 3.4, 11.4, 19), (-56, 11, 1.8, 11.4, 23), (-20, 13, 1, 11.4, 25), (10, 12, 1.4, 11.4, 24.4), (32, 8.6, 3.4, 11.4, 20), (54, 4.4, 6.4, 11.4, 16), (68, 1.8, 9, 11.4, 13.4), (75, 0.6, 10.6, 11.4, 12.2)],
         ((-64, 1.4), (-30, 1.6), (-6, 1.4), (18, 1.4), (34, 1.2), (44, 1.0), (52, 0.9), (59, 0.8), (65, 0.7)), top=2.5)
    m.paint((m.X > 68), AU, only=(W, N))
    wheel(m, -46, 31.0, 12.4, 5.0, 4.4, 8, 48)
    d = np.hypot(m.X + 46, m.Y)                # palaces on the wheel
    a = np.arctan2(m.Y, m.X + 46)
    for k in range(16):
        t = (k + 0.5) * np.pi / 8
        px, py = -46 + 28.6 * np.cos(t), 28.6 * np.sin(t)
        q = np.hypot(m.X - px, m.Y - py)
        h = 19.4 + (k % 2) * 2.4
        m.fill((q < 2.5) & (m.Z > 13) & (m.Z < h), W)
        m.fill((q < 2.8) & (np.abs(m.Z - h) < 0.7), AU)
        m.paint((q < 2.7) & (np.abs(m.Z - 16.4) < 0.5) & (np.mod(np.floor((m.X + m.Y) / 1.24), 2) == 0), GL, only=(W,))
    # terraces and the high bridge
    m.prism([(28, 0), (24, 6.4), (14, 9), (-52, 9.4), (-58, 7), (-58, 0)], 23, 28, W, bevel=1.2, trim=AU, tw=1.1)
    ports(m, 25.6, -54, 24, 4, gap=3)
    bridge(m, -30, -2, 7.6, 28, 2, 4.8)
    for x, y in ((-36, 6.4), (-44, 5.4), (6, 5.4)):
        m.tube((x, y, 27), (x, y, 33.4), 1.7, W)
        m.tube((x, y, 33), (x, y, 39), 1.7, AU, r2=0.3)
        m.tube((x, y, 30), (x, y, 31), 2.0, AU2)
    dome(m, -47, 0, 4.0, 27.8)
    dome(m, 8, 0, 3.0, 27.8)
    turret(m, 18, 0, 27.6, 3.4, 12)
    turret(m, 33, 0, 20.4, 3.6, 13)
    turret(m, 45, 0, 18.0, 3.0, 11)
    turret(m, 2, 10.4, 22.4, 2.7, 9)
    turret(m, -16, 11.0, 22.8, 2.7, 9)
    gun(m, 52, 70.4, 4.4, 9.0, 1.5)
    ports(m, 13.6, -66, 40, 5, gap=4)
    ports(m, 7.6, -62, 34, 5, only=(N,), gap=6)
    bell(m, -75, 4.8, 9.4, 4.3, 7)
    bell(m, -74.6, 3.6, 16.6, 2.6, 6)
    lights(m, 0, 24, -70)
    return m


MODELS = {"vx_concord_fighter": fighter, "vx_concord_interceptor": interceptor, "vx_concord_raider": raider, "vx_concord_corvette": corvette,
          "vx_concord_frigate": frigate, "vx_concord_destroyer": destroyer, "vx_concord_cruiser": cruiser, "vx_concord_battleship": battleship,
          "vx_concord_carrier": carrier, "vx_concord_capital": capital, "vx_concord_hauler": hauler}
