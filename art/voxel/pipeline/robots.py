"""Galaxy at Large: ROBOTS AND VEHICLES in fine voxels: the working fleet in
space (drones, diggers, haulers, the big industrial ships), the companion bots
and the ground rover. Built with the ships' own kit (fine_kit.py shapes,
fine_wear.py years of use), so a drone and the ship it serves match.

Run from the repo root:
    python3 art/voxel/pipeline/robots.py [names or name starts...]

Units are old voxels (1.5 world units), x forward, port +y, z up; the grid is
finer (manifest "fine"). Sizes and anchors match the models these replaced.
No plain boxes: bodies are lofts, limbs are sweep()s, tubs and decks are round,
engines sit in nacelle()s and crawlers run on three-cornered track()s.
Everything moves, in one of three ways (godot/src/art/machines.gd):

  frames   small machines are whole models a frame: vx_drone_miner_0..3.
           The plain name is the machine at rest (thumbnails, shops).
  tools    big ones carry their moving part as a model of its own, listed in
           the manifest as "tools": [{sprite, frames, at, z}]: cutter heads,
           the excavator's wheel, radar dishes.
  loads    freighters and haulers show what they carry: _load0 (bare racks)
           up to the plain name (full).

Wear goes on before the moving parts, so a frame never changes the paint.
Companion bots: art/voxel/pipeline/companions.py. Rover: ground_vehicles.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import fine_wear as W  # noqa: E402
import voxlib as V  # noqa: E402
from fine_kit import Hull, pchip  # noqa: E402

A, A2, O, O2 = "white", "white2", "orange", "orange2"
G, G2, S, S2 = "gunmetal", "gunmetal2", "steel", "steel2"
TAU = 2 * math.pi


# ================================================================ helpers


def used(m, seed, n=20, tall=False, **kw):
    """Fittings and wear, in that order."""
    m.edges({A2: A, G2: G, O2: O}, 1.0)
    W.busy(m, seed, n, tall)
    W.wear(m, seed, **{"dirt": 0.8, "rust": 0.7, **kw})
    return m


def heap(m, mask, cx, cy, rx, ry, z0, z1, seed=3):
    """Raw ore piled in a bin."""
    rng = np.random.default_rng(seed)
    lump = rng.random((m.sx // 3 + 2, m.sy // 3 + 2)).repeat(3, 0).repeat(3, 1)[:m.sx, :m.sy]
    hp = z1 - ((m.x2 - cx) / rx) ** 2 * 1.6 - ((m.y2 - cy) / ry) ** 2 * 1.6 + lump * 1.7
    m.fill(mask[:, :, None] & (m.Z < hp[:, :, None]) & (m.Z > z0), "ore_grey", only_empty=True)
    m.ink(mask & (lump < 0.25), "rock3")
    m.ink(mask & (lump > 0.74), "copper")
    m.ink(mask & (lump > 0.92), "brass")


def pod(m, x0, x1, y, z, r, mat=A, dark=G, bands=()):
    """Round engine or tank pod, both sides."""
    L = x1 - x0
    m.loft([(x0, r * 0.84, z - r * 0.86, z, z + r * 0.86), (x0 + L * 0.25, r, z - r, z, z + r), (x0 + L * 0.72, r, z - r, z, z + r),
            (x1, r * 0.4, z - r * 0.45, z, z + r * 0.45)], mat, yc=y, top=2.2, bot=2.2)
    near = np.abs(m.AY - y) < r + 0.4
    m.paint(near & (m.Z < z - r * 0.4) & (m.X > x0) & (m.X < x1), dark, only=(mat,))
    for a, b, c in bands:
        m.paint(near & (m.X > a) & (m.X < b) & (m.Z > z - r * 0.5), c, only=(mat,))


def eye(m, x, y, z, r, mat="cyan", rim="dark"):
    """A round sensor looking forward, with a lit ring and a bright middle."""
    q = np.hypot(m.Y - y, m.Z - z)
    m.fill((np.abs(m.X - x) < 1.1) & (q < r + 0.55), rim)
    m.fill((m.X > x) & (m.X < x + 1.5) & (q < r), mat + "_dim" if mat + "_dim" in V.M else mat)
    m.fill((m.X > x) & (m.X < x + 1.9) & (q < r * 0.55), mat)


def screw(m, x0, y, z, r, L, ph, tip=True, both=True):
    """An auger pointing forward, turned by ph of a turn."""
    dy, dz = (m.AY if both and y else m.Y) - y, m.Z - z
    rr = np.hypot(dy, dz)
    t = (m.X - x0) / L
    on = (t >= 0) & (t <= 1)
    cone = r * (1 - 0.88 * np.clip(t, 0, 1) ** 1.3)
    turn = np.mod(np.arctan2(dz, dy) / TAU + (m.X - x0) / (L / 3.0) - ph, 1.0)
    m.fill(on & (rr <= cone * 0.72), "opt_iron2")
    m.fill(on & (rr <= cone + 0.2) & (turn < 0.4), S)
    m.fill(on & (rr <= cone + 0.2) & (rr > cone - 0.55) & (turn < 0.16), "white2")
    if tip:
        m.fill((t > 0.9) & (t <= 1.06) & (rr <= 0.7), "laser")


def drum(m, x, z, r, y0, y1, ph, teeth=8, core=G, bit=S, band=O, taper=0.0):
    """A toothed roller lying across the ship (axis y), turned ph of a tooth.
    taper: how much thinner its ends are, so it bulges like a barrel."""
    dx, dz = m.X - x, m.Z - z
    slim = 1 - taper * np.abs((m.Y - (y0 + y1) / 2) / ((y1 - y0) / 2)) ** 2.2
    rr, a = np.hypot(dx, dz) / np.maximum(slim, 0.2), np.arctan2(dz, dx)
    on = (m.Y > y0) & (m.Y < y1)
    row = np.floor((m.Y - y0) / 2.0)
    k = np.mod(a / TAU * teeth + ph + 0.5 * np.mod(row, 2), 1.0)
    m.fill(on & (rr < r * 0.8), core)
    m.fill(on & (rr < r * 0.84) & (np.mod(row, 3) == 1) & (rr > r * 0.6), band)
    m.fill(on & (rr < r) & (rr > r * 0.7) & (k < 0.34) & (np.mod(m.Y - y0, 2.0) < 1.5), bit)
    m.fill(on & (rr < r) & (rr > r * 0.9) & (k < 0.17) & (np.mod(m.Y - y0, 2.0) < 1.5), "white2")


def track(m, x0, x1, y0, y1, h, ph=0.0, guard=A, trim=O):
    """Three-cornered crawler track: long on the ground, one drive wheel on
    top, under a curved mudguard. Its links move ph of a link."""
    cx, r = (x0 + x1) / 2, h * 0.2
    foot = (x1 - x0) / 2 - r
    top = h * 1.3 - r
    tri = [(cx - foot, r), (cx + foot, r), (cx + foot * 0.12, top), (cx - foot * 0.12, top)]
    x, z = m.X[:, :, 0] + 0 * m.Z[:, 0, :], m.Z[:, 0, :] + 0 * m.X[:, :, 0]
    d, ins = np.full(x.shape, 1e9), np.zeros(x.shape, bool)
    along, run = np.zeros(x.shape), 0.0
    for (ax, az), (bx, bz) in zip(tri, tri[1:] + tri[:1]):
        L = math.hypot(bx - ax, bz - az)
        t = np.clip(((x - ax) * (bx - ax) + (z - az) * (bz - az)) / L ** 2, 0, 1)
        e = np.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az))
        along = np.where(e < d, run + t * L, along)
        d = np.minimum(d, e)
        run += L
        ins ^= ((az > z) != (bz > z)) & (x < (bx - ax) * (z - az) / (bz - az + 1e-12) + ax)
    q = (np.where(ins, -d, d) - r)[:, None, :]            # 0 at the outside of the belt
    n = round(run / 2.0)
    link = (np.mod(along / run * n - ph, 1.0) < 0.6)[:, None, :]
    on = (m.AY > y0) & (m.AY < y1)
    m.fill(on & (q < -0.4), "dark")
    m.fill(on & (q < 0) & (q > -1.1) & link, S2)
    m.fill(on & (q < 0) & (q > -1.1) & ~link, G2)
    ym = (y0 + y1) / 2
    for wx, wz, wr in ((cx - foot, r, r), (cx + foot, r, r), (cx, r, r * 0.9), (cx, top - r * 0.5, r * 1.5)):
        w = np.hypot(m.X - wx, m.Z - wz)
        m.fill((m.AY > y1 - 0.8) & (m.AY < y1 + 0.3) & (w < wr), G)
        m.fill((m.AY > y1 - 0.8) & (m.AY < y1 + 0.6) & (w < wr * 0.45), O)
    m.tube((cx, max(y0 - 3, 0), top - r * 0.5), (cx, ym, top - r * 0.5), h * 0.17, S2)       # axle
    # mudguard: a shell over the top corner that thins out down both slopes
    lip = (q > 0.5) & (q < 1.5) & (m.Z > h * 0.62) & (np.abs(m.AY - ym) < (y1 - y0) / 2 + 0.5)
    m.fill(lip, guard)
    m.fill(lip & ((np.abs(m.AY - ym) > (y1 - y0) / 2 - 0.4) | (m.Z < h * 0.62 + 1.0)), trim)


def oval(cx, cy, rx, ry, n=36, p=2.0):
    """Outline of an ellipse (p 2) or a softer square (p 3+), for prism()."""
    out = []
    for i in range(n):
        c, s_ = math.cos(TAU * i / n), math.sin(TAU * i / n)
        out.append((cx + rx * math.copysign(abs(c) ** (2 / p), c), cy + ry * math.copysign(abs(s_) ** (2 / p), s_)))
    return out


def sweep(m, st, mat, tall=1.0, trim=None, n=26):
    """A curved limb through stations (x, y, z, r), both sides: claws, jaws,
    booms. tall: its height over its width; trim: colour of its outer edge."""
    st = np.asarray(st, float)
    u = np.linspace(0, 1, len(st))
    t = np.linspace(0, 1, n)
    P = np.stack([pchip(u, st[:, k], t) for k in range(4)], 1)
    q = np.full(m.g.shape, 9.0, np.float32)
    for x, y, z, r in P:
        np.minimum(q, ((m.X - x) ** 2 + (m.AY - y) ** 2 + ((m.Z - z) / tall) ** 2) / r ** 2, out=q)
    m.fill(q <= 1, mat)
    if trim:
        m.paint((q <= 1) & (q > 0.55) & (m.Z > np.interp(m.X, np.sort(P[:, 0]), P[np.argsort(P[:, 0]), 2])), trim, only=(mat,))
    return q <= 1


def nacelle(m, x0, x1, y, z, r, mat=A, band=O, shell=2.0):
    """A round engine housing that swells aft and tapers into the hull ahead."""
    L = x1 - x0
    m.loft([(x0, r * 0.95, z - r * 0.95, z, z + r * 0.95), (x0 + L * 0.2, r * 1.14, z - r * 1.14, z, z + r * 1.14), (x0 + L * 0.55, r, z - r, z, z + r),
            (x1, r * 0.3, z - r * 0.35, z, z + r * 0.3)], mat, yc=y, top=shell, bot=2.2)
    near = np.hypot((m.AY if y else m.Y) - y, m.Z - z) < r * 1.3
    m.paint(near & (m.X > x0 + L * 0.12) & (m.X < x0 + L * 0.12 + max(0.8, r * 0.3)), band, only=(mat,))
    m.paint(near & (m.X > x0 + L * 0.34) & (m.X < x0 + L * 0.34 + 0.6), G2, only=(mat,))
    m.paint(near & (m.Z < z - r * 0.55) & (m.X > x0) & (m.X < x1), G, only=(mat,))


def lights(m, x, y, xt):
    m.nav(x, y, xt)


def bridge(m, x0, x1, w, z0, z1, mat=A, trim=O):
    """A teardrop bridge: round brow, a wrap-round window band, a tail that
    slopes down into the hull behind it."""
    L, h = x1 - x0, z1 - z0
    m.loft([(x0 - L * 0.45, w * 0.3, z0 - 1, z0, z0 + h * 0.25), (x0 + L * 0.1, w * 0.8, z0 - 1, z0 + 0.5, z0 + h * 0.8), (x0 + L * 0.5, w, z0 - 1, z0 + 1, z1),
            (x1 - L * 0.12, w * 0.8, z0 - 1, z0 + 1, z0 + h * 0.74), (x1, w * 0.35, z0 - 1, z0, z0 + h * 0.3)], mat, top=2.5, bot=6)
    in_ = (np.abs(m.Y) < w + 1) & (m.X > x0 + L * 0.42) & (m.X < x1 + 1)
    m.paint(in_ & (m.Z > z0 + h * 0.36) & (m.Z < z0 + h * 0.72), "glass", only=(mat,))
    m.paint(in_ & (m.Z > z0 + h * 0.36) & (m.Z < z0 + h * 0.6) & (np.mod(np.floor((m.X + m.AY) / 1.5), 5) == 0), "window", only=("glass",))
    m.sheet(m.rect(x0 + L * 0.05, x0 + L * 0.5, 0, w * 0.34), trim, 1)


def export(m, name, **extra):
    m.extra.update(extra)
    w = (m.sx + 4) * (m.sz + 1)
    assert w <= 16384, (name, w)
    man = m.export(name, blend=False, preview=False, pad=2)
    print("%-28s %3dx%3dx%2d  %s" % (name, m.sx, m.sy, m.sz, {k: len(a) for k, a in man["anchors"].items()}), flush=True)


# ================================================================ drones


def miner(k=0, work=0):
    """Mining drone: a beetle-backed pod between two engine drums, one big eye,
    and a focusing head whose three prongs spin round the beam."""
    m = Hull(24, 20, 13, 0.4)
    m.loft([(-8, 2.4, 2.4, 5, 7.6), (-3, 4.6, 1.2, 5, 10), (2, 4.4, 1.2, 5, 9.6), (6.4, 2.2, 2.4, 4.6, 6.8)], A, top=2.4, bot=2.2)
    m.paint((m.Z < 4) & (m.AY < 5), G, only=(A,))
    m.paint((m.X > -5.2) & (m.X < -3.6) & (m.AY < 6), O, only=(A,))
    m.paint((m.X > -0.4) & (m.X < 0.4) & (m.AY < 6), G2, only=(A,))
    m.sheet(m.rect(-2.8, -0.8, 0, 2.0), O, 1)
    pod(m, -8.4, 3.2, 6.6, 5, 2.3, A, G, ((-4.4, -3.0, O),))
    m.tube((-2.6, 3.5, 5), (-2.6, 5.5, 5), 1.5, S2)
    m.bell(-10.2, 6.6, 5, 2.1, 3.0, key=False)
    used(m, 11, 8)
    eye(m, 4.6, 0, 7.0, 1.5)
    # the head: a collar on the chin, prongs that open out as it cuts
    m.fill((m.X > 4) & (m.X < 7) & (np.hypot(m.Y, m.Z - 3.4) < 2.2), G2)
    r, a = np.hypot(m.Y, m.Z - 3.4), np.arctan2(m.Z - 3.4, m.Y)
    out = 1.2 + 0.9 * work
    p = np.mod(a / TAU * 3 + k / 4.0, 1.0)
    m.fill((m.X > 6.4) & (m.X < 10.6) & (np.abs(r - out - (10.6 - m.X) * 0.12) < 0.75) & (np.abs(p - 0.5) < 0.24), S)
    m.fill((m.X > 9.8) & (m.X < 10.9) & (np.abs(r - out) < 0.75) & (np.abs(p - 0.5) < 0.24), O)
    m.fill((m.X > 6) & (m.X < 8.2 + work) & (r < 0.9), "laser" if work else "ember")
    m.anchor("muzzle", 10, 0)
    m.lamp(-6.4, 0, "lamp_amber", 0.5)
    for s in (1, -1):
        m.anchor("engine", -10, 6.6 * s)
    m.nav(-1.6, 6.6, -7.2)
    return m


def collector(jaw=0, load=0):
    """Collector drone: a round ore bowl with an orange rim, two curved claws
    reaching round a turquoise pull field, a domed head behind and an engine
    on each hip."""
    m = Hull(26, 24, 12, 0.4)
    cx, R = -0.8, 5.6
    q = np.hypot(m.X - cx, m.Y)
    m.loft([(-10, 1.6, 2.6, 4.4, 6.2), (-7, 3.4, 1.4, 4.4, 8.6), (-4.6, 4.4, 1, 4.4, 8.4), (-2, 3, 1, 4, 6)], A, top=2.2, bot=2.4)
    m.paint((m.X < -4) & (m.Z < 3.2), G, only=(A,))
    # hips and engines, toed out
    m.tube((-4, 4, 4.6), (-6, 7, 4.6), 1.3, S2)
    nacelle(m, -9.4, -0.6, 7.6, 4.6, 1.9)
    m.bell(-11.4, 7.6, 4.6, 1.8, 2.6, key=False)
    m.bell(-11.8, 0, 4.4, 2.0, 2.8, key=False)
    # the bowl: a ribbed dish
    m.fill(((q / R) ** 2 + ((m.Z - 8) / 7.4) ** 2 < 1) & (m.Z < 8), G)
    a = np.arctan2(m.Y, m.X - cx)
    m.paint((q > 2) & (m.X > -5) & (np.mod(a / TAU * 14, 1) < 0.3) & (m.Z < 7), S2, only=(G,))
    m.fill((np.hypot(q - R + 0.3, m.Z - 8) < 1.05), O)
    used(m, 12, 6)
    m.fill((q < R - 1.0) & (((q / (R - 0.9)) ** 2 + ((m.Z - 8.6) / 6.4) ** 2) < 1), "empty")
    m.ink((q[:, :, 0] < R - 1.1), "dark", only=(G,))
    if load:
        heap(m, q[:, :, 0] < R - 1.0, cx, 0, 5, 5, 1.5, 9.8, 5)
    # head: a dome with one eye over the bowl
    m.loft([(-9, 1.2, 6, 7, 8.4), (-7.4, 2.4, 6, 7.4, 10), (-5.6, 1.6, 6, 7.6, 9.4)], A, top=2, bot=3)
    m.fill((np.hypot(m.Y, m.Z - 8.7) < 1.0) & (m.X > -6.4) & (m.X < -5.0), "cyan")
    # field and claws, jaw 0 shut .. 3 wide open
    m.fill((m.X > 3.4) & (m.X < 5.4) & (m.AY < 3.4) & (np.abs(m.Z - 3.8) < 1.9 - m.AY * 0.25) & (q < R + 0.4) & (q > R - 1.0), "tractor" if jaw else "tractor_dim")
    ang = math.radians(-20 + 17 * jaw)
    ux, uy = math.cos(ang), math.sin(ang)
    px, py = 2.6, 5.4
    st = []
    for s, t, r in ((0, 0, 1.5), (2.6, 1.5, 1.45), (5.4, 1.5, 1.2), (7.6, 0.1, 0.85), (8.8, -1.9, 0.45)):
        st.append((px + s * ux - t * uy, py + s * uy + t * ux, 4.0, r))
    claw = sweep(m, st, S, 1.5)
    far = np.hypot(m.X - px, m.AY - py)
    m.paint(claw & (far > 6.4), O, only=(S,))
    m.paint(claw & (np.abs(far - 3.4) < 0.5), G2, only=(S,))
    m.fill((np.hypot(m.X - px, m.AY - py) < 1.5) & (m.Z > 1.4) & (m.Z < 7.2), G)
    m.fill((np.hypot(m.X - px, m.AY - py) < 0.8) & (m.Z > 6) & (m.Z < 7.8), O)
    m.anchor("tractor", 7.5, 0)
    m.anchor("engine", -11, 0)
    m.nav(-5.0, 7.6, -8.0)
    return m


def leg(m, hip, knee, foot, r=0.8):
    """One leg a side: thigh, shin with a piston, a clawed foot."""
    m.tube(hip, knee, r * 1.15, A2)
    m.tube(knee, foot, r * 0.9, S)
    mid = [(a + b) / 2 for a, b in zip(hip, knee)]
    m.tube((mid[0], mid[1], mid[2] - 1.1), ((knee[0] + foot[0]) / 2, (knee[1] + foot[1]) / 2, (knee[2] + foot[2]) / 2), r * 0.4, "bare_metal")
    q = np.sqrt((m.X - knee[0]) ** 2 + (m.AY - knee[1]) ** 2 + (m.Z - knee[2]) ** 2)
    m.fill(q < r * 1.5, O)
    m.fill((np.hypot(m.X - foot[0], m.AY - foot[1]) < r * 1.9) & (m.Z > foot[2] - 0.6) & (m.Z < foot[2] + 0.7), G2)


def robot(k=0, out=0):
    """Surface robot: a six-legged stripper. In flight the legs fold up along
    the body; on the rock they spread and it treads its way over it."""
    m = Hull(30, 30, 16, 0.42)
    m.prism([(5, 0), (4, 4.4), (-6, 5), (-8, 3.4), (-8, 0)], 2.6, 6, G, bevel=0.6, under=1.4)
    m.loft([(-7.6, 3.2, 4.6, 6, 8.4), (-3, 5.2, 4.6, 6, 10.6), (2, 4.8, 4.6, 6, 10.2), (5.2, 3.0, 4.6, 6, 8.0)], A, top=2.8, bot=5)
    m.paint((np.abs(m.X + 1.0) < 0.35) & (m.AY < 6), G2, only=(A,))
    m.sheet(m.rect(-6, -2, 0, 2.6), O, 1)
    m.vent(-5.4, -2.6, 3.0, 4.4, step=0.7)
    m.chevrons(m.rect(-7.4, -6.4, 0, 3.2), w=1.4)
    m.prism([(-8, 0), (-8, 3.6), (-10, 3), (-10, 0)], 3.6, 8.8, G, bevel=0.8)
    m.bell(-11.6, 2.2, 5.6, 1.7, 2.6)
    used(m, 13, 8)
    # head: a brow over two eyes
    m.loft([(3.4, 1.8, 4.6, 6, 8), (5.6, 3.1, 4.2, 6, 9.2), (7.8, 2.8, 4.6, 6, 8.8), (9.4, 1.5, 5, 6.2, 7.8)], A, top=2.2, bot=2.4)
    m.fill((m.X > 7.4) & (m.X < 9.2) & (m.AY < 2.4) & (m.Z > 5.4) & (m.Z < 7.4), "dark", only_solid=True)
    m.fill((m.X > 7.6) & (m.X < 9.6) & (np.abs(m.AY - 1.3) < 0.7) & (m.Z > 5.8) & (m.Z < 7.0), "cyan")
    m.tube((4.6, 2.4, 9), (6.2, 2.4, 9), 0.7, "lamp_amber")
    for i, (hx, spread) in enumerate(((3.4, 3.2), (-1.4, 0.0), (-5.8, -3.0))):
        if out:
            up = 1.6 if (i + k) % 2 == 0 and k % 2 else 0.0
            sw = 1.3 * math.sin(TAU * (k / 4.0 + i / 2.0))
            leg(m, (hx, 4.4, 5), (hx + spread * 0.6 + sw * 0.5, 9.0, 7.4 + up * 0.5), (hx + spread + sw, 12.4, 0.8 + up))
        else:
            leg(m, (hx, 4.4, 4.6), (hx - 1.4, 7.6, 5.4), (hx - 5.0 + i * 0.4, 7.0, 2.6), 0.75)
    for s in (1, -1):
        m.fill((np.hypot(m.X - 1.5, m.Y - 4.8 * s) < 2.0) & (m.Z > 6) & (m.Z < 10.4), G)
        m.fill((np.hypot(m.X - 1.5, m.Y - 4.8 * s) < 1.1) & (m.Z > 10) & (m.Z < 11), O)
        m.anchor("arm", 1.5, 4.8 * s)
    m.nav(-6.4, 3.4, -9.0)
    m.parts = {"arm": {"sprite": "vx_drone_robot_arm", "mounts": "arm", "mirror_starboard": True}}
    return m


def robot_arm(k=0):
    """The robot's arm, its root 7 back from the middle; claw k: 0 open, 1, 2 shut."""
    m = Hull(20, 9, 8, 0.4)
    m.fill((np.hypot(m.X + 7, m.Y) < 2.1) & (m.Z < 6.4), G)
    m.fill((np.hypot(m.X + 7, m.Y) < 1.1) & (m.Z >= 6) & (m.Z < 7), O)
    m.tube((-6, 0, 4), (0, 0, 4.4), 1.5, A, yside=False)
    m.paint((m.X > -3.6) & (m.X < -2) & (m.Z > 4), O, only=(A,))
    m.tube((-5.6, 1.7, 3.2), (0.6, 1.5, 3.8), 0.45, "bare_metal")
    m.fill((np.hypot(m.X - 1, m.Z - 4.2) < 1.9) & (m.AY < 1.8), G)
    m.fill((np.hypot(m.X - 1, m.Z - 4.2) < 0.9) & (m.AY < 2.2), O)
    m.tube((1.6, 0, 4.2), (5.4, 0, 3.6), 1.1, S)
    m.fill((np.abs(m.X - 5.6) < 0.9) & (m.AY < 1.9) & (np.abs(m.Z - 3.6) < 1.5), G2)
    m.fill((np.abs(m.X - 6.5) < 0.5) & (m.AY < 0.9) & (np.abs(m.Z - 3.6) < 0.8), "tractor")
    w = (3.1, 2.2, 1.2)[k]
    m.tube((5.8, 1.5, 3.6), (7.6, w, 3.6), 0.7, S)
    m.tube((7.6, w, 3.6), (9.6, max(w - 1.9, 0.35), 3.6), 0.6, "bare_metal")
    m.anchor("tip", 8.0, 0)
    return m


