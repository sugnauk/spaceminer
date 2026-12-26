"""Moving parts of ships: drills, claws, dishes, turning rings, missiles on
their rails, mining laser heads. The game moves and draws them
(godot/src/art/ship_parts.gd); this script makes the models and fits them.

A hull says what moves on it in a WORKS table: the ones already in the game
are below, and any other fine_*.py may hold its own (it is collected here), so
a new ship needs no game code:

  WORKS = {"vx_ship_cutter": [{part}, {part}, ...]}

Lengths are game px from the middle of the hull, y down the picture (as in the
manifests' anchors), z up from its foot. A part:

  cut      take the part out of the hull itself, voxel for voxel: any of
           x, y, z: [from, to]; cyl: [axis, u, v, r0, r1] (u, v: the centre
           across that axis, in x, y, z order); skin: only the top n px of
           each column. The full hull keeps its parts baked in (shops, maps);
           <hull>_bare is the same hull without them, for where they are drawn
  model    or a model of its own: vx_wk_* here or in the hull's script.
           "@mine" is the head of the fitted mining tool
  drop     true: only take the cut away (a head goes in its place)
  dig      px to sink the hull under the cut; "strip" lays lamps of that material across the floor
  at       what it turns about, [x, y, z]; z left out: on top of the hull there
  move     spin (rate rad/s), turn (sweep rad, and amp, wave: rad and rad/s of
           a swing on top), slide (out [x, y, z], amp, wave), aim (arc rad),
           fill (shows along its x as far as the drive), still
  axis     x, y or z (z when left out)
  drive    what moves it, 0 to 1; a list adds up: idle, thrust, boost, brake,
           steer (-1 to 1), fire, charge, missile, mine, salvage, tractor,
           scan, heat, launch, recoil (a gun thrown back by its shot)
  mouth    where the ship's own mining beams leave this part, from its pivot: a
           laser built into the hull, with no "@mine" head
  round    this part is missile n of the rack: gone once fired
  drone    drone n of its cradles: gone while it is out
  slots    a model at each of these places, taking the next round each
  pair     true: and the mirrored one at -y, turning the other way
  same     true: ... turning the same way
  name, of a part to hang others on, and the one this hangs on
  side     beside the hull: sorted by its own ground y. under: before the hull
  ground   px height under which nothing of it shows
  scale    of a model

Run after a hull is rebuilt (after hull_fittings.py --mounts):
  python3 art/voxel/pipeline/ship_parts.py [--models] [hulls...]
"""
import copy
import glob
import importlib
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import voxlib as V  # noqa: E402
from fine_kit import Hull  # noqa: E402

F = 0.5
PX = V.VOXEL
MAX_PAIR_KEYS = ("cut", "at", "out", "slots")

# ------------------------------------------------------------------ models


def ringed(m, x0, x1, r, n, thick, mat, z, w=0.42):
    """Lugs round an axis along x, so a turning collar is seen to turn."""
    ang = np.arctan2(m.Z - z, m.Y)
    rr = np.hypot(m.Y, m.Z - z)
    m.fill((m.X >= x0) & (m.X <= x1) & (rr <= r + thick) & (rr > r - 0.6) & (np.mod(ang / (2 * np.pi) * n, 1.0) < w), mat)


# style: barrel length, radius, body, trim, lens glow, colour of the collar
HEADS = {
    "lens": (9, 1.5, "white2", "orange", "engine_hot"), "coil": (10, 1.7, "steel2", "orange2", "engine_hot"),
    "lance": (13, 1.1, "white2", "gunmetal", "umbra_seam"), "nozzle": (7, 2.2, "gunmetal2", "orange", "laser"),
    "tri": (9, 1.6, "steel2", "cyan", "engine"), "prism": (10, 1.4, "white2", "umbra_violet", "umbra_seam"),
    "array": (7, 2.4, "steel2", "hazard", "laser"), "grav": (8, 1.8, "umbra_black", "umbra_violet", "umbra_seam"),
    "mortar": (7, 2.4, "gunmetal", "hazard", "laser"),
}
ZH = 4.2            # height of a head's barrel over its foot


def mount():
    """The fork a mining head swings in: a toothed ring and two cheeks."""
    m = Hull(14, 14, 9, F)
    r, a = np.hypot(m.X, m.Y), np.arctan2(m.Y, m.X)
    m.fill((r <= 4.4) & (m.Z < 1), "gunmetal2")
    m.fill((r <= 4.4) & (r > 3.6) & (m.Z < 1.5) & (np.mod(np.floor(a * 4.4 / 0.9), 2) == 0), "steel2")
    m.fill((r <= 3.4) & (m.Z < 2), "gunmetal")
    m.fill((np.abs(m.AY - 3.0) < 0.55) & (np.abs(m.X) < 1.9 - np.maximum(m.Z - 3.4, 0) * 0.5) & (m.Z > 1) & (m.Z < 5.6), "steel")
    m.fill((np.abs(m.AY - 3.5) < 0.6) & (np.hypot(m.X, m.Z - ZH) < 1.0), "orange")
    return m


