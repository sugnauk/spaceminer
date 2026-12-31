#!/usr/bin/env python3
"""The rest of the game's sounds, built from recordings: menus, footwork, loot,
doors, alarms, mining, the wash, the Oruun, and the Vharr's animals.

    python3 tools/sound_rest.py OUT_DIR [name ...]

No jingles. A menu is a panel of real switches, good news is a heavy machine
seating itself with a gong's body behind it: the better the news, the bigger
the machine.
"""
import sys
from sound_real import *
from sound_special import collect, some, wet
from sound_bosses import air, bow, chain, clicks, fire, ring, rubble, steam, swell, voice, weight

OUT = {}
make = collect(OUT)
PANEL = dict(room=0.07, d=0.25, crisp=2.0)     # on a console, close to your hand
HALL = dict(room=0.3, d=1.1, crisp=3.0)


def rest(name, db, fn, takes=1, room=0.16, d=0.7, crisp=3.0, win=0.3):
    """fn(r, p) gives the dry sound; p is the pitch of this take."""
    def run(r, i):
        return deck(fades(fn(r, (1.0, 0.94, 1.06)[i]), 0.0003, 0.05), room, d, crisp)
    run.__name__ = name
    make(db, takes, win)(run)


def endless(name, db, fn, d=4.0, high=0.0):
    """A sound that runs for as long as you hold the button: the end is laid
    over the start, so it goes round without a seam."""
    def run():
        # not through make(): its fades would leave a gap at the seam
        x = tilt(fn(d + 0.5, np.random.default_rng(zlib.crc32(name.encode()))), 0, high, 900)
        n = int(SR * d); f = int(SR * 0.5)
        w = np.sqrt(np.linspace(0, 1, f))[:, None]
        y = x[:n].copy()
        y[:f] = x[:f] * w + x[n:n + f] * w[::-1]
        return level(y, db, 1.0)
    OUT[name] = run


def seat(p, big):
    """A heavy part dropping home. `big` 0..1."""
    return mix(0.5 + 0.5 * big, (steel("breech", 0.9 * p, 0.06, 0.05), 0, 0.7), (steel("iron_slam", (1.1 - 0.5 * big) * p, 0.06, 0.05 + 0.1 * big), 0.05, 0.4 + 0.5 * big), (thump(120 - 35 * big, 60 - 26 * big, 0.45, 0.05 + 0.08 * big), 0.05, 0.4 + 0.6 * big))


def bowl(p, tau, d):
    """A gong a long way down: a glow, never a tune."""
    return tilt(lowpass(ring("gong_a", p, tau, d) + 0.6 * ring("gong_b", p * 0.75, tau * 1.2, d), 2400), 2, -2)


def glass(p, tau, d):
    return ring("knife_tap", p, tau, d) + 0.35 * ring("bell", p * 0.5, tau * 0.7, d)


# ------------------------------------------------------------------- menus
rest("tick", -21, lambda r, p: mix(0.09, (steel("button", 1.35 * p, 0.012, 0.012), 0, 1), (steel("knock_b", 1.8 * p, 0.008, 0.01), 0, 0.35)), 3, **PANEL)
rest("ui_open", -19, lambda r, p: mix(0.28, (steel("button", 0.95, 0.03, 0.03), 0, 0.9), (motor("servo", 0.16, 0.75, r), 0.02, 0.3), (steel("mag_in", 0.8, 0.03, 0.03), 0.11, 0.45), (thump(130, 80, 0.12, 0.03), 0.11, 0.35)), **PANEL)
rest("ui_close", -20, lambda r, p: mix(0.24, (steel("mag_out", 0.8, 0.03, 0.03), 0, 0.6), (steel("button", 0.8, 0.03, 0.03), 0.07, 0.9), (thump(110, 65, 0.12, 0.03), 0.07, 0.4)), **PANEL)
rest("panel", -20, lambda r, p: mix(0.22, (steel("knock_a", 1.1 * p, 0.03, 0.03), 0, 0.8), (steel("rack", 1.0 * p, 0.03, 0.03), 0.02, 0.35)), 2, **PANEL)
rest("place", -17, lambda r, p: mix(0.3, (steel("knock_c", 1.2 * p, 0.05, 0.04), 0, 0.9), (steel("coin_b", 0.75 * p, 0.03, 0.04), 0.0, 0.3), (thump(130 * p, 75, 0.16, 0.035), 0, 0.5)), 2, **PANEL)
rest("notify", -19, lambda r, p: mix(0.5, (zap("em_ticks", 0.12, 0.03, 0.7, r), 0, 0.3), (steel("button", 0.7, 0.03, 0.03), 0.02, 0.8), (lowpass(ring("knife_tap", 0.42, 0.09, 0.4), 2600), 0.05, 0.45)), **PANEL)
rest("alert", -15.5, lambda r, p: mix(0.55, (steel("breech", 0.65, 0.05, 0.05), 0, 0.7), *[(tilt(drive(some("em_buzz", 0.15, 0.7, r, (90, 1800)), 3), 2, 0) * swell(0.15, 0.01, 0.03, 0.09), at, 0.9) for at in (0.02, 0.22)], (thump(95, 60, 0.2, 0.05), 0, 0.5)), **PANEL)
rest("purchase", -16, lambda r, p: mix(0.6, (steel("lever", 0.85, 0.06, 0.05), 0, 0.6), (steel("coin_a", 0.7, 0.15, 0.1), 0.08, 0.5), (seat(1.0, 0.25), 0.1, 0.8)), room=0.1, d=0.35)
rest("contract", -15, lambda r, p: mix(0.8, (steel("cloth_b", 1.1, 0.06, 0.05), 0, 0.3), (steel("thunk", 0.8, 0.08, 0.06), 0.09, 1), (steel("plate_c", 0.6, 0.08, 0.08), 0.1, 0.5), (thump(105, 48, 0.35, 0.08), 0.09, 0.8), (some("em_low", 0.55, 0.7, r, (60, 700)) * swell(0.55, 0.1, 0.15, 0.1), 0.12, 0.25)), room=0.14, d=0.5)
rest("swoop", -16, lambda r, p: mix(1.5, (air(1.45, r, 50, 900, 0.55, 0.28), 0, 0.9), (some("rumble", 1.45, 0.75, r, (30, 260)) * swell(1.45, 0.5, 0.35), 0, 0.9), (steel("swish", 0.35, 0.8, 0.2), 0.15, 0.3)), **HALL)