def tanker(k=0):
    """Refuelling drone: two round tanks in a cradle and a boom on the nose that
    slides out, k thirds, to fill a ship."""
    m = Hull(34, 22, 14, 0.42)
    m.loft([(-9, 2, 2, 4, 6), (-4, 3, 1.6, 4, 6.6), (4, 3, 1.6, 4, 6.6), (8, 1.6, 2.4, 4, 5.6)], G, top=3, bot=2.4)
    m.loft([(-7.6, 1.6, 2.6, 5.6, 8.4), (-4, 4.2, 1.4, 5.6, 10), (1.6, 4.2, 1.4, 5.6, 10), (5.4, 1.4, 2.8, 5.6, 8.2)], A, yc=5.0, top=2.1, bot=2.1)
    for x in (-5.4, -1.2, 3.0):
        m.paint((np.abs(m.X - x) < 0.6) & (m.AY > 0.6), O, only=(A,))
    m.paint((m.Z < 3.6) & (m.AY > 1), G, only=(A,))
    m.loft([(-9.8, 1.6, 3.4, 5.6, 7.4), (-7.4, 2.6, 3, 6, 10), (-4.4, 1.8, 4, 6.4, 9.2), (-2.4, 0.6, 5, 6.4, 7.2)], A2, top=2.1, bot=2.2)
    m.paint((np.abs(m.X + 7.6) < 0.5) & (m.AY < 3) & (m.Z > 5), O, only=(A2,))
    m.tube((-6.4, 1.4, 5.2), (-8, 3.0, 5.2), 1.6, S2)
    m.bell(-11.2, 3.0, 5.2, 2.1, 3.0)
    used(m, 14, 8)
    # fuel gauge down the spine, valves, the eye
    m.fill((m.X > -2.4) & (m.X < 4) & (m.AY < 0.8) & (m.Z > 5.6) & (m.Z < 7.4), "dark")
    m.fill((m.X > -2.0) & (m.X < 3.6) & (m.AY < 0.45) & (m.Z > 7) & (m.Z < 7.8) & (np.mod(np.floor(m.X), 2) == 0), "lamp_green")
    for x in (-3.2, 1.0):
        m.fill((np.abs(np.hypot(m.X - x, m.AY - 5) - 0.9) < 0.4) & (m.Z > 9.6) & (m.Z < 11), "war_red")
    m.loft([(3.4, 1.4, 4, 6, 7.6), (5.6, 2.8, 3.6, 6, 9.2), (7.6, 2.4, 4, 6, 8.8), (8.8, 1.2, 5, 6.4, 7.8)], A, top=2.1, bot=2.4)
    eye(m, 7.6, 0, 6.8, 1.2)
    reach = 1.7 * k
    m.tube((5, 0, 3.4), (9.6, 0, 3.4), 1.3, G2)
    m.tube((8, 0, 3.4), (10.4 + reach, 0, 3.4), 0.8, "bare_metal")
    q = np.hypot(m.Y, m.Z - 3.4)
    m.fill((m.X > 10 + reach) & (m.X < 11.4 + reach) & (q < 1.7), O)
    m.fill((m.X > 11.2 + reach) & (m.X < 12.2 + reach) & (q < 1.2), "tractor" if k else "tractor_dim")
    m.anchor("tractor", 11 + reach, 0)
    m.nav(-2.0, 6.4, -8.4)
    return m


