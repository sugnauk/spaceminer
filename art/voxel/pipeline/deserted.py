"""Galaxy at Large: DESERTED STATION kit (stations/site_power.gd). The
power plant of a dead ring station: the breaker you throw to bring it back,
the blast doors that seal sections while it is down, and the sentry turrets
that wake when it comes back on.

Run from the repo root:
    python3 art/voxel/pipeline/deserted.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; the camera sees top faces and SOUTH (-y) faces.

vx_ds_breaker       breaker cabinet against a back wall: lever down, red
                    fault lamp, switch rows dark
vx_ds_breaker_on    the same thrown: lever up, green lamps, amber switches
vx_ds_door_ew       one tile of a sealed blast door across a north-south
                    corridor (16 wide): heavy slab, hazard chevrons, a red
                    lamp on top
vx_ds_door_ns       the same across an east-west corridor (16 deep)
vx_ds_turret_base   sentry turret pedestal bolted to the deck, hazard ring
vx_ds_turret_head   the gun head, faces +x: twin barrels, red eye lit
vx_ds_turret_off    the gun head asleep: the eye dark
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

DOOR_H = 18


def build_breaker(on=False):
    """Breaker cabinet: steel box against the wall, an open door showing two
    rows of switches, a big throw lever on the side and a status lamp."""
    m = V.Model(16, 8, 22)
    L = KL.Lights()
    m.box(-7, -1, 0, 7, 4, 2, "gunmetal2")           # plinth
    m.box(-7, -1, 2, 7, 4, 19, "steel2")             # cabinet
    m.box(-6, -2, 3, 5, -1, 17, "dark")              # the open front
    m.box(-7, -1, 19, 7, 4, 20, "gunmetal")
    m.box(-7, -2, 2, -6, -1, 19, "gunmetal")         # frame
    m.box(5, -2, 2, 6, -1, 19, "gunmetal")
    m.box(-6, -2, 17, 5, -1, 18, "hazard")
    # switch rows
    for z in (6, 11):
        for x in range(-5, 5, 2):
            if on:
                L.add(m, x + 0.5, -2.5, z, "lamp_amber")
            else:
                m.box(x, -3, z, x + 1, -2, z + 1, "white2")
    # conduit up into the wall
    m.box(-3, 1, 20, -1, 3, 22, "gunmetal2")
    m.box(1, 1, 20, 3, 3, 22, "gunmetal2")
    # the lever on the east side: down when off, up when thrown
    m.box(6, 0, 8, 8, 3, 12, "gunmetal")
    if on:
        m.box(7, 1, 12, 8, 2, 19, "steel")
        m.box(6, 0, 18, 8, 3, 20, "hazard")
    else:
        m.box(7, -3, 9, 8, 0, 11, "steel")
        m.box(6, -5, 8, 8, -3, 12, "hazard")
    # status lamp
    L.add(m, -4.5, -2.5, 15, "lamp_green" if on else "lamp_red")
    L.add(m, -3.5, -2.5, 15, "lamp_green" if on else "lamp_red_dim")
    L.finish(m, beacon=False)
    return m


def build_door(along="x"):
    """One tile of a blast door: a heavy slab, chevrons across its foot, a
    seam down the middle and a red lamp on top."""
    if along == "x":
        m = V.Model(16, 6, DOOR_H + 2)
        x0, x1, y0, y1 = -8, 8, -3, 3
    else:
        m = V.Model(6, 16, DOOR_H + 2)
        x0, x1, y0, y1 = -3, 3, -8, 8
    L = KL.Lights()
    m.box(x0, y0, 0, x1, y1, DOOR_H, "war_gun")
    if along == "x":
        m.box(x0, y0 + 1, 0, x1, y1 - 1, DOOR_H, "war_gun2")
        m.box(x0, y0, 0, x1, y0 + 1, DOOR_H, "war_gun")
        for x in range(x0, x1, 4):
            m.box(x, y0 - 0, 1, x + 2, y0 + 1, 5, "hazard")
            m.box(x + 2, y0, 1, x + 4, y0 + 1, 5, "hazard_k")
        m.box(x0, y0, 10, x1, y0 + 1, 11, "gunmetal2")
        L.add(m, 0.5, 0.5, DOOR_H, "lamp_red")
    else:
        m.box(x0 + 1, y0, 0, x1 - 1, y1, DOOR_H, "war_gun2")
        for y in range(y0, y1, 4):
            m.box(x0, y, 1, x1, y + 2, 5, "hazard")
            m.box(x0, y + 2, 1, x1, y + 4, 5, "hazard_k")
        m.box(x0, y0, 0, x1, y0 + 1, DOOR_H, "war_gun")
        L.add(m, 0.5, 0.5, DOOR_H, "lamp_red")
    # chevrons across the top, the face the camera sees most of
    import numpy as np
    xs, ys = m.xy()
    band = ((np.floor(xs + ys) // 3) % 2 == 0)
    inside = _rect(m, x0, y0, x1, y1)
    m.paint_top(inside & band, "hazard")
    m.paint_top(inside & ~band, "hazard_k")
    L.finish(m, beacon=False)
    return m


def _rect(m, x0, y0, x1, y1):
    import numpy as np
    mask = np.zeros((m.sx, m.sy), dtype=bool)
    xs, ys = m.xy()
    mask[(xs >= x0) & (xs < x1) & (ys >= y0) & (ys < y1)] = True
    return mask


def build_turret_base():
    """Sentry pedestal: a squat stepped column on a bolted foot ring."""
    m = V.Model(14, 14, 10)
    m.cylinder((0, 0, 0), 6.5, 2, "z", "gunmetal2")
    m.cylinder((0, 0, 1), 6.5, 1, "z", "hazard")
    m.cylinder((0, 0, 2), 4.5, 4, "z", "steel2")
    m.cylinder((0, 0, 6), 3.0, 4, "z", "steel")
    for (x, y) in ((-5, -1), (4, -1), (-1, -5), (-1, 4)):
        m.box(x, y, 2, x + 1, y + 1, 3, "steel")
    return m


def build_turret_head(lit=True):
    """Gun head facing +x: an armoured box, twin barrels, a sensor eye."""
    m = V.Model(20, 12, 8)
    L = KL.Lights()
    m.box(-5, -4, 0, 4, 4, 6, "steel")
    m.box(-6, -3, 1, -5, 3, 5, "gunmetal2")          # back plate
    m.box(-4, -5, 1, 3, -4, 5, "steel2")             # side armour
    m.box(-4, 4, 1, 3, 5, 5, "steel2")
    m.box(-4, -5, 2, 3, -4, 3, "hazard")
    m.box(-4, 4, 2, 3, 5, 3, "hazard")
    m.box(-5, -4, 5, 4, 4, 6, "steel2")
    m.box(-1, -4, 5, 1, 4, 6, "hazard")
    for y in (-3, 1):
        m.box(4, y, 2, 10, y + 2, 4, "gunmetal2")    # barrels
        m.box(9, y, 2, 10, y + 2, 4, "dark")
    if lit:
        L.add(m, 4.5, -0.5, 4, "lamp_red")
        L.add(m, 4.5, 0.5, 4, "lamp_red")
    else:
        m.box(4, -1, 3, 5, 1, 5, "dark")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_ds_breaker": KR.finished(lambda: build_breaker(False), seed=401, dapple=0.15, nick=0.03, shade=0.4),
    "vx_ds_breaker_on": KR.finished(lambda: build_breaker(True), seed=401, dapple=0.15, nick=0.03, shade=0.4),
    "vx_ds_door_ew": KR.finished(lambda: build_door("x"), seed=402, dapple=0.12, nick=0.03, shade=0.4),
    "vx_ds_door_ns": KR.finished(lambda: build_door("y"), seed=403, dapple=0.12, nick=0.03, shade=0.4),
    "vx_ds_turret_base": KR.finished(build_turret_base, seed=404, dapple=0.12, nick=0.03, shade=0.4),
    "vx_ds_turret_head": KR.finished(lambda: build_turret_head(True), seed=405, dapple=0.1, nick=0.02, shade=0.4),
    "vx_ds_turret_off": KR.finished(lambda: build_turret_head(False), seed=405, dapple=0.1, nick=0.02, shade=0.4),
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_ds_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
