"""Docking, launch and landing (voxel): the parts that move and the fire,
gas and dust they throw, as real 3D models played frame by frame. Drawn by
godot/src/art/landing_gear.gd (fire; the gear is gear_legs.py), godot/src/art/port_fx.gd
(fire, gas, dust), godot/src/stations/bay_door.gd (the space door) and
home_base.gd (the roof door). Run from the repo root:

    python3 art/voxel/pipeline/docking.py [plume hover thrust vent wash plasma door roof]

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
vx_bd_roof_0..9      the leaves of the roof door over a base's bay, part open to
                     open (roof_doors.py); vx_bd_roof_rim its frame.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
import voxlib as V  # noqa: E402
from roof_doors import leaves  # noqa: E402
from wreckage import fbm, paint_heat, points  # noqa: E402

FV = finer.V          # the doors: half-size blocks, sizes still in world voxels
PLUME_F, HOVER_F, VENT_F, WASH_F, PLASMA_F, ROOF_F = 6, 6, 8, 10, 6, 10
ROOF = (54, 72)      # the roof door's opening: half width, half length (home_base.gd ROOF_OPEN)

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
    """The door's frame in half-size blocks (export_cut: it is too wide for one sheet)."""
    m = FV.Model(176, 12, 90)     # y -6 (the bay) .. 6 (space)
    m.soft = False
    X, Y, Z = np.broadcast_arrays(*m._grid())
    for s in (-1, 1):
        a, b = sorted((s * 80, s * 88))
        c = s * 84
        m.box(a, -4, 0, b, 5, 90, "gunmetal")
        m.box(a + 1, -6, 0, b - 1, -4, 9.5, "gunmetal2")     # buttress foot
        m.box(a + 1.5, -6, 9.5, b - 1.5, -4, 10, "gunmetal2")
        m.box(a, -5, 0, b, -4, 74, "white")
        for z in (22, 43, 63):                                # joints in its plating
            m.box(a, -5, z, b, -4.5, z + 0.5, "gunmetal2")
        m.box(a + 1.5, -5, 11.5, b - 1.5, -4, 70.5, "steel2")
        m.box(a + 2, -5, 12, b - 2, -4, 70, "dark")          # the rack in its slot
        rack = (X >= a + 2) & (X < b - 2) & (Y > -5) & (Y < -4) & (Z >= 12) & (Z < 70)
        m.fill(rack & (Z % 2 < 1), "bare_metal")
        m.box(c - 0.5, -5, 12, c + 0.5, -4.5, 70, "gunmetal2")
        for z in (10, 68):
            m.box(a, -6, z, b, -4, z + 1.5, "orange")
            m.box(a, -5.5, z + 1.5, b, -4, z + 2, "orange2")
        for z in (32, 53):                                    # lock housings
            m.box(a, -6, z - 4, b, -4, z + 4, "gunmetal2")
            m.box(a + 1, -6, z - 3, b - 1, -5, z + 3, "steel2")
            m.box(a + 2.5, -6, z - 1.5, b - 2.5, -5.5, z + 1.5, "dark")
            for x in (a + 1.75, b - 1.75):
                for dz in (-2.25, 2.25):
                    m.dot(x, -5.75, z + dz, "bare_metal", 0.4)
        for x in (a + 2, b - 2):                              # bolts on the foot
            for z in (2, 7.5):
                m.dot(x, -5.75, z, "steel2", 0.5)
    # header: a deep machine box with vents and pipes
    m.box(-88, -4, DH, 88, 5, 90, "gunmetal")
    m.box(-88, -5, DH, 88, -4, 90, "white")
    m.box(-88, -6, DH + 1, 88, -4, DH + 1.5, "orange")
    m.box(-88, -5.5, DH + 1.5, 88, -4, DH + 2, "orange2")
    m.box(-88, -5, 89.5, 88, -3, 90, "steel2")
    for x in np.arange(-79, 80, 26):                          # a grille between two joints
        m.box(x - 0.25, -5, DH + 2, x + 0.25, -4.5, 89.5, "gunmetal2")
    vents = (np.abs(X) < 78) & (X % 26 < 14) & (Y > -5) & (Y < -4) & (Z >= DH + 3) & (Z < 89)
    m.fill(vents, "gunmetal2")
    m.fill(vents & (X % 26 > 0.5) & (X % 26 < 13.5) & (X % 1.5 < 1) & (Z >= DH + 3.5) & (Z < 88.5), "dark")
    for x in (-66.5, -40.5, -14.5, 11.5, 37.5, 63.5):
        m.box(x - 1.5, -6, DH + 2.5, x + 1.5, -5, DH + 5, "gunmetal2")
        m.box(x - 1, -6, DH + 3, x + 1, -5, DH + 4.5, "lamp_amber")
    m.box(-88, -3, 88, 88, 5, 90, "gunmetal2")
    m.cylinder((-88, 1, 89), 1.0, 176, "x", "steel2")         # two pipes along its roof
    m.cylinder((-88, 3.2, 89), 0.8, 176, "x", "steel2")
    # sill: striped, with the lock slots the low slat drops into
    sill = (np.abs(X) < 80) & (np.abs(Y) < 5) & (Z < 2)
    m.fill(sill, "hazard")
    m.fill(sill & (((X + Y) / 4) % 2 < 1), "hazard_k")
    m.fill(sill & (Y < -4.5) & (Z > 1.5), 0)                  # its worn edge
    m.fill((np.abs(X) < 80) & (np.abs(Y) < 0.5) & (Z > 1) & (Z < 2) & (X % 10 < 5), "dark")
    m.fill((np.abs(X) < 80) & (Y > 4) & (Y < 5) & (Z < 2), "teal_glow_dim")
    return m


