"""Umbra Works bombers in the fine style (fine_kit.py): flying wings, flat
facets and buried engines, after the shapes real stealth bombers settled on.
Umbra's own names and marks only. Units are hull voxels, x forward, port +y.

  flint      S  strike bomber: a knapped arrowhead of flat panes, vee tail
  hawkmoth   M  bay bomber: broad smooth back, gull wings, no tail
  duskwing   M  deep raider: slim slate body, long narrow swept wings
  strix      M  fast bomber: long chined nose, diamond wings, two big vanes
  nocturne   L  heavy bomber: a great black wing with a double sawtooth
  starling   S  fast dart: one ramjet with a delta, a fin and a seat
  blackcap    M  fast spy bomber: chined needle, two spiked engines
  cormorant  L  high bomber: long neck, canards, delta with folded tips
"""
import numpy as np

import voxlib as V
from fine_fighters import slot
from fine_kit import Hull
from fine_small import cargo
from fine_yards import shrink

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
    """A broad smooth back that swells out of a chined nose, and gull wings
    that climb from it, then fold down at the tips. No tail at all."""
    m = Hull(114, 88, 28, 0.52)
    wing = [(6, 11), (-6, 19), (-34, 41.4), (-42, 41.4), (-33, 25), (-45, 10)]
    d = m.dist(wing)
    zc = np.where(m.a2 < 25, 7 + np.maximum(m.a2 - 11, 0) * 0.62, 15.7 - (m.a2 - 25) * 0.6)
    th = np.minimum(1.0 + d * 0.3, 2.6)
    m.fill((d > 0)[:, :, None] & (np.abs(m.Z - zc[:, :, None]) < th[:, :, None]), K)
    m.ink((d > 0) & (m.a2 > 25), S1)
    m.ink((d > 0) & (np.abs(m.a2 - 25) < 0.45), VI)
    seam(m, d, m.x2 > -34, 1.0)
    # moth marks across each wing
    for o in (0, 4.4, 8.8):
        m.ink((np.abs(m.x2 + (m.a2 - 11) * 0.9 + 9 + o) < 0.7) & (d > 2) & (m.a2 < 24 - o * 0.5), S3 if o else S2)
    st = [(-50, 4, 5, 8, 10), (-42, 9.4, 3.4, 8, 13.6), (-20, 15, 1.4, 8, 18), (2, 14, 1, 8, 19.4), (22, 9.6, 1.8, 8, 17.4), (38, 5.6, 3.4, 7.8, 13), (50, 2.2, 5.6, 7.6, 9.4), (55.5, 0.5, 7, 7.5, 8)]
    b = m.loft(st, K, top=1.7, bot=1.8)
    m.paint(b & (np.abs(m.Z - 8) < 0.45) & (m.X > 4), VI, only=(K,))
    m.paint(b & (m.Z > 8.6) & (m.AY > 7 + (m.X + 20) * 0.06) & (m.X < 2), S2, only=(K,))
    m.canopy([(17, 3.4, 13, 15.4, 18), (24, 4.6, 11, 14, 19.4), (32, 3.8, 9, 12, 17), (40, 1.8, 8, 10, 12.6), (44, 0.6, 7, 9, 10.4)], K2, bows=(24.6, 33), rim=0.8)
    m.anchor("seat", 29, 0)
    # one intake on the back, behind the glass
    sc = [(13, 0), (14, 4), (10, 6.4), (-6, 5), (-14, 0)]
    m.prism(sc, 15, 21.4 - np.maximum(6 - m.x2, 0) * 0.16, S1, bevel=1.2, trim=VI, tw=0.6)
    m.fill((m.X > 9.6) & (m.X < 16) & (m.AY < 4.4) & (m.Z > 17.6) & (m.Z < 20.4), "dark", only_solid=True)
    saw_doors(m, -32, -4, 6.6, 11.8, S2)
    m.anchor("muzzle", -18, 9)
    m.anchor("muzzle", -18, -9)
    r = (m.X < -41) & (m.AY < 6.4) & (m.Z > 6.6)
    m.fill(r, "empty")
    m.ink((m.x2 < -41) & (m.a2 < 6.4), "soot")
    m.ink((m.x2 < -41) & (m.x2 > -46) & (m.a2 < 6), "engine_halo")
    m.ink((m.x2 < -41) & (m.x2 > -44) & (m.a2 < 5), "engine_ring")
    for s in (1, -1):
        m.anchor("engine", -47, 3 * s)
    m.fill((m.X > 38) & (m.X < 43) & (np.abs(m.AY - 4) < 0.8) & (np.abs(m.Z - 6) < 0.8), SE, only_solid=True)
    for s in (1, -1):
        m.anchor("muzzle", 43, 4 * s)
    m.ink(m.dist([(-29, 31), (-34, 36), (-37, 36), (-32, 31)]) > 0, "orange")
    m.anchor("door", 8, -12)
    m.anchor("tractor", 0, 0)
    m.nav(-38, 40.2, -48)
    cargo(m, [(-26, 18), (-16, 17), (-6, 14)])
    return m


