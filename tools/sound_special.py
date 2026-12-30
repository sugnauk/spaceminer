#!/usr/bin/env python3
"""The special guns carried on foot (onfoot/gun_data.gd: one sound for each gun
of a gun house) and what their abilities do (onfoot/gun_tricks.gd). Built from
recordings with the tools of sound_real.py: the shot, the gun's own machinery,
then the steel room round it.

    python3 tools/sound_special.py OUT_DIR [name ...]

What sets a house apart: Kessler and the Gilded Barrel are old steel, Atlas is
heavy and tidy, Rustbanner is workshop tools, the Vharr guns are alive, Umbra's
are real silenced guns, WarTech's are too big for the room, Optimus runs on
hydraulics, Helix on current, Corvane is crisp and dry.
"""
import sys
import sound_real
from sound_real import *

OUT = {}


def collect(out):
    """sound_real.make, but into a list of sounds of another file."""
    def make(db, takes=1, win=0.25):
        def wrap(fn):
            before = set(sound_real.OUT)
            sound_real.make(db, takes, win)(fn)
            for n in [n for n in sound_real.OUT if n not in before]:
                out[n] = sound_real.OUT.pop(n)
            return fn
        return wrap
    return make


make = collect(OUT)


def wet(name, rate=1.0, low=0.0, high=-3.0, hold=0.2, tau=0.1):
    """Something soft and full of fluid."""
    return tilt(cut(play(src(name), rate), hold, tau), low, high, 1200)


def grain(x, up=0.03, tau=0.13, hold=0.08):
    """One piece of a jet or a beam. The game lays them over each other for as
    long as you hold the trigger, so they swell in and out with no edge."""
    t = ts(len(x) / SR)[:len(x), None]
    return x[:len(t)] * np.minimum(t / up, 1) * np.exp(-np.maximum(t - hold, 0) / tau) * np.minimum((len(t) / SR - t) / 0.08, 1)


def some(name, d, rate, r, band=None):
    """Any d seconds of a steady recording: no two pieces alike."""
    x = loop(src(name), int(SR * d), rate, r)
    return x if band is None else highpass(lowpass(x, band[1]), band[0])


def quiet(name, rate, r, body=3400, hold=0.03, tau=0.03):
    """A real silenced shot. At the muzzle it is all hiss: worn down here to
    the cough that is left a step away."""
    x = unit(cut(play(src(name), rate), hold, tau))
    return tilt(lowpass(x, body, 1), 5, 0, 700)


# ------------------------------------------------------- Kessler, Atlas
@make(-12.5, 2)
def foot_lever(r, i):
    """Lever rifle: the shot, then the lever thrown down and back."""
    p = (1, 0.96)[i]
    x = mix(1.0, (shot("w94_" + "ab"[i], 0.92 * p, 0.045, 0.075, 2.6, 1), 0, 1), (shot("marlin_a", 0.72 * p, 0.05, 0.08, 1.6, 3, -6), 0.001, 0.45),
            (thump(120, 52, 0.22, 0.06), 0.001, 0.45), (tilt(play(src("lever"), 1.35), 4, -3), 0.17, 0.3), (steel("breech", 1.2, 0.05, 0.04), 0.3, 0.12))
    return deck(x, 0.25, 1.1)


@make(-14, 3)
def foot_slab(r, i):
    """A service pistol with too much steel in it: a flat, square crack and a
    slide that weighs something."""
    p = (1, 1.03, 0.96)[i]
    x = mix(0.55, (shot(("1911_a", "1911_b", "1911_a")[i], 0.8 * p, 0.035, 0.05, 2.6, 1), 0, 1), (shot("sw_a", 0.85 * p, 0.03, 0.05, 1.6, 2, -5), 0.001, 0.4),
            (thump(135, 58, 0.16, 0.04), 0.001, 0.45), (steel("1911_slide", 0.74 * p, 0.05, 0.03), 0.05, 0.3), (steel("breech", 1.0 * p, 0.04, 0.03), 0.085, 0.14))
    return deck(x, 0.2, 0.75)


@make(-13.5, 3)
def foot_battle(r, i):
    p = (1, 0.965, 1.03)[i]
    x = mix(0.5, (shot("sks_" + "abc"[i], 0.86 * p, 0.035, 0.05, 2.6, 1), 0, 1), (shot("s17_a", 0.7 * p, 0.03, 0.05, 1.5, 3, -7), 0.001, 0.4),
            (thump(122, 55, 0.16, 0.042), 0.001, 0.45), (steel("ar_bolt", 0.85 * p, 0.04, 0.03), 0.045, 0.2))
    return deck(x, 0.22, 0.85)


@make(-12.5, 3)
def foot_drum(r, i):
    """Automatic shotgun: the shot, and the drum coming round."""
    p = (1, 1.03, 0.96)[i]
    x = mix(0.6, (shot("moss_" + "aba"[i], 0.88 * p, 0.04, 0.06, 2.6, 2), 0, 1), (shot("m12_a", 0.72 * p, 0.04, 0.06, 1.5, 3, -7), 0.002, 0.45),
            (thump(112, 47, 0.2, 0.055), 0.001, 0.5), (steel("breech", 0.82 * p, 0.05, 0.04), 0.085, 0.28), (steel("ratchet", 0.7 * p, 0.07, 0.03), 0.13, 0.12))
    return deck(x, 0.22, 0.85)


