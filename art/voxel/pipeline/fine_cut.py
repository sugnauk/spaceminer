"""Six ships cut like gemstones, after Umbra's Black Diamond. Umbra's three hide,
WarTech's three fight. Angus chose the shapes from stills (Dec 2026): wings that
grow out of the hull's own planes, guns lying on the faces, not in pits, no rows
of thin fins. The Merlin and the Goshawk are one flowing skin (flow()), the
others cut faces (gem(), broad()).
Units are hull voxels, x forward, port +y.

  merlin      S   Umbra stealth duellist: long curves out to raised, forward-swept tips
  goshawk     M   Umbra stealth gunship: a black diamond drawn out into raised wings, turret under closed doors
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


def curve(pts, n=16):
    """A smooth line through every point; it ends sharp."""
    p = np.asarray(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out + [tuple(p[-2])]


def away(m, pts):
    """How far every column is from a line."""
    d = np.full(m.x2.shape, 1e9)
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        ll = (x2 - x1) ** 2 + (y2 - y1) ** 2 + 1e-9
        t = np.clip(((m.x2 - x1) * (x2 - x1) + (m.a2 - y1) * (y2 - y1)) / ll, 0, 1)
        d = np.minimum(d, np.hypot(m.x2 - x1 - t * (x2 - x1), m.a2 - y1 - t * (y2 - y1)))
    return d


def oval(m, x0, fore, aft, b, p):
    """0 in the middle, 1 at the rim of an almond (p 1: a diamond, 2: an ellipse)."""
    dx = m.x2 - x0
    return (np.abs(dx / np.where(dx > 0, fore, aft)) ** p + (m.a2 / b) ** p) ** (1 / p)


def flow(m, front, back, zc, body, wing, rise, stern=False):
    """Hull, forward-swept wings and raised tips as one skin. front: nose to
    wing tip, back: tip to stern; points stay points, the lines between them
    curve. body: (height, x of the middle, fore, aft, half beam, power, where
    its flat top starts); wing: (thick at the root, at the tip); rise: (how
    high the tips lift, from which y)."""
    f, k = curve(front), curve(back)
    d = m.dist(f + k[1:] + ([(k[-1][0], 0)] if stern else []))
    on = d > 0
    df, db = away(m, f), away(m, k)
    tall, x0, fore, aft, beam, p, flat = body
    u = np.clip(1 - oval(m, x0, fore, aft, beam, p), 0, 1)
    hb = tall * np.where(u > flat, 1, 1 - (1 - np.clip(u / flat, 0, 1)) ** (1 + .9 * (p - 1)))
    tip = max(q[1] for q in front)
    w = wing[1] + (wing[0] - wing[1]) * (1 - np.clip(m.a2 / tip, 0, 1)) ** 1.25
    t = df / (df + db + 1e-6)                                    # 0 at the front edge, 1 at the back
    hw = w * np.clip(1 - np.abs(t - .42) / np.where(t < .42, .42, .58), 0, 1) ** .62
    h = np.minimum((hb ** 3.5 + hw ** 3.5) ** (1 / 3.5), d * 1.15 + .25)
    r = rise[0] * np.clip((m.a2 - rise[1]) / (tip - rise[1]), 0, None) ** 2.1
    th = m.f * (.6 + np.hypot(*np.gradient(r, m.f)) * .9)        # a steep tip has no holes
    q = on[:, :, None] & (m.Z < np.atleast_3d(zc + r + h + th)) & (m.Z > np.atleast_3d(zc + r - h * .5 - th))
    m.fill(q, UT[0])
    gx, gy = np.gradient(r + h, m.f)                             # one soft light over the whole skin, so no join shows
    lit = (-gx * .42 + gy * .62 + .66) / np.sqrt(gx ** 2 + gy ** 2 + 1)
    for a, c in ((.40, UT[1]), (.62, UT[2]), (.86, UT[3])):
        m.ink(on & (lit > a), c)
    m.keep |= on & (d < 3)
    return dict(on=on, d=d, t=t, u=u, q=q, across=df + db, back=db, flat=flat)


def dress(m, s, y0, engines, panel, ribs):
    """Seams that run with the wings, a lit spine out to each point, a line
    round the back, a violet rim and long exhausts under the back edge."""
    on, d, u, w = s["on"], s["d"], s["u"], s["across"]
    out = m.a2 > y0
    for a in (.2, .66):
        m.ink(on & out & (np.abs(s["t"] - a) * w < m.f * .8) & (d > 2), "umbra_black2")
    m.ink(on & (u <= .02) & (np.mod(m.a2 * .9 - m.x2 * .45, panel) < m.f * 1.1) & (d > 2), "umbra_black2")
    m.ink(on & out & (np.abs(s["t"] - .42) * w < m.f * .75) & (d > 1.4), "umbra_violet")
    m.ink(on & (np.abs(u - s["flat"]) < ribs) & (d > 1.2), "umbra_seam")
    m.paint(s["q"] & (np.atleast_3d(d) < m.f * 2), "umbra_violet")
    b = s["back"]
    e = on & (b < m.f * 5.2) & (b > m.f * 1.2) & (m.a2 > engines[0]) & (m.a2 < engines[1])
    m.cut(e, 1, "umbra_black2")
    m.ink(e & (b > m.f * 2) & (b < m.f * 4.4), "umbra_seam")
    m.keep |= on & (u > s["flat"] - .04)


def almond(m, x0, fore, aft, b, p, hh):
    """A long glass canopy, pointed both ends, sunk into the back."""
    n = oval(m, x0, fore, aft, b, p)
    on = n < 1
    top = m.top()
    base = np.minimum(top[:, m.sy // 2][:, None] + 0 * top, top + 1.5)
    field(m, on, base - 4, base + hh * np.clip(1 - n ** 2, 0, 1) ** .8, "glass")
    rim = on & (np.abs(n - .95) < .09)
    m.ink(rim, "umbra_violet")
    m.ink(on & (m.a2 < m.f) & ~rim, "umbra_violet")
    m.ink(on & (n < .8) & (m.y2 > b * .18) & (m.y2 < b * .5), "engine_dim")
    m.keep |= n < 1.15


def blister(m, pts, hh, slope, mouth=None, vents=None, top="war_gun"):
    """A faceted housing standing on the back, following the skin under it, a
    violet line round its foot. mouth: how deep its open front end is, lit at
    the back; vents: (x0, x1, y0, y1) louvres let into its top."""
    d = m.dist(pts)
    on = d > 0
    up = np.minimum(d * slope, hh)
    field(m, on, m.top() - 1.5, m.top() + up + m.f * .4, UT[0])
    flat = on & (up >= hh)
    m.ink(on & (m.y2 <= 0), UT[2])
    m.ink(on & (m.y2 > 0), UT[1])
    m.ink(flat, top)
    m.ink((d > -m.f * 1.1) & (d <= m.f * .3), "umbra_violet")
    if mouth:
        x = max(p[0] for p in pts) - mouth
        q = (m.x2 > x) & (d > m.f * 2) | (m.x2 > x + mouth - m.f * 2.2) & m.rect(x, x + mouth, min(p[1] for p in pts if p[0] > x) + m.f * 2, max(p[1] for p in pts if p[0] > x) - m.f * 2)
        m.cut(q & on, int(hh / m.f), "dark")
        m.ink(q & on & (m.x2 < x + m.f * 2.2), "umbra_seam")
    if vents:
        r = on & m.rect(*vents)
        m.cut(r, 1, "dark")
        m.sheet(r & (np.mod(np.floor(m.x2 / (m.f * 2)), 2) == 0), "steel2", 1)
    m.keep |= d > -m.f * 2


def plate(m, pts, tone="war_gun"):
    """An access panel a voxel proud of the back, a bolt near each corner."""
    d = m.dist(pts)
    m.sheet(d > 0, "umbra_black2", 1)
    m.ink(d > m.f * 1.1, tone)
    cx, cy = np.mean(pts, 0)
    for x, y in pts:
        m.ink((np.abs(m.x2 - x - (cx - x) * .28) < m.f * .7) & (np.abs(m.a2 - y - (cy - y) * .28) < m.f * .7), "steel2")
    m.keep |= d > 0


def merlin():
    m = start(78, 74, 32, 0.4)
    zc = 9
    s = flow(m, [(37, 0), (23, 4.7), (9, 9.6), (2.5, 15), (4.5, 21), (16, 28)],
             [(16, 28), (-1, 24), (-15, 16), (-25, 9), (-31, 6.4)], zc,
             (6.4, -6, 44, 40, 13.6, 1.4, .38), (4.4, .9), (10.5, 11), stern=True)
    dress(m, s, 6.5, (8.4, 17), 9, .026)
    almond(m, 8, 15, 10, 4.6, 1.5, 3.6)
    gun(m, 3, 18, 6.4, zc + 1.5, .85, "umbra_seam", "war_gun2", "umbra_black2")
    blister(m, [(-1, 0), (-3, 2.4), (-15, 2.0), (-26, .8), (-26, 0)], 2.4, 2.4, vents=(-13, -5, -1, 1.1))   # her spine, canopy to stern
    blister(m, [(1, 4.1), (1, 7.0), (-10, 6.6), (-17, 4.7), (-17, 3.7), (-9, 3.9)], 2.0, 2.4, 2.4, (-9, -4.5, 4.8, 5.9))   # an intake behind each gun
    plate(m, [(-20, 2.6), (-20, 4.0), (-25, 2.8), (-25, 1.8)])
    exhaust(m, -32, 5.4, zc, 1.9, "umbra_seam", "umbra_black")
    m.nav(6, 23, -29)
    m.anchor("seat", 8, 0)
    m.anchor("door", -14, -9)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-20, 5), (-10, 7), (0, 5)])
    return m


def goshawk():
    m = start(116, 112, 34, 0.5)
    zc = 11
    s = flow(m, [(54, 0), (31, 9.6), (11, 18.6), (5, 25), (9, 34), (21, 45.5)],
             [(21, 45.5), (-4, 37.5), (-24, 23.5), (-38, 9), (-46, 0)], zc,
             (9.4, -4, 58, 42, 27, 1.08, .40), (6.4, 1.2), (15, 24))
    dress(m, s, 9, (6, 27), 17, .022)
    almond(m, 13, 17, 10, 5.6, 1.18, 4.0)
    r = np.hypot(m.x2 + 12, m.a2)                                # the turret's closed doors (hull_fit.gd brings it up)
    m.ink(r < 6, "war_gun2")
    m.ink((r < 6) & ((r > 5.1) | (m.a2 < .5)), "umbra_violet")
    m.keep |= r < 7
    gun(m, 8, 30, 8.4, zc + 2.4, 1.15, "umbra_seam", "war_gun2", "umbra_black2")
    blister(m, [(5, 0), (3, 3.6), (-3.5, 3.2), (-5, 1.8), (-5, 0)], 2.4, 2.2, vents=(-3, 0, -1, 1.8))   # canopy to turret
    blister(m, [(-19, 0), (-20.5, 3.8), (-30, 3.0), (-40, 1.2), (-40, 0)], 3.0, 2.2, vents=(-30, -22, -1, 1.9))   # and her spine on to the stern
    blister(m, [(5, 7.9), (5, 11.8), (-3, 13.2), (-9, 11.8), (-14, 9.6), (-14, 8.4), (-9, 7.8)], 2.8, 2.2, 3.4, (-8, -2.5, 9.2, 11.6))   # an intake behind each gun
    blister(m, [(-16, 14.5), (-15, 17), (-27, 14.0), (-30, 10.5), (-28, 10)], 1.2, 1.6)   # over the engines
    m.nav(8, 38, -43)
    m.anchor("engine", -30, 16)
    m.anchor("engine", -30, -16)
    m.anchor("seat", 13, 0)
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
    for x in (-54, -34, -14):                                    # pads: turrets on the first and last (ship_parts.PADS), hatches between
        q = np.maximum(np.abs(m.x2 - x), np.abs(m.a2 - 21))
        g = (q < 5.6) & t
        k = np.minimum((5.6 - q), 2.6)
        field(m, g, z - 1, z + .6 + k, "steel2")
        m.ink(g & (q > 4.6), "war_red2")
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
