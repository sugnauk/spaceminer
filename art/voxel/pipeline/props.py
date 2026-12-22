"""Small everyday props for every on-foot place, in fine voxels (v0.224).

The first versions of these were built at the world's own voxel, 12 to 18
voxels across, and seen square on: a crate came out as a flat face with a
few coloured squares, which reads as pixel art. These are built at twice
the resolution (manifest "fine": 0.5, like guns.py and atelier.py) and made
to look solid from the on-foot camera, which sees the top and SOUTH (-y)
faces of a prop:

  * loose pieces stand a little turned, so two sides show, not one;
  * panels, doors, shelves and screens are really sunk in, and lids, rims,
    ribs, handles and feet really stick out, so they shade each other;
  * big shapes keep one clean tone. No per-voxel colour noise: speckle is
    what turned the old pieces into pixel mush.

    python3 art/voxel/pipeline/props.py [names...] [--fast]

Coordinates are fine voxels centred on the footprint: x = east, +y = north,
z = up. A person is 40 tall. orange / orange2 is the owner's livery slot.
Footprints match the old models, so placement and collisions carry over.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_lm as KL  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import leaves, model, rr_mask, slab  # noqa: E402

M = V.M
line3 = KL.line3


# ================================================================ helpers


def local(m, cx, cy, ang):
    """Column coordinates in a frame at (cx, cy) turned by ang degrees."""
    x, y, z = m._grid()
    a = math.radians(ang)
    dx, dy = x - cx, y - cy
    return dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a), z


def block(m, cx, cy, w, d, z0, z1, mat, ang=0.0, top=None, soft=1.0):
    """A turned box with its top edge bevelled off and an optional top tone."""
    u, v, z = local(m, cx, cy, ang)
    full = (np.abs(u) <= w / 2) & (np.abs(v) <= d / 2)
    m.fill(full & (z >= z0) & (z < z1 - soft), mat)
    inner = (np.abs(u) <= w / 2 - soft) & (np.abs(v) <= d / 2 - soft)
    m.fill(inner & (z >= z1 - soft) & (z < z1), top or mat)


def crate(m, cx, cy, w, d, z0, h, body, frame, ang=0.0, kind="slat", strap=None):
    """A framed crate: posts and rims stand proud of sunk side panels and lid.
    kind: "slat" planks, "case" a smooth lid with latches, "cross" a braced lid."""
    u, v, z = local(m, cx, cy, ang)
    au, av = np.abs(u), np.abs(v)
    hw, hd = w / 2, d / 2
    z1 = z0 + h
    m.fill((au <= hw - 1.2) & (av <= hd - 1.2) & (z >= z0) & (z < z1 - 1), body)
    if kind == "slat":
        seam = (np.floor(z - z0) % 4 == 3) & (z < z1 - 1)
        side = ((au > hw - 2.4) | (av > hd - 2.4)) & (au <= hw - 1.2) & (av <= hd - 1.2)
        m.fill(seam & side & (z > z0), "dark", only_solid=True)
        m.fill((np.floor(v + hd) % 5 == 0) & (au <= hw - 1.2) & (av <= hd - 1.2) & (z >= z1 - 2) & (z < z1 - 1), "dark")
    rim = (au <= hw) & (av <= hd) & ((au > hw - 2.2) | (av > hd - 2.2))
    m.fill(rim & (((z >= z0) & (z < z0 + 2)) | ((z >= z1 - 2) & (z < z1))), frame)
    m.fill((au <= hw) & (av <= hd) & (au > hw - 2.6) & (av > hd - 2.6) & (z >= z0) & (z < z1), frame)
    if kind == "cross":
        m.fill(((au < 1.6) | (av < 1.6)) & (au <= hw) & (av <= hd) & (z >= z1 - 2) & (z < z1), frame)
        m.fill((au < 1.6) & (au <= hw) & (av <= hd) & (av > hd - 1.2) & (z >= z0) & (z < z1), frame)
    if kind == "case":
        m.fill((au <= hw - 3.5) & (av <= hd - 3.5) & (z >= z1 - 1) & (z < z1), body)
        for s in (-1, 1):
            m.fill((np.abs(u - s * hw * 0.5) < 1.2) & (v < -hd + 1.2) & (v > -hd - 0.8) & (z >= z1 - 6) & (z < z1 - 2), "steel")
    if strap:
        m.fill((np.abs(u - hw * 0.35) < 1.3) & (au <= hw) & (av <= hd) & (((z >= z1 - 1) & (z < z1 + 0.9)) | (av > hd - 1.3)) & (z >= z0) & (z < z1 + 0.9), strap)


def drum(m, cx, cy, r, h, body, rib, z0=0, bung=(0.4, 0.3)):
    """An oil drum: two proud ribs, a rolled rim and a sunk lid."""
    x, y, z = m._grid()
    q = np.hypot(x - cx, y - cy)
    m.fill((q <= r - 0.8) & (z >= z0) & (z < z0 + h - 1), body)
    for k in (0, h // 3, 2 * h // 3):
        m.fill((q <= r) & (z >= z0 + k) & (z < z0 + k + 1.5), rib)
    m.fill((q <= r) & (q > r - 1.6) & (z >= z0 + h - 2) & (z < z0 + h), rib)
    m.fill((np.hypot(x - cx - r * bung[0], y - cy - r * bung[1]) < 1.3) & (z >= z0 + h - 1) & (z < z0 + h), "steel")


def tank(m, x0, x1, cy, cz, r, body, cap):
    """A bottle or tank lying along x, domed ends and two bands."""
    x, y, z = m._grid()
    q = np.hypot(y - cy, z - cz)
    end = np.maximum(np.maximum(x0 + r * 0.6 - x, x - (x1 - r * 0.6)), 0) / 0.6
    m.fill((x >= x0) & (x <= x1) & (np.hypot(q, end) <= r), body)
    for bx in (x0 + (x1 - x0) * 0.28, x0 + (x1 - x0) * 0.72):
        m.fill((np.abs(x - bx) < 1.0) & (q <= r + 0.7), cap)


def bottle(m, cx, cy, r, h, body, z0=0, band="hazard_k"):
    """A standing gas bottle: shoulder, neck, valve wheel."""
    x, y, z = m._grid()
    q = np.hypot(x - cx, y - cy)
    zs = z0 + h - r
    m.fill((q <= r) & (z >= z0) & (z < zs), body)
    m.fill((np.sqrt(q ** 2 + np.maximum(z - zs, 0) ** 2) <= r) & (z >= zs), body)
    m.fill((q <= r) & (q > r - 1) & (z >= z0 + h * 0.45) & (z < z0 + h * 0.45 + 2), band)
    m.fill((q <= 1.2) & (z >= z0 + h - 1) & (z < z0 + h + 2), "brass")
    m.fill((q <= 2.2) & (z >= z0 + h + 2) & (z < z0 + h + 3), "red")


def pipe(m, x0, x1, cy, cz, r, mat, flange, every=14):
    x, y, z = m._grid()
    q = np.hypot(y - cy, z - cz)
    m.fill((x >= x0) & (x <= x1) & (q <= r), mat)
    for fx in np.arange(x0 + 5, x1 - 2, every):
        m.fill((np.abs(x - fx) < 1.1) & (q <= r + 1.2), flange)


def sink(m, x0, x1, z0, z1, depth, mat, y=None):
    """Sink a rectangle into the south face and colour its back."""
    X, Y, Z = m._grid()
    y = -m.sy / 2 if y is None else y
    area = (X >= x0) & (X <= x1) & (Z >= z0) & (Z < z1)
    m.fill(area & (Y < y + depth), 0)
    m.fill(area & (Y >= y + depth) & (Y < y + depth + 1), mat, only_solid=True)


def screen(m, x0, x1, z0, z1, y, seed=1, glow="cyan_dim", ink="cyan"):
    """A lit display on a south face: a dim field with bright rows on it."""
    X, Y, Z = m._grid()
    face = (Y >= y) & (Y < y + 1)
    m.fill(face & (X >= x0) & (X <= x1) & (Z >= z0) & (Z < z1), glow)
    rnd = random.Random(seed)
    for k in range(int(z0) + 1, int(z1) - 1, 2):
        m.fill(face & (X >= x0 + 1) & (X <= x0 + 1 + rnd.uniform(0.35, 1.0) * (x1 - x0 - 2)) & (Z >= k) & (Z < k + 1), ink)


def anchors(m, **kw):
    """Anchor points as they were, in game units (see voxlib.Model.anchor)."""
    for k, pts in kw.items():
        m.anchors[k] = [list(p) for p in pts]
    return m


# ====================================================== loose clutter


def clut_crates():
    m = model(38, 32, 34)
    crate(m, -7, 1, 21, 18, 0, 17, "wood_warm2", "rust2", 9, "slat")
    crate(m, 11, -3, 12, 13, 0, 12, "steel2", "gunmetal", -14, "case", strap="hazard")
    crate(m, -6, 1, 15, 13, 17, 12, "olive", "olive2", -11, "case")
    crate(m, 11, 10, 10, 8, 0, 8, "ochre2", "gunmetal2", 6, "cross")
    return m


def clut_barrels():
    m = model(34, 28, 26)
    drum(m, -8, 4, 7.5, 22, "rust", "rust2")
    drum(m, 8, 5, 7, 20, "opt_yellow2", "gunmetal", bung=(-0.4, 0.2))
    drum(m, 0, -7, 6.5, 15, "atlas_green", "atlas_green2")
    block(m, 12, -8, 6, 6, 0, 5, "gunmetal", 20, top="steel2")
    return m


def clut_pipes():
    m = model(64, 15, 32)
    for x in (-26, -4, 18):
        block(m, x, 4, 4, 6, 0, 30, "gunmetal")
        block(m, x, 2, 7, 10, 0, 3, "gunmetal2")
    pipe(m, -32, 32, 1.5, 24, 4.4, "pipe", "steel2")
    pipe(m, -32, 32, -1.5, 14, 3.2, "copper", "brass", 16)
    pipe(m, -32, 32, 1.5, 6, 2.4, "steel2", "gunmetal", 18)
    x, y, z = m._grid()
    q = np.hypot(x + 12, z - 14)
    wheel = (y < -5.5) & (y >= -7)
    m.fill(wheel & (((q < 5) & (q > 3.4)) | ((q < 4) & ((np.abs(x + 12) < 0.8) | (np.abs(z - 14) < 0.8)))), "war_red")
    m.fill((q < 1.2) & (y < -4) & (y > -7.5), "steel")
    block(m, 20, -4, 7, 4, 18, 27, "gunmetal2")
    m.fill((np.abs(x - 20) < 2) & (y < -5) & (y > -7) & (z >= 21) & (z < 24), "lamp_green")
    return anchors(m, lights=[[15.0, 3.75]])


def clut_cables():
    m = model(30, 26, 14)
    x, y, z = m._grid()
    for k, (r, oz, mat) in enumerate(((9.0, 1.6, "gunmetal2"), (8.2, 4.4, "corv_navy"), (7.6, 7.0, "gunmetal2"))):
        q = np.hypot(np.hypot(x + 4 - k * 0.6, y - 1 + k * 0.5) - r, z - oz)
        m.fill(q <= 1.9, mat)
    block(m, 10, 4, 9, 9, 0, 11, "steel2", 12, top="steel")
    u, v, zz = local(m, 10, 4, 12)
    m.fill((np.abs(u) < 2.6) & (v < -3.6) & (v > -5) & (zz >= 5) & (zz < 8), "lamp_amber")
    pts = [(4, -3), (8, -7), (3, -10), (-6, -11), (-12, -8)]
    for a, b in zip(pts, pts[1:]):
        for o in (0, 1):
            line3(m, (a[0], a[1] + o, 0.5), (b[0], b[1] + o, 0.5), "rust")
            line3(m, (a[0], a[1] + o, 1.5), (b[0], b[1] + o, 1.5), "rust")
    return m


def clut_junk():
    m = model(34, 26, 20)
    crate(m, -7, 5, 14, 11, 0, 13, "steel2", "gunmetal", -8, "case")
    # an open-handled toolbox
    block(m, -8, -6, 14, 8, 0, 7, "war_red", 7, top="war_red2")
    u, v, z = local(m, -8, -6, 7)
    m.fill((np.abs(v) < 1) & (np.abs(u) < 5) & (((np.abs(u) > 3.6) & (z >= 7) & (z < 10)) | ((z >= 9) & (z < 11))), "steel")
    m.fill((np.abs(u) < 7) & (v < -3.4) & (v > -5) & (z >= 4) & (z < 5), "steel")
    tank(m, 1, 16, -8, 3.6, 3.6, "atlas_green", "brass")
    # a spare tyre leaning flat
    x, y, z = m._grid()
    q = np.hypot(x - 9, y - 5)
    m.fill(np.hypot(q - 5, (z - 2.5)) <= 2.5, "dark")
    m.fill((q < 3) & (z < 3), "steel2")
    return m


def sack(m, cx, cy, rx, ry, h, mat, tie):
    x, y, z = m._grid()
    p = np.abs((x - cx) / rx) ** 2.6 + np.abs((y - cy) / ry) ** 2.6 + np.abs((z - h * 0.42) / (h * 0.58)) ** 2.6
    m.fill(p <= 1, mat)
    m.fill((np.hypot(x - cx, y - cy) < 1.8) & (z >= h - 1) & (z < h + 2), mat)
    m.fill((np.hypot(x - cx, y - cy) < 2.2) & (z >= h - 1) & (z < h), tie)


def clut_sacks():
    m = model(34, 26, 20)
    sack(m, -9, 5, 7.5, 6, 12, "fabric_oat2", "rust2")
    sack(m, -10, -6, 7, 5.5, 10, "fabric_oat", "rust2")
    sack(m, 1, -7, 6, 5, 9, "fabric_oat2", "rust2")
    crate(m, 9, 4, 14, 12, 0, 11, "wood_warm", "wood_warm2", -10, "slat")
    x, y, z = m._grid()
    p = ((x - 9) / 6.5) ** 2 + ((y - 4) / 5) ** 2 + ((z - 11) / 5.5) ** 2
    m.fill((p <= 1) & (z >= 11), "fabric_sage")
    return m


def pot(m, r0, r1, h, body, rim):
    """A round tapering pot with a thick lip and soil."""
    x, y, z = m._grid()
    q = np.hypot(x, y)
    m.fill((q <= r0 + (r1 - r0) * z / h) & (z < h), body)
    m.fill((q <= r1 + 1) & (z >= h - 3) & (z < h), rim)
    m.fill((q <= r1 - 1.2) & (z >= h - 1), 0)
    m.fill((q <= r1 - 1.2) & (z >= h - 2) & (z < h - 1), "ter_soil")


def clut_bush():
    m = model(30, 30, 38)
    pot(m, 8, 10.5, 11, "steel2", "gunmetal")
    m.cylinder((0, 0, 9), 1.3, 10, "z", "bark")
    leaves(m, [((0, 0, 21), (11, 11, 8)), ((6, -5, 18), (7, 7, 6)), ((-6, 4, 19), (7, 7, 6)),
               ((1, 2, 29), (7.5, 7.5, 6)), ((-5, -6, 17), (6, 6, 5))], 72, holes=0.12)
    return m


def clut_grass():
    m = model(26, 26, 34)
    block(m, 0, 0, 22, 22, 0, 9, "gunmetal")
    x, y, z = m._grid()
    m.fill((np.maximum(np.abs(x), np.abs(y)) <= 12) & (z >= 7) & (z < 10), "steel2")
    m.fill((np.maximum(np.abs(x), np.abs(y)) <= 9.5) & (z >= 8), 0)
    m.fill((np.maximum(np.abs(x), np.abs(y)) <= 9.5) & (z >= 6) & (z < 8), "ter_soil")
    rnd = random.Random(81)
    for k in range(46):
        px, py = rnd.uniform(-8, 8), rnd.uniform(-8, 8)
        h = rnd.uniform(9, 23)
        a = math.atan2(py, px) + rnd.uniform(-0.6, 0.6)
        mat = rnd.choice(["leaf1", "leaf2", "leaf3", "leaf3"])
        mid = (px + math.cos(a) * h * 0.08, py + math.sin(a) * h * 0.08, 8 + h * 0.6)
        tip = (px + math.cos(a) * h * 0.3, py + math.sin(a) * h * 0.3, 8 + h)
        line3(m, (px, py, 8), mid, mat)
        line3(m, (px + 1, py, 8), (mid[0] + 1, mid[1], mid[2]), mat)
        line3(m, mid, tip, mat)
    return m


def clut_vent():
    m = model(28, 18, 26)
    block(m, 0, 2, 26, 12, 2, 22, "steel2", top="steel")
    block(m, 0, 2, 28, 14, 0, 3, "gunmetal2")
    x, y, z = m._grid()
    q = np.hypot(x + 3, z - 12)
    m.fill((q < 8) & (y < -1), 0)
    m.fill((q < 8) & (y >= -1) & (y < 0), "dark")
    a = np.arctan2(z - 12, x + 3)
    m.fill((q < 7) & (np.cos(3 * a + q * 0.25) > 0.1) & (y >= -3) & (y < -1), "bare_metal")
    m.fill((q < 9) & (q > 7.4) & (y >= -6) & (y < -3), "steel")
    m.fill((q < 2) & (y >= -4) & (y < -1), "hazard")
    m.fill((x > 7.5) & (x < 11.5) & (y >= -5) & (y < -4) & (np.floor(z) % 3 == 0) & (z > 5) & (z < 19), "dark")
    m.cylinder((8, 4, 21), 4, 5, "z", "pipe")
    m.cylinder((8, 4, 24), 4.8, 2, "z", "steel2")
    return m


def clut_canisters():
    m = model(28, 22, 28)
    block(m, 0, 4, 27, 11, 0, 3, "gunmetal2")
    for k, (x, mat, h) in enumerate(((-8.5, "war_red", 19), (0, "atlas_green", 21), (8.5, "opt_yellow", 18))):
        bottle(m, x, 3.5, 3.8, h, mat, z0=3)
    for z in (9, 17):
        block(m, 0, 8.6, 27, 2, z, z + 2, "steel2", soft=0)
        block(m, 0, 1, 27, 1.6, z, z + 1.5, "steel", soft=0) if z == 9 else None
    for x in (-13, 13):
        block(m, x, 6, 2, 7, 0, 21, "gunmetal")
    tank(m, -11, 7, -6.5, 3.5, 3.5, "war_red2", "brass")
    return m


# ====================================================== crates and cargo


def crates():
    """The hall's stack: an owner's crate, a pale one on top, a tank beside."""
    m = model(32, 28, 26)
    crate(m, -5, 1, 18, 17, 0, 14, "orange", "gunmetal", 7, "cross")
    crate(m, 10, 3, 10, 13, 0, 10, "white2", "steel2", -9, "case")
    crate(m, -5, 2, 12, 11, 14, 9, "white2", "steel2", -13, "case")
    bottle(m, 9, -8, 3.4, 13, "teal")
    x, y, z = m._grid()
    u, v, zz = local(m, 10, 3, -9)
    m.fill((np.abs(u) < 2) & (v < -5) & (v > -7) & (zz >= 4) & (zz < 6), "lamp_amber")
    return anchors(m, lights=[[5.25, 3.75]])


def cargo_box():
    """The hold's big box: corner castings, ribbed sides, a sunk hatch."""
    m = model(29, 29, 24)
    crate(m, 0, 0, 28, 28, 0, 21, "orange", "gunmetal", 0, "plain")
    x, y, z = m._grid()
    ax, ay = np.abs(x), np.abs(y)
    m.fill((np.floor(x) % 5 == 0) & (ax < 11) & (y > -13.8) & (y < -12.6) & (z > 2) & (z < 19), "orange2")
    m.fill((np.floor(y) % 5 == 0) & (ay < 11) & (ax < 13.8) & (ax > 12.6) & (z > 2) & (z < 19), "orange2")
    m.fill((ax < 5) & (y < -12.6) & (y > -14) & (z > 7) & (z < 14), "steel2")
    m.fill((ax < 3) & (y < -13) & (y > -14.4) & (z > 9) & (z < 11), "white")
    m.fill((np.maximum(ax, ay) < 7) & (z >= 20) & (z < 22), "steel2")
    m.fill((np.maximum(ax, ay) < 5) & (z >= 21) & (z < 22), 0)
    m.fill((ay < 0.9) & (ax < 5) & (z >= 21) & (z < 22), "steel")
    m.fill((ax > 10) & (ay > 10) & (ax < 14.2) & (ay < 14.2) & (z >= 20) & (z < 22), "steel2")
    return m


