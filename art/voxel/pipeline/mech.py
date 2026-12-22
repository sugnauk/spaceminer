"""The Burro mech in fine voxels: the open work frame some mining, salvage and
cargo ships carry down to a planet site.

Run from the repo root:
    python3 art/voxel/pipeline/mech.py [names or name starts...]

You stand in it in your own suit, inside a roll cage: flat work boots, a drill
arm to starboard, a hydraulic clamp to port, an ore bin on the back. A machine
all through: no toes, claws or horns, and nothing smooth. Every part is flat
plate with cut corners, bolted over a bare frame with its rams showing. Faces +x, feet at z = 0, same scale as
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
from fine_kit import Hull  # noqa: E402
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
    g = m.g
    for size, bands in ((2.6, ((0.0, 0.09, 0), (0.09, 0.125, 1))),               # knocks and stains
                        (1.2, ((0.0, 0.12, 0), (0.12, 0.17, 1), (0.975, 1.0, 2)))):   # chips and scratches
        k = [np.mod(np.floor(q / size).astype(int), 24) for q in (a, b, c)]
        n = GRIT[k[0], k[1], k[2]]
        for lo, hi, col in bands:
            s = mask & (n >= lo) & (n < hi) & W.KNOWN[g]
            g[s] = W.TABLE[col][g[s]]


def plate(u, w, ch):
    """Inside a flat-sided section with cut corners (u, w: -1..1 across it)."""
    u, w = np.abs(u), np.abs(w)
    return (np.maximum(u, w) <= 1) & (u + w <= 2 - ch)


def axes(m, a, b):
    """A limb's own coordinates: along it (0..1), its depth, its width, length."""
    a, b = np.array(a, float), np.array(b, float)
    v = b - a
    L = np.linalg.norm(v)
    v /= L
    side = np.array([0, 1.0, 0]) if abs(v[1]) < 0.97 else np.array([0, 0, 1.0])
    side -= v * (side @ v)
    side /= np.linalg.norm(side)
    fr = np.cross(side, v)
    d = [(m.X - a[0]) * n[0] + (m.Y - a[1]) * n[1] + (m.Z - a[2]) * n[2] for n in (v, fr, side)]
    return d[0] / L, d[1], d[2], L


def seg(m, a, b, u0, w0, mat, u1=None, w1=None, ch=0.4, t0=0.0, t1=1.0, worn=False, sel=None):
    """Flat plating from a to b: u half its depth (the front), w half its
    width, ch how much corner is cut off. t0..t1: which stretch it covers;
    sel(t, u, w) keeps part of it."""
    t, u, w, L = axes(m, a, b)
    tc = np.clip(t, 0, 1)
    ud = u0 + ((u0 if u1 is None else u1) - u0) * tc
    wd = w0 + ((w0 if w1 is None else w1) - w0) * tc
    k = plate(u / ud, w / wd, ch) & (t >= t0) & (t <= t1)
    if sel is not None:
        k &= sel(t, u, w)
    m.fill(k, mat)
    if worn:
        scuff(m, k, t * L, u, w)


def box(m, x0, x1, y0, y1, z0, z1, mat, cut=0.0, worn=False):
    """A block with its upright and top edges cut at 45 degrees."""
    x, y = np.abs(m.X - (x0 + x1) / 2) - (x1 - x0) / 2, np.abs(m.Y - (y0 + y1) / 2) - abs(y1 - y0) / 2
    z = np.maximum(m.Z - z1, z0 - m.Z)
    k = (x <= 0) & (y <= 0) & (z <= 0)
    if cut:
        k &= (x + y <= -cut) & (x + m.Z - z1 <= -cut) & (y + m.Z - z1 <= -cut)
    m.fill(k, mat)
    if worn:
        scuff(m, k, m.X - x0, m.Y - y0, m.Z - z0)


def bolt(m, x, y, z, mat=S):
    m.fill((np.abs(m.X - x) < 0.55) & (np.abs(m.Y - y) < 0.55) & (np.abs(m.Z - z) < 0.55), mat)


def ball(m, c, r, mat):
    m.fill((m.X - c[0]) ** 2 + (m.Y - c[1]) ** 2 + (m.Z - c[2]) ** 2 <= r * r, mat)


