"""What each illegal good comes in (godot/src/careers/contraband.gd GOODS), and
the four stims cooked at Slake's Kitchens. Fine voxels, a shape of its own for
each, so you know a load from across a room.

    python3 art/voxel/pipeline/drug_packs.py [starsalt blackout ...]

  vx_boost_starsalt     a holdall of black bricks and cash, a knife in one
  vx_boost_driftmoss    a gutted canister it grows in, bags of it and a scale
  vx_boost_burnrush     an army ammunition tin of injectors, a belt of them out
  vx_boost_spawnglass   a stolen transplant box, the glass alive in the ice
  vx_boost_cindrite     a lead cask, a lump of it clamped in the open port
  vx_coat_open_0 .. 2   a dealer's coat held open, the lining hung with doses
                        (street_dealer.gd): stands on the person, facing +x
  vx_boost_blackout, _hollow, _hookline, _glasseye   (boosts.py draws the rest)

The goods face -y; the stims -x, as in boosts.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import food as F  # noqa: E402
from spacefinds import boulder, crystal, model, rbox, rod  # noqa: E402
from wreckage import fbm  # noqa: E402

TAU = math.tau


def grid(sx, sy, sz):
    m, p = model(sx, sy, sz, 0.5)
    return m, p, p[..., 0], p[..., 1], p[..., 2]


# ------------------------------------------------------------------ the goods

def brick(m, p, c, h, seed, yaw=0.0, cut=False):
    """A block wound in black tape, a crew's mark sprayed on it."""
    q = p - np.array(c)
    x = q[..., 0] * math.cos(yaw) + q[..., 1] * math.sin(yaw)
    y = -q[..., 0] * math.sin(yaw) + q[..., 1] * math.cos(yaw)
    q = np.stack([x, y, q[..., 2]], -1)
    s = rbox(q, (0, 0, 0), h, 1.2)
    m.fill(s, "umbra_black2")
    wind = np.floor((x * 0.9 + y * 0.35 + 60) / 2.6) % 3
    m.fill(s & (wind == 0), "gunmetal2")
    top = s & (q[..., 2] > h[2] - 1.2)
    d = np.hypot(x, y)
    m.fill(top & (np.abs(d - 2.9) < 0.6), "war_red")
    m.fill(top & (d < 4.2) & (np.abs(x - y) < 0.7), "war_red")
    if cut:                                  # slit open to try it
        gash = (np.abs(y + 0.25 * x) < 2.1 - 0.22 * np.abs(x)) & (np.abs(x) < 6)
        m.carve(s & gash & (q[..., 2] > 0.6))
        m.fill(s & gash & (q[..., 2] <= 0.6), "helix_white")


def cash(m, p, c, yaw=0.0):
    q = p - np.array(c)
    x = q[..., 0] * math.cos(yaw) + q[..., 1] * math.sin(yaw)
    y = -q[..., 0] * math.sin(yaw) + q[..., 1] * math.cos(yaw)
    s = (np.abs(x) < 4.4) & (np.abs(y) < 2.3) & (np.abs(q[..., 2]) < 1.5)
    m.fill(s, "pine1")
    m.fill(s & (q[..., 2] > 0.7) & (np.abs(x) < 3.6) & (np.abs(y) < 1.6), "leaf2")
    m.fill(s & (np.abs(x) < 1.0), "atlas_cream")