def deeprobot(k=0):
    """Deep-core driller: a mole. A humped body in overlapping armour rings
    that narrows to the tail, a big spiral drill for a snout, and four
    three-cornered tracks on stub axles."""
    m = Hull(36, 22, 20, 0.45)
    m.loft([(-11, 1.8, 6, 8, 10.4), (-7.4, 3.6, 4, 8, 13), (-2, 4.9, 3, 8.4, 15), (3, 4.9, 3.4, 9, 14.6), (7, 3.9, 5, 9, 13)], A, top=2.2, bot=2.2)
    m.paint((m.Z < 6.4), G, only=(A,))
    # armour rings, each lapping the one behind
    for x, w, z1 in ((4.6, 5.0, 14.8), (0.2, 5.4, 15.8), (-4.4, 4.8, 14.8)):
        q = np.hypot(m.Y / w, (m.Z - 8.6) / (z1 - 8.6))
        lap = (m.X > x - 1.6) & (m.X < x + 1.0) & (q < 1.0) & (m.Z > 6.4)
        m.fill(lap, A2)
        m.fill(lap & (m.X > x + 0.3), O)
    m.sheet(m.rect(-8.6, -6.4, 0, 1.4), O, 1)
    m.bell(-13.4, 2.6, 7.8, 1.9, 3.4)
    m.tube((-9.8, 2.6, 7.8), (-5.4, 2.6, 8.2), 1.8, G)
    # exhaust stacks leaning back
    m.tube((-3, 3.4, 13), (-6.2, 4.4, 17), 0.75, S2)
    m.tube((-5.8, 4.3, 16.4), (-6.4, 4.5, 17.4), 0.95, "ember")
    used(m, 15, 8)
    track(m, -11.4, -2.4, 5.6, 9.0, 6.4, k / 4.0)
    track(m, -1.4, 7.6, 5.6, 9.0, 6.4, k / 4.0)
    q = np.hypot(m.Y, m.Z - 9)
    m.fill((q < 4.4) & (m.X > 5.4) & (m.X < 6.6), G2)
    m.fill((q < 4.8) & (m.X > 6.4) & (m.X < 7.6), S)
    m.fill((q < 4.8) & (q > 3.8) & (m.X > 6.4) & (m.X < 7.6) & (np.mod(np.arctan2(m.Z - 9, m.Y) / TAU * 10, 1) < 0.4), O)
    screw(m, 7.4, 0, 9, 4.5, 9.6, k / 4.0)
    m.fill(((m.X - 4) ** 2 + (m.AY - 3.2) ** 2 + (m.Z - 14) ** 2) < 1.3, "lamp_amber")
    m.anchor("muzzle", 15, 0)
    m.nav(-7, 7.3, -9.4)
    return m


