#!/usr/bin/env python3
"""The orchestra-and-synths score: a theme for each clan and one for you.

Each theme is three loops of the same length that play locked together, so
the game can swell from one to the next (godot/src/core/audio.gd, SCORE):

  <theme>_calm   flying, visiting, waiting
  <theme>_war    a fight
  <theme>_peak   choir and brass over the war loop, for the biggest moments

and sting_<name>, the short calls of the big entrances and battle endings.

Writes godot/assets/music/score/*.ogg. Needs numpy, scipy, mido, ffmpeg with
libvorbis, fluidsynth and the FluidR3 General MIDI soundfont by Frank Wen (MIT
licence): apt install fluidsynth fluid-soundfont-gm. Everything is composed
here; the soundfont plays the orchestra, the synths and drums are made below.

  python3 tools/score_epic.py                 everything
  python3 tools/score_epic.py vharr rust      just those themes
  python3 tools/score_epic.py stings
  python3 tools/score_epic.py story           the pieces of Acts 2 and 3 (act3, light: only those)
  python3 tools/score_epic.py --check         does every tune fit its chords?
"""
import os, subprocess, sys, tempfile, wave
from multiprocessing import Pool
import numpy as np

SR = 32000
SF = os.environ.get("SOUNDFONT", "/usr/share/sounds/sf2/FluidR3_GM.sf2")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "music", "score")
NAMES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
rng = np.random.default_rng(11)

# --------------------------------------------------------------- the tunes
# Chords are one a bar unless "span" says more. Tunes are note:beats, r rests.
# form: which eight-bar (or sixteen-bar) sections follow each other.
THEMES = {
    # a lone horn over open fifths: a freelancer with one small ship
    "you": {"bpm": 96, "form": "AB", "span": 2,
        "A": ("Am F C G Am F Dm E", "r:4 E4:3 G4:1 | A4:6 G4:2 | E4:6 D4:1 E4:1 | D4:8 | r:4 E4:3 G4:1 | A4:4 C5:4 | D5:4 A4:2 F4:2 | E4:6 G#4:2"),
        "B": ("F G Em Am F G Am Am", "C5:3 D5:1 E5:4 | D5:2 B4:2 G4:4 | G4:2 B4:2 E5:4 | C5:3 B4:1 A4:4 | C5:3 D5:1 F5:4 | E5:2 D5:2 G5:4 | E5:4 C5:2 D5:2 | A4:8")},
    # a brass chorale: order, light, old money
    "concord": {"bpm": 88, "form": "AABA",
        "A": ("D G A D Bm G Em A", "D4:3 A4:1 | B4:3 A4:.5 G4:.5 | A4:2 E4:1 F#4:1 | F#4:3 D4:1 | B4:3 C#5:1 | D5:3 B4:1 | G4:1.5 A4:.5 B4:2 | A4:4"),
        "B": ("Bm F#m G D G D Em A", "D5:3 C#5:1 | A4:3 F#4:1 | G4:1.5 A4:.5 B4:1 D5:1 | A4:4 | B4:2 D5:2 | F#5:3 D5:1 | E5:2 B4:1 G4:1 | A4:2 C#5:2")},
    # a semitone and a tritone, over drums that never quite walk straight
    "vharr": {"bpm": 84, "form": "AABA",
        "A": ("Cm Cm Db Cm Fm Db Gb Cm", "C4:3 Db4:1 | C4:2 G3:2 | Db4:3 F4:1 | Eb4:2 C4:2 | F4:2 Ab4:2 | Ab4:3 F4:1 | Gb4:3 Db4:1 | C4:4"),
        "B": ("Ab Gb Fm Cm Ab Gb Db Cm", "C5:3 Ab4:1 | Bb4:3 Gb4:1 | Ab4:2 F4:2 | G4:4 | C5:2 Eb5:2 | Db5:3 Bb4:1 | Ab4:2 F4:1 Db4:1 | C4:4")},
    # a hauler's song on a fiddle and a beaten-up guitar
    "rust": {"bpm": 112, "form": "AABA",
        "A": ("Gm F C Gm Bb F Dm Gm", "D5:1 C5:.5 Bb4:.5 G4:2 | A4:1 C5:1 A4:1 F4:1 | G4:1 C5:1 E5:1 C5:1 | D5:1 Bb4:1 G4:2 | D5:1 F5:1 D5:1 Bb4:1 | C5:1.5 A4:.5 F4:2 | A4:1 D5:1 F5:1 E5:1 | D5:1 Bb4:.5 A4:.5 G4:2"),
        "B": ("Eb Bb F Gm Eb Bb D D", "G5:2 Eb5:1 Bb4:1 | F5:2 D5:2 | C5:1 F5:1 A5:1 F5:1 | G5:4 | G5:1 F5:1 Eb5:2 | D5:1 Bb4:1 F5:2 | F#5:2 A5:1 F#5:1 | D5:4")},
    # bells and breath, with the raised fourth that keeps it off the ground
    "oruun": {"bpm": 76, "form": "AABA",
        "A": ("E F# C#m E A B C#m B", "B4:3 G#4:1 | A#4:3 C#5:1 | G#4:2 E4:2 | B4:4 | C#5:2 E5:2 | D#5:3 B4:1 | C#5:2 G#4:2 | F#4:4"),
        "B": ("A E B C#m A E F# B", "E5:3 C#5:1 | B4:2 G#4:2 | D#5:3 F#5:1 | E5:4 | C#5:2 A4:2 | B4:2 E5:2 | C#5:2 A#4:2 | B4:4")},
    # on tiptoe, with a hand near the holster
    "outlaw": {"bpm": 104, "form": "AABA",
        "A": ("Em Em C B Em Am F B", "E4:.5 G4:.5 B4:1 r:1 A#4:.5 B4:.5 | G4:1.5 F#4:.5 E4:2 | G4:1 C5:1 B4:1 G4:1 | F#4:2 D#4:2 | E4:.5 G4:.5 B4:1 r:1 D5:.5 B4:.5 | C5:1.5 B4:.5 A4:2 | A4:1 C5:1 F5:1 E5:1 | D#5:2 B4:2"),
        "B": ("Am Em B Em Am Em F B", "C5:3 E5:1 | B4:3 G4:1 | D#5:2 F#5:1 D#5:1 | E5:4 | A5:2 E5:2 | G5:2 B4:2 | C5:1 F5:1 A5:1 F5:1 | D#5:2 F#5:2")},
}