def starsalt():
    """A holdall ripped open on black bricks and the money for the last lot, a
    knife left standing in the one they tried."""
    m, p, x, y, z = grid(58, 44, 36)
    n = fbm(p / 4 + 20, 5, 2)
    r = np.abs(x / 25.0) ** 3.2 + np.abs((y - 1) / 14.5) ** 2.6
    rim = 13.5 + 2.4 * np.sin(x / 5.0) + 2.0 * n
    bag = (r < 1.0) & (z < rim) & ~((r < 0.76) & (z > 3))
    m.fill(bag, "corv_navy")
    m.fill(bag & (n > 0.6), "umbra_black2")
    m.fill(bag & (np.abs(np.abs(x) - 12) < 1.6), "opt_iron")                 # straps
    m.fill(bag & (z > rim - 1.2) & (np.floor((x + 60) / 1.5) % 2 == 0), "steel")  # the zip
    for s in (-1, 1):                                                            # handles fallen over the sides
        for k in range(9):
            t0, t1 = k / 9 * math.pi, (k + 1) / 9 * math.pi
            a = (12 * math.cos(t0), s * (14 + 5 * math.sin(t0)), 12 - 8 * math.sin(t0))
            b = (12 * math.cos(t1), s * (14 + 5 * math.sin(t1)), 12 - 8 * math.sin(t1))
            m.fill(rod(p, a, b, 1.1), "opt_iron")
    at = [(-14, 5, 7, .1), (0, 6, 7, -.05), (14, 5, 7, .08), (-14, -5, 7, -.1), (0, -5, 7, .06), (14, -5, 7, -.1), (-12, 3, 13.4, .3), (3, 4, 13.4, -.2)]
    for i, (bx, by, bz, w) in enumerate(at):
        brick(m, p, (bx, by, bz), (6.8, 5.0, 3.2), 11 + i, w)
    brick(m, p, (2, -4.5, 14.2), (6.8, 5.0, 3.2), 40, 0.15, cut=True)
    m.fill(rod(p, (5, -4, 14), (6.6, -4.6, 23), 0.9), "steel")                  # the knife
    m.fill(rod(p, (6.6, -4.6, 23), (7.6, -5.0, 29.5), 1.5), "dark")
    m.fill(rod(p, (5.0, -4.0, 23), (8.2, -5.2, 23), 0.9), "gunmetal")
    for c, w in (((14, -4, 12.4), .5), ((16, 1.5, 12.4), -.3), ((14.5, -1.5, 15.2), .2)):
        cash(m, p, c, w)
    rng = np.random.default_rng(5)
    for _ in range(26):                                                          # what ran out of it
        a, b = rng.uniform(-8, 12), rng.uniform(-20, -16)
        crystal(m, p, (a, b, 0.5), (rng.normal(), rng.normal(), 1.0), 1.1, rng.uniform(2.5, 5.0), "helix_white", "lamp_white")
    for _ in range(10):
        crystal(m, p, (rng.uniform(-2, 6), rng.uniform(-7, -3), 15), (rng.normal() * .5, rng.normal() * .5, 1.0), 1.1, rng.uniform(3, 5.5), "helix_white", "lamp_white")
    return m


