"""Umbra Works bombers in the fine style (fine_kit.py): flying wings, flat
facets and buried engines, after the shapes real stealth bombers settled on.
Umbra's own names and marks only. Units are hull voxels, x forward, port +y.

  flint      S  strike bomber: a knapped arrowhead of flat panes, vee tail
  hawkmoth   M  bay bomber: one clean triangle with a straight glowing back
  duskwing   M  deep raider: slate flying wing, single W, keel and beak
  strix      M  fast bomber: long chined nose, diamond wings, two big vanes
  nocturne   L  heavy bomber: a great black wing with a double sawtooth
"""
import numpy as np

import voxlib as V
from fine_fighters import slot
from fine_kit import Hull
from fine_small import cargo

K, K2, VI, SE = "umbra_black", "umbra_black2", "umbra_violet", "umbra_seam"
S1, S2, S3 = "gunmetal2", "war_gun2", "war_gun"


def thru(a, b, c):
    """Plane through three (x, y, z) points as (z0, per x, per |y|)."""
    A = np.array([[1, p[0], p[1]] for p in (a, b, c)], float)
    return tuple(np.linalg.solve(A, [p[2] for p in (a, b, c)]))


def panes(m, pts, faces, z0, crease=None, under=1.6, cw=0.35):
    """Solid over a polygon under a roof of flat panes. faces: (material,
    plane) with plane from thru(); the lowest pane wins, so they meet in
    straight folds, inked with `crease`. Returns (distance to rim, pane)."""
    d = m.dist(pts)
    z = np.stack([p[0] + p[1] * m.x2 + p[2] * m.a2 for _, p in faces])
    o = np.sort(z, 0)
    top, k = o[0], z.argmin(0)
    on = (d > 0) & (top > z0)
    m.fill(on[:, :, None] & (m.Z < top[:, :, None]) & (m.Z > (z0 + np.maximum(under - d, 0))[:, :, None]), faces[0][0])
    for i, (mat, _) in enumerate(faces):
        m.ink(on & (k == i), mat)
    if crease and len(faces) > 1:
        gx, gy = np.gradient(o[1] - o[0], m.f)
        m.ink(on & (o[1] - o[0] < cw * np.maximum(np.hypot(gx, gy), 0.05)), crease)
    return np.where(on, d, -1), k


def flying(m, pts, mats, z0, rise, top, crease=None, under=2.2):
    """Flying wing: every edge of the outline lifts its own flat pane inward
    at `rise` up to `top`, so notches and teeth fold cleanly. mats: one per
    edge, then one for the flat top. Returns the distance to the rim."""
    d = m.dist(pts)
    e = []
    for (x1, y1), (x2, y2) in zip(pts, list(pts[1:]) + [pts[0]]):
        t = np.clip(((m.x2 - x1) * (x2 - x1) + (m.a2 - y1) * (y2 - y1)) / max((x2 - x1) ** 2 + (y2 - y1) ** 2, 1e-9), 0, 1)
        q = np.hypot(m.x2 - x1 - t * (x2 - x1), m.a2 - y1 - t * (y2 - y1))
        e.append(q if y1 or y2 else q + 1e6)              # the centre line is no edge
    k = np.argmin(e, 0)
    hz = np.minimum(z0 + under + 0.6 + d * rise, top)
    m.fill((d > 0)[:, :, None] & (m.Z < hz[:, :, None]) & (m.Z > (z0 + np.maximum(under - d, 0))[:, :, None]), mats[-1])
    flat = z0 + under + 0.6 + d * rise >= top
    for i, mat in enumerate(mats[:-1]):
        m.ink((d > 0) & (k == i) & ~flat, mat)
    if crease:
        fold = np.zeros(k.shape, bool)
        for ax in (0, 1):
            fold |= k != np.roll(k, 1, ax)
        rim = flat & ((d - (top - z0 - under - 0.6) / rise) < m.f * 1.2)
        m.ink((d > 1.2) & ((fold & ~flat) | rim) & (m.a2 > 1), crease)
    return d


def seam(m, d, where, w=0.9, beat=13):
    """The violet hairline along an edge, with a live spark now and then."""
    e = (d > 0) & (d < w) & where
    m.ink(e, VI)
    m.ink(e & (np.mod(np.floor((m.x2 - m.a2) / 2), beat) == 0), SE)


