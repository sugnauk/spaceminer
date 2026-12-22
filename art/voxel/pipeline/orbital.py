"""Satellites and orbital debris (voxel), cut up with the salvage beam:
godot/src/careers/orbit_junk.gd. Run from the repo root:

    python3 art/voxel/pipeline/orbital.py [comms eye weather power defence probe
                                           panel dish truss tank ... bits]

vx_junk_sat_<kind>       a dead satellite: cells missing, scorched, lamps out
vx_junk_sat_<kind>_on    the same one still in service, strobe lit; _off is
                         the same with the strobe between flashes
vx_junk_<piece>          a loose piece of a ship, station or satellite
vx_junk_bit_0..5         scraps too small to cut, drifting round a field
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from wreckage import fbm, points  # noqa: E402

FINE = 0.6
TAU = 2 * np.pi
LIVE = ["comms", "eye", "weather"]          # the kinds that also fly in service


def model(sx, sy, sz):
    m = V.Model(sx, sy, sz)
    m.extra["fine"] = FINE
    m.extra["true_shade"] = True
    return m, points(m)


def box(p, c, h, r=0.8):
    q = np.abs(p - np.array(c)) - np.array(h) + r
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) <= r


def rod(p, a, b, r, r2=None):
    a, b = np.array(a, float), np.array(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) <= r + ((r if r2 is None else r2) - r) * t


def turn(p, c, yaw=0.0, tilt=0.0, roll=0.0):
    """Coordinates in a frame at c: yaw about z, tilt about y, roll about x."""
    q = p - np.array(c)
    x = q[..., 0] * np.cos(yaw) + q[..., 1] * np.sin(yaw)
    y = -q[..., 0] * np.sin(yaw) + q[..., 1] * np.cos(yaw)
    z = q[..., 2]
    x, z = x * np.cos(tilt) + z * np.sin(tilt), -x * np.sin(tilt) + z * np.cos(tilt)
    y, z = y * np.cos(roll) + z * np.sin(roll), -y * np.sin(roll) + z * np.cos(roll)
    return np.stack([x, y, z], -1)


def foil(m, s, p, seed=1, a="gold", b="gold2", c="brass"):
    """Crinkled gold insulation blanket."""
    n = fbm(p / 2.6 + 30, seed, 2)
    m.fill(s, a)
    m.fill(s & (n > 0.5), b)
    m.fill(s & (n > 0.68), c)


def cells(m, q, hx, hy, cell=6.0, dead=0.0, seed=3, th=0.9):
    """A solar panel lying in q's xy plane: cells, grid lines, a metal frame.
    `dead` is the share of cells that are gone (the frame shows through)."""
    x, y, z = q[..., 0], q[..., 1], q[..., 2]
    slab = (np.abs(x) <= hx) & (np.abs(y) <= hy) & (np.abs(z) <= th)
    nx, ny = max(1, round(2 * hx / cell)), max(1, round(2 * hy / cell))
    ux, uy = (x + hx) / (2 * hx) * nx, (y + hy) / (2 * hy) * ny
    line = (np.abs(ux - np.round(ux)) * 2 * hx / nx < 0.5) | (np.abs(uy - np.round(uy)) * 2 * hy / ny < 0.5)
    lost = np.random.default_rng(seed).random((nx, ny)) < dead
    gone = lost[np.clip(ux.astype(int), 0, nx - 1), np.clip(uy.astype(int), 0, ny - 1)]
    edge = (np.abs(x) > hx - 1.3) | (np.abs(y) > hy - 1.3)
    m.fill(slab, "solar")
    m.fill(slab & line, "solar_line")
    m.carve(slab & gone & ~line & ~edge)
    m.fill(slab & edge, "radiator")
    return slab


def bowl(m, q, r, deep, mat="white", back="steel2", th=1.6):
    """A dish opening along q's +z, its middle at the origin."""
    d = np.hypot(q[..., 0], q[..., 1])
    h = q[..., 2] - deep * (d / r) ** 2
    s = (d <= r) & (np.abs(h) <= th)
    m.fill(s, mat)
    m.fill(s & (h < -0.3), back)
    a = np.arctan2(q[..., 1], q[..., 0])
    m.fill(s & (h >= -0.3) & (np.abs((a / (TAU / 10)) % 1 - 0.5) < 0.05) & (d > 3), "white2" if mat == "white" else back)
    m.fill(s & (d > r - 1.4), "radiator")
    return s