def driftmoss():
    """A gutted hull canister with the moss alive in it under a violet tube, a
    scale, and bags weighed off it."""
    m, p, x, y, z = grid(58, 46, 40)
    n = fbm(p / 3.6 + 20, 9, 3)
    q = np.hypot(y - 6, z - 12)
    can = (np.abs(x + 3) < 23) & (q < 11.5) & (z < 14 + 1.4 * n)
    m.fill(can, "steel2")
    m.fill(can & (n > 0.5), "rust")
    m.fill(can & (n > 0.62), "rusty")
    for bx in (-22, 0, 16):
        m.fill((np.abs(x - bx) < 1.4) & (q < 12.6) & (z < 14.5), "opt_iron")
    m.fill(can & (np.abs(x + 11) < 5) & (y < 0), "hazard")
    m.fill(can & (np.abs(x + 11) < 5) & (y < 0) & (np.floor((x + z + 60) / 2.6) % 2 == 0), "hazard_k")
    m.carve((np.abs(x + 3) < 21.2) & (q < 9.6) & (z > 6))
    m.fill((np.abs(x + 3) < 21.2) & (q < 9.6) & (z > 5) & (z < 9), "dark")
    hump = np.zeros_like(x)
    rng = np.random.default_rng(3)
    for cx, cy, r, h in [(-17, 6, 8, 12), (-7, 8, 9, 10), (4, 5, 9, 14), (13, 7, 7, 9), (-2, 3, 6, 8)]:
        hump = np.maximum(hump, h * np.sqrt(np.clip(1 - (np.hypot(x - cx, y - cy) / r) ** 2, 0, 1)))
    f = fbm(p / 1.5 + 20, 8, 1)
    moss = (z > 7) & (z < 8 + hump - 2.5 * (f < 0.45)) & (hump > 0.6)
    m.fill(moss, "pine1")
    m.fill(moss & (f > 0.48), "leaf2")
    m.fill(moss & (f > 0.66), "leaf3")
    for _ in range(30):                                                          # the caps they pick
        a, b = rng.uniform(-22, 17), rng.uniform(-1, 13)
        i, j = int(np.argmin(np.abs(x[:, 0, 0] - a))), int(np.argmin(np.abs(y[0, :, 0] - b)))
        if hump[i, j, 0] < 4:
            continue
        top = 8 + hump[i, j, 0]
        m.fill(rod(p, (a, b, top - 2), (a, b, top + 3), 0.55), "atlas_cream")
        m.fill((np.linalg.norm((p - np.array([a, b, top + 3.4])) * np.array([1, 1, 1.5]), axis=-1) < 1.7), "lamp_green_dim")
    for s in (-24, 18):
        m.fill(rod(p, (s, 14, 6), (s, 14, 34), 0.9), "bare_metal")
        m.fill(rod(p, (s, 14, 34), (s * 0.9 - 0.3, 9, 36), 0.9), "bare_metal")
    m.fill(rod(p, (-23, 9, 36), (17, 9, 36), 1.6), "neon_violet")
    # bags of it, heat-sealed, and the scale
    for bx, by, w in ((-19, -14, .2), (-8, -15.5, -.3), (-13, -13, .9)):
        c = np.array((bx, by, 3.0 if w < .5 else 7.6))
        u = p - c
        a, b = u[..., 0] * math.cos(w) + u[..., 1] * math.sin(w), -u[..., 0] * math.sin(w) + u[..., 1] * math.cos(w)
        sack = (np.abs(a / 5.6) ** 2.6 + np.abs(b / 4.0) ** 2.6 + np.abs(u[..., 2] / 2.9) ** 2.2) < 1
        m.fill(sack, "leaf2")
        m.fill(sack & (f > 0.52), "pine1")
        m.fill(sack & (np.abs(a + b * 0.4) < 0.6), "helix_white2")
        m.fill((np.abs(a - 6.2) < 1.2) & (np.abs(b) < 3.6) & (np.abs(u[..., 2]) < 0.6), "helix_white2")
    m.fill(rbox(p, (14, -14, 2.2), (8.5, 6.2, 2.2), 0.8), "umbra_black2")
    m.fill((np.hypot(x - 14, y + 13) < 5.0) & (np.abs(z - 5.2) < 0.7), "bare_metal")
    m.fill((np.abs(x - 14) < 4) & (y < -19.6) & (np.abs(z - 2.4) < 1.0), "neon_red")
    m.fill((np.hypot(x - 14, y + 13) < 3.4) & (z > 5) & (z < 8.5 + 1.5 * f), "leaf2")
    m.fill((np.hypot(x - 14.5, y + 12.5) < 1.2) & (z > 8) & (z < 10.5), "lamp_green_dim")
    return m


def _shot(m, p, a, d, k=1.0):
    """One injector from a along d: a glass barrel, a steel collar, red cap."""
    a, d = np.array(a, float), np.array(d, float) / np.linalg.norm(d)
    m.fill(rod(p, a, a + d * 7.0, 1.6 * k), "fire_orange")
    m.fill(rod(p, a + d * 2.4, a + d * 4.4, 1.75 * k), "atlas_cream")
    m.fill(rod(p, a + d * 7.4, a + d * 8.6, 1.75 * k), "bare_metal")
    m.fill(rod(p, a + d * 9.6, a + d * 10.6, 1.0 * k), "war_red")