def titan(k=0):
    """Titan processor: a beetle. A domed shell split down the back round a
    glowing melt pot, two curved mandibles holding a barrel-shaped toothed
    roller, and four big three-cornered tracks."""
    m = Hull(44, 28, 20, 0.5)
    m.loft([(-16, 3.4, 4, 7, 9), (-12, 6.6, 2.6, 7.4, 12.4), (-5, 8.2, 2.4, 7.6, 15), (3, 7.4, 2.6, 7.4, 13.6), (9, 4.2, 3.4, 6.6, 9.6)], A, top=2.2, bot=2.6)
    m.paint((m.Z < 6.4), G, only=(A,))
    m.paint((np.abs(m.Z - 7.2) < 0.7) & (m.X < 7), O, only=(A,))
    m.paint((m.AY < 0.4) & (m.X < -9), G2, only=(A,))
    for x in (4.4, -12.4):
        m.paint((np.abs(m.X - x - m.AY * 0.18) < 0.45) & (m.Z > 7), G2, only=(A,))
    cx, R = -4.6, 5.0
    q = np.hypot(m.x2 - cx, m.y2)
    m.fill((q < R + 0.6)[:, :, None] & (m.Z > 9) & (m.Z < 15.6), G)
    m.fill(((q < R + 0.9) & (q > R - 0.8))[:, :, None] & (m.Z > 14.4) & (m.Z < 16.4), O)
    m.bell(-19.4, 2.6, 7, 2.3, 4.4)
    m.tube((-15.4, 2.6, 7), (-10, 2.8, 7.4), 2.3, G)
    used(m, 16, 14)
    hole = q < R - 0.8
    m.fill(hole[:, :, None] & (m.Z > 12.6), "empty")
    a = np.arctan2(m.y2, m.x2 - cx)
    m.ink(hole, "furnace")
    m.ink(hole & (np.mod(a / TAU * 3 + q / 4 - k / 4.0, 1) < 0.4), "molten")
    m.ink(hole & (q > R - 1.7), "ember")
    heap(m, hole & (m.x2 < cx - 1.6), cx - 3, 0, 3.4, 4, 12, 15.4, 8)
    for x, y in ((3.4, 3.4), (-11.4, 4.2)):                 # stacks raked back
        m.tube((x, y, 11), (x - 1.8, y + 0.8, 17.4), 1.1, G)
        m.tube((x - 1.6, y + 0.7, 16.6), (x - 1.9, y + 0.8, 17.6), 1.3, "ember")
    track(m, -16.4, -4.2, 8.4, 13, 8.2, k / 4.0)
    track(m, -3.4, 8.2, 8.4, 13, 7.6, k / 4.0)
    # face: a brow over two eyes
    m.fill((m.X > 7.4) & (m.X < 9.8) & (np.hypot(m.AY - 2.4, (m.Z - 8.6) * 1.3) < 1.9), "dark")
    m.fill((m.X > 7.4) & (m.X < 10.2) & (np.hypot(m.AY - 2.4, m.Z - 8.6) < 1.0), "cyan")
    drum(m, 16, 5.6, 5.0, -9.4, 9.4, k / 4.0, 7, taper=0.34)
    # mandibles, out from the shoulders and round the roller
    sweep(m, [(5, 5.6, 8, 2.4), (9.6, 9.4, 8.4, 2.3), (14.4, 11.4, 7.2, 2.0), (18.6, 11.0, 5.6, 1.5), (21, 8.6, 4.4, 0.6)], A, 1.25, trim=O)
    m.fill((np.hypot(m.X - 16, m.Z - 5.8) < 1.9) & (m.AY > 9) & (m.AY < 13.6), G)
    m.fill((np.hypot(m.X - 16, m.Z - 5.8) < 1.0) & (m.AY > 9) & (m.AY < 14), O)
    for s in (1, -1):
        m.anchor("muzzle", 19, 4.5 * s)
    m.nav(-10, 10.6, -14)
    return m


# ================================================================ ships


def stern(m, x0, x1, engines, z, r, w, z0, z1, mat=A, band=O):
    """A stern with no flat back: a housing round each engine and a humped
    fairing that ties them into the hull. engines: their |y|; w: half width
    of the fairing where it meets the hull at x1."""
    L = x1 - x0
    m.loft([(x0 + L * 0.12, w * 0.5, z - r * 0.7, z, z + r * 0.8), (x0 + L * 0.45, w * 0.86, z0 + 1, z, z1 - 0.6), (x0 + L * 0.8, w, z0, z, z1),
            (x1 + L * 0.35, w * 0.8, z0 + 1, z, z1 - 2)], mat, top=2.4, bot=2.4)
    for y in engines:
        nacelle(m, x0, x1 + L * 0.5, y, z, r, mat, band)


def shuttle():
    """Cargo shuttle: a rounded lifting body, a big cab, a hold with two doors
    along its back and stub wings with engine pods."""
    m = Hull(44, 32, 16, 0.5)
    m.loft([(-15, 5, 2.4, 5, 10), (-9, 6.6, 1.2, 5, 11.6), (4, 6.4, 1.0, 5, 11.2), (11, 5, 1.2, 4.6, 8.6), (17, 2.2, 2.2, 4, 5.2)], A, top=3.0, bot=3.4)
    m.paint((m.Z < 3.6), G, only=(A,))
    m.paint((np.abs(m.Z - 4.2) < 0.6) & (m.X < 12), O, only=(A,))
    m.prism([(1, 5), (-7, 12.6), (-12, 13.4), (-13, 12), (-13, 5)], 3.2, 5.6, A, bevel=0.9, trim=O, tw=1.0)
    pod(m, -14.6, -4, 10.4, 5.4, 2.4, A2, G, ((-8, -6.6, O),))
    m.canopy([(7, 4.0, 4, 8.4, 10.8), (10.4, 4.2, 4, 7.4, 10.6), (14, 2.6, 3, 5.6, 7.6), (16, 1.0, 3, 4.8, 5.4)], G, bows=(10.6,))
    m.cut(m.rect(-11.6, 5, 0, 4.4) & ~m.rect(-11.2, 4.6, 0.3, 4.1), 1, G2)
    m.sheet(m.rect(-9.6, -5.4, 1.2, 3.4), O, 1)
    m.fin([(-15, 9), (-9, 10), (-13.6, 15.4), (-15.6, 15.4)], 3.6, 0.15, 1.0, A, trim=O, tw=0.8)
    m.bell(-18.4, 2.6, 6.2, 2.3, 4.0)
    m.bell(-17, 10.4, 5.4, 2.0, 3.0, key=False)
    used(m, 21, 18)
    m.fill((m.X > -8) & (m.X < 5) & (np.abs(m.Z - 6.6) < 0.5) & (m.AY > 5) & (np.mod(np.floor(m.X), 3) == 0), "window", only_solid=True)
    m.anchor("engine", -18, 0)
    m.nav(-12.0, 12.4, -14.0)
    return m


def cutter(m, x, y, z, r, L, k):
    """A cutter head: collar, three studded cones turned by k."""
    screw(m, x, y, z, r, L, k / 4.0)
    q = np.hypot(m.AY - y if y else m.Y, m.Z - z)
    m.fill((m.X > x - 1.8) & (m.X < x + 0.4) & (q < r + 0.5), O)
    m.fill((m.X > x - 1.8) & (m.X < x - 1.0) & (q < r + 0.8), G2)


