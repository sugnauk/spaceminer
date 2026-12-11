"""Beltbreaker megastructure pieces (voxel). Run from the repo root:

    python3 art/voxel/pipeline/megas.py [--fast]

vx_mega_gate_seg  one arc segment of the interplanetary logistics gate; the
                  game rings 24 of them (radius 130 px), rotated so +x runs
                  along the ring and +y points out from its centre.
vx_mega_ring_seg  one module of the planetary industrial ring: a habitat /
                  factory block on a rail with conveyor and lights.
The orbital shipyard and grand refinery complex reuse the building models.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402


def gate_seg():
    m = V.Model(24, 14, 14)
    x, y = m.xy()
    # gunmetal truss core, white armour shell, orange end collars
    m.box(-12, -5, 0, 12, 5, 7, "gunmetal")
    m.box(-11, -4.5, 7, 11, 4.5, 10, "white")
    m.box(-12, -5.5, 2, -9, 5.5, 11, "orange")
    m.box(9, -5.5, 2, 12, 5.5, 11, "orange")
    m.paint_top((np.abs(x + 10.5) < 1.5) & (np.abs(y) < 5.5) & (np.mod(np.floor(y + m.cy), 2) == 0), "orange2")
    m.paint_top((np.abs(x - 10.5) < 1.5) & (np.abs(y) < 5.5) & (np.mod(np.floor(y + m.cy), 2) == 0), "orange2")
    # field coil: a cyan band on the inner face (-y) and coil windings on top
    m.box(-8, -7, 1, 8, -5, 8, "tractor")
    for cx in range(-7, 8, 2):
        m.box(cx, -5, 10, cx + 1, 5, 11, "copper")
    m.box(-8, -1, 10, 8, 1, 11.5, "tractor_dim")
    # outer face: radiator fins and a lamp
    for cx in range(-7, 8, 3):
        m.box(cx, 5, 1, cx + 1, 7, 8, "radiator")
    m.box(-0.5, 6, 8, 0.5, 7, 9, "lamp_amber")
    m.anchor("coil", 0, -6)
    m.anchor("lights", 0, 6.5)
    return m


def ring_seg():
    m = V.Model(34, 26, 24)
    x, y = m.xy()
    # rail / deck
    m.box(-17, -5, 0, 17, 5, 4, "gunmetal")
    m.box(-17, -4, 4, 17, -2, 5, "hazard")
    m.paint_top((np.abs(y + 3) < 1) & (np.mod(np.floor(x + m.cx), 4) < 2), "hazard_k")
    # habitat block with lit windows
    m.box(-13, -1, 4, 3, 11, 16, "white")
    m.box(-13, 8, 4, 3, 11, 17, "orange")
    for cx in range(-12, 3, 2):
        m.box(cx, 0.5, 12, cx + 1, 2, 14, "window_dim")
    # factory hall with saw-tooth roof
    m.box(4, -11, 4, 16, 3, 13, "white2")
    for k, cx in enumerate(range(4, 16, 3)):
        m.box(cx, -11, 13, cx + 2, 3, 15, "steel")
        m.box(cx + 2, -11, 13, cx + 3, 3, 14, "lamp_amber")
    # stacks and conveyor
    m.cylinder((10, 7, 4), 2.2, 16, "z", "gunmetal")
    m.box(8.5, 5.5, 19, 11.5, 8.5, 20, "orange")
    m.box(-16, -11, 4, 3, -8, 6, "steel2")
    m.paint_top((y < -8) & (y > -11) & (x < 3) & (np.mod(np.floor(x + m.cx), 2) == 0), "ember")
    m.anchor("lights", -16, 4)
    m.anchor("lights", 16, 4)
    m.anchor("smoke", 10, 7)
    return m


def main():
    fast = "--fast" in sys.argv
    gate_seg().export("vx_mega_gate_seg", blend=not fast, preview=not fast)
    ring_seg().export("vx_mega_ring_seg", blend=not fast, preview=not fast)


if __name__ == "__main__":
    main()
