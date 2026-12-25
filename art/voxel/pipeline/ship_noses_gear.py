"""Galaxy at Large: SHIP NOSES (9): machinery in place of games, rooms and
shops. Like ship_noses_works.py: one machine built into the hull for what the
ship does, and a bank behind it with the pilot's main instrument let into it.

| Ship | The machine, and the instrument it is run by |
|---|---|
| strix | the dish that feels out the ground, the drum her bombs drop from; the run: in, drop, gone |
| worldbreaker | the ram behind her prow and the accumulators that throw it; a formation, and where it splits |
| skiff | a mining laser and the winch of her skip; three plain dials |
| gemini | her two engines, geared to one shaft; whether they turn in step |
| palatine | the ring her guns ride on and what turns it; which battery has the enemy |
| stevedore | six clamps, one to each drum she carries; the drums, how full, how tight |
| teamster | the coupling, its buffers, the air for the brakes; the train, where it bends |
| sojourn | the gyroscope that keeps her level; how far the tanks will take her |
| mistral | the supercharger and the two fans folded either side; revolutions |
| starling | the spiked intake of her ramjet and the fire behind it; where the shock stands |
| stiletto | two pumps that empty two tanks in a breath; the straight line, and how much burn is left of it |
| tusker | the drum of her cannon wound with shells, the motor that spins the barrels; the tank it is for |
| cataphract | two lift fans on their tilting rams; which way she drifts |
| flint | the gun one side, the bomb the other; her own panes, and which of them can be seen |
| aurelia | four reels of ribbon round a lit bell; what each ribbon tastes behind her |
| percheron | the lids and the lift that brings the guns up; the hold, lid by lid |
"""
import math

import numpy as np

import bow_works as P
from nose_kit import PAL, tray, winch
from ship_cabin import DECK, S
from ship_noses import Nose
from ship_noses_works import M, TAU, begin, feeds, finish, ink, ladder, lamps, needle, pane, sight


# ---------------------------------------------------------------- shared


def inside(key, brand, frames, grate=()):
    """A nose inside the hull: floor, bulkheads, frames."""
    s, pal = S[brand], PAL[brand]
    n = Nose(key)
    n.deck(s, (s["a2"], s["k2"], s["k"]), grate)
    n.close(s, 26)
    n.step(s)
    for y in frames:
        P.frame(n, pal, y, 4, 14, 0.04)
    return s, pal, n


def fan(n, pal, x, y, r, blades=7, high=14, blade="steel", phase=0.0):
    """A fan lying in its ring, seen from over it. r in tiles."""
    d, a = np.hypot(n.X - x, n.Y - y), np.arctan2(n.Y - y, n.X - x)
    ink(n, d < r, 0, pal["body"], high)
    n.m.g[d < r * 0.83, DECK + 3:DECK + high] = 0
    ink(n, d < r * 0.83, 2, "dark")
    ink(n, (d < r) & (d > r * 0.88), high, pal["trim"])
    b = np.mod(a / TAU * blades + d / r * 0.55 + phase, 1)
    ink(n, (d < r * 0.8) & (b < 0.5), high // 2, blade, 3)
    ink(n, (d < r * 0.8) & (b < 0.1), high // 2 + 3, pal["face"])
    n.drum(x, y, r * 7.5, 3, high, pal["body"])
    n.drum(x, y, r * 4, high, high + 2, pal["trim"])


def clockwise(n, x, y):
    """Degrees round from dead ahead."""
    return np.mod(np.degrees(np.arctan2(n.X - x, y - n.Y)), 360)


# ---------------------------------------------------------------- small


def skiff():
    s, pal, n = begin("skiff", "opt", "step", 0.6, grate=[(-1.3, -1.6, 1.3, -0.4)])
    P.frame(n, pal, -1.62, 4, 12, 0.1)
    # the laser: a cooled barrel, its lens, the box that feeds it
    P.duct(n, pal, -0.78, -1.75, -0.6, 7, 11, "line", 5, 0)
    for k in range(6):
        n.barrel(-0.78, -1.5 + k * 0.14, -1.45 + k * 0.14, 8.6, 11, "copper")
    n.barrel(-0.78, -1.84, -1.78, 4, 11, "lamp_red")
    n.box(-0.18, -1.45, 0.16, -0.75, 0, 13, "opt_yellow2")
    n.box(-0.14, -1.41, 0.12, -0.79, 13, 14, "opt_iron")
    for k in range(4):
        n.box(-0.1, -1.34 + k * 0.13, 0.08, -1.29 + k * 0.13, 14, 15, "lamp_amber" if k < 3 else "gunmetal")
    for y in (-1.25, -0.95):
        n.pipe([(-0.18, y, 9), (-0.55, y + 0.04, 13)], 1.5, "red2" if y < -1 else "copper")
    # the skip's winch
    winch(n, pal, 0.86, -1.1, 11, 0.5, "steel", "steel2")
    n.pipe([(0.86, -1.4, 13), (0.86, -1.85, 11)], 1.0, "steel")
    P.valve(n, pal, 0.36, -0.62, 13, 0.14)
    n.pipe([(1.2, -0.75, 6), (1.3, -0.4, 6)], 1.6, "copper")
    P.bank(n, pal, -0.32, 1.62, 9)
    # speed, large; fuel and hold either side: all a beginner has to read
    x, y = 0.0, 0.55
    d, _a, g = sight(n, pal, x, y, 0.76, 11, (), "dark", 0.1)
    t = np.mod(clockwise(n, x, y) + 180, 360)                    # 0 at the foot of it
    ink(n, g, 10, "ivory")
    on = g & (t > 38) & (t < 322)
    ink(n, on & (d > 0.5) & (np.mod(t - 38, 28.4) < 4), 10, "dark")
    ink(n, on & (d > 0.56) & (np.mod(t - 38, 14.2) < 2.4), 10, "dark")
    ink(n, on & (d > 0.59) & (t > 265), 10, "red2")
    ink(n, on & (np.abs(d - 0.48) < 0.014), 10, "steel2")
    needle(n, x, y, 0.46, math.radians(-128), 11.5, "red2", "opt_yellow")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 1.02, 0.02, 0.26, 11, 5.2 if sx < 0 else 3.6)
        pane(n, pal, sx * 1.12 - 0.3, 0.74, sx * 1.12 + 0.3, 1.02)
        for k in range(4):
            u = sx * 1.12 - 0.23 + k * 0.125
            n.box(u, 0.81, u + 0.08, 0.95, 8, 10, "lamp_green" if k < (3 if sx < 0 else 1) else "gunmetal")
    tray(n, pal, -1.46, 1.14, -0.78, 1.52, 9)
    lamps(n, 0.82, 1.26, ("lamp_green", "lamp_amber", "gunmetal", "gunmetal"))
    return finish(n, s)


def gemini():
    s, pal, n = begin("gemini", "war", "box", 1.0, grate=[(-2.0, -1.8, 2.0, -0.45)])
    P.frame(n, pal, -1.75, 4, 13, 0.1)
    for sx in (-1, 1):
        # one fuselage's engine: intake, stages, the gear that takes its turn off
        x = sx * 1.3
        n.barrel(x, -1.85, -1.75, 9, 13, "dark", 11)
        P.duct(n, pal, x, -1.8, -0.75, 11, 13, "body", 13, 0)
        for k in range(4):
            n.barrel(x, -1.62 + k * 0.2, -1.55 + k * 0.2, 13.6 - k * 0.5, 13, ("steel", "steel2")[k % 2])
        n.box(x - 0.05, -1.5, x + 0.05, -0.95, 25, 27, "ember")
        n.gear(sx * 0.72, -0.72, 0.2, 10, 14, "steel", 11, "corv_gold", 4)
        n.pipe([(x, -0.62, 12), (sx * 0.8, -0.68, 12)], 2.4, "steel2")
        P.run(n, pal, [(sx * 1.95, -1.6, 5), (sx * 2.05, -1.0, 5), (sx * 2.1, -0.4, 5)], ("hot", "warm"), 0.1, 1.4)
    # the shaft across, the box in the middle of it
    n.axle(-0.62, 0.62, -0.72, 3.2, 12, "steel")
    n.box(-0.32, -1.35, 0.32, -0.46, 0, 17, "corv_navy2")
    n.box(-0.32, -0.52, 0.32, -0.46, 15, 18, "corv_gold")
    n.box(-0.32, -1.35, 0.32, -1.29, 15, 18, "corv_gold")
    n.gear(0, -0.92, 0.23, 17, 20, "brass", 14, "steel", 5)
    P.bank(n, pal, -0.36, 1.62, 9)
    # left and right, and between them the needle that says they agree
    for sx in (-1, 1):
        x, y = sx * 1.12, 0.36
        d, _a, g = sight(n, pal, x, y, 0.62, 11, (), "dark", 0.09)
        t = np.mod(clockwise(n, x, y) + 180, 360)
        on = g & (t > 40) & (t < 320) & (d > 0.36) & (d < 0.48)
        ink(n, on & (np.mod(t, 20) > 5), 10, "gunmetal")
        ink(n, on & (np.mod(t, 20) > 5) & (t < 214 + sx * 4), 10, "ember")
        ink(n, on & (np.mod(t, 20) > 5) & (t > 280), 10, "war_red2")
        needle(n, x, y, 0.32, math.radians(-58 + sx * 4), 11.5, "ivory", "war_red")
        ladder(n, pal, sx * 2.02 - 0.14, -0.1, sx * 2.02 + 0.14, 0.86, 0.66, "ember" if sx < 0 else "lamp_amber")
        for k in range(2):
            P.gauge(n, pal, sx * (0.95 + k * 0.44), 1.26, 0.18, 10, 2 + k + sx)
    q = pane(n, pal, -0.42, 0.0, 0.42, 0.84)
    ink(n, q & (n.Y > 0.68), 8, "gunmetal")
    n.pipe([(0, 0.7, 9), (0.03, 0.16, 10)], 1.2, "lamp_green")
    for k in range(-2, 3):
        n.box(k * 0.15 - 0.02, 0.08, k * 0.15 + 0.02, 0.15 + 0.03 * (k == 0), 8, 9.5, "corv_gold" if k == 0 else "ivory2")
    lamps(n, -0.4, 1.02, ("lamp_green",) * 3 + ("gunmetal",) * 2, 8, 0.17)
    tray(n, pal, -0.42, 1.18, 0.5, 1.53, 9)
    return finish(n, s)


def mistral():
    s, pal, n = begin("mistral", "hal", "bow", 0.8, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-1.3, -1.6, 1.3, -0.4)])
    P.frame(n, pal, -1.6, 4, 12, 0.1)
    # the blower: two rotors under one ribbed case, its belt
    n.box(-0.36, -1.72, 0.36, -0.72, 0, 14, "steel2")
    for sx in (-1, 1):
        n.barrel(sx * 0.17, -1.72, -0.72, 7, 14, "steel")
    for k in range(6):
        n.box(-0.38, -1.62 + k * 0.15, 0.38, -1.57 + k * 0.15, 12, 22, "gunmetal")
        for sx in (-1, 1):
            n.barrel(sx * 0.17, -1.62 + k * 0.15, -1.57 + k * 0.15, 7.7, 14, "ivory2")
    n.box(-0.42, -0.72, 0.42, -0.62, 0, 20, "brass")
    for sx in (-1, 1):
        n.barrel(sx * 0.2, -0.62, -0.5, 4.6, 14, "gunmetal2")
        n.barrel(sx * 0.2, -0.5, -0.46, 2.4, 14, "brass")
    n.box(-0.2, -0.58, 0.2, -0.52, 18, 19.5, "dark")
    for sx in (-1, 1):
        # a fan shut: its ribs lie close on the pivot
        px, py = sx * 0.78, -0.62
        for k in range(6):
            t = math.radians(-90 + sx * (k * 8 - 6))
            n.pipe([(px, py, 8 + k), (px + math.cos(t) * 0.95, py + math.sin(t) * 0.95, 8 + k)], 1.7, ("red", "gold")[k % 2])
        n.drum(px, py, 5, 0, 16, "brass")
        n.drum(px, py, 2.6, 16, 18, "ivory")
        P.ram(n, pal, (sx * 1.4, -0.5, 8), (sx * 1.12, -1.05, 11))
    P.bank(n, pal, -0.34, 1.62, 9)
    # revolutions
    x, y = 0.0, 0.56
    d, _a, g = sight(n, pal, x, y, 0.84, 11, (), "dark", 0.1)
    t = np.mod(clockwise(n, x, y) + 180, 360)
    ink(n, g, 10, "ivory")
    on = g & (t > 45) & (t < 330)
    ink(n, on & (d > 0.6) & (t > 268), 10, "red")
    ink(n, on & (d > 0.52) & (np.mod(t - 45, 31.7) < 4), 10, "dark")
    ink(n, on & (d > 0.64) & (np.mod(t - 45, 6.34) < 2), 10, "dark")
    ink(n, g & (d < 0.3), 10, "red2")
    ink(n, g & (np.abs(d - 0.3) < 0.02), 10, "brass")
    needle(n, x, y, 0.66, math.radians(-22), 11.5, "red", "brass")
    for k in range(7):                                           # change up now
        n.drum(-0.6 + k * 0.2, -0.22 + 0.02 * abs(k - 3), 2.2, 9, 12, ("lamp_green", "lamp_green", "lamp_green", "lamp_amber", "lamp_amber", "lamp_red", "gunmetal")[k])
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 1.04, 0.02, 0.2, 11, 3 + sx)
        P.gauge(n, pal, sx * 1.16, 0.62, 0.23, 11, 4.4 - sx)
        P.gauge(n, pal, sx * 1.06, 1.22, 0.24, 11, 1.4 + sx)
    return finish(n, s)