# ---------------------------------------------------------------- good news
rest("collect", -18, lambda r, p: mix(0.22, (steel("mag_in", 1.0 * p, 0.03, 0.03), 0, 0.6), (steel("knock_a", 1.2 * p, 0.03, 0.03), 0.01, 0.8), (thump(150 * p, 90, 0.12, 0.03), 0.01, 0.4)), 3, room=0.09, d=0.3)
rest("equip", -16, lambda r, p: mix(0.45, (steel("cloth_a", 1.0 * p, 0.1, 0.06), 0, 0.6), (steel("rack", 0.85 * p, 0.05, 0.05), 0.06, 0.7), (steel("mag_in", 0.7 * p, 0.05, 0.05), 0.17, 0.8), (thump(120, 70, 0.15, 0.04), 0.17, 0.5)), 2, room=0.12, d=0.45)
rest("deliver", -15, lambda r, p: mix(0.75, (motor("hydraulic", 0.3, 0.7, r), 0, 0.4), (seat(0.95, 0.55), 0.18, 1), (steel("chain_a", 0.7, 0.15, 0.1), 0.24, 0.3)), room=0.22)
rest("upgrade", -14.5, lambda r, p: mix(1.0, (some("ratchet", 0.32, 1.15, r) * swell(0.32, 0.02, 0.05, 0.2), 0, 0.5), (motor("servo", 0.3, 0.6, r), 0, 0.25), (seat(0.9, 0.6), 0.3, 1), (bowl(0.6, 0.18, 0.65), 0.34, 0.25)), room=0.2)
rest("build", -14.5, lambda r, p: mix(0.95, (steel("hammer_steel", 0.7, 0.05, 0.05), 0, 0.7), (some("crackle", 0.4, 1.0, r, (600, 9000)) * swell(0.4, 0.01, 0.1, 0.2), 0.08, 0.45), (motor("hydraulic", 0.35, 0.6, r), 0.1, 0.4), (seat(0.85, 0.7), 0.42, 1)), room=0.24)
rest("research", -15, lambda r, p: mix(1.5, (some("em_low", 1.3, np.linspace(0.45, 1.0, int(SR * 1.3)), r, (50, 1600)) * swell(1.3, 0.7, 0.2, 0.1), 0, 0.7), (clicks(0.6, r, 7, "button", 0.9, 0.08), 0.05, 0.35), (seat(0.85, 0.5), 0.75, 0.9), (bowl(0.55, 0.25, 0.7), 0.8, 0.3)), room=0.22)
rest("discover", -15.5, lambda r, p: mix(1.6, (thump(70, 36, 0.7, 0.2), 0, 0.7), (bowl(0.62, 0.45, 1.55), 0, 0.7), (lowpass(bow(1.5, ((0.75, 1), (1.12, 0.5)), r, 1.0, "cello_g", 0.35, 0.35, 0.4), 1100), 0, 0.5), (steel("breech", 0.6, 0.06, 0.05), 0, 0.3)), room=0.4, d=1.4, crisp=1, win=0.5)
rest("discover_big", -13, lambda r, p: mix(3.2, (weight(0.65, 1.6), 0, 0.7), (bowl(0.42, 0.9, 3.1), 0, 0.8), (lowpass(bow(3.1, ((0.5, 1), (0.75, 0.8), (1.0, 0.35)), r, 1.0, "cello_g", 0.8, 0.9, 0.8), 1000), 0, 0.8), (some("rumble", 3.0, 0.55, r, (25, 220)) * swell(3.0, 0.4, 0.8, 0.8), 0, 0.6)), room=0.5, d=2.0, crisp=1, win=0.8)
rest("clear", -13.5, lambda r, p: mix(2.0, (seat(0.75, 1.0), 0, 1), (bowl(0.5, 0.6, 1.9), 0.05, 0.6), (lowpass(bow(1.9, ((0.75, 1), (1.12, 0.6)), r, 1.0, "cello_g", 0.3, 0.6, 0.6), 1100), 0.05, 0.5), (steam(1.0, r, 0.05, 0.25, 0.25, 0.6), 0.12, 0.2)), room=0.4, d=1.6, crisp=1, win=0.5)
rest("achievement", -14.5, lambda r, p: mix(1.6, (seat(0.9, 0.7), 0, 1), (bowl(0.67, 0.4, 1.5), 0.05, 0.6), (steel("coin_c", 0.5, 0.3, 0.2), 0.08, 0.12)), room=0.32, d=1.2, crisp=1.5, win=0.5)
rest("skin", -16.5, lambda r, p: mix(0.75, (wet("rip", 0.65, 2, -1, 0.4, 0.15), 0, 0.9), (steel("cloth_b", 0.8, 0.2, 0.1), 0.05, 0.4), (wet("wet_b", 0.7), 0.25, 0.6)))

CASE = dict(room=0.1, d=0.4, crisp=3)


def power(d, r, f, up, hold, tau):
    """Current coming up in something that was off."""
    return some("em_low", d, np.linspace(f * 0.55, f, int(SR * d)), r, (50, 1300)) * swell(d, up, tau, hold)