@make(-10.5, 2, 0.4)
def foot_siege(r, i):
    """One man's cannon: the shot, the shove, the breech dropping open."""
    p = (1, 0.95)[i]
    x = mix(1.5, (shot("arisaka", 0.5 * p, 0.08, 0.12, 3.0, 2), 0, 1), (cut(play(src("cannon_1"), 0.72 * p), 0.15, 0.18), 0.003, 0.5), (shot("m12_a", 0.46 * p, 0.08, 0.15, 2.0, 3, -4), 0.003, 0.6),
            (thump(88, 34, 0.7, 0.18), 0.001, 0.8), (steel("plate_b", 0.62 * p, 0.08, 0.1), 0.02, 0.22), (cut(src("hiss"), 0.1, 0.12), 0.34, 0.07), (steel("breech", 0.5 * p, 0.12, 0.07), 0.52, 0.24))
    return deck(x, 0.34, 1.7, size=0.012, bright=3000)


# ------------------------------------------------------------ Rustbanner
@make(-11.5, 2)
def foot_sawn(r, i):
    """Both barrels, not quite together, out of something loose."""
    p = (1, 0.96)[i]
    x = mix(0.8, (shot("daly_a", 0.86 * p, 0.05, 0.08, 3.0, 2), 0, 1), (shot("nova_b", 0.9 * p, 0.05, 0.08, 2.4, 1), 0.011, 0.85), (thump(115, 44, 0.28, 0.08), 0.001, 0.6),
            (steel("sheet", 1.1 * p, 0.05, 0.05), 0.006, 0.2), (steel("rattle", 0.9 * p, 0.12, 0.08), 0.04, 0.1))
    return deck(x, 0.28, 1.15)


@make(-15, 3)
def foot_rivet(r, i):
    """Rivet gun: the ram meets the head, the steel answers, the air lets go."""
    p = (1, 1.05, 0.95)[i]
    x = mix(0.42, (shot("m45_" + "abc"[i], 0.72 * p, 0.012, 0.02, 2.4, 2, -5), 0, 0.7), (steel(("knock_a", "knock_b", "plate_c")[i], 0.95 * p, 0.04, 0.04), 0.001, 0.85), (steel("hammer_steel", 0.8 * p, 0.05, 0.04), 0.002, 0.28),
            (thump(155, 72, 0.1, 0.025), 0, 0.55), (cut(play(src("puff"), 1.2 * p), 0.03, 0.05), 0.03, 0.24))
    return deck(x, 0.17, 0.5)


@make(-19, 4, 0.3)
def foot_flame(r, i):
    """A piece of burning fuel under pressure: the roar low down, the tearing
    edge of it on top."""
    d = 0.55
    low = some("rumble", d, 1.5 + 0.1 * i, r, (45, 420)); body = some("burn", d, 1.25, r, (90, 2600)); lick = play(src(("fire_a", "fire_b", "fire_c", "fire_b")[i])[int(SR * (0.1, 0.35, 0.15, 0.8)[i]):], 0.78)
    x = mix(d, (low, 0, 0.75), (body, 0, 0.5), (lowpass(fit(lick, int(SR * d)), 5200, 1), 0, 0.55), (some("gas", d, 0.7, r, (300, 5000)), 0, 0.22))
    return tilt(place(grain(drive(x, 1.8), 0.045, 0.14, 0.12), 0.12, 0.4), 2, 0)


@make(-14.5, 2)
def foot_saw(r, i):
    """The arm lets go, the blade sings away."""
    p = (1, 0.94)[i]; n = int(SR * 0.75); t = ts(0.75)[:n]
    fly = loop(src("blade_wobble"), n, (1.5 - 0.35 * t / 0.75) * p, None) * np.exp(-t / 0.2)[:, None]
    air = loop(src("gas"), n, 1.1, r) * (np.exp(-t / 0.18) * (0.55 + 0.45 * np.sin(6.283 * np.cumsum(38 - 14 * t) / SR)))[:, None]
    x = mix(0.8, (steel("slam", 1.05 * p, 0.05, 0.05), 0, 0.8), (steel("breech", 0.75 * p, 0.05, 0.04), 0.002, 0.5), (thump(130, 58, 0.16, 0.04), 0, 0.5),
            (cut(play(src("blade_twang"), 1.45 * p), 0.05, 0.16), 0.008, 0.22), (steel("blade_out", 0.8 * p, 0.1, 0.06), 0.004, 0.4), (fly, 0.02, 0.16), (air, 0.01, 0.2))
    return deck(x, 0.24, 0.9)


# ----------------------------------------------------------------- Vharr
@make(-15, 3)
def foot_spit(r, i):
    """A small animal clearing its throat at somebody."""
    p = (1, 1.07, 0.93)[i]
    x = mix(0.5, (wet(("spit_b", "spit_a", "spit_b")[i], 0.72 * p, 3, -4, 0.1, 0.06), 0, 0.85), (wet(("wet_a", "wet_c", "wet_b")[i], 0.8 * p, 2, -4), 0.002, 0.6),
            (thump(210, 85, 0.13, 0.03), 0, 0.6), (tilt(play(src("growl_a"), 2.1 * p)[:int(SR * 0.2)], 0, 3), 0.0, 0.25), (wet("mud", 1.2 * p, 0, -4, 0.05, 0.05), 0.05, 0.25))
    return deck(x, 0.15, 0.5, 2)


