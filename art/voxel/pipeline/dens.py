"""Criminal bases from space (galaxy/dens.gd), built on warbases.py's Mother:
eight pieces each and a json that says where the harbour, lights and solid
parts are. Black iron, soot and few lights.
    python3 dens.py [kitchens]
Run lair_decks.py and lair_cuts.py for what is inside them."""
import sys

import numpy as np

import voxlib as V
from warbases import Mother, smooth


def turn(b, cx, cy, a):
    c, s = np.cos(a), np.sin(a)
    return (b.x - cx) * c + (b.y - cy) * s, -(b.x - cx) * s + (b.y - cy) * c


def hull(u, v, L, w, bow=0.3, stern=0.12, p=0.65):
    """A ship's outline, bow at +u."""
    t = u / L + 0.5
    k = np.clip(np.minimum((1 - t) / bow, 1), 0, 1) ** p * np.clip(np.minimum((t + 0.02) / stern, 1), 0, 1) ** 0.35
    return (np.abs(v) < w / 2 * k) & (t > 0) & (t < 1)


def vat(b, cx, cy, r, z, wall, rim, brew, hot):
    b.slab(b.disc(cx, cy, r + 2), max(4, z - 16), z, wall)
    b.slab(b.disc(cx, cy, r + 2.4) & ~b.disc(cx, cy, r), z - 1, z + 2, rim)
    b.g[b.disc(cx, cy, r), z - 3:] = 0
    b.slab(b.disc(cx, cy, r), z - 6, z - 3, brew)
    b.top(b.disc(cx, cy, r) & (smooth(b.rng, b.x.shape, 7, 2) > 0.56), hot)


def stack(b, cx, cy, r, z, mat, band):
    base = int(b.h()[b.disc(cx, cy, r)].max())
    b.slab(b.disc(cx, cy, r + 2), base - 6, base + 5, "gunmetal")
    b.slab(b.disc(cx, cy, r), base - 2, z, mat)
    for q in range(base + 9, z, 13):
        b.g[b.disc(cx, cy, r + 0.8), q:q + 2] = V.M[band]
    b.g[b.disc(cx, cy, r - 2), z - 5:] = 0
    b.top(b.disc(cx, cy, r - 2), "ember")


def crane(b, cx, cy, reach, way, z=78):
    b.slab(b.rect(cx - 5, cx + 5, cy - 5, cy + 5), 10, z, "ochre2", rim="hazard_k")
    y0, y1 = sorted((cy - way * 10, cy + way * reach))
    jib = b.rect(cx - 3, cx + 3, y0, y1)
    b.slab(jib, z - 2, z + 3, "ochre", rim="hazard_k")
    b.g[jib & (np.mod(b.y, 9) < 4) & (np.abs(b.x - cx) < 2), z - 1:z + 3] = 0
    e = cy + way * (reach - 5)
    b.slab(b.rect(cx - 0.8, cx + 0.8, e - 1, e + 1), 44, z, "dark")
    b.slab(b.rect(cx - 5, cx + 5, e - 5, e + 5), 38, 44, "red2", top="hazard_k")


