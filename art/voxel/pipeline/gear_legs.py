"""Landing legs, a design per ship maker (voxel). Drawn by
godot/src/art/landing_gear.gd, which picks the design from the hull's brand
(STYLES there). Run from the repo root, then import in Godot:

    python3 art/voxel/pipeline/gear_legs.py [opt war hlx atl crv umb tid hal sec gaf]

vx_gear_<style>_0..11   one leg, reaching out along +x from the hull's flank:
                        0 folded, 7 down and hanging, 8..11 taking the ship's
                        weight (its shoulder sinks by SINK).

  opt  Optimus: a slab arm between two rams, a square toothed foot
  war  WarTech: a faceted armour blade on a three-clawed talon
  hlx  Helix: one swept white arch on a round glowing foot
  atl  Atlas: a crane's outrigger, a box beam that slides out and jacks down
  crv  Corvane: a gold-trimmed wishbone on an eight-sided foot
  umb  Umbra: black blade skids under the belly, floating on a violet field
  tid  Tidewright: a fat ribbed crab leg with a pincer foot
  hal  Halcyon: a slim curved brass leg under an ivory fairing
  sec  System Security: a white strut on a long landing ski
  gaf  Unregistered: a scrap boom on a grapnel's hooks

Every design keeps the same shoulder, foot and sink, so the deck clamps, the
dust and the thrusters fit them all: the shoulder at SHOULDER, the foot
flat on the ground at FOOT_X and no wider than the clamp's jaws across y. A
design that stays under the hull (`Under`) has no clamps and its own frame.
One small `orange` part each takes the ship's own paint.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from docking import rod, smooth  # noqa: E402
from wreckage import points  # noqa: E402

FRAMES, DOWN = 12, 8             # the first 8 unfold it
SINK = 8                         # fine voxels the hull sinks onto its legs
SHOULDER, FOOT_X = (-18, 16), 20.5


class Leg:
    """One frame: the joints (sh, knee, ankle), how far it is out (e 0..1)
    and loaded (s 0..1), and brushes that follow its bones."""

    def __init__(self, k, thigh=17.0, high=0.42, foot_z=4.0):
        t = min(1.0, k / (DOWN - 1))
        self.s = s = max(0.0, (k - DOWN + 1) / (FRAMES - DOWN))
        self.e = e = smooth(0.15, 1.0, t)
        self.t = t
        self.m = V.Model(60, 22, 48)
        self.p = points(self.m)
        self.sh = sh = np.array([SHOULDER[0], 0, SHOULDER[1] + SINK * (1 - s)], float)
        up = np.interp(t, [0, 0.55, 1], [1.7, 1.0 + (high - 0.42) * 0.5, high]) - 0.30 * s
        self.knee = sh + thigh * np.array([np.cos(up), 0, np.sin(up)])
        foot = np.array([FOOT_X - 1.5 + 1.5 * s, 0, foot_z])
        fold = sh + np.array([4.0, 0, 3.0])
        self.ankle = fold * (1 - e) + foot * e + np.array([9.0, 0, 2.0]) * np.sin(np.pi * e) * 0.7

    def rod(self, a, b, r, mat, wide=1.0):
        rod(self.m, a, b, r, mat, wide)

    def beam(self, a, b, w, h, mat, y=0.0, n=0.0, t0=0.0, t1=1.0):
        """A square-edged bar along a to b: half width w across y, half
        height h, each a number or a (start, end) taper; n lifts it off the
        line, t0..t1 is the stretch of it that is filled."""
        a, b = np.array(a, float), np.array(b, float)
        d = b - a
        L = max(np.hypot(d[0], d[2]), 1e-6)
        ux, uz = d[0] / L, d[2] / L
        q = self.p - a
        t = (q[..., 0] * ux + q[..., 2] * uz) / L
        up = q[..., 2] * ux - q[..., 0] * uz
        if ux < 0:
            up = -up
        w0, w1 = w if isinstance(w, tuple) else (w, w)
        h0, h1 = h if isinstance(h, tuple) else (h, h)
        f = np.clip(t, 0, 1)
        mid = y if not isinstance(y, tuple) else y[0] + (y[1] - y[0]) * f
        self.m.fill((t >= t0) & (t <= t1) & (np.abs(q[..., 1] - mid) <= w0 + (w1 - w0) * f)
                    & (np.abs(up - n) <= h0 + (h1 - h0) * f), mat)

    def arch(self, pts, r, mat, wide=1.0, n=22):
        """A smooth curve through three control points, thick r[0] to r[1]."""
        a, b, c = (np.array(q, float) for q in pts)
        q = [(1 - u) ** 2 * a + 2 * u * (1 - u) * b + u * u * c for u in np.linspace(0, 1, n)]
        for i in range(n - 1):
            self.rod(q[i], q[i + 1], r[0] + (r[1] - r[0]) * i / (n - 2), mat, wide)
        return q

    def ball(self, c, r, mat):
        self.m.ellipsoid(c, r if isinstance(r, tuple) else (r, r, r), mat)

    def hinge(self, mat, trim, w=6, cap=None):
        """The housing the leg folds into, on the hull's flank."""
        z = self.sh[2]
        self.m.box(-24, -w, z - 4, -15, w, z + 4, mat)
        self.m.box(-22, -w - 1, z - 2, -17, w + 1, z + 2, trim)
        self.m.box(-24, -w, z + 3, -15, w, z + 4, cap or trim)
        self.m.box(-21, -w, z + 3, -19, w, z + 4, "orange")

    def lamp(self, at):
        """The working light: amber while it moves, green with weight on it."""
        self.rod(at, at, 1.1, "lamp_green" if self.s >= 0.99 else "lamp_amber")

    def foot(self):
        """The foot's own axes: x and y from the ankle, z off the ground
        side of it, and its size, small when folded."""
        q = self.p - self.ankle
        return q[..., 0], q[..., 1], q[..., 2] + 4.0, 0.5 + 0.5 * self.e

    def done(self):
        self.m.extra.update({"fine": 0.5, "sink": SINK, "foot": [round(float(self.ankle[0]), 1), round(float(self.ankle[2]), 1)],
                             "shoulder": list(SHOULDER)})
        return self.m