@make(-17, 3)
def foot_needle(r, i):
    """Muscle snapping a spine out: a tick of bone and a wet flick."""
    p = (1, 1.06, 0.95)[i]
    x = mix(0.22, (cut(play(src("bone_c"), 1.0 * p), 0.02, 0.02), 0, 0.6), (wet(("wet_c", "wet_d", "wet_a")[i], 1.5 * p, 0, 0, 0.03, 0.03), 0, 0.6), (quiet("sup22_" + "abc"[i], 0.95 * p, r, 5000, 0.01, 0.02), 0, 0.6),
            (thump(230, 110, 0.07, 0.016), 0, 0.5))
    return deck(x, 0.13, 0.35, 3)


@make(-12.5, 2)
def foot_bone(r, i):
    """A chest full of spikes let go at once: ribs cracking open, meat behind it."""
    p = (1, 0.94)[i]
    x = mix(0.85, (lowpass(shot("m12_a", 0.62 * p, 0.04, 0.07, 2.2, 2), 2400), 0, 0.85), (steel("bone_a", 0.72 * p, 0.12, 0.08), 0.0, 0.8), (steel("bone_b", 0.62 * p, 0.12, 0.1), 0.012, 0.6),
            (thump(108, 44, 0.26, 0.07), 0, 0.65), (wet("rip", 0.75 * p, 2, -3, 0.1, 0.08), 0.03, 0.35), (tilt(play(src("growl_b"), 1.5 * p)[:int(SR * 0.45)] * np.exp(-ts(0.45) / 0.15)[:, None], 0, 3), 0.02, 0.35))
    return deck(x, 0.24, 0.9)


@make(-14.5, 2)
def foot_grub(r, i):
    """Brought up, and dropped out."""
    p = (1, 0.93)[i]
    x = mix(0.85, (wet("wet_c", 0.55 * p, 3, -3, 0.22, 0.1), 0, 0.8), (wet("rip", 0.55 * p, 3, -4, 0.15, 0.1), 0.02, 0.45), (thump(125, 48, 0.3, 0.08), 0.015, 0.75),
            (tilt(play(src("growl_a"), 1.25 * p)[:int(SR * 0.6)] * np.exp(-ts(0.6) / 0.16)[:, None], 0, 4), 0, 0.5), (wet("splash", 0.9 * p, 0, -4, 0.12, 0.08), 0.1, 0.25))
    return deck(x, 0.2, 0.7, 3)


@make(-14.5, 3)
def foot_maw(r, i):
    """A big throat barking, over and over."""
    p = (1, 1.05, 0.95)[i]
    bark = play(src("growl_a")[int(SR * (0.05, 0.4, 0.75)[i]):], 1.35 * p)[:int(SR * 0.3)] * np.exp(-ts(0.3) / 0.06)[:, None]
    x = mix(0.45, (drive(tilt(bark, 0, 8), 3), 0, 0.6), (lowpass(shot("sks_" + "abc"[i], 0.55 * p, 0.03, 0.04, 2.2, 2), 1900), 0, 0.75), (wet(("wet_a", "wet_d", "wet_b")[i], 0.75 * p, 0, -2, 0.08, 0.05), 0.004, 0.55),
            (thump(140, 56, 0.17, 0.045), 0, 0.6))
    return deck(x, 0.16, 0.55, 4)


# ------------------------------------------------------ the Gilded Barrel
def ping(name="knife_tap", rate=1.0, tau=0.14):
    """Fine steel left ringing by the shot. Real metal, kept low in the mix."""
    x = play(src(name), rate)
    return x * np.exp(-ts(len(x) / SR)[:len(x)] / tau)[:, None]


@make(-12.5, 2)
def foot_royal(r, i):
    """A big old revolver: the shot, the frame ringing, the next chamber
    turning into place."""
    p = (1, 0.96)[i]
    x = mix(0.85, (shot("sw_" + "ab"[i], 0.78 * p, 0.045, 0.07, 2.8, 1), 0, 1), (shot("marlin_b", 0.8 * p, 0.045, 0.07, 1.6, 2, -5), 0.001, 0.5), (thump(125, 52, 0.22, 0.06), 0.001, 0.5),
            (ping("knife_tap", 0.62 * p, 0.12), 0.004, 0.16), (steel("cylinder", 0.85, 0.15, 0.06), 0.2, 0.16), (steel("revolver", 0.95, 0.05, 0.04), 0.33, 0.12))
    return deck(x, 0.25, 1.05)


@make(-14, 3)
def foot_king(r, i):
    p = (1, 1.04, 0.95)[i]
    x = mix(0.45, (shot("bersa_" + "aba"[i], 0.84 * p, 0.03, 0.045, 2.6, 1), 0, 1), (shot("1911_b", 0.72 * p, 0.03, 0.05, 1.5, 3, -6), 0.001, 0.4), (thump(135, 60, 0.14, 0.036), 0.001, 0.45),
            (steel("revolver", 1.2 * p, 0.04, 0.03), 0.045, 0.14))
    return deck(x, 0.2, 0.75)