def burnrush():
    m, p, x, y, z = grid(50, 44, 36)
    y0 = y - 4
    q = np.stack([x, y0, z], -1)
    tin = rbox(q, (0, 0, 9.5), (19, 10.5, 9.5), 1.2)
    m.fill(tin, "olive")
    n = fbm(p / 3 + 20, 4, 2)
    m.fill(tin & (n > 0.64), "olive2")
    m.fill(tin & (n > 0.77), "bare_metal")
    m.fill(tin & (np.abs(np.abs(x) - 12) < 0.8) & (z < 16), "olive2")
    m.fill(rbox(q, (0, 0, 17.6), (19.8, 11.3, 1.2), 0.5), "olive2")
    m.fill(tin & (y0 < 0) & (np.abs(x + 1) < 8.5) & (np.abs(z - 8.5) < 4.5), "fire_orange")
    m.fill(tin & (y0 < 0) & (np.abs(x + 1) < 8.5) & (np.abs(z - 8.5) < 4.5) & (np.floor((x + z + 60) / 3) % 2 == 0), "dark")
    m.carve(rbox(q, (0, 0, 17), (17, 8.6, 5), 0.6))
    m.fill(rbox(q, (0, 0, 9.5), (17, 8.6, 2.8), 0.2) & tin, "dark")
    for i in range(8):
        for j in range(4):
            _shot(m, p, (-14.7 + i * 4.2, 4 - 6.3 + j * 4.2, 10), (0, 0, 1))
    # the lid, thrown right back
    m.fill((np.abs(x) < 19.5) & (np.abs(y0 - 12 - (z - 18) * 0.3) < 1.0) & (z > 17) & (z < 31), "olive")
    m.fill((np.abs(x) < 17) & (np.abs(y0 - 11.2 - (z - 18) * 0.3) < 0.6) & (z > 19) & (z < 29), "dark")
    m.fill((np.abs(np.abs(x) - 6) < 3.5) & (np.abs(y0 - 11.0 - (z - 18) * 0.3) < 0.6) & (np.abs(z - 24) < 2.5), "atlas_cream")
    # a belt of them left lying in front
    way = [(18, -11.5, 1.6), (14, -13.2, 1.6), (9.6, -13.8, 1.6), (5.2, -13.2, 1.6), (0.8, -12.4, 1.6), (-3.6, -12.4, 1.6), (-8.0, -13.2, 1.6), (-12.4, -14.2, 1.6), (-16.8, -13.8, 1.6)]
    for a, b in zip(way, way[1:]):
        m.fill(rod(p, a, b, 1.4), "umbra_black2")
    for w in way:
        _shot(m, p, (w[0], w[1] + 3.8, w[2]), (0, -1, 0.0), 0.85)
    # the issue number ground off, and a strap for the arm thrown over it
    m.carve(tin & (y0 < -9.6) & (np.abs(x - 13.5) < 4) & (np.abs(z - 12) < 2.2) & (n > 0.42))
    m.fill(tin & (y0 < -8.4) & (np.abs(x - 13.5) < 4.4) & (np.abs(z - 12) < 2.6), "bare_metal")
    pts = [(-21, -9, 1), (-20.5, -7, 9), (-19.5, -5, 19.6), (-13, -3.6, 20.4), (-9, -8, 19.6), (-8.4, -10, 12), (-9.4, -10.6, 7)]
    for a, b in zip(pts, pts[1:]):
        m.fill(rod(p, a, b, 1.3), "war_red")
    m.fill((np.hypot(x + 14, (y + 19) * 1.5) + 2 * n < 5.0) & (z < 1.0), "red_dark")
    return m