class Under:
    """One frame of gear that drops straight out of the belly (UNDER in
    landing_gear.gd): centred on its foot, x out from the ship and y along
    it. e: how far it is out; foot_z: the bottom of its foot, FLOAT over the
    deck once down; sh_z: the belly, which sinks by SINK under the weight."""
    FLOAT = 3.0

    def __init__(self, k):
        t = min(1.0, k / (DOWN - 1))
        self.s = max(0.0, (k - DOWN + 1) / (FRAMES - DOWN))
        self.e = smooth(0.1, 1.0, t)
        self.m = V.Model(20, 50, 48)
        self.p = points(self.m)
        self.sh_z = SHOULDER[1] + SINK * (1 - self.s)
        self.foot_z = (self.sh_z - 4.0) * (1 - self.e) + self.FLOAT * self.e

    def done(self):
        self.m.extra.update({"fine": 0.5, "sink": SINK, "foot": [0, 0], "shoulder": [0, SHOULDER[1]]})
        return self.m


def lerp(a, b, t):
    return a + (b - a) * t


def opt(k):
    g = Leg(k, thigh=18.0)
    g.hinge("opt_iron2", "opt_iron", 8, "opt_yellow2")
    for y in (-6.2, 6.2):        # the rams, outside the arm
        a, b = g.sh + [1, y, -3], g.knee + [3, y, -1]
        g.rod(a, b, 1.2, "bare_metal")
        g.rod(a, lerp(a, b, 0.6), 2.1, "opt_iron")
        g.rod(lerp(a, b, 0.55), lerp(a, b, 0.6), 2.5, "hazard_k")
    g.beam(g.sh, g.knee, 4.2, 3.6, "opt_iron2")
    g.beam(g.sh, g.knee, 4.2, 1.6, "opt_yellow", n=3.2, t0=0.16, t1=0.95)
    for i in range(3):           # chevrons over the slab
        g.beam(g.sh, g.knee, 4.3, 1.7, "hazard_k", n=3.2, t0=0.3 + i * 0.2, t1=0.38 + i * 0.2)
    g.beam(g.knee, g.ankle, 2.6, 2.6, "bare_metal")
    g.beam(g.knee, g.ankle, 4.6, 3.8, "opt_iron", t1=0.55 + 0.25 * g.s)
    g.beam(g.knee, g.ankle, 4.8, 4.0, "opt_yellow2", t0=0.38 + 0.25 * g.s, t1=0.55 + 0.25 * g.s)
    g.rod(g.knee - [0, 7.5, 0], g.knee + [0, 7.5, 0], 3.2, "opt_iron2")
    g.rod(g.knee - [0, 5.0, 0], g.knee + [0, 5.0, 0], 3.7, "opt_yellow")
    x, y, z, f = g.foot()
    a = 8.4 * f
    pad = (np.abs(x) < a) & (np.abs(y) < a) & (np.abs(x) + np.abs(y) < a * 1.65)
    g.m.fill(pad & (z > 0) & (z < 2.4), "opt_iron2")
    rim = np.maximum(np.abs(x), np.abs(y)) > a - 2.0
    g.m.fill(pad & rim & (z > 0.9) & (z < 2.4), "opt_yellow")
    g.m.fill(pad & rim & (z > 0.9) & (z < 2.4) & (np.floor((x + y + 40) / 3.0) % 2 < 1), "hazard_k")
    g.m.fill((np.abs(x) < a - 3.0) & (np.abs(y) < a - 3.0) & (z > 1) & (z < 3.4), "opt_iron")
    teeth = (np.abs(x) > a - 0.6) & (np.abs(x) < a + 1.4) & (np.abs(y) < a * 0.8) & (np.floor((y + 40) / 2.4) % 2 < 1)
    g.m.fill(teeth & (z > 0) & (z < 1.8), "bare_metal")
    g.ball(g.ankle, 3.2, "opt_iron")
    g.lamp(g.knee + [0, 0, 4.2])
    return g.done()


