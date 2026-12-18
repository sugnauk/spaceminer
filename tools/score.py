#!/usr/bin/env python3
"""The Beltbreaker score (v0.80): long, composed tracks instead of short loops.

All original, synthesised here with numpy like the rest of tools/audio.py
(needs numpy and ffmpeg with libvorbis). Run `python3 tools/score.py`, or
`python3 tools/audio.py` which calls it. Writes godot/assets/music/*.ogg:

  Space (the layered soundtrack that grows with your empire, audio.gd):
    pad, arp, bass, drums, explore   64 bars at 96 BPM (2:40), four sections
                                     (A, B, the theme, A'), all locked
                                     together. The pad stem carries the
                                     main theme's melody.
  Combat (fades in over the space layers when hostiles close in):
    combat_pad, combat_perc, combat_bass   64 bars at 120 BPM (2:08):
                                     drive, lift, breakdown, return.
  Themes (crossfaded in by place, audio.gd music_place()):
    theme_station   station lounge in D major, 48 bars at 100 BPM (1:55)
    theme_planet    open-world D dorian, 40 bars at 76 BPM (2:06)

Every track loops seamlessly: notes and reverb tails that run past the end
wrap round to the start (circular mixing and filtering).
"""
import os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio as A

SR = A.SR
rng = np.random.default_rng(8080)


# ------------------------------------------------------------ tools

def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)

def tt(n):
    return np.arange(n) / SR

def circ_conv(x, h):
    """Circular convolution: what falls off the end wraps to the start."""
    n = len(x)
    if len(h) > n:
        h = h[:n]
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(h, n), n)

def lp(x, fc, order=1):
    """One-pole lowpass (order passes), circular so loops stay seamless."""
    a = np.exp(-2 * np.pi * fc / SR)
    L = int(np.log(1e-5) / np.log(a)) + 2
    h = (1 - a) * a ** np.arange(L)
    for _ in range(order):
        x = circ_conv(x, h)
    return x

def hp(x, fc):
    return x - lp(x, fc)

def reverb(x, t60=2.2, mix=0.3, bright=3500.0, pre=0.02):
    """Convolution room from decaying noise, wrapped round the loop."""
    n = int(SR * t60 * 1.1)
    ir = rng.uniform(-1, 1, n) * np.exp(-6.9 * tt(n) / t60)
    ir = A.lp_fast(ir, bright) if n < 80000 else ir
    ir = np.concatenate([np.zeros(int(SR * pre)), ir])
    ir /= np.sqrt(np.sum(ir ** 2)) or 1
    wet = circ_conv(x, ir)
    wet *= (np.sqrt(np.mean(x ** 2)) or 1) / (np.sqrt(np.mean(wet ** 2)) or 1)
    return x * (1 - mix) + wet * mix

def put(buf, x, at, gain=1.0):
    at = int(at) % len(buf)
    A.put(buf, x[: len(buf)], at, gain)

def adsr(n, a, d, s, r, hold=None):
    """Attack, decay to sustain s, hold, release; n samples in all."""
    t = tt(n)
    hold = (n / SR - r) if hold is None else hold
    e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel = np.clip((hold + r - t) / max(r, 1e-4), 0, 1)
    return e * np.minimum(1.0, rel)

def saw(f, n):
    ph = np.cumsum(np.full(n, f) if np.isscalar(f) else f) / SR % 1.0
    return 2 * ph - 1

def tri(f, n):
    return 2 * np.abs(saw(f, n)) - 1

def sin_(f, n, phase=0.0):
    ph = np.cumsum(np.full(n, f) if np.isscalar(f) else f) / SR
    return np.sin(2 * np.pi * ph + phase)


class Song:
    """A buffer laid out in bars and beats."""
    def __init__(self, bpm, bars, beats_per_bar=4):
        self.beat = 60.0 / bpm
        self.bar = self.beat * beats_per_bar
        self.bpb = beats_per_bar
        self.bars = bars
        self.n = int(round(SR * self.bar * bars))

    def buf(self):
        return np.zeros(self.n)

    def at(self, beat):
        return int(round(SR * beat * self.beat))

    def dur(self, beats):
        return int(SR * beats * self.beat)


# ------------------------------------------------------------ instruments

def i_pad(m, n, att=0.8, rel=1.2, det=0.006, bright=1.0):
    f = midi(m)
    v = sum(saw(f * (1 + d), n + int(SR * rel)) for d in (-det, 0.0, det)) / 3
    v += 0.4 * sin_(f / 2, n + int(SR * rel))
    return v * adsr(n + int(SR * rel), att, 1.0, 0.85, rel, hold=n / SR) * bright

