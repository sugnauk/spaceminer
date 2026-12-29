#!/usr/bin/env python3
"""The giant beasts (godot/src/planets/giants/), built from recordings: the
Great worm, the Hillback, the Ice kraken, the Storm ray, the Stiltwalker and
the Volcano crab. The space animals borrow a few of them.

    python3 tools/sound_giants.py OUT_DIR [name ...]

Size is speed: a real throat, tree or rock at a third of its speed belongs to
something the size of a hill. Everything is outdoors, so instead of a room the
land answers, late and dull.
"""
import sys
from sound_real import *
from sound_special import collect, some, wet
from sound_bosses import air, bow, chain, clicks, fire, ring, rubble, steam, swell, voice, weight

OUT = {}
make = collect(OUT)


def land(x, d, k, n):
    """The far side answers `n` times, `d` seconds apart, lower every time."""
    y = fit(x, len(x) + int(SR * d * n)) if n else x.copy()
    e = x
    for i in range(1, n + 1):
        e = lowpass(e, 2200 / i)
        add(y, e, d * i, k ** i)
    return y


def giant(name, db, fn, takes=1, echo=(0.21, 0.38, 3), crisp=3.0, win=0.4, small=False):
    """fn(r, p) gives the dry sound; p is the pitch of this take. `small`: a
    voice so deep that a phone would play nothing of it, so its overtones are
    pushed up."""
    def run(r, i):
        x = fn(r, (1.0, 0.93, 1.06)[i])
        if small:
            x = tilt(drive(x, 4), -9, 7, 260)
        x = fades(x, 0.0003, 0.08)
        return tilt(land(place(x, 0.08, 0.5, 0.02, 1500, 0.0, 200, 5), *echo), 0, crisp, 1500)
    run.__name__ = name
    make(db, takes, win)(run)


NEAR = dict(echo=(0.15, 0.25, 2))
DRY = dict(echo=(0.1, 0, 0), win=0.25)


def ground(d, r, up, tau, hold=0.0, rate=0.5):
    """The ground itself, moving."""
    return some("rumble", d, rate, r, (24, 300)) * swell(d, up, tau, hold)


def boulders(d, r, rate=0.5, tau=0.5):
    return fit(rubble(d, r, rate, tau), int(SR * d))


def quake(p, big=1.0):
    """A hill coming down on the ground."""
    return mix(1.5, (thump(74 * p, 26, 1.2, 0.2 * big), 0, 1), (cut(play(src("boom"), 0.75 * p), 0.3, 0.3 * big), 0, 0.8), (steel("big_thump", 0.5 * p, 0.2, 0.2), 0, 0.7), (steel("stone", 0.45 * p, 0.2, 0.15), 0, 0.5))


def timber(p, n, r, d, start=0.0):
    """Big wood giving way, one fibre after another."""
    x = np.zeros((int(SR * d), 2))
    for i in range(n):
        at = start + (d - start - 0.3) * (i / max(n, 1)) ** 0.8 * r.uniform(0.85, 1.0)
        add(x, steel(("wood_hit", "bone_b", "wood_slam", "bone_a")[i % 4], p * r.uniform(0.75, 1.15), 0.06, 0.07), at, r.uniform(0.4, 1))
    return x


def creak(d, a, b):
    """Wood under load, slipping."""
    n = int(SR * d)
    return mix(d, (fit(play(src("wood_squeak"), np.linspace(a, b, n)), n), 0, 0.7), (fit(play(src("groan"), np.linspace(a * 1.4, b * 1.4, n)), n), 0, 0.8), (fit(play(src("wood_squeak"), np.linspace(b, a, n) * 0.8), n), d * 0.45, 0.6))


def thunder(d, r, p=1.0, crack=1.0):
    return mix(d, (shot("nova_b", 0.6 * p, 0.05, 0.08, 3.5, 2), 0, 0.8 * crack), (zap("em_tear", 0.4, 0.09, 1.0 * p, r), 0, 0.7 * crack), (cut(play(src("cannon_1"), 0.5 * p), 0.3, 0.4), 0.01, 0.9), (thump(80, 28, 1.2, 0.25), 0.01, 0.8), (ground(d, r, 0.1, d * 0.3, 0.1, 0.6), 0.03, 0.8), (cut(play(src("boom"), 0.6), 0.6, 0.5), 0.12, 0.6))


def current(d, r, up, tau, hold=0.0, rate=0.7):
    return mix(d, (some("em_ticks", d, rate, r, (250, 6000)) * swell(d, up, tau, hold), 0, 0.6), (drive(some("em_low", d, rate * 0.8, r, (45, 1200)), 2) * swell(d, up, tau, hold), 0, 1))