def cargo_box_small():
    m = model(21, 21, 17)
    crate(m, 0, 0, 20, 20, 0, 15, "white2", "steel2", 0, "case")
    x, y, z = m._grid()
    m.fill((np.abs(x) < 9.4) & (y < -8.4) & (y > -9.4) & (z > 5) & (z < 8), "orange")
    m.fill((np.abs(x) < 3) & (np.abs(y) < 1) & (z >= 15) & (z < 16.5), "gunmetal")
    return m


def stow(w, d, h):
    """Loader crates (1x1, 1x2, 2x2 cells): owner's paint in a dark frame,
    a carry bar across the lid."""
    m = model(w, d, h + 2)
    crate(m, 0, 0, w - 0.5, d - 0.5, 0, h, "orange", "gunmetal", 0, "plain")
    x, y, z = m._grid()
    hd = d / 2
    m.fill((np.abs(x) < 1.8) & (np.abs(y) < hd - 1) & (z >= h - 1) & (z < h + 1), "steel2")
    if w > 20:
        m.fill((np.abs(y) < 1.8) & (np.abs(x) < w / 2 - 1) & (z >= h - 1) & (z < h + 1), "steel2")
    for s in ((-1, 1) if w > 20 else (0,)):
        c = s * w * 0.24
        m.fill((np.abs(x - c) < 2.6) & (y < -hd + 2.4) & (y > -hd + 0.3) & (z >= h * 0.4) & (z < h * 0.4 + 4), "orange2")
        m.fill((np.abs(x - c) < 2) & (y < -hd + 1.3) & (z >= h * 0.4 + 1) & (z < h * 0.4 + 2.5), "steel")
    return m


