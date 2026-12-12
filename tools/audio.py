#!/usr/bin/env python3
"""Synthesise every Beltbreaker sound effect and music stem from scratch.

All audio is original: generated here with numpy oscillators, noise and
envelopes. Run `python3 tools/audio.py` (needs numpy and ffmpeg with
libvorbis). Writes godot/assets/sfx/*.wav and godot/assets/music/*.ogg.
"""
import os, subprocess, wave
import numpy as np

SR = 22050
ROOT = os.path.join(os.path.dirname(__file__), "..", "godot", "assets")
rng = np.random.default_rng(1234)

def t(d):
    return np.arange(int(SR * d)) / SR

def env(n, a=0.005, d=0.1, s=0.0, r=0.1, total=None):
    total = total or n / SR
    x = np.zeros(n)
    ts = np.arange(n) / SR
    x = np.where(ts < a, ts / max(a, 1e-6), np.exp(-(ts - a) / max(d, 1e-6)) * (1 - s) + s)
    rel = np.clip((total - ts) / max(r, 1e-6), 0, 1)
    return x * rel

def noise(n):
    return rng.uniform(-1, 1, n)

def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y

def lp_fast(x, cutoff, passes=1):
    # vectorised one-pole via scipy-free recursive filter using cumulative trick
    a = np.exp(-2 * np.pi * cutoff / SR)
    for _ in range(passes):
        y = np.empty_like(x)
        acc = 0.0
        # chunked python loop is fine for the short clips we make
        for i, v in enumerate(x):
            acc = (1 - a) * v + a * acc
            y[i] = acc
        x = y
    return x

def highpass(x, cutoff):
    return x - lp_fast(x, cutoff)

def sine(f, d, phase=0.0):
    tt = t(d)
    if np.isscalar(f):
        return np.sin(2 * np.pi * f * tt + phase)
    return np.sin(2 * np.pi * np.cumsum(f) / SR + phase)

def saw(f, d):
    tt = t(d)
    ph = (np.cumsum(np.full(len(tt), f) if np.isscalar(f) else f) / SR) % 1.0
    return 2 * ph - 1

def square(f, d, duty=0.5):
    tt = t(d)
    ph = (np.cumsum(np.full(len(tt), f) if np.isscalar(f) else f) / SR) % 1.0
    return np.where(ph < duty, 1.0, -1.0)

def norm(x, peak=0.85):
    m = np.max(np.abs(x)) or 1
    return x / m * peak

def write_wav(name, x):
    os.makedirs(os.path.join(ROOT, "sfx"), exist_ok=True)
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(ROOT, "sfx", name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data)

def write_ogg(name, x, sub="music", q=3):
    os.makedirs(os.path.join(ROOT, sub), exist_ok=True)
    tmp = os.path.join(ROOT, sub, name + ".tmp.wav")
    x = np.clip(x, -1, 1)
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), os.path.join(ROOT, sub, name + ".ogg")], check=True)
    os.remove(tmp)

def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)

