"""Capital city STREET kit (vx_city_*), in fine voxels (see finer.py): what
stands in the streets, parks and on the aprons. The big buildings are in
city.py, the things that give a street its height in city_depth.py.

Dark bodies, neon as thin lines; a large lit area takes a *_dim glow, since
the full ones wash out to white under the lamps. The camera sees tops and
SOUTH faces (min y). Footprints match the first versions (v0.94).

    python3 art/voxel/pipeline/street.py [names...] [--fast]

`<name>_f0..` are frames the game plays (godot/src/art/lively.gd): the
fountain's water, the billboard's adverts.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as W  # noqa: E402
from finer import K, KL, V  # noqa: E402
from nature import foliage  # noqa: E402

TAU = math.tau


def foot(m, w, d, h, mat="gunmetal2", trim="steel2", bolts=True):
    """A bolted base plate: a skirt, a step in, a bolt at each corner."""
    m.block(-w / 2, -d / 2, 0, w / 2, d / 2, h - 0.5, mat, 1.0)
    m.block(-w / 2 + 1, -d / 2 + 1, h - 0.5, w / 2 - 1, d / 2 - 1, h + 0.5, trim, 1.0)
    if bolts:
        for sx in (-1, 1):
            for sy in (-1, 1):
                m.dot(sx * (w / 2 - 1), sy * (d / 2 - 1), h, "bare_metal", 0.45)


def wheel(m, x, y, r, w, hub="steel"):
    """A tyre with its axle along y, tread cut into it, the hub sunk in."""
    X, Y, Z = m._grid()
    q = np.hypot(X - x, Z - r)
    on = (q <= r) & (np.abs(Y - y) <= w / 2)
    m.fill(on, "hazard_k")
    m.fill(on & (q > r - 0.5) & (np.floor(np.arctan2(Z - r, X - x) * 5) % 2 == 0), 0)
    m.fill(on & (q < r * 0.6), "steel2")
    m.fill(on & (q < r * 0.28), hub)
    m.fill(on & (q < r * 0.6) & (q > r * 0.42) & (np.abs(Y - y) > w / 2 - 0.5), "dark")


def text(m, x0, x1, z, y, mat, seed, h=1.0):
    """A row of dashes that reads as writing, on the south face at y."""
    rnd = random.Random(seed)
    x = x0
    while x < x1 - 0.4:
        w = min(rnd.choice((0.5, 1.0, 1.5, 2.0)), x1 - x)
        m.box(x, y, z, x + w, y + 0.5, z + h, mat)
        x += w + 0.5


def awning(m, x0, x1, y0, y1, z0, z1, a, b, stripe=3.0, val=2.0):
    """Striped cloth falling from z1 at the back to z0 at the front, a
    scalloped valance along the front."""
    X, Y, Z = m._grid()
    t = np.clip((Y - y0) / (y1 - y0), 0, 1)
    rib = np.abs(np.mod((X - x0) / stripe, 1) - 0.5) * 2                 # 1 at a seam
    top = z0 + (z1 - z0) * t ** 0.9
    on = (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1)
    odd = np.floor((X - x0) / stripe).astype(int) % 2 == 0
    cloth = on & (Z <= top) & (Z > top - 1.0)
    m.fill(cloth & odd, a)
    m.fill(cloth & ~odd, b)
    drop = val * (0.55 + 0.45 * np.sqrt(np.clip(1 - (rib * 1.0) ** 2, 0, 1)))
    hem = (X >= x0) & (X <= x1) & (Y >= y0 - 0.5) & (Y <= y0 + 0.2) & (Z <= z0 + 0.5) & (Z >= z0 - drop)
    m.fill(hem & odd, a)
    m.fill(hem & ~odd, b)


def bulb(m, L, x, y, z, mat="lamp_amber", light=False):
    m.bar((x, y, z), (x, y, z + 1.4), 0.3, "dark")
    m.dot(x, y, z, mat, 0.7)
    if light:
        L.add(m, x, y, z, mat)


# ------------------------------------------------------------------ parks


def build_fountain(f=0):
    """Stepped stone basins of glowing water round a spire: water arcs from
    eight jets, sheets off the upper bowl and rings out over the pool."""
    m = V.Model(96, 80, 41)
    L = KL.Lights()
    X, Y = K.xy(m)
    r = np.hypot(X, Y / 0.83)
    a = np.arctan2(Y / 0.83, X)
    ph = f / 4.0
    slot = np.mod(a / TAU * 48, 1) < 0.07
    m.col(r <= 47, 0, 1.5, "gunmetal2")
    m.col((r <= 45.5) & (r > 41), 1.5, 3.5, "gunmetal")
    m.col((r <= 45) & (r > 41.5) & ~slot, 3.5, 4.5, "steel2")             # coping stones
    m.col((r <= 46.6) & (r > 45.6) & ~slot, 1.0, 2.0, "cyan_dim")
    m.col(r <= 41, 0, 2, "corv_navy2")
    # the pool: still here, the shader ripples and mirrors it
    pool = (r <= 41) & (r > 28)
    m.col(pool, 1.5, 3.0, "liq_lit")
    # middle basin
    m.col((r <= 30) & (r > 26), 0, 6, "gunmetal")
    m.col((r <= 30.5) & (r > 26.5) & ~slot, 6, 7, "steel2")
    m.col((r <= 29.9) & (r > 29.2) & (np.mod(a / TAU * 24, 1) < 0.45), 2.5, 5, "dark")
    m.col(r <= 26, 0, 4.5, "corv_navy2")
    m.col(r <= 26, 4, 5.5, "liq_lit")
    # the upper bowl on its foot, water sheeting off the rim
    m.cylinder((0, 0, 4), 6, 7, "z", "gunmetal2", r2=4.5)
    for k in range(6):
        m.col((r <= 6.5 + k * 1.1) & (r > 4 + k), 10 + k * 0.6, 11.5 + k * 0.6, "gunmetal")
    m.col((r <= 12.4) & (r > 10.8), 13, 14.5, "steel2")
    m.col(r <= 10.8, 11.5, 14.0, "liq_lit")
    fall = (r > 12.4) & (r <= 13.2) & (np.mod(a / TAU * 40 + 0.13 * f, 1) < 0.55)
    m.col(fall, 5, 13.5, "liq_water")
    m.col(fall & (np.mod(a / TAU * 40 + 0.13 * f, 1) < 0.2), 5, 13.5, "cyan_dim")
    # jets: arcs from the middle basin out into the pool
    for k in range(8):
        b = (k + 0.5) * TAU / 8
        m.block(math.cos(b) * 28 - 1.2, math.sin(b) * 28 * 0.83 - 1.2, 6, math.cos(b) * 28 + 1.2, math.sin(b) * 28 * 0.83 + 1.2, 8, "brass", 0.8)
        for q in range(26):
            t = (q + ph * 2 % 1) / 26.0
            d = 28 + 8.5 * t
            z = 8 + 26 * t * (1 - t) * 1.2 - 5.5 * t * t
            if (q + f) % 4 < 3:
                m.dot(math.cos(b) * d, math.sin(b) * d * 0.83, z, "helix_glow" if (q + f) % 4 == 0 else "cyan_dim", 0.75 - 0.2 * t)
        for q in range(7):                                                # where it lands
            c = q * TAU / 7 + ph
            m.dot(math.cos(b) * 36.5 + math.cos(c) * (1.2 + ph * 1.6), math.sin(b) * 36.5 * 0.83 + math.sin(c) * (1.2 + ph * 1.6), 3.2, "helix_glow", 0.45)
    # the spire and its turning ring
    m.cylinder((0, 0, 12), 2.8, 22, "z", "gunmetal", r2=1.2)
    for z in (17, 22, 27):
        m.cylinder((0, 0, z), 3.0, 1, "z", "steel2")
    m.cylinder((0, 0, 34), 1.6, 1.5, "z", "steel2")
    m.ellipsoid((0, 0, 37.4), (2.3, 2.3, 2.6), "helix_glow")
    for q in range(120):
        c = q * TAU / 120
        z = 28 + 2.2 * math.sin(c * 3 + ph * TAU / 1.0)
        m.dot(12 * math.cos(c), 10 * math.sin(c), z, "cyan" if q % 10 else "helix_glow", 0.55 if q % 10 else 0.9)
    L.add(m, 0, 0, 36, "helix_glow")
    for k in range(8):
        b = k * TAU / 8
        lx, ly = 43.4 * math.cos(b), 36 * math.sin(b)
        m.block(lx - 1.4, ly - 1.4, 4, lx + 1.4, ly + 1.4, 6, "gunmetal2", 0.6)
        L.add(m, lx, ly, 6, "lamp_white")
    L.finish(m, beacon=False)
    m.extra["true_shade"] = True
    return m


def build_monument():
    """The founders' monument: a stepped plinth with a bronze plaque and an
    obelisk in fluted stone, seams of light up its edges, a crest above."""
    m = V.Model(32, 32, 84)
    L = KL.Lights()
    m.block(-16, -16, 0, 16, 16, 1.5, "gunmetal2", 1.5)
    m.block(-14.5, -14.5, 1.5, 14.5, 14.5, 3, "gunmetal", 1.5)
    m.block(-12, -12, 3, 12, 12, 7, "gunmetal2", 1.0)
    m.block(-12.5, -12.5, 6.5, 12.5, 12.5, 7.5, "steel2", 1.0)
    m.box(-11, -12.5, 5.8, 11, -12, 6.3, "lamp_amber")
    m.box(-6, -13, 3.2, 6, -12, 5.6, "corv_gold2")
    text(m, -5, 5, 4.6, -13, "corv_gold", 3, 0.5)
    text(m, -4, 4, 3.7, -13, "corv_gold", 4, 0.5)
    m.block(-9.5, -9.5, 7.5, 9.5, 9.5, 9.5, "gunmetal", 1.0)
    X, Y, Z = m._grid()
    s = 7.2 - (Z - 9.5) * 0.072
    ax, ay = np.abs(X), np.abs(Y)
    body = (np.maximum(ax, ay) <= s) & (Z >= 9.5) & (Z < 74)
    m.fill(body, "umbra_black")
    for u, w in ((ax, ay), (ay, ax)):                                    # flutes sunk in every face
        flute = body & (w > s - 0.8) & (np.mod(u / np.maximum(s, 0.1) * 3.0 + 0.5, 1) < 0.45) & (u < s - 1.2) & (np.mod(Z, 16) > 1.6)
        m.fill(flute, 0)
    m.fill(body & (np.mod(Z, 16) < 1.2), "gunmetal")
    edge = body & (np.minimum(ax, ay) > s - 0.75) & (np.mod(Z, 16) >= 1.2)
    m.fill(edge, "lamp_amber")
    m.fill(body & (Z > 72), "corv_gold")
    # the crest: a planet and its ring held in two arms
    m.bar((-3, 0, 73), (-4.5, 0, 77.5), 0.6, "corv_gold2")
    m.bar((3, 0, 73), (4.5, 0, 77.5), 0.6, "corv_gold2")
    m.ellipsoid((0, 0, 78.6), (3.3, 3.3, 3.3), "helix_glow")
    ring = (np.abs(np.hypot(X, Y * 1.15) - 6) < 0.6) & (np.abs(Z - 78.6 - X * 0.3) < 0.5)
    m.fill(ring, "corv_gold")
    L.add(m, 0, 0, 79, "helix_glow")
    for (x, y) in ((-13.5, -13.5), (13.5, -13.5), (-13.5, 13.5), (13.5, 13.5)):
        m.block(x - 1.2, y - 1.2, 3, x + 1.2, y + 1.2, 4, "steel2", 0.5)
        L.add(m, x, y, 4, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_glowtree():
    """A park tree with leaves that glow at the tips, in a ringed planter."""
    m = V.Model(28, 28, 41)
    L = KL.Lights()
    m.block(-6.5, -6.5, 0, 6.5, 6.5, 3.5, "gunmetal2", 1.5)
    m.block(-7, -7, 2.5, 7, 7, 3.5, "steel2", 1.5)
    m.block(-5.5, -5.5, 2.5, 5.5, 5.5, 3.5, "ter_soil", 1.0)
    m.box(-5.5, -7, 1, 5.5, -6, 1.5, "cyan_dim")
    m.bar((0, 0, 3), (0.8, 0, 16), 1.7, "bark2", r2=1.2)
    m.bar((0.8, 0, 14), (-4, 1, 24), 1.0, "bark2", r2=0.5)
    m.bar((0.8, 0, 15), (5, -1, 25), 1.0, "bark2", r2=0.5)
    rnd = random.Random(5)
    for hue, mats in ((0, ("pine2", "teal2", "teal_glow_dim", "teal_glow")), (1, ("corv_navy2", "umbra_violet", "umbra_violet", "umbra_seam"))):
        c = []
        for k in range(8):
            a = k * 2.399 + hue * 1.2
            q = 2.5 + 5.6 * math.sqrt((k + 0.5) / 8)
            c.append(((math.cos(a) * q, math.sin(a) * q, 30 - q * 0.75 + rnd.uniform(-2, 2) + hue), rnd.uniform(3.0, 4.6)))
        foliage(m, c, mats, 31 + hue)
    for k in range(7):                                       # fallen light in the soil
        m.dot(rnd.uniform(-4.5, 4.5), rnd.uniform(-4.5, 4.5), 3.7, "teal_glow_dim", 0.5)
    L.add(m, 0, 0, 34, "teal_glow")
    L.finish(m, beacon=False)
    m.extra["true_shade"] = True
    return m


def build_bench():
    """A slatted bench: cast legs with a scroll foot, timber slats with gaps,
    a raked back and a light strip under the seat."""
    m = V.Model(28, 12, 10)
    for x in (-12, 0, 11):
        m.block(x, -4, 0, x + 1.5, 4, 1, "gunmetal", 0.4)
        m.bar((x + 0.7, -2.5, 0.5), (x + 0.7, -2.8, 4), 0.6, "gunmetal")
        m.bar((x + 0.7, 2.5, 0.5), (x + 0.7, 4.4, 9), 0.6, "gunmetal")
    for y in (-4.0, -2.0, 0.0, 2.0):
        m.box(-14, y, 4, 14, y + 1.5, 5, "wood_warm")
        for x in (-8.3, 5.2):
            m.box(x, y, 4, x + 0.5, y + 1.5, 5, "wood_warm2")
    for k in range(2):
        m.box(-14, 3.4 + k * 0.6, 6 + k * 2.0, 14, 4.4 + k * 0.6, 7.4 + k * 2.0, "wood_warm")
    for x in (-14, 13.2):
        m.box(x, -3.5, 7, x + 0.8, 3.5, 7.8, "steel2")
        m.box(x, -3.5, 5, x + 0.8, -2.7, 7, "steel2")
    m.box(-13, -4, 3, 13, -3.5, 3.5, "cyan_dim")
    m.soft = False
    m.extra["true_shade"] = True
    return m


# ------------------------------------------------------------------ signs


def _advert(m, f, x0, x1, z0, z1, y):
    """One picture on a holo panel: a ship over a planet, a bowl of noodles,
    a face in a visor."""
    X, Y, Z = m._grid()
    u, w = (X - x0) / (x1 - x0), (Z - z0) / (z1 - z0)
    face = (Y > y) & (Y < y + 0.5) & (u > 0) & (u < 1) & (w > 0) & (w < 1)
    px, pz = X - (x0 + x1) / 2, Z - (z0 + z1) / 2
    base = ("corv_navy2", "red_dark", "umbra_black")[f]
    m.fill(face, base)
    if f == 0:
        m.fill(face & (np.hypot(px + 8, pz + 6) < 9.5), "umbra_violet")
        m.fill(face & (np.hypot(px + 9.5, pz + 7.5) < 8.0), "teal_glow_dim")
        ship = (np.abs(pz - 2 - px * 0.12) < np.clip((px + 9) * 0.22, 0, 2.2)) & (px > -9) & (px < 9.5)
        m.fill(face & ship, "helix_white")
        m.fill(face & ship & (px < 0) & (np.abs(pz - 2 - px * 0.12) < 0.6), "cyan")
        m.fill(face & (np.abs(pz - 2 - px * 0.12) < 0.7) & (px < -4) & (px > -14), "cyan_dim")
        for (sx, sz) in ((-13, 6), (3, 7), (12, 5), (10, -2), (13, -5)):
            m.fill(face & (np.hypot(px - sx, pz - sz) < 0.5), "helix_glow")
    elif f == 1:
        m.fill(face & (np.hypot(px, (pz + 1) * 1.1) < 9) & (pz < -1), "helix_white2")
        m.fill(face & (np.hypot(px, (pz + 1) * 1.1) < 9) & (pz < -2.6) & (pz > -4), "war_red")
        m.fill(face & (np.abs(px) < 8) & (pz >= -1) & (pz < 0.6 + np.sin(px * 1.7) * 0.6), "lamp_amber")
        m.fill(face & (np.abs(px - pz * 1.2 - 3) < 0.45) & (pz > 0) & (pz < 7.5), "wood_warm")
        m.fill(face & (np.abs(px - pz * 1.2 - 5) < 0.45) & (pz > 0) & (pz < 7.5), "wood_warm")
        for k in (-5, -1.5):
            m.fill(face & (np.abs(px - k - np.sin(pz * 1.1) * 0.9) < 0.45) & (pz > 1.8) & (pz < 7), "window_dim")
    else:
        m.fill(face & (np.hypot(px * 1.05, pz - 0.5) < 8.4), "umbra_violet")
        m.fill(face & (np.hypot(px * 1.05, pz - 0.5) < 7.2), "corv_navy")
        m.fill(face & (np.abs(pz - 1.5) < 2.2) & (np.abs(px) < 7), "umbra_seam")
        m.fill(face & (np.abs(pz - 2.6) < 0.5) & (np.abs(px + 1.5) < 3), "helix_glow")
        m.fill(face & (np.abs(px) < 2.4) & (np.abs(pz + 4.2) < 0.4), "cyan_dim")
        m.fill(face & (np.abs(np.abs(px) - 13) < 1.1) & (np.abs(pz) < 7) & (np.mod(np.floor(Z), 3) > 0), "red_glow_dim")
    text(m, x0 + 2, x0 + 15, z0 + 1.0, y - 0.01, "lamp_white" if f != 2 else "cyan", 40 + f, 1.0)


def build_billboard(f=0):
    """An advert pillar: a braced mast carrying a framed holo panel with its
    lamp hood and cabling."""
    m = V.Model(38, 12, 55)
    L = KL.Lights()
    foot(m, 12, 10, 3)
    m.box(-4, -5, 1, 4, -4.5, 1.5, "umbra_seam")
    m.block(-2, -1.5, 3, 2, 2.5, 34, "gunmetal", 0.8)
    m.box(-0.4, -2, 4, 0.4, -1.5, 30, "umbra_seam")
    for z in (10, 20, 29):
        m.block(-2.6, -2, z, 2.6, 3, z + 1.2, "steel2", 0.6)
    for s in (-1, 1):
        m.bar((s * 1.5, 1.5, 25), (s * 11, 1.5, 32), 0.7, "steel2")
    m.sag((2.4, 2, 26), (9, 2, 33), 2.0, 0.35, "dark")
    m.block(-18, -1, 31, 18, 2.5, 53, "gunmetal2", 1.0)                      # the case
    for x in range(-15, 16, 6):
        m.box(x, 2.5, 34, x + 3, 3, 50, "dark")
    _advert(m, f, -17, 17, 32, 52, -1.5)
    for (x0, z0, x1, z1) in ((-18, 31, 18, 32), (-18, 52, 18, 53), (-18, 31, -17, 53), (17, 31, 18, 53)):
        m.box(x0, -2.5, z0, x1, -1, z1, "steel2")
    m.box(-17.5, -3, 31.2, 17.5, -2.5, 31.7, "cyan")
    for x in (-12, 0, 12):                                                   # lamps on arms over it
        m.bar((x, 0, 53), (x, -3.5, 54), 0.4, "steel2")
        m.block(x - 1.5, -4.5, 53, x + 1.5, -2.5, 54, "gunmetal", 0.4)
        m.box(x - 1, -4.2, 52.5, x + 1, -2.8, 53, "lamp_white")
    L.add(m, -16.5, -2.5, 31, "cyan")
    L.add(m, 16.5, -2.5, 31, "cyan")
    L.finish(m, beacon=False)
    return m


def build_sign_v():
    """A tall neon shop sign: a glazed box of glyph panes on a bracket post."""
    rnd = random.Random(41)
    m = V.Model(12, 8, 44)
    L = KL.Lights()
    m.block(-2.5, -2.5, 0, 2.5, 2.5, 1.5, "gunmetal2", 0.8)
    m.bar((0, 0, 1), (0, 0, 11), 0.9, "gunmetal")
    m.block(-1.6, -1.6, 5, 1.6, 1.6, 6, "steel2", 0.5)
    m.block(-5, -2, 10, 5, 2.5, 43, "umbra_black", 0.8)
    m.block(-5.5, -2.5, 42, 5.5, 3, 43.5, "gunmetal2", 0.8)
    m.block(-5.5, -2.5, 9.5, 5.5, 3, 10.5, "gunmetal2", 0.8)
    pane = (("red_glow", "red_dark"), ("cyan", "corv_navy2"), ("umbra_seam", "umbra_black2"), ("lamp_amber", "red_dark"), ("teal_glow", "corv_navy2"))
    for k, (ink, back) in enumerate(pane):                                   # five panes, a glyph each
        z = 11.5 + k * 6.1
        m.sink(-3.8, 3.8, z, z + 5.2, -2, 0.5, back)
        cells = [(i, j) for i in range(3) for j in range(4)]
        on = {c for c in cells if rnd.random() < 0.6}
        for (i, j) in cells:
            for q in (i, 4 - i):
                if (i, j) in on:
                    m.box(-2.5 + q, -2, z + 0.5 + j, -1.5 + q, -1.5, z + 1.5 + j, ink)
    for x in (-5, 4.5):
        m.box(x, -2.5, 11, x + 0.5, -2, 42, "cyan")
    for z in (15, 27, 38):
        m.bar((4.8, 1, z), (5.8, 2.6, z), 0.4, "steel2")
    L.add(m, 0, -2.5, 41, "cyan")
    L.finish(m, beacon=False)
    return m


def build_departures():
    """The departures board: rows of flights on dark flaps, sunk in a deep
    case on two lattice legs."""
    rnd = random.Random(31)
    m = V.Model(80, 12, 46)
    L = KL.Lights()
    for s in (-1, 1):
        x = s * 29
        m.block(x - 4, -5, 0, x + 4, 5, 1.5, "gunmetal2", 1.0)
        for dx in (-2, 2):
            m.bar((x + dx, 0, 1), (x + dx, 0, 23), 0.8, "gunmetal")
        for z in range(3, 20, 5):
            m.bar((x - 2, 0, z), (x + 2, 0, z + 5), 0.45, "steel2")
    m.block(-40, -3, 21, 40, 4, 46, "gunmetal2", 1.2)
    m.sink(-38, 38, 23, 41, -3, 1.0, "umbra_black2")
    m.box(-38, -3.5, 42, 38, -3, 44.5, "corv_navy")
    text(m, -36, -14, 42.5, -4, "helix_glow", 5, 1.5)
    text(m, 20, 35, 42.5, -4, "lamp_amber", 6, 1.5)
    for k in range(6):
        z = 23.7 + k * 2.9
        m.box(-38, -2.4, z - 0.5, 38, -1.8, z, "gunmetal2")
        text(m, -36.5, -30, z + 0.4, -2.4, "lamp_amber", 50 + k, 1.4)
        text(m, -27, 6, z + 0.4, -2.4, "cyan_dim", 60 + k, 1.4)
        text(m, 11, 17, z + 0.4, -2.4, "lamp_amber", 70 + k, 1.4)
        text(m, 22, 35, z + 0.4, -2.4, rnd.choice(("green_glow", "green_glow", "red_glow", "lamp_amber")), 80 + k, 1.4)
    m.box(-39, -3.5, 21.3, 39, -3, 21.8, "cyan")
    for x in (-24, 0, 24):
        m.block(x - 3, -1, 46 - 0.5, x + 3, 3, 46, "steel2", 0.5)
    L.add(m, 0, -3.4, 45, "cyan")
    L.finish(m, beacon=False)
    return m


def build_neonpost():
    """A street light: a fluted post, a planter foot, a ring of light hung
    round a lantern head."""
    m = V.Model(12, 12, 41)
    L = KL.Lights()
    X, Y, Z = m._grid()
    m.block(-3, -3, 0, 3, 3, 2, "gunmetal2", 0.8)
    m.block(-2.2, -2.2, 2, 2.2, 2.2, 3.5, "steel2", 0.8)
    m.cylinder((0, 0, 3), 1.5, 30, "z", "gunmetal", r2=0.9)
    for z in (9, 20, 30):
        m.cylinder((0, 0, z), 1.9, 1, "z", "steel2")
    m.box(-0.8, -2.2, 12, 0.8, -1, 16, "umbra_black")
    m.box(-0.4, -2.7, 12.5, 0.4, -2, 15.5, "cyan_dim")
    ring = (np.abs(np.hypot(X, Y) - 5) < 0.6) & (np.abs(Z - 34) < 0.6)
    m.fill(ring, "cyan")
    for k in range(3):
        a = k * TAU / 3 + math.pi / 2
        m.bar((0, 0, 32), (5 * math.cos(a), 5 * math.sin(a), 33.6), 0.4, "steel2")
    m.cylinder((0, 0, 33), 2.0, 3.5, "z", "lamp_white")
    m.cylinder((0, 0, 36.5), 2.8, 1.5, "z", "gunmetal2", r2=1.2)
    m.dot(0, 0, 38.5, "steel", 0.6)
    L.add(m, 0, -1.5, 34, "lamp_white")
    L.finish(m, beacon=False)
    m.soft = False
    m.extra["true_shade"] = True
    return m


# ------------------------------------------------------------------ stalls


def build_foodcart():
    """A noodle cart: a panelled body on two wheels, a hot plate and pans, a
    parasol roof with bulbs, a push bar."""
    m = V.Model(32, 18, 26)
    L = KL.Lights()
    for x in (-9, 9):
        wheel(m, x, -6.6, 2.6, 1.2, "opt_yellow")
        wheel(m, x, 6.0, 2.6, 1.2)
    m.block(-13, -6, 3, 13, 6, 10, "gunmetal2", 1.0)
    for x in (-11.5, -3.5, 4.5):
        m.sink(x, x + 7, 4, 8.5, -6, 0.5, "war_red2")
        m.box(x + 2.8, -6.5, 6, x + 4.2, -5.8, 6.5, "bare_metal")
    m.box(-13, -6.5, 9, 13, -6, 9.5, "lamp_amber")
    m.block(-14, -7, 10, 14, 7, 11, "bare_metal", 1.0)
    m.block(-12, -3, 11, 3, 4, 12, "gunmetal", 0.6)                           # the hot plate
    for k, x in enumerate((-9, -4, 0.8)):
        m.cylinder((x, 0, 12), 2.2, 1.8 + k % 2, "z", "steel")
        m.cylinder((x, 0, 13.2 + k % 2), 1.7, 0.8, "z", ("ember", "ochre", "leaf1")[k])
    for k in range(4):
        m.cylinder((6 + (k % 2) * 3, -3 + (k // 2) * 3.2, 11), 1.2, 1.5, "z", "helix_white2")
    m.block(5, 3.5, 11, 12, 6, 14, "wood_warm", 0.4)
    m.bar((-13, -4, 8), (-16, -4, 11), 0.45, "steel")
    m.bar((-13, 4, 8), (-16, 4, 11), 0.45, "steel")
    m.bar((-15.6, -4.4, 11), (-15.6, 4.4, 11), 0.5, "wood_warm")
    for x in (-12, 12):
        m.bar((x, 4.5, 11), (x, 4.5, 23), 0.5, "steel2")
    awning(m, -15, 15, -8, 7, 21, 24.5, "umbra_violet", "corv_navy", 3.75, 1.6)
    for x in range(-12, 13, 6):
        bulb(m, L, x, -7, 17.6, "lamp_amber", x == 0)
    L.finish(m, beacon=False)
    m.extra["true_shade"] = True
    return m


def build_stall():
    """A fruit and parts stall: tilted crates of goods on a timber counter
    under a striped awning."""
    rnd = random.Random(12)
    m = V.Model(32, 20, 27)
    L = KL.Lights()
    m.block(-13, -6, 0, 13, 5, 8, "wood_warm2", 0.5)
    for x in np.arange(-13, 13, 2.6):
        m.box(x, -6.1, 0.5, x + 0.5, -5.5, 7.5, "bark2")
    m.box(-13.5, -6.5, 3.2, 13.5, -6, 4.2, "rusty")
    m.block(-14, -7, 8, 14, 5.5, 9, "wood_warm", 0.5)
    m.box(-13, -7.4, 8.2, 13, -7, 8.7, "lamp_amber")
    goods = (("war_red", "red2"), ("ochre", "ochre2"), ("leaf1", "leaf3"), ("umbra_violet", "corv_navy"))
    for k, (a, b) in enumerate(goods):                                        # crates tipped towards you
        x = -13 + k * 6.6
        for q in range(12):
            y = -6 + q * 0.75
            m.box(x, y, 9, x + 6, y + 0.75, 10 + q * 0.28, "wood_warm2")
        for i in range(4):
            for j in range(5):
                m.dot(x + 1.1 + i * 1.3 + rnd.uniform(-0.2, 0.2), -5.2 + j * 1.6, 10.8 + j * 0.62 + rnd.uniform(-0.2, 0.3), a if rnd.random() < 0.7 else b, 0.85)
        for xx in (x, x + 5.6):
            for q in range(12):
                y = -6 + q * 0.75
                m.box(xx, y, 9, xx + 0.4, y + 0.75, 11.2 + q * 0.28, "wood_warm")
        m.box(x + 1.5, -7.5, 9, x + 4.5, -7, 11, "stencil")
        text(m, x + 2, x + 4.2, 9.7, -7.6, "dark", 90 + k, 0.5)
    for x in (-14, 14):
        m.bar((x, 5, 0), (x, 5, 25), 0.55, "steel2")
        m.bar((x, -7, 9), (x, -7, 21), 0.4, "steel2")
        m.bar((x, 5, 17), (x, -5, 21.5), 0.35, "steel2")
    awning(m, -15.5, 15.5, -9, 6, 21, 25.5, "war_red", "fabric_oat", 3.1, 1.8)
    for x in (-10, 0, 10):
        bulb(m, L, x, -7.5, 17.5, "lamp_white", True)
    m.block(10, -9.5, 0, 14.5, -6.6, 4, "wood_warm", 0.3)                     # a crate left out front
    m.box(10.6, -9, 3.5, 13.9, -7.1, 4, "bark2")
    for k in range(5):
        m.dot(11.2 + (k % 3) * 1.1, -8.6 + (k // 3) * 1.1, 4.2, "ochre", 0.7)
    L.finish(m, beacon=False)
    m.extra["true_shade"] = True
    return m


# ------------------------------------------------------------------ transit


def build_train(nose=False):
    """A mag-train car at a person's size: flush glazing with people's lamps
    behind it, roof plant, a skirt with light under it. Hollow, with a floor
    and seats, so the roof can be cut away while you ride (voxel.gd cut). The
    middle car has a doorway each side, its leaves are vx_city_traindoor
    (stations/carriage.gd). The nose car runs to +x and has no way in. In whole
    voxels: half ones would make it wider than one texture can be."""
    m = W.Model(132, 36, 46)
    X, Y, Z = m._grid()

    def block(x0, y0, z0, x1, y1, z1, mat):
        m.box(x0, y0, z0, x1, y1, z1, mat)

    ends = 64.0
    k = np.clip((X - 26) / 38.0, 0, 1) if nose else np.zeros_like(X)
    half = 16.6 - 8.0 * k ** 2.2
    top = 41.0 - 24.0 * k ** 1.7
    yy = np.abs(Y) / np.maximum(half, 0.1)
    zz = np.clip((Z - 22) / np.maximum(top - 22, 0.1), 0, 9)
    body = (np.abs(X) < ends) & (yy < 1) & (Z > 6) & (yy ** 5 + zz ** 4 < 1)
    skin = body & (yy > 1 - 1.4 / np.maximum(half, 1))
    m.fill(body, "helix_white")
    m.fill(body & (Z < 9), "gunmetal2")
    m.fill(body & (Z > 9) & (Z < 10), "umbra_seam")
    m.fill(body & (Z > 17.5) & (Z < 18.5), "helix_cyan")
    m.fill(body & (np.mod(X + 64, 32) < 0.6), "helix_white2")
    glass = skin & (Z > 20) & (Z < 32) & (np.abs(X) < 60) & (X < 34 if nose else True)
    m.fill(glass, "glass")
    seat = np.floor((X + 64) / 12.0)
    m.fill(glass & (np.mod(X + 64, 12.0) > 1.5) & (np.mod(seat * 7, 5) < 4), "window_dim")
    if nose:
        m.fill(body & (k > 0.30) & (k < 0.70) & (Z > top - 6) & (yy < 0.8), "glass")
        m.fill(body & (k > 0.72) & (k < 0.76) & (Z > top - 4), "helix_cyan")
    else:
        room = (np.abs(X) < 61) & (np.abs(Y) < 14.6) & (Z > 8.5) & (Z < 37)
        m.g[room] = 0
        m.fill((np.abs(X) < 61) & (np.abs(Y) < 14.6) & (Z > 7.5) & (Z < 8.5), "corv_navy2")
        m.fill((np.abs(X) < 61) & (np.abs(Y) < 1) & (Z > 7.5) & (Z < 8.5), "helix_cyan")
        for sx in (-1, 1):
            for y in (-1, 1):
                for i in range(4):                                       # seats in pairs, backs to the window
                    x = sx * (18 + i * 11)
                    block(x - 4.5, min(y * 14.5, y * 9), 8.5, x + 4.5, max(y * 14.5, y * 9), 13, "gunmetal2")
                    block(x - 4.5, min(y * 14.5, y * 9), 13, x + 4.5, max(y * 14.5, y * 9), 14, "teal2")
                    block(x - 4.5, min(y * 14.5, y * 13), 14, x + 4.5, max(y * 14.5, y * 13), 19.5, "teal2")
            m.box(sx * 12 - 0.5, -0.5, 8, sx * 12 + 0.5, 0.5, 37, "steel2")
        for y in (-1, 1):                                                # the doorway, its frame and lit sill
            m.fill((np.abs(X) < 11) & (Y * y > 13.5) & body & (Z < 37), "corv_navy")
            m.g[(np.abs(X) < 9.5) & (Y * y > 13) & (Z > 8.5) & (Z < 35.5)] = 0
            m.fill((np.abs(X) < 9.5) & (Y * y > 13) & (Y * y < 16.6) & (Z > 7.5) & (Z < 8.5), "opt_yellow")
    m.box(-64, -11, 0, 60 if not nose else 48, 11, 6, "gunmetal")
    for x in range(-60, 48, 12):
        block(x, -13.5, 1, x + 9, 13.5, 6, "gunmetal2")
        m.box(x + 1.5, -14, 2.4, x + 7.5, -13.5, 3.4, "cyan")
        m.box(x + 1.5, 13.5, 2.4, x + 7.5, 14, 3.4, "cyan")
    for x in (-48, -10) if nose else (-50, -12, 26):                     # roof plant
        block(x, -7, 39, x + 24, 7, 43, "helix_white2")
        for q in range(6):
            m.box(x + 3 + q * 3.2, -5, 42.5, x + 4.6 + q * 3.2, 5, 43, "dark")
    m.box(-62, -0.8, 40, 20 if nose else 62, 0.8, 42, "helix_cyan")
    if nose:
        for y in (-5, 5):
            m.box(61, y - 2, 10, 64, y + 2, 14, "lamp_white")
    m.extra["true_shade"] = True
    return m


def build_traindoor():
    """One leaf of the mag-train's doors."""
    m = V.Model(11, 3, 28)
    m.block(-5, -1, 0, 5, 1, 27.5, "corv_navy", 0.5)
    for y in (-1, 1):
        m.box(-3.4, min(y, y * 0.4), 9, 3.4, max(y, y * 0.4), 24, "window_dim")
        m.box(-5, min(y, y * 0.4), 1, -4.2, max(y, y * 0.4), 27, "cyan_dim")
    m.soft = False
    return m