def fuel_cart():
    m = model(34, 24, 22)
    x, y, z = m._grid()
    for wx in (-10, 10):
        for wy in (-8, 8):
            q = np.hypot(x - wx, z - 4)
            m.fill((q <= 4) & (np.abs(y - wy) < 2.2), "dark")
            m.fill((q <= 1.8) & (np.abs(y - wy) < 2.6), "steel")
    block(m, 0, 0, 32, 15, 4, 8, "orange2", top="orange")
    tank(m, -15, 4, 0, 13.5, 6, "white", "steel2")
    m.cylinder((-6, 0, 18), 2, 3, "z", "orange")
    block(m, 10, 1, 9, 11, 8, 17, "gunmetal", top="steel2")
    m.fill((np.abs(x - 10) < 3) & (y < -4) & (y > -6) & (z >= 11) & (z < 15), "lamp_amber")
    q = np.hypot(np.hypot(x - 10, z - 12) - 3.4, y + 6.5)
    m.fill(q <= 1.1, "war_red")
    for hy in (-4, 4):
        line3(m, (15, hy, 8), (16, hy, 18), "steel2")
    block(m, 15.5, 0, 2, 10, 17, 19, "dark", soft=0)
    return anchors(m, lights=[[-9.75, 5.25]])


def loot_crate(rare):
    """A locked strongbox: rounded lid, corner armour, a glowing seam."""
    m = model(30, 22, 22)
    x, y, z = m._grid()
    base = rr_mask(m, -14, -9, 14, 9, 2)
    slab(m, base, 1, 11, "gunmetal")
    lid = "corv_navy" if rare else "steel2"
    for k in range(6):
        inset = (0, 0, 0.6, 1.6, 3.0, 5.0)[k]
        slab(m, rr_mask(m, -14 + inset * 0.4, -9 + inset, 14 - inset * 0.4, 9 - inset, 2), 12 + k, 13 + k, lid)
    slab(m, rr_mask(m, -13, -8, 13, 8, 2), 11, 12, "corv_gold" if rare else "cyan")
    trim = "gold" if rare else "bare_metal"
    m.fill((np.abs(np.abs(x) - 9) < 1.4) & (np.abs(y) <= 9.6) & (m.g != 0) & (z != 11.5), trim)
    m.fill((np.abs(x) > 11) & (np.abs(y) > 6) & (z < 4) & (z >= 0) & (np.abs(x) < 15) & (np.abs(y) < 10), trim)
    m.fill((np.abs(x) < 3) & (y < -8) & (y > -10.4) & (z >= 8) & (z < 15), trim)
    m.fill((np.abs(x) < 1.6) & (y < -9.4) & (y > -11) & (z >= 10) & (z < 13), "lamp_amber" if rare else "cyan")
    return m