def war(k):
    g = Leg(k, thigh=19.0, high=0.5)
    g.hinge("war_gun2", "war_gun", 6)
    g.rod(g.sh + [2, 0, -4], lerp(g.sh, g.knee, 0.8) + [0, 0, -3], 1.4, "bare_metal")
    g.beam(g.sh, g.knee, (3.0, 2.0), 2.4, "war_gun2")
    # the armour: a long plate, wide at the hip and drawn to a spur past the knee
    end = g.knee + (g.knee - g.sh) * 0.28
    g.beam(g.sh, end, (6.6, 0.6), (1.6, 0.8), "war_gun", n=2.6, t0=0.12)
    g.beam(g.sh, end, (4.4, 0.4), (1.2, 0.6), "gunmetal", n=4.0, t0=0.2, t1=0.9)
    g.beam(g.sh, end, 0.9, (1.4, 0.8), "war_red", n=4.3, t0=0.24, t1=0.92)
    g.beam(g.sh, end, (6.7, 0.7), (1.7, 0.9), "war_red2", n=2.6, t0=0.2, t1=0.26)
    g.beam(g.knee, g.ankle, (2.4, 1.4), (2.6, 1.5), "bare_metal")
    g.beam(g.knee, g.ankle, (4.0, 2.2), (2.6, 1.8), "war_gun", n=1.2, t1=0.66 + 0.2 * g.s)
    g.rod(g.knee - [0, 4.6, 0], g.knee + [0, 4.6, 0], 2.4, "war_gun2")
    x, y, z, f = g.foot()
    for a, L in ((0.0, 9.0), (2.2, 9.5), (-2.2, 9.5)):      # three claws, one forward
        u = x * np.cos(a) + y * np.sin(a)
        v = np.abs(-x * np.sin(a) + y * np.cos(a))
        q = u / (L * f)
        g.m.fill((q > 0) & (q < 1) & (v < 2.9 * (1 - q) + 0.6) & (z > 0) & (z < 4.6 - 3.0 * q), "war_gun2")
        g.m.fill((q > 0.1) & (q < 0.72) & (v < 1.0) & (z > 0) & (z < 5.4 - 3.0 * q), "war_red")
        g.m.fill((q > 0.74) & (q < 1.06) & (v < 1.1) & (z > 0) & (z < 1.8), "bare_metal")
    g.ball(g.ankle, 2.9, "gunmetal")
    g.lamp(g.sh + [5, 0, 5.6])
    return g.done()