def wreck(b, cx, cy, a, L, w, z, up, skin, stripe, gone, seed):
    """A hull on the blocks, stripped to its ribs behind `gone` (0..1)."""
    u, v = turn(b, cx, cy, a)
    m = hull(u, v, L, w)
    t = u / L + 0.5
    e = np.abs(v) / (w / 2)
    top = z + up * np.sqrt(np.clip(1.05 - e ** 2, 0.1, 1))
    whole = m & (t > gone)
    b.raise_to(whole, z, top, skin)
    b.top(whole & (e > 0.3) & (e < 0.48), stripe)
    b.top(whole & (np.mod(u, 11) < 1), "gunmetal")
    b.top(whole & (t > 0.8) & (t < 0.88) & (e < 0.35), "glass")
    ribs = m & (t <= gone) & (np.mod(u, 8) < 2.2)
    b.raise_to(ribs, z, z + (top - z) * 0.9, "bare_metal")
    b.g[ribs & (e < 0.55), z + 4:] = 0
    b.slab(m & (t <= gone) & (e < 0.12), z, z + 4, "opt_iron")
    cut = whole & (t < gone + 0.03) & (b.rng.random(t.shape) < 0.45)
    b.top(cut, "ember")
    # a second storey, gun blisters, intakes, missing plates
    up2 = hull(u - L * 0.10, v, L * 0.52, w * 0.42) & (t > gone + 0.05)
    h = b.h()
    if up2.any():
        b.raise_to(up2, z, top + 5, skin)
        b.top(up2 & (np.mod(u, 7) < 1.2), "gunmetal")
        b.top(up2 & (t > 0.74) & (e < 0.2), "glass")
    for o in (-1, 1):
        for q in (0.45, 0.62, 0.78):
            if q > gone + 0.06:
                d = np.hypot(u - (q - 0.5) * L, v - o * w * 0.3)
                b.top(d < 3.2, "gunmetal")
                b.top(d < 1.5, "bare_metal")
    b.greeble(whole & (e < 0.8), 26, ["gunmetal", "steel2", skin], "window", size=(2, 6), tall=3)
    b.patches(whole & (t < gone + 0.3), 12, (3, 8, 3, 7), ["bare_metal", "grime", "opt_iron"])
    # what has been cut off lies beside it
    for k in range(5):
        q = b.rect(cx + 8 + k * 7, cx + 13 + k * 7, cy - w / 2 - 9 + (k % 2) * 2, cy - w / 2 - 3 + (k % 2) * 2) & (b.h() < 12)
        b.slab(q, 9, 12 + k % 3, skin if k % 2 else "bare_metal", rim="gunmetal")


DARK = {   # each base's colours, gone to iron and soot
    "kitchens": {"ivory2": "grime", "teal2": "soot", "steel2": "gunmetal2", "ochre2": "rust_streak", "ochre": "rusty", "wood_warm2": "bark2", "copper": "rust_streak", "bare_metal": "opt_iron2",
                 "rusty": "rust_streak", "hazard": "ochre2", "hdeck2": "floor3", "hdeck3": "floor2", "opt_iron": "opt_iron2", "gunmetal": "floor2", "fabric_oat": "ter_scorch", "fabric_oat2": "red_dark",
                 "fabric_rust": "red2", "banner": "soot", "red2": "red2", "liq_acid": "hb_sap2", "st_acid": "hb_sap", "fire_orange": "hb_sap", "fire_deep": "hb_sap2", "stencil": "ter_rego2"}}


def spar(b, x0, y0, x1, y1, r, z0, z1, mat="opt_iron2", tip="bare_metal"):
    """A sharpened beam: thick where it is welded on, a point at its end."""
    x1, y1, r = x0 + (x1 - x0) * 0.82, y0 + (y1 - y0) * 0.82, r * 0.62
    d, t = b.along([(x0, y0), (x1, y1)])
    m = d < r * np.where(t > 0.72, 1.02 - (t - 0.72) * 3.2, 1.0)
    zc = z0 + (z1 - z0) * t
    zz = np.arange(b.g.shape[2])[None, :]
    i, j = np.nonzero(m)
    on = np.abs(zz - zc[i, j][:, None]) < r
    on |= (np.mod(t[i, j] * 6, 1) < 0.16)[:, None] & (np.abs(zz - zc[i, j][:, None]) < r + 1.5)
    cols = b.g[i, j]
    cols[on] = V.M[mat]
    hot = on & (t[i, j] > 0.8)[:, None]
    cols[hot] = V.M[tip]
    b.g[i, j] = cols


