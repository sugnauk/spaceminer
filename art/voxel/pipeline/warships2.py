"""Beltbreaker player-faction warships, line 2 (concept sheet factions_a,
same style as warships.py): white / light-grey armour over gunmetal
structure, orange livery, blue thruster bells, blue and amber lit ports.
Also the player shipyard construction set and a neutral wreck debris set.
Run from the repo root:

    python3 art/voxel/pipeline/warships2.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Ships face +x; port
(+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_build_scaffold    70 x 40   shipyard gantry (open centre)
  vx_build_hull_0..2   60 x 26   generic hull at 30 / 60 / 90 % built
  vx_wreck_small/medium/large    neutral scorched hull wrecks
  vx_wreck_chunk_0..2            loose plates / girders

The ships themselves are in fine_war.py.

Manifest anchors (game px, sprite-local):
  engine   one per thruster bell, on the rear face
  muzzle   weapon tips (main guns first, at most 10)
  lights   nav lamps: port red, starboard green, white tail
  repair   (repair tender) crane tips
  sparks   (scaffold) weld points;  berth  (scaffold) hull centre
  fire     (wrecks) ember points
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
import kit_war as W  # noqa: E402
import kit_war2 as X  # noqa: E402
import kit_fleet as F  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from hulls import sym  # noqa: E402


# ------------------------------------------------------- shipyard: scaffold


def scaffold():
    m = V.Model(70, 40, 24)
    # Open gantry around a 60 x 26 berth: base rails, three lattice bays per
    # side, end bridges outside the hull length, welding arms over the hull
    # edges, flood and work lights. The centre stays empty for the hull.
    x, y = m.xy()
    for s in (1, -1):
        blk(m, -35, 35, *sym(s, 15, 20), 0, 2, "gunmetal")                  # base rail
        blk(m, -35, 35, *sym(s, 15, 16), 2, 3, "gunmetal2")
        rail = rect(m, -35, 35, *sym(s, 15, 16))
        m.paint_top(rail & (np.mod(np.floor(x + m.cx), 4) < 2), "hazard")
        m.paint_top(rail & (np.mod(np.floor(x + m.cx), 4) >= 2), "hazard_k")
        m.paint_top(rect(m, -35, 35, *sym(s, 17, 20)) & H.grid_mod(m, "x", 3), "gunmetal2")
        for (a, b) in ((-35, -13), (-11, 11), (13, 35)):
            W.gantry(m, a, b, s, 15, 20, 2, 18, reach=2)
        # trolley rail along the top, a walkway with lamps
        blk(m, -35, 35, *sym(s, 16, 19), 18, 19, "orange2")
        m.paint_top(rect(m, -35, 35, *sym(s, 16, 19)) & H.grid_mod(m, "x", 2), "orange")
        for xx in np.arange(-31, 33, 8):
            K.v(m, xx + 0.5, 19.5 * s, 19, "lamp_amber")
    # end bridges (outside the hull length)
    for ex in (-35, 32):
        blk(m, ex, ex + 3, -20, 20, 0, 2, "gunmetal")
        blk(m, ex, ex + 3, -20, 20, 17, 20, "orange")
        er = rect(m, ex, ex + 3, -20, 20)
        m.paint_top(er & H.grid_mod(m, "y", 2), "orange2")
        m.paint_top(er & (np.abs(y) < 1), "gunmetal")
        for yy in np.arange(-13, 14, 2):
            K.v(m, ex + 1.5, yy + 0.5, 16, "steel2")
        for yy in (-8, 0, 8):
            K.v(m, ex + 1.5, yy + 0.5, 20, "lamp_white")
            K.v(m, ex + 1.5, yy + 0.5, 15, "lamp_white")
        # cradle blocks on the floor
        for yy in (-10, 10):
            blk(m, ex, ex + 3, yy - 2, yy + 2, 2, 4, "steel2")
            K.paint(m, ex + 1.5, yy, "hazard")
    # keel cradles across the berth floor
    for cx in (-22, -6, 10, 24):
        blk(m, cx - 1, cx + 1, -15, 15, 0, 1, "gunmetal2")
        for yy in (-5, 5):
            blk(m, cx - 1.5, cx + 1.5, yy - 1.5, yy + 1.5, 0, 2, "steel2")
            K.paint(m, cx, yy, "hazard")
    # welding arms hanging in over the hull edges
    k = 0
    for s in (1, -1):
        for xa in (-24, -2, 20):
            xa2 = xa + (3 if s > 0 else -3)
            base = (xa2, 17.5 * s, 17.0)
            elbow = (xa2 + 1, 14 * s, 21.0)
            tip = (xa2 + 3, 10.5 * s, 14.0)
            X.arm(m, [base, elbow, tip], r=1.1, mats=("white", "orange"), seglen=2.5, joint_r=0.4)
            K.v(m, tip[0], tip[1], 12, "plasma")
            K.v(m, tip[0], tip[1], 13, "plasma")
            K.v(m, tip[0], tip[1], 14, "lamp_white")
            for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                K.v(m, tip[0] + dx, tip[1] + dy, 12, "laser")
            K.v(m, tip[0] - 1, tip[1], 13, "steel")
            m.anchor("sparks", tip[0], tip[1])
            k += 1
        # low welding carts on the rail, reaching in at deck height
        for xa in (-13, 9):
            blk(m, xa - 2, xa + 2, *sym(s, 13.5, 16), 2, 5, "orange")
            m.paint_top(rect(m, xa - 2, xa + 2, *sym(s, 13.5, 16)), "orange2")
            K.v(m, xa - 1.5, 15.5 * s, 5, "lamp_amber")
            tip = (xa + 1, 12.5 * s, 7.0)
            X.arm(m, [(xa, 14.5 * s, 5.0), (xa + 1, 13.5 * s, 9.0), tip], r=0.7, mats=("steel", "steel2"), seglen=2.0)
            K.v(m, tip[0] + 0.5, tip[1], 6, "plasma")
            m.anchor("sparks", tip[0] + 0.5, tip[1])
    # flood lights on the corner posts
    for xx in (-34, 34):
        for s in (1, -1):
            K.v(m, xx, 15.5 * s, 18, "lamp_white")
    m.anchor("berth", 0, 0)
    return m


# ------------------------------------------------- shipyard: hull stages


def yard_hull():
    """Complete generic 60 x 26 player hull (built up in stages by
    build_hull): keel, white plated hull, bridge block, engine block."""
    m = V.Model(60, 26, 16)
    m.polygon([(-26, -10), (18, -10), (27, -4), (27, 4), (18, 10), (-26, 10)], 0, 2.9, "gunmetal")
    m.polygon([(-26, -11), (17, -11), (27, -4), (27, 4), (17, 11), (-26, 11)], 1, 7.9, "gunmetal2")
    W.plate_run(m, [(16, 27, "white"), (4, 15, "white"), (-4, 3, "gunmetal"), (-15, -5, "white"),
                    (-25, -16, "white")], -11, 11, 1, 10, seed=91)
    x, y = m.xy()
    K.cut_above(m, (x > 18) & (np.abs(y) > 11 - (x - 18) * 0.8), 0)
    K.cut_above(m, (x > 24), 8)
    m.paint_top((x > 24) & (m.heights() >= 6), "white2")
    m.paint_top((np.abs(x - 10) < 1.5) & (m.heights() == 10), "orange")
    H.walls(m, 8.5, 11.5, lambda xx, z: "orange" if z >= 3 else None, only=("white", "white2"))
    W.plate_detail(m, m.heights() == 10, seed=92, density=0.05)
    H.armour(m, -14, -3, -6, 6, 10, 12, mat="gunmetal", trim="gunmetal2", under=None)
    C.bridge(m, -12, -3, -4.5, 4.5, 12, 14, glass_len=3, seed=93)
    H.panel(m, -12, -10, -4.5, 4.5, "orange")
    H.armour(m, -30, -24, -11, 11, 0, 12, mat="white")
    for s in (1, -1):
        H.panel(m, -29, -25, *sym(s, 6, 10), "orange")
    W.engine_glow(m, -29, -25, -4, 4)
    for (yy, zc, r) in ((4.5, 4, 2.8), (-4.5, 4, 2.8)):
        H.bell(m, -30, yy, zc, r, length=2)
    H.hull_walls(m, -26, 27, 10, seams=5, lit=7, seed=94)
    W.wall_detail(m, -26, 27, seed=95)
    return m


def cold_engines(m):
    """Unlit engines and windows for a hull still on the slip."""
    rep = {"engine": "gunmetal2", "engine_dim": "dark", "engine_rim": "steel2", "engine_hot": "steel2",
           "engine_ring": "gunmetal2", "engine_halo": "dark", "window": "dark",
           "window_dim": "gunmetal2", "lamp_blue": "dark", "cyan_dim": "dark"}
    for a, b in rep.items():
        m.g[m.g == V.M[a]] = V.M[b]


def build_hull(stage):
    m = yard_hull()
    cold_engines(m)
    x, y = m.xy()
    xg, yg, zg = np.broadcast_arrays(*m._grid())
    if stage == 0:
        # 30 %: keel, U frames and stringers only; engine block frame
        K.cut_above(m, np.ones((m.sx, m.sy), bool), 10)
        everything = np.ones(m.g.shape, bool)
        X.ribs_open(m, everything, step=4, rib_depth=1, stringer_z=(1, 5), rib="steel2", rib_alt="gunmetal")
        # open the frames into U shapes (no deck beams yet) on most ribs
        xs = np.floor(xg + m.cx)
        m.g[(zg > 8) & (np.abs(yg) < 7) & (np.mod(xs, 8) != 0)] = 0
        # orange primer on every other frame
        prim = (np.mod(xs, 8) == 4) & (m.g == V.M["steel2"])
        m.g[prim] = V.M["orange2"]
        blk(m, -28, 26, -1.5, 1.5, 0, 2, "gunmetal")                         # keel
        m.paint_top(rect(m, -28, 26, -1.5, 1.5) & H.grid_mod(m, "x", 4), "steel")
        blk(m, -28, 26, -0.5, 0.5, 2, 3, "gunmetal2")
        # forward frames not yet raised
        m.g[(xg > 15) & (zg > 2)] = 0
        for xx in (18.5, 22.5):
            K.v(m, xx, 0, 2, "hazard")
    elif stage == 1:
        # 60 %: lower hull plated, upper plating aft half done, open frames
        # forward, no superstructure yet
        K.cut_above(m, rect(m, -16, 0, -7, 7), 10)
        fwd = (xg > 2) & (zg > 3)
        X.ribs_open(m, fwd.copy(), step=4, rib_depth=1, stringer_z=(5, 8), rib="steel2", rib_alt="gunmetal", floor=4)
        xs = np.floor(xg + m.cx)
        m.g[fwd & (np.mod(xs, 8) == 4) & (m.g == V.M["steel2"])] = V.M["orange2"]
        # bow not yet closed
        m.g[(xg > 20) & (zg > 3)] = 0
        # missing top panels on the aft half
        for (a, b, c, d) in ((-22, -16, -9, -3), (-12, -5, 2, 9), (-4, 2, -9, -2)):
            r = rect(m, a, b, c, d)
            K.cut_above(m, r, 8)
            m.paint_top(r, "dark")
            m.paint_top(r & H.grid_mod(m, "x", 4), "steel2")
        # deck plates stacked inside
        blk(m, 6, 12, -3, 3, 4, 6, "white2")
        blk(m, 14, 18, -3, 1, 4, 5, "white")
    else:
        # 90 %: complete but for a few panels and the mast; exposed ribs
        holes = ((19, 23, 2, 6), (5, 9, -10, -5), (-20, -16, 3, 9), (12, 15, -4, 1), (-8, -5, 7, 10))
        for (a, b, c, d) in holes:
            r = rect(m, a, b, c, d)
            K.cut_above(m, r, 7)
            m.paint_top(r, "dark")
            m.paint_top(r & H.grid_mod(m, "x", 3), "steel2")
            m.paint_top(r & H.grid_mod(m, "x", 3) & H.grid_mod(m, "y", 4), "orange2")
        # missing wall panels: dark gaps with ribs on the side walls
        H.walls(m, 2, 11, lambda xx, z: ("steel2" if int(np.floor(xx)) % 3 == 0 else "dark") if 3 <= z <= 7 else None,
                only=("white", "white2", "orange", "gunmetal2"), sides=(1,))
        H.walls(m, -21, -15, lambda xx, z: ("steel2" if int(np.floor(xx)) % 3 == 0 else "dark") if 4 <= z <= 8 else None,
                only=("white", "white2", "gunmetal2"), sides=(-1,))
        # primer-orange replacement plates not yet painted
        m.paint_top(rect(m, -2, 3, -8, -4), "orange2")
    # construction lights and hazard marks
    for (lx, ly) in ((-20, 6), (8, -6), (16, 4)):
        if stage < 2 or lx != 8:
            K.stack(m, lx, ly, "lamp_amber")
    return m


# ---------------------------------------------------------------- wrecks


def wreck_hull(L, Wd, Ht, seed=0, bells=2, turret=True):
    """Neutral (any faction) hull for the wreck set: gunmetal keel, steel /
    light-grey plates with dark seams, dead ports, a turret stub, cold
    engine bells. Size L x (2 Wd) x Ht + margins."""
    m = V.Model(L + 8, 2 * Wd + 6, Ht + 6)
    hx = L / 2.0
    m.polygon([(-hx, -Wd + 1), (hx - 6, -Wd + 1), (hx, -2), (hx, 2), (hx - 6, Wd - 1), (-hx, Wd - 1)], 0, 1.9, "gunmetal")
    m.polygon([(-hx, -Wd), (hx - 7, -Wd), (hx - 1, -2), (hx - 1, 2), (hx - 7, Wd), (-hx, Wd)], 1, Ht - 2.1, "gunmetal2")
    rng = np.random.default_rng(seed)
    nseg = max(int(L / 10), 2)
    segs = []
    edges = np.linspace(-hx, hx - 2, nseg + 1)
    for k in range(nseg):
        mat = ("radiator", "steel", "rock_metal", "radiator", "steel2")[int(rng.integers(5))]
        segs.append((edges[k] + 0.5, edges[k + 1] - 0.5, mat))
    for (a, b, mat) in segs:
        H.armour(m, a, b, -Wd, Wd, 1, Ht, mat=mat, trim="steel2" if mat != "steel2" else "gunmetal", under=None)
    x, y = m.xy()
    K.cut_above(m, (x > hx - 7) & (np.abs(y) > Wd - (x - hx + 7) * 0.9), 0)
    W.plate_detail(m, m.heights() >= Ht - 1, seed=seed + 1, density=0.07,
                   mats=("dark", "gunmetal", "steel2", "gunmetal2", "pipe"))
    H.walls(m, -hx, hx, lambda xx, z: "dark" if z == Ht - 3 and int(np.floor(xx)) % 2 == 0 else
            ("gunmetal" if z == 2 else ("steel2" if int(np.floor(xx)) % 5 == 0 else None)),
            only=("radiator", "steel", "rock_metal", "steel2", "gunmetal2"))
    if turret:
        tx = hx * 0.35
        m.cylinder((tx, 0, Ht), 3.2, 1.0, "z", "gunmetal")
        blk(m, tx - 2.5, tx + 2.5, -2, 2, Ht + 1, Ht + 3, "steel2")
        K.line(m, [(tx + 2, 0.8), (tx + 7, 1.6)], Ht + 2, "steel")          # bent barrel
    # cold engine block
    blk(m, -hx - 2, -hx + 3, -Wd + 1, Wd - 1, 0, Ht - 1, "gunmetal")
    for k in range(bells):
        yy = (k - (bells - 1) / 2.0) * (2 * Wd - 4) / max(bells, 1)
        H.bell(m, -hx - 3, yy, Ht * 0.4, min(Ht * 0.35, Wd * 0.45), length=2)
    cold_engines(m)
    m.g[m.g == V.M["engine_rim"]] = V.M["gunmetal2"]
    return m


def wreck_finish(m, seed, n_craters=2, crater_r=2.5, fire=None, amount=0.5):
    """Scorch the top and walls, punch craters, record ember anchors."""
    hm = m.heights() > 0
    X.scorch(m, hm, seed=seed, scale=6.0, amount=amount)
    X.scorch_walls(m, -m.cx, m.cx, seed=seed + 5, amount=amount * 0.8)
    rng = np.random.default_rng(seed)
    ii, jj = np.nonzero(m.heights() > 2)
    for k in range(n_craters):
        q = int(rng.integers(len(ii)))
        cx, cy = ii[q] + 0.5 - m.cx, jj[q] + 0.5 - m.cy
        X.crater(m, cx, cy, crater_r * (0.7 + 0.6 * rng.random()), depth=2 + int(rng.integers(2)), ember=k < 2)
        if k < 2:
            m.anchor("fire", cx, cy)
    for (fx, fy) in (fire or []):
        K.glow(m, fx, fy, "furnace", "ember")
        m.anchor("fire", fx, fy)
    X.settle(m)
    return m


def ember_break(m, near, seed, n=3):
    """A few ember voxels on the broken edge (on top of the break zone)."""
    rng = np.random.default_rng(seed)
    h = m.heights()
    cols = near.any(axis=2) & (h > 0)
    ii, jj = np.nonzero(cols)
    pts = []
    for _ in range(min(n, len(ii))):
        q = int(rng.integers(len(ii)))
        px, py = ii[q] + 0.5 - m.cx, jj[q] + 0.5 - m.cy
        K.glow(m, px, py, "furnace", "ember")
        pts.append((px, py))
    return pts


def wreck_small():
    m = V.Model(24, 18, 10)
    part = wreck_hull(17, 3, 5, seed=201, bells=1, turret=False)
    # stub wing still attached on the port side
    part.polygon([(1, 2.5), (-3, 7.5), (-6, 7.5), (-5, 2.5)], 1, 1.9, "steel")
    px_, py_ = part.xy()
    part.paint_top((py_ > 5.5) & (py_ < 6.5) & (px_ < -2), "steel2")
    xg, yg, zg = np.broadcast_arrays(*part._grid())
    near = X.jagged_cut(part, 5.0, keep_lt=True, amp=1.2, seed=3, width=4.0)
    X.ribs_open(part, near & (zg > 0), step=2, rib_depth=1, stringer_z=(2,), floor=1)
    pts = ember_break(part, near, 4, n=1)
    tf = X.paste(m, part, -2, 1, ang=0.3, roll=0.2)
    # torn starboard wing, lying askew
    wing = V.Model(12, 8, 3)
    wing.polygon([(-4, -3), (2, -3), (4, 2), (0, 3), (-4, 1)], 0, 0.9, "steel")
    wx, wy = wing.xy()
    wing.paint_top((np.abs(wx + 1) < 0.6), "steel2")
    wing.paint_top((wx > 1.5) & (wy > 0), "dark")
    X.paste(m, wing, 5, -5.5, ang=-0.8, dz=0, roll=0.35)
    F.seg(m, (7, 4, 0.5), (10.5, 6.5, 1.5), 0.6, "gunmetal")
    wreck_finish(m, 211, n_craters=1, crater_r=1.3, amount=0.35)
    for (px, py) in pts:
        m.anchor("fire", *tf(px, py))
    return m


def wreck_medium():
    m = V.Model(48, 30, 16)
    part = wreck_hull(40, 8, 10, seed=301, bells=2, turret=True)
    H.armour(part, -12, -2, -4, 4, 10, 12, mat="steel", trim="steel2", under=None)   # deckhouse stub
    xg, yg, zg = np.broadcast_arrays(*part._grid())
    near = X.jagged_cut(part, 11.0, keep_lt=True, amp=2.0, seed=4, slope=0.3, width=8.0)
    X.ribs_open(part, near & (zg > 1), step=3, rib_depth=1, stringer_z=(4, 7), floor=2)
    # a gash torn into the port side
    gash = (xg > -6) & (xg < 3) & (yg > 4) & (zg > 3)
    X.ribs_open(part, gash, step=3, rib_depth=1, stringer_z=(6,))
    pts = ember_break(part, near, 5, n=3)
    tf = X.paste(m, part, 0, 1.5, ang=0.1, roll=0.1)
    # torn plate and girders drifting off the break
    plate = V.Model(10, 8, 2)
    plate.box(-4, -3, 0, 4, 3, 0.9, "radiator")
    px_, py_ = plate.xy()
    plate.paint_top(np.abs(px_) < 0.6, "steel2")
    plate.paint_top((px_ > 2) & (py_ < -1), "dark")
    X.paste(m, plate, 18, -9, ang=0.9, dz=0, roll=0.3, pitch=0.15)
    F.seg(m, (17, 6, 1), (22, 10, 2.5), 0.6, "gunmetal")
    F.seg(m, (18, 1, 1), (21, -2, 3), 0.5, "steel2")
    wreck_finish(m, 311, n_craters=2, crater_r=1.8, amount=0.38)
    for (px, py) in pts:
        m.anchor("fire", *tf(px, py))
    return m


def wreck_large():
    m = V.Model(90, 46, 22)
    # one long hull broken in two: aft half (engines, deckhouse) and the bow
    # half, drifting apart with debris between
    def hull(seed):
        h = wreck_hull(72, 11, 13, seed=seed, bells=3, turret=True)
        H.armour(h, -24, -8, -6, 6, 13, 16, mat="steel", trim="steel2", under=None)
        blk(h, -20, -12, -4, 4, 16, 17, "gunmetal")
        K.line(h, [(-16, 2), (-16, 8)], 17, "steel2")
        for s in (1, -1):
            H.armour(h, -6, 14, *sym(s, 11, 14), 1, 8, mat="rock_metal", trim="steel2")
        return h
    aft = hull(401)
    xg, yg, zg = np.broadcast_arrays(*aft._grid())
    near_a = X.jagged_cut(aft, 4.0, keep_lt=True, amp=2.5, seed=6, slope=-0.25, width=9.0)
    X.ribs_open(aft, near_a & (zg > 1), step=3, rib_depth=1, stringer_z=(4, 8), floor=2)
    pa = ember_break(aft, near_a, 7, n=3)
    tfa = X.paste(m, aft, -4, -4, ang=0.06, roll=0.08)
    bow = hull(402)
    xg, yg, zg = np.broadcast_arrays(*bow._grid())
    near_b = X.jagged_cut(bow, 4.0, keep_lt=False, amp=2.5, seed=8, slope=-0.25, width=9.0)
    X.ribs_open(bow, near_b & (zg > 1), step=3, rib_depth=1, stringer_z=(4, 8), floor=2)
    pb = ember_break(bow, near_b, 9, n=2)
    tfb = X.paste(m, bow, 4, 9, ang=-0.3, roll=-0.15)
    # debris between the halves
    for (p0, p1, r, mat) in (((4, -2, 1), (9, -8, 2), 0.7, "gunmetal"), ((1, 6, 1), (6, 9, 4), 0.6, "steel2"),
                             ((8, -14, 1), (13, -17, 1), 0.8, "gunmetal2")):
        F.seg(m, p0, p1, r, mat)
    plate = V.Model(10, 8, 2)
    plate.box(-4, -3, 0, 4, 3, 0.9, "steel")
    X.paste(m, plate, 2, -15, ang=0.5, roll=0.3, pitch=0.1)
    wreck_finish(m, 411, n_craters=3, crater_r=2.2, amount=0.38)
    for (px, py) in pa:
        m.anchor("fire", *tfa(px, py))
    for (px, py) in pb:
        m.anchor("fire", *tfb(px, py))
    return m


def wreck_chunk(k):
    m = V.Model(14, 12, 6)
    if k == 0:
        # bent armour plate with a seam and a scorch hole
        p = V.Model(12, 8, 3)
        p.box(-5, -3.5, 0, 5, 3.5, 0.9, "radiator")
        px, py = p.xy()
        p.paint_top((np.abs(px) < 0.6) | (np.abs(py) > 3), "steel2")
        p.carve((np.hypot(px - 2.5, py - 1) < 1.3)[:, :, None] & np.ones(p.g.shape, bool))
        X.paste(m, p, 0, 0, ang=0.4, roll=0.25, pitch=0.12)
        X.scorch(m, m.heights() > 0, seed=501, scale=3.0, amount=0.5)
    elif k == 1:
        # snapped I-beam girder with lightening holes
        g = V.Model(14, 5, 4)
        blk(g, -6, 6, -2, 2, 0, 1, "gunmetal")
        blk(g, -6, 6, -0.5, 0.5, 1, 3, "steel2")
        blk(g, -6, 6, -2, 2, 3, 4, "gunmetal")
        gx, gy, gz = g._grid()
        g.g[(np.mod(np.floor(gx + g.cx), 3) == 1) & (np.abs(gy) < 0.6) & (gz > 1) & (gz < 2)] = 0
        g.g[(gx > 3) & (gy < -0.2) & (gz > 2)] = 0
        X.paste(m, g, 0, 0, ang=-0.55, pitch=0.12)
        X.scorch(m, m.heights() > 0, seed=502, scale=3.0, amount=0.4)
    else:
        # torn rib frame section with a hot edge
        r = V.Model(12, 12, 5)
        rx, ry, rz = r._grid()
        rr = np.hypot(rx, ry)
        r.fill((rr > 3.2) & (rr < 5.2) & (rz < 2) & (ry > -1.5), "steel2")
        r.fill((rr > 4.2) & (rr < 5.2) & (rz < 3) & (ry > -1.5), "gunmetal")
        r.fill((np.abs(rx) < 0.8) & (rr < 5.0) & (ry > 0) & (rz < 1), "gunmetal2")
        X.paste(m, r, 0, 1, ang=0.3, roll=0.15)
        X.scorch(m, m.heights() > 0, seed=503, scale=3.0, amount=0.5)
        K.paint(m, -4.2, -0.8, "ember")
        K.paint(m, 4.8, 1.8, "ember")
        m.anchor("fire", -4.2, -0.8)
    X.settle(m)
    return m


MODELS = {
    "vx_build_scaffold": scaffold,
    "vx_build_hull_0": lambda: build_hull(0),
    "vx_build_hull_1": lambda: build_hull(1),
    "vx_build_hull_2": lambda: build_hull(2),
    "vx_wreck_small": wreck_small,
    "vx_wreck_medium": wreck_medium,
    "vx_wreck_large": wreck_large,
    "vx_wreck_chunk_0": lambda: wreck_chunk(0),
    "vx_wreck_chunk_1": lambda: wreck_chunk(1),
    "vx_wreck_chunk_2": lambda: wreck_chunk(2),
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-20s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