def head(style):
    """A mining laser: breech with cooling fins and a cable, stepped barrel,
    lit lens. Its collar is a part of its own (collar)."""
    ln, r, body, trim, glow = HEADS[style]
    m = Hull(ln * 2 + 6, 12, 10, F)
    rr = np.hypot(m.Y, m.Z - ZH)
    m.fill((m.X > -5) & (m.X < 1.6) & (np.maximum(m.AY, np.abs(m.Z - ZH)) < 2.3) & (rr < 2.9), body)
    m.fill((m.X > -4.2) & (m.X < -1.2) & (rr < 3.3) & (np.mod(np.floor(m.X / 0.5), 2) == 0), "gunmetal2")
    m.fill((np.abs(m.X - 1.2) < 0.4) & (rr < 3.0), trim)
    m.fill((m.X < -5) & (m.X > -6) & (rr < 1.5), "gunmetal")
    m.ink((np.abs(m.x2 + 2.8) < 1) & (m.a2 < 0.6), trim)
    if style == "tri":
        for q in range(3):
            a = q * 2 * np.pi / 3 + np.pi / 2
            m.fill((m.X > 1) & (m.X < ln) & (np.hypot(m.Y - 1.1 * np.cos(a), m.Z - ZH - 1.1 * np.sin(a)) < 0.72), "gunmetal")
            m.fill((m.X >= ln - 0.6) & (m.X < ln) & (np.hypot(m.Y - 1.1 * np.cos(a), m.Z - ZH - 1.1 * np.sin(a)) < 0.6), glow)
    elif style == "array":
        m.fill((m.X > 1) & (m.X < ln) & (m.AY < 3.6) & (np.abs(m.Z - ZH) < 1.2), "gunmetal")
        for y in (-2.8, -1.4, 0, 1.4, 2.8):
            m.fill((m.X >= ln - 1) & (m.X < ln + 0.4) & (np.hypot(m.Y - y, m.Z - ZH) < 0.65), glow)
    else:
        m.fill((m.X > 1) & (m.X < ln) & (rr < r * 0.8), "gunmetal")
        m.fill((m.X > ln * 0.72) & (m.X < ln) & (rr < r), "steel")
        if style in ("nozzle", "mortar"):
            m.fill((m.X > ln - 2.4) & (m.X < ln) & (rr < r + (m.X - ln + 2.4) * 0.35), "steel2")
        if style in ("prism", "grav"):
            for s in (1, -1):
                m.tube((ln - 2, s * r, ZH), (ln + 1.6, s * r * 0.8, ZH), 0.5, trim, yside=False)
        m.fill((m.X >= ln - 0.8) & (m.X < ln + 0.1) & (rr < r * 0.62), glow)
    m.anchor("tip", ln + 0.5, 0)
    return m


def collar(style):
    """The focusing collar round a head's barrel: it spins up with the beam."""
    ln, r, body, trim, glow = HEADS[style]
    R = (3.7 if style == "array" else r) + 0.9
    n = int(R * 2 + 6)
    m = Hull(8, n, n, F)
    z = m.sz * F / 2.0
    rr = np.hypot(m.Y, m.Z - z)
    m.fill((np.abs(m.X) < 1.6) & (rr <= R) & (rr > R - 1.0), "gunmetal2")
    ringed(m, -1.6, -0.6, R, 6, 0.7, trim, z)
    ringed(m, 0.6, 1.6, R, 6, 0.7, "steel", z)
    ringed(m, -0.4, 0.4, R, 3, 1.1, glow, z, 0.3)
    return m


def missile():
    """A ship missile, nose along x: seeker, bands, four tail fins, nozzle."""
    m = Hull(20, 9, 7, F)
    z = 3.0
    rr = np.hypot(m.Y, m.Z - z)
    m.fill((m.X > -7) & (m.X < 4.6) & (rr < 1.3), "white")
    nose = 1.3 * np.sqrt(np.clip(1 - (m.X - 4.6) / 3.6, 0, 1))
    m.fill((m.X >= 4.6) & (m.X < 8.2) & (rr < nose + 0.1), "war_red")
    m.fill((m.X > 7.4) & (m.X < 8.6) & (rr < 0.5), "steel")
    m.fill((np.abs(m.X - 3.6) < 0.5) & (rr < 1.35), "gunmetal")
    m.fill((np.abs(m.X + 2) < 0.75) & (rr < 1.35), "hazard")
    m.fill((m.X > -8) & (m.X <= -7) & (rr < 1.0), "gunmetal2")
    fin = np.clip((-3.4 - m.X) * 0.8, 0, 2.6)
    for w, u in ((m.AY, m.Z - z), (np.abs(m.Z - z), m.Y)):
        m.fill((m.X > -7) & (m.X < -3.4) & (w < 1.2 + fin) & (np.abs(u) < 0.35), "steel2")
    return m


def rail():
    """The launch rail a missile sits on."""
    m = Hull(18, 5, 3, F)
    m.fill((np.abs(m.X) < 7) & (m.AY < 1.1) & (m.Z < 1.0), "gunmetal2")
    m.fill((np.abs(m.X) < 7.5) & (m.AY < 0.5) & (m.Z < 1.6), "steel")
    for x in (-5, 0, 5):
        m.fill((np.abs(m.X - x) < 0.8) & (m.AY < 1.7) & (m.Z < 1.5), "gunmetal")
    m.fill((np.abs(m.X + 7) < 0.4) & (m.AY < 0.6) & (m.Z < 2.0), "lamp_red")
    return m


# the great pieces: one big moving thing a ship

def wheel():
    """The Dreadminer's digging wheel, axis y: rim, spokes, ten toothed buckets, lit hub."""
    R = 12.6
    m = Hull(36, 12, 36, F)
    z = m.sz * F / 2
    r, a = np.hypot(m.X, m.Z - z), np.arctan2(m.Z - z, m.X)
    ay = m.AY
    m.fill((r < R - 1.6) & (r > R - 3.6) & (ay < 2.8), "opt_yellow2")
    m.fill((r < R - 2.6) & (r > R - 3.8) & (ay < 3.4), "gunmetal")
    s = np.mod(a / (2 * np.pi) * 5, 1)
    m.fill((r < R - 3) & (np.abs(s - .5) * r * 1.256 < 1.0) & (ay < 2.2) & (ay > .7), "steel2")
    m.fill((r < 4) & (ay < 3.8), "gunmetal2")
    m.fill((r < 2.8) & (ay < 4.6), "opt_yellow")
    m.fill((r < 1.3) & (ay < 5.2), "orange")
    d = np.mod(a / (2 * np.pi) * 10, 1) * r * .628
    m.fill((r >= R - 2) & (r < R + 1.3) & (d > .5) & (d < 5.0) & (ay < 4.2), "gunmetal")
    m.fill((r >= R - .8) & (r < R + 1.7) & (d > 1.3) & (d < 4.2) & (ay < 3.4), "opt_iron")
    m.fill((r >= R - .4) & (r < R + 2.6) & (d > 3.9) & (d < 5.6) & (ay < 4.6), "steel")
    m.fill((r >= R + 2.1) & (r < R + 3.8) & (d > 4.1) & (d < 5.4) & (np.mod(ay, 2.2) < 1.3) & (ay < 4.6), "white2")
    m.fill((r >= R + .1) & (r < R + 1.5) & (d > 1.6) & (d < 3.8) & (ay < 2.8), "rock4")
    return m