# ------------------------------------------------ the Great worm: sand, and a throat a street wide
giant("giant_far", -16, lambda r, p: mix(2.6, (lowpass(voice("monster_b", 0.5, 0.42, 2, 0.5), 500), 0, 1), (ground(2.6, r, 0.6, 0.6, 0.6), 0, 0.5)), echo=(0.33, 0.5, 4), crisp=0, small=True)
giant("giant_roar", -10.5, lambda r, p: mix(2.5, (voice("roar_a", 0.5, 0.4, 3, 0.7), 0, 1), (voice("monster_c", 0.55, 0.45, 3, 0.5), 0.02, 0.8), (voice("scream_a", 0.42, 0.35, 2.5, 0), 0.05, 0.2), (ground(2.4, r, 0.15, 0.5, 1.0), 0, 0.5)), win=0.8)
giant("giant_growl", -14.5, lambda r, p: mix(1.2, (voice("growl_b", 0.9 * p, 0.75 * p, 2.6, 0.4)[:int(SR * 1.15)] * swell(1.15, 0.15, 0.25, 0.45), 0, 1), (voice("snore", 0.5 * p, 0.45 * p, 2, 0)[:int(SR * 1.1)], 0, 0.35)), 2, **NEAR, small=True)
giant("giant_hurt", -12, lambda r, p: mix(1.6, (voice("roar_b", 0.62 * p, 0.45 * p, 3, 0.5), 0, 1), (voice("scream_b", 0.45 * p, 0.35 * p, 2.5, 0), 0, 0.25), (voice("howl", 0.42 * p, 0.32 * p, 2.5, 0.4), 0.05, 0.6)), 2)
giant("giant_death", -11, lambda r, p: mix(4.0, (voice("roar_a", 0.45, 0.28, 3, 0.7), 0, 1), (voice("howl", 0.32, 0.2, 2.5, 0.5), 0.5, 0.7), (voice("monster_b", 0.5, 0.35, 2.5, 0.4), 1.0, 0.6), (quake(0.8, 1.4), 2.6, 1), (boulders(1.3, r, 0.4, 0.5), 2.65, 0.6)), echo=(0.27, 0.45, 4), win=0.8, small=True)
giant("giant_rumble", -13.5, lambda r, p: mix(1.5, (ground(1.45, r, 0.7, 0.3, 0.35), 0, 1), (some("roller", 1.45, 0.4, r, (30, 700)) * swell(1.45, 0.8, 0.25, 0.25), 0, 0.5), (boulders(1.4, r, 0.35, 0.8) * swell(1.4, 0.7, 0.3, 0.2), 0, 0.4)), **NEAR)
giant("giant_burst", -10.5, lambda r, p: mix(1.5, (quake(0.95 * p, 1.1), 0, 1), (boulders(1.4, r, 0.5 * p, 0.45), 0, 0.8), (some("gas", 1.4, 0.45, r, (200, 5000)) * swell(1.4, 0.03, 0.35, 0.1), 0.02, 0.35)), 2)
giant("giant_sand", -16, lambda r, p: mix(2.4, (some("gas", 2.35, 0.4, r, (250, 5000)) * swell(2.35, 0.25, 0.7, 0.3), 0, 1), (fit(play(src("mud"), 0.4), int(SR * 1.7)), 0, 0.4), (some("crackle", 2.3, 0.6, r, (900, 7000)) * swell(2.3, 0.3, 0.6, 0.3), 0, 0.25)), **DRY)
giant("giant_bite", -11.5, lambda r, p: mix(0.7, (steel("bone_a", 0.45 * p, 0.12, 0.1), 0, 0.9), (steel("stone", 0.6 * p, 0.1, 0.1), 0, 0.7), (thump(100 * p, 38, 0.5, 0.1), 0, 1), (wet("mud", 0.6 * p, 2, -2, 0.15, 0.1), 0.02, 0.4)), 2, **NEAR)
giant("giant_spit", -13, lambda r, p: mix(0.7, (wet("spit_a", 0.4 * p, 4, 0, 0.4, 0.15), 0, 1), (thump(120 * p, 45, 0.35, 0.08), 0, 0.9), (voice("cough", 0.5 * p, 0.42 * p, 2.5, 0.5), 0, 0.6)), 2, **NEAR)
giant("giant_stone", -13, lambda r, p: mix(0.7, (steel("stone", 0.7 * p, 0.12, 0.1), 0, 1), (steel("rock_b", 0.65 * p, 0.15, 0.12), 0, 0.7), (thump(110 * p, 45, 0.35, 0.08), 0, 0.7)), 3, **DRY)
giant("giant_inhale", -13.5, lambda r, p: mix(1.5, (fit(play(src("breath_a"), np.linspace(0.28, 0.55, int(SR * 1.45))), int(SR * 1.45)) * swell(1.45, 0.9, 0.12, 0.3), 0, 1), (air(1.45, r, 60, 1500, 1.0, 0.15), 0, 0.9), (voice("snore", 0.45, 0.65, 2, 0.5)[:int(SR * 1.4)], 0, 0.4)), **DRY)
giant("giant_gulp", -13.5, lambda r, p: mix(0.95, (wet("gulp", 0.38, 4, 0, 0.7, 0.2), 0, 1), (thump(85, 38, 0.5, 0.12), 0.25, 0.7), (wet("mud", 0.5, 3, -3, 0.4, 0.2), 0.05, 0.5)), **NEAR)
giant("giant_slam", -9.5, lambda r, p: mix(1.6, (quake(0.85 * p, 1.4), 0, 1), (boulders(1.4, r, 0.5 * p, 0.35), 0.03, 0.6)), 2)
giant("giant_crack", -11.5, lambda r, p: mix(1.0, (steel("bone_b", 0.38 * p, 0.15, 0.12), 0, 1), (steel("rock_a", 0.55 * p, 0.2, 0.15), 0.01, 0.8), (thump(105 * p, 38, 0.5, 0.11), 0, 0.8)), 2, **NEAR)
giant("giant_tell", -15.5, lambda r, p: mix(0.42, (steel("stone", 0.55, 0.06, 0.06), 0, 0.7), (thump(80, 45, 0.35, 0.08), 0, 1), (voice("grunt_b", 0.6, 0.5, 2, 0.4)[:int(SR * 0.4)] * swell(0.4, 0.05, 0.08, 0.2), 0, 0.6)), **DRY)
giant("giant_tired", -14, lambda r, p: mix(2.4, (voice("snore", 0.42, 0.36, 2.2, 0.6), 0, 1), (fit(play(src("breath_a"), 0.32), int(SR * 1.9)), 0.3, 0.7), (voice("growl_a", 0.65, 0.5, 2, 0.4)[:int(SR * 2.2)] * swell(2.2, 0.4, 0.6, 0.6), 0, 0.5)))
giant("giant_lash", -12, lambda r, p: mix(0.95, (air(0.9, r, 60, 2200, 0.28, 0.13), 0, 1), (steel("swish", 0.35 * p, 0.5, 0.2), 0, 0.6), (thump(90 * p, 40, 0.4, 0.09), 0.3, 0.6), (steel("mud", 0.7 * p, 0.2, 0.15), 0.3, 0.4)), 2, **NEAR)
giant("giant_wave", -13.5, lambda r, p: mix(1.4, (ground(1.35, r, 0.35, 0.3, 0.15), 0, 1), (some("gas", 1.35, 0.4, r, (150, 3500)) * swell(1.35, 0.4, 0.3, 0.1), 0, 0.7), (boulders(1.2, r, 0.45, 0.4), 0.2, 0.4)), **NEAR)