def build_rail(end=False):
    """A 4-tile span of guideway: sleepers, coil housings and the spine. The
    end piece closes in a buffer, its track to -x."""
    m = V.Model(64, 34, 22 if end else 7)
    x1 = 6 if end else 32
    m.box(-32, -16, 0, x1, 16, 2, "gunmetal2")
    for y in (-16, 13):
        m.box(-32, y, 2, x1, y + 3, 4, "gunmetal")
        m.box(-32, y + (0 if y < 0 else 2.5), 2.6, x1, y + (0.5 if y < 0 else 3), 3.2, "steel2")
    m.box(-32, -4, 2, x1, 4, 4.5, "steel2")
    m.box(-32, -2.5, 4.5, x1, 2.5, 5, "gunmetal")
    m.box(-32, -0.5, 5, x1, 0.5, 6, "umbra_seam")
    for x in range(-32, x1 - 7, 16):
        m.block(x + 2, -14, 2, x + 6, 14, 3, "gunmetal", 0.4)
        for y in (-10.5, 7):
            m.block(x + 8, y, 2, x + 14, y + 3.5, 4, "copper", 0.5)
            m.box(x + 10, y, 4, x + 12, y + 3.5, 4.5, "dark")
        m.box(x, -16, 0, x + 0.5, 16, 4, "dark")
    if end:
        X, Y, Z = m._grid()
        plate = (np.hypot(np.maximum(X - 6, 0), Y) < 16) & (X > 5)
        m.fill(plate & (Z < 2), "gunmetal2")
        m.fill(plate & (np.hypot(np.maximum(X - 6, 0), Y) > 14) & (Z < 4), "gunmetal")
        m.fill(plate & (X > 14) & (Z > 1.5) & (Z < 2) & (np.mod(X + Y, 6) < 3), "opt_yellow")
        for y in (-8, 8):
            m.bar((14, y, 2), (5, y, 14), 1.2, "steel2")
            m.cylinder((0, y, 11), 2.4, 4, "x", "dark")
        m.block(2, -14, 6, 7, 14, 17, "corv_navy", 0.8)
        m.box(1.6, -13, 11, 2.1, 13, 12.5, "umbra_seam")
        m.box(2, -13, 17, 7, 13, 17.5, "opt_yellow")
        for y in (-11, 11):
            m.block(3, y - 1.5, 17, 6, y + 1.5, 20.5, "lamp_red", 0.5)
    m.soft = False
    return m


