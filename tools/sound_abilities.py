#!/usr/bin/env python3
"""Ship abilities (flight/abilities.gd, foe_abilities.gd) and ultimates
(flight/ultimates.gd), built from recordings with the tools of sound_real.py and
heard from the pilot's seat, through the hull.

    python3 tools/sound_abilities.py OUT_DIR [name ...]

Each is a machine on your ship doing something, not a spell: a coil dumping, a
rack opening, a pump, a clamp. What charges up is low and rough, never a whine.
"""
import sys
from sound_real import *
from sound_real import roar, away
from sound_special import collect, some

OUT = {}
make = collect(OUT)


def curve(d, up, hold, tau):
    """Swells in `up` seconds, stays for `hold`, dies away."""
    t = ts(d)[:, None]
    return np.minimum(t / up, 1) ** 1.5 * np.exp(-np.maximum(t - up - hold, 0) / tau) * np.minimum((d - t) / 0.05, 1)


def coil(d, r, f0, f1, bend=1.5, name="em_buzz"):
    """Current building in (or running out of) a coil bank: hum from speed f0
    to f1, the grit of it rising along."""
    n = int(SR * d); u = ts(d)[:n] / d
    x = loop(src(name), n, f0 + (f1 - f0) * u ** bend, r)
    return drive(highpass(lowpass(x, 3600), 55), 2.5)


def charge(d, r, big):
    """`d` seconds of a bank filling, up to the moment it lets go."""
    n = int(SR * d); u = (ts(d)[:n] / d)[:, None]
    low = np.sin(6.283 * np.cumsum((34 + 40 * u[:, 0] ** 1.6) / big ** 0.3) / SR)
    x = mix(d, (steel("breech", 0.8 / big ** 0.2, 0.05, 0.05), 0, 0.3), (coil(d, r, 0.22, 0.85 / big ** 0.25) * (0.12 + 0.88 * u ** 1.7), 0, 0.75), (stereo(low) * u ** 1.2, 0, 0.3),
            (some("crackle", d, 1.0, r, (500, 8000)) * u ** 3, 0, 0.4), (some("rumble", d, 0.9, r, (30, 260)) * u ** 1.5, 0, 0.45), (some("gear", d, 0.8, r) * (0.3 + 0.7 * u), 0, 0.14))
    return fades(x, 0.01, 0.02)


def boomer(r, p, d=2.0, tail=0.35):
    """A blast outside, felt through the frame."""
    return mix(d, (shot("arisaka", 0.4 * p, 0.09, 0.16, 3.0, 2), 0, 1), (cut(play(src("boom"), 0.8 * p), 0.2, tail), 0, 0.8), (cut(play(src("cannon_1"), 0.55 * p), 0.2, 0.25), 0.004, 0.4), (thump(82, 29, min(d, 1.1), 0.27), 0, 0.85),
               (some("rumble", d, 0.7 * p, r, (30, 500)) * curve(d, 0.03, 0.1, tail), 0.02, 0.5), (steel("debris", 0.8 * p, 0.25, 0.2), 0.1, 0.1))


# ------------------------------------------------------------- winding up
@make(-19, 1, 0.3)
def ab_charge(r, i):
    return hull(charge(0.4, r, 1.0), 0.18, 0.4, 2200, 2)


@make(-16, 1, 0.3)
def ab_lance_charge(r, i):
    return hull(charge(1.1, r, 1.6), 0.2, 0.6, 2000, 2)


@make(-13.5, 1, 0.4)
def ult_charge(r, i):
    """The spine of the ship filling: 2.2 s."""
    x = charge(2.2, r, 3.0)
    add(x, steel("groan", 0.5, 0.5, 0.3), 1.2, 0.12); add(x, steel("plate_b", 0.45, 0.1, 0.15), 0.5, 0.14); add(x, steel("plate_a", 0.4, 0.1, 0.15), 1.45, 0.18)
    return hull(x, 0.25, 1.0, 1700, 2)


# --------------------------------------------- an enemy winding up (foe_tells.gd)
# One each, as long as the wind-up in foe_abilities.gd DEFS, so a pilot can tell
# them apart by ear: what the machine does, over a bed of the coil filling.
def tell(d, r, bed, *parts, cut_hz=2600):
    """`bed`: how much of the charging coil is under it."""
    layers = [(charge(d, r, 1.2), 0, bed)] if bed else []
    return hull(fades(mix(d, *layers, *parts), 0.004, 0.02), 0.16, 0.4, cut_hz, 3)


def rising(d, power=1.5):
    return (ts(d) / d)[:, None] ** power


@make(-14, 1, 0.3)
def tell_rockets(r, i):
    """Four tube doors, one after another."""
    return tell(0.6, r, 0.2, *[(steel("breech", 0.85 + 0.06 * k, 0.04, 0.03), 0.02 + 0.13 * k, 0.7) for k in range(4)], *[(thump(150, 70, 0.1, 0.03), 0.02 + 0.13 * k, 0.4) for k in range(4)])


@make(-14, 1, 0.3)
def tell_ion(r, i):
    """An arc stuttering between two prongs."""
    d = 0.5
    gate = lowpass((r.random(int(d * 32) + 1) < 0.6).repeat(int(SR / 32) + 1)[:int(SR * d)].astype(float), 500)[:, None]
    return tell(d, r, 0.25, (drive(some("em_tear", d, 1.1, r, (200, 6000)), 2) * gate * rising(d, 0.6), 0, 0.7), (some("crackle", d, 1.3, r, (900, 9000)) * gate, 0, 0.5), cut_hz=3400)