# ------------------------------------------------ the Hillback: a horn grown out of a hill
def horned(d, r, speeds, up=0.12, grit=2.5):
    """A hollow horn with breath in it: low strings under a howl."""
    n = int(SR * d); u = np.interp(np.linspace(0, 1, n), *speeds); g = swell(d, up, d * 0.22, d * 0.4)
    s = loop(src("cello_g"), n, u, r) + 0.5 * loop(src("cello_g"), n, u * 0.5, r)
    return mix(d, (lowpass(drive(s, grit), 1400) * g, 0, 0.8), (lowpass(loop(src("howl"), n, u * 0.32, r), 1500) * g, 0, 0.45), (some("gas", d, 0.4, r, (150, 1600)) * g, 0, 0.25))


giant("hill_horn", -14.5, lambda r, p: horned(2.7, r, ((0, 0.2, 0.6, 0.75, 1), (0.8, 1.05, 1.08, 1.25, 1.1))), echo=(0.3, 0.45, 4), crisp=1, win=0.8, small=True)
giant("hill_call", -13.5, lambda r, p: horned(3.1, r, ((0, 0.2, 0.6, 0.8, 1), (0.42, 0.55, 0.57, 0.68, 0.45)), 0.25, 3), echo=(0.31, 0.5, 4), crisp=2, win=0.8, small=True)
giant("hill_roar", -10.5, lambda r, p: mix(2.6, (voice("brute_c", 0.45, 0.36, 3, 0.6), 0, 1), (voice("roar_c", 0.45, 0.36, 3, 0.4), 0.02, 0.8), (horned(2.4, r, ((0, 0.3, 1), (0.6, 0.85, 0.5)), 0.08, 5), 0, 0.6)), win=0.8, small=True)
giant("hill_snort", -14.5, lambda r, p: mix(0.8, (some("gas", 0.75, 0.5, r, (120, 3500)) * swell(0.75, 0.05, 0.13, 0.15), 0, 0.9), (voice("snore", 0.6 * p, 0.5 * p, 2.2, 0.5)[:int(SR * 0.75)] * swell(0.75, 0.04, 0.15, 0.2), 0, 0.9)), 2, **NEAR)
giant("hill_step", -13, lambda r, p: mix(0.7, (thump(78 * p, 32, 0.6, 0.11), 0, 1), (steel("big_thump", 0.6 * p, 0.12, 0.1), 0, 0.7), (steel("mud", 0.6 * p, 0.12, 0.1), 0, 0.35), (steel("stone", 0.7 * p, 0.06, 0.06), 0.01, 0.3)), 3, **DRY)
giant("hill_rise", -12.5, lambda r, p: mix(2.6, (ground(2.5, r, 0.7, 0.5, 0.8), 0, 1), (boulders(2.4, r, 0.35, 1.2), 0.05, 0.7), (timber(0.6, 9, r, 2.3, 0.2), 0, 0.4), (creak(2.2, 0.3, 0.42), 0.1, 0.4)), win=0.8)
giant("hill_crash", -9.5, lambda r, p: mix(1.8, (quake(0.8, 1.5), 0, 1), (boulders(1.7, r, 0.4, 0.5), 0.02, 0.7), (timber(0.55, 5, r, 0.9), 0, 0.4)))
giant("hill_hurt", -12, lambda r, p: mix(1.6, (voice("brute_a", 0.5 * p, 0.38 * p, 3, 0.5), 0, 0.9), (horned(1.5, r, ((0, 0.15, 0.5, 1), (0.8 * p, 1.35 * p, 1.1 * p, 0.55 * p)), 0.03, 4), 0, 0.7)), 2)
giant("hill_groan", -15, lambda r, p: mix(1.9, (voice("grunt_a", 0.5, 0.4, 2.4, 0.6), 0, 1), (horned(1.8, r, ((0, 0.3, 1), (0.42, 0.5, 0.32)), 0.3), 0, 0.6), (creak(1.6, 0.28, 0.24), 0.1, 0.25)), small=True)
giant("hill_death", -11, lambda r, p: mix(4.7, (voice("brute_c", 0.42, 0.26, 3, 0.6), 0, 0.9), (horned(3.4, r, ((0, 0.2, 1), (0.7, 0.8, 0.28)), 0.1, 4), 0, 0.7), (timber(0.5, 10, r, 1.8), 2.2, 0.5), (quake(0.72, 1.7), 3.2, 1), (boulders(1.4, r, 0.38, 0.5), 3.25, 0.7)), echo=(0.29, 0.45, 4), win=0.8, small=True)
giant("hill_tree", -12.5, lambda r, p: mix(1.5, (steel("wood_slam", 0.5 * p, 0.15, 0.12), 0, 0.9), (timber(0.7 * p, 7, r, 0.9), 0, 0.8), (play(src("leaves"), 0.5), 0.3, 0.5), (thump(85, 36, 0.5, 0.11), 0.75, 0.8), (steel("wood_slam", 0.45 * p, 0.15, 0.12), 0.75, 0.6)), 2, **NEAR)


# ------------------------------------------------ the Ice kraken: lake ice, and a whale under it
def ice(p, r, tau=0.25, d=1.2):
    """Ice splitting far down the lake: the high part gets there first."""
    n = int(SR * d); u = ts(d)[:n]
    x = loop(src("blade_twang"), n, p * (0.45 + 1.5 * np.exp(-u / 0.05)), r)
    return lowpass(x, 3600) * np.exp(-u / tau)[:, None]


def whale(d, r, speeds, up=0.3):
    n = int(SR * d); u = np.interp(np.linspace(0, 1, n), *speeds); g = swell(d, up, d * 0.25, d * 0.35)
    return mix(d, (lowpass(loop(src("cello_d"), n, u, r), 1500) * g, 0, 0.6), (lowpass(drive(loop(src("howl"), n, u * 0.45, r), 2), 1800) * g, 0, 0.8), (loop(src("rasp"), n, u * 0.35, r) * g, 0, 0.2))