def duskwing():
    """A slate greyhound: slim waisted body, long narrow swept wings, a tall
    tail and engines hung in pairs under the shoulders."""
    m = Hull(148, 106, 32, 0.55)
    wing = [(8, 13), (-22, 50.6), (-29, 51.6), (-31, 50), (-14, 13)]
    d, _ = panes(m, wing, [(S3, thru((8, 13, 7), (-22, 51, 7), (-6, 18, 11))), (S2, thru((-14, 13, 7), (-31, 50, 7), (-5, 18, 11)))], 5.4, K2)
    seam(m, d, m.x2 > -24, 1.0, 17)
    m.cut((np.abs(m.x2 + m.a2 * 0.46 + 5) < 0.4) & (d > 0.8) & (m.a2 > 18), 1, "dark")
    # paired engines under the shoulders
    m.loft([(-54, 5.6, 3, 7.4, 11), (-44, 7, 1, 7, 12.6), (-14, 7.2, 1, 7, 12.4), (-6, 6.4, 2, 7, 10.6)], S1, yc=13, top=3.4, bot=3)
    for x in (-46, -30):
        m.paint((np.abs(m.X - x) < 0.6) & (m.AY > 5) & (m.AY < 21) & (m.Z < 13), K2, only=(S1,))
    for y in (9.6, 16.2):
        m.bell(-59, y, 7, 3.3, 6, shell=S1, lip=S3, band=VI)
    # glove: the shoulders the wings swing from
    gl = [(40, 3), (12, 11), (4, 16), (-20, 17), (-34, 12), (-46, 5), (-46, 0), (40, 0)]
    dg = m.prism(gl, 5, 13.2, S3, bevel=2.6, under=1.4)
    m.ink(dg & (np.abs(np.hypot(m.x2 + 3, m.a2 - 13) - 2.6) < 0.45), VI)
    # body
    m.loft([(-72, 0.8, 9, 10.6, 12), (-58, 4, 5, 9.6, 14.6), (-30, 6.4, 2.6, 9, 17), (4, 6.8, 2.4, 9, 17.6), (34, 6.4, 2.8, 9, 17.4), (52, 4.8, 4, 8.6, 14.6), (66, 2.4, 6, 8.2, 11), (73, 0.5, 7.6, 8, 8.8)], S3, top=2.1, bot=2.1)
    m.paint((m.X > 63) & (m.AY < 5), S1, only=(S3,))
    m.canopy([(38, 3.4, 12, 14.4, 17.6), (44, 4.6, 11, 13.6, 18.4), (51, 3.8, 9, 12, 16), (57, 2, 8, 10.4, 12.8), (60, 0.7, 8, 9.6, 11)], K2, bows=(44, 52), rim=0.8)
    m.anchor("seat", 47, 0)
    for x0, x1 in ((14, 32), (-9, 11), (-31, -12)):
        saw_doors(m, x0, x1, -1, 4.4, S2, teeth=3.0)
        m.anchor("muzzle", (x0 + x1) / 2, 0)
    # tail: one tall fin with the stabilisers half way up
    m.fin([(-42, 13), (-60, 30), (-70, 30), (-66, 12)], 0, 0, 1.8, S3, trim=VI, tw=0.8)
    st = [(-53, 0), (-54, 2), (-65, 19), (-70, 19), (-66, 0)]
    m.prism(st, 18.4, 20.2, S2, trim=VI, tw=0.7)
    m.prism([(62, 2), (57, 8), (54.6, 8), (56, 2)], 7, 8.4, S1, trim=VI, tw=0.5)
    m.fill((m.X > 56) & (m.X < 63) & (np.abs(m.AY - 2.4) < 0.7) & (np.abs(m.Z - 6.6) < 0.7), SE, only_solid=True)
    for s in (1, -1):
        m.anchor("muzzle", 63, 2.4 * s)
    m.ink(m.dist([(-14, 36), (-19.6, 43), (-23, 43), (-17.4, 36)]) > 0, "orange")
    m.anchor("door", 26, -7)
    m.anchor("tractor", 0, 0)
    m.nav(-26, 50, -69)
    cargo(m, [(-26, 9), (-10, 9), (6, 9)])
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
    return shrink(m, 0.95)            # the wing has to pass a large hangar's door


