"""Six ships cut like gemstones: one faceted hull each, no loose parts. Umbra's
three hide, WarTech's three fight. Angus chose the shapes from stills (Dec 2026):
broad wings cut from the hull's own planes, guns lying on the faces, not in pits.
Units are hull voxels, x forward, port +y.

  merlin      S   Umbra stealth duellist: wings swept forward, tips folded up
  goshawk     M   Umbra stealth gunship: a black diamond, turret under closed doors
  gyrfalcon   XL  Umbra stealth battleship: folded tips, guns behind flush hatches
  buckler     S   WarTech shield fighter: a sharp point, wings swept forward
  mace        M   WarTech brawler: four guns in the bow, wings swept forward
  claymore    XL  WarTech battleship: a long blade with a command deck on its back
"""
import numpy as np

from fine_small import cargo
from fine_works import Rig as Hull

UT = ("umbra_black2", "umbra_black", "war_gun2", "war_gun")      # face tones, dark to light
WT = ("war_gun2", "war_gun", "steel2", "steel")
UL = ("umbra_black2", "war_gun2", "umbra_black", "war_gun", "umbra_black", "umbra_black2", "umbra_violet")
WL = ("war_gun2", "war_gun", "war_gun", "steel2", "war_gun2", "war_gun2", "war_red")


def field(m, on, lo, hi, mat):
    """Solid between two height maps."""
    q = on[:, :, None] & (m.Z > np.atleast_3d(lo)) & (m.Z < np.atleast_3d(hi))
    m.fill(q, mat)
    return q