def hlx(k):
    g = Leg(k, thigh=17.0, high=0.62)
    g.hinge("helix_white2", "helix_white", 5, "helix_white")
    crown = g.knee * 2 - (g.sh + g.ankle) * 0.5            # the arch passes through the knee
    crown = lerp(g.knee, crown, 0.75 * g.e)
    path = g.arch([g.sh, crown, g.ankle], (4.0, 1.7), "helix_white", 1.25)
    g.arch([g.sh + [0, 0, 0.9], crown + [0, 0, 1.4], g.ankle + [0.8, 0, 0.6]], (3.4, 1.3), "helix_white2", 0.35)
    for i in range(3, 18):       # the cyan line along its spine
        q = path[i] + [0.4, 0, 4.1 - 2.4 * i / 21]
        g.rod(q, q, 0.8, "helix_cyan")
    for i in (6, 14):
        g.rod(path[i], path[i] + (path[i + 1] - path[i]) * 0.5, 4.3 - 2.3 * i / 21, "helix_cyan", 1.3)
    x, y, z, f = g.foot()
    r = np.hypot(x, y)
    R = 8.0 * f
    g.m.fill((r < R) & (z > 0) & (z < 1.6 + 1.6 * np.clip(1 - r / R, 0, 1)), "helix_white")
    g.m.fill((r < R) & (r > R - 1.5) & (z > 0) & (z < 1.6), "helix_white2")
    g.m.fill((r < R - 1.6) & (r > R - 3.0) & (z > 0) & (z < 2.6), "helix_glow" if g.s > 0 else "helix_cyan")
    g.ball(g.ankle, (2.6, 2.6, 2.4), "helix_white2")
    g.lamp(g.sh + [3, 0, 4.8])
    return g.done()


def atl(k):
    g = Leg(k)
    s, t = g.s, g.t
    g.hinge("atlas_green2", "steel2", 7, "atlas_green")
    out = smooth(0.0, 0.62, t)   # the beam slides out level, then the jack goes down
    drop = smooth(0.5, 1.0, t)
    z = g.sh[2] - 0.5
    tip = lerp(-9.0, FOOT_X, out)
    g.ankle = np.array([tip, 0, lerp(z - 3.0, 4.0, drop)])
    g.e = 0.7 + 0.3 * drop
    a = np.array([-17.0, 0, z])
    g.beam(a, [tip, 0, z], 3.0, 2.6, "bare_metal")
    g.beam(a, [lerp(-10.0, 9.0, out), 0, z], 4.0, 3.4, "atlas_cream")
    g.beam(a, [lerp(-11.0, -3.0, out), 0, z], 5.2, 4.4, "atlas_green")
    x, y, zz = (g.p[..., i] for i in range(3))
    for x1, w, h in ((lerp(-10.0, 9.0, out), 4.5, 3.9), (lerp(-11.0, -3.0, out), 5.7, 4.9)):
        lip = (x > x1 - 2.0) & (x < x1) & (np.abs(y) < w) & (np.abs(zz - z) < h)
        g.m.fill(lip, "hazard")
        g.m.fill(lip & (np.floor((y + zz + 40) / 2.2) % 2 < 1), "hazard_k")
    g.m.fill((x > -14) & (x < lerp(-11.0, -3.0, out) - 3) & (np.abs(y) < 1.6) & (zz > z + 3.6) & (zz < z + 5.0), "atlas_cream2")
    # the jack at its end
    g.rod([tip, 0, z], g.ankle, 2.0, "bare_metal")
    g.m.fill((np.abs(x - tip) < 4.6) & (np.abs(y) < 4.6) & (np.abs(zz - z) < 4.4), "atlas_green")
    g.m.fill((np.abs(x - tip) < 3.4) & (np.abs(y) < 3.4) & (zz >= z + 4.0) & (zz < z + 6.0), "steel2")
    g.m.fill((np.abs(x - tip) < 4.8) & (np.abs(y) < 4.8) & (np.abs(zz - z + 3.4) < 0.9), "atlas_cream2")
    fx, fy, fz, f = g.foot()
    A = 8.6 * f
    pad = (np.abs(fx) < A) & (np.abs(fy) < A)
    g.m.fill(pad & (fz > 0) & (fz < 2.0), "steel2")
    g.m.fill(pad & (np.maximum(np.abs(fx), np.abs(fy)) > A - 1.6) & (fz > 0) & (fz < 2.6), "atlas_cream")
    g.m.fill(pad & (np.minimum(np.abs(fx), np.abs(fy)) < 1.0) & (fz > 0) & (fz < 2.8), "atlas_green2")
    g.ball(g.ankle, (3.0, 3.0, 2.2), "steel")
    g.lamp([tip, 0, z + 6.4])
    return g.done()


