#!/usr/bin/env python3
"""Gun sounds of the sound revamp: ship guns, what their shots do when they
land, and the ten kinds of gun carried on foot.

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


@gun(-13.0, 3)
def ship_cannon(r, p):
    d = 0.8
    x = unit(blast(d, r, 46 * p, 330 * p, 1.1, 0.085)) * 1.3
    x += metal(d, 118 * p, r, 18, 0.13, 0.82) * 0.4
    add(x, action(r, 0.14, 900 * p, 1.0), 0.1, 0.34)
    return hull(drive(x, 3.0), r, 0.32, 0.9)


@gun(-11.0, 2, 0.4)
def ship_cannon_heavy(r, p):
    d = 1.5
    x = unit(blast(d, r, 31 * p, 190 * p, 1.0, 0.2)) * 1.4
    x += metal(d, 62 * p, r, 20, 0.34, 0.84) * 0.5
    add(x, unit(motor_back(r)), 0.34, 0.2)
    add(x, metal(0.6, 150, r, 16, 0.1, 0.85), 0.78, 0.45)
    return hull(drive(x, 3.4), r, 0.42, 1.6)


def motor_back(r):
    """The recoil cylinder pushing a heavy barrel forward again."""
    d = 0.46
    x = paint(d, lambda t, f: (bell(900, 0.8)(f) + 0.5 * bell(3000, 0.6)(f)) * np.sin(np.pi * np.clip(t / d, 0, 1)), r)
    return unit(x) + stereo(sweep(np.linspace(90, 150, int(SR * d)))) * 0.2


@gun(-13.5, 2)
def ship_scatter(r, p):
    d = 0.8
    x = np.zeros((int(SR * d), 2))
    for i in range(6):
        add(x, unit(blast(0.3, r, 95 * p, 600 * r.uniform(0.8, 1.3), 1.2, 0.03, 0.9)), r.uniform(0, 0.03), 0.4)
    x += unit(blast(d, r, 50, 300, 0.4, 0.09)) * 0.9
    add(x, action(r, 0.2, 800), 0.26, 0.4)
    return hull(drive(x, 2.8), r, 0.3, 0.8)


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


@gun(-16.5, 3)
def ship_distort(r, p):
    d = 0.42
    t = ts(d)
    f = 190 * p + 130 * np.exp(-t / 0.05)
    x = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * np.sign(np.sin(2 * np.pi * np.cumsum(f * 2.73) / SR))
    x = stereo(lowpass(x, 2600)) * decay(d, 0.085, 0.002)[:, None]
    x += sweep(620 * p + 460 * np.sin(2 * np.pi * 47 * t))[:, None] * decay(d, 0.09)[:, None] * 0.55
    x += unit(blast(d, r, 55, 260, 0.3, 0.05)) * 0.8
    return hull(drive(x, 2.0), r, 0.3)


@gun(-13.0, 1, 0.5)
def ship_missile(r, p):
    d = 2.0
    x = np.zeros((int(SR * d), 2))
    add(x, metal(0.4, 190, r, 14, 0.07, 0.85), 0, 0.7)
    add(x, unit(blast(0.8, r, 55, 420, 0.6, 0.1)), 0.09, 1.0)
    fl = paint(d, lambda t, f: (hump(260, 1, 0.8)(f / (0.6 + 1.6 * np.exp(-np.maximum(t - 0.1, 0) / 0.5))) + 0.18 * bell(2600, 0.9)(f)) * np.clip((t - 0.09) / 0.03, 0, 1) * np.exp(-np.maximum(t - 0.1, 0) / 0.55), r, 1)
    x += fades(drive(fl, 2.5), 0.001, 0.7) * 0.9
    return hull(drive(x, 1.8), r, 0.2, 0.8)


# ---------------------------------------------------------- when a shot lands
@gun(-17.5, 3)
def hit_shield(r, p):
    d = 0.75
    t = ts(d)
    x = np.zeros((len(t), 2))
    for f, a, tau in ((620, 1, .16), (931, .7, .14), (1490, .5, .11), (2240, .4, .08), (3370, .3, .06), (5100, .18, .04)):
        q = r.uniform(-0.6, 0.6)
        s = np.sin(2 * np.pi * f * p * t * (1 - 0.03 * t) + 2.2 * np.exp(-t / 0.05) * np.sin(2 * np.pi * f * 0.71 * t)) * np.exp(-t / tau) * a
        x += np.stack([s * (1 - q), s * (1 + q)], 1)
    x += unit(blast(d, r, 80, 500, 0.5, 0.03)) * 0.9
    x += unit(paint(d, lambda t, f: bell(1, 0.7)(f / (1200 + 6000 * np.exp(-t / 0.08))) * np.exp(-t / 0.12), r, 1)) * 0.4
    return room(x, r, 0.6, 0.02, 5000, 0.2, 0.2)


@gun(-15.0, 3)
def hit_hull(r, p):
    d = 0.6
    x = metal(d, 170 * p, r, 22, 0.1, 0.9) * 0.9
    x += unit(blast(d, r, 75, 700, 1.4, 0.03)) * 0.9
    for _ in range(6):
        add(x, metal(0.08, r.uniform(2500, 6000), r, 5, 0.01), r.uniform(0.03, 0.3), r.uniform(0.05, 0.16))
    return room(drive(x, 2.0), r, 0.5, 0.012, 2500, 0.2, 0.2)


@gun(-12.5, 3, 0.35)
def hit_take(r, p):
    """Your own ship, from the inside."""
    d = 1.0
    x = unit(blast(d, r, 40 * p, 230, 0.35, 0.13)) * 1.3
    x += metal(d, 74 * p, r, 18, 0.22, 0.84) * 0.6
    x += lowpass(metal(d, 330 * p, r, 14, 0.12, 0.9), 2200) * 0.3
    for _ in range(9):                                                     # loose things rattle
        add(x, metal(0.06, r.uniform(900, 2600), r, 5, 0.01), 0.08 + r.exponential(0.12), r.uniform(0.04, 0.12))
    return hull(drive(x, 2.6), r, 0.5, 1.2)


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


# ------------------------------------------------------------------- on foot
# Real guns: the crack, the gas, the steel working, and the station answering.
def street(x, r, wet=0.3, d=0.9):
    return room(x, r, d, 0.019, 3000, wet, 0.6, 160)


@gun(-16.0, 3)
def foot_pistol(r, p):
    d = 0.35
    x = unit(blast(d, r, 105 * p, 900 * p, 1.3, 0.03, thump=0.4))
    add(x, action(r, 0.07, 2600 * p), 0.03, 0.2)
    return street(drive(x, 3.0), r, 0.26, 0.8)


@gun(-17.0, 3)
def foot_smg(r, p):
    d = 0.22
    x = unit(blast(d, r, 120 * p, 1150 * p, 1.1, 0.02, thump=0.55))
    add(x, action(r, 0.045, 3000 * p), 0.018, 0.26)
    return street(drive(x, 2.8), r, 0.18, 0.5)


@gun(-15.0, 3)
def foot_rifle(r, p):
    d = 0.4
    x = unit(blast(d, r, 82 * p, 720 * p, 1.5, 0.042, thump=0.55))
    x += unit(paint(d, lambda t, f: bell(3300, 0.6)(f) * np.exp(-t / 0.012), r)) * 0.35
    add(x, action(r, 0.06, 2100 * p), 0.025, 0.24)
    return street(drive(x, 3.4), r, 0.28, 1.0)


@gun(-12.5, 2, 0.35)
def foot_shotgun(r, p):
    d = 0.8
    x = unit(blast(d, r, 52 * p, 430 * p, 1.0, 0.085, 0.8)) * 1.2
    for _ in range(7):
        add(x, unit(blast(0.12, r, 160, 1600, 1, 0.012, 1.0)), r.uniform(0.001, 0.016), 0.16)
    return street(drive(x, 3.8), r, 0.36, 1.3)


@gun(-19.0)
def foot_pump(r, p):
    x = np.zeros((int(SR * 0.62), 2))
    for at, f, g in ((0.0, 1100, 0.7), (0.05, 1700, 0.4), (0.24, 850, 1.0), (0.275, 2100, 0.5)):
        add(x, metal(0.16, f, r, 14, 0.022, 0.88), at, g)
        add(x, stereo(sweep(glide(300, 130, 0.08, 6)) * decay(0.08, 0.018)), at, 0.5 * g)
    for at in (0.02, 0.17):
        add(x, unit(paint(0.1, lambda t, w: bell(2300, 0.8)(w) * np.sin(np.pi * np.clip(t / 0.1, 0, 1)), r)), at, 0.3)
    return street(x, r, 0.1, 0.4)


@gun(-12.5, 2, 0.4)
def foot_dmr(r, p):
    d = 0.7
    x = unit(blast(d, r, 60 * p, 620 * p, 2.0, 0.06, thump=0.55))
    add(x, unit(blast(0.3, r, 150, 2200, 1.5, 0.012)), 0.0, 0.5)
    add(x, action(r, 0.13, 1700 * p), 0.07, 0.2)
    return street(drive(x, 3.8), r, 0.5, 2.2)


@gun(-15.0, 3)
def foot_lmg(r, p):
    d = 0.3
    x = unit(blast(d, r, 68 * p, 560 * p, 1.1, 0.038, thump=0.55))
    add(x, action(r, 0.05, 1500 * p), 0.015, 0.36)
    add(x, metal(0.1, r.uniform(3800, 5200), r, 4, 0.02), 0.05, 0.07)           # the belt
    return street(drive(x, 3.6), r, 0.2, 0.7)


@gun(-13.0, 2, 0.35)
def foot_heavy(r, p):
    d = 0.7
    x = unit(blast(d, r, 58 * p, 520 * p, 1.6, 0.075, thump=0.55)) * 1.1
    add(x, metal(0.5, 640 * p, r, 12, 0.09, 0.85), 0.004, 0.2)
    add(x, action(r, 0.12, 1300 * p), 0.09, 0.22)
    return street(drive(x, 4.0), r, 0.42, 1.6)


@gun(-15.0, 2, 0.35)
def foot_launcher(r, p):
    d = 0.6
    x = stereo(sweep(glide(260 * p, 62, d, 16)) * decay(d, 0.075, 0.002)) * 1.2
    x += unit(paint(d, lambda t, f: bell(330, 0.8)(f) * np.exp(-t / 0.05), r)) * 0.8
    x += metal(d, 205 * p, r, 10, 0.12, 0.7) * 0.35                          # the tube
    add(x, action(r, 0.1, 1200), 0.2, 0.2)
    return street(drive(x, 2.4), r, 0.3, 1.0)


@gun(-15.5, 3)
def foot_plasma(r, p):
    d = 0.5
    x = twang(d, 2600 * p, 130 * p, 0.03, r, 2.2) * decay(d, 0.085)[:, None] * 0.9
    x += unit(paint(d, lambda t, f: bell(1, 0.7)(f / (700 + 5000 * np.exp(-t / 0.05))) * np.exp(-t / 0.11), r, 1)) * 0.6
    x += unit(blast(d, r, 70, 380, 0.5, 0.05)) * 0.8
    return street(drive(x, 2.2), r, 0.3, 0.9)


@gun(-12.5, 2, 0.35)
def foot_rail(r, p):
    d = 1.1
    x = unit(blast(d, r, 55, 1300, 2.4, 0.03))
    x += twang(d, 13000, 170 * p, 0.01, r, 1.4) * decay(d, 0.1)[:, None] * 0.7
    x += metal(d, 740 * p, r, 14, 0.2, 0.86) * 0.2
    return street(drive(x, 3.2), r, 0.45, 1.9)


def clip(r, hits, slide=None):
    x = np.zeros((int(SR * 0.45), 2))
    for at, f, g in hits:
        add(x, metal(0.14, f, r, 13, 0.018, 0.87), at, g)
        add(x, stereo(sweep(glide(420, 170, 0.06, 6)) * decay(0.06, 0.014)), at, 0.6 * g)
    if slide:
        add(x, unit(paint(slide[1], lambda t, w: bell(3000, 0.7)(w) * np.sin(np.pi * np.clip(t / slide[1], 0, 1)), r)), slide[0], 0.35)
    return street(x, r, 0.08, 0.3)


@gun(-21.0)
def foot_mag_out(r, p):
    return clip(r, ((0, 2600, 0.5), (0.1, 1500, 0.8)), (0.02, 0.1))


@gun(-20.0)
def foot_mag_in(r, p):
    return clip(r, ((0.09, 1200, 1.0), (0.125, 2300, 0.7)), (0, 0.1))


@gun(-20.0)
def foot_bolt(r, p):
    return clip(r, ((0, 2000, 0.6), (0.15, 1350, 1.0), (0.17, 3100, 0.4)), (0.03, 0.12))


if __name__ == "__main__":
    want = sys.argv[2:]
    for n, f in OUT.items():
        if want and not any(w in n for w in want):
            continue
        x = f()
        save(os.path.join(sys.argv[1], n + ".wav"), x)
        print("%-22s %5.2f s" % (n, len(x) / SR), flush=True)