LAKE = dict(echo=(0.19, 0.42, 4), crisp=2)
giant("krak_crack", -13, lambda r, p: mix(1.4, (ice(1.0 * p, r, 0.3), 0, 0.8), (steel("glass_a", 0.4 * p, 0.12, 0.12), 0, 0.5), (steel("bone_b", 0.5 * p, 0.1, 0.1), 0, 0.8), (thump(90, 40, 0.5, 0.1), 0, 0.6), (ice(0.75 * p, r, 0.3, 0.9), 0.35, 0.4)), 2, **LAKE)
giant("krak_groan", -15, lambda r, p: mix(3.6, (whale(3.5, r, ((0, 0.4, 1), (0.45, 0.6, 0.38)), 0.8), 0, 1), (ice(0.5, r, 0.4, 1.4), 0.9, 0.25), (creak(2.6, 0.22, 0.3), 0.4, 0.35), (ground(3.5, r, 1.0, 0.8, 0.6), 0, 0.4)), win=0.8, **LAKE, small=True)
giant("krak_burst", -10.5, lambda r, p: mix(1.7, (quake(1.0, 1.0), 0, 0.9), (steel("glass_b", 0.45, 0.3, 0.2), 0, 0.6), (steel("glass_c", 0.4, 0.4, 0.25), 0.05, 0.5), (boulders(1.5, r, 0.6, 0.35), 0, 0.6), (wet("splash", 0.45, 3, 0, 0.7, 0.3), 0.08, 0.8)), **LAKE)
giant("krak_slam", -10, lambda r, p: mix(1.6, (quake(0.9 * p, 1.1), 0, 1), (steel("glass_b", 0.5 * p, 0.2, 0.15), 0, 0.5), (wet("splash", 0.5 * p, 3, 0, 0.5, 0.3), 0.02, 0.6)), 2, **LAKE)
giant("krak_splash", -14, lambda r, p: mix(1.3, (wet("splash", 0.55 * p, 2, 1, 0.6, 0.25), 0, 1), (some("gas", 1.2, 0.5, r, (400, 6000)) * swell(1.2, 0.08, 0.25, 0.1), 0.03, 0.35), (thump(90, 40, 0.4, 0.09), 0, 0.6)), 2, **NEAR)
giant("krak_drip", -18, lambda r, p: mix(0.75, (wet("wet_d", 1.0 * p, 0, 0, 0.2, 0.1), 0, 1), (wet("wet_a", 1.3 * p, 0, 0, 0.1, 0.08), 0.28, 0.6), (wet("gulp", 1.1 * p, 0, 0, 0.1, 0.08), 0.42, 0.5)), 2, **DRY)
giant("krak_rise", -14, lambda r, p: mix(1.0, (some("boiling", 0.95, 0.6, r, (60, 3500)) * swell(0.95, 0.5, 0.15, 0.15), 0, 1), (ground(0.95, r, 0.5, 0.15, 0.15), 0, 0.8), (wet("mud", 0.5, 2, 0, 0.7, 0.2), 0.1, 0.5)), **NEAR)
giant("krak_whoosh", -13.5, lambda r, p: mix(0.8, (air(0.75, r, 60, 1800, 0.24, 0.12), 0, 1), (steel("swish", 0.4 * p, 0.4, 0.15), 0, 0.6), (wet("wet_b", 0.6 * p, 1, -2), 0.1, 0.3)), 2, **DRY)
giant("krak_sing", -15.5, lambda r, p: mix(2.2, (ice(0.8, r, 0.6, 2.1), 0, 0.6), (whale(2.1, r, ((0, 0.35, 1), (0.9, 1.15, 0.7)), 0.35), 0, 0.9), (ice(1.1, r, 0.35, 1.2), 0.8, 0.3)), win=0.6, **LAKE)
giant("krak_roar", -10.5, lambda r, p: mix(2.9, (voice("roar_b", 0.4, 0.32, 3, 0.6), 0, 1), (voice("rasp", 0.35, 0.26, 3, 0.4), 0, 0.6), (whale(2.6, r, ((0, 0.25, 1), (0.6, 0.95, 0.5)), 0.12), 0, 0.7), (wet("burble", 0.45, 2, 0, 1.6, 0.4), 0.1, 0.35)), win=0.8, **LAKE)
giant("krak_hurt", -12, lambda r, p: mix(1.6, (voice("monster_a", 0.75 * p, 0.55 * p, 3, 0.3)[:int(SR * 1.5)] * swell(1.5, 0.02, 0.4, 0.5), 0, 1), (whale(1.5, r, ((0, 0.15, 1), (0.9 * p, 1.5 * p, 0.6 * p)), 0.04), 0, 0.7)), 2, **LAKE)
giant("krak_cut", -12, lambda r, p: mix(0.85, (wet("rip", 0.45, 3, 0, 0.5, 0.15), 0, 1), (wet("splash", 0.7, 2, 0, 0.2, 0.15), 0.1, 0.6), (steel("bone_a", 0.6, 0.08, 0.08), 0, 0.6), (thump(110, 45, 0.35, 0.08), 0, 0.7)), **NEAR)
giant("krak_spit", -13, lambda r, p: mix(0.7, (wet("spit_a", 0.45 * p, 3, 0, 0.4, 0.15), 0, 1), (thump(130 * p, 50, 0.3, 0.07), 0, 0.8), (steel("glass_c", 0.8 * p, 0.05, 0.05), 0, 0.25)), 2, **NEAR)
giant("krak_death", -11, lambda r, p: mix(5.4, (voice("roar_b", 0.36, 0.22, 3, 0.6), 0, 1), (whale(4.2, r, ((0, 0.15, 1), (0.9, 1.0, 0.25)), 0.15), 0.1, 0.8), (ice(0.5, r, 0.5, 1.4), 2.4, 0.35), (quake(0.8, 1.4), 3.6, 0.9), (wet("splash", 0.35, 3, 0, 1.2, 0.4), 3.65, 0.9), (some("boiling", 1.6, 0.5, r, (60, 3000)) * swell(1.6, 0.2, 0.5, 0.2), 3.8, 0.5)), win=0.8, **LAKE)


# ------------------------------------------------ the Storm ray: weather with wings
SKY = dict(echo=(0.23, 0.42, 5), crisp=2)
def sky(d, r, speeds, up=0.3):
    """A long call with wind in it."""
    n = int(SR * d); u = np.interp(np.linspace(0, 1, n), *speeds); g = swell(d, up, d * 0.25, d * 0.35)
    return mix(d, (lowpass(loop(src("howl"), n, u * 0.5, r), 2400) * g, 0, 0.8), (lowpass(loop(src("cello_d"), n, u, r), 1800) * g, 0, 0.5), (some("gas", d, 0.4, r, (200, 3000)) * g, 0, 0.3))


