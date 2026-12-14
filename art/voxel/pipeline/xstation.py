"""Beltbreaker great exchange station (v0.65): the trade exchange in space,
built at true station scale from modular pieces the game assembles
(godot/src/stations/exchange_dock.gd, draw_voxel). Run from the repo root:

    python3 art/voxel/pipeline/xstation.py [--fast]

The station is about 3,600 world units across, ten times the old spire, so a
small ship is a speck beside it and an XL capital fits inside a hangar.

vx_xs_core      central exchange tower: plaza deck, stepped concourse tiers
                with glass atrium roofs (the two-floor exchange), shop pods,
                needle spire with halo rings. Drawn at XS_CORE_K.
vx_xs_ring      one habitat ring segment (28 make the ring). x runs along the
                ring, +y faces out: lit habitat block outside, tram rail inside.
vx_xs_spoke     one transit spoke segment: glazed tube on a truss, pipes.
vx_xs_hangar_m  medium/large hangar: a two-bay hall open to the stars at +x
                (the mouth), roofed at the back, landing pads and guide lights
                on an open deck under gantries so parked ships show from above.
vx_xs_hangar_xl capital hangar: one huge bay for XL hulls plus two shuttle pads.
vx_xs_pads      open pad deck for small ships: four lit pads and a tower.
vx_xs_arm       external mooring arm for class X hulls: girder, gangway tube
                and clamp heads.

All pieces use orange / orange2 as the livery paint (tinted per culture), and
record anchors: "lights" (lamp glow), "bays" (where the game parks ships, with
the bay's size class in "bay_cls"), "mouth" (hangar entrance centre).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_hubs as H  # noqa: E402
import kit_station as K  # noqa: E402
import kit_station2 as K2  # noqa: E402
import voxlib as V  # noqa: E402

TAU = math.tau


def finish(m, lights, extra=None):
    for p in lights:
        m.anchor("lights", p[0], p[1])
    m.extra = extra or {}


# ================================================================ core

def build_core():
    S = 132
    m = V.Model(S, S, 56)
    X, Y, R, A = H.polar(m)
    lights = []
    DECK = 6
    # plaza: 24-gon deck with a skirt and cyan rim lights
    outer = K2.ngon(0, 0, 64.5, 24)
    inner = K2.ngon(0, 0, 63.0, 24)
    deck, edge = K2.skirt_deck(m, outer, inner, DECK, seed=31, cell=8)
    m.paint_top(edge & (np.cos(A * 24) > 0.7), "cyan_dim")
    m.paint_top(deck & (np.abs(R - 58.5) < 0.7), "orange")
    K.sink(m, deck & (np.abs(np.sin(4 * A)) * R < 1.0) & (R > 40), "gunmetal2")
    # four spoke collars where the transit spokes meet the plaza (45 deg)
    for k in range(4):
        a = TAU / 8 + k * TAU / 4
        c = H.polar_pt(60.0, a)
        o = K2.ngon(c[0], c[1], 6.5, 8)
        K2.prism(m, o, 0, DECK + 4, "white")
        om = K2.poly_mask(m, o)
        m.paint_top(om, "white2")
        m.paint_top(K.erode(om, 2), "orange")
        lights.append(H.lamp_on_top(m, c[0], c[1], "lamp_amber"))
    # outer ring of shop pavilions (glass roofs: the market floors)
    for k in range(8):
        a = k * TAU / 8
        c = H.polar_pt(48.0, a)
        n = (-math.sin(a), math.cos(a))
        pts = []
        for (u, v) in ((-8, -11), (8, -11), (8, 11), (-8, 11)):
            pts.append((c[0] + math.cos(a) * u + n[0] * v, c[1] + math.sin(a) * u + n[1] * v))
        K2.prism(m, pts, DECK, DECK + 7, "white")
        pm = K2.poly_mask(m, pts)
        K2.extrude(m, pm & ~K.erode(pm, 1), DECK, DECK + 8, "white2")
        K2.extrude(m, pm & ~K.erode(pm, 1) & (np.abs(R - 48) > 6.5), DECK + 3, DECK + 4, "orange")
        inner_m = K.erode(pm, 2)
        # glass panes with warm lit shops below
        u = np.floor((X - c[0]) * math.cos(a) + (Y - c[1]) * math.sin(a))
        v = np.floor(-(X - c[0]) * math.sin(a) + (Y - c[1]) * math.cos(a))
        pane = inner_m & (np.mod(u, 4) != 0) & (np.mod(v, 4) != 0)
        K.sink(m, pane, "glass")
        lit = pane & (np.mod(u + v * 3 + k, 7) < 2)
        m.paint_top(lit, "window_dim")
        m.paint_top(lit & (np.mod(u + v, 5) == 0), "window")
        lights.append(c)
    # concourse podium: two stepped tiers, each with a lit window band
    for (r0, z0, z1) in ((36.0, DECK, 15), (27.0, 15, 23)):
        o = K2.ngon(0, 0, r0, 16, TAU / 32)
        K2.prism(m, o, z0, z1, "white")
        om = K2.poly_mask(m, o)
        m.box(-r0 - 1, -r0 - 1, z1 - 3, r0 + 1, r0 + 1, z1 - 2, "orange", only_solid=True)
        K2.ring_windows(m, K2.band(om, 0, 1), 0, 0, n=40, lit_every=3, frame="white2", duty=0.6)
        m.paint_top(om & ~K.erode(om, 1), "white2")
        K2.radial_seams(m, K.erode(om, 2), 0, 0, n=16, mat="white2")
    # atrium glass ring on the upper tier (the exchange's two floors seen
    # through the roof)
    atr = (R > 14.5) & (R < 23.5) & (m.heights() == 23)
    K.sink(m, atr & (np.abs(np.sin(A * 20)) > 0.25), "glass")
    m.paint_top(atr & (np.abs(np.sin(A * 20)) > 0.25) & (np.mod(np.floor(R), 3) == 0), "window_dim")
    # spire with halo rings
    SH = 6.0
    m.cylinder((0, 0, 23), SH, 30, "z", "white")
    for z in range(26, 52, 5):
        m.cylinder((0, 0, z), SH + 0.01, 1, "z", "window_dim", only_solid=True)
    for z in (31, 41):
        m.cylinder((0, 0, z), SH + 0.01, 1, "z", "orange", only_solid=True)
    for n_, (ro, ri, z0) in enumerate(((19.0, 14.5, 30), (13.0, 10.0, 39), (9.0, 7.0, 47))):
        rm = K.disc_mask(m, 0, 0, ri, ro)
        K2.extrude(m, rm, z0, z0 + 2, "white")
        K2.extrude(m, rm & (R > ro - 1.2), z0, z0 + 1, "orange")
        m.paint_top(rm & (R < ri + 1.0) & (np.cos(A * (16 - 4 * n_)) > 0.3), "cyan")
        for q in range(6):
            sa = q * TAU / 6 + n_ * 0.4
            H.bar(m, H.polar_pt(SH - 0.5, sa), H.polar_pt(ri + 0.3, sa), 1.4, z0, z0 + 1, "gunmetal")
    m.paint_top(K.disc_mask(m, 0, 0, SH), "white2")
    m.paint_top(K.disc_mask(m, 0, 0, 2.5), "orange")
    K.vox(m, 0.5, 0.5, 53, "lamp_white")
    K.vox(m, 0.5, 0.5, 54, "lamp_red")
    lights.append((0.5, 0.5))
    m.anchor("beacon", 0.5, 0.5)
    # dishes and masts round the podium
    for k in range(6):
        a = k * TAU / 6 + 0.26
        p = H.polar_pt(31.5, a)
        lights.append(K2.mast(m, p[0], p[1], 15, 21, tip="lamp_red"))
    K.greebles(m, deck & (m.heights() == DECK) & (R > 37) & (R < 39.5), DECK, 24, seed=9)
    finish(m, lights)
    return m


# ================================================================ ring

def build_ring():
    m = V.Model(102, 58, 30)
    X, Y = K.xy(m)
    lights = []
    # hull spine along the whole segment
    m.box(-51, -18, 0, 51, 18, 6, "gunmetal")
    m.box(-51, -16, 6, 51, 16, 8, "gunmetal2")
    # inner side (-y): tram rail with hazard edge and running lights
    rail = K.rect_mask(m, -51, -16, 51, -9)
    m.paint_top(rail, "deck")
    m.paint_top(K.rect_mask(m, -51, -13, 51, -12), "steel")
    K.hazard(m, K.rect_mask(m, -51, -16, 51, -15), period=4)
    for x in range(-48, 50, 12):
        lights.append(H.lamp_on_top(m, x + 0.5, -15.5, "cyan"))
    # habitat block on the outer side (+y): tall, windowed, livery band
    K2.block(m, -46, -8, 46, 26, 8, 20, mat="white", edge="white2", band_mat="orange", seed=5, cell=10)
    for row in (24, 22):
        K.window_strip(m, -45, 45, row, along="x", pane=3, bright=4)
    K.window_strip(m, -45, 45, -8, along="x", pane=3, bright=5)
    # roof: two glazed courtyards, hvac, a sensor mast
    K2.glass_roof(m, -38, 0, -14, 16, 20, cell=3, lit=0.45, seed=3)
    K2.glass_roof(m, 14, 0, 38, 16, 20, cell=3, lit=0.45, seed=7)
    K.hvac(m, -8, 2, 0, 10, 20, h=3)
    K.hvac(m, 2, 2, 10, 10, 20, h=2)
    lights.append(K2.mast(m, 0.5, 14.5, 20, 27, tip="lamp_red"))
    # outer skirt: radiator fins between the habitat and the outer edge
    for x in range(-44, 46, 6):
        m.box(x, 26, 2, x + 2, 29, 9, "radiator")
    # joint collars at both ends
    for x0 in (-51, 47):
        m.box(x0, -19, 0, x0 + 4, 27, 10, "orange2")
        m.paint_top(K.rect_mask(m, x0, -19, x0 + 4, 27), "orange")
        K.hazard(m, K.rect_mask(m, x0, -19, x0 + 4, -17), period=2)
    for x in (-40, -20, 20, 40):
        lights.append((x + 0.5, 25.5))
    finish(m, lights)
    return m


# ================================================================ spoke

def build_spoke():
    m = V.Model(84, 26, 18)
    lights = []
    # truss underneath, glazed tube on top, pipes along one side
    K.truss_x(m, -42, 42, -9, 4, width=3, step=3)
    K.truss_x(m, -42, 42, 6, 4, width=3, step=3)
    m.cylinder((-42, 0, 9), 6.0, 84, "x", "white")
    m.box(-42, -2, 13, 42, 2, 15, "white2", only_solid=True)
    K.window_strip(m, -40, 40, -1, along="x", pane=3, bright=3)
    K.window_strip(m, -40, 40, 0, along="x", pane=3, bright=4)
    for x0 in (-42, -2, 38):
        m.cylinder((x0, 0, 9), 7.0, 4, "x", "orange", only_solid=False)
    m.cylinder((-42, 10, 4), 1.4, 84, "x", "pipe")
    m.cylinder((-42, -10.5, 4), 1.0, 84, "x", "copper")
    for x in (-30, 0, 30):
        lights.append(H.lamp_on_top(m, x + 0.5, 0.5, "lamp_amber"))
    finish(m, lights)
    return m


# ================================================================ hangars

def hangar(sx, sy, bays, pads=(), name_cls="M"):
    """A hangar hall that opens at +x. bays: list of (cy, half_w) bay lanes
    running the hall's length; pads: small (cx, cy, half) pads on the deck.
    The back third is roofed (control rooms, workshops); the front two
    thirds are an open deck under gantries so ships parked there show."""
    m = V.Model(sx, sy, 30)
    X, Y = K.xy(m)
    hx, hy = sx / 2.0, sy / 2.0
    lights = []
    DECK = 4
    back = -hx + sx * 0.3
    # floor slab
    m.box(-hx, -hy, 0, hx - 1, hy, DECK, "gunmetal")
    floor = K.rect_mask(m, -hx, -hy, hx - 1, hy)
    K.seam_plating(m, floor, a="hdeck", b="hdeck2", cell=10, seam="gunmetal2", seed=4, hatch=0.0)
    # side walls (tall, livery band, window rows facing the camera side)
    for (y0, y1) in ((-hy, -hy + 6), (hy - 6, hy)):
        K2.block(m, -hx, y0, hx - 1, y1, DECK, 22, mat="white", edge="white2", band_mat="orange", seed=11, cell=8)
        K.window_strip(m, -hx + 3, hx - 4, y0 + 2 if y0 < 0 else y1 - 3, along="x", pane=3, bright=3)
    # roofed back block with control windows looking out over the bays
    K2.block(m, -hx, -hy, back, hy, DECK, 24, mat="white", edge="white2", band_mat="orange", seed=13, cell=10)
    K2.glass_roof(m, -hx + 4, -hy + 8, back - 4, hy - 8, 24, cell=4, lit=0.3, seed=5)
    for yy in range(int(-hy + 8), int(hy - 8), 3):
        K.vox(m, back - 0.5, yy + 0.5, 22, "window")
    K.hvac(m, -hx + 6, -hy + 2, -hx + 14, -hy + 6, 22, h=2)
    # bay lanes: sunk dark deck, guide lights running to the mouth, hazard
    # bay outline, a landing circle where the ship parks
    for (cy, hw) in bays:
        lane = K.rect_mask(m, back, cy - hw, hx - 1, cy + hw)
        m.paint_top(lane, "deck2")
        K.hazard(m, K.rect_mask(m, back, cy - hw, hx - 1, cy - hw + 1), period=4)
        K.hazard(m, K.rect_mask(m, back, cy + hw - 1, hx - 1, cy + hw), period=4)
        px = (back + hx) / 2.0
        d = np.hypot(X - px, Y - cy)
        pr = hw * 0.62
        m.paint_top(lane & (np.abs(d - pr) < 0.6), "white")
        m.paint_top(lane & (d < 1.4), "orange")
        for x in range(int(back + 3), int(hx - 2), 5):
            for s in (-1, 1):
                K.vox(m, x + 0.5, cy + s * (hw - 2.5), DECK, "cyan_dim")
        lights.append((hx - 3, cy - hw + 2.5))
        lights.append((hx - 3, cy + hw - 2.5))
        m.anchor("bays", px, cy)
        m.anchor("bay_size", hw * 2.0, (hx - back))
    # dividers between bays
    for i in range(len(bays) - 1):
        yy = (bays[i][0] + bays[i][1] + bays[i + 1][0] - bays[i + 1][1]) / 2.0
        m.box(back, yy - 1.5, DECK, hx - 1, yy + 1.5, 9, "gunmetal2")
        m.paint_top(K.rect_mask(m, back, yy - 1.5, hx - 1, yy + 1.5), "orange")
    for (cx, cy, half) in pads:
        lights += K2.h_pad(m, cx, cy, half, DECK + 2)
        m.anchor("pads", cx, cy)
    # gantries across the open deck, high enough to fly under
    for gx in (back + (hx - back) * 0.35, back + (hx - back) * 0.75):
        m.box(gx - 1.5, -hy, 24, gx + 1.5, hy, 26, "orange2")
        m.paint_top(K.rect_mask(m, gx - 1.5, -hy, gx + 1.5, hy), "orange")
        K.vox(m, gx + 0.5, 0.5, 26, "lamp_amber")
    # mouth: glowing atmosphere field frame on the open end
    m.box(hx - 3, -hy, 0, hx - 1, hy, DECK + 1, "tractor_dim")
    m.paint_top(K.rect_mask(m, hx - 3, -hy + 6, hx - 1, hy - 6), "tractor")
    for yy in (-hy + 3, hy - 3):
        lights.append(H.lamp_on_top(m, hx - 2.5, yy, "lamp_green"))
    m.anchor("mouth", hx, 0)
    finish(m, lights, {"bay_cls": name_cls})
    return m


def build_hangar_m():
    # two bays for M and L hulls (each 44 voxels wide: 132 units at scale 2)
    return hangar(116, 108, [(-23.0, 22.0), (23.0, 22.0)], name_cls="L")


def build_hangar_xl():
    # one capital bay (76 voxels wide: 228 units at scale 2) and two shuttle pads
    return hangar(156, 128, [(-12.0, 40.0)], pads=((-14 + 30, 46, 8), (36, 46, 8)), name_cls="XL")


def build_pads():
    m = V.Model(104, 112, 26)
    X, Y = K.xy(m)
    lights = []
    outer = [(-52, -56), (51, -56), (51, 55), (-52, 55)]
    inner = [(-50, -54), (49, -54), (49, 53), (-50, 53)]
    deck, edge = K2.skirt_deck(m, outer, inner, 4, seed=17, cell=10)
    for (cx, cy) in ((-18, -26), (26, -26), (-18, 26), (26, 26)):
        lights += K2.h_pad(m, cx, cy, 13, 6)
        m.anchor("pads", cx, cy)
    # control tower at the back
    K2.block(m, -50, -8, -38, 8, 4, 22, mat="white", edge="white2", band_mat="orange", seed=3, cell=6)
    K2.glass_roof(m, -48, -6, -40, 6, 22, cell=3, lit=0.5, seed=2)
    lights.append(K2.mast(m, -44.5, 0.5, 22, 26, tip="lamp_red"))
    # guide strip to the open edge
    for x in range(-34, 48, 4):
        K.vox(m, x + 0.5, 0.5, 4, "cyan_dim")
    K2.finish_edge(m, edge, 4)
    m.anchor("mouth", 52, 0)
    finish(m, lights, {"bay_cls": "S"})
    return m


def build_arm():
    m = V.Model(156, 48, 22)
    lights = []
    K.truss_x(m, -78, 70, -8, 6, width=4, step=4)
    K.truss_x(m, -78, 70, 5, 6, width=4, step=4)
    m.box(-78, -3, 0, 70, 3, 6, "gunmetal")
    m.cylinder((-78, 0, 9), 3.6, 148, "x", "white")
    K.window_strip(m, -76, 68, 0, along="x", pane=4, bright=3)
    for x0 in range(-70, 70, 28):
        m.cylinder((x0, 0, 9), 4.4, 3, "x", "orange")
    # clamp head: a T across the end with two docking collars
    m.box(64, -24, 0, 77, 23, 12, "orange2")
    m.paint_top(K.rect_mask(m, 64, -24, 77, 23), "orange")
    K.hazard(m, K.rect_mask(m, 64, -24, 77, -21) | K.rect_mask(m, 64, 20, 77, 23), period=2)
    for yy in (-16, 16):
        m.cylinder((70.5, yy, 12), 3.5, 3, "z", "gunmetal")
        m.paint_top(K.disc_mask(m, 70.5, yy, 2.0), "tractor")
        lights.append((70.5, yy))
    for x in range(-60, 64, 20):
        lights.append(H.lamp_on_top(m, x + 0.5, 0.5, "lamp_amber"))
    m.anchor("mouth", 78, 0)
    finish(m, lights, {"bay_cls": "X"})
    return m


def main():
    fast = "--fast" in sys.argv
    for name, fn in (("vx_xs_core", build_core), ("vx_xs_ring", build_ring), ("vx_xs_spoke", build_spoke),
                     ("vx_xs_hangar_m", build_hangar_m), ("vx_xs_hangar_xl", build_hangar_xl),
                     ("vx_xs_pads", build_pads), ("vx_xs_arm", build_arm)):
        man = fn().export(name, blend=not fast, preview=not fast)
        print(name, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