def barge():
    """Mining barge: three round ore tubs a side slung on ribs from a whale-
    backed spine, a teardrop cab, and a curved boom at the bow that carries
    the four cutter heads (tools)."""
    m = Hull(56, 34, 20, 0.5)
    m.loft([(-21, 3, 4, 7, 10), (-15, 5, 2, 7, 12.6), (-4, 4.4, 1.4, 7, 11.6), (9, 5, 1.6, 7, 12), (17, 3, 3, 6.4, 8.6)], A, top=2.4, bot=2.4)
    m.paint((m.Z < 5), G, only=(A,))
    m.sheet(m.rect(-13, 1, 0, 0.8), O, 1)
    tubs = ((9.0, 9.0, 4.3), (-1.0, 9.8, 5.0), (-11.6, 9.2, 5.0))
    for x, y, r in tubs:
        m.tube((x, 0, 6), (x, y, 5), 1.5, S2)
        q = np.hypot(m.X - x, m.AY - y)
        m.fill(((q / r) ** 2 + ((m.Z - 9) / 7.6) ** 2 < 1) & (m.Z < 9), A)
        a = np.arctan2(m.AY - y, m.X - x)
        m.paint((q < r + 0.3) & (m.Z < 8) & (np.mod(a / TAU * 12, 1) < 0.28), G2, only=(A,))
        m.paint((q < r + 0.3) & (m.Z < 4), G, only=(A,))
    m.tube((14, 11.6, 6.6), (5, 14.4, 6.6), 0.7, S)                    # guard rail round the tubs
    m.tube((5, 14.4, 6.6), (-7, 15.2, 6.6), 0.7, S)
    m.tube((-7, 15.2, 6.6), (-17, 11.6, 6.6), 0.7, S)
    bridge(m, 6, 15.4, 3.6, 10, 16)
    # boom: a crescent across the bow
    sweep(m, [(11.6, 12.4, 6.6, 1.6), (15.6, 10.4, 6.6, 2.1), (18.0, 6, 6.6, 2.4), (18.6, 0, 6.6, 2.5)], G, 1.2)
    m.paint((m.X > 11) & (m.Z > 6) & (np.mod(np.floor((m.X * 0.6 + m.AY) / 1.8), 2) == 0) & (m.AY > 2), "hazard", only=(G,))
    m.vent(-19, -15.4, 0, 2.6, step=0.8)
    nacelle(m, -21.4, -10, 4.5, 7, 3.0)
    m.bell(-25.4, 4.5, 7, 3.0, 4.4)
    m.bell(-25.4, 0, 9.4, 1.6, 4.0, key=False)
    m.tube((-21.6, 0, 9.4), (-17, 0, 9.4), 1.5, G, yside=False)
    used(m, 22, 24)
    for i, (x, y, r) in enumerate(tubs):
        q = np.hypot(m.X - x, m.AY - y)
        m.fill(np.hypot(q - r + 0.2, m.Z - 9.2) < 0.95, O)
        in_ = (q < r - 0.8) & (((q / (r - 0.7)) ** 2 + ((m.Z - 9.4) / 6.4) ** 2) < 1)
        m.fill(in_, "empty")
        for s in (1, -1):
            heap(m, (q[:, :, 0] < r - 0.8) & (m.y2 * s > 0), x, y * s, r, r, 2.4, 10.8, 20 + i * 2 + s)
    m.anchor("engine", -24, 0)
    for y in (3.5, 8.5):
        for s in (1, -1):
            m.anchor("muzzle", 24, y * s)
    m.nav(-14, 14.0, -18)
    m.mast(-14, 3, 4)
    m.extra["tools"] = [{"sprite": "vx_unit_barge_cut", "frames": 4, "at": [[33.0, 0]], "z": 0, "when": "cut"}]
    return m


def barge_cut(k):
    m = Hull(12, 28, 12, 0.5)
    for y in (3.5, 8.5):
        cutter(m, -3, y, 6.4, 2.2, 7.4, k)
    return m


def container(m, x0, x1, y, w, z0, h, mat, trim):
    """A freight capsule with domed ends and hoops, both sides."""
    L = x1 - x0
    m.loft([(x0, w * 0.5, z0 + h * 0.25, z0 + h * 0.5, z0 + h * 0.75), (x0 + L * 0.2, w * 0.94, z0 + 0.5, z0 + h * 0.5, z0 + h - 0.5), (x0 + L * 0.5, w, z0, z0 + h * 0.5, z0 + h),
            (x1 - L * 0.2, w * 0.94, z0 + 0.5, z0 + h * 0.5, z0 + h - 0.5), (x1, w * 0.5, z0 + h * 0.25, z0 + h * 0.5, z0 + h * 0.75)], mat, yc=y, top=2.5, bot=2.5)
    near = np.abs(m.AY - y) < w + 0.2
    zz = (m.Z > z0) & (m.Z < z0 + h + 0.3)
    for q in (0.24, 0.76):
        m.paint(near & zz & (np.abs(m.X - x0 - L * q) < 0.6), trim)
    m.paint(near & zz & (np.abs(m.X - x0 - L / 2) < 0.3), G2, only=(mat,))


def freighter(load=4):
    """Heavy freighter: a long keel with ring frames that hold up to eight
    round freight pods, loaded two at a time from the stern."""
    m = Hull(88, 38, 24, 0.5)
    m.prism([(22, 0), (22, 3), (-26, 3), (-26, 0)], 4, 12, G, bevel=1)
    m.sheet(m.rect(-24, 20, 0, 1.2), O, 1)
    for i in range(5):
        x = -24 + i * 11.0
        r = np.hypot(m.AY - 8.4, (m.Z - 9) * 1.0)
        m.fill((np.abs(m.X - x) < 1.0) & (r > 7.6) & (r < 9.2) & (m.AY > 2.6), A if i % 2 else A2)
        m.fill((np.abs(m.X - x) < 0.6) & (r > 9.0) & (r < 9.9) & (m.AY > 2.6), O)
        m.fill((np.abs(m.X - x) < 1.6) & (m.AY < 4) & (m.Z > 4) & (m.Z < 14.6), S2)
    m.loft([(20, 8, 2.4, 8, 15), (25, 9, 2, 8, 16), (31, 7.4, 2.4, 7, 12), (37.6, 3, 4, 6.4, 8.4)], A, top=3.2, bot=3)
    m.paint((np.abs(m.X - 22) < 0.9), O, only=(A,))
    m.paint((m.Z < 5) & (m.X > 20), G, only=(A,))
    m.canopy([(27, 4.4, 8, 12.6, 15.8), (30, 4.6, 7, 11.4, 14.6), (34, 3.0, 5, 8.4, 11), (36, 1.4, 5, 7.6, 8.6)], G, bows=(30.4,))
    stern(m, -36, -26, (4, 11), 9, 3.5, 12.4, 3, 15.6)
    m.vent(-30.6, -25.6, 0, 3.4, step=1.0)
    m.bell(-41, 4, 9, 3.4, 5.6)
    m.bell(-41, 11, 9, 3.2, 5.6)
    used(m, 23, 40)
    for i in range(load):
        container(m, -22.6 + i * 11, -14.4 + i * 11, 8.4, 6.8, 2.4, 13.2, O if i % 2 == 0 else A2, A if i % 2 == 0 else O)
    m.fill((np.abs(m.Z - 9) < 0.5) & (m.X > 21) & (m.X < 31) & (np.mod(np.floor(m.X), 3) == 0) & (m.AY > 5), "window", only_solid=True)
    m.nav(-31, 11, -30)
    m.mast(24, 5, 4)
    return m


def hauler(load=4):
    """Bulk hauler: a slim keel with bowed side rails, carrying a train of
    round-bellied ore tanks in open hoops, so you can see how full it is."""
    m = Hull(96, 36, 24, 0.5)
    m.loft([(-32, 5, 3, 5, 8), (-24, 7.4, 1, 4.4, 7), (0, 6, 1, 4.4, 6.6), (26, 7.4, 1, 4.4, 7.4)], G, top=3, bot=2.2)
    m.sheet(m.rect(-26, 25, 0, 1.0), O, 1)
    # side rails: bowed out amidships
    sweep(m, [(27, 9.4, 8, 1.2), (14, 13.2, 7.4, 1.5), (0, 14.6, 7, 1.6), (-14, 13.6, 7.4, 1.5), (-29, 9.6, 8, 1.2)], A, 1.3, trim=O, n=60)
    for i in range(5):
        x = -28 + i * 13.4
        wide = 14.2 - 0.0052 * x * x
        q = np.hypot(m.AY / wide, (m.Z - 11) / 9.6)
        on = (np.abs(m.X - x) < 0.9) & (m.Z < 13.6)
        m.fill(on & (q < 1.0) & (q > 0.84), A if i % 2 else A2)
        m.fill(on & (q < 1.0) & (q > 0.84) & (m.Z > 12.2), O)
    m.loft([(25, 9, 1.6, 8, 15), (30, 10.4, 1.2, 8, 17), (36, 8.6, 1.6, 7, 13.4), (42, 4, 3, 6, 8)], A, top=2.8, bot=2.6)
    m.paint((m.Z < 4.6) & (m.X > 25), G, only=(A,))
    m.paint((np.abs(m.X - 27) < 1.0), O, only=(A,))
    m.canopy([(32, 5.4, 8, 13, 17), (35, 5.6, 7, 12, 15.6), (38.6, 3.8, 5, 9, 11.8), (41, 1.8, 4, 7.4, 8.4)], G, bows=(35.4,))
    stern(m, -40, -30, (4, 11), 8.6, 3.5, 12.4, 2, 16.4)
    m.vent(-34.4, -29.4, 0, 3.6, step=1.0)
    m.bell(-45, 4, 8.6, 3.4, 5.6)
    m.bell(-45, 11, 8.6, 3.2, 5.6)
    used(m, 24, 40)
    for i in range(load):
        x0, x1 = -27.2 + i * 13.4, -15.4 + i * 13.4
        xm, w = (x0 + x1) / 2, 10.4
        mat = A2 if i % 2 else O
        m.loft([(x0, 3.4, 7.4, 11, 14.4), (x0 + 2.4, 8.4, 5, 11, 17.8), (xm, w, 4, 11, 19.4), (x1 - 2.4, 8.4, 5, 11, 17.8), (x1, 3.4, 7.4, 11, 14.4)], mat, top=2.1, bot=2.1)
        on = (m.X > x0) & (m.X < x1) & (m.AY < w) & (m.Z > 5)
        m.paint(on & (np.abs(m.Z - 11) < 0.6), S, only=(mat,))
        for dx in (-3.6, 3.6):
            m.paint(on & (np.abs(m.X - xm - dx) < 0.5), O2 if i % 2 == 0 else S, only=(mat,))
        m.fill((np.hypot(m.X - xm, m.Y) < 2.6) & (m.Z > 17) & (m.Z < 20.2), G)
        m.fill((np.hypot(m.X - xm, m.Y) < 1.5) & (m.Z > 19) & (m.Z < 21), O if i % 2 else A)
    m.nav(-35.5, 11, -33)
    m.mast(29, 6, 4)
    return m