def forks():
    """The two arms that carry it."""
    m = Hull(36, 20, 12, F)
    z = 6.0
    m.fill((np.abs(m.X) < 16) & (np.abs(m.AY - 7.2) < 1.3) & (np.abs(m.Z - z) < 3.0 - np.maximum(m.X, 0) * .08), "opt_yellow")
    m.fill((np.abs(m.X) < 16) & (np.abs(m.AY - 7.2) < 1.6) & (np.abs(m.Z - z) < .9), "opt_iron")
    m.fill((np.hypot(m.X - 13, m.Z - z) < 3.4) & (np.abs(m.AY - 7.0) < 2.0), "gunmetal2")
    m.fill((np.hypot(m.X - 13, m.Z - z) < 1.7) & (np.abs(m.AY - 7.0) < 2.5), "orange")
    return m


def launcher():
    """The Monarch's launcher, axis z: six open chambers with a drone in each."""
    R = 21
    m = Hull(48, 48, 13, F)
    r, a = np.hypot(m.X, m.Y), np.arctan2(m.Y, m.X)
    m.fill((r < R) & (m.Z < 8.5), "corv_navy")
    m.fill((r < R + .8) & (r > R - 1.4) & (m.Z < 9.4) , "corv_gold")
    m.fill((r < R + .9) & (m.Z > 3) & (m.Z < 4), "cyan")
    for k in range(6):
        t = k * np.pi / 3
        x, y = m.X * np.cos(t) + m.Y * np.sin(t), -m.X * np.sin(t) + m.Y * np.cos(t)
        ch = (x > 7) & (x < R + 2) & (np.abs(y) < 3.9)
        m.g[ch & (m.Z > 3)] = 0
        m.fill(ch & (m.Z > 2) & (m.Z < 3), "gunmetal2")
        m.fill(ch & (m.Z > 2) & (m.Z < 3.6) & (np.abs(np.abs(y) - 2.6) < .5), "neon_cyan")
        m.fill((x > 6) & (x < R + .4) & (np.abs(np.abs(y) - 4.4) < .7) & (m.Z < 10), "corv_gold2")
        body = np.hypot((x - 13.5) / 5.4, y / 1.8)
        m.fill((np.hypot(body, (m.Z - 6.4) / 2.4) < 1), "white")
        m.fill((np.abs(x - 12) < 1.3) & (np.abs(y) < 3.4) & (np.abs(m.Z - 6.4) < .7), "corv_gold")
        m.fill((x > 16) & (x < 18.4) & (np.hypot(y, m.Z - 7) < 1.2), "cyan")
        m.fill((x > 7.2) & (x < 8.6) & (np.hypot(y, m.Z - 6.4) < 1.2), "engine_hot")
    m.fill((r < 6.6) & (m.Z < 11), "corv_navy2"); m.fill((r < 6.6) & (r > 5.4) & (m.Z < 11.6), "corv_gold"); m.fill((r < 3) & (m.Z < 12.4), "gunmetal"); m.fill((r < 1.6) & (m.Z < 13), "lamp_red")
    return m


def deck_ring():
    m = Hull(52, 52, 4, F)
    r = np.hypot(m.X, m.Y); a = np.arctan2(m.Y, m.X)
    m.fill((r < 24) & (m.Z < 2), "gunmetal2"); m.fill((r < 24) & (r > 22) & (m.Z < 3), "steel2")
    m.fill((r < 24) & (r > 22.6) & (m.Z < 3.4) & (np.mod(np.floor(a * 24 / 2), 2) == 0), "hazard")
    return m


def big_gun():
    """The Paragon's broadside: a long barrel out of a ribbed sleeve, +x."""
    m = Hull(38, 10, 9, F)
    z = 4.5
    r = np.hypot(m.Y, m.Z - z)
    m.fill((m.X > -18) & (m.X < 15) & (r < 1.9), "gunmetal")
    m.fill((m.X > -18) & (m.X < -4) & (r < 3.0), "steel2")
    m.fill((m.X > -18) & (m.X < -4) & (r < 3.4) & (np.mod(np.floor(m.X / 1.0), 3) == 0), "gunmetal2")
    m.fill((m.X > -4) & (m.X < -2.6) & (r < 3.6), "war_red")
    m.fill((m.X > 4) & (m.X < 5.2) & (r < 2.4), "steel2")
    m.fill((m.X > 12) & (m.X < 18) & (r < 3.0), "gunmetal2")
    m.fill((m.X > 13) & (m.X < 17) & (r < 3.4) & (np.mod(np.floor((m.X - 13) / .75), 2) == 0), "steel")
    m.fill((m.X > 15) & (r < 1.4), "dark")
    return m


def gantry():
    """The Leviathan's crane: legs on the ribs' rails, a truss across."""
    m = Hull(16, 60, 16, F)
    ax = np.abs(m.X)
    m.fill((np.abs(m.AY - 26) < 1.4) & (np.abs(ax - 4.4) < 1.2) & (m.Z > 1) & (m.Z < 12), "opt_yellow")
    m.fill((np.abs(m.AY - 26) < 1.9) & (ax < 7) & (m.Z > 1) & (m.Z < 3), "gunmetal2")
    m.fill((np.abs(m.AY - 26) < 1.0) & (np.hypot(ax - 4.6, m.Z - 1.2) < 1.3), "steel")
    m.fill((np.abs(m.AY - 26) < .8) & (ax < 4.4) & (np.abs(m.Z - 7 - m.X) < .9) & (m.Z > 3) & (m.Z < 11), "opt_yellow2")
    beam = (m.AY < 28) & (np.abs(ax - 4.4) < 1.2) & (m.Z > 11) & (m.Z < 14)
    m.fill(beam, "opt_yellow")
    m.fill(beam & (m.Z > 13.4), "opt_yellow2")
    m.fill(beam & (m.Z > 12) & (m.Z < 13) & (np.mod(np.floor(m.Y / 1.5), 3) == 0), "hazard_k")
    m.fill((m.AY < 28) & (m.AY > 26) & (ax < 4.4) & (m.Z > 11.4) & (m.Z < 13.6), "opt_yellow2")
    m.fill((np.hypot(m.AY - 27, m.X) < 1.0) & (m.Z > 13) & (m.Z < 15), "lamp_amber")
    return m


