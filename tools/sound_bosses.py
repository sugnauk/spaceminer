#!/usr/bin/env python3
"""Bosses fought on foot (godot/src/onfoot/duels/), built from recordings with
the tools of sound_real.py.

    python3 tools/sound_bosses.py OUT_DIR [name ...]

Nothing marks an attack before it lands, so the sound of the wind-up is a
warning you learn: every cue starts at once and has a shape of its own. Voices
are real throats, slowed down or pushed; machines are real machines.
"""
import sys
from sound_real import *
from sound_real import roar
from sound_special import collect, some, wet

OUT = {}
make = collect(OUT)


def boss(name, db, fn, takes=1, room=0.28, d=0.9, crisp=4.0, win=0.3, open_air=False):
    """fn(r, p) gives the dry sound; p is the pitch of this take."""
    def run(r, i):
        x = fades(fn(r, (1.0, 0.93, 1.06)[i]), 0.0003, 0.06)
        if open_air:
            return tilt(place(x, 0.1, 0.6, 0.02, 1500, 0.0, 200, 5), 0, crisp, 1500)
        return deck(x, room, d, crisp)
    run.__name__ = name
    make(db, takes, win)(run)


# ------------------------------------------------------------------- parts
def voice(name, a, b=None, push=2.0, sub=0.4, hi=3.0):
    """A throat, at speed `a` sliding to `b`, with the same throat an octave
    down inside it: a bigger chest."""
    b = a if b is None else b
    n = int(len(src(name)) / ((a + b) / 2)) + 1
    x = play(src(name), np.linspace(a, b, n))
    y = drive(tilt(x, 0, hi, 1200), push)
    if sub:
        y = y + sub * fit(unit(play(src(name), np.linspace(a, b, n) * 0.5)), len(y))
    return fades(unit(y), 0.002, 0.05)


def swell(d, up, tau, hold=0.0):
    t = ts(d)[:, None]
    return np.minimum(t / up, 1) ** 1.6 * np.exp(-np.maximum(t - up - hold, 0) / tau) * np.minimum((d - t) / 0.05, 1)


def air(d, r, lo, hi, up, tau):
    """Something big going through the air."""
    return some("gas", d, 0.5, r, (lo, hi)) * swell(d, up, tau)


def steam(d, r, up=0.02, hold=0.2, tau=0.2, rate=0.8):
    return mix(d, (some("gas", d, rate, r, (250, 9000)) * swell(d, up, tau, hold), 0, 0.8), (cut(play(src("hiss"), rate), hold, tau), 0, 0.5), (some("rumble", d, 0.9, r, (60, 500)) * swell(d, up, tau, hold), 0, 0.3))


def fire(d, r, up=0.05, hold=0.3, tau=0.3, rate=0.8):
    return mix(d, (some("burn", d, rate, r, (60, 4000)) * swell(d, up, tau, hold), 0, 0.8), (play(src("fire_b"), rate), 0, 0.5), (some("rumble", d, 0.8, r, (30, 300)) * swell(d, up, tau, hold), 0, 0.5))


def weight(p, big=1.0):
    """A great weight coming down on a floor."""
    return mix(0.9, (thump(105 * p, 34, 0.7 / 1, 0.13 * big), 0, 1), (steel("big_thump", 0.75 * p, 0.12, 0.1 * big), 0, 0.8), (lowpass(shot("mosin_a", 0.45 * p, 0.04, 0.08, 2.4, 2), 2600), 0, 0.6))


def bow(d, notes, r, rate=1.0, name="cello_c", up=0.1, hold=None, tau=0.3):
    """Real strings, held. notes: speeds against the recording."""
    hold = d - up - tau if hold is None else hold
    return mix(d, *[(some(name, d, rate * q, r) * swell(d, up, tau, max(hold, 0)), 0, g) for q, g in notes])


def chain(d, r, n, rate=0.6, start=0.0, step=0.07):
    x = np.zeros((int(SR * d), 2))
    for k in range(n):
        add(x, steel(("chain_a", "chain_b", "scrap")[k % 3], rate * r.uniform(0.85, 1.15), 0.05, 0.05), start + step * k * r.uniform(0.9, 1.1), r.uniform(0.5, 1))
    return x


def rubble(d, r, rate=0.7, tau=0.3):
    return mix(d, (cut(play(src("rock_a"), rate), 0.2, tau), 0, 0.8), (cut(play(src("rock_c"), rate * 1.1), 0.2, tau), 0.03, 0.6), (steel("mud", rate, 0.2, 0.2), 0, 0.5))


def ring(name, rate, tau, d):
    x = fit(play(src(name), rate), int(SR * d))
    return x * np.exp(-ts(d) / tau)[:, None]


# ------------------------------------------------ the Tinman: a furnace that walks
boss("tin_creak", -17, lambda r, p: mix(0.55, (steel("groan", 0.75, 0.3, 0.1), 0, 1), (motor("hydraulic", 0.42, 0.7, r), 0, 0.35), (steel("wood_squeak", 0.4, 0.2, 0.1), 0.05, 0.25)))
boss("tin_heave", -15, lambda r, p: mix(1.2, (motor("hydraulic", 1.05, 0.55, r, 0.5, 0.1), 0, 0.7), (steel("groan", 0.5, 0.7, 0.2), 0.05, 0.7), (chain(1.0, r, 6, 0.5, 0.1, 0.14), 0, 0.25), (fire(1.1, r, 0.8, 0.1, 0.1, 0.5), 0, 0.35), (steel("breech", 0.55, 0.1, 0.1), 1.0, 0.35)))
boss("tin_cock", -14, lambda r, p: mix(0.55, (steel("pump_action", 0.55, 0.3, 0.1), 0, 1), (steel("breech", 0.6, 0.08, 0.06), 0.02, 0.6), (steel("iron_slam", 0.8, 0.08, 0.08), 0.27, 0.7)))
boss("tin_scrape", -17, lambda r, p: mix(0.5, (steel("sheet", 0.5, 0.3, 0.08), 0, 0.8), (some("crackle", 0.4, 0.7, r, (800, 8000)) * swell(0.4, 0.03, 0.1, 0.2), 0, 0.3), (steel("debris", 0.7, 0.2, 0.1), 0, 0.5)))
boss("tin_drag", -16, lambda r, p: mix(0.7, (steel("sheet", 0.38, 0.5, 0.1), 0, 0.7), (some("roller", 0.6, 0.6, r) * swell(0.6, 0.1, 0.1, 0.3), 0, 0.5), (steel("mud", 0.55, 0.3, 0.2), 0.05, 0.4)))
boss("tin_whistle", -17, lambda r, p: mix(0.7, (lowpass(cut(play(src("pipe_low"), np.linspace(0.75, 1.15, int(SR * 0.55))), 0.4, 0.08), 2600), 0, 0.4), (steam(0.68, r, 0.25, 0.25, 0.08, 0.9), 0, 0.9), (steel("rattle", 0.8, 0.4, 0.1), 0, 0.3)))
boss("tin_roar", -11, lambda r, p: mix(1.8, (voice("roar_a", 0.62, 0.5, 3, 0.7), 0.05, 0.9), (voice("monster_b", 0.75, 0.6, 3, 0.3), 0, 0.5), (fire(1.7, r, 0.15, 0.9, 0.3, 0.6), 0, 0.7), (steel("groan", 0.45, 0.8, 0.3), 0.1, 0.3)), win=0.6, room=0.35)
boss("tin_swing", -16, lambda r, p: mix(0.45, (air(0.42, r, 90, 1800, 0.12, 0.08), 0, 1), (steel("swish", 0.45 * p, 0.2, 0.1), 0, 0.6), (steel("groan", 0.9, 0.1, 0.06), 0, 0.2)), 2, 0.2)
boss("tin_slam", -9.5, lambda r, p: mix(1.0, (weight(0.9 * p, 1.3), 0, 1), (steel("iron_slam", 0.55 * p, 0.12, 0.12), 0, 0.7), (steel("plate_a", 0.5 * p, 0.15, 0.15), 0.004, 0.6), (steel("debris", 0.8, 0.25, 0.2), 0.05, 0.3)), 2, 0.36, 1.2)
boss("tin_boom", -9, lambda r, p: mix(1.2, (shot("nova_b", 0.5, 0.06, 0.12, 3, 3), 0, 1), (cut(play(src("cannon_1"), 0.7), 0.15, 0.15), 0, 0.6), (thump(98, 33, 0.8, 0.17), 0, 0.8), (fire(1.0, r, 0.01, 0.1, 0.2, 0.9), 0.02, 0.4), (steel("scrap", 0.8, 0.3, 0.2), 0.12, 0.2)), room=0.36, d=1.2)
boss("tin_steam", -14.5, lambda r, p: mix(1.05, (steam(1.0, r, 0.02, 0.45, 0.2, 0.75), 0, 1), (steel("thunk", 0.7, 0.1, 0.06), 0, 0.4)))
boss("tin_flame", -13, lambda r, p: mix(1.95, (fire(1.9, r, 0.06, 1.2, 0.3, 0.75), 0, 1), (some("fire_a", 1.8, 0.7, r) * swell(1.8, 0.05, 0.3, 1.1), 0, 0.5), (steam(1.8, r, 0.05, 1.1, 0.3, 0.45), 0, 0.3)), win=0.6)
boss("tin_clang", -12, lambda r, p: mix(1.0, (steel("hammer_steel", 0.55 * p, 0.12, 0.1), 0, 1), (ring("gong_b", 0.75 * p, 0.3, 0.95), 0, 0.6), (steel("plate_b", 0.6 * p, 0.1, 0.12), 0.002, 0.7), (thump(120, 60, 0.2, 0.05), 0, 0.5)), 2, 0.3)
boss("tin_vent", -13.5, lambda r, p: mix(1.3, (steam(1.2, r, 0.03, 0.6, 0.25, 0.6), 0, 1), (steel("iron_slam", 0.7, 0.1, 0.1), 0, 0.5), (fire(1.1, r, 0.1, 0.4, 0.25, 0.7), 0.05, 0.5)))
boss("tin_fall", -10, lambda r, p: mix(2.4, (voice("monster_a", 0.6, 0.38, 2.5, 0.5), 0, 0.5), (steel("groan", 0.4, 1.2, 0.3), 0.2, 0.6), (weight(0.95), 0.75, 0.6), (weight(0.75, 1.5), 1.35, 1), (steel("plate_a", 0.45, 0.2, 0.2), 1.36, 0.6), (play(src("scrap_b"), 0.75), 1.4, 0.35), (steam(1.2, r, 0.1, 0.5, 0.3, 0.6), 1.1, 0.35)), room=0.36, d=1.3, win=0.5)
boss("tin_step", -14, lambda r, p: mix(0.45, (steel("iron_slam", 0.65 * p, 0.05, 0.06), 0, 0.8), (thump(95 * p, 42, 0.3, 0.06), 0, 1), (steel("metal_a", 0.7 * p, 0.05, 0.07), 0.01, 0.5), (steel("rattle", 0.9, 0.1, 0.05), 0.06, 0.2)), 3)