def gem(m, half, zc, top, bot, tones, seam, rim, rimw=1.0, seamw=.6, flat="umbra_black"):
    """A cut stone. half: port corners from nose to stern, each edge with its
    own (slope up, tone port, tone starboard); top, bot: heights of its flats."""
    x, y = m.x2, m.y2
    H = []
    K = []
    inside = np.full(x.shape, 1e9)
    pts = [c[:2] for c in half]
    for s in (1, -1):
        for i, ((x1, y1), (x2, y2)) in enumerate(zip(pts[:-1], pts[1:])):
            L = np.hypot(x2 - x1, y2 - y1)
            d = ((x - x1) * (y2 - y1) - (y * s - y1) * (x2 - x1)) / L
            if d[m.sx // 2, m.sy // 2] < 0:
                d = -d
            sl, tp, ts = half[i][2:]
            H.append(d * sl)
            K.append(tones[tp if s > 0 else ts])
            inside = np.minimum(inside, d)
    H = np.array(H)
    k = H.argmin(0)
    h = H.min(0)
    on = inside > 0
    o = np.sort(H, 0)
    field(m, on, zc - np.minimum(inside * .45, bot), zc + np.minimum(h, top) + .5, tones[0])
    for i, t in enumerate(K):
        m.ink(on & (k == i) & (h < top), t)
    tab = on & (h >= top)
    m.ink(tab, flat)
    ridge = on & (h < top) & (o[1] - o[0] < .55)
    m.ink(ridge, rim)
    if seam:
        m.ink(on & (np.abs(h - top + .3) < seamw), seam)
    m.paint((m.g != 0) & (np.atleast_3d(inside) < rimw + .8) & (np.abs(m.Z - zc) < rimw), rim)
    m.keep |= on & ~tab
    return on, h, inside, tab


def cab(m, pts, z, hh, slope, frame):
    """Faceted glass let into the hull."""
    d = m.dist(pts)
    field(m, d > 0, z - 4, z + np.minimum(d * slope, hh) + .5, "glass")
    m.ink((d > 0) & (d < .9), frame)
    m.ink((d > 0) & (m.a2 < .5), frame)
    m.ink((d > .9) & (m.y2 > .5) & (np.minimum(d * slope, hh) < hh), "engine_dim")
    m.keep |= d > -1


def slit(m, on, q, mat, seat):
    q = on & q
    m.cut(q, 2, seat)
    m.ink(q, mat)
    m.keep |= q


def wing(m, pts, zc, face, edge, rise=0.0, thick=1.6, ew=1.0):
    """Small knife-edged wing: root corners first and last, its tip between."""
    d = m.dist(pts)
    y0 = min(p[1] for p in pts)
    z = zc + rise * (m.a2 - y0)
    on = d > 0
    h = np.minimum(d * .4, thick) + m.f * .6
    new = on[:, :, None] & (np.abs(m.Z - np.atleast_3d(z)) < np.atleast_3d(h)) & (m.g == 0)
    m.fill(new, face[0])
    hh = m.heights() * m.f
    top = on & (np.abs(hh - z) < thick + 1.5)
    m.ink(top & (m.y2 < 0), face[1], only=(face[0],))
    m.paint(new & (np.atleast_3d(d) < ew), edge)
    m.keep |= on


def broad(m, pts, zc, t0, t1, rise=0.0, y0=None, sl=.62, bend=None, look=UL):
    """A broad faceted wing: thick as the hull where it joins, thin at the tip,
    each edge a cut face of its own. bend=(y, rise): where the tip folds up."""
    P = list(pts)
    D = []
    x, y = m.x2, m.a2
    cx = np.mean([p[0] for p in P])
    cy = np.mean([p[1] for p in P])
    for (x1, y1), (x2, y2) in zip(P, P[1:] + P[:1]):
        L = np.hypot(x2 - x1, y2 - y1)
        f = lambda X, Y: ((X - x1) * (y2 - y1) - (Y - y1) * (x2 - x1)) / L
        s = 1 if f(cx, cy) > 0 else -1
        D.append(f(x, y) * s)
    root = len(P) - 1
    E = np.array(D[:root])
    d = E.min(0)
    on = (d > 0) & (D[root] > 0)
    k = E.argmin(0)
    ya = min(p[1] for p in P)
    yb = max(p[1] for p in P)
    u = np.clip((y - ya) / (yb - ya), 0, 1)
    cap = t0 + (t1 - t0) * u
    h = np.minimum(d * sl, cap)
    z = zc + rise * (y - ya)
    if bend:
        z = z + np.maximum(y - bend[0], 0) * bend[1]
    th = m.f * (1 + (bend[1] if bend else 0) * (y > bend[0] if bend else 0))
    q = on[:, :, None] & (m.Z < np.atleast_3d(z + h + th)) & (m.Z > np.atleast_3d(z - h * .45 - th)) & (m.g == 0)
    m.fill(q, look[0])
    top = m.top()
    mine = on & (np.abs(top - (z + h + th)) < m.f * 2.2)
    flat = mine & (h >= cap - .01)
    face = mine & ~flat
    st = m.y2 < 0
    m.ink(flat & st, look[1])
    m.ink(flat & ~st, look[2])
    m.ink(face & (k == 0) & st, look[3])
    m.ink(face & (k == 0) & ~st, look[4])
    m.ink(face & (k > 0), look[5])
    o = np.sort(np.concatenate([E * sl, cap[None]]), 0)
    m.ink(mine & (o[1] - o[0] < m.f * .42) & (d > 1.2), look[6])
    m.paint(q & (np.atleast_3d(d) < 1.0), look[6])
    m.keep |= on
    return on, d, k


def gun(m, x0, x1, y, z, r, hot, cowl, line):
    """Barrel lying in the face behind a low cowl: nothing is cut deeper than a voxel."""
    w = r + 1.1
    hh = m.top()
    a = m.a2
    col = (np.abs(a - y) < w)
    lip = (m.x2 > x0) & (m.x2 < x1 - 1) & (np.abs(a - y) < w + .45) & (hh > z - r) & (hh < z + r)
    m.ink(lip, line)
    c = col[:, :, None] & (m.X > x0) & (m.X < x1 - r * 3.2) & (m.Z < z + r + .5 - np.maximum(np.abs(m.AY - y) - r * .4, 0) * .8 - np.maximum(m.X - (x1 - r * 4.6), 0) * .7) & (m.Z > z - r) & (m.g == 0)
    m.fill(c, cowl)
    m.tube((x0, y, z), (x1, y, z), r * .8, "steel", only_empty=True)
    for q in (2.2, 3.0):
        m.tube((x1 - r * q, y, z), (x1 - r * q + .6, y, z), r, "steel2")
    m.tube((x1 - r * 1.3, y, z), (x1, y, z), r * 1.05, "gunmetal2")
    m.tube((x1 - .1, y, z), (x1 + .5, y, z), r * .6, hot)
    m.keep |= lip | col & (m.x2 > x0) & (m.x2 < x1 + 1)
    for s in (1, -1):
        m.anchor("muzzle", x1, y * s)


def plates(m, on, h, d, top, step, line, lift=(), x0=-999, x1=999):
    """Armour laid on the faces: a seam half way up, joints across it, and
    chosen plates standing a voxel proud."""
    f = on & (h < top - m.f * 2) & (d > m.f * 4) & ~m.keep_guns & (m.x2 > x0) & (m.x2 < x1)
    n = np.floor((m.x2 + m.a2 * .35) / step)
    low = h < top * .52
    for k in lift:                                               # each plate keeps the tone of its own face
        q = f & low & (np.mod(n, 5) == k) & (np.mod((m.x2 + m.a2 * .35) / step, 1) > .06)
        hh = m.heights()
        ii, jj = np.nonzero(q & (hh > 0) & (hh < m.sz))
        m.g[ii, jj, hh[ii, jj]] = m.g[ii, jj, hh[ii, jj] - 1]
    m.ink(f & ((np.abs(h - top * .52) < m.f * .9) | ((np.mod((m.x2 + m.a2 * .35) / step, 1) < m.f * 1.1 / step) & (low | (np.mod(n, 2) == 0)))), line)


def finish(m, t, zc, lights, step, line, tone, insets=(), slats=()):
    """The last pass: a row of small lights under the rim, inset deck plates
    with bolts at their corners, and slatted radiators let into the deck."""
    lamp, x0, x1 = lights
    side = (m.X > x0) & (m.X < x1) & (np.abs(m.Z - zc + m.f * 4) < m.f) & (np.mod(m.X, step) < m.f * 2.6)
    m.paint(side, lamp)
    for a, b, c, d in insets:
        r = m.rect(a, b, c, d) & t
        e = m.rect(a + m.f, b - m.f, c + m.f, d - m.f) & t
        m.ink(r, line)
        m.ink(e, tone)
        for x in (a + m.f * 3, b - m.f * 3):
            for y in (c + m.f * 3, d - m.f * 3):
                m.ink((np.abs(m.x2 - x) < m.f) & (np.abs(m.a2 - y) < m.f), "steel2")
        m.keep |= r
    for a, b, c, d in slats:
        r = m.rect(a, b, c, d) & t
        m.cut(r, 1, "dark")
        m.sheet(r & (np.mod(np.floor(m.x2 / (m.f * 2)), 2) == 0), line, 1)
        m.keep |= r


def seams(m, y0, y1, step, line, only):
    """Joints across the wings, square to the way they sweep."""
    m.ink((m.a2 > y0) & (m.a2 < y1) & (np.mod(m.a2 + m.x2 * .25, step) < m.f), line, only=only)


def exhaust(m, x, w, zc, hh, glow, look):
    """Wide flat nozzle across the stern, bevelled, lit to its lip."""
    m.fill((m.X > x - 1.2) & (m.X < x + 4) & (m.AY < w + 1.2 - np.maximum(np.abs(m.Z - zc) - hh * .4, 0)) & (np.abs(m.Z - zc) < hh + .9), look)
    b = (m.AY < w - np.maximum(np.abs(m.Z - zc) - hh * .4, 0)) & (np.abs(m.Z - zc) < hh)
    m.fill((m.X < x - .4) & (m.X > x - 3) & b, "empty")
    q = (m.X >= x - .4) & (m.X < x + 1) & b
    m.fill(q, glow)
    m.fill(q & (np.abs(m.Z - zc) < hh * .5) & (m.AY < w * .8), "engine_hot")
    m.fill((m.X > x - 1.2) & (m.X < x + 1) & b & (np.abs(np.abs(m.AY - w * .36)) < m.f), look)
    m.anchor("engine", x, 0)


def panel_deck(m, t, xs, line, y0=0):
    for x in xs:
        m.ink(t & (np.abs(m.x2 - x + m.a2 * .5) < m.f * .8) & (m.a2 > y0), line)


def start(*a):
    m = Hull(*a)
    m.keep_guns = np.zeros((m.sx, m.sy), bool)
    return m


def diamond(sy, sz):
    """The Goshawk's hull: the black diamond the other five follow."""
    m = start(112, sy, sz, 0.5)
    p = [(54, 0), (-12, 31), (-46, 0)]
    d = m.dist(p)
    on = d > 0
    zc = 11
    field(m, on, zc - np.minimum(d * .42, 7), zc + np.minimum(d * .8, 8.8), "war_gun2")
    fr = m.x2 > -12
    top = on & (d > 11)
    m.ink(on & fr & (m.y2 > 0), "umbra_black")
    m.ink(on & fr & (m.y2 <= 0), "war_gun")
    m.ink(on & ~fr, "umbra_black2")
    m.ink(top, "umbra_black")
    m.ink(on & (np.abs(d - 11) < .6), "umbra_seam")
    m.paint((m.g != 0) & (np.abs(m.Z - zc) < .8) & (np.atleast_3d(d) < 2.4), "umbra_violet")
    m.ink(on & (np.abs(m.x2 + 12) < .5) & (d < 11), "umbra_violet")
    m.ink(on & (m.a2 < .5) & (d < 11), "umbra_violet")
    d2 = m.dist([(24, 0), (-10, 11), (-26, 0)])
    field(m, d2 > 0, 17, 19 + np.minimum(d2 * .5, 3.6), "umbra_black2")
    m.ink((d2 > 0) & (d2 < .9), "umbra_violet")
    c = m.dist([(21, 0), (3, 6), (-3, 0)])
    m.ink(c > 0, "glass")
    m.ink((c > 0) & (c < .8), "umbra_violet")
    m.keep |= d2 > 0
    # engines hidden as slits along the two back edges
    s = on & (d > 2.2) & (d < 6) & (m.x2 < -17) & (m.x2 > -38)
    m.cut(s, 3, "umbra_black2")
    m.ink(s & (d > 3.2) & (d < 5), "umbra_seam")
    m.keep |= s
    return m


def merlin():
    m = start(76, 72, 30, 0.4)
    zc = 9
    on, h, d, t = gem(m, [(37, 0, .75, 1, 3), (-12, 16.5, .95, 0, 2), (-31, 8, 1.1, 0, 1), (-31, 0)], zc, 5.8, 3.6, UT, "umbra_seam", "umbra_violet")
    plates(m, on, h, d, 5.8, 9, "umbra_black2")
    panel_deck(m, t & (m.x2 < -8), (-10, -18), "umbra_black2")
    cab(m, [(18, 0), (7, 4.4), (-4, 3.6), (-8, 0)], zc + 5.4, 3.4, .95, "umbra_violet")
    d2 = m.dist([(-7, 0), (-10, 3.6), (-25, 2.4), (-27, 0)])
    field(m, d2 > 0, zc + 4, zc + 6 + np.minimum(d2 * .9, 2.2), "war_gun2")
    m.ink((d2 > 0) & (d2 < .6), "umbra_violet")
    m.keep |= d2 > 0
    gun(m, 2, 17, 7.6, zc + 1.5, .9, "umbra_seam", "war_gun2", "umbra_black2")
    slit(m, on, (d > 1.6) & (d < 3.4) & (m.x2 < -19) & (m.a2 > 9), "umbra_seam", "umbra_black2")
    exhaust(m, -32, 6, zc, 1.9, "umbra_seam", "umbra_black")
    broad(m, [(3, 10.5), (11, 24), (4, 25.6), (-26, 6), (-14, 4)], zc, 4.6, 1.4, .05, bend=(18, 1.3))
    m.nav(2, 17.4, -29)
    m.anchor("seat", 6, 0)
    m.anchor("door", -14, -9)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-20, 5), (-10, 7), (0, 5)])
    return m


