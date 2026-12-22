"""Vharr warships in the fine style (fine_kit.py); built and exported by
fine_fleets.py. Grown more than built: near-black shells under overlapping
blood-red plates, thin glowing seams, scythes with bare metal edges, eyes.
Units are old voxels, x forward, port +y; the classes keep their old sizes.
"""
import numpy as np

import voxlib as V
from fine_kit import Hull

K, K2, R, R2, DK, GL, BL = "umbra_black", "umbra_black2", "war_red", "war_red2", "red_dark", "red_glow", "bare_metal"
HOT = ("vharr_halo", "vharr_ring", "red_glow", "engine_hot")


def curve(p0, p1, p2, n=48):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2 = (np.asarray(p, float) for p in (p0, p1, p2))
    return p0 * (1 - t) ** 2 + 2 * p1 * t * (1 - t) + p2 * t ** 2


def scythe(m, p0, p1, p2, w, z, th, segs=3, edge=1, tip=0.35, rise=0.0, plate=R, both=True, power=1.5,
           pal=(K, R2, BL, GL)):
    """Curved blade from root p0 to tip p2 in plan, bent by p1: a black body,
    red plates down its back, a bare cutting edge on one side (edge = +-1,
    0 for none) and a glowing seam beside it."""
    body_c, dark_c, edge_c, seam_c = pal
    c = curve(p0, p1, p2)
    px, py = m.x2, (m.a2 if both else m.y2)
    best = np.full(px.shape, 1e9)
    tt, side = np.zeros(px.shape), np.zeros(px.shape)
    n = len(c) - 1
    for k in range(n):
        a, b = c[k], c[k + 1]
        v = b - a
        u = np.clip(((px - a[0]) * v[0] + (py - a[1]) * v[1]) / (v @ v), 0, 1)
        dx, dy = px - a[0] - u * v[0], py - a[1] - u * v[1]
        d = np.hypot(dx, dy)
        on = d < best
        best = np.where(on, d, best)
        tt = np.where(on, (k + u) / n, tt)
        side = np.where(on, np.sign(v[0] * dy - v[1] * dx), side)
    wide = w * (1 - tt ** power) + 0.45
    q = np.clip(best / wide, 0, 1)
    body = best < wide
    zc = z + rise * tt
    hi = zc + th * (1 - 0.55 * tt) * np.sqrt(1 - q ** 2) * 0.62
    lo = zc - th * (1 - 0.55 * tt) * np.sqrt(1 - q ** 2) * 0.38
    m.fill(body[:, :, None] & (m.Z <= hi[:, :, None]) & (m.Z >= lo[:, :, None]), body_c)
    s = side * best / wide                                  # -1..1 across the blade
    if edge:
        m.ink(body & (s * edge > 0.52), edge_c)
        m.ink(body & (s * edge > 0.30) & (s * edge <= 0.44) & (tt > 0.08) & (tt < 0.94), seam_c)
    m.ink(body & (tt > 1 - tip * 0.4), edge_c)
    k = tt * segs * 1.12
    on = body & (s * (edge or 1) < 0.2) & (q < 0.84) & (np.mod(k, 1) > 0.14) & (tt < 0.9)
    m.sheet(on, dark_c, 1)
    m.ink(on & (np.mod(k, 1) > 0.78), plate)
    return body


def shell(m, st, n, top=2.3, bot=2.6, ridge=True, plate=R, x0=None, x1=None, zmin=None):
    """Body of overlapping carapace: a black loft, n red plates over its
    back, each lapping the next, with a hot line in the gaps."""
    mask = m.loft(st, K, top=top, bot=bot)
    xs = [s[0] for s in st]
    a, b = (min(xs) if x0 is None else x0), (max(xs) if x1 is None else x1)
    zw = np.interp(m.X[:, 0, 0], sorted(xs), [s[3] for s in sorted(st)])[:, None, None]
    u = (m.X - a) / (b - a) * n + m.AY * 0.045 * (n / max(b - a, 1)) * 6       # plates sweep back
    fr = np.mod(u, 1)
    hw = np.interp(m.X[:, 0, 0], sorted(xs), [s[1] for s in sorted(st)])[:, None, None]
    on = mask & (m.X > a) & (m.X < b) & (m.Z > (zw + 1.0 if zmin is None else zmin))
    # each plate tapers aft to a point, so the black shell shows between
    lap = m.AY < hw * (0.99 - 0.34 * np.clip((0.55 - fr) / 0.45, 0, 1))
    m.paint(on & lap & (fr > 0.14), R2)
    m.paint(on & lap & (fr > 0.80), plate)
    m.paint(on & (m.AY > hw * 0.52) & (m.AY < hw * 0.60) & (fr > 0.3) & (fr < 0.74), DK, only=(R2,))
    m.paint(on & (fr <= 0.07) & (m.Z > zw + 1.4), GL)
    if ridge:
        h = m.top()
        m.sheet((m.a2 < max(0.7, m.f * 1.6)) & (m.x2 > a + 1) & (m.x2 < b - 1) & (h > 0) & (np.mod(np.floor((m.x2 - a) / 1.6), 3) < 2), DK, 1)
    return mask