def bars(m, p, a, b, w, n, mat="steel", r=0.75):
    """A square lattice boom from a to b, w wide, n bays."""
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    u = np.cross(d, [0, 0, 1.0])
    u /= np.linalg.norm(u)
    v = np.cross(d, u)
    c = [(-w, -w), (w, -w), (w, w), (-w, w)]
    at = lambda t, k: a + (b - a) * t + u * c[k % 4][0] + v * c[k % 4][1]
    for k in range(4):
        m.fill(rod(p, at(0, k), at(1, k), r), mat)
        for i in range(n):
            m.fill(rod(p, at(i / n, k), at((i + 1) / n, k + 1), r * 0.8), "steel2")
            m.fill(rod(p, at(i / n, k), at(i / n, k + 1), r * 0.8), mat)


def wear(m, p, seed):
    """Years adrift: a little scorching, dirt in speckles, bare metal nicks."""
    solid = m.g != 0
    n = fbm(p / 7.0 + 40, seed, 3)
    pit = fbm(p / 1.5 + 11, seed + 9, 1)
    cell = np.isin(m.g, [V.M["solar"], V.M["solar_line"]])
    dirt = solid & ~cell
    m.fill(dirt & (n > 0.54) & (pit > 1.62 - 1.6 * n), "grime")
    m.fill(dirt & (n > 0.74), "soot")
    m.fill(dirt & (n < 0.4) & (pit > 0.74), "bare_metal")


def lamp(m, p, c, on, hot="lamp_red", cold="war_red2", r=1.7):
    m.fill(box(p, c, (r, r, r), 1.2), hot if on else cold)


# ------------------------------------------------------------------ satellites


def sat_comms(dead, on):
    m, p = model(146, 54, 38)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    for s in (-1, 1):
        bars(m, p, (s * 13, 0, 12), (s * 24, 0, 12), 2.0, 2)
        q = turn(p, (s * 47, 0, 12), 0, 0, 0.22)
        cells(m, q, 23, 15, 6.0, 0.24 if dead and s > 0 else (0.08 if dead else 0), 5 + s)
        m.fill(box(turn(p, (s * 47, 0, 12), 0, 0, 0.22), (0, 0, -1), (24, 1.2, 1.2)), "steel")
    if dead:                                                  # one wing's end torn off
        m.carve((x > 58 + 9 * fbm(p / 6 + 9, 4, 2)) & (y > -4))
    bus = box(p, (0, 0, 11), (13, 14, 10), 1.5)
    foil(m, bus, p, 2)
    m.fill(bus & (np.abs(z - 11) < 1.0), "gunmetal")
    for k in (-1, 1):
        m.fill(box(p, (0, k * 14, 11), (8, 1.6, 6)), "white2")
        for i in range(4):
            m.fill(box(p, (-6 + i * 4, k * 15.2, 11), (0.7, 1.0, 5), 0.3), "gunmetal")
        m.fill(rod(p, (k * 9, k * 12, 20), (k * 9, k * 12, 30), 0.8), "bare_metal")
        lamp(m, p, (k * 9, k * 12, 31), on)
    q = turn(p, (0, 0, 25), 0.4, 0.25)
    m.fill(rod(p, (0, 0, 20), (0, 0, 25), 3), "gunmetal")
    bowl(m, q, 18, 5)
    if dead:
        m.carve((q[..., 2] > 0) & (q[..., 0] > 5 + 5 * fbm(p / 5 + 5, 8, 2)) & (q[..., 1] > 6) & (z > 20))
    for k in range(3):
        a = k * TAU / 3
        m.fill(rod(q, (12 * np.cos(a), 12 * np.sin(a), 3), (0, 0, 11), 0.7), "steel")
    m.fill(box(q, (0, 0, 11), (2.2, 2.2, 2)), "orange")
    return m, p


