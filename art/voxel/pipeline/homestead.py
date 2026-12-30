"""Beltbreaker planet outpost modules (voxel), v0.83. Run from the repo root:

    python3 art/voxel/pipeline/homestead.py [--fast]

The buildings you place on your land claim (godot/src/planets/outposts.gd,
surface_gen.gd "claim"), at the same 1.5 wu voxel as the rest of the ground
kit (terrain.py), in fine voxels (finer.py; the three long ones at two thirds). The hab and solar array reuse vx_ter_hab and vx_ter_solar.
After rebuilding the drill run `room_moves.py vx_hs_drill`: it cuts out its moving collar.

vx_hs_terminal   claim terminal: a prefab shed with a screen, beacon and flag mast
vx_hs_drill      ore drill: a derrick over a bore head with a hopper
vx_hs_silo       silo: a tall ribbed bin on legs with a chute
vx_hs_refinery   ground refinery: crusher hall, furnace stack and conveyor (2 cells)
vx_hs_geo        geothermal tap: a capped wellhead with steam stacks
vx_hs_lifesup    life support: scrubber tanks and a fan housing
vx_hs_garage     vehicle garage: a wide shed with a roller door (2 cells)
vx_hs_turret     turret: a twin-gun mount on a sandbagged plinth
vx_hs_uplink     comms uplink: a dish on a lattice tower
vx_hs_lab        drug lab (base revamp stage 8): a patched prefab with
                 sealed grow vats under green lamps, a cook still and a
                 tarp-covered crate stack (2 cells)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import K, V  # noqa: E402
from street import text  # noqa: E402
from terrain import _door  # noqa: E402

TAU = math.tau
LONG = 2.0 / 3.0             # cell of the pieces two plots long
T = 0.7                      # the thinnest lip that always shows on them


def grid(m):
    return np.broadcast_arrays(*m._grid())


def pad(m, hx, hy, mat="ter_conc2", joint="ter_conc", h=1.5, step=9.0):
    """Poured slabs with sunk joints and a painted edge at the front."""
    m.block(-hx, -hy, 0, hx, hy, h, mat, 1.0)
    X, Y = K.xy(m)
    f = m.f
    seam = (np.abs(np.mod(X + step * 50.5, step) - step / 2) < f * 0.55) | (np.abs(np.mod(Y + step * 50.5, step) - step / 2) < f * 0.55)
    inner = (np.abs(X) < hx - 1) & (np.abs(Y) < hy - 1)
    m.col(seam & inner, h - f, h, joint, only_solid=True)
    front = (Y < -hy + 1.4) & (np.abs(X) < hx - 1)
    m.col(front, h - f, h, "hazard", only_solid=True)
    m.col(front & (np.mod(X + Y + 400, 4) < 2), h - f, h, "hazard_k", only_solid=True)


def rail(m, pts, z0, z1, mat="opt_yellow", r=0.32):
    """Posts and two bars along a line of points."""
    for x, y in pts:
        m.bar((x, y, z0), (x, y, z1), r, mat)
    for p, q in zip(pts, pts[1:]):
        for z in (z1, (z0 + z1) / 2):
            m.bar((*p, z), (*q, z), r, mat)


def ladder(m, x, y, z0, z1, w=2.4, mat="steel2"):
    for s in (-1, 1):
        m.bar((x + s * w / 2, y, z0), (x + s * w / 2, y, z1), 0.35, mat)
    for z in np.arange(z0 + 1, z1, 1.5):
        m.bar((x - w / 2, y, z), (x + w / 2, y, z), 0.3, mat)


def rivets(m, cx, cy, r, z, n, mat="bare_metal"):
    for k in range(n):
        a = (k + 0.5) * TAU / n
        m.dot(cx + math.cos(a) * r, cy + math.sin(a) * r, z, mat, 0.45)


def fan(m, cx, cy, z, r, blades=5):
    """A round fan let into a roof that stands at z."""
    X, Y = K.xy(m)
    q, a = np.hypot(X - cx, Y - cy), np.mod(np.arctan2(Y - cy, X - cx) / TAU * blades, 1)
    f = m.f
    m.col((q < r) & (q > r - 0.9), z - 1, z + 1, "steel2")
    m.col(q <= r - 0.9, z - 2, z + 1, 0)
    m.col(q <= r - 0.9, z - 2, z - 2 + f, "dark")
    m.col((q < r - 1.2) & (a < 0.45), z - 1.4, z - 1.4 + f, "steel")
    m.col(q < 0.9, z - 2, z + 0.4, "gunmetal")


def grille(m, x0, x1, z0, z1, y, step=1.5):
    """Slats over a dark hole, in the south face at y."""
    m.sink(x0, x1, z0, z1, y, 0.7, "dark")
    for z in np.arange(z0 + step / 2, z1, step):
        m.box(x0, y, z - m.f * 0.5, x1, y + m.f, z + m.f * 0.5, "steel2")


def terminal():
    m = V.Model(44, 28, 40)
    pad(m, 21.5, 13.5)
    m.block(-16, -10, 1.5, 12, 10, 16, "white", 1.0)
    m.box(-16.4, -10.4, 1.5, 12.4, 10.4, 3, "gunmetal")
    for x in (-13.6, -4.4, 9.4):                                     # panel joints, front
        m.sink(x, x + 0.5, 3, 16, -10, 0.5, "white2")
    m.box(-16, -10.2, 13.6, 12, -9.6, 14.4, "orange")
    m.block(-17, -11, 16, 13, 11, 17.5, "orange", 1.0)
    m.block(-16, -10, 17.5, 12, 10, 18, "orange2", 1.0)
    for y in (-6, -2, 2, 6):                                         # standing seams on the roof
        m.box(-16, y, 18, 12, y + 0.5, 18.5, "orange")
    _door(m, -12, -6, 1.5, 11.6, -10)
    m.box(-13, -13.2, 1.5, -5, -10.8, 2.2, "steel2")
    m.block(-3, -11, 5, 8.6, -9.4, 12.8, "gunmetal2", 0.5)           # the claim screen under a hood
    m.box(-2, -11.4, 6, 7.6, -10.6, 12, "gunmetal")
    m.box(-1.5, -11.6, 6.5, 7.1, -11, 11.5, "teal_glow_dim")
    for z, w in ((10.4, 4.0), (9.2, 6.6), (8.0, 5.2)):
        m.box(-0.9, -11.8, z, -0.9 + w, -11.3, z + 0.5, "teal_glow")
    m.box(-3.4, -12.6, 12.8, 9, -9.6, 13.4, "steel2")
    m.block(-1.4, -13, 1.5, 7, -10.6, 4.4, "gunmetal", 0.5)          # its keys
    for k in range(6):
        m.box(-0.8 + k * 1.3, -12.6, 4.4, 0 + k * 1.3, -11.8, 5, "ivory" if k % 3 else "orange")
    for x in (-13.6, 9.6):                                           # downpipes
        m.bar((x + 0.8, -10.6, 3), (x + 0.8, -10.6, 16), 0.45, "pipe")
    m.block(-9, -3, 18, 1, 6, 21.4, "steel", 0.6)                    # air plant
    fan(m, -4, 1.5, 21.4, 3.4)
    for k in range(4):
        m.sink(-8 + k * 2.2, -6.6 + k * 2.2, 18.8, 20.8, -3, 0.5, "dark")
    m.bar((6, 4, 18), (6, 4, 22), 0.5, "steel2")                     # a small dish
    X, Y, Z = grid(m)
    q = np.hypot(X - 6, Z - 24)
    m.fill((q < 3.2) & (np.abs(Y - 3 - q * q * 0.12 + 1.2) < 0.45), "white2")
    m.dot(6, 0.8, 24, "lamp_amber", 0.6)
    m.block(15.4, -1.6, 1.5, 18.2, 1.1, 3.2, "gunmetal2", 0.4)       # the flag mast
    m.bar((16.8, -0.2, 3), (16.8, -0.2, 36), 0.55, "steel2", 0.4)
    for z in (12, 22):
        m.cylinder((16.8, -0.2, z), 0.9, 0.7, "z", "steel")
    flag = (X > 17.2) & (X < 21.6) & (Z > 27.6 + (X - 17) * 0.12) & (Z < 34.6 - (X - 17) * 0.05) & (np.abs(Y + 0.2 - np.sin((X - 17) * 1.3) * 0.7) < 0.45)
    m.fill(flag, "orange")
    m.fill(flag & (np.abs(Z - 31.2) < 0.8), "white")
    m.dot(16.8, -0.2, 36.8, "lamp_red", 1.0)
    m.block(-20, 2, 1.5, -17, 9, 7, "olive", 0.5, top="olive2")      # crates by the wall
    m.box(-20.2, 5.2, 1.5, -16.8, 5.8, 7.2, "steel2")
    m.anchor("lamp", 17, 0, 37)
    return m


def drill():
    m = V.Model(42, 34, 44)
    pad(m, 20.5, 16.5, "ter_conc", "ter_conc2")
    K0 = 44.0

    def leg(z):                                                      # how far in the derrick leans at height z
        k = 1.0 - (z - 2) / K0
        return 11.0 * k, 9.0 * k
    for sx in (-1, 1):
        for sy in (-1, 1):
            a, b = leg(2), leg(35.5)
            m.block(sx * 11 - 1.8, sy * 9 - 1.8, 1.5, sx * 11 + 1.8, sy * 9 + 1.8, 2.6, "gunmetal", 0.4)
            m.bar((sx * a[0], sy * a[1], 2), (sx * b[0], sy * b[1], 35.5), 0.75, "steel")
    decks = (4, 12, 20, 28, 35)
    for z in decks[1:]:
        rx, ry = leg(z)
        for s in (-1, 1):
            m.bar((-rx, s * ry, z), (rx, s * ry, z), 0.55, "orange")
            m.bar((s * rx, -ry, z), (s * rx, ry, z), 0.55, "orange")
    for lo, hi in zip(decks, decks[1:]):                             # thin cross ties
        (ax, ay), (bx, by) = leg(lo), leg(hi)
        for s in (-1, 1):
            m.bar((-ax, s * ay, lo), (bx, s * by, hi), 0.32, "steel2")
            m.bar((ax, s * ay, lo), (-bx, s * by, hi), 0.32, "steel2")
            m.bar((s * ax, -ay, lo), (s * bx, by, hi), 0.32, "steel2")
    m.block(-4, -4, 35, 4, 4, 38, "gunmetal", 0.6, top="steel2")     # the crown and its wheel
    m.cylinder((-1.6, 0, 39), 2.4, 0.8, "x", "steel")
    m.cylinder((0.9, 0, 39), 2.4, 0.8, "x", "steel")
    m.bar((-3, 0, 39), (3, 0, 39), 0.5, "gunmetal2")
    m.dot(0, 0, 42, "lamp_red", 0.9)
    m.cylinder((0, 0, 1.5), 4.4, 1.2, "z", "gunmetal")               # the bore head
    rivets(m, 0, 0, 3.8, 2.9, 10)
    m.cylinder((0, 0, 2.7), 3.0, 3, "z", "gunmetal2")
    m.cylinder((0, 0, 5.7), 2.2, 1, "z", "steel2")
    m.cylinder((0, 0, 5.5), 1.0, 30, "z", "bare_metal")
    X, Y, Z = grid(m)
    m.fill((np.hypot(X, Y) < 1.05) & (np.mod(Z, 5) < 0.5) & (Z > 7) & (Z < 35), "steel2", only_solid=True)
    q = np.hypot(X, Y)                                               # the collar that rides on the string (room_moves.py)
    ring = (q > 1.2) & (q < 3.6) & (Z > 14) & (Z < 18)
    m.fill(ring, "hazard")
    m.fill(ring & (np.mod(np.arctan2(Y, X) / TAU * 8 + Z * 0.25, 1) < 0.5), "hazard_k")
    m.fill(ring & ((Z < 14.5) | (Z > 17.5)), "gunmetal")
    m.block(10, -14, 1.5, 19, -6, 9, "olive", 0.8)                   # the ore hopper, heaped
    m.block(9.2, -14.8, 9, 19.8, -5.2, 11.4, "olive2", 0.8)
    m.box(10.4, -13.6, 9.4, 18.6, -6.4, 12, 0)
    m.box(10.4, -13.6, 9, 18.6, -6.4, 9.6, "rock3")
    rnd = random.Random(4)
    for k in range(34):
        x, y = rnd.uniform(11.4, 17.6), rnd.uniform(-12.6, -7.4)
        m.dot(x, y, 10.2 + rnd.uniform(0, 0.9), rnd.choice(("rock2", "rock3", "rust", "rock1")), rnd.uniform(0.7, 1.3))
    for x in (11, 14.2, 17.4):
        m.box(x, -14.5, 2.2, x + 0.8, -13.6, 9, "olive2")
    m.box(12.4, -14.7, 4.2, 16.8, -13.8, 6.4, "gunmetal")
    text(m, 12.9, 16.2, 4.9, -14.9, "stencil", 3, 1.0)
    m.bar((3, -3, 7), (10.4, -9, 11), 0.9, "pipe")                   # the chute from the head
    m.block(-19, 6, 1.5, -11, 14, 8, "gunmetal", 0.8, top="steel2")  # the motor
    grille(m, -18, -12, 3, 6.4, 6)
    m.box(-18, 5.6, 6.8, -12, 6.2, 7.3, "lamp_amber")
    m.cylinder((-17, 11.4, 8), 1.0, 5, "z", "steel2")
    m.cylinder((-17, 11.4, 12.6), 1.3, 0.6, "z", "gunmetal2")
    m.bar((-11, 9, 4), (-3, 2, 4), 0.7, "copper")
    m.anchor("lamp", 0, 0, 40)
    return m


def silo():
    m = V.Model(34, 34, 50)
    pad(m, 15.5, 15.5)
    X, Y, Z = grid(m)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.block(sx * 9 - 1.8, sy * 9 - 1.8, 1.5, sx * 9 + 1.8, sy * 9 + 1.8, 2.5, "gunmetal2", 0.4)
            m.bar((sx * 9, sy * 9, 2), (sx * 8, sy * 8, 12), 0.9, "steel2")
        m.bar((sx * 9, -9, 3), (sx * 8.2, 8.2, 10.6), 0.4, "steel2")
        m.bar((sx * -9, sx * 9, 3), (sx * 8.2, sx * 8.2, 10.6), 0.4, "steel2")
    m.cylinder((0, 0, 4), 3.4, 6, "z", "gunmetal", r2=11)
    m.cylinder((0, 0, 10), 12, 4, "z", "steel")
    m.cylinder((0, 0, 14), 11.6, 28, "z", "white")
    r, a = np.hypot(X, Y), np.arctan2(Y, X) / TAU
    skin = (r < 11.7) & (r > 11.0) & (Z > 14) & (Z < 42)
    m.fill(skin & (np.mod(a * 12 + np.floor((Z - 14) / 7) * 0.5, 1) < 0.04), "white2")     # plate joints
    for z in (14, 21, 28, 35, 41.2):
        m.cylinder((0, 0, z), 12.2, 0.8, "z", "steel2")
        rivets(m, 0, 0, 12.1, z + 0.4, 28)
    m.cylinder((0, 0, 24), 12, 3, "z", "orange")
    m.cylinder((0, 0, 42), 12, 4.4, "z", "steel", r2=3)
    m.fill((np.mod(a * 12, 1) < 0.06) & (r < 12) & (Z > 42) & (Z < 46.4), "steel2", only_solid=True)
    m.cylinder((0, 0, 46), 2.6, 1.2, "z", "gunmetal")
    m.dot(0, 0, 47.8, "lamp_amber", 0.9)
    rail(m, [(math.cos(k * TAU / 14) * 11.2, math.sin(k * TAU / 14) * 11.2) for k in range(15)], 42, 45)
    ladder(m, 0, -13.4, 2, 44)
    for z in (15, 24.8, 35):
        m.bar((-1.2, -13.4, z), (-1.2, -11.6, z), 0.35, "steel2")
        m.bar((1.2, -13.4, z), (1.2, -11.6, z), 0.35, "steel2")
    gauge = (np.abs(X - 6) < 1.0) & (Y < 0) & (r > 11.0) & (r < 12.4) & (Z > 15.6) & (Z < 23.4)      # how full it is
    m.fill(gauge, "gunmetal2")
    m.fill(gauge & (np.abs(X - 6) < 0.6) & (Z > 16.2) & (Z < 20.4) & (r > 11.9), "lamp_amber")
    m.block(-2.4, -3, 1.5, 2.4, 1.8, 4.6, "dark", 0.5)               # the chute into a cart
    m.box(-3.4, -4, 1.5, 3.4, 2.8, 2.2, "hazard_k")
    for s in (-1, 1):
        m.bar((s * 4.6, -14, 1.5), (s * 4.6, -14, 5), 0.5, "hazard")
    return m


def refinery():
    m = V.Model(150, 40, 46, LONG)
    X, Y, Z = grid(m)
    pad(m, 74.5, 19.5, step=12)
    # crusher hall
    m.block(-70, -14, 1.5, -20, 16, 22, "steel2", 1.0)
    face = (Y < -13.2) & (X > -70) & (X < -20) & (Z > 4) & (Z < 21)
    m.fill(face & (np.mod(X + 200, 2.67) < 1.34), "steel", only_solid=True)                 # ribbed sheet
    m.box(-70.7, -14.7, 1.5, -19.3, 16.7, 4, "gunmetal")
    m.block(-71, -15, 22, -19, 17, 24, "gunmetal2", 1.0)
    m.box(-71, -15.4, 22, -19, -14.4, 23.4, "orange")
    for y in (-8, 0, 8):                                             # a sawtooth of roof lights
        t = np.clip((Y - y) / 5.0, 0, 1)
        on = (Y > y) & (Y < y + 5) & (X > -66) & (X < -30) & (Z > 24)
        m.fill(on & (Z < 24.7 + 3.4 * (1 - t)), "steel2")
        m.fill(on & (Y < y + 0.8) & (Z > 24.8) & (Z < 27.4) & (np.mod(X + 200, 4) > 0.7), "window_dim")
    fan(m, -24.6, 4, 25, 3.6)
    m.sink(-62, -48, 1.5, 16, -14.7, 1.4, "dark")                    # the dock door, half up
    m.box(-63, -15.4, 1.5, -62, -14, 17, "hazard")
    m.box(-48, -15.4, 1.5, -47, -14, 17, "hazard")
    m.box(-63, -15.4, 16, -47, -14, 17.4, "hazard_k")
    for z in np.arange(9, 16, 1.34):
        m.box(-62, -14.4, z, -48, -13.6, z + 0.7, "gunmetal")
    m.box(-57, -14.8, 17.4, -53, -14, 18.4, "lamp_amber")
    for wx in range(-44, -22, 6):
        m.box(wx - 0.7, -14.8, 11.3, wx + 3.7, -14, 16.7, "gunmetal2")
        m.box(wx, -15.2, 12, wx + 3, -14, 16, "window_dim")
        m.box(wx + 1.2, -15.4, 12, wx + 1.9, -14.4, 16, "gunmetal2")
    m.bar((-45, -15.6, 8), (-20, -15.6, 8), 0.8, "pipe")
    m.bar((-45, -15.6, 6), (-20, -15.6, 6), 0.8, "copper")
    for x in (-44, -34, -24):
        m.box(x, -16.4, 5, x + 0.8, -14, 9, "steel2")
    # furnace with a tall stack, glowing mouth
    m.block(-14, -12, 1.5, 22, 14, 18, "rust2", 1.0)
    for x in (-14, -8, 12, 21):                                      # buckstays
        m.box(x, -12.8, 1.5, x + 1.2, -11.6, 18, "gunmetal")
        m.box(x, 13.6, 1.5, x + 1.2, 14.8, 18, "gunmetal")
    m.box(-14.6, -12.8, 12, 22.6, -11.6, 13.2, "gunmetal")
    m.block(-15, -13, 18, 23, 15, 20, "gunmetal", 1.0, top="steel2")
    m.box(-5.4, -13.4, 2, 11.4, -11.6, 11.4, "gunmetal2")
    m.sink(-4, 10, 3, 10, -13.4, 1.4, "molten")
    for x in (-1.4, 2.6, 6.6):
        m.box(x, -13.4, 3, x + 0.8, -12.4, 10, "dark")
    m.box(-4, -13.4, 3, 10, -12.0, 3.8, "furnace")
    m.box(-6, -16, 1.5, 12, -13.4, 2.4, "gunmetal")
    m.cylinder((14, 6, 20), 5.4, 2, "z", "steel2")
    m.cylinder((14, 6, 20), 4.5, 22, "z", "gunmetal2")
    for z in (26, 32):
        m.cylinder((14, 6, z), 4.9, 0.9, "z", "steel2")
    m.cylinder((14, 6, 37), 4.7, 2.4, "z", "orange")
    m.cylinder((14, 6, 41), 5.1, 1.4, "z", "gunmetal")
    m.cylinder((14, 6, 40.6), 3.2, 2, "z", 0)
    m.cylinder((14, 6, 40), 3.2, 0.8, "z", "furnace")
    ladder(m, 14, 0.6, 20, 40, 2.8)
    m.cylinder((-6, 6, 20), 4.4, 6, "z", "steel")                    # a hood and its duct
    m.cylinder((-6, 6, 26), 4.4, 2.4, "z", "steel2", r2=2)
    m.bar((-6, 6, 27), (10, 6, 27), 1.3, "pipe")
    m.bar((-20, 2, 18), (-14, 2, 16), 2.2, "steel2")
    # conveyor to the output bins
    for x in (26, 34, 42):
        for s in (-1, 1):
            m.bar((x, s * 3.4, 1.5), (x + 1.4, s * 3.0, 10.6), 0.55, "steel2")
    m.box(22, -3.8, 10.4, 50, 3.8, 12, "steel2")
    m.box(22, -3, 12, 50, 3, 13.2, "dark")
    m.box(22, -3.9, 12, 50, -3.1, 13.4, "orange")
    m.box(22, 3.1, 12, 50, 3.9, 13.4, "orange")
    rnd = random.Random(9)
    for x in np.arange(24, 48, 2.6):
        m.dot(x + rnd.uniform(-0.6, 0.6), rnd.uniform(-1.4, 1.4), 13.6, rnd.choice(("rock2", "rust", "copper")), rnd.uniform(0.9, 1.4))
    for i, bx in enumerate((48, 62)):
        c, d = (("olive", "olive2"), ("ochre", "ochre2"))[i]
        m.block(bx - 6, -12, 1.5, bx + 6, 12, 14, c, 1.0)
        for x in (bx - 5, bx - 0.5, bx + 4):
            m.box(x, -12.8, 2.4, x + 1, -11.8, 14, d)
        m.block(bx - 6.6, -12.6, 13, bx + 6.6, 12.6, 15.2, "steel2", 1.0)
        m.box(bx - 5, -11, 13.4, bx + 5, 11, 16, 0)
        m.box(bx - 5, -11, 12.6, bx + 5, 11, 13.4, "rock3")
        for k in range(46):
            x, y = rnd.uniform(bx - 4, bx + 4), rnd.uniform(-10, 10)
            m.dot(x, y, 13.4 + rnd.uniform(0, 1.2), rnd.choice((("rock2", "rock3", "rust"), ("copper", "ochre2", "rust"))[i]), rnd.uniform(0.9, 1.6))
        m.box(bx - 3.4, -13.4, 6, bx + 3.4, -12, 9.4, "stencil")
        text(m, bx - 2.6, bx + 2.6, 7.2, -14, "dark", 5 + i, 1.0)
    m.anchor("lights", 0, -13, 16)
    return m


def geo():
    m = V.Model(38, 30, 44)
    pad(m, 18.5, 14.5, "ter_basalt", "rock4")
    X, Y, Z = grid(m)
    m.cylinder((0, 0, 1.5), 9.4, 1, "z", "gunmetal2")
    m.cylinder((0, 0, 2.5), 8.8, 4.4, "z", "gunmetal")
    m.cylinder((0, 0, 6.9), 9.2, 0.8, "z", "steel2")
    rivets(m, 0, 0, 8.4, 7.8, 20)
    m.cylinder((0, 0, 7.7), 6, 4.6, "z", "rust2", r2=5)
    m.fill((np.hypot(X, Y) < 6) & (np.abs(Z - 9.8) < 0.5), "steel2", only_solid=True)
    m.cylinder((0, 0, 12.3), 4.2, 0.7, "z", "steel2")
    m.cylinder((0, 0, 13), 1.4, 1.6, "z", "gunmetal")
    q = np.hypot(X, Y)                                               # the hand wheel
    m.fill((np.abs(Z - 14.8) < 0.4) & (((q < 3.2) & (q > 2.5)) | ((q < 3) & ((np.abs(X) < 0.35) | (np.abs(Y) < 0.35)))), "war_red")
    m.block(-3, -10, 1.5, 3, -7, 7, "gunmetal2", 0.5)                # the glowing throat behind bars
    m.sink(-2, 2, 3, 6, -10, 0.7, "molten")
    for x in (-1.2, 0, 1.2):
        m.box(x - 0.25, -10, 3, x + 0.25, -9.4, 6, "dark")
    for sx, top in ((-11, 31.5), (11, 25.5)):
        m.cylinder((sx, 4, 1.5), 4.2, 1.4, "z", "gunmetal2")
        m.cylinder((sx, 4, 2.9), 3.2, top - 2.9, "z", "white2")
        for z in np.arange(8.5, top - 3, 6):
            m.cylinder((sx, 4, z), 3.5, 0.7, "z", "steel2")
        m.cylinder((sx, 4, top - 3.4), 3.4, 2, "z", "orange")
        m.cylinder((sx, 4, top), 3.8, 1.2, "z", "gunmetal")
        m.cylinder((sx, 4, top + 0.2), 2.6, 2, "z", 0)
        m.cylinder((sx, 4, top - 0.4), 2.6, 0.6, "z", "dark")
        ladder(m, sx, 0.4, 3, top - 1, 2)
    m.bar((-11, 4, 11), (11, 4, 11), 1.1, "pipe")
    m.bar((-9.6, 0, 4), (-14.6, -6, 4), 0.9, "copper")
    m.bar((-14.6, -6, 4), (-14.6, -6, 1.5), 0.9, "copper")
    for x in (-5.6, 5.6):
        m.cylinder((x - 0.4, 4, 11), 1.7, 0.8, "x", "steel2")
    m.block(11, -11.6, 1.5, 16.6, -7.6, 8.4, "white2", 0.6, top="steel2")     # its control box
    m.sink(12, 15.6, 5, 7.4, -11.6, 0.5, "gunmetal2")
    for k, c in enumerate(("lamp_green", "lamp_amber", "lamp_red")):
        m.dot(12.7 + k * 1.1, -11.4, 6.2, c, 0.45)
    m.dot(-11, 0.6, 32.8, "lamp_red", 0.7)
    return m


def lifesup():
    m = V.Model(36, 26, 26)
    pad(m, 17.5, 12.5)
    X, Y, Z = grid(m)
    for cx in (-9, 2):
        r, a = np.hypot(X - cx, Y - 3), np.arctan2(Y - 3, X - cx) / TAU
        m.cylinder((cx, 3, 1.5), 5.6, 1.2, "z", "gunmetal")
        m.cylinder((cx, 3, 2.7), 5.2, 14.8, "z", "white")
        m.fill((r < 5.2) & (r > 4.6) & (np.mod(a * 8, 1) < 0.05) & (Z > 3) & (Z < 17), "white2")
        m.cylinder((cx, 3, 5), 5.5, 0.6, "z", "steel2")
        m.cylinder((cx, 3, 9), 5.4, 2, "z", "teal")
        m.cylinder((cx, 3, 11), 5.5, 0.5, "z", "teal2")
        m.ellipsoid((cx, 3, 17.4), (5.2, 5.2, 3), "steel")
        m.cylinder((cx, 3, 17), 5.5, 0.7, "z", "steel2")
        rivets(m, cx, 3, 5.2, 17.8, 14)
        m.cylinder((cx, 3, 20), 1.3, 1.4, "z", "gunmetal")
        m.cylinder((cx, 3, 21.4), 1.7, 0.6, "z", "orange")
        tube = (np.abs(X - cx) < 0.8) & (Y < 3) & (r > 4.8) & (r < 5.8) & (Z > 11.6) & (Z < 16.4)       # a sight glass
        m.fill(tube, "gunmetal2")
        m.fill(tube & (np.abs(X - cx) < 0.4) & (r > 5.3) & (Z < 15), "green_glow")
    m.bar((-9, 3, 21), (2, 3, 21), 0.6, "pipe")
    m.block(9, -9, 1.5, 16.4, 9, 12, "gunmetal", 0.8)                # the fan housing
    m.block(8.6, -9.4, 11, 16.8, 9.4, 12.4, "steel2", 0.8)
    fan(m, 12.7, -4.4, 12.4, 3.4)
    fan(m, 12.7, 4.4, 12.4, 3.4)
    grille(m, 10, 15.4, 3, 7, -9)
    m.box(10, -9.6, 8.4, 15.4, -8.8, 9.6, "green_glow")
    for y, z, c in ((-10, 3.4, "pipe"), (-8.6, 5, "copper")):
        m.bar((-15, y, z), (9.4, y, z), 0.8, c)
        for x in (-12, -3.5, 5):
            m.cylinder((x, y, z), 1.2, 0.7, "x", "steel2")
    for cx in (-9, 2):
        m.bar((cx, -8.6, 5), (cx, -1.6, 5), 0.7, "copper")
    m.bar((-15, -10, 3.4), (-15, -10, 1.5), 0.8, "pipe")
    q = np.hypot(X + 6, Z - 6)
    m.fill((np.abs(Y + 10) < 0.4) & (((q < 1.7) & (q > 1.1)) | ((q < 1.5) & (np.abs(X + 6) < 0.3))), "war_red")
    m.bar((-6, -10, 3.4), (-6, -10, 6), 0.35, "brass")
    return m


def garage():
    m = V.Model(150, 44, 34, LONG)
    X, Y, Z = grid(m)
    pad(m, 74.5, 21.5, step=12)
    # an arched shed of ribbed sheet between frames
    ends = (np.abs(X) < 62)
    body = ends & (np.abs(Y) <= 18) & (Z >= 1.5) & (Z - 1.5 <= 22 - 8 * (np.abs(Y) / 18.0) ** 2)
    m.fill(body, "steel2")
    m.fill(body & (np.mod(X + 200, 2.67) < 1.34), "steel")
    out = ends & (np.abs(Y) <= 18.7) & (Z >= 1.5) & (Z - 1.5 <= 23 - 8 * (np.abs(Y) / 18.0) ** 2)
    m.fill(out & (np.abs(np.mod(X + 6 + 240, 12) - 6) < 0.9), "gunmetal")                      # frames
    sky = body & (np.abs(np.abs(Y) - 6) < 2.2) & (np.mod(X + 240, 12) > 3) & (np.mod(X + 240, 12) < 9) & (Z > 19)
    m.fill(sky, "window_dim")                                                              # roof lights
    m.fill(sky & (np.abs(np.mod(X + 240, 12) - 6) < 0.4), "gunmetal")
    ridge = ends & (np.abs(Y) < 1.6) & (Z > 22) & (Z < 24.6)
    m.fill(ridge, "gunmetal2")
    m.box(-62.7, -18.7, 1.5, 62.7, 18.7, 4, "gunmetal")
    m.box(-62, -19.4, 14.8, 62, -17.4, 16.4, "orange")
    m.box(-62, -19.4, 14, 62, -17.4, 14.8, "orange2")
    # two roller doors with hazard frames
    for i, dx in enumerate((-30, 30)):
        frame = (np.abs(X - dx) < 18) & (Y > -20) & (Y < -17.4) & (Z > 1.5) & (Z < 17.4)
        m.fill(frame, "hazard")
        m.fill(frame & (np.mod(X + Z + 400, 5.34) < 2.67), "hazard_k")
        m.box(dx - 16, -20.2, 1.5, dx + 16, -18.7, 15, 0)
        m.box(dx - 16, -18.7, 1.5, dx + 16, -18, 15, "gunmetal2")
        for z in np.arange(1.5, 15, 2.0):
            m.box(dx - 16, -19.4, z, dx + 16, -18.6, z + 1.2, "gunmetal")
        m.box(dx - 16, -20, 1.5, dx + 16, -18.6, 2.8, "steel2")
        for wx in (-9, -3, 3, 9):
            m.box(dx + wx - 1.7, -20, 9.4, dx + wx + 1.7, -18.8, 11.4, "window_dim")
        m.box(dx - 4, -20.7, 17.4, dx + 4, -18.6, 18.4, "gunmetal2")
        m.box(dx - 3, -21.2, 16.6, dx + 3, -20, 17.4, "lamp_amber")
    _side_door(m, 0, -18.7)
    text(m, -6.6, 6.6, 18.4, -18.8, "stencil", 8, 1.4)
    m.block(52, -6, 20, 60, 6, 26, "gunmetal", 0.8, top="steel2")    # the air plant on the roof
    fan(m, 56, 0, 26, 3.6)
    for x in (-48, -12, 24):
        m.cylinder((x, 0, 23), 1.6, 4, "z", "steel2")
        m.cylinder((x, 0, 27), 2.4, 1, "z", "gunmetal2")
    m.block(66, -10, 1.5, 72, -2, 8, "war_red", 1.0, top="war_red2")   # a fuel tank and drums
    m.box(65.6, -8.4, 1.5, 72.4, -7.4, 8.4, "gunmetal")
    m.box(65.6, -4.6, 1.5, 72.4, -3.6, 8.4, "gunmetal")
    for x, y, c in ((67, 4, "olive"), (71, 5, "blue2"), (68.6, 8.4, "olive2")):
        m.cylinder((x, y, 1.5), 2, 5.4, "z", c)
        m.cylinder((x, y, 3.8), 2.4, 0.8, "z", "steel2")
        m.cylinder((x, y, 6.6), 2.1, 0.8, "z", "steel2")
    m.anchor("lights", 0, -19, 15)
    return m


def _side_door(m, x, y):
    """The small door between the big ones."""
    m.box(x - 4, y - 1.4, 1.5, x + 4, y + 0.7, 13.4, "steel2")
    m.box(x - 3, y - 1.4, 1.5, x + 3, y, 12.4, 0)
    m.box(x - 3, y, 1.5, x + 3, y + 0.7, 12.4, "gunmetal2")
    m.box(x - 1.7, y - 0.7, 7.4, x + 1.7, y + 0.7, 10.6, "window_dim")
    m.box(x + 1.6, y - 0.7, 5.4, x + 2.4, y + 0.7, 6.4, "bare_metal")


def turret():
    m = V.Model(30, 30, 24)
    pad(m, 13.5, 13.5)
    X, Y, Z = grid(m)
    rnd = random.Random(2)
    for row, (r, n, z) in enumerate(((10.4, 15, 1.5), (9.8, 14, 3.4), (9.2, 13, 5.3))):       # sandbags, laid in rows
        for k in range(n):
            a = (k + 0.5 * (row % 2)) * TAU / n
            ca, sa = math.cos(a), math.sin(a)
            u, w = (X - ca * r) * -sa + (Y - sa * r) * ca, (X - ca * r) * ca + (Y - sa * r) * sa
            bag = (np.abs(u) / 2.15) ** 3 + (np.abs(w) / 1.5) ** 2.4 + (np.abs(Z - z - 1.0) / 1.1) ** 2.4 < 1
            m.fill(bag, rnd.choice(("fabric_oat", "ochre2", "olive")))
            m.fill(bag & (np.abs(u) > 1.75), "olive2")
    m.cylinder((0, 0, 1.5), 7.6, 1.4, "z", "gunmetal2")
    m.cylinder((0, 0, 2.9), 5, 1.4, "z", "steel2")
    rivets(m, 0, 0, 6.4, 3, 12)
    m.cylinder((0, 0, 4), 3, 6.6, "z", "gunmetal")
    m.cylinder((0, 0, 9.6), 4.4, 1.2, "z", "steel2")
    m.block(-5.6, -5, 10.8, 5.6, 6, 16.4, "war_gun", 1.0)            # the gun house
    m.block(-4.6, -3.6, 16.4, 4.6, 5, 17.4, "war_gun2", 1.0)
    m.box(-5.9, 1, 11.6, 5.9, 4.4, 14.6, "olive")
    slope = (np.abs(X) < 5) & (Y < -4.9) & (Y > -7) & (Z > 11.2) & (Z < 16 + (Y + 5) * 1.0)
    m.fill(slope, "war_gun2")
    m.box(-3.6, -6.9, 13.4, 3.6, -6, 14, "red_glow")
    for sx in (-3, 3):
        m.cylinder((sx, -8, 12.4), 1.5, 3, "y", "gunmetal2")
        m.cylinder((sx, -14.4, 12.4), 0.8, 7, "y", "steel2")
        m.cylinder((sx, -14.6, 12.4), 1.15, 2, "y", "gunmetal")
        m.fill((np.hypot(X - sx, Z - 12.4) < 0.5) & (Y < -13.9), "dark")
    m.cylinder((2.4, 2.4, 17.4), 1.6, 0.6, "z", "steel2")            # hatch, sight, aerial
    m.block(-3.6, -2.4, 17.4, -1, 0.4, 19.4, "gunmetal", 0.4)
    m.box(-3.2, -2.8, 18, -1.4, -2, 18.9, "helix_cyan")
    m.bar((4, 4.4, 17), (4, 4.4, 23), 0.3, "steel2")
    m.block(6, 3, 3, 9, 7, 6.6, "olive2", 0.5, top="olive")          # an ammunition box, its belt
    m.bar((6.4, 4, 6.6), (5, 3, 11.4), 0.6, "brass")
    m.anchor("muzzle", 0, -15, 13)
    return m


def uplink():
    m = V.Model(30, 30, 56)
    pad(m, 13.5, 13.5)
    X, Y, Z = grid(m)

    def at(z):
        return 9 * (1.0 - (z - 2) / 50.0)
    lv = (2, 10, 18, 26, 33)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.block(sx * 9 - 1.6, sy * 9 - 1.6, 1.5, sx * 9 + 1.6, sy * 9 + 1.6, 2.6, "gunmetal2", 0.4)
            m.bar((sx * at(2), sy * at(2), 2), (sx * at(33), sy * at(33), 33), 0.6, "steel")
    for lo, hi in zip(lv, lv[1:]):
        a, b = at(lo), at(hi)
        for s in (-1, 1):
            m.bar((-b, s * b, hi), (b, s * b, hi), 0.42, "steel2")
            m.bar((s * b, -b, hi), (s * b, b, hi), 0.42, "steel2")
            for t in (-1, 1):
                m.bar((-t * a, s * a, lo), (t * b, s * b, hi), 0.32, "steel2")
                m.bar((s * a, -t * a, lo), (s * b, t * b, hi), 0.32, "steel2")
    m.block(-5, -5, 33, 5, 5, 34, "steel2", 0.6)                     # the platform
    rail(m, [(-4.6, -4.6), (4.6, -4.6), (4.6, 4.6), (-4.6, 4.6), (-4.6, -4.6)], 34, 37)
    m.block(-2.4, -2.4, 34, 2.4, 2.4, 37, "gunmetal", 0.6)
    m.cylinder((0, 0, 37), 1.4, 3, "z", "steel2")
    c, n = np.array((0.0, -1.0, 43.0)), np.array((0.0, -0.64, 0.77))                          # the dish looks up and south
    P = np.stack((X - c[0], Y - c[1], Z - c[2]), -1)
    along = P @ n
    r = np.sqrt(np.maximum((P ** 2).sum(-1) - along ** 2, 0))
    a = np.arctan2(X - c[0], P @ np.cross(n, (1.0, 0, 0))) / TAU
    bowl = (r < 11) & (np.abs(along + 2.2 - r * r * 0.045) < 0.55)
    m.fill(bowl, "white2")
    m.fill(bowl & (np.mod(a * 12 + 0.5, 1) < 0.06) & (r > 2), "steel")
    m.fill(bowl & (np.abs(r - 6) < 0.3), "steel")
    m.fill((r < 11.4) & (r > 10.5) & (np.abs(along + 2.2 - r * r * 0.045) < 0.8), "steel2")
    m.fill((r < 2.4) & (along < -2) & (along > -4.6), "gunmetal")
    tip = c + n * 6.6
    for k in range(3):
        t = k * TAU / 3 + 0.5
        e = c + n * 1.6 + 8.6 * (math.cos(t) * np.array((1.0, 0, 0)) + math.sin(t) * np.cross(n, (1.0, 0, 0)))
        m.bar(e, tip, 0.35, "steel2")
    m.bar(tip - n * 0.6, tip + n * 0.9, 1.0, "gunmetal")
    m.bar(tip - n * 1.4, tip - n * 0.7, 0.8, "teal_glow")
    m.bar((3.6, 3.6, 37), (3.6, 3.6, 53), 0.4, "steel2")             # aerial with its beacon
    for z in (47, 49.4):
        m.bar((1.6, 3.6, z), (5.6, 3.6, z), 0.3, "steel2")
    m.dot(3.6, 3.6, 53.6, "lamp_red", 0.8)
    m.block(-5, -12, 1.5, 3, -7, 8, "white", 0.6, top="steel2")      # the radio cabinet
    m.sink(-4, -1.4, 2.6, 7, -12, 0.5, "white2")
    grille(m, -0.6, 2.2, 2.6, 4.6, -12)
    m.sink(-0.6, 2.2, 5.4, 7, -12, 0.5, "teal_glow_dim")
    m.bar((-1, -7, 6), (0, 0, 33), 0.45, "hazard_k")
    m.anchor("lamp", 3.6, 3.6, 53)
    return m


def lab():
    m = V.Model(150, 40, 40, LONG)
    X, Y, Z = grid(m)
    pad(m, 74.5, 19.5, "ter_conc", "ter_conc2", step=12)
    # a patched prefab: mismatched wall panels, blacked-out windows
    m.block(-68, -13, 1.5, -10, 15, 18, "gunmetal", 1.0)
    cols = ("olive2", "rust2", "gunmetal", "olive2", "rust", "olive")
    for i, wx in enumerate(range(-68, -10, 10)):
        c = cols[i]
        m.box(wx + 0.4, -13.7, 2 + (i % 2) * 0.7, wx + 9.4, -12.4, 17.2 - (i % 3) * 0.7, c)
        for x in np.arange(wx + 1.8, wx + 9, 2.0):
            m.box(x, -13.7, 3, x + 0.7, -13, 17, {"rust": "rust2", "rust2": "rusty", "olive": "olive2", "olive2": "olive", "gunmetal": "steel2"}[c], only_solid=True)
        for z in (3.4, 15.4):
            for x in (wx + 1, wx + 8.8):
                m.dot(x, -13.8, z, "bare_metal", 0.6)
    m.block(-69, -14, 18, -9, 16, 19.6, "dark", 1.0)
    m.fill((np.abs(X + 39) < 29.4) & (np.abs(Y - 1) < 14) & (Z > 18.9) & (Z < 19.7) & (np.mod(X + 200, 4) < 0.9), "gunmetal2", only_solid=True)
    m.box(-52, 2, 19.6, -40, 10, 20.4, "blue2")                      # a tarp over the leak, tyres on it
    for x, y in ((-50, 4), (-42, 8)):
        q = np.hypot(X - x, Y - y)
        m.fill((q < 2.2) & (q > 0.9) & (Z > 20.3) & (Z < 21.8), "hazard_k")
    m.box(-61, -14.8, 1.5, -51, -13, 13.4, "steel2")                 # steel door, a bar across
    m.box(-60, -14.8, 1.5, -52, -14, 12.4, 0)
    m.box(-60, -14, 1.5, -52, -13.3, 12.4, "gunmetal2")
    m.box(-60.6, -14.8, 6.4, -51.4, -14, 7.4, "rusty")
    m.box(-57, -14.8, 9.4, -55, -13.6, 10.4, "green_glow")
    for wx in (-46, -30):                                            # boarded windows leaking green
        m.box(wx - 0.7, -14.4, 8.4, wx + 10.7, -13, 13.7, "steel2")
        m.box(wx, -14.8, 9, wx + 10, -13.4, 13, "green_glow")
        for z in (9, 10.6, 12):
            m.box(wx - 0.4, -15.2, z, wx + 10.4, -14, z + 0.9, "bark2")
    m.block(-63, -4, 19.6, -53, 5, 23, "steel2", 0.7)
    fan(m, -58, 0.5, 23, 3.8)
    m.bar((-24, 6, 19), (-24, 6, 27), 2.4, "gunmetal2")              # a crooked stack
    m.bar((-24, 6, 26), (-22, 6, 34), 2.2, "gunmetal")
    m.cylinder((-24, 6, 25), 2.9, 1.2, "z", "rusty")
    m.cylinder((-22, 6, 33.4), 3, 1.2, "z", "umbra_violet")
    m.bar((-24, 6, 26), (-32, 12, 19.6), 0.5, "steel2")
    # sealed grow vats in a row under lamp bars
    rnd = random.Random(6)
    for vx in (-2, 14, 30):
        r, a = np.hypot(X - vx, Y), np.arctan2(Y, X - vx) / TAU
        m.cylinder((vx, 0, 1.5), 7, 1.6, "z", "gunmetal")
        m.cylinder((vx, 0, 3), 6.3, 11, "z", "umbra_violet")
        glass = (r < 6.3) & (Z > 3) & (Z < 14)
        for k in range(26):                                          # plants pressed against the glass
            t, z = rnd.uniform(-0.5, 0.02), rnd.uniform(4, 11.5)
            d = np.hypot((np.mod(a - t + 0.5, 1) - 0.5) * TAU * 6, (Z - z) * 1.1)
            m.fill(glass & (r > 5.4) & (d < rnd.uniform(1.0, 1.9)), rnd.choice(("leaf1", "leaf3", "leaf2", "green_glow")))
        for t in range(6):
            x, y = vx + math.cos(t * TAU / 6 + 0.52) * 6.4, math.sin(t * TAU / 6 + 0.52) * 6.4
            m.bar((x, y, 3), (x, y, 14), 0.6, "steel2")
        m.cylinder((vx, 0, 13.6), 7, 1.5, "z", "white2")
        m.cylinder((vx, 0, 15), 6.4, 1.9, "z", "steel", r2=3)
        m.cylinder((vx, 0, 16.6), 1.4, 1.4, "z", "gunmetal")
        m.bar((vx + 4, 4.6, 14), (vx + 8, 7, 3), 0.8, "pipe")
    m.bar((-8, 7, 3), (42, 7, 3), 0.9, "pipe")
    m.box(-8, -0.8, 22, 38, 0.8, 23.4, "steel2")
    for lx in (-2, 14, 30):
        m.block(lx - 5, -2.4, 20.8, lx + 5, 2.4, 22.2, "gunmetal2", 0.6)
        m.box(lx - 4, -2, 20, lx + 4, 2, 20.8, "green_glow")
        m.box(lx - 4, -2.8, 20.8, lx + 4, -2, 21.6, "green_glow")
    for px in (-8, 38):
        m.bar((px, 0, 1.5), (px, 0, 22), 0.8, "steel")
        m.bar((px, 0, 16), (px + (3 if px < 0 else -3), 0, 22), 0.6, "steel2")
    m.sag((-10, 0, 19), (-8, 0, 22.6), 0, 0.5, "hazard_k")
    # the cook still: a copper boiler, its coil and a cold tub
    m.cylinder((50, -2, 1.5), 5.4, 2, "z", "gunmetal2")
    m.box(47.4, -8, 2, 52.6, -5.4, 4.6, "fire_orange")
    m.cylinder((50, -2, 3.5), 5, 7.5, "z", "copper")
    m.cylinder((50, -2, 7), 5.4, 0.9, "z", "rusty")
    m.ellipsoid((50, -2, 11), (5, 5, 4), "copper")
    m.cylinder((50, -2, 14), 1.5, 4, "z", "gunmetal2")
    m.bar((50, -2, 18), (60, -2, 16), 0.9, "copper")
    m.block(56.6, -7.4, 1.5, 63.4, 3.4, 8, "gunmetal", 1.0)
    m.box(57.4, -6.6, 7.2, 62.6, 2.6, 9, 0)
    m.box(57.4, -6.6, 6.6, 62.6, 2.6, 7.3, "helix_cyan")
    for y in (-5, -2.4, 0.2):
        m.bar((58.4, y, 8), (61.6, y, 8), 0.6, "copper")
    m.bar((60, -2, 16), (60, -2, 8), 0.8, "copper")
    m.bar((63, -5, 4), (66, -7, 3), 0.6, "copper")
    for x, y in ((67, -8), (70.6, -6.6), (68.6, -11)):               # jars of it
        m.cylinder((x, y, 1.5), 1.5, 3.2, "z", "umbra_violet")
        m.cylinder((x, y, 4.6), 1.1, 0.8, "z", "steel2")
    # a crate stack under a tarp
    for x, y, z, c in ((62, 4, 1.5, "olive"), (67.6, 4, 1.5, "olive2"), (62, 10, 1.5, "olive2"), (67.6, 10, 1.5, "olive"), (65, 7, 7, "olive")):
        m.block(x, y, z, x + 5, y + 5, z + 5.4, c, 0.6)
        m.box(x - 0.2, y - 0.4, z + 2, x + 5.2, y + 0.4, z + 3, "steel2")
    h = np.minimum(13.6, 9.4 + 5 * np.clip(1.6 - np.maximum(np.abs(X - 67.4) / 5.4, np.abs(Y - 9.8) / 5.0), 0, 1)) + 0.4 * np.sin(X * 1.7) * np.sin(Y * 1.4)
    tarp = (np.abs(X - 67.4) < 6.4) & (Y > 5.4) & (Y < 16) & (np.abs(Z - h) < 0.7)
    m.fill(tarp, "umbra_black2")
    m.bar((61.4, 10, 9.4), (73, 10, 9.4), 0.5, "ochre")
    m.anchor("lights", 0, -13, 16)
    return m


MODELS = {"vx_hs_" + f.__name__: f for f in (terminal, drill, silo, refinery, geo, lifesup, garage, turret, uplink, lab)}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or MODELS:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