# ------------------------------------------------ Ivy Sorrow: quick and light, a spade and open graves
boss("ivy_rasp", -18, lambda r, p: mix(0.5, (voice("rasp", 1.0, 0.85, 2, 0.15), 0, 0.7), (steel("blade_out", 0.8, 0.2, 0.1), 0.03, 0.4), (play(src("breath_a"), 1.3), 0, 0.5)))
boss("ivy_breath", -19, lambda r, p: mix(0.65, (play(src("breath_a"), np.linspace(0.8, 1.15, int(SR * 0.6))), 0, 1), (voice("snore", 1.6, 1.8, 1.5, 0), 0, 0.25)))
boss("ivy_laugh", -16, lambda r, p: mix(1.1, *[(voice(("person_a", "person_c", "person_b")[k % 3], q, q * 0.86, 1.8, 0.12)[int(SR * 0.12):int(SR * 0.3)] * np.exp(-ts(0.18) / 0.07)[:, None], 0.03 + 0.15 * k, g) for k, (q, g) in enumerate(((1.35, 0.7), (1.5, 0.9), (1.42, 1), (1.3, 0.8), (1.16, 0.6), (1.0, 0.45)))], (voice("rasp", 0.9, 0.7, 2, 0.2), 0.1, 0.25)), room=0.4, d=1.3)
boss("ivy_shovel", -15.5, lambda r, p: mix(0.6, (steel("sheet", 0.95 * p, 0.12, 0.08), 0, 0.7), (rubble(0.55, r, 1.1 * p, 0.12), 0.02, 0.8), (steel("mud", 1.0 * p, 0.15, 0.1), 0.02, 0.6)), 2, 0.18)
boss("ivy_hum", -18, lambda r, p: mix(1.1, (lowpass(bow(1.05, ((1.0, 1), (1.19, 0.6)), r, 1.0, "cello_d", 0.25, None, 0.3), 1500), 0, 0.8), (some("em_low", 1.0, 0.8, r, (60, 900)) * swell(1.0, 0.4, 0.2, 0.3), 0, 0.5), (play(src("breath_a"), 0.6), 0.05, 0.3)), room=0.4, d=1.2)
boss("ivy_swish", -15.5, lambda r, p: mix(0.35, (steel("swish", 1.0 * p, 0.1, 0.06), 0, 1), (air(0.3, r, 400, 5000, 0.06, 0.05), 0, 0.6), (ring("knife_tap", 0.9 * p, 0.08, 0.3), 0.04, 0.2)), 3, 0.15)
boss("ivy_dig", -13, lambda r, p: mix(0.85, (rubble(0.8, r, 0.75 * p, 0.2), 0, 1), (thump(130 * p, 50, 0.3, 0.07), 0, 0.8), (steel("sheet", 0.7 * p, 0.06, 0.06), 0, 0.5), (steel("wood_slam", 0.8, 0.1, 0.08), 0.01, 0.4)), 2, 0.2)
boss("ivy_latch", -14, lambda r, p: mix(0.65, (steel("breech", 0.95, 0.1, 0.08), 0, 1), (steel("spring", 0.8, 0.15, 0.1), 0.05, 0.4), (wet("gulp", 0.8), 0.15, 0.6), (some("em_low", 0.5, 1.0, r) * swell(0.5, 0.1, 0.15, 0.1), 0.1, 0.35)))
boss("ivy_snap", -14, lambda r, p: mix(0.45, (steel("bone_a", 0.9, 0.08, 0.06), 0, 0.8), (steel("breech", 1.15, 0.05, 0.05), 0, 0.8), (zap("em_ticks", 0.35, 0.08, 1.1, r), 0.01, 0.35)))
boss("ivy_scream", -12, lambda r, p: mix(1.3, (voice("scream_b", 0.95, 0.72, 3, 0.3), 0, 1), (voice("scream_a", 0.72, 0.62, 2.5, 0), 0.02, 0.6), (voice("person_a", 1.15, 0.7, 3, 0.3), 0.01, 0.6)), room=0.45, d=1.6, crisp=2)
boss("ivy_spill", -14, lambda r, p: mix(1.1, (steel("glass_b", 0.8, 0.2, 0.1), 0, 0.5), (wet("splash", 0.75, 3, 0, 0.5, 0.2), 0.03, 1), (wet("wet_c", 0.6, 2, -2, 0.4, 0.2), 0.15, 0.7), (steel("iron_slam", 1.0, 0.05, 0.05), 0, 0.5)))
boss("ivy_knock", -15, lambda r, p: mix(0.6, (steel("wood_slam", 0.75, 0.1, 0.08), 0, 1), (steel("knock_a", 0.6, 0.1, 0.06), 0.0, 0.6), (steel("wood_slam", 0.7, 0.1, 0.08), 0.2, 0.8), (thump(110, 60, 0.2, 0.05), 0, 0.5)))

# ------------------------------------------------ Fleet Admiral Holt: a sword, and the ship that obeys her
def pipe(d, r, bends):
    """A bosun's pipe: air over a hole, bent by the hand."""
    n = int(SR * d); x = play(loop(src("pipe_high"), int(n * 1.6), 1.0, r), np.interp(np.linspace(0, 1, n), *bends))
    return mix(d, (x * swell(d, 0.03, 0.06, d - 0.12), 0, 1), (some("gas", d, 1.0, r, (1500, 9000)) * swell(d, 0.02, 0.05, d - 0.12), 0, 0.25))


def horn(d, r, speeds, up=0.06):
    """A ship's horn: strings pushed until the reed barks."""
    n = int(SR * d); u = np.linspace(0, 1, n)
    x = sum(loop(src("cello_g"), n, np.interp(u, *speeds) * q, r) for q in (1, 1.498, 2.01))
    return mix(d, (tilt(drive(highpass(x, 90), 6), 0, 3, 900) * swell(d, up, 0.1, d - up - 0.2), 0, 1), (some("rumble", d, 1.0, r, (60, 900)) * swell(d, up, 0.1, d - up - 0.2), 0, 0.25))


boss("holt_draw", -16.5, lambda r, p: mix(0.5, (steel("blade_out", 0.75, 0.3, 0.1), 0, 1), (steel("sheet", 1.3, 0.15, 0.08), 0, 0.35), (ring("knife_tap", 0.75, 0.15, 0.4), 0.14, 0.3)))
boss("holt_step", -18, lambda r, p: mix(0.3, (steel("knock_b", 0.8 * p, 0.05, 0.04), 0, 1), (steel("wood_slam", 1.1 * p, 0.04, 0.04), 0, 0.6), (steel("button", 0.7 * p, 0.03, 0.04), 0.06, 0.3)), 2)
boss("holt_swish", -15.5, lambda r, p: mix(0.35, (steel("swish", 0.85 * p, 0.1, 0.07), 0, 1), (air(0.3, r, 300, 6000, 0.07, 0.05), 0, 0.6), (ring("blade_wobble", 1.0 * p, 0.08, 0.3), 0.03, 0.2)), 3, 0.18)
boss("holt_ring", -13.5, lambda r, p: mix(0.95, (steel("hammer_steel", 1.0 * p, 0.03, 0.04), 0, 0.9), (ring("knife_tap", 0.65 * p, 0.25, 0.9), 0, 0.6), (ring("blade_twang", 0.8 * p, 0.2, 0.9), 0.004, 0.4), (ring("gong_a", 1.3 * p, 0.2, 0.9), 0, 0.3)), 2, 0.34)
boss("holt_order", -19, lambda r, p: pipe(0.66, r, ((0, 0.22, 0.3, 1), (0.72, 0.74, 1.0, 1.0))), room=0.35, crisp=0)
boss("holt_lock", -15, lambda r, p: mix(0.4, (steel("breech", 0.75, 0.08, 0.06), 0, 1), (motor("servo", 0.2, 0.8, r), 0, 0.3), (steel("plate_c", 0.8, 0.06, 0.06), 0.13, 0.6)))
boss("holt_whistle", -18, lambda r, p: mix(0.95, (some("gas", 0.9, 0.55, r, (500, 4500)) * swell(0.9, 0.7, 0.08), 0, 0.8), (lowpass(play(loop(src("pipe_low"), int(SR * 1.6), 1, r), np.linspace(1.5, 0.75, int(SR * 0.88))), 2200) * swell(0.88, 0.6, 0.1), 0, 0.22), (some("rumble", 0.9, 1.0, r, (80, 700)) * swell(0.9, 0.7, 0.08), 0, 0.5)), room=0.2)
boss("holt_gun", -9.5, lambda r, p: mix(1.0, (shot("tikka_b", 0.55 * p, 0.05, 0.09, 3, 2), 0, 1), (cut(play(src("cannon_2"), 0.75 * p), 0.12, 0.12), 0, 0.6), (thump(108, 36, 0.6, 0.13), 0, 0.8), (steel("breech", 0.6, 0.1, 0.08), 0.22, 0.25), (steel("plate_b", 0.6, 0.1, 0.1), 0.01, 0.3)), 2, 0.38, 1.2)
boss("holt_klaxon", -15.5, lambda r, p: mix(1.4, (horn(0.6, r, ((0, 0.25, 1), (1.6, 2.35, 2.35)), 0.03), 0, 1), (horn(0.62, r, ((0, 0.25, 1), (1.6, 2.35, 2.2)), 0.03), 0.68, 1)), room=0.4, d=1.4, crisp=0)
boss("holt_door", -13, lambda r, p: mix(0.9, (motor("hydraulic", 0.7, 0.8, r, 0.1, 0.06), 0, 0.8), (steel("plate_a", 0.5, 0.12, 0.12), 0.0, 0.7), (some("roller", 0.65, 0.7, r) * swell(0.65, 0.05, 0.05, 0.5), 0, 0.5), (steel("slam", 0.75, 0.1, 0.1), 0.62, 0.8)))
boss("holt_slam", -11, lambda r, p: mix(0.75, (steel("slam", 0.6 * p, 0.12, 0.12), 0, 1), (weight(1.1 * p), 0, 0.8), (steel("plate_a", 0.55 * p, 0.1, 0.12), 0.003, 0.7), (steel("debris", 0.9, 0.15, 0.1), 0.08, 0.2)), 2, 0.36)
boss("holt_light", -15, lambda r, p: mix(1.7, (bow(1.65, ((1.0, 1), (1.5, 0.7), (2.0, 0.45)), r, 1.0, "cello_g", 0.7, 0.4, 0.4), 0, 0.8), (some("em_coil", 1.6, 0.35, r, (50, 1800)) * swell(1.6, 0.9, 0.3, 0.2), 0, 0.6), (some("rumble", 1.6, 0.8, r, (30, 300)) * swell(1.6, 0.8, 0.3, 0.3), 0, 0.6), (steel("breech", 0.45, 0.15, 0.1), 0.0, 0.3)), room=0.45, d=1.6, win=0.6)

