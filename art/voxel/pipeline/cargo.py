"""Galaxy at Large: CARGO kit, in fine voxels (0.5, like props.py). Every crate
that is moved about, and the machines that move it. Drawn by
godot/src/art/cargo_fx.gd.

Run from the repo root:
    python3 art/voxel/pipeline/cargo.py [names or name starts...] [--fast]

x = east (or forward, for machines), +y = north, z = up; the camera sees top
faces and SOUTH (-y) faces. A floor tile is 32 fine voxels.

A crate shows what is in it, by kind:
  crate  goods: a ribbed container with a barred door and a sunk lid
  ore    an open hopper with the ore heaped in it ("vein": the ore's colour)
  black  contraband: an unmarked black case under straps
"orange" is the livery slot (goods blue, contraband magenta, else orange).

vx_cb_<kind>_1x1 / 1x2 / 2x2    crates on the base cargo bay's floor grid
vx_int_ore|black_1x1 / 1x2 / 2x2  ore and contraband crates in a ship's hold (half the size;
                                the hold's other crates are in props.py)
vx_cs_<kind>_0..7               a crate loose in space, an eighth of a turn
                                about its long axis each: it really tumbles
vx_cargo_pod, _1..3             the pods clamped to your hull; the numbered
                                ones have the lid sliding open
vx_drone_loader_0..3            the loader drone, its jaws closing
vx_cs_jet_0..2                  its thruster flame
vx_cs_ring                      the clamp field that closes round a crate
vx_cs_tag                       the marker over a tagged crate
vx_cb_drone_<open|shut>_0..3    the bay's cargo drone: claws, rotors turning
vx_int_loader_bot_<lift><step>  the loader robot: forks at 4 heights, tracks
                                at 2 steps (vx_int_loader_bot: at rest)
vx_cb_puff_0..6                 dust thrown out when a crate is set down
vx_cb_console                   the cargo control console
vx_cb_floor_cell                a grid cell of the bay floor
icons                           the crates from straight above, for the cargo
                                screens (godot/assets/ui/cargo/<kind>_<size>.png
                                and _tint.png, the part in the goods' colour)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import interior as I  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import model, rr_mask, slab  # noqa: E402
from props import anchors  # noqa: E402
from wreckage import fbm, points  # noqa: E402

M = V.M
line3 = KL.line3
KINDS = ("crate", "ore", "black")
SPECIAL = ("hot", "live", "core")       # special loads: unstable ore, live animals, reactor cores


# ================================================================ crates


def wear(m, seed, livery=("orange", "orange2")):
    """Used, not dirty: patches rubbed darker, chips along the edges, grime
    creeping up from the floor. Whole patches, never single speckles."""
    p = points(m)
    rub = fbm(p / 7.0 + 20, seed, 2)
    solid = m.g != 0
    paint = np.isin(m.g, [M[k] for k in livery])
    top = solid & (np.roll(m.g, -1, axis=2) == 0)
    m.g[paint & (rub > 0.66)] = M[livery[1]]
    edge = paint & top & (fbm(p / 3.0 + 50, seed + 1, 2) > 0.72)
    m.g[edge] = M["bare_metal"]
    foot = paint & (p[..., 2] < 2 + 7 * fbm(p / 6.0 + 9, seed + 2, 2) - 1.5)
    m.g[foot] = M["grime"]


def special(kind, w, d, h, m=None, z0=0.0, seed=1):
    """The three loads that need looking after (careers/special_cargo.gd), on the
    footprint of a crate: hot (a caged heap of glowing ore), live (a slatted pen
    with straw and small beasts in it), core (a cask with lit reactor rods)."""
    own = m is None
    if own:
        m = model(w + 1, d + 1, h + 3)
    x, y, z = m._grid()
    p = points(m)
    hw, hd, z1 = w / 2.0, d / 2.0, z0 + h
    ax, ay = np.abs(x), np.abs(y)
    big = min(w, d) > 20
    post = 3.0 if big else 2.0
    foot = (ax <= hw) & (ay <= hd)
    up = (z >= z0) & (z < z1)
    corner = foot & (ax > hw - post) & (ay > hd - post)
    rim = foot & ((ax > hw - post + 0.5) | (ay > hd - post + 0.5))
    frame, rail = {"hot": ("war_gun", "opt_yellow"), "live": ("wood_warm2", "wood_warm"), "core": ("steel2", "helix_white2")}[kind]
    m.fill(foot & (z >= z0) & (z < z0 + 2), frame)
    if kind == "hot":
        lump = fbm(np.stack([p[..., 0] / 4.6 + 20, p[..., 1] / 4.6 + 20, np.full(p.shape[:3], 3.0)], -1), seed, 2)
        dome = np.clip(1 - np.maximum(ax / hw, ay / hd) ** 2.4, 0, 1)
        heap = (ax < hw - 1.5) & (ay < hd - 1.5) & (z >= z0 + 2) & (z < z0 + h * 0.35 + h * 0.42 * dome + 9 * (lump - 0.5))
        m.fill(heap, "st_slate")
        m.fill(heap & (lump > 0.52), "st_ash")
        nx, ny = max(1, round(w / 32.0)) * 2, max(1, round(d / 32.0)) * 2
        rng = np.random.RandomState(seed)
        size = 2.9 if big or w > 20 else 1.9
        for i in range(nx):                             # crystals standing out of it, one in three missing
            for j in range(ny):
                if (i + 2 * j + seed) % 3 == 0:
                    continue
                cx = -hw + w * (i + 0.5) / nx + rng.uniform(-1.5, 1.5)
                cy = -hd + d * (j + 0.5) / ny + rng.uniform(-1.5, 1.5)
                t = h * rng.uniform(0.7, 0.92)
                r = np.maximum(np.abs(x - cx), np.abs(y - cy)) * 0.6 + (np.abs(x - cx) + np.abs(y - cy)) * 0.4
                rad = size * np.clip((t + 5 - z + z0) / 6, 0, 1)
                m.fill((r < rad) & (z >= z0 + 3) & (z < z0 + t + 4), "oru_orchid")
                m.fill((r < rad) & (x - cx > 0.4) & (z >= z0 + 3) & (z < z0 + t + 4), "oru_plum")
                m.fill((r < 1.0) & (z >= z0 + t - 1) & (z < z0 + t + 5), "umbra_seam")
        step = 8.0 if big else 6.0
        bars = ((np.abs((x + hw) % step - step / 2) < 0.6) & (ay > hd - 1.2)) | ((np.abs((y + hd) % step - step / 2) < 0.6) & (ax > hw - 1.2))
        m.fill(foot & bars & up, "gunmetal")
    elif kind == "live":
        m.fill((ax < hw - 1) & (ay < hd - 1) & (z >= z0 + 2) & (z < z0 + 3.2 + 1.6 * fbm(p / 3.0 + 9, seed, 2)), "ochre2")
        m.fill((ax < hw - 1) & (ay < hd - 1) & (z >= z0 + 3) & (z < z0 + 4) & (fbm(p / 2.0 + 30, seed + 4, 2) > 0.55), "gold")
        rng = np.random.RandomState(seed + 3)
        nx, ny = max(1, round(w / 32.0)), max(1, round(d / 32.0))
        k = w / nx / 32.0
        for i in range(nx):                             # one woolly beast a cell, lying down or looking out
            for j in range(ny):
                cx, cy = -hw + w * (i + 0.5) / nx - 1.5 * k, -hd + d * (j + 0.5) / ny
                a = rng.choice([0.35, -0.5, 2.75, 3.6]) + rng.uniform(-0.2, 0.2)
                u, v = ((x - cx) * np.cos(a) + (y - cy) * np.sin(a)) / k, (-(x - cx) * np.sin(a) + (y - cy) * np.cos(a)) / k
                w0 = z - z0
                wool = fbm(p / 2.4 + 40, seed + i + 2 * j, 2)
                top = 12.0 * (0.6 + 0.4 * k)
                body = (u / 9.0) ** 2 + (v / 6.8) ** 2 + ((w0 - top * 0.45) / (top * 0.62)) ** 2 < 0.8 + 0.4 * wool
                m.fill(body, "ivory")
                m.fill(body & (wool < 0.42), "ivory2")
                head = ((u - 10.0) / 4.0) ** 2 + (v / 3.2) ** 2 + ((w0 - top * 0.72) / 3.6) ** 2 < 1
                m.fill(head, "bark2")
                for q in (-1, 1):
                    m.fill((((u - 8.6) / 1.6) ** 2 + ((v - q * 4.0) / 2.2) ** 2 < 1) & (np.abs(w0 - top * 0.8) < 1.2), "wood_warm2")
                    m.fill((np.abs(u - 11.0) < 0.9) & (np.abs(v - q * 1.6) < 0.8) & (np.abs(w0 - top * 0.72 - 3.0) < 1.3), "gold")
        slat = ((z - z0) % 5 < 2.2)
        side = ((ay > hd - 1.4) | (ax > hw - 1.4)) & foot
        m.fill(side & slat & (z < z1 - 3) & up, "wood_warm")
        for i in range(1, max(1, round(w / 32.0))):       # a bar across between the cells, the beasts plain to see
            m.fill(foot & (np.abs(x + hw - 32.0 * i) < 1.2) & (z >= z1 - 3) & (z < z1), "wood_warm2")
    else:
        m.fill((ax < hw - 0.8) & (ay < hd - 0.8) & up & (z < z1 - 3), "helix_white2")
        fin = ((np.floor(x + hw) % 4 < 2) & (ay > hd - 1.6)) | ((np.floor(y + hd) % 4 < 2) & (ax > hw - 1.6))
        m.fill(foot & fin & (z >= z0 + 4) & (z < z1 - 5), "radiator")
        m.fill((ax < hw - 2) & (ay < hd - 2) & (z >= z1 - 3) & (z < z1 - 2), "gunmetal")
        nx, ny = max(1, round(w / 15.0)), max(1, round(d / 15.0))
        rr = min(w / nx, d / ny) * 0.34
        for i in range(nx):
            for j in range(ny):
                r = np.hypot(x + hw - w * (i + 0.5) / nx, y + hd - d * (j + 0.5) / ny)
                m.fill((r < rr + 1.4) & (z >= z1 - 4) & (z < z1), "steel")
                m.fill((r < rr) & (z >= z1 - 4) & (z < z1 + 1.5), "jet_deep")
                m.fill((r < rr * 0.72) & (z >= z1 - 4) & (z < z1 + 2.5), "cyan")
                m.fill((r < rr * 0.34) & (z >= z1 - 4) & (z < z1 + 2.9), "jet_white")
        m.fill((ay > hd - 1) & foot & (np.abs(z - z0 - h * 0.45) < 1.1) & (ax < hw * 0.6), "cyan")
    m.fill(corner & up, frame)
    m.fill(rim & (z >= z1 - 3) & (z < z1), rail)
    if kind == "hot":
        m.fill(rim & (z >= z1 - 3) & (z < z1) & (np.floor((x + y) / 4) % 2 == 0), "hazard_k")
    cast = foot & (ax > hw - post - 1) & (ay > hd - post - 1)
    m.fill(cast & (z >= z1 - 2) & (z < z1 + 1), "steel" if kind != "live" else "brass")
    return m


def crate(kind, w, d, h, m=None, z0=0.0, seed=1):
    """A crate w x d x h centred on the footprint, standing on z0."""
    if kind in SPECIAL:
        return special(kind, w, d, h, m, z0, seed)
    own = m is None
    if own:
        m = model(w + 1, d + 1, h + 3)
    x, y, z = m._grid()
    hw, hd, z1 = w / 2.0, d / 2.0, z0 + h
    ax, ay = np.abs(x), np.abs(y)
    big = min(w, d) > 20
    post = 3.0 if big else 2.0
    foot = (ax <= hw) & (ay <= hd)
    up = (z >= z0) & (z < z1)
    body = "war_gun2" if kind == "black" else "orange"
    frame = "dark" if kind == "black" else "gunmetal"
    rail = "war_gun" if kind == "black" else "steel2"
    inset = (ax <= hw - 1.5) & (ay <= hd - 1.5)

    m.fill(inset & up & (z < z1 - 2), body)
    # corrugated sides: ribs stand a voxel proud of the walls
    if kind != "black":
        rib = ((np.floor(x + hw) % 5 < 2) & (ay > hd - 1.5)) | ((np.floor(y + hd) % 5 < 2) & (ax > hw - 1.5))
        m.fill(foot & (ax <= hw - 0.5) & (ay <= hd - 0.5) & rib & up & (z < z1 - 2), body)
    # frame: posts, rails at the foot and the rim, castings on the corners
    m.fill(foot & (ax > hw - post) & (ay > hd - post) & up, frame)
    rim = foot & ((ax > hw - post + 0.5) | (ay > hd - post + 0.5))
    m.fill(rim & (z >= z0) & (z < z0 + 2), frame)
    m.fill(rim & (z >= z1 - 3) & (z < z1), rail)
    cast = foot & (ax > hw - post - 1) & (ay > hd - post - 1)
    m.fill(cast & (((z >= z1 - 2) & (z < z1 + 1)) | ((z >= z0) & (z < z0 + 3))), "steel" if kind != "black" else "gunmetal")

    if kind == "ore":
        # open: thick walls round a heap of ore, lumps standing clear of it
        hole = (ax <= hw - post) & (ay <= hd - post)
        m.fill(hole & (z >= z0 + 3) & (z < z1 + 9), 0)
        p = points(m)
        lump = fbm(np.stack([p[..., 0] / 5.2 + 20, p[..., 1] / 5.2 + 20, np.full(p.shape[:3], 3.0)], -1), seed, 2)
        dome = np.clip(1 - np.maximum(ax / hw, ay / hd) ** 2.2, 0, 1)
        top = z1 - 5.0 + 5.5 * dome + 9.0 * (lump - 0.5)
        heap = hole & (z >= z0 + 3) & (z < np.minimum(top, m.sz))
        m.fill(heap, "rock3")
        m.fill(heap & (lump > 0.4), "vein")
        m.fill(heap & (lump > 0.7), "crystal")
        # a slot in the door shows it from the side too
        m.fill((ax < hw * 0.55) & (y < -hd + 2) & (y >= -hd) & (z >= z0 + h * 0.42) & (z < z0 + h * 0.42 + 3), "vein")
    else:
        # a sunk lid: panels between proud cross rails
        m.fill(inset & (z >= z1 - 2) & (z < z1 - 1), body)
        bar = 1.6 if big else 1.1
        nx, ny = max(1, round(w / 32.0)), max(1, round(d / 32.0))
        for i in range(1, nx * 2):
            m.fill((np.abs(x + hw - w * i / (nx * 2.0)) < bar) & (ay < hd - 1) & (z >= z1 - 2) & (z < z1), rail)
        for i in range(1, ny * 2):
            m.fill((np.abs(y + hd - d * i / (ny * 2.0)) < bar) & (ax < hw - 1) & (z >= z1 - 2) & (z < z1), rail)
        # the doors on the south face: a seam, two lock bars, a handle
        s = y < -hd + 1.5
        m.fill((ax < 0.6) & s & (z >= z0 + 2) & (z < z1 - 3), "dark", only_solid=True)
        for q in (-1, 1):
            m.fill((np.abs(x - q * w * 0.2) < 0.9) & (y < -hd + 1) & (y >= -hd) & (z >= z0 + 2) & (z < z1 - 2), "steel")
            m.fill((np.abs(x - q * w * 0.2) < 2.6) & (y < -hd + 1) & (y >= -hd) & (z >= z0 + h * 0.45) & (z < z0 + h * 0.45 + 2), "bare_metal")
    if kind == "crate":
        # painted marks on the lid, and the goods' colour on a side label
        m.fill((x > -hw + post + 2) & (x < -hw + post + 2 + w * 0.17) & (y > -hd + post + 2) & (y < -hd + post + 5) & (z >= z1 - 2) & (z < z1 - 1), "stencil", only_solid=True)
        m.fill((x > w * 0.06) & (x < w * 0.06 + 3) & (y > hd - post - 7) & (y < hd - post - 2) & (z >= z1 - 2) & (z < z1 - 1), "hazard", only_solid=True)
    if kind == "black":
        # straps buckled right round it, a lock that glows
        for q in (-1, 1):
            strap = (np.abs(x - q * w * 0.3) < (2.0 if big else 1.3)) & foot
            m.fill(strap & (((z >= z1 - 2) & (z < z1 + 1)) | (up & (ay > hd - 1.0))), "orange2")
            m.fill(strap & (np.abs(y + hd * 0.5) < 1.6) & (z >= z1) & (z < z1 + 2), "bare_metal")
        m.fill((ax < 2.2) & (y < -hd + 1) & (y >= -hd) & (z >= z0 + h * 0.5) & (z < z0 + h * 0.5 + 3), "umbra_seam")
    if own:
        wear(m, 60 + seed)
        # the status lamp by the door
        m.fill((np.abs(x - hw + post + 2) < 1.1) & (y < -hd + 1) & (z >= z1 - 3) & (z < z1 - 1), "lamp_red" if kind == "black" else "lamp_green")
    return m


# ================================================================ in space


SW, SD, SH = 28, 19, 16                                  # a crate in space


def space_crate(kind):
    n = 32
    m = model(SW + 6, n, n)
    crate(kind, SW, SD, SH, m, (n - SH) / 2.0, seed=4)
    x, y, z = m._grid()
    ax, ay, az = np.abs(x), np.abs(y), np.abs(z - n / 2)
    # white bumper frames at both ends, lamps on their corners
    end = (ax > SW / 2 - 1.5) & (ax < SW / 2 + 2) & (ay < SD / 2 + 1.2) & (az < SH / 2 + 1.2)
    m.fill(end & ((ay > SD / 2 - 2.2) | (az > SH / 2 - 2.2)), "war_gun" if kind == "black" else "white2")
    wear(m, 90)
    lamp = (ax > SW / 2 - 0.5) & (ax < SW / 2 + 2) & (ay > SD / 2 - 1) & (ay < SD / 2 + 1.2) & (az > SH / 2 - 1) & (az < SH / 2 + 1.2)
    m.fill(lamp, "lamp_red" if kind == "black" else "lamp_amber")
    return m


_whole = {}


def tumble(kind, k):
    """The crate turned k eighths about its long axis."""
    if kind not in _whole:
        _whole[kind] = space_crate(kind)
    src = _whole[kind]
    if k == 0:
        return src
    m = model(src.sx, src.sy, src.sz)
    a = 2 * math.pi * k / 8
    p = points(m) - np.array([0, 0, src.sz / 2.0])
    y = p[..., 1] * math.cos(a) + p[..., 2] * math.sin(a)
    z = -p[..., 1] * math.sin(a) + p[..., 2] * math.cos(a)
    j = np.floor(y + src.sy / 2.0).astype(int)
    q = np.floor(z + src.sz / 2.0).astype(int)
    ok = (j >= 0) & (j < src.sy) & (q >= 0) & (q < src.sz)
    i = np.broadcast_to(np.arange(src.sx)[:, None, None], j.shape)
    m.g = np.where(ok, src.g[i, np.clip(j, 0, src.sy - 1), np.clip(q, 0, src.sz - 1)], 0).astype(src.g.dtype)
    return m


def cargo_pod(k):
    """A pod on your hull, clamp lugs to +y; the lid's halves slid k thirds open."""
    m = model(34, 28, 18)
    x, y, z = m._grid()
    ax, yy = np.abs(x), y + 1.0
    ay = np.abs(yy)
    m.fill((ax < 12) & (ay < 8.5) & (z < 12), "orange")
    m.fill((ax < 12) & (ay < 9) & (np.floor(x + 12) % 4 < 2) & (z >= 1) & (z < 11), "orange")
    m.fill((ax < 12) & (ay < 9) & ((z < 2) | ((z >= 10) & (z < 12))), "gunmetal")
    m.fill((ax < 10) & (ay < 7) & (z >= 3) & (z < 12), 0)                       # the well
    m.fill((ax < 10) & (ay < 7) & (z >= 3) & (z < 4), "cyan_dim" if k else "dark")
    for s in (-1, 1):                                                          # end frames
        e = (np.abs(x - s * 11.5) < 2) & (ay < 9.5) & (z < 14)
        m.fill(e, "white")
        m.fill(e & (ay < 5) & (z < 11) & (z > 3), "white2")
        m.fill(e & (ay > 7) & (z >= 12), "bare_metal")
    gone = k / 3.0 * 6.5
    for s in (-1, 1):                                                          # lid halves
        c = s * (3.6 + gone)
        lid = (ax < 9.6) & (np.abs(yy - c) < 3.6) & (z >= 12) & (z < 14)
        m.fill(lid, "orange")
        m.fill(lid & (np.abs(yy - c) < 2) & (np.floor(x + 10) % 5 < 1) & (z >= 13), "orange2")
        m.fill((ax < 9.6) & (np.abs(yy - c + s * 3) < 0.7) & (z >= 12) & (z < 15), "steel")
        m.fill((np.abs(x + 6) < 2) & (np.abs(yy - c) < 1.1) & (z >= 13) & (z < 14), "stencil")
    for q in (-6, 6):                                                          # clamps to the hull
        m.fill((np.abs(x - q) < 2) & (y > 7) & (y < 13) & (z >= 2) & (z < 6), "gunmetal")
        m.fill((np.abs(x - q) < 1) & (y > 7) & (y < 13) & (z >= 6) & (z < 7), "steel")
    wear(m, 95)
    m.fill((np.abs(x - 11.5) < 1) & (np.abs(yy + 8.5) < 1) & (z >= 14) & (z < 15), "lamp_green" if k else "lamp_amber")
    return anchors(m, clamp=[[-4.5, 0.75]])