def refinery():
    """Refinery ship: a whaleback hull with an open crucible amidships, three
    furnace towers and a scoop mouth that glows."""
    m = Hull(84, 40, 28, 0.5)
    m.loft([(-33, 9, 2, 7, 12), (-24, 12, 1, 7, 14), (6, 12, 1, 7, 13.4), (22, 9, 1.4, 6, 11), (31, 6, 2, 5.4, 8.6)], A, top=4.2, bot=3)
    m.paint((m.Z < 4), G, only=(A,))
    m.paint((np.abs(m.Z - 5) < 0.7) & (m.X < 24), O, only=(A,))
    m.loft([(-27, 1.4, 4, 6, 7.4), (-19, 3.6, 2, 6, 10), (-4, 3.8, 1.6, 6, 10.2), (9, 3, 2.4, 6, 9), (16, 0.8, 5, 6, 7)], G, yc=13.4, top=2.2, bot=2.2)
    for x in np.arange(-22.5, 10, 2.6):
        m.paint((np.abs(m.X - x) < 0.7) & (m.AY > 11.6) & (m.Z > 4), O, only=(G,))
    bridge(m, 13, 24, 6, 10, 17.4)
    # crucible
    q = np.hypot(m.x2 + 2, m.y2)
    m.fill((q < 8)[:, :, None] & (m.Z > 10) & (m.Z < 17), G)
    m.fill(((q < 8.4) & (q > 6.6))[:, :, None] & (m.Z > 15) & (m.Z < 17.6), O)
    m.loft([(24, 5, 2, 5.4, 8), (30, 6.6, 1.4, 5.4, 10), (35, 6.8, 1.2, 5.4, 10), (38, 5.8, 2, 5.4, 9)], G, top=2.4, bot=2.4)
    m.paint((m.X > 36.4) & (m.AY < 8), O, only=(G,))
    stern(m, -36.4, -28, (4.5, 11), 8.4, 3.4, 12, 2.4, 13.6)
    m.bell(-41, 4.5, 8.6, 3.4, 5.4)
    m.bell(-41, 11, 8, 3.0, 5.4)
    used(m, 25, 40)
    m.fill((q < 6.6)[:, :, None] & (m.Z > 13) & (m.Z < 20), "empty")
    m.ink(q < 6.6, "furnace")
    a = np.arctan2(m.y2, m.x2 + 2)
    m.ink((q < 6.0) & (np.mod(a / TAU * 3 + q / 4, 1) < 0.4), "molten")
    m.ink((q < 6.6) & (q > 5.6), "ember")
    for x, y, h, r in ((-15, 6, 24, 3.0), (-15, -6, 21, 3.0), (-22, 0, 26, 3.4)):
        p = np.hypot(m.X - x, m.Y - y)
        rr = r * (1 - 0.018 * (m.Z - 12))
        m.fill((p < rr) & (m.Z > 11) & (m.Z < h), S2)
        for z in (15.5, 20):
            m.fill((p < rr + 0.5) & (np.abs(m.Z - z) < 0.6) & (z < h - 1), O)
        m.fill((p < rr + 0.4) & (m.Z > h - 1.4) & (m.Z < h), G2)
        m.fill((p < rr - 0.9) & (m.Z > h - 3), "empty")
        m.fill((p < rr - 0.9) & (m.Z > h - 3) & (m.Z < h - 2), "furnace")
        m.anchor("stack", x, y)
    m.tube((-12, 5, 14), (-7, 4, 16), 1.1, "pipe")
    m.fill((m.X > 32) & (m.X < 39) & (m.AY < 5.2) & (m.Z > 3) & (m.Z < 8.6), "empty")
    m.fill((m.X > 32) & (m.X < 37) & (m.AY < 4.6) & (m.Z > 2.4) & (m.Z < 3.6), "ember")
    m.fill((m.X > 32) & (m.X < 33) & (m.AY < 4.6) & (m.Z > 3) & (m.Z < 7.6), "furnace")
    m.anchor("muzzle", 36, 0)
    m.nav(-31.5, 11, -31)
    return m


def crusher(k=0):
    """Asteroid crusher: a stag beetle. Two great curved jaws close round a
    barrel-shaped toothed drum; behind it a domed back with a round rock pit
    and a grinding mill slung on each flank."""
    m = Hull(84, 46, 26, 0.5)
    m.loft([(-31, 7, 5, 9, 13), (-24, 12, 2, 9, 18), (-10, 13.6, 1.4, 9, 19), (4, 12, 1.6, 9, 17), (14, 7, 3, 8, 11)], A, top=2.3, bot=2.4)
    m.paint((m.Z < 7), G, only=(A,))
    m.paint((np.abs(m.Z - 8) < 0.8) & (m.X < 12), O, only=(A,))
    for x in (-19, 9):
        m.paint((np.abs(m.X - x - m.AY * 0.2) < 0.5) & (m.Z > 9), G2, only=(A,))
    # mills on the flanks: round drums with ribs, on stub arms
    m.tube((-12, 8, 8), (-12, 16, 7), 2.6, S2)
    m.loft([(-27, 1.6, 5, 7, 9), (-20, 4.4, 2, 7, 12), (-8, 4.8, 1.6, 7, 12.4), (0, 3.4, 3, 7, 10.6), (4, 1.2, 5, 7, 8.6)], A2, yc=16.4, top=2.1, bot=2.1)
    for x in np.arange(-22, 1, 3.6):
        m.paint((np.abs(m.X - x) < 0.8) & (m.AY > 12.6), G2, only=(A2,))
    m.paint((np.abs(m.X + 25) < 0.9) & (m.AY > 12.6), O, only=(A2,))
    cx, R = -5.0, 7.4
    q = np.hypot(m.x2 - cx, m.y2)
    m.fill((q < R + 0.6)[:, :, None] & (m.Z > 10) & (m.Z < 18.6), G)
    m.fill(((q < R + 1.0) & (q > R - 1.0))[:, :, None] & (m.Z > 17.4) & (m.Z < 19.8), O)
    bridge(m, -24, -15, 4.6, 16, 23.4)
    nacelle(m, -34, -20, 4, 9.6, 3.6)
    nacelle(m, -34, -19, 10.4, 8.6, 3.4)
    m.bell(-37, 4, 9.6, 3.4, 5.6)
    m.bell(-37, 10, 8.6, 3.2, 5.6)
    used(m, 26, 36)
    pit = q < R - 1.0
    m.fill(pit[:, :, None] & (m.Z > 13), "empty")
    heap(m, pit, cx, 0, 8, 8, 9, 18.4, 31)
    for y in (-3.6, 0, 3.6):
        m.fill((np.abs(m.Y - y) < 0.6) & (q < R)[:, :, None] & (m.Z > 18.2) & (m.Z < 19.4), S)
    m.fill((m.X > 8) & (m.X < 18.6) & (m.AY < 8) & (np.abs(m.Z - 7.4) < 2.4 - (m.X - 8) * 0.1), G2)          # throat
    drum(m, 27, 9.2, 9.0, -14.4, 14.4, k / 4.0, 9, taper=0.36)
    # jaws: shoulders amidships, round the drum, hooked in at the tips
    jaw = sweep(m, [(3, 10.4, 9.4, 3.6), (11, 15.6, 10, 3.9), (20, 18.6, 9.6, 3.6), (29, 18.2, 9, 3.2), (35.4, 14.4, 8.2, 2.4), (39.4, 8.8, 7.6, 0.9)], A, 1.45, trim=O, n=44)
    m.paint(jaw & (m.X > 14) & (m.X < 26) & (m.Z > 11) & (np.mod(np.floor((m.X + m.AY) / 2.0), 2) == 0), "hazard_k", only=(O,))
    for x, y, tx, ty in ((38.0, 10.8, 36.2, 7.4), (35.4, 13.2, 33.6, 10.2)):              # steel teeth on the hooks
        m.tube((x, y, 7.8), (tx, ty, 7.4), 1.5, "bare_metal", r2=0.4)
    for s in (1, -1):
        m.fill((np.hypot(m.X - 26, m.Z - 9) < 3.0) & (m.AY > 20.4) & (m.AY < 22.0), G2)
        m.fill((np.hypot(m.X - 26, m.Z - 9) < 1.5) & (m.AY > 20.4) & (m.AY < 22.6), O)
        m.anchor("muzzle", 32, 6 * s)
    m.anchor("muzzle", 36, 0)
    m.nav(-16, 16.4, -28)
    m.mast(-26, 5, 4)
    return m


