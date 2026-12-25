#!/usr/bin/env python3
"""Ship sounds of the sound revamp: six kinds of drive (three seamless loops
each: idle, thrust, boost, plus start-up, boost kick and shut-down), layers
every ship shares. (Moving parts are in sound_real.py.)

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
# Angus: "engine fan is a bit annoying", "deep rumble is sort of the goal". So
# no whine: nothing but the torch and the ghost, which he liked as they were,
# holds a note over 170 Hz. The ghost is quiet because Umbra flies stealth
# ships; the others get "a bit more": growl() is the muscle under them.
def growl(L, f, stage, rough, top=700):
    """An engine pulling: a very low note with every harmonic up to `top`,
    shaken so that it growls instead of singing, and torn gas on it."""
    x = L.tone(f, [1 / k ** 0.55 for k in range(1, int(top / f) + 1)], 1.5 + 2.5 * rough, (2, 11), 0.5)
    x = x / x.std() * (1 + L.wobble(11, 31, 0.3 + 0.4 * rough))[:, None]
    gas = L.crackle(L.noise(hump(170 + 50 * stage, 1.0, 1.15)), 0.35 * stage, 420)
    x = x * 0.55 + gas / gas.std() * (0.5, 0.75, 1.0)[stage]
    return L.eq(x, lambda q: 1 / (1 + (q / (900, 1500, 2300)[stage]) ** 3)) * (0.14, 0.32, 0.5)[stage]


def throb(L, hz, depth, sharp=2.0):
    k = 0.5 + 0.5 * np.sin(2 * np.pi * L.hz(hz) * L.t)
    return (1 - depth + depth * k ** sharp)[:, None]


def turbine(stage):
    """WarTech, police, raiders: a fighter's afterburner heard from the seat. A
    fast flutter and a dry tear in the roar; the hardest of the six."""
    L = Loop(5.0, 11 + stage)
    x = L.moving([90, 150, 250, 420, 700, 1150, 1900], lambda f: (190 / f) ** (1.1, 0.75, 0.5)[stage], 1.5 + stage, 5 + 4 * stage, 0.7) * (0.34, 0.6, 0.85)[stage]
    x += L.tone(50, [1, .8, .5, .3], 1.2, (1, 6)) * (0.4, 0.55, 0.7)[stage] * (1 + L.wobble(9, 19, (0.25, 0.35, 0.5)[stage]))[:, None]
    if stage:
        x = L.crackle(L.eq(x, lambda f: 1 / (1 + (f / 2200) ** 2)), (0, 0.22, 0.5)[stage], 260)
        x = L.eq(x, lambda f: 1 / (1 + (f / 2600) ** 2))
    x += growl(L, 50, stage, 1.0, 900) * 1.25
    return drive(x, (1.3, 2.0, 2.8)[stage])


def ion(stage):
    """Helix: current through very big coils. Two low hums a hair apart, so it
    beats slowly, clean and close, with a thin breath over it."""
    L = Loop(6.0, 21 + stage)
    x = L.tone(55, [1, .6, .22, .08], 0.2, (0.1, 0.5)) * 0.5 + L.tone(55 + (0.5, 1.0, 2.0)[stage], [.8, .5, .2, .08], 0.2, (0.1, 0.5)) * 0.42
    x *= (0.75, 0.75, 0.85)[stage]
    x += L.tone(82.5, [.5, .2, .06], 0.3, (0.1, 0.6), 0.6) * (0.2, 0.3, 0.4)[stage]
    x += L.moving([140, 230, 380, 620, 1000, 1600], lambda f: (200 / f) ** (1.1, 0.75, 0.5)[stage], 0.3 + 0.4 * stage, 1.2 + 2 * stage, 0.85) * (0.18, 0.42, 0.75)[stage]
    x += growl(L, 62, stage, 0.1, 740) * 0.85
    return drive(x, (1.1, 1.6, 2.1)[stage])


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
    """Atlas and Tidewright: a drive that fires in beats, like a ship's diesel
    three decks down. You could count them."""
    L = Loop(4.0, 41 + stage)
    rate = (4, 6.5, 9.5)[stage]

    def beat(i):
        d = 0.3
        x = stereo(sweep(glide(84 + 10 * stage, 40, d, 5)) * decay(d, 0.075, 0.008))
        g = paint(d, lambda t, f: hump(130 + 45 * stage, 1, 1.7)(f) * np.minimum(t / 0.01, 1) * np.exp(-t / 0.05), L.r)
        return (x + g / np.abs(g).max() * 0.55) * (1.0, 0.7, 0.85, 0.62)[i % 4]
    x = L.pulses(rate, beat, 0.08)
    x = x / np.abs(x).max() * (1.0, 1.0, 0.85)[stage]
    x += L.tone(rate * 4 if stage else 40, [1, .6, .35, .15], 0.5) * (0.12, 0.2, 0.26)[stage]
    x += L.moving([100, 165, 270, 440, 720, 1180], lambda f: (170 / f) ** (1.1, 0.8, 0.55)[stage], 0.4 + 0.5 * stage, 2 + 2 * stage, 0.8) * (0.08, 0.22, 0.42)[stage]
    x += growl(L, 30, stage, 0.5, 480) * 0.9
    return drive(x, (1.4, 2.0, 2.7)[stage])


def grav(stage):
    """Corvane and Halcyon: no flame at all, just very large quiet power that
    turns slowly round you. The smoothest and the widest."""
    L = Loop(6.0, 51 + stage)
    x = np.zeros((L.n, 2))
    for i, f in enumerate((41, 61.5, 82, 123)):
        pan = 0.5 + (0.1, 0.25, 0.35, 0.45)[i] * np.sin(2 * np.pi * L.hz(0.17 + 0.17 * (i % 3)) * L.t + i * 1.7)
        x += L.tone(f, [1, .4, .12], 0.5, (0.1, 0.5)) * np.stack([np.sqrt(1 - pan), np.sqrt(pan)], 1) * (0.62, 0.42, 0.3, 0.16)[i]
    x *= throb(L, (0.33, 0.67, 1.33)[stage], (0.25, 0.35, 0.4)[stage], 1.0) * (0.8, 0.9, 1.0)[stage]
    x += L.moving([120, 200, 330, 540, 880, 1450], lambda f: (180 / f) ** (1.2, 0.8, 0.55)[stage], 0.17, 0.6 + 0.5 * stage, 0.95) * (0.2, 0.42, 0.75)[stage]
    x += growl(L, 36, stage, 0.0, 420) * 0.8
    return drive(x, (1.0, 1.5, 2.0)[stage])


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


# What sets each apart (Angus: "a tiny bit more variation between em", "heavier,
# crisper, satisfying to drive"; the ghost stays as it was). Every one has its
# own beat, its own weight under it and its own hard edge on top.
def tick(d, f, tau, r, wide=0.9):
    """One hard edge: a few milliseconds of gas or iron, no pitch."""
    x = paint(d, lambda t, q: bell(f, wide)(q) * np.minimum(t / 0.0006, 1) * np.exp(-t / tau), r)
    return x / np.abs(x).max()


def beats(L, rate, make, vary=0.15, loose=0.0):
    """Like Loop.pulses, but each beat may come early or late (0..1)."""
    out = np.zeros((L.n, 2))
    k = max(1, round(rate * L.d))
    for i in range(k):
        x = stereo(make(i)) * L.r.uniform(1 - vary, 1 + vary)
        at = int((i + L.r.uniform(-loose, loose) * 0.5) * L.n / k)
        np.add.at(out, (at + np.arange(len(x))) % L.n, x)
    return out


def character(d, stage, x):
    L = Loop(len(x) / SR, 200 + 10 * DRIVES.index(d) + stage)
    x = x / x.std()
    edge = (0.35, 0.8, 1.0)[stage]
    if d == "turbine":        # a fighter: dry cracks tearing off the flame, fast and ragged
        w = L.tone(50, [1, .7, .35], 0.8, (1, 5))
        e = beats(L, (16, 30, 46)[stage], lambda i: tick(0.03, (1500, 2100, 2600)[stage], 0.004, L.r), 0.7, 0.9)
        heavy, crisp = 0.6, 0.28
    elif d == "ion":          # a coil: a tight even purr, every pulse the same, with a clean snap
        rate = (10, 15.5, 23)[stage]
        g = (0.5 + 0.5 * np.sin(2 * np.pi * L.hz(rate) * L.t)) ** 3
        x = x * (0.82 + 0.4 * g)[:, None]
        w = L.tone(62, [1, .6, .2], 0.1, (0.1, 0.4)) * (0.8 + 0.5 * g)[:, None]
        e = beats(L, L.hz(rate), lambda i: tick(0.03, 2400, 0.005, L.r, 1.0), 0.05)
        heavy, crisp = 0.6, 0.13
    elif d == "torch":        # a big old engine: uneven thumps and pops in the pipe. Only a touch: he liked it
        w = beats(L, (7, 12, 17)[stage], lambda i: sweep(glide(95, 44, 0.16, 5)) * decay(0.16, 0.045, 0.004), 0.45, 0.5)
        e = beats(L, (5, 9, 15)[stage], lambda i: tick(0.05, 1300, 0.007, L.r, 1.0), 0.8, 0.9)
        heavy, crisp = 0.4, 0.25
    elif d == "freight":      # a ship's diesel: slow blows with iron in them
        rate = (4, 6.5, 9.5)[stage]
        w = beats(L, rate, lambda i: sweep(glide(74, 31, 0.3, 4)) * decay(0.3, 0.085, 0.003) * (1.0, 0.7, 0.85, 0.62)[i % 4], 0.06)
        e = beats(L, rate, lambda i: (tick(0.07, 1150, 0.010, L.r, 0.6) + 0.5 * tick(0.07, 2700, 0.004, L.r, 0.6)) * (1.0, 0.6, 0.8, 0.5)[i % 4], 0.1)
        heavy, crisp = 0.8, 0.28
    else:                     # grav: great slow waves that open as they come over you
        g = (0.5 + 0.5 * np.sin(2 * np.pi * L.hz((0.67, 1.67, 3.0)[stage]) * L.t)) ** 2
        x = x * (0.7 + 0.6 * g)[:, None]
        w = L.tone(36, [1, .9, .4, .2], 0.2, (0.1, 0.4)) * (0.35 + 1.1 * g)[:, None]
        e = L.noise(bell(2300, 0.8)) * (g ** 2)[:, None] * 0.6
        heavy, crisp = 0.7, 0.2
    y = x + w / w.std() * heavy + e / e.std() * crisp * edge
    return drive(y, (1.2, 1.4, 1.7)[stage])


# db under a full boost, so that the stages add up when the game mixes them
STAGE_DB = {"idle": -25.0, "thrust": -18.5, "boost": -15.0}
MORE = {"turbine": 3.0, "ion": 2.0, "torch": 1.0, "freight": 2.5, "grav": 2.0, "ghost": 0.0}     # who is loud
for _d in DRIVES:
    for _i, _s in enumerate(STAGE_DB):
        def _f(d=_d, i=_i, s=_s):
            x = globals()[d](i)
            return level(x if d == "ghost" else character(d, i, x), STAGE_DB[s] + MORE[d], 10.0)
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


# seconds until it lights, how hard it lights, how fast its pumps turn
START = {"turbine": (1.15, 1.0, 0.62), "ion": (1.2, 0.55, 0.5), "torch": (1.35, 1.0, 0.45), "freight": (1.4, 0.9, 0.36), "grav": (1.45, 0.5, 0.42), "ghost": (1.2, 0.35, 0.4)}


def start(d):
    """Somebody starts it: the main breaker goes over, pumps build pressure
    under the deck, valves open, it lights with a shove, roars up and settles
    into its idle. All from recordings, and all low: the pumps growl, nothing
    whistles."""
    from sound_real import cut, hull, motor, play, shot, src, steel, thump, unit, wind
    r = np.random.default_rng(80 + DRIVES.index(d))
    lit, hard, pump = START[d]
    dur = lit + 2.3
    t = ts(dur)
    n = len(t)
    idle, thrust = _loop("eng_%s_idle" % d), _loop("eng_%s_thrust" % d)
    x = np.zeros((n, 2))

    def lay(y, at, g):
        add(x, unit(stereo(y))[:n - int(SR * at)], at, g)
    # the breaker, and the relay behind it
    lay(steel("breech", 0.42, 0.12, 0.08), 0.0, 0.34)
    lay(lowpass(steel("big_thump", 0.7, 0.1, 0.1), 900), 0.0, 0.32)
    lay(steel("ak_bolt", 0.5, 0.06, 0.05), 0.17, 0.13)
    # pumps winding up under load, until it catches and carries itself
    lay(lowpass(motor("hydraulic", lit + 0.45, pump, r, 0.55, 0.3, 0.3), 900), 0.12, 0.2)
    lay(lowpass(motor("gear", lit + 0.45, pump, r, 0.5, 0.3, 0.4), 700), 0.12, 0.2)
    x += _bend(idle, 0.4 + 0.6 * np.clip(t / lit, 0, 1)) * (np.clip(t / (lit + 0.5), 0, 1) ** 1.6)[:, None]
    # a valve, a breath of gas, and it lights
    lay(steel("plate_a", 0.6, 0.04, 0.05), lit - 0.2, 0.1)
    lay(lowpass(wind(0.4, r, 0.16, 0.05, 0.6), 2600), lit - 0.2, 0.1)
    lay(lowpass(shot("m12_a", 0.36, 0.1, 0.18, 2.2, 3), 1500), lit, 0.5 * hard)
    lay(thump(78, 32, 0.8, 0.22), lit, 0.5 * hard)
    s = np.clip(t - lit, 0, None)
    roar = np.where(t > lit, np.minimum(s / 0.09, 1) * np.exp(-np.maximum(s - 0.3, 0) / 0.5), 0)
    x += _bend(thrust, 0.7 + 0.4 * np.exp(-s / 0.5)) * roar[:, None] * (1.15 + 0.5 * hard)
    return level(fades(fit(hull(x, 0.16, 0.7, 1500), n), 0.001, 0.5), -16.5 + 0.7 * MORE[d], 0.6)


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
    return level(drive(fades(x, 0.004, 0.3), 1.6), -13.5 + 0.7 * MORE[d])


def push(d):
    """The throttle goes forward: the drive bites. A short thump, its own hard
    edge and a gulp of thrust, under a third of what the boost does."""
    r = np.random.default_rng(130 + DRIVES.index(d))
    dur = 1.0
    t = ts(dur)
    f0, f1, tau, edge, hz = {"turbine": (105, 48, 0.09, 0.32, 2300), "ion": (125, 60, 0.08, 0.25, 3200), "torch": (95, 42, 0.12, 0.3, 1300),
        "freight": (78, 30, 0.17, 0.42, 1100), "grav": (70, 34, 0.24, 0.12, 1900)}[d]
    x = _bend(_loop("eng_%s_boost" % d), 0.8 + 0.35 * np.exp(-t / 0.15)) * (np.minimum(t / 0.03, 1) * np.exp(-t / 0.24))[:, None]
    x = x / np.abs(x).max() * 0.55
    add(x, stereo(sweep(glide(f0, f1, 0.8, 6)) * decay(0.8, tau, 0.004)), 0, 0.75)
    add(x, stereo(tick(0.09, hz, 0.012, r)), 0, edge)
    return level(drive(fades(x, 0.001, 0.3), 1.5), -17.5 + 0.7 * MORE[d])


def stop(d):
    """It runs down and is gone. Nothing else (Angus: "fine without the extra
    noises")."""
    dur = 2.2
    u = ts(dur) / dur
    x = _bend(_loop("eng_%s_idle" % d), 1.0 - 0.75 * u ** 0.7) * ((1 - u) ** 1.4)[:, None]
    return level(fades(x, 0.002, 0.3), -20.0)


for _d in DRIVES:
    for _n, _g in (("start", start), ("kick", kick), ("stop", stop)):
        OUT["eng_%s_%s" % (_d, _n)] = lambda d=_d, g=_g: g(d)
    if _d != "ghost":
        OUT["eng_%s_push" % _d] = lambda d=_d: push(d)


@make
def rcs():
    """A steering jet: one dry puff of cold gas."""
    r = np.random.default_rng(111)
    x = paint(0.3, lambda t, f: (bell(2400, 1.0)(f) + 0.7 * bell(600, 0.7)(f)) * np.minimum(t / 0.006, 1) * np.exp(-t / 0.055), r, 1.0)
    x /= np.abs(x).max()
    add(x, metal(0.05, 1700, r, 5, 0.008), 0, 0.25)
    return level(fades(x, 0.001, 0.05), -23.0)


if __name__ == "__main__":
    want = sys.argv[2:]
    for n, f in OUT.items():
        if want and not any(w in n for w in want):
            continue
        x = f()
        _cache.setdefault(n, x)
        save(os.path.join(sys.argv[1], n + ".wav"), x)
        print("%-24s %5.2f s" % (n, len(x) / SR), flush=True)