# ------------------------------------------------ Forgemistress Kell: four tons of loader suit
boss("kell_servo", -16, lambda r, p: mix(0.5, (motor("hydraulic", 0.44, 0.9 * p, r), 0, 0.9), (motor("servo", 0.4, 0.55 * p, r), 0, 0.4), (steel("breech", 0.7, 0.06, 0.06), 0.0, 0.4)), 2)
boss("kell_claw", -14.5, lambda r, p: mix(0.5, (steel("rack", 0.6, 0.15, 0.1), 0, 0.7), (steel("sheet", 0.9, 0.12, 0.08), 0, 0.5), (steel("plate_c", 0.7, 0.08, 0.08), 0.17, 0.9), (motor("hydraulic", 0.3, 1.2, r), 0, 0.4)))
boss("kell_chain", -15, lambda r, p: mix(0.9, (chain(0.85, r, 12, 0.6, 0, 0.055), 0, 1), (motor("gear", 0.75, 0.7, r), 0, 0.5), (steel("ratchet", 0.6, 0.5, 0.1), 0, 0.5)))
boss("kell_horn", -14, lambda r, p: mix(1.05, (horn(0.34, r, ((0, 1), (1.5, 1.5)), 0.03), 0, 1), (horn(0.55, r, ((0, 1), (1.5, 1.46)), 0.03), 0.42, 1)), room=0.42, d=1.5, crisp=0)
boss("kell_steam", -15, lambda r, p: steam(0.95, r, 0.02, 0.35, 0.2, 0.9 * p), 2)
boss("kell_swing", -15.5, lambda r, p: mix(0.55, (air(0.5, r, 70, 1400, 0.16, 0.1), 0, 1), (motor("hydraulic", 0.4, 1.1, r), 0, 0.4), (steel("swish", 0.4, 0.25, 0.1), 0.02, 0.5)), 2, 0.2)
boss("kell_hammer", -9.5, lambda r, p: mix(1.05, (weight(0.85 * p, 1.4), 0, 1), (steel("hammer_steel", 0.4 * p, 0.12, 0.12), 0, 0.8), (steel("slam", 0.5 * p, 0.12, 0.14), 0.002, 0.7), (ring("gong_b", 0.5 * p, 0.25, 0.9), 0, 0.3), (steam(0.6, r, 0.02, 0.1, 0.12), 0.18, 0.2)), 2, 0.38, 1.3)
boss("kell_ladle", -15, lambda r, p: mix(1.2, (some("roller", 1.1, 0.55, r) * swell(1.1, 0.2, 0.1, 0.75), 0, 0.8), (motor("gear", 1.1, 0.55, r), 0, 0.5), (steel("groan", 0.6, 0.7, 0.2), 0.05, 0.4), (chain(1.1, r, 7, 0.45, 0.1, 0.14), 0, 0.3), (steel("plate_b", 0.55, 0.1, 0.1), 1.0, 0.6)))
boss("kell_door", -13, lambda r, p: mix(0.85, (motor("gear", 0.65, 0.75, r), 0, 0.6), (chain(0.7, r, 8, 0.55, 0, 0.07), 0, 0.4), (steel("sheet", 0.5, 0.4, 0.1), 0, 0.5), (steel("iron_slam", 0.6, 0.12, 0.12), 0.58, 1)))
boss("kell_jet", -12.5, lambda r, p: mix(1.35, (fire(1.3, r, 0.03, 0.7, 0.2, 0.95), 0, 1), (roar(0.9, r, lambda u: min(u * 8, 1) * (1 - u) ** 0.4, lambda u: 0.9 - 0.4 * u), 0, 0.5), (steam(1.2, r, 0.03, 0.6, 0.2, 0.5), 0, 0.35)), win=0.5)
boss("kell_pour", -14, lambda r, p: mix(1.45, (some("boiling", 1.4, 0.55, r) * swell(1.4, 0.12, 0.2, 0.9), 0, 0.9), (fire(1.4, r, 0.1, 0.8, 0.25, 0.6), 0, 0.6), (wet("mud", 0.4, 3, -2, 0.8, 0.3), 0, 0.5), (some("crackle", 1.4, 0.9, r, (600, 9000)) * swell(1.4, 0.15, 0.2, 0.8), 0, 0.4)), win=0.5)
boss("kell_stamp", -9.5, lambda r, p: mix(0.95, (steel("slam", 0.45 * p, 0.12, 0.13), 0, 0.9), (weight(0.8 * p, 1.2), 0, 1), (steel("hammer_steel", 0.5 * p, 0.08, 0.1), 0, 0.7), (steam(0.6, r, 0.02, 0.1, 0.12), 0.12, 0.25)), 3, 0.36, 1.1)
boss("kell_ingot", -12.5, lambda r, p: mix(0.6, (steel("hammer_steel", 0.75 * p, 0.05, 0.08), 0, 1), (ring("metal_c", 0.7 * p, 0.15, 0.55), 0, 0.6), (thump(125, 60, 0.2, 0.05), 0, 0.6), (steam(0.5, r, 0.02, 0.05, 0.1), 0.02, 0.4)), 2)
boss("kell_burst", -11, lambda r, p: mix(1.4, (steel("metal_b", 0.7, 0.2, 0.2), 0, 0.7), (wet("splash", 0.6, 3, 0, 0.7, 0.25), 0.02, 1), (steam(1.35, r, 0.05, 0.6, 0.3, 0.7), 0.03, 0.8), (thump(105, 40, 0.5, 0.12), 0, 0.6), (some("boiling", 1.2, 0.7, r) * swell(1.2, 0.1, 0.3, 0.4), 0.1, 0.4)), room=0.34, d=1.2, win=0.5)
boss("kell_down", -13, lambda r, p: mix(2.3, (loop(src("hydraulic"), int(SR * 1.9), np.linspace(0.95, 0.22, int(SR * 1.9)), r) * swell(1.9, 0.03, 0.5, 0.7), 0, 0.8), (steel("groan", 0.5, 0.9, 0.3), 0.3, 0.5), (weight(0.95), 1.55, 0.9), (steel("plate_b", 0.5, 0.12, 0.15), 1.56, 0.6), (steam(1.0, r, 0.05, 0.3, 0.3, 0.6), 1.2, 0.4)), win=0.5)
boss("kell_step", -13.5, lambda r, p: mix(0.5, (steel("plate_c", 0.6 * p, 0.05, 0.06), 0, 0.7), (thump(90 * p, 38, 0.35, 0.07), 0, 1), (steel("big_thump", 0.9 * p, 0.06, 0.06), 0, 0.6), (motor("servo", 0.25, 0.6 * p, r), 0.04, 0.25)), 3)

# ------------------------------------------------ Thornmother: a beast in a hedge, in the open
O = dict(open_air=True, crisp=3)
boss("thorn_growl", -17, lambda r, p: mix(0.75, (voice("beast_low", 1.15 * p, 1.0 * p, 2.5, 0.35)[int(SR * 0.3):int(SR * 0.98)] * swell(0.68, 0.04, 0.15, 0.4), 0, 1), (voice("snore", 1.3, 1.1, 2, 0), 0, 0.25)), 2, **O)
boss("thorn_hiss", -17, lambda r, p: mix(0.7, (voice("beast_hiss", 1.9, 1.5, 1.8, 0.15), 0, 0.9), (play(src("breath_a"), 0.95), 0, 0.6)), **O)
boss("thorn_rake", -13.5, lambda r, p: mix(0.4, (steel("swish", 0.8 * p, 0.1, 0.06), 0, 0.8), (wet("rip", 1.1 * p, 0, 2, 0.12, 0.08), 0.03, 0.8), (steel("wood_a", 1.3 * p, 0.08, 0.06), 0.03, 0.4)), 3, **O)
boss("thorn_crouch", -16.5, lambda r, p: mix(1.15, (voice("beast_low", 0.7, 0.95, 2.5, 0.5)[:int(SR * 1.1)] * swell(1.1, 0.7, 0.1, 0.2), 0, 1), (play(src("leaves"), 0.6), 0, 0.3), (steel("wood_squeak", 0.5, 0.4, 0.1), 0.2, 0.2)), **O)
boss("thorn_leap", -13.5, lambda r, p: mix(0.6, (voice("bark_b", 0.75, 0.6, 3, 0.5), 0, 1), (air(0.55, r, 100, 2500, 0.15, 0.15), 0, 0.6), (rubble(0.4, r, 1.2, 0.08), 0, 0.4)), 1, **O)
boss("thorn_land", -11.5, lambda r, p: mix(0.65, (thump(115, 42, 0.45, 0.1), 0, 1), (rubble(0.6, r, 0.8, 0.12), 0, 0.8), (steel("big_thump", 0.8, 0.1, 0.1), 0, 0.7), (voice("grunt_b", 1.0, 0.85, 2.5, 0.4), 0.02, 0.5)), **O)
boss("thorn_gulp", -16, lambda r, p: mix(0.9, (wet("gulp", 0.6, 3, 0), 0, 0.9), (wet("wet_c", 0.7, 2, 0, 0.3, 0.1), 0.25, 0.7), (voice("snore", 0.95, 1.15, 2, 0.3), 0, 0.5), (wet("gulp", 0.75, 2, 0), 0.5, 0.7)), **O)
boss("thorn_spit", -14, lambda r, p: mix(0.5, (wet("spit_a", 0.75, 3, 2), 0, 1), (voice("bark_b", 1.0, 0.8, 2.5, 0.3), 0, 0.5), (thump(160, 70, 0.15, 0.04), 0, 0.5)), **O)
boss("thorn_splash", -14, lambda r, p: mix(1.0, (wet("splash", 0.85 * p, 2, 0, 0.3, 0.15), 0, 0.9), (wet("wet_b", 0.7 * p, 3, 0, 0.2, 0.1), 0, 0.7), (some("gas", 0.95, 0.8, r, (1200, 9000)) * swell(0.95, 0.05, 0.25, 0.25), 0.02, 0.35)), 2, **O)
boss("thorn_whistle", -17.5, lambda r, p: mix(0.85, (play(src("pipe_up"), 0.95), 0, 0.6), (play(src("pipe_up"), 1.35), 0.42, 0.7), (some("gas", 0.8, 0.9, r, (1200, 8000)) * swell(0.8, 0.02, 0.1, 0.5), 0, 0.3)), open_air=True, crisp=0)
boss("thorn_hound", -14, lambda r, p: mix(0.75, (voice("bark_a", 0.7 * p, 0.6 * p, 3, 0.5), 0, 1), (voice("bark_b", 0.95 * p, 0.8 * p, 3, 0.4), 0.27, 0.9), (voice("beast_low", 1.5 * p, 1.4 * p, 2.5, 0)[:int(SR * 0.6)] * swell(0.6, 0.1, 0.1, 0.3), 0.05, 0.35)), 3, **O)
boss("thorn_creak", -15, lambda r, p: mix(1.1, (steel("wood_squeak", 0.42, 0.6, 0.2), 0, 0.7), (steel("wood_a", 0.55, 0.6, 0.2), 0.1, 0.8), (steel("blade_wobble", 0.5, 0.4, 0.2), 0, 0.15), (steel("bone_c", 0.6, 0.1, 0.1), 0.55, 0.6), (play(src("leaves"), 0.7), 0.2, 0.3)), **O)
boss("thorn_burst", -12.5, lambda r, p: mix(0.75, (steel("wood_a", 0.75 * p, 0.2, 0.12), 0, 0.9), (rubble(0.7, r, 0.9 * p, 0.15), 0, 0.8), (thump(130 * p, 50, 0.3, 0.07), 0, 0.8), (steel("bone_b", 0.7 * p, 0.1, 0.1), 0.01, 0.6)), 3, **O)
boss("thorn_rustle", -19, lambda r, p: mix(1.0, (play(src("leaves"), 0.8), 0, 0.8), (play(src("leaves"), 1.1), 0.3, 0.7), (steel("wood_a", 1.2, 0.1, 0.1), 0.35, 0.3), (play(src("breath_a"), 0.8), 0.15, 0.3)), **O)
boss("thorn_howl", -11.5, lambda r, p: mix(1.8, (voice("roar_b", 0.6, 0.52, 3, 0.4), 0, 0.9), (voice("howl", 0.55, 0.42, 2.5, 0.3), 0.05, 0.7), (voice("scream_b", 0.62, 0.5, 2.5, 0), 0.05, 0.3)), win=0.6, **O)
boss("thorn_hurt", -14, lambda r, p: mix(0.6, (voice("yelp", 1.0 * p, 0.75 * p, 3, 0.4), 0, 1), (voice("scream_b", 1.5 * p, 1.2 * p, 2.5, 0), 0, 0.35)), 2, **O)
boss("thorn_pant", -18.5, lambda r, p: mix(1.1, *[(voice("snore", q, q * 0.9, 1.8, 0.2)[int(SR * 0.05):int(SR * 0.3)] * swell(0.25, 0.05, 0.06, 0.06), 0.01 + 0.27 * k, g) for k, (q, g) in enumerate(((1.5, 0.8), (1.2, 1), (1.5, 0.75), (1.15, 0.9)))], (play(src("breath_a"), 0.7), 0, 0.4)), **O)
boss("thorn_step", -18, lambda r, p: mix(0.28, (rubble(0.25, r, 1.3 * p, 0.05), 0, 0.8), (thump(130 * p, 65, 0.14, 0.03), 0, 0.8), (play(src("leaves"), 1.6 * p), 0, 0.3)), 3, **O)