def i_strings(m, n, att=1.2, rel=1.6):
    f = midi(m)
    N = n + int(SR * rel)
    vib = 1 + 0.003 * np.sin(2 * np.pi * 5.0 * tt(N) + rng.uniform(0, 6))
    v = 0.5 * saw(f * vib * 1.004, N) + 0.5 * saw(f * vib * 0.996, N)
    return v * adsr(N, att, 1.0, 0.9, rel, hold=n / SR)

def i_epiano(m, n, vel=0.8):
    """FM electric piano: bright bark on the attack, mellow tail."""
    f = midi(m)
    N = n + int(SR * 0.6)
    t = tt(N)
    idx = (1.4 + 1.2 * vel) * np.exp(-t / 0.4)
    v = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * t))
    v += 0.18 * vel * np.sin(2 * np.pi * f * 7.0 * t) * np.exp(-t / 0.05)
    env = np.exp(-t / (1.6 - 0.006 * (m - 48))) * np.clip((n / SR + 0.15 - t) / 0.15, 0, 1) + 0.0
    env = np.maximum(env, 0) * np.minimum(1, t / 0.003)
    return v * env * vel

def i_pluck(m, n, bright=1.0, decay=1.0):
    f = midi(m)
    N = n + int(SR * 0.4)
    t = tt(N)
    v = np.zeros(N)
    for k in range(1, 9):
        if f * k > SR / 2.2:
            break
        v += np.sin(2 * np.pi * f * k * t + k) / k ** (1.3 - 0.3 * bright) * np.exp(-t * (1.2 + k * 1.6) / decay)
    return v * np.minimum(1, t / 0.002) * np.clip((n / SR + 0.35 - t) / 0.35, 0, 1)

def i_bell(m, n, vel=1.0):
    f = midi(m)
    N = max(n, int(SR * 2.4))
    t = tt(N)
    v = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t / 0.6) + 0.12 * np.sin(2 * np.pi * f * 3.01 * t) * np.exp(-t / 0.3)
    return v * np.exp(-t / 0.9) * np.minimum(1, t / 0.004) * vel

def i_vibes(m, n, vel=1.0):
    f = midi(m)
    N = n + int(SR * 1.2)
    t = tt(N)
    trem = 1 + 0.18 * np.sin(2 * np.pi * 5.5 * t)
    v = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * f * 4.0 * t) * np.exp(-t / 0.15)
    return v * np.exp(-t / 1.1) * trem * np.minimum(1, t / 0.003) * vel

def i_lead(m, n, vib_depth=0.006, att=0.06, rel=0.35, breath=0.04):
    """Soft synth lead: sine and triangle, vibrato that blooms on long notes."""
    f = midi(m)
    N = n + int(SR * rel)
    t = tt(N)
    vib = 1 + vib_depth * np.clip((t - 0.25) / 0.5, 0, 1) * np.sin(2 * np.pi * 5.2 * t)
    v = 0.7 * sin_(f * vib, N) + 0.3 * tri(f * vib, N) + 0.08 * saw(f * vib, N)
    v += breath * rng.uniform(-1, 1, N) * np.exp(-t / 0.08)
    return v * adsr(N, att, 0.4, 0.8, rel, hold=n / SR)

def i_horn(m, n, att=0.12, rel=0.5):
    """Brassy horn: saw through a lowpass that opens with the swell."""
    f = midi(m)
    N = n + int(SR * rel)
    t = tt(N)
    vib = 1 + 0.004 * np.clip((t - 0.3) / 0.5, 0, 1) * np.sin(2 * np.pi * 4.8 * t)
    raw = 0.6 * saw(f * vib, N) + 0.4 * saw(f * vib * 1.003, N)
    env = adsr(N, att, 0.5, 0.75, rel, hold=n / SR)
    cut = 300 + 1700 * env
    return A.lp_var(raw, cut) * env

def i_brass_stab(m, n):
    f = midi(m)
    N = n + int(SR * 0.08)
    t = tt(N)
    raw = 0.5 * saw(f * 1.005, N) + 0.5 * saw(f * 0.995, N)
    env = adsr(N, 0.006, 0.12, 0.35, 0.08, hold=n / SR)
    return A.lp_var(raw, 500 + 2600 * env) * env

def i_bass(m, n, saw_k=0.35, att=0.005, dec=0.25):
    f = midi(m)
    N = n + int(SR * 0.05)
    t = tt(N)
    v = sin_(f, N) + saw_k * saw(f, N) + 0.25 * sin_(f * 2, N)
    return v * adsr(N, att, dec, 0.55, 0.05, hold=n / SR)

