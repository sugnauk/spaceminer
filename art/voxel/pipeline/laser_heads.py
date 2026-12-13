"""Mining laser heads: the turret-mounted emitter on the ship's mining
hardpoint. One model per head style; the game picks the style from the
fitted weapon (godot/src/art/mining_fx.gd HEADS) and turns the head to track
the rock being mined.

  vx_lhead_lens    starter mining laser: compact drum, short barrel, lens
  vx_lhead_coil    heavy laser / drill heads: long barrel in copper coils, twin capacitors
  vx_lhead_lance   thermal / void lance: long thin barrel with radiator fins
  vx_lhead_nozzle  plasma cutter: fat flared nozzle with a molten throat
  vx_lhead_tri     pulse laser: three short barrels on one cradle
  vx_lhead_array   industrial cutter: wide flat head, three fanned emitters
  vx_lhead_prism   piercing / chain beam: a crystal prism held in a yoke
  vx_lhead_grav    graviton disruptor: ring emitter on twin arms
  vx_lhead_mortar  seismic charges: launcher box with a row of tubes

Every head faces +x; the grid centre is the turret pivot. Anchors (game px):
  tip    beam origin(s) at the barrel mouth
  vents  heat vents that glow while the beam runs hot
  coils  capacitor lamps that charge as the beam spools up

Run: python3 art/voxel/pipeline/laser_heads.py [--fast] [names...]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import voxlib as V  # noqa: E402
import kit_ships as K  # noqa: E402
from kit_hulls import blk  # noqa: E402


def base(m, r=4.2, top=3):
    """Turret ring: gunmetal drum with an orange safety band and a hazard collar."""
    m.cylinder((0, 0, 0), r, top - 0.01, "z", "gunmetal")
    m.cylinder((0, 0, top - 1), r - 0.6, 1, "z", "orange")
    m.cylinder((0, 0, top), r - 1.4, 1, "z", "steel")
    for a, b in ((r - 0.6, 0.6), (-(r - 0.6), 0.6)):
        K.v(m, 0, a, top - 1, "hazard_k")


def barrel(m, x0, length, zc, r, y=0.0, mat="steel", rim="gunmetal2", lens="laser"):
    m.cylinder((x0, y, zc), r, length, "x", mat)
    m.cylinder((x0 + length - 1, y, zc), r + 0.45, 1.0, "x", rim)
    m.cylinder((x0 + length, y, zc), max(0.6, r - 0.5), 0.6, "x", lens)
    m.anchor("tip", x0 + length + 0.6, y)


def lens():
    m = V.Model(16, 12, 8)
    base(m)
    # housing: a squat drum with a white armour cap
    blk(m, -3.5, 2.5, -3, 3, 3, 6, "white")
    blk(m, -3.5, 2.5, -3, 3, 6, 6.9, "white2")
    blk(m, -3.5, -2.5, -2, 2, 4, 6, "gunmetal")
    K.v(m, -3, -2.5, 6, "orange")
    K.v(m, -3, 2.5, 6, "orange")
    barrel(m, 2.5, 4.0, 4.5, 1.4)
    m.anchor("coils", -1, 3.2)
    m.anchor("vents", -3.2, 0)
    return m


def coil():
    m = V.Model(22, 14, 9)
    base(m, 4.6)
    blk(m, -5, 3, -3.5, 3.5, 3, 7, "gunmetal")
    blk(m, -4.5, 2.5, -3, 3, 7, 7.9, "white")
    K.stripes(m, -4.5, -3, 2.5, 3, "white", "orange", axis="x", period=2)
    # twin capacitor cells on the flanks
    for s in (1, -1):
        blk(m, -4, 1, 3.5 * s - (0 if s > 0 else 1.6), 3.5 * s + (1.6 if s > 0 else 0), 3, 6, "white2")
        K.v(m, -1.5, 4.3 * s, 6, "tractor")
        m.anchor("coils", -1.5, 4.3 * s)
    barrel(m, 3, 7.0, 5, 1.6)
    for x in (4.5, 6.5, 8.5):
        m.cylinder((x, 0, 5), 2.3, 0.9, "x", "copper")
    m.anchor("vents", -4.8, 0)
    return m


def lance():
    m = V.Model(28, 12, 8)
    base(m, 4.0)
    blk(m, -4, 3, -2.6, 2.6, 3, 6.5, "white")
    blk(m, -4, -1, -2.6, 2.6, 6.5, 7.4, "orange")
    barrel(m, 3, 10.0, 4.8, 1.1, mat="gunmetal", rim="steel2")
    # radiator fins along the barrel
    for x in (4, 6, 8):
        blk(m, x, x + 0.9, -2.8, 2.8, 4, 5.6, "radiator")
        m.anchor("vents", x + 0.5, 2.4)
        m.anchor("vents", x + 0.5, -2.4)
    m.anchor("coils", -2.5, 0)
    return m


def nozzle():
    m = V.Model(20, 14, 9)
    base(m, 4.6)
    blk(m, -5, 2, -3.5, 3.5, 3, 7, "orange")
    blk(m, -5, 2, -3.5, 3.5, 7, 7.9, "orange2")
    blk(m, -4.5, -2, -2.5, 2.5, 7, 8.5, "gunmetal")
    # flared plasma nozzle
    m.cylinder((2, 0, 5), 1.8, 6.0, "x", "gunmetal", r2=3.2)
    m.cylinder((7.5, 0, 5), 3.3, 0.8, "x", "steel2")
    m.cylinder((8.2, 0, 5), 2.2, 0.5, "x", "molten")
    m.anchor("tip", 8.8, 0)
    m.anchor("vents", -4.5, 3)
    m.anchor("vents", -4.5, -3)
    m.anchor("coils", 0, 3.6)
    return m


def tri():
    m = V.Model(20, 14, 8)
    base(m, 4.4)
    blk(m, -4, 2.5, -4, 4, 3, 6.5, "white")
    blk(m, -4, 2.5, -4, 4, 6.5, 7.2, "gunmetal2")
    for y, ln in ((-2.4, 5.0), (0, 6.0), (2.4, 5.0)):
        barrel(m, 2.5, ln, 4.6, 0.95, y=y)
    m.anchor("coils", -2, 4.3)
    m.anchor("coils", -2, -4.3)
    m.anchor("vents", -3.8, 0)
    return m


def array():
    m = V.Model(18, 20, 8)
    base(m, 4.4)
    blk(m, -3.5, 2.5, -8, 8, 3, 5.5, "gunmetal")
    blk(m, -3.5, 2.0, -7.5, 7.5, 5.5, 6.4, "white")
    K.hazard(m, -3.5, -8, -2.5, 8, period=2)
    for y in (-6, 0, 6):
        barrel(m, 2.5, 3.0 if y else 4.0, 4.3, 1.1, y=y)
    m.anchor("vents", -1, 7.5)
    m.anchor("vents", -1, -7.5)
    m.anchor("coils", -2, 0)
    return m


def prism():
    m = V.Model(20, 14, 10)
    base(m, 4.2)
    blk(m, -4, 1, -2.5, 2.5, 3, 6, "white")
    # yoke arms holding the crystal
    for s in (1, -1):
        blk(m, 0, 6, 3 * s - (0 if s > 0 else 1), 3 * s + (1 if s > 0 else 0), 3, 7, "gunmetal")
    m.ellipsoid((4, 0, 5), (2.6, 2.2, 2.6), "crystal")
    m.ellipsoid((4, 0, 5), (1.2, 1.0, 1.2), "laser")
    barrel(m, 6.3, 1.5, 5, 0.8, lens="laser")
    m.anchor("coils", 4, 0)
    m.anchor("vents", -3.5, 0)
    return m


def grav():
    m = V.Model(20, 16, 10)
    base(m, 4.6)
    blk(m, -4.5, 1, -3, 3, 3, 6.5, "white")
    for s in (1, -1):
        blk(m, 0, 5, 3 * s - (0 if s > 0 else 1.2), 3 * s + (1.2 if s > 0 else 0), 4, 5.5, "gunmetal")
    # vertical emitter ring facing +x
    import numpy as np
    x, y, z = m._grid()
    d = np.sqrt(y ** 2 + (z - 5.5) ** 2)
    m.fill((np.abs(x - 6) <= 0.8) & (d <= 4.3) & (d >= 2.6), V.M["teal"])
    m.fill((np.abs(x - 6) <= 0.5) & (d < 1.2), V.M["teal_glow"])
    m.anchor("tip", 7, 0)
    m.anchor("coils", 6, 3.4)
    m.anchor("coils", 6, -3.4)
    m.anchor("vents", -4, 0)
    return m


def mortar():
    m = V.Model(18, 16, 9)
    base(m, 4.6)
    blk(m, -4, 4, -5, 5, 3, 7.5, "gunmetal")
    blk(m, -4, 4, -5, 5, 7.5, 8.2, "orange")
    for y in (-3, 0, 3):
        m.cylinder((4, y, 5.5), 1.2, 1.5, "x", "dark")
        K.v(m, 5, y, 5, "hazard")
        m.anchor("tip", 5.5, y)
    K.hazard(m, -4, -5, -3, 5, period=2)
    m.anchor("coils", -1, 5.2)
    m.anchor("vents", -3.5, 0)
    return m


MODELS = {"vx_lhead_lens": lens, "vx_lhead_coil": coil, "vx_lhead_lance": lance,
          "vx_lhead_nozzle": nozzle, "vx_lhead_tri": tri, "vx_lhead_array": array,
          "vx_lhead_prism": prism, "vx_lhead_grav": grav, "vx_lhead_mortar": mortar}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print("%-18s %dx%dx%d, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, m.heights().max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