def eye(m, x, y, z, r, L=None, lid=K):
    """A slit eye in a black socket, both sides."""
    L = L or r * 2.2
    d = np.hypot((m.X - x) / L, (m.AY - y) / r)
    m.fill((d < 1.25) & (np.abs(m.Z - z) < r * 1.1), lid, only_solid=True)
    m.paint((d < 1.0) & (np.abs(m.Z - z) < r * 0.95), GL)


def orb(m, x, y, r, z=None):
    """A heart: glowing dome in a ring of black teeth."""
    d = np.hypot(m.x2 - x, (m.a2 if y else m.y2) - y)
    z = z if z is not None else float(m.top()[(d < r)].max()) if (d < r).any() else 0
    a = np.arctan2((m.a2 if y else m.y2) - y, m.x2 - x)
    m.fill((d < r * 1.3)[:, :, None] & (m.Z > z - 3) & (m.Z < z + 0.9), K)
    m.fill(((d < r * 1.3) & (d > r * 0.95) & (np.mod(np.floor(a / 0.393 + 0.5), 2) == 0))[:, :, None] & (m.Z > z) & (m.Z < z + 2.0), BL)
    dome = np.sqrt(np.maximum(r * r - d * d, 0)) * 0.62
    m.fill((d < r)[:, :, None] & (m.Z > z - 1) & (m.Z < (z + dome)[:, :, None]), "vharr_ring")
    m.ink((d < r) & (d > r * 0.72), GL)
    m.ink(d < r * 0.4, "engine_hot")


def spine(m, x, y, h, lean=-0.6, r=0.7, z=None):
    """Horn standing on the back, both sides."""
    if z is None:
        i, j = int(x / m.f + m.cx), int(y / m.f + m.cy)
        z = m.heights()[i, j] * m.f - 0.6
    m.tube((x, y, z), (x + lean * h, y, z + h), r, R2, r2=0.3, yside=bool(y))
    m.tube((x + lean * h * 0.7, y, z + h * 0.7), (x + lean * h, y, z + h), r * 0.5, BL, r2=0.3, yside=bool(y))


def gun(m, x0, x1, y, z, r=1.0):
    m.barrel(x0, x1, y, z, r, mat="gunmetal2", sleeve="gunmetal", brake="gunmetal2", hot=GL)


def bells(m, pts, L=4.0):
    for x, y, z, r in pts:
        m.bell(x, y, z, r, L, shell="gunmetal2", lip=R2, band=K, glow=HOT, rim="red_glow_dim")


def glows(m, z, only=(K,), step=1.4, gap=4, x0=-999, x1=999, y0=0.0):
    m.paint((np.abs(m.Z - z) < 0.45) & (np.mod(np.floor(m.X / step), gap) == 0) & (m.X > x0) & (m.X < x1) & (m.AY > y0), GL, only=only)


def tail(m, x, y, xt):
    for s in (1, -1):
        m.lamp(x, y * s, "lamp_red", 0.5)
        m.anchor("lights", x, y * s)
        m.anchor("lights", xt, 0) if s > 0 else None