def drone_loader(k):
    """The loader drone (faces +x): a tug with two long jaws, k thirds shut."""
    m = model(52, 44, 18)
    x, y, z = m._grid()
    ay = np.abs(y)
    for i, (z0, z1, mat) in enumerate(((3, 6, "gunmetal"), (6, 11, "white"), (11, 13, "white2"))):
        q = i * 1.0
        slab(m, rr_mask(m, -22 + q, -9 + q, -3 - q, 9 - q, 3), z0, z1, mat)
    m.fill((x > -18) & (x < -8) & (ay < 4) & (z >= 12) & (z < 14), "orange")
    m.fill((x > -16) & (x < -10) & (ay < 1.5) & (z >= 14) & (z < 15), "stencil")
    m.fill((x > -8) & (x < -5) & (ay < 5) & (z >= 9) & (z < 14), "dark")        # the eye
    m.fill((x > -5.5) & (x < -4) & (ay < 3.5) & (z >= 10) & (z < 13), "cyan")
    for s in (-1, 1):
        yy = y - s * 12.5                                                      # engine pods
        r = np.hypot(yy, z - 8)
        m.fill((x > -23) & (x < -7) & (r < 4), "gunmetal")
        m.fill((x > -19) & (x < -9) & (r < 4.8) & (np.floor(x) % 4 < 2), "white2")
        m.fill((x > -25) & (x <= -22) & (r < 3.6), "heat_gold")
        m.fill((x > -26) & (x < -23) & (r < 2.4), "cyan")
        m.fill((x > -15) & (x < -11) & (ay > 7) & (ay < 13) & (z >= 6) & (z < 9), "steel2")
        # shoulder, upper arm and jaw
        o = s * (18.0 - 6.6 * k / 3.0)
        line3(m, (-5, s * 7, 7), (2, o, 7), "steel2")
        line3(m, (-5, s * 7, 8), (2, o, 8), "steel2")
        m.fill((np.hypot(x + 4, y - s * 7) < 3) & (z >= 5) & (z < 11), "gunmetal")
        m.fill((np.hypot(x - 2, y - o) < 2.6) & (z >= 5) & (z < 11), "gunmetal")
        m.fill((x > 2) & (x < 21) & (np.abs(y - o) < 1.5) & (z >= 5) & (z < 10), "steel")
        m.fill((x > 5) & (x < 18) & (np.abs(y - o) < 1.7) & (z >= 9) & (z < 11), "orange")
        for q in (6, 12, 18):
            m.fill((np.abs(x - q) < 1.4) & (np.abs(y - o + s * 1.8) < 0.8) & (z >= 6) & (z < 9), "cyan")
        m.fill((x > 19) & (x < 22) & (np.abs(y - o + s * 1.4) < 2.4) & (z >= 5) & (z < 10), "steel2")
    wear(m, 97, ("white", "white2"))
    m.fill((np.abs(x + 20) < 1) & (np.abs(y - 6) < 1) & (z >= 13) & (z < 15), "lamp_red")
    m.fill((np.abs(x + 20) < 1) & (np.abs(y + 6) < 1) & (z >= 13) & (z < 15), "lamp_green")
    return anchors(m, engine=[[-19, -9.4], [-19, 9.4]], tractor=[[12, 0]])