# a sealed crate: latches and pressure let out, a bigger seal the rarer the find
rest("case_search", -19, lambda r, p: mix(0.45, (some("ratchet", 0.3, 0.8 * p, r) * swell(0.3, 0.02, 0.05, 0.2), 0, 0.7), (motor("servo", 0.3, 0.5 * p, r), 0, 0.35), (some("gas", 0.42, 0.7, r, (500, 4000)) * swell(0.42, 0.2, 0.08, 0.05), 0, 0.25)), 3, **CASE)
rest("case_0", -18.5, lambda r, p: mix(0.28, (steel("button", 0.75, 0.03, 0.03), 0, 0.9), (steam(0.25, r, 0.005, 0.02, 0.04, 1.1), 0.01, 0.5)), **CASE)
rest("case_1", -17, lambda r, p: mix(0.45, (steel("lever", 0.9, 0.05, 0.05), 0, 0.8), (steam(0.4, r, 0.008, 0.05, 0.08, 1.0), 0.02, 0.6), (steel("knock_c", 1, 0.04, 0.04), 0.02, 0.4)), **CASE)
rest("case_2", -15.5, lambda r, p: mix(0.85, (steel("breech", 0.75, 0.05, 0.05), 0, 0.9), (steam(0.8, r, 0.01, 0.15, 0.15, 0.8), 0.03, 0.8), (thump(110, 55, 0.25, 0.06), 0, 0.6), (steel("lever", 0.7, 0.08, 0.06), 0.22, 0.5)), room=0.18, d=0.8)
rest("case_3", -14, lambda r, p: mix(1.7, (steel("breech", 0.6, 0.06, 0.05), 0, 0.8), (steel("breech", 0.55, 0.06, 0.05), 0.14, 0.9), (steam(1.4, r, 0.03, 0.45, 0.3, 0.55), 0.16, 0.9), (motor("hydraulic", 0.7, 0.45, r, 0.2, 0.2), 0.2, 0.35), (thump(85, 36, 0.5, 0.12), 0.16, 0.8), (steel("iron_slam", 0.6, 0.1, 0.1), 0.95, 0.45)), room=0.3, d=1.3, win=0.5)
# searching a body: your scanner reads it, then power comes up, more of it the rarer the find
rest("loot_search", -20, lambda r, p: mix(0.45, (clicks(0.42, r, 6, "button", 1.5 * p, 0.065), 0, 0.6), (some("em_ticks", 0.42, 0.6 * p, r, (300, 3500)) * swell(0.42, 0.05, 0.06, 0.28), 0, 0.5), (some("em_low", 0.42, 0.8, r, (60, 700)) * swell(0.42, 0.15, 0.06, 0.15), 0, 0.4)), 3, **CASE)
rest("loot_0", -19, lambda r, p: mix(0.22, (steel("button", 0.85, 0.03, 0.03), 0, 1), (power(0.2, r, 1.1, 0.02, 0.02, 0.05), 0, 0.3)), **CASE)
rest("loot_1", -17.5, lambda r, p: mix(0.45, (steel("knock_a", 0.75, 0.04, 0.04), 0, 0.9), (power(0.42, r, 1.0, 0.05, 0.08, 0.1), 0, 0.6)), **CASE)
rest("loot_2", -15.5, lambda r, p: mix(0.95, (steel("breech", 0.85, 0.05, 0.05), 0, 0.7), (power(0.9, r, 0.95, 0.12, 0.25, 0.2), 0, 0.9), (thump(100, 55, 0.3, 0.07), 0, 0.5)), room=0.2, d=0.9)
rest("loot_3", -14, lambda r, p: mix(1.9, (steel("breech", 0.65, 0.06, 0.06), 0, 0.7), (power(1.8, r, 0.85, 0.3, 0.55, 0.4), 0, 1), (some("rumble", 1.8, 0.7, r, (30, 260)) * swell(1.8, 0.3, 0.4, 0.5), 0, 0.6), (thump(80, 38, 0.5, 0.12), 0, 0.7), (lowpass(bow(1.7, ((0.75, 1), (1.12, 0.4)), r, 1, "cello_g", 0.4, 0.4, 0.5), 900), 0.05, 0.35)), room=0.34, d=1.5, win=0.6)

# --------------------------------------------------------- doors and alarms
rest("clamp", -14, lambda r, p: mix(0.45, (steel("breech", 0.6 * p, 0.05, 0.05), 0, 0.7), (steel("iron_slam", 0.8 * p, 0.07, 0.07), 0.02, 0.9), (thump(105 * p, 48, 0.3, 0.07), 0.02, 0.8)), 2, room=0.24)
rest("launch", -14, lambda r, p: mix(1.0, (steel("breech", 0.65, 0.06, 0.05), 0, 0.6), (steam(0.9, r, 0.03, 0.2, 0.2, 0.6), 0.02, 0.6), (some("rumble", 0.95, 0.9, r, (40, 500)) * swell(0.95, 0.12, 0.25, 0.1), 0.02, 0.9), (thump(90, 38, 0.5, 0.12), 0.02, 0.7)), room=0.26)
rest("hangar_door", -14, lambda r, p: mix(2.9, (steel("breech", 0.5, 0.1, 0.08), 0, 0.6), (motor("hydraulic", 2.3, 0.45, r, 0.4, 0.3), 0.1, 0.6), (some("roller", 2.3, 0.45, r, (40, 1800)) * swell(2.3, 0.3, 0.12, 1.7), 0.15, 0.6), (some("rumble", 2.4, 0.6, r, (28, 260)) * swell(2.4, 0.3, 0.15, 1.7), 0.1, 0.7), (steel("groan", 0.45, 0.8, 0.3), 0.7, 0.2), (weight(0.7, 1.2), 2.25, 0.9)), room=0.42, d=1.6, crisp=2, win=0.8)
rest("hangar_seal", -15, lambda r, p: mix(1.1, (steel("iron_slam", 0.6, 0.1, 0.08), 0, 0.9), (thump(95, 40, 0.4, 0.09), 0, 0.8), (steam(1.0, r, 0.04, 0.3, 0.2, 0.75), 0.06, 0.6), (steel("breech", 0.6, 0.06, 0.05), 0.75, 0.4)), room=0.3, d=1.0)