def fighter():
    """A hooked jaw with an engine: two short scythes reaching forward."""
    m = Hull(25, 23, 12, 0.36)
    scythe(m, (-5, 2), (-2, 12.5), (9.6, 9.6), 2.7, 4.4, 4.2, 3, edge=-1)
    m.fin([(-10, 6), (-5, 6), (-9.4, 11), (-11.4, 11)], 2.6, 0.45, 0.9, R2, trim=K, tw=0.4)
    shell(m, [(-9, 2.2, 1.6, 4, 7), (-3, 3.2, 1, 4, 8), (3, 2.5, 1.4, 4, 7), (8, 1.2, 2.4, 3.8, 5), (11.4, 0.4, 3.2, 3.8, 4.4)], 4)
    eye(m, 5.0, 1.8, 4.9, 0.8, 2.2)
    gun(m, 3, 12, 0, 2.2, 0.6)
    gun(m, 1, 8, 5.4, 3.4, 0.6)
    bells(m, [(-12.2, 0, 4.4, 2.3)], 3.4)
    tail(m, -8, 10, -10)
    return m


def interceptor():
    """An arrowhead: a needle body, long blades swept flat back."""
    m = Hull(31, 23, 12, 0.38)
    scythe(m, (6, 1.2), (-2, 6.4), (-14.8, 10.8), 2.6, 4.2, 3.6, 4, edge=1)
    scythe(m, (-4, 1.4), (-8, 3.6), (-14.6, 5.6), 1.6, 6.4, 2.6, 2, edge=1, rise=1.5)
    shell(m, [(-12, 1.8, 1.8, 4, 6.4), (-5, 2.7, 1.2, 4, 7.6), (3, 2.0, 1.6, 4, 6.4), (10, 0.9, 2.8, 4, 5), (14.6, 0.3, 3.5, 4, 4.4)], 5)
    eye(m, 6.4, 1.3, 4.8, 0.7, 2.4)
    spine(m, -4, 0, 3.0)
    gun(m, 6, 14.8, 0, 2.4, 0.6)
    gun(m, -2, 4.6, 4.0, 3.0, 0.6)
    bells(m, [(-15.2, 0, 4.0, 2.3)], 3.6)
    tail(m, -13, 9.8, -11.6)
    return m


def raider():
    """Stag beetle: two great pincers in front of a humped shell."""
    m = Hull(45, 35, 18, 0.42)
    scythe(m, (-4, 6), (10, 21), (21.6, 6.6), 3.7, 6.2, 6.4, 5, edge=-1)
    scythe(m, (-8, 5), (-12, 14), (-21.4, 15.4), 2.8, 6.0, 4.6, 3, edge=1)
    shell(m, [(-19, 5.0, 2, 6, 11), (-10, 7.6, 1, 6, 14.6), (0, 7.0, 1.2, 6, 14), (8, 4.4, 2, 6, 10.6), (15, 2.2, 3.4, 6, 8), (19, 1.0, 4.4, 6, 7)], 5)
    eye(m, 11, 3.0, 7.4, 1.1, 2.8)
    for x in (-13, -7, -1):
        spine(m, x, 3.4, 3.6)
    orb(m, -6, 0, 2.0)
    gun(m, 8, 21.4, 2.2, 3.6, 0.9)
    m.barrel(-1, 13, 11.6, 9.0, 0.8, mat="gunmetal2", sleeve="gunmetal", hot=GL)
    glows(m, 3.2, x0=-16, x1=6)
    bells(m, [(-22.4, 3.0, 6.0, 2.9)], 4.6)
    tail(m, -20, 13.6, -18)
    return m


def corvette():
    """A mantis: long mandibles folded along a waisted thorax."""
    m = Hull(53, 31, 16, 0.42)
    scythe(m, (4, 3), (12, 14.6), (26.4, 4.2), 2.7, 6.0, 5.0, 4, edge=-1)
    scythe(m, (-9, 5), (-16, 14), (-26.0, 14.6), 3.1, 5.4, 5.0, 3, edge=1)
    scythe(m, (-3, 5), (-7, 12.6), (-15, 14.6), 2.0, 7.4, 3.4, 2, edge=1)
    shell(m, [(-23, 4.6, 1.8, 5.6, 9.6), (-14, 6.4, 1, 5.6, 12.6), (-6, 4.2, 1.8, 5.6, 9.6), (0, 3.4, 2.2, 5.6, 8.8), (6, 5.0, 1.6, 5.6, 11.4), (14, 3.6, 2.2, 5.6, 9.6), (21, 1.4, 4, 5.6, 7)], 8)
    eye(m, 14.6, 2.6, 7.0, 1.0, 2.6)
    for x in (-18, -12):
        spine(m, x, 2.6, 3.4)
    orb(m, 5.6, 0, 1.8)
    gun(m, 10, 26.4, 0, 3.0, 0.8)
    gun(m, -4, 10, 9.4, 8.2, 0.8)
    glows(m, 3.0, x0=-20, x1=16)
    bells(m, [(-26.4, 6.2, 5.0, 2.4), (-25, 0, 6.4, 2.9)], 4.4)
    tail(m, -23, 13.6, -21)
    return m