def sat_eye(dead, on):
    m, p = model(104, 100, 40)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    q = turn(p, (0, 0, 17), 0, 0)
    r = np.hypot(q[..., 1], q[..., 2])
    tube = (r <= 14) & (np.abs(x) <= 40)
    m.fill(tube, "white")
    m.fill(tube & (x < -14), "gunmetal")
    foil(m, tube & (x < -20) & (x > -36), p, 4)
    a = np.arctan2(q[..., 2], q[..., 1])
    m.fill(tube & (x > -14) & (r > 12.6) & (np.abs((x + 100) % 11 - 5.5) > 4.9), "steel2")
    m.fill(tube & (x > -14) & (r > 12.6) & (np.abs((a / (TAU / 8)) % 1 - 0.5) < 0.05), "steel2")
    m.fill(tube & (np.abs(x - 12) < 2.6), "blue")
    m.carve((r <= 11.5) & (x > 16))                           # the telescope's mouth
    m.fill((r <= 11.5) & (np.abs(x - 16) < 1.4), "glass")
    m.fill((r <= 5) & (np.abs(x - 17) < 1.4), "helix_cyan" if on or not dead else "dark")
    # the lid stands open over the mouth
    lid = turn(p, (41, 0, 32), 0, -0.9)
    s = (np.hypot(lid[..., 0], lid[..., 1]) < 13.5) & (np.abs(lid[..., 2]) < 1.1)
    if not dead:
        m.fill(s, "white2")
        m.fill(s & (lid[..., 2] < 0), "gunmetal")
    for k in (-1, 1):
        m.fill(rod(p, (-4, k * 12, 17), (-4, k * 24, 17), 1.4), "steel")
        w = turn(p, (-4, k * 35, 17), 0, 0.18)
        cells(m, w, 20, 11, 5.6, 0.3 if dead and k < 0 else (0.07 if dead else 0), 8 + k)
        if not (dead and k > 0):
            m.fill(rod(p, (-34, k * 8, 24), (-46, k * 22, 30), 0.8), "bare_metal")
            d = turn(p, (-46, k * 22, 30), 0, 0)
            bowl(m, d, 6, 2.5)
    if dead:
        m.carve((y < -36 - 8 * (fbm(p / 5 + 3, 12, 2) - 0.5)) & (x < 2))
        m.carve(tube & (fbm(p / 6 + 3, 31, 2) > 0.66) & (r > 11) & (x > -10))
    lamp(m, p, (-4, 0, 32.5), on)
    lamp(m, p, (-38, 0, 29), on, "lamp_white", "steel2", 1.4)
    return m, p


def sat_weather(dead, on):
    m, p = model(84, 84, 44)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    d, a = np.hypot(x, y), np.arctan2(y, x)
    # a spinning drum wrapped in solar cells
    drum = (d <= 25) & (z > 5) & (z < 27)
    m.fill(drum, "gunmetal")
    skin = drum & (d > 23.4)
    m.fill(skin, "solar")
    m.fill(skin & ((np.abs((a / (TAU / 24)) % 1 - 0.5) > 0.42) | (np.abs((z - 5) % 5.5 - 2.75) > 2.2)), "solar_line")
    m.fill((d <= 26) & (np.abs(z - 27) < 1.2), "radiator")
    m.fill((d <= 26) & (np.abs(z - 5) < 1.2), "radiator")
    top = (d <= 23) & (z >= 26.5) & (z < 28.5)
    foil(m, top, p, 6)
    m.fill(top & (np.abs((a / (TAU / 8)) % 1 - 0.5) < 0.06), "gunmetal")
    for k in range(8):
        b = k * TAU / 8 + 0.2
        m.fill(box(turn(p, (17 * np.cos(b), 17 * np.sin(b), 29), b), (0, 0, 0), (3, 2, 1.6)), ["white2", "steel2", "blue2"][k % 3])
    # the still middle: scanners and a crown of feelers
    m.fill((d <= 9) & (z > 27) & (z < 35), "white")
    m.fill((d <= 9.3) & (np.abs(z - 31) < 1.1), "orange")
    m.fill((d <= 6.5) & (z >= 34) & (z < 38), "gunmetal")
    m.fill((d <= 4) & (z >= 37) & (z < 39.5), "helix_cyan" if not dead else "glass")
    for k in range(4):
        b = k * TAU / 4 + 0.6
        if dead and k == 1:
            continue
        e = (39 * np.cos(b), 39 * np.sin(b), 18)
        m.fill(rod(p, (24 * np.cos(b), 24 * np.sin(b), 16), e, 0.9), "bare_metal")
        m.fill(box(turn(p, e, b), (0, 0, 0), (2.6, 2.6, 2.0)), "white2")
        lamp(m, p, (e[0], e[1], 21), on and k % 2 == 0, "lamp_red", "war_red2", 1.3)
    if dead:
        hole = np.linalg.norm(p - np.array((20, -14, 20)), axis=-1) + 5 * fbm(p / 3 + 9, 14, 2)
        m.carve(hole < 14)
        m.fill((m.g != 0) & (hole < 17), "soot")
    return m, p


