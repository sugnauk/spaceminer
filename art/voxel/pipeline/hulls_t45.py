"""Beltbreaker player hulls, tiers 4-5: capital ships in the round-1 style
(hulls.py). Run from the repo root:

    python3 art/voxel/pipeline/hulls_t45.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Same colour language as round 1: white / light-grey armour, gunmetal
structure, orange safety panels, black detail, blue thruster bells, cyan
utility glow and amber lit windows.

  vx_ship_dreadminer   capital extraction: ring structure, 4-emitter beam array
  vx_ship_wraith       exotic agile miner: forward prongs, cyan power core
  vx_ship_leviathan    capital hauler: cargo spine with container racks
  vx_ship_bastion      mining platform: deck, drill turrets, pads, cranes
  vx_ship_monarch      carrier command: twin flight decks, command island
  vx_ship_eclipse      phase explorer: long thin dark hull, cyan phase vanes
  vx_ship_paragon      flagship: layered white armour, gold trim, big bridge
  vx_ship_worldbreaker formation breaker: giant rotary cutter head

Anchors as in hulls.py: muzzle, engine (one per bell), tractor, lights
(red port, green starboard, white tail) and cargo (6 pod centres, fill
order, port / starboard pairs).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from hulls import sym, nav_lamps, cargo_points  # noqa: E402


def top_seams(m, xs, h, ymin=3):
    x, y = m.xy()
    K.seam_x(m, xs, (m.heights() == h) & (np.abs(y) > ymin))


# ------------------------------------------------------------ dreadminer


def dreadminer():
    m = V.Model(112, 56, 34)
    # Heights: keel 4, hull 14, ring 5..17, refinery 19 (+stacks 25),
    # storage 20, bridge 21, mast 28. Beam array centred z 5..7.
    m.polygon([(-50, -13), (36, -13), (44, -10), (44, 10), (36, 13), (-50, 13)], 0, 3.9, "gunmetal")
    m.polygon([(-48, -12), (32, -12), (40, -8), (40, 8), (32, 12), (-48, 12)], 1, 13.9, "white")
    top_seams(m, [-41.5, -33.5, 21.5, 27.5], 14)
    C.hull_skin(m, -48, 41, 14, lit_rows=(10, 7), seams=6, seed=21, stripe=4)
    # --- aft storage sponsons: armoured bins with orange panels ----------
    for s in (1, -1):
        H.armour(m, -47, -30, *sym(s, 11, 21), 1, 12)
        H.panel(m, -44, -33, *sym(s, 14, 19), "orange", seam=[-38.5])
        H.hazard_edge(m, -32, -30, *sym(s, 12, 21))
        H.walls(m, -47, -30, lambda xx, z: "orange" if z in (4, 5) else
                ("white2" if int(np.floor(xx)) % 4 == 0 else None), only=("white",), sides=(s,))
    # --- aft dorsal ore storage: two rows of containers ------------------
    for i, cx in enumerate((-47, -39)):
        for s in (1, -1):
            C.container(m, cx, cx + 8, *sym(s, 1, 10), 14, 19, body="orange" if (i + (s > 0)) % 3 else "white", seed=i * 2 + s)
    # --- ring structure around the mid hull ------------------------------
    xr = -4
    C.hring(m, xr, 4, 17, 18, 23.5, seg=12)
    x, y = m.xy()
    for ang in (np.pi / 3, np.pi / 2, 2 * np.pi / 3):
        for s in (1, -1):
            a = ang * s
            ca, sa = np.cos(a), np.sin(a)
            p0 = (xr + ca * 8, sa * 8)
            p1 = (xr + ca * 19, sa * 19)
            nx, ny = -sa * 2.2, ca * 2.2
            pts = [(p0[0] + nx, p0[1] + ny), (p1[0] + nx, p1[1] + ny), (p1[0] - nx, p1[1] - ny), (p0[0] - nx, p0[1] - ny)]
            msk = C.poly2d(m, pts)
            C.layers(m, msk, 6, 12, "gunmetal", only_empty=True)
            core = C.poly2d(m, [(p0[0] + nx * 0.4, p0[1] + ny * 0.4), (p1[0] + nx * 0.4, p1[1] + ny * 0.4),
                                (p1[0] - nx * 0.4, p1[1] - ny * 0.4), (p0[0] - nx * 0.4, p0[1] - ny * 0.4)])
            m.paint_top(msk & core & (m.heights() == 12), "orange")
            m.paint_top(msk & ~core & (m.heights() == 12) & H.grid_mod(m, "x", 2), "steel2")
    # amber clamp lamps on the ring top at the spoke ends
    for ang in (np.pi / 2, -np.pi / 2, 0.0, np.pi):
        K.stack(m, xr + np.cos(ang) * 20.7, np.sin(ang) * 20.7, "lamp_amber")
    # --- refinery inside the ring -----------------------------------------
    C.refinery(m, -20, 8, -7, 7, 14, 19)
    for (sx_, sy_) in ((-16.5, 4.5), (-16.5, -4.5), (4.5, 4.5)):
        C.stack(m, sx_, sy_, 19, 6, 1.8, glow="furnace", dim="ember", mat="steel")
    # ore pipes from refinery to storage
    for py in (3.5, -3.5):
        K.line(m, [(-31, py), (-22, py)], 14, "pipe")
        K.line(m, [(-31, py), (-22, py)], 15, "pipe")
    # --- bridge ----------------------------------------------------------
    C.bridge(m, 16, 32, -7, 7, 14, 21, glass_len=5, seed=3)
    H.mast(m, 19.5, 3.5, 21, 7, bars=((2, 2), (5, 1)), mat="white2")
    K.dish(m, 20.5, -3.5, 21, r=2.0)
    for s in (1, -1):
        H.panel(m, 12, 15, *sym(s, 3, 10), "orange")
        H.windows(m, -28, 14, 11.5 * s, seed=7 + s, step=3)
    # --- capital mining beam array (4 emitters) --------------------------
    H.armour(m, 32, 42, -16, 16, 0, 13, mat="gunmetal", trim="steel2", under=None)
    H.panel(m, 33, 39, -13, 13, "orange", seam=[35.5])
    K.chevrons(m, 33, -13, 39, 13, period=1, a="orange", b="orange2")
    for s in (1, -1):
        t = C.emitter(m, 40, 5 * s, 8, r=2.8, length=13)
        m.anchor("muzzle", t, 5 * s)
        t = C.emitter(m, 39, 12.5 * s, 5, r=2.4, length=11)
        m.anchor("muzzle", t, 12.5 * s)
    # --- engines ----------------------------------------------------------
    H.armour(m, -52, -44, -17, 17, 0, 16, mat="white")
    for s in (1, -1):
        H.panel(m, -51, -45, *sym(s, 9, 16), "orange")
        H.hazard_edge(m, -52, -50, *sym(s, 1, 8))
    C.bells(m, -56, [(5.5, 5, 3.6), (-5.5, 5, 3.6), (13.5, 5, 3.4), (-13.5, 5, 3.4),
                     (5.5, 12.5, 3.2, 1), (-5.5, 12.5, 3.2, 1)], length=6)
    H.hull_walls(m, -52, -44, 16, seams=3)
    K.greebles(m, rect(m, -30, -22, -9, 9), ["white2", "steel", "gunmetal"], 0.35, seed=5)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -38.5, 20.5, -49.5, 0)
    cargo_points(m, [(-38, 25.5), (-38, -25.5), (26, 20.5), (26, -20.5), (-4, 28), (-4, -28)])
    return m


# ---------------------------------------------------------------- wraith


def wraith():
    m = V.Model(76, 44, 24)
    # Heights: keel 4, hull 10, ridge 12, core mount 13, core ring 16,
    # sensor masts 21, prongs 2..8.
    m.polygon([(-34, -8), (6, -7), (26, -3), (26, 3), (6, 7), (-34, 8)], 0, 3.9, "gunmetal")
    m.polygon([(-33, -7), (4, -6), (31, -1.5), (31, 1.5), (4, 6), (-33, 7)], 1, 9.9, "white")
    m.polygon([(-30, -3.5), (0, -3.5), (20, -1.5), (20, 1.5), (0, 3.5), (-30, 3.5)], 10, 11.9, "white")
    x, y = m.xy()
    m.paint_top((m.heights() == 12) & (np.abs(y) < 0.6), "tractor_dim")
    m.paint_top((m.heights() == 12) & (np.abs(np.abs(y) - 3) < 0.5), "white2")
    top_seams(m, [-26.5, 8.5, 16.5], 10, ymin=3.5)
    C.hull_skin(m, -34, 32, 10, lit_rows=(7,), seams=5, seed=31, stripe=4)
    # --- swept forward prongs --------------------------------------------
    for s in (1, -1):
        pts = [(-18, 7), (-12, 15), (-4, 17), (22, 13.5), (37, 10.5), (24, 10), (-4, 8.5)]
        msk = C.poly2d(m, C.mir(pts, s))
        C.layers(m, msk, 2, 4, "gunmetal2")
        C.layers(m, msk, 4, 8, "white")
        x, y = m.xy()
        ay = np.abs(y)
        inner = msk & ~np.roll(msk, s, 1)
        m.paint_top(H.ring(msk), "white2")
        m.paint_top(msk & (x > 8) & (x < 20) & (ay > 11.5) & (ay < 14), "orange")
        m.paint_top(msk & (x > -6) & (x < 4) & (ay > 10.5) & (ay < 15), "gunmetal")
        m.paint_top(msk & (ay < 10.6) & (x > -4) & (x < 30), "tractor_dim")
        K.seam_x(m, [-0.5, 7.5, 20.5], msk)
        H.walls(m, -18, 37, lambda xx, z: "tractor_dim" if z == 4 else ("dark" if z == 6 and int(np.floor(xx)) % 3 == 0 else None),
                only=("white",), sides=(s,))
        # prong tip emitter
        K.v(m, 36.5, 10.5 * s, 5, "laser")
        K.v(m, 35.5, 10.5 * s, 5, "ember")
        K.v(m, 36.5, 10.5 * s, 6, "ember")
        m.anchor("muzzle", 37, 10.5 * s)
        # rear swept fins
        fin = C.poly2d(m, C.mir([(-34, 7), (-24, 7.5), (-29, 18), (-35, 20), (-37, 17)], s))
        C.layers(m, fin, 1, 3, "gunmetal")
        C.layers(m, fin, 3, 5, "white")
        m.paint_top(H.ring(fin), "white2")
        m.paint_top(fin & (np.abs(y) > 12) & (np.abs(y) < 16) & (x > -33), "orange")
    # nose beam
    t = C.emitter(m, 27, 0, 5, r=1.8, length=8)
    m.anchor("muzzle", t, 0)
    # --- contained exotic power core --------------------------------------
    xc = -12
    H.armour(m, -22, -2, -8, 8, 10, 13, mat="gunmetal", trim="steel2", under=None)
    C.hring(m, xc, 13, 16, 4.5, 7.6, seg=8, mat="tractor_dim", joint="gunmetal",
            inner=("tractor", "tractor_dim"), panel=None, rim=None)
    x, y = m.xy()
    rr = np.hypot(x - xc, y)
    m.paint_top((rr > 5.5) & (rr < 6.6) & (m.heights() == 16), "tractor")
    m.ellipsoid((xc, 0, 13.5), (2.6, 2.6, 2.4), "dark")
    m.ellipsoid((xc, 0, 14.0), (1.4, 1.4, 1.6), "tractor")
    for a in range(4):
        aa = a * np.pi / 2 + np.pi / 4
        K.stack(m, xc + 8.6 * np.cos(aa), 8.6 * np.sin(aa), "steel")
    # --- sensor / science array --------------------------------------------
    H.armour(m, 4, 14, -4, 4, 12, 14, mat="white", under=None)
    H.mast(m, 6.5, 2.0, 14, 7, bars=((2, 2), (5, 1)), mat="white2", lamp="lamp_white")
    H.mast(m, 9.5, -2.0, 14, 5, bars=((2, 1),), mat="steel", lamp="tractor")
    K.dish(m, 12.0, 1.5, 14, r=1.6)
    for xx in (-27.5, -24.5):
        K.v(m, xx, 0, 12, "steel")
        K.v(m, xx, 0, 13, "steel")
        K.v(m, xx, 0, 14, "tractor")
    # canopy
    scr = rect(m, 14, 22, -2, 2)
    K.raise_top(m, scr, "glass")
    m.paint_top(scr & (np.abs(y) < 0.6), "white2")
    K.paint(m, 20.5, 0.5, "engine_dim")
    # --- tri-cluster main engines + prong root thrusters ------------------
    H.armour(m, -34, -27, -10, 10, 0, 13, mat="white")
    for s in (1, -1):
        H.panel(m, -33, -28, *sym(s, 6, 9), "orange")
    C.bells(m, -38, [(5, 4.5, 3.4), (-5, 4.5, 3.4), (0, 10, 3.2, 1)], length=5)
    for s in (1, -1):
        C.bells(m, -22, [(12 * s, 5, 2.4)], length=3)
    H.hull_walls(m, -34, -27, 13, seams=3)
    m.anchor("tractor", -4, 0)
    nav_lamps(m, -32.5, 18.5, -30.5, 0)
    cargo_points(m, [(-10, 20), (-10, -20), (14, 19), (14, -19), (-24, 13), (-24, -13)])
    return m


# ------------------------------------------------------------- leviathan


def leviathan():
    m = V.Model(140, 52, 28)
    # Heights: keel 4, spine 12 (+walkway 14), containers 3..17 (+caps 18),
    # rack frames 19, bridge 17, mast 24.
    m.polygon([(-62, -7), (56, -7), (62, -4), (62, 4), (56, 7), (-62, 7)], 0, 3.9, "gunmetal")
    blk(m, -60, 54, -5, 5, 1, 12, "white")
    blk(m, -60, 52, -2, 2, 12, 14, "steel")
    x, y = m.xy()
    m.paint_top(rect(m, -60, 52, -2, 2) & H.grid_mod(m, "x", 2), "steel2")
    m.paint_top(rect(m, -60, 52, -0.9, 0.9) & H.grid_mod(m, "x", 6), "lamp_amber")
    frames = (-58, -31, -4, 23, 50)
    rng = np.random.default_rng(42)
    for fi in range(len(frames) - 1):
        bx0 = frames[fi] + 3
        for s in (1, -1):
            blk(m, bx0, bx0 + 24, *sym(s, 5, 24), 1, 3, "gunmetal2")      # cradle
            for k in range(3):
                cx0 = bx0 + k * 8
                for (ya, yb) in ((5.5, 14.5), (15, 24)):
                    for (za, zb) in ((3, 10), (10, 17)):
                        r_ = rng.random()
                        if r_ < 0.07 and za == 10:
                            continue
                        body = "orange" if r_ < 0.72 else ("white" if r_ < 0.86 else ("steel" if r_ < 0.94 else "teal"))
                        C.container(m, cx0, cx0 + 8, *sym(s, ya, yb), za, zb, body=body, seed=int(r_ * 1000))
    # side wall detail on the outer containers
    H.walls(m, -55, 50, lambda xx, z: "orange2" if z in (4, 11) else ("dark" if z in (7, 14) and int(np.floor(xx)) % 8 in (2, 3, 4) else None),
            only=("orange",))
    # rack frames: white bulkheads with gunmetal posts, clamp glows on top
    for f in frames:
        H.armour(m, f, f + 3, -25, 25, 1, 19, mat="white", under=None)
        H.hazard_edge(m, f, f + 3, -3, 3)
        for s in (1, -1):
            K.paint(m, f + 1.5, 14.5 * s, "tractor")
            K.paint(m, f + 1.5, 5.0 * s, "tractor_dim")
            blk(m, f + 0.5, f + 2.5, *sym(s, 24, 26), 0, 17, "gunmetal")
        H.walls(m, f, f + 3, lambda xx, z: "orange" if z in (5, 6, 12, 13) else ("gunmetal" if z == 2 else None),
                only=("white", "white2"))
    # --- bow: hull block, bridge, mining laser ----------------------------
    H.armour(m, 52, 64, -9, 9, 1, 12)
    x, y = m.xy()
    K.cut_above(m, (x > 60) & (np.abs(y) > 5), 8)
    H.panel(m, 53, 58, -7, 7, "orange", seam=[55.5])
    C.bridge(m, 50, 62, -6, 6, 12, 17, glass_len=4, seed=9)
    H.mast(m, 52.5, -3.5, 17, 6, bars=((2, 2), (4, 1)), mat="white2")
    K.dish(m, 54.5, 3.0, 17, r=1.6)
    H.hull_walls(m, 52, 65, 12, seams=3, lit=8, seed=4)
    blk(m, 62, 66, -4, 4, 0, 8, "gunmetal")
    t = C.emitter(m, 63, 0, 4.5, r=2.2, length=5)
    m.anchor("muzzle", t, 0)
    for s in (1, -1):
        K.v(m, 65.5, 3.5 * s, 7, "lamp_amber")
    # --- engine block --------------------------------------------------------
    H.armour(m, -66, -57, -24, 24, 0, 17, mat="white")
    for s in (1, -1):
        H.panel(m, -65, -58, *sym(s, 13, 22), "orange", seam=[-61.5])
        H.hazard_edge(m, -66, -64, *sym(s, 3, 11))
    C.bells(m, -70, [(6, 5, 3.6), (-6, 5, 3.6), (16, 5, 3.6), (-16, 5, 3.6),
                     (6, 12.5, 3.4, 1), (-6, 12.5, 3.4, 1)], length=6)
    H.hull_walls(m, -66, -57, 17, seams=3, lit=12, seed=8)
    K.vent(m, -64, -10, -59, 10, axis="x")
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -2.5, 25.0, -60.5, 0)
    cargo_points(m, [(-17, 30), (-17, -30), (10, 30), (10, -30), (-44, 30), (-44, -30)])
    return m


# --------------------------------------------------------------- bastion


def bastion():
    m = V.Model(120, 64, 28)
    # Heights: keel 3, deck 7, pads 8, tower 16 / bridge 20, refinery 13,
    # turrets 12, cranes 18..20, masts 24.
    deck_pts = [(-54, -30), (46, -30), (52, -24), (52, 24), (46, 30), (-54, 30)]
    m.polygon(deck_pts, 0, 2.9, "gunmetal")
    m.polygon([(-53, -29), (45.5, -29), (51, -23.5), (51, 23.5), (45.5, 29), (-53, 29)], 1, 6.9, "white")
    x, y = m.xy()
    inner = C.poly2d(m, [(-50, -26), (43, -26), (48, -21), (48, 21), (43, 26), (-50, 26)])
    m.paint_top(inner, "deck")
    m.paint_top(inner & (H.grid_mod(m, "x", 8) | H.grid_mod(m, "y", 8)), "deck2")
    m.paint_top(H.ring(inner), "white2")
    edge = C.poly2d(m, [(-53, -29), (45.5, -29), (51, -23.5), (51, 23.5), (45.5, 29), (-53, 29)]) & ~inner
    K.raise_top(m, edge & ~H.grid_mod(m, "x", 5), "white")                   # bulwark
    m.paint_top(edge & (np.abs(y) > 27.5) & H.grid_mod(m, "x", 10), "orange")
    C.hull_skin(m, -54, 52, 7, lit_rows=(4,), seams=5, seed=41)
    H.walls(m, -54, 52, lambda xx, z: "orange" if z == 5 and int(np.floor(xx)) % 10 < 6 else None, only=("white", "white2"))
    # work zones: hazard-edged orange deck plates under the drill turrets,
    # white lane markings along the deck
    for s in (1, -1):
        for (zx0, zx1, zy0, zy1) in ((26, 44, 12, 26), (0, 16, 15, 26)):
            zr = rect(m, zx0, zx1, *sym(s, zy0, zy1))
            m.paint_top(zr, "orange2")
            m.paint_top(H.ring(zr), "hazard")
            m.paint_top(H.ring(zr) & H.grid_mod(m, "x", 2) & H.grid_mod(m, "y", 2), "hazard_k")
        m.paint_top(rect(m, -48, 44, *sym(s, 6, 7)) & (np.mod(np.floor(x), 4) < 2), "white2")
    # --- landing pads ----------------------------------------------------
    for s in (1, -1):
        C.pad(m, -30, 15 * s, 9)
    # --- command tower aft -------------------------------------------------
    H.armour(m, -54, -40, -10, 10, 7, 16)
    H.panel(m, -53, -48, -8, 8, "orange", seam=[-50.5])
    C.bridge(m, -50, -40, -6, 6, 16, 20, glass_len=3, seed=11)
    H.mast(m, -47.5, 3.5, 20, 5, bars=((2, 2),), mat="white2")
    K.dish(m, -47.5, -3.5, 20, r=1.8)
    H.hull_walls(m, -54, -40, 16, seams=3, lit=12, seed=12)
    # --- ore intake at the bow, conveyor, refinery ---------------------------
    blk(m, 46, 56, -9, 9, 0, 9, "gunmetal")
    blk(m, 50, 56, -7, 7, 1, 8, "dark")
    K.cut_above(m, rect(m, 50, 56, -7, 7), 3)
    x, y = m.xy()
    m.paint_top(rect(m, 50, 56, -7, 7), "dark")
    m.paint_top(rect(m, 53, 56, -6, 6) & H.grid_mod(m, "y", 3), "ember")
    m.paint_top(rect(m, 46, 50, -9, 9), "orange")
    K.chevrons(m, 46.5, -8.5, 49.5, 8.5, period=1, a="hazard", b="hazard_k")
    conv = rect(m, -4, 46, -2.5, 2.5)
    K.raise_top(m, conv, "gunmetal")
    m.paint_top(conv & (np.abs(y) < 1.5), "ore_grey")
    m.paint_top(conv & (np.abs(y) < 1.5) & H.grid_mod(m, "x", 3), "dark")
    m.paint_top(conv & (np.abs(y) > 1.5) & H.grid_mod(m, "x", 2), "steel2")
    C.refinery(m, -18, -2, -8, 8, 7, 13)
    for (sx_, sy_) in ((-15, 5.5), (-15, -5.5)):
        C.stack(m, sx_, sy_, 13, 5, 1.6, glow="furnace", dim="ember")
    # --- drill turrets -------------------------------------------------------
    for s in (1, -1):
        t = C.drill_turret(m, 34, 19 * s, 7, r=5, head=4.0, length=6)
        m.anchor("muzzle", t, 19 * s)
    for s in (1, -1):
        t = C.drill_turret(m, 8, 21 * s, 7, r=4.2, head=3.4, length=5)
        m.anchor("muzzle", t, 21 * s)
    # --- cranes ---------------------------------------------------------------
    C.crane(m, (-12, 24), (14, 9), 16, 9)
    C.crane(m, (-12, -24), (-34, -8), 17, 10)
    # deck clutter: crates, bollards, lamps
    for i, (cx, cy) in enumerate(((20, 10), (20, -11), (-8, 14), (24, -2.5 + 9))):
        C.container(m, cx - 4, cx + 4, cy - 2.5, cy + 2.5, 7, 11, body="orange" if i % 2 == 0 else "white", seed=i)
    for xx in range(-46, 46, 10):
        for s in (1, -1):
            K.stack(m, xx + 0.5, 27.5 * s, "lamp_amber" if xx % 20 else "steel")
    # --- engines --------------------------------------------------------------
    H.armour(m, -58, -52, -28, 28, 0, 9, mat="gunmetal", trim="steel2", under=None)
    C.bells(m, -60, [(6, 4.5, 3.2), (-6, 4.5, 3.2), (17, 4.5, 3.2), (-17, 4.5, 3.2),
                     (26, 4.5, 2.8), (-26, 4.5, 2.8)], length=4)
    m.anchor("tractor", 10, 0)
    nav_lamps(m, 44.5, 27.5, -55.5, 0)
    cargo_points(m, [(-6, 34.5), (-6, -34.5), (22, 34.5), (22, -34.5), (-34, 34.5), (-34, -34.5)])
    return m


# --------------------------------------------------------------- monarch


def monarch():
    m = V.Model(130, 64, 34)
    # Heights: keel 4, hull 16, dorsal 18, flight decks 4..10, island 24 /
    # bridge 28, masts 31.
    m.polygon([(-58, -12), (48, -12), (60, -6), (60, 6), (48, 12), (-58, 12)], 0, 3.9, "gunmetal")
    m.polygon([(-56, -11), (44, -11), (58, -4), (58, 4), (44, 11), (-56, 11)], 1, 15.9, "white")
    m.polygon([(-50, -8), (30, -8), (42, -4), (42, 4), (30, 8), (-50, 8)], 16, 17.9, "white")
    top_seams(m, [-43.5, -31.5, 21.5, 33.5], 18, ymin=2)
    top_seams(m, [48.5, 52.5], 16, ymin=2)
    x, y = m.xy()
    for s in (1, -1):
        H.panel(m, -46, -34, *sym(s, 3, 7), "orange", seam=[-40.5])
        H.panel(m, 22, 30, *sym(s, 3, 7), "orange")
        m.paint_top((m.heights() == 16) & (np.abs(y) > 8.5) & (np.abs(y) < 10.5) & (x > -50) & (x < 44) & H.grid_mod(m, "x", 3), "window_dim")
    C.hull_skin(m, -56, 59, 16, lit_rows=(12, 9), seams=6, seed=51, stripe=5)
    # --- flight decks both sides --------------------------------------------
    for s in (1, -1):
        C.flight_deck(m, -46, 42, *sym(s, 14, 30), 4, 10, s, bays=3)
        for px in (-36, -8, 20):
            blk(m, px, px + 5, *sym(s, 11, 14), 3, 9, "gunmetal")
            K.paint(m, px + 2.5, 12.5 * s, "orange")
        x, y = m.xy()
        # angled bow on the deck
        K.cut_above(m, (s * y > 13) & (x > 34) & (x - 34 > (s * y - 14) * 0.6), 0)
        H.walls(m, -46, 42, lambda xx, z: ("dark" if int(np.floor(xx)) % 10 in (2, 3, 4, 5, 6) and z in (6, 7, 8) else
                                         ("window_dim" if z == 8 and int(np.floor(xx)) % 10 == 7 else None)),
                only=("deck",), sides=(s,))
    # --- command island --------------------------------------------------------
    H.armour(m, -10, 14, -8, 8, 18, 24)
    H.panel(m, -8, 0, -6, 6, "orange", seam=[-4.5])
    C.bridge(m, -2, 16, -7, 7, 24, 28, glass_len=5, seed=13)
    H.hull_walls(m, -10, 14, 24, seams=3, lit=21, seed=14, band=False)
    H.mast(m, 2.5, 4.0, 28, 4, bars=((2, 2),), mat="white2")
    H.mast(m, 0.5, -4.0, 28, 3, bars=((1, 1),), mat="steel", lamp="lamp_red")
    K.dish(m, 6.5, 0, 28, r=2.2)
    # --- weapons and prow mining emitters --------------------------------------
    t = C.turret(m, 34, 0, 18, r=3.6, barrel=7)
    t = C.turret(m, -38, 0, 18, r=3.6, barrel=6)
    for s in (1, -1):
        t = C.emitter(m, 54, 4.5 * s, 6, r=2.6, length=8)
        m.anchor("muzzle", t, 4.5 * s)
    # --- engines --------------------------------------------------------------
    H.armour(m, -61, -54, -13, 13, 0, 17, mat="white")
    for s in (1, -1):
        H.panel(m, -60, -55, *sym(s, 7, 12), "orange")
    C.bells(m, -65, [(5.5, 5, 3.6), (-5.5, 5, 3.6), (5.5, 12.5, 3.4, 1), (-5.5, 12.5, 3.4, 1)], length=6)
    for s in (1, -1):
        blk(m, -50, -45, *sym(s, 17, 27), 2, 10, "gunmetal")
        C.bells(m, -52, [(22 * s, 6, 3.0)], length=4)
    H.hull_walls(m, -61, -54, 17, seams=3)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -42.5, 29.0, -57.5, 0)
    cargo_points(m, [(-4, 35), (-4, -35), (24, 35), (24, -35), (-32, 35), (-32, -35)])
    return m


# --------------------------------------------------------------- eclipse


def eclipse():
    m = V.Model(94, 48, 24)
    # Heights: keel 3, hull 9, dorsal 11, phase spine 13, vanes 2..6,
    # canopy 12, masts 18.
    m.polygon([(-40, -5), (30, -4), (40, -1.5), (40, 1.5), (30, 4), (-40, 5)], 0, 2.9, "gunmetal2")
    m.polygon([(-42, -7), (16, -6), (36, -2.5), (42, -1), (42, 1), (36, 2.5), (16, 6), (-42, 7)], 1, 8.9, "white")
    m.polygon([(-38, -4), (10, -3.5), (28, -1.5), (28, 1.5), (10, 3.5), (-38, 4)], 9, 10.9, "white")
    x, y = m.xy()
    hull9 = m.heights() == 9
    acc = hull9 & (np.abs(y) > 3.6) & (np.mod(np.floor((x + 42) / 7), 2) == 0) & ~H.grid_mod(m, "x", 7)
    m.paint_top(acc, "gunmetal2")                                                 # dark armour accents
    m.paint_top(acc & (np.abs(y) > 5.2) & H.grid_mod(m, "x", 2), "dark")
    m.paint_top(hull9 & (x > 28) & (np.abs(y) < 1), "dark")
    d11 = m.heights() == 11
    m.paint_top(d11 & (np.abs(np.abs(y) - 3) < 0.6), "gunmetal2")
    K.seam_x(m, [-31.5, -24.5, 15.5, 22.5], d11, "dark")
    C.hull_skin(m, -42, 43, 9, lit_rows=(6,), seams=7, seed=61)
    H.walls(m, -42, 43, lambda xx, z: "gunmetal2" if z == 3 else ("tractor_dim" if z == 7 and int(np.floor(xx)) % 7 == 0 else None),
            only=("white", "white2"))
    # --- phase spine: banded conduit with cyan rings -------------------------
    m.cylinder((-30, 0, 11.5), 1.6, 38.0, "x", "gunmetal")
    for xb in range(-28, 8, 4):
        m.cylinder((xb, 0, 11.5), 2.1, 1.0, "x", "tractor_dim")
        K.paint(m, xb + 0.5, 0, "tractor")
    m.cylinder((8, 0, 11.5), 2.6, 2.0, "x", "dark")
    # --- cyan phase vanes ------------------------------------------------------
    for s in (1, -1):
        C.vane(m, s, [(22, 4), (28, 3.5), (20, 11), (16, 11)], 3, 6)
        C.vane(m, s, [(-4, 5), (4, 5), (-12, 22), (-18, 22)], 2, 6)
        C.vane(m, s, [(-32, 5.5), (-26, 5.5), (-36, 17), (-40, 17)], 2, 6)
        # root collars
        H.armour(m, -6, 6, *sym(s, 4, 7), 3, 8, mat="gunmetal", trim="steel2", under=None)
        H.armour(m, -34, -24, *sym(s, 4.5, 7.5), 3, 8, mat="gunmetal", trim="steel2", under=None)
    # --- canopy and sensor prow ------------------------------------------------
    scr = rect(m, 14, 22, -2, 2)
    K.raise_top(m, scr, "glass")
    x, y = m.xy()
    m.paint_top(scr & (np.abs(y) < 0.6), "dark")
    K.paint(m, 21.5, 0.5, "engine_dim")
    H.mast(m, -18.5, 0, 13, 5, bars=((2, 2), (4, 1)), mat="steel", lamp="tractor")
    K.dish(m, 12.0, 0, 13, r=1.6, mat="white")
    t = C.emitter(m, 38, 0, 4.5, r=1.8, length=8)
    m.anchor("muzzle", t, 0)
    # --- engines ----------------------------------------------------------------
    H.armour(m, -44, -37, -9, 9, 0, 11, mat="gunmetal2", trim="dark", under=None)
    for s in (1, -1):
        m.paint_top(rect(m, -43, -38, *sym(s, 6, 8)), "tractor_dim")
    C.bells(m, -47, [(4.5, 4, 3.0), (-4.5, 4, 3.0), (0, 9, 2.6, 1)], length=4)
    m.anchor("tractor", -4, 0)
    nav_lamps(m, -15.0, 21.0, -40.5, 0)
    cargo_points(m, [(-16, 10.5), (-16, -10.5), (10, 10.5), (10, -10.5), (32, 7.5), (32, -7.5)])
    return m


# --------------------------------------------------------------- paragon


def paragon():
    m = V.Model(130, 60, 34)
    # Heights: keel 4, L1 10, L2 15, L3 19, island 23, bridge 26, masts 32.
    L1 = [(-54, -17), (24, -15), (54, -5), (54, 5), (24, 15), (-54, 17)]
    L2 = [(-50, -13), (18, -11), (44, -4), (44, 4), (18, 11), (-50, 13)]
    L3 = [(-44, -8), (10, -7), (28, -3), (28, 3), (10, 7), (-44, 8)]
    m.polygon([(-56, -18), (26, -16), (57, -6), (57, 6), (26, 16), (-56, 18)], 0, 3.9, "gunmetal")
    m.polygon(L1, 1, 9.9, "white")
    m.polygon(L2, 10, 14.9, "white")
    m.polygon(L3, 15, 18.9, "white")
    x, y = m.xy()
    h = m.heights()
    for pts, ht in ((L1, 10), (L2, 15), (L3, 19)):
        msk = C.poly2d(m, pts)
        rim = H.ring(msk) & (h == ht)
        m.paint_top(rim, "brass")
        m.paint_top(rim & H.grid_mod(m, "x", 6), "orange")
    m.paint_top((h == 10) & (np.abs(y) > 11) & H.grid_mod(m, "x", 8), "white2")
    m.paint_top((h == 15) & (np.abs(y) > 8) & H.grid_mod(m, "x", 6), "white2")
    m.paint_top((h == 19) & (np.abs(y) < 0.6), "brass")
    for s in (1, -1):
        H.panel(m, -40, -22, *sym(s, 9, 12), "orange", seam=[-31.5])
        H.panel(m, 20, 34, *sym(s, 5, 8), "orange", seam=[27.5])
        H.windows(m, -44, 16, 12.5 * s, seed=71 + s, step=2)
        H.windows(m, -40, 8, 7.5 * s, seed=73 + s, step=3)
    C.hull_skin(m, -56, 58, 10, lit_rows=(7,), seams=6, seed=71, stripe=4)
    H.walls(m, -56, 58, lambda xx, z: "brass" if z == 8 and int(np.floor(xx)) % 2 == 0 else None, only=("white",))
    # --- aft wings with turrets ------------------------------------------------
    for s in (1, -1):
        wing = C.poly2d(m, C.mir([(-50, 16), (-18, 14.5), (-28, 27), (-50, 28)], s))
        C.layers(m, wing, 2, 4, "gunmetal")
        C.layers(m, wing, 4, 8, "white")
        m.paint_top(H.ring(wing), "brass")
        m.paint_top(wing & (np.abs(y) > 18) & (np.abs(y) < 22) & (x < -32), "orange")
        H.walls(m, -52, -18, lambda xx, z: "orange" if z == 5 else ("gunmetal" if z == 2 else None),
                only=("white",), sides=(s,))
        C.turret(m, -38, 23 * s, 8, r=3.2, barrel=6)
        C.turret(m, 30, 5.5 * s, 15, r=2.8, barrel=6)
        C.turret(m, -20, 9.5 * s, 15, r=2.8, barrel=5)
    # --- big bridge: tiered island with a wide glass band ----------------------
    H.armour(m, -12, 12, -9, 9, 19, 23)
    H.panel(m, -10, -2, -7, 7, "orange", seam=[-6.5])
    C.bridge(m, -4, 16, -8, 8, 23, 27, glass_len=6, seed=17)
    m.paint_top(H.ring(rect(m, -4, 16, -8, 8)) & (m.heights() == 27), "brass")
    H.hull_walls(m, -12, 12, 23, seams=3, lit=21, seed=18, band=False)
    H.mast(m, 0.5, 4.5, 27, 5, bars=((2, 2), (4, 1)), mat="white2")
    H.mast(m, 0.5, -4.5, 27, 4, bars=((2, 1),), mat="steel", lamp="lamp_white")
    K.dish(m, 5.5, 0, 27, r=2.2)
    # --- mining arrays: central beam emitter + two drills ------------------------
    blk(m, 50, 56, -5, 5, 0, 10, "gunmetal")
    t = C.emitter(m, 52, 0, 6, r=3.0, length=10)
    m.anchor("muzzle", t, 0)
    for s in (1, -1):
        blk(m, 38, 44, *sym(s, 7, 13), 0, 8, "gunmetal")
        H.panel(m, 38, 42, *sym(s, 8, 12), "orange")
        t = H.drill_head(m, 43, 10 * s, 4, 3.4, length=5)
        m.anchor("muzzle", t, 10 * s)
    # --- engines -------------------------------------------------------------------
    H.armour(m, -60, -52, -18, 18, 0, 19, mat="white")
    for s in (1, -1):
        H.panel(m, -59, -53, *sym(s, 10, 17), "orange")
    m.paint_top(H.ring(rect(m, -60, -52, -18, 18)), "brass")
    C.bells(m, -65, [(6.5, 5, 3.8), (-6.5, 5, 3.8), (15.5, 5, 3.2), (-15.5, 5, 3.2), (0, 13, 3.6, 1)], length=6)
    H.hull_walls(m, -60, -52, 19, seams=3)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -46.5, 26.5, -55.5, 0)
    cargo_points(m, [(-4, 21), (-4, -21), (20, 19.5), (20, -19.5), (-38, 32.5), (-38, -32.5)])
    return m


# ----------------------------------------------------------- worldbreaker


def worldbreaker():
    m = V.Model(168, 76, 40)
    # Heights: keel 5, hull 18, L2 22, sponsons 14, reactors 32, bridge 28,
    # masts 36. Cutter head centred z 20, r 17.
    m.polygon([(-76, -24), (40, -24), (48, -20), (48, 20), (40, 24), (-76, 24)], 0, 4.9, "gunmetal")
    m.polygon([(-74, -23), (40, -23), (46, -19), (46, 19), (40, 23), (-74, 23)], 1, 17.9, "white")
    m.polygon([(-66, -15), (30, -15), (36, -10), (36, 10), (30, 15), (-66, 15)], 18, 21.9, "white")
    top_seams(m, [-59.5, -51.5, 16.5, 24.5, 32.5], 22, ymin=2)
    top_seams(m, [-47.5, -23.5, 0.5, 24.5], 18, ymin=16)
    x, y = m.xy()
    for s in (1, -1):
        H.panel(m, -60, -50, *sym(s, 17, 22), "orange", seam=[-55.5])
        H.panel(m, 4, 30, *sym(s, 17, 22), "orange", seam=[12.5, 21.5])
        H.windows(m, -64, 30, 16.0 * s, seed=81 + s, step=3)
    C.hull_skin(m, -74, 47, 18, lit_rows=(14, 10), seams=6, seed=81, stripe=6)
    # --- side sponsons / breaker arms ------------------------------------------
    for s in (1, -1):
        H.armour(m, -60, 22, *sym(s, 22, 31), 1, 14)
        H.radiator(m, -50, -30, *sym(s, 24, 30), 13, 15, axis="x")
        H.radiator(m, -26, -6, *sym(s, 24, 30), 13, 15, axis="x")
        H.panel(m, -2, 18, *sym(s, 24, 30), "orange", seam=[8.5])
        H.hazard_edge(m, 18, 22, *sym(s, 22, 31))
        blk(m, 22, 52, *sym(s, 25, 33), 2, 12, "gunmetal")
        m.paint_top(rect(m, 22, 52, *sym(s, 25, 33)) & H.grid_mod(m, "x", 3), "steel2")
        H.panel(m, 26, 46, *sym(s, 27, 31), "orange", seam=[36.5])
        H.walls(m, -60, 22, lambda xx, z: "orange" if z in (6, 7) else ("white2" if int(np.floor(xx)) % 6 == 0 else
                                         ("window_dim" if z == 10 and int(np.floor(xx)) % 3 == 0 else None)),
                only=("white",), sides=(s,))
    # --- reactor stacks -------------------------------------------------------------
    H.armour(m, -50, -16, -12, 12, 22, 25, mat="gunmetal", trim="steel2", under=None)
    for sx_ in (-42, -24):
        for s in (1, -1):
            C.stack(m, sx_, 7 * s, 25, 8, 3.6)
    m.paint_top(rect(m, -48, -18, -1.5, 1.5), "tractor_dim")
    # --- refinery and bridge --------------------------------------------------------
    C.refinery(m, -12, 12, -11, 11, 22, 26)
    for s in (1, -1):
        C.stack(m, 8, 8.5 * s, 26, 4, 1.6, glow="furnace", dim="ember")
    C.bridge(m, 14, 32, -8, 8, 22, 28, glass_len=5, seed=19)
    H.mast(m, 17.5, 4.5, 28, 7, bars=((2, 2), (5, 1)), mat="white2")
    K.dish(m, 17.5, -4.5, 28, r=2.2)
    # --- breaker head: yoke, giant tilted rotary cutter, side cutters ------------
    H.armour(m, 44, 54, -27, 27, 0, 18, mat="gunmetal", trim="steel2", under=None)
    for s in (1, -1):
        H.panel(m, 45, 52, *sym(s, 18, 25), "orange")
        H.armour(m, 46, 58, *sym(s, 9, 15), 0, 15, mat="white", under=None)        # wheel forks
        H.panel(m, 47, 53, *sym(s, 10, 14), "orange", seam=[50.5])
        H.walls(m, 46, 58, lambda xx, z: "orange" if z in (6, 7) else ("hazard_k" if z == 11 else None),
                only=("white",), sides=(s,))
    K.chevrons(m, 45, -8, 53, 8, period=1, a="orange", b="orange2")
    C.wheel_cutter(m, 58, 0, 14, 24.0, teeth=28, hub=5)
    m.anchor("muzzle", 58 + 25, 0)
    for s in (1, -1):
        blk(m, 40, 50, *sym(s, 24, 36), 0, 8, "gunmetal")
        C.wheel_cutter(m, 49, 30 * s, 8, 7.0, teeth=12, hub=2.5)
        m.anchor("muzzle", 49 + 8, 30 * s)
    # --- engines ----------------------------------------------------------------------
    H.armour(m, -79, -70, -30, 30, 0, 26, mat="white")
    for s in (1, -1):
        H.panel(m, -78, -71, *sym(s, 18, 28), "orange", seam=[-74.5])
        H.hazard_edge(m, -79, -77, *sym(s, 3, 15))
    C.bells(m, -84, [(8, 6.5, 5.0), (-8, 6.5, 5.0), (22, 6.5, 5.0), (-22, 6.5, 5.0),
                     (15, 17.5, 4.8, 1), (-15, 17.5, 4.8, 1), (0, 17.5, 4.6, 1)], length=7)
    H.hull_walls(m, -79, -70, 26, seams=3, lit=21, seed=82)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -58.5, 30.0, -76.5, 0)
    cargo_points(m, [(-28, 36), (-28, -36), (2, 36), (2, -36), (-50, 36), (-50, -36)])
    return m


MODELS = {
    "vx_ship_dreadminer": dreadminer,
    "vx_ship_wraith": wraith,
    "vx_ship_leviathan": leviathan,
    "vx_ship_bastion": bastion,
    "vx_ship_monarch": monarch,
    "vx_ship_eclipse": eclipse,
    "vx_ship_paragon": paragon,
    "vx_ship_worldbreaker": worldbreaker,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-22s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