def slat(i):
    """160 x 21, teeth underneath that sit in the slots of the one below.
    Together the four carry one big chevron and the lock seats. In half-size
    blocks (export_cut)."""
    m = FV.Model(160, 7, 25)      # z: 4 of tooth, then 21 of slat
    m.soft = False
    X, Y, Zm = np.broadcast_arrays(*m._grid())
    Z = Zm - 4
    body = (Z > 0) & (Z < 21) & (Y > -1.5)
    m.fill(body, "gunmetal")
    tooth = (Z <= 0) & (X % 10 < 5) & (np.abs(Y) < 1) & (np.abs(X) < 78)
    m.fill(tooth & ((Z > -3.5) | ((X % 10 > 0.5) & (X % 10 < 4.5))), "steel2")    # their tips chamfered
    m.fill(body & (Z >= 17) & (Z < 19) & (X % 10 < 5) & (Y < 1), "dark")
    # raised plates between ribs, bevelled by a darker foot
    cell = X % 20
    plate = (Z > 2) & (Z < 17) & (cell > 2) & (cell < 18) & (Y > -2.5) & (Y < -1.5)
    edge = np.minimum(np.minimum(Z - 2, 17 - Z), np.minimum(cell - 2, 18 - cell))
    m.fill(plate & ((edge > 0.5) | (Y > -2)), "steel")
    m.fill(plate & (Z < 3), "steel2")
    m.fill(plate & (Y < -2) & (np.abs(edge - 1.75) < 0.25), 0)                     # a pressed line round each
    for z in (4, 15):
        m.fill(plate & (Y < -2) & (np.hypot(np.minimum(cell, 20 - cell) - 4, Z - z) < 0.6), "bare_metal")
    rib = (Z > 0) & (Z < 21) & ((cell < 1) | (cell > 19)) & (Y > -3.5) & (Y < -1.5)
    m.fill(rib, "steel2")
    m.fill(rib & (Y < -3) & (np.minimum(cell, 20 - cell) > 0.5), 0)
    m.fill(rib & (Z % 6 > 2) & (Z % 6 < 3), "bare_metal")                         # bolts
    m.fill(body & (Y < 0.5) & (Z >= 19), "steel")
    m.fill(body & (Y < -1) & (Z >= 20.5), 0)
    # the chevron: two bands meeting in the middle, across all four slats
    h = Z + 21 * i
    front = (Y > -3.5) & (Y < -1.4) & (Z > 0) & (Z < 19) & (m.g != 0)
    band = np.abs(h - (14 + np.abs(X) * 0.72))
    m.fill(front & (band < 8), "orange")
    m.fill(front & (band >= 8) & (band < 9.5), "orange2")
    if i == 0:
        low = (Y > -3.5) & (Z > 0) & (Z < 5) & (Y < -1.4) & (m.g != 0)
        m.fill(low, "hazard")
        m.fill(low & (((X + Z) / 4) % 2 < 1), "hazard_k")
        for x in range(-70, 71, 20):
            m.box(x - 1.5, -3, 8, x + 1.5, -2, 11, "gunmetal")     # hidden by the sill till it rises
            m.box(x - 1, -3.5, 8.5, x + 1, -2, 10.5, "lamp_red")
    for s in (-1, 1):                                         # lock seats
        if i in (1, 2):
            m.box(min(s * 72, s * 80), -3.5, 4, max(s * 72, s * 80), -1, 14, "gunmetal2")
            m.box(min(s * 73, s * 80), -3.5, 5, max(s * 73, s * 80), -3, 13, "steel2")
            m.box(min(s * 74, s * 80), -3.5, 7, max(s * 74, s * 80), -1.5, 11, "dark")
    m.extra["base"] = -8
    return m