def sat_power(dead, on):
    m, p = model(150, 92, 30)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    bars(m, p, (-70, 0, 10), (70, 0, 10), 2.4, 14)
    n = 0
    for sx in (-52, -26, 26, 52):
        for sy in (-1, 1):
            n += 1
            if dead and n in (3, 8):
                continue
            q = turn(p, (sx, sy * 23, 11), 0.13 if dead and n == 5 else 0.0, 0.3 if dead and n == 5 else 0.0, 0.12 * sy)
            cells(m, q, 11.5, 18, 5.8, [0, .1, .3, .05, .4, .15, .05, .3, .1][n] if dead else 0, 20 + n)
            m.fill(rod(p, (sx, sy * 3, 10), (sx, sy * 6, 10), 1.6), "steel")
    hub = (np.hypot(x, y) <= 13) & (z > 2) & (z < 20)
    m.fill(hub, "opt_yellow")
    m.fill(hub & (z > 18), "gunmetal")
    m.fill(hub & (np.abs(z - 8) < 2) & ((np.arctan2(y, x) * 13 + z) % 6 < 3), "hazard_k")
    q = turn(p, (0, 0, 22), 0.7, 0.2)
    bowl(m, q, 11, 4, "copper", "opt_iron")
    m.fill(rod(q, (0, 0, 0), (0, 0, 7), 1.6, 0.8), "bare_metal")
    lamp(m, p, (0, -14, 14), on, "lamp_amber", "ochre2")
    return m, p


def sat_defence(dead, on):
    m, p = model(120, 88, 36)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax, ay = np.abs(x), np.abs(y)
    body = (np.maximum(ax, ax * 0.5 + ay * 0.9) <= 22) & (z > 5) & (z < 24)
    m.fill(body, "war_gun")
    m.fill(body & (z > 22), "war_gun2")
    m.fill(body & (np.abs(z - 14) < 1.5), "war_red")
    deck = box(p, (0, 0, 24), (13, 11, 3), 1.5)
    m.fill(deck, "gunmetal")
    # twin guns on a turret
    m.fill((np.hypot(x, y) < 10) & (z > 24) & (z < 30), "war_gun")
    m.fill((np.hypot(x, y) < 10.4) & (np.abs(z - 28) < 0.8), "steel2")
    for k in (-1, 1):
        L = 44 if not (dead and k > 0) else 24
        m.fill(rod(p, (4, k * 5, 28), (L, k * 5, 28), 2.0), "gunmetal")
        m.fill(rod(p, (L - 5, k * 5, 28), (L, k * 5, 28), 2.9), "bare_metal")
        # armoured six-sided panels on arms
        m.fill(rod(p, (0, k * 18, 13), (0, k * 27, 13), 2.0), "steel2")
        q = turn(p, (0, k * 34, 13), 0, 0, 0.1 * k)
        hx, hy = np.abs(q[..., 0]), np.abs(q[..., 1])
        plate = (np.maximum(hy, hy * 0.5 + hx * 0.5) <= 9.5) & (np.abs(q[..., 2]) <= 1.2)
        m.fill(plate, "war_gun2")
        ln = (np.abs((q[..., 0] + 60) % 6 - 3) > 2.5) | (np.abs((q[..., 1] + 60) % 6 - 3) > 2.5)
        m.fill(plate & ~ln, "solar")
        m.fill(rod(p, (-18, k * 9, 16), (-44, k * 13, 16), 2.4), "opt_iron")      # radiators
        m.fill(box(turn(p, (-40, k * 13, 16), 0, 0), (0, 0, 0), (12, 5, 1.1)), "radiator")
        m.fill(box(p, (-40, k * 13, 17), (11, 0.7, 1.2), 0.3), "gunmetal")
    m.fill(box(p, (16, 0, 19), (3, 4, 2)), "red_glow_dim" if not dead else "glass")
    m.fill(box(p, (-8, 0, 28), (3, 6, 3)), "steel2")
    if dead:
        hole = np.linalg.norm(p - np.array((-10, -14, 20)), axis=-1) + 6 * fbm(p / 3 + 9, 15, 2)
        m.carve(hole < 13)
        m.fill((m.g != 0) & (hole < 16.5), "soot")
    lamp(m, p, (-18, 0, 25), on)
    return m, p