def cone(m, x0, x1, y, z, r, mat, tip):
    """Intake spike pointing forward."""
    both = y != 0
    m.tube((x0, y, z), (x1, y, z), r, mat, r2=0.3, yside=both)
    m.tube((x0 + (x1 - x0) * 0.72, y, z), (x1 + 0.6, y, z), r * 0.3, tip, r2=0.3, yside=both)


def intake(m, x, y, z, r):
    """Round open mouth: a bright lip and a dark throat."""
    rr = np.hypot((m.AY if y else m.Y) - y, m.Z - z)
    m.fill((m.X > x - 5) & (m.X < x + 3) & (rr < r - 1.0), "empty")
    m.fill((m.X > x - 6) & (m.X < x - 4.6) & (rr < r - 0.6), "dark")
    m.fill((np.abs(m.X - x) < 1.0) & (rr < r + 0.1) & (rr > r - 1.2), "gunmetal", only_solid=True)


def starling():
    """An engine with a seat on it: one ramjet from spike to bell, a ragged
    little delta and a single fin."""
    m = Hull(92, 48, 28, 0.47)
    wing = [(33, 3), (12, 7.4), (-8, 12.6), (-24, 22.4), (-31, 22.8), (-34, 19), (-35, 4)]
    d, _ = panes(m, wing, [(K, thru((12, 7.4, 7.4), (-24, 22.4, 7.4), (-10, 6, 11.4))), (S1, thru((-34, 19, 7.4), (-35, 4, 7.4), (-20, 8, 11.0)))], 5.4, VI)
    seam(m, d, m.x2 > -24)
    m.loft([(-38, 5.2, 3.6, 9, 14.4), (-24, 6.6, 2, 9, 16), (4, 6.8, 1.8, 9, 16), (24, 5.8, 3, 9, 15), (32, 5.2, 3.8, 9, 14.2)], K, top=2, bot=2)
    intake(m, 31.4, 0, 9, 5.2)
    cone(m, 24, 44, 0, 9, 3.6, S3, SE)
    for x in (22, -10, -27):
        m.paint((np.abs(m.X - x) < 0.5) & (m.AY < 7), VI, only=(K,))
    m.canopy([(-4, 2.6, 13, 14.6, 17), (2, 3.6, 12, 14, 19), (10, 3.2, 11, 13.4, 17.8), (17, 1.6, 11, 13, 15.4), (20, 0.6, 11, 12.6, 14.4)], K2, bows=(3, 11), rim=0.7)
    m.anchor("seat", 6, 0)
    m.prism([(-5, 0), (-6, 1.8), (-26, 1.8), (-30, 0)], 13, 17.4, S1, bevel=0.6)
    m.fin([(-16, 14), (-31, 27), (-37.6, 27), (-37, 13)], 0, 0, 1.5, S2, trim=VI, tw=0.6)
    m.bell(-44, 0, 9, 5.8, 7, shell=S1, lip=S3, band=VI)
    q = m.dist([(-3, 8.4), (-14, 12.6), (-22, 12.6), (-22, 8.4)])
    m.sheet(q, S2, 1, trim=VI, tw=0.5)
    for s in (1, -1):
        m.anchor("muzzle", -12, 10 * s)
    m.fill((m.X > 18) & (m.X < 24) & (np.abs(m.AY - 5.8) < 0.7) & (np.abs(m.Z - 6.4) < 0.7), SE)
    for s in (1, -1):
        m.anchor("muzzle", 24, 5.8 * s)
    m.ink(m.dist([(-20, 16), (-25, 20.6), (-28, 20.6), (-23, 16)]) > 0, "orange")
    m.anchor("door", 2, -7)
    m.anchor("tractor", 0, 0)
    m.nav(-28, 21.6, -36)
    cargo(m, [(-24, 9), (-12, 8), (4, 6)])
    return m


