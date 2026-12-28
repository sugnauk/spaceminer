#!/usr/bin/env python3
"""Music for missions, planets and cities, played by score_epic.py's orchestra.

  <mission>_calm / _war / _peak   three loops locked together, like the clans'
  named_<boss>                    the boss's own instrument, over all three
  land_<kind>, city_<shape>       one calm loop each (score.gd LANDS, city_form.gd FORMS)
  house_0, house_1                the casino's band, and the same band when you win big
  sting_<call>                    a boss walks in, an offer, a job done or lost

Writes godot/assets/music/score/*.ogg; godot/src/core/score.gd says what plays
where. Needs what score_epic.py needs.

  python3 tools/score_places.py [names]           everything, or just those
  python3 tools/score_places.py --samples OUT_DIR [names]   mp3s for a listening
                              page, each with a little of its own loop at both ends (PAD)
  python3 tools/score_places.py --check           does every tune fit its chords?
"""
import os, subprocess, sys, tempfile, wave
from multiprocessing import Pool
import numpy as np
import score_epic as E
from score_epic import SR, T, boom, clank, crash, drum, filt, kick, mix, riser, roll, root, sf, snare, syn, triad

PAD = 0.1        # s

E.STORY.update({
    # a street behind someone who must not turn round
    "followed": {"bpm": 92, "form": "AABA",
        "A": ("Dm Dm Bb A Dm Gm Bb A", "F4:1 A4:1 D5:2 | C#5:.5 D5:.5 A4:3 | Bb4:1 A4:.5 G4:.5 F4:2 | E4:2 C#4:2 | r:1 D4:.5 F4:.5 A4:2 | Bb4:1.5 A4:.5 G4:2 | F4:1 G4:.5 F4:.5 D4:2 | E4:4"),
        "B": ("Gm Dm Bb F Gm Dm Eb A", "D5:3 Bb4:1 | A4:2 F4:2 | D5:1 F5:1 D5:2 | C5:4 | Bb4:2 D5:2 | F5:3 D5:1 | Eb5:2 Bb4:1 G4:1 | A4:2 C#5:2")},
    # one horn on the wall, and what comes over the hill
    "line": {"bpm": 88, "form": "AABA",
        "A": ("Bm G D A Bm G Em F#", "B3:2 F#4:2 | G4:3 F#4:.5 D4:.5 | F#4:3 A4:1 | E4:4 | B3:2 F#4:2 | B4:3 A4:.5 G4:.5 | G4:2 E4:2 | F#4:4"),
        "B": ("G A Bm D G A F# F#", "B4:3 D5:1 | C#5:2 A4:2 | D5:3 C#5:.5 B4:.5 | A4:2 F#4:2 | B4:2 D5:2 | E5:3 C#5:1 | C#5:2 A#4:2 | F#4:4")},
    # the same swagger for every boss, on an instrument of their own
    "named": {"bpm": 120, "form": "AABA",
        "A": ("Fm Fm Db C Fm Bbm Db C", "F4:1 r:.5 F4:.5 Ab4:1 C5:1 | B4:.5 C5:.5 Ab4:1 F4:2 | Db5:1.5 C5:.5 Ab4:2 | G4:2 E4:2 | F4:1 r:.5 F4:.5 Ab4:1 C5:1 | Db5:1.5 C5:.5 Bb4:2 | Ab4:1 Db5:1 F5:2 | E5:2 C5:2"),
        "B": ("Db Ab Bbm Fm Db Ab C C", "F5:3 Db5:1 | Eb5:2 C5:2 | Db5:1 F5:1 Db5:1 Bb4:1 | C5:4 | F5:2 Ab5:2 | Eb5:3 C5:1 | E5:2 G5:2 | C5:4")},
    # the casino after midnight: a small band that has all the time in the world
    "house": {"bpm": 72, "form": "AABCA",
        "A": ("Dm Gm C F Bb Gm A Dm", "A4:1.67 F4:.33 D4:2 | Bb4:1.67 A4:.33 G4:2 | r:1 E4:.67 G4:.33 C5:2 | A4:3 r:1 | D5:1.67 C5:.33 Bb4:2 | r:1 G4:.67 Bb4:.33 D5:2 | C#5:1.67 A4:.33 E4:2 | D4:3 r:1"),
        "B": ("Bb C Am Dm Gm C F A", "F5:1.67 D5:.33 Bb4:2 | E5:3 C5:1 | C5:1.67 A4:.33 E4:2 | F4:3 A4:1 | Bb4:1 D5:.67 G5:.33 F5:2 | E5:2 G4:2 | A4:3 C5:1 | C#5:4"),
        "C": ("F Am Bb F Gm Dm Bb A", "C5:.67 A4:.33 F4:3 | E5:2 C5:2 | D5:1.67 F5:.33 D5:2 | C5:4 | r:1 D5:.67 Bb4:.33 G4:2 | A4:3 F4:1 | Bb4:1.67 D5:.33 F5:2 | E5:2 C#5:2")},
    # grass, wind, nobody shooting
    "green": {"bpm": 76, "form": "ABA",
        "A": ("F Dm Bb C F Am Bb C", "A4:1 C5:1 F5:2 | E5:1 D5:1 A4:2 | Bb4:1 D5:1 F5:1.5 D5:.5 | C5:4 | A4:1 C5:1 F5:2 | E5:1.5 D5:.5 C5:2 | D5:2 Bb4:2 | G4:2 C5:2"),
        "B": ("Bb F Gm Dm Bb F Gm C", "F5:3 D5:1 | C5:2 A4:2 | Bb4:1 D5:1 G5:2 | F5:2 D5:2 | D5:2 F5:2 | A5:3 F5:1 | G5:2 D5:2 | E5:2 C5:2")},
    # crystal ground that hums back
    "glass": {"bpm": 66, "form": "ABA",
        "A": ("Ab Bb Gm Cm Ab Bb F F", "Eb5:4 | D5:2 F5:2 | D5:3 Bb4:1 | C5:4 | C5:2 Eb5:2 | F5:4 | A4:2 C5:2 | C5:4"),
        "B": ("Db Ab Eb Bb Db Ab F G", "F5:2 Ab5:2 | Eb5:4 | G5:2 Bb4:2 | D5:4 | Ab4:2 F5:2 | Eb5:2 C5:2 | A4:4 | B4:2 D5:2")},
    # neon on the river
    "river": {"bpm": 96, "form": "AABA",
        "A": ("C#m A E B C#m A F#m G#", "G#4:1.5 C#5:.5 E5:2 | E5:1 C#5:1 A4:2 | B4:3 G#4:1 | F#4:2 D#4:2 | G#4:1.5 C#5:.5 E5:2 | E5:1 F#5:1 A5:2 | A5:1 F#5:1 C#5:2 | C5:2 D#5:2"),
        "B": ("A B G#m C#m A B E G#", "C#5:3 E5:1 | F#5:2 D#5:2 | B4:1 D#5:1 G#5:2 | E5:4 | C#5:2 A5:2 | F#5:3 D#5:1 | E5:2 G#5:2 | D#5:4")},
    # a city that is mostly furnace
    "crater": {"bpm": 84, "form": "AABA",
        "A": ("Am F Dm E Am C Dm E", "A3:2 C4:1 E4:1 | F4:3 C4:1 | D4:2 F4:2 | E4:2 B3:2 | A3:2 C4:1 E4:1 | G4:3 E4:1 | F4:2 D4:2 | E4:4"),
        "B": ("F G Am C F G E E", "A4:3 C5:1 | B4:2 G4:2 | C5:2 A4:2 | G4:4 | A4:2 F4:2 | B4:2 D5:2 | B4:2 G#4:2 | E4:4")},
    # --- the rest of the set
    # somebody is getting away, and it may be you
    "runner": {"bpm": 140, "form": "AABA",
        "A": ("Em Em C D Em G A B", "E4:1 G4:1 B4:2 | A4:.5 B4:.5 G4:1 E4:2 | G4:1 C5:1 E5:2 | D5:2 A4:2 | E5:1 D5:.5 B4:.5 G4:2 | D5:2 B4:2 | C#5:1 E5:1 A4:2 | B4:2 D#5:2"),
        "B": ("C G D Em C G Am B", "E5:3 C5:1 | D5:2 B4:2 | F#5:3 D5:1 | E5:2 B4:2 | G5:2 E5:2 | D5:3 G5:1 | E5:2 C5:2 | D#5:4")},
    # up above the lights, after everyone has gone home
    "rooflines": {"bpm": 80, "form": "AABA",
        "A": ("F#m D A E F#m D Bm C#", "F#4:3 A4:1 | A4:2 F#4:2 | E4:1 A4:1 C#5:2 | B4:4 | C#5:3 A4:1 | D5:2 A4:2 | B4:1 D5:1 F#5:2 | F5:2 C#5:2"),
        "B": ("D E F#m C#m D E C# C#", "F#5:3 D5:1 | E5:2 B4:2 | C#5:2 A4:2 | G#4:4 | A4:2 F#5:2 | G#5:3 E5:1 | F5:2 C#5:2 | G#4:4")},
    # nobody has breathed this air for years. Nearly all of it is silence
    "cold": {"bpm": 60, "form": "AB",
        "A": ("Bm Bm Bm Bm G G Bm Bm", "r:4 | r:2 F#5:2 | r:4 | r:4 | r:4 | D5:4 | r:4 | r:4"),
        "B": ("Bm Bm Em Em G G Bm F#", "r:4 | r:4 | r:2 B4:2 | r:4 | r:4 | D5:2 B4:2 | r:4 | C#5:4")},
    # a machine that knows you are in the building
    "pressure": {"bpm": 112, "form": "AABA",
        "A": ("Bbm Bbm Gb F Bbm Ebm Gb F", "Bb3:1 Db4:1 F4:2 | E4:.5 F4:.5 Db4:3 | Gb4:2 Bb4:2 | A4:2 F4:2 | Bb4:1 Ab4:.5 F4:.5 Db4:2 | Eb4:2 Gb4:2 | Bb4:3 Gb4:1 | A4:4"),
        "B": ("Ebm Bbm Gb Db Ebm Bbm F F", "Gb4:2 Bb4:2 | Db5:3 Bb4:1 | Bb4:1 Db5:1 Gb5:2 | F5:4 | Eb5:2 Bb4:2 | F5:3 Db5:1 | C5:2 A4:2 | F4:4")},
    # tracks, and whatever made them
    "game": {"bpm": 100, "form": "AABA",
        "A": ("Am Am G Am F G Am E", "A4:3 C5:1 | E4:2 A4:2 | B4:1 D5:1 G4:2 | A4:4 | C5:2 A4:2 | D5:3 B4:1 | C5:1 B4:.5 A4:.5 E4:2 | E4:2 G#4:2"),
        "B": ("F G Em Am F G E E", "C5:2 F5:2 | D5:3 B4:1 | G4:2 B4:2 | C5:4 | A4:1 C5:1 F5:2 | G5:3 D5:1 | E5:2 B4:2 | G#4:4")},
    "desert": {"bpm": 84, "form": "ABA",
        "A": ("E F E Dm E F Am E", "E4:1 F4:.5 G#4:.5 B4:2 | C5:1 A4:1 F4:2 | G#4:3 B4:1 | A4:2 F4:2 | B4:1 C5:.5 B4:.5 G#4:2 | A4:1 C5:1 F5:2 | E5:2 C5:2 | B4:4"),
        "B": ("Am G F E Am G F E", "E5:3 C5:1 | D5:2 B4:2 | C5:1 A4:1 F4:2 | G#4:4 | C5:2 E5:2 | D5:1 G5:1 D5:2 | C5:2 A4:2 | B4:2 E4:2")},
    # ash, embers, poison and things that grow in it
    "fire": {"bpm": 72, "form": "ABA",
        "A": ("Fm Db Eb C Fm Db Bbm C", "F4:2 Ab4:2 | Ab4:3 F4:1 | G4:2 Bb4:2 | G4:4 | C5:2 Ab4:2 | F4:1 Ab4:1 Db5:2 | Db5:2 Bb4:2 | C5:4"),
        "B": ("Db Eb Fm Fm Db Eb C C", "F5:3 Db5:1 | Eb5:2 Bb4:2 | Ab4:2 C5:2 | F4:4 | Ab4:2 Db5:2 | Bb4:2 G4:2 | E4:2 G4:2 | C5:4")},
    "ice": {"bpm": 64, "form": "ABA",
        "A": ("D A Bm G D F#m G A", "F#5:2 D5:2 | E5:4 | D5:2 B4:2 | B4:4 | A4:2 D5:2 | C#5:2 A4:2 | B4:2 D5:2 | E5:4"),
        "B": ("G D Em Bm G D G A", "B4:2 D5:2 | F#5:4 | G5:2 E5:2 | D5:4 | D5:2 G5:2 | A5:2 F#5:2 | D5:2 B4:2 | C#5:4")},
    # a black sky at noon
    "airless": {"bpm": 58, "form": "AB",
        "A": ("Em C Em D Em C Am Bm", "B4:4 | G4:2 E4:2 | r:2 E5:2 | D5:2 A4:2 | B4:4 | C5:4 | E5:2 C5:2 | D5:4"),
        "B": ("G D Am Em C G D D", "D5:4 | A4:2 F#4:2 | C5:2 E5:2 | B4:4 | G4:2 C5:2 | B4:2 D5:2 | F#5:4 | A4:4")},
    # warm lamps under a dome, snow on the glass
    "dome": {"bpm": 92, "form": "AABA",
        "A": ("Eb Cm Ab Bb Eb Gm Ab Bb", "G4:1 Bb4:1 Eb5:2 | D5:.5 C5:.5 G4:1 Eb4:2 | C5:1.5 Bb4:.5 Ab4:2 | F4:2 Bb4:2 | G4:1 Bb4:1 Eb5:2 | D5:2 Bb4:2 | C5:1 Eb5:1 Ab5:2 | F5:2 D5:2"),
        "B": ("Ab Bb Gm Cm Ab Bb Eb Bb", "Eb5:3 C5:1 | D5:2 F5:2 | D5:1 Bb4:1 G4:2 | C5:4 | C5:2 Ab4:2 | D5:3 F5:1 | Eb5:2 G4:2 | F4:4")},
    "spire": {"bpm": 108, "form": "AABA",
        "A": ("D#m B F# C# D#m B G#m C#", "A#4:1 D#5:1 F#5:2 | F#5:1 D#5:1 B4:2 | C#5:3 A#4:1 | G#4:2 C#5:2 | A#4:1 D#5:1 F#5:2 | D#5:2 F#5:2 | G#5:1 D#5:1 B4:2 | F5:2 C#5:2"),
        "B": ("B C# A#m D#m B C# F# C#", "F#5:2 D#5:2 | F5:3 G#5:1 | F5:2 C#5:2 | F#5:4 | D#5:2 B4:2 | G#5:2 F5:2 | F#5:3 C#5:1 | G#4:4")},
    # a caravan coming in through the gate
    "fort": {"bpm": 96, "form": "AABA",
        "A": ("Dm Dm C Dm Bb C Gm A", "D4:1 F4:1 A4:2 | D5:1 C5:.5 Bb4:.5 A4:2 | G4:1 C5:1 E5:2 | D5:4 | F5:2 D5:2 | E5:3 C5:1 | D5:1 Bb4:1 G4:2 | A4:2 C#5:2"),
        "B": ("F C Gm Dm Bb F Gm A", "A4:2 C5:2 | G4:2 E5:2 | D5:3 Bb4:1 | A4:4 | D5:2 F5:2 | C5:2 A4:2 | Bb4:2 D5:2 | E5:4")},
    # sun on the harbour
    "island": {"bpm": 104, "form": "AABA",
        "A": ("G D Em C G D C D", "B4:1 D5:1 G5:2 | F#5:1 D5:1 A4:2 | G4:1 B4:1 E5:2 | C5:4 | B4:1 D5:1 G5:2 | A5:1 F#5:1 D5:2 | E5:2 C5:2 | D5:2 A4:2"),
        "B": ("C D Bm Em C G Am D", "E5:3 C5:1 | F#5:2 D5:2 | D5:1 B4:1 F#4:2 | G4:4 | C5:2 E5:2 | D5:2 B4:2 | C5:1 E5:1 A4:2 | F#4:4")},
    # stilts, stills and green water
    "isles": {"bpm": 78, "form": "AABA",
        "A": ("Gm Eb Gm D Cm Gm Eb D", "G4:2 Bb4:1 D5:1 | Bb4:3 G4:1 | D4:2 G4:2 | F#4:4 | Eb4:2 G4:2 | Bb4:2 D5:2 | G4:1 Bb4:1 Eb5:2 | D5:2 A4:2"),
        "B": ("Cm F Bb Eb Cm Gm D D", "Eb5:3 C5:1 | C5:2 A4:2 | D5:2 Bb4:2 | G4:4 | C5:2 G4:2 | D5:2 Bb4:2 | A4:2 F#4:2 | D4:4")},
    # the bar at the bottom of a pressure dome
    "moon": {"bpm": 88, "form": "AABA",
        "A": ("Bm G Em F# Bm D G F#", "F#4:2 B4:2 | D5:1 B4:1 G4:2 | E4:1 G4:1 B4:2 | A#4:4 | B4:1 D5:1 F#5:2 | D5:2 A4:2 | B4:3 G4:1 | C#5:2 A#4:2"),
        "B": ("G A D Bm G A F# F#", "B4:2 D5:2 | C#5:3 E5:1 | D5:2 A4:2 | F#4:4 | G4:2 B4:2 | A4:2 E5:2 | C#5:2 F#5:2 | A#4:4")},
})

