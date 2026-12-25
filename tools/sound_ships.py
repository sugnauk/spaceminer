#!/usr/bin/env python3
"""Ship sounds of the sound revamp: six kinds of drive (three seamless loops
each: idle, thrust, boost, plus start-up, boost kick and shut-down), layers
every ship shares, and the noises of a ship's moving parts.

    python3 tools/sound_ships.py OUT_DIR [name ...]

A drive's size is not baked in: a bigger hull plays the same loops lower and
slower to answer, with more of the shared `mass` layer under them.
"""
import sys
from sound_kit import *

DRIVES = ["turbine", "ion", "torch", "freight", "grav", "ghost"]
OUT = {}


def make(fn):
    OUT[fn.__name__] = fn
    return fn


# ------------------------------------------------------------------- engines
def turbine(stage):
    """WarTech, police, raiders: a fighter jet. Two spools whine against each
    other over a tearing roar."""
    L = Loop(4.0, 11 + stage)
    if stage == 0:
        x = L.noise(hump(150, 1.2, 1.1)) * 0.5 * (1 + L.wobble(3, 9, 0.18))[:, None]
        x += L.tone(58, [1, .5, .35, .2, .12], 0.6) * 0.35
        x += L.tone(1240, [1, .25, .1], 5, (0.2, 1.0), 0.5) * 0.10
        x += L.tone(1873, [1, .2], 6, (0.2, 1.0), 0.7) * 0.06
        x += L.noise(bell(3800, 0.7)) * 0.05
        return x
    if stage == 1:
        x = L.crackle(L.noise(hump(210, 1.0, 0.95)) * (1 + L.wobble(5, 17, 0.22))[:, None], 0.45)
        x += L.tone(74, [1, .7, .5, .4, .25, .2], 1.2, (0.5, 4)) * 0.5
        x += L.tone(1660, [1, .35, .15], 8, (0.3, 1.5), 0.5) * 0.17
        x += L.tone(2490, [1, .2], 9, (0.3, 1.5), 0.8) * 0.09
        x += L.noise(bell(2600, 0.6)) * 0.14
        return drive(x, 1.6)
    x = L.crackle(L.noise(hump(95, 1.0, 0.75)) * (1 + L.wobble(9, 31, 0.35))[:, None], 0.95, 500)
    x += L.tone(47, [1, .8, .7, .4, .3], 2.0, (2, 9)) * 0.7
    x += L.noise(bell(900, 0.8)) * 0.35 * (1 + L.wobble(20, 45, 0.5))[:, None]
    return drive(x, 2.4)


def ion(stage):
    """Helix: electricity made to sing. Clean stacked tones, a glassy edge and
    almost no roar."""
    L = Loop(4.0, 21 + stage)
    if stage == 0:
        x = L.tone(82.5, [1, .5, .5, .2, .22, .08, .1], 0.3) * 0.5
        x += L.tone(83.25, [.6, .4, .4, .2, .15], 0.3, spread=1) * 0.35
        x += L.tone(330, [1, .5, .3, .2, .1], 1.2, (0.2, 1.0), 1.0) * 0.16
        x += L.tone(990, [1, .3, .12], 2, (0.2, 0.8), 0.9) * 0.09 * (1 + L.wobble(0.25, 1, 0.6))[:, None]
        x += L.noise(bell(5200, 0.5)) * 0.035
        return x
    if stage == 1:
        x = np.zeros((L.n, 2))
        saws = [1 / k ** 0.8 for k in range(1, 28)]
        for f, g in ((110, 1), (110.5, .8), (109.25, .8), (165, .55), (165.75, .45), (220.75, .4)):
            x += L.tone(f, saws, 0.8, (0.2, 1.2), 1.0) * 0.22 * g
        x = L.eq(x, lambda f: (f / (f + 260)) / (1 + (f / 1700) ** 2) + 0.5 * bell(2300, 0.25)(f))
        x += L.tone(55, [1, .4, .3], 0.3) * 0.3
        x += L.moving([700, 1100, 1700, 2600, 4000, 6200, 9000], lambda f: (900 / f) ** 0.4, 0.4, 2, 0.8) * 0.10
        x += L.tone(1320, [1, .4, .2], 3, (0.3, 1.1), 0.9) * 0.06
        return drive(x, 1.3)
    x = L.moving([300, 520, 900, 1500, 2500, 4200, 7000], lambda f: (500 / f) ** 0.5, 1.5, 6, 0.85) * 0.5
    for f, g in ((440, 1), (661, .7), (881.5, .5), (1322, .3)):
        x += L.tone(f, [1, .35, .15, .08], 4, (0.5, 3), 1.0) * 0.33 * g
    x += L.tone(55, [1, .8, .6, .4, .3, .2], 1.0, (1, 6)) * 0.6
    x += L.noise(hump(130, 1, 1.2)) * 0.45
    return drive(x, 1.7)


