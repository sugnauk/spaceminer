"""The Thessil's two ships, in the fine style (fine_kit.py): dark green metal,
thin copper trim, pink engines. Nothing on them should read as a plant or an insect, nor
the scout as a fighter jet: no needle nose, tail fins or intakes on her.

  vx_ship_samara   S  scout: a round hull in one smooth crescent of a wing
  vx_ship_arbour   M  garden freighter: a glasshouse from wing to wing, a cargo bay behind

Earned, never sold (content.json HULLS "earned"). Colours: the "thessil" book
over the common metals.
"""
import numpy as np

import fine_wear as FW
import voxlib as V
from fine_kit import pchip
from fine_works import Rig

LIGHT, SKIN, SEAM = "th_dark", "th_dark2", "gunmetal2"
CU, CU2 = "th_copper", "th_copper2"
BELLY, BELLY2 = "gunmetal", "gunmetal2"
GREEN = (LIGHT, SKIN, SEAM)
GLOW = ("th_petal2", "th_petal", "th_bloom", "lamp_white")
# how their paint and copper age (fine_wear.py). Only rows of their own book,
# so no other hull is touched.
DIRT = {LIGHT: (SKIN, SKIN, SKIN), SKIN: (SEAM, SEAM, SEAM), CU: (CU2, CU2, CU2), CU2: ("th_bark", "th_bark2", CU2)}
for _a, _t in DIRT.items():
    FW.DIRT[_a] = _t
    FW.KNOWN[V.M[_a]] = True
    for _k in range(3):
        FW.TABLE[_k, V.M[_a]] = V.M[_t[_k]]


def cargo(m, pts):
    for x, y in pts:
        for s in (1, -1):
            m.anchor("cargo", x, y * s)


def noise(i, j, seed=0.0):
    return np.sin(i * 12.9 + j * 78.2 + seed) * 43758.5 % 1


def husk(m, st, top=3.2, bot=3.0, row=1.27, chine=None):
    """The hull: green plates, seamed and riveted, gunmetal underneath, a thin
    copper line where they meet. Returns its mask and how high the line runs."""
    body = m.loft(st, SKIN, top=top, bot=bot)
    st = np.asarray(st, float)
    zm = pchip(st[:, 0], st[:, 3], m.X[:, 0, 0])[:, None, None]
    hw = np.maximum(pchip(st[:, 0], st[:, 1], m.X[:, 0, 0]), 0.6)[:, None, None]
    up = np.maximum(pchip(st[:, 0], st[:, 4] - st[:, 3], m.X[:, 0, 0]), 0.6)[:, None, None]
    a = np.arctan2((m.Z - zm) / up, m.AY / hw) * row
    i = np.floor(a)
    x = m.X / 11.0 + 0.5 * np.mod(i, 2)
    m.paint(body & (noise(i, np.floor(x)) < 0.24), LIGHT, only=(SKIN,))
    m.paint(body & ((np.mod(x, 1) * 11 < 0.5) | (np.mod(a, 1) < 0.05)), SEAM, only=GREEN)
    m.paint(body & (np.abs(np.mod(x, 1) * 11 - 1.6) < 0.3) & (np.mod(m.Y + m.Z, 2.0) < 0.5), SEAM, only=GREEN)
    zc = zm - 2.4
    m.paint(body & (m.Z < zc), BELLY, only=GREEN)
    m.paint(body & (m.Z < zc) & (np.mod(m.X, 11.0) < 0.6), BELLY2, only=(BELLY,))
    m.paint(body & (np.abs(m.Z - zc) < 0.4), CU, only=(*GREEN, BELLY))
    return body, zm


def wing(m, pts, z0, z1, zt, seed=0.0, step=7.4):
    """A flat wing over the polygon pts (x, |y|), first and second points its
    leading edge, z1 thick at the root and zt at the tip: panels square to the
    hull, copper along the leading edge, a control surface behind."""
    ya, yb = min(p[1] for p in pts), max(p[1] for p in pts)
    k = np.clip((m.a2 - ya) / (yb - ya), 0, 1)
    on = m.prism(pts, z0, z1 + (zt - z1) * k, SKIN, bevel=1.2, under=1.6)
    d = m.dist(pts)
    (xa, y0), (xb, y1) = pts[0], pts[1]
    L = np.hypot(xb - xa, y1 - y0)
    lead = ((m.x2 - xa) * (y1 - y0) - (m.a2 - y0) * (xb - xa)) / L          # out from the leading edge, minus inside
    r, c = np.floor((m.a2 - ya) / step), np.floor((-lead) / 8.2)
    m.ink(on & (noise(r, c, seed) < 0.26), LIGHT, only=(SKIN,))
    m.ink(on & ((np.mod(m.a2 - ya, step) < 0.5) | (np.mod(-lead, 8.2) < 0.5)), SEAM, only=GREEN)
    m.ink(on & (np.abs(np.mod(m.a2 - ya, step) - 1.5) < 0.3) & (np.mod(m.x2, 2.0) < 0.5), SEAM, only=GREEN)
    m.ink(on & (-lead < 1.1), CU, only=GREEN)
    m.keep |= on & (d < 2)
    return on


