#!/usr/bin/env python3
"""The sounds of the old machines (godot/src/arcade/): short tones out of a
small speaker in a wooden box, so soft square waves with the top rolled off.

    python3 tools/sound_arcade.py [OUT_DIR]     (default: the game's own sounds)
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "sfx", "real")
rng = np.random.default_rng(11)


def tone(f0, f1, d, tau, duty=0.5, bend=1.0):
    n = int(SR * d)
    u = np.arange(n) / n
    ph = np.cumsum(f0 + (f1 - f0) * u ** bend) / SR
    x = np.tanh(6 * (np.sin(2 * np.pi * ph) - np.cos(np.pi * duty) * 0.8))
    return x * np.exp(-np.arange(n) / SR / tau)


def hiss(d, tau, hold=1):
    n = int(SR * d)
    return np.repeat(rng.uniform(-1, 1, n // hold + 1), hold)[:n] * np.exp(-np.arange(n) / SR / tau)


def seq(*parts):
    """(when, sound, how loud) laid over each other."""
    n = max(int(SR * at) + len(x) for at, x, _k in parts)
    out = np.zeros(n)
    for at, x, k in parts:
        i = int(SR * at)
        out[i:i + len(x)] += x * k
    return out


def box(x, top=3800, low=110):
    """The little speaker and the cabinet round it."""
    x = np.concatenate([x, np.zeros(int(SR * 0.05))])
    f = np.fft.rfftfreq(len(x), 1 / SR)
    k = 1 / (1 + (f / top) ** 4) * (f / low) ** 2 / (1 + (f / low) ** 2) * (1 + 0.7 * np.exp(-((f - 420) / 160) ** 2))
    y = np.fft.irfft(np.fft.rfft(x) * k, len(x))
    n = int(SR * 0.004)
    y[:n] *= np.linspace(0, 1, n)
    y[-n:] *= np.linspace(1, 0, n)
    return y / np.max(np.abs(y))


def notes(l, step, d, tau, duty=0.5):
    return seq(*[(i * step, tone(440 * 2 ** ((m - 69) / 12), 440 * 2 ** ((m - 69) / 12), d, tau, duty), 0.6) for i, m in enumerate(l)])


SOUNDS = {
    "coin": lambda: seq((0, tone(1320, 1320, 0.07, 0.05), 0.5), (0.07, tone(1760, 1760, 0.34, 0.12), 0.6)),
    "shot": lambda: tone(1250, 260, 0.13, 0.06, 0.3, 0.6),
    "pop": lambda: seq((0, hiss(0.16, 0.045, 9), 0.7), (0, tone(520, 110, 0.14, 0.05), 0.5)),
    "big": lambda: seq((0, hiss(0.4, 0.12, 14), 0.6), (0, tone(900, 90, 0.4, 0.16, 0.4), 0.5), (0.08, tone(1300, 200, 0.3, 0.1, 0.4), 0.3)),
    "chip": lambda: hiss(0.05, 0.014, 5),
    "hit": lambda: seq((0, hiss(0.9, 0.26, 26), 0.8), (0, tone(260, 45, 0.9, 0.3), 0.5)),
    "dive": lambda: tone(980, 420, 0.42, 0.3, 0.25) * (0.6 + 0.4 * np.sign(np.sin(np.arange(int(SR * 0.42)) / SR * 2 * np.pi * 17))),
    "mother": lambda: seq(*[(i * 0.11, tone([620, 780][i % 2], [780, 620][i % 2], 0.11, 0.2, 0.35), 0.5) for i in range(8)]),
    "step0": lambda: tone(98, 92, 0.11, 0.045),
    "step1": lambda: tone(87, 82, 0.11, 0.045),
    "step2": lambda: tone(78, 73, 0.11, 0.045),
    "step3": lambda: tone(73, 69, 0.11, 0.045),
    "wave": lambda: notes([72, 76, 79, 84], 0.08, 0.2, 0.08),
    "over": lambda: notes([67, 64, 60, 55], 0.17, 0.4, 0.15),
    "best": lambda: notes([72, 76, 79, 84, 79, 84, 88], 0.1, 0.32, 0.12),
}


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    for n, make in SOUNDS.items():
        x = (box(make()) * 0.5 * 32767).astype("<i2")
        with tempfile.NamedTemporaryFile(suffix=".wav") as f:
            with wave.open(f.name, "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(SR)
                w.writeframes(x.tobytes())
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f.name, "-c:a", "libvorbis", "-q:a", "2", os.path.join(out, "ar_%s.ogg" % n)], check=True)


if __name__ == "__main__":
    main()