def cover_cases():
    m = model(42, 30, 36)
    crate(m, -9, 0, 21, 22, 0, 24, "olive", "olive2", 4, "case")
    crate(m, 11, 1, 18, 20, 0, 31, "steel2", "gunmetal", -5, "case")
    u, v, z = local(m, 11, 1, -5)
    m.fill((np.abs(u) < 6) & (v < -8.6) & (v > -10) & (z >= 14) & (z < 16), "lamp_amber")
    u, v, z = local(m, -9, 0, 4)
    m.fill((np.abs(u) < 5) & (v < -9.6) & (v > -10.6) & (z >= 8) & (z < 13), "stencil")
    return m


def cover_barricade():
    """A moulded barrier: wide foot, leaning faces, a striped top rail."""
    m = model(50, 17, 29)
    x, y, z = m._grid()
    half = np.where(z < 5, 7.5, np.where(z < 12, 7.5 - (z - 5) * 0.45, 4.2))
    m.fill((np.abs(x) <= 24) & (np.abs(y) <= half) & (z < 24), "steel2")
    for c in (-12, 12):
        m.fill((np.abs(x - c) < 8.5) & (y < -3) & (y > -5) & (z >= 12) & (z < 20), 0)
        m.fill((np.abs(x - c) < 8.5) & (y >= -3) & (y < -2) & (z >= 12) & (z < 20), "gunmetal")
    m.fill((np.abs(np.abs(x) - 23) < 1.8) & (np.abs(y) <= half + 0.8) & (z < 25), "gunmetal2")
    m.fill((np.abs(x) <= 24.5) & (np.abs(y) <= 5) & (z >= 23) & (z < 28), "hazard")
    m.fill((np.floor((x + z + y * 0.5) / 4) % 2 == 0) & (m.g == M["hazard"]), "hazard_k")
    for c in (-12, 12):
        m.fill((np.abs(x - c) < 3.5) & (np.abs(y) < 9) & (z < 3), 0)
    return m