def jet(k):
    """A thruster flame trailing to -x from the origin's right edge."""
    m = model(24, 8, 8)
    p = points(m)
    u = (12 - p[..., 0]) / (17.0 + 3 * k)
    r = np.hypot(p[..., 1], p[..., 2] - 4)
    w = 3.4 * np.clip(1 - u, 0, 1) ** 0.7 * (0.75 + 0.5 * fbm(np.stack([p[..., 0] / 2.5 + 20 + 7 * k, p[..., 1] / 3 + 9, p[..., 2] / 3 + 9], -1), 5, 2))
    m.fill((u < 1) & (r < w), "engine_rim")
    m.fill((u < 0.75) & (r < w * 0.75), "lamp_blue")
    m.fill((u < 0.45) & (r < w * 0.5), "helix_glow")
    return m


def field_ring():
    m = model(54, 54, 5)
    x, y, z = m._grid()
    r, a = np.hypot(x, y), np.degrees(np.arctan2(y, x)) % 90
    m.fill((np.hypot(r - 24.5, z - 2.5) < 1.7) & (a > 10) & (a < 80), "cyan_dim")
    m.fill((np.abs(r - 24.5) < 2.6) & ((a <= 6) | (a >= 84)) & (z > 0), "steel")
    return m


def tag():
    """A hollow amber diamond that turns over a tagged crate."""
    m = model(17, 17, 24)
    x, y, z = m._grid()
    q = (np.abs(x) + np.abs(y)) / 8.0 + np.abs(z - 12) / 11.5
    m.fill(q < 1, "fire_yellow")
    m.fill((q < 1) & ((np.abs(x) < 0.8) | (np.abs(y) < 0.8)), "lamp_amber")
    m.fill((np.abs(np.abs(x) - np.abs(y)) < 1.2) & (q > 0.55), 0)
    return m