@make(-10.5, 1, 0.35)
def foot_kings(r, i):
    """All six barrels: a ragged tear, not one bang."""
    x = np.zeros((int(SR * 1.2), 2)); at = 0.0
    for k in range(6):
        add(x, shot(("bersa_a", "1911_a", "bersa_b", "sw_a", "1911_b", "sw_b")[k], r.uniform(0.74, 0.9), 0.045, 0.07, 2.6, 1), at, 0.9)
        at += r.uniform(0.011, 0.021)
    x = mix(1.2, (x, 0, 1), (thump(105, 42, 0.36, 0.1), 0.003, 0.4), (steel("cylinder", 0.75, 0.15, 0.08), 0.34, 0.1))
    return deck(drive(x, 1.6), 0.3, 1.3)


@make(-15, 3)
def foot_jade(r, i):
    """A light carbine, finely made: quick, narrow, a clean bolt."""
    p = (1, 1.035, 0.97)[i]
    x = mix(0.42, (shot("mk3_" + "aba"[i], 0.8 * p, 0.022, 0.035, 2.2, 1), 0, 0.8), (shot("blk_" + "aba"[i], 1.12 * p, 0.025, 0.035, 2.0), 0, 0.8), (thump(150, 72, 0.11, 0.026), 0.001, 0.35),
            (steel("ar_bolt", 1.45 * p, 0.025, 0.02), 0.035, 0.22), (ping("knife_tap", 0.9 * p, 0.05), 0.003, 0.07))
    return deck(x, 0.18, 0.65)


@make(-11.5, 2, 0.3)
def foot_odds(r, i):
    """The long rifle: a whip crack, and a barrel as long as a man ringing."""
    p = (1, 0.96)[i]
    x = mix(1.1, (shot("tikka_" + "ab"[i], 0.9 * p, 0.05, 0.09, 3.0), 0, 1), (shot("s17_" + "ab"[i], 0.7 * p, 0.06, 0.13, 2.0, 3, -3), 0.001, 0.65), (thump(105, 42, 0.32, 0.09), 0.001, 0.5),
            (ping("knife_tap", 0.45 * p, 0.2), 0.004, 0.11), (steel("hammer", 0.6, 0.05, 0.03), 0.36, 0.05))
    return deck(x, 0.36, 1.8, size=0.014, bright=4400)


@make(-11, 2, 0.4)
def foot_dragon(r, i):
    """Blunderbuss: a fat, slow blast, and the fire rolling out after it."""
    p = (1, 0.95)[i]
    f = tilt(play(src(("fire_b", "fire_a")[i]), 0.6 * p), 6, -3)
    x = mix(1.35, (shot("m12_a", 0.6 * p, 0.06, 0.1, 2.8, 2), 0, 1), (shot("nova_b", 0.66 * p, 0.06, 0.1, 1.8, 2, -3), 0.004, 0.6), (thump(96, 38, 0.45, 0.12), 0.001, 0.7),
            (lowpass(fit(f, int(SR * 1.2)), 3800, 1) * np.minimum(ts(1.2) / 0.05, 1)[:, None] * np.exp(-ts(1.2) / 0.32)[:, None], 0.03, 0.6), (some("rumble", 1.0, 1.3, r, (40, 400)) * np.exp(-ts(1.0) / 0.25)[:, None], 0.03, 0.5))
    return deck(x, 0.27, 1.2, 3)


# ----------------------------------------------------------------- Umbra
@make(-18.5, 3)
def foot_hush(r, i):
    """A real silenced 9 mm: a cough and the slide."""
    p = (1, 1.04, 0.96)[i]
    x = mix(0.4, (quiet("sup9_" + "abc"[i], 0.72 * p, r), 0, 1), (thump(165, 80, 0.09, 0.02), 0, 0.36), (steel("1911_slide", 1.15 * p, 0.03, 0.02), 0.03, 0.32))
    return deck(x, 0.1, 0.4, 0)


@make(-19, 3)
def foot_patter(r, i):
    """Soft and very fast: mostly the bolt running."""
    p = (1, 1.05, 0.95)[i]
    x = mix(0.24, (quiet("sup22_" + "abc"[i], 0.8 * p, r, 3400, 0.012, 0.016), 0, 1), (thump(185, 95, 0.06, 0.013), 0, 0.3), (steel("smg_bolt", 1.25 * p, 0.018, 0.014), 0.018, 0.3))
    return deck(x, 0.09, 0.3, 0)


@make(-15.5, 2)
def foot_hex(r, i):
    """A silenced shot with something foul on the end of it, sagging."""
    p = (1, 0.94)[i]; d = 0.6; n = int(SR * d); t = ts(d)[:n]
    sag = loop(src("em_low"), n, p * (0.95 - 0.5 * (1 - np.exp(-t / 0.13))), r) * (np.minimum(t / 0.008, 1) * np.exp(-t / 0.13))[:, None]
    x = mix(0.7, (quiet("sup300_" + "ab"[i], 0.62 * p, r, 2200, 0.04, 0.05), 0, 0.85), (thump(140, 46, 0.3, 0.08), 0, 0.75), (drive(highpass(sag, 90), 2.5), 0.004, 0.45), (steel("ak_bolt", 1.1 * p, 0.03, 0.03), 0.07, 0.12))
    return deck(x, 0.24, 0.9, 1, bright=2400)


