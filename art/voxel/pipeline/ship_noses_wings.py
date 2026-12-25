"""Galaxy at Large: SHIP NOSES (8): the four ships in fine_wings.py. Ahead of
each pilot is one built-in machine that serves what the ship does, its main
instrument let into a bank right across the hull, the pipes that run it and a
few tools (Angus, Dec 2026). See ship_noses.py for how a nose is built.

| Ship | What is in her nose |
|---|---|
| scythe | the direction finder: a loop aerial that hears who is talking, and a bearing ring |
| sirocco | the road book: the course on a paper roll between brass drums, geared to the engines |
| katar | the wing works: the rams, the rack and the accumulators that slide her wings |
| glaive | the gun predictor: a train of gears that works out where a target will be |
"""
import math

import numpy as np

import bow_works as B
import voxlib as V
from nose_kit import PAL, spanner, tray, winch  # noqa: F401
from ship_cabin import DECK, S
from ship_noses import Nose
from ship_noses_hull import console
from ship_noses_small import polar

M = V.M
HAL = dict(body="red2", dark="bark2", trim="brass", trim2="gold2", line="copper", glow="lamp_amber", hot="red2", warm="wood_warm", face="ivory")
WAR = PAL["war"]
RAID = dict(PAL["war"], body="war_gun2", trim="ivory2", trim2="steel2", line="rusty")


def start(key, maker, tiles, high, grate=()):
    s = S[maker]
    n = Nose(key, None, tiles)
    n.deck(s, (s["f"], s["f2"], s["f"]), grate)
    n.close(s, high)
    n.step(s)
    return n


def scythe():
    """She hunts by ear: every freighter talks to somebody."""
    n = start("scythe", "war", 5, 22)
    B.bank(n, RAID, 0.0, 1.62, 10)
    x, y, r = 0.0, 0.72, 0.8
    d, a = polar(n, x, y)
    n.m.g[d < r, DECK:DECK + 11] = M["gunmetal2"]
    n.m.g[(d < r) & (d > r - 0.12), DECK + 11] = M["ivory2"]
    n.m.g[(d < r) & (d > r - 0.12) & (np.mod(a + 1, 10) < 2.4), DECK + 11] = M["dark"]
    face = d < r - 0.12
    n.m.g[face, DECK + 10:DECK + 12] = 0
    n.m.g[face, DECK + 9] = M["dark"]
    for off, long, c in ((-118, 0.6, "lamp_red"), (-42, 0.42, "lamp_amber"), (18, 0.3, "ember"), (150, 0.24, "ember")):     # a lobe for each voice
        t = np.abs(np.mod(a - off + 180, 360) - 180)
        n.m.g[face & (t < 11) & (d < long * np.cos(np.radians(np.minimum(t * 8, 90))) ** 0.5), DECK + 9] = M[c]
    for q in (0.25, 0.48):
        n.m.g[face & (np.abs(d - q) < 0.016), DECK + 9] = M["lamp_red_dim"]
    # the loop, turned to the loudest, on its spindle
    t = math.radians(-118)
    ux, uy = math.cos(t), math.sin(t)
    pts = [(x + ux * 0.36 * math.cos(k * math.tau / 40), y + uy * 0.36 * math.cos(k * math.tau / 40), 26 + 11.5 * math.sin(k * math.tau / 40)) for k in range(41)]
    n.pipe(pts, 1.7, "copper")
    n.pipe([(x, y, 9), (x, y, 15)], 2.4, "steel2")
    n.ball(x, y, 14.5, 3, "ivory2")
    for sx in (-1, 1):                                                          # amplifiers, and what feeds them
        for k in range(3):
            bx = sx * (1.12 + k * 0.3)
            n.drum(bx, 0.55, 3.6, 10, 12, "steel2")
            n.drum(bx, 0.55, 2.6, 12, 19, "ember" if k != 1 else "lamp_amber")
            n.drum(bx, 0.55, 1.6, 19, 21, "gunmetal")
        B.run(n, RAID, [(sx * 0.95, 0.2, 13), (sx * 1.5, 0.2, 13), (sx * 1.95, 0.5, 13)], ("line", "trim2"), 0.12, 1.5)
        B.gauge(n, RAID, sx * 1.3, 1.12, 0.2, 13, -1.0 if sx > 0 else -2.2)
    tray(n, RAID, 1.55, 0.95, 2.1, 1.45, 10)
    B.valve(n, RAID, -1.8, 1.15, 16)
    return n.m