def saw_doors(m, x0, x1, y0, y1, mat, line=VI, teeth=4.0, split=True):
    """Bay doors with zigzag ends, a hair proud of the hull."""
    y = m.a2
    zig = np.abs(np.mod(y, teeth) - teeth / 2)
    r = (m.x2 > x0 + zig) & (m.x2 < x1 - zig) & (y > y0) & (y < y1)
    m.sheet(r, mat, 1)
    rim = r & ((m.x2 < x0 + zig + 0.8) | (m.x2 > x1 - zig - 0.8) | (y > y1 - 0.7) | ((y < y0 + 0.7) & (y0 > 0)))
    m.ink(rim, line)
    if split:
        m.ink(r & ~rim & (np.abs(y - max(y0, 0) - (0 if y0 <= 0 else (y1 - y0) / 2)) < 0.4), "dark")
    m.keep |= r


def trough(m, x0, x1, y0, y1, z, tiles=True):
    """Open exhaust trench on the back: soot tiles, the glow at its head."""
    r = m.rect(x0, x1, y0, y1)
    m.fill(r[:, :, None] & (m.Z > z), "empty")
    m.ink(r, "soot")
    if tiles:
        m.ink(r & (np.mod(np.floor(m.x2 / 1.0), 4) == 0), VI)
    t = (m.x2 - x0) / (x1 - x0)
    m.ink(r & (t > 0.55), "engine_halo")
    m.ink(r & (t > 0.72) & (m.a2 > y0 + 0.6) & (m.a2 < y1 - 0.6), "engine_ring")
    m.fill(m.rect(x1 - 0.2, x1 + 1.0, y0, y1)[:, :, None] & (m.Z > z) & (m.Z < z + 2.2), "engine", only_solid=True)
    m.keep |= m.rect(x0 - 1, x1 + 1, y0 - 1, y1 + 1)


def windows(m, mask, frame=K2, glass="glass"):
    m.paint(mask, glass)
    m.paint(mask & (np.mod(np.floor((m.X * 0.8 + m.Z) / 1.2), 4) == 0), "engine_dim", only=(glass,))


def flint():
    """Knapped, not moulded: a black arrowhead of flat panes round a pointed
    glasshouse, grilled intakes, a wide flat exhaust and a vee tail."""
    m = Hull(88, 60, 26, 0.47)
    wing = [(20, 9), (-24, 28), (-32, 28.6), (-35, 26.4), (-15, 10), (-10, 6)]
    le = thru((20, 9, 4.2), (-24, 28, 4.2), (-8, 9, 9.0))
    te = thru((-35, 26.4, 4.2), (-15, 10, 4.2), (-8, 9, 9.4))
    d, _ = panes(m, wing, [(K, le), (S1, te)], 2.6, VI)
    seam(m, d, (m.x2 > -24) & (m.x2 < 14))
    m.cut((np.abs(m.x2 + m.a2 * 1.25 + 0.5) < 0.4) & (d > 1) & (m.a2 > 14), 1, K2)
    body = [(43, 0), (8, 14.6), (-14, 13), (-31, 11.5), (-38, 0)]
    A = (13, 0, 18.6)
    f = [(K, thru((43, 0, 5), (8, 14.6, 5.6), (15, 3.2, 17.6))),
         (S1, thru((43, 0, 5.4), (43, 5, 5.4), (17, 0, 18.4))),
         (S2, thru((8, 14.6, 5.6), (-31, 11.5, 5.6), (10, 3, 18.0))),
         (K, thru(A, (13, 5, 18.6), (-38, 0, 6.8))),
         (K2, thru((-14, 13, 7.4), (10, 5, 15.6), (-38, 3, 6.0)))]
    d, k = panes(m, body, f, 1.6, VI)
    seam(m, d, m.x2 > 8)
    # glasshouse: four flat windows in heavy frames
    for lo, hi, a in ((13.4, 17.2, 0), (13.0, 16.6, 1)):
        q = (m.Z > lo) & (m.Z < hi) & (m.X > 10.5) & (m.X < 27)
        q = q & (m.AY < 1.9) if a == 0 else q & (m.AY > 2.6) & (m.X - 10.5 > (hi - m.Z) * 0.4)
        windows(m, q)
    m.anchor("seat", 15, 0)
    # grilled intakes either side of the glasshouse
    m.vent(1.5, 8, 6.2, 11.4, slat="gunmetal", gap="dark", step=0.94)
    g = m.rect(1.5, 8, 6.2, 11.4)
    m.ink(g & (np.mod(np.floor(m.a2 / 0.94), 3) == 0), S1)
    m.ink(m.rect(0.9, 8.6, 5.6, 12) & ~g, VI)
    saw_doors(m, -20, -3, -1, 4.6, S2, teeth=3.0)
    m.fin([(-23, 8), (-36, 23.4), (-42.6, 23.4), (-37, 8)], 2.4, 0.62, 1.4, K, trim=VI, tw=0.6)
    # beaver-tail exhaust
    r = (m.X < -29.5) & (m.AY < 9.6) & (m.AY > 1.0)
    m.fill(r & (m.Z > 4.4) & (m.Z < 6.6), "empty")
    m.fill((np.abs(m.X + 29.2) < 0.7) & (m.AY < 9.6) & (m.Z > 4.4) & (m.Z < 6.6), "engine")
    m.ink((m.x2 < -29.5) & (m.a2 < 9.6) & (m.a2 > 1.0) & (m.top() < 5.4), "soot")
    m.ink((m.x2 < -29.5) & (m.a2 < 9.6) & (np.mod(np.floor(m.a2 / 0.94), 3) == 0) & (m.top() < 5.4), VI)
    for s in (1, -1):
        m.anchor("engine", -36, 5 * s)
    m.tube((36, 1.6, 4.2), (43.4, 1.6, 4.2), 0.5, "steel2")
    m.fill((m.X > 24) & (m.X < 28.4) & (np.abs(m.AY - 4) < 0.9) & (np.abs(m.Z - 3.6) < 0.9), SE)
    for s in (1, -1):
        m.anchor("muzzle", 28, 4 * s)
    m.anchor("muzzle", -11, 0)
    m.ink(m.dist([(-18, 18), (-23.5, 23), (-26.5, 23), (-21, 18)]) > 0, "orange")
    m.anchor("door", 4, -13)
    m.anchor("tractor", -6, 0)
    m.nav(-27.5, 27.2, -36.5)
    cargo(m, [(-22, 8), (-12, 9), (-4, 9)])
    return m