def siren(d, r, f0, f1, up=0.08, grit=5.0):
    """A deck horn: a rough hum from real electronics, pushed until it barks."""
    n = int(SR * d); u = np.linspace(0, 1, n)
    x = loop(src("cello_g"), n, f0 + (f1 - f0) * u, r) + 0.7 * loop(src("cello_g"), n, (f0 + (f1 - f0) * u) * 1.498, r)
    return lowpass(tilt(drive(highpass(x, 80), grit), 0, 3), 3200) * swell(d, up, 0.08, d - up - 0.18)


rest("hangar_klaxon", -15, lambda r, p: mix(1.95, (siren(0.7, r, 1.3, 1.5), 0, 1), (siren(0.7, r, 1.3, 1.5), 0.95, 1)), room=0.5, d=1.6, crisp=1, win=0.5)
rest("hull_alarm", -14.5, lambda r, p: mix(0.95, (siren(0.34, r, 1.85, 1.75, 0.03, 6), 0, 1), (siren(0.34, r, 1.85, 1.75, 0.03, 6), 0.45, 1), (thump(80, 50, 0.3, 0.07), 0, 0.4)), room=0.25, crisp=2)
rest("rock_alarm", -17, lambda r, p: mix(0.16, (siren(0.13, r, 2.2, 2.1, 0.01, 6), 0, 1), (steel("button", 0.8, 0.02, 0.02), 0, 0.6)), room=0.1, d=0.3)
rest("overheat", -14, lambda r, p: mix(1.0, (steel("iron_slam", 0.95, 0.05, 0.05), 0, 0.6), (steam(0.95, r, 0.02, 0.35, 0.2, 0.8), 0.02, 1), (some("crackle", 0.8, 0.9, r, (700, 8000)) * swell(0.8, 0.02, 0.2, 0.2), 0.02, 0.25)))
rest("radio_crackle", -18, lambda r, p: mix(0.8, (steel("button", 0.9, 0.02, 0.02), 0, 0.6), (some("em_tear", 0.7, 0.8, r, (400, 3400)) * swell(0.7, 0.01, 0.1, 0.45), 0.01, 0.6), (some("em_ticks", 0.7, 0.8, r, (400, 3800)) * swell(0.7, 0.01, 0.1, 0.5), 0, 0.5), (steel("button", 0.75, 0.02, 0.02), 0.72, 0.5)), room=0.05, d=0.2)
rest("light_on", -14, lambda r, p: mix(2.3, (steel("breech", 0.55, 0.06, 0.06), 0, 0.7), (steel("plate_a", 0.7, 0.1, 0.1), 0, 0.8), (thump(90, 42, 0.4, 0.1), 0, 0.7), (some("em_low", 2.2, np.interp(np.linspace(0, 1, int(SR * 2.2)), (0, 0.25, 1), (0.5, 0.8, 0.8)), r, (50, 1500)) * swell(2.2, 0.35, 0.7, 0.6), 0.02, 0.5)), room=0.45, d=1.6, win=0.4)
rest("warp", -12, lambda r, p: mix(1.7, (some("rumble", 1.6, np.linspace(0.6, 1.25, int(SR * 1.6)), r, (28, 420)) * swell(1.6, 0.5, 0.35), 0, 1), (some("rocket", 1.6, np.linspace(0.45, 0.8, int(SR * 1.6)), r, (50, 2600)) * swell(1.6, 0.48, 0.3), 0, 0.6), (thump(74, 28, 0.9, 0.24), 0.5, 1), (cut(play(src("boom"), 0.8), 0.3, 0.3), 0.5, 0.6)), room=0.35, d=1.4, crisp=2, win=0.5)
rest("pulse", -15.5, lambda r, p: mix(0.3, (zap("em_tear", 0.25, 0.05, 0.8 * p, r), 0, 0.8), (steel("knock_c", 1.1 * p, 0.04, 0.04), 0, 0.5), (thump(150 * p, 60, 0.2, 0.045), 0, 0.9)), 3, room=0.18)
rest("explode", -10.5, lambda r, p: mix(1.5, (cut(play(src("cannon_1"), 0.75 * p), 0.2, 0.2), 0, 1), (shot("nova_b", 0.5 * p, 0.05, 0.1, 3, 3), 0, 0.7), (thump(92 * p, 30, 0.9, 0.2), 0, 1), (cut(play(src("boom"), 0.9 * p), 0.4, 0.3), 0.02, 0.6), (fire(1.2, r, 0.02, 0.15, 0.3, 0.8), 0.04, 0.35), (steel("debris", 0.75 * p, 0.6, 0.3), 0.15, 0.25)), 2, room=0.32, d=1.3)

