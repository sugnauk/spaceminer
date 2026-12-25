#!/usr/bin/env python3
"""Energy guns of ships, the railgun and a ship going up. (Everything built from
recordings, which is every other gun and hit, is in sound_real.py.)

    python3 tools/sound_guns.py OUT_DIR [name ...]

A gun that fires often comes in three takes (name_1 .. name_3), so a burst
never sounds like one sample stuttering.
"""
import sys, zlib
from sound_kit import *

OUT = {}


def gun(db, takes=1, win=0.25):
    def wrap(fn):
        for i in range(takes):
            nm = fn.__name__ + ("_%d" % (i + 1) if takes > 1 else "")
            def run(i=i, nm=nm):
                r = np.random.default_rng(zlib.crc32(nm.encode()))
                return level(fades(fn(r, 1 + (i - (takes - 1) / 2) * 0.035), 0.0003, 0.05), db, win)
            OUT[nm] = run
        return fn
    return wrap


def unit(x):
    return x / (np.abs(x).max() + 1e-9)


def twang(d, f0, f1, tau, r, k=1.0):
    """A pulse of energy leaving: the highs get away first and the lows trail
    behind, like a struck cable. This is what makes a beam weapon a beam."""
    t = ts(d)
    f = f1 + (f0 - f1) / (1 + t / tau) ** 2.2
    x = np.zeros((len(t), 2))
    for det, g, q in ((1.0, 1.0, 0.0), (1.012, 0.6, 0.6), (0.988, 0.6, -0.6), (2.01, 0.35, 0.3), (3.03, 0.16, -0.3)):
        s = sweep(np.minimum(f * det, 15000), r.uniform(0, 6.28)) * g
        x += np.stack([s * (1 - q), s * (1 + q)], 1)
    return drive(x, 1.0 + k)


def action(r, d=0.12, f=1900, k=1.0):
    """The gun's own steel moving: bolt back, bolt home."""
    x = np.zeros((int(SR * (d + 0.12)), 2))
    add(x, metal(0.1, f, r, 9, 0.012), 0.0, 0.7 * k)
    add(x, metal(0.12, f * 0.62, r, 10, 0.02), d * 0.62, k)
    return x


# ----------------------------------------------------------------- ship guns
# Heard from the seat: the shot reaches you through the hull, so there is a
# shove and ringing steel under every one, and the tail is the ship's own.
def hull(x, r, wet=0.3, d=0.7):
    return room(x, r, d, 0.014, 1500, wet, 0.45, 70)


@gun(-15.5, 3)
def ship_laser(r, p):
    d = 0.32
    x = twang(d, 5200 * p, 240 * p, 0.018, r, 1.4) * decay(d, 0.055)[:, None] * 0.9
    x += unit(blast(d, r, 70 * p, 420, 0.9, 0.035)) * 0.75
    x += unit(paint(d, lambda t, f: bell(5200, 0.7)(f) * np.exp(-t / 0.02) * (t < 0.1), r, 1)) * 0.25
    return hull(drive(x, 1.8), r, 0.22)


@gun(-13.0, 3)
def ship_laser_heavy(r, p):
    d = 0.7
    x = twang(d, 3400 * p, 95 * p, 0.034, r, 2.0) * decay(d, 0.13)[:, None]
    x += unit(blast(d, r, 44 * p, 260, 0.8, 0.08)) * 1.1
    x += twang(d, 7000, 900, 0.02, r, 0.5) * decay(d, 0.04)[:, None] * 0.3
    add(x, action(r, 0.12, 700), 0.16, 0.22)
    return hull(drive(x, 2.3), r, 0.35, 1.0)


@gun(-17.0, 3)
def ship_enemy(r, p):
    d = 0.36
    t = ts(d)
    x = twang(d, 2300 * p, 150 * p, 0.03, r, 2.4) * decay(d, 0.075)[:, None]
    x *= (1 + 0.5 * np.sin(2 * np.pi * 92 * t))[:, None]
    x += unit(blast(d, r, 60, 300, 0.4, 0.04)) * 0.45
    return hull(drive(x, 2.6), r, 0.25)