giant("ray_call", -14.5, lambda r, p: mix(3.7, (sky(3.6, r, ((0, 0.3, 0.55, 1), (0.6, 0.95, 0.85, 0.5)), 0.5), 0, 1), (ground(3.6, r, 1.0, 0.8, 0.8, 0.7), 0, 0.35)), win=0.8, **SKY)
giant("ray_wing", -13.5, lambda r, p: mix(1.0, (air(0.95, r, 40, 1000, 0.3, 0.17), 0, 1), (steel("cloth_a", 0.4 * p, 0.4, 0.2), 0.1, 0.6), (thump(66, 34, 0.5, 0.12), 0.22, 0.6)), 2, **NEAR)
giant("ray_charge", -14, lambda r, p: mix(1.15, (current(1.12, r, 0.95, 0.05, 0.05, 0.9), 0, 1), (ground(1.12, r, 0.9, 0.08, 0.05), 0, 0.6)), **DRY)
giant("ray_strike", -9.5, lambda r, p: thunder(1.9, r, p), 2, win=0.5, **SKY)
giant("ray_breath", -13, lambda r, p: mix(1.05, (some("burn", 1.0, 0.8, r, (60, 4000)) * swell(1.0, 0.05, 0.1, 0.75), 0, 0.8), (current(1.0, r, 0.04, 0.1, 0.75, 0.9), 0, 0.9), (ground(1.0, r, 0.05, 0.1, 0.75, 0.8), 0, 0.5)), **DRY)
giant("ray_tell", -15.5, lambda r, p: mix(0.38, (zap("em_ticks", 0.35, 0.1, 0.7, r), 0, 0.9), (drive(zap("em_low", 0.35, 0.12, 0.8, r, 0, 60), 2), 0, 0.8), (steel("button", 0.5, 0.03, 0.03), 0, 0.4)), **DRY)
giant("ray_clap", -9, lambda r, p: mix(2.0, (air(0.35, r, 40, 900, 0.25, 0.05), 0, 0.4), (thunder(1.75, r, 0.75, 0.6), 0.22, 1), (quake(0.9, 1.2), 0.22, 0.7)), win=0.5, **SKY)
giant("ray_lash", -12, lambda r, p: mix(0.8, (air(0.7, r, 120, 4000, 0.16, 0.09), 0, 0.9), (steel("belt", 0.5 * p, 0.05, 0.05), 0.16, 0.7), (zap("em_tear", 0.4, 0.08, 0.9 * p, r), 0.16, 0.7), (thump(110, 48, 0.3, 0.07), 0.16, 0.6)), 2, **NEAR)
giant("ray_pass", -11.5, lambda r, p: mix(1.9, (air(1.85, r, 35, 1600, 0.7, 0.3), 0, 1), (some("rocket", 1.85, np.linspace(0.6, 0.38, int(SR * 1.85)), r, (40, 1800)) * swell(1.85, 0.7, 0.3), 0, 0.6), (ground(1.85, r, 0.7, 0.35), 0, 0.8)), **NEAR)
giant("ray_scream", -11, lambda r, p: mix(2.3, (voice("mantis_b", 0.42, 0.34, 2.8, 0.5), 0, 0.8), (voice("scream_a", 0.48, 0.38, 2.6, 0.2), 0, 0.5), (sky(2.2, r, ((0, 0.2, 1), (0.9, 1.5, 0.8)), 0.08), 0, 0.8), (voice("roar_c", 0.45, 0.38, 2.6, 0.5), 0.02, 0.6)), win=0.8, **SKY)
giant("ray_orb", -14, lambda r, p: mix(0.65, (current(0.6, r, 0.03, 0.12, 0.1, 0.9 * p), 0, 1), (thump(130 * p, 55, 0.3, 0.07), 0, 0.7), (steel("swish", 0.7 * p, 0.2, 0.1), 0, 0.4)), 2, **NEAR)
giant("ray_nova", -11.5, lambda r, p: mix(2.5, (current(2.45, r, 1.9, 0.12, 0.25, 0.9), 0, 1), (ground(2.45, r, 1.9, 0.15, 0.25, 0.7), 0, 0.9), (air(2.45, r, 60, 2500, 2.0, 0.2), 0, 0.5)), win=0.8, **NEAR)
giant("ray_tired", -14.5, lambda r, p: mix(1.9, (fit(play(src("breath_a"), 0.33), int(SR * 1.8)), 0, 0.9), (sky(1.8, r, ((0, 0.3, 1), (0.6, 0.62, 0.36)), 0.2), 0, 0.8), (zap("em_ticks", 1.6, 0.6, 0.6, r), 0.1, 0.2)))
giant("ray_feed", -14.5, lambda r, p: mix(2.6, (current(2.5, r, 0.4, 0.5, 1.2, 0.6), 0, 1), (voice("beast_low", 0.7, 0.8, 2, 0.4)[:int(SR * 2.5)] * swell(2.5, 0.5, 0.5, 1.0), 0, 0.7)), win=0.8, **NEAR)
giant("ray_hurt", -11.5, lambda r, p: mix(1.2, (voice("mantis_a", 0.55 * p, 0.42 * p, 2.8, 0.4), 0, 0.9), (voice("yelp", 0.45 * p, 0.33 * p, 2.8, 0.5), 0, 0.9), (zap("em_tear", 0.4, 0.1, 0.9, r), 0, 0.3)), 2)
giant("ray_cut", -12, lambda r, p: mix(0.95, (wet("rip", 0.42, 3, 0, 0.6, 0.15), 0, 1), (steel("cloth_a", 0.5, 0.4, 0.15), 0, 0.5), (zap("em_tear", 0.6, 0.15, 0.8, r), 0.05, 0.5), (thump(105, 42, 0.4, 0.09), 0, 0.7)), **NEAR)
giant("ray_crash", -9.5, lambda r, p: mix(2.2, (air(0.5, r, 40, 1200, 0.4, 0.06), 0, 0.5), (quake(0.72, 1.6), 0.4, 1), (boulders(1.6, r, 0.42, 0.5), 0.42, 0.6), (current(1.2, r, 0.02, 0.35, 0.1), 0.42, 0.35)), win=0.5)