# ------------------------------------------------ the Crownless King: black iron, and the hand that pulls
H = dict(room=0.42, d=1.5)
boss("king_heave", -15, lambda r, p: mix(0.75, (voice("grunt_a", 0.72, 0.85, 3, 0.7), 0, 0.9), (steel("sheet", 0.45, 0.4, 0.12), 0, 0.5), (steel("groan", 0.7, 0.4, 0.1), 0, 0.35)), **H)
boss("king_grunt", -14.5, lambda r, p: mix(0.5, (voice("grunt_c", 0.72, 0.6, 3, 0.7), 0, 1), (steel("metal_a", 0.8, 0.08, 0.08), 0, 0.3)), **H)
boss("king_step", -13, lambda r, p: mix(0.55, (thump(88 * p, 36, 0.4, 0.08), 0, 1), (steel("metal_a", 0.55 * p, 0.06, 0.08), 0, 0.8), (steel("iron_slam", 0.7 * p, 0.05, 0.07), 0.004, 0.6), (steel("chain_a", 0.6 * p, 0.1, 0.08), 0.07, 0.15)), 3, **H)
boss("king_crouch", -15, lambda r, p: mix(0.7, (steel("groan", 0.6, 0.45, 0.1), 0, 0.8), (voice("monster_b", 1.4, 1.7, 3, 0.2), 0, 0.6), (steel("rack", 0.45, 0.2, 0.1), 0.05, 0.4)), **H)
boss("king_swing", -14, lambda r, p: mix(0.5, (air(0.48, r, 80, 2200, 0.13, 0.09), 0, 1), (steel("swish", 0.5 * p, 0.2, 0.1), 0, 0.7), (ring("blade_wobble", 0.45 * p, 0.15, 0.45), 0.05, 0.25)), 2, 0.3)
boss("king_slam", -9, lambda r, p: mix(1.25, (weight(0.8 * p, 1.5), 0, 1), (steel("rock_a", 0.6 * p, 0.25, 0.2), 0.01, 0.6), (steel("iron_slam", 0.5 * p, 0.12, 0.14), 0, 0.7), (ring("gong_b", 0.6 * p, 0.35, 1.2), 0, 0.35), (steel("debris", 0.7, 0.3, 0.25), 0.08, 0.3)), 3, **H)
boss("king_void", -14, lambda r, p: mix(1.05, (some("em_coil", 1.0, 0.3, r, (45, 1600)) * swell(1.0, 0.8, 0.08), 0, 0.8), (some("rumble", 1.0, 0.7, r, (30, 260)) * swell(1.0, 0.75, 0.1), 0, 0.8), (steel("breech", 0.5, 0.1, 0.1), 0, 0.4), (voice("monster_b", 1.2, 1.4, 2, 0), 0, 0.25)), **H)
boss("king_pull", -13, lambda r, p: mix(1.6, (some("gas", 1.55, 0.35, r, (60, 1800)) * swell(1.55, 1.1, 0.12, 0.15), 0, 0.8), (some("em_buzz", 1.5, 0.25, r, (40, 1200)) * swell(1.5, 0.9, 0.15, 0.3), 0, 0.6), (some("rumble", 1.5, 0.6, r, (28, 200)) * swell(1.5, 0.6, 0.2, 0.5), 0, 0.7), (steel("groan", 0.4, 0.9, 0.3), 0.2, 0.3)), win=0.5, **H)
boss("king_burst", -8.5, lambda r, p: mix(1.6, (shot("arisaka", 0.4, 0.09, 0.18, 3, 2), 0, 1), (cut(play(src("boom"), 0.75), 0.25, 0.3), 0, 0.9), (thump(86, 28, 1.1, 0.26), 0, 0.9), (some("em_tear", 0.8, 0.5, r, (80, 5000)) * swell(0.8, 0.004, 0.2, 0.05), 0, 0.4), (steel("rock_a", 0.6, 0.4, 0.3), 0.1, 0.3)), win=0.4, **H)
boss("king_horns", -16, lambda r, p: mix(0.9, (steel("breech", 0.6, 0.1, 0.08), 0, 0.7), (steel("iron_slam", 0.9, 0.06, 0.06), 0.13, 0.6), (some("em_buzz", 0.8, 0.45, r, (60, 2000)) * swell(0.8, 0.4, 0.15, 0.1), 0.05, 0.6), (air(0.8, r, 200, 3500, 0.5, 0.12), 0.05, 0.5)), **H)
boss("king_horn", -12.5, lambda r, p: mix(0.6, (steel("swish", 0.7 * p, 0.1, 0.08), 0, 0.5), (steel("hammer_steel", 0.7 * p, 0.06, 0.08), 0.05, 0.9), (steel("rock_b", 0.8 * p, 0.1, 0.1), 0.05, 0.6), (thump(130, 55, 0.25, 0.06), 0.05, 0.6)), 2, **H)
boss("king_eclipse", -12.5, lambda r, p: mix(2.2, (bow(2.1, ((0.5, 1), (0.53, 0.8), (0.75, 0.5)), r, 1.0, "cello_c", 0.8, 0.6, 0.6), 0, 0.8), (ring("gong_a", 0.35, 0.9, 2.1), 0, 0.7), (some("rumble", 2.1, 0.6, r, (28, 250)) * swell(2.1, 1.0, 0.4, 0.5), 0, 0.8), (steel("breech", 0.4, 0.15, 0.15), 0.0, 0.4)), win=0.6, room=0.5, d=2.0)
boss("king_vent", -14, lambda r, p: mix(1.2, (steam(1.15, r, 0.05, 0.4, 0.25, 0.5), 0, 0.9), (voice("snore", 0.6, 0.5, 2, 0.6), 0, 0.5), (steel("sheet", 0.6, 0.2, 0.1), 0, 0.3)), **H)
boss("king_roar", -10, lambda r, p: mix(1.95, (voice("monster_c", 0.6, 0.48, 3.5, 0.7), 0, 0.9), (voice("roar_c", 0.5, 0.42, 3, 0.4), 0.03, 0.7), (voice("monster_a", 0.8, 0.65, 3, 0.4), 0, 0.5), (some("rumble", 1.8, 0.7, r, (30, 300)) * swell(1.8, 0.2, 0.4, 0.9), 0, 0.5)), win=0.6, room=0.5, d=2.0)

# ------------------------------------------------ Dax Hollow: a rail gun with a blade, and a capacitor on his back
def bank(d, r, a, b, up, tau=0.05):
    """Current filling something up: low, rough, and climbing."""
    n = int(SR * d); u = np.linspace(0, 1, n)
    return mix(d, (drive(lowpass(loop(src("em_buzz"), n, a + (b - a) * u ** 1.6, r), 3400), 2.5) * swell(d, up, tau), 0, 0.8), (some("crackle", d, 1.0, r, (600, 8000)) * swell(d, up, tau) * u[:, None] ** 2, 0, 0.35), (some("rumble", d, 0.9, r, (40, 300)) * swell(d, up, tau), 0, 0.4))


def beep(d, r, speed, name="em_coil"):
    """A dry electric tick from a small box."""
    return mix(d, (steel("button", 1.0 * speed, 0.03, 0.03), 0, 0.8), (lowpass(some(name, d, 0.9 * speed, r), 2500) * swell(d, 0.004, 0.03, 0.05), 0, 0.5))


