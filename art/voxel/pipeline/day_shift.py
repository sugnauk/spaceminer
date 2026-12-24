"""Galaxy at Large: what people at a station leave about as their day goes by
(stations/day_shift.gd):

  vx_ds_closed    the board a shopkeeper stands in the doorway when they lock
                  up: CLOSED in red light, amber lamps down its sides
  vx_ds_crate     the crate dock hands carry (as the one in their arms,
                  folk.py _held "carry"), put down
  vx_ds_pallet    what they stack them on, one at each end of the job

Run from the repo root:
    python3 art/voxel/pipeline/day_shift.py [--fast]

Sizes are world voxels (finer.py); south (-y) faces the camera.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import finer as V  # noqa: E402
import shop_signs as S  # noqa: E402


def closed():
    w, h = 30, 14
    m = V.Model(w + 6, 8, h + 2)
    for s in (-1, 1):                                        # feet
        x = s * w * 0.36
        m.block(x - 1.4, -3.5, 0, x + 1.4, 3.5, 1.2, "gunmetal2", 0.5)
        m.block(x - 0.9, -0.9, 1, x + 0.9, 0.9, 5, "steel2", 0.3)
    m.block(-w / 2, -1.5, 4, w / 2, 1.5, h, "umbra_black", 1.0)
    for z0, z1 in ((4, 5), (h - 1, h)):
        m.box(-w / 2, -2, z0, w / 2, 1.5, z1, "gunmetal2")
    for s in (-1, 1):
        m.box(s * (w / 2 - 0.5) - 0.5, -2, 4, s * (w / 2 - 0.5) + 0.5, 1.5, h, "gunmetal2")
        m.box(s * (w / 2 - 2) - 0.5, -2, 6.5, s * (w / 2 - 2) + 0.5, -1, h - 2.5, "lamp_amber")
    a, _ = S.fit("CLOSED", w - 7, 6)
    S.letters(m, a, 0, 6, -1.5, 0.5, "red_glow")
    m.soft = False
    return S.lean(m, w, h)


def crate():
    m = V.Model(9, 9, 6)
    m.block(-2.5, -3.5, 0, 2.5, 3.5, 4.5, "fabric_oat2", 0.6)
    m.box(-2.5, -3.5, 1.5, 2.5, 3.5, 2, "orange", only_solid=True)
    m.box(-0.5, -3.5, 0, 0, 3.5, 4.5, "wood_warm", only_solid=True)
    m.box(-2, -1.5, 4, 1, 0.5, 4.5, "white", only_solid=True)
    return m


def pallet():
    m = V.Model(26, 20, 4)
    for x in (-9, 0, 9):
        m.block(x - 1.5, -8, 0, x + 1.5, 8, 1.5, "gunmetal2", 0.3)
    m.block(-12, -9, 1.5, 12, 9, 2.5, "steel2", 0.6)
    for y in (-7.5, 7):
        m.box(-11, y, 2, 11, y + 0.5, 2.5, "lamp_amber")
    for k in range(5):
        m.box(-10 + k * 4.5, -5.5, 2, -9 + k * 4.5, 5.5, 2.5, "gunmetal")
    return m


def main():
    fast = "--fast" in sys.argv
    for name, build in (("closed", closed), ("crate", crate), ("pallet", pallet)):
        build().export("vx_ds_" + name, blend=not fast, preview=not fast)
        print("vx_ds_" + name)


if __name__ == "__main__":
    main()