@make(-15.5, 2)
def foot_bow(r, i):
    """Crossbow: steel limbs slapping home, the string, the bolt gone."""
    p = (1, 0.95)[i]
    x = mix(0.65, (steel("wood_hit", 0.85 * p, 0.04, 0.04), 0, 0.8), (thump(150, 74, 0.12, 0.03), 0, 0.6), (cut(play(src("blade_twang"), 0.52 * p), 0.02, 0.06), 0, 0.42), (steel("spring", 1.2 * p, 0.05, 0.05), 0.002, 0.25),
            (tilt(play(src("swish"), 1.5 * p), 0, 2), 0.004, 0.3), (steel("hammer", 0.7, 0.03, 0.02), 0, 0.2))
    return deck(x, 0.13, 0.5, 2)


@make(-14.5, 2)
def foot_night(r, i):
    """A heavy rifle with the noise kept in: a deep shove and a bolt."""
    p = (1, 0.95)[i]
    x = mix(0.75, (quiet("sup300_" + "ab"[i], 0.55 * p, r, 2000, 0.05, 0.06), 0, 1), (lowpass(shot("mosin_a", 0.55 * p, 0.03, 0.06, 1.8, 3), 700), 0, 0.7), (thump(118, 44, 0.3, 0.085), 0, 0.85), (steel("ar_bolt", 0.72 * p, 0.05, 0.04), 0.1, 0.16))
    return deck(x, 0.2, 0.9, 1, bright=2200)


# --------------------------------------------------------------- WarTech
@make(-12.5, 2)
def foot_knuckle(r, i):
    p = (1, 0.96)[i]
    x = mix(0.65, (shot("sw_" + "ba"[i], 0.62 * p, 0.045, 0.06, 3.2, 2), 0, 1), (shot("nova_b", 0.8 * p, 0.035, 0.05, 2.0, 2, -4), 0.001, 0.6), (thump(118, 44, 0.26, 0.07), 0, 0.75), (steel("slam", 0.95 * p, 0.04, 0.05), 0.03, 0.2))
    return deck(x, 0.24, 0.9)


@make(-13, 3)
def foot_warhound(r, i):
    p = (1, 0.96, 1.035)[i]
    x = mix(0.5, (shot("ak_" + "abc"[i], 0.7 * p, 0.04, 0.05, 3.0, 2), 0, 1), (shot("mosin_a", 0.66 * p, 0.035, 0.05, 1.7, 3, -6), 0.001, 0.5), (thump(115, 47, 0.18, 0.05), 0.001, 0.6), (steel("breech", 0.95 * p, 0.05, 0.04), 0.07, 0.26))
    return deck(x, 0.2, 0.8)


@make(-11.5, 2)
def foot_ironclad(r, i):
    """A shotgun fired from behind a steel plate, which takes it personally."""
    p = (1, 0.96)[i]
    x = mix(0.9, (shot("m12_a", 0.68 * p, 0.05, 0.08, 3.0, 2), 0, 1), (shot("moss_" + "ab"[i], 0.76 * p, 0.05, 0.07, 2.0, 2, -2), 0.002, 0.6), (thump(105, 42, 0.32, 0.09), 0.001, 0.65),
            (steel("plate_b", 0.72 * p, 0.12, 0.12), 0.005, 0.34), (steel("sheet", 0.7 * p, 0.08, 0.08), 0.008, 0.2))
    return deck(x, 0.27, 1.1)


@make(-12.5, 2, 0.5)
def foot_rockets(r, i):
    """Three tubes, one after the other, each one lighting and leaving."""
    x = np.zeros((int(SR * 1.7), 2)); d = 1.2; n = int(SR * d); t = ts(d)[:n]
    for k in range(3):
        p = (1, 1.06, 0.94)[(k + i) % 3]
        run = loop(src("fly"), n, p * (0.7 + 0.75 * np.exp(-t / 0.22)), r) * (np.minimum(t / 0.012, 1) * np.exp(-np.maximum(t - 0.05, 0) / 0.2))[:, None]
        one = mix(d, (lowpass(shot("m12_a", 0.62 * p, 0.03, 0.05, 2.0, 2), 3000), 0, 0.7), (thump(135, 50, 0.24, 0.06), 0, 0.7), (cut(play(src("rocket"), 0.95 * p), 0.12, 0.16), 0.012, 0.8), (drive(run, 2), 0.015, 0.55), (some("crackle", 0.8, 0.9, r) * np.exp(-ts(0.8) / 0.18)[:, None], 0.02, 0.25))
        q = (-0.35, 0.35, 0)[k]
        add(x, one * np.array([1 - q, 1 + q]), 0.092 * k, 0.9 - 0.08 * k)
    return deck(drive(x, 1.7), 0.26, 1.1, 3)


# --------------------------------------------------------------- Optimus
@make(-21, 4, 0.3)
def foot_weld(r, i):
    """An arc that has caught: mains hum and spatter."""
    d = 0.34
    hum = highpass(some("em_buzz", d, 0.5, r), 80); spit = some("crackle", d, 1.25, r, (900, 9000)); fizz = some("em_ticks", d, 0.8, r, (1500, 8000))
    x = mix(d, (drive(lowpass(hum, 2600), 3), 0, 0.7), (spit, 0, 0.6), (fizz, 0, 0.25), (some("burn", d, 1.6, r, (90, 900)), 0, 0.35))
    return place(grain(drive(x, 1.6), 0.03, 0.09, 0.08), 0.1, 0.25)