boss("dax_edge", -16.5, lambda r, p: mix(0.5, (steel("blade_out", 0.95, 0.2, 0.1), 0, 1), (steel("ar_bolt", 0.9, 0.1, 0.06), 0, 0.5), (motor("servo", 0.25, 1.0, r), 0.02, 0.2)))
boss("dax_charge", -15, lambda r, p: mix(0.8, (bank(0.76, r, 0.3, 1.0, 0.7), 0, 1), (steel("breech", 0.9, 0.08, 0.06), 0, 0.5)))
boss("dax_snap", -15.5, lambda r, p: mix(0.5, (steel("rack", 1.0, 0.12, 0.06), 0, 1), (steel("breech", 1.1, 0.06, 0.05), 0.18, 0.7)))
boss("dax_hold", -14.5, lambda r, p: mix(1.35, (bank(1.3, r, 0.22, 1.1, 1.2), 0, 1), (steel("breech", 0.7, 0.08, 0.06), 0, 0.5), (steel("rattle", 0.9, 0.8, 0.2), 0.3, 0.2)))
boss("dax_jet", -14.5, lambda r, p: mix(0.65, (steam(0.62, r, 0.25, 0.1, 0.1, 1.1), 0, 0.8), (roar(0.45, r, lambda u: u, lambda u: 0.6 + 0.6 * u), 0.05, 0.5), (steel("breech", 1.1, 0.05, 0.05), 0, 0.4)))
boss("dax_dash", -12.5, lambda r, p: mix(0.7, (roar(0.35, r, lambda u: (1 - u) ** 1.2, lambda u: 1.1 - 0.5 * u), 0, 0.9), (steel("puff", 0.6, 0.15, 0.1), 0, 0.6), (thump(130, 55, 0.25, 0.06), 0, 0.6), (steel("cloth_a", 1.2, 0.2, 0.1), 0.05, 0.25)))
boss("dax_rail", -9.5, lambda r, p: mix(1.0, (shot("tikka_a", 0.75 * p, 0.035, 0.06, 3.2, 1), 0, 1), (shot("mosin_a", 0.55 * p, 0.05, 0.08, 2.5, 3), 0.001, 0.7), (zap("em_tear", 0.5, 0.09, 1.1, r), 0, 0.5), (thump(120, 40, 0.45, 0.1), 0, 0.7), (steel("breech", 0.85, 0.08, 0.06), 0.3, 0.2)), 2, 0.36, 1.1)
boss("dax_swish", -15.5, lambda r, p: mix(0.32, (steel("swish", 1.15 * p, 0.1, 0.05), 0, 1), (air(0.28, r, 500, 7000, 0.05, 0.05), 0, 0.6)), 2, 0.16)
boss("dax_beep", -20, lambda r, p: beep(0.18, r, 1.0 * p), 2, 0.2, 0.5, 2)
boss("dax_blow", -10, lambda r, p: mix(0.95, (shot("nova_b", 0.6 * p, 0.05, 0.1, 3, 2), 0, 1), (zap("em_tear", 0.6, 0.12, 0.8, r), 0, 0.5), (thump(105, 38, 0.55, 0.13), 0, 0.8), (steel("debris", 1.0, 0.25, 0.2), 0.06, 0.25)), 2, 0.34)
boss("dax_arc", -12, lambda r, p: mix(2.05, (some("em_tear", 2.0, 0.75, r, (120, 6000)) * swell(2.0, 0.02, 0.25, 1.5), 0, 0.7), (some("crackle", 2.0, 0.8, r) * swell(2.0, 0.02, 0.25, 1.5), 0, 0.7), (some("em_buzz", 2.0, 0.4, r, (50, 1500)) * swell(2.0, 0.05, 0.25, 1.4), 0, 0.6), (shot("tikka_b", 0.7, 0.03, 0.05, 3), 0, 0.7)), win=0.5)
boss("dax_vent", -13.5, lambda r, p: mix(1.2, (steam(1.15, r, 0.02, 0.5, 0.25, 0.8), 0, 1), (steel("breech", 0.7, 0.1, 0.08), 0, 0.7), (bank(1.0, r, 0.9, 0.25, 0.02, 0.3), 0, 0.4)))
boss("dax_fuse", -14, lambda r, p: mix(1.2, (some("crackle", 1.15, 0.9, r, (400, 9000)) * swell(1.15, 0.05, 0.1, 0.9), 0, 0.9), (bank(1.15, r, 0.4, 1.2, 1.0), 0, 0.7), (steel("rattle", 1.1, 0.9, 0.1), 0, 0.3)))
boss("dax_down", -13.5, lambda r, p: mix(1.8, (bank(1.4, r, 1.0, 0.12, 0.02, 0.6), 0, 0.8), (voice("person_a", 0.8, 0.6, 2.5, 0.3), 0.05, 0.6), (steel("metal_a", 0.9, 0.1, 0.1), 0.85, 0.7), (weight(1.3, 0.8), 0.86, 0.5), (steel("debris", 1.1, 0.3, 0.2), 0.95, 0.25)))
boss("dax_step", -19, lambda r, p: mix(0.24, (steel("knock_b", 1.1 * p, 0.04, 0.03), 0, 1), (steel("button", 0.9 * p, 0.03, 0.03), 0.02, 0.4)), 2)

# ------------------------------------------------ the Gravekeeper: a coffin on a chain, and a bell
K = dict(room=0.42, d=1.5)


def tomb(d, r, rate, tau):
    """A cracked iron bell."""
    return mix(d, (ring("gong_a", rate, tau, d), 0, 1), (ring("gong_b", rate * 0.8, tau * 0.8, d), 0, 0.8), (ring("metal_c", rate * 0.7, tau * 0.6, d), 0.0, 0.4), (steel("hammer_steel", 0.5, 0.05, 0.06), 0, 0.5))


boss("keep_chain", -15, lambda r, p: mix(0.7, (chain(0.65, r, 9, 0.5 * p, 0, 0.06), 0, 1), (steel("scrap", 0.55 * p, 0.3, 0.12), 0, 0.5)), 2, **K)
boss("keep_creak", -16.5, lambda r, p: mix(0.65, (steel("wood_squeak", 0.5, 0.4, 0.1), 0, 1), (steel("groan", 0.9, 0.3, 0.1), 0.03, 0.4)), **K)
boss("keep_groan", -15, lambda r, p: mix(1.4, (voice("monster_c", 0.62, 0.52, 2.5, 0.6)[:int(SR * 1.35)] * swell(1.35, 0.35, 0.2, 0.6), 0, 1), (chain(1.3, r, 6, 0.45, 0.2, 0.17), 0, 0.3)), win=0.5, **K)
boss("keep_grunt", -15, lambda r, p: mix(0.48, (voice("brute_b", 0.8 * p, 0.7 * p, 2.5, 0.5), 0, 1), (steel("belt", 0.9, 0.1, 0.1), 0, 0.25)), **K)
boss("keep_lever", -14, lambda r, p: mix(0.6, (steel("lever", 0.75, 0.45, 0.1), 0, 1), (steel("breech", 0.85, 0.06, 0.06), 0.28, 0.4)), room=0.35)
boss("keep_rumble", -14, lambda r, p: mix(1.05, (some("roller", 1.0, 0.4, r) * swell(1.0, 0.2, 0.15, 0.6), 0, 0.8), (some("rumble", 1.0, 0.8, r, (35, 500)) * swell(1.0, 0.2, 0.15, 0.6), 0, 0.8), (steel("wood_a", 0.45, 0.6, 0.2), 0, 0.3), (chain(1.0, r, 6, 0.5, 0.05, 0.14), 0, 0.25)), win=0.5, **K)
boss("keep_bell", -11.5, lambda r, p: tomb(3.0, r, 0.42, 1.1), room=0.45, d=2.4, crisp=1, win=0.5)
boss("keep_sigh", -17, lambda r, p: mix(1.4, (play(src("breath_a"), 0.48), 0, 1), (voice("snore", 0.8, 0.6, 1.8, 0.5), 0.05, 0.4), (ring("gong_a", 0.5, 0.4, 1.3), 0.1, 0.12)), **K)
boss("keep_soul", -16, lambda r, p: mix(1.1, (voice("scream_a", 0.6 * p, 0.8 * p, 1.6, 0), 0, 0.6), (some("gas", 1.05, 0.5, r, (150, 3000)) * swell(1.05, 0.3, 0.2, 0.3), 0, 0.7), (some("em_low", 1.05, 0.6, r, (50, 700)) * swell(1.05, 0.3, 0.2, 0.3), 0, 0.5)), 2, **K)
boss("keep_swing", -14.5, lambda r, p: mix(0.5, (air(0.46, r, 70, 1500, 0.15, 0.1), 0, 1), (chain(0.4, r, 5, 0.7 * p, 0, 0.06), 0, 0.4), (steel("swish", 0.4 * p, 0.25, 0.1), 0, 0.5)), 2, 0.3)
boss("keep_slam", -9.5, lambda r, p: mix(1.15, (weight(0.85 * p, 1.3), 0, 1), (steel("wood_slam", 0.45 * p, 0.15, 0.12), 0, 0.8), (steel("wood_a", 0.5 * p, 0.25, 0.2), 0.01, 0.4), (steel("scrap", 0.6, 0.3, 0.2), 0.02, 0.4), (steel("rock_c", 0.8, 0.3, 0.2), 0.05, 0.3)), 2, **K)
boss("keep_shot", -9.5, lambda r, p: mix(0.95, (shot("w94_a" if p == 1 else "w94_b", 0.72, 0.05, 0.09, 3, 2), 0, 1), (shot("arisaka", 0.55 * p, 0.05, 0.1, 2.5, 3), 0.001, 0.7), (thump(115, 42, 0.45, 0.1), 0, 0.7)), 2, **K)
boss("keep_cough", -15.5, lambda r, p: mix(1.25, (voice("cough", 0.7, 0.62, 2.2, 0.5), 0, 1), (voice("cough", 0.62, 0.55, 2.2, 0.5), 0.5, 0.8), (play(src("breath_a"), 0.6), 0.2, 0.3)), **K)
boss("keep_fall", -11, lambda r, p: mix(2.6, (voice("monster_a", 0.55, 0.4, 2, 0.5), 0, 0.6), (chain(1.6, r, 9, 0.45, 0.4, 0.13), 0, 0.4), (weight(0.85, 1.4), 1.25, 1), (steel("wood_slam", 0.45, 0.15, 0.15), 1.26, 0.7), (tomb(1.3, r, 0.42, 0.5), 1.28, 0.35)), win=0.5, **K)

# ------------------------------------------------ Orrin Vale: polite, quick, and a pocket full of coins
def ha(speeds, r, names=("person_b", "person_a"), sub=0.3, step=0.17, tau=0.06):
    d = step * len(speeds) + 0.3
    return mix(d, *[(voice(names[k % len(names)], q, q * 0.88, 1.6, sub)[int(SR * 0.1):int(SR * 0.28)] * np.exp(-ts(0.18) / tau)[:, None], step * k, 1 - 0.12 * k) for k, q in enumerate(speeds)])