def torch(stage):
    """Optimus: a furnace with a hole in it. Burning gas shaking a thick iron
    bell."""
    L = Loop(4.0, 31 + stage)

    def bellhouse(x, g):
        return x + sum(L.eq(x, bell(f, 0.05)) * a for f, a in ((131, 1), (212, .8), (347, .7), (518, .45), (790, .3))) * g
    if stage == 0:
        x = L.noise(hump(75, 1.4, 1.25)) * (1 + L.wobble(1.5, 7, 0.35))[:, None]
        x = bellhouse(x, 1.6) * 0.6
        x += L.tone(41, [1, .8, .5, .4, .25, .2, .1], 0.8, (0.5, 3)) * 0.35
        return drive(x, 1.4)
    if stage == 1:
        x = L.noise(hump(105, 1.2, 1.05)) * (1 + L.wobble(4, 14, 0.42))[:, None]
        x = bellhouse(x, 1.8)
        x += L.tone(46, [1, .9, .8, .6, .4, .35, .25, .2], 1.6, (1, 6)) * 0.55
        x += L.noise(bell(1100, 1.1)) * 0.3 * (1 + L.wobble(7, 22, 0.7))[:, None]
        return drive(x, 2.2)
    x = L.crackle(L.noise(hump(80, 1.1, 0.85)) * (1 + L.wobble(6, 19, 0.5))[:, None], 0.8, 380)
    x = bellhouse(x, 1.4)
    x += L.tone(38, [1, 1, .9, .7, .5, .4, .3], 2.5, (2, 8)) * 0.7
    x += L.noise(bell(1500, 1.0)) * 0.3 * (1 + L.wobble(10, 30, 0.8))[:, None]
    return drive(x, 3.0)


def freight(stage):
    """Atlas and Tidewright: a drive that fires in beats, like a ship's diesel,
    with a turbo whistling over it."""
    L = Loop(4.0, 41 + stage)
    rate = (7, 12, 17)[stage]

    def beat(i):
        strong = (1.0, 0.62, 0.8, 0.55)[i % 4]
        d = 0.16
        x = stereo(sweep(glide(120 + 20 * stage, 48, d, 6)) * decay(d, 0.045, 0.003)) * 1.0
        x += paint(d, lambda t, f: hump(190 + 60 * stage, 1, 1.1)(f) * np.exp(-t / 0.03), L.r) * 4.0
        x += metal(d, 310, L.r, 7, 0.03) * 0.13
        return x * strong
    x = L.pulses(rate, beat, 0.08)
    x /= np.abs(x).max()
    x *= (1.0, 0.95, 0.8)[stage]
    x += L.tone(rate * 4, [1, .7, .5, .35, .3, .2], 0.4) * (0.12, 0.16, 0.2)[stage]
    x += L.noise(hump(140, 1.2, 1.1)) * (0.07, 0.18, 0.3)[stage]
    x += L.noise(bell(620, 0.9)) * (0.03, 0.09, 0.14)[stage]
    x += L.tone((760, 1180, 1520)[stage], [1, .3, .1], 7, (0.2, 1.4), 0.4) * (0.02, 0.045, 0.07)[stage]
    x += L.noise(bell(2800, 0.8)) * (0.012, 0.03, 0.07)[stage]
    return drive(x, (1.5, 1.9, 2.6)[stage])