def spawnglass():
    """A stolen transplant box with the lid off its chain, and what grows in the
    ice looking back at you."""
    m, p, x, y, z = grid(54, 46, 46)
    n = fbm(p / 3.2 + 20, 6, 2)
    box = rbox(p, (0, 2, 9.5), (22, 13, 9.5), 2.0)
    m.fill(box, "atlas_cream")
    m.fill(box & (n > 0.66), "rust_streak")
    m.fill(box & (np.abs(z - 4) < 1.2), "war_red")
    front = box & (y < -9.6)
    m.fill(front & (np.abs(x + 11) < 1.3) & (np.abs(z - 11) < 4.2), "war_red")
    m.fill(front & (np.abs(x + 11) < 4.2) & (np.abs(z - 11) < 1.3), "war_red")
    m.fill(front & (np.abs((x + 11) - (z - 11)) < 1.0) & (np.hypot(x + 11, z - 11) < 6.5), "dark")      # struck through
    m.carve(rbox(p, (0, 2, 17), (19, 10, 10), 1.0))
    m.fill((np.abs(x) < 19) & (np.abs(y - 2) < 10) & (z > 6) & (z < 11.0 + 3.0 * n), "ice_white")
    rng = np.random.default_rng(12)
    for i in range(24):
        t = rng.uniform(0, TAU)
        k = rng.uniform(0, 1)
        crystal(m, p, (math.cos(t) * k * 13, 2 + math.sin(t) * k * 6, 9), (math.cos(t) * .35 * k, math.sin(t) * .3 * k, 1), rng.uniform(1.8, 3.4), rng.uniform(12, 30) * (1.15 - 0.6 * k), "umbra_violet", "neon_violet")
    # one lump of it is not glass
    c = np.array((1.0, -3.6, 18.5))
    d = np.linalg.norm((p - c) * np.array([1, 1, 1.15]), axis=-1)
    m.fill(d < 5.4, "umbra_black2")
    m.fill((d < 5.7) & (y < -6.6) & (np.abs(z - 18.5) < 2.6 * np.sqrt(np.clip(1 - ((x - 1) / 4.6) ** 2, 0, 1))), "neon_red")
    m.fill((d < 6.1) & (y < -7.6) & (np.abs(x - 1) < 0.75) & (np.abs(z - 18.5) < 2.6), "dark")
    # the lid behind it, and a chain cut through
    m.fill(rbox(np.stack([x, y - 17 - (z - 14) * 0.18, z], -1), (0, 0, 17), (22, 1.8, 13), 1.4), "atlas_cream2")
    m.fill(rbox(np.stack([x, y - 15.4 - (z - 14) * 0.18, z], -1), (0, 0, 17), (18, 0.9, 10), 0.6), "steel2")
    for a, b in (((-22, -12, 9), (-8, -13.5, 6)), ((22, -12, 9), (10, -15, 1)), ((10, -15, 1), (3, -19, 1))):
        for k in range(7):
            e = np.array(a) + (np.array(b) - np.array(a)) * k / 6
            m.fill(np.linalg.norm(p - e, axis=-1) < 1.3, "bare_metal" if k % 2 else "opt_iron")
    m.fill(rbox(p, (-6, -15.5, 4), (3, 1.6, 2.8), 0.6), "hazard")
    m.fill(rod(p, (-7.6, -15.5, 6), (-7.6, -15.5, 10), 0.8), "bare_metal")
    return m