def upright(m, st, mat, ch=0.3):
    """A straight-sided body up through stations (z, back x, front x, half width)."""
    st = np.array(st, float)
    z = m.Z[0, 0, :]
    q = [np.interp(z, st[:, 0], st[:, k])[None, None, :] for k in (1, 2, 3)]
    h = np.maximum((q[1] - q[0]) / 2, 0.01)
    k = plate((m.X - (q[0] + q[1]) / 2) / h, m.Y / np.maximum(q[2], 0.01), ch)
    m.fill(k & (m.Z >= st[0, 0]) & (m.Z <= st[-1, 0]), mat)


def beam(m, a, b, r, mat):
    """Square tube, run a little past its ends so corners meet."""
    a, b = np.array(a, float), np.array(b, float)
    e = (b - a) / np.linalg.norm(b - a) * r * 0.6
    seg(m, a - e, b + e, r, r, mat, ch=0.0, worn=r > 0.5)


def bar(m, a, b, r, mat, r2=None):
    m.tube(a, b, r, mat, r2, yside=False)


def along(m, x0, x1, y, z, r, mat):
    m.fill((m.X > x0) & (m.X < x1) & (np.hypot(m.Y - y, m.Z - z) < r), mat)


def joint(m, c, r, hw, mat, cap, mid):
    """An eight-sided hub lying across the limb, with a bolted cap."""
    x, z, w = np.abs(m.X - c[0]), np.abs(m.Z - c[2]), np.abs(m.Y - c[1])
    q = np.maximum(np.maximum(x, z), (x + z) * 0.72)
    m.fill((q < r) & (w < hw), mat)
    m.fill((q < r * 0.7) & (w < hw + 0.6), cap)
    m.fill((q < r * 0.32) & (w < hw + 1.1), mid)


def piston(m, a, b, r=0.65):
    a, b = np.array(a, float), np.array(b, float)
    c = a + (b - a) * 0.55
    bar(m, a, c, r * 1.45, G2)
    bar(m, c, b, r, "bare_metal")
    ball(m, a, r * 1.6, G)
    ball(m, b, r * 1.4, G)


# ================================================================== legs


def boot(m, x, y, z, out):
    """A slab of a foot: a cleated sole, a wedge of plate and a steel toe cap."""
    X, Y, Z = m.X - x, m.Y - y, m.Z - z
    ax, ay = np.abs(X - 1.4), np.abs(Y)
    plan = (ax < 6.4) & (ay < 4.4) & (ax + ay < 9.6)
    m.fill(plan & (Z > 0) & (Z < 1.6), G2)
    m.fill(plan & (Z > 0) & (Z < 1.0) & (np.mod(np.floor((X + 20) / 1.5), 2) == 0), "dark")
    in_ = (ax < 5.8) & (ay < 3.9) & (ax + ay < 8.6)
    k = in_ & (Z >= 1.6) & (Z < 5.6 - np.clip(X - 1.4, 0, 9) * 0.6)
    m.fill(k, O2)
    scuff(m, k, X, Y, Z)
    toe = plan & (X > 4.2) & (Z >= 1.0) & (Z < 3.6)
    m.fill(toe, S2)
    scuff(m, toe, X, Y, Z)
    k = in_ & (X > 1.6) & (X <= 4.2) & (Z >= 1.6) & (Z < 5.8 - np.clip(X - 1.4, 0, 9) * 0.6)
    m.fill(k, "hazard")
    m.fill(k & (np.mod(np.floor((X + Y * out + 20) / 1.5), 2) == 0), "hazard_k")
    m.fill((X > -5.6) & (X < -3.6) & (ay < 2.6) & (Z >= 1.6) & (Z < 5), G)           # heel block
    for q in (-1, 1):
        bolt(m, x - 1.6, y + 3.9 * q, z + 3.2)


