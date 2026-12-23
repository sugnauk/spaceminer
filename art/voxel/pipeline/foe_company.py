"""Company security's specialists on foot (vx_co_<kind><pose>), in the navy and
white of the guards they work with (enemies.py "guard" looks).

Run from the repo root:
    python3 art/voxel/pipeline/foe_company.py [names...] [--fast]

| Model | What |
|---|---|
| handler | flies two gun drones from a slate; the transmitter is on the back |
| gundrone | one of the two, four rotors and a gun ("", "_1" the rotors on) |
| screener | carries a screen of light, its generator on the back |
| screen | that screen, a curved wall; "screen_1", "screen_2" as it ripples |
| hound | a robot dog |

Everyone faces +x. foe_company.gd MOVES plays the frames. "" standing,
"_w0".."_w3" walking, "_fall0", "_fall1", "_down" (not the drone).

| | Moves |
|---|---|
| handler | "_c" sending a drone up, "_g" a sidearm out, "_a" it fires |
| screener | "_u" switching it on, "_a" firing |
| hound | "_c" crouched, "_a" in the air, "_p0", "_p1" on top of you |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import foe_wreckers as W  # noqa: E402
import suits as S  # noqa: E402
from finer import V, noise3  # noqa: E402
from foe_robots import joint, shell  # noqa: E402
from vharr_brood import trim  # noqa: E402
from vharr_foot import model, ring, topple  # noqa: E402

M = V.M
NAVY, DARK, WHITE, CYAN = "corv_navy", "gunmetal2", "helix_white2", "neon_cyan"
NAV = dict(tier=2, main=NAVY, main2=DARK, trim=WHITE, glow=CYAN, cloth="dark", coat="corv_navy2", sash=None, hold="rifle")
W.LOOKS["handler"] = dict(NAV, cls=0, chest="plate", wear=(), pads=("cap", "plate"), legs="plated", boots="tall")
W.LOOKS["screener"] = dict(NAV, cls=2, chest="slab", wear=("ring",), pads=("plate", "plate"), legs="heavy", boots="tall")
WALK = W.WALK
FALL = W.FALL


def _helmet(m):
    S.shell(m, NAVY)
    S.rbox(m, -5, -5, 36, 5, 5, 40, NAVY)
    m.box(-5, -1, 39, 5, 1, 41, WHITE)
    m.box(4, -5, 28, 6, 5, 36, "dark")
    m.box(5, -4, 32, 6.5, 4, 35, CYAN)
    m.box(5, -3, 28, 7, 3, 31, DARK)


def _headset(m):
    # a flat cap of a helmet, one big eyepiece and a boom
    _helmet(m)
    m.box(6, 0, 31, 9, 4, 35.5, DARK)
    m.box(9, 0.6, 31.6, 9.8, 3.4, 34.8, CYAN)
    S.sym(m, -2, 5, 30, 2, 7, 35, WHITE)


W.head_screener = _helmet
W.head_handler = _headset


def pistol(m, p, fire):
    x, y, z = p
    m.bar((x, y, z), (x + 6, y, z), 1.0, DARK)
    m.bar((x + 0.6, y, z - 2.4), (x + 1, y, z), 0.8, "dark")
    m.dot(x + 4, y, z + 1.2, CYAN, 0.6)
    if fire:
        m.dot(x + 7.6, y, z, "fire_white", 1.5)
        m.bar((x + 7, y, z), (x + 11, y, z), 1.2, CYAN, r2=0.4)


def rifle(m, p, fire):
    x, y, z = p
    m.block(x, y - 1.4, z - 1.2, x + 9, y + 1.4, z + 1.6, DARK, 0.8)
    m.block(x + 1, y - 1.6, z + 0.6, x + 7, y + 1.6, z + 1.8, NAVY, 0.5)
    m.bar((x + 9, y, z), (x + 14, y, z), 0.8, "steel")
    m.bar((x + 3, y, z - 4), (x + 4, y, z), 1.0, "dark")
    m.bar((x + 5, y - 1.5, z + 0.2), (x + 8, y - 1.5, z + 0.2), 0.4, CYAN)
    if fire:
        m.dot(x + 15, y, z, "fire_white", 1.5)
        m.bar((x + 14, y, z), (x + 19, y, z), 1.5, CYAN, r2=0.4)


def handler(pose):
    gun = pose in ("_g", "_a")
    arm = "aim" if gun else "point" if pose == "_c" else "slate0"
    m = W.person("handler", arm, WALK.get(pose, "idle"), (56, 44, 44))
    m.block(-7.4, -3.6, 7.5, -3.4, 3.6, 14.5, DARK, 1.0)
    m.bar((-7.6, 0, 8.6), (-7.6, 0, 13), 0.6, CYAN)
    for s, h in ((-2.6, 25), (2.6, 22)):
        m.bar((-6, s, 14), (-7.4, s * 1.3, h), 0.4, "bare_metal")
        m.dot(-7.4, s * 1.3, h, CYAN, 0.9)
    if gun:
        pistol(m, (8, -3.6, 13.8), pose == "_a")
    elif pose == "_c":
        m.bar((7.6, -3.9, 13.6), (8.6, -3.9, 13.6), 1.5, CYAN)
    else:
        m.block(3.4, -0.5, 9.6, 6.4, 4.6, 10.4, "dark", 0.5)
        m.box(3.8, 0, 10.4, 6, 4.2, 10.9, CYAN)
    return m


def screener(pose):
    m = W.person("screener", "type0" if pose == "_u" else "rifle", WALK.get(pose, "idle"), (56, 44, 44))
    m.block(-8.6, -4.6, 6, -4, 4.6, 15, DARK, 1.2)             # the generator: its weak spot
    ring(m, (-8.8, 0, 10.6), 3.2, "x", 1.2, WHITE)
    ring(m, (-9.2, 0, 10.6), 2.4, "x", 1.2, CYAN)
    for s in (-1, 1):
        m.bar((-6, s * 4.0, 14), (-6.4, s * 6.4, 23), 1.0, NAVY, r2=0.7)
        m.dot(-6.4, s * 6.4, 23.6, CYAN, 1.2)
    if pose != "_u":
        rifle(m, (0, -2.6, 10.8), pose == "_a")
    return m


def screen(k):
    """Light in courses like brick: round (-4, 0), 26 out, a third of a turn."""
    m = model(56, 56, 32)
    X, Y, Z = m._grid()
    r, a = np.hypot(X + 4, Y), np.arctan2(Y, X + 4)
    s = (np.abs(r - 26) < 0.3) & (np.abs(a) < 1.05) & (Z < 29)
    u, v = a * 26, np.broadcast_to(Z, s.shape)
    row = np.floor(v / 4.5)
    q, h = np.mod(u + row * 3, 6), np.mod(v, 4.5)
    m.fill(s & ((q < 0.5) | (h < 0.5)), "neon_cyan2")
    lit = np.mod(np.floor((u + row * 3) / 6) * 5 + row * 3 + k * 4, 11) < 1
    m.fill(s & lit & (q > 1.5) & (q < 5) & (h > 1.5), CYAN)
    m.fill(s & ((Z > 28.4) | (Z < 0.6) | (np.abs(a) > 1.03)), CYAN)
    return m


def gundrone(k):
    m = model(26, 26, 12)
    X, Y, Z = m._grid()
    for a in range(4):
        t = a * math.pi / 2 + math.pi / 4
        c = (math.cos(t) * 7.4, math.sin(t) * 7.4, 7)
        m.bar((0, 0, 7), c, 0.8, DARK)
        r = np.hypot(X - c[0], Y - c[1])
        m.fill((r < 4.2) & (r > 3.2) & (np.abs(Z - 7) < 1), NAVY)
        m.fill((r < 3.2) & (np.abs(np.sin(np.arctan2(Y - c[1], X - c[0]) + k * math.pi / 4 + a)) < 0.25) & (np.abs(Z - 7) < 0.5), "steel")
        m.dot(c[0], c[1], 7.6, DARK, 1.0)
    m.ellipsoid((0, 0, 7), (5, 3.4, 2.7), NAVY)
    m.bar((-3.4, 0, 9), (2, 0, 9.2), 0.7, WHITE)
    m.dot(4.2, 0, 7.4, CYAN, 1.4)
    m.bar((0, 0, 3.4), (8, 0, 3.4), 0.9, DARK)
    m.block(-2, -1.2, 2.4, 3, 1.2, 5.2, "dark", 0.5)
    return m


def hound(pose):
    m = model(60, 28, 40)
    up, tl, z0 = 0.0, 0.0, 15.0
    # (hip, knee, foot) x and z for front left, front right, back left, back right
    front, back = ((7, -0.5), (4.5, -6.5)), ((-7, -1.5), (-4.0, -6.5))
    st = {"": (0, 0, 0, 0), "_w0": (5, -4, -4, 5), "_w1": (1, 1, 1, 1), "_w2": (-4, 5, 5, -4), "_w3": (1, 1, 1, 1)}.get(pose, (0, 0, 0, 0))
    legs = []
    for i in range(4):
        (hx, hz), (kx, kz) = front if i < 2 else back
        fx = (8 if i < 2 else -9) + st[i]
        lift = 3.0 if pose in ("_w1", "_w3") and (i in (0, 3)) == (pose == "_w1") else 0.0
        legs.append([(hx, z0 + hz), (kx + st[i] * 0.4, z0 + kz + lift * 0.6), (fx, 0.9 + lift)])
    if pose == "_c":
        z0, tl = 10.5, -2.0
        legs = [[(7, 8.6), (3.5, 5), (10, 0.9)]] * 2 + [[(-7, 11), (-3, 6.4), (-9.6, 0.9)]] * 2
    elif pose == "_a":
        up, tl = 7.0, 1.5
        legs = [[(7, 21.5), (12, 19), (17.5, 20.5)]] * 2 + [[(-7, 20.5), (-12, 16.5), (-18, 13.5)]] * 2
    elif pose in ("_p0", "_p1"):                               # reared up, front feet on you
        z0, tl = 17.0, 5.0
        legs = [[(6.6, 21), (11, 19), (14.5, 22)], [(6.6, 21), (11, 17.5), (15, 18)]] + [[(-7, 11.6), (-3.4, 6), (-8.6, 0.9)], [(-7, 11.6), (-3.8, 6), (-6, 0.9)]]
    for i, ((hx, hz), (kx, kz), (fx, fz)) in enumerate(legs):
        sd = -1 if i % 2 else 1
        y = sd * 4.2
        m.bar((hx, y, hz), (kx, y + sd * 0.8, kz), 1.6, DARK, r2=1.2)
        m.bar((kx, y + sd * 0.8, kz), (fx, y + sd * 0.8, fz), 0.95, "dark", r2=0.7)
        shell(m, (hx, y, hz), (kx, y + sd * 0.8, kz), 2.5, (0, sd, 0.2))
        m.dot(fx, y + sd * 0.8, fz, "gunmetal", 1.3)
        joint(m, (hx, y, hz), 2.0, 2.6)
        m.dot(kx, y + sd * 0.8, kz, "steel", 1.2)
    z = z0 + up
    m.bar((-8, 0, z - tl), (8, 0, z + tl), 2.7, DARK, r2=4.2)
    m.bar((-8, 0, z + 0.9 - tl), (8, 0, z + 0.9 + tl), 2.8, NAVY, r2=4.5)
    X, Y, Z = m._grid()
    top = Z - (z + X / 8 * tl)
    m.fill((np.abs(Y) < 0.6) & (m.g == M[NAVY]) & (top > 2) & (np.abs(X) < 9), CYAN)
    for x in (-5, 0, 5):
        m.fill((np.abs(X - x) < 0.4) & (m.g == M[NAVY]), "dark")
    hx, hz = 13.2, z + 3.6 + tl
    if pose == "_c":
        hz -= 2.0
    m.bar((8, 0, z + 1 + tl), (hx - 0.7, 0, hz + 0.4), 2.2, DARK)
    gape = 4.8 if pose in ("_a", "_p0") else 2.3
    m.bar((hx - 2.6, 0, hz + 0.8), (hx + 4.8, 0, hz - 0.4), 2.7, NAVY, r2=1.7)
    m.bar((hx - 1, 0, hz - 1.6), (hx + 5.0, 0, hz - gape), 1.4, DARK, r2=0.9)
    for sd in (-1, 1):
        for k in range(4):
            m.bar((hx + 1.6 + k * 1.1, sd * 1.4, hz - 1.0), (hx + 1.7 + k * 1.1, sd * 1.3, hz - 2.4), 0.4, "white")
        m.bar((hx + 1.0, sd * 2.3, hz + 1.3), (hx + 3.8, sd * 1.8, hz + 0.9), 0.6, CYAN)
        m.bar((hx - 2, sd * 1.6, hz + 2.6), (hx - 4.6, sd * 2.4, hz + 5.6), 0.9, NAVY, r2=0.4)
    m.bar((-9, 0, z + 2 - tl), (-13, 0, z + 6 - tl), 0.6, "steel", r2=0.4)
    m.dot(-13, 0, z + 6 - tl, CYAN, 0.8)
    m.g[m.g == M["ter_conc2"]] = M[NAVY]                       # shell() paints in robot pale
    n = noise3(m.g.shape, 2, 6)
    m.g[(m.g == M[NAVY]) & (n > 0.74)] = M["corv_navy2"]
    m.g[(m.g == M[NAVY]) & (n < 0.15)] = M["steel2"]
    return m


# --------------------------------------------------------------------- export

CREW = {"handler": handler, "screener": screener, "hound": hound}
OWN = {"handler": ("_c", "_g", "_a"), "screener": ("_u", "_a"), "hound": ("_c", "_a", "_p0", "_p1")}
BITS = {"gundrone": lambda: gundrone(0), "gundrone_1": lambda: gundrone(1), "screen": lambda: screen(0), "screen_1": lambda: screen(1), "screen_2": lambda: screen(2)}


def poses(n):
    return ("",) if n in BITS else ("",) + tuple(WALK) + OWN[n] + FALL


def make(n, pose=""):
    if n in BITS:
        return BITS[n]()
    if pose not in FALL:
        return CREW[n](pose)
    k = FALL.index(pose)
    if n == "hound":
        return topple(hound("_a" if k == 0 else ""), (24, 58, 90)[k], "x")
    return topple(CREW[n]("_w0"), (-26, -58, -88)[k], "y")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n in args or tuple(CREW) + tuple(BITS):
        for pose in poses(n):
            m = make(n, pose)
            if n not in BITS:
                m = trim(m)
            m.soft = False
            m.extra["true_shade"] = True
            m.export("vx_co_" + n + pose, blend=slow, preview=slow)
            print(n + pose, m.g.shape)


if __name__ == "__main__":
    main()