def build_track():
    """Four tiles of Lowtown's line: two rails sunk in the paving between worn
    plates, a lit strip down the middle, nothing to trip over."""
    m = V.Model(64, 34, 3)
    m.box(-32, -15, 0, 32, 15, 1, "gunmetal2")
    for y in (-15, 14):
        m.box(-32, y, 0, 32, y + 1, 1.5, "opt_yellow")
        for x in range(-32, 32, 8):
            m.box(x, y, 1, x + 3, y + 1, 1.5, "dark")
    for y in (-9.5, 7.5):
        m.box(-32, y - 1, 0, 32, y + 3, 1, "dark")
        m.box(-32, y, 0, 32, y + 2, 2, "steel")
        m.box(-32, y + 0.5, 2, 32, y + 1, 2.5, "bare_metal")
    m.box(-32, -1.5, 0, 32, 1.5, 1.5, "gunmetal")
    m.box(-32, -0.5, 1, 32, 0.5, 2, "umbra_seam")
    rnd = random.Random(5)
    for x in range(-32, 32, 8):
        m.box(x, -15, 0.5, x + 0.5, 15, 1, "dark")
        for y in (-13.5, -5.5, 3, 11.5):
            m.dot(x + 1.5, y + 0.6, 1, "bare_metal", 0.45)
        if rnd.random() < 0.5:                      # a plate somebody has replaced
            y = rnd.choice((-6, 3))
            m.box(x + 1, y, 0.5, x + 7.5, y + 3, 1.1, rnd.choice(("copper", "steel2", "corv_navy")))
    m.soft = False
    return m


