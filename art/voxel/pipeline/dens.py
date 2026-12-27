"""Criminal bases from space (galaxy/dens.gd), built on warbases.py's Mother:
eight pieces each and a json that says where the harbour, lights and solid
parts are. Black iron, soot and few lights.
    python3 dens.py [kitchens split liner]
Run lair_decks.py and lair_cuts.py for what is inside them."""
import json
import os
import sys

import numpy as np
from PIL import Image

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
                 "fabric_rust": "red2", "banner": "soot", "red2": "red2", "liq_acid": "hb_sap2", "st_acid": "hb_sap", "fire_orange": "hb_sap", "fire_deep": "hb_sap2", "stencil": "ter_rego2"},
    "split": {"rock1": "ter_basalt", "rock2": "smoke", "rock3": "smoke_dark", "rock4": "rock3", "rock_metal": "soot", "ochre": "opt_iron", "ochre2": "opt_iron2", "steel2": "gunmetal2", "steel": "opt_iron",
              "hazard": "war_red2", "hdeck2": "floor3", "hdeck3": "floor2", "opt_iron": "opt_iron2", "gunmetal": "floor2", "rusty": "rust_streak", "war_gun": "war_gun2", "bare_metal": "opt_iron",
              "corv_gold": "ochre2", "helix_white2": "ter_rego2", "helix_cyan": "soot", "atlas_green": "olive2", "atlas_cream": "grime", "opt_yellow": "grime", "opt_yellow2": "ochre2", "ivory2": "ter_basalt",
              "umbra_violet": "umbra_black", "blue2": "corv_navy2", "teal": "gunmetal2", "neon_cyan": "dark", "neon_amber": "dark", "neon_violet": "dark", "neon_red": "neon_red", "stencil": "grime"},
    "liner": {"ivory": "war_gun", "ivory2": "opt_iron2", "fabric_oat": "war_gun2", "fabric_oat2": "gunmetal2", "corv_navy": "umbra_black", "corv_navy2": "umbra_black2", "corv_gold": "ochre2", "corv_gold2": "opt_iron2",
              "neon_cyan": "neon_red", "neon_pink": "neon_red", "neon_pink2": "neon_red2", "neon_amber": "neon_red", "liq_lit": "liq_river", "orange": "rust_streak", "steel2": "gunmetal2", "wood_warm": "bark2",
              "wood_warm2": "bark2", "leaf1": "soot", "leaf3": "soot", "fabric_rust": "red2", "hdeck2": "floor3", "hdeck3": "floor2", "rock1": "rock3", "rock2": "smoke", "rock3": "smoke_dark", "rock4": "rock3",
              "war_red2": "war_gun2", "opt_iron": "opt_iron2", "gunmetal": "floor2", "engine_ring": "dark", "hazard": "war_red2"}}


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
    b.g[on] = V.M["lamp_red_dim" if kind == "kitchens" else "neon_red2"]
    lane = {"kitchens": (-104, 40, -30, 236), "split": (-40, 44, -226, 250), "liner": (-112, 42, -40, 236)}[kind]
    dy, half, x0, x1 = lane
    # the way in: a line of red lamps and nothing else
    b.top(b.rect(x0, x1, dy - half, dy + half) & (np.abs(np.abs(b.y - dy) - half + 3) < 1.4) & (np.mod(b.x, 14) < 5), "neon_red")
    if kind == "kitchens":
        for x, y, u, v in ((-330, 96, -396, 128), (-300, 116, -340, 166), (-240, 122, -262, 178), (240, 60, 310, 96), (296, 44, 380, 66), (310, 20, 400, 14), (200, 168, 250, 204), (-330, -30, -398, -58), (-270, -56, -300, -108), (-190, -66, -206, -122)):
            spar(b, x, y, u, v, 7, 26, 46)
        victim(b, 300, 140, 0.4, 104, 40, 24, ((170, 120), (262, 40)), "grime")
        victim(b, -150, -140, -0.15, 96, 38, 20, ((-190, -30), (-110, -30)), "soot")
        victim(b, -330, 172, 0.2, 84, 34, 20, ((-240, 90),), "rust_streak")
    if kind == "split":
        for x, y, u, v in ((-330, 60, -410, 96), (-346, 20, -430, 26), (-352, -40, -430, -62), (-300, 120, -350, 178), (-190, 186, -214, 214), (270, 110, 340, 150), (284, 60, 370, 76), (-330, -110, -392, -158), (250, -160, 320, -196)):
            spar(b, x, y, u, v, 8, 28, 52)
        # the noses of ships they took, mounted along the top of the crack
        for k in range(9):
            cx, cy = -140 + k * 32, 104 + (k % 2) * 4
            z = int(b.h()[b.disc(cx, cy, 6)].max())
            u, v = turn(b, cx, cy, -np.pi / 2)
            m = hull(u, v, 32, 19, 0.6, 0.05)
            b.raise_to(m, max(20, z - 10), z + 13 - np.abs(v) * 0.7, ["grime", "olive2", "corv_navy2", "ter_basalt", "red_dark"][k % 5])
            b.top(m & (u > 0) & (u < 6) & (np.abs(v) < 5), "neon_red2" if k % 3 == 0 else "dark")
            b.slab(b.rect(cx - 12, cx + 12, cy + 12, cy + 16), max(20, z - 12), z + 6, "opt_iron2")
        victim(b, 296, 172, 0.3, 104, 40, 26, ((190, 110), (250, 74)), "ter_basalt")
    if kind == "liner":
        for x, y, u, v in ((330, 60, 412, 86), (326, 0, 416, -8), (290, 130, 352, 180), (220, 150, 246, 206), (-360, 60, -428, 96), (-280, 86, -318, 140), (-180, 96, -206, 154), (-80, 108, -92, 170)):
            spar(b, x, y, u, v, 7, 26, 48)
        victim(b, -240, 176, 0.25, 110, 42, 24, ((-250, 20), (-170, 40)), "soot")
        victim(b, 60, 176, -0.2, 96, 38, 24, ((30, 40), (120, 70)), "grime")
        victim(b, -200, -130, 0.1, 100, 40, 14, ((-240, 0), (-150, 0)), "opt_iron2")
        # her plating has gone over the bow and amidships: ribs over black
        u, v = turn(b, -84, 24, 0.10)
        m = hull(u, v, 600.0, 132.0, 0.3, 0.10, 0.6)
        gone = m & (smooth(r, b.x.shape, 44, 2) > 0.57) & (np.abs(v) > 34) & (u < 60) & (u > -200)
        h = b.h()
        b.g[gone & (np.mod(u, 9) > 2.4), 20:] = 0
        b.top(gone & (np.mod(u, 9) > 2.4) & (r.random(u.shape) < 0.03), "ember")
        # dead tubes in the sign
        sg = (np.abs(b.y + 58) < 4) & (((b.x > -286) & (b.x < -266)) | ((b.x > -161) & (b.x < -140)))
        q = b.g[sg]
        q[q == V.M["neon_red"]] = V.M["red_dark"]
        b.g[sg] = q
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

