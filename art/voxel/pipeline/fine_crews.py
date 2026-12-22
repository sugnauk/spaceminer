"""Ships of the crews outside the big fleets, in the fine style (fine_kit.py):
police, pirates and bounty hunters. Run from the repo root:

    python3 art/voxel/pipeline/fine_crews.py [name ...]

  police    white, blue and navy with a chequer band and red and blue lights
    vx_police_outrider    S  interceptor with a push bumper
    vx_police_exciseman   S  customs inspector, a scanning hoop at the bow
    vx_police_bailiff     M  enforcer: restraint clamps and a cell block
    vx_police_truncheon   M  riot gunship behind a split ram shield
    vx_police_magistrate  L  command cutter carrying six patrol ships
  pirates   black and rust, war red, bone; fire in the engines, a small skull
    vx_pirate_gaff        S  raider built from stolen parts, a bone hook prow
    vx_pirate_flenser     S  cutter with a saw nose and scythe wings
    vx_pirate_grapnel     M  boarder: two hulls, jaws and a harpoon
    vx_pirate_marlinspike M  gunship slung between two gun booms
    vx_pirate_undertow    L  breaker: cutting jaws and an open strip bay
    vx_pirate_gallowglass L  mothership with broadsides and radiator sails
  hunters   gunmetal and bronze, amber light
    vx_hunter_headsman    M  axe-blade bow, captives in lit cages

Angus picked these from pictures: strong shapes that could be real ships,
never a literal skull or monster. Which crew flies what, and how big it is
drawn, is CREWS in godot/src/factions/faction_style.gd.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import fine_wear  # noqa: E402
import voxlib as V  # noqa: E402
from fine_kit import Hull, SKULL  # noqa: E402

FIRE = ("fire_deep", "fire_orange", "fire_yellow", "fire_white")


# ------------------------------------------------------------- shared parts


def ring(m, x, y, z, R, r, mat, ax='z', yside=True):
    """Torus."""
    yy = m.AY if yside else m.Y
    p = (m.X - x, yy - y, m.Z - z)
    i = {'x': 0, 'y': 1, 'z': 2}[ax]
    o = [p[k] for k in range(3) if k != i]
    q = np.sqrt((np.hypot(o[0], o[1]) - R) ** 2 + p[i] ** 2) <= r
    m.fill(q, mat)
    return q


def ball(m, x, y, z, r, mat, yside=True, **k):
    yy = m.AY if yside else m.Y
    q = (m.X - x) ** 2 + (yy - y) ** 2 + (m.Z - z) ** 2 <= r * r
    m.fill(q, mat, **k)
    return q


def claw(m, x, y, z, L, mat, tip, curl=1.0, r=2.6, yside=True):
    """Curved talon reaching forward, curling to the centre line."""
    n = 9
    P = []
    for i in range(n + 1):
        t = i / n
        P.append((x + L * np.sin(t * 1.45) / np.sin(1.45), y + 3.0 * np.sin(t * np.pi) - curl * L * 0.42 * t**2.2, z - 1.5 * t))
    for i in range(n):
        ra = r * (1 - i / n * 0.8)
        m.tube(P[i], P[i + 1], ra, tip if i >= n - 3 else mat, r2=r * (1 - (i + 1) / n * 0.8), yside=yside)


def bands(m, xs, w, mat, only, z0=0):
    for x in xs:
        m.paint((np.abs(m.X - x) < w) & (m.Z > z0), mat, only=only)


def lightbar(m, x, y1, z, w=1.6, h=2.0):
    q = (np.abs(m.X - x) < w) & (m.AY < y1) & (m.Z > z) & (m.Z < z + h)
    m.fill(q, "gunmetal2")
    q = (np.abs(m.X - x) < w * 0.8) & (m.AY < y1) & (m.AY > 1) & (m.Z > z + 0.5) & (m.Z < z + h + 0.6)
    m.fill(q & (m.Y > 0), "lamp_red")
    m.fill(q & (m.Y < 0), "lamp_blue")
    m.fill((np.abs(m.X - x) < w) & (m.AY < 0.9) & (m.Z > z) & (m.Z < z + h + 0.6), "lamp_white")


def chequer(m, mask, s=1.5):
    k = np.mod(np.floor(m.x2 / s) + np.floor(m.a2 / s), 2) == 0
    m.ink(mask, "blue2")
    m.ink(mask & k, "helix_white")


def teeth(m, x, ys, z, L=4, r=1.6, mat="ivory"):
    for y in ys:
        m.tube((x, y, z), (x + L, y * 0.96, z - 1), r, mat, r2=0.3)


def settle(m):
    """Drop loose crumbs: keep only what is joined to the main body."""
    o = np.pad(m.g != 0, 1)
    at = np.argwhere(o)
    seed = at[np.argmin(np.abs(at - np.array(o.shape) / 2).sum(1))]
    s = np.zeros_like(o)
    s[tuple(seed)] = True
    n = 0
    while s.sum() != n:
        n = s.sum()
        for _ in range(6):
            t = s.copy()
            for ax in range(3):  # corners count as joined
                t |= np.roll(t, 1, ax) | np.roll(t, -1, ax)
            s = t & o
    m.g[~s[1:-1, 1:-1, 1:-1]] = 0


# ------------------------------------------------------------------ police


def outrider():
    m = Hull(96, 66, 30)
    W, B, N = "helix_white", "blue", "corv_navy"
    wing = [(6, 6), (-2, 16), (-14, 27), (-20, 31), (-34, 31), (-32, 20), (-33, 6)]
    m.prism(wing, 3.5, 7.5, N, bevel=1.4, under=1.4)
    m.prism([(2, 8), (-3.5, 15), (-14, 25), (-29, 25), (-28, 18), (-29, 8)], 6, 8.6, W, bevel=1, trim="radiator")
    d = m.dist([(2, 8), (-3.5, 15), (-14, 25), (-29, 25), (-28, 18), (-29, 8)])
    chequer(m, (d > 1.2) & (m.x2 < -19) & (m.x2 > -25))
    m.ink((d > 1.2) & (m.x2 < -26), B)
    m.loft(
        [(-38, 8, 1, 6, 12), (-24, 10, 0.5, 6, 14), (0, 10, 0.5, 6, 14), (18, 8, 1, 6, 12.5), (32, 5.4, 2, 5.6, 9.4), (41, 3.6, 3, 5, 7.4)],
        W,
        top=2.8,
        bot=2.4,
    )
    m.paint((np.abs(m.Z - 6) < 1.2) & (m.X > -36), B, only=(W,))
    m.paint(m.Z < 4, N, only=(W,))
    m.sheet(m.dist([(40, 0), (39, 2.6), (30, 4.6), (24, 5.8), (22, 0)]), B, 1, trim=W)
    m.decal(["..#..", "..#..", "#####", ".###.", ".#.#."], 31, 0, "stencil", px=1.2)
    # push bumper
    m.tube((42, 7, 4), (42, 7, 9), 1.1, "gunmetal")
    m.tube((42, -8, 8), (42, 8, 8), 1.1, "gunmetal", yside=False)
    m.tube((42, -8, 4), (42, 8, 4), 1.1, "gunmetal", yside=False)
    m.tube((34, 5, 5), (42, 7, 5), 1.0, "gunmetal")
    m.canopy([(2, 5, 12, 13, 17.5), (9, 6, 10, 12.6, 19), (17, 5.6, 9, 12, 17.5), (26, 3, 7, 10, 12)], W, bows=(9, 18))
    lightbar(m, -3, 7.5, 14.4)
    lightbar(m, -34, 4, 13)
    m.prism([(-8, 3), (-8, 6.5), (-26, 7.5), (-30, 3)], 11, 16, N, bevel=1, trim="radiator")
    m.vent(-26, -12, 3.8, 6.2, slat="steel", step=1)
    # engine pods on the wingtips
    m.loft([(-38, 4, 2, 6.5, 11), (-26, 5, 1.4, 6.5, 12), (-8, 4.4, 2, 6.5, 11), (2, 1.5, 5, 6.5, 8.5)], W, yc=28, top=2.4, bot=2.4)
    bands(m, (-14,), 2.0, B, (W,))
    bands(m, (-34,), 1.2, N, (W,))
    m.bell(-46, 28, 6.6, 4.2, 8, shell="steel2")
    m.bell(-44, 0, 7, 5.4, 7, shell="steel2")
    m.barrel(-2, 24, 13.8, 5, 1.3, sleeve=N, hot="lamp_blue")
    m.prism([(6, 12), (4, 15.6), (-8, 15.6), (-8, 12)], 2, 8, N, bevel=1)
    m.fin([(-22, 8), (-34, 20), (-39, 20), (-38, 8)], 25, 0.2, 1.5, W, trim=B, tip=B, tiph=4)
    m.nav(-20, 32, -37)
    return m


def exciseman():
    """Small customs inspector: a scanning hoop on two arms ahead of a slim hull."""
    m = Hull(108, 72, 36)
    W, B, N = "helix_white", "blue", "corv_navy"
    m.loft([(-38, 6, 2, 8, 14), (-22, 8, 1, 8, 16), (0, 7.6, 1, 8, 16), (16, 5.6, 3, 8, 13.5), (26, 3, 5, 8, 10.5)], W, top=2.6, bot=2.3)
    m.paint((np.abs(m.Z - 8) < 1.2), B, only=(W,))
    m.paint(m.Z < 5, N, only=(W,))
    # hoop
    q = np.hypot(np.hypot(m.X - 24, m.Y) - 26, (m.Z - 9) * 0.8) <= 3.4
    q &= m.X > 0
    m.fill(q, N)
    r = np.hypot(m.X - 24, m.Y)
    m.paint(q & (r > 26.5) & (m.Z > 9), W)
    m.paint(q & (r < 24.4), "cyan")
    m.paint(q & (np.mod(np.floor(np.degrees(np.arctan2(m.Y, m.X - 24)) / 15), 4) == 0) & (r > 26), B)
    q = q & (np.abs(m.Y) < 4) & (m.X > 44)
    m.fill(q, "empty")
    for y in (5.4,):
        m.tube((46, y, 9), (52, y - 1, 9), 1.6, "steel2", r2=0.8)
        ball(m, 51, y - 1, 9, 1.4, "cyan")
    m.tube((-4, 8, 9), (4, 18, 9), 3, N)
    # searchlight nose and dish
    m.tube((24, 0, 8), (31, 0, 8), 3.4, "gunmetal", yside=False)
    m.tube((30.4, 0, 8), (31.4, 0, 8), 2.8, "lamp_white", yside=False)
    m.canopy([(-2, 4.6, 13, 14.6, 19.4), (5, 5.4, 11, 14, 20), (12, 4.4, 9, 12.4, 17), (20, 1.8, 8, 10.4, 12)], W, bows=(5, 12))
    lightbar(m, -7, 7, 15.6)
    m.tube((-20, 0, 15), (-20, 0, 20), 2, N, yside=False)
    m.tube((-20, 0, 20), (-20, 0, 23), 3, W, r2=8, yside=False)
    m.tube((-20, 0, 22.4), (-20, 0, 23.2), 6.4, N, yside=False)
    m.tube((-20, 0, 22), (-20, 0, 26), 0.8, "cyan", yside=False)
    w = [(-14, 6), (-24, 22), (-34, 32), (-42, 33), (-38, 20), (-36, 6)]
    m.prism(w, 5, 9, W, bevel=1.4, under=1.4, trim=N)
    d = m.dist(w)
    chequer(m, (d > 1.6) & (m.a2 > 12) & (m.a2 < 18))
    m.ink((d > 1.6) & (m.a2 > 25), B)
    m.fin([(-30, 9), (-42, 24), (-46, 24), (-42, 8)], 28, 0.15, 1.5, W, trim=B, tip=B, tiph=4)
    m.bell(-46, 0, 8, 5, 8, shell="steel2")
    m.bell(-46, 17, 7, 3.4, 8, shell="steel2")
    m.nav(-37, 30, -37)
    m.anchor("muzzle", 51, 4.4)
    m.anchor("muzzle", 51, -4.4)
    return m


def bailiff():
    m = Hull(128, 88, 40, 0.58)
    W, B, N = "helix_white", "blue", "corv_navy"
    base = [(30, 0), (30, 12), (22, 20), (10, 26), (-26, 30), (-46, 26), (-54, 16), (-54, 0)]
    m.prism(base, 1, 13, N, bevel=2, under=3)
    for x0, x1, yo in ((8, 26, 20), (-14, 6, 27.5), (-36, -16, 29)):
        p = [(x1, 8), (x1, yo - 6 if x1 > 20 else yo - 2), (x1 - 3, yo - 3 if x1 > 20 else yo), (x0, yo + (3.5 if x1 > 20 else 0)), (x0, 8)]
        m.prism(p, 8, 16, W, bevel=1.6, trim="radiator")
    m.ink(m.rect(-36, 6, 24, 25.6), B)
    chequer(m, m.rect(-36, 6, 20, 23.4), 1.65)
    # cell block: barred windows with warm light
    m.prism([(6, 0), (6, 10), (3, 13), (-34, 13), (-38, 9), (-38, 0)], 13, 24, W, bevel=2, trim=B)
    for x in np.arange(-32, 3, 7):
        q = (np.abs(m.X - x) < 2.4) & (m.Z > 17) & (m.Z < 21.4) & (m.AY < 13.4)
        m.paint(q & (m.AY > 12), "window")
        m.paint(q & (m.AY > 12) & (np.mod(np.floor(m.X / 0.55), 3) == 0), "gunmetal2")
        t = (np.abs(m.x2 - x) < 2.2) & (m.a2 > 3) & (m.a2 < 9)
        m.cut(t, 2, "window_dim")
        m.sheet(t & (np.mod(np.floor(m.x2 / 0.55), 3) == 0), "steel", 1)
    lightbar(m, -1, 10, 23.6, 1.8, 2.2)
    lightbar(m, -35, 8, 23.4, 1.6, 2)
    # bridge
    m.prism([(38, 0), (38, 5), (32, 11), (8, 12), (8, 0)], 10, 19, W, bevel=1.8, trim=B)
    m.canopy([(16, 7, 18, 19, 24), (24, 8, 16, 18, 25), (33, 6, 13, 16, 21), (40, 3, 11, 13, 15.5)], N, bows=(24, 32))
    # great restraint clamps
    m.prism([(20, 15), (24, 28), (34, 33), (46, 32), (46, 26), (37, 26), (31, 22), (30, 13)], 4, 13, W, bevel=1.6, under=1.5, trim=B)
    m.tube((30, 26, 8), (30, 26, 16), 4, "gunmetal")
    m.tube((30, 26, 15), (30, 26, 17), 2.4, "steel")
    m.tube((14, 18, 17), (36, 28, 14), 1.4, "bare_metal")
    claw(m, 44, 30, 8.5, 16, "gunmetal", "steel", 1.1, 4.0)
    for y in (24.0,):
        ball(m, 52, y + 3.5, 9.5, 1.8, "cyan")
    # turret
    m.tube((-46, 0, 13), (-46, 0, 20), 7, N, yside=False)
    m.tube((-46, 0, 20), (-46, 0, 21.4), 5.6, "steel", yside=False)
    m.tube((-46, 2.4, 19), (-28 + 4, 2.4, 26.4), 1.0, "gunmetal")
    # engines
    m.loft([(-58, 5.5, 3, 10, 17), (-44, 7, 1.5, 10, 18.6), (-24, 6, 3, 10, 17), (-12, 2, 8, 10, 13)], W, yc=34, top=2.4, bot=2.4)
    bands(m, (-28,), 2.2, B, (W,))
    bands(m, (-52,), 1.4, N, (W,))
    m.bell(-66, 34, 10, 5.4, 8, shell="steel2")
    m.bell(-62, 8.5, 8, 5.6, 8, shell="steel2")
    m.nav(-20, 40, -54)
    m.mast(-38, 5, 7, "lamp_blue")
    for s in (1, -1):
        m.anchor("muzzle", -24, 2.4 * s)
        m.anchor("muzzle", 52, 27.5 * s)
    return m


def truncheon():
    """Medium riot gunship: a curved ram shield on two pistons, stun prongs, heavy shoulders."""
    m = Hull(124, 96, 42, 0.58)
    W, B, N = "helix_white", "blue", "corv_navy"
    m.loft([(-44, 9, 2, 10, 19), (-24, 12, 1, 10, 22), (4, 11, 1, 10, 21), (22, 7, 3, 10, 17)], N, top=3, bot=2.4)
    # shield: two crescent halves with a gap, chevrons, crackling prongs
    r = np.hypot(m.x2 + 4, m.a2)
    an = np.degrees(np.arctan2(m.a2, m.x2 + 4))
    band = (r > 42) & (r < 51) & (an < 62) & (an > 7)
    d2 = np.minimum(np.minimum(r - 42, 51 - r), np.minimum((62 - an) * 0.8, (an - 7) * 0.8))
    hi = 19 - np.maximum(2 - d2, 0)
    lo = 1 + np.maximum(2 - d2, 0)
    m.fill(band[:, :, None] & (m.Z < hi[:, :, None]) & (m.Z > lo[:, :, None]), W)
    m.ink(band & (r > 48.4), "bare_metal")
    m.ink(band & (r < 43.4), N)
    chequer(m, band & (r > 44.4) & (r < 47.7), 1.65)
    m.paint((np.abs(m.Z - 10) < 2) & (band & (r > 49))[:, :, None], B)
    m.tube((18, 3, 10), (56, 3, 10), 1.6, "steel2", r2=0.8)
    ball(m, 56, 3, 10, 1.8, "cyan")
    for a in (14, 34):
        m.tube((6, 8 + a * 0.12, 10), (-4 + 43 * np.cos(np.radians(a)), 43 * np.sin(np.radians(a)), 10), 2.3, "bare_metal")
        m.tube((4, 8 + a * 0.12, 10), (20, 8 + a * 0.36, 10), 3.6, "gunmetal")
    # shoulders with stacked launchers
    s = [(10, 10), (6, 26), (-6, 34), (-30, 36), (-40, 28), (-36, 10)]
    m.prism(s, 4, 15, W, bevel=2, under=2, trim=B, tw=1.2)
    m.prism([(2, 17), (0, 26), (-20, 28), (-22, 17)], 14, 21, N, bevel=1.4, trim=W)
    for y in (19.5, 24):
        for z in (18,):
            m.tube((-6, y, z), (3, y, z), 1.9, "gunmetal")
            m.tube((2, y, z), (3.4, y, z), 1.2, "cyan")
    chequer(m, m.rect(-34, -25, 18, 32) & (m.dist(s) > 2), 1.65)
    m.loft([(-14, 6, 18, 21, 27), (0, 8, 15, 20, 28.5), (14, 6.6, 12, 17, 24), (26, 2.6, 9, 12, 15)], W, top=2.3)
    m.paint((np.abs(m.Z - 20.6) < 1.6) & (m.X > 2), "glass", only=(W,))
    m.paint((np.abs(m.Z - 20.6) < 0.5) & (m.X > 4), "cyan", only=("glass",))
    lightbar(m, -10, 8.4, 26.4, 1.8, 2.2)
    m.prism([(-18, 0), (-18, 8), (-40, 9), (-43, 0)], 19, 25, W, bevel=1.5, trim=B)
    lightbar(m, -36, 7, 24.6, 1.6, 2)
    m.fin([(-26, 14), (-46, 33), (-54, 34), (-48, 13)], 17, 0.4, 1.9, W, trim=B, tip=B, tiph=5)
    m.bell(-56, 7.5, 10, 5.8, 15, shell="steel2")
    m.bell(-52, 24, 9, 5, 16, shell="steel2")
    m.nav(-22, 34, -43)
    for s in (1, -1):
        m.anchor("muzzle", 56, 3 * s)
        m.anchor("muzzle", 3, 21.7 * s)
    return m


def magistrate():
    """Large police command cutter: a forked spearhead with patrol ships docked along its flanks."""
    m = Hull(164, 104, 48, 0.72)
    W, B, N = "helix_white", "blue", "corv_navy"
    base = [(30, 0), (30, 6), (46, 7), (76, 12), (74, 16), (46, 24), (20, 28), (-20, 30), (-50, 26), (-62, 16), (-62, 0)]
    m.prism(base, 3, 17, N, bevel=2.6, under=4)
    pl = [(72, 12.6), (71, 15), (45, 22.4), (20, 26), (8, 26.4), (8, 9), (46, 9.4)]
    m.prism(pl, 14, 20, W, bevel=1.8, trim=B, tw=1.2)
    p2 = [(5, 8), (5, 26.4), (-20, 27.6), (-48, 24), (-56, 15), (-56, 8)]
    m.prism(p2, 14, 20, W, bevel=1.8, trim=B, tw=1.2)
    chequer(m, m.rect(-40, 2, 19.6, 24), 1.8)
    m.ink((m.dist(pl) > 2.4) & (np.abs(m.x2 - 30) < 4), B)
    m.vent(12, 20, 13, 22, slat="steel2", step=1.2)
    m.fill((m.X > 30) & (m.X < 70) & (m.AY < 7.8 + np.maximum(m.X - 46, 0) * 0.15) & (m.AY > 6) & (np.abs(m.Z - 10) < 1.4), "cyan", only_solid=True)
    m.tube((26, 0, 10), (42, 0, 10), 4, "steel2", yside=False)
    m.tube((40, 0, 10), (43, 0, 10), 2.8, "cyan", yside=False)
    # citadel
    m.prism([(20, 0), (20, 5), (10, 11), (-36, 12), (-44, 8), (-44, 0)], 17, 28, W, bevel=2.2, trim=B)
    m.paint((np.abs(m.Z - 23) < 1.2) & (m.X < 16) & (np.mod(np.floor(m.X / 1.8), 3) < 2), "window", only=(W,))
    m.prism([(8, 0), (8, 5), (2, 9), (-14, 9), (-18, 0)], 28, 37, N, bevel=1.4, trim=W)
    m.paint((np.abs(m.Z - 32.6) < 1.4) & (m.X > -10), "glass", only=(N,))
    m.paint((np.abs(m.Z - 32.6) < 0.5) & (m.X > -10), "cyan", only=("glass",))
    lightbar(m, -5, 9, 36.6, 2, 2.6)
    lightbar(m, -40, 8, 27.6, 1.8, 2.4)
    m.mast(-14, 4, 8, "lamp_blue")
    m.tube((-28, 0, 27), (-28, 0, 32), 6, N, yside=False)
    m.tube((-28, 2.6, 31), (-6, 2.6, 31), 1.3, "gunmetal")
    # three little patrol ships a side on docking arms
    for x in (18, -8, -34):
        m.tube((x, 26, 10), (x, 38, 10), 1.8, "steel2")
        m.loft([(x - 9, 3, 6, 10, 14), (x - 2, 3.8, 6, 10, 15), (x + 5, 2.6, 7, 10, 13.4), (x + 11, 0.8, 8.6, 10, 11.2)], W, yc=40)
        m.prism([(x + 2, 42), (x - 5, 49), (x - 10, 49), (x - 8, 42)], 8, 10.6, B, bevel=0.6)
        m.prism([(x + 2, 38), (x - 5, 32), (x - 10, 32), (x - 8, 38)], 8, 10.6, B, bevel=0.6)
        m.paint((m.X > x) & (m.X < x + 6) & (m.AY > 36) & (m.Z > 12), "glass", only=(W,))
        m.fill((np.abs(m.X - x + 3) < 0.9) & (np.abs(m.AY - 40) < 2.2) & (m.Z > 14.4) & (m.Z < 16.2), "lamp_red")
        m.fill((np.abs(m.X - x + 3) < 0.9) & (m.AY > 40) & (m.AY < 42.2) & (m.Z > 14.4) & (m.Z < 16.2), "lamp_blue")
        m.fill((np.abs(m.X - x + 9.4) < 0.9) & (np.hypot(m.AY - 40, m.Z - 10) < 2.2), "engine")
    m.fin([(-38, 18), (-62, 40), (-72, 41), (-64, 16)], 20, 0.25, 2.2, W, trim=B, tip=B, tiph=6)
    m.bell(-76, 7.5, 11, 6.6, 18, shell="steel2")
    m.bell(-72, 20.5, 11, 5, 18, shell="steel2")
    m.nav(-46, 24, -60)
    for s in (1, -1):
        m.anchor("muzzle", -6, 2.6 * s)
        m.anchor("muzzle", 74, 13 * s)
    return m


# ----------------------------------------------------------------- pirates


def gaff():
    m = Hull(100, 72, 34)
    K, I, R, G = "war_gun2", "ivory", "war_red", "gunmetal"
    m.loft([(-36, 9, 1, 6, 13), (-20, 11, 0.5, 6, 15), (0, 10, 0.5, 6, 14.5), (16, 7.5, 1, 6, 12), (30, 4, 2, 5.6, 9)], K, top=2.6, bot=2.2)
    # bone hook prow, off centre
    P = [(26, 0, 6), (35, 3, 7), (43, 2, 7.6), (47, -4, 7.4), (45, -10, 7), (39, -13, 6.6), (35, -12, 6.4)]
    for i in range(6):
        m.tube(P[i], P[i + 1], 3.4 * (1 - i * 0.13), I if i > 0 else "steel2", r2=3.4 * (1 - (i + 1) * 0.14), yside=False)
    # unmatched wings: a scythe to port, a stolen white wing to starboard
    port = [(12, 6), (4, 20), (14, 33), (-6, 30), (-22, 24), (-28, 14), (-26, 6)]
    d = m.dist(port, False)
    q = d > 0
    m.prism(port, 3.5, 8, G, bevel=1.3, under=1.2, trim=I, tw=1.0, both=False)
    m.ink(q & (d > 3) & (np.abs(m.x2 + m.y2 * 0.4 - 2) < 2.2), R)
    star = [(6, -6), (-4, -18), (-14, -27), (-30, -27), (-28, -6)]
    m.prism(star, 3.5, 8, "helix_white2", bevel=1.3, under=1.2, trim="steel2", tw=1.0, both=False)
    d2 = m.dist(star, False)
    m.ink((d2 > 2) & (np.abs(m.x2 + 20) < 2), "helix_cyan")
    m.ink((d2 > 2) & (np.abs(m.x2 + 12) < 2.4), "rusty")
    for y in (-10, -15, -20):
        m.ink((np.abs(m.x2 + 20 + (m.y2 - y) * 0.6) < 4) & (np.abs(m.y2 - y) < 0.7) & (d2 > 1), "soot")
    m.prism([(-2, 2), (-2, 6), (-26, 8.5), (-32, 4), (-32, 2)], 12, 17, G, bevel=1.2, trim="steel2")
    m.sheet(m.rect(-30, -9, -1, 6.4), K, 1)
    m.decal(SKULL, -19, 0, "ivory", px=0.9, dark="soot")
    m.canopy([(-2, 4.4, 12, 13, 17.6), (6, 5.4, 10, 12.6, 19), (15, 4.6, 8, 11.6, 16.6), (23, 2, 7, 9.4, 11)], R, bows=(6, 14), glass="glass")
    m.paint((m.X > 5) & (m.X < 19) & (m.AY > 2) & (m.AY < 4.5) & (m.Z > 14), "ember", only=("glass", "engine_dim"))
    teeth(m, 24, (3.2, -3.2, 5.2, -5.2), 4.4, 4, 1.2)
    for a in (5, -6, -15):
        m.tube((a, 9.5, 8), (a + 3, 14, 13), 1.0, I, r2=0.3)
    m.barrel(2, 28, 13, 6, 1.5, hot="lamp_red_dim")
    m.prism([(8, 11.4), (6, 15), (-6, 15), (-6, 11.4)], 2, 9, "rusty", bevel=1)
    m.fin([(-18, 13), (-28, 26), (-32, 23), (-34, 30), (-39, 24), (-38, 12)], 4.5, 0.3, 1.4, R, trim=K)
    # one huge engine, one small
    m.tube((-38, 14, 8), (-14, 14, 8), 6.6, "rusty", yside=False)
    m.tube((-14, 14, 8), (-9, 14, 8), 6.6, "dark", r2=4, yside=False)
    for x in (-34, -26, -18):
        m.tube((x, 14, 8), (x + 1.4, 14, 8), 7.2, "steel2", yside=False)
    m.tube((-46, 14, 8), (-38, 14, 8), 6.4, "gunmetal", yside=False)
    for r, c in ((5, "rust_halo"), (4, "fire_orange"), (2.4, "fire_yellow")):
        m.fill((np.abs(m.X + 46) < 1.2) & (np.hypot(m.Y - 14, m.Z - 8) < r), c)
    m.tube((-44, -12, 7), (-24, -12, 7), 3.8, "steel2", yside=False)
    for r, c in ((3, "fire_orange"), (1.6, "fire_yellow")):
        m.fill((np.abs(m.X + 44) < 1.2) & (np.hypot(m.Y + 12, m.Z - 7) < r), c)
    m.bell(-43, 0, 7, 4.6, 7, glow=("fire_deep", "fire_orange", "fire_yellow", "fire_white"))
    m.nav(-12, 24, -37)
    m.anchor("engine", -46, 14)
    m.anchor("engine", -44, -12)
    return m


def flenser():
    """Small pirate cutter: a sawfish blade for a nose, scythe wings swept forward."""
    m = Hull(112, 76, 32)
    K, I, R, G = "war_gun2", "ivory", "war_red", "gunmetal"
    m.loft([(-40, 6, 2, 7, 13), (-22, 8.5, 1, 7, 15.5), (-2, 8, 1, 7, 15), (14, 5.6, 2, 7, 12.5), (24, 3.4, 3, 6.8, 10)], K, top=2.4, bot=2.2)
    # saw: a long plate with bone teeth both sides
    m.prism([(54, 0), (52, 2.2), (40, 3.4), (18, 4.4), (18, 0)], 5, 8.6, "steel2", bevel=1.2, under=1)
    m.ink(m.rect(20, 52, -1, 1.1), R)
    for x in (23, 29, 35, 41, 47):
        m.tube((x, 3.2, 6.8), (x + 2.6, 8.4 - (x - 23) * 0.09, 6.6), 1.7, I, r2=0.3)
    m.tube((52, 0, 6.8), (55.5, 0, 6.8), 1.6, I, r2=0.3, yside=False)
    # scythes
    w = [(-10, 6), (-16, 16), (-14, 28), (-4, 34), (14, 36.5), (28, 34), (12, 31.5), (4, 26), (2, 17), (8, 6)]
    m.prism(w, 4, 9, G, bevel=1.6, under=1.4)
    d = m.dist(w)
    m.ink((d > 0) & (d < 2.0) & (m.a2 - 24 < (m.x2 + 4) * 1.2) & (m.a2 > 9), I)
    m.prism([(-11, 9), (-13, 17), (-11, 25), (-4, 29), (-2, 24), (-3, 16), (0, 9)], 8, 11, R, bevel=1, trim=K)
    m.canopy([(-6, 3.6, 12, 13.6, 18), (1, 4.6, 11, 13.4, 19), (9, 3.8, 9, 12, 16), (16, 1.6, 8, 10, 11.6)], I, bows=(1, 8))
    m.paint((m.X > 2) & (m.X < 14) & (m.Z > 14) & (m.AY > 1.4), "ember", only=("glass", "engine_dim"))
    m.sheet(m.rect(-36, -9, -1, 6), K, 1)
    m.decal(SKULL, -21, 0, I, px=0.8, dark="soot")
    m.barrel(-6, 20, 20.5, 7, 1.4, hot="lamp_red_dim")
    m.fin([(-20, 13), (-32, 27), (-35, 24), (-39, 30), (-44, 24), (-40, 12)], 4, 0.35, 1.4, R, trim=K)
    for x in (-30, -20):
        m.tube((x, 8, 8), (x - 3, 14, 10), 1.1, I, r2=0.3)
    m.bell(-48, 0, 7.4, 6.2, 9, glow=FIRE)
    m.bell(-43, 10.5, 7, 3.2, 8, glow=FIRE)
    m.nav(-10, 28, -39)
    return m


def grapnel():
    m = Hull(132, 86, 40, 0.58)
    K, I, R, G = "war_gun2", "ivory", "war_red", "gunmetal"
    # two mismatched hulls, bridged
    m.loft([(-50, 7, 2, 9, 17), (-30, 9.5, 1, 9, 20), (0, 10, 1, 9, 20), (22, 8, 2, 8.6, 17), (38, 4.5, 4, 8, 12.5)], K, yc=24, top=3.2, bot=2.4)
    m.paint((m.Y < 0) & (m.X < 8) & (m.X > -30) & (m.Z > 14), "atlas_green2", only=(K,))
    m.paint((m.Y > 0) & (m.X < -4) & (m.X > -28) & (m.Z > 15), "rusty", only=(K,))
    bands(m, (-32, -14, 6), 1.0, "steel2", (K, "atlas_green2", "rusty"))
    m.prism([(4, 0), (4, 18), (-34, 18), (-40, 10), (-40, 0)], 4, 13, G, bevel=1.5, under=2, trim="steel2")
    # jaws with bone teeth
    m.prism([(34, 18), (30, 30), (42, 34), (56, 28), (62, 17), (54, 20), (44, 23), (40, 18)], 3, 12, K, bevel=1.6, under=1.6, trim=R, tw=1.2)
    for x, y in ((58, 20), (52, 21.5), (46, 23.5), (41, 22)):
        m.tube((x, y, 7), (x + 1, y - 7, 6.4), 1.9, I, r2=0.4)
    ball(m, 36, 25, 12, 4, "steel2")
    # boarding harpoon and tube on a rail between the hulls
    m.tube((-20, 0, 15), (24, 0, 15), 4.6, "steel2", yside=False)
    for x in np.arange(-16, 22, 6):
        m.tube((x, 0, 15), (x + 1.6, 0, 15), 5.4, "hazard" if int(x) % 12 else "hazard_k", yside=False)
    m.tube((24, 0, 15), (44, 0, 14), 2.0, "bare_metal", yside=False)
    m.tube((44, 0, 14), (56, 0, 13.6), 4.2, I, r2=0.4, yside=False)
    for s in (1, -1):
        m.tube((46, 2 * s, 14), (39, 8 * s, 14), 1.4, I, r2=0.4, yside=False)
    m.tube((-28, -8, 17), (-28, 8, 17), 5, "rusty", yside=False)
    # bridge on the port hull, glowing
    m.loft([(-10, 5, 18, 21, 27), (4, 6.4, 16, 20, 29), (16, 5.4, 14, 18, 26), (25, 2.2, 12, 14, 18)], R, yc=24)
    m.paint((m.X > 4) & (m.Z > 21) & (m.AY > 10), "glass", only=(R,))
    m.paint((np.abs(m.X - 9) < 0.6) & (m.Z > 18) & (m.AY > 14), I, only=("glass",))
    m.paint((m.X > 6) & (np.abs(m.Z - 22.6) < 0.8) & (m.AY > 14), "ember", only=("glass",))
    # spikes, skull, sails
    for x in (-40, -26, -12, 2, 16):
        m.tube((x, 31, 12), (x + 3, 39, 16), 1.4, I, r2=0.3)
    m.sheet(m.rect(-39, -34.8 + 16, -1, 9), K, 1)
    m.decal(SKULL, -6, 24, "ivory", px=0.01)
    m.sheet(m.rect(-38, -16, 19, 29), K, 1)
    m.decal(SKULL, -27, 24, "ivory", px=0.75, dark="soot")
    m.decal(SKULL, -27, -24, "ivory", px=0.75, dark="soot")
    m.fin([(-26, 18), (-42, 38), (-46, 33), (-50, 39), (-55, 30), (-50, 16)], 30, 0.12, 1.6, R, trim=K)
    m.barrel(4, 34, 13.4, 6.4, 1.7, hot="lamp_red_dim")
    m.bell(-60, 24, 9.4, 7, 10, glow=FIRE)
    m.bell(-48, 7, 8.4, 4, 8, glow=FIRE)
    m.nav(-20, 34, -39)
    return m


def marlinspike():
    """Medium pirate gunship: an armoured wedge slung between two long gun booms."""
    m = Hull(132, 92, 40, 0.58)
    K, I, R, G = "war_gun2", "ivory", "war_red", "gunmetal"
    # centre hull: wedge bow over a broad engine room
    m.loft([(-48, 10, 3, 11, 19), (-28, 13, 2, 11, 22), (-4, 12, 2, 11, 21), (18, 8.5, 3, 10.5, 17), (34, 3.6, 5, 10, 13)], K, top=3, bot=2.4)
    m.prism([(36, 0), (34, 3.4), (16, 9.4), (2, 11), (2, 0)], 12, 16.5, G, bevel=1.8, trim=R, tw=1.1)
    # swept shoulders carrying the booms
    sh = [(12, 8), (4, 24), (-2, 30), (-26, 32), (-40, 26), (-36, 9)]
    m.prism(sh, 6, 13, K, bevel=1.8, under=2, trim="steel2", tw=1.0)
    m.prism([(1, 13), (-3, 23), (-14, 25), (-14, 13)], 11, 15, "rusty", bevel=1.2, trim=G)
    m.vent(-31, -19, 14, 23, slat="steel2", step=1.1)
    # booms: long armoured blades, gun in the nose, raked tail
    b = [(44, 30), (40, 36), (14, 39.5), (-34, 39.5), (-52, 43), (-44, 33), (-30, 28), (12, 28)]
    m.prism(b, 4, 14.5, G, bevel=2.2, under=2.2)
    d = m.dist(b)
    m.ink((d > 0) & (d < 2.2) & (m.a2 > 33) & (m.x2 > -6), "bare_metal")
    m.prism([(26, 31), (23, 35), (4, 36.6), (4, 31)], 13, 17, K, bevel=1.2, trim=R, tw=1.0)
    m.prism([(-4, 31), (-4, 36.6), (-28, 36.6), (-28, 31)], 13, 16.5, "olive2", bevel=1.2, trim="steel2")
    m.barrel(36, 62, 32.6, 9.4, 2.2, hot="lamp_red_dim")
    m.barrel(14, 38, 16.5, 9.4, 1.4, hot="lamp_red_dim")
    m.prism([(20, 14), (18, 19), (4, 19), (4, 14)], 5, 12.4, G, bevel=1)
    for x in (18, -16):
        m.tube((x - 6, 10, 12), (x, 29, 10), 1.8, "steel2")
    # hooded bridge with a slit
    m.loft([(-14, 6, 18, 21, 26), (0, 8, 15, 20, 28), (12, 6.6, 13, 17, 24), (23, 2.4, 11, 13.4, 16)], K, top=2.4)
    m.paint((np.abs(m.Z - 20) < 1.3) & (m.X > 2), "ember", only=(K,))
    m.paint((np.abs(np.abs(m.Z - 20) - 1.9) < 0.6) & (m.X > 1), "steel2", only=(K,))
    m.sheet(m.rect(-10, 12, -1, 1.4), R, 1)
    # dorsal turret, one small emblem
    m.tube((-26, 0, 20), (-26, 0, 25.5), 6.4, G, yside=False)
    m.tube((-26, 0, 25), (-26, 0, 27), 4.4, "steel2", yside=False)
    m.tube((-24, 2.2, 25), (-6, 2.2, 27.6), 1.1, "gunmetal2")
    m.sheet(m.rect(-46, -35, -1, 6), K, 1)
    m.decal(SKULL, -40.5, 0, I, px=0.6, dark="soot")
    m.fin([(-30, 13), (-46, 30), (-56, 31), (-50, 12)], 24, 0.3, 1.8, K, trim=R, tw=1.3)
    m.bell(-61, 0, 11, 6.4, 16, glow=FIRE)
    m.bell(-57, 11, 10, 4.4, 14, glow=FIRE)
    m.nav(-20, 37, -47)
    return m


def undertow():
    """Large pirate breaker: two cutting jaws ahead of an open strip bay, crane and deck guns behind."""
    m = Hull(164, 104, 54, 0.76)
    K, I, R, G = "war_gun2", "ivory", "war_red", "gunmetal"
    base = [(22, 0), (24, 18), (18, 28), (-6, 32), (-40, 31), (-58, 24), (-64, 14), (-64, 0)]
    m.prism(base, 3, 18, K, bevel=2.6, under=4)
    # flank armour in salvaged plates
    for x0, x1, c in ((2, 19, G), (-19, 0, "rusty"), (-40, -21, G), (-56, -42, "olive2")):
        y1 = min(np.interp((x0 + x1) / 2, [-58, -40, -6, 18], [25, 31.6, 32, 28]), 32)
        m.prism([(x1, 17), (x1, y1 - 1.5), (x1 - 2, y1), (x0 + 2, y1), (x0, y1 - 1.5), (x0, 17)], 14, 22, c, bevel=1.6, trim="steel2", tw=1.0)
    m.paint((np.abs(m.Z - 9) < 1) & (m.AY > 20) & (m.X < 16) & (np.mod(np.floor(m.X / 1.8), 5) < 2), "window_dim", only=(K,))
    # jaws: thick arms ending in blades
    j = [(12, 16), (16, 30), (32, 40), (54, 42), (72, 32), (76, 20), (66, 27), (52, 31), (40, 29), (30, 21), (26, 14)]
    m.prism(j, 5, 17, K, bevel=2.6, under=2.6)
    d = m.dist(j)
    inner = (m.a2 < 28 + np.clip((m.x2 - 40) * 0.02, 0, 1)) | (m.x2 > 62)
    m.ink((d > 0) & (d < 2.6) & (m.x2 > 28) & inner, "bare_metal")
    m.ink((d > 4.4) & (d < 5.4) & (m.x2 > 26), R)
    m.prism([(24, 24), (33, 36.6), (50, 38.6), (60, 34.6), (48, 34.4), (38, 32), (30, 24)], 15, 20.5, "rusty", bevel=1.3, trim="steel2")
    m.tube((25, 24, 16), (25, 24, 24), 5.4, G)
    m.tube((25, 24, 23), (25, 24, 25.4), 3.2, "steel")
    m.tube((4, 17, 23), (22, 23, 22), 2.2, "gunmetal")
    m.tube((14, 20, 22.6), (36, 32, 21), 1.3, "bare_metal")
    # strip bay: open deck between the jaws, heat inside, wreck plate on rollers
    m.prism([(40, 0), (40, 12), (20, 15), (20, 0)], 2.5, 7, G, bevel=1, under=1)
    m.ink(m.rect(22, 39, -1, 11) & (np.mod(np.floor(m.x2 / 1.8), 2) == 0), "steel2")
    m.chevrons(m.rect(36.6, 40, -1, 12), w=2)
    m.fill((m.X > 14) & (m.X < 25) & (m.AY < 12) & (m.Z > 7) & (m.Z < 16), "empty")
    m.fill((m.X > 13) & (m.X < 15) & (m.AY < 11) & (m.Z > 7) & (m.Z < 15.4), "ember")
    m.fill((m.X > 14) & (m.X < 15.4) & (m.AY < 6) & (m.Z > 8) & (m.Z < 12.4), "fire_orange")
    # bridge set back, one gantry crane, guns
    m.prism([(6, 0), (6, 8), (0, 13), (-28, 14), (-34, 10), (-34, 0)], 18, 28, G, bevel=2, trim="steel2")
    m.prism([(2, 0), (2, 7), (-4, 11), (-20, 11), (-24, 8), (-24, 0)], 28, 36, K, bevel=1.6, trim=R, tw=1.1)
    m.paint((np.abs(m.Z - 31.6) < 1.2) & (m.X > -14), "ember", only=(K,))
    m.sheet(m.rect(-21, -6, -1, 8), K, 1)
    m.decal(SKULL, -13, 0, I, px=0.8, dark="soot")
    m.tube((-44, 0, 18), (-44, 0, 34), 2.6, "ochre2", yside=False)
    m.tube((-44, 0, 33), (-40, -24, 40), 1.8, "ochre2", yside=False)
    m.tube((-40, -24, 40), (-40, -24, 25), 0.6, "steel2", yside=False)
    m.prism([(-37, -21), (-37, -27), (-43, -27), (-43, -21)], 21, 26, "rusty", bevel=0.6, both=False)
    for x in (10, -30):
        m.tube((x, 23.5, 21), (x, 23.5, 25), 4.4, K)
        m.tube((x, 23.5, 24), (x + 13, 25, 25.4), 1.3, "steel2")
    m.prism([(-46, 18), (-58, 38), (-78, 45), (-72, 30), (-62, 18)], 8, 13.5, K, bevel=1.5, under=1.4, trim=R, tw=1.2)
    m.fin([(-44, 20), (-62, 40), (-73, 41), (-66, 18)], 16, 0.3, 2.2, K, trim=R, tw=1.4)
    m.bell(-78, 0, 11, 7, 18, glow=FIRE)
    m.bell(-76, 15, 11, 5.6, 18, glow=FIRE)
    m.nav(-10, 30, -62)
    for s in (1, -1):
        m.anchor("muzzle", 23, 25 * s)
        m.anchor("muzzle", -17, 25 * s)
    return m


def gallowglass():
    m = Hull(158, 84, 64, 0.81)
    K, I, R, G = "war_gun2", "ivory", "war_red", "gunmetal"
    Wd, Wd2 = "rusty", "ochre2"
    # galleon hull out of an old hauler
    m.loft(
        [(-60, 17, 4, 16, 24), (-40, 22, 1, 16, 24), (-8, 23, 0, 15, 22), (24, 18, 1, 14, 21), (46, 10, 4, 13, 20), (60, 2.4, 9, 14, 18)],
        K,
        top=4,
        bot=2.2,
    )
    for z, c in ((8, Wd), (12.5, "steel2"), (17, Wd)):
        m.paint(np.abs(m.Z - z) < 1.3, c, only=(K,))
    m.paint((np.abs(m.Z - 20.5) < 0.8), I, only=(K,))
    dk = [(44, 0), (40, 8), (22, 15), (-8, 19.5), (-38, 18.5), (-38, 0)]
    d = m.dist(dk)
    m.cut(d > 0, 3)
    m.ink(d > 0, "gunmetal")
    m.ink((d > 0) & (np.mod(np.floor(m.a2 / 1.2), 3) == 0), "gunmetal2")
    # broadside gun ports
    for x in np.arange(-30, 30, 10):
        q = (np.abs(m.X - x) < 2.6) & (np.abs(m.Z - 13) < 2.4) & (m.AY > 10)
        m.paint(q, "ember")
        m.paint(q & ((np.abs(np.abs(m.X - x) - 2.4) < 0.5)), I)
        yb = np.interp(x, [-30, -8, 24, 36], [21.5, 22, 17, 13])
        m.tube((x, yb, 13), (x, yb + 7, 13), 1.5, "steel2")
        m.tube((x, yb + 6, 13), (x, yb + 8, 13), 2.0, "gunmetal2")
    # stern castle, two tiers with glowing gallery windows
    m.prism([(-34, 0), (-34, 18), (-40, 21), (-60, 20), (-64, 15), (-64, 0)], 20, 32, Wd, bevel=1.4, trim=I)
    m.prism([(-42, 0), (-42, 14), (-46, 17), (-61, 16), (-64, 12), (-64, 0)], 32, 41, K, bevel=1.4, trim=I)
    for z0, z1 in ((23, 28.5), (34, 38)):
        m.paint((m.Z > z0) & (m.Z < z1) & (np.mod(np.floor((m.X + m.AY) / 1.8), 3) < 2), "window", only=(Wd, K))
    m.decal(SKULL, -53, 0, "ivory", px=1.35, dark="soot")
    # prow: bone ram and figure jaw
    m.tube((52, 0, 16), (77, 0, 25), 3.0, I, r2=0.6, yside=False)
    claw(m, 48, 9, 12, 16, "steel2", I, 0.9, 3)
    teeth(m, 52, (2.5, -2.5, 6.5, -6.5), 9, 5, 1.7)
    # masts with radiator sails swept across the deck
    for x, h, w in ((24, 54, 17), (-4, 62, 23), (-30, 55, 17)):
        m.tube((x, 0, 18), (x, 0, h), 1.7, "steel2", yside=False)
        for zz, ww in ((h - 4, w * 0.72), (h - 22, w)):
            m.tube((x, -ww, zz), (x, ww, zz), 1.1, I, yside=False)
        zt, zb = h - 4, h - 22
        k = (zt - m.Z) / (zt - zb)
        hw = w * (0.72 + 0.28 * k)
        bow = x + 5.5 * np.sin(np.clip(k, 0, 1) * np.pi) * (1 - (m.Y / np.maximum(hw, 1)) ** 2 * 0.5)
        s = (k > 0) & (k < 1) & (m.AY < hw) & (np.abs(m.X - bow) < 0.75)
        m.fill(s, R)
        m.fill(s & (np.mod(np.floor((m.Y + 60) / 4), 3) == 0), "war_red2")
        tr = np.sin(m.Y * 1.7 + x) + np.sin(m.Y * 0.63)
        m.fill(s & (k > 0.9 + 0.05 * tr), "empty")
        if x == -4:
            for r, row in enumerate(SKULL):
                for c, ch in enumerate(row):
                    if ch != '.':
                        m.fill(
                            s & (np.abs(m.Z - (zt - 2.6 - r * 1.0)) < 0.55) & (np.abs(m.Y - (c - 6) * 1.25) < 0.7), "ivory" if ch == '#' else "soot"
                        )
        ball(m, x, 0, h + 0.5, 1.5, "lamp_red", yside=False)
    m.canopy([(28, 5, 17, 18, 22), (34, 6, 17, 18, 24), (41, 4, 16, 17, 21)], I, bows=(34,))
    m.bell(-74, 0, 13, 8, 12, glow=FIRE)
    m.bell(-70, 14, 14, 5.6, 9, glow=FIRE)
    m.nav(-10, 23, -63)
    for s in (1, -1):
        for x in (-20, 0, 20):
            m.anchor("muzzle", x, 27 * s)
    return m


# ----------------------------------------------------------- bounty hunters


def headsman():
    m = Hull(124, 96, 36, 0.55)
    K, B, S, O = "umbra_black2", "ochre2", "steel2", "ochre"
    K = "gunmetal2"
    # double axe blade across the bow, a narrow haft behind
    ax = [(20, 0), (24, 10), (30, 20), (40, 34), (46, 44), (34, 44), (20, 41), (6, 34), (-4, 24), (-2, 12), (0, 0)]
    m.prism(ax, 4, 11, K, bevel=2.4, under=2.4)
    d = m.dist(ax)
    edge = (d > 0) & (d < 2.6) & (m.x2 > 8) & (m.x2 - 20 > (m.a2) * 0.2)
    m.ink(edge, "bare_metal")
    m.ink((d > 5) & (d < 6), "lamp_amber")
    in_ = [(12, 14), (20, 22), (30, 36), (20, 36), (9, 30), (3, 22), (4, 14)]
    m.prism(in_, 9, 13, B, bevel=1.2, trim=S)
    m.vent(8, 18, 24, 30, slat=S, step=1.1)
    m.loft(
        [(-52, 7, 3, 9, 17), (-30, 8.5, 1, 9, 19), (-6, 10, 1, 9, 20), (18, 8, 2, 9, 18), (32, 4.6, 4, 8.6, 13), (41, 1.4, 6.4, 8, 9.6)],
        K,
        top=2.6,
        bot=2.2,
    )
    m.sheet(m.rect(-34, -6, -1, 3.4), B, 1)
    m.ink(m.rect(-34, -6, -1, 1), "lamp_amber")
    # hooded cockpit: a slit visor
    m.loft([(-6, 6, 17, 18, 24), (8, 7.6, 14, 17, 26), (20, 6, 11, 15, 22), (31, 2.4, 9, 11, 14)], B, top=2.2)
    m.paint((np.abs(m.Z - 18.2) < 1.2) & (m.X > 10) & (m.AY < 9), "lamp_amber", only=(B,))
    m.sheet(m.rect(-4, 18, -1, 1.4), K, 1)
    # carbonite-style captive cages on the haft
    for x in (-18, -31):
        m.prism([(x + 5, 8), (x + 5, 17), (x - 5, 17), (x - 5, 8)], 4, 15, K, bevel=1, trim=S)
        q = m.rect(x - 3.6, x + 3.6, 10, 15.6)
        m.cut(q, 3, "cyan_dim")
        m.ink(q & (np.mod(np.floor(m.x2 / 0.55), 4) == 0), S)
        m.paint((np.abs(m.X - x) < 3.6) & (m.Z > 6) & (m.Z < 13) & (m.AY > 16), "cyan")
        m.paint((np.abs(m.X - x) < 3.6) & (m.AY > 16) & (np.mod(np.floor(m.X / 0.55), 4) == 0), S)
    m.barrel(14, 44, 8.5, 6.4, 1.8, sleeve=B, hot="lamp_amber")
    m.tube((-40, 0, 18), (-40, 0, 21), 3, S, yside=False)
    ring(m, -40, 0, 24, 4.4, 0.9, O, 'x', False)
    m.tube((-42, 0, 24), (-34, 0, 24), 0.7, "lamp_amber", yside=False)
    # back-swept tail blades
    m.prism([(-30, 6), (-44, 22), (-60, 28), (-54, 16), (-52, 6)], 6, 10.5, K, bevel=1.4, under=1.2, trim=B)
    m.fin([(-34, 14), (-50, 32), (-58, 33), (-54, 12)], 5, 0.4, 1.6, K, trim=B)
    g = ("fire_deep", "ember", "lamp_amber", "fire_white")
    m.bell(-61, 0, 9.4, 6.4, 9, glow=g)
    m.bell(-57, 12, 8.4, 3.6, 7, glow=g)
    m.nav(30, 42, -52)
    return m


MODELS = {
    "vx_police_outrider": outrider,
    "vx_police_exciseman": exciseman,
    "vx_police_bailiff": bailiff,
    "vx_police_truncheon": truncheon,
    "vx_police_magistrate": magistrate,
    "vx_pirate_gaff": gaff,
    "vx_pirate_flenser": flenser,
    "vx_pirate_grapnel": grapnel,
    "vx_pirate_marlinspike": marlinspike,
    "vx_pirate_undertow": undertow,
    "vx_pirate_gallowglass": gallowglass,
    "vx_hunter_headsman": headsman,
}
# fittings and wear (fine_wear.py) per hull
USED = {
    "outrider": (36, dict(dirt=0.55, chips=0.8, rust=0.3)),
    "exciseman": (30, dict(dirt=0.5, chips=0.8, rust=0.3)),
    "bailiff": (80, dict(dirt=0.9, chips=1.0, rust=0.6)),
    "truncheon": (60, dict(dirt=0.6, chips=0.9, rust=0.4)),
    "magistrate": (90, dict(dirt=0.5, chips=0.8, rust=0.3)),
    "gaff": (40, dict(dirt=1.5, chips=1.6, rust=1.6)),
    "flenser": (30, dict(dirt=1.2, chips=1.4, rust=1.3)),
    "grapnel": (80, dict(dirt=1.5, chips=1.5, rust=1.7)),
    "marlinspike": (60, dict(dirt=1.0, chips=1.2, rust=1.1)),
    "undertow": (70, dict(dirt=1.1, chips=1.2, rust=1.4)),
    "gallowglass": (50, dict(dirt=1.2, chips=1.2, rust=1.4)),
    "headsman": (60, dict(dirt=1.0, chips=1.2, rust=0.7)),
}


def aged(name):
    m = MODELS[name]()
    key = name.split("_")[2]
    n, kw = USED[key]
    seed = sum(map(ord, key))
    fine_wear.busy(m, seed, n)
    fine_wear.wear(m, seed, **kw)
    settle(m)
    if "police" not in name:
        m.g[m.g == V.M["engine_rim"]] = V.M["fire_deep"]     # dirty fuel: no blue rim
    return m


def main(args):
    for n in args or MODELS:
        m = aged(n)
        man = m.done(n, need=("muzzle", "engine", "lights"))
        print("%-24s %dx%dx%d @ %.3f, anchors %s" % (n, m.sx, m.sy, m.sz, m.f, {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