@make(-14, 1, 0.3)
def tell_overdrive(r, i):
    """Feed motors running up."""
    d = 0.5; n = int(SR * d); u = ts(d)[:n] / d
    return tell(d, r, 0.2, (drive(loop(src("gear"), n, 0.5 + 1.0 * u, r), 2) * rising(d, 0.8), 0, 0.8), (some("burn", d, 0.9, r, (60, 900)) * rising(d), 0, 0.5), (steel("ar_bolt", 0.7, 0.04, 0.03), 0, 0.5))


@make(-14, 1, 0.3)
def tell_mines(r, i):
    """A ratchet feeding a rack out of the stern."""
    d = 0.4
    return tell(d, r, 0.0, (motor("ratchet", d, 0.8, r, 0.02), 0, 0.7), (steel("thunk", 0.8, 0.05, 0.04), 0.04, 0.7), (steel("thunk", 0.74, 0.05, 0.04), 0.16, 0.7), (steel("thunk", 0.68, 0.05, 0.04), 0.28, 0.7))


@make(-15, 1, 0.3)
def tell_overcharge(r, i):
    """A steady clean hum climbing, no crackle: help for somebody else."""
    d = 0.7; u = ts(d) / d
    tone = stereo(np.sin(6.283 * np.cumsum(110 + 55 * u) / SR) + 0.5 * np.sin(6.283 * np.cumsum(220 + 110 * u) / SR))
    return tell(d, r, 0.15, (tone * rising(d, 0.7), 0, 0.5), (coil(d, r, 0.5, 0.9, 1.0, "em_low") * rising(d, 0.6), 0, 0.6))


@make(-13, 1, 0.3)
def tell_torpedo(r, i):
    """Gas drawn in, thicker and thicker."""
    d = 1.0
    return tell(d, r, 0.25, (some("gas", d, 0.6, r, (150, 3000)) * rising(d, 1.8), 0, 0.8), (some("boiling", d, 0.7, r, (80, 1800)) * rising(d, 0.8), 0, 0.6), (steel("hydraulic", 0.8, 0.3, 0.2), 0, 0.4))


@make(-13, 1, 0.3)
def tell_emp(r, i):
    """A throb that quickens."""
    d = 1.3; u = ts(d) / d
    beat = (0.5 + 0.5 * np.sin(6.283 * np.cumsum(3 + 15 * u ** 1.5) / SR - 1.57))[:, None]
    return tell(d, r, 0.15, (coil(d, r, 0.3, 0.8, 1.2, "em_low") * beat, 0, 0.9), (stereo(np.sin(6.283 * np.cumsum(70 + 50 * u) / SR)) * beat, 0, 0.5))


@make(-13.5, 1, 0.3)
def tell_arc(r, i):
    """Static all over a hull, denser and denser."""
    d = 0.9
    gate = lowpass((r.random(int(d * 40) + 1) < np.linspace(0.2, 0.95, int(d * 40) + 1)).repeat(int(SR / 40) + 1)[:int(SR * d)].astype(float), 600)[:, None]
    return tell(d, r, 0.2, (some("crackle", d, 1.0, r, (500, 9000)) * gate, 0, 0.9), (some("em_ticks", d, 1.0, r, (900, 9000)) * gate, 0, 0.5), (some("rumble", d, 0.8, r, (30, 260)) * rising(d), 0, 0.4), cut_hz=3600)


@make(-13, 1, 0.3)
def tell_lance(r, i):
    """The long one: a bank filling, then the breech locks as the aim does."""
    d = 1.6
    return tell(d, r, 0.9, (steel("breech", 0.6, 0.08, 0.06), 1.25, 0.8), (thump(90, 45, 0.2, 0.06), 1.25, 0.6))


@make(-13, 1, 0.3)
def tell_broadside(r, i):
    """Gunports thrown open down the whole side."""
    d = 1.1
    return tell(d, r, 0.15, *[(steel("plate_a", 0.62 + 0.03 * k, 0.05, 0.05), 0.04 + 0.16 * k, 0.6) for k in range(6)], *[(thump(105, 45, 0.16, 0.05), 0.04 + 0.16 * k, 0.6) for k in range(6)])


@make(-15, 1, 0.3)
def tell_flak(r, i):
    """A belt being run in, quick and light."""
    d = 0.5
    return tell(d, r, 0.1, (some("belt", d, 1.2, r, (300, 6000)), 0, 0.8), (steel("button", 0.8, 0.03, 0.02), 0.02, 0.5), (steel("button", 0.9, 0.03, 0.02), 0.42, 0.6))


@make(-14, 1, 0.3)
def tell_drones(r, i):
    """Deck clamps off, then little motors."""
    d = 0.6
    return tell(d, r, 0.0, (steel("knock_a", 0.7, 0.04, 0.03), 0, 0.7), (steel("knock_b", 0.75, 0.04, 0.03), 0.12, 0.7), (steel("knock_a", 0.8, 0.04, 0.03), 0.24, 0.7), (motor("servo", d - 0.1, 1.3, r, 0.05), 0.08, 0.7), (some("fan", d, 1.6, r, (200, 5000)) * rising(d), 0, 0.5))


