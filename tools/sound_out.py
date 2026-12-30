#!/usr/bin/env python3
"""Make every sound of the sound revamp and put it in the game.

    python3 tools/sound_out.py            all of them
    python3 tools/sound_out.py NAME ...   only names that start with these

Writes godot/assets/sfx/real/*.ogg from sound_real.py (recordings),
sound_guns.py (energy guns), sound_ships.py (engines), sound_special.py (special
guns on foot), sound_abilities.py (ship abilities), sound_bosses.py (bosses on
foot), sound_giants.py (giant beasts) and sound_rest.py (everything else). audio.gd says which
sound of the game plays which file, in how many takes, and how loud (REAL).
Needs numpy, scipy and ffmpeg.
"""
import os, subprocess, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
import sound_abilities, sound_bosses, sound_giants, sound_guns, sound_real, sound_rest, sound_ships, sound_special
from sound_kit import SR, fades, np, save

DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "sfx", "real")
LOOPS = ("_idle", "_thrust", "_boost", "eng_mass", "eng_rush", "_loop")
ALL = {**sound_guns.OUT, **sound_ships.OUT, **sound_real.OUT, **sound_special.OUT, **sound_abilities.OUT, **sound_bosses.OUT, **sound_rest.OUT, **sound_giants.OUT}
LIGHT = {**sound_bosses.OUT, **sound_rest.OUT, **sound_giants.OUT}   # smaller files: there are many of these


def one(name):
    x = ALL[name]()
    if not name.endswith(LOOPS):
        # stop where nobody hears it any more
        loud = np.abs(x).max(1)
        last = np.nonzero(loud > loud.max() * 0.0016)[0][-1]
        x = fades(x[:last + int(SR * 0.06)], 0.0002, 0.06)
    with tempfile.TemporaryDirectory() as d:
        wav = os.path.join(d, "x.wav")
        save(wav, x)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", wav, "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", "2" if name in LIGHT else "4", os.path.join(DIR, name + ".ogg")], check=True)
    return "%-24s %5.2f s" % (name, len(x) / SR)


if __name__ == "__main__":
    os.makedirs(DIR, exist_ok=True)
    want = tuple(sys.argv[1:])
    with ProcessPoolExecutor() as ex:
        for line in ex.map(one, [n for n in ALL if not want or n.startswith(want)]):
            print(line)