# ------------------------------------------------------------ mining, the wash
rest("break", -14, lambda r, p: mix(0.6, (steel("rock_b", 0.85 * p, 0.12, 0.1), 0, 1), (steel("stone", 0.9 * p, 0.08, 0.08), 0, 0.7), (thump(120 * p, 50, 0.3, 0.06), 0, 0.7)), 3)
rest("break_big", -11.5, lambda r, p: mix(1.3, (rubble(1.2, r, 0.55 * p, 0.35), 0, 1), (steel("stone", 0.5 * p, 0.2, 0.2), 0, 0.8), (thump(88 * p, 32, 0.7, 0.16), 0, 1), (cut(play(src("boom"), 1.1 * p), 0.2, 0.2), 0, 0.5)), 2, room=0.26, d=1.1)
rest("fracture", -12.5, lambda r, p: mix(1.4, (steel("bone_b", 0.42, 0.15, 0.12), 0, 0.8), (steel("rock_a", 0.6, 0.15, 0.12), 0.01, 0.8), (steel("bone_a", 0.35, 0.15, 0.15), 0.13, 0.5), (rubble(1.1, r, 0.6, 0.35), 0.16, 0.8), (thump(95, 34, 0.7, 0.16), 0.15, 0.9)), room=0.24, d=1.0)
rest("rock_creak", -16.5, lambda r, p: mix(0.8, (steel("groan", 0.42 * p, 0.5, 0.2), 0, 0.7), (clicks(0.6, r, 7, "rock_c", 0.7 * p, 0.09), 0, 0.6), (some("rumble", 0.75, 0.6, r, (30, 260)) * swell(0.75, 0.2, 0.2, 0.2), 0, 0.5)), 2)
rest("rock_clean", -13, lambda r, p: mix(1.5, (steel("bone_b", 0.5, 0.08, 0.08), 0, 0.7), (steel("stone", 0.6, 0.12, 0.12), 0, 0.9), (thump(90, 36, 0.6, 0.14), 0, 0.9), (bowl(0.6, 0.35, 1.4), 0.03, 0.35), (rubble(0.8, r, 0.9, 0.25), 0.2, 0.3)), room=0.3, d=1.1)
rest("crunch", -14.5, lambda r, p: mix(0.6, (steel("scrap", 0.7 * p, 0.15, 0.1), 0, 0.8), (rubble(0.55, r, 0.9 * p, 0.12), 0, 0.7), (motor("hydraulic", 0.45, 0.55, r), 0, 0.4), (thump(100 * p, 48, 0.3, 0.07), 0.02, 0.7)), 3)
rest("wash_tick", -19, lambda r, p: mix(0.16, (steel("hammer", 0.55 * p, 0.02, 0.02), 0, 0.5), (steel("coin_b", 0.55 * p, 0.02, 0.03), 0, 0.6), (steel("knock_b", 0.8 * p, 0.02, 0.02), 0, 0.6)), 3, room=0.12, d=0.4)
rest("wash_clunk", -13.5, lambda r, p: mix(0.9, (steel("plate_a", 0.55 * p, 0.12, 0.12), 0, 1), (steel("groan", 0.6 * p, 0.2, 0.15), 0, 0.4), (thump(92 * p, 38, 0.45, 0.1), 0, 0.9), (steel("scrap", 0.7 * p, 0.25, 0.15), 0.05, 0.4)), 2, room=0.28, d=1.0)
rest("wash_done", -14, lambda r, p: mix(1.7, (motor("servo", 0.45, 0.45, r, 0.05, 0.3), 0, 0.3), (steam(0.9, r, 0.03, 0.2, 0.25, 0.6), 0, 0.5), (seat(0.75, 0.8), 0.35, 1), (bowl(0.55, 0.35, 1.2), 0.42, 0.35)), room=0.3, d=1.1, win=0.4)
rest("laser_spool", -17, lambda r, p: mix(0.45, (steel("button", 0.8, 0.03, 0.03), 0, 0.5), (some("em_low", 0.42, np.linspace(0.3, 0.65, int(SR * 0.42)), r, (45, 1500)) * swell(0.42, 0.3, 0.06, 0.03), 0, 1), (some("rumble", 0.42, 0.7, r, (40, 300)) * swell(0.42, 0.25, 0.06, 0.05), 0, 0.5)), room=0.1, d=0.3)
endless("laser_loop", -17.5, lambda d, r: mix(d, (some("em_low", d, 0.6, r, (45, 900)), 0, 1), (some("burn", d, 0.7, r, (60, 2400)), 0, 0.55), (some("em_buzz", d, 0.5, r, (80, 1500)), 0, 0.35), (some("rumble", d, 0.7, r, (35, 250)), 0, 0.5)), high=11)
endless("wash_loop", -16, lambda d, r: mix(d, (some("burn", d, 0.85, r, (60, 5000)), 0, 0.9), (some("crackle", d, 0.8, r, (500, 7000)), 0, 0.3), (some("em_low", d, 0.7, r, (50, 1200)), 0, 0.6), (some("rumble", d, 0.8, r, (35, 300)), 0, 0.5)), high=12)
endless("machine_loop", -21.5, lambda d, r: mix(d, (some("engine_a", d, 0.45, r, (30, 700)), 0, 0.8), (some("rumble", d, 0.6, r, (28, 250)), 0, 0.8), (some("hydraulic", d, 0.4, r, (60, 900)), 0, 0.35), (some("gear", d, 0.5, r, (60, 1400)), 0, 0.3)))