def starling():
    s, pal, n = begin("starling", "umb", "bow", 0.8, grate=[(-1.2, -1.5, 1.2, -0.4)])
    P.frame(n, pal, -1.35, 4, 12, 0.1)
    # the spike, the lip round it, the burner behind and what burns in it
    n.barrel(0, -1.42, -1.3, 18, 15, "umbra_violet")
    n.barrel(0, -1.44, -1.34, 15.5, 15, "dark")
    n.barrel(0, -1.95, -1.36, 11, 15, "gunmetal", 1)
    n.barrel(0, -1.62, -1.58, 7, 15, "umbra_seam", 6)
    n.barrel(0, -1.3, -0.5, 14, 15, "war_gun2", 17)
    for k in range(3):
        n.barrel(0, -1.16 + k * 0.22, -1.11 + k * 0.22, 16.8 - k, 15, "gunmetal2")
    n.box(-0.16, -1.05, 0.16, -0.6, 20, 34, "empty")             # a window down on to the flame
    n.box(-0.16, -1.05, 0.16, -0.6, 16, 21, "fire_deep")
    n.box(-0.1, -1.05, 0.1, -0.64, 21, 23, "fire_orange")
    n.box(-0.05, -1.05, 0.05, -0.72, 23, 24, "fire_yellow")
    n.barrel(0, -0.52, -0.42, 12, 15, "umbra_violet")
    for sx in (-1, 1):
        for k in range(3):                                       # injectors
            n.pipe([(sx * 1.0, -1.05 + k * 0.2, 9), (sx * 0.72, -1.05 + k * 0.2, 18), (sx * 0.4, -1.05 + k * 0.2, 22)], 1.1, "copper")
        P.tank(n, pal, sx * 1.12, -1.15, -0.5, 6, "trim")
    P.bank(n, pal, -0.34, 1.62, 9)
    # the shock off the spike: on the lip is where it wants to be
    x, y = 0.0, 0.56
    d, _a, g = sight(n, pal, x, y, 0.84, 11, (), "gunmetal")
    u, v = np.abs(n.X), n.Y - y
    ink(n, g & (np.mod(n.X, 0.2) < 0.02) & (np.mod(n.Y, 0.14) < 0.05), 10, "gunmetal")
    ink(n, g & (u < (v + 0.55) * 0.34) & (v < 0.1), 10, "umbra_violet")
    ink(n, g & (u < 0.22) & (v >= 0.1), 10, "umbra_violet")
    ink(n, g & (np.abs(u - 0.47) < 0.04) & (v > 0.02), 10, "ivory2", 2)
    ink(n, g & (np.abs(u - (v + 0.55) * 0.83) < 0.025) & (v < 0.03), 10, "umbra_seam", 2)
    ink(n, g & (u > 0.24) & (u < 0.43) & (v > 0.05) & (np.mod(v * 3 + u, 0.5) < 0.2), 10, "neon_pink2")
    for sx, f in ((-1, 0.86), (1, 0.6)):
        a0, a1 = sorted((sx * 1.04, sx * 1.36))
        ladder(n, pal, a0, 0.0, a1, 0.98, f, "umbra_seam" if sx < 0 else "neon_pink2")
        P.gauge(n, pal, sx * 1.25, 1.28, 0.18, 10, 3 + sx)
    lamps(n, -0.3, 1.46, ("umbra_seam", "umbra_seam", "lamp_amber", "gunmetal"))
    return finish(n, s)