@make(-13, 1, 0.3)
def tell_gravity(r, i):
    """The frame groaning towards something heavy; the pitch sinks."""
    d = 1.3; u = ts(d) / d
    return tell(d, r, 0.0, (steel("groan", 0.45, 0.9, 0.3), 0, 0.7), (stereo(np.sin(6.283 * np.cumsum(120 - 75 * u) / SR)) * rising(d, 0.7), 0, 0.6), (coil(d, r, 0.7, 0.2, 0.8, "em_low") * rising(d, 0.5), 0, 0.7), cut_hz=1700)


@make(-14, 1, 0.3)
def tell_hook(r, i):
    """Chain off a drum."""
    d = 0.6
    return tell(d, r, 0.1, (some("chain_a", d, 1.0, r, (150, 7000)), 0, 0.9), (motor("ratchet", d, 0.6, r, 0.04), 0, 0.4))


@make(-13, 1, 0.3)
def tell_ram(r, i):
    """Engines opened right up behind a shield."""
    d = 0.7
    return tell(d, r, 0.3, (roar(d, r, lambda u: u ** 1.2, lambda u: 0.25 + 0.4 * u), 0, 1.0), (steel("slam", 0.6, 0.05, 0.05), 0, 0.5))


@make(-13.5, 1, 0.3)
def tell_thermal(r, i):
    """A burner catching: it coughs, then roars."""
    d = 0.8
    return tell(d, r, 0.0, (cut(play(src("puff"), 0.7), 0.08, 0.08), 0.02, 0.8), (cut(play(src("puff"), 0.8), 0.08, 0.08), 0.2, 0.8), (some("burn", d, 0.9, r, (60, 2600)) * rising(d, 1.2), 0, 0.9), (some("gas", d, 0.7, r, (400, 5000)) * rising(d), 0, 0.4))


@make(-16, 1, 0.3)
def tell_cloak(r, i):
    """Fans running down to nothing."""
    d = 0.4; n = int(SR * d); u = ts(d)[:n] / d
    return tell(d, r, 0.0, (loop(src("fan"), n, 1.2 - 0.9 * u, r) * (1 - 0.7 * u)[:, None], 0, 0.8), (coil(d, r, 0.8, 0.2, 0.8, "em_low") * (1 - 0.6 * u)[:, None], 0, 0.5), cut_hz=1500)


# ----------------------------------------------------------- energy, attack
@make(-11.5, 2, 0.4)
def ab_arc(r, i):
    """Lightning leaving the hull all round at once."""
    p = (1, 0.94)[i]; d = 1.1
    gate = lowpass((r.random(int(d * 45) + 1) < 0.5).repeat(int(SR / 45) + 1)[:int(SR * d)].astype(float), 500)[:, None]
    x = mix(d + 0.1, (shot("tikka_a", 0.7 * p, 0.03, 0.05, 3), 0, 0.9), (shot("mosin_a", 0.55 * p, 0.04, 0.07, 2, 2), 0.028, 0.5), (some("crackle", d, 0.8 * p, r) * curve(d, 0.002, 0.12, 0.2), 0, 0.85),
            (drive(highpass(some("em_tear", d, 0.9 * p, r), 120), 3) * gate * curve(d, 0.002, 0.1, 0.22), 0, 0.6), (thump(130, 42, 0.45, 0.11), 0, 0.75))
    return hull(x, 0.3, 1.2, 2600, 6)


@make(-11, 1, 0.5)
def ab_emp(r, i):
    """A huge coil emptied in one go; then everything sagging and dead."""
    d = 1.5
    x = mix(d, (steel("slam", 0.55, 0.06, 0.1), 0, 0.5), (shot("arisaka", 0.45, 0.05, 0.1, 2.6, 3, -5), 0, 0.85), (thump(110, 28, 0.9, 0.24), 0, 0.9), (coil(d, r, 1.0, 0.14, 0.45) * curve(d, 0.004, 0.08, 0.3), 0, 0.8),
            (zap("em_ticks", 1.2, 0.35, 0.9, r, 0, 900), 0.1, 0.3), (steel("button", 0.5, 0.05, 0.05), 0.55, 0.12))
    return hull(x, 0.35, 1.5, 1900, 4)


@make(-10.5, 1, 0.4)
def ab_lance(r, i):
    """All of it down one line."""
    d = 1.4
    x = mix(d, (shot("tikka_b", 0.62, 0.05, 0.08, 3.2), 0, 1), (shot("arisaka", 0.48, 0.07, 0.12, 2.4, 3), 0.002, 0.7), (coil(d, r, 1.1, 0.3, 0.6) * curve(d, 0.002, 0.1, 0.16), 0, 0.7), (thump(100, 34, 0.8, 0.2), 0, 0.85),
            (some("crackle", d, 1.1, r) * curve(d, 0.002, 0.05, 0.25), 0.02, 0.35), (cut(play(src("hiss"), 0.7), 0.2, 0.2), 0.4, 0.1), (steel("breech", 0.55, 0.1, 0.06), 0.62, 0.18))
    return hull(x, 0.38, 1.6, 2100, 6)