# ================================================================ drone


def drone(shut, k):
    """The bay's cargo drone from above: a rounded body, four ducted rotors a
    quarter step apart, a lamp eye, four claws that take a crate by its lid."""
    m = model(56, 56, 22)
    x, y, z = m._grid()
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * 17.0, sy * 17.0
            line3(m, (sx * 5, sy * 5, 13), (cx, cy, 13), "gunmetal")
            line3(m, (sx * 5, sy * 6, 13), (cx, cy + sy, 13), "gunmetal")
            r = np.hypot(x - cx, y - cy)
            m.fill((r < 10.2) & (r > 8) & (z >= 10) & (z < 15), "white")
            m.fill((r < 10.2) & (r > 8.9) & (z >= 14) & (z < 16), "orange" if sy < 0 else "white2")
            a = np.arctan2(y - cy, x - cx) + sx * sy * k * math.pi / 8 + sx
            blade = (np.abs(np.sin(a)) * r < 1.5) | (np.abs(np.cos(a)) * r < 1.5)
            m.fill((r < 7.8) & blade & (z >= 12) & (z < 13), "steel")
            m.fill((r < 2) & (z >= 9) & (z < 15), "gunmetal")
    for z0, z1, q, mat in ((8, 10, 1, "gunmetal"), (10, 15, 0, "white"), (15, 17, 2, "white2")):
        slab(m, rr_mask(m, -8 + q, -11 + q, 8 - q, 11 - q, 4), z0, z1, mat)
    m.fill((np.abs(x) < 4) & (np.abs(y - 1) < 5) & (z >= 16) & (z < 18), "orange")
    m.fill((np.abs(x) < 4) & (y > -11.5) & (y < -9) & (z >= 11) & (z < 14), "dark")
    m.fill((np.abs(x) < 3) & (y > -12) & (y < -10) & (z >= 12) & (z < 14), "cyan")
    # claws: splayed, or straight down with their pads turned in
    out = 6.0 if shut else 12.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            tip = (sx * (out + 1), sy * (out + 2), 1)
            for o in (0, 1):
                line3(m, (sx * 6 + o, sy * 7, 9), (tip[0] + o, tip[1], 2), "steel2")
            m.fill((np.abs(x - tip[0]) < 2.3) & (np.abs(y - tip[1]) < 2.3) & (z < 3), "steel")
            m.fill((np.abs(x - tip[0]) < 1.2) & (np.abs(y - tip[1]) < 1.2) & (z < 1.5), "cyan" if shut else "gunmetal")
    m.fill((np.abs(x + 6) < 1) & (np.abs(y + 9) < 1) & (z >= 15) & (z < 18), "lamp_red")
    m.fill((np.abs(x - 6) < 1) & (np.abs(y + 9) < 1) & (z >= 15) & (z < 18), "lamp_green")
    return m