def build_buffer():
    """The end of that line: two sprung buffers on a braced block, a red lamp
    either side. The track comes from -x."""
    m = V.Model(20, 36, 24)
    m.block(-4, -16, 0, 8, 16, 3, "gunmetal2", 0.8)
    for y in (-9, 9):
        m.bar((7, y, 2), (0, y, 13), 1.4, "steel2")
        m.cylinder((-4, y, 9), 2.6, 4, "x", "dark")
        m.cylinder((-6, y, 9), 3.2, 1.2, "x", "steel")
    m.block(-3, -15, 5, 2, 15, 15, "corv_navy", 0.8)
    for y in range(-14, 14, 6):
        m.box(-3.5, y, 12.5, -3, y + 3, 14.5, "opt_yellow")
    m.box(-3.5, -15, 6, -3, 15, 7, "umbra_seam")
    for y in (-13, 13):
        m.block(-2, y - 1.5, 15, 1, y + 1.5, 19, "lamp_red", 0.5)
    m.soft = False
    return m


def build_canopy():
    """The platform canopy: ribbed glass and steel on branching posts, light
    strips under it and the station's name on the edge."""
    m = V.Model(96, 26, 40)
    L = KL.Lights()
    X, Y, Z = m._grid()
    for x in (-42, -14, 14, 42):
        m.block(x - 3, 4.5, 0, x + 3, 10.5, 1.5, "gunmetal2", 1.0)
        m.bar((x, 7.5, 1), (x, 7.5, 27), 1.3, "gunmetal")
        m.block(x - 1.8, 5.7, 8, x + 1.8, 9.3, 9.5, "steel2", 0.6)
        for dx, dy in ((-7, -8), (7, -8), (0, 3)):
            m.bar((x, 7.5, 25), (x + dx, 7.5 + dy, 33 + (0 if dy < 0 else 2)), 0.8, "steel2")
    roof = 33 + (Y + 13) * 0.13
    on = (np.abs(X) < 48) & (np.abs(Y) < 12.5)
    m.fill(on & (Z > roof) & (Z < roof + 1.0), "glass")
    m.fill(on & (np.mod(X + 48, 8) < 1) & (Z > roof - 0.5) & (Z < roof + 2), "steel2")
    m.fill(on & (np.abs(np.mod(Y + 12.5, 8) - 4) < 0.6) & (Z > roof) & (Z < roof + 1.5), "gunmetal")
    m.fill(on & (np.abs(Y) > 11.4) & (Z > roof - 1) & (Z < roof + 2), "gunmetal2")
    m.box(-48, -13, 32.5, 48, -12.5, 33.5, "umbra_seam")
    m.block(-19, -13, 34.5, 19, -11, 39.5, "umbra_black", 0.8)
    m.box(-18, -13.1, 34.6, 18, -12.6, 35.1, "umbra_seam")
    text(m, -10, 15, 36, -13, "lamp_white", 14, 2.0)
    disc = (np.hypot(X + 14, Z - 37) < 1.7) & (Y < -12.4)
    m.fill(disc, "cyan")
    m.fill(disc & (np.abs(Z - 37) < 0.4), "umbra_black")
    for x in (-36, 0, 36):
        m.box(x - 5, -4, 31.5, x + 5, -3, 32.5, "lamp_white")
        L.add(m, x, -3.5, 31, "lamp_white")
    L.finish(m, beacon=False)
    m.soft = False
    m.extra["true_shade"] = True
    return m