boss("vale_draw", -16.5, lambda r, p: mix(0.45, (steel("blade_out", 1.15, 0.2, 0.1), 0, 1), (steel("wood_hit", 1.4, 0.04, 0.04), 0, 0.5)))
boss("vale_heel", -17.5, lambda r, p: mix(0.22, (steel("knock_a", 1.15 * p, 0.04, 0.03), 0, 1), (steel("wood_hit", 1.2 * p, 0.03, 0.03), 0, 0.6)), 2, 0.3)
boss("vale_tut", -17, lambda r, p: mix(0.5, (steel("wood_hit", 1.7, 0.02, 0.02), 0, 0.7), (steel("wood_hit", 1.6, 0.02, 0.02), 0.2, 0.8), (steel("button", 1.4, 0.02, 0.02), 0, 0.4), (steel("button", 1.3, 0.02, 0.02), 0.2, 0.4), (play(src("breath_a"), 1.6), 0.02, 0.2)))
boss("vale_cock", -16, lambda r, p: mix(0.35, (steel("hammer", 0.95, 0.1, 0.05), 0, 1), (steel("cylinder", 1.1, 0.15, 0.05), 0.08, 0.7)))
boss("vale_coin", -16, lambda r, p: mix(0.95, (steel("coin_a", 0.9 * p, 0.3, 0.12), 0, 0.8), (steel("coin_b", 1.1 * p, 0.12, 0.08), 0.28, 0.5), (ring("bell", 0.4 * p, 0.2, 0.9), 0.0, 0.18)), 2)
boss("vale_smoke", -15, lambda r, p: mix(0.7, (steel("puff", 0.45, 0.3, 0.15), 0, 1), (steel("cloth_a", 0.8, 0.3, 0.1), 0.02, 0.6), (thump(140, 60, 0.25, 0.06), 0, 0.5), (some("gas", 0.6, 0.7, r, (300, 4000)) * swell(0.6, 0.03, 0.15, 0.1), 0, 0.4)))
boss("vale_laugh", -16.5, lambda r, p: ha((1.0, 0.95, 0.9, 0.82), r), room=0.4, d=1.2)
boss("vale_snap", -15, lambda r, p: mix(0.3, (steel("bone_c", 1.1, 0.02, 0.03), 0, 1), (steel("wood_hit", 1.5, 0.02, 0.02), 0, 0.5)), room=0.4)
boss("vale_swish", -16, lambda r, p: mix(0.3, (steel("swish", 1.3 * p, 0.08, 0.05), 0, 1), (ring("knife_tap", 1.1 * p, 0.06, 0.25), 0.03, 0.2)), 2, 0.18)
boss("vale_stick", -14.5, lambda r, p: mix(0.55, (steel("wood_slam", 1.1, 0.05, 0.05), 0, 0.9), (ring("blade_wobble", 1.2, 0.2, 0.5), 0.005, 0.5), (steel("knife_tap", 0.9, 0.05, 0.05), 0, 0.5)))
boss("vale_hush", -14.5, lambda r, p: mix(0.5, (tilt(lowpass(cut(play(src("sup9_a" if p == 1 else "sup9_b"), 0.8 * p), 0.04, 0.05), 3600, 1), 5, 0, 700), 0, 1), (thump(140, 65, 0.15, 0.035), 0, 0.5), (steel("1911_slide", 1.1, 0.06, 0.05), 0.05, 0.25)), 2, 0.25)
boss("vale_guns", -10, lambda r, p: mix(0.95, *[(shot(("ak_a", "ar_a", "m12_a", "ak_b", "sks_a", "ar_b")[k], 0.8 * r.uniform(0.92, 1.08), 0.035, 0.05, 2.4, 1), 0.0 + 0.085 * k * r.uniform(0.85, 1.15), r.uniform(0.7, 1)) for k in range(6)], (steel("debris", 1.0, 0.3, 0.2), 0.1, 0.25)), 2, 0.36, 1.1)
boss("vale_burst", -11.5, lambda r, p: mix(0.65, (shot("m12_a", 0.75 * p, 0.04, 0.06, 2.8, 1), 0, 1), (thump(130, 50, 0.3, 0.07), 0, 0.6), (steel("coin_a", 1.2 * p, 0.15, 0.1), 0.02, 0.5)), 2)
boss("vale_hurt", -15, lambda r, p: mix(0.65, (voice("person_c", 1.0 * p, 0.8 * p, 2.2, 0.35), 0, 1), (steel("cloth_b", 1.0, 0.2, 0.1), 0.02, 0.3)), 2)
boss("vale_breath", -18.5, lambda r, p: mix(1.0, (play(src("breath_a"), 0.85), 0, 1), (play(src("breath_a"), 1.05), 0.48, 0.8), (voice("snore", 1.5, 1.4, 1.5, 0), 0.02, 0.2)))
boss("vale_count", -17, lambda r, p: mix(0.45, (steel("coin_b", 1.0 * p, 0.08, 0.06), 0, 1), (ring("bell", 0.55 * p, 0.12, 0.4), 0, 0.25)), 2)

# ------------------------------------------------ Greenwing: a mantis in a dark cave
def clicks(d, r, n, name="bug_c", rate=0.8, step=0.05, start=0.0):
    x = np.zeros((int(SR * d), 2))
    for k in range(n):
        add(x, steel(name, rate * r.uniform(0.9, 1.1), 0.02, 0.02), start + step * k * r.uniform(0.85, 1.15), r.uniform(0.6, 1))
    return x


def flutter(d, r, hz, up, tau, hold=0.0):
    """Hard wings: air chopped as often as they beat."""
    n = int(SR * d); t = ts(d)[:n]
    beat = np.abs(np.sin(np.pi * np.cumsum(hz * (1 + 0.05 * np.sin(6.28 * 5 * t))) / SR))[:, None] ** 2.5
    return mix(d, (some("gas", d, 0.6, r, (120, 3500)) * beat * swell(d, up, tau, hold), 0, 1), (some("em_low", d, 0.7, r, (60, 900)) * beat * swell(d, up, tau, hold), 0, 0.3), (fit(loop(src("leaves"), n, 1.4, r), n) * beat * swell(d, up, tau, hold), 0, 0.3))


G = dict(room=0.34, d=1.3)
boss("green_click", -17, lambda r, p: mix(0.42, (clicks(0.4, r, 5, "bug_c", 0.8 * p, 0.055), 0, 1), (steel("bone_c", 1.2, 0.03, 0.03), 0, 0.5)), 2, **G)
boss("green_hiss", -16.5, lambda r, p: mix(1.05, (voice("mantis_b", 0.85, 0.95, 1.8, 0.25), 0, 1), (some("gas", 1.0, 0.9, r, (800, 7000)) * swell(1.0, 0.5, 0.15, 0.2), 0, 0.4)), **G)
boss("green_crouch", -17, lambda r, p: mix(0.55, (clicks(0.5, r, 8, "bug_a", 0.7, 0.045), 0, 0.8), (steel("wood_squeak", 0.8, 0.3, 0.1), 0, 0.5), (voice("mantis_a", 0.8, 1.1, 2, 0.3), 0, 0.5)), **G)
boss("green_leap", -13.5, lambda r, p: mix(0.5, (flutter(0.48, r, 38, 0.05, 0.12, 0.1), 0, 0.8), (steel("bone_b", 1.1, 0.05, 0.05), 0, 0.5), (voice("mantis_a", 1.0, 0.8, 2.5, 0.3), 0, 0.7), (thump(130, 60, 0.2, 0.05), 0, 0.5)), **G)
boss("green_land", -12, lambda r, p: mix(0.7, (thump(120, 45, 0.4, 0.09), 0, 1), (rubble(0.65, r, 0.9 * p, 0.12), 0, 0.8), (clicks(0.4, r, 4, "bone_c", 0.8, 0.04), 0, 0.6)), 2, **G)
boss("green_gun", -13.5, lambda r, p: mix(0.45, *[(cut(play(src("bone_c"), 1.0 * p), 0.02, 0.02), 0.07 * k, 0.7) for k in range(4)], *[(tilt(cut(play(src("sup22_" + "abc"[k % 3]), 0.95 * p), 0.02, 0.025), 4, -3, 900), 0.07 * k, 0.9) for k in range(4)], *[(thump(190, 90, 0.08, 0.02), 0.07 * k, 0.5) for k in range(4)]), 2, **G)
boss("green_wings", -15, lambda r, p: flutter(0.7, r, 34, 0.12, 0.12, 0.3), **G)
boss("green_buzz", -14.5, lambda r, p: mix(1.4, (flutter(1.35, r, 42, 0.2, 0.2, 0.8), 0, 1), (clicks(1.2, r, 7, "bug_b", 0.8, 0.16), 0, 0.3)), win=0.5, **G)
boss("green_pass", -12.5, lambda r, p: mix(0.65, (flutter(0.62, r, np.linspace(48, 30, int(SR * 0.62)), 0.22, 0.12), 0, 1), (air(0.6, r, 100, 3500, 0.22, 0.1), 0, 0.7), (steel("swish", 0.7, 0.2, 0.1), 0.12, 0.5)), **G)
boss("green_swish", -15, lambda r, p: mix(0.32, (steel("swish", 1.0 * p, 0.08, 0.05), 0, 1), (steel("bone_c", 0.9 * p, 0.02, 0.03), 0.05, 0.5)), 2, 0.2)
boss("green_hook", -13, lambda r, p: mix(0.6, (steel("bone_a", 0.8, 0.1, 0.08), 0, 0.9), (steel("rock_b", 0.8, 0.12, 0.1), 0.01, 0.7), (steel("sheet", 0.8, 0.1, 0.1), 0.02, 0.4)), **G)
boss("green_rattle", -16, lambda r, p: mix(0.95, (clicks(0.9, r, 20, "bug_b", 0.75, 0.042), 0, 1), (voice("mantis_b", 0.7, 0.5, 2, 0.4), 0, 0.5)), **G)
boss("green_lure", -18, lambda r, p: mix(1.0, (clicks(0.9, r, 9, "bug_d", 0.6, 0.1), 0, 0.7), (some("em_low", 0.95, 0.9, r, (80, 1200)) * swell(0.95, 0.3, 0.2, 0.3), 0, 0.6), (wet("wet_b", 0.9), 0.1, 0.4)), **G)
boss("green_pop", -13, lambda r, p: mix(0.55, (steel("glass_a", 0.95 * p, 0.12, 0.1), 0, 0.7), (wet("wet_a", 0.8 * p, 2, 0, 0.12, 0.08), 0, 0.8), (thump(140, 65, 0.2, 0.05), 0, 0.6)), 2, **G)
boss("green_scream", -12, lambda r, p: mix(1.3, (voice("mantis_a", 0.62, 0.5, 3, 0.5), 0, 1), (voice("mantis_b", 0.75, 0.6, 2.5, 0.3), 0.02, 0.8), (voice("scream_b", 0.85, 0.7, 2.5, 0), 0, 0.35), (clicks(1.0, r, 8, "bug_a", 0.6, 0.1), 0.1, 0.25)), room=0.4, d=1.6)

# ------------------------------------------------ the Glass Marshal: an exact rifle in a house of mirrors
M = dict(room=0.36, d=1.3)
boss("marsh_ring", -15.5, lambda r, p: mix(0.6, (steel("blade_out", 0.9, 0.2, 0.1), 0, 0.9), (ring("knife_tap", 0.8, 0.18, 0.55), 0.03, 0.5)), **M)
boss("marsh_step", -18, lambda r, p: mix(0.28, (steel("knock_b", 0.95 * p, 0.04, 0.04), 0, 1), (steel("glass_c", 1.3 * p, 0.03, 0.03), 0.01, 0.3)), 2, **M)
boss("marsh_charge", -15, lambda r, p: mix(1.1, (bank(1.05, r, 0.25, 0.85, 0.95), 0, 0.9), (ring("gong_a", 0.9, 0.6, 1.0)[::-1] * swell(1.0, 0.9, 0.05), 0, 0.3), (steel("breech", 0.95, 0.08, 0.06), 0, 0.5)), **M)
boss("marsh_sight", -19, lambda r, p: mix(0.22, (steel("button", 1.1, 0.03, 0.03), 0, 1), (steel("hammer", 1.3, 0.03, 0.03), 0.03, 0.5)), **M)
boss("marsh_rail", -9.5, lambda r, p: mix(1.0, (shot("tikka_b", 0.8 * p, 0.03, 0.05, 3.2), 0, 1), (shot("mosin_a", 0.6 * p, 0.05, 0.08, 2.5, 3), 0.001, 0.7), (thump(125, 42, 0.45, 0.1), 0, 0.7), (steel("glass_c", 0.8 * p, 0.2, 0.2), 0.03, 0.25), (zap("em_tear", 0.4, 0.07, 1.3, r), 0, 0.35)), 2, 0.38, 1.4)
boss("marsh_swish", -15.5, lambda r, p: mix(0.32, (steel("swish", 1.05 * p, 0.09, 0.05), 0, 1), (ring("knife_tap", 1.0 * p, 0.08, 0.28), 0.03, 0.25)), 2, 0.2)
boss("marsh_chime", -16, lambda r, p: mix(1.1, (steel("glass_c", 0.75 * p, 0.4, 0.2), 0, 0.9), (ring("bell", 0.32 * p, 0.35, 1.05), 0, 0.3), (steel("glass_b", 0.9 * p, 0.1, 0.1), 0.0, 0.35)), 2, **M)
boss("marsh_salute", -16, lambda r, p: mix(0.85, (steel("cloth_b", 0.9, 0.2, 0.1), 0, 0.6), (steel("blade_out", 0.75, 0.3, 0.1), 0.1, 0.8), (steel("knock_b", 0.8, 0.05, 0.05), 0.45, 0.9)), **M)
boss("marsh_rise", -13.5, lambda r, p: mix(0.8, (motor("hydraulic", 0.6, 1.0, r, 0.1, 0.06), 0, 0.6), (some("roller", 0.6, 0.9, r) * swell(0.6, 0.05, 0.08, 0.4), 0, 0.5), (steel("glass_c", 0.6, 0.3, 0.15), 0.1, 0.4), (steel("plate_c", 0.8, 0.08, 0.08), 0.55, 0.9)), **M)
boss("marsh_break", -11.5, lambda r, p: mix(1.3, (steel("glass_a", 0.75, 0.5, 0.2), 0, 1), (steel("glass_b", 0.6, 0.6, 0.25), 0.01, 0.8), (steel("glass_c", 0.7, 0.4, 0.2), 0.2, 0.5), (thump(120, 50, 0.3, 0.07), 0, 0.6)), **M)
boss("marsh_prism", -12, lambda r, p: mix(3.4, (bank(3.3, r, 0.25, 0.6, 1.0, 0.3) * swell(3.3, 0.8, 0.3, 1.9), 0, 0.6), (some("burn", 3.3, 0.9, r, (60, 3500)) * swell(3.3, 0.8, 0.3, 1.9), 0, 0.6), (bow(3.3, ((0.75, 1), (1.12, 0.6)), r, 1.0, "cello_g", 0.8, 1.9, 0.4), 0, 0.45), (steel("glass_c", 0.4, 0.8, 0.4), 0.6, 0.15)), room=0.4, d=1.6, win=0.6)
boss("marsh_rack", -14.5, lambda r, p: mix(0.85, (steel("ar_bolt", 0.7, 0.4, 0.1), 0, 1), (steel("rack", 0.75, 0.2, 0.1), 0.3, 0.7), (steel("mag_in", 0.8, 0.1, 0.1), 0.6, 0.7)), **M)