def hawkmoth():
    """One triangle, dead flat along the back: panes folded up to a long
    keystone, the whole trailing edge one line of buried fire."""
    m = Hull(84, 110, 22, 0.52)
    tri = [(41, 0), (39, 2.2), (-31, 53.6), (-37, 53.6), (-37, 0)]
    le = thru((41, 0, 5), (-34, 54.6, 5), (-6, 8, 13.4))
    af = thru((-37, 0, 7.4), (-37, 40, 7.4), (-8, 0, 13.6))
    out = thru((-37, 54, 5.0), (-2, 30, 5.6), (-24, 20, 12.0))
    d, k = panes(m, tri, [(K, le), (S1, af), (S2, out)], 2.8, VI, under=2.4)
    seam(m, d, m.x2 > -30, 1.2)
    # inner triangle, a shallow step up
    key = [(24, 0), (-16, 27), (-26, 27), (-26, 0)]
    dk = m.dist(key)
    m.sheet(dk, K2, 2, trim=VI, tw=0.6)
    m.ink((dk > 5.4) & (dk < 6.0), S3)
    for c in (8, -8):
        m.cut((np.abs(m.x2 + m.a2 * 0.7 - c) < 0.45) & (d > 2) & (dk < 0), 1, "dark")
    # moth marks: broken chevrons on the outer panes
    for o in (0, 5, 10):
        q = np.abs(m.x2 + (m.a2 - 34) * 0.72 + 17 + o * 0.7) < 0.7
        m.ink(q & (np.abs(m.a2 - 34) < 7 - o * 0.45) & (d > 2), S3 if o else VI)
    # spine and keystone cockpit
    sp = [(34, 0), (22, 5.4), (-20, 7.4), (-30, 4), (-30, 0)]
    f = [(K, thru((34, 0, 7), (22, 5.4, 9), (12, 2.6, 18.4))), (S1, thru((22, 5.4, 10), (-20, 7.4, 13), (0, 2.6, 18.4))),
         (S2, thru((12, 0, 18.4), (12, 5, 18.4), (-30, 0, 13.6))), (S2, thru((34, 0, 7.4), (34, 5, 7.4), (15, 0, 18.4)))]
    panes(m, sp, f, 5, VI)
    windows(m, (m.X > 12) & (m.X < 27) & (m.Z > 12.4) & (m.Z < 17.4) & (np.abs(m.AY - 2.4) > 0.6) & (m.AY < 5))
    m.anchor("seat", 17, 0)
    saw_doors(m, -22, 3, 9.4, 15.2, S2)
    m.anchor("muzzle", -8, 12)
    m.anchor("muzzle", -8, -12)
    # flush intakes on the leading edge
    for y in (13, 18):
        x = 41 - y * 1.37 - 7
        q = m.dist([(x + 3, y - 2), (x - 1, y + 2), (x - 5, y + 2), (x - 1, y - 2)])
        m.cut(q > 0, 3, "dark")
        m.ink((q > 0) & (q < 0.6), VI)
    # the burning back edge
    b = (m.X < -33.4) & (m.AY > 3) & (m.AY < 34) & (np.mod(m.AY - 3, 7.8) < 6.6)
    m.fill(b & (m.Z > 4.8), "empty")
    m.fill(b & (m.X > -34.6) & (m.Z > 4.8) & (m.Z < 7.0), "engine_ring", only_empty=True)
    m.ink((m.x2 < -34.6) & (m.a2 > 3) & (m.a2 < 34) & (m.top() < 5.4), "engine_halo")
    for y in (6.3, 14, 21.8, 29.6):
        for s in (1, -1):
            m.anchor("engine", -36, y * s)
    m.fill((m.X > 25) & (m.X < 30) & (np.abs(m.AY - 5.4) < 1.0) & (np.abs(m.Z - 4.4) < 0.9), SE)
    for s in (1, -1):
        m.anchor("muzzle", 30, 5.4 * s)
    m.ink(m.dist([(-24, 40), (-29, 45), (-32, 45), (-27, 40)]) > 0, "orange")
    m.anchor("door", 14, -12)
    m.anchor("tractor", 0, 0)
    m.nav(-33, 51.6, -35.6)
    cargo(m, [(-26, 32), (-24, 20), (2, 20)])
    return m