def goshawk():
    m = diamond(112, 35)
    zc = 11
    d = m.dist([(54, 0), (-12, 31), (-46, 0)])
    on = d > 0
    h = np.minimum(d * .8, 8.8)
    m.keep_guns = (d < 6.6) & (m.x2 < -15)
    plates(m, on, h, d, 8.8, 12, "umbra_black2", (1, 3))
    # the turret's closed doors, behind the glass
    q = np.maximum(np.abs(m.x2 + 15), m.a2 * 1.25)
    m.ink((q < 6), "war_gun2")
    m.ink((q < 6) & ((q > 5.1) | (m.a2 < .5)), "umbra_violet")
    gun(m, 6, 30, 8.8, zc + 3.0, 1.2, "umbra_seam", "war_gun2", "umbra_black2")
    broad(m, [(3, 20), (16, 43.5), (4, 46), (-38, 10.5), (-24, 8)], zc, 6.6, 1.8, .05, bend=(33, 1.3))
    m.nav(1, 32, -43)
    m.anchor("seat", 8, 0)
    m.anchor("door", -16, -16)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-26, 8), (-14, 12), (0, 10)])
    return m


def gyrfalcon():
    m = start(204, 128, 48, 0.8)
    zc = 15
    on, h, d, t = gem(m, [(98, 0, .9, 1, 3), (88, 7, .72, 1, 3), (34, 36, .95, 0, 2), (-52, 36, .9, 0, 1), (-92, 13, 1.1, 0, 1), (-92, 0)], zc, 13, 9, UT, "umbra_seam", "umbra_violet", 1.4, .9)
    plates(m, on, h, d, 13, 17, "umbra_black2", (0, 2))
    panel_deck(m, t, (60, -64), "umbra_black2")
    P = [(50, 0), (26, 13), (-34, 13), (-52, 5), (-52, 0)]
    d2 = m.dist(P)
    z = zc + 13
    field(m, d2 > 0, z - 1, z + np.minimum(d2 * .9, 7), "umbra_black")
    s = (d2 > 0) & (d2 < 7.7)
    m.ink(s & (m.y2 <= 0), "war_gun")
    m.ink(s & (m.y2 > 0), "umbra_black2")
    m.ink((d2 > 0) & (d2 < 1.4), "umbra_violet")
    m.ink((d2 > 0) & (np.abs(d2 - 7.7) < .7), "umbra_violet")
    m.keep |= d2 > 0
    m.ink((d2 > 1.6) & (d2 < 6.8) & (m.x2 > 26), "glass")
    m.paint((np.atleast_3d(d2) > 0) & (np.atleast_3d(d2) < 3.4) & (m.Z > z) & (m.X < 22) & (m.X > -40) & (np.mod(m.X, 5) < 2.4), "umbra_seam")
    d3 = m.dist([(0, 0), (-4, 6), (-26, 6), (-32, 0)])
    field(m, d3 > 0, z + 6, z + 7 + np.minimum(d3 * 1.1, 5), "war_gun2")
    m.ink((d3 > 0) & (d3 < 1.2), "umbra_violet")
    m.paint((np.atleast_3d(d3) > 0) & (m.Z > z + 8) & (m.Z < z + 10.4) & (m.X > -9), "glass")
    m.keep |= d3 > 0
    for x in (-40, -16, 8, 32):
        q = np.maximum(np.abs(m.x2 - x), np.abs(m.a2 - 20.5) * 1.5)
        f = t & (q < 6.4)
        m.ink(f, "war_gun2")
        m.ink(f & ((q > 5.4) | (np.abs(m.a2 - 20.5) < .5)), "umbra_violet")
        m.keep |= f
    for y in (7, 14):
        gun(m, 44, 72 - (y - 7) * 1.7, y, zc + 7.4 - (y - 7) * .2, 1.8, "umbra_seam", "war_gun2", "umbra_black2")
    slit(m, on, (d > 3) & (d < 6.6) & (m.x2 < -56) & (m.a2 > 16), "umbra_seam", "umbra_black2")
    exhaust(m, -93, 10, zc, 4, "umbra_seam", "umbra_black")
    y = lambda x: 36 if x > -52 else 36 + (x + 52) * 23 / 40
    broad(m, [(0, 32), (-36, 52), (-55, 52), (-64, 20), (-14, 22)], zc, 10, 3, 0, bend=(42, 1.4))
    m.nav(-36, 42, -88)
    finish(m, t, zc, ("umbra_seam", -84, 80), 7, "umbra_black2", "war_gun2", [(-74, -62, 3, 12), (54, 64, 2, 7)], [(-60, -54, 8, 16)])
    seams(m, 38, 52, 6, "umbra_black2", ("war_gun", "war_gun2", "umbra_black"))
    m.anchor("seat", 34, 0)
    m.anchor("door", -30, -30)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-60, 14), (-30, 18), (10, 18)])
    m.resize(0.8)
    return m