# ------------------------------------------------ Rask Malo: a bull in plate with a saw gun, in a yard
Y = dict(open_air=True, crisp=3)


def saw(d, r, a, b, up=0.05, tau=0.08, hold=None):
    """A toothed blade on a motor, taking up speed."""
    n = int(SR * d); u = np.linspace(0, 1, n); hold = max(d - up - tau * 2, 0) if hold is None else hold
    rate = a + (b - a) * u ** 0.7
    return mix(d, (drive(loop(src("sawing"), n, rate * 0.9, r), 2.5) * swell(d, up, tau, hold), 0, 0.8), (drive(lowpass(loop(src("engine_a"), n, rate * 1.1, r), 2500), 3) * swell(d, up, tau, hold), 0, 0.7), (some("gear", d, 0.7 * b, r) * swell(d, up, tau, hold), 0, 0.3))


boss("malo_snort", -15.5, lambda r, p: mix(0.62, (voice("snore", 1.0 * p, 0.8 * p, 2.5, 0.5)[int(SR * 0.05):int(SR * 0.6)] * swell(0.55, 0.05, 0.1, 0.2), 0, 1), (steel("puff", 0.5, 0.2, 0.1), 0.02, 0.6)), 2, **Y)
boss("malo_grunt", -14.5, lambda r, p: mix(0.65, (voice("brute_a", 0.75, 0.65, 3, 0.6), 0, 1), (steel("metal_a", 1.0, 0.08, 0.08), 0, 0.25)), **Y)
boss("malo_hoof", -14, lambda r, p: mix(0.8, *[(rubble(0.35, r, 0.95 * p, 0.08), 0.32 * k, 0.8) for k in range(2)], *[(thump(105, 48, 0.25, 0.05), 0.32 * k, 0.9) for k in range(2)], (steel("saw_scrape", 0.6, 0.3, 0.1), 0.02, 0.3)), **Y)
boss("malo_rev", -13, lambda r, p: saw(0.85, r, 0.45, 1.25, 0.05), **Y)
boss("malo_rip", -12, lambda r, p: mix(0.5, (saw(0.45, r, 1.3, 1.0, 0.01), 0, 0.9), (steel("sheet", 1.1 * p, 0.2, 0.1), 0.02, 0.6), (air(0.45, r, 150, 4000, 0.1, 0.1), 0, 0.5)), 2, **Y)
boss("malo_slam", -10.5, lambda r, p: mix(0.85, (weight(0.95 * p, 1.1), 0, 1), (rubble(0.8, r, 0.75 * p, 0.18), 0, 0.8), (steel("metal_a", 0.7 * p, 0.1, 0.1), 0, 0.5)), 2, **Y)
boss("malo_charge", -13, lambda r, p: mix(1.05, *[(weight(1.1 * r.uniform(0.95, 1.05), 0.5), 0.2 * k, 0.5 + 0.1 * k) for k in range(5)], (voice("brute_c", 0.8, 0.9, 2.5, 0.4)[:int(SR * 1.0)] * swell(1.0, 0.3, 0.15, 0.4), 0, 0.6), (chain(1.0, r, 8, 0.8, 0, 0.12), 0, 0.2)), win=0.5, **Y)
boss("malo_crash", -10, lambda r, p: mix(1.1, (weight(0.85, 1.2), 0, 1), (steel("sheet", 0.5, 0.3, 0.2), 0, 0.6), (steel("scrap", 0.7, 0.5, 0.2), 0.03, 0.6), (steel("iron_slam", 0.6, 0.12, 0.12), 0, 0.7), (steel("debris", 0.8, 0.5, 0.2), 0.1, 0.4)), room=0.2)
boss("malo_tear", -14, lambda r, p: mix(1.1, (wet("rip", 0.6, 0, 4, 0.6, 0.2), 0, 1), (steel("cloth_a", 0.6, 0.5, 0.2), 0, 0.6), (steel("belt", 0.7, 0.3, 0.2), 0.4, 0.5), (voice("brute_a", 0.9, 0.8, 2.5, 0.4), 0.45, 0.4)), **Y)
boss("malo_roar", -10.5, lambda r, p: mix(1.6, (voice("brute_c", 0.62, 0.52, 3.2, 0.6), 0, 0.9), (voice("roar_a", 0.75, 0.62, 3, 0.4), 0.02, 0.7), (steel("puff", 0.5, 0.2, 0.1), 0, 0.2)), win=0.6, **Y)
boss("malo_throw", -13, lambda r, p: mix(0.6, (steel("spring", 0.7, 0.1, 0.1), 0, 0.6), (steel("breech", 0.8, 0.06, 0.06), 0, 0.7), (saw(0.5, r, 1.4, 1.1, 0.01, 0.15, 0.1), 0.03, 0.8)), 2, **Y)
boss("malo_catch", -13.5, lambda r, p: mix(0.5, (steel("hammer_steel", 0.85, 0.05, 0.06), 0, 0.9), (ring("blade_wobble", 0.9, 0.12, 0.45), 0, 0.5), (steel("breech", 0.8, 0.08, 0.06), 0.06, 0.6)), room=0.15)
boss("malo_load", -14.5, lambda r, p: mix(0.95, (steel("ratchet", 0.75, 0.5, 0.1), 0, 0.8), (steel("rack", 0.6, 0.2, 0.1), 0.05, 0.6), (steel("breech", 0.65, 0.1, 0.08), 0.68, 1)), room=0.15)
boss("malo_pant", -16.5, lambda r, p: mix(1.2, (voice("snore", 0.95, 0.85, 2, 0.5)[:int(SR * 0.6)] * swell(0.6, 0.1, 0.12, 0.2), 0, 1), (voice("snore", 0.8, 0.7, 2, 0.5)[:int(SR * 0.6)] * swell(0.6, 0.1, 0.12, 0.2), 0.55, 0.9), (play(src("breath_a"), 0.55), 0, 0.3)), **Y)
boss("malo_hurt", -13, lambda r, p: mix(0.85, (voice("roar_c", 0.85 * p, 0.65 * p, 3, 0.5), 0, 1), (steel("metal_a", 0.9, 0.1, 0.1), 0, 0.3)), 2, **Y)
boss("malo_step", -15.5, lambda r, p: mix(0.35, (thump(100 * p, 45, 0.25, 0.05), 0, 1), (rubble(0.3, r, 1.1 * p, 0.05), 0, 0.6), (steel("metal_a", 0.9 * p, 0.04, 0.05), 0, 0.4)), 2, **Y)

# ------------------------------------------------ Vesna Kroll: wings, a scout's rifle and rounds that bounce
def beat(d, r, p=1.0):
    """One stroke of a pair of metal wings."""
    return mix(d, (air(d, r, 70, 2200, 0.09, 0.1), 0, 1), (steel("cloth_a", 0.6 * p, 0.2, 0.1), 0, 0.5), (steel("sheet", 0.9 * p, 0.12, 0.08), 0.02, 0.35), (thump(110, 50, 0.25, 0.06), 0.05, 0.5))