# ----------------------------------------------------------------- on foot
rest("foot_hit", -14.5, lambda r, p: mix(0.26, (steel("thunk", 1.15 * p, 0.04, 0.04), 0, 1), (steel("cloth_b", 1.2 * p, 0.04, 0.04), 0, 0.5), (steel("knock_c", 1.3 * p, 0.03, 0.03), 0, 0.5)), 3, room=0.12, d=0.4)
rest("foot_squelch", -14.5, lambda r, p: mix(0.3, (wet("wet_c", 1.0 * p, 2, -2, 0.08, 0.05), 0, 1), (steel("thunk", 1.1 * p, 0.04, 0.04), 0, 0.6), (steel("bone_c", 0.9 * p, 0.02, 0.03), 0, 0.25)), 3, room=0.12, d=0.4)
rest("foot_kill", -13, lambda r, p: mix(0.6, (steel("thunk", 0.75 * p, 0.08, 0.07), 0, 1), (steel("cloth_a", 0.8 * p, 0.15, 0.08), 0.02, 0.5), (steel("rattle", 0.9 * p, 0.12, 0.08), 0.1, 0.35), (thump(105 * p, 45, 0.35, 0.08), 0, 0.8), (steel("knock_c", 0.7 * p, 0.08, 0.06), 0.22, 0.6)), 3)
rest("foot_ward", -14, lambda r, p: mix(0.42, (steel("plate_b", 0.9 * p, 0.06, 0.07), 0, 0.9), (steel("hammer_steel", 0.8 * p, 0.03, 0.03), 0, 0.5), (zap("em_buzz", 0.38, 0.07, 0.8, r, 0.3), 0, 0.5)), 3)
rest("foot_hurt", -13, lambda r, p: mix(0.45, (steel("thunk", 0.85 * p, 0.06, 0.05), 0, 1), (steel("plate_c", 0.9 * p, 0.05, 0.05), 0, 0.5), (thump(120 * p, 48, 0.3, 0.07), 0, 0.9), (lowpass(play(src("grunt_c"), 1.05 * p), 1800)[:int(SR * 0.4)], 0.03, 0.25)), 3, room=0.08, d=0.3)
rest("foot_wall", -15.5, lambda r, p: mix(0.32, (steel(("metal_c", "plate_a", "rock_c")[int(p * 100) % 3], 1.1 * p, 0.04, 0.05), 0, 0.9), (steel("debris", 1.2 * p, 0.08, 0.06), 0.01, 0.35), (steel("knock_a", 0.9 * p, 0.03, 0.03), 0, 0.5)), 3)
rest("foot_ricochet", -16.5, lambda r, p: mix(0.6, (steel("hammer_steel", 1.0 * p, 0.03, 0.03), 0, 0.9), (play(ring("blade_twang", 1.0, 0.12, 0.9), np.linspace(2.4 * p, 1.4 * p, int(SR * 0.4))), 0.01, 0.35), (steel("debris", 1.1, 0.1, 0.08), 0.03, 0.2)), 3)
rest("foot_whizz", -17, lambda r, p: mix(0.24, (steel("swish", 1.7 * p, 0.06, 0.05), 0, 0.9), (some("gas", 0.22, 1.2, r, (900, 6000)) * swell(0.22, 0.05, 0.05), 0, 0.6), (steel("belt", 1.6 * p, 0.01, 0.015), 0.045, 0.6)), 3, room=0.1, d=0.4)
rest("foot_roll", -16.5, lambda r, p: mix(0.5, (steel("cloth_a", 0.8 * p, 0.25, 0.08), 0, 1), (steel("rattle", 1.1 * p, 0.2, 0.08), 0.02, 0.35), (steel("thunk", 0.8 * p, 0.05, 0.05), 0.12, 0.6), (thump(100, 55, 0.2, 0.05), 0.12, 0.4)), 2, room=0.12, d=0.4)
rest("foot_slide", -15.5, lambda r, p: mix(0.6, (thump(120 * p, 55, 0.14, 0.04), 0, 0.6), (some("roller", 0.5, 1.25 * p, r, (180, 3200)) * swell(0.5, 0.02, 0.14, 0.12), 0, 0.8), (tilt(steel("sheet", 0.6 * p, 0.2, 0.1), -3, 0), 0.01, 0.3), (steel("cloth_a", 0.7 * p, 0.3, 0.12), 0, 0.8), (steel("rattle", 1.2 * p, 0.15, 0.08), 0.05, 0.25)), 3, room=0.12, d=0.4)
rest("foot_land", -15, lambda r, p: mix(0.45, (steel("iron_slam", 0.95 * p, 0.05, 0.05), 0, 0.7), (steel("thunk", 0.7 * p, 0.06, 0.05), 0, 0.9), (thump(105 * p, 48, 0.3, 0.07), 0, 0.8), (steel("rattle", 1.0 * p, 0.1, 0.06), 0.04, 0.3)), 2)
rest("dry", -17, lambda r, p: mix(0.14, (steel("mag_out", 1.1 * p, 0.015, 0.015), 0, 0.6), (steel("button", 1.0 * p, 0.02, 0.02), 0, 0.9)), 2, room=0.1, d=0.3)
rest("slam", -11, lambda r, p: mix(0.95, (weight(0.95 * p, 1.1), 0, 1), (steel("iron_slam", 0.65 * p, 0.1, 0.1), 0, 0.6), (steel("debris", 0.8, 0.2, 0.15), 0.05, 0.25)), 2, room=0.28, d=1.0)
rest("claw_swipe", -15.5, lambda r, p: mix(0.35, (steel("swish", 0.95 * p, 0.1, 0.07), 0, 1), (air(0.32, r, 250, 4000, 0.07, 0.05), 0, 0.6), (steel("bone_c", 0.9 * p, 0.03, 0.03), 0.02, 0.25)), 3, room=0.12, d=0.4)