def i_upright(m, n):
    """Plucked upright bass for the lounge."""
    f = midi(m)
    N = n + int(SR * 0.1)
    t = tt(N)
    v = sin_(f, N) + 0.35 * sin_(f * 2, N) * np.exp(-t / 0.3) + 0.12 * sin_(f * 3, N) * np.exp(-t / 0.12)
    return v * np.exp(-t / 0.9) * np.minimum(1, t / 0.004) * np.clip((n / SR + 0.08 - t) / 0.08, 0, 1)

def d_kick(gain=1.0, tone=1.0):
    n = int(SR * 0.4)
    t = tt(n)
    f = 45 * tone + 90 * tone * np.exp(-t / 0.035)
    return sin_(f, n) * np.exp(-t / 0.16) * gain + 0.15 * gain * rng.uniform(-1, 1, n) * np.exp(-t / 0.004)

def d_snare(gain=1.0):
    n = int(SR * 0.3)
    t = tt(n)
    nz = rng.uniform(-1, 1, n)
    return (A.highpass(nz, 1200) * np.exp(-t / 0.07) * 0.8 + sin_(190, n) * np.exp(-t / 0.05) * 0.5) * gain

def d_rim(gain=1.0):
    n = int(SR * 0.08)
    t = tt(n)
    return (sin_(1700, n) * 0.6 + sin_(820, n) * 0.4) * np.exp(-t / 0.012) * gain

def d_hat(gain=1.0, open_=False):
    n = int(SR * (0.25 if open_ else 0.06))
    t = tt(n)
    return A.highpass(rng.uniform(-1, 1, n), 6500) * np.exp(-t / (0.08 if open_ else 0.014)) * gain

def d_shaker(gain=1.0):
    n = int(SR * 0.09)
    t = tt(n)
    e = np.minimum(1, t / 0.02) * np.exp(-t / 0.03)
    return A.highpass(rng.uniform(-1, 1, n), 4500) * e * gain

def d_tom(f0, gain=1.0):
    n = int(SR * 0.5)
    t = tt(n)
    return sin_(f0 * (1 + 0.5 * np.exp(-t / 0.05)), n) * np.exp(-t / 0.22) * gain

def d_taiko(gain=1.0):
    n = int(SR * 0.9)
    t = tt(n)
    body = sin_(62 * (1 + 0.6 * np.exp(-t / 0.04)), n) * np.exp(-t / 0.35)
    slap = A.lp_fast(rng.uniform(-1, 1, n), 900) * np.exp(-t / 0.03)
    return (body + 0.8 * slap) * gain

def d_crash(gain=1.0):
    n = int(SR * 2.0)
    t = tt(n)
    return A.highpass(rng.uniform(-1, 1, n), 3500) * np.exp(-t / 0.7) * gain

def swell(n, gain=1.0):
    """Reverse-cymbal style noise rise into a downbeat."""
    t = tt(n)
    return A.highpass(rng.uniform(-1, 1, n), 2500) * (t / (n / SR)) ** 2.5 * gain


def melody(song, buf, notes, start_beat, inst, gain=1.0, **kw):
    for b, d, m in notes:
        put(buf, inst(m, song.dur(d), **kw), song.at(start_beat + b), gain)


# ================================================================ SPACE
# 96 BPM, 64 bars. A minor. Chords every two bars.
SP = Song(96, 64)
SP_PROG = ["Am", "F", "C", "G", "Am", "F", "C", "Em",        # A
           "Dm", "Am", "Bb", "F", "Dm", "Am", "E", "E",      # B
           "F", "G", "Em", "Am", "F", "G", "Am", "Am",       # C (the theme)
           "Am", "F", "C", "G", "Am", "F", "G", "Gsus"]      # A'
SP_VOX = {"Am": [57, 60, 64, 71], "F": [57, 60, 65, 67], "C": [55, 60, 64, 67], "G": [55, 59, 62, 67],
          "Em": [55, 59, 64, 67], "Dm": [57, 62, 65, 69], "Bb": [58, 62, 65, 69], "E": [56, 59, 64, 68],
          "Gsus": [55, 60, 62, 67]}
SP_ROOT = {"Am": 45, "F": 41, "C": 48, "G": 43, "Em": 40, "Dm": 38, "Bb": 46, "E": 40, "Gsus": 43}
SP_SCALE = {"Am": [69, 72, 76, 79, 83], "F": [69, 72, 77, 79, 81], "C": [67, 72, 76, 79, 84], "G": [67, 71, 74, 79, 83],
            "Em": [67, 71, 76, 79, 83], "Dm": [69, 72, 74, 77, 81], "Bb": [69, 74, 77, 79, 82], "E": [68, 71, 76, 80, 83],
            "Gsus": [67, 72, 74, 79, 84]}