def hoist():
    """Its trolley, with a container on the cables."""
    m = Hull(24, 12, 10, F)
    ax = np.abs(m.X)
    m.fill((ax < 5.8) & (m.AY < 4) & (m.Z > 6.6) & (m.Z < 9), "opt_iron")
    m.fill((ax < 6.2) & (m.AY < 4.4) & (m.Z > 7.8) & (m.Z < 8.6), "opt_yellow")
    m.fill((ax < 1.4) & (m.AY < 1.4) & (m.Z > 8.8) & (m.Z < 9.6), "lamp_red")
    m.fill((np.abs(ax - 4) < .5) & (np.abs(m.AY - 2.4) < .5) & (m.Z > 5) & (m.Z < 7), "steel2")
    box = (ax < 10) & (m.AY < 4.6) & (m.Z < 5.4)
    m.fill(box, "blue2")
    m.fill(box & (np.mod(np.floor(m.X / .5), 4) == 0) & ((m.AY > 4) | (m.Z > 4.8)), "gunmetal")
    m.fill(box & (ax > 9.2), "steel2")
    m.fill((ax < 2.4) & (m.AY < 2) & (m.Z > 4.8) & (m.Z < 5.8), "white2")
    return m


def track():
    """A rail for it along the tops of the ribs."""
    m = Hull(84, 6, 3, F)
    m.fill((np.abs(m.X) < 40.5) & (m.AY < 1.6) & (m.Z < 1), "gunmetal2")
    m.fill((np.abs(m.X) < 40.5) & (m.AY < .8) & (m.Z < 2), "steel")
    m.fill((np.abs(m.X) > 39.5) & (np.abs(m.X) < 41) & (m.AY < 2) & (m.Z < 3), "hazard")
    return m


MODELS = {"vx_wk_mount": mount, "vx_wk_missile": missile, "vx_wk_rail": rail, "vx_wk_wheel": wheel, "vx_wk_forks": forks, "vx_wk_launcher": launcher,
          "vx_wk_deck_ring": deck_ring, "vx_wk_big_gun": big_gun, "vx_wk_gantry": gantry, "vx_wk_hoist": hoist, "vx_wk_track": track}
for _s in HEADS:
    MODELS["vx_wk_head_" + _s] = (lambda s: lambda: head(s))(_s)
    MODELS["vx_wk_collar_" + _s] = (lambda s: lambda: collar(s))(_s)

# ------------------------------------------------------------------- hulls


def laser(x, y, z=None, k=1.0, arc=0.9, **kw):
    """A mining laser on its fork: the fork, the head that aims, its collar."""
    h = {"at": [x, y] + ([z] if z is not None else []), "scale": k}
    if y:
        h["pair"] = True
    return [dict(h, model="vx_wk_mount", foot=True, **kw), dict(h, model="@mine", foot=True, move="aim", arc=arc, drive="mine", name="head", **kw)]


def piece(model, x, y, z, **kw):
    """One of the great pieces by its middle, also stamped into the whole hull
    for wherever that is drawn in one piece (so rebuild the hull before running
    this on it again). A `drop` cut before it clears its place."""
    return dict({"model": model, "at": [x, y, z], "bake": True}, **kw)


def rounds(places, k=1.0):
    """Missiles on their rails, in the order they are fired from last to first."""
    return [{"model": "vx_wk_rail", "slots": places, "scale": k, "foot": True, "fixed": True},
            {"model": "vx_wk_missile", "slots": places, "scale": k, "foot": True, "up": 2.0 * k, "round": 0}]


def dish(x, y, r, z, slow=0.35, fast=5.0, **kw):
    return [dict({"cut": {"cyl": ["z", x, y, 0, r], "z": [z, 99]}, "at": [x, y, z], "move": "spin", "rate": fast, "slow": slow, "drive": "scan"}, **kw)]


def drill(x0, y, z, r, **kw):
    return dict({"cut": {"x": [x0, 200], "cyl": ["x", y, z, 0, r]}, "at": [x0, y, z], "move": "spin", "axis": "x", "rate": 15.0,
                 "drive": "mine", "pair": True, "side": True}, **kw)


def canard(x0, x1, y0, y1, at, sweep=0.55):
    return dict(cut={"x": [x0, x1], "y": [y0, y1]}, at=at, move="turn", axis="y", sweep=sweep, drive="steer", pair=True, anti=True, side=True)