def cindrite():
    m, p, x, y, z = grid(46, 42, 42)
    zc = 17.0
    r = np.hypot(y, z - zc)
    a = np.arctan2(z - zc, y)
    # a thick cask on its side in a cradle, bands and bolts
    cask = (r < 14.5) & (np.abs(x) < 18)
    m.fill(cask, "gunmetal")
    n = fbm(p / 3.5 + 20, 7, 2)
    m.fill(cask & (n > 0.6), "steel2")
    m.fill((r < 12) & (np.abs(x) < 20), "gunmetal")
    for bx in (-14, 14):
        band = (r < 15.8) & (np.abs(x - bx) < 2.4)
        m.fill(band, "hazard")
        m.fill(band & (np.floor((a / TAU * 24 + 24)) % 2 == 0), "hazard_k")
        m.fill((r < 16.4) & (np.abs(x - bx) < 0.8) & (np.abs(np.sin(a * 6)) > 0.95), "bare_metal")
    for bx in (-14, 14):
        m.fill((np.abs(x - bx) < 3.2) & (np.abs(y) < 14 - z * 0.25) & (z < 6), "opt_iron")
    m.fill((np.abs(x) < 17) & (np.abs(np.abs(y) - 9) < 1.4) & (z < 2.5), "opt_iron")
    # the port, open toward you and up: hot inside
    d = np.array([0, -0.72, 0.70])
    q = p - np.array([0, 0, zc])
    h = q @ d
    off = np.linalg.norm(q - h[..., None] * d, axis=-1)
    m.fill((off < 9.6) & (h > 10) & (h < 16.5), "bare_metal")
    m.carve((off < 8.0) & (h > 4.5))
    m.fill((off < 8.0) & (h > 2.5) & (h < 4.6), "ember")
    for k in range(8):
        t = TAU * k / 8
        u = np.array([math.cos(t), math.sin(t) * 0.70, math.sin(t) * 0.72])
        m.fill(np.linalg.norm(p - (np.array([0, 0, zc]) + d * 16.6 + u * 8.9), axis=-1) < 1.1, "gunmetal")
    c = np.array([0, 0, zc]) + d * 11.0
    lump = boulder(p, tuple(c), (7.2, 6.6, 6.8), 44, 0.45, 9)
    s = lump > 0
    v = np.abs(fbm(p / 3.4 + 20, 62, 2) - 0.5)
    m.fill(s, "red_dark")
    m.fill(s & (v < 0.075), "red_glow_dim")
    m.fill(s & (v < 0.035), "red_glow")
    for t in (0.5, 0.5 + TAU / 3, 0.5 + 2 * TAU / 3):
        u = np.array([math.cos(t), math.sin(t) * 0.70, math.sin(t) * 0.72])
        m.fill(rod(p, c + u * 8.8, c + u * 5.0 + d * 2.2, 1.1), "bare_metal")
    # a chain round it, and the mine's number scratched away
    for k in range(30):
        t = TAU * k / 30
        m.fill(np.linalg.norm(p - np.array([4.5 + 1.2 * math.sin(3 * t), 15.6 * math.cos(t), zc + 15.6 * math.sin(t)]), axis=-1) < 1.35, "bare_metal" if k % 2 else "opt_iron")
    m.fill((r < 14.9) & (np.abs(x + 7) < 4.5) & (y < -4) & (np.abs(z - 11) < 3.5), "hazard")
    m.fill((r < 15.2) & (np.abs(x + 7) < 4.5) & (y < -4) & (np.abs(z - 11) < 3.5) & (n + 0.1 * np.sin(x * 3 + z * 5) > 0.5), "opt_iron")
    # the plug it was shut with hangs off its chain
    m.fill(rod(p, (18.5, -12, 0.5), (18.5, -12, 3.2), 5.2) & (z < 4), "gunmetal2")
    m.fill(rod(p, (18.5, -12, 3.4), (18.5, -12, 4.2), 3.0) & (z < 5), "hazard")
    for k in range(9):
        t = k / 8
        e = np.array([9 + 8 * t, -11 - 1 * t, 22 - 17 * t - 5 * math.sin(math.pi * t)])
        m.fill(np.linalg.norm(p - e, axis=-1) < 0.95, "bare_metal" if k % 2 else "opt_iron")
    return m


# ------------------------------------------------------------ Slake's own stims

def fine():
    F.use_grid(44, food=False)
    return F.model()


def blackout():
    """A black flask sealed in dripping red wax."""
    m = fine()
    X, Y, Z = F.X, F.Y, F.Z
    fl = (np.maximum(np.abs(X) / 3.6, 0) ** 4 + (np.abs(Y) / 6.8) ** 4 < 1) & (Z < 13)
    F.put(m, fl, "umbra_black2")
    F.put(m, fl & (Z > 1.5) & (Z < 11.5) & (np.abs(np.abs(Y) - 5.2) < 0.4) & (X < 0), "gunmetal2")
    for s in (-1, 1):                                       # a cross where the label was
        F.put(m, fl & (X < -2) & (np.abs(Z - 6.5) < 3) & (np.abs(Y - s * (Z - 6.5)) < 0.8), "war_red")
    F.put(m, (F.R < 2.6) & (Z > 12) & (Z < 16.5), "umbra_black2")
    F.put(m, (F.R < 3.3) & (Z > 14.5) & (Z < 19), "red_dark")
    F.put(m, (F.R < 2.6) & (Z > 18) & (Z < 19.8), "war_red")
    for a, lo in [(3.1, 9.5), (2.2, 11.5), (-2.3, 8.0), (-1.2, 12), (1.2, 10.5), (0.1, 11)]:
        c = (3.0 * math.cos(a), 4.0 * math.sin(a))
        F.put(m, (np.hypot(X - c[0], Y - c[1]) < 1.0) & (Z > lo) & (Z < 15.5), "war_red")
    return m