@make(-9, 1, 0.5)
def ult_lance(r, i):
    """The whole ship is the barrel."""
    d = 2.9
    x = mix(d, (boomer(r, 0.85, d, 0.6), 0, 0.9), (shot("tikka_a", 0.5, 0.08, 0.15, 3.2, 1), 0, 0.85), (coil(d, r, 0.8, 0.16, 0.6) * curve(d, 0.003, 0.6, 0.35), 0, 0.7), (roar(1.6, r, lambda u: (1 - u) ** 0.7, lambda u: 0.7 - 0.5 * u), 0.01, 0.55),
            (steel("groan", 0.45, 0.6, 0.4), 0.5, 0.18), (cut(play(src("hiss"), 0.55), 0.4, 0.4), 1.3, 0.1), (steel("breech", 0.38, 0.15, 0.1), 1.7, 0.2))
    return hull(x, 0.42, 2.2, 1700, 6)


@make(-15.5, 1, 0.6)
def ab_thermal(r, i):
    """Three seconds of a burning beam: a furnace with the door open."""
    d = 3.05; n = int(SR * d)
    x = mix(d, (some("burn", d, 0.8, r, (50, 1200)), 0, 0.6), (some("em_buzz", d, 0.36, r, (60, 1600)), 0, 0.5), (some("crackle", d, 0.85, r, (700, 8000)), 0, 0.4), (some("rumble", d, 1.0, r, (35, 300)), 0, 0.5), (some("gas", d, 0.6, r, (400, 5000)), 0, 0.2))
    x = drive(x, 1.8) * curve(d, 0.05, 2.45, 0.18)
    add(x, shot("mosin_a", 0.55, 0.03, 0.06, 2.2, 2), 0, 0.5)
    return hull(x, 0.2, 0.8, 2300, 4)


@make(-13.5, 2, 0.3)
def ab_ion(r, i):
    p = (1, 0.94)[i]; d = 0.7
    x = mix(d, (shot("m12_a", 0.55 * p, 0.03, 0.05, 2, 3, -5), 0, 0.8), (thump(150, 50, 0.3, 0.08), 0, 0.7), (coil(d, r, 0.9 * p, 0.3, 0.6) * curve(d, 0.003, 0.05, 0.13), 0, 0.7), (drive(zap("em_tear", 0.5, 0.09, 1.0 * p, r), 2), 0.01, 0.4), (some("crackle", d, 1.3, r) * curve(d, 0.002, 0.04, 0.12), 0, 0.3))
    return hull(x, 0.27, 0.8, 2400, 5)


@make(-13, 1, 0.6)
def ab_gravity(r, i):
    """The hum of something very heavy arriving; the frame leans towards it."""
    d = 1.4; n = int(SR * d); u = ts(d)[:n] / d
    pull = stereo(np.sin(6.283 * np.cumsum(62 - 30 * u) / SR) * (0.6 + 0.4 * np.sin(6.283 * np.cumsum(5 + 9 * u) / SR)))
    x = mix(d, (shot("m12_a", 0.4, 0.04, 0.08, 2, 3, -8), 0, 0.6), (pull * curve(d, 0.12, 0.6, 0.25), 0, 0.5), (coil(d, r, 0.55, 0.16, 0.8, "em_low") * curve(d, 0.1, 0.6, 0.25), 0, 0.85), (steel("groan", 0.5, 0.8, 0.3), 0.15, 0.3), (some("rumble", d, 0.6, r, (30, 300)) * curve(d, 0.2, 0.6, 0.25), 0, 0.4))
    return hull(x, 0.3, 1.3, 1500, 3)


@make(-10, 1, 0.5)
def ab_implode(r, i):
    """It draws everything in, and shuts."""
    d = 1.9; pre = 0.2; n = int(SR * pre)
    suck = (some("gas", pre, 0.7, r, (150, 3500)) + some("rumble", pre, 1.2, r, (40, 500))) * ((ts(pre)[:n] / pre) ** 2.2)[:, None]
    return hull(mix(d, (suck, 0, 0.45), (boomer(r, 0.9, d - pre, 0.35), pre, 1), (steel("plate_b", 0.45, 0.1, 0.15), pre, 0.3)), 0.38, 1.6, 1600, 5)


@make(-9.5, 1, 0.6)
def ab_nova(r, i):
    """The reactor let off its chain, and you are inside it."""
    d = 2.7
    x = mix(d, (boomer(r, 0.75, d, 0.7), 0, 1), (roar(2.0, r, lambda u: np.exp(-2.6 * u), lambda u: 0.75 - 0.6 * u), 0.02, 0.65), (coil(d, r, 0.9, 0.12, 0.4) * curve(d, 0.003, 0.15, 0.4), 0, 0.4), (steel("groan", 0.5, 0.7, 0.4), 0.35, 0.18), (steel("debris", 0.65, 0.8, 0.4), 0.25, 0.16))
    return hull(x, 0.42, 2.1, 1700, 5)


@make(-10.5, 1, 0.5)
def ab_seismic(r, i):
    """One blow of a hammer the size of the ship, and it goes on through you."""
    d = 1.7; n = int(SR * d); t = ts(d)[:n]
    roll = some("rumble", d, 0.55, r, (28, 420)) * (0.55 + 0.45 * np.sin(6.283 * np.cumsum(11 * np.exp(-t / 0.9)) / SR))[:, None] * curve(d, 0.01, 0.2, 0.35)
    x = mix(d, (steel("slam", 0.4, 0.1, 0.12), 0, 0.7), (shot("m12_a", 0.38, 0.06, 0.12, 2.4, 3, -5), 0, 0.8), (thump(75, 27, 1.0, 0.3), 0, 1), (roll, 0.01, 0.65), (steel("big_thump", 0.6, 0.15, 0.2), 0, 0.4))
    return hull(x, 0.32, 1.5, 1400, 5)