# ------------------------------------------------------------ the spaceport


def build_fueltruck():
    """An apron tanker: a glazed cab, a banded tank on saddles, hose reel,
    six wheels, a beacon."""
    m = V.Model(38, 18, 16)
    L = KL.Lights()
    for x in (-13, -8, 11):
        for y in (-6.2, 6.2):
            wheel(m, x, y, 2.4, 1.8)
    m.block(-17, -5, 2.5, 17, 5, 4.5, "gunmetal2", 0.6)
    m.box(-17.5, -6, 3, -16.5, 6, 4, "hazard")
    m.cylinder((-16, 0, 9), 4.8, 23, "x", "white2")
    m.ellipsoid((-16, 0, 9), (1.6, 4.8, 4.8), "white2")
    for x in (-14, -5.5, 3):
        m.cylinder((x, 0, 9), 5.1, 1, "x", "steel2")
        m.box(x - 0.5, -4.5, 4, x + 1.5, 4.5, 5.5, "gunmetal")
    m.cylinder((-11, 0, 9), 4.9, 3.4, "x", "opt_yellow")
    m.box(-15, -1.2, 13.4, 6, 1.2, 14.2, "steel2")                             # catwalk
    for x in (-9, -1):
        m.cylinder((x, 0, 14), 1.2, 1.2, "z", "gunmetal")
    m.block(-4, -6.5, 4, 2, -4.5, 8, "gunmetal", 0.5)                         # hose reel
    m.cylinder((-1, -7, 6), 1.6, 0.8, "y", "war_red")
    m.sag((-2.4, -7, 5.5), (-7, -6, 5), 1.6, 0.45, "dark")
    m.block(8, -6.5, 3, 17.5, 6.5, 9, "opt_yellow", 1.4)
    m.block(8.5, -6, 9, 16, 6, 12.5, "glass", 1.4)
    for (px, py) in ((8.8, -5.7), (8.8, 5.7), (15.2, -5.4), (15.2, 5.4)):
        m.bar((px, py, 8.5), (px, py, 12.5), 0.55, "opt_yellow")
    m.block(8, -6.2, 12.3, 15.8, 6.2, 13.3, "opt_yellow", 1.4)
    m.box(12.2, -7, 4, 12.6, -6, 9, "opt_yellow2")
    m.box(9.5, -7, 6.5, 11, -6.4, 7, "dark")
    m.box(17.2, -5, 4, 18, 5, 5, "gunmetal")
    L.add(m, 17, -5, 6, "lamp_white")
    L.add(m, 17, 4, 6, "lamp_white")
    L.add(m, 11, 0, 13, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_crawler():
    """A cargo crawler: tracks with road wheels, a corrugated container under
    its straps, a cab hung off the side."""
    m = V.Model(38, 22, 17)
    L = KL.Lights()
    X, Y, Z = m._grid()
    for s in (-1, 1):
        y = s * 8
        run = np.maximum(np.abs(X) - 14, 0)
        belt = (np.hypot(run, Z - 2.6) < 2.6) & (np.abs(Y - y) < 2.0)
        m.fill(belt, "hazard_k")
        m.fill(belt & (np.hypot(run, Z - 2.6) > 2.1) & (np.mod(X, 1.5) < 0.5), 0)
        m.fill((np.hypot(run, Z - 2.6) < 1.9) & (np.abs(Y - y) < 2.0) & (np.abs(Y - y) > 1.4), "gunmetal2")
        for x in range(-13, 14, 5):
            m.cylinder((x, y - 2.1, 2.4), 1.5, 4.2, "y", "steel2")
            m.cylinder((x, y - 2.3, 2.4), 0.6, 4.6, "y", "opt_yellow2")
    m.block(-16.5, -7, 3, 17, 7, 5.5, "gunmetal2", 0.6)
    m.box(-15, -8, 5, 9.5, 8, 5.5, "hazard")
    m.box(-15, -7, 5.5, 8, 7, 14.5, "blue2")
    for x in np.arange(-14.2, 7.6, 1.6):                                      # corrugated sides
        m.box(x, -7.5, 6.3, x + 0.8, 7.5, 13.7, "blue")
    m.box(-15, -7.5, 13.7, 8, 7.5, 14.7, "blue")
    m.box(-14, -6.5, 14.2, 7, 6.5, 14.8, "blue2")
    for x in range(-13, 7, 3):
        m.box(x, -6.5, 14.2, x + 1.5, 6.5, 14.8, "blue")
    for (x, y) in ((-15, -7.5), (7, -7.5), (-15, 6.5), (7, 6.5)):
        m.box(x, y, 5.5, x + 1, y + 1, 15.2, "steel2")
    for x in (-9, 1.5):
        m.box(x, -8, 5.5, x + 1, 8, 15.3, "hazard_k")
        m.box(x, -8.4, 9, x + 1, -7.8, 10.4, "bare_metal")
    m.box(-6, -8, 8.5, -0.5, -7.4, 11.5, "stencil")
    text(m, -5.4, -1, 9.6, -8.2, "dark", 21, 1.0)
    m.block(9.5, -6.5, 5, 17, 6.5, 8.5, "gunmetal", 1.0)
    m.block(10, -6, 8.5, 16.5, 6, 11.5, "glass", 1.0)
    m.block(9.5, -6.5, 11.5, 16.8, 6.5, 12.5, "gunmetal", 1.0)
    for y in (-5, 5):
        m.dot(17.2, y, 7, "lamp_white", 0.9)
    m.bar((9, 6, 6), (8.6, 6, 16), 0.7, "steel2")
    L.add(m, 13, 0, 12, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ------------------------------------------------------------ walls and kerbs


def build_vent():
    """An undercity plant block: a slatted grille glowing from below, a pump
    box, pipes over the back with valve and clamps."""
    m = V.Model(42, 26, 15)
    L = KL.Lights()
    m.block(-20, -12, 0, 20, 12, 7.5, "gunmetal2", 1.0)
    m.block(-20.5, -12.5, 0, 20.5, 12.5, 1.5, "gunmetal", 1.0)
    for x in range(-18, 19, 6):
        m.sink(x, x + 4.5, 2.5, 6, -12, 0.5, "dark")
    m.box(-20, -12.5, 6.6, 20, -12, 7.1, "umbra_seam")
    m.box(-17, -10, 3, 5, 9, 7.5, 0)                                         # the pit under the grille
    m.box(-17, -10, 3, 5, 9, 3.5, "red_glow_dim")
    for x in np.arange(-17, 5, 2.0):
        m.box(x, -10, 6, x + 1, 9, 7.5, "steel2")
    for y in (-4, 3):
        m.box(-17, y, 5.5, 5, y + 0.7, 7, "gunmetal")
    for (x0, y0, x1, y1) in ((-18, -11, 6, -10), (-18, 9, 6, 10), (-18, -11, -17, 10), (5, -11, 6, 10)):
        m.box(x0, y0, 7, x1, y1, 8.2, "hazard")
    m.block(8, -9, 7, 18, 5, 12, "gunmetal", 1.0)
    m.cylinder((13, -1.5, 12), 3.4, 1.2, "z", "steel2")
    m.cylinder((13, -1.5, 12.7), 2.6, 0.8, "z", "dark")
    for k in range(3):
        a = k * TAU / 6
        m.bar((13 - 2.8 * math.cos(a), -1.5 - 2.8 * math.sin(a), 13), (13 + 2.8 * math.cos(a), -1.5 + 2.8 * math.sin(a), 13), 0.4, "steel")
    m.sink(9, 13, 8.5, 11, -9, 0.5, "dark")
    m.box(9.6, -9, 9, 10.4, -8.4, 9.8, "lamp_green")
    m.box(11.4, -9, 9, 12.2, -8.4, 9.8, "lamp_amber")
    for (y, r, c) in ((10, 1.2, "copper"), (7.6, 0.9, "pipe")):
        m.bar((-20, y, 9.2), (20, y, 9.2), r, c)
        for x in range(-16, 20, 8):
            m.cylinder((x, y, 9.2), r + 0.5, 1, "x", "steel2")
    m.cylinder((2, 10, 10), 0.5, 2.6, "z", "steel")
    m.cylinder((2, 10, 12.4), 2.0, 0.7, "z", "war_red")
    L.add(m, 17, -8.5, 11, "lamp_red")
    L.finish(m, beacon=False)
    return m


def build_barrier():
    """A crash barrier, one tile long: a sloped concrete foot, a steel rail
    with hazard chevrons, a line of light."""
    m = V.Model(16, 6, 8)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 7.7) & (np.abs(Y) < 2.8 - Z * 0.35) & (Z < 4), "ter_conc2")
    m.block(-8, -1.5, 4, 8, 1.5, 7, "gunmetal2", 0.5)
    stripe = (np.mod(X + Z * 1.0, 4) < 2) & (np.abs(X) < 7.2) & (Y < -1) & (Y > -2) & (Z > 4.4) & (Z < 6.4)
    m.fill((np.abs(X) < 7.2) & (Y < -1) & (Y > -2) & (Z > 4.4) & (Z < 6.4), "hazard_k")
    m.fill(stripe, "hazard")
    m.box(-7.5, -0.4, 7, 7.5, 0.4, 7.5, "lamp_amber")
    for x in (-7, 6.4):
        m.box(x, -2, 4, x + 0.6, 2, 7.3, "steel2")
    return m