def victim(b, cx, cy, a, L, w, z, hang, skin):
    """A ship that crossed them, gutted and left on a chain for all to see."""
    u, v = turn(b, cx, cy, a)
    t, e = u / L + 0.5, np.abs(v) / (w / 2)
    m = hull(u, v, L, w)
    top = z + 13 * np.sqrt(np.clip(1.05 - e ** 2, 0.1, 1))
    eaten = smooth(b.rng, b.x.shape, 12, 2) > 0.56
    b.raise_to(m & ~eaten, z, top, skin)
    b.top(m & ~eaten & (np.mod(u, 9) < 1), "dark")
    ribs = m & ((np.mod(u, 9) < 2) | (e < 0.12))
    b.raise_to(ribs, z, top - 2, "opt_iron")
    b.g[m & (t > 0.80) & (t < 0.88) & (e < 0.4), int(z) + 8:] = 0
    for hx, hy in hang:
        ln = np.hypot(hx - cx, hy - cy)
        d, k = b.along([(cx, cy), (hx, hy)])
        lk = np.mod(k * ln / 11.0, 1)
        on = d < np.where(lk < 0.6, 4.2, 2.6)
        b.g[on & ~((d < 1.6) & (lk > 0.15) & (lk < 0.42)), int(z) + 8:int(z) + 12] = V.M["opt_iron"]


def ominous(b, kind):
    """Black iron, soot and few lights, all of them red but the brew."""
    r = b.rng
    lut = np.arange(256, dtype=b.g.dtype)
    for k, q in DARK[kind].items():
        lut[V.M[k]] = V.M[q]
    # most quarters are dark; those still lit burn low and red
    awake = smooth(r, b.x.shape, 34, 2) > 0.60
    lit = np.isin(b.g, [V.M[k] for k in ("window", "window_dim", "lamp_amber", "lamp_white")])
    b.g[:] = lut[b.g]
    on = lit & awake[:, :, None]
    b.g[lit] = V.M["dark"]
    b.g[on] = V.M["lamp_red_dim"]
    lane = {"kitchens": (-104, 40, -30, 236)}[kind]
    dy, half, x0, x1 = lane
    # the way in: a line of red lamps and nothing else
    b.top(b.rect(x0, x1, dy - half, dy + half) & (np.abs(np.abs(b.y - dy) - half + 3) < 1.4) & (np.mod(b.x, 14) < 5), "neon_red")
    if kind == "kitchens":
        for x, y, u, v in ((-330, 96, -396, 128), (-300, 116, -340, 166), (-240, 122, -262, 178), (240, 60, 310, 96), (296, 44, 380, 66), (310, 20, 400, 14), (200, 168, 250, 204), (-330, -30, -398, -58), (-270, -56, -300, -108), (-190, -66, -206, -122)):
            spar(b, x, y, u, v, 7, 26, 46)
        victim(b, 300, 140, 0.4, 104, 40, 24, ((170, 120), (262, 40)), "grime")
        victim(b, -150, -140, -0.15, 96, 38, 20, ((-190, -30), (-110, -30)), "soot")
        victim(b, -330, 172, 0.2, 84, 34, 20, ((-240, 90),), "rust_streak")
    b.grime("soot", "opt_iron", 1.3)


