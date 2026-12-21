"""Galaxy at Large: CARGO BAY kit (stations/home_base.gd build_cargo(),
careers/cargo_bay.gd). The base's cargo bay by the hangar: big storage
crates that stand on its floor grid, the drones that carry them, the cargo
control console and the grid's floor tile (floor not bought yet is the
hall's plain floor).

Run from the repo root:
    python3 art/voxel/pipeline/cargo.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; the camera sees top faces and SOUTH (-y) faces.

One bay grid cell is one floor tile, so a 1x1 crate is 15x15 voxels, a 1x2
crate 15x31 (long in y) and a 2x2 crate 31x31. Like the hold's crates
(ship_storage.py), the body is "orange" (the game's livery swap recolours
it for goods and contraband) with a "vein" label band the shader paints in
the tint index's colour: the ore's own colour for ore crates.

vx_cb_crate_1x1     a storage crate one cell big
vx_cb_crate_1x2     two cells, long north-south
vx_cb_crate_2x2     four cells, taller, with lifting lugs
vx_cb_drone         a cargo drone: four ducted rotors round a body with a
                    grab clamp under it (draw the crate under it)
vx_cb_console       the cargo control console: a pedestal with a tilted
                    screen (cyan) and status lamps
vx_cb_floor_cell    a grid cell of the bay floor: plate with amber corner
                    ticks
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import interior as I  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M


# ================================================================ crates


def _crate(sx, sy, h, lugs=False):
    m = V.Model(sx + 1, sy + 1, h + 2)
    hx, hy = sx / 2.0, sy / 2.0
    I._crate(m, -hx, -hy, 0, hx, hy, h, "orange", edge="gunmetal2", top="orange2")
    # ribs down the long sides
    X, Y = K.xy(m)
    ribs = (np.abs(((X + hx) % 5) - 2.5) < 0.6) & ((np.abs(Y + hy - 0.5) < 0.1) | (np.abs(Y - hy + 0.5) < 0.1))
    m.g[ribs, 1:h - 1] = M["orange2"]
    # the label band round the middle (ore colour / goods colour)
    zb = max(3, h // 2 - 1)
    KI.shell_paint(m, zb, zb + 3, "vein")
    corner = ((np.abs(X + hx - 0.5) < 0.1) | (np.abs(X - hx + 0.5) < 0.1)) & \
             ((np.abs(Y + hy - 0.5) < 0.1) | (np.abs(Y - hy + 0.5) < 0.1))
    m.g[corner, 0:h] = M["gunmetal2"]
    # lid: cross straps and a stencilled panel
    m.paint_top(K.rect_mask(m, -1, -hy + 1, 1, hy - 1), "gunmetal2")
    m.paint_top(K.rect_mask(m, -hx + 1, -1, hx - 1, 1), "gunmetal2")
    m.paint_top(K.rect_mask(m, -hx + 2, -hy + 2, -hx + 5, -hy + 4), "stencil")
    # a stencil on the south face
    m.box(hx - 5, -hy - 0.5, 2, hx - 2, -hy + 0.5, 3, "white")
    if lugs:
        for sx_ in (-1, 1):
            for sy_ in (-1, 1):
                m.box(sx_ * (hx - 3) - 1, sy_ * (hy - 3) - 1, h, sx_ * (hx - 3) + 1, sy_ * (hy - 3) + 1, h + 1, "steel2")
    return m


def build_crate_1x1():
    return _crate(15, 15, 11)


def build_crate_1x2():
    return _crate(15, 31, 11)


def build_crate_2x2():
    return _crate(31, 31, 15, lugs=True)


# ================================================================ drone


def build_drone():
    """A cargo drone seen from above: a white body, four ducted rotors on
    arms, a grab clamp hanging under it, nav lamps."""
    m = V.Model(24, 24, 8)
    L = KL.Lights()
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * 7.5, sy * 7.5
            m.box(min(0, cx), cy - 0.5, 4, max(0, cx), cy + 0.5, 5, "gunmetal")   # arm
            m.cylinder((cx, cy, 4), 4.2, 2, "z", "white2")                        # the duct
            m.cylinder((cx, cy, 4), 3.2, 3, "z", "empty")
            m.cylinder((cx, cy, 5), 3.0, 0, "z", "dark")                          # the blur of the blades
            m.box(cx - 0.5, cy - 0.5, 4, cx + 0.5, cy + 0.5, 6, "gunmetal2")      # hub
    m.box(-4, -5, 3, 4, 5, 7, "white")
    m.box(-4, -5, 7, 4, 5, 7, "white2")
    m.box(-2, -3, 7, 2, 3, 7, "orange")
    m.box(-5, -1, 0, -4, 1, 3, "gunmetal2")                                       # the clamp's jaws
    m.box(4, -1, 0, 5, 1, 3, "gunmetal2")
    m.box(-4, -1, 2, 4, 1, 2, "gunmetal")
    L.add(m, -3.5, -5.5, 5, "lamp_red")
    L.add(m, 3.5, -5.5, 5, "lamp_green")
    L.add(m, 0, 4.5, 8, "lamp_white")
    L.finish(m, beacon=False)
    return m


# ================================================================ console


def build_console():
    """The cargo control console: a pedestal with a tilted screen facing
    south, a row of status lamps and a cargo stencil."""
    m = V.Model(18, 12, 20)
    L = KL.Lights()
    m.box(-7, -3, 0, 7, 4, 1, "gunmetal2")                 # foot
    m.box(-3, -1, 1, 3, 3, 11, "white2")                   # pedestal
    m.box(-3, -2, 3, 3, -1, 8, "orange")
    m.box(-1, -2.5, 5, 1, -2, 6, "stencil")
    # the screen, stepping back as it rises (tilted)
    for k in range(6):
        y0 = -3 + k * 0.8
        m.box(-8, y0, 11 + k, 8, y0 + 2, 11 + k, "white")
    m.box(-7, -3, 12, 7, -2, 16, "cyan")
    m.box(-6, -3, 13, -2, -2, 14, "cyan_dim")
    m.box(1, -3, 13, 6, -2, 13, "cyan_dim")
    m.box(1, -3, 15, 4, -2, 15, "cyan_dim")
    for i, lamp in enumerate(("lamp_green", "lamp_amber", "lamp_green")):
        L.add(m, -5 + i * 2, -4, 11, lamp)
    L.finish(m, beacon=False)
    return m


# ================================================================ floor


def build_floor_cell():
    """One cell of the bay grid: the hall's plain plate (so the base theme
    tints it like the rest of the floor), amber ticks in its corners."""
    m = V.Model(16, 16, 2)
    I._hall_floor(m)
    X, Y = K.xy(m)
    ax, ay = np.abs(X), np.abs(Y)
    tick = ((ax > 6) & (ax < 8) & (ay > 4) & (ay < 8)) | ((ay > 6) & (ay < 8) & (ax > 4) & (ax < 8))
    m.paint_top(tick, "ochre")
    return m


MODELS = {
    "vx_cb_crate_1x1": KR.finished(build_crate_1x1, seed=701, dapple=0.1, nick=0.03, shade=0.35),
    "vx_cb_crate_1x2": KR.finished(build_crate_1x2, seed=702, dapple=0.1, nick=0.03, shade=0.35),
    "vx_cb_crate_2x2": KR.finished(build_crate_2x2, seed=703, dapple=0.1, nick=0.03, shade=0.35),
    "vx_cb_drone": KR.finished(build_drone, seed=704, dapple=0.06, nick=0.0, shade=0.3),
    "vx_cb_console": KR.finished(build_console, seed=705, dapple=0.06, nick=0.0, shade=0.3),
    "vx_cb_floor_cell": KR.floor_tile(build_floor_cell, seed=706),
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_cb_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