def stiletto():
    s, pal, n = begin("stiletto", "war", "prow", 0.95, grate=[(-1.1, -1.6, 1.1, -0.4)])
    P.frame(n, pal, -1.6, 4, 12, 0.1)
    # two long tanks, a pump at the foot of each, one pipe out of both
    for sx, c in ((-1, "trim"), (1, "line")):
        x = sx * 0.48
        P.tank(n, pal, x, -1.85, -0.95, 9, c, 11)
        n.drum(x, -0.72, 10, 0, 9, "gunmetal")
        n.drum(x, -0.72, 7.6, 9, 13, "steel2")
        d, a = np.hypot(n.X - x, n.Y + 0.72), np.arctan2(n.Y + 0.72, n.X - x)
        ink(n, (d < 0.2) & (np.mod(a / TAU * 8 + d * 2, 1) < 0.5), 13, "steel", 2)
        n.drum(x, -0.72, 2.2, 13, 17, "war_red")
        n.pipe([(x, -0.98, 9), (x, -0.86, 9)], 3.4, "brass")
        n.pipe([(x - sx * 0.2, -0.6, 7), (0, -0.52, 9)], 3.0, "brass")
        n.pipe([(sx * 0.98, -1.4, 5), (sx * 1.12, -0.9, 5), (sx * 1.3, -0.4, 5)], 1.6, "war_red2")
        P.valve(n, pal, sx * 1.12, -0.72, 13, 0.13, "warm")
    n.barrel(0, -0.62, -0.4, 5, 10, "brass")
    P.bank(n, pal, -0.34, 1.62, 9)
    # the straight line ahead of her, and the ring that empties as she burns
    x, y = 0.0, 0.56
    d, _a, g = sight(n, pal, x, y, 0.84, 11, (), "dark", 0.1)
    t = clockwise(n, x, y)
    ring = g & (d > 0.57) & (d < 0.69) & (np.mod(t, 15) > 4)
    ink(n, ring, 10, "gunmetal")
    ink(n, ring & (t < 250), 10, "ember")
    ink(n, ring & (t < 60), 10, "lamp_amber")
    core = d < 0.52
    for k in range(5):
        v = n.Y - (y + 0.34 - k * 0.17)
        w = 0.36 - k * 0.055
        ink(n, core & (np.abs(n.X) < w) & (np.abs(v - np.abs(n.X) * 0.55) < 0.032), 10, ("war_red2", "war_red2", "war_red", "ember", "lamp_amber")[k], 1 + k // 2)
    for sx in (-1, 1):
        n.pipe([(sx * 0.44, y + 0.3, 10), (sx * 0.06, y - 0.5, 10)], 0.5, "gunmetal")
        P.gauge(n, pal, sx * 0.88, -0.02, 0.17, 11, 5 + sx)
        ladder(n, pal, sx * 1.13 - 0.14, 0.7, sx * 1.13 + 0.14, 1.46, 0.6, "war_red" if sx < 0 else "steel")
    return finish(n, s)


def tusker():
    s, pal, n = begin("tusker", "war", "box", 0.5, grate=[(-1.5, -1.7, 1.5, -0.4)])
    P.frame(n, pal, -1.75, 4, 12, 0.1)
    # the drum, lid off: shells nose in, wound round and round
    cx, cy = -0.5, -1.1
    n.drum(cx, cy, 25, 0, 10, "war_gun2")
    d, a = np.hypot(n.X - cx, n.Y - cy), np.arctan2(n.Y - cy, n.X - cx)
    ink(n, (d < 0.78) & (d > 0.71), 10, "war_red", 3)
    ink(n, d < 0.71, 9, "dark")
    for r0, r1, count in ((0.45, 0.69, 26), (0.18, 0.42, 14)):
        q = (d > r0) & (d < r1) & (np.mod(a / TAU * count, 1) < 0.62)
        ink(n, q, 9, "brass", 4)
        ink(n, q & (d < r0 + 0.08), 9, "war_red", 4)
    n.drum(cx, cy, 4.5, 9, 16, "steel2")
    n.pipe([(cx, cy, 16), (cx + 0.66, cy + 0.2, 16)], 1.6, "steel")
    # out of it to the breech, and the motor that spins the seven barrels
    for k in range(7):
        t = k / 6.0
        n.box(0.22 + 0.42 * t, -1.62 + 0.1 * math.sin(t * 3), 0.28 + 0.42 * t, -1.36 + 0.1 * math.sin(t * 3), 8, 13, "brass" if k % 2 else "steel2")
    for k in range(7):
        t = k * TAU / 7
        n.barrel(0.98 + math.cos(t) * 0.17, -2.0, -1.4, 2.4, 12 + math.sin(t) * 5.5, "gunmetal")
    n.barrel(0.98, -1.5, -1.0, 10.5, 12, "war_gun")
    n.barrel(0.98, -1.55, -1.48, 11.6, 12, "war_red")
    P.duct(n, pal, 0.98, -0.98, -0.5, 8, 11, "warm", None, 1)
    n.pipe([(1.45, -1.3, 6), (1.4, -0.85, 7), (1.2, -0.62, 10)], 1.8, "war_red2")
    P.bank(n, pal, -0.34, 1.62, 9)
    # the tank, from above and behind: where the plate is thin
    q = pane(n, pal, -0.92, -0.14, 0.92, 1.06)
    ink(n, q & ((np.mod(n.X + 0.01, 0.23) < 0.024) | (np.mod(n.Y + 0.01, 0.2) < 0.024)), 8, "war_gun")
    for sx in (-1, 1):
        for k in range(8):
            n.box(sx * 0.36 - 0.09, 0.12 + k * 0.09, sx * 0.36 + 0.09, 0.18 + k * 0.09, 8, 10, "steel2")
    n.box(-0.26, 0.13, 0.26, 0.82, 8, 11, "olive")
    n.box(-0.26, 0.64, 0.26, 0.8, 11, 12, "ember")                # the engine deck
    n.drum(0, 0.42, 6, 11, 14, "olive2")
    n.pipe([(0, 0.36, 13), (0, 0.0, 13)], 1.0, "olive2")
    r = np.hypot(n.X, n.Y - 0.71)
    ink(n, q & (np.abs(r - 0.25) < 0.02), 13, "lamp_red")
    ink(n, q & (r > 0.25) & (r < 0.4) & (np.minimum(np.abs(n.X), np.abs(n.Y - 0.71)) < 0.018), 13, "lamp_red")
    for sx in (-1, 1):
        ladder(n, pal, sx * 1.26 - 0.17, -0.14, sx * 1.26 + 0.17, 1.06, 0.8 if sx < 0 else 0.35, "brass" if sx < 0 else "ember")
    tray(n, pal, -1.45, 1.18, -0.6, 1.53, 9)
    lamps(n, -0.3, 1.3, ("lamp_red", "lamp_amber", "lamp_green", "lamp_green"))
    P.gauge(n, pal, 0.75, 1.32, 0.17, 10, 1)
    P.gauge(n, pal, 1.2, 1.32, 0.17, 10, 3)
    return finish(n, s)


def flint():
    s, pal, n = begin("flint", "umb", "bow", 1.2, grate=[(-1.9, -1.7, 1.9, -0.45)])
    P.frame(n, pal, -1.75, 4, 13, 0.1)
    # the gun
    P.duct(n, pal, -0.95, -1.75, -1.1, 7, 13, "line", 6, 2)
    n.barrel(-0.95, -2.0, -1.72, 4.4, 13, "gunmetal2")
    n.box(-1.25, -1.1, -0.65, -0.5, 0, 21, "war_gun2")
    n.box(-1.25, -0.56, -0.65, -0.5, 19, 22, "umbra_violet")
    n.box(-1.09, -1.0, -0.81, -0.62, 17, 22, "empty")
    n.barrel(-0.95, -1.0, -0.64, 3.6, 17, "copper")
    n.barrel(-0.95, -1.0, -0.9, 3.6, 17, "neon_pink2")
    P.ram(n, pal, (-1.45, -0.55, 8), (-1.38, -1.3, 10))
    # the bomb over its doors
    n.box(0.42, -1.75, 1.56, -0.5, 0, 6, "umbra_black2")
    for x in (0.42, 1.48):
        n.box(x, -1.75, x + 0.08, -0.5, 6, 9, "umbra_violet")
    n.box(0.96, -1.75, 1.02, -0.5, 6, 7, "umbra_seam")
    n.ball(0.99, -1.15, 15, (9, 17, 8.5), "gunmetal")
    n.ball(0.99, -1.5, 15, (6.2, 8, 6), "neon_pink2")
    n.barrel(0.99, -1.18, -1.11, 9.6, 15, "umbra_violet")
    n.box(0.68, -0.74, 1.3, -0.62, 14, 16, "steel2")
    n.box(0.96, -0.76, 1.02, -0.62, 8, 25, "steel2")
    for x in (0.52, 1.46):
        n.pipe([(x, -1.32, 5), (x, -1.32, 19), (0.99, -1.32, 23)], 1.5, "steel")
    P.tank(n, pal, 0, -1.55, -0.55, 7, "trim", 9)
    n.pipe([(0, -0.9, 14), (-0.62, -0.85, 14)], 1.6, "copper")
    P.valve(n, pal, 0.1, -1.72, 13, 0.14)
    P.bank(n, pal, -0.36, 1.62, 9)
    # herself from above in flat panes; a pane that gives an echo is lit
    q = pane(n, pal, -1.2, -0.16, 1.2, 1.36)
    pts = dict(a=(0, 0.0), b=(-0.2, 0.42), c=(0.2, 0.42), d=(-1.0, 0.92), e=(1.0, 0.92), f=(-0.3, 0.95), g=(0.3, 0.95), h=(0, 0.72), i=(-0.42, 1.28), j=(0.42, 1.28), k=(0, 1.02))
    faces = ("abh", "ach", "bdf", "ceg", "bfh", "cgh", "fhk", "ghk", "fik", "gjk")
    lit = {"ceg": "umbra_seam", "ghk": "umbra_violet", "bdf": "umbra_violet"}
    for k, tri in enumerate(faces):
        p = [pts[v] for v in tri]
        side = [(p[(i + 1) % 3][0] - p[i][0]) * (n.Y - p[i][1]) - (p[(i + 1) % 3][1] - p[i][1]) * (n.X - p[i][0]) for i in range(3)]
        ink(n, q & ((np.minimum.reduce(side) >= 0) | (np.maximum.reduce(side) <= 0)), 8, lit.get(tri, ("gunmetal", "gunmetal2")[k % 2]), 1)
        for i in range(3):
            n.pipe([(*p[i], 9.5), (*p[(i + 1) % 3], 9.5)], 0.75, "ivory2")
    for k in range(3):                                           # who is asking
        r = np.hypot(n.X - 1.05, n.Y + 0.02)
        ink(n, q & (np.abs(r - 0.14 - k * 0.1) < 0.018) & (n.Y > 0.02), 8, "neon_pink2")
    for sx in (-1, 1):
        ladder(n, pal, sx * 1.48 - 0.14, 0.0, sx * 1.48 + 0.14, 0.92, 0.22 if sx < 0 else 0.6, "umbra_seam" if sx < 0 else "neon_pink2")
        P.gauge(n, pal, sx * 2.0, 0.35, 0.27, 11, 2 + sx)
        P.gauge(n, pal, sx * 2.15, 1.0, 0.24, 11, 4 - sx)
    lamps(n, -1.72, 1.24, ("umbra_seam", "umbra_seam", "gunmetal"))
    lamps(n, 1.4, 1.24, ("lamp_red", "lamp_amber", "gunmetal"))
    return finish(n, s)


# ---------------------------------------------------------------- medium


def strix():
    s, pal, n = inside("strix", "umb", (-3.7, -2.3, -0.95), [(-0.9, -3.4, 0.9, -0.7)])
    # the dish at the tip and the tube its echo comes back through
    n.barrel(0, -3.95, -3.8, 8, 15, "umbra_violet", 17)
    n.barrel(0, -4.0, -3.86, 7, 15, "steel2", 15.5)
    n.barrel(0, -4.2, -3.8, 1.4, 15, "neon_pink2")
    n.drum(0, -3.62, 7, 0, 12, "gunmetal")
    n.pipe([(0, -3.8, 15), (0, -3.4, 15), (0.42, -3.1, 15), (0.42, -2.5, 15)], 2.6, "copper")
    n.box(0.24, -2.6, 0.6, -2.3, 0, 19, "war_gun")
    n.box(0.3, -2.54, 0.54, -2.36, 19, 20, "umbra_seam")
    P.ram(n, pal, (-0.5, -2.7, 8), (-0.24, -3.5, 13))
    # the drum: six bombs round a shaft, turned one place at a time
    n.barrel(0, -2.15, -0.75, 4, 16, "steel2")
    for k in range(6):
        t = (k + 0.5) * TAU / 6
        x, z = math.cos(t) * 11 / 32, 16 + math.sin(t) * 11
        c = "neon_pink2" if k != 1 else "opt_yellow"
        n.ball(x, -1.42, z, (5.2, 17, 5.2), "gunmetal")
        n.ball(x, -1.78, z, (3.9, 7, 3.9), c)
        n.barrel(x, -1.44, -1.38, 5.6, z, "umbra_violet")
    for y in (-2.16, -0.86):
        n.barrel(0, y, y + 0.1, 17, 16, "war_gun2")
        n.barrel(0, y - 0.02, y, 15, 16, "umbra_violet")
    for sx in (-1, 1):
        n.box(sx * 0.66 - 0.05, -2.2, sx * 0.66 + 0.05, -0.75, 0, 12, "umbra_black2")
        P.duct(n, pal, sx * 1.05, -1.75, -0.95, 6, 8, "trim" if sx < 0 else "line", None, 2)
        n.pipe([(sx * 1.05, -0.9, 8), (sx * 1.2, -0.6, 6)], 1.6, "copper")
        n.pipe([(sx * 0.95, -3.1, 5), (sx * 1.05, -2.4, 5), (sx * 1.05, -1.8, 6)], 1.4, ("neon_pink2", "neon_pink2", "dark"))
    P.valve(n, pal, -0.72, -2.4, 14, 0.15)
    P.bank(n, pal, -0.55, 1.62, 9)
    # the run: down the first leg, over the mark, out along the second
    x, y = 0.0, 0.5
    d, _a, g = sight(n, pal, x, y, 0.98, 11, (0.42, 0.72), "gunmetal")
    ink(n, g & (np.minimum(np.abs(n.X), np.abs(n.Y - y)) < 0.012), 10, "gunmetal")
    leg = [(-0.66, 1.0), (-0.4, 0.86), (-0.16, 0.66), (0.0, 0.4)]
    out = [(0.0, 0.4), (0.2, 0.12), (0.48, 0.02), (0.72, 0.12)]
    for pts, c in ((leg, "umbra_seam"), (out, "neon_cyan")):
        for a, b in zip(pts, pts[1:]):
            n.pipe([(*a, 11), (*b, 11)], 1.2, c)
    r = np.hypot(n.X, n.Y - 0.4)
    ink(n, g & (np.abs(r - 0.14) < 0.022), 10, "neon_pink2", 2)
    n.box(-0.05, 0.35, 0.05, 0.45, 10, 13, "lamp_amber")
    n.drum(-0.4, 0.86, 2.6, 10, 14, "ivory")
    for sx in (-1, 1):
        ladder(n, pal, sx * 1.22 - 0.15, -0.3, sx * 1.22 + 0.15, 0.55, 0.3 if sx < 0 else 0.75, "umbra_seam" if sx < 0 else "neon_pink2")
        P.gauge(n, pal, sx * 1.3, 0.86, 0.22, 11, 3 + sx)
        P.gauge(n, pal, sx * 1.62, 0.3, 0.17, 10, 1 - sx)
        lamps(n, sx * 1.3 - 0.3, 1.3, ("lamp_green",) * 3 + (("lamp_amber",) if sx < 0 else ("gunmetal",)))
    return n.m


def cataphract():
    s, pal, n = begin("cataphract", "war", "prow", 0.75, grate=[(-1.5, -2.0, 1.5, -0.4)])
    P.frame(n, pal, -2.05, 4, 13, 0.08)
    # the fans, the bevel box that drives them both, the rams that tip them
    for sx in (-1, 1):
        fan(n, pal, sx * 0.8, -0.98, 0.62, 6, 14, "steel", 0.3 * sx)
        P.ram(n, pal, (sx * 0.35, -1.85, 9), (sx * 0.78, -1.58, 14))
        n.axle(*sorted((sx * 0.1, sx * 0.34)), -0.98, 3, 9, "steel")
    n.box(-0.17, -1.25, 0.17, -0.7, 0, 16, "war_red2")
    n.gear(0, -0.98, 0.13, 16, 18, "brass", 9, "steel", 0)
    P.duct(n, pal, 0, -2.05, -1.3, 5, 9, "body", 4, 3)           # the chin gun's feed
    P.bank(n, pal, -0.3, 1.62, 9)
    # over the mark, or off it, and which way she is going
    x, y = 0.0, 0.58
    d, a, g = sight(n, pal, x, y, 0.86, 11, (0.3, 0.6), "war_gun")
    ink(n, g & (np.minimum(np.abs(n.X), np.abs(n.Y - y)) < 0.014) & (d > 0.12), 10, "war_gun")
    ink(n, g & (np.mod(np.degrees(a) + 3, 30) < 6) & (d > 0.64), 10, "ivory2")
    for sx in (-1, 1):
        for sy in (-1, 1):
            n.pipe([(sx * 0.16, y + sy * 0.09, 11), (sx * 0.16, y + sy * 0.16, 11), (sx * 0.09, y + sy * 0.16, 11)], 0.6, "lamp_green")
    n.pipe([(0, y, 11), (0.3, y - 0.24, 13)], 1.3, "ember")
    n.ball(0.34, y - 0.27, 13, 3.2, "lamp_amber")
    for sx in (-1, 1):                                           # lift, each side
        ladder(n, pal, sx * 1.2 - 0.17, -0.12, sx * 1.2 + 0.17, 0.9, 0.62 if sx < 0 else 0.7, "ember")
        P.gauge(n, pal, sx * 1.12, 1.26, 0.18, 10, 2 - sx)
    return finish(n, s)


def aurelia():
    s, pal, n = begin("aurelia", "hal", "bow", 1.5, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-1.9, -1.9, 1.9, -0.45)])
    P.frame(n, pal, -1.85, 4, 12, 0.1)
    # the bell: lit glass, ribs down it, a brass ring round its foot
    cy = -1.2
    n.drum(0, cy, 20, 0, 8, "red2")
    n.drum(0, cy, 21, 6, 9, "brass")
    d, a = np.hypot(n.X, n.Y - cy), np.arctan2(n.Y - cy, n.X)
    n.ball(0, cy, 8, (17, 17, 17), "teal_glow_dim")
    top = n.m.heights()
    for q, c in (((np.mod(a / TAU * 8, 1) < 0.16) & (d < 0.5) & (d > 0.12), "ivory"), ((d < 0.3) & (d > 0.24), "teal_glow"), (d < 0.12, "lamp_white")):
        for i, j in zip(*np.nonzero(q)):
            n.m.g[i, j, top[i, j] - 1] = M[c]
    n.drum(0, cy, 3, 24, 27, "brass")
    ribbon = ("teal", "gold", "fabric_rust", "ivory")
    for k, (x, y) in enumerate(((-1.35, -0.8), (-1.02, -1.6), (1.02, -1.6), (1.35, -0.8))):
        # a reel, and the ribbon off it to the bell
        n.drum(x, y, 11, 0, 6, "gunmetal2")
        n.drum(x, y, 10, 6, 13, ribbon[k])
        for r in (4, 6.5, 9):
            q = np.abs(np.hypot(n.X - x, n.Y - y) * 32 - r) < 0.7
            ink(n, q, 13, "dark")
        n.drum(x, y, 3.2, 13, 16, "brass")
        n.pipe([(x - math.copysign(0.3, x), y, 10), (math.copysign(0.62, x), cy + (0.18 if k in (0, 3) else -0.18), 10)], 1.5, ribbon[k])
    for sx in (-1, 1):
        n.pipe([(sx * 0.45, -0.7, 5), (sx * 0.7, -0.5, 5), (sx * 0.7, -0.3, 5)], 1.8, "copper")
    P.bank(n, pal, -0.38, 1.62, 9)
    # the ribbons as they trail, and the places along them that taste of something
    q = pane(n, pal, -1.3, -0.2, 1.3, 1.24)
    ink(n, q & (np.abs(np.mod(np.hypot(n.X, n.Y + 0.25), 0.3) - 0.15) < 0.012), 8, "gunmetal")
    n.ball(0, -0.02, 9, (7, 5, 4), "teal_glow")
    for k in range(4):
        b = (k - 1.5) * 0.46
        pts = [(b * (0.25 + 0.8 * t) + 0.09 * math.sin(t * 8 + k * 1.7) * t, 0.08 + 1.06 * t, 9.5) for t in [i / 18 for i in range(19)]]
        n.pipe(pts, 1.1, ribbon[k])
        for i, c in (((7, "lamp_amber"), (12, "lamp_amber")), ((10, "teal_glow"),), ((5, "neon_pink"), (14, "lamp_amber"), (16, "neon_pink")), ((11, "teal_glow"),))[k]:
            n.drum(*pts[i][:2], 2.6, 9, 13, c)
    for sx in (-1, 1):                                           # each reel's length out
        for k in range(2):
            c = ribbon[(k if sx < 0 else 3 - k)]
            ladder(n, pal, sx * (1.55 + k * 0.33) - 0.14, 0.0, sx * (1.55 + k * 0.33) + 0.14, 0.86, (0.8, 0.55)[k], c)
        P.gauge(n, pal, sx * 1.72, 1.2, 0.24, 11, 3 + sx)
        P.gauge(n, pal, sx * 2.26, 1.05, 0.2, 11, 1 - sx)
    return finish(n, s)