# Act 2 of the story (score.gd LOOPS says what plays where). The song keeps the
# Vharr theme's bars and tempo, so it can be trapped inside their battle music.
STORY = {
    # forty voices that all breathe at the same moment
    "song": {"bpm": 84, "form": "AABA",
        "A": ("Cm Eb Ab Eb Fm Db Gb Cm", "G4:4 | Eb4:2 G4:2 | Ab4:4 | G4:4 | Ab4:2 C5:2 | Ab4:3 F4:1 | Gb4:4 | Eb4:2 C4:2"),
        "B": ("Ab Eb Fm Eb Ab Gb Db Cm", "C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | Eb5:4 | Db5:2 Bb4:2 | Ab4:4 | G4:4")},
    # every voice in the foundry at once
    "moot": {"bpm": 116, "form": "AABA", "A": THEMES["rust"]["A"], "B": THEMES["rust"]["B"]},
    # inside something asleep
    "brood": {"bpm": 72, "form": "AAB",
        "A": ("Cm Cm Db Db Cm Cm Gb Cm", "r:4 | r:2 C4:2 | r:4 | Db4:4 | r:4 | r:2 G3:2 | Gb4:4 | r:4"),
        "B": ("Fm Fm Cm Cm Db Db Gb Cm", "r:4 | Ab3:4 | r:4 | G4:4 | r:2 Ab4:2 | F4:4 | Gb4:4 | r:4")},
    # eighty seconds, as long as the charges burn
    "escape": {"bpm": 96, "form": "ABCD",
        "A": ("Cm Cm Ab G Cm Cm Fm G", "r:4 | r:4 | C4:3 Eb4:1 | D4:4 | r:4 | G4:3 F4:1 | Ab4:2 F4:2 | G4:4"),
        "B": ("Cm Eb Ab Bb Cm Eb Ab G", "C5:3 G4:1 | Bb4:2 G4:2 | C5:3 Eb5:1 | D5:4 | C5:3 G4:1 | Bb4:2 Eb5:2 | C5:3 Ab4:1 | B4:4"),
        "C": ("Fm Cm Db Ab Fm Cm Db G", "Ab4:2 C5:2 | Eb5:3 C5:1 | Db5:2 F5:2 | Eb5:4 | F5:2 C5:2 | Eb5:3 G5:1 | F5:2 Db5:2 | D5:4"),
        "D": ("Cm Ab Fm G Cm Ab Db G", "Eb5:2 C5:2 | Eb5:2 Ab5:2 | F5:3 Ab5:1 | G5:4 | Eb5:1 G5:1 C5:2 | Ab5:3 Eb5:1 | F5:2 Db5:2 | G5:4")},
    # the whole room waiting for you
    "choice": {"bpm": 66, "form": "A",
        "A": ("Ab Eb Fm Cm Ab Eb Db Db Ab Eb Fm Cm Db Ab Eb Eb", "r:4 | G4:4 | r:4 | Eb4:2 G4:2 | Ab4:4 | G4:4 | r:4 | F4:4 | C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | F4:4 | Eb4:4 | r:4 | r:4")},
    # --- Act 3: all of it grows out of the song
    # each clan's opening, bent to one set of chords so they can all play at once
    "lanes": {"bpm": 96, "form": "AB",
        "A": ("Cm Ab Eb Bb Cm Ab Fm G", "Eb4:3 G4:1 | C5:3 Bb4:.5 Ab4:.5 | Bb4:2 G4:1 Eb4:1 | F4:4 | G4:3 C5:1 | Eb5:3 C5:1 | Ab4:2 C5:2 | B4:4"),
        "B": ("Ab Bb Cm Gm Ab Bb Eb G", "C5:3 Eb5:1 | D5:3 Bb4:1 | G4:2 C5:1 Eb5:1 | D5:4 | C5:2 Eb5:2 | F5:3 D5:1 | Eb5:2 Bb4:1 G4:1 | B4:2 D5:2")},
    "lanesrust": {"bpm": 96, "form": "AB",
        "A": ("Cm Ab Eb Bb Cm Ab Fm G", "G5:1 F5:.5 Eb5:.5 C5:2 | Ab4:1 C5:1 Eb5:1 C5:1 | G5:1 Bb5:1 G5:1 Eb5:1 | F5:1.5 D5:.5 Bb4:2 | G5:1 F5:.5 Eb5:.5 C5:2 | Eb5:1 Ab5:1 Eb5:1 C5:1 | C5:1 F5:1 Ab5:1 F5:1 | G5:1 D5:1 B4:2"),
        "B": ("Ab Bb Cm Gm Ab Bb Eb G", "Ab5:1 Eb5:1 C5:2 | Bb5:1 F5:1 D5:2 | G5:1 F5:.5 Eb5:.5 C5:2 | D5:1 G5:1 Bb5:2 | Ab5:1 G5:.5 F5:.5 Eb5:2 | F5:1 Bb5:1 F5:2 | G5:1 F5:1 Eb5:2 | D5:1 G5:1 B5:2")},
    "lanesoruun": {"bpm": 96, "form": "AB",
        "A": ("Cm Ab Eb Bb Cm Ab Fm G", "G4:4 | Ab4:4 | G4:2 Bb4:2 | Bb4:4 | G4:2 Eb4:2 | Ab4:2 C5:2 | C5:4 | B4:2 G4:2"),
        "B": ("Ab Bb Cm Gm Ab Bb Eb G", "Eb5:4 | D5:4 | C5:2 Eb5:2 | D5:4 | Eb5:4 | F5:4 | G5:4 | G5:2 D5:2")},
    "eve": {"bpm": 76, "form": "AABA",
        "A": ("Eb Bb Cm Ab Eb Gm Ab Bb", "G4:4 | F4:2 Bb4:2 | G4:4 | Eb4:2 C4:2 | G4:2 Bb4:2 | D5:3 Bb4:1 | C5:2 Ab4:2 | Bb4:4"),
        "B": ("Ab Eb Fm Cm Ab Eb Fm Bb", "C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | Eb5:4 | Bb4:2 G4:2 | Ab4:2 F4:2 | F4:4")},
    # the song's own tune where the Vharr theme used to be
    "crown": {"bpm": 84, "form": "AABA",
        "A": ("Cm Eb Ab Eb Fm Db Gb Cm", "G4:4 | Eb4:2 G4:2 | Ab4:4 | G4:4 | Ab4:2 C5:2 | Ab4:3 F4:1 | Gb4:4 | Eb4:2 C4:2"),
        "B": ("Ab Eb Fm Eb Ab Bb Cm G", "C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | Eb5:4 | F5:2 D5:2 | Eb5:4 | D5:4")},
    "sketh": {"bpm": 100, "form": "AABA",
        "A": ("Cm Db Cm Gb Fm Db Ab G", "C4:3 Db4:1 | F4:2 Ab4:2 | G4:3 Eb4:1 | Gb4:4 | Ab4:2 C5:2 | Db5:3 Ab4:1 | C5:2 Eb5:2 | D5:4"),
        "B": ("Ab Eb Fm Cm Ab Eb Db G", "C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | Eb5:4 | G5:2 Eb5:2 | F5:2 Db5:2 | D5:4")},
    "held": {"bpm": 60, "form": "A", "span": 4, "A": ("Cm Cm", "r:4 G4:8 r:4 | r:8 Ab4:2 G4:6")},
    # home: the song with its last line at last, and in the major
    "home": {"bpm": 84, "form": "ABCD",
        "A": ("Cm Eb Ab Eb Fm Db Gb Cm", "G4:4 | Eb4:2 G4:2 | Ab4:4 | G4:4 | Ab4:2 C5:2 | Ab4:3 F4:1 | Gb4:4 | Eb4:2 C4:2"),
        "B": ("Ab Eb Fm Eb Ab Bb Cm G", "C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | Eb5:4 | F5:2 D5:2 | Eb5:4 | D5:4"),
        "C": ("C G Am F C G F G", "G4:4 | D5:2 G4:2 | C5:4 | A4:2 C5:2 | E5:4 | D5:2 B4:2 | C5:2 A4:2 | B4:2 D5:2"),
        "D": ("C G Am F C F C C", "G5:4 | D5:2 G5:2 | E5:4 | C5:2 F5:2 | E5:2 G5:2 | A5:4 | G5:4 | G5:4")},
    "trap": {"bpm": 84, "form": "ABCD",
        "A": ("Cm Eb Ab Eb Fm Db Gb Cm", "G4:4 | Eb4:2 G4:2 | Ab4:4 | G4:4 | Ab4:2 C5:2 | Ab4:3 F4:1 | Gb4:4 | Eb4:2 C4:2"),
        "B": ("Ab Eb Fm Eb Ab Gb Db G", "C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | Eb5:4 | Db5:2 Bb4:2 | Ab4:4 | B4:4"),
        "C": ("Cm Cm Ab G Cm Cm Fm G", "C5:4 | G4:2 Eb5:2 | C5:4 | B4:4 | Eb5:2 C5:2 | G5:4 | F5:2 Ab5:2 | G5:4"),
        "D": ("Cm Db Cm Gb Fm Db Cm Cm", "G5:4 | F5:2 Ab5:2 | G5:4 | Gb5:2 Bb5:2 | Ab5:2 F5:2 | Db5:4 | C5:4 | r:4")},
    # ninety seconds, as long as she takes to die
    "breakaway": {"bpm": 96, "form": "ABCDE",
        "A": ("Cm Cm Db Db Cm Cm Gb G", "C4:3 Db4:1 | C4:4 | F4:3 Db4:1 | Ab4:4 | G4:2 Eb4:2 | C5:4 | Bb4:2 Gb4:2 | B4:4"),
        "B": ("Cm Ab Eb Bb Cm Ab Fm G", "C5:3 G4:1 | Eb5:3 C5:1 | Bb4:2 G4:2 | D5:4 | Eb5:3 C5:1 | C5:2 Eb5:2 | F5:3 Ab4:1 | G4:4"),
        "C": ("Ab Eb Fm Eb Ab Gb Db G", "C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | Eb5:4 | Db5:2 Bb4:2 | Ab4:4 | B4:4"),
        "D": ("Cm Ab Fm G Cm Ab Db G", "Eb5:2 C5:2 | Eb5:2 Ab5:2 | F5:3 Ab5:1 | G5:4 | Eb5:1 G5:1 C5:2 | Ab5:3 Eb5:1 | F5:2 Db5:2 | G5:4"),
        "E": ("Ab Bb Ab Bb", "Eb5:4 | F5:4 | Ab5:4 | Bb5:4")},
    "homecoming": {"bpm": 66, "form": "AB",
        "A": ("Cm Eb Ab Eb Fm Ab Bb Eb", "G4:4 | Eb4:2 G4:2 | Ab4:4 | G4:4 | Ab4:2 C5:2 | Ab4:4 | F4:2 Bb4:2 | G4:4"),
        "B": ("Ab Eb Fm Eb Ab Bb Eb Eb", "C5:4 | Bb4:4 | Ab4:2 C5:2 | G4:4 | Eb5:4 | D5:2 Bb4:2 | Eb5:4 | r:4")},
    # --- the war with the Concord: their hymn in the minor, and a light at the end of it
    "accord": {"bpm": 92, "form": "AABA",
        "A": ("Dm Gm F A Bb Gm Gm A", "D4:3 A4:1 | Bb4:3 A4:.5 G4:.5 | A4:2 F4:1 C5:1 | C#5:3 A4:1 | Bb4:3 D5:1 | D5:3 Bb4:1 | G4:1.5 A4:.5 Bb4:2 | A4:4"),
        "B": ("Bb F Gm Dm Bb C A A", "D5:3 F5:1 | C5:3 A4:1 | Bb4:2 D5:2 | A4:4 | D5:2 F5:2 | E5:3 G5:1 | E5:2 C#5:2 | A4:2 E5:2")},
    "vault": {"bpm": 72, "form": "AB",
        "A": ("Dm Dm Bb A Dm F Gm A", "r:4 | D4:2 A4:2 | Bb4:4 | A4:4 | r:2 D5:2 | C5:4 | Bb4:2 G4:2 | A4:4"),
        "B": ("Bb C Dm F Bb Gm A A", "D5:4 | E5:4 | F5:2 D5:2 | C5:4 | D5:2 F5:2 | D5:2 Bb4:2 | C#5:4 | E5:4")},
    # an old officer's march, and she means every bar of it
    "holt": {"bpm": 108, "form": "AABA",
        "A": ("Dm Bb F C Gm Dm A Dm", "D5:1.5 A4:.5 D5:1 F5:1 | D5:2 Bb4:2 | C5:1.5 A4:.5 F4:1 A4:1 | G4:3 E4:1 | Bb4:1.5 D5:.5 G5:2 | F5:2 D5:2 | E5:2 C#5:1 A4:1 | D5:4"),
        "B": ("Bb F Gm Dm Bb F A A", "F5:3 D5:1 | C5:3 A4:1 | D5:2 Bb4:2 | A4:4 | D5:2 F5:2 | A5:3 F5:1 | E5:2 C#5:2 | E5:4")},
    "file": {"bpm": 60, "form": "A", "span": 2, "A": ("Bb F Gm Dm Bb F Gm A", "r:4 D4:4 | A4:6 F4:2 | G4:8 | r:4 A4:4 | D5:6 F5:2 | C5:8 | Bb4:4 G4:4 | A4:8")},
    # the same tune as in the vault, until somebody turns it up
    "beacon": {"bpm": 84, "form": "ABCD",
        "A": ("Dm Dm Bb A Dm F Gm A", "r:4 | D4:2 A4:2 | Bb4:4 | A4:4 | r:2 D5:2 | C5:4 | Bb4:2 G4:2 | A4:4"),
        "B": ("Bb C Dm F Bb Gm A A", "D5:4 | E5:4 | F5:2 D5:2 | C5:4 | D5:2 F5:2 | D5:2 Bb4:2 | C#5:4 | E5:4"),
        "C": ("D A Bm G D A G A", "D5:2 A5:2 | E5:4 | F#5:2 D5:2 | B4:2 D5:2 | D5:2 F#5:2 | A5:3 E5:1 | G5:2 B4:2 | C#5:2 E5:2"),
        "D": ("D G Bm A G A D D", "A5:4 | B5:2 G5:2 | F#5:4 | E5:2 C#5:2 | B4:2 D5:2 | E5:2 A5:2 | F#5:4 | D5:4")},
    # --- the war with the Clans: their own reel, drunk, at war, at work and at last in the major
    "round": {"bpm": 96, "form": "AABA",
        "A": ("Gm F C Gm Bb F Dm Gm", "D5:1 C5:.5 Bb4:.5 G4:2 | A4:1 C5:1 A4:1 F4:1 | G4:1 C5:1 E5:1 C5:1 | D5:1 Bb4:1 G4:2 | D5:1 F5:1 D5:1 Bb4:1 | C5:1.5 A4:.5 F4:2 | A4:1 D5:1 F5:1 E5:1 | D5:1 Bb4:.5 A4:.5 G4:2"),
        "B": ("Eb Bb F Gm Eb Bb D D", "G5:2 Eb5:1 Bb4:1 | F5:2 D5:2 | C5:1 F5:1 A5:1 F5:1 | G5:4 | G5:1 F5:1 Eb5:2 | D5:1 Bb4:1 F5:2 | F#5:2 A5:1 F#5:1 | D5:4")},
    "thunder": {"bpm": 116, "form": "AABA",
        "A": ("Gm F C Gm Bb F Dm Gm", "D5:1 C5:.5 Bb4:.5 G4:2 | A4:1 C5:1 A4:1 F4:1 | G4:1 C5:1 E5:1 C5:1 | D5:1 Bb4:1 G4:2 | D5:1 F5:1 D5:1 Bb4:1 | C5:1.5 A4:.5 F4:2 | A4:1 D5:1 F5:1 E5:1 | D5:1 Bb4:.5 A4:.5 G4:2"),
        "B": ("Eb Bb F Gm Eb Bb D D", "G5:2 Eb5:1 Bb4:1 | F5:2 D5:2 | C5:1 F5:1 A5:1 F5:1 | G5:4 | G5:1 F5:1 Eb5:2 | D5:1 Bb4:1 F5:2 | F#5:2 A5:1 F#5:1 | D5:4")},
    "dock": {"bpm": 92, "form": "AB",
        "A": ("Gm Gm Eb F Gm Bb Cm D", "G4:2 Bb4:2 | D5:4 | Bb4:2 G4:2 | A4:4 | D5:2 Bb4:2 | F5:4 | Eb5:2 C5:2 | F#4:4"),
        "B": ("Eb Bb Cm Gm Eb F D D", "G5:4 | F5:4 | Eb5:2 C5:2 | D5:4 | Bb4:2 Eb5:2 | A4:2 C5:2 | D5:4 | F#5:4")},
    # hammer on one, breath on four
    "kell": {"bpm": 104, "form": "AABA",
        "A": ("Gm Gm Ab Gm Cm Gm Eb D", "G4:1.5 G4:.5 Bb4:1 D5:1 | D5:3 C5:.5 Bb4:.5 | C5:1.5 Ab4:.5 Eb5:2 | D5:4 | Eb5:1.5 C5:.5 G5:2 | D5:2 Bb4:2 | G4:1 Bb4:1 Eb5:2 | D5:4"),
        "B": ("Eb Bb Cm Gm Ab Eb D D", "G5:3 F5:1 | D5:4 | Eb5:3 G5:1 | D5:4 | C5:2 Eb5:2 | G5:3 Bb4:1 | A5:2 F#5:2 | D5:4")},
    "helm": {"bpm": 60, "form": "A", "span": 2, "A": ("Gm Eb Bb F Gm Cm D D", "r:4 G4:2 Bb4:2 | Bb4:6 G4:2 | D5:8 | C5:4 A4:4 | r:4 G4:2 Bb4:2 | Eb5:6 D5:2 | D5:4 C5:4 | A4:8")},
    # one fiddle, then an argument, then everyone: the reel in the major
    "shares": {"bpm": 100, "form": "ABCD",
        "A": ("Gm F C Gm Bb F Dm Gm", "D5:1 C5:.5 Bb4:.5 G4:2 | A4:1 C5:1 A4:1 F4:1 | G4:1 C5:1 E5:1 C5:1 | D5:1 Bb4:1 G4:2 | D5:1 F5:1 D5:1 Bb4:1 | C5:1.5 A4:.5 F4:2 | A4:1 D5:1 F5:1 E5:1 | D5:1 Bb4:.5 A4:.5 G4:2"),
        "B": ("Eb Bb F Gm Eb Bb D D", "G5:2 Eb5:1 Bb4:1 | F5:2 D5:2 | C5:1 F5:1 A5:1 F5:1 | G5:4 | G5:1 F5:1 Eb5:2 | D5:1 Bb4:1 F5:2 | F#5:2 A5:1 F#5:1 | D5:4"),
        "C": ("G D C G Bb F D G", "D5:1 C5:.5 B4:.5 G4:2 | A4:1 D5:1 A4:1 F#4:1 | G4:1 C5:1 E5:1 C5:1 | D5:1 B4:1 G4:2 | D5:1 F5:1 D5:1 Bb4:1 | C5:1.5 A4:.5 F4:2 | A4:1 D5:1 F#5:1 E5:1 | D5:1 B4:.5 A4:.5 G4:2"),
        "D": ("C G D Em C G D G", "G5:2 E5:1 C5:1 | D5:2 B4:2 | A4:1 D5:1 F#5:1 D5:1 | G5:4 | G5:1 F#5:1 E5:2 | D5:1 B4:1 G5:2 | F#5:2 A5:1 F#5:1 | G5:4")},
}

def note(s):
    return NAMES[s[:-1]] + 12 * (int(s[-1]) + 1)

def triad(c):
    """A chord's three notes, close together round middle C."""
    minor = c.endswith("m")
    r = NAMES[c[:-1] if minor else c]
    return sorted((r + k - 53) % 12 + 53 for k in (0, 3 if minor else 4, 7))

def root(c):
    r = NAMES[c[:-1] if c.endswith("m") else c]
    return r + (36 if r >= 4 else 48)          # E2 to Eb3


class Theme:
    """A theme laid out along its form, and helpers that write parts for it."""
    def __init__(self, name):
        d = THEMES.get(name) or STORY[name]
        self.name, self.beat = name, 60.0 / d["bpm"]
        self.chords, self.tune, self.secs = [], [], []
        at = 0.0
        for k, s in enumerate(d["form"]):
            cs, mel = d[s][0].split(), d[s][1].split("|")
            span = 4.0 * d.get("span", 1)
            a = at
            for c, bar in zip(cs, mel):
                self.chords.append((at, span, c))
                b = at
                for tok in bar.split():
                    n, l = tok.split(":")
                    if n != "r":
                        self.tune.append((b, float(l), note(n), 100))
                    b += float(l)
                assert abs(b - at - span) < 1e-6, (name, s, bar)
                at += span
            # long sections count as two halves
            half = (at - a) / (2 if span > 4 else 1)
            for h in range(2 if span > 4 else 1):
                self.secs.append((a + h * half, a + (h + 1) * half))
        self.beats = at
        self.n = int(round(at * self.beat * SR))

    def chord(self, b):
        b %= self.beats
        for s, d, c in self.chords:
            if s <= b < s + d:
                return c

    def mel(self, secs=None, o=0, v=0):
        return [(b, d * 0.97, m + o, x + v) for b, d, m, x in self.tune if self.in_(b, secs)]

    def in_(self, b, secs):
        return secs is None or any(self.secs[k][0] <= b < self.secs[k][1] for k in secs)

    def pads(self, secs=None, o=0, v=75, low=False, fifths=False):
        out = []
        for s, d, c in self.chords:
            if self.in_(s, secs):
                t = triad(c)
                if fifths:
                    r = root(c); t = [r + 12, r + 19]
                out += [(s, d * 0.99, m + o, v) for m in t] + ([(s, d * 0.99, root(c) + o, v)] if low else [])
        return out

    def run(self, step, pat, secs=None, o=0, v=75, acc=18, gate=0.8):
        """A pattern over the chord: 0 root, 1 its octave, 2 3 4 the triad, 5 up; None rests."""
        out = []
        for i in range(int(round(self.beats / step))):
            b = i * step
            p = pat[i % len(pat)]
            if p is None or not self.in_(b, secs):
                continue
            c = self.chord(b)
            t = [root(c), root(c) + 12] + triad(c) + [triad(c)[0] + 12]
            out.append((b, step * gate, t[p] + o, v + (acc if i % int(round(1 / step)) == 0 else 0)))
        return out

    def hits(self, pat, secs=None, bar=4.0):
        """Drum hits [(beat in the bar, note, velocity)] every bar."""
        out = []
        for k in range(int(self.beats / bar)):
            out += [(k * bar + b, 0.5, m, v) for b, m, v in pat if self.in_(k * bar, secs)]
        return out

    def at(self, beats, x=1.0):
        return [(b, x) for b in beats]

    def every(self, pat, secs=None, bar=4.0):
        return [(b, v / 100.0) for b, _, _, v in self.hits([(b, 0, v) for b, v in pat], secs, bar)]

    def fill(self):
        """The last two beats of each section, for a roll into the next."""
        return [z - 2.0 for _, z in self.secs]