# ------------------------------------------------------------------ SFX
def sfx():
    # Loops (integer number of cycles so they wrap cleanly)
    d = 1.0
    f = 110.0
    # mining beam hum: a heavy sub under a detuned saw pair and a buzzing
    # upper partial, throbbing at 6 Hz (8 Hz on the crackle) like a beam under load
    x = 0.45 * saw(f, d) + 0.3 * saw(111.0, d) + 0.25 * square(f * 2, d, 0.3) + 0.15 * sine(f * 4, d)
    x += 0.55 * sine(f / 2, d)
    x *= 0.75 + 0.25 * sine(6.0, d)
    x += 0.12 * noise(len(x)) * (0.6 + 0.4 * sine(8.0, d))
    write_wav("laser_loop", norm(lp_fast(x, 2600), 0.7))
    x = 0.6 * sine(55.0, d) + 0.25 * sine(110.0, d) + 0.5 * lp_fast(noise(int(SR * d)), 300)
    write_wav("engine_loop", norm(x, 0.6))
    x = 0.4 * sine(50.0, 2.0) + 0.2 * sine(100.0, 2.0)
    clank = np.zeros(int(SR * 2.0))
    for k in range(4):
        s = int(SR * (0.1 + k * 0.5))
        n = int(SR * 0.12)
        clank[s:s + n] += highpass(noise(n), 1500) * env(n, 0.001, 0.03) * 0.5
    write_wav("machine_loop", norm(x + clank + 0.15 * lp_fast(noise(int(SR * 2)), 200), 0.5))

    def zap(f0, f1, d, wave_fn=square):
        fr = np.linspace(f0, f1, int(SR * d))
        return wave_fn(fr, d) * env(len(fr), 0.002, d / 3)
    write_wav("pulse", norm(zap(1800, 500, 0.09) + 0.3 * noise(int(SR * 0.09)) * env(int(SR * 0.09), 0.001, 0.02), 0.5))
    n = int(SR * 0.4)
    write_wav("launch", norm(sine(np.linspace(160, 50, n), 0.4) * env(n, 0.002, 0.12) + highpass(noise(n), 800) * env(n, 0.05, 0.15) * 0.4))
    n = int(SR * 0.9)
    write_wav("explode", norm(lp_fast(noise(n), 900) * env(n, 0.002, 0.25) + sine(np.linspace(90, 30, n), 0.9) * env(n, 0.002, 0.2), 0.9))
    n = int(SR * 0.35)
    rock = lp_fast(noise(n), 2200) * env(n, 0.001, 0.07)
    for k in range(5):
        s = int(SR * rng.uniform(0.0, 0.2)); m = int(SR * 0.04)
        rock[s:s + m] += highpass(noise(m), 1200) * env(m, 0.001, 0.01) * 0.6
    write_wav("break", norm(rock + sine(np.linspace(120, 60, n), 0.35) * env(n, 0.001, 0.06) * 0.7, 0.8))
    n = int(SR * 0.9)
    big = lp_fast(noise(n), 1400) * env(n, 0.002, 0.25)
    for k in range(10):
        s = int(SR * rng.uniform(0.0, 0.5)); m = int(SR * 0.06)
        big[s:s + m] += highpass(noise(m), 900) * env(m, 0.001, 0.02) * 0.5
    write_wav("break_big", norm(big + sine(np.linspace(80, 35, n), 0.9) * env(n, 0.002, 0.3), 0.9))
    n = int(SR * 0.12)
    write_wav("collect", norm(sine(np.linspace(880, 1320, n), 0.12) * env(n, 0.002, 0.04) + 0.3 * sine(1760, 0.12) * env(n, 0.002, 0.02), 0.45))
    def notes(seq, step, dur, wave_fn=sine, decay=0.15, harm=0.3):
        total = step * (len(seq) - 1) + dur
        out = np.zeros(int(SR * total))
        for i, m in enumerate(seq):
            s = int(SR * step * i); nn = int(SR * dur)
            v = wave_fn(midi(m), dur) + harm * sine(midi(m) * 2, dur)
            out[s:s + nn] += v * env(nn, 0.003, decay)
        return out
    write_wav("deliver", norm(notes([84, 91], 0.07, 0.3, decay=0.12), 0.5))
    write_wav("upgrade", norm(notes([72, 76, 79, 84], 0.06, 0.3, wave_fn=lambda f, d: square(f, d, 0.25) * 0.5, decay=0.1), 0.5))
    n = int(SR * 0.3)
    servo = sine(np.linspace(300, 600, n), 0.3) * env(n, 0.02, 0.1) * 0.3
    servo[:int(SR * 0.05)] += highpass(noise(int(SR * 0.05)), 1000) * env(int(SR * 0.05), 0.001, 0.01)
    write_wav("equip", norm(servo, 0.5))
    n = int(SR * 0.6)
    b = np.zeros(n)
    for k in range(3):
        s = int(SR * k * 0.15); m = int(SR * 0.08)
        b[s:s + m] += (highpass(noise(m), 700) * 0.7 + sine(180, 0.08) * 0.5) * env(m, 0.001, 0.025)
    write_wav("build", norm(b, 0.6))
    write_wav("research", norm(notes([69, 73, 76, 81], 0.0, 1.0, decay=0.5) * 0.5, 0.45))
    bell = lambda f, d: sine(f, d) + 0.5 * sine(f * 2.76, d) + 0.25 * sine(f * 5.4, d)
    write_wav("discover", norm(notes([88, 93, 100], 0.08, 0.7, wave_fn=bell, decay=0.3), 0.5))
    big = notes([76, 83, 88, 95, 100], 0.09, 1.4, wave_fn=bell, decay=0.6)
    pad = sum(sine(midi(m), len(big) / SR) for m in [64, 71, 76]) * env(len(big), 0.3, 1.5) * 0.25
    write_wav("discover_big", norm(big + pad, 0.6))
    write_wav("clear", norm(notes([67, 72, 76, 79, 84], 0.12, 0.6, wave_fn=lambda f, d: saw(f, d) * 0.4, decay=0.3), 0.6))
    write_wav("contract", norm(notes([79, 86], 0.1, 0.4, decay=0.2), 0.5))
    write_wav("achievement", norm(notes([84, 88, 91, 96], 0.07, 0.5, wave_fn=bell, decay=0.25), 0.5))
    # interface click: a soft glassy tap (two sines), not a harsh square blip
    n = int(SR * 0.04)
    write_wav("tick", norm((sine(1450, 0.04) + 0.45 * sine(2900, 0.04)) * env(n, 0.001, 0.009), 0.22))
    n = int(SR * 1.0)
    write_wav("warp", norm(highpass(noise(n), 400) * env(n, 0.4, 0.3) * 0.5 + sine(np.linspace(100, 1200, n), 1.0) * env(n, 0.5, 0.3) * 0.4, 0.6))
    n = int(SR * 0.6)
    alarm = np.zeros(n)
    for k in range(2):
        s = int(SR * k * 0.2); m = int(SR * 0.12)
        alarm[s:s + m] += square(990, 0.12) * env(m, 0.002, 0.08) * 0.4
    alarm += highpass(noise(n), 2500) * env(n, 0.05, 0.25) * 0.3
    write_wav("overheat", norm(alarm, 0.5))
    n = int(SR * 0.15)
    write_wav("clamp", norm((highpass(noise(n), 1500) * 0.6 + sine(320, 0.15) * 0.6) * env(n, 0.001, 0.03), 0.5))
    n = int(SR * 0.5)
    grind = lp_fast(noise(n), 700) * (0.6 + 0.4 * square(18, 0.5)) * env(n, 0.01, 0.2)
    write_wav("crunch", norm(grind, 0.6))
    ui_sounds()