def carrier():
    """Drone carrier: a flat deck with launch lanes, hangar mouths down both
    flanks with drones racked in them, and an island to one side."""
    m = Hull(112, 50, 28, 0.55)
    m.loft([(-46, 13, 2, 8, 14), (-34, 15, 1, 8, 14.6), (30, 15, 1, 8, 14.6), (44, 9, 2, 8, 13), (53, 3, 5, 8, 11)], A, top=6, bot=2.6)
    m.paint((m.Z < 5), G, only=(A,))
    m.paint((np.abs(m.Z - 6) < 0.8), O, only=(A,))
    deck = [(46, 0), (40, 8.6), (30, 11.4), (-40, 11.4), (-42, 9), (-42, 0)]
    m.prism(deck, 13, 16, G, bevel=0.8, trim=A2, tw=1.4)
    m.loft([(-38, 1.6, 5, 7, 9), (-30, 5.4, 3, 7, 11.4), (0, 6.6, 2.4, 7, 12.2), (32, 5.4, 3, 7, 11.4), (44, 1.0, 5.6, 7, 8.6)], A, yc=15.4, top=2.6, bot=2.2)
    m.paint((m.AY > 13) & (m.Z > 10.4) & (np.abs(m.AY - 17) < 0.6), O, only=(A,))
    m.paint((m.AY > 13) & (m.Z < 4.4), G, only=(A,))
    m.loft([(-49, 8, 5, 9, 12), (-44, 14, 3, 9, 15.6), (-36, 15, 2, 9, 16)], A, top=3, bot=2.4)
    for y, z in ((4, 9), (11.5, 9), (18, 8)):
        nacelle(m, -50.4, -32, y, z, 3.7)
    for y, z in ((4, 9), (11.5, 9), (18, 8)):
        m.bell(-55, y, z, 3.4, 5.6)
    used(m, 27, 70, dirt=0.7)
    # lanes, elevators and lamps on the deck
    m.ink((np.abs(m.a2 - 3.8) < 0.35) & (m.x2 > -38) & (m.x2 < 40), "hazard")
    m.ink((m.a2 < 0.4) & (np.mod(np.floor(m.x2), 6) < 3) & (m.x2 > -38) & (m.x2 < 42), "stencil")
    for x in (-21, -8, 19, 32):
        r = m.rect(x - 3.6, x + 3.6, 4.8, 10)
        m.cut(r, 1, "dark")
        m.ink(r & ~m.rect(x - 3.0, x + 3.0, 5.4, 9.4), "hazard")
        for s in (1, -1):
            m.anchor("bays", x, 7.4 * s)
    m.ink((np.abs(m.a2 - 10.6) < 0.4) & (np.mod(np.floor(m.x2 / 1.1), 5) == 0) & (np.abs(m.x2) < 38), "lamp_blue")
    # hangar mouths in the flanks, a drone's nose in each
    for x in range(-24, 33, 8):
        mouth = (np.abs(m.X - x) < 2.8) & (m.AY > 18.6) & (m.Z > 4.6) & (m.Z < 9.4)
        m.fill(mouth, "empty")
        m.fill((np.abs(m.X - x) < 2.8) & (np.abs(m.AY - 18.4) < 0.4) & (m.Z > 4.6) & (m.Z < 9.4), "cyan_dim")
        m.fill((np.hypot(m.X - x, m.Z - 6.8) < 1.7) & (m.AY > 18.4) & (m.AY < 20.4), A2)
        m.fill((np.hypot(m.X - x, m.Z - 6.8) < 0.8) & (m.AY > 19.4) & (m.AY < 21), "cyan")
    # island, port side aft
    q = oval(-31, 15.6, 7.4, 3.8)
    for z0, z1, g_ in ((11, 20, 0.0), (20, 24.4, 1.6)):
        d = m.dist(q, both=False)
        hi = z1 - np.maximum(1.2 - (d - g_), 0)
        body = (d > g_)[:, :, None] & (m.Z > z0) & (m.Z < hi[:, :, None])
        m.fill(body, A)
        m.fill(body & (d < g_ + 0.9)[:, :, None] & (np.abs(m.Z - z1 + 2.6) < 0.8), "glass")
    m.fill((np.abs(m.X + 30) < 3) & (np.abs(m.Y - 15.6) < 1.8) & (m.Z > 23) & (m.Z < 25), O, only_solid=True)
    for s in (1, -1):
        m.anchor("bays", 36, 15.5 * s)
    m.nav(-46.5, 18, -44)
    m.extra["tools"] = [{"sprite": "vx_unit_radar", "frames": 8, "at": [[-46.5, -22.5]], "z": 36.0, "when": "on"}]
    return m


def radar(k):
    """A turning radar dish on a post."""
    m = Hull(10, 10, 9, 0.45)
    a = TAU * k / 8.0
    u, v = m.X * math.cos(a) + m.Y * math.sin(a), -m.X * math.sin(a) + m.Y * math.cos(a)
    m.fill((np.hypot(m.X, m.Y) < 0.9) & (m.Z < 5), S2)
    bowl = np.abs(u - 0.10 * v ** 2 - 0.12 * (m.Z - 5) ** 2) < 0.55
    m.fill(bowl & (np.abs(v) < 4.2) & (np.abs(m.Z - 5) < 2.4), A)
    m.fill(bowl & (np.abs(v) < 4.2) & (np.abs(v) > 3.4) & (np.abs(m.Z - 5) < 2.4), O)
    m.fill((np.abs(v) < 0.5) & (np.abs(m.Z - 5) < 0.5) & (u > 0) & (u < 3), S2)
    m.fill((np.abs(v) < 0.8) & (np.abs(m.Z - 5) < 0.8) & (u > 2.4) & (u < 3.4), "lamp_red")
    return m


def excavator():
    """Planetary excavator: a humped hull that swings a counterweight behind
    and a long lattice boom ahead, which holds the bucket wheel (a tool) out
    over the rock. It stands on four big three-cornered tracks on legs."""
    m = Hull(120, 58, 32, 0.6)
    m.loft([(-50, 5, 10, 14, 18), (-42, 11, 7, 14, 22), (-28, 12.4, 6, 14, 23), (-8, 12, 6, 14, 22.4), (8, 9.6, 7, 14, 20), (19, 4, 9, 13, 16)], A, top=2.3, bot=2.3)
    m.paint((m.Z < 11), G, only=(A,))
    m.paint((np.abs(m.Z - 12.4) < 1.0), O, only=(A,))
    for x in (-37, -19, 5):
        m.paint((np.abs(m.X - x) < 0.6) & (m.Z > 13), G2, only=(A,))
    # counterweight: a round drum laid across the tail
    r = np.hypot(m.X + 43, m.Z - 20)
    m.fill((r < 5.2 * (1 - (m.AY / 15.0) ** 4)) & (m.AY < 13), G)
    for y in (3, 9.6):
        m.paint((r < 5.6) & (np.abs(m.AY - y) < 0.9), O, only=(G,))
    m.vent(-34, -22, 0, 5, step=1.4)
    for y in (5, 12.5):
        nacelle(m, -54, -30, y, 14 - (y > 9) * 1.0, 3.9)
        m.bell(-58, y, 14 - (y > 9) * 1.0, 3.6, 6)
    cx, R = -7.0, 7.4
    q = np.hypot(m.x2 - cx, m.y2)
    m.fill((q < R + 0.6)[:, :, None] & (m.Z > 14) & (m.Z < 22.6), G)
    m.fill(((q < R + 1.2) & (q > R - 1.0))[:, :, None] & (m.Z > 21.6) & (m.Z < 24), O)
    # boom tower: two leaning horns and a round cab slung to port
    m.tube((3, 7.4, 16), (9, 6.5, 29), 2.4, A, r2=1.5)
    m.tube((14, 6.4, 14), (9, 6.5, 28), 1.5, O)
    used(m, 28, 44)
    pit = q < R - 1.0
    m.fill(pit[:, :, None] & (m.Z > 17), "empty")
    heap(m, pit, cx, 0, 8, 8, 13, 22.8, 41)
    for a, b in (((12, 5.4, 22), (47, 5.4, 12)), ((12, 5.4, 16), (47, 5.4, 8.6))):
        m.tube(a, b, 1.1, O)
    for i in range(8):
        x = 14 + i * 4.2
        z1, z0 = 21.6 - (x - 12) * 0.285, 15.8 - (x - 12) * 0.21
        m.tube((x, 5.4, z0), (x + 2.1, 5.4, z1 - 0.6), 0.55, S)
        m.tube((x + 2.1, 5.4, z1 - 0.6), (x + 4.2, 5.4, z0 - 0.8), 0.55, S)
        m.tube((x, 0, z0), (x, 5.4, z0), 0.6, S2)
    m.tube((9, 6.5, 28.6), (44, 5.4, 13.4), 0.5, "bare_metal")
    m.tube((9, 6.5, 28.6), (-40, 6.5, 24.6), 0.5, "bare_metal")
    # conveyor down the boom, ore on it
    zc = 17.6 - (m.X - 12) * 0.24
    belt = (m.X > 2) & (m.X < 46) & (m.AY < 2.6) & (np.abs(m.Z - zc) < 0.7)
    m.fill(belt, "dark")
    m.fill((m.X > 2) & (m.X < 44) & (m.AY < 1.8) & (m.Z > zc) & (m.Z < zc + 1.6) & (np.mod(np.floor(m.X / 1.2), 3) > 0), "ore_grey")
    for x in (-29, 1.5):
        m.tube((x, 7, 13), (x, 19, 9.4), 2.6, A2, r2=1.9)
        m.tube((x - 4, 8, 15), (x - 1, 18, 10.4), 0.9, "bare_metal")
        track(m, x - 12, x + 12, 17, 25.4, 12.6)
    # cab: a glazed bubble out on the port bow
    c = ((m.X - 14) / 5.0) ** 2 + ((m.Y - 9.6) / 3.6) ** 2 + ((m.Z - 19) / 4.4) ** 2
    m.fill(c < 1, A)
    m.paint((c < 1) & (m.X > 13.4) & (m.Z > 17.4), "glass", only=(A,))
    m.paint((c < 1) & (np.abs(m.X - 16) < 0.4), G, only=("glass",))
    for s in (1, -1):
        m.anchor("muzzle", 46, 18 * s)
    m.anchor("muzzle", 57, 0)
    m.nav(-29, 21, -47)
    m.extra["tools"] = [{"sprite": "vx_unit_excavator_wheel", "frames": 4, "at": [[79.5, 0]], "z": 0, "when": "cut"}]
    return m


def excavator_wheel(k):
    """The bucket wheel: eight toothed buckets round a spoked rim."""
    m = Hull(30, 13, 28, 0.5)
    cz, R = 13.6, 10.6
    dx, dz = m.X, m.Z - cz
    rr, a = np.hypot(dx, dz), np.arctan2(dz, dx) - TAU / 8 * k / 4.0
    m.fill((np.abs(rr - R + 1.2) < 1.2) & (m.AY < 3.0), S2)
    m.fill((np.abs(rr - R + 1.2) < 1.4) & (np.abs(m.AY - 3.0) < 0.6), O)
    m.fill((rr < R) & (np.abs(np.mod(a / TAU * 8, 1) - 0.5) * TAU / 8 * rr < 0.8) & (m.AY < 1.6), S)
    m.fill((rr < 3.0) & (m.AY < 5.4), G)
    m.fill((rr < 1.6) & (m.AY < 6.2), O)
    q = np.mod(a / TAU * 8, 1)
    bucket = (rr > R - 0.4) & (rr < R + 3.0) & (q > 0.24) & (q < 0.24 + 0.5) & (m.AY < 4.4)
    m.fill(bucket, O)
    m.fill(bucket & (rr < R + 2.2) & (rr > R + 0.4) & (q > 0.36) & (m.AY < 3.6), "ore_grey")
    m.fill(bucket & (rr > R + 2.0) & (q < 0.36) & (np.mod(np.floor(m.Y + 20), 2) == 0), "white2")
    return m


