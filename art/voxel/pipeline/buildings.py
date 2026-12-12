"""Beltbreaker voxel industry buildings (same style as refinery.py).

Run from the repo root:  python3 art/voxel/pipeline/buildings.py [names] [--fast]
  names   any of the model names below (default: all); --fast skips Blender.

Exports (godot/assets/voxel/, see voxlib.Model.export):
  vx_struct_factory     manufacturing plant: saw-tooth fabrication halls,
                        stamping press line, gantry crane yard, forge stacks
  vx_struct_dronefab    drone factory: assembly bays, arm turret, launch pad
                        and launch rail
  vx_struct_dronefab_arm  robotic assembly arm part (pivot at its root)
  vx_struct_shipyard    shipyard: U-shaped dry-dock cradle around an empty
                        berth, welding gantries, tower cranes, fab shop
  vx_struct_tradeport   orbital trade port: domed market hub, four docking
                        arms, container stacks, holo-sign
  vx_crusher            ore grinder: stepped hopper over a roll well, drive
                        block with flywheel, conveyor trough, receiving bin,
                        control cab, gravel silos, two gravity masts,
                        hazard light strip
  vx_crusher_gear       grinding roll part (pivot at its centre)
  vx_crusher_fly        drive flywheel part (pivot at its centre)
  vx_crusher_belt_0-3   looping conveyor belt frames (gravel moves +x)

Manifest "parts" follow refinery.py: pos = where the part's pivot sits on the
body (game px from body centre, x = vx * VOXEL, y = -vy * VOXEL); pivot =
pivot in the part sprite, game px from its centre; angle_deg = rest rotation
clockwise from +x; z = voxel layer the part sits on (draw lift = z * VOXEL).

Accent colours with no palette entry yet use the nearest material (see ACC):
the factory's purple uses blue/blue2, the shipyard's salmon rust/rust2, the
trade port's gold brass/hazard, the drone fab's mint teal/teal2.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_bld as B  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

gp, ang, lamp = B.gp, B.ang, B.lamp

ACC = {
    # one colour language across the station (concept sheet v0.3): white armour,
    # gunmetal structure, orange safety livery, amber/cyan glows
    "factory": ("orange", "orange2"),
    "dronefab": ("orange", "orange2"),
    "shipyard": ("orange", "orange2"),
    "tradeport": ("orange", "hazard"),
}


# ================================================================ factory

F_SIZE = (72, 56, 36)
F_DECK = 5
F_HALL = (-31, 3, 5, 23)          # saw-tooth fabrication halls (two, split at y 13)
F_PRESS = (-30, -19, 18, -11)     # stamping line channel
F_PRESSES = [-22.0, -11.0, 0.0, 11.0]
F_YARD = (8, -5, 32, 23)          # gantry crane yard
F_FORGE = (20, -24, 33, -8)
F_STACKS = [(27.0, -12.0), (27.0, -20.5)]


def build_factory():
    sx, sy, sz = F_SIZE
    m = V.Model(sx, sy, sz)
    X, Y = K.xy(m)
    acc, acc2 = ACC["factory"]
    D = F_DECK
    deck, edge = B.deck_slab(m, -33, -25, 34, 25, D, c=5, seed=4)

    # ---- fabrication halls: two saw-tooth roofed sheds with a gutter between
    hx0, hy0, hx1, hy1 = F_HALL
    wins = []
    for (y0, y1, zr, per) in ((13, hy1, 12, 6), (hy0, 12, 10, 6)):
        B.block(m, hx0, y0, hx1, y1, zr + 1, wall="white", band=acc, band_z=zr - 5, seed=6)
        m.box(hx0, y0, zr - 7, hx1, y1, zr - 6, "white2", only_solid=True)
        lines = B.sawtooth(m, hx0 + 1, y0 + 1, hx1 - 1, y1 - 1, zr, period=per, rise=4)
        wins += lines[::2]
        # parapet: white2 rim with rivets
        rim = K.ring_of_rect(m, hx0, y0, hx1, y1)
        m.paint_top(rim, "white2")
        K.rivets(m, rim, every=3, mat="steel2")
        # accent end panels with chevrons on the west gable
        end = K.rect_mask(m, hx0, y0, hx0 + 3, y1)
        m.box(hx0, y0, 0, hx0 + 3, y1, zr + 2, acc)
        m.paint_top(end, acc2)
        K.chevrons(m, K.rect_mask(m, hx0, y0 + 1, hx0 + 3, y1 - 1), along="y", centre=hx0 + 1.5, period=4)
    # gutter between the sheds: lower walkway with a pipe pair
    m.box(hx0 + 3, 12, 0, hx1, 13, 9, "gunmetal")
    # roof vents / hvac on the halls' east ends
    B.block(m, hx1 - 1, 4, hx1 + 4, 22, 9, wall="white2", band=None, seed=2)
    K.hvac(m, hx1 - 1, 15, hx1 + 4, 21, 9, h=3, fan_r=None)
    K.louvre(m, hx1, 5, hx1 + 3, 11, along="y")

    # ---- stamping press line: trough with blanks, four press frames
    px0, py0, px1, py1 = F_PRESS
    m.box(px0, py0 - 2, 0, px1, py1 + 2, 8, "white2")
    m.box(px0, py0 - 2, 4, px1, py1 + 2, 5, acc, only_solid=True)
    trough = K.rect_mask(m, px0, py0, px1, py1)
    m.g[trough, 5:] = 0
    m.paint_top(trough, "gunmetal2")
    m.paint_top(trough & (np.floor(X) % 3 == 0), "dark")
    walls = K.rect_mask(m, px0, py0 - 2, px1, py0) | K.rect_mask(m, px0, py1, px1, py1 + 2)
    m.paint_top(walls & (np.floor(X) % 6 < 3), "hazard")
    m.paint_top(walls & (np.floor(X) % 6 >= 3), "hazard_k")
    # steel blanks riding the belt between presses
    for bx in range(px0 + 2, px1 - 2, 5):
        if any(abs(bx + 1.5 - c) < 4 for c in F_PRESSES):
            continue
        m.box(bx, py0 + 2, 5, bx + 3, py1 - 2, 6, "steel")
        K.top_paint(m, bx + 0.5, py0 + 2.5, "steel2")
    for k, c in enumerate(F_PRESSES):
        # side columns
        for yy in (py0 - 3, py1 + 1):
            m.box(c - 3, yy, 0, c + 3, yy + 2, 13, "white")
            m.box(c - 3, yy, 9, c + 3, yy + 2, 10, acc, only_solid=True)
        # crosshead: accent with hazard-striped leading edge, hydraulic rams on top
        m.box(c - 3, py0 - 3, 13, c + 3, py1 + 3, 15, "white2")
        m.box(c - 2, py0 - 1, 15, c + 3, py1 + 1, 17, acc)
        m.box(c - 2, py0 - 1, 6, c + 2, py1 + 1, 13, "steel2")          # die
        m.paint_top(K.rect_mask(m, c - 3, py0 - 3, c + 3, py1 + 3) & (m.heights() == 15), "white")
        m.paint_top(K.rect_mask(m, c - 2, py0 - 1, c + 3, py1 + 1), acc)
        m.paint_top(K.ring_of_rect(m, c - 2, py0 - 1, c + 3, py1 + 1), acc2)
        K.chevrons(m, K.rect_mask(m, c - 3, py0 - 3, c - 2, py1 + 3), along="y", centre=c, period=4)
        for ry in (py0 + 1.5, py1 - 1.5):
            m.cylinder((c + 0.5, ry, 17), 1.4, 2, "z", "steel")
            m.paint_top(K.disc_mask(m, c + 0.5, ry, 0.7), "pipe")
        K.vox(m, c + 2.5, py1 + 2.5, 15, "lamp_amber" if k % 2 else "lamp_green")
        m.anchor("lights", c + 2.5, py1 + 2.5)
    # output stack of stamped panels at the west end
    for k in range(3):
        m.box(px0 - 3 + 0, py0 + 1, 0, px0 + 0, py1 - 1, 7 + k, "steel2" if k % 2 else "steel", only_empty=True)
    K.chevrons(m, K.rect_mask(m, px0, py0, px0 + 3, py1), along="x", centre=(py0 + py1) / 2, period=4, flip=True)

    # ---- control office on the west under the halls' gable
    ox0, oy0, ox1, oy1 = -31, -8, -15, 1
    B.block(m, ox0, oy0, ox1, oy1, 10, wall="white", band=acc, band_z=4, seed=8, corners=(acc, acc2))
    wins.append(K.window_strip(m, ox0 + 3, ox1 - 2, oy0 + 1, pane=3, bright=3))
    wins.append(K.window_strip(m, ox0 + 3, ox1 - 2, oy1 - 2, pane=3, bright=4))
    m.box(ox0 + 4, oy0 + 2, 10, ox0 + 11, oy1 - 2, 14, "white2")
    m.paint_top(K.rect_mask(m, ox0 + 5, oy0 + 3, ox0 + 10, oy1 - 3), "glass")
    K.vox(m, ox0 + 7.5, oy0 + 4.5, 14, "window")
    t = K.antenna(m, ox1 - 2.5, oy1 - 2.5, 10, 22)
    m.anchor("lights", t[0], t[1])

    # ---- pipe bundle along the yard between halls and the press line
    K.pipe_run(m, -14, 20, -8, D + 3, along="x", width=2, mat="copper", flange="steel", every=8)
    K.pipe_run(m, -14, 20, -5, D + 2, along="x", width=1, mat="white2", flange="steel2", every=8, phase=4)

    # ---- gantry crane yard: two elevated rails along y, a bridge, stock
    yx0, yy0, yx1, yy1 = F_YARD
    yard = K.rect_mask(m, yx0, yy0, yx1, yy1) & (m.heights() == D)
    K.sink(m, yard, "deck2")
    m.paint_top(yard & ((np.floor(X) - yx0) % 8 == 0), "hazard")
    # steel coils (cylinders along y), plate stacks, I-beam bundle
    rnd = random.Random(5)
    for (cx, cy) in ((12.0, 18.0), (12.0, 12.0), (17.0, 18.0)):
        m.cylinder((cx, cy - 2, D - 1), 2.3, 4, "y", "steel")
        m.paint_top(K.rect_mask(m, cx - 0.5, cy - 2, cx + 0.5, cy + 2), "steel2")
        m.paint_top(K.rect_mask(m, cx - 2.5, cy - 2.2, cx + 2.5, cy - 1.6), "steel2")
    for k, (cx, cy, w, hgt) in enumerate(((26.0, 18.0, 5, 3), (26.0, 11.0, 5, 5), (13.0, 3.0, 6, 2))):
        for z in range(hgt):
            sh = 0.0 if z % 2 == 0 else 0.5
            m.box(cx - w / 2 + sh, cy - 2.5, D - 1, cx + w / 2 + sh, cy + 2.5, D + z, "steel" if z % 2 else "steel2")
        K.top_paint(m, cx, cy, "brass")
    for k in range(3):
        m.box(20, -3 + 2 * k, D - 1, 31, -2 + 2 * k, D + 1, "orange2")
        m.paint_top(K.rect_mask(m, 20, -3 + 2 * k, 31, -2 + 2 * k) & (np.floor(X) % 2 == 0), "orange")
    # rails on posts
    RZ = 19
    for rx in (yx0, yx1 - 2):
        B.gantry_rail(m, yy0, yy1, rx, RZ, along="y", posts=7, w=2)
    # bridge girder across at y 8, trolley with hook block and cab
    by = 8.0
    m.box(yx0, by - 2, RZ - 1, yx1, by + 2, RZ + 2, acc)
    m.paint_top(K.rect_mask(m, yx0, by - 2, yx1, by + 2), acc)
    m.paint_top(K.rect_mask(m, yx0, by - 0.5, yx1, by + 0.5), acc2)
    K.chevrons(m, K.rect_mask(m, yx0, by - 2, yx0 + 2, by + 2) | K.rect_mask(m, yx1 - 2, by - 2, yx1, by + 2),
               along="x", centre=by, period=4)
    m.box(17, by - 3, RZ + 1, 22, by + 3, RZ + 4, "white")
    m.paint_top(K.rect_mask(m, 17, by - 3, 22, by + 3), "white2")
    K.sink(m, K.rect_mask(m, 18, by - 1, 21, by + 1), "dark")
    m.box(22, by + 1, RZ - 2, 25, by + 4, RZ + 2, "white", only_empty=True)
    K.vox(m, 23.5, by + 2.5, RZ + 2, "window")
    m.anchor("windows", 23.5, by + 2.5)
    K.column(m, 19.5, by, D, RZ - 1, "steel2")                         # hoist cable
    m.box(18, by - 1.5, D + 3, 21, by + 1.5, D + 5, "hazard")           # hook block
    for (lx, ly) in ((yx0 + 1, yy1 - 0.5), (yx1 - 1, yy1 - 0.5), (yx0 + 1, yy0 + 0.5), (yx1 - 1, yy0 + 0.5)):
        lamp(m, lx, ly, "lamp_amber")

    # ---- forge with two smokestacks (bottom right)
    fx0, fy0, fx1, fy1 = F_FORGE
    B.block(m, fx0, fy0, fx1, fy1, 14, wall="white2", band="orange", band_z=6, seed=9)
    m.box(fx0 + 2, fy0 + 2, 14, fx0 + 6, fy1 - 2, 16, "steel2")
    K.louvre(m, fx0 + 2, fy0 + 2, fx0 + 6, fy1 - 2, along="y", hot="ember")
    # glowing furnace slot feeding the press line
    K.sink(m, K.rect_mask(m, fx0, F_PRESS[1] + 1, fx0 + 2, F_PRESS[3] - 1) & (m.heights() == 14), "furnace", depth=2)
    m.anchor("furnace", fx0 + 1, (F_PRESS[1] + F_PRESS[3]) / 2)
    for (sx_, sy_) in F_STACKS:
        B.stack_gallery(m, sx_, sy_, 3.4, 18, 34, band=acc)

    # ---- greebles, rails, edge lamps
    avoid = K.rect_mask(m, yx0, yy0, yx1, yy1)
    B.finish_deck(m, D, edge, seed=31, n=16, avoid=avoid,
                  lamps=((-33.5, 20.5), (33.5, -20.5), (-28.5, -24.5), (33.5, 20.5), (-33.5, -20.5)))
    for (wx, wy) in wins:
        m.anchor("windows", wx, wy)
    m.extra = {"notes": "anchors: lights (blink), windows, smoke (stack tops), furnace (forge mouth glow)."}
    return m


# ================================================================ drone fab

DF_SIZE = (60, 52, 32)
DF_DECK = 5
DF_BAYS = [(-27, 5, -17, 22), (-16, 5, -6, 22), (-5, 5, 5, 22)]
DF_HALL = (-27, -22, 5, 2)
DF_TURRET = (9.0, 2.0)
DF_PAD = (19.0, 13.0)
DF_PAD_R = 8.6
DF_RAIL = (15, -24, 23, 3)
ARM_LEN = 22
ARM_ROOT = -9.0          # arm root (pivot) x in the arm sprite, voxels from its centre


def mini_drone(m, cx, cy, z, body="teal", body2="teal2"):
    """Small quad drone frame seen from above (lying in an assembly bay)."""
    m.box(cx - 2, cy - 2, z, cx + 2, cy + 2, z + 2, body)
    m.paint_top(K.rect_mask(m, cx - 1, cy - 1, cx + 1, cy + 1), "glass")
    for (dx, dy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        B.beam(m, (cx + dx * 1.5, cy + dy * 1.5), (cx + dx * 3.5, cy + dy * 3.5), z, z + 1, "gunmetal")
        rx, ry = cx + dx * 3.6, cy + dy * 3.6
        m.cylinder((rx, ry, z), 1.6, 1, "z", "steel2", only_empty=True)
        K.vox(m, rx, ry, z + 1, "dark")
    K.top_paint(m, cx + 1.5, cy - 1.5, body2)


def build_dronefab():
    sx, sy, sz = DF_SIZE
    m = V.Model(sx, sy, sz)
    X, Y = K.xy(m)
    acc, acc2 = ACC["dronefab"]
    D = DF_DECK
    deck, edge = B.deck_slab(m, -28, -24, 28, 24, D, c=5, seed=7)
    wins = []

    # ---- assembly bays: open-roofed cells with a drone frame on a jig in each
    for k, (x0, y0, x1, y1) in enumerate(DF_BAYS):
        B.block(m, x0, y0, x1, y1, 13, wall="white", band=acc, band_z=7, seed=10 + k)
        cell = K.rect_mask(m, x0 + 1, y0 + 2, x1 - 1, y1 - 1)
        m.g[cell, D + 1:] = 0
        m.paint_top(cell, "deck2")
        m.paint_top(K.ring_of_rect(m, x0 + 1, y0 + 2, x1 - 1, y1 - 1) & cell, "hazard_k")
        K.chevrons(m, K.rect_mask(m, x0 + 1, y0 + 2, x1 - 1, y0 + 4), along="y", centre=(x0 + x1) / 2, period=4,
                   flip=True)
        cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0 + 1.5
        m.box(cx - 2, cy - 2, D + 1, cx + 2, cy + 2, D + 2, "gunmetal2")      # jig
        mini_drone(m, cx, cy, D + 2, body=[acc, "orange", acc][k], body2=[acc2, "orange2", acc2][k])
        # overhead tool rail across the bay with a tool head
        for x in range(int(x0), int(x1)):
            K.vox(m, x + 0.5, y1 - 3.5, 14, "steel")
        m.box(cx - 1, y1 - 5, 13, cx + 1, y1 - 2, 15, "gunmetal")
        K.vox(m, cx - 0.5, y1 - 4.5, 15, "lamp_white")
        m.anchor("lights", cx - 0.5, y1 - 4.5)
        # bay roof frame: white rim with accent corner caps
        m.paint_top(K.rect_mask(m, x0, y1 - 2, x0 + 2, y1) | K.rect_mask(m, x1 - 2, y1 - 2, x1, y1), acc)
        K.vox(m, x0 + 0.5, y0 + 0.5, 13, "lamp_green")

    # ---- production hall: two tiers, framed windows, mint corner panels
    hx0, hy0, hx1, hy1 = DF_HALL
    B.block(m, hx0, hy0, hx1, hy1, 12, wall="white", band=acc, band_z=6, seed=12, corners=(acc, acc2))
    wins.append(K.window_strip(m, hx0 + 4, hx1 - 4, hy0 + 1, pane=3, bright=3))
    wins.append(K.window_strip(m, hy0 + 4, hy1 - 3, hx0 + 1, along="y", pane=3, bright=4))
    t0, t1 = (hx0 + 5, hy0 + 5), (hx0 + 21, hy1 - 6)
    m.box(t0[0], t0[1], 12, t1[0], t1[1], 18, "white2")
    m.box(t0[0], t0[1], 14, t1[0], t1[1], 15, acc, only_solid=True)
    m.paint_top(K.rect_mask(m, t0[0] + 1, t0[1] + 1, t1[0] - 1, t1[1] - 1), "white")
    wins.append(K.window_strip(m, t0[0] + 2, t1[0] - 1, t0[1] + 1, pane=3, bright=3))
    wins.append(K.window_strip(m, t0[0] + 2, t1[0] - 1, t1[1] - 2, pane=3, bright=4))
    # skylight strip of the clean room
    K.sink(m, K.rect_mask(m, t0[0] + 3, t0[1] + 4, t1[0] - 3, t1[1] - 4) & (np.floor(X) % 3 != 0), "glass")
    m.paint_top(K.rect_mask(m, t0[0] + 3, t0[1] + 4, t1[0] - 3, t1[1] - 4) & (np.floor(X) % 6 == 1), "window_dim")
    K.hvac(m, -2, -20, 3, -12, 12, h=3, fan_r=2.0)
    K.hvac(m, -2, -9, 3, -3, 12, h=2)
    K.dish(m, t1[0] + 3.5, t1[1] + 2.5, 2.4, 12, 16)
    t = K.antenna(m, hx0 + 2.5, hy1 - 2.5, 12, 24)
    m.anchor("lights", t[0], t[1])
    # parts feed: conveyor slot from the hall into the bays
    K.ladder(m, -14, 1.0, -9, 5.0, along="y")

    # ---- arm turret (the arm part pivots here)
    tx, ty = DF_TURRET
    m.cylinder((tx, ty, 0), 5.0, 9, "z", "gunmetal")
    m.cylinder((tx, ty, 6), 5.01, 1, "z", acc, only_solid=True)
    m.paint_top(K.disc_mask(m, tx, ty, 5.0), "gunmetal")
    K.rivets(m, K.disc_mask(m, tx, ty, 4.0, 5.0), every=2, mat="steel2")
    m.paint_top(K.disc_mask(m, tx, ty, 3.6, 4.2), "hazard")
    K.sink(m, K.disc_mask(m, tx, ty, 3.4), "dark")

    # ---- launch pad
    px, py = DF_PAD
    B.octo_pad(m, px, py, DF_PAD_R, D + 5, D, ring=acc, centre=(acc, "white"),
               lamp_mats=("lamp_green", "lamp_amber"))
    # drone 'H' mark
    m.paint_top(K.rect_mask(m, px - 2, py - 2, px - 1, py + 2) | K.rect_mask(m, px + 1, py - 2, px + 2, py + 2)
                | K.rect_mask(m, px - 1, py - 0.5, px + 1, py + 0.5), "white")
    m.anchor("pad", px, py)

    # ---- launch rail: raised bed from the pad to the hull's south edge
    rx0, ry0, rx1, ry1 = DF_RAIL
    m.box(rx0, ry0, 0, rx1, ry1, D + 3, "gunmetal")
    bed = K.rect_mask(m, rx0, ry0, rx1, ry1)
    m.paint_top(bed, "gunmetal2")
    K.sink(m, K.rect_mask(m, rx0 + 2, ry0, rx1 - 2, ry1) & (np.floor(Y) % 3 == 0), "dark")
    for rr in (rx0 + 2, rx1 - 3):
        r = K.rect_mask(m, rr, ry0, rr + 1, ry1)
        K.top_layer(m, r, "steel", 0)
    # magnetic coils along the sides, chevrons pointing down the rail
    for yy in range(ry0 + 1, ry1 - 1, 4):
        for xx in (rx0, rx1 - 1):
            m.box(xx, yy, D + 3, xx + 1, yy + 2, D + 5, "copper")
    K.chevrons(m, K.rect_mask(m, rx0 + 3, ry0, rx1 - 3, ry0 + 6), along="y", centre=(rx0 + rx1) / 2, period=4,
               flip=True)
    # launch sled with a drone ready
    m.box(rx0 + 1, -8, D + 3, rx1 - 1, -3, D + 5, acc2)
    m.paint_top(K.rect_mask(m, rx0 + 1, -8, rx1 - 1, -3), acc)
    K.vox(m, (rx0 + rx1) / 2, -5.5, D + 5, "lamp_green")
    for yy in range(ry0 + 2, ry1, 6):
        lamp(m, rx0 + 0.5, yy + 0.5, "lamp_green")
        lamp(m, rx1 - 0.5, yy + 0.5, "lamp_red")

    # ---- spare drone racks on the east edge
    for k, yy in enumerate((-20.0, -14.0, -8.0)):
        m.box(23, yy - 2, D, 27, yy + 2, D + 2, "gunmetal2")
        m.box(23.5, yy - 1.5, D + 2, 26.5, yy + 1.5, D + 3, acc if k != 1 else "orange")
        K.top_paint(m, 25.0, yy, "glass")

    avoid = K.rect_mask(m, rx0 - 1, ry0, rx1 + 1, ry1)
    B.finish_deck(m, D, edge, seed=41, n=12, avoid=avoid,
                  lamps=((-28.5, 19.5), (28.5, -19.5), (-28.5, -19.5), (23.5, 24.5)))
    for (wx, wy) in wins:
        m.anchor("windows", wx, wy)

    bay_c = ((DF_BAYS[2][0] + DF_BAYS[2][2]) / 2, (DF_BAYS[2][1] + DF_BAYS[2][3]) / 2 + 1.5)
    m.parts = {
        "arm": dict(sprite="vx_struct_dronefab_arm", pos=gp(*DF_TURRET), pivot=[round(ARM_ROOT * V.VOXEL, 2), 0.0],
                    z=9, angle_deg=ang(DF_TURRET, bay_c), rest_deg=ang(DF_TURRET, bay_c),
                    swing_deg=[ang(DF_TURRET, bay_c), ang(DF_TURRET, DF_PAD)]),
    }
    m.extra = {"notes": "arm: sprite root (pivot) sits on the turret at pos; works between swing_deg "
                        "[assembly bay, launch pad]. anchors: pad (launch pad centre), lights, windows."}
    return m


def build_dronefab_arm():
    """Robotic assembly arm seen from above: root turntable (pivot), white
    upper arm with mint stripes and a hydraulic ram, elbow, forearm, wrist and
    three-finger gripper. Reach from pivot to the claw tip ~22 voxels."""
    acc, acc2 = ACC["dronefab"]
    L = 26
    m = V.Model(L, 9, 10)
    r0 = ARM_ROOT
    m.cylinder((r0, 0, 0), 3.6, 6, "z", "gunmetal")
    m.paint_top(K.disc_mask(m, r0, 0, 3.6, 3.7), "gunmetal2")
    m.paint_top(K.disc_mask(m, r0, 0, 2.6, 3.6), acc)
    m.paint_top(K.disc_mask(m, r0, 0, 1.4), "orange")
    # upper arm
    m.box(r0 + 1, -2, 2, 2, 2, 8, "white")
    m.paint_top(K.rect_mask(m, r0 + 1, -2, 2, 2), "white")
    m.paint_top(K.rect_mask(m, r0 + 1, -2, 2, -1), "white2")
    m.paint_top(K.rect_mask(m, -3, -2, 0, 2), acc)
    m.paint_top(K.rect_mask(m, -2, -2, -1, 2), acc2)
    m.box(r0 + 3, 2, 3, 0, 3, 6, "steel")                                 # hydraulic ram
    K.vox(m, r0 + 3.5, 2.5, 6, "pipe")
    # elbow
    m.cylinder((2.5, 0, 0), 2.4, 8, "z", "gunmetal")
    m.paint_top(K.disc_mask(m, 2.5, 0, 1.0), "orange")
    # forearm
    m.box(4, -1.5, 3, 10, 1.5, 7, "white2")
    m.paint_top(K.rect_mask(m, 4, -0.5, 10, 0.5), acc)
    # wrist + gripper (three fingers, hazard tips)
    m.cylinder((10.5, 0, 2), 1.8, 5, "z", "gunmetal2")
    for (fy, fx1) in ((-2.5, 13), (0, 13), (2.5, 13)):
        m.box(11, fy - 0.5, 3, fx1, fy + 0.5, 5, "steel")
        K.vox(m, fx1 - 0.5, fy, 4, "hazard")
    K.vox(m, 10.5, 0, 7, "lamp_amber")
    m.extra = {"pivot": [round(r0 * V.VOXEL, 2), 0.0]}
    m.anchor("tip", 12.5, 0)
    return m


# ================================================================ shipyard

SY_SIZE = (84, 60, 34)
SY_DECK = 4
SY_BERTH = (-37, -11, 18, 11)     # open berth (empty, low floor)
SY_ARM_W = 6                      # U-frame wall width
SY_ARM_H = 14
SY_GANTRIES = [-21.0, 3.0]
SY_SHOP = (26, -26, 40, 3)


def build_shipyard():
    sx, sy, sz = SY_SIZE
    m = V.Model(sx, sy, sz)
    X, Y = K.xy(m)
    acc, acc2 = ACC["shipyard"]
    D = SY_DECK
    deck, edge = B.deck_slab(m, -40, -27, 40, 27, D, c=5, seed=5)
    bx0, by0, bx1, by1 = SY_BERTH
    W, H = SY_ARM_W, SY_ARM_H
    wins = []

    # ---- berth: sunken dock floor open to the west, keel blocks, guide lines
    berth = K.rect_mask(m, bx0 - 6, by0, bx1, by1)
    m.g[berth] = 0
    m.g[berth, 0:2] = V.M["gunmetal2"]
    floor = berth
    K.seam_plating(m, floor, a="deck2", b="gunmetal", cell=6, seam="gunmetal2", seed=12, hatch=0.0)
    m.paint_top(floor & (np.abs(Y) < 0.6) & (np.floor(X) % 4 < 2), "hazard")          # dashed centreline
    m.paint_top(floor & ((np.abs(Y - by0 - 1.5) < 0.6) | (np.abs(Y - by1 + 1.5) < 0.6)), "hazard_k")
    for kx in range(bx0 + 4, bx1 - 2, 7):                                              # keel blocks
        m.box(kx, -1.5, 0, kx + 2, 1.5, 3, "gunmetal")
        m.paint_top(K.rect_mask(m, kx, -1.5, kx + 2, 1.5), "copper")
    # berth entry guide lamps on the dock floor
    for yy in (by0 + 0.5, by1 - 0.5):
        for xx in range(bx0 - 5, bx1, 6):
            K.vox(m, xx + 0.5, yy, 2, "lamp_green" if yy > 0 else "lamp_red")
    m.anchor("berth", (bx0 + bx1) / 2, 0)

    # ---- U-shaped dry-dock frame: north arm, south arm, closed east end
    arms = [(bx0, by1, bx1 + W, by1 + W), (bx0, by0 - W, bx1 + W, by0), (bx1, by0, bx1 + W, by1)]
    for k, (x0, y0, x1, y1) in enumerate(arms):
        B.block(m, x0, y0, x1, y1, H, wall="white", band=acc, band_z=7, seed=20 + k)
    # gantry running rails along the arm tops
    for (y0, y1) in ((by1, by1 + W), (by0 - W, by0)):
        for ry in (y0 + 1, y1 - 2):
            r = K.rect_mask(m, bx0 + 1, ry, bx1 + W - 1, ry + 1)
            K.top_layer(m, r, "steel", 0)
        m.paint_top(K.rect_mask(m, bx0 + 1, y0 + 2, bx1 + W - 1, y1 - 2) & (np.floor(X) % 4 == 0), "gunmetal2")
        # chevroned arm heads at the open end, entry lamps
        m.box(bx0, y0, 0, bx0 + 4, y1, H + 2, acc)
        K.chevrons(m, K.rect_mask(m, bx0, y0, bx0 + 4, y1), along="x", centre=(y0 + y1) / 2, period=4, flip=True)
        lamp(m, bx0 + 0.5, (y0 + y1) / 2, "lamp_green" if y0 > 0 else "lamp_red")
    # east end: control galley with windows looking into the berth
    m.box(bx1 + 1, by0 + 1, H, bx1 + W - 1, by1 - 1, H + 4, "white2")
    m.paint_top(K.rect_mask(m, bx1 + 1, by0 + 1, bx1 + W - 1, by1 - 1), "white")
    wins.append(K.window_strip(m, by0 + 3, by1 - 2, bx1 + 1, along="y", pane=3, bright=3))
    # cradle clamps reaching into the berth
    for cxp in (-29.0, -16.0, -3.0, 10.0):
        for sgn in (1, -1):
            ye = by1 if sgn > 0 else by0
            y0, y1 = (ye - 4, ye) if sgn > 0 else (ye, ye + 4)
            m.box(cxp - 1.5, y0, 0, cxp + 1.5, y1, 9, "gunmetal")
            m.paint_top(K.rect_mask(m, cxp - 1.5, y0, cxp + 1.5, y1), "steel2")
            tip = (y0, y0 + 1) if sgn > 0 else (y1 - 1, y1)
            m.paint_top(K.rect_mask(m, cxp - 1.5, tip[0], cxp + 1.5, tip[1]), "hazard")
            m.box(cxp - 2, ye - 0.5 * sgn - 0.5, 9, cxp + 2, ye - 0.5 * sgn + 0.5, 11, acc2)

    # ---- welding gantries spanning the berth on the arm rails
    GZ = 22
    for k, gx in enumerate(SY_GANTRIES):
        for ye in (by1 + 1, by0 - W + 1):
            m.box(gx - 2.5, ye, H, gx + 2.5, ye + 4, GZ - 1, acc)            # legs
            m.paint_top(K.rect_mask(m, gx - 2.5, ye, gx + 2.5, ye + 4), acc2)
        # bridge girder (two chords with bracing so the berth shows through)
        for gy in range(by0 - W + 1, by1 + W - 1):
            for xx in (gx - 2, gx + 1):
                K.vox(m, xx + 0.5, gy + 0.5, GZ - 1, "orange2")
                K.vox(m, xx + 0.5, gy + 0.5, GZ, "orange")
            if gy % 4 == 0:
                for xx in (gx - 1, gx):
                    K.vox(m, xx + 0.5, gy + 0.5, GZ, "hazard")
        # welding heads hanging off the bridge, glowing tips
        for wy in (5.0, -5.0):
            m.box(gx - 2, wy - 1.5, GZ - 3, gx + 2, wy + 1.5, GZ + 2, "gunmetal")
            m.paint_top(K.rect_mask(m, gx - 2, wy - 1.5, gx + 2, wy + 1.5), "steel2")
            K.vox(m, gx + 1.5, wy, GZ + 2, "laser")
            K.column(m, gx - 0.5, wy, 6, GZ - 3, "steel2")
            K.vox(m, gx - 0.5, wy, 5, "molten")
            m.anchor("sparks", gx - 0.5, wy)
        K.vox(m, gx - 1.5, by1 + W - 1.5, GZ + 1, "lamp_amber")
        m.anchor("lights", gx - 1.5, by1 + W - 1.5)

    # ---- tower cranes on the outside of the arms
    B.tower_crane(m, 12.0, 21.5, 0, 30, (-12.0, 21.0), counter_len=8)
    B.tower_crane(m, -31.0, -21.5, 0, 28, (-8.0, -20.0), counter_len=7)

    # ---- material stores along the north and south decks
    for k, x0 in enumerate(range(-36, -4, 8)):
        hgt = [2, 4, 3, 1][k]
        for z in range(hgt):
            m.box(x0, 19, D, x0 + 6, 25, D + z + 1, "steel" if z % 2 else "steel2")
        m.paint_top(K.rect_mask(m, x0, 19, x0 + 6, 25), ["steel", "white2", "steel", "orange"][k])
    B.container_yard(m, -22, -26, 6, -18, D, along="x", L=8, W=3, seed=4, hmax=2, gap=1,
                     cols=[(acc, acc2), ("white", "white2"), ("orange", "orange2"), ("steel", "steel2")])
    for k in range(4):
        m.box(17, -26 + 2 * k, D, 30 if k % 2 else 28, -25 + 2 * k, D + 2, "orange2")
        m.paint_top(K.rect_mask(m, 17, -26 + 2 * k, 30, -25 + 2 * k) & (np.floor(X) % 2 == 0), "orange")

    # ---- fab shop and control tower (east)
    sx0, sy0, sx1, sy1 = SY_SHOP
    B.block(m, sx0, sy0, sx1, sy1, 12, wall="white", band=acc, band_z=5, seed=30)
    lines = B.sawtooth(m, sx0 + 1, sy0 + 1, sx1 - 1, sy1 - 1, 12, period=5, rise=3)
    m.paint_top(K.ring_of_rect(m, sx0, sy0, sx1, sy1), "white2")
    wins += lines[1::2]
    cx0, cy0, cx1, cy1 = 25, 6, 40, 25
    B.block(m, cx0, cy0, cx1, cy1, 12, wall="white", band=acc, band_z=5, seed=31, corners=(acc, acc2))
    wins.append(K.window_strip(m, cx0 + 3, cx1 - 2, cy0 + 1, pane=3, bright=3))
    wins.append(K.window_strip(m, cy0 + 4, cy1 - 3, cx0 + 1, along="y", pane=3, bright=4))
    m.box(cx0 + 3, cy0 + 4, 12, cx1 - 3, cy1 - 4, 19, "white2")
    m.paint_top(K.rect_mask(m, cx0 + 4, cy0 + 5, cx1 - 4, cy1 - 5), "white")
    wins.append(K.window_strip(m, cx0 + 5, cx1 - 4, cy0 + 5, pane=3, bright=3))
    m.ellipsoid((cx0 + 7.5, cy0 + 11.5, 19), (3.4, 3.4, 3.0), "glass")
    K.vox(m, cx0 + 6.5, cy0 + 12.5, 21, "solar_line")
    K.dish(m, cx1 - 5.0, cy1 - 7.5, 2.4, 19, 22)
    t = K.antenna(m, cx1 - 2.5, cy1 - 2.5, 12, 27)
    m.anchor("lights", t[0], t[1])
    K.hvac(m, 30, -24, 38, -19, 12, h=2, fan_r=1.8)

    avoid = berth | K.rect_mask(m, -37, -27, 7, -17)
    B.finish_deck(m, D, edge, seed=51, n=14, avoid=avoid,
                  lamps=((40.5, 22.5), (40.5, -22.5), (-40.5, 22.5), (-40.5, -22.5)))
    for (wx, wy) in wins:
        m.anchor("windows", wx, wy)
    m.extra = {"notes": "anchors: berth (dry-dock centre: draw the ship under construction here, below the "
                        "gantries), sparks (welding heads), lights, windows."}
    return m


# ================================================================ trade port

TP_SIZE = (76, 60, 34)
TP_DECK = 5
TP_HUB_R = 14.5


def build_tradeport():
    sx, sy, sz = TP_SIZE
    m = V.Model(sx, sy, sz)
    X, Y = K.xy(m)
    gold, gold2 = ACC["tradeport"]
    D = TP_DECK
    deck, edge = B.deck_slab(m, -29, -22, 29, 22, D, c=9, seed=8)
    wins = []

    # ---- docking arms (+x, -x, +y, -y): plated spines ending in docking collars
    docks = [(36.0, 0.0), (-36.0, 0.0), (0.0, 27.5), (0.0, -27.5)]
    for (dx, dy) in docks:
        if dx:
            x0, x1 = sorted((0.0, dx))
            m.box(x0, -3, 0, x1, 3, 9, "white")
            m.box(x0, -3, 3, x1, 3, 4, gold, only_solid=True)
            m.paint_top(K.rect_mask(m, x0, -3, x1, 3), "white2")
            m.paint_top(K.rect_mask(m, x0, -1, x1, 1), "white")
            K.rivets(m, K.rect_mask(m, x0, -3, x1, -2) | K.rect_mask(m, x0, 2, x1, 3), every=3, mat="steel2")
            wins.append(K.window_strip(m, x0 + 2 if dx > 0 else x0 + 4, x1 - 4 if dx > 0 else x1 - 2, -1.0,
                                       pane=2, bright=3))
        else:
            y0, y1 = sorted((0.0, dy))
            m.box(-3, y0, 0, 3, y1, 9, "white")
            m.box(-3, y0, 3, 3, y1, 4, gold, only_solid=True)
            m.paint_top(K.rect_mask(m, -3, y0, 3, y1), "white2")
            m.paint_top(K.rect_mask(m, -1, y0, 1, y1), "white")
            wins.append(K.window_strip(m, y0 + 2 if dy > 0 else y0 + 4, y1 - 4 if dy > 0 else y1 - 2, -1.0,
                                       along="y", pane=2, bright=3))
    for (dx, dy) in docks:
        m.cylinder((dx, dy, 0), 4.4, 11, "z", "white")
        m.cylinder((dx, dy, 5), 4.41, 2, "z", gold, only_solid=True)
        m.paint_top(K.disc_mask(m, dx, dy, 4.4), "white2")
        m.paint_top(K.disc_mask(m, dx, dy, 3.0, 4.4) & ((np.floor(np.arctan2(Y - dy, X - dx) / (math.tau / 12))) % 2 == 0),
                    "hazard")
        m.paint_top(K.disc_mask(m, dx, dy, 3.0, 4.4) & ((np.floor(np.arctan2(Y - dy, X - dx) / (math.tau / 12))) % 2 == 1),
                    "hazard_k")
        K.sink(m, K.disc_mask(m, dx, dy, 2.6), "dark", depth=2)
        m.paint_top(K.disc_mask(m, dx, dy, 1.2), "engine_dim")
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            K.vox(m, dx + 3.6 * math.cos(a), dy + 3.6 * math.sin(a), 11, "lamp_green" if k % 2 else "lamp_white")
        m.anchor("dock", dx, dy)
        m.anchor("lights", dx + 2.5, dy + 2.5)

    # ---- container stacks in three deck quadrants
    B.container_yard(m, -27, 7, -14, 20, D, along="y", L=6, W=3, seed=2, hmax=3, gap=1)
    B.container_yard(m, -27, -20, -14, -7, D, along="y", L=6, W=3, seed=9, hmax=3, gap=1)
    B.container_yard(m, 12, -20, 28, -7, D, along="x", L=7, W=3, seed=15, hmax=3, gap=1)
    # straddle carrier over the south-east stacks
    for xx in (11.5, 27.5):
        for yy in (-19.5, -8.5):
            K.column(m, xx, yy, D, D + 12, "steel")
    m.box(11, -20, D + 12, 28, -18, D + 14, gold)
    m.box(11, -9, D + 12, 28, -7, D + 14, gold)
    K.chevrons(m, K.rect_mask(m, 11, -20, 28, -18) | K.rect_mask(m, 11, -9, 28, -7), along="x", centre=-13.5,
               period=6)
    m.box(18, -18, D + 12, 22, -9, D + 13, "gunmetal")
    K.vox(m, 20.5, -13.5, D + 13, "lamp_amber")

    # ---- holo-sign (north-east): emissive billboard on a raised frame
    hx0, hy0, hx1, hy1 = 12, 9, 28, 20
    for (px_, py_) in ((hx0 + 1.5, hy0 + 1.5), (hx1 - 1.5, hy0 + 1.5), (hx0 + 1.5, hy1 - 1.5), (hx1 - 1.5, hy1 - 1.5)):
        m.box(px_ - 1, py_ - 1, 0, px_ + 1, py_ + 1, 16, "gunmetal")
    m.box(hx0, hy0, 15, hx1, hy1, 17, "gunmetal2")
    sign = K.rect_mask(m, hx0 + 1, hy0 + 1, hx1 - 1, hy1 - 1)
    m.paint_top(sign, "glass")
    m.paint_top(K.ring_of_rect(m, hx0, hy0, hx1, hy1), gold)
    # glyph: two trade arrows (east on top, west below) in bright holo cyan
    sxc, syc = (hx0 + hx1) / 2.0, (hy0 + hy1) / 2.0
    arr = np.zeros_like(sign)
    for (yc, sgn) in ((syc + 2.0, 1), (syc - 2.0, -1)):
        shaft = K.rect_mask(m, sxc - 5, yc - 1, sxc + 4, yc + 1)
        head = (np.abs(Y - yc) <= (3.0 - np.abs(X - (sxc + 4.5 * sgn)) * 1.0)) & (np.abs(X - (sxc + 4.5 * sgn)) < 2.6)
        if sgn < 0:
            shaft = K.rect_mask(m, sxc - 4, yc - 1, sxc + 5, yc + 1)
        arr |= shaft | (head & sign)
    m.paint_top(sign & arr, "tractor")
    m.paint_top(sign & ~arr & (np.floor(Y) % 3 == 0), "tractor_dim")
    m.paint_top(K.ring_of_rect(m, hx0 + 1, hy0 + 1, hx1 - 1, hy1 - 1), "engine_dim")
    m.anchor("holo", sxc, syc)
    lamp(m, hx0 + 0.5, hy1 - 0.5, "lamp_white")

    # ---- market hub: plated ring tier, window ring, second tier, gold dome
    R = TP_HUB_R
    m.cylinder((0, 0, 0), R, 12, "z", "white")
    m.cylinder((0, 0, 6), R + 0.01, 2, "z", gold, only_solid=True)
    d = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    hub = d < R
    m.paint_top(hub & (d > R - 1.0), "white2")
    m.paint_top(hub & (d < R - 1.0) & (np.abs(np.sin(6 * a)) * d < 0.6), "white2")   # radial seams
    # window ring sunk into the tier roof
    wr = hub & (np.abs(d - (R - 2.5)) < 0.75)
    seg = np.floor((a + math.pi) / (math.tau / 36)) % 3
    K.sink(m, wr & (seg != 0), "window_dim")
    m.paint_top(wr & (seg == 0), "gunmetal2")
    K.sink(m, wr & (seg == 1) & (np.floor((a + math.pi) / (math.tau / 36)) % 4 == 1), "window")
    for k in range(6):
        aa = k * math.tau / 6 + math.pi / 6
        wins.append((math.cos(aa) * (R - 2.5), math.sin(aa) * (R - 2.5)))
    # second tier: gold band ring with stalls (small canopies)
    R2 = 9.5
    m.cylinder((0, 0, 12), R2, 5, "z", "white2")
    m.cylinder((0, 0, 13), R2 + 0.01, 2, "z", gold, only_solid=True)
    m.paint_top(K.disc_mask(m, 0, 0, R2), "white")
    m.paint_top(K.disc_mask(m, 0, 0, R2 - 1.0, R2), gold2)
    cols = ["orange", "blue", "teal", "rust", "hazard", "white2"]
    for k in range(12):
        aa = k * math.tau / 12 + 0.13
        cx, cy = math.cos(aa) * (R - 6.0), math.sin(aa) * (R - 6.0)
        if np.hypot(cx, cy) < R2 + 1.0:
            cx, cy = math.cos(aa) * (R2 + 1.6), math.sin(aa) * (R2 + 1.6)
        m.box(cx - 1, cy - 1, 12, cx + 1, cy + 1, 13, cols[k % len(cols)], only_empty=True)
    # dome: glass with gold ribs, spire beacon
    m.ellipsoid((0, 0, 17), (6.4, 6.4, 5.0), "glass")
    ribs = K.disc_mask(m, 0, 0, 6.6) & (np.abs(np.sin(4 * a)) * d < 0.55)
    m.paint_top(ribs, gold)
    m.paint_top(K.disc_mask(m, -2.0, 2.0, 1.1), "solar_line")
    m.paint_top(K.disc_mask(m, 0, 0, 1.3), gold)
    K.column(m, 0.5, 0.5, 21, 27, "steel")
    K.vox(m, 0.5, 0.5, 27, "lamp_amber")
    m.anchor("lights", 0.5, 0.5)
    # rim lamps on the hub
    for k in range(8):
        aa = k * math.tau / 8 + math.pi / 8
        lamp(m, math.cos(aa) * (R - 0.6), math.sin(aa) * (R - 0.6), "lamp_amber" if k % 2 else "lamp_white")

    avoid = K.rect_mask(m, -28, -21, 28, 21) & ~K.disc_mask(m, 0, 0, R + 2)
    B.finish_deck(m, D, edge, seed=61, n=10, avoid=avoid,
                  lamps=((-29.5, 13.5), (29.5, 13.5), (-29.5, -13.5), (29.5, -13.5)))
    for (wx, wy) in wins:
        m.anchor("windows", wx, wy)
    m.extra = {"notes": "anchors: dock (four docking collars), holo (holo-sign centre, flicker), lights, windows."}
    return m


# ================================================================ ore grinder
# The hub's ore grinder (game name: crusher). Read from above, left to right:
# gravity masts haul delivered chunks into the deep stepped hopper, two
# counter-rotating toothed grinding rolls in its throat chew them, the gravel
# leaves through a wall port onto the conveyor and drops into the receiving
# bin on the right. The flywheel on the drive block south of the hopper spins
# the rolls; control cab and gravel silos fill the rest of the deck.

C_SIZE = (46, 34, 24)
C_DECK = 3
C_HOP = (-21, -5, -1, 15)          # hopper housing (x0 y0 x1 y1)
C_THROAT = (-18.5, 1.5, -3.5, 9.5)  # roll well at the bottom of the funnel
C_ROLLS = [(-14.5, 5.5), (-7.5, 5.5)]
C_ROLL_Z = 4                        # well floor: rolls sit on this layer
C_RIM_Z = 15                        # funnel rim height
C_BELT = (-1, 2, 13, 9)             # conveyor trough inner (x0 y0 x1 y1)
C_BELT_Z = 4
C_BIN = (13, 0, 21, 11)             # receiving bin
C_FLY = (-14.0, -9.5)
C_FLY_Z = 8
C_EMIT = [(-20.0, 14.0), (1.5, 12.5), (1.5, -2.5)]
C_EMIT_Z = 18


def build_crusher():
    sx, sy, sz = C_SIZE
    m = V.Model(sx, sy, sz)
    X, Y = K.xy(m)
    D = C_DECK
    m.polygon(B.chamfer(-22, -16, 22, 16, 4), 0, D - 1, "gunmetal2")
    m.polygon(B.chamfer(-21, -15, 21, 15, 3), 0, D, "gunmetal")
    dm = m.heights() == D
    K.seam_plating(m, dm & K.erode(dm, 1), cell=6, seed=2, hatch=0.0)

    # ---- hopper housing: white walls, orange band, stepped funnel down to the roll well
    hx0, hy0, hx1, hy1 = C_HOP
    m.box(hx0, hy0, 0, hx1, hy1, C_RIM_Z - 3, "white")
    m.box(hx0, hy0, 7, hx1, hy1, 9, "orange", only_solid=True)
    m.box(hx0, hy0, C_RIM_Z - 3, hx1, hy1, C_RIM_Z - 1, "steel2")
    m.box(hx0, hy1 - 2, C_RIM_Z - 1, hx1, hy1, C_RIM_Z + 1, "steel2")          # tall back wall
    tx0, ty0, tx1, ty1 = C_THROAT
    m.g[K.rect_mask(m, hx0 + 2, hy0 + 2, hx1 - 2, hy1 - 2), C_RIM_Z - 2:] = 0     # funnel mouth
    for (pad_, z) in ((3.0, 12), (1.5, 9), (0.0, C_ROLL_Z)):
        m.g[K.rect_mask(m, tx0 - pad_, ty0 - pad_, tx1 + pad_, ty1 + pad_), z:] = 0
    throat = K.rect_mask(m, tx0, ty0, tx1, ty1)
    m.paint_top(throat, "dark")
    # funnel step faces: steel treads, white2 nosing, grate dashes
    for (pad_, z) in ((3.0, 12), (1.5, 9)):
        ring = K.ring_of_rect(m, tx0 - pad_ - 1.5, ty0 - pad_ - 1.5, tx1 + pad_ + 1.5, ty1 + pad_ + 1.5, w=1.5)
        m.paint_top(ring & (m.heights() == z), "steel")
        m.paint_top(ring & (m.heights() == z) & ((np.floor(X) + np.floor(Y)) % 3 == 0), "steel2")
    m.paint_top(K.ring_of_rect(m, tx0 - 1, ty0 - 1, tx1 + 1, ty1 + 1) & (m.heights() == 9), "orange")
    # wall ribs and the hazard rim
    shell = K.ring_of_rect(m, hx0, hy0, hx1, hy1)
    rib = shell & ((np.floor(X) + np.floor(Y)) % 4 == 0)
    ii, jj = np.nonzero(rib)
    for z in range(D, C_RIM_Z - 3):
        sel = m.g[ii, jj, z] == V.M["white"]
        m.g[ii[sel], jj[sel], z] = V.M["white2"]
    K.hazard(m, K.ring_of_rect(m, hx0, hy0, hx1, hy1, w=2) & (m.heights() >= C_RIM_Z), period=6)
    for (px_, py_) in ((hx0 + 1, hy0 + 1), (hx1 - 1, hy0 + 1), (hx1 - 1, hy1 - 1)):
        m.box(px_ - 1, py_ - 1, 0, px_ + 1, py_ + 1, C_RIM_Z + (3 if py_ > 0 else 1), "steel")
        m.paint_top(K.rect_mask(m, px_ - 1, py_ - 1, px_ + 1, py_ + 1), "orange")
    lamp(m, hx1 - 1, hy1 - 1, "lamp_amber")
    cx, cy = (tx0 + tx1) / 2, (ty0 + ty1) / 2
    m.anchor("mouth", cx, cy)
    m.anchor("nip", cx, cy)
    # gravel port in the east wall feeding the belt
    m.g[K.rect_mask(m, hx1 - 2, C_BELT[1] + 1, hx1 + 0.5, C_BELT[3] - 1), C_BELT_Z:C_BELT_Z + 4] = 0
    m.paint_top(K.rect_mask(m, hx1 - 2, C_BELT[1] + 1, hx1 + 0.5, C_BELT[3] - 1) & (m.heights() <= C_BELT_Z + 1), "dark")

    # ---- drive block south of the hopper: flywheel well, drive belt, louvres, exhaust
    m.box(-21, -14, 0, -1, -6, 7, "white2")
    m.box(-21, -14, 3, -1, -6, 4, "orange", only_solid=True)
    m.paint_top(K.rect_mask(m, -21, -14, -1, -6), "white")
    m.paint_top(K.ring_of_rect(m, -21, -14, -1, -6), "white2")
    fx_, fy_ = C_FLY
    K.sink(m, K.disc_mask(m, fx_, fy_, 4.6), "gunmetal2", depth=1)
    m.paint_top(K.disc_mask(m, fx_, fy_, 4.6, 5.2), "hazard_k")
    # drive belt: dark band from the flywheel up the hopper wall to the roll axle
    for (bx, by) in ((fx_ - 3.2, -5.6), (fx_ + 3.2, -5.6)):
        m.box(bx - 0.5, -6, D, bx + 0.5, -4, 10, "gunmetal2")
    K.louvre(m, -8, -13, -3, -7, along="x")
    m.box(-6, -12, 7, -3, -8, 9, "gunmetal")
    K.rivets(m, K.ring_of_rect(m, -6, -12, -3, -8), every=2, mat="steel2")
    K.chimney(m, -19.0, -12.0, 1.6, 7, 13, band="orange", lamp="lamp_red")
    m.anchor("vent", -19.0, -12.0)

    # ---- conveyor trough east of the hopper: walls with chevron caps, dark floor
    bx0, by0, bx1, by1 = C_BELT
    m.box(bx0, by0 - 1, 0, bx1, by1 + 1, C_BELT_Z + 2, "steel2")
    m.g[K.rect_mask(m, bx0, by0, bx1, by1), C_BELT_Z:] = 0
    m.paint_top(K.rect_mask(m, bx0, by0, bx1, by1), "dark")
    K.chevrons(m, K.rect_mask(m, bx0, by1, bx1, by1 + 1), along="x", period=4)
    K.chevrons(m, K.rect_mask(m, bx0, by0 - 1, bx1, by0), along="x", period=4)
    # gantry arch over the belt with a lamp
    for gx in (5.0,):
        m.box(gx - 1, by0 - 1, C_BELT_Z + 2, gx + 1, by0, 11, "gunmetal")
        m.box(gx - 1, by1, C_BELT_Z + 2, gx + 1, by1 + 1, 11, "gunmetal")
        m.box(gx - 1, by0 - 1, 10, gx + 1, by1 + 1, 11, "orange")
        m.paint_top(K.rect_mask(m, gx - 1, by0 - 1, gx + 1, by1 + 1) & ((np.floor(Y)) % 2 == 0), "orange2")
        lamp(m, gx, (by0 + by1) / 2, "lamp_amber")
    m.anchor("belt_in", bx0 + 0.5, (by0 + by1) / 2)
    m.anchor("belt_out", bx1 - 0.5, (by0 + by1) / 2)

    # ---- receiving bin: open-top box, gravel heap inside
    rx0, ry0, rx1, ry1 = C_BIN
    m.box(rx0, ry0, 0, rx1, ry1, 10, "white")
    m.box(rx0, ry0, 5, rx1, ry1, 6, "orange", only_solid=True)
    m.g[K.rect_mask(m, rx0 + 1.5, ry0 + 1.5, rx1 - 1.5, ry1 - 1.5), 4:] = 0
    rng = random.Random(9)
    bcx, bcy = (rx0 + rx1) / 2, (ry0 + ry1) / 2
    heap = K.rect_mask(m, rx0 + 1.5, ry0 + 1.5, rx1 - 1.5, ry1 - 1.5)
    for (i, j) in zip(*np.nonzero(heap)):
        d = math.hypot(X[i, j] - bcx, Y[i, j] - bcy)
        h = int(max(4, 9 - d * 1.1 + rng.random() * 1.5))
        m.g[i, j, 4:h] = V.M[rng.choice(["ore_grey", "rock1", "rock4", "rock2", "ore_grey"])]
    m.paint_top(K.ring_of_rect(m, rx0, ry0, rx1, ry1), "white2")
    K.hazard(m, K.ring_of_rect(m, rx0, ry0, rx1, ry1) & (np.floor(X) == rx0), period=4)
    m.anchor("bin", bcx, bcy)
    lamp(m, rx1 - 0.5, ry1 - 0.5, "lamp_red")

    # ---- control cab north of the belt: amber window strip, roof AC, antenna
    B.block(m, 4, 10, 12, 15, 9, band="orange", seed=11, cell=4)
    K.window_strip(m, 4, 12, 10, along="x", pane=2, bright=2)
    m.anchor("windows", 8, 10.5)
    K.hvac(m, 6, 12, 9, 14, 9, h=2)
    K.antenna(m, 11.0, 14.0, 9, 14, tip="lamp_red")
    m.anchor("lights", 11.0, 14.0)

    # ---- gravel silos south of the belt, piped to the bin
    for (sx_, sy_) in ((7.0, -8.5), (15.0, -8.5)):
        K.silo(m, sx_, sy_, 3.8, D, 12)
    K.pipe_x(m, 3, 19, -3.5, 6)
    K.pipe_y(m, -3.5, 0, 17.5, 6)

    # ---- gravity masts (hopper's north-west corner, either side of the belt port):
    # tall gunmetal posts with tractor discs on top
    for (ex, ey) in C_EMIT:
        m.cylinder((ex, ey, 0), 1.3, C_EMIT_Z - 3, "z", "gunmetal2")
        m.cylinder((ex, ey, C_EMIT_Z - 3), 2.6, 2, "z", "gunmetal")
        m.paint_top(K.disc_mask(m, ex, ey, 2.6), "gunmetal")
        m.paint_top(K.disc_mask(m, ex, ey, 1.9, 2.6), "tractor_dim")
        m.paint_top(K.disc_mask(m, ex, ey, 1.0), "tractor")
        m.anchor("emitters", ex, ey)

    # ---- hazard light strip along the south kerb (10 lamps)
    m.box(-19, -16, 0, 19, -15, 4, "gunmetal2")
    K.chevrons(m, K.rect_mask(m, -19, -16, 19, -15), along="x", centre=0, period=4)
    for k in range(10):
        lx = -17.5 + k * 3.9
        K.vox(m, lx, -15.5, 4, "lamp_amber" if k % 2 == 0 else "hazard_k")
        m.anchor("strip", lx, -15.5)
    for (lx, ly) in ((20.5, 13.5), (-21.5, -14.5)):
        lamp(m, lx, ly, "lamp_red")

    m.parts = {
        "gear_l": dict(sprite="vx_crusher_gear", pos=gp(*C_ROLLS[0]), pivot=[0, 0], z=C_ROLL_Z, spin=True,
                       dir=1, rpm=30),
        "gear_r": dict(sprite="vx_crusher_gear", pos=gp(*C_ROLLS[1]), pivot=[0, 0], z=C_ROLL_Z, spin=True,
                       dir=-1, rpm=30),
        "fly": dict(sprite="vx_crusher_fly", pos=gp(*C_FLY), pivot=[0, 0], z=C_FLY_Z - 1, spin=True, dir=1),
        "belt": dict(sprite="vx_crusher_belt_%d", pos=gp((C_BELT[0] + C_BELT[2]) / 2, (C_BELT[1] + C_BELT[3]) / 2),
                     pivot=[0, 0], z=C_BELT_Z, frames=4, fps=10),
    }
    m.extra = {"emit_z": C_EMIT_Z, "rim_z": C_RIM_Z, "roll_z": C_ROLL_Z, "belt_z": C_BELT_Z,
               "notes": "Ore grinder. parts: gear_l / gear_r grinding rolls (same sprite, counter-rotating) in the "
                        "hopper throat; fly = drive flywheel; belt = 4 looping conveyor frames (gravel moves +x). "
                        "anchors: mouth / nip (hopper centre, roll nip), belt_in / belt_out (conveyor ends), bin "
                        "(receiving bin), emitters (gravity mast tops at emit_z voxels), strip (10 hazard lights, "
                        "chase left to right), vent (exhaust), windows, lights."}
    return m


def build_crusher_gear():
    """Grinding roll seen from above: hardened steel teeth around a gunmetal
    drum, orange hub; hazard tips on one side make the spin readable."""
    n = 9
    m = V.Model(n, n, 6)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    body = r < 3.0
    tooth = (r < 4.4) & (np.cos(9 * a) > 0.1) & ~body
    ridge = body & (np.abs(np.sin(3 * a)) * r < 0.7) & (r > 1.2)
    h = np.zeros(r.shape, int)
    mat = np.zeros(r.shape, int)
    h[tooth], mat[tooth] = 4, V.M["steel"]
    h[body], mat[body] = 5, V.M["gunmetal"]
    h[ridge], mat[ridge] = 6, V.M["steel2"]
    hub = r < 1.2
    h[hub], mat[hub] = 6, V.M["orange"]
    for i in range(n):
        for j in range(n):
            if h[i, j]:
                m.g[i, j, :h[i, j]] = V.M["gunmetal2"]
                m.g[i, j, h[i, j] - 1] = mat[i, j]
    m.paint_top(tooth & (np.abs(a) < 0.8) & (r > 3.6), "hazard")
    m.paint_top(r < 0.6, "orange2")
    return m


def build_crusher_fly():
    """Drive flywheel: heavy rim, four spokes, orange hub with a hazard mark."""
    n = 9
    m = V.Model(n, n, 4)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    rim = (r < 4.4) & (r > 3.2)
    spoke = (r <= 3.2) & (np.abs(np.sin(2 * a)) * r < 0.6)
    hub = r < 1.4
    for msk, hh, mat in ((rim, 3, "steel"), (spoke, 2, "steel2"), (hub, 4, "orange")):
        ii, jj = np.nonzero(msk)
        m.g[ii, jj, 0:hh - 1] = V.M["gunmetal2"]
        m.g[ii, jj, hh - 1] = V.M[mat]
    m.paint_top(rim & (np.abs(a) < 0.45), "hazard")
    m.paint_top(r < 0.6, "orange2")
    return m


def build_crusher_belt(frame):
    """Conveyor belt frame (trough inner size): cleats every 4 voxels move one
    voxel a frame, so 4 frames loop; static side rollers."""
    x0, y0, x1, y1 = C_BELT
    L, W = x1 - x0, y1 - y0
    m = V.Model(L, W, 3)
    m.g[:, :, 0] = V.M["gunmetal2"]
    for i in range(L):
        if (i - frame) % 4 == 0:
            m.g[i, 1:W - 1, 0:2] = V.M["dark"]
            m.g[i, 1:W - 1, 1] = V.M["gunmetal"]
    for i in range(L):
        for j in (0, W - 1):
            m.g[i, j, 0:2] = V.M["steel2"]
            if i % 2 == 0:
                m.g[i, j, 2] = V.M["steel"]
    return m


# ================================================================ main

MODELS = {
    "vx_struct_factory": build_factory,
    "vx_struct_dronefab": build_dronefab,
    "vx_struct_dronefab_arm": build_dronefab_arm,
    "vx_struct_shipyard": build_shipyard,
    "vx_struct_tradeport": build_tradeport,
    "vx_crusher": build_crusher,
    "vx_crusher_gear": build_crusher_gear,
    "vx_crusher_fly": build_crusher_fly,
    **{"vx_crusher_belt_%d" % f: (lambda f=f: build_crusher_belt(f)) for f in range(4)},
}


def main(argv):
    fast = "--fast" in argv
    names = [a for a in argv if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-24s %dx%d voxels, depth %d (max h %d), anchors %s parts %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}, list(m.parts)))


if __name__ == "__main__":
    main(sys.argv[1:])