# ---------------------------------------------------------------- the Cinder Hand
def kitchens():
    """Dead hulls and a broken factory lashed into one raft; every deck is
    vats, stills, pipework and drying lines."""
    b = Mother(101)
    x, y = b.x, b.y
    dy = -104.0
    P = ["rusty", "opt_iron", "gunmetal", "rust_streak", "ivory2", "ochre2", "steel2"]
    hulls = [  # cx, cy, a, L, w, deck, paint
        (-60, 74, 0.05, 560, 104, 42, "ivory2", 0.0), (-190, -16, -0.10, 330, 92, 34, "rusty", 0.0),
        (200, 2, 0.14, 330, 96, 38, "gunmetal", 0.0), (40, 150, -0.07, 340, 66, 30, "ochre2", 0.0), (-10, -34, 0.0, 420, 66, 26, "opt_iron", 0.0)]
    mask = np.zeros(x.shape, bool)
    for k, (cx, cy, a, L, w, z, paint, _) in enumerate(hulls):
        u, v = turn(b, cx, cy, a)
        m = hull(u, v, L, w, 0.22, 0.05)
        b.slab(b.inset(m, 6), 2, 9, "gunmetal2")
        b.slab(m, 8, z, paint, rim="bare_metal")
        for q in (14, 22):
            b.g[m & ~b.inset(m, 1) & (np.mod(u, 26) < 22), q:q + 2] = V.M["gunmetal2"]
        b.patches(b.inset(m, 2), 260, (6, 26, 5, 15), P)
        b.plates(b.inset(m, 2) & (np.mod(u, 90) < 44), "opt_iron", "gunmetal2", 21, 12)
        # sunk well decks, brightly lit: the kitchens
        well = b.inset(m, 11) & (np.mod(u + 40 * k, 104) < 66) & (np.abs(u) < L * 0.36)
        b.g[well, z - 13:] = 0
        b.top(well, "hdeck2")
        b.top(b.inset(well, 1) & ~b.inset(well, 2) & (np.mod(u, 7) < 3), "lamp_amber")
        mask |= m
    # the factory ring, half of it gone, its bowl one huge vat
    fx, fy = -52.0, 78.0
    d = np.hypot(x - fx, y - fy)
    a = np.arctan2(y - fy, x - fx)
    b.slab(d < 66, 8, 48, "gunmetal", rim="hazard_k")
    b.patches(d < 64, 90, (6, 18, 5, 14), P)
    ring = (d < 66) & (d > 50) & ~((a > 0.5) & (a < 1.25))
    b.slab(ring, 48, 72, "steel2", top="opt_iron", rim="hazard")
    b.top(ring & (np.mod(a * 9, 1) < 0.12), "lamp_amber")
    b.top(ring & (np.abs(d - 58) < 1.5) & (np.mod(a * 12, 1) < 0.7), "copper")
    vat(b, fx, fy, 40, 58, "opt_iron", "hazard_k", "liq_acid", "st_acid")
    for k in range(3):
        an = 0.2 + k * np.pi / 3
        b.girder((fx + np.cos(an) * 50, fy + np.sin(an) * 50), (fx - np.cos(an) * 50, fy - np.sin(an) * 50), 3.4, 72, 77, "opt_iron", "lamp_amber")
    b.slab(b.disc(fx, fy, 11), 70, 88, "rusty", rim="ochre")
    b.slab(b.disc(fx, fy, 6), 88, 96, "ochre2", rim="hazard_k")
    # vats in the wells
    r = b.rng
    brews = [("liq_acid", "st_acid"), ("fire_deep", "fire_orange"), ("liq_acid", "st_acid"), ("copper", "ochre")]
    for cx, cy, q in ((-270, -6, 13), (-236, 6, 10), (-206, -30, 12), (-262, -36, 8), (-150, -30, 12), (150, -12, 13), (184, 14, 11), (214, -8, 14), (252, 20, 12), (276, 2, 8),
                      (-250, 62, 14), (-216, 88, 11), (-180, 58, 10), (60, 96, 13), (92, 68, 11), (122, 96, 9), (-60, 158, 11), (-26, 152, 9), (70, 146, 12), (112, 140, 9)):
        h = b.h()[b.disc(cx, cy, 4)]
        if h.min() < 12:
            continue
        br = brews[int(r.integers(len(brews)))]
        vat(b, cx, cy, q, int(np.median(h)) + 11, ["steel2", "opt_iron", "copper"][int(r.integers(3))], "bare_metal", *br)
    # pipework hopping from vat to vat
    for pts in ([(-262, -10), (-240, 40), (-250, 66), (-120, 70)], [(150, -12), (110, 30), (92, 66), (10, 78)], [(252, 20), (184, 14), (120, 94), (70, 146)], [(-26, 152), (-52, 128)]):
        dd, t = b.along(pts)
        b.g[dd < 2.6, 56:61] = V.M["copper"]
        b.g[(dd < 3.6) & (np.mod(t * len(pts) * 5, 1) < 0.08), 55:62] = V.M["bare_metal"]
        b.g[(dd < 1.2) & (np.mod(t * len(pts) * 5, 1) < 0.05), 20:56] = V.M["gunmetal"]
    # sheds and cook houses
    free = mask & (np.hypot(x - fx, y - fy) > 72)
    b.scatter(free, 6000, (6, 15), lambda px, py: 11, ["rusty", "ivory2", "opt_iron", "ochre2", "teal2", "wood_warm2", "steel2"], ["hazard_k", "bare_metal", "ochre"], "lamp_amber", lambda px, py: r.uniform(-0.15, 0.15), flat=2)
    # drying lines: cloth strung in rows
    for cx, cy in ((-330, 86), (150, 82), (200, 62), (-110, -36), (40, -34)):
        z = int(b.h()[b.disc(cx, cy, 5)].max()) + 7
        for k in range(5):
            q = (np.abs(y - cy + 14 - k * 7) < 2.4) & (np.abs(x - cx) < 24)
            b.g[q & (np.mod(x - cx, 8) < 6.5), z] = V.M[["fabric_rust", "fabric_oat", "banner", "fabric_oat2", "red2"][k]]
        b.g[(np.abs(np.abs(x - cx) - 25) < 1) & (np.abs(y - cy) < 17), z - 7:z + 2] = V.M["wood_warm2"]
    for cx, cy, q, z in ((-296, 84, 9, 104), (-316, 62, 7, 92), (-120, 108, 8, 98), (20, 60, 9, 110), (40, 84, 7, 96), (230, 34, 7, 90), (290, 26, 6, 80), (-170, -4, 7, 84)):
        stack(b, cx, cy, q, z, "rusty", "ochre2")
    b.slipway(-30, 236, dy, 40, "opt_iron", "hdeck2", ["hdeck2", "rusty", "opt_iron", "hdeck3"], "hazard_k", "lamp_white", "lamp_amber", 24)
    for px in (190, 118, 46):
        b.pad(px, dy, 28, 9, "opt_iron", "hazard", "lamp_amber")
    b.slab(b.rect(-46, 236, dy - 50, dy - 41), 4, 20, "rusty", top="opt_iron", rim="hazard_k")
    b.greeble(b.rect(-46, 236, dy - 50, dy - 41), 90, ["rusty", "gunmetal", "ochre2"], "lamp_amber", size=(3, 9), tall=6)
    # lashings
    for p, q, z in (((-330, 40), (-300, -6), 38), ((150, 126), (110, 50), 44), ((-120, 126), (-70, 150), 40), ((300, 30), (180, 92), 46)):
        b.girder(p, q, 6, z, z + 8, "ochre2", "lamp_amber")
    for x0, ey, er in ((-372, 56, 14), (-364, 84, 12), (-386, 2, 12)):
        b.thruster(x0, ey, er, 24, "opt_iron", "hazard_k", "ember", "furnace")
    for px, py, q in ((-210, 116, 12), (260, -30, 11), (120, 168, 9), (-320, -24, 11)):
        b.scar(px, py, q)
    for px, py in ((-130, 48, ), (300, 40), (150, 158), (-90, -60)):
        b.gun(px, py, 7, ("rusty", "hazard_k", "ochre", "lamp_amber"), 0.7 * np.sign(py))
    b.ports([12, 17, 26, 31, 37, 45, 52, 60], ("ivory2", "rusty", "ochre2", "opt_iron", "gunmetal", "wood_warm2", "steel2"), "lamp_amber", "window_dim", every=4)
    b.grime("rust_streak", "bare_metal", 1.2)
    b.grime("grime", "soot", 0.9)
    ominous(b, "kitchens")
    b.prune()
    b.write("vx_den_kitchens", (236, 118, dy, 40, 9))
    return b


# ---------------------------------------------------------------- the ship thieves


def main():
    for f in sys.argv[1:] or ["kitchens"]:
        den = globals()[f]()
        for k in range(den.g.shape[0] // 120):       # export() wants something in every piece
            if not den.g[k * 120:(k + 1) * 120].any():
                den.g[k * 120 + 60, 220, 0] = V.M["dark"]
        den.export("vx_den_" + f)


if __name__ == "__main__":
    main()