def buckler():
    m = start(82, 76, 30, 0.4)
    zc = 10
    on, h, d, t = gem(m, [(39, 0, .95, 1, 3), (12, 8.6, .9, 1, 3), (-9, 18, 1.1, 0, 2), (-20, 14, 1.2, 0, 1), (-27, 7.5, 1.2, 0, 1), (-27, 0)], zc, 7.2, 5, WT, "war_red", "war_gun2", 1.0, .55, "war_gun")
    plates(m, on, h, d, 7.2, 8, "war_gun2", (1,))
    panel_deck(m, t & (m.x2 < -6), (-8, -15), "war_gun2")
    m.paint((m.X > 33.5) & (m.g != 0), "war_red")
    cab(m, [(17, 0), (8, 4.6), (-2, 4.8), (-7, 0)], zc + 7, 3.8, 1.0, "war_gun2")
    gun(m, 3, 18, 9.0, zc + 1.8, 1.0, "laser", "steel2", "war_gun2")
    d2 = m.dist([(-6, 0), (-8, 4), (-23, 3), (-25, 0)])
    field(m, d2 > 0, zc + 6, zc + 7.6 + np.minimum(d2, 2.4), "steel2")
    m.ink((d2 > 0) & (d2 < .6), "war_red")
    m.vent(-21, -11, .2, 2.0, slat="steel", gap="dark", depth=1)
    m.keep |= d2 > 0
    m.bell(-32, 4.4, zc, 3.8, 6.5, shell="gunmetal", band="war_red2")
    broad(m, [(1, 11), (9, 27), (2.5, 28.6), (-25, 6.5), (-14, 5)], zc, 5.4, 1.4, .05, look=WL)
    m.nav(4.4, 26.8, -25)
    finish(m, t, zc, ("lamp_amber", -24, 26), 4, "war_gun2", "steel2", [(-13, -5, 5.4, 9.4)], [(-19, -15, 4.6, 8)])
    seams(m, 17, 27, 3.6, "war_gun2", ("steel2", "war_gun"))
    m.anchor("seat", 6, 0)
    m.anchor("door", -12, -10)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-20, 5), (-10, 7), (0, 5)])
    return m