def frigate():
    """A wasp in armour: helmeted head, two pairs of raked blades."""
    m = Hull(73, 41, 28, 0.48)
    for a, b, c, z in (((13, 7), (6, 19), (-9, 20.4), 9.0), ((-7, 8), (-15, 20), (-31, 20.0), 9.4)):
        scythe(m, a, b, c, 3.9, z, 7.4, 4, edge=1)
    scythe(m, (19, 4), (27, 13), (36.0, 4.4), 2.5, 8.0, 5.4, 3, edge=-1)
    shell(m, [(-33, 6.4, 2.6, 9, 16), (-22, 9.4, 1.4, 9, 20), (-6, 9.8, 1.2, 9, 21), (8, 8.0, 2, 9, 18.6), (15, 5.4, 3, 9, 15), (21, 6.4, 2.4, 9, 17), (29, 4.0, 4, 8.6, 13), (34, 1.4, 6, 8.4, 9.8)], 9)
    eye(m, 28, 3.4, 9.6, 1.4, 3.4)
    for x in (-26, -16, -6, 4):
        spine(m, x, 4.6, 6.0 if x < 0 else 4.6)
    orb(m, -11, 0, 3.0)
    m.vent(-27, -19, 1.4, 3.4, slat=K2, gap=GL, step=0.96)
    gun(m, 18, 36.2, 0, 4.4, 1.1)
    gun(m, 14, 34, 4.0, 5.4, 0.9)
    glows(m, 5.0, x0=-30, x1=26)
    bells(m, [(-36.4, 0, 9.4, 4.0), (-36, 6.6, 6.4, 2.8)], 5.4)
    tail(m, -27, 18.6, -31)
    return m


def destroyer():
    """A stinger: one long lance ribbed with hot rings, a barbed abdomen."""
    m = Hull(93, 41, 24, 0.5)
    m.loft([(8, 4.0, 4, 8, 13), (24, 2.8, 5, 8.4, 12), (40, 1.7, 6.4, 8.6, 10.8), (46, 0.8, 7.6, 8.6, 9.6)], K2, top=2.2, bot=2.2)
    for k, x in enumerate(np.arange(11, 43, 5.0)):
        r = 4.6 - k * 0.42
        q = np.hypot(m.Y, m.Z - 8.5)
        m.fill((np.abs(m.X - x) < 1.4) & (q < r), R)
        m.fill((np.abs(m.X - x + 1.0) < 0.5) & (q < r + 0.4), R2)
        m.fill((np.abs(m.X - x - 2.0) < 0.5) & (q < r - 0.9), GL)
        m.tube((x, r - 0.5, 8.5), (x - 4.5, r + 2.6, 8.5), 0.7, R2, r2=0.3)
    for a, b, c, w in (((-2, 7), (-10, 19), (-27, 20.4), 3.8), ((-18, 8), (-26, 19), (-46, 19.6), 4.0), ((4, 4), (14, 11), (25, 9.4), 2.3)):
        scythe(m, a, b, c, w, 8.0, 6.6, 4, edge=1 if c[0] < 0 else -1)
    shell(m, [(-43, 6.0, 2.4, 8, 14), (-32, 9.0, 1.2, 8, 17.6), (-16, 9.4, 1, 8, 18.4), (0, 7.0, 1.8, 8, 16), (10, 4.4, 3.4, 8, 13)], 7)
    eye(m, 5.4, 4.6, 10.0, 1.3, 3.2)
    for x in (-37, -28, -19, -10):
        spine(m, x, 5.0, 4.8)
    orb(m, -14, 0, 3.0)
    m.vent(-38, -26, 1.4, 3.6, slat=K2, gap=GL, step=1.0)
    m.anchor("muzzle", 46.2, 0)
    m.fill((m.X > 45) & (np.hypot(m.Y, m.Z - 8.6) < 0.8), GL)
    gun(m, 6, 26, 5.0, 5.0, 1.0)
    glows(m, 4.4, x0=-40, x1=6)
    bells(m, [(-46.4, 0, 8.4, 4.2), (-46, 6.4, 6.4, 3.0)], 5.6)
    tail(m, -42, 18.4, -41)
    return m