def sirocco():
    """The whole course on one roll of paper, wound on by the engines."""
    n = start("sirocco", "hal", 3, 18)
    B.bank(n, HAL, 0.0, 1.62, 9)
    n.box(-0.66, 0.1, 0.66, 1.52, 8, 11, "brass")
    n.box(-0.6, 0.16, 0.6, 1.46, 8, 11, "ivory")
    q = (np.abs(n.X) < 0.6) & (n.Y > 0.16) & (n.Y < 1.46)
    road = 0.3 * np.sin(n.Y * 5.2 + 0.6)
    n.m.g[q & (np.abs(n.X - road) < 0.05), DECK + 10] = M["dark"]
    n.m.g[q & (np.abs(n.X - road) < 0.016), DECK + 10] = M["ivory2"]
    for k, (y, c) in enumerate(((0.38, "red2"), (0.68, "blue2"), (0.98, "red2"), (1.26, "lamp_green"))):       # gates
        gx = 0.3 * math.sin(y * 5.2 + 0.6)
        for sx in (-1, 1):
            n.box(gx + sx * 0.13 - 0.03, y - 0.03, gx + sx * 0.13 + 0.03, y + 0.03, 10, 13, c)
        n.m.g[q & (np.abs(n.Y - y) < 0.05) & (np.abs(n.X + math.copysign(0.42, gx)) < 0.12) & (np.floor(n.X * 32) % 3 < 2), DECK + 10] = M["bark2"]
    for y in (0.08, 1.52):                                                      # the two rolls it winds between
        n.axle(-0.62, 0.62, y, 4.6, 12, "ivory2")
        for sx in (-1, 1):
            a, b = sorted((sx * 0.62, sx * 0.72))
            n.axle(a, b, y, 6, 12, "brass")
    n.box(-0.66, 1.2, 0.66, 1.24, 13, 14.5, "red2")                             # you are here
    n.gear(0.98, 0.3, 0.2, 10, 13, "brass", 12)
    n.gear(0.98, 0.72, 0.24, 10, 13, "gold2", 14)
    n.pipe([(0.72, 0.08, 12), (0.98, 0.08, 12), (0.98, 0.3, 12)], 1.2, "steel")
    B.gauge(n, HAL, -0.98, 0.45, 0.2, 12, -0.7)
    B.gauge(n, HAL, -0.98, 0.95, 0.2, 12, -2.3)
    # the shaft from the engines, up the middle of the bow
    B.duct(n, HAL, 0, -2.2, -0.35, 9, 10, "warm", 6, 2)
    for sx in (-1, 1):
        B.run(n, HAL, [(sx * 0.52, -0.1, 6), (sx * 0.52, -0.9, 6), (sx * 0.42, -1.9, 6)], ("line", "trim"), 0.12, 1.4)
    return n.m