def mace():
    m = start(118, 112, 44, 0.6)
    zc = 14
    on, h, d, t = gem(m, [(54, 0, .95, 1, 3), (44, 9.5, .85, 1, 3), (13, 34, 1.1, 1, 2), (-20, 34, 1.0, 0, 1), (-46, 17, 1.2, 0, 1), (-46, 0)], zc, 10.6, 8, WT, "war_red", "war_gun2", 1.3, .85, "war_gun")
    plates(m, on, h, d, 10.6, 11, "war_gun2", (0, 2))
    panel_deck(m, t, (-30, -6), "war_gun2", 10)
    cab(m, [(27, 0), (18, 7), (4, 7), (-2, 0)], zc + 10.4, 5, 1.0, "war_gun2")
    gun(m, 12, 36, 12.4, zc + 3.6, 1.7, "laser", "steel2", "war_gun2")
    gun(m, 6, 28, 20.5, zc + 3.0, 1.5, "laser", "steel2", "war_gun2")
    d2 = m.dist([(-4, 0), (-7, 8), (-34, 7), (-38, 0)])
    field(m, d2 > 0, zc + 10, zc + 11 + np.minimum(d2, 4), "steel2")
    m.ink((d2 > 0) & (d2 < 1), "war_red")
    m.vent(-30, -12, .6, 3.6, slat="steel", gap="dark", step=1.4, depth=2)
    m.keep |= d2 > 0
    slit(m, on, (d > 2.2) & (d < 4) & (m.x2 > -18) & (m.x2 < -2) & (m.a2 > 27), "war_red", "war_gun2")
    for y, r in ((5.8, 5.2), (16.4, 4)):
        m.bell(-54, y, zc, r, 9, shell="gunmetal", band="war_red2")
    broad(m, [(-5, 29), (9, 49.5), (-3, 52.5), (-44, 15), (-26, 14)], zc, 8.4, 2.2, .05, look=WL)
    m.nav(0.5, 48.8, -43)
    finish(m, t, zc, ("lamp_amber", -42, 44), 6, "war_gun2", "steel2", [(-30, -18, 11, 19), (-14, 2, 13, 22)], [(6, 12, 11, 17)])
    seams(m, 33, 50, 5, "war_gun2", ("steel2", "war_gun"))
    m.anchor("seat", 12, 0)
    m.anchor("door", -22, -24)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-34, 10), (-18, 16), (0, 16)])
    return m