def crv(k):
    g = Leg(k, thigh=18.0, high=0.46)
    g.hinge("corv_navy2", "corv_navy", 8, "corv_navy")
    for y in (-6.4, 6.4):        # the wishbone: two arms from one wide hip to the knee
        a, b = g.sh + [0, y, 0], g.knee + [0, y * 0.22, 0]
        g.beam(a, b, 2.3, 2.6, "corv_navy", y=(0, -y * 0.78))
        g.beam(a, b, 1.0, 0.9, "corv_gold", y=(0, -y * 0.78), n=2.9, t0=0.1, t1=0.9)
        g.ball(a, 3.3, "corv_gold2")
    g.rod(g.sh + [1, 0, -4], g.knee + [1, 0, -2], 1.3, "bare_metal")
    g.beam(g.knee, g.ankle, 1.9, 1.9, "bare_metal")
    g.beam(g.knee, g.ankle, (3.6, 2.8), (3.4, 2.6), "corv_navy", t1=0.62 + 0.2 * g.s)
    g.beam(g.knee, g.ankle, 3.5, 3.3, "corv_gold", t0=0.54 + 0.2 * g.s, t1=0.62 + 0.2 * g.s)
    g.rod(g.knee - [0, 5.0, 0], g.knee + [0, 5.0, 0], 3.0, "corv_navy2")
    g.rod(g.knee - [0, 6.0, 0], g.knee - [0, 4.8, 0], 2.2, "corv_gold")
    g.rod(g.knee + [0, 4.8, 0], g.knee + [0, 6.0, 0], 2.2, "corv_gold")
    x, y, z, f = g.foot()
    R = 8.4 * f
    oct_ = np.maximum(np.maximum(np.abs(x), np.abs(y)), (np.abs(x) + np.abs(y)) * 0.7071)
    g.m.fill((oct_ < R) & (z > 0) & (z < 1.8), "corv_navy2")
    g.m.fill((oct_ < R) & (oct_ > R - 1.5) & (z > 0) & (z < 2.4), "corv_gold")
    g.m.fill((oct_ < R - 2.8) & (z > 0) & (z < 3.4), "corv_navy")
    g.ball(g.ankle, (3.0, 3.0, 2.4), "corv_gold2")
    g.rod(g.knee + [0, 0, 3.0], g.knee + [0, 0, 3.0], 1.0, "teal_glow")
    g.lamp(g.sh + [4, 0, 4.6])
    return g.done()