def bolt():
    m = FV.Model(10, 7, 7)
    m.soft = False
    m.cylinder((-5, 0, 3.5), 2.9, 10, "x", "bare_metal")
    m.cylinder((4.5, 0, 3.5), 2.9, 1, "x", 0)                 # a chamfered end
    m.cylinder((4.5, 0, 3.5), 2.3, 0.5, "x", "bare_metal")
    m.cylinder((-3, 0, 3.5), 3.4, 3, "x", "hazard")
    m.cylinder((-2, 0, 3.5), 3.4, 1, "x", "hazard_k")
    return m


def cog(k):
    m = V.Model(40, 8, 40)
    p = points(m) / 2 - np.array([0, 0, 10])
    r = np.hypot(p[..., 0], p[..., 2])
    a = np.arctan2(p[..., 2], p[..., 0]) + 2 * np.pi / 10 * k / 4
    tooth = np.cos(a * 10) > 0
    m.fill((r < 7.4) | ((r < 9.6) & tooth), "steel2")
    m.fill((r < 6.2) & (r > 3.4) & (p[..., 1] < -1), "gunmetal2")
    m.fill((r < 6.2) & (p[..., 1] < -1) & (np.cos(a * 5) > 0.72), "bare_metal")
    m.fill((r < 2.6), "orange")
    m.fill((r > 7.4) & (p[..., 1] < -1) & (m.g != 0), "bare_metal")
    m.extra["fine"] = 0.3
    return m


def beacon(k):
    m = V.Model(28, 28, 32)
    p = points(m) / 2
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
    m.extra["fine"] = 0.35
    return m


def lamp():
    m = FV.Model(8, 6, 4)
    m.soft = False
    m.block(-4, -3, 0, 4, 3, 1.5, "gunmetal2", r=1)
    m.block(-3, -2, 1.5, 3, 2, 2, "steel2", r=0.5)
    m.block(-2, -1, 2, 2, 1, 3, "lamp_amber", r=0.5)
    return m


def roof(k):
    """The two leaves of the rectangular door over a base's bay, which slide
    back under their frame (roof_rim). It starts part open, so you see what
    comes up."""
    hw, hh = ROOF
    m = FV.Model(2 * hw + 4, 2 * hh + 4, 3)
    m.soft = False
    x, y, z = np.broadcast_arrays(*m._grid())
    f = 0.2 + 0.8 * smooth(0, 1, k / (ROOF_F - 1))
    q, paint = leaves(x, y, hw + 1, hh + 1, f)
    m.fill(q & (z < 2.5), "white2")
    role = {"alt": "white", "seam": "gunmetal", "trim": "orange"}
    for mask, r in paint:
        m.fill(mask & (z < 2.5), role.get(r, r))
    seam = paint[2][0] & (m.g == M["gunmetal"])               # the plates stand proud of their seams
    m.fill(seam & (z > 2) & (z < 2.5), 0)
    m.extra["base"] = 2                                       # its lowest slice is a voxel up
    return m