# ====================================================== furniture


def plant():
    m = model(20, 20, 30)
    pot(m, 5, 7, 11, "white2", "white")
    x, y, z = m._grid()
    m.fill((np.hypot(x, y) <= 7) & (z >= 3) & (z < 5) & (m.g != 0), "orange")
    rnd = random.Random(5)
    for k in range(13):
        a = k * 2.4
        r = 4.5 + 4.5 * ((k * 7) % 5) / 4
        h = 27 - r * 1.1 + rnd.uniform(-1, 1)
        ex, ey = math.cos(a) * r, math.sin(a) * r
        line3(m, (0, 0, 9), (ex * 0.6, ey * 0.6, h - 2), "leaf2")
        m.ellipsoid((ex * 0.85, ey * 0.85, h - 1.5), (3.2, 3.2, 1.6), ("leaf1", "leaf3", "leaf2")[k % 3])
    return m


def bench():
    m = model(30, 15, 13)
    for x in (-10, 10):
        block(m, x, 0, 3, 11, 0, 8, "gunmetal")
        block(m, x, 0, 5, 13, 0, 2, "gunmetal2")
    for k, y in enumerate((-5.2, -1.7, 1.8, 5.3)):
        block(m, 0, y, 29, 2.8, 8, 11, "orange" if k in (0, 3) else "white2")
    for x in (-14, 14):
        block(m, x, 0, 2, 13, 7, 12, "steel2")
    return anchors(m, seat=[[-4.5, 1.5], [4.5, 1.5]])


def slope_screen(m, x0, x1, y0, y1, z0, z1, case, seed):
    """A console head whose top slopes down toward you, its screen sunk in."""
    x, y, z = m._grid()
    top = z0 + (z1 - z0) * np.clip((y - y0) / (y1 - y0), 0, 1)
    inside = (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1)
    m.fill(inside & (z >= z0 - 3) & (z < top + 1.5), case)
    scr = inside & (x >= x0 + 1.6) & (x <= x1 - 1.6) & (y >= y0 + 1.4) & (y <= y1 - 1.4)
    m.fill(scr & (z >= top + 0.5), 0)
    m.fill(scr & (z >= top - 1.5) & (z < top + 0.5), "cyan_dim")
    rnd = random.Random(seed)
    for k in range(int(y0) + 3, int(y1) - 1, 2):
        w = x0 + 2.6 + rnd.uniform(0.4, 1.0) * (x1 - x0 - 5.2)
        m.fill(scr & (np.abs(y - k) < 0.6) & (x <= w) & (x > x0 + 2.4) & (z >= top - 1.5) & (z < top + 0.5), "cyan")


def terminal():
    m = model(16, 15, 28)
    block(m, 0, 0, 12, 12, 0, 3, "gunmetal", top="orange")
    block(m, 0, 1.5, 6, 5, 3, 15, "steel2")
    x, y, z = m._grid()
    m.fill((np.abs(x) < 1.6) & (y < -0.5) & (y > -1.6) & (z >= 5) & (z < 13), "orange")
    slope_screen(m, -7, 7, -6, 6, 15, 24, "gunmetal", 3)
    block(m, 0, 6, 14, 2.4, 14, 27, "gunmetal2", top="orange")
    return anchors(m, lights=[[0.75, 2.25]], use=[[0.0, 7.5]])


def kiosk_brand():
    m = model(20, 14, 34)
    block(m, 0, 0, 17, 12, 0, 4, "gunmetal", top="orange")
    block(m, 0, 2, 11, 6, 4, 31, "gunmetal2")
    x, y, z = m._grid()
    for s in (-1, 1):
        block(m, s * 6, 1, 2, 8, 4, 32, "orange")
    screen(m, -4, 4, 11, 26, -2, 9)
    block(m, 0, 0.5, 15, 9, 29, 33, "white", top="white2")
    m.fill((np.abs(x) < 4) & (y < -3.4) & (y > -5) & (z >= 30) & (z < 32), "lamp_white")
    slope_screen(m, -6, 6, -6, -1, 8, 11, "steel2", 4)
    return anchors(m, lights=[[0.75, 0.75], [-0.75, 3.75]])


def table():
    m = model(30, 21, 18)
    x, y, z = m._grid()
    q = np.hypot(x, y)
    m.fill((q <= 6) & (z < 2), "gunmetal2")
    m.fill((q <= 2) & (z < 13), "steel2")
    m.fill((q <= 9.6) & (z >= 12) & (z < 14), "steel2")
    m.fill((q <= 8.8) & (z >= 14) & (z < 15), "white2")
    # a cup and a tablet left on it
    m.fill((np.hypot(x - 3, y - 2) <= 1.7) & (z >= 15) & (z < 18), "orange")
    m.fill((np.hypot(x - 3, y - 2) <= 0.8) & (z >= 17), "bark2")
    u, v, zz = local(m, -3, -1, 20)
    m.fill((np.abs(u) < 2.6) & (np.abs(v) < 1.8) & (zz >= 15) & (zz < 16), "cyan_dim")
    for s in (-1, 1):
        qs = np.hypot(x - s * 11.5, y)
        m.fill((qs <= 2.4) & (z < 1), "gunmetal2")
        m.fill((qs <= 1.1) & (z < 7), "steel2")
        m.fill((qs <= 3.4) & (z >= 7) & (z < 9), "orange")
    return anchors(m, seats=[[-8.25, 0.0], [8.25, 0.0]], lights=[[0.75, -0.75]])