@make(-11.5, 2)
def foot_ram(r, i):
    """The ram goes: a ton of steel stopped dead, and pressure falling off."""
    p = (1, 0.95)[i]
    x = mix(1.0, (steel("slam", 0.62 * p, 0.08, 0.1), 0, 0.9), (shot("m12_a", 0.55 * p, 0.04, 0.06, 2.4, 3, -4), 0, 0.8), (steel("plate_b", 0.55 * p, 0.1, 0.12), 0.004, 0.5), (steel("big_thump", 0.9 * p, 0.1, 0.1), 0, 0.4), (thump(95, 36, 0.4, 0.11), 0, 0.85),
            (cut(play(src("hiss"), 0.75), 0.12, 0.13), 0.07, 0.2), (steel("breech", 0.6 * p, 0.1, 0.06), 0.36, 0.16))
    return deck(x, 0.27, 1.0, 4)


@make(-19, 1, 0.3)
def foot_wind(r, i):
    """Loading the ram, 0.65 s: the pump takes the load and climbs, pawl by
    pawl, and the catch drops in."""
    d = 0.66; n = int(SR * d); u = ts(d)[:n] / d
    pump = loop(src("hydraulic"), n, 0.36 + 0.4 * u ** 1.4, r) * (0.35 + 0.65 * u)[:, None] * np.minimum(u / 0.06, 1)[:, None]
    teeth = loop(src("ratchet"), n, 0.5 + 0.35 * u, r) * (0.4 + 0.6 * u)[:, None]
    x = mix(0.85, (steel("breech", 0.8, 0.05, 0.04), 0, 0.35), (pump, 0.02, 0.5), (loop(src("gear"), n, 0.6 + 0.5 * u, r) * (0.3 + 0.7 * u)[:, None], 0.02, 0.4), (tilt(teeth, 4, -5), 0.05, 0.28), (steel("ar_bolt", 0.6, 0.06, 0.04), 0.6, 0.65))
    return deck(x, 0.15, 0.5, 0)


@make(-15, 2)
def foot_sapper(r, i):
    """A charge pushed out of a tube, and its magnet waking up."""
    p = (1, 0.95)[i]
    x = mix(0.55, (lowpass(shot("m12_a", 0.6 * p, 0.03, 0.04, 1.8), 1900), 0, 0.8), (thump(165, 60, 0.2, 0.05), 0, 0.8), (steel("cannon_2", 1.0 * p, 0.04, 0.05), 0.001, 0.35), (cut(src("puff"), 0.05, 0.05), 0.015, 0.18), (steel("button", 0.9 * p, 0.05, 0.04), 0.13, 0.22))
    return deck(x, 0.2, 0.7, 3)


# ----------------------------------------------------------------- Helix
@make(-15.5, 3)
def foot_volt(r, i):
    """A capacitor emptied into the air: a hard snap, a short sizzle."""
    p = (1, 1.05, 0.95)[i]
    x = mix(0.35, (shot("mk3_" + "aba"[i], 0.95 * p, 0.012, 0.018, 2.6, 0, 0), 0, 0.7), (drive(zap("em_coil", 0.28, 0.045, 1.0 * p, r, 0.45, 160), 3), 0.001, 0.7), (drive(zap("em_tear", 0.2, 0.03, 1.2 * p, r), 2), 0.001, 0.35),
            (thump(200, 80, 0.12, 0.028), 0, 0.55), (zap("em_ticks", 0.3, 0.06, 1.2, r, 0, 900), 0.015, 0.2))
    return deck(x, 0.18, 0.6)


@make(-15.5, 3)
def foot_echo(r, i):
    """The shot, and the shot again, thinner."""
    p = (1, 1.04, 0.96)[i]
    one = mix(0.3, (shot("blk_" + "aba"[i], 0.85 * p, 0.02, 0.03, 2.0, 1), 0, 0.8), (drive(zap("em_coil", 0.25, 0.04, 0.8 * p, r, 0.4, 140), 2.5), 0.001, 0.5), (thump(170, 72, 0.13, 0.03), 0, 0.5))
    x = mix(0.5, (one, 0, 1), (tilt(play(one, 1.12), -5, 0), 0.085, 0.42), (steel("ar_bolt", 1.3 * p, 0.02, 0.02), 0.04, 0.1))
    return deck(x, 0.24, 0.8)


@make(-20.5, 4, 0.3)
def foot_frost(r, i):
    """Cold gas under pressure, and the air in front of it freezing."""
    d = 0.5
    ice = play(src(("glass_a", "glass_b")[i % 2]), 1.0 + 0.06 * i)[int(SR * 0.06 * (1 + i)):]
    x = mix(d, (some("gas", d, 0.85, r, (250, 7000)), 0, 0.7), (some("rumble", d, 1.8, r, (90, 900)), 0, 0.35), (some("burn", d, 0.9, r, (60, 420)), 0, 0.4), (cut(ice, 0.1, 0.1), 0.05, 0.14))
    return place(grain(x, 0.05, 0.12, 0.12), 0.14, 0.4)


