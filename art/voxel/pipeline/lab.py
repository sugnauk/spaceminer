"""Galaxy at Large: BEAM RELAY kit (stations/site_beam.gd). The laser mirror
chambers of field engineering jobs: a calm, clean test-bay look, warm
brass and ivory over gunmetal, so it reads as a workshop, not a fight.

Run from the repo root:
    python3 art/voxel/pipeline/lab.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up. One puzzle cell is two tiles (32x32 voxels).

vx_lb_emitter       beam emitter housing, lens facing +x (the game turns it)
vx_lb_recv_<c>      receiver pedestal with a crystal, band colour c (w, r, b)
vx_lb_recv_<c>_on   the same lit
vx_lb_recv_br       two-tone receiver, red and blue halves (and _on)
vx_lb_cube_split    splitter cube you carry: a steel and teal frame round a
                    half mirror, its line showing on top
vx_lb_cube          mirror cube you carry: a frame round a mirror on the
                    '/' diagonal (the game turns it 90 degrees for '\\')
vx_lb_mirror        fixed mirror on a turntable, '/' diagonal
vx_lb_split         half mirror (splitter), '/' diagonal
vx_lb_filter_r      colour filter frame, red pane (and _b blue)
vx_lb_glass_ew      glass wall across a cell, running east-west (and _ns)
vx_lb_field         cube field: a floor grid that turns cubes away
vx_lb_plate         pressure plate (and _on pressed)
vx_lb_console       uplink console: desk, screens and a small dish
vx_lb_reset         reset lever panel
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402


def _diag(m, z0, z1, mat, half=1.2, reach=11.5):
    """A slab along the '/' diagonal (x == y) between z0 and z1."""
    x, y, z = m._grid()
    mask = (abs(x - y) <= half) & (abs(x + y) <= reach * 1.42) & (z >= z0) & (z <= z1)
    m.fill(mask, mat)


def build_emitter():
    m = V.Model(28, 28, 22)
    L = KL.Lights()
    m.box(-12, -12, 0, 12, 12, 2, "gunmetal2")
    m.box(-12, -12, 2, 12, 12, 3, "hazard")
    m.box(-10, -10, 3, 8, 10, 17, "ivory")
    m.box(-10, -10, 17, 8, 10, 18, "brass")
    m.box(-11, -11, 3, -9, 11, 18, "gunmetal")
    m.cylinder((8, 0, 10), 6, 4, "x", "gunmetal")
    m.cylinder((11, 0, 10), 4, 2, "x", "laser")
    for z in (6, 9, 12):
        m.box(-9, -11, z, 6, -10, z, "gunmetal2")
    L.add(m, -6.5, 10.5, 15, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_recv(col="w", lit=False):
    band = {"w": "ivory", "r": "red", "b": "blue"}[col]
    glow = {"w": "window", "r": "red_glow", "b": "engine"}[col]
    m = V.Model(26, 26, 24)
    L = KL.Lights()
    m.cylinder((0, 0, 0), 11, 3, "z", "gunmetal2")
    m.cylinder((0, 0, 3), 9, 9, "z", "steel")
    m.cylinder((0, 0, 9), 10, 2, "z", band)
    m.cylinder((0, 0, 11), 8, 1, "z", "brass")
    m.ellipsoid((0, 0, 17), (6, 6, 6), glow if lit else "glass")
    if lit:
        L.add(m, 0, 0, 23, glow)
    L.finish(m, beacon=False)
    return m


def build_recv_two(lit=False):
    """Red west half, blue east half: it needs both colours at once."""
    m = V.Model(26, 26, 24)
    L = KL.Lights()
    m.cylinder((0, 0, 0), 11, 3, "z", "gunmetal2")
    m.cylinder((0, 0, 3), 9, 9, "z", "steel")
    x, y, z = m._grid()
    ring = (x * x + y * y <= 100) & (z >= 9) & (z <= 11)
    ball = x * x + y * y + (z - 17) ** 2 <= 36
    for side, band, glow in ((x < 0, "red", "red_glow"), (x >= 0, "blue", "engine")):
        m.fill(ring & side, band)
        m.fill(ball & side, glow if lit else band)
    m.fill(ball & (abs(x) < 1), "brass")
    if lit:
        L.add(m, -2, 0, 23, "red_glow")
        L.add(m, 2, 0, 23, "engine")
    L.finish(m, beacon=False)
    return m


def build_cube_split():
    m = V.Model(26, 26, 24)
    m.box(-11, -11, 0, 11, 11, 2, "gunmetal2")
    for (x, y) in ((-11, -11), (9, -11), (-11, 9), (9, 9)):
        m.box(x, y, 2, x + 2, y + 2, 20, "steel")
    m.box(-11, -11, 20, 11, 11, 22, "cyan_dim")
    m.box(-8, -8, 20, 8, 8, 22, "gunmetal")
    _diag(m, 20, 22, "cyan", half=1.4, reach=9)
    _diag(m, 2, 20, "glass", half=1.0)
    _diag(m, 2, 20, "cyan", half=0.3)
    return m


def build_cube():
    m = V.Model(26, 26, 24)
    m.box(-11, -11, 0, 11, 11, 2, "gunmetal2")
    for (x, y) in ((-11, -11), (9, -11), (-11, 9), (9, 9)):
        m.box(x, y, 2, x + 2, y + 2, 20, "brass")
    m.box(-11, -11, 20, 11, 11, 22, "ivory")
    m.box(-9, -9, 21, 9, 9, 22, "ivory2")
    _diag(m, 21, 22, "gunmetal", half=1.4, reach=9)   # which way it faces, seen from above
    _diag(m, 2, 20, "white", half=1.0)
    _diag(m, 2, 20, "glass", half=0.4)
    return m


def build_mirror():
    m = V.Model(28, 28, 22)
    L = KL.Lights()
    m.cylinder((0, 0, 0), 12, 2, "z", "gunmetal2")
    m.cylinder((0, 0, 2), 11, 2, "z", "brass")
    m.cylinder((0, 0, 4), 4, 3, "z", "gunmetal")
    _diag(m, 6, 19, "white", half=1.0, reach=11)
    _diag(m, 6, 19, "glass", half=0.4, reach=11)
    _diag(m, 19, 20, "brass", half=1.4, reach=11)
    L.add(m, 0, -11.5, 3, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_split():
    m = V.Model(28, 28, 22)
    m.cylinder((0, 0, 0), 12, 2, "z", "gunmetal2")
    m.cylinder((0, 0, 2), 11, 2, "z", "cyan_dim")
    _diag(m, 4, 19, "glass", half=1.0, reach=11)
    _diag(m, 4, 19, "cyan", half=0.3, reach=11)
    _diag(m, 19, 20, "steel", half=1.4, reach=11)
    return m


def build_filter(col="r"):
    pane = {"r": "red_glow_dim", "b": "engine_dim"}[col]
    m = V.Model(28, 28, 24)
    m.box(-12, -12, 0, 12, 12, 2, "gunmetal2")
    for (x, y) in ((-12, -12), (10, -12), (-12, 10), (10, 10)):
        m.box(x, y, 2, x + 2, y + 2, 22, "steel")
    m.box(-12, -12, 22, 12, 12, 23, "gunmetal")
    m.box(-9, -9, 3, 9, 9, 20, pane)
    return m


def build_glass(along="x"):
    if along == "x":
        m = V.Model(32, 8, 26)
        x0, x1, y0, y1 = -16, 16, -2, 2
    else:
        m = V.Model(8, 32, 26)
        x0, x1, y0, y1 = -2, 2, -16, 16
    m.box(x0, y0, 0, x1 - 1, y1 - 1, 3, "gunmetal")
    m.box(x0, y0, 3, x1 - 1, y1 - 1, 22, "glass")
    m.box(x0, y0, 22, x1 - 1, y1 - 1, 24, "brass")
    return m


def build_field():
    m = V.Model(32, 32, 2)
    x, y, z = m._grid()
    m.box(-16, -16, 0, 15, 15, 1, "gunmetal2")
    grid = ((abs(x) % 6) < 1) | ((abs(y) % 6) < 1)
    m.fill(grid & (z <= 1.5), "tractor_dim")
    m.box(-16, -16, 1, 15, -15, 1, "tractor")
    m.box(-16, 14, 1, 15, 15, 1, "tractor")
    return m


def build_plate(on=False):
    m = V.Model(28, 28, 4)
    m.cylinder((0, 0, 0), 13, 1, "z", "hazard")
    m.cylinder((0, 0, 1), 11, 1, "z", "gunmetal")
    m.cylinder((0, 0, 1 if on else 2), 9, 1, "z", "green_glow" if on else "brass")
    return m


def build_console():
    m = V.Model(30, 22, 30)
    L = KL.Lights()
    m.box(-14, -9, 0, 14, 9, 2, "gunmetal2")
    m.box(-12, -2, 2, 12, 8, 12, "ivory")
    m.box(-12, -6, 9, 12, -2, 12, "ivory2")
    m.box(-11, -6, 12, 11, -3, 12, "dark")
    for x in range(-9, 9, 3):
        L.add(m, x + 0.5, -4.5, 12, "cyan" if x % 2 else "lamp_amber")
    m.box(-11, 5, 12, 11, 7, 24, "gunmetal")
    m.box(-10, 4, 14, 10, 4, 23, "teal_glow")
    # the dish on its mast
    m.box(9, 4, 12, 11, 6, 27, "steel")
    m.ellipsoid((10, 5, 28), (4, 4, 1.5), "white")
    L.finish(m, beacon=False)
    return m


def build_reset():
    m = V.Model(16, 8, 22)
    L = KL.Lights()
    m.box(-7, -1, 0, 7, 4, 2, "gunmetal2")
    m.box(-6, -1, 2, 6, 4, 18, "ivory")
    m.box(-5, -2, 4, 5, -1, 16, "dark")
    m.box(-1, -5, 8, 1, -2, 12, "steel")
    m.box(-3, -7, 10, 3, -5, 13, "red")
    L.add(m, 0, -1.5, 16, "lamp_red")
    L.finish(m, beacon=False)
    return m


S = dict(seed=601, dapple=0.08, nick=0.02, shade=0.35)
MODELS = {
    "vx_lb_emitter": KR.finished(build_emitter, **S),
    "vx_lb_recv_w": KR.finished(lambda: build_recv("w"), **S),
    "vx_lb_recv_w_on": KR.finished(lambda: build_recv("w", True), **S),
    "vx_lb_recv_r": KR.finished(lambda: build_recv("r"), **S),
    "vx_lb_recv_r_on": KR.finished(lambda: build_recv("r", True), **S),
    "vx_lb_recv_b": KR.finished(lambda: build_recv("b"), **S),
    "vx_lb_recv_b_on": KR.finished(lambda: build_recv("b", True), **S),
    "vx_lb_recv_br": KR.finished(build_recv_two, **S),
    "vx_lb_recv_br_on": KR.finished(lambda: build_recv_two(True), **S),
    "vx_lb_cube_split": KR.finished(build_cube_split, **S),
    "vx_lb_cube": KR.finished(build_cube, **S),
    "vx_lb_mirror": KR.finished(build_mirror, **S),
    "vx_lb_split": KR.finished(build_split, **S),
    "vx_lb_filter_r": KR.finished(lambda: build_filter("r"), **S),
    "vx_lb_filter_b": KR.finished(lambda: build_filter("b"), **S),
    "vx_lb_glass_ew": KR.finished(lambda: build_glass("x"), **S),
    "vx_lb_glass_ns": KR.finished(lambda: build_glass("y"), **S),
    "vx_lb_field": KR.finished(build_field, **S),
    "vx_lb_plate": KR.finished(build_plate, **S),
    "vx_lb_plate_on": KR.finished(lambda: build_plate(True), **S),
    "vx_lb_console": KR.finished(build_console, **S),
    "vx_lb_reset": KR.finished(build_reset, **S),
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_lb_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
