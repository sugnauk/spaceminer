"""The Oruun's own ships in the fine style (fine_kit.py): deep purple shells,
gold edges and soft gold light, with the swept crest their people wear. Units
are hull voxels, x forward, port +y. Built by fine_hulls.py:

    python3 art/voxel/pipeline/fine_hulls.py vx_ship_cantor vx_ship_chorale

  cantor   S  courier: a tuning fork, two long tines round the cockpit
  chorale  M  shield ship: a great standing ring round a slim hull
"""
import numpy as np

from fine_kit import Hull, pchip
from fine_small import cargo

P, P2, P3 = "oru_plum", "oru_plum2", "oru_plum3"
L, L2, PALE = "oru_lilac", "oru_lilac2", "oru_pale"
G, G2, GL, GL2 = "gold", "gold2", "oru_glow", "oru_glow2"
GLOW = (GL2, GL2, GL, "fire_white")
EDGE = {P2: P, P: L2, G2: G}


def horn(m, pts, r, tip=0.34, yside=True):
    """A crest horn through (x, y, z) points, thinning from r to nothing, its
    last `tip` pale."""
    pts = np.asarray(pts, float)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    u = np.linspace(0, s[-1], 30)
    c = np.stack([pchip(s, pts[:, k], u) for k in range(3)], 1)
    rr = r * (1 - (u / s[-1]) ** 1.5 * 0.86)
    for i in range(29):
        t = u[i] / s[-1]
        m.tube(c[i], c[i + 1], rr[i], PALE if t > 1 - tip * 0.5 else L if t > 1 - tip else P, r2=rr[i + 1], yside=yside)


def hoops(m, xs, w=0.7, z=2.0):
    """Gold bands round the hull, only on its own plates."""
    for x in xs:
        m.paint((np.abs(m.X - x) < w) & (m.Z > z), G, only=(P, P2, L2))


def bells(m, x0, y, z, r, length):
    m.bell(x0, y, z, r, length, shell=G2, lip=G, band=P2, glow=GLOW, rim=GL2)


def cabin(m, pts, z0, zs, z1, x0, x1):
    """A room out in the wing, standing proud of it like a drawn-out drop:
    plum sides from z0 to zs with a row of small lit windows, a rounded roof
    up to z1 with gold ribs and slits of light between them. pts its plan,
    x0 to x1 the part with windows."""
    d = m.dist(pts)
    t = np.clip(d / 8.0, 0, 1)
    hi = zs + (z1 - zs) * np.sqrt(1 - (1 - t) ** 2)
    m.prism(pts, z0 + 2.4 * (1 - np.clip(d / 3.0, 0, 1)), hi, P, bevel=0.0, under=0.0)
    q = m.a2 > 10
    m.paint(((d > -0.2) & (d < 1.4) & q)[:, :, None] & (np.abs(m.Z - zs + 4.4) < 0.5), G, only=(P,))
    m.paint(((d > -0.2) & (d < 1.4) & q)[:, :, None] & (m.Z < zs - 5), P2, only=(P,))
    pane = np.mod(m.x2 - x0, 3.6) > 1.1
    m.paint(((d > -0.2) & (d < 1.4) & q & (m.x2 > x0) & (m.x2 < x1) & pane)[:, :, None] & (m.Z > zs - 3.3) & (m.Z < zs - 0.7), GL, only=(P,))
    rib = np.mod(m.x2 - x0, 7.2) < 1.0
    m.ink((d > 1.6) & q & (m.x2 > x0) & (m.x2 < x1 + 1) & rib, G, only=(P,))
    m.ink((d > 2.4) & (d < 3.6) & q, L2, only=(P,))
    m.ink((d > 4.8) & (d < 6.4) & q & (m.x2 > x0) & (m.x2 < x1) & ~rib, GL, only=(P,))