WORKS = {
    # ---- miners
    "vx_ship_skiff": [{"cut": {"x": [34.4, 60], "y": [-3.4, 3.4], "z": [9, 15]}, "drop": True}] + laser(33, 0, 9, 1.05, side=True),
    "vx_ship_prospector": [{"cut": {"x": [52, 80], "y": [-3.4, 3.4], "z": [11, 20]}, "drop": True},
                           {"cut": {"x": [-50, 6], "y": [-21, -8], "z": [27, 99]}, "at": [-43, -14, 27], "move": "turn", "sweep": -0.5,
                            "amp": 0.35, "wave": 2.2, "drive": "tractor"}] + laser(51, 0, 11, 1.25, side=True),
    "vx_ship_cutter": [drill(57.5, 22.5, 10, 11)],
    "vx_ship_wraith": [{"cut": {"x": [55, 120], "y": [8, 24]}, "at": [55, 15, 9], "move": "turn", "sweep": 0.2, "amp": 0.02, "wave": 21.0,
                        "drive": "mine", "pair": True, "side": True},
                       {"cut": {"x": [58, 80], "y": [-3, 3]}, "drop": True}] + laser(55, 0, 6, 1.15, side=True),
    "vx_ship_dreadminer": [drill(84.5, 23.6, 10, 12), {"cut": {"any": [{"x": [50, 72], "y": [-14, 14], "z": [14, 99]}, {"x": [72, 120], "y": [-11.4, 11.4]}]}, "drop": True},
                           piece("vx_wk_forks", 58, 0, 25), piece("vx_wk_wheel", 78, 0, 25, move="spin", axis="y", rate=5.0, drive="mine")],
    "vx_ship_forge": [{"cut": {"x": [61, 100], "y": [-9, 9]}, "at": [61, 0, 14], "move": "spin", "axis": "x", "rate": 11.0, "drive": "mine", "side": True},
                      {"cut": {"x": [52, 80], "y": [14, 24]}, "drop": True, "pair": True},
                      {"cut": {"x": [-56, -19], "y": [26, 60]}, "at": [-37, 26, 14], "move": "turn", "axis": "x", "sweep": 0.6, "drive": "heat", "pair": True, "side": True},
                      {"cut": {"x": [-12, 16.5], "y": [26, 60]}, "at": [2, 26, 14], "move": "turn", "axis": "x", "sweep": 0.6, "drive": "heat", "pair": True, "side": True},
                      {"cut": {"cyl": ["z", -13, 0, 0, 9.5], "skin": 4}, "at": [-13, 0], "move": "spin", "rate": 7.0, "slow": 0.5, "drive": "mine"}]
                     + laser(47, 18, None, 1.55),
    "vx_ship_bastion": [drill(73, 16, 10, 11), {"cut": {"x": [76.5, 95], "y": [2, 8], "z": [18, 40]}, "drop": True, "pair": True}],
    "vx_ship_worldbreaker": [{"cut": {"x": [71, 118], "y": [-59, 59], "cyl": ["y", 92, 20, 0, 21]}, "at": [92, 0, 20], "move": "spin", "axis": "y", "rate": 6.0,
                              "drive": "mine", "side": True}],
    # ---- salvagers
    "vx_ship_scrapjaw": [{"cut": {"x": [21, 47], "y": [23.5, 60], "z": [11, 60]}, "at": [13, 31, 20], "move": "turn", "sweep": -0.16, "amp": 0.14, "wave": 1.9,
                          "drive": ["salvage", "tractor"], "pair": True, "side": True, "name": "arm"},
                         {"cut": {"x": [47, 67.5], "y": [20, 60], "z": [11, 60]}, "at": [41, 40, 20], "move": "turn", "sweep": 0.3, "amp": 0.2, "wave": 1.9,
                          "drive": ["salvage", "tractor"], "pair": True, "side": True, "name": "fore", "of": "arm"},
                         {"cut": {"x": [67.5, 99], "y": [15, 60], "z": [18, 60]}, "at": [68, 30, 18], "move": "turn", "axis": "y", "sweep": 0.3, "amp": 0.3,
                          "wave": 5.0, "drive": ["salvage", "tractor"], "pair": True, "side": True, "of": "fore"},
                         {"cut": {"x": [67.5, 99], "y": [15, 60], "z": [0, 18]}, "at": [68, 30, 18], "move": "turn", "axis": "y", "sweep": -0.3, "amp": -0.3,
                          "wave": 5.0, "drive": ["salvage", "tractor"], "pair": True, "side": True, "of": "fore"}],
    "vx_ship_barnacle": [{"cut": {"x": [24.5, 46], "y": [24.5, 60]}, "at": [20, 26, 19], "move": "turn", "sweep": -0.2, "amp": 0.16, "wave": 1.8,
                          "drive": ["salvage", "tractor"], "pair": True, "side": True, "name": "arm"},
                         {"cut": {"x": [46, 55.5], "y": [15, 60]}, "at": [40, 38, 18], "move": "turn", "sweep": 0.3, "amp": 0.22, "wave": 1.8,
                          "drive": ["salvage", "tractor"], "pair": True, "side": True, "name": "fore", "of": "arm"},
                         {"cut": {"x": [55.5, 80], "y": [15, 60]}, "at": [55.5, 28, 16], "move": "turn", "sweep": 0.2, "amp": 0.45, "wave": 5.4,
                          "drive": ["salvage", "tractor"], "pair": True, "side": True, "of": "fore"}],
    # ---- haulers
    "vx_ship_lodestar": [{"cut": {"x": [14.5, 110], "cyl": ["z", 52, 0, 9.5, 54], "not": {"x": [-10, 24], "y": [24, 60]}}, "heal": True, "at": [52, 0, 0], "move": "spin",
                          "rate": 2.6, "slow": 0.12, "drive": "tractor", "under": True}],
    "vx_ship_leviathan": [{"cut": {"x": [-60, 80], "y": [-46, 46], "z": [46.2, 99], "not": {"x": [-120, -46], "y": [-60, 60]}}, "drop": True},
                          piece("vx_wk_track", 13.5, 39, 39.5, pair=True),
                          piece("vx_wk_gantry", 27, 0, 49.5, move="slide", out=[-16, 0, 0], amp=[32, 0, 0], wave=0.7, drive="tractor", name="crane"),
                          piece("vx_wk_hoist", 27, 0, 53.8, move="slide", out=[0, 0, 0], amp=[0, 20, 0], wave=1.1, drive="tractor", of="crane")],
    "vx_ship_stevedore": [{"cut": {"x": [61, 120], "y": [14, 70], "z": [0, 18.5]}, "at": [61, 36, 14], "move": "turn", "sweep": -0.12, "amp": -0.12, "wave": 2.4,
                           "drive": "tractor", "pair": True, "side": True}],
    "vx_ship_mule": [{"cut": {"cyl": ["z", x, 0, 0, 8], "skin": 2.2}, "at": [x, 0], "move": "spin", "rate": 4.5, "drive": "tractor"} for x in (-27, 3, 32)],
    # ---- explorers
    "vx_ship_nomad": dish(-20.5, -1, 11.5, 31.5),
    "vx_ship_seeker": dish(-12.5, -2, 21, 29.5, 0.3, 4.0) + dish(-14, 36, 10, 21, 0.5, 7.0, pair=True) +
                      [{"cut": {"x": [47.5, 63]}, "at": [47.5, 0, 11], "move": "spin", "axis": "x", "rate": 12.0, "slow": 0.6, "drive": "scan", "side": True}],
    "vx_ship_sojourn": dish(-21, 0, 17, 40, 0.15, 3.0),
    "vx_ship_eclipse": dish(3, 0, 7.5, 28),
    "vx_ship_hound": dish(-9, 0, 9.5, 26),
    # ---- racers and fighters
    "vx_ship_swift": [canard(21.5, 41, 5.6, 26, [30, 6, 12])],
    "vx_ship_talon": [canard(22.5, 46, 7.4, 26, [33, 8, 11]),
                      {"cut": {"x": [-16, 24], "y": [39.2, 50]}, "round": 0, "pair": True, "side": True}],
    "vx_ship_kestrel": [{"cut": {"x": [-23, 20], "y": [39.5, 50]}, "round": 0, "pair": True, "side": True}] + [dict(p, after=2) for p in rounds([[-6, 0]], 0.95)],
    "vx_ship_gemini": rounds([[-21, 35], [-21, -35]]),
    "vx_ship_lancer": rounds([[-14, 0], [-20, 38], [-20, -38]], 1.15),
    "vx_ship_halberd": rounds([[21, 24], [21, -24], [21, 31.5], [21, -31.5]], 1.2),
    "vx_ship_harrow": rounds([[-34, 0], [0, 22], [0, -22], [0, 30], [0, -30]], 1.2),
    "vx_ship_paragon": [{"cut": {"x": [39, 90], "y": [38.4, 49], "z": [9, 24]}, "drop": True, "pair": True},
                        piece("vx_wk_big_gun", 56, 43.5, 16.5, move="slide", out=[-13, 0, 0], drive="recoil", pair=True, side=True)] + rounds([[70, 17], [70, -17], [38, 26], [38, -26], [12, 26], [12, -26]], 1.5),
    "vx_ship_outrider": rounds([[-24, 24], [-24, -24]], 0.95),
    "vx_ship_gaff": [{"cut": {"x": [51, 90], "y": [-20, 30]}, "at": [51, -2, 11], "move": "turn", "sweep": 0.25, "amp": 0.3, "wave": 2.6, "drive": ["tractor", "salvage"],
                      "side": True}],
    # ---- stealth
    "vx_ship_nightjar": [{"cut": {"x": [-28.6, 13.4], "y": [0, 6.4], "skin": 1.6}, "dig": 5.5, "at": [-8, 6.4], "move": "turn", "axis": "x", "sweep": -1.9,
                          "drive": "missile", "pair": True},
                         {"model": "vx_wk_missile", "slots": [[-8, 0], [-8, 4.2], [-8, -4.2]], "scale": 1.0, "foot": True, "round": 0, "up": 0.0,
                          "move": "slide", "out": [0, 0, 4], "drive": "missile", "shut": True}],
    "vx_ship_vesper": [{"cut": {"x": [-27, -5], "y": [0, 6], "skin": 1.6}, "dig": 4.5, "at": [-16, 6], "move": "turn", "axis": "x", "sweep": -1.9,
                        "drive": "missile", "pair": True},
                       {"model": "vx_wk_missile", "slots": [[-16, 2.6], [-16, -2.6]], "scale": 0.8, "foot": True, "round": 0,
                        "move": "slide", "out": [0, 0, 4], "drive": "missile", "shut": True}],
    "vx_ship_ghostrunner": [{"cut": {"x": [-34, -5], "y": [0, 6], "skin": 1.6}, "dig": 4.5, "at": [-19, 0], "move": "slide", "out": [0, 6, 0],
                             "drive": "tractor", "pair": True}],
    # ---- rescue and drones
    "vx_ship_monarch": [{"cut": {"cyl": ["z", 12, 0, 0, 37], "z": [30, 99]}, "drop": True}, piece("vx_wk_deck_ring", 12, 0, 32),
                        piece("vx_wk_launcher", 12, 0, 43, move="spin", rate=2.0, slow=0.15, drive="launch")],
    "vx_ship_lifeline": [{"cut": {"cyl": ["z", -15, 0, 0, 14.6], "y": [0, 20], "skin": 1.6}, "dig": 5.0, "strip": "cyan", "at": [-15, 0], "move": "slide", "out": [0, 9, 0],
                          "drive": "tractor", "pair": True}],
    "vx_ship_pilgrim": [{"cut": {"x": [-25, -5], "y": [29.5, 37.5], "skin": 4}, "drone": 0, "pair": True, "side": True}],
    "vx_ship_tender": [{"cut": {"x": [x - 11, x + 11], "y": [36, 42.5], "skin": 4}, "drone": i * 2, "pair": True, "side": True} for i, x in enumerate((38, 4, -44))],
}