def sp_chord(ci):
    return SP_PROG[ci % len(SP_PROG)]

# the main theme (section C, beats from its start) and its quieter first
# statement (section B), both on the pad stem
THEME_C = [(0, 3, 72), (3, 1, 74), (4, 4, 76), (8, 2, 74), (10, 2, 71), (12, 4, 67),
           (16, 2, 67), (18, 2, 71), (20, 4, 76), (24, 3, 72), (27, 1, 71), (28, 4, 69),
           (32, 3, 72), (35, 1, 74), (36, 4, 77), (40, 2, 76), (42, 2, 74), (44, 4, 79),
           (48, 4, 76), (52, 2, 72), (54, 2, 74), (56, 8, 69)]
THEME_B = [(0, 4, 65), (4, 2, 69), (6, 2, 67), (8, 4, 64), (12, 4, 60),
           (16, 3, 62), (19, 1, 65), (20, 4, 69), (24, 6, 67), (30, 2, 65),
           (32, 4, 65), (36, 2, 69), (38, 2, 72), (40, 4, 71), (44, 4, 69),
           (48, 4, 68), (52, 4, 71), (56, 8, 64)]

def space_pad():
    out = SP.buf()
    for ci in range(32):
        ch = sp_chord(ci)
        sec = ci // 8
        n = SP.dur(8)
        bright = [0.8, 0.9, 1.0, 0.85][sec]
        for m in SP_VOX[ch]:
            put(out, i_pad(m, n, att=1.0, rel=1.4, bright=bright), SP.at(ci * 8), 0.22)
    out = lp(out, 1100, 2)
    lead = SP.buf()
    melody(SP, lead, THEME_B, 64, i_lead, 0.32)
    melody(SP, lead, THEME_C, 128, i_lead, 0.42)
    # a soft echo of the theme's opening as A' begins
    melody(SP, lead, [(b, d, m - 12) for b, d, m in THEME_C[:12]], 192, i_lead, 0.2)
    lead = lp(lead, 3800)
    wind = lp(rng.uniform(-1, 1, SP.n), 450, 2) * (0.5 + 0.5 * np.sin(2 * np.pi * np.arange(SP.n) / SP.n * 4)) * 0.8
    return A.norm(reverb(out + lead + wind, 2.6, 0.35), 0.55)

