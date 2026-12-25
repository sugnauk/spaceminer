#!/usr/bin/env python3
"""Sounds of the sound revamp that are built from real recordings: ballistic
and capital cannon, distortion cannon, missile, shield and hull hits, every gun
carried on foot, and the moving parts of ships.

    python3 tools/sound_real.py OUT_DIR [name ...]

The recordings are short cuts in tools/sound_src/ (all CC0, see CREDITS.md
there). Each sound is layered the way it happens: the shot itself, the gun's own
steel, then the room it is fired in. Nothing is left of the field the guns were
recorded in: that tail is cut and a metal room put in its place.
"""
import functools, sys, zlib
from sound_kit import *

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sound_src")
OUT = {}


@functools.lru_cache(None)
def src(name):
    x = read(os.path.join(SRC, name + ".ogg"))
    return x / (np.abs(x).max() + 1e-9)


def make(db, takes=1, win=0.25):
    def wrap(fn):
        for i in range(takes):
            nm = fn.__name__ + ("_%d" % (i + 1) if takes > 1 else "")
            def run(i=i, nm=nm):
                r = np.random.default_rng(zlib.crc32(nm.encode()))
                x = highpass(fn(r, i), 28)
                return level(fades(x, 0.0003, 0.06), db, win)
            OUT[nm] = run
        return fn
    return wrap


# --------------------------------------------------------------------- tools
def play(x, rate):
    """x at a changing speed: `rate` is one number, or one per output sample.
    Slower is lower and bigger, as on tape."""
    if np.isscalar(rate):
        at = np.arange(0, len(x) - 1, rate)
    else:
        at = np.cumsum(rate)
        at = at[at < len(x) - 1]
    i = at.astype(int); k = (at - i)[:, None]
    if np.max(rate) > 1.02:
        x = lowpass(x, SR * 0.48 / np.max(rate), 4)
    return x[i] * (1 - k) + x[i + 1] * k


