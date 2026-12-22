"""Things found in open space (voxel): what you come across between the rocks,
drawn by godot/src/art/finds_fx.gd. Run from the repo root:

    python3 art/voxel/pipeline/spacefinds.py [case pod pilot vein cache ...]

vx_sf_case_<good>    a smuggler's case with its lid up, one per contraband.gd
                     GOODS: what is inside shows and glows
vx_sf_pod(_on)       an escape pod, its strobe dark or lit
vx_sf_pilot(_on)     a stranded pilot still strapped to the ejection seat
vx_sf_cache          a signal cache (open top, lit inside); vx_sf_cache_lid
                     is its lid and dish, which sits CACHE_TOP world units up
vx_sf_vein           a split boulder full of crystals, in the ore's colour
vx_sf_deposit        the same, twice the size, split in three
vx_sf_hideout        a hollowed asteroid with a hangar mouth and a mast
vx_sf_buoy           the survey buoy left at a charted rift
vx_sf_relic          the Concord relic site's dais; _spire stands round it
                     and _core floats over it
vx_sf_rock_0..3      loose rock: the relic's crust, storm debris, shards
vx_sf_meteor_0..3    a burning meteor heading +x with its tail (loops)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from wreckage import fbm, paint_heat, points, spread  # noqa: E402

TAU = 2 * np.pi
ROCKS = ["rock3", "rock2", "rock1", "rock4"]


def model(sx, sy, sz, fine):
    m = V.Model(sx, sy, sz)
    m.extra["fine"] = fine
    m.extra["true_shade"] = True
    return m, points(m)


def rbox(p, c, h, r=1.5):
    """Inside a box of half sizes h round c with corners rounded by r."""
    q = np.abs(p - np.array(c)) - np.array(h) + r
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) <= r


def turn(p, c, yaw=0.0, tilt=0.0):
    """Coordinates in a frame at c turned by yaw (about z) then tilt (about y)."""
    q = p - np.array(c)
    x = q[..., 0] * np.cos(yaw) + q[..., 1] * np.sin(yaw)
    y = -q[..., 0] * np.sin(yaw) + q[..., 1] * np.cos(yaw)
    z = q[..., 2]
    return np.stack([x * np.cos(tilt) + z * np.sin(tilt), y, -x * np.sin(tilt) + z * np.cos(tilt)], -1)


def rod(p, a, b, r, r2=None):
    """Inside a round bar from a to b, radius r tapering to r2."""
    a, b = np.array(a, float), np.array(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) <= r + ((r if r2 is None else r2) - r) * t


def crystal(m, p, base, d, r, length, mat, tip=None):
    """A six-sided crystal growing from base along d, with a pointed end."""
    d = np.array(d, float)
    d /= np.linalg.norm(d)
    u = np.cross(d, [0.3, 0.2, 1.0] if abs(d[2]) < 0.9 else [1.0, 0.2, 0.0])
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    q = p - np.array(base)
    h, a, b = q @ d, q @ u, q @ w
    hexa = np.maximum(np.abs(a), np.abs(a) * 0.5 + np.abs(b) * 0.866)
    rr = r * np.clip((length - h) / (length * 0.35), 0, 1)
    s = (h > -3) & (h < length) & (hexa <= rr)
    m.fill(s, mat)
    if tip:
        m.fill(s & (h > length * 0.8), tip)


def rock_paint(m, p, solid, seed, scale=9.0):
    """Rock in four tones: laid down in bands, broken up by noise."""
    n = fbm(p / scale + 30, seed, 3) + 0.18 * np.sin(p[..., 2] * 0.55 + 4 * fbm(p / 16 + 9, seed + 7, 2))
    for i, lo in enumerate([-9, 0.4, 0.52, 0.66]):
        m.fill(solid & (n >= lo), ROCKS[i])


def boulder(p, c, r, seed, rough=0.5, facets=16):
    """How far inside a chipped boulder each point is (above 0: inside)."""
    q = (p - np.array(c)) / np.array(r)
    d = np.linalg.norm(q, axis=-1)
    u = q / np.maximum(d, 1e-3)[..., None]
    flat = np.max(np.stack([u @ f for f in spread(facets, seed)], -1), -1)
    edge = 0.8 / np.maximum(flat, 0.55) * (1 - rough * 0.5 + rough * fbm(u * 2.2 + 20, seed, 3))
    return np.minimum(edge, 1.0) - d


# ------------------------------------------------------------- smuggled goods

GOODS = ["starsalt", "driftmoss", "burnrush", "spawnglass", "cindrite"]
BAND = {"starsalt": "helix_white", "driftmoss": "atlas_green", "burnrush": "orange", "spawnglass": "umbra_violet", "cindrite": "war_red"}


def case(good):
    m, p = model(46, 40, 34, 0.5)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    rng = np.random.default_rng(GOODS.index(good) + 3)
    y = y + 3
    q = np.stack([x, y, z], -1)
    # the body: a hard case with ribs, corner armour and a painted band
    body = rbox(q, (0, 0, 10), (19, 12, 8), 2.5)
    m.fill(body, "steel2")
    m.fill(body & (np.abs(z - 9) < 2.0), BAND[good])
    m.fill(body & (np.abs(np.abs(x) - 9.5) < 1.2) & (np.abs(z - 9) < 2.0), "gunmetal")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.fill(rbox(q, (sx * 18, sy * 11, 10), (2.4, 2.4, 9), 1.0), "radiator")
            m.fill(rbox(q, (sx * 18, sy * 11, 18.4), (1.4, 1.4, 1.0), 0.5), "bare_metal")
        m.fill(rbox(q, (sx * 8, -12.4, 14), (2.0, 1.4, 2.6), 0.5), "brass")       # latches
        m.fill(rbox(q, (sx * 21, 0, 11), (1.0, 5.5, 1.2), 0.5), "opt_iron")       # carry bars
        for k in (-5.5, 5.5):
            m.fill(rbox(q, (sx * 20, k, 11), (1.6, 1.0, 1.2), 0.3), "opt_iron")
    m.fill(body & (z < 3.4), "hazard_k")
    # the tray it lies in, foam round it
    m.carve(rbox(q, (0, 0, 16), (15.5, 8.8, 6), 1.0))
    m.fill(rbox(q, (0, 0, 9.5), (15.5, 8.8, 1.5), 0.2) & (z > 9), "dark")
    # the lid, up on its hinges, with a strip lamp inside
    lid = turn(q, (0, 13.6, 18), 0.0, 0.0)
    ly = lid[..., 1] - lid[..., 2] * 0.35
    cover = (np.abs(x) < 18.5) & (np.abs(ly) < 1.8) & (lid[..., 2] > -1) & (lid[..., 2] < 15)
    m.fill(cover, "steel")
    m.fill(cover & (ly < -0.8) & (np.abs(x) < 15.5) & (lid[..., 2] > 2) & (lid[..., 2] < 12.5), "dark")
    m.fill(cover & (ly < -0.8) & (np.abs(x) < 13) & (np.abs(lid[..., 2] - 11) < 0.9), "lamp_white")
    m.fill(cover & (ly > 0.8) & (np.abs(lid[..., 2] - 7) < 2), BAND[good])
    for sx in (-1, 1):
        m.fill(rod(q, (sx * 16.5, 4, 17), (sx * 16.5, 16, 27), 0.8), "bare_metal")
    inside = (np.abs(x) < 15) & (np.abs(y) < 8.3) & (z > 10)
    if good == "starsalt":
        for _ in range(26):
            b = (rng.uniform(-13, 13), rng.uniform(-6.5, 6.5), 10)
            crystal(m, p, (b[0], b[1] - 3, b[2]), (rng.normal(0, .5), rng.normal(0, .5), 1), rng.uniform(1.3, 2.3), rng.uniform(5, 11), "helix_white2", "lamp_white")
    elif good == "driftmoss":
        top = 12 + 6 * fbm(np.stack([x / 5, y / 5, 0 * z], -1) + 20, 4)
        fuzz = fbm(p / 1.4 + 20, 8, 1)
        s = inside & (z < top + 3 * (fuzz > 0.6))
        m.fill(s, "leaf2")
        m.fill(s & (fuzz > 0.48), "leaf1")
        m.fill(s & (fuzz > 0.62), "leaf3")
        m.fill(s & (fuzz > 0.76), "green_glow_dim")
    elif good == "burnrush":
        for i in range(6):
            for j in range(3):
                c = (-12.5 + i * 5, -5.6 + j * 5.6)
                d = np.hypot(x - c[0], y - c[1])
                m.fill((d < 2.2) & (z > 10) & (z < 17), "fire_orange")
                m.fill((d < 1.2) & (z > 10) & (z < 17.5), "fire_yellow")
                m.fill((d < 2.3) & (z > 17) & (z < 20), "bare_metal")
                m.fill((d < 1.2) & (z > 20) & (z < 21), "war_red")
    elif good == "spawnglass":
        for i in range(11):
            a = rng.uniform(0, TAU)
            b = (np.cos(a) * rng.uniform(0, 9), np.sin(a) * rng.uniform(0, 3.5) - 3, 10)
            crystal(m, p, b, (np.cos(a) * .7, np.sin(a) * .5, 1.1), rng.uniform(1.6, 2.8), rng.uniform(8, 16), "umbra_violet", "umbra_seam")
    else:
        for i in range(12):
            c = (rng.uniform(-12, 12), rng.uniform(-6, 6) - 3, rng.uniform(11, 14))
            lump = boulder(p, c, (4.2, 3.8, 3.8), 40 + i, 0.4, 9)
            m.fill((lump > 0) & (z > 10), "red_dark")
            m.fill((lump > 0) & (z > 10) & (fbm(p / 2.2 + 20, 60 + i, 2) > 0.56), "red_glow_dim")
            m.fill((lump > 0) & (z > 10) & (fbm(p / 2.2 + 20, 60 + i, 2) > 0.7), "red_glow")
    return m


# ------------------------------------------------------- escape pod and pilot


def pod(on):
    m, p = model(74, 44, 46, 0.5)
    x, y, z = p[..., 0], p[..., 1], p[..., 2] - 20
    r = np.hypot(y, z)
    a = np.arctan2(z, y)
    prof = np.interp(x[:, 0, 0], [-31, -27, -21, -18, 14, 22, 28, 31.5], [7, 11, 13, 16, 16, 14.2, 9, 0])[:, None, None]
    hull = r <= prof
    m.fill(hull, "white")
    panel = (np.floor((a + np.pi) / (TAU / 12)).astype(int) + np.floor(x / 9).astype(int)) % 3 == 0
    m.fill(hull & panel, "white2")
    m.fill(hull & (np.abs(x + 12) < 3.6), "orange")
    m.fill(hull & (np.abs(x - 11) < 1.0), "orange2")
    seam = (np.abs((x + 100) % 9 - 4.5) > 4.1) | (np.abs(((a + np.pi) / (TAU / 12)) % 1 - 0.5) > 0.46)
    m.fill(hull & seam & (r > prof - 1.1) & (x > -18) & (x < 20), "steel2")
    m.fill(hull & (x > 21), "radiator")                       # the heat shield nose
    m.fill(hull & (x > 21) & (fbm(p / 4 + 20, 5) > 0.55), "soot")
    # portholes, lit: someone is alive in there
    for k in range(8):
        b = k * TAU / 8 + TAU / 16
        d = np.hypot(x - 4, (a - b + np.pi) % TAU * 15 - np.pi * 15)
        m.fill((r <= prof + 1) & (r > prof - 2) & (d < 3.9), "gunmetal")
        m.fill((r <= prof + 0.4) & (r > prof - 2) & (d < 2.6), "window")
    # the hatch on top, a lattice of rails and grab bars
    top = np.hypot(x + 3.5, y)
    m.fill((top < 7.2) & (z > 12) & (z < 17.6), "gunmetal")
    m.fill((top < 5.8) & (z > 12) & (z < 18.6), "white")
    m.fill((np.abs(y) < 1.0) & (np.abs(x + 3.5) < 4) & (z > 18) & (z < 20.2), "hazard")
    for s in (-1, 1):
        m.fill(rod(p, (-16, s * 13, 33), (12, s * 13, 33), 1.0), "bare_metal")
        # thruster blocks, two a side, scorched
        for q in (-1, 1):
            m.fill(rbox(p, (-21, s * 12.5, 20 + q * 9), (4.5, 3.2, 3.2), 1.0), "steel2")
            m.fill(rod(p, (-25, s * 12.5, 20 + q * 9), (-30, s * 12.5, 20 + q * 9), 1.8, 3.0), "opt_iron2")
    bell = rod(p, (-29, 0, 20), (-36, 0, 20), 5, 8.5)
    m.fill(bell & (x < -28.5), "opt_iron")
    m.carve((r < 6) & (x < -32))
    m.fill((r < 6) & (x >= -32) & (x < -31), "ember")
    m.fill(hull & (x < -21) & (fbm(p / 3.5 + 20, 9) > 0.5), "soot")
    # the strobe
    m.fill(rbox(p, (13, 0, 36.5), (3, 3, 1.6), 0.8), "gunmetal")
    m.fill(rbox(p, (13, 0, 40), (1.9, 1.9, 2.6), 0.9), "lamp_red" if on else "red2")
    if on:
        m.fill((np.linalg.norm(p - np.array([13, 0, 37]), axis=-1) < 7), "lamp_red_dim", only_solid=True)
        m.fill(rbox(p, (13, 0, 40), (1.9, 1.9, 2.6), 0.9), "lamp_red")
    return m


def pilot(on):
    m, p = model(60, 48, 26, 0.5)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    # the seat, on its back: shell, bolsters, a snapped rail
    m.fill(rbox(p, (-3, 0, 4), (17, 8.5, 2.4), 1.5), "war_gun")
    m.fill(rbox(p, (-3, 0, 5.8), (15, 6.4, 1.2), 0.8), "fabric_oat2")
    for s in (-1, 1):
        m.fill(rbox(p, (2, s * 8.8, 6.5), (11, 1.6, 3.4), 1.0), "war_gun2")
        m.fill(rod(p, (-20, s * 5, 2.5), (-27 - s * 2, s * 5, 2.5), 1.1), "bare_metal")
        m.fill(rbox(p, (-20.5, s * 5, 2.6), (1.0, 1.8, 1.8), 0.5), "soot")
    m.fill(rbox(p, (15.5, 0, 5), (4, 7, 3), 1.5), "war_gun2")
    # the pilot: head at +x, knees up, one arm adrift
    suit, trim = "orange", "white2"
    m.fill(rbox(p, (3, 0, 10.5), (8, 6.2, 4.2), 3), suit)
    m.fill(rbox(p, (4.5, 0, 14.4), (4, 3.6, 1.6), 0.8), trim)
    m.fill(rbox(p, (5.5, 1.4, 16), (1.2, 1.0, 0.8), 0.2), "lamp_green")
    m.fill(rbox(p, (5.5, -1.4, 16), (1.2, 1.0, 0.8), 0.2), "window")
    for s in (-1, 1):
        m.fill(rod(p, (10, s * 3.6, 12), (-3, s * 3.6, 14), 0.9), "hazard_k")             # straps
        m.fill(rod(p, (-4, s * 3.3, 10.5), (-11, s * 4.4, 17), 3.1, 2.7), suit)               # thighs
        m.fill(rod(p, (-11, s * 4.4, 17), (-19, s * 5, 9.5), 2.7, 2.3), suit)                 # shins
        m.fill(np.linalg.norm(p - np.array([-11, s * 4.4, 17.6]), axis=-1) < 3.1, trim)      # knees
        m.fill(rbox(p, (-20.5, s * 5, 9.5), (2.4, 2.4, 3.4), 1.2), "gunmetal")
    m.fill(rod(p, (8, 6, 11), (2, 13, 12), 2.6, 2.2), suit)
    m.fill(rod(p, (2, 13, 12), (10, 19, 15), 2.2, 2.0), suit)
    m.fill(np.linalg.norm(p - np.array([11.4, 20, 15.5]), axis=-1) < 2.6, "gunmetal")
    m.fill(rod(p, (8, -6, 11), (-1, -10, 11), 2.6, 2.2), suit)
    m.fill(rod(p, (-1, -10, 11), (-6, -5, 14), 2.2, 2.0), suit)
    m.fill(np.linalg.norm(p - np.array([-6.5, -4.4, 14.4]), axis=-1) < 2.5, "gunmetal")
    head = np.linalg.norm((p - np.array([16, 0, 12.5])) / np.array([1, 1, 1]), axis=-1)
    m.fill(head < 6.2, trim)
    face = head * 1.0 + 0.0
    m.fill((face < 6.3) & (z > 13.5) & (x > 13) & (np.abs(y) < 4.8), "gold")
    m.fill((face < 6.3) & (z > 15.5) & (x > 14) & (x < 18.5) & (y > 0.4) & (y < 3.2), "window")
    m.fill((head < 6.9) & (np.abs(x - 11.5) < 1.1), "steel")
    # the beacon on the headrest
    m.fill(rbox(p, (22, 0, 8), (2, 2.4, 3.4), 0.8), "gunmetal")
    m.fill(rbox(p, (22, 0, 13), (1.5, 1.5, 2.2), 0.8), "lamp_red" if on else "red2")
    return m


# ------------------------------------------------------------- signal cache


def hexr(p, turn_=0.0):
    a = np.arctan2(p[..., 1], p[..., 0]) + turn_
    r = np.hypot(p[..., 0], p[..., 1])
    return r * np.cos((a + 100 * np.pi / 3) % (np.pi / 3) - np.pi / 6)


def cache():
    m, p = model(64, 64, 32, 0.5)
    z = p[..., 2]
    h = hexr(p)
    a = np.arctan2(p[..., 1], p[..., 0])
    r = np.hypot(p[..., 0], p[..., 1])
    drum = (h < 21) & (z > 5) & (z < 27)
    m.fill(drum, "gunmetal")
    m.fill(drum & (h > 19) & (z > 8) & (z < 24), "ochre")
    m.fill(drum & (h > 19) & (np.abs(z - 16) < 1.1), "gunmetal2")
    m.fill(drum & (h > 19) & (np.abs(z - 21) < 1.6) & ((p[..., 0] + p[..., 1] + z * 2) % 6 < 3), "hazard_k")
    m.fill(drum & (fbm(p / 4 + 20, 12) > 0.63), "rusty", only_solid=True)
    for k in range(6):                                   # corner posts with feet
        b = k * np.pi / 3 + np.pi / 6 + np.pi / 6
        c = (np.cos(b) * 23.4, np.sin(b) * 23.4)
        m.fill(rbox(p, (c[0], c[1], 14), (2.7, 2.7, 13), 1.2), "steel2")
        m.fill(rbox(p, (c[0] * 1.08, c[1] * 1.08, 3), (3.6, 3.6, 2.4), 1.0), "opt_iron2")
        m.fill(rbox(p, (c[0], c[1], 27.6), (1.3, 1.3, 1.4), 0.5), "lamp_amber")
    # the well inside: a lit core in a ring of ore canisters
    m.carve((h < 17) & (z > 11))
    m.fill((h < 17) & (z > 9) & (z < 12), "dark")
    m.fill((np.abs(h - 17.4) < 0.8) & (z > 23) & (z < 25), "window")
    for k in range(6):
        b = k * np.pi / 3
        d = np.hypot(p[..., 0] - np.cos(b) * 10.5, p[..., 1] - np.sin(b) * 10.5)
        m.fill((d < 4.2) & (z > 11) & (z < 20), "steel2")
        m.fill((d < 3.0) & (z > 19) & (z < 22), 241)
    m.fill((r < 4.4) & (z > 11) & (z < 24), "window_dim")
    m.fill((r < 2.8) & (z > 11) & (z < 26), "lamp_amber")
    del a
    return m


def cache_lid():
    m, p = model(64, 64, 46, 0.5)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    h = hexr(p)
    top = (h < 22 - np.maximum(z - 3, 0) * 1.5) & (z < 8)
    m.fill(top, "gunmetal")
    m.fill(top & (h > 14) & (z > 2) & (((np.arctan2(y, x) + np.pi) / (np.pi / 3)) % 1 > 0.12), "ochre")
    m.fill((h < 13) & (z > 6) & (z < 9.5), "opt_iron")
    # a dish on a yoke, tipped to one side, and a whip aerial
    m.fill(rod(p, (0, 0, 8), (0, 0, 18), 2.2), "steel2")
    n = np.array([0.45, -0.35, 0.82])
    n /= np.linalg.norm(n)
    q = p - np.array([1.0, -1.0, 21.0])
    ax = q @ n
    rr = np.linalg.norm(q - ax[..., None] * n, axis=-1)
    bowl = (rr < 15) & (np.abs(ax - rr * rr / 34) < 1.25)
    m.fill(bowl, "white2")
    m.fill(bowl & (rr > 13.4), "steel2")
    m.fill(bowl & (np.abs(rr - 7) < 0.8), "steel")
    tip = np.array([1.0, -1.0, 21.0]) + n * 13
    m.fill(rod(p, (1, -1, 21), tip, 0.9), "bare_metal")
    m.fill(np.linalg.norm(p - tip, axis=-1) < 2.3, "lamp_amber")
    m.fill(rod(p, (-10, 9, 6), (-13, 12, 40), 0.9), "bare_metal")
    m.fill(np.linalg.norm(p - np.array([-13, 12, 41]), axis=-1) < 1.7, "lamp_red")
    return m


# ------------------------------------------------------- veins and deposits


def geode(sx, sy, sz, r, seed, splits, n):
    m, p = model(sx, sy, sz, 0.75)
    rng = np.random.default_rng(seed)
    d = boulder(p, (0, 0, sz * 0.47), r, seed, 0.42, 18)
    solid = d > 0
    rock_paint(m, p, solid, seed)
    sites = []
    for ang, off, wide, deep in splits:
        q = turn(p, (0, off, 0), ang)
        bend = (fbm(p / 11 + 20, seed + 5, 2) - 0.5) * 12
        gap = np.abs(q[..., 1] + bend) - wide * np.clip(1 - np.abs(q[..., 0]) / (r[0] * 1.02), 0, 1) ** 0.6
        floor = sz * 0.47 + r[2] * (0.9 - deep)
        gash = solid & (gap < 0) & (p[..., 2] > floor)
        rim = solid & (gap < 3.2) & (p[..., 2] > floor - 3) & ~gash
        m.fill(rim, "rock4")
        seam = fbm(p / 3.5 + 20, seed + 3, 2)
        m.fill(rim & (gap < 1.7), "rock3")
        m.fill(rim & (gap < 1.7) & (seam > 0.6), 240)    # the vein itself in the rock
        m.carve(gash)
        m.fill(gash & (p[..., 2] < floor + 2), "rock3")
        m.fill(gash & (p[..., 2] < floor + 2) & (seam > 0.5), 240)
        for _ in range(n):
            u = rng.uniform(-0.8, 0.8) * r[0]
            v = rng.uniform(-0.7, 0.7) * wide
            c = np.array([u * np.cos(ang) - v * np.sin(ang), u * np.sin(ang) + v * np.cos(ang) + off, floor])
            sites.append((c, ang, v, wide))
    keep = m.g.copy()
    for c, ang, v, wide in sites:
        s = np.sign(v) or 1
        lean = np.array([-np.sin(ang) * s, np.cos(ang) * s, 0]) * rng.uniform(0.1, 0.7) + rng.normal(0, 0.22, 3)
        crystal(m, p, c - np.array([0, 0, 2]), lean + np.array([0, 0, 1.0]), rng.uniform(1.8, 3.4), min(r[2], 21) * rng.uniform(0.6, 1.2), 241, 243)
    m.g = np.where(keep != 0, keep, m.g)
    # pockets of it on the outside too
    speck = fbm(p / 3.2 + 20, seed + 9, 2)
    m.fill(solid & (d < 0.12) & (speck > 0.71), 240, only_solid=True)
    return m


def vein():
    return geode(74, 64, 44, (33, 27, 19), 21, [(0.35, 0, 9, 0.95)], 22)


def deposit():
    return geode(118, 96, 60, (54, 43, 27), 34, [(0.25, 9, 11, 0.9), (-0.55, -15, 9, 0.8)], 26)


# ---------------------------------------------------------- smuggler hideout


def hideout():
    m, p = model(128, 112, 76, 0.75)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    d = boulder(p, (0, 8, 33), (60, 44, 31), 55, 0.4, 20)
    solid = d > 0
    rock_paint(m, p, solid, 55, 12.0)
    # a hangar mouth cut into the near side, plated and lit from inside
    mouth = (np.abs(x + 6) < 21) & (z > 20) & (z < 39 - np.maximum(np.abs(x + 6) - 15, 0)) & (y < -4)
    frame = (np.abs(x + 6) < 25) & (z > 16) & (z < 43 - np.maximum(np.abs(x + 6) - 17, 0)) & (y < -6) & (y > -33)
    m.fill(frame, "olive2")
    m.fill(frame & (np.abs(y + 31.5) < 1.6) & ((x + z + 200) % 8 < 4), "hazard")
    m.fill(frame & (np.abs(y + 31.5) < 1.6) & ((x + z + 200) % 8 >= 4), "hazard_k")
    m.carve(mouth)
    back = (np.abs(x + 6) < 21) & (z > 20) & (z < 39) & (y >= -5) & (y < -3)
    m.fill(back, "gunmetal2")
    m.fill(back & (np.abs(z - 34) < 1.2) & (np.abs(x + 6) < 17), "green_glow")
    m.fill(back & (np.abs(x + 6) < 6) & (z < 31), "olive")
    # the deck runs out of it on struts, goods stacked on both sides
    deck = (np.abs(x + 6) < 20) & (y > -53) & (y < -3) & (z > 17) & (z <= 20)
    m.fill(deck, "hdeck")
    m.fill(deck & (z > 19) & (((x + 206) % 10 < 1) | ((y + 200) % 10 < 1)), "hdeck2")
    m.fill(deck & (z > 19) & (np.abs(np.abs(x + 6) - 18.6) < 0.8) & ((y + 200) % 6 < 3), "green_glow_dim")
    m.fill(deck & (z > 19) & (y < -51.4), "hazard")
    m.fill(deck & (z > 19) & (np.abs(np.hypot(x + 6, y + 36) - 9) < 0.8), "stencil")
    for s in (-1, 1):
        m.fill(rod(p, (-6 + s * 15, -46, 17), (-6 + s * 15, -20, 8), 1.6), "opt_iron")
    rng = np.random.default_rng(5)
    for cx, cy, w, mat in ((-21, -14, 4, "ochre"), (-21, -23, 3.4, "rusty"), (8, -13, 4.2, "atlas_green2"), (9, -22, 3.2, "ochre2")):
        t = rng.uniform(-.3, .3)
        q = turn(p, (cx, cy, 20 + w), t)
        m.fill(rbox(q, (0, 0, 0), (w, w, w), 0.6), mat)
        m.fill(rbox(q, (0, 0, 0), (w + 0.4, 0.9, w + 0.4), 0.2), "gunmetal")
    # living quarters bolted to the rock: a hut, pipes, windows, a mast
    top = m.heights()
    hz = float(top[int(26 + 64), int(10 + 56)])
    m.fill(rbox(p, (26, 10, hz + 1), (11, 8, 7), 2), "olive")
    m.fill(rbox(p, (26, 10, hz + 8), (9, 6, 1.5), 0.5), "olive2")
    for k in (-6, 0, 6):
        m.fill(rbox(p, (26 + k, 1.8, hz + 3), (1.9, 0.9, 1.6), 0.2), "window")
    m.fill(rod(p, (37, 10, hz), (50, 2, hz - 16), 1.8), "pipe")
    hm = float(top[int(-22 + 64), int(22 + 56)])
    m.fill(rod(p, (-22, 22, hm - 3), (-22, 22, 71), 1.5, 0.9), "opt_iron")
    for zz in (hm + 5, hm + 10):
        m.fill(rod(p, (-28, 22, zz), (-16, 22, zz), 0.8), "bare_metal")
    m.fill(np.linalg.norm(p - np.array([-22, 22, 72]), axis=-1) < 2.3, "lamp_green")
    # camouflage netting over part of the roof
    net = (fbm(np.stack([x / 9, y / 9, 0 * z], -1) + 20, 71, 2) > 0.57) & (y > -6) & (x < 14)
    weave = ((np.floor(x / 2) + np.floor(y / 2)) % 3 > 0)
    m.paint_top((net & weave)[:, :, 0], "olive")
    m.paint_top((net & ~weave)[:, :, 0], "olive2")
    return m


def buoy():
    m, p = model(36, 36, 46, 0.5)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    r = np.hypot(x, y)
    m.fill((r < 7) & (z > 10) & (z < 24), "white2")
    m.fill((r < 7.6) & (np.abs(z - 17) < 1.6), "blue")
    m.fill((r < 5) & (z > 5) & (z < 10), "gunmetal")
    m.fill((r < 8.5) & (z > 23) & (z < 26), "steel2")
    for k in range(3):
        b = k * TAU / 3 + 0.4
        c, s = np.cos(b), np.sin(b)
        u, v = x * c + y * s, -x * s + y * c
        m.fill((u > 6) & (u < 17) & (np.abs(v) < 4.5) & (np.abs(z - 17) < 0.9), "solar")
        m.fill((u > 6) & (u < 17) & (np.abs(v) < 4.5) & (np.abs(z - 17) < 0.9) & ((np.abs(v) > 3.6) | (u % 4 < 1)), "solar_line")
    m.fill((r < 1.5) & (z > 25) & (z < 40), "bare_metal")
    m.fill(((r / 5.5) ** 2 + ((z - 33) / 1.6) ** 2) < 1, "steel")
    m.fill(np.linalg.norm(p - np.array([0, 0, 41]), axis=-1) < 2.6, "lamp_blue")
    return m


# --------------------------------------------------------- Concord relic site


def octr(p, t=0.0):
    a = np.arctan2(p[..., 1], p[..., 0]) + t
    r = np.hypot(p[..., 0], p[..., 1])
    return r * np.cos((a + 100 * np.pi) % (np.pi / 4) - np.pi / 8)


def relic():
    m, p = model(148, 148, 24, 0.75)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    o = octr(p, np.pi / 8)
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    worn = fbm(p / 10 + 20, 81, 3)
    # three steps, each edged in gold, stone laid in rings
    under = (r < 42 - (10 - z) * 2.4 + 9 * worn) & (z < 11)
    rock_paint(m, p, under, 83)
    for R, z0, z1 in ((52, 8, 12), (38, 12, 15), (24, 15, 18)):
        s = (o < R) & (z >= z0) & (z <= z1)
        m.fill(s, "ivory")
        slab = (np.floor((a + np.pi) / (TAU / 24)) + np.floor(o / 7)) % 2 == 0
        m.fill(s & slab, "ivory2")
        m.fill(s & (o > R - 1.6) & (z > z1 - 1.4), "gold")
        m.fill(s & (o > R - 1.6) & (z <= z1 - 1.4), "gold2")
    # channels of light from the middle to the six sockets
    for k in range(6):
        b = k * TAU / 6
        u, v = x * np.cos(b) + y * np.sin(b), -x * np.sin(b) + y * np.cos(b)
        line = (u > 8) & (u < 62) & (np.abs(v) < 1.6)
        m.fill(line & (np.abs(v) < 0.9), "teal_glow_dim", only_solid=True)
        # the sockets stand on arms past the steps
        arm = (u > 46) & (u < 68) & (np.abs(v) < 5.5) & (z >= 7) & (z <= 11)
        m.fill(arm, "ivory2")
        m.fill(arm & (np.abs(v) > 4.2) & (z > 9), "gold2")
        d = np.hypot(u - 62, v)
        m.fill((d < 9.5) & (z >= 6) & (z <= 13), "ivory")
        m.fill((np.abs(d - 8.6) < 0.9) & (z >= 12) & (z <= 14), "gold")
        m.fill((d < 5) & (z >= 11) & (z <= 13), "teal_glow_dim")
    ring = (np.abs(r - 30) < 1.0) & (z > 14) & (z < 15.2)
    m.fill(ring & (((a + np.pi) / (TAU / 36)) % 1 < 0.6), "teal_glow_dim", only_solid=True)
    m.fill((r < 11) & (z > 16) & (z < 20), "gold2")
    m.fill((r < 9.5) & (z > 16) & (z < 20), "dark")
    m.fill((r < 6.5) & (z > 16) & (z < 20), "teal_glow")
    # an age of knocks: corners gone, dust in the joints
    chips = (worn > 0.69) & (o > 20) & (z > 9) & (np.abs(np.sin(3 * a)) > 0.35)
    m.carve(chips)
    m.fill((fbm(p / 3 + 20, 85, 2) > 0.66) & (r > 12), "ter_dust", only_solid=True)
    m.g[..., -1] = 0
    return m


def relic_spire():
    m, p = model(26, 26, 74, 0.75)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    q = np.maximum(np.abs(x), np.abs(y))
    diag = (np.abs(x) + np.abs(y)) * 0.76
    w = 9.5 - 5.0 * z / 62
    body = (np.maximum(q, diag) < w) & (z > 5) & (z < 58)
    m.fill(body, "ivory")
    m.fill(body & ((z % 13) < 1), "ivory2")
    m.fill((np.maximum(q, diag) < 10.5) & (z > 2) & (z <= 7), "gold2")
    m.fill((np.maximum(q, diag) < w + 0.8) & (np.abs(z - 40) < 1.2), "gold")
    m.fill((np.maximum(q, diag) < np.maximum(66 - z, 0) * 0.55) & (z >= 57), "gold")
    m.fill((q < 4) & (z < 3), "teal_glow")
    # glyphs cut down each face, lit from inside
    rng = np.random.default_rng(9)
    for k in range(9):
        z0 = 11 + k * 4.6
        if abs(z0 - 40) < 3:
            continue
        wide = rng.integers(1, 4)
        face = (q > w - 1.2) & (np.abs(z - z0) < 1.0) & (np.minimum(np.abs(x), np.abs(y)) < wide)
        m.fill(face, "teal_glow", only_solid=True)
        m.fill((q > w - 1.2) & (np.abs(z - z0) < 1.9) & (np.minimum(np.abs(x), np.abs(y)) < 0.7), "teal_glow", only_solid=True)
    m.fill((fbm(p / 4 + 20, 91) > 0.68) & (z < 57), "ter_dust", only_solid=True)
    return m


def relic_core():
    m, p = model(40, 40, 48, 0.75)
    q = p - np.array([0, 0, 24])
    ax = np.abs(q)
    o = ax[..., 0] + ax[..., 1] + ax[..., 2] * 0.8
    m.fill(o < 12, "teal_glow")
    m.fill(o < 7, "lamp_white")
    # a cage of gold bars along the edges of a larger one, and a hoop
    big = np.abs(o - 17.5) < 1.5
    edge = np.sort(ax, axis=-1)[..., 0] < 1.3
    m.fill(big & edge, "gold")
    for c in ((17.5, 0, 0), (-17.5, 0, 0), (0, 17.5, 0), (0, -17.5, 0), (0, 0, 21.8), (0, 0, -21.8)):
        m.fill(np.abs(q - np.array(c)).max(-1) < 2.0, "ivory")
    return m


# ------------------------------------------------------------ loose rock


def rock(k):
    m, p = model(36, 32, 28, 0.75)
    d = boulder(p, (0, 0, 14), [(16, 12, 11), (14, 14, 9), (17, 9, 12), (12, 13, 13)][k], 101 + k, 0.5, 12)
    rock_paint(m, p, d > 0, 105 + k, 7.0)
    m.fill((d > 0) & (d < 0.1) & (fbm(p / 2.5 + 20, 111 + k, 2) > 0.72), "rock4")
    return m


def meteor(k):
    """Four quarter turns about its own path, the fire behind it running back."""
    m, p = model(92, 34, 34, 0.75)
    c = p - np.array([26, 0, 17])
    a = TAU * k / 4
    q = np.stack([c[..., 0], c[..., 1] * np.cos(a) + c[..., 2] * np.sin(a), -c[..., 1] * np.sin(a) + c[..., 2] * np.cos(a)], -1)
    d = boulder(q, (0, 0, 0), (19, 15, 16), 121, 0.42, 14)
    r = np.hypot(c[..., 1], c[..., 2])
    # the tail: rolls of fire peeling off the rock, thinning to smoke
    back = -c[..., 0]
    t = back / 68
    flow = np.stack([np.cos(TAU * (c[..., 0] / 34 + k / 4)) * 1.4 + 20, np.sin(TAU * (c[..., 0] / 34 + k / 4)) * 1.4 + 20 + c[..., 2] / 4.5, c[..., 1] / 4.5 + 20], -1)
    puff = fbm(flow, 131, 3)
    wide = np.where(back < 0, 15.5 * np.sqrt(np.clip(1 - (back / 18.5) ** 2, 0, 1)), 15.5 * np.clip(1 - t, 0, 1) ** 0.75)
    flame = (r < wide * (0.45 + 0.85 * puff)) & (t < 1) & (puff > 0.32 + 0.22 * np.clip(t, 0, 1)) & (back > 1)
    paint_heat(m, flame, 1.12 - 1.0 * np.clip(t, 0, 1) - 0.022 * r + 1.0 * (puff - 0.55))
    solid = d > 0
    n = fbm(q / 5 + 30, 122, 3)
    crack = np.abs(fbm(q / 7 + 40, 123, 2) - 0.5) < 0.035
    m.fill(solid, "rock3")
    m.fill(solid & (n > 0.5), "rock2")
    m.fill(solid & (n > 0.62), "soot")
    front = c[..., 0] / 16 + 0.55 * (n - 0.5)
    m.fill(solid & (crack | (front > 0.42)), "fire_deep")
    m.fill(solid & ((crack & (front > 0)) | (front > 0.62)), "fire_orange")
    m.fill(solid & (front > 0.78), "fire_yellow")
    return m


BUILD = {**{"case_" + k: (lambda k=k: case(k)) for k in GOODS},
         "pod": lambda: pod(False), "pod_on": lambda: pod(True), "pilot": lambda: pilot(False), "pilot_on": lambda: pilot(True),
         "cache": cache, "cache_lid": cache_lid, "vein": vein, "deposit": deposit, "hideout": hideout, "buoy": buoy,
         "relic": relic, "relic_spire": relic_spire, "relic_core": relic_core,
         **{"rock_%d" % k: (lambda k=k: rock(k)) for k in range(4)}, **{"meteor_%d" % k: (lambda k=k: meteor(k)) for k in range(4)}}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for name, fn in BUILD.items():
        if want and not any(name == w or name.startswith(w + "_") for w in want):
            continue
        m = fn()
        m.g[..., -1] = 0                 # an empty layer on top, or the lid renders dark
        m.export("vx_sf_" + name, blend=False, preview=False)
        print("vx_sf_" + name, m.g.shape, int((m.g != 0).sum()))


if __name__ == "__main__":
    main()
