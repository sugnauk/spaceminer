#!/usr/bin/env python3
"""Music for missions, planets and cities, played by score_epic.py's orchestra.

Samples only so far: Angus hears these before the full set goes in the game.

  <mission>_calm / _war / _peak   three loops locked together, like the clans'
  named_<boss>                    the boss's own instrument, over all three
  land_<kind>, city_<shape>       one calm loop each

  python3 tools/score_places.py OUT_DIR [names]   mp3s, each with a little of
                                                  its own loop at both ends (PAD)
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
    return [(drum(b, t.every([(0, 100), (2, 85), (3.5, 45)]), clank()), -26, .35, .7), (sf(b, 116, t.hits([(0, 41, 100), (2, 41, 85), (3, 45, 60)])), -18, 0, .5), (drum(b, t.every([(0, 100)]), boom()[:int(SR * 1.2)] * np.exp(-T(1.2) / .4)), -23, 0, .4),     # city_crater
        (syn(b, t.run(.5, [0, None, 0, 0, 1, None, 0, None], None, 0, 88), a=.005, d=.2, s=.5, r=.07, det=.013, voices=7, fc=650), -19, 0, .1), (sf(b, 60, t.mel([0, 1, 3], 0, -5)), -19, -.25, .5), (sf(b, 42, t.mel([0, 2, 3], 0, -5)), -20, .2, .45), (sf(b, 52, t.pads([1, 2, 3], -12, 75)), -22, 0, .7),
        (sf(b, 57, t.mel([2], 0, -5)), -20, 0, .45), (sf(b, 49, t.pads([1, 2, 3], 0, 58)), -25, 0, .5), (sf(b, 15, t.run(.5, [None, 4, None, 5, None, 3, None, 4], [1, 2, 3], 0, 60)), -27, -.45, .4), (wind(b, 350, 8), -33, 0, .2)]

LEVELS = {"followed_calm": -22, "followed_war": -20, "followed_peak": -19, "line_calm": -23, "line_war": -18, "line_peak": -19, "named_calm": -22, "named_war": -18, "named_peak": -19.5,
    "named_ivy": -20, "named_tinman": -20, "named_king": -20, "land_green": -22, "land_glass": -23, "city_river": -21, "city_crater": -21}

def loop(name):
    E.rng = np.random.default_rng(sum(map(ord, name)))
    a, z = name.split("_")
    t = E.Theme(z if a in ("land", "city") else a)
    b = E.Buf(t.beat, t.n)
    return mix(b, parts(name, t, b), LEVELS[name], True, .2 if name in ("line_calm", "land_green", "land_glass") else .35)

def sample(job):
    name, out = job
    y = loop(name)
    p = int(PAD * SR)
    x = np.concatenate([y[-p:], y, y[:p * 3]])
    with tempfile.TemporaryDirectory() as d:
        with wave.open(d + "/x.wav", "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", d + "/x.wav", "-map_metadata", "-1", "-b:a", "128k", os.path.join(out, name + ".mp3")], check=True)
    np.save(os.path.join(out, name + ".npy"), y.astype(np.float32))
    return "%-14s %.3f s  peak %.2f" % (name, len(y) / SR, abs(y).max())

if __name__ == "__main__":
    a = sys.argv[1:]
    if "--check" in a:
        E.THEMES.clear()
        E.check()
        raise SystemExit
    out = a[0]
    os.makedirs(out, exist_ok=True)
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        for r in pool.imap(sample, [(k, out) for k in LEVELS if not a[1:] or k in a[1:]]):
            print(r, flush=True)