def curve(pts, n=14):
    """A smooth line through pts (Catmull-Rom)."""
    p = np.asarray(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out + [tuple(p[-2])]


def blade(m, pts, zc, h, soft=5.0):
    """A wing over a smooth outline, round-edged like a lens: h half its
    thickness and zc its middle, per column. Returns it and its rim distance."""
    d = m.dist(pts)
    on = d > 0
    half = np.maximum(h * np.sqrt(np.clip(1 - (1 - np.clip(d / soft, 0, 1)) ** 2, 0, 1)), 0.6)
    m.fill(on[:, :, None] & (np.abs(m.Z - np.atleast_3d(zc)) < half[:, :, None]), SKIN)
    m.keep |= on & (d < 3)
    return on, d


def visor(m, body, zm, x0, z0, z1):
    """One wide window wrapped round the bow, in a copper frame."""
    b = body & (m.X > x0)
    m.paint(b & (m.Z > zm + z0) & (m.Z < zm + z1), "glass")
    m.paint(b & (m.Z > zm + z0) & (m.Z < zm + z1) & (np.abs(m.Y - 6 - (m.Z - zm) * 0.8) < 1.3), "engine_dim")
    for z in (z0, z1):
        m.paint(b & (np.abs(m.Z - zm - z) < 0.45), CU)


def nozzle(m, x0, y, z, r, length):
    """An engine: a gunmetal bell with a copper collar, pink inside."""
    m.bell(x0, y, z, r, length, shell=BELLY, lip="steel2", band=CU, glow=GLOW, rim="th_petal")


def cabin(m, pts, ya, z, drop=0.0, sill=2.0, band=3.4, step=5.2):
    """Rooms standing up out of a wing: a raised cabin over the polygon pts
    (x, |y|), its roof at z where it leaves the hull (|y| = ya) and drop lower
    a unit further out. A sloped band of windows runs round its open edge,
    copper above and below it. Returns the roof and its distance to the edge."""
    q = [(x, y if y > ya else ya - 14) for x, y in pts]                     # no edge where it meets the hull
    on, d = (m.dist(q) > 0) & (m.a2 > ya - 6), m.dist(q)
    top = z - drop * np.clip(m.a2 - ya, 0, None) - 5.0 * np.clip(1 - d / (sill + band + 0.6), 0, 1) ** 1.4
    m.fill(on[:, :, None] & (m.Z < top[:, :, None]) & (m.Z > 6), SKIN)
    m.keep |= on
    along = np.where(np.abs(np.gradient(d, axis=0)) > np.abs(np.gradient(d, axis=1)), m.a2, m.x2)
    win = on & (d >= sill) & (d < sill + band)
    m.ink(win, "glass")
    m.ink(win & (np.mod(along + 200, step) < 0.7), BELLY)
    m.ink(on & (np.abs(d - sill + 0.4) < 0.45), CU)
    m.ink(on & (np.abs(d - sill - band - 0.4) < 0.45), CU)
    roof = on & (d > sill + band + 0.8)
    m.ink(roof & (np.mod(m.x2, 7.4) < 0.5), SEAM, only=GREEN)
    return roof, d


def ribs(m, x0, x1, y0, y1):
    """What the wing is made of where it is cut open ahead of the rooms, seen
    over their front wall as you walk aboard: frames, copper pipe, a lit duct."""
    g = m.g != 0
    core = g & np.roll(g, 3, 2) & np.roll(g, -3, 2) & np.roll(g, 2, 0) & np.roll(g, -2, 0) & np.roll(g, 2, 1) & np.roll(g, -2, 1)
    q = core & (m.X > x0) & (m.X < x1) & (m.AY > y0) & (m.AY < y1)
    m.fill(q, "steel")
    m.fill(q & (np.mod(m.AY, 4.4) < 0.9), "white")
    m.fill(q & (np.mod(m.Z, 4.0) < 1.0), CU)
    m.fill(q & (np.mod(m.Z + 2.0, 4.0) < 0.9) & (np.mod(m.AY, 4.4) > 1.6), "th_bloom")


def lamps(m, body, zl, x0, x1, step=11.0, on=2.4):
    """Small lights along the flank."""
    m.paint(body & (np.abs(m.Z - zl) < 0.5) & (m.X > x0) & (m.X < x1) & (np.mod(m.X, step) < on), "th_bloom", only=(*GREEN, BELLY, BELLY2))


def bay(m, x0, x1, hw, z, seed):
    """A cargo bay let into the back: steel containers clamped to its floor."""
    rng = np.random.default_rng(seed)
    cx, hl = (x0 + x1) / 2, (x1 - x0) / 2
    r = np.abs((m.x2 - cx) / hl) ** 8 + np.abs(m.y2 / hw) ** 8
    pit, lip = r < 1, (r >= 1) & (r < 2.4)
    P = pit[:, :, None]
    m.fill(P & (m.Z > z - 2.5), "empty")
    m.fill(P & (m.Z <= z - 2.5) & (m.Z > z - 5), BELLY2)
    m.fill(lip[:, :, None] & (m.Z > z - 3) & (m.Z < z + 4.0), BELLY, only_solid=True)
    m.keep |= pit | lip
    a, b = (hl - 1.6) / 2, hw - 1.4
    for x in (cx - a - 0.4, cx + a + 0.4):
        for sy in (1, -1):
            mat, dark = ((LIGHT, SKIN), ("gunmetal", BELLY2), ("steel", "steel2"))[rng.integers(3)]
            h = z + rng.uniform(1.6, 4.4)
            box = (np.abs(m.X - x) < a - 0.3) & (np.abs(m.Y - sy * b / 2) < b / 2 - 0.4) & (m.Z > z - 2.6) & (m.Z < h)
            m.fill(box, mat)
            m.fill(box & (np.mod(m.X - x, 1.8) < 0.6), dark)
            m.fill(box & (np.abs(m.Y - sy * b / 2) < 0.7), dark)
            m.fill(box & (np.abs(np.abs(m.X - x) - a * 0.62) < 0.5), CU2)


def skylight(m, x0, x1, hw, z):
    """The garden, under a flat glass roof set flush in the back: a little
    green shows behind the panes."""
    cx, hl = (x0 + x1) / 2, (x1 - x0) / 2
    pts = [(x0, 0), (x0, hw - 2), (x0 + 2, hw), (x1 - 2, hw), (x1, hw - 2), (x1, 0)]
    on = m.prism(pts, z - 4, z, "glass", bevel=1.0)
    d = m.dist(pts)
    bed = np.sin(m.x2 * 1.1) + np.sin(m.y2 * 1.3 + 1.0) + 0.6 * np.sin(m.x2 * 2.3 + m.y2 * 1.9)
    m.ink(on & (bed > 0.9), SKIN)
    m.ink(on & (bed > 1.7), LIGHT)
    s = (m.x2 - cx) + m.y2 * 0.8
    m.ink(on & (s > 1) & (s < 3.4), "engine_dim")
    m.ink(on & ((np.mod(m.x2 - x0, hl / 2) < 0.6) | (np.abs(m.y2) < 0.4)), BELLY)
    m.ink(on & (d < 1.0), CU)
    m.keep |= on


# ------------------------------------------------------------------ samara


def samara():
    """A scout: a round hull lying in one crescent of a wing, a wide window
    round its bow, one engine, and pink light along the wing's back edge."""
    m = Rig(104, 90, 34, 0.5)
    m.book = "thessil"
    front = curve([(34, 0), (30, 14), (16, 30), (-6, 41), (-32, 43.5)])
    back = curve([(-32, 43.5), (-17, 34), (-12, 24), (-16, 12), (-26, 0)])
    k = np.clip(m.a2 / 43, 0, 1)
    on, d = blade(m, front + back[1:], 10 - 1.5 * k + 4.0 * k ** 3, 5.2 * (1 - k) ** 0.8 + 1.5, soft=9)
    # panels in rings about a point behind her
    r, a = np.hypot(m.x2 + 40, m.a2), np.arctan2(m.a2, m.x2 + 40) * 40
    m.ink(on & (noise(np.floor(r / 8.0), np.floor(a / 12.0), 1) < 0.25), LIGHT, only=(SKIN,))
    m.ink(on & ((np.mod(r, 8.0) < 0.5) | (np.mod(a, 12.0) < 0.5)), SEAM, only=GREEN)
    m.ink(on & (d < 1.2), CU, only=GREEN)
    lit = (on & (d < 2.0) & (m.x2 < -8) & (m.a2 > 23.4) & (m.a2 < 35))
    m.fill(lit[:, :, None] & (m.Z > 9.4), "th_petal", only_solid=True)
    m.fill((lit & (d < 1.0))[:, :, None] & (m.Z > 9.4), "th_bloom", only_solid=True)
    # the rooms run out into both wings, and stand up out of them
    roof, _ = cabin(m, [(17.5, 8), (17, 14), (14.6, 19.4), (10, 22.4), (-9, 22.4), (-13, 19), (-14.5, 8)], 10, 17.6, 0.1, sill=1.6, band=2.8)
    m.ink(roof & (np.abs(m.x2 - 1) < 6.4) & (np.abs(m.a2 - 15) < 1.7), "glass")
    m.ink(roof & (np.abs(m.x2 - 1) < 6.4) & (np.abs(np.abs(m.a2 - 15) - 1.7) < 0.4), CU)
    m.fill(((m.a2 > 8) & (m.a2 < 21.5) & (m.x2 > -10) & (m.x2 < 16.5))[:, :, None] & (m.Z > 4.4) & (m.Z < 9), BELLY)
    ribs(m, 11, 17, 10, 24)
    st = [(-46, 5.0, 6, 9.4, 12.6), (-36, 8.6, 3.6, 9.4, 15.8), (-18, 12.0, 1.6, 9.4, 18.6), (6, 13.0, 1.0, 9.2, 19.4),
          (24, 11.0, 1.6, 8.8, 17.4), (36, 7.0, 3.2, 8.4, 13.6), (41.5, 2.4, 6, 8.2, 10.2)]
    body, zm = husk(m, st, top=2.2, bot=2.2)
    visor(m, body, zm, 17, 2.2, 5.6)
    # two copper lines down her back
    m.paint(body & (np.abs(m.AY - (3.2 + 0.0022 * (m.X + 4) ** 2)) < 0.45) & (m.X > -36) & (m.X < 14) & (m.Z > zm + 4), CU, only=GREEN)
    nozzle(m, -51, 0, 9.4, 5.4, 8)
    m.anchor("seat", 24, 0)
    for s in (1, -1):
        m.anchor("muzzle", 32, 9 * s)
    m.anchor("door", 1, 9.5)
    m.anchor("tractor", 0, 0)
    m.lamp(1, 11.0, "lamp_amber", 0.5)
    m.edges({SKIN: LIGHT, CU2: CU}, 2.2)
    m.nav(-27, 42, -45)
    cargo(m, [(-24, 7), (-8, 9), (8, 8)])
    return m


# ------------------------------------------------------------------ arbour


def arbour():
    """A freighter with a garden aboard: a long square-shouldered hull, a glass
    roof that runs out into both wings, a cargo bay, and two big engines."""
    m = Rig(138, 82, 34, 0.58)
    m.book = "thessil"
    st = [(-56, 11.0, 4.0, 9.6, 16.0), (-46, 14.4, 2.0, 9.6, 19.0), (-20, 15.6, 1.0, 9.4, 20.0), (14, 15.4, 1.0, 9.2, 20.0),
          (30, 13.2, 1.2, 8.8, 18.4), (46, 8.8, 2.4, 7.8, 13.6), (58, 4.6, 3.8, 6.8, 9.6), (66, 1.6, 4.8, 6.2, 7.4)]
    wing(m, [(24, 13), (-20, 39.6), (-40, 39.6), (-46, 13)], 6.4, 13.0, 9.0, seed=5.0, step=8.0)
    # (deep enough at the root that it is still there with the hull cut open)
    m.fill((m.dist([(-20, 10), (-20, 25), (-38, 25), (-43, 10)]) > 0)[:, :, None] & (m.Z > 1.6) & (m.Z < 8), BELLY)
    # the garden and the berths behind it run out into both wings under their own roofs
    roof, _ = cabin(m, [(19.5, 10), (17, 18), (12, 24), (-20, 24), (-24, 20), (-24.6, 10)], 13, 20.6, 0.1, sill=1.4, band=2.8)
    glass = roof & (m.x2 > -7.5) & (m.a2 > 11.2)
    body, zm = husk(m, st, top=4.0, bot=3.4)
    # shoulder armour down both flanks, broken at the bays
    for x0, x1 in ((-45, -26),):
        p = [(x0, 11.6), (x0 + 1.5, 16.6), (x1 - 1.5, 16.6), (x1, 11.6)]
        m.prism(p, 11.0, 20.6, SKIN, bevel=2.2)
        m.ink((m.dist(p) > 0) & (np.abs(m.a2 - 12.6) < 0.4), CU, only=GREEN)
        m.vent((x0 + x1) / 2 - 3, (x0 + x1) / 2 + 3, 13.4, 14.8, slat=BELLY, step=1.0)
    bay(m, -43.0, -24.6, 9.4, 19.0, 3)
    skylight(m, -7.6, 13.4, 9.6, 21.6)
    m.ink(glass, "glass")
    bed = np.sin(m.x2 * 1.1) + np.sin(m.y2 * 1.3 + 1.0) + 0.6 * np.sin(m.x2 * 2.3 + m.y2 * 1.9)
    m.ink(glass & (bed > 0.9), SKIN)
    m.ink(glass & (bed > 1.7), LIGHT)
    m.ink(glass & (np.mod(m.x2 + 7.6, 5.25) < 0.6), BELLY)
    m.ink(roof & (np.abs(m.x2 + 8) < 0.5) & (m.a2 > 11.2), CU)
    m.ink(roof & (m.x2 < -10) & (np.abs(m.a2 - 15) < 1.7) & (m.x2 > -18), "glass")       # over the berths
    m.ink(roof & (m.x2 < -9.4) & (np.abs(np.abs(m.a2 - 15) - 1.9) < 0.4) & (m.x2 > -18.6), CU)
    lamps(m, body, 8.0, -48, 52)
    # the bridge: a low wedge with one wide window
    m.loft([(24, 9.4, 14, 17, 22.0), (31, 9.2, 13, 16.4, 22.4), (40, 7.4, 10, 13.4, 18.4), (48, 4.6, 8, 11, 13.8)], SKIN, top=3.6, bot=4)
    m.canopy([(33, 6.2, 14, 18.6, 22.6), (38, 6.4, 12, 16.2, 21.2), (45, 5.0, 9, 12.4, 16.6), (52, 2.4, 7, 9.6, 11.6)], BELLY, bows=(41,), rim=0.7)
    m.ink(m.rect(24, 32, 0, 0.8), CU, only=GREEN)
    m.anchor("seat", 41, 0)
    # engines
    m.tube((-25, 30, 10.0), (-52, 30, 10.0), 6.6, SKIN, r2=6.2)
    m.tube((-22.4, 30, 10.0), (-25, 30, 10.0), 5.0, CU, r2=6.6)
    q = np.hypot(m.AY - 30, m.Z - 10)
    m.fill((q < 4.4) & (m.X > -23.6) & (m.X < -21), "dark")
    m.paint((q < 7) & (m.X < -26) & (m.X > -52) & (np.mod(m.X, 8.0) < 0.6), SEAM, only=GREEN)
    m.paint((q < 7) & (np.abs(m.X + 45) < 1.0), CU, only=GREEN)
    m.tube((-46, 30, 10.0), (-53, 30, 10.0), 6.4, BELLY, r2=6.0)
    nozzle(m, -60, 30, 10.0, 6.0, 9)
    nozzle(m, -64, 0, 10.0, 5.6, 10)
    m.fin([(-38, 20), (-54, 20), (-60, 33), (-53, 33)], 12.0, 0.3, 2.2, SKIN)
    m.fin([(-38, 20), (-39.8, 20), (-54.8, 33), (-53, 33)], 12.0, 0.3, 2.4, CU)
    m.barrel(32, 48, 9.0, 4.8, 1.3, sleeve=BELLY)
    m.anchor("door", 22, 11.5)
    m.anchor("tractor", 0, 0)
    m.lamp(24, 13.0, "lamp_amber", 0.6)
    m.edges({SKIN: LIGHT, CU2: CU}, 2.2)
    m.nav(-31, 38.6, -53)
    cargo(m, [(-40, 10), (0, 13), (20, 12)])
    return m


MODELS = {"vx_ship_samara": samara, "vx_ship_arbour": arbour}
USED = {"samara": (26, dict(dirt=0.2, chips=0.5, rust=0.0)), "arbour": (40, dict(dirt=0.5, chips=0.5, rust=0.0))}