def blackcap():
    """The fastest thing Umbra sells: a chined needle of a body, a rounded
    delta, and two huge spiked engines set out in the wings."""
    m = Hull(150, 84, 31, 0.55)
    wing = [(12, 6), (0, 15), (-14, 27), (-26, 37.6), (-33, 39.8), (-39, 38.6), (-46, 29), (-54, 14), (-56, 6)]
    d = flying(m, wing, (K, K, K, K, S1, S1, S1, S1, S1), 6, 0.3, 10.4, VI, under=1.4)
    seam(m, d, m.x2 > -30, 1.0)
    # elevons and walkway lines
    m.cut((np.abs(d - 5) < 0.4) & (m.x2 < -38) & (m.a2 > 8), 1, "dark")
    m.ink((np.abs(d - 7) < 0.35) & (m.x2 > -34) & (m.x2 < 6) & (np.mod(np.floor(m.x2 / 1.5), 5) < 3), VI)
    # chines run the whole nose
    ch = [(72, 0), (66, 3.4), (50, 6.8), (30, 8.8), (12, 10.6), (-6, 13), (-20, 9), (-20, 0)]
    m.prism(ch, 6.4, 9.4, K, bevel=1.0, under=1.0)
    seam(m, m.dist(ch), m.x2 > 14, 0.8)
    m.loft([(-68, 0.8, 8, 9.4, 10.6), (-54, 3.8, 5, 9, 13), (-24, 5.6, 3, 9, 15), (10, 5.8, 3, 9, 15.4), (36, 5.4, 3.6, 9, 15.4), (54, 3.8, 5, 8.6, 12.6), (68, 1.4, 7, 8, 9.6), (73.6, 0.4, 7.6, 8, 8.4)], K, top=2, bot=2)
    m.paint((m.AY < 0.8) & (m.X > -58) & (m.X < 30) & (m.Z > 11), S2, only=(K,))
    m.canopy([(36, 2.8, 12, 13.6, 15.8), (42, 3.8, 11, 13, 17.6), (49, 3.2, 10, 12, 15.4), (55, 1.6, 9, 10.6, 12.4), (58, 0.6, 8, 9.6, 10.8)], K2, bows=(42.6, 49.6), rim=0.8)
    m.anchor("seat", 45, 0)
    # the engines
    m.loft([(-52, 6, 3, 9.6, 16.2), (-38, 7.4, 2, 9.6, 17.4), (-8, 7.4, 2, 9.6, 17.4), (8, 6.2, 3.4, 9.6, 15.8)], K, yc=22, top=2, bot=2)
    for x in (-2, -20, -40):
        m.paint((np.abs(m.X - x) < 0.6) & (np.abs(m.AY - 22) < 8.4) & (m.Z > 6), VI if x == -20 else S3, only=(K,))
    m.paint((m.X < -42) & (np.abs(m.AY - 22) < 8.4) & (m.Z > 4), S2, only=(K,))
    intake(m, 7.4, 22, 9.6, 6.2)
    cone(m, 0, 24, 22, 9.6, 4.4, S3, SE)
    m.bell(-60, 22, 9.6, 6.6, 9, shell=S1, lip=S3, band=VI)
    # fins on the engines, leaning in
    m.fin([(-26, 15), (-42, 28), (-51, 28), (-52, 15)], 23, -0.28, 1.6, S2, trim=VI, tw=0.7)
    saw_doors(m, 8, 30, -1, 3.6, S2, teeth=2.6)
    saw_doors(m, -22, 0, -1, 3.6, S2, teeth=2.6)
    m.anchor("muzzle", 19, 0)
    m.anchor("muzzle", -11, 0)
    m.fill((m.X > 44) & (m.X < 52) & (np.abs(m.AY - 6) < 0.7) & (np.abs(m.Z - 7.6) < 0.7), SE, only_solid=True)
    for s in (1, -1):
        m.anchor("muzzle", 52, 6 * s)
    m.ink(m.dist([(-24, 31.4), (-29, 36.4), (-33, 36.4), (-28, 31.4)]) > 0, "orange")
    m.anchor("door", 32, -6)
    m.anchor("tractor", 0, 0)
    m.nav(-34, 38, -66)
    cargo(m, [(-34, 10), (-16, 10), (4, 9)])
    return m


