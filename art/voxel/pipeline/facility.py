"""Galaxy at Large: FACILITY SECURITY kit (stations/site_stealth.gd). The
security a corporate facility runs: wall cameras that sweep the rooms,
terminals you hack, keycard doors on the goal suite, alarm panels the
guards run for, and the keycard itself.

Run from the repo root:
    python3 art/voxel/pipeline/facility.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; the camera sees top faces and SOUTH (-y) faces.

vx_fc_cam_mount     wall bracket for a camera, against a north wall
vx_fc_cam_head      the camera head, faces +x: white housing, red eye lit
vx_fc_cam_dead      the same shot out or looped: eye dark, housing scorched
vx_fc_terminal      a security terminal against a back wall: cyan screen,
                    keypad, card slot
vx_fc_terminal_done the same hacked: green screen
vx_fc_lock_ew       one tile of a locked security door across a north-south
                    corridor: white slab, red light strip, card reader
vx_fc_lock_ns       the same across an east-west corridor
vx_fc_alarm         alarm panel on a wall: red klaxon over a big button
vx_fc_keycard       a dropped keycard on the floor, amber stripe
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

DOOR_H = 18


def build_cam_mount():
    """A short arm out from the wall, high up, on a back plate."""
    m = V.Model(8, 8, 26)
    m.box(-2, 1, 14, 2, 3, 22, "gunmetal2")          # back plate on the wall
    m.box(-1, -2, 19, 1, 1, 21, "steel2")            # arm out over the room
    m.box(-1, 1, 6, 0, 2, 14, "gunmetal")            # cable down the wall
    return m


def build_cam_head(lit=True):
    """Camera head facing +x: a white box housing with a sun hood and a lens."""
    m = V.Model(14, 8, 8)
    L = KL.Lights()
    m.box(-4, -2, 0, 4, 2, 5, "white" if lit else "gunmetal")
    m.box(-4, -3, 5, 6, 3, 6, "white2" if lit else "dark")     # sun hood
    m.box(-5, -1, 1, -4, 1, 4, "gunmetal2")
    m.box(4, -2, 1, 5, 2, 4, "dark")                           # lens ring
    if lit:
        L.add(m, 5.5, 0.5, 2, "lamp_red")
        L.add(m, -3.5, 1.5, 6, "lamp_red_dim")
    else:
        m.box(5, -1, 1, 6, 1, 3, "dark")
    L.finish(m, beacon=False)
    return m


def build_terminal(done=False):
    """A console against the wall: a desk with a keypad, a tall screen."""
    m = V.Model(16, 8, 22)
    L = KL.Lights()
    m.box(-6, -1, 0, 6, 4, 8, "gunmetal2")            # desk body
    m.box(-7, -3, 8, 7, 4, 9, "white2")               # desk top
    m.box(-5, 1, 9, 5, 4, 20, "gunmetal")             # screen housing
    m.box(-4, 0, 11, 4, 1, 19, "dark")
    scr = "green_glow" if done else "helix_glow"
    m.box(-4, -1, 12, 4, 0, 18, scr)                  # screen face
    for x in range(-5, 4, 2):
        m.box(x, -2, 9, x + 1, -1, 10, "steel")       # keypad
    m.box(5, -2, 9, 6, 0, 10, "hazard")               # card slot
    L.add(m, 5.5, -2.5, 11, "lamp_green" if done else "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_lock(along="x"):
    """One tile of a security door: a clean white slab with a red strip."""
    if along == "x":
        m = V.Model(16, 6, DOOR_H + 2)
        x0, x1, y0, y1 = -8, 8, -3, 3
    else:
        m = V.Model(6, 16, DOOR_H + 2)
        x0, x1, y0, y1 = -3, 3, -8, 8
    L = KL.Lights()
    m.box(x0, y0, 0, x1, y1, DOOR_H, "white2")
    if along == "x":
        m.box(x0, y0, 0, x1, y0 + 1, DOOR_H, "white")
        m.box(x0, y0 - 1, 8, x1, y0, 10, "red")       # light strip
        m.box(-1, y0 - 1, 0, 1, y0, DOOR_H, "gunmetal")  # the seam
        m.box(4, y0 - 2, 9, 6, y0 - 1, 13, "gunmetal2")  # card reader
        L.add(m, 5.5, y0 - 2.5, 12, "lamp_red")
    else:
        m.box(x0 + 1, y0, 0, x1 - 1, y1, DOOR_H, "white")
        m.box(x0, y0, 8, x1, y1, 10, "red")
        m.box(x0, -1, 0, x1, 1, DOOR_H, "gunmetal")
    m.box(x0, y0, DOOR_H - 1, x1, y1, DOOR_H, "gunmetal2")
    L.add(m, 0.5, 0.5, DOOR_H, "lamp_red")
    L.finish(m, beacon=False)
    return m


def build_alarm():
    """Alarm panel high on a back wall: a red klaxon and a big button."""
    m = V.Model(10, 6, 24)
    L = KL.Lights()
    m.box(-4, 0, 8, 4, 3, 18, "white2")
    m.box(-3, -1, 9, 3, 0, 17, "gunmetal2")
    m.box(-2, -2, 11, 2, -1, 15, "red")               # the button
    m.box(-1, -3, 12, 1, -2, 14, "red2")
    m.box(-3, -1, 18, 3, 2, 21, "red_dark")           # klaxon
    L.add(m, -0.5, -1.5, 20, "lamp_red")
    L.add(m, 0.5, -1.5, 20, "lamp_red")
    m.box(-4, -1, 9, -3, 0, 17, "hazard")
    m.box(3, -1, 9, 4, 0, 17, "hazard")
    L.finish(m, beacon=False)
    return m


def build_keycard():
    """A keycard lying on the floor, a little oversized so it reads."""
    m = V.Model(10, 8, 3)
    L = KL.Lights()
    m.box(-4, -3, 0, 4, 3, 1, "white")
    m.box(-4, 1, 1, 4, 2, 2, "opt_yellow")
    m.box(1, -2, 1, 3, 0, 2, "gold")                  # chip
    L.add(m, -2.5, -1.5, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_fc_cam_mount": KR.finished(build_cam_mount, seed=501, dapple=0.1, nick=0.02, shade=0.4),
    "vx_fc_cam_head": KR.finished(lambda: build_cam_head(True), seed=502, dapple=0.08, nick=0.02, shade=0.4),
    "vx_fc_cam_dead": KR.finished(lambda: build_cam_head(False), seed=502, dapple=0.2, nick=0.06, shade=0.4),
    "vx_fc_terminal": KR.finished(lambda: build_terminal(False), seed=503, dapple=0.1, nick=0.02, shade=0.4),
    "vx_fc_terminal_done": KR.finished(lambda: build_terminal(True), seed=503, dapple=0.1, nick=0.02, shade=0.4),
    "vx_fc_lock_ew": KR.finished(lambda: build_lock("x"), seed=504, dapple=0.08, nick=0.02, shade=0.4),
    "vx_fc_lock_ns": KR.finished(lambda: build_lock("y"), seed=505, dapple=0.08, nick=0.02, shade=0.4),
    "vx_fc_alarm": KR.finished(build_alarm, seed=506, dapple=0.08, nick=0.02, shade=0.4),
    "vx_fc_keycard": KR.finished(build_keycard, seed=507, dapple=0.05, nick=0.0, shade=0.3),
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_fc_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