# ================================================================ loader robot


def loader_bot(lift, step):
    """The little forklift robot (faces +x), forks at lift 0..3, tracks at step 0..1."""
    m = model(48, 28, 34)
    x, y, z = m._grid()
    ay = np.abs(y)
    for s in (-1, 1):
        q = np.hypot(np.maximum(np.abs(x + 4) - 8, 0), z - 4)
        t = np.abs(y - s * 10.5)
        m.fill((q < 4.2) & (t < 3), "dark")
        m.fill((q < 4.9) & (q > 3.4) & (t < 3) & (np.floor(x + step * 2 + 40) % 4 < 2), "gunmetal")
        for wx in (-12, -4, 4):
            m.fill((np.hypot(x - wx, z - 4) < 2.2) & (t < 3.5), "steel")
            m.fill((np.hypot(x - wx, z - 4) < 0.9) & (t < 3.6), "orange")
    for k in range(14):
        inset = max(0, k - 10) * 0.9
        slab(m, rr_mask(m, -15 + inset, -8.5 + inset, 4 - inset, 8.5 - inset, 3), 5 + k, 6 + k, "gunmetal" if k < 3 else "orange")
    m.fill((x > -13) & (x < -4) & (ay < 5.5) & (z >= 18) & (z < 21), "gunmetal")      # counterweight, vents
    m.fill((x > -12) & (x < -5) & (ay < 4.5) & (np.floor(x) % 2 < 1) & (z >= 20) & (z < 21), "dark")
    slab(m, rr_mask(m, -3, -4.5, 5, 4.5, 2), 19, 25, "white")                        # head
    m.fill((x > 3.6) & (x < 5.6) & (ay < 4) & (z >= 20) & (z < 24), "dark")
    for s in (-1, 1):
        m.fill((x > 4.4) & (x < 6) & (np.abs(y - s * 2.2) < 1.2) & (z >= 21) & (z < 23), "cyan")
        m.fill((np.abs(x - 8) < 1.2) & (np.abs(y - s * 8) < 1.2) & (z >= 2) & (z < 28), "steel2")   # the mast
        m.fill((x > 3) & (x < 8) & (np.abs(y - s * 8) < 1) & (z >= 8) & (z < 10), "gunmetal")
    m.fill((np.abs(x - 8) < 1.2) & (ay < 9) & (z >= 27) & (z < 29), "steel2")
    f = 1 + 5 * lift
    m.fill((np.abs(x - 10) < 1.1) & (ay < 9) & (z >= f) & (z < f + 7) & ((ay > 6.5) | (np.floor(z - f) % 3 < 1)), "gunmetal")
    for s in (-1, 1):
        m.fill((x > 9) & (x < 23) & (np.abs(y - s * 5) < 1.7) & (z >= f) & (z < f + 1.5 + (x < 14)), "steel")
        m.fill((x > 20) & (x < 23) & (np.abs(y - s * 5) < 1.7) & (z >= f) & (z < f + 1), "hazard")
    wear(m, 99)
    line3(m, (-12, 5, 20), (-12, 5, 27), "steel2")
    m.fill((np.hypot(x + 12, y - 5) < 1.7) & (z >= 26) & (z < 29), "lamp_amber")
    return anchors(m, lights=[[4.5, 1.5], [4.5, -1.5], [-9.0, -3.75]])