# ----------------------------------------------------- things that fly off
@make(-12, 2, 0.5)
def ab_rockets(r, i):
    """Eight little ones out of a rack, a ragged run of them."""
    d = 0.9; n = int(SR * d); t = ts(d)[:n]; x = np.zeros((int(SR * 1.6), 2)); at = 0.0
    for k in range(8):
        p = r.uniform(0.9, 1.15); q = (-1) ** k * r.uniform(0.2, 0.6)
        run = loop(src("fly"), n, p * (0.75 + 0.8 * np.exp(-t / 0.16)), r) * (np.minimum(t / 0.01, 1) * np.exp(-np.maximum(t - 0.03, 0) / 0.13))[:, None]
        one = mix(d, (shot("m12_a", 0.75 * p, 0.02, 0.035, 2.4, 2), 0, 0.8), (cut(play(src("rocket"), 1.15 * p), 0.06, 0.1), 0.006, 0.7), (drive(run, 2), 0.008, 0.5), (thump(150, 60, 0.15, 0.035), 0, 0.5))
        add(x, one * np.array([1 - q, 1 + q]), at, r.uniform(0.7, 0.95)); at += r.uniform(0.045, 0.075)
    return hull(drive(x, 1.7), 0.2, 0.9, 2700, 5)


@make(-12.5, 1, 0.5)
def ab_torpedo(r, i):
    """A big slow one: doors, a shove, and a deep motor that takes its time."""
    d = 1.9; n = int(SR * d); t = ts(d)[:n]
    burn = roar(d, r, lambda u: 0.9 * np.exp(-1.8 * u), lambda u: 0.35 - 0.2 * u)
    x = mix(d, (steel("breech", 0.55, 0.08, 0.06), 0, 0.4), (thump(95, 32, 0.6, 0.15), 0.03, 0.9), (shot("m12_a", 0.42, 0.05, 0.08, 2.0, 3, -5), 0.03, 0.8), (cut(play(src("puff"), 0.5), 0.15, 0.12), 0.03, 0.3),
            (away(burn[:n], 0.4, 0.5, 300), 0.12, 0.7), (coil(d, r, 0.5, 0.3, 1) * curve(d, 0.1, 0.2, 0.4), 0.1, 0.3))
    return hull(x, 0.26, 1.2, 1900, 5)


@make(-10, 1, 0.5)
def ab_torp_hit(r, i):
    d = 1.8
    return hull(mix(d, (boomer(r, 1.0, d, 0.4), 0, 1), (some("burn", d, 0.8, r, (60, 2500)) * curve(d, 0.03, 0.15, 0.3), 0.02, 0.4), (steel("sheet", 0.6, 0.08, 0.1), 0.01, 0.25)), 0.3, 1.6, 2100, 6)


@make(-15.5, 1, 0.4)
def ab_drones(r, i):
    """Three clamps let go, three small motors catch and are gone."""
    x = np.zeros((int(SR * 1.3), 2)); d = 0.75; n = int(SR * d); t = ts(d)[:n]
    for k in range(3):
        q = (-0.6, 0.6, 0.0)[k]; p = (1, 1.08, 0.93)[k]
        fly = loop(src("fly"), n, p * (0.85 + 0.5 * np.exp(-t / 0.3)), r) * (np.minimum(t / 0.05, 1) * np.exp(-np.maximum(t - 0.12, 0) / 0.16))[:, None]
        add(x, mix(d, (steel("ar_bolt", 0.65 * p, 0.05, 0.04), 0, 0.8), (steel("breech", 0.9 * p, 0.04, 0.04), 0.004, 0.5), (thump(130, 60, 0.12, 0.03), 0, 0.5), (cut(play(src("puff"), 0.9 * p), 0.05, 0.05), 0.01, 0.35), (fly, 0.05, 0.5)) * np.array([1 - q, 1 + q]), 0.13 * k)
    return hull(x, 0.22, 0.8, 2300, 4)


@make(-16, 1, 0.5)
def ab_wing(r, i):
    """The drone bay: door, rail, two heavier machines spinning up beside you."""
    d = 1.4; n = int(SR * d); u = ts(d)[:n] / d
    spin = loop(src("fan"), n, 0.35 + 0.55 * u ** 0.7, r) * np.minimum(u / 0.4, 1)[:, None]
    x = mix(d, (steel("breech", 0.6, 0.08, 0.06), 0, 0.55), (motor("hydraulic", 0.5, 0.6, r, 0.1), 0.05, 0.35), (motor("roller", 0.45, 0.9, r, 0.1), 0.1, 0.2), (steel("slam", 0.7, 0.05, 0.05), 0.5, 0.4), (steel("ar_bolt", 0.6, 0.06, 0.05), 0.62, 0.5), (spin * curve(d, 0.3, 0.5, 0.3), 0, 0.3), (some("burn", 0.8, 0.8, r, (60, 1500)) * curve(0.8, 0.15, 0.15, 0.18), 0.6, 0.45))
    return hull(x, 0.26, 0.9, 1900, 3)