def hauler():
    """A gorged tick: ribs clasped round four pairs of glowing brood sacs."""
    m = Hull(61, 33, 22, 0.44)
    for k, x in enumerate((13, 2, -9, -20)):
        r = (5.0, 5.6, 5.6, 5.0)[k]
        for s in (1,):
            q = np.sqrt(((m.X - x) / 5.6) ** 2 + ((m.AY - 9.0) / r) ** 2 + ((m.Z - 7.4) / 6.6) ** 2)
            m.fill(q < 1, DK)
            v = np.sin(m.X * 1.1 + k) + np.sin(m.AY * 1.3 + m.Z * 0.7) + np.sin(m.Z * 1.2 - m.X * 0.5)
            m.paint((q < 1.01) & (q > 0.8) & (np.abs(v) < 0.16), GL)
            m.paint((q < 1.01) & (q > 0.8) & (v > 2.0), "vein")
    for x in (19, 7.6, -3.4, -14.4, -25.4):
        e = np.hypot(m.AY / 16.0, np.maximum(m.Z - 5, 0) / 12.6)
        m.fill((np.abs(m.X - x + np.abs(m.AY) * 0.16 - 1) < 1.3) & (e < 1) & (e > 0.8) & (m.Z > 2), K)
        m.fill((np.abs(m.X - x + np.abs(m.AY) * 0.16 - 1) < 0.8) & (e < 1.06) & (e > 0.9) & (m.Z > 4), R)
        m.tube((x - 1.4, 15.4, 5), (x - 4.6, 15.0, 1), 0.9, BL, r2=0.4)
    shell(m, [(-27, 4.0, 2, 7, 13), (-15, 4.4, 1.6, 7, 16), (8, 4.4, 1.6, 7, 16), (18, 6.0, 1.6, 7, 15), (25, 4.4, 2.8, 7, 11.6), (29.6, 1.6, 5, 7, 8.4)], 9)
    eye(m, 24.4, 3.6, 8.0, 1.1, 2.8)
    scythe(m, (20, 4), (26, 10), (30.0, 4.4), 1.9, 5.4, 4.0, 2, edge=-1)
    gun(m, 20, 29.6, 2.0, 3.4, 0.8)
    bells(m, [(-30.2, 0, 9.4, 3.0), (-30.2, 5.4, 6.0, 2.6)], 4.6)
    tail(m, -25, 14.4, -25)
    return m


def cruiser():
    """A centipede of a ship: armoured rings, three pairs of oars that cut,
    fanged forward."""
    m = Hull(117, 51, 30, 0.54)
    for (a, b, c, w) in (((26, 7), (18, 22), (0, 25.0), 4.2), ((4, 9), (-6, 25), (-26, 25.0), 4.6), ((-20, 10), (-30, 25), (-52, 24.4), 4.8)):
        scythe(m, a, b, c, w, 9.4, 8.2, 5, edge=1)
        scythe(m, (a[0] - 9, a[1] - 1), (b[0] - 7, b[1] - 6), (c[0] - 1, c[1] - 7), w * 0.55, 13.4, 4.0, 3, edge=1)
    scythe(m, (36, 5), (47, 16), (58, 5.4), 3.2, 9.0, 6.6, 4, edge=-1)
    shell(m, [(-54, 9, 3, 9.6, 18), (-42, 12.4, 1.6, 9.6, 21), (-18, 12.6, 1.2, 9.6, 22), (6, 11.4, 1.4, 9.6, 21), (24, 8.4, 2.4, 9.6, 18), (32, 6.2, 3.4, 9.6, 15.6), (39, 7.4, 2.8, 9.6, 17.6), (48, 4.6, 5, 9.4, 13.6), (55, 1.4, 7.4, 9.2, 10.6)], 13)
    eye(m, 47.6, 4.0, 10.6, 1.6, 4.0)
    # command hump with a crest of horns
    shell(m, [(-26, 3.6, 18, 20, 23), (-18, 6.0, 17, 20, 27), (-6, 6.0, 17, 20, 26.6), (4, 3.0, 17, 19, 22.4)], 4, ridge=False)
    glows(m, 22.6, only=(K, R, R2), gap=3, x0=-22, x1=2)
    orb(m, 13, 0, 3.6)
    orb(m, -36, 0, 3.6)
    for x in (-46, -30, 20, 28):
        spine(m, x, 6.0, 6.4)
    gun(m, 36, 58, 2.2, 5.0, 1.4)
    for x, y in ((24, 6.4), (4, 9.6), (-16, 10.0)):
        m.tube((x - 5, y, 16), (x - 5, y, 21.4), 2.7, K2)
        m.tube((x - 5, y, 20.4), (x - 5, y, 21.8), 2.0, R2)
        gun(m, x - 5, x + 8, y, 19.4, 1.1)
    glows(m, 5.4, x0=-50, x1=42)
    bells(m, [(-58.2, 4.6, 9.4, 4.0), (-58.2, 12.0, 7.4, 3.2)], 6.4)
    tail(m, -48, 23.0, -52)
    return m


