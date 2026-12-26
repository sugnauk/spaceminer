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


if __name__ == "__main__":
    want = sys.argv[2:]
    for nm in OUT:
        if not want or any(nm.startswith(w) for w in want):
            save(os.path.join(sys.argv[1], nm + ".wav"), OUT[nm]())