def sat_probe(dead, on):
    m, p = model(116, 84, 46)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    c = np.array((0, 0, 21))
    d = np.linalg.norm(p - c, axis=-1)
    ball = d <= 17
    m.fill(ball, "helix_white2")
    m.fill(ball & (np.abs(z - 21) < 1.6), "gunmetal")
    a = np.arctan2(y, x)
    m.fill(ball & (d > 15.6) & (np.abs((a / (TAU / 8)) % 1 - 0.5) < 0.035), "steel2")
    m.fill(ball & (d > 15.6) & (np.abs(z - 32) < 0.7), "steel2")
    foil(m, ball & (z < 14), p, 9)
    for k in range(4):
        b = [2.6, 3.0, -2.6, -3.0][k]
        L = 50 if not (dead and k == 1) else 30
        m.fill(rod(p, (12 * np.cos(b), 12 * np.sin(b), 24), (L * np.cos(b), L * np.sin(b), 16 + 5 * (k % 2)), 1.1, 0.7), "bare_metal")
    m.fill(rod(p, (12, 0, 21), (34, 0, 21), 1.6), "steel")         # the instrument boom
    m.fill(box(p, (38, 0, 21), (6, 5, 4)), "white2")
    m.fill(box(p, (44, 0, 21), (1.4, 3, 2.4)), "glass")
    m.fill(box(p, (30, 0, 24), (2, 7, 1.4)), "orange")
    for k in (-1, 1):
        q = turn(p, (0, k * 28, 19), 0, 0, 0.15 * k)
        m.fill(rod(p, (0, k * 15, 20), (0, k * 21, 19), 1.4), "steel")
        cells(m, q, 9, 10, 5, 0.25 if dead else 0, 30 + k)
    m.fill((np.linalg.norm(p - np.array((0, 0, 37)), axis=-1) < 5), "glass")
    m.fill((np.hypot(x, y) < 6.2) & (np.abs(z - 36) < 1.2), "brass")
    if dead:
        hole = np.linalg.norm(p - np.array((9, 9, 34)), axis=-1) + 4 * fbm(p / 3 + 9, 16, 2)
        m.carve(hole < 9)
        m.fill((m.g != 0) & (hole < 12), "soot")
    lamp(m, p, (0, -16, 27), on, "lamp_green", "leaf2")
    return m, p


SATS = {"comms": sat_comms, "eye": sat_eye, "weather": sat_weather, "power": sat_power, "defence": sat_defence, "probe": sat_probe}


# ---------------------------------------------------------------- loose pieces


def torn(m, p, axis, at, seed, amp=9.0, sign=1, glow=False):
    """Rip everything past `at` off along an axis, the edge ragged and burnt."""
    e = at + amp * (fbm(p / 5.0 + 20, seed, 2) - 0.5)
    c = p[..., axis] * sign
    m.carve(c > e)
    m.fill((m.g != 0) & (c > e - 2.2), "soot")
    m.fill((m.g != 0) & (c > e - 1.0), "bare_metal")


def panel():
    m, p = model(74, 46, 16)
    q = turn(p, (0, 0, 7), 0.05, 0.08, 0.12)
    cells(m, q, 34, 17, 6.0, 0.28, 41)
    m.fill(box(q, (0, 0, -1.6), (34, 1.4, 1.2)), "steel")
    for k in (-20, 0, 20):
        m.fill(box(q, (k, 0, -1.6), (1.0, 17, 1.0)), "steel2")
    torn(m, p, 0, 22, 42, 26)
    m.fill(rod(p, (-36, 0, 6), (-28, 0, 6), 2.4), "orange2")
    return m, p


def dish():
    m, p = model(60, 60, 30)
    q = turn(p, (0, 0, 9), 0.3, 0.28, 0.1)
    bowl(m, q, 26, 10, th=1.5)
    d = np.hypot(q[..., 0], q[..., 1])
    m.fill((np.abs(d - 13) < 0.8) & (np.abs(q[..., 2] - 10 * (d / 26) ** 2 - 1) < 1.2), "steel2")
    for k in range(3):
        if k != 1:
            a = k * TAU / 3 + 0.5
            m.fill(rod(q, (18 * np.cos(a), 18 * np.sin(a), 5), (0, 0, 17), 0.9), "steel")
    m.fill(box(q, (0, 0, 17), (3, 3, 2.6)), "war_red")
    a = np.arctan2(q[..., 1], q[..., 0])
    cut = (a > -1.5) & (a < -0.2 + 0.9 * (fbm(p / 5 + 2, 44, 2) - 0.5)) & (d > 7 + 9 * fbm(p / 4 + 7, 45, 2))
    m.carve(cut)
    return m, p