def split():
    """One asteroid cracked in two. The crack is the dock: stolen ships go in
    whole at the mouth and come apart berth by berth on the ledges."""
    b = Mother(202)
    x, y = b.x, b.y
    dy = -40.0
    north = b.rock([(-120, 96, 190, 104, 62), (80, 104, 150, 92, 54), (210, 70, 90, 74, 40), (-270, 60, 90, 90, 44)], rough=30, tones=("rock1", "rock2", "rock4", "rock3"))
    south = b.rock([(-170, -128, 170, 56, 26), (60, -140, 180, 50, 24), (-300, -50, 84, 100, 46), (220, -134, 80, 40, 18)], rough=16, tones=("rock1", "rock2", "rock4", "rock3"))
    m = north | south
    b.craters(north, 7, 7, 14, "rock2", "rock4")
    b.craters(south, 5, 5, 10, "rock2", "rock4")
    b.top(m & (np.abs(smooth(b.rng, x.shape, 60, 3) - 0.5) < 0.010), "rock_metal")
    # ledges stepping up the north wall
    for y0, y1, z, x0, x1 in ((8, 62, 26, -250, 236), (62, 96, 44, -230, 190)):
        wob = (smooth(b.rng, x.shape, 40) - 0.5) * 14
        q = (y > y0) & (y + (wob if z > 30 else 0) < y1) & (x > x0) & (x < x1) & north
        b.level(q, z, "rock3", "opt_iron")
        b.patches(b.inset(q, 2), 170, (7, 24, 5, 13), ["hdeck2", "opt_iron", "rusty", "hdeck3", "gunmetal", "ochre2"])
        b.top(q & ~b.inset(q, 2) & (np.mod(x, 9) < 3), "lamp_amber")
    q = (y < -86) & (y > -126) & (x > -230) & (x < 200) & south
    b.level(q, 22, "rock3", "opt_iron")
    b.patches(b.inset(q, 2), 120, (7, 24, 5, 13), ["hdeck2", "opt_iron", "rusty", "hdeck3", "gunmetal"])
    b.slipway(-226, 250, dy, 44, "opt_iron", "hdeck2", ["hdeck2", "hdeck3", "opt_iron", "gunmetal", "rust_streak"], "hazard_k", "lamp_white", "lamp_amber", 24)
    for px in (206, 132):
        b.pad(px, dy, 31, 9, "opt_iron", "hazard", "lamp_white")
    # stolen ships in the slip, each further gone than the last
    wreck(b, 34, dy, np.pi, 92, 46, 13, 17, "corv_navy", "corv_gold", 0.34, 1)
    wreck(b, -70, dy, np.pi, 92, 50, 13, 17, "helix_white2", "helix_cyan", 0.56, 2)
    wreck(b, -168, dy, np.pi, 84, 50, 13, 16, "atlas_green", "atlas_cream", 0.8, 3)
    # sorted parts on the ledges: engine bells, wings, plates, by the row
    r = b.rng
    for k in range(9):
        cx = -226 + k * 15
        q = b.disc(cx, 38, 5.6)
        b.slab(q, 26, 38, "gunmetal", rim="bare_metal")
        b.g[b.disc(cx, 38, 3.6), 33:] = 0
        b.top(b.disc(cx, 38, 3.6), "heat_blue" if k % 3 else "ember")
    skins = ["corv_navy", "helix_white2", "atlas_green", "war_red2", "opt_yellow2", "ivory2", "umbra_violet", "blue2"]
    for k in range(11):
        cx = -78 + k * 13
        u, v = turn(b, cx, 38, 0.35)
        b.slab((np.abs(u) < 4 + (v + 12) * 0.12) & (np.abs(v) < 12), 26, 31 + k % 3 * 2, skins[k % 8], rim="bare_metal")
    for k in range(26):
        cx, cy = r.uniform(-205, 175), r.uniform(68, 82)
        b.slab(b.rect(cx, cx + r.integers(8, 15), cy, cy + r.integers(6, 10)), 44, 46 + r.integers(1, 9), skins[int(r.integers(8))], rim="gunmetal")
    # four paint bays, each with a fresh coat drying
    for k, (c, e) in enumerate((("war_red", "neon_red"), ("teal", "neon_cyan"), ("opt_yellow", "neon_amber"), ("umbra_violet", "neon_violet"))):
        cx = 84 + k * 38
        q = b.rect(cx - 17, cx + 17, 22, 56)
        b.slab(q, 26, 46, "steel2", rim="hazard_k")
        b.g[b.rect(cx - 14, cx + 14, 19, 52), 27:] = 0
        b.top(b.rect(cx - 14, cx + 14, 19, 52), "hdeck3")
        b.top(b.rect(cx - 14, cx + 14, 19, 52) & (smooth(r, x.shape, 9) > 0.55), c)
        b.g[(np.abs(np.abs(x - cx) - 15) < 1) & (y > 22) & (y < 54), 46:48] = V.M[e]
        u, v = turn(b, cx, 38, -np.pi / 2)
        h = hull(u, v, 28, 17)
        b.raise_to(h, 29, 38 - np.abs(v) * 0.5, c)
        b.top(h & (np.abs(v) < 1), "stencil")
    b.scatter(m & ((y > 92) | (y < -126) | (x < -236)), 5200, (6, 14), lambda px, py: 9, ["rusty", "opt_iron", "gunmetal", "steel2", "war_gun", "ochre2"], ["hazard_k", "steel", "war_red2"], "lamp_amber",
              lambda px, py: r.uniform(0, 3.1), flat=3)
    for cx, way, cy in ((84, -1, 16), (-22, -1, 16), (-124, -1, 16), (160, 1, -98)):
        crane(b, cx, cy, 58, way, 82)
    for p, q, z in (((-150, 60), (-150, -96), 60), ((236, 40), (222, -110), 40)):
        b.girder(p, q, 6, z, z + 8, "ochre2", "lamp_white")
    # the yard office: a stolen bridge tower set up over the crack
    b.block(-196, 104, 54, 34, 40, 88, "war_gun", "war_red2")
    b.block(-196, 104, 38, 22, 88, 100, "steel2", "war_red2")
    b.g[(np.abs(x + 196) < 17) & (np.abs(y - 93) < 1.6), 91:97] = V.M["window"]
    b.slab(b.disc(-210, 108, 1.6), 100, 124, "steel")
    for px, py in ((-120, 150), (60, 160), (190, 104), (-300, 100), (-318, -60), (100, -160), (-120, -160)):
        b.gun(px, py, 8, ("war_gun", "hazard_k", "war_red2", "neon_red"), 0.7 * np.sign(py))
    b.ports([12, 17, 22, 30, 35, 40, 50, 56, 62, 68, 74, 80], ("rusty", "opt_iron", "steel2", "war_gun", "gunmetal", "ochre2"), "lamp_amber", "window_dim", every=4)
    b.cliff_lights(("rock1", "rock2", "rock3", "rock4"), "window", 14, 60, 0.42)
    b.grime("rust_streak", "bare_metal", 0.9)
    b.grime("grime", "soot", 0.7)
    ominous(b, "split")
    b.prune()
    b.write("vx_den_split", (250, 132, dy, 44, 9))
    return b