def percheron():
    s, pal, n = begin("percheron", "atl", "box", 1.2, grate=[(-1.9, -1.9, 1.9, -0.45)])
    P.frame(n, pal, -1.95, 4, 13, 0.1)
    # a pair of guns on the lift, between the lids that slid away from them
    n.box(-0.72, -1.95, 0.72, -0.5, 0, 3, "dark")
    for sx in (-1, 1):
        for k in range(2):                                       # the lift, folded
            n.pipe([(sx * 0.5, -1.7 + k * 0.55, 3), (sx * 0.5, -1.15 + k * 0.55, 9)], 1.6, "steel")
            n.pipe([(sx * 0.5, -1.15 + k * 0.55, 3), (sx * 0.5, -1.7 + k * 0.55, 9)], 1.6, "steel2")
    n.box(-0.6, -1.5, 0.6, -0.65, 9, 12, "gunmetal")
    for sx in (-1, 1):
        x = sx * 0.27
        n.box(x - 0.17, -1.1, x + 0.17, -0.66, 12, 21, "atlas_green2")
        n.box(x - 0.17, -0.7, x + 0.17, -0.66, 19, 22, "atlas_cream")
        n.barrel(x, -2.0, -1.1, 3.6, 17, "steel2")
        n.barrel(x, -2.05, -1.86, 4.8, 17, "gunmetal2")
        n.box(x - 0.05, -0.98, x + 0.05, -0.8, 21, 22, "lamp_red")
        # a lid on its rack, the pinion that runs it
        a, b = sorted((sx * 0.92, sx * 1.72))
        n.box(a, -1.8, b, -0.98, 0, 11, "atlas_green")
        n.box(a, -1.8, b, -0.98, 11, 12, "atlas_cream2")
        n.box(a + 0.07, -1.73, b - 0.07, -1.05, 11, 13, "atlas_green")
        for k in range(3):
            n.box(a + 0.07, -1.62 + k * 0.22, b - 0.07, -1.58 + k * 0.22, 13, 14, "atlas_green2")
        n.box(min(sx * 0.74, sx * 1.9), -0.9, max(sx * 0.74, sx * 1.9), -0.84, 0, 9, "steel")
        for k in range(9):
            u = sx * (0.8 + k * 0.125)
            n.box(u - 0.03, -0.84, u + 0.03, -0.78, 0, 9, "steel")
        n.gear(sx * 1.3, -0.62, 0.15, 3, 10, "ochre", 9, "steel2", 4)
        n.drum(sx * 1.3, -0.62, 3.4, 10, 17, "atlas_cream")
        n.pipe([(sx * 1.95, -1.5, 5), (sx * 2.02, -0.9, 5), (sx * 2.05, -0.4, 5)], 1.7, "red2")
    P.bank(n, pal, -0.42, 1.62, 9)
    # the hold from over it: eight lids, two of them back, and what is under those
    q = pane(n, pal, -1.12, -0.24, 1.12, 1.3)
    ink(n, q & (np.abs(n.X) < 0.07), 8, "atlas_cream2")
    for r in range(4):
        for sx in (-1, 1):
            x, y = sx * 0.56, -0.02 + r * 0.36
            if r in (1, 2) and sx == (-1 if r == 1 else 1):
                n.box(x - 0.42, y - 0.15, x + 0.42, y + 0.15, 7, 9, "umbra_black")
                n.box(x + sx * 0.33 - 0.08, y - 0.15, x + sx * 0.33 + 0.08, y + 0.15, 8, 12, "atlas_green")
                n.box(x - 0.2, y - 0.09, x + 0.02, y + 0.11, 8, 11, "steel2")
                for v in (-0.04, 0.06):
                    n.box(x - 0.36, y + v - 0.02, x - 0.16, y + v + 0.02, 9, 11, "steel")
                n.box(x - 0.12, y - 0.02, x - 0.04, y + 0.04, 11, 12, "lamp_red")
            else:
                n.box(x - 0.42, y - 0.15, x + 0.42, y + 0.15, 8, 11, "atlas_green")
                for k in range(4):
                    n.box(x - 0.32 + k * 0.2, y - 0.13, x - 0.29 + k * 0.2, y + 0.13, 11, 12, "atlas_green2")
                n.box(x - 0.04, y - 0.03, x + 0.04, y + 0.03, 11, 12, "lamp_green")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 1.62, 0.12, 0.3, 11, 3 + sx)
        ladder(n, pal, sx * 2.18 - 0.14, 0.0, sx * 2.18 + 0.14, 0.8, 0.7 if sx < 0 else 0.45, "lamp_amber" if sx < 0 else "lamp_red_dim")
    tray(n, pal, -2.05, 0.92, -1.3, 1.46, 9)
    for k in range(3):                                           # lids, lift, fire
        x = 1.42 + k * 0.28
        n.box(x - 0.08, 0.92, x + 0.08, 1.42, 8, 10, "dark")
        n.pipe([(x, 1.18, 9), (x, 1.04 + k * 0.12, 16)], 1.2, "steel")
        n.ball(x, 1.04 + k * 0.12, 17, 2.6, ("atlas_cream", "ochre", "red2")[k])
    return finish(n, s)