# ------------------------------------------------ the Stiltwalker: a wood that gets up
WOOD = dict(echo=(0.09, 0.3, 3), crisp=2)
def reeds(d, r, speeds, up=0.2):
    """Air through a hollow tree: two pipes that don't agree."""
    n = int(SR * d); u = np.interp(np.linspace(0, 1, n), *speeds); g = swell(d, up, d * 0.25, d * 0.4)
    s = loop(src("cello_c"), n, u, r) + 0.8 * loop(src("cello_c"), n, u * 1.06, r)
    return mix(d, (lowpass(drive(s, 4), 1600) * g, 0, 0.8), (lowpass(loop(src("howl"), n, u * 0.4, r), 1600) * g, 0, 0.5), (some("gas", d, 0.45, r, (200, 2500)) * g, 0, 0.3))


giant("sw_creak", -14.5, lambda r, p: creak(1.5, 0.34 * p, 0.5 * p), 2, **WOOD)
giant("sw_step", -12.5, lambda r, p: mix(0.65, (steel("wood_slam", 0.45 * p, 0.1, 0.1), 0, 0.9), (thump(84 * p, 34, 0.5, 0.1), 0, 1), (steel("mud", 0.7 * p, 0.1, 0.08), 0, 0.35)), 3, **WOOD)
giant("sw_raise", -14.5, lambda r, p: mix(1.05, (creak(1.0, 0.36, 0.55) * swell(1.0, 0.4, 0.12, 0.45), 0, 1), (play(src("leaves"), 0.55), 0.1, 0.4), (timber(1.0, 4, r, 0.9), 0, 0.3)), **WOOD)
giant("sw_tell", -15, lambda r, p: mix(0.4, (steel("wood_hit", 0.55, 0.05, 0.06), 0, 1), (steel("wood_hit", 0.6, 0.05, 0.06), 0.13, 0.8), (thump(100, 55, 0.2, 0.05), 0, 0.5)), **WOOD)
giant("sw_spear", -10.5, lambda r, p: mix(1.2, (steel("wood_slam", 0.45 * p, 0.15, 0.12), 0, 1), (quake(1.05 * p, 0.7), 0, 0.8), (boulders(1.0, r, 0.7, 0.2), 0.01, 0.5), (steel("bone_b", 0.6 * p, 0.08, 0.08), 0, 0.5)), 2, **WOOD)
giant("sw_sweep", -12.5, lambda r, p: mix(1.0, (air(0.95, r, 50, 2000, 0.34, 0.16), 0, 1), (play(src("leaves"), 0.6 * p), 0.1, 0.6), (steel("swish", 0.35 * p, 0.5, 0.2), 0, 0.5)), 2, **WOOD)
giant("sw_drop", -9.5, lambda r, p: mix(1.9, (quake(0.75, 1.5), 0, 1), (timber(0.5, 8, r, 1.3), 0, 0.6), (boulders(1.5, r, 0.45, 0.4), 0.02, 0.5), (play(src("leaves"), 0.4), 0.15, 0.4)), win=0.5, **WOOD)
giant("sw_click", -16, lambda r, p: mix(0.5, *[(steel("wood_hit", q * p, 0.03, 0.04), at, g) for q, at, g in ((0.85, 0, 1), (0.95, 0.09, 0.7), (0.8, 0.19, 0.9), (0.9, 0.31, 0.6))]), 2, **WOOD)
giant("sw_grab", -12, lambda r, p: mix(0.75, (steel("wood_slam", 0.6 * p, 0.1, 0.08), 0, 0.9), (creak(0.6, 0.6, 0.8), 0.04, 0.6), (steel("cloth_a", 0.6, 0.15, 0.1), 0, 0.4), (thump(105, 48, 0.35, 0.08), 0, 0.8)), 2, **WOOD)
giant("sw_roar", -10.5, lambda r, p: mix(3.1, (reeds(3.0, r, ((0, 0.2, 0.7, 1), (0.55, 0.9, 0.8, 0.42)), 0.15), 0, 1), (voice("roar_c", 0.36, 0.3, 3, 0.6), 0.02, 0.9), (creak(2.4, 0.3, 0.22), 0.2, 0.4)), win=0.8, echo=(0.17, 0.4, 4), crisp=2)
giant("sw_wake", -11.5, lambda r, p: mix(3.6, (ground(3.5, r, 1.2, 0.7, 1.0), 0, 0.9), (creak(3.2, 0.2, 0.32), 0.1, 0.8), (timber(0.6, 14, r, 3.4, 0.3), 0, 0.7), (boulders(2.6, r, 0.35, 1.0), 0.8, 0.5), (play(src("leaves"), 0.35), 1.6, 0.4)), win=0.8, **WOOD)
giant("sw_hurt", -12, lambda r, p: mix(1.4, (reeds(1.3, r, ((0, 0.12, 1), (0.9 * p, 1.5 * p, 0.7 * p)), 0.02), 0, 0.9), (voice("brute_a", 0.5 * p, 0.4 * p, 2.8, 0.4), 0, 0.7), (steel("bone_b", 0.5 * p, 0.1, 0.1), 0, 0.6)), 2, **WOOD)
giant("sw_tired", -14.5, lambda r, p: mix(2.0, (creak(1.8, 0.34, 0.2), 0, 0.9), (reeds(1.8, r, ((0, 0.2, 1), (0.5, 0.5, 0.3)), 0.2), 0, 0.7), (fit(play(src("breath_a"), 0.35), int(SR * 1.7)), 0.1, 0.5)), **WOOD)
giant("sw_crack", -11.5, lambda r, p: mix(1.0, (steel("wood_hit", 0.45 * p, 0.1, 0.1), 0, 1), (steel("bone_b", 0.42 * p, 0.12, 0.1), 0, 0.9), (timber(0.8 * p, 5, r, 0.85, 0.05), 0, 0.5), (thump(100 * p, 42, 0.4, 0.09), 0, 0.7)), 2, **WOOD)
giant("sw_fell", -12, lambda r, p: mix(1.4, (creak(0.7, 0.4, 0.6), 0, 0.6), (timber(0.7, 5, r, 0.8), 0, 0.6), (play(src("leaves"), 0.5), 0.2, 0.5), (quake(1.0, 0.8), 0.6, 0.9)), **WOOD)
giant("sw_roots", -13, lambda r, p: mix(1.75, (ground(1.7, r, 0.5, 0.3, 0.6), 0, 1), (boulders(1.6, r, 0.5, 0.7), 0, 0.6), (creak(1.6, 0.4, 0.55), 0, 0.6), (steel("mud", 0.45, 0.6, 0.3), 0.3, 0.4)), **WOOD)
giant("sw_snap", -10.5, lambda r, p: mix(1.5, (steel("wood_hit", 0.35, 0.15, 0.12), 0, 1), (steel("wood_slam", 0.4, 0.15, 0.12), 0, 0.8), (steel("bone_a", 0.33, 0.15, 0.12), 0.005, 0.8), (thump(88, 34, 0.6, 0.14), 0, 0.9), (timber(0.6, 8, r, 1.4, 0.1), 0, 0.5)), echo=(0.13, 0.35, 3), crisp=2)
giant("sw_crash", -9.5, lambda r, p: mix(2.7, (creak(0.9, 0.3, 0.5), 0, 0.5), (timber(0.55, 6, r, 1.0), 0, 0.5), (quake(0.7, 1.7), 0.75, 1), (timber(0.5, 8, r, 1.4), 0.76, 0.6), (boulders(1.7, r, 0.4, 0.5), 0.78, 0.6), (play(src("leaves"), 0.35), 0.9, 0.4)), win=0.5, **WOOD)