def ui_sounds():
    """Neon interface set: window open/close, toasts, alerts, title swoop."""
    # window open: quick rising filtered sweep with a soft two-note chime
    n = int(SR * 0.22)
    sweep = sine(np.linspace(500, 1300, n), 0.22) * env(n, 0.004, 0.05) * 0.5
    chime = (sine(midi(88), 0.22) + 0.4 * sine(midi(95), 0.22)) * env(n, 0.03, 0.06) * 0.35
    write_wav("ui_open", norm(sweep + chime + highpass(noise(n), 3000) * env(n, 0.001, 0.02) * 0.15, 0.35))
    # window close: the same sweep falling
    n = int(SR * 0.16)
    write_wav("ui_close", norm(sine(np.linspace(1100, 420, n), 0.16) * env(n, 0.003, 0.04) * 0.6 + highpass(noise(n), 2500) * env(n, 0.001, 0.015) * 0.12, 0.3))
    # notification: soft glassy blip, a fifth apart
    n = int(SR * 0.2)
    b = np.zeros(n)
    for k, m in enumerate([86, 93]):
        s0 = int(SR * k * 0.05); nn = n - s0
        b[s0:] += (sine(midi(m), nn / SR) + 0.3 * sine(midi(m) * 2.76, nn / SR)) * env(nn, 0.002, 0.05)
    write_wav("notify", norm(b, 0.3))
    # alert: low two-tone klaxon blip for bad news
    n = int(SR * 0.34)
    a = np.zeros(n)
    for k, f in enumerate([660, 520]):
        s0 = int(SR * k * 0.14); m = int(SR * 0.16)
        a[s0:s0 + m] += (square(f, 0.16, 0.4) * 0.35 + sine(f, 0.16)) * env(m, 0.003, 0.06)
    write_wav("alert", norm(lp_fast(a, 2600), 0.4))
    # title swoop: airy whoosh falling from orbit, with a low thrust swell
    n = int(SR * 1.6)
    air = highpass(lp_fast(noise(n), 2200), 300) * env(n, 0.5, 0.5, total=1.6)
    rumble = sine(np.linspace(70, 45, n), 1.6) * env(n, 0.6, 0.6, total=1.6)
    write_wav("swoop", norm(air * 0.7 + rumble * 0.5, 0.6))