def _railing(m, along):
    """Posts on foot plates, a round top rail and two cables."""
    def P(u, w, z):
        return (u, w, z) if along == "x" else (w, u, z)
    for u in (-7.2, 0, 7.2):
        a, b = P(u - 1, -1.2, 0), P(u + 1, 1.2, 0)
        m.box(a[0], a[1], 0, b[0], b[1], 0.5, "gunmetal")
        m.bar(P(u, 0, 0), P(u, 0, 12), 0.6, "steel2")
        m.dot(*P(u, 0, 12.8), "bare_metal", 0.8)
    m.bar(P(-8.4, 0, 12), P(8.4, 0, 12), 0.75, "opt_yellow")
    for z in (4.5, 8.2):
        m.bar(P(-8.4, 0, z), P(8.4, 0, z), 0.4, "opt_yellow2")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def build_rail_y():
    return _railing(V.Model(16, 3, 14), "x")


def build_rail_y_side():
    return _railing(V.Model(3, 16, 14), "y")


def build_ac():
    """A wall air conditioner: a fan behind its guard, louvres, a drip pipe."""
    m = V.Model(16, 10, 14)
    X, Y, Z = m._grid()
    m.block(-8, -4.5, 1, 8, 5, 12.5, "white2", 0.8)
    q = np.hypot(X + 2.5, Z - 6.8)
    m.fill((q < 4.4) & (Y < -3) & (Y > -5), 0)
    m.fill((q < 4.4) & (Y < -2.5) & (Y > -3), "dark")
    a = np.mod(np.arctan2(Z - 6.8, X + 2.5) + q * 0.12, TAU / 4)
    m.fill((q < 3.8) & (a < 0.8) & (Y < -3) & (Y > -3.6), "steel2")
    m.fill((np.abs(q - 4.4) < 0.4) & (Y < -4) & (Y > -5), "steel")
    m.fill((np.abs(q - 2.4) < 0.3) & (Y < -4) & (Y > -4.6), "steel")
    m.fill((q < 0.9) & (Y < -3) & (Y > -5), "gunmetal")
    for z in np.arange(3, 11, 1.5):
        m.box(3.4, -5, z, 7, -4, z + 0.6, "gunmetal")
    m.box(-7, -4, 12.4, 7, 4, 13, "white")
    m.bar((6, 4, 1), (6, 4, 0), 0.6, "copper")
    for x in (-6, 5):
        m.bar((x, 4.5, 0), (x, -3.5, 1), 0.5, "steel2")
    return m