def leg(m, s, foot, drop=0.0):
    """One leg, its foot at (x, height): thigh, shin and knee follow. Plate on
    the front and outside only, so the frame and rams show behind."""
    hip = np.array((HIP[0], HIP[1] * s, HIP[2] - drop))
    an = np.array((foot[0], 8.0 * s, 3.8 + foot[1]))
    a, b = 7.0, 7.0
    dx, dz = an[0] - hip[0], an[2] - hip[2]
    d = min(math.hypot(dx, dz), a + b - 0.05)
    turn = math.atan2(dz, dx) + math.acos(np.clip((a * a + d * d - b * b) / (2 * a * d), -1, 1))
    kn = np.array((hip[0] + a * math.cos(turn), 7.5 * s, hip[2] + a * math.sin(turn)))
    seg(m, hip, kn, 2.0, 2.2, G2, ch=0.2)
    seg(m, kn, an, 2.0, 2.2, G2, ch=0.2)
    way = np.sign(np.cross((0, 1.0, 0), an - hip)[0]) or 1.0      # which side of u is the front

    def front(t, u, w):
        return (u * way > -0.6) | (w * s > 1.8)
    seg(m, hip, kn, 3.7, 3.5, O, 3.2, 3.1, 0.35, 0.1, 0.72, True, front)
    seg(m, kn, an, 3.4, 3.2, O, 4.0, 3.7, 0.35, 0.3, 0.98, True, front)
    seg(m, kn, an, 4.1, 3.9, O2, 4.4, 4.1, 0.35, 0.5, 0.8, True, front)        # a second plate bolted on
    joint(m, kn, 2.9, 3.0, G, S2, "hazard")
    shin = (an - kn) / max(np.linalg.norm(an - kn), 1e-6)
    fwd = np.array((-shin[2], 0, shin[0]))
    fwd = fwd if fwd[0] > 0 else -fwd
    seg(m, kn + fwd * 2.7 - shin * 2.8, kn + fwd * 2.9 + shin * 2.6, 0.9, 2.7, S2, ch=0.25, worn=True)      # knee plate
    boot(m, an[0], an[1], foot[1], s)
    joint(m, hip, 3.1, 2.4, G, S2, O)
    for q in (-1.3, 1.5):
        piston(m, hip + (-3.4, q, -0.4), an + (-4.0, q, 2.2), 0.6)


def legs(m, k=-1):
    upright(m, [(12.8, -5, 2.4, 4.6), (14.4, -6, 3.4, 6), (18.2, -6, 3, 5.8)], G)
    box(m, 1.4, 4.8, -4.4, 4.4, 14.2, 18.4, O, 0.7, True)                     # belly plate
    box(m, 3.6, 5.4, -2.2, 2.2, 15, 17.2, S2)
    for y in (-3.4, 3.4):
        bolt(m, 4.8, y, 16)
    for s in (1, -1):
        if k < 0:
            leg(m, s, (2.4 * s - 0.6, 0.0))
        else:                                    # down and back under you, then up and forward
            ph = TAU * (k / 8.0 + (0.0 if s > 0 else 0.5))
            leg(m, s, (-0.6 + STEP * math.cos(ph), LIFT * max(0.0, -math.sin(ph))))


# ================================================================== body


def back(m, load=0):
    """Motor block, shoulder yoke and the ore bin."""
    box(m, -9.6, -4.6, -7.2, 7.2, 16.4, 31.0, G2, 1.0)
    for z in (18.4, 20.4, 22.4, 24.4):                                         # cooling slats behind your back
        box(m, -5.2, -4.2, -4.6, 4.6, z, z + 1, G)
    x0, x1, hw, z0, z1 = BIN
    upright(m, [(z0, x0 + 3.4, x1, hw - 1.6), (z0 + 3.6, x0 + 0.8, x1, hw - 0.6), (z1, x0 + 0.8, x1, hw - 0.6)], "rust", 0.12)
    m.paint((m.X < x1) & (m.Z < z1 - 2) & (np.mod(np.floor((m.Z + 0.4) / 1.4), 4) == 0), "rust2", only=("rust",))
    c, h = (x0 + x1) / 2, (x1 - x0) / 2
    for y in (-hw + 0.4, hw - 0.4):                                            # corner posts and ribs, proud of the sides
        for x in (x0 + 1.4, c, x1 - 1.2):
            box(m, x - 0.9, x + 0.9, y - 0.8, y + 0.8, z0 + 3.4, z1, O2, worn=True)
    for y in (-4.4, 0, 4.4):
        box(m, x0 + 0.1, x0 + 1.6, y - 0.8, y + 0.8, z0 + 3.4, z1, O2, worn=True)
    box(m, x0 - 0.4, x1 + 0.2, -hw - 0.4, hw + 0.4, z1 - 2.2, z1, O, worn=True)
    for s in (1, -1):                                                          # striped back corners
        k = (m.X < x0 + 3.6) & (np.abs(m.Y - s * hw) < 3.4) & (m.Z > z1 - 2.2) & (m.Z <= z1)
        m.paint(k, "hazard", only=(O,))
        m.paint(k & (np.mod(np.floor((m.X + m.Y * s + 40) / 1.5), 2) == 0), "hazard_k", only=("hazard",))
    box(m, -8.2, -3.6, -10.8, 10.8, 26.8, 30.8, O, 0.6, True)                  # yoke
    box(m, -4.4, -3.0, -8, 8, 27.8, 29.8, G)
    for y in (-6.4, 6.4):
        bolt(m, -3.1, y, 28.8)
    W.busy(m, 8, 3, False)
    W.wear(m, 14, dirt=0.9, chips=2.2, rust=1.2, soot=0, panels=False)
    well = (np.abs(m.x2 - c) < h - 1.2) & (np.abs(m.y2) < hw - 1.2)
    floor = z0 + 4
    m.g[well[:, :, None] & (m.Z > floor)] = 0
    m.ink(well, "dark")
    if load:
        heap(m, well, c, 0, h + 1, hw + 1, floor, floor + 1.6 + 3.2 * load, 8)


