"""Beltbreaker voxel orbital refinery: static body + animated parts.

Run from the repo root:  python3 art/voxel/pipeline/refinery.py [body|parts|fast]
Exports (godot/assets/voxel/, see voxlib.Model.export):
  vx_refinery              static body (80 x 64 voxels at 1.5 u, up to 32 high)
  vx_refinery_drum         toothed rotary crusher drum, spins about its centre
  vx_refinery_crane        cargo crane arm, pivot at the sprite centre, swings
  vx_refinery_conveyor_0-3 looping belt frames (ore moves +x, toward the furnace)
  vx_refinery_fan          habitat cooling fan, spins about its centre

Process read from above, left to right along the top: ore drops into the deep
intake hopper, is ground in the rotary crusher, rides the conveyor channel
into the glowing furnace mouth; the smelter vents heat through roof louvres
and two tall stacks; refined metal is piped to the three silos on the right.
The crane rides a recessed rail along the spine and swings cargo between the
docking pad (lower left) and the hopper; at rest it is parked along the rail,
clear of the pad. Control/habitat block with framed window rows lower right,
solar wings on the left and top, radiators along the bottom.

Manifest "parts" (all positions game px from the body centre, x = vx * VOXEL,
y = -vy * VOXEL): pos = where the part's pivot sits on the body; pivot = pivot
in the part sprite px from its centre; angle_deg = rest rotation, clockwise
from +x (Godot); crane: swing_deg = [dock, hopper] working arc (rest_deg is
the parked angle, = angle_deg).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

SX, SY, SZ = 80, 64, 34
DECK = 6                     # deck top height (voxels)

# ------------------------------------------------------------ layout (voxel)
HOPPER = (-32, 8, -18, 24)   # x0 y0 x1 y1 (edges)
CRUSHER = (-8.0, 16.0)       # drum centre (grid corner)
HOUSING_R = 11.0
WELL_R = 8.6                 # drum part reaches 7.6: a dark gap rings it
CONV = (2, 12, 18, 20)       # conveyor belt (x0 y0 x1 y1), part covers it
FURNACE = (18, -2, 30, 26)
MOUTH = (18, 12, 24, 20)
STACKS = [(23.0, 22.0), (23.0, 2.0)]
STACK_R = 4.2
STACK_TOP = 32
SILOS = [(35.0, 21.0), (35.0, 9.0), (35.0, -3.0)]
SILO_R = 4.7
RAIL = (-30, 18)             # rail band x extent
RAIL_Y = (-5, 4)             # rail band y edges (recessed)
CRANE = (-10.0, 0.0)         # crane pivot (carriage turntable)
CRANE_REST = (12.0, 0.0)     # parked: boom along the rail, clear of the pad
DOCK = (-19.0, -15.0)
PAD_R = 12.6
HAB = (-4, -26, 28, -6)
FAN = (22.0, -17.0)


def gp(x, y):
    """Centred voxel coords -> game px from the body centre."""
    return [round(x * V.VOXEL, 2), round(-y * V.VOXEL, 2)]


def ang(frm, to):
    """Clockwise game angle (deg) from frm to to (voxel coords, y up)."""
    return round(math.degrees(math.atan2(-(to[1] - frm[1]), to[0] - frm[0])) % 360, 1)


# ================================================================ body


def build_body():
    m = V.Model(SX, SY, SZ)
    X, Y = K.xy(m)

    # ---- hull deck: chamfered slab, darker underskirt step on the rim
    hull = [(-32, -18), (-26, -26), (28, -26), (32, -22), (32, 26), (-28, 26), (-32, 22)]
    m.polygon(hull, 0, DECK - 2, "gunmetal2")
    inner = [(-30, -18), (-24, -24), (26, -24), (30, -20), (30, 24), (-26, 24), (-30, 20)]
    m.polygon(inner, 0, DECK, "gunmetal")
    deck_mask = m.heights() == DECK
    edge = deck_mask & ~K.erode(deck_mask, 1)
    K.seam_plating(m, deck_mask & ~edge, a="deck", b="deck2", cell=8, seed=3, hatch=0.22, offset=(0, 1))
    # skirt: rivet row along the lower step
    skirt = (m.heights() == DECK - 2)
    K.rivets(m, skirt & ~K.erode(skirt, 1), every=3, mat="gunmetal")

    # ---- solar wing (left) on truss spars
    for yy in (6, -12):
        K.lattice(m, -36, -29, yy, 4, along="x", width=3, step=2)
    K.lattice(m, -24, 28, -37, 3, along="y", width=2, step=3, mat="steel2")
    K.solar_wing(m, -40, -24, -32, 28, 4, along="y", panel=12, cell=4)
    # second wing strip along the top edge, behind the processing line
    for xx in (-24, 0):
        K.lattice(m, 24, 28, xx, 4, along="y", width=3, step=2)
    K.solar_wing(m, -30, 27, 14, 32, 3, along="x", panel=10, cell=4)

    # ---- radiators: bottom outrigger under the habitat
    for x0 in (-2, 12):
        K.lattice(m, -30, -25, x0 + 5, 3, along="y", width=2, step=2)
        K.radiator(m, x0, -32, x0 + 12, -27, 2, along="x")

    # ---- crane rail band: recessed channel, sleepers, twin rails, end stops
    rx0, rx1 = RAIL
    band = K.rect_mask(m, rx0, RAIL_Y[0], rx1, RAIL_Y[1]) & (m.heights() == DECK)
    K.sink(m, band, "deck2")
    sleepers = band & (np.floor(X) % 4 == 0)
    m.paint_top(sleepers, "gunmetal2")
    for ry in (RAIL_Y[0] + 1, RAIL_Y[1] - 2):
        r = band & (np.floor(Y) == ry)
        K.top_layer(m, r, "steel", 0)
        K.top_layer(m, r, "steel", 0)
    for xs in (rx0, rx1 - 2):
        stop = K.rect_mask(m, xs, RAIL_Y[0], xs + 2, RAIL_Y[1]) & band
        K.top_layer(m, stop, "hazard", 0)
        K.top_layer(m, stop, "hazard", 0)
        K.chevrons(m, stop, along="y", centre=xs + 1, period=4)
    # yellow edge lines on the band lips
    lip = K.rect_mask(m, rx0, RAIL_Y[1], rx1, RAIL_Y[1] + 1) | K.rect_mask(m, rx0, RAIL_Y[0] - 1, rx1, RAIL_Y[0])
    m.paint_top(lip & (m.heights() == DECK) & (np.floor(X) % 6 < 3), "hazard")

    # ---- pipe bundle between the rail and the processing line
    K.pipe_run(m, -18, 18, 5, DECK + 3, along="x", width=2, mat="copper", flange="steel", every=8)
    K.pipe_run(m, -18, 18, 7, DECK + 2, along="x", width=1, mat="white2", flange="steel2", every=8, phase=4)

    # ---- intake hopper: tall walled pit, stepped funnel, ore heap inside
    hx0, hy0, hx1, hy1 = HOPPER
    m.box(hx0, hy0, 0, hx1, hy1, 14, "steel2")
    pit1 = K.rect_mask(m, hx0 + 2, hy0 + 2, hx1 - 2, hy1 - 2)
    pit2 = K.rect_mask(m, hx0 + 4, hy0 + 4, hx1 - 4, hy1 - 4)
    m.g[pit1, 10:] = 0
    m.g[pit2, 3:] = 0
    ledge = pit1 & ~pit2
    m.paint_top(ledge, "gunmetal")
    m.paint_top(ledge & ((np.floor(X) + np.floor(Y)) % 4 == 0), "gunmetal2")   # grate on the funnel step
    rnd = random.Random(11)
    hcx, hcy = (hx0 + hx1) / 2 + 1.2, (hy0 + hy1) / 2 - 1.2     # heap peaks toward the sunlit side
    for (i, j) in zip(*np.nonzero(pit2)):
        if (i + j) % 2 and rnd.random() < 0.5:
            continue
        d = math.hypot(i + 0.5 - m.cx - hcx, j + 0.5 - m.cy - hcy)
        hh = int(max(3, 10.5 - d * 1.0 + rnd.choice([0, 0, 1, -1])))
        mat = V.M[rnd.choice(["ore_grey", "rock4", "rock1", "ore_grey", "rock4", "rock2"])]
        for (di, dj) in ((0, 0), (1, 0), (0, 1), (1, 1)):         # chunky 2x2 lumps
            ii, jj = i + di, j + dj
            if ii < SX and jj < SY and pit2[ii, jj]:
                m.g[ii, jj, 2:hh] = mat
    rim = K.ring_of_rect(m, hx0, hy0, hx1, hy1, w=2)
    K.hazard(m, rim, period=6)
    for (px_, py_) in ((hx0 + 1, hy0 + 1), (hx1 - 1, hy0 + 1), (hx0 + 1, hy1 - 1), (hx1 - 1, hy1 - 1)):
        m.box(px_ - 1, py_ - 1, 0, px_ + 1, py_ + 1, 16, "steel")      # corner posts
        m.paint_top(K.rect_mask(m, px_ - 1, py_ - 1, px_ + 1, py_ + 1), "orange")
    K.vox(m, hx0 + 0.5, hy1 - 0.5, 16, "lamp_amber")
    m.anchor("intake", (hx0 + hx1) / 2, (hy0 + hy1) / 2)

    # ---- crusher housing: white drum ring, orange inner lip, dark gap, motor
    cx, cy = CRUSHER
    m.cylinder((cx, cy, 0), HOUSING_R, 12, "z", "white")
    m.cylinder((cx, cy, 6), HOUSING_R + 0.01, 2, "z", "orange", only_solid=True)
    m.paint_top(K.disc_mask(m, cx, cy, HOUSING_R - 0.9, HOUSING_R + 0.1), "white2")
    m.carve(K._cyl_mask(m, cx, cy, WELL_R, 3, SZ))
    m.paint_top(K.disc_mask(m, cx, cy, WELL_R), "dark")
    m.paint_top(K.disc_mask(m, cx, cy, WELL_R, WELL_R + 0.9), "orange")
    for k in range(16):                                     # raised bolt ring
        a = k * math.tau / 16 + 0.1
        bx, by = cx + math.cos(a) * (HOUSING_R - 1.4), cy + math.sin(a) * (HOUSING_R - 1.4)
        K.top_layer(m, K.disc_mask(m, bx, by, 0.6), "steel", 0)
    # drive motor behind the housing: block, copper winding drum, cooling ribs
    m.box(cx - 5, cy + 7, 0, cx + 5, 26, 14, "gunmetal")
    m.cylinder((cx - 4, 23.0, 14), 2.0, 8, "x", "copper")
    K.louvre(m, cx - 5, cy + 7, cx + 5, cy + 9, along="x")
    K.vox(m, cx + 4.5, 25.5, 14, "lamp_green")

    # ---- conveyor channel: walls with chevron caps, dark trough for the belt part
    x0, y0, x1, y1 = CONV
    m.box(x0 - 2, y0 - 2, 0, x1, y1 + 2, 10, "white2")
    m.carve(K.rect_mask(m, x0 - 2, y0, x1, y1)[:, :, None] & (np.arange(SZ) >= 4)[None, None, :])
    m.paint_top(K.rect_mask(m, x0 - 2, y0, x1, y1), "dark")
    walls = K.rect_mask(m, x0 - 2, y0 - 2, x1, y0) | K.rect_mask(m, x0 - 2, y1, x1, y1 + 2)
    m.paint_top(walls, "white2")
    m.paint_top(walls & (np.abs(Y - (y0 + y1) / 2) > (y1 - y0) / 2 + 1), "white")
    for x in range(x0, x1, 4):                              # roller gantry posts
        for yy in (y0 - 0.5, y1 + 0.5):
            K.top_layer(m, K.rect_mask(m, x, yy - 0.5, x + 1, yy + 0.5), "steel", 0)
    K.chevrons(m, walls & (X < x0 + 2), along="x", centre=(y0 + y1) / 2, period=4)

    # ---- furnace / smelter: two-tier block, glowing mouth, roof louvres
    fx0, fy0, fx1, fy1 = FURNACE
    m.box(fx0, fy0, 0, fx1, fy1, 14, "white2")
    m.box(fx0, fy0, 4, fx1, fy1, 6, "orange", only_solid=True)
    m.box(fx0 + 2, fy0 + 2, 0, fx1, fy1 - 2, 20, "white")
    m.box(fx0 + 2, fy0 + 2, 18, fx1, fy1 - 2, 20, "orange")          # roof cap band
    m.box(fx0 + 4, fy0 + 4, 18, fx1 - 2, fy1 - 4, 20, "white")
    K.rivets(m, K.ring_of_rect(m, fx0, fy0, fx1, fy1) & (m.heights() == 14), every=3, mat="steel2")
    # mouth: open pit where the belt drops in, molten pool at the bottom
    mx0, my0, mx1, my1 = MOUTH
    mouth = K.rect_mask(m, mx0, my0, mx1, my1)
    m.g[mouth, 5:] = 0
    m.g[mouth, 4] = V.M["furnace"]
    m.g[K.rect_mask(m, mx0 + 1, my0 + 2, mx1 - 2, my1 - 2), 4] = V.M["molten"]
    mouth_rim = K.rect_mask(m, mx0, my0 - 2, mx1 + 2, my1 + 2) & ~mouth
    m.paint_top(mouth_rim, "orange2")
    lip = K.rect_mask(m, mx1, my0, mx1 + 2, my1)
    m.g[lip, 13:] = 0
    m.g[lip, 12] = V.M["furnace"]                                    # glowing lip
    m.anchor("furnace", (mx0 + mx1) / 2, (my0 + my1) / 2)
    # roof: raised ridge with glowing louvres, small side vents, ladder
    m.box(25, 4, 20, 29, 20, 22, "steel2")
    K.louvre(m, 25.0, 5, 29.0, 19, along="y", hot="ember")
    K.louvre(m, 21, 7, 24, 10, along="y", hot="ember")
    K.ladder(m, fx0 + 1, -1.0, fx0 + 7, 2.0, along="x")              # tier 1 -> tier 2 rungs
    K.hvac(m, 20.0, 13.0, 24.0, 17.0, 20, h=2)

    # ---- chimney stacks (tallest: long shadows down-right) with galleries
    for (sx_, sy_) in STACKS:
        gal = K.disc_mask(m, sx_, sy_, STACK_R + 1.6)
        m.cylinder((sx_, sy_, 20), STACK_R + 1.6, 4, "z", "gunmetal")
        m.paint_top(gal, "deck")
        K.railing(m, gal & ~K.disc_mask(m, sx_, sy_, STACK_R + 0.8), mat="hazard", post="hazard_k", every=3)
        top = K.chimney(m, sx_, sy_, STACK_R, 0, STACK_TOP)
        X_, Y_ = X - sx_, Y - sy_
        seg = np.floor((np.arctan2(Y_, X_) + math.pi) / (math.tau / 12)) % 2 == 0
        rimm = K.disc_mask(m, sx_, sy_, STACK_R - 1.4, STACK_R + 0.1)
        m.paint_top(rimm & seg, "orange")
        m.paint_top(rimm & ~seg, "white")
        m.carve(K._cyl_mask(m, sx_, sy_, STACK_R - 1.4, STACK_TOP - 5, SZ))
        m.paint_top(K.disc_mask(m, sx_, sy_, STACK_R - 1.4), "dark")
        K.vox(m, sx_ + STACK_R - 0.6, sy_ + 0.5, STACK_TOP, "lamp_red")
        m.anchor("smoke", top[0], top[1])

    # ---- product silos on the right, fed by flanged pipes
    for (sx_, sy_) in SILOS:
        K.pipe_run(m, 29, 32, math.floor(sy_) - 1, 16, along="x", width=2, mat="copper", flange="steel", every=2)
    for (sx_, sy_) in SILOS:
        K.silo(m, sx_, sy_, SILO_R, 0, 12)
        X_, Y_ = X - sx_, Y - sy_
        rr = np.hypot(X_, Y_)
        ribs = (rr > 1.4) & (rr < SILO_R - 0.6) & ((np.abs(X_) < 0.5) | (np.abs(Y_) < 0.5))
        m.paint_top(ribs, "white2")
        m.paint_top(K.disc_mask(m, sx_, sy_, 1.4), "brass")
        m.paint_top(K.disc_mask(m, sx_, sy_, 0.6), "dark")
    m.paint_top(K.disc_mask(m, SILOS[0][0], SILOS[0][1], SILO_R - 0.6, SILO_R + 0.1) & (X > SILOS[0][0] + 2), "orange")

    # ---- crane carriage on the rail (turntable socket; the arm part sits on top)
    px, py = CRANE
    m.box(px - 5, RAIL_Y[0], DECK, px + 5, RAIL_Y[1], DECK + 3, "gunmetal2")   # bogie frame
    m.box(px - 4, py - 4, DECK, px + 4, py + 4, DECK + 5, "orange")
    m.paint_top(K.ring_of_rect(m, px - 4, py - 4, px + 4, py + 4), "orange2")
    m.paint_top(K.disc_mask(m, px, py, 3.4), "gunmetal2")
    for wx in (px - 4.5, px + 4.5):
        for wy in (RAIL_Y[0] + 1.5, RAIL_Y[1] - 1.5):
            K.vox(m, wx, wy, DECK + 3, "dark")

    # ---- docking pad: raised octagon, chevron rim, landing ring, pad lamps
    dx, dy = DOCK
    pts = [(dx + PAD_R * math.cos(math.pi / 8 + k * math.pi / 4), dy + PAD_R * math.sin(math.pi / 8 + k * math.pi / 4))
           for k in range(8)]
    big = [(dx + (PAD_R + 2.2) * math.cos(math.pi / 8 + k * math.pi / 4),
            dy + (PAD_R + 2.2) * math.sin(math.pi / 8 + k * math.pi / 4)) for k in range(8)]
    tmp = V.Model(SX, SY, 1)
    tmp.polygon(big, 0, 1, 1)
    trench = (tmp.g[:, :, 0] == 1) & (m.heights() <= DECK + 1)
    m.g[trench] = 0
    m.g[trench, 0:2] = V.M["gunmetal2"]                  # dark gap under the pad lip
    m.polygon(pts, 0, DECK + 6, "gunmetal")
    padd = np.hypot(X - dx, Y - dy)
    pad = (m.heights() == DECK + 6) & (padd < PAD_R + 0.5)
    pa = np.arctan2(Y - dy, X - dx)
    m.paint_top(pad, "deck")
    # radial plate seams
    radial = pad & (padd > 4.4) & (padd < PAD_R - 2.4) & (np.abs(np.sin(8 * pa)) * padd < 0.55)
    K.sink(m, radial, "gunmetal2")
    ringseam = pad & (np.abs(padd - 8.3) < 0.5)
    K.sink(m, ringseam, "gunmetal2")
    # chevron rim (pointing inward), white landing ring, orange centre target
    rimm = pad & (padd > PAD_R - 2.2)
    s = np.floor((pa / math.tau) * 48 + (padd - PAD_R) * 0.9) % 2 == 0
    m.paint_top(rimm & s, "hazard")
    m.paint_top(rimm & ~s, "hazard_k")
    m.paint_top(pad & (padd > 4.0) & (padd < 5.2), "white")
    m.paint_top(pad & (padd < 2.2), "orange")
    m.paint_top(pad & (padd < 1.0), "white")
    K.sink(m, pad & (padd > 2.2) & (padd < 3.0), "gunmetal2")
    for k in range(4):                                     # pad struts across the trench
        a = k * math.pi / 2 + math.pi / 4
        sxp, syp = dx + (PAD_R + 1.2) * math.cos(a), dy + (PAD_R + 1.2) * math.sin(a)
        m.box(sxp - 1, syp - 1, 0, sxp + 1, syp + 1, DECK + 2, "steel2")
    for k in range(8):
        a = math.pi / 8 + k * math.pi / 4
        lx, ly = dx + (PAD_R - 3.0) * math.cos(a), dy + (PAD_R - 3.0) * math.sin(a)
        K.vox(m, lx, ly, DECK + 6, "lamp_amber" if k % 4 else "lamp_green")
        m.anchor("lights", lx, ly)
    m.anchor("dock", dx, dy)

    # ---- control / habitat block: stepped tiers, framed window rows
    hx0, hy0, hx1, hy1 = HAB
    m.box(hx0, hy0, 0, hx1, hy1, 12, "white")
    m.box(hx0, hy0, 6, hx1, hy1, 8, "orange", only_solid=True)
    hab_top = K.rect_mask(m, hx0, hy0, hx1, hy1)
    K.seam_plating(m, hab_top & ~K.ring_of_rect(m, hx0, hy0, hx1, hy1, 2), a="white", b="white", cell=8,
                   seam="white2", seed=5, hatch=0.0, offset=(hx0, hy0))
    m.paint_top(K.ring_of_rect(m, hx0, hy0, hx1, hy1), "white2")
    wins = []
    wins.append(K.window_strip(m, hx0 + 3, hx1 - 3, hy0 + 1, pane=3, bright=4))
    wins.append(K.window_strip(m, hx0 + 3, hx0 + 19, hy1 - 2, pane=3, bright=3))
    wins.append(K.window_strip(m, hy0 + 4, hy1 - 3, hx0 + 1, along="y", pane=3, bright=4))
    # tier 2 with its own window ring
    t0, t1 = (hx0 + 4, hy0 + 5), (hx0 + 20, hy1 - 4)
    m.box(t0[0], t0[1], 12, t1[0], t1[1], 18, "white2")
    m.paint_top(K.rect_mask(m, t0[0] + 1, t0[1] + 1, t1[0] - 1, t1[1] - 1), "white")
    wins.append(K.window_strip(m, t0[0] + 2, t1[0] - 1, t0[1] + 1, pane=3, bright=3))
    wins.append(K.window_strip(m, t0[0] + 2, t1[0] - 1, t1[1] - 2, pane=3, bright=4))
    K.ladder(m, t1[0], -12.0, t1[0] + 5, -9.0, along="x")
    # bridge: glass dome on a gunmetal collar
    bx, by = hx0 + 12.0, (hy0 + hy1) / 2.0
    m.cylinder((bx, by, 18), 4.8, 2, "z", "gunmetal")
    K.rivets(m, K.disc_mask(m, bx, by, 4.0, 4.8), every=2, mat="steel2")
    m.ellipsoid((bx, by, 20), (3.6, 3.6, 3.2), "glass")
    m.paint_top(K.disc_mask(m, bx - 1.0, by + 1.0, 1.0), "solar_line")      # specular glint
    K.vox(m, bx + 0.5, by - 0.5, 23, "lamp_white")
    # orange corner panels with chevrons on the front corners
    for (ox, oy) in ((hx0, hy0), (hx1 - 4, hy0), (hx0, hy1 - 4), (hx1 - 4, hy1 - 4)):
        m.paint_top(K.rect_mask(m, ox, oy, ox + 4, oy + 4), "orange")
        m.paint_top(K.rect_mask(m, ox + 1, oy + 1, ox + 3, oy + 3), "orange2")
    # roof machinery: fan housing (fan part on top), HVAC units, dish, antennas
    fx, fy = FAN
    m.cylinder((fx, fy, 12), 5.4, 2, "z", "gunmetal")
    m.paint_top(K.disc_mask(m, fx, fy, 5.4), "gunmetal")
    K.sink(m, K.disc_mask(m, fx, fy, 4.6), "dark")
    K.rivets(m, K.disc_mask(m, fx, fy, 4.6, 5.4), every=2, mat="steel2")
    K.hvac(m, 14, -24, 20, -20, 12, h=2, fan_r=None)
    K.hvac(m, 0.0, -22.0, 4.0, -15.0, 12, h=3)
    for (ax, ay, z0, h) in ((hx1 - 2.5, hy0 + 2.5, 12, 28), (t1[0] - 2.5, t1[1] - 2.5, 18, 25)):
        m.box(ax - 1.5, ay - 1.5, z0, ax + 1.5, ay + 1.5, z0 + 1, "gunmetal2")
        t = K.antenna(m, ax, ay, z0, h)
        m.anchor("lights", t[0], t[1])
    K.dish(m, 25.0, -10.0, 2.8, 12, 16)
    for (wx, wy) in wins:
        m.anchor("windows", wx, wy)

    # ---- deck rail along the hull edge, greebles and edge running lights
    edge_now = edge & (m.heights() == DECK)
    K.railing(m, edge_now, mat="steel2", post="steel", every=4)
    free = (m.heights() == DECK) & K.rect_mask(m, -30, -24, 32, 26) & ~K.rect_mask(m, -31, RAIL_Y[0] - 1, 19, 10)
    K.greebles(m, K.erode(free, 1), DECK, 18, seed=21)
    for (lx, ly) in ((-31.5, 21.5), (31.5, -21.5), (-25.5, -25.5), (31.5, 25.5)):
        top = int(m.heights()[K.idx(m, lx, ly)])
        K.vox(m, lx, ly, top, "lamp_red")
        m.anchor("lights", lx, ly)

    # ---- manifest
    hop_c = ((HOPPER[0] + HOPPER[2]) / 2, (HOPPER[1] + HOPPER[3]) / 2)
    rest = ang(CRANE, CRANE_REST)
    m.parts = {
        "drum": dict(sprite="vx_refinery_drum", pos=gp(*CRUSHER), pivot=[0, 0], spin=True, rpm=20),
        "crane": dict(sprite="vx_refinery_crane", pos=gp(*CRANE), pivot=[0, 0],
                      angle_deg=rest, rest_deg=rest,
                      swing_deg=[ang(CRANE, DOCK), ang(CRANE, hop_c)]),
        "conveyor": dict(sprite="vx_refinery_conveyor_%d", frames=4, fps=8,
                         pos=gp((CONV[0] + CONV[2]) / 2, (CONV[1] + CONV[3]) / 2), pivot=[0, 0], direction=[1, 0]),
        "fan": dict(sprite="vx_refinery_fan", pos=gp(*FAN), pivot=[0, 0], spin=True, rpm=60),
    }
    m.extra = {"notes": "parts: pos = pivot on the body (game px from body centre); pivot = pivot in the part "
                        "sprite px from its centre; angle_deg clockwise from +x. Crane: parks at rest_deg "
                        "(= angle_deg, along the rail, clear of the dock pad) and works between swing_deg "
                        "[dock, hopper] (through 180). Conveyor frames loop, ore moves +x into the furnace "
                        "mouth. Parts draw above the body. anchors: furnace (flicker light), windows, lights "
                        "(blink), intake, smoke (stack tops), dock (pad centre)."}
    return m


# ================================================================ parts


def build_drum():
    """Gyratory crusher drum seen from above: toothed gunmetal rim, six raised
    steel crushing jaws, orange hub. Hazard tooth tips on one side make the
    spin readable; a dark gap in the housing well rings it."""
    n = 18
    m = V.Model(n, n, 12)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    teeth = np.cos(14 * a) > -0.1
    body = r < 6.0
    tooth = (r < 7.6) & teeth & ~body
    jaw = body & (np.abs(np.sin(3 * a)) * r < 1.1) & (r > 2.4)
    groove = body & (np.abs(r - 4.6) < 0.5) & ~jaw
    h = np.zeros(r.shape, int)
    mat = np.zeros(r.shape, int)
    h[tooth], mat[tooth] = 6, V.M["gunmetal"]
    h[body], mat[body] = 8, V.M["steel2"]
    h[groove], mat[groove] = 7, V.M["gunmetal2"]
    h[jaw], mat[jaw] = 10, V.M["steel"]
    hub = r < 2.4
    h[hub], mat[hub] = 11, V.M["orange"]
    h[r < 1.0], mat[r < 1.0] = 12, V.M["orange2"]
    for i in range(n):
        for j in range(n):
            if h[i, j]:
                m.g[i, j, :h[i, j]] = V.M["gunmetal2"]
                m.g[i, j, h[i, j] - 1] = mat[i, j]
    # bolts on the hub, hazard tooth tips on one side
    m.paint_top((np.abs(r - 1.8) < 0.45) & (np.cos(4 * a) > 0.7), "steel")
    m.paint_top(tooth & (np.abs(a) < 0.7) & (r > 6.6), "hazard")
    return m


CRANE_LEN = 22      # boom reach from the pivot (voxels)


def build_crane():
    w = 2 * (CRANE_LEN + 2)
    m = V.Model(w, 12, 14)
    # counterweight (behind the pivot): stacked slabs, chevron end
    m.box(-10, -4, 0, -3, 4, 8, "gunmetal2")
    m.box(-9, -3, 8, -4, 3, 9, "gunmetal")
    K.chevrons(m, K.rect_mask(m, -10, -4, -7, 4), along="x", centre=0, period=4, flip=True)
    K.rivets(m, K.rect_mask(m, -6, -4, -3, 4) & K.ring_of_rect(m, -10, -4, -3, 4), every=2, mat="steel2")
    # turntable + cab
    m.cylinder((0, 0, 0), 4.0, 8, "z", "orange")
    m.paint_top(K.disc_mask(m, 0, 0, 4.0, 4.1), "orange2")
    m.paint_top(K.disc_mask(m, 0, 0, 1.8), "gunmetal2")
    m.box(-2, 2, 0, 3, 6, 11, "white")
    m.paint_top(K.rect_mask(m, -2, 2, 3, 6), "white2")
    m.paint_top(K.rect_mask(m, 1, 3, 3, 5), "glass")
    K.vox(m, 2.5, 3.5, 10, "window_dim")
    # boom: open orange lattice, chords at y = -4 / 3, zig-zag bracing
    for yy, mat in ((-4, "orange"), (3, "orange")):
        for x in range(3, CRANE_LEN - 5):
            K.column(m, x + 0.5, yy + 0.5, 6, 10, "orange2")
            K.vox(m, x + 0.5, yy + 0.5, 10, mat)
    for x in range(3, CRANE_LEN - 5):
        t = (x - 3) % 8
        off = t if t < 4 else 8 - t
        for yy in (-3 + off, 2 - off):
            if -3 <= yy <= 2:
                K.column(m, x + 0.5, yy + 0.5, 7, 9, "orange2")
        if (x - 3) % 8 == 0:
            for yy in range(-3, 3):
                K.vox(m, x + 0.5, yy + 0.5, 9, "hazard")
    # trolley and grab head at the tip
    m.box(CRANE_LEN - 6, -5, 0, CRANE_LEN, 5, 9, "steel")
    m.paint_top(K.ring_of_rect(m, CRANE_LEN - 6, -5, CRANE_LEN, 5), "steel2")
    K.sink(m, K.rect_mask(m, CRANE_LEN - 4, -2, CRANE_LEN - 2, 2), "dark", depth=2)
    m.paint_top(K.rect_mask(m, CRANE_LEN - 6, -5, CRANE_LEN - 5, 5), "hazard")
    m.cylinder((CRANE_LEN - 7, 0, 9), 1.5, 2, "y", "copper")      # hoist drum
    K.vox(m, CRANE_LEN - 0.5, 4.5, 9, "lamp_amber")
    K.vox(m, CRANE_LEN - 0.5, -4.5, 9, "lamp_amber")
    return m


def build_conveyor(frame):
    """Belt frame: ore pattern repeats every 8 voxels and moves 2 per frame,
    so 4 frames loop seamlessly at the same world speed as before."""
    x0, y0, x1, y1 = CONV
    L, W = x1 - x0, y1 - y0
    m = V.Model(L, W, 6)
    sh = 2 * frame
    m.g[:, :, 0] = V.M["gunmetal2"]
    for i in range(L):
        if (i - sh) % 4 == 0:
            m.g[i, 1:W - 1, 0] = V.M["dark"]                # belt cleats
    # side rails with rollers (static: period 2)
    for i in range(L):
        for j in (0, W - 1):
            m.g[i, j, 0:2] = V.M["steel2"]
            if i % 2 == 0:
                m.g[i, j, 2] = V.M["steel"]
    lumps = [(0, 2, 2, 3, "ore_grey"), (1, 4, 1, 2, "rock4"), (3, 1, 1, 2, "rock1"), (4, 4, 2, 3, "ore_grey"),
             (5, 2, 1, 1, "rock4"), (6, 5, 1, 2, "rock2"), (2, 5, 1, 1, "rock1"), (7, 3, 1, 1, "ore_grey")]
    for p in range(0, L, 8):
        for (k, j, s, hh, mat) in lumps:
            for di in range(s):
                for dj in range(s):
                    i = (p + k + di + sh) % L
                    jj = j + dj
                    if 1 <= jj < W - 1:
                        m.g[i, jj, 1:1 + hh] = V.M[mat]
    return m


def build_fan():
    """Cooling fan: five swept blades, orange hub with bolts."""
    m = V.Model(10, 10, 4)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X) + r * 0.25                     # swept blades
    blade = (r < 4.5) & (r > 1.2) & (np.cos(5 * a) > 0.35)
    ii, jj = np.nonzero(blade)
    m.g[ii, jj, 0:2] = V.M["steel"]
    lead = blade & (np.sin(5 * a) > 0.45)
    ii, jj = np.nonzero(lead)
    m.g[ii, jj, 2] = V.M["steel2"]
    ii, jj = np.nonzero(r < 1.6)
    m.g[ii, jj, 0:4] = V.M["orange"]
    m.g[r < 0.8, 3] = V.M["orange2"]
    return m


def main():
    which = sys.argv[1] if len(sys.argv) > 1 else "all"
    fast = which == "fast"
    if which in ("all", "body", "fast"):
        man = build_body().export("vx_refinery", blend=not fast, preview=not fast or True)
        print("body", man["w"], man["h"], {k: len(v) for k, v in man["anchors"].items()})
    if which in ("all", "parts", "fast"):
        build_drum().export("vx_refinery_drum", blend=not fast, preview=not fast)
        build_crane().export("vx_refinery_crane", blend=not fast, preview=not fast)
        build_fan().export("vx_refinery_fan", blend=not fast, preview=not fast)
        for f in range(4):
            build_conveyor(f).export("vx_refinery_conveyor_%d" % f, blend=not fast and f == 0,
                                     preview=not fast and f == 0)


if __name__ == "__main__":
    main()