def katar():
    """Open the wings and this is what does it. It is not quiet."""
    n = start("katar", "war", 3, 20)
    B.bank(n, WAR, 0.45, 1.62, 10)
    # the dial: her own shape, the wings where they are now
    n.box(-0.62, 0.62, 0.62, 1.5, 9, 12, "war_red2")
    n.box(-0.56, 0.68, 0.56, 1.44, 9, 12, "empty")
    n.box(-0.56, 0.68, 0.56, 1.44, 8, 10, "dark")
    n.box(-0.09, 0.74, 0.09, 1.38, 10, 13, "steel")
    n.box(-0.2, 0.96, 0.2, 1.3, 10, 12, "gunmetal")
    for sx in (-1, 1):
        a, b = sorted((sx * 0.32, sx * 0.5))
        n.box(a, 0.86, b, 1.34, 10, 13, "war_gun")
        n.box(a, 0.86, b, 0.9, 12, 14, "war_red")
        for y in (0.98, 1.22):
            a, b = sorted((sx * 0.2, sx * 0.32))
            n.box(a, y - 0.02, b, y + 0.02, 10, 11.5, "lamp_amber")
        # the rams, crosswise, and the rack they push
        B.ram(n, WAR, (sx * 0.12, 0.12, 12), (sx * 1.2, 0.12, 12))
        n.box(min(sx * 0.2, sx * 1.15), -0.2, max(sx * 0.2, sx * 1.15), -0.08, 5, 9, "steel2")
        for k in range(8):
            x = sx * (0.24 + k * 0.12)
            n.box(x - 0.03, -0.27, x + 0.03, -0.2, 5, 9, "steel")
        n.gear(sx * 0.42, -0.46, 0.2, 4, 9, "brass", 12)
        B.tank(n, WAR, sx * 0.78, -1.15, -0.72, 7, "body")
        n.hose((sx * 0.78, -0.72, 9), (sx * 0.5, 0.1, 14), -3, 1.6, ("war_red", "war_red", "dark"))
        B.gauge(n, WAR, sx * 0.92, 0.85, 0.17, 13, -1.4 + sx * 0.6)
    n.box(-0.14, -0.05, 0.14, 0.28, 0, 16, "war_gun")
    n.box(-0.1, 0.0, 0.1, 0.24, 15, 17, "hazard")
    spanner(n, 0.95, 1.1, 1.5, 10)
    return n.m


def glaive():
    """No glass, no code: turn the wheels to its speed and course, and the
    needle points where to shoot. It has never been wrong, only ignored."""
    n = start("glaive", "war", 3, 20)
    B.bank(n, WAR, -0.55, 1.62, 9)
    n.box(-0.9, -0.42, 0.9, 1.5, 7, 9, "gunmetal2")
    for x, y, r, z, c, teeth in ((-0.36, 0.95, 0.44, 9, "brass", 26), (0.32, 0.66, 0.27, 9, "gold2", 16), (0.62, 1.12, 0.26, 11, "steel", 16), (0.0, 0.14, 0.31, 11, "brass", 18), (-0.56, 0.14, 0.23, 9, "steel", 14), (0.58, 0.12, 0.24, 9, "gold2", 14)):
        n.gear(x, y, r, z, z + 3, c, teeth, "war_red", 5)
        n.drum(x, y, 1.4, z, z + 6, "steel2")
    # what it all comes to: a sight arm over a scale
    d, a = polar(n, 0, -0.32)
    n.m.g[(d < 0.62) & (d > 0.46) & (n.Y < -0.1), DECK + 9:DECK + 11] = M["ivory"]
    n.m.g[(d < 0.62) & (d > 0.46) & (n.Y < -0.1) & (np.mod(a, 12) < 3), DECK + 10] = M["dark"]
    n.pipe([(0, -0.32, 14), (0.3, -0.84, 14)], 1.2, "lamp_red")
    n.ball(0, -0.32, 14, 3, "brass")
    for sx in (-1, 1):                                                          # a crank a side
        n.pipe([(sx * 0.82, 1.3, 9), (sx * 0.82, 1.3, 16)], 1.5, "steel")
        n.pipe([(sx * 0.82, 1.3, 16), (sx * 0.98, 1.14, 16)], 1.3, "steel")
        n.ball(sx * 0.98, 1.14, 18, 2.4, "war_red")
        B.run(n, WAR, [(sx * 0.98, 0.7, 11), (sx * 0.98, -0.3, 11), (sx * 0.8, -1.0, 11)], ("warm", "trim"), 0.12, 1.4)
    n.box(-0.2, 1.36, 0.2, 1.52, 9, 11, "dark")
    for k in range(4):
        n.box(-0.17 + k * 0.09, 1.4, -0.11 + k * 0.09, 1.49, 11, 12, "lamp_amber")
    return n.m


NOSES = {"scythe": scythe, "sirocco": sirocco, "katar": katar, "glaive": glaive}
SIDES = {"scythe": ("war", 2.3, console(("lamp_red_dim", "gunmetal2"), ("lamp_red", "ivory", "lamp_amber"), 61))}