HOOP = [(-6, 7.0, 30), (-6, 7.0, 37), (-3, 6.8, 39.8), (4, 6.6, 39.8), (7, 6.4, 36), (7, 6.4, 27)]


def cage(m, s):
    """The front of the cage on one side, and its half of the padded bar."""
    p = [(x, y * s, z) for x, y, z in HOOP]
    beam(m, p[4], p[5], 0.95, O)
    beam(m, p[5], (3.4, 5.8 * s, 18.6), 0.95, G)
    beam(m, p[5], (-5, 8.8 * s, 26.8), 0.85, G)
    y = 6.4 * s
    box(m, 5.6, 8.4, y - 1.4, y + 1.4, 25.6, 28.4, S2, worn=True)               # clamp plate at the corner
    b = (np.abs(m.X - 6.9) < 1.1) & (np.abs(m.Z - 24.0) < 1.2) & (m.Y * s < 6.2) & (m.Y * s > 0)
    m.fill(b, "hazard")
    m.fill(b & (np.mod(np.floor((m.Y + m.Z + 40) / 1.5), 2) == 0), "hazard_k")


def top(m):
    """What is over and behind your head."""
    for s in (1, -1):
        p = [(x, y * s, z) for x, y, z in HOOP[:5]]
        for a, b in zip(p, p[1:]):
            beam(m, a, b, 0.95, O)
        box(m, -7.2, -4.8, 7.0 * s - 1.4, 7.0 * s + 1.4, 34.4, 36.8, S2)        # gussets
    beam(m, (-3, -6.8, 39.8), (-3, 6.8, 39.8), 0.95, O)
    box(m, -4.2, -2.0, -6.4, 6.4, 36.4, 39.0, G2)                              # the light bar, in its guard
    for y in (-4.5, -1.5, 1.5, 4.5):
        box(m, -2.4, -1.2, y - 1.05, y + 1.05, 36.8, 38.6, "lamp_white")
    box(m, -8.6, -6.4, 4.6, 6.6, 31, 32.6, G)
    box(m, -8.2, -6.8, 5, 6.2, 32.6, 34.2, "lamp_amber")
    for y in (-6.9, -4.3):
        box(m, -9.2, -7.0, y - 1.05, y + 1.05, 30, 37, G)
        box(m, -8.7, -7.5, y - 0.5, y + 0.5, 36.4, 37.2, "dark")
        box(m, -9.4, -6.8, y - 1.25, y + 1.25, 32.4, 33.6, S2)
    beam(m, (-8.4, 2.6, 30), (-8.4, 2.6, 41.5), 0.3, "dark")                    # whip aerial


# ================================================================== arms


def pauldron(m, c, s):
    """A stack of cut plate over the shoulder."""
    x, y, z = c
    a, b = (y - 4.0, y + 4.6) if s > 0 else (y - 4.6, y + 4.0)
    box(m, x - 5.0, x + 5.0, a, b, z - 3.4, z + 1.0, O2, 1.0, True)              # the skirt
    box(m, x - 4.4, x + 4.4, a + 0.5, b - 0.5, z - 0.4, z + 2.0, G2, 0.8)          # a dark gap
    box(m, x - 5.4, x + 5.4, a - 0.3, b + 0.3, z + 1.4, z + 5.2, O, 2.0, True)     # the cap
    k = (m.X > x + 2.2) & (np.abs(m.Y - y) < 6) & (m.Z > z + 1.4) & (m.Z < z + 5.4)
    m.paint(k, "hazard", only=(O,))
    m.paint(k & (np.mod(np.floor((m.X + m.Y + 40) / 1.5), 2) == 0), "hazard_k", only=("hazard",))
    box(m, x - 2.8, x + 1.4, y - 1.9, y + 1.9, z + 5.0, z + 5.9, S2, worn=True)    # lifting plate
    for q in (-2.0, 0.6):
        bolt(m, x + q, y, z + 6.1, G)
    out = b if s > 0 else a
    for q in (-3.2, 3.2):
        bolt(m, x + q, out, z - 1.4)