# ----------------------------------------------------------------- music
BPM = 96
BEAT = 60 / BPM
BARS = 16
LOOP = BARS * 4 * BEAT  # 40 s

def stem_pad():
    out = np.zeros(int(SR * LOOP))
    chords = [[57, 64, 67, 71, 74], [53, 60, 64, 69, 72], [48, 55, 59, 64, 67], [55, 62, 66, 69, 74]]
    seg = LOOP / 4
    for ci, ch in enumerate(chords):
        s = int(SR * ci * seg); n = int(SR * (seg + 1.5))
        v = np.zeros(n)
        for m in ch:
            f = midi(m)
            v += 0.5 * saw(f * 1.003, n / SR) + 0.5 * saw(f * 0.997, n / SR)
        v = lp_fast(v, 900)
        e = env(n, 1.5, 999, 1.0, 1.5)
        end = min(len(out), s + n)
        out[s:end] += (v * e)[: end - s]
        if s + n > len(out):  # wrap the tail for a seamless loop
            out[: s + n - len(out)] += (v * e)[end - s:]
    wind = lp_fast(noise(len(out)), 500) * (0.5 + 0.5 * np.sin(2 * np.pi * np.arange(len(out)) / len(out) * 2))
    return norm(out + wind * 0.6, 0.55)

def stem_arp():
    out = np.zeros(int(SR * LOOP))
    chords = [[69, 72, 76, 79], [65, 69, 72, 77], [67, 71, 74, 79], [67, 71, 74, 78]]
    step = BEAT / 4
    nsteps = int(LOOP / step)
    for i in range(nsteps):
        ch = chords[int(i * step / (LOOP / 4)) % 4]
        m = ch[[0, 1, 2, 3, 2, 1, 3, 2][i % 8]] + (12 if i % 16 >= 12 else 0)
        s = int(SR * i * step); n = int(SR * 0.25)
        v = (square(midi(m), 0.25, 0.3) * 0.4 + sine(midi(m), 0.25)) * env(n, 0.002, 0.07)
        for k, gain in [(0, 1.0), (int(SR * BEAT * 0.75), 0.35), (int(SR * BEAT * 1.5), 0.15)]:
            a = (s + k) % len(out)
            end = min(len(out), a + n)
            out[a:end] += (v * gain)[: end - a]
    return norm(lp_fast(out, 3000), 0.45)