def hollow():
    """A bone inhaler, side on, the canister standing out of it."""
    m = fine()
    X, Y, Z = F.X, F.Y, F.Z
    F.rod(m, (0, 3.4, 4.6), (0, 1.8, 11.5), 3.3, "atlas_cream")
    F.rod(m, (0, 3.2, 4.0), (0, -6.6, 3.4), 2.9, "atlas_cream")
    F.rod(m, (0, -6.4, 3.4), (0, -8.2, 3.3), 3.3, "atlas_cream2")
    F.rod(m, (0, -7.6, 3.35), (0, -9.4, 3.2), 2.3, "dark")
    F.rod(m, (0, 1.5, 12.8), (0, 0.2, 18.2), 2.5, "bare_metal")
    F.rod(m, (0, 1.0, 15), (0, 0.8, 15.8), 2.65, "war_red")
    for k in range(4):                                       # finger ribs down the back
        F.put(m, (m.g != 0) & (np.abs(Z - 5.2 - k * 1.7) < 0.35) & (Y > 3.2), "atlas_cream2")
    F.put(m, (m.g != 0) & (X < -2.0) & (np.hypot(Y - 2.8, Z - 7.4) < 1.5) & (np.hypot(Y - 2.8, Z - 7.4) > 0.7), "dark")
    F.box(m, -3, -7, 0, 3, 6, 1.0, "gunmetal2")
    return m


def hookline():
    """A steel syringe in a cradle, its needle bent like a fish hook and a
    turn of orange line round the barrel."""
    m = fine()
    X, Y, Z = F.X, F.Y, F.Z
    for y in (-2.6, 5.0):
        F.box(m, -3, y - 0.8, 0, 3, y + 0.8, 5, "gunmetal")
    F.box(m, -3.4, -4, 0, 3.4, 6.5, 1.2, "gunmetal2")
    z = 7.2
    F.rod(m, (0, -3.2, z), (0, 5.8, z), 2.7, "steel2")
    gap = (m.g != 0) & (X < -0.4) & (Y > -2.2) & (Y < 4.6) & (np.abs(Z - z) < 1.7) & (Z > 5.2)
    F.put(m, gap, "leaf3")
    F.put(m, gap & (np.floor(Y * 1.0) % 2 == 0) & (Z < z), "opt_yellow")
    for y in (-3.4, 5.8):
        F.put(m, (np.hypot(X, Z - z) < 3.4) & (np.abs(Y - y) < 0.55), "bare_metal")
    F.put(m, (np.hypot(X, Z - z) < 3.1) & (np.abs(Y - 1.2) < 1.3), "orange")
    F.put(m, (np.hypot(X, Z - z) < 3.15) & (np.abs(Y - 1.2) < 1.3) & (np.floor(Y * 2) % 2 == 0), "rust_streak")
    F.rod(m, (0, 6, z), (0, 9, z), 0.8, "bare_metal")       # the plunger
    F.put(m, (np.hypot(X, Z - z) < 2.7) & (np.abs(Y - 9.6) < 0.6), "steel")
    F.rod(m, (0, -3.6, z), (0, -5.2, z), 1.3, "brass")      # and the needle
    F.rod(m, (0, -5, z), (0, -7.4, z), 0.6, "bare_metal")
    d = np.hypot(Y + 7.4, Z - z - 2.9)
    F.put(m, (np.abs(X) < 0.55) & (d < 3.4) & (d > 2.4) & (Y < -7.2), "bare_metal")
    F.rod(m, (0, -7.2, z + 5.8), (0, -6.6, z + 5.0), 0.5, "bare_metal")
    F.rod(m, (0, -6.5, z + 5.1), (0, -7.4, z + 3.8), 0.5, "bare_metal")
    return m