def grav(stage):
    """Corvane and Halcyon: no flame to hear, just very large quiet power. A
    choir of low tones that turns slowly round you."""
    L = Loop(6.0, 51 + stage)
    x = np.zeros((L.n, 2))
    chord = ((55, 82.5, 110), (55, 82.5, 110, 164.8, 220), (55, 110, 164.8, 220, 329.6, 440))[stage]
    for i, f in enumerate(chord):
        for o in (0.0, 0.34, -0.5):
            v = L.tone(f + o, [1, .45, .25, .12, .06], 0.5, (0.1, 0.6))
            pan = 0.5 + 0.45 * np.sin(2 * np.pi * L.hz(0.17 + 0.17 * (i % 3)) * L.t + i * 1.7 + o * 5)
            x += v * np.stack([np.sqrt(1 - pan), np.sqrt(pan)], 1) * (0.42 / (1 + i * 0.35))
    throb = 0.5 + 0.5 * np.sin(2 * np.pi * L.hz((1.5, 2.67, 5.33)[stage]) * L.t)
    x *= (1 - (0.25, 0.3, 0.35)[stage] * throb)[:, None]
    # a voice in it: the formants of a held "oo", opening to "ah" on boost
    voice = L.tone(110, [1 / k for k in range(1, 30)], 2, (0.3, 2), 0.8)
    fm = ((320, 0.18), (760, 0.15)) if stage < 2 else ((640, 0.2), (1120, 0.16), (2500, 0.15))
    x += L.eq(voice, lambda f: sum(bell(c, w)(f) for c, w in fm)) * (0.45, 0.95, 1.2)[stage]
    x += L.moving([400, 700, 1200, 2000, 3400, 5600], lambda f: (500 / f) ** 0.6, 0.2, 0.9, 0.9) * (0.07, 0.2, 0.4)[stage]
    x += L.noise(hump(70, 1, 1.5)) * (0.06, 0.16, 0.4)[stage]
    return drive(x, (1.0, 1.3, 1.8)[stage])


def ghost(stage):
    """Umbra: what is left when the noise has been taken out. Breath behind a
    closed door and a slow heartbeat you feel more than hear."""
    L = Loop(6.0, 61 + stage)
    x = L.moving([110, 180, 290, 460, 740, 1180, 1900], lambda f: (180 / f) ** (1.0, 0.6, 0.35)[stage], 0.15 + 0.3 * stage, 0.8 + 1.5 * stage, 0.92) * (0.34, 0.6, 0.8)[stage]
    sub = L.tone(43, [1, .7, .5, .25, .12], 0.4, (0.1, 0.7))
    throb = 0.5 + 0.5 * np.sin(2 * np.pi * L.hz((0.67, 1.33, 2.67)[stage]) * L.t)
    x += sub * (0.35 + 0.65 * throb ** 2)[:, None] * (0.5, 0.65, 0.8)[stage]
    x += L.tone(172, [1, .3], 3, (0.1, 0.5), 1.0) * (0.05, 0.10, 0.16)[stage]
    if stage == 2:
        x += L.noise(hump(120, 1, 1.0)) * 0.35
    return drive(x, (1.0, 1.2, 1.5)[stage])


# db under a full boost, so that the stages add up when the game mixes them
STAGE_DB = {"idle": -25.0, "thrust": -18.5, "boost": -15.0}
for _d in DRIVES:
    for _i, _s in enumerate(STAGE_DB):
        def _f(d=_d, i=_i, s=_s):
            return level(globals()[d](i), STAGE_DB[s], 10.0)
        OUT["eng_%s_%s" % (_d, _s)] = _f