def claymore():
    m = start(214, 120, 52, 0.85)
    zc = 16
    on, h, d, t = gem(m, [(104, 0, 1.0, 1, 3), (96, 7.4, .8, 1, 3), (-8, 34, 1.0, 1, 2), (-48, 34, 1.0, 0, 1), (-92, 22, 1.2, 0, 1), (-92, 0)], zc, 14, 10, WT, "war_red", "war_gun2", 2.0, 1.0, "war_gun")
    plates(m, on, h, d, 14, 18, "war_gun2", (0, 2))
    m.paint((m.X > 94) & (m.g != 0), "war_red")
    z = zc + 14
    d2 = m.dist([(8, 0), (-8, 14), (-62, 14), (-76, 6), (-76, 0)])
    field(m, d2 > 0, z - 1, z + np.minimum(d2 * 1.0, 10), "war_gun")
    f = (d2 > 0) & (d2 < 10)
    m.ink(f & (m.y2 <= 0), "steel2")
    m.ink(f & (m.y2 > 0), "war_gun2")
    m.ink((d2 > 0) & (d2 < 1.6), "war_red")
    m.ink((d2 > 2.6) & (d2 < 8.4) & (m.x2 > -7), "glass")
    m.keep |= d2 > 0
    m.paint((np.atleast_3d(d2) > 0) & (np.atleast_3d(d2) < 4) & (m.Z > z + 1) & (m.X < -12) & (m.X > -58) & (np.mod(m.X, 6) < 2.8), "window")
    d3 = m.dist([(-22, 0), (-27, 6.4), (-46, 6.4), (-54, 0)])
    field(m, d3 > 0, z + 9, z + 10 + np.minimum(d3 * 1.2, 6), "steel2")
    m.ink((d3 > 0) & (d3 < 1.3), "war_red")
    m.paint((np.atleast_3d(d3) > 0) & (m.Z > z + 11) & (m.Z < z + 14) & (m.X > -31), "glass")
    m.keep |= d3 > 0
    gun(m, 34, 78, 8.6, zc + 7.4, 2.3, "laser", "steel2", "war_gun2")
    for x in (-54, -34, -14):
        q = np.maximum(np.abs(m.x2 - x), np.abs(m.a2 - 21))
        g = (q < 5.6) & t
        k = np.minimum((5.6 - q), 2.6)
        field(m, g, z - 1, z + .6 + k, "steel2")
        m.ink(g & (q > 4.6), "war_red2")
        m.tube((x + 3, 19.4, z + 1.7), (x + 15, 19.4, z + 1.7), 1.0, "steel")
        m.tube((x + 3, 22.6, z + 1.7), (x + 15, 22.6, z + 1.7), 1.0, "steel")
        m.keep |= q < 6
    slit(m, on, (d > 4) & (d < 7) & (m.x2 < -10) & (m.x2 > -46), "war_red", "war_gun2")
    for y, r in ((8, 7), (22, 5)):
        m.bell(-104, y, zc, r, 14, shell="gunmetal", band="war_red2")
    wing(m, [(-12, 32), (-84, 53), (-74, 25)], zc, ("war_gun", "steel2"), "war_red", 0, 2.8, 1.8)
    m.nav(-76.5, 48.6, -88)
    finish(m, t, zc, ("lamp_amber", -86, 90), 8, "war_gun2", "steel2", [(12, 22, 4, 10), (26, 34, 2, 6)], [(-88, -80, 3, 14)])
    seams(m, 35, 52, 6, "war_gun2", ("steel2", "war_gun"))
    m.anchor("seat", -10, 0)
    m.anchor("door", -40, -28)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-70, 12), (-40, 18), (-10, 18)])
    m.resize(0.78)
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (merlin, goshawk, gyrfalcon, buckler, mace, claymore)}
CLEAN = dict(dirt=0.25, chips=0.3, rust=0.0, soot=0.5, panels=False)      # the cut faces stay plain
USED = {"merlin": (0, CLEAN), "goshawk": (0, CLEAN), "gyrfalcon": (46, CLEAN), "buckler": (10, CLEAN), "mace": (30, CLEAN), "claymore": (50, CLEAN)}