# --------------------------------------------------------------- the sound

def filt(x, fc, kind="low", o=2):
    from scipy.signal import butter, sosfilt
    return sosfilt(butter(o, min(fc, SR * 0.45), kind, fs=SR, output="sos"), x, axis=0)

def T(d):
    return np.arange(int(SR * d)) / SR

class Buf:
    """Where a piece is rendered: its loop plus a tail that wraps round."""
    def __init__(self, beat, n, tail=6.0):
        self.beat, self.n, self.N = beat, n, n + int(SR * tail)

def sf(b, prog, notes, bank=0, cc=None):
    """Notes (beat, beats, midi, velocity) on one soundfont instrument."""
    import mido
    if not notes:
        return np.zeros((b.N, 2))
    tr = mido.MidiTrack()
    ch = 9 if bank == 128 else 0
    ev = [(0, 0, mido.Message("program_change", channel=ch, program=prog))]
    for at, d, m, v in notes:
        at = max(0.0, at + rng.normal(0, 0.006))
        ev += [(at, 2, mido.Message("note_on", channel=ch, note=int(m), velocity=int(np.clip(v + rng.normal(0, 3), 1, 127)))),
               (at + d, 1, mido.Message("note_off", channel=ch, note=int(m)))]
    if cc:
        g = np.arange(cc[0][0], cc[-1][0] + 0.01, 0.25)
        ev += [(at, 0, mido.Message("control_change", channel=ch, control=11, value=int(x))) for at, x in zip(g, np.interp(g, [c[0] for c in cc], [c[1] for c in cc]))]
    ev.sort(key=lambda e: (e[0], e[1]))
    last = 0
    for at, _, m in ev:
        t = int(round(at * 480))
        tr.append(m.copy(time=t - last))
        last = t
    mf = mido.MidiFile(ticks_per_beat=480)
    tr.insert(0, mido.MetaMessage("set_tempo", tempo=int(round(b.beat * 1e6))))
    mf.tracks.append(tr)
    with tempfile.TemporaryDirectory() as d:
        mf.save(d + "/x.mid")
        subprocess.run(["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-g", "0.5", "-r", str(SR), "-F", d + "/x.wav", SF, d + "/x.mid"], check=True, capture_output=True)
        with wave.open(d + "/x.wav") as w:
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, 2).astype(float) / 32768
    y = np.zeros((b.N, 2))
    k = min(b.N, len(x))
    y[:k] = x[:k]
    return y

def syn(b, notes, shape="saw", a=0.01, d=0.2, s=0.7, r=0.15, det=0.006, voices=5, fc=None):
    """A wide detuned analogue synth."""
    y = np.zeros((b.N, 2))
    for at, dur, m, v in notes:
        i = int(at * b.beat * SR)
        n = min(int(SR * (dur * b.beat + r * 3)), b.N - i)
        t = np.arange(n) / SR
        f = 440 * 2 ** ((m - 69) / 12)
        h = dur * b.beat
        e = np.where(t < a, t / a, s + (1 - s) * np.exp(-(t - a) / d)) * np.where(t < h, 1, np.exp(-(t - h) / r)) * np.minimum(1, (n - np.arange(n)) / 200)
        for k in range(voices):
            q = (k - (voices - 1) / 2) / max(1, (voices - 1) / 2)
            p = (f * (1 + det * q) * t + rng.random()) % 1
            w = 2 * p - 1 if shape == "saw" else np.where(p < 0.5, 1.0, -1.0) if shape == "sq" else np.sin(2 * np.pi * p)
            w = w * e * v / 100 / voices
            y[i:i + n, 0] += w * (1 - 0.7 * max(0, q))
            y[i:i + n, 1] += w * (1 + 0.7 * min(0, q))
    return filt(y, fc) if fc else y

def drum(b, at, one):
    y = np.zeros((b.N, 2))
    for q, v in at:
        i = int(q * b.beat * SR)
        n = min(len(one), b.N - i)
        y[i:i + n] += one[:n, None] * v
    return y

def kick():
    t = T(0.5)
    return np.tanh(2 * np.sin(2 * np.pi * (48 * t + 4 * (1 - np.exp(-t / 0.03)))) * np.exp(-t / 0.16))

def snare():
    t = T(0.6)
    return filt(rng.normal(size=len(t)), 900, "high") * 0.35 * np.where(t < 0.2, np.exp(-t / 0.22), np.exp(-0.9 - (t - 0.2) / 0.03)) + np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.08) * 0.7

def boom():
    t = T(3.0)
    return np.sin(2 * np.pi * (32 * t + 2.4 * (1 - np.exp(-t / 0.06)))) * np.exp(-t / 0.8) + 0.5 * filt(rng.normal(size=len(t)), 400) * np.exp(-t / 0.35)

def clank():
    t = T(0.5)
    return sum(np.sin(2 * np.pi * f * t) * np.exp(-t / d) * a for f, d, a in ((523, 0.09, 1), (1187, 0.06, 0.8), (1931, 0.04, 0.6), (3120, 0.03, 0.4)))

def riser(b, spans):
    y = np.zeros((b.N, 2))
    for a, z in spans:
        i, j = int(a * b.beat * SR), int(z * b.beat * SR)
        k = np.arange(j - i) / (j - i)
        for c in range(2):
            w = rng.normal(size=j - i)
            y[i:j, c] += (filt(w, 1500, "high") * k + filt(w, 900) * (1 - k)) * k ** 3
    return y

