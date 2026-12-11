"""Racing drones for the drone racing mode (godot/src/race/).

  vx_race_drone          player livery (orange, white, gunmetal; blue engines)
  vx_race_rust           Rustbanner rival (ochre, olive, rust; green glow)
  vx_race_vharr          Vharr rival (red, black; red glow)
  vx_race_concord        Concord rival (ivory, gold; teal glow)

All four share one compact 26 x 22 hull: a short wedge body with a sensor eye
where a cockpit would be (every ship is a remote drone), two big rear
thrusters on short pylons, swept stub wings and a tall split tail, so the
silhouette reads from behind in the chase view.

Run: python3 art/voxel/pipeline/racers.py [--fast] [names...]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
from kit_hulls import blk  # noqa: E402
from hulls import sym  # noqa: E402

LIVERIES = {
    "vx_race_drone": {"hull": "white", "hull2": "white2", "accent": "orange", "frame": "gunmetal",
                      "frame2": "gunmetal2", "eye": "cyan", "eye_dim": "cyan_dim", "lamp": "lamp_blue"},
    "vx_race_rust": {"hull": "ochre", "hull2": "ochre2", "accent": "olive", "frame": "rust",
                     "frame2": "rust2", "eye": "green_glow", "eye_dim": "green_glow_dim", "lamp": "lamp_green"},
    "vx_race_vharr": {"hull": "red_dark", "hull2": "red2", "accent": "red", "frame": "dark",
                      "frame2": "gunmetal2", "eye": "red_glow", "eye_dim": "red_glow_dim", "lamp": "lamp_red"},
    "vx_race_concord": {"hull": "ivory", "hull2": "ivory2", "accent": "gold", "frame": "steel",
                        "frame2": "gold2", "eye": "teal_glow", "eye_dim": "teal_glow_dim", "lamp": "lamp_white"},
}


def racer(L):
    m = V.Model(26, 22, 10)
    x, y = m.xy()
    # Heights: belly 0..1, body 4, deck 5, sensor eye 6, pods 1..6, tail 9.
    body = [(-8, -2.6), (2, -3.2), (9, -1.6), (12, -0.5), (12, 0.5), (9, 1.6), (2, 3.2), (-8, 2.6)]
    m.polygon(body, 0, 1.9, L["frame"])
    m.polygon([(px * 0.97, py * 0.95) for px, py in body], 2, 3.9, L["hull"])
    fus = m.heights() > 0
    # taper the nose down to a wedge
    K.cut_above(m, fus & (x > 6), 3)
    K.cut_above(m, fus & (x > 9.5), 2)
    m.paint_top(fus & (x > 9.5), L["accent"])
    # raised spine deck with a centre stripe
    blk(m, -7, 4, -1.5, 1.5, 4, 5, L["hull2"])
    m.paint_top(C.poly2d(m, [(-7, -0.5), (4, -0.5), (4, 0.5), (-7, 0.5)]), L["accent"])
    # sensor eye instead of a cockpit
    blk(m, 4, 6.5, -1, 1, 3, 4.9, L["frame2"])
    K.v(m, 6, -0.5, 4, L["eye"])
    K.v(m, 6, 0.5, 4, L["eye"])
    K.v(m, 5, 0, 5, L["eye_dim"])
    for s in (1, -1):
        yc = 5.6 * s
        # big rear thruster pod on a short pylon
        m.cylinder((-11, yc, 3.0), 2.2, 11.0, "x", L["frame"])
        m.cylinder((-9, yc, 3.0), 2.5, 7.0, "x", L["hull"])
        m.cylinder((-5, yc, 3.0), 2.6, 1.2, "x", L["accent"])
        m.cylinder((-1.5, yc, 3.0), 2.0, 1.5, "x", L["frame2"], r2=1.4)
        K.paint(m, -6.5, yc + 1.2 * s, L["lamp"])
        blk(m, -7, -1, *sym(s, 2, 3.4), 1, 3.5, L["frame2"])
        # swept stub wing outboard of the pod
        wing = C.poly2d(m, C.mir([(-2, 7.6), (-6, 10.6), (-9, 10.6), (-8, 7.6)], s))
        C.layers(m, wing, 2, 3, L["hull"])
        m.paint_top(wing & (np.abs(y) > 9.6), L["accent"])
        # split tail fin, canted outward
        for k, (fa, fb) in enumerate(((-8, -3), (-8, -4), (-7.5, -5), (-7, -6))):
            blk(m, fa, fb, *sym(s, 1.6 + k * 0.5, 2.4 + k * 0.5), 5 + k, 6 + k,
                L["hull"] if k < 3 else L["accent"])
        # wingtip lamps
        K.v(m, -7.5, 10.2 * s, 3, "lamp_red" if s > 0 else "lamp_green")
        m.anchor("lights", -7.5, 10.2 * s)
    C.bells(m, -13, [(5.6, 3.0, 2.0), (-5.6, 3.0, 2.0)], length=2)
    m.anchor("muzzle", 12, 0)
    return m


MODELS = {n: (lambda L=L: racer(L)) for n, L in LIVERIES.items()}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-18s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
