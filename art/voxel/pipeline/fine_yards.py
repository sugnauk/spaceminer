"""Ships of the two small yards and the two hulls a pilot earns, in the fine
style (fine_kit.py). Built, mounted and exported by fine_hulls.py.

  Tidewright Yards       teal over dark iron, copper bands, ribs and claws
    vx_ship_barnacle     S  salvager: round pilothouse, grabbing arms, winch
    vx_ship_stevedore    L  hauler: a bare spine whose ribs clutch six drums
  Halcyon Coachworks     crimson over ivory, brass trim, glass and long lines
    vx_ship_sojourn      L  explorer: a liner hull with crescent wings
  Earned, never sold (content.json HULLS "earned", careers/laurels.gd)
    vx_ship_outrider     S  the police interceptor (fine_crews.py)
    vx_ship_gaff         S  the pirate raider (fine_crews.py)
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import fine_crews  # noqa: E402
import fine_wear as FW  # noqa: E402
import voxlib as V  # noqa: E402
from fine_crews import ball, bands, claw, ring, settle  # noqa: E402
from fine_kit import Hull  # noqa: E402

FIRE = ("fire_deep", "fire_orange", "fire_yellow", "fire_white")
# how the yards' own colours age (fine_wear.py)
DIRT = {
    "teal2": ("atlas_green2", "blue2", "copper"),
    "teal": ("teal2", "grime", "copper"),
    "copper": ("rust2", "grime", "teal"),
    "red2": ("red_dark", "soot", "brass"),
    "brass": ("gold2", "grime", "steel"),
}
for _a, _t in DIRT.items():
    FW.DIRT[_a] = _t
    FW.KNOWN[V.M[_a]] = True
    for _k in range(3):
        FW.TABLE[_k, V.M[_a]] = V.M[_t[_k]]


def cargo(m, pts):
    for x, y in pts:
        for s in (1, -1):
            m.anchor("cargo", x, y * s)


def shrink(m, k):
    """The same voxels, a little smaller: the hangar bays set how big a hull
    may be (stations/hangar_sizes.gd fits())."""
    m.f *= k
    m.extra["fine"] = round(m.f, 4)
    for a in ("X", "Y", "Z", "AY", "x2", "y2", "a2"):
        setattr(m, a, getattr(m, a) * k)
    m.anchors = {n: [[round(q * k, 2) for q in p] for p in pts] for n, pts in m.anchors.items()}
    return m


def barnacle():
    m = Hull(96, 66, 40)
    T, T2, C = "teal2", "teal", "copper"
    st = [(-34, 9, 5, 12, 20), (-26, 14, 2, 12, 25), (-8, 18, 0, 12, 28), (10, 16.5, 0, 12, 26), (22, 11, 2, 12, 21), (29, 5, 6, 12, 17)]
    m.loft(st, T, top=2.1, bot=2.1)
    bands(m, (-26, -13, 0, 13), 1.0, C, (T,))
    m.paint(np.abs(m.Z - 12) < 1.3, C, only=(T,))
    # fenders along the waterline
    for x in (-20, -6.5, 6.5):
        ring(m, x, 17.6 if x > -10 else 15.8, 9, 3.4, 1.5, "dark", "y")
    # round pilothouse
    ball(m, 17, 0, 20, 10, "ivory", yside=False)
    q = (m.X - 17) ** 2 + m.Y**2 + (m.Z - 20) ** 2 <= 100
    m.paint(q & (m.Z > 17) & (m.X > 14), "glass")
    m.paint(q & (np.abs(m.AY - 4.6) < 0.6) & (m.X > 14), "brass")
    m.paint(q & (np.abs(m.Z - 23.5) < 0.6) & (m.X > 14), "brass")
    m.paint(q & (m.Z > 24) & (m.Z < 27) & (m.X > 17) & (m.Y > -2) & (m.Y < 3), "engine_dim")
    ring(m, 14, 0, 20, 10.0, 1.0, "copper", "x", False)
    # salvage arms and cutter
    for a, b, r in (((14, 15, 12), (27, 25, 13), 2.6), ((27, 25, 13), (37, 18, 11), 2.1)):
        m.tube(a, b, r, "ochre")
    ball(m, 27, 25, 13, 3.6, "gunmetal")
    ball(m, 14, 16, 12, 4, "gunmetal")
    m.tube((18, 16, 15), (26, 23, 16), 1.0, "bare_metal")
    claw(m, 36, 18, 11, 9, "steel2", "bare_metal", 1.0, 2.2)
    m.tube((36, 18, 11), (45, 22, 10), 1.4, "steel2", r2=0.6)
    # winch drum and scrap hatch
    m.cut(m.rect(-23, -3, -1, 10), 4, "dark")
    rng = np.random.default_rng(3)
    L = rng.random((m.sx // 5 + 2, m.sy // 5 + 2)).repeat(5, 0).repeat(5, 1)[: m.sx, : m.sy]
    w = m.rect(-22, -4, -1, 9)
    m.fill(w[:, :, None] & (m.Z < (24 + L * 4)[:, :, None]) & (m.Z > 18), "steel2", only_empty=True)
    for lo, mt in ((0.8, "rust"), (0.6, "copper"), (0.42, "steel"), (0.3, "olive")):
        m.ink(w & (L > lo) & (L < lo + 0.2), mt)
    for x in (-23.5, -2.5):
        m.tube((x, -10, 26.5), (x, 10, 26.5), 1.4, C, yside=False)
    m.tube((-29, -6, 27), (-29, 6, 27), 3.4, "ochre", yside=False)
    m.fill((np.abs(np.abs(m.Y) - 6.5) < 0.8) & (np.hypot(m.X + 29, m.Z - 27) < 4.6), "gunmetal")
    # little derrick
    m.tube((-26, 11, 22), (-12, 2, 36), 1.1, "ochre")
    m.tube((-12, 0, 36), (-12, 0, 27), 0.5, "steel", yside=False)
    ball(m, -12, 0, 37, 1.6, "lamp_amber", yside=False)
    m.bell(-42, 0, 11, 7, 9, shell=C)
    m.bell(-37, 12.5, 10, 3.4, 7, shell=C)
    m.nav(-2, 11, -33)
    m.ink(m.rect(-31, -27, -1, 9), "orange")
    m.ink(m.rect(-31, -30, -1, 9), "orange2")
    m.anchor("muzzle", 46, 0)
    m.paint((np.abs(m.X - 4) < 2.2) & (m.Y < -13) & (m.Z > 2) & (m.Z < 9), "dark", only=(T, "dark"))
    m.lamp(4, -16, "lamp_amber", 0.6)
    m.anchor("door", 4, -19)
    m.anchor("seat", 19, 0)
    m.anchor("tractor", 36, 0)
    cargo(m, [(-24, 13), (-13, 14), (-2, 14)])
    settle(m)
    return m


def stevedore():
    """Large hauler: a hammerhead bow with two forward horns, and a bare spine
    whose curved ribs clutch six cargo drums."""
    m = Hull(160, 96, 46, 0.7)
    K, T, T2, C, I = "gunmetal2", "teal2", "teal", "copper", "ivory"
    # spine and keel
    m.loft([(-52, 8, 3, 12, 22), (-30, 5.5, 3, 12, 23), (20, 5.5, 3, 12, 23), (38, 8, 3, 11, 20)], K, top=3, bot=2.4)
    # cargo drums, each with hoops and a lit end
    for i, x in enumerate((-33, -10, 13)):
        a, b = x - 9.6, x + 9.6
        col = (T, "rusty", T)[i]
        m.tube((a, 16.5, 12.5), (b, 16.5, 12.5), 10.2, col)
        for q in (a + 1, x - 3.4, x + 3.4, b - 1):
            m.tube((q - 0.7, 16.5, 12.5), (q + 0.7, 16.5, 12.5), 10.8, C if q in (a + 1, b - 1) else "steel2")
        d = (np.abs(m.x2 - x) < 2.4) & (np.abs(m.a2 - 16.5) < 4)
        m.sheet(d, I, 1)
        m.ink(d & (np.abs(m.x2 - x) < 1.2) & (np.abs(m.a2 - 16.5) < 2.6), "dark")
        m.paint((np.abs(m.Z - 12.5) < 0.7) & (m.AY > 25.5) & (np.abs(m.X - x) < 2.6), "lamp_amber")
    # ribs: claws that arch from the spine over the drums and hook under
    for x in (-45, -21.5, 1.5, 25):
        an = np.radians(np.linspace(150, -52, 15))
        P = [(x + 2.6 * np.sin(k / 14 * np.pi), 16 + 13.4 * np.cos(t), 12.5 + 13.4 * np.sin(t)) for k, t in enumerate(an)]
        for k in range(14):
            r = 2.7 * (1 - max(0, k - 7) / 7 * 0.8)
            m.tube(P[k], P[k + 1], r, K if k < 11 else I, r2=2.7 * (1 - max(0, k - 6) / 7 * 0.78))
        m.tube((x - 1.6, 3, 25), (x + 1.6, 3, 25), 3.0, C)
    m.sheet(m.rect(-46, 26, -1, 2), C, 1)
    m.ink(m.rect(-46, 26, -1, 1) & (np.mod(m.x2, 5) < 2.5), "lamp_amber")
    # hammerhead with forward horns
    hd = [(48, 0), (49, 9), (46, 15), (51, 24), (66, 33), (75, 34), (66, 40), (48, 41), (33, 35), (28, 24), (30, 10), (30, 0)]
    m.prism(hd, 3.5, 12.5, K, bevel=2.4, under=2.4)
    d = m.dist(hd)
    m.ink((d > 0) & (d < 2.6) & (m.x2 > 46) & (m.a2 > 14), "bare_metal")
    m.ink((d > 4.2) & (d < 5.2), "lamp_amber")
    p = [(43, 16), (47, 26), (58, 34), (48, 37.5), (36, 32.5), (32, 24), (33, 16)]
    m.prism(p, 10, 14.6, T, bevel=1.3, trim=C, tw=1.1)
    m.vent(38, 46, 26, 31, slat="steel2", step=1.1)
    # hooded bridge with a slit visor
    m.loft([(24, 6, 14, 18, 27), (38, 9, 11, 17, 29), (50, 7.4, 8, 15, 24), (61, 2.6, 7, 11, 15)], T, top=2.2)
    m.paint((np.abs(m.Z - 18.4) < 1.5) & (m.X > 40), "lamp_amber", only=(T,))
    m.paint((np.abs(np.abs(m.Z - 18.4) - 2.1) < 0.6) & (m.X > 39), C, only=(T,))
    m.sheet(m.rect(28, 48, -1, 1.5), C, 1)
    # stern: engine block, swept blades, four bells
    m.prism([(-46, 0), (-46, 14), (-52, 24), (-64, 27), (-68, 18), (-66, 0)], 3, 20, K, bevel=2.2, under=2.2, trim=C, tw=1.2)
    m.prism([(-50, 3), (-51, 12), (-55, 19), (-62, 20.6), (-63, 3)], 18, 22.4, T, bevel=1.2, trim=C, tw=1)
    m.vent(-60, -53, 5, 11, slat="steel2", step=1.1)
    m.prism([(-46, 20), (-54, 38), (-72, 46), (-66, 32), (-64, 20)], 7, 12.5, K, bevel=1.4, under=1.2, trim=T2, tw=1.2)
    m.fin([(-46, 20), (-62, 41), (-72, 42.5), (-67, 18)], 9, 0.35, 2.0, K, trim=C, tw=1.3)
    m.bell(-76, 7.6, 11.5, 6.2, 10, shell=C)
    m.bell(-74, 20.5, 11, 5, 8, shell=C)
    m.nav(40, 38, -65)
    m.ink(m.rect(29, 33, -1, 5), "orange")
    m.ink(m.rect(29, 30, -1, 5), "orange2")
    m.barrel(34, 52, 29, 10, 1.8, sleeve="gunmetal2", hot="lamp_amber")
    m.pad(-57, 0, 5.0, 22.4)
    m.lamp(33, -33, "lamp_amber", 0.6)
    m.anchor("door", 33, -12)
    m.anchor("seat", 42, 0)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-33, 17), (-10, 17), (13, 17)])
    settle(m)
    return shrink(m, 0.9)


def sojourn():
    m = Hull(156, 84, 46, 0.68)
    R, B, S = "red2", "brass", "radiator"
    # long tapering liner hull
    st = [
        (-62, 7, 7, 13, 20),
        (-44, 13, 3, 13, 27),
        (-14, 15, 2, 13, 29),
        (14, 12, 3, 12, 25),
        (42, 7.5, 5, 11, 18),
        (66, 2.6, 8, 10.5, 13.4),
        (75, 0.7, 9.6, 10.3, 11),
    ]
    m.loft(st, R, top=2.2, bot=2.2)
    m.paint(np.abs(m.Z - 12) < 0.9, B, only=(R,))
    m.paint((m.Z < 10), "ivory", only=(R,))
    m.paint((np.abs(np.mod(m.X, 9) - 4.5) < 0.4) & (m.Z < 10), B, only=("ivory",))
    m.paint(m.X > 64, B)
    m.sheet(m.rect(28, 64, -1, 1.0), B, 1)
    for k, x in enumerate((44, 38, 32)):
        m.paint((np.abs(m.X - x - (m.Z - 12) * 0.5) < 0.7) & (m.Z > 12), B, only=(R,))
    # sweeping crescent wings with teardrop pods
    wing = [(20, 9), (2, 28), (-22, 38), (-50, 41), (-40, 33), (-28, 24), (-22, 9)]
    m.prism(wing, 8, 12.5, R, bevel=1.6, under=1.6, trim=B, tw=1.4)
    d = m.dist(wing)
    m.ink((d > 4) & (d < 5), B)
    m.loft(
        [(-58, 1, 11, 11.5, 12), (-46, 4, 6, 11, 16), (-28, 5.2, 5, 11, 17), (-10, 3.6, 7, 11, 15), (6, 0.7, 10.4, 11, 11.6)],
        "ivory",
        yc=37,
        top=2,
        bot=2,
    )
    bands(m, (-40, -20), 0.9, B, ("ivory",))
    m.bell(-62, 37, 11.4, 3.4, 8, shell=B)
    # grand observation dome and promenade windows
    ball(m, -14, 0, 25, 11, "glass", yside=False)
    q = (m.X + 14) ** 2 + m.Y**2 + (m.Z - 25) ** 2 <= 121
    an = np.arctan2(m.Y, m.X + 14)
    m.paint(q & (np.mod(an + np.pi / 8, np.pi / 4) < 0.13) & (m.Z > 26), B)
    ring(m, -14, 0, 26, 11.2, 1.2, B, "z", False)
    m.paint(q & (np.abs(m.Z - 31) < 0.5), B)
    m.paint(q & (m.Z > 27.5) & (m.Z < 30) & (np.mod(np.floor(m.X + m.Y), 6) == 1), "window")
    ball(m, -14, 0, 36.5, 1.4, "lamp_amber", yside=False)
    for z in (15.5, 19):
        m.paint(
            (np.abs(m.Z - z) < 0.8) & (m.AY > 4) & (m.X > -46) & (m.X < 30) & (np.mod(np.floor(m.X / 1.65), 3) < 2), "window", only=(R,)
        )
    m.canopy([(8, 6, 18, 20, 26), (16, 7, 17, 19, 27), (26, 5.4, 14, 16.5, 22.5), (35, 2, 12, 14, 16.5)], B, bows=(16, 25))
    # tail
    m.fin([(-30, 22), (-54, 45), (-68, 45.5), (-62, 30), (-58, 16)], 0, 0, 2.2, R, trim=B, tw=1.4)
    m.fin([(-38, 14), (-60, 30), (-68, 30), (-60, 14)], 9, 0.45, 1.8, R, trim=B, tw=1.3)
    m.bell(-72, 0, 13, 6.4, 11, shell=B)
    m.bell(-67, 9.5, 11, 3.6, 8, shell=B)
    m.nav(-46, 40, -62)
    m.ink((d > 1) & (m.x2 > -14) & (m.x2 < -6) & (m.a2 > 16), "orange")
    m.ink((d > 1) & (m.x2 > -14) & (m.x2 < -12) & (m.a2 > 16), "orange2")
    m.barrel(24, 46, 9, 8, 1.5, mat=B, sleeve="gunmetal2", hot="lamp_amber")
    m.pad(-38, 0, 5.0, 26.4)
    m.lamp(12, -14, "lamp_amber", 0.6)
    m.anchor("door", 12, -16)
    m.anchor("seat", 27, 0)
    m.anchor("tractor", 0, 0)
    cargo(m, [(-44, 10), (-28, 12), (4, 10)])
    settle(m)
    return shrink(m, 0.98)


def outrider():
    m = fine_crews.outrider()
    m.ink(m.rect(-31, -28.5, -1, 2.6), "orange")
    m.anchor("seat", 15, 0)
    m.anchor("door", -6, -13)
    m.anchor("tractor", 30, 0)
    cargo(m, [(-28, 6), (-18, 6)])
    settle(m)
    return m


def gaff():
    m = fine_crews.gaff()
    m.ink(m.rect(-6, -3.5, -1, 6), "orange")
    m.anchor("seat", 12, 0)
    m.anchor("door", -4, -14)
    m.anchor("tractor", 34, 0)
    cargo(m, [(-26, 6), (-14, 7)])
    settle(m)
    return shrink(m, 0.97)


MODELS = {
    "vx_ship_barnacle": barnacle,
    "vx_ship_stevedore": stevedore,
    "vx_ship_sojourn": sojourn,
    "vx_ship_outrider": outrider,
    "vx_ship_gaff": gaff,
}