def rms(x):
    m = SR // 10
    f = np.sqrt(np.mean(x[:len(x) // m * m].reshape(-1, m, 2) ** 2, axis=(1, 2)))
    f = f[f > f.max() * 0.1]
    return float(np.sqrt(np.mean(f ** 2))) if len(f) else 0.0

def hall(x, t60=2.8, fc=5000):
    from scipy.signal import fftconvolve
    n = int(SR * t60)
    t = np.arange(n) / SR
    ir = filt(rng.normal(size=(n, 2)), fc, o=1) * np.exp(-6.9 * t / t60)[:, None]
    ir[: int(0.025 * SR)] = 0
    ir /= np.sqrt((ir ** 2).sum(0))
    ir = filt(ir, 180, "high", 1)
    return np.stack([fftconvolve(x[:, c], ir[:, c])[: len(x)] for c in (0, 1)], 1)

def mix(b, parts, level, loop=True, squeeze=0.35):
    """parts: (sound, dB, pan -1..1, hall send). To a loop at this loudness."""
    dry = np.zeros((b.N, 2))
    wet = np.zeros((b.N, 2))
    for x, db, p, s in parts:
        r = rms(x)
        if r <= 0.0:
            continue
        x = x * 10 ** (db / 20) / r * np.array([np.cos((p + 1) * np.pi / 4), np.sin((p + 1) * np.pi / 4)]) * 1.41
        dry += x
        wet += x * s
    y = filt(dry + hall(wet) * 0.8, 30, "high")
    if loop:
        tail = y[b.n:]
        y = y[: b.n].copy()
        y[: len(tail)] += tail          # what rings on wraps round to the start
    e = np.sqrt(np.maximum(1e-9, np.convolve(np.concatenate([(y ** 2).mean(1)] * (3 if loop else 1)), np.ones(SR // 8) / (SR // 8), "same")))
    e = e[b.n: 2 * b.n] if loop else e
    ref = np.percentile(e, 60)
    y = y * (np.maximum(e, ref) / ref)[:, None] ** -squeeze
    y = y * 10 ** (level / 20) / rms(y)
    top = 0.62
    return np.where(abs(y) > top, np.sign(y) * (top + 0.25 * np.tanh((abs(y) - top) / 0.25)), y)

def write(name, y, q):
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        with wave.open(d + "/x.wav", "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", d + "/x.wav", "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "libvorbis", "-q:a", str(q), os.path.join(OUT, name + ".ogg")], check=True)


# --------------------------------------------------------- the arrangements
# General MIDI programs used: 21 accordion 24 nylon 25 steel guitar 27 clean
# guitar 29 overdrive 32 upright 42 cello 43 basses 44 tremolo 45 pizzicato
# 46 harp 47 timpani 48 strings 49 slow strings 52 choir 53 voices 56 trumpet
# 57 trombone 58 tuba 59 muted trumpet 60 horn 61 brass 68 oboe 71 clarinet
# 75 pan flute 77 shakuhachi 14 bells 105 banjo 108 kalimba 110 fiddle
# 115 woodblock 116 taiko. Bank 128: 0 kit, 48 orchestral.

def crash(t, b, secs, v=100):
    return sf(b, 48, [(t.secs[k][0], 2, 49, v) for k in secs], 128)

def roll(t, b, m=38, bank=128, prog=48, v=35, beats=2.0):
    out = []
    for z in [z for _, z in t.secs]:
        out += [(z - beats + k * 0.125, 0.125, m, v + 75 * (k / (beats * 8)) ** 1.5) for k in range(int(beats * 8))]
    return sf(b, prog, out, bank)

def calm(name, t, b):
    n = len(t.secs)
    if name == "you":
        return [(syn(b, t.pads(o=0, low=True, v=75), a=1.4, r=0.9, fc=650), -22, 0, .5),
            (sf(b, 60, t.mel([0, 1])), -20, -.25, .7), (sf(b, 27, t.mel([2, 3], 0, -10)), -20, .2, .7), (sf(b, 48, t.mel([2, 3], 12, -35)), -26, -.1, .6),
            (sf(b, 49, t.pads([1, 2, 3], 0, 60)), -24, 0, .5),
            (syn(b, t.run(.5, [1, 4, 3, 5, 4, 3, 5, 3], [1, 2, 3], 12, 55), "sq", .003, .15, .2, .1, voices=3, fc=1700), -27, .3, .5),
            (sf(b, 46, t.run(1, [1, 3, 4, 5], [0, 2], 12, 50)), -28, .4, .6), (sf(b, 43, [(s, d, root(c), 70) for s, d, c in t.chords]), -25, 0, .3)]
    if name == "concord":
        return [(sf(b, 49, t.pads(None, 0, 65, True)), -21, 0, .5), (sf(b, 60, t.mel([0, 2], 0, -20)), -20, -.3, .6), (sf(b, 68, t.mel([1], 0, -15)), -22, .2, .6),
            (sf(b, 48, t.mel([1, 2, 3], 12, -35)), -24, -.2, .5), (sf(b, 60, t.mel([3], 0, -15)), -21, -.3, .6), (sf(b, 53, t.pads([2, 3], 12, 70)), -25, 0, .7),
            (sf(b, 46, t.run(.5, [0, 2, 3, 4, 5, 4, 3, 2], None, 12, 50)), -26, .4, .5), (syn(b, t.pads(None, -12, 70, True), a=1.2, r=.8, fc=420), -25, 0, .3),
            (sf(b, 14, [(s, 4, 74, 60) for s, _ in t.secs]), -31, .3, .8)]
    if name == "vharr":
        dr = [(s, d, m, 80) for s, d, c in t.chords for m in (24 + 12, 24 + 19)]
        return [(syn(b, dr, a=.8, d=1, r=.8, det=.012, fc=320), -18, 0, .3), (syn(b, t.mel(None, -12, -15), a=.25, r=.6, det=.014, voices=7, fc=850), -21, 0, .6),
            (sf(b, 52, t.pads([1, 2, 3], -12, 70)), -22, 0, .8), (sf(b, 44, t.pads([2, 3], 0, 60)), -26, .2, .5),
            (sf(b, 115, t.hits([(0, 76, 60), (.75, 70, 45), (1.5, 76, 55), (2.75, 72, 45), (3.25, 70, 40)])), -29, .4, .8),
            (sf(b, 116, t.hits([(0, 43, 90), (1.5, 45, 60), (3, 43, 70)])), -22, -.1, .6), (sf(b, 42, t.mel([2], -12, -20)), -22, -.3, .5),
            (syn(b, t.run(.75, [5, 3, 4], [1, 3], 24, 40), "sin", .005, .12, .1, .2, voices=3), -32, .3, .9)]
    if name == "rust":
        return [(sf(b, 25, t.run(.5, [0, 2, 3, 4, 1, 4, 3, 2], None, 0, 70)), -20, -.35, .25), (sf(b, 105, t.run(.5, [None, 5, 4, None, 3, 5, None, 4], [1, 2, 3], 0, 60)), -25, .4, .3),
            (sf(b, 110, t.mel([0, 2, 3], 0, -15)), -21, .15, .5), (sf(b, 21, t.mel([1], 0, -20)), -22, .2, .4), (sf(b, 21, t.pads([2, 3], 0, 55)), -26, .3, .4),
            (sf(b, 32, t.run(1, [0, None, 1, None], None, 0, 85)), -20, 0, .15), (sf(b, 0, t.hits([(1, 39, 55), (3, 39, 60), (0, 36, 60), (2, 36, 50), (1.5, 82, 45), (3.5, 82, 45)], [1, 2, 3]), 128), -26, 0, .4),
            (sf(b, 42, [(s, d, root(c), 65) for s, d, c in t.chords]), -26, -.2, .4), (syn(b, t.pads(None, 0, 60, True), a=1, r=.6, fc=500), -28, 0, .3)]
    if name == "oruun":
        return [(sf(b, 108, t.run(.5, [1, 4, 3, 5, 2, 4, 5, 3], None, 12, 60)), -23, -.3, .6), (sf(b, 77, t.mel([0, 2], 0, -20)), -21, .2, .8), (sf(b, 75, t.mel([1, 3], 0, -20)), -21, .15, .8),
            (sf(b, 53, t.pads(None, 0, 70)), -23, 0, .8), (sf(b, 53, t.mel([2, 3], 12, -25)), -27, -.2, .9), (syn(b, t.pads(None, 0, 70, False, True), "sin", 1.5, 1, .9, 1.2, voices=5, fc=1200), -22, 0, .5),
            (sf(b, 14, [(s + 2, 3, triad(c)[2] + 12, 50) for s, d, c in t.chords[::2]]), -31, .4, .9), (sf(b, 46, t.run(1, [0, 3, 5, 4], [1, 2, 3], 12, 50)), -27, .3, .6),
            (sf(b, 116, t.hits([(0, 48, 50), (2.5, 52, 35)], [2, 3])), -28, 0, .7)]
    if name == "outlaw":
        return [(sf(b, 32, t.run(.5, [0, None, 0, 1, None, 0, 4, None], None, 0, 85)), -19, 0, .15), (sf(b, 45, t.run(.5, [None, 3, None, 4, None, 3, 5, None], None, 12, 65)), -24, .35, .4),
            (sf(b, 59, t.mel([0, 2], 0, -15)), -20, -.2, .6), (sf(b, 71, t.mel([1, 3], 0, -20)), -21, .2, .5), (sf(b, 27, t.pads([1, 2, 3], 0, 60)), -27, -.4, .6),
            (sf(b, 0, t.hits([(0, 36, 55), (1, 37, 60), (3, 37, 65), (0, 42, 45), (.75, 42, 35), (1.5, 42, 40), (2, 42, 45), (2.75, 42, 35), (3.5, 46, 35)]), 128), -26, 0, .3),
            (syn(b, t.run(.25, [0, None, None, 0, None, None, 1, None], [2, 3], 0, 70), "saw", .003, .1, .3, .05, fc=700), -26, 0, .2), (sf(b, 49, t.pads([2, 3], 0, 50)), -27, 0, .5)]

def war(name, t, b):
    n = len(t.secs)
    lead = [1, 2, 3]
    if name == "you":
        return [(syn(b, t.run(.25, [0, 0, 0, 1, 0, 0, 1, 0], None, 0, 95, 10), a=.003, d=.15, s=.5, r=.04, fc=1000), -18, 0, .05),
            (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 80, 25, .7)), -21, -.35, .3), (sf(b, 43, t.run(.5, [0, 0, 1, 0], None, 0, 95)), -22, .3, .2),
            (sf(b, 60, t.mel(lead, 0, 10)), -17, -.3, .45), (sf(b, 61, t.mel([2, 3], 0, 5)), -19, .25, .4), (sf(b, 48, t.mel([2, 3], 12, -10)), -22, -.1, .4),
            (sf(b, 57, t.pads(None, -12, 85, True)), -23, .3, .35), (drum(b, t.every([(0, 100), (1, 85), (2, 100), (3, 85)]), kick()), -17, 0, .05), (drum(b, t.every([(1, 100), (3, 100)]), snare()), -20, 0, .4),
            (sf(b, 116, t.hits([(0, 45, 115), (1.5, 50, 85), (2.5, 45, 100), (3.5, 52, 95)])), -18, 0, .4), (roll(t, b), -25, .1, .4), (crash(t, b, range(n)), -28, .1, .5)]
    if name == "concord":
        return [(sf(b, 48, t.hits([(q, 38, v) for q, v in ((0, 100), (.5, 50), (.75, 55), (1, 90), (1.5, 55), (2, 100), (2.5, 50), (2.75, 55), (3, 90), (3.25, 55), (3.5, 65), (3.75, 60))]), 128), -21, .1, .35),
            (sf(b, 47, t.hits([(0, 38, 110), (2, 45, 95), (3, 45, 85)])), -20, 0, .4), (sf(b, 116, t.hits([(0, 43, 110), (2, 43, 95)])), -18, 0, .4), (drum(b, t.every([(0, 100), (2, 100)]), kick()), -19, 0, .05),
            (sf(b, 48, t.run(.25, [1, 1, 3, 4], None, 0, 80, 25, .7)), -21, -.35, .3), (syn(b, t.run(.5, [0, 0, 1, 0], None, 0, 90), a=.005, d=.2, s=.6, r=.06, fc=750), -19, 0, .05),
            (sf(b, 56, t.mel([1, 3], 0, 10)), -18, .3, .45), (sf(b, 60, t.mel(None, 0, 10)), -18, -.3, .45), (sf(b, 61, t.pads([2], 0, 95)), -21, .1, .4), (sf(b, 48, t.mel([2, 3], 12, 0)), -20, -.1, .45),
            (sf(b, 58, [(s, d, root(c) - (0 if root(c) < 43 else 12), 100) for s, d, c in t.chords]), -21, 0, .3), (roll(t, b), -25, .1, .4), (crash(t, b, range(n)), -28, .1, .5)]
    if name == "vharr":
        p = [(0, 41, 120), (.75, 45, 90), (1.5, 41, 110), (2.25, 48, 85), (3, 41, 110), (3.5, 45, 95), (3.75, 45, 80)]
        return [(sf(b, 116, t.hits(p)), -14, 0, .45), (drum(b, t.every([(0, 100), (1.5, 85), (3, 95)]), kick()), -17, 0, .1), (drum(b, t.every([(0, 100)], [0, 2]), boom()), -20, 0, .3),
            (syn(b, t.run(.25, [0, 0, 0, 0, 0, 0, 1, 0], None, 0, 95, 15), a=.003, d=.12, s=.5, r=.04, det=.015, voices=7, fc=1100), -17, 0, .1),
            (sf(b, 58, t.mel(None, -24, 15)), -18, 0, .4), (sf(b, 57, t.mel([1, 2, 3], -12, 15)), -18, .25, .4), (syn(b, t.mel([2, 3], 0, 0), a=.05, r=.3, det=.018, voices=7, fc=2600), -21, -.1, .5),
            (sf(b, 44, t.pads(None, 0, 95)), -22, -.2, .4), (sf(b, 52, t.pads([1, 3], -12, 105)), -20, 0, .6), (sf(b, 115, t.hits([(0, 76, 90), (.5, 70, 60), (.75, 76, 80), (1.5, 72, 85), (2.25, 76, 80), (2.5, 70, 60), (3, 72, 85)])), -27, .4, .6),
            (riser(b, [(z - 4, z) for _, z in t.secs]), -29, 0, .3), (crash(t, b, range(n)), -29, .1, .5)]
    if name == "rust":
        return [(sf(b, 0, t.hits([(0, 36, 115), (1, 38, 105), (1.5, 36, 85), (2, 36, 110), (3, 38, 110), (3.5, 36, 80)] + [(k * .5, 42, 70 - 20 * (k % 2)) for k in range(8)]), 128), -17, 0, .2),
            (sf(b, 116, t.hits([(0, 45, 105), (.75, 50, 75), (2, 45, 100), (2.75, 50, 75), (3.5, 52, 85)])), -19, 0, .4), (sf(b, 0, t.hits([(1, 39, 95), (3, 39, 100)]), 128), -25, -.1, .4),
            (sf(b, 29, t.run(.5, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 95)), -22, -.4, .2), (sf(b, 25, t.run(.25, [0, 4, 3, 4, 1, 4, 3, 4], None, 0, 85)), -22, .4, .2), (sf(b, 33, t.run(.5, [0, 0, 0, 1], None, 0, 105)), -18, 0, .05),
            (sf(b, 110, t.mel([0, 1, 3], 0, 5)), -20, .15, .4), (sf(b, 57, t.mel([1, 3], -12, 10)), -19, -.2, .4), (sf(b, 61, t.mel([2], 0, 10)), -19, .1, .4), (sf(b, 60, t.pads([1, 2, 3], 0, 90)), -22, -.2, .4),
            (drum(b, t.every([(0, 100), (2.5, 70)]), clank()), -31, .35, .4), (roll(t, b), -26, .1, .3), (crash(t, b, range(n)), -28, .1, .4)]
    if name == "oruun":
        return [(sf(b, 116, t.hits([(0, 48, 110), (1, 52, 70), (1.5, 48, 95), (2.5, 52, 80), (3, 48, 100), (3.5, 55, 75)])), -17, 0, .5), (drum(b, t.every([(0, 100), (1.5, 80), (3, 90)]), kick()), -19, 0, .1),
            (sf(b, 108, t.run(.25, [1, 4, 5, 4, 3, 5, 4, 3], None, 12, 80, 20)), -23, -.3, .4), (sf(b, 48, t.run(.5, [0, 3, 4, 5], None, 0, 85)), -21, .3, .35), (syn(b, t.run(.5, [0, 0, 1, 0], None, 0, 85), a=.005, d=.2, s=.6, r=.08, fc=650), -19, 0, .1),
            (sf(b, 77, t.mel([0, 1], 0, 5)), -20, .2, .6), (sf(b, 60, t.mel([1, 2, 3], 0, 5)), -18, -.3, .5), (sf(b, 53, t.pads(None, 12, 100)), -21, 0, .7), (sf(b, 48, t.mel([2, 3], 12, -5)), -21, -.1, .5), (crash(t, b, range(n), 85), -30, .1, .6)]
    if name == "outlaw":
        return [(syn(b, t.run(.25, [0, None, 0, 1, None, 0, 1, 0], None, 0, 95, 15), a=.003, d=.12, s=.5, r=.04, det=.01, fc=1300), -17, 0, .05), (drum(b, t.every([(0, 100), (1.75, 70), (2.5, 95)]), kick()), -17, 0, .05), (drum(b, t.every([(1, 100), (3, 100)]), snare()), -20, 0, .3),
            (sf(b, 0, t.hits([(k * .25, 42, 75 - 25 * (k % 4 != 2)) for k in range(16)]), 128), -27, .2, .1), (sf(b, 48, t.run(.25, [1, 3, 1, 4], None, 0, 80, 25, .6)), -21, -.35, .3),
            (sf(b, 61, [(s + q, .35, m, v) for s, _, c in t.chords for q, v in ((0, 105), (1.5, 95), (2.75, 90)) for m in triad(c)]), -20, .2, .35), (sf(b, 56, t.mel([1, 2, 3], 0, 5)), -18, .2, .45), (sf(b, 57, t.mel([2, 3], -12, 10)), -19, -.25, .4),
            (sf(b, 27, t.mel([0], 0, 0)), -21, -.2, .5), (sf(b, 116, t.hits([(0, 45, 105), (2.5, 50, 90), (3.5, 52, 80)])), -20, 0, .4), (roll(t, b), -26, .1, .3), (crash(t, b, range(n)), -29, .1, .4)]

def breath(t, lo=45, hi=115):
    """Everyone breathing in and out together, once every two bars."""
    c = []
    for k in range(int(t.beats / 8)):
        c += [(k * 8, lo), (k * 8 + 3, hi), (k * 8 + 6, hi * .8), (k * 8 + 7.75, lo)]
    return c

def story(name, t, b):
    n = len(t.secs)
    if name == "song_calm":
        return [(sf(b, 53, t.pads(None, 0, 85), cc=breath(t)), -20, 0, .9), (sf(b, 53, t.mel(None, 0, 5), cc=breath(t, 80, 120)), -18, -.15, .8), (sf(b, 52, t.mel([1, 2, 3], 12, -20), cc=breath(t)), -23, .25, .9),
            (sf(b, 53, t.mel(None, -12, 0), cc=breath(t, 70, 120)), -20, .3, .7), (sf(b, 52, t.pads([2, 3], 12, 60), cc=breath(t)), -25, 0, .9), (sf(b, 42, [(s, d, root(c), 60) for s, d, c in t.chords if t.in_(s, [1, 2, 3])]), -25, -.2, .6),
            (sf(b, 14, [(s + 2, 3, triad(c)[1] + 12, 45) for s, d, c in t.chords[::4]]), -33, .4, .9), (syn(b, t.pads(None, 0, 60, True), "sin", 1.6, 1, .9, 1.4, fc=700), -26, 0, .5)]
    if name == "song_voices":       # behind glass, over the Vharr's drums
        v = [(sf(b, 53, t.mel(None, 12, 15)), -18, -.4, 1), (sf(b, 52, t.mel(None, 12, 0)), -19, .4, 1), (sf(b, 53, t.mel(None, 0, 10)), -20, 0, .9)]
        return [(filt(filt(x, 450, "high"), 3200), db, p, w) for x, db, p, w in v]
    if name == "moot_calm":
        return [(sf(b, 0, t.hits([(0, 36, 110), (2, 36, 100), (1, 39, 105), (3, 39, 110), (3.5, 39, 70)]), 128), -19, 0, .35), (sf(b, 116, t.hits([(0, 45, 100), (.75, 50, 60), (2, 45, 95), (3.5, 50, 75)])), -20, 0, .35),
            (sf(b, 110, t.mel([0, 1, 3], 0, 5)), -18, .2, .35), (sf(b, 110, t.mel([1, 3], 12, -25)), -25, -.3, .4), (sf(b, 21, t.mel([2], 0, 10)), -18, -.2, .3), (sf(b, 21, t.pads(None, 0, 80)), -22, -.3, .3),
            (sf(b, 25, t.run(.25, [0, 4, 3, 4, 1, 4, 3, 4], None, 0, 80)), -21, -.45, .2), (sf(b, 105, t.run(.5, [5, 4, 3, 4], [1, 2, 3], 0, 75)), -23, .45, .2), (sf(b, 32, t.run(1, [0, 1, 0, 1], None, 0, 100)), -18, 0, .1),
            (sf(b, 52, t.mel([1, 3], -12, 10)), -20, 0, .4), (sf(b, 52, t.mel([3], 0, 0)), -22, .2, .4), (sf(b, 57, t.mel([3], -12, 0)), -22, -.2, .35), (drum(b, t.every([(1, 100), (3, 100)], [1, 2, 3]), clank()), -31, .4, .4)]
    if name == "brood_calm":
        beat2 = [(q, v) for k in range(int(t.beats / 4)) for q, v in ((k * 4, 1.0), (k * 4 + .6, .6))]
        air = np.stack([filt(filt(rng.normal(size=b.N), 420), 90, "high") for _ in (0, 1)], 1) * (.5 - .5 * np.cos(2 * np.pi * np.arange(b.N) / (b.beat * 8 * SR)))[:, None] ** 2
        return [(drum(b, beat2, boom()[: int(SR * .9)] * np.exp(-T(.9) / .25)), -16, 0, .35), (air, -27, 0, .4), (syn(b, [(s, d, 36, 80) for s, d, _ in t.chords], a=1.5, r=1.2, det=.012, fc=260), -24, 0, .3),
            (sf(b, 53, t.mel(None, 12, -45)), -27, .3, 1), (sf(b, 44, t.pads([2], 12, 35)), -32, -.4, .7), (sf(b, 115, t.hits([(1.75, 70, 40), (2, 72, 30), (3.5, 68, 35)], [1, 2])), -36, .6, 1),
            (sf(b, 14, [(s, 4, 78, 40) for s, _ in t.secs]), -36, -.5, 1)]
    if name == "brood_war":
        return [(drum(b, t.every([(0, 100), (.5, 60), (2, 100), (2.5, 60)]), kick()), -16, 0, .2), (sf(b, 116, t.hits([(0, 41, 110), (.75, 45, 80), (1.5, 41, 95), (2.25, 48, 80), (3, 41, 105), (3.5, 45, 90)])), -17, 0, .45),
            (syn(b, t.run(.25, [0, 0, 1, 0], None, 0, 95, 15), a=.003, d=.1, s=.4, r=.04, det=.014, voices=7, fc=950), -18, 0, .1), (sf(b, 57, [(k * 4 + q, 1, m, 105) for k in range(int(t.beats / 4)) for q, m in ((0, 48), (1, 49), (2, 48), (3, 49))]), -21, .3, .4),
            (sf(b, 44, t.pads(None, 12, 95)), -21, -.2, .4), (sf(b, 58, t.mel(None, -12, 20)), -20, 0, .4), (sf(b, 115, t.run(.25, [5, None, 5, 5], None, 12, 70)), -28, .4, .5), (sf(b, 52, t.pads([1, 2], 0, 105)), -21, 0, .6), (crash(t, b, range(n)), -29, 0, .5)]
    if name == "escape":            # one more thing on the pile every twenty seconds
        return [(syn(b, t.run(.25, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 95, 15), a=.003, d=.13, s=.5, r=.04, det=.012, voices=7, fc=1000), -18, 0, .05), (drum(b, t.every([(0, 100), (1, 80), (2, 100), (3, 80)]), kick()), -17, 0, .05),
            (sf(b, 115, t.run(1, [5], None, 12, 85)), -27, .3, .4), (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 85, 25, .7)), -21, -.35, .3), (sf(b, 116, t.hits([(0, 45, 110), (1.5, 50, 85), (2.5, 45, 100), (3.5, 52, 95)], lead := [1, 2, 3])), -18, 0, .4),
            (sf(b, 60, t.mel(None, 0, 10)), -18, -.3, .4), (sf(b, 57, t.pads(lead, -12, 90, True)), -21, .3, .35), (drum(b, t.every([(1, 100), (3, 100)], [2, 3]), snare()), -19, 0, .35), (sf(b, 56, t.mel([2, 3], 0, 15)), -18, .25, .4),
            (sf(b, 48, t.mel([2, 3], 12, 5)), -20, -.1, .4), (sf(b, 52, t.pads([3], 12, 120)), -17, 0, .55), (sf(b, 116, t.run(.25, [0, 0, 1, 0], [3], 0, 85)), -20, 0, .4), (roll(t, b), -23, .1, .4), (crash(t, b, range(n), 115), -26, .1, .5),
            (riser(b, [(z - 6, z) for _, z in t.secs]), -26, 0, .3)]
    if name in ACT3:
        return act3(name, t, b)
    if name in LIGHT:
        return light(name, t, b)
    if name in HANDS:
        return hands(name, t, b)
    return [(sf(b, 49, t.pads(None, 0, 60, True)), -21, 0, .7), (sf(b, 49, t.pads([0], 12, 40)), -26, .2, .8), (sf(b, 53, t.mel(None, 0, -20)), -21, 0, .9), (sf(b, 60, t.mel(None, 0, -45)), -26, -.3, .8),       # choice
        (sf(b, 46, [(s, 3, m + 12, 45) for s, _, c in t.chords[::2] for m in (triad(c)[0],)]), -28, .4, .8), (syn(b, t.pads(None, -12, 60, True), a=2, r=1.6, fc=350), -25, 0, .4), (sf(b, 47, [(s, 2, root(c), 40) for s, _, c in t.chords[::4]]), -29, 0, .7)]

ACT3 = {"lanes_0": -21, "lanes_concord": -20, "lanes_rust": -21, "lanes_oruun": -21, "eve": -22, "crown_war": -17.5, "crown_turn": -17,
    "heart_0": -26, "heart_1": -25, "heart_2": -24, "heart_3": -22, "sketh_war": -18, "sketh_peak": -19.5, "held": -25, "home": -17.5, "trap": -18, "breakaway": -17, "homecoming": -24}
# The Concord's war (content_act3.py patient_light).
LIGHT = {"lanes_vharr": -21, "lanes_lantern": -22, "accord_war": -17.5, "accord_turn": -17, "vault_0": -25, "vault_1": -23, "vault_2": -22, "holt_war": -18, "holt_doors": -20, "holt_light": -19, "file": -25, "beacon": -17.5}
# The Clans' war (content_first_hands.py).
HANDS = {"round": -21, "thunder_war": -17.5, "thunder_turn": -17, "dock_0": -24, "dock_1": -22, "dock_2": -21, "kell_hammer": -18, "kell_pour": -20, "kell_names": -19, "helm": -25, "shares": -18}
ONCE = ["escape", "home", "trap", "breakaway", "homecoming", "beacon", "shares"]          # played through, not looped
WIDE = ONCE + ["song_calm", "choice", "eve", "held", "heart_0", "file", "vault_0", "helm", "dock_0"]       # keep their quiet and loud

def act3(name, t, b):
    n = len(t.secs)
    if name == "lanes_0":           # three spires between you and everyone else
        return [(syn(b, t.run(.25, [0, None, 0, 0, None, 0, 1, None], None, 0, 80, 15), a=.003, d=.1, s=.3, r=.04, det=.01, fc=700), -19, 0, .1), (sf(b, 44, t.pads(None, 12, 60)), -23, -.3, .5), (sf(b, 45, t.run(.5, [3, None, 4, None], None, 12, 60)), -25, .4, .4),
            (sf(b, 116, t.hits([(0, 43, 85), (2.5, 45, 60)])), -21, 0, .4), (drum(b, t.every([(0, 90), (2, 70)]), kick()), -21, 0, .05), (syn(b, t.pads(None, -12, 70, True), a=1, r=.8, fc=320), -24, 0, .3)]
    if name == "lanes_concord":     # brass and a march
        return [(sf(b, 60, t.mel(None, 0, 10)), -17, -.3, .45), (sf(b, 57, t.mel(None, -12, 5)), -20, -.1, .4), (sf(b, 61, t.pads(None, 0, 85)), -23, .1, .4), (sf(b, 58, [(s, d, root(c), 95) for s, d, c in t.chords]), -22, 0, .3),
            (sf(b, 48, t.hits([(q, 38, v) for q, v in ((0, 95), (.75, 55), (1, 85), (1.75, 50), (2, 95), (2.75, 55), (3, 85), (3.5, 65), (3.75, 60))]), 128), -23, .15, .35), (sf(b, 47, t.hits([(0, 36, 105), (2, 43, 90)])), -22, 0, .4)]
    if name == "lanes_rust":        # fiddle, claps and a dirty guitar on top
        return [(sf(b, 110, t.mel(None, 0, 10)), -18, .4, .35), (sf(b, 21, t.mel(None, -12, -10)), -23, .5, .3), (sf(b, 29, t.run(.5, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 95)), -22, -.5, .2), (sf(b, 0, t.hits([(1, 39, 100), (3, 39, 105)]), 128), -23, 0, .4),
            (sf(b, 0, t.hits([(0, 36, 110), (1.5, 36, 85), (2, 36, 105), (3.5, 36, 80)]), 128), -21, 0, .1), (sf(b, 25, t.run(.25, [0, 4, 3, 4, 1, 4, 3, 4], None, 0, 80)), -24, .35, .2)]
    if name == "lanes_oruun":       # the long notes over everything
        return [(sf(b, 52, t.mel(None, 12, 10)), -18, 0, .8), (sf(b, 53, t.mel(None, 0, 10)), -20, -.2, .8), (sf(b, 14, t.mel(None, 0, -30)), -27, .4, .8), (sf(b, 48, t.mel(None, 12, -5)), -21, .15, .5), (sf(b, 108, t.run(.25, [1, 4, 5, 4, 3, 5, 4, 3], None, 12, 65, 15)), -27, -.4, .5), (sf(b, 52, t.pads(None, 0, 90)), -22, 0, .7)]
    if name == "eve":               # one voice humming, a guitar, a long night
        return [(sf(b, 24, t.run(.5, [0, 2, 3, 4, 5, 4, 3, 2], None, 0, 60)), -20, -.25, .35), (sf(b, 53, t.mel(None, -12, -5)), -19, .1, .6), (sf(b, 49, t.pads([1, 2, 3], 0, 50, True)), -24, 0, .6), (sf(b, 42, t.mel([2], -12, -25)), -23, -.3, .5),
            (sf(b, 4, t.pads([2, 3], 0, 45)), -27, .3, .5), (sf(b, 60, t.mel([3], 0, -45)), -27, -.4, .8), (syn(b, t.pads(None, -12, 60, True), a=1.5, r=1, fc=360), -27, 0, .3)]
    if name == "crown_war":         # the Swarm's drums, and forty voices made to sing for them
        return [(sf(b, 116, t.hits([(0, 41, 122), (.75, 45, 95), (1.5, 41, 112), (2.25, 48, 90), (3, 41, 115), (3.5, 45, 100), (3.75, 45, 85)])), -15, 0, .45), (drum(b, t.every([(0, 100), (1.5, 85), (3, 95)]), kick()), -17, 0, .1), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -18, 0, .3),
            (syn(b, t.run(.25, [0, 0, 0, 0, 0, 0, 1, 0], None, 0, 95, 15), a=.003, d=.12, s=.5, r=.04, det=.015, voices=7, fc=1100), -18, 0, .1), (sf(b, 58, [(s + q, 1, root(c) + m, 115) for s, _, c in t.chords for q, m in ((0, 0), (1, 1), (2, 0))]), -19, 0, .4),
            (sf(b, 52, t.mel(None, 0, 25)), -16.5, 0, .7), (sf(b, 53, t.mel(None, 12, 20)), -19, .3, .8), (sf(b, 44, t.pads(None, 12, 95)), -22, -.3, .4), (sf(b, 57, t.mel([1, 2, 3], -12, 15)), -20, .25, .4), (riser(b, [(z - 4, z) for _, z in t.secs]), -29, 0, .3), (crash(t, b, range(n)), -28, 0, .5)]
    if name == "crown_turn":        # her shields fall, and everyone who came plays the song back at her
        return [(drum(b, t.every([(0, 100), (1, 85), (2, 100), (3, 85)]), kick()), -17, 0, .05), (sf(b, 116, t.hits([(0, 45, 118), (1.5, 50, 90), (2.5, 45, 105), (3.5, 52, 95)])), -17, 0, .4), (drum(b, t.every([(1, 100), (3, 100)]), snare()), -20, .1, .35),
            (sf(b, 56, t.mel(None, 0, 20)), -17, .25, .4), (sf(b, 60, t.mel(None, 0, 20)), -17, -.3, .4), (sf(b, 57, t.pads(None, 0, 105, True)), -20, .3, .4), (sf(b, 48, t.mel(None, 12, 10)), -18, -.1, .45), (sf(b, 52, t.pads(None, 12, 115)), -18, 0, .6), (sf(b, 52, t.mel(None, 12, 20)), -18, 0, .6),
            (sf(b, 110, t.run(.25, [5, 4, 3, 4], None, 12, 80, 20)), -24, .45, .3), (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 85, 25, .7)), -22, -.4, .3), (syn(b, t.run(.5, [0, 0, 1, 0], None, 0, 95), a=.005, d=.2, s=.6, r=.06, fc=900), -19, 0, .05),
            (sf(b, 14, t.mel(None, 0, -10)), -27, .4, .7), (roll(t, b), -24, .1, .4), (crash(t, b, range(n), 118), -26, .1, .5)]
    if name == "heart_0":
        q = [(k * 4 + a, v) for k in range(int(t.beats / 4)) for a, v in ((0, 1.0), (.7, .6))]
        return [(drum(b, q, boom()[: int(SR * .9)] * np.exp(-T(.9) / .25)), -16, 0, .35), (syn(b, [(s, d, root(c) - 12, 80) for s, d, c in t.chords], a=1.5, r=1.2, det=.012, fc=240), -23, 0, .3), (sf(b, 115, t.hits([(2.75, 70, 35), (3, 68, 30)])), -36, .6, 1)]
    if name in ("heart_1", "heart_2", "heart_3"):       # a few more of them each time
        if name == "heart_1":
            return [(sf(b, 53, t.mel(None, -12, 5), cc=breath(t, 75, 120)), -19, -.3, .9)]
        if name == "heart_2":
            return [(sf(b, 53, t.mel(None, 0, 5), cc=breath(t, 75, 120)), -19, .3, .9), (sf(b, 53, t.pads(None, 0, 65), cc=breath(t)), -23, 0, .9)]
        return [(sf(b, 52, t.mel(None, 12, 0), cc=breath(t, 80, 125)), -18, 0, .8), (sf(b, 52, t.pads(None, 0, 95), cc=breath(t)), -20, 0, .8), (sf(b, 49, t.pads(None, 12, 60)), -24, 0, .6)]
    if name == "sketh_war":         # a duel with someone who is also right
        return [(sf(b, 116, t.hits([(0, 41, 118), (1.5, 45, 90), (2, 41, 100), (3, 48, 95), (3.5, 45, 85)])), -17, 0, .4), (drum(b, t.every([(0, 100), (2, 90)]), kick()), -18, 0, .05), (sf(b, 48, t.run(.25, [1, 3, 1, 4], None, 0, 82, 25, .6)), -20, -.4, .3), (syn(b, t.run(.5, [0, 0, 1, 0], None, 0, 95), a=.004, d=.15, s=.5, r=.05, det=.012, voices=7, fc=900), -19, 0, .1),
            (sf(b, 42, t.mel(None, 0, 20)), -16, -.1, .45), (sf(b, 42, t.mel([1, 2, 3], -12, 10)), -20, .2, .4), (sf(b, 44, t.pads(None, 12, 80)), -24, .4, .4), (sf(b, 58, [(s, d, root(c), 100) for s, d, c in t.chords]), -22, 0, .3), (sf(b, 115, t.hits([(.5, 70, 70), (1.25, 76, 75), (2.75, 72, 75)])), -29, .4, .6), (crash(t, b, range(n)), -30, 0, .5)]
    if name == "sketh_peak":
        return [(sf(b, 52, t.mel(None, 0, 20)), -17, 0, .6), (sf(b, 52, t.pads(None, 0, 110)), -20, 0, .6), (sf(b, 60, t.mel(None, 0, 15)), -18, -.3, .4), (sf(b, 48, t.mel(None, 12, 10)), -19, .1, .45), (sf(b, 57, t.pads(None, -12, 105, True)), -20, .3, .35), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -20, 0, .3), (roll(t, b), -24, 0, .4), (crash(t, b, range(n), 115), -27, 0, .5)]
    if name == "held":
        return [(syn(b, [(0, t.beats, k, 80) for k in (36, 48, 55)], a=3, r=2, det=.004, fc=500), -22, 0, .6), (sf(b, 49, [(k * 4 + o, 5, m, 50) for k in range(int(t.beats / 4)) for o, m in ((0, 60), (1, 67), (2, 72))]), -22, 0, .8), (sf(b, 53, t.mel(None, 0, -20)), -22, 0, 1), (sf(b, 53, [(s, 16, m, 45) for s, _ in [(0, 0), (16, 0)] for m in (48, 60)]), -25, 0, .9)]
    if name == "home":              # alone, then more, then all of them, then a ship
        return [(sf(b, 53, t.mel([0], -12, 5)), -23, 0, .8), (sf(b, 53, t.mel([0, 1], 0, 5)), -21, -.2, .8), (sf(b, 53, t.pads([1, 2, 3], 0, 90)), -21, 0, .8), (sf(b, 49, t.pads([1], 0, 60, True)), -22, 0, .6), (sf(b, 42, t.mel([1], -12, 0)), -21, .3, .5), (sf(b, 60, t.mel([1, 2, 3], 0, 10)), -18, -.3, .5),
            (sf(b, 52, t.mel([2, 3], 12, 20)), -16, 0, .6), (sf(b, 52, t.pads([2, 3], 0, 115)), -17, 0, .6), (sf(b, 48, t.mel([2, 3], 12, 10)), -17, .1, .45), (sf(b, 48, t.run(.5, [0, 3, 4, 5], [2, 3], 0, 85)), -21, -.35, .4), (sf(b, 56, t.mel([3], 0, 20)), -16, .25, .45), (sf(b, 61, t.pads([3], 0, 110)), -18, .1, .4),
            (sf(b, 58, [(s, d, root(c), 100) for s, d, c in t.chords if t.in_(s, [2, 3])]), -20, 0, .3), (sf(b, 116, t.hits([(0, 43, 110), (2, 45, 90), (3.5, 48, 85)], [2, 3])), -18, 0, .4), (sf(b, 47, t.hits([(0, 36, 115)], [2, 3])), -20, 0, .5), (drum(b, [(t.secs[2][0], 1), (t.secs[3][0], 1)], boom()), -17, 0, .3), (sf(b, 14, t.mel([2, 3], 0, -10)), -25, .4, .7),
            (sf(b, 46, t.run(.25, [0, 2, 3, 4, 5, 4, 3, 2], [1, 2, 3], 12, 60)), -25, -.4, .5), (riser(b, [(t.secs[1][1] - 6, t.secs[1][1])]), -26, 0, .3), (crash(t, b, [2, 3], 120), -25, .1, .6)]
    if name == "trap":              # beautiful; then the guns answer
        return [(sf(b, 53, t.mel(None, 0, 5)), -18, 0, .9), (sf(b, 52, t.mel([1, 2, 3], 12, 5)), -20, .2, .9), (sf(b, 53, t.pads([0, 1], 0, 80), cc=[(0, 60), (56, 110), (64, 127)]), -21, 0, .9), (sf(b, 46, t.run(.5, [0, 2, 3, 4, 5, 4, 3, 2], [0, 1], 12, 50)), -26, -.4, .6), (sf(b, 44, t.pads([1], 0, 60)), -26, .3, .5),
            (riser(b, [(t.secs[1][1] - 8, t.secs[1][1])]), -22, 0, .3), (roll(t, b), -24, 0, .4), (drum(b, [(t.secs[2][0] + k * 4, 1 if k % 2 == 0 else .8) for k in range(15)], boom()), -14, 0, .35), (sf(b, 116, t.hits([(0, 41, 125), (1.5, 41, 105), (2, 43, 112), (3, 41, 110), (3.5, 45, 100)], [2, 3])), -15, 0, .4),
            (sf(b, 57, t.pads([2, 3], -12, 118, True)), -17, .3, .35), (sf(b, 58, [(s, d, root(c) - (12 if root(c) > 43 else 0), 115) for s, d, c in t.chords if t.in_(s, [2, 3])]), -18, 0, .3), (sf(b, 48, t.run(.25, [1, 3, 4, 3], [2, 3], 0, 90, 25, .7)), -20, -.35, .3), (sf(b, 60, t.mel([2, 3], 0, 15)), -19, -.3, .4), (crash(t, b, [2, 3], 122), -24, 0, .6)]
    if name == "breakaway":         # the escape, bigger, with the song in the middle of it
        return [(syn(b, t.run(.25, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 95, 15), a=.003, d=.13, s=.5, r=.04, det=.014, voices=7, fc=1100), -18, 0, .05), (drum(b, t.every([(0, 100), (1, 80), (2, 100), (3, 80)]), kick()), -17, 0, .05), (sf(b, 116, t.hits([(0, 41, 118), (.75, 45, 90), (1.5, 41, 105), (2.5, 45, 100), (3.5, 48, 95)])), -17, 0, .4),
            (sf(b, 58, t.mel([0], -24, 15)), -19, 0, .4), (sf(b, 57, t.mel([0, 1], -12, 15)), -19, .25, .35), (sf(b, 48, t.run(.25, [1, 3, 4, 3], [1, 2, 3, 4], 0, 85, 25, .7)), -21, -.35, .3), (sf(b, 60, t.mel([1, 2, 3, 4], 0, 10)), -18, -.3, .4), (sf(b, 53, t.mel([2], 12, 25)), -17, 0, .7), (sf(b, 52, t.mel([2, 3, 4], 12, 20)), -18, 0, .6),
            (drum(b, t.every([(1, 100), (3, 100)], [1, 3, 4]), snare()), -19, .1, .35), (sf(b, 56, t.mel([3, 4], 0, 20)), -17, .25, .4), (sf(b, 48, t.mel([3, 4], 12, 8)), -19, -.1, .4), (sf(b, 57, t.pads([1, 2, 3, 4], -12, 95, True)), -21, .3, .35), (sf(b, 52, t.pads([3, 4], 0, 118)), -18, 0, .5), (sf(b, 116, t.run(.25, [0, 0, 1, 0], [4], 0, 95)), -18, 0, .4),
            (riser(b, [(z - 6, z) for _, z in t.secs]), -25, 0, .3), (roll(t, b), -23, .1, .4), (crash(t, b, range(n), 115), -26, .1, .5)]
    return [(sf(b, 53, t.mel(None, -12, 0)), -19, -.3, .6), (sf(b, 53, t.mel([1], 0, -15)), -20, .35, .6), (sf(b, 108, t.run(1, [1, 3, 4, 3], None, 12, 45)), -26, .1, .6),        # homecoming: two of them
        (sf(b, 49, t.pads([1], 0, 35, True)), -29, 0, .7), (sf(b, 14, [(t.beats - 4, 4, 87, 35)]), -34, .3, 1)]