# ---------------------------------------------------------------- large


def palatine():
    s, pal, n = begin("palatine", "crv", "box", 1.3, 22, 7, grate=[(-2.9, -1.9, 2.9, -0.5)])
    P.frame(n, pal, -2.0, 4, 14, 0.1)
    # the halo's ring comes in through the bow: teeth, guns riding on it, motors that turn it
    cy = -3.0
    d, a = np.hypot(n.X, n.Y - cy), np.arctan2(n.Y - cy, n.X)
    on = n.room & (n.Y < -0.5)
    ink(n, on & (d < 2.2) & (d > 1.6), 0, "corv_navy", 9)
    ink(n, on & (d < 2.2) & (d > 2.1), 9, "corv_gold", 2)
    ink(n, on & (d < 1.7) & (d > 1.6), 9, "corv_gold2")
    ink(n, on & (d < 2.32) & (d >= 2.2) & (np.mod(a * 20, 1) < 0.55), 3, "steel", 6)
    ink(n, on & (d < 1.52) & (np.mod(d, 0.3) < 0.05), 0, "corv_gold2", 2)
    for deg in (40, 65, 90, 115, 140):
        t = math.radians(deg)
        x, y = math.cos(t) * 1.9, cy + math.sin(t) * 1.9
        hot = deg == 65
        n.drum(x, y, 9.5, 9, 14, "corv_gold2")
        n.drum(x, y, 7.5, 14, 19, "corv_navy2")
        for q in (-0.09, 0.09):
            u, v = -math.sin(t) * q, math.cos(t) * q
            n.pipe([(x + u, y + v, 17), (x + u + math.cos(t) * -0.45, y + v + math.sin(t) * -0.45, 17)], 1.8, "steel")
        n.drum(x, y, 2.2, 19, 21, "lamp_red" if hot else "teal_glow")
    for sx in (-1, 1):
        n.gear(sx * 1.55, -1.02, 0.26, 3, 9, "copper", 12, "corv_gold", 5)
        P.duct(n, pal, sx * 2.25, -1.25, -0.65, 8, 10, "body", None, 1)
        n.pipe([(sx * 1.55, -1.02, 12), (sx * 1.98, -1.0, 11)], 2.2, "steel2")
    P.bank(n, pal, -0.46, 1.62, 9)
    # who is nearest, and which battery has them
    x, y = 0.0, 0.52
    d, _a, g = sight(n, pal, x, y, 1.0, 11, (0.36,), "blue2")
    t = clockwise(n, x, y)
    seg = g & (d > 0.62) & (d < 0.84)
    ink(n, seg & (np.mod(t, 30) > 5), 10, "corv_navy")
    ink(n, seg & (np.mod(t, 30) > 5) & (t > 30) & (t < 60), 10, "lamp_red", 2)
    ink(n, seg & (np.mod(t, 30) > 5) & (((t > 0) & (t < 30)) | ((t > 60) & (t < 90))), 10, "lamp_amber")
    ink(n, seg & (np.mod(t, 30) > 5) & (np.abs(t - 225) < 45), 10, "teal_glow")
    n.box(-0.1, y - 0.14, 0.1, y + 0.14, 10, 13, "corv_gold")
    n.pipe([(0, y, 13), (0.36, y - 0.36, 12)], 0.8, "lamp_red")
    n.drum(0.36, y - 0.36, 2.4, 10, 13, "lamp_white")
    n.drum(-0.3, y - 0.3, 1.6, 10, 12, "lamp_amber")
    n.drum(0.2, y + 0.42, 1.6, 10, 12, "lamp_amber")
    for sx in (-1, 1):
        for k in range(3):
            u = sx * (1.34 + k * 0.36)
            ladder(n, pal, u - 0.15, -0.22, u + 0.15, 0.8, ((0.9, 0.5, 0.75), (0.2, 0.6, 0.85))[sx > 0][k], ("teal_glow", "lamp_amber", "brass")[k])
        P.gauge(n, pal, sx * 2.6, 0.2, 0.3, 11, 3 - sx)
        P.gauge(n, pal, sx * 3.05, 0.85, 0.24, 11, 1 + sx)
    tray(n, pal, -2.45, 0.98, -1.35, 1.48, 9)
    for k in range(3):
        P.gauge(n, pal, 1.45 + k * 0.42, 1.24, 0.19, 10, 1 + k * 1.4)
    return finish(n, s, 22)