# ----------------------------------------------------------- Oruun: old glass
G = dict(room=0.55, d=2.0, crisp=0.0)
rest("or_hum", -18, lambda r, p: mix(1.5, (lowpass(bow(1.45, ((1.0, 1), (1.003, 0.8), (1.5, 0.3)), r, 1.0, "cello_c", 0.35, 0.4, 0.4), 900), 0, 1), (lowpass(play(glass(0.5, 0.6, 1.4), 0.5), 1600)[:int(SR * 1.4)] * swell(1.4, 0.3, 0.4, 0.3), 0, 0.2)), win=0.5, **G)
rest("or_bell", -17, lambda r, p: mix(1.9, (lowpass(glass(0.45, 0.5, 1.85), 4500), 0, 0.8), (bowl(0.8, 0.45, 1.8), 0, 0.5)), win=0.4, **G)
rest("or_crack", -15, lambda r, p: mix(0.9, (steel("glass_a", 0.6, 0.2, 0.15), 0, 0.9), (steel("bone_a", 0.6, 0.06, 0.06), 0, 0.5), (steel("glass_c", 0.7, 0.3, 0.2), 0.06, 0.5), (thump(110, 55, 0.25, 0.06), 0, 0.5)), room=0.35, d=1.4, crisp=0)
rest("or_ring", -15.5, lambda r, p: mix(3.0, (bowl(0.6, 0.9, 2.9), 0, 0.8), (lowpass(glass(0.34, 0.8, 2.9), 3500), 0, 0.5), (lowpass(bow(2.9, ((0.75, 1), (1.12, 0.6)), r, 1.0, "cello_c", 0.9, 0.6, 0.9), 900), 0, 0.5)), win=0.6, **G)

# ------------------------------------------------- the Vharr's soldiers, animals
B = dict(room=0.2, d=0.8, crisp=3)
rest("beast_growl", -15.5, lambda r, p: mix(1.2, (voice("growl_a", 1.1 * p, 0.95 * p, 2, 0.4)[:int(SR * 1.15)] * swell(1.15, 0.12, 0.25, 0.5), 0, 1), (voice("snore", 0.8 * p, 0.7 * p, 2, 0)[:int(SR * 1.1)], 0.05, 0.3)), 2, **B)
rest("beast_roar", -12.5, lambda r, p: mix(1.2, (voice("roar_b", 0.95 * p, 0.8 * p, 2.8, 0.5), 0, 1), (voice("brute_c", 0.95 * p, 0.8 * p, 2.5, 0), 0.01, 0.5)), 2, room=0.28, d=1.1)
rest("beast_bite", -14, lambda r, p: mix(0.4, (steel("bone_a", 0.85 * p, 0.05, 0.05), 0, 0.9), (wet("wet_b", 1.0 * p, 1, -2, 0.1, 0.06), 0.01, 0.6), (voice("bark_a", 0.8 * p, 0.7 * p, 2, 0.3), 0, 0.5), (thump(130, 60, 0.2, 0.04), 0, 0.5)), 2, **B)
rest("beast_hurt", -15, lambda r, p: mix(0.55, (voice("yelp", 0.85 * p, 0.7 * p, 2, 0.3), 0, 1), (voice("bark_b", 0.75 * p, 0.65 * p, 2, 0.3), 0, 0.5)), 2, **B)


def purr(r):
    """A cat under your hand (onfoot/pets.gd): a snore in 26 little beats a
    second, a shade slower and softer breathing out."""
    d = 2.6
    t = ts(d)
    breath = np.sin(2 * np.pi * t / 1.3) > 0
    beat = np.exp(-(np.cumsum(np.where(breath, 27.0, 24.0)) / SR % 1.0) * 4.5)
    lull = (0.45 + 0.55 * np.abs(np.sin(np.pi * t / 0.65)) ** 0.6) * np.where(breath, 1.0, 0.75)
    return some("snore", d, 0.8, r, (50, 1500)) * (beat * lull)[:, None] * swell(d, 0.15, 0.4, 2.0)


rest("cat_purr", -19, lambda r, p: purr(r), room=0.05, d=0.2, crisp=0)
rest("brood_spine", -15, lambda r, p: mix(0.32, (steel("bone_c", 0.8 * p, 0.04, 0.04), 0, 0.9), (steel("swish", 1.3 * p, 0.08, 0.05), 0.01, 0.6), (wet("spit_b", 0.8 * p, 1, -2, 0.08, 0.05), 0, 0.5), (thump(150, 70, 0.15, 0.04), 0, 0.4)), 3, **B)
rest("brood_hiss", -16, lambda r, p: mix(0.95, (voice("beast_hiss", 0.75 * p, 0.65 * p, 1.6, 0.3)[:int(SR * 0.9)] * swell(0.9, 0.06, 0.2, 0.35), 0, 1), (clicks(0.7, r, 8, "bug_a", 0.6 * p, 0.08), 0, 0.35)), 2, **B)
rest("brood_fill", -16, lambda r, p: mix(0.8, (wet("gulp", 0.55, 2, 0, 0.5, 0.15), 0, 0.9), (voice("burble", 0.75, 1.1, 1.6, 0.2)[:int(SR * 0.75)], 0, 0.6)), **B)
rest("brood_spit", -14.5, lambda r, p: mix(0.42, (wet("spit_a", 0.7 * p, 3, 0), 0, 1), (thump(150 * p, 65, 0.2, 0.05), 0, 0.6)), 2, **B)
rest("acid_splash", -14.5, lambda r, p: mix(1.05, (wet("splash", 0.85 * p, 1, -1, 0.25, 0.15), 0, 1), (some("boiling", 1.0, 1.2, r, (300, 7000)) * swell(1.0, 0.1, 0.3, 0.2), 0.05, 0.4), (some("gas", 1.0, 0.9, r, (1200, 8000)) * swell(1.0, 0.08, 0.25, 0.15), 0.05, 0.3)), 2, **B)
rest("brood_call", -13, lambda r, p: mix(1.9, (voice("monster_c", 0.75, 0.6, 2.6, 0.5), 0, 1), (voice("mantis_b", 0.6, 0.48, 2.4, 0.3), 0.05, 0.6)), room=0.42, d=1.6, win=0.6)
rest("nest_beat", -15.5, lambda r, p: mix(1.1, (thump(74, 34, 0.4, 0.09), 0, 1), (thump(66, 32, 0.4, 0.09), 0.3, 0.8), (wet("wet_d", 0.4, 4, -9), 0, 0.5), (wet("wet_c", 0.4, 4, -9), 0.3, 0.4)), room=0.35, d=1.2, crisp=2)
rest("nest_door", -15, lambda r, p: mix(0.9, (wet("mud", 0.7, 2, -2, 0.5, 0.2), 0, 0.9), (wet("rip", 0.55, 2, -2, 0.4, 0.2), 0.05, 0.6), (steel("bone_b", 0.6, 0.15, 0.1), 0.3, 0.5), (steel("groan", 0.5, 0.4, 0.15), 0, 0.25)), room=0.28)
rest("burrow", -14, lambda r, p: mix(1.5, (rubble(1.4, r, 0.5, 0.6), 0, 0.9), (some("rumble", 1.45, 0.6, r, (28, 300)) * swell(1.45, 0.3, 0.35, 0.5), 0, 1), (steel("mud", 0.5, 0.5, 0.3), 0.3, 0.5)), **B)
rest("wing", -15.5, lambda r, p: mix(0.55, (air(0.5, r, 60, 1400, 0.13, 0.1), 0, 1), (steel("cloth_a", 0.6 * p, 0.2, 0.1), 0.03, 0.6), (thump(85, 50, 0.3, 0.07), 0.08, 0.4)), 2, **B)