@make(-12.5, 2, 0.3)
def foot_prism(r, i):
    """A lens gun: the bank dumps, the beam cracks the air, the glass sings."""
    p = (1, 0.96)[i]
    x = mix(0.95, (shot("tikka_a", 1.1 * p, 0.03, 0.045, 2.6), 0, 0.85), (drive(zap("em_buzz", 0.5, 0.08, 1.05 * p, r, 0.5), 2.5), 0.001, 0.5), (thump(135, 50, 0.24, 0.06), 0, 0.6),
            (ping("glass_c", 0.55 * p, 0.2), 0.006, 0.2), (zap("em_ticks", 0.5, 0.15, 1.1, r), 0.04, 0.14), (steel("button", 0.7, 0.05, 0.04), 0.27, 0.1))
    return deck(x, 0.27, 1.1)


@make(-19, 4, 0.3)
def foot_coil(r, i):
    """Lightning on a lead: it never crackles the same way twice."""
    d = 0.3; n = int(SR * d)
    snap = some("crackle", d, 0.95 + 0.08 * i, r); tear = highpass(some("em_tear", d, 1.0 + 0.1 * i, r), 200); base = highpass(some("em_buzz", d, 0.42, r), 70)
    gate = lowpass((r.random(int(d * 70) + 1) < 0.6).repeat(int(SR / 70) + 1)[:n].astype(float), 700)[:, None]
    x = mix(d, (snap, 0, 0.75), (drive(tear, 3) * gate, 0, 0.55), (drive(lowpass(base, 1800), 3), 0, 0.5))
    return place(grain(drive(x, 2), 0.012, 0.08, 0.07), 0.16, 0.35)


# --------------------------------------------------------------- Corvane
@make(-12.5, 2, 0.3)
def foot_duel(r, i):
    """Duelling pistol: one dry crack in a quiet room, then the room."""
    p = (1, 0.97)[i]
    x = mix(0.7, (shot("s17_" + "ab"[i], 1.12 * p, 0.025, 0.045, 2.6), 0, 1), (shot("bersa_a", 0.92 * p, 0.025, 0.045, 1.8, 2, -2), 0.001, 0.5), (thump(130, 58, 0.18, 0.045), 0.001, 0.4), (steel("hammer", 0.55 * p, 0.04, 0.03), 0.24, 0.09))
    return deck(x, 0.36, 1.35, size=0.012, bright=5000)


@make(-14.5, 3)
def foot_verdict(r, i):
    p = (1, 1.03, 0.97)[i]
    x = mix(0.42, (shot(("ar_a", "ar_b", "ar_a")[i], 1.1 * p, 0.028, 0.035, 2.4), 0, 1), (shot("mk3_" + "aba"[i], 0.72 * p, 0.02, 0.03, 1.5, 2, -3), 0.001, 0.35), (thump(140, 66, 0.12, 0.03), 0.001, 0.38), (steel("ar_bolt", 1.35 * p, 0.025, 0.02), 0.04, 0.15))
    return deck(x, 0.21, 0.8, size=0.009, bright=4600)


@make(-11.5, 2)
def foot_gavel(r, i):
    """One heavy slug: all weight, very little spray."""
    p = (1, 0.96)[i]
    x = mix(0.9, (shot("daly_a", 0.7 * p, 0.045, 0.07, 3.0, 2), 0, 1), (shot("s17_a", 0.62 * p, 0.05, 0.09, 2.0, 3, -3), 0.001, 0.6), (thump(102, 40, 0.34, 0.095), 0.001, 0.75), (steel("knock_c", 0.8 * p, 0.05, 0.05), 0.004, 0.2))
    return deck(x, 0.3, 1.3, size=0.011)


@make(-18, 3)
def foot_jar(r, i):
    """A silenced carbine: crisper than Umbra's, with a clean light bolt."""
    p = (1, 1.04, 0.96)[i]
    x = mix(0.35, (quiet("sup300_" + "aba"[i], 0.85 * p, r, 4200, 0.022, 0.028), 0, 1), (thump(160, 82, 0.09, 0.02), 0, 0.32), (steel("ar_bolt", 1.4 * p, 0.022, 0.018), 0.03, 0.26))
    return deck(x, 0.12, 0.45, 1)


# ------------------------------------------------- what the abilities do
@make(-19)
def foot_lucky(r, i):
    """The good shot: a hard, bright knock of steel on steel."""
    return deck(mix(0.5, (steel("hammer_steel", 0.85, 0.08, 0.06), 0, 0.8), (ping("knife_tap", 0.8, 0.09), 0.002, 0.45), (steel("knock_a", 1.4, 0.03, 0.03), 0, 0.4)), 0.16, 0.6, 0)


@make(-18.5)
def foot_catch(r, i):
    """Something of yours back in your glove, or sticking where it landed."""
    return deck(mix(0.4, (steel("knock_b", 1.15, 0.04, 0.04), 0, 0.8), (steel("button", 0.8, 0.05, 0.03), 0.012, 0.4), (thump(170, 90, 0.07, 0.018), 0, 0.4), (steel("blade_out", 1.2, 0.05, 0.04), 0, 0.25)), 0.13, 0.45, 0)