def low(t, v, o=0, secs=None):
    """The chord's root, held for each bar."""
    return [(s, d, root(c) + o, v) for s, d, c in t.chords if t.in_(s, secs)]

def stabs(t, at, v, o=0, d=.35, secs=None):
    return [(s + q, d, m + o, v) for s, _, c in t.chords if t.in_(s, secs) for q in at for m in triad(c)]

def wind(b, fc=700, every=16):
    """Air that comes and goes, once every so many beats."""
    k = np.arange(b.N) / (b.beat * every * SR)
    return np.stack([filt(filt(E.rng.normal(size=b.N), fc), 150, "high") * (.55 - .45 * np.cos(2 * np.pi * (k + o))) for o in (0, .3)], 1)

def tick():
    t = T(.05)
    return (np.sin(2 * np.pi * 2300 * t) + .6 * np.sin(2 * np.pi * 3700 * t)) * np.exp(-t / .007)

BRUSH, POWER, KIT808 = 40, 16, 25

def parts(name, t, b):
    n = len(t.secs)
    if name == "followed_calm":     # walking bass, brushes, a lamp at the end of the street
        return [(sf(b, 32, t.run(1, [0, 2, 3, 4, 0, 4, 3, 2], None, -12, 80, 8, .95)), -18, 0, .15), (sf(b, 0, t.hits([(0, 40, 45), (1, 38, 62), (2, 40, 45), (3, 38, 66), (3.67, 38, 34), (0, 51, 40), (1, 51, 48), (1.67, 51, 34), (2, 51, 40), (3, 51, 48)]), 128), -24, .15, .25),
            (sf(b, 11, t.mel([0, 2], 0, -30)), -21, .3, .7), (sf(b, 59, t.mel([1, 3], 0, -25)), -21, -.2, .7), (sf(b, 4, t.pads([1, 2, 3], 0, 48)), -25, -.35, .4), (syn(b, t.pads(None, -12, 60, True), a=1.2, r=.9, fc=380), -27, 0, .3)]
    if name == "followed_war":      # they looked back
        return [(drum(b, [(k * .5, 1 if k % 4 == 0 else .55) for k in range(int(t.beats * 2))], tick()), -30, .35, .35), (syn(b, t.run(.25, [0, None, 0, 0, None, 0, 1, None], None, 0, 85, 12), a=.003, d=.1, s=.35, r=.04, det=.01, fc=850), -19, 0, .08),
            (sf(b, 45, t.run(.25, [2, 3, 4, 3], None, 12, 70, 22)), -22, -.4, .35), (sf(b, 44, t.pads(None, 12, 80)), -23, .3, .5), (sf(b, 116, t.hits([(0, 45, 90), (1.5, 50, 62), (3, 45, 80)])), -21, 0, .4), (sf(b, 42, t.mel([1, 2, 3], -12, 0)), -20, -.15, .45),
            (sf(b, 59, stabs(t, (1.5,), 78, 0, .3)), -26, .25, .5)]
    if name == "followed_peak":     # and now they are running, or you are
        return [(drum(b, t.every([(0, 100), (1.5, 80), (2, 95), (3.5, 70)]), kick()), -17, 0, .05), (sf(b, POWER, t.hits([(1, 40, 105), (3, 40, 112), (3.75, 38, 70)]), 128), -20, .1, .3), (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 90, 25, .7)), -20, -.35, .3),
            (sf(b, 48, t.mel(None, 12, 8)), -18, .1, .45), (sf(b, 57, t.mel(None, -12, 12)), -19, .25, .35), (sf(b, 61, stabs(t, (0, 1.5, 2.75), 108)), -20, -.1, .35), (sf(b, 58, low(t, 105)), -21, 0, .3), (roll(t, b), -25, 0, .4), (crash(t, b, range(n)), -28, 0, .5)]
    if name == "line_calm":         # a horn, the wind, and a long look at the ridge
        return [(wind(b, 600), -31, 0, .3), (sf(b, 60, t.mel(None, 0, -18)), -18, -.2, .9), (sf(b, 48, t.pads(None, 0, 48, False, True)), -23, 0, .6), (sf(b, 43, low(t, 58)), -23, .15, .5), (syn(b, t.pads([1, 2, 3], -12, 60, True), a=1.5, r=1, fc=360), -26, 0, .3),
            (sf(b, 48, t.hits([(q, 38, v) for q, v in ((0, 42), (2, 34), (2.5, 22), (3, 36), (3.25, 22), (3.5, 26), (3.75, 24))], [1, 2, 3]), 128), -31, .35, .9), (sf(b, 47, [(z - 2, 2, 42, 50) for _, z in t.secs]), -28, 0, .8), (sf(b, 53, t.pads([2], 12, 45)), -28, 0, .9)]
    if name == "line_war":          # they are at the wall
        return [(sf(b, 116, t.hits([(0, 43, 120), (.75, 47, 85), (1.5, 43, 105), (2, 43, 112), (2.75, 47, 88), (3.5, 50, 95)])), -15, 0, .4), (drum(b, t.every([(0, 100), (2, 95)]), kick()), -18, 0, .05), (sf(b, 48, t.run(.25, [1, 1, 3, 1, 4, 1, 3, 1], None, 0, 88, 24, .65)), -20, -.35, .3), (sf(b, 43, t.run(.5, [0, 0, 1, 0], None, 0, 98)), -21, .25, .2),
            (sf(b, 48, t.hits([(q, 38, v) for q, v in ((0, 98), (.5, 52), (.75, 58), (1, 88), (1.75, 55), (2, 98), (2.5, 52), (2.75, 58), (3, 90), (3.25, 58), (3.5, 68), (3.75, 74))]), 128), -22, .15, .35), (sf(b, 57, t.pads(None, -12, 92, True)), -21, .3, .35), (sf(b, 60, t.mel(None, 0, 8)), -19, -.3, .4),
            (syn(b, t.run(.5, [0, 0, 1, 0], None, 0, 92), a=.005, d=.2, s=.6, r=.06, fc=800), -20, 0, .05), (roll(t, b), -25, 0, .4), (crash(t, b, range(n)), -28, 0, .5)]
    if name == "line_peak":         # the last wave, and nobody has moved
        return [(sf(b, 52, t.mel(None, 12, 20)), -17, 0, .6), (sf(b, 52, t.pads(None, 12, 115)), -18, 0, .6), (sf(b, 53, t.pads(None, 0, 105)), -21, 0, .7), (sf(b, 56, t.mel(None, 0, 20)), -18, .3, .4), (sf(b, 48, t.mel(None, 12, 10)), -18, -.15, .45), (sf(b, 61, t.pads(None, 0, 108)), -20, .1, .4),
            (sf(b, 58, low(t, 112)), -20, 0, .3), (sf(b, 47, [(s, 2, root(c), 118) for s, _, c in t.chords]), -21, 0, .5), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -19, 0, .3), (sf(b, 14, [(s, 6, triad(t.chord(s))[0] + 12, 110) for s, _ in t.secs]), -28, .2, .7), (crash(t, b, range(n), 120), -25, 0, .6)]
    if name == "named_calm":        # they are talking; you are counting guns
        return [(syn(b, [(s + q, .4, root(c), v) for s, _, c in t.chords for q, v in ((0, 100), (1.5, 80), (2.5, 88))], a=.005, d=.25, s=.4, r=.08, det=.012, fc=600), -18, 0, .15), (sf(b, 0, t.hits([(1, 39, 78), (3, 39, 84)]), 128), -26, 0, .6), (sf(b, 44, t.pads(None, 0, 55)), -24, -.3, .5),
            (sf(b, 116, t.hits([(0, 41, 78), (2.5, 43, 52)])), -21, 0, .5), (sf(b, 45, t.run(.5, [None, 3, None, 4], None, 12, 62)), -26, .4, .4), (syn(b, t.pads(None, -12, 65, True), a=1, r=.7, fc=340), -25, 0, .3)]
    if name == "named_war":
        return [(drum(b, t.every([(0, 100), (1.5, 80), (2.5, 92)]), kick()), -16, 0, .05), (sf(b, POWER, t.hits([(1, 40, 112), (3, 40, 118), (3.75, 38, 72)]), 128), -19, .05, .3), (sf(b, POWER, t.hits([(k * .5, 42, 78 - 26 * (k % 2)) for k in range(8)]), 128), -27, .3, .1),
            (syn(b, t.run(.25, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 98, 14), a=.003, d=.12, s=.5, r=.04, det=.014, voices=7, fc=1250), -17, 0, .05), (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 88, 26, .65)), -20, -.4, .3), (sf(b, 61, stabs(t, (0, 1.5, 2.75), 106)), -20, .25, .35),
            (sf(b, 30, t.run(.5, [0, 0, 1, 0, 0, 1, 0, 0], None, 0, 95)), -23, .4, .2), (sf(b, 116, t.hits([(0, 43, 112), (2.5, 47, 92), (3.25, 50, 82)])), -19, 0, .4), (roll(t, b), -26, 0, .3), (crash(t, b, range(n)), -28, 0, .4)]
    if name == "named_peak":        # nearly down, and furious
        return [(sf(b, 52, t.pads(None, 12, 116)), -18, 0, .55), (sf(b, 56, t.mel(None, 0, 18)), -19, .3, .4), (sf(b, 48, t.mel(None, 12, 10)), -18, -.2, .45), (sf(b, 57, t.pads(None, -12, 108, True)), -20, .3, .35), (sf(b, 58, low(t, 112)), -21, 0, .3),
            (syn(b, t.run(.25, [3, 4, 5, 4], None, 12, 82, 16), "sq", .003, .1, .4, .05, voices=3, fc=2600), -25, -.4, .25), (sf(b, 116, t.run(.25, [0, None, 0, 1], None, 0, 88)), -21, 0, .35), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -19, 0, .3), (crash(t, b, range(n), 120), -26, 0, .5)]
    if name == "named_ivy":         # a graveyard fiddle and a music box
        return [(sf(b, 40, t.mel(None, 0, 12)), -17, -.1, .7), (sf(b, 10, t.mel(None, 12, -15)), -24, .35, .7), (sf(b, 53, t.mel([1, 2, 3], 12, -15)), -25, 0, .9)]
    if name == "named_tinman":      # tuba, trombones and something being hit with a hammer
        return [(sf(b, 58, t.mel(None, -24, 25)), -17, 0, .35), (sf(b, 57, t.mel(None, -12, 18)), -18, .1, .35), (drum(b, t.every([(0, 100), (2, 80), (2.5, 60)]), clank()), -26, .35, .5)]
    if name == "named_king":        # a church organ in a dead ship
        return [(sf(b, 19, t.mel(None, 0, 10) + t.mel(None, -12, 5)), -18, 0, .8), (sf(b, 19, t.pads(None, 0, 85, True)), -21, 0, .8), (sf(b, 52, t.mel([1, 2, 3], -12, 0)), -22, 0, .8)]
    if name == "land_green":
        return [(sf(b, 24, t.run(.5, [0, 2, 3, 4, 5, 4, 3, 2], None, 0, 62)), -20, -.3, .35), (sf(b, 73, t.mel([0], 0, -25)), -20, .2, .7), (sf(b, 68, t.mel([1], 0, -25)), -21, .2, .6), (sf(b, 40, t.mel([2], 0, -25)), -21, .15, .6), (sf(b, 73, t.mel([2], 12, -45)), -26, -.3, .8),
            (sf(b, 49, t.pads(None, 0, 52, True)), -23, 0, .6), (syn(b, t.pads([1, 2], 0, 60), a=1.5, r=1.1, fc=900), -26, 0, .5), (sf(b, 46, t.run(1, [1, 3, 4, 5], [1, 2], 12, 45)), -27, .4, .6), (sf(b, 32, t.run(1, [0, None], None, 0, 62, 0, 1.9)), -24, 0, .2), (wind(b, 900), -37, 0, .2)]
    if name == "land_glass":
        return [(syn(b, t.pads(None, 0, 65, True), "sin", 1.8, 1, .9, 1.4, voices=5, fc=1300), -21, 0, .6), (sf(b, 8, t.run(.5, [1, 4, None, 5, 3, None, 4, None], None, 24, 48)), -26, -.45, .9), (sf(b, 98, t.mel([0, 2], 0, -35)), -22, .2, .9), (sf(b, 53, t.mel([1, 2], 0, -25)), -22, -.15, .9), (sf(b, 42, t.mel([1], -12, -30)), -25, .3, .7),
            (sf(b, 49, t.pads([1, 2], 12, 38)), -28, 0, .8), (syn(b, t.run(.25, [3, None, 5, None, 4, None, None, 5], [0, 1, 2], 12, 45), "sin", .004, .2, .1, .3, voices=3), -29, .45, .9), (sf(b, 14, [(s + 2, 4, triad(c)[1] + 12, 42) for s, _, c in t.chords[::4]]), -32, 0, 1)]
    if name == "city_river":        # synths first, strings behind them
        return [(syn(b, t.run(.5, [0, 0, 1, 0, 0, 1, 0, 1], None, 0, 85, 10), a=.004, d=.18, s=.45, r=.06, fc=800), -18, 0, .08), (syn(b, t.pads(None, 0, 72), a=.5, r=.6, det=.012, voices=7, fc=1700), -22, 0, .45), (syn(b, t.run(.25, [2, 3, 4, 5, 4, 3, 4, 3], None, 12, 55, 14), "sq", .003, .1, .2, .08, voices=3, fc=2200), -26, .4, .5),
            (sf(b, KIT808, t.hits([(0, 36, 92), (1, 38, 78), (1.75, 36, 58), (2.5, 36, 80), (3, 38, 82)] + [(k * .5, 42, 56 - 18 * (k % 2)) for k in range(8)]), 128), -21, 0, .25), (syn(b, t.mel([1, 3], 0, -10), a=.03, d=.3, s=.7, r=.25, det=.009, fc=2800), -21, -.1, .6), (sf(b, 66, t.mel([0, 2], -12, -20)), -21, .15, .6),
            (sf(b, 48, t.mel([2, 3], 12, -30)), -24, -.2, .6), (sf(b, 49, t.pads([1, 2, 3], 0, 55, True)), -25, 0, .5), (sf(b, 4, t.pads(None, 0, 45)), -28, -.35, .4)]
    if name == "runner_calm":       # already fast
        return [(sf(b, 45, t.run(.5, [0, 3, 1, 4], None, 12, 72, 18)), -20, -.35, .3), (syn(b, t.run(.25, [0, None, 0, None, 1, None, 0, None], None, 0, 78, 14), a=.003, d=.09, s=.3, r=.04, det=.01, fc=700), -20, 0, .08), (drum(b, t.every([(k * .5, 100 if k % 2 == 0 else 55) for k in range(8)]), tick()), -31, .35, .3),
            (sf(b, 48, t.mel(None, 0, -35)), -22, .15, .5), (sf(b, 44, t.pads([1, 2, 3], 0, 58)), -25, .3, .5), (sf(b, 116, t.hits([(0, 45, 62), (2.5, 47, 48)])), -25, 0, .4)]
    if name == "runner_war":        # close enough to hear them breathe
        return [(drum(b, t.every([(0, 100), (1, 85), (2, 100), (3, 85)]), kick()), -17, 0, .05), (sf(b, POWER, t.hits([(1, 40, 100), (3, 40, 106)] + [(k * .5 + .5 * (k % 2) * .5, 42, 62) for k in range(8)]), 128), -21, .1, .25), (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 86, 24, .65)), -20, -.35, .3),
            (syn(b, t.run(.25, [0, 0, 1, 0, 0, 0, 1, 0], None, 0, 95, 14), a=.003, d=.11, s=.45, r=.04, det=.012, voices=7, fc=1150), -18, 0, .05), (sf(b, 116, t.hits([(0, 45, 105), (.75, 50, 78), (1.5, 45, 92), (2.5, 47, 96), (3.5, 52, 88)])), -19, 0, .4), (sf(b, 61, stabs(t, (0, 2.75), 96)), -23, .25, .35), (roll(t, b), -26, 0, .3), (crash(t, b, range(n)), -29, 0, .4)]
    if name == "runner_peak":       # one more corner
        return [(sf(b, 48, t.mel(None, 12, 10)), -17, -.15, .45), (sf(b, 60, t.mel(None, 0, 14)), -18, -.3, .4), (sf(b, 56, t.mel([1, 2, 3], 0, 14)), -19, .3, .4), (sf(b, 57, t.pads(None, -12, 100, True)), -21, .3, .35), (sf(b, 52, t.pads([2, 3], 12, 110)), -20, 0, .55),
            (sf(b, POWER, t.hits([(3, 38, 80), (3.25, 38, 86), (3.5, 38, 95), (3.75, 38, 105)]), 128), -24, .1, .3), (sf(b, 58, low(t, 105)), -22, 0, .3), (syn(b, t.run(.25, [3, 4, 5, 4], None, 12, 78, 16), "sq", .003, .1, .4, .05, voices=3, fc=2600), -26, .4, .25), (crash(t, b, range(n), 115), -27, 0, .5)]
    if name == "rooflines_calm":    # the hum of a city from above it
        return [(syn(b, t.pads(None, -12, 65, True), a=1.4, r=1, det=.01, voices=7, fc=430), -20, 0, .4), (wind(b, 500), -34, 0, .3), (sf(b, 45, t.run(.5, [None, 3, 4, None, 5, None, 4, None], None, 12, 52)), -24, .4, .6), (syn(b, t.mel([0, 2], 0, -20), a=.08, d=.5, s=.6, r=.5, det=.008, fc=1500), -22, -.1, .8),
            (sf(b, 11, t.mel([1, 3], 0, -35)), -23, .25, .8), (sf(b, 4, t.pads([1, 2, 3], 0, 42)), -27, -.35, .5), (syn(b, t.run(1, [0, None, 0, None], None, 0, 70), a=.01, d=.3, s=.3, r=.15, fc=420), -22, 0, .2)]
    if name == "rooflines_war":     # a torch sweeps the next roof
        return [(syn(b, t.run(.25, [0, None, 0, 0, None, 0, 1, 0], None, 0, 88, 14), a=.003, d=.12, s=.4, r=.05, det=.012, fc=900), -18, 0, .08), (sf(b, 45, t.run(.25, [2, 3, 4, 3], None, 12, 74, 20)), -21, -.4, .35), (sf(b, KIT808, t.hits([(0, 36, 100), (1, 38, 84), (2.5, 36, 88), (3, 38, 90)] + [(k * .5, 42, 58 - 16 * (k % 2)) for k in range(8)]), 128), -21, .1, .25),
            (sf(b, 44, t.pads(None, 12, 82)), -23, .3, .5), (sf(b, 116, t.hits([(0, 43, 92), (2.75, 47, 70)])), -22, 0, .45), (sf(b, 42, t.mel([1, 2, 3], -12, 0)), -21, .15, .45)]
    if name == "rooflines_peak":    # brass over the skyline
        return [(sf(b, 60, t.mel(None, 0, 14)), -17, -.3, .5), (sf(b, 57, t.mel(None, -12, 10)), -20, .3, .4), (sf(b, 48, t.mel(None, 12, 8)), -19, .1, .5), (sf(b, 61, t.pads(None, 0, 104)), -20, 0, .4), (sf(b, 58, low(t, 105)), -21, 0, .3), (drum(b, t.every([(0, 100), (1.5, 75), (2.5, 92)]), kick()), -18, 0, .05),
            (syn(b, t.run(.25, [2, 4, 5, 4], None, 12, 72, 14), "saw", .003, .1, .4, .06, voices=5, fc=2300), -25, -.4, .3), (roll(t, b), -26, 0, .4), (crash(t, b, range(n)), -28, 0, .5)]
    if name == "cold_calm":         # one far note, and something like breathing
        return [(wind(b, 380, 8), -25, 0, .4), (sf(b, 98, t.mel(None, 0, -45)), -27, .4, 1), (sf(b, 53, t.mel([1], 12, -60)), -32, -.5, 1), (syn(b, [(s, 16, 35, 70) for s in range(0, int(t.beats), 16)], a=4, r=2, fc=160), -28, 0, .3)]
    if name == "cold_war":          # drums, a long way down
        return [(drum(b, [(k * 4 + q, v) for k in range(int(t.beats / 4)) for q, v in ((0, 1.), (.75, .55))], boom()[:int(SR * .9)] * np.exp(-T(.9) / .25)), -17, 0, .4), (sf(b, 116, t.hits([(1.5, 41, 70), (3, 43, 55)])), -24, .2, .8), (sf(b, 44, t.pads(None, 12, 55)), -26, -.3, .7), (sf(b, 43, low(t, 60)), -25, .2, .5),
            (syn(b, t.run(.5, [0, None, 0, None], None, 0, 60), a=.01, d=.15, s=.3, r=.08, fc=380), -25, 0, .2)]
    if name == "cold_peak":         # it is not empty
        return [(sf(b, 116, t.hits([(0, 41, 112), (.75, 45, 82), (1.5, 41, 96), (2.5, 43, 88), (3.25, 47, 80)])), -17, 0, .45), (sf(b, 44, t.pads(None, 12, 100)), -20, -.3, .5), (sf(b, 58, low(t, 98)), -22, 0, .4), (sf(b, 52, t.pads(None, 0, 92)), -23, 0, .8), (syn(b, t.run(.25, [0, 0, 1, 0], None, 0, 88, 14), a=.004, d=.12, s=.4, r=.05, det=.014, voices=7, fc=850), -20, 0, .1),
            (sf(b, 48, t.run(.25, [1, 3, 1, 4], None, 0, 78, 22, .6)), -23, .3, .35)]
    if name == "pressure_calm":     # relays, pumps, a door somewhere
        return [(drum(b, t.every([(0, 100), (.75, 50), (1.5, 70), (2.5, 85), (3.25, 45)]), clank()[:int(SR * .2)]), -30, .3, .5), (syn(b, t.run(.5, [0, None, 0, None, 0, None, 1, None], None, 0, 78), a=.004, d=.12, s=.3, r=.05, det=.01, fc=520), -19, 0, .1), (sf(b, 44, t.pads([0, 1, 3], 0, 50)), -25, -.3, .6), (syn(b, t.pads(None, -12, 62, True), a=1, r=.7, fc=330), -23, 0, .3),
            (sf(b, 11, t.mel([0, 2], 0, -35)), -24, .35, .7), (sf(b, 42, t.mel([1, 3], 0, -30)), -23, -.15, .5), (drum(b, t.every([(k, 100) for k in range(4)]), tick()), -33, -.4, .3)]
    if name == "pressure_war":      # the alarm
        return [(drum(b, t.every([(0, 100), (1, 88), (2, 100), (3, 88)]), kick()), -17, 0, .05), (syn(b, t.run(.25, [0, 0, 0, 1, 0, 0, 1, 0], None, 0, 95, 14), a=.003, d=.1, s=.45, r=.04, det=.014, voices=7, fc=1100), -18, 0, .05), (drum(b, t.every([(.5, 80), (1.5, 100), (2.5, 80), (3.5, 100), (3.75, 60)]), clank()), -27, -.35, .35), (sf(b, 0, t.hits([(k * .25, 42, 74 - 26 * (k % 4 != 2)) for k in range(16)]), 128), -27, .3, .1),
            (sf(b, 48, t.run(.25, [1, 3, 1, 4], None, 0, 82, 24, .6)), -21, -.35, .3), (sf(b, 57, [(k * 4 + q, .9, m, 92) for k in range(int(t.beats / 4)) for q, m in ((0, root(t.chord(k * 4)) + 12), (2, root(t.chord(k * 4)) + 13))]), -23, .3, .4), (sf(b, 44, t.pads([1, 2, 3], 12, 88)), -23, .2, .4), (sf(b, 116, t.hits([(0, 43, 100), (2.5, 47, 80)])), -20, 0, .4), (crash(t, b, range(n)), -30, 0, .4)]
    if name == "pressure_peak":     # everything in the red
        return [(sf(b, 57, t.mel(None, 0, 14)), -18, .25, .4), (sf(b, 48, t.mel(None, 12, 8)), -18, -.15, .45), (sf(b, 61, stabs(t, (0, 1.5, 2.75), 112)), -19, 0, .35), (sf(b, 58, low(t, 110)), -21, 0, .3), (sf(b, 52, t.pads([1, 2, 3], 12, 108)), -20, 0, .55), (sf(b, POWER, t.hits([(1, 40, 112), (3, 40, 118), (3.5, 38, 80), (3.75, 38, 92)]), 128), -20, .1, .3),
            (riser(b, [(z - 4, z) for _, z in t.secs]), -28, 0, .3), (sf(b, 30, t.run(.5, [0, 0, 1, 0], None, 0, 92)), -24, -.4, .2), (crash(t, b, range(n), 115), -27, 0, .5)]
    if name == "game_calm":         # wood and skin, a long way off
        return [(sf(b, 115, t.hits([(0, 72, 62), (.75, 76, 45), (1.5, 72, 52), (2.5, 69, 50), (3.25, 76, 40)])), -26, .4, .7), (sf(b, 116, t.hits([(0, 45, 60), (2.5, 50, 42)])), -23, -.1, .7), (sf(b, 77, t.mel([0, 2], 0, -25)), -21, .15, .8), (sf(b, 75, t.mel([1, 3], 0, -25)), -21, -.15, .8), (sf(b, 43, low(t, 50, 0, [1, 2, 3])), -25, 0, .4),
            (wind(b, 800), -34, 0, .2), (sf(b, 108, t.run(1, [None, 4, None, 3], [2, 3], 12, 48)), -28, -.4, .6)]
    if name == "game_war":          # closer
        return [(sf(b, 116, t.hits([(0, 43, 108), (.75, 47, 80), (1.5, 43, 95), (2, 50, 82), (2.75, 47, 88), (3.5, 52, 78)])), -16, 0, .4), (sf(b, 117, t.hits([(1, 55, 82), (1.25, 57, 62), (3, 55, 88), (3.25, 57, 66), (3.75, 60, 62)])), -21, .3, .4), (sf(b, 115, t.run(.25, [5, None, 3, 5, None, 5, 3, None], None, 12, 72)), -25, -.4, .4),
            (sf(b, 43, t.run(.5, [0, 0, 1, 0], None, 0, 92)), -21, .15, .25), (sf(b, 44, t.pads([1, 2, 3], 0, 75)), -23, -.25, .5), (sf(b, 77, t.mel(None, 0, 5)), -20, .1, .6), (drum(b, t.every([(0, 95), (2.75, 70)]), kick()), -21, 0, .1)]
    if name == "game_peak":         # there it is
        return [(sf(b, 60, t.mel(None, 0, 16)), -17, -.3, .45), (sf(b, 48, t.mel(None, 12, 8)), -19, .15, .45), (sf(b, 57, t.pads(None, -12, 104, True)), -20, .3, .35), (sf(b, 58, low(t, 110)), -20, 0, .3), (sf(b, 48, t.run(.25, [1, 3, 4, 3], None, 0, 86, 24, .65)), -21, -.35, .3), (sf(b, 52, t.pads([2, 3], 0, 112)), -20, 0, .55),
            (sf(b, 116, t.run(.25, [0, None, 0, 1, 0, None, 1, 1], None, 0, 92)), -19, 0, .35), (drum(b, [(s, 1) for s, _ in t.secs], boom()), -19, 0, .3), (roll(t, b, 45, 0, 116, 55), -24, 0, .4), (crash(t, b, range(n), 112), -28, 0, .5)]
    if name == "named_dax":         # a dirty guitar that owes money
        return [(sf(b, 29, t.mel(None, 0, 12)), -18, -.15, .4), (syn(b, t.mel(None, 0, -5), a=.01, d=.3, s=.6, r=.12, det=.014, fc=2600), -22, .25, .4)]
    if name == "named_vesna":       # someone whistling on the ridge
        return [(sf(b, 78, t.mel(None, 12, 0)), -19, .2, .9), (sf(b, 45, t.mel(None, 0, 0)), -21, -.3, .4)]
    if name == "named_keeper":      # a banjo, a mouth organ and the bell
        return [(sf(b, 22, t.mel(None, 0, 8)), -18, .1, .6), (sf(b, 105, t.mel(None, 0, 10)), -21, -.3, .4), (sf(b, 14, [(s, 4, root(c) + 24, 70) for s, _, c in t.chords[::4]]), -27, .3, 1)]
    if name == "named_malo":        # an accordion that has changed sides twice
        return [(sf(b, 21, t.mel(None, 0, 14)), -18, -.2, .35), (sf(b, 57, t.mel([1, 3], -12, 12)), -20, .3, .35), (sf(b, 21, t.mel([2], 12, 0)), -22, .3, .35)]
    if name == "named_vale":        # a piano in an expensive room
        return [(sf(b, 1, t.mel(None, 0, 8) + t.mel(None, -12, -10)), -18, -.1, .5), (sf(b, 11, t.mel([1, 2, 3], 12, -25)), -25, .35, .7), (sf(b, 66, t.mel([2], 0, -10)), -22, .15, .5)]
    if name == "named_marshal":     # a bowed glass and a bugle
        return [(sf(b, 92, t.mel(None, 12, 0)), -20, .2, .9), (sf(b, 56, t.mel(None, 0, 0)), -19, -.15, .6), (sf(b, 9, t.mel(None, 12, -30)), -27, .4, .7)]
    if name == "named_greenwing":   # little lights in the dark
        return [(sf(b, 108, t.mel(None, 12, 12)), -19, .3, .7), (sf(b, 71, t.mel(None, -12, 8)), -19, -.2, .5), (sf(b, 45, t.mel([1, 2, 3], 0, 0)), -24, .1, .4)]
    if name == "named_thorn":       # breath, bone and gut string
        return [(sf(b, 77, t.mel(None, 0, 16)), -17, -.1, .7), (sf(b, 110, t.mel([1, 2, 3], -12, 5)), -21, .25, .5), (sf(b, 115, t.hits([(0, 70, 85), (.5, 74, 60), (1.5, 70, 75), (2.5, 74, 80)])), -27, .4, .6)]
    if name == "named_warden":      # something singing to its young
        return [(sf(b, 52, t.mel(None, -12, 10)), -19, 0, .8), (syn(b, t.mel(None, -24, 5), a=.04, d=.6, s=.7, r=.25, det=.02, voices=7, fc=900), -18, 0, .4), (sf(b, 10, t.mel([1, 2, 3], 12, -30)), -27, -.4, 1)]
    if name == "named_doukas":      # a lyre, low horns and an army that isn't there any more
        return [(sf(b, 60, t.mel(None, -12, 12)), -18, .1, .6), (sf(b, 46, t.mel([1, 2, 3], 0, -5)), -20, -.3, .5), (sf(b, 52, t.pads([2, 3], -12, 70)), -26, 0, .8), (sf(b, 116, t.hits([(0, 41, 88), (1.5, 41, 58), (2, 43, 80), (3.5, 41, 60)])), -24, .1, .5)]
    if name == "land_desert":       # strings that bend in the heat
        return [(sf(b, 104, t.run(.5, [0, None, 3, 4, None, 3, 5, None], None, 0, 58)), -21, -.35, .4), (sf(b, 69, t.mel([0], 0, -20)), -20, .15, .8), (sf(b, 75, t.mel([1], 0, -20)), -20, .2, .8), (sf(b, 42, t.mel([2], 0, -20)), -20, .1, .6), (sf(b, 116, t.hits([(0, 50, 48), (1.5, 55, 34), (2.5, 52, 40)], [1, 2])), -26, .3, .6), (sf(b, 49, t.pads(None, 0, 45, False, True)), -24, 0, .6), (syn(b, low(t, 60), a=1.2, r=1, fc=300), -25, 0, .3), (wind(b, 650), -33, 0, .2)]
    if name == "land_fire":         # low, slow, lit from underneath
        return [(syn(b, t.pads(None, -12, 70, True), a=1.6, r=1.2, det=.012, voices=7, fc=420), -20, 0, .4), (sf(b, 42, t.mel([0, 2], -12, -15)), -20, -.15, .6), (sf(b, 60, t.mel([1], 0, -35)), -21, .2, .9), (sf(b, 71, t.mel([2], 0, -35)), -23, .3, .7), (sf(b, 45, t.run(1, [None, 3, None, 4], None, 12, 45)), -28, .4, .8), (sf(b, 53, t.pads([1, 2], -12, 55)), -25, 0, .9),
            (sf(b, 116, t.hits([(0, 41, 55), (2.5, 43, 34)])), -25, 0, .7), (wind(b, 260, 8), -28, 0, .2)]
    if name == "land_ice":          # a piano in an empty white room
        return [(sf(b, 0, t.mel(None, 0, -45)), -20, -.1, .9), (sf(b, 0, t.run(1, [0, 3, 4, 3], None, 0, 34)), -26, -.2, .8), (sf(b, 49, t.pads([1, 2], 0, 45, True)), -23, 0, .7), (sf(b, 9, t.run(.5, [None, 5, None, None, 4, None, None, None], None, 24, 38)), -31, .45, 1), (sf(b, 53, t.pads([1], 12, 40)), -29, 0, 1), (sf(b, 40, t.mel([2], 12, -45)), -27, .3, .9), (wind(b, 1100), -33, 0, .3)]
    if name == "land_airless":      # your own suit, and the stars
        return [(syn(b, t.pads(None, 0, 60, True), "sin", 2.2, 1, .9, 1.8, voices=5, fc=900), -21, 0, .7), (syn(b, t.pads(None, -12, 60, True), a=2, r=1.5, det=.008, fc=300), -23, 0, .4), (sf(b, 27, t.mel(None, 0, -30)), -21, -.2, 1), (sf(b, 92, t.mel([1], 12, -45)), -27, .3, 1), (syn(b, t.run(.5, [3, None, None, 5, None, None, 4, None], None, 12, 42), "sin", .004, .25, .1, .4, voices=3), -30, .45, 1)]
    if name == "city_dome":         # a lounge band under the lamps
        return [(sf(b, 32, t.run(1, [0, 2, 3, 4], None, -12, 72, 6, .95)), -19, 0, .15), (sf(b, 0, t.hits([(0, 40, 42), (1, 38, 55), (2, 40, 42), (3, 38, 58), (0, 51, 42), (1, 51, 50), (1.67, 51, 34), (2, 51, 42), (3, 51, 50), (3.67, 51, 34)]), 128), -25, .2, .25), (sf(b, 4, t.pads(None, 0, 52)), -23, -.35, .35), (sf(b, 11, t.mel([0, 3], 0, -20)), -20, .25, .6),
            (sf(b, 66, t.mel([1], -12, -15)), -20, .1, .5), (sf(b, 71, t.mel([2], 0, -20)), -20, -.1, .5), (sf(b, 49, t.pads([1, 2, 3], 0, 50, True)), -25, 0, .6), (sf(b, 9, t.mel([3], 12, -50)), -31, .4, .9)]
    if name == "house_0":           # the casino: brushes, a bass, a piano and whoever feels like a solo
        swing = [(0, 40, 40), (1, 38, 50), (2, 40, 40), (3, 38, 52), (0, 51, 38), (1, 51, 46), (1.67, 51, 30), (2, 51, 38), (3, 51, 46), (3.67, 51, 30)]
        return [(sf(b, 32, t.run(1, [0, 3, 4, 2, 0, 4, 3, 2], None, -12, 74, 6, .95)), -18.5, 0, .15), (sf(b, 0, t.hits(swing), 128), -25, .2, .25), (sf(b, 0, stabs(t, [1.67], 46, 0, 1.2) + stabs(t, [0], 40, 0, .9)), -23, -.35, .35), (sf(b, 11, t.mel([0, 4], 0, -22)), -20, .25, .6),
            (sf(b, 66, t.mel([1], -12, -12)), -19.5, .1, .5), (sf(b, 59, t.mel([2], 0, -22)), -21, -.15, .55), (sf(b, 26, t.mel([3], 0, -20)), -20.5, .3, .45), (sf(b, 49, t.pads([2, 3], 0, 46, True)), -26, 0, .6), (sf(b, 11, t.run(1, [None, None, 5, None], [1, 2, 3], 12, 38)), -30, .4, .8)]
    if name == "house_1":           # somebody has won: the whole band is on its feet, over house_0
        kicks = [(0, 36, 84), (2, 36, 74), (1, 38, 70), (3, 38, 80), (3.67, 38, 44), (0, 59, 66), (1, 59, 60), (1.67, 59, 46), (2, 59, 66), (3, 59, 60), (3.67, 59, 48)]
        return [(sf(b, 61, stabs(t, [0, 1.67, 3.67], 98, 0, .3)), -19, 0, .4), (sf(b, 56, t.mel(None, 0, 0)), -20, .25, .5), (sf(b, 57, t.mel(None, -12, -5)), -21.5, -.3, .5), (sf(b, 65, t.mel([2, 3], 0, -5)), -22, .1, .5), (sf(b, 0, t.hits(kicks), 128), -21, .1, .3), (sf(b, 48, t.pads(None, 12, 62)), -24, 0, .6),
            (sf(b, 9, t.run(.5, [5, None, 4, None, 5, None, 3, None], None, 12, 48)), -29, .45, .8)]
    if name == "city_spire":        # light going round and round inside the glass
        return [(syn(b, t.run(.25, [1, 3, 4, 5, 4, 3, 5, 4], None, 12, 58, 14), "sq", .003, .12, .25, .12, voices=3, fc=2400), -23, -.4, .55), (syn(b, t.run(.5, [0, 0, None, 0, 1, None, 0, None], None, 0, 82), a=.004, d=.16, s=.4, r=.06, fc=760), -19, 0, .08), (syn(b, t.pads(None, 0, 66), a=.8, r=.8, det=.01, voices=7, fc=1900), -23, 0, .5), (sf(b, 98, t.mel([0, 2], 0, -20)), -21, .25, .8),
            (sf(b, 48, t.mel([1, 3], 0, -20)), -21, .1, .6), (sf(b, KIT808, t.hits([(0, 36, 84), (2, 36, 80), (1, 39, 48), (3, 39, 52)] + [(k * .5 + .25, 42, 40) for k in range(8)]), 128), -24, 0, .3), (sf(b, 53, t.pads([2, 3], 12, 55)), -26, 0, .8), (sf(b, 9, t.run(1, [5, None, 4, None], [1, 2, 3], 12, 45)), -30, .45, .9)]
    if name == "city_fort":         # drums and strings coming through the gate
        return [(sf(b, 117, t.hits([(0, 48, 88), (1, 55, 55), (1.5, 52, 72), (2.5, 48, 80), (3, 55, 58), (3.5, 55, 48)])), -20, .1, .35), (sf(b, 0, t.hits([(k * .5, 54, 52 - 14 * (k % 2)) for k in range(8)]), 128), -29, .4, .3), (sf(b, 104, t.run(.5, [0, 3, 4, 3, 5, 4, 3, 4], None, 0, 62)), -22, -.4, .3),
            (sf(b, 69, t.mel([0, 3], 0, -10)), -20, .2, .55), (sf(b, 48, t.mel([1, 2], 0, -10)), -20, -.1, .5), (sf(b, 56, t.mel([2], 0, -30)), -23, .3, .6), (sf(b, 43, t.run(1, [0, None, 0, 1], None, 0, 78)), -21, 0, .2), (sf(b, 49, t.pads([1, 2, 3], 0, 52)), -25, 0, .5), (syn(b, low(t, 60), a=.8, r=.6, fc=380), -25, 0, .3)]
    if name == "city_island":       # quay, nets, a squeezebox
        return [(sf(b, 24, t.run(.5, [0, 3, 4, 3, 1, 4, 3, 4], None, 0, 66)), -20, -.35, .25), (sf(b, 12, t.run(.5, [3, None, 5, 4, None, 3, 4, None], [1, 2, 3], 12, 58)), -24, .4, .4), (sf(b, 21, t.mel([0, 3], 0, -15)), -20, .15, .4), (sf(b, 73, t.mel([1], 0, -15)), -20, .1, .55), (sf(b, 40, t.mel([2], 0, -15)), -20, -.1, .5),
            (sf(b, 32, t.run(1, [0, None, 1, None], None, 0, 78)), -20, 0, .15), (sf(b, 0, t.hits([(0, 36, 55), (2, 36, 50), (1, 37, 46), (3, 37, 50)] + [(k * .5, 82, 44 - 12 * (k % 2)) for k in range(8)]), 128), -26, .1, .3), (syn(b, t.pads([1, 2, 3], 0, 58), a=.8, r=.7, fc=1100), -26, 0, .4)]
    if name == "city_isles":        # frogs, a slide guitar, something bubbling
        return [(sf(b, 32, t.run(.5, [0, None, None, 0, 1, None, 0, None], None, 0, 76)), -19, 0, .15), (sf(b, 71, t.mel([0, 2], -12, -10)), -20, -.2, .5), (sf(b, 26, t.mel([1, 3], 0, -10)), -20, .2, .6), (sf(b, 22, t.mel([2], 0, -30)), -24, .3, .6), (sf(b, 0, t.hits([(.5, 73, 50), (1.5, 74, 42), (2.75, 73, 46), (1, 37, 50), (3, 37, 54), (0, 36, 56), (2.5, 36, 48)]), 128), -25, .1, .4),
            (sf(b, 12, t.run(.5, [None, 4, None, 3, None, None, 5, None], [1, 2, 3], 0, 52)), -26, -.45, .5), (syn(b, t.pads(None, -12, 62, True), a=1, r=.8, det=.012, fc=480), -24, 0, .4), (syn(b, t.run(.25, [None, None, 5, None, None, 3, None, None], None, 12, 40), "sin", .002, .05, .05, .06, voices=1), -31, .4, .7)]
    if name == "city_moon":         # last orders under a black sky
        return [(sf(b, KIT808, t.hits([(0, 36, 96), (1.75, 36, 62), (2.5, 36, 84), (1, 38, 82), (3, 38, 86)] + [(k * .5, 42, 50 - 14 * (k % 2)) for k in range(8)]), 128), -21, 0, .25), (syn(b, t.run(.5, [0, None, None, 0, None, 1, 0, None], None, 0, 86), a=.006, d=.25, s=.5, r=.08, fc=480), -18, 0, .08), (sf(b, 4, t.pads(None, 0, 54)), -22, -.35, .4), (sf(b, 59, t.mel([0, 2], 0, -15)), -20, .2, .7),
            (sf(b, 27, t.mel([1], 0, -20)), -21, -.2, .8), (sf(b, 66, t.mel([3], -12, -15)), -20, .1, .6), (sf(b, 49, t.pads([1, 2, 3], 12, 42)), -27, .2, .7), (syn(b, t.pads(None, -12, 60, True), a=1, r=.8, fc=350), -25, 0, .3)]
    return [(drum(b, t.every([(0, 100), (2, 85), (3.5, 45)]), clank()), -26, .35, .7), (sf(b, 116, t.hits([(0, 41, 100), (2, 41, 85), (3, 45, 60)])), -18, 0, .5), (drum(b, t.every([(0, 100)]), boom()[:int(SR * 1.2)] * np.exp(-T(1.2) / .4)), -23, 0, .4),     # city_crater
        (syn(b, t.run(.5, [0, None, 0, 0, 1, None, 0, None], None, 0, 88), a=.005, d=.2, s=.5, r=.07, det=.013, voices=7, fc=650), -19, 0, .1), (sf(b, 60, t.mel([0, 1, 3], 0, -5)), -19, -.25, .5), (sf(b, 42, t.mel([0, 2, 3], 0, -5)), -20, .2, .45), (sf(b, 52, t.pads([1, 2, 3], -12, 75)), -22, 0, .7),
        (sf(b, 57, t.mel([2], 0, -5)), -20, 0, .45), (sf(b, 49, t.pads([1, 2, 3], 0, 58)), -25, 0, .5), (sf(b, 15, t.run(.5, [None, 4, None, 5, None, 3, None, 4], [1, 2, 3], 0, 60)), -27, -.45, .4), (wind(b, 350, 8), -33, 0, .2)]