def duskwing():
    """The quiet one: slate instead of black, a beaked nose, a deep keel and
    a single W behind. Hardly a line on it that does not need to be there."""
    m = Hull(82, 110, 22, 0.52)
    wing = [(40, 0), (36.4, 2.6), (-5, 52.6), (-11, 53.6), (-13, 52), (0, 27), (-33, 1.5), (-34, 0)]
    d = flying(m, wing, (S3, S3, S2, S2, S2, S1, S1, S3), 3.6, 0.42, 10.6, K2)
    seam(m, d, m.x2 > -6, 1.0, 17)
    m.cut((np.abs(m.x2 + m.a2 * 0.82 - 17) < 0.4) & (d > 1.6) & (m.a2 > 20), 1, K2)
    # elevons along the W
    for a, b in ((30, 38), (40, 49)):
        q = (m.a2 > a) & (m.a2 < b) & (d > 0) & (m.x2 < 14 - m.a2 * 0.48)
        m.cut(q & (np.abs(d - 4.6) < 0.4), 1, "dark")
        m.cut(q & (d < 4.6) & ((m.a2 < a + 0.6) | (m.a2 > b - 0.6)), 1, "dark")
    # the centre body swells out of the wing, smooth
    m.loft([(-27, 1.5, 4, 7, 9.6), (-18, 7, 2.4, 7, 12.6), (-4, 11.4, 0.8, 7, 15.8), (12, 11, 0.4, 7, 17), (26, 6.4, 2, 7, 13), (35, 2.6, 4, 6, 9), (39.6, 0.6, 5, 5.8, 7)], S3, top=1.8, bot=1.9)
    # flush intakes: long slivers sunk either side of the hump
    q = m.dist([(14, 11), (9, 16.6), (-3, 18.4), (0, 12.4)])
    m.cut(q > 0, 4, "dark")
    m.ink((q > 0) & (q < 0.7), VI)
    m.keep |= q > -1
    # windscreen: two raked panes and a slit each side
    windows(m, (m.X > 20) & (m.X < 28) & (m.Z > 11) & (m.AY < 5.2) & (m.AY > 0.6))
    m.paint((m.X > 11) & (m.X < 18.6) & (np.abs(m.Z - 13.4) < 0.9) & (m.AY > 5) & (m.AY < 12), "glass")
    m.anchor("seat", 20, 0)
    saw_doors(m, -15, 7, -1, 4.6, S2)
    m.anchor("muzzle", -4, 0)
    trough(m, -17, -6, 10.4, 15.6, 7.0)
    for s in (1, -1):
        m.anchor("engine", -18, 13 * s)
    m.fill((m.X > 24.6) & (m.X < 28) & (np.abs(m.AY - 9) < 0.8) & (np.abs(m.Z - 5) < 0.8), SE, only_solid=True)
    for s in (1, -1):
        m.anchor("muzzle", 29, 9 * s)
    m.ink(m.dist([(4, 38), (-1, 43.4), (-4, 43.4), (1, 38)]) > 0, "orange")
    m.anchor("door", 6, -11)
    m.anchor("tractor", 0, 0)
    m.nav(-8, 51.8, -32)
    cargo(m, [(-10, 22), (0, 21), (10, 21)])
    return m