@gun(-19.0, 1, 0.4)
def ship_rail_charge(r, p):
    """0.8 s, as long as the trigger has to be held."""
    d = 0.8
    u = ts(d) / d
    f = 90 * (1100 / 90) ** (u ** 1.3)
    x = sweep(f) + 0.5 * sweep(f * 1.502) + 0.35 * sweep(f * 2.98) + 0.2 * signal.sawtooth(2 * np.pi * np.cumsum(f * 0.5) / SR)
    x *= 1 + 0.45 * np.sin(2 * np.pi * np.cumsum(14 + 60 * u ** 2) / SR)
    x = stereo(x * (0.15 + 0.85 * u ** 1.5))
    x += unit(paint(d, lambda t, w: bell(1, 0.6)(w / (900 + 7000 * np.clip(t / d, 0, 1) ** 2)) * np.clip(t / d, 0, 1) ** 2, r, 1)) * 0.7
    return fades(x, 0.02, 0.012)


@gun(-11.5, 2, 0.35)
def ship_rail(r, p):
    d = 1.5
    x = unit(blast(d, r, 38, 900, 2.2, 0.05)) * 1.2
    x += twang(d, 12000, 60 * p, 0.012, r, 1.5) * decay(d, 0.11)[:, None] * 0.8
    x += metal(d, 410 * p, r, 16, 0.3, 0.86) * 0.22                       # the rails ring
    arc = unit(paint(d, lambda t, f: bell(6500, 0.7)(f) * np.exp(-t / 0.22), r, 1))
    gate = (r.random(int(d * 90) + 1) < 0.35).repeat(int(SR / 90) + 1)[:len(arc)]
    x += arc * lowpass(gate.astype(float), 900)[:, None] * 0.5             # and spit sparks
    return hull(drive(x, 3.0), r, 0.45, 1.8)


# ---------------------------------------------------------- when a shot lands
@gun(-10.5, 2, 0.8)
def ship_break(r, p):
    """A ship going: the blast, the fire rolling, the frame tearing."""
    d = 3.6
    x = unit(blast(d, r, 27 * p, 170, 1.0, 0.42, 0.8)) * 1.3
    add(x, unit(blast(1.5, r, 40, 300, 0.8, 0.2, 1.0)), 0.13, 0.7)
    roll = paint(d, lambda t, f: hump(110, 1, 0.95)(f) * np.minimum(t / 0.1, 1) * np.exp(-t / (0.95 * np.clip((300 / f) ** 0.35, 0.3, 1.4))), r, 1)
    x += unit(drive(roll, 2)) * 0.8
    n = int(SR * 1.3)
    u = np.arange(n) / n
    f = 210 - 90 * u + 60 * np.sin(2 * np.pi * 1.7 * u + 1) + np.cumsum(r.normal(0, 0.12, n))
    groan = lowpass(signal.sawtooth(2 * np.pi * np.cumsum(f) / SR), 1700) * (0.3 + 0.7 * (np.sin(2 * np.pi * np.cumsum(f / 5.3) / SR) > 0)) * np.sin(np.pi * u) ** 1.3
    add(x, stereo(groan), 0.3, 0.16)
    for _ in range(26):
        at = 0.2 + r.exponential(0.6)
        add(x, metal(0.25, r.uniform(500, 4000), r, 8, r.uniform(0.01, 0.05)) * np.array([r.uniform(0.3, 1), r.uniform(0.3, 1)]), at, 0.16 * np.exp(-at / 1.6))
    return room(drive(fades(x, 0.0003, 1.2), 2.6), r, 1.6, 0.03, 1800, 0.25, 0.4)


if __name__ == "__main__":
    want = sys.argv[2:]
    for n, f in OUT.items():
        if want and not any(w in n for w in want):
            continue
        x = f()
        save(os.path.join(sys.argv[1], n + ".wav"), x)
        print("%-22s %5.2f s" % (n, len(x) / SR), flush=True)