def sojourn():
    s, pal, n = begin("sojourn", "hal", "bow", 1.4, 22, 7, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-2.7, -1.8, 2.7, -0.5)])
    P.frame(n, pal, -2.0, 4, 14, 0.1)
    # the gyroscope: a heavy wheel, two rings that let it lie as it likes
    cy = -1.22
    n.drum(0, cy, 27, 0, 4, "red2")
    n.drum(0, cy, 24, 3, 5, "dark")
    gx, gy, gz = n.m._grid()
    ux, uy, uz = gx - n.x(0), gy - n.y(cy), gz - DECK - 17
    e = np.sqrt(ux ** 2 + uy ** 2 + uz ** 2)
    for (nx, ny, nz), r, c in (((0, 0, 1), 24, "brass"), ((0.5, 0.2, 0.84), 19.5, "copper")):
        flat = np.abs(ux * nx + uy * ny + uz * nz)
        n.m.fill((np.abs(e - r) < 1.5) & (flat < 1.9), c)
    nx, ny, nz = -0.36, 0.42, 0.83
    along = ux * nx + uy * ny + uz * nz
    out = np.sqrt(np.maximum(e ** 2 - along ** 2, 0))
    n.m.fill((np.abs(along) < 2.6) & (out < 14) & (out > 9), "gold")
    n.m.fill((np.abs(along) < 1.6) & (out < 9.5) & (out > 3), "gold2")
    n.m.fill((np.abs(along) < 13) & (out < 2.4), "ivory")
    for sx in (-1, 1):
        n.box(sx * 0.77 - 0.07, cy - 0.1, sx * 0.77 + 0.07, cy + 0.1, 0, 20, "brass")
        P.tank(n, pal, sx * 1.35, -1.75, -0.7, 9, "line", 11)     # fuel, in polished tanks
        P.tank(n, pal, sx * 2.02, -1.55, -0.65, 8, "trim2", 9)
        n.pipe([(sx * 1.35, -0.7, 9), (sx * 1.35, -0.5, 7), (sx * 0.5, -0.5, 7)], 1.8, "copper")
        P.valve(n, pal, sx * 1.7, -0.6, 14, 0.14)
        n.pipe([(sx * 2.02, -0.7, 8), (sx * 2.5, -0.6, 6), (sx * 2.6, -0.4, 6)], 1.8, "copper")
    P.bank(n, pal, -0.42, 1.62, 9)
    # how far: here, there, there and back
    q = pane(n, pal, -1.35, -0.24, 1.35, 1.26)
    r = np.hypot(n.X + 0.5, (n.Y - 0.72) * 1.1)
    ink(n, q, 8, "corv_navy2")
    ink(n, q & (r < 1.62 + 0.06 * np.sin(np.arctan2(n.Y - 0.72, n.X + 0.5) * 7)), 8, "corv_navy")
    ink(n, q & (np.abs(r - 0.82) < 0.02), 8, "teal_glow")
    ink(n, q & (np.abs(r - 1.62 - 0.06 * np.sin(np.arctan2(n.Y - 0.72, n.X + 0.5) * 7)) < 0.024), 8, "lamp_amber")
    stars = [(-0.5, 0.72), (-0.05, 0.42), (0.38, 0.6), (0.85, 0.16), (-1.0, 0.2), (-0.92, 1.08), (0.5, 1.08), (1.18, 0.9), (-0.42, 0.04), (0.2, -0.06)]
    for a, b in ((0, 1), (1, 2), (2, 3)):
        n.pipe([(*stars[a], 9), (*stars[b], 9)], 0.7, "gold")
    for a, b in ((0, 4), (0, 5), (2, 6), (1, 8), (6, 7)):
        n.pipe([(*stars[a], 8.5), (*stars[b], 8.5)], 0.5, "blue2")
    for k, (u, v) in enumerate(stars):
        n.drum(u, v, 2.6 if k in (0, 3) else 1.7, 8, 12 if k in (0, 3) else 10, "lamp_amber" if k == 0 else ("neon_pink" if k == 3 else "lamp_white"))
    for sx in (-1, 1):
        for k in range(2):
            u = sx * (1.66 + k * 0.37)
            ladder(n, pal, u - 0.15, -0.18, u + 0.15, 0.82, ((0.92, 0.88), (0.95, 0.7))[sx > 0][k], ("lamp_amber", "teal_glow")[k])
        P.gauge(n, pal, sx * 2.62, 0.25, 0.32, 11, 3 + sx)
        P.gauge(n, pal, sx * 3.08, 0.9, 0.24, 11, 1 - sx)
    tray(n, pal, -2.55, 1.0, -1.55, 1.5, 9)
    lamps(n, 1.6, 1.2, ("lamp_green", "lamp_green", "lamp_green", "lamp_amber", "gunmetal"), 8, 0.2)
    return finish(n, s, 22)