def rack():
    """Open shelving you can see through, boxes and tins on each shelf."""
    m = model(34, 14, 34)
    for x in (-15.5, 15.5):
        for y in (-5, 5):
            block(m, x, y, 2.4, 2.4, 0, 33, "gunmetal", soft=0)
    rnd = random.Random(17)
    mats = ("orange", "white2", "teal2", "ochre", "steel2", "olive", "war_red2")
    for s, z0 in enumerate((2, 13, 24)):
        block(m, 0, 0, 32, 12, z0, z0 + 2, "steel2", soft=0)
        block(m, 0, -6, 32, 1.4, z0, z0 + 2, "hazard" if s == 2 else "orange", soft=0)
        x = -13.0
        k = rnd.randrange(7)
        while x < 10:
            w = rnd.choice((5, 6, 8))
            h = rnd.uniform(4, 7.5)
            k += 1
            if rnd.random() < 0.3:
                drum(m, x + 2.6, 0, 2.6, int(h) + 1, mats[k % 7], "steel", z0=z0 + 2)
                w = 5
            else:
                block(m, x + w / 2, rnd.uniform(-1, 1), w - 0.6, 7, z0 + 2, z0 + 2 + int(h), mats[k % 7], rnd.uniform(-8, 8), top="stencil" if k % 4 == 0 else None)
            x += w + 0.8
    return anchors(m, lights=[[-5.25, 3.75], [3.75, 3.75], [-6.75, 3.75], [5.25, 3.75], [-0.75, 3.75]])


def locker():
    m = model(30, 18, 46)
    x, y, z = m._grid()
    block(m, 0, 1, 28, 15, 3, 44, "steel2", top="steel")
    block(m, 0, 1, 26, 13, 0, 3, "dark", soft=0)
    block(m, 0, 0.5, 30, 17, 41, 45, "gunmetal", top="gunmetal")
    for s in (-1, 1):
        c = s * 6.8
        block(m, c, -7, 12, 2.4, 5, 40, "bare_metal", soft=0)
        for k in range(3):
            m.fill((np.abs(x - c) < 3.6) & (y < -7.1) & (z >= 35 - k * 3) & (z < 36 - k * 3), "dark")
        m.fill((np.abs(x - s * 2.6) < 0.9) & (y < -7.8) & (y > -9) & (z >= 19) & (z < 25), "dark")
        m.fill((np.abs(x - c) < 6) & (y < -7.1) & (y > -8.3) & (z >= 8) & (z < 11), "orange")
    m.fill((np.abs(x + 3) < 0.9) & (y < -7.8) & (y > -9) & (z >= 27) & (z < 29), "lamp_green")
    return anchors(m, lights=[[-2.25, 5.25]])


def vending():
    m = model(27, 19, 47)
    x, y, z = m._grid()
    slab(m, rr_mask(m, -12.5, -7, 12.5, 8.5, 2), 2, 43, "orange")
    slab(m, rr_mask(m, -11.5, -6, 11.5, 7.5, 1), 0, 2, "dark")
    slab(m, rr_mask(m, -13, -8, 13, 9, 2), 41, 46, "orange2")
    m.fill((np.abs(x) < 9) & (y < -7) & (y > -9) & (z >= 42) & (z < 45), "lamp_white")
    # the window: sunk deep, lit from above, rows of tins and packets
    win = (x > -10.5) & (x < 5.5) & (z >= 14) & (z < 39)
    m.fill(win & (y < 0), 0)
    m.fill(win & (y >= 0) & (y < 1), "gunmetal2")
    m.fill((x > -10.5) & (x < 5.5) & (y < 0) & (y > -6) & (z >= 38) & (z < 39), "window")
    mats = ("war_red", "teal", "opt_yellow", "helix_white", "blue", "atlas_green", "ochre")
    for r, z0 in enumerate((14, 20, 26, 32)):
        m.fill((x > -10.5) & (x < 5.5) & (y < 0) & (y > -6) & (z >= z0) & (z < z0 + 1), "steel")
        for k in range(4):
            cx = -8.4 + k * 4
            q = np.hypot(x - cx, y + 3.5) if (r + k) % 2 else np.maximum(np.abs(x - cx), np.abs(y + 3.5))
            m.fill((q <= 1.5) & (z >= z0 + 1) & (z < z0 + 4.5), mats[(r * 3 + k) % 7])
    # keypad column and the drop flap
    m.fill((x > 7) & (x < 11.4) & (y < -6.6) & (y > -8.4) & (z >= 18) & (z < 36), "gunmetal")
    m.fill((x > 7.8) & (x < 10.8) & (y < -7.6) & (y > -9) & (z >= 31) & (z < 34), "cyan")
    m.fill((x > 7.8) & (x < 10.8) & (y < -7.6) & (y > -9) & (z >= 21) & (z < 28) & (np.floor(z) % 2 == 0), "white")
    m.fill((x > -9) & (x < 5) & (y < -3) & (z >= 5) & (z < 11), 0)
    m.fill((x > -9) & (x < 5) & (y >= -3) & (y < -2) & (z >= 5) & (z < 11), "dark")
    m.fill((x > -9) & (x < 5) & (y > -8) & (y < -6.5) & (z >= 9.9) & (z < 12), "steel")
    return anchors(m, lights=[[0.75, 3.75], [-0.75, 3.75]])


def arcade():
    """An upright cabinet: side panels proud of a leaning screen, a control
    deck that sticks out with a stick and buttons, a lit marquee."""
    m = model(23, 22, 47)
    x, y, z = m._grid()
    ax = np.abs(x)
    front = np.where(z < 17, -5, np.where(z < 21, -9, np.where(z < 36, -5 + (z - 21) * 0.4, -7)))
    body = (y >= front) & (y <= 9)
    m.fill((ax <= 9.5) & body & (z < 45), "gunmetal2")
    m.fill((ax > 8.4) & (ax <= 10.8) & (y >= front - 1.4) & (y <= 9.6) & (z < 46), "umbra_violet")
    scr = (ax < 7.4) & (z >= 23) & (z < 35) & (y >= front) & (y < front + 1.6)
    m.fill(scr, "corv_navy2")
    rnd = random.Random(4)
    for k in range(9):
        cx, cz = rnd.uniform(-6, 6), rnd.uniform(25, 34)
        m.fill(scr & (np.abs(x - cx) < 1.1) & (np.abs(z - cz) < 1.1), rnd.choice(["cyan", "lamp_red", "lamp_amber", "lamp_green"]))
    m.fill(scr & (np.abs(x) < 1.6) & (z < 25), "lamp_white")
    m.fill((ax < 8.4) & (y < -6) & (y > -8.4) & (z >= 38) & (z < 43), "umbra_seam")
    m.fill((np.hypot(x + 4, y + 7) < 0.9) & (z >= 21) & (z < 24), "steel")
    m.fill((np.hypot(x + 4, y + 7) < 1.6) & (z >= 24) & (z < 26), "war_red")
    for k, mat in enumerate(("lamp_amber", "lamp_green", "cyan")):
        m.fill((np.hypot(x - 1 - k * 2.6, y + 7) < 1.0) & (z >= 21) & (z < 22), mat)
    m.fill((ax < 3) & (y < -3.6) & (z >= 7) & (z < 12), 0)
    m.fill((ax < 3) & (y >= -3.6) & (y < -2.6) & (z >= 7) & (z < 12), "steel2")
    return anchors(m, lights=[[0.75, 2.25], [-0.75, 2.25]])