def roof_rim():
    """That door's frame, which stays put while the leaves move."""
    hw, hh = ROOF
    m = FV.Model(2 * hw + 24, 2 * hh + 24, 9)
    m.soft = False
    x, y, z = np.broadcast_arrays(*m._grid())
    out = np.maximum(np.abs(x) - hw, np.abs(y) - hh)          # out from the opening
    diag = np.abs(x) - hw + np.abs(y) - hh
    rim = (out > 0) & (out < 11) & (diag < 17)                # the frame's corners are cut off
    lip = np.minimum(11 - out, (17 - diag) * 0.7)
    m.fill(rim & (z < 7.5), "gunmetal")
    m.fill(rim & (z > 7) & (z < 7.5) & (lip > 0.5), "steel2")
    m.fill(rim & (z > 7) & (z < 7.5) & (lip < 0.5), 0)        # a rolled edge
    m.fill(rim & (z > 7.5) & (z < 8) & (out > 2) & (out < 4), "orange2")
    m.fill(rim & (z > 7) & (z < 7.5) & (np.abs(out - 5) < 0.25), "gunmetal")
    along = np.where(np.abs(x) - hw > np.abs(y) - hh, y, x)
    b = np.floor((along + 300) / 9)
    c = (along + 300) % 9 - 4.5
    top = rim & (z > 7) & (z < 7.5)
    m.fill(top & (np.abs(c) > 4.25) & (out > 5), "gunmetal")  # joints between its plates
    m.fill(rim & (out > 9) & (b % 2 == 0) & (z < 8) & (m.g != 0), "gunmetal2")
    lit = rim & (b % 4 == 0) & (np.abs(c) < 4) & (out > 5.5) & (out < 8.5)
    m.fill(lit & (z > 7) & (z < 8), "gunmetal2")              # lamps in their sockets
    m.fill(lit & (np.abs(c) < 3.5) & (out > 6) & (out < 8) & (z > 7.5) & (z < 8), "lamp_amber")
    m.fill(top & (b % 4 != 0) & (np.hypot(np.abs(c) - 3, out - 7) < 0.7), "gunmetal")   # bolts between them
    return m


MAKE = [("vx_fx_plume_%d", plume, PLUME_F),
        ("vx_fx_hover_%d", hover, HOVER_F), ("vx_fx_thrust_%d", lambda k: hover(k, False), HOVER_F), ("vx_fx_vent_%d", vent, VENT_F), ("vx_fx_wash_%d", wash, WASH_F),
        ("vx_fx_plasma_%d", plasma, PLASMA_F), ("vx_bd_slat_%d", slat, 4), ("vx_bd_gear_%d", cog, 4),
        ("vx_bd_beacon_%d", beacon, 9), ("vx_bd_roof_%d", roof, ROOF_F)]


def put(m, name):
    """The space door's wide pieces are cut to fit a texture."""
    if name.endswith("_frame"):                               # the sill, two pillars and the header
        return finer.export_cut(m, name, boxes=[(-81, 81, None, None, None, 2), (None, -80, None, None, None, DH + 1),
                                                (80, None, None, None, None, DH + 1), (None, None, None, None, DH, None)])
    if "_slat_" in name:
        return finer.export_cut(m, name)
    return m.export(name, blend=False, preview=False)


def main(only=()):
    for name, fn, n in MAKE:
        kind = "door" if name in ("vx_bd_slat_%d", "vx_bd_gear_%d", "vx_bd_beacon_%d") else name.split("_")[2]
        if not only or kind in only:
            for k in range(n):
                put(fn(k), name % k)
    if not only or "door" in only:
        for name, m in (("vx_bd_frame", frame()), ("vx_bd_bolt", bolt()), ("vx_bd_lamp", lamp())):
            put(m, name)
    if not only or "roof" in only:
        put(roof_rim(), "vx_bd_roof_rim")


if __name__ == "__main__":
    main(sys.argv[1:])