def stevedore():
    s, pal, n = begin("stevedore", "tid", "bow", 1.5, 26, 9, True, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-3.3, -1.8, 3.3, -0.6)])
    P.frame(n, pal, -2.0, 4, 15, 0.1)
    # the spine, and on it the six rams that shut her ribs
    P.duct(n, pal, 0, -2.0, -0.65, 9, 11, "trim", None, 4)
    n.pipe([(-2.9, -1.3, 7), (2.9, -1.3, 7)], 3.6, "steel2")
    for sx in (-1, 1):
        for k in range(3):
            x = sx * (0.85 + k * 0.85)
            y = -1.3 + 0.04 * k
            n.box(x - 0.2, y - 0.22, x + 0.2, y + 0.22, 0, 14, "teal2")
            n.box(x - 0.2, y + 0.18, x + 0.2, y + 0.22, 12, 15, "copper")
            n.drum(x, y, 4, 14, 18, "gunmetal2")
            for sy in (-1, 1):                                   # two curved jaws and what is between them
                pts = [(x + math.cos(t) * 0.36, y - 0.02 + sy * (0.18 + math.sin(t) * 0.36), 13) for t in [i * math.pi / 8 for i in range(-1, 10)]]
                n.pipe(pts, 2.0, "ochre")
            P.ram(n, pal, (x - sx * 0.3, y + 0.42, 8), (x + sx * 0.12, y + 0.24, 16))
            n.drum(x, y, 2, 18, 20, "lamp_green" if (sx, k) != (1, 1) else "lamp_red")
        P.valve(n, pal, sx * 0.44, -0.78, 14, 0.15)
        P.run(n, pal, [(sx * 3.0, -1.3, 6), (sx * 3.2, -0.9, 6), (sx * 3.2, -0.4, 6)], ("hot", "warm"), 0.13, 1.6)
    P.bank(n, pal, -0.55, 1.62, 9)
    # the ship from above: three drums a side, what is in them, whether the rib is home
    q = pane(n, pal, -1.75, -0.32, 1.75, 1.26)
    ink(n, q & (np.mod(n.X, 0.25) < 0.025) & (np.mod(n.Y, 0.16) < 0.05), 8, "st_teal2")
    n.box(-0.1, -0.2, 0.1, 1.16, 8, 11, "copper")
    n.box(-0.24, 0.98, 0.24, 1.18, 8, 12, "teal2")
    n.box(-0.18, -0.24, 0.18, -0.06, 8, 12, "teal2")
    fill = ((0.9, 0.9, 0.55), (0.9, 0.3, 0.0))
    for sx in (-1, 1):
        for k in range(3):
            y = 0.1 + k * 0.38
            a, b = sorted((sx * 0.24, sx * 1.42))
            n.box(a, y - 0.14, b, y + 0.14, 8, 11, "teal")
            n.box(a + 0.05, y - 0.09, b - 0.05, y + 0.09, 9, 11, "dark")
            f = fill[sx > 0][k]
            if f:
                n.box(a + 0.05, y - 0.09, a + 0.05 + (b - a - 0.1) * f, y + 0.09, 9, 11, ("ochre", "fabric_rust", "gold")[k])
            for u in (0.42, 1.24):
                n.box(sx * u - 0.03, y - 0.17, sx * u + 0.03, y + 0.17, 8, 13, "copper")
            n.drum(sx * 1.56, y, 2.4, 8, 11, "lamp_green" if (sx, k) != (1, 1) else "lamp_red")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.22, 0.1, 0.35, 11, 3 - sx)
        P.gauge(n, pal, sx * 2.95, 0.4, 0.28, 11, 5 + sx)
    tray(n, pal, -3.0, 0.84, -2.0, 1.45, 9)
    for k in range(6):                                           # a lever for each
        x = 1.98 + k * 0.2
        n.box(x - 0.06, 0.82, x + 0.06, 1.42, 8, 10, "dark")
        up = 0 if k == 4 else 1
        n.pipe([(x, 1.14, 9), (x, 1.32 - 0.34 * up, 16)], 1.1, "steel")
        n.ball(x, 1.32 - 0.34 * up, 17, 2.4, "red2" if k == 4 else "copper")
    return finish(n, s, 26)