def umb(k):
    """Under the hull: a black blade skid along the ship that never touches
    the deck, held up by the violet field beneath it."""
    g = Under(k)
    z = g.foot_z
    top = g.sh_z
    q = g.p
    x, y, h = np.abs(q[..., 0]), np.abs(q[..., 1]), q[..., 2] - z
    # the door it drops out of, and two raked blades down to the skid
    g.m.fill((x < 5) & (y < 13) & (x + y * 0.5 < 9) & (q[..., 2] > top) & (q[..., 2] < top + 3), "umbra_black2")
    if top - z > 4:
        r = np.clip((q[..., 2] - z - 3) / max(top - z - 3, 1.0), 0, 1)
        blade = (np.abs(y - (12.0 - 7.0 * r)) < 2.6) & (h > 3) & (q[..., 2] <= top)
        g.m.fill(blade & (x < 1.8), "umbra_black")
        g.m.fill(blade & (np.abs(y - (12.0 - 7.0 * r)) < 0.6) & (x < 2.4) & (r > 0.1) & (r < 0.8), "neon_violet")
    # the skid: a long faceted blade, pointed at both ends
    half, wide = 23.0, 6.0
    edge = wide * np.clip((half - y) / 13.0, 0, 1)
    g.m.fill((x <= edge) & (h >= 0) & (h < 2), "umbra_black")
    g.m.fill((x <= edge - 1.6) & (h >= 2) & (h < 4), "umbra_black")
    g.m.fill((x <= edge - 3.2) & (h >= 4) & (h < 5), "umbra_black2")
    g.m.fill((x <= edge) & (x > edge - 1.1) & (h >= 1) & (h < 2), "umbra_violet")
    g.m.fill((x < 0.9) & (y > 7) & (y < 19) & (h >= 4) & (h < 5), "neon_violet")
    g.m.fill((x < 1.2) & (y > 3) & (y < 6) & (h >= 4) & (h < 6), "orange")
    if g.e > 0.6:                # the field: emitters, then light on the deck
        g.m.fill((x <= edge - 2.0) & (h >= -1) & (h < 0) & (np.floor(y / 3.0) % 2 < 1), "neon_violet")
        spread = edge + 2.2 * (g.e - 0.6) / 0.4
        g.m.fill((x <= spread) & (y < half + 1) & (q[..., 2] >= 0) & (q[..., 2] < 1), "umbra_violet")
    return g.done()


def tid(k):
    g = Leg(k, thigh=17.0, high=0.58)
    g.hinge("gunmetal2", "copper", 7, "teal2")
    g.rod(g.sh, g.knee, 4.6, "teal2", 1.2)
    g.rod(g.sh + [0, 0, 1.0], g.knee + [0, 0, 1.0], 4.0, "teal", 0.9)
    for u in (0.3, 0.55, 0.8):   # copper bands round the shell
        q = lerp(g.sh, g.knee, u)
        g.rod(q, q + (g.knee - g.sh) * 0.05, 5.2, "copper", 1.2)
    shin = lerp(g.knee, g.ankle, 0.72 + 0.12 * g.s)
    g.rod(g.knee, g.ankle, 2.0, "bare_metal")
    g.rod(g.knee, lerp(g.knee, shin, 0.55), 4.0, "teal2", 1.15)
    g.rod(lerp(g.knee, shin, 0.5), shin, 3.2, "gunmetal2", 1.15)
    g.rod(shin, shin + (g.ankle - g.knee) * 0.03, 3.8, "copper", 1.15)
    g.ball(g.knee, (4.4, 6.0, 4.4), "ochre")
    g.ball(g.knee, (2.2, 6.8, 2.2), "gunmetal2")
    # the foot: a pair of pincers round a rubber fender
    x, y, z, f = g.foot()
    r = np.hypot(x, y)
    g.m.fill((r < 5.6 * f) & (z > 0) & (z < 3.0), "dark")
    g.m.fill((r < 3.6 * f) & (z > 0) & (z < 3.8), "gunmetal")
    a = np.arctan2(np.abs(y), x)
    R = 8.6 * f
    w = 3.2 * np.clip(a / 1.4, 0.3, 1)
    claw = (r < R) & (r > R - w) & (a > 0.32) & (a < 2.7)
    g.m.fill(claw & (z > 0) & (z < 3.4), "ochre")
    g.m.fill(claw & (r > R - 1.2) & (z > 0) & (z < 2.4), "ochre2")
    g.m.fill(claw & (a < 0.62) & (z > 0) & (z < 3.4), "bare_metal")
    g.ball(g.ankle, 3.0, "copper")
    g.lamp(g.knee + [0, 0, 5.0])
    return g.done()


