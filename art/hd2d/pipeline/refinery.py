"""Orbital ore refinery: static body + animated parts, rendered as HD-2D map sets.

Run from the repo root:  python3 art/hd2d/pipeline/refinery.py
Outputs (godot/assets/hd2d/):
  refinery_body_*        static structure (+ refinery_body.json with parts/anchors)
  refinery_drum_*        rotary crusher drum (rotate around its centre)
  refinery_crane_*       cargo crane arm (rotate around "pivot")
  refinery_conveyor_0..5 looping conveyor belt frames
  refinery_fan_*         cooling fan (rotate around its centre)
Preview sheet: art/hd2d/previews/refinery_sheet.png

Layout is in Blender XY (y up). Manifest positions are game sprite-local
(x, -y) from the sprite centre. Part entries:
  "pos":   where the part's pivot sits in the body sprite (game px)
  "pivot": the pivot inside the part sprite, relative to the part sprite centre
  "angle_deg": rest rotation (game convention, +x toward +y, i.e. clockwise)
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import common as C  # noqa: E402
import kit_station as K  # noqa: E402

W, H = 144, 116          # body sprite size; structure spans ~130 x 106 (wings included)

# ------------------------------------------------------------- layout (XY)
DOCK = (-46.0, -28.0)    # landing pad centre
PAD_R = 14.5
HOPPER = (-48.0, 19.0)   # ore intake hopper
CRUSHER = (-24.0, 19.0)  # crusher housing / drum centre
DRUM_R = 8.0
CONV = (1.0, 19.0)       # conveyor centre
CONV_L, CONV_W = 28, 8
FURNACE = (31.0, 16.0)
FURN_SIZE = (32.0, 36.0)
MOUTH = (19.5, 19.0)     # glowing furnace mouth (conveyor end)
CRUCIBLE = (31.0, 16.0)
STACKS = [(41.5, 28.5), (41.5, 5.0)]
STACK_TOP = 26.0
SILOS = [(57.0, 27.0), (57.0, 12.0), (57.0, -3.0)]
SILO_R = 6.5
HAB = (6.0, -39.0)       # habitat / control module centre
CUPOLA = (-19.0, -39.0)
CRANE = (-33.0, -4.0)    # crane pivot (on the rail)
CRANE_REACH = 27.0
FAN = (4.0, -15.0)
FAN_R = 6.0

M = {}


def _p(x, y):
    """Blender XY -> game sprite-local (x, -y)."""
    return [round(x, 2), round(-y, 2)]


# ================================================================== the body


def build_deck():
    deck = [(-36, -27), (46, -27), (49, -24), (49, 33), (46, 36), (-57, 36),
            (-60, 33), (-60, 9), (-57, 6), (-36, 6)]
    C.prism("deck", deck, 2.5, 0.0, M["gun"], bevel=0.8)
    # lighter edge trim rail around the deck
    for p0, p1 in zip(deck, deck[1:] + deck[:1]):
        K.bar(p0, p1, 0.55, 2.7, M["light_steel"], 6)
    # raised steel platforms per process zone; the gunmetal between them reads as trenches
    for nm, (x0, y0, x1, y1) in {"plat_intake": (-59, 8, -13, 35), "plat_proc": (-12, 23, 14, 35),
                                 "plat_lowl": (-35, -26, -12, -8), "plat_lowr": (16, -26, 48, -3),
                                 "plat_mid": (-11, -26, 15, -9)}.items():
        C.box(nm, (x1 - x0, y1 - y0, 1.2), loc=((x0 + x1) / 2, (y0 + y1) / 2, 2.9), material=M["deck_steel"], bevel=0.5)
    # exposed girder ends along the deck rim (structural read)
    for x in range(-52, 47, 6):
        C.box(f"gird_t{x}", (1.4, 2.4, 1.6), loc=(x, 36.4, 1.4), material=M["light_steel"], bevel=0.3)
    for x in range(-30, 47, 6):
        C.box(f"gird_b{x}", (1.4, 2.4, 1.6), loc=(x, -27.4, 1.4), material=M["light_steel"], bevel=0.3)
    for y in range(-22, 33, 6):
        C.box(f"gird_r{y}", (2.4, 1.4, 1.6), loc=(49.4, y, 1.4), material=M["light_steel"], bevel=0.3)
    # neck to the habitat
    C.box("neck", (10, 6, 3.0), loc=(-2, -28.5, 1.5), material=M["steel"], bevel=0.5)
    C.box("neck2", (8, 6, 3.0), loc=(26, -28.5, 1.5), material=M["steel"], bevel=0.5)


def build_dock():
    cx, cy = DOCK
    oct_ = K.ngon(8, PAD_R / math.cos(math.pi / 8), math.pi / 8, DOCK)
    C.prism("pad_base", oct_, 3.0, 0.0, M["gun"], bevel=0.7)
    ring = C.prism("pad_ring", K.ngon(8, (PAD_R - 0.8) / math.cos(math.pi / 8), math.pi / 8, DOCK),
                   0.9, 3.0, M["hazard"], bevel=0.2)
    cut = C.prism("pad_ring_cut", K.ngon(8, (PAD_R - 3.6) / math.cos(math.pi / 8), math.pi / 8, DOCK),
                  3.0, 2.0, None, bevel=0)
    K.boolean_cut(ring, cut)
    C.prism("pad_floor", K.ngon(8, (PAD_R - 3.4) / math.cos(math.pi / 8), math.pi / 8, DOCK),
            0.6, 3.0, M["steel"], bevel=0.2)
    # landing circle and crosshair marks
    circ = C.cyl("pad_circle", 6.5, 0.3, loc=(cx, cy, 3.75), material=M["white_s"], verts=32, bevel=0)
    K.boolean_cut(circ, C.cyl("pad_circle_cut", 5.3, 2, loc=(cx, cy, 3.75), verts=32, bevel=0))
    for a in range(4):
        ang = a * math.pi / 2
        C.box(f"tick{a}", (3.0, 0.9, 0.3), loc=(cx + math.cos(ang) * 8.2, cy + math.sin(ang) * 8.2, 3.75),
              material=M["white_s"], bevel=0, rot=(0, 0, ang))
    C.box("pad_H1", (0.9, 5, 0.3), loc=(cx - 1.6, cy, 3.75), material=M["orange_s"], bevel=0)
    C.box("pad_H2", (0.9, 5, 0.3), loc=(cx + 1.6, cy, 3.75), material=M["orange_s"], bevel=0)
    C.box("pad_H3", (3.2, 0.9, 0.3), loc=(cx, cy, 3.75), material=M["orange_s"], bevel=0)
    lights = []
    for i, (x, y) in enumerate(K.ngon(8, PAD_R - 0.2, math.pi / 8, DOCK)):
        mt = M["lamp_green"] if i in (3, 4) else M["lamp_amber"]
        K.lamp((x, y, 4.4), 0.9, mt, M["dark"])
        lights.append((x, y))
    # connecting gantry to the deck
    K.truss((cx + 9, cy + 9), (-32, -8), 4, 2.0, M["steel_s"])
    # pad control booth
    C.box("booth", (6, 5, 5), loc=(-32.5, -21, 2.5), material=M["white"], bevel=0.6)
    K.window_row((-34.5, -19.6), 3, (2.0, 0), (1.3, 0.9), 5.3, M["dark"], M["window"], seed=3)
    return lights


def build_hopper():
    cx, cy = HOPPER
    body = C.box("hopper", (20, 20, 10), loc=(cx, cy, 5.0), material=M["light_steel"], bevel=0.6)
    cutter = C.cyl("hopper_cut", 4.0, 9.5, loc=(cx, cy, 10.4), verts=4, bevel=0,
                   rot=(0, 0, math.pi / 4), r2=12.6)
    K.boolean_cut(body, cutter)
    C.box("hopper_pit", (5, 5, 1), loc=(cx, cy, 5.6), material=M["pit"], bevel=0)
    # ore heaped in the funnel
    rnd = random.Random(4)
    for i in range(16):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0.5, 6.0)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        z = 6.0 + r * 0.6
        K.rock(f"hore{i}", rnd.uniform(1.2, 2.0), (x, y, z), M["ore2"] if i % 3 else M["ore"], seed=i)
    # hazard rim strips
    for k, (dx, dy, sx, sy) in enumerate([(0, 9.2, 19.5, 1.8), (0, -9.2, 19.5, 1.8),
                                          (9.2, 0, 1.8, 17), (-9.2, 0, 1.8, 17)]):
        C.box(f"hrim{k}", (sx, sy, 0.6), loc=(cx + dx, cy + dy, 10.1), material=M["hazard_s"], bevel=0.1)
    # corner posts with amber intake lamps
    for k, (dx, dy) in enumerate([(-10, -10), (10, -10), (-10, 10), (10, 10)]):
        C.box(f"hpost{k}", (3.6, 3.6, 12), loc=(cx + dx, cy + dy, 6), material=M["orange_s"], bevel=0.6)
    # feed chute into the crusher
    C.box("chute", (6, 8, 6), loc=(cx + 11.5, cy, 5), material=M["gun_s"], bevel=0.5)
    C.box("chute_top", (5, 6.5, 0.6), loc=(cx + 11.5, cy, 8.1), material=M["grille"], bevel=0.1)
    return [(cx - 10, cy - 10), (cx + 10, cy + 10)]


def build_crusher():
    cx, cy = CRUSHER
    h = C.box("crusher", (22, 24, 9), loc=(cx, cy, 4.5), material=M["orange"], bevel=0.8)
    cut = C.cyl("crusher_cut", DRUM_R + 1.2, 20, loc=(cx, cy, 8), verts=32, bevel=0)
    K.boolean_cut(h, cut)
    C.cyl("crusher_well", DRUM_R + 1.3, 1, loc=(cx, cy, 2.4), material=M["pit"], verts=32, bevel=0)
    # armoured collar around the drum well
    collar = C.cyl("collar", DRUM_R + 2.8, 1.2, loc=(cx, cy, 9.4), material=M["steel_s"], verts=32, bevel=0.3)
    K.boolean_cut(collar, C.cyl("collar_cut", DRUM_R + 1.2, 4, loc=(cx, cy, 9.4), verts=32, bevel=0))
    for i in range(8):
        a = i * math.tau / 8 + math.pi / 8
        C.cyl(f"bolt{i}", 0.6, 0.6, loc=(cx + math.cos(a) * (DRUM_R + 2.0), cy + math.sin(a) * (DRUM_R + 2.0), 10.2),
              material=M["light_steel"], verts=8, bevel=0.1)
    # drive motor on the top edge + gearbox
    C.cyl("motor", 2.6, 10, loc=(cx - 2, cy + 12.5, 7), material=M["gun_s"], verts=16, bevel=0.4,
          rot=(0, math.pi / 2, 0))
    C.box("gearbox", (5, 4, 7), loc=(cx + 6, cy + 12, 5.5), material=M["steel"], bevel=0.5)
    for i in range(4):
        C.box(f"mfin{i}", (0.6, 6.2, 0.6), loc=(cx - 6 + i * 2.2, cy + 12.5, 9.6), material=M["light_steel"], bevel=0.1)
    # hazard band on the lower edge
    C.box("crusher_haz", (20, 1.6, 0.5), loc=(cx, cy - 11.2, 9.1), material=M["hazard_s"], bevel=0.1)


def build_conveyor_channel():
    cx, cy = CONV
    x0, x1 = cx - CONV_L / 2 - 1, cx + CONV_L / 2 + 1
    C.box("conv_bed", (x1 - x0, CONV_W + 1, 1), loc=(cx, cy, 3.0), material=M["pit"], bevel=0)
    for s in (-1, 1):
        C.box(f"conv_rail{s}", (x1 - x0 + 2, 2.0, 4.5), loc=(cx, cy + s * (CONV_W / 2 + 1.0), 2.25),
              material=M["steel_s"], bevel=0.4)
        C.box(f"conv_haz{s}", (x1 - x0, 0.8, 0.3), loc=(cx, cy + s * (CONV_W / 2 + 1.0), 4.6),
              material=M["hazard_s"], bevel=0)
        for i in range(5):
            C.box(f"conv_post{s}{i}", (1.6, 2.6, 5.2), loc=(x0 + 2 + i * 6.5, cy + s * (CONV_W / 2 + 1.0), 2.6),
                  material=M["gun_s"], bevel=0.3)


def build_furnace():
    cx, cy = FURNACE
    sx, sy = FURN_SIZE
    # lower orange block, white roof tier, steel top deck
    low = C.prism("furn_low", [(cx - sx / 2, cy - sy / 2), (cx + sx / 2 - 3, cy - sy / 2), (cx + sx / 2, cy - sy / 2 + 3),
                         (cx + sx / 2, cy + sy / 2 - 3), (cx + sx / 2 - 3, cy + sy / 2), (cx - sx / 2, cy + sy / 2)],
            10, 0.0, M["orange"], bevel=0.9)
    roof = C.box("furn_roof", (sx - 6, sy - 6, 4), loc=(cx + 1, cy, 12), material=M["white"], bevel=0.8)
    # furnace mouth: a notch cut through roof + wall, glowing inside
    mcut = C.box("mouth_cut", (9, 10, 20), loc=(MOUTH[0] - 1, MOUTH[1], 12), bevel=0)
    K.boolean_cut(roof, mcut)
    mcut2 = C.box("mouth_cut2", (9, 10, 20), loc=(MOUTH[0] - 1, MOUTH[1], 14), bevel=0)
    K.boolean_cut(low, mcut2)
    C.box("mouth_glow", (8.6, 9.6, 1), loc=(MOUTH[0] - 1, MOUTH[1], 3.6), material=M["furnace"], bevel=0)
    C.box("mouth_core", (5, 6, 1), loc=(MOUTH[0] + 0.5, MOUTH[1], 3.9), material=M["furnace_hot"], bevel=0.3)
    rnd = random.Random(9)
    for i in range(6):
        K.rock(f"mo{i}", rnd.uniform(0.8, 1.2), (MOUTH[0] - 4 + rnd.uniform(0, 6), MOUTH[1] + rnd.uniform(-3.5, 3.5), 4.3),
               M["ore_hot"], seed=40 + i)
    # mouth lintel bars (heat shield)
    for i in range(3):
        C.box(f"lintel{i}", (0.9, 10.5, 1.0), loc=(MOUTH[0] + 3.6 - i * 3.0, MOUTH[1], 14.6 if i == 0 else 10.4),
              material=M["gun_s"], bevel=0.2)
    # central crucible dome with a glowing seam ring
    cx2, cy2 = CRUCIBLE
    C.cyl("cruc_base", 8.0, 2, loc=(cx2 + 2, cy2, 14.5), material=M["steel_s"], verts=32, bevel=0.5)
    glow = C.cyl("cruc_ring", 6.8, 1.0, loc=(cx2 + 2, cy2, 15.8), material=M["furnace"], verts=32, bevel=0)
    K.boolean_cut(glow, C.cyl("cruc_ring_cut", 5.9, 4, loc=(cx2 + 2, cy2, 15.8), verts=32, bevel=0))
    C.sphere("cruc_dome", 5.9, loc=(cx2 + 2, cy2, 15.5), material=M["gun_s"], seg=32, scale=(1, 1, 0.55))
    C.cyl("cruc_cap", 2.0, 1.2, loc=(cx2 + 2, cy2, 18.6), material=M["light_steel"], verts=16, bevel=0.3)
    for i in range(6):
        a = i * math.tau / 6
        C.box(f"rib{i}", (5.0, 0.8, 1.4), loc=(cx2 + 2 + math.cos(a) * 3.4, cy2 + math.sin(a) * 3.4, 17.1),
              material=M["steel_s"], bevel=0.2, rot=(0, 0, a))
    # heat vents along the roof (glowing slots)
    K.vent_slats((cx + 3, cy - 13.2), (14, 3.4), 7, 14.4, M["gun_s"], M["vent_glow"], M["gun_s"], "X")
    K.vent_slats((cx + 3, cy + 13.2), (14, 3.4), 7, 14.4, M["gun_s"], M["vent_glow"], M["gun_s"], "X")
    # exhaust stacks
    for i, (x, y) in enumerate(STACKS):
        C.cyl(f"stack_base{i}", 5.0, 3, loc=(x, y, 15), material=M["steel_s"], verts=24, bevel=0.5)
        C.cyl(f"stack{i}", 3.6, STACK_TOP - 14, loc=(x, y, (STACK_TOP + 14) / 2), material=M["gun_s"], verts=24, bevel=0.3)
        C.cyl(f"stack_band{i}", 3.9, 1.2, loc=(x, y, STACK_TOP - 3), material=M["hazard_s"], verts=24, bevel=0.1)
        lip = C.cyl(f"stack_lip{i}", 4.2, 1.2, loc=(x, y, STACK_TOP), material=M["light_steel"], verts=24, bevel=0.3)
        K.boolean_cut(lip, C.cyl(f"stack_lipc{i}", 2.8, 4, loc=(x, y, STACK_TOP + 1), verts=24, bevel=0))
        C.cyl(f"stack_in{i}", 2.9, 0.6, loc=(x, y, STACK_TOP - 0.4), material=M["vent_glow"], verts=24, bevel=0)
        C.cyl(f"stack_soot{i}", 1.8, 0.6, loc=(x, y, STACK_TOP - 0.2), material=M["pit"], verts=16, bevel=0)
        K.lamp((x + 3.4, y + 3.4, STACK_TOP + 0.8), 0.7, M["lamp_red"])
    # heat-shield plates and hazard border around the mouth, roof handrail
    C.box("mouth_haz_t", (10, 1.4, 0.5), loc=(MOUTH[0] + 1, MOUTH[1] + 6.2, 14.2), material=M["hazard_s"], bevel=0.1)
    C.box("mouth_haz_b", (10, 1.4, 0.5), loc=(MOUTH[0] + 1, MOUTH[1] - 6.2, 14.2), material=M["hazard_s"], bevel=0.1)
    rx0, rx1, ry0, ry1 = cx - sx / 2 + 4.2, cx + sx / 2 - 2.2, cy - sy / 2 + 3.2, cy + sy / 2 - 3.2
    for p0, p1 in [((rx0 + 7, ry1), (rx1, ry1)), ((rx1, ry1), (rx1, ry0)), ((rx1, ry0), (rx0 + 7, ry0))]:
        K.bar(p0, p1, 0.35, 14.6, M["light_steel"], 6)
    K.pipe([(CRUCIBLE[0] + 6.5, CRUCIBLE[1] + 3), (STACKS[0][0] - 2, CRUCIBLE[1] + 3), (STACKS[0][0] - 2, STACKS[0][1] - 4)],
           0.8, 15.2, M["brass"], M["gun_s"], flange=False)
    K.pipe([(CRUCIBLE[0] + 6.5, CRUCIBLE[1] - 3), (STACKS[1][0] - 2, CRUCIBLE[1] - 3), (STACKS[1][0] - 2, STACKS[1][1] + 4)],
           0.8, 15.2, M["brass"], M["gun_s"], flange=False)
    # roof greebles
    K.greebles((cx - 11, cy - 10, cx + 13, cy + 10), 14.0, 14, [M["steel_s"], M["gun_s"], M["light_steel"]],
               seed=11, size=(1.0, 2.6), hmax=1.4,
               avoid=[(cx - 8, cy - 9, cx + 12, cy + 9), (MOUTH[0] - 6, MOUTH[1] - 6, MOUTH[0] + 4, MOUTH[1] + 6)])
    return [(MOUTH[0], MOUTH[1]), (CRUCIBLE[0] + 2, CRUCIBLE[1])]


def build_silos():
    tops = []
    for i, (x, y) in enumerate(SILOS):
        C.cyl(f"silo_skirt{i}", SILO_R + 1.2, 3, loc=(x, y, 1.5), material=M["gun_s"], verts=8, bevel=0.5,
              rot=(0, 0, math.pi / 8))
        C.cyl(f"silo{i}", SILO_R, 12, loc=(x, y, 6), material=M["white_s"], verts=32, bevel=0.6)
        C.cyl(f"silo_ring{i}", SILO_R + 0.4, 1.0, loc=(x, y, 11.6), material=M["steel_s"], verts=32, bevel=0.2)
        C.sphere(f"silo_dome{i}", SILO_R - 0.3, loc=(x, y, 12), material=M["white_s"], seg=32, scale=(1, 1, 0.5))
        ring = C.cyl(f"silo_walk{i}", SILO_R + 0.2, 0.6, loc=(x, y, 13.0), material=M["grille"], verts=32, bevel=0)
        K.boolean_cut(ring, C.cyl(f"silo_walkc{i}", SILO_R - 1.3, 3, loc=(x, y, 13.0), verts=32, bevel=0))
        C.cyl(f"silo_cap{i}", 3.4, 1.0, loc=(x, y, 14.6), material=M["orange_s"], verts=24, bevel=0.3)
        C.cyl(f"silo_hatch{i}", 1.6, 1.2, loc=(x, y, 15.4), material=M["steel_s"], verts=16, bevel=0.3)
        K.lamp((x + 4.4, y + 3.6, 14.2), 0.6, M["lamp_amber"])
        tops.append((x + 4.4, y + 3.6))
    # catwalk spine linking the silos and output pipes from the furnace
    C.box("silo_walk", (2.5, 34, 1.2), loc=(SILOS[0][0] - 8.3, 12, 3.2), material=M["grille"], bevel=0.2)
    for y in (27, 12, -3):
        K.pipe([(47, y + 2.5), (51.5, y + 2.5)], 1.0, 8.5, M["brass"], M["steel_s"], flange=False)
    K.pipe([(47, -9), (52, -9), (52, -14), (40, -14), (40, -27)], 1.1, 4.0, M["steel_s"], M["gun_s"])
    return tops


def build_habitat():
    cx, cy = HAB
    out = [(-26, -30), (34, -30), (38, -34), (38, -44), (34, -48), (-26, -48), (-29, -44), (-29, -34)]
    out = [(x, y + 0) for x, y in out]
    C.prism("hab_low", out, 7.0, 0.0, M["steel"], bevel=0.8)
    C.prism("hab_up", [(-12, -33.5), (26, -33.5), (28, -35.5), (28, -42.5), (26, -44.5), (-12, -44.5)],
            4.0, 7.0, M["white"], bevel=0.6)
    C.box("hab_band", (64, 1.2, 0.6), loc=(4.5, -30.9, 7.1), material=M["orange_s"], bevel=0.1)
    C.box("hab_band2", (64, 1.2, 0.6), loc=(4.5, -47.1, 7.1), material=M["orange_s"], bevel=0.1)
    # window rows along both roof edges and the upper tier
    for x in (-10.5, 9.5, 29.0):
        C.box(f"hab_seg{x}", (3.0, 18.4, 0.8), loc=(x, -39, 7.0), material=M["orange_s"], bevel=0.3)
    for k, x0 in enumerate((-24.0, -6.5, 13.0)):
        K.window_row((x0 + 0.8, -32.0), 4, (3.6, 0), (1.8, 1.0), 7.3, M["dark"], M["window"], M["window_dim"], seed=5 + k)
        K.window_row((x0 + 0.8, -46.0), 4, (3.6, 0), (1.8, 1.0), 7.3, M["dark"], M["window"], M["window_dim"], seed=15 + k)
    K.window_row((-8.0, -35.6), 5, (3.6, 0), (1.8, 0.9), 11.2, M["dark"], M["window"], M["window_dim"], seed=7)
    # control cupola: hexagonal tower with a ring of lit windows
    ccx, ccy = CUPOLA
    C.cyl("cup_base", 8.0, 12, loc=(ccx, ccy, 6), material=M["white_s"], verts=6, bevel=0.8, rot=(0, 0, math.pi / 6))
    C.cyl("cup_glass", 6.6, 1.2, loc=(ccx, ccy, 12.4), material=M["window"], verts=6, bevel=0.2, rot=(0, 0, math.pi / 6))
    C.cyl("cup_roof", 5.0, 2.0, loc=(ccx, ccy, 13.4), material=M["steel_s"], verts=6, bevel=0.5, rot=(0, 0, math.pi / 6))
    for i in range(6):
        a = i * math.tau / 6 + math.pi / 6
        C.box(f"cup_mull{i}", (2.6, 0.7, 1.0), loc=(ccx + math.cos(a) * 5.8, ccy + math.sin(a) * 5.8, 13.0),
              material=M["gun_s"], bevel=0.1, rot=(0, 0, a))
    C.cyl("cup_mast", 0.5, 6, loc=(ccx, ccy, 16), material=M["light_steel"], verts=8, bevel=0)
    K.lamp((ccx, ccy, 19.2), 0.8, M["lamp_red"])
    # antennas, sensor dish and roof gear on the upper tier
    for i, (x, y) in enumerate([(30.5, -35), (30.5, -43.5)]):
        C.cyl(f"ant{i}", 0.45, 9, loc=(x, y, 11), material=M["light_steel"], verts=8, bevel=0)
        K.bar((x - 3, y), (x + 3, y), 0.3, 13.0 + i, M["light_steel"], 6)
        K.bar((x - 2, y), (x + 2, y), 0.3, 14.5 + i, M["light_steel"], 6)
        K.lamp((x, y, 15.8 + i), 0.6, M["lamp_red"])
    dish = C.sphere("dish", 4.2, loc=(19.5, -39, 12.5), material=M["white_s"], seg=24, scale=(1, 1, 0.3))
    K.boolean_cut(dish, C.sphere("dish_cut", 3.9, loc=(19.5, -39, 13.6), seg=24, scale=(1, 1, 0.3)))
    C.cyl("dish_feed", 0.4, 3, loc=(19.5, -39, 13.8), material=M["light_steel"], verts=8, bevel=0)
    C.sphere("dish_horn", 0.8, loc=(19.5, -39, 15.2), material=M["steel_s"], seg=12)
    K.greebles((-8, -42, 15, -36), 11.0, 12, [M["steel_s"], M["gun_s"], M["white_s"]], seed=12, size=(1.0, 2.4), hmax=1.2)
    return [(ccx, ccy), (-12, -32), (10, -46), (6, -35.4)]


def build_crane_base():
    cx, cy = CRANE
    # rail along the central deck
    for s in (-1, 1):
        C.box(f"rail{s}", (50, 0.9, 0.9), loc=(-12, cy + s * 2.2, 3.0), material=M["light_steel"], bevel=0.2)
    for i in range(13):
        C.box(f"tie{i}", (1.0, 6.0, 0.5), loc=(-36 + i * 4, cy, 2.7), material=M["gun_s"], bevel=0.1)
    C.box("rail_stop_l", (1.6, 7, 2), loc=(-37.5, cy, 3.5), material=M["hazard_s"], bevel=0.2)
    C.box("rail_stop_r", (1.6, 7, 2), loc=(13.5, cy, 3.5), material=M["hazard_s"], bevel=0.2)
    C.box("crane_bogie", (9, 7, 3), loc=(cx, cy, 4.5), material=M["orange"], bevel=0.6)
    C.cyl("crane_slew", 4.2, 1.5, loc=(cx, cy, 6.6), material=M["steel_s"], verts=24, bevel=0.3)


def build_fan_well():
    cx, cy = FAN
    C.box("fan_box", (17, 17, 4.5), loc=(cx, cy, 2.25), material=M["steel"], bevel=0.6)
    C.cyl("fan_well", FAN_R + 0.4, 1, loc=(cx, cy, 4.3), material=M["pit"], verts=32, bevel=0)
    rim = C.cyl("fan_rim", FAN_R + 1.6, 1.0, loc=(cx, cy, 4.8), material=M["gun_s"], verts=32, bevel=0.3)
    K.boolean_cut(rim, C.cyl("fan_rimc", FAN_R + 0.4, 4, loc=(cx, cy, 4.8), verts=32, bevel=0))
    for i, (dx, dy) in enumerate([(-7, -7), (7, -7), (-7, 7), (7, 7)]):
        C.cyl(f"fan_bolt{i}", 0.7, 0.6, loc=(cx + dx, cy + dy, 4.7), material=M["light_steel"], verts=8, bevel=0.1)
    # coolant lines from the fan box to the furnace
    K.pipe([(cx + 8.5, cy + 3), (14, cy + 3), (14, -1)], 0.9, 3.6, M["steel_s"], M["gun_s"])
    K.pipe([(cx + 8.5, cy - 3), (20, cy - 3), (20, -1)], 0.9, 3.6, M["brass"], M["gun_s"])


def build_arrays():
    # solar wing (top left), on a truss from the hopper
    K.truss((-30, 37), (-63, 46), 3.4, 2.2, M["steel_s"])
    K.truss((-30, 37), (-30, 31), 3.0, 2.2, M["steel_s"])
    for i in range(4):
        t = (i + 0.5) / 4
        x = -30 + (-63 + 30) * t
        y = 37 + 9 * t
        ang = math.atan2(9, -33)
        for s in (-1, 1):
            off = 5.7 * s
            C.box(f"solar{i}{s}", (7.6, 6.6, 0.8),
                  loc=(x - math.sin(ang) * off, y + math.cos(ang) * off, 2.4),
                  material=M["solar"], bevel=0.2, rot=(0, 0, ang + math.pi))
    # radiator fins (top centre), vertical wing
    K.truss((-4, 36), (-4, 53), 2.6, 2.0, M["steel_s"])
    for i in range(3):
        for s in (-1, 1):
            C.box(f"rad_t{i}{s}", (6.2, 5.0, 0.7), loc=(-4 + s * 4.6, 39.5 + i * 5.4, 2.2),
                  material=M["radiator"], bevel=0.2)
    # comm dish (top right)
    K.truss((46, 36), (50, 41), 2.4, 2.0, M["steel_s"])
    C.cyl("comm_base", 3, 3, loc=(54, 45, 1.5), material=M["gun_s"], verts=12, bevel=0.4)
    d = C.sphere("comm_dish", 6.2, loc=(54, 45, 4.5), material=M["white_s"], seg=32, scale=(1, 1, 0.32))
    K.boolean_cut(d, C.sphere("comm_dish_cut", 5.7, loc=(54, 45, 6.0), seg=32, scale=(1, 1, 0.32)))
    for a in (0.5, 2.6, 4.7):
        K.bar((54 + math.cos(a) * 5.3, 45 + math.sin(a) * 5.3), (54, 45), 0.3, 6.5, M["light_steel"], 6)
    C.sphere("comm_horn", 1.1, loc=(54, 45, 7.5), material=M["steel_s"], seg=12)
    K.lamp((59.0, 50, 5), 0.7, M["lamp_red"])
    # radiator wing (bottom right) off the habitat
    K.truss((38, -39), (64, -39), 3.0, 2.2, M["steel_s"])
    for i in range(3):
        for s in (-1, 1):
            C.box(f"rad_b{i}{s}", (8.0, 6.0, 0.7), loc=(43.0 + i * 8.4, -39 + s * 5.4, 2.2),
                  material=M["radiator"], bevel=0.2, rot=(0, 0, math.pi / 2))
    K.lamp((64.2, -39, 3.6), 0.8, M["lamp_amber"])
    K.lamp((-63.5, 46.0, 3.6), 0.8, M["lamp_amber"])
    # amber deck floodlights on the rim
    flood = [(-56, 33), (-16, 36.5), (46, 33), (46, -24), (-33, -24), (-57, 9)]
    for x, y in flood:
        K.lamp((x, y, 3.6), 0.7, M["lamp_amber"], M["gun_s"])
    return [(64.2, -39), (-63.5, 46.0), (59.0, 50)] + flood


def build_misc():
    # deck greebles, cargo crates, pipes between modules
    blocks = [((-22, -15), (9, 6), M["gun"]), ((-22, -22.5), (9, 4.5), M["orange"]),
              ((19.5, -21.5), (6, 8), M["gun"]), ((44, -8), (6, 8), M["white"]),
              ((-6, 29.5), (8, 6), M["gun"]), ((5, 29.5), (8, 6), M["orange"])]
    for i, (c, sz, bm) in enumerate(blocks):
        K.machine_block(f"mblk{i}", c, sz, 3.5, 3.0, bm, M, seed=30 + i)
    K.greebles((-35, -26, 47, -9), 3.5, 14, [M["steel_s"], M["gun_s"], M["light_steel"]],
               seed=21, size=(1.0, 2.2), hmax=1.4,
               avoid=[(FAN[0] - 9, FAN[1] - 9, FAN[0] + 9, FAN[1] + 9), (-36, -26, -26, -11),
                      (-27, -25, -17, -12), (16, -26, 23, -17), (40, -12, 48, -3), (22, -16, 33, -8)])
    # stacked ore/ingot crates near the silos
    for i, (x, y) in enumerate([(24, -10), (27.5, -10), (24, -14), (31, -10)]):
        C.box(f"crate{i}", (3.0, 3.0, 2.8), loc=(x, y, 3.9), material=M["orange_s"] if i % 2 else M["steel_s"], bevel=0.3)
    # main header pipes running along the top deck edge
    K.pipe([(-34, 31.5), (-10, 31.5), (-10, 25), (14, 25)], 1.1, 4.0, M["steel_s"], M["gun_s"])
    K.pipe([(-34, 33.5), (16, 33.5)], 0.8, 3.6, M["brass"], M["gun_s"], flange=False)
    K.pipe([(-24, -8), (-24, 6)], 0.9, 3.5, M["steel_s"], M["gun_s"])
    # pipe bundle along the trench under the conveyor
    K.pipe([(-36, 6.6), (14, 6.6)], 0.9, 3.2, M["steel_s"], M["gun_s"])
    K.pipe([(-36, 4.6), (-12, 4.6), (-10, 2.6), (14, 2.6)], 0.8, 3.0, M["brass"], M["gun_s"], flange=False)
    for x in (-30, -18, -6, 6):
        C.box(f"pclamp{x}", (1.2, 6.4, 1.0), loc=(x, 4.8, 3.6), material=M["gun_s"], bevel=0.2)
    # hazard chevron decals near the crane rail ends and the furnace mouth
    C.box("haz_d1", (6, 2, 0.3), loc=(10, 10, 2.65), material=M["hazard_s"], bevel=0)
    C.box("haz_d3", (2, 8, 0.3), loc=(15.2, -16, 3.6), material=M["hazard_s"], bevel=0)
    C.box("haz_d2", (2, 6, 0.3), loc=(-34, -12, 2.65), material=M["hazard_s"], bevel=0)


def build_body():
    lights = []
    build_deck()
    lights += build_dock()
    lights += build_hopper()
    build_crusher()
    build_conveyor_channel()
    furnace = build_furnace()
    lights += build_silos()
    windows = build_habitat()
    build_crane_base()
    build_fan_well()
    lights += build_arrays()
    build_misc()
    return dict(furnace=furnace, windows=windows, lights=lights, intake=[HOPPER], smoke=STACKS, dock=[DOCK])


# ================================================================= the parts


def build_drum():
    C.cyl("drum_core", DRUM_R - 1.6, 4, loc=(0, 0, 2), material=M["gun_s"], verts=32, bevel=0.5)
    # two counter-rotating toothed rollers read from above as a toothed disc
    for i in range(12):
        a = i * math.tau / 12
        C.box(f"tooth{i}", (3.0, 1.6, 2.6), loc=(math.cos(a) * (DRUM_R - 1.4), math.sin(a) * (DRUM_R - 1.4), 3.6),
              material=M["light_steel"], bevel=0.35, rot=(0, 0, a + 0.35))
    for i in range(6):
        a = i * math.tau / 6 + 0.2
        C.box(f"jaw{i}", (4.2, 1.2, 1.6), loc=(math.cos(a) * 3.2, math.sin(a) * 3.2, 4.6),
              material=M["steel_s"], bevel=0.3, rot=(0, 0, a))
    C.cyl("drum_hub", 2.0, 2, loc=(0, 0, 5.6), material=M["orange_s"], verts=16, bevel=0.4)
    C.cyl("drum_cap", 0.9, 1, loc=(0, 0, 6.6), material=M["light_steel"], verts=12, bevel=0.2)
    rnd = random.Random(3)
    for i in range(5):
        a = rnd.uniform(0, math.tau)
        K.rock(f"drore{i}", 0.9, (math.cos(a) * 5.3, math.sin(a) * 5.3, 4.4), M["ore"], seed=60 + i)


CRANE_OFF = -11.0     # pivot x inside the crane sprite (Blender, from sprite centre)


def build_crane():
    ox = CRANE_OFF
    C.cyl("cr_turret", 3.8, 2.4, loc=(ox, 0, 1.2), material=M["orange_s"], verts=24, bevel=0.4)
    C.box("cr_cab", (5.0, 5.4, 3.6), loc=(ox + 1.0, -1.6, 3.0), material=M["white"], bevel=0.6)
    C.box("cr_cabwin", (1.4, 3.6, 0.5), loc=(ox + 3.0, -1.6, 4.9), material=M["window"], bevel=0.1)
    C.box("cr_cw", (6.0, 7.0, 3.0), loc=(ox - 5.0, 0, 2.5), material=M["gun"], bevel=0.6)
    C.box("cr_cwhaz", (1.2, 6.6, 0.4), loc=(ox - 7.6, 0, 4.1), material=M["hazard_s"], bevel=0.1)
    K.truss((ox + 2, 1.2), (ox + CRANE_REACH, 0.4), 3.4, 4.6, M["orange_s"], step=3.2, r=0.55)
    C.box("cr_trolley", (3.0, 4.4, 1.4), loc=(ox + CRANE_REACH - 3.5, 0.6, 5.6), material=M["steel_s"], bevel=0.3)
    C.cyl("cr_hook", 1.6, 1.2, loc=(ox + CRANE_REACH - 3.5, 0.6, 6.8), material=M["gun_s"], verts=12, bevel=0.3)
    C.box("cr_tip", (1.6, 4.2, 1.6), loc=(ox + CRANE_REACH, 0.4, 4.6), material=M["steel_s"], bevel=0.3)
    K.lamp((ox + CRANE_REACH + 0.5, 0.4, 5.9), 0.6, M["lamp_amber"])


def build_fan():
    C.cyl("fan_hub", 1.6, 2, loc=(0, 0, 2.2), material=M["orange_s"], verts=16, bevel=0.4)
    for i in range(7):
        a = i * math.tau / 7
        C.box(f"blade{i}", (FAN_R - 1.0, 1.8, 0.5), loc=(math.cos(a) * FAN_R * 0.5, math.sin(a) * FAN_R * 0.5, 1.5),
              material=M["light_steel"], bevel=0.2, rot=(0.45, 0, a))
    for r in (FAN_R - 0.3, FAN_R * 0.62):
        ring = C.cyl(f"guard{r}", r, 0.5, loc=(0, 0, 3.2), material=M["gun_s"], verts=32, bevel=0)
        K.boolean_cut(ring, C.cyl(f"guardc{r}", r - 0.6, 2, loc=(0, 0, 3.2), verts=32, bevel=0))


def build_conveyor(frame, nframes=6, period=12.0):
    L, Wd = CONV_L, CONV_W
    C.box("belt", (L, Wd - 1.6, 1.0), loc=(0, 0, 0.5), material=M["rubber"], bevel=0.2)
    shift = frame * period / nframes
    # belt cleats (move with the ore)
    for i in range(-5, 5):
        x = i * period / 2 + shift
        if not -L / 2 + 0.5 < x < L / 2 - 0.5:
            continue
        C.box(f"cleat{i}", (0.7, Wd - 2.0, 0.4), loc=(x, 0, 1.15), material=M["light_steel"], bevel=0.1)
    # side rollers' bearings (static)
    for s in (-1, 1):
        C.box(f"edge{s}", (L, 0.8, 1.6), loc=(0, s * (Wd / 2 - 0.4), 0.8), material=M["gun_s"], bevel=0.2)
    # ore chunks: periodic pattern (period px), moved by period/nframes per frame
    rnd = random.Random(77)
    proto = [(i * period / 4 + rnd.uniform(-0.6, 0.6), rnd.uniform(-1.6, 1.6), rnd.uniform(1.1, 1.6), i)
             for i in range(4)]
    k = 0
    for rep in range(-3, 4):
        for (px, py, r, sid) in proto:
            x = px + rep * period + shift
            if -L / 2 - 3 < x < L / 2 + 3:
                K.rock(f"core{k}", r, (x - L / 2 + 6, py, 1.6), M["ore2"] if sid % 2 else M["ore_light"], seed=sid)
                k += 1
    # end covers: ore emerges from under the crusher lip and drops into the furnace
    C.box("cover_in", (3.0, Wd, 2.6), loc=(-L / 2 + 1.5, 0, 1.6), material=M["hazard_s"], bevel=0.3)
    C.box("cover_out", (2.4, Wd, 2.6), loc=(L / 2 - 1.2, 0, 1.6), material=M["gun_s"], bevel=0.3)


# =================================================================== render


def _hide(objs):
    for o in objs:
        o.hide_render = True


def _objs():
    return set(C.bpy.data.objects)


def render_part(name, w, h, build, **kw):
    before = _objs()
    build(**kw)
    new = _objs() - before
    man = C.render_sprite(name, w, h, glow_radius=4)
    _hide(new)
    return man, new


def main(only=None):
    C.reset()
    M.update(K.station_materials())
    before = _objs()
    anchors = build_body()
    body_objs = _objs() - before

    parts = {
        "drum": dict(sprite="refinery_drum", pos=_p(*CRUSHER), pivot=[0, 0], spin=True),
        "crane": dict(sprite="refinery_crane", pos=_p(*CRANE), pivot=[CRANE_OFF, 0],
                      angle_deg=round(math.degrees(math.atan2(-(DOCK[1] - CRANE[1]), DOCK[0] - CRANE[0])), 1),
                      swing_deg=[round(math.degrees(math.atan2(-(DOCK[1] - CRANE[1]), DOCK[0] - CRANE[0])), 1),
                                 round(360 + math.degrees(math.atan2(-(HOPPER[1] - CRANE[1]), HOPPER[0] - CRANE[0])), 1)]),
        "conveyor": dict(sprite="refinery_conveyor_%d", frames=6, fps=10, pos=_p(*CONV), pivot=[0, 0],
                         direction=[1, 0]),
        "fan": dict(sprite="refinery_fan", pos=_p(*FAN), pivot=[0, 0], spin=True),
    }
    extra = {"parts": parts,
             "notes": "parts: pos = pivot in body sprite px (game axes); pivot = pivot in part sprite px "
                      "from the part centre; angle_deg clockwise from +x; conveyor frames loop left->right"}
    if only in (None, "body"):
        C.render_sprite("refinery_body", W, H, anchors=anchors, extra=extra, glow_radius=4)
    _hide(body_objs)

    if only in (None, "parts"):
        render_part("refinery_drum", 20, 20, build_drum)
        render_part("refinery_crane", 40, 12, build_crane)
        render_part("refinery_fan", 14, 14, build_fan)
        for f in range(6):
            render_part(f"refinery_conveyor_{f}", CONV_L, CONV_W, build_conveyor, frame=f)

    # unhide everything for the editable .blend; parts are offset beside the body
    for o in C.bpy.data.objects:
        if o.type == "MESH" and not o.get("cutter"):
            o.hide_render = False
    C.save_blend("refinery")


# ================================================================= QC sheet


def qc_sheet(scale=3, angles=None):
    import numpy as np
    from PIL import Image
    out = C.OUT
    with open(os.path.join(out, "refinery_body.json")) as f:
        man = json.load(f)

    def ld(n, k):
        return np.asarray(Image.open(os.path.join(out, f"{n}_{k}.png")).convert("RGBA")).astype(np.float32) / 255.0

    body = {k: ld("refinery_body", k) for k in ("albedo", "normal", "emit")}
    bw, bh = man["w"], man["h"]
    angles = angles or {}

    def place(name, pos, pivot, angle=0.0):
        maps = {k: ld(name, k) for k in ("albedo", "normal", "emit")}
        ph, pw = maps["albedo"].shape[:2]
        # rotate around the pivot: pad so the pivot is the image centre
        px, py = pivot[0] + pw / 2, pivot[1] + ph / 2
        R = int(math.ceil(max(math.hypot(px - cx, py - cy) for cx in (0, pw) for cy in (0, ph)))) + 1
        big = {}
        for k, a in maps.items():
            canvas = np.zeros((2 * R, 2 * R, 4), np.float32)
            ox, oy = int(round(R - px)), int(round(R - py))
            canvas[oy:oy + ph, ox:ox + pw] = a
            if angle:
                im = Image.fromarray((canvas * 255).astype(np.uint8), "RGBA").rotate(-angle, Image.NEAREST)
                canvas = np.asarray(im).astype(np.float32) / 255.0
                if k == "normal":
                    n = canvas[..., :3] * 2 - 1
                    t = math.radians(angle)     # clockwise on screen; normal y is up
                    nx = n[..., 0] * math.cos(t) + n[..., 1] * math.sin(t)
                    ny = -n[..., 0] * math.sin(t) + n[..., 1] * math.cos(t)
                    n[..., 0], n[..., 1] = nx, ny
                    canvas[..., :3] = n * 0.5 + 0.5
            big[k] = canvas
        x0 = int(round(bw / 2 + pos[0] - R))
        y0 = int(round(bh / 2 + pos[1] - R))
        for k in body:
            src = big[k]
            a = src[..., 3:4]
            tgt = body[k][y0:y0 + 2 * R, x0:x0 + 2 * R]
            s = src[:tgt.shape[0], :tgt.shape[1]]
            al = a[:tgt.shape[0], :tgt.shape[1]]
            tgt[..., :3] = s[..., :3] * al + tgt[..., :3] * (1 - al)
            tgt[..., 3:4] = np.maximum(tgt[..., 3:4], al)

    P = man["parts"]
    place("refinery_drum", P["drum"]["pos"], P["drum"]["pivot"], angles.get("drum", 0))
    place("refinery_conveyor_0", P["conveyor"]["pos"], P["conveyor"]["pivot"])
    place("refinery_fan", P["fan"]["pos"], P["fan"]["pivot"], angles.get("fan", 0))
    place("refinery_crane", P["crane"]["pos"], P["crane"]["pivot"], angles.get("crane", P["crane"]["angle_deg"]))

    bg = np.array([0.02, 0.035, 0.07])
    L = np.array([-0.55, 0.6, 0.58])
    L /= np.linalg.norm(L)

    def lit(maps, glow=True):
        n = maps["normal"][..., :3] * 2 - 1
        d = np.clip((n * L).sum(-1, keepdims=True), 0, 1)
        d = np.floor(d * 6) / 6
        col = maps["albedo"][..., :3] * (0.22 + 1.1 * d) + maps["emit"][..., :3] * 1.1
        a = maps["albedo"][..., 3:4]
        img = col * a + bg * (1 - a)
        if glow:
            e = maps["emit"][..., :3] * maps["emit"][..., 3:4]
            img = img + C.blur(e, 4) * 1.4
        return np.clip(img, 0, 1)

    def up(img):
        im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB")
        return im.resize((im.width * scale, im.height * scale), Image.NEAREST)

    def flat(m):
        a = m[..., 3:4]
        return m[..., :3] * a + bg * (1 - a)

    tiles = [up(lit(body)), up(flat(body["albedo"])), up(flat(body["normal"])), up(flat(body["emit"]))]
    # parts strip
    strip = []
    for n in ["refinery_drum", "refinery_fan", "refinery_crane"] + [f"refinery_conveyor_{i}" for i in range(6)]:
        maps = {k: ld(n, k) for k in ("albedo", "normal", "emit")}
        strip.append(up(lit(maps, glow=False)))
    tw, th = tiles[0].size
    sh = max(s.height for s in strip) + 8
    sheet = Image.new("RGB", (tw * 2 + 8, th * 2 + 8 + sh), tuple(int(c * 255) for c in bg))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % 2) * (tw + 8), (i // 2) * (th + 8)))
    x = 0
    for s in strip:
        sheet.paste(s, (x, th * 2 + 16))
        x += s.width + 8
    os.makedirs(C.PREVIEW, exist_ok=True)
    p = os.path.join(C.PREVIEW, "refinery_sheet.png")
    sheet.save(p)
    # big lit-only view for close inspection
    big = lit(body)
    Image.fromarray((big * 255).astype(np.uint8), "RGB").resize((bw * 5, bh * 5), Image.NEAREST).save(
        os.path.join(C.TMP, "refinery_lit_5x.png"))
    return p


if __name__ == "__main__":
    arg = sys.argv[1] if len(sys.argv) > 1 else None
    if arg != "qc":
        main(arg)
    print(qc_sheet())