def cantor():
    m = Hull(114, 76, 33, 0.5)
    # rear wings: a gold edge, a purple plate and a raised lilac one inside it
    wing = [(-2, 5), (-9, 15), (-19, 26.5), (-35, 36.8), (-37.5, 36.6), (-32, 26), (-29, 15), (-31, 5)]
    m.prism(wing, 7.0, 10.4, G2, bevel=0.9, under=1.2)
    d = m.dist(wing)
    m.ink((d > 0) & (d < 1.7), G)
    m.sheet(np.where(d > 1.7, d - 1.7, -1.0), P, 1)
    inner = [(-8, 8), (-12.5, 15), (-19.5, 22.6), (-27.6, 27.4), (-26.4, 19), (-25.4, 8)]
    di = m.dist(inner)
    m.prism(inner, 9.5, 12.6, P, bevel=0.8, trim=L, tw=1.0)
    m.ink((di > 1.2) & (np.abs(m.x2 + m.a2 * 0.45 + 13.6) < 1.1), G)
    m.ink((di > 1.2) & (np.abs(m.x2 + m.a2 * 0.45 + 16.6) < 0.5), GL)
    # shoulders the tines grow from
    m.prism([(13, 4), (12, 15), (4, 20.4), (-6, 19), (-12, 11), (-13, 4)], 4.4, 11.6, P2, bevel=2.2, under=2.2)
    # the two tines: deep blades, lilac along the back, gold and lit inside
    out = [(-5, 14), (3, 20.6), (12, 23.6), (56, 16.8)]
    ins = [(56, 16.0), (24, 16.4), (15, 15.0), (8, 11), (-3, 9)]
    tine = out + ins
    dt = m.dist(tine)
    hi = np.interp(m.x2, [-5, 6, 16, 56], [11, 14.0, 14.0, 8.8])
    lo = np.interp(m.x2, [-5, 6, 16, 56], [4.4, 2.4, 2.4, 7.0])
    m.prism(tine, lo, hi, P, bevel=1.7, under=1.7)
    m.ink((dt > 0) & (m.a2 > 11) & (m.x2 > 0) & (dt < 9), P)
    mid = np.interp(m.x2, [-5, 5, 13, 24, 56], [11.5, 16.2, 19.3, 19.0, 16.4])
    m.sheet((dt > 0.9) & (np.abs(m.a2 - mid - 0.8) < 1.1) & (m.x2 < 29) & (m.x2 > 1), L, 1)
    m.sheet((dt > 0.5) & (m.x2 >= 29), G, 1)
    m.ink((dt > 1.1) & (np.abs(m.a2 - mid) < 0.5) & (m.x2 > 30) & (m.x2 < 53), GL)
    face = (m.AY < mid[:, :, None]) & (m.X > 14)
    zc = ((hi + lo) / 2)[:, :, None]
    m.paint(face & (np.abs(m.Z - zc) < 1.7), G, only=(P, P2))
    m.paint(face & (np.abs(m.Z - zc) < 0.55) & (m.X < 53), GL, only=(G,))
    m.paint((m.AY > 12) & (m.X > 2) & (m.Z < zc - 2.2) & (dt > -1)[:, :, None], P2, only=(P,))
    # collars where they leave the shoulders
    m.paint((np.abs(m.X - 9.5) < 0.8) & (m.AY > 11), G, only=(P, P2, L))
    # a cabin in either shoulder: the bed to port, the bells to starboard
    cabin(m, [(11, 5), (9.6, 18), (5.5, 22.8), (-3, 24.2), (-14, 23.8), (-20, 21.4), (-29, 13), (-31, 5)], 3.0, 11.6, 16.6, -16, 6)
    # the hull: a slim spindle with a gold keel line
    body = m.loft([(-35, 4.4, 4.5, 9, 14), (-24, 6.8, 2.6, 9, 17.4), (-8, 7.6, 2.0, 9, 18.6), (8, 7.0, 2.4, 9, 17.4), (20, 5.0, 2.4, 8.0, 14), (30, 2.8, 2.0, 7.6, 11.4),
                   (34, 1.8, 4.6, 8.0, 10.4), (38.5, 0.6, 7.6, 8.6, 9.4)], P, top=2.1, bot=2.1)
    m.paint(body & (m.Z < 7.0), P2, only=(P,))
    m.paint(body & (np.abs(m.Z - 8.2) < 0.55) & (m.X > 6), G, only=(P, P2))
    hoops(m, (-9.5, -26), 0.9)
    m.paint((np.abs(m.Z - 12.6) < 0.4) & (m.AY > 3) & (m.X > -24) & (m.X < -11) & (np.mod(np.floor(m.X / 1.2), 3) < 2) & (m.AY < 9), GL, only=(P,))
    m.ink(m.rect(28, 36, -1, 0.55), GL, only=(P,))
    # cockpit
    m.canopy([(-3, 3.4, 10, 15, 18.6), (3, 4.4, 9, 14.6, 21.0), (11, 4.2, 8, 13, 19.6), (19, 3.0, 7, 11, 15.4), (26, 1.0, 7, 9.6, 11.2)], G2, bows=(4, 13), rim=0.8)
    m.anchor("seat", 8, 0)
    # the crest: three horns swept back over the engines, a small pair under them
    horn(m, [(-9, 0, 16), (-20, 0, 21), (-33, 0, 27), (-45, 0, 31.6)], 3.5, yside=False)
    horn(m, [(-10, 3.4, 15), (-20, 7.4, 18.8), (-32, 12, 22.6), (-43, 15.4, 25.8)], 3.0)
    # engines
    m.prism([(-26, 0), (-27, 9.4), (-32, 10.8), (-37, 9.6), (-37, 0)], 4, 13.4, P2, bevel=1.4, under=1.4, trim=G2, tw=0.8)
    bells(m, -45, 6.0, 9.0, 4.6, 9.0)
    # guns under the tines' roots, clear of the blades
    m.barrel(12, 27, 9.8, 5.4, 0.9, mat=G2, sleeve=P2, brake=G, hot=GL)
    m.anchor("door", -6, -8)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(17, 20.6, -36)
    cargo(m, [(-22, 6), (-14, 6), (-4, 6)])
    return m