# ================================================================ dust


def puff(k):
    """Dust rolling out along the floor as a crate comes down."""
    u = k / 6.0
    m = model(64, 64, 14)
    p = points(m)
    r, a = np.hypot(p[..., 0], p[..., 1]), np.arctan2(p[..., 1], p[..., 0])
    n = fbm(np.stack([np.cos(a) * 3 + 20, np.sin(a) * 3 + 20, p[..., 2] / 5 + u * 2 + 9], -1), 71, 2)
    mid = 14 + 16 * (1 - (1 - u) ** 2)
    fat = (5.4 - 3.6 * u) * (0.4 + 1.1 * n)
    q = np.hypot((r - mid) * 0.8, p[..., 2] - 1 - 3 * u)
    clump = fbm(p / 4.0 + 30 + u, 73, 2)
    s = (q < fat) & (clump > 0.3 + 0.38 * u) & (r < 31.5)
    m.fill(s, "hdeck")
    m.fill(s & (clump > 0.52), "hdeck3")
    m.fill(s & (clump > 0.68), "ter_dust")
    return m


# ================================================================ console


def console():
    """The cargo control console: a desk with a tilted screen showing the bay
    as a grid of crates, keys, a grab handle and status lamps."""
    m = model(40, 28, 42)
    x, y, z = m._grid()
    ax = np.abs(x)
    m.fill((ax < 14) & (np.abs(y - 1) < 8) & (z < 2), "gunmetal")
    m.fill((ax < 7) & (np.abs(y - 3) < 4) & (z >= 2) & (z < 24), "white2")
    m.fill((ax < 5) & (y > -2) & (y < 0) & (z >= 5) & (z < 19), "orange")
    m.fill((ax < 3) & (y > -2.6) & (y < 0) & (z >= 11) & (z < 14), "stencil")
    m.fill((ax < 17) & (y > -9) & (y < 8) & (z >= 22) & (z < 25), "white")          # the desk
    m.fill((ax < 15) & (y > -8) & (y < -3) & (z >= 24) & (z < 25), "dark")
    m.fill((ax < 14) & (y > -7.5) & (y < -3.5) & (np.floor(x + 40) % 3 > 0) & (np.floor(y + 40) % 2 > 0) & (z >= 24) & (z < 26), "steel")
    back = y - (z - 25) * 0.35                                                    # leans back
    scr = (z >= 25) & (z < 40) & (back > -1) & (back < 3)
    m.fill(scr & (ax < 17), "gunmetal")
    face = scr & (back < 0.4)
    m.fill(face & (ax < 15.5) & (z >= 27) & (z < 39), "cyan_dim")
    cell_x, cell_z = np.floor((x + 15) / 5.0).astype(int), np.floor((z - 27) / 4.0).astype(int)
    fx, fz = (x + 15) % 5, (z - 27) % 4
    lit = face & (ax < 15) & (z >= 27) & (z < 39) & (fx > 0.6) & (fx < 4.4) & (fz > 0.6)
    m.fill(lit & ((cell_x * 3 + cell_z * 5) % 7 < 3), "cyan")
    m.fill(lit & ((cell_x * 3 + cell_z * 5) % 7 == 4), "window")
    for i, lamp in enumerate(("lamp_green", "lamp_amber", "lamp_green")):
        m.fill((np.abs(x - 11 - i * 2.4) < 0.9) & (y > -9.6) & (y < -8) & (z >= 23) & (z < 24.5), lamp)
    return anchors(m, lights=[[0, 0]])