@make
def eng_mass():
    """Under every big ship: tons of hull, shaking slowly."""
    L = Loop(6.0, 71)
    x = L.noise(hump(48, 1.5, 1.7)) * (1 + L.wobble(0.5, 3, 0.4))[:, None]
    x += L.tone(33, [1, .9, .7, .45, .3, .2, .12], 1.2, (0.3, 2)) * 0.7
    x += sum(L.eq(x, bell(f, 0.03)) for f in (96, 143, 229)) * 1.2
    return level(drive(x, 2.0), -21.0, 10.0)


@make
def eng_rush():
    """Speed itself: dust and thin gas going past the hull. Follows how fast
    you go, not the throttle, so coasting has a sound."""
    L = Loop(6.0, 72)
    x = L.moving([250, 420, 700, 1150, 1900, 3100, 5200], lambda f: (400 / f) ** 0.75, 0.3, 2.4, 0.9)
    return level(x, -24.0, 10.0)


# start-up, kick and shut-down: the same drive, played by a hand on a lever
def _loop(name):
    if name not in _cache:
        _cache[name] = OUT[name]()
    return _cache[name]
_cache = {}


def _bend(x, rate):
    """Play loop x at a changing speed (rate per sample)."""
    p = np.cumsum(rate) % len(x)
    i = p.astype(int)
    k = (p - i)[:, None]
    return x[i] * (1 - k) + x[(i + 1) % len(x)] * k


START = {   # seconds, first bang, chirp of the spool from/to
    "turbine": (2.6, 210, (180, 1240)), "ion": (2.2, 700, (220, 990)), "torch": (2.8, 95, (60, 160)),
    "freight": (2.9, 120, (140, 760)), "grav": (3.0, 330, (55, 220)), "ghost": (2.4, 80, (60, 172))}


def start(d):
    r = np.random.default_rng(80 + DRIVES.index(d))
    dur, f, (a, b) = START[d]
    t = ts(dur)
    u = t / dur
    idle, thrust = _loop("eng_%s_idle" % d), _loop("eng_%s_thrust" % d)
    x = np.zeros((len(t), 2))
    # relays close, the pump comes up, it lights, and it settles into its idle
    quiet = 0.35 if d in ("ghost", "grav") else 1.0
    for k, at in enumerate((0.0, 0.09, 0.21)):
        add(x, metal(0.12, 900 + 500 * k, r, 8, 0.02), at, 0.16 * quiet)
    climb = a + (b - a) * np.clip(u / 0.7, 0, 1) ** 1.6
    x += stereo(sweep(climb) + 0.4 * sweep(climb * 2.01) + 0.2 * sweep(climb * 2.99)) * (np.sin(np.pi * np.clip(u, 0, 1)) ** 1.2)[:, None] * 0.05
    lit = 0.42
    k = np.clip((u - lit) / 0.5, 0, 1)
    x += _bend(idle, 0.45 + 0.55 * np.clip(u / 0.8, 0, 1) ** 0.7) * (np.clip(u / 0.6, 0, 1) ** 2)[:, None]
    swell = np.where(u > lit, np.exp(-(u - lit) * 5), 0) * np.clip((u - lit) / 0.02, 0, 1)
    x += _bend(thrust, 0.6 + 0.35 * np.exp(-k * 3)) * swell[:, None] * 0.75
    bang = blast(0.9, r, 48, 240, 0.25 * quiet, 0.16)
    add(x, bang / np.abs(bang).max(), lit * dur, 0.42 * quiet)
    return level(fades(x, 0.002, 0.25), -17.5)


