"""WarTech Arms hull kit (brand_wartech.py): angular armour wedges with
bevelled, layered plates, panel lines, kill stripes, gun barrels and
turrets, faceted canopies, missile racks, armoured engine shrouds and a few
Corvane collab parts (gold trim, navy plates, teal bay lights, drone
cradles). Palette per BRANDS.md: war_gun / war_gun2 hull, war_red /
war_red2 stripes, gunmetal2, dark, engine; orange / orange2 only for one or
two small repaint accents.

Coordinates follow kit_hulls: centred voxel coords, x forward, y port, z up;
`blk` / `rect` take cell edges, z0..z1 = layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
import kit_hulls_t45 as C
from kit_hulls import blk, rect

HULL, HULL2 = "war_gun", "war_gun2"
RED, RED2 = "war_red", "war_red2"


def sym(s, a, b):
    """Span a..b on the +y side mirrored to side s (+1 port, -1 starboard)."""
    return (a, b) if s > 0 else (-b, -a)


def mir(pts, s):
    return [(px, py * s) for (px, py) in pts]


def zmask(m, z0, z1):
    z = np.arange(m.sz)
    return ((z >= z0) & (z < z1))[None, None, :]


def cut_to(m, hmax, mask=None):
    """Carve every voxel at layer >= hmax (2D array or scalar), optionally
    only inside a 2D mask: slopes and chamfers in one call."""
    hmax = np.broadcast_to(np.asarray(hmax, float), (m.sx, m.sy))
    c = np.arange(m.sz)[None, None, :] >= np.floor(hmax)[:, :, None]
    if mask is not None:
        c &= np.broadcast_to(mask, (m.sx, m.sy))[:, :, None]
    m.g[c] = 0


# v0.87: hulls built with rounded plates (Angus: fewer recognisable boxes on
# the big ships). Brand scripts set ROUND (voxels) per hull before building.
ROUND = 0.0
ROUND_HULLS = {"vx_ship_paragon": 5.0, "vx_ship_halberd": 4.0, "vx_ship_harrow": 4.0, "vx_ship_lancer": 3.5}


def _disc(r):
    k = int(np.ceil(r))
    return [(dx, dy) for dx in range(-k, k + 1) for dy in range(-k, k + 1) if dx * dx + dy * dy <= r * r]


def _morph(a, r, grow):
    out = a.copy()
    sx, sy = a.shape
    for dx, dy in _disc(r):
        sh = np.zeros_like(a)
        sh[max(dx, 0):sx + min(dx, 0), max(dy, 0):sy + min(dy, 0)] = a[max(-dx, 0):sx + min(-dx, 0), max(-dy, 0):sy + min(-dy, 0)]
        out = (out | sh) if grow else (out & sh)
    return out


def rounded(m, msk, z0, z1, mat, r):
    """Lay a plate on plan mask msk with its convex corners rounded to r and
    its top edge rolled over (a pillow-edged plate instead of a slab)."""
    r = min(r, (z1 - z0) * 1.2)
    keep = _morph(_morph(msk, r, False), r, True) & msk if r >= 1.5 else msk
    d = np.zeros(msk.shape, float)
    for k in range(1, int(np.ceil(r)) + 1):
        d += _morph(keep, k, False)
    drop = np.where(d < r, r - np.sqrt(np.maximum(0.0, r * r - (r - d) ** 2)), 0.0)
    top = np.floor(z1 - np.minimum(drop, (z1 - z0) - 1) + 0.5).astype(int)
    zz = np.arange(m.sz)[None, None, :]
    fill = keep[:, :, None] & (zz >= z0) & (zz < top[:, :, None])
    m.g[fill] = V.M[mat]
    return keep


def wedge(m, pts, z0, z1, mat=HULL, trim=HULL2, bevel=1):
    """Extruded polygon plate with its top rim stepped down `bevel` rows
    (rounded corners and a rolled top edge on the ROUND hulls)."""
    msk = C.poly2d(m, pts)
    if ROUND > 0 and msk.sum() > 60:
        keep = rounded(m, msk, z0, z1, mat, ROUND)
        m.paint_top(H.ring(keep), trim)
        return keep
    C.layers(m, msk, z0, z1, mat)
    inner = msk.copy()
    for k in range(bevel):
        e = H.ring(inner)
        K.cut_above(m, e, z1 - (bevel - k))
        inner = inner & ~e
    if bevel:
        m.paint_top(H.ring(msk), trim)
    return msk


def plate(m, x0, x1, y0, y1, z0, z1, mat=HULL, trim=HULL2, under="gunmetal2"):
    return H.armour(m, x0, x1, y0, y1, z0, z1, mat=mat, trim=trim, under=under)


def lines(m, mask, axis, period, mat=HULL2, phase=0):
    """Panel lines painted across a top mask."""
    m.paint_top(mask & H.grid_mod(m, axis, period, phase), mat)


def marks(m, mask, seed=0, density=0.04, mats=("dark", HULL2, "gunmetal2", "steel2", HULL2)):
    """Small panel marks (hatches, access plates) sprinkled on a top mask."""
    rng = np.random.default_rng(seed)
    shapes = ((1, 2), (2, 1), (2, 2), (3, 1), (1, 3), (1, 1), (3, 2))
    for (i, j) in zip(*np.nonzero(mask)):
        if rng.random() >= density:
            continue
        w, l = shapes[rng.integers(len(shapes))]
        sub = np.zeros_like(mask)
        sub[i:i + w, j:j + l] = True
        m.paint_top(sub & mask, mats[rng.integers(len(mats))])


def rivet_rim(m, mask, mat="steel2", step=2):
    x, y = m.xy()
    i = np.floor(x + m.cx) + np.floor(y + m.cy)
    m.paint_top(H.ring(mask) & (np.mod(i, step) == 0), mat)


def walls(m, x0, x1, ztop, seams=5, stripe=None, low=2, lit=None, only=(HULL,),
          seed=0, sides=(1, -1), stripe_mat=RED, band=True):
    """WarTech side-wall treatment: war_gun2 seams, a dark keel band, a red
    kill stripe row (broken every 7 cells) and sparse lit ports."""
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, z):
        c = int(np.floor(x))
        if z <= low:
            return "gunmetal2" if c % 2 else "dark"
        if stripe is not None and z == stripe and c % 7 != 0:
            return stripe_mat
        if band and z == ztop - 1:
            return HULL2
        if lit is not None and z == lit and c % 4 == 0:
            if c not in memo:
                memo[c] = rng.random()
            v = memo[c]
            return "window" if v < 0.12 else ("engine_dim" if v < 0.45 else ("window_dim" if v < 0.8 else "dark"))
        if c % seams == 0:
            return HULL2
        return None
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def wall_marks(m, x0, x1, seed=0, only=(HULL,), density=0.1, z0=3, sides=(1, -1)):
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, z):
        if z < z0:
            return None
        key = (int(np.floor(x)) // 3, z // 2)
        if key not in memo:
            r = rng.random()
            memo[key] = None if r > density else ("dark", "gunmetal2", HULL2, "steel2")[int(r / density * 4) % 4]
        return memo[key]
    H.walls(m, x0, x1, fn, only=only, sides=sides)


# ----------------------------------------------------------------- weapons


def gun(m, x0, x1, y, zc, r=1.0, shroud=None, rings=3, tip="plasma", brake=True):
    """Gun barrel along +x: armoured gunmetal2 shroud over the breech, a
    steel2 barrel with gunmetal rings, a dark slotted muzzle brake and a
    hot bore. Returns the tip x."""
    L = float(x1 - x0)
    sh = shroud if shroud is not None else max(2.0, L * 0.35)
    m.cylinder((x0, y, zc), r + 0.9, sh, "x", "gunmetal2")
    m.cylinder((x0 + sh - 1, y, zc), r + 1.1, 1.0, "x", HULL2)
    m.cylinder((x0 + sh, y, zc), r, L - sh, "x", "steel2")
    for xr in np.arange(x0 + sh + 2, x1 - 3, rings):
        m.cylinder((xr, y, zc), r + 0.45, 1.0, "x", "gunmetal")
    if brake:
        m.cylinder((x1 - 2.5, y, zc), r + 0.6, 2.5, "x", "dark")
        m.cylinder((x1 - 1.5, y, zc), r + 0.7, 0.8, "x", "gunmetal2")
    K.v(m, x1 - 0.5, y, int(zc), tip)
    if r >= 1.4:
        K.v(m, x1 - 0.5, y + 0.5, int(zc), "furnace")
    return x1


def turret(m, xc, yc, z0, w=8, l=9, h=3, barrel=10, gap=1.2, r=0.8, glass=False,
           accent=None, stripe=True, barrels=2, bz=None, barbette=0):
    """WarTech turret facing +x: gunmetal slew ring, angular war_gun housing
    with a sloped mantlet and a war_gun2 rear block, red side bands,
    optional glass gunner bubble (second seat), n barrels. Returns tips."""
    if barbette:
        rb = max(w, l) * 0.5 + 1.6
        m.cylinder((xc, yc, z0), rb, float(barbette), "z", HULL2)
        xb, yb = m.xy()
        rrb = np.hypot(xb - xc, yb - yc)
        m.paint_top((rrb <= rb) & (rrb > rb - 1.0), "steel2")
        m.paint_top((rrb <= rb) & (rrb > rb - 1.0) & (np.mod(np.floor(np.arctan2(yb - yc, xb - xc) / 0.3), 3) == 0), "dark")
        z0 += barbette
    m.cylinder((xc, yc, z0), max(w, l) * 0.5 + 0.6, 1.0, "z", "gunmetal")
    m.cylinder((xc, yc, z0), max(w, l) * 0.5 - 0.6, 1.0, "z", "dark")
    xr, yr = m.xy()
    rr = np.hypot(xr - xc, yr - yc)
    m.paint_top((rr <= max(w, l) * 0.5 + 0.6) & (rr > max(w, l) * 0.5 - 0.4) &
                (np.mod(np.floor(np.arctan2(yr - yc, xr - xc) / 0.35), 2) == 0), "steel2")
    hw, hl = w / 2.0, l / 2.0
    pts = [(-hl, -hw + 1), (-hl + 1, -hw), (hl - 3, -hw), (hl, -hw + 2), (hl, hw - 2), (hl - 3, hw), (-hl + 1, hw), (-hl, hw - 1)]
    hm = C.poly2d(m, [(xc + u, yc + v) for (u, v) in pts])
    x, y = m.xy()
    u, v = x - xc, y - yc
    C.layers(m, hm, z0 + 1, z0 + 2, "gunmetal2")
    C.layers(m, hm, z0 + 2, z0 + 1 + h, HULL)
    K.cut_above(m, hm & (u > hl - 3), z0 + h)
    K.cut_above(m, hm & (u > hl - 1.5), z0 + h - 1)
    m.paint_top(H.ring(hm), "steel2")
    m.paint_top(hm & (u > hl - 1.5), "gunmetal2")
    m.paint_top(hm & (np.abs(u + 1) < 0.5) & (np.abs(v) < hw - 1), HULL2)
    rear = hm & (u < -hl + 2.5) & (np.abs(v) < hw - 1)
    K.raise_top(m, rear, HULL2)
    m.paint_top(rear & H.grid_mod(m, "y", 2), "dark")
    if stripe:
        for s in (1, -1):
            band = hm & (v * s > hw - 1.6) & (u > -hl + 2) & (u < hl - 3)
            m.paint_top(band, RED)
            m.paint_top(band & (np.abs(u) < 0.5), RED2)
    chev = hm & (u > hl - 4.2 - np.abs(v) * 0.5) & (u < hl - 3.2 - np.abs(v) * 0.5) & (np.abs(v) < hw - 1.5)
    m.paint_top(chev, RED)
    if accent:
        m.paint_top(hm & (np.abs(v) < 1.2) & (u > -hl + 2.5) & (u < -hl + 4.5), accent)
    K.paint(m, xc + hl - 3.5, yc - hw + 1.5, "lamp_red")
    if glass:
        gx, gy = xc - 0.5, yc + hw * 0.22
        canopy(m, gx, gy, z0 + h, hl * 0.42, hw * 0.36, 3.2, bows=(gx,), glint_seed=int(xc * 7) & 255)
    tips = []
    zc = (z0 + h - 0.5) if bz is None else bz
    for k in range(barrels):
        yo = yc + (k - (barrels - 1) / 2.0) * gap * 2
        m.cylinder((xc + hl - 3, yo, zc), r + 1.0, 3.0, "x", "gunmetal2")
        t = gun(m, xc + hl, xc + hl + barrel, yo, zc, r=r, shroud=0.01, rings=3)
        tips.append((t + 0.5, yo))
    return tips


def missile_rack(m, x0, x1, y0, y1, z0, pitch=2, body="steel2", tip=RED, tray="gunmetal2"):
    """Open missile tray: dark well, missiles along x every `pitch` cells in
    y, red warheads forward, dark fins aft."""
    blk(m, x0, x1, y0, y1, z0, z0 + 1, tray)
    blk(m, x0, x1, y0, y1, z0 + 1, z0 + 2, "dark")
    for yy in np.arange(y0 + 0.5, y1, pitch):
        for xx in np.arange(x0 + 0.5, x1 - 0.5, 1):
            K.v(m, xx, yy, z0 + 2, body)
        K.v(m, x1 - 0.5, yy, z0 + 2, tip)
        K.v(m, x1 - 1.5, yy, z0 + 2, "white2")
        K.v(m, x0 + 0.5, yy, z0 + 2, "dark")
    for xx in (x0, x1 - 1):
        blk(m, xx, xx + 1, y0, y1, z0 + 1, z0 + 3, HULL2)


def pod_rockets(m, x0, x1, y, zc, r=2.4, cells=4):
    """Round rocket pod along +x: war_gun shell, war_gun2 bands, a dark face
    with ember-lit tubes. Returns the face x."""
    m.cylinder((x0, y, zc), r, x1 - x0, "x", HULL)
    m.cylinder((x0, y, zc), r + 0.3, 1.0, "x", HULL2)
    m.cylinder((x0 + (x1 - x0) * 0.5, y, zc), r + 0.3, 1.0, "x", RED2)
    m.cylinder((x1 - 1, y, zc), r - 0.2, 1.0, "x", "dark")
    for dy, dz in ((-1, 0), (1, 0), (0, -1), (0, 1))[:cells]:
        K.v(m, x1 - 0.5, y + dy * 0.9, int(zc + dz * 0.9), "ember")
    return x1


# ------------------------------------------------------------ crew / glass


def canopy(m, xc, yc, z0, lx, ly, lz, bows=(), frame=HULL2, glint_seed=0, rail=True):
    """Bubble canopy (half ellipsoid on layer z0) with dark frame bows across
    it at the given x positions, a frame rail around its rim and a few
    blue glints."""
    h0 = m.heights()
    xg, yg, zg = m._grid()
    d = ((xg - xc) / lx) ** 2 + ((yg - yc) / ly) ** 2 + ((zg - z0) / lz) ** 2
    m.fill((d <= 1.0) & (zg >= z0), "glass", only_empty=True)
    x, y = m.xy()
    foot = ((x - xc) / lx) ** 2 + ((y - yc) / ly) ** 2 <= 1.0
    # close any gap under the glass where the hull drops away
    m.fill(foot[:, :, None] & (zg < z0) & (h0[:, :, None] > 0) & (zg >= h0[:, :, None] - 1), frame, only_empty=True)
    for bx in bows:
        m.paint_top(foot & (np.abs(x - bx) < 0.5), frame)
    if rail:
        m.paint_top(H.ring(foot), frame)
    rng = np.random.default_rng(glint_seed)
    for (i, j) in zip(*np.nonzero(foot)):
        if rng.random() < 0.06:
            K.paint(m, i + 0.5 - m.cx, j + 0.5 - m.cy, "engine_dim")
    return foot


def faceted_canopy(m, x0, x1, hw, z0, z1, slope=2.0, side=0.7, frame=HULL2, mullion=True, seed=0):
    """Stepped angular canopy: each layer up is shorter at the front by
    `slope` and narrower by `side`. Glass with a centre mullion and frame."""
    for k, z in enumerate(range(z0, z1)):
        w = hw - k * side
        xf = x1 - k * slope
        xr = x0 + k * 0.6
        if w < 1 or xf <= xr:
            break
        pts = [(xr, -w), (xf - w * 0.6, -w), (xf, -w * 0.3), (xf, w * 0.3), (xf - w * 0.6, w), (xr, w)]
        C.layers(m, C.poly2d(m, pts), z, z + 1, "glass")
    x, y = m.xy()
    foot = rect(m, x0, x1, -hw, hw) & (m.heights() > z0)
    gl = foot & np.isin(m.g[np.arange(m.sx)[:, None], np.arange(m.sy)[None, :], np.maximum(m.heights() - 1, 0)], [V.M["glass"]])
    if mullion:
        m.paint_top(gl & (np.abs(y) < 0.6), frame)
    m.paint_top(gl & H.ring(gl) & (x < x0 + 1.5), frame)
    rng = np.random.default_rng(seed)
    for (i, j) in zip(*np.nonzero(gl)):
        if rng.random() < 0.07:
            K.paint(m, i + 0.5 - m.cx, j + 0.5 - m.cy, "engine_dim")
    return gl


def bench_row(m, x0, x1, y, z, seat="corv_navy", frame="gunmetal2", step=2):
    """Crew bench along x at y on deck layer z: frame, padded seats, a
    harness bar every other seat."""
    blk(m, x0, x1, y - 0.5, y + 0.5, z, z + 1, frame)
    yb = y + (1.0 if y > 0 else -1.0)
    for xx in np.arange(x0 + 0.5, x1, step):
        K.v(m, xx, y, z + 1, seat)
        K.v(m, xx, yb, z + 1, seat)
        K.v(m, xx, yb, z + 2, seat)
        K.v(m, xx + 1, yb, z + 2, "steel2")


# ------------------------------------------------------------- propulsion


def shroud(m, x0, x1, y0, y1, z0, z1, mat=HULL, trim=HULL2):
    """Armoured engine housing block with vent slats on top."""
    plate(m, x0, x1, y0, y1, z0, z1, mat=mat, trim=trim, under=None)
    K.vent(m, x0 + 1.5, y0 + 1.5, x1 - 2, y1 - 2, slat=HULL2, gap="dark", axis="x")


def bank(m, x0, spec, length=5):
    C.bells(m, x0, spec, length=length)


# ---------------------------------------------------------------- corvane


def gold_rim(m, mask, mat="corv_gold", every=None):
    e = H.ring(mask)
    if every:
        e = e & H.grid_mod(m, "x", every)
    m.paint_top(e, mat)


def drone(m, xc, yc, z0, facing=1):
    """Small parked Corvane combat drone (9 x 7): navy body, gold nose band,
    dark skids, teal eye, engine glow."""
    d = V.Model(10, 8, 5)
    blk(d, -4, 4, -3, -2, 0, 1, "gunmetal2")
    blk(d, -4, 4, 2, 3, 0, 1, "gunmetal2")
    blk(d, -4, 4, -2, 2, 0, 3, "corv_navy")
    blk(d, -3, 2, -4, 4, 1, 2, "corv_navy2")
    blk(d, 2, 4, -1, 1, 1, 3, "corv_gold")
    K.v(d, 3.5, 0.5, 2, "teal_glow")
    K.v(d, -4.5, 0.5, 1, "engine")
    K.v(d, -4.5, -0.5, 1, "engine_dim")
    blk(d, -3, 1, -0.5, 0.5, 3, 4, "white2")
    K.v(d, -1.5, 1.5, 2, "dark")
    import kit_hulls_t13 as T
    T.paste(m, d, xc, yc, z0, flip_x=facing < 0)


def cradle(m, x0, x1, y0, y1, z, drone_at=True, facing=1):
    """Flank drone cradle: navy frame with gold clamp arms, teal bay
    lights and a parked drone."""
    blk(m, x0, x1, y0, y1, z, z + 1, "corv_navy2")
    r = rect(m, x0, x1, y0, y1)
    m.paint_top(H.ring(r), "corv_navy")
    m.paint_top(H.ring(r) & H.grid_mod(m, "x", 3), "teal_glow_dim")
    for xx in (x0, x1 - 1):
        blk(m, xx, xx + 1, y0, y1, z + 1, z + 3, "corv_gold")
    if drone_at:
        drone(m, (x0 + x1) / 2.0, (y0 + y1) / 2.0, z + 1, facing)


def bay_mouth(m, x0, x1, s, zlo, zhi, frame="corv_gold", only=(HULL, "corv_navy", "corv_navy2")):
    """Lit launch-bay opening on side s: dark mouth, teal sill and lintel,
    gold frame posts."""
    def fn(xx, z):
        if not (x0 <= xx <= x1):
            return None
        if xx < x0 + 1 or xx > x1 - 1:
            return frame if zlo - 1 <= z <= zhi + 1 else None
        if z == zlo:
            return "teal_glow"
        if z == zhi:
            return "teal_glow_dim"
        if zlo < z < zhi:
            return "dark"
        return None
    H.walls(m, x0 - 1, x1 + 1, fn, only=only, sides=(s,))


def tracking_dish(m, xc, yc, zc, r=6.0, tilt=50.0, face="steel2", back="gunmetal2", rim="gunmetal",
                  base_z=None, depth=0.06):
    """Tilted tracking dish centred at (xc, yc, zc), facing forward and up
    (tilt degrees above +x): a shallow parabolic bowl with a steel face,
    gunmetal back, ribbed rim, dark hub, a feed boom with a red tip lamp and
    a yoke pylon down to base_z."""
    import kit_hulls_t13 as T
    a = np.radians(tilt)
    n = np.array([np.cos(a), 0.0, np.sin(a)])
    xg, yg, zg = m._grid()
    px, py, pz = xg - xc, yg - yc, zg - zc
    along = px * n[0] + py * n[1] + pz * n[2]
    rho2 = px ** 2 + py ** 2 + pz ** 2 - along ** 2
    rho = np.sqrt(np.maximum(rho2, 0))
    surf = along - depth * rho2
    shell = (rho <= r) & (np.abs(surf) <= 0.75)
    m.fill(shell & (surf > 0), face)
    m.fill(shell & (surf <= 0), back)
    m.fill(shell & (rho > r - 1.0), rim)
    ang = np.arctan2(py, px * n[2] - pz * n[0])
    m.fill(shell & (rho > r - 1.0) & (np.mod(np.floor(ang / 0.45), 2) == 0), "steel")
    m.fill(shell & (rho < 1.3), "dark")
    # feed boom
    L = r * 0.9
    nx = int(np.ceil(n[0] * L))
    zt = zc
    for k in range(nx + 1):
        za = zc + n[2] / max(n[0], 1e-3) * k
        zb = zc + n[2] / max(n[0], 1e-3) * (k + 1)
        for z in range(int(za), int(min(zb, zc + n[2] * L)) + 1):
            K.v(m, xc + k + 0.5, yc, z, "gunmetal2")
            zt = z
    K.v(m, xc + nx + 0.5, yc, zt + 1, "lamp_red")
    # yoke pylon
    if base_z is not None:
        bx = xc - n[0] * 1.5
        bz = zc - n[2] * 1.5
        T.strut(m, (bx, yc, base_z), (bx, yc, bz), 1.0, "gunmetal2")
        for s in (1, -1):
            T.strut(m, (bx, yc + s * 1.5, base_z), (bx, yc + s * 1.5, base_z + 2), 0.7, HULL2)


def fin(m, x0, x1, y_root, s, z0, height, rake=1.0, cant=0.25, thick=2, mat=HULL, cap="steel2",
        cap_aft=None, band=None, band_mat=RED):
    """Canted vertical fin on side s from x0 (trailing) to x1 (leading):
    raked leading edge (`rake` layers per cell), leaning outboard `cant`
    cells per layer, `thick` cells thick so the steps stay connected.
    cap_aft = (x_split, mat) paints the trailing part of the top edge."""
    for xx in range(int(np.floor(x0)), int(np.ceil(x1))):
        xc = xx + 0.5
        top = z0 + min(height, int((x1 - xc) * rake) + 1)
        for z in range(z0, top):
            yy = y_root + (z - z0) * cant
            for t in range(thick):
                K.v(m, xc, (yy + t) * s, z, mat)
            if band is not None and z == band:
                K.v(m, xc, (yy + thick - 1) * s, z, band_mat)
        yy = y_root + (top - 1 - z0) * cant
        cm = cap
        if cap_aft is not None and xc < cap_aft[0]:
            cm = cap_aft[1]
        for t in range(thick):
            K.v(m, xc, (yy + t) * s, top - 1, cm)