# ================================================================ floor


def build_floor_cell():
    """One cell of the bay grid: the hall's plain plate (so the base theme
    tints it like the rest of the floor), amber ticks in its corners."""
    m = V.Model(16, 16, 2)
    I._hall_floor(m)
    X, Y = K.xy(m)
    ax, ay = np.abs(X), np.abs(Y)
    tick = ((ax > 7) & (ax < 8) & (ay > 5) & (ay < 8)) | ((ay > 7) & (ay < 8) & (ax > 5) & (ax < 8))
    m.paint_top(tick, "ochre")
    return m


CELLS = {"1x1": (1, 1, 22), "1x2": (1, 2, 22), "2x2": (2, 2, 30)}
MODELS = {}
for _i, _kind in enumerate(KINDS + SPECIAL):
    for _j, (_s, (_w, _d, _h)) in enumerate(CELLS.items()):
        MODELS["vx_cb_%s_%s" % (_kind, _s)] = lambda a=_kind, w=_w, d=_d, h=_h, q=_i * 5 + _j: crate(a, w * 32 - 1, d * 32 - 1, h, seed=q + 1)
        if _kind != "crate":
            MODELS["vx_int_%s_%s" % (_kind, _s)] = lambda a=_kind, w=_w, d=_d, h=_h, q=_j: crate(a, w * 16, d * 16, 15 if h < 30 else 21, seed=q + 20)
    for _k in range(8):
        MODELS["vx_cs_%s_%d" % (_kind, _k)] = lambda a=_kind, k=_k: tumble(a, k)
