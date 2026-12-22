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