# where a hull's turrets stand, over the spots hull_fittings.py found for them: on its own turret pads
PADS = {"vx_ship_halberd": [[8, 0]], "vx_ship_harrow": [[-18, 0]], "vx_ship_bastion": [[44, 45], [44, -45], [-46, 45], [-46, -45]],
        "vx_ship_tender": [[-42, 12], [-42, -12]]}


# where shots leave a gun that is longer than the one drawn on the hull: muzzle anchor -> its x
MOUTHS = {"vx_ship_paragon": {0: 83.0, 1: 83.0}}


MOST_TURRETS = 5       # the biggest ones of a warship turn, the rest stay as drawn


def turret_cut(x, y, z, r, L, fwd, barrel_z, barrel_r):
    """A turret of a fleet's warship (px): it lets go of its ring and turns."""
    return {"cut": {"any": [{"cyl": ["z", x, y, 0, r * 1.2], "z": [z + 1.0, z + r * 1.5]},
                            {"x": sorted([x, x + fwd * (L + 1.5)]), "y": [y - r, y + r], "z": [barrel_z - barrel_r, barrel_z + barrel_r]}]},
            "at": [round(x, 2), round(y, 2), round(z + 1.0, 2)], "move": "aim", "arc": 1.15 if abs(y) < 1 else 1.4, "drive": "fire",
            "face": 0.0 if fwd > 0 else round(math.pi, 4), "tip": round(L, 2)}


def fleet_works():
    """The turrets of the fleets' warships, where their drawings put them."""
    import fine_concord
    import fine_fleets
    import fine_war
    out = {}
    got = []

    def spy(real, tall):
        def turret(m, x, y, z, r, L, *a, **kw):
            fwd = kw.get("fwd", a[1] if len(a) > 1 else 1) if tall else kw.get("fwd", a[0] if a else 1)
            got.append((x, y, z, r, L, fwd, z + r * (0.42 if tall else 0.34), max(1.0, r * (0.36 if tall else 0.34))))
            return real(m, x, y, z, r, L, *a, **kw)
        return turret

    was = fine_concord.turret, fine_war.turret
    fine_concord.turret, fine_war.turret = spy(was[0], False), spy(was[1], True)
    try:
        for n, fn in fine_fleets.MODELS.items():
            if n.split("_")[1] not in ("war", "concord", "rust"):
                continue
            got.clear()
            fn()
            if n == "vx_rust_battleship":
                got.extend((x, 0, z - 0.4, 6.0, 17, 1 if x > 0 else -1, z + 2.0, 2.3) for x, z in ((32, 24), (20, 24.4), (-54, 22)))
            spots = [(x, y * s, z, r, L, f, bz, br) for x, y, z, r, L, f, bz, br in got for s in ((1, -1) if y else (1,))]
            spots.sort(key=lambda t: -t[3] * t[4])
            if spots:
                out[n] = [turret_cut(*[v * PX if i != 5 else v for i, v in enumerate(t)]) for t in spots[:MOST_TURRETS]]
    finally:
        fine_concord.turret, fine_war.turret = was
    return out