# ------------------------------------------------------------- the Evening Set

def liner():
    """A luxury liner that ran into a rock and never left: tiers of lit decks,
    a pool, a fight pit where the ballroom was, neon over the cracks."""
    b = Mother(303)
    x, y = b.x, b.y
    dy = -112.0
    rock = b.rock([(236, 34, 120, 118, 60), (150, 84, 96, 62, 40), (190, -52, 90, 50, 30)], rough=30)
    b.craters(rock, 6, 6, 13)
    u, v = turn(b, -84, 24, 0.10)
    L, w = 600.0, 132.0
    m = hull(u, v, L, w, 0.3, 0.10, 0.6)
    b.slab(b.inset(m, 7), 2, 9, "corv_navy2")
    b.slab(m, 8, 34, "corv_navy", rim="corv_gold")
    b.slab(m, 26, 38, "ivory2", rim="corv_gold")
    b.g[m & ~b.inset(m, 1), 24:26] = V.M["corv_gold"]
    b.plates(m, "fabric_oat", "ivory2", 23, 6)
    # terraces: each deck smaller, pushed off-centre so she is not a cake
    tiers = [(-20, 5, 470, 106, 48), (-34, 9, 390, 84, 60), (-60, 12, 290, 62, 72), (-86, 13, 180, 42, 83)]
    for k, (cu, cv, l, q, z) in enumerate(tiers):
        t = hull(u - cu, v - cv, l, q, 0.22, 0.12)
        b.slab(t, z - 14, z, "ivory" if k % 2 else "ivory2", rim="corv_gold")
        edge = t & ~b.inset(t, 1)
        b.g[edge & (np.mod(u, 5) < 3.4), z - 8:z - 4] = V.M["window"]
        b.plates(b.inset(t, 2), "fabric_oat" if k % 2 else "ivory", "ivory2" if k % 2 else "fabric_oat2", 19, 6)
        nl = b.inset(t, 1) & ~b.inset(t, 2)
        b.top(nl, ["neon_pink", "neon_cyan", "neon_pink", "neon_cyan"][k])
    # years without a yard: patched plating, roof machinery, skylights
    b.patches(b.inset(m, 3) & (u < 180), 150, (4, 16, 3, 9), ["fabric_oat2", "corv_navy2", "steel2", "rusty", "wood_warm2", "opt_iron", "ivory"])
    deck = b.inset(m, 5) & (u < 40) & ~b.lit_top()
    b.greeble(deck, 330, ["ivory2", "steel2", "corv_navy", "gunmetal", "wood_warm2", "ivory"], "window", size=(3, 10), tall=6)
    for k in range(9):
        q = (np.abs(u + 40 - k * 9) < 3) & (np.abs(v - 34) < 6)
        h = b.h()
        b.g[q, int(np.median(h[q])):int(np.median(h[q])) + 2] = V.M["window"]
    # lifeboats in their davits along the harbour side
    for k in range(13):
        q = ((u - (-196 + k * 23)) / 8.5) ** 2 + ((v + 57) / 3.4) ** 2 < 1
        b.raise_to(q, 40, 47 - np.abs(v + 57) * 0.4, "orange" if k % 5 else "opt_iron")
        b.g[q & (np.abs(v + 57) < 1), 46:48] = V.M["ivory"]
    # promenade: pool deck aft, cabanas, planters
    pu, pv = u + 236, v + 4
    pool = (np.hypot(np.maximum(np.abs(pu) - 16, 0), pv) < 15)
    b.slab(np.hypot(np.maximum(np.abs(pu) - 16, 0), pv) < 19, 36, 49, "ivory", rim="corv_gold")
    b.g[pool, 45:] = 0
    b.slab(pool, 43, 46, "liq_lit")
    b.top(pool & (smooth(b.rng, x.shape, 6, 2) > 0.58), "neon_cyan")
    r = b.rng
    for k in range(90):
        cu, cv = r.uniform(-280, 200), r.choice([-1, 1]) * r.uniform(46, 60)
        q = (np.abs(u - cu) < 3) & (np.abs(v - cv) < 2.4) & b.inset(m, 3)
        if q.any() and np.ptp(b.h()[q]) == 0:
            z = int(b.h()[q][0])
            b.g[q, z:z + 3] = V.M[["wood_warm", "leaf1", "leaf3", "fabric_rust", "red2"][k % 5]]
    # the fight pit: sunk through three decks amidships
    cu, cv = 104.0, 4.0
    d = np.hypot(u - cu, v - cv)
    an = np.arctan2(v - cv, u - cu)
    b.slab(d < 50, 20, 62, "corv_navy", rim="corv_gold")
    for q, z in ((45, 56), (39, 50), (33, 44), (27, 38), (21, 30)):
        b.g[d < q, z:] = 0
        ring = (d < q) & (d >= q - 6)
        b.top(ring, "umbra_black")
        i, j = np.nonzero(ring & (r.random(x.shape) < 0.5))
        b.g[i, j, z] = np.array([V.M[c] for c in ("fabric_rust", "ivory2", "blue2", "red2", "ochre", "teal2")])[r.integers(6, size=len(i))]
    b.top(d < 21, "ter_sand")
    b.top((d < 21) & (d > 19), "neon_red")
    b.top((d < 3.4), "red2")
    b.top((d < 50) & (d > 47.6) & (np.mod(an * 6, 1) < 0.72), "neon_amber")
    for k in range(4):
        a = 0.10 + np.pi / 4 + k * np.pi / 2
        px, py = -84 + np.cos(0.10) * cu - np.sin(0.10) * cv + np.cos(a) * 48, 24 + np.sin(0.10) * cu + np.cos(0.10) * cv + np.sin(a) * 48
        b.slab(b.disc(px, py, 3), 40, 84, "gunmetal", rim="corv_gold")
        b.slab(b.disc(px, py, 5), 84, 89, "gunmetal", top="lamp_white")
    # funnels, raked, one down
    for cu, z in ((-96, 118), (-150, 112)):
        q = (np.abs(u - cu) / 15) ** 2 + (np.abs(v - 12) / 9.5) ** 2
        b.slab(q < 1, 70, z, "war_red2", rim="corv_gold")
        b.g[q < 1.08, z - 16:z - 11] = V.M["ivory"]
        b.g[q < 0.55, z - 6:] = 0
        b.top(q < 0.55, "ember")
    # the bridge and the sign: a long neon board on struts
    b.slab((np.abs(u - 28) < 10) & (np.abs(v - 10) < 40), 58, 80, "ivory", rim="corv_gold")
    b.slab((np.abs(u - 26) < 6) & (np.abs(v - 10) < 16), 80, 87, "corv_navy", rim="corv_gold")
    for o, z in ((-32, 100), (4, 118), (12, 108), (30, 98)):
        b.slab((np.abs(u - 24) < 1.2) & (np.abs(v - 10 - o) < 1.2), 80, z, "steel")
    b.slab(np.hypot(u - 24, v + 10) < 6, 88, 91, "steel2", rim="ivory")
    b.g[(np.abs(u - 39) < 1.6) & (np.abs(v - 10) < 38), 70:76] = V.M["window"]
    font = {"L": "10,10,10,10,11", "A": "010,101,111,101,101", "S": "111,100,111,001,111", "T": "111,010,010,010,010", "C": "111,100,100,100,111", " ": "0,0,0,0,0"}
    pen = -232.0
    sy = -58.0
    s = 5.0
    # it stands on the harbour side, facing whoever flies in
    word = "LAST CALL"
    wide = sum(len(font[c].split(",")[0]) + 1 for c in word) * s
    pen = -300.0
    b.slab((x > pen - 6) & (x < pen + wide + 3) & (np.abs(y - sy) < 2.5), 26, 30, "gunmetal")
    b.slab((x > pen - 6) & (x < pen + wide + 3) & (np.abs(y - sy) < 1.6), 50, 88, "umbra_black", top="corv_gold")
    b.slab((x > pen - 6) & (x < pen + wide + 3) & (np.abs(y - sy) < 1.6) & (np.mod(x - pen, 32) < 4), 20, 50, "gunmetal")
    for c in word:
        rows = font[c].split(",")
        for j, row in enumerate(rows):
            for i, bit in enumerate(row):
                if bit == "1":
                    q = (x > pen + i * s) & (x <= pen + (i + 1) * s) & (y > sy - 3.2) & (y < sy - 1)
                    b.g[q, int(84 - (j + 1) * 6):int(84 - j * 6)] = V.M["neon_pink" if pen < -200 else "neon_cyan"]
        pen += (len(rows[0]) + 1) * s
    # the wound where she hit: torn plating, struts, sheds grown over it
    for px, py, q in ((150, 62, 20), (-262, 52, 12), (-150, -26, 9)):
        b.scar(px, py, q, hot=False)
    b.scatter(rock & (x > 170), 3600, (6, 14), lambda px, py: 11, ["corv_navy", "gunmetal", "ivory2", "wood_warm2", "war_gun", "fabric_rust", "steel2"], ["ochre2", "gunmetal", "steel2", "neon_pink2", "corv_gold2", "ivory2", "steel2"], "window",
              lambda px, py: r.uniform(0, 3.1), flat=3)
    # valet dock: the guests arrive in fast ships
    b.slipway(-40, 236, dy, 42, "corv_navy", "hdeck2", ["hdeck2", "hdeck3", "corv_navy2", "gunmetal"], "corv_gold", "neon_pink", "neon_cyan", 24)
    for px, c in ((190, "neon_pink"), (112, "neon_cyan"), (34, "neon_pink")):
        b.pad(px, dy, 29, 9, "corv_navy2", "corv_gold", c)
    b.slab(b.rect(-60, 236, dy - 50, dy - 43), 4, 17, "corv_navy", top="ivory2", rim="corv_gold")
    b.girder((-20, -66), (-40, -10), 7, 30, 38, "corv_gold2", "neon_pink")
    b.girder((90, -68), (80, -20), 7, 30, 38, "corv_gold2", "neon_cyan")
    b.slab(b.rect(-60, 100, -70, -40) & ~rock, 6, 26, "corv_navy", top="hdeck2", rim="corv_gold")
    for ey, er in ((-34, 15), (-4, 18), (28, 13)):
        b.thruster(-402, ey, er, 22, "gunmetal", "ochre2", "engine_ring", "dark")
    for px, py in ((290, 90), (300, -10), (190, 130), (-60, 80), (-250, 50)):
        b.gun(px, py, 7, ("corv_navy", "gunmetal", "corv_gold", "neon_pink"), 0.7 * np.sign(py))
    b.ports([12, 16, 20, 30, 34], ("corv_navy", "ivory2"), "window", "window_dim", every=3)
    b.cliff_lights(("rock2", "rock3", "rock4"), "window", 14, 60, 0.4)
    b.grime("grime", "bare_metal", 0.8)
    b.grime("rust_streak", "bare_metal", 0.6)
    ominous(b, "liner")
    b.prune()
    b.write("vx_den_liner", (236, 112, dy, 42, 9))
    return b