MISSIONS = ["followed", "runner", "rooflines", "cold", "pressure", "line", "game", "named"]
BOSSES = ["ivy", "dax", "tinman", "vesna", "king", "keeper", "malo", "vale", "marshal", "greenwing", "thorn", "warden", "doukas"]
LANDS = ["green", "desert", "fire", "ice", "glass", "airless"]
CITIES = ["river", "crater", "dome", "spire", "fort", "island", "isles", "moon"]
CALLS = ["boss", "offer", "done", "lost"]
LEVELS = {"%s_%s" % (m, k): v for m in MISSIONS for k, v in (("calm", -22), ("war", -18), ("peak", -19.5))}
LEVELS.update({"named_" + k: -21 for k in BOSSES} | {"land_" + k: -22 for k in LANDS} | {"city_" + k: -21 for k in CITIES})
LEVELS.update({"house_0": -23, "house_1": -21, "named_war": -18.5, "named_peak": -20.5, "followed_war": -20, "followed_peak": -19, "line_calm": -23, "line_peak": -19, "rooflines_war": -20, "game_calm": -24, "cold_calm": -30, "cold_war": -25, "cold_peak": -20, "land_glass": -23, "land_ice": -23, "land_airless": -24})
WIDE = ["line_calm", "game_calm", "cold_calm", "cold_war"]       # keep their quiet and loud, like the lands