def light(name, t, b):
    n = len(t.secs)
    snare_march = [(0, 38, 95), (.75, 38, 55), (1, 38, 85), (1.75, 38, 50), (2, 38, 95), (2.5, 38, 60), (2.75, 38, 65), (3, 38, 90), (3.5, 38, 65), (3.75, 38, 60)]
    if name == "lanes_vharr":       # the Swarm's drums, on your side for once
        return [(sf(b, 116, t.hits([(0, 41, 112), (.75, 45, 85), (1.5, 41, 100), (2.25, 48, 80), (3, 41, 105), (3.5, 45, 90)])), -18, 0, .4), (sf(b, 58, t.mel(None, -12, 15)), -19, -.2, .4), (sf(b, 57, t.mel(None, -12, 5)), -21, .2, .35),
            (sf(b, 44, t.pads(None, 12, 80)), -24, .3, .4), (sf(b, 115, t.hits([(.5, 70, 65), (1.25, 76, 70), (2.75, 72, 70)])), -29, .4, .5), (sf(b, 53, t.mel([1], 0, 0)), -23, 0, .7)]
    if name == "lanes_lantern":     # thieves: a plucked bass, a clarinet, a brush on a snare
        return [(sf(b, 32, t.run(.5, [0, 1, 0, 2, 0, 1, 3, 1], None, 0, 100)), -19, 0, .1), (sf(b, 71, t.mel(None, 0, 10)), -19, .35, .4), (sf(b, 45, t.run(.5, [None, 4, None, 3, None, 4, None, 5], None, 12, 80)), -23, -.4, .3),
            (sf(b, 11, t.mel([1], 12, -20)), -25, -.2, .5), (sf(b, 0, t.hits([(1, 40, 60), (3, 40, 65), (1.5, 42, 45), (3.5, 42, 50)]), 128), -25, .2, .2)]
    if name == "accord_war":        # their hymn, with the guns run out
        return [(sf(b, 48, t.hits(snare_march), 128), -21, .1, .35), (drum(b, t.every([(0, 100), (1.5, 80), (2, 95)]), kick()), -17, 0, .1), (sf(b, 47, t.hits([(0, 38, 118), (2, 45, 100), (3.5, 45, 80)])), -18, 0, .45), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -18, 0, .3),
            (sf(b, 57, t.mel(None, -12, 15)), -17, .2, .4), (sf(b, 60, t.mel(None, 0, 10)), -17.5, -.3, .45), (sf(b, 58, [(s, d, root(c), 112) for s, d, c in t.chords]), -19, 0, .3), (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 85, 25, .6)), -20, -.4, .3),
            (syn(b, t.run(.5, [0, 0, 1, 0], None, 0, 95), a=.004, d=.16, s=.5, r=.05, det=.012, voices=7, fc=950), -19, 0, .1), (sf(b, 52, t.pads([1, 3], 0, 100)), -21, 0, .6), (sf(b, 19, t.pads(None, 0, 60)), -27, 0, .6), (riser(b, [(z - 4, z) for _, z in t.secs]), -29, 0, .3), (crash(t, b, range(n)), -28, 0, .5)]
    if name == "accord_turn":       # her shields are off; the Swarm's voices come in over the hymn
        return [(drum(b, t.every([(0, 100), (1, 85), (2, 100), (3, 85)]), kick()), -17, 0, .05), (sf(b, 116, t.hits([(0, 41, 118), (.75, 45, 90), (1.5, 41, 105), (2.5, 45, 100), (3.5, 48, 95)])), -17, 0, .4), (sf(b, 48, t.hits(snare_march), 128), -22, .1, .35),
            (sf(b, 56, t.mel(None, 0, 20)), -17, .25, .4), (sf(b, 57, t.mel(None, -12, 20)), -18, .1, .4), (sf(b, 60, t.mel(None, 0, 20)), -18, -.3, .4), (sf(b, 48, t.mel(None, 12, 10)), -18, -.1, .45), (sf(b, 52, t.pads(None, 12, 115)), -18, 0, .6), (sf(b, 53, t.mel(None, 0, 25)), -18, 0, .7),
            (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 88, 25, .7)), -21, -.4, .3), (syn(b, t.run(.25, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 92, 15), a=.004, d=.12, s=.5, r=.05, det=.012, voices=7, fc=1050), -20, 0, .05), (sf(b, 14, t.mel([1, 3], 0, -10)), -27, .4, .7), (roll(t, b), -24, .1, .4), (crash(t, b, range(n), 118), -26, .1, .5)]
    if name == "vault_0":           # a long white street, and something at the end of it that hums
        return [(syn(b, [(0, t.beats, k, 80) for k in (38, 50, 57)], a=3, r=2, det=.004, fc=420), -22, 0, .5), (sf(b, 14, [(s, 4, triad(c)[2] + 12, 45) for s, _, c in t.chords[::2]]), -27, .3, .9), (sf(b, 47, t.hits([(0, 38, 70), (.6, 38, 45)])), -22, 0, .5), (sf(b, 44, t.pads(None, 0, 50)), -25, -.3, .6)]
    if name == "vault_1":           # one lock: the march, and somebody running
        return [(sf(b, 48, t.hits(snare_march), 128), -20, .1, .35), (syn(b, t.run(.25, [0, None, 0, 1, None, 0, 1, None], None, 0, 85, 15), a=.003, d=.1, s=.3, r=.04, det=.01, fc=800), -19, 0, .1), (sf(b, 45, t.run(.5, [3, 4, 5, 4], None, 0, 75)), -22, .4, .4), (sf(b, 42, t.mel(None, -12, 10)), -19, -.1, .5)]
    if name == "vault_2":           # both: the light's own tune
        return [(sf(b, 11, t.mel(None, 12, -10)), -20, .2, .7), (sf(b, 53, t.mel(None, 0, 5)), -19, 0, .8), (sf(b, 60, t.mel(None, 0, 5)), -20, -.3, .5), (sf(b, 48, t.pads(None, 12, 75)), -22, .1, .6), (sf(b, 116, t.hits([(0, 43, 95), (2.5, 45, 75)])), -21, 0, .4)]
    if name == "holt_war":
        return [(sf(b, 48, t.hits(snare_march), 128), -18, .1, .35), (drum(b, t.every([(0, 100), (2, 95)]), kick()), -17, 0, .05), (sf(b, 47, t.hits([(0, 38, 115), (2, 45, 95)])), -19, 0, .4), (sf(b, 60, t.mel(None, 0, 15)), -16.5, -.3, .4), (sf(b, 57, t.mel([1, 3], -12, 10)), -19, .2, .35),
            (sf(b, 48, t.run(.25, [1, 3, 1, 4], None, 0, 84, 25, .6)), -20, -.4, .3), (sf(b, 58, [(s, d, root(c), 100) for s, d, c in t.chords]), -21, 0, .3), (sf(b, 6, t.run(.25, [3, 4, 5, 4], None, 12, 70, 15)), -26, .45, .3), (syn(b, t.run(.5, [0, 0, 1, 0], None, 0, 95), a=.004, d=.15, s=.5, r=.05, det=.012, voices=7, fc=850), -20, 0, .1), (crash(t, b, range(n)), -30, 0, .5)]
    if name == "holt_doors":        # steel coming up out of the floor on every bar
        return [(drum(b, t.every([(0, 100), (1.5, 80), (3, 90)]), clank()), -22, .2, .5), (sf(b, 116, t.hits([(0, 41, 118), (1.5, 45, 90), (2.5, 41, 105), (3.5, 48, 95)])), -18, 0, .4), (sf(b, 57, t.pads(None, -12, 105, True)), -20, .3, .35), (sf(b, 30, t.run(.5, [0, 0, None, 0, 1, None, 0, 0], None, 0, 90)), -25, -.4, .2), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -19, 0, .3)]
    if name == "holt_light":        # and over all that, very high up, the lighthouse
        return [(sf(b, 52, t.mel(None, 0, 20)), -17, 0, .7), (sf(b, 53, t.mel(None, 12, 10)), -20, .2, .8), (sf(b, 14, t.mel(None, 0, -5)), -24, .4, .8), (sf(b, 52, t.pads(None, 0, 105)), -20, 0, .6), (sf(b, 48, t.mel(None, 12, 10)), -19, .1, .45), (sf(b, 46, t.run(.25, [0, 2, 3, 4, 5, 4, 3, 2], None, 12, 65)), -24, -.4, .5), (roll(t, b), -25, 0, .4), (crash(t, b, range(n), 115), -27, 0, .5)]
    if name == "file":              # a cello, and a page being turned
        return [(sf(b, 42, t.mel(None, -12, 5), cc=breath(t, 70, 110)), -18, -.1, .6), (sf(b, 49, t.pads(None, 0, 50, True), cc=breath(t)), -23, .1, .8), (sf(b, 0, [(s + q, 3, m, 42) for s, d, c in t.chords for q, m in ((0, triad(c)[0]), (2, triad(c)[1]), (4, triad(c)[2]), (6, triad(c)[0] + 12))]), -23, .25, .7), (sf(b, 14, [(s + 4, 4, triad(c)[2] + 12, 32) for s, _, c in t.chords[::2]]), -32, -.4, .9)]
    # beacon: the vault's tune, then the war, then a chord nobody has heard for twenty years
    return [(sf(b, 11, t.mel([0, 1], 12, -10)), -21, .2, .8), (sf(b, 53, t.mel([0, 1], 0, 0)), -21, 0, .9), (sf(b, 49, t.pads([0, 1], 0, 60, True)), -22, 0, .7), (sf(b, 48, t.hits(snare_march, [1]), 128), -23, .1, .4), (sf(b, 60, t.mel([1, 2, 3], 0, 10)), -18, -.3, .5),
        (riser(b, [(t.secs[1][1] - 8, t.secs[1][1])]), -23, 0, .3), (sf(b, 52, t.mel([2, 3], 0, 20)), -16, 0, .6), (sf(b, 52, t.pads([2, 3], 12, 115)), -17, 0, .6), (sf(b, 48, t.mel([2, 3], 0, 12)), -17, .1, .45), (sf(b, 56, t.mel([3], 0, 20)), -17, .25, .45), (sf(b, 61, t.pads([2, 3], 0, 108)), -18, .1, .4),
        (sf(b, 58, [(s, d, root(c), 100) for s, d, c in t.chords if t.in_(s, [2, 3])]), -20, 0, .3), (sf(b, 47, t.hits([(0, 38, 115), (2, 45, 90)], [2, 3])), -19, 0, .5), (sf(b, 116, t.hits([(0, 43, 108), (2, 45, 88), (3.5, 48, 82)], [2, 3])), -19, 0, .4), (drum(b, [(t.secs[2][0], 1), (t.secs[3][0], 1)], boom()), -16, 0, .3),
        (sf(b, 14, t.mel([2, 3], 0, -5)), -24, .4, .7), (sf(b, 46, t.run(.25, [0, 2, 3, 4, 5, 4, 3, 2], [1, 2, 3], 12, 62)), -24, -.4, .5), (roll(t, b), -25, 0, .4), (crash(t, b, [2, 3], 120), -25, .1, .6)]