def build_door():
    """A doorway against a wall: a panelled leaf sunk in a lit frame, a step,
    a sign box, a keypad."""
    m = V.Model(24, 7, 31)
    L = KL.Lights()
    m.block(-12, -1, 0, 12, 3.5, 30, "gunmetal2", 0.6)
    for x in (-12, 9.5):
        m.block(x, -2, 0, x + 2.5, 3, 30, "steel2", 0.6)
        for z in (6, 14, 22):
            m.box(x - 0.2, -2.5, z, x + 2.7, 0, z + 1, "gunmetal")
    m.box(-7, -1.1, 0, 7, 1, 21, 0)
    m.box(-7, 1, 0.5, 7, 1.5, 21, "gunmetal")
    for s in (-1, 1):
        for (z0, z1) in ((2, 9), (10.5, 19.5)):
            m.box(min(s * 1, s * 6), 0.5, z0, max(s * 1, s * 6), 1.2, z1, "corv_navy2")
    m.box(-0.3, 0.5, 0.5, 0.3, 1.5, 21, "dark")
    m.box(1.2, 0, 9.4, 3.2, 0.6, 10, "brass")
    for (x0, z0, x1, z1) in ((-8, 0, -7, 22), (7, 0, 8, 22), (-8, 21, 8, 22)):
        m.box(x0, -2, z0, x1, 0.5, z1, "steel2")
    for x in (-7.2, 6.7):
        m.box(x, -2.4, 1, x + 0.5, -1.8, 21, "cyan_dim")
    m.box(-7, -2.4, 21.2, 7, -1.8, 21.7, "cyan_dim")
    m.block(-9, -3.5, 0, 9, -0.5, 1, "gunmetal", 0.5)
    m.block(-6, -3, 23, 6, 0, 28.5, "umbra_black", 0.6)
    m.box(-5.5, -3.4, 23.4, 5.5, -3, 24, "lamp_amber")
    text(m, -4.5, 4.8, 25, -3.4, "lamp_amber", 33, 2.0)
    m.block(8.2, -2, 9, 9.4, -0.5, 13, "gunmetal", 0.3)
    m.box(8.4, -2.4, 11.4, 9.2, -1.9, 12.4, "lamp_green")
    L.add(m, 0, -3, 23, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_pipes_wall():
    """Pipes along a wall: three bores with flanges and clamps, a gauge, a
    valve and a junction box with its cables."""
    m = V.Model(48, 7, 22)
    X, Y, Z = m._grid()
    for (z, r, c) in ((4.6, 1.5, "pipe"), (9.4, 1.0, "copper"), (17.6, 1.7, "hdeck2")):
        m.bar((-26, 0, z), (26, 0, z), r, c)
        for x in range(-20, 24, 11):
            m.cylinder((x, 0, z), r + 0.6, 1.0, "x", "steel2")
    for x in (-15, 5, 21):
        m.box(x, 1, 2, x + 1.5, 3, 21, "steel2")
        for z in (4.6, 9.4, 17.6):
            m.box(x, -2, z - 0.4, x + 1.5, 1, z + 0.4, "gunmetal")
    m.block(-8, -3, 10.8, 1, 2, 16.2, "gunmetal", 0.6)
    m.sink(-7, 0, 11.6, 15.4, -3, 0.5, "gunmetal2")
    for k, c in enumerate(("lamp_green", "lamp_amber", "dark")):
        m.box(-6.2 + k * 2, -3, 13.8, -5.2 + k * 2, -2.4, 14.6, c)
    text(m, -6, -1, 12.3, -3, "stencil", 8, 0.5)
    m.sag((-7, -1, 11), (-15, -1, 9.5), 1.6, 0.4, "dark")
    m.sag((0, -1, 11), (8, -1, 6), 1.8, 0.4, "war_red2")
    m.bar((12, 0, 10), (12, -2.4, 11), 0.5, "steel")
    m.fill((np.hypot(X - 12, Z - 11.2) < 2.0) & (np.hypot(X - 12, Z - 11.2) > 1.2) & (Y < -2) & (Y > -3), "war_red")
    m.fill((np.hypot(X - 12, Z - 11.2) < 2.0) & ((np.abs(X - 12) < 0.3) | (np.abs(Z - 11.2) < 0.3)) & (Y < -2) & (Y > -3), "war_red")
    m.cylinder((-20.5, -3, 13.4), 1.6, 1.4, "y", "stencil")
    m.bar((-20.5, 0, 9.6), (-20.5, -2, 13), 0.4, "copper")
    m.box(-20.7, -3.2, 13.4, -20.2, -2.6, 14.6, "war_red")
    m.soft = False
    return m


MODELS = {
    "vx_city_monument": build_monument,
    "vx_city_glowtree": build_glowtree,
    "vx_city_neonpost": build_neonpost,
    "vx_city_bench": build_bench,
    "vx_city_foodcart": build_foodcart,
    "vx_city_train": build_train,
    "vx_city_train_nose": lambda: build_train(True),
    "vx_city_traindoor": build_traindoor,
    "vx_city_rail": build_rail,
    "vx_lt_track": build_track,
    "vx_lt_buffer": build_buffer,
    "vx_city_railend": lambda: build_rail(True),
    "vx_city_canopy": build_canopy,
    "vx_city_departures": build_departures,
    "vx_city_fueltruck": build_fueltruck,
    "vx_city_crawler": build_crawler,
    "vx_city_vent": build_vent,
    "vx_city_barrier": build_barrier,
    "vx_city_rail_y": build_rail_y,
    "vx_city_rail_y_side": build_rail_y_side,
    "vx_city_ac": build_ac,
    "vx_city_sign_v": build_sign_v,
    "vx_city_door": build_door,
    "vx_city_stall": build_stall,
    "vx_city_pipes_wall": build_pipes_wall,
    "vx_city_fountain": build_fountain,
    "vx_city_billboard": build_billboard,
}
for _f in range(1, 4):
    MODELS["vx_city_fountain_f%d" % _f] = lambda f=_f: build_fountain(f)
for _f in range(1, 3):
    MODELS["vx_city_billboard_f%d" % _f] = lambda f=_f: build_billboard(f)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_city_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, m.g.shape, "sheet", man["w"] * (man["depth"] + 1))


if __name__ == "__main__":
    main()