def hal(k):
    g = Leg(k, thigh=17.0, high=0.7)
    g.hinge("red2", "brass", 5, "ivory")
    # out at the hip, in at the ankle: a chair leg's curve
    hip = lerp(g.knee, g.knee + [3.5, 0, 1.5], g.e)
    mid = lerp(hip, g.ankle, 0.55) - np.array([2.4, 0, 0.0]) * g.e
    up = g.arch([g.sh, lerp(g.sh, hip, 0.6) + [0, 0, 3.0], hip], (2.8, 2.4), "brass")
    g.arch([hip, mid, g.ankle], (2.3, 1.2), "brass")
    for i in range(2, 17):       # the ivory fairing over the hip, red down its middle
        g.rod(up[i] + [0, 0, 1.0], up[i + 1] + [0, 0, 1.0], 4.3 - 0.13 * i, "ivory", 1.15)
    for i in range(3, 16):
        q = up[i] + [0, 0, 5.0 - 0.13 * i]
        g.rod(q, q, 1.0, "red2", 1.2)
    g.ball(hip, 3.3, "brass")
    g.rod(hip - [0, 3.6, 0], hip + [0, 3.6, 0], 1.7, "red2")
    x, y, z, f = g.foot()
    r = np.hypot(x, y)
    R = 7.4 * f
    g.m.fill((r < R) & (z > 0) & (z < 1.4), "brass")
    g.m.fill((r < R - 1.4) & (z > 0) & (z < 1.0 + 2.6 * np.sqrt(np.clip(1 - (r / R) ** 2, 0, 1))), "ivory")
    a = np.arctan2(y, x)
    g.m.fill((r < R - 1.4) & (r > R - 2.6) & (z > 0) & (z < 2.8) & (np.floor((a + 3.1416) / 0.5236) % 2 < 1), "window")
    g.ball(g.ankle, 2.2, "brass")
    g.lamp(g.sh + [2, 0, 5.2])
    return g.done()


def sec(k):
    g = Leg(k, thigh=18.0, high=0.45)
    g.hinge("white2", "blue2", 5, "white")
    g.rod(g.sh + [2, 0, -4], lerp(g.sh, g.knee, 0.85) + [0, 0, -2], 1.4, "bare_metal")
    g.beam(g.sh, g.knee, (3.8, 3.0), 2.6, "white2")
    g.beam(g.sh, g.knee, (3.8, 3.0), 1.0, "white", n=2.4, t0=0.14)
    # a chequer band, two rows
    for i in range(4):
        for j, y in enumerate((-1.6, 1.6)):
            g.beam(g.sh, g.knee, 1.6, 1.2, "blue" if (i + j) % 2 else "corv_navy2", y=y, n=2.5, t0=0.34 + i * 0.12, t1=0.46 + i * 0.12)
    for y in (-3.0, 3.0):        # a forked shin over the ski
        g.beam(g.knee + [0, y, 0], g.ankle + [0, y, 0], 1.0, 1.6, "steel")
        g.beam(g.knee + [0, y, 0], g.ankle + [0, y, 0], 1.3, 2.0, "blue2", t1=0.45 + 0.2 * g.s)
    g.rod(g.knee - [0, 4.6, 0], g.knee + [0, 4.6, 0], 2.7, "corv_navy2")
    x, y, z, f = g.foot()
    L = 9.0 * f                  # a ski: turned up at the toe
    q = x / L
    lift = 3.2 * np.clip((q - 0.55) / 0.45, 0, 1) ** 2
    wide = 3.7 * np.where(q > 0.4, np.sqrt(np.clip(1 - ((q - 0.4) / 0.62) ** 2, 0, 1)), 1.0)
    ski = (np.abs(q) < 1) & (np.abs(y) < wide)
    g.m.fill(ski & (z > lift) & (z < lift + 1.8), "white")
    g.m.fill(ski & (np.abs(y) > wide - 1.1) & (z > lift) & (z < lift + 1.8), "blue")
    g.m.fill((np.abs(x) < 4.0 * f) & (np.abs(y) < 2.0) & (z > 0) & (z < 4.0), "corv_navy2")
    g.rod(g.ankle - [0, 3.8, 0], g.ankle + [0, 3.8, 0], 1.7, "steel")
    g.rod(g.knee + [0, -2.4, 3.0], g.knee + [0, -2.4, 3.0], 1.1, "lamp_red")
    g.rod(g.knee + [0, 2.4, 3.0], g.knee + [0, 2.4, 3.0], 1.1, "lamp_blue")
    g.lamp(g.sh + [4, 0, 4.4])
    return g.done()


