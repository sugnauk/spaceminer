"""What the two joint projects put in space (godot/src/careers/joint_jobs.gd):
the Oruun with Corvane Systems, the Thessil with Tidewright Yards. The ships
are the makers' own hulls (fine_hulls.py), wrecked or worn out. Run from the
repo root:

    python3 art/voxel/pipeline/joint_things.py [names or name starts]

| model | what |
|---|---|
| vx_jt_wreck | a Corvane Tender, torn open and cold |
| vx_jt_core | the drone core out of her: what the Chorus projector is built round |
| vx_jt_drone, _on | a Corvane escort drone with an Oruun tuning fork on its back, silent or singing |
| vx_jt_tug0..2 | a retired Tidewright Capstan: rusted through, half closed, closed (dark green plate, copper seams). The graft itself is vx_th_graft* on her winch |
| vx_jt_tug_cold | the first of them with nobody at the engines |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
import fine_hulls  # noqa: E402
import voxlib as V  # noqa: E402
from wreckage import fbm, points  # noqa: E402

M = V.M
LIT = ("window", "engine", "engine_rim", "engine_ring", "engine_halo", "heat_gold", "teal_glow", "lamp_amber", "lamp_red", "lamp_green")


def among(g, names):
    return np.isin(g, [M[n] for n in names if n in M])


def swap(m, on, what):
    """Recolour the solid cells of `on`: {old name: new name}, or one name."""
    if isinstance(what, str):
        m.g[on & (m.g != 0)] = M[what]
        return
    was = m.g.copy()
    for a, b in what.items():
        if a in M:
            m.g[on & (was == M[a])] = M[b]


def rind(m, gone):
    """The cells left standing right beside the ones that went."""
    near = np.zeros_like(gone)
    for ax in range(3):
        for d in (-1, 1):
            near |= np.roll(gone, d, ax)
    return near & ~gone & (m.g != 0)


def wreck():
    m = fine_hulls.aged("vx_ship_tender")
    p = points(m)
    nx, ny, nz = m.g.shape
    x, y, z = p[..., 0] / (nx * m.f), p[..., 1] / (ny * m.f), p[..., 2] / (nz * m.f)       # -0.5..0.5, 0..1 up
    n = fbm(p / 9.0 + 9, 41)
    n2 = fbm(p / 3.0 + 9, 42)
    solid = m.g != 0
    gone = np.zeros_like(solid)
    for cx, cy, cz, r in ((0.10, 0.30, 0.8, 0.20), (-0.28, -0.42, 0.6, 0.17), (0.36, -0.20, 0.7, 0.12), (-0.05, -0.38, 0.9, 0.12), (-0.42, 0.30, 0.6, 0.13)):
        d = np.sqrt((x - cx) ** 2 + ((y - cy) * 0.62) ** 2 + ((z - cz) * 0.34) ** 2)
        gone |= d < r * (0.62 + 0.8 * n)
    gone |= solid & (n2 > 0.74) & (z > 0.5)
    gone &= solid
    core = np.abs(z - 0.35) < 0.10          # deck plates and ribs still span the holes
    ribs = gone & (np.mod(p[..., 0], 6) < 1.2) & (z < 0.62) & (n > 0.36)
    floor = gone & core & (n2 > 0.36)
    m.g[gone] = 0
    m.g[floor] = M["gunmetal2"]
    m.g[ribs] = M["gunmetal"]
    edge = rind(m, gone & (m.g == 0))
    m.g[edge & (n2 > 0.42)] = M["soot"]
    m.g[edge & (n2 <= 0.42)] = M["dark"]
    swap(m, (m.g != 0) & (fbm(p / 13.0 + 9, 47) > 0.56), {"corv_navy": "corv_navy2", "corv_navy2": "soot", "corv_gold": "corv_gold2", "white2": "grime"})
    m.g[among(m.g, LIT)] = M["dark"]
    m.anchors = {}
    return m


def tug(stage, cold=False):
    m = fine_hulls.aged("vx_ship_capstan")
    p = points(m)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    x0 = -6
    q = np.hypot(x - x0, y)
    top = 26.0
    m.g[(q < 34) & (z > top)] = 0                              # her winch gear is long sold: a flat drum is left
    drum = (q < 26) & (z > top - 1.4) & (z <= top) & (m.g != 0)
    m.g[drum] = M["gunmetal2"]
    m.g[drum & (q > 23.4)] = M["copper"]
    solid = m.g != 0
    n, n2 = fbm(p / 13.0 + 9, 61), fbm(p / 4.5 + 9, 62)
    old = (0.50, 0.55, 0.64)[stage]                             # how little rust is left
    swap(m, solid & (n > old), {"teal2": "rusty", "teal": "rust2", "copper": "rust2", "ivory": "grime", "ochre": "rust2"})
    swap(m, solid & (n > old - 0.08) & (n2 > 0.52), {"teal2": "rust_streak", "teal": "rusty"})
    away = (q > 33) & (z > 9)
    gone = np.zeros_like(solid)
    for cx, cy, cz, r in ((-38, 45, 25, 13), (14, -47, 25, 12), (-48, -45, 25, 10), (32, 34, 25, 10)):
        d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2 + ((z - cz) * 0.8) ** 2)
        gone |= d < r * (0.7 + 0.7 * n2)
    gone &= solid & away
    if stage < 2:
        shut = gone & (n > 0.5) if stage == 1 else np.zeros_like(gone)
        m.g[gone & ~shut] = 0
        m.g[gone & ~shut & (z < 16) & (np.mod(x, 6) < 1.6)] = M["gunmetal"]
        e = rind(m, gone & ~shut & (m.g == 0))
        m.g[e] = M["soot"]
        green = shut
    else:
        green = gone
    if stage:
        # what closed: new dark green plate with copper seams, no leaf or bark
        m.g[green] = M["atlas_green2"]
        m.g[green & ((np.mod(x + y * 0.5, 7) < 0.9) | (np.mod(y - x * 0.5, 7) < 0.9))] = M["copper"]
        t = np.arctan2(y, x - x0)
        reach = 48 if stage == 1 else 80
        up = np.zeros_like(solid)                               # only on what faces the sky
        up[:, :, :-1] = (m.g[:, :, :-1] != 0) & (m.g[:, :, 1:] == 0)
        for i in range(7):                                      # copper lines run out from the drum and feed it
            w = 2 * math.pi * i / 7 + 0.4 + 0.16 * np.sin(q / 9.0 + i)
            off = np.abs(np.mod(t - w + np.pi, 2 * np.pi) - np.pi) * q
            on = up & (q > 12) & (q < reach)
            m.g[on & (off < 1.5)] = M["copper"]
            m.g[on & (off < 0.6) & (np.mod(q, 7) < 2.6)] = M["oru_glow"]
    if cold:
        m.g[among(m.g, LIT)] = M["dark"]
        m.anchors = {k: v for k, v in m.anchors.items() if k != "engine"}
    return m


def core():
    m = finer.Model(28, 28, 28)
    x, y, z = np.broadcast_arrays(*m._grid())
    r = np.sqrt(x ** 2 + y ** 2 + (z - 14) ** 2)
    m.fill(r < 6.4, "teal_glow")
    m.fill(r < 6.4 - 2 * np.abs(np.sin(z * 1.6)), "engine")
    cage = np.maximum(np.maximum(np.abs(x), np.abs(y)), np.abs(z - 14))
    two = (np.abs(x) > 6.6).astype(int) + (np.abs(y) > 6.6) + (np.abs(z - 14) > 6.6)
    m.fill((cage < 9.2) & (two >= 2), "corv_navy")
    m.fill((cage < 9.2) & (two >= 3), "corv_gold")
    for ax, (u, v) in enumerate(((y, z - 14), (x, z - 14), (x, y))):
        w = (x, y, z - 14)[ax]
        d = np.hypot(u, v)
        m.fill((np.abs(np.abs(w) - 9.4) < 1.2) & (d < 4.6) & (d > 2.6), "corv_gold")
        m.fill((np.abs(w) > 6.2) & (np.abs(w) < 11.6) & (d < 1.5), "gunmetal2")
    for s in (1, -1):                                           # cables it was cut from
        m.bar((s * 8, s * 5, 7), (s * 12, s * 9, 3), 0.9, "dark", r2=0.6)
        m.bar((s * 12, s * 9, 3), (s * 11, s * 12, 1), 0.6, "copper", r2=0.4)
    return m


def drone(on):
    m = finer.Model(40, 34, 22)
    x, y, z = np.broadcast_arrays(*m._grid())
    ay = np.abs(y)
    hull = ((x - 1) / 12.0) ** 2 + (y / 5.6) ** 2 + ((z - 8) / 4.4) ** 2 < 1
    m.fill(hull, "corv_navy")
    m.fill(hull & (z < 6.4), "corv_navy2")
    m.fill(hull & (np.abs(z - 7.4) < 0.6), "corv_gold")
    m.fill(hull & (x > 8.5) & (z > 7.8), "glass")
    wing = (x > -9 - 0) & (x < 5 - (ay - 4) * 0.62) & (x > -11 + (ay - 4) * 0.34) & (ay > 3.5) & (ay < 14) & (np.abs(z - 7.2) < 1.1)
    m.fill(wing, "corv_navy")
    m.fill(wing & (x > 3.4 - (ay - 4) * 0.62), "corv_gold")
    m.fill(wing & (np.abs(ay - 8.5) < 0.6), "corv_navy2")
    for s in (1, -1):
        pod = (np.hypot(y - s * 14, z - 7.2) < 2.5) & (x > -11) & (x < 4)
        m.fill(pod, "corv_navy2")
        m.fill(pod & (np.abs(x + 1) < 0.8), "corv_gold")
        m.fill(pod & (x < -10), "engine")
        # the Oruun half: a tuning fork stood on her back
        m.bar((-1, 0, 11.4), (-1, s * 3.4, 14.4), 0.95, "oru_plum")
        m.bar((-1, s * 3.4, 14.4), (-2.4, s * 3.8, 21), 0.9, "oru_lilac2", r2=0.5)
    m.fill((np.hypot(x + 1, y) < 3.0) & (z > 11) & (z < 12.8), "gold")
    m.fill((x + 1) ** 2 + y ** 2 + (z - 15.6) ** 2 < 3.6, "fire_white" if on else "oru_stone2")
    if on:
        ring = np.sqrt((x + 1) ** 2 + y ** 2 + (z - 15.6) ** 2)
        m.fill((np.abs(ring - 2.7) < 0.5) & (np.abs(z - 15.6) < 0.8), "oru_glow")
        m.fill(hull & (np.abs(z - 7.4) < 0.6), "oru_glow")
    m.anchor("engine", -11, 14)
    m.anchor("engine", -11, -14)
    return m


MODELS = {"vx_jt_wreck": wreck, "vx_jt_core": core, "vx_jt_drone": lambda: drone(False), "vx_jt_drone_on": lambda: drone(True),
          "vx_jt_tug_cold": lambda: tug(0, True), **{"vx_jt_tug%d" % i: lambda i=i: tug(i) for i in range(3)}}


def main():
    want = sys.argv[1:]
    for n, fn in MODELS.items():
        if want and not any(n.startswith(w) or n[6:].startswith(w) for w in want):
            continue
        m = fn()
        m.export(n, blend=False, preview=False)
        print("%-18s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