def stem_bass():
    out = np.zeros(int(SR * LOOP))
    roots = [45, 41, 36, 43]
    step = BEAT / 2
    for i in range(int(LOOP / step)):
        r = roots[int(i * step / (LOOP / 4)) % 4]
        m = r + (12 if i % 4 == 3 else 0)
        s = int(SR * i * step); n = int(SR * step * 0.95)
        v = (sine(midi(m), n / SR) + 0.4 * saw(midi(m), n / SR)) * env(n, 0.005, 0.18)
        out[s:s + n] += v[: len(out) - s]
    return norm(lp_fast(out, 500), 0.6)

def stem_drums():
    out = np.zeros(int(SR * LOOP))
    step = BEAT / 4
    for i in range(int(LOOP / step)):
        s = int(SR * i * step)
        if i % 4 == 0:
            n = int(SR * 0.3)
            k = sine(np.linspace(120, 40, n), 0.3) * env(n, 0.001, 0.09)
            out[s:s + n] += k[: len(out) - s] * 0.9
        if i % 8 == 4:
            n = int(SR * 0.25)
            c = (highpass(noise(n), 900) * 0.6 + sine(210, 0.25) * 0.3) * env(n, 0.001, 0.06)
            out[s:s + n] += c[: len(out) - s] * 0.6
        if i % 2 == 1:
            n = int(SR * 0.05)
            h = highpass(noise(n), 5000) * env(n, 0.001, 0.012) * (0.5 if i % 4 == 3 else 0.3)
            out[s:s + n] += h[: len(out) - s]
        if i % 16 == 14:
            n = int(SR * 0.18)
            m = highpass(noise(n), 2000) * square(700, 0.18) * env(n, 0.001, 0.05) * 0.3
            out[s:s + n] += m[: len(out) - s]
    return norm(out, 0.6)

def music():
    for name, fn in [("pad", stem_pad), ("arp", stem_arp), ("bass", stem_bass), ("drums", stem_drums)]:
        write_ogg(name, fn())
        print("music", name)

def mining_sfx():
    """Mining laser set: spool-up charge and the fracture boom (own random
    stream, so the other sounds stay exactly as they were)."""
    r = np.random.default_rng(77)
    nz = lambda n: r.uniform(-1, 1, n)
    # spool-up: a rising capacitor whine over a swelling low thrum, ending in a click
    d = 0.45
    n = int(SR * d)
    fr = np.geomspace(180, 1400, n)
    whine = sine(fr, d) * 0.5 + square(fr * 0.5, d, 0.25) * 0.2
    thrum = sine(np.linspace(40, 75, n), d) * 0.6
    sw = np.linspace(0, 1, n) ** 1.6
    x = (whine + thrum) * sw + lp_fast(nz(n), 1200) * 0.15 * sw
    click = int(SR * 0.012)
    x[-click:] += highpass(nz(click), 2000) * 0.8
    write_wav("laser_spool", norm(x * env(n, 0.02, 10, r=0.02), 0.6))
    # fracture: a sharp crack, a deep sub drop and a scatter of falling grit
    d = 1.2
    n = int(SR * d)
    crack = highpass(nz(n), 1500) * env(n, 0.0005, 0.025)
    sub = sine(np.geomspace(95, 28, n), d) * env(n, 0.003, 0.45)
    body = lp_fast(nz(n), 700) * env(n, 0.002, 0.3) * 0.8
    grit = np.zeros(n)
    for k in range(18):
        s0 = int(SR * r.uniform(0.08, 0.9)); m = int(SR * 0.03)
        grit[s0:s0 + m] += highpass(nz(m), 2500) * env(m, 0.001, 0.008) * r.uniform(0.15, 0.4)
    write_wav("fracture", norm(crack * 0.9 + sub * 1.1 + body + grit, 0.95))

if __name__ == "__main__":
    import sys
    if "--mining" in sys.argv:
        mining_sfx()
        raise SystemExit
    mining_sfx()
    sfx()
    print("sfx done")
    music()