def gaf(k):
    g = Leg(k, thigh=18.0, high=0.66)
    g.hinge("hazard_k", "rusty", 6, "war_gun2")
    # a boom of two rails with rungs between, one of them a mend
    for y in (-3.6, 3.6):
        g.rod(g.sh + [0, y, 0], g.knee + [0, y * 0.6, 0], 1.7, "war_gun2" if y < 0 else "rust2")
    for i, u in enumerate((0.25, 0.45, 0.65, 0.85)):
        q = lerp(g.sh, g.knee, u)
        g.rod(q - [0, 3.0, 0], q + [0, 3.0, 0], 1.2, "bare_metal" if i == 1 else "rusty")
    g.beam(g.sh, g.knee, (4.6, 3.8), 0.9, "red2", n=2.4, t0=0.5, t1=0.8)
    g.beam(g.sh, g.knee, 0.9, 1.0, "ivory", n=2.6, t0=0.52, t1=0.78)
    g.rod(g.knee, g.ankle, 1.9, "bare_metal")
    g.rod(g.knee, lerp(g.knee, g.ankle, 0.5 + 0.2 * g.s), 3.1, "war_gun2")
    for i in range(9):           # a chain slung from hip to ankle
        u = i / 8
        q = lerp(g.sh + [2, 4.6, -3], g.ankle + [0, 3.0, 2], u) - np.array([0, 0, 4.0 * np.sin(np.pi * u) * g.e])
        g.rod(q, q, 1.0, "steel2" if i % 2 else "rusty")
    g.rod(g.knee - [0, 4.8, 0], g.knee + [0, 4.8, 0], 2.9, "rusty")
    x, y, z, f = g.foot()
    for i, a in enumerate((0.0, 1.35, -1.35, np.pi)):       # the grapnel: four hooks biting down
        u = x * np.cos(a) + y * np.sin(a)
        v = np.abs(-x * np.sin(a) + y * np.cos(a))
        q = u / ((9.0 if i != 3 else 7.0) * f)
        top = 2.2 + 3.4 * np.sin(np.clip(q, 0, 1) * np.pi * 0.85)
        g.m.fill((q > 0) & (q < 0.86) & (v < 1.5) & (z > top - 2.6) & (z > 0) & (z < top), "war_gun2" if i % 2 else "rust2")
        g.m.fill((q > 0.7) & (q < 1.0) & (v < 1.2) & (z > 0) & (z < top), "ivory2")
    g.ball(g.ankle, 2.9, "rusty")
    g.lamp(g.knee + [0, 0, 3.8])
    return g.done()


STYLES = {"opt": opt, "war": war, "hlx": hlx, "atl": atl, "crv": crv, "umb": umb, "tid": tid, "hal": hal, "sec": sec, "gaf": gaf}


def main(only=()):
    for name, fn in STYLES.items():
        if not only or name in only:
            for k in range(FRAMES):
                fn(k).export("vx_gear_%s_%d" % (name, k), blend=False, preview=False)


if __name__ == "__main__":
    main(sys.argv[1:])
