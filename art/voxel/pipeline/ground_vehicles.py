"""Ground vehicles in fine voxels: the rover your L hull carries down to a
planet site.

Run from the repo root:
    python3 art/voxel/pipeline/ground_vehicles.py [names or name starts...]

The Burro (Rustbanner Works): a six-wheel buggy, an open seat between a
windscreen and a roll bar, an ore hopper behind and a folding mining arm in
front. Faces +x. Same scale as the characters, so a person fits the seat.
Put together piece by piece in godot/src/planets/rover.gd, so the wheels turn,
steer and ride the bumps on their own:

  vx_veh_rover           the whole thing standing still (shops, pictures)
  vx_veh_rover_body      without its wheels and arm
  vx_veh_rover_body_1..3 the same with the hopper a third fuller each time
  vx_veh_rover_wheel_k   a port wheel under its mudguard, k sixths of a spoke
                         round (turn it half way round for starboard)
  vx_veh_rover_arm_k     the arm: 0 folded, 1, 2 reaching out, 3..6 cutting
  vx_veh_rover_wreck     burnt out
  vx_veh_rover_dust_k    dust thrown up behind a wheel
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
SIZE = (46, 26, 18)
WHEELS = [(-10.5, 8.6), (-1.0, 8.6), (8.5, 8.6)]        # rover.gd WHEELS
ARM = (9.0, -3.2, 7.0)                                   # shoulder: rover.gd ARM_AT
R = 4.3


def body(m):
    """Tub, nose, cockpit, hopper and roll bar."""
    tub = [(11, 0), (10, 4.6), (-13, 5.4), (-14.4, 4), (-14.4, 0)]
    m.prism(tub, 3, 7, G, bevel=0.6, under=1.2)
    m.prism([(13.6, 0), (12.6, 4.4), (4, 5.6), (4, 0)], 4.4, 8.6, O, bevel=1.3, trim=O2, tw=0.7)      # nose
    m.prism([(14.8, 0), (14, 5.2), (12.4, 5.6), (12.4, 0)], 3.4, 6.2, S2, bevel=0.6)                   # bull bar
    m.chevrons(m.rect(12.4, 15, 0, 6), w=1.4)
    m.vent(6.6, 10.6, 0.6, 3.2, step=0.8)
    m.prism([(4.4, 4.2), (4.4, 6.2), (-5.4, 6.2), (-5.4, 4.2)], 4.4, 8.8, O, bevel=0.8, trim=O2, tw=0.6)   # sills
    # hopper
    hop = [(-5.8, 0), (-5.8, 5.4), (-7, 6.4), (-13.6, 6.4), (-15.4, 5), (-15.4, 0)]
    m.prism(hop, 6, 12.4, "rust", bevel=0.4)
    m.paint((m.AY > 5) & (m.Z > 7) & (m.Z < 11) & (np.mod(np.floor(m.X / 0.8), 3) == 0) & (m.X < -6), "rust2", only=("rust",))
    d = m.dist(hop)
    m.ink((d > 0) & (d < 1.0), O)
    W.busy(m, 61, 10, False)
    W.wear(m, 61, dirt=1.1, chips=1.4, rust=1.0, soot=0)
    m.cut(d > 1.0, 10, "dark")
    # cockpit: floor, seat, dash, wheel
    m.fill((m.X > -5) & (m.X < 5) & (m.AY < 4.2) & (m.Z > 5.6) & (m.Z < 12), "empty")
    m.fill((m.X > -5) & (m.X < 5) & (m.AY < 4.2) & (m.Z > 5) & (m.Z < 5.8), "deck2")
    m.fill((m.X > -3.6) & (m.X < 0) & (m.AY < 2.4) & (m.Z > 5) & (m.Z < 7.6), "dark")
    m.fill((m.X > -4.8) & (m.X < -3.4) & (m.AY < 2.4) & (m.Z > 5) & (m.Z < 12.2), "dark")
    m.fill((m.X > -4.9) & (m.X < -3.2) & (np.abs(m.AY - 1.4) < 0.5) & (m.Z > 7) & (m.Z < 12.6), O2)
    m.prism([(6, 0), (6, 3.8), (4, 4.2), (4, 0)], 5, 9.6, G2, bevel=0.6)
    m.fill((np.abs(m.X - 4) < 0.4) & (np.abs(m.AY - 2) < 1.1) & (np.abs(m.Z - 8.4) < 0.6), "cyan")
    q = np.hypot(m.Y, m.Z - 9.2)
    m.fill((np.abs(m.X - 2.8) < 0.35) & (np.abs(q - 1.5) < 0.45), "dark")
    # windscreen frame and roll bar
    for x, h, mat in ((-5.4, 15.4, S), (6.0, 12.6, S2)):
        m.tube((x, 4.8, 6), (x, 4.8, h - 1), 0.6, mat)
        m.tube((x, 0, h - 0.6), (x, 4.6, h - 0.6), 0.6, mat)
        m.tube((x, 4.0, h - 0.6), (x, 4.8, h - 1.4), 0.6, mat)
    m.tube((-5.4, 4.8, 13.6), (-12, 5.2, 11.8), 0.5, S)
    for y in (-3, -1, 1, 3):                                      # lamps along the bar
        m.fill((m.X > -5) & (m.X < -4) & (np.abs(m.Y - y) < 0.65) & (m.Z > 14) & (m.Z < 15.6), "lamp_white")
    for s in (1, -1):
        m.fill((np.hypot(m.Y - 3.4 * s, m.Z - 6.9) < 1.1) & (m.X > 12.4) & (m.X < 14), G2)
        m.fill((np.hypot(m.Y - 3.4 * s, m.Z - 6.9) < 0.8) & (m.X > 13.6) & (m.X < 14.6), "lamp_white")
        m.fill((np.abs(m.Y - 4.6 * s) < 0.7) & (m.X < -15.2) & (m.X > -16) & (np.abs(m.Z - 8.6) < 0.6), "lamp_red")
    m.tube((-14.4, 5.4, 12), (-14.4, 5.4, 17), 0.3, S2, yside=False)     # aerial
    m.fill((np.abs(m.X + 14.4) < 0.7) & (np.abs(m.Y - 5.4) < 0.7) & (m.Z > 16.6) & (m.Z < 17.6), O)
    # a jerrycan and a spare link of chain on the sill
    m.fill((np.abs(m.X + 2) < 1.6) & (m.Y > 5.8) & (m.Y < 7.4) & (m.Z > 8) & (m.Z < 11.4), "war_red")
    m.anchor("arm", 16.5, -3.2)
    m.anchor("seat", -1.5, 0)
    return d


def ore(m, third):
    hop = [(-5.8, 0), (-5.8, 5.4), (-7, 6.4), (-13.6, 6.4), (-15.4, 5), (-15.4, 0)]
    heap(m, m.dist(hop) > 1.0, -10.6, 0, 6, 7, 7.6, 7.4 + 2.2 * third, 62)


def wheel(m, k, cx=0.0, cy=0.0, side=1, burnt=False):
    """A fat tyre with chevron lugs on a five-spoke hub, k sixths of a spoke
    round, its own mudguard over it and a spring strut going in."""
    y = (m.Y - cy) * side
    x, z = m.X - cx, m.Z - R
    r, a = np.hypot(x, z), np.arctan2(z, x) + TAU / 5 * k / 6.0
    tyre = (np.abs(y - 0.4) < 2.3) & (r < R - 0.5) & (r > 2.0)
    m.fill(tyre, "dark")
    lug = np.mod(a / TAU * 15 + np.abs(y - 0.4) * 0.22, 1.0) < 0.5
    m.fill((np.abs(y - 0.4) < 2.3) & (r < R) & (r > R - 1.1) & lug, G2 if burnt else G)
    m.fill((np.abs(y - 0.4) < 2.6) & (np.abs(r - 2.5) < 0.45), S2)
    spoke = np.abs(np.mod(a / TAU * 5, 1.0) - 0.5) * TAU / 5 * r < 0.6
    m.fill((np.abs(y - 1.4) < 1.0) & (r < 2.4) & spoke, G if burnt else S)
    m.fill((y > 0) & (y < 3.0) & (r < 0.9), "rust" if burnt else O)
    # strut, spring, guard
    if not burnt:
        t = np.clip((-y) / 4.0, 0, 1)
        m.fill((y < 0) & (y > -4.0) & (np.hypot(x, z - 0.4 - 0.8 * t) < 0.75), S2)
        guard = (np.abs(r - R - 1.3) < 0.55) & (z > 2.4) & (np.abs(y - 0.4) < 2.8)
        m.fill(guard, O)
        m.fill(guard & (y > 2.4), O2)
        m.fill((np.abs(x) < 0.6) & (y < -0.8) & (y > -2.4) & (z > 0) & (z < R + 1.4) & (np.mod(np.floor(z / 0.5), 2) == 0), "bare_metal")


def arm(m, k, at=ARM):
    """Shoulder, two boom links and a cutter head."""
    x, y, z = at
    reach = min(k, 3)
    q = np.hypot(m.X - x, m.Y - y)
    m.fill((q < 1.7) & (m.Z > z) & (m.Z < z + 2.4), G)
    m.fill((q < 1.0) & (m.Z > z + 2) & (m.Z < z + 3.2), O)
    el = [(x + 1.4, z + 6.2), (x + 2.6, z + 6.0), (x + 4.4, z + 5.4), (x + 5.4, z + 4.8)][reach]
    wr = [(x + 5.6, z + 2.4), (x + 7.0, z + 2.8), (x + 8.8, z + 2.6), (x + 10.4, z + 2.2)][reach]
    m.tube((x, y, z + 2), (el[0], y, el[1]), 0.95, "opt_yellow", yside=False)
    m.tube((x + 1.0, y + 1.1, z + 1.6), ((x + el[0]) / 2 + 0.8, y + 1.1, (z + 2 + el[1]) / 2), 0.4, "bare_metal", yside=False)
    m.fill((np.hypot(m.X - el[0], m.Z - el[1]) < 1.35) & (np.abs(m.Y - y) < 1.4), G)
    m.tube((el[0], y, el[1]), (wr[0], y, wr[1]), 0.85, S, yside=False)
    m.fill((np.hypot(m.X - wr[0], m.Z - wr[1]) < 1.6) & (np.abs(m.Y - y) < 1.6), G2)
    p = np.hypot(m.Y - y, m.Z - wr[1])
    m.fill((m.X > wr[0] + 0.6) & (m.X < wr[0] + 1.8) & (p < 2.0), O)
    screw(m, wr[0] + 1.6, y, wr[1], 1.6, 3.8, max(k - 3, 0) / 4.0, tip=False, both=False)
    if k >= 3:
        m.fill((m.X > wr[0] + 5.0) & (m.X < wr[0] + 6.2) & (p < 0.7), "laser")


def whole():
    m = Hull(*SIZE, 0.5)
    body(m)
    for x, y in WHEELS:
        for s in (1, -1):
            wheel(m, 0, x, y * s, s)
    arm(m, 0)
    return m


def wreck():
    m = Hull(*SIZE, 0.5)
    body(m)
    for i, (x, y) in enumerate(WHEELS):
        for s in (1, -1):
            if (i, s) != (2, -1):
                wheel(m, i, x + 0.6 * i, y * s, s, True)
    rng = np.random.default_rng(5)
    n = W.noise(rng, (m.sx, m.sy), 7)[:, :, None]
    solid = m.g != 0
    for a, b in (("orange", "rust_streak"), ("orange2", "soot"), ("rust", "rusty"), ("rust2", "soot"), ("opt_yellow", "rust_streak"), ("war_red", "soot"),
                 ("lamp_white", "dark"), ("cyan", "dark"), ("lamp_red", "dark"), (S, G), (S2, G2)):
        m.g[m.g == V.M[a]] = V.M[b]
    m.g[solid & (np.broadcast_to(n, solid.shape) > 0.55)] = V.M["soot"]
    m.g[solid & (np.broadcast_to(n, solid.shape) > 0.86) & (m.Z > 6)] = 0       # holes burnt through
    m.g[solid & (np.abs(np.broadcast_to(n, solid.shape) - 0.86) < 0.015) & (m.Z > 5)] = V.M["ember"]
    return m


def dust(k):
    """A clod of dust, spreading, thinning and falling apart."""
    from wreckage import fbm
    u = k / 4.0
    m = Hull(16, 16, 12, 0.5)
    p = np.stack(np.broadcast_arrays(m.X, m.Y, m.Z), -1)
    r = np.sqrt(m.X ** 2 + m.Y ** 2 + ((m.Z - 3 - 2.5 * u) * 1.3) ** 2)
    n = fbm(p / 2.6 + 30 + u, 81, 2)
    s = (r < (3.0 + 4.4 * u) * (0.55 + 0.8 * n)) & (fbm(p / 1.6 + 60, 83, 2) > 0.25 + 0.42 * u)
    m.fill(s, "orange")                       # the livery slot: rover.gd tints it to the ground
    m.fill(s & (n < 0.42), "orange2")
    return m


def models():
    out = {"vx_veh_rover": whole, "vx_veh_rover_wreck": wreck}

    def one(fn, size=SIZE):
        m = Hull(*size, 0.5)
        fn(m)
        return m
    out["vx_veh_rover_body"] = lambda: one(body)
    for k in (1, 2, 3):
        out["vx_veh_rover_body_%d" % k] = lambda k=k: one(lambda m: (body(m), ore(m, k)))
    for k in range(6):
        out["vx_veh_rover_wheel_%d" % k] = lambda k=k: one(lambda m: wheel(m, k), (13, 10, 12))
    for k in range(7):
        out["vx_veh_rover_arm_%d" % k] = lambda k=k: one(lambda m: arm(m, k, (0, 0, 0)), (36, 6, 9))
    for k in range(5):
        out["vx_veh_rover_dust_%d" % k] = lambda k=k: dust(k)
    return out


def main():
    want = sys.argv[1:]
    for n, fn in models().items():
        if not want or any(n.startswith(w) or n.startswith("vx_veh_" + w) for w in want):
            m = fn()
            m.export(n, blend=False, preview=False, pad=2)
            print("%-24s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