def teamster():
    s, pal, n = begin("teamster", "atl", "step", 1.2, 24, 9, floor=("gunmetal", "dark", "gunmetal2"), grate=[(-1.0, -1.9, 1.0, -0.6)])
    P.frame(n, pal, -2.0, 4, 15, 0.1)
    # the coupling: two jaws shut on one another, the drawbar aft, buffers beside
    n.box(-0.26, -1.0, 0.26, -0.5, 0, 14, "steel2")
    n.box(-0.32, -0.62, 0.32, -0.5, 0, 17, "atlas_green2")
    for sx in (-1, 1):
        n.pipe([(sx * 0.2, -0.95, 11), (sx * 0.5, -1.25, 11), (sx * 0.42, -1.6, 11), (sx * 0.06, -1.68, 11)], 5.2, "steel" if sx < 0 else "gunmetal")
        n.drum(sx * 0.48, -1.28, 4.6, 0, 19, "ochre")
        n.drum(sx * 0.48, -1.28, 2, 19, 20, "dark")
        x = sx * 1.15                                            # a buffer, sprung
        n.barrel(x, -2.05, -1.93, 14, 14, "steel")
        n.barrel(x, -1.93, -1.3, 4.5, 14, "steel2")
        for k in range(6):
            n.barrel(x, -1.88 + k * 0.1, -1.83 + k * 0.1, 7.6, 14, "red2")
        P.duct(n, pal, x, -1.28, -0.75, 9, 14, "body", None, 1)
        # air: reservoir, and the hoses to the wagons
        P.tank(n, pal, sx * 2.1, -1.75, -0.75, 9, "warm" if sx < 0 else "trim", 11)
        n.pipe([(sx * 2.1, -0.75, 9), (sx * 1.8, -0.55, 11), (sx * 1.2, -0.52, 7), (sx * 0.4, -0.5, 10)], 1.9, "red2" if sx > 0 else "gunmetal2")
        n.drum(sx * 2.95, -1.35, 10, 0, 12, "atlas_green")       # what fills it
        n.drum(sx * 2.95, -1.35, 7.5, 12, 18, "gunmetal")
        for z in (13, 15, 17):
            n.drum(sx * 2.95, -1.35, 8.6, z, z + 1, "steel")
        n.drum(sx * 2.95, -1.35, 3, 18, 20, "ochre")
        n.pipe([(sx * 2.95, -1.0, 9), (sx * 2.5, -0.95, 10), (sx * 2.3, -1.1, 12)], 1.6, "copper")
        P.valve(n, pal, sx * 1.62, -1.6, 14, 0.16)
    feeds(n, pal, 3.3, -1.0, -0.42)
    P.bank(n, pal, -0.5, 1.62, 9)
    # the train on its curve
    q = pane(n, pal, -1.95, -0.3, 1.95, 1.1)
    ink(n, q & ((np.mod(n.X + 0.01, 0.35) < 0.02) | (np.mod(n.Y + 0.05, 0.28) < 0.02)), 8, "gunmetal")
    way = [(-1.8 + 3.6 * k / 60, 0.42 + 0.42 * math.sin(k / 60 * 5.0 + 0.4)) for k in range(61)]
    for sy in (-0.2, 0.2):
        n.pipe([(u, v + sy, 8.5) for u, v in way], 0.9, "atlas_cream2")
    for k0, long, c in ((40, 9, "ochre"), (27, 11, "atlas_green"), (14, 11, "atlas_green")):
        a, b = way[k0], way[k0 + long]
        for t in range(25):
            u, v = a[0] + (b[0] - a[0]) * t / 24, a[1] + (b[1] - a[1]) * t / 24
            n.drum(u, v, 4.6, 8, 12, c)
        n.pipe([(*a, 13), (*b, 13)], 0.9, "atlas_cream")
        if k0 > 14:
            n.pipe([(*a, 11), (*way[k0 - 2], 11)], 1.2, "steel")
            n.drum(*way[k0 - 1], 2.2, 10, 14, "lamp_green")
    n.drum(*way[50], 2.2, 12, 15, "lamp_white")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.45, 0.1, 0.36, 11, 3 + sx)
        ladder(n, pal, sx * 3.1 - 0.18, -0.15, sx * 3.1 + 0.18, 0.8, 0.8 if sx < 0 else 0.65, "lamp_amber")
    for k in range(3):                                           # brakes: hers, the first wagon's, the last one's
        P.gauge(n, pal, -0.46 + k * 0.46, 1.32, 0.19, 10, 4.1 + k * 0.1)
    tray(n, pal, -2.9, 0.92, -1.9, 1.46, 9)
    lamps(n, 2.0, 1.16, ("lamp_green", "lamp_green", "lamp_green", "lamp_amber", "gunmetal"), 8, 0.22)
    return finish(n, s)


def worldbreaker():
    s, pal, n = begin("worldbreaker", "opt", "box", 1.4, 24, 9, True, grate=[(-3.2, -1.8, 3.2, -0.6)])
    P.frame(n, pal, -1.95, 4, 16, 0.1)
    # the ram: its head at the bow, the rod, a cylinder you could stand in
    n.barrel(0, -2.2, -1.85, 17, 17, "hazard", 9)
    n.barrel(0, -2.02, -1.95, 16, 17, "opt_iron2")
    n.barrel(0, -1.85, -1.5, 9, 17, "steel")
    P.duct(n, pal, 0, -1.5, -0.62, 16, 17, "body", None, 3)
    n.box(-0.06, -1.25, 0.06, -0.85, 32, 35, "lamp_amber")
    for sx in (-1, 1):
        n.box(sx * 0.62 - 0.1, -1.5, sx * 0.62 + 0.1, -0.6, 0, 12, "opt_iron2")
        for k in range(4):                                       # accumulators, on end, each with its pipe in
            x = sx * (1.18 + k * 0.52)
            n.drum(x, -1.5, 7.5, 0, 17, "opt_yellow" if k % 2 == 0 else "opt_iron")
            n.ball(x, -1.5, 17, (7.5, 7.5, 6), "opt_yellow" if k % 2 == 0 else "opt_iron")
            n.drum(x, -1.5, 8.3, 9, 11, "opt_iron2")
            n.drum(x, -1.5, 2.4, 22, 25, "steel")
            n.pipe([(x, -1.25, 6), (x, -0.95, 7)], 1.9, "copper")
        n.pipe([(sx * 0.55, -0.95, 8), (sx * 2.85, -0.95, 8)], 3.4, "steel2")
        P.valve(n, pal, sx * 1.44, -0.78, 15, 0.18)
        P.valve(n, pal, sx * 2.48, -0.78, 15, 0.18)
        P.run(n, pal, [(sx * 2.85, -0.95, 7), (sx * 3.2, -0.72, 6), (sx * 3.25, -0.4, 6)], ("hot", "warm"), 0.13, 1.7)
    P.bank(n, pal, -0.52, 1.62, 9)
    # their line, and her through the middle of it
    q = pane(n, pal, -1.8, -0.3, 1.8, 1.32)
    ink(n, q & (np.abs(np.mod(np.hypot(n.X, n.Y - 1.1), 0.36) - 0.18) < 0.012), 8, "gunmetal")
    for sx in (-1, 1):
        for k in range(6):
            u, v = sx * (0.3 + k * 0.25), 0.1 + 0.02 * k * k - 0.05 * k
            c = "lamp_red" if k > 1 else "ember"
            push = 0.0 if k > 1 else 0.1 * (2 - k)
            n.box(u + sx * push - 0.07, v - 0.05, u + sx * push + 0.07, v + 0.05, 8, 11, c)
            if k < 2:
                n.pipe([(u, v + 0.04, 9), (u + sx * push, v, 9)], 0.6, "ember")
        for k in range(3):
            n.box(sx * (0.42 + k * 0.4) - 0.05, -0.16, sx * (0.42 + k * 0.4) + 0.05, -0.09, 8, 10, "lamp_red_dim")
        n.pipe([(sx * 0.3, 1.2, 9), (0, 0.12, 9)], 0.8, "lamp_amber")
    ink(n, q & (np.abs(n.X) < (n.Y - 0.3) * 0.2) & (n.Y < 1.0), 8, "opt_yellow", 3)
    n.box(-0.05, 0.7, 0.05, 0.9, 11, 12, "opt_iron2")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.25, 0.12, 0.38, 11, 3 + sx)
        for k in range(2):
            u = sx * (2.85 + k * 0.42)
            ladder(n, pal, u - 0.17, -0.2, u + 0.17, 0.78, ((0.92, 0.9), (0.85, 0.95))[sx > 0][k], "lamp_amber" if k == 0 else "ember")
    tray(n, pal, -3.0, 0.92, -2.0, 1.46, 9)
    pane(n, pal, 2.0, 0.78, 3.0, 1.42)                            # charged, clear, and the guard over the third
    for k, c in enumerate(("lamp_green", "lamp_amber", "red2")):
        n.box(2.1 + k * 0.29, 0.92, 2.3 + k * 0.29, 1.28, 8, 12 if k < 2 else 15, c)
    n.box(2.66, 0.9, 2.9, 0.96, 8, 18, "opt_yellow")
    return finish(n, s)


NOSES = {f.__name__: f for f in (strix, worldbreaker, skiff, gemini, palatine, stevedore, teamster, sojourn, mistral, starling, stiletto,
                                 tusker, cataphract, flint, aurelia, percheron)}
SIDES = {}