def kick(d):
    """The shove when you hit boost: a suck of air, a slam, a flame that tears
    open."""
    r = np.random.default_rng(90 + DRIVES.index(d))
    dur, at = 1.5, 0.07
    boost = _loop("eng_%s_boost" % d)
    t = ts(dur)
    s = np.clip(t - at, 0, None)
    soft = d in ("ghost", "grav", "ion")
    x = _bend(boost, 1.0 + 0.7 * np.exp(-s / 0.12)) * (np.where(t > at, np.exp(-s / 0.4), 0))[:, None] * 1.1
    x += paint(dur, lambda t, f: (t < at) * (t / at) ** 2 * bell(2500, 1.2)(f), r) * 0.6
    wh = paint(dur, lambda t, f: bell(1, 0.9)(f / (320 + 3000 * np.exp(-np.maximum(t - at, 0) / 0.13))) * (t > at) * np.exp(-np.maximum(t - at, 0) / 0.28), r, 1.0)
    x += wh / np.abs(wh).max() * (0.55 if soft else 0.4)
    bang = blast(1.1, r, 40, 200, 0.1 if soft else 0.5, 0.2)
    add(x, bang / np.abs(bang).max(), at, 0.4 if soft else 0.8)
    if d in ("ion", "grav"):
        up = sweep(glide(220, 880, dur, 5)) + 0.6 * sweep(glide(331, 1322, dur, 5)) + 0.3 * sweep(glide(441, 1764, dur, 5))
        x += stereo(up * np.where(t > at, np.exp(-s / 0.35), 0)) * 0.12
    return level(drive(fades(x, 0.004, 0.3), 1.6), -13.5)


def stop(d):
    r = np.random.default_rng(100 + DRIVES.index(d))
    dur = 2.2
    u = ts(dur) / dur
    idle = _loop("eng_%s_idle" % d)
    x = _bend(idle, 1.0 - 0.75 * u ** 0.7) * ((1 - u) ** 1.4)[:, None]
    hiss = paint(dur, lambda t, f: bell(3200, 0.8)(f) * np.exp(-t / 0.35) * (t > 0.05), r)
    x += hiss / np.abs(hiss).max() * (0.02 if d in ("ghost", "grav") else 0.07)
    # metal cooling: it ticks
    for k in range(5):
        add(x, metal(0.1, r.uniform(1500, 2600), r, 6, 0.018), 0.9 + k * r.uniform(0.16, 0.25), 0.05 * 0.8 ** k)
    return level(fades(x, 0.002, 0.3), -20.0)


for _d in DRIVES:
    for _n, _g in (("start", start), ("kick", kick), ("stop", stop)):
        OUT["eng_%s_%s" % (_d, _n)] = lambda d=_d, g=_g: g(d)


@make
def rcs():
    """A steering jet: one dry puff of cold gas."""
    r = np.random.default_rng(111)
    x = paint(0.3, lambda t, f: (bell(2400, 1.0)(f) + 0.7 * bell(600, 0.7)(f)) * np.minimum(t / 0.006, 1) * np.exp(-t / 0.055), r, 1.0)
    x /= np.abs(x).max()
    add(x, metal(0.05, 1700, r, 5, 0.008), 0, 0.25)
    return level(fades(x, 0.001, 0.05), -23.0)


# -------------------------------------------------------------- moving parts
# three ways of building a machine, by maker
#   heavy  Optimus, Atlas, Tidewright: oil, chains and thick steel
#   sharp  WarTech, Helix, police: electric motors, quick latches
#   soft   Umbra, Corvane, Halcyon: magnets, felt and air
KITS = ("heavy", "sharp", "soft")


def motor(d, f0, f1, r, kit):
    """A motor under load: speeds up, runs, is braked."""
    u = ts(d) / d
    run = np.clip(u / 0.18, 0, 1) ** 0.6 * np.clip((1 - u) / 0.12, 0, 1) ** 0.5
    f = f0 + (f1 - f0) * run + 6 * np.sin(2 * np.pi * 5.5 * ts(d))
    if kit == "heavy":
        x = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * 0.5 + signal.sawtooth(2 * np.pi * np.cumsum(f * 1.507) / SR) * 0.3
        x *= 1 + 0.5 * np.sin(2 * np.pi * np.cumsum(f / 9) / SR)
        x = lowpass(x, 1300)
        oil = paint(d, lambda t, w: bell(750, 0.9)(w) + 0.35 * bell(2600, 0.6)(w), r)
        x = stereo(x) + oil / oil.std() * 0.22
    elif kit == "sharp":
        x = sweep(f * 5) + 0.5 * sweep(f * 10.02) + 0.35 * signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) + 0.2 * sweep(f * 17.1)
        x = stereo(x * 0.5)
        n = paint(d, lambda t, w: bell(4200, 0.7)(w), r)
        x += n / n.std() * 0.07
    else:
        x = stereo(sweep(f) + 0.4 * sweep(f * 2.0) + 0.15 * sweep(f * 3.01)) * 0.35
        n = paint(d, lambda t, w: bell(1, 0.8)(w / (500 + 700 * np.sin(np.pi * np.clip(t / d, 0, 1)))), r, 1.0)
        x += n / n.std() * 0.2
    return x * run[:, None]