def chorale():
    m = Hull(130, 58, 53, 0.66)
    cx, zc, R = -12.0, 26.0, 25.4
    hz = 20.0
    # manta wings in two lobes, gold rimmed, lines of light following the edge
    for pts in ([(13.5, 5), (12.6, 14), (4, 20.4), (-6.4, 23.6), (-8, 16.8), (-19, 14.6), (-20, 5)], [(47, 2), (41, 9), (32, 16), (16, 22.4), (16.8, 17), (13.6, 14), (13.4, 5)]):
        d = m.dist(pts)
        m.prism(pts, 15.0, 20.4, G2, bevel=1.2, under=1.6)
        m.ink((d > 0) & (d < 1.6), G)
        m.sheet(np.where(d > 1.6, d - 1.6, -1.0), P, 1)
        m.ink((d > 3.2) & (d < 4.2) & (m.a2 > 8), GL, only=(P,))
    # rooms out in the wings, ahead of the ring and through it
    cabin(m, [(-3, 5), (-3, 19), (-20, 19), (-30, 12), (-32, 5)], 1.4, 19.0, 24.0, -24, -4)
    cabin(m, [(23, 5), (20.6, 17), (16.6, 22.4), (8, 24), (-1, 23.4), (-6, 21), (-6, 5)], 1.4, 20.6, 26.4, -2, 18)
    # the hull: long and slim, its widest under the ring, its keel deepest
    # under the bridge (the deck stands on it: hull_cut.gd)
    body = m.loft([(-46, 6.6, 12, hz, 27), (-34, 9.4, 9.4, hz, 31), (-14, 10.4, 8.4, hz, 32.4), (6, 10.0, 6.0, hz, 32), (22, 8.6, 1.6, hz - 2, 29), (30, 7.0, 1.8, hz - 3, 27.4),
                   (38, 5.4, 3.4, 17, 24.6), (44, 4.2, 7.6, 17.6, 23), (52, 2.6, 14.0, 18.4, 21), (64, 0.7, 17.4, 18.4, 19.2)], P, top=2.1, bot=2.2)
    m.paint(body & (m.Z < 16.4), P2, only=(P,))
    m.paint(body & (np.abs(m.Z - 17.6) < 0.6) & (m.X > 24), G, only=(P, P2))
    # rows of light down the back
    m.ink((np.abs(m.a2 - 4.4) < 0.7) & (m.x2 > 8) & (m.x2 < 21), GL, only=(P,))
    for x in (-24, -29, -34):
        m.ink((np.abs(m.x2 - x) < 0.7) & (m.a2 < 6.5), GL, only=(P,))
    hoops(m, (-40,), 1.0)
    m.paint((np.abs(m.Z - 24.4) < 0.7) & (m.AY > 5) & (m.X > -36) & (m.X < 22) & (np.mod(np.floor(m.X / 1.98), 3) < 2), GL, only=(P,))
    # crest
    horn(m, [(-24, 0, 29), (-36, 0, 36), (-49, 0, 43.5), (-61, 0, 49.6)], 4.4, yside=False)
    horn(m, [(-24, 6, 26), (-36, 12, 31), (-50, 18.4, 36), (-63, 23, 40)], 3.8)
    # the ring: a broad purple band, gold inside, lamps set in its face
    q = np.hypot(m.Y, m.Z - zc)
    a = np.arctan2(m.Z - zc, m.Y)
    w = 5.4
    dx = np.abs(m.X - cx)
    ring = (q < R) & (q > R - 4.2) & (dx < w - np.maximum(q - R + 1.6, 0) * 0.9)
    # four spokes hold it, two up, two down
    for s in (0.26 * np.pi, -0.26 * np.pi):
        c, si = np.cos(s), np.sin(s)
        m.tube((cx, 6 * c, zc + 6 * si), (cx, (R - 2) * c, zc + (R - 2) * si), 1.7, G2)
        m.tube((cx, 15 * c, zc + 15 * si), (cx, 17 * c, zc + 17 * si), 2.4, P)
    # the cradle it stands in: what is left of it when she is cut open
    foot = (dx < 5.0 - np.maximum(m.Z - 4, 0) * 0.1) & (m.AY < 23.6) & (m.Z > 1) & (m.Z < zc - np.sqrt(np.maximum(R ** 2 - m.Y ** 2, 0)) + 2)
    m.fill(foot, P)
    m.fill(foot & (dx > 3.6), G)
    m.fill(foot & (dx < 1.2), GL)
    m.fill(ring, P)
    m.fill(ring & (dx > w - 1.5), P2)
    m.fill(ring & (q < R - 2.8), G2)
    m.fill(ring & (q < R - 3.4) & (dx < 2.2), GL)
    m.fill(ring & (dx > w - 1.6) & (q < R - 2.8), G)
    seg = np.mod(a / (2 * np.pi) * 16 + 0.25, 1.0)
    m.paint(ring & (dx < 3.2) & (np.abs(seg - 0.5) < 0.09), GL, only=(P,))
    m.paint(ring & (np.abs(seg - 0.0) < 0.02), P3, only=(P, P2))
    # collar on the hull where the spokes meet it
    m.paint((dx < 3.0) & (q < 13), G2, only=(P, P2))
    m.paint((dx < 1.0) & (q < 13), GL, only=(G2,))
    # bridge near the tip of the nose
    m.canopy([(28, 2.6, 19, 24, 27), (33, 3.8, 18, 23, 28.4), (40, 3.3, 17, 21, 26), (47, 2.0, 17, 19.6, 22.6), (52, 0.8, 17, 18.8, 20)], G2, bows=(34, 41), rim=0.9)
    m.anchor("seat", 38, 0)
    # engines
    m.prism([(-38, 0), (-39, 10.6), (-44, 12.4), (-49, 11), (-49, 0)], 12, 26.4, P2, bevel=1.8, under=1.8, trim=G2, tw=1.0)
    bells(m, -59, 7.2, 19.4, 6.2, 11.0)
    m.barrel(26, 46, 13.2, 14.4, 1.3, mat=G2, sleeve=P2, brake=G, hot=GL)
    m.anchor("door", 4, -11)
    m.edges(EDGE, 1.3)
    m.anchor("tractor", 0, 0)
    m.nav(cx, 23.0, -48)
    cargo(m, [(-32, 6), (-22, 6), (4, 6)])
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (cantor, chorale)}
# old ships, kept with care: dust and seams, never rust
USED = {"cantor": (40, dict(dirt=0.6, chips=0.7, rust=0.0)), "chorale": (70, dict(dirt=0.6, chips=0.7, rust=0.0))}