def battleship():
    """A crab the size of a town: a broad plated carapace, crushing claws,
    two reactor hearts beating on its back."""
    m = Hull(141, 61, 40, 0.61)
    for a, b, c, w in (((-4, 16), (-16, 31), (-36, 30.0), 5.2), ((-26, 18), (-40, 31), (-64, 29.4), 5.6)):
        scythe(m, a, b, c, w, 10.0, 9.6, 5, edge=1)
    # claws: a thick arm, a hooked upper blade and a shorter one closing on it
    scythe(m, (18, 14), (38, 35), (60, 17), 6.4, 11.0, 12.0, 6, edge=-1, power=2.2)
    scythe(m, (40, 24), (56, 27.4), (69.6, 13), 4.2, 11.0, 9.0, 4, edge=-1)
    shell(m, [(-66, 12, 3, 11, 20), (-52, 19, 1.4, 11, 25), (-26, 22, 0.8, 11, 28), (0, 21, 1, 11, 28), (22, 16.4, 1.8, 11, 25), (36, 10, 3, 11, 20.6), (45, 8, 4, 11, 18), (54, 9.4, 3.4, 11, 20), (63, 6.0, 6, 11, 16), (70, 1.6, 9, 11, 12.4)], 11, top=2.5)
    eye(m, 60.6, 5.4, 12.4, 2.0, 4.6)
    # second carapace, hearts in its shoulders, a tower of horns between
    shell(m, [(-50, 7, 22, 26, 31), (-38, 11, 21, 25, 35), (-18, 11.4, 21, 25, 36), (2, 8, 21, 25, 33), (12, 3.4, 20, 24, 28)], 6, ridge=False)
    m.paint((m.Z > 27.4) & (m.Z < 28.6) & (m.X > -44) & (m.X < 8) & (np.mod(np.floor(m.X / 1.22), 4) < 2), GL, only=(K, R, R2))
    orb(m, 3, 15.0, 4.4)
    orb(m, -28, 0, 5.0)
    for x in (-44, -12, -2):
        spine(m, x, 5.4, 6.0 if x > -20 else 7.0, r=1.0)
    for x, y in ((-30, 17.4), (28, 9.0), (49, 5.0)):
        z = float(m.top()[int(x / m.f + m.cx), int(y / m.f + m.cy)])
        m.tube((x, y, z - 4), (x, y, z + 2.6), 3.6, K2)
        m.tube((x, y, z + 2), (x, y, z + 3.2), 2.6, R2)
        gun(m, x, x + 14, y, z + 1.0, 1.5)
    gun(m, 48, 70, 7.0, 7.4, 1.7)
    m.anchor("muzzle", 70, 0)
    glows(m, 6.0, x0=-60, x1=52, gap=5)
    m.vent(-63, -53, 3, 11, slat=K2, gap=GL, step=1.22, axis="y")
    bells(m, [(-70.4, 0, 11.4, 5.6), (-70.4, 10.6, 10.0, 4.4), (-69.4, 17.6, 7.4, 2.8)], 7.4)
    m.anchor("engine", -70.4, 0)
    tail(m, -58, 28.0, -66)
    return m