def thud(kit, r, k=1.0):
    """A part arriving where it belongs."""
    if kit == "heavy":
        x = metal(1.1, 88 / k, r, 18, 0.32, 0.84) * 0.7
        x += stereo(sweep(glide(150, 42, 1.1, 14)) * decay(1.1, 0.09)) * 1.1
        g = paint(1.1, lambda t, f: hump(300, 1, 1)(f) * np.exp(-t / 0.05), r)
        return x + g / np.abs(g).max() * 0.7
    if kit == "sharp":
        x = metal(0.5, 240 / k, r, 16, 0.09, 0.88) * 0.8
        x += stereo(sweep(glide(260, 75, 0.5, 14)) * decay(0.5, 0.04)) * 0.9
        add(x, metal(0.2, 1900, r, 9, 0.02), 0.045, 0.45)
        return x
    x = stereo(sweep(glide(130, 50, 0.6, 10)) * decay(0.6, 0.08, 0.004))
    g = paint(0.6, lambda t, f: bell(420, 0.9)(f) * np.exp(-t / 0.06), r)
    x += g / np.abs(g).max() * 0.5
    return x + metal(0.6, 520, r, 6, 0.12, 0.6) * 0.06


def puff(d, r, f=2600, tau=0.18):
    x = paint(d, lambda t, w: (bell(f, 0.9)(w) + 0.4 * bell(f * 0.3, 0.6)(w)) * np.minimum(t / 0.008, 1) * np.exp(-t / tau), r, 1.0)
    return x / np.abs(x).max()


SPEED = {"heavy": 1.0, "sharp": 0.62, "soft": 0.85}
PITCH = {"heavy": (45, 92), "sharp": (90, 210), "soft": (110, 172)}


def _bay(x, r, kit):
    return level(fades(room(x, r, 1.3 if kit == "heavy" else 0.8, 0.022, 2600, 0.22), 0.002, 0.3), {"heavy": -16.5, "sharp": -17.5, "soft": -20.5}[kit])


def gear(kit):
    """Landing gear: doors unlock, legs run out, feet lock."""
    r = np.random.default_rng(120 + KITS.index(kit))
    k = SPEED[kit]
    x = np.zeros((int(SR * (2.4 * k + 1.1)), 2))
    add(x, thud("sharp" if kit != "soft" else "soft", r, 0.8), 0, 0.4)
    if kit != "soft":
        add(x, puff(0.6, r), 0.05, 0.22)
    add(x, motor(1.9 * k, *PITCH[kit], r, kit), 0.22 * k, 0.34)
    for i, g in enumerate((0.7, 1.0)):           # front legs, then the back
        add(x, thud(kit, r, 1.0 + 0.1 * i), (1.95 + 0.28 * i) * k, g)
    return _bay(x, r, kit)


def ramp(kit):
    """The way in: the seal lets go, the ramp comes down, it meets the deck."""
    r = np.random.default_rng(130 + KITS.index(kit))
    k = SPEED[kit]
    x = np.zeros((int(SR * (2.9 * k + 1.2)), 2))
    add(x, puff(1.1, r, 1900 if kit == "heavy" else 3000, 0.3), 0, 0.5 if kit != "soft" else 0.25)
    add(x, thud("sharp", r, 1.3), 0.03, 0.3 if kit != "soft" else 0.06)
    a, b = PITCH[kit]
    add(x, motor(2.4 * k, b * 0.95, b * 0.72, r, kit), 0.35 * k, 0.34)
    add(x, thud(kit, r, 1.25), 2.75 * k, 1.1)
    if kit == "heavy":                           # it bounces, once
        add(x, thud("sharp", r, 1.6), 2.75 * k + 0.17, 0.25)
    return _bay(x, r, kit)