def truss():
    m, p = model(86, 34, 26)
    bars(m, p, (-40, -4, 12), (40, 4, 12), 6.0, 7, "radiator", 1.2)
    for i, c in enumerate([-24, 2, 21]):
        m.fill(box(p, (c, c * 0.1, 12), (4.5, 5, 4)), ["orange", "white2", "gunmetal"][i])
    m.fill(rod(p, (-38, 3, 18), (30, 9, 18), 1.0), "copper")
    m.fill(rod(p, (30, 9, 18), (36, 14, 14), 1.0), "copper")
    torn(m, p, 0, 32, 47, 20)
    return m, p


def tank():
    m, p = model(66, 36, 34)
    x = p[..., 0]
    r = np.hypot(p[..., 1], p[..., 2] - 16)
    a = np.arctan2(p[..., 2] - 16, p[..., 1])
    prof = 14 * np.sqrt(np.clip(1 - (np.maximum(np.abs(x) - 15, 0) / 13) ** 2, 0, 1))
    s = (r <= prof) & (np.abs(x) < 28)
    m.fill(s, "white")
    m.fill(s & (np.abs(np.abs(x) - 14) < 1.8), "steel2")
    m.fill(s & (np.abs(x) < 3.4), "orange")
    m.fill(s & (np.abs(x) < 3.4) & ((a * 14 + x) % 6 < 2.6), "hazard_k")
    m.fill(s & (r > 12.7) & (np.abs(np.abs(x) - 8.5) < 0.5), "steel2")
    m.fill(rod(p, (27, 0, 16), (32, 0, 16), 2.4), "brass")
    for k in range(4):
        b = k * TAU / 4 + 0.8
        m.fill(rod(p, (-16, 15 * np.cos(b), 16 + 13.6 * np.sin(b)), (18, 15 * np.cos(b), 16 + 13.6 * np.sin(b)), 0.9), "copper")
    m.fill(rod(p, (-27, 0, 16), (-31, 5, 19), 1.4), "pipe")
    return m, p


def engine():
    m, p = model(64, 44, 42)
    x = p[..., 0]
    r = np.hypot(p[..., 1], p[..., 2] - 20)
    a = np.arctan2(p[..., 2] - 20, p[..., 1])
    prof = np.interp(x, [-30, -26, -4, 6, 10], [19, 18.6, 13, 6, 6])
    bell = (x > -30) & (x < 8) & (r <= prof)
    m.fill(bell, "opt_iron")
    m.fill(bell & (r > prof - 1.6) & (np.abs((a / (TAU / 26)) % 1 - 0.5) < 0.16), "heat_gold")
    m.fill(bell & (x < -24), "heat_blue")
    m.carve((x > -31) & (x < 3) & (r <= prof - 2.6))
    m.fill((np.abs(x - 3) < 1.2) & (r < 6), "soot")
    for k in (-17, -8):
        m.fill((np.abs(x - k) < 1.1) & (r > prof - 1) & (r <= prof + 1.2), "bare_metal")
    m.fill((x >= 7) & (x < 20) & (r < 9.5), "gunmetal")
    m.fill((np.abs(x - 13) < 1.4) & (r < 10.6), "brass")
    for k in range(5):
        b = k * TAU / 5 + 0.4
        o = (np.cos(b), np.sin(b))
        m.fill(rod(p, (18, 8 * o[0], 20 + 8 * o[1]), (-2, 14.5 * o[0], 20 + 14.5 * o[1]), 1.4), ["copper", "pipe"][k % 2])
    m.fill(box(p, (23, 3, 22), (5, 6, 5)), "steel2")
    m.fill(rod(p, (22, -4, 16), (30, -9, 14), 1.6), "pipe")
    return m, p