for _k in range(4):
    MODELS["vx_cargo_pod" + ("_%d" % _k if _k else "")] = lambda k=_k: cargo_pod(k)
    MODELS["vx_drone_loader_%d" % _k] = lambda k=_k: drone_loader(k)
    MODELS["vx_cb_drone_open_%d" % _k] = lambda k=_k: drone(False, k)
    MODELS["vx_cb_drone_shut_%d" % _k] = lambda k=_k: drone(True, k)
    for _j in range(2):
        MODELS["vx_int_loader_bot_%d%d" % (_k, _j)] = lambda k=_k, j=_j: loader_bot(k, j)
for _k in range(3):
    MODELS["vx_cs_jet_%d" % _k] = lambda k=_k: jet(k)
for _k in range(7):
    MODELS["vx_cb_puff_%d" % _k] = lambda k=_k: puff(k)
MODELS.update({"vx_cs_ring": field_ring, "vx_cs_tag": tag, "vx_int_loader_bot": lambda: loader_bot(0, 0), "vx_cb_console": console,
               "vx_cb_floor_cell": KR.floor_tile(build_floor_cell, seed=706)})


def icons():
    """The cargo screens' crates (ui/crate_grid.gd), lit from the top left."""
    from PIL import Image
    out = os.path.join(V.REPO, "godot", "assets", "ui", "cargo")
    os.makedirs(out, exist_ok=True)
    tinted = [M[k] for k in ("orange", "orange2", "vein", "crystal")]
    for kind in KINDS + SPECIAL:
        for size in CELLS:
            g = MODELS["vx_cb_%s_%s" % (kind, size)]().g
            solid = g != 0
            h = np.where(solid.any(2), g.shape[2] - 1 - solid[:, :, ::-1].argmax(2), -1)
            top = np.take_along_axis(g, np.maximum(h, 0)[..., None], 2)[..., 0]
            rgb = np.array([V.hex_rgb(V.MATERIALS[i][1]) if i < len(V.MATERIALS) else (230, 230, 230) for i in range(256)], float)[top]
            rgb[(top == M["orange"]) | (top == M["vein"])] = 215
            rgb[top == M["orange2"]] = 165
            rgb[top == M["crystal"]] = 255
            hh = np.pad(h, 1, mode="edge").astype(float)
            lit = np.clip(hh[1:-1, 1:-1] - hh[:-2, 1:-1], -3, 3) + np.clip(hh[1:-1, 1:-1] - hh[1:-1, 2:], -3, 3)
            rgb = np.clip(rgb * (1.0 + 0.11 * lit)[..., None], 0, 255)
            is_tint = np.isin(top, tinted)
            for tag, mask in (("", (h >= 0) & ~is_tint), ("_tint", (h >= 0) & is_tint)):
                a = np.dstack([rgb, np.where(mask, 255, 0)]).astype(np.uint8)
                Image.fromarray(np.transpose(a, (1, 0, 2))[::-1]).save(os.path.join(out, "%s_%s%s.png" % (kind, size, tag)))
    print("icons", out)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or any(n.startswith(w) for w in want)]
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])
    if not want or "icons" in want:
        icons()


if __name__ == "__main__":
    main()