def carrier():
    """A hive under ribs: rows of young ships hang in the open between six
    pairs of armoured ribs, a brood queen's head in front."""
    m = Hull(131, 61, 34, 0.58)
    shell(m, [(-62, 11, 3, 10, 18), (-50, 13, 1.6, 10, 22), (0, 12.6, 1.4, 10, 22), (26, 12, 1.8, 10, 21.6), (38, 9, 3, 10, 18)], 9)
    # brood deck each side, lit from below
    deck = [(38, 9), (36, 24), (28, 27.4), (-50, 27.4), (-58, 22), (-58, 9)]
    m.prism(deck, 3, 7.4, K2, bevel=1.0, trim=DK, tw=1.0)
    dd = m.dist(deck)
    m.ink((dd > 1.4) & (np.mod(np.floor(m.x2 / 1.16), 9) == 0) & (m.a2 > 12), "red_glow_dim")
    # young fighters, two rows, hooked blades forward
    for x in (19.6, -4.0, -27.4, -49):
        y = 20.4
        near = np.abs(m.AY - y) < 6.4
        m.loft([(x - 7, 1.4, 8, 10.4, 13), (x - 1, 3.0, 7.6, 10.4, 15.4), (x + 5, 1.6, 8.4, 10.4, 13), (x + 9, 0.5, 9.8, 10.4, 11.4)], K, yc=y, top=2.2, bot=2.2)
        m.paint(near & (np.abs(m.X - x) < 5) & (m.Z > 12.0) & (np.mod(np.floor(m.X / 1.2), 3) != 0), R, only=(K,))
        m.paint(near & (np.abs(m.X - x + 7) < 0.8) & (m.Z > 8.6) & (m.Z < 13), GL, only=(K,))
        for s in (1, -1):
            pts = [(x - 2, y + s * 2.0), (x + 1.4, y + s * 6.0), (x + 7.4, y + s * 5.0)]
            for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
                m.tube((xa, ya, 10.4), (xb, yb, 10.4), 1.5, R2 if xb < x + 5 else BL, r2=1.2 if xb < x + 5 else 0.4)
    # ribs
    for x in (33, 9.6, -13.8, -37.2, -56):
        e = np.hypot(m.AY / 29.6, np.maximum(m.Z - 4, 0) / 22.6)
        c = m.X - x + (m.AY / 29.6) ** 2 * 5.0 - 2.0
        m.fill((np.abs(c) < 2.0) & (e < 1) & (e > 0.83) & (m.Z > 2), K)
        m.fill((np.abs(c) < 1.4) & (e < 1.05) & (e > 0.9) & (m.Z > 4), R)
        m.fill((np.abs(c - 1.2) < 0.5) & (e < 1.05) & (e > 0.9) & (m.Z > 4), R2)
        m.paint((np.abs(c) < 2.1) & (e < 0.84) & (e > 0.78) & (m.Z > 6), GL)
        m.tube((x - 3.0, 28.8, 6), (x - 7.4, 28.0, 1.0), 1.5, BL, r2=0.5)
    # head with the gate between its jaws
    scythe(m, (36, 9), (52, 26), (65, 9), 5.0, 10.0, 9.0, 5, edge=-1)
    shell(m, [(34, 7, 4, 10, 17), (41, 11, 2.4, 10, 20), (50, 9.4, 3, 10, 19), (58, 5, 6, 10, 14.6), (63.4, 1.4, 8.6, 10, 11.4)], 4)
    eye(m, 54, 6.4, 11.4, 1.9, 4.4)
    for y in (16, 21):
        for s in (1, -1):
            m.anchor("bays", 34, y * s)
    orb(m, 8, 0, 4.0)
    orb(m, -30, 0, 4.0)
    for x in (-52, -42, -8, 22):
        spine(m, x, 5.6, 7.0, r=0.9)
    gun(m, 50, 64.6, 0, 5.4, 1.4)
    for x in (30, -2, -20):
        z = float(m.top()[int(x / m.f + m.cx), int(0 / m.f + m.cy)])
        m.tube((x, 0, z - 3), (x, 0, z + 2.6), 3.0, K2, yside=False)
        gun(m, x, x + 9, 0, z + 1.4, 1.3)
    bells(m, [(-65.4, 4.6, 10.4, 4.2), (-65.4, 12.4, 8.4, 3.4)], 7.0)
    tail(m, -56, 25.0, -60)
    return m