def loop(name):
    E.rng = np.random.default_rng(sum(map(ord, name)))
    a, z = name.split("_")
    t = E.Theme(z if a in ("land", "city") else a)
    b = E.Buf(t.beat, t.n)
    return mix(b, parts(name, t, b), LEVELS[name], True, .2 if name in WIDE or a == "land" else .35)

def call(name):
    """The short ones. The boss's is the head of the bosses' tune."""
    E.rng = np.random.default_rng(sum(map(ord, "sting" + name)))
    N = E.note
    if name == "boss":
        b = E.Buf(.5, int(SR * 5.5), 0.0)
        mel = [(q, d, N(k), 120) for k, d, q in (("F4", 1, 0), ("F4", .5, 1.5), ("Ab4", 1, 2), ("C5", 1, 3), ("B4", .5, 4), ("C5", 5, 4.5))]
        ch = [(4.5, 5, k, 112) for k in triad("Fm") + [41, 29]]
        ps = [(sf(b, 57, E.up(mel, -12)), -17, .2, .4), (sf(b, 60, mel), -18, -.25, .5), (sf(b, 58, ch), -19, 0, .4), (sf(b, 52, E.up(ch[:3], 12)), -20, 0, .7), (drum(b, [(0, .8), (4.5, 1)], boom()), -16, 0, .3), (sf(b, 116, [(k * .5, .5, 43, 90 + 3 * k) for k in range(9)]), -19, 0, .4), (sf(b, 48, [(4.5, 4, 49, 112)], 128), -25, 0, .6)]
        return mix(b, ps, -16, False)
    if name == "offer":             # a question, left hanging
        b = E.Buf(.6, int(SR * 3.5), 0.0)
        ch = [(0, 4.5, k, 70) for k in triad("Dm") + [38]]
        return mix(b, [(sf(b, 11, [(0, 1, 74, 72), (.5, 1, 77, 76), (1, 4, 76, 80)]), -19, .2, .8), (sf(b, 44, ch), -23, -.2, .6), (syn(b, ch, a=.3, r=.6, fc=700), -22, 0, .4), (sf(b, 45, [(0, 1, 50, 80), (1, 1, 45, 84)]), -21, -.1, .5)], -21, False)
    if name == "done":
        b = E.Buf(.5, int(SR * 4.5), 0.0)
        mel = [(0, .5, 67, 98), (.5, .5, 72, 102), (1, 1, 74, 105), (2, 5, 76, 112)]
        ch = [(0, 2, k, 80) for k in triad("F") + [41]] + [(2, 5, k, 96) for k in triad("C") + [36, 48]]
        return mix(b, [(sf(b, 60, mel), -18, -.25, .5), (sf(b, 56, mel), -21, .3, .5), (sf(b, 48, E.up(ch, 12)), -20, 0, .5), (sf(b, 61, ch), -22, 0, .4), (sf(b, 46, [(2 + k * .125, 2, m, 78) for k, m in enumerate((60, 64, 67, 72, 76, 79, 84))]), -24, .3, .6), (sf(b, 47, [(2, 2, 36, 100)]), -21, 0, .5), (syn(b, ch, a=.05, r=.6, voices=7, det=.01, fc=1900), -23, 0, .4)], -18, False)
    b = E.Buf(.6, int(SR * 4.5), 0.0)       # lost
    mel = [(0, 1, 72, 90), (1, 1, 68, 86), (2, 5, 65, 80)]
    ch = [(0, 2, k, 72) for k in triad("Db") + [37]] + [(2, 5, k, 74) for k in triad("Fm") + [41, 29]]
    return mix(b, [(sf(b, 60, mel), -19, -.2, .8), (sf(b, 42, E.up(mel, -12)), -19, .15, .6), (sf(b, 48, ch), -21, 0, .6), (sf(b, 47, [(2, 3, 41, 80)]), -21, 0, .6), (syn(b, ch, a=.4, r=.8, fc=500), -23, 0, .4)], -20, False)