def strix():
    """The fast one: a long flat-edged nose, diamond wings and two great
    leaning vanes, with the exhaust laid in trenches along its back."""
    m = Hull(144, 90, 30, 0.55)
    wing = [(20, 9), (-15, 43), (-23, 43), (-50, 14), (-50, 9)]
    d, _ = panes(m, wing, [(K, thru((20, 9, 6), (-15, 43, 6), (-16, 12, 11.4))), (S1, thru((-23, 43, 6), (-50, 14, 6), (-18, 12, 11.4)))], 4, VI)
    seam(m, d, m.x2 > -15, 1.0)
    m.cut((np.abs(m.x2 + m.a2 * 1.03 - 16) < 0.45) & (d > 1.6), 1, "dark")
    m.cut((np.abs(m.x2 - m.a2 * 1.07 + 57) < 0.45) & (d > 1.6) & (m.a2 > 17), 1, "dark")
    # nacelles, faceted, with the trenches behind
    nac = [(14, 9), (10, 18), (-40, 20), (-57, 17), (-63, 11.5), (-57, 6)]
    f = [(S1, thru((14, 9, 9), (10, 18, 9), (3, 14, 17))), (S2, thru((10, 19.4, 9), (-40, 21, 9), (-10, 15.6, 17))),
         (K, (17, 0, 0)), (K, thru((-10, 10, 17), (-10, 14, 17), (-62, 12, 8.4)))]
    panes(m, nac, f, 3, VI)
    m.fill((m.X > 7.5) & (m.X < 15) & (m.AY > 10.6) & (m.AY < 16.6) & (m.Z > 6) & (m.Z < 11.6), "dark", only_solid=True)
    # fuselage: chined, a blade of a nose
    m.loft([(-58, 5, 4, 8, 11), (-40, 9, 2.4, 8, 15), (-10, 10.4, 1.4, 8, 17.4), (18, 9.4, 1.6, 8, 17), (36, 7.6, 3, 8, 14.6), (56, 3.8, 5, 7.6, 10.4), (71, 0.5, 7, 7.6, 8.2)], K, top=1.5, bot=1.5)
    m.paint((np.abs(m.Z - 8) < 0.45) & (m.X > 10) & (m.X < 69) & (m.AY < 12), VI, only=(K,))
    m.paint((m.X > 50) & (m.AY < 0.9) & (m.X < 66) & (m.Z > 8), S1, only=(K,))
    m.canopy([(16, 3.2, 12, 15, 18.4), (24, 4.6, 11, 14, 21), (33, 4.4, 10, 13, 20), (42, 2.6, 8, 11, 15.6), (48, 0.8, 7, 9.6, 11.4)], K2, bows=(25, 38), rim=0.8, top=1.8)
    m.anchor("seat", 31, 0)
    saw_doors(m, -8, 11, -1, 4.6, S2, teeth=3.0)
    saw_doors(m, -33, -12, -1, 4.6, S2, teeth=3.0)
    m.anchor("muzzle", 2, 0)
    m.anchor("muzzle", -22, 0)
    trough(m, -61, -44, 9.4, 15, 8.0)
    for s in (1, -1):
        m.anchor("engine", -62, 12.2 * s)
    m.fin([(-36, 8), (-53, 26), (-63, 26), (-66, 22), (-60, 8)], 18, 0.9, 1.9, S2, trim=VI, tw=0.8)
    # stern edge: teeth between the nacelles
    m.prism([(-52, 0), (-52, 7), (-60, 6), (-66, 0)], 5, 9.4, S1, bevel=1.2, trim=VI, tw=0.6)
    m.barrel(22, 37, 9.6, 5.4, 1.1, mat="gunmetal2", sleeve=K, brake=VI, hot=SE)
    m.ink(m.dist([(-12, 30), (-18, 36), (-22, 36), (-16, 30)]) > 0, "orange")
    m.anchor("door", 20, -9.5)
    m.anchor("tractor", 0, 0)
    m.nav(-19, 41.4, -63)
    cargo(m, [(-32, 26), (-14, 26), (2, 20)])
    return m