def wings(kit):
    """Wings swinging out for flight, and locking."""
    r = np.random.default_rng(140 + KITS.index(kit))
    k = SPEED[kit]
    x = np.zeros((int(SR * (1.8 * k + 1.0)), 2))
    add(x, thud("sharp" if kit != "soft" else "soft", r, 0.7), 0, 0.35)
    a, b = PITCH[kit]
    add(x, motor(1.5 * k, a, b * 1.5, r, kit), 0.06, 0.32)
    sw = paint(1.6 * k, lambda t, f: bell(1, 0.8)(f / (250 + 900 * np.sin(np.pi * np.clip(t / (1.6 * k), 0, 1)) ** 2)) * np.sin(np.pi * np.clip(t / (1.6 * k), 0, 1)) ** 2, r, 1.0)
    add(x, sw / np.abs(sw).max(), 0.05, 0.4)
    add(x, thud(kit, r, 0.85), 1.52 * k, 0.9)
    add(x, thud("sharp" if kit != "soft" else "soft", r, 0.55), 1.52 * k + 0.11, 0.4)
    return _bay(x, r, kit)


for _k in KITS:
    for _n, _g in (("gear", gear), ("ramp", ramp), ("wings", wings)):
        OUT["part_%s_%s" % (_n, _k)] = lambda k=_k, g=_g: g(k)


@make
def part_clamps():
    """Docking clamps taking hold of the hull, heard from inside it."""
    r = np.random.default_rng(150)
    x = np.zeros((int(SR * 2.6), 2))
    for i, at in enumerate((0.0, 0.16, 0.42)):
        add(x, thud("heavy", r, 1.0 + 0.2 * i), at, (0.6, 0.7, 1.0)[i])
    add(x, puff(1.2, r, 1500, 0.35), 0.55, 0.3)
    return level(fades(room(x, r, 1.8, 0.03, 1500, 0.4), 0.001, 0.5), -15.0)


@make
def part_turret():
    """A gun turret turning on to its target."""
    r = np.random.default_rng(151)
    x = np.zeros((int(SR * 1.2), 2))
    add(x, motor(0.75, 60, 150, r, "sharp"), 0, 0.35)
    add(x, motor(0.75, 40, 80, r, "heavy"), 0, 0.18)
    add(x, thud("sharp", r, 1.0), 0.74, 0.6)
    return level(fades(room(x, r, 0.5, 0.012, 2500, 0.2, 0.2)), -19.0)


@make
def part_missile():
    """A fresh missile sliding up its rail and locking."""
    r = np.random.default_rng(152)
    x = np.zeros((int(SR * 1.3), 2))
    sl = paint(0.5, lambda t, f: (bell(1700, 0.5)(f) + bell(3900, 0.3)(f)) * np.minimum(t / 0.1, 1) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 34 * t))), r)
    add(x, sl / np.abs(sl).max(), 0, 0.35)
    add(x, thud("heavy", r, 0.7), 0.48, 0.55)
    add(x, thud("sharp", r, 0.9), 0.5, 0.8)
    add(x, stereo(sweep(np.full(int(SR * 0.09), 1480.0)) * decay(0.09, 0.05, 0.004)), 0.72, 0.13)
    return level(fades(room(x, r, 0.6, 0.012, 2500, 0.2, 0.2)), -17.0)


if __name__ == "__main__":
    want = sys.argv[2:]
    for n, f in OUT.items():
        if want and not any(w in n for w in want):
            continue
        x = f()
        _cache.setdefault(n, x)
        save(os.path.join(sys.argv[1], n + ".wav"), x)
        print("%-24s %5.2f s" % (n, len(x) / SR), flush=True)