def hands(name, t, b):
    n = len(t.secs)
    stomp = [(0, 36, 112), (1.5, 36, 85), (2, 36, 105), (3.5, 36, 80), (1, 39, 95), (3, 39, 100)]
    jig = [0, 4, 3, 4, 1, 4, 3, 4]
    if name == "round":             # a bar where both sides are drinking: accordion, fiddle, boots on the floor
        return [(sf(b, 21, t.mel([0, 1, 3], -12, -5)), -20, .35, .35), (sf(b, 110, t.mel([1, 2, 3], 0, 5)), -18, -.3, .4), (sf(b, 24, t.run(.5, [0, 3, 1, 4], None, 0, 75)), -20, -.15, .3), (sf(b, 0, t.hits(stomp[:2] + stomp[4:], [1, 2, 3]), 128), -25, 0, .4),
            (sf(b, 32, [(s + q, 1, root(c) + m, 85) for s, _, c in t.chords for q, m in ((0, 0), (2, 7))]), -21, 0, .15), (sf(b, 53, t.mel([2], -12, 0)), -23, .1, .6), (sf(b, 25, t.run(.25, jig, [2, 3], 0, 55, 15)), -26, .5, .3)]
    if name == "thunder_war":       # the reel with every gun run out
        return [(sf(b, 116, t.hits([(0, 41, 120), (.75, 45, 90), (1.5, 41, 108), (2.5, 45, 100), (3.5, 48, 92)])), -16, 0, .4), (drum(b, t.every([(0, 100), (1.5, 82), (2, 98), (3.5, 78)]), kick()), -17, 0, .08), (drum(b, t.every([(1, 90), (3, 95)]), clank()), -23, .25, .5), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -18, 0, .3),
            (sf(b, 29, t.run(.5, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 100)), -20, -.45, .2), (sf(b, 60, t.mel(None, 0, 12)), -17, -.25, .45), (sf(b, 57, t.mel(None, -12, 10)), -19, .2, .4), (sf(b, 110, t.mel([1, 3], 12, 5)), -21, .45, .4), (sf(b, 58, [(s, d, root(c), 108) for s, d, c in t.chords]), -20, 0, .3),
            (syn(b, t.run(.5, [0, 0, 1, 0], None, 0, 95), a=.004, d=.16, s=.5, r=.05, det=.012, voices=7, fc=950), -19, 0, .1), (sf(b, 52, t.pads([2], -12, 100)), -21, 0, .6), (riser(b, [(z - 4, z) for _, z in t.secs]), -29, 0, .3), (crash(t, b, range(n)), -28, 0, .5)]
    if name == "thunder_turn":      # her shields are off, and nobody is running
        return [(drum(b, t.every([(0, 100), (1, 85), (2, 100), (3, 85)]), kick()), -17, 0, .05), (sf(b, 116, t.hits([(0, 41, 118), (1.5, 50, 92), (2.5, 45, 105), (3.5, 52, 95)])), -17, 0, .4), (drum(b, t.every([(1, 100), (3, 100)]), snare()), -20, .1, .35), (drum(b, t.every([(0, 80), (2.5, 80)]), clank()), -25, -.3, .5),
            (sf(b, 56, t.mel(None, 0, 20)), -17, .25, .4), (sf(b, 60, t.mel(None, 0, 20)), -18, -.3, .4), (sf(b, 110, t.mel(None, 12, 12)), -19, .45, .4), (sf(b, 29, t.run(.25, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 95, 15)), -22, -.5, .2), (sf(b, 48, t.mel(None, 12, 8)), -19, -.1, .45), (sf(b, 52, t.pads(None, 0, 115)), -18, 0, .6),
            (sf(b, 57, t.pads(None, -12, 100, True)), -21, .3, .35), (syn(b, t.run(.25, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 92, 15), a=.004, d=.12, s=.5, r=.05, det=.012, voices=7, fc=1050), -20, 0, .05), (roll(t, b), -24, .1, .4), (crash(t, b, range(n), 118), -26, .1, .5)]
    if name == "dock_0":            # chains moving a long way up
        return [(syn(b, [(0, t.beats, k, 80) for k in (43, 50, 55)], a=3, r=2, det=.006, fc=380), -22, 0, .5), (drum(b, t.every([(0, 80), (2.5, 45)]), clank()), -25, .45, .9), (sf(b, 47, t.hits([(0, 43, 80), (.6, 43, 50)])), -22, 0, .5), (sf(b, 24, t.run(.5, [0, None, 3, None, 4, None, 3, None], None, 0, 60)), -24, -.35, .5), (sf(b, 44, t.pads(None, 0, 50)), -26, .3, .6)]
    if name == "dock_1":            # one down: boots, and the whole town knows
        return [(sf(b, 0, t.hits(stomp), 128), -20, 0, .25), (syn(b, t.run(.25, [0, None, 0, 1, None, 0, 1, None], None, 0, 88, 15), a=.003, d=.1, s=.3, r=.04, det=.01, fc=850), -19, 0, .1), (sf(b, 29, t.run(.5, [0, 0, None, 1, 0, None, 1, 0], None, 0, 90)), -24, -.45, .2), (sf(b, 42, t.mel(None, -12, 10)), -19, .15, .5)]
    if name == "dock_2":            # two: the ship starts to hum along
        return [(sf(b, 53, t.mel(None, 0, 5), cc=breath(t, 75, 120)), -18, 0, .9), (sf(b, 110, t.mel(None, 0, 0)), -21, .4, .4), (sf(b, 48, t.pads(None, 12, 75)), -22, .1, .6), (sf(b, 116, t.hits([(0, 43, 100), (1.5, 45, 75), (2.5, 45, 85)])), -19, 0, .4)]
    if name == "kell_hammer":       # a press, a bass guitar and a woman who is very good at this
        return [(drum(b, t.every([(0, 100), (2, 78)]), clank()), -18, .1, .5), (drum(b, t.every([(0, 100), (1.5, 80), (2.5, 90)]), kick()), -17, 0, .05), (sf(b, 116, t.hits([(0, 41, 120), (1.5, 45, 90), (2.5, 41, 100), (3.25, 48, 85)])), -18, 0, .4), (sf(b, 30, t.run(.5, [0, 0, None, 0, 1, None, 0, 0], None, 0, 95)), -21, -.4, .2),
            (sf(b, 57, t.mel(None, -12, 15)), -17, .2, .4), (sf(b, 58, [(s, d, root(c), 105) for s, d, c in t.chords]), -20, 0, .3), (sf(b, 48, t.run(.25, [1, 3, 1, 4], None, 0, 82, 25, .6)), -21, -.35, .3), (sf(b, 60, t.mel([1, 3], 0, 10)), -19, -.25, .4), (crash(t, b, range(n)), -30, 0, .5)]
    if name == "kell_pour":         # the ladle comes over
        return [(sf(b, 116, t.run(.25, [0, None, 0, 1, 0, None, 1, 0], None, 0, 88)), -20, 0, .4), (sf(b, 57, t.pads(None, -12, 108, True)), -19, .3, .35), (sf(b, 110, t.mel(None, 12, 8)), -20, .4, .4), (syn(b, t.run(.25, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 92, 15), a=.004, d=.12, s=.5, r=.05, det=.013, voices=7, fc=1000), -20, 0, .05), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -19, 0, .3)]
    if name == "kell_names":        # four hundred of them, singing back
        return [(sf(b, 52, t.mel(None, 0, 20)), -17, 0, .7), (sf(b, 52, t.pads(None, -12, 108)), -19, 0, .6), (sf(b, 48, t.mel(None, 12, 10)), -19, .1, .45), (sf(b, 14, t.mel([1, 3], 0, -10)), -26, .4, .8), (drum(b, t.every([(1, 100), (3, 100)]), snare()), -21, .1, .35), (roll(t, b), -25, 0, .4), (crash(t, b, range(n), 115), -27, 0, .5)]
    if name == "helm":              # the reel, so slow that it is something else
        return [(sf(b, 110, t.mel(None, -12, 0), cc=breath(t, 65, 105)), -19, -.15, .7), (sf(b, 49, t.pads(None, 0, 50, True), cc=breath(t)), -23, .1, .8), (sf(b, 53, t.pads([0], 0, 35), cc=breath(t)), -26, 0, .9), (sf(b, 24, [(s + q, 3, m, 48) for s, d, c in t.chords for q, m in ((0, root(c)), (2, triad(c)[0]), (4, triad(c)[1]), (6, triad(c)[2]))]), -23, .25, .5)]
    # shares: one fiddle in the middle of a battle, then boots, then three hundred ships
    return [(sf(b, 110, t.mel([0], 0, 0)), -21, 0, .8), (sf(b, 110, t.mel([1, 2, 3], 0, 10)), -18, .3, .4), (sf(b, 21, t.mel([1, 2, 3], -12, 0)), -21, -.35, .35), (sf(b, 24, t.run(.5, [0, 3, 1, 4], [1, 2, 3], 0, 80)), -21, -.2, .3), (sf(b, 0, t.hits(stomp[:2] + stomp[4:], [1]), 128), -24, 0, .4), (sf(b, 0, t.hits(stomp, [2, 3]), 128), -20, 0, .3),
        (riser(b, [(t.secs[1][1] - 6, t.secs[1][1])]), -26, 0, .3), (sf(b, 52, t.mel([2, 3], 0, 18)), -17, 0, .6), (sf(b, 52, t.pads([2, 3], 0, 108)), -18, 0, .6), (sf(b, 60, t.mel([2, 3], 0, 10)), -18, -.3, .45), (sf(b, 56, t.mel([3], 0, 18)), -17, .25, .45), (sf(b, 48, t.mel([2, 3], 12, 8)), -18, .1, .45),
        (sf(b, 58, [(s, d, root(c), 100) for s, d, c in t.chords if t.in_(s, [2, 3])]), -20, 0, .3), (sf(b, 116, t.hits([(0, 43, 108), (1.5, 45, 85), (2.5, 45, 95)], [2, 3])), -19, 0, .4), (sf(b, 25, t.run(.25, jig, [2, 3], 0, 65, 15)), -25, .45, .3), (drum(b, [(t.secs[2][0], 1), (t.secs[3][0], 1)], boom()), -17, 0, .3), (crash(t, b, [2, 3], 118), -25, .1, .6)]