@make(-9.5, 1, 0.6)
def ab_broadside(r, i):
    """Every turret down one side, rippling from bow to stern."""
    x = np.zeros((int(SR * 2.3), 2)); at = 0.0
    for k in range(7):
        q = 0.7 * (k / 3 - 1); p = r.uniform(0.92, 1.08)
        add(x, mix(1.1, (shot(("arisaka", "m12_a", "mosin_a")[k % 3], 0.48 * p, 0.07, 0.11, 3.0, 2), 0, 1), (shot("daly_a", 0.55 * p, 0.05, 0.09, 2.0, 2, -3), 0.003, 0.5), (thump(92, 36, 0.5, 0.12), 0, 0.7)) * np.array([1 - q, 1 + q]), at, r.uniform(0.8, 1))
        at += r.uniform(0.05, 0.1)
    add(x, steel("plate_b", 0.5, 0.1, 0.15), 0.1, 0.25); add(x, steel("breech", 0.42, 0.1, 0.08), 1.0, 0.25); add(x, steel("breech", 0.46, 0.1, 0.08), 1.12, 0.2)
    return hull(drive(x, 1.8), 0.36, 1.7, 1800, 6)


@make(-15.5, 2)
def ab_mine(r, i):
    """Rolled off a rail, and armed."""
    p = (1, 0.94)[i]
    return hull(mix(0.6, (steel("thunk", 0.7 * p, 0.06, 0.05), 0, 0.7), (steel("breech", 0.75 * p, 0.05, 0.05), 0.003, 0.6), (thump(120, 55, 0.16, 0.04), 0, 0.7), (cut(play(src("puff"), 0.8), 0.04, 0.05), 0.02, 0.2), (steel("button", 1.1 * p, 0.03, 0.03), 0.2, 0.4)), 0.22, 0.6, 2300, 3)


@make(-11, 2, 0.4)
def ab_mine_blast(r, i):
    p = (1.15, 1.05)[i]
    return hull(mix(1.2, (boomer(r, p, 1.2, 0.2), 0, 1), (shot("nova_b", 0.6 * p, 0.05, 0.08, 2.4, 1), 0, 0.5), (steel("sheet", 0.8 * p, 0.06, 0.07), 0.005, 0.25)), 0.28, 1.1, 2300, 6)


@make(-12.5, 1, 0.5)
def ab_flak(r, i):
    """The point guns opening up: a hard, uneven run of small cannon."""
    x = np.zeros((int(SR * 1.1), 2)); at = 0.0
    for k in range(9):
        q = r.uniform(-0.6, 0.6); p = r.uniform(0.95, 1.08)
        add(x, mix(0.5, (shot("sks_" + "abc"[k % 3], 0.62 * p, 0.03, 0.04, 2.8, 2), 0, 1), (thump(125, 55, 0.16, 0.04), 0, 0.55), (steel("ak_bolt", 0.8 * p, 0.02, 0.02), 0.03, 0.2)) * np.array([1 - q, 1 + q]), at, r.uniform(0.75, 1)); at += r.uniform(0.055, 0.085)
    return hull(drive(x, 1.6), 0.26, 0.9, 2300, 6)


@make(-17, 3)
def ab_flak_pop(r, i):
    """A shell going off out there."""
    p = (1, 1.1, 0.9)[i]
    return hull(lowpass(mix(0.5, (shot("nova_b", 0.8 * p, 0.03, 0.05, 2.4, 1), 0, 0.9), (thump(125, 55, 0.18, 0.045), 0, 0.6), (steel("crackle", 1.2 * p, 0.05, 0.05), 0.02, 0.2)), 3200, 1), 0.3, 0.7, 2000, 3)


# -------------------------------------------------- shields, moving, tricks
@make(-14.5, 1, 0.5)
def ab_shield(r, i):
    """Both banks into the field at once: it takes the load and firms up."""
    d = 1.2; n = int(SR * d); t = ts(d)[:n]
    skin = sum(np.sin(6.283 * np.cumsum(f * (1 - 0.3 * np.exp(-t / 0.12))) / SR + k) * 0.7 ** k for k, f in enumerate((74, 111, 149, 223)))
    x = mix(d, (steel("breech", 0.65, 0.06, 0.05), 0, 0.5), (thump(110, 50, 0.35, 0.09), 0, 0.7), (stereo(skin) * curve(d, 0.08, 0.25, 0.25), 0, 0.45), (coil(d, r, 0.4, 0.62, 0.5) * curve(d, 0.1, 0.25, 0.22), 0, 0.75), (zap("em_ticks", 0.9, 0.3, 0.9, r, 0, 900), 0.05, 0.25))
    return hull(x, 0.26, 1.0, 2200, 3)


@make(-13, 1, 0.4)
def ab_ram(r, i):
    """Shields forward, everything open."""
    d = 1.1
    x = mix(d, (steel("slam", 0.6, 0.05, 0.06), 0, 0.5), (thump(95, 38, 0.6, 0.16), 0, 0.8), (roar(0.95, r, lambda u: np.minimum(u / 0.06, 1) * (1 - u) ** 0.6, lambda u: 0.55 - 0.25 * u), 0, 0.85), (coil(d, r, 0.4, 0.65, 0.6) * curve(d, 0.12, 0.35, 0.18), 0, 0.4))
    return hull(x, 0.25, 0.9, 2100, 5)