def platform():
    """Extraction platform: an eight-sided deck on four pontoons with two drill
    towers (the strings are tools), a refinery block, tanks and a landing pad."""
    m = Hull(118, 72, 38, 0.7)
    # round decks joined like a clover: hub, bow, two drill decks, two landing pads, quarters
    lobes = ((-6, 0, 18), (33, 0, 19), (6, 21.5, 11), (-20, 21.5, 10), (-37, 0, 13.4))
    d = np.max([r - np.hypot(m.x2 - x, m.a2 - y) for x, y, r in lobes], 0)
    d = np.maximum(d, m.dist([(-40, 0), (-40, 8), (30, 8), (30, 0)]))
    hi = 12 - np.maximum(0.8 - d, 0)
    m.fill((d > 0)[:, :, None] & (m.Z < hi[:, :, None]) & (m.Z > 7 + np.maximum(1.6 - d, 0)[:, :, None]), G)
    m.ink((d > 0) & (d < 2.0), "hazard")
    m.ink((d > 0) & (d < 2.0) & (np.mod(np.floor((m.x2 + m.a2) / 2.4), 2) == 0), "hazard_k")
    m.fill((d > 0)[:, :, None] & (d < 0.8)[:, :, None] & (m.Z > 8.6) & (m.Z < 10.6), A)
    # a round float under each deck
    for x, y, r in lobes:
        q = np.hypot(m.X - x, m.AY - y) / (r * 0.8)
        m.fill((q ** 2 + ((m.Z - 7.6) / 7.6) ** 2 < 1) & (m.Z < 7.6), A2)
        m.paint((np.abs(m.Z - 4.6) < 0.7) & (q < 1.02), O, only=(A2,))
    # quarters: a stepped dome aft; power plant amidships in the round
    q = np.hypot(m.X + 38, m.Y)
    m.fill(((q / 10.4) ** 2 + ((m.Z - 11) / 11) ** 2 < 1) & (m.Z > 11), A)
    m.fill((q < 10.9) & (m.Z > 11) & (m.Z < 13.2), O)
    m.fill((q < 5.4) & (m.Z > 18) & (m.Z < 25.4), A)
    m.fill((q < 6.2) & (m.Z > 24.6) & (m.Z < 27.4) & (q < 6.2 - np.maximum(m.Z - 26, 0)), A2)
    q = np.hypot(m.X + 6, m.Y)
    m.fill((q < 8.4 - np.maximum(m.Z - 16, 0)) & (m.Z > 11) & (m.Z < 18), G)
    m.fill((q < 8.8) & (q > 7) & (m.Z > 11) & (m.Z < 13), O)
    for x in (-11, -5):
        m.vent(x, x + 5, 0, 5, slat=O, step=1.4)
    m.bell(-57, 19.5, 7, 3.2, 6)
    nacelle(m, -52.6, -30, 19.5, 7, 3.6)
    m.tube((-40, 8, 8.6), (-43, 19, 7.6), 2.6, S2)
    m.tube((-34, 10, 9), (-36, 19, 8), 1.6, O)
    used(m, 29, 80, dirt=0.7)
    ring_ = np.mod(np.arctan2(m.Y, m.X + 38) / TAU * 26, 1)
    dome = np.hypot(m.X + 38, m.Y) < 11
    m.paint(dome & (np.abs(m.Z - 15.6) < 0.9) & (ring_ < 0.45), "window", only=(A, A2))
    m.paint(dome & (np.abs(m.Z - 23) < 1.1), "glass", only=(A, A2))
    # pads
    for s in (1, -1):
        q = np.hypot(m.x2 + 20, m.y2 - 21.5 * s)
        m.ink(q < 7.6, S2)
        m.ink(np.abs(q - 6.8) < 0.7, "stencil")
        m.ink((np.abs(np.abs(m.x2 + 20) - 2) < 0.7) & (np.abs(m.y2 - 21.5 * s) < 3.4), "stencil")
        m.ink((np.abs(m.x2 + 20) < 2) & (np.abs(m.y2 - 21.5 * s) < 0.7), "stencil")
    # tank farm
    for x, y in ((46, 6), (40, 12.6), (30, 13.4)):
        m.loft([(x - 4, 1.5, 11, 14, 17), (x, 4, 11, 14, 19.6), (x + 4, 1.5, 11, 14, 17)], A, yc=y, top=2, bot=8)
        m.paint((np.hypot(m.X - x, m.AY - y) < 5) & (np.abs(m.Z - 14.4) < 0.8), O, only=(A,))
    # drill towers: four legs, cross braces, a crown
    for cx, cy, both in ((6, 20, True), (34, 0, False)):
        yy = m.AY if both else m.Y
        ax, ay = np.abs(m.X - cx), np.abs(yy - cy)
        w = 5.2 - (m.Z - 11) * 0.13
        on = (m.Z > 11) & (m.Z < 35)
        m.fill(on & (np.abs(ax - w) < 0.8) & (np.abs(ay - w) < 0.8), O)
        zig = np.abs(np.mod((m.Z - 11) / 6.0, 1.0) * 2 - 1) * 2 - 1
        m.fill(on & (np.abs(ay - w) < 0.5) & (np.abs((m.X - cx) - zig * w) < 0.8), S)
        m.fill(on & (np.abs(ax - w) < 0.5) & (np.abs((yy - cy) - zig * w) < 0.8), S)
        m.fill((ax < 3.4) & (ay < 3.4) & (m.Z > 34) & (m.Z < 36.4), A)
        m.fill((ax < 1) & (ay < 1) & (m.Z > 36) & (m.Z < 37.6), "lamp_red")
        m.fill((np.hypot(m.X - cx, yy - cy) < 3.4) & (m.Z > 6) & (m.Z < 12.8), "empty")
        r = np.hypot(m.X - cx, yy - cy)
        m.fill((r < 4.4) & (r > 3.2) & (m.Z > 11) & (m.Z < 13.6), "hazard")
    for s in (1, -1):
        m.anchor("muzzle", 6, 20 * s)
        m.anchor("engine", -55, 19.5 * s)
    m.anchor("muzzle", 34, 0)
    m.nav(-20, 30.4, -48)
    m.extra["tools"] = [
        {"sprite": "vx_unit_platform_drill", "frames": 8, "at": [[9.0, -30.0], [9.0, 30.0], [51.0, 0.0]], "z": 9.0, "when": "cut"},
        {"sprite": "vx_unit_radar", "frames": 8, "at": [[-60.0, 0.0]], "z": 42.0, "when": "on"}]
    return m


def platform_drill(k):
    """The string in a tower: a motor block riding up and down on a turning screw."""
    m = Hull(9, 9, 27, 0.5)
    r, a = np.hypot(m.X, m.Y) + 0 * m.Z, np.arctan2(m.Y, m.X)
    m.fill(r < 1.0, "opt_iron2")
    m.fill((r < 2.1) & (m.Z < 16) & (np.mod(a / TAU + m.Z / 5.0 - k / 4.0, 1) < 0.32), S)
    m.fill((r < 2.1) & (r > 1.5) & (m.Z < 16) & (np.mod(a / TAU + m.Z / 5.0 - k / 4.0, 1) < 0.12), "white2")
    z = 14 + 4 * math.sin(TAU * k / 8.0)
    m.fill((np.maximum(np.abs(m.X), np.abs(m.Y)) < 2.8) & (np.abs(m.Z - z) < 2.0), O)
    m.fill((np.maximum(np.abs(m.X), np.abs(m.Y)) < 3.1) & (np.abs(m.Z - z) < 0.6), G)
    return m


# ================================================================ the list


def models():
    out = {"vx_drone_miner": miner, "vx_drone_collector": collector, "vx_drone_collector_full": lambda: collector(0, 1), "vx_drone_robot": robot,
           "vx_drone_robot_arm": robot_arm, "vx_unit_tanker": tanker, "vx_unit_deeprobot": deeprobot, "vx_unit_titan": titan,
           "vx_unit_shuttle": shuttle, "vx_unit_barge": barge, "vx_unit_freighter": freighter, "vx_unit_hauler": hauler,
           "vx_unit_refinery": refinery, "vx_unit_crusher": crusher, "vx_unit_carrier": carrier, "vx_unit_excavator": excavator,
           "vx_unit_platform": platform}

    def frames(name, n, fn):
        for k in range(n):
            out["%s_%d" % (name, k)] = lambda k=k: fn(k)
    frames("vx_drone_miner", 4, lambda k: miner(k, 1))
    frames("vx_drone_collector", 4, collector)
    frames("vx_drone_robot", 4, lambda k: robot(k, 1))
    frames("vx_drone_robot_arm", 3, robot_arm)
    frames("vx_unit_tanker", 4, tanker)
    frames("vx_unit_deeprobot", 4, deeprobot)
    frames("vx_unit_titan", 4, titan)
    frames("vx_unit_barge_cut", 4, barge_cut)
    frames("vx_unit_crusher", 4, crusher)
    frames("vx_unit_excavator_wheel", 4, excavator_wheel)
    frames("vx_unit_platform_drill", 8, platform_drill)
    frames("vx_unit_radar", 8, radar)
    for k in range(4):
        out["vx_unit_freighter_load%d" % k] = lambda k=k: freighter(k)
        out["vx_unit_hauler_load%d" % k] = lambda k=k: hauler(k)
    return out


def main():
    want = sys.argv[1:]
    for n, fn in models().items():
        if not want or any(n.startswith(w) or n.startswith("vx_" + w) for w in want):
            export(fn(), n)


if __name__ == "__main__":
    main()