def edge_lamps(name, gap=170.0, u=3.0, view=0.55):
    """Where its work lamps stand, into its json as "edge": [x, y, height] in world units, every gap along the
    side you see and along its skyline. Read off the finished pieces."""
    path = os.path.join(V.OUT, name + ".json")
    lay = json.load(open(path))
    tops = []
    for k in range(lay["pieces"]):
        man = json.load(open(os.path.join(V.OUT, "%s_%d.json" % (name, k))))
        a = np.asarray(Image.open(os.path.join(V.OUT, "%s_%d.png" % (name, k))))[..., 3] > 0
        a = a.reshape(man["h"], -1, man["w"])[1:-1, :man["depth"], 1:-1]              # y down, layer, x
        tops.append(np.where(a.any(1), man["depth"] - np.argmax(a[:, ::-1], axis=1), 0).T)
    h = np.concatenate(tops)                                                          # [x, y down]: how high it stands
    nx, ny = h.shape
    out = []
    n = int(nx * u / gap)
    for k in range(n):
        i = int((k + 0.5) * nx / n)
        js = np.nonzero(h[i] > 1)[0]
        if len(js) == 0:
            continue
        seen = js * u - h[i, js] * u * view
        for j in sorted({int(js[-1]), int(js[np.argmin(seen)])}, reverse=True):
            out.append([round((i + 0.5 - nx / 2) * u, 1), round((j + 0.5 - ny / 2) * u, 1), round(float(h[i, j]) * u, 1)])
    lay["edge"] = out
    json.dump(lay, open(path, "w"))
    print(name, len(out), "edge lamps")


def main():
    for f in sys.argv[1:] or ["kitchens", "split", "liner"]:
        den = globals()[f]()
        for k in range(den.g.shape[0] // 120):       # export() wants something in every piece
            if not den.g[k * 120:(k + 1) * 120].any():
                den.g[k * 120 + 60, 220, 0] = V.M["dark"]
        den.export("vx_den_" + f)
        edge_lamps("vx_den_" + f)


if __name__ == "__main__":
    main()
