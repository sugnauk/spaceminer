"""Galaxy at Large v0.84 GROUND VEHICLES: the rover your L hull carries down
to a planet site.

Run from the repo root:
    python3 art/voxel/pipeline/ground_vehicles.py [names...] [--fast]

  vx_veh_rover   the Burro ground rover (Rustbanner Works): a squat
                 six-wheel buggy with an open roll cage over one seat, an
                 ore hopper behind it and a folding mining arm out front
                 with a cutter head. Faces +x, like every model.

Same grain as the characters (1.5 world units per voxel), so a person in
the seat reads at the right size.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402


def build_rover():
    """Six-wheel rover: chassis, cage, seat, hopper, arm."""
    m = V.Model(34, 22, 15)
    # six fat wheels, three a side, sitting below the chassis
    for wx in (-10.0, -1.0, 8.0):
        for side in (-1, 1):
            cy = side * 8.0
            y0 = cy - 2.5 if side < 0 else cy - 0.5
            m.cylinder((wx, y0, 4.0), 3.8, 3.0, "y", "dark")         # tyre
            m.cylinder((wx, y0 - 0.2, 4.0), 1.6, 3.4, "y", "gunmetal2")  # hub
            K.vox(m, wx + 0.5, cy + side * 1.6, 4, "steel")
    # chassis tub
    m.box(-13, -6, 3, 11, 6, 6, "gunmetal")
    m.box(-12, -6, 6, 10, 6, 7, "orange")                         # body panels
    m.box(-12, -6, 6, 10, -5, 7, "orange2")
    m.box(-12, 5, 6, 10, 6, 7, "orange2")
    m.box(9, -5, 6, 12, 5, 8, "orange")                           # nose
    m.box(11, -5, 6, 12, 5, 7, "hazard")                          # bumper stripe
    m.box(11, -5, 7, 12, -4, 7, "hazard_k")
    m.box(11, 4, 7, 12, 5, 7, "hazard_k")
    K.vox(m, 12.5, -3.5, 7, "lamp_white")                         # headlamps
    K.vox(m, 12.5, 3.5, 7, "lamp_white")
    # mudguards over the wheels
    for wx in (-10.0, -1.0, 8.0):
        for side in (-1, 1):
            y0, y1 = (side * 9.5 - 1.5, side * 9.5 + 1.5) if side > 0 else (side * 9.5 - 1.5, side * 9.5 + 1.5)
            m.box(wx - 3.5, min(y0, y1), 7, wx + 3.5, max(y0, y1), 8, "orange2")
    # cockpit: a deck, one seat, a dash
    m.box(-4, -4, 7, 6, 4, 7, "deck2")
    m.box(-3, -2, 8, 0, 2, 9, "dark")                             # seat
    m.box(-4, -2, 8, -3, 2, 12, "dark")                           # seat back
    m.box(4, -3, 8, 6, 3, 10, "gunmetal2")                        # dash
    K.vox(m, 5.5, -1.5, 10, "lamp_green")
    K.vox(m, 5.5, 1.5, 10, "cyan")
    # roll cage: four posts and a hoop over the seat
    for px, py in ((-5, -5), (-5, 5), (5, -5), (5, 5)):
        m.box(px, py, 7, px + 0.9, py + 0.9, 13, "steel")
    m.box(-5, -5, 13, 6, -4, 14, "steel2")
    m.box(-5, 5, 13, 6, 6, 14, "steel2")
    m.box(-5, -5, 13, -4, 6, 14, "steel2")
    m.box(5, -5, 13, 6, 6, 14, "steel2")
    K.vox(m, 5.5, -4.5, 14, "lamp_amber")                         # beacon
    # ore hopper behind the seat
    m.box(-13, -5, 7, -6, 5, 11, "rust")
    m.box(-12, -4, 11, -7, 4, 11, "ore_grey")                     # ore heaped inside
    m.box(-13, -5, 11, -6, -5, 11, "rust2")
    m.box(-13, 5, 11, -6, 5, 11, "rust2")
    m.box(-13, -1, 8, -13, 1, 9, "stencil")
    K.vox(m, -13.5, -4.5, 8, "lamp_red")                          # tail lights
    K.vox(m, -13.5, 4.5, 8, "lamp_red")
    # mining arm, folded forward over the nose, cutter head at the tip
    m.box(6, 2, 8, 8, 4, 10, "gunmetal")                          # shoulder
    m.box(7, 2.5, 10, 14, 3.5, 11, "steel")                       # boom
    m.box(13, 2, 9, 16, 4, 11, "gunmetal2")                       # head housing
    K.vox(m, 16.5, 3.0, 10, "laser")                              # cutter emitter
    K.vox(m, 16.5, 3.0, 9, "laser")
    m.anchor("arm", 16.5, 3.0, 10)
    m.anchor("seat", -1.5, 0.0, 9)
    return m


MODELS = {
    "vx_veh_rover": build_rover,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