def plate(k):
    m, p = model(62, 50, 22)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    col = [("white", "white2", "orange"), ("atlas_green", "atlas_green2", "atlas_cream")][k]
    q = turn(p, (0, 0, 4), 0.1 + k, 0.12, -0.08)
    h = q[..., 2] - 9 * (1 - (q[..., 1] / 24) ** 2)              # a curved piece of hull
    out = 21 + 13 * (fbm(np.stack([x, y, 0 * z], -1) / 9 + 30, 50 + k, 2) - 0.3)
    s = (np.abs(h) <= 1.5) & (np.hypot(q[..., 0] * 0.86, q[..., 1]) < out)
    m.fill(s, col[0])
    m.fill(s & ((np.floor((q[..., 0] + 60) / 11) + np.floor((q[..., 1] + 55) / 9)) % 3 == 0), col[1])
    m.fill(s & (np.abs(q[..., 0] - 7) < 2.6), col[2])
    m.fill(s & ((np.abs((q[..., 0] + 60) % 11 - 5.5) > 5.1) | (np.abs((q[..., 1] + 55) % 9 - 4.5) > 4.1)), "gunmetal")
    ribs = (np.abs(h + 3.4) <= 2.2) & (np.hypot(q[..., 0] * 0.86, q[..., 1]) < out + 2.5) & (np.abs((q[..., 0] + 60) % 12 - 6) < 1.2)
    m.fill(ribs, "steel")
    m.fill(s & (np.hypot(q[..., 0] * 0.86, q[..., 1]) > out - 2.0), "soot")
    m.fill(s & (np.hypot(q[..., 0] * 0.86, q[..., 1]) > out - 0.9), "bare_metal")
    if k == 0:
        w = np.hypot(q[..., 0] + 9, q[..., 1])
        m.fill(s & (w < 5), "gunmetal")
        m.fill(s & (w < 3.4), "glass")
    return m, p


def container():
    m, p = model(68, 38, 32)
    dent = 7 * np.exp(-((p[..., 0] - 9) ** 2 + (p[..., 1] + 14) ** 2) / 90)
    q = np.stack([p[..., 0], p[..., 1] - dent, p[..., 2]], -1)
    s = box(q, (0, 0, 14), (30, 13, 11), 1.0)
    m.fill(s, "blue2")
    rib = np.abs((p[..., 0] + 60) % 5 - 2.5) < 1.1
    m.fill(s & rib, "blue")
    m.fill(s & (np.abs(p[..., 0]) > 27.5), "steel2")
    m.fill(s & (np.abs(p[..., 0] + 14) < 5) & (np.abs(p[..., 1]) < 9) & (p[..., 2] > 23), "white2")
    m.carve(box(q, (4, 0, 14), (30, 11.4, 9.4), 0.5) & (p[..., 0] > 2))
    m.carve((p[..., 2] > 21) & (p[..., 0] > 10 + 14 * (fbm(p / 6 + 4, 55, 2) - 0.5)))
    m.fill(box(p, (12, 3, 9), (5, 5, 4)), "opt_yellow2")
    m.fill(box(p, (22, -4, 8), (4, 4, 3)), "rust")
    return m, p


def hab():
    m, p = model(70, 48, 44)
    x = p[..., 0]
    r = np.hypot(p[..., 1], p[..., 2] - 20)
    a = np.arctan2(p[..., 2] - 20, p[..., 1])
    s = (np.abs(x) < 29) & (r <= 19)
    m.fill(s, "white2")
    pan = (np.floor((a + TAU / 2) / (TAU / 12)) + np.floor((x + 60) / 10)) % 4 == 0
    m.fill(s & pan, "white")
    m.fill(s & (r > 17.6) & ((np.abs((x + 60) % 10 - 5) > 4.6) | (np.abs((a / (TAU / 12)) % 1 - 0.5) > 0.45)), "steel2")
    m.fill((np.abs(x + 27) < 2.4) & (r <= 20.4), "gunmetal")
    m.fill((x > -34) & (x < -28) & (r < 11), "steel2")                 # docking collar
    m.fill((x > -34.5) & (x < -32) & (r < 11) & (r > 8.6), "hazard")
    for k in range(3):
        w = np.hypot(x + 14 - k * 12, (a - 1.25) * 19)
        m.fill((r <= 19.6) & (r > 16) & (w < 4), "gunmetal")
        m.fill((r <= 19) & (r > 16) & (w < 2.7), "glass")
    m.fill(box(p, (-4, -5, 39), (9, 4, 2.2)), "radiator")
    inner = (r <= 16.6) & (x > -24)
    m.carve(inner)
    m.fill((r <= 16.6) & (x > -24) & (np.abs(p[..., 2] - 11) < 1.0), "deck")
    for k in (-10, 6):
        m.fill(box(p, (k, 8, 16), (5, 4, 5)) & (r < 17), "opt_iron")
    torn(m, p, 0, 16, 60, 26)
    m.carve((r > 14) & (a > 1.7) & (a < 2.7) & (fbm(p / 6 + 8, 61, 2) > 0.45) & (x > -18))
    return m, p