@make(-10.5, 2, 0.4)
def ab_ram_hit(r, i):
    """Your bow into somebody's side."""
    p = (1, 0.93)[i]
    x = mix(1.4, (steel("plate_b", 0.42 * p, 0.12, 0.15), 0, 0.8), (steel("slam", 0.45 * p, 0.1, 0.12), 0.004, 0.7), (steel("sheet", 0.5 * p, 0.12, 0.12), 0.02, 0.5), (shot("m12_a", 0.4 * p, 0.05, 0.08, 2.4, 3, -4), 0, 0.6), (thump(85, 32, 0.6, 0.16), 0, 0.85), (steel("groan", 0.65 * p, 0.4, 0.2), 0.08, 0.4), (steel("debris", 0.75 * p, 0.4, 0.25), 0.12, 0.25))
    return hull(x, 0.38, 1.2, 1700, 6)


@make(-14.5, 2, 0.3)
def ab_dash(r, i):
    """Every side jet at once: kicked sideways."""
    p = (1, 0.95)[i]; d = 0.6
    x = mix(d, (thump(120, 45, 0.3, 0.07), 0, 0.8), (shot("m12_a", 0.55 * p, 0.03, 0.05, 2.2, 3, -5), 0, 0.6), (some("gas", d, 0.75 * p, r, (180, 7000)) * curve(d, 0.006, 0.09, 0.08), 0, 0.7), (roar(0.4, r, lambda u: (1 - u) ** 1.5, lambda u: 0.75 - 0.3 * u), 0, 0.6), (steel("ar_bolt", 0.6 * p, 0.04, 0.03), 0.27, 0.14))
    return hull(x, 0.2, 0.6, 2500, 5)


@make(-14, 1, 0.5)
def ab_overdrive(r, i):
    """Governors off: relays slam over, the feed motors run up hard."""
    d = 1.1; n = int(SR * d); u = ts(d)[:n] / d
    run = loop(src("gear"), n, 0.45 + 0.9 * np.minimum(u / 0.7, 1) ** 1.3, r)
    x = mix(d, (steel("breech", 0.7, 0.05, 0.05), 0, 0.6), (steel("ar_bolt", 0.6, 0.05, 0.05), 0.07, 0.5), (steel("breech", 0.8, 0.05, 0.05), 0.14, 0.5), (thump(105, 48, 0.3, 0.08), 0, 0.6), (drive(run, 2) * curve(d, 0.25, 0.35, 0.18), 0.02, 0.5), (coil(d, r, 0.28, 0.7, 1.2) * curve(d, 0.3, 0.35, 0.16), 0, 0.5), (some("burn", d, 0.9, r, (60, 900)) * curve(d, 0.4, 0.2, 0.18), 0, 0.4))
    return hull(x, 0.22, 0.8, 2200, 4)


@make(-18, 1, 0.5)
def ab_cloak(r, i):
    """The ship going quiet round you: fans run down, vents shut, nothing."""
    d = 1.3; n = int(SR * d); u = ts(d)[:n] / d
    down = loop(src("fan"), n, 0.95 * (1 - u) ** 0.8 + 0.12, r) * ((1 - u) ** 1.2)[:, None]
    x = mix(d, (steel("button", 0.6, 0.05, 0.05), 0, 0.35), (down, 0, 0.5), (coil(d, r, 0.6, 0.12, 0.7, "em_low") * curve(d, 0.1, 0.2, 0.3), 0, 0.5), (steel("breech", 0.8, 0.05, 0.04), 0.42, 0.3), (steel("thunk", 0.7, 0.05, 0.05), 0.6, 0.45), (thump(80, 38, 0.4, 0.1), 0.6, 0.6))
    return hull(x, 0.26, 1.0, 1300, 0)


@make(-17, 1, 0.4)
def ab_decoy(r, i):
    """A projector pod kicked out, flickering on."""
    d = 0.95
    gate = lowpass((r.random(int(d * 30) + 1) < 0.35 + 0.65 * np.arange(int(d * 30) + 1) / (d * 30)).repeat(int(SR / 30) + 1)[:int(SR * d)].astype(float), 400)[:, None]
    x = mix(d, (steel("ar_bolt", 0.7, 0.05, 0.04), 0, 0.7), (thump(130, 60, 0.14, 0.035), 0, 0.6), (cut(play(src("puff"), 0.8), 0.06, 0.06), 0.01, 0.4), (some("em_buzz", d, 0.6, r, (90, 2500)) * gate * curve(d, 0.05, 0.4, 0.15), 0.1, 0.5), (some("em_ticks", d, 0.8, r, (1500, 8000)) * gate * curve(d, 0.05, 0.4, 0.15), 0.1, 0.2))
    return hull(x, 0.22, 0.7, 2500, 3)