STORY_LEVEL = {"song_calm": -21, "song_voices": -21, "moot_calm": -19, "brood_calm": -26, "brood_war": -18, "escape": -17, "choice": -23, **ACT3, **LIGHT, **HANDS}

def piece(name):
    global rng
    rng = np.random.default_rng(sum(map(ord, name)))
    t = Theme({"lanes_rust": "lanesrust", "lanes_oruun": "lanesoruun", "heart_0": "song", "heart_1": "song", "heart_2": "song", "heart_3": "song"}.get(name, name.split("_")[0]))
    b = Buf(t.beat, t.n)
    y = mix(b, story(name, t, b), STORY_LEVEL[name], name not in ONCE, 0.15 if name in WIDE else 0.35)[: t.n]
    if name in ("home", "trap", "homecoming", "beacon", "shares"):
        y = y * np.clip((t.n - np.arange(t.n)) / (SR * 2.5), 0, 1)[:, None]
    write(name, y, 0)
    return "%s  %.1f s  peak %.2f" % (name, t.n / SR, abs(y).max())

def peak(name, t, b):
    """Over the war loop: everyone stands up."""
    n = len(t.secs)
    low = {"vharr": -12}.get(name, 0)
    ps = [(sf(b, 52, t.pads(None, 12 + low, 115)), -17, 0, .6), (sf(b, 52, t.mel(None, 12 + low, 20)), -18, 0, .6), (sf(b, 56, t.mel(None, 0, 20)), -19, .3, .4),
        (sf(b, 48, t.mel(None, 12, 5)), -20, -.2, .5), (sf(b, 57, t.pads(None, 0, 110, True)), -21, .3, .4),
        (sf(b, 47, [(z - 2 + k * .125, .125, root(t.chord(z - .1)), 40 + 5 * k) for _, z in t.secs for k in range(16)] + [(s, 2, root(c), 115) for s, d, c in t.chords]), -22, .2, .5),
        (drum(b, [(s, 1) for s, _ in t.secs], boom()), -20, 0, .3), (sf(b, 14, [(s, 6, triad(t.chord(s))[0] + 12, 110) for s, _ in t.secs]), -28, .2, .7), (crash(t, b, range(n), 120), -26, .1, .6)]
    if name in ("rust", "outlaw"):
        ps.append((sf(b, 29, t.mel(None, 0, 10)), -24, -.3, .3))
    if name == "oruun":
        ps.append((sf(b, 14, t.mel(None, 0, -10)), -27, .3, .8))
    return ps