def arc():
    m, p = model(96, 50, 26)
    x, y, z = p[..., 0], p[..., 1] + 52, p[..., 2]
    d, a = np.hypot(x, y), np.arctan2(y, x) - TAU / 4
    s = (np.abs(d - 60) < 9) & (np.abs(z - 12) < 8) & (np.abs(a) < 0.72)
    m.fill(s, "steel")
    m.fill(s & (np.abs(z - 12) < 2) & (np.abs(d - 60) > 8), "teal")
    seg = np.abs((a + 5) % 0.18 - 0.09) > 0.082
    m.fill(s & seg, "gunmetal")
    top = s & (z > 18.4)
    m.fill(top & (np.abs(d - 60) < 4.5) & ~seg, "white2")
    m.fill(top & (np.abs(np.abs(d - 60) - 6.6) < 0.8), "teal2")
    m.fill(top & (np.abs(d - 60) < 1.8) & (np.abs((a + 5) % 0.36 - 0.18) < 0.07), "glass")
    m.carve((np.abs(d - 60) < 6.6) & (np.abs(z - 12) < 5.6) & (np.abs(a) > 0.45))
    for sg in (-1, 1):
        e = 0.55 + 0.2 * (fbm(p / 5 + 20, 64 + sg, 2) - 0.2)
        m.carve(a * sg > e)
        m.fill((m.g != 0) & (a * sg > e - 0.04), "soot")
        m.fill((m.g != 0) & (a * sg > e - 0.018), "bare_metal")
    return m, p


PIECES = {"panel": panel, "dish": dish, "truss": truss, "tank": tank, "engine": engine,
          "plate_a": lambda: plate(0), "plate_b": lambda: plate(1), "container": container, "hab": hab, "arc": arc}


def bit(k):
    m, p = model(18, 18, 10)
    rng = np.random.default_rng(90 + k)
    q = turn(p, (0, 0, 5), rng.uniform(0, 3), rng.uniform(-.5, .5), rng.uniform(-.5, .5))
    if k == 0:
        cells(m, q, 6, 5, 4, 0.2, 7)
    elif k == 1:
        m.fill(rod(q, (-7, 0, 0), (7, 1, 0), 1.3), "copper")
    elif k == 5:
        m.fill(rod(q, (-7, -2, 0), (6, 0, 0), 1.0), "steel")
        m.fill(rod(q, (0, -1, 0), (3, 6, 0), 1.0), "steel2")
    else:
        s = (np.abs(q[..., 2]) < 1.2) & (np.hypot(q[..., 0], q[..., 1]) < 4 + 6 * fbm(p / 4 + 12, 95 + k, 2))
        m.fill(s, ["", "", "white2", "rusty", "gunmetal"][k])
        m.fill(s & (fbm(p / 3 + 5, 70 + k, 2) > 0.55), "soot")
    return m, p


def crop(m):
    """Cut the grid down to what is in it, keeping the middle in the middle."""
    ii = np.nonzero(m.g)
    hx = int(np.ceil(np.abs(ii[0] + 0.5 - m.cx).max()))
    hy = int(np.ceil(np.abs(ii[1] + 0.5 - m.cy).max()))
    z0, z1 = ii[2].min(), ii[2].max() + 1
    cx, cy = int(m.cx), int(m.cy)
    o = V.Model(2 * min(hx, cx), 2 * min(hy, cy), int(z1 - z0))
    o.g = m.g[max(0, cx - hx):cx + hx, max(0, cy - hy):cy + hy, z0:z1].copy()
    o.extra = m.extra
    return o


def main(only=()):
    def out(name, m):
        crop(m).export("vx_junk_" + name, blend=False, preview=False)
    for i, (k, fn) in enumerate(SATS.items()):
        if only and k not in only:
            continue
        m, p = fn(True, False)
        wear(m, p, 100 + i)
        out("sat_" + k, m)
        if k in LIVE:
            out("sat_%s_on" % k, fn(False, True)[0])
            out("sat_%s_off" % k, fn(False, False)[0])
    for i, (k, fn) in enumerate(PIECES.items()):
        if not only or k in only:
            m, p = fn()
            wear(m, p, 120 + i)
            out(k, m)
    if not only or "bits" in only:
        for k in range(6):
            out("bit_%d" % k, bit(k)[0])


if __name__ == "__main__":
    main(sys.argv[1:])