# ------------------------------------------------ the Volcano crab: plates of stone over a fire
BASIN = dict(echo=(0.13, 0.3, 3), crisp=3)
giant("vc_burn", -14.5, lambda r, p: mix(0.8, (steam(0.75, r, 0.01, 0.12, 0.18, 0.7), 0, 0.8), (some("boiling", 0.75, 0.7, r, (80, 3500)) * swell(0.75, 0.03, 0.2, 0.15), 0, 0.7)), 2, **DRY)
giant("vc_groan", -14.5, lambda r, p: mix(2.7, (voice("growl_a", 0.55, 0.42, 2.6, 0.6)[:int(SR * 2.6)] * swell(2.6, 0.4, 0.6, 0.9), 0, 1), (steel("groan", 0.3, 1.8, 0.5), 0.1, 0.5), (some("boiling", 2.5, 0.4, r, (40, 1500)) * swell(2.5, 0.5, 0.6, 0.6), 0, 0.5)), win=0.8, **BASIN, small=True)
giant("vc_step", -13.5, lambda r, p: mix(0.45, (steel("stone", 0.8 * p, 0.07, 0.07), 0, 1), (steel("rock_c", 0.7 * p, 0.05, 0.06), 0, 0.5), (thump(95 * p, 42, 0.35, 0.08), 0, 0.8)), 3, **DRY)
giant("vc_raise", -15, lambda r, p: mix(0.95, (some("roller", 0.9, np.linspace(0.45, 0.7, int(SR * 0.9)), r, (50, 1800)) * swell(0.9, 0.5, 0.1, 0.25), 0, 1), (steel("saw_scrape", 0.4, 0.6, 0.2), 0, 0.35), (steel("stone", 0.6, 0.06, 0.06), 0.72, 0.5)), **DRY)
giant("vc_tell", -15, lambda r, p: mix(0.36, (steel("stone", 0.95, 0.04, 0.05), 0, 0.9), (steel("stone", 0.85, 0.04, 0.05), 0.12, 1), (thump(100, 52, 0.2, 0.05), 0.12, 0.5)), **DRY)
giant("vc_smash", -10, lambda r, p: mix(1.4, (quake(0.95 * p, 1.1), 0, 1), (steel("stone", 0.5 * p, 0.2, 0.15), 0, 0.8), (boulders(1.2, r, 0.55, 0.3), 0.01, 0.6)), 2, **BASIN)
giant("vc_sweep", -12.5, lambda r, p: mix(0.95, (air(0.9, r, 50, 1700, 0.3, 0.15), 0, 1), (some("roller", 0.9, 0.55, r, (60, 1600)) * swell(0.9, 0.3, 0.15), 0, 0.6), (boulders(0.8, r, 0.7, 0.2), 0.15, 0.4)), 2, **BASIN)
giant("vc_snip", -11.5, lambda r, p: mix(0.6, (steel("stone", 0.75 * p, 0.05, 0.05), 0, 1), (steel("bone_a", 0.6 * p, 0.06, 0.06), 0, 0.8), (steel("knock_c", 0.6 * p, 0.05, 0.05), 0, 0.6), (thump(115 * p, 50, 0.3, 0.07), 0, 0.8)), 2, **BASIN)
giant("vc_scuttle", -13, lambda r, p: mix(1.35, *[(steel(("stone", "rock_c", "knock_c")[k % 3], (0.8 + 0.12 * ((k * 5) % 4)) * p, 0.04, 0.05), 0.11 * k + r.uniform(0, 0.03), r.uniform(0.6, 1)) for k in range(11)], (ground(1.3, r, 0.2, 0.25, 0.6), 0, 0.6)), 2, **DRY)
giant("vc_rumble", -13, lambda r, p: mix(2.0, (ground(1.95, r, 0.4, 0.3, 1.0), 0, 1), (some("boiling", 1.95, 0.4, r, (40, 1800)) * swell(1.95, 0.5, 0.3, 0.9), 0, 0.6), (boulders(1.8, r, 0.4, 0.9), 0.1, 0.4)), win=0.8, **NEAR, small=True)
giant("vc_boom", -9, lambda r, p: mix(2.4, (cut(play(src("cannon_1"), 0.5), 0.4, 0.5), 0, 0.9), (quake(0.7, 1.7), 0, 1), (fire(2.0, r, 0.03, 0.4, 0.5, 0.55), 0.03, 0.6), (boulders(1.8, r, 0.45, 0.6), 0.2, 0.4)), echo=(0.21, 0.4, 4), win=0.6)
giant("vc_bomb", -12.5, lambda r, p: mix(0.8, (thump(110 * p, 42, 0.45, 0.1), 0, 1), (steel("stone", 0.6 * p, 0.1, 0.1), 0, 0.7), (fire(0.7, r, 0.01, 0.1, 0.15, 0.8), 0.01, 0.6)), 3, **NEAR)
giant("vc_splash", -13, lambda r, p: mix(1.1, (wet("mud", 0.5 * p, 3, -1, 0.5, 0.2), 0, 1), (wet("splash", 0.5 * p, 3, -4, 0.4, 0.2), 0, 0.7), (steam(1.0, r, 0.05, 0.15, 0.25, 0.7), 0.05, 0.4), (thump(95, 42, 0.4, 0.09), 0, 0.7)), 2, **NEAR)
giant("vc_dive", -12.5, lambda r, p: mix(1.6, (wet("mud", 0.38, 3, -2, 1.0, 0.3), 0, 1), (some("boiling", 1.5, 0.45, r, (50, 2000)) * swell(1.5, 0.3, 0.4, 0.3), 0, 0.8), (ground(1.5, r, 0.15, 0.4, 0.3), 0, 0.8), (steam(1.3, r, 0.1, 0.2, 0.4, 0.5), 0.1, 0.35)), **NEAR)
giant("vc_wake", -10.5, lambda r, p: mix(2.5, (ground(2.4, r, 1.0, 0.4, 0.5), 0, 0.9), (boulders(2.2, r, 0.4, 0.9), 0, 0.7), (steel("groan", 0.3, 1.5, 0.4), 0, 0.4), (quake(0.85, 1.3), 1.0, 0.9), (fire(1.4, r, 0.05, 0.3, 0.4, 0.55), 1.02, 0.5)), win=0.8, **BASIN)
giant("vc_surge", -11, lambda r, p: mix(2.5, (some("boiling", 2.4, 0.4, r, (40, 2500)) * swell(2.4, 0.8, 0.5, 0.5), 0, 0.9), (ground(2.4, r, 0.8, 0.5, 0.5), 0, 1), (fire(2.3, r, 0.7, 0.5, 0.5, 0.5), 0.05, 0.6), (wet("mud", 0.35, 3, -2, 1.2, 0.4), 0.4, 0.5)), win=0.8, **NEAR)
giant("vc_spray", -12, lambda r, p: mix(1.75, (fire(1.7, r, 0.05, 1.1, 0.2, 0.7), 0, 1), (steam(1.7, r, 0.04, 1.1, 0.2, 0.5), 0, 0.6), (some("boiling", 1.7, 0.7, r, (60, 3000)) * swell(1.7, 0.05, 0.2, 1.1), 0, 0.4)), **DRY)
giant("vc_grab", -12, lambda r, p: mix(0.75, (steel("stone", 0.6 * p, 0.1, 0.08), 0, 1), (steel("plate_c", 0.55 * p, 0.1, 0.08), 0, 0.5), (some("roller", 0.6, 0.5, r, (60, 1500)) * swell(0.6, 0.1, 0.12, 0.15), 0.03, 0.5), (thump(100, 44, 0.4, 0.09), 0, 0.9)), 2, **NEAR)
giant("vc_click", -16, lambda r, p: mix(0.42, (steel("stone", 1.25 * p, 0.03, 0.03), 0, 1), (steel("stone", 1.4 * p, 0.03, 0.03), 0.1, 0.7), (steel("knock_c", 1.1 * p, 0.03, 0.03), 0.21, 0.8)), 2, **DRY)
giant("vc_crash", -9.5, lambda r, p: mix(2.4, (quake(0.7, 1.7), 0, 1), (steel("stone", 0.4, 0.3, 0.2), 0, 0.7), (boulders(2.0, r, 0.4, 0.6), 0.02, 0.7), (quake(0.9, 0.8), 0.55, 0.5), (steam(1.6, r, 0.1, 0.4, 0.4, 0.5), 0.3, 0.3)), win=0.5, **BASIN)
giant("vc_hurt", -12, lambda r, p: mix(1.25, (voice("monster_b", 0.9 * p, 0.65 * p, 3, 0.2)[:int(SR * 1.2)] * swell(1.2, 0.02, 0.3, 0.4), 0, 0.9), (voice("brute_b", 0.5 * p, 0.4 * p, 3, 0.5), 0, 0.9), (steam(1.0, r, 0.02, 0.2, 0.25, 0.6), 0.02, 0.35)), 2, **BASIN, small=True)
giant("vc_tired", -14, lambda r, p: mix(2.0, (steam(1.8, r, 0.1, 0.6, 0.4, 0.45), 0, 0.8), (voice("snore", 0.42, 0.34, 2.2, 0.6)[:int(SR * 1.9)], 0, 0.8), (some("boiling", 1.8, 0.45, r, (50, 1500)) * swell(1.8, 0.2, 0.5, 0.5), 0, 0.4)), **NEAR)
giant("vc_crack", -11.5, lambda r, p: mix(1.0, (steel("stone", 0.45 * p, 0.15, 0.12), 0, 1), (steel("bone_b", 0.4 * p, 0.12, 0.1), 0, 0.8), (boulders(0.9, r, 0.65, 0.2), 0.03, 0.5), (thump(105, 42, 0.45, 0.1), 0, 0.8), (steam(0.8, r, 0.05, 0.1, 0.2, 0.8), 0.05, 0.3)), 2, **BASIN)
giant("vc_roar", -10.5, lambda r, p: mix(3.1, (voice("monster_c", 0.42, 0.33, 3, 0.6), 0, 1), (voice("brute_b", 0.32, 0.26, 3, 0.4), 0, 0.7), (fire(3.0, r, 0.3, 1.4, 0.5, 0.5), 0, 0.6), (steel("groan", 0.32, 1.8, 0.5), 0.1, 0.35)), win=0.8, echo=(0.19, 0.4, 4), crisp=3, small=True)
giant("glint", -17, lambda r, p: mix(0.5, (steel("glass_c", 1.25 * p, 0.05, 0.09), 0, 1), (steel("glass_a", 1.5 * p, 0.03, 0.06), 0.012, 0.5), (steel("glass_c", 1.9 * p, 0.03, 0.10), 0.05, 0.35)), 3, **DRY)      # frost or crystal underfoot

if __name__ == "__main__":
    want = sys.argv[2:]
    for nm in OUT:
        if not want or any(nm.startswith(w) for w in want):
            save(os.path.join(sys.argv[1], nm + ".wav"), OUT[nm]())