def tables():
    """Every hull's parts: this file's and those of the other fine_*.py."""
    out = dict(WORKS, **fleet_works())
    for f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "fine_*.py"))):
        if "WORKS" in open(f).read():
            out.update(getattr(importlib.import_module(os.path.basename(f)[:-3]), "WORKS", {}))
    return out


# ----------------------------------------------------------------- cutting


class Solid:
    """An exported hull read back as voxels, [column, row down, z]."""

    def __init__(self, name):
        self.name = name
        self.man = json.load(open(os.path.join(V.OUT, name + ".json")))
        img = np.asarray(Image.open(os.path.join(V.OUT, name + ".png")).convert("RGBA"))
        w, d = int(self.man["w"]), int(self.man["depth"])
        self.g = np.stack([img[:, w * (1 + k):w * (2 + k), 0].T for k in range(d)], 2).copy()
        self.book = int(img[0, 0, 3]) if img[0, 0, 3] < 128 else 0        # whose colours (voxlib.py BOOKS)
        self.f = float(self.man.get("fine", 1.0)) * PX          # px a voxel
        nx, ny, nz = self.g.shape
        self.X = ((np.arange(nx) + 0.5 - nx / 2) * self.f)[:, None, None]
        self.Y = ((np.arange(ny) + 0.5 - ny / 2) * self.f)[None, :, None]
        self.Z = ((np.arange(nz) + 0.5) * self.f)[None, None, :]

    def tops(self):
        s = self.g != 0
        return np.where(s.any(2), s.shape[2] - s[:, :, ::-1].argmax(2), 0)

    def top(self, x, y, r=1):
        """Height of the hull round a spot, px."""
        i, j = int(x / self.f + self.g.shape[0] / 2), int(y / self.f + self.g.shape[1] / 2)
        return round(float(np.median(self.tops()[i - r:i + r + 1, j - r:j + r + 1])) * self.f, 2)

    def region(self, c):
        if "any" in c:
            return np.any([self.region(q) for q in c["any"]], axis=0)
        m = np.ones(self.g.shape, bool)
        for k, a in (("x", self.X), ("y", self.Y), ("z", self.Z)):
            if k in c:
                m &= (a >= min(c[k])) & (a < max(c[k]))
        if "cyl" in c:
            ax, u, v, r0, r1 = c["cyl"]
            a, b = {"x": (self.Y, self.Z), "y": (self.X, self.Z), "z": (self.X, self.Y)}[ax]
            r = np.hypot(a - u, b - v)
            m &= (r >= r0) & (r < r1)
        if "not" in c:
            n = c["not"]
            m &= ~self.region(n) & ~self.region(dict(n, y=[-v for v in n["y"]]) if "y" in n else n)
        if "skin" in c:
            m &= np.arange(self.g.shape[2])[None, None, :] >= (self.tops() - int(round(c["skin"] / self.f)))[:, :, None]
        return m


def save(g, name, man, book=0):
    """Write voxels [column, row, z] out as a volume atlas. book: Solid.book of
    the hull it is cut from, kept in the first pixel as voxlib.py does."""
    nx, ny, nz = g.shape
    m = V.Model(nx, ny, nz)
    m.g = g[:, ::-1, :].astype(np.uint8)
    img = m.volume_atlas(0)
    if book:
        assert img[0, 0, 3] == 0, "a model with a book needs its empty corner"
        img[0, 0] = (0, 0, 0, book)
    Image.fromarray(img, "RGBA").save(os.path.join(V.OUT, name + ".png"))
    with open(os.path.join(V.OUT, name + ".json"), "w") as f:
        json.dump(dict(man, name=name, w=nx, h=ny, depth=nz), f, indent=1)


def mirrored(p):
    q = copy.deepcopy(p)
    c = q.get("cut", {})
    if "y" in c:
        c["y"] = [-v for v in c["y"]]
    if "cyl" in c:
        i = {"x": 1, "z": 2}.get(c["cyl"][0])
        if i:
            c["cyl"][i] *= -1
    if "at" in q:
        q["at"][1] *= -1
    for k in ("out", "amp"):
        if isinstance(q.get(k), list):
            q[k][1] *= -1
    if (p.get("axis", "z") != "y" or p.get("anti")) and not p.get("same"):
        q["s"] = -1
    for k in ("name", "of"):
        if k in q:
            q[k] += "-"
    for k in ("round", "drone"):
        if k in q:
            q[k] += 1
    return q


WIDEST = 16384          # a texture can be no wider: the slices of a hull side by side