def nocturne():
    """Umbra's first big ship: a black wing wider than it is long, two humps
    for the engines, one for the crew, and a double sawtooth behind."""
    m = Hull(86, 98, 26, 0.5)
    wing = [(42, 0), (38.6, 3), (-3, 47.6), (-10, 48.4), (3, 32.5), (-24, 17), (-14, 9), (-34, 1), (-35, 0)]
    d = flying(m, wing, (K, K, S1, S1, S2, S1, S2, S2, K), 3, 0.5, 11.4, VI, under=2.4)
    seam(m, d, m.x2 > -4, 1.1)
    m.cut((np.abs(m.x2 + m.a2 * 0.92 - 28) < 0.35) & (d > 1.6) & (m.a2 > 23), 1, "dark")
    for a, b in ((34, 39.4), (41, 46)):
        q = (m.a2 > a) & (m.a2 < b) & (m.x2 < 14 - m.a2 * 0.34) & (d > 0)
        m.cut(q & (d < 5) & ((np.abs(d - 4) < 0.35) | (m.a2 < a + 0.6)), 1, "dark")
    # crew hump, running down into the middle tooth
    m.loft([(-29, 1.5, 5, 9, 11), (-16, 5.4, 4, 9, 14), (0, 8, 2, 9, 18.4), (13, 8.4, 1, 9, 20.4), (26, 6.4, 2, 8, 16.4), (35, 3, 4, 7, 11), (40.6, 0.8, 5, 6.6, 7.8)], K, top=2.1, bot=2)
    # wraparound bridge windows
    b = (m.Z > 13.4) & (m.Z < 17.8) & (m.X > 12) & (m.X < 30) & (m.AY < 9)
    m.paint(b, K2)
    windows(m, b & (m.Z > 14) & (m.Z < 17.2) & (np.mod(np.arctan2(m.Y, m.X - 9) + 0.06, 0.52) > 0.12))
    m.anchor("seat", 20, 0)
    # engine humps: toothed intakes, twin trenches behind
    hump = [(18, 10.8), (14, 13.4), (17, 16), (12, 19.6), (-6, 21.4), (-12, 18), (-10, 10.8)]
    f = [(K, thru((18, 13, 11), (13, 19, 11), (9, 15, 16.8))), (S1, (16.8, 0, 0)), (S2, thru((12, 20, 11), (-6, 21.8, 11), (0, 18, 16.8))),
         (S2, thru((0, 12, 16.8), (0, 18, 16.8), (-13, 16, 10.6)))]
    panes(m, hump, f, 4, VI)
    r = (m.X > 10.4) & (m.X < 18) & (m.AY > 11.4) & (m.AY < 19) & (m.Z > 11.4) & (m.Z < 14.6)
    m.fill(r, "dark", only_solid=True)
    for y0, y1 in ((11.6, 14.2), (15.4, 18)):
        trough(m, -17.4, -8, y0, y1, 8.0)
        for s in (1, -1):
            m.anchor("engine", -18, (y0 + y1) / 2 * s)
    # two bays
    saw_doors(m, -18, 6, -1, 4.8, S2)
    m.anchor("muzzle", -2, 0)
    m.anchor("muzzle", -12, 0)
    m.fill((m.X > 27) & (m.X < 31) & (np.abs(m.AY - 9.4) < 0.9) & (np.abs(m.Z - 5) < 0.9), SE, only_solid=True)
    for s in (1, -1):
        m.anchor("muzzle", 32, 9.4 * s)
    m.ink(m.dist([(6, 36), (1, 41), (-2, 41), (3, 36)]) > 0, "orange")
    m.anchor("door", 10, -9)
    m.anchor("tractor", 0, 0)
    m.nav(-7, 46.8, -33)
    cargo(m, [(-6, 24), (6, 25), (18, 18)])
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (flint, hawkmoth, duskwing, strix, nocturne)}
USED = {
    "flint": (24, dict(dirt=0.7, chips=0.8, rust=0.0)), "hawkmoth": (40, dict(dirt=0.7, chips=0.7, rust=0.0)),
    "duskwing": (30, dict(dirt=0.8, chips=0.6, rust=0.0)), "strix": (40, dict(dirt=0.8, chips=0.8, rust=0.0)),
    "nocturne": (60, dict(dirt=0.8, chips=0.8, rust=0.0)),
}