@make(-13.5, 1, 0.5)
def ab_hook(r, i):
    """It bites, the line goes tight, the frame takes the strain."""
    d = 1.2
    x = mix(d, (shot("m12_a", 0.5, 0.03, 0.05, 2, 3, -6), 0, 0.6), (thump(115, 42, 0.4, 0.1), 0, 0.7), (steel("plate_a", 0.6, 0.06, 0.08), 0.13, 0.7), (steel("breech", 0.55, 0.06, 0.05), 0.15, 0.4), (steel("groan", 0.75, 0.45, 0.2), 0.18, 0.5), (coil(d, r, 0.5, 0.25, 0.8, "em_low") * curve(d, 0.08, 0.5, 0.2), 0.02, 0.6), (motor("ratchet", 0.55, 0.45, r, 0.1), 0.25, 0.2))
    return hull(x, 0.28, 0.9, 1900, 4)


@make(-18.5, 1, 0.4)
def ab_repair(r, i):
    """Drones out on the skin: feet, then a welder striking up."""
    d = 1.25; weld = lambda q: mix(q, (some("em_buzz", q, 0.5, r, (90, 2600)), 0, 0.7), (some("crackle", q, 1.2, r, (900, 9000)), 0, 0.6)) * curve(q, 0.01, q * 0.5, 0.06)
    x = mix(d, (steel("knock_a", 0.7, 0.03, 0.03), 0, 0.5), (steel("knock_b", 0.75, 0.03, 0.03), 0.09, 0.45), (steel("knock_a", 0.8, 0.03, 0.03), 0.17, 0.4), (motor("servo", 0.25, 0.6, r, 0.05), 0.12, 0.12), (weld(0.38), 0.34, 0.6), (weld(0.26), 0.84, 0.55))
    return hull(x, 0.26, 0.7, 2300, 2)


# ----------------------------------------------- what the ship tells you
@make(-20)
def ab_paint(r, i):
    """The mark goes on: two relays and a tick of carrier."""
    return hull(mix(0.45, (steel("button", 1.4, 0.03, 0.02), 0, 0.8), (steel("button", 1.7, 0.03, 0.02), 0.075, 0.8), (steel("hammer", 0.7, 0.03, 0.02), 0.075, 0.3), (zap("em_ticks", 0.3, 0.06, 1.0, r, 0, 900), 0.09, 0.4), (thump(140, 80, 0.08, 0.02), 0.075, 0.4)), 0.12, 0.4, 3200, 0)


@make(-21)
def ab_ready(r, i):
    """A breaker closing: it is there again."""
    return hull(mix(0.4, (steel("ar_bolt", 0.8, 0.05, 0.04), 0, 0.6), (steel("button", 0.85, 0.05, 0.04), 0.05, 0.7), (thump(120, 70, 0.12, 0.03), 0.05, 0.5)), 0.16, 0.4, 2600, 0)


@make(-19)
def ab_deny(r, i):
    """A dead switch: dull, twice."""
    k = mix(0.12, (lowpass(steel("thunk", 0.8, 0.03, 0.03), 1500), 0, 0.8), (steel("button", 0.6, 0.02, 0.02), 0, 0.5))
    return hull(mix(0.32, (k, 0, 0.9), (k, 0.085, 0.7)), 0.12, 0.3, 1500, 0)


@make(-15.5)
def ab_multi(r, i):
    """One shot, several hulls: a run of hits going away."""
    x = np.zeros((int(SR * 0.9), 2)); at = 0
    for k in range(4):
        add(x, mix(0.5, (steel(("plate_a", "plate_c", "plate_b", "plate_a")[k], 0.85 - 0.06 * k, 0.05, 0.08), 0, 0.8), (thump(120, 52, 0.18, 0.045), 0, 0.6)), at, 0.9 ** k); at += 0.075 + 0.012 * k
    return hull(x, 0.3, 0.8, 2100, 3)


@make(-15.5, 1, 0.4)
def ab_combo(r, i):
    """The chain closes: three breakers over, the bank full."""
    x = mix(0.95, *[(steel("breech", 0.75 + 0.12 * k, 0.05, 0.05), 0.085 * k, 0.6 + 0.12 * k) for k in range(3)], (thump(105, 52, 0.4, 0.11), 0.17, 0.8), (coil(0.7, r, 0.35, 0.6, 0.6) * curve(0.7, 0.1, 0.15, 0.13), 0.1, 0.45), (steel("slam", 0.8, 0.05, 0.06), 0.17, 0.4))
    return hull(x, 0.25, 0.8, 2300, 4)


@make(-14, 1, 0.5)
def ult_ready(r, i):
    """The big one is loaded: heavy bolts home along the spine, the bank humming."""
    d = 1.6
    x = mix(d, (steel("breech", 0.45, 0.1, 0.08), 0, 0.6), (steel("plate_b", 0.55, 0.06, 0.1), 0.02, 0.5), (steel("breech", 0.42, 0.1, 0.08), 0.26, 0.7), (steel("slam", 0.5, 0.08, 0.1), 0.52, 0.8), (thump(85, 38, 0.6, 0.17), 0.52, 0.9), (coil(1.0, r, 0.28, 0.4, 0.8) * curve(1.0, 0.25, 0.25, 0.2), 0.5, 0.6))
    return hull(x, 0.32, 1.3, 1700, 3)


if __name__ == "__main__":
    want = sys.argv[2:]
    for n, f in OUT.items():
        if want and not any(w in n for w in want):
            continue
        x = f()
        save(os.path.join(sys.argv[1], n + ".wav"), x)
        print("%-22s %5.2f s" % (n, len(x) / SR), flush=True)