# -------------------------------------------------- your lights off (lights_out.gd)
def murmur(d, r, p=1.0):
    """Somebody whispering on a radio far off: breath through a mouth that keeps
    changing shape, a syllable at a time, with no words in it."""
    n = int(SR * d)
    x = np.zeros((n, 2))
    at = 0.12
    while at < d - 0.45:
        for _ in range(int(r.integers(2, 6))):           # a few syllables, then a breath
            s = float(r.uniform(0.09, 0.2))
            if at + s > d - 0.25:
                break
            f1, f2 = r.uniform(380, 820) * p, r.uniform(1100, 2300) * p
            hiss = r.normal(size=(int(SR * s), 1)).repeat(2, 1)
            y = 1.0 * lowpass(highpass(hiss, f1 * 0.8), f1 * 1.25) + 0.8 * lowpass(highpass(hiss, f2 * 0.88), f2 * 1.14)
            if r.uniform() < 0.4:                        # an s or a t in front of it
                k = int(SR * 0.05)
                y[:k] += 0.55 * highpass(hiss[:k], 2500)
            y = y * np.sin(np.linspace(0, np.pi, len(y)))[:, None] ** 0.7 * r.uniform(0.5, 1.0)
            add(x, y, at)
            at += s * r.uniform(0.85, 1.15)
        at += r.uniform(0.12, 0.35)
    return unit(lowpass(highpass(x, 420), 3000))


rest("dark_cut", -15, lambda r, p: mix(1.3, (steel("lever", 0.8, 0.06, 0.05), 0, 0.7), (steel("breech", 0.6, 0.06, 0.06), 0.03, 0.8), (thump(84, 38, 0.5, 0.12), 0.04, 0.8), (some("em_low", 1.2, np.interp(np.linspace(0, 1, int(SR * 1.2)), (0, 1), (0.8, 0.3)), r, (50, 900)) * swell(1.2, 0.01, 0.35), 0.03, 0.55)), room=0.35, d=1.2)
rest("dark_lamp", -23, lambda r, p: mix(0.45, (steel("button", 0.75 * p, 0.02, 0.02), 0, 1), (steel("knock_b", 1.2 * p, 0.01, 0.015), 0.004, 0.4), (ring("glass_a", 1.5 * p, 0.05, 0.3), 0.03, 0.12), (some("em_ticks", 0.12, p, r, (900, 5000)) * swell(0.12, 0.005, 0.03), 0, 0.25)), 3, room=0.22, d=0.6)
rest("dark_cool", -26, lambda r, p: mix(1.1, (clicks(1.0, r, 4, "metal_c", 1.3 * p, 0.21), 0, 0.8), (steel("groan", 0.38 * p, 0.35, 0.2), 0.25, 0.3)), 3, room=0.4, d=1.2)
rest("dark_ping", -22, lambda r, p: mix(1.7, (lowpass(ring("bell", 1.1, 0.3, 1.5), 1500), 0, 0.8), (thump(196, 190, 0.8, 0.2), 0, 0.5), (lowpass(ring("bell", 1.1, 0.25, 1.0), 900), 0.42, 0.22)), room=0.4, d=1.5, crisp=0)
rest("dark_sweep", -22, lambda r, p: mix(1.8, (some("em_low", 1.7, np.interp(np.linspace(0, 1, int(SR * 1.7)), (0, 0.4, 1), (0.7, 1.0, 0.6)), r, (90, 1100)) * swell(1.7, 0.6, 0.4), 0, 1), (some("gas", 1.7, 0.4, r, (200, 900)) * swell(1.7, 0.65, 0.35), 0, 0.3)), room=0.2)
rest("dark_whisper", -25, lambda r, p: mix(2.6, (murmur(2.5, r, p), 0, 0.8), (some("em_ticks", 2.5, 0.7, r, (500, 3000)) * swell(2.5, 0.2, 0.6, 1.4), 0, 0.12), (some("em_tear", 2.5, 0.6, r, (600, 2600)) * swell(2.5, 0.15, 0.6, 1.5), 0, 0.10)), 3, room=0.05, d=0.3, crisp=0, win=0.5)


if __name__ == "__main__":
    want = sys.argv[2:]
    for nm in OUT:
        if not want or any(nm.startswith(w) for w in want):
            save(os.path.join(sys.argv[1], nm + ".wav"), OUT[nm]())