boss("ves_swish", -15.5, lambda r, p: mix(0.32, (steel("swish", 1.2 * p, 0.08, 0.05), 0, 1), (ring("knife_tap", 1.15 * p, 0.05, 0.25), 0.03, 0.2)), 2, **Y)
boss("ves_breath", -18, lambda r, p: mix(0.48, (play(src("breath_a"), np.linspace(1.1, 1.6, int(SR * 0.45))), 0, 1), (steel("cloth_b", 1.3, 0.15, 0.1), 0, 0.35)), **Y)
boss("ves_dash", -13.5, lambda r, p: mix(0.42, (roar(0.2, r, lambda u: (1 - u) ** 1.5, lambda u: 1.2 - 0.4 * u), 0, 0.8), (steel("puff", 0.8 * p, 0.1, 0.08), 0, 0.7), (steel("cloth_a", 1.3, 0.15, 0.08), 0.02, 0.4)), 2, **Y)
boss("ves_sight", -16.5, lambda r, p: mix(0.48, (steel("ar_bolt", 1.05, 0.15, 0.06), 0, 1), (steel("button", 1.2, 0.03, 0.03), 0.27, 0.6), (steel("button", 1.3, 0.03, 0.03), 0.38, 0.6)), room=0.12)
boss("ves_line", -20, lambda r, p: mix(0.16, (steel("button", 1.35 * p, 0.03, 0.02), 0, 1), (steel("hammer", 1.5 * p, 0.02, 0.02), 0.01, 0.4)), 2, 0.1, 0.4)
boss("ves_shot", -11, lambda r, p: mix(0.55, (shot("ar_a" if p == 1 else "ar_b", 0.85, 0.035, 0.05, 2.8, 2), 0, 1), (shot("sks_b", 0.75 * p, 0.03, 0.05, 2.4, 2), 0.001, 0.6), (thump(150, 60, 0.2, 0.045), 0, 0.5)), 2, 0.14)
boss("ves_bounce", -15.5, lambda r, p: mix(0.55, (steel("hammer_steel", 1.4 * p, 0.02, 0.03), 0, 0.8), (play(ring("knife_tap", 1.3 * p, 0.12, 0.5), np.linspace(1.15, 0.8, int(SR * 0.5))), 0, 0.5), (steel("rock_b", 1.3 * p, 0.05, 0.05), 0, 0.5), (air(0.4, r, 900, 7000, 0.02, 0.08), 0.01, 0.35)), 2, 0.16)
boss("ves_crouch", -16, lambda r, p: mix(0.58, (motor("servo", 0.4, 0.8, r), 0, 0.5), (steel("sheet", 0.8, 0.25, 0.1), 0, 0.6), (steel("cloth_b", 0.7, 0.3, 0.1), 0, 0.6), (steel("breech", 1.0, 0.05, 0.05), 0.4, 0.5)), **Y)
boss("ves_beat", -13, lambda r, p: beat(0.6, r, p), 2, **Y)
boss("ves_whistle", -14.5, lambda r, p: mix(1.05, (some("gas", 1.0, 0.6, r, (200, 4500)) * swell(1.0, 0.85, 0.05), 0, 0.9), (some("rumble", 1.0, 1.1, r, (70, 700)) * swell(1.0, 0.85, 0.05), 0, 0.6), (steel("sheet", 0.6, 0.6, 0.2), 0.2, 0.25)), **Y)
boss("ves_land", -11.5, lambda r, p: mix(0.75, (thump(115, 42, 0.45, 0.1), 0, 1), (rubble(0.7, r, 0.85, 0.15), 0, 0.8), (steel("sheet", 0.8, 0.15, 0.1), 0, 0.5), (steel("metal_a", 0.9, 0.08, 0.08), 0, 0.5)), **Y)
boss("ves_pass", -12.5, lambda r, p: mix(0.62, (roar(0.4, r, lambda u: np.sin(np.pi * min(u + 0.1, 1)) ** 2, lambda u: 1.1 - 0.7 * u), 0, 0.8), (air(0.6, r, 100, 4500, 0.2, 0.1), 0, 0.8), (steel("sheet", 0.9, 0.2, 0.1), 0.1, 0.3)), **Y)
boss("ves_pack", -15, lambda r, p: mix(0.8, (steel("belt", 0.9, 0.3, 0.1), 0, 0.7), (steel("breech", 0.9, 0.06, 0.06), 0.2, 0.8), *[(steel("button", 0.9, 0.03, 0.03), 0.4 + 0.1 * k, 0.6) for k in range(3)]), room=0.12)
boss("ves_stick", -15, lambda r, p: mix(0.45, (steel("knock_c", 1.0 * p, 0.05, 0.04), 0, 0.9), (steel("thunk", 1.2 * p, 0.05, 0.05), 0, 0.7), (steel("button", 1.1, 0.03, 0.03), 0.18, 0.5)), 2, 0.12)
boss("ves_boom", -10.5, lambda r, p: mix(0.8, (shot("m12_a", 0.6 * p, 0.05, 0.09, 3, 2), 0, 1), (thump(115, 40, 0.5, 0.11), 0, 0.8), (rubble(0.75, r, 0.95 * p, 0.15), 0.01, 0.5)), 2, **Y)
boss("ves_lamp", -13.5, lambda r, p: mix(1.15, (steel("glass_a", 1.0, 0.25, 0.15), 0, 1), (zap("em_ticks", 0.8, 0.2, 0.9, r), 0.01, 0.5), (steel("glass_c", 1.0, 0.3, 0.2), 0.3, 0.4), (steel("scrap", 1.1, 0.2, 0.2), 0.35, 0.25)), room=0.12)
boss("ves_cry", -12.5, lambda r, p: mix(1.25, (voice("scream_b", 0.88, 0.7, 2.8, 0.2), 0, 0.8), (voice("person_a", 1.25, 0.8, 2.8, 0.3), 0, 0.9), (beat(0.6, r), 0.1, 0.5)), **Y)
boss("ves_hurt", -14.5, lambda r, p: mix(0.6, (voice("person_c", 1.35 * p, 1.05 * p, 2.4, 0.2), 0, 1), (steel("metal_a", 1.2, 0.06, 0.06), 0, 0.3)), 2, **Y)
boss("ves_step", -20, lambda r, p: mix(0.2, (rubble(0.16, r, 1.6 * p, 0.03), 0, 0.8), (steel("knock_b", 1.4 * p, 0.03, 0.02), 0, 0.6)), 2, **Y)

# ------------------------------------------------ the Brood Warden: a Vharr nurse, all lungs and claw
W = dict(room=0.24, d=1.0, crisp=3)
boss("ward_grunt", -14, lambda r, p: mix(0.65, (voice("brute_b", 0.65 * p, 0.58 * p, 3, 0.7), 0, 1), (wet("wet_c", 0.7, 2, -4), 0.03, 0.35)), 2, **W)
boss("ward_click", -16, lambda r, p: mix(0.45, (clicks(0.42, r, 5, "bone_c", 0.75 * p, 0.07), 0, 1), (clicks(0.4, r, 4, "bug_a", 0.5, 0.08), 0, 0.5)), 2, **W)
boss("ward_heave", -14.5, lambda r, p: mix(1.0, (voice("monster_c", 0.75, 0.9, 2.8, 0.6)[:int(SR * 0.95)] * swell(0.95, 0.6, 0.1, 0.15), 0, 1), (steel("bone_a", 0.5, 0.2, 0.2), 0.1, 0.4), (wet("mud", 0.6, 2, -4), 0.1, 0.4)), **W)
boss("ward_swing", -14.5, lambda r, p: mix(0.5, (air(0.45, r, 80, 1800, 0.13, 0.09), 0, 1), (steel("swish", 0.5 * p, 0.2, 0.1), 0, 0.6), (wet("wet_b", 0.9 * p, 0, -4), 0.02, 0.3)), 2, **W)
boss("ward_slam", -10, lambda r, p: mix(0.95, (weight(0.9 * p, 1.2), 0, 1), (steel("bone_b", 0.5 * p, 0.15, 0.12), 0, 0.6), (wet("mud", 0.6 * p, 3, -3, 0.3, 0.15), 0, 0.7), (wet("splash", 0.7, 0, -2, 0.2, 0.15), 0.02, 0.4)), 2, **W)
boss("ward_hum", -14.5, lambda r, p: mix(2.45, (tilt(lowpass(bow(2.4, ((0.75, 1), (0.89, 0.6), (0.752, 0.7)), r, 1.0, "cello_g", 0.7, 0.9, 0.6), 1200), 0, 0, 900), 0, 0.8), (voice("beast_low", 0.75, 0.68, 1.6, 0.4)[:int(SR * 2.4)] * swell(2.4, 0.7, 0.5, 0.8), 0, 0.7), (fit(voice("burble", 0.5, 0.45, 1.5, 0), int(SR * 2.4)) * swell(2.4, 0.5, 0.5, 0.6), 0.1, 0.25)), room=0.32, win=0.6)
boss("ward_beat", -14, lambda r, p: mix(0.85, (thump(78, 34, 0.35, 0.08), 0, 1), (thump(70, 32, 0.35, 0.08), 0.26, 0.8), (wet("wet_c", 0.45, 4, -8), 0.0, 0.6), (wet("wet_d", 0.45, 4, -8), 0.26, 0.5)), **W)
boss("ward_rattle", -15.5, lambda r, p: mix(0.65, (clicks(0.6, r, 13, "bone_c", 0.9, 0.042), 0, 1), (voice("rasp", 0.6, 0.55, 2.5, 0.5), 0, 0.6)), **W)
boss("ward_bite", -12, lambda r, p: mix(0.6, (steel("bone_a", 0.65, 0.1, 0.1), 0, 1), (wet("rip", 0.7, 2, 0, 0.15, 0.1), 0.02, 0.6), (thump(120, 50, 0.25, 0.06), 0, 0.7), (voice("brute_b", 0.8, 0.7, 2.5, 0.4), 0, 0.4)), **W)
boss("ward_fill", -15.5, lambda r, p: mix(0.8, (wet("gulp", 0.45, 3, 0, 0.5, 0.2), 0, 1), (wet("wet_c", 0.5, 3, -2, 0.4, 0.2), 0.05, 0.7), (voice("burble", 0.8, 1.1, 1.8, 0.3), 0, 0.4)), **W)
boss("ward_spit", -13, lambda r, p: mix(0.52, (wet("spit_a", 0.55 * p, 4, 0), 0, 1), (thump(150, 60, 0.2, 0.05), 0, 0.7), (wet("wet_c", 0.8 * p, 2, -3), 0, 0.6)), 2, **W)
boss("ward_splat", -13.5, lambda r, p: mix(0.7, (wet("splash", 0.75 * p, 2, -2, 0.2, 0.12), 0, 1), (wet("wet_a", 0.6 * p, 3, -3), 0, 0.7), (some("gas", 0.65, 0.8, r, (1000, 8000)) * swell(0.65, 0.05, 0.15, 0.15), 0.02, 0.3)), 2, **W)
boss("ward_hatch", -14, lambda r, p: mix(0.8, (steel("bone_b", 0.9 * p, 0.12, 0.1), 0, 0.8), (wet("rip", 0.85 * p, 2, 0, 0.3, 0.12), 0.05, 0.8), (wet("wet_d", 0.7 * p, 3, -2), 0.1, 0.7), (voice("bug_b", 0.8 * p, 0.9 * p, 2, 0), 0.3, 0.35)), 2, **W)
boss("ward_scream", -10.5, lambda r, p: mix(1.65, (voice("brute_c", 0.6, 0.5, 3, 0.6), 0, 0.8), (voice("mantis_b", 0.55, 0.45, 2.8, 0.4), 0.02, 0.8), (voice("scream_a", 0.6, 0.5, 2.5, 0), 0.02, 0.35)), room=0.34, d=1.5, win=0.6)
boss("ward_breath", -16, lambda r, p: mix(1.1, (play(src("breath_a"), np.linspace(0.45, 0.65, int(SR * 1.05))), 0, 1), (voice("snore", 0.7, 0.95, 2, 0.5), 0, 0.6), (wet("wet_b", 0.5, 2, -4), 0.1, 0.25)), **W)
boss("ward_gag", -14, lambda r, p: mix(1.0, (voice("cough", 0.6, 0.5, 2.5, 0.6), 0, 1), (wet("gulp", 0.5, 3, 0), 0.1, 0.8), (wet("wet_c", 0.6, 2, -2), 0.45, 0.7), (voice("burble", 0.7, 0.6, 2, 0.3), 0.2, 0.5)), **W)
boss("ward_step", -14.5, lambda r, p: mix(0.42, (thump(92 * p, 40, 0.3, 0.06), 0, 1), (wet("mud", 0.9 * p, 2, -4, 0.08, 0.06), 0, 0.7), (steel("bone_c", 0.7 * p, 0.03, 0.03), 0.01, 0.4)), 2, **W)

if __name__ == "__main__":
    want = sys.argv[2:]
    for nm in OUT:
        if not want or any(nm.startswith(w) for w in want):
            save(os.path.join(sys.argv[1], nm + ".wav"), OUT[nm]())