@make(-16.5, 2)
def foot_clang(r, i):
    p = (1, 1.07)[i]
    return deck(mix(0.7, (steel(("plate_a", "plate_c")[i], 1.05 * p, 0.12, 0.1), 0, 0.85), (steel("sheet", 0.95 * p, 0.05, 0.06), 0.002, 0.45), (thump(150, 70, 0.1, 0.025), 0, 0.35), (ping("knife_tap", 0.7 * p, 0.1), 0, 0.14)), 0.24, 0.8, 1)


@make(-21)
def foot_mark(r, i):
    """The sight locking on: two small relays."""
    return deck(mix(0.25, (steel("button", 1.7, 0.02, 0.015), 0, 0.8), (steel("hammer", 0.9, 0.02, 0.015), 0.055, 0.6), (steel("button", 2.0, 0.02, 0.015), 0.055, 0.6)), 0.07, 0.25, 0)


@make(-15.5, 2)
def foot_nail(r, i):
    """Going in, and holding."""
    p = (1, 0.94)[i]
    return deck(mix(0.45, (steel("thunk", 0.9 * p, 0.05, 0.05), 0, 0.8), (steel("hammer_steel", 0.7 * p, 0.05, 0.04), 0, 0.5), (steel("wood_hit", 0.7 * p, 0.04, 0.04), 0, 0.4), (thump(140, 58, 0.15, 0.04), 0, 0.7)), 0.16, 0.5, 1)


@make(-14, 2)
def foot_pop(r, i):
    """Something swollen giving way."""
    p = (1, 0.92)[i]
    return deck(mix(0.7, (lowpass(shot("nova_b", 0.6 * p, 0.02, 0.035, 2.0, 2), 1800), 0, 0.7), (wet("rip", 0.8 * p, 0, 0, 0.12, 0.08), 0, 0.8), (wet("splash", 1.1 * p, 0, 0, 0.12, 0.08), 0.015, 0.5), (thump(160, 52, 0.2, 0.05), 0, 0.7), (wet("mud", 1.0, 0, -3, 0.2, 0.1), 0.09, 0.25)), 0.18, 0.6, 2)


@make(-16.5)
def foot_gulp(r, i):
    """The gun swallowing."""
    g = play(src("growl_b"), 1.1)[:int(SR * 0.6)] * (np.minimum(ts(0.6) / 0.03, 1) * np.exp(-ts(0.6) / 0.17))[:, None]
    return deck(mix(0.75, (wet("gulp", 0.7, 2, -3, 0.25, 0.1), 0, 0.8), (wet("wet_b", 0.6, 2, -3, 0.2, 0.1), 0.06, 0.6), (thump(130, 55, 0.2, 0.05), 0.11, 0.7), (tilt(g, 0, 5), 0.02, 0.6)), 0.14, 0.5, 2)


@make(-19)
def foot_fade(r, i):
    """The cloak taking you: the field draws in and shuts."""
    d = 0.62; n = int(SR * d); u = ts(d)[:n] / d
    hum = lowpass(loop(src("em_low"), n, 1.1 - 0.65 * u, r), 1500) * (np.sin(np.pi * u ** 0.6) ** 2)[:, None]
    air = loop(src("gas"), n, 0.5 + 0.1 * u, r) * (np.sin(np.pi * u ** 1.4) ** 2)[:, None]
    return deck(mix(0.8, (highpass(hum, 80), 0, 0.6), (lowpass(air, 3000), 0, 0.5), (thump(95, 48, 0.2, 0.05), 0.5, 0.6), (steel("button", 0.6, 0.04, 0.04), 0.52, 0.12)), 0.25, 0.9, -2, bright=1800)


@make(-13, 1, 0.4)
def foot_curse(r, i):
    """The curse going off: a dull burst that drags the light down with it."""
    d = 1.0; n = int(SR * d); t = ts(d)[:n]
    sag = loop(src("em_low"), n, 0.9 * np.exp(-t / 0.7) + 0.12, r) * np.exp(-t / 0.24)[:, None]
    return deck(mix(1.2, (lowpass(shot("m12_a", 0.45, 0.06, 0.1, 2.2, 3), 1400), 0, 0.9), (cut(play(src("boom"), 1.1), 0.15, 0.2), 0, 0.6), (thump(100, 32, 0.7, 0.18), 0, 0.85), (drive(highpass(sag, 60), 3), 0.01, 0.5), (steel("groan", 0.6, 0.3, 0.2), 0.05, 0.12)), 0.32, 1.4, 2, bright=1900)


@make(-16.5)
def foot_ice(r, i):
    """Frozen solid: it creaks tight, then crazes over."""
    return deck(mix(0.95, (steel("glass_a", 0.62, 0.15, 0.12), 0, 0.6), (steel("glass_b", 0.8, 0.25, 0.12), 0.07, 0.5), (steel("bone_b", 0.8, 0.1, 0.08), 0, 0.5), (thump(130, 60, 0.15, 0.04), 0, 0.4), (cut(play(src("hiss"), 0.8), 0.1, 0.15), 0, 0.12)), 0.22, 0.9, -2)


if __name__ == "__main__":
    want = sys.argv[2:]
    for n, f in OUT.items():
        if want and not any(w in n for w in want):
            continue
        x = f()
        save(os.path.join(sys.argv[1], n + ".wav"), x)
        print("%-22s %5.2f s" % (n, len(x) / SR), flush=True)