def glasseye():
    """An old amber dropper bottle, an eye on its label."""
    m = fine()
    X, Y, Z = F.X, F.Y, F.Z
    F.disc(m, 0, 0, 5.4, 0, 9.5, "rust")
    F.disc(m, 0, 0, 4.6, 9.5, 10.5, "rust")
    F.disc(m, 0, 0, 3.4, 10.5, 11.5, "rust")
    F.put(m, (F.R < 5.4) & (F.R > 4) & (np.abs(F.TH - 2.2) < 0.10) & (Z > 1.5) & (Z < 9), "orange")
    F.put(m, (F.R < 5.5) & (Z > 1.6) & (Z < 8) & (X < -1.5), "atlas_cream")
    lens = (np.hypot(Y, Z - 4.8 + 2.6) < 4.1) & (np.hypot(Y, Z - 4.8 - 2.6) < 4.1)
    lab = (F.R < 5.5) & (X < -1.5)
    F.put(m, lab & lens, "dark")
    F.put(m, lab & lens & (np.hypot(Y, Z - 4.8) < 1.15), "opt_yellow")
    F.disc(m, 0, 0, 3.7, 11.5, 13.8, "umbra_black2")
    F.put(m, (F.R < 3.8) & (F.R > 3.1) & (Z > 11.5) & (Z < 13.8) & (np.floor(F.TH * 14 / TAU * 2) % 2 == 0), "gunmetal2")
    F.ball(m, 0, 0, 16.4, 2.5, "red_dark", h=3.6)
    F.put(m, (F.R < 2.6) & (Z > 13.6) & (Z < 14.4), "war_red")
    return m


GOODS = {"starsalt": starsalt, "driftmoss": driftmoss, "burnrush": burnrush, "spawnglass": spawnglass, "cindrite": cindrite}
STIMS = {"blackout": blackout, "hollow": hollow, "hookline": hookline, "glasseye": glasseye}


def coat(k):
    """The two fronts of a long coat, swung out by k of the way, at the block
    size of the people who wear them. Loops down the lining hold what's for sale."""
    m, p, X, Y, Z = grid(26, 40, 32)
    for side in (-1, 1):
        a = math.radians(14 + 76 * k)          # from closed across the chest to wide open
        hinge = (2.2, side * 5.2)
        d = (math.cos(a) * 0.55, side * math.sin(a))
        n = math.hypot(*d)
        d = (d[0] / n, d[1] / n)
        u = (X - hinge[0]) * d[0] + (Y - hinge[1]) * d[1]            # out along the panel
        w = -(X - hinge[0]) * d[1] * side + (Y - hinge[1]) * d[0] * side   # towards its lining: -
        flare = 8.2 + np.clip(24 - Z, 0, 16) * 0.10
        on = (u >= 0) & (u <= flare) & (Z >= 7) & (Z <= 25 - u * 0.22)
        m.fill(on & (np.abs(w) <= 0.95), "dark")
        inner = on & (w < -0.1) & (w > -1.0)
        m.fill(inner & (u > 0.8) & (u < flare - 0.7) & (Z > 8), "red_dark")
        if k < 0.4:
            continue
        for z, mat, glow in ((20.5, "helix_white2", "helix_white2"), (15, "orange", "war_red"), (9.8, "leaf3", "leaf3")):
            for c in (2.2, 5.4):
                bit = (np.abs(u - c) <= 0.95) & (w < -0.9) & (w > -2.7)
                m.fill(bit & (np.abs(Z - z) <= 1.1), mat if side > 0 else glow)
                m.fill(bit & (np.abs(Z - z - 1.3) <= 0.4), "steel")
            m.fill(on & (u > 0.8) & (u < flare - 0.7) & (w < -0.9) & (w > -1.9) & (np.abs(Z - z + 1.7) < 0.5), "umbra_black2")
    return m


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for k, fn in {**GOODS, **STIMS}.items():
        if want and k not in want:
            continue
        m = fn()
        m.g[..., -1] = 0
        if k in STIMS:
            m = F._finish(m, "b_" + k)
        m.export("vx_boost_" + k, blend=False, preview=False)
        print(k, m.g.shape, int((m.g != 0).sum()))
    if not want or "coat" in want:
        for i in range(3):
            m = coat(i / 2)
            m.extra["facing"] = "+x"
            m.export("vx_coat_open_%d" % i, blend=False, preview=False)


if __name__ == "__main__":
    main()
