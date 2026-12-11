"""Rustbanner kit (rustbanner.py): patched scavenger armour, cloth banners
with chevron emblems, ochre lattice cranes with hanging crates, mismatched
cargo containers, green thruster bells, long cannons, tilted salvage rings,
truss spines and walker legs.

Coordinates as in kit_hulls: centred voxel coords, x forward, y port, z up;
`blk` takes cell edges and layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk, rect

BASES = ("gunmetal2", "rusty", "olive2", "gunmetal", "hazard_k")
PATCH = (("olive", 2), ("olive2", 3), ("ochre", 4), ("ochre2", 2), ("rusty", 4),
         ("rust2", 1), ("hazard_k", 3), ("gunmetal2", 1))
JUNK = (("rusty", 3), ("hazard_k", 3), ("ochre2", 2), ("olive2", 3), ("ochre", 1), ("rust2", 1))
CLOTH = ("banner", "olive2", "ochre")            # green banners, ochre trim / emblem


def I(m, x):
    return int(np.floor(x + m.cx))


def J(m, y):
    return int(np.floor(y + m.cy))


def wpick(rng, table):
    mats = [t[0] for t in table]
    w = np.array([t[1] for t in table], float)
    return mats[rng.choice(len(mats), p=w / w.sum())]


# ------------------------------------------------------------------ armour


def patchwork(m, mask, seed=0, density=1.0, raise_frac=0.25, size=(3, 8), table=PATCH):
    """Cobbled plates on top of a masked area: random rectangles of olive,
    ochre, rust and gunmetal, some raised one voxel, with dark seams and
    rivets; the odd rust speck."""
    rng = np.random.default_rng(seed)
    ii, jj = np.nonzero(mask)
    if len(ii) == 0:
        return
    n = int(len(ii) / 40 * density) + 1
    x, y = m.xy()
    for _ in range(n):
        k = rng.integers(len(ii))
        cx, cy = ii[k] + 0.5 - m.cx, jj[k] + 0.5 - m.cy
        w, h = rng.integers(size[0], size[1] + 1, 2)
        r = mask & (x > cx - w / 2) & (x < cx + w / 2) & (y > cy - h / 2) & (y < cy + h / 2)
        mat = wpick(rng, table)
        if rng.random() < raise_frac:
            K.raise_top(m, r, mat)
        else:
            m.paint_top(r, mat)
        if rng.random() < 0.5:
            m.paint_top(H.ring(r) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 2) == 0), "dark")
    # specks
    sp = mask & (rng.random(mask.shape) < 0.012)
    m.paint_top(sp, "rust2")
    sp = mask & (rng.random(mask.shape) < 0.008)
    m.paint_top(sp, "ochre2")


def plate(m, x0, x1, y0, y1, z0, z1, base="gunmetal2", trim="dark", seed=0, patch=1.0, under="gunmetal"):
    """Chunky scavenged armour block (bevelled rim) with patchwork on top."""
    r = H.armour(m, x0, x1, y0, y1, z0, z1, mat=base, trim=trim, under=under)
    if patch:
        patchwork(m, r & (m.heights() >= z1 - 1), seed=seed, density=patch)
    return r


def junk(m, mask, n, seed=0, size=(3, 7), hgt=(1, 4), table=JUNK, lamps=0.35):
    """Bolt-on junk boxes: flat-topped scrap blocks of random size and
    colour stacked on the deck, dark-rimmed, the odd green lamp."""
    rng = np.random.default_rng(seed)
    ii, jj = np.nonzero(mask)
    if len(ii) == 0:
        return
    x, y = m.xy()
    for _ in range(n):
        k = rng.integers(len(ii))
        cx, cy = ii[k] + 0.5 - m.cx, jj[k] + 0.5 - m.cy
        w, h = rng.integers(size[0], size[1] + 1, 2)
        r = mask & (x > cx - w / 2) & (x < cx + w / 2) & (y > cy - h / 2) & (y < cy + h / 2)
        if not r.any():
            continue
        z0 = int(m.heights()[r].max())
        z1 = min(z0 + int(rng.integers(hgt[0], hgt[1] + 1)), m.sz)
        mat = wpick(rng, table)
        m.g[r[:, :, None] & ((np.arange(m.sz) >= z0) & (np.arange(m.sz) < z1))[None, None, :]] = V.M[mat]
        m.paint_top(H.ring(r) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 2) == 0), "dark")
        if rng.random() < lamps:
            K.paint(m, cx, cy, "green_glow")


def skin(m, x0, x1, seed=0, ports=(), port_step=3, only=BASES + ("dark",), sides=(1, -1), z0=0,
         hazard_rows=(), hazard_x=None):
    """Side walls: blocky mismatched plates (olive / ochre / rust), dark
    seams, rows of green lit ports and optional hazard bands."""
    rng = np.random.default_rng(seed)
    memo = {}
    tab = ((None, 9), ("olive", 3), ("olive2", 2), ("ochre2", 2), ("ochre", 1), ("rusty", 3),
           ("rust2", 1), ("hazard_k", 2))

    def fn(x, z):
        c = int(np.floor(x))
        if z < z0:
            return None
        if z in hazard_rows and (hazard_x is None or hazard_x[0] < x < hazard_x[1]):
            return "hazard" if (c + z) % 4 < 2 else "hazard_k"
        if z in ports and c % port_step == 0:
            key = ("p", c, z)
            if key not in memo:
                memo[key] = rng.random()
            v = memo[key]
            return "green_glow" if v < 0.2 else ("green_glow_dim" if v < 0.8 else "dark")
        key = (int(np.floor((x + 100) / 5)), z // 3)
        if key not in memo:
            memo[key] = wpick(rng, tab)
        mat = memo[key]
        if c % 5 == 0 and z % 2 == 0:
            return "dark"
        return mat
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def front_skin(m, y0, y1, rows=(), seed=0, only=BASES, mat="green_glow_dim", front=True):
    """Lit window slits on the front (or rear) wall rows."""
    rng = np.random.default_rng(seed)

    def fn(yy, z):
        if z in rows and int(np.floor(yy)) % 2 == 0:
            return "green_glow" if rng.random() < 0.25 else mat
        return None
    H.wall_x(m, y0, y1, fn, only=only, front=front)


def windscreen(m, mask):
    """Green-lit cockpit glass with dark mullions."""
    x, y = m.xy()
    m.paint_top(mask, "green_glow_dim")
    m.paint_top(mask & (np.mod(np.floor(y + m.cy), 3) == 0), "dark")
    m.paint_top(H.ring(mask) & (x < x.max()), "glass")


def lamp(m, x, y, core="green_glow", dim="green_glow_dim"):
    K.glow(m, x, y, core, dim)


def specks(m, mask, mat="green_glow", p=0.04, seed=0):
    rng = np.random.default_rng(seed)
    m.paint_top(mask & (rng.random(mask.shape) < p), mat)


# ------------------------------------------------------------------ banners


def banner(m, x0, x1, s, y_in, y_out, drop=6, cloth="banner", trim="olive2", emblem="ochre",
           seed=0, top_emblem=True):
    """Cloth banner draped over the hull top between x0..x1 from y_in out to
    the hull edge y_out on side s (+1 port / -1 starboard), then hanging down
    the side wall `drop` voxels with a ragged, tattered hem. A chevron emblem
    in `emblem` sits on the draped top (pointing outboard) and on the hanging
    flap (pointing down)."""
    rng = np.random.default_rng(seed)
    ya, yb = (min(y_in, y_out), max(y_in, y_out))
    top = rect(m, x0, x1, ya, yb)
    K.raise_top(m, top, cloth)
    x, y = m.xy()
    xc = (x0 + x1) / 2.0
    hw = (x1 - x0) / 2.0
    m.paint_top(top & ((np.abs(x - x0 - 0.5) < 0.6) | (np.abs(x - x1 + 0.5) < 0.6)), trim)
    if top_emblem:
        d = np.abs(y - y_out)              # distance in from the outer edge
        u = np.abs(x - xc)
        chev = top & (np.mod(d - u + 40, 4) < 1.5) & (u < hw - 1.4) & (d > 1) & (d < 9)
        m.paint_top(chev, emblem)
    # hanging flap outside the wall
    h = m.heights()
    for i in range(I(m, x0), I(m, x1)):
        if not (0 <= i < m.sx):
            continue
        # outermost cloth column in this x
        cols = [j for j in range(m.sy) if top[i, j] and h[i, j] > 0]
        if not cols:
            continue
        jo = max(cols) if s > 0 else min(cols)
        jf = jo + s
        if not (0 <= jf < m.sy):
            continue
        zt = int(h[i, jo]) - 1
        u = i + 0.5 - m.cx - xc
        edge = abs(u) > hw - 1.2
        rag = int(rng.integers(0, 3))
        if abs(u) < 1.0:
            rag += 1                        # pointed hem in the middle
        n = drop + rag
        for k in range(n):
            z = zt - k
            if z < 0:
                break
            if m.g[i, jf, z] == 0:
                mat = trim if (edge or k == 0) else cloth
                zr = k - 1
                if not edge and 1 <= zr < n - 2 and abs(u) < hw - 1.2:
                    # two stacked chevrons pointing down
                    if (zr - (hw - abs(u)) * 0.9) % 4 < 1.4 and zr > 1:
                        mat = emblem
                m.g[i, jf, z] = V.M[mat]
        # tatter: notch the hem
        if rng.random() < 0.3 and zt - n + 1 >= 0:
            m.g[i, jf, max(zt - n + 1, 0)] = 0


def flag_pole(m, x, y, z0, h, s=1, length=5, cloth="banner", emblem="ochre"):
    """Pole with a short hanging pennant beside it (side s)."""
    for k in range(h):
        K.v(m, x, y, z0 + k, "steel2")
    K.v(m, x, y, z0 + h, "green_glow")
    for dx in range(length):
        for k in range(1, 6 - dx // 2):
            K.v(m, x - 0.5 - dx, y, z0 + h - k, emblem if (k == 3 and dx in (1, 2)) else cloth)


# ------------------------------------------------------------------ machinery


def gbell(m, x0, y, zc, r, length=4, anchor=True, housing="hazard_k", band="ochre2"):
    """Green thruster bell facing -x, rear face at x0."""
    m.cylinder((x0 + 1.0, y, zc), r + 0.45, length, "x", housing)
    m.cylinder((x0 + 1.0 + length * 0.55, y, zc), r + 0.8, 1.0, "x", band)
    m.cylinder((x0, y, zc), r + 0.2, 1.1, "x", "rusty")
    m.cylinder((x0, y, zc), r - 0.5, 1.1, "x", "olive2")
    m.cylinder((x0, y, zc), r - 1.2, 1.1, "x", "green_glow_dim")
    m.cylinder((x0, y, zc), max(r - 2.4, 0.6), 1.1, "x", "green_glow")
    x, yy = m.xy()
    mouth = (x > x0) & (x < x0 + 2.0) & (np.abs(yy - y) < r - 0.9)
    K.cut_above(m, mouth, int(zc + r - 1.6))
    m.paint_top(mouth, "green_glow_dim")
    m.paint_top(mouth & (x < x0 + 1.0) & (np.abs(yy - y) < max(r - 2.2, 0.9)), "green_glow")
    if anchor:
        m.anchor("engine", x0, y)


def barrel_engine(m, x0, x1, y, zc, r, bands=("ochre", "rusty")):
    """Big salvaged barrel thruster: banded drum from x0 to x1 with a green
    bell at x0 and an ochre intake ring at the front."""
    m.cylinder((x0 + 3, y, zc), r, float(x1 - x0 - 3), "x", "hazard_k")
    k = 0
    for xb in range(int(x0) + 4, int(x1) - 1, 3):
        m.cylinder((xb, y, zc), r + 0.4, 1.0, "x", bands[k % len(bands)])
        k += 1
    m.cylinder((x1 - 1.5, y, zc), r + 0.5, 1.5, "x", "ochre")
    m.cylinder((x1 - 1.0, y, zc), r - 1.2, 1.1, "x", "dark")
    gbell(m, x0, y, zc, r - 0.4, length=4, band="ochre")


def cannon(m, x0, x1, y, zc, r=1.3, bands="ochre"):
    """Long scavenged cannon along +x: gunmetal breech, steel barrel with
    ochre / hazard bands, a chunky muzzle brake and a dark bore."""
    m.cylinder((x0, y, zc), r + 1.0, 3.0, "x", "gunmetal")
    m.cylinder((x0 + 3, y, zc), r, float(x1 - x0 - 5), "x", "gunmetal")
    for i, xb in enumerate(range(int(x0) + 5, int(x1) - 3, 4)):
        m.cylinder((xb, y, zc), r + 0.45, 1.0, "x", bands if i % 2 == 0 else "hazard_k")
    m.cylinder((x1 - 3, y, zc), r + 0.6, 3.0, "x", "steel2")
    m.cylinder((x1 - 2, y, zc), r + 0.7, 1.0, "x", "ochre2")
    m.cylinder((x1 - 1, y, zc), 0.7, 1.1, "x", "dark")
    m.anchor("muzzle", x1, y)


def gun_turret(m, xc, yc, z0, r=3.0, barrel=7, angle=0.0):
    """Rusty twin-gun turret; returns (no anchors added)."""
    m.cylinder((xc, yc, z0), r + 0.7, 1.0, "z", "gunmetal")
    m.cylinder((xc, yc, z0 + 1), r, 2.0, "z", "rusty")
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    m.paint_top((rr < r) & (x < xc - 0.5), "ochre")
    m.paint_top((rr < r) & (np.abs(x - xc + 0.5) < 0.6), "hazard_k")
    K.paint(m, xc - r + 1.2, yc, "green_glow")
    ca, sa = np.cos(angle), np.sin(angle)
    for o in (-0.8, 0.8):
        px, py = -sa * o, ca * o
        x1 = xc + ca * (r + barrel) + px
        y1 = yc + sa * (r + barrel) + py
        K.line(m, [(xc + px, yc + py), (x1, y1)], z0 + 2, "steel2")
        K.v(m, xc + ca * (r + 1) + px, yc + sa * (r + 1) + py, z0 + 2, "ochre")
        K.v(m, x1, y1, z0 + 2, "dark")
    m.anchor("muzzle", xc + ca * (r + barrel), yc + sa * (r + barrel))


def crate(m, x0, x1, y0, y1, z0, z1, body="red2", frame="hazard_k", seed=0, lamp=True):
    """Ribbed cargo container: body colour, frame edges, ribbed side walls,
    a dark strap across the top, stencil marks and a green status lamp."""
    rng = np.random.default_rng(seed)
    blk(m, x0, x1, y0, y1, z0, z1, body)
    i0, i1, j0, j1 = I(m, x0 + 0.5), I(m, x1 - 0.5), J(m, y0 + 0.5), J(m, y1 - 0.5)
    trim = {"red2": "red_dark", "steel2": "gunmetal", "steel": "steel2", "olive": "olive2",
            "ochre": "ochre2", "rust2": "rusty", "blue2": "gunmetal2", "rusty": "rust2",
            "gunmetal": "gunmetal2"}.get(body, "dark")
    for z in range(z0, z1):
        for i in range(i0, i1 + 1):
            if (i - i0) % 2 == 1:
                for j in (j0, j1):
                    if 0 <= i < m.sx and 0 <= j < m.sy:
                        m.g[i, j, z] = V.M[trim]
        for j in range(j0, j1 + 1):
            if (j - j0) % 2 == 1:
                for i in (i0, i1):
                    if 0 <= i < m.sx and 0 <= j < m.sy:
                        m.g[i, j, z] = V.M[trim]
    # frame: vertical corners + top and bottom rims
    for i in (i0, i1):
        for j in (j0, j1):
            if 0 <= i < m.sx and 0 <= j < m.sy:
                m.g[i, j, z0:z1] = V.M[frame]
    r = rect(m, x0, x1, y0, y1)
    m.paint_top(H.ring(r), frame)
    x, y = m.xy()
    xc = (x0 + x1) / 2.0
    m.paint_top(r & (np.abs(x - xc) < 0.5) & ~H.ring(r), "dark")
    if rng.random() < 0.6:
        K.paint(m, x0 + 1.5, (y0 + y1) / 2.0 + 0.5, "hazard")
        K.paint(m, x0 + 2.5, (y0 + y1) / 2.0 + 0.5, "hazard_k")
    if lamp and rng.random() < 0.5:
        K.paint(m, x1 - 1.5, y1 - 1.5, "green_glow")
    # side stencil chevron (side-wall emblem) on the -y wall
    zc = (z0 + z1) // 2
    ic = I(m, xc)
    for d in (-1, 0, 1):
        z = zc + abs(d)
        if 0 <= ic + d < m.sx and 0 <= j0 < m.sy and z < z1:
            m.g[ic + d, j0, z] = V.M["ochre" if body != "ochre" else "rusty"]


CRATE_MATS = ("red2", "steel2", "olive", "red2", "steel", "rust2", "blue2", "ochre")


def crane(m, base, tip, z, mast_h, cable=6, crate_size=4, crate_body="ochre", seed=0, claw=False):
    """Ochre lattice crane: a 2x2 ochre / rust mast with dark ties from layer
    z - mast_h up to z, a 2-wide 2-deep lattice boom to `tip` (top chord
    ochre, lower chord braced with dark gaps), a counterweight, and a crate
    (or claw) hanging on a cable below the tip."""
    bx, by = base
    tx, ty = tip
    for k in range(z - mast_h, z + 1):
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            mat = "ochre" if (k + dx + dy) % 3 else "ochre2"
            if k % 4 == 0 and (dx + dy) == 1:
                mat = "dark"
            K.v(m, bx - 0.5 + dx, by - 0.5 + dy, k, mat)
    blk(m, bx - 2, bx + 2, by - 2, by + 2, z + 1, z + 3, "rusty")      # slewing house
    K.v(m, bx - 1.5, by - 1.5, z + 3, "green_glow")
    L = max(np.hypot(tx - bx, ty - by), 1e-6)
    ux, uy = (tx - bx) / L, (ty - by) / L
    n = int(L * 2) + 1
    for i, t in enumerate(np.linspace(0, 1, n)):
        px, py = bx + (tx - bx) * t, by + (ty - by) * t
        for o in (-1.0, 0.0, 1.0):
            qx, qy = px - uy * o, py + ux * o
            c = int(t * L)
            if o == 0.0:
                K.v(m, qx, qy, z + 2, "hazard_k" if c % 4 == 0 else "ochre")
                continue
            K.v(m, qx, qy, z + 2, "ochre" if c % 6 else "ochre2")
            K.v(m, qx, qy, z + 1, "dark" if c % 2 else "ochre2")
    for d in np.linspace(0, 6, 13):
        K.v(m, bx - ux * d, by - uy * d, z + 2, "gunmetal")
    cwx, cwy = bx - ux * 6, by - uy * 6
    blk(m, cwx - 1.5, cwx + 1.5, cwy - 1.5, cwy + 1.5, z, z + 3, "rusty")
    K.v(m, cwx, cwy, z + 3, "hazard")
    K.v(m, tx, ty, z + 3, "green_glow")
    for k in range(1, cable):
        K.v(m, tx, ty, z + 1 - k, "steel2" if k % 2 else "dark")
    zb = z + 1 - cable
    if claw:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            for k in range(3):
                K.v(m, tx + dx * (1 + (k == 2)), ty + dy * (1 + (k == 2)), zb - k, "ochre")
        K.v(m, tx, ty, zb, "rusty")
    else:
        h = crate_size
        hw = crate_size / 2.0
        crate(m, tx - hw, tx + hw, ty - hw, ty + hw, zb - h, zb, body=crate_body, frame="rusty",
              seed=seed, lamp=False)
        K.paint(m, tx, ty, "green_glow")


def truss(m, x0, x1, y, z0, z1, step=4, mat="rusty", brace="ochre2"):
    """Side truss (vertical lattice plane at y): top / bottom chords and
    diagonal braces visible from the angled camera."""
    j = J(m, y)
    for i in range(I(m, x0), I(m, x1)):
        m.g[i, j, z0] = V.M[mat]
        m.g[i, j, z1 - 1] = V.M[mat]
        c = (i - I(m, x0)) % (2 * step)
        h = z1 - z0 - 2
        zz = c * h // step if c < step else (2 * step - c) * h // step
        zz = min(max(zz, 0), h - 1)
        m.g[i, j, z0 + 1 + zz] = V.M[brace]
        if c == 0:
            m.g[i, j, z0:z1] = V.M[mat]


def tilted_ring(m, xc, zc, R, w, thick, tilt_deg, seg=14, yc=0.0):
    """Big rusty salvage ring around the x axis, its top leaning aft by
    tilt_deg: ochre armour segments, rust segments, dark joints, green lamps
    on the inner face."""
    import kit_fleet as F
    a = np.radians(tilt_deg)
    e1 = (0.0, 1.0, 0.0)
    e2 = (-np.sin(a), 0.0, np.cos(a))
    c = (xc, yc, zc)
    step = 2 * np.pi / seg
    F.disc(m, c, e1, e2, R, thick, "ochre", r0=R - w)
    F.disc(m, c, e1, e2, R, thick, "rusty", r0=R - w,
           sector=lambda an: np.mod(np.floor((an + np.pi) / step), 3) == 0)
    F.disc(m, c, e1, e2, R - 1.0, thick, "ochre2", r0=R - w + 1.0,
           sector=lambda an: np.mod(np.floor((an + np.pi) / step), 2) == 0)
    F.disc(m, c, e1, e2, R + 0.6, thick + 1.2, "gunmetal2", r0=R - w - 0.6,
           sector=lambda an: np.mod((an + np.pi) / step, 1.0) < 0.13)
    F.disc(m, c, e1, e2, R - w + 1.0, thick - 1.0, "green_glow_dim", r0=R - w - 0.2,
           sector=lambda an: np.mod((an + np.pi) / (step / 2), 1.0) > 0.7)
    F.disc(m, c, e1, e2, R - w + 1.0, thick - 2.0, "green_glow", r0=R - w - 0.2,
           sector=lambda an: np.mod((an + np.pi) / (step / 2), 1.0) > 0.85)
    F.disc(m, c, e1, e2, R + 0.3, thick - 1.0, "dark", r0=R - 0.6,
           sector=lambda an: np.mod((an + np.pi) / (step / 3), 1.0) < 0.3)


def leg(m, x0, y0, x1, y1, z_hip, z_foot, mat="rusty", joint="ochre"):
    """Walker / strut leg: horizontal thigh out from (x0, y0) at z_hip to a
    knee at (x1, y1), then down to a foot pad with a green lamp."""
    K.line(m, [(x0, y0), (x1, y1)], z_hip, mat, thick=1)
    for k in range(z_foot, z_hip + 1):
        K.v(m, x1, y1, k, mat)
        K.v(m, x1 + 1, y1, k, "rust2")
    blk(m, x1 - 1.5, x1 + 2.5, y1 - 1.5, y1 + 1.5, z_hip - 1, z_hip + 2, joint)
    K.v(m, x1 + 0.5, y1, z_hip + 2, "green_glow")
    blk(m, x1 - 1.5, x1 + 2.5, y1 - 2, y1 + 2, z_foot, z_foot + 1, "gunmetal")


def dish(m, x, y, z, r=3.0, tilt=True):
    """Big ochre salvage dish on a rust mast, green feed in the middle."""
    for k in range(3):
        K.v(m, x, y, z + k, "rusty")
    m.cylinder((x, y, z + 3), r, 1.0, "z", "ochre")
    xx, yy = m.xy()
    rr = np.hypot(xx - x, yy - y)
    m.cylinder((x, y, z + 4), r, 1.0, "z", "ochre2", only_empty=True)
    m.carve(((rr < r - 1.0)[:, :, None]) & (np.arange(m.sz) == z + 4)[None, None, :])
    m.paint_top((rr < r - 1.0) & (rr > 0.8) & (np.abs(xx - x) < 0.6), "dark")
    K.v(m, x, y, z + 4, "rusty")
    K.v(m, x, y, z + 5, "green_glow")