def cormorant():
    """A great swan neck out ahead of a delta, tips folded down, six engines
    side by side in one box beneath: the high, fast, far bomber."""
    m = Hull(160, 90, 34, 0.62)
    box = [(16, 0), (22, 7), (4, 13), (-66, 16), (-72, 16), (-72, 0)]
    m.prism(box, 1.4, 10, S1, bevel=1.0, under=1.6)
    delta = [(34, 0), (32, 3), (-52, 42.4), (-64, 42.4), (-67, 28), (-67, 0)]
    d = m.dist(delta)
    z = 13.6 - np.maximum(m.a2 - 29, 0) * 0.62
    m.fill((d > 0)[:, :, None] & (m.Z < (z - np.maximum(1.6 - d, 0))[:, :, None]) & (m.Z > (z - 3.4 + np.maximum(1.2 - d, 0) * 0.5)[:, :, None]), K)
    m.ink((d > 0) & (m.a2 > 29), S1)
    m.ink((d > 0) & (np.abs(m.a2 - 29) < 0.6), VI)
    seam(m, d, m.x2 > -52, 1.2)
    # elevon row and body plates
    for y in (17, 21, 25):
        m.cut((m.x2 < -59) & (np.abs(m.a2 - y) < 0.4) & (d > 0), 1, "dark")
    m.cut((np.abs(m.x2 + 59) < 0.5) & (m.a2 < 29) & (d > 0), 1, "dark")
    for c in (4, -18, -40):
        m.ink((np.abs(m.x2 - c + m.a2 * 0.3) < 0.45) & (d > 2.4) & (m.a2 > 7) & (m.a2 < 28), S3)
    pl = [(6, 7), (-20, 19), (-46, 24), (-54, 24), (-54, 7)]
    m.sheet(m.dist(pl), S2, 1, trim=VI, tw=0.6)
    # neck and spine
    m.loft([(-62, 1.6, 12, 14, 15.4), (-44, 5, 9, 14, 18), (-10, 6.4, 7, 14, 21), (20, 6.2, 7, 14, 22), (46, 5.4, 8, 15, 22.4), (62, 4.2, 10, 15.4, 21), (73, 2, 12, 15.4, 17.8), (79, 0.5, 14.6, 15.4, 16)], K, top=2, bot=2)
    m.paint((np.abs(m.Z - 14.8) < 0.5) & (m.X > 4) & (m.X < 74) & (m.AY < 8), VI, only=(K,))
    m.canopy([(50, 3.6, 17, 19, 22.4), (55, 4.4, 16, 18.4, 24), (62, 3.8, 14, 17, 21.6), (68, 2.2, 13, 16, 19), (72, 0.8, 13, 15.6, 17.4)], K2, bows=(55.6, 62.6), rim=0.9)
    m.anchor("seat", 58, 0)
    m.paint((m.X > 28) & (m.X < 46) & (np.abs(m.Z - 18) < 0.7) & (m.AY > 3) & (np.mod(np.floor(m.X / 1.25), 4) < 2), "window", only=(K,))
    # canards
    ca = [(46, 4), (34, 18), (28, 18), (31, 4)]
    m.prism(ca, 14.4, 16.6, S2, bevel=0.6, trim=VI, tw=0.8)
    # twin tails
    m.fin([(-38, 13), (-54, 31), (-66, 31), (-67, 13)], 14, 0.0, 2.0, S2, trim=VI, tw=0.9)
    saw_doors(m, -14, 12, -1, 4.6, S2)
    saw_doors(m, -44, -18, -1, 4.6, S2)
    m.anchor("muzzle", 0, 0)
    m.anchor("muzzle", -30, 0)
    for y in (2.8, 8, 13.2):
        m.bell(-77, y, 6, 2.6, 6, shell=S1, lip=S3, band=VI)
    m.barrel(14, 32, 10, 5, 1.3, mat="gunmetal2", sleeve=K, brake=VI, hot=SE)
    m.ink(m.dist([(-34, 32), (-41, 38), (-46, 38), (-39, 32)]) > 0, "orange")
    m.anchor("door", 24, -7)
    m.anchor("tractor", 0, 0)
    m.nav(-58, 41, -61)
    cargo(m, [(-46, 20), (-28, 18), (-8, 12)])
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (flint, hawkmoth, duskwing, strix, nocturne, starling, blackcap, cormorant)}
USED = {
    "flint": (24, dict(dirt=0.7, chips=0.8, rust=0.0)), "hawkmoth": (40, dict(dirt=0.7, chips=0.7, rust=0.0)),
    "duskwing": (30, dict(dirt=0.8, chips=0.6, rust=0.0)), "strix": (40, dict(dirt=0.8, chips=0.8, rust=0.0)),
    "nocturne": (60, dict(dirt=0.8, chips=0.8, rust=0.0)), "starling": (20, dict(dirt=0.9, chips=0.9, rust=0.0)),
    "blackcap": (36, dict(dirt=0.8, chips=0.8, rust=0.0)), "cormorant": (60, dict(dirt=0.8, chips=0.8, rust=0.0)),
}