def stamp(g, f, name, at):
    """The hull's voxels g (f px each) with a part's model in its middle at `at`."""
    q = Solid(name)
    size = [n * q.f for n in q.g.shape]
    deep = min(int(np.ceil((at[2] + size[2] / 2.0) / f)), WIDEST // g.shape[0] - 1)
    if deep > g.shape[2]:
        g = np.pad(g, ((0, 0), (0, 0), (0, deep - g.shape[2])))
    mid = [g.shape[0] / 2.0, g.shape[1] / 2.0, 0.0]
    pick = []
    for a in range(3):
        px = (np.arange(g.shape[a]) + 0.5 - mid[a]) * f - at[a] + size[a] / 2.0
        n = np.floor(px / q.f).astype(int)
        pick.append((n, (n >= 0) & (n < q.g.shape[a])))
    ok = pick[0][1][:, None, None] & pick[1][1][None, :, None] & pick[2][1][None, None, :]
    new = q.g[np.ix_(*[np.clip(n, 0, q.g.shape[a] - 1) for a, (n, _) in enumerate(pick)])]
    return np.where(ok & (new != 0), new, g)


def fit(hull, parts):
    full = Solid(hull)
    if full.man.get("baked"):
        print("%-22s has its great pieces already: rebuild the hull to do it again" % hull)
        return
    g, out, cuts = full.g.copy(), [], 0
    todo = []
    for p in parts:
        todo.append(p)
        if p.get("pair"):
            todo.append(mirrored(p))
    if hull in PADS:
        full.man["anchors"]["fit_turret"] = [[x, y, full.top(x, y)] for x, y in PADS[hull]]
    for i, x in MOUTHS.get(hull, {}).items():
        full.man["anchors"]["muzzle"][i][0] = x
    old = glob.glob(os.path.join(V.OUT, "vx_wk_%s_[0-9]*.*" % hull[3:]))
    for f in old:
        n = os.path.basename(f).rsplit(".", 1)
        if n[-1] in ("png", "json") and n[0][len("vx_wk_%s_" % hull[3:]):].isdigit():      # (not those of vx_ship_cruiser_2)
            os.remove(f)
    lifted = {}
    whole, dropped = None, np.zeros(g.shape, bool)
    for p in todo:
        e = {k: v for k, v in p.items() if k not in ("cut", "drop", "dig", "strip", "pair", "same", "anti", "heal", "slots", "foot", "up", "fixed", "after", "bake")}
        if "drive" in e and isinstance(e["drive"], str):
            e["drive"] = [e["drive"]]
        if "cut" in p:
            m = full.region(p["cut"]) & (g != 0)
            assert m.any(), (hull, "nothing to cut", p["cut"])
            at = list(p.get("at", [0, 0, 0]))
            if len(at) < 3:
                at.append(round(full.top(at[0], at[1]) - p["cut"].get("skin", 0) / 2.0, 2))
            piece = np.where(m, g, 0)
            if p.get("heal"):
                # a ring the hull breaks into: the gap is filled from the far side
                c = p["cut"]["cyl"]
                i0 = int(round(c[1] / full.f + g.shape[0] / 2 - 0.5)) * 2 + 1
                far = np.zeros_like(piece)
                n = np.arange(g.shape[0])
                ok = (i0 - n >= 0) & (i0 - n < g.shape[0])
                far[n[ok]] = piece[i0 - n[ok]][:, ::-1]
                wide = np.zeros((g.shape[0] * 2, g.shape[1], g.shape[2]), piece.dtype)
                off = g.shape[0] // 2
                wide[off:off + g.shape[0]] = piece
                lo = off + i0 - n
                part = piece[n][:, ::-1]
                hole = wide[lo] == 0
                wide[lo] = np.where(hole, part, wide[lo])
                piece, x_off = wide, off
            else:
                x_off = 0
            g[m] = 0
            cuts += 1
            if p.get("dig"):
                n = int(round((p["cut"].get("skin", 0) + p["dig"]) / full.f))
                deep = m.any(2)
                k = np.arange(g.shape[2])[None, None, :]
                t = full.tops()[:, :, None]
                g[deep[:, :, None] & (k >= np.maximum(t - n, 1))] = 0
                fl = deep[:, :, None] & (k == np.maximum(t - n, 1) - 1) & (g != 0)
                g[fl] = V.M["gunmetal2"]
                if p.get("strip"):                    # lamps across the floor
                    fl[np.arange(g.shape[0]) % 14 > 1] = False
                    g[fl] = V.M[p["strip"]]
            if p.get("drop"):
                dropped |= m
                continue
            ii, jj, kk = np.nonzero(piece)
            lo = [int(ii.min()) - 1, int(jj.min()) - 1, int(kk.min())]
            hi = [int(ii.max()) + 2, int(jj.max()) + 2, int(kk.max()) + 1]
            for a in (0, 1):
                hi[a] += (hi[a] - lo[a]) % 2
            box = np.pad(piece, ((2, 2), (2, 2), (0, 0)))[lo[0] + 2:hi[0] + 2, lo[1] + 2:hi[1] + 2, lo[2]:hi[2]]
            name = "vx_wk_%s_%d" % (hull[3:], len(out))
            save(box, name, {"voxel": PX, "pad": 0, "volume_atlas": True, "anchors": {}, "parts": {}, "fine": full.f / PX}, full.book)
            # the turning point, from the model's middle and foot, in px
            mid = [((lo[0] - x_off + hi[0] - x_off) / 2.0 - g.shape[0] / 2.0) * full.f, ((lo[1] + hi[1]) / 2.0 - g.shape[1] / 2.0) * full.f]
            if "at" not in p:
                at = [round(mid[0], 2), round(mid[1], 2), round(lo[2] * full.f, 2)]
            e.update(model=name, at=at, pivot=[round(at[0] - mid[0], 3), round(at[1] - mid[1], 3), round(at[2] - lo[2] * full.f, 3)])
            out.append(e)
            continue
        # a model of its own, once or in every slot
        for i, s in enumerate(p.get("slots", [p.get("at")])):
            q = dict(e)
            at = list(s)
            if len(at) < 3:
                at.append(full.top(*at) if not lifted.get(tuple(at)) else lifted[tuple(at)])
            if p.get("shut"):
                at[2] = round(at[2] - 6.4, 2)          # down in its bay
            at[2] = round(at[2] + p.get("up", 0.0), 2)
            q["at"] = at
            if p.get("bake"):
                whole = stamp(whole if whole is not None else np.where(dropped, 0, full.g), full.f, p["model"], at)
            if p.get("foot"):
                q["pivot"] = [0, 0, 0]
            if "round" in p:
                q["round"] = p["round"] + i + p.get("after", 0)
            out.append(q)
    if cuts:
        bare = {k: v for k, v in full.man.items() if k not in ("works", "bare", "baked")}
        save(g, hull + "_bare", dict(bare, pad=0), full.book)
    if whole is not None:
        save(whole, hull, dict(full.man, pad=0), full.book)
        full.man.update(depth=int(whole.shape[2]), pad=0, baked=True)
    full.man["works"] = out
    full.man["bare"] = cuts > 0
    with open(os.path.join(V.OUT, hull + ".json"), "w") as f:
        json.dump(full.man, f, indent=1)
    print("%-22s %d parts, %d cuts" % (hull, len(out), cuts))


def main(args):
    names = [a for a in args if not a.startswith("--")]
    if not names or "--models" in args:
        for n, fn in MODELS.items():
            fn().export(n, blend=False, preview=False, pad=2)
    if "--models" in args:
        return
    t = tables()
    for h in names or t:
        fit(h, t[h])


if __name__ == "__main__":
    main(sys.argv[1:])
