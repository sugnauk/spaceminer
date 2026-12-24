"""Companion bots in fine voxels: three small original helper robots that
follow you on foot, crew your ship and man a turret, and the little signs that
pop up over them.

Run from the repo root:
    python3 art/voxel/pipeline/companions.py [names or name starts...]

The game draws them at companions.gd DRAW_SCALE beside a person. Each faces
+x like the characters, feet (or glow) at z = 0. Every pose is a whole model,
picked by godot/src/art/machines.gd:

  (plain)     standing, eyes open
  _walk<k>    Tink steps on three legs (4), Rollo's ball really rolls (8),
              Glim leans into it with its arms swept back (2)
  _look<k>    the head alone turned left (0) or right (1)
  _cheer<k>   arms or antennae up, a happy face (2)
  _work<k>    tool out, a hot tip that flickers (2)
  _blink      eyes shut

  vx_bot_tink   workshop barrel on three stubby legs: periscope eye on a
                stalk, a jointed tool arm each side, a hazard belt
  vx_bot_rollo  a rolling ball with a wide teal band; its small head stays
                upright on top, one big round lens, two whisker antennae
  vx_bot_glim   hovering lantern: gold frame, a glowing face, two little arms
  vx_bot_glimmer  the Oruun's gift: a plum orb with one gold eye, a crest and
                a ring that rocks round it (factions/kith.gd hands it over)
  vx_emote_*    heart, note, bang, ask, beep, zap, star
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import fine_wear as W  # noqa: E402
from fine_kit import Hull  # noqa: E402

TAU = 2 * math.pi


def turned(m, k, cx=0.0):
    """Coordinates of the head, turned left (k = 0) or right (1), else ahead."""
    a = {0: 0.75, 1: -0.75}.get(k, 0.0)
    x, y = m.X - cx, m.Y
    return x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)


# ================================================================ Tink


def tink(pose="", k=0):
    m = Hull(20, 20, 21, 0.5)
    hop = 0.5 if pose == "walk" and k % 2 else 0.0
    r = np.hypot(m.X, m.Y)
    z = m.Z - hop
    # barrel: a grey skirt, yellow body with two pressed hoops, a steel rim
    m.fill((r < 4.9) & (z > 3) & (z < 11), "opt_yellow")
    m.fill((r < 4.7) & (z > 3) & (z < 4.6), "steel2")
    m.fill((r < 5.3) & (np.abs(z - 5.6) < 0.5), "opt_yellow2")
    m.fill((r < 5.3) & (np.abs(z - 9.4) < 0.5), "opt_yellow2")
    m.fill((r < 5.2) & (np.abs(z - 11) < 0.5), "steel")
    a = np.arctan2(m.Y, m.X)
    belt = (r < 5.1) & (r > 4) & (np.abs(z - 7.5) < 0.8)
    m.fill(belt, "hazard")
    m.fill(belt & (np.mod(a / TAU * 14 + z * 0.35, 1) < 0.5), "hazard_k")
    m.fill((r ** 2 / 21 + ((z - 11) / 2.0) ** 2 < 1) & (z > 11), "steel2")
    W.wear(m, 51, dirt=0.25, chips=0.5, rust=0.2, soot=0, panels=False)
    # chest panel
    m.fill((m.X > 4.2) & (m.X < 5.4) & (m.AY < 1.9) & (z > 5) & (z < 9.2), "gunmetal")
    for i, c in enumerate(("lamp_green", "lamp_amber", "lamp_red_dim")):
        m.fill((m.X > 5) & (m.X < 5.9) & (np.abs(m.Y - 1.1 + i * 1.1) < 0.4) & (np.abs(z - 8) < 0.4), c)
    for q in (5.8, 6.8):
        m.fill((m.X > 5) & (m.X < 5.7) & (m.AY < 1.4) & (np.abs(z - q) < 0.3), "dark")
    # three legs, one lifted at a time while it walks
    for i, ang in enumerate((math.pi, math.pi / 3, -math.pi / 3)):
        ux, uy = math.cos(ang), math.sin(ang)
        up, fwd = 0.0, 0.0
        if pose == "walk":
            ph = TAU * (k / 4.0 + (0.5 if i == 0 else 0.0 if i == 1 else 0.25))
            up, fwd = max(0.0, math.sin(ph)) * 1.8, math.cos(ph) * 1.6
        foot = (ux * 5.6 + fwd, uy * 5.6, 0.9 + up)
        knee = (ux * 5.0 + fwd * 0.5, uy * 5.0, 3.4 + up * 0.6 + hop)
        m.tube((ux * 3, uy * 3, 4.2 + hop), knee, 0.95, "gunmetal", yside=False)
        m.tube(knee, foot, 0.7, "steel", yside=False)
        m.fill((np.hypot(m.X - foot[0], m.Y - foot[1]) < 1.7) & (m.Z > up) & (m.Z < up + 1.2), "gunmetal2")
        m.fill((np.hypot(m.X - foot[0], m.Y - foot[1]) < 1.7) & (m.Z > up + 0.9) & (m.Z < up + 1.5), "opt_yellow2")
    # the periscope: stalk and a hooded eye
    lift = 2.0 if pose == "cheer" and k else 0.8 if pose == "look" else 0.0
    hx, hy = turned(m, k if pose == "look" else -1, -0.4)
    m.fill((np.hypot(m.X + 0.4, m.Y) < 1.0) & (z > 12) & (z < 15.4 + lift), "bare_metal")
    hz = z - 16.4 - lift
    m.fill((np.abs(hx) < 2.6) & (np.abs(hy) < 2.1) & (np.abs(hz) < 1.6), "steel")
    m.fill((np.abs(hx) < 2.6) & (np.abs(hy) < 1.5) & (np.abs(hz) < 2.0), "steel2")
    m.fill((hx > 2) & (hx < 3.6) & (np.hypot(hy, hz) < 1.9), "dark")
    if pose == "blink":
        m.fill((hx > 3) & (hx < 3.9) & (np.abs(hy) < 1.3) & (np.abs(hz) < 0.3), "lamp_amber")
    elif pose == "cheer":
        m.fill((hx > 3) & (hx < 3.9) & (np.abs(hy) < 1.4) & (np.abs(hz - 0.5 + np.abs(hy) * 0.6) < 0.45), "lamp_amber")
    else:
        m.fill((hx > 3) & (hx < 4.0) & (np.hypot(hy, hz) < 1.3), "window")
        m.fill((hx > 3) & (hx < 4.2) & (np.hypot(hy, hz) < 0.7), "lamp_amber")
    m.fill((np.abs(hx + 2.2) < 0.4) & (np.abs(hy - 1) < 0.4) & (hz > 1.6) & (hz < 3.2), "lamp_red")
    # arms
    for s in (-1, 1):
        sh = (0.6, s * 5.4, 8.4 + hop)
        if pose == "cheer":
            el, ha = (1.4, s * 7.8, 9.6), (1.8, s * 8.2, 13.2 - 1.4 * (k ^ (s > 0)))
        elif pose == "work" and s < 0:
            el, ha = (3.6, -6.8, 7.4), (7.6, -4.0, 7.6 + 0.5 * k)
        elif pose == "walk":
            sw = math.sin(TAU * k / 4.0) * s * 1.4
            el, ha = (0.8 + sw * 0.4, s * 6.8, 6.2 + hop), (2.4 + sw, s * 6.6, 4.4 + hop)
        else:
            el, ha = (0.8, s * 6.8, 6.0), (3.0, s * 6.4, 4.6)
        m.fill((m.X - sh[0]) ** 2 + (m.Y - sh[1]) ** 2 + (m.Z - sh[2]) ** 2 < 1.7, "gunmetal")
        m.tube(sh, el, 0.65, "steel", yside=False)
        m.tube(el, ha, 0.65, "bare_metal", yside=False)
        d = np.sqrt((m.X - ha[0]) ** 2 + (m.Y - ha[1]) ** 2 + (m.Z - ha[2]) ** 2)
        m.fill(d < 1.2, "opt_yellow")
        if pose == "work" and s < 0:
            m.tube(ha, (ha[0] + 1.6, ha[1] + 0.5, ha[2]), 0.45, "gunmetal", yside=False)
            m.fill((np.abs(m.X - ha[0] - 1.9) < 0.7) & (np.abs(m.Y - ha[1] - 0.5) < 0.6 + 0.4 * k) & (np.abs(m.Z - ha[2]) < 0.6), "plasma" if k else "laser")
    return m, 14


# ================================================================ Rollo


def rollo(pose="", k=0):
    m = Hull(17, 17, 21, 0.5)
    R, cz = 5.6, 5.6
    # the ball, turned about its axle (y) as it rolls
    a = TAU / 4 * k / 8.0 if pose == "walk" else 0.0
    dz = m.Z - cz
    u, w = m.X * math.cos(a) - dz * math.sin(a), m.X * math.sin(a) + dz * math.cos(a)
    ball = np.sqrt(m.X ** 2 + m.Y ** 2 + dz ** 2)
    on = ball < R
    m.fill(on, "helix_white")
    band = np.abs(m.Y) < 2.7
    m.fill(on & band, "teal")
    m.fill(on & (np.abs(np.abs(m.Y) - 2.7) < 0.45), "teal2")
    q = np.mod(np.arctan2(w, u) / TAU * 4 + 0.5, 1.0) - 0.5                # four plates round the tyre
    deep = (ball > R - 0.7) & band & (np.abs(q) < 0.05)
    m.g[deep & on] = 0
    m.fill(on & band & (np.abs(np.abs(q) - 0.24) < 0.07) & (np.abs(m.Y) < 1.3), "teal_glow_dim")
    for s in (-1, 1):                                                       # hub caps
        hub = np.hypot(m.X, dz)
        m.fill(on & (m.Y * s > 3) & (hub < 2.6), "helix_white2")
        m.fill(on & (m.Y * s > 3) & (hub < 1.4), "teal")
        m.fill((hub < 0.8) & (m.Y * s > 4) & (m.Y * s < 6.0), "teal_glow")
        spoke = np.mod(np.arctan2(w, u) / TAU * 4, 1.0)
        m.fill(on & (m.Y * s > 2) & (hub > 2.6) & (hub < 4.2) & (np.abs(spoke - 0.5) < 0.09), "helix_white2")
    # a collar that stays upright, and the head on it
    bob = 0.5 if pose == "walk" and k % 4 < 2 else 0.0
    m.fill((np.hypot(m.X, m.Y) < 2.6) & (m.Z > 10.2) & (m.Z < 11.6), "gunmetal")
    hx, hy = turned(m, k if pose == "look" else -1)
    tilt = {"look": (0.18, -0.18)[k % 2], "cheer": 0.0}.get(pose, 0.0)
    hz = m.Z - 13.6 - bob - hy * tilt
    lean = 0.8 if pose == "walk" else 0.0
    hx = hx - lean
    head = (np.abs(hx) / 3.3) ** 3.2 + (np.abs(hy) / 3.0) ** 3.2 + (np.abs(hz) / 2.3) ** 3.2 < 1
    m.fill(head, "helix_white")
    m.fill(head & (hz > 1.2) & (np.abs(hy) < 1.1), "teal")
    m.fill(head & (hz < -1.4), "helix_white2")
    lens = np.hypot(hy, hz)
    m.fill((hx > 1.6) & (hx < 3.8) & (lens < 2.0), "gunmetal")
    m.fill((hx > 3) & (hx < 4.2) & (lens < 1.6), "dark")
    if pose == "blink":
        m.fill((hx > 3.4) & (hx < 4.6) & (np.abs(hy) < 1.3) & (np.abs(hz) < 0.3), "cyan")
    elif pose == "cheer":
        m.fill((hx > 3.4) & (hx < 4.6) & (np.abs(hy) < 1.5) & (np.abs(hz - 0.5 + np.abs(hy) * 0.7) < 0.5), "cyan")
    else:
        m.fill((hx > 3.4) & (hx < 4.6) & (lens < 1.25), "cyan_dim")
        m.fill((hx > 3.4) & (hx < 4.8) & (lens < 0.75), "cyan")
    # whiskers: swept back, up when it is pleased, one dipped as it listens
    for s in (-1, 1):
        up = {"cheer": 3.6 - 0.8 * (k ^ (s > 0)), "walk": 1.0, "look": 3.0 if (s > 0) == (k == 0) else 1.4}.get(pose, 2.4)
        back = 2.2 if pose == "walk" else 1.2
        a0, a1 = (-1.4 + lean, s * 1.6, 15.2 + bob), (-1.4 - back + lean, s * 3.6, 15.6 + up + bob)
        m.tube(a0, a1, 0.42, "steel", yside=False)
        d = np.sqrt((m.X - a1[0]) ** 2 + (m.Y - a1[1]) ** 2 + (m.Z - a1[2]) ** 2)
        m.fill(d < 0.85, "lamp_red" if s < 0 else "teal_glow")
    if pose == "work":                                                     # a little probe folds out of the head
        m.tube((3, -2.4, 12.6), (7, -2.0, 10.4), 0.45, "steel", yside=False)
        m.fill((np.abs(m.X - 7.2) < 0.7 + 0.3 * k) & (np.abs(m.Y + 2) < 0.5 + 0.4 * k) & (np.abs(m.Z - 10.2) < 0.7), "plasma" if k else "cyan")
    return m, 13


# ================================================================ Glim


def glim(pose="", k=0):
    m = Hull(20, 20, 20, 0.5)
    lean = 0.22 if pose == "walk" else 0.0
    X = m.X - (m.Z - 6) * lean
    ax, ay = np.abs(X), np.abs(m.Y)
    r = np.hypot(X, m.Y)
    octo = np.maximum(np.maximum(ax, ay), (ax + ay) * 0.7071)
    # glow, base cone
    m.fill((r < 1.8) & (m.Z < 0.9), "teal_glow")
    m.fill((r < 2.6) & (r > 1.6) & (m.Z > 0.5) & (m.Z < 1.6), "corv_gold2")
    m.fill((r < 1.9 + (m.Z - 1) * 0.75) & (m.Z > 1) & (m.Z < 3.6), "corv_gold")
    # the lantern: glass-blue panels between gold posts
    m.fill((octo < 4.6) & (m.Z > 3.4) & (m.Z < 11), "corv_navy")
    m.fill((octo < 4.9) & (octo > 4.2) & (np.minimum(np.abs(ax - ay * 2.414), np.abs(ay - ax * 2.414)) < 0.9) & (m.Z > 3.4) & (m.Z < 11), "corv_gold")
    for z in (3.8, 10.8):
        m.fill((octo < 5.2) & (np.abs(m.Z - z) < 0.55), "corv_gold")
    # cap and carry ring
    m.fill((octo < 5.0 - (m.Z - 11.2) * 1.35) & (m.Z > 11.2) & (m.Z < 13.6), "corv_navy2")
    m.fill((octo < 2.0) & (m.Z > 13.4) & (m.Z < 14.4), "corv_gold2")
    ring = np.hypot(m.Y, m.Z - 16.2)
    m.fill((np.abs(ring - 1.9) < 0.5) & (np.abs(X) < 0.55), "corv_gold")
    # face
    m.fill((X > 3.6) & (X < 5.2) & (ay < 3.3) & (m.Z > 4.6) & (m.Z < 10), "corv_gold2")
    m.fill((X > 4) & (X < 5.4) & (ay < 2.8) & (m.Z > 5) & (m.Z < 9.6), "dark")
    sh = {0: 0.9, 1: -0.9}[k] if pose == "look" else 0.0
    y, on = m.Y - sh, (X > 4.6) & (X < 6.0)
    ey = np.abs(np.abs(y) - 1.35)
    if pose == "blink":
        m.fill(on & (ey < 0.65) & (np.abs(m.Z - 7.9) < 0.3), "teal_glow")
    elif pose == "cheer":
        m.fill(on & (ey < 0.9) & (np.abs(m.Z - 8.4 + ey * 0.9) < 0.4), "teal_glow")
    else:
        m.fill(on & (ey < 0.55) & (np.abs(m.Z - 7.9) < 0.95), "teal_glow")
    if pose == "cheer":
        m.fill(on & (np.abs(y) < 1.4) & (m.Z > 5.3 + 0.35 * np.abs(y)) & (m.Z < 6.6), "teal_glow_dim")
    elif pose == "work":
        m.fill(on & (np.abs(y) < 0.8) & (np.abs(m.Z - 6) < 0.3), "teal_glow_dim")
    else:
        m.fill(on & (np.abs(y) < 1.5) & (np.abs(m.Z - 5.6 - 0.35 * np.abs(y)) < 0.33), "teal_glow_dim")
    # arms
    for s in (-1, 1):
        a0 = (0.4, s * 5.0, 8.0)
        if pose == "cheer":
            el, ha = (0.8, s * 7.4, 9.4), (1.2, s * 8.0, 12.6 - 1.4 * (k ^ (s > 0)))
        elif pose == "work":
            el, ha = (3.0, s * 6.6, 6.8), (6.4, s * (2.6 + 0.4 * k), 6.2)
        elif pose == "walk":
            el, ha = (-1.0, s * 6.6, 6.6), (-3.4 - 0.6 * k, s * 6.8, 5.4 + 0.5 * k)
        else:
            el, ha = (0.8, s * 6.8, 6.4), (2.2, s * 6.4, 4.6)
        m.tube(a0, el, 0.75, "corv_navy2", yside=False)
        m.tube(el, ha, 0.7, "corv_navy2", yside=False)
        d = np.sqrt((m.X - ha[0]) ** 2 + (m.Y - ha[1]) ** 2 + (m.Z - ha[2]) ** 2)
        m.fill(d < 1.25, "corv_gold")
    if pose == "work":
        m.fill((np.abs(m.X - 7.6) < 0.8) & (ay < 0.8 + 0.5 * k) & (np.abs(m.Z - 6.2) < 0.7), "plasma" if k else "teal_glow")
    return m, 7


# ================================================================ Glimmer


def glimmer(pose="", k=0):
    """A singing orb. Its ring rocks as it goes, its crest lifts when it is glad."""
    m = Hull(26, 26, 22, 0.5)
    X, Y, Z = m.X, m.Y, m.Z
    cz, R = 9.0, 4.6
    sh = {0: 0.5, 1: -0.5}[k] if pose == "look" else 0.0
    c, s = math.cos(sh), math.sin(sh)
    fx, fy = X * c + Y * s, -X * s + Y * c
    d = np.sqrt(X ** 2 + Y ** 2 + (Z - cz) ** 2)
    ball = d < R
    m.fill(ball, "oru_plum")
    m.fill(ball & (Z < cz - 2.6), "oru_plum2")
    m.fill(ball & (np.abs(Z - cz + 1.5) < 0.45), "gold")
    # its one eye
    eye = np.hypot(fy, Z - cz - 0.4)
    front = (fx > 1.5) & (d < R + 0.7)
    m.fill(front & (eye < 3.2), "gold")
    m.fill(front & (eye < 2.6), "oru_plum3")
    if pose == "blink":
        m.fill(front & (eye < 2.4) & (np.abs(Z - cz - 0.4) < 0.4), "oru_glow")
    elif pose == "cheer":
        m.fill(front & (eye < 2.5) & (np.abs(Z - cz - 1.1 + np.abs(fy) * 0.6) < 0.7), "oru_glow")
    else:
        m.fill(front & (eye < 2.1), "oru_glow")
        m.fill(front & (np.hypot(fy + 0.7, Z - cz - 1.1) < 0.75), "fire_white")
    # crest, swept back and up
    up = {"cheer": 2.4 - 0.8 * k, "walk": -1.2}.get(pose, 0.0)
    for q in (0, -1, 1):
        a = (-1.0, q * 1.7, cz + 3.6)
        b = (-3.4, q * 2.7, cz + (6.2 if q == 0 else 5.0) + up * 0.5)
        e = (-6.4 + max(0.0, up), q * 3.4, cz + (7.6 if q == 0 else 5.6) + up)
        m.tube(a, b, 1.15 if q == 0 else 0.9, "oru_lilac", yside=False)
        m.tube(b, e, 0.75, "oru_lilac", yside=False)
        tip = np.sqrt((X - e[0]) ** 2 + (Y - e[1]) ** 2 + (Z - e[2]) ** 2)
        m.fill(tip < 0.95, "oru_pale")
    # the ring
    tx, ty = {"walk": (0.28, 0.14 * (1 if k else -1)), "look": (0.08, 0.2 * (1 if k else -1)), "cheer": (0.0, 0.3 * (1 if k else -1)), "work": (-0.2, 0.0)}.get(pose, (0.1, 0.0))
    r = np.hypot(X, Y)
    ring = (np.abs(r - 8.2) < 0.75) & (np.abs(Z - cz + 0.6 - X * tx - Y * ty) < 0.62)
    m.fill(ring, "gold")
    m.fill(ring & (np.mod(np.arctan2(Y, X) * 6 / math.pi + 0.4 * k, 3) < 0.7), "oru_glow")
    if pose == "work":
        # a note held on the thing it mends
        m.fill((np.abs(X - 10.6) < 0.5) & (np.abs(np.hypot(Y, Z - cz) - 1.6 - 0.8 * k) < 0.45), "oru_glow")
    return m, 9


# ================================================================ signs


SIGNS = {
    "heart": ("fire_red", ["..##.##..", ".#######.", ".#######.", ".#######.", "..#####..", "...###...", "....#...."]),
    "note": ("cyan", ["...######", "...#....#", "...#....#", "...#....#", ".###..###", ".###..###"]),
    "bang": ("lamp_amber", ["...###...", "...###...", "...###...", "....#....", ".........", "....#...."]),
    "ask": ("lamp_amber", ["..#####..", ".##...##.", "......##.", "....##...", ".........", "....#...."]),
    "beep": ("cyan", [".........", "##..##..##", "##..##..##", "........."]),
    "zap": ("lamp_amber", ["....###..", "...###...", "..######.", "....###..", "...##....", "..#......"]),
    "star": ("fire_yellow", ["....#....", "...###...", "#########", ".#######.", "..#####..", ".###.###.", ".#.....#."]),
}
GLOW = {"fire_red": "war_red", "cyan": "cyan_dim", "lamp_amber": "window_dim", "fire_yellow": "hazard"}


def sign(name):
    """A thick sign standing up, facing the camera (-y), its rim a shade off."""
    mat, rows = SIGNS[name]
    n = max(len(r) for r in rows)
    m = Hull(n + 2, 3, len(rows) * 1.35 + 1, 0.5)
    for i, row in enumerate(rows):
        for j, c in enumerate(row):
            if c == "#":
                x, z = j - n / 2.0 + 0.5, (len(rows) - i - 0.5) * 1.35      # taller than wide: the camera looks down on it
                q = (np.abs(m.X - x) < 0.6) & (np.abs(m.Z - z) < 0.75)
                m.fill(q & (m.AY < 0.8), GLOW[mat])
                m.fill(q & (m.Y < -0.4) & (m.Y > -1.3), mat)
    return m


POSES = {"tink": {"walk": 4, "look": 2, "cheer": 2, "work": 2}, "rollo": {"walk": 8, "look": 2, "cheer": 2, "work": 2},
         "glim": {"walk": 2, "look": 2, "cheer": 2, "work": 2}, "glimmer": {"walk": 2, "look": 2, "cheer": 2, "work": 2}}


def models():
    out = {}
    for kind, fn in (("tink", tink), ("rollo", rollo), ("glim", glim), ("glimmer", glimmer)):
        out["vx_bot_" + kind] = fn
        out["vx_bot_%s_blink" % kind] = lambda fn=fn: fn("blink")
        for pose, n in POSES[kind].items():
            for k in range(n):
                out["vx_bot_%s_%s%d" % (kind, pose, k)] = lambda fn=fn, pose=pose, k=k: fn(pose, k)
    for s in SIGNS:
        out["vx_emote_" + s] = lambda s=s: (sign(s), None)
    return out


def main():
    want = sys.argv[1:]
    for n, fn in models().items():
        if want and not any(n.startswith(w) or n.startswith("vx_" + w) or n.startswith("vx_bot_" + w) for w in want):
            continue
        m, at = fn()
        if at is not None:
            m.extra["facing"] = "+x"
            m.extra["eye_z"] = at
            m.anchor("lights", 4.5, 0)
            if "glim" in n:
                m.extra["hover"] = True
        m.export(n, blend=False, preview=False)
        print("%-24s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
