"""Beltbreaker v0.24 COMPANION BOTS: three small original helper robots that
follow you on foot (ship interior, hangar, high street) and man a turret.

Run from the repo root:
    python3 art/voxel/pipeline/companions.py [names...] [--fast]

Built at a finer grain than the people (BOT_M = 0.06 m per voxel against
about 0.09 for characters), so the game draws them at BOT_SCALE (2/3) next
to a person. Each faces +x like the characters, feet (or glow) at z=0.

  vx_bot_tink   squat workshop barrel on three stubby legs, periscope eye on
                a stalk, a little tool arm and a hazard band. ~0.9 m tall.
  vx_bot_rollo  rolling ball with a wide teal band, a small flat-topped head
                with one big round lens and two whisker antennae. ~0.7 m.
  vx_bot_glim   hovering lantern: two little arms, a glowing face screen and
                a soft glow underneath. Navy and gold. ~0.8 m.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
BOT_M = 0.06          # metres per voxel
BOT_SCALE = 2.0 / 3.0  # game draw scale beside a 1.8 m person


def _angle_band(m, z0, z1, n, a, b):
    """Paint the outer shell of layers z0..z1-1 in n alternating wedges."""
    X, Y = K.xy(m)
    ang = np.arctan2(Y, X)
    sel = (np.floor((ang + math.pi) / math.tau * n) % 2) == 0
    for z in range(z0, z1):
        s = m.g[:, :, z] != 0
        shell = s & ~K.erode(s, 1)
        m.g[shell & sel, z] = M[a]
        m.g[shell & ~sel, z] = M[b]


def _shell(m, z0, z1, mat):
    KI.shell_paint(m, z0, z1, mat)


def _face_disc(m, cx, cz, r, mat):
    """Paint a round patch on the camera side (-y) of whatever is there."""
    x, y, z = m._grid()
    m.fill((np.hypot(x - cx, z - cz) < r) & (y < -1.5), mat, only_solid=True)


# ================================================================ Tink


def build_tink():
    """Workshop barrel on a tripod of stubby legs: periscope eye on a stalk,
    a tool arm on the camera side (-y), a hazard band round the waist."""
    m = V.Model(14, 14, 16)
    L = KL.Lights()
    # three stubby legs: one at the back, two splayed forward
    for a in (math.pi, math.pi / 3.0, -math.pi / 3.0):
        ux, uy = math.cos(a), math.sin(a)
        KL.line3(m, (ux * 2.5, uy * 2.5, 4.5), (ux * 4.6, uy * 4.6, 1.2), "gunmetal", r=0.7)
        fx, fy = ux * 5.0, uy * 5.0
        m.box(fx - 1.2, fy - 1.2, 0, fx + 1.2, fy + 1.2, 1, "gunmetal2")
        K.vox(m, ux * 3.6, uy * 3.6, 3, "steel")          # knee joint
    # barrel body
    m.cylinder((0, 0, 3.0), 4.6, 7.5, "z", "opt_yellow")
    _shell(m, 3, 5, "steel")                              # grey skirt
    _shell(m, 3, 4, "steel2")
    _angle_band(m, 5, 6, 18, "hazard_k", "opt_yellow2")   # hazard stripe
    _shell(m, 10, 11, "steel2")                           # top rim
    # domed grey lid
    m.ellipsoid((0, 0, 10.6), (4.0, 4.0, 1.8), "steel")
    m.ellipsoid((0, 0, 11.4), (2.2, 2.2, 1.2), "white2")
    # periscope stalk and eye
    m.cylinder((-0.5, 0, 11.0), 0.8, 2.6, "z", "steel2")
    m.box(-2, -1.5, 13, 2.5, 1.5, 15.5, "gunmetal")
    m.box(-2, -1.5, 15, 2.5, 1.5, 15.5, "steel")
    m.box(2.5, -1.5, 13, 3.4, 1.5, 15.5, "dark")          # lens hood
    L.add(m, 3.0, -0.5, 14, "lamp_amber")
    L.add(m, 3.0, 0.5, 14, "lamp_amber")
    K.vox(m, -2.4, 0.0, 15, "lamp_red")                   # a little tail light
    # front panel: a grille and two status pips
    m.box(4.0, -1.5, 7.5, 4.6, 1.5, 9.5, "gunmetal2")
    L.add(m, 4.4, -1.0, 8, "lamp_green")
    L.add(m, 4.4, 1.0, 8, "lamp_amber")
    # tool arm on the -y side: shoulder, forearm, a two-prong gripper
    m.box(-0.5, -5.5, 7, 1.5, -4.0, 9, "gunmetal")
    KL.line3(m, (1.0, -5.2, 7.5), (4.2, -5.6, 6.0), "steel", r=0.6)
    m.box(4.0, -6.2, 5.5, 5.0, -5.0, 6.5, "gunmetal2")
    m.box(5.0, -6.5, 5.0, 6.0, -6.0, 6.0, "steel")
    m.box(5.0, -5.2, 5.0, 6.0, -4.7, 6.0, "steel")
    # a little tool rack on the back (+y side, out of view, keeps the shape)
    m.box(-2.5, 4.0, 6, 0.5, 5.2, 9, "steel2")
    L.finish(m, beacon=False)
    m.extra["facing"] = "+x"
    m.extra["eye_z"] = 14
    return m


# ================================================================ Rollo


def build_rollo():
    """Rolling ball body with a wide teal band; a little flat-topped head on
    top with one big round lens and two whisker antennae."""
    m = V.Model(12, 12, 14)
    L = KL.Lights()
    m.ellipsoid((0, 0, 4.8), (4.9, 4.9, 4.8), "helix_white")
    # the wide band round the middle, with darker trim lines
    _shell(m, 3, 7, "teal")
    _shell(m, 3, 4, "teal2")
    _shell(m, 6, 7, "teal2")
    # panel circles on the ball (camera side) and a ring on top
    _face_disc(m, -1.8, 8.0, 1.3, "helix_white2")
    _face_disc(m, 2.0, 1.8, 1.0, "helix_white2")
    _face_disc(m, 1.8, 4.8, 0.9, "teal_glow_dim")
    m.paint_top(K.disc_mask(m, 0, 0, 2.6, 3.4), "helix_white2")
    # neck ring
    m.cylinder((0, 0, 9.0), 1.4, 0.8, "z", "gunmetal")
    # small flat-topped head
    KI.round_box(m, -2.0, -1.5, 9.5, 1.5, 1.5, 12, "helix_white")
    m.paint_top(K.rect_mask(m, -2.0, -0.5, 1.5, 0.5), "teal")
    # one big round lens on the front (+x)
    m.cylinder((1.5, 0, 10.6), 1.5, 1.2, "x", "dark")
    m.cylinder((2.4, 0, 10.6), 0.8, 0.5, "x", "cyan")
    L.add(m, 2.5, 0.0, 10, "cyan")
    # whisker antennae
    for s in (-1, 1):
        KL.line3(m, (-1.0, s * 1.0, 12.0), (-2.2, s * 3.0, 13.6), "steel")
        K.vox(m, -2.2, s * 3.0, 13, "lamp_red" if s < 0 else "teal_glow")
    L.finish(m, beacon=False)
    m.extra["facing"] = "+x"
    m.extra["eye_z"] = 10
    return m


# ================================================================ Glim


def build_glim():
    """Hovering lantern: a navy body in a gold frame, a gold cap with a ring
    on top, a glowing face screen on the front, two little arms and a soft
    glow underneath (the game lifts it off the floor and adds a light)."""
    m = V.Model(12, 12, 15)
    L = KL.Lights()
    # glow emitter and the gold base cone
    m.cylinder((0, 0, 0.0), 1.3, 1.0, "z", "teal_glow")
    m.cylinder((0, 0, 1.0), 1.8, 2.2, "z", "corv_gold", r2=3.6)
    # body: an octagonal lantern
    oct_ = KI.octagon(0, 0, 4.0)
    m.polygon(oct_, 3, 10, "corv_navy")
    _shell(m, 3, 4, "corv_gold")
    _shell(m, 9, 10, "corv_gold")
    # gold frame ribs at the octagon corners
    for (px, py) in oct_:
        KL.line3(m, (px * 0.92, py * 0.92, 3.0), (px * 0.92, py * 0.92, 9.5), "corv_gold2")
    # cap and the carry ring on top
    m.cylinder((0, 0, 10.0), 3.8, 2.0, "z", "corv_navy2", r2=1.8)
    m.cylinder((0, 0, 11.8), 1.2, 0.8, "z", "corv_gold2")
    KI.ring_xz(m, 0, 13.4, 0.9, 1.9, -0.5, 0.5, "corv_gold")
    # face screen on the front (+x): two eyes and a smile
    m.box(3.2, -2.5, 4.5, 4.2, 2.5, 8.5, "dark")
    L.add(m, 4.0, -1.0, 7, "teal_glow")
    L.add(m, 4.0, 1.0, 7, "teal_glow")
    for (yy, zz) in ((-1.5, 5), (-0.5, 5), (0.5, 5), (1.5, 5)):
        K.vox(m, 4.0, yy, zz, "teal_glow_dim")
    K.vox(m, 4.0, -2.0, 6, "teal_glow_dim")
    K.vox(m, 4.0, 2.0, 6, "teal_glow_dim")
    # two little arms with gold hands
    for s in (-1, 1):
        KL.line3(m, (0.5, s * 3.8, 7.0), (1.8, s * 5.0, 5.0), "corv_navy2", r=0.6)
        m.box(1.4, s * 5.0 - 0.6, 4.0, 2.6, s * 5.0 + 0.6, 5.0, "corv_gold")
    L.finish(m, beacon=False)
    m.extra["facing"] = "+x"
    m.extra["eye_z"] = 7
    m.extra["hover"] = True
    return m


MODELS = {
    "vx_bot_tink": build_tink,
    "vx_bot_rollo": build_rollo,
    "vx_bot_glim": build_glim,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_bot_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"],
              "~%.2f m tall" % (int(np.max(m.heights())) * BOT_M))


if __name__ == "__main__":
    main()