def loop(x, n, rate=1.0, r=None):
    """A machine recording, looped with crossfades for as long as needed."""
    f = min(int(SR * 0.06), len(x) // 4)
    w = np.sqrt(np.linspace(0, 1, f))[:, None]
    body = x[f:].copy()
    body[-f:] = x[-f:] * w[::-1] + x[:f] * w
    need = int(n * np.max(rate)) + 2
    y = np.concatenate([body] * (need // len(body) + 1))
    if r is not None:
        y = np.roll(y, r.integers(len(body)), 0)
    return fit(play(y, rate if not np.isscalar(rate) else np.full(n, rate)), n)


def cut(x, hold, tau):
    """Keep the hit, let the field it was recorded in die away."""
    t = ts(len(x) / SR)[:len(x), None]
    return x[:len(t)] * np.exp(-np.maximum(t - hold, 0) / tau)


def tilt(x, low=0.0, high=0.0, f=900):
    """Turn the lows and the highs up or down, in dB."""
    lo = lowpass(x, f, 1)
    return lo * 10 ** (low / 20) + (x - lo) * 10 ** (high / 20)


def unit(x):
    return x / (np.abs(x).max() + 1e-9)


@functools.lru_cache(None)
def _place(seed, d, size, bright, ring, low):
    """The echo of a metal place: close walls, a tail, and panels that hum."""
    r = np.random.default_rng(seed)
    n = int(SR * d); t = ts(d)[:n, None]
    ir = paint(d, lambda tt, f: np.exp(-tt * 6.9 / (d * np.clip((bright / f) ** 0.6, 0.12, 1.0) * np.clip(f / 420, 0.45, 1))) * (f > low) * f / (f + 350) / (1 + (f / (bright * 2)) ** 2), r, 1.0)[:n]
    ir = ir / np.sqrt((ir ** 2).sum(0).mean()) * np.minimum(t / (size * 1.5), 1)
    for k in range(9):
        at = int(SR * size * (0.5 + k * 0.62 * r.uniform(0.75, 1.25)))
        if at < n:
            ir[at, k % 2] += 0.32 * 0.78 ** k
            ir[at, 1 - k % 2] += 0.17 * 0.78 ** k
    hum = np.zeros((n, 2))
    for k in range(34):
        f = 230 * (3200 / 230) ** r.uniform(); g = r.uniform(0.4, 1) * (300 / f) ** 0.4
        s = np.sin(6.283 * f * t[:, 0] + r.uniform(0, 6.28)) * np.exp(-t[:, 0] / r.uniform(0.03, 0.11)) * g
        q = r.uniform(-0.7, 0.7)
        hum += np.stack([s * (1 - q), s * (1 + q)], 1)
    hum /= np.sqrt((hum ** 2).sum(0).mean())
    return ir + hum * ring


def place(x, wet, d=0.8, size=0.007, bright=3800, ring=0.22, low=170, seed=1, tail=None):
    ir = _place(seed, d, size, bright, ring, low)
    x = stereo(x)
    n = len(x) + int(SR * (d if tail is None else tail))
    y = np.stack([signal.fftconvolve(x[:, c], ir[:, c]) for c in (0, 1)], 1)
    return fit(x, n) + fit(y, n) * wet


def deck(x, wet=0.3, d=0.85, crisp=5.0, **k):
    """A corridor or hall of a station: hard steel close by on every side.
    `crisp` gives back the crack that a phone or a laptop would lose."""
    return tilt(place(x, wet, d, **k), 0, crisp, 1500)


def hull(x, wet=0.35, d=0.9, bright=1500, crisp=0.0, **k):
    """Heard from the pilot's seat, through the frame of the ship."""
    return tilt(place(x, wet, d, 0.011, bright, 0.35, 80, 2, **k), 0, crisp, 1100)


def mix(d, *parts):
    """Lay (sound, at, gain) over each other. Gains are for sounds at full peak."""
    out = np.zeros((int(SR * d), 2))
    for x, at, g in parts:
        add(out, unit(stereo(x)), at, g)
    return out


def thump(f0, f1, d, tau):
    """Air being shoved: the part of a big gun you feel."""
    return np.sin(6.283 * np.cumsum(f1 + (f0 - f1) * np.exp(-ts(d) / 0.03)) / SR) * decay(d, tau, 0.002) * np.minimum((d - ts(d)) / (d * 0.35), 1)


def steel(name, rate=1.0, hold=0.08, tau=0.05):
    return cut(play(src(name), rate), hold, tau)


# ------------------------------------------------------------- guns on foot
def shot(name, rate=1.0, hold=0.035, tau=0.06, push=2.0, low=0.0, high=0.0):
    """One real shot. `push` is how hard it leans on the microphone."""
    return drive(tilt(unit(cut(play(src(name), rate), hold, tau)), low, high), push)


@make(-15.5, 3)
def foot_pistol(r, i):
    x = mix(0.5, (shot(("1911_a", "1911_b", "ppq")[i], (1, 1.02, 0.93)[i], 0.03, 0.045), 0, 1),
            (thump(150, 70, 0.12, 0.03), 0.001, 0.3), (steel("1911_slide", 1.05 + i * 0.03), 0.045, 0.16))
    return deck(x, 0.2, 0.7)


@make(-16.5, 3)
def foot_smg(r, i):
    x = mix(0.4, (shot("ppsh_" + "abc"[i], 1.0, 0.025, 0.035, 1.8), 0, 1),
            (thump(140, 75, 0.1, 0.022), 0.001, 0.25), (steel("ak_bolt", 1.35 + i * 0.05, 0.03, 0.02), 0.03, 0.2))
    return deck(x, 0.16, 0.5)


@make(-14.5, 3)
def foot_rifle(r, i):
    x = mix(0.5, (shot(("ar_a", "ar_b", "ar_a")[i], (1, 1, 0.96)[i], 0.035, 0.05, 2.2), 0, 1), (shot("ak_" + "abc"[i], 0.92, 0.03, 0.05, 1.5, 2, -4), 0.001, 0.45),
            (thump(130, 62, 0.14, 0.035), 0.001, 0.35), (steel("ar_bolt", 1.15 + i * 0.04, 0.03, 0.03), 0.05, 0.16))
    return deck(x, 0.2, 0.75)


@make(-12, 2)
def foot_shotgun(r, i):
    x = mix(0.7, (shot(("daly_a", "nova_b")[i], (0.92, 0.95)[i], 0.05, 0.085, 2.6, 2), 0, 1), (shot("m12_a", 0.78, 0.05, 0.09, 1.6, 3, -6), 0.002, 0.5),
            (thump(110, 46, 0.26, 0.075), 0.001, 0.55))
    return deck(x, 0.24, 1.0)


@make(-18)
def foot_pump(r, i):
    return deck(mix(0.62, (src("pump_action"), 0, 1), (steel("ak_bolt", 0.7, 0.03, 0.04), 0.26, 0.25)), 0.16, 0.6, 0)


@make(-12, 2)
def foot_dmr(r, i):
    x = mix(0.8, (shot(("tikka_a", "tikka_b")[i], 0.94, 0.045, 0.08, 2.6), 0, 1), (shot("mosin_a", 0.85, 0.05, 0.1, 1.6, 3, -5), 0.001, 0.5),
            (thump(115, 50, 0.22, 0.06), 0.001, 0.45), (steel("ar_bolt", 0.95, 0.05, 0.04), 0.09, 0.1))
    return deck(x, 0.27, 1.25, size=0.01, bright=4300)


@make(-14.5, 3)
def foot_lmg(r, i):
    x = mix(0.4, (shot("ak_" + "abc"[i], 0.86, 0.032, 0.04, 2.6, 2), 0, 1), (shot("mosin_a", 0.8, 0.03, 0.04, 1.4, 3, -8), 0.001, 0.4),
            (thump(125, 58, 0.14, 0.035), 0.001, 0.45), (steel("ak_bolt", 0.95 + i * 0.05, 0.03, 0.02), 0.036, 0.26))
    return deck(x, 0.17, 0.6)


@make(-12, 2)
def foot_heavy(r, i):
    x = mix(0.7, (shot(("marlin_a", "marlin_b")[i], 0.86, 0.045, 0.075, 2.8), 0, 1), (shot("1911_a", 0.62, 0.05, 0.08, 1.6, 2, -4), 0.001, 0.55),
            (thump(120, 48, 0.24, 0.065), 0.001, 0.5), (steel("revolver", 0.8, 0.05, 0.05), 0.2, 0.1))
    return deck(x, 0.25, 1.1)


@make(-14, 2)
def foot_launcher(r, i):
    x = mix(0.8, (lowpass(shot("m12_a", 0.5 + i * 0.03, 0.05, 0.07, 1.6), 2600), 0, 0.8), (thump(150, 52, 0.3, 0.08), 0, 0.9),
            (steel("cannon_2", 0.75, 0.08, 0.08), 0.002, 0.45), (tilt(cut(src("hiss"), 0.03, 0.09), -6, 0), 0.02, 0.16), (steel("ak_bolt", 0.6, 0.06, 0.05), 0.17, 0.2))
    return deck(x, 0.24, 0.9)


def zap(name, d, tau, rate=1.0, r=None, bend=0.0, low=200):
    """Current jumping: a recording of real electronics' fields, let go in a
    burst. `bend` lets it sag as the charge runs out."""
    n = int(SR * d); t = ts(d)[:n]
    x = loop(src(name), n, rate * (1 - bend * (1 - np.exp(-t / tau))), r)
    return highpass(x, low) * np.exp(-t / tau)[:, None]


@make(-14.5, 3)
def foot_plasma(r, i):
    x = mix(0.7, (shot("ar_a", 0.7, 0.02, 0.03, 1.6, 0, -5), 0, 0.6), (drive(zap("em_buzz", 0.4, 0.07, 0.8 + i * 0.04, r, 0.5), 2), 0.002, 0.7),
            (thump(190, 70, 0.2, 0.05), 0, 0.6), (cut(play(src("hiss"), 0.8), 0.04, 0.09), 0.015, 0.3), (zap("em_ticks", 0.4, 0.12, 1.2, r), 0.04, 0.2))
    return deck(x, 0.24, 0.8)


@make(-12, 2)
def foot_rail(r, i):
    x = mix(0.9, (shot("tikka_a", 1.12 - i * 0.05, 0.03, 0.05, 3, -2, 1), 0, 0.9), (steel("plate_a", 0.8, 0.1, 0.12), 0.002, 0.5), (thump(120, 45, 0.25, 0.07), 0, 0.5),
            (steel("spring", 0.75, 0.05, 0.2), 0.004, 0.16), (drive(zap("em_buzz", 0.5, 0.1, 1.1, r, 0.4), 2), 0.003, 0.35), (zap("em_ticks", 0.6, 0.2, 1.0, r), 0.05, 0.16),
            (cut(src("hiss"), 0.1, 0.12), 0.22, 0.12))
    return deck(x, 0.28, 1.3, size=0.01, bright=4600)


@make(-20)
def foot_mag_out(r, i):
    return deck(mix(0.45, (src("mag_out"), 0, 1)), 0.12, 0.5, -3)


@make(-19.5)
def foot_mag_in(r, i):
    return deck(mix(0.45, (src("mag_in"), 0, 1), (steel("button", 0.8), 0.06, 0.15)), 0.12, 0.5, -3)


@make(-19)
def foot_bolt(r, i):
    return deck(mix(0.5, (src("rack"), 0, 1)), 0.14, 0.55, -3)


# ----------------------------------------------------------------- ship guns
@make(-12.5, 3)
def ship_cannon(r, i):
    """An autocannon bolted to the frame you sit in: a 30 mm shot, the barrel
    running back, the next round rammed home."""
    p = (1, 1.035, 0.97)[i]
    x = mix(0.9, (shot("mosin_a", 0.62 * p, 0.05, 0.07, 3.0, 2), 0, 1), (shot(("daly_a", "nova_b", "daly_a")[i], 0.72 * p, 0.05, 0.08, 2.0, 2, -3), 0.002, 0.6),
            (thump(105, 42, 0.3, 0.08), 0.001, 0.65), (steel("plate_a", 0.72 * p, 0.05, 0.06), 0.012, 0.28),
            (steel("ak_bolt", 0.5 * p, 0.08, 0.05), 0.12, 0.2), (steel("breech", 0.6 * p, 0.08, 0.05), 0.235, 0.22))
    return hull(x, 0.3, 0.8, 2100, 6)


@make(-10.5, 2, 0.4)
def ship_cannon_heavy(r, i):
    """A capital gun: the ship itself is the recoil mount. The blast, the hull
    taking it, then tons of barrel running home and the breech closing."""
    p = (1, 0.95)[i]
    x = mix(2.1, (shot("arisaka", 0.42 * p, 0.09, 0.14, 3.2, 2), 0, 1), (shot("m12_a", 0.4 * p, 0.09, 0.2, 2.2, 3, -2), 0.004, 0.7),
            (cut(play(src("cannon_1"), 0.6 * p), 0.2, 0.25), 0.006, 0.45), (cut(play(src("boom"), 0.85 * p), 0.2, 0.3), 0, 0.7), (thump(80, 31, 0.9, 0.25), 0.001, 0.75),
            (steel("plate_b", 0.5 * p, 0.1, 0.15), 0.03, 0.35), (steel("groan", 0.55, 0.2, 0.25), 0.1, 0.12),
            (cut(play(src("hiss"), 0.6), 0.25, 0.2), 0.5, 0.09), (steel("breech", 0.4 * p, 0.12, 0.09), 0.78, 0.26), (steel("plate_a", 0.5 * p, 0.06, 0.1), 1.02, 0.3))
    return hull(x, 0.42, 1.9, 1600, 6)


@make(-15.5, 3)
def ship_distort(r, i):
    """A bank of coils dumped into a pulse: relay, thud of the coil, and the
    interference it makes, tearing and sagging as the charge goes."""
    p = (1, 1.06, 0.94)[i]
    x = mix(0.55, (steel("button", 0.7), 0, 0.25), (shot("mosin_a", 0.5 * p, 0.02, 0.03, 1.6, 2, -9), 0.002, 0.65), (thump(170, 48, 0.24, 0.06), 0.002, 0.75),
            (drive(zap("em_buzz", 0.42, 0.085, 0.55 * p, r, 0.55, 90), 3), 0.004, 0.7), (drive(zap("em_tear", 0.4, 0.06, 0.9 * p, r, 0.3), 2), 0.008, 0.35), (zap("em_ticks", 0.4, 0.12, 0.9, r), 0.05, 0.22))
    return hull(lowpass(x, 9000, 1), 0.26, 0.6, 2600, 3)


@make(-13, 1, 0.5)
def ship_missile(r, i):
    """Clamp lets go, the ejector kicks it off the rail, the motor lights and
    it is gone ahead of you."""
    d = 2.6; n = int(SR * d); t = ts(d)[:n]
    roar = loop(src("burn"), n, 1.25 - 0.5 * np.clip(t / 1.8, 0, 1), r)
    gas = loop(src("gas"), n, 1.0 - 0.45 * np.clip(t / 1.8, 0, 1), r)
    up = np.clip(t / 0.05, 0, 1) * np.exp(-np.maximum(t - 0.25, 0) / 0.55)
    flame = drive(unit(roar) * 0.8 + unit(gas) * 0.55, 2.2) * up[:, None]
    near = np.exp(-np.maximum(t - 0.2, 0) / 0.35)[:, None]
    flame = flame * near + lowpass(flame, 900) * (1 - near)
    x = mix(d + 0.3, (steel("breech", 0.75), 0, 0.3), (steel("plate_a", 0.8, 0.05, 0.06), 0.03, 0.3), (cut(play(src("hiss"), 0.8), 0.06, 0.05), 0.035, 0.3),
            (shot("m12_a", 0.5, 0.06, 0.12, 2, 3, -4), 0.16, 0.65), (thump(95, 40, 0.5, 0.14), 0.16, 0.6), (cut(play(src("rocket"), 0.8), 0.5, 0.2), 0.16, 0.6), (flame, 0.165, 0.75))
    return hull(x, 0.22, 1.0, 1900, 3)


# --------------------------------------------------------------------- hits
@make(-15.5, 3)
def hit_shield(r, i):
    """The field catches it: the blow lands on something that gives, the whole
    bubble sags and springs back, and the charge crawls off over it."""
    p = (1, 1.08, 0.93)[i]; d = 0.9; t = ts(d)
    skin = np.zeros((len(t), 2))
    for k, f in enumerate((92, 141, 207, 318, 466)):
        w = np.sin(6.283 * np.cumsum(f * p * (1 + 0.35 * np.exp(-t / 0.045))) / SR + r.uniform(0, 6)) * np.exp(-t / (0.16 / (1 + k * 0.5))) * 0.75 ** k
        q = (-0.4, 0.4, -0.6, 0.6, 0)[k]; skin += np.stack([w * (1 - q), w * (1 + q)], 1)
    hum = zap("em_buzz", d, 0.16, 0.45 * p, r, 0.35, 60)
    x = mix(d, (lowpass(shot("m12_a", 0.55 * p, 0.03, 0.06, 1.8, 3), 1500), 0, 0.8), (skin * np.minimum(t / 0.004, 1)[:, None], 0, 0.55), (drive(lowpass(hum, 3200), 2), 0.003, 0.4),
            (drive(zap("em_tear", 0.6, 0.05, 1.1 * p, r), 2), 0.002, 0.32), (zap("em_ticks", 0.8, 0.22, 1.1, r, 0, 900), 0.03, 0.34))
    return hull(x, 0.25, 0.8, 2600, 4)


@make(-14.5, 3)
def hit_hull(r, i):
    """Your round going into somebody's plating, a way off."""
    p = (1, 1.07, 0.93)[i]
    x = mix(0.8, (steel(("plate_a", "plate_b", "plate_c")[i], 0.85 * p, 0.05, 0.09), 0, 0.8), (shot("mosin_a", 0.75 * p, 0.012, 0.02, 2.4, 0, 0), 0, 0.6),
            (steel(("sheet", "slam", "sheet")[i], 0.75 * p, 0.05, 0.08), 0.003, 0.5), (thump(130, 55, 0.2, 0.05), 0, 0.4), (steel("debris", 1.0 * p, 0.12, 0.12), 0.05, 0.14))
    return hull(x, 0.26, 0.7, 2600, 4)


@make(-11.5, 3, 0.35)
def hit_take(r, i):
    """A round into the hull you are sitting in. Mostly a blow in the chest,
    then the frame ringing and loose things coming down."""
    p = (1, 1.06, 0.94)[i]
    x = mix(1.3, (shot("daly_a", 0.5 * p, 0.05, 0.09, 2.6, 3, -3), 0, 0.8), (steel(("plate_b", "plate_c", "plate_a")[i], 0.55 * p, 0.09, 0.14), 0, 0.8), (thump(90, 36, 0.45, 0.12), 0, 0.8),
            (steel(("slam", "breech", "sheet")[i], 0.5 * p, 0.1, 0.12), 0.006, 0.45), (steel("groan", 0.6 * p, 0.25, 0.2), 0.05, 0.16),
            (steel("debris", 0.85 * p, 0.35, 0.2), 0.16, 0.13), (steel("rattle", 0.8, 0.2, 0.2), 0.1, 0.07))
    return hull(x, 0.45, 1.3, 1500, 6)


# ------------------------------------------------------------- moving parts
def motor(name, d, rate, r, up=0.18, down=0.14, start=0.45, load=0.03):
    """A real motor taking up a load, running and being braked: speed, pitch
    and loudness all belong together."""
    n = int(SR * d); t = ts(d)[:n]
    s = np.minimum(1 - np.exp(-t / up * 2.5), 1 - np.exp(-(d - t) / down * 2.5)).clip(0)
    sag = lowpass(r.standard_normal((n, 1)), 5, 1)[:, 0]
    sag = sag / (np.abs(sag).max() + 1e-9) * load
    return unit(loop(src(name), n, rate * (start + (1 - start) * s) * (1 + sag), r)) * (s ** 0.8)[:, None]


def wind(d, r, a=0.03, tau=0.25, rate=1.0):
    """Pressure let out of a line."""
    n = int(SR * d); t = ts(d)[:n]
    return loop(src("gas"), n, rate, r) * (np.minimum(t / a, 1) * np.exp(-np.maximum(t - a, 0) / tau))[:, None]


KIT = {  # what moves it, what locks it, how big it sounds
    "heavy": dict(motor="hydraulic", rate=0.62, second="gear", rate2=0.7, latch="breech", lp=0.5, plate="plate_b", pp=0.6, low=0.55, bright=1700, len=1.0, db=0),
    "sharp": dict(motor="servo", rate=1.0, second="hydraulic", rate2=1.25, latch="ar_bolt", lp=0.72, plate="plate_a", pp=0.95, low=0.25, bright=2800, len=0.62, db=-1),
    "soft": dict(motor="pump", rate=0.8, second="fan", rate2=1.0, latch="button", lp=0.6, plate="thunk", pp=0.8, low=0.4, bright=1300, len=0.85, db=-4),
}


def lock(k, r, big=1.0):
    """Home: the part meets its seat, the bolt goes through, the frame answers."""
    return mix(0.7, (steel(k["plate"], k["pp"] / big ** 0.3, 0.06, 0.08), 0, 0.75), (thump(100 / big ** 0.3, 45, 0.25, 0.06), 0, k["low"] * big), (steel(k["latch"], k["lp"], 0.12, 0.08), 0.075, 0.6))


def unlock(k):
    return mix(0.4, (steel(k["latch"], k["lp"] * 1.1, 0.08, 0.05), 0, 0.8), (steel(k["plate"], k["pp"] * 1.3, 0.03, 0.04), 0.03, 0.3))


def run(k, d, r, up=0.18):
    a = motor(k["motor"], d, k["rate"], r, up); b = motor(k["second"], d, k["rate2"], r, up * 1.3)
    return mix(d, (a, 0, 0.7), (b, 0, 0.35))


def gear(kit, r):
    """Landing gear: doors unlock and swing, legs run out, feet lock."""
    k = KIT[kit]; l = k["len"]; d = 2.1 * l
    return hull(mix(d + 0.8, (unlock(k), 0, 0.55), (run(k, 0.55 * l, r, 0.1), 0.06, 0.3), (steel(k["plate"], k["pp"] * 1.15, 0.05, 0.06), 0.6 * l, 0.35),
                    (run(k, 1.35 * l, r), 0.68 * l, 0.42), (wind(0.7, r, 0.02, 0.16), d - 0.09, 0.14), (lock(k, r), d - 0.06, 1.0)), 0.28, 0.8, k["bright"])


def ramp(kit, r):
    """The way in: the seal lets go, the ramp comes down, it meets the deck."""
    k = KIT[kit]; l = k["len"]; d = 2.7 * l
    return hull(mix(d + 0.9, (unlock(k), 0, 0.5), (wind(0.9, r, 0.02, 0.28 * l), 0.08, 0.36), (run(k, d - 0.35, r, 0.3), 0.32, 0.4), (motor("roller", d - 0.5, 0.8, r, 0.3), 0.4, 0.12),
                    (lock(k, r, 1.5), d - 0.05, 1.0), (wind(0.5, r, 0.02, 0.12, 0.8), d + 0.12, 0.14)), 0.3, 1.0, k["bright"])


def wings(kit, r):
    """Wings swinging out for flight, and locking: two bolts, left and right."""
    k = KIT[kit]; l = k["len"]; d = 1.6 * l
    x = mix(d + 0.9, (unlock(k), 0, 0.5), (run(k, d - 0.08, r), 0.06, 0.45), (lock(k, r), d - 0.06, 0.85), (lock(k, r), d + 0.05, 0.65))
    if kit != "soft":
        teeth = motor("ratchet", d - 0.25, 0.75 if kit == "sharp" else 0.42, r, 0.25, 0.2, 0.3)
        add(x, teeth, 0.12, 0.09)
    return hull(x, 0.28, 0.8, k["bright"])


for _kit in KIT:
    for _fn, _db in ((gear, -16.5), (ramp, -16), (wings, -16)):
        OUT["part_%s_%s" % (_fn.__name__, _kit)] = lambda f=_fn, k=_kit, db=_db: level(fades(highpass(f(k, np.random.default_rng(zlib.crc32((f.__name__ + k).encode()))), 28), 0.001, 0.1), db + KIT[k]["db"], 0.4)


@make(-15, 1, 0.4)
def part_clamps(r, i):
    """Docking clamps taking hold of the hull, heard from inside it."""
    k = KIT["heavy"]
    x = mix(2.4, (motor("hydraulic", 0.6, 0.55, r, 0.1), 0, 0.28), (lock(k, r, 1.6), 0.55, 1.0), (lock(k, r, 1.2), 0.78, 0.7), (motor("ratchet", 0.5, 0.4, r, 0.1), 0.95, 0.14),
            (motor("gear", 0.55, 0.6, r, 0.1), 0.92, 0.25), (steel("breech", 0.4, 0.12, 0.08), 1.46, 0.6), (steel("groan", 0.5, 0.3, 0.25), 0.62, 0.14), (wind(0.6, r, 0.02, 0.18), 1.56, 0.2))
    return hull(x, 0.42, 1.5, 1300)


@make(-18, 1, 0.4)
def part_turret(r, i):
    """A gun turret turning on to its target: ring gear, slew motor, brake."""
    x = mix(1.5, (steel("button", 0.6), 0, 0.2), (motor("servo", 1.0, 0.8, r, 0.16, 0.1), 0.02, 0.5), (motor("hydraulic", 1.0, 0.95, r, 0.2, 0.1), 0.02, 0.3),
            (motor("roller", 1.0, 1.0, r), 0.02, 0.16), (steel("ar_bolt", 0.6, 0.06, 0.05), 1.0, 0.45), (steel("plate_a", 0.8, 0.04, 0.05), 1.01, 0.25))
    return hull(x, 0.24, 0.7, 2300)


@make(-16, 1, 0.4)
def part_missile(r, i):
    """A fresh missile sliding up its rail and locking."""
    k = KIT["sharp"]
    x = mix(1.6, (unlock(k), 0, 0.4), (motor("servo", 0.62, 0.7, r, 0.12), 0.06, 0.35), (motor("roller", 0.6, 1.2, r, 0.1), 0.08, 0.22), (steel("groan", 0.9, 0.3, 0.1), 0.12, 0.1),
            (steel("breech", 0.55, 0.1, 0.07), 0.68, 0.9), (steel("plate_a", 0.7, 0.05, 0.07), 0.69, 0.5), (steel("mag_in", 0.6, 0.12, 0.06), 0.84, 0.35))
    return hull(x, 0.28, 0.8, 2200)


# ------------------------------------- three to choose from (Angus, round 3)
def roar(d, r, power, speed, grains=("m12_a", "mosin_a", "arisaka")):
    """A rocket motor. What makes one sound like tearing cloth is thousands of
    small shocks on top of each other, so that is how it is built: hundreds of
    real blasts a second. `power` and `speed` are curves over 0..1."""
    x = np.zeros((int(SR * (d + 0.5)), 2))
    bank = [[unit(cut(play(src(g), q), 0.02, 0.05))[:int(SR * 0.22)] for q in (0.45, 0.6, 0.8, 1.05, 1.4)] for g in grains]
    t = 0.0
    while t < d:
        u = t / d; v = float(speed(u)); a = float(power(u))
        b = bank[r.integers(len(bank))][int(np.clip(r.normal(2.0 * v + 0.4, 1.0), 0, 4))]
        q = r.uniform(-0.6, 0.6)
        add(x, b * np.array([1 - q, 1 + q]) * r.choice((-1, 1)), t, a * r.lognormal(0, 0.75))
        t += r.exponential(1 / 260)
    return unit(x)


def away(x, start, tau, floor=700):
    """It leaves: quieter, and the highs are lost first."""
    t = np.arange(len(x))[:, None] / SR
    near = np.exp(-np.maximum(t - start, 0) / tau)
    return (x * near + lowpass(x, floor, 1) * (1 - near)) * np.exp(-np.maximum(t - start, 0) / (tau * 1.9))


def burn(d, r, rise, start, tau):
    x = roar(d, r, lambda u: min(u * d / rise, 1), lambda u: 1.15 - 0.6 * u)
    x = unit(x) + 0.45 * unit(fit(play(loop(src("rumble"), int(SR * d * 1.2), 1.0, r), 0.9), len(x))) + 0.3 * unit(loop(src("crackle"), len(x), 0.8, r)) * np.minimum(np.arange(len(x))[:, None] / SR / rise, 1)
    return away(drive(unit(x), 2.4), start, tau)


@make(-13, 1, 0.5)
def ship_missile_a(r, i):
    """Lights while still on the rail: a bang and a tearing roar straight away."""
    x = mix(2.9, (shot("arisaka", 0.55, 0.06, 0.1, 2.6, 2), 0, 0.8), (steel("plate_a", 0.75, 0.05, 0.06), 0, 0.3), (thump(95, 38, 0.5, 0.14), 0, 0.6), (burn(2.3, r, 0.03, 0.28, 0.42), 0.012, 0.95))
    return hull(x, 0.2, 1.0, 2400, 4)


@make(-13, 1, 0.5)
def ship_missile_b(r, i):
    """Pushed out cold, a held breath, then the motor lights ahead of you."""
    x = mix(3.2, (steel("breech", 0.6), 0, 0.5), (steel("knock_c", 0.8), 0.02, 0.5), (cut(play(src("hiss"), 0.75), 0.05, 0.06), 0.03, 0.35), (thump(110, 45, 0.3, 0.07), 0.02, 0.4),
            (shot("arisaka", 0.48, 0.07, 0.12, 2.6, 2), 0.36, 0.85), (thump(90, 36, 0.6, 0.16), 0.36, 0.6), (burn(2.3, r, 0.05, 0.34, 0.5), 0.37, 0.95))
    return hull(x, 0.22, 1.1, 2200, 4)


@make(-13, 1, 0.4)
def ship_missile_c(r, i):
    """Small and fast: a crack and a rush past the canopy, gone in a second."""
    x = mix(1.7, (shot("mosin_a", 0.8, 0.03, 0.05, 2.6), 0, 0.7), (steel("ar_bolt", 0.7), 0, 0.25), (thump(120, 48, 0.3, 0.08), 0, 0.45), (burn(1.2, r, 0.015, 0.14, 0.2), 0.006, 0.9), (away(play(src("fly"), 1.15), 0.2, 0.3), 0.02, 0.5))
    return hull(x, 0.18, 0.8, 2800, 4)


def barrels(r, names, rate, gap, spread=0.7, push=2.4):
    """Several barrels let go one just after the other, left to right."""
    x = np.zeros((int(SR * 1.1), 2)); at = 0.0
    for k in range(6):
        q = spread * (k / 2.5 - 1)
        add(x, shot(names[k % len(names)], rate * r.uniform(0.94, 1.06), 0.04, 0.07, push, 1) * np.array([1 - q, 1 + q]), at, r.uniform(0.8, 1.0))
        at += gap * r.uniform(0.6, 1.4)
    return drive(unit(x), 1.6)


@make(-12.5, 2)
def ship_scatter_a(r, i):
    """Six barrels in a ripple: brrap, all inside a twentieth of a second."""
    x = mix(1.0, (barrels(r, ("daly_a", "nova_b", "m12_a"), 0.8, 0.011), 0, 1), (thump(105, 42, 0.3, 0.08), 0.004, 0.55), (steel("breech", 0.6), 0.27, 0.2), (steel("ak_bolt", 0.55), 0.34, 0.16))
    return hull(x, 0.28, 0.8, 2400, 6)


@make(-12, 2)
def ship_scatter_b(r, i):
    """All six in the same instant: one huge flat slam."""
    x = mix(1.2, (barrels(r, ("daly_a", "arisaka", "nova_b"), 0.58, 0.0015, 0.9, 3), 0, 1), (cut(play(src("flak"), 0.85), 0.1, 0.12), 0, 0.45), (thump(95, 36, 0.4, 0.11), 0, 0.7), (steel("plate_a", 0.6, 0.06, 0.08), 0.01, 0.3),
            (steel("breech", 0.48), 0.33, 0.24))
    return hull(x, 0.34, 1.0, 1900, 6)


@make(-12.5, 2)
def ship_scatter_c(r, i):
    """A tight blast and a spray of shot, then the action cycles like a pump."""
    x = mix(1.0, (barrels(r, ("nova_b", "ar_a", "daly_a"), 0.95, 0.004, 0.8), 0, 1), (thump(115, 48, 0.24, 0.06), 0, 0.5), (cut(play(src("crackle"), 0.9), 0.03, 0.06), 0.012, 0.25), (play(src("pump_action"), 0.72), 0.16, 0.3))
    return hull(x, 0.26, 0.7, 2800, 6)


@make(-12, 3, 0.35)
def hit_take_a(r, i):
    """A hard knock: something solid hits the plating right behind the seat."""
    p = (1, 1.07, 0.93)[i]
    x = mix(0.9, (drive(unit(steel(("knock_a", "knock_b", "knock_c")[i], 0.7 * p, 0.05, 0.07)), 2.5), 0, 1), (steel("sheet", 0.62 * p, 0.05, 0.08), 0.002, 0.5), (shot("mosin_a", 0.7 * p, 0.012, 0.02, 2.4), 0, 0.5),
            (thump(120, 48, 0.2, 0.05), 0, 0.5), (steel("toolbox", 0.9, 0.15, 0.12), 0.07, 0.14))
    return hull(x, 0.25, 0.6, 2300, 5)


@make(-12, 3, 0.4)
def hit_take_b(r, i):
    """Felt more than heard: a dull boom through the frame, the cabin shakes,
    and the structure groans as it settles."""
    p = (1, 1.07, 0.93)[i]
    x = mix(1.7, (lowpass(shot("arisaka", 0.36 * p, 0.08, 0.12, 2.6, 3), 1100, 1), 0, 0.9), (steel("big_thump", 0.75 * p, 0.12, 0.15), 0, 0.6), (thump(82, 34, 0.5, 0.14), 0, 0.7), (steel("knock_c", 0.5 * p, 0.08, 0.1), 0.004, 0.35),
            (steel("rattle", 0.7, 0.3, 0.15), 0.05, 0.16), (cut(play(src("groan"), 0.5 * p), 0.7, 0.2), 0.22, 0.26))
    return hull(x, 0.4, 1.2, 1300, 4)


@make(-12, 3, 0.35)
def hit_take_c(r, i):
    """It goes through: a crack, metal tearing, air whistling out, bits landing."""
    p = (1, 1.07, 0.93)[i]
    x = mix(1.4, (shot("tikka_a", 0.75 * p, 0.02, 0.035, 3), 0, 0.85), (drive(unit(steel("sheet", 0.5 * p, 0.07, 0.09)), 2), 0.003, 0.65), (steel("knock_a", 0.6 * p), 0, 0.5), (thump(110, 42, 0.26, 0.07), 0, 0.5),
            (steel("crackle", 0.6 * p, 0.03, 0.05), 0.012, 0.25), (wind(0.9, r, 0.03, 0.22, 0.9), 0.05, 0.17), (steel("debris", 0.9 * p, 0.4, 0.2), 0.13, 0.2))
    return hull(x, 0.28, 0.8, 2500, 4)


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    names = [n for n in OUT if not sys.argv[2:] or any(n.startswith(a) for a in sys.argv[2:])]
    def job(n):
        save(os.path.join(sys.argv[1], n + ".wav"), OUT[n]())
        return n
    with ProcessPoolExecutor() as ex:
        for n in ex.map(job, names):
            print(n)