# ====================================================== second batch: consoles, seats, helpers


def bay_console():
    m = model(18, 18, 36)
    block(m, 0, 0, 14, 13, 0, 3, "gunmetal2")
    block(m, 0, 2, 6, 5, 3, 21, "steel2")
    slope_screen(m, -8, 8, -7, 6, 20, 28, "orange", 11)
    block(m, 0, 6.5, 16, 2.4, 18, 32, "gunmetal2", top="orange")
    return anchors(m, lights=[[0.75, 2.25]], use=[[0.0, 9.0]])


def hangar_terminal():
    """The wide berth terminal: a sloped desk under a tall display."""
    m = model(30, 19, 50)
    x, y, z = m._grid()
    block(m, 0, 1, 27, 15, 0, 3, "gunmetal2")
    block(m, 0, 2, 23, 12, 3, 17, "gunmetal", soft=0)
    for s in (-1, 1):
        m.fill((np.abs(x - s * 6) < 4.4) & (y < -3) & (z >= 5) & (z < 14), 0)
        m.fill((np.abs(x - s * 6) < 4.4) & (y >= -3) & (y < -2) & (z >= 5) & (z < 14), "steel2")
    slope_screen(m, -13, 13, -8, 2, 17, 22, "orange", 12)
    block(m, 0, 5, 26, 5, 20, 47, "gunmetal2")
    screen(m, -11, 11, 26, 43, 2, 13)
    m.fill((np.abs(x) < 11.6) & (y >= 1) & (y < 3) & (((z >= 25) & (z < 26)) | ((z >= 43) & (z < 44))), "steel2")
    block(m, 0, 4, 28, 8, 45, 49, "orange", top="orange2")
    m.fill((np.abs(x) < 2) & (y < 0.4) & (y > -1) & (z >= 46) & (z < 48), "lamp_amber")
    return anchors(m, lights=[[0.75, -1.5], [0.75, 3.75]], use=[[0.0, 12.0]])


def locker_tiny():
    m = model(22, 16, 34)
    x, y, z = m._grid()
    block(m, 0, 1, 18, 11, 0, 2, "dark", soft=0)
    block(m, 0, 1, 20, 13, 2, 30, "steel2")
    block(m, 0, 0.5, 21, 14.5, 29, 32, "gunmetal")
    block(m, 0, -6, 16, 2, 4, 27, "bare_metal", soft=0)
    for k in range(3):
        m.fill((np.abs(x) < 4.6) & (y < -5.8) & (z >= 23 - k * 3) & (z < 24 - k * 3), "dark")
    m.fill((np.abs(x) < 8) & (y < -5.8) & (z >= 6) & (z < 9), "orange")
    m.fill((np.abs(x - 5.5) < 0.9) & (y < -6.4) & (z >= 11) & (z < 16), "dark")
    m.fill((np.abs(x + 5.5) < 0.9) & (y < -6.4) & (z >= 13) & (z < 15), "lamp_green")
    return anchors(m, lights=[[-3.75, 4.5]])


def med_station():
    """A wall-side first aid point: sunk cabinet, a red cross, a counter."""
    m = model(34, 17, 46)
    x, y, z = m._grid()
    block(m, 0, 1, 31, 13, 2, 15, "helix_white2", top="helix_white")
    block(m, 0, 1, 28, 11, 0, 2, "dark", soft=0)
    for c in (-10, 0, 10):
        m.fill((np.abs(x - c) < 4.4) & (y < -4.6) & (z >= 4) & (z < 12), "helix_white")
        m.fill((np.abs(x - c) < 4.6) & (y < -4.4) & (z >= 8) & (z < 9), "steel2")
    block(m, 0, 5.5, 33, 5, 14, 44, "helix_white", top="helix_white2")
    m.fill((x > -14) & (x < 2) & (y < 6) & (z >= 22) & (z < 40), 0)
    m.fill((x > -14) & (x < 2) & (y >= 6) & (y < 7) & (z >= 22) & (z < 40), "teal2")
    for z0 in (22, 31):
        m.fill((x > -14) & (x < 2) & (y > 3) & (y < 6) & (z >= z0) & (z < z0 + 1), "steel")
        for k, mat in enumerate(("war_red", "white", "teal", "opt_yellow")):
            m.fill((np.hypot(x + 12 - k * 4, y - 4.5) < 1.5) & (z >= z0 + 1) & (z < z0 + 5 + k % 2), mat)
    dx, dz = np.abs(x - 9), np.abs(z - 33)
    m.fill((((dx < 1.6) & (dz < 5)) | ((dx < 5) & (dz < 1.6))) & (y < 3.4) & (y > 2), "lamp_red")
    screen(m, 5, 13, 19, 25, 2, 14)
    return anchors(m, lights=[[0.75, 2.25]])


def loader_bot():
    """The little cargo loader (faces +x): tracks, a rounded body, two forks."""
    m = model(32, 25, 25)
    x, y, z = m._grid()
    for s in (-1, 1):
        p = np.hypot(np.maximum(np.abs(x + 3) - 7, 0), z - 3.5)
        m.fill((p <= 3.6) & (np.abs(y - s * 9) < 2.6), "dark")
        for wx in (-10, -3, 4):
            m.fill((np.hypot(x - wx, z - 3.5) < 1.8) & (np.abs(y - s * 9) < 3), "steel")
    for k in range(13):
        inset = max(0, k - 9) * 0.9
        slab(m, rr_mask(m, -13 + inset, -7.5 + inset, 6 - inset, 7.5 - inset, 3), 5 + k, 6 + k, "orange" if k > 2 else "gunmetal")
    m.fill((x > 4.4) & (x < 7.4) & (np.abs(y) < 5.5) & (z >= 9) & (z < 15), "dark")
    for s in (-1, 1):
        m.fill((x > 5) & (x < 8) & (np.abs(y - s * 2.8) < 1.3) & (z >= 10.5) & (z < 13.5), "cyan")
        m.fill((x > 5) & (x < 15.5) & (np.abs(y - s * 5) < 1.5) & (z >= 1) & (z < 3), "steel")
        m.fill((x > 5) & (x < 7) & (np.abs(y - s * 5) < 1.5) & (z >= 1) & (z < 9), "steel2")
    m.fill((x > -10) & (x < -3) & (np.abs(y) < 4.5) & (z >= 17) & (z < 19), "gunmetal")
    line3(m, (-11, 4, 16), (-11, 4, 23), "steel2")
    m.fill((np.hypot(x + 11, y - 4) < 1.6) & (z >= 22) & (z < 24), "lamp_amber")
    return anchors(m, lights=[[9.75, 2.25], [9.75, -2.25], [-8.25, -0.75]])