LEVEL = {"calm": -22.0, "war": -18.0, "peak": -19.5}

def loop(job):
    name, kind = job
    global rng
    rng = np.random.default_rng(sum(map(ord, name + kind)))      # the same every time, in any order
    t = Theme(name)
    b = Buf(t.beat, t.n)
    y = mix(b, {"calm": calm, "war": war, "peak": peak}[kind](name, t, b), LEVEL[kind])
    write("%s_%s" % (name, kind), y, 0)
    return "%s_%s  %.1f s  peak %.2f" % (name, kind, t.n / SR, abs(y).max())


# ------------------------------------------------------------- the stings
# Each clan's call is the head of its own tune, so you learn who is coming.

def sting(name):
    global rng
    rng = np.random.default_rng(sum(map(ord, "sting" + name)))
    beat = 0.6
    b = Buf(beat, int(SR * 7.0), 0.0)
    if name in THEMES:
        head = {"concord": [("D4", 1, 0), ("A4", 1, 1), ("D5", 5, 2)], "vharr": [("C4", 2, 0), ("Db4", 1, 2), ("C4", 1, 3), ("Gb4", 1.5, 4), ("C4", 3, 5.5)],
            "rust": [("D5", .5, 0), ("C5", .25, .5), ("Bb4", .25, .75), ("G4", 1, 1), ("C5", .5, 2), ("D5", 4, 2.5)],
            "oruun": [("B4", 1.5, 0), ("G#4", .5, 1.5), ("A#4", 1, 2), ("C#5", 1, 3), ("E5", 4, 4)], "outlaw": [("E4", .5, 0), ("G4", .5, .5), ("B4", 1, 1), ("A#4", .5, 2), ("B4", 4, 2.5)],
            "you": [("C5", 1.5, 0), ("D5", .5, 1.5), ("E5", 5, 2)]}[name]
        end = {"concord": ("D", 2), "vharr": ("Cm", 5.5), "rust": ("Gm", 2.5), "oruun": ("E", 4), "outlaw": ("Em", 2.5), "you": ("Am", 2)}[name]
        mel = [(q, d, note(k), 118) for k, d, q in head]
        ch = [(end[1], 4.5, k, 110) for k in triad(end[0]) + [root(end[0])]]
        lead = {"concord": (56, 60, 61), "vharr": (58, 57, 44), "rust": (110, 57, 60), "oruun": (77, 53, 60), "outlaw": (59, 61, 57), "you": (60, 56, 48)}[name]
        down = {"vharr": -12}.get(name, 0)
        ps = [(sf(b, p, up(mel, down if p not in (58, 57) else -12)), -18, x, .5) for p, x in zip(lead, (-.2, .25, 0))]
        ps += [(sf(b, 52, up(ch, 12 + down)), -20, 0, .7), (sf(b, 48, ch, cc=[(0, 60), (end[1], 90), (end[1] + 3, 127), (end[1] + 4.4, 40)]), -21, 0, .5),
            (syn(b, ch, a=.6, r=.6, det=.012, voices=7, fc=1400), -22, 0, .4), (drum(b, [(0, .7), (end[1], 1)], boom()), -17, 0, .3), (sf(b, 116, [(0, 1, 43, 110), (end[1], 2, 43, 125)]), -18, 0, .5),
            (sf(b, 48, [(end[1], 3, 49, 105)], 128), -26, 0, .6)]
        y = mix(b, ps, -16.0, False)
    elif name == "city":
        ch = [(1.5, 6, k, 100) for k in triad("D") + [38, 45]]
        ps = [(sf(b, 46, [(k * .2, 3, m, 80) for k, m in enumerate((50, 57, 62, 66, 69, 74, 78, 81, 86))]), -21, .2, .6), (sf(b, 48, up(ch, 12) + ch, cc=[(0, 30), (1.5, 50), (5, 120), (7.4, 40)]), -18, 0, .6),
            (sf(b, 60, [(1.5, 1, 62, 100), (2.5, 1, 69, 105), (3.5, 4, 74, 112)]), -19, -.3, .6), (syn(b, ch, a=1.2, r=.8, voices=7, det=.012, fc=2600), -21, 0, .5), (sf(b, 53, up(ch, 12)), -22, 0, .8), (drum(b, [(3.5, 1)], boom()), -21, 0, .3)]
        y = mix(b, ps, -18.0, False)
    elif name == "victory":
        ps = []
        mel = [(0, .66, 69, 110), (.66, .34, 69, 105), (1, 1, 74, 115), (2, 1, 76, 118), (3, 5, 78, 122)]
        ch = [(1, 2, k, 105) for k in triad("G") + [43]] + [(3, 5, k, 115) for k in triad("D") + [38, 50]]
        ps = [(sf(b, 56, mel), -17, .3, .5), (sf(b, 60, up(mel, -12)), -17, -.3, .5), (sf(b, 61, ch), -19, 0, .45), (sf(b, 52, up(ch, 12)), -19, 0, .7), (sf(b, 48, up(ch, 12)), -20, 0, .5),
            (sf(b, 47, [(2 + k * .125, .125, 45, 50 + 8 * k) for k in range(8)] + [(3, 2, 38, 122)]), -19, 0, .5), (drum(b, [(3, 1)], boom()), -17, 0, .3), (sf(b, 48, [(3, 4, 49, 115)], 128), -24, 0, .6), (syn(b, ch, a=.02, r=.6, voices=7, det=.012, fc=3000), -22, 0, .4)]
        y = mix(b, ps, -16.0, False)
    elif name.startswith("war_"):       # who you go to war with
        if name == "war_vharr":         # the song, sung out loud
            mel = [(0, 1.5, 67, 105), (1.5, .75, 63, 100), (2.25, .75, 67, 108), (3, 2, 68, 115), (5, 4, 72, 124)]
            ch = [(0, 3, k, 90) for k in triad("Cm") + [48]] + [(3, 2, k, 105) for k in triad("Ab") + [44]] + [(5, 4, k, 118) for k in triad("C") + [36, 48]]
            lead, big = (53, 60, 56, 48), 5
        elif name == "war_concord":     # their own hymn gone cold
            mel = [(0, 1, 62, 100), (1, 1, 69, 108), (2, 1.5, 74, 114), (3.5, .5, 72, 108), (4, 5, 70, 118)]
            ch = [(0, 4, k, 90) for k in triad("Dm") + [38]] + [(4, 5, k, 115) for k in triad("Gm") + [43, 31]]
            lead, big = (60, 57, 44), 4
        else:                           # the hauler's song, and nobody singing along
            mel = [(0, .75, 74, 95), (.75, .4, 72, 88), (1.15, .4, 70, 86), (1.6, 1.4, 67, 95), (3, 1, 69, 90), (4, 5, 66, 105)]
            ch = [(3, 1, k, 80) for k in triad("Gm") + [43]] + [(4, 5, k, 110) for k in triad("D") + [38, 50]]
            lead, big = (110, 58), 4
        ps = [(sf(b, p, up(mel, -12 if p in (57, 58) else 0)), -18, x, .6) for p, x in zip(lead, (0, -.3, .3, -.1))]
        ps += [(sf(b, 48, ch), -20, 0, .6), (sf(b, 52, up([c for c in ch if c[0] >= big], 0 if name != "war_vharr" else 12)), -20, 0, .7), (drum(b, [(big, 1)], boom()), -16, 0, .3), (sf(b, 116, [(0, 1, 43, 90), (big - 1, .5, 43, 100), (big - .5, .5, 43, 110), (big, 2, 43, 125)]), -18, 0, .5),
            (sf(b, 48, [(big, 3, 49, 100)], 128), -27, 0, .6), (sf(b, 48, [(big - 2 + k * .125, .125, 38, 30 + 5 * k) for k in range(16)], 128), -24, .1, .5)]
        y = mix(b, ps, -16.5, False)
    elif name == "defeat":
        mel = [(0, 2, 69, 90), (2, 1, 67, 85), (3, 1, 65, 82), (4, 4, 64, 78)]
        ch = [(0, 2, k, 80) for k in triad("F") + [41]] + [(2, 2, k, 76) for k in triad("Dm") + [38]] + [(4, 5, k, 72) for k in triad("Am") + [45]]
        ps = [(sf(b, 42, up(mel, -12)), -18, -.2, .6), (sf(b, 60, up(mel, -12)), -21, .2, .7), (sf(b, 49, ch), -20, 0, .6), (sf(b, 53, ch), -23, 0, .8), (sf(b, 47, [(0, 2, 41, 70), (4, 3, 45, 65)]), -23, 0, .6), (syn(b, ch, a=.8, r=.9, fc=500), -23, 0, .4)]
        y = mix(b, ps, -19.0, False)
    else:       # titan: the ground goes, and then the whole choir
        ch = [(1.5, 2, k, 120) for k in triad("F") + [41, 29]] + [(3.5, 2, k, 120) for k in triad("G") + [43, 31]] + [(5.5, 5, k, 124) for k in triad("A") + [45, 33]]
        mel = [(1.5, 1.5, 72, 120), (3, .5, 74, 118), (3.5, 1, 74, 120), (4.5, 1, 79, 122), (5.5, 5, 81, 126)]
        ps = [(sf(b, 52, up(ch[:], 12)[:3] + up(ch, 12)[5:8] + up(ch, 12)[10:13]), -16, 0, .7), (sf(b, 56, mel), -17, .3, .5), (sf(b, 60, up(mel, -12)), -17, -.3, .5), (sf(b, 57, ch), -18, .2, .4), (sf(b, 48, up(mel, 12)), -19, -.1, .5),
            (drum(b, [(0, 1), (1.5, 1), (5.5, 1)], boom()), -14, 0, .3), (sf(b, 116, [(q, 1, 43, 125) for q in (0, 1.5, 2.5, 3.5, 4.5, 5, 5.5)]), -17, 0, .5), (sf(b, 48, [(0, 1, 49, 120), (1.5, 2, 49, 110), (5.5, 4, 49, 125)], 128), -23, 0, .6),
            (syn(b, ch, a=.02, r=.6, voices=7, det=.014, fc=2800), -20, 0, .4), (riser(b, [(0, 1.5)]), -24, 0, .3)]
        y = mix(b, ps, -15.0, False)
    y = y[: b.n] * np.clip((b.n - np.arange(b.n)) / (SR * 1.6), 0, 1)[:, None]
    write("sting_" + name, y, 1)
    return "sting_%s  %.1f s  peak %.2f" % (name, len(y) / SR, abs(y).max())

def up(notes, o):
    return [(b, d, m + o, v) for b, d, m, v in notes]

STINGS = ["concord", "vharr", "rust", "oruun", "outlaw", "you", "city", "victory", "defeat", "titan", "war_vharr", "war_concord", "war_rust"]

def check():
    """How much of each tune's length sits on its chords, and its range."""
    for k in list(THEMES) + list(STORY):
        t = Theme(k)
        on = sum(d for b, d, m, _ in t.tune if m % 12 in [x % 12 for x in triad(t.chord(b))])
        al = sum(d for _, d, _, _ in t.tune)
        bad = [(b, d, m) for b, d, m, _ in t.tune if d >= 2 and m % 12 not in [x % 12 for x in triad(t.chord(b))]]
        print("%-8s %5.1f s  %3.0f%% on the chord  notes %d-%d  long notes off it: %s" % (k, t.n / SR, 100 * on / al, min(m for _, _, m, _ in t.tune), max(m for _, _, m, _ in t.tune), bad))

if __name__ == "__main__":
    a = sys.argv[1:]
    if "--check" in a:
        check()
        raise SystemExit
    jobs = [(loop, (k, p)) for k in THEMES if not a or k in a for p in LEVEL]
    jobs += [(piece, k) for k in STORY_LEVEL if not a or "story" in a or k in a or ("act3" in a and k in ACT3) or ("light" in a and k in LIGHT) or ("hands" in a and k in HANDS)]
    if not a or "stings" in a:
        jobs += [(sting, s) for s in STINGS]
    elif "story" in a:
        jobs += [(sting, s) for s in STINGS if s.startswith("war_")]
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        for r in [pool.apply_async(f, (x,)) for f, x in jobs]:
            print(r.get(), flush=True)
