"""Atlas Haulage hulls (v0.24 brand rework, see BRANDS.md): Mule, Packhorse,
Lodestar and Leviathan. Boxy, modular, practical freighters in freight green
and cream with steel structure, amber utility lamps and hazard-striped
doors; orange (the repaint slot) only on a couple of small accents.
Run from the repo root:

    python3 art/voxel/pipeline/brand_atlas.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Models face +x, port
(+y) carries the red lamp, starboard the green, white at the tail.

Class voxel sizes (game draw scale): Mule small 0.18 m (110 long),
Packhorse / Lodestar M 0.27 m (126 / 140 long), Leviathan XL 0.72 m (153).

Manifest anchors (game px, sprite-local), as in hulls.py plus:
  muzzle   tool / weapon hardpoint tips
  engine   one per thruster bell, on the rear face
  lights   port red, starboard green, white tail (in that order)
  tractor  under the belly
  cargo    6 pod mounting points (port / starboard pairs)
  seat     pilot seat in the cockpit
  door     boarding hatch / ramp foot
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from brand_optimus_a_kit import pebble  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t45 as T5  # noqa: E402
import brand_atlas_kit as A  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from brand_atlas_kit import G, G2, C, C2, sym  # noqa: E402


def belly(m, period=6, lamp_every=None):
    """Pattern the underside (lowest voxel of each column): dark panel grid
    lines on gunmetal plating (shows in the low 3/4 review view)."""
    occ = m.g != 0
    has = occ.any(axis=2)
    low = np.argmax(occ, axis=2)
    gx = np.broadcast_to(H.grid_mod(m, "x", period), has.shape)
    gy = np.broadcast_to(H.grid_mod(m, "y", period), has.shape)
    for (i, j) in zip(*np.nonzero(has)):
        k = low[i, j]
        cur = A.name_of(int(m.g[i, j, k]))
        if cur in ("gunmetal", "gunmetal2", "steel", G, C, G2, C2) and (gx[i, j] or gy[i, j]):
            m.g[i, j, k] = V.M[A.DARKER.get(cur, "dark")]


def A_mir(pts, s):
    return [(px, py * s) for (px, py) in pts]


def bevel_top(m, mask, ztop, trim):
    """Step the rim of a block (top at layer ztop) down one voxel."""
    e = H.ring(mask)
    K.cut_above(m, e, ztop - 1)
    m.paint_top(e, trim)


# ------------------------------------------------------------------ mule


def mule():
    m = V.Model(110, 58, 34)
    # Heights: skid pads 0, belly 3..6, cab 24 (+roof 25, light bar 26),
    # cargo box 28 (+rails, crane 30), engine block 24, nacelles z 12 r 4.5.
    m.polygon([(-50, -12), (44, -12), (50, -8), (50, 8), (44, 12), (-50, 12)], 3, 5.9, "gunmetal")
    x, y = m.xy()
    # --- cab: green, chamfered nose, stepped wraparound glass -------------
    cab = T5.poly2d(m, [(18, -14), (44, -14), (50, -10), (50, 10), (44, 14), (18, 14)])
    T5.layers(m, cab, 5, 24, G)
    bevel_top(m, cab, 24, G2)
    K.cut_above(m, rect(m, 46, 60, -20, 20), 21)
    K.cut_above(m, rect(m, 48, 60, -20, 20), 18)
    m.paint_top(rect(m, 45, 60, -20, 20) & cab, G2)
    A.windscreen(m, 36, 46, -9, 9, 24, mullions=6, seed=1)
    m.paint_top(rect(m, 46, 50, -9, 9), "glass")
    m.paint_top(rect(m, 46, 50, -9, 9) & (np.abs(y) < 0.6), C2)
    m.paint_top(rect(m, 46, 50, -9, 9) & (np.abs(x - 48) < 0.5), C2)
    A.front_glass(m, -9, 9, 12, 21, mullions=6, xlim=(40, 60))
    for s in (1, -1):
        A.side_window(m, 36, 46, 13, 21, s, mullion=4)
        A.side_window(m, 46, 50, 13, 18, s)
    # roof: cream cap with ribs, light bar, mast and dish
    A.plate(m, 20, 36, -12, 12, C, ribs=3)
    A.light_bar(m, 35, -9, 9, 25)
    A.mast(m, 23.5, 8.5, 25, 5, bars=((2, 2),), mat=C2)
    A.dish(m, 27.5, -8.5, 25, r=2.0)
    blk(m, 22, 31, -5, 5, 25, 27, "steel")
    K.vent(m, 23, -4, 30, 4, axis="y")
    A.hazard_rect(m, -50, -48, -15, 15)
    # lower nose: steel bumper with grille, floodlights and the chin laser
    bump = T5.poly2d(m, [(44, -11), (52, -11), (54.5, -8), (54.5, 8), (52, 11), (44, 11)])
    T5.layers(m, bump, 3, 11, "gunmetal")
    T5.layers(m, bump & ~rect(m, -99, 46, -99, 99), 10, 11, "steel")
    m.paint_top(bump & H.grid_mod(m, "y", 2) & (x > 46), "steel2")
    A.wallsx(m, -10, 10, lambda yy, z, cur: ("dark" if z % 2 else "gunmetal2") if 5 <= z <= 9 and abs(yy) < 7 else None,
             front=True, xlim=(44, 60))
    A.hazard_rect(m, 50, 54.5, -8, 8)
    for s in (1, -1):
        K.v(m, 53.5, 9.5 * s, 9, "lamp_white")
        K.v(m, 53.5, 9.5 * s, 8, "lamp_amber")
        K.v(m, 49.5, 12.5 * s, 22, "lamp_amber")
    t = A.laser(m, 49, 54.5, 0, 4, r=1.2)
    m.anchor("muzzle", t, 0)
    # cab side detail: orange repaint stripe, boarding door (port), vents
    A.skin(m, 18, 46, 5, 23, seams=7, band=22, only=(G,))
    A.walls2(m, 18, 44, lambda xx, z, cur: "orange" if z in (9, 10) else None, only=(G, G2))
    A.walls2(m, 18, 44, lambda xx, z, cur: "orange2" if z == 10 and int(np.floor(xx)) % 4 == 0 else None, only=("orange",))
    A.hatch_door(m, 22, 30, 6, 21, 1)
    for k in (3, 4, 5):
        K.v(m, 26, 14.5, k, "steel" if k % 2 else "hazard")
        K.v(m, 27, 14.5, k, "steel" if k % 2 else "hazard")
    m.anchor("door", 26, 15)
    m.anchor("seat", 40, 0)
    A.side_window(m, 31, 35, 14, 19, -1)
    # --- neck and cargo box -----------------------------------------------
    blk(m, 14, 18, -10, 10, 5, 20, "gunmetal")
    for py in (-7.5, -4.5, 4.5, 7.5):
        m.cylinder((13, py, 18), 0.9, 7, "x", "pipe")
    box = rect(m, -34, 16, -20, 20)
    A.slab(m, -34, 16, -20, 20, 5, 28, mat=C, under=None)
    for cx_ in (-34, 14):
        for s in (1, -1):
            blk(m, cx_, cx_ + 2, *sym(s, 18, 20), 5, 28, G)
    for rx in (-24, -8, 6):
        blk(m, rx, rx + 1, -20, 20, 26, 28, G)
    A.skin(m, -34, 16, 5, 27, seams=0, band=26, only=(C,))
    for s in (1, -1):
        A.cargo_door(m, -28, 10, 8, 25, s, window=True)
    # roof: modular panels (green end caps, cream ribbed middle), walkway,
    # hazard-framed hatches, rails and a cargo crane swung out to port
    m.paint_top(box & ~H.ring(box), C)
    A.ribbed_top(m, box & ~H.ring(box), period=3)
    for (a, b) in ((-33, -27), (9, 15)):
        cap = rect(m, a, b, -19, 19)
        K.raise_top(m, cap, G)
        m.paint_top(H.ring(cap), G2)
        m.paint_top(cap & H.grid_mod(m, "y", 4), G2)
    K.seam_y(m, [-10.5, 10.5], box & (m.heights() == 28), mat=C2)
    walk = rect(m, -27, 9, -2.5, 2.5)
    K.raise_top(m, walk, "steel")
    m.paint_top(walk & H.grid_mod(m, "x", 2), "steel2")
    for lx in np.arange(-25.5, 9, 6):
        K.paint(m, lx, 0, "lamp_amber")
    for hx in (-17, 1):
        hat = rect(m, hx - 5, hx + 5, -16, -5)
        K.raise_top(m, hat, "steel")
        m.paint_top(H.ring(hat), "hazard")
        m.paint_top(H.ring(hat) & (H.grid_mod(m, "x", 2) ^ H.grid_mod(m, "y", 2)), "hazard_k")
        m.paint_top(rect(m, hx - 4, hx + 4, -15, -6) & (np.abs(x - hx) < 0.5), "dark")
        m.paint_top(rect(m, hx - 4, hx + 4, -15, -6) & H.grid_mod(m, "y", 3), "steel2")
        K.stack(m, hx + 3.5, -6.5, "lamp_amber")
    for (gx, gy) in ((-25, 8), (-9, 8), (5, 8), (-25, -12), (-9, -12)):
        blk(m, gx, gx + 3, gy, gy + 4, 28, 29, "steel2")
        K.v(m, gx + 1, gy + 1.5, 29, "gunmetal")
    for s in (1, -1):
        blk(m, -34, 16, *sym(s, 18, 19), 28, 29, "steel")
        for px in np.arange(-33, 16, 5):
            K.v(m, px, 18.5 * s, 28, "gunmetal")
    # cargo crane: slewing base aft-port, boom out over the port flank
    m.cylinder((-29, 12, 28), 3.2, 2.0, "z", "gunmetal")
    blk(m, -32, -26, 9, 15, 30, 32, G)
    m.paint_top(rect(m, -32, -26, 9, 15) & H.grid_mod(m, "x", 2), G2)
    K.v(m, -27.5, 11.5, 32, "window_dim")
    K.v(m, -30.5, 13.5, 32, "lamp_amber")
    A.strut(m, (-28, 12, 31), (-8, 15, 31), 1.0, G)
    A.strut(m, (-8, 15, 31), (2, 19, 30.5), 0.8, G2)
    for bx in (-24, -18, -12):
        K.v(m, bx, 12.5 + (bx + 28) * 0.15, 32, C)
    A.strut(m, (-26, 11, 30), (-14, 13, 31), 0.6, "steel")
    for k in range(26, 30):
        K.v(m, 2, 19, k, "steel2")
    blk(m, 1, 4, 18, 21, 24, 26, "hazard")
    K.v(m, 2, 19, 24, "hazard_k")
    A.flood(m, 15, 17, "lamp_white")
    A.flood(m, 15, -17, "lamp_white")
    # --- engine block -----------------------------------------------------
    A.slab(m, -50, -34, -16, 16, 5, 24, mat=G)
    eng = rect(m, -49, -35, -15, 15)
    K.vent(m, -47, -12, -38, -3, axis="x")
    K.vent(m, -47, 3, -38, 12, axis="x")
    m.paint_top(rect(m, -48, -36, -2, 2), "steel")
    K.greebles(m, rect(m, -48, -36, -2, 2), ["steel2", "gunmetal", "pipe"], 0.5, seed=3)
    A.skin(m, -50, -34, 5, 23, seams=4, band=22, lit=18, lit_step=4, only=(G,))
    A.bells(m, -54, [(8, 14, 5.0), (-8, 14, 5.0)], length=4)
    # --- side nacelles on pylons -----------------------------------------
    for s in (1, -1):
        yc = 24 * s
        blk(m, -44, -30, *sym(s, 19, 22), 8, 15, G)
        m.paint_top(rect(m, -44, -30, *sym(s, 19, 22)) & H.grid_mod(m, "x", 3), G2)
        m.cylinder((-50, yc, 12), 4.5, 27, "x", C)
        for bx in (-46, -38, -30):
            m.cylinder((bx, yc, 12), 4.9, 1.0, "x", G)
        m.cylinder((-25, yc, 12), 4.0, 3.0, "x", "gunmetal", r2=2.6)
        m.cylinder((-22, yc, 12), 1.6, 1.0, "x", "dark")
        m.cylinder((-27, yc, 12), 4.7, 2.0, "x", C2)
        nac = rect(m, -49, -27, yc - 1.5, yc + 1.5)
        m.paint_top(nac, G)
        m.paint_top(nac & H.grid_mod(m, "x", 8), G2)
        K.vent(m, -37, yc - 1.5, -31, yc + 1.5, axis="x")
        m.paint_top(rect(m, -49, -27, *sym(s, 25.5, 27)) & H.grid_mod(m, "x", 2), "radiator")
        K.paint(m, -44.5, yc, "lamp_amber")
        A.walls2(m, -50, -24, lambda xx, z, cur: "window_dim" if z == 12 and int(np.floor(xx)) % 5 == 0 else None,
                 only=(C,))
        A.bell(m, -54, yc, 12, 3.8, length=3)
    # --- landing skids ---------------------------------------------------
    for (sx_, sy_) in ((34, 9), (34, -9), (-40, 11), (-40, -11), (-6, 17), (-6, -17)):
        A.skid(m, sx_, sy_, 4 if abs(sx_) > 10 else 6)
    belly(m)
    A.walls2(m, -50, 50, lambda xx, z, cur: "gunmetal2" if int(np.floor(xx)) % 4 == 0 else None, z0=3, z1=6, only=("gunmetal",))
    m.anchor("tractor", -8, 0)
    A.nav_lamps(m, -32.5, 24, -48.5, 0)
    A.cargo_points(m, [(0, 22), (0, -22), (-18, 22), (-18, -22), (30, 17), (30, -17)])
    return m


# ------------------------------------------------------------- packhorse


def cargo_pod(m, x0, x1, y0, y1, z0, z1, body):
    """Rounded cargo capsule (v0.87, replaces the square container on the
    big haulers): a pebble in the body colour with darker hoop bands and a
    lit end cap."""
    if body is None:
        return
    xc, yc, zc = (x0 + x1) / 2.0, (y0 + y1) / 2.0, (z0 + z1) / 2.0
    a, b, h = (x1 - x0) / 2.0, (y1 - y0) / 2.0, (z1 - z0) / 2.0
    solid = pebble(m, (xc, yc, zc), a, a, b, h, body, p=2.6)
    xg = m._grid()[0]
    dk = A.DARKER.get(body, body)
    band = solid & (np.mod(np.floor(xg - x0), 6) == 0)
    m.g[band] = V.M[dk]
    K.v(m, x1 - 1.5, yc, int(zc + h * 0.6), "lamp_amber")


def hoop(m, x, yc, z0, r, t, mat, inner):
    """Arched hoop across the ship at x: a half ring of radius r from layer
    z0, thickness t, with a darker inner face."""
    xg, yg, zg = m._grid()
    rr = np.hypot(yg - yc, zg - z0)
    ring = (np.abs(xg - x) < 1.0) & (rr <= r) & (rr > r - t) & (zg >= z0)
    m.fill(ring, mat)
    m.fill((np.abs(xg - x) < 1.0) & (rr <= r - t + 0.6) & (rr > r - t) & (zg >= z0), inner)


def packhorse():
    m = V.Model(126, 68, 36)
    # Heights: keel 3..6, spine 20 (+walkway 21), rack decks 3..5, containers
    # 5..14 / 14..23, gantry beams 24..26 (+lamps 27), cab module 14, cockpit
    # pod 24 (+mast), engine block 24.
    # v0.87: rounded forms (Angus: no recognisable boxes on the big ships):
    # a rounded spine, capsule cargo pods in cradles under arched hoops, a
    # pebble cab module and a rounded engine pod.
    pebble(m, (-5, 0, 5), 44, 44, 6, 3, "gunmetal", p=2.6)
    pebble(m, (-5, 0, 12), 44, 45, 7, 9, G, p=2.8)
    x, y = m.xy()
    walk = rect(m, -48, 38, -2, 2)
    m.paint_top(walk, C)
    m.paint_top(walk & H.grid_mod(m, "x", 2), C2)
    for lx in np.arange(-44.5, 36, 6):
        K.paint(m, lx, 0, "lamp_amber")

    def holes(xx, z, cur):
        c = int(np.floor(xx)) % 6
        if 9 <= z <= 15 and c in (1, 2, 3, 4):
            return "dark" if 10 <= z <= 14 and c in (2, 3) else G2
        return None
    A.walls2(m, -46, 36, holes, only=(G,))
    # --- container racks: 3 bays a side, 2 x 2 containers per bay ---------
    bays = ((-44, -18), (-14, 12), (16, 40))
    frames = (-48, -16, 14, 40)
    rng = np.random.default_rng(11)
    colours = {
        (0, 1): [(C, G), (G, C)], (1, 1): [(G, "steel"), (C, None)], (2, 1): [(C, G), ("steel", C)],
        (0, -1): [(G, C), ("steel", None)], (1, -1): [(C, G), (G, C)], (2, -1): [(G, C), (C, "steel")],
    }
    for s in (1, -1):
        for bi, (bx0, bx1) in enumerate(bays):
            pebble(m, ((bx0 + bx1) / 2.0, 19.5 * s, 4), (bx1 - bx0) / 2.0 + 1, (bx1 - bx0) / 2.0 + 1, 14, 1.6, "gunmetal2", p=3.0)
            for ci, (ya, yb) in enumerate(((7, 19), (20, 32))):
                lo, hi = colours[(bi, s)][ci]
                cargo_pod(m, bx0, bx1, *sym(s, ya, yb), 5, 14, lo)
                if hi:
                    cargo_pod(m, bx0, bx1, *sym(s, ya, yb), 14, 23, hi)
                else:
                    # empty top slot: clamp pads and tie-down points showing
                    pads = rect(m, bx0 + 1, bx1 - 1, *sym(s, ya, yb))
                    m.paint_top(pads, "deck")
                    m.paint_top(pads & H.grid_mod(m, "x", 4), "deck2")
                    for cx_ in (bx0 + 1.5, bx1 - 1.5):
                        for cy_ in (ya + 0.5, yb - 0.5):
                            K.stack(m, cx_, cy_ * s, "hazard")
                    K.stack(m, (bx0 + bx1) / 2.0, (ya + yb) / 2.0 * s, "tractor_dim")
    # orange repaint accent: a stripe across one top container
    m.paint_top(rect(m, -2, 0, 7, 19), "orange")
    m.paint_top(rect(m, 0, 1, 7, 19), "orange2")
    # --- gantry frames over the racks --------------------------------------
    for f in frames:
        hoop(m, f + 1, 0, 3, 33.5, 2.0, C, G)
    # --- forward module and cockpit pod -----------------------------------
    fwd = pebble(m, (47, 0, 7), 14, 11, 15, 8, G, p=2.4).any(axis=2)
    m.paint_top(fwd & (x > 40) & H.grid_mod(m, "y", 5), G2)
    A.skin(m, 36, 62, 3, 13, seams=5, band=12, lit=9, lit_step=3, only=(G,), lit_span=(38, 46))
    # docking collar on the nose
    m.cylinder((59, 0, 8), 4.2, 3.0, "x", "gunmetal")
    m.cylinder((61, 0, 8), 3.4, 1.0, "x", "steel")
    m.cylinder((61.5, 0, 8), 2.2, 1.0, "x", "dark")
    A.hazard_rect(m, 56, 61, -9, -5)
    A.hazard_rect(m, 56, 61, 5, 9)
    for s in (1, -1):
        t = A.laser(m, 55, 62.5, 11.5 * s, 7, r=1.1)
        m.anchor("muzzle", t, 11.5 * s)
        K.v(m, 60.5, 13.5 * s, 12, "lamp_white")
        K.v(m, 59.5, 13.5 * s, 12, "lamp_amber")
    # cockpit pod: cream, wraparound glass, roof sensors
    pod = pebble(m, (47, 0, 14), 10.5, 8, 9, 10.5, C, p=2.3).any(axis=2)
    K.cut_above(m, pod & (x > 53), 21)
    A.windscreen(m, 50, 53, -6, 6, 24, mullions=4, seed=4, frame=G2)
    A.plate(m, 40, 49, -7, 7, C, ribs=None)
    m.paint_top(rect(m, 40, 49, -7, 7) & H.grid_mod(m, "y", 3), C2)
    m.paint_top(pod & (x > 53) & (np.abs(y) < 5), "glass")
    m.paint_top(pod & (x > 53) & (np.abs(y) < 0.6), G2)
    A.front_glass(m, -6, 6, 16, 21, frame=G2, xlim=(45, 60))
    for s in (1, -1):
        A.side_window(m, 47, 56, 17, 22, s, mullion=3, frame=G2)
    A.walls2(m, 39, 58, lambda xx, z, cur: G if z in (14, 15) else (C2 if z == 22 else None), only=(C,))
    A.mast(m, 41.5, 5.5, 25, 5, bars=((2, 2),), mat=C2)
    A.dish(m, 42.5, -4.5, 25, r=2.0)
    K.vent(m, 43, -2, 48, 2, axis="x")
    A.light_bar(m, 48.5, -6, 6, 25)
    # spine-to-module coupling: pipes and a hazard band
    for py in (-4.5, -2.5, 2.5, 4.5):
        m.cylinder((34, py, 15), 0.8, 6, "x", "pipe")
    A.hazard_rect(m, 36, 39, -14, 14)
    m.anchor("seat", 50, 0)
    # airlock door, port side of the forward module
    A.hatch_door(m, 37, 43, 4, 13, 1)
    m.anchor("door", 40, 15.5)
    # --- engine block: six bells ---------------------------------------
    pebble(m, (-55, 0, 13), 8, 7.5, 20.5, 11, G, p=2.6)
    for s in (1, -1):
        A.plate(m, -60, -50, *sym(s, 9, 18), C, ribs=2)
        A.hazard_rect(m, -62, -59, *sym(s, 2, 8))
    K.vent(m, -58, -6, -51, 6, axis="y")
    A.skin(m, -62, -48, 3, 23, seams=4, band=22, lit=18, lit_step=3, only=(G,))
    A.bells(m, -63, [(7, 9, 4.6), (-7, 9, 4.6), (7, 18, 4.2), (-7, 18, 4.2), (16, 12, 3.6), (-16, 12, 3.6)], length=3)
    # radiator wings beside the engine block
    for s in (1, -1):
        pebble(m, (-55, 23.5 * s, 11), 5.5, 5.5, 4, 1.6, "gunmetal", p=2.2)
        H.radiator(m, -58, -52, *sym(s, 21, 26), 12, 13, frame=G, fin="radiator", axis="x")
    belly(m)
    m.anchor("tractor", -4, 0)
    A.nav_lamps(m, -17, 33, -55, 0)
    A.cargo_points(m, [(-31, 26), (-31, -26), (-1, 26), (-1, -26), (28, 26), (28, -26)])
    return m


# -------------------------------------------------------------- lodestar


def tractor_ring(m, xc, yc, ri, ro, z0, z1, nseg=16):
    """Giant flat tractor ring in the xy plane: cream armour segments split
    by green joint blocks, a stepped outer rim, a glowing inner face with
    hot emitter nodes and steel service panels on alternate segments."""
    xg, yg, zg = m._grid()
    rr = np.hypot(xg - xc, yg - yc)
    a = np.arctan2(yg - yc, xg - xc)
    band = (rr <= ro) & (rr >= ri) & (zg >= z0) & (zg <= z1)
    m.fill(band, C)
    step = 2 * np.pi / nseg
    fa = np.mod(a + np.pi, step) / step
    joint = band & ((fa < 0.1) | (fa > 0.9))
    m.fill(joint, G)
    m.fill(joint & (zg > z1 - 0.5), G, only_empty=False)
    # outer wall bands (side faces)
    m.fill(band & ~joint & (rr > ro - 1.0) & (np.floor(zg) == z0 + 1), "gunmetal2")
    m.fill(band & ~joint & (rr > ro - 1.0) & (np.floor(zg) == z1 - 2), C2)
    inner3 = band & (rr < ri + 1.0) & (zg > z0 + 1) & (zg < z1 - 1)
    m.fill(inner3, "tractor_dim")
    x, y = m.xy()
    r2 = np.hypot(x - xc, y - yc)
    a2 = np.arctan2(y - yc, x - xc)
    fa2 = np.mod(a2 + np.pi, step) / step
    sg = np.floor((a2 + np.pi) / step)
    top = (r2 <= ro) & (r2 >= ri)
    outer = top & (r2 > ro - 1.1)
    K.cut_above(m, outer, int(z1))
    m.paint_top(outer, C2)
    jt = top & ((fa2 < 0.1) | (fa2 > 0.9))
    K.raise_top(m, jt & (r2 > ri + 0.8), G)
    m.paint_top(jt & (r2 > ri + 0.8) & (r2 < ri + 2), G2)
    mid = top & ~jt & (r2 > ri + 1.6) & (r2 < ro - 1.6) & (fa2 > 0.25) & (fa2 < 0.75)
    m.paint_top(mid & (np.mod(sg, 2) == 0), "steel")
    m.paint_top(mid & (np.mod(sg, 2) == 0) & (np.abs(r2 - (ri + ro) / 2) < 0.5), "steel2")
    m.paint_top(top & (r2 < ri + 1.1), "tractor_dim")
    for k in range(nseg * 2):
        ang = (k + 0.5) * step / 2 - np.pi
        K.paint(m, xc + (ri + 0.5) * np.cos(ang), yc + (ri + 0.5) * np.sin(ang), "tractor")
    return top


def lodestar():
    m = V.Model(140, 84, 36)
    # Heights: keel 3..6, body 20, sponsons 14, hold rim 22 (lids to 24),
    # bridge 28 (+mast), ring 6..14 (+joints 15, emitter pods 18),
    # hub to 19, engine block 22.
    rc = (35, 0)
    RI, RO = 26, 33
    # --- body ---------------------------------------------------------------
    blk(m, -64, 6, -10, 10, 3, 6, "gunmetal")
    body = T5.poly2d(m, [(-64, -16), (-2, -16), (8, -11), (8, 11), (-2, 16), (-64, 16)])
    T5.layers(m, body, 5, 20, G)
    bevel_top(m, body, 20, G2)
    x, y = m.xy()
    # --- giant tractor ring on yoke arms ----------------------------------
    tractor_ring(m, rc[0], rc[1], RI, RO, 6, 13.9)
    for s in (1, -1):
        # yoke arms from the body flanks to the ring's aft quarters
        ang = np.radians(132) * s
        px, py = rc[0] + RO * np.cos(ang) + 2, RO * np.sin(ang) * 1.0
        A.strut(m, (-14, 15 * s, 12), (px, py - 2 * s, 10), 2.4, G)
        A.strut(m, (-12, 15 * s, 7), (px + 1, py - 2 * s, 7), 1.4, "gunmetal")
        A.strut(m, (-14, 15 * s, 15), (px - 1, py - 2 * s, 13.5), 0.8, "steel")
        blk(m, px - 4, px + 4, py - 3 * s - 2, py - 3 * s + 2, 5, 16, G)
        m.paint_top(rect(m, px - 4, px + 4, py - 3 * s - 2, py - 3 * s + 2), "hazard")
        m.paint_top(rect(m, px - 3, px + 3, py - 3 * s - 1, py - 3 * s + 1), "steel2")
        # emitter pods on the ring at the front quarters, lasers forward
        for deg in (35, 85):
            a_ = np.radians(deg) * s
            ex, ey = rc[0] + (RO - 3.2) * np.cos(a_), (RO - 3.2) * np.sin(a_)
            m.cylinder((ex, ey, 13), 3.4, 4.0, "z", G)
            m.cylinder((ex, ey, 16), 2.6, 1.0, "z", G2)
            K.v(m, ex, ey, 17, "tractor")
            K.v(m, ex + 0.9, ey, 16, "lamp_amber")
        a_ = np.radians(28) * s
        lx, ly = rc[0] + (RO - 1) * np.cos(a_), (RO - 1) * np.sin(a_)
        blk(m, lx - 3, lx + 3, ly - 2, ly + 2, 13, 17, "gunmetal")
        t = A.laser(m, lx + 1, 69.5, ly, 15, r=1.1)
        m.anchor("muzzle", t, ly)
    # forward hazard band on the ring rim (scoop lip)
    rr2 = np.hypot(x - rc[0], y - rc[1])
    lip = (rr2 <= RO) & (rr2 > RO - 1.1) & (x > rc[0] + 28)
    m.paint_top(lip & (np.mod(np.floor(y + m.cy), 2) == 0), "hazard")
    m.paint_top(lip & (np.mod(np.floor(y + m.cy), 2) == 1), "hazard_k")
    # spokes and emitter hub
    for deg in (0, 120, 240):
        a_ = np.radians(deg + 60)
        A.strut(m, (rc[0], 0, 9), (rc[0] + (RI + 0.5) * np.cos(a_), (RI + 0.5) * np.sin(a_), 9), 1.0, "steel")
        A.strut(m, (rc[0], 0, 11), (rc[0] + (RI + 0.5) * np.cos(a_), (RI + 0.5) * np.sin(a_), 11), 0.6, "steel2")
    m.cylinder((rc[0], 0, 4), 5.0, 9.0, "z", "gunmetal")
    m.cylinder((rc[0], 0, 6), 5.6, 1.0, "z", G)
    m.cylinder((rc[0], 0, 13), 4.0, 3.0, "z", C)
    m.cylinder((rc[0], 0, 16), 2.6, 2.0, "z", "steel")
    rh = np.hypot(x - rc[0], y)
    m.paint_top((rh < 4.0) & (rh > 2.6), C2)
    m.paint_top(rh < 1.8, "tractor_dim")
    K.stack(m, rc[0], 0, "tractor")
    for k in range(6):
        a_ = k * np.pi / 3
        K.paint(m, rc[0] + 3.3 * np.cos(a_), 3.3 * np.sin(a_), "lamp_amber" if k % 2 else "tractor")
    # scoop throat: funnel from the ring into the bow intake
    throat = T5.poly2d(m, [(2, -11), (14, -15), (14, 15), (2, 11)])
    T5.layers(m, throat, 3, 14, "gunmetal")
    inner = T5.poly2d(m, [(2, -8), (14, -12), (14, 12), (2, 8)])
    K.cut_above(m, inner, 5)
    m.paint_top(inner, "dark")
    m.paint_top(inner & H.grid_mod(m, "x", 3), "tractor_dim")
    m.paint_top(inner & H.grid_mod(m, "x", 3) & (np.abs(y) < 2), "tractor")
    m.paint_top(throat & ~inner & (x > 12.5), "hazard")
    m.paint_top(throat & ~inner & (x > 12.5) & H.grid_mod(m, "y", 2), "hazard_k")
    m.paint_top(throat & ~inner & (x <= 12.5), G2)
    # conveyor from the intake back to the hold
    blk(m, -16, 4, -3, 3, 20, 21, "steel")
    m.paint_top(rect(m, -16, 4, -3, 3) & H.grid_mod(m, "x", 2), "dark")
    m.paint_top(rect(m, -16, 4, -2, 2) & H.grid_mod(m, "x", 4), "ore_grey")
    # --- bridge: cream block over the bow, glass toward the ring ---------
    br = T5.poly2d(m, [(-12, -9), (-2, -9), (4, -6), (4, 6), (-2, 9), (-12, 9)])
    T5.layers(m, br, 20, 28, C)
    bevel_top(m, br, 28, C2)
    K.cut_above(m, br & (x > 0), 25)
    A.windscreen(m, -4, 0, -6, 6, 28, mullions=4, seed=8, frame=G2)
    m.paint_top(br & (x > 0) & (np.abs(y) < 5), "glass")
    m.paint_top(br & (x > 0) & (np.abs(y) < 0.6), G2)
    A.front_glass(m, -6, 6, 21, 25, frame=G2, xlim=(-4, 8))
    for s in (1, -1):
        A.side_window(m, -4, 3, 22, 26, s, mullion=3, frame=G2)
    A.walls2(m, -12, 5, lambda xx, z, cur: G if z == 20 else None, only=(C,))
    A.mast(m, -9.5, 5.5, 28, 6, bars=((2, 2), (4, 1)), mat=C2)
    A.dish(m, -8.5, -5.5, 28, r=2.0)
    A.light_bar(m, -5.5, -5, 5, 28)
    m.anchor("seat", -1, 0)
    # --- ore hold (small): open hopper, lids folded out ---------------------
    hold = rect(m, -42, -18, -11, 11)
    A.slab(m, -44, -16, -13, 13, 19, 22, mat="gunmetal", trim="steel2", under=None)
    K.cut_above(m, hold, 18)
    m.paint_top(hold, "dark")
    rng = np.random.default_rng(5)
    hh = m.heights()
    for (i, j) in zip(*np.nonzero(hold)):
        r_ = rng.random()
        if r_ < 0.6:
            m.g[i, j, hh[i, j]] = V.M["ore_grey" if r_ < 0.35 else ("rock4" if r_ < 0.5 else "rock2")]
            if rng.random() < 0.35:
                m.g[i, j, hh[i, j] + 1] = V.M["ore_grey" if rng.random() < 0.6 else "rock1"]
            if rng.random() < 0.05:
                m.g[i, j, hh[i, j]] = V.M["brass"]
    m.paint_top(hold & H.grid_mod(m, "x", 8, 2), "gunmetal2")
    for s in (1, -1):
        blk(m, -42, -18, *sym(s, 13, 19), 21, 22, C)            # open lid, laid outboard
        m.paint_top(rect(m, -42, -18, *sym(s, 13, 19)) & H.grid_mod(m, "x", 3), C2)
        m.paint_top(H.ring(rect(m, -42, -18, *sym(s, 13, 19))), G2)
        for hx in (-38, -22):
            blk(m, hx - 1, hx + 1, *sym(s, 12, 14), 21, 23, "steel")       # hinges
        m.paint_top(rect(m, -42, -18, *sym(s, 11, 12)) & H.grid_mod(m, "x", 2), "tractor_dim")
    # --- processing sponsons ----------------------------------------------
    for s in (1, -1):
        A.slab(m, -56, -20, *sym(s, 15, 25), 4, 14, mat=G)
        A.skin(m, -56, -20, 4, 13, seams=6, band=12, lit=9, lit_step=4, sides=(s,), only=(G,))
        K.vent(m, -54, *sym(s, 17, 23)[:1], -46, sym(s, 17, 23)[1], axis="x")
        A.plate(m, -44, -34, *sym(s, 17, 23), C, ribs=2)
        A.walls2(m, -44, -34, lambda xx, z, cur: "orange" if z == 14 and s > 0 else None, sides=(s,), only=(C, C2))
        for px in (-30.5, -26.5, -22.5):
            m.cylinder((px, 20 * s, 14), 1.5, 3, "z", "steel")
            K.v(m, px, 20 * s, 17, "gunmetal2")
        K.line(m, [(-30.5, 18 * s), (-30.5, 14 * s)], 18, "pipe")
        K.line(m, [(-22.5, 18 * s), (-22.5, 14 * s)], 18, "pipe")
    A.skin(m, -64, 8, 5, 19, seams=6, band=18, lit=15, lit_step=3, only=(G,))
    A.hatch_door(m, -12, -6, 6, 16, 1)
    m.anchor("door", -9, 16.5)
    # --- engine block -----------------------------------------------------
    A.slab(m, -68, -56, -19, 19, 3, 22, mat=G)
    for s in (1, -1):
        A.plate(m, -66, -58, *sym(s, 9, 17), C, ribs=2)
        A.hazard_rect(m, -68, -66, *sym(s, 1, 8))
    K.vent(m, -65, -5, -59, 5, axis="y")
    A.skin(m, -68, -56, 3, 21, seams=4, band=20, only=(G,))
    A.bells(m, -69, [(7, 9, 4.4), (-7, 9, 4.4), (7, 17, 4.0), (-7, 17, 4.0), (15, 12, 3.4), (-15, 12, 3.4)], length=3)
    belly(m)
    m.anchor("tractor", rc[0], rc[1])
    A.nav_lamps(m, -50, 24, -62, 0)
    A.cargo_points(m, [(-24, 15), (-24, -15), (-36, 15), (-36, -15), (-48, 15), (-48, -15)])
    return m


# ------------------------------------------------------------- leviathan


def portal_crane(m, xc, y0, y1, z0, z1, trolley_y=0.0, seed=0):
    """Container gantry crane riding deck-edge rails: green legs with
    hazard feet, cream box beam with darker ribs, a trolley with an amber-
    lit cab and a spreader hanging down on cables."""
    for (a, b) in ((y0, y0 + 3), (y1 - 3, y1)):
        blk(m, xc - 2, xc + 2, a, b, z0, z0 + 2, "gunmetal")               # bogie
        blk(m, xc - 1, xc + 2, a, b, z0 + 2, z1, G)
        blk(m, xc - 1, xc + 2, a, b, z0 + 2, z0 + 4, "hazard")
        A.walls2(m, xc - 2, xc + 3, lambda x, z, cur: "hazard_k" if (int(np.floor(x)) + z) % 2 == 0 else None,
                 z0=z0 + 2, z1=z0 + 4, only=("hazard",))
        A.strut(m, (xc + 0.5, (a + b) / 2.0, z0 + 8), (xc + 0.5, (a + b) / 2.0 + (8 if a < 0 else -8), z1 - 2), 0.6, G2)
    blk(m, xc - 2, xc + 3, y0, y1, z1, z1 + 2, C)
    r = rect(m, xc - 2, xc + 3, y0, y1)
    m.paint_top(H.ring(r), C2)
    m.paint_top(r & H.grid_mod(m, "y", 3), C2)
    # trolley and cab
    blk(m, xc - 3, xc + 4, trolley_y - 3, trolley_y + 3, z1 + 2, z1 + 4, G)
    m.paint_top(rect(m, xc - 3, xc + 4, trolley_y - 3, trolley_y + 3) & H.grid_mod(m, "x", 2), G2)
    K.v(m, xc + 3, trolley_y + 2, z1 + 3, "window")
    K.v(m, xc + 3, trolley_y + 1, z1 + 3, "window_dim")
    blk(m, xc - 3, xc + 4, trolley_y - 3, trolley_y + 3, z1 - 3, z1 - 2, "steel2")       # spreader
    for (cx_, cy_) in ((xc - 2, trolley_y - 2), (xc + 3, trolley_y + 2)):
        for k in range(z1 - 2, z1):
            K.v(m, cx_, cy_, k, "steel")
    K.v(m, xc, trolley_y, z1 + 4, "lamp_amber")
    for yy in (y0 + 1.5, y1 - 1.5):
        K.v(m, xc, yy, z1 + 2, "lamp_amber")


def leviathan():
    m = V.Model(153, 72, 40)
    # Heights: keel 3..6, hull 14 (deck), containers 14..26 in 4-voxel tiers,
    # crane beams 31..33 (+trolley 35), forecastle 18, bridge tower 34 (+mast
    # 39), engine block 22.
    # v0.87: rounded forms: a whale-backed pebble hull, capsule cargo pods,
    # a stepped pebble bridge tower and a rounded engine pod
    pebble(m, (2, 0, 4), 70, 66, 16, 3, "gunmetal", p=2.6)
    hull = pebble(m, (4, 0, 8), 70, 68, 24, 7, G, p=2.7).any(axis=2)
    zg = m._grid()[2]
    m.g[(m.g == V.M[G]) & (zg >= 12)] = V.M[C]
    x, y = m.xy()
    deck = rect(m, -62, 54, -23, 23)
    m.paint_top(deck, "deck")
    m.paint_top(deck & H.grid_mod(m, "x", 4), "deck2")
    A.skin(m, -64, 75, 4, 11, seams=8, band=None, lit=(8, 10), lit_step=2, only=(G,), seed=3, lit_span=(-62, 50))
    A.walls2(m, -64, 75, lambda xx, z, cur: C2 if int(np.floor(xx)) % 8 == 0 else None, z0=12, z1=14, only=(C,))
    # crew sponsons along the flanks: lit decks, cream caps, lamps
    for s in (1, -1):
        sp = pebble(m, (5, 25 * s, 8.5), 36, 36, 4, 4, G, p=2.4).any(axis=2)
        m.paint_top(sp & (m.heights() == 12) & ~H.ring(sp), C)
        m.paint_top(sp & (m.heights() == 12) & H.grid_mod(m, "x", 4), C2)
        for lx in np.arange(-24, 36, 8):
            K.stack(m, lx, 26.5 * s, "lamp_amber")
    A.walls2(m, -30, 40, lambda xx, z, cur: ("window" if int(np.floor(xx)) % 7 == 0 else "window_dim")
             if z in (8, 10) and int(np.floor(xx)) % 2 == 0 else None, only=(G,))
    # deck-edge crane rails
    for s in (1, -1):
        blk(m, -40, 56, *sym(s, 22, 24), 14, 15, "steel")
        m.paint_top(rect(m, -40, 56, *sym(s, 22, 24)) & H.grid_mod(m, "x", 3), "steel2")
    # --- container stacks: 5 bays x 6 rows, 1..3 tiers ------------------------
    rng = np.random.default_rng(23)
    pal = [C, C, G, G, C, "steel", G2, C2]
    bays = [(-36, -19), (-17, 0), (2, 19), (21, 38), (40, 54)]
    for bi, (bx0, bx1) in enumerate(bays):
        for ri in range(6):
            ya = -21 + ri * 7
            yb = ya + 6.5
            n = int(rng.choice([1, 2, 2, 3, 3, 3]))
            if bi == 4:
                n = min(n, 2)
            for t in range(n):
                body = pal[int(rng.integers(len(pal)))]
                cargo_pod(m, bx0, bx1, ya, yb, 14 + 4 * t, 18 + 4 * t, body)
        # lashing bridges between bays
        hoop(m, bx1 + 1, 0, 10, 24, 1.8, "steel2", "steel")
        m.paint_top(rect(m, bx1, bx1 + 2, -23, 23) & H.grid_mod(m, "y", 4), "hazard")
    # orange repaint accent: two containers' roofs carry a stripe
    m.paint_top(rect(m, 8, 10, -21, -14.5), "orange")
    m.paint_top(rect(m, 8, 10, 14, 20.5), "orange")
    for xc_, ty in ((-1, 7.0), (39, -10.0)):
        portal_crane(m, xc_, -26, 26, 14, 31, trolley_y=ty)
    # --- forecastle: raised bow deck, shuttle pad, turrets, bow door ------
    fc = pebble(m, (60, 0, 14), 13, 8, 21, 4.5, G, p=2.4).any(axis=2)
    T5.pad(m, 63, 0, 6.5)
    for s in (1, -1):
        t = A.turret(m, 60, 15 * s, 18, r=2.6, barrel=5, angle=0.35 * s)
        m.anchor("muzzle", t[0], t[1])
        K.v(m, 70, 9 * s, 18, "lamp_white")
        K.v(m, 56.5, 21 * s, 18, "lamp_amber")
    A.wallsx(m, -7, 7, lambda yy, z, cur: ("hazard" if (int(np.floor(yy)) + z) % 2 else "hazard_k")
             if (z in (5, 13) or abs(yy) > 6) else ("dark" if abs(yy) < 0.6 else C2), front=True, z0=5, z1=14, xlim=(60, 80))
    A.wallsx(m, -15, 15, lambda yy, z, cur: "window" if z == 16 and int(np.floor(yy)) % 3 == 0 else None,
             front=True, z0=15, z1=18, xlim=(60, 80))
    # --- bridge tower aft --------------------------------------------------
    pebble(m, (-49, 0, 14), 11, 11, 16, 8.5, C, p=2.4)
    pebble(m, (-50, 0, 21), 8, 8, 13, 7.5, C, p=2.4)
    pebble(m, (-49, 0, 27), 7, 7, 11, 7, C, p=2.3)
    pebble(m, (-45.5, 0, 32), 3.5, 3.5, 22, 2.2, C, p=2.2)             # bridge wings
    roof = rect(m, -56, -46, -11, 11)
    K.raise_top(m, roof & ~H.ring(roof), G)
    m.paint_top(roof & ~H.ring(roof) & H.grid_mod(m, "x", 2), G2)
    for (xa, xb, z0_, z1_) in ((-60, -38, 15, 22), (-58, -42, 23, 28), (-56, -42, 29, 34)):
        A.skin(m, xa, xb, z0_ - 1, z1_ - 1, seams=0, band=None, lit=(z0_ + 2, z0_ + 4) if z1_ - z0_ > 6 else (z0_ + 2,),
               lit_step=2, only=(C,), seed=z0_)
    A.wallsx(m, -27, 27, lambda yy, z, cur: "glass" if z in (31, 32) else (G if z == 30 else None),
             front=True, z0=30, z1=34, xlim=(-46, -30))
    A.wallsx(m, -16, 16, lambda yy, z, cur: ("window_dim" if int(np.floor(yy)) % 2 else "dark") if z in (17, 19, 24, 26) else None,
             front=True, z0=15, z1=28, xlim=(-46, -30), only=(C, C2))
    A.walls2(m, -49, -42, lambda xx, z, cur: "glass" if z in (31, 32) else None, z0=30, z1=34, only=(C, C2, G, G2))
    m.paint_top(rect(m, -46, -42, -10, 10), "glass")
    m.paint_top(rect(m, -46, -42, -10, 10) & H.grid_mod(m, "y", 3), C2)
    m.paint_top(rect(m, -60, -38, -16, 16) & (m.heights() == 22) & H.grid_mod(m, "x", 3), C2)
    A.mast(m, -51, 0, 35, 4, bars=((2, 4), (3, 2)), mat="steel")
    A.dish(m, -54, 7, 35, r=2.0)
    A.dish(m, -54, -7, 35, r=2.0)
    m.anchor("seat", -44, 0)
    # heat-exchanger stacks behind the tower
    for s in (1, -1):
        pebble(m, (-62, 8 * s, 14), 2.5, 2.5, 4, 16, G, p=2.2)
        m.paint_top(rect(m, -64, -60, *sym(s, 4, 12)), "dark")
        m.paint_top(rect(m, -64, -60, *sym(s, 4, 12)) & H.grid_mod(m, "y", 2), "radiator")
        A.walls2(m, -64, -60, lambda xx, z, cur: C if z in (27, 28) else None, only=(G,), sides=(s,))
        A.wallsx(m, *sym(s, 4, 12), lambda yy, z, cur: C if z in (27, 28) else None, front=False, z0=14, z1=30, xlim=(-70, -58))
    # boarding hatch and big side cargo doors
    A.hatch_door(m, -36, -32, 4, 11, 1)
    m.anchor("door", -34, 24.5)
    for s in (1, -1):
        for (dx0, dx1) in ((-24, -6), (12, 30)):
            A.cargo_door(m, dx0, dx1, 4, 12, s, lamp=False)
    # --- engine block: six bells, aft turrets --------------------------------
    pebble(m, (-69, 0, 12.5), 7.5, 7, 27, 10, G, p=2.6)
    for s in (1, -1):
        A.plate(m, -73, -65, *sym(s, 15, 25), C, ribs=2)
        A.hazard_rect(m, -76, -74, *sym(s, 1, 14))
        t = A.turret(m, -68, 20 * s, 23, r=2.4, barrel=4, angle=np.pi / 2 * s)
        m.anchor("muzzle", t[0], t[1])
    K.vent(m, -73, -10, -65, 10, axis="y")
    A.skin(m, -76, -62, 3, 21, seams=4, band=20, lit=17, lit_step=3, only=(G,))
    A.bells(m, -77, [(0, 8, 5.0), (14, 8, 5.0), (-14, 8, 5.0), (7, 17, 4.4), (-7, 17, 4.4)], length=4)
    belly(m, period=8)
    m.anchor("tractor", 10, 0)
    A.nav_lamps(m, -45, 21, -70, 0, zp=34)
    A.cargo_points(m, [(46, 12), (46, -12), (10, 12), (10, -12), (-27, 12), (-27, -12)])
    return m


MODELS = {
    "vx_ship_mule": (mule, 0.18),
    "vx_ship_packhorse": (packhorse, 0.27),
    "vx_ship_lodestar": (lodestar, 0.27),
    "vx_ship_leviathan": (leviathan, 0.72),
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        fn, mpv = MODELS[n]
        m = fn()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        lim = m.sx * (m.sz + 1)
        print("%-20s %dx%dx%d voxels (%.2f m/vox, %.0f m), max h %d, sx*(sz+1)=%d%s, anchors %s" % (
            n, m.sx, m.sy, m.sz, mpv, m.sx * mpv, h.max(), lim, "" if lim <= 16384 and m.sz <= 44 else " OVER LIMIT",
            {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