def seat_post(m, r_foot, h):
    x, y, z = m._grid()
    q = np.hypot(x, y)
    m.fill((q <= r_foot) & (z < 2), "gunmetal2")
    m.fill((q <= r_foot - 1.4) & (z >= 2) & (z < 3), "gunmetal")
    m.fill((q <= 1.5) & (z < h), "steel")


def stool():
    m = model(18, 18, 24)
    seat_post(m, 6, 18)
    x, y, z = m._grid()
    q = np.hypot(x, y)
    m.fill((np.abs(q - 4.6) < 0.9) & (z >= 7) & (z < 8.5), "steel2")
    m.fill((q <= 6.4) & (z >= 17) & (z < 18), "steel2")
    m.fill((q <= 7.2) & (z >= 18) & (z < 21), "war_red")
    m.fill((q <= 6.0) & (z >= 21) & (z < 22), "war_red")
    return m


def table_round():
    m = model(26, 26, 24)
    seat_post(m, 8, 16)
    x, y, z = m._grid()
    q = np.hypot(x, y)
    m.fill((q <= 11.6) & (z >= 15) & (z < 17), "steel2")
    m.fill((q <= 11) & (z >= 17) & (z < 18), "white2")
    # a drink, a plate and a small lamp
    m.fill((np.hypot(x - 5, y + 3) <= 1.8) & (z >= 18) & (z < 22), "orange")
    m.fill((np.hypot(x + 4.5, y + 4) <= 3) & (z >= 18) & (z < 19), "helix_white")
    m.fill((np.hypot(x + 4.5, y + 4) <= 1.5) & (z >= 19) & (z < 20.5), "ochre")
    m.fill((np.hypot(x, y - 4) <= 1.8) & (z >= 18) & (z < 19), "gunmetal")
    m.fill((np.hypot(x, y - 4) <= 1.3) & (z >= 19) & (z < 23), "lamp_amber")
    return anchors(m, lights=[[0.75, -0.75]])


def chair_cafe():
    m = model(22, 22, 26)
    x, y, z = m._grid()
    for sx in (-1, 1):
        for sy in (-1, 1):
            line3(m, (sx * 7.5, sy * 7, 0), (sx * 5.5, sy * 5, 11), "steel2")
            line3(m, (sx * 7.5 - sx, sy * 7, 0), (sx * 5.5 - sx, sy * 5, 11), "steel2")
    slab(m, rr_mask(m, -8, -8, 8, 7, 3), 11, 13, "orange2")
    slab(m, rr_mask(m, -7, -7, 7, 6, 3), 13, 14, "orange")
    back = np.hypot(x, (y + 6) * 1.0)
    m.fill((np.abs(back - 13) < 1.3) & (y > 3.5) & (np.abs(x) < 8.5) & (z >= 12) & (z < 25), "orange")
    m.fill((np.abs(back - 13) < 1.6) & (y > 3) & (np.abs(x) < 4.5) & (z >= 16) & (z < 19), 0)
    return m


def succulents():
    """A long trough of fat little desert plants."""
    m = model(34, 21, 18)
    block(m, 0, 0, 32, 18, 0, 8, "white2")
    x, y, z = m._grid()
    m.fill((np.abs(x) < 14.5) & (np.abs(y) < 7.5) & (z >= 6), 0)
    m.fill((np.abs(x) < 14.5) & (np.abs(y) < 7.5) & (z >= 5) & (z < 6), "ter_sand")
    m.fill((np.abs(x) < 16.2) & (np.abs(y) < 9.2) & (z >= 2) & (z < 3.5) & (m.g != 0), "orange")
    for k, (cx, cy, r, mat) in enumerate(((-9, -2, 5, "teal"), (0.5, 2.5, 4.4, "leaf3"), (9.5, -1.5, 5, "fabric_sage"))):
        for ring, (rr, h) in enumerate(((r, 8), (r * 0.62, 10), (r * 0.25, 12))):
            for i in range(7 - ring * 2):
                a = i * math.tau / (7 - ring * 2) + ring * 0.5
                m.ellipsoid((cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.9, h), (1.9, 1.9, 2.2), mat)
        m.fill((np.hypot(x - cx, y - cy) < 1.2) & (z >= 12) & (z < 14), ("war_red", "opt_yellow", "umbra_seam")[k])
    m.ellipsoid((-2, -4.5, 8), (2.4, 2.2, 4), "leaf2")
    m.ellipsoid((13, 4, 8), (2, 2, 5), "leaf2")
    return m


MODELS = {
    "vx_int_clut_crates": clut_crates,
    "vx_int_clut_barrels": clut_barrels,
    "vx_int_clut_pipes": clut_pipes,
    "vx_int_clut_cables": clut_cables,
    "vx_int_clut_junk": clut_junk,
    "vx_int_clut_sacks": clut_sacks,
    "vx_int_clut_bush": clut_bush,
    "vx_int_clut_grass": clut_grass,
    "vx_int_clut_vent": clut_vent,
    "vx_int_clut_canisters": clut_canisters,
    "vx_int_crates": crates,
    "vx_int_cargo_box": cargo_box,
    "vx_int_cargo_box_small": cargo_box_small,
    "vx_int_crate_1x1": lambda: stow(16, 16, 15),
    "vx_int_crate_1x2": lambda: stow(16, 32, 15),
    "vx_int_crate_2x2": lambda: stow(32, 32, 21),
    "vx_int_fuel_cart": fuel_cart,
    "vx_int_loot_crate": lambda: loot_crate(False),
    "vx_int_loot_crate_rare": lambda: loot_crate(True),
    "vx_int_cover_cases": cover_cases,
    "vx_int_cover_barricade": cover_barricade,
    "vx_int_plant": plant,
    "vx_int_bench": bench,
    "vx_int_terminal": terminal,
    "vx_int_kiosk_brand": kiosk_brand,
    "vx_int_table": table,
    "vx_int_rack": rack,
    "vx_int_locker": locker,
    "vx_int_vending": vending,
    "vx_int_arcade": arcade,
    "vx_int_bay_console": bay_console,
    "vx_int_hangar_terminal": hangar_terminal,
    "vx_int_locker_tiny": locker_tiny,
    "vx_int_med_station": med_station,
    "vx_int_loader_bot": loader_bot,
    "vx_decor_stool": stool,
    "vx_decor_table_round": table_round,
    "vx_decor_chair_cafe": chair_cafe,
    "vx_decor_succulents": succulents,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_int_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        if n not in MODELS:
            sys.exit("unknown model %s (choose from %s)" % (n, ", ".join(MODELS)))
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
