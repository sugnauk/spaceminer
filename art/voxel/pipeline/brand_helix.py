"""Helix Dynamics ships (v0.24 brand rework, see BRANDS.md): Sparrow (small
scout), Seeker (M long-range scanner), Nomad (M explorer), Lifeline (M
medical / rescue) and Eclipse (Helix x Umbra M stealth explorer). Run from
the repo root:

    python3 art/voxel/pipeline/brand_helix.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Ships face +x, port is
+y (red lamp), starboard -y (green), white lamp at the tail.

Visual language: sleek lofted hulls in gloss `helix_white` with
`helix_white2` seams, `helix_cyan` trim and `helix_glow` accents, big glass
canopies, sensor fins and dishes, slim nacelles with blue `engine` bells.
`orange` / `orange2` (the player's repaint slot) only on small accents.

Anchors (game px, sprite-local): muzzle (hardpoint tips), engine (one per
bell, rear face), lights (port red, starboard green, white tail), tractor
(belly), cargo x6, seat (pilot seat, in the cockpit), door (boarding hatch).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t13 as T  # noqa: E402
import brand_helix_kit as X  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t13 import sym, nav_lamps, cargo_points  # noqa: E402

M_PER_VOX = {
    "vx_ship_sparrow": 0.18,
    "vx_ship_seeker": 0.27,
    "vx_ship_nomad": 0.27,
    "vx_ship_lifeline": 0.27,
    "vx_ship_eclipse": 0.27,
}


# ------------------------------------------------------------- sparrow


def sparrow():
    """Small fast scout, 66 long at 0.18 m/vox (pilot = 10 voxels): a
    teardrop fuselage with a big bubble canopy, short crescent wings ending
    in slim wingtip nacelles, a raked dorsal fin and a sensor nose."""
    m = V.Model(66, 46, 22)
    # fuselage (x, half width, bottom, mid, top)
    X.body(m, [(-29, 4.0, 5.0, 8.5, 11.0), (-24, 6.0, 3.5, 8.5, 13.0), (-12, 8.5, 2.0, 8.0, 14.0),
               (2, 9.0, 2.0, 8.0, 13.5), (14, 7.0, 3.0, 7.5, 12.0), (24, 4.2, 4.5, 7.5, 10.0),
               (30, 2.2, 6.0, 7.5, 8.8), (32, 1.0, 7.0, 7.5, 8.0)], "helix_white", p=2.3)
    # belly keel in grey
    X.body(m, [(-26, 3.0, 1.0, 4.0, 5.0), (0, 5.0, 0.0, 3.5, 5.0), (20, 2.5, 2.0, 4.5, 6.0)], "helix_white2", p=2.0)
    # --- crescent wings with wingtip nacelles -----------------------------
    for s in (1, -1):
        out = X.bezier((7, 7.0), (0, 13.5), (-9, 18.5), 12)
        back = X.bezier((-25, 18.5), (-22, 12), (-17, 7.0), 8)
        X.wing(m, s, out + back, 5, 7, lead="helix_white2")
        x, y = m.xy()
        ay = y * s
        w = (ay > 8) & (ay < 16.2) & (m.heights() >= 7) & (m.heights() <= 8) & (x < -2) & (x > -24)
        # cyan leading-edge band and dark gap on the trailing edge
        oxs = np.array([q[0] for q in out])[::-1]
        oys = np.array([q[1] for q in out])[::-1]
        X.stripe(m, -12, 4, lambda xx: s * (float(np.interp(xx, oxs, oys)) - 1.2), "helix_cyan", width=1.2,
                 mask=w)
        m.paint_top(w & (x < -20.5) & (ay > 9) & (ay < 15) & H.grid_mod(m, "y", 2), "gunmetal2")
        m.paint_top(w & (np.abs(x + 14.5) < 0.6) & (ay > 9), "helix_white2")
        m.paint_top(w & (np.abs(ay - 12.0) < 0.6) & (x < -4) & (x > -20) & H.grid_mod(m, "x", 3), "helix_white2")
        # repaint accent: a slim orange flash on each wing
        m.paint_top(w & (x > -20) & (x < -14) & (np.abs(ay - 14.5) < 0.6), "orange")
        m.paint_top(w & (x > -20) & (x < -14) & (np.abs(ay - 14.5) < 0.6) & H.grid_mod(m, "x", 3), "orange2")
        X.nacelle(m, -27, -5, 19.0 * s, 7, 2.8, bands=(0.28, 0.5))
        X.fin(m, [(-27, 9), (-19, 9), (-23, 13.5), (-27, 13.5)], 19.0 * s, thick=1.0, cant=0.3 * s,
              z_root=9, tip="helix_glow")
        # twin pulse emitters slung under the nacelle noses
        X.laser(m, -8, 0, 19.0 * s, 4.5, r=0.7)
        # wing root fillet (low)
        X.body(m, [(-18, 0.1, 6, 7.0, 7.5), (-12, 1.5, 5, 7.0, 8.5), (-2, 1.2, 5, 7.0, 8.5), (2, 0.1, 6, 7.0, 7.5)],
               "helix_white", yc=8.5 * s, p=2.0)
    m.anchor("muzzle", 0, 19.0)
    m.anchor("muzzle", 0, -19.0)
    # --- bubble canopy (2.7 m wide, pilot 10 vox) ---------------------------
    X.canopy(m, 6.0, 0, 12, 10.5, 7.0, 6.5, ribs=(-3.5,), seed=3)
    m.anchor("seat", 4.0, 0)
    # canopy fairing behind (headrest hump) with cyan spine stripes
    X.body(m, [(-14, 0.5, 11, 12, 13), (-8, 4.0, 11, 12, 15.5), (-3, 5.0, 11, 12, 16.5), (0, 5.0, 11, 12, 16)],
           "helix_white", p=2.2)
    # --- dorsal fin -----------------------------------------------------------
    X.fin(m, [(-28, 12), (-14, 13), (-20, 19.5), (-27, 20)], 0, thick=2.0, tip="lamp_white")
    # --- top detailing ------------------------------------------------------
    x, y = m.xy()
    hull = X.white_top(m)
    for s in (1, -1):
        X.stripe(m, -27, -2, lambda xx, s=s: s * (3.0 + (xx + 27) * 0.08), "helix_cyan", width=1.0, mask=hull)
        # flank intakes behind the canopy: dark slots in a grey lip
        lip = rect(m, -10, -3, *sym(s, 6, 9)) & hull
        m.paint_top(lip, "helix_white2")
        m.paint_top(lip & (np.abs(y * s - 7.5) < 1.0) & (x < -4), "dark")
        X.blister(m, 18, 3.0 * s, 1.2)
    X.top_seams(m, [-20.5, -9.5, 18.5, 24.5])
    K.vent(m, -24, -1.5, -17, 1.5, slat="helix_white2", gap="dark", axis="x")
    # sensor nose: cyan ring, glowing eye, probe
    m.cylinder((26, 0, 7.5), 2.6, 1.0, "x", "helix_cyan")
    m.cylinder((31, 0, 7.5), 0.6, 2.5, "x", "steel")
    K.v(m, 32.5, 0, 7, "helix_glow")
    K.paint(m, 28.5, 0, "helix_glow")
    # --- engines -------------------------------------------------------------
    H.bell(m, -33, 0, 8.5, 3.6, length=4, housing="helix_white2")
    m.anchor("engine", -33, 0)
    X.skin(m, -30, 31, stripe_z=8, seams=5, lit=None, low=4, seed=2)
    X.hatch(m, -12, -5, 1, 9, 4, 9)
    m.anchor("door", -8.5, 9.5)
    m.anchor("tractor", -2, 0)
    nav_lamps(m, -11.5, 21.5, -26.5, 0, zt=20)
    cargo_points(m, [(-4, 23), (-4, -23), (-18, 23), (-18, -23), (14, 13), (14, -13)])
    return m


# -------------------------------------------------------------- seeker


def seeker():
    """M long-range scanner, 96 long at 0.27 m/vox (pilot = 7 voxels): a
    needle fuselage on a long ringed sensor boom, one big dorsal dish and
    two outward-tilted wingtip dishes, narrow straight wings with sensor
    fins, a canted V-tail and twin slim nacelles."""
    m = V.Model(96, 58, 30)
    X.body(m, [(-44, 4.0, 4.5, 8.0, 10.5), (-38, 6.5, 3.0, 8.0, 12.0), (-20, 7.5, 2.0, 7.5, 12.5),
               (0, 7.0, 2.0, 7.5, 12.0), (18, 6.0, 2.5, 7.5, 11.5), (30, 4.0, 4.0, 7.5, 10.0),
               (36, 2.2, 5.5, 7.5, 9.0), (38, 1.6, 6.0, 7.5, 8.8)], "helix_white", p=2.4)
    X.body(m, [(-40, 3.0, 1.0, 3.5, 4.5), (-10, 5.0, 0.0, 3.0, 4.0), (24, 3.0, 2.0, 4.0, 5.0)], "helix_white2", p=2.0)
    # --- ringed sensor boom and nose array -------------------------------
    m.cylinder((36, 0, 7.5), 1.2, 9.0, "x", "steel")
    for k, bx in enumerate(range(37, 45, 2)):
        m.cylinder((bx, 0, 7.5), 1.9, 1.0, "x", "helix_cyan" if k % 2 else "helix_white2")
    X.dish(m, (45.0, 0, 7.5), 3.2, n=(1, 0, 0.35), depth=1.0, feed="steel", ribs=3)
    for s in (1, -1):
        K.v(m, 40.5, 2.5 * s, 7, "helix_white2")
        K.v(m, 40.5, 3.5 * s, 7, "helix_glow")
    # --- straight wings with tip sensor pods, dishes and fins --------------
    for s in (1, -1):
        X.wing(m, s, [(-3, 6.5)] + X.bezier((-9, 18), (-11, 21.5), (-15, 21.5), 4) + [(-19, 21.5), (-23, 6.5)], 5, 7)
        x, y = m.xy()
        ay = y * s
        w = (ay > 7.5) & (ay < 20) & (m.heights() >= 7) & (m.heights() <= 8)
        # scanner strip panels on the wing
        pan = w & (x < -10) & (x > -18) & (ay > 9) & (ay < 18)
        m.paint_top(pan, "glass")
        m.paint_top(pan & (H.grid_mod(m, "y", 3) | H.grid_mod(m, "x", 4)), "helix_white2")
        X.stripe(m, -12, -5, lambda xx: s * 14.0, "helix_cyan", width=1.0, mask=w)
        m.paint_top(w & (x > -8.5) & (x < -6.5 - (ay - 6.5) * 0.27) & (ay > 8), "helix_cyan")
        # tip pod
        X.nacelle(m, -24, -4, 22.0 * s, 6.5, 2.2, bell=False, intake="helix_cyan", bands=(0.2, 0.75))
        X.dish(m, (-13.0, 22.0 * s, 13.0), 5.2, n=(0, 0.5 * s, 1), depth=1.6, pylon_to=8)
        X.fin(m, [(-24, 6), (-17, 6), (-21, 1), (-24, 1)], 22.0 * s, thick=1.0, tip="helix_glow", edge="helix_cyan")
        # canted V-tail fin
        X.fin(m, [(-44, 10), (-32, 10), (-37, 20), (-43, 21)], 4.5 * s, thick=1.0, cant=0.55 * s,
              z_root=10, tip="lamp_white" if s > 0 else None)
        # slim engine nacelles hugging the rear fuselage
        X.nacelle(m, -44, -22, 8.5 * s, 6.0, 2.6, bands=(0.3, 0.6))
        # chin pulse emitters
        X.laser(m, 22, 32, 4.0 * s, 3.5, r=0.7)
        m.anchor("muzzle", 32, 4.0 * s)
    # --- canopy (2.7 m wide at 7 voxels a pilot) ------------------------
    X.canopy(m, 22.0, 0, 11, 8.0, 5.2, 4.5, ribs=(-3.0,), seed=11)
    m.anchor("seat", 20.5, 0)
    X.body(m, [(4, 0.5, 11, 12, 12.5), (9, 3.6, 11, 12, 15.0), (15, 4.2, 11, 12, 15.5), (17, 4.0, 11, 12, 15)],
           "helix_white", p=2.2)
    # --- big dorsal dish on a pylon --------------------------------------
    X.body(m, [(-20, 0.5, 10, 11, 12), (-14, 5.0, 10, 11, 14.5), (-2, 5.0, 10, 11, 14.5), (4, 0.5, 10, 11, 12)],
           "helix_white", p=2.6)
    X.dish(m, (-8.0, 0, 18.0), 11.5, n=(0.3, 0, 1), depth=3.2, pylon_to=13, ribs=6)
    # --- top detailing -------------------------------------------------------
    x, y = m.xy()
    hull = X.white_top(m)
    for s in (1, -1):
        X.stripe(m, -42, 4, lambda xx, s=s: s * (2.5 + (xx + 42) * 0.035), "helix_cyan", width=1.0, mask=hull)
        X.blister(m, 28, 2.5 * s, 1.0)
        m.paint_top(hull & (np.abs(y * s - 5.5) < 0.6) & (x > -30) & (x < -22) & H.grid_mod(m, "x", 2), "helix_glow")
    X.top_seams(m, [-36.5, -26.5, 6.5, 13.5, 30.5])
    K.vent(m, -34, -1.5, -24, 1.5, slat="helix_white2", gap="dark", axis="x")
    # orange repaint accent: a small nose-band panel
    m.paint_top(hull & (x > 31) & (x < 34), "orange")
    m.paint_top(hull & (x > 31) & (x < 34) & (np.abs(y) < 0.6), "orange2")
    H.bell(m, -47, 0, 8.0, 3.0, length=4, housing="helix_white2")
    m.anchor("engine", -47, 0)
    X.skin(m, -44, 38, stripe_z=8, seams=6, lit=10, lit_step=4, low=4, seed=12)
    X.hatch(m, -6, 1, 1, 7, 3, 8)
    m.anchor("door", -2.5, 7.5)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -5.5, 22.0, -46.5, 0, zt=None)
    cargo_points(m, [(-28, 14), (-28, -14), (2, 13), (2, -13), (-36, 20), (-36, -20)])
    return m


# --------------------------------------------------------------- nomad


def nomad():
    """M explorer, 104 long at 0.27 m/vox: a broad manta lifting body with a
    raised spine, a wraparound panoramic canopy, a dorsal habitat module
    with an observation dome, upturned cyan-edged winglets, twin pylon
    nacelles and landing-pad blisters."""
    m = V.Model(104, 64, 30)
    # manta lifting body (thin lens cross-section, wide curved planform)
    X.body(m, [(-48, 16.0, 5.0, 7.0, 8.5), (-40, 27.0, 4.0, 7.0, 9.5), (-24, 29.0, 3.0, 7.0, 10.0),
               (-4, 27.0, 3.0, 7.0, 10.5), (16, 21.0, 3.5, 7.0, 10.5), (34, 12.5, 4.5, 7.0, 9.5),
               (45, 5.5, 5.5, 7.0, 8.5), (51, 1.2, 6.5, 7.0, 7.5)], "helix_white", p=2.0)
    # trailing edge sweeps forward to the tips (manta / arrow planform)
    x, y = m.xy()
    ay = np.abs(y)
    te = np.where(ay < 8, -60, -45 + (ay - 8) * 0.95)
    m.carve(np.broadcast_to(x < te, (m.sx, m.sy))[:, :, None] & np.ones(m.sz, bool)[None, None, :])
    # raised spine fuselage
    X.body(m, [(-47, 6.0, 5.0, 9.0, 13.0), (-30, 8.5, 4.0, 9.0, 15.5), (0, 9.0, 4.0, 9.0, 16.0),
               (24, 8.0, 4.5, 9.0, 15.0), (36, 5.0, 5.5, 8.5, 12.0), (44, 2.0, 6.5, 8.0, 9.5)], "helix_white", p=2.4)
    X.body(m, [(-40, 6.0, 1.0, 4.0, 5.0), (0, 10.0, 0.0, 3.5, 4.5), (30, 5.0, 2.0, 4.0, 5.0)], "helix_white2", p=2.2)
    x, y = m.xy()
    lens = X.white_top(m) & (m.heights() <= 11)
    # panelled lifting-body skin: offset plates, seams and a few dark gaps
    ix = np.floor((x + 52) / 9)
    iy = np.floor((np.abs(y) - 9.5) / 5.0)
    plate = lens & (np.abs(y) > 9.5) & (np.mod(ix + iy, 3) == 0)
    m.paint_top(plate, "helix_white2")
    m.paint_top(lens & (np.abs(y) > 9.5) & ((np.mod(x + 52, 9) < 0.6) | (np.mod(np.abs(y) - 9.5, 5.0) < 0.6))
                & (np.mod(np.floor(x + np.abs(y)), 3) == 0), "helix_white2")
    m.paint_top(plate & (np.mod(x + 52, 9) > 8.0) & (np.mod(np.floor(np.abs(y)), 2) == 0), "dark")
    # cyan sweep line along the lifting body and a darker leading edge
    for s in (1, -1):
        X.stripe(m, -26, 44, lambda xx, s=s: s * X.pchip([(-26, 25.0), (-4, 24.0), (16, 18.5), (34, 10.5), (44, 4.0)], xx),
                 "helix_cyan", width=1.2, mask=lens)
        X.stripe(m, -38, 20, lambda xx, s=s: s * X.pchip([(-38, 17.0), (-10, 19.5), (20, 15.0)], xx),
                 "helix_white2", width=1.0, mask=lens)
        # landing-pad blisters and gear doors
        for (px, py) in ((-28, 18), (10, 13)):
            X.blister(m, px, py * s, 1.8, mat="helix_white2", glow="lamp_amber")
            m.paint_top(H.ring(rect(m, px - 3, px + 3, *sym(s, py - 3, py + 3))) & lens, "helix_white2")
        # upturned winglets
        X.fin(m, [(-26, 8), (-14, 8), (-19, 15), (-25, 15.5)], 25.5 * s, thick=1.0, cant=0.5 * s, z_root=8,
              tip="helix_glow")
        # pylon nacelles on the trailing edge
        blk(m, -40, -28, *sym(s, 11, 15), 8, 11, "helix_white2")
        X.nacelle(m, -46, -22, 13.0 * s, 12.0, 3.2, bands=(0.25, 0.55))
        # wing-root survey lasers
        t = X.laser(m, 18, 27, 14.0 * s, 6.0, r=0.8)
        m.anchor("muzzle", t, 14.0 * s)
        # small solar strips on the outer wing
        pan = lens & (x > -24) & (x < -8) & (np.abs(y * s - 23) < 2.6)
        m.paint_top(pan, "solar")
        m.paint_top(pan & H.grid_mod(m, "x", 3), "solar_line")
    # --- panoramic canopy -------------------------------------------------
    X.canopy(m, 27.0, 0, 14, 10.0, 6.8, 5.5, ribs=(-4.0, 2.5), seed=21)
    m.anchor("seat", 26.0, 0)
    # --- dorsal habitat module with observation dome ------------------------
    X.body(m, [(-34, 2.0, 14, 16, 17), (-30, 7.0, 14, 16, 21.0), (-6, 7.5, 14, 16, 21.5), (4, 6.0, 14, 16, 20.0),
               (10, 2.0, 14, 16, 17)], "helix_white", p=2.6)
    X.canopy(m, -6.0, 0, 21, 4.5, 4.0, 3.5, ribs=(), glow_cells=0.3, seed=22, shade=False)
    hab = X.white_top(m) & (m.heights() >= 19)
    m.paint_top(hab & (np.abs(np.abs(y) - 5.0) < 0.6), "helix_cyan")
    X.top_seams(m, [-24.5, -16.5, 1.5])
    m.paint_top(hab & (x > -29) & (x < -25) & (np.abs(y) < 3.5), "orange")
    m.paint_top(hab & (x > -29) & (x < -25) & (np.abs(y) < 3.5) & H.grid_mod(m, "y", 3), "orange2")
    K.dish(m, -19.5, 2.5, 21, r=1.8, mat="helix_white2")
    H.mast(m, -19.5, -3.0, 21, 4, lamp="helix_glow", bars=((2, 1),), mat="helix_white2")
    # --- spine detailing -----------------------------------------------------
    spine = X.white_top(m) & (m.heights() >= 13) & (m.heights() <= 16)
    for s in (1, -1):
        X.stripe(m, -46, 18, lambda xx, s=s: s * 7.0, "helix_cyan", width=1.0, mask=spine)
        m.paint_top(spine & (np.abs(y * s - 4.5) < 0.6) & (x > -46) & (x < -36) & H.grid_mod(m, "x", 2), "dark")
    K.vent(m, -45, -2, -37, 2, slat="helix_white2", gap="dark", axis="x")
    X.top_seams(m, [-36.5, 13.5, 37.5])
    m.cylinder((44, 0, 8.0), 2.4, 1.0, "x", "helix_cyan")
    K.v(m, 51.5, 0, 7, "helix_glow")
    H.bell(m, -50, 0, 9.5, 3.4, length=4, housing="helix_white2")
    m.anchor("engine", -50, 0)
    X.skin(m, -47, 44, stripe_z=9, seams=6, lit=12, lit_step=3, low=5, seed=23)
    X.skin(m, -32, 10, stripe_z=None, seams=5, lit=18, lit_step=2, seed=24)
    X.hatch(m, -2, 5, 1, 10, 5, 11)
    m.anchor("door", 1.5, 10.5)
    m.anchor("tractor", -4, 0)
    nav_lamps(m, -15.5, 27.5, -47.5, 0, zt=None)
    cargo_points(m, [(-12, 31), (-12, -31), (-30, 31), (-30, -31), (12, 22), (12, -22)])
    return m


# ------------------------------------------------------------- lifeline


def lifeline():
    """M medical / rescue ship, 104 long at 0.27 m/vox: a catamaran of two
    slim rescue booms carrying a big rounded med bay module between them,
    a forward cockpit pod, the Lifeline cross mark on the module roof,
    red / white / blue rescue light bars, boom-nose searchlights and a
    stretcher ramp at the rear."""
    m = V.Model(104, 58, 30)
    BY = 18.0
    for s in (1, -1):
        # rescue boom
        X.body(m, [(-46, 3.5, 5.0, 9.0, 12.0), (-40, 5.0, 4.0, 9.0, 14.0), (-10, 5.5, 3.5, 9.0, 14.5),
                   (18, 5.2, 3.5, 9.0, 14.0), (32, 3.8, 5.0, 9.0, 12.5), (40, 1.6, 7.0, 9.0, 10.5)],
                  "helix_white", yc=BY * s, p=2.2)
        # connecting wings (front and rear), swept, with cyan edge
        X.wing(m, s, [(10, 6)] + X.bezier((8, 13), (6, 14), (2, 14.5), 3) + [(-2, 14.5), (-6, 6)], 8, 11)
        X.wing(m, s, [(-24, 6), (-26, 14.5), (-36, 14.5), (-38, 6)], 8, 11)
        # boom-nose searchlight cluster and rescue emitter
        for dz, dy in ((10, 0.5), (10, -0.5), (11, 0.5), (11, -0.5)):
            K.v(m, 39.5, BY * s + dy, dz - 1, "lamp_white")
        X.laser(m, 30, 42, BY * s, 6.5, r=0.7)
        m.anchor("muzzle", 42, BY * s)
        # engine bell and a grey tail cone
        H.bell(m, -50, BY * s, 9.0, 3.4, length=4, housing="helix_white2")
        m.anchor("engine", -50, BY * s)
    # --- med bay module ------------------------------------------------------
    X.body(m, [(-42, 6.0, 4.0, 11.0, 15.0), (-38, 10.5, 3.0, 11.0, 20.5), (-4, 11.0, 3.0, 11.0, 21.0),
               (8, 9.5, 3.5, 11.0, 19.5), (14, 6.0, 5.0, 11.0, 16.0)], "helix_white", p=3.0)
    # --- cockpit pod ---------------------------------------------------------
    X.body(m, [(8, 7.0, 4.0, 10.0, 17.0), (26, 7.5, 4.0, 10.0, 16.5), (40, 5.0, 5.5, 9.5, 13.5),
               (48, 2.5, 7.0, 9.5, 11.0), (51, 1.0, 8.5, 9.5, 10.0)], "helix_white", p=2.3)
    X.body(m, [(-40, 7.0, 1.0, 4.0, 5.0), (0, 9.0, 0.0, 3.5, 5.0), (36, 4.0, 3.0, 5.5, 6.0)], "helix_white2", p=2.2)
    X.canopy(m, 33.0, 0, 15, 9.0, 5.6, 4.8, ribs=(-3.5,), seed=31)
    m.anchor("seat", 32.0, 0)
    x, y = m.xy()
    top = X.white_top(m)
    # module roof: Lifeline mark, cyan sill, seams, light bars fore and aft
    roof = top & (m.heights() >= 19) & (x < 8)
    X.med_mark(m, -15.0, 0.0, r=8.6)
    m.paint_top(roof & (np.abs(np.abs(y) - 9.5) < 0.6), "helix_cyan")
    X.top_seams(m, [-33.5, -28.5, -1.5, 3.5])
    # cross-wise light bars on the roof, fore and aft of the mark
    for xb in (4.5, -34.5):
        zt = K.top(m, xb, 0)
        blk(m, xb - 1, xb + 1, -7, 7, zt, zt + 1, "gunmetal2")
        for k, yy in enumerate(np.arange(-6.5, 7, 1.0)):
            mat = ("lamp_red", "lamp_white", "lamp_blue", "lamp_white")[k % 4]
            K.v(m, xb - 0.5, yy, zt + 1, mat)
            K.v(m, xb + 0.5, yy, zt + 1, mat)
    # boom light bars and orange tail accents
    for s in (1, -1):
        X.light_bar(m, -12, 6, BY * s, 14)
        boom = top & (np.abs(y - BY * s) < 5.5)
        X.stripe(m, -44, 34, lambda xx, s=s: s * (BY + 3.2), "helix_cyan", width=1.0, mask=boom)
        X.stripe(m, -44, 34, lambda xx, s=s: s * (BY - 3.2), "helix_cyan", width=1.0, mask=boom)
        m.paint_top(boom & (x > -41) & (x < -39) & (np.abs(y - BY * s) < 2.6), "orange")
        m.paint_top(boom & (x > -39) & (x < -38) & (np.abs(y - BY * s) < 2.6), "orange2")
        K.vent(m, -34, BY * s - 1.5, -26, BY * s + 1.5, slat="helix_white2", gap="dark", axis="x")
        X.blister(m, 22, BY * s, 1.4)
        # wing cyan leading edges and a dark root gap
        w = top & (m.heights() <= 12) & (np.abs(y) > 6) & (np.abs(y) < 13)
        m.paint_top(w & (x > 6) & (x < 11) & (np.abs(y) < 12.5), "helix_cyan")
        m.paint_top(w & (x > -26) & (x < -23), "helix_cyan")
        m.paint_top(w & (np.abs(np.abs(y) - 9.5) < 0.6) & H.grid_mod(m, "x", 2), "dark")
    # cockpit pod detailing
    pod = top & (x > 10) & (np.abs(y) < 8)
    for s in (1, -1):
        X.stripe(m, 12, 44, lambda xx, s=s: s * 4.5, "helix_cyan", width=1.0, mask=pod & (m.heights() >= 15))
    m.cylinder((44, 0, 9.5), 2.4, 1.0, "x", "helix_cyan")
    K.v(m, 51.5, 0, 9, "helix_glow")
    H.mast(m, 14.5, 0, K.top(m, 14.5, 0), 3, lamp="lamp_red", bars=((1, 1),),
           mat="helix_white2")
    # --- side walls: module windows, red cross band, booms ------------------
    def module_wall(xx, z):
        c = int(np.floor(xx))
        if -30 < xx < -22 and 9 <= z <= 15:          # side cross mark
            cx, cz = xx + 26, z - 12
            if (abs(cx) < 1.1 and abs(cz) < 3.1) or (abs(cz) < 1.1 and abs(cx) < 3.1):
                return "red"
            return "helix_white"
        if z == 16 and c % 2 == 0 and -20 < xx < 6:
            return "helix_glow" if c % 6 == 0 else "cyan_dim"
        if z == 7:
            return "red"
        return None
    X.skin(m, -42, 14, stripe_z=18, seams=7, seed=32, extra=module_wall)
    def boom_wall(xx, z):
        if -24 < xx < -14 and 7 <= z <= 13:          # side cross mark on the booms
            cx, cz = xx + 19, z - 10
            if (abs(cx) < 1.1 and abs(cz) < 3.1) or (abs(cz) < 1.1 and abs(cx) < 3.1):
                return "red"
        if z == 6 and -40 < xx < 34:
            return "red"
        return None
    X.skin(m, -46, 50, stripe_z=9, seams=6, lit=12, lit_step=4, low=5, seed=33, extra=boom_wall)
    for s in (1, -1):
        X.hatch(m, 0, 6, s, BY + 5, 5, 12)
    # rear stretcher ramp: cyan frame, grey leaf, amber guide lamps
    def ramp(yy, z):
        if abs(yy) < 6 and 4 <= z <= 15:
            if abs(yy) > 5 or z in (4, 15):
                return "helix_cyan"
            return "helix_white2" if z % 3 else "gunmetal"
        return None
    H.wall_x(m, -7, 7, ramp, only=X.WHITES, front=False)
    K.v(m, -41.5, 6.5, 4, "lamp_amber")
    K.v(m, -41.5, -6.5, 4, "lamp_amber")
    m.anchor("door", -44, 0)
    m.anchor("tractor", -10, 0)
    nav_lamps(m, -31.5, 15.0, -40.5, 0, zt=None)
    cargo_points(m, [(-14, 26), (-14, -26), (-34, 26), (-34, -26), (14, 26), (14, -26)])
    return m


# -------------------------------------------------------------- eclipse


def eclipse():
    """Helix x Umbra M stealth explorer, 118 long at 0.27 m/vox: a Helix
    crescent flying wing (curved leading edge, long white needle fuselage,
    bubble canopy) skinned by Umbra in matte black facets with thin violet
    seams, a sawtooth trailing edge, buried slot exhausts, flush wing
    emitters and black canted sensor fins."""
    m = V.Model(118, 70, 24)
    lead = X.bezier((58, 0.5), (14, 14.0), (-34, 33.5), 24)
    trail = [(-42, 33.5), (-37, 25.5), (-49, 18), (-43, 11.5), (-57, 6), (-57, 0.5)]
    half = lead + trail
    pts = half + [(px, -py) for (px, py) in reversed(half)]
    wingm = X.poly2d(m, pts)
    x, y = m.xy()
    ay = np.broadcast_to(np.abs(y), wingm.shape)
    xx = np.broadcast_to(x, wingm.shape)
    # faceted thickness: flat stepped planes, thin at the tips and edges
    zt = np.floor(10.0 - ay * 0.11 - np.maximum(xx - 30, 0) * 0.06)
    zb = np.floor(3.5 + ay * 0.06)
    z = np.arange(m.sz)[None, None, :]
    m.fill(wingm[:, :, None] & (z >= zb[:, :, None]) & (z <= zt[:, :, None]), "umbra_black")
    # --- white Helix needle fuselage -----------------------------------------
    X.body(m, [(-54, 4.5, 4.0, 8.0, 10.5), (-40, 7.5, 3.0, 8.0, 12.5), (0, 8.5, 3.0, 8.0, 13.5),
               (26, 7.5, 3.5, 8.0, 13.0), (44, 4.5, 4.5, 8.0, 11.0), (54, 2.0, 6.0, 8.0, 9.5),
               (59, 0.8, 7.0, 8.0, 8.5)], "helix_white", p=2.4)
    X.body(m, [(-50, 4.0, 1.5, 4.0, 5.0), (0, 7.0, 1.0, 3.5, 5.0), (40, 3.0, 3.0, 5.0, 6.0)], "umbra_black2", p=2.0)
    X.canopy(m, 30.0, 0, 12, 8.5, 5.0, 4.2, frame="umbra_black2", ribs=(-3.0,), seed=51, glow_cells=0.1)
    m.anchor("seat", 29.0, 0)
    x, y = m.xy()
    h = m.heights()
    blacktop = X.white_top(m, only=("umbra_black",))
    whitetop = X.white_top(m)
    # --- Umbra wing skin: facet bands, violet panels, thin glowing seams ---
    facet = np.mod(np.floor((x + 1.1 * np.abs(y)) / 10.0), 2) == 1
    m.paint_top(blacktop & facet & (np.abs(y) > 9), "umbra_black2")
    m.paint_top(blacktop & (np.abs(np.mod(x + 1.1 * np.abs(y), 20.0) - 0.5) < 0.6) & (np.abs(y) > 9)
                & H.grid_mod(m, "y", 2), "umbra_violet")
    xs = np.array([p[0] for p in lead])[::-1]
    ys = np.array([p[1] for p in lead])[::-1]
    ylead = lambda q: float(np.interp(q, xs, ys))
    for s in (1, -1):
        X.stripe(m, -30, 40, lambda q, s=s: s * (ylead(q) - 2.5), "umbra_seam", width=0.9, mask=blacktop)
        X.stripe(m, -40, -6, lambda q, s=s: s * (ylead(q) - 9.0), "umbra_violet", width=0.9, mask=blacktop)
        # violet access panels, outlined
        for (px0, px1, py0, py1) in ((-26, -16, 13, 18), (-6, 4, 9, 13), (-40, -32, 15, 21)):
            r = rect(m, px0, px1, *sym(s, py0, py1)) & blacktop
            m.paint_top(r, "umbra_violet")
            m.paint_top(H.ring(r), "umbra_black2")
        # trailing-edge seam on the sawtooth
        m.paint_top(blacktop & (np.abs(y * s - 27.5) < 0.5) & (x < -30) & (x > -40), "umbra_seam")
        # flush wing emitters in the leading edge
        ye = 13.0 * s
        xe = float(np.interp(13.0, ys[::-1], xs[::-1]))
        m.cylinder((xe - 6, ye, 6.0), 0.9, 6.0, "x", "umbra_black2")
        K.v(m, xe - 0.5, ye, 6, "umbra_seam")
        K.paint(m, xe - 2.5, ye, "umbra_seam")
        m.anchor("muzzle", xe, ye)
        # canted black sensor fins with violet tips
        X.fin(m, [(-48, 11), (-38, 11), (-42, 18), (-47, 18.5)], 6.0 * s, thick=1.0, cant=0.35 * s,
              z_root=11, mat="umbra_black", edge="umbra_black2", tip="umbra_seam")
        # cyan Helix stripes on the white spine
        X.stripe(m, -50, 50, lambda q, s=s: s * 3.0, "helix_cyan", width=1.0, mask=whitetop)
    # glowing seam where the white fuselage meets the black wing
    wt = X.white_top(m)
    bt = X.white_top(m, only=("umbra_black", "umbra_black2"))
    near_b = np.roll(bt, 1, 1) | np.roll(bt, -1, 1)
    m.paint_top(wt & near_b & (np.abs(y) > 2), "umbra_violet")
    X.top_seams(m, [-44.5, -30.5, -12.5, 10.5, 44.5])
    # spine plating: grey plates either side of the cyan lines, lit cells
    wt = X.white_top(m)
    for s in (1, -1):
        for (px0, px1) in ((-28, -14), (-10, 6), (14, 22)):
            r = rect(m, px0, px1, *sym(s, 4, 7)) & wt
            m.paint_top(r, "helix_white2")
            m.paint_top(r & (np.abs(x - px1 + 1.5) < 0.6) & (np.abs(y * s - 5.5) < 0.6), "helix_glow")
        m.paint_top(wt & (np.abs(y * s - 1.5) < 0.6) & (x > -26) & (x < 4) & H.grid_mod(m, "x", 4), "umbra_violet")
    # dorsal sensor blister and a low flush dish behind the canopy
    X.dish(m, (8.0, 0, 13.2), 4.2, n=(0.2, 0, 1), depth=0.9, mat="umbra_black2", inner="umbra_black",
           rim="helix_cyan", tip="umbra_seam", ribs=3)
    X.blister(m, 46, 0, 1.2, glow="helix_glow")
    # orange repaint accent: two small chevrons on the nose
    nose = X.white_top(m) & (x > 47) & (x < 51) & (np.abs(y) < 2.5)
    m.paint_top(nose, "orange")
    m.paint_top(nose & (np.abs(y) < 0.6), "orange2")
    K.vent(m, -38, -1.5, -30, 1.5, slat="helix_white2", gap="umbra_black2", axis="x")
    # --- buried slot exhausts in the trailing edge ---------------------------
    xg, yg, zg = m._grid()
    for s in (1, -1):
        slot = (xg < -50) & (np.abs(yg - 3.5 * s) < 2.6) & (zg > 4) & (zg < 7.5)
        m.carve(slot)
        m.fill((np.abs(xg + 49.5) < 0.6) & (np.abs(yg - 3.5 * s) < 2.6) & (zg > 4) & (zg < 7.5), "engine_dim")
        m.fill((np.abs(xg + 49.5) < 0.6) & (np.abs(yg - 3.5 * s) < 1.1) & (zg > 4) & (zg < 7.5), "engine")
        m.fill((xg < -50) & (np.abs(yg - 3.5 * s) < 2.6) & (zg > 3) & (zg < 4.5), "umbra_seam", only_solid=True)
        m.anchor("engine", -57, 3.5 * s)
    m.anchor("engine", -57, 0)
    m.fill((xg < -50) & (np.abs(yg) < 0.6) & (zg > 4) & (zg < 7.5), "umbra_black2")
    X.skin(m, -54, 58, stripe_z=9, seams=7, lit=11, lit_step=5, low=5, seed=52)

    def wing_wall(q, zz):
        return "umbra_seam" if zz == int(4 + 0) and int(np.floor(q)) % 6 == 0 else None
    H.walls(m, -45, 50, wing_wall, only=("umbra_black",))
    X.hatch(m, 2, 8, 1, 8, 5, 10)
    m.anchor("door", 5, 8.5)
    m.anchor("tractor", 0, 0)
    nav_lamps(m, -38.5, 32.0, -54.5, 0, zt=None)
    cargo_points(m, [(-10, 11), (-10, -11), (-22, 11), (-22, -11), (8, 10), (8, -10)])
    return m


MODELS = {
    "vx_ship_sparrow": sparrow,
    "vx_ship_seeker": seeker,
    "vx_ship_nomad": nomad,
    "vx_ship_lifeline": lifeline,
    "vx_ship_eclipse": eclipse,
}


def check(n, m, man):
    a = {k: len(v) for k, v in man["anchors"].items()}
    errs = []
    if m.sx * (m.sz + 1) > 16384:
        errs.append("texture too wide")
    if m.sz > 44:
        errs.append("too tall")
    for k in ("muzzle", "engine", "lights", "tractor", "seat", "door"):
        if not a.get(k):
            errs.append("missing " + k)
    if a.get("cargo") != 6:
        errs.append("cargo != 6")
    if a.get("lights") != 3:
        errs.append("lights != 3")
    return errs


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-20s %dx%dx%d voxels, max h %d, anchors %s %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()},
            " ".join(check(n, m, man)) or "OK"))


if __name__ == "__main__":
    main(sys.argv[1:])