def game(name):
    y = call(name[6:]) if name.startswith("sting_") else loop(name)
    if name.startswith("sting_"):
        y = y * np.clip((len(y) - np.arange(len(y))) / (SR * .8), 0, 1)[:, None]
    E.write(name, y, 0)
    return "%-16s %.3f s  peak %.2f" % (name, len(y) / SR, abs(y).max())

def sample(job):
    name, out = job
    y = call(name[6:]) if name.startswith("sting_") else loop(name)
    p = int(PAD * SR)
    x = np.concatenate([y[-p:], y, y[:p * 3]])
    with tempfile.TemporaryDirectory() as d:
        with wave.open(d + "/x.wav", "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", d + "/x.wav", "-map_metadata", "-1", "-b:a", "128k", os.path.join(out, name + ".mp3")], check=True)
    return "%-14s %.3f s  peak %.2f" % (name, len(y) / SR, abs(y).max())

if __name__ == "__main__":
    a = sys.argv[1:]
    if "--check" in a:
        E.THEMES.clear()
        E.check()
        raise SystemExit
    out = ""
    if "--samples" in a:
        a.remove("--samples")
        out = a.pop(0)
        os.makedirs(out, exist_ok=True)
    names = [k for k in list(LEVELS) + ["sting_" + c for c in CALLS] if not a or k in a]
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        for r in (pool.imap(sample, [(k, out) for k in names]) if out else pool.imap(game, names)):
            print(r, flush=True)
