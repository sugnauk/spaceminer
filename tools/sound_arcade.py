#!/usr/bin/env python3
"""The sounds of the old machines (godot/src/arcade/): short tones out of a
small speaker in a wooden box, so soft square waves with the top rolled off.

    python3 tools/sound_arcade.py [OUT_DIR [names...]]     (default: the game's own sounds)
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
    "crack": lambda: seq((0, hiss(0.34, 0.09, 20), 0.8), (0, tone(300, 60, 0.3, 0.1), 0.5)),
    "pick": lambda: seq((0, tone(660, 660, 0.06, 0.05), 0.5), (0.055, tone(990, 990, 0.16, 0.07), 0.6)),
    "unload": lambda: notes([67, 71, 74, 79, 83], 0.055, 0.18, 0.07),
    "bat": lambda: tone(330, 330, 0.07, 0.035),
    "plate": lambda: seq((0, tone(740, 700, 0.1, 0.04), 0.6), (0, hiss(0.06, 0.015, 4), 0.4)),
    "clank": lambda: tone(1180, 1160, 0.12, 0.05, 0.2),
    "best": lambda: notes([72, 76, 79, 84, 79, 84, 88], 0.1, 0.32, 0.12),
}


def knock(fs, d, tau, hard):
    """Two hard things meeting: a click and what rings on after it."""
    n = int(SR * d)
    t = np.arange(n) / SR
    x = sum(k * np.sin(2 * np.pi * f * t + i) * np.exp(-t / (tau * m)) for i, (f, k, m) in enumerate(fs))
    x[:int(SR * 0.004)] += hard * rng.uniform(-1, 1, int(SR * 0.004)) * np.linspace(1, 0, int(SR * 0.004))
    return x / np.max(np.abs(x))


def rush(d, f0, f1):
    """Air past a small thing."""
    n = int(SR * d)
    x = np.fft.rfft(np.random.default_rng(3).uniform(-1, 1, n))
    f = np.fft.rfftfreq(n, 1 / SR)
    x = np.fft.irfft(x * np.exp(-((f - (f0 + f1) / 2) / (f1 - f0)) ** 2), n)
    return x / np.max(np.abs(x)) * np.sin(np.pi * np.arange(n) / n) ** 2


# the pool table and the dartboard are no machines: these go out as they are
PLAIN = {
    "pl_cue": lambda: knock([(620, 1, 1), (1480, 0.6, 0.6), (240, 0.8, 1.5)], 0.14, 0.014, 0.5),
    "pl_ball": lambda: knock([(2350, 1, 1), (3900, 0.6, 0.7), (1250, 0.35, 1.2)], 0.1, 0.009, 0.6),
    "pl_rail": lambda: knock([(150, 1, 1.4), (330, 0.5, 1), (90, 0.7, 1.6)], 0.2, 0.026, 0.15),
    "pl_pot": lambda: seq((0, knock([(190, 1, 1), (420, 0.5, 0.7)], 0.2, 0.03, 0.4), 0.8), (0.12, knock([(900, 0.7, 1), (260, 1, 1.3)], 0.16, 0.015, 0.4), 0.5),
                          (0.21, knock([(820, 0.7, 1), (230, 1, 1.3)], 0.16, 0.015, 0.3), 0.3)),
    "dt_hit": lambda: knock([(210, 1, 1), (125, 0.9, 1.3), (560, 0.35, 0.5)], 0.16, 0.017, 0.7),
    "dt_off": lambda: seq((0, knock([(780, 1, 1), (1900, 0.5, 0.6)], 0.12, 0.012, 0.5), 0.7), (0.17, knock([(2900, 1, 1), (4300, 0.5, 0.8)], 0.1, 0.014, 0.3), 0.35),
                          (0.27, knock([(2700, 1, 1), (4100, 0.5, 0.8)], 0.1, 0.012, 0.3), 0.2)),
    "dt_fly": lambda: rush(0.2, 900, 2400),
    # the shooting galleries: an air rifle's cough, a tin target, a can, pellets going in
    "sg_shot": lambda: seq((0, knock([(170, 1, 1.2), (95, 0.9, 1.6), (430, 0.4, 0.6)], 0.2, 0.02, 1.0), 0.8), (0, rush(0.16, 600, 3200), 0.45)),
    "sg_tin": lambda: knock([(1870, 1, 1), (2790, 0.7, 0.8), (4310, 0.45, 0.6), (930, 0.3, 1.3)], 0.5, 0.075, 0.5),
    "sg_can": lambda: seq((0, knock([(1240, 1, 1), (2210, 0.7, 0.7), (3370, 0.4, 0.5), (610, 0.5, 1.2)], 0.24, 0.026, 0.7), 0.8), (0.09, knock([(1390, 1, 1), (2480, 0.6, 0.7)], 0.12, 0.014, 0.4), 0.25)),
    "sg_load": lambda: seq((0, knock([(820, 1, 1), (2300, 0.6, 0.6)], 0.09, 0.01, 0.6), 0.5), (0.13, knock([(520, 1, 1.2), (1500, 0.7, 0.7)], 0.13, 0.014, 0.8), 0.8)),
    # drone races: four small rotors (rd_hum goes round without a seam), gates, rings, knocks
    "rd_hum": lambda: hum(),
    "rd_gate": lambda: seq((0, soft(880, 0.16, 0.05), 0.6), (0.05, soft(1320, 0.22, 0.07), 0.5)),
    "rd_clean": lambda: seq((0, soft(1047, 0.16, 0.05), 0.55), (0.05, soft(1568, 0.2, 0.06), 0.5), (0.1, soft(2093, 0.3, 0.1), 0.45)),
    "rd_ring": lambda: seq(*[(i * 0.05, soft(f, 0.3, 0.1), 0.45) for i, f in enumerate((784, 1175, 1568, 2349))]),
    "rd_miss": lambda: seq((0, soft(330, 0.2, 0.08), 0.7), (0.11, soft(247, 0.3, 0.1), 0.7)),
    "rd_count": lambda: soft(660, 0.22, 0.08),
    "rd_go": lambda: seq((0, soft(1320, 0.6, 0.22), 0.6), (0, soft(1980, 0.5, 0.16), 0.3)),
    "rd_bump": lambda: seq((0, knock([(310, 1, 1), (740, 0.6, 0.7), (1650, 0.4, 0.4)], 0.2, 0.022, 0.9), 0.9), (0.03, rush(0.14, 500, 2600), 0.3)),
    "rd_boost": lambda: rush(0.7, 500, 3000) * np.linspace(1.0, 0.5, int(SR * 0.7)),
}


def soft(f, d, tau):
    """A clear small chime."""
    t = np.arange(int(SR * d)) / SR
    x = (np.sin(2 * np.pi * f * t) + 0.25 * np.sin(4 * np.pi * f * t) * np.exp(-t / tau)) * np.exp(-t / tau)
    x[:90] *= np.linspace(0, 1, 90)
    x[-400:] *= np.linspace(1, 0, 400)
    return x / np.max(np.abs(x))


def hum(d=2.0):
    """Four rotors a little out of step, each a low note with the air they beat. Whole
    turns fit in it, so the end runs into the start."""
    t = np.arange(int(SR * d)) / SR
    x = np.zeros(len(t))
    for i, f in enumerate((146.0, 148.5, 151.0, 144.5)):
        for h, k in ((1, 1.0), (2, 0.55), (3, 0.3), (4, 0.12)):
            x += k * np.sin(2 * np.pi * f * h * t + i * 1.7 + h)
    n = np.fft.rfft(np.random.default_rng(5).uniform(-1, 1, len(t)))
    fr = np.fft.rfftfreq(len(t), 1 / SR)
    air = np.fft.irfft(n * np.exp(-((fr - 900) / 700) ** 2), len(t))
    x += 1.6 * air / np.std(air) * (1 + 0.35 * np.sin(2 * np.pi * 73 * t))
    return x / np.max(np.abs(x))


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    only = sys.argv[2:]              # names, for a few of them
    todo = {"ar_" + n: box(make()) for n, make in SOUNDS.items()}
    todo.update({n: make() / 1.05 for n, make in PLAIN.items()})
    for n, x in todo.items():
        if only and n not in only:
            continue
        x = (x * 0.5 * 32767).astype("<i2")
        with tempfile.NamedTemporaryFile(suffix=".wav") as f:
            with wave.open(f.name, "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(SR)
                w.writeframes(x.tobytes())
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f.name, "-c:a", "libvorbis", "-q:a", "2", os.path.join(out, n + ".ogg")], check=True)


if __name__ == "__main__":
    main()