def capital():
    """The crown of the swarm: a spined lance rising out of enormous
    pincers, a heart the size of a frigate, blades in three ranks."""
    m = Hull(151, 71, 40, 0.625)
    for a, b, c, w in (((10, 14), (-2, 33), (-24, 35.0), 5.2), ((-14, 16), (-28, 35), (-50, 35.0), 5.8), ((-38, 16), (-50, 33), (-73, 34.0), 5.8)):
        scythe(m, a, b, c, w, 11.0, 10.0, 6, edge=1)
        scythe(m, (a[0] - 10, a[1] - 3), (b[0] - 9, b[1] - 10), (c[0] - 1, c[1] - 11), w * 0.5, 17.0, 5.0, 3, edge=1, rise=3)
    scythe(m, (18, 11), (40, 40), (72, 13), 6.4, 11.0, 12.0, 8, edge=-1, power=2.0)
    # lance
    m.loft([(28, 6, 5, 11, 18), (50, 4, 7, 11, 16), (68, 2.2, 9, 11.4, 14), (75, 0.9, 10.6, 11.6, 12.6)], K2, top=2.2, bot=2.2)
    for k, x in enumerate(np.arange(32, 70, 6.2)):
        r = 6.6 - k * 0.62
        q = np.hypot(m.Y, m.Z - 11.4)
        m.fill((np.abs(m.X - x) < 1.8) & (q < r), R)
        m.fill((np.abs(m.X - x + 1.3) < 0.6) & (q < r + 0.5), R2)
        m.fill((np.abs(m.X - x - 2.5) < 0.6) & (q < r - 1.0), GL)
        m.tube((x, 0, 11.4 + r - 0.6), (x - 5, 0, 13.4 + r + 2.6), 0.9, R2, r2=0.4, yside=False)
    m.anchor("muzzle", 75, 0)
    m.fill((m.X > 73.6) & (np.hypot(m.Y, m.Z - 11.6) < 1.0), GL)
    shell(m, [(-70, 13, 3, 11, 21), (-56, 18, 1.4, 11, 26), (-30, 19.4, 0.8, 11, 28), (-4, 17.4, 1, 11, 27), (14, 13, 2, 11, 24), (28, 8, 4, 11, 19.6), (36, 5, 6, 11, 16.6)], 12, top=2.5)
    eye(m, 22, 9.0, 13.4, 1.9, 5.0)
    # the citadel: a second shell with the heart set in it
    shell(m, [(-58, 6, 22, 26, 30), (-46, 10, 21, 25, 34), (-24, 11, 21, 25, 35.4), (-6, 8.6, 21, 25, 32.6), (6, 3.4, 20, 24, 27.6)], 7, ridge=False)
    m.paint((m.Z > 26.8) & (m.Z < 28.2) & (m.X > -54) & (m.X < 2) & (np.mod(np.floor(m.X / 1.25), 4) < 2), GL, only=(K, R, R2))
    orb(m, -25, 0, 6.0)
    for x in (-50, -40, -8):
        spine(m, x, 5.0, 6.0, r=1.0)
    for x, y in ((24, 6.0), (-24, 14.6), (2, 12.4)):
        z = float(m.top()[int(x / m.f + m.cx), int(y / m.f + m.cy)])
        m.tube((x, y, z - 4), (x, y, z + 2.8), 3.6, K2)
        m.tube((x, y, z + 2), (x, y, z + 3.4), 2.6, R2)
        gun(m, x, x + 13, y, z + 1.0, 1.5)
    gun(m, 28, 57, 8.6, 9.0, 1.7)
    glows(m, 6.0, x0=-64, x1=26, gap=5)
    m.vent(-67, -58, 3, 12, slat=K2, gap=GL, step=1.25, axis="y")
    bells(m, [(-75, 0, 11.4, 6.0), (-75, 11.4, 10.0, 4.8), (-74, 19.4, 7.4, 3.0)], 7.6)
    m.anchor("engine", -75, 0)
    tail(m, -68, 32.6, -70)
    return m


MODELS = {"vx_vharr_fighter": fighter, "vx_vharr_interceptor": interceptor, "vx_vharr_raider": raider, "vx_vharr_corvette": corvette,
          "vx_vharr_frigate": frigate, "vx_vharr_destroyer": destroyer, "vx_vharr_cruiser": cruiser, "vx_vharr_battleship": battleship,
          "vx_vharr_carrier": carrier, "vx_vharr_capital": capital, "vx_vharr_hauler": hauler}