def arm(m, s, el, wr, at, drop=0.0):
    """Shoulder plates, upper arm and forearm; at: where the shoulder sits."""
    sh = np.array((at[0], at[1], SHOULDER[2] - drop))
    el, wr = sh + (el[0], el[1] * s, el[2]), sh + (wr[0], wr[1] * s, wr[2])
    seg(m, sh, el, 2.1, 2.3, G2, ch=0.2)
    seg(m, el, wr, 2.3, 2.4, G2, ch=0.2)
    seg(m, sh, el, 3.1, 3.0, O2, ch=0.35, t0=0.42, t1=0.8, worn=True)
    joint(m, el, 3.0, 3.1, G, S2, "hazard")
    seg(m, el, wr, 3.7, 3.4, O, 4.0, 3.7, 0.35, 0.24, 0.62, True)                # two plates, the frame between them
    seg(m, el, wr, 4.0, 3.7, O, 4.2, 3.9, 0.35, 0.7, 0.97, True)
    seg(m, el, wr, 4.3, 4.0, "hazard", ch=0.35, t0=0.8, t1=0.9)
    pauldron(m, sh, s)
    for q in (-1.2, 1.6):
        piston(m, sh + (3.4, q * s, -2.4), el + 0.42 * (wr - el) + (0, q * s, 3.6), 0.6)
    return wr


# elbow and wrist from the shoulder: at rest, reaching, at work
REACH = [((2.4, 2.2, -7.6), (10.2, 1.3, -11.2)), ((3.6, 1.8, -8.0), (12.4, 0.8, -12.4)),
         ((4.6, 1.2, -8.6), (13.8, 0.2, -14.6)), ((5.2, 0.8, -9.0), (14.6, -0.6, -16.4))]


def drill(m, k, at, drop=0.0):
    wr = arm(m, -1, *REACH[min(k, 3)], at, drop)
    x, y, z = wr + (1.2, 0, 0)
    box(m, x - 1.8, x + 0.8, y - 4.4, y + 4.4, z - 4.4, z + 4.4, G, 1.4)
    for p in (-1, 1):
        for q in (-1, 1):
            bolt(m, x + 0.8, y + 2.9 * p, z + 2.9 * q)
    screw(m, x, y, z, 3.9, 12, 0.15 + max(k - 3, 0) / 4.0, tip=False, both=False)


def clamp(m, k, at, drop=0.0):
    """Two flat jaws on a turning wrist."""
    x, y, z = arm(m, 1, *REACH[min(k, 3)], at, drop)
    gape = [0.35, 0.8, 1.1, 1.1, 0.6, 0.1, 0.6][k]
    box(m, x - 0.6, x + 1.8, y - 3.6, y + 3.6, z - 3.6, z + 3.6, G, 1.0)
    box(m, x + 0.4, x + 1.2, y - 4.0, y + 4.0, z - 3.0, z + 3.0, S2)
    along(m, x + 1.8, x + 3.4, y, z, 2.4, G2)
    for q in (1, -1):
        a = (x + 2.4, y, z + 1.9 * q)
        b = (x + 6, y, z + (2.2 + 1.9 * gape) * 1.1 * q)
        c = (x + 11, y, z + (0.8 + 1.7 * gape) * 1.1 * q)
        seg(m, a, b, 1.3, 2.7, O, ch=0.2, t0=-0.1, t1=1.1, worn=True)
        seg(m, b, c, 1.2, 2.7, S2, 0.9, 2.5, 0.15, 0, 1.05, True)
        seg(m, (b[0] + 0.6, y, b[2] - 0.8 * q), (c[0] - 0.4, y, c[2] - 0.8 * q), 0.6, 2.2, "dark", ch=0.1, sel=lambda t, u, w: np.mod(np.floor(t * 8), 2) == 0)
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
    upright(m, [(6.8, -5, 2.4, 4.6), (8.4, -6, 3.4, 6), (12.2, -6, 3, 5.8)], G)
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
