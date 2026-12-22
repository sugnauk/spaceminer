"""The Burro mech in fine voxels: the open work frame some mining, salvage and
cargo ships carry down to a planet site.

Run from the repo root:
    python3 art/voxel/pipeline/mech.py [names or name starts...]

You stand in it in your own suit, inside a roll cage: flat work boots, a drill
arm to starboard, a hydraulic clamp to port, an ore bin on the back. A machine
all through: no toes, claws or horns. Faces +x, feet at z = 0, same scale as
the characters. godot/src/planets/mech.gd puts it together part by part, so
your own armour stands between its back and its cage and every limb moves:

  vx_veh_mech           the whole frame standing empty (shops, pictures)
  vx_veh_mech_legs      hips and legs standing; _legs_0..7 one walk cycle
  vx_veh_mech_back      motor and empty ore bin; _back_1..3 a third fuller each
  vx_veh_mech_cage_p/_s the front posts of the cage, port and starboard
  vx_veh_mech_top       the hoops over your head, lamps, exhausts
  vx_veh_mech_drill_k   drill arm: 0 at rest, 1, 2 reaching out, 3..6 turning
  vx_veh_mech_clamp_k   clamp arm: 0 at rest, 1, 2 reaching, 3..6 biting
  vx_veh_mech_wreck     burnt out, down on its knees
  vx_veh_mech_dust_k    dust off a footfall

Each part is cut to its own size ("base" is how high its lowest slice sits).
Limbs carry their wear in their own coordinates, so paint never crawls as they
move. The arms turn about SHOULDER, the rest about the middle.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import fine_wear as W  # noqa: E402
import voxlib as V  # noqa: E402
from fine_kit import Hull, pchip  # noqa: E402
from robots import heap, screw  # noqa: E402

TAU = 2 * math.pi
O, O2, G, G2, S, S2 = "orange", "orange2", "gunmetal", "gunmetal2", "steel", "steel2"
SIZE = (72, 60, 46)
SHOULDER = (-4.8, 12.2, 28.4)            # port side; mech.gd SHOULDER
HIP = (-1.4, 5.8, 15.8)
BIN = (-19.6, -8.4, 9.2, 17.6, 31.6)     # back, front, half width, floor, rim
STEP = 6.0                               # how far a foot reaches from under you
LIFT = 2.6
_rng = np.random.default_rng(77)
GRIT = _rng.random((24, 24, 24))


# ================================================================ shapes


def scuff(m, mask, a, b, c):
    """Wear fixed to a limb: a, b, c are its own coordinates."""
    k = [np.mod(np.floor(q / 1.2).astype(int), 24) for q in (a, b, c)]
    n = GRIT[k[0], k[1], k[2]]
    g = m.g
    for lo, hi, col in ((0.0, 0.10, 0), (0.10, 0.125, 1), (0.975, 1.0, 2)):
        s = mask & (n >= lo) & (n < hi) & W.KNOWN[g]
        g[s] = W.TABLE[col][g[s]]


def seg(m, a, b, u0, w0, mat, u1=None, w1=None, p=2.6, t0=0.0, t1=1.0, cap=0.0, worn=False, sel=None):
    """A limb plate from a to b, rounded in section: u half its depth (the
    front), w half its width. t0..t1: which stretch of the limb it covers."""
    a, b = np.array(a, float), np.array(b, float)
    v = b - a
    L = np.linalg.norm(v)
    v /= L
    side = np.array([0, 1.0, 0]) if abs(v[1]) < 0.97 else np.array([0, 0, 1.0])
    side -= v * (side @ v)
    side /= np.linalg.norm(side)
    fr = np.cross(side, v)
    d = [(m.X - a[0]) * n[0] + (m.Y - a[1]) * n[1] + (m.Z - a[2]) * n[2] for n in (v, fr, side)]
    t, u, w = d[0] / L, d[1], d[2]
    tc = np.clip(t, 0, 1)
    ud = u0 + ((u0 if u1 is None else u1) - u0) * tc
    wd = w0 + ((w0 if w1 is None else w1) - w0) * tc
    e = np.maximum(np.maximum(t0 - t, t - t1), 0) * L
    k = (np.abs(u) / ud) ** p + (np.abs(w) / wd) ** p + ((e / cap) ** p if cap else 0) <= 1
    k &= (e <= cap) if cap else (e <= 0)
    if sel is not None:
        k &= sel(t)
    m.fill(k, mat)
    if worn:
        scuff(m, k, d[0], u, w)


def ball(m, c, r, mat, sq=(1, 1, 1), p=2.0, sel=None, worn=False):
    x, y, z = m.X - c[0], m.Y - c[1], m.Z - c[2]
    k = np.abs(x / sq[0]) ** p + np.abs(y / sq[1]) ** p + np.abs(z / sq[2]) ** p <= r ** p
    if sel is not None:
        k &= sel
    m.fill(k, mat)
    if worn:
        scuff(m, k, x, y, z)


def upright(m, st, mat, p=2.8):
    """A smooth body up through stations (z, back x, front x, half width)."""
    st = np.array(st, float)
    z = m.Z[0, 0, :]
    q = [pchip(st[:, 0], st[:, k], z)[None, None, :] for k in (1, 2, 3)]
    h = np.maximum((q[1] - q[0]) / 2, 0.01)
    k = np.abs((m.X - (q[0] + q[1]) / 2) / h) ** p + np.abs(m.Y / np.maximum(q[2], 0.01)) ** p <= 1
    m.fill(k & (m.Z >= st[0, 0]) & (m.Z <= st[-1, 0]), mat)


def bar(m, a, b, r, mat, r2=None):
    m.tube(a, b, r, mat, r2, yside=False)


def along(m, x0, x1, y, z, r, mat):
    m.fill((m.X > x0) & (m.X < x1) & (np.hypot(m.Y - y, m.Z - z) < r), mat)


def joint(m, c, r, hw, mat, cap, bolt):
    """A round drum lying across the limb."""
    q, w = np.hypot(m.X - c[0], m.Z - c[2]), np.abs(m.Y - c[1])
    m.fill((q < r) & (w < hw), mat)
    m.fill((q < r * 0.68) & (w < hw + 0.6), cap)
    m.fill((q < r * 0.3) & (w < hw + 1.1), bolt)


def piston(m, a, b, r=0.65):
    a, b = np.array(a, float), np.array(b, float)
    c = a + (b - a) * 0.55
    bar(m, a, c, r * 1.45, G2)
    bar(m, c, b, r, "bare_metal")
    ball(m, a, r * 1.6, G)
    ball(m, b, r * 1.4, G)


def lamp(m, x, y, z, r, mat="lamp_white"):
    along(m, x - 1.4, x + 0.4, y, z, r + 0.55, G2)
    along(m, x - 0.2, x + 0.7, y, z, r, mat)


# ================================================================== legs


def boot(m, x, y, z, out):
    """A steel-toed work boot on a treaded sole."""
    X, Y, Z = m.X - x, m.Y - y, m.Z - z
    L, w = 6.0, 4.0
    k = (np.abs((X - 1.4) / L) ** 3.2 + np.abs(Y / w) ** 3.2 < 1) & (Z > 0)
    m.fill(k & (Z < 1.4), G2)
    m.fill(k & (Z < 0.9) & (np.mod(np.floor(X / 1.1), 2) == 0), "dark")
    up = (Z >= 1.4) & (Z < 5.4 - np.clip(X, 0, 9) * 0.42)
    k = (np.abs((X - 1.2) / (L - 0.4)) ** 2.8 + np.abs(Y / (w - 0.3)) ** 2.8 < 1) & up
    m.fill(k, O2)
    scuff(m, k, X, Y, Z)
    k = (np.abs((X - 1.2) / (L - 0.2)) ** 2.8 + np.abs(Y / (w - 0.1)) ** 2.8 < 1) & up & (X > 3.6)
    m.fill(k, "hazard")
    m.fill(k & (np.mod(np.floor((X + Y * out) / 1.3), 2) == 0), "hazard_k")


def leg(m, s, foot, drop=0.0):
    """One leg, its foot at (x, height): thigh, shin and knee follow."""
    hip = np.array((HIP[0], HIP[1] * s, HIP[2] - drop))
    an = np.array((foot[0], 8.0 * s, 3.8 + foot[1]))
    a, b = 7.0, 7.0
    dx, dz = an[0] - hip[0], an[2] - hip[2]
    d = min(math.hypot(dx, dz), a + b - 0.05)
    turn = math.atan2(dz, dx) + math.acos(np.clip((a * a + d * d - b * b) / (2 * a * d), -1, 1))
    kn = np.array((hip[0] + a * math.cos(turn), 7.5 * s, hip[2] + a * math.sin(turn)))
    seg(m, hip, kn, 2.2, 2.2, G2, p=2.2)
    seg(m, kn, an, 2.1, 2.1, G2, p=2.2)
    seg(m, hip, kn, 3.7, 3.4, O, 3.0, 2.9, 2.6, 0.06, 0.78, worn=True)
    seg(m, kn, an, 3.0, 2.9, O, 3.7, 3.5, 2.6, 0.16, 0.98, worn=True)
    seg(m, kn, an, 3.75, 3.55, "hazard", 3.85, 3.65, 2.6, 0.82, 0.95)
    joint(m, kn, 2.8, 2.8, G, S2, "hazard")
    along_shin = (an - kn) / max(np.linalg.norm(an - kn), 1e-6)
    front = np.array((-along_shin[2], 0, along_shin[0]))
    front = front if front[0] > 0 else -front
    seg(m, kn + front * 2.3 - along_shin * 2.2, kn + front * 2.4 + along_shin * 2.4, 1.3, 2.2, O2, p=2.6, cap=0.8, worn=True)      # knee guard
    boot(m, an[0], an[1], foot[1], s)
    joint(m, hip, 2.9, 2.3, G, S2, O)
    piston(m, hip + (-3.2, 0.2 * s, -0.6), an + (-3.8, 0, 2.2), 0.7)


def legs(m, k=-1):
    upright(m, [(12.8, -5, 2, 4.4), (14.6, -6, 3.2, 6), (17, -6, 3, 5.6), (18.2, -5.6, 2, 4.8)], G)
    upright(m, [(14.6, 1, 4.6, 3.6), (17.6, 1, 4, 4.4)], O)
    for s in (1, -1):
        if k < 0:
            leg(m, s, (2.4 * s - 0.6, 0.0))
        else:                                    # down and back under you, then up and forward
            ph = TAU * (k / 8.0 + (0.0 if s > 0 else 0.5))
            leg(m, s, (-0.6 + STEP * math.cos(ph), LIFT * max(0.0, -math.sin(ph))))


# ================================================================== body


def back(m, load=0):
    """Motor, shoulder yoke and the ore bin."""
    upright(m, [(16.4, -8.8, -4.6, 4.4), (20, -9.6, -4.4, 6.8), (29, -9.6, -4.6, 7.4), (31.4, -8.8, -5.2, 6.4)], G2, 3)
    x0, x1, hw, z0, z1 = BIN
    upright(m, [(z0, x0 + 2.4, x1, hw - 2), (z0 + 3, x0 + 0.6, x1, hw - 0.6), (z1, x0, x1, hw)], "rust", 3.2)
    m.paint((m.X < x1) & (m.Z < z1 - 2) & (np.mod(np.floor((m.Y + 0.6) / 1.2), 4) == 0), "rust2", only=("rust",))
    upright(m, [(z1 - 1.8, x0 - 0.4, x1 + 0.2, hw + 0.4), (z1, x0 - 0.4, x1 + 0.2, hw + 0.4)], O, 3.2)
    seg(m, (-5.8, -10.8, 28.8), (-5.8, 10.8, 28.8), 2.2, 2.2, O, p=2.8, cap=1.2)
    W.busy(m, 8, 3, False)
    W.wear(m, 14, dirt=0.75, chips=1.4, rust=0.8, soot=0, panels=False)
    c, h = (x0 + x1) / 2, (x1 - x0) / 2
    well = np.abs((m.x2 - c) / (h - 1)) ** 3.2 + np.abs(m.y2 / (hw - 1)) ** 3.2 < 1
    floor = z0 + 4
    m.g[well[:, :, None] & (m.Z > floor)] = 0
    m.ink(well, "dark")
    if load:
        heap(m, well, c, 0, h + 1, hw + 1, floor, floor + 1.6 + 3.2 * load, 8)


HOOP = [(-6, 6.8, 30), (-5, 6.6, 36), (-1.6, 6.4, 39.4), (3.4, 6.2, 38.8), (6.4, 6, 34.6), (6.8, 6, 27)]


def cage(m, s):
    """The front of the cage on one side, and its half of the padded bar."""
    p = [(x, y * s, z) for x, y, z in HOOP]
    bar(m, p[4], p[5], 0.85, O)
    ball(m, p[4], 0.9, O)
    bar(m, p[5], (3.4, 5.8 * s, 18.6), 0.85, G)
    bar(m, p[5], (-5, 8.8 * s, 26.8), 0.75, G)
    ball(m, p[5], 1.2, G)
    b = (np.hypot(m.X - 6.7, m.Z - 24.2) < 1.15) & (m.Y * s < 6.2) & (m.Y * s > 0)
    m.fill(b, "hazard")
    m.fill(b & (np.mod(np.floor((m.Y + m.Z) / 1.4), 2) == 0), "hazard_k")


def top(m):
    """What is over and behind your head."""
    for s in (1, -1):
        p = [(x, y * s, z) for x, y, z in HOOP[:5]]
        for a, b in zip(p, p[1:]):
            bar(m, a, b, 0.85, O)
            ball(m, b, 0.9, O)
    bar(m, (-5, -6.6, 36), (-5, 6.6, 36), 1.0, O)
    for y in (-4.4, -1.5, 1.5, 4.4):
        lamp(m, -3.4, y, 37.6, 1.05)
    bar(m, (-7.4, 5.6, 31), (-7.4, 5.6, 32.6), 1.2, G)
    ball(m, (-7.4, 5.6, 33.2), 1.15, "lamp_amber")
    for y in (-6.5, -4.5):
        bar(m, (-8, y, 30), (-8, y, 36.6), 1.0, G)
        bar(m, (-8, y, 35.8), (-8, y, 36.8), 0.6, "dark")


# ================================================================== arms


def arm(m, s, el, wr, at, drop=0.0):
    """Shoulder dome, upper arm and forearm; at: where the shoulder sits."""
    sh = np.array((at[0], at[1], SHOULDER[2] - drop))
    el, wr = sh + (el[0], el[1] * s, el[2]), sh + (wr[0], wr[1] * s, wr[2])
    seg(m, sh, el, 2.2, 2.2, G2)
    seg(m, el, wr, 2.2, 2.2, G2)
    seg(m, sh, el, 3.0, 2.9, O2, 2.9, 2.8, 2.6, 0.42, 0.84, worn=True)
    joint(m, el, 2.9, 2.9, G, S2, "hazard")
    seg(m, el, wr, 3.4, 3.25, O, 3.85, 3.6, 2.7, 0.22, 0.96, worn=True)
    seg(m, el, wr, 3.9, 3.65, "hazard", 3.95, 3.7, 2.7, 0.78, 0.88)
    c, r, sq = sh + (0, 0, 1.2), 5.0, (1, 0.8, 0.84)
    ball(m, c - (0, 0, r * 0.18), r, O2, sq, 2.5, m.Z > c[2] - r * 0.62, True)
    ball(m, c + (0, 0, r * 0.1), r * 1.02, O, sq, 2.5, m.Z > c[2] - r * 0.16, True)
    ball(m, c + (0, 0, r * 0.1), r * 1.05, G, sq, 2.5, (m.Z > c[2] - r * 0.2) & (m.Z < c[2] + 0.4))
    piston(m, sh + (3.2, 0.4 * s, -1.4), el + (0.42 * (wr - el)) + (0, 0, 3.4))
    return wr


# elbow and wrist from the shoulder: at rest, reaching, at work
REACH = [((2.4, 2.2, -7.6), (10.2, 1.3, -11.2)), ((3.6, 1.8, -8.0), (12.4, 0.8, -12.4)),
         ((4.6, 1.2, -8.6), (13.8, 0.2, -14.6)), ((5.2, 0.8, -9.0), (14.6, -0.6, -16.4))]


def drill(m, k, at, drop=0.0):
    wr = arm(m, -1, *REACH[min(k, 3)], at, drop)
    x, y, z = wr + (1.2, 0, 0)
    along(m, x - 1.6, x + 0.6, y, z, 4.8, G)
    along(m, x - 0.6, x + 0.2, y, z, 5.1, S2)
    screw(m, x, y, z, 3.9, 12, 0.15 + max(k - 3, 0) / 4.0, tip=False, both=False)


def clamp(m, k, at, drop=0.0):
    """Two flat jaws on a turning wrist."""
    x, y, z = arm(m, 1, *REACH[min(k, 3)], at, drop)
    gape = [0.35, 0.8, 1.1, 1.1, 0.6, 0.1, 0.6][k]
    along(m, x - 0.4, x + 1.8, y, z, 3.4, G)
    along(m, x + 0.4, x + 1.0, y, z, 3.75, S2)
    along(m, x + 1.8, x + 3.4, y, z, 2.4, G2)
    for q in (1, -1):
        a = (x + 2.4, y, z + 1.9 * q)
        b = (x + 6, y, z + (2.2 + 1.9 * gape) * 1.1 * q)
        c = (x + 11, y, z + (0.8 + 1.7 * gape) * 1.1 * q)
        seg(m, a, b, 1.15, 2.5, O, p=3, cap=0.5)
        seg(m, b, c, 1.05, 2.5, S2, 0.8, 2.3, 3, cap=0.4)
        seg(m, (b[0] + 0.6, y, b[2] - 0.8 * q), (c[0] - 0.4, y, c[2] - 0.8 * q), 0.6, 2.1, "dark", p=3, sel=lambda t: np.mod(np.floor(t * 8), 2) == 0)
        joint(m, b, 1.3, 2.6, G, S, S)
        joint(m, a, 1.3, 2.6, G, S, S)


def shoulders():
    return (SHOULDER[0], SHOULDER[1]), (SHOULDER[0], -SHOULDER[1])


# ================================================================ whole


def whole(m):
    back(m, 0)
    legs(m)
    for s in (1, -1):
        cage(m, s)
    top(m)
    p, s = shoulders()
    clamp(m, 0, p)
    drill(m, 0, s)


def wreck(m):
    """Burnt out and sunk on its knees."""
    fall = 6.0
    back(m, 0)
    for s in (1, -1):
        cage(m, s)
    top(m)
    n = int(fall / m.f)
    m.g[:, :, :-n] = m.g[:, :, n:].copy()
    m.g[:, :, -n:] = 0
    upright(m, [(6.8, -5, 2, 4.4), (8.6, -6, 3.2, 6), (12.2, -5.6, 2, 4.8)], G)
    for s in (1, -1):
        leg(m, s, (2.6 * s - 1.0, 0.0), fall)
    p, s = shoulders()
    clamp(m, 2, p, fall)
    drill(m, 0, s, fall)
    rng = np.random.default_rng(5)
    c = W.noise(rng, (m.sx, m.sy), 7)[:, :, None]
    solid = m.g != 0
    c = np.broadcast_to(c, solid.shape)
    for a, b in ((O, "rust_streak"), (O2, "soot"), ("rust", "rusty"), ("rust2", "soot"), ("hazard", "rust_streak"),
                 ("lamp_white", "dark"), ("lamp_amber", "dark"), (S, G), (S2, G2)):
        m.g[m.g == V.M[a]] = V.M[b]
    m.g[solid & (c > 0.55)] = V.M["soot"]
    m.g[solid & (c > 0.86) & (m.Z > 6)] = 0                        # holes burnt through
    m.g[solid & (np.abs(c - 0.86) < 0.015) & (m.Z > 5)] = V.M["ember"]


def dust(m, k):
    """A clod of dust, spreading, thinning and falling apart."""
    from wreckage import fbm
    u = k / 4.0
    p = np.stack(np.broadcast_arrays(m.X, m.Y, m.Z), -1)
    r = np.sqrt(m.X ** 2 + m.Y ** 2 + ((m.Z - 3 - 2.5 * u) * 1.3) ** 2)
    n = fbm(p / 2.6 + 30 + u, 81, 2)
    s = (r < (3.0 + 4.4 * u) * (0.55 + 0.8 * n)) & (fbm(p / 1.6 + 60, 83, 2) > 0.25 + 0.42 * u)
    m.fill(s, "orange")                       # the livery slot: mech.gd tints it to the ground
    m.fill(s & (n < 0.42), "orange2")


def trim(m):
    """Cut the grid to the part: evenly about the middle, so it still turns
    there, and up from its lowest slice."""
    i = np.argwhere(m.g)
    lo, hi = i.min(0), i.max(0) + 1
    cut = [slice(None)] * 3
    for ax, n in ((0, m.sx), (1, m.sy)):
        e = min(lo[ax], n - hi[ax])
        cut[ax] = slice(e, n - e)
    cut[2] = slice(lo[2], hi[2])
    m.g = m.g[tuple(cut)]
    m.sx, m.sy, m.sz = m.g.shape
    m.cx, m.cy = m.sx / 2.0, m.sy / 2.0
    if lo[2]:
        m.extra["base"] = int(lo[2])


def models():
    out = {}

    def add(name, fn, *a, size=SIZE):
        def build():
            m = Hull(*size, 0.5)
            fn(m, *a)
            return m
        out["vx_veh_mech" + name] = build
    add("", whole)
    add("_legs", legs)
    for k in range(8):
        add("_legs_%d" % k, legs, k)
    add("_back", back)
    for k in (1, 2, 3):
        add("_back_%d" % k, back, k)
    add("_cage_p", cage, 1)
    add("_cage_s", cage, -1)
    add("_top", top)
    for k in range(7):
        add("_drill_%d" % k, drill, k, (0, 0))
        add("_clamp_%d" % k, clamp, k, (0, 0))
    add("_wreck", wreck)
    for k in range(5):
        add("_dust_%d" % k, dust, k, size=(16, 16, 12))
    return out


def main():
    want = sys.argv[1:]
    for n, fn in models().items():
        if not want or any(n.startswith(w) or n.startswith("vx_veh_" + w) for w in want):
            m = fn()
            trim(m)
            m.export(n, blend=False, preview=False, pad=2)
            print("%-24s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
