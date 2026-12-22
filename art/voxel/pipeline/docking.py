"""Docking, launch and landing (voxel): the parts that move and the fire,
gas and dust they throw, as real 3D models played frame by frame. Drawn by
godot/src/art/landing_gear.gd (legs and clamps), godot/src/art/port_fx.gd
(fire, gas, dust), godot/src/stations/bay_door.gd (the space door) and
home_base.gd (the roof iris). Run from the repo root:

    python3 art/voxel/pipeline/docking.py [leg clamp plume hover thrust vent wash plasma door iris]

vx_gear_leg_0..11    one landing leg, reaching out along +x from the hull's
                     flank: 0 folded, 7 down and hanging, 8..11 taking the
                     ship's weight (its shoulder sinks by GEAR_SINK).
vx_gear_clamp_0..5   the deck clamp that rises and shuts on a leg's foot.
vx_fx_plume_0..5     a main engine's burn, along -x, with shock diamonds.
vx_fx_hover_0..5     a hover jet pointing down, splashing out at its foot.
vx_fx_thrust_0..5       the same with no ground under it.
vx_fx_vent_0..7      a burst of cold gas along +x (thrusters, door seals).
vx_fx_wash_0..9      dust or vapour rolling out over the ground (tinted).
vx_fx_plasma_0..5    the burning shell round a nose on entry, open behind.
vx_bd_frame          the space door's frame, deep pillars with a gear rack.
vx_bd_slat_0..3      its four slats, low to high, that lock tooth in slot.
vx_bd_bolt           a lock pin; vx_bd_gear_0..3 a pillar's drive cog;
vx_bd_beacon_0..8    the turning beacon (8: off); vx_bd_lamp a lit sill lamp.
vx_bd_iris_0..9      the roof iris over a base's bay, part open to open.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from wreckage import fbm, paint_heat, points  # noqa: E402

LEG_F, LEG_DOWN = 12, 8          # frames; the first 8 unfold it
GEAR_SINK = 8                    # fine voxels the hull sinks onto its legs
CLAMP_F, PLUME_F, HOVER_F, VENT_F, WASH_F, PLASMA_F, IRIS_F = 6, 6, 6, 8, 10, 6, 10

JET = ["jet_dark", "jet_deep", "jet_blue", "jet_pale", "jet_white"]
JET_STEPS = [-9, 0.2, 0.42, 0.64, 0.84, 9]


def paint_jet(m, solid, heat):
    for i, name in enumerate(JET):
        m.fill(solid & (heat >= JET_STEPS[i]) & (heat < JET_STEPS[i + 1]), name)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rod(m, a, b, r, mat, wide=1.0):
    """A round bar from a to b; wide stretches it across y."""
    p = points(m)
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    t = np.clip(((p - a) @ d) / max(d @ d, 1e-6), 0, 1)
    q = p - (a + t[..., None] * d)
    q[..., 1] /= wide
    m.fill(np.linalg.norm(q, axis=-1) <= r, mat)


# ------------------------------------------------------------- the ship

def leg(k):
    t = min(1.0, k / (LEG_DOWN - 1))
    s = max(0.0, (k - LEG_DOWN + 1) / (LEG_F - LEG_DOWN))
    m = V.Model(56, 18, 44)
    # shoulder, knee, ankle: folded they lie up against the flank
    sh = np.array([-18.0, 0, 16.0 + GEAR_SINK * (1 - s)])
    up = np.interp(t, [0, 0.55, 1], [1.75, 1.0, 0.42]) - 0.30 * s
    knee = sh + 17.0 * np.array([np.cos(up), 0, np.sin(up)])
    foot = np.array([19.0 + 1.5 * s, 0, 4.0])
    fold = sh + np.array([4.0, 0, 3.0])
    e = smooth(0.15, 1.0, t)
    ankle = fold * (1 - e) + foot * e + np.array([9.0, 0, 2.0]) * np.sin(np.pi * e) * 0.7
    # hinge housing on the hull
    m.box(-24, -6, sh[2] - 4, -15, 6, sh[2] + 4, "gunmetal")
    m.box(-22, -7, sh[2] - 2, -17, 7, sh[2] + 2, "steel2")
    m.box(-24, -6, sh[2] + 3, -15, 6, sh[2] + 4, "steel2")
    m.box(-21, -6, sh[2] + 3, -19, 6, sh[2] + 4, "orange2")
    # the piston under the arm, bright where it slides
    mid = sh + (knee - sh) * 0.72
    rod(m, sh + [2, 0, -4], mid + [0, 0, -2], 1.3, "bare_metal")
    rod(m, sh + [2, 0, -4], sh * 0.45 + mid * 0.55 + [1, 0, -3], 2.0, "gunmetal2")
    # upper arm: armoured, in the ship's paint
    rod(m, sh, knee, 3.1, "steel2", 1.35)
    rod(m, sh + (knee - sh) * 0.22 + [0, 0, 1.4], sh + (knee - sh) * 0.8 + [0, 0, 1.4], 2.6, "steel", 1.4)
    rod(m, sh + (knee - sh) * 0.42 + [0, 0, 1.6], sh + (knee - sh) * 0.6 + [0, 0, 1.6], 2.7, "orange", 1.4)
    # shin: a sleeve over a polished strut that shortens under load
    rod(m, knee, ankle, 1.7, "bare_metal")
    rod(m, knee, knee + (ankle - knee) * (0.55 + 0.2 * s), 2.6, "gunmetal")
    ring = knee + (ankle - knee) * (0.5 + 0.2 * s)
    rod(m, ring, ring + (ankle - knee) * 0.05, 3.1, "hazard")
    m.ellipsoid(knee, (3.6, 4.6, 3.6), "steel")
    m.ellipsoid(knee, (2.0, 5.4, 2.0), "hazard_k")
    # foot: a disc that stays flat, folding small against the leg
    p = points(m)
    r = np.hypot(p[..., 0] - ankle[0], p[..., 1])
    dz = p[..., 2] - ankle[2]
    big = 4.0 + 4.2 * e
    m.fill((r < big) & (dz > -4.0) & (dz < -2.0), "gunmetal2")
    m.fill((r < big - 1.2) & (dz > -3.0) & (dz < -0.9), "steel2")
    a = np.arctan2(p[..., 1], p[..., 0] - ankle[0])
    m.fill((r < big) & (r > big - 1.6) & (dz > -3.0) & (dz < -1.9), "hazard")
    m.fill((r < big) & (r > big - 1.6) & (dz > -3.0) & (dz < -1.9) & (np.floor((a + 3.1416) / 0.393) % 2 < 1), "hazard_k")
    m.ellipsoid(ankle, (2.6, 2.6, 2.2), "steel")
    # working light at the knee: amber while it moves, green with weight on it
    q = knee + [1.5, 0, 3.6]
    rod(m, q, q, 1.1, "lamp_green" if s >= 0.99 else "lamp_amber")
    m.extra.update({"fine": 0.5, "sink": GEAR_SINK, "foot": [round(foot[0], 1), round(foot[2], 1)], "shoulder": [-18, 16]})
    return m


def clamp(k):
    """Two jaws out of a round floor plate, shut over a foot 16 across."""
    t = k / (CLAMP_F - 1)
    m = V.Model(36, 36, 12)
    p = points(m)
    r = np.hypot(p[..., 0], p[..., 1])
    flat = (r < 16.5) & (p[..., 2] < 1) & (k == 0)      # the jaws are drawn over the foot, the plate under it
    m.fill(flat, "gunmetal2")
    m.fill(flat & (r > 14.5), "hazard")
    a = np.arctan2(p[..., 1], p[..., 0])
    m.fill(flat & (r > 14.5) & (np.floor((a + 3.1416) / 0.3927) % 2 < 1), "hazard_k")
    m.fill(flat & (r < 5), "dark")
    if t > 0:
        rise = 8.0 * smooth(0, 0.5, t)
        gap = 15.5 - 5.0 * smooth(0.45, 1.0, t)
        z = p[..., 2]
        side = np.abs(p[..., 1])
        jaw = (r > gap - 4.5) & (r < gap) & (side > 4.5) & (z < rise)
        m.fill(jaw, "steel2")
        m.fill(jaw & (z > rise - 1.5), "orange")
        m.fill(jaw & (z > rise - 3) & (z <= rise - 1.5), "gunmetal")
        lip = (r > gap - 7.0) & (r <= gap - 4.5) & (side > 5.5) & (z < rise) & (z > rise - 2)
        if t > 0.45:
            m.fill(lip, "steel")
        for s in (-1, 1):
            q = [0, s * (gap - 2.2), rise]
            rod(m, q, q, 1.3, "cyan" if t >= 1 else "lamp_amber")
    m.extra["fine"] = 0.5
    return m


# ------------------------------------------------------ fire, gas, dust

def plume(k):
    n, w = 84, 22
    m = V.Model(n, w, w)
    p = points(m) - np.array([n / 2 - 1, 0, w / 2])
    x = -p[..., 0]                       # back from the nozzle
    r = np.hypot(p[..., 1], p[..., 2])
    L = 70 + 7 * np.sin(2 * np.pi * k / PLUME_F)
    u = x / L
    # shock diamonds: the core pinches and swells as it goes
    beat = 0.5 + 0.5 * np.cos(2 * np.pi * (u * 4.2 - k / PLUME_F * 0.35))
    turb = fbm(np.stack([x / 5.0 - 9.0 * k / PLUME_F + 40, p[..., 1] / 3.2 + 20, p[..., 2] / 3.2 + 20 + k], -1), 51, 2)
    wide = (6.2 * np.clip(1 - u, 0, 1) ** 0.55 + 1.2) * (0.72 + 0.28 * beat) * (0.62 + 0.75 * turb)
    solid = (x > 0) & (u < 1) & (r < wide) & (turb > 0.16 + 0.5 * np.clip(u - 0.45, 0, 1))
    heat = 1.12 - 0.85 * u - 0.55 * r / np.maximum(wide, 0.1) + 0.32 * (beat - 0.5) + 0.35 * (turb - 0.5)
    paint_jet(m, solid, heat)
    m.extra["fine"] = 0.5
    m.anchor("nozzle", n / 2 - 1, 0)
    return m


def hover(k, splash=True):
    n, h = (46 if splash else 18), 34
    m = V.Model(n, n, h)
    p = points(m)
    z = p[..., 2]
    u = 1 - z / h                        # down from the nozzle
    r = np.hypot(p[..., 0], p[..., 1])
    a = np.arctan2(p[..., 1], p[..., 0])
    ph = 2 * np.pi * k / HOVER_F
    turb = fbm(np.stack([p[..., 0] / 3.4 + 20, p[..., 1] / 3.4 + 20, z / 5.0 + 9.0 * k / HOVER_F + 30], -1), 61, 2)
    beat = 0.5 + 0.5 * np.cos(2 * np.pi * (u * 2.6) - ph)
    wide = (3.4 + (1.8 * u if splash else 1.2 * u - 4.2 * u ** 3)) * (0.75 + 0.25 * beat) * (0.62 + 0.75 * turb)
    solid = r < wide
    heat = 1.05 - 0.4 * u - 0.5 * r / np.maximum(wide, 0.1) + 0.3 * (beat - 0.5) + 0.3 * (turb - 0.5)
    paint_jet(m, solid, heat)
    # where it strikes the deck: tongues licking outward
    lick = 13 + 7 * np.sin(a * 5 + ph) * np.cos(a * 3 - ph) + 5 * (turb - 0.5)
    low = splash & (z < 1.0 + 3.2 * np.clip(1 - r / 20, 0, 1)) & (r < lick) & (turb > 0.3 + 0.25 * r / 20) & (r > 2)
    paint_jet(m, low & (m.g == 0), 0.85 - 0.75 * r / 20 + 0.3 * (turb - 0.5))
    m.extra["fine"] = 0.5
    return m


def vent(k):
    u = k / (VENT_F - 1)
    n, w = 60, 30
    m = V.Model(n, w, w)
    p = points(m) + np.array([n / 2 - 1, 0, -w / 2])
    x = p[..., 0]
    r = np.hypot(p[..., 1], p[..., 2])
    head = 56 * (1 - (1 - min(1, u * 1.2 + 0.15)) ** 2.2)
    tail = 44 * max(0.0, u - 0.4) / 0.6
    puff = fbm(np.stack([x / 6.0 - 5 * u + 40, p[..., 1] / 5.0 + 20, p[..., 2] / 5.0 + 20], -1), 71)
    wide = (1.4 + x * 0.235) * (0.45 + 1.1 * puff)
    solid = (x > tail) & (x < head * (0.7 + 0.42 * puff) - r * 0.35) & (r < wide) & (puff > 0.2 + 0.42 * u + 0.12 * x / 56)
    m.fill(solid, "vapour")
    m.fill(solid & ((puff < 0.42 + 0.2 * u) | (p[..., 2] < -wide * 0.3)), "vapour2")
    m.extra["fine"] = 0.5
    return m


PUFFS = 64


def wash(k):
    """Round puffs tumbling outward along the ground, big ones behind small
    fast ones, that swell and then break up."""
    u = k / (WASH_F - 1)
    n, h = 168, 26
    m = V.Model(n, n, h)
    p = points(m)
    out = 1 - (1 - u) ** 1.9
    rough = fbm(p / 4.2 + 40 - np.array([0, 0, 5.0 * u]), 83)
    holes = fbm(p / 5.5 + 70 + np.array([0, 0, 3.0 * u]), 87, 2)
    rng = np.random.default_rng(29)
    solid = np.zeros(p.shape[:3], bool)
    shade = np.zeros(p.shape[:3])
    for i in range(PUFFS):
        a = 2 * np.pi * (i + rng.uniform(-0.4, 0.4)) / PUFFS * 5       # five turns: spread in depth
        far = rng.uniform(0.35, 1.0)
        size = rng.uniform(5.5, 11.5) * (1.25 - 0.55 * far)
        life = min(1.0, 0.45 + u * 2.4) * (1 - 0.72 * max(0.0, u - 0.35) / 0.65)
        s = size * life
        dist = 10 + (n / 2 - 22) * far * (0.2 + 0.8 * out)
        c = np.array([np.cos(a) * dist, np.sin(a) * dist, s * 0.55 + rng.uniform(0, 5) * u])
        lo = np.maximum((c + [n / 2, n / 2, 0] - s * 1.5).astype(int), 0)
        hi = (c + [n / 2, n / 2, 0] + s * 1.5).astype(int) + 1
        w = tuple(slice(lo[q], hi[q]) for q in range(3))
        d = np.linalg.norm(p[w] - c, axis=-1)
        ball = (d < s * (0.62 + 0.7 * rough[w])) & (holes[w] > 0.12 + 0.36 * u)
        solid[w] |= ball
        shade[w] = np.where(ball, np.maximum(shade[w], (p[w][..., 2] - c[2]) / max(s, 1) + 0.9 * (rough[w] - 0.5)), shade[w])
    m.fill(solid, "vapour")                  # tinted by the scene
    m.fill(solid & (shade < 0.12), "vapour2")
    m.extra["fine"] = 0.68
    return m


def plasma(k):
    n, w = 96, 60
    m = V.Model(n, w, w)
    p = points(m) - np.array([14.0, 0, w / 2])
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    r = np.hypot(y, z)
    ph = k / PLASMA_F
    a = np.arctan2(z, y)
    nose = 30.0                              # a bowl standing off the nose
    u = (nose - x) / 90.0                    # back from its tip
    shell = 23.0 * np.clip(1 - (1 - np.clip(u * 2.1, 0, 1)) ** 2, 0, 1) ** 0.55
    flow = np.stack([x / 19.0 + 6.0 * ph + 40, np.cos(a) * 5.5 + 20, np.sin(a) * 5.5 + 20], -1)
    turb = fbm(flow, 91)
    thick = 4.5 * np.clip(1 - 2.6 * u, 0, 1) + 1.6
    d = r - shell * (0.86 + 0.28 * turb)
    hold = 0.12 + 0.62 * np.clip(u * 1.7, 0, 1) ** 0.7    # tears into tongues as it streams back
    solid = (u > 0) & (u < 1) & (np.abs(d) < thick) & (turb > hold)
    solid |= (u > 0) & (u < 0.06) & (r < shell)
    heat = 1.12 - 1.75 * u + 0.9 * (turb - 0.5) - 0.05 * np.abs(d)
    paint_heat(m, solid, np.maximum(heat, 0.17))
    m.anchor("nose", 14.0 + nose - 9, 0)
    m.extra["fine"] = 0.75
    return m


# ------------------------------------------------------- the space door

M = V.M
DW, DH = 80, 85                   # the opening: half width, top (bay_door.gd OPENING)


def frame():
    m = V.Model(176, 12, 90)      # y -6 (the bay) .. 6 (space); taller overruns a texture
    X = np.floor(points(m)[..., 0])
    Z = np.floor(points(m)[..., 2])
    Y = points(m)[..., 1]
    for s in (-1, 1):
        a, b = sorted((s * 80, s * 88))
        m.box(a, -4, 0, b, 5, 90, "gunmetal")
        m.box(a + 1, -6, 0, b - 1, -4, 10, "gunmetal2")      # buttress foot
        m.box(a, -5, 0, b, -4, 74, "white")
        m.box(a + 2, -5, 12, b - 2, -4, 70, "dark")          # the rack in its slot
        inside = (X >= a + 2) & (X < b - 2) & (Y > -5) & (Y < -4) & (Z >= 12) & (Z < 70)
        m.fill(inside & (Z % 3 == 0), "bare_metal")
        m.box(a, -6, 10, b, -4, 12, "orange")
        m.box(a, -6, 68, b, -4, 70, "orange")
        for z in (32, 53):                                    # lock housings
            m.box(a, -6, z - 4, b, -4, z + 4, "gunmetal2")
            m.box(a + 1, -6, z - 3, b - 1, -5, z + 3, "steel2")
    # header: a deep machine box with vents and pipes
    m.box(-88, -4, DH, 88, 5, 90, "gunmetal")
    m.box(-88, -5, DH, 88, -4, 90, "white")
    m.box(-88, -6, DH + 1, 88, -4, DH + 2, "orange")
    m.box(-88, -5, 89, 88, -3, 90, "steel2")
    vents = (np.abs(X) < 78) & (X % 26 < 14) & (Y > -5) & (Y < -4) & (Z >= DH + 4) & (Z < 89)
    m.fill(vents, "gunmetal2")
    m.fill(vents & (X % 2 == 0), "dark")
    for x in (-66.5, -40.5, -14.5, 11.5, 37.5, 63.5):
        m.box(x - 1, -6, DH + 3, x + 1, -5, DH + 5, "lamp_amber")
    # sill: striped, with the lock slots the low slat drops into
    sill = (np.abs(X) < 80) & (Y > -5) & (Y < 5) & (Z < 2)
    m.fill(sill, "hazard")
    m.fill(sill & (np.floor((X + Y) / 4) % 2 < 1), "hazard_k")
    m.fill((np.abs(X) < 80) & (np.abs(Y) < 1) & (Z == 1) & (X % 10 < 5), "dark")
    m.fill((np.abs(X) < 80) & (Y > 4) & (Y < 5) & (Z < 2), "teal_glow_dim")
    return m


def slat(i):
    """160 x 21, teeth underneath that sit in the slots of the one below.
    Together the four carry one big chevron and the lock seats."""
    m = V.Model(160, 7, 25)       # z: 4 of tooth, then 21 of slat
    p = points(m)
    X, Y, Z = np.floor(p[..., 0]), p[..., 1], p[..., 2] - 4
    zi = np.floor(Z)
    body = (Z > 0) & (Z < 21) & (Y > -1.5)
    m.fill(body, "gunmetal")
    tooth = (Z <= 0) & (X % 10 < 5) & (np.abs(Y) < 1) & (np.abs(X + 0.5) < 78)
    m.fill(tooth, "steel2")
    m.fill((zi >= 17) & (X % 10 < 5) & (Y < 1) & (Y > -1.5) & body & (zi < 19), "dark")
    # raised plates between ribs, bevelled by a darker foot
    cell = X % 20
    plate = body & (Y < 0.5)
    m.fill((Z > 2) & (Z < 17) & (cell >= 2) & (cell < 18) & (Y > -2.5) & (Y < -1.5), "steel")
    m.fill((Z > 2) & (Z < 4) & (cell >= 2) & (cell < 18) & (Y > -2.5) & (Y < -1.5), "steel2")
    rib = (Z > 0) & (Z < 21) & ((cell < 1) | (cell >= 19)) & (Y > -3.5) & (Y < -1.5)
    m.fill(rib, "steel2")
    m.fill(rib & (zi % 6 == 2), "bare_metal")                 # bolts
    m.fill(plate & (zi >= 19), "steel")
    # the chevron: two bands meeting in the middle, across all four slats
    h = Z + 21 * i
    face = (Y > -3.5) & (Y < -1.4) & (Z > 0) & (Z < 19) & (m.g != 0)
    band = np.abs(h - (14 + np.abs(p[..., 0]) * 0.72))
    m.fill(face & (band < 8), "orange")
    m.fill(face & (band >= 8) & (band < 10), "orange2")
    if i == 0:
        low = (Y > -3.5) & (Z > 0) & (Z < 5) & (Y < -1.4) & (m.g != 0)
        m.fill(low, "hazard")
        m.fill(low & (np.floor((X + Z) / 4) % 2 < 1), "hazard_k")
        for x in range(-70, 71, 20):
            m.box(x - 1, -3.5, 10, x + 1, -2, 12, "lamp_red")
    for s in (-1, 1):                                         # lock seats
        if i in (1, 2):
            m.box(min(s * 72, s * 80), -3.5, 4, max(s * 72, s * 80), -1, 14, "gunmetal2")
            m.box(min(s * 74, s * 80), -3.5, 7, max(s * 74, s * 80), -1.5, 11, "dark")
    m.extra["base"] = -4
    return m


def bolt():
    m = V.Model(10, 7, 7)
    m.cylinder((-5, 0, 3.5), 3.0, 10, "x", "bare_metal")
    m.cylinder((-3, 0, 3.5), 3.4, 3, "x", "hazard")
    return m


def cog(k):
    m = V.Model(20, 4, 20)
    p = points(m) - np.array([0, 0, 10])
    r = np.hypot(p[..., 0], p[..., 2])
    a = np.arctan2(p[..., 2], p[..., 0]) + 2 * np.pi / 10 * k / 4
    tooth = np.cos(a * 10) > 0
    m.fill((r < 7.4) | ((r < 9.6) & tooth), "steel2")
    m.fill((r < 6.2) & (r > 3.4) & (p[..., 1] < -1), "gunmetal2")
    m.fill((r < 6.2) & (p[..., 1] < -1) & (np.cos(a * 5) > 0.72), "bare_metal")
    m.fill((r < 2.6), "orange")
    m.fill((r > 7.4) & (p[..., 1] < -1) & (m.g != 0), "bare_metal")
    m.extra["fine"] = 0.6
    return m


def beacon(k):
    m = V.Model(14, 14, 16)
    p = points(m)
    r = np.hypot(p[..., 0], p[..., 1])
    z = p[..., 2]
    m.fill((r < 6.5) & (z < 3), "gunmetal2")
    a = np.arctan2(p[..., 1], p[..., 0])
    turn = np.cos(a - 2 * np.pi * k / 8)
    dome = (r / 5.4) ** 2 + (np.clip(z - 8, 0, 99) / 6.5) ** 2 < 1
    dome &= z >= 3
    m.fill(dome, "ochre2")
    if k < 8:                     # the ninth is dark
        m.fill(dome & (turn > 0.1), "window_dim")
        m.fill(dome & (turn > 0.55), "lamp_amber")
    for c in range(4):
        q = c * np.pi / 2 + 0.785
        m.fill((np.abs(p[..., 0] - 6 * np.cos(q)) < 0.8) & (np.abs(p[..., 1] - 6 * np.sin(q)) < 0.8) & (z < 11), "gunmetal")
    m.extra["fine"] = 0.7
    return m


def lamp():
    m = V.Model(8, 6, 4)
    m.box(-4, -3, 0, 4, 3, 2, "gunmetal2")
    m.box(-2, -1, 2, 2, 1, 3, "lamp_amber")
    return m


def iris(k):
    """Ten blades round a hole, each lying over the next; they swing back
    into the rim as it opens."""
    n = 132
    m = V.Model(n, n, 9)
    p = points(m)
    x, y = p[..., 0], p[..., 1]
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    t = k / (IRIS_F - 1)
    hole = 16 + 38 * smooth(0, 1, t)
    turn = 0.9 * t
    N = 10
    # each blade's inner edge is a straight line at `hole` from the middle
    d = np.stack([x * np.cos(turn + i * 2 * np.pi / N) + y * np.sin(turn + i * 2 * np.pi / N) for i in range(N)], -1)
    solid = (d.max(-1) > hole) & (r < 58)
    # the blade you see is the one whose swept sector you are in
    sweep = a - turn - 0.9 * np.log(np.maximum(r, 1) / 58.0)
    f = (sweep / (2 * np.pi / N)) % 1.0
    who = np.floor(sweep / (2 * np.pi / N)).astype(int) % N
    z = p[..., 2]
    top = 3 + 2.6 * f                                         # it slopes under its neighbour
    blade = solid & (z > 1.5) & (z < top)
    m.fill(blade, "white2")
    m.fill(blade & (who % 2 == 0), "white")
    m.fill(blade & ((f < 0.07) | (f > 0.93)), "gunmetal")
    m.fill(blade & (f > 0.42) & (f < 0.56) & (r > 34), "orange")
    m.fill(blade & (d.max(-1) < hole + 3), "hazard")
    m.fill(blade & (d.max(-1) < hole + 3) & (np.floor((a + 3.1416) * r / 5) % 2 < 1), "hazard_k")
    rim = (r > 56) & (r < 65)
    m.fill(rim & (z < 8), "gunmetal")
    m.fill(rim & (z >= 7) & (z < 8), "steel2")
    m.fill((r > 58) & (r < 60) & (z < 9), "orange2")
    b = np.floor((a + 3.1416) / (2 * np.pi / 40))
    m.fill((r > 62) & (r < 64) & (z >= 7) & (z < 9) & (b % 4 == 0), "lamp_amber")
    m.fill((r > 63.5) & (r < 65) & (z < 8) & (b % 2 == 0), "gunmetal2")
    return m


MAKE = [("vx_gear_leg_%d", leg, LEG_F), ("vx_gear_clamp_%d", clamp, CLAMP_F), ("vx_fx_plume_%d", plume, PLUME_F),
        ("vx_fx_hover_%d", hover, HOVER_F), ("vx_fx_thrust_%d", lambda k: hover(k, False), HOVER_F), ("vx_fx_vent_%d", vent, VENT_F), ("vx_fx_wash_%d", wash, WASH_F),
        ("vx_fx_plasma_%d", plasma, PLASMA_F), ("vx_bd_slat_%d", slat, 4), ("vx_bd_gear_%d", cog, 4),
        ("vx_bd_beacon_%d", beacon, 9), ("vx_bd_iris_%d", iris, IRIS_F)]


def main(only=()):
    for name, fn, n in MAKE:
        kind = "door" if name in ("vx_bd_slat_%d", "vx_bd_gear_%d", "vx_bd_beacon_%d") else name.split("_")[2]
        if not only or kind in only:
            for k in range(n):
                fn(k).export(name % k, blend=False, preview=False)
    if not only or "door" in only:
        for name, m in (("vx_bd_frame", frame()), ("vx_bd_bolt", bolt()), ("vx_bd_lamp", lamp())):
            m.export(name, blend=False, preview=False)


if __name__ == "__main__":
    main(sys.argv[1:])