def space_arp():
    out = SP.buf()
    step = 0.25
    pats = [[0, 1, 2, 3, 2, 1, 3, 2], [0, 2, 1, 3, 0, 2, 3, 1], [0, 1, 2, 3, 3, 2, 1, 0], [0, 1, 2, 3, 2, 1, 3, 2]]
    for i in range(int(64 * 4 / step)):
        beat = i * step
        ci = int(beat // 8)
        sec = ci // 8
        tones = [m + 12 for m in SP_VOX[sp_chord(ci)]]
        p = pats[sec]
        m = tones[p[i % 8]] + (12 if (sec == 2 and i % 16 >= 12) else 0)
        acc = 1.0 if i % 4 == 0 else 0.7
        # the arp thins out in the theme's last bars and before A'
        if sec == 1 and i % 2 == 1 and (i // 32) % 2 == 0:
            continue
        v = i_pluck(m, SP.dur(step * 0.9), bright=0.9 if sec == 2 else 0.7, decay=0.6)
        put(out, v, SP.at(beat), 0.3 * acc)
        put(out, v, SP.at(beat + 0.75), 0.1 * acc)         # dotted echo
    return A.norm(reverb(lp(out, 3200), 1.6, 0.3), 0.45)

def space_bass():
    out = SP.buf()
    for ci in range(32):
        ch = sp_chord(ci)
        r = SP_ROOT[ch] - 12 if SP_ROOT[ch] > 44 else SP_ROOT[ch]
        sec = ci // 8
        for k in range(16):           # eighths over two bars
            beat = ci * 8 + k * 0.5
            if sec == 1 and k % 4 == 1:
                continue              # B swings: skip the second eighth of each beat pair
            m = r + (12 if k % 4 == 3 else 0) + (7 if (sec == 2 and k % 8 == 6) else 0)
            put(out, i_bass(m, SP.dur(0.45)), SP.at(beat), 0.5 if k % 2 == 0 else 0.38)
    return A.norm(lp(out, 520, 2), 0.6)

def space_drums():
    out = SP.buf()
    for bar in range(64):
        sec = bar // 16
        b0 = bar * 4
        last = bar % 16 == 15
        for k in range(16):
            beat = b0 + k * 0.25
            if last and k >= 8:
                # fill into the next section
                put(out, d_tom([180, 150, 120, 95][(k - 8) // 2], 0.5), SP.at(beat))
                if k in (8, 12):
                    put(out, d_snare(0.35), SP.at(beat))
                continue
            if k in (0, 8) or (sec >= 2 and k == 10):
                put(out, d_kick(0.9), SP.at(beat))
            if k in (4, 12):
                put(out, d_snare(0.5 if sec != 3 else 0.42), SP.at(beat))
            if k % 2 == 0 or sec in (1, 2):
                put(out, d_hat(0.32 if k % 4 == 2 else 0.2), SP.at(beat))
        if bar % 16 == 0:
            put(out, d_crash(0.25), SP.at(b0))
    return A.norm(out, 0.6)

def space_explore():
    out = SP.buf()
    for ci in range(32):
        ch = sp_chord(ci)
        n = SP.dur(8)
        for m in SP_VOX[ch][1:]:
            v = sin_(midi(m + 12), n + int(SR * 2)) + 0.15 * sin_(midi(m + 24), n + int(SR * 2))
            put(out, v * adsr(n + int(SR * 2), 2.5, 1.0, 1.0, 2.0, hold=n / SR), SP.at(ci * 8), 0.06)
    r = np.random.default_rng(31)
    beat = 0.0
    while beat < 64 * 4:
        ch = sp_chord(int(beat // 8))
        m = int(r.choice(SP_SCALE[ch])) + 12
        put(out, i_bell(m, SP.dur(4), 1.0), SP.at(beat), float(r.uniform(0.2, 0.36)))
        beat += float(r.choice([3, 4, 5, 6, 7, 8]))
    return A.norm(reverb(lp(out, 3600), 3.0, 0.45), 0.4)


# ================================================================ COMBAT
# 120 BPM, 64 bars. A minor: drive, lift, breakdown, return.
CB = Song(120, 64)
CB_PROG = ["Am", "F", "Dm", "E", "Am", "F", "Dm", "E",
           "Dm", "Bb", "C", "A", "Dm", "Bb", "C", "A",
           "Am", "Am", "F", "F", "G", "G", "E", "E",
           "Am", "F", "Dm", "E", "Am", "F", "Dm", "E"]
CB_VOX = {"Am": [57, 60, 64, 69], "F": [57, 60, 65, 69], "Dm": [57, 62, 65, 69], "E": [56, 59, 64, 68],
          "Bb": [58, 62, 65, 70], "C": [55, 60, 64, 67], "A": [57, 61, 64, 69], "G": [55, 59, 62, 67]}
CB_ROOT = {"Am": 33, "F": 29, "Dm": 26, "E": 28, "Bb": 34, "C": 36, "A": 33, "G": 31}
# a hard four-bar motif over the lift and the return (transposed per chord)
CB_MOTIF = [(0, 0.5, 0), (0.5, 0.5, 0), (1, 1, 3), (2, 1, 2), (3, 0.5, -2), (3.5, 0.5, 0), (4, 3, -5), (7, 1, -2)]

def cb_chord(ci):
    return CB_PROG[ci % len(CB_PROG)]

def combat_pad():
    out = CB.buf()
    for ci in range(32):
        ch = cb_chord(ci)
        sec = ci // 8
        n = CB.dur(8)
        for m in CB_VOX[ch]:
            put(out, i_strings(m - 12, n, att=0.3, rel=0.6), CB.at(ci * 8), 0.2 if sec != 2 else 0.26)
        # brass stabs on the off-beats, except in the breakdown
        if sec != 2:
            for b in [0, 1.5, 3, 4.5, 6, 7]:
                for m in CB_VOX[ch][:3]:
                    put(out, i_brass_stab(m, CB.dur(0.4)), CB.at(ci * 8 + b), 0.12)
    out = lp(out, 2400)
    lead = CB.buf()
    for ci in list(range(8, 16)) + list(range(24, 32)):
        if ci % 2:
            continue
        root = CB_VOX[cb_chord(ci)][-1] + 12
        melody(CB, lead, [(b, d, root + o) for b, d, o in CB_MOTIF], ci * 8, i_horn, 0.22, att=0.03, rel=0.2)
    # breakdown: a slow high line
    melody(CB, lead, [(0, 8, 76), (8, 8, 77), (16, 8, 74), (24, 8, 75), (32, 8, 74), (40, 8, 71), (48, 16, 68)], 128, i_lead, 0.2)
    return A.norm(reverb(out + lead, 1.8, 0.25), 0.5)

def combat_perc():
    out = CB.buf()
    for bar in range(64):
        sec = bar // 16
        b0 = bar * 4
        last = bar % 16 == 15
        for k in range(16):
            beat = b0 + k * 0.25
            if last and k >= 8:
                put(out, d_tom([200, 170, 140, 110, 95, 85, 80, 75][k - 8], 0.6), CB.at(beat))
                put(out, d_snare(0.3), CB.at(beat))
                continue
            if sec == 2:
                # breakdown: half-time taiko and a ticking hat
                if k == 0 and bar % 2 == 0:
                    put(out, d_taiko(0.8), CB.at(beat))
                if k == 8 and bar % 2 == 1:
                    put(out, d_taiko(0.6), CB.at(beat))
                if k % 4 == 2:
                    put(out, d_hat(0.18), CB.at(beat))
                continue
            if k in (0, 6, 8, 11) or (sec == 3 and k == 14):
                put(out, d_kick(0.9, 1.1), CB.at(beat))
            if k in (4, 12):
                put(out, d_snare(0.6), CB.at(beat))
            put(out, d_hat(0.3 if k % 4 == 2 else 0.17, open_=(k == 14 and sec == 1)), CB.at(beat))
        if bar % 16 == 0:
            put(out, d_crash(0.3), CB.at(b0))
            put(out, d_taiko(0.7), CB.at(b0))
        if bar % 16 == 14:
            put(out, swell(CB.dur(8), 0.25), CB.at(b0))
    return A.norm(out, 0.6)

def combat_bass():
    out = CB.buf()
    for ci in range(32):
        ch = cb_chord(ci)
        r = CB_ROOT[ch]
        sec = ci // 8
        for k in range(32 if sec != 2 else 8):
            if sec == 2:
                put(out, i_bass(r, CB.dur(0.95), saw_k=0.5, dec=0.6), CB.at(ci * 8 + k), 0.3)
                continue
            beat = ci * 8 + k * 0.25
            if k % 2 == 1 and sec == 0:
                continue
            m = r + (12 if k % 8 == 6 else 0)
            put(out, i_bass(m, CB.dur(0.22), saw_k=0.6, dec=0.12), CB.at(beat), 0.6 if k % 4 == 0 else 0.45)
    return A.norm(lp(out, 480, 2), 0.6)


# ================================================================ STATION
# 100 BPM, 48 bars, D major lounge: electric piano, upright, brushes, vibes.
ST = Song(100, 48)
ST_PROG = (["Dmaj7", "Bm7", "Em7", "A7"] * 3 + ["Dmaj7", "Bm7", "Em7", "A7sus"] +
           ["Gmaj7", "F#m7", "Em7", "A7", "Gmaj7", "F#m7", "Bm7", "E7", "Gmaj7", "F#m7", "Em7", "A7", "Bm7", "E7", "Em7", "A7"] +
           ["Dmaj7", "Bm7", "Em7", "A7"] * 3 + ["Dmaj7", "Bm7", "Em7", "A7sus"])
ST_VOX = {"Dmaj7": [61, 64, 66, 69], "Bm7": [61, 62, 66, 69], "Em7": [62, 66, 67, 71], "A7": [61, 64, 67, 71],
          "A7sus": [62, 64, 67, 71], "Gmaj7": [59, 62, 66, 69], "F#m7": [57, 61, 64, 66], "E7": [56, 59, 62, 66]}
ST_ROOT = {"Dmaj7": 38, "Bm7": 35, "Em7": 40, "A7": 33, "A7sus": 33, "Gmaj7": 43, "F#m7": 42, "E7": 40}
ST_THIRD = {"Dmaj7": 4, "Bm7": 3, "Em7": 3, "A7": 4, "A7sus": 5, "Gmaj7": 4, "F#m7": 3, "E7": 4}
ST_MEL_A = [(0, 1.5, 74), (1.5, 0.5, 73), (2, 2, 69), (4, 1, 71), (5, 1, 73), (6, 2, 74),
            (8, 1.5, 76), (9.5, 0.5, 74), (10, 1, 71), (11, 1, 74), (12, 3, 73),
            (16, 1.5, 78), (17.5, 0.5, 76), (18, 2, 73), (20, 1, 74), (21, 1, 73), (22, 2, 71),
            (24, 1, 67), (25, 1, 71), (26, 1, 74), (27, 1, 76), (28, 2, 76), (30, 2, 73),
            (32, 1.5, 74), (33.5, 0.5, 73), (34, 2, 69), (36, 1, 71), (37, 1, 73), (38, 2, 74),
            (40, 1.5, 76), (41.5, 0.5, 74), (42, 1, 71), (43, 1, 74), (44, 3, 73),
            (48, 1.5, 78), (49.5, 0.5, 76), (50, 2, 73), (52, 1, 74), (53, 1, 73), (54, 2, 71),
            (56, 1, 71), (57, 1, 74), (58, 2, 79), (60, 4, 76)]
ST_MEL_B = [(0, 3, 78), (3, 1, 76), (4, 4, 73), (8, 2, 71), (10, 2, 74), (12, 4, 76),
            (16, 3, 78), (19, 1, 79), (20, 4, 81), (24, 2, 78), (26, 2, 74), (28, 4, 80),
            (32, 2, 78), (34, 2, 74), (36, 4, 76), (40, 2, 74), (42, 2, 71), (44, 4, 73),
            (48, 2, 74), (50, 2, 78), (52, 4, 80), (56, 2, 79), (58, 2, 76), (60, 4, 73)]

def theme_station():
    S = ST
    keys = S.buf()
    bass = S.buf()
    drums = S.buf()
    lead = S.buf()
    for bar in range(48):
        ch = ST_PROG[bar]
        nxt = ST_PROG[(bar + 1) % 48]
        b0 = bar * 4
        # comping: on 1, the and of 2, and a soft push on the and of 4
        for b, d, vel in [(0, 1.4, 0.75), (1.5, 1.0, 0.6), (3.5, 0.5, 0.45)]:
            if bar % 4 == 3 and b == 3.5:
                continue
            for m in ST_VOX[ch]:
                put(keys, i_epiano(m, S.dur(d), vel), S.at(b0 + b + rng.uniform(0, 0.02)), 0.16)
        # walking upright: root, third or fifth, fifth or octave, approach
        r = ST_ROOT[ch]
        nr = ST_ROOT[nxt]
        walk = [r, r + ST_THIRD[ch] if bar % 2 else r + 7, r + 7 if bar % 2 else r + 12, nr + (1 if (bar % 3) else -1)]
        for k, m in enumerate(walk):
            put(bass, i_upright(m, S.dur(0.9)), S.at(b0 + k), 0.55 if k == 0 else 0.45)
        # brushes: soft kick on 1 and 3, rim on 2 and 4, swung shaker
        for k in range(4):
            if k in (0, 2):
                put(drums, d_kick(0.45, 0.9), S.at(b0 + k))
            else:
                put(drums, d_rim(0.35), S.at(b0 + k))
            put(drums, d_shaker(0.22), S.at(b0 + k))
            put(drums, d_shaker(0.13), S.at(b0 + k + 0.66))
        if bar % 8 == 7:
            put(drums, d_hat(0.2, True), S.at(b0 + 3.5))
    melody(S, lead, ST_MEL_A, 0, i_vibes, 0.34)
    melody(S, lead, ST_MEL_B, 64, i_vibes, 0.34)
    # A' doubles the vibes with a soft lead an octave down
    melody(S, lead, ST_MEL_A, 128, i_vibes, 0.3)
    melody(S, lead, [(b, d, m - 12) for b, d, m in ST_MEL_A], 128, i_lead, 0.12, vib_depth=0.004)
    mix = lp(keys, 4200) + lp(bass, 900) * 1.0 + drums * 0.8 + lead
    return A.norm(reverb(mix, 1.6, 0.25, bright=3000), 0.6)


# ================================================================ PLANET
# 76 BPM, 40 bars, D dorian: drone and plucked ostinato, a horn takes the
# theme, then it lifts.
PL = Song(76, 40)
PL_PROG = ["Dm", "C", "Dm", "C",
           "Dm", "C", "Bb", "C", "Dm", "Am", "Bb", "C",
           "F", "C", "Gm", "Am", "Bb", "F", "Gsus", "A"]
PL_VOX = {"Dm": [62, 65, 69, 76], "C": [60, 64, 67, 74], "Bb": [58, 62, 65, 69], "Am": [57, 60, 64, 71],
          "F": [57, 60, 65, 72], "Gm": [58, 62, 67, 74], "Gsus": [60, 62, 67, 74], "A": [57, 61, 64, 69]}
PL_ROOT = {"Dm": 38, "C": 36, "Bb": 34, "Am": 33, "F": 41, "Gm": 43, "Gsus": 43, "A": 45}
PL_HORN = [(0, 3, 57), (3, 1, 60), (4, 4, 62), (8, 2, 64), (10, 2, 62), (12, 4, 60),
           (16, 3, 58), (19, 1, 62), (20, 4, 65), (24, 4, 64), (28, 4, 67),
           (32, 3, 69), (35, 1, 67), (36, 4, 65), (40, 4, 64), (44, 4, 60),
           (48, 2, 62), (50, 2, 65), (52, 4, 62), (56, 8, 64)]
PL_SOAR = [(0, 3, 69), (3, 1, 72), (4, 4, 77), (8, 2, 76), (10, 2, 74), (12, 4, 72),
           (16, 3, 70), (19, 1, 72), (20, 4, 74), (24, 4, 76), (28, 4, 72),
           (32, 3, 74), (35, 1, 77), (36, 4, 81), (40, 4, 77), (44, 4, 72),
           (48, 4, 74), (52, 4, 72), (56, 6, 73), (62, 2, 69)]

def theme_planet():
    S = PL
    drone = S.buf()
    pluck = S.buf()
    pad = S.buf()
    drums = S.buf()
    lead = S.buf()
    # drone: D and A, breathing slowly over the whole track
    t = np.arange(S.n) / S.n
    for m, g0 in [(38, 0.5), (45, 0.35), (50, 0.15)]:
        drone += (sin_(midi(m), S.n) + 0.2 * saw(midi(m) * 1.002, S.n)) * g0
    drone = lp(drone, 380) * (0.75 + 0.25 * np.sin(2 * np.pi * t * 5))
    for ci in range(20):
        ch = PL_PROG[ci]
        sec = 0 if ci < 4 else (1 if ci < 12 else 2)
        b0 = ci * 8
        tones = PL_VOX[ch]
        pat = [0, 2, 1, 3, 2, 1, 3, 2] if sec < 2 else [0, 1, 2, 3, 1, 2, 3, 2]
        for k in range(16):
            m = tones[pat[k % 8]] + (12 if (sec == 2 and k % 8 == 7) else 0)
            put(pluck, i_pluck(m, S.dur(0.45), bright=0.8, decay=0.9), S.at(b0 + k * 0.5), 0.28 if k % 2 == 0 else 0.2)
        if sec > 0:
            for m in tones:
                put(pad, i_strings(m - 12, S.dur(8), att=2.0, rel=2.0), S.at(b0), 0.12 if sec == 1 else 0.17)
            put(pad, i_bass(PL_ROOT[ch], S.dur(7.5), saw_k=0.15, att=0.4, dec=3.0), S.at(b0), 0.35)
        if sec > 0:
            for b, gn in [(0, 0.7), (3, 0.35), (4, 0.5), (7.5, 0.3)]:
                put(drums, d_taiko(gn * (0.8 if sec == 1 else 1.0)), S.at(b0 + b))
            if sec == 2:
                for k in range(16):
                    put(drums, d_shaker(0.14 if k % 2 else 0.2), S.at(b0 + k * 0.5))
    put(drums, swell(S.dur(8), 0.2), S.at(3 * 8))
    put(drums, swell(S.dur(8), 0.25), S.at(11 * 8))
    put(drums, d_crash(0.2), S.at(12 * 8))
    melody(S, lead, PL_HORN, 32, i_horn, 0.3)
    melody(S, lead, PL_SOAR, 96, i_horn, 0.28)
    melody(S, lead, [(b, d, m - 12) for b, d, m in PL_SOAR], 96, i_strings, 0.1)
    wind = lp(rng.uniform(-1, 1, S.n), 600, 2) * (0.4 + 0.6 * np.sin(2 * np.pi * t * 3) ** 2) * 0.5
    mix = drone * 0.5 + lp(pluck, 3800) + lp(pad, 1600, 2) + drums * 0.7 + lp(lead, 3000) + wind
    return A.norm(reverb(mix, 2.8, 0.35, bright=2800), 0.6)


TRACKS = [
    ("pad", space_pad, 1), ("arp", space_arp, 0), ("bass", space_bass, 0), ("drums", space_drums, 0), ("explore", space_explore, 0),
    ("combat_pad", combat_pad, 1), ("combat_perc", combat_perc, 0), ("combat_bass", combat_bass, 0),
    ("theme_station", theme_station, 2), ("theme_planet", theme_planet, 2),
]

def write_all(only=None):
    for name, fn, q in TRACKS:
        if only and name not in only:
            continue
        x = fn()
        A.write_ogg(name, x, q=q)
        print("music %s: %.1f s" % (name, len(x) / SR))

if __name__ == "__main__":
    write_all(sys.argv[1:] or None)
